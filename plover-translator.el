;;; plover-translator.el --- Plover greedy translator & session engine -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover's stroke translation state machine:
;; - Stroke FIFO history
;; - Greedy longest-outline lookup across layered dictionary stack
;; - Multi-stroke replacement with clean rollback & minimal edit diff
;; - Undo stroke (*) restoring replaced translations and formatter state
;; - Suffix-key fallback (-S, -D, -G, -Z) and custom language compose hooks

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)
(require 'plover-formatter)
(require 'plover-dict)
(require 'plover-tape)

(defvar plover-suspended nil
  "When non-nil, Plover translation is suspended (via `{PLOVER:SUSPEND}').")

(cl-defstruct plover-translation
  "A single translation unit in the translator history."
  (strokes nil :type list)              ; list of RTFCRE stroke strings
  (raw nil :type (or null string))      ; dictionary translation string (or raw stroke)
  (backspaces 0 :type integer)          ; backspaces applied when emitted
  (inserted "" :type string)            ; text inserted when emitted
  (erased "" :type string)              ; text erased by backspaces (for exact undo)
  (prev-formatter nil)                  ; snapshot of formatter state BEFORE this translation
  (replaced nil :type list))            ; list of earlier plover-translation replaced by this one

(cl-defstruct plover-session
  "Live Plover translation session state."
  (system nil)
  (dict-stack nil :type list)
  (formatter nil)
  (history nil :type list)              ; newest-first list of plover-translation
  (history-count 0 :type integer)
  (max-history 100 :type integer)
  (last-stroke nil :type (or null string)))

(defun plover-session-create (system &optional extra-dicts)
  "Create a new `plover-session' for SYSTEM with optional EXTRA-DICTS."
  (let* ((sys-dict (plover-dict-get-builtin system))
         (stack (plover-dict-stack-sort
                 (append extra-dicts (list sys-dict)))))
    (make-plover-session
     :system system
     :dict-stack stack
     :formatter (plover-formatter-create (plover-system-space-placement system))
     :history nil
     :history-count 0)))

(defun plover-session-reset (session)
  "Reset SESSION translator history and formatter state."
  (setf (plover-session-history session) nil)
  (setf (plover-session-history-count session) 0)
  (setf (plover-session-last-stroke session) nil)
  (setf (plover-session-formatter session)
        (plover-formatter-create
         (plover-system-space-placement (plover-session-system session)))))

(defun plover-session--suffix-fallback (sys dict-stack stroke)
  "Try splitting a suffix key from STROKE if not directly in DICT-STACK."
  (let ((suffix-keys (plover-system-suffix-keys sys))
        (steno-keys (plover-stroke-parse-rtfcre sys stroke))
        (found nil))
    (when (and suffix-keys (> (length steno-keys) 1))
      (dolist (sk suffix-keys)
        (when (and (null found) (member sk steno-keys))
          (let* ((base-keys (remove sk steno-keys))
                 (base-stroke (plover-stroke-normalize sys base-keys))
                 (base-trans (plover-dict-stack-lookup dict-stack (list base-stroke)))
                 (suf-trans (plover-dict-stack-lookup dict-stack (list sk))))
            (when (and base-trans suf-trans)
              (setq found (concat base-trans suf-trans)))))))
    found))

(defun plover-session--find-longest-match (session new-stroke)
  "Search SESSION history + NEW-STROKE for the longest dictionary match.
Returns (COUNT TRANSLATION STROKES) where COUNT is how many recent history
entries are replaced, or nil if no match."
  (let* ((stack (plover-session-dict-stack session))
         (max-len (plover-dict-stack-longest-key stack))
         (history (plover-session-history session))
         (best nil)
         (acc-key new-stroke)
         (acc-len 1)
         (acc-strokes (list new-stroke))
         (count 0))
    ;; Try single stroke first
    (let ((tr (plover-dict-stack-lookup stack acc-key)))
      (when tr
        (setq best (list 0 tr acc-strokes))))
    ;; Only walk history if any dictionary contains multi-stroke outlines
    (when (> max-len 1)
      (let ((h history))
        (while (and h (< acc-len max-len))
          (let* ((entry (car h))
                 (entry-strokes (plover-translation-strokes entry))
                 (entry-len (length entry-strokes)))
            (setq acc-len (+ acc-len entry-len))
            (setq count (1+ count))
            (when (<= acc-len max-len)
              (setq acc-key (concat (mapconcat #'identity entry-strokes "/") "/" acc-key))
              (setq acc-strokes (append entry-strokes acc-strokes))
              (let ((tr (plover-dict-stack-lookup stack acc-key)))
                (when tr
                  (setq best (list count tr acc-strokes))))))
          (setq h (cdr h)))))
    best))

(defun plover-session--compute-undo (session)
  "Undo the most recent translation in SESSION.
Returns plist (:backspaces B :insert S)."
  (let ((history (plover-session-history session)))
    (if (null history)
        (list :backspaces 0 :insert "")
      (let* ((top (car history))
             (rest (cdr history))
             (replaced (plover-translation-replaced top)))
        ;; Restore replaced translations back onto history
        (setf (plover-session-history session)
              (append replaced rest))
        (setf (plover-session-history-count session)
              (+ (1- (plover-session-history-count session)) (length replaced)))
        ;; Restore formatter state from before top (or last replaced)
        (let ((restore-fmt
               (if replaced
                   ;; Reconstruct state after the last replaced entry:
                   ;; top's prev-formatter was BEFORE all replaced entries, so replay replaced
                   (let ((st (plover-formatter-copy-state
                              (plover-translation-prev-formatter top)))
                         (ortho (plover-system-orthography-fn (plover-session-system session))))
                     (dolist (r (reverse replaced))
                       (plover-formatter-format st (plover-translation-raw r) ortho))
                     st)
                 (plover-formatter-copy-state
                  (plover-translation-prev-formatter top)))))
          (setf (plover-session-formatter session) restore-fmt))
        (list :backspaces (length (plover-translation-inserted top))
              :insert (plover-translation-erased top))))))

(defun plover-session-translate-stroke (session stroke &optional buffer-before-point)
  "Translate STROKE in SESSION and return (:backspaces B :insert S).
Optional BUFFER-BEFORE-POINT records exact erased text for undo."
  (let ((sys (plover-system-name (plover-session-system session)))
        (system (plover-session-system session)))
    (ignore sys)
    (cond
     ((string-empty-p stroke)
      (list :backspaces 0 :insert ""))
     ;; Undo stroke (*)
     ((plover-stroke-undo-p system stroke)
      (plover-session--compute-undo session))
     (t
      (let* ((match (plover-session--find-longest-match session stroke))
             (replace-count (if match (nth 0 match) 0))
             (raw-trans (if match (nth 1 match) nil))
             (strokes (if match (nth 2 match) (list stroke)))
             (stack (plover-session-dict-stack session))
             (ortho (plover-system-orthography-fn system))
             (compose (plover-system-compose-fn system)))
        ;; Retro toggle asterisk macro {*}
        (if (and (equal raw-trans "{*}")
                 (plover-session-history session))
            (let* ((prev-entry (car (plover-session-history session)))
                   (prev-stroke (car (last (plover-translation-strokes prev-entry))))
                   (prev-keys (plover-stroke-parse-rtfcre system prev-stroke))
                   (undo-k (plover-system-undo-stroke system))
                   (toggled-keys (if (member undo-k prev-keys)
                                     (remove undo-k prev-keys)
                                   (cons undo-k prev-keys)))
                   (toggled-stroke (plover-stroke-normalize system toggled-keys))
                   (undo-diff (plover-session--compute-undo session))
                   (redo-diff (plover-session-translate-stroke
                               session toggled-stroke buffer-before-point)))
              (plover-formatter--combine-diffs undo-diff redo-diff))
          (progn
            ;; Repeat last stroke macro {*+}
            (when (equal raw-trans "{*+}")
              (let ((prev (plover-session-last-stroke session)))
                (if prev
                    (progn
                      (setq stroke prev)
                      (setq strokes (list prev))
                      (setq raw-trans (or (plover-dict-stack-lookup stack (list prev)) prev)))
                  (setq raw-trans ""))))
            ;; Automatic arbitrary number stroke fallback (e.g. "123", "2026" -> "{&123}")
            (when (and (null raw-trans)
                       (string-match-p "\\`[0-9]+\\'" stroke))
              (setq raw-trans (format "{&%s}" stroke)))
            ;; Suffix fallback if not matched
            (unless raw-trans
              (setq raw-trans (plover-session--suffix-fallback system stack stroke)))
            ;; Custom language composer fallback (e.g., Hangul Jamo composition)
            (when (and (null raw-trans) compose)
              (setq raw-trans (funcall compose system stroke)))
            ;; Untranslated raw stroke fallback
            (unless raw-trans
              (setq raw-trans stroke))
            ;; Pop replaced entries if multi-stroke replacement occurred
            (let* ((history (plover-session-history session))
                   (replaced nil)
                   (rewind-backspaces 0)
                   (rewind-insert "")
                   (replaced-inserted "")
                   (base-formatter nil))
              (if (> replace-count 0)
                  (let ((cur history))
                    (dotimes (_ replace-count)
                      (let ((entry (car cur)))
                        (push entry replaced)
                        (setq rewind-backspaces (+ rewind-backspaces
                                                   (length (plover-translation-inserted entry))))
                        (setq rewind-insert (concat (plover-translation-erased entry) rewind-insert))
                        (setq replaced-inserted (concat (plover-translation-inserted entry)
                                                        replaced-inserted))
                        (setq base-formatter (plover-translation-prev-formatter entry))
                        (setq cur (cdr cur))))
                    (setq replaced (nreverse replaced))
                    (setf (plover-session-history session) cur)
                    (setf (plover-session-formatter session)
                          (plover-formatter-copy-state base-formatter)))
                (setq base-formatter
                      (plover-formatter-copy-state (plover-session-formatter session))))
              ;; Format the new translation
              (let* ((fmt-diff (plover-formatter-format
                                (plover-session-formatter session)
                                raw-trans
                                ortho))
                     (rewind-diff (list :backspaces rewind-backspaces :insert rewind-insert))
                     (total-diff (plover-formatter--combine-diffs rewind-diff fmt-diff))
                     (bs (plist-get total-diff :backspaces))
                     (ins (plist-get total-diff :insert))
                     (erased (cond
                              ((and buffer-before-point (> bs 0))
                               (let ((blen (length buffer-before-point)))
                                 (substring buffer-before-point (max 0 (- blen bs)))))
                              ((and (> bs 0) (>= (length replaced-inserted) bs))
                               (substring replaced-inserted (- (length replaced-inserted) bs)))
                              (t "")))
                     (entry (make-plover-translation
                             :strokes strokes
                             :raw raw-trans
                             :backspaces bs
                             :inserted ins
                             :erased erased
                             :prev-formatter base-formatter
                             :replaced replaced)))
                (push entry (plover-session-history session))
                (setf (plover-session-history-count session)
                      (1+ (- (plover-session-history-count session) replace-count)))
                (when (> (plover-session-history-count session)
                         (plover-session-max-history session))
                  (setcdr (nthcdr (1- (plover-session-max-history session))
                                  (plover-session-history session))
                          nil)
                  (setf (plover-session-history-count session)
                        (plover-session-max-history session)))
                (setf (plover-session-last-stroke session) stroke)
                (plover-tape-record system stroke raw-trans)
                total-diff)))))))))

(defun plover-session--run-command (cmd)
  "Execute cursor or Plover system command CMD."
  (pcase cmd
    ('key-left (unless (bobp) (backward-char 1)))
    ('key-right (unless (eobp) (forward-char 1)))
    ('key-up (forward-line -1))
    ('key-down (forward-line 1))
    ('key-delete (unless (eobp) (delete-char 1)))
    ("SUSPEND" (setq plover-suspended t))
    ("RESUME" (setq plover-suspended nil))
    ("TOGGLE" (setq plover-suspended (not plover-suspended)))))

(defun plover-session-apply-diff (diff &optional emit-fn)
  "Apply DIFF (:backspaces B :insert S :command C :plover-command P) to buffer."
  (let ((bs (plist-get diff :backspaces))
        (ins (plist-get diff :insert))
        (cmd (plist-get diff :command))
        (pcmd (plist-get diff :plover-command)))
    (if emit-fn
        (funcall emit-fn bs ins)
      (when (> bs 0)
        (delete-char (- (min bs (- (point) (point-min))))))
      (when (> (length ins) 0)
        (insert ins))
      (when cmd
        (plover-session--run-command cmd)))
    (when pcmd
      (plover-session--run-command pcmd))))

(defun plover-session-feed-stroke (session stroke &optional emit-fn)
  "Translate STROKE in SESSION and apply output to buffer (or EMIT-FN)."
  (let* ((before (unless emit-fn
                   (buffer-substring-no-properties
                    (max (point-min) (- (point) 256))
                    (point))))
         (diff (plover-session-translate-stroke session stroke before)))
    (plover-session-apply-diff diff emit-fn)
    diff))

(defun plover-session-feed-qwerty (session chars &optional emit-fn)
  "Convert QWERTY CHARS chord into a stroke, translate, and apply in SESSION."
  (let ((stroke (plover-stroke-from-qwerty (plover-session-system session) chars)))
    (plover-session-feed-stroke session stroke emit-fn)))

(provide 'plover-translator)
;;; plover-translator.el ends here
