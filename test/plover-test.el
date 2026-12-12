;;; plover-test.el --- Comprehensive ERT test suite for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Full unit, integration, and end-to-end ERT test suite covering all
;; emacs-plover modules:
;; - plover-stroke.el
;; - plover-orthography.el
;; - plover-formatter.el
;; - plover-dict.el
;; - plover-translator.el
;; - plover-layouts.el
;; - plover-input.el
;; - plover-term.el
;; - plover-tester.el
;; - plover.el

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'plover)

;;; 1. Stroke tests

(ert-deftest plover-test-stroke-canonical-order ()
  "QWERTY keys pressed in arbitrary order normalize to canonical RTFCRE."
  (let ((sys (plover-get-layout "english-stenotype")))
    (should (equal (plover-stroke-from-qwerty sys '(?n ?r ?w)) "THE"))
    (should (equal (plover-stroke-from-qwerty sys '(?p ?c ?s)) "KAT"))
    (should (equal (plover-stroke-from-qwerty sys '(?a ?\;)) "S-S"))
    (should (equal (plover-stroke-from-qwerty sys '(?p)) "-T"))
    (should (equal (plover-stroke-from-qwerty sys '(?t)) "*"))
    (should (equal (plover-stroke-from-qwerty sys '(?1 ?a ?w)) "12"))
    (should (equal (plover-stroke-from-qwerty sys '(?1 ?u ?p)) "69"))
    ;; Bare number bar without digit keys stays "#"
    (should (equal (plover-stroke-from-qwerty sys '(?1)) "#"))
    ;; No-op & arpeggiate keys are ignored
    (should (equal (plover-stroke-from-qwerty sys '(?z ?\s ?x)) ""))
    (should (plover-stroke-undo-p sys "*"))
    (should-not (plover-stroke-undo-p sys "THE"))))

(ert-deftest plover-test-stroke-from-steno-keys ()
  "Direct steno key lists normalize cleanly and roundtrip via QWERTY."
  (let ((sys (plover-get-layout "english-stenotype")))
    (should (equal (plover-stroke-normalize sys '("H-" "O-" "E" "L")) "HOEL"))
    (should (equal (plover-stroke-normalize sys '("-F" "-P" "-L" "-T")) "-FPLT"))
    (should (equal (plover-stroke-normalize sys '("P-" "W-" "R-")) "PWR"))
    (should (equal (plover-stroke-normalize sys nil) ""))
    ;; Roundtrip via plover-stroke-to-qwerty
    (dolist (s '("THE" "KAT" "S-S" "-FPLT" "12" "69" "*"))
      (should (equal (plover-stroke-from-qwerty sys (plover-stroke-to-qwerty sys s)) s)))))

;;; 2. Orthography tests

(ert-deftest plover-test-orthography-rules ()
  "English orthography rules join stems and suffixes properly."
  (should (equal (plover-orthography-add-suffix "make" "ing") "making"))
  (should (equal (plover-orthography-add-suffix "die" "ing") "dying"))
  (should (equal (plover-orthography-add-suffix "carry" "ed") "carried"))
  (should (equal (plover-orthography-add-suffix "free" "ed") "freed"))
  (should (equal (plover-orthography-add-suffix "carry" "s") "carries"))
  (should (equal (plover-orthography-add-suffix "box" "s") "boxes"))
  (should (equal (plover-orthography-add-suffix "cat" "s") "cats"))
  (should (equal (plover-orthography-add-suffix "happy" "ly") "happily"))
  (should (equal (plover-orthography-add-suffix "artistic" "ly") "artistically"))
  (should (equal (plover-orthography-add-suffix "happy" "er") "happier"))
  (should (equal (plover-orthography-add-suffix "happy" "ness") "happiness")))

;;; 3. Formatter tests

(ert-deftest plover-test-formatter-basic-and-meta ()
  "Formatter handles spacing, punctuation, capitalization, attach, glue, modes."
  (let ((state (plover-formatter-create)))
    (should (equal (plist-get (plover-formatter-format state "hello") :insert) "hello"))
    (should (equal (plist-get (plover-formatter-format state "world") :insert) " world"))
    (should (equal (plist-get (plover-formatter-format state "{.}") :insert) "."))
    (should (equal (plist-get (plover-formatter-format state "next") :insert) " Next"))
    (should (equal (plist-get (plover-formatter-format state "{^s}") :insert) "s"))
    ;; Glue fingerspelling
    (should (equal (plist-get (plover-formatter-format state "{&a}") :insert) " a"))
    (should (equal (plist-get (plover-formatter-format state "{&b}") :insert) "b"))
    ;; Carry capitalize {~|...}
    (plover-formatter-format state "{-|}")
    (should (equal (plist-get (plover-formatter-format state "{~|\"^}") :insert) " \""))
    (should (equal (plist-get (plover-formatter-format state "quoted") :insert) "Quoted"))
    ;; Modes: CAPS, LOWER, TITLE, CAMEL, SNAKE, RESET
    (plover-formatter-format state "{MODE:CAPS}")
    (should (equal (plist-get (plover-formatter-format state "loud") :insert) " LOUD"))
    (plover-formatter-format state "{MODE:LOWER}")
    (should (equal (plist-get (plover-formatter-format state "QUIET") :insert) " quiet"))
    (plover-formatter-format state "{MODE:TITLE}")
    (should (equal (plist-get (plover-formatter-format state "book") :insert) " Book"))
    (plover-formatter-format state "{MODE:SNAKE}")
    (should (equal (plist-get (plover-formatter-format state "var") :insert) "_var"))
    (plover-formatter-format state "{MODE:RESET}")
    ;; Special keys
    (should (equal (plist-get (plover-formatter-format state "{#Return}") :insert) "\n"))
    (should (equal (plist-get (plover-formatter-format state "{#Tab}") :insert) "\t"))
    (should (equal (plist-get (plover-formatter-format state "{#space}") :insert) " "))
    (should (= (plist-get (plover-formatter-format state "{#BackSpace}") :backspaces) 1))))

(ert-deftest plover-test-formatter-camel-and-space-after ()
  "Formatter supports CAMEL mode and space-placement 'after."
  ;; CAMEL mode: first word lowercase, subsequent words capitalized without spaces
  (let ((st (plover-formatter-create)))
    (plover-formatter-format st "{MODE:CAMEL}")
    (should (equal (plist-get (plover-formatter-format st "My") :insert) "my"))
    (should (equal (plist-get (plover-formatter-format st "var") :insert) "Var"))
    (should (equal (plist-get (plover-formatter-format st "name") :insert) "Name")))
  ;; space-placement 'after strips trailing space before left-attach punctuation
  (let ((st (plover-formatter-create 'after)))
    (should (equal (plist-get (plover-formatter-format st "hello") :insert) "hello "))
    (let ((punc (plover-formatter-format st "{.}")))
      (should (= (plist-get punc :backspaces) 1))
      (should (equal (plist-get punc :insert) ". ")))
    (should (equal (plist-get (plover-formatter-format st "world") :insert) "World "))))

(ert-deftest plover-test-formatter-retro-commands ()
  "Formatter supports retrospective case and space commands."
  (let ((st (plover-formatter-create)))
    (plover-formatter-format st "hello")
    (plover-formatter-format st "world")
    ;; {*-|} capitalizes previous word
    (let ((cap (plover-formatter-format st "{*-|}")))
      (should (= (plist-get cap :backspaces) 5))
      (should (equal (plist-get cap :insert) "World")))
    ;; {*>} lowercases previous word first char
    (let ((low (plover-formatter-format st "{*>}")))
      (should (= (plist-get low :backspaces) 5))
      (should (equal (plist-get low :insert) "world")))
    ;; {*<} uppercases previous word
    (let ((up (plover-formatter-format st "{*<}")))
      (should (= (plist-get up :backspaces) 5))
      (should (equal (plist-get up :insert) "WORLD")))
    ;; {*!} deletes space before previous word
    (let ((del (plover-formatter-format st "{*!}")))
      (should (= (plist-get del :backspaces) 6))
      (should (equal (plist-get del :insert) "WORLD")))
    ;; {*?} inserts space before previous word
    (let ((ins (plover-formatter-format st "{*?}")))
      (should (= (plist-get ins :backspaces) 5))
      (should (equal (plist-get ins :insert) " WORLD")))))

;;; 4. Dictionary & User Dictionary tests

(ert-deftest plover-test-dictionary-stack-and-json ()
  "User dictionary overrides system dictionary, supports readonly guard & JSON persistence."
  (let* ((tmpfile (make-temp-file "plover-user-dict-" nil ".json"))
         (sys-dict (plover-dict-create :name "system" :priority 10 :readonly t))
         (user-dict (plover-dict-create :name "user" :path tmpfile :priority 100))
         (stack (plover-dict-stack-sort (list sys-dict user-dict))))
    (unwind-protect
        (progn
          ;; Readonly guard
          (should-error (plover-dict-set sys-dict "KAT" "cat") :type 'user-error)
          (should-error (plover-dict-remove sys-dict "KAT") :type 'user-error)
          ;; Populated system dict via alist
          (setq sys-dict (plover-dict-from-alist '(("KAT" . "cat") ("THE" . "the"))
                                                 :name "system" :priority 10 :readonly t))
          (setq stack (plover-dict-stack-sort (list sys-dict user-dict)))
          (should (equal (plover-dict-stack-lookup stack '("KAT")) "cat"))
          ;; User override
          (plover-dict-set user-dict "KAT" "kitten")
          (plover-dict-set user-dict "E/PHABGS" "Emacs")
          (should (= (plover-dict-count user-dict) 2))
          (should (equal (plover-dict-stack-lookup stack '("KAT")) "kitten"))
          (should (equal (plover-dict-stack-lookup stack '("E" "PHABGS")) "Emacs"))
          (should (member "KAT" (plover-dict-stack-reverse-lookup stack "kitten")))
          ;; Save and reload JSON
          (plover-dict-save user-dict)
          (let ((reloaded (plover-dict-load-file tmpfile :name "reloaded" :priority 100)))
            (should (equal (plover-dict-get reloaded "KAT") "kitten"))
            (should (equal (plover-dict-get reloaded "E/PHABGS") "Emacs")))
          ;; Disable user dict falls back to system dict
          (setf (plover-dict-enabled user-dict) nil)
          (should (equal (plover-dict-stack-lookup stack '("KAT")) "cat"))
          (setf (plover-dict-enabled user-dict) t)
          ;; Remove entry
          (plover-dict-remove user-dict "KAT")
          (should (equal (plover-dict-stack-lookup stack '("KAT")) "cat")))
      (when (file-exists-p tmpfile)
        (delete-file tmpfile)))))

(ert-deftest plover-test-dictionary-interactive-and-manager ()
  "Interactive lookup, add/remove, and plover-dict-manage buffer work."
  (let* ((plover-user-dictionary-directory (make-temp-file "plover-dicts-" t))
         (plover-user-dictionaries (make-hash-table :test 'equal))
         (plover-current-layout-name "english-stenotype"))
    (unwind-protect
        (progn
          (should (equal (plover-dict-lookup "PHRO/SRER") "Plover"))
          (should (member "PHRO/SRER" (plover-dict-reverse-lookup "Plover")))
          (plover-dict-add "T-ST" "custom-entry" "english-stenotype")
          (should (equal (plover-dict-lookup "T-ST") "custom-entry"))
          ;; Manager UI populates entries including builtin & user dict
          (let ((ext-file (make-temp-file "plover-ext-" nil ".json")))
            (unwind-protect
                (progn
                  (with-temp-file ext-file
                    (insert "{\"EXT\": \"external-word\"}\n"))
                  (plover-dict-add-file ext-file "english-stenotype" 95)
                  (should (equal (plover-dict-lookup "EXT") "external-word"))
                  (save-window-excursion
                    (plover-dict-manage)
                    (with-current-buffer "*Plover Dictionaries*"
                      (should (>= (length tabulated-list-entries) 3))
                      (goto-char (point-min))
                      (plover-dict-manage-toggle)
                      (plover-dict-manage-toggle)
                      (plover-dict-manage-save)
                      (plover-dict-manage-priority-up)
                      (plover-dict-manage-priority-down)
                      (save-window-excursion
                        (plover-dict-manage-inspect)
                        (with-current-buffer "*Plover Dictionary Entries*"
                          (should (> (length tabulated-list-entries) 0))
                          (goto-char (point-min))
                          (cl-letf (((symbol-function 'read-string)
                                     (lambda (_prompt &optional init &rest _)
                                       (if (equal init "EXT") "EXT" "edited-ext")))
                                    ((symbol-function 'call-interactively)
                                     (lambda (fn &rest _)
                                       (when (eq fn 'plover-dict-add)
                                         (plover-dict-add "E-D" "added-in-entries" "english-stenotype" t)))))
                            (plover-dict-entries-add)
                            (plover-dict-entries-edit)
                            (plover-dict-entries-delete)))
                        (kill-buffer "*Plover Dictionary Entries*"))
                      ;; Search across dictionaries
                      (should (>= (length (plover-dict-search "plover" "english-stenotype")) 1))
                      ;; Cover interactive manager wrappers cleanly
                      (cl-letf (((symbol-function 'call-interactively)
                                 (lambda (fn &rest _)
                                   (pcase fn
                                     ('plover-dict-add
                                      (plover-dict-add "PH-G" "managed" "english-stenotype" t))
                                     ('plover-dict-edit
                                      (plover-dict-edit "PH-G" "PH-G" "managed-v2" "english-stenotype"))
                                     ('plover-dict-remove-entry
                                      (plover-dict-remove-entry "PH-G" "english-stenotype"))
                                     ('plover-dict-add-file
                                      (plover-dict-add-file ext-file "english-stenotype" 96))
                                     ('plover-dict-download-official
                                      nil)))))
                        (plover-dict-manage-add-entry)
                        (should (equal (plover-dict-lookup "PH-G") "managed"))
                        (plover-dict-manage-edit-entry)
                        (should (equal (plover-dict-lookup "PH-G") "managed-v2"))
                        (plover-dict-manage-remove-entry)
                        (should-not (plover-dict-lookup "PH-G"))
                        (plover-dict-manage-load-file)
                        (plover-dict-manage-download)))
                    (kill-buffer "*Plover Dictionaries*")))
              (when (file-exists-p ext-file)
                (delete-file ext-file))))
          (plover-dict-remove-entry "T-ST" "english-stenotype")
          (should-not (plover-dict-lookup "T-ST")))
      (delete-directory plover-user-dictionary-directory t))))

;;; 5. Translator tests (multi-stroke, undo, terminal-undo, {*}, {*+}, suffix fallback)

(ert-deftest plover-test-translator-multistroke-and-undo ()
  "Translator handles greedy multi-stroke replacement and asterisk undo."
  (with-temp-buffer
    (let* ((sys (plover-get-layout "english-stenotype"))
           (session (plover-session-create sys)))
      (plover-session-feed-stroke session "THE")
      (should (equal (buffer-string) "the"))
      (plover-session-feed-stroke session "KAT")
      (should (equal (buffer-string) "the cat"))
      (plover-session-feed-stroke session "*")
      (should (equal (buffer-string) "the"))
      ;; Multi-stroke replacement PHRO -> PHRO/SRER ("Plover")
      (plover-session-feed-stroke session "PHRO")
      (should (equal (buffer-string) "the PHRO"))
      (plover-session-feed-stroke session "SRER")
      (should (equal (buffer-string) "the Plover"))
      ;; Undo restores replaced "PHRO"
      (plover-session-feed-stroke session "*")
      (should (equal (buffer-string) "the PHRO"))
      ;; Reset clears session cleanly
      (plover-session-reset session)
      (should (null (plover-session-history session))))))

(ert-deftest plover-test-translator-suffix-fallback-and-macros ()
  "Translator handles suffix fallback with orthography, {*+}, and {*}."
  (let* ((sys (plover-get-layout "english-stenotype"))
         (udict (plover-dict-create :name "macro-test" :priority 200)))
    (plover-dict-set udict "KA*T" "star-cat")
    (with-temp-buffer
      (let ((session (plover-session-create sys (list udict))))
        ;; Suffix fallback: KATS -> KAT + -S -> "cats"
        (plover-session-feed-stroke session "KATS")
        (should (equal (buffer-string) "cats"))
        ;; Repeat last stroke {*+} via R-PT
        (plover-session-feed-stroke session "KAT")
        (plover-session-feed-stroke session "R-PT")
        (should (equal (buffer-string) "cats cat cat"))
        ;; Retro toggle asterisk {*} via STR-G turns last KAT -> KA*T ("star-cat")
        (plover-session-feed-stroke session "STR-G")
        (should (equal (buffer-string) "cats cat star-cat"))))))

(ert-deftest plover-test-translator-terminal-emit-undo ()
  "Terminal emit-fn preserves erased text across multi-stroke replacement and undo."
  (let* ((sys (plover-get-layout "english-stenotype"))
         (session (plover-session-create sys))
         (screen "")
         (emit (lambda (bs ins)
                 (when (> bs 0)
                   (setq screen (substring screen 0 (max 0 (- (length screen) bs)))))
                 (setq screen (concat screen ins)))))
    (plover-session-feed-stroke session "PHRO" emit)
    (should (equal screen "PHRO"))
    (plover-session-feed-stroke session "SRER" emit)
    (should (equal screen "Plover"))
    ;; Undo via emit-fn restores "PHRO"
    (plover-session-feed-stroke session "*" emit)
    (should (equal screen "PHRO"))))

;;; 6. Input method, Chording, Arpeggiate & Evil-mode tests

(ert-deftest plover-test-input-method-and-chording ()
  "Simultaneous chording, Arpeggiate mode, Backspace, and Evil bypass work."
  (should (assoc "plover-steno" input-method-alist))
  (with-temp-buffer
    (plover-activate)
    (should (equal current-input-method "plover-steno"))
    (let ((sys (plover-get-layout "english-stenotype")))
      ;; Simultaneous chording: press w (T-), r (H-), n (-E), then timeout
      (let* ((plover-arpeggiate-mode nil)
             (ev-queue '(?r ?n))
             (sit-calls 0))
        (cl-letf (((symbol-function 'sit-for)
                   (lambda (&rest _)
                     (setq sit-calls (1+ sit-calls))
                     (null ev-queue)))
                  ((symbol-function 'read-event)
                   (lambda (&rest _) (pop ev-queue))))
          (plover-input-method-function ?w)
          (should (equal (buffer-string) "the"))))
      ;; Arpeggiate mode: press s (K-), c (A-), p (-T), Space commits -> " cat"
      (let* ((plover-arpeggiate-mode t)
             (ev-queue '(?c ?x backspace ?p ?\s)))
        (cl-letf (((symbol-function 'read-event)
                   (lambda (&rest _) (pop ev-queue))))
          ;; Note: ?x is non-steno so wait — use ?q (S-) then backspace to test backspace pop!
          (setq ev-queue '(?c ?q backspace ?p ?\s))
          (plover-input-method-function ?s)
          (should (equal (buffer-string) "the cat"))))
      ;; Arpeggiate Escape cancels chord cleanly
      (let* ((plover-arpeggiate-mode t)
             (ev-queue '(?c ?\e)))
        (cl-letf (((symbol-function 'read-event)
                   (lambda (&rest _) (pop ev-queue))))
          (plover-input-method-function ?s)
          (should (equal (buffer-string) "the cat"))))
      ;; Evil normal-state passthrough (dynamic bindings)
      (dlet ((evil-local-mode t)
             (evil-state 'normal))
        (should (equal (plover-input-method-function ?w) '(?w))))
      ;; Read-only buffer passthrough
      (let ((buffer-read-only t))
        (should (equal (plover-input-method-function ?w) '(?w))))
      ;; Deactivate input method cleanly
      (deactivate-input-method)
      (should-not current-input-method)
      ;; Preedit overlay is OFF by default during normal typing
      (should-not plover-show-preedit-overlay)
      ;; Toggle preedit overlay ON -> grid overlay uses 'display property
      (plover-toggle-preedit-overlay)
      (should plover-show-preedit-overlay)
      (insert "X")
      (let ((ov (make-overlay (1- (point)) (point))))
        (unwind-protect
            (progn
              (plover-input--update-overlay ov sys '(?w ?r ?n))
              (should (equal (substring-no-properties (overlay-get ov 'display)) "[THE]")))
          (delete-overlay ov)))
      (plover-toggle-preedit-overlay)
      (should-not plover-show-preedit-overlay)))
  ;; Toggle arpeggiate helper
  (let ((orig plover-arpeggiate-mode))
    (plover-toggle-arpeggiate-mode)
    (should (eq plover-arpeggiate-mode (not orig)))
    (plover-toggle-arpeggiate-mode)
    (should (eq plover-arpeggiate-mode orig))))

;;; 7. Terminal mode tests

(ert-deftest plover-test-term-mode-and-backends ()
  "plover-term-mode toggles cleanly and dispatches across terminal backends."
  (with-temp-buffer
    (plover-term-toggle)
    (should plover-term-mode)
    (should (eq (plover-term--backend) 'generic))
    (should-not (plover-term--grid-backend-p 'term))
    (should (plover-term--grid-backend-p 'vterm))
    (should (plover-term--grid-backend-p 'vtermrs))
    (should (plover-term--grid-backend-p 'eat))
    ;; Mock vterm send
    (let ((sent nil)
          (bs-count 0))
      (cl-letf (((symbol-function 'plover-term--backend) (lambda () 'vterm))
                ((symbol-function 'vterm-send-backspace) (lambda () (setq bs-count (1+ bs-count))))
                ((symbol-function 'vterm-send-string) (lambda (s) (push s sent))))
        (plover-term--send 2 "ok")
        (should (= bs-count 2))
        (should (equal sent '("ok")))))
    ;; Mock term send
    (let ((sent nil))
      (cl-letf (((symbol-function 'plover-term--backend) (lambda () 'term))
                ((symbol-function 'term-send-raw-string) (lambda (s) (push s sent))))
        (plover-term--send 1 "hi")
        (should (equal (nreverse sent) (list "\x7f" "hi")))))
    ;; End-to-end plover-term-self-insert into generic buffer
    (let* ((last-command-event ?w)
           (plover-arpeggiate-mode t)
           (ev-queue '(?r ?n ?\s)))
      (cl-letf (((symbol-function 'read-event) (lambda (&rest _) (pop ev-queue))))
        (plover-term-self-insert)
        (should (equal (buffer-string) "the"))))
    (plover-term-toggle)
    (should-not plover-term-mode)))

;;; 8. Multilingual Layout Registry, Dictionaries & End-to-End Sentence Verification

(ert-deftest plover-test-all-dictionaries-valid ()
  "Every entry in all 12 built-in dictionaries is unique, balanced, and QWERTY-typeable."
  (let ((errs (plover-tester-validate-dictionaries)))
    (should (null errs)))
  ;; Custom layout registration & retrieval
  (let ((custom (make-plover-system
                 :name "test-custom-layout"
                 :language "Test"
                 :description "Temporary test layout"
                 :keys '("A-" "B-")
                 :qwerty-keymap '((?a . "A-") (?b . "B-"))
                 :default-entries '(("A" . "alpha")))))
    (unwind-protect
        (progn
          (plover-register-layout custom)
          (should (eq (plover-get-layout "test-custom-layout") custom))
          (should-error (plover-get-layout "nonexistent-layout-xyz")))
      (remhash "test-custom-layout" plover-layouts)
      (setq plover-layout-order (delete "test-custom-layout" plover-layout-order)))))

(ert-deftest plover-test-all-multilingual-layouts-sentences ()
  "Every registered language layout passes end-to-end QWERTY-to-sentence tests."
  (let* ((layouts (plover-list-layouts))
         (results (plover-tester-run-all)))
    (should (>= (length layouts) 12))
    (dolist (res results)
      (should (plist-get res :passed)))
    (should (string-match-p "12/12 PASSED" (plover-tester-format-report results)))
    (should (plist-get (car (plover-tester-verify-layout "korean-stenotype")) :passed))
    ;; Cover batch runner with mocked kill-emacs
    (let ((exit-code nil))
      (cl-letf (((symbol-function 'kill-emacs)
                 (lambda (&optional code) (setq exit-code code)))
                ((symbol-function 'princ) (lambda (&rest _) nil)))
        (plover-tester-batch-run)
        (should (eql exit-code 0))))))

(ert-deftest plover-test-interactive-tester-ui ()
  "plover-tester-interactive creates practice buffer and validates typed sentence."
  (let ((plover-current-layout-name "english-stenotype"))
    (save-window-excursion
      (plover-tester-interactive "korean-cas")
      (with-current-buffer "*Plover Tester: korean-cas*"
        (goto-char (point-max))
        (insert "카스 속기 자판으로 빠르게 글을 씁니다.")
        (should (string-prefix-p "PASS!" (plover-tester-interactive-check))))
      (kill-buffer "*Plover Tester: korean-cas*"))))

(ert-deftest plover-test-korean-hangul-jamo-composition ()
  "Korean layouts compose arbitrary Hangul syllables including double consonants."
  (let ((sys (plover-get-layout "korean-stenotype")))
    (should (equal (plover-hangul-compose-syllable "ㅎ" "ㅏ" "ㄴ") "한"))
    (should (equal (plover-hangul-compose-syllable "ㄱ" "ㅡ" "ㄹ") "글"))
    (with-temp-buffer
      (let ((session (plover-session-create sys)))
        ;; K- + A- + -G -> ㄱ + ㅏ + ㄱ = 각
        (plover-session-feed-stroke session "KAG")
        (should (equal (buffer-string) "각"))
        ;; T- + K- + A- + -P -G -> ㄲ + ㅏ + ㅇ = 깡
        (plover-session-feed-stroke session "TKAPG")
        (should (equal (buffer-string) "각 깡"))))))

(ert-deftest plover-test-arbitrary-numbers-and-plover-commands ()
  "Arbitrary numeric strokes, cursor keys, and {PLOVER:...} commands work."
  (let* ((sys (plover-get-layout "english-stenotype"))
         (udict (plover-dict-create :name "cmd-test" :priority 200))
         (plover-suspended nil))
    (plover-dict-set udict "S-P" "{PLOVER:SUSPEND}")
    (plover-dict-set udict "R-Z" "{PLOVER:RESUME}")
    (plover-dict-set udict "T-G" "{PLOVER:TOGGLE}")
    (plover-dict-set udict "H-R" "{#Left}")
    (plover-dict-set udict "R-T" "{#Right}")
    (plover-dict-set udict "TK-L" "{#Delete}")
    (with-temp-buffer
      (let ((session (plover-session-create sys (list udict))))
        ;; Arbitrary multi-digit numbers not in dict auto-glue!
        (plover-session-feed-stroke session "123")
        (plover-session-feed-stroke session "456")
        (should (equal (buffer-string) "123456"))
        ;; Cursor movement & forward delete
        (plover-session-feed-stroke session "H-R")
        (plover-session-feed-stroke session "TK-L")
        (should (equal (buffer-string) "12345"))
        (plover-session-feed-stroke session "R-T")
        ;; {PLOVER:SUSPEND}, {PLOVER:RESUME}, {PLOVER:TOGGLE}
        (plover-session-feed-stroke session "S-P")
        (should plover-suspended)
        (should (equal (plover-input-method-function ?w) '(?w)))
        (plover-session-feed-stroke session "R-Z")
        (should-not plover-suspended)
        (plover-session-feed-stroke session "T-G")
        (should plover-suspended)
        (plover-session-feed-stroke session "T-G")
        (should-not plover-suspended)))))

(ert-deftest plover-test-paper-tape-mode ()
  "plover-show-display / plover-toggle-display record live chords, strokes, and logs."
  (save-window-excursion
    (unwind-protect
        (progn
          (plover-show-display)
          (should plover-tape-enabled)
          (plover-tape-clear)
          (let ((sys (plover-get-layout "english-stenotype")))
            (with-temp-buffer
              (let ((session (plover-session-create sys)))
                (plover-tape-update-live-chord sys '(?w ?r ?n))
                (plover-session-feed-stroke session "THE")
                (plover-session-feed-stroke session "KAT")))
            (plover-log "Test event %d" 42))
          (with-current-buffer plover-tape-buffer-name
            (let ((content (buffer-string)))
              (should (string-match-p "Live Chord: \\[THE\\]" content))
              (should (string-match-p "-> cat" content))
              (should (string-match-p "LOG: Test event 42" content))))
          (plover-tape-clear)
          (with-current-buffer plover-tape-buffer-name
            (should (= (buffer-size) 0)))
          ;; Bounded tape trimming prevents unbounded buffer slowdown
          (let ((plover-tape-max-lines 5))
            (with-temp-buffer
              (let ((session (plover-session-create (plover-get-layout "english-stenotype"))))
                (dotimes (_ 12)
                  (plover-session-feed-stroke session "THE"))))
            (with-current-buffer plover-tape-buffer-name
              (should (<= (count-lines (point-min) (point-max)) 9))))
          ;; Toggle display OFF cleanly
          (plover-toggle-display)
          (should-not plover-tape-enabled))
      (plover-tape-mode -1)
      (when (get-buffer plover-tape-buffer-name)
        (kill-buffer plover-tape-buffer-name)))))

(ert-deftest plover-test-dict-conflicts-editing-and-builtin-json ()
  "Bundled dicts/*.json load with caching, and conflict/edit workflows work."
  (plover-dict-clear-builtin-cache)
  (let* ((sys (plover-get-layout "korean-stenotype"))
         (b1 (plover-dict-get-builtin sys))
         (b2 (plover-dict-get-builtin sys)))
    ;; Loaded from dicts/korean-stenotype.json and cached (same object eq)
    (should (eq b1 b2))
    (should (string-suffix-p "dicts/korean-stenotype.json" (plover-dict-path b1)))
    (should (> (plover-dict-count b1) 30)))
  ;; Conflict detection, warnings, edit & rename
  (let* ((plover-user-dictionary-directory (make-temp-file "plover-conflicts-" t))
         (plover-user-dictionaries (make-hash-table :test 'equal))
         (plover-current-layout-name "english-stenotype"))
    (unwind-protect
        (progn
          ;; Overriding built-in KAT -> "kitty" detects stroke conflict
          (let* ((res (plover-dict-add "KAT" "kitty" "english-stenotype" t))
                 (sc (plist-get (plist-get res :conflicts) :stroke-conflicts)))
            (should (plist-get res :added))
            (should (assoc "english-stenotype-builtin" sc))
            (should (equal (plover-dict-lookup "KAT") "kitty")))
          ;; Adding another stroke for "Plover" detects translation duplicate
          (let* ((res (plover-dict-add "PHROF" "Plover" "english-stenotype" t))
                 (td (plist-get (plist-get res :conflicts) :translation-duplicates)))
            (should (plist-get res :added))
            (should (assoc "english-stenotype-builtin" td)))
          ;; plover-dict-show-conflicts reports KAT collision
          (let ((all-conflicts (plover-dict-show-conflicts "english-stenotype")))
            (should (assoc "KAT" all-conflicts)))
          ;; plover-dict-edit renames PHROF -> PHROFS with new translation
          (plover-dict-edit "PHROF" "PHROFS" "Plover-edited" "english-stenotype")
          (should-not (plover-dict-lookup "PHROF"))
          (should (equal (plover-dict-lookup "PHROFS") "Plover-edited")))
      (delete-directory plover-user-dictionary-directory t))))

(ert-deftest plover-test-dict-download-and-persistence ()
  "Asynchronous background dictionary downloader validates JSON, persists, and auto-loads."
  (let* ((tmp-root (make-temp-file "plover-dl-" t))
         (plover-user-dictionary-directory tmp-root)
         (plover-downloaded-dictionary-directory (expand-file-name "downloaded" tmp-root))
         (plover-user-dictionaries (make-hash-table :test 'equal))
         (plover-current-layout-name "english-stenotype"))
    (unwind-protect
        (progn
          ;; Mock asynchronous url-retrieve with realistic HTTP response buffers
          (cl-letf (((symbol-function 'url-retrieve)
                     (lambda (url cb &rest _)
                       (let ((buf (generate-new-buffer " *mock-http*")))
                         (with-current-buffer buf
                           (cond
                            ((string-match-p "http-err" url)
                             (funcall cb '(:error (error http 404))))
                            ((string-match-p "malformed" url)
                             (insert "no-headers-at-all")
                             (funcall cb nil))
                            ((string-match-p "invalid" url)
                             (insert "HTTP/1.1 200 OK\r\n\r\n{not valid json")
                             (funcall cb nil))
                            (t
                             (insert "HTTP/1.1 200 OK\r\n\r\n{\"STKPW-R\": \"downloaded-word\", \"KAT\": \"dl-cat\"}\n")
                             (funcall cb nil))))
                         buf))))
            ;; Download official catalog entry asynchronously
            (let ((got-dict nil)
                  (got-err nil))
              (plover-dict-download-official
               "english-main"
               (lambda (d e) (setq got-dict d got-err e)))
              (should got-dict)
              (should-not got-err)
              (should (equal (plover-dict-lookup "STKPW-R") "downloaded-word"))
              ;; Downloaded dict overrides built-in starter dict (priority 50 > 10)
              (should (equal (plover-dict-lookup "KAT") "dl-cat"))
              ;; User dict (priority 100) still overrides downloaded dict (priority 50)
              (plover-dict-add "KAT" "my-cat" "english-stenotype" t)
              (should (equal (plover-dict-lookup "KAT") "my-cat")))
            ;; Invalid JSON fails cleanly via callback and removes temp file
            (let ((bad-err nil))
              (plover-dict-download-url "https://example.com/invalid.json"
                                        "english-stenotype" "bad" 50
                                        (lambda (_d e) (setq bad-err e)))
              (should bad-err)
              (should-not (file-exists-p
                           (expand-file-name "english-stenotype/bad.json.tmp"
                                             plover-downloaded-dictionary-directory))))
            ;; HTTP error and malformed response handled cleanly via callback
            (let ((http-err nil)
                  (mal-err nil))
              (plover-dict-download-url "https://example.com/http-err.json"
                                        "english-stenotype" "err1" 50
                                        (lambda (_d e) (setq http-err e)))
              (plover-dict-download-url "https://example.com/malformed.json"
                                        "english-stenotype" "err2" 50
                                        (lambda (_d e) (setq mal-err e)))
              (should http-err)
              (should mal-err))
            ;; Unknown catalog ID raises user-error
            (should-error (plover-dict-download-official "unknown-id") :type 'user-error)
            ;; Simulate restart: clear memory registry & reload from disk
            (clrhash plover-user-dictionaries)
            (let ((reloaded (plover-dict-load-downloaded "english-stenotype")))
              (should (= (length reloaded) 1))
              (should (equal (plover-dict-lookup "STKPW-R") "downloaded-word")))))
      (delete-directory tmp-root t))))

(ert-deftest plover-test-performance-bounded-history ()
  "1000 consecutive strokes stay fast and keep history strictly bounded."
  (with-temp-buffer
    (let* ((sys (plover-get-layout "english-stenotype"))
           (session (plover-session-create sys))
           (t0 (float-time)))
      (dotimes (_ 1000)
        (plover-session-feed-stroke session "THE"))
      (let ((elapsed (- (float-time) t0)))
        (should (< elapsed 1.0))
        (should (<= (length (plover-session-history session))
                    (plover-session-max-history session)))
        (should (= (plover-session-history-count session)
                   (length (plover-session-history session))))))))

(ert-deftest plover-test-retro-formatting-and-user-dict-override ()
  "Session applies user dictionary override and retrospective capitalization."
  (let* ((sys (plover-get-layout "english-stenotype"))
         (udict (plover-dict-create :name "custom-user" :priority 200)))
    (plover-dict-set udict "KAT" "emacs-cat")
    (with-temp-buffer
      (let ((session (plover-session-create sys (list udict))))
        (plover-session-feed-stroke session "KAT")
        (should (equal (buffer-string) "emacs-cat"))
        (plover-session-feed-stroke session "KPAR")
        (should (equal (buffer-string) "Emacs-cat"))))))

(provide 'plover-test)
;;; plover-test.el ends here
