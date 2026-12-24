;;; init-navigation.el --- Completion, search, Git, windows, Eshell, and projects -*- lexical-binding: t; -*-

;;;; Minibuffer completion and search (Vertico, Orderless, Marginalia, Savehist, and Consult)

;; Allow nested minibuffers, keep point out of prompts, filter irrelevant M-x commands,
;; and rescan imenu automatically on invocation.
(setq enable-recursive-minibuffers t
      minibuffer-prompt-properties
      '(read-only t intangible t cursor-intangible t face minibuffer-prompt)
      read-extended-command-predicate #'command-completion-default-include-p
      remote-file-name-inhibit-locks t
      remote-file-name-inhibit-auto-save t
      remote-file-name-inhibit-auto-save-visited t
      remote-file-name-inhibit-delete-by-moving-to-trash t
      ediff-window-setup-function 'ediff-setup-windows-plain
      ediff-split-window-function 'split-window-horizontally)
(setq-default imenu-auto-rescan t)
(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)

(when (executable-find "rg")
  (setq xref-search-program 'ripgrep
        grep-command "rg -nS --no-heading "))

(with-eval-after-load 'tramp
  (setq tramp-use-scp-direct-remote-copying t
        tramp-copy-size-limit (* 2 1024 1024)
        tramp-verbose 1
        vc-ignore-dir-regexp
        (format "\\(%s\\)\\|\\(%s\\)"
                vc-ignore-dir-regexp
                tramp-file-name-regexp))
  (connection-local-set-profile-variables
   'remote-direct-async-process
   '((tramp-direct-async-process . t)))
  (connection-local-set-profiles
   '(:application tramp :protocol "scp")
   'remote-direct-async-process))

;; Make C-g close an active minibuffer even when focus is in another window.
(defun chamomile/quit-current-context (quit)
  "Invoke QUIT, aborting an active minibuffer from outside it when needed."
  (if (active-minibuffer-window)
      (if (minibufferp)
          (minibuffer-keyboard-quit)
        (abort-recursive-edit))
    (unless (or defining-kbd-macro executing-kbd-macro)
      (funcall-interactively quit))))

(advice-add 'keyboard-quit :around #'chamomile/quit-current-context)

;; Vertico: vertical completion UI for C-x C-f, C-x b, M-x, and all completing-read prompts.
;; This global UI must start immediately; C-n / C-p navigates candidates.
(use-package vertico
  :init
  (vertico-mode 1))

;; Built-in Vertico extension: tidy path editing in file prompts
;; (RET enters directories; Backspace removes a path component).
(use-package vertico-directory
  :after vertico
  :ensure nil
  :bind (:map vertico-map
              ("RET"   . vertico-directory-enter)
              ("DEL"   . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

;; Built-in Savehist: persist minibuffer history so Vertico prioritizes frequent choices.
;; early-init.el redirects savehist-file to cache/history; guard noninteractive batch checks
;; (such as Flymake) so they never write a stray history file in user-emacs-directory.
(use-package savehist
  :ensure nil
  :init
  (when (boundp 'chamomile/cache-dir)
    (setq savehist-file (expand-file-name "history" chamomile/cache-dir)))
  (setq history-length 300
        savehist-additional-variables
        '(search-ring regexp-search-ring mark-ring global-mark-ring))
  (unless noninteractive
    (savehist-mode 1)))

;; Orderless: space-separated out-of-order matching across minibuffer and Corfu.
;; Keep basic + partial-completion for file paths so Tramp and path expansion stay reliable.
(use-package orderless
  :defer t
  :init
  (setq completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-category-overrides '((file (styles basic partial-completion)))
        read-file-name-completion-ignore-case t
        read-buffer-completion-ignore-case t))

;; Marginalia: show rich candidate annotations in the minibuffer (docstrings, modes, file metadata).
;; Enable via after-init-hook to keep it off the synchronous startup path.
(use-package marginalia
  :hook (after-init . marginalia-mode)
  :bind (:map minibuffer-local-map
              ("M-A" . marginalia-cycle)))

;; Consult: enhanced buffer switching, symbol jump, and search.
;; Provides classic C-x / M-g / M-s bindings alongside the mnemonic C-c f Find prefix.
(use-package consult
  :bind (("C-x b"   . consult-buffer)
         ("C-x r b" . consult-bookmark)
         ("C-x M-:" . consult-complex-command)
         ("C-c f i" . consult-imenu)
         ("C-c f l" . consult-line)
         ("C-c f r" . consult-ripgrep)
         ("C-c f f" . consult-find)
         (:map goto-map
               ("g"   . consult-goto-line)
               ("M-g" . consult-goto-line)
               ("i"   . consult-imenu)
               ("m"   . consult-mark)
               ("o"   . consult-outline))
         (:map search-map
               ("l" . consult-line)
               ("r" . consult-ripgrep)
               ("g" . consult-grep)
               ("d" . consult-find))
         (:map minibuffer-local-map
               ("M-r" . consult-history)))
  :init
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :config
  ;; Disable automatic buffer previews to avoid redrawing large or special buffers.
  (consult-customize
   consult-buffer
   consult-buffer-other-window
   consult-buffer-other-frame
   consult-project-buffer
   :preview-key nil))

;;;; Git (Magit and Diff-hl)

;; Keep only Git as a VC backend and use histogram diffs for faster, cleaner output.
(setq vc-handled-backends '(Git)
      vc-git-diff-switches '("--histogram"))

;; Magit: C-x g opens repository status and Git commands; load on first use.
(use-package magit
  :bind ("C-x g" . magit-status))

;; Diff-hl: show Git change indicators in the fringe; init-ui.el handles mode-line counts.
;; Built-in VC navigation: C-x v [ / C-x v ] jumps between hunks, C-x v * shows hunk diff.
(defun chamomile/enable-git-gutter ()
  "Enable gutter change indicators for a local file tracked by Git."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (eq (vc-backend buffer-file-name) 'Git))
    (diff-hl-mode 1)))

(use-package diff-hl
  :commands diff-hl-mode
  :init
  ;; Run after VC registers the file backend so indicators appear on the first visit.
  (add-hook 'find-file-hook #'chamomile/enable-git-gutter 20)
  :config
  ;; Refresh gutter indicators whenever Magit updates repository state.
  (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh))

;;;; Window management (Ace Window and Winner)

(defun chamomile/aw-kill-buffer-and-window (window)
  "Kill the buffer displayed in WINDOW and delete WINDOW."
  (with-selected-window window
    (kill-buffer-and-window)))

;; Ace Window: jump to or act on windows with home-row letters via M-o (and C-x o).
(use-package ace-window
  :bind (("M-o" . ace-window)
         ([remap other-window] . ace-window))
  :init
  (setq aw-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l)
        aw-scope 'frame
        aw-background t
        ;; Always accept dispatch actions even with two windows so M-o t/w/X work.
        aw-dispatch-always t)
  :config
  (defun chamomile/toggle-window-split ()
    "Toggle between horizontal and vertical split when exactly two windows are open."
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
      (message "Window split toggle requires exactly 2 windows")))

  ;; Extra Ace Window dispatch keys:
  ;;   X + letter: kill buffer and delete window
  ;;   t: toggle horizontal/vertical split (2 windows)
  ;;   w: swap two windows immediately
  (add-to-list 'aw-dispatch-alist
               '(?X chamomile/aw-kill-buffer-and-window "Kill Buffer and Window"))
  (add-to-list 'aw-dispatch-alist
               '(?t chamomile/toggle-window-split))
  (add-to-list 'aw-dispatch-alist
               '(?w window-swap-states))
  :custom-face
  (aw-leading-char-face ((t (:foreground "#dc322f" :height 3.0 :weight bold)))))

;; Winner: undo and redo window layout changes with C-c <left> and C-c <right>.
;; Defer by one idle second to keep initialization off the startup path.
(use-package winner
  :ensure nil
  :defer 1
  :config
  (winner-mode 1))

;;;; Eshell

(defun chamomile/eshell-toggle ()
  "Toggle the bottom Eshell side drawer window."
  (interactive)
  (let* ((buf-name (if (boundp 'eshell-buffer-name) eshell-buffer-name "*eshell*"))
         (buf (get-buffer buf-name))
         (win (and buf (get-buffer-window buf))))
    (if win
        (if (one-window-p)
            (bury-buffer buf)
          (delete-window win))
      (if buf
          (pop-to-buffer buf)
        (eshell)))))

;; Eshell: toggle a 25%-height bottom shell drawer with C-c e.
;; Window placement is centralized in init-ui.el.
(use-package eshell
  :ensure nil
  :bind ("C-c e" . chamomile/eshell-toggle)
  :config
  ;; Compact prompt displaying the abbreviated working directory and arrow.
  (setq eshell-prompt-regexp "^[^❯\n]*❯ "
        eshell-prompt-function
        (lambda ()
          (concat
           (propertize (abbreviate-file-name default-directory) 'face 'font-lock-keyword-face)
           (propertize " ❯ " 'face 'font-lock-constant-face)))))

;;;; Projects

(defun chamomile/project-refresh-dashboard ()
  "Refresh an existing Dashboard after updating the known project list."
  (when (and (boundp 'dashboard-buffer-name)
             (get-buffer dashboard-buffer-name))
    (with-current-buffer dashboard-buffer-name
      (dashboard-insert-startupify-lists t))))

(defun chamomile/project-add ()
  "Remember the current project and refresh Dashboard without opening it.
Outside a project, prompt for a project directory.  Only its root path is saved."
  (interactive)
  (require 'project)
  (let* ((project (project-current t))
         (root (abbreviate-file-name (project-root project))))
    (project-remember-project project)
    (unless (member root (project-known-project-roots))
      (user-error "Project is excluded from the known project list: %s" root))
    (chamomile/project-refresh-dashboard)
    (message "Remembered project: %s" root)))

(defun chamomile/project-forget (root)
  "Forget project ROOT and refresh Dashboard, leaving all files untouched."
  (interactive
   (progn
     (require 'project)
     (unless (project-known-project-roots)
       (user-error "No known projects"))
     (list (project-prompt-project-dir "Forget project: " nil t))))
  (require 'project)
  (when (y-or-n-p (format "Remove from project list: %s? " root))
    (project-forget-project root)
    (chamomile/project-refresh-dashboard)))

;; Built-in project.el: manage known project roots under C-c p while keeping C-x p intact.
(use-package project
  :ensure nil
  :bind (("C-c p p" . project-switch-project)
         ("C-c p a" . chamomile/project-add)
         ("C-c p d" . chamomile/project-forget))
  :config
  (dolist (marker '("Cargo.toml" "build.zig" "CMakeLists.txt"
                    "GNUmakefile" "makefile" "Makefile" "go.mod"))
    (add-to-list 'project-vc-extra-root-markers marker)))

;;;; File and text lookup (FFAP and rgrep)

;; C-c f g: recursively grep for the active region, or prompt when no region is selected.
(defun chamomile/rgrep-selected (beg end)
  "Search for the active region with rgrep, or prompt when there is no region."
  (interactive (if (use-region-p)
                   (list (region-beginning) (region-end))
                 (list (point) (point))))
  (if (= beg end)
      (call-interactively #'rgrep)
    (rgrep (buffer-substring-no-properties beg end) "*" default-directory)))

(keymap-global-set "C-c f g" #'chamomile/rgrep-selected)

;; FFAP: detect file paths and C/C++ #include headers at point; open in another window via C-c f o.
(defun chamomile/get-gcc-cpp-include-dirs ()
  "Return include directories of the newest installed GCC C++ standard library."
  (let ((base-dir "/usr/include/c++"))
    (when (file-directory-p base-dir)
      (when-let* ((version (car (sort (directory-files base-dir nil "^[0-9]+\\(\\.[0-9]+\\)*$")
                                      (lambda (a b) (version< b a))))))
        (let ((directory (expand-file-name version base-dir)))
          (seq-filter #'file-directory-p
                      (list directory
                            (expand-file-name "x86_64-pc-linux-gnu" directory)
                            (expand-file-name "backward" directory))))))))

(use-package ffap
  :ensure nil
  :defer t
  :init
  ;; Never ping hostnames that look like domain names during ffap lookups.
  (setq ffap-machine-p-known 'reject)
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

(keymap-global-set "C-c f o" #'chamomile/find-file-at-point)

;;;; Web browsing (EWW)

;; SHR: keep HTML rendering crisp against dark themes and comfortable to read.
(use-package shr
  :ensure nil
  :defer t
  :custom
  (shr-use-colors nil)
  (shr-use-fonts nil)
  (shr-max-width 88)
  (shr-image-animate nil)
  (shr-cookie-policy 'same-origin))

;; Highlight <pre> code blocks in EWW / SHR HTML rendering on demand.
(use-package shr-tag-pre-highlight
  :after shr
  :config
  (add-to-list 'shr-external-rendering-functions
               '(pre . shr-tag-pre-highlight)))

(defun chamomile/eww-setup ()
  "Configure soft wrapping and comfortable line spacing for EWW buffers."
  (visual-line-mode 1)
  (setq-local line-spacing 0.15))

(defun chamomile/eww-open-at-point ()
  "Open URL at point in EWW, or prompt for a URL/search query."
  (interactive)
  (if-let* ((url (thing-at-point 'url t)))
      (eww url)
    (call-interactively #'eww)))

;; EWW: built-in lightweight web browser, loaded on demand.
(use-package eww
  :ensure nil
  :commands (eww eww-list-bookmarks eww-open-file)
  :bind (("C-c w w" . eww)
         ("C-c w b" . eww-list-bookmarks)
         ("C-c w o" . chamomile/eww-open-at-point)
         :map eww-mode-map
         ("j" . next-line)
         ("k" . previous-line)
         ("O" . eww-browse-with-external-browser))
  :hook (eww-mode . chamomile/eww-setup)
  :custom
  (eww-auto-rename-buffer 'title)
  (eww-search-prefix "https://duckduckgo.com/html/?q=")
  (eww-header-line-format "%t: %u")
  (eww-download-directory "~/Downloads/")
  :config
  ;; Ensure the redirected bookmark directory exists before saving bookmarks.
  (make-directory eww-bookmarks-directory t))

(provide 'init-navigation)
;;; init-navigation.el ends here
