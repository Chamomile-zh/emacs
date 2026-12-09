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
(setq flymake-show-diagnostics-at-end-of-line 'short)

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
              '(cape-file chamomile/elisp-and-buffer-capf t))
  (corfu-mode 1))

(defun chamomile/prepare-scratch-completion ()
  "Defer loading Corfu until the user types in the Lisp scratch buffer."
  ;; *scratch* already has Elisp completion; creating it at startup is not an editing action.
  (when (and (equal (buffer-name) "*scratch*") (not buffer-file-name))
    (add-hook 'post-self-insert-hook #'chamomile/corfu-start-in-scratch nil t)))

;; Enable popups only while Eglot manages the buffer; disable them when management stops.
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
    (when (bound-and-true-p corfu-mode)
      (corfu-mode -1))))

;; Enable automatic Corfu completion when editing .el configuration files.
(defun chamomile/corfu-for-elisp ()
  "Enable automatic Corfu completion in Emacs Lisp file buffers."
  ;; Scratch inherits this hook but must use its own first-edit setup instead.
  (unless (derived-mode-p 'lisp-interaction-mode)
    (setq-local corfu-auto t
                completion-at-point-functions
                (mapcar (lambda (capf)
                          (if (eq capf #'elisp-completion-at-point)
                              #'chamomile/elisp-and-buffer-capf
                            capf))
                        completion-at-point-functions))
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
:hook ((eglot-managed-mode . chamomile/corfu-for-eglot)
       (lisp-interaction-mode . chamomile/prepare-scratch-completion)
       (emacs-lisp-mode . chamomile/corfu-for-elisp)
         (eshell-mode . chamomile/corfu-for-eshell))
  :custom
  ;; Preserve default corfu-continue-commands so repeated C-n/C-p keeps the popup open.
  ;; Request candidates immediately after typing, without an extra delay; a dot also triggers member completion.
  (corfu-preselect 'prompt) ; don't auto select the first one
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-auto-trigger ".")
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
  :config
  (corfu-popupinfo-mode 1))

(use-package nerd-icons-corfu
  :after corfu
  :config
  (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

(use-package cape
  :commands (cape-dabbrev cape-file cape-wrap-super)
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file))

(provide 'init-lsp)
;;; init-lsp.el ends here
