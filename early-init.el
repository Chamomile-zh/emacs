;;; early-init.el --- Early initialization -*- lexical-binding: t; -*-
;;; Commentary:


;;; Code:
;;;; Startup performance

;; Reduce GC during startup, then restore 16 MiB to avoid long interactive pauses.
;; Increase IPC read chunk size for large LSP responses (e.g., clangd, rust-analyzer).
(setq gc-cons-threshold (* 100 1024 1024)
      read-process-output-max (* 1024 1024)
      process-adaptive-read-buffering nil
      auto-mode-case-fold nil
      inhibit-compacting-font-caches t
      redisplay-skip-fontification-on-input t
      native-comp-async-on-battery-power nil
      bidi-inhibit-bpa t
      ;; Enforce strict TLS verification before any package archive access.
      gnutls-verify-error t
      tls-checktrust t
      gnutls-min-prime-bits 3072)

(setq-default bidi-display-reordering 'left-to-right
              bidi-paragraph-direction 'left-to-right)

(defun chamomile/restore-gc-threshold ()
  "Restore the lower GC threshold for interactive use."
  (setq gc-cons-threshold (* 16 1024 1024)))

(add-hook 'emacs-startup-hook #'chamomile/restore-gc-threshold)

;; Temporarily trim `file-name-handler-alist' during interactive startup.
(defvar chamomile/saved-file-name-handler-alist
  (default-toplevel-value 'file-name-handler-alist))

(defun chamomile/respect-file-handlers (fn args-left)
  "Restore `file-name-handler-alist' while `command-line-1' handles ARGS-LEFT."
  (let ((file-name-handler-alist (if args-left
                                     chamomile/saved-file-name-handler-alist
                                   file-name-handler-alist)))
    (funcall fn args-left)))

(defun chamomile/restore-file-name-handler-alist ()
  "Merge saved file name handlers back into `file-name-handler-alist'."
  (advice-remove 'command-line-1 #'chamomile/respect-file-handlers)
  (set-default-toplevel-value
   'file-name-handler-alist
   (delete-dups (append file-name-handler-alist
                        chamomile/saved-file-name-handler-alist))))

(unless (or noninteractive init-file-debug)
  (set-default-toplevel-value
   'file-name-handler-alist
   (if (locate-file-internal "calc-loaddefs.el" load-path)
       nil
     (when-let* ((handler (rassq 'jka-compr-handler
                                 chamomile/saved-file-name-handler-alist)))
       (list handler))))
  (advice-add 'command-line-1 :around #'chamomile/respect-file-handlers)
  (add-hook 'emacs-startup-hook #'chamomile/restore-file-name-handler-alist 101))

;;;; Runtime data and caches

(defvar chamomile/cache-dir (expand-file-name "cache/" user-emacs-directory)
  "Directory for local Emacs history, session state, and generated caches.")
(unless (file-directory-p chamomile/cache-dir)
  (make-directory chamomile/cache-dir t))

;; Centralize state file paths here; init-editor.el configures auto-save copies.
(setq save-place-file (expand-file-name "places.eld" chamomile/cache-dir)
      project-list-file (expand-file-name "projects.eld" chamomile/cache-dir)
      bookmark-default-file (expand-file-name "bookmarks.eld" chamomile/cache-dir)
      recentf-save-file (expand-file-name "recentf.eld" chamomile/cache-dir)
      savehist-file (expand-file-name "history" chamomile/cache-dir)
      auto-save-list-file-prefix (expand-file-name "auto-save-list/.saves-" chamomile/cache-dir)
      eshell-directory-name (expand-file-name "eshell/" chamomile/cache-dir)
      tramp-persistency-file-name (expand-file-name "tramp" chamomile/cache-dir)
      gdb-window-configuration-directory (expand-file-name "gdb/" chamomile/cache-dir)
      eww-bookmarks-directory (expand-file-name "eww/" chamomile/cache-dir)
      gt-ripe-words-file (expand-file-name "gt-known-words.txt" chamomile/cache-dir)
      url-configuration-directory (expand-file-name "url/" chamomile/cache-dir)
      url-cache-directory (expand-file-name "url/cache/" chamomile/cache-dir)
      url-cookie-file (expand-file-name "url/cookies" chamomile/cache-dir)
      url-history-file (expand-file-name "url/history" chamomile/cache-dir)
      ;; Built-in Transient stores history in user-emacs-directory/transient/ by default.
      ;; Set these before Transient first loads (e.g. via Magit) to avoid old paths.
      transient-history-file (expand-file-name "transient/history.el" chamomile/cache-dir)
      transient-levels-file (expand-file-name "transient/levels.el" chamomile/cache-dir)
      transient-values-file (expand-file-name "transient/values.el" chamomile/cache-dir))

;;;; load-path filtering (startup optimization)
;; Adapted from https://emacs-china.org/t/emacs/30532/5
;; A longer load-path makes load/require search more directories for each file.
;; Cache the directories containing each file after the first lookup,
;; and persist the results for reuse across sessions.
(defvar chamomile/lpf-cache-file
  (expand-file-name "load-path-filter-cache.el" chamomile/cache-dir)
  "Persistent cache file for the load-path filter.")

(defvar chamomile/lpf-cache
  (let ((table (and (file-readable-p chamomile/lpf-cache-file)
                    (with-temp-buffer
                      (insert-file-contents chamomile/lpf-cache-file)
                      (goto-char (point-min))
                      (condition-case nil
                          (read (current-buffer))
                        (error nil))))))
    (if (hash-table-p table)
        table
      (make-hash-table :test #'equal)))
  "Load-path cache mapping file names to lists of matching directories.")

;; Serialize the cache on exit for direct hits at the next startup.
(add-hook 'kill-emacs-hook
          (lambda ()
            (let ((print-length nil)
                  (print-level nil))
              (with-temp-file chamomile/lpf-cache-file
                (insert (prin1-to-string chamomile/lpf-cache))))))

(defvar chamomile/lpf-training t
  "Non-nil means populate the cache on a cache miss.")

(defvar chamomile/lpf-validate t
  "Non-nil means validate cache hits and rebuild stale entries.")

(defun chamomile/lpf-match (path file suffixes)
  "Return directories in PATH containing FILE, trying SUFFIXES in order."
  (catch 'found
    (dolist (suffix suffixes)
      (let ((name (concat file suffix))
            (dirs nil))
        (dolist (dir path)
          (when (file-readable-p (file-name-concat dir name))
            (push dir dirs)))
        (when dirs
          (throw 'found (nreverse dirs)))))))

(defun chamomile/lpf-train (path file suffixes)
  "Cache and return directories in PATH containing FILE."
  (if (or (file-directory-p file)
          (not chamomile/lpf-training))
      path
    (let ((val (chamomile/lpf-match path file suffixes)))
      (when val
        (puthash file val chamomile/lpf-cache))
      val)))

(defun chamomile/lpf (path file suffixes)
  "Prioritize cached directories for FILE, retaining PATH as a fallback."
  (if-let* ((val (gethash file chamomile/lpf-cache)))
      ;; Cache hit: discard and rebuild the entry if validation fails.
      (progn
        (when (and chamomile/lpf-validate
                   (null (chamomile/lpf-match val file suffixes)))
          (remhash file chamomile/lpf-cache)
          (setq val (chamomile/lpf-train path file suffixes)))
        (append val path))
    ;; Cache miss: populate the cache, falling back to the full PATH on failure.
    (or (chamomile/lpf-train path file suffixes)
        path)))

(setq load-path-filter-function #'chamomile/lpf)

;;;; Package quickstart and native compilation

;; Redirect package quickstart and native-comp outputs into cache/ before activation.
(setq package-quickstart t
      package-quickstart-file (expand-file-name "package-quickstart.el" chamomile/cache-dir))
(when (and (fboundp 'startup-redirect-eln-cache) (native-comp-available-p))
  (startup-redirect-eln-cache (expand-file-name "eln-cache/" chamomile/cache-dir)))

;;;; Initial frame appearance

;; Hide menu, tool, and scroll bars before creating GUI frames to avoid flicker.
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars) default-frame-alist)

;; Keep the background 95% opaque without affecting text.
(add-to-list 'default-frame-alist '(alpha-background . 95))

;; Disable implied frame resizing for tiling window managers (MangoWC / niri).
(setq frame-inhibit-implied-resize t
      inhibit-startup-screen t)

;;;; Startup warnings

;; Suppress files warnings, such as missing lexical-binding in older packages.
(add-to-list 'warning-suppress-types '(files))

(provide 'early-init)
;;; early-init.el ends here
