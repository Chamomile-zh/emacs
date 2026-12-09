;;; init-dired.el --- Directory editing, icons and image browsing -*- lexical-binding: t; -*-

;;;; Directory navigation and editing

;; Keep RET inside Emacs and retain confirmation prompts for destructive operations.
(use-package dired
  :ensure nil
  :commands (dired dired-jump)
  :hook ((dired-mode . auto-revert-mode)
         (dired-after-readin . chamomile/dired-dim-git-ignored))
  :init
  (setq dired-dwim-target t
        dired-listing-switches "-alh --group-directories-first"
        dired-recursive-copies 'always
        dired-recursive-deletes 'top
        dired-isearch-filenames 'dwim
        dired-kill-when-opening-new-dired-buffer t
        dired-auto-revert-buffer #'dired-directory-changed-p
        dired-do-revert-buffer t
        dired-create-destination-dirs 'ask)
  :bind (:map dired-mode-map
              ("b" . dired-up-directory)
              ("-" . dired-create-empty-file)
              ("e" . wdired-change-to-wdired-mode)
              ("C-c C-e" . wdired-change-to-wdired-mode)
              ("C-c C-o" . chamomile/dired-open-externally)
              ("C-c C-t" . image-dired-display-thumbs)))

;; Edit names and permissions in place; C-c C-c commits and C-c C-k aborts.
(use-package wdired
  :ensure nil
  :commands wdired-change-to-wdired-mode
  :custom
  (wdired-allow-to-change-permissions t)
  (wdired-create-parent-directories t))

;;;; File icons

(defun chamomile/dired-enable-icons ()
  "Enable SVG file icons in local graphical Dired buffers."
  (when (and (display-graphic-p)
             (image-type-available-p 'svg)
             (not (file-remote-p default-directory)))
    (material-icons-dired-icons-mode 1)))

;; Load only the Dired integration, not the package's Ibuffer and Speedbar modules.
(use-package material-icons-dired
  :ensure material-icons
  :commands material-icons-dired-icons-mode
  :hook (dired-mode . chamomile/dired-enable-icons)
  :init
  (setq material-icons-size 22))

;;;; External applications

(defun chamomile/dired-open-externally ()
  "Open marked local files with xdg-open, or open the file at point.
Ask before launching more than five applications.  Never pass names to a shell."
  (interactive)
  (unless (derived-mode-p 'dired-mode)
    (user-error "This command is only available in Dired"))
  (let ((files (dired-get-marked-files))
        (opener (executable-find "xdg-open")))
    (unless opener
      (user-error "Cannot find xdg-open in PATH"))
    ;; Validate the complete selection before starting any external processes.
    (dolist (file files)
      (when (file-remote-p file)
        (user-error "External opening is only supported for local files")))
    (when (or (<= (length files) 5)
              (y-or-n-p (format "Open %d files externally? " (length files))))
      (dolist (file files)
        (make-process :name "chamomile-open-external"
                      :command (list opener file)
                      :connection-type 'pipe
                      :noquery t)))))

;;;; Git ignored entries

(defun chamomile/dired-ignored-files (files)
  "Return members of FILES ignored by Git in `default-directory'.
Use NUL-delimited input and output so whitespace in file names is preserved.
Return nil outside a local Git checkout or when Git cannot check the names."
  (when (and files
             (not (file-remote-p default-directory))
             (executable-find "git")
             (locate-dominating-file default-directory ".git"))
    (with-temp-buffer
      (let ((coding-system-for-read
             (or file-name-coding-system default-file-name-coding-system 'utf-8-unix))
            (coding-system-for-write
             (or file-name-coding-system default-file-name-coding-system 'utf-8-unix)))
        (dolist (file files)
          (insert file "\0"))
        (when (eq 0 (call-process-region (point-min) (point-max) "git"
                                        t '(t nil) nil "check-ignore" "-z" "--stdin"))
          (split-string (buffer-string) "\0" t))))))

(defun chamomile/dired-dim-git-ignored ()
  "Dim ignored file names without accumulating font-lock rules on refresh.
Only inspect entries already listed by Dired; never scan the working tree."
  (remove-overlays (point-min) (point-max) 'chamomile/dired-git-ignored t)
  ;; Avoid both remote Git processes and remote directory traversal.
  (unless (file-remote-p default-directory)
    (let (entries)
      (save-excursion
        (goto-char (point-min))
        (while (not (eobp))
          (when (dired-move-to-filename nil)
            (when-let* ((file (dired-get-filename nil t)))
              (unless (member (file-name-nondirectory file) '("." ".."))
                (let ((start (point)))
                  (dired-move-to-end-of-filename t)
                  (push (list file start (point)) entries)))))
          (forward-line 1)))
      (let ((ignored (make-hash-table :test #'equal)))
        (dolist (file (chamomile/dired-ignored-files (mapcar #'car entries)))
          (puthash file t ignored))
        (dolist (entry entries)
          (when (gethash (car entry) ignored)
            (let ((overlay (make-overlay (nth 1 entry) (nth 2 entry))))
              (overlay-put overlay 'chamomile/dired-git-ignored t)
              (overlay-put overlay 'face 'dired-ignored)
              (overlay-put overlay 'evaporate t))))))))

;;;; Image thumbnails

(defun chamomile/image-dired-setup ()
  "Keep thumbnail and image buffers free of editing-only decorations."
  (display-line-numbers-mode -1)
  (setq-local show-trailing-whitespace nil))

;; C-c C-t (or the standard C-t d) shows marked images as thumbnails.
;; Thumbnail generation stays lazy and all generated files remain under cache/.
(use-package image-dired
  :ensure nil
  :commands (image-dired image-dired-display-thumbs)
  :hook ((image-dired-thumbnail-mode . chamomile/image-dired-setup)
         (image-dired-image-mode . chamomile/image-dired-setup))
  :init
  (let ((directory (expand-file-name "image-dired/" chamomile/cache-dir)))
    (setq image-dired-dir directory
          image-dired-tags-db-file (expand-file-name "tags.el" directory)
          image-dired-gallery-dir (expand-file-name "gallery/" directory)
          image-dired-temp-image-file (expand-file-name "temp-image" directory)
          image-dired-temp-rotate-image-file (expand-file-name "temp-rotate-image" directory)
          image-dired-thumbnail-storage 'image-dired
          image-dired-thumb-size 150)
    (add-to-list 'display-buffer-alist
                 '("\\`\\*image-dired\\*\\'"
                   (display-buffer-reuse-window display-buffer-in-side-window)
                   (side . bottom)
                   (window-height . 0.3))))
  :config
  (make-directory image-dired-dir t))

(provide 'init-dired)
;;; init-dired.el ends here
