<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-22%2F22%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(114%2F114)-brightgreen)](scripts/run_coverage.sh)

**Ngôn ngữ:** [English](README.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | **Tiếng Việt**

Trình gõ tốc ký [Plover](https://github.com/opensteno/plover) viết hoàn toàn bằng **Emacs Lisp thuần** cho GNU Emacs — không cần chương trình Plover ngoài hay tiến trình Python.

![emacs-plover live demo](assets/demo.gif)

## Tính năng chính

- **Lõi Plover bằng Emacs Lisp thuần**: chuẩn hóa tổ hợp RTFCRE, thanh số (`#`) tự động ghép số nhiều chữ số, hoàn tác (`*`), dịch tham lam đa tổ hợp, cú pháp meta Plover (`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`), băng giấy thời gian thực (`*Plover Tape*`).
- **Bộ gõ Emacs & hỗ trợ terminal**: `plover-steno`, cửa sổ gõ đồng thời (`plover-chording-delay`), chế độ Arpeggiate (`Space`) cho bàn phím không NKRO, hỗ trợ `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` (`C-\` / `S-SPC`) và Evil-mode.
- **12 bố cục tốc ký đa ngôn ngữ**: bao gồm tiếng Việt (`vietnamese-stenotype`), tiếng Anh, Hàn, Nhật, Trung, Pháp, Đức, Tây Ban Nha, Ý, Hà Lan và Nga.
- **Từ điển JSON tích hợp (`dicts/*.json`) & cảnh báo xung đột**: bộ đệm O(1), phát hiện và cảnh báo trùng tổ hợp khi thêm/sửa (`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), trình quản lý và chỉnh sửa trực tiếp (`plover-dict-manage`, `plover-dict-edit`).
- **Trình kiểm thử đa ngôn ngữ & độ phủ ERT 100%**: kiểm thử đầu-cuối cho cả 12 ngôn ngữ (`plover-tester-run-all`, `plover-tester-interactive`).

## Bắt đầu nhanh

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — Bật bộ gõ `plover-steno`
- `M-x plover-set-layout` — Chọn bố cục (ví dụ `vietnamese-stenotype`)
- `M-x plover-dict-manage` — Quản lý từ điển (`RET` sửa mục từ, `c` xem xung đột, `/` tìm kiếm)
- `./scripts/run_coverage.sh` — Chạy toàn bộ 22 bài kiểm thử ERT (độ phủ 100%)
