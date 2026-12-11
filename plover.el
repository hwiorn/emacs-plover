;;; plover.el --- Pure Emacs Lisp Plover stenography engine -*- lexical-binding: t; -*-

;; Author: emacs-plover contributors
;; Version: 0.1.0
;; Package-Requires: ((emacs "28.1"))
;; Keywords: i18n, stenography, plover, input-method
;; URL: https://github.com/opensteno/plover

;;; Commentary:
;; Pure Emacs Lisp implementation of Plover stenography — no external
;; Plover daemon or Python process required.
;;
;; Features:
;; - Full Plover core engine (stroke normalization, RTFCRE, number bar,
;;   undo *, greedy multi-stroke replacement, meta formatting, orthography)
;; - Ahnmatae-inspired simultaneous chording & Arpeggiate mode
;; - Terminal emulator support (term, ansi-term, vterm, vtermrs, eat)
;; - Plover JSON user dictionary stack & interactive manager (`plover-dict-manage')
;; - 12 multilingual steno layouts (`plover-set-layout')
;; - Automated & interactive multilingual layout tester (`plover-tester-run-all',
;;   `plover-tester-interactive')

;;; Code:

(defgroup plover nil
  "Pure Emacs Lisp Plover stenography engine."
  :group 'leim
  :prefix "plover-")

(require 'plover-stroke)
(require 'plover-orthography)
(require 'plover-formatter)
(require 'plover-dict)
(require 'plover-tape)
(require 'plover-translator)
(require 'plover-layouts)
(require 'plover-input)
(require 'plover-term)
(require 'plover-tester)

;;;###autoload
(defun plover-activate ()
  "Activate the `plover-steno' input method in the current buffer."
  (interactive)
  (set-input-method "plover-steno"))

(provide 'plover)
;;; plover.el ends here
