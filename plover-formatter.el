;;; plover-formatter.el --- Plover meta-syntax & text formatter -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover's text formatting engine:
;; - Space placement ('before, 'after, 'none for CJK)
;; - Meta tokens: {.} {,} {!} {?} {:} {;} {-|} {>} {<} {^...} {...^} {&...}
;;   {~|...} {MODE:CAPS/LOWER/TITLE/CAMEL/SNAKE/RESET}
;;   {*-|} {*>} {*<} {*!} {*?} {#Return} {#Tab}
;; - Orthography suffix joining for {^suffix}
;; - State snapshots for clean undo and multi-stroke replacement

;;; Code:

(require 'cl-lib)
(require 'plover-orthography)

(cl-defstruct (plover-formatter-state (:copier plover-formatter-copy-state))
  "Mutable formatting state for a Plover translation session."
  (space-placement 'before :type symbol)
  (next-attach t :type boolean)
  (next-case nil :type symbol)        ; nil, 'cap-first, 'lower-first, 'upper-first
  (mode nil :type symbol)             ; nil, 'caps, 'lower, 'title, 'camel, 'snake
  (camel-first nil :type boolean)     ; t immediately after {MODE:CAMEL}
  (last-glue nil :type boolean)
  (last-word "" :type string)
  (last-had-space nil :type boolean)
  (last-emitted "" :type string)
  (trailing-space nil :type boolean)) ; t when space-placement='after emitted a trailing space

(defun plover-formatter-create (&optional space-placement)
  "Create a fresh `plover-formatter-state' with SPACE-PLACEMENT."
  (make-plover-formatter-state
   :space-placement (or space-placement 'before)
   :next-attach t))

(defun plover-formatter--apply-case (text next-case mode &optional camel-first)
  "Apply NEXT-CASE and MODE transformations to TEXT."
  (let ((s text))
    ;; Mode transform
    (pcase mode
      ('caps (setq s (upcase s)))
      ('lower (setq s (downcase s)))
      ('title (setq s (if (> (length s) 0)
                          (concat (upcase (substring s 0 1)) (substring s 1))
                        s)))
      ('camel (setq s (if (> (length s) 0)
                          (if camel-first
                              (downcase s)
                            (concat (upcase (substring s 0 1)) (substring s 1)))
                        s)))
      ('snake (setq s (downcase s))))
    ;; Explicit next-case override
    (pcase next-case
      ('cap-first
       (when (> (length s) 0)
         (setq s (concat (upcase (substring s 0 1)) (substring s 1)))))
      ('lower-first
       (when (> (length s) 0)
         (setq s (concat (downcase (substring s 0 1)) (substring s 1)))))
      ('upper-first
       (setq s (upcase s))))
    s))

(defun plover-formatter--tokenize (translation)
  "Split TRANSLATION string into a list of (:meta . BODY) and (:text . STR) tokens."
  (let ((tokens nil)
        (pos 0)
        (len (length translation)))
    (while (< pos len)
      (let ((open (string-match "{" translation pos)))
        (if (null open)
            (progn
              (push (cons :text (substring translation pos)) tokens)
              (setq pos len))
          (when (> open pos)
            (push (cons :text (substring translation pos open)) tokens))
          (let ((close (string-match "}" translation (1+ open))))
            (if (null close)
                (progn
                  (push (cons :text (substring translation open)) tokens)
                  (setq pos len))
              (push (cons :meta (substring translation (1+ open) close)) tokens)
              (setq pos (1+ close)))))))
    (nreverse tokens)))

(defun plover-formatter--space-char (state)
  "Return the inter-word separator string for STATE."
  (cond
   ((eq (plover-formatter-state-space-placement state) 'none) "")
   ((eq (plover-formatter-state-mode state) 'snake) "_")
   ((eq (plover-formatter-state-mode state) 'camel) "")
   (t " ")))

(defun plover-formatter--emit-word (state raw-text attach-left attach-right glue-p orthography-fn)
  "Emit RAW-TEXT into STATE, returning (:backspaces B :insert S)."
  (let* ((prev-word (plover-formatter-state-last-word state))
         (use-ortho (and attach-left
                         (not glue-p)
                         orthography-fn
                         (> (length prev-word) 0)
                         (> (length raw-text) 0)
                         (string-match-p "\\`[a-zA-Z]+\\'" prev-word)
                         (string-match-p "\\`[a-zA-Z]+\\'" raw-text)))
         (backspaces 0)
         (insert-str ""))
    (if use-ortho
        ;; Apply orthography rule to join prev-word + raw-text
        (let* ((joined (funcall orthography-fn prev-word raw-text))
               (common 0)
               (min-len (min (length prev-word) (length joined))))
          (while (and (< common min-len)
                      (eq (aref prev-word common) (aref joined common)))
            (setq common (1+ common)))
          (setq backspaces (- (length prev-word) common))
          (setq insert-str (substring joined common))
          (setf (plover-formatter-state-last-word state) joined)
          (setf (plover-formatter-state-last-had-space state) nil)
          (setf (plover-formatter-state-last-emitted state) insert-str)
          (setf (plover-formatter-state-next-attach state) attach-right)
          (setf (plover-formatter-state-last-glue state) nil))
      ;; Standard emission
      (let* ((placement (plover-formatter-state-space-placement state))
             (had-trailing (plover-formatter-state-trailing-space state))
             (strip-trailing (and (eq placement 'after)
                                  had-trailing
                                  (or attach-left
                                      (and glue-p (plover-formatter-state-last-glue state)))))
             (no-space (or attach-left
                           (plover-formatter-state-next-attach state)
                           (and glue-p (plover-formatter-state-last-glue state))
                           (eq placement 'none)
                           (eq placement 'after)))
             (prefix (if no-space "" (plover-formatter--space-char state)))
             (suffix (if (and (eq placement 'after) (not attach-right))
                         (plover-formatter--space-char state)
                       ""))
             (cased (plover-formatter--apply-case
                     raw-text
                     (plover-formatter-state-next-case state)
                     (plover-formatter-state-mode state)
                     (plover-formatter-state-camel-first state))))
        (when strip-trailing
          (setq backspaces 1))
        (setq insert-str (concat prefix cased suffix))
        (setf (plover-formatter-state-camel-first state) nil)
        (setf (plover-formatter-state-next-case state) nil)
        (setf (plover-formatter-state-next-attach state) attach-right)
        (setf (plover-formatter-state-last-glue state) glue-p)
        (setf (plover-formatter-state-last-had-space state)
              (or (> (length prefix) 0) (and had-trailing (not strip-trailing))))
        (setf (plover-formatter-state-trailing-space state) (> (length suffix) 0))
        (setf (plover-formatter-state-last-word state)
              (if attach-left (concat prev-word cased) cased))
        (setf (plover-formatter-state-last-emitted state) insert-str)))
    (list :backspaces backspaces :insert insert-str)))

(defun plover-formatter--combine-diffs (d1 d2)
  "Combine two (:backspaces B :insert S ...) diffs sequentially."
  (let* ((b1 (plist-get d1 :backspaces))
         (s1 (plist-get d1 :insert))
         (b2 (plist-get d2 :backspaces))
         (s2 (plist-get d2 :insert))
         (cmd (or (plist-get d2 :command) (plist-get d1 :command)))
         (pcmd (or (plist-get d2 :plover-command) (plist-get d1 :plover-command)))
         (len1 (length s1))
         (res (if (<= b2 len1)
                  (list :backspaces b1
                        :insert (concat (substring s1 0 (- len1 b2)) s2))
                (list :backspaces (+ b1 (- b2 len1))
                      :insert s2))))
    (when cmd (setq res (plist-put res :command cmd)))
    (when pcmd (setq res (plist-put res :plover-command pcmd)))
    res))

(defun plover-formatter-format (state translation &optional orthography-fn)
  "Format TRANSLATION string using STATE and optional ORTHOGRAPHY-FN.
Mutates STATE and returns plist (:backspaces N :insert STR)."
  (let ((tokens (plover-formatter--tokenize translation))
        (acc (list :backspaces 0 :insert "")))
    (dolist (tok tokens)
      (let ((kind (car tok))
            (body (cdr tok))
            (step (list :backspaces 0 :insert "")))
        (cond
         ;; Plain text token
         ((eq kind :text)
          (unless (string-empty-p body)
            (setq step (plover-formatter--emit-word state body nil nil nil orthography-fn))))
         ;; Meta token {...}
         ((eq kind :meta)
          (cond
           ;; Empty {} -> no-op
           ((string-empty-p body) nil)
           ;; Sentence-ending punctuation: . ! ?
           ((member body '("." "!" "?"))
            (setq step (plover-formatter--emit-word state body t nil nil nil))
            (setf (plover-formatter-state-next-case state) 'cap-first))
           ;; Clause punctuation: , : ;
           ((member body '("," ":" ";"))
            (setq step (plover-formatter--emit-word state body t nil nil nil)))
           ;; Next-word case commands
           ((equal body "-|")
            (setf (plover-formatter-state-next-case state) 'cap-first))
           ((equal body ">")
            (setf (plover-formatter-state-next-case state) 'lower-first))
           ((equal body "<")
            (setf (plover-formatter-state-next-case state) 'upper-first))
           ;; Retrospective case commands: {*-|}, {*>}, {*<}
           ((member body '("*-|" "*>" "*<"))
            (let ((prev (plover-formatter-state-last-word state)))
              (when (> (length prev) 0)
                (let ((new-word
                       (pcase body
                         ("*-|" (concat (upcase (substring prev 0 1)) (substring prev 1)))
                         ("*>" (concat (downcase (substring prev 0 1)) (substring prev 1)))
                         ("*<" (upcase prev)))))
                  (setq step (list :backspaces (length prev) :insert new-word))
                  (setf (plover-formatter-state-last-word state) new-word)))))
           ;; Retrospective delete space {*!}
           ((equal body "*!")
            (let ((prev (plover-formatter-state-last-word state)))
              (when (and (plover-formatter-state-last-had-space state)
                         (> (length prev) 0))
                (setq step (list :backspaces (1+ (length prev)) :insert prev))
                (setf (plover-formatter-state-last-had-space state) nil))))
           ;; Retrospective insert space {*?}
           ((equal body "*?")
            (let ((prev (plover-formatter-state-last-word state)))
              (when (and (not (plover-formatter-state-last-had-space state))
                         (> (length prev) 0))
                (setq step (list :backspaces (length prev) :insert (concat " " prev)))
                (setf (plover-formatter-state-last-had-space state) t))))
           ;; Mode commands {MODE:...}
           ((string-prefix-p "MODE:" body)
            (let ((mode-name (upcase (substring body 5))))
              (pcase mode-name
                ("CAPS" (setf (plover-formatter-state-mode state) 'caps))
                ("LOWER" (setf (plover-formatter-state-mode state) 'lower))
                ("TITLE" (setf (plover-formatter-state-mode state) 'title))
                ("CAMEL"
                 (setf (plover-formatter-state-mode state) 'camel)
                 (setf (plover-formatter-state-camel-first state) t))
                ("SNAKE" (setf (plover-formatter-state-mode state) 'snake))
                ("RESET"
                 (setf (plover-formatter-state-mode state) nil)
                 (setf (plover-formatter-state-camel-first state) nil)))))
           ;; Glue {&text}
           ((string-prefix-p "&" body)
            (let ((txt (substring body 1)))
              (setq step (plover-formatter--emit-word state txt nil nil t nil))))
           ;; Carry capitalize {~|text}
           ((string-prefix-p "~|" body)
            (let* ((saved-case (plover-formatter-state-next-case state))
                   (txt (substring body 2))
                   (att-l (string-prefix-p "^" txt))
                   (att-r (string-suffix-p "^" txt))
                   (clean (string-trim txt "\\^" "\\^")))
              (setf (plover-formatter-state-next-case state) nil)
              (setq step (plover-formatter--emit-word state clean att-l att-r nil nil))
              (setf (plover-formatter-state-next-case state) saved-case)))
           ;; Special key combos {#Return}, {#Tab}, {#space}, {#BackSpace}, arrows, Delete
           ((string-prefix-p "#" body)
            (let ((key (downcase (substring body 1))))
              (pcase key
                ((or "return" "enter")
                 (setq step (list :backspaces 0 :insert "\n"))
                 (setf (plover-formatter-state-next-attach state) t)
                 (setf (plover-formatter-state-last-word state) ""))
                ("tab"
                 (setq step (list :backspaces 0 :insert "\t"))
                 (setf (plover-formatter-state-next-attach state) t)
                 (setf (plover-formatter-state-last-word state) ""))
                ("space"
                 (setq step (list :backspaces 0 :insert " "))
                 (setf (plover-formatter-state-next-attach state) t)
                 (setf (plover-formatter-state-last-word state) ""))
                ("backspace"
                 (setq step (list :backspaces 1 :insert "")))
                ((or "left" "right" "up" "down" "delete")
                 (setq step (list :backspaces 0 :insert "" :command (intern (concat "key-" key))))))))
           ;; Plover system commands {PLOVER:...}
           ((string-prefix-p "PLOVER:" body)
            (let ((cmd (upcase (substring body 7))))
              (setq step (list :backspaces 0 :insert "" :plover-command cmd))))
           ;; Attach {^}, {^text}, {text^}, {^text^}
           ((or (string-prefix-p "^" body) (string-suffix-p "^" body))
            (if (equal body "^")
                (setf (plover-formatter-state-next-attach state) t)
              (let* ((att-l (string-prefix-p "^" body))
                     (att-r (string-suffix-p "^" body))
                     (inner (substring body
                                       (if att-l 1 0)
                                       (if att-r (1- (length body)) (length body)))))
                (setq step (plover-formatter--emit-word
                            state inner att-l att-r nil orthography-fn)))))
           ;; Fallback: literal text inside braces
           (t
            (setq step (plover-formatter--emit-word state body nil nil nil orthography-fn))))))
        (setq acc (plover-formatter--combine-diffs acc step))))
    acc))

(provide 'plover-formatter)
;;; plover-formatter.el ends here
