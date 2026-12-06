;;; init-navigation.el --- Navigation, windows, search and Git -*- lexical-binding: t; -*-

;;;; 文件、缓冲区和命令选择



;;;; Git

;; Magit：C-x g 打开当前仓库的状态与操作面板，首次使用才加载。
(use-package magit
  :bind ("C-x g" . magit-status))

;; Diff-hl：在行号旁标记 Git 改动；状态栏统计见 init-ui.el。
;; C-x v [ / C-x v ] 跳到上一处 / 下一处改动，C-x v * 查看当前改动。
(defun chamomile/enable-git-gutter ()
  "为 Git 已跟踪的本地文件启用行边改动标记。"
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (diff-hl-mode 1)))

(use-package diff-hl
  :commands diff-hl-mode
  :init
  ;; 等 VC 刷新状态后再启用，确保首次打开就会安排绘制标记。
  ;; 只处理 Git 已跟踪的本地文件，Markdown 也适用。
  (add-hook 'find-file-hook #'chamomile/enable-git-gutter 20)
  :config
  ;; Magit 刷新时同步更新行边标记。
  (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh))

;;;; 窗口管理

;; Ace Window：多窗口时用主行字母直接跳转或操作窗口，首次按键才加载。
(defun chamomile/aw-kill-buffer-and-window (window)
  "Kill the buffer in WINDOW and delete WINDOW."
  (with-selected-window window
    (kill-buffer-and-window)))

(use-package ace-window
  :bind (("M-o" . ace-window)
         ([remap other-window] . ace-window))
  :init
  (setq aw-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l)
        aw-scope 'frame
        aw-background t)
  :config
  ;; X + 窗口字母：关闭指定窗口并杀掉其 Buffer（放在 :config 中保持懒加载）。
  (add-to-list 'aw-dispatch-alist
               '(?X chamomile/aw-kill-buffer-and-window "Kill Buffer and Window"))
  :custom-face
  (aw-leading-char-face ((t (:foreground "#dc322f" :height 3.0 :weight bold)))))

;; ;; Windmove：Shift + 方向键切换到对应方向的窗口，首次使用才加载。
;; (use-package windmove
;;   :ensure nil
;;   :bind (("S-<left>" . windmove-left)
;;          ("S-<right>" . windmove-right)
;;          ("S-<up>" . windmove-up)
;;          ("S-<down>" . windmove-down)))

;; ;; Winner：C-c <left> / C-c <right> 撤销 / 重做窗口布局。
;; ;; 从启动就启用，才能记录第一次撤销之前的布局。
;; (use-package winner
;;   :ensure nil
;;   :defer 1
;;   :config
;;   (winner-mode 1))

;;;; Eshell

;; Eshell：内置 shell（M-x eshell 打开）。
;; 让 eshell 作为侧边窗口在页面下方打开，而不是占满整个界面。
;; 若想调整高度，改 window-height（0.3 表示占 Frame 高度的 30%）。
(use-package eshell
  :ensure nil
  :defer t
  :init
  (add-to-list 'display-buffer-alist
               '("\\`\\*eshell\\*\\'"
                 (display-buffer-in-side-window)
                 (side . bottom)
                 (window-height . 0.25)))
  :config
  ;; 带颜色的简洁提示符：蓝色路径 + 高亮箭头
  (setq eshell-prompt-regexp "^[^❯\n]*❯ "
        eshell-prompt-function
        (lambda ()
          (concat
           (propertize (abbreviate-file-name (eshell/pwd)) 'face 'font-lock-keyword-face)
           (propertize " ❯ " 'face 'font-lock-constant-face)))))

;;;; 目录浏览

;; Dired：Emacs 内置文件管理器。C-x d 打开目录，C-x C-j 定位当前文件。
;; 默认显示权限、大小和时间等详情；按 ( 可切换显示。
;; 目录优先，并用另一个 Dired 窗口的目录作为复制 / 移动目标。
(use-package dired
  :ensure nil
  :init
  (setq dired-dwim-target t
        dired-listing-switches "-alh --group-directories-first"
        dired-recursive-copies 'always
        dired-recursive-deletes 'top)
  :bind (:map dired-mode-map
              ("b" . dired-up-directory) ; 返回上一级，保留原来的 ^
              ("C-c C-e" . wdired-change-to-wdired-mode))) ; 编辑文件名，C-c C-c 提交

;;;; 项目、搜索与跳转

;; 内置 project.el：除了 Git 等版本控制标记，也认最近的语言构建文件。
;; C-x p g 从识别出的项目根搜索；这里只登记选项，不提前加载 project.el。
(with-eval-after-load 'project
  (dolist (marker '("Cargo.toml" "build.zig" "CMakeLists.txt"
                    "GNUmakefile" "makefile" "Makefile" "go.mod"))
    (add-to-list 'project-vc-extra-root-markers marker)))

;; C-c s：递归搜索选区内容；无选区时提示输入搜索条件。
(defun chamomile/rgrep-selected (beg end)
  "Search for the active region with rgrep, or prompt when there is no region."
  (interactive (if (use-region-p)
                   (list (region-beginning) (region-end))
                 (list (point) (point))))
  (if (= beg end)
      (call-interactively #'rgrep)
    (rgrep (buffer-substring-no-properties beg end) "*" default-directory)))

(keymap-global-set "C-c s" #'chamomile/rgrep-selected)

;; C-c i m：用 Imenu 跳到当前缓冲区内的函数、类型或其他条目。
(keymap-global-set "C-c i m" #'imenu)

;; FFAP：从光标处识别路径；C-x C-g 在另一个窗口打开，也支持 C/C++ 头文件。
;; 第一次被 Ido 或文件跳转命令用到时，才扫描系统头文件目录。
(defun chamomile/get-gcc-cpp-include-dirs ()
  "Return the include paths of the newest GCC C++ headers on this system."
  (let ((base-dir "/usr/include/c++"))
    (when (file-directory-p base-dir)
      (when-let* ((version (car (sort (directory-files base-dir nil "^[0-9]+\\(\\.[0-9]+\\)*$")
                                      #'version>))))
        (let ((directory (expand-file-name version base-dir)))
          (seq-filter #'file-directory-p
                      (list directory
                            (expand-file-name "x86_64-pc-linux-gnu" directory)
                            (expand-file-name "backward" directory))))))))

(use-package ffap
  :ensure nil
  :defer t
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
      ;; 非 #include 行必须从实际光标位置猜测，不要从行首猜。
      (let ((file (ffap-guesser)))
        (if (and file (file-exists-p file))
            (find-file-other-window file)
          (call-interactively #'find-file-other-window))))))

(keymap-global-set "C-x C-g" #'chamomile/find-file-at-point)

;;;; Vertico 与 Consult

;; Vertico：轻量竖向补全 UI，是 Consult 的推荐搭档。
;; 接管 completing-read（原来由 ido-everywhere 处理），C-x C-f / C-x b 仍走 ido。
;; 它是全局补全 UI，必须在启动时启用、无法懒加载（官方推荐写法就是 :init）。
;;;; Vertico、Orderless 与 Consult

;; Vertico：接管所有补全（包括 C-x C-f、C-x b、M-x）。
;; 默认已支持 C-n / C-p 切换候选。
(use-package vertico
  :init
  (vertico-mode 1))

;; Vertico 内置扩展：找文件时获得接近 Ido 的目录体验
;; （RET 进入目录，Backspace 按整级目录删除）。
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;; Savehist（内置）：记录 M-x 和各类补全历史，Vertico 会自动把常用项排在前面。
;; 直接替代原来的 smex，路径已在 early-init.el 中指向 cache/history。
(use-package savehist
  :ensure nil
  :init
  (savehist-mode 1))

;; Orderless：替代原来 ido-enable-flex-matching 的模糊匹配，支持空格分隔乱序匹配。
;; 如果不想多装一个包，也可以删掉这段，改用内置的 (setq completion-styles '(flex basic))。
 (setq completion-styles '(flex basic))
;; (use-package orderless
;;   :init
;;   (setq completion-styles '(orderless basic)
;;         completion-category-defaults nil
;;         completion-category-overrides '((file (styles partial-completion)))))

;; Consult：顺手把 C-x b 也交给 consult-buffer（带实时预览，同时列出最近文件和书签）。
(use-package consult
  :bind (("C-x b" . consult-buffer)          ; 替代原 ido 的切换缓冲区
         ("C-x r b" . consult-bookmark)
         ("C-x M-:" . consult-complex-command)
         (:map goto-map
               ("g" . consult-goto-line)
               ("M-g" . consult-goto-line)
               ("i" . consult-imenu)
               ("m" . consult-mark)
               ("o" . consult-outline))
         (:map search-map
               ("l" . consult-line)
               ("r" . consult-ripgrep)
               ("g" . consult-grep)
               ("d" . consult-find)))
  :config
  ;; 关闭切换 buffer 时的自动预览，避免频繁触发大文件或特殊 buffer（如 egfx-browser）重绘
  (consult-customize
   consult-buffer
   consult-buffer-other-window
   consult-buffer-other-frame
   consult-project-buffer
   :preview-key nil))

;;;; 原生浏览器（egfx-browser）

;; EGFX Browser：从官方源自动安装，仅在首次按键或调用命令时懒加载。
;; 首次安装后执行一次 M-x egfx-install-native 下载预编译原生模块即可。
;; EGFX Browser：从官方源自动安装，Profile 与下载目录统一收敛到 cache/ 下。
(use-package egfx-browser
  :bind ("C-c b" . egfx-browser-open)
  :init
  (let ((egfx-cache-dir (expand-file-name "cache/egfx-browser/" user-emacs-directory)))
    (setq egfx-browser-profile-directory (expand-file-name "profile/" egfx-cache-dir)
          egfx-browser-download-directory (expand-file-name "downloads/" egfx-cache-dir))))


(provide 'init-navigation)
;;; init-navigation.el ends here
