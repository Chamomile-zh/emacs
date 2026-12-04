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
    ;; Maple Mono 用于代码；没有安装时保留 Emacs 的默认字族。
    (when (member "Maple Mono" (font-family-list))
      (set-face-attribute 'default (selected-frame)
                          ;:fmaily "Maple Mono"
                          ;:family "Sarasa Term SC"
                          :family "LigaMonaco Nerd Font"
                          :height 120
                          :weight 'regular))
    ;; 普通 Maple Mono 不含中文。只为 CJK 文字指定字体，其他符号照常回退。
    (when (member "Noto Sans CJK SC" (font-family-list))
      (dolist (script '(han kana cjk-misc bopomofo))
        (set-fontset-font t script (font-spec :family "Noto Sans CJK SC")
                          (selected-frame) 'prepend)))))

;; 普通 GUI 和 daemon 后续新建的 GUI frame 都需要字体；终端跳过。
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'server-after-make-frame-hook #'chamomile/setup-fonts)

;;;; 状态栏

;; Doom Modeline：更美观的状态栏，配合 doom-themes 与 Nerd Font 图标。
(use-package doom-modeline
  :init
  (setq doom-modeline-height 28
        doom-modeline-icon t
        doom-modeline-minor-modes t)
  :config
(doom-modeline-mode 1)
)

;;;; 滚动与行号

;; 小步滚动；左侧显示相对行号，底部显示当前列号。
(setq scroll-step 1
      scroll-conservatively 10000)
(setq display-line-numbers-type 'relative)
(column-number-mode 1)
(global-display-line-numbers-mode 1)

;;;; 启动 Dashboard

;; Dashboard：启动时显示主页，含 Logo、最近文件、项目、书签和日程。
(use-package dashboard
  :config
  (setq dashboard-startup-banner
        (expand-file-name "./assets/Tomoyo.png" user-emacs-directory)
        dashboard-center-content t
        dashboard-image-banner-max-height 250
        ;; 图片正下方的欢迎语。
        dashboard-banner-logo-title "Welcome back，Chamomile"
        ;; 底部固定显示这句话。
        dashboard-footer-messages '("就算是开玩笑也请不要这样说")
        dashboard-items '((recents . 5)
                          (projects . 5)
                          (bookmarks . 5)
                          (agenda . 5)))
  ;; 启动时不显示 *scratch*，改用 Dashboard 主页。
  (dashboard-setup-startup-hook))

(provide 'init-ui)
;;; init-ui.el ends here
