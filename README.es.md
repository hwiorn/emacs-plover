<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-22%2F22%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(114%2F114)-brightgreen)](scripts/run_coverage.sh)

**Idiomas:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | **Español** | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

Implementación en **Emacs Lisp puro** del motor de estenotipia [Plover](https://github.com/opensteno/plover) para GNU Emacs — sin demonio externo ni procesos de Python.

![emacs-plover live demo](assets/demo.gif)

## Características

- **Motor Plover en Emacs Lisp puro**: normalización RTFCRE, barra numérica (`#`) con pegado automático de números de varios dígitos, deshacer (`*`), traducción codiciosa multi-acorde, metasintaxis Plover (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), cinta de papel en tiempo real (`*Plover Tape*`).
- **Método de entrada Emacs y soporte de terminal**: `plover-steno`, ventana de acordes simultáneos (`plover-chording-delay`), modo Arpeggiate (`Space`), integración con `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) y Evil-mode.
- **12 distribuciones multilingües**: incluido español (`spanish-stenotype`), inglés, coreano, japonés, chino, francés, alemán, italiano, neerlandés, ruso y vietnamita.
- **Diccionarios JSON incluidos (`dicts/*.json`) y avisos de conflicto**: caché O(1), detección de colisiones al añadir o editar (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), gestor y editor interactivo (`plover-dict-manage`, `plover-dict-edit`).
- **Verificador multilingüe y 100 % de cobertura ERT**: pruebas de extremo a extremo para los 12 idiomas (`plover-tester-run-all`, `plover-tester-interactive`).

## Inicio rápido

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Activar `plover-steno`
- `M-x plover-set-layout` — Seleccionar distribución (p. ej. `spanish-stenotype`)
- `M-x plover-dict-manage` — Administrar diccionarios (`RET` editar entradas, `c` conflictos, `/` buscar)
- `./scripts/run_coverage.sh` — Ejecutar las 22 pruebas ERT (100 % de cobertura)
