;;; init-org.el --- Org agenda, capture and clipboard links -*- lexical-binding: t; -*-

;;;; Org core and shared agenda directory

(defvar chamomile/org-agenda-dir (expand-file-name "~/org/")
  "Directory for Org agenda and captured tasks.")

(defun chamomile/org-ensure-agenda-directory ()
  "Create the agenda directory if it does not yet exist."
  (make-directory chamomile/org-agenda-dir t))

;; Org: edit .org files, log completion times, and configure Markdown export.
;; Opening an ordinary .org file need not load Agenda, Capture, or clipboard packages.
(use-package org
  :ensure nil
  :defer t
  :init
  (setq org-directory chamomile/org-agenda-dir
        org-default-notes-file (expand-file-name "tasks.org" chamomile/org-agenda-dir)
        org-export-backends '(md)
        org-log-done 'time
        org-startup-indented t)
  :config
  (setq org-agenda-files (list chamomile/org-agenda-dir)
        ;; Use single-key tags after C-c C-q for the personal / work agenda views.
        org-tag-alist '(("personal" . ?p)
                        ("work" . ?w))
        ;; Store logs and clock entries in the :LOGBOOK: drawer.
        org-log-into-drawer t
        ;; Refile across files with single-step fuzzy completion through Vertico.
        org-refile-targets '((org-agenda-files :maxlevel . 3))
        org-refile-use-outline-path 'file
        org-outline-path-complete-in-steps nil
        ;; Editing behavior and appearance.
        org-return-follows-link t
        org-pretty-entities t
        org-hide-emphasis-markers t
        org-special-ctrl-a/e t
        org-M-RET-may-split-line '((default . nil))
        ;; Do not add two extra spaces of indentation inside source blocks.
        org-src-content-indentation 0)

  ;; Support <s TAB for quick source block insertion.
  (require 'org-tempo))

;; Org Modern: modern typography for Org buffers without changing file contents.
;; Load on the first Org file or agenda visit to avoid slowing startup.
(use-package org-modern
  :hook ((org-mode . org-modern-mode)
         (org-agenda-finalize . org-modern-agenda))
  :config
  ;; Hide leading stars and define heading symbols for each level.
  (setq org-modern-hide-stars 'leading
        org-modern-star ["◉" "○" "✸" "✳" "◈" "◇" "✿" "❀" "✜"]
        org-modern-label-border 1
        org-modern-table-vertical 2
        org-modern-table-horizontal 0
        ;; Add a vertical fringe line to the left of source blocks.
        org-modern-block-fringe t
        ;; Leave property labels outside org-modern's control.
        org-modern-block-name nil
        org-modern-keyword nil)

  ;; Style checkboxes.
  (setq org-modern-checkbox
        '((?X . #("▢✓" 0 2 (composition ((2)))))
          (?- . #("▢–" 0 2 (composition ((2)))))
          (?\s . #("▢" 0 1 (composition ((1)))))))

  ;; Style list bullets.
  (setq org-modern-list
        '((?- . "•")
          (?+ . "◦")
          (?* . "▹"))))

(defun chamomile/org-electric-pair-inhibit (char)
  "Do not auto-pair `<' in Org buffers so `<s' and `<src' templates expand cleanly."
  (if (char-equal char ?<)
      t
    (electric-pair-default-inhibit char)))

(defun chamomile/org-mode-setup ()
  "Configure soft wrapping, line spacing, and electric-pair behavior in Org buffers."
  (visual-line-mode 1)
  (setq-local line-spacing 0.1
              electric-pair-inhibit-predicate #'chamomile/org-electric-pair-inhibit))

(add-hook 'org-mode-hook #'chamomile/org-mode-setup)

;; Track how often a task is postponed using the MOVE_COUNTER property.
(defun chamomile/org-increment-move-counter ()
  "Increment the MOVE_COUNTER property of the current Org heading."
  (interactive)
  (require 'org)
  (let* ((name "MOVE_COUNTER")
         (count (string-to-number (or (org-entry-get (point) name) "0"))))
    (org-entry-put (point) name (number-to-string (1+ count))))
  nil)

;; C-c o h: copy the current Org heading as plain text without TODO keywords or tags.
(defun chamomile/org-get-heading-name ()
  "Return the current Org heading without TODO keywords or tags."
  (require 'org)
  (nth 4 (org-heading-components)))

(defun chamomile/org-kill-heading-name-save ()
  "Copy the current Org heading text to the kill ring."
  (interactive)
  (when-let* ((name (chamomile/org-get-heading-name)))
    (kill-new name)
    (message "Copied heading: \"%s\"" name)))

(keymap-global-set "C-c o h" #'chamomile/org-kill-heading-name-save)

;;;; Agenda, capture, and clocking

;; Org Agenda: C-c o a opens the agenda dispatcher; create the agenda directory on first use.
(use-package org-agenda
  :ensure nil
  :bind ("C-c o a" . org-agenda)
  :config
  (chamomile/org-ensure-agenda-directory)
  ;; In the agenda dispatcher, u / p / w opens unscheduled, personal, or work views.
  (setq org-agenda-custom-commands
        '(("u" "Unscheduled" tags "+personal-SCHEDULED={.+}-DEADLINE={.+}/!+TODO"
           ((org-agenda-sorting-strategy '(priority-down))))
          ("p" "Personal" ((agenda "" ((org-agenda-tag-filter-preset (list "+personal"))))))
          ("w" "Work" ((agenda "" ((org-agenda-tag-filter-preset (list "+work")))))))))

;; Org Capture: C-c o c opens templates rooted in the shared Org directory.
(use-package org-capture
  :ensure nil
  :bind ("C-c o c" . org-capture)
  :config
  (chamomile/org-ensure-agenda-directory)
  ;; Do not create a bookmark for the last captured entry.
  (setq org-bookmark-names-plist
        (plist-put (copy-sequence org-bookmark-names-plist) :last-capture nil))
  (let ((tasks-file (expand-file-name "tasks.org" chamomile/org-agenda-dir))
        (diary-file (expand-file-name "diary.org" chamomile/org-agenda-dir))
        (meetings-file (expand-file-name "meetings.org" chamomile/org-agenda-dir))
        (work-file (expand-file-name "work.org" chamomile/org-agenda-dir)))
    ;; Keep all templates in one list; repeated setq forms would replace earlier entries.
    ;; p and K retain the original quick-capture workflows; t prompts for a date.
    (setq org-capture-templates
          `(("p" "Capture task" entry (file ,tasks-file)
             "* TODO %?\n  SCHEDULED: %t\n")
            ("K" "Cliplink capture task" entry (file ,tasks-file)
             "* TODO %(org-cliplink-capture) \n  SCHEDULED: %t\n" :empty-lines 1)
            ("t" "待办事项" entry (file+headline ,tasks-file "收件箱")
             "* TODO %?\n  SCHEDULED: %^t\n  %a")
            ("d" "日记条目" entry (file+olp+datetree ,diary-file)
             "* %?\n  创建于 %U\n\n  %i")
            ;; Keep nested heading stars at column zero so Org recognizes the hierarchy.
            ("m" "会议记录" entry (file+headline ,meetings-file "会议")
             "* 会议: %^{会议主题}\n  %T\n  参与者: %^{参与者}\n\n** 议程\n%?\n\n** 行动项\n- [ ] ")
            ;; Keep the work tag and prompt for additional tags directly on the heading.
            ("w" "工作任务" entry (file+headline ,work-file "任务")
             "* TODO %^{任务描述} :work:%^g\n  :PROPERTIES:\n  :CATEGORY: work\n  :Effort: %^{工作量|0:30|1:00|2:00|4:00}\n  :END:\n  %a")))))

;; Org Clock: C-c o j jumps to the task currently being clocked.
(use-package org-clock
  :ensure nil
  :bind ("C-c o j" . org-clock-jump-to-current-clock))

;;;; Clipboard links

;; Org Cliplink: read the clipboard URL and page title; C-c o l inserts an Org link.
;; Avoid :after org: register keys at startup, but load only on invocation or template expansion.
(use-package org-cliplink
  :commands (org-cliplink-capture org-cliplink-retrieve-title)
  :bind ("C-c o l" . org-cliplink))

;; C-c o t: insert a TODO item with a titled web link from the clipboard at point.
(defun chamomile/cliplink-task ()
  "Insert a TODO item with the title of the URL on the clipboard."
  (interactive)
  (org-cliplink-retrieve-title
   (substring-no-properties (current-kill 0))
   (lambda (url title)
     (insert (if title
                 (concat "* TODO " title "\n  [[" url "][" title "]]")
               (concat "* TODO " url "\n  [[" url "]]"))))))

(keymap-global-set "C-c o t" #'chamomile/cliplink-task)

;; Preload Org and org-modern in the background after Emacs is idle post-startup.
(add-hook 'emacs-startup-hook
          (lambda ()
            (run-with-idle-timer
             2 nil
             (lambda ()
               (let ((inhibit-message t))
                 (require 'org nil t)
                 (require 'org-modern nil t))))))


(provide 'init-org)
;;; init-org.el ends here
