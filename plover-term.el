;;; plover-term.el --- Terminal emulator integration for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Modeled on Emacs-Hangul-IM-Ext's `hangul-input-ext-term.el'.
;; Provides `plover-term-mode', a buffer-local minor mode that intercepts
;; printable ASCII keys in terminal emulators (term, ansi-term, vterm,
;; vtermrs, eat), collects steno chords with a preedit overlay, and sends
;; backspaces + translated UTF-8 strings directly to the terminal process.

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)
(require 'plover-translator)
(require 'plover-input)

(defvar-local plover-term--overlay nil
  "Preedit overlay displaying the active steno chord in terminal buffers.")

(defvar-local plover-term--session nil
  "Buffer-local `plover-session' for `plover-term-mode'.")

(defun plover-term--backend ()
  "Detect the active terminal emulator backend in the current buffer."
  (cond
   ((derived-mode-p 'vtermrs-mode) 'vtermrs)
   ((derived-mode-p 'vterm-mode) 'vterm)
   ((derived-mode-p 'eat-mode) 'eat)
   ((derived-mode-p 'term-mode) 'term)
   (t 'generic)))

(defun plover-term--grid-backend-p (backend)
  "Return non-nil if BACKEND uses a fixed-size character grid."
  (memq backend '(vterm vtermrs eat)))

(declare-function term-send-raw-string "term")
(declare-function vterm-send-string "vterm")
(declare-function vterm-send-backspace "vterm")
(declare-function vtermrs-send-string "vtermrs")
(declare-function eat-term-send-string "eat")

(defun plover-term--send (backspaces text)
  "Send BACKSPACES and TEXT to the active terminal backend."
  (let ((backend (plover-term--backend))
        (bs-str (make-string backspaces ?\x7f)))
    (pcase backend
      ('vterm
       (dotimes (_ backspaces)
         (when (fboundp 'vterm-send-backspace)
           (vterm-send-backspace)))
       (when (and (> (length text) 0) (fboundp 'vterm-send-string))
         (vterm-send-string text)))
      ('vtermrs
       (when (fboundp 'vtermrs-send-string)
         (when (> backspaces 0) (vtermrs-send-string bs-str))
         (when (> (length text) 0) (vtermrs-send-string text))))
      ('eat
       (when (and (boundp 'eat-terminal) (fboundp 'eat-term-send-string))
         (when (> backspaces 0) (eat-term-send-string eat-terminal bs-str))
         (when (> (length text) 0) (eat-term-send-string eat-terminal text))))
      ('term
       (when (fboundp 'term-send-raw-string)
         (when (> backspaces 0) (term-send-raw-string bs-str))
         (when (> (length text) 0) (term-send-raw-string text))))
      (_
       (when (> backspaces 0)
         (delete-char (- (min backspaces (- (point) (point-min))))))
       (when (> (length text) 0)
         (insert text))))))

(defun plover-term--make-overlay ()
  "Create a terminal preedit overlay when `plover-show-preedit-overlay' is on."
  (when plover-show-preedit-overlay
    (let* ((backend (plover-term--backend))
           (pt (point))
           (ov (if (and (plover-term--grid-backend-p backend) (< pt (point-max)))
                   (make-overlay pt (1+ pt))
                 (make-overlay pt pt))))
      (setq plover-term--overlay ov)
      ov)))

(defun plover-term--delete-overlay ()
  "Remove active terminal preedit overlay if present."
  (when (overlayp plover-term--overlay)
    (delete-overlay plover-term--overlay)
    (setq plover-term--overlay nil)))

(defun plover-term--ensure-session ()
  "Return or initialize the buffer-local terminal `plover-session'."
  (plover-dict-load-downloaded plover-current-layout-name)
  (let ((sys (plover-get-layout plover-current-layout-name))
        (extras (plover-dict-get-extra-for-layout plover-current-layout-name)))
    (if (and plover-term--session
             (equal (plover-system-name (plover-session-system plover-term--session))
                    plover-current-layout-name))
        plover-term--session
      (setq plover-term--session (plover-session-create sys extras)))))

(defun plover-term-self-insert ()
  "Intercept a key in `plover-term-mode' and translate as a Plover steno chord."
  (interactive)
  (let* ((key last-command-event)
         (session (plover-term--ensure-session))
         (sys (plover-session-system session)))
    (if (not (plover-input--steno-key-p sys key))
        (plover-term--send 0 (char-to-string key))
      (let ((ov (plover-term--make-overlay)))
        (unwind-protect
            (let ((chord (plover-input--collect-chord sys key ov)))
              (plover-term--delete-overlay)
              (when chord
                (plover-session-feed-qwerty session chord #'plover-term--send)))
          (plover-term--delete-overlay))))))

(defvar plover-term-mode)

(defun plover-term-toggle ()
  "Toggle `plover-term-mode' in the current terminal buffer."
  (interactive)
  (plover-term-mode (if plover-term-mode -1 1)))

(defvar plover-term-mode-map
  (let ((map (make-sparse-keymap)))
    (cl-loop for ch from 33 to 126 do
             (define-key map (vector ch) #'plover-term-self-insert))
    (define-key map (kbd "C-\\") #'plover-term-toggle)
    (define-key map (kbd "S-SPC") #'plover-term-toggle)
    map)
  "Keymap for `plover-term-mode' intercepting printable ASCII keys.")

;;;###autoload
(define-minor-mode plover-term-mode
  "Minor mode enabling Plover stenography inside Emacs terminal emulators."
  :lighter " Plover-Term"
  :keymap plover-term-mode-map
  (if plover-term-mode
      (progn
        (plover-term--ensure-session)
        (message "Plover terminal mode ON [%s]" plover-current-layout-name))
    (plover-term--delete-overlay)
    (message "Plover terminal mode OFF")))

;; Bind C-\ and S-SPC in common Emacs terminal emulators when loaded
(with-eval-after-load 'term
  (when (boundp 'term-raw-map)
    (define-key term-raw-map (kbd "C-\\") #'plover-term-toggle)
    (define-key term-raw-map (kbd "S-SPC") #'plover-term-toggle)))

(with-eval-after-load 'vterm
  (when (boundp 'vterm-mode-map)
    (define-key vterm-mode-map (kbd "C-\\") #'plover-term-toggle)
    (define-key vterm-mode-map (kbd "S-SPC") #'plover-term-toggle)))

(with-eval-after-load 'eat
  (when (boundp 'eat-semi-char-mode-map)
    (define-key eat-semi-char-mode-map (kbd "C-\\") #'plover-term-toggle)
    (define-key eat-semi-char-mode-map (kbd "S-SPC") #'plover-term-toggle))
  (when (boundp 'eat-char-mode-map)
    (define-key eat-char-mode-map (kbd "C-\\") #'plover-term-toggle)
    (define-key eat-char-mode-map (kbd "S-SPC") #'plover-term-toggle)))

(provide 'plover-term)
;;; plover-term.el ends here
