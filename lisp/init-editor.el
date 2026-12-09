;;; init-editor.el --- Editing defaults and text commands -*- lexical-binding: t; -*-

;;;; Saving files and exiting

;; Vundo: load the visual undo tree on C-x u.
;; In the tree, f/b moves forward/back, n/p switches branches, RET accepts, q quits.
(use-package vundo
  :bind ("C-x u" . vundo)
  :config
  ;; Draw the undo tree with Unicode lines and use a compact layout.
  (setq vundo-glyph-alist vundo-unicode-symbols
        vundo-compact-display t))


;; Disable backup and lock files; use short confirmation answers.
(setq make-backup-files nil
      create-lockfiles nil
      use-short-answers t)

;; Auto-save recovery copies without overwriting sources; hash full paths to avoid collisions.
(let ((directory (expand-file-name "auto-save/" chamomile/cache-dir)))
  (unless (file-directory-p directory)
    (with-file-modes #o700
      (make-directory directory t)))
  (setq auto-save-default t
        auto-save-file-name-transforms `((".*" ,directory sha256))))

;; On C-x C-c or frame close, confirm unsaved changes with text prompts, not GUI dialogs.
(defun chamomile/exit-with-text-prompts (exit &rest args)
  "Run EXIT with ARGS, using text prompts instead of GUI dialogs."
  (let ((use-dialog-box nil)
        (use-dialog-box-override nil))
    (apply exit args)))

(advice-add 'save-buffers-kill-emacs :around #'chamomile/exit-with-text-prompts)

;; Restore positions in files and Dired, and auto-reload external changes in unmodified buffers.
(global-auto-revert-mode 1)
(save-place-mode 1)

;;;; Basic editing

;; Disable the bell; enable clipboard and primary selection; indent with spaces and display tabs at width 4.
(setq ring-bell-function 'ignore
      select-enable-clipboard t
      select-enable-primary t)
(setq-default indent-tabs-mode nil
              tab-width 4)

;; Close pairs automatically; typing replaces the active selection.
(electric-pair-mode 1)
(delete-selection-mode 1)

(setq electric-pair-delete-adjacent-pairs nil)

;; Rainbow Delimiters: color delimiters by nesting depth; load on entering a programming buffer.
(use-package rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

;; Unbind M-/ manual text completion; Corfu in init-lsp.el provides automatic popups.
;; (keymap-global-unset "M-/")

;;;; Snippet expansion

(defun chamomile/enable-snippets ()
  "Enable snippets for editing, including the matching Simple CC language."
  (remove-hook 'post-self-insert-hook #'chamomile/enable-snippets t)
  (yas-minor-mode 1)
  ;; Activate snippet tables, not the legacy C/C++ major modes themselves.
  (when (derived-mode-p 'simpcc-mode)
    (yas-activate-extra-mode
     (if (derived-mode-p 'chamomile/simpcc-c-mode) 'c-mode 'c++-mode))))

(defun chamomile/prepare-snippets ()
  "Enable snippets in files, deferring non-file buffers until their first edit."
  (if buffer-file-name
      (chamomile/enable-snippets)
    (add-hook 'post-self-insert-hook #'chamomile/enable-snippets nil t)))

;; TAB expands a matching trigger and otherwise falls back to normal indentation.
;; Inside a template, TAB / S-TAB moves between editable fields.
(use-package yasnippet
  :commands (yas-minor-mode yas-expand yas-insert-snippet yas-new-snippet)
  :hook ((prog-mode . chamomile/prepare-snippets)
         (text-mode . chamomile/prepare-snippets))
  :init
  (setq yas-snippet-dirs (list (expand-file-name "snippets/" user-emacs-directory))
        yas-prompt-functions '(yas-completing-prompt)
        yas-verbosity 1))

;; Load the community collection with the engine, not during startup.
(use-package yasnippet-snippets
  :after yasnippet)

;;;; Multiple cursors and common editing commands

;; Multiple Cursors: edit lines or matches simultaneously; load on the first key invocation.
(use-package multiple-cursors
  :bind (("C-S-c C-S-c" . mc/edit-lines)           ; Add a cursor to each selected line
         ("C->" . mc/mark-next-like-this)           ; Select the next match
         ("C-<" . mc/mark-previous-like-this)       ; Select the previous match
         ("C-c C-<" . mc/mark-all-like-this)        ; Select all matches in the buffer
         ("C-c C-s" . mc/skip-to-next-like-this)    ; Skip the current match and select the next
         ("C-c C-d" . mc/unmark-next-like-this)))  ; Remove the last cursor added at a following match

;; C-,: duplicate the current line while preserving the cursor column.
(defun chamomile/duplicate-line ()
  "Duplicate the current line and keep point at the same position on it."
  (interactive)
  (let ((offset (- (point) (line-beginning-position)))
        (line (buffer-substring (line-beginning-position) (line-end-position))))
    (end-of-line)
    (insert "\n" line)
    (forward-char (- offset (length line)))))

(keymap-global-set "C-," #'chamomile/duplicate-line)

;;;; Trailing whitespace

;; Highlight trailing whitespace; C-c w removes it, and selected languages clean it on save.
(setq-default show-trailing-whitespace t)
(keymap-global-set "C-c w" #'delete-trailing-whitespace)

(defun chamomile/hide-trailing-whitespace ()
  "Hide trailing whitespace in the current non-editing buffer."
  (setq-local show-trailing-whitespace nil))

(dolist (hook '(term-mode-hook vterm-mode-hook compilation-mode-hook
                dired-mode-hook minibuffer-setup-hook))
  (add-hook hook #'chamomile/hide-trailing-whitespace))

(defun chamomile/auto-clean-whitespace-on-save ()
  "Delete trailing whitespace when saving the current buffer."
  (add-hook 'before-save-hook #'delete-trailing-whitespace nil t))

(dolist (hook '(simpcc-mode-hook rust-mode-hook zig-mode-hook))
  (add-hook hook #'chamomile/auto-clean-whitespace-on-save))

;;;; Emacs Lisp editing

;; C-c C-j: evaluate the preceding expression and insert its value in Emacs Lisp buffers.
(with-eval-after-load 'elisp-mode
  (keymap-set emacs-lisp-mode-map "C-c C-j" #'eval-print-last-sexp))

;;;; Document reading (PDF / EPUB)

;; EMuReader: a MuPDF-based document reader replacing doc-view and nov.el.
;; Opening PDF/EPUB/MOBI/CBZ files with find-file automatically uses emureader-mode.
;; Requires libmupdf (Arch: sudo pacman -S libmupdf); run M-x emureader-build
;; once before first use to compile the native dynamic module.
;; EMuReader 0.4.0 exposes MuPDF's UTF-8 outline titles as unibyte strings.
;; Decode the data before either outline buttons or Imenu entries are created.
(defun chamomile/emureader-decode-outline-titles (outline)
  "Decode unibyte UTF-8 titles in OUTLINE in place and return OUTLINE."
  (dolist (entry outline)
    (let ((title (plist-get entry :title)))
      ;; Leave Unicode strings intact, including titles from a fixed native module.
      (when (and (stringp title) (not (multibyte-string-p title)))
        (setf (plist-get entry :title) (decode-coding-string title 'utf-8))))
    (chamomile/emureader-decode-outline-titles (plist-get entry :children)))
  outline)

(defun chamomile/emureader-decode-current-outline (&rest _)
  "Normalize outline titles after the native module loads a document."
  (when (boundp 'emureader-current-doc-outline)
    (chamomile/emureader-decode-outline-titles emureader-current-doc-outline)))

(use-package emureader
  :defer t
  :config
  ;; Invert document colors for dark themes; toggle individual documents with
  ;; M-x emureader-dark-mode.
  ;; Version 0.4.0 provides only buffer-local emureader-dark-mode, not a global mode.
 ;; (add-hook 'emureader-mode-hook #'emureader-dark-mode)
  ;; Remove the previous whole-buffer workaround when reloading this configuration.
  (advice-remove 'emureader-outline-show 'my/emureader-decode-outline-utf8)
  (with-eval-after-load 'emureader-dyn
    (advice-add 'emureader-dyn--load-doc :after
                #'chamomile/emureader-decode-current-outline)))

(provide 'init-editor)
;;; init-editor.el ends here
