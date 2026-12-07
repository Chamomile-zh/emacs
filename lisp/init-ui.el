;;; init-ui.el --- Theme, fonts and display defaults -*- lexical-binding: t; -*-

;;;; Theme

;; Doom Themes: apply high-contrast Solarized Dark at startup to avoid a default-theme flash.
(use-package doom-themes
  :config
  (load-theme 'doom-solarized-dark-high-contrast t)
  ;; Apply Doom styling to Org faces when Org loads.
  (with-eval-after-load 'org
    (doom-themes-org-config)))

;;;; GUI fonts

(defun chamomile/setup-fonts ()
  "Use installed monospace and CJK fonts in the selected GUI frame."
  (when (display-graphic-p)
    ;; Query installed font families once to avoid repeated fontconfig calls.
    (let ((families (font-family-list))
          (frame (selected-frame)))
      ;; Main monospace font; check the same family that will be applied.
      (when (member "LigaMonaco Nerd Font" families)
        (set-face-attribute 'default frame
                            :family "LigaMonaco Nerd Font"
                            :height 120
                            :weight 'regular))
      ;; Assign a CJK font while preserving normal fallback for other symbols.
      (when (member "Noto Sans CJK SC" families)
        (dolist (script '(han kana cjk-misc bopomofo))
          (set-fontset-font t script (font-spec :family "Noto Sans CJK SC")
                            frame 'prepend))))))

;; Set fonts for ordinary GUI frames and later daemon frames; skip terminals.
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'server-after-make-frame-hook #'chamomile/setup-fonts)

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
  (which-key-mode 1))



;;;; Scrolling and line numbers

;; Scroll in small steps; show relative line numbers and the current column in the mode line.
(setq scroll-step 1
      scroll-conservatively 10000
      display-line-numbers-type 'relative)
(column-number-mode 1)
(global-display-line-numbers-mode 1)

;;;; Startup dashboard

;; Dashboard: show a startup page with a logo, recent files, projects, and bookmarks.
;; Omit agenda items to avoid loading Org and org-agenda at startup.
(use-package dashboard
  :config
  (setq dashboard-startup-banner
        (expand-file-name "assets/Tomoyo.png" user-emacs-directory)
        dashboard-center-content t
        dashboard-image-banner-max-height 250
        dashboard-banner-logo-title "Welcome back，Chamomile"
        dashboard-footer-messages '("就算是开玩笑也请不要这样说")
        dashboard-items '((recents . 5)
                          (projects . 5)
                          (bookmarks . 5)))
  ;; Show the dashboard at startup instead of *scratch*.
  (dashboard-setup-startup-hook))

(provide 'init-ui)
;;; init-ui.el ends here
