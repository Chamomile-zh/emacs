;;; init-base.el --- Basic editing enhancements -*- lexical-binding: t; -*-

(eval-when-compile
  (require 'use-package))

;; Backup and auto-save directories are managed under `user-emacs-directory'
;; (cache/) by minimal-emacs.d's init.el, including TRAMP-safe transforms.

;; ============================================================================
;; 1. Core editing behavior and encoding
;; ============================================================================
(defun my/enable-trailing-whitespace ()
  "Highlight trailing whitespace in the current buffer."
  (setq-local show-trailing-whitespace t))

(use-package emacs
  :ensure nil
  :init
  ;; Standardize on UTF-8 encoding.
  (prefer-coding-system 'utf-8)
  (set-default-coding-systems 'utf-8)

  ;; Indentation and whitespace defaults.
  (setq-default indent-tabs-mode nil) ;; Use spaces instead of tabs
  (setq-default tab-width 4)
  (setq sentence-end-double-space nil) ;; Treat a single space after a period as sentence end

  ;; Manual keybinding for stripping trailing whitespace to avoid noisy diffs in shared repos.
  (global-set-key (kbd "C-c w") #'delete-trailing-whitespace)
  :hook
  ;; Highlight trailing whitespace in programming modes.
  ((prog-mode . my/enable-trailing-whitespace)
   ;; Replace the active region when typing.
   (after-init . delete-selection-mode)
   ;; Automatically reload buffers modified on disk.
   (after-init . global-auto-revert-mode))
  :custom
  (global-auto-revert-non-file-buffers t) ;; Also auto-revert Dired and non-file buffers
  (use-short-answers t))                  ;; Use y/n instead of yes/no

;; ============================================================================
;; 2. Automatic bracket pairing (avoid deleting unbalanced closing delimiters)
;; ============================================================================
(use-package elec-pair
  :ensure nil
  :hook (prog-mode . electric-pair-mode)
  :custom
  ;; Do not delete adjacent closing delimiters on backspace in unbalanced cases like (|)).
  (electric-pair-delete-adjacent-pairs nil))

;; ============================================================================
;; 3. Recent files and cursor position persistence
;; ============================================================================
(use-package recentf
  :ensure nil
  :hook (after-init . recentf-mode)
  :custom
  (recentf-max-saved-items 200)
  (recentf-auto-cleanup 'never))

(use-package saveplace
  :ensure nil
  :hook (after-init . save-place-mode))

;; ============================================================================
;; 4. Window layout history, directional navigation, and buffer management
;; ============================================================================
;; Undo/redo window layout changes with C-c <left> / C-c <right>.
(use-package winner
  :ensure nil
  :hook (after-init . winner-mode))

;; Switch between adjacent windows with Shift + arrow keys.
(use-package windmove
  :ensure nil
  :hook (after-init . windmove-default-keybindings))

;; Replace the default buffer list with ibuffer.
(use-package ibuffer
  :ensure nil
  :bind ("C-x C-b" . ibuffer))

;; ============================================================================
;; 5. Dired file manager and Eshell terminal tuning
;; ============================================================================
(use-package dired
  :ensure nil
  :custom
  (dired-dwim-target t) ;; Default copy/move target to the other Dired window in split view
  (dired-recursive-copies 'always)
  (dired-recursive-deletes 'top)
  (dired-listing-switches "-alh --group-directories-first")
  :config
  (require 'dired-x))

;; ============================================================================
;; Eshell: toggle a 30%-height bottom side window with C-c e
;; ============================================================================
(use-package eshell
  :ensure nil
  :preface
  (defun my/eshell-mode-setup ()
    "Configure local UI defaults for Eshell buffers."
    (setq-local show-trailing-whitespace nil)
    (setq-local scroll-margin 0))

  (defun my/toggle-eshell ()
    "Toggle Eshell in a bottom side window (30% height)."
    (interactive)
    (let* ((buf-name (or (bound-and-true-p eshell-buffer-name) "*eshell*"))
           (buf (get-buffer buf-name))
           (win (and buf (get-buffer-window buf))))
      (if (window-live-p win)
          (delete-window win)
        (unless (buffer-live-p buf)
          (save-window-excursion
            (setq buf (eshell))))
        (pop-to-buffer buf))))
  :bind ("C-c e" . my/toggle-eshell)
  :hook (eshell-mode . my/eshell-mode-setup)
  :init
  ;; Force Eshell buffers into a 30%-height bottom side window.
  (add-to-list 'display-buffer-alist
               '((derived-mode . eshell-mode)
                 (display-buffer-reuse-window display-buffer-in-side-window)
                 (side . bottom)
                 (slot . 0)
                 (window-height . 0.30)))
  :custom
  (eshell-scroll-to-bottom-on-input 'this)
  (eshell-hist-ignoredups t)
  (eshell-save-history-on-exit t))

;; ============================================================================
;; 6. Lightweight editing utilities: line movement & multiple cursors
;; ============================================================================
;; Bound to M-<up> / M-<down> to avoid conflicting with Flymake's M-p / M-n in prog-mode.
(use-package move-text
  :bind
  (("M-<up>" . move-text-up)
   ("M-<down>" . move-text-down)))

(use-package multiple-cursors
  :bind
  (("C->" . mc/mark-next-like-this)
   ("C-<" . mc/mark-previous-like-this)
   ("C-c C-<" . mc/mark-all-like-this)))

(provide 'init-base)
;;; init-base.el ends here
