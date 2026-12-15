# AGENTS.md — Chamomile Emacs 配置

本文件帮助后续的 AI / 协作者快速理解、修改这套 Emacs 配置。所有源码注释、文档字符串和模块说明均使用英文；面向用户的界面文案按需保留原语言。

## 1. 项目概况

- 项目名：**Chamomile Emacs**（一套个人 Emacs 配置，非发行版/框架）。
- 设计哲学：**克制、懒加载、启动快、按需连接**。
  - 用 `use-package` 统一声明包与懒加载入口。
  - 所有运行期生成文件统一收进 `cache/`，主目录保持干净。
  - 能用内置/`-ts-mode` 就不额外装包；第三方单文件包本地 vendor。
- 运行环境：**GNU Emacs 31.1**（Arch Linux，X11/GTK3 构建，native-comp 开启）。

### 关键内置（Emacs 31 自带，无需安装）

- `eglot` 1.24（内置 LSP 客户端；默认自动开启 inlay-hints）
- `which-key`、`transient`、`jsonrpc` 1.0.29、`compat`（stub，版本 31.1.9999）
- `project.el`、`flymake`、`treesit`（tree-sitter 支持，语法库需另行安装）

## 2. 目录结构

```
~/.config/emacs/
├── early-init.el        # 包激活之前运行：GC、缓存路径、load-path 过滤、quickstart
├── init.el              # 入口：只 require 各模块
├── custom.el            # Custom 自动生成（gitignored），由 init-packages 加载
├── AGENTS.md            # 本文件
├── README.org           # 英文项目说明（配置思路与安装方式）
├── lisp/                # 配置模块 init-*.el（见 §5）
├── assets/              # 静态资源（如 Tomoyo.png，dashboard logo）
├── snippets/            # Curated local Yasnippet templates, personal additions and usage notes
├── cache/               # 所有运行期生成文件（gitignored，见 §6）
├── elpa/                # package.el 安装的包（gitignored）
└── vendor/              # Vendored packages, including simpcc-mode.el; loaded on demand
```

`.gitignore` 覆盖：`/cache/`、`elpa/`、`eln-cache/`、`custom.el`、`*.elc`、`auto-save-list/`、若干历史文件。**新增生成物时必须同步进 .gitignore 或重定向到 cache/。**

## 3. 启动流程

1. **early-init.el**（包激活前）
   - 调大 `gc-cons-threshold`（启动后 `emacs-startup-hook` 恢复 16 MiB），并将 `read-process-output-max` 设为 1 MiB 以优化 LSP 大响应。
   - 定义 `chamomile/cache-dir`，并把所有状态文件路径（含 `tramp-persistency-file-name`）重定向到 `cache/`（见 §6）。
   - 安装 load-path 过滤器 `chamomile/lpf` → `load-path-filter-function`（启动加速，缓存于 `cache/load-path-filter-cache.el`）。
   - 设置 `package-quickstart` 与 `package-quickstart-file`、native-comp 的 `eln-cache` 重定向。
   - 首帧外观（隐藏菜单/工具/滚动条、alpha 95%、适配平铺 WM）。
2. **包激活**：加载 `cache/package-quickstart.el`。
3. **init.el** 依次 `require`：
   `init-packages` → `init-session` → `init-ui` → `init-editor` → `init-navigation` → `init-dired` → `init-languages` → `init-lsp` → `init-org`

## 4. 代码约定（务必遵守）

- 模块文件命名 `lisp/init-*.el`，文件头 `;;; init-xxx.el --- English description -*- lexical-binding: t; -*-`，结尾 `(provide 'init-xxx)`。
- 在 `init.el` 里按依赖顺序 `require` 新模块。
- 自定义函数/变量统一前缀 **`chamomile/`**。
- 源码注释与文档字符串用英文；分节用 `;;;;`；单条说明用 `;;`。
- 统一用 `use-package`：
  - 内置包必须加 `:ensure nil`（eglot、flymake、dired、org、python、lua-mode、eshell、project、desktop、which-key、ffap、ansi-color 等）。
  - 懒加载优先用 `:defer` / `:commands` / `:bind` / `:hook` / `:mode` / `:after`；新增包时先找合适的懒加载入口，只有必须全局常驻的 minor-mode 才可例外。
  - 全局 `use-package-always-ensure t`（init-packages.el），所以普通包无需写 `:ensure`。
- 包源只有 **MELPA + GNU ELPA**（init-packages.el）。若某包只在 NonGNU ELPA，需临时加 `("nongnu" . "https://elpa.nongnu.org/nongnu/")`（历史上为 typst-ts-mode 加过、后又移除）。

## 5. 模块职责速查

| 文件 | 职责 | 关键点 |
|------|------|--------|
| `init-packages.el` | custom-file、包源、use-package、安装失败自动 refresh（每会话至多一次） | `chamomile/package-install-with-refresh` |
| `init-session.el` | 命名会话的手动保存、恢复、更新与删除 | 内置 desktop，按需加载；`C-c s s/l/u/d`；数据在 `cache/sessions/` |
| `init-ui.el` | 主题、字体、状态栏、Git 行数统计、Which-Key 英文前缀、行号、Dashboard | doom-themes + doom-modeline + dashboard + which-key |
| `init-editor.el` | Undo、保存与退出、基础编辑、Yasnippet、多光标、尾随空格、Elisp、PDF/EPUB 阅读 | `C-c c s/n/w`、`C-c m l/a/n/p`、`C-,`、`emureader` |
| `init-navigation.el` | Vertico/Orderless/Marginalia/Consult、Git、Ace Window/Winner、Eshell 抽屉、项目管理、FFAP/rgrep | `C-c f o/i/l/r/g/f`、`C-c p p/a/d`、`C-c e`、`C-c <left>/<right>` |
| `init-dired.el` | Dired、Wdired、Material SVG 图标、外部打开、Git 忽略项变暗、Image Dired | 按需加载；缩略图数据在 `cache/image-dired/` |
| `init-languages.el` | 各语言主模式、编译 F5/F6 与 `C-c c c/r` | `chamomile/compile-context` 按语言预填构建命令 |
| `init-lsp.el` | Eglot、Flymake、Corfu、Cape 与 Snippet 合并补全 | `chamomile/eglot-local-servers`；`C-c c a/R/f/o/i/t/h/I/q/d/D`；`eglot-autoshutdown` |
| `init-org.el` | Org 核心、org-modern 美化、agenda/capture/clock、cliplink | 统一前缀 `C-c o a/c/j/l/t/h`；目录 `~/org/`；Capture 模板 p/K/t/d/m/w |

### 快捷键前缀约定（联想记忆，Which-Key 集中配置于 `init-ui.el`）

新增用户快捷键时优先归入对应前缀并同步更新 `init-ui.el` 的 `which-key-add-key-based-replacements`（前缀组标签以 `+` 开头）：

- `C-c c` (`+Code`)：`a` 代码操作、`R` 重命名、`f` 格式化、`o` 整理导入、`i` 查实现、`t` 查类型定义、`h` 悬停文档、`I` 切换 inlay hints、`q` 重连 LSP、`d`/`D` buffer/project 诊断、`c`/`r` 编译/重编译、`w` 清理尾空格、`s`/`n` 插入/新建 snippet
- `C-c <left>` / `C-c <right>` (`winner undo/redo`)：撤回/重做窗口布局
- `C-c e` (`toggle eshell`)：开关底部 Eshell 抽屉
- `C-c f` (`+Find`)：`o` 打开光标处文件/头文件、`i` imenu、`l` 搜当前行、`r` ripgrep、`g` rgrep 选区、`f` 找文件
- `C-c m` (`+Multi-cursor`)：`l`/`a`/`n`/`p` 多光标入口（同时保留 `C->`/`C-<`/`C-S-c C-S-c`/`C-c C-<` 及 `mc/keymap` 内的 `C-c C-s`/`C-c C-d`）
- `C-c o` (`+Org`)：`a` agenda、`c` capture、`j` 跳转当前计时、`l` 插入剪贴板链接、`t` 插入剪贴板任务、`h` 复制标题
- `C-c p` (`+Project`)：`p` 切换、`a` 添加、`d` 移除（`C-x p` 保持内置 project 键位干净）
- `C-c s` (`+Session`)：`s` 保存、`l` 恢复、`u` 更新当前、`d` 删除

### 当前重点配置

- **主题**：`doom-themes` → `doom-solarized-dark-high-contrast`（init-ui.el）。
- **字体**：默认 `Ioskeley Mono`（height 120），CJK 用 `Noto Sans CJK SC`；通过 `after-init-hook` 与 `after-make-frame-functions` 覆盖初始、新建（`C-x 5 2`）及 daemon GUI Frame。
- **状态栏与行号**：`doom-modeline`（height 28、图标开、minor-modes 开）；`init-ui.el` 中的 `chamomile/git-line-stat`（+N -M）通过 `mode-line-misc-info` 正常显示在 doom-modeline 中。相对行号与尾随空格高亮默认关闭，仅在 `prog-mode` / `text-mode` / `conf-mode` 中开启。
- **Dashboard**：`dashboard` 包，logo 用 `assets/Tomoyo.png`（height 250px），标题 "Welcome back，Chamomile"；依次显示 recents/projects/sessions/bookmarks 各 5 条，分别用 r/p/s/b 快速跳转。Sessions 按最近保存排序，点击或 RET 恢复文件和窗口布局（`C-c s s` 保存）。会话仅手动保存，不在启动时自动恢复，不保存未写入文件的编辑内容或运行中的终端/LSP 等进程。
- **Dashboard projects**: `C-c p a` remembers the current project (or prompts outside one), `C-c p d` forgets a selected root after confirmation without deleting files, and `C-c p p` switches projects. These use `project.el` and `cache/projects.eld`; an existing Dashboard refreshes immediately. Dashboard's own DEL/Backspace also removes project entries. Only five roots are shown; these are directory records, not saved file/window sessions.
- **LSP & 补全**：语言服务器（需在 PATH）为 clangd、rust-analyzer、zls、typescript-language-server、lua-language-server、bash-language-server，打开本地文件按 `chamomile/eglot-local-servers` 自动 `eglot-ensure`；开启 `eglot-autoshutdown` 并关闭默认事件日志缓冲。Flymake 在 `prog-mode` 自动开启并在底部侧窗显示诊断。Corfu 在所有带文件的 `prog-mode`/`text-mode` 手动可用，在 Eglot / Elisp / `*scratch*` / Eshell 自动弹出。
- **C/C++**: `vendor/simpcc-mode.el` replaces CC Mode for C/C++ files (two-space indentation). `chamomile/simpcc-c-mode` is a thin Simple CC derivative for `.c` files, preserving the `c` LSP ID and `cc` single-file compiler; other C/C++ headers and sources use `simpcc-mode` with the `cpp` ID and `c++`. Both share clangd and retain save-time whitespace cleanup. Configure the mode in `init-languages.el` and its server in `init-lsp.el`.
- **编译**：`F5` / `C-c c c` 编译（按语言预填）、`F6` / `C-c c r` 重编译。
- **Snippets**: `yasnippet` + `yasnippet-snippets` enable in programming/text file buffers; non-file buffers defer until the first edit. TAB expands matching triggers and otherwise indents; TAB / S-TAB navigates active fields. `C-c c s` (or `C-c & C-s`) chooses a template and `C-c c n` (or `C-c & C-n`) creates one. `snippets/` contains 41 curated local templates plus personal additions; see its README for triggers and migration notes (`block`, `nsb`, `makec`, `emacs-lisp-module`, `pomo`, `todo`, etc.). C/C++ templates live in the existing parent tables `cc-mode` and `c-lang-common` to avoid duplicate inherited triggers. Generated `.yas-compiled-snippets.el` files are ignored. Simple C activates the `c-mode` table, while C++ activates `c++-mode`, without switching major modes. `yasnippet-capf` merges with Eglot/Elisp completion through Cape, preserving server candidates and other CAPFs.
- **Dired**: `b` goes up, `-` creates an empty file, `e` / `C-c C-e` enters Wdired (`C-c C-c` commits, `C-c C-k` aborts), `C-c C-o` opens marked local files via `xdg-open`, and `C-c C-t` shows image thumbnails. RET remains inside Emacs and deletion confirmations are preserved. Material SVG icons load only in local GUI buffers. Git ignored-entry dimming checks listed paths with NUL-delimited `git check-ignore`, skips remote directories, and replaces overlays on refresh.

## 6. cache/ 里的生成文件（全部 gitignored）

`early-init.el` 里用 `chamomile/cache-dir` 统一重定向。目录内容：

```
cache/
├── places.eld               # save-place 位置
├── recentf.eld              # recentf
├── projects.eld             # project-list-file
├── bookmarks.eld            # 书签
├── history                  # savehist
├── tramp                    # TRAMP 连接历史缓存（tramp-persistency-file-name）
├── auto-save/  auto-save-list/   # 自动保存
├── eshell/                  # eshell 目录
├── image-dired/             # Thumbnails, tags, and temporary rotated images
├── transient/               # transient 历史（history/levels/values.el）
├── sessions/<name>/desktop.el    # 命名会话：文件、位置、Frame 与窗口布局
├── eln-cache/               # native-comp 缓存
├── package-quickstart.el(.elc)   # 包快速启动缓存
└── load-path-filter-cache.el     # chamomile/lpf 的缓存
```

**新增任何"会写文件"的包时**，若它默认写到 `user-emacs-directory`，应把其路径重定向到 `cache/`（在包首次加载前 set，通常放 early-init.el 或 use-package `:init`）。

## 7. 常见任务（recipes）

### 新增一个包
1. 找到合适的模块，加 `use-package`（内置包加 `:ensure nil`）。
2. **优先考虑懒加载**：在不影响使用的前提下，用 `:defer` / `:commands` / `:bind` / `:hook` / `:mode` / `:after` 触发加载，避免启动即 `require`。若某个全局 minor-mode 必须常驻（如 vertico），在注释里说明原因。
3. 若只在 NonGNU ELPA：先在 init-packages.el 加 nongnu 源。
4. 装完包后若用 batch 安装（见 §8 坑 1），记得重建 quickstart。

### 新增一个主模式
在 `init-languages.el` 用 `:mode` 关联后缀。

### 新增一个 LSP 服务器
1. `chamomile/eglot-local-servers` 加 `("server" mode...)`。
2. 若 eglot 不认识该 mode→server 映射，在 eglot `:config` 里 `add-to-list 'eglot-server-programs`。

### 重定向某包的保存文件到 cache/
在该包加载前 `setq` 其 `xxx-file` 变量，路径用 `(expand-file-name "name" chamomile/cache-dir)`。

## 8. 坑与教训（重要，务必读完）

1. **package-quickstart 缓存过期**：用 `emacs --batch` 里的 `package-install` 装包**不会**自动重建 `cache/package-quickstart.el`。后果：下次启动报 `Cannot load X`（X 明明已安装）。**修法**：删除 `cache/package-quickstart.el*`，或用 `package-quickstart-refresh` 重建。交互式 `M-x package-install` 则会自动刷新，无此问题。

2. **`treesit-language-source-alist` 是 treesit 加载后才有的变量**：不要在顶层 `add-to-list`，否则启动报 `Symbol's value as variable is void`。正确写法：`(with-eval-after-load 'treesit (add-to-list ...))`。

3. **cache/ 重定向只在 early-init 生效**：`chamomile/cache-dir` 及大部分 `xxx-file` 在 early-init.el 设置。要改生成文件位置，优先改这里。

4. **长驻 daemon 持有旧配置**：改了配置必须**重启所有 Emacs 进程（含 `emacs --daemon`）**。否则旧进程内存里还装着已卸载的包/旧配置，会继续按旧行为写文件（曾导致 `.persistent-scratch`、`project-window-list`、根目录 `places.eld`/`recentf.eld` 等孤儿文件反复出现）。排查：`pgrep -a emacs` 找出所有实例；`kill <pid>` 后再删孤儿文件。

5. **用户经常手动回退/编辑配置**：改前 `git status` 确认现状；不要假设之前会话的改动还在（主题/字体/模块都曾被用户自行改回）。

6. **`custom.el` 是自动生成的**：不要手改 `package-selected-packages`（它 gitignored，是包管理的产物）。

7. **org-modern 被用户高度自定义**（init-org.el）：标题星号、复选框、列表符号、代码块边框都改过，修改时注意保留这些自定义外观。

## 9. 验证与测试

语法检查（单文件）：
```bash
emacs --batch --eval '(progn (find-file "lisp/init-xx.el") (check-parens))'
```

批处理加载测试（模拟启动，注意指定 package-user-dir 与 quickstart）：
```bash
emacs --batch --eval '
  (progn
    (setq package-user-dir (expand-file-name "elpa" user-emacs-directory))
    (setq package-quickstart t)
    (setq package-quickstart-file (expand-file-name "cache/package-quickstart.el" user-emacs-directory))
    (require (quote package)) (package-initialize)
    (require (quote some-package)))'
```

改完任何 elisp 后至少跑一遍 `check-parens`；动了包安装后重建 quickstart；改了 early-init/init 后建议重启全部 Emacs 实例验证无启动报错。

Snippet integration tests (all 41 local expansions, trigger ambiguity, header guards, Make recipes, TAB fallback, language tables and merged CAPFs):
```bash
emacs -Q --batch -l tests/yasnippet-tests.el -f ert-run-tests-batch-and-exit
```

Dired integration tests (including Git, Wdired, SVG assets and real thumbnails):
```bash
emacs -Q --batch -l tests/dired-tests.el -f ert-run-tests-batch-and-exit
```

## 10. 系统依赖（Arch Linux）

- **emureader**（PDF/EPUB 阅读）：`sudo pacman -S libmupdf`（提供头文件/lib/pkg-config）；首次使用前 `M-x emureader-build` 编译原生模块。
- **字体**：`Ioskeley Mono`（默认代码字体）、`Noto Sans CJK SC`（中文）。二者缺一会回退。
- **LSP**：clangd / rust-analyzer / zls / typescript-language-server / lua-language-server / bash-language-server。
- **构建工具**：cargo、zig、go、cmake、make、gcc（用于 F5/F6 编译和 emureader 构建）。
- **Dired**: `xdg-utils` provides `xdg-open`; `imagemagick` provides thumbnail conversion (`convert`). Material icons use SVG support, not an additional icon font.
