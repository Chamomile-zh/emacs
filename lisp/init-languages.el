;;; init-languages.el --- Major modes and compilation -*- lexical-binding: t; -*-

;;;; Major modes loaded by file type

;; Rust Mode: syntax highlighting and indentation for .rs; init-lsp.el manages servers.
(use-package rust-mode
  :mode "\\.rs\\'")

;; Zig Mode: highlighting and indentation for .zig without running zig fmt on save.
(use-package zig-mode
  :mode "\\.zig\\'"
  :init
  (setq zig-format-on-save nil))

;; Go Mode: syntax highlighting and indentation for .go files.
(use-package go-mode
  :mode "\\.go\\'")

;; Lua Mode: edit .lua files with the built-in major mode.
(use-package lua-mode
  :ensure nil
  :mode "\\.lua\\'")

;; TypeScript Mode: edit .ts and .tsx without additional Tree-sitter grammars.
(use-package typescript-mode
  :mode (("\\.ts\\'" . typescript-mode)
         ("\\.tsx\\'" . chamomile/typescript-tsx-mode))
  :config
  ;; Reuse TypeScript mode while sending a distinct typescriptreact ID through Eglot.
  (define-derived-mode chamomile/typescript-tsx-mode typescript-mode "TSX")
  ;; Remove the combined rule added upstream on load so it cannot override the TSX association.
  (setq auto-mode-alist
        (delete '("\\.tsx?\\'" . typescript-mode) auto-mode-alist)))

;; CMake Mode: highlighting and indentation for CMakeLists.txt and .cmake files.
(use-package cmake-mode
  :mode ("CMakeLists\\.txt\\'" "\\.cmake\\'"))

;; Markdown Mode: syntax highlighting and editing commands for .md and .markdown.
(use-package markdown-mode
  :mode ("\\.md\\'" "\\.markdown\\'"))

;; TOML Mode: edit TOML files such as Cargo.toml.
(use-package toml-mode
  :mode "\\.toml\\'")

;; Python: use the built-in major mode for .py files with four-space indentation.
(use-package python
  :ensure nil
  :mode ("\\.py\\'" . python-mode)
  :init
  (setq python-indent-offset 4))

;; Simple CC: use the vendored mode instead of CC Mode for C/C++ files.
;; A thin C variant preserves the LSP language ID and single-file compiler choice.
(use-package simpcc-mode
  :ensure nil
  :load-path (lambda () (expand-file-name "vendor" user-emacs-directory))
  :commands simpcc-mode
  :mode (("\\.c\\'" . chamomile/simpcc-c-mode)
         ("\\.\\(?:h\\|C\\|H\\|cc\\|hh\\|cpp\\|hpp\\|cxx\\|hxx\\|c\\+\\+\\|h\\+\\+\\|cppm\\|ixx\\|rc\\)\\'" . simpcc-mode))
  :init
  (define-derived-mode chamomile/simpcc-c-mode simpcc-mode "Simple C"
    "Edit C files with Simple CC and a distinct LSP language ID.")
  (setq simpcc-indent-width 2)
  :config
  ;; Match the extra type highlighting in the source configuration.
  (dolist (type '("f16" "f32" "f64" "f128" "i8" "i16" "i32" "i64"
                  "u8" "u16" "u32" "u64" "char8" "char16" "char32"))
    (add-to-list 'simpcc-types type t))
  (setq simpcc-font-lock-keywords
        (eval (car (get 'simpcc-font-lock-keywords 'standard-value)) t)))

;;;; Compilation and output

;; Use built-in Compile; detect build files and choose a command only on invocation.
(defun chamomile/makefile-present-p (directory)
  "Return non-nil if DIRECTORY contains a Makefile recognized by GNU Make."
  (seq-some (lambda (name) (file-regular-p (expand-file-name name directory)))
            '("GNUmakefile" "makefile" "Makefile")))

;; Search parent directories for build files only on F5/F6, not at startup or file open.
(defun chamomile/compile-context ()
  "Return (DIRECTORY . COMMAND) for the current local source buffer."
  (when (and buffer-file-name (not (file-remote-p buffer-file-name)))
    (let* ((directory default-directory)
           (file (shell-quote-argument
                  (concat "./" (file-name-nondirectory buffer-file-name)))))
      (cond
       ((derived-mode-p 'rust-mode 'rust-ts-mode)
        (if-let* ((root (locate-dominating-file directory "Cargo.toml")))
            (cons root "cargo build")
          (cons directory (concat "rustc --emit=metadata -o /dev/null " file))))
       ((derived-mode-p 'zig-mode 'zig-ts-mode)
        (if-let* ((root (locate-dominating-file directory "build.zig")))
            (cons root "zig build")
          (cons directory (concat "zig build-exe -fno-emit-bin " file))))
       ((derived-mode-p 'go-mode 'go-ts-mode)
        (if-let* ((root (locate-dominating-file directory "go.mod")))
            (cons root "go build ./...")
          (cons directory (concat "go build -o /dev/null " file))))
       ((derived-mode-p 'simpcc-mode)
        (if-let* ((root (locate-dominating-file
                         directory
                         (lambda (dir)
                           (or (chamomile/makefile-present-p dir)
                               (file-regular-p (expand-file-name "CMakeLists.txt" dir)))))))
            (cond
             ((file-exists-p (expand-file-name "build/CMakeCache.txt" root))
              (cons root "cmake --build build"))
             ((file-exists-p (expand-file-name "CMakeCache.txt" root))
              (cons root "cmake --build ."))
             ((chamomile/makefile-present-p root) (cons root "make"))
             (t (cons root "cmake --build build")))
          (cons directory
                (concat (if (derived-mode-p 'chamomile/simpcc-c-mode) "cc" "c++")
                        " -fsyntax-only " file))))))))

(defvar-local chamomile/compile-default-initialized nil
  "Non-nil once a build default has been chosen for this buffer.")

(defun chamomile/run-compile-command (command)
  "Interactively invoke COMMAND using the current buffer's build context."
  (require 'compile)
  (let* ((context (chamomile/compile-context))
         (default-directory (or (car context) default-directory)))
    (when (and buffer-file-name (not (derived-mode-p 'compilation-mode)))
      ;; Preserve directory-local, file-local, and previously entered commands.
      ;; Replace Zig mode's default when needed to check a single file without build.zig.
      (unless chamomile/compile-default-initialized
        (when (or (not (local-variable-p 'compile-command))
                  (and context (derived-mode-p 'zig-mode)
                       (equal compile-command "zig build")
                       (not (assq 'compile-command dir-local-variables-alist))
                       (not (assq 'compile-command file-local-variables-alist))))
          (setq-local compile-command (or (cdr context) compile-command)))
        (setq chamomile/compile-default-initialized t)))
    (call-interactively command)))

(defun chamomile/compile ()
  "Prompt for a build command with a language-specific default."
  (interactive)
  (chamomile/run-compile-command #'compile))

(defun chamomile/recompile ()
  "Re-run the buffer's build command with the same project directory."
  (interactive)
  (chamomile/run-compile-command #'recompile))

;; Scroll compilation output to the first error; bind both direct function keys and C-c c c/r.
(setq compilation-scroll-output 'first-error)
(keymap-global-set "<f5>"    #'chamomile/compile)
(keymap-global-set "<f6>"    #'chamomile/recompile)
(keymap-global-set "C-c c c" #'chamomile/compile)
(keymap-global-set "C-c c r" #'chamomile/recompile)

;; Display *compilation* in a bottom side window (30% height) and focus it automatically.
(add-to-list 'display-buffer-alist
             '("\\`\\*compilation\\*\\'"
               (display-buffer-reuse-window display-buffer-in-side-window)
               (side . bottom)
               (window-height . 0.3)
               (body-function . select-window)))

;; ANSI Color: render compilation process escape sequences as colors.
(use-package ansi-color
  :ensure nil
  :hook (compilation-filter . ansi-color-compilation-filter))

(provide 'init-languages)
;;; init-languages.el ends here
