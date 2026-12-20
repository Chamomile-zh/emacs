;;; init-lsp.el --- On-demand language servers and completion -*- lexical-binding: t; -*-

;;;; Eglot: language server connections

;; Connect supported local source files on demand for semantic completion, navigation, and diagnostics.
;; Check PATH when opening a file; do not start servers during Emacs startup.
(defconst chamomile/eglot-local-servers
  '(("clangd" simpcc-mode)
    ("rust-analyzer" rust-mode rust-ts-mode)
    ("zls" zig-mode zig-ts-mode)
    ("typescript-language-server" js-mode js-ts-mode typescript-mode
     typescript-ts-mode tsx-ts-mode)
    ("lua-language-server" lua-mode lua-ts-mode)
    ("bash-language-server" sh-mode bash-ts-mode))
  "Installed servers to start automatically for local files.")

(defun chamomile/eglot-ensure-local ()
  "Start Eglot for a supported local file if its server is in `exec-path'."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (or (not (eq major-mode 'sh-mode))
                 (memq (bound-and-true-p sh-shell) '(sh bash dash ash))))
    ;; Derived TSX and Simple C modes inherit their parent's connection hook.
    (let* ((mode (pcase major-mode
                   ('chamomile/typescript-tsx-mode 'typescript-mode)
                   ('chamomile/simpcc-c-mode 'simpcc-mode)
                   (_ major-mode)))
           (entry (seq-find (lambda (entry) (memq mode (cdr entry)))
                            chamomile/eglot-local-servers)))
      (when (and entry (executable-find (car entry)))
        (eglot-ensure)))))

(use-package eglot
  :ensure nil
  :commands eglot-ensure
  :bind (:map eglot-mode-map
              ("C-c c a" . eglot-code-actions)
              ("C-c c R" . eglot-rename)
              ("C-c c f" . eglot-format-buffer)
              ("C-c c o" . eglot-code-action-organize-imports)
              ("C-c c i" . eglot-find-implementation)
              ("C-c c t" . eglot-find-typeDefinition)
              ("C-c c h" . eldoc-doc-buffer)
              ("C-c c I" . eglot-inlay-hints-mode)
              ("C-c c q" . eglot-reconnect))
  :init
  (dolist (entry chamomile/eglot-local-servers)
    (dolist (mode (cdr entry))
      (add-hook (intern (format "%s-hook" mode)) #'chamomile/eglot-ensure-local)))
  :custom
  ;; Shut down language servers when the last project buffer closes, and disable event logging overhead.
  ;; Connect asynchronously so opening the first file in a project never blocks the UI.
  ;; Disable on-type formatting globally so LSP servers do not fight electric-pair-mode and indentation.
  (eglot-autoshutdown t)
  (eglot-sync-connect nil)
  (eglot-events-buffer-config '(:size 0 :format full))
  (eglot-ignored-server-capabilities '(:documentOnTypeFormattingProvider))
  :config
  ;; Share clangd between Simple C and C++ buffers, retaining valid LSP IDs.
  ;; Let clangd discover compile_commands.json rather than forcing a build directory.
  (add-to-list 'eglot-server-programs
               '(((chamomile/simpcc-c-mode :language-id "c")
                  (simpcc-mode :language-id "cpp"))
                 . ("clangd" "--clang-tidy" "--background-index"
                    "--header-insertion=never")))
  ;; Share one server for TS, TSX, and JS in a project while preserving distinct language IDs.
  (add-to-list 'eglot-server-programs
               '(((chamomile/typescript-tsx-mode :language-id "typescriptreact")
                  (tsx-ts-mode :language-id "typescriptreact")
                  (typescript-mode :language-id "typescript")
                  (typescript-ts-mode :language-id "typescript")
                  (js-mode :language-id "javascript")
                  (js-ts-mode :language-id "javascript"))
                 . ("typescript-language-server" "--stdio"))))

;;;; Flymake: diagnostics

;; Eglot enables Flymake; show the most severe diagnostic at line end without changing source text.
;; M-x flymake-show-buffer-diagnostics shows all diagnostics; do not load Flymake here.
(use-package flymake
  :ensure nil
  :hook (prog-mode . flymake-mode)
  :bind (:map flymake-mode-map
              ("M-n"     . flymake-goto-next-error)
              ("M-p"     . flymake-goto-prev-error)
              ("C-c c d" . flymake-show-buffer-diagnostics)
              ("C-c c D" . flymake-show-project-diagnostics))
  :init
  ;; Open the Flymake diagnostics buffer in a bottom side window.
  (add-to-list 'display-buffer-alist
               '("\\`\\*Flymake diagnostics"
                 (display-buffer-reuse-window display-buffer-in-side-window)
                 (side . bottom)
                 (slot . 1)
                 (window-height . 0.25)))
  :custom
  ;; Display the most severe diagnostic at the end of each line (Emacs 30+).
  ;; Use t instead of 'short to show all diagnostics on the line.
  (flymake-show-diagnostics-at-end-of-line 'short)
  (flymake-no-changes-timeout 0.5))

;;;; Eldoc: documentation

;; Compose documentation from multiple backends (e.g. Eglot and Flymake) without
;; expanding the echo area vertically; C-c c h opens the full doc buffer.
(use-package eldoc
  :ensure nil
  :defer t
  :custom
  (eldoc-documentation-strategy 'eldoc-documentation-compose)
  (eldoc-echo-area-use-multiline-p nil)
  (eldoc-echo-area-prefer-doc-buffer t))

;;;; Snippet completion

(defun chamomile/snippet-capf ()
  "Offer snippet candidates only when Yasnippet is enabled in this buffer."
  (when (bound-and-true-p yas-minor-mode)
    (yasnippet-capf)))

(use-package yasnippet-capf
  :commands yasnippet-capf
  :init
  ;; Keep a fallback for modes without a dedicated merged completion source.
  (add-hook 'completion-at-point-functions #'chamomile/snippet-capf t))

(defun chamomile/eglot-and-snippet-capf ()
  "Merge semantic Eglot candidates and snippet triggers without losing either."
  (cape-wrap-super #'eglot-completion-at-point #'chamomile/snippet-capf))

;;;; Corfu: automatic completion popups

;; Show automatic popups in Eglot-managed files and *scratch* without manual triggering.
;; Select with M-n / M-p or arrow keys, accept with RET, and dismiss with C-g.
(defun chamomile/elisp-and-buffer-capf ()
  "Merge Elisp symbols, buffer words, and snippet triggers."
  (cape-wrap-super #'elisp-completion-at-point #'cape-dabbrev
                   #'chamomile/snippet-capf))

(defun chamomile/corfu-start-in-scratch ()
  "Enable automatic Elisp and buffer-word completion on the first scratch edit."
  (remove-hook 'post-self-insert-hook #'chamomile/corfu-start-in-scratch t)
  ;; Elisp completion is exclusive by default; merge words rather than append a fallback.
  ;; Keep file completion separate because it uses different completion boundaries.
  (setq-local corfu-auto t
              completion-at-point-functions
              '(cape-file chamomile/elisp-and-buffer-capf))
  (corfu-mode 1))

(defun chamomile/prepare-scratch-completion ()
  "Defer loading Corfu until the user types in the Lisp scratch buffer."
  ;; *scratch* already has Elisp completion; creating it at startup is not an editing action.
  (when (and (equal (buffer-name) "*scratch*") (not buffer-file-name))
    (add-hook 'post-self-insert-hook #'chamomile/corfu-start-in-scratch nil t)))

(defun chamomile/corfu-for-editing ()
  "Enable automatic buffer-word Corfu popups in file-backed editing buffers."
  (when buffer-file-name
    (setq-local corfu-auto t)
    (corfu-mode 1)))

;; Enable automatic popups while Eglot manages the buffer; fall back to manual Corfu when stopped.
(defun chamomile/corfu-for-eglot ()
  "Enable automatic completion while Eglot manages the buffer."
  (if (eglot-managed-p)
      (progn
        (setq-local corfu-auto t
                    completion-at-point-functions
                    (mapcar (lambda (capf)
                              (if (eq capf #'eglot-completion-at-point)
                                  #'chamomile/eglot-and-snippet-capf
                                capf))
                            completion-at-point-functions))
        (corfu-mode 1))
    ;; Eglot normally restores this variable itself; also handle manual hook runs.
    (when (memq #'chamomile/eglot-and-snippet-capf completion-at-point-functions)
      (setq-local completion-at-point-functions
                  (mapcar (lambda (capf)
                            (if (eq capf #'chamomile/eglot-and-snippet-capf)
                                #'eglot-completion-at-point
                              capf))
                          completion-at-point-functions)))
    (unless buffer-file-name
      (kill-local-variable 'corfu-auto)
      (when (bound-and-true-p corfu-mode)
        (corfu-mode -1)))))

;; Enable automatic Corfu completion when editing .el configuration files.
(defun chamomile/corfu-for-elisp ()
  "Enable automatic Corfu completion in Emacs Lisp file buffers."
  ;; Scratch inherits this hook but must use its own first-edit setup instead.
  (unless (derived-mode-p 'lisp-interaction-mode)
    (setq-local corfu-auto t
                completion-at-point-functions
                '(cape-file chamomile/elisp-and-buffer-capf))
    (corfu-mode 1)))

;; Enable automatic Corfu completion in Org buffers.
;; Take over org-tempo structure blocks under #begin / #+begin / #src and merge snippets with dabbrev.
(defun chamomile/org-block--snippet (block)
  "Return a Yasnippet template string for Org structure BLOCK."
  (let ((head (car (split-string block))))
    (if (member block '("src" "export"))
        (format "#+begin_%s $1\n$0\n#+end_%s" block head)
      (format "#+begin_%s\n$0\n#+end_%s" block head))))

(defun chamomile/org-block--candidates ()
  "Build Corfu block candidates from `org-structure-template-alist', placing `src' first."
  (let ((cands (mapcar (lambda (entry)
                         (let ((key (car entry))
                               (block (cdr entry)))
                           (propertize (concat "begin_" block)
                                       'org-block-type block
                                       'org-block-key key)))
                       org-structure-template-alist)))
    (if-let* ((src (seq-find (lambda (c) (string= c "begin_src")) cands)))
        (cons src (delete src cands))
      cands)))

(defun chamomile/org-block--doc-buffer (cand)
  "Return a preview buffer showing the expanded Org block for CAND."
  (let ((block (or (get-text-property 0 'org-block-type cand)
                   (string-remove-prefix "begin_" cand))))
    (with-current-buffer (get-buffer-create " *chamomile-org-block-doc*")
      (erase-buffer)
      (insert (replace-regexp-in-string
               "\\$[0-9]+" "" (chamomile/org-block--snippet block)))
      (current-buffer))))

(defun chamomile/org-block--expand (cand status)
  "Replace the line prefix with the full Org block for CAND on completion."
  (when (eq status 'finished)
    (let* ((block (or (get-text-property 0 'org-block-type cand)
                      (string-remove-prefix "begin_" cand)))
           (end (point))
           (beg (save-excursion
                  (beginning-of-line)
                  (skip-chars-forward " \t")
                  (point)))
           (snippet (chamomile/org-block--snippet block)))
      (if (bound-and-true-p yas-minor-mode)
          (yas-expand-snippet snippet beg end)
        (delete-region beg end)
        (insert (replace-regexp-in-string "\\$[0-9]+" "" snippet))))))

(defun chamomile/org-and-snippet-capf ()
  "Merge snippet triggers and buffer words for Org buffers."
  (cape-wrap-super #'chamomile/snippet-capf #'cape-dabbrev))

(defun chamomile/corfu-for-org ()
  "Enable automatic Corfu completion in Org buffers."
  (setq-local corfu-auto t
              completion-at-point-functions
              '(pcomplete-completions-at-point
                cape-file
                chamomile/org-and-snippet-capf))
  (corfu-mode 1))

;; Enable Corfu completion in Eshell.
(defun chamomile/corfu-for-eshell ()
  "Enable Corfu completion in Eshell."
  (setq-local corfu-auto t              ; Set to nil for TAB-only completion if automatic popups are too frequent
              corfu-quit-at-boundary t  ; Dismiss on boundary characters such as spaces
              corfu-quit-no-match t)    ; Dismiss when no candidates match
  (corfu-mode 1))

(use-package corfu
  :commands corfu-mode
  :hook ((prog-mode . chamomile/corfu-for-editing)
         (text-mode . chamomile/corfu-for-editing)
         (conf-mode . chamomile/corfu-for-editing)
         (eglot-managed-mode . chamomile/corfu-for-eglot)
         (lisp-interaction-mode . chamomile/prepare-scratch-completion)
         (emacs-lisp-mode . chamomile/corfu-for-elisp)
         (org-mode . chamomile/corfu-for-org)
         (eshell-mode . chamomile/corfu-for-eshell))
  :custom
  ;; Preserve default corfu-continue-commands so repeated C-n/C-p keeps the popup open.
  ;; Keep global default nil so special buffers stay quiet; editing hooks enable auto locally.
  (corfu-auto nil)
  (corfu-preselect 'prompt) ; Do not auto-select the first candidate
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-auto-trigger ".")
  :config
  ;; Insert a candidate only when one is explicitly selected; otherwise send a normal newline.
  (keymap-set corfu-map "RET"
              `(menu-item "" nil :filter
                          ,(lambda (&optional _)
                             (and (>= corfu--index 0) #'corfu-insert)))))

(use-package corfu-popupinfo
  :ensure nil
  :after corfu
  :custom
  (corfu-popupinfo-delay '(0.5 . 0.2))
  :config
  (corfu-popupinfo-mode 1))

(use-package nerd-icons-corfu
  :after corfu
  :config
  (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

(use-package cape
  :commands (cape-dabbrev cape-file cape-wrap-super)
  :init
  ;; Append as global fallbacks so mode-specific CAPFs always run first.
  (add-hook 'completion-at-point-functions #'cape-file t)
  (add-hook 'completion-at-point-functions #'cape-dabbrev t))

(provide 'init-lsp)
;;; init-lsp.el ends here
