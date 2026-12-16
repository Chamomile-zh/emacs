;;; post-init.el --- Modular configuration entry -*- no-byte-compile: t; lexical-binding: t; -*-

(add-to-list 'load-path (expand-file-name "lisp" minimal-emacs-user-directory))

(require 'use-package)
;; Respect minimal-emacs.d's noninteractive guard while ensuring packages interactively.
(setq use-package-always-ensure (not noninteractive))
(setq use-package-always-defer t)

(require 'init-base)
(require 'init-ui)
(require 'init-completion)
;; (require 'init-treesit)
(require 'init-lsp)

;;; post-init.el ends here
