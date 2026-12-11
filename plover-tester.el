;;; plover-tester.el --- Multilingual steno layout verifier & interactive tester -*- lexical-binding: t; -*-

;;; Commentary:
;; End-to-end verification suite and interactive practice tester for all
;; multilingual layouts registered in emacs-plover.
;;
;; Every test case converts steno outlines -> physical QWERTY keypresses ->
;; `plover-session-feed-qwerty' -> real Emacs buffer text, proving that:
;;   1. Every stroke is physically typeable on QWERTY for that layout
;;   2. Stroke normalization, multi-stroke lookup, undo (*), orthography,
;;      punctuation, and formatting work together end-to-end
;;   3. Actual sentences in all 12 languages are produced accurately.

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)
(require 'plover-dict)
(require 'plover-translator)
(require 'plover-layouts)
(require 'plover-input)

(defconst plover-tester-cases
  '(;; 1. English Stenotype (multi-stroke, punctuation, capitalization, orthography suffix, undo)
    (:layout "english-stenotype"
     :description "English sentence with multi-stroke, cap, punctuation, undo, suffix"
     :strokes ("KPA" "PHRO" "SRER" "EUPB" "E" "PHABGS" "S" "A" "TKPWREUT"
               "KAT" "*" "STKPWEPBG" "EPB" "SKWREUPB" "TP-PL"
               "THE" "KAT" "-S" "SAT" "OPB" "THE" "PHAT" "TP-PL")
     :expected "Plover in Emacs is a great steno engine. The cats sat on the mat.")

    ;; 2. Korean Stenotype (Easy Korean Steno + Hangul sentence)
    (:layout "korean-stenotype"
     :description "Korean Stenotype greeting and Emacs-Plover sentence"
     :strokes ("APBG" "SAEU" "KW-BG" "SKWRE" "TPHUPB" "E" "PHABGS"
               "PHRO" "SRER" "SA" "KWROPBG" "TP-PL")
     :expected "안녕하세요, 저는 이맥스에서 플로버를 사용합니다.")

    ;; 3. Korean CAS Steno (chording Hangul sentence)
    (:layout "korean-cas"
     :description "Korean CAS steno sentence"
     :strokes ("KAO" "SOG" "SKWRAB" "PAR" "TKPWUL" "SU" "TP-PL")
     :expected "카스 속기 자판으로 빠르게 글을 씁니다.")

    ;; 4. Japanese Kana Stenotype (no inter-word spaces)
    (:layout "japanese-kana"
     :description "Japanese Kana Stenotype sentence (no spaces)"
     :strokes ("KOPB" "TPHEU" "KHEU" "WA" "KW-BG" "WA" "TA" "SHEU"
               "E" "PHABGS" "SO" "KUBG" "STU" "KA" "U" "TP-PL")
     :expected "こんにちは、私はEmacsで速記を使います。")

    ;; 5. Chinese Yawei (symmetric chording, no inter-word spaces)
    (:layout "chinese-yawei"
     :description "Chinese Yawei Mandarin sentence (no spaces)"
     :strokes ("N-I" "BA" "B-B" "W-E" "ZAI" "EI" "Z-I" "D-U" "G-A" "X-X")
     :expected "你好，我在Emacs中使用速录。")

    ;; 6. French LaSalle Stenotype
    (:layout "french-lasalle"
     :description "French LaSalle sentence with accents"
     :strokes ("PWOPB" "SKWROUR" "KW-BG" "SKWRE" "PAERL"
               "TPRAPB" "SAEU" "A" "SREBG" "PHRO" "SRER" "TP-PL")
     :expected "Bonjour, je parle français avec Plover.")

    ;; 7. German Regenpfeifer (-Z -> -N)
    (:layout "german-regenpfeifer"
     :description "German Regenpfeifer sentence using -N key"
     :strokes ("HAL" "HRO" "KW-BG" "EUFP" "SHRAEU" "PWEN"
               "AUF" "TKOEUFP" "PHEUT" "E" "PHABGS" "TP-PL")
     :expected "Hallo, ich schreibe auf Deutsch mit Emacs.")

    ;; 8. Spanish Stenotype
    (:layout "spanish-stenotype"
     :description "Spanish Stenotype sentence with ñ"
     :strokes ("HO" "HRA" "KW-BG" "ES" "KREU" "PWO" "EPB"
               "ES" "PA" "TPHOL" "KOPB" "PHRO" "SRER" "TP-PL")
     :expected "Hola, escribo en español con Plover.")

    ;; 9. Italian Melani
    (:layout "italian-melani"
     :description "Italian Melani sentence"
     :strokes ("KHAO" "KW-BG" "SKREU" "SRO" "EUPB"
               "EU" "TA" "HRAO" "KOPB" "E" "PHABGS" "TP-PL")
     :expected "Ciao, scrivo in italiano con Emacs.")

    ;; 10. Dutch Stenotype
    (:layout "dutch-stenotype"
     :description "Dutch Stenotype sentence"
     :strokes ("HA" "HRO" "KW-BG" "EUBG" "TEUP"
               "TPHAEU" "TKER" "HRAPBD" "PHET" "PHRO" "SRER" "TP-PL")
     :expected "Hallo, ik typ Nederlands met Plover.")

    ;; 11. Russian Trillo (Cyrillic)
    (:layout "russian-trillo"
     :description "Russian Trillo Cyrillic sentence"
     :strokes ("PREU" "SRET" "KW-BG" "KWRA" "PEU" "SHU"
               "PO" "SR" "E" "PHABGS" "TP-PL")
     :expected "Привет, я пишу по-русски в Emacs.")

    ;; 12. Vietnamese Stenotype
    (:layout "vietnamese-stenotype"
     :description "Vietnamese Stenotype sentence with diacritics"
     :strokes ("SEUPB" "KHAO" "KW-BG" "TOEU" "TKPWO"
               "TEUPBG" "SRET" "PWAPBG" "PHRO" "SRER" "TP-PL")
     :expected "Xin chào, tôi gõ tiếng Việt bằng Plover."))
  "End-to-end multilingual sentence verification cases for all 12 layouts.")

(defun plover-tester-validate-dictionaries ()
  "Validate every built-in dictionary entry across all registered layouts.
Checks: no duplicate outlines, non-empty translations, balanced braces,
and exact QWERTY <-> RTFCRE roundtrip for every stroke in every outline.
Returns a list of error strings (empty list means all valid)."
  (let ((errors nil))
    (dolist (lname (plover-list-layouts))
      (let* ((sys (plover-get-layout lname))
             (entries (plover-system-default-entries sys))
             (seen (make-hash-table :test 'equal)))
        (dolist (pair entries)
          (let ((outline (car pair))
                (trans (cdr pair)))
            ;; Duplicate outline check
            (if (gethash outline seen)
                (push (format "[%s] Duplicate outline: %s" lname outline) errors)
              (puthash outline t seen))
            ;; Translation validity & brace balance
            (when (or (not (stringp trans)) (string-empty-p trans))
              (push (format "[%s] Empty translation for: %s" lname outline) errors))
            (when (and (stringp trans)
                       (/= (cl-count ?{ trans) (cl-count ?} trans)))
              (push (format "[%s] Unbalanced braces in %s -> %s" lname outline trans) errors))
            ;; Stroke-by-stroke QWERTY roundtrip check
            (dolist (stroke (split-string outline "/"))
              (let* ((qchars (plover-stroke-to-qwerty sys stroke))
                     (rt (plover-stroke-from-qwerty sys qchars)))
                (unless (equal rt stroke)
                  (push (format "[%s] Non-canonical/untypeable stroke in %s: %s -> '%s' -> %s"
                                lname outline stroke (apply #'string qchars) rt)
                        errors))))))))
    (nreverse errors)))

(defun plover-tester-verify-case (test-case)
  "Execute TEST-CASE end-to-end via QWERTY key simulation.
Returns a plist with :layout, :language, :passed, :expected, :actual,
:qwerty-chords, and :roundtrip-errors."
  (let* ((lname (plist-get test-case :layout))
         (sys (plover-get-layout lname))
         (strokes (plist-get test-case :strokes))
         (expected (plist-get test-case :expected))
         (qwerty-chords nil)
         (roundtrip-errors nil)
         (actual ""))
    (with-temp-buffer
      (let ((session (plover-session-create sys)))
        (dolist (stroke strokes)
          (let* ((qchars (plover-stroke-to-qwerty sys stroke))
                 (reconstructed (plover-stroke-from-qwerty sys qchars)))
            (push (apply #'string qchars) qwerty-chords)
            (unless (equal reconstructed stroke)
              (push (format "%s -> qwerty '%s' -> %s"
                            stroke (apply #'string qchars) reconstructed)
                    roundtrip-errors))
            ;; Feed raw QWERTY characters into the full session pipeline
            (plover-session-feed-qwerty session qchars))))
      (setq actual (buffer-string)))
    (list :layout lname
          :language (plover-system-language sys)
          :description (plist-get test-case :description)
          :passed (and (null roundtrip-errors) (equal actual expected))
          :expected expected
          :actual actual
          :strokes strokes
          :qwerty-chords (nreverse qwerty-chords)
          :roundtrip-errors (nreverse roundtrip-errors))))

(defun plover-tester-verify-layout (layout-name)
  "Run verification case(s) for LAYOUT-NAME and return results list."
  (let ((matching (cl-remove-if-not
                   (lambda (c) (equal (plist-get c :layout) layout-name))
                   plover-tester-cases)))
    (mapcar #'plover-tester-verify-case matching)))

(defun plover-tester-format-report (results)
  "Format verification RESULTS into a human-readable report string."
  (let* ((total (length results))
         (passed (cl-count-if (lambda (r) (plist-get r :passed)) results))
         (lines (list
                 (format "=== Emacs-Plover Multilingual Layout Verification (%d/%d PASSED) ==="
                         passed total)
                 "")))
    (dolist (r results)
      (let ((ok (plist-get r :passed)))
        (push (format "[%s] %-22s (%-10s)"
                      (if ok "PASS" "FAIL")
                      (plist-get r :layout)
                      (plist-get r :language))
              lines)
        (push (format "  QWERTY : %s" (mapconcat #'identity (plist-get r :qwerty-chords) " "))
              lines)
        (push (format "  Steno  : %s" (mapconcat #'identity (plist-get r :strokes) "/"))
              lines)
        (push (format "  Output : %s" (plist-get r :actual)) lines)
        (unless ok
          (push (format "  Expect : %s" (plist-get r :expected)) lines)
          (when (plist-get r :roundtrip-errors)
            (push (format "  Roundtrip errors: %S" (plist-get r :roundtrip-errors)) lines)))
        (push "" lines)))
    (mapconcat #'identity (nreverse lines) "\n")))

;;;###autoload
(defun plover-tester-run-all ()
  "Run end-to-end sentence verification across all registered layouts.
When called interactively, display the formatted report in a buffer."
  (interactive)
  (let ((results (mapcar #'plover-tester-verify-case plover-tester-cases)))
    (when (called-interactively-p 'any)
      (let ((buf (get-buffer-create "*Plover Layout Tester Report*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert (plover-tester-format-report results))
            (goto-char (point-min)))
          (special-mode))
        (pop-to-buffer buf)))
    results))

(defun plover-tester-batch-run ()
  "Batch entry point for CLI verification of all multilingual layouts."
  (let* ((results (plover-tester-run-all))
         (all-ok (cl-every (lambda (r) (plist-get r :passed)) results)))
    (princ (plover-tester-format-report results))
    (princ "\n")
    (kill-emacs (if all-ok 0 1))))

;;; Interactive Live Layout Practice / Verification UI

(defvar-local plover-tester--target-expected nil)
(defvar-local plover-tester--input-marker nil)

(defun plover-tester-interactive-check ()
  "Verify typed text in `*Plover Interactive Tester*' against target sentence."
  (interactive)
  (unless (and plover-tester--input-marker plover-tester--target-expected)
    (user-error "Not in a Plover Interactive Tester buffer"))
  (let* ((typed (string-trim (buffer-substring-no-properties
                              plover-tester--input-marker (point-max))))
         (expected plover-tester--target-expected))
    (if (equal typed expected)
        (message "PASS! Exact match: %s" expected)
      (message "MISMATCH\n  Expected: %s\n  Actual  : %s" expected typed))))

;;;###autoload
(defun plover-tester-interactive (layout-name)
  "Open an interactive steno practice & verification buffer for LAYOUT-NAME."
  (interactive
   (list (completing-read "Test Plover layout: " (plover-list-layouts) nil t)))
  (let* ((sys (plover-get-layout layout-name))
         (tc (cl-find layout-name plover-tester-cases
                      :key (lambda (c) (plist-get c :layout)) :test #'equal))
         (expected (if tc (plist-get tc :expected) ""))
         (strokes (if tc (plist-get tc :strokes) nil))
         (qwerty (mapcar (lambda (s) (apply #'string (plover-stroke-to-qwerty sys s)))
                         strokes))
         (buf (get-buffer-create (format "*Plover Tester: %s*" layout-name))))
    (plover-set-layout layout-name)
    (with-current-buffer buf
      (erase-buffer)
      (insert (format "=== Plover Interactive Layout Tester [%s / %s] ===\n"
                      layout-name (plover-system-language sys)))
      (insert (format "Target : %s\n" expected))
      (insert (format "Steno  : %s\n" (mapconcat #'identity strokes " / ")))
      (insert (format "QWERTY : %s\n" (mapconcat #'identity qwerty "  ")))
      (insert "Press C-c C-c to verify your typed sentence.\n")
      (insert "------------------------------------------------------------\n")
      (setq plover-tester--target-expected expected)
      (setq plover-tester--input-marker (point-marker))
      (local-set-key (kbd "C-c C-c") #'plover-tester-interactive-check)
      (set-input-method "plover-steno"))
    (pop-to-buffer buf)))

(provide 'plover-tester)
;;; plover-tester.el ends here
