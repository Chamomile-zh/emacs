;;; init-lsp.el --- Multi-language LSP and diagnostics configuration -*- lexical-binding: t; -*-

(eval-when-compile
  (require 'use-package))

;; ============================================================================
;; 1. Additional major modes for languages without built-in traditional modes
;; ============================================================================
(use-package lua-mode
  :ensure nil ;; Built into Emacs 31+
  :mode "\\.lua\\'")

(use-package rust-mode
  :mode "\\.rs\\'")

(use-package zig-mode
  :mode "\\.\\(zig\\|zon\\)\\'")

;; ============================================================================
;; 2. Eglot core configuration (C/C++, Python, Lua, Bash, Zig, Rust)
;; ============================================================================
(use-package eglot
  :ensure nil
  :preface
  (defun my/eglot-disable-inlay-hints-by-default ()
    "Disable inlay hints initially while keeping `C-c l h' able to toggle them."
    (when (fboundp 'eglot-inlay-hints-mode)
      (eglot-inlay-hints-mode -1)))
  :hook
  ;; Attach to both traditional major modes and Tree-sitter modes (*-ts-mode).
  (((c-mode c-ts-mode
     c++-mode c++-ts-mode
     python-mode python-ts-mode
     lua-mode lua-ts-mode
     sh-mode bash-ts-mode
     zig-mode zig-ts-mode
     rust-mode rust-ts-mode) . eglot-ensure)
   (eglot-managed-mode . my/eglot-disable-inlay-hints-by-default))
  :bind
  (:map eglot-mode-map
        ("C-c l r" . eglot-rename)
        ("C-c l a" . eglot-code-actions)
        ("C-c l f" . eglot-format)
        ("C-c l h" . eglot-inlay-hints-mode)
        ("C-c l d" . eldoc-doc-buffer)
        ("C-c l R" . eglot-reconnect)
        ("C-c l q" . eglot-shutdown))
  :custom
  (eglot-autoshutdown t)             ;; Shut down language server when last buffer closes
  (eglot-sync-connect nil)           ;; Connect asynchronously to avoid blocking on large projects
  (eglot-send-changes-idle-time 0.3) ;; Debounce change notifications by 0.3s
  (eglot-extend-to-xref t)           ;; Keep LSP active when jumping into system/third-party headers
  :config
  ;; Disable verbose JSON-RPC event logging (compatible with Emacs 29 and 30+).
  (if (boundp 'eglot-events-buffer-config)
      (setq eglot-events-buffer-config '(:size 0 :format full))
    (setq eglot-events-buffer-size 0))

  ;; --------------------------------------------------------------------------
  ;; Language server command mappings
  ;; --------------------------------------------------------------------------
  ;; C / C++: clangd
  (add-to-list 'eglot-server-programs
               '((c-mode c-ts-mode c++-mode c++-ts-mode)
                 . ("clangd"
                    "-j=4"
                    "--background-index"
                    "--clang-tidy"
                    "--completion-style=detailed"
                    "--header-insertion=iwyu"
                    "--pch-storage=memory")))

  ;; Python: ty + ruff
  ;; Eglot connects to one LSP per buffer: if the multiplexer `rass'
  ;; (rassumfrassum) is installed, run both ty and ruff; otherwise use ty as
  ;; the primary LSP and let `flymake-ruff' handle Ruff diagnostics below.
  (add-to-list 'eglot-server-programs
               `((python-mode python-ts-mode)
                 . ,(if (executable-find "rass")
                        '("rass" "--" "ty" "server" "--" "ruff" "server")
                      '("ty" "server"))))

  ;; Lua: lua-language-server
  (add-to-list 'eglot-server-programs
               '((lua-mode lua-ts-mode)
                 . ("lua-language-server")))

  ;; Bash / Shell: bash-language-server
  (add-to-list 'eglot-server-programs
               '((sh-mode bash-ts-mode)
                 . ("bash-language-server" "start")))

  ;; Zig: zls
  (add-to-list 'eglot-server-programs
               '((zig-mode zig-ts-mode)
                 . ("zls")))

  ;; Rust: rust-analyzer
  (add-to-list 'eglot-server-programs
               '((rust-mode rust-ts-mode)
                 . ("rust-analyzer")))

  ;; --------------------------------------------------------------------------
  ;; Language server workspace configuration
  ;; --------------------------------------------------------------------------
  (setq-default eglot-workspace-configuration
                '(:rust-analyzer (:check (:command "clippy")
                                  :cargo (:features "all"))
                  :Lua (:telemetry (:enable :json-false)
                        :hint (:enable t))
                  :zls (:enable_build_on_save t))))

;; ============================================================================
;; 3. Python Ruff fallback integration (linting & formatting when rass is absent)
;; ============================================================================
(use-package flymake-ruff
  :if (not (executable-find "rass"))
  :preface
  (defun my/python-flymake-ruff-setup ()
    "Enable `flymake-ruff' in Eglot-managed Python buffers."
    (when (derived-mode-p 'python-mode 'python-ts-mode)
      (flymake-ruff-load)))
  :hook (eglot-managed-mode . my/python-flymake-ruff-setup))

(defun my/python-ruff-format-buffer ()
  "Format the current Python buffer using `ruff format'."
  (interactive)
  (unless (executable-find "ruff")
    (user-error "Executable `ruff' not found"))
  (let* ((orig-buf (current-buffer))
         (orig-point (point))
         (filename (or buffer-file-name "dummy.py"))
         (out-buf (generate-new-buffer " *ruff-format-out*"))
         (err-buf (get-buffer-create "*Ruff Format Error*")))
    (unwind-protect
        (let ((exit-code
               (with-current-buffer err-buf
                 (erase-buffer)
                 (with-current-buffer orig-buf
                   (call-process-region
                    (point-min) (point-max)
                    "ruff" nil (list out-buf err-buf) nil
                    "format" "--stdin-filename" filename "-")))))
          (if (zerop exit-code)
              (progn
                (replace-buffer-contents out-buf)
                (goto-char (min orig-point (point-max))))
            (display-buffer err-buf)
            (user-error "ruff format failed (exit %d); see *Ruff Format Error*" exit-code)))
      (kill-buffer out-buf))))

(with-eval-after-load 'python
  (define-key python-base-mode-map (kbd "C-c l F") #'my/python-ruff-format-buffer))

;; ============================================================================
;; 4. Eldoc and Flymake diagnostics tuning
;; ============================================================================
(use-package eldoc
  :ensure nil
  :custom
  ;; Limit echo area to a single line so complex C++/Rust signatures do not resize it.
  ;; Press C-c l d to view full documentation in a dedicated buffer.
  (eldoc-echo-area-use-multiline-p nil)
  (eldoc-idle-delay 0.3))

(use-package flymake
  :ensure nil
  :preface
  (defun my/enable-flymake-if-file ()
    "Enable `flymake-mode' in file-visiting buffers, avoiding untrusted *scratch* warnings."
    (when buffer-file-name
      (flymake-mode 1)))

  (defun my/toggle-flymake-eol ()
    "Toggle end-of-line Flymake diagnostic virtual text in the current buffer."
    (interactive)
    (setq-local flymake-show-diagnostics-at-end-of-line
                (if flymake-show-diagnostics-at-end-of-line nil 'short))
    (when (bound-and-true-p flymake-mode)
      (flymake-mode -1)
      (flymake-mode 1))
    (message "Flymake EOL diagnostics: %s"
             (if flymake-show-diagnostics-at-end-of-line "enabled" "disabled")))
  :hook (prog-mode . my/enable-flymake-if-file)
  :bind
  (:map flymake-mode-map
        ("M-n" . flymake-goto-next-error)
        ("M-p" . flymake-goto-prev-error)
        ("C-c l e" . flymake-show-buffer-diagnostics)
        ("C-c l v" . my/toggle-flymake-eol))
  :custom
  (flymake-no-changes-timeout 0.5)
  (flymake-fringe-indicator-position 'left-fringe)
  ;; Enable end-of-line virtual diagnostics:
  ;; 'short = show only the highest-severity diagnostic per line (recommended)
  ;; t      = show all diagnostics on the line
  (flymake-show-diagnostics-at-end-of-line 'short)
  :config
  ;; Render EOL diagnostics slightly smaller and italic for subtle ghost-text styling.
  (when (facep 'flymake-end-of-line-diagnostics-face)
    (set-face-attribute 'flymake-end-of-line-diagnostics-face nil
                        :slant 'italic
                        :height 0.9))

  (with-eval-after-load 'consult
    (define-key flymake-mode-map (kbd "C-c l e") #'consult-flymake)))

(provide 'init-lsp)
;;; init-lsp.el ends here
