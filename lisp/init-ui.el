;;; init-ui.el --- Theme, fonts and display defaults -*- lexical-binding: t; -*-

;;;; 主题

;; Gruvbox Theme：启动时应用深色配色，避免首帧闪过默认主题。
(use-package gruvbox-theme
  :config
  (load-theme 'gruvbox-dark-medium t))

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
                          :height 140
                          :weight 'regular))
    ;; 普通 Maple Mono 不含中文。只为 CJK 文字指定字体，其他符号照常回退。
    (when (member "Noto Sans CJK SC" (font-family-list))
      (dolist (script '(han kana cjk-misc bopomofo))
        (set-fontset-font t script (font-spec :family "Noto Sans CJK SC")
                          (selected-frame) 'prepend)))))

;; 普通 GUI 和 daemon 后续新建的 GUI frame 都需要字体；终端跳过。
(add-hook 'after-init-hook #'chamomile/setup-fonts)
(add-hook 'server-after-make-frame-hook #'chamomile/setup-fonts)

;;;; 滚动与行号

;; 小步滚动；左侧显示相对行号，底部显示当前列号。
(setq scroll-step 1
      scroll-conservatively 10000)
(setq display-line-numbers-type 'relative)
(column-number-mode 1)
(global-display-line-numbers-mode 1)

(provide 'init-ui)
;;; init-ui.el ends here
