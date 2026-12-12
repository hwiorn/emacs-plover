<p align="center">
  <img src="assets/logo.svg" alt="emacs-plover logo" width="140" />
</p>

# emacs-plover

[![Emacs](https://img.shields.io/badge/Emacs-28.1%2B-7F5AB6?logo=gnuemacs&logoColor=white)](https://www.gnu.org/software/emacs/)
[![Pure Elisp](https://img.shields.io/badge/Engine-Pure%20Emacs%20Lisp-blue)](https://github.com/hwiorn/emacs-plover)
[![Layouts](https://img.shields.io/badge/Steno%20Layouts-12%20Multilingual-brightgreen)](https://plover.wiki/index.php/Steno_layouts_and_supported_languages)
[![ERT Tests](https://img.shields.io/badge/ERT%20Tests-23%2F23%20Passing-success)](test/plover-test.el)
[![Coverage](https://img.shields.io/badge/Coverage-100%25%20(125%2F125)-brightgreen)](scripts/run_coverage.sh)

**언어:** [English](README.md) | **한국어** | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Nederlands](README.nl.md) | [Русский](README.ru.md) | [Tiếng Việt](README.vi.md)

외부 Plover 데몬이나 Python 프로세스 없이 **순수 Emacs Lisp**으로 동작하는 GNU Emacs용 [Plover](https://github.com/opensteno/plover) 속기(Stenography) 입력기입니다.

![emacs-plover live demo](assets/demo.gif)

## 주요 기능

- **순수 Emacs Lisp Plover 코어 엔진**: 정규 RTFCRE 스트로크 변환, 숫자바(`#`) 및 임의 다자리 숫자 자동 글루 번역, `*` Undo, 그리디 최장 매칭 다중 스트로크 치환, Plover 메타 문법(`{.}`, `{-|}`, `{^}`, `{&}`, `{MODE:...}`, `{*}`, `{*+}`, `{PLOVER:...}`, 커서 이동 키), 영어 접미사 정서법 규칙, 실시간 Paper Tape(`*Plover Tape*`).
- **Emacs 입력기 & 터미널 지원**: `plover-steno` 입력기, 동시 입력 창(`plover-chording-delay`), 비-NKRO 키보드용 Arpeggiate 모드(`Space` 확정), `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` 터미널 에뮬레이터(`C-\` / `S-SPC`), Evil-mode 호환.
- **12개 다국어 속기 레이아웃**: 영어, 한국어(`korean-stenotype`, `korean-cas` + 한글 자모 실시간 음절 조합), 일본어, 중국어, 프랑스어, 독일어, 스페인어, 이탈리아어, 네덜란드어, 러시아어, 베트남어.
- **기본 다국어 Plover JSON 사전(`dicts/*.json`) & 충돌 감지/편집기**: O(1) 사전 캐싱, 추가/편집 시 스트로크 충돌 경고(`plover-dict-check-conflicts`, `plover-dict-show-conflicts`), 인라인/재매핑 편집(`plover-dict-edit`), 대화형 관리자(`plover-dict-manage`, `plover-dict-entries-mode`).
- **테스터기 & 100% ERT 커버리지**: 12개 언어 전체 QWERTY → 문장 자동/대화형 검증(`plover-tester-run-all`, `plover-tester-interactive`), 22/22 ERT 테스트 및 114/114(100%) 함수 커버리지.

## 빠른 시작

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)
```

- `M-x plover-activate` — 속기 입력기 활성화 (`plover-steno`)
- `M-x plover-set-layout` — 레이아웃 전환 (`korean-stenotype`, `korean-cas` 등)
- `M-x plover-term-mode` — 터미널 버퍼 속기 입력 (`C-\` 또는 `S-SPC`)
- `M-x plover-show-display` / `M-x plover-toggle-display` — Plover 실시간 상태·Paper Tape·이벤트 로그 버퍼(`*Plover Tape*`) 표시/토글
- `M-x plover-toggle-preedit-overlay` — 커서 위치 인라인 `[STROKE]` 표시 토글 (평상시 기본 숨김)
- `M-x plover-dict-download-official` — 공식 Plover 대용량 사전(`main.json` ~14.7만 항목, `commands.json`) 비동기 백그라운드 다운로드 및 자동 로드
- `M-x plover-dict-download-url` — 임의의 Plover `.json` 사전 URL 비동기 백그라운드 다운로드 및 활성화
- `M-x plover-dict-manage` — 사전 스택 관리 (`RET` 항목 편집기, `D` 공식 사전 다운로드, `e` 편집, `c` 충돌 리포트, `/` 검색)
- `M-x plover-tester-run-all` / `M-x plover-tester-interactive` — 다국어 문장 입력 검증

![Multilingual Layout Tester Report](assets/multilingual-tester.png)

## 테스트 실행

```bash
./scripts/run_tests.sh
./scripts/run_coverage.sh
emacs -Q --batch -L . -l plover -f plover-tester-batch-run
```
