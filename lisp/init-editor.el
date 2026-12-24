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
      kill-region-dwim 'emacs-word
      delete-pair-blink-delay 0
      delete-pair-push-mark t
      sentence-end-double-space nil
      require-final-newline t
      lazy-highlight-initial-delay 0
      so-long-threshold 6000
      text-mode-ispell-word-completion nil
      set-mark-command-repeat-pop t
      enable-local-eval nil
      help-window-select t
      elisp-fontify-semantically t
      save-place-limit 600
      auto-revert-remote-files nil
      auto-revert-avoid-polling t
      show-paren-delay 0
      show-paren-context-when-offscreen t
      uniquify-buffer-name-style 'forward
      uniquify-strip-common-suffix t
      uniquify-after-kill-buffer-flag t)
(setq-default indent-tabs-mode nil
              tab-width 4)
(modify-coding-system-alist 'file "" 'utf-8)

;; Ergonomic remaps for stock editing and buffer commands.
(keymap-global-set "<remap> <capitalize-word>" #'capitalize-dwim)
(keymap-global-set "<remap> <downcase-word>" #'downcase-dwim)
(keymap-global-set "<remap> <upcase-word>" #'upcase-dwim)
(keymap-global-set "<remap> <kill-buffer>" #'kill-current-buffer)
(keymap-global-set "<remap> <delete-horizontal-space>" #'cycle-spacing)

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

;; C-x C-e: show the evaluation result as a 3-second inline overlay (prefix inserts it).
(defun chamomile/eval-last-sexp-overlay (arg)
  "Evaluate the preceding sexp and display the result inline as an overlay.
With prefix ARG, insert the result directly into the buffer instead."
  (interactive "P")
  (let* ((arrow (if (char-displayable-p ?⇒) " ; ⇒ " " ; => "))
         (value (elisp--eval-last-sexp nil))
         (str (concat arrow (format "%S" value))))
    (if arg
        (insert str)
      (let ((ov (make-overlay (point) (point))))
        (overlay-put ov 'after-string
                     (propertize str 'face 'font-lock-comment-face))
        (run-with-timer 3 nil (lambda (o) (delete-overlay o)) ov)))))

(keymap-global-set "C-x C-e" #'chamomile/eval-last-sexp-overlay)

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

;;;; Translation

;; Child-frame popup backend for gt.el in GUI frames; loaded on demand.
(use-package posframe
  :defer t)

;; gt.el: async translation framework; uses DeepSeek via BUPT LLM gateway (en <-> zh).
;; Credentials are read from ~/.authinfo (machine myai.bupt.edu.cn login apikey).
;; Use C-c t to translate region or word at point, C-u C-c t to pick a preset translator.
;; Selections render below the text via overlays (works in read-only buffers like EWW).
;; Words at point use a posframe popup in GUI (auto-closes on next command or q).
;; Press Backspace on/after a translation overlay or C-c T to remove it (C-u C-c T clears all).
(defun chamomile/gt-overlays-near-point ()
  "Return gt translation overlays overlapping the region or touching point."
  (when (fboundp 'gt-overlay-render-get-overlays)
    (if (use-region-p)
        (gt-overlay-render-get-overlays (region-beginning) (region-end))
      (or (gt-overlay-render-get-overlays (point))
          (and (> (point) (point-min))
               (gt-overlay-render-get-overlays (1- (point))))))))

(defun chamomile/gt-overlay-delete-filter (cmd)
  "Return CMD when a gt translation overlay overlaps the region or touches point."
  (when (chamomile/gt-overlays-near-point)
    cmd))

(defun chamomile/gt-delete-overlays-near-point ()
  "Delete gt translation overlays overlapping the region or touching point."
  (interactive)
  (when-let* ((ovs (chamomile/gt-overlays-near-point)))
    (mapc #'delete-overlay ovs)
    (message "Deleted %d translation overlay(s)." (length ovs)))
  (when (and (fboundp 'gt-overlay-render-get-overlays)
             (not (gt-overlay-render-get-overlays (point-min) (point-max))))
    (chamomile/gt-overlay-mode -1)))

(defvar chamomile/gt-overlay-mode-map
  (let ((map (make-sparse-keymap)))
    (keymap-set map "DEL"
                '(menu-item "" chamomile/gt-delete-overlays-near-point
                            :filter chamomile/gt-overlay-delete-filter))
    map)
  "Keymap active in buffers containing gt translation overlays.")

(define-minor-mode chamomile/gt-overlay-mode
  "Minor mode enabling Backspace deletion for gt translation overlays."
  :lighter nil
  :keymap chamomile/gt-overlay-mode-map)

(defun chamomile/gt-wrap-overlay-text (src res)
  "Format translation RES below SRC, wrapped to match EWW width or `fill-column'."
  (let* ((wordp (gt-word-p nil src))
         (target-width
          (cond
           ((and (derived-mode-p 'eww-mode)
                 (boundp 'shr-max-width)
                 (integerp shr-max-width))
            shr-max-width)
           ((integerp fill-column) fill-column)
           (t 72)))
         (win (get-buffer-window (current-buffer)))
         (width (if win
                    (max 36 (min target-width (- (window-body-width win) 4)))
                  target-width))
         (text (if wordp
                   (string-trim res)
                 (with-temp-buffer
                   (insert (string-trim res))
                   (let ((fill-column width))
                     (fill-region (point-min) (point-max)))
                   (buffer-string))))
         (prefix (if wordp
                     " "
                   (if (or (looking-at "\n\n")
                           (save-excursion (skip-chars-forward " \n\t") (eobp)))
                       "\n\n"
                     "\n"))))
    (concat prefix text)))

(defun chamomile/gt-sync-overlay-mode (&rest _)
  "Enable `chamomile/gt-overlay-mode' while gt overlays exist in the buffer."
  (when (fboundp 'gt-overlay-render-get-overlays)
    (chamomile/gt-overlay-mode
     (if (gt-overlay-render-get-overlays (point-min) (point-max)) 1 -1))))

(use-package gt
  :commands (gt-translate gt-setup gt-delete-render-overlays)
  :bind (("C-c t" . gt-translate)
         ("C-c T" . gt-delete-render-overlays))
  :config
  (setq gt-langs '(en zh)
        gt-chatgpt-host "https://myai.bupt.edu.cn"
        gt-chatgpt-path "/llm-gw/v1/chat/completions"
        gt-chatgpt-model "deepseek-v4-flash"
        ;; Match Zenburn palette instead of posframe's default pure white/black.
        gt-pop-posframe-forecolor "#DCDCCC"
        gt-pop-posframe-backcolor "#2B2B2B")
  ;; Activate Backspace deletion only in buffers that actually have translation overlays.
  (with-eval-after-load 'gt-render-overlay
    (advice-add 'gt-delete-render-overlays :after #'chamomile/gt-sync-overlay-mode))
  ;; Keep only the final answer and drop DeepSeek's reasoning_content field.
  (require 'gt-engine-chatgpt)
  (defclass chamomile/gt-chatgpt-content-parser (gt-chatgpt-parser) ())
  (cl-defmethod gt-parse ((_ chamomile/gt-chatgpt-content-parser) (task gt-task))
    (oset task res
          (cl-loop for item in (oref task res)
                   for msg = (alist-get 'message (let-alist item (aref .choices 0)))
                   for content = (alist-get 'content msg)
                   collect (if (stringp content) (string-trim content) ""))))
  (cl-defmethod gt-parse ((_ chamomile/gt-chatgpt-content-parser) json-hunk)
    (let* ((choice (ignore-errors (aref (alist-get 'choices json-hunk) 0)))
           (content (alist-get 'content (alist-get 'delta choice)))
           (finish (alist-get 'finish_reason choice)))
      (list (if (stringp content) content "") finish)))
  (defclass chamomile/gt-overlay-render (gt-overlay-render) ())
  (cl-defmethod gt-output :after ((_ chamomile/gt-overlay-render) (translator gt-translator))
    (when (and (= 3 (oref translator state))
               (buffer-live-p (car (oref translator bounds))))
      (with-current-buffer (car (oref translator bounds))
        (chamomile/gt-sync-overlay-mode))))
  (setq gt-default-translator
        (gt-translator
         :taker   (gt-taker)
         :engines (gt-chatgpt-engine :parse (chamomile/gt-chatgpt-content-parser))
         :render  (list (chamomile/gt-overlay-render
                         :type 'after
                         :if 'selection
                         :rfmt #'chamomile/gt-wrap-overlay-text)
                        (gt-posframe-pop-render :if (lambda (&rest _) (display-graphic-p)))
                        (gt-buffer-render)))))

(provide 'init-editor)
;;; init-editor.el ends here
