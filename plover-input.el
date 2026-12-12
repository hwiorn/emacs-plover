;;; plover-input.el --- Emacs input method & chording loop for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements the Emacs input method ("plover-steno") using `register-input-method'
;; and `input-method-function', modeled on Emacs-Hangul-IM-Ext:
;; - Ahnmatae-style simultaneous chording window (`plover-chording-delay' + `sit-for')
;; - Optional Arpeggiate mode (Space commits chord) for non-NKRO keyboards
;; - Live Quail preedit overlay showing the current steno chord
;; - Evil-mode compatibility (insert/replace/emacs states only)

;;; Code:

(require 'cl-lib)
(require 'quail)
(require 'plover-stroke)
(require 'plover-dict)
(require 'plover-translator)
(require 'plover-layouts)

(defgroup plover-input nil
  "Input method settings for emacs-plover."
  :group 'plover)

(defcustom plover-chording-delay 0.08
  "Simultaneous chording window in seconds (inspired by Ahnmatae Moachigi)."
  :type 'number
  :group 'plover-input)

(defcustom plover-arpeggiate-mode nil
  "When non-nil, accumulate steno keys until Space is pressed.
Useful on non-NKRO laptop keyboards."
  :type 'boolean
  :group 'plover-input)

(defcustom plover-show-preedit-overlay nil
  "When non-nil, show inline `[STROKE]' overlay at point while chording.
Disabled by default so normal typing stays clean; use `plover-show-display'
or `plover-toggle-display' to view strokes and logs in `*Plover Tape*'."
  :type 'boolean
  :group 'plover-input)

(defvar-local plover-active-session nil
  "Buffer-local active `plover-session'.")

(defvar plover-input--evil-bypass-states '(normal visual motion operator)
  "Evil states where Plover steno input passes through untranslated.")

(defun plover-ensure-session ()
  "Return the buffer-local `plover-session', refreshing if layout changed."
  (plover-dict-load-downloaded plover-current-layout-name)
  (let* ((sys (plover-get-layout plover-current-layout-name))
         (extras (plover-dict-get-extra-for-layout plover-current-layout-name)))
    (if (and plover-active-session
             (equal (plover-system-name (plover-session-system plover-active-session))
                    plover-current-layout-name))
        plover-active-session
      (setq plover-active-session (plover-session-create sys extras)))))

(defun plover-refresh-active-session ()
  "Rebuild buffer-local `plover-active-session' in all buffers using Plover."
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (when plover-active-session
        (let ((sys (plover-get-layout plover-current-layout-name))
              (extras (plover-dict-get-extra-for-layout plover-current-layout-name)))
          (setq plover-active-session (plover-session-create sys extras)))))))

(defun plover-toggle-arpeggiate-mode ()
  "Toggle Arpeggiate mode (Space-terminated chording for non-NKRO keyboards)."
  (interactive)
  (setq plover-arpeggiate-mode (not plover-arpeggiate-mode))
  (message "Plover arpeggiate mode: %s" (if plover-arpeggiate-mode "ON" "OFF")))

(defun plover-toggle-preedit-overlay ()
  "Toggle inline `[STROKE]' preedit overlay at point during chording."
  (interactive)
  (setq plover-show-preedit-overlay (not plover-show-preedit-overlay))
  (message "Plover inline preedit overlay: %s"
           (if plover-show-preedit-overlay "ON" "OFF")))

(defun plover-input--evil-passthrough-p ()
  "Return non-nil if Evil is active in a non-inserting state."
  (and (bound-and-true-p evil-local-mode)
       (boundp 'evil-state)
       (memq evil-state plover-input--evil-bypass-states)))

(defun plover-input--steno-key-p (sys ch)
  "Return non-nil if character CH is mapped to a steno key in SYS."
  (and (characterp ch)
       (let* ((km (plover-system-qwerty-keymap sys))
              (entry (or (assoc ch km) (assoc (downcase ch) km))))
         (stringp (cdr entry)))))

(defun plover-input--arpeggiate-key-p (sys ch)
  "Return non-nil if character CH is the arpeggiate commit key in SYS."
  (and (characterp ch)
       (eq (cdr (assoc ch (plover-system-qwerty-keymap sys))) 'arpeggiate)))

(defun plover-input--update-overlay (ov sys chars)
  "Update live chord display in `*Plover Tape*' and optional inline overlay OV."
  (plover-tape-update-live-chord sys chars)
  (when (and plover-show-preedit-overlay (overlayp ov))
    (let* ((stroke (plover-stroke-from-qwerty sys chars))
           (label (propertize (format "[%s]" stroke)
                              'face '(:underline t :weight bold))))
      (if (> (overlay-end ov) (overlay-start ov))
          (overlay-put ov 'display label)
        (overlay-put ov 'after-string label)))))

(defun plover-input--collect-chord (sys first-key &optional overlay)
  "Collect a simultaneous (or arpeggiated) steno chord starting with FIRST-KEY.
Returns list of QWERTY character codes."
  (let ((keys (list first-key))
        (done nil))
    (plover-input--update-overlay overlay sys keys)
    (if plover-arpeggiate-mode
        ;; Arpeggiate mode: collect until Space (commit) or Escape (cancel)
        (while (not done)
          (let ((ev (read-event)))
            (cond
             ((eq ev ?\e)
              (setq keys nil done t))
             ((memq ev '(backspace ?\d ?\b))
              (setq keys (butlast keys))
              (if (null keys)
                  (setq done t)
                (plover-input--update-overlay overlay sys keys)))
             ((plover-input--arpeggiate-key-p sys ev)
              (setq done t))
             ((plover-input--steno-key-p sys ev)
              (unless (memq ev keys)
                (setq keys (append keys (list ev))))
              (plover-input--update-overlay overlay sys keys))
             (t
              (push ev unread-command-events)
              (setq done t)))))
      ;; Simultaneous chording mode (Ahnmatae-style sit-for window)
      (while (and (not done)
                  (not (sit-for plover-chording-delay)))
        (let ((ev (read-event)))
          (cond
           ((memq ev '(backspace ?\d ?\b))
            (setq keys (butlast keys))
            (if (null keys)
                (setq done t)
              (plover-input--update-overlay overlay sys keys)))
           ((plover-input--steno-key-p sys ev)
            (unless (memq ev keys)
              (setq keys (append keys (list ev))))
            (plover-input--update-overlay overlay sys keys))
           (t
            (push ev unread-command-events)
            (setq done t))))))
    keys))

(defun plover-input-method-function (key)
  "Emacs `input-method-function' for `plover-steno'."
  (if (or buffer-read-only
          plover-suspended
          overriding-terminal-local-map
          overriding-local-map
          (plover-input--evil-passthrough-p)
          (not (characterp key)))
      (list key)
    (let* ((session (plover-ensure-session))
           (sys (plover-session-system session)))
      (if (not (plover-input--steno-key-p sys key))
          (list key)
        (let ((ov (when plover-show-preedit-overlay
                    (make-overlay (point) (point)))))
          (unwind-protect
              (let ((chord (plover-input--collect-chord sys key ov)))
                (when (overlayp ov)
                  (delete-overlay ov)
                  (setq ov nil))
                (plover-tape-update-live-chord sys nil)
                (when chord
                  (plover-session-feed-qwerty session chord))
                nil)
            (when (overlayp ov)
              (delete-overlay ov))))))))

(defun plover-input-method-inactivate ()
  "Clean up when `plover-steno' input method is deactivated."
  (setq input-method-function nil))

(defun plover-input-method-activate (_input-method)
  "Activate `plover-steno' input method in the current buffer."
  (setq-local input-method-function #'plover-input-method-function)
  (setq-local deactivate-current-input-method-function #'plover-input-method-inactivate)
  (plover-ensure-session))

(register-input-method
 "plover-steno"
 "Multilingual"
 #'plover-input-method-activate
 "STN"
 "Emacs-Plover stenography input method (multilingual, chording & arpeggiate).")

(provide 'plover-input)
;;; plover-input.el ends here
