;;; plover-tape.el --- Real-time Plover Paper Tape buffer for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover's iconic Paper Tape (`*Plover Tape*'), displaying every
;; steno stroke aligned to the active layout's key columns alongside its
;; resulting translation.

;;; Code:

(require 'cl-lib)
(require 'plover-stroke)

(defcustom plover-tape-max-lines 500
  "Maximum number of stroke lines kept in `*Plover Tape*' to prevent slowdown."
  :type 'integer
  :group 'plover)

(defvar plover-tape-buffer-name "*Plover Tape*"
  "Name of the buffer used by `plover-tape-mode'.")

(defvar plover-tape-enabled nil
  "When non-nil, record every translated stroke to `*Plover Tape*'.")

(defun plover-tape--trim-buffer ()
  "Trim oldest stroke lines in current tape buffer beyond `plover-tape-max-lines'."
  (let ((total (count-lines (point-min) (point-max)))
        (limit (+ plover-tape-max-lines 2))) ; 2 header lines
    (when (> total limit)
      (save-excursion
        (goto-char (point-min))
        (forward-line 2)
        (let ((start (point)))
          (forward-line (- total limit))
          (delete-region start (point)))))))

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
  "Append a paper-tape line for SYS, STROKE, and TRANSLATION if tape is enabled."
  (when plover-tape-enabled
    (let ((buf (get-buffer-create plover-tape-buffer-name))
          (line (plover-tape-format-line sys stroke translation)))
      (with-current-buffer buf
        (let ((inhibit-read-only t))
          (goto-char (point-max))
          (when (= (point-min) (point-max))
            (insert (mapconcat #'plover-stroke--strip-hyphen (plover-system-keys sys) "")
                    "  | Stroke         -> Translation\n")
            (insert (make-string (+ (length (plover-system-keys sys)) 36) ?-) "\n"))
          (insert line "\n")
          (plover-tape--trim-buffer))))))

;;;###autoload
(define-minor-mode plover-tape-mode
  "Global minor mode that logs live Plover strokes to `*Plover Tape*'."
  :global t
  :group 'plover
  :lighter " Plover-Tape"
  (setq plover-tape-enabled plover-tape-mode)
  (when plover-tape-mode
    (let ((buf (get-buffer-create plover-tape-buffer-name)))
      (with-current-buffer buf
        (special-mode))
      (display-buffer buf))))

(defun plover-tape-clear ()
  "Clear the `*Plover Tape*' buffer."
  (interactive)
  (when-let* ((buf (get-buffer plover-tape-buffer-name)))
    (with-current-buffer buf
      (let ((inhibit-read-only t))
        (erase-buffer)))))

(provide 'plover-tape)
;;; plover-tape.el ends here
