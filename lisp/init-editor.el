;;; init-editor.el --- Editing defaults and text commands -*- lexical-binding: t; -*-
;;; Commentary:
;;;; Saving files and exiting

;;; Code:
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

;; Offer "d" during C-x s / C-x C-c prompts to preview buffer changes before saving.
(add-to-list 'save-some-buffers-action-alist
             (list "d"
                   (lambda (buffer) (diff-buffer-with-file buffer))
                   "show diff between the buffer and its file"))

;; Restore positions in files and Dired, and auto-reload external changes in unmodified buffers.
;; Skip save-place-mode in noninteractive batch checks (e.g., Flymake) to avoid stray state files.
(defun chamomile/recenter-after-save-place (&rest _)
  "Recenter the window after `save-place' restores point in a file buffer."
  (when buffer-file-name
    (ignore-errors (recenter))))

(global-auto-revert-mode 1)
(unless noninteractive
  (save-place-mode 1)
  (advice-add 'save-place-find-file-hook :after #'chamomile/recenter-after-save-place))

;;;; Basic editing

;; Disable the bell; enable clipboard and primary selection; indent with spaces and display tabs at width 4.
(setq ring-bell-function 'ignore
      select-enable-clipboard t
      select-enable-primary t
      save-interprogram-paste-before-kill t
      kill-do-not-save-duplicates t
      sentence-end-double-space nil
      require-final-newline t
      lazy-highlight-initial-delay 0
      so-long-threshold 6000
      text-mode-ispell-word-completion nil
      set-mark-command-repeat-pop t
      enable-local-eval nil
      help-window-select t)
(setq-default indent-tabs-mode nil
              tab-width 4)

;; Close pairs automatically; typing replaces the active selection.
(electric-pair-mode 1)
(delete-selection-mode 1)

(setq electric-pair-delete-adjacent-pairs nil)

;; Built-in Repeat mode: repeat recent multi-key commands (e.g. C-x o o, C-u C-SPC C-SPC).
(use-package repeat
  :ensure nil
  :hook (after-init . repeat-mode))

;; Built-in Isearch: show match counts, allow loose whitespace matching, and copy match via M-w.
(defun chamomile/isearch-copy-selected ()
  "Copy the active Isearch match to the kill ring and exit Isearch."
  (interactive)
  (when isearch-other-end
    (kill-new (buffer-substring-no-properties isearch-other-end (point)))
    (isearch-exit)))

(use-package isearch
  :ensure nil
  :defer t
  :bind (:map isearch-mode-map
              ("M-w" . chamomile/isearch-copy-selected))
  :custom
  (isearch-lazy-count t)
  (lazy-count-prefix-format "(%s/%s) ")
  (lazy-count-suffix-format nil)
  (search-whitespace-regexp ".*?"))

;; Rainbow Delimiters: color delimiters by nesting depth; load on entering a programming buffer.
(use-package rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

;;;; Snippets (Yasnippet)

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
;; Mnemonic shortcuts live under C-c c s/n alongside Yasnippet's built-in C-c & prefix.
(use-package yasnippet
  :commands (yas-minor-mode yas-expand yas-insert-snippet yas-new-snippet)
  :bind (("C-c c s" . yas-insert-snippet)
         ("C-c c n" . yas-new-snippet))
  :hook ((prog-mode . chamomile/prepare-snippets)
         (text-mode . chamomile/prepare-snippets))
  :init
  (setq yas-snippet-dirs (list (expand-file-name "snippets/" user-emacs-directory))
        yas-prompt-functions '(yas-completing-prompt)
        yas-verbosity 1)
  :config
  ;; Accept an active completion preview before advancing to the next snippet field.
  (keymap-set yas-keymap "TAB"
              `(menu-item "" nil :filter
                          ,(lambda (&optional _)
                             (if (bound-and-true-p completion-preview-active-mode)
                                 #'completion-preview-insert
                               #'yas-next-field-or-maybe-expand)))))

;; Load the community collection with the engine, not during startup.
(use-package yasnippet-snippets
  :after yasnippet)

;;;; Multiple cursors and line duplication

;; Multiple Cursors: edit lines or matches simultaneously; load on first invocation.
;; Provide both direct muscle-memory bindings and a mnemonic C-c m prefix.
;; Keep skip/unmark inside mc/keymap so C-c C-s and C-c C-d never clash with major modes.
(use-package multiple-cursors
  :bind (("C-S-c C-S-c" . mc/edit-lines)
         ("C->"         . mc/mark-next-like-this)
         ("C-<"         . mc/mark-previous-like-this)
         ("C-c C-<"     . mc/mark-all-like-this)
         ("C-c m l"     . mc/edit-lines)
         ("C-c m a"     . mc/mark-all-like-this)
         ("C-c m n"     . mc/mark-next-like-this)
         ("C-c m p"     . mc/mark-previous-like-this)
         :map mc/keymap
         ("C-c C-s"     . mc/skip-to-next-like-this)
         ("C-c C-d"     . mc/unmark-next-like-this)))

(use-package move-text
  :bind
  (("M-p" . move-text-up)
   ("M-n" . move-text-down)))


;; Built-in line duplication: preserve the column on the first new line.
;; A numeric prefix argument controls how many copies C-, inserts.
(use-package misc
  :ensure nil
  :bind ("C-," . duplicate-line)
  :init
  (setq duplicate-line-final-position 1))

;;;; Trailing whitespace

;; Highlight trailing whitespace only in editing buffers; C-c c w cleans manually.
(setq-default show-trailing-whitespace nil)
(keymap-global-set "C-c c w" #'delete-trailing-whitespace)

(defun chamomile/show-trailing-whitespace ()
  "Show trailing whitespace in the current editing buffer."
  (setq-local show-trailing-whitespace t))

(dolist (hook '(prog-mode-hook text-mode-hook conf-mode-hook))
  (add-hook hook #'chamomile/show-trailing-whitespace))

(defun chamomile/auto-clean-whitespace-on-save ()
  "Delete trailing whitespace when saving the current buffer."
  (add-hook 'before-save-hook #'delete-trailing-whitespace nil t))

(dolist (hook '(simpcc-mode-hook rust-mode-hook zig-mode-hook))
  (add-hook hook #'chamomile/auto-clean-whitespace-on-save))

;;;; Comment keyword highlighting

(defvar chamomile/highlight-keyword-faces
  '(("TODO"  . warning)
    ("FIXME" . error)
    ("BUG"   . error)
    ("HACK"  . warning)
    ("NOTE"  . compilation-info))
  "Alist mapping comment keywords to faces.")

(defconst chamomile/highlight-keyword-regexp
  (concat "\\_<"
          (regexp-opt (mapcar #'car chamomile/highlight-keyword-faces) t)
          "\\(?:[^[:alnum:]_]\\|\\'\\)")
  "Regexp matching configured comment annotation keywords.")

(defun chamomile/highlight-keyword-search (limit)
  "Search up to LIMIT for the next configured keyword inside a comment."
  (let ((case-fold-search nil)
        found)
    (while (and (not found)
                (re-search-forward chamomile/highlight-keyword-regexp limit t))
      (when (save-excursion
              (save-match-data
                (nth 4 (syntax-ppss (match-beginning 1)))))
        (setq found t)))
    found))

(defconst chamomile/highlight-keyword-rules
  '((chamomile/highlight-keyword-search
     (1 (cdr (assoc (match-string-no-properties 1)
                    chamomile/highlight-keyword-faces))
        prepend)))
  "Font-lock rules for highlighting keywords inside comments.")

(define-minor-mode chamomile/highlight-keywords-mode
  "Highlight TODO and similar annotation keywords inside comments."
  :lighter nil
  (if chamomile/highlight-keywords-mode
      (font-lock-add-keywords nil chamomile/highlight-keyword-rules t)
    (font-lock-remove-keywords nil chamomile/highlight-keyword-rules))
  (when font-lock-mode
    (font-lock-flush)))

(defun chamomile/enable-highlight-keywords ()
  "Enable comment keyword highlighting in file-backed programming buffers."
  (when buffer-file-name
    (chamomile/highlight-keywords-mode 1)))

(add-hook 'prog-mode-hook #'chamomile/enable-highlight-keywords)

;;;; Emacs Lisp editing

(defun chamomile/sync-elisp-flymake-load-path ()
  "Expose the active `load-path' to Elisp Flymake byte-compilation."
  (setq elisp-flymake-byte-compile-load-path (cons "./" load-path)))

(add-hook 'emacs-startup-hook #'chamomile/sync-elisp-flymake-load-path)

;; C-c C-j: evaluate the preceding expression and insert its value in Emacs Lisp buffers.
(with-eval-after-load 'elisp-mode
  (chamomile/sync-elisp-flymake-load-path)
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
  (with-eval-after-load 'emureader-dyn
    (advice-add 'emureader-dyn--load-doc :after
                #'chamomile/emureader-decode-current-outline)))

(provide 'init-editor)
;;; init-editor.el ends here
