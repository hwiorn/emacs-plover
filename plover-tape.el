;;; plover-tape.el --- Plover display, Paper Tape & event log buffer -*- lexical-binding: t; -*-

;;; Commentary:
;; Provides the optional Plover Display & Log buffer (`*Plover Tape*') that
;; remains hidden during normal typing and can be opened or toggled via
;; `plover-show-display' / `plover-toggle-display' (or `plover-tape-mode').
;; Displays:
;; - Active layout & live steno chord / QWERTY key indicator
;; - Key-column aligned Paper Tape stroke log
;; - System events (background downloads, layout switches, conflicts)
;; Strictly bounded by `plover-tape-max-lines' to prevent slowdown.

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)

(defcustom plover-tape-max-lines 500
  "Maximum number of log lines kept in `*Plover Tape*' to prevent slowdown."
  :type 'integer
  :group 'plover)

(defvar plover-tape-buffer-name "*Plover Tape*"
  "Name of the buffer used for Plover display and logs.")

(defvar plover-tape-enabled nil
  "When non-nil, record strokes and events to `*Plover Tape*'.")

(defvar plover-tape--last-chord ""
  "Most recent live chord preview string for `*Plover Tape*'.")

(defvar plover-tape--last-qwerty ""
  "Most recent QWERTY chord characters for `*Plover Tape*'.")

(defun plover-tape--ensure-header (sys)
  "Insert header into current tape buffer if empty using SYS."
  (when (= (point-min) (point-max))
    (insert (format "=== Plover Display & Log [%s] ===\n"
                    (if sys (plover-system-name sys) "active")))
    (insert "Live Chord: (idle)\n")
    (when sys
      (insert (mapconcat #'plover-stroke--strip-hyphen (plover-system-keys sys) "")
              "  | Stroke         -> Translation\n"))
    (insert (make-string 64 ?-) "\n")))

(defun plover-tape--trim-buffer ()
  "Trim oldest log lines in current tape buffer beyond `plover-tape-max-lines'."
  (let ((total (count-lines (point-min) (point-max)))
        (limit (+ plover-tape-max-lines 4))) ; 4 header lines
    (when (> total limit)
      (save-excursion
        (goto-char (point-min))
        (forward-line 4)
        (let ((start (point)))
          (forward-line (- total limit))
          (delete-region start (point)))))))

(defun plover-tape-update-live-chord (sys chars)
  "Update the live chord status line in `*Plover Tape*' when display is active."
  (when plover-tape-enabled
    (let* ((stroke (if chars (plover-stroke-from-qwerty sys chars) ""))
           (qstr (if chars (apply #'string chars) ""))
           (buf (get-buffer plover-tape-buffer-name)))
      (setq plover-tape--last-chord stroke
            plover-tape--last-qwerty qstr)
      (when (buffer-live-p buf)
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (plover-tape--ensure-header sys)
            (save-excursion
              (goto-char (point-min))
              (forward-line 1)
              (delete-region (line-beginning-position) (line-end-position))
              (insert (if (string-empty-p stroke)
                          "Live Chord: (idle)"
                        (format "Live Chord: [%s]  (QWERTY: %s)" stroke qstr))))))))))

(defun plover-tape-format-line (sys stroke translation)
  "Format a single paper-tape line for STROKE and TRANSLATION in SYS."
  (let* ((keys (plover-system-keys sys))
         (active (plover-stroke-parse-rtfcre sys stroke))
         (cols (mapconcat
                (lambda (k)
                  (if (member k active)
                      (plover-stroke--strip-hyphen k)
                    " "))
                keys
                "")))
    (format "%s  | %-14s -> %s" cols stroke (or translation ""))))

(defun plover-tape-record (sys stroke translation)
  "Append a paper-tape line for SYS, STROKE, and TRANSLATION if display is active."
  (when plover-tape-enabled
    (let ((buf (get-buffer-create plover-tape-buffer-name))
          (line (plover-tape-format-line sys stroke translation)))
      (with-current-buffer buf
        (let ((inhibit-read-only t))
          (plover-tape--ensure-header sys)
          (goto-char (point-max))
          (insert line "\n")
          (plover-tape--trim-buffer))))))

(defun plover-log (fmt &rest args)
  "Append a timestamped event log line (FMT with ARGS) to `*Plover Tape*'."
  (when plover-tape-enabled
    (let ((buf (get-buffer-create plover-tape-buffer-name))
          (msg (apply #'format fmt args))
          (ts (format-time-string "%H:%M:%S")))
      (with-current-buffer buf
        (let ((inhibit-read-only t))
          (plover-tape--ensure-header nil)
          (goto-char (point-max))
          (insert (format "[%s] LOG: %s\n" ts msg))
          (plover-tape--trim-buffer))))))

;;;###autoload
(define-minor-mode plover-tape-mode
  "Global minor mode that shows the Plover Display & Log buffer (`*Plover Tape*')."
  :global t
  :group 'plover
  :lighter " Plover-Display"
  (setq plover-tape-enabled plover-tape-mode)
  (if plover-tape-mode
      (let ((buf (get-buffer-create plover-tape-buffer-name)))
        (with-current-buffer buf
          (unless (derived-mode-p 'special-mode)
            (special-mode)))
        (display-buffer buf))
    (when-let* ((buf (get-buffer plover-tape-buffer-name))
                (win (get-buffer-window buf)))
      (delete-window win))))

;;;###autoload
(defun plover-show-display ()
  "Enable and display the Plover Display & Log buffer (`*Plover Tape*')."
  (interactive)
  (plover-tape-mode 1))

;;;###autoload
(defun plover-toggle-display ()
  "Toggle visibility and logging of the Plover Display & Log buffer."
  (interactive)
  (plover-tape-mode (if plover-tape-mode -1 1)))

(defun plover-tape-clear ()
  "Clear the `*Plover Tape*' buffer."
  (interactive)
  (when-let* ((buf (get-buffer plover-tape-buffer-name)))
    (with-current-buffer buf
      (let ((inhibit-read-only t))
        (erase-buffer)))))

(provide 'plover-tape)
;;; plover-tape.el ends here
