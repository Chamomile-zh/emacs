;;; init-navigation.el --- Completion, search, Git, windows, Eshell, and projects -*- lexical-binding: t; -*-

;;;; Minibuffer completion and search (Vertico, Orderless, Marginalia, Savehist, and Consult)

;; Allow nested minibuffers, keep point out of prompts, filter irrelevant M-x commands,
;; and rescan imenu automatically on invocation.
(setq enable-recursive-minibuffers t
      minibuffer-prompt-properties
      '(read-only t intangible t cursor-intangible t face minibuffer-prompt)
      read-extended-command-predicate #'command-completion-default-include-p
      remote-file-name-inhibit-locks t
      remote-file-name-inhibit-auto-save t
      remote-file-name-inhibit-auto-save-visited t
      remote-file-name-inhibit-delete-by-moving-to-trash t
      ediff-window-setup-function 'ediff-setup-windows-plain)
(setq-default imenu-auto-rescan t)
(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)

(with-eval-after-load 'tramp
  (setq tramp-use-scp-direct-remote-copying t))

;; Make C-g close an active minibuffer even when focus is in another window.
(defun chamomile/quit-current-context (quit)
  "Invoke QUIT, aborting an active minibuffer from outside it when needed."
  (if (active-minibuffer-window)
      (if (minibufferp)
          (minibuffer-keyboard-quit)
        (abort-recursive-edit))
    (unless (or defining-kbd-macro executing-kbd-macro)
      (funcall-interactively quit))))

(advice-add 'keyboard-quit :around #'chamomile/quit-current-context)

;; Vertico: vertical completion UI for C-x C-f, C-x b, M-x, and all completing-read prompts.
;; This global UI must start immediately; C-n / C-p navigates candidates.
(use-package vertico
  :init
  (vertico-mode 1))

;; Built-in Vertico extension: tidy path editing in file prompts
;; (RET enters directories; Backspace removes a path component).
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind (:map vertico-map
              ("RET"   . vertico-directory-enter)
              ("DEL"   . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;; Built-in Savehist: persist minibuffer history so Vertico prioritizes frequent choices.
;; early-init.el redirects savehist-file to cache/history; guard noninteractive batch checks
;; (such as Flymake) so they never write a stray history file in user-emacs-directory.
(use-package savehist
  :ensure nil
  :init
  (when (boundp 'chamomile/cache-dir)
    (setq savehist-file (expand-file-name "history" chamomile/cache-dir)))
  (setq savehist-additional-variables
        '(search-ring regexp-search-ring mark-ring global-mark-ring))
  (unless noninteractive
    (savehist-mode 1)))

;; Orderless: space-separated out-of-order matching with subsequence fuzzy matching.
;; Keep prefix/segment matching for file paths and Eglot semantic completions.
(use-package orderless
  :defer t
  :init
  (setq completion-styles '(orderless basic)
        orderless-matching-styles '(orderless-literal orderless-regexp orderless-flex)
        completion-category-defaults nil
        completion-category-overrides '((file (styles basic partial-completion))
                                        (eglot-capf (styles basic partial-completion)))
        read-file-name-completion-ignore-case t
        read-buffer-completion-ignore-case t))

;; Marginalia: show rich candidate annotations in the minibuffer (docstrings, modes, file metadata).
;; Enable via after-init-hook to keep it off the synchronous startup path.
(use-package marginalia
  :hook (after-init . marginalia-mode)
  :bind (:map minibuffer-local-map
              ("M-A" . marginalia-cycle)))

;; Consult: enhanced buffer switching, symbol jump, and search.
;; Provides classic C-x / M-g / M-s bindings alongside the mnemonic C-c f Find prefix.
(use-package consult
  :bind (("C-x b"   . consult-buffer)
         ("C-x r b" . consult-bookmark)
         ("C-x M-:" . consult-complex-command)
         ("C-c f i" . consult-imenu)
         ("C-c f l" . consult-line)
         ("C-c f r" . consult-ripgrep)
         ("C-c f f" . consult-find)
         (:map goto-map
               ("g"   . consult-goto-line)
               ("M-g" . consult-goto-line)
               ("i"   . consult-imenu)
               ("m"   . consult-mark)
               ("o"   . consult-outline))
         (:map search-map
               ("l" . consult-line)
               ("r" . consult-ripgrep)
               ("g" . consult-grep)
               ("d" . consult-find))
         (:map minibuffer-local-map
               ("M-r" . consult-history)))
  :init
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :config
  ;; Disable automatic buffer previews to avoid redrawing large or special buffers.
  (consult-customize
   consult-buffer
   consult-buffer-other-window
   consult-buffer-other-frame
   consult-project-buffer
   :preview-key nil))

;;;; Git (Magit and Diff-hl)

;; Keep only Git as a VC backend and use histogram diffs for faster, cleaner output.
(setq vc-handled-backends '(Git)
      vc-git-diff-switches '("--histogram"))

;; Magit: C-x g opens repository status and Git commands; load on first use.
(use-package magit
  :bind ("C-x g" . magit-status))

;; Diff-hl: show Git change indicators in the fringe; init-ui.el handles mode-line counts.
;; Built-in VC navigation: C-x v [ / C-x v ] jumps between hunks, C-x v * shows hunk diff.
(defun chamomile/enable-git-gutter ()
  "Enable gutter change indicators for a local file tracked by Git."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (diff-hl-mode 1)))

(use-package diff-hl
  :commands diff-hl-mode
  :init
  ;; Run after VC registers the file backend so indicators appear on the first visit.
  (add-hook 'find-file-hook #'chamomile/enable-git-gutter 20)
  :config
  ;; Refresh gutter indicators whenever Magit updates repository state.
  (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh))

;;;; Window management (Ace Window and Winner)

(defun chamomile/aw-kill-buffer-and-window (window)
  "Kill the buffer displayed in WINDOW and delete WINDOW."
  (with-selected-window window
    (kill-buffer-and-window)))

;; Ace Window: jump to or act on windows with home-row letters via M-o (and C-x o).
(use-package ace-window
  :bind (("M-o" . ace-window)
         ([remap other-window] . ace-window))
  :init
  (setq aw-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l)
        aw-scope 'frame
        aw-background t
        ;; Always accept dispatch actions even with two windows so M-o t/w/X work.
        aw-dispatch-always t)
  :config
  (defun chamomile/toggle-window-split ()
    "Toggle between horizontal and vertical split when exactly two windows are open."
    (interactive)
    (if (= (count-windows) 2)
        (let* ((this-win-buffer (window-buffer))
               (next-win-buffer (window-buffer (next-window)))
               (this-win-edges (window-edges (selected-window)))
               (next-win-edges (window-edges (next-window)))
               (this-win-2nd (not (and (<= (car this-win-edges)
                                           (car next-win-edges))
                                       (<= (cadr this-win-edges)
                                           (cadr next-win-edges)))))
               (splitter
                (if (= (car this-win-edges)
                       (car next-win-edges))
                    #'split-window-horizontally
                  #'split-window-vertically)))
          (delete-other-windows)
          (let ((first-win (selected-window)))
            (funcall splitter)
            (when this-win-2nd (other-window 1))
            (set-window-buffer (selected-window) this-win-buffer)
            (set-window-buffer (next-window) next-win-buffer)
            (select-window first-win)
            (when this-win-2nd (other-window 1))))
      (message "Window split toggle requires exactly 2 windows")))

  ;; Extra Ace Window dispatch keys:
  ;;   X + letter: kill buffer and delete window
  ;;   t: toggle horizontal/vertical split (2 windows)
  ;;   w: swap two windows immediately
  (add-to-list 'aw-dispatch-alist
               '(?X chamomile/aw-kill-buffer-and-window "Kill Buffer and Window"))
  (add-to-list 'aw-dispatch-alist
               '(?t chamomile/toggle-window-split))
  (add-to-list 'aw-dispatch-alist
               '(?w window-swap-states))
  :custom-face
  (aw-leading-char-face ((t (:foreground "#dc322f" :height 3.0 :weight bold)))))

;; Winner: undo and redo window layout changes with C-c <left> and C-c <right>.
;; Defer by one idle second to keep initialization off the startup path.
(use-package winner
  :ensure nil
  :defer 1
  :config
  (winner-mode 1))

;;;; Eshell

(defvar chamomile/eshell-full-prompt t
  "When non-nil, render the single-line themed pill prompt in Eshell.")

(defvar chamomile/eshell-z-file
  (when (boundp 'chamomile/cache-dir)
    (expand-file-name "zoxide.eld" chamomile/cache-dir))
  "Cache file storing Eshell directory visit counts for `z'.")

(defvar chamomile/eshell-z--dirs nil
  "Alist of (DIRECTORY . VISIT-COUNT) for Eshell `z' jumping.")

(defvar chamomile/eshell-z--loaded nil
  "Non-nil once `chamomile/eshell-z-file' has been loaded.")

(defun chamomile/eshell-z--load ()
  "Load saved Eshell directory frequencies once per session."
  (when (and (not chamomile/eshell-z--loaded)
             chamomile/eshell-z-file
             (file-readable-p chamomile/eshell-z-file))
    (with-temp-buffer
      (insert-file-contents chamomile/eshell-z-file)
      (setq chamomile/eshell-z--dirs
            (ignore-errors (read (current-buffer))))))
  (setq chamomile/eshell-z--loaded t))

(defun chamomile/eshell-z--save ()
  "Persist Eshell directory frequencies to `chamomile/eshell-z-file'."
  (when (and chamomile/eshell-z-file (not noninteractive))
    (make-directory (file-name-directory chamomile/eshell-z-file) t)
    (with-temp-file chamomile/eshell-z-file
      (prin1 chamomile/eshell-z--dirs (current-buffer)))))

(defun chamomile/eshell-z-record ()
  "Increment the visit count of the current local Eshell directory."
  (let ((dir (file-name-as-directory
              (abbreviate-file-name (expand-file-name default-directory)))))
    (unless (or noninteractive (file-remote-p dir) (equal dir "~/"))
      (chamomile/eshell-z--load)
      (if-let* ((cell (assoc dir chamomile/eshell-z--dirs)))
          (setcdr cell (1+ (cdr cell)))
        (push (cons dir 1) chamomile/eshell-z--dirs))
      (chamomile/eshell-z--save))))

(defun chamomile/eshell-z--find (terms)
  "Return the highest-ranked existing directory matching TERMS, or nil."
  (chamomile/eshell-z--load)
  (let* ((case-fold-search t)
         (here (file-name-as-directory
                (abbreviate-file-name (expand-file-name default-directory))))
         (re (concat (mapconcat (lambda (s) (concat (regexp-quote s) ".*"))
                                (butlast terms) "")
                     (regexp-quote (car (last terms)))
                     "[^/]*/?\\'"))
         (ranked (sort (copy-sequence chamomile/eshell-z--dirs)
                       (lambda (a b) (> (cdr a) (cdr b))))))
    (car (seq-find (lambda (cell)
                     (let ((dir (file-name-as-directory (car cell))))
                       (and (not (equal dir here))
                            (string-match-p re dir)
                            (file-directory-p dir))))
                   ranked))))

(defun eshell/z (&rest args)
  "Jump to the most visited directory matching ARGS.
No ARGS or `-' goes home; `--' returns to the previous directory."
  (let ((terms (mapcar (lambda (a) (format "%s" a)) (flatten-tree args))))
    (cond
     ((or (null terms) (equal terms '("-"))) (eshell/cd))
     ((equal terms '("--")) (eshell/cd "-"))
     ((and (null (cdr terms)) (file-directory-p (car terms)))
      (eshell/cd (car terms)))
     (t
      (if-let* ((hit (chamomile/eshell-z--find terms)))
          (eshell/cd hit)
        (eshell-error (format "z: no match for %s\n" (string-join terms " "))))))))

(defun eshell/z-clean ()
  "Clear saved Eshell `z' directory history."
  (setq chamomile/eshell-z--dirs nil
        chamomile/eshell-z--loaded t)
  (chamomile/eshell-z--save)
  (eshell-print "z: cleared directory cache\n"))

(defun chamomile/eshell-cd-or-z (orig-fun &rest args)
  "Call `eshell/cd' with ARGS, falling back to `eshell/z' when missing."
  (if (and args
           (null (cdr args))
           (stringp (car args))
           (not (member (car args) '("-" "~")))
           (not (file-directory-p (car args))))
      (if-let* ((hit (chamomile/eshell-z--find (list (car args)))))
          (funcall orig-fun hit)
        (apply orig-fun args))
    (apply orig-fun args)))

(defun chamomile/eshell--mix-color (from to amount)
  "Blend hex color FROM toward TO by AMOUNT, or return FROM on failure."
  (require 'color)
  (let ((a (ignore-errors (color-name-to-rgb from)))
        (b (ignore-errors (color-name-to-rgb to))))
    (if (and a b)
        (apply #'color-rgb-to-hex (append (color-blend b a amount) '(2)))
      from)))

(defun chamomile/eshell--theme-color (face attr fallback)
  "Return FACE's ATTR color when concrete, otherwise FALLBACK."
  (let ((color (face-attribute face attr nil t)))
    (if (and (stringp color) (not (string-prefix-p "unspecified" color)))
        color
      fallback)))

(defun chamomile/eshell--pill-bg ()
  "Derive a subtle pill surface color from the active theme."
  (let ((bg (chamomile/eshell--theme-color 'default :background nil))
        (fg (chamomile/eshell--theme-color 'default :foreground nil)))
    (if (and bg fg)
        (chamomile/eshell--mix-color bg fg 0.14)
      (or (chamomile/eshell--theme-color 'mode-line :background nil)
          'unspecified))))

(defun chamomile/eshell--pill (bg fg text)
  "Format TEXT with foreground FG as a themed pill on background BG."
  (let* ((rounded (and (display-graphic-p)
                       (char-displayable-p ?\ue0b6)
                       (char-displayable-p ?\ue0b4)))
         (has-bg (and bg (not (eq bg 'unspecified))))
         (body (propertize (if rounded text (concat " " text " "))
                           'face `(:foreground ,fg :background ,bg))))
    (if (and rounded has-bg)
        (concat (propertize "\ue0b6" 'face `(:foreground ,bg))
                body
                (propertize "\ue0b4" 'face `(:foreground ,bg)))
      body)))

(defun chamomile/eshell--icon (fn arg &optional fallback)
  "Call nerd-icons FN with ARG in GUI buffers, otherwise return FALLBACK."
  (if (and (display-graphic-p) (require 'nerd-icons nil t))
      (concat (funcall fn arg) " ")
    (or fallback "")))

(defun chamomile/eshell-prompt ()
  "Render a single-line, theme-aware pill prompt for Eshell."
  (let* ((arrow (if (char-displayable-p ?❯) "❯ " "$ "))
         (arrow-str (propertize arrow 'face 'font-lock-keyword-face)))
    (if (not chamomile/eshell-full-prompt)
        arrow-str
      (let* ((bg (chamomile/eshell--pill-bg))
             (remote (file-remote-p default-directory))
             (pwd (abbreviate-file-name (eshell/pwd)))
             (short-pwd (if (>= (length pwd) 36)
                            (concat "…" (car (last (split-string pwd "/" t))))
                          pwd))
             (dir-fg (chamomile/eshell--theme-color 'font-lock-type-face :foreground "cyan"))
             (git-fg (chamomile/eshell--theme-color 'font-lock-string-face :foreground "yellow"))
             (host-fg (chamomile/eshell--theme-color 'font-lock-constant-face :foreground "magenta"))
             (err-fg (chamomile/eshell--theme-color 'error :foreground "red"))
             (branch (and (fboundp 'vc-git-working-branch)
                          (ignore-errors (vc-git-working-branch))))
             (status (or eshell-last-command-status 0))
             (pills
              (delq nil
                    (list
                     (when remote
                       (chamomile/eshell--pill
                        bg host-fg
                        (concat (or (file-remote-p default-directory 'user) (user-login-name))
                                "@"
                                (or (file-remote-p default-directory 'host) (system-name)))))
                     (chamomile/eshell--pill
                      bg dir-fg
                      (concat (chamomile/eshell--icon #'nerd-icons-codicon "nf-cod-folder")
                              short-pwd))
                     (when branch
                       (chamomile/eshell--pill
                        bg git-fg
                        (concat (chamomile/eshell--icon #'nerd-icons-codicon "nf-cod-git_branch" "git:")
                                branch)))
                     (when (> status 0)
                       (chamomile/eshell--pill
                        bg err-fg
                        (format "✘ %d" status)))))))
        (concat (string-join pills " ") " " arrow-str)))))

(defun chamomile/eshell-toggle-prompt ()
  "Toggle between the single-line pill prompt and minimal prompt in Eshell."
  (interactive)
  (setq chamomile/eshell-full-prompt (not chamomile/eshell-full-prompt))
  (when (derived-mode-p 'eshell-mode)
    (eshell-reset)))

(defun chamomile/eshell-sync-history ()
  "Flush this session's new history and reload the merged history file."
  (when (and (not noninteractive) (bound-and-true-p eshell-history-file-name))
    (eshell-write-history eshell-history-file-name t)
    (eshell-read-history eshell-history-file-name t)))

(defun chamomile/eshell-pick-history ()
  "Search unique, time-ordered Eshell history across sessions via Vertico."
  (interactive)
  (unless (derived-mode-p 'eshell-mode)
    (user-error "Run this command inside an Eshell buffer"))
  (when (bound-and-true-p eshell-history-file-name)
    (eshell-write-history eshell-history-file-name t))
  (let* ((bol (save-excursion (eshell-bol) (point)))
         (eol (point))
         (current-input (buffer-substring-no-properties bol eol))
         (history-file (and (bound-and-true-p eshell-history-file-name)
                            (expand-file-name eshell-history-file-name
                                            eshell-directory-name)))
         (from-file (when (and history-file (file-exists-p history-file))
                      (with-temp-buffer
                        (insert-file-contents-literally history-file)
                        (nreverse
                         (mapcar (lambda (s) (subst-char-in-string ?\177 ?\n s))
                                 (split-string (buffer-string) "\n" t))))))
         (from-rings (cl-loop for buf in (buffer-list)
                              when (with-current-buffer buf (derived-mode-p 'eshell-mode))
                              append (with-current-buffer buf
                                       (when (bound-and-true-p eshell-history-ring)
                                         (ring-elements eshell-history-ring)))))
         (entries (seq-uniq (seq-filter (lambda (s) (and s (not (string-empty-p s))))
                                        (append from-file from-rings))))
         (table (completion-table-with-metadata
                 entries
                 '((display-sort-function . identity)
                   (cycle-sort-function . identity))))
         (selection (completing-read "Eshell History: " table nil t current-input)))
    (when selection
      (delete-region bol eol)
      (insert selection))))

(defvar chamomile/eshell-ls-file-keymap
  (let ((map (make-sparse-keymap)))
    (keymap-set map "RET" #'chamomile/eshell-ls-find-file)
    (keymap-set map "<return>" #'chamomile/eshell-ls-find-file)
    (keymap-set map "<mouse-1>" #'chamomile/eshell-ls-find-file)
    (keymap-set map "D" #'chamomile/eshell-ls-delete-file)
    map)
  "Keymap active on entries listed by `eshell/ls'.")

(defun chamomile/eshell-ls-file-at-point ()
  "Return the file path attached to the Eshell listing at point."
  (get-text-property (point) 'chamomile/eshell-file))

(defun chamomile/eshell-ls-find-file ()
  "Open the Eshell listing at point."
  (interactive)
  (when-let* ((file (chamomile/eshell-ls-file-at-point)))
    (find-file file)))

(defun chamomile/eshell-ls-delete-file ()
  "Move the Eshell listing at point to the trash after confirmation."
  (interactive)
  (when-let* ((file (chamomile/eshell-ls-file-at-point)))
    (when (y-or-n-p (format "Move to trash: %s? " file))
      (delete-file file 'trash))))

(defun chamomile/eshell-ls-annotate (file)
  "Decorate `eshell-ls-annotate' entry FILE with nerd-icons and click bindings."
  (let* ((name (car file))
         (is-dir (eq (cadr file) t))
         (perms (nth 9 file))
         (is-exec (and (stringp perms) (string-match-p "x" perms)))
         (icon (if (and (display-graphic-p) (require 'nerd-icons nil t))
                   (concat (if is-dir
                               (nerd-icons-icon-for-dir name)
                             (nerd-icons-icon-for-file name))
                           " ")
                 ""))
         (suffix (cond (is-dir "/")
                       (is-exec "*")
                       (t "")))
         (full (expand-file-name name default-directory))
         (display (propertize (concat icon name suffix)
                              'chamomile/eshell-file full
                              'mouse-face 'highlight
                              'help-echo (concat "RET/click: open " name "  D: trash")
                              'keymap chamomile/eshell-ls-file-keymap)))
    (cons display (cdr file))))

(defun chamomile/eshell-cat-with-font-lock (orig-fun &rest args)
  "Print a single regular file with font-lock highlighting; else call ORIG-FUN."
  (if (and (= (length args) 1)
           (stringp (car args))
           (file-regular-p (car args)))
      (let* ((filename (car args))
             (existing (get-file-buffer filename))
             (buffer (find-file-noselect filename)))
        (eshell-print
         (with-current-buffer buffer
           (font-lock-ensure)
           (let ((contents (buffer-string)))
             (remove-text-properties 0 (length contents) '(read-only nil) contents)
             contents)))
        (unless existing
          (kill-buffer buffer))
        nil)
    (apply orig-fun args)))

(defun chamomile/eshell-cat-with-images (orig-fun &rest args)
  "Display supported image files inline in GUI Eshell buffers."
  (if (and (display-graphic-p)
           args
           (seq-every-p (lambda (arg)
                          (and (stringp arg)
                               (file-exists-p arg)
                               (image-supported-file-p arg)))
                        args))
      (with-temp-buffer
        (insert "\n")
        (dolist (path args)
          (let ((spec (create-image (expand-file-name path)
                                    (image-supported-file-p path)
                                    nil :max-width 350)))
            (insert-image spec))
          (insert "\n"))
        (buffer-string))
    (apply orig-fun args)))

(defun chamomile/eshell-setup ()
  "Configure scrolling, TERM, and convenient local keys for Eshell."
  (setq-local scroll-conservatively 0
              scroll-margin 0)
  (setenv "TERM" "xterm-256color")
  (keymap-local-set "C-c l" #'chamomile/eshell-pick-history)
  (keymap-local-set "C-c t" #'chamomile/eshell-toggle-prompt)
  (keymap-local-set "C-l" (lambda () (interactive) (eshell/clear 1))))

(defun chamomile/eshell-toggle ()
  "Toggle the bottom Eshell side drawer window."
  (interactive)
  (let* ((buf-name (if (boundp 'eshell-buffer-name) eshell-buffer-name "*eshell*"))
         (buf (get-buffer buf-name))
         (win (and buf (get-buffer-window buf))))
    (if win
        (if (one-window-p)
            (bury-buffer buf)
          (delete-window win))
      (if buf
          (pop-to-buffer buf)
        (eshell)))))

;; Eshell: toggle a 25%-height bottom shell drawer with C-c e.
(use-package eshell
  :ensure nil
  :commands (eshell eshell-mode)
  :bind ("C-c e" . chamomile/eshell-toggle)
  :hook ((eshell-mode . chamomile/eshell-setup)
         (eshell-directory-change . chamomile/eshell-z-record)
         (eshell-post-command . chamomile/eshell-sync-history))
  :custom
  (eshell-history-size 100000)
  (eshell-hist-ignoredups t)
  (eshell-history-append t)
  :init
  (add-to-list 'display-buffer-alist
               '("\\`\\*eshell\\*\\'"
                 (display-buffer-in-side-window)
                 (side . bottom)
                 (window-height . 0.25)))
  ;; Wire submodule hooks lazily so both `eshell' and `eshell-mode' pick them up.
  (with-eval-after-load 'em-prompt
    (require 'vc-git)
    (setq eshell-prompt-regexp "^[^❯$\n]*[❯$] "
          eshell-prompt-function #'chamomile/eshell-prompt))
  (with-eval-after-load 'em-term
    (setq eshell-visual-subcommands
          '(("podman" "run" "exec" "attach" "top" "logs" "stats" "compose")
            ("docker" "run" "exec" "attach" "top" "logs" "stats" "compose")
            ("jj" "resolve" "squash" "split"))
          eshell-visual-commands
          '("vi" "vim" "nvim" "screen" "tmux" "top" "htop" "btm"
            "less" "more" "lazygit" "lazydocker" "ssh" "psql" "mutt" "neomutt")))
  (with-eval-after-load 'em-dirs
    (advice-add 'eshell/cd :around #'chamomile/eshell-cd-or-z))
  (with-eval-after-load 'em-ls
    (advice-add 'eshell-ls-annotate :filter-return #'chamomile/eshell-ls-annotate))
  (with-eval-after-load 'em-unix
    (advice-add 'eshell/cat :around #'chamomile/eshell-cat-with-font-lock)
    (advice-add 'eshell/cat :around #'chamomile/eshell-cat-with-images)))

;;;; Projects

(defun chamomile/project-refresh-dashboard ()
  "Refresh an existing Dashboard after updating the known project list."
  (when (and (boundp 'dashboard-buffer-name)
             (get-buffer dashboard-buffer-name))
    (with-current-buffer dashboard-buffer-name
      (dashboard-insert-startupify-lists t))))

(defun chamomile/project-add ()
  "Remember the current project and refresh Dashboard without opening it.
Outside a project, prompt for a project directory.  Only its root path is saved."
  (interactive)
  (require 'project)
  (let* ((project (project-current t))
         (root (abbreviate-file-name (project-root project))))
    (project-remember-project project)
    (unless (member root (project-known-project-roots))
      (user-error "Project is excluded from the known project list: %s" root))
    (chamomile/project-refresh-dashboard)
    (message "Remembered project: %s" root)))

(defun chamomile/project-forget (root)
  "Forget project ROOT and refresh Dashboard, leaving all files untouched."
  (interactive
   (progn
     (require 'project)
     (unless (project-known-project-roots)
       (user-error "No known projects"))
     (list (project-prompt-project-dir "Forget project: " nil t))))
  (require 'project)
  (when (y-or-n-p (format "Remove from project list: %s? " root))
    (project-forget-project root)
    (chamomile/project-refresh-dashboard)))

;; Built-in project.el: manage known project roots under C-c p while keeping C-x p intact.
(use-package project
  :ensure nil
  :bind (("C-c p p" . project-switch-project)
         ("C-c p a" . chamomile/project-add)
         ("C-c p d" . chamomile/project-forget))
  :config
  (dolist (marker '("Cargo.toml" "build.zig" "CMakeLists.txt"
                    "GNUmakefile" "makefile" "Makefile" "go.mod"))
    (add-to-list 'project-vc-extra-root-markers marker)))

;;;; File and text lookup (FFAP and rgrep)

;; C-c f g: recursively grep for the active region, or prompt when no region is selected.
(defun chamomile/rgrep-selected (beg end)
  "Search for the active region with rgrep, or prompt when there is no region."
  (interactive (if (use-region-p)
                   (list (region-beginning) (region-end))
                 (list (point) (point))))
  (if (= beg end)
      (call-interactively #'rgrep)
    (rgrep (buffer-substring-no-properties beg end) "*" default-directory)))

(keymap-global-set "C-c f g" #'chamomile/rgrep-selected)

;; FFAP: detect file paths and C/C++ #include headers at point; open in another window via C-c f o.
(defun chamomile/get-gcc-cpp-include-dirs ()
  "Return include directories of the newest installed GCC C++ standard library."
  (let ((base-dir "/usr/include/c++"))
    (when (file-directory-p base-dir)
      (when-let* ((version (car (sort (directory-files base-dir nil "^[0-9]+\\(\\.[0-9]+\\)*$")
                                      (lambda (a b) (version< b a))))))
        (let ((directory (expand-file-name version base-dir)))
          (seq-filter #'file-directory-p
                      (list directory
                            (expand-file-name "x86_64-pc-linux-gnu" directory)
                            (expand-file-name "backward" directory))))))))

(use-package ffap
  :ensure nil
  :defer t
  :init
  ;; Never ping hostnames that look like domain names during ffap lookups.
  (setq ffap-machine-p-known 'reject)
  :config
  (setq ffap-c-path
        (append '("/usr/include" "/usr/local/include")
                (chamomile/get-gcc-cpp-include-dirs))))

(defun chamomile/find-file-at-point ()
  "Open a C/C++ header or the file at point in another window."
  (interactive)
  (require 'ffap)
  (let ((header (save-excursion
                  (beginning-of-line)
                  (when (looking-at "[ \t]*#[ \t]*include[ \t]*[<\"]\\([^>\"\n]+\\)[>\"]")
                    (match-string-no-properties 1)))))
    (if header
        (if-let* ((file (locate-file header (cons default-directory ffap-c-path))))
            (find-file-other-window file)
          (message "Header not found in ffap-c-path: %s" header))
      ;; Outside #include lines, guess from the actual cursor position rather than the line start.
      (let ((file (ffap-guesser)))
        (if (and file (file-exists-p file))
            (find-file-other-window file)
          (call-interactively #'find-file-other-window))))))

(keymap-global-set "C-c f o" #'chamomile/find-file-at-point)

;;;; Web browsing (EWW)

;; SHR: keep HTML rendering crisp against dark themes and comfortable to read.
(use-package shr
  :ensure nil
  :defer t
  :custom
  (shr-use-colors nil)
  (shr-use-fonts nil)
  (shr-max-width 88)
  (shr-image-animate nil)
  (shr-cookie-policy 'same-origin))

;; Highlight <pre> code blocks in EWW / SHR HTML rendering on demand.
(use-package shr-tag-pre-highlight
  :after shr
  :config
  (add-to-list 'shr-external-rendering-functions
               '(pre . shr-tag-pre-highlight)))

(defun chamomile/eww-setup ()
  "Configure soft wrapping and comfortable line spacing for EWW buffers."
  (visual-line-mode 1)
  (setq-local line-spacing 0.15))

(defun chamomile/eww-open-at-point ()
  "Open URL at point in EWW, or prompt for a URL/search query."
  (interactive)
  (if-let* ((url (thing-at-point 'url t)))
      (eww url)
    (call-interactively #'eww)))

;; EWW: built-in lightweight web browser, loaded on demand.
(use-package eww
  :ensure nil
  :commands (eww eww-list-bookmarks eww-open-file)
  :bind (("C-c w w" . eww)
         ("C-c w b" . eww-list-bookmarks)
         ("C-c w o" . chamomile/eww-open-at-point)
         :map eww-mode-map
         ("j" . next-line)
         ("k" . previous-line)
         ("O" . eww-browse-with-external-browser))
  :hook (eww-mode . chamomile/eww-setup)
  :custom
  (eww-auto-rename-buffer 'title)
  (eww-search-prefix "https://duckduckgo.com/html/?q=")
  (eww-header-line-format "%t: %u")
  (eww-download-directory "~/Downloads/"))

(provide 'init-navigation)
;;; init-navigation.el ends here
