<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(125%2F125)-brightgreen)](scripts/run_coverage.sh)

**Langues :** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | **Français** | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

Implémentation en **Emacs Lisp pur** du moteur de sténographie [Plover](https://github.com/opensteno/plover) pour GNU Emacs — sans démon externe ni processus Python.

![emacs-plover live demo](assets/demo.gif)

## Fonctionnalités

- **Moteur Plover pur Emacs Lisp** : normalisation RTFCRE, barre numérique (`#`) et nombres multi-chiffres automatiques, annulation (`*`), traduction gloutonne multi-frappes, méta-syntaxe Plover (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), bande papier temps réel (`*Plover Tape*`).
- **Méthode de saisie Emacs & terminaux** : `plover-steno`, fenêtre d'accords simultanés (`plover-chording-delay`), mode Arpeggiate (`Space`), prise en charge de `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) et Evil-mode.
- **12 dispositions multilingues** : dont le français LaSalle (`french-lasalle`) ainsi que l'anglais, le coréen, le japonais, le chinois, l'allemand, l'espagnol, l'italien, le néerlandais, le russe et le vietnamien.
- **Dictionnaires JSON intégrés (`dicts/*.json`) & gestion des conflits** : cache O(1), avertissements de collision lors de l'ajout/édition (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), éditeur interactif (`plover-dict-manage`, `plover-dict-edit`).
- **Testeur multilingue & couverture ERT à 100 %** : vérification bout-en-bout des 12 langues (`plover-tester-run-all`, `plover-tester-interactive`).

## Démarrage rapide

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Activer `plover-steno`
- `M-x plover-set-layout` — Choisir une disposition (ex. `french-lasalle`)
- `M-x plover-dict-manage` — Gérer les dictionnaires (`RET` éditer les entrées, `c` conflits, `/` rechercher)
- `./scripts/run_coverage.sh` — Exécuter les 22 tests ERT (100 % de couverture)
