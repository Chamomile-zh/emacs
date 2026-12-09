# Local snippets

This directory contains 41 curated templates adapted from
[Elegant Emacs by zhaodaniu](https://github.com/zHaOdANiuu/.emacs.d),
plus space for personal templates. The source project's GNU GPL version 3 is
included in `COPYING`. The temporary reference checkout has been removed;
these templates are self-contained.

Yasnippet gives these local templates priority over the installed
`yasnippet-snippets` collection. Templates with a matching name in the same
table intentionally replace the corresponding community template; unrelated
community templates remain available. Nothing here is loaded at startup.

## Triggers

Type a trigger and press TAB, or select its Corfu candidate and press RET.

| Language / context | Triggers | Expansion |
| --- | --- | --- |
| C and C++ | `if`, `elif`, `else`, `for`, `while`, `block` | Control flow and brace blocks |
| C and C++ | `inc`, `incq`, `main`, `once` | Includes, main function, header guard |
| C++ | `fore`, `nsb`, `try`, `catch`, `vec` | Range-for, namespace block, exceptions, vector |
| Emacs Lisp | `emacs-lisp-module` | Chamomile-style module header and matching provide/footer |
| Makefile | `makec` | A small C build rule with proper recipe TABs |
| Org | `pomo` | The reference configuration's work/break tracking table |
| Markdown | `todo` | An HTML TODO comment, optionally wrapping selected text |
| HTML | `tag`, `tagi` | Multiline / inline tag with a mirrored closing tag |
| CSS | `bg`, `bgi`, `bor`, `cl`, `dispb`, `dispi`, `dispn`, `ff`, `fs` | Background, border, display, font properties |
| CSS | `mar`, `marb`, `marl`, `marr`, `mart`, `pad`, `padb`, `padl`, `padr`, `padt` | Margin and padding properties |
| Snippet editing | `snip` | A new snippet header |

Simple CC activates the `c-mode` snippet table for `.c` files and the
`c++-mode` table for C++ sources and headers. Their existing parents provide
our `cc-mode/` and `c-lang-common/` templates. This loads snippet tables, not
the legacy C/C++ major modes. A pure C file does not inherit C++-only templates.
HTML templates also work in the built-in MHTML mode. The Makefile template is
available to modes derived from `makefile-mode`, including GNU Make mode.

## Migration adjustments

- The brace trigger is `block`, not `{`, to avoid duplicating electric pairs.
- The namespace block uses `nsb`, leaving the collection's existing `ns` choices
  alone. The C Makefile skeleton uses `makec` to avoid the existing `make` trigger.
- `once` generates one header guard, not both a guard and `#pragma once`.
  Its identifier is sanitized and also works in a buffer without a file name.
- The Elisp skeleton generates this project's module structure, without another
  person's author, email, project URL, or a preselected license for new code.
- CSS `fs` now provides the valid editable field `${1:12px}`.
- Markdown TODO is a normal template with no global or direct key binding.
- Make variables such as `$(CC)` are escaped in snippet source and expand
  literally, preserving the recipe's TAB indentation.
- Streaming banners, personal license templates, Pacmacs, Porth/Perl/Scala,
  Maven/XHTML boilerplate, and the nonstandard JavaScript `Item { ... }` template
  were not imported.

## Editing and navigation

- Unmatched TAB keeps normal indentation.
- Use TAB / S-TAB to move between fields in an active template.
- `C-c & C-s`: choose and insert a template using normal completion.
- `C-c & C-n`: create a template.
- `M-x yas-describe-tables`: inspect the current buffer's templates.
- `M-x yas-reload-all`: reload edited or newly added templates.

Put personal templates in a subdirectory named after their mode, for example
`python-mode/` or `org-mode/`. Compiled `.yas-compiled-snippets.el` files are
generated artifacts and ignored by Git; editable templates belong in version
control.

Run the expansion, inheritance, ambiguity and Makefile tests with:

```sh
emacs -Q --batch -l tests/yasnippet-tests.el -f ert-run-tests-batch-and-exit
```
