;;; plover-stroke.el --- Steno system & stroke normalization for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover's Steno System definition and Stroke normalization:
;; - Canonical steno key ordering and RTFCRE formatting
;; - Implicit hyphen handling
;; - Number bar (#) conversion to digits
;; - Undo stroke (*) detection
;; - Bidirectional QWERTY <-> Steno key mapping

;;; Code:

(require 'cl-lib)

(cl-defstruct plover-system
  "Definition of a stenography layout/system."
  (name "" :type string)
  (language "" :type string)
  (description "" :type string)
  (keys nil :type list)
  (implicit-hyphen-keys nil :type list)
  (number-key "#" :type (or null string))
  (numbers nil :type list)
  (undo-stroke "*" :type string)
  (suffix-keys nil :type list)
  (qwerty-keymap nil :type list)
  (space-placement 'before :type symbol)
  (orthography-fn nil)
  (compose-fn nil)
  (default-entries nil :type list)
  (key-index-cache nil)
  (qwerty-cache nil))

(defun plover-stroke--ensure-caches (sys)
  "Lazily build O(1) lookup hash tables on SYS."
  (unless (plover-system-key-index-cache sys)
    (let ((ktbl (make-hash-table :test 'equal))
          (idx 0))
      (dolist (k (plover-system-keys sys))
        (puthash k idx ktbl)
        (setq idx (1+ idx)))
      (setf (plover-system-key-index-cache sys) ktbl)))
  (unless (plover-system-qwerty-cache sys)
    (let ((qtbl (make-hash-table :test 'eql)))
      (dolist (pair (plover-system-qwerty-keymap sys))
        (puthash (car pair) (cdr pair) qtbl))
      (setf (plover-system-qwerty-cache sys) qtbl))))

(defun plover-stroke--key-index (sys key)
  "Return canonical index of steno KEY in SYS in O(1), or nil if unknown."
  (plover-stroke--ensure-caches sys)
  (gethash key (plover-system-key-index-cache sys)))

(defun plover-stroke--resolve-key (sys raw-key)
  "Resolve RAW-KEY against SYS keys in O(1) (accepting bare or hyphenated)."
  (plover-stroke--ensure-caches sys)
  (let ((ktbl (plover-system-key-index-cache sys)))
    (cond
     ((gethash raw-key ktbl) raw-key)
     ((gethash (concat raw-key "-") ktbl) (concat raw-key "-"))
     ((gethash (concat "-" raw-key) ktbl) (concat "-" raw-key))
     (t nil))))

(defun plover-stroke--right-key-p (key)
  "Return non-nil if steno KEY is a right-hand key (starts with hyphen)."
  (and (> (length key) 1)
       (eq (aref key 0) ?-)))

(defun plover-stroke--left-key-p (key)
  "Return non-nil if steno KEY is a left-hand key (ends with hyphen)."
  (and (> (length key) 1)
       (eq (aref key (1- (length key))) ?-)))

(defun plover-stroke--strip-hyphen (key)
  "Strip leading or trailing hyphen from steno KEY."
  (cond
   ((equal key "-") "-")
   ((plover-stroke--right-key-p key) (substring key 1))
   ((plover-stroke--left-key-p key) (substring key 0 (1- (length key))))
   (t key)))

(defun plover-stroke--digit-key-p (key)
  "Return non-nil if stripped KEY consists only of ASCII digits."
  (string-match-p "\\`[0-9]+\\'" (plover-stroke--strip-hyphen key)))

(defun plover-stroke-normalize (sys steno-keys)
  "Normalize STENO-KEYS (list of strings) into canonical RTFCRE string for SYS."
  (let* ((resolved (delq nil (mapcar (lambda (k) (plover-stroke--resolve-key sys k))
                                     steno-keys)))
         (unique (cl-remove-duplicates resolved :test #'equal))
         (sorted (sort unique
                       (lambda (a b)
                         (< (or (plover-stroke--key-index sys a) 9999)
                            (or (plover-stroke--key-index sys b) 9999)))))
         (num-key (plover-system-number-key sys))
         (numbers (plover-system-numbers sys))
         (has-num (and num-key (member num-key sorted)))
         (converted nil)
         (any-digit nil))
    (if (null sorted)
        ""
      ;; Handle number-bar conversion
      (if has-num
          (let ((rest (remove num-key sorted)))
            (dolist (k rest)
              (let ((mapped (cdr (assoc k numbers))))
                (if mapped
                    (progn
                      (setq any-digit t)
                      (push mapped converted))
                  (push k converted))))
            (setq converted (nreverse converted))
            (unless any-digit
              (setq converted sorted)))
        (setq converted sorted))
      ;; Format with or without explicit hyphen
      (let* ((implicit-keys (plover-system-implicit-hyphen-keys sys))
             (has-implicit (cl-some (lambda (k) (member k implicit-keys)) converted))
             (all-digits (and any-digit
                              (cl-every #'plover-stroke--digit-key-p converted)))
             (out ""))
        (cond
         ((or has-implicit all-digits)
          (mapconcat #'plover-stroke--strip-hyphen converted ""))
         (t
          (let ((hyphen-inserted nil))
            (dolist (k converted)
              (when (and (not hyphen-inserted)
                         (plover-stroke--right-key-p k))
                (setq out (concat out "-"))
                (setq hyphen-inserted t))
              (setq out (concat out (plover-stroke--strip-hyphen k))))
            out)))))))

(defun plover-stroke-from-qwerty (sys chars)
  "Convert a list of QWERTY character codes CHARS into canonical RTFCRE stroke."
  (plover-stroke--ensure-caches sys)
  (let ((qtbl (plover-system-qwerty-cache sys))
        (steno-keys nil))
    (dolist (ch chars)
      (let ((val (or (gethash ch qtbl) (gethash (downcase ch) qtbl))))
        (when (stringp val)
          (push val steno-keys))))
    (plover-stroke-normalize sys (nreverse steno-keys))))

(defun plover-stroke-parse-rtfcre (sys stroke)
  "Parse canonical RTFCRE STROKE string back into ordered steno key list for SYS."
  (let* ((keys (plover-system-keys sys))
         (numbers (plover-system-numbers sys))
         (num-key (plover-system-number-key sys))
         (rev-numbers (mapcar (lambda (pair)
                                (cons (plover-stroke--strip-hyphen (cdr pair))
                                      (car pair)))
                              numbers))
         (pos 0)
         (len (length stroke))
         (in-right nil)
         (has-digit nil)
         (result nil)
         (key-cursor 0)
         (num-keys (length keys)))
    (while (< pos len)
      (let ((ch (substring stroke pos (1+ pos))))
        (cond
         ((equal ch "-")
          (setq in-right t)
          (setq pos (1+ pos)))
         ((and num-key (assoc ch rev-numbers))
          (setq has-digit t)
          (let* ((orig (cdr (assoc ch rev-numbers)))
                 (idx (plover-stroke--key-index sys orig)))
            (push orig result)
            (when idx (setq key-cursor (1+ idx))))
          (setq pos (1+ pos)))
         (t
          ;; Advance through system keys in canonical order to match ch
          (let ((matched nil)
                (i key-cursor))
            (while (and (< i num-keys) (not matched))
              (let* ((k (nth i keys))
                     (bare (plover-stroke--strip-hyphen k)))
                (when (and (equal bare ch)
                           (or (not in-right)
                               (plover-stroke--right-key-p k)
                               (equal k "*")))
                  (push k result)
                  (when (plover-stroke--right-key-p k)
                    (setq in-right t))
                  (setq key-cursor (1+ i))
                  (setq matched t)))
              (setq i (1+ i)))
            (setq pos (1+ pos)))))))
    (when (and has-digit num-key)
      (push num-key result))
    (nreverse result)))

(defun plover-stroke-to-qwerty (sys stroke)
  "Return a list of QWERTY character codes that produce STROKE in SYS."
  (let* ((steno-keys (plover-stroke-parse-rtfcre sys stroke))
         (keymap (plover-system-qwerty-keymap sys))
         (chars nil))
    (dolist (sk steno-keys)
      (let ((pair (cl-find-if (lambda (entry) (equal (cdr entry) sk)) keymap)))
        (when pair
          (push (car pair) chars))))
    (nreverse chars)))

(defun plover-stroke-undo-p (sys stroke)
  "Return non-nil if STROKE is the undo stroke in SYS."
  (equal stroke (plover-system-undo-stroke sys)))

(provide 'plover-stroke)
;;; plover-stroke.el ends here
