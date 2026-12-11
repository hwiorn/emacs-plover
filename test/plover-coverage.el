;;; plover-coverage.el --- Function coverage runner for emacs-plover ERT suite -*- lexical-binding: t; -*-

;;; Commentary:
;; Instruments all functions defined in plover*.el via `advice-add', runs the
;; full ERT test suite, and reports per-file and total function coverage.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'plover)

(defconst plover-coverage--files
  '("plover-stroke.el"
    "plover-orthography.el"
    "plover-formatter.el"
    "plover-dict.el"
    "plover-tape.el"
    "plover-translator.el"
    "plover-layouts.el"
    "plover-input.el"
    "plover-term.el"
    "plover-tester.el"
    "plover.el"))

(defun plover-coverage--collect-defuns (file)
  "Collect all top-level `defun' and `cl-defun' symbols from FILE."
  (let ((syms nil))
    (with-temp-buffer
      (insert-file-contents file)
      (goto-char (point-min))
      (while (re-search-forward "^(\\(?:cl-\\)?defun \\([^ \t\n]+\\)" nil t)
        (push (intern (match-string 1)) syms)))
    (nreverse syms)))

(defun plover-coverage-run ()
  "Run ERT suite with function-call coverage instrumentation and report."
  (let* ((root (file-name-directory (locate-library "plover")))
         (hit-table (make-hash-table :test 'eq))
         (file-syms nil)
         (all-syms nil))
    (dolist (fname plover-coverage--files)
      (let* ((path (expand-file-name fname root))
             (syms (plover-coverage--collect-defuns path)))
        (push (cons fname syms) file-syms)
        (dolist (sym syms)
          (when (fboundp sym)
            (push sym all-syms)
            (advice-add sym :before
                        (lambda (&rest _) (puthash sym t hit-table))
                        '((name . plover-coverage-probe)))))))
    (setq file-syms (nreverse file-syms))
    ;; Load and run ERT tests
    (require 'plover-test)
    (let* ((stats (ert-run-tests-batch t))
           (total 0)
           (covered 0))
      ;; Clean up probes
      (dolist (sym all-syms)
        (advice-remove sym 'plover-coverage-probe))
      (princ "\n=== Emacs-Plover ERT Function Coverage Report ===\n")
      (dolist (entry file-syms)
        (let* ((fname (car entry))
               (syms (cdr entry))
               (f-total (length syms))
               (f-hit (cl-count-if (lambda (s) (gethash s hit-table)) syms))
               (f-miss (cl-remove-if (lambda (s) (gethash s hit-table)) syms))
               (pct (if (> f-total 0) (* 100.0 (/ (float f-hit) f-total)) 100.0)))
          (setq total (+ total f-total))
          (setq covered (+ covered f-hit))
          (princ (format "  %-22s : %2d/%2d (%5.1f%%)%s\n"
                         fname f-hit f-total pct
                         (if f-miss (format "  missed: %S" f-miss) "")))))
      (let ((overall (if (> total 0) (* 100.0 (/ (float covered) total)) 100.0)))
        (princ (format "  ------------------------------------------------\n"))
        (princ (format "  TOTAL                  : %2d/%2d (%5.1f%%)\n\n"
                       covered total overall))
        (kill-emacs (if (and (= (ert-stats-completed-unexpected stats) 0)
                             (>= overall 85.0))
                        0
                      1))))))

(provide 'plover-coverage)
;;; plover-coverage.el ends here
