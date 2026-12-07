;;; init-org.el --- Org agenda, capture and clipboard links -*- lexical-binding: t; -*-

;;;; Org core and shared agenda directory

(defvar chamomile/org-agenda-dir (expand-file-name "~/Documents/Agenda/")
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
  (setq org-export-backends '(md)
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
        org-hide-emphasis-markers t
        org-special-ctrl-a/e t
        org-M-RET-may-split-line '((default . nil))
        ;; Do not add two extra spaces of indentation inside source blocks.
        org-edit-src-content-indentation 0)

  ;; Support <s TAB for quick source block insertion.
  (require 'org-tempo))

;; Org Modern: modern typography for Org buffers without changing file contents.
;; Load with Org and enable on the first .org visit.
;;(use-package org-modern
;;  :after org
;;  :config
;;  (global-org-modern-mode 1))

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
          (?* . "▹")))

  ;; Increase line spacing only in Org buffers; use setq-default for a global setting.
  (add-hook 'org-mode-hook (lambda () (setq-local line-spacing 0.1))))


(add-hook 'org-mode-hook #'visual-line-mode)
(setq org-startup-indented t)

;; Track how often a task is postponed using the MOVE_COUNTER property.
(defun chamomile/org-increment-move-counter ()
  "Increment the MOVE_COUNTER property of the current Org heading."
  (interactive)
  (require 'org)
  (let* ((name "MOVE_COUNTER")
         (count (string-to-number (or (org-entry-get (point) name) "0"))))
    (org-entry-put (point) name (number-to-string (1+ count))))
  nil)

;; C-x p w: copy the current Org heading as plain text without TODO keywords or tags.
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

;;;; Agenda, capture, and clocking

;; Org Agenda: C-x a opens the agenda menu; create the agenda directory on first use.
(use-package org-agenda
  :ensure nil
  :bind ("C-x a" . org-agenda)
  :config
  (chamomile/org-ensure-agenda-directory)
  ;; In the agenda dispatcher, u / p / w opens unscheduled, personal, or work views.
  (setq org-agenda-custom-commands
        '(("u" "Unscheduled" tags "+personal-SCHEDULED={.+}-DEADLINE={.+}/!+TODO"
           ((org-agenda-sorting-strategy '(priority-down))))
          ("p" "Personal" ((agenda "" ((org-agenda-tag-filter-preset (list "+personal"))))))
          ("w" "Work" ((agenda "" ((org-agenda-tag-filter-preset (list "+work")))))))))

;; Org Capture: C-c c opens task capture; save tasks to Tasks.org in the agenda directory.
(use-package org-capture
  :ensure nil
  :bind ("C-c c" . org-capture)
  :config
  (chamomile/org-ensure-agenda-directory)
  (let ((tasks-file (expand-file-name "Tasks.org" chamomile/org-agenda-dir)))
    ;; p captures ordinary tasks; uppercase K loads org-cliplink only when expanding the template.
    (setq org-capture-templates
          `(("p" "Capture task" entry (file ,tasks-file)
             "* TODO %?\n  SCHEDULED: %t\n")
            ("K" "Cliplink capture task" entry (file ,tasks-file)
             "* TODO %(org-cliplink-capture) \n  SCHEDULED: %t\n" :empty-lines 1)))))

;; Org Clock: C-c C-x j jumps to the task currently being clocked.
(use-package org-clock
  :ensure nil
  :bind ("C-c C-x j" . org-clock-jump-to-current-clock))

;;;; Clipboard links

;; Org Cliplink: read the clipboard URL and page title; C-x p i inserts an Org link.
;; Avoid :after org: register keys at startup, but load only on invocation or template expansion.
(use-package org-cliplink
  :commands (org-cliplink-capture org-cliplink-retrieve-title)
  :bind ("C-x p i" . org-cliplink))

;; C-x p t: insert a TODO with a web link at point.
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
