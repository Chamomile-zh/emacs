;;; init-packages.el --- Package policy and Custom settings -*- lexical-binding: t; -*-

;;;; Custom persistence

;; Store Custom settings separately to avoid overwriting handwritten configuration.
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(when (file-readable-p custom-file)
  (load custom-file nil 'nomessage))

;;;; Package archives and installation policy

;; package.el: manage packages through MELPA and GNU ELPA.
(require 'package)
(setq package-archives
      '(("melpa" . "https://melpa.org/packages/")
        ("gnu"   . "https://elpa.gnu.org/packages/")))

;; use-package: declare package settings and lazy entry points; install missing packages.
;; early-init.el configures quickstart activation; do not initialize packages again here.
(require 'use-package)
(setq use-package-always-ensure t)

(defun chamomile/package-install-with-refresh (install &rest args)
  "Call INSTALL with ARGS, refreshing package indexes once on failure."
  (condition-case nil
      (apply install args)
    (error
     (package-refresh-contents)
     (apply install args))))

;; Refresh and retry only when local indexes are stale; installed packages need no network.
(advice-add 'package-install :around #'chamomile/package-install-with-refresh)

(provide 'init-packages)
;;; init-packages.el ends here
