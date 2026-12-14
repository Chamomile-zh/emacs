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
              ("C-c f" . eglot-format-buffer)); Format the buffer
  :init
  (dolist (entry chamomile/eglot-local-servers)
    (dolist (mode (cdr entry))
      (add-hook (intern (format "%s-hook" mode)) #'chamomile/eglot-ensure-local)))
  :custom
  ;; Shut down language servers when the last project buffer closes, and disable event logging overhead.
  (eglot-autoshutdown t)
  (eglot-events-buffer-config '(:size 0 :format full))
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
              ("M-n" . flymake-goto-next-error)
              ("M-p" . flymake-goto-prev-error)
              ("C-c d" . flymake-show-buffer-diagnostics)
              ("C-c D" . flymake-show-project-diagnostics))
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
  "Enable manual Corfu popups in file-backed editing buffers."
  (when buffer-file-name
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
    (kill-local-variable 'corfu-auto)
    (unless (or buffer-file-name (not (bound-and-true-p corfu-mode)))
      (corfu-mode -1))))

;; Enable automatic Corfu completion when editing .el configuration files.
(defun chamomile/corfu-for-elisp ()
  "Enable automatic Corfu completion in Emacs Lisp file buffers."
  ;; Scratch inherits this hook but must use its own first-edit setup instead.
  (unless (derived-mode-p 'lisp-interaction-mode)
    (setq-local corfu-auto t
                completion-at-point-functions
                '(cape-file chamomile/elisp-and-buffer-capf))
    (corfu-mode 1)))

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
         (eglot-managed-mode . chamomile/corfu-for-eglot)
         (lisp-interaction-mode . chamomile/prepare-scratch-completion)
         (emacs-lisp-mode . chamomile/corfu-for-elisp)
         (eshell-mode . chamomile/corfu-for-eshell))
  :custom
  ;; Preserve default corfu-continue-commands so repeated C-n/C-p keeps the popup open.
  ;; Keep automatic popups off by default; Eglot, Elisp, scratch, and Eshell enable them locally.
  (corfu-auto nil)
  (corfu-preselect 'prompt) ; Do not auto-select the first candidate
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-auto-trigger ".")
  :custom
  ;; Shut down language servers when the last project buffer closes, and disable event logging overhead.
  (eglot-autoshutdown t)
  (eglot-events-buffer-config '(:size 0 :format full))
  :config
  ;; literally return when select the prompt
  (keymap-set corfu-map "RET"
              `(menu-item "" nil :filter
                          ,(lambda (&optional _)
                             (and (>= corfu--index 0) #'corfu-insert)))))

(use-package corfu-popupinfo
  :ensure nil
  :after corfu
  :custom
  (corfu-popupinfo-delay '(0.5 . 0.2))
  :custom
  ;; Shut down language servers when the last project buffer closes, and disable event logging overhead.
  (eglot-autoshutdown t)
  (eglot-events-buffer-config '(:size 0 :format full))
  :config
  (corfu-popupinfo-mode 1))

(use-package nerd-icons-corfu
  :after corfu
  :custom
  ;; Shut down language servers when the last project buffer closes, and disable event logging overhead.
  (eglot-autoshutdown t)
  (eglot-events-buffer-config '(:size 0 :format full))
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
