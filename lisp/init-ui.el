;;; init-ui.el --- Theme, fonts, mode line, key hints, and dashboard -*- lexical-binding: t; -*-

;;;; Theme

;; Keep Zenburn available for switching, with the darker background override ready
;; before `load-theme' loads `zenburn-theme.el'.
(use-package zenburn-theme
  :defer t
  :init
  (setq zenburn-override-colors-alist '(("zenburn-bg" . "#383838"))))

;; Vendored Crafters theme (Material Palenight on built-in Modus >= 5).
;; Load eagerly to avoid startup flash.
(add-to-list 'custom-theme-load-path
             (expand-file-name "vendor" user-emacs-directory))
(load-theme 'emacs-solo-crafters t)

(defun chamomile/switch-theme (theme)
  "Disable active themes and load THEME cleanly without leftover face overrides."
  (interactive
   (list (intern (completing-read "Switch theme: "
                                  (mapcar #'symbol-name (custom-available-themes))
                                  nil t))))
  (mapc #'disable-theme custom-enabled-themes)
  (load-theme theme t))
;;;; GUI fonts

(defun chamomile/setup-fonts (&optional frame)
  "Configure default monospace font and CJK fallback font for FRAME."
  (when (display-graphic-p frame)
    (with-selected-frame (or frame (selected-frame))
      ;; Pick the first available Latin monospace font by priority.
      (let ((mono-font (seq-find (lambda (f) (find-font (font-spec :name f)))
                                 '("Ioskeley Mono" "Maple Mono NF CN" "Iosevka" "JetBrains Mono" "monospace"))))
        (when mono-font
          (set-face-attribute 'default frame :family mono-font :height 115)))

      ;; CJK fallback font.
      (let ((cjk-font (seq-find (lambda (f) (find-font (font-spec :name f)))
                                '("LXGW WenKai GB Screen" "Noto Sans CJK SC" "WenQuanYi Micro Hei"))))
        (when cjk-font
          (dolist (charset '(kana han symbol cjk-misc bopomofo))
            (set-fontset-font t charset (font-spec :family cjk-font) frame 'prepend)))))))
;; Set fonts for initial GUI frames and later frames (C-x 5 2 and daemon); skip terminals.
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'after-make-frame-functions #'chamomile/setup-fonts)


;;Icons  and minimal modeline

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

;;;; Key hints (Which-Key)

;; Built-in Which-Key: show available continuations after a 0.5s pause on any prefix.
;; Defer by one idle second to keep initialization off the startup path.
;; Prefix labels start with "+" so groups stand out from direct commands.
(use-package which-key
  :ensure nil
  :defer 1
  :init
  (setq which-key-idle-delay 0.5)
  :config
  (which-key-add-key-based-replacements
    ;; Code: LSP actions, diagnostics, build, whitespace, and snippets.
    "C-c c"   "+Code"
    "C-c c a" "code actions"
    "C-c c R" "rename symbol"
    "C-c c f" "format buffer"
    "C-c c o" "organize imports"
    "C-c c i" "find implementation"
    "C-c c t" "find type definition"
    "C-c c h" "hover docs"
    "C-c c I" "toggle inlay hints"
    "C-c c q" "reconnect server"
    "C-c c d" "buffer diagnostics"
    "C-c c D" "project diagnostics"
    "C-c c c" "compile"
    "C-c c r" "recompile"
    "C-c c w" "clean trailing whitespace"
    "C-c c s" "insert snippet"
    "C-c c n" "new snippet"
    ;; Window layout history (Winner).
    "C-c <left>"  "winner undo"
    "C-c <right>" "winner redo"
    ;; Debug: built-in GDB-MI layout and GUD stepping commands.
    "C-c d"   "+Debug"
    "C-c d d" "start gdb"
    "C-c d w" "toggle many windows"
    "C-c d r" "restore windows"
    "C-c d b" "set breakpoint"
    "C-c d t" "temp breakpoint"
    "C-c d x" "remove breakpoint"
    "C-c d n" "next (step over)"
    "C-c d s" "step (step into)"
    "C-c d o" "finish (step out)"
    "C-c d c" "continue"
    "C-c d u" "run until line"
    "C-c d p" "print expr at point"
    ;; Eshell: quick bottom drawer toggle.
    "C-c e"   "toggle eshell"
    ;; Find: open paths/headers, jump to symbols, and search text or files.
    "C-c f"   "+Find"
    "C-c f o" "open file/header at point"
    "C-c f i" "imenu symbols"
    "C-c f l" "search lines in buffer"
    "C-c f r" "ripgrep in project"
    "C-c f g" "rgrep selection"
    "C-c f f" "find files"
    ;; Multi-cursor: mnemonic access alongside C-> / C-< direct triggers.
    "C-c m"   "+Multi-cursor"
    "C-c m l" "edit lines"
    "C-c m a" "mark all matches"
    "C-c m n" "mark next match"
    "C-c m p" "mark previous match"
    ;; Org: agenda, capture, clocking, clipboard links, and heading helpers.
    "C-c o"   "+Org"
    "C-c o a" "agenda"
    "C-c o c" "capture"
    "C-c o j" "jump to active clock"
    "C-c o l" "insert clipboard link"
    "C-c o t" "insert clipboard task"
    "C-c o h" "copy heading title"
    ;; Project: manage known project roots for project.el and Dashboard.
    "C-c p"   "+Project"
    "C-c p p" "switch project"
    "C-c p a" "add project"
    "C-c p d" "forget project"
    ;; Session: manual named desktop snapshots.
    "C-c s"   "+Session"
    "C-c s s" "save session"
    "C-c s l" "load session"
    "C-c s u" "update current session"
    "C-c s d" "delete session"
    ;; Web: built-in EWW browser.
    "C-c w"   "+Web"
    "C-c w w" "open url or search"
    "C-c w b" "bookmarks"
    "C-c w o" "open url at point"
    ;; Built-in and secondary prefixes.
    "C-c &"   "+Snippets (default)"
    "C-x p"   "+Project (built-in)"
    "M-g"     "+Goto"
    "M-g g"   "goto line"
    "M-g M-g" "goto line"
    "M-g i"   "imenu symbols"
    "M-g m"   "jump to mark"
    "M-g o"   "outline heading"
    "M-s"     "+Search"
    "M-s l"   "search lines"
    "M-s r"   "ripgrep"
    "M-s g"   "grep"
    "M-s d"   "find files")
  (which-key-mode 1))

;;;; Scrolling and line numbers

;; Scroll smoothly without random jumps; avoid redrawing cursors/regions in inactive windows.
(setq scroll-step 1
      scroll-conservatively 10000
      fast-but-imprecise-scrolling t
      auto-window-vscroll nil
      scroll-preserve-screen-position t
      highlight-nonselected-windows nil
      display-line-numbers-type 'relative)
(setq-default cursor-in-non-selected-windows nil)
(column-number-mode 1)
(dolist (hook '(prog-mode-hook text-mode-hook conf-mode-hook))
  (add-hook hook #'display-line-numbers-mode))

;;;; Startup dashboard

(defun chamomile/dashboard-jump-to-section (heading)
  "Move to the first line below the dashboard section HEADING."
  (goto-char (point-min))
  (unless (search-forward heading nil t)
    (user-error "Dashboard section not found: %s" heading))
  (forward-line 1)
  (back-to-indentation))

(defun chamomile/dashboard-jump-to-sessions ()
  "Jump to the dashboard Sessions section, even when it is empty."
  (interactive)
  (chamomile/dashboard-jump-to-section "Sessions:"))

(defun chamomile/dashboard-jump-to-bookmarks ()
  "Jump to the dashboard Bookmarks section, even when it is empty."
  (interactive)
  (chamomile/dashboard-jump-to-section "Bookmarks:"))

(defun chamomile/dashboard-insert-sessions (list-size)
  "Insert up to LIST-SIZE named sessions as one-click restore buttons."
  (dashboard-insert-heading "Sessions:"
                            (when dashboard-show-shortcuts
                              (dashboard-get-shortcut 'sessions)))
  (let ((sessions (dashboard-subseq (chamomile/session-list) list-size)))
    (if sessions
        (dolist (name sessions)
          (let ((session name))
            (insert "\n    ")
            (widget-create 'item
                           :tag session
                           :session-name session
                           :action (lambda (&rest _) (chamomile/session-load session))
                           :button-face 'dashboard-items-face
                           :mouse-face 'highlight
                           :button-prefix ""
                           :button-suffix ""
                           :format "%[%t%]")))
      (insert (propertize "\n    No saved sessions. Use C-c s s to save."
                          'face 'dashboard-no-items-face)))))

;; Dashboard: show a startup page with a logo, sessions, recent files, projects, and bookmarks.
;; Omit agenda items to avoid loading Org and org-agenda at startup.
(use-package dashboard
  :config
  ;; Keep system debug sources and TRAMP remote paths out of recent files.
  (with-eval-after-load 'recentf
    (dolist (re '("\\`/usr/src/debug/" "/debuginfod_client/"
                  "\\`/\\(?:ssh\\|su\\|sudo\\):"))
      (add-to-list 'recentf-exclude re)))
  (setq dashboard-startup-banner
        (expand-file-name "assets/Tomoyo.png" user-emacs-directory)
        dashboard-center-content t
        dashboard-image-banner-max-height 250
        dashboard-banner-logo-title "Welcome back，Chamomile"
        dashboard-footer-messages '("就算是开玩笑也请不要这么说")
        dashboard-init-info
        (lambda ()
          (format "GNU Emacs %s started in %s"
                  emacs-version
                  (emacs-init-time)))
        dashboard-projects-backend 'project-el
        dashboard-items '((recents . 5)
                          (projects . 5)
                          (sessions . 5)
                          (bookmarks . 5)))
  (setf (alist-get 'sessions dashboard-item-shortcuts) "s"
        (alist-get 'bookmarks dashboard-item-shortcuts) "b")
  ;; Search headings because Dashboard's built-in section index skips custom sections.
  (keymap-set dashboard-mode-map "s" #'chamomile/dashboard-jump-to-sessions)
  (keymap-set dashboard-mode-map "b" #'chamomile/dashboard-jump-to-bookmarks)
  (add-to-list 'dashboard-item-generators '(sessions . chamomile/dashboard-insert-sessions))
  ;; Show the dashboard at startup instead of *scratch*.
  (dashboard-setup-startup-hook))

(provide 'init-ui)
;;; init-ui.el ends here
