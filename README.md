# emacs-plover

외부 Plover 데몬이나 Python 프로세스 없이 **순수 Emacs Lisp**으로 동작하는 Emacs용 Plover 속기(Stenography) 입력기입니다.

![emacs-plover live demo](assets/demo.gif)

---

## 주요 특징

- **외부 의존성 없는 순수 Emacs Lisp Plover 엔진** ([`opensteno/plover`](https://github.com/opensteno/plover) 참고)
  - 정규 스트로크 정렬(RTFCRE), 암묵적 하이픈, 숫자바(`#`) 및 **임의 다자리 숫자 스트로크(`123`, `2026` 등) 자동 글루 번역**, `*` Undo 롤백
  - 그리디 최장 매칭(greedy longest-outline) 다중 스트로크 치환 및 Undo 상태 복원
  - Plover 메타 문법 완전 지원: 문장부호(`{.}`, `{,}`, `{!}`, `{?}`, `{:}`, `{;}`), 대소문자(`{-|}`, `{>}`, `{<}`, `{~|...}`), 부착(`{^...}`, `{...^}`), 글루 핑거스펠링(`{&a}`..`{&z}`), 모드(`{MODE:CAPS/LOWER/TITLE/CAMEL/SNAKE/RESET}`), 소급 명령(`{*-|}`, `{*>}`, `{*<}`, `{*!}`, `{*?}`, `{*}`, `{*+}`), 커서 키(`{#Left}`, `{#Right}`, `{#Up}`, `{#Down}`, `{#Delete}`), 시스템 명령(`{PLOVER:SUSPEND/RESUME/TOGGLE}`), 띄어쓰기 정책(`before` / `after` / `none`)
  - 실시간 **Paper Tape** (`M-x plover-tape-mode` → `*Plover Tape*` 키 컬럼 정렬 스트로크 로그)
  - 영어 접미사 정서법 규칙(`make + ing → making`, `carry + ed → carried`, `box + s → boxes`, `happy + ly → happily` 등) 및 접미사 키 폴백(`-S`, `-D`, `-G`, `-Z`)
- **Emacs 네이티브 입력기 & 동시 입력** ([`hwiorn/Emacs-Hangul-IM-Ext`](https://github.com/hwiorn/Emacs-Hangul-IM-Ext) 참고)
  - `register-input-method` (`"plover-steno"`) + 실시간 코드 프리뷰 오버레이(`[THE]`)
  - **안마태 모아치기 방식 동시 입력** (`plover-chording-delay`, 기본 `0.08`초) + Backspace 코드 수정
  - **비-NKRO 키보드용 Arpeggiate 모드** (`M-x plover-toggle-arpeggiate-mode`, `Space`로 코드 확정, `ESC`로 취소)
  - **터미널 에뮬레이터 지원** (`plover-term-mode`): `term`, `ansi-term`, `vterm`, `vtermrs`, `eat` 백엔드 자동 감지, 그리드/스트림 터미널별 오버레이(`display` / `after-string`), 터미널 백엔드 Undo 복원, `C-\` 토글
  - **Evil-mode 호환**: `insert`/`replace`/`emacs` 상태에서만 속기 입력, `normal`/`visual` 상태에서는 자동 우회
- **12개 다국어 속기 레이아웃 + 한글 자모 조합기** ([Plover Wiki](https://plover.wiki/index.php/Steno_layouts_and_supported_languages) 참고)
  - 영어, 한국어(Stenotype / CAS), 일본어(Kana), 중국어(Yawei), 프랑스어(LaSalle), 독일어(Regenpfeifer), 스페인어, 이탈리아어(Melani), 네덜란드어, 러시아어(Trillo), 베트남어
  - 한국어 레이아웃은 사전 어휘 외 임의의 초성+중성+종성 조합도 유니코드 한글 음절로 실시간 조합
  - `plover-register-layout` / `plover-set-layout`으로 사용자 정의 레이아웃 등록 및 전환
- **Plover JSON 기본 다국어 사전(`dicts/*.json`) 및 사용자 사전 관리**
  - 12개 언어의 기본 Plover JSON 사전 파일(`dicts/<layout>.json`) 기본 포함 및 1회 파싱 O(1) 캐싱
  - Plover 표준 JSON(`{"STROKE/STROKE": "translation"}`) 파일 호환
  - **충돌 감지 및 경고**: 사용자 사전 추가/편집 시 기존 스트로크 덮어쓰기 충돌 경고 및 동일 번역 중복 안내(`plover-dict-check-conflicts`, `plover-dict-show-conflicts`)
  - **인라인/재매핑 편집 UI**: `M-x plover-dict-edit`, `M-x plover-dict-manage`, 그리고 `RET`로 여는 `plover-dict-entries-mode`(항목별 `overrides`/`overridden` 상태 표시, `e` 편집, `a` 추가, `d` 삭제, `c` 충돌 리포트)
- **성능 및 장시간 사용 최적화**
  - `plover-system` 키 인덱스·QWERTY O(1) 해시 캐시, 최장 매칭 탐색 최적화(1,000 스트로크 연속 입력 ~0.04초)
  - 히스토리 상한(`max-history`) O(1) 관리 및 `*Plover Tape*` 라인 상한(`plover-tape-max-lines`, 기본 500줄) 자동 트림
- **다국어 레이아웃 테스터기 & 100% ERT 함수 커버리지**
  - 실제 QWERTY 키 시퀀스 → 스트로크 정규화 → 번역/포매팅 → 버퍼 문장 출력까지 12개 언어 엔드투엔드 자동 검증 + 대화형 연습기(`M-x plover-tester-interactive`)
  - 전체 471개 내장 사전 항목의 중복 키·중괄호 균형·QWERTY 왕복 무결성 자동 검증

---

## 설치

```elisp
(add-to-list 'load-path "/path/to/emacs-plover")
(require 'plover)

;; 선택: 동시 입력 창 시간 조절 (기본 0.08초)
(setq plover-chording-delay 0.08)

;; 선택: 사용자 사전 저장 경로 (기본 ~/.emacs.d/plover-dicts)
(setq plover-user-dictionary-directory
      (expand-file-name "plover-dicts" user-emacs-directory))
```

---

## 기본 사용법

| 명령 / 단축키 | 설명 |
|---|---|
| `M-x plover-activate` 또는 `C-\` → `plover-steno` | 현재 버퍼에서 Plover 속기 입력기 활성화 |
| `M-x plover-set-layout` | 12개 다국어 레이아웃 중 하나를 선택해 전환 |
| `M-x plover-toggle-arpeggiate-mode` | 비-NKRO 키보드용 Arpeggiate 모드(`Space` 확정) 토글 |
| `M-x plover-term-mode` (터미널 버퍼에서 `C-\` 또는 `S-SPC`) | `term`/`vterm`/`vtermrs`/`eat` 터미널 속기 입력 토글 |
| `M-x plover-tape-mode` | 실시간 속기 Paper Tape(`*Plover Tape*`) 토글 |
| `M-x plover-dict-add` | 사용자 사전에 스트로크 → 번역 추가 (충돌 경고·덮어쓰기 확인 + JSON 자동 저장) |
| `M-x plover-dict-edit` | 기존 항목의 번역 수정 또는 스트로크 이름 변경(재매핑 + 충돌 검사) |
| `M-x plover-dict-remove-entry` | 사용자 사전에서 스트로크 삭제 |
| `M-x plover-dict-lookup` | 스트로크로 번역 조회 |
| `M-x plover-dict-reverse-lookup` | 단어로 입력 가능한 스트로크 역방향 검색 |
| `M-x plover-dict-search` | 전체 사전 스택에서 스트로크·번역 통합 부분 문자열 검색 |
| `M-x plover-dict-show-conflicts` | 활성 레이아웃의 모든 사전 간 스트로크 충돌 리포트 표시 |
| `M-x plover-dict-add-file` | 외부 Plover `.json` 사전 파일 로드 (우선순위 지정) |
| `M-x plover-dict-manage` | 대화형 사전 관리 버퍼 열기 (`RET` 항목 편집기, `e` 편집, `c` 충돌, `/` 검색, `+`/`-` 우선순위, `a`/`d`/`l`/`t`/`s`/`g`) |
| `M-x plover-tester-run-all` | 12개 다국어 레이아웃 문장 입력 자동 검증 리포트 출력 |
| `M-x plover-tester-interactive` | 원하는 레이아웃으로 목표 문장 직접 입력 연습 및 검증 (`C-c C-c`) |

### 표준 23키 QWERTY 속기 키맵 (Stenotype)

```text
Number bar (#):  1  2  3  4  5  6  7  8  9  0  -  =
Upper row:       q(S-) w(T-) e(P-) r(H-) t(*) y(*) u(-F) i(-P) o(-L) p(-T) [(-D)
Home row:        a(S-) s(K-) d(W-) f(R-) g(*) h(*) j(-R) k(-B) l(-G) ;(-S) '(-Z)
Vowels (thumbs):             c(A-) v(O-)      n(-E) m(-U)
Arpeggiate key:                     [ Space ]
```

---

## 지원 다국어 레이아웃 (12종)

![Multilingual Layout Tester Report](assets/multilingual-tester.png)

| 레이아웃 ID | 언어 | 설명 | 내장 어휘 |
|---|---|---|---:|
| `english-stenotype` | English | Plover 표준 23키 Stenotype + 영어 정서법 + 핑거스펠링/매크로 | 194 |
| `korean-stenotype` | Korean | Easy Korean Steno (Stenotype 기반 한글 + 자모 조합기) | 35 |
| `korean-cas` | Korean | 한국어 CAS 스타일 동시 입력 속기 + 자모 조합기 | 26 |
| `japanese-kana` | Japanese | 42triangles / Willem Kana Stenotype (무공백 출력) | 21 |
| `chinese-yawei` | Chinese | Yawei(亚伟) 대칭형 22키 중국어 속기 (무공백 출력) | 23 |
| `french-lasalle` | French | 프랑스어 LaSalle Stenotype | 26 |
| `german-regenpfeifer` | German | 독일어 Regenpfeifer (`-Z → -N`) | 25 |
| `spanish-stenotype` | Spanish | 스페인어 Stanley / EO Variant Stenotype | 25 |
| `italian-melani` | Italian | 이탈리아어 Melani / Stenotype | 24 |
| `dutch-stenotype` | Dutch | 네덜란드어 Jade / Willem Stenotype | 23 |
| `russian-trillo` | Russian | 러시아어 Trillo 키릴 속기 | 24 |
| `vietnamese-stenotype` | Vietnamese | 베트남어 Aerick Stenotype | 21 |

### 사용자 정의 레이아웃 등록 예시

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

## 사용자 사전 관리 및 커버리지 현황

![Dictionary Manager & Coverage](assets/dict-manager.png)

---

## 테스트 및 커버리지 실행

```bash
# 1. ERT 단위/통합 테스트 스위트 (22개 테스트)
./scripts/run_tests.sh

# 2. ERT 테스트 + 전 파일 함수 커버리지 리포트 (114/114 = 100.0%)
./scripts/run_coverage.sh

# 3. 12개 다국어 레이아웃 전체 QWERTY → 문장 입력 배치 검증
emacs -Q --batch -L . -l plover -f plover-tester-batch-run

# 4. 경고 엄격 모드 바이트 컴파일 검사 (경고 0건)
emacs -Q --batch -L . --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile plover*.el

# 5. 데모 GIF 및 스크린샷 재생성
python3 scripts/generate_demo_assets.py
```

---

## 아키텍처

| 파일 | 역할 |
|---|---|
| `plover-stroke.el` | Steno 시스템 구조체, 정규 스트로크 변환, 숫자바, QWERTY ↔ RTFCRE 양방향 매핑 |
| `plover-orthography.el` | 영어 접미사 정서법 결합 규칙 |
| `plover-formatter.el` | Plover 메타 문법 파서, 띄어쓰기(`before`/`after`/`none`), 대소문자·모드·소급 포매팅 |
| `dicts/*.json` | 12개 언어별 기본 내장 Plover JSON 사전 파일 (총 471개 항목) |
| `plover-dict.el` | Plover JSON 사전 캐싱/입출력, 충돌 감지·경고, `plover-dict-edit`, `plover-dict-manage` & `plover-dict-entries-mode` |
| `plover-tape.el` | 실시간 속기 Paper Tape (`*Plover Tape*`, `plover-tape-mode`) |
| `plover-translator.el` | 그리디 최장 매칭 번역기, 다중 스트로크 치환, 임의 숫자 번역, `*` Undo, `{*}`/`{*+}`/`{PLOVER:...}`, 접미사 폴백 |
| `plover-layouts.el` | 레이아웃 레지스트리, 한글 자모 조합기, 12개 다국어 레이아웃 및 기본 사전 |
| `plover-input.el` | `plover-steno` 입력기 등록, 동시 입력 지연 루프, Arpeggiate 모드, Evil-mode 호환 |
| `plover-term.el` | `term`/`ansi-term`/`vterm`/`vtermrs`/`eat` 터미널 에뮬레이터 지원 |
| `plover-tester.el` | 12개 다국어 문장 자동/대화형 테스터기 및 전체 사전 무결성 검사기 |
| `plover.el` | 최상위 진입점 및 사용자 설정 그룹 |
