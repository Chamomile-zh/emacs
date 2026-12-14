;;; init-ui.el --- Theme, fonts and display defaults -*- lexical-binding: t; -*-
;;; Commentary:

;;;; Theme

;; Doom Themes: apply high-contrast Solarized Dark at startup to avoid a default-theme flash.
(use-package doom-themes
  :config
  (load-theme 'doom-solarized-dark-high-contrast t)
  ;; Apply Doom styling to Org faces when Org loads.
  (with-eval-after-load 'org
    (doom-themes-org-config)))

;;;; GUI fonts

(defun chamomile/setup-fonts (&optional frame)
  "Use installed monospace and CJK fonts in GUI FRAME or the selected frame."
  (let ((frame (or frame (selected-frame))))
    (when (display-graphic-p frame)
      ;; Query installed font families once to avoid repeated fontconfig calls.
      (let ((families (font-family-list frame)))
        ;; Main monospace font; apply to both existing and future GUI frames.
        (when (member "Ioskeley Mono" families)
          (set-face-attribute 'default nil
                              :family "Ioskeley Mono"
                              :height 120
                              :weight 'regular))
        ;; Assign a CJK font while preserving normal fallback for other symbols.
        (when (member "Noto Sans CJK SC" families)
          (dolist (script '(han kana cjk-misc bopomofo))
            (set-fontset-font t script (font-spec :family "Noto Sans CJK SC")
                              frame 'prepend)))))))

;; Set fonts for initial GUI frames and later frames (C-x 5 2 and daemon); skip terminals.
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'after-make-frame-functions #'chamomile/setup-fonts)

;;;; Mode line

;; Git line counts: cache only the current file's saved changes relative to HEAD.
;; Keep this independent of gutter indicators; never launch Git during mode-line redraws.
(defvar-local chamomile/git-line-stat nil
  "Cached Git insertion and deletion counts displayed in the mode line.")
;; Preserve this variable's text properties in the mode line so its colors are not stripped.
(put 'chamomile/git-line-stat 'risky-local-variable t)

(defun chamomile/update-git-line-stat ()
  "Update the current file's saved insertion and deletion counts relative to HEAD."
  (let ((stat
         (when (and buffer-file-name
                    (not (file-remote-p buffer-file-name))
                    (eq (vc-backend buffer-file-name) 'Git))
           (let ((default-directory (file-name-directory buffer-file-name))
                 (file (file-name-nondirectory buffer-file-name)))
             (with-temp-buffer
               ;; Call Git directly with literal paths; binary files have no line counts.
               (when (eq 0 (process-file "git" nil '(t nil) nil "--literal-pathspecs"
                                         "diff" "--no-ext-diff" "--no-textconv"
                                         "--numstat" "HEAD" "--" file))
                 (goto-char (point-min))
                 (when (looking-at "\\([0-9]+\\)\t\\([0-9]+\\)\t")
                   (let ((added (string-to-number (match-string 1)))
                         (removed (string-to-number (match-string 2))))
                     (unless (and (zerop added) (zerop removed))
                       (concat "  "
                               (propertize (format "+%d" added)
                                           'face 'doom-modeline-info)
                               " "
                               (propertize (format "-%d" removed)
                                           'face 'doom-modeline-urgent)))))))))))
    ;; Compare text properties too, unlike equal, so colors take effect after reevaluation.
    (unless (equal-including-properties stat chamomile/git-line-stat)
      (setq chamomile/git-line-stat stat)
      (force-mode-line-update))))

(defun chamomile/update-git-line-stat-after-magit ()
  "Refresh files with enabled line counts in the current Magit repository."
  (when-let* ((root (magit-toplevel))
              ((not (file-remote-p root))))
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (and (memq #'chamomile/update-git-line-stat after-save-hook)
                   buffer-file-name
                   (string-prefix-p root buffer-file-name))
          (chamomile/update-git-line-stat))))))

(defun chamomile/enable-git-line-stat ()
  "Enable mode-line line counts for a local file tracked by Git."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (add-hook 'after-save-hook #'chamomile/update-git-line-stat nil t)
    (add-hook 'after-revert-hook #'chamomile/update-git-line-stat nil t)
    (chamomile/update-git-line-stat)))

;; Doom Modeline: enable after initialization to reduce startup work slightly.
(use-package doom-modeline
  :hook (after-init . doom-modeline-mode)
  :init
  (setq doom-modeline-height 28
        doom-modeline-icon t
        doom-modeline-minor-modes t)
  ;; Display through misc-info: green additions and red deletions, following the theme.
  (add-to-list 'mode-line-misc-info 'chamomile/git-line-stat 'append)
  (add-hook 'find-file-hook #'chamomile/enable-git-line-stat 20)
  (with-eval-after-load 'magit
    (add-hook 'magit-post-refresh-hook #'chamomile/update-git-line-stat-after-magit)))

;;;; Key hints

;; Built-in Which-Key: list available continuations after a 0.5-second pause on a prefix key.
;; Load and enable after one idle second to keep it off the startup path.
(use-package which-key
  :ensure nil
  :defer 1
  :init
  (setq which-key-idle-delay 0.5)
  :config
  ;; Name custom prefix maps without changing their actual bindings.
  (which-key-add-key-based-replacements
    "C-c p" "Projects"
    "C-c p a" "add-project"
    "C-c p d" "delete-project"
    "C-c p p" "switch-project"
    "C-c S" "Session"
    "C-c S s" "save-session"
    "C-c S l" "restore-session"
    "C-c S d" "delete-session"
    "C-c S u" "update-current-session"
    "C-c i" "Navigation"
    "C-c i m" "locate-function-or-symbol"
    "C-c &" "Snippets"
    "C-c e" "toggle-eshell"
    "C-c d" "buffer-diagnostics"
    "C-c D" "project-diagnostics"
    "C-c f" "format-buffer"
    "C-c s" "rgrep-search"
    "C-c o" "open-file-at-point"
    "C-c w" "delete-trailing-whitespace"
    "C-c C-x" "Org tools"
    "C-x p" "Projects / Org link")
  (which-key-mode 1))



;;;; Scrolling and line numbers

;; Scroll in small steps; show relative line numbers in editing buffers and column in mode line.
(setq scroll-step 1
      scroll-conservatively 10000
      display-line-numbers-type 'relative)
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
      (insert (propertize "\n    No saved sessions. Use C-c S s to save."
                          'face 'dashboard-no-items-face)))))

;; Dashboard: show a startup page with a logo, sessions, recent files, projects, and bookmarks.
;; Omit agenda items to avoid loading Org and org-agenda at startup.
(use-package dashboard
  :config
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
