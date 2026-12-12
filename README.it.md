<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(125%2F125)-brightgreen)](scripts/run_coverage.sh)

**Lingue:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | **Italiano** | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

Implementazione in **Emacs Lisp puro** del motore di stenotipia [Plover](https://github.com/opensteno/plover) per GNU Emacs — senza demone esterno né processi Python.

![emacs-plover live demo](assets/demo.gif)

## Caratteristiche

- **Motore Plover in Emacs Lisp puro**: normalizzazione RTFCRE, barra numerica (`#`) con numeri multi-cifra automatici, annullamento (`*`), traduzione greedy multi-accordo, metasintassi Plover (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), nastro di carta in tempo reale (`*Plover Tape*`).
- **Metodo di input Emacs e terminali**: `plover-steno`, finestra di accordi simultanei (`plover-chording-delay`), modalità Arpeggiate (`Space`), supporto `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) ed Evil-mode.
- **12 layout multilingue**: tra cui italiano Melani (`italian-melani`), inglese, coreano, giapponese, cinese, francese, tedesco, spagnolo, olandese, russo e vietnamita.
- **Dizionari JSON inclusi (`dicts/*.json`) e rilevamento conflitti**: cache O(1), avvisi di sovrascrittura (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), gestore ed editor interattivo (`plover-dict-manage`, `plover-dict-edit`).
- **Tester multilingue e copertura ERT al 100%**: verifica end-to-end su tutte le 12 lingue (`plover-tester-run-all`, `plover-tester-interactive`).

## Avvio rapido

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Attiva `plover-steno`
- `M-x plover-set-layout` — Seleziona layout (es. `italian-melani`)
- `M-x plover-dict-manage` — Gestisci dizionari (`RET` modifica voci, `c` conflitti, `/` cerca)
- `./scripts/run_coverage.sh` — Esegui i 22 test ERT (100% copertura)
