<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(118%2F118)-brightgreen)](scripts/run_coverage.sh)

**Sprachen:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | **Deutsch** | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

Eine reine **Emacs-Lisp**-Implementierung der [Plover](https://github.com/opensteno/plover)-Stenografie-Engine für GNU Emacs — ganz ohne externen Plover-Daemon oder Python-Prozess.

![emacs-plover live demo](assets/demo.gif)

## Funktionen

- **Reine Emacs-Lisp-Plover-Engine**: RTFCRE-Normalisierung, Zahlenleiste (`#`) mit automatischer Mehrstelligkeit, Rückgängig (`*`), Greedy-Mehrakkord-Übersetzung, Plover-Metasyntax (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), Echtzeit-Papierstreifen (`*Plover Tape*`).
- **Emacs-Eingabemethode & Terminal-Unterstützung**: `plover-steno`, Simultan-Akkordfenster (`plover-chording-delay`), Arpeggiate-Modus (`Space`) für Nicht-NKRO-Tastaturen, Unterstützung für `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) und Evil-mode.
- **12 mehrsprachige Steno-Layouts**: einschließlich Deutsch Regenpfeifer (`german-regenpfeifer`, `-Z → -N`) sowie Englisch, Koreanisch, Japanisch, Chinesisch, Französisch, Spanisch, Italienisch, Niederländisch, Russisch und Vietnamesisch.
- **Integrierte Plover-JSON-Wörterbücher (`dicts/*.json`) & Konfliktwarnungen**: O(1)-Caching, Konfliktprüfung beim Hinzufügen/Bearbeiten (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), interaktiver Editor (`plover-dict-manage`, `plover-dict-edit`).
- **Layout-Tester & 100 % ERT-Abdeckung**: End-to-End-Satzprüfung für alle 12 Sprachen (`plover-tester-run-all`, `plover-tester-interactive`).

## Schnellstart

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Eingabemethode `plover-steno` aktivieren
- `M-x plover-set-layout` — Layout wählen (z. B. `german-regenpfeifer`)
- `M-x plover-dict-manage` — Wörterbücher verwalten (`RET` Einträge bearbeiten, `c` Konflikte, `/` Suche)
- `./scripts/run_coverage.sh` — Alle 22 ERT-Tests mit 100 % Abdeckung ausführen
