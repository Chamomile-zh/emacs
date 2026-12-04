;;; init-navigation.el --- Navigation, windows, search and Git -*- lexical-binding: t; -*-

;;;; 文件、缓冲区和命令选择

;; Ido：模糊选择文件和缓冲区；仅接管 C-x C-f、C-x b。
;; completing-read 交给下方的 Vertico 处理（Consult 依赖标准补全 API）。
(use-package ido
  :ensure nil
  :init
  (setq ido-enable-flex-matching t
        ido-use-filename-at-point 'guess
        ido-create-new-buffer 'always)
  :config
  (ido-mode 1))

;; Ido Vertical：把候选改成纵向列表，C-n / C-p 选择下一项 / 上一项。
(use-package ido-vertical-mode
  :init
  (setq ido-vertical-define-keys 'C-n-and-C-p-only)
  :config
  (ido-vertical-mode 1))

;; Smex：记忆命令使用记录，首次调用时加载。
(use-package smex
  :bind (("M-x" . smex)                       ; 搜索所有命令
         ("M-X" . smex-major-mode-commands))) ; 搜索当前主模式的命令

;;;; Git

;; Magit：C-x g 打开当前仓库的状态与操作面板，首次使用才加载。
(use-package magit
  :bind ("C-x g" . magit-status))

;; Diff-hl：在行号旁标记 Git 改动；这里也集中维护状态栏的 +N -M 统计。
;; C-x v [ / C-x v ] 跳到上一处 / 下一处改动，C-x v * 查看当前改动。
(defvar-local chamomile/git-line-stat nil
  "Cached Git line counts displayed in the mode line.")

;; 状态栏只读取缓存，不在重绘时启动 Git。
(add-to-list 'mode-line-misc-info 'chamomile/git-line-stat 'append)

(defun chamomile/update-git-line-stat ()
  "Cache the current file's saved insertions and deletions relative to HEAD."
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
                       (format "  +%d -%d" added removed))))))))))
    (unless (equal stat chamomile/git-line-stat)
      (setq chamomile/git-line-stat stat)
      (force-mode-line-update))))

(defun chamomile/update-git-line-stat-after-magit ()
  "Refresh cached counts for open files in the current Magit repository."
  (when-let* ((root (magit-toplevel))
              ((not (file-remote-p root))))
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (and (bound-and-true-p diff-hl-mode)
                   buffer-file-name
                   (string-prefix-p root buffer-file-name))
          (chamomile/update-git-line-stat))))))

(defun chamomile/enable-git-gutter ()
  "Show Git change indicators and line counts for the current tracked file."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (diff-hl-mode 1)
    (add-hook 'after-save-hook #'chamomile/update-git-line-stat nil t)
    (add-hook 'after-revert-hook #'chamomile/update-git-line-stat nil t)
    (chamomile/update-git-line-stat)))

(use-package diff-hl
  :commands diff-hl-mode
  :init
  ;; 等 VC 刷新状态后再启用，确保首次打开就会安排绘制标记。
  ;; 只处理 Git 已跟踪的本地文件，Markdown 也适用。
  (add-hook 'find-file-hook #'chamomile/enable-git-gutter 20)
  :config
  ;; Magit 刷新时同步更新行边标记和状态栏统计。
  (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh)
  (add-hook 'magit-post-refresh-hook #'chamomile/update-git-line-stat-after-magit))

;;;; 窗口管理

;; Windmove：Shift + 方向键切换到对应方向的窗口，首次使用才加载。
(use-package windmove
  :ensure nil
  :bind (("S-<left>" . windmove-left)
         ("S-<right>" . windmove-right)
         ("S-<up>" . windmove-up)
         ("S-<down>" . windmove-down)))

;; Winner：C-c <left> / C-c <right> 撤销 / 重做窗口布局。
;; 从启动就启用，才能记录第一次撤销之前的布局。
(use-package winner
  :ensure nil
  :config
  (winner-mode 1))

;;;; Eshell

;; Eshell：内置 shell（M-x eshell 打开）。
;; 让 eshell 作为侧边窗口在页面下方打开，而不是占满整个界面。
;; 若想调整高度，改 window-height（0.3 表示占 Frame 高度的 30%）。
(use-package eshell
  :ensure nil
  :init
  (add-to-list 'display-buffer-alist
               '("\\`\\*eshell\\*\\'"
                 (display-buffer-in-side-window)
                 (side . bottom)
                 (window-height . 0.25))))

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
(use-package vertico
  :init
  (vertico-mode 1))

;; Consult：基于 completing-read 的搜索 / 跳转命令，带实时预览。
;; 用 :bind 懒加载：首次按下对应键时才真正加载 consult。
;; 注意：全局绑定（"C-x …"）要放在 :map 块之前，否则会被漏掉。
(use-package consult
  :bind (("C-x r b" . consult-bookmark)      ; 书签列表（带预览）
         ("C-x M-:" . consult-complex-command)
         ;; M-g 跳转
         (:map goto-map
               ("g" . consult-goto-line)   ; M-g g 跳转行号（带预览）
               ("M-g" . consult-goto-line) ; M-g M-g 同上
               ("i" . consult-imenu)       ; M-g i 当前文件函数 / 符号
               ("m" . consult-mark)        ; M-g m 本地标记
               ("o" . consult-outline))    ; M-g o 大纲标题
         ;; M-s 搜索
         (:map search-map
               ("l" . consult-line)        ; M-s l 当前缓冲区行搜索
               ("r" . consult-ripgrep)     ; M-s r 项目级 ripgrep 搜索
               ("g" . consult-grep)        ; M-s g 项目级 grep 搜索
               ("d" . consult-find)))      ; M-s d 按文件名查找
  :init
  ;; 输入任意内容都实时预览候选
  (setq consult-preview-key 'any))

(provide 'init-navigation)
;;; init-navigation.el ends here
