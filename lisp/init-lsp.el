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

(use-package cape
  :commands cape-wrap-super)

(defun chamomile/eglot-and-snippet-capf ()
  "Merge semantic Eglot candidates and snippet triggers without dabbrev noise."
  (cape-wrap-super #'eglot-completion-at-point #'chamomile/snippet-capf))

(defun chamomile/elisp-and-snippet-capf ()
  "Merge Elisp symbols and snippet triggers without dabbrev noise."
  (cape-wrap-super #'elisp-completion-at-point #'chamomile/snippet-capf))

;;;; Inline completion (completion-preview + Consult in-region)

;; Keep completion sources focused: merge Yasnippet triggers into Eglot and Elisp
;; via `cape-wrap-super' while leaving `cape-dabbrev' and `cape-file' out.
(setq tab-always-indent 'complete
      completion-in-region-function #'consult-completion-in-region)

(defun chamomile/start-scratch-completion ()
  "Enable inline Elisp and snippet completion on the first scratch edit."
  (remove-hook 'post-self-insert-hook #'chamomile/start-scratch-completion t)
  (setq-local completion-at-point-functions
              '(chamomile/elisp-and-snippet-capf))
  (completion-preview-mode 1))

(defun chamomile/prepare-scratch-completion ()
  "Defer enabling completion preview until the user types in `*scratch*'."
  ;; *scratch* already has Elisp completion; creating it at startup is not an editing action.
  (when (and (equal (buffer-name) "*scratch*") (not buffer-file-name))
    (add-hook 'post-self-insert-hook #'chamomile/start-scratch-completion nil t)))

(defun chamomile/completion-preview-for-editing ()
  "Enable inline completion previews in file-backed editing buffers."
  (when buffer-file-name
    (completion-preview-mode 1)))

(defun chamomile/completion-for-eglot ()
  "Merge Eglot and snippet CAPFs while Eglot manages the buffer; restore on stop."
  (if (eglot-managed-p)
      (progn
        (setq-local completion-at-point-functions
                    (mapcar (lambda (capf)
                              (if (eq capf #'eglot-completion-at-point)
                                  #'chamomile/eglot-and-snippet-capf
                                capf))
                            completion-at-point-functions))
        (completion-preview-mode 1))
    (when (memq #'chamomile/eglot-and-snippet-capf completion-at-point-functions)
      (setq-local completion-at-point-functions
                  (mapcar (lambda (capf)
                            (if (eq capf #'chamomile/eglot-and-snippet-capf)
                                #'eglot-completion-at-point
                              capf))
                          completion-at-point-functions)))
    (unless buffer-file-name
      (when (bound-and-true-p completion-preview-mode)
        (completion-preview-mode -1)))))

(defun chamomile/completion-for-elisp ()
  "Enable inline Elisp and snippet completion previews in `.el' file buffers."
  ;; Scratch inherits this hook but must use its own first-edit setup instead.
  (unless (derived-mode-p 'lisp-interaction-mode)
    (setq-local completion-at-point-functions
                '(chamomile/elisp-and-snippet-capf))
    (completion-preview-mode 1)))

(defun chamomile/completion-for-org ()
  "Enable inline completion previews in Org buffers."
  (completion-preview-mode 1))

(defun chamomile/completion-for-eshell ()
  "Enable inline completion previews in Eshell."
  (completion-preview-mode 1))

(use-package completion-preview
  :ensure nil
  :commands completion-preview-mode
  :hook ((prog-mode . chamomile/completion-preview-for-editing)
         (text-mode . chamomile/completion-preview-for-editing)
         (conf-mode . chamomile/completion-preview-for-editing)
         (eglot-managed-mode . chamomile/completion-for-eglot)
         (lisp-interaction-mode . chamomile/prepare-scratch-completion)
         (emacs-lisp-mode . chamomile/completion-for-elisp)
         (org-mode . chamomile/completion-for-org)
         (eshell-mode . chamomile/completion-for-eshell))
  :custom
  (completion-preview-minimum-symbol-length 1)
  :config
  ;; Cycle inline previews with M-n / M-p only while a preview is active.
  (keymap-set completion-preview-active-mode-map "M-n" #'completion-preview-next-candidate)
  (keymap-set completion-preview-active-mode-map "M-p" #'completion-preview-prev-candidate))

(provide 'init-lsp)
;;; init-lsp.el ends here
