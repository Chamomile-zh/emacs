;;; init-ui.el --- Zenburn theme, fonts, and visual polish -*- lexical-binding: t; -*-

(eval-when-compile
  (require 'use-package))

;; ============================================================================
;; 1. Zenburn theme (load eagerly to avoid startup flash)
;; ============================================================================
(use-package zenburn-theme
  :demand t
  :config
  ;; Optional palette overrides, e.g., slightly darker background contrast:
  ;; (setq zenburn-override-colors-alist '(("zenburn-bg" . "#383838")))
  (load-theme 'zenburn t))

;; ============================================================================
;; 2. Font configuration (monospace + CJK fallback, daemon/emacsclient safe)
;; ============================================================================
(defun my/setup-fonts ()
  "Configure default monospace font and CJK fallback font."
  (when (display-graphic-p)
    ;; Pick the first available Latin monospace font by priority.
    (let ((mono-font (seq-find (lambda (f) (find-font (font-spec :name f)))
                               '("Ioskeley Mono" "Maple Mono NF CN" "Iosevka" "JetBrains Mono" "monospace"))))
      (when mono-font
        (set-face-attribute 'default nil :family mono-font :height 115)))

    ;; CJK fallback font.
    (let ((cjk-font (seq-find (lambda (f) (find-font (font-spec :name f)))
                              '("LXGW WenKai GB Screen" "Noto Sans CJK SC" "WenQuanYi Micro Hei"))))
      (when cjk-font
        (dolist (charset '(kana han symbol cjk-misc bopomofo))
          (set-fontset-font t charset (font-spec :family cjk-font) nil 'prepend))))))

(add-hook 'after-init-hook #'my/setup-fonts)
(add-hook 'server-after-make-frame-hook #'my/setup-fonts)

;; ============================================================================
;; 3. Line numbers, current line highlight, and delimiter visualization
;; ============================================================================
(use-package display-line-numbers
  :ensure nil
  :hook (prog-mode . display-line-numbers-mode)
  :custom
  (display-line-numbers-width-start t)) ;; Precompute line number width to avoid horizontal jitter

(use-package hl-line
  :ensure nil
  :hook ((prog-mode text-mode) . hl-line-mode))

(use-package paren
  :ensure nil
  :hook (after-init . show-paren-mode)
  :custom
  (show-paren-delay 0.1)
  (show-paren-when-point-inside-paren t))

;; Native pixel-level smooth scrolling (Emacs 29+, GUI only).
(when (and (display-graphic-p) (fboundp 'pixel-scroll-precision-mode))
  (pixel-scroll-precision-mode 1))

;; Color-coded nested delimiters.
(use-package rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

;; ============================================================================
;; 4. Icons and minimal modeline
;; ============================================================================
(use-package nerd-icons)

;; Add file and command icons to Vertico/Marginalia minibuffer candidates.
(use-package nerd-icons-completion
  :after marginalia
  :hook (marginalia-mode . nerd-icons-completion-marginalia-setup)
  :config
  (nerd-icons-completion-mode 1)
  (when (bound-and-true-p marginalia-mode)
    (nerd-icons-completion-marginalia-setup)))

;; Minimal, fast modeline aligned with minimal-emacs.d's lightweight style.
(use-package mood-line
  :hook (after-init . mood-line-mode)
  :custom
  (mood-line-glyph-alist mood-line-glyphs-unicode))

;; Optional: translucent frame background with opaque text (Emacs 29+).
;; (add-to-list 'default-frame-alist '(alpha-background . 92))

(provide 'init-ui)
;;; init-ui.el ends here
