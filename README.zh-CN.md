<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(118%2F118)-brightgreen)](scripts/run_coverage.sh)

**语言:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | **简体中文** | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

无需外部 Plover 守护进程或 Python 环境，完全使用 **纯 Emacs Lisp** 实现的 GNU Emacs [Plover](https://github.com/opensteno/plover) 速录输入引擎。

![emacs-plover live demo](assets/demo.gif)

## 核心特性

- **纯 Emacs Lisp Plover 引擎**：RTFCRE 击键标准化、数字键（`#`）与任意多位数自动粘连、`*` 撤销、贪心最长匹配多击替换、Plover 元语法（`{.}`、`{-|}`、`{^}`、`{&}`、`{MODE:...}`、`{*}`、`{*+}`、`{PLOVER:...}`）以及实时纸带记录（`*Plover Tape*`）。
- **Emacs 原生输入法与终端支持**：注册 `plover-steno` 输入法、同步并击窗口（`plover-chording-delay`）、适配非 NKRO 键盘的 Arpeggiate 模式（按 `Space` 提交）、支持 `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` 终端（`C-\` / `S-SPC`）及 Evil-mode。
- **12 种多语言速录布局**：内置中文亚伟风格对称布局（`chinese-yawei`，无词间空格）、英语、韩语、日语、法语、德语、西班牙语、意大利语、荷兰语、俄语与越南语。
- **内置多语言 Plover JSON 词典（`dicts/*.json`）与冲突管理**：O(1) 词典缓存、添加/编辑词条时自动检测并警告键位冲突（`plover-dict-check-conflicts`、`plover-dict-show-conflicts`）、支持词条原地编辑与重命名（`plover-dict-edit`、`plover-dict-manage`）。
- **全语言测试器与 100% ERT 覆盖率**：端到端验证 12 种语言从 QWERTY 击键到整句输出（`plover-tester-run-all`、`plover-tester-interactive`）。

## 快速开始

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — 启用 `plover-steno` 速录输入法
- `M-x plover-set-layout` — 切换速录布局（如 `chinese-yawei`）
- `M-x plover-term-mode` — 在终端缓冲区启用速录（`C-\` 或 `S-SPC`）
- `M-x plover-dict-manage` — 管理词典栈（`RET` 查看与编辑词条、`e` 编辑、`c` 查看冲突、`/` 搜索）
- `M-x plover-tester-run-all` — 运行 12 种语言整句输入验证

## 运行测试

```bash
./scripts/run_tests.sh
./scripts/run_coverage.sh
emacs -Q --batch -L . -l plover -f plover-tester-batch-run
```
