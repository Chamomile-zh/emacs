;;; init.el --- Chamomile Emacs entry point -*- lexical-binding: t; -*-

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))

;; Provide a fallback when init.el is byte-compiled outside early-init.el (e.g., Flymake).
(eval-and-compile
  (defvar chamomile/cache-dir (expand-file-name "cache/" user-emacs-directory)))

;; Declare only load order here; modules register their own keys, modes, and hooks.
;; Configure package management first so the other modules can use use-package.
(require 'init-packages)
(require 'init-session)
(require 'init-ui)
(require 'init-editor)
(require 'init-navigation)
(require 'init-dired)
(require 'init-languages)
(require 'init-lsp)
(require 'init-org)

(provide 'init)
;;; init.el ends here
