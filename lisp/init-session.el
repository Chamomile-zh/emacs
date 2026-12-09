;;; init-session.el --- Named file and window sessions -*- lexical-binding: t; -*-

;;;; Named desktop snapshots

(defvar chamomile/cache-dir)

;; Declare dynamically bound Desktop variables without loading its implementation.
(defvar desktop-dirname)
(defvar desktop-file-modtime)
(defvar desktop-globals-to-save)
(defvar desktop-saved-frameset)
(defvar desktop-restore-frames)
(defvar desktop-restore-reuses-frames)
(defvar desktop-restore-in-current-display)
(defvar desktop-restore-eager)
(defvar desktop-load-locked-desktop)
(defvar desktop-save)
(defvar dashboard-buffer-name)
(declare-function dashboard-insert-startupify-lists "dashboard" (&optional force-refresh))
(declare-function desktop-owner "desktop" (&optional dirname))
(declare-function desktop--emacs-pid-running-p "desktop" (pid))
(declare-function desktop-release-lock "desktop" (&optional dirname))

(defvar chamomile/session-dir (expand-file-name "sessions/" chamomile/cache-dir)
  "Directory containing named desktop snapshots.")

(defvar chamomile/session-current-name nil
  "Name of the session most recently saved or restored.")

(defvar chamomile/session-name-history nil
  "Minibuffer history for session names.")

(defun chamomile/session--directory (name)
  "Return the snapshot directory for NAME, rejecting unsafe path components."
  (setq name (string-trim name))
  (when (or (string-empty-p name)
            (member name '("." ".."))
            (string-match-p "[/[:cntrl:]]" name)
            (string-search "\\" name))
    (user-error "Use a nonempty session name without slashes or control characters"))
  (file-name-as-directory (expand-file-name name chamomile/session-dir)))

(defun chamomile/session-list ()
  "Return saved session names ordered from most to least recently saved.
Listing sessions does not load Desktop or reopen any files."
  (when (file-directory-p chamomile/session-dir)
    (let (entries)
      (dolist (name (directory-files chamomile/session-dir nil directory-files-no-dot-files-regexp))
        (let ((file (expand-file-name "desktop.el" (expand-file-name name chamomile/session-dir))))
          (when (file-regular-p file)
            (push (cons name (file-attribute-modification-time (file-attributes file))) entries))))
      (mapcar #'car (sort entries (lambda (a b) (time-less-p (cdr b) (cdr a))))))))

(defun chamomile/session--check-lock (directory)
  "Refuse to use DIRECTORY while another live Emacs owns its desktop lock."
  (let ((owner (desktop-owner directory)))
    (when (and owner (/= owner (emacs-pid))
               (desktop--emacs-pid-running-p owner))
      (user-error "Session is in use by Emacs process %s" owner))))

(defun chamomile/session--refresh-dashboard ()
  "Refresh an existing dashboard without displaying or selecting it."
  (when (and (boundp 'dashboard-buffer-name)
             (get-buffer dashboard-buffer-name))
    (with-current-buffer dashboard-buffer-name
      (dashboard-insert-startupify-lists t))))

(defun chamomile/session-save (name)
  "Save files, positions, frames, and window layouts as session NAME.
Offer to save modified file buffers first.  Unsaved edits and running
processes are not stored in the snapshot.  Confirm before overwriting
an existing session."
  (interactive
   (list (read-string "Save session as: " nil 'chamomile/session-name-history
                      (or chamomile/session-current-name "default"))))
  (setq name (string-trim name))
  (let* ((directory (chamomile/session--directory name))
         (file (expand-file-name "desktop.el" directory)))
    (require 'desktop)
    (chamomile/session--check-lock directory)
    (when (and (file-exists-p file)
               (not (yes-or-no-p (format "Overwrite session %s? " name))))
      (user-error "Session not saved"))
    (save-some-buffers)
    (with-file-modes #o700
      (make-directory directory t))
    ;; Save a manual snapshot, not a continuously updated desktop or history dump.
    (let ((desktop-dirname directory)
          (desktop-file-modtime (file-attribute-modification-time (file-attributes file)))
          (desktop-globals-to-save nil)
          (desktop-restore-frames t)
          (desktop-save nil))
      (desktop-save directory t nil 208))
    (setq chamomile/session-current-name name)
    (chamomile/session--refresh-dashboard)
    (message "Saved session: %s" name)))

(defun chamomile/session-load (name)
  "Restore the files and window layouts saved in session NAME.
Do not kill unrelated buffers or discard their unsaved changes."
  (interactive (list (completing-read "Restore session: " (chamomile/session-list) nil t)))
  (setq name (string-trim name))
  (let ((directory (chamomile/session--directory name)))
    (unless (file-readable-p (expand-file-name "desktop.el" directory))
      (user-error "Session does not exist: %s" name))
    (require 'desktop)
    (chamomile/session--check-lock directory)
    ;; Dynamic bindings keep snapshots independent of Desktop's active directory.
    (let ((desktop-dirname directory)
          (desktop-file-modtime nil)
          (desktop-saved-frameset nil)
          (desktop-restore-frames t)
          (desktop-restore-reuses-frames t)
          (desktop-restore-in-current-display t)
          (desktop-restore-eager t)
          (desktop-load-locked-desktop 'check-pid)
          (desktop-save nil))
      (unwind-protect
          (unless (desktop-read directory)
            (user-error "Session could not be restored: %s" name))
        ;; Manual snapshots must remain available to other Emacs instances.
        (when (eq (desktop-owner directory) (emacs-pid))
          (desktop-release-lock directory))))
    (setq chamomile/session-current-name name)
    (message "Restored session: %s" name)))

(defun chamomile/session-delete (name)
  "Delete session NAME after confirmation, leaving the original files untouched."
  (interactive (list (completing-read "Delete session: " (chamomile/session-list) nil t)))
  (let ((directory (chamomile/session--directory name)))
    (unless (file-exists-p (expand-file-name "desktop.el" directory))
      (user-error "Session does not exist: %s" name))
    (require 'desktop)
    (chamomile/session--check-lock directory)
    (when (yes-or-no-p (format "Delete session %s? " name))
      (delete-directory directory t)
      (when (equal name chamomile/session-current-name)
        (setq chamomile/session-current-name nil))
      (chamomile/session--refresh-dashboard)
      (message "Deleted session: %s" name))))

(defun chamomile/session-update-current ()
  "Overwrite the currently active session without prompting."
  (interactive)
  (unless chamomile/session-current-name
    (user-error "No active session to update"))
  (let* ((directory (chamomile/session--directory chamomile/session-current-name))
         (file (expand-file-name "desktop.el" directory)))
    (unless (file-directory-p directory)
      (user-error "Session directory does not exist: %s" chamomile/session-current-name))
    (require 'desktop)
    (chamomile/session--check-lock directory)
    (save-some-buffers)
    (let ((desktop-dirname directory)
          (desktop-file-modtime (and (file-exists-p file)
                                     (file-attribute-modification-time
                                      (file-attributes file))))
          (desktop-globals-to-save nil)
          (desktop-restore-frames t)
          (desktop-save nil))
      (desktop-save directory t nil 208))
    (chamomile/session--refresh-dashboard)
    (message "Updated session: %s" chamomile/session-current-name)))


;; Desktop is built in and loads only when a session command is used.
;; Do not enable desktop-save-mode: startup restoration and autosaving stay off.
(use-package desktop
  :ensure nil
  :commands (desktop-save desktop-read)
  :bind (("C-c S s" . chamomile/session-save)
         ("C-c S l" . chamomile/session-load)
         ("C-c S d" . chamomile/session-delete)
         ("C-c S u" . chamomile/session-update-current))
  :init
  (with-eval-after-load 'which-key
  (which-key-add-key-based-replacements
    "C-c S" "session"))
  (setq desktop-path (list chamomile/session-dir)
        desktop-dirname chamomile/session-dir
        desktop-base-file-name "desktop.el"
        desktop-base-lock-name "desktop.lock"
        desktop-save nil
        desktop-auto-save-timeout nil))

(provide 'init-session)
;;; init-session.el ends here
