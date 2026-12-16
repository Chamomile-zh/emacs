;;; init-completion.el --- Minibuffer and in-buffer completion -*- lexical-binding: t; -*-

(eval-when-compile
  (require 'use-package))

;; ============================================================================
;; 1. Minibuffer completion: Savehist + Vertico + Orderless + Marginalia
;; ============================================================================
;; Persist minibuffer and search history in cache/history for Vertico and Corfu.
(use-package savehist
  :ensure nil
  :hook (after-init . savehist-mode)
  :custom
  (history-length 1000)
  (savehist-additional-variables '(kill-ring search-ring regexp-search-ring corfu-history)))

;; Vertical completion UI.
(use-package vertico
  :hook (after-init . vertico-mode)
  :custom
  (vertico-count 15)
  (vertico-cycle t)
  (vertico-resize nil))

;; Vertico directory navigation: delete whole parent path segments with Backspace.
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;; Out-of-order fuzzy matching (space-separated patterns, initials, regexps).
(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  ;; Keep partial-completion for file paths so abbreviations like /u/b/e expand properly.
  (completion-category-overrides '((file (styles basic partial-completion)))))

;; Display rich annotations (signatures, keybindings, permissions) in minibuffer.
;; Automatically triggers `nerd-icons-completion' configured in init-ui.el.
(use-package marginalia
  :hook (after-init . marginalia-mode))

;; ============================================================================
;; 2. Enhanced search, preview, and navigation: Consult + Embark
;; ============================================================================
(use-package consult
  :bind
  (;; Buffer and file switching
   ("C-x b" . consult-buffer)
   ("C-x 4 b" . consult-buffer-other-window)
   ("C-x p b" . consult-project-buffer)
   ("M-y" . consult-yank-pop)
   ;; Navigation and outlines (M-g prefix)
   ("M-g g" . consult-goto-line)
   ("M-g i" . consult-imenu)
   ("M-g I" . consult-imenu-multi)
   ("M-g o" . consult-outline)
   ;; In-buffer and project search (M-s prefix; requires ripgrep / find)
   ("M-s l" . consult-line)
   ("M-s L" . consult-line-multi)
   ("M-s r" . consult-ripgrep)
   ("M-s f" . consult-find))
  :init
  ;; Use Consult with live preview for Eglot / Xref definitions and references.
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :custom
  (consult-narrow-key "<")
  ;; Debounce file previews by 0.2s to keep rapid navigation responsive.
  (consult-preview-key '(:debounce 0.2 any)))

;; Context action menu: press C-. on minibuffer candidates or targets at point.
(use-package embark
  :bind
  (("C-." . embark-act)
   ("C-;" . embark-dwim)
   ("C-h B" . embark-bindings))
  :init
  (setq prefix-help-command #'embark-prefix-help-command))

;; Embark + Consult integration (e.g., export consult-ripgrep results to a grep buffer).
(use-package embark-consult
  :after (embark consult)
  :hook (embark-collect-mode . consult-preview-at-point-mode))

;; ============================================================================
;; 3. In-buffer completion: Corfu + Nerd-Icons-Corfu + Cape
;; ============================================================================
(use-package corfu
  ;; Enable in programming modes and Eshell so prose editing stays uninterrupted.
  :hook
  ((prog-mode . corfu-mode)
   (eshell-mode . corfu-mode))
  :bind
  (:map corfu-map
        ("M-d" . corfu-popupinfo-toggle)
        ("M-n" . corfu-popupinfo-scroll-up)
        ("M-p" . corfu-popupinfo-scroll-down))
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.15)
  (corfu-auto-prefix 2)
  (corfu-cycle t)
  (corfu-preselect 'prompt)            ;; Keep prompt selected so RET inserts a newline safely
  (corfu-quit-no-match 'separator)     ;; Close popup on separator when no candidates match
  (corfu-popupinfo-delay '(0.4 . 0.2))
  :config
  (corfu-popupinfo-mode 1)
  (corfu-history-mode 1))

;; Display kind icons (variable, function, struct, etc.) in the Corfu popup.
(use-package nerd-icons-corfu
  :after corfu
  :config
  (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

;; Extra completion-at-point backends (dabbrev, file paths, language keywords).
(use-package cape
  :preface
  (defun my/eglot-capf-setup ()
    "Combine Eglot LSP completion with file path completion."
    (require 'cape)
    (setq-local completion-at-point-functions
                (list (cape-capf-super
                       #'eglot-completion-at-point
                       #'cape-file))))

  (defun my/elisp-capf-setup ()
    "Configure completion-at-point for Emacs Lisp buffers and *scratch*."
    (require 'cape)
    (setq-local completion-at-point-functions
                (list #'cape-file
                      (cape-capf-super
                       #'elisp-completion-at-point
                       #'cape-dabbrev))))
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-keyword)
  (add-hook 'eglot-managed-mode-hook #'my/eglot-capf-setup)
  (add-hook 'emacs-lisp-mode-hook #'my/elisp-capf-setup))

;; ============================================================================
;; 4. Enable completion in *scratch* after startup
;; ============================================================================
(defun my/setup-scratch-buffer ()
  "Restore `lisp-interaction-mode' for *scratch* so Elisp completion is active."
  (setq initial-major-mode 'lisp-interaction-mode)
  (when-let* ((scratch (get-buffer "*scratch*")))
    (with-current-buffer scratch
      (lisp-interaction-mode))))

(add-hook 'emacs-startup-hook #'my/setup-scratch-buffer)

(provide 'init-completion)
;;; init-completion.el ends here
