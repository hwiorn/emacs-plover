<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-22%2F22%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(114%2F114)-brightgreen)](scripts/run_coverage.sh)

**言語:** [English](README.md) | [한국어](README.ko.md) | **日本語** | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

外部の Plover デーモンや Python プロセスを必要とせず、**純粋な Emacs Lisp** で動作する GNU Emacs 向け [Plover](https://github.com/opensteno/plover) 速記入力エンジンです。

![emacs-plover live demo](assets/demo.gif)

## 主な特徴

- **純粋 Emacs Lisp による Plover コア**: RTFCRE ストローク正規化、数字バー(`#`)と任意桁数値の自動グルー変換、`*` Undo、最長一致による複数ストローク置換、Plover メタ構文(`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`)、リアルタイム Paper Tape(`*Plover Tape*`)。
- **Emacs 入力メソッド & ターミナル統合**: `plover-steno` 入力メソッド、同時打鍵ウィンドウ(`plover-chording-delay`)、非 NKRO キーボード向け Arpeggiate モード(`Space` で確定)、`term`/`ansi-term`/`vterm`/`vtermrs`/`eat` ターミナル対応(`C-\` / `S-SPC`)、Evil-mode 互換。
- **12 種類の多言語速記レイアウト**: 日本語 (`japanese-kana`、スペースなし出力)、英語、韓国語、中国語、フランス語、ドイツ語、スペイン語、イタリア語、オランダ語、ロシア語、ベトナム語。
- **標準 Plover JSON 辞書 (`dicts/*.json`) と衝突警告・編集 UI**: O(1) 辞書キャッシュ、登録・編集時のストローク衝突警告(`plover-dict-check-conflicts`, `plover-dict-show-conflicts`)、インライン編集(`plover-dict-edit`, `plover-dict-manage`)。
- **自動・対話型テスター & 100% ERT カバレッジ**: 全 12 レイアウトの QWERTY 入力から文章出力までをエンドツーエンド検証 (`plover-tester-run-all`, `plover-tester-interactive`)。

## クイックスタート

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — `plover-steno` 入力メソッドを有効化
- `M-x plover-set-layout` — レイアウト切替 (`japanese-kana` など)
- `M-x plover-term-mode` — ターミナルバッファで速記入力 (`C-\` / `S-SPC`)
- `M-x plover-dict-manage` — 辞書管理 (`RET` 項目編集、`e` 編集、`c` 衝突確認、`/` 検索)
- `M-x plover-tester-run-all` — 全 12 言語の文章入力テストを実行

## テスト実行

```bash
./scripts/run_tests.sh
./scripts/run_coverage.sh
emacs -Q --batch -L . -l plover -f plover-tester-batch-run
```
