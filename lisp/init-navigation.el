;;; init-navigation.el --- Navigation, windows, search and Git -*- lexical-binding: t; -*-

;;;; File, buffer, and command selection



;;;; Git

;; Magit: C-x g opens repository status and actions; load on first use.
(use-package magit
  :bind ("C-x g" . magit-status))

;; Diff-hl: mark Git changes beside line numbers; init-ui.el handles mode-line counts.
;; C-x v [ / C-x v ] visits the previous / next change; C-x v * shows the current change.
(defun chamomile/enable-git-gutter ()
  "Enable gutter change indicators for a local file tracked by Git."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (diff-hl-mode 1)))

(use-package diff-hl
  :commands diff-hl-mode
  :init
  ;; Enable after VC refreshes its state so indicators are drawn on the first visit.
  ;; Handle only local files tracked by Git, including Markdown files.
  (add-hook 'find-file-hook #'chamomile/enable-git-gutter 20)
  :config
  ;; Refresh gutter indicators when Magit refreshes.
  (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh))

;;;; Window management

;; Ace Window: select or act on windows with home-row keys; load on the first key invocation.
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
        aw-background t
        ;; Always prompt for a dispatch key even with 2 windows so M-o t/w/X work.
        aw-dispatch-always t)
  :config
  (defun chamomile/toggle-window-split ()
    "Toggle between horizontal and vertical split with two windows."
    (interactive)
    (if (= (count-windows) 2)
        (let* ((this-win-buffer (window-buffer))
               (next-win-buffer (window-buffer (next-window)))
               (this-win-edges (window-edges (selected-window)))
               (next-win-edges (window-edges (next-window)))
               (this-win-2nd (not (and (<= (car this-win-edges)
                                           (car next-win-edges))
                                       (<= (cadr this-win-edges)
                                           (cadr next-win-edges)))))
               (splitter
                (if (= (car this-win-edges)
                       (car next-win-edges))
                    #'split-window-horizontally
                  #'split-window-vertically)))
          (delete-other-windows)
          (let ((first-win (selected-window)))
            (funcall splitter)
            (when this-win-2nd (other-window 1))
            (set-window-buffer (selected-window) this-win-buffer)
            (set-window-buffer (next-window) next-win-buffer)
            (select-window first-win)
            (when this-win-2nd (other-window 1))))
      (message "Window split toggle only works with exactly 2 windows")))

  ;; X + window letter: kill its buffer and close the window; keep this in :config for lazy loading.
  (add-to-list 'aw-dispatch-alist
               '(?X chamomile/aw-kill-buffer-and-window "Kill Buffer and Window"))
  ;; t: toggle horizontal/vertical split immediately (no description = no window prompt).
  (add-to-list 'aw-dispatch-alist
               '(?t chamomile/toggle-window-split))
  ;; w: swap two windows immediately (use built-in m + letter to swap among 3+ windows).
  (add-to-list 'aw-dispatch-alist
               '(?w window-swap-states))
  :custom-face
  (aw-leading-char-face ((t (:foreground "#dc322f" :height 3.0 :weight bold)))))

;; ;; Windmove: Shift + arrow selects a window in that direction; load on first use.
;; (use-package windmove
;;   :ensure nil
;;   :bind (("S-<left>" . windmove-left)
;;          ("S-<right>" . windmove-right)
;;          ("S-<up>" . windmove-up)
;;          ("S-<down>" . windmove-down)))

;; ;; Winner: C-c <left> / C-c <right> undoes / redoes window layouts.
;; ;; Enable at startup to record the layout preceding the first undo.
;; (use-package winner
;;   :ensure nil
;;   :defer 1
;;   :config
;;   (winner-mode 1))

;;;; Eshell

;; Eshell: the built-in shell, opened with M-x eshell.
;; Open it in a bottom side window instead of using the entire display.
;; Adjust window-height to change its size (0.3 means 30% of the frame height).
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
  ;; A compact colored prompt: blue path and highlighted arrow.
  (setq eshell-prompt-regexp "^[^❯\n]*❯ "
        eshell-prompt-function
        (lambda ()
          (concat
           (propertize (abbreviate-file-name (eshell/pwd)) 'face 'font-lock-keyword-face)
           (propertize " ❯ " 'face 'font-lock-constant-face)))))

;;;; Directory browsing

;; Dired: the built-in file manager; C-x d opens a directory, C-x C-j locates the current file.
;; Show permissions, sizes, and times by default; press ( to toggle details.
;; List directories first; use another Dired window's directory as the copy / move target.
(use-package dired
  :ensure nil
  :init
  (setq dired-dwim-target t
        dired-listing-switches "-alh --group-directories-first"
        dired-recursive-copies 'always
        dired-recursive-deletes 'top)
  :bind (:map dired-mode-map
              ("b" . dired-up-directory) ; Go up a directory; retain the original ^ binding
              ("C-c C-e" . wdired-change-to-wdired-mode))) ; Edit file names; C-c C-c commits changes

;;;; Projects, search, and navigation

;; Built-in project.el: recognize nearby language build files as well as VC markers such as Git.
;; C-x p g searches from the detected root; register options without loading project.el early.
(with-eval-after-load 'project
  (dolist (marker '("Cargo.toml" "build.zig" "CMakeLists.txt"
                    "GNUmakefile" "makefile" "Makefile" "go.mod"))
    (add-to-list 'project-vc-extra-root-markers marker)))

;; C-c s: recursively search for the selection, or prompt when no region is active.
(defun chamomile/rgrep-selected (beg end)
  "Search for the active region with rgrep, or prompt when there is no region."
  (interactive (if (use-region-p)
                   (list (region-beginning) (region-end))
                 (list (point) (point))))
  (if (= beg end)
      (call-interactively #'rgrep)
    (rgrep (buffer-substring-no-properties beg end) "*" default-directory)))

(keymap-global-set "C-c s" #'chamomile/rgrep-selected)

;; C-c i m: use Imenu to jump to functions, types, or other entries in the current buffer.
(keymap-global-set "C-c i m" #'imenu)

;; FFAP: detect paths at point; C-x C-g opens them in another window, including C/C++ headers.
;; Scan system header directories only when first needed by Ido or file navigation commands.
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
      ;; Outside #include lines, guess from the actual cursor position rather than the line start.
      (let ((file (ffap-guesser)))
        (if (and file (file-exists-p file))
            (find-file-other-window file)
          (call-interactively #'find-file-other-window))))))

(keymap-global-set "C-x C-g" #'chamomile/find-file-at-point)

;;;; Vertico and Consult

;; Vertico: a lightweight vertical completion UI recommended for use with Consult.
;; Takes over completing-read from ido-everywhere; C-x C-f / C-x b still use Ido.
;; This global completion UI must start immediately; :init is the recommended setup.
;;;; Vertico, Orderless, and Consult

;; Vertico: handles all completion, including C-x C-f, C-x b, and M-x.
;; C-n / C-p selects candidates by default.
(use-package vertico
  :init
  (vertico-mode 1))

;; Built-in Vertico extension: Ido-like directory navigation when finding files
;; (RET enters directories; Backspace deletes a directory component).
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;; Built-in Savehist: save command and completion history so Vertico can prioritize frequent choices.
;; Replaces smex; early-init.el redirects its file to cache/history.
(use-package savehist
  :ensure nil
  :init
  (savehist-mode 1))

;; Orderless: replace ido-enable-flex-matching with space-separated matching in any order.
;; To avoid another package, remove this block and use built-in (setq completion-styles '(flex basic)).
 (setq completion-styles '(flex basic))
;; (use-package orderless
;;   :init
;;   (setq completion-styles '(orderless basic)
;;         completion-category-defaults nil
;;         completion-category-overrides '((file (styles partial-completion)))))

;; Consult: bind C-x b to consult-buffer, with live preview, recent files, and bookmarks.
(use-package consult
  :bind (("C-x b" . consult-buffer)          ; Replace Ido buffer switching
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
  ;; Disable automatic buffer previews to avoid redrawing large or special buffers such as egfx-browser.
  (consult-customize
   consult-buffer
   consult-buffer-other-window
   consult-buffer-other-frame
   consult-project-buffer
   :preview-key nil))

;;;; Native browser (egfx-browser)

;; EGFX Browser: install from the official archive; load on first key or command invocation.
;; After installation, run M-x egfx-install-native once to download the prebuilt native module.
;; Keep the browser profile and downloads under cache/.
(use-package egfx-browser
  :bind ("C-c b" . egfx-browser-open)
  :init
  (let ((egfx-cache-dir (expand-file-name "cache/egfx-browser/" user-emacs-directory)))
    (setq egfx-browser-profile-directory (expand-file-name "profile/" egfx-cache-dir)
          egfx-browser-download-directory (expand-file-name "downloads/" egfx-cache-dir))))


(provide 'init-navigation)
;;; init-navigation.el ends here
