;;; simpcc-mode.el --- Simple C/C++ mode -*- lexical-binding: t; -*-

;;; Code:

(defgroup simpcc-mode nil
  "Simple CC mode group."
  :prefix "simpcc-mode"
  :group 'languages)

(defcustom simpcc-indent-width 2
  "Indentation width in spaces for `simpcc-mode'."
  :type 'integer
  :group 'simpcc-mode)

(defcustom simpcc-mode-syntax-table
  (let ((table (make-syntax-table)))
    (modify-syntax-entry ?/ ". 124b" table)
    (modify-syntax-entry ?* ". 23" table)
    (modify-syntax-entry ?\n "> b" table)
    (modify-syntax-entry ?# "." table)
    (modify-syntax-entry ?' "\"" table)
    (modify-syntax-entry ?< "." table)
    (modify-syntax-entry ?> "." table)
    (modify-syntax-entry ?& "." table)
    (modify-syntax-entry ?| "." table)
    (modify-syntax-entry ?% "." table)
    (modify-syntax-entry ?+ "." table)
    (modify-syntax-entry ?- "." table)
    (modify-syntax-entry ?= "." table)
    table)
  "Syntax table for `simpcc-mode'."
  :type 'sexp
  :group 'simpcc-mode)

(defcustom simpcc-types
  '("FILE"
    "char" "int" "long" "short" "void" "bool" "float" "double" "signed" "unsigned"
    "wchar_t"
    "char8_t" "char16_t" "char32_t"
    "int8_t"  "int16_t"  "int32_t"  "int64_t"
    "uint8_t" "uint16_t" "uint32_t" "uint64_t"
    "float16_t" "float32_t" "float64_t" "float128_t" "bfloat16_t"
    "size_t"
    "intptr_t" "uintptr_t" "ptrdiff_t"
    "va_list")
  "Simple CC base type list."
  :type '(repeat string)
  :group 'simpcc-mode)

(defcustom simpcc-keywords
  '("module" "export" "import"
    "class" "struct" "union" "enum" "typedef" "using"
    "decltype" "sizeof" "alignas" "alignof" "typeid"
    "auto" "const" "constexpr" "consteval" "constinit" "volatile"
    "extern" "static" "thread_local" "register"
    "operator" "inline" "explicit" "virtual" "override" "noexcept"
    "public" "protected" "private" "final" "friend" "mutable"
    "new" "delete" "this"
    "template" "typename" "requires" "concept"
    "static_cast" "dynamic_cast" "const_cast" "reinterpret_cast"
    "if" "else" "switch" "case" "default"
    "while" "do" "for" "break" "continue"
    "goto" "return"
    "try" "catch" "throw"
    "co_await" "co_return" "co_yield"
    "and" "and_eq" "or" "or_eq" "not" "not_eq" "xor" "xor_eq"
    "bitand" "bitor" "compl"
    "namespace" "asm" "static_assert" "reflexpr" "synchronized" "atomic_cancel"
    "atomic_commit" "atomic_noexcept")
  "Simple CC keywords."
  :type '(repeat string)
  :group 'simpcc-mode)

(defcustom simpcc-constant
  '("true" "false" "nullptr" "NULL"

    ;; GNU
    "__GNUC__" "__FUNCTION__" "__PRETTY_FUNCTION__" "__func__"

    ;; Standard
    "__LINE__" "__FILE__" "__DATE__" "__TIME__"
    "__STDC__" "__STDC_VERSION__" "__STDC_HOSTED__"

    ;; C99
    "__STDC_ISO_10646__"
    "__STDC_IEC_559_COMPLEX__"
    "__STDC_MB_MIGHT_NEQ_WC__"
    "__VA_ARGS__"

    "LLONG_MIN" "LLONG_MAX" "ULLONG_MAX"
    "INT8_MIN" "INT16_MIN" "INT32_MIN" "INT64_MIN"
    "INT8_MAX" "INT16_MAX" "INT32_MAX" "INT64_MAX"
    "UINT8_MAX" "UINT16_MAX" "UINT32_MAX" "UINT64_MAX"
    "INTPTR_MIN" "INTPTR_MAX" "UINTPTR_MAX"
    "INTMAX_MIN" "INTMAX_MAX" "UINTMAX_MAX"
    "PTRDIFF_MIN" "PTRDIFF_MAX"
    "SIG_ATOMIC_MIN" "SIG_ATOMIC_MAX"
    "SIZE_MAX"
    "WCHAR_MIN" "WCHAR_MAX"
    "WINT_MIN" "WINT_MAX")
  "Simple CC constants."
  :type '(repeat string)
  :group 'simpcc-mode)

(defcustom simpcc-font-lock-keywords
  `(("# *\\(warn\\|error\\)" . font-lock-warning-face)
    ("# *[#a-zA-Z0-9_]+" . font-lock-preprocessor-face)
    ("# *include\\(?:_next\\)?\\s-+\\(\\(<\\|\"\\).*\\(>\\|\"\\)\\)" . (1 font-lock-string-face))
    ("\\_<defined\\_>" . font-lock-preprocessor-face)
    ;; Numeric literals including C++14 digit separators
    ("\\_<\\(?:0[xX][0-9a-fA-F']+\\|0[bB][01']+\\|0[0-7']+\\|[0-9][0-9']*\\(?:\\.[0-9']*\\)?\\(?:[eEpP][+-]?[0-9']+\\)?[uUlLfFzZ]*\\)\\_>"
     . font-lock-constant-face)
    ;; C++ attributes: [[nodiscard]] [[deprecated]]
    ("\\[\\[[ \t]*\\([A-Za-z_][A-Za-z0-9_]*\\)" (1 font-lock-builtin-face))
    ;; C++26 reflection tokens
    ("\\(\\^\\^\\|\\[:\\)" . font-lock-builtin-face)
    (":\\]" . font-lock-builtin-face)
    (,(regexp-opt simpcc-keywords 'symbols) . font-lock-keyword-face)
    (,(regexp-opt simpcc-types 'symbols) . font-lock-type-face)
    (,(regexp-opt simpcc-constant 'symbols) . font-lock-constant-face)
    (,(regexp-opt '("__attribute__" "__declspec") 'symbols) . font-lock-constant-face))
  "Font-lock keywords for `simpcc-mode'."
  :type 'sexp
  :group 'simpcc-mode)

(defconst simpcc-imenu-generic-expression
  '(("Namespace" "^[ \t]*namespace[ \t]+\\([A-Za-z_][A-Za-z0-9_:]*\\)" 1)
    ("Type" "^[ \t]*\\(?:class\\|struct\\|union\\|enum\\(?:[ \t]+class\\)?\\)[ \t]+\\([A-Za-z_][A-Za-z0-9_]*\\)[ \t]*\\(?:[:{]\\|$\\)" 1)
    ("Function" "^[ \t]*\\(?:[A-Za-z_][A-Za-z0-9_:*&<> \t]+?[ \t*&]+\\)\\([A-Za-z_~][A-Za-z0-9_:~]*\\)[ \t]*([^;]*)[ \t]*\\(?:const\\|noexcept\\|override\\|final\\|->[^;{]+\\|[ \t]\\)*{" 1))
  "Lightweight Imenu patterns used when no LSP server is attached.")

(defun simpcc--syntax-propertize (start end)
  "Mark C++14 numeric digit separators between START and END as punctuation.
Character literals such as \\='a\\=', L\\='a\\=', and u8\\='a\\=' are preserved."
  (goto-char start)
  (while (re-search-forward
          "\\_<\\(?:0[xX][0-9A-Fa-f']+\\|0[bB][01']+\\|[0-9][0-9']*\\(?:\\.[0-9']*\\)?\\(?:[eEpP][+-]?[0-9']+\\)?\\)"
          end t)
    (let ((lit-start (match-beginning 0))
          (lit-end (match-end 0)))
      (save-excursion
        (goto-char lit-start)
        (while (search-forward "'" lit-end t)
          (let ((pos (1- (point))))
            (when (and (> pos lit-start)
                       (< (point) lit-end)
                       (memq (char-syntax (char-before pos)) '(?w ?_))
                       (memq (char-syntax (char-after (point))) '(?w ?_)))
              (put-text-property pos (point)
                                 'syntax-table (string-to-syntax ".")))))))))

(defun simpcc--line-code-end ()
  "Return the end position of code on the current line, ignoring trailing comments."
  (save-excursion
    (let ((bol (line-beginning-position))
          (eol (line-end-position)))
      (goto-char eol)
      (let ((ppss (syntax-ppss eol)))
        (when (nth 4 ppss)
          (goto-char (max bol (nth 8 ppss)))))
      (while (and (> (point) bol)
                  (or (not (zerop (skip-chars-backward " \t" bol)))
                      (and (>= (- (point) bol) 2)
                           (eq (char-before) ?/)
                           (eq (char-before (1- (point))) ?*)
                           (let ((pos (point)))
                             (and (forward-comment -1)
                                  (if (< (point) bol)
                                      (progn (goto-char bol) nil)
                                    (< (point) pos)))))))
        nil)
      (point))))

(defun simpcc--prev-line-continuation-indent ()
  "Return continuation indentation from the previous line, or nil if none applies."
  (save-excursion
    (when (zerop (forward-line -1))
      (back-to-indentation)
      (let* ((code-start (point))
             (code-end (simpcc--line-code-end)))
        (when (> code-end code-start)
          (let ((code (buffer-substring-no-properties code-start code-end))
                (last-char (char-before code-end))
                (prev-indent (current-indentation)))
            ;; Completed statements and block boundaries do not continue onto the next line.
            ;; Use 2x indent width for continuations to match clangd's default LLVM style.
            (unless (memq last-char '(?\; ?\{ ?\} ?\:))
              (cond
               ((eq last-char ?\()
                (+ prev-indent (* 2 simpcc-indent-width)))
               ((string-match-p "\\`return\\_>" code)
                (if (eq last-char ?=)
                    (+ prev-indent (* 2 simpcc-indent-width))
                  (forward-word 1)
                  (skip-chars-forward " \t")
                  (current-column)))
               ((string-match-p "\\`\\(?:if\\|else\\|while\\|for\\)\\_>" code)
                (+ prev-indent simpcc-indent-width))
               ((memq last-char '(?= ?+ ?- ?* ?/ ?& ?| ??))
                (+ prev-indent (* 2 simpcc-indent-width)))))))))))

(defun simpcc--proper-indentation (parse-status)
  "Compute the indentation column for the current line given PARSE-STATUS."
  (let ((paren-start    (nth 1 parse-status))
        (in-comment     (nth 4 parse-status))
        (str-or-cmt-pos (nth 8 parse-status)))
    (save-excursion
      (back-to-indentation)
      (cond
       ;; Preprocessor directives start at the first column.
       ((looking-at-p "#")
        (prog-first-column))

       ;; Lines inside an already-open /* ... */ block comment.
       ((and in-comment str-or-cmt-pos)
        (let ((cmt-col (save-excursion
                         (goto-char str-or-cmt-pos)
                         (current-column))))
          (if (or (looking-at-p "$") (looking-at-p "\\*"))
              (1+ cmt-col)
            (+ cmt-col 2))))

       ;; Closing delimiters align with the line of their opening delimiter.
       ((looking-at-p "[]})]")
        (if (not paren-start)
            (prog-first-column)
          (goto-char paren-start)
          (back-to-indentation)
          (current-column)))

       ;; Leading binary operator continuation (exclude // and /* comments).
       ((and (looking-at-p "[|&+*/-]")
             (not (looking-at-p "//\\|/\\*")))
        (if paren-start
            (progn
              (goto-char paren-start)
              (back-to-indentation)
              (+ (current-column) (* 3 simpcc-indent-width)))
          (* 2 simpcc-indent-width)))

       ;; Continuation or unbraced control-flow body from the previous line.
       ((simpcc--prev-line-continuation-indent))

       ;; Default indentation inside an enclosing delimiter.
       (paren-start
        (let ((label-p (looking-at-p "\\_<[A-Za-z_][A-Za-z0-9_]*\\_>:\\(?:[^:]\\|$\\)"))
              (case-p (looking-at-p "\\_<\\(?:case\\|default\\)\\_>")))
          (goto-char paren-start)
          (back-to-indentation)
          (+ (current-column)
             (* simpcc-indent-width
                (cond
                 ;; Match clangd's default LLVM IndentCaseLabels: false.
                 ((looking-at-p "\\_<switch\\_>")
                  (if case-p 0 1))
                 ;; Match clangd's default LLVM ContinuationIndentWidth: 4 inside parens.
                 ((eq (char-after paren-start) ?\() 2)
                 (label-p 0)
                 (t 1))))))

       (t (prog-first-column))))))

(defun simpcc-indent-line ()
  "Indent the current line according to `simpcc--proper-indentation'."
  (let* ((parse-status
          (save-excursion (syntax-ppss (line-beginning-position))))
         (offset (- (point) (save-excursion (back-to-indentation) (point)))))
    (unless (nth 3 parse-status)
      (indent-line-to (simpcc--proper-indentation parse-status))
      (when (> offset 0) (forward-char offset)))))

(define-derived-mode simpcc-mode prog-mode "Simple CC"
  "Simple major mode for editing C/C++ files."
  :syntax-table simpcc-mode-syntax-table
  (setq-local font-lock-defaults '(simpcc-font-lock-keywords))
  (setq-local syntax-propertize-function #'simpcc--syntax-propertize)
  (setq-local indent-line-function #'simpcc-indent-line)
  (setq-local comment-start "// ")
  (setq-local comment-end "")
  (setq-local comment-start-skip "\\(?://+\\|/\\*+\\)\\s-*")
  (setq-local indent-tabs-mode nil)
  (setq-local tab-width simpcc-indent-width)
  (setq-local imenu-generic-expression simpcc-imenu-generic-expression)
  (setq-local electric-indent-chars
              (append '(?\{ ?\} ?\: ?\#) electric-indent-chars)))

(provide 'simpcc-mode)
;;; simpcc-mode.el ends here
