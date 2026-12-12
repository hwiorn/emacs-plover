;;; plover-layouts.el --- Multilingual steno layout registry for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Layout registry inspired by Emacs-Hangul-IM-Ext plus 12 multilingual
;; stenography layouts modeled on https://plover.wiki/index.php/Steno_layouts_and_supported_languages:
;;   1. english-stenotype    - English (Plover Standard Stenotype)
;;   2. korean-stenotype     - Korean (Easy Korean Steno / Stenotype)
;;   3. korean-cas           - Korean (CAS Steno chording + Hangul composition)
;;   4. japanese-kana        - Japanese (42triangles / Willem's Kana Stenotype)
;;   5. chinese-yawei        - Chinese (Yawei Mandarin symmetric chording)
;;   6. french-lasalle       - French (LaSalle Stenotype)
;;   7. german-regenpfeifer  - German (Regenpfeifer Stenotype, -Z -> -N)
;;   8. spanish-stenotype    - Spanish (Stanley's / EO Variant Stenotype)
;;   9. italian-melani       - Italian (Melani / Stenotype)
;;  10. dutch-stenotype      - Dutch (Jade's / Willem's Dutch Stenotype)
;;  11. russian-trillo       - Russian (Trillo Cyrillic Stenotype)
;;  12. vietnamese-stenotype - Vietnamese (Aerick's Vietnamese Stenotype)

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)
(require 'plover-orthography)

;;; Layout Registry

(defvar plover-layouts (make-hash-table :test 'equal)
  "Registry mapping layout name (string) to `plover-system' struct.")

(defvar plover-layout-order nil
  "Ordered list of registered layout names.")

(defvar plover-current-layout-name "english-stenotype"
  "Currently active Plover steno layout name.")

(defun plover-register-layout (system)
  "Register `plover-system' SYSTEM in `plover-layouts'."
  (let ((name (plover-system-name system)))
    (puthash name system plover-layouts)
    (unless (member name plover-layout-order)
      (setq plover-layout-order (append plover-layout-order (list name))))
    system))

(defun plover-get-layout (name)
  "Return `plover-system' registered under NAME, or signal an error."
  (or (gethash name plover-layouts)
      (error "Unknown Plover layout: %s" name)))

(defun plover-list-layouts ()
  "Return list of all registered layout names in registration order."
  (copy-sequence plover-layout-order))

(declare-function plover-refresh-active-session "plover-input")

(defun plover-set-layout (name)
  "Interactively select and activate Plover steno layout NAME."
  (interactive
   (let* ((candidates
           (mapcar (lambda (lname)
                     (let ((sys (plover-get-layout lname)))
                       (cons (format "%s — [%s] %s"
                                     lname
                                     (plover-system-language sys)
                                     (plover-system-description sys))
                             lname)))
                   (plover-list-layouts)))
          (choice (completing-read
                   (format "Plover layout (current: %s): " plover-current-layout-name)
                   candidates nil t)))
     (list (cdr (assoc choice candidates)))))
  (plover-get-layout name)
  (setq plover-current-layout-name name)
  (when (fboundp 'plover-refresh-active-session)
    (plover-refresh-active-session))
  (when (fboundp 'plover-log)
    (plover-log "Switched layout to %s" name))
  (message "Plover layout switched to: %s (%s)"
           name (plover-system-description (plover-get-layout name))))

;;; Standard 23-key Stenotype constants (shared base)

(defconst plover--stenotype-keys
  '("#"
    "S-" "T-" "K-" "P-" "W-" "H-" "R-"
    "A-" "O-"
    "*"
    "-E" "-U"
    "-F" "-R" "-P" "-B" "-L" "-G" "-T" "-S" "-D" "-Z")
  "Standard 23-key English Stenotype key order.")

(defconst plover--stenotype-implicit-hyphen-keys
  '("A-" "O-" "5-" "0-" "-E" "-U" "*")
  "Standard Stenotype keys that make the hyphen implicit.")

(defconst plover--stenotype-numbers
  '(("S-" . "1-") ("T-" . "2-") ("P-" . "3-") ("H-" . "4-")
    ("A-" . "5-") ("O-" . "0-")
    ("-F" . "-6") ("-P" . "-7") ("-L" . "-8") ("-T" . "-9"))
  "Standard Stenotype number bar mapping.")

(defconst plover--stenotype-qwerty-keymap
  '((?1 . "#") (?2 . "#") (?3 . "#") (?4 . "#") (?5 . "#")
    (?6 . "#") (?7 . "#") (?8 . "#") (?9 . "#") (?0 . "#")
    (?- . "#") (?= . "#")
    (?q . "S-") (?a . "S-")
    (?w . "T-") (?s . "K-")
    (?e . "P-") (?d . "W-")
    (?r . "H-") (?f . "R-")
    (?c . "A-") (?v . "O-")
    (?t . "*") (?g . "*") (?y . "*") (?h . "*")
    (?n . "-E") (?m . "-U")
    (?u . "-F") (?j . "-R")
    (?i . "-P") (?k . "-B")
    (?o . "-L") (?l . "-G")
    (?p . "-T") (?\; . "-S")
    (?\[ . "-D") (?' . "-Z")
    (?\s . arpeggiate)
    (?z . no-op) (?x . no-op) (?b . no-op)
    (?, . no-op) (?. . no-op) (?/ . no-op) (?\] . no-op) (?\\ . no-op))
  "Standard Plover QWERTY-to-Stenotype keymap.")

;;; Hangul Syllable Composition Helper (for Korean layouts)

(defconst plover-hangul--cho
  ["ㄱ" "ㄲ" "ㄴ" "ㄷ" "ㄸ" "ㄹ" "ㅁ" "ㅂ" "ㅃ" "ㅅ" "ㅆ" "ㅇ" "ㅈ" "ㅉ" "ㅊ" "ㅋ" "ㅌ" "ㅍ" "ㅎ"])

(defconst plover-hangul--jung
  ["ㅏ" "ㅐ" "ㅑ" "ㅒ" "ㅓ" "ㅔ" "ㅕ" "ㅖ" "ㅗ" "ㅘ" "ㅙ" "ㅚ" "ㅛ" "ㅜ" "ㅝ" "ㅞ" "ㅟ" "ㅠ" "ㅡ" "ㅢ" "ㅣ"])

(defconst plover-hangul--jong
  ["" "ㄱ" "ㄲ" "ㄳ" "ㄴ" "ㄵ" "ㄶ" "ㄷ" "ㄹ" "ㄺ" "ㄻ" "ㄼ" "ㄽ" "ㄾ" "ㄿ" "ㅀ" "ㅁ" "ㅂ" "ㅄ" "ㅅ" "ㅆ" "ㅇ" "ㅈ" "ㅊ" "ㅋ" "ㅌ" "ㅍ" "ㅎ"])

(defun plover-hangul-compose-syllable (cho jung &optional jong)
  "Compose Unicode Hangul syllable from CHO, JUNG, and optional JONG jamo strings."
  (let ((ci (cl-position cho plover-hangul--cho :test #'equal))
        (vi (cl-position jung plover-hangul--jung :test #'equal))
        (ji (if (or (null jong) (string-empty-p jong))
                0
              (cl-position jong plover-hangul--jong :test #'equal))))
    (when (and ci vi ji)
      (char-to-string (+ #xAC00 (* (+ (* ci 21) vi) 28) ji)))))

;;; 1. English Stenotype (Plover Standard)

(plover-register-layout
 (make-plover-system
  :name "english-stenotype"
  :language "English"
  :description "Standard Plover English Stenotype (23-key)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :suffix-keys '("-Z" "-D" "-S" "-G")
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :orthography-fn #'plover-orthography-add-suffix
  :default-entries
  '(;; Punctuation & control
    ("TP-PL" . "{.}")
    ("KW-BG" . "{,}")
    ("H-F" . "{?}")
    ("TP-BG" . "{!}")
    ("STPH-FPLT" . "{:}")
    ("STKPWHR-FPLT" . "{;}")
    ("R-R" . "{#Return}")
    ("TA*B" . "{#Tab}")
    ("KPA" . "{-|}")
    ("KPA*" . "{^}{-|}")
    ("KPAR" . "{*-|}")
    ("TK-LS" . "{^}")
    ("SP-S" . "{#space}")
    ("TK-FPS" . "{*!}")
    ("S-P" . "{*?}")
    ("STR-G" . "{*}")
    ("R-PT" . "{*+}")
    ("KAPS" . "{MODE:CAPS}")
    ("HROER" . "{MODE:LOWER}")
    ("TAOEUT" . "{MODE:TITLE}")
    ("KAPL" . "{MODE:CAMEL}")
    ("STPHAEUBG" . "{MODE:SNAKE}")
    ("R-S" . "{MODE:RESET}")
    ;; Suffixes
    ("-S" . "{^s}")
    ("-Z" . "{^s}")
    ("-D" . "{^ed}")
    ("-G" . "{^ing}")
    ("HREU" . "{^ly}")
    ;; Fingerspelling (glue)
    ("A*" . "{&a}") ("PW*" . "{&b}") ("KR*" . "{&c}") ("TK*" . "{&d}")
    ("*E" . "{&e}") ("TP*" . "{&f}") ("TKPW*" . "{&g}") ("H*" . "{&h}")
    ("*EU" . "{&i}") ("SKWR*" . "{&j}") ("K*" . "{&k}") ("HR*" . "{&l}")
    ("PH*" . "{&m}") ("TPH*" . "{&n}") ("O*" . "{&o}") ("P*" . "{&p}")
    ("KW*" . "{&q}") ("R*" . "{&r}") ("S*" . "{&s}") ("T*" . "{&t}")
    ("*U" . "{&u}") ("SR*" . "{&v}") ("W*" . "{&w}") ("KP*" . "{&x}")
    ("KWR*" . "{&y}") ("STKPW*" . "{&z}")
    ;; High-frequency English briefs & words
    ("THE" . "the") ("-T" . "the") ("TO" . "to") ("SKP" . "and")
    ("OF" . "of") ("A" . "a") ("EUPB" . "in") ("THA" . "that")
    ("SR" . "have") ("EU" . "I") ("T" . "it") ("TPOR" . "for")
    ("TPHOT" . "not") ("OPB" . "on") ("W" . "with") ("HE" . "he")
    ("AS" . "as") ("U" . "you") ("TKO" . "do") ("AT" . "at")
    ("TH" . "this") ("PWUT" . "but") ("HEUS" . "his") ("PWEU" . "by")
    ("TPR" . "from") ("THEU" . "they") ("WE" . "we")
    ("SAEU" . "say") ("HER" . "her") ("SHE" . "she") ("OR" . "or")
    ("APB" . "an") ("HR" . "will") ("PHEU" . "my") ("WUPB" . "one")
    ("AUL" . "all") ("WO" . "would") ("THR" . "there") ("THAEUR" . "their")
    ("WHA" . "what") ("SO" . "so") ("UP" . "up") ("OUT" . "out")
    ("TP" . "if") ("PW" . "about") ("WHO" . "who") ("TKPWET" . "get")
    ("WEU" . "which") ("TKPW" . "go") ("PHE" . "me") ("WHEPB" . "when")
    ("PHAEUBG" . "make") ("K" . "can") ("HRAOEUBG" . "like") ("TAOEUPL" . "time")
    ("TPHO" . "no") ("SKWRUFT" . "just") ("HEUPL" . "him") ("TPHOE" . "know")
    ("TAEUBG" . "take") ("PEPL" . "people") ("SPWAO" . "into") ("KWRAOER" . "year")
    ("KWROUR" . "your") ("TKPWAOD" . "good") ("SOPL" . "some") ("KO" . "could")
    ("THEPL" . "them") ("SAOE" . "see") ("OER" . "other") ("THAPB" . "than")
    ("THEPB" . "then") ("TPHOU" . "now") ("HRAOBG" . "look") ("OEPBL" . "only")
    ("KOPL" . "come") ("EUTS" . "its") ("OFR" . "over") ("THEUPBG" . "think")
    ("HR-S" . "also") ("PWABG" . "back") ("AF" . "after") ("AOUS" . "use")
    ("TWO" . "two") ("HOU" . "how") ("OUR" . "our") ("WURBG" . "work")
    ("TPEURS" . "first") ("WEL" . "well") ("WAEU" . "way") ("AOEPB" . "even")
    ("TPHU" . "new") ("WAPBT" . "want") ("PWAU" . "because") ("TPHEU" . "any")
    ("THEZ" . "these") ("TKPWEUF" . "give") ("TKAEU" . "day") ("PHOFT" . "most")
    ("US" . "us") ("S" . "is") ("R" . "are") ("WAS" . "was") ("WR" . "were")
    ("KAT" . "cat") ("SAT" . "sat") ("PHAT" . "mat")
    ("H-L" . "hello") ("HEL/HRO" . "hello") ("WORL" . "world")
    ("PHRO/SRER" . "Plover") ("E/PHABGS" . "Emacs")
    ("TKPWREUT" . "great") ("STKPWEPBG" . "steno") ("STEUPB/O" . "steno")
    ("EPB/SKWREUPB" . "engine") ("HRUF" . "love")
    ("WREU" . "write") ("WREUT" . "write") ("TPAFT" . "fast")
    ("KWEUBG" . "quick") ("PWROUPB" . "brown") ("TPOBGS" . "fox")
    ("SKWRUFRP" . "jump") ("HRAEUZ" . "lazy") ("TKOG" . "dog")
    ("KAER" . "carry") ("PWOBGS" . "box") ("HAP/PEU" . "happy")
    ("KOD" . "code") ("KOED" . "code") ("TKEUBG/SHUPB/AER" . "dictionary")
    ;; Numbers
    ("1" . "{&1}") ("2" . "{&2}") ("3" . "{&3}") ("4" . "{&4}") ("5" . "{&5}")
    ("0" . "{&0}") ("6" . "{&6}") ("7" . "{&7}") ("8" . "{&8}") ("9" . "{&9}")
    ("12" . "{&12}") ("23" . "{&23}") ("69" . "{&69}"))))

;;; 2. Korean Stenotype (Easy Korean Steno on Stenotype)

(defun plover-korean-stenotype--compose (sys stroke)
  "Compose a single Hangul syllable from Korean Stenotype STROKE if not in dict."
  (let* ((keys (plover-stroke-parse-rtfcre sys stroke))
         (left (cl-remove-if-not (lambda (k) (and (plover-stroke--left-key-p k)
                                                  (not (member k '("A-" "O-")))))
                                 keys))
         (mid (cl-remove-if-not (lambda (k) (member k '("A-" "O-" "-E" "-U"))) keys))
         (right (cl-remove-if-not (lambda (k) (and (plover-stroke--right-key-p k)
                                                   (not (member k '("-E" "-U")))))
                                  keys))
         (cho (pcase left
                ('("K-") "ㄱ") ('("T-" "K-") "ㄲ") ('("T-" "P-") "ㄴ")
                ('("T-") "ㄷ") ('("T-" "W-") "ㄸ") ('("R-") "ㄹ")
                ('("W-") "ㅁ") ('("P-") "ㅂ") ('("P-" "W-") "ㅃ")
                ('("S-") "ㅅ") ('("S-" "W-") "ㅆ") ('nil "ㅇ")
                ('("S-" "K-") "ㅈ") ('("S-" "K-" "W-") "ㅉ")
                ('("S-" "H-") "ㅊ") ('("K-" "H-") "ㅋ") ('("T-" "H-") "ㅌ")
                ('("P-" "H-") "ㅍ") ('("H-") "ㅎ")
                (_ nil)))
         (jung (pcase mid
                 ('("A-") "ㅏ") ('("A-" "-E") "ㅐ") ('("A-" "O-") "ㅑ")
                 ('("A-" "O-" "-E") "ㅒ") ('("-E") "ㅓ") ('("O-" "-E") "ㅔ")
                 ('("O-" "-E" "-U") "ㅕ") ('("A-" "-E" "-U") "ㅖ")
                 ('("O-") "ㅗ") ('("A-" "O-" "-U") "ㅘ") ('("A-" "O-" "-E" "-U") "ㅙ")
                 ('("O-" "-U") "ㅚ") ('("O-" "A-") "ㅛ") ('("-U") "ㅜ")
                 ('("-E" "-U") "ㅡ") ('("A-" "-U") "ㅣ")
                 (_ nil)))
         (jong (pcase right
                 ('nil "") ('("-G") "ㄱ") ('("-B" "-G") "ㄲ") ('("-P" "-B") "ㄴ")
                 ('("-D") "ㄷ") ('("-L") "ㄹ") ('("-P" "-L") "ㅁ") ('("-B") "ㅂ")
                 ('("-S") "ㅅ") ('("-S" "-Z") "ㅆ") ('("-P" "-G") "ㅇ")
                 ('("-F" "-P") "ㅈ") ('("-F" "-R") "ㅊ") ('("-B" "-L") "ㅋ")
                 ('("-T") "ㅌ") ('("-P") "ㅍ") ('("-F") "ㅎ")
                 (_ nil))))
    (when (and cho jung jong)
      (plover-hangul-compose-syllable cho jung jong))))

(plover-register-layout
 (make-plover-system
  :name "korean-stenotype"
  :language "Korean"
  :description "Easy Korean Steno (Stenotype-based Hangul)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :compose-fn #'plover-korean-stenotype--compose
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("R-R" . "{#Return}")
    ("APBG/SAEU" . "안녕하세요")
    ("KAPL/SA" . "감사합니다")
    ("SKWRE/TPHUPB" . "저는")
    ("TPHAEU" . "네")
    ("A/TPHEU" . "아니요")
    ("E/PHABGS" . "이맥스에서")
    ("PHRO/SRER" . "플로버를")
    ("SA/KWROPBG" . "사용합니다")
    ("HAPBG/TKPWUL" . "한글")
    ("SOG/TKPWEU" . "속기")
    ("EUFRP/HREUBG" . "입력이")
    ("SKWRAL" . "잘")
    ("TKOEUPB" . "됩니다")
    ("O/TPHUL" . "오늘")
    ("TPHAEU/EUL" . "내일")
    ("SKWREU/TKPWUL" . "지금")
    ("KOD" . "코드")
    ("SA/SKWREPB" . "사전")
    ("PHUPB/SKWRAPBG" . "문장")
    ("KWRU/SKWRER" . "사용자")
    ("TER/PHEU/TPHAL" . "터미널")
    ("PA/RUG" . "빠르게")
    ("TKPWUL" . "글을")
    ("S-P" . "씁니다")
    ("H-B" . "합니다")
    ("EUS" . "있습니다")
    ("OFS" . "없습니다")
    ("K-G" . "그리고")
    ("H-R" . "하지만")
    ("T-R" . "또는")
    ("W-B" . "위해")
    ("S-L" . "설정")
    ("T-S" . "테스트"))))

;;; 3. Korean CAS Steno (CAS-style Left Cho / Mid Jung / Right Jong chording)

(defconst plover--korean-cas-keys
  '("S-" "T-" "K-" "P-" "W-" "H-" "R-"
    "A-" "O-" "*" "-E" "-U"
    "-F" "-R" "-P" "-B" "-L" "-G" "-T" "-S")
  "Korean CAS-inspired steno key order.")

(plover-register-layout
 (make-plover-system
  :name "korean-cas"
  :language "Korean"
  :description "Korean CAS Steno (Chording Hangul)"
  :keys plover--korean-cas-keys
  :implicit-hyphen-keys '("A-" "O-" "-E" "-U" "*")
  :number-key nil
  :numbers nil
  :undo-stroke "*"
  :qwerty-keymap
  '((?a . "S-") (?w . "T-") (?s . "K-") (?e . "P-") (?d . "W-") (?r . "H-") (?f . "R-")
    (?c . "A-") (?v . "O-") (?t . "*") (?g . "*") (?n . "-E") (?m . "-U")
    (?u . "-F") (?j . "-R") (?i . "-P") (?k . "-B") (?o . "-L") (?l . "-G") (?p . "-T") (?\; . "-S")
    (?\s . arpeggiate))
  :space-placement 'before
  :compose-fn #'plover-korean-stenotype--compose
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("R-R" . "{#Return}")
    ("KAO" . "카스") ("SOG" . "속기") ("SKWRAB" . "자판으로")
    ("PAR" . "빠르게") ("TKPWUL" . "글을") ("SU" . "씁니다")
    ("APBG" . "안녕하세요") ("KAPL" . "감사합니다") ("SKWRE" . "저는")
    ("HAPBG" . "한글") ("SA/SKWRER" . "사전") ("PHUPB" . "문장")
    ("O/TPHUL" . "오늘") ("SKWREU" . "지금") ("KOG" . "코드")
    ("T-S" . "테스트") ("S-L" . "설정") ("H-B" . "합니다")
    ("EUS" . "있습니다") ("OFS" . "없습니다") ("K-G" . "그리고"))))

;;; 4. Japanese Kana (42triangles / Willem's Kana Stenotype)

(plover-register-layout
 (make-plover-system
  :name "japanese-kana"
  :language "Japanese"
  :description "Japanese Kana Stenotype (42triangles / Willem)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'none
  :default-entries
  '(("TP-PL" . "。") ("KW-BG" . "、") ("H-F" . "？") ("TP-BG" . "！")
    ("R-R" . "{#Return}")
    ("KOPB/TPHEU/KHEU/WA" . "こんにちは")
    ("A/REU/TKPWA/TO" . "ありがとう")
    ("WA/TA/SHEU" . "私は")
    ("E/PHABGS" . "Emacsで")
    ("SO/KUBG" . "速記を")
    ("STU/KA/U" . "使います")
    ("TPHU/HO/TPH-G" . "日本語")
    ("SKWREU/SHO" . "辞書")
    ("PWEUPB/SHO" . "文章")
    ("KWO" . "今日")
    ("KOD" . "コード")
    ("T-S" . "テスト")
    ("HAEU" . "はい")
    ("AOE" . "いいえ")
    ("TKES" . "です")
    ("PHAS" . "ます"))))

;;; 5. Chinese Yawei (Mandarin symmetric chording)

(defconst plover--yawei-keys
  '("X-" "B-" "D-" "Z-" "G-" "W-" "I-" "U-" "E-" "A-" "N-"
    "*"
    "-X" "-B" "-D" "-Z" "-G" "-W" "-I" "-U" "-E" "-A" "-N")
  "Yawei-inspired symmetric 22-key Chinese steno layout.")

(plover-register-layout
 (make-plover-system
  :name "chinese-yawei"
  :language "Chinese"
  :description "Chinese Yawei Steno (Mandarin symmetric chording)"
  :keys plover--yawei-keys
  :implicit-hyphen-keys '("I-" "U-" "E-" "A-" "*")
  :number-key nil
  :numbers nil
  :undo-stroke "*"
  :qwerty-keymap
  '((?q . "X-") (?w . "B-") (?e . "D-") (?r . "Z-") (?a . "G-") (?s . "W-")
    (?d . "I-") (?f . "U-") (?c . "E-") (?v . "A-") (?x . "N-")
    (?t . "*") (?g . "*")
    (?u . "-X") (?i . "-B") (?o . "-D") (?p . "-Z") (?j . "-G") (?k . "-W")
    (?l . "-I") (?\; . "-U") (?n . "-E") (?m . "-A") (?, . "-N")
    (?\s . arpeggiate))
  :space-placement 'none
  :default-entries
  '(("X-X" . "。") ("B-B" . "，") ("D-D" . "？") ("Z-Z" . "！")
    ("N-I/BA" . "你好") ("X-E/X-E" . "谢谢")
    ("W-E" . "我") ("N-I" . "你") ("D-A" . "他")
    ("ZAI" . "在") ("EI" . "Emacs") ("Z-I" . "中")
    ("D-U" . "使用") ("G-A" . "速录")
    ("Z-W" . "中文") ("B-I" . "词典") ("G-E" . "句子")
    ("D-I" . "代码") ("X-I" . "测试") ("W-A" . "今天")
    ("B-U" . "不") ("G-I" . "是") ("Z-U" . "的"))))

;;; 6. French LaSalle (Stenotype)

(plover-register-layout
 (make-plover-system
  :name "french-lasalle"
  :language "French"
  :description "French LaSalle Stenotype"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("PWOPB/SKWROUR" . "Bonjour") ("PHER/SEU" . "merci")
    ("SKWRE" . "je") ("TU" . "tu") ("EUL" . "il") ("EL" . "elle")
    ("TPHOUS" . "nous") ("SROUS" . "vous")
    ("PAERL" . "parle") ("E/KREU" . "écris") ("E" . "et") ("OU" . "ou")
    ("TPRAPB/SAEU" . "français") ("A/SREBG" . "avec") ("PHRO/SRER" . "Plover")
    ("E/PHABGS" . "Emacs") ("HRE" . "le") ("HRA" . "la") ("TKES" . "des")
    ("OEU" . "oui") ("TPHOPB" . "non") ("ST" . "est") ("S-T" . "c'est"))))

;;; 7. German Regenpfeifer (Modified Stenotype: -Z -> -N)

(defconst plover--german-regenpfeifer-keys
  '("#"
    "S-" "T-" "K-" "P-" "W-" "H-" "R-"
    "A-" "O-"
    "*"
    "-E" "-U"
    "-F" "-R" "-P" "-B" "-L" "-G" "-T" "-S" "-D" "-N")
  "German Regenpfeifer key order (-Z replaced by -N).")

(defconst plover--german-regenpfeifer-qwerty
  (append (cl-remove ?' plover--stenotype-qwerty-keymap :key #'car)
          '((?' . "-N")))
  "German Regenpfeifer QWERTY keymap.")

(plover-register-layout
 (make-plover-system
  :name "german-regenpfeifer"
  :language "German"
  :description "German Regenpfeifer Stenotype (-Z -> -N)"
  :keys plover--german-regenpfeifer-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--german-regenpfeifer-qwerty
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("HAL/HRO" . "Hallo") ("TKAPBG/KE" . "danke")
    ("EUFP" . "ich") ("TKU" . "du") ("ER" . "er") ("SAOE" . "sie") ("W-R" . "wir")
    ("SHRAEU/PWEN" . "schreibe") ("AUF" . "auf") ("TKOEUFP" . "Deutsch")
    ("PHEUT" . "mit") ("E/PHABGS" . "Emacs") ("PHRO/SRER" . "Plover")
    ("UPBD" . "und") ("OD/ER" . "oder") ("EUFT" . "ist") ("TPHAEUPB" . "nein")
    ("KWRA" . "ja") ("TKER" . "der") ("TKAOE" . "die") ("TKAS" . "das"))))

;;; 8. Spanish Stenotype (Stanley's / EO Variant)

(plover-register-layout
 (make-plover-system
  :name "spanish-stenotype"
  :language "Spanish"
  :description "Spanish Stenotype (Stanley / EO Variant)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("HO/HRA" . "Hola") ("TKPWRA/SAUS" . "gracias")
    ("KWRO" . "yo") ("TU" . "tú") ("EL" . "el") ("HRA" . "la")
    ("ES/KREU/PWO" . "escribo") ("EPB" . "en") ("ES/PA/TPHOL" . "español")
    ("KOPB" . "con") ("PHRO/SRER" . "Plover") ("E/PHABGS" . "Emacs")
    ("KWR" . "y") ("O" . "o") ("TKE" . "de") ("KE" . "que")
    ("SEU" . "sí") ("TPHO" . "no") ("ES" . "es") ("POR" . "por"))))

;;; 9. Italian Melani / Stenotype

(plover-register-layout
 (make-plover-system
  :name "italian-melani"
  :language "Italian"
  :description "Italian Melani / Stenotype"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("KHAO" . "Ciao") ("TKPWRA/STEU" . "grazie")
    ("OEU" . "io") ("TU" . "tu") ("EUL" . "il") ("HRA" . "la")
    ("SKREU/SRO" . "scrivo") ("EUPB" . "in") ("EU/TA/HRAO" . "italiano")
    ("KOPB" . "con") ("E/PHABGS" . "Emacs") ("PHRO/SRER" . "Plover")
    ("E" . "e") ("O" . "o") ("TKEU" . "di") ("KE" . "che")
    ("SEU" . "sì") ("TPHO" . "no") ("PER" . "per"))))

;;; 10. Dutch Stenotype (Jade's / Willem's Dutch)

(plover-register-layout
 (make-plover-system
  :name "dutch-stenotype"
  :language "Dutch"
  :description "Dutch Stenotype (Jade / Willem)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("HA/HRO" . "Hallo") ("TKAPBG" . "dank")
    ("EUBG" . "ik") ("SKWREU" . "jij") ("TKE" . "de") ("HET" . "het")
    ("TEUP" . "typ") ("TPHAEU/TKER/HRAPBD" . "Nederlands")
    ("PHET" . "met") ("PHRO/SRER" . "Plover") ("E/PHABGS" . "Emacs")
    ("EPB" . "en") ("OF" . "of") ("SRAPB" . "van") ("EUPB" . "in")
    ("KWRA" . "ja") ("TPHAEU" . "nee") ("EUS" . "is"))))

;;; 11. Russian Trillo (Cyrillic Stenotype)

(plover-register-layout
 (make-plover-system
  :name "russian-trillo"
  :language "Russian"
  :description "Russian Trillo Stenotype (Cyrillic)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("PREU/SRET" . "Привет") ("SPA/SEU/PWO" . "спасибо")
    ("KWRA" . "я") ("TEU" . "ты") ("OPB" . "он") ("PHEU" . "мы")
    ("PEU/SHU" . "пишу") ("PO" . "по-русски") ("SR" . "в")
    ("E/PHABGS" . "Emacs") ("PHRO/SRER" . "Plover")
    ("EU" . "и") ("EUL" . "или") ("TKA" . "да") ("TPHET" . "нет")
    ("TPH" . "на") ("S" . "с") ("KO/TO" . "кто") ("SHO/TO" . "что"))))

;;; 12. Vietnamese Stenotype (Aerick's Vietnamese Steno)

(plover-register-layout
 (make-plover-system
  :name "vietnamese-stenotype"
  :language "Vietnamese"
  :description "Vietnamese Stenotype (Aerick)"
  :keys plover--stenotype-keys
  :implicit-hyphen-keys plover--stenotype-implicit-hyphen-keys
  :number-key "#"
  :numbers plover--stenotype-numbers
  :undo-stroke "*"
  :qwerty-keymap plover--stenotype-qwerty-keymap
  :space-placement 'before
  :default-entries
  '(("TP-PL" . "{.}") ("KW-BG" . "{,}") ("H-F" . "{?}") ("TP-BG" . "{!}")
    ("SEUPB/KHAO" . "Xin chào") ("KAPL/OPB" . "cảm ơn")
    ("TOEU" . "tôi") ("PWAPB" . "bạn") ("TKPWO" . "gõ")
    ("TEUPBG/SRET" . "tiếng Việt") ("PWAPBG" . "bằng")
    ("PHRO/SRER" . "Plover") ("E/PHABGS" . "Emacs")
    ("SRA" . "và") ("HRA" . "là") ("KOPB" . "có") ("KHOPBG" . "không")
    ("TROPBG" . "trong") ("KWA" . "của") ("PHOT" . "một"))))

(provide 'plover-layouts)
;;; plover-layouts.el ends here
