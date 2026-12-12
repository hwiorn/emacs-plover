<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(125%2F125)-brightgreen)](scripts/run_coverage.sh)

**Talen:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | **Nederlands** | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

Een volledig in **Emacs Lisp** geschreven implementatie van [Plover](https://github.com/opensteno/plover)-stenografie voor GNU Emacs — zonder externe Plover-daemon of Python-proces.

![emacs-plover live demo](assets/demo.gif)

## Functies

- **Pure Emacs Lisp Plover-engine**: RTFCRE-normalisatie, cijferbalk (`#`) met automatische meercijferige getallen, ongedaan maken (`*`), greedy multi-stroke-vertaling, Plover-metasyntaxis (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), realtime Paper Tape (`*Plover Tape*`).
- **Emacs-invoermethode & terminalondersteuning**: `plover-steno`, gelijktijdig akkoordvenster (`plover-chording-delay`), Arpeggiate-modus (`Space`), ondersteuning voor `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) en Evil-mode.
- **12 meertalige steno-indelingen**: waaronder Nederlands (`dutch-stenotype`), Engels, Koreaans, Japans, Chinees, Frans, Duits, Spaans, Italiaans, Russisch en Vietnamees.
- **Meegeleverde Plover JSON-woordenboeken (`dicts/*.json`) & conflictwaarschuwingen**: O(1)-caching, conflictdetectie bij toevoegen/bewerken (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), interactieve beheerder (`plover-dict-manage`, `plover-dict-edit`).
- **Meertalige tester & 100% ERT-dekking**: end-to-end zinsverificatie voor alle 12 talen (`plover-tester-run-all`, `plover-tester-interactive`).

## Snel starten

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Activeer `plover-steno`
- `M-x plover-set-layout` — Kies een indeling (bijv. `dutch-stenotype`)
- `M-x plover-dict-manage` — Woordenboeken beheren (`RET` items bewerken, `c` conflicten, `/` zoeken)
- `./scripts/run_coverage.sh` — Draai alle 22 ERT-tests (100% functiedekking)
