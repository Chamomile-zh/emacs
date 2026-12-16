;;; pre-early-init.el --- Early initialization -*- no-byte-compile: t; lexical-binding: t; -*-

;; Redirect runtime caches and state to cache/, and installed packages to var/elpa/.
(setq user-emacs-directory (expand-file-name "cache/" minimal-emacs-user-directory))
(setq package-user-dir (expand-file-name "var/elpa" minimal-emacs-user-directory))

(when (fboundp 'startup-redirect-eln-cache)
  (startup-redirect-eln-cache
   (expand-file-name "eln-cache/" user-emacs-directory)))
