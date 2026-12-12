<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(125%2F125)-brightgreen)](scripts/run_coverage.sh)
[![Dictionaries](https://img.shields.io/badge/Bundled%20Dicts-12%20JSON%20Files-orange)](dicts/)

**Languages:** **English** | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

A pure Emacs Lisp implementation of [Plover](https://github.com/opensteno/plover) stenography for GNU Emacs — no external Plover daemon or Python process required.

![emacs-plover live demo](assets/demo.gif)

---

## Features

- **Pure Emacs Lisp Plover Core Engine**
  - Canonical RTFCRE stroke normalization, implicit hyphens, number bar (`#`) with automatic arbitrary multi-digit number gluing (`123`, `2026`), and undo (`*`).
  - Greedy longest-outline translation with multi-stroke replacement and full state rollback on undo.
  - Plover formatting meta-syntax: punctuation (`{.}`, `{,}`, `{!}`, `{?}`, `{:}`, `{;}`), capitalization (`{-|}`, `{>}`, `{<}`, `{~|...}`), attach (`{^...}`, `{...^}`), glue fingerspelling (`{&a}`..`{&z}`), modes (`{MODE:CAPS/LOWER/TITLE/CAMEL/SNAKE/RESET}`), retrospective commands (`{*-|}`, `{*>}`, `{*<}`, `{*!}`, `{*?}`, `{*}`, `{*+}`), cursor keys (`{#Left}`, `{#Right}`, `{#Up}`, `{#Down}`, `{#Delete}`), system commands (`{PLOVER:SUSPEND/RESUME/TOGGLE}`), and configurable spacing (`before` / `after` / `none`).
  - English orthography suffix joining (`make + ing → making`, `carry + ed → carried`, `box + s → boxes`, `happy + ly → happily`) and suffix-key fallback (`-S`, `-D`, `-G`, `-Z`).
  - Real-time **Display & Event Log** (`M-x plover-show-display` / `M-x plover-toggle-display` → `*Plover Tape*`) showing live chord status, key-column aligned Paper Tape, and system logs (background downloads, conflicts, layout switches) with bounded line trimming (`plover-tape-max-lines`).
- **Native Emacs Input & Terminal Emulator Integration**
  - Registered Emacs input method (`"plover-steno"`). Inline chord preedit overlays are **hidden by default** during normal typing (`plover-show-preedit-overlay` = `nil`; toggle with `M-x plover-toggle-preedit-overlay`).
  - Simultaneous chording window (`plover-chording-delay`, default `0.08s`) with Backspace key-popping, plus **Arpeggiate mode** (`M-x plover-toggle-arpeggiate-mode`, commit with `Space`, cancel with `ESC`) for non-NKRO keyboards.
  - Terminal emulator support (`plover-term-mode`, toggled via `C-\` or `S-SPC`) across `term`, `ansi-term`, `vterm`, `vtermrs`, and `eat`, with grid/stream preedit overlays and terminal-safe undo restoration.
  - Evil-mode compatible (translates in `insert`/`replace`/`emacs` states; passes through in `normal`/`visual`).
- **12 Multilingual Steno Layouts & Extensible Layout Registry**
  - Modeled on [Plover Wiki: Steno layouts and supported languages](https://plover.wiki/index.php/Steno_layouts_and_supported_languages), covering English, Korean (Stenotype & CAS with live Hangul syllable composition), Japanese (Kana), Chinese (Yawei), French (LaSalle), German (Regenpfeifer), Spanish, Italian (Melani), Dutch, Russian (Trillo), and Vietnamese.
  - Register custom layouts with `plover-register-layout` and switch interactively with `M-x plover-set-layout`.
- **Bundled Multilingual Plover JSON Dictionaries & Conflict-Aware Editor**
  - Ships 12 lightweight starter Plover JSON dictionaries in `dicts/*.json` (lazily cached in O(1)), plus **asynchronous background downloading** (`M-x plover-dict-download-official` fetches official Plover `main.json` ~147k entries & `commands.json` without blocking Emacs; `M-x plover-dict-download-url` fetches any Plover `.json` URL in the background and auto-loads on restart).
  - Layered priority dictionary stack with automatic **conflict detection and warnings** on add/edit (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`).
  - Interactive dictionary stack manager (`M-x plover-dict-manage`), full-stack search (`M-x plover-dict-search`), in-place & rename editing (`M-x plover-dict-edit`), and tabulated entry editor (`plover-dict-entries-mode`).
- **Performance & Verification**
  - O(1) key-index and QWERTY hash caches on each steno system, bounded translation history, and bounded paper tape (1,000 consecutive strokes in ~0.03s).
  - End-to-end multilingual QWERTY-to-sentence tester (`M-x plover-tester-run-all`, `M-x plover-tester-interactive`), built-in dictionary integrity validator, and **100% ERT function coverage** (23 tests, 125/125 functions).

---

## Installation

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)

;; Optional: adjust simultaneous chording window (default 0.08s)
(setq plover-chording-delay 0.08)

;; Optional: customize user dictionary storage directory
(setq plover-user-dictionary-directory
      (expand-file-name "plover-dicts" user-emacs-directory))
```

---

## Usage

| Command / Keybinding | Description |
|---|---|
| `M-x plover-activate` or `C-\` → `plover-steno` | Activate Plover stenography input method in current buffer |
| `M-x plover-set-layout` | Switch between the 12 registered multilingual layouts |
| `M-x plover-toggle-arpeggiate-mode` | Toggle Arpeggiate mode (`Space` commits chord) for non-NKRO keyboards |
| `M-x plover-term-mode` (`C-\` or `S-SPC` in terminal) | Toggle Plover input inside `term`/`vterm`/`vtermrs`/`eat` |
| `M-x plover-show-display` / `M-x plover-toggle-display` | Show or toggle the Plover Display & Event Log buffer (`*Plover Tape*`) |
| `M-x plover-toggle-preedit-overlay` | Toggle optional inline `[STROKE]` preedit overlay at point (off by default) |
| `M-x plover-dict-add` | Add stroke → translation to user dictionary (with conflict warnings & auto-save) |
| `M-x plover-dict-edit` | Edit translation in place or rename a stroke (with conflict checks) |
| `M-x plover-dict-remove-entry` | Remove a stroke from the user dictionary |
| `M-x plover-dict-lookup` | Look up translation for a stroke outline |
| `M-x plover-dict-reverse-lookup` | Find all strokes producing a given translation |
| `M-x plover-dict-search` | Substring search across strokes and translations in all active dictionaries |
| `M-x plover-dict-show-conflicts` | Display all stroke collisions across enabled dictionaries |
| `M-x plover-dict-download-official` | Download official Plover dictionaries (`main.json` ~147k, `commands.json`) asynchronously in the background |
| `M-x plover-dict-download-url` | Download, validate, and activate any Plover `.json` dictionary URL asynchronously in the background |
| `M-x plover-dict-add-file` | Load a local Plover `.json` dictionary with custom priority |
| `M-x plover-dict-manage` | Open dictionary stack manager (`RET` edit entries, `D` download official, `e` edit, `c` conflicts, `/` search, `+`/`-` priority, `a`/`d`/`l`/`t`/`s`/`g`) |
| `M-x plover-tester-run-all` | Run end-to-end QWERTY-to-sentence verification across all 12 layouts |
| `M-x plover-tester-interactive` | Interactive practice & verification buffer for any layout (`C-c C-c` to check) |

### Standard 23-Key QWERTY Steno Keymap (Stenotype)

```text
Number bar (#):  1  2  3  4  5  6  7  8  9  0  -  =
Upper row:       q(S-) w(T-) e(P-) r(H-) t(*) y(*) u(-F) i(-P) o(-L) p(-T) [(-D)
Home row:        a(S-) s(K-) d(W-) f(R-) g(*) h(*) j(-R) k(-B) l(-G) ;(-S) '(-Z)
Vowels (thumbs):             c(A-) v(O-)      n(-E) m(-U)
Arpeggiate key:                     [ Space ]
```

---

## Supported Multilingual Layouts (12)

![Multilingual Layout Tester Report](assets/multilingual-tester.png)

| Layout ID | Language | Description | Bundled JSON |
|---|---|---|---|
| `english-stenotype` | English | Standard 23-key Plover Stenotype + English orthography | `dicts/english-stenotype.json` |
| `korean-stenotype` | Korean | Easy Korean Steno (Stenotype + Hangul Jamo composition) | `dicts/korean-stenotype.json` |
| `korean-cas` | Korean | Korean CAS chording layout + Hangul Jamo composition | `dicts/korean-cas.json` |
| `japanese-kana` | Japanese | 42triangles / Willem Kana Stenotype (no inter-word spaces) | `dicts/japanese-kana.json` |
| `chinese-yawei` | Chinese | Yawei symmetric 22-key Mandarin steno (no inter-word spaces) | `dicts/chinese-yawei.json` |
| `french-lasalle` | French | French LaSalle Stenotype | `dicts/french-lasalle.json` |
| `german-regenpfeifer` | German | German Regenpfeifer Stenotype (`-Z → -N`) | `dicts/german-regenpfeifer.json` |
| `spanish-stenotype` | Spanish | Spanish Stanley / EO Variant Stenotype | `dicts/spanish-stenotype.json` |
| `italian-melani` | Italian | Italian Melani / Stenotype | `dicts/italian-melani.json` |
| `dutch-stenotype` | Dutch | Dutch Jade / Willem Stenotype | `dicts/dutch-stenotype.json` |
| `russian-trillo` | Russian | Russian Trillo Cyrillic Stenotype | `dicts/russian-trillo.json` |
| `vietnamese-stenotype` | Vietnamese | Vietnamese Aerick Stenotype | `dicts/vietnamese-stenotype.json` |

### Registering a Custom Layout

```elisp
(plover-register-layout
 (make-plover-system
  :name "my-custom-steno"
  :language "Custom"
  :description "My custom stenography layout"
  :keys '("S-" "T-" "A-" "*" "-E" "-T")
  :implicit-hyphen-keys '("A-" "-E" "*")
  :qwerty-keymap '((?a . "S-") (?w . "T-") (?c . "A-") (?t . "*") (?n . "-E") (?p . "-T"))
  :space-placement 'before
  :default-entries '(("SAT" . "sat") ("S-T" . "set"))))
```

---

## Dictionary Manager & Coverage

![Dictionary Manager & Coverage](assets/dict-manager.png)

---

## Testing & Verification

```bash
# 1. Run ERT test suite (23 tests)
./scripts/run_tests.sh

# 2. Run ERT suite + per-file function coverage report (125/125 = 100.0%)
./scripts/run_coverage.sh

# 3. Run batch QWERTY-to-sentence verification for all 12 languages
emacs -Q --batch -L . -l plover -f plover-tester-batch-run

# 4. Strict byte-compilation check (0 warnings)
emacs -Q --batch -L . --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile plover*.el

# 5. Regenerate demo.gif and screenshots from live Emacs output
python3 scripts/generate_demo_assets.py
```

---

## Architecture

| File | Responsibility |
|---|---|
| `plover-stroke.el` | `plover-system` struct, O(1) key/QWERTY caches, RTFCRE normalization, number bar |
| `plover-orthography.el` | English suffix orthography rules |
| `plover-formatter.el` | Plover meta-syntax parser, spacing (`before`/`after`/`none`), case/mode/retro formatting |
| `plover-dict.el` | Cached JSON dictionary loader, priority stack, conflict detection/warnings, interactive manager & entry editor |
| `plover-tape.el` | Real-time Paper Tape (`*Plover Tape*`) with bounded line trimming |
| `plover-translator.el` | Greedy longest-outline translator, multi-stroke replacement, arbitrary numbers, `*` undo, `{*}`/`{*+}`/`{PLOVER:...}` |
| `plover-layouts.el` | Layout registry, Hangul Jamo syllable composer, 12 multilingual layouts |
| `plover-input.el` | `plover-steno` input method, simultaneous chording & Arpeggiate mode, Evil-mode support |
| `plover-term.el` | Terminal emulator support (`term`, `ansi-term`, `vterm`, `vtermrs`, `eat`) |
| `plover-tester.el` | Automated & interactive 12-language layout tester and dictionary integrity validator |
| `plover.el` | Top-level entry point and customization group |
| `dicts/*.json` | Bundled default Plover JSON dictionaries for all 12 languages |
