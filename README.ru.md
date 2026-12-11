<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(118%2F118)-brightgreen)](scripts/run_coverage.sh)

**Языки:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | **Русский** | [Tiếng Việt](README.vi.md)

Реализация стенографического движка [Plover](https://github.com/opensteno/plover) на **чистом Emacs Lisp** для GNU Emacs — без внешнего демона Plover и без Python.

![emacs-plover live demo](assets/demo.gif)

## Возможности

- **Ядро Plover на чистом Emacs Lisp**: нормализация RTFCRE, цифровая клавиша (`#`) с автоматической склейкой многозначных чисел, отмена (`*`), жадный перевод многоаккордных последовательностей, метасинтаксис Plover (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), лента ввода в реальном времени (`*Plover Tape*`).
- **Метод ввода Emacs и терминалы**: `plover-steno`, окно одновременного нажатия (`plover-chording-delay`), режим Arpeggiate (`Space`), поддержка `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) и Evil-mode.
- **12 многоязычных раскладок**: включая русскую Trillo (`russian-trillo`), английскую, корейскую, японскую, китайскую, французскую, немецкую, испанскую, итальянскую, нидерландскую и вьетнамскую.
- **Встроенные JSON-словари (`dicts/*.json`) и проверка конфликтов**: кэширование O(1), предупреждения о перезаписи аккордов (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), интерактивный редактор (`plover-dict-manage`, `plover-dict-edit`).
- **Тестер раскладок и 100% покрытие ERT**: сквозная проверка ввода предложений для всех 12 языков (`plover-tester-run-all`, `plover-tester-interactive`).

## Быстрый старт

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Включить метод ввода `plover-steno`
- `M-x plover-set-layout` — Выбрать раскладку (например, `russian-trillo`)
- `M-x plover-dict-manage` — Управление словарями (`RET` редактор записей, `c` конфликты, `/` поиск)
- `./scripts/run_coverage.sh` — Запустить все 22 теста ERT (100% покрытие)
