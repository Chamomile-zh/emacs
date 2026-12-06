;;; init-ui.el --- Theme, fonts and display defaults -*- lexical-binding: t; -*-

;;;; 主题

;; Doom Themes：Solarized Dark 高对比配色，启动时应用避免首帧闪过默认主题。
(use-package doom-themes
  :config
  (load-theme 'doom-solarized-dark-high-contrast t)
  ;; Org 相关 face 的 doom 风格美化（随 org 懒加载）。
  (with-eval-after-load 'org
    (doom-themes-org-config)))

;;;; GUI 字体

(defun chamomile/setup-fonts ()
  "Use installed monospace and CJK fonts in the selected GUI frame."
  (when (display-graphic-p)
    ;; 只查询一次系统字体列表，避免重复调用 fontconfig。
    (let ((families (font-family-list))
          (frame (selected-frame)))
      ;; 主等宽字体（检查项与实际使用的字族保持一致）。
      (when (member "LigaMonaco Nerd Font" families)
        (set-face-attribute 'default frame
                            :family "LigaMonaco Nerd Font"
                            :height 120
                            :weight 'regular))
      ;; 为 CJK 文字指定字体，其他符号照常回退。
      (when (member "Noto Sans CJK SC" families)
        (dolist (script '(han kana cjk-misc bopomofo))
          (set-fontset-font t script (font-spec :family "Noto Sans CJK SC")
                            frame 'prepend))))))

;; 普通 GUI 和 daemon 后续新建的 GUI frame 都需要字体；终端跳过。
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'server-after-make-frame-hook #'chamomile/setup-fonts)

;;;; 状态栏

;; Git 行数统计：只缓存当前文件已保存内容相对 HEAD 的变化。
;; 与行边标记独立，状态栏重绘时不启动 Git。
(defvar-local chamomile/git-line-stat nil
  "状态栏显示的 Git 增删行数缓存。")
;; 允许状态栏保留此变量的文本属性，否则增删行数的颜色会被过滤。
(put 'chamomile/git-line-stat 'risky-local-variable t)

(defun chamomile/update-git-line-stat ()
  "更新当前文件相对 HEAD 的已保存增删行数。"
  (let ((stat
         (when (and buffer-file-name
                    (not (file-remote-p buffer-file-name))
                    (eq (vc-backend buffer-file-name) 'Git))
           (let ((default-directory (file-name-directory buffer-file-name))
                 (file (file-name-nondirectory buffer-file-name)))
             (with-temp-buffer
               ;; 直接调用 Git，路径按字面值处理；二进制文件没有行数。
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
    ;; equal 不比较文本属性，因此同时检查属性，确保重新求值后颜色生效。
    (unless (equal-including-properties stat chamomile/git-line-stat)
      (setq chamomile/git-line-stat stat)
      (force-mode-line-update))))

(defun chamomile/update-git-line-stat-after-magit ()
  "刷新当前 Magit 仓库中已开启统计的文件。"
  (when-let* ((root (magit-toplevel))
              ((not (file-remote-p root))))
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (and (memq #'chamomile/update-git-line-stat after-save-hook)
                   buffer-file-name
                   (string-prefix-p root buffer-file-name))
          (chamomile/update-git-line-stat))))))

(defun chamomile/enable-git-line-stat ()
  "为 Git 已跟踪的本地文件启用状态栏行数统计。"
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (add-hook 'after-save-hook #'chamomile/update-git-line-stat nil t)
    (add-hook 'after-revert-hook #'chamomile/update-git-line-stat nil t)
    (chamomile/update-git-line-stat)))

;; Doom Modeline：在初始化完成后再启用，略微减轻启动过程负担。
(use-package doom-modeline
  :hook (after-init . doom-modeline-mode)
  :init
  (setq doom-modeline-height 28
        doom-modeline-icon t
        doom-modeline-minor-modes t)
  ;; 通过 misc-info 段显示：新增为绿色，删除为红色，配色跟随主题。
  (add-to-list 'mode-line-misc-info 'chamomile/git-line-stat 'append)
  (add-hook 'find-file-hook #'chamomile/enable-git-line-stat 20)
  (with-eval-after-load 'magit
    (add-hook 'magit-post-refresh-hook #'chamomile/update-git-line-stat-after-magit)))

;;;; 按键提示

;; Which-Key（内置）：按下前缀键停顿 0.5 秒后，在底部列出后续可用快捷键。
;; 启动后空闲 1 秒再加载启用，不占用启动时间。
(use-package which-key
  :ensure nil
  :defer 1
  :init
  (setq which-key-idle-delay 0.5)
  :config
  (which-key-mode 1))



;;;; 滚动与行号

;; 小步滚动；左侧显示相对行号，底部显示当前列号。
(setq scroll-step 1
      scroll-conservatively 10000
      display-line-numbers-type 'relative)
(column-number-mode 1)
(global-display-line-numbers-mode 1)

;;;; 启动 Dashboard

;; Dashboard：启动时显示主页，含 Logo、最近文件、项目和书签。
;; 移除 agenda 项，避免启动时强制加载 Org 与 org-agenda。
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
  ;; 启动时不显示 *scratch*，改用 Dashboard 主页。
  (dashboard-setup-startup-hook))

(provide 'init-ui)
;;; init-ui.el ends here
