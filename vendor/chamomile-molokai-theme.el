;;; chamomile-molokai-theme.el --- Molokai theme for Chamomile Emacs built on Modus  -*- lexical-binding: t; -*-
;;
;; Inspired by https://github.com/hbin/molokai-theme (Huang Bin, GPL-3.0-or-later).
;; Built on the Modus themes >= 5 infrastructure bundled with GNU Emacs 31+.
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;;
;; A modern Molokai dark theme tailored for Chamomile Emacs, combining the
;; classic hbin/molokai palette with full Modus face coverage and custom
;; styling for completion-preview, Vertico, Orderless, Marginalia, mood-line,
;; Dashboard, Which-Key, Magit, diff-hl, Flymake, Eglot, Org Modern,
;; Rainbow Delimiters, Dired, Eshell, and Vundo.
;;
;; Usage:
;;
;;     (add-to-list 'custom-theme-load-path
;;                  (expand-file-name "vendor" user-emacs-directory))
;;     (load-theme 'chamomile-molokai t)

;;; Code:

(unless (require 'modus-themes nil :noerror)
  ;; Fall back to the copy bundled with Emacs (etc/themes is not in `load-path').
  (require-theme 'modus-themes))

;;;; User customization options

(defgroup chamomile-molokai-theme ()
  "Molokai theme tailored for Chamomile Emacs on top of Modus themes."
  :group 'modus-themes
  :prefix "chamomile-molokai-"
  :tag "Chamomile Molokai")

(defcustom chamomile-molokai-palette-user nil
  "User-defined entries extending `chamomile-molokai-palette'."
  :group 'chamomile-molokai-theme
  :type '(repeat (list symbol (choice symbol string))))

(defcustom chamomile-molokai-palette-overrides nil
  "Overrides for `chamomile-molokai-palette'."
  :group 'chamomile-molokai-theme
  :type '(repeat (list symbol (choice symbol string))))

;;;; Palette

(defconst chamomile-molokai-palette
  (append
   '(
     ;; Core surfaces and foregrounds (from hbin/molokai-theme)
     (bg-main      "#1b1d1e")
     (bg-dim       "#161819")
     (fg-main      "#f8f8f0")
     (fg-dim       "#8f8f8f")
     (fg-alt       "#c4be89")
     (bg-active    "#293739")
     (bg-inactive  "#232526")
     (border       "#455354")

     ;; Named Molokai colors
     (molokai-fg           "#f8f8f0")
     (molokai-white        "#ffffff")
     (molokai-black        "#000000")
     (molokai-red          "#ff0000")
     (molokai-pink         "#f92672")
     (molokai-orange+5     "#ef5939")
     (molokai-orange       "#fd971f")
     (molokai-gold         "#e6db74")
     (molokai-wheat        "#c4be89")
     (molokai-chartreuse   "#a6e22e")
     (molokai-green        "#008000")
     (molokai-darkwine     "#1e0010")
     (molokai-wine         "#960050")
     (molokai-blue         "#66d9ef")
     (molokai-purple       "#ae81ff")
     (molokai-rose         "#d33682")
     (molokai-grey-2       "#bcbcbc")
     (molokai-grey-1       "#8f8f8f")
     (molokai-grey         "#808080")
     (molokai-grey+2       "#403d3d")
     (molokai-grey+3       "#4c4745")
     (molokai-grey+5       "#232526")
     (molokai-grey+10      "#080808")
     (molokai-base01       "#465457")
     (molokai-base02       "#455354")
     (molokai-base03       "#293739")
     (molokai-dodgerblue   "#13354a")
     ;; Slightly lifted from base01 (#465457) for comfortable comment contrast.
     ;; Override `comment' to `molokai-base01' for the original dimmer look.
     (molokai-comment      "#7e8e91")
     (molokai-line-num-dim "#595e5f")
     (molokai-ws-bg        "#4d142b")

     ;; Special UI surfaces
     (bg-completion       molokai-dodgerblue)
     (bg-hl-line          molokai-grey+5)
     (bg-region           molokai-grey+2)
     (fg-region           unspecified)
     (bg-hover            molokai-base03)
     (bg-hover-secondary  molokai-grey+3)
     (bg-paren-match      molokai-base03)
     (fg-paren-match      molokai-gold)
     (bg-paren-expression molokai-grey+5)

     ;; Mode line
     (bg-mode-line-active       molokai-base03)
     (fg-mode-line-active       molokai-fg)
     (border-mode-line-active   unspecified)
     (bg-mode-line-inactive     molokai-grey+5)
     (fg-mode-line-inactive     molokai-grey-1)
     (border-mode-line-inactive unspecified)

     ;; Tab bar
     (bg-tab-bar     molokai-grey+10)
     (bg-tab-current bg-main)
     (bg-tab-other   molokai-grey+5)

     ;; Diffs (Magit / diff-mode / ediff)
     (bg-added          "#1f3222")
     (bg-added-faint    "#18261a")
     (bg-added-refine   "#2c4a30")
     (bg-changed        "#332c19")
     (bg-changed-faint  "#262113")
     (bg-changed-refine "#4a3f22")
     (bg-removed        "#3b1726")
     (bg-removed-faint  "#2a111c")
     (bg-removed-refine "#582038")
     (bg-diff-context   bg-main)

     ;; General semantic mappings
     (cursor           molokai-fg)
     (fringe           bg-main)
     (err              molokai-pink)
     (warning          molokai-orange)
     (info             molokai-blue)
     (name             molokai-chartreuse)
     (identifier       molokai-orange)
     (bg-prominent-err bg-removed)
     (fg-prominent-err molokai-pink)
     (bg-prominent-warning bg-changed)
     (fg-prominent-warning molokai-orange)
     (bg-prominent-note bg-completion)
     (fg-prominent-note molokai-blue)

     ;; Code mappings (matching hbin/molokai-theme)
     (builtin      molokai-chartreuse)
     (comment      molokai-comment)
     (constant     molokai-purple)
     (docstring    molokai-wheat)
     (docmarkup    molokai-blue)
     (fnname       molokai-chartreuse)
     (keyword      molokai-pink)
     (number       molokai-purple)
     (operator     molokai-pink)
     (preprocessor molokai-chartreuse)
     (property     molokai-orange)
     (rx-backslash molokai-purple)
     (rx-construct molokai-gold)
     (string       molokai-gold)
     (type         molokai-blue)
     (variable     molokai-orange)

     ;; Accents
     (accent-0 molokai-blue)
     (accent-1 molokai-pink)
     (accent-2 molokai-chartreuse)
     (accent-3 molokai-orange)

     ;; Completion match highlights (Vertico / Orderless / Consult)
     (bg-completion-match-0 unspecified)
     (bg-completion-match-1 unspecified)
     (bg-completion-match-2 unspecified)
     (bg-completion-match-3 unspecified)
     (fg-completion-match-0 molokai-blue)
     (fg-completion-match-1 molokai-pink)
     (fg-completion-match-2 molokai-chartreuse)
     (fg-completion-match-3 molokai-orange)

     ;; Line numbers
     (bg-line-number-active   molokai-grey+5)
     (fg-line-number-active   molokai-gold)
     (bg-line-number-inactive bg-main)
     (fg-line-number-inactive molokai-line-num-dim)

     ;; Links and prompts
     (fg-link         molokai-blue)
     (fg-link-visited molokai-purple)
     (bg-prompt       unspecified)
     (fg-prompt       molokai-pink)

     ;; Marks (Dired / Ibuffer)
     (bg-mark-delete molokai-darkwine)
     (fg-mark-delete molokai-pink)
     (bg-mark-select molokai-dodgerblue)
     (fg-mark-select molokai-blue)

     ;; Dates (Org Agenda / Calendar)
     (date-common  molokai-blue)
     (date-deadline molokai-pink)
     (date-event   molokai-wheat)
     (date-now     molokai-gold)
     (date-scheduled molokai-chartreuse)
     (date-weekday molokai-blue)
     (date-weekend molokai-orange)

     ;; Search (Isearch / Consult)
     (bg-search-current molokai-wheat)
     (fg-search-current molokai-black)
     (bg-search-lazy    molokai-grey+3)
     (fg-search-lazy    molokai-fg)
     (bg-search-static  molokai-grey+3)
     (fg-search-static  molokai-fg)
     (bg-search-replace molokai-darkwine)
     (fg-search-replace molokai-pink)

     ;; Prose and Org blocks
     (bg-prose-block-contents  bg-dim)
     (bg-prose-block-delimiter bg-dim)
     (fg-prose-block-delimiter molokai-comment)
     (fg-prose-code            molokai-chartreuse)
     (fg-prose-macro           molokai-purple)
     (fg-prose-metadata        molokai-comment)
     (fg-prose-metadata-value  molokai-wheat)
     (fg-prose-tag             molokai-purple)
     (fg-prose-verbatim        molokai-gold)

     ;; Headings (Org / Markdown)
     (fg-heading-0 molokai-pink)
     (fg-heading-1 molokai-chartreuse)
     (fg-heading-2 molokai-blue)
     (fg-heading-3 molokai-orange)
     (fg-heading-4 molokai-purple)
     (fg-heading-5 molokai-gold)
     (fg-heading-6 molokai-wheat)
     (fg-heading-7 molokai-rose)
     (fg-heading-8 molokai-grey-2))
   modus-themes-vivendi-palette)
  "Color palette for the `chamomile-molokai' theme.")

;;;; Custom face overrides for Chamomile Emacs

(defconst chamomile-molokai-faces
  '(
;;;;; Modus base helper faces
    `(modus-themes-bold ((,c :inherit bold)))
    `(modus-themes-slant ((,c :inherit italic)))
    `(modus-themes-prompt ((,c :inherit bold :background ,bg-prompt :foreground ,fg-prompt)))

;;;;; Core syntax and editing
    `(font-lock-keyword-face ((,c :foreground ,molokai-pink :weight bold)))
    `(font-lock-type-face ((,c :foreground ,molokai-blue :weight bold)))
    `(font-lock-negation-char-face ((,c :foreground ,molokai-pink)))
    `(font-lock-warning-face ((,c :foreground ,molokai-rose :weight bold)))
    `(warning ((,c :foreground ,molokai-orange :weight bold)))
    `(trailing-whitespace ((,c :background ,molokai-ws-bg)))
    `(show-paren-match ((,c :background ,molokai-base03 :foreground ,molokai-gold :weight bold)))
    `(show-paren-mismatch ((,c :background ,molokai-wine :foreground ,molokai-white :weight bold)))
    `(isearch-fail ((,c :background ,molokai-darkwine :foreground ,molokai-pink :weight bold)))

;;;;; Inline completion (completion-preview-mode)
    `(completion-preview ((,c :foreground ,molokai-grey-1 :slant italic)))
    `(completion-preview-common ((,c :inherit completion-preview :foreground ,molokai-blue)))
    `(completion-preview-exact ((,c :inherit completion-preview :foreground ,molokai-chartreuse :underline t)))
    `(completion-preview-highlight ((,c :background ,molokai-dodgerblue :foreground ,molokai-fg)))

;;;;; Minibuffer (Vertico / Orderless / Marginalia)
    `(vertico-current ((,c :background ,molokai-dodgerblue :foreground ,molokai-white :extend t)))
    `(modus-themes-completion-selected ((,c :background ,molokai-dodgerblue :foreground ,molokai-white)))
    `(orderless-match-face-0 ((,c :foreground ,molokai-blue :weight bold)))
    `(orderless-match-face-1 ((,c :foreground ,molokai-pink :weight bold)))
    `(orderless-match-face-2 ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(orderless-match-face-3 ((,c :foreground ,molokai-orange :weight bold)))
    `(marginalia-documentation ((,c :foreground ,molokai-comment :slant italic)))

;;;;; Mode line (mood-line)
    `(mode-line ((,c :background ,molokai-base03 :foreground ,molokai-fg :box nil)))
    `(mode-line-inactive ((,c :background ,molokai-grey+5 :foreground ,molokai-grey-1 :box nil)))
    `(mode-line-buffer-id ((,c :foreground ,molokai-fg :weight bold)))
    `(mood-line-status-neutral ((,c :foreground ,molokai-grey-1)))
    `(mood-line-status-info ((,c :foreground ,molokai-blue)))
    `(mood-line-status-success ((,c :foreground ,molokai-chartreuse)))
    `(mood-line-status-warning ((,c :foreground ,molokai-orange)))
    `(mood-line-status-error ((,c :foreground ,molokai-pink :weight bold)))
    `(mood-line-modified ((,c :foreground ,molokai-orange :weight bold)))
    `(mood-line-unimportant ((,c :foreground ,molokai-grey-1)))

;;;;; Dashboard
    `(dashboard-banner-logo-title ((,c :foreground ,molokai-pink :weight bold)))
    `(dashboard-heading ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(dashboard-items-face ((,c :foreground ,molokai-fg)))
    `(dashboard-no-items-face ((,c :foreground ,molokai-comment :slant italic)))
    `(dashboard-footer-face ((,c :foreground ,molokai-comment :slant italic)))

;;;;; Which-Key
    `(which-key-key-face ((,c :foreground ,molokai-orange :weight bold)))
    `(which-key-separator-face ((,c :foreground ,molokai-comment)))
    `(which-key-group-description-face ((,c :foreground ,molokai-blue :weight bold)))
    `(which-key-command-description-face ((,c :foreground ,molokai-fg)))

;;;;; Diagnostics and LSP (Flymake / Eglot)
    `(flymake-error ((,c :underline (:style wave :color ,molokai-pink))))
    `(flymake-warning ((,c :underline (:style wave :color ,molokai-orange))))
    `(flymake-note ((,c :underline (:style wave :color ,molokai-blue))))
    `(flymake-end-of-line-diagnostics-face ((,c :foreground ,molokai-grey-1 :height 0.9 :slant italic)))
    `(eglot-inlay-hint-face ((,c :foreground ,molokai-comment :height 0.9 :slant italic)))
    `(eglot-highlight-symbol-face ((,c :background ,molokai-base03 :weight bold)))

;;;;; Git (diff-hl)
    `(diff-hl-insert ((,c :background ,molokai-chartreuse :foreground ,molokai-chartreuse)))
    `(diff-hl-change ((,c :background ,molokai-orange :foreground ,molokai-orange)))
    `(diff-hl-delete ((,c :background ,molokai-pink :foreground ,molokai-pink)))

;;;;; Rainbow Delimiters
    `(rainbow-delimiters-depth-1-face ((,c :foreground ,molokai-gold)))
    `(rainbow-delimiters-depth-2-face ((,c :foreground ,molokai-purple)))
    `(rainbow-delimiters-depth-3-face ((,c :foreground ,molokai-blue)))
    `(rainbow-delimiters-depth-4-face ((,c :foreground ,molokai-chartreuse)))
    `(rainbow-delimiters-depth-5-face ((,c :foreground ,molokai-orange)))
    `(rainbow-delimiters-depth-6-face ((,c :foreground ,molokai-pink)))
    `(rainbow-delimiters-unmatched-face ((,c :background ,molokai-wine :foreground ,molokai-white :weight bold)))

;;;;; Org and Org Modern
    `(org-todo ((,c :foreground ,molokai-pink :weight bold)))
    `(org-done ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(org-modern-label ((,c :height 0.95 :box (:line-width (-1 . -1) :color ,bg-main))))
    `(org-modern-todo ((,c :background ,molokai-darkwine :foreground ,molokai-pink :weight bold)))
    `(org-modern-done ((,c :background "#1f3222" :foreground ,molokai-chartreuse :weight bold)))
    `(org-modern-date-active ((,c :background ,molokai-base03 :foreground ,molokai-blue)))
    `(org-modern-date-inactive ((,c :background ,molokai-grey+5 :foreground ,molokai-grey-1)))
    `(org-modern-tag ((,c :background ,molokai-grey+5 :foreground ,molokai-purple)))
    `(org-modern-priority ((,c :background ,molokai-grey+5 :foreground ,molokai-orange :weight bold)))
    `(org-modern-symbol ((,c :foreground ,molokai-blue)))

;;;;; Compilation
    `(compilation-info ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(compilation-warning ((,c :foreground ,molokai-orange :weight bold)))
    `(compilation-error ((,c :foreground ,molokai-pink :weight bold)))
    `(compilation-line-number ((,c :foreground ,molokai-gold)))
    `(compilation-column-number ((,c :foreground ,molokai-wheat)))

;;;;; Dired and Vundo
    `(dired-ignored ((,c :foreground ,molokai-comment)))
    `(vundo-default ((,c :foreground ,molokai-grey-1)))
    `(vundo-highlight ((,c :foreground ,molokai-pink :weight bold)))
    `(vundo-saved ((,c :foreground ,molokai-chartreuse)))
    `(vundo-last-saved ((,c :foreground ,molokai-blue :weight bold)))

;;;;; Eshell
    `(eshell-prompt ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(eshell-ls-directory ((,c :foreground ,molokai-blue :weight bold)))
    `(eshell-ls-executable ((,c :foreground ,molokai-chartreuse :weight bold)))
    `(eshell-ls-symlink ((,c :foreground ,molokai-purple)))
    `(eshell-ls-archive ((,c :foreground ,molokai-orange))))
  "Custom face overrides tailored for Chamomile Emacs.")

(defconst chamomile-molokai-custom-variables nil
  "Custom variable overrides for the `chamomile-molokai' theme.")

;;;; Instantiate the theme

(modus-themes-theme
 'chamomile-molokai
 'chamomile-molokai
 "Molokai dark theme tailored for Chamomile Emacs on top of Modus themes."
 'dark
 'chamomile-molokai-palette
 'chamomile-molokai-palette-user
 'chamomile-molokai-palette-overrides
 'chamomile-molokai-faces
 'chamomile-molokai-custom-variables)

(provide 'chamomile-molokai-theme)
;;; chamomile-molokai-theme.el ends here
