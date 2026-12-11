;;; plover-orthography.el --- Orthography suffix rules for emacs-plover -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover's English orthography suffix joining rules
;; (ported from opensteno/plover english_stenotype.py ORTHOGRAPHY_RULES).

;;; Code:

(defconst plover-orthography-english-rules
  '(
    ;; == +ly ==
    ;; artistic + ly -> artistically
    ("\\(.*[aeiou]c\\) \\^ ly\\'" . "\\1ally")
    ;; humble + ly -> humbly
    ("\\(.*[^aeiou]l\\)e \\^ ly\\'" . "\\1y")
    ;; happy + ly -> happily
    ("\\(.*[^aeiou]\\)y \\^ ly\\'" . "\\1ily")

    ;; == +s ==
    ;; carry + s -> carries
    ("\\(.*[^aeiou]\\)y \\^ s\\'" . "\\1ies")
    ;; box + s -> boxes, watch + s -> watches, dish + s -> dishes, bus + s -> buses
    ("\\(.*\\(?:s\\|sh\\|ch\\|x\\|z\\)\\) \\^ s\\'" . "\\1es")

    ;; == +ed ==
    ;; carry + ed -> carried
    ("\\(.*[^aeiou]\\)y \\^ ed\\'" . "\\1ied")
    ;; make + ed -> maked / love + ed -> loved
    ("\\(.*[^e]\\)e \\^ ed\\'" . "\\1ed")
    ;; free + ed -> freed
    ("\\(.*ee\\) \\^ ed\\'" . "\\1d")

    ;; == +ing ==
    ;; die + ing -> dying, lie + ing -> lying
    ("\\(.*\\)ie \\^ ing\\'" . "\\1ying")
    ;; make + ing -> making (silent e dropped, except ee/ye/oe)
    ("\\(.*[^eoy]\\)e \\^ ing\\'" . "\\1ing")

    ;; == +er / +est ==
    ;; happy + er -> happier
    ("\\(.*[^aeiou]\\)y \\^ \\(er\\|est\\)\\'" . "\\1i\\2")
    ;; nice + er -> nicer
    ("\\(.*[^e]\\)e \\^ \\(er\\|est\\)\\'" . "\\1\\2")

    ;; == +able / +ible ==
    ("\\(.*[^ceg]\\)e \\^ able\\'" . "\\1able")
    ("\\(.*[^aeiou]\\)y \\^ able\\'" . "\\1iable")

    ;; == +ize / +ise ==
    ("\\(.*[^aeiou]\\)y \\^ \\(ize\\|ise\\)\\'" . "\\1\\2")
    ("\\(.*\\)e \\^ \\(ize\\|ise\\)\\'" . "\\1\\2")

    ;; == +ness / +ment / +ful / +less ==
    ("\\(.*[^aeiou]\\)y \\^ \\(ness\\|ment\\|ful\\|less\\)\\'" . "\\1i\\2")
    )
  "List of (REGEX . REPLACEMENT) rules for English orthography suffix joining.")

(defun plover-orthography-add-suffix (word suffix &optional rules)
  "Join WORD and SUFFIX using orthography RULES (defaults to English rules)."
  (let ((combined (concat word " ^ " suffix))
        (rule-list (or rules plover-orthography-english-rules))
        (result nil))
    (let ((case-fold-search nil))
      (dolist (rule rule-list)
        (when (and (null result)
                   (string-match (car rule) combined))
          (setq result (replace-match (cdr rule) t nil combined)))))
    (or result (concat word suffix))))

(provide 'plover-orthography)
;;; plover-orthography.el ends here
