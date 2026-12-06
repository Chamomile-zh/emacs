;;; init-org.el --- Org agenda, capture and clipboard links -*- lexical-binding: t; -*-

;;;; Org 核心与共享日程目录

(defvar chamomile/org-agenda-dir (expand-file-name "~/Documents/Agenda/")
  "Directory for Org agenda and captured tasks.")

(defun chamomile/org-ensure-agenda-directory ()
  "Create the agenda directory if it does not yet exist."
  (make-directory chamomile/org-agenda-dir t))

;; Org：编辑 .org 文件、记录完成时间并配置 Markdown 导出。
;; 打开普通 .org 文件不需要加载 Agenda、Capture 或剪贴板插件。
(use-package org
  :ensure nil
  :defer t
  :init
  (setq org-export-backends '(md)
        org-log-done 'time
        org-startup-indented t)
  :config
  (setq org-agenda-files (list chamomile/org-agenda-dir)
        ;; 配合 Agenda 的 personal / work 视图，C-c C-q 后单键打标签
        org-tag-alist '(("personal" . ?p)
                        ("work" . ?w))
        ;; 日志与计时收入 :LOGBOOK: 抽屉
        org-log-into-drawer t
        ;; Refile 跨文件归档 + 适配 Vertico 一次性模糊补全
        org-refile-targets '((org-agenda-files :maxlevel . 3))
        org-refile-use-outline-path 'file
        org-outline-path-complete-in-steps nil
        ;; 编辑手感与外观
        org-return-follows-link t
        org-hide-emphasis-markers t
        org-special-ctrl-a/e t
        org-M-RET-may-split-line '((default . nil))
        ;; 代码块不强制多缩进两格
        org-edit-src-content-indentation 0)

  ;; 支持 <s TAB 快速插入代码块
  (require 'org-tempo))

;; Org Modern：给 Org 缓冲区现代排版外观（纯显示，不改动文件内容）。
;; 随 org 一起懒加载，首次打开 .org 时才启用。
;;(use-package org-modern
;;  :after org
;;  :config
;;  (global-org-modern-mode 1))

;; Org Modern：给 Org 缓冲区现代排版外观（纯显示，不改动文件内容）。
;; 仅在首次打开 .org 文件或 Agenda 时按需加载，不拖慢启动。
(use-package org-modern
  :hook ((org-mode . org-modern-mode)
         (org-agenda-finalize . org-modern-agenda))
  :config
  ;; 隐藏前导星号，定义各级标题行字符
  (setq org-modern-hide-stars 'leading
        org-modern-star ["◉" "○" "✸" "✳" "◈" "◇" "✿" "❀" "✜"]
        org-modern-label-border 1
        org-modern-table-vertical 2
        org-modern-table-horizontal 0
        ;; 代码块左边加上一条竖边线
        org-modern-block-fringe t
        ;; 属性标签不由 org-modern 接管
        org-modern-block-name nil
        org-modern-keyword nil)

  ;; 复选框美化
  (setq org-modern-checkbox
        '((?X . #("▢✓" 0 2 (composition ((2)))))
          (?- . #("▢–" 0 2 (composition ((2)))))
          (?\s . #("▢" 0 1 (composition ((1)))))))

  ;; 列表符号美化
  (setq org-modern-list
        '((?- . "•")
          (?+ . "◦")
          (?* . "▹")))

  ;; 仅在 Org 缓冲区内增加行距（如果希望全局生效，改回 setq-default）
  (add-hook 'org-mode-hook (lambda () (setq-local line-spacing 0.1))))


(add-hook 'org-mode-hook #'visual-line-mode)
(setq org-startup-indented t)

;; 用 MOVE_COUNTER 属性记录任务被推迟的次数。
(defun chamomile/org-increment-move-counter ()
  "Increment the MOVE_COUNTER property of the current Org heading."
  (interactive)
  (require 'org)
  (let* ((name "MOVE_COUNTER")
         (count (string-to-number (or (org-entry-get (point) name) "0"))))
    (org-entry-put (point) name (number-to-string (1+ count))))
  nil)

;; C-x p w：复制当前 Org 标题的纯文本，不带 TODO 状态和标签。
(defun chamomile/org-get-heading-name ()
  "Return the current Org heading without TODO keywords or tags."
  (require 'org)
  (nth 4 (org-heading-components)))

(defun chamomile/org-kill-heading-name-save ()
  "Copy the current Org heading text to the kill ring."
  (interactive)
  (when-let* ((name (chamomile/org-get-heading-name)))
    (kill-new name)
    (message "Kill \"%s\"" name)))

(keymap-global-set "C-x p w" #'chamomile/org-kill-heading-name-save)

;;;; 议程、捕获与计时

;; Org Agenda：C-x a 打开议程菜单，首次使用时创建日程目录。
(use-package org-agenda
  :ensure nil
  :bind ("C-x a" . org-agenda)
  :config
  (chamomile/org-ensure-agenda-directory)
  ;; 在议程分发菜单中按 u / p / w，分别打开未排期、个人和工作视图。
  (setq org-agenda-custom-commands
        '(("u" "Unscheduled" tags "+personal-SCHEDULED={.+}-DEADLINE={.+}/!+TODO"
           ((org-agenda-sorting-strategy '(priority-down))))
          ("p" "Personal" ((agenda "" ((org-agenda-tag-filter-preset (list "+personal"))))))
          ("w" "Work" ((agenda "" ((org-agenda-tag-filter-preset (list "+work")))))))))

;; Org Capture：C-c c 打开任务捕获菜单，任务写入日程目录中的 Tasks.org。
(use-package org-capture
  :ensure nil
  :bind ("C-c c" . org-capture)
  :config
  (chamomile/org-ensure-agenda-directory)
  (let ((tasks-file (expand-file-name "Tasks.org" chamomile/org-agenda-dir)))
    ;; p 记录普通任务；大写 K 只在展开模板时加载 org-cliplink。
    (setq org-capture-templates
          `(("p" "Capture task" entry (file ,tasks-file)
             "* TODO %?\n  SCHEDULED: %t\n")
            ("K" "Cliplink capture task" entry (file ,tasks-file)
             "* TODO %(org-cliplink-capture) \n  SCHEDULED: %t\n" :empty-lines 1)))))

;; Org Clock：C-c C-x j 跳回当前正在计时的任务。
(use-package org-clock
  :ensure nil
  :bind ("C-c C-x j" . org-clock-jump-to-current-clock))

;;;; 剪贴板链接

;; Org Cliplink：读取剪贴板 URL 和网页标题；C-x p i 插入普通 Org 链接。
;; 不用 :after org，启动后马上有键位，但按下或展开捕获模板时才加载插件。
(use-package org-cliplink
  :commands (org-cliplink-capture org-cliplink-retrieve-title)
  :bind ("C-x p i" . org-cliplink))

;; C-x p t：在光标处插入一个带网页链接的 TODO。
(defun chamomile/cliplink-task ()
  "Insert a TODO item with the title of the URL on the clipboard."
  (interactive)
  (org-cliplink-retrieve-title
   (substring-no-properties (current-kill 0))
   (lambda (url title)
     (insert (if title
                 (concat "* TODO " title "\n  [[" url "][" title "]]")
               (concat "* TODO " url "\n  [[" url "]]"))))))

(keymap-global-set "C-x p t" #'chamomile/cliplink-task)

(provide 'init-org)
;;; init-org.el ends here
