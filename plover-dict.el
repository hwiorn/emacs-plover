;;; plover-dict.el --- Plover JSON dictionary, conflict detection & editor -*- lexical-binding: t; -*-

;;; Commentary:
;; Implements Plover-compatible JSON steno dictionaries and layered dictionary
;; stacks with:
;; - O(1) cached built-in dictionary loading from `dicts/<layout>.json'
;; - Priority ordering, reverse lookup, and cross-dictionary substring search
;; - Conflict detection & warnings on add/edit (`plover-dict-check-conflicts',
;;   `plover-dict-show-conflicts')
;; - In-place translation editing & stroke renaming (`plover-dict-edit')
;; - Interactive dictionary stack manager (`plover-dict-manage') and
;;   entry editor (`plover-dict-entries-mode')

;;; Code:

(require 'cl-lib)
(require 'json)
(require 'tabulated-list)
(require 'url)

(defgroup plover-dict nil
  "Dictionary management for emacs-plover."
  :group 'plover)

(defcustom plover-default-dictionary-directory
  (expand-file-name
   "dicts"
   (file-name-directory (or load-file-name buffer-file-name default-directory)))
  "Directory containing bundled default multilingual Plover JSON dictionaries."
  :type 'directory
  :group 'plover-dict)

(defcustom plover-user-dictionary-directory
  (expand-file-name "plover-dicts" user-emacs-directory)
  "Directory where emacs-plover stores per-layout user JSON dictionaries."
  :type 'directory
  :group 'plover-dict)

(defcustom plover-downloaded-dictionary-directory
  (expand-file-name "downloaded" plover-user-dictionary-directory)
  "Directory where downloaded official/community Plover JSON dictionaries live."
  :type 'directory
  :group 'plover-dict)

(defconst plover-dict-official-catalog
  '(("english-main"
     :layout "english-stenotype"
     :filename "plover-main.json"
     :priority 50
     :url "https://raw.githubusercontent.com/opensteno/plover/main/plover/assets/main.json"
     :description "Official Plover English main.json (~147k entries)")
    ("english-commands"
     :layout "english-stenotype"
     :filename "plover-commands.json"
     :priority 55
     :url "https://raw.githubusercontent.com/opensteno/plover/main/plover/assets/commands.json"
     :description "Official Plover commands.json (37 control commands)"))
  "Curated catalog of downloadable official Plover JSON dictionaries.")

(cl-defstruct plover-dict
  "A single Plover steno dictionary."
  (name "user" :type string)
  (path nil :type (or null string))
  (priority 50 :type integer)
  (enabled t :type boolean)
  (readonly nil :type boolean)
  (table (make-hash-table :test 'equal))
  (reverse (make-hash-table :test 'equal))
  (longest-key 1 :type integer))

(defvar plover-user-dictionaries (make-hash-table :test 'equal)
  "Hash table mapping layout name (or \"*\" for global) to list of `plover-dict'.")

(defvar plover-dict--builtin-cache (make-hash-table :test 'equal)
  "Cache mapping layout name to its loaded read-only built-in `plover-dict'.")

(defun plover-dict--outline-length (outline-str)
  "Return number of strokes in OUTLINE-STR (slash-separated)."
  (if (string-empty-p outline-str)
      0
    (1+ (cl-count ?/ outline-str))))

(defun plover-dict--rebuild-meta (dict)
  "Recompute reverse index and longest-key for DICT."
  (let ((rev (make-hash-table :test 'equal))
        (max-len 1))
    (maphash
     (lambda (outline trans)
       (let ((len (plover-dict--outline-length outline)))
         (when (> len max-len)
           (setq max-len len)))
       (push outline (gethash trans rev)))
     (plover-dict-table dict))
    (setf (plover-dict-reverse dict) rev)
    (setf (plover-dict-longest-key dict) max-len)))

(cl-defun plover-dict-create (&key (name "user") path (priority 50) (enabled t) readonly)
  "Create an empty `plover-dict'."
  (make-plover-dict
   :name name
   :path path
   :priority priority
   :enabled enabled
   :readonly readonly
   :table (make-hash-table :test 'equal)
   :reverse (make-hash-table :test 'equal)
   :longest-key 1))

(cl-defun plover-dict-from-alist (alist &key (name "builtin") path (priority 10) readonly)
  "Create a `plover-dict' populated from ALIST of (OUTLINE . TRANSLATION)."
  (let ((dict (plover-dict-create :name name :path path :priority priority :readonly readonly)))
    (dolist (pair alist)
      (puthash (car pair) (cdr pair) (plover-dict-table dict)))
    (plover-dict--rebuild-meta dict)
    dict))

(defun plover-dict-get (dict outline)
  "Look up OUTLINE (string or list of stroke strings) in DICT."
  (let ((key (if (listp outline) (mapconcat #'identity outline "/") outline)))
    (gethash key (plover-dict-table dict))))

(defun plover-dict-set (dict outline translation)
  "Set OUTLINE -> TRANSLATION in DICT."
  (when (plover-dict-readonly dict)
    (user-error "Dictionary %s is read-only" (plover-dict-name dict)))
  (let* ((key (if (listp outline) (mapconcat #'identity outline "/") outline))
         (old (gethash key (plover-dict-table dict)))
         (rev (plover-dict-reverse dict)))
    (when old
      (let ((prev-list (delete key (gethash old rev))))
        (if prev-list
            (puthash old prev-list rev)
          (remhash old rev))))
    (puthash key translation (plover-dict-table dict))
    (let ((cur (gethash translation rev)))
      (unless (member key cur)
        (puthash translation (cons key cur) rev)))
    (let ((len (plover-dict--outline-length key)))
      (when (> len (plover-dict-longest-key dict))
        (setf (plover-dict-longest-key dict) len)))
    translation))

(defun plover-dict-remove (dict outline)
  "Remove OUTLINE from DICT. Returns non-nil if an entry was removed."
  (when (plover-dict-readonly dict)
    (user-error "Dictionary %s is read-only" (plover-dict-name dict)))
  (let* ((key (if (listp outline) (mapconcat #'identity outline "/") outline))
         (old (gethash key (plover-dict-table dict))))
    (when old
      (remhash key (plover-dict-table dict))
      (let* ((rev (plover-dict-reverse dict))
             (updated (delete key (gethash old rev))))
        (if updated
            (puthash old updated rev)
          (remhash old rev)))
      t)))

(defun plover-dict-count (dict)
  "Return number of entries in DICT."
  (hash-table-count (plover-dict-table dict)))

(defun plover-dict-save (dict &optional file)
  "Save DICT to FILE (or its configured path) in Plover JSON format."
  (let ((target (or file (plover-dict-path dict))))
    (unless target
      (user-error "Dictionary %s has no file path" (plover-dict-name dict)))
    (make-directory (file-name-directory target) t)
    (let ((alist nil))
      (maphash (lambda (k v) (push (cons k v) alist))
               (plover-dict-table dict))
      (setq alist (sort alist (lambda (a b) (string< (car a) (car b)))))
      (with-temp-file target
        (let ((json-encoding-pretty-print t)
              (json-encoding-default-indentation "  "))
          (insert (json-encode alist))
          (insert "\n"))))
    (setf (plover-dict-path dict) target)
    target))

(cl-defun plover-dict-load-file (file &key name (priority 80) readonly)
  "Load a Plover JSON dictionary from FILE."
  (unless (file-readable-p file)
    (user-error "Cannot read dictionary file: %s" file))
  (let* ((dict-name (or name (file-name-base file)))
         (dict (plover-dict-create :name dict-name
                                   :path (expand-file-name file)
                                   :priority priority
                                   :readonly readonly))
         (parsed (with-temp-buffer
                   (insert-file-contents file)
                   (goto-char (point-min))
                   (json-parse-buffer :object-type 'hash-table))))
    (maphash (lambda (k v)
               (when (and (stringp k) (stringp v))
                 (puthash k v (plover-dict-table dict))))
             parsed)
    (plover-dict--rebuild-meta dict)
    dict))

;;; Cached Built-in Dictionary Loader (JSON-first, alist fallback)

(declare-function plover-system-name "plover-stroke")
(declare-function plover-system-default-entries "plover-stroke")
(declare-function plover-get-layout "plover-layouts")

(defun plover-dict-clear-builtin-cache ()
  "Clear cached built-in dictionaries (useful after editing `dicts/*.json')."
  (clrhash plover-dict--builtin-cache))

(defun plover-dict-get-builtin (system)
  "Return cached read-only built-in `plover-dict' for SYSTEM.
Loads from `dicts/<name>.json' when present, otherwise from SYSTEM defaults."
  (let* ((lname (plover-system-name system))
         (cached (gethash lname plover-dict--builtin-cache)))
    (or cached
        (let* ((json-file (expand-file-name
                           (format "%s.json" lname)
                           plover-default-dictionary-directory))
               (dict (if (file-readable-p json-file)
                         (plover-dict-load-file json-file
                                                :name (format "%s-builtin" lname)
                                                :priority 10
                                                :readonly t)
                       (plover-dict-from-alist
                        (plover-system-default-entries system)
                        :name (format "%s-builtin" lname)
                        :priority 10
                        :readonly t))))
          (puthash lname dict plover-dict--builtin-cache)
          dict))))

;;; Layered Dictionary Stack

(defun plover-dict-stack-sort (stack)
  "Return STACK sorted by descending priority (highest priority first)."
  (sort (copy-sequence stack)
        (lambda (a b)
          (> (plover-dict-priority a) (plover-dict-priority b)))))

(defun plover-dict-stack-longest-key (stack)
  "Return maximum stroke count across enabled dictionaries in STACK."
  (let ((max-len 1))
    (dolist (d stack)
      (when (and (plover-dict-enabled d)
                 (> (plover-dict-longest-key d) max-len))
        (setq max-len (plover-dict-longest-key d))))
    max-len))

(defun plover-dict-stack-lookup (stack strokes)
  "Look up STROKES (list of strings or slash-string) in prioritized STACK."
  (let ((key (if (listp strokes) (mapconcat #'identity strokes "/") strokes))
        (found nil))
    (dolist (d stack)
      (when (and (null found) (plover-dict-enabled d))
        (setq found (gethash key (plover-dict-table d)))))
    found))

(defun plover-dict-stack-reverse-lookup (stack translation)
  "Return deduplicated list of outlines mapping to TRANSLATION in STACK."
  (let ((results nil))
    (dolist (d stack)
      (when (plover-dict-enabled d)
        (dolist (outline (gethash translation (plover-dict-reverse d)))
          (unless (member outline results)
            (push outline results)))))
    (nreverse results)))

;;; User Dictionary Registry

(defun plover-dict-ensure-user-dict (layout-name)
  "Return (or create) the primary writable user dictionary for LAYOUT-NAME."
  (let* ((existing (gethash layout-name plover-user-dictionaries))
         (writable (cl-find-if (lambda (d) (not (plover-dict-readonly d))) existing)))
    (or writable
        (let* ((path (expand-file-name
                      (format "%s-user.json" layout-name)
                      plover-user-dictionary-directory))
               (dict (if (file-exists-p path)
                         (plover-dict-load-file path
                                                :name (format "%s-user" layout-name)
                                                :priority 100)
                       (plover-dict-create :name (format "%s-user" layout-name)
                                           :path path
                                           :priority 100))))
          (puthash layout-name (cons dict existing) plover-user-dictionaries)
          dict))))

(defun plover-dict-get-extra-for-layout (layout-name)
  "Return all user/custom dictionaries registered for LAYOUT-NAME plus global ones."
  (append (gethash layout-name plover-user-dictionaries)
          (gethash "*" plover-user-dictionaries)))

(defun plover-dict-register-for-layout (layout-name dict)
  "Attach DICT to LAYOUT-NAME (or \"*\" for all layouts)."
  (let ((cur (gethash layout-name plover-user-dictionaries)))
    (setq cur (cl-remove (plover-dict-name dict) cur
                         :key #'plover-dict-name :test #'equal))
    (puthash layout-name (plover-dict-stack-sort (cons dict cur))
             plover-user-dictionaries)
    dict))

;;; Effective Stack, Lookup, Search & Conflict Detection

(defvar plover-current-layout-name)
(declare-function plover-refresh-active-session "plover-input")
(declare-function plover-log "plover-tape")

(defun plover-dict--effective-stack (layout-name)
  "Return full prioritized dictionary stack for LAYOUT-NAME using cached built-in."
  (let* ((extras (plover-dict-get-extra-for-layout layout-name))
         (builtin (when (fboundp 'plover-get-layout)
                    (plover-dict-get-builtin (plover-get-layout layout-name)))))
    (plover-dict-stack-sort (if builtin (append extras (list builtin)) extras))))

(defun plover-dict-lookup (stroke &optional layout-name)
  "Look up STROKE in the active layout's dictionary stack."
  (interactive "sLookup steno outline: ")
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (res (plover-dict-stack-lookup (plover-dict--effective-stack lname) stroke)))
    (when (called-interactively-p 'any)
      (if res
          (message "Plover [%s]: %s -> %s" lname stroke res)
        (message "Plover [%s]: no entry for %s" lname stroke)))
    res))

(defun plover-dict-reverse-lookup (word &optional layout-name)
  "Find all steno outlines translating to WORD in the active layout."
  (interactive "sReverse-lookup translation: ")
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (outlines (plover-dict-stack-reverse-lookup
                    (plover-dict--effective-stack lname) word)))
    (when (called-interactively-p 'any)
      (if outlines
          (message "Plover [%s]: %s <- %s" lname word (mapconcat #'identity outlines ", "))
        (message "Plover [%s]: no outlines for %s" lname word)))
    outlines))

(defun plover-dict-search (query &optional layout-name)
  "Search QUERY (case-insensitive substring) across strokes and translations.
Returns list of (OUTLINE TRANSLATION DICT-NAME)."
  (interactive "sSearch Plover dictionaries (stroke or translation): ")
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (q (downcase query))
         (matches nil))
    (dolist (d (plover-dict--effective-stack lname))
      (when (plover-dict-enabled d)
        (maphash (lambda (k v)
                   (when (or (string-match-p (regexp-quote q) (downcase k))
                             (string-match-p (regexp-quote q) (downcase v)))
                     (push (list k v (plover-dict-name d)) matches)))
                 (plover-dict-table d))))
    (setq matches (sort matches (lambda (a b) (string< (car a) (car b)))))
    (when (called-interactively-p 'any)
      (let ((buf (get-buffer-create "*Plover Search Results*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert (format "=== Plover Search [%s]: '%s' (%d matches) ===\n\n"
                            lname query (length matches)))
            (dolist (m matches)
              (insert (format "  %-22s -> %-24s [%s]\n" (nth 0 m) (nth 1 m) (nth 2 m))))
            (goto-char (point-min)))
          (special-mode))
        (pop-to-buffer buf)))
    matches))

(defun plover-dict-check-conflicts (stroke translation &optional layout-name)
  "Check conflicts for STROKE -> TRANSLATION in LAYOUT-NAME's stack.
Returns plist (:stroke-conflicts ((DICT OLD-TRANS) ...)
               :translation-duplicates ((DICT OTHER-STROKE) ...))."
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (stack (plover-dict--effective-stack lname))
         (stroke-conflicts nil)
         (trans-dups nil))
    (dolist (d stack)
      (when (plover-dict-enabled d)
        (let ((existing (gethash stroke (plover-dict-table d))))
          (when (and existing (not (equal existing translation)))
            (push (list (plover-dict-name d) existing) stroke-conflicts)))
        (dolist (other (gethash translation (plover-dict-reverse d)))
          (unless (equal other stroke)
            (push (list (plover-dict-name d) other) trans-dups)))))
    (list :stroke-conflicts (nreverse stroke-conflicts)
          :translation-duplicates (nreverse trans-dups))))

(defun plover-dict--warn-conflicts (stroke translation conflicts)
  "Emit a readable warning message if CONFLICTS has stroke or translation issues."
  (let ((sc (plist-get conflicts :stroke-conflicts))
        (td (plist-get conflicts :translation-duplicates)))
    (when sc
      (let ((msg (format "CONFLICT WARNING: %s -> '%s' overrides %s"
                         stroke translation
                         (mapconcat (lambda (c) (format "%s ('%s')" (nth 0 c) (nth 1 c)))
                                    sc ", "))))
        (message "Plover %s" msg)
        (when (fboundp 'plover-log) (plover-log "%s" msg))))
    (when (and (null sc) td)
      (let ((msg (format "NOTE: '%s' already mapped by %s"
                         translation
                         (mapconcat (lambda (c) (format "%s in %s" (nth 1 c) (nth 0 c)))
                                    td ", "))))
        (message "Plover %s" msg)
        (when (fboundp 'plover-log) (plover-log "%s" msg))))))

(defun plover-dict-show-conflicts (&optional layout-name)
  "Report all stroke collisions across enabled dictionaries in LAYOUT-NAME.
Returns list of (STROKE ((DICT PRIORITY TRANS) ...))."
  (interactive)
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (stack (plover-dict--effective-stack lname))
         (seen (make-hash-table :test 'equal))
         (conflicts nil))
    (dolist (d stack)
      (when (plover-dict-enabled d)
        (maphash (lambda (k v)
                   (push (list (plover-dict-name d) (plover-dict-priority d) v)
                         (gethash k seen)))
                 (plover-dict-table d))))
    (maphash (lambda (k defs)
               (when (> (length defs) 1)
                 (push (list k (nreverse defs)) conflicts)))
             seen)
    (setq conflicts (sort conflicts (lambda (a b) (string< (car a) (car b)))))
    (when (called-interactively-p 'any)
      (let ((buf (get-buffer-create "*Plover Dictionary Conflicts*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert (format "=== Plover Dictionary Conflicts [%s]: %d strokes ===\n\n"
                            lname (length conflicts)))
            (if (null conflicts)
                (insert "No stroke conflicts across enabled dictionaries.\n")
              (dolist (c conflicts)
                (insert (format "  %s:\n" (car c)))
                (dolist (def (cadr c))
                  (insert (format "    [pri %3d] %-24s -> %s\n"
                                  (nth 1 def) (nth 0 def) (nth 2 def))))))
            (goto-char (point-min)))
          (special-mode))
        (pop-to-buffer buf)))
    conflicts))

;;; Add / Edit / Remove / Load Commands

(defun plover-dict-add (stroke translation &optional layout-name force)
  "Add STROKE -> TRANSLATION to the user dictionary with conflict warnings.
When called interactively and STROKE already exists in the user dictionary,
prompts for confirmation unless FORCE is non-nil.
Returns plist (:added BOOL :conflicts CONFLICTS)."
  (interactive
   (list (read-string "Steno outline (e.g. PHRO/SRER): ")
         (read-string "Translation: ")))
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (udict (plover-dict-ensure-user-dict lname))
         (existing-user (plover-dict-get udict stroke))
         (conflicts (plover-dict-check-conflicts stroke translation lname))
         (proceed t))
    (when (and existing-user
               (not (equal existing-user translation))
               (not force)
               (called-interactively-p 'any))
      (setq proceed
            (y-or-n-p (format "Outline %s already maps to '%s' in %s. Overwrite with '%s'? "
                              stroke existing-user (plover-dict-name udict) translation))))
    (if (not proceed)
        (progn
          (message "Plover [%s]: cancelled adding %s" lname stroke)
          (list :added nil :conflicts conflicts))
      (plover-dict--warn-conflicts stroke translation conflicts)
      (plover-dict-set udict stroke translation)
      (plover-dict-save udict)
      (when (fboundp 'plover-refresh-active-session)
        (plover-refresh-active-session))
      (unless (plist-get conflicts :stroke-conflicts)
        (message "Plover [%s]: added %s -> %s (saved to %s)"
                 lname stroke translation (plover-dict-path udict)))
      (list :added t :conflicts conflicts))))

(defun plover-dict-edit (old-stroke new-stroke new-translation &optional layout-name)
  "Edit OLD-STROKE in user dictionary to NEW-STROKE -> NEW-TRANSLATION.
Supports both in-place translation update and stroke renaming with conflict
checking. Returns plist (:edited t :conflicts CONFLICTS)."
  (interactive
   (let* ((old (read-string "Existing steno outline to edit: "))
          (cur (or (plover-dict-lookup old) ""))
          (new-s (read-string (format "New outline (default %s): " old) old))
          (new-t (read-string (format "New translation (was '%s'): " cur) cur)))
     (list old new-s new-t)))
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (udict (plover-dict-ensure-user-dict lname))
         (conflicts (plover-dict-check-conflicts new-stroke new-translation lname)))
    (plover-dict--warn-conflicts new-stroke new-translation conflicts)
    (unless (equal old-stroke new-stroke)
      (plover-dict-remove udict old-stroke))
    (plover-dict-set udict new-stroke new-translation)
    (plover-dict-save udict)
    (when (fboundp 'plover-refresh-active-session)
      (plover-refresh-active-session))
    (list :edited t :conflicts conflicts)))

(defun plover-dict-remove-entry (stroke &optional layout-name)
  "Interactively remove STROKE from the user dictionary and save."
  (interactive
   (list (read-string "Steno outline to remove: ")))
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (udict (plover-dict-ensure-user-dict lname)))
    (if (plover-dict-remove udict stroke)
        (progn
          (plover-dict-save udict)
          (when (fboundp 'plover-refresh-active-session)
            (plover-refresh-active-session))
          (message "Plover [%s]: removed %s" lname stroke))
      (message "Plover [%s]: %s not found in user dictionary" lname stroke))))

(defun plover-dict-load-downloaded (layout-name)
  "Load any previously downloaded JSON dictionaries for LAYOUT-NAME."
  (let* ((dir (expand-file-name layout-name plover-downloaded-dictionary-directory))
         (loaded nil))
    (when (file-directory-p dir)
      (dolist (file (sort (directory-files dir t "\\.json\\'") #'string<))
        (let* ((dname (file-name-base file))
               (existing (cl-find dname (gethash layout-name plover-user-dictionaries)
                                  :key #'plover-dict-name :test #'equal)))
          (unless existing
            (let ((dict (plover-dict-load-file file :name dname :priority 50 :readonly t)))
              (plover-dict-register-for-layout layout-name dict)
              (push dict loaded))))))
    (nreverse loaded)))

(defun plover-dict--finish-download (status url lname target dname priority callback)
  "Finalize asynchronous `url-retrieve' download in current response buffer.
STATUS is the `url-retrieve' status plist. Invokes CALLBACK with (DICT ERR)."
  (let ((resp-buf (current-buffer))
        (http-err (plist-get status :error))
        (tmp (concat target ".tmp")))
    (unwind-protect
        (if http-err
            (let ((msg (format "Download failed for %s: %S" url http-err)))
              (message "Plover [%s]: %s" lname msg)
              (when (fboundp 'plover-log) (plover-log "%s" msg))
              (when callback (funcall callback nil http-err)))
          (goto-char (point-min))
          (if (not (re-search-forward "\r?\n\r?\n" nil t))
              (let ((err '(error "Malformed HTTP response")))
                (message "Plover [%s]: malformed HTTP response from %s" lname url)
                (when (fboundp 'plover-log)
                  (plover-log "Download failed (malformed response): %s" url))
                (when callback (funcall callback nil err)))
            (let ((coding-system-for-write 'no-conversion))
              (write-region (point) (point-max) tmp nil 'silent))
            (condition-case err
                (let ((dict (plover-dict-load-file tmp
                                                   :name dname
                                                   :priority priority
                                                   :readonly t)))
                  (rename-file tmp target t)
                  (setf (plover-dict-path dict) target)
                  (plover-dict-register-for-layout lname dict)
                  (when (fboundp 'plover-refresh-active-session)
                    (plover-refresh-active-session))
                  (let ((msg (format "Downloaded %s (%d entries) -> %s"
                                     dname (plover-dict-count dict) target)))
                    (message "Plover [%s]: %s" lname msg)
                    (when (fboundp 'plover-log) (plover-log "[%s] %s" lname msg)))
                  (when callback (funcall callback dict nil)))
              (error
               (when (file-exists-p tmp) (delete-file tmp))
               (let ((msg (format "Invalid JSON from %s: %S" url err)))
                 (message "Plover [%s]: %s" lname msg)
                 (when (fboundp 'plover-log) (plover-log "[%s] %s" lname msg)))
               (when callback (funcall callback nil err))))))
      (when (buffer-live-p resp-buf)
        (kill-buffer resp-buf)))))

(defun plover-dict-download-url (url &optional layout-name name priority callback)
  "Download a Plover JSON dictionary from URL asynchronously in the background.
Validates JSON integrity before registering for LAYOUT-NAME with PRIORITY.
Optional CALLBACK is invoked with (DICT ERR) when complete."
  (interactive
   (list (read-string "Plover JSON dictionary URL: ")
         nil
         (read-string "Local dictionary name (e.g. lapwing): ")
         (read-number "Priority (default 50, below user dict 100): " 50)))
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (dname (if (and name (not (string-empty-p name)))
                    (file-name-base name)
                  (file-name-base (replace-regexp-in-string "\\?.*\\'" "" url))))
         (fname (concat dname ".json"))
         (dir (expand-file-name lname plover-downloaded-dictionary-directory))
         (target (expand-file-name fname dir))
         (pri (or priority 50)))
    (make-directory dir t)
    (message "Plover [%s]: downloading %s in background..." lname dname)
    (when (fboundp 'plover-log)
      (plover-log "[%s] Background download started: %s (%s)" lname dname url))
    (url-retrieve
     url
     (lambda (status)
       (plover-dict--finish-download status url lname target dname pri callback))
     nil t t)))

(defun plover-dict-download-official (catalog-id &optional callback)
  "Download an official Plover dictionary asynchronously by CATALOG-ID.
Pass \"all\" to download all entries in `plover-dict-official-catalog'.
Optional CALLBACK is invoked with (DICT ERR) for each finished download."
  (interactive
   (let* ((choices (append
                    (list (cons "all — Download all official dictionaries" "all"))
                    (mapcar (lambda (entry)
                              (cons (format "%s — %s"
                                            (car entry)
                                            (plist-get (cdr entry) :description))
                                    (car entry)))
                            plover-dict-official-catalog)))
          (picked (completing-read "Download official Plover dictionary: "
                                   choices nil t)))
     (list (cdr (assoc picked choices)))))
  (let ((targets (if (equal catalog-id "all")
                     plover-dict-official-catalog
                   (let ((found (assoc catalog-id plover-dict-official-catalog)))
                     (unless found
                       (user-error "Unknown catalog ID: %s" catalog-id))
                     (list found))))
        (handles nil))
    (dolist (item targets)
      (let* ((meta (cdr item))
             (handle (plover-dict-download-url
                      (plist-get meta :url)
                      (plist-get meta :layout)
                      (plist-get meta :filename)
                      (plist-get meta :priority)
                      callback)))
        (push handle handles)))
    (nreverse handles)))

(defun plover-dict-add-file (file &optional layout-name priority)
  "Load external Plover JSON dictionary FILE and register it for LAYOUT-NAME."
  (interactive
   (list (read-file-name "Plover JSON dictionary file: " nil nil t)
         nil
         (read-number "Priority (higher overrides lower, default 90): " 90)))
  (let* ((lname (or layout-name
                    (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                    "english-stenotype"))
         (dict (plover-dict-load-file file :priority (or priority 90))))
    (plover-dict-register-for-layout lname dict)
    (when (fboundp 'plover-refresh-active-session)
      (plover-refresh-active-session))
    (message "Plover [%s]: loaded %s (%d entries)"
             lname (plover-dict-name dict) (plover-dict-count dict))))

;;; Interactive Tabulated-List Entry Editor (`plover-dict-entries-mode')

(defvar-local plover-dict-entries--layout nil)
(defvar-local plover-dict-entries--dict-name nil)

(defvar plover-dict-entries-mode-map
  (let ((map (make-sparse-keymap)))
    (set-keymap-parent map tabulated-list-mode-map)
    (define-key map (kbd "e") #'plover-dict-entries-edit)
    (define-key map (kbd "a") #'plover-dict-entries-add)
    (define-key map (kbd "d") #'plover-dict-entries-delete)
    (define-key map (kbd "c") #'plover-dict-show-conflicts)
    (define-key map (kbd "/") #'plover-dict-search)
    map)
  "Keymap for `plover-dict-entries-mode'.")

(define-derived-mode plover-dict-entries-mode tabulated-list-mode "Plover-Entries"
  "Major mode for browsing and editing entries of a Plover dictionary."
  (setq tabulated-list-format
        [("Outline" 24 t)
         ("Translation" 32 t)
         ("Status" 14 t)])
  (setq tabulated-list-padding 2)
  (add-hook 'tabulated-list-revert-hook #'plover-dict-entries--refresh nil t)
  (tabulated-list-init-header))

(defun plover-dict-entries--refresh ()
  "Populate tabulated list entries for the inspected dictionary."
  (let* ((lname (or plover-dict-entries--layout "english-stenotype"))
         (dname plover-dict-entries--dict-name)
         (stack (plover-dict--effective-stack lname))
         (dict (cl-find dname stack :key #'plover-dict-name :test #'equal))
         (pairs nil)
         (rows nil))
    (when dict
      (maphash (lambda (k v) (push (cons k v) pairs)) (plover-dict-table dict))
      (setq pairs (sort pairs (lambda (a b) (string< (car a) (car b)))))
      (dolist (p pairs)
        (let* ((stroke (car p))
               (trans (cdr p))
               (winner (plover-dict-stack-lookup stack stroke))
               (status (cond
                        ((not (equal winner trans)) "overridden")
                        ((cl-some (lambda (other)
                                    (and (not (eq other dict))
                                         (plover-dict-enabled other)
                                         (gethash stroke (plover-dict-table other))))
                                  stack)
                         "overrides")
                        (t "ok"))))
          (push (list stroke (vector stroke trans status)) rows)))
      (setq tabulated-list-entries (nreverse rows)))))

(defun plover-dict-entries-edit ()
  "Edit the outline/translation at point (copying to user dict if read-only)."
  (interactive)
  (let* ((stroke (tabulated-list-get-id))
         (lname (or plover-dict-entries--layout "english-stenotype")))
    (when stroke
      (let* ((cur (or (plover-dict-lookup stroke lname) ""))
             (new-s (read-string (format "Outline (was %s): " stroke) stroke))
             (new-t (read-string (format "Translation (was '%s'): " cur) cur)))
        (plover-dict-edit stroke new-s new-t lname)
        (revert-buffer)))))

(defun plover-dict-entries-add ()
  "Add a new entry from the entries editor."
  (interactive)
  (call-interactively #'plover-dict-add)
  (revert-buffer))

(defun plover-dict-entries-delete ()
  "Delete the entry at point from the user dictionary."
  (interactive)
  (let ((stroke (tabulated-list-get-id))
        (lname (or plover-dict-entries--layout "english-stenotype")))
    (when stroke
      (plover-dict-remove-entry stroke lname)
      (revert-buffer))))

;;; Interactive Tabulated-List Manager (`plover-dict-manage')

(defvar-local plover-dict-manage--layout nil)

(defvar plover-dict-manage-mode-map
  (let ((map (make-sparse-keymap)))
    (set-keymap-parent map tabulated-list-mode-map)
    (define-key map (kbd "a") #'plover-dict-manage-add-entry)
    (define-key map (kbd "e") #'plover-dict-manage-edit-entry)
    (define-key map (kbd "d") #'plover-dict-manage-remove-entry)
    (define-key map (kbd "l") #'plover-dict-manage-load-file)
    (define-key map (kbd "D") #'plover-dict-manage-download)
    (define-key map (kbd "t") #'plover-dict-manage-toggle)
    (define-key map (kbd "s") #'plover-dict-manage-save)
    (define-key map (kbd "+") #'plover-dict-manage-priority-up)
    (define-key map (kbd "-") #'plover-dict-manage-priority-down)
    (define-key map (kbd "/") #'plover-dict-search)
    (define-key map (kbd "c") #'plover-dict-show-conflicts)
    (define-key map (kbd "RET") #'plover-dict-manage-inspect)
    map)
  "Keymap for `plover-dict-manage-mode'.")

(define-derived-mode plover-dict-manage-mode tabulated-list-mode "Plover-Dicts"
  "Major mode for managing emacs-plover dictionaries."
  (setq tabulated-list-format
        [("Name" 24 t)
         ("Priority" 9 t)
         ("Enabled" 8 t)
         ("Entries" 8 t)
         ("Mode" 10 t)
         ("Path" 40 t)])
  (setq tabulated-list-padding 2)
  (add-hook 'tabulated-list-revert-hook #'plover-dict-manage--refresh nil t)
  (tabulated-list-init-header))

(defun plover-dict-manage--refresh ()
  "Populate tabulated list entries for current layout."
  (let* ((lname (or plover-dict-manage--layout "english-stenotype"))
         (dicts (plover-dict--effective-stack lname))
         (entries nil))
    (dolist (d dicts)
      (push (list (plover-dict-name d)
                  (vector (plover-dict-name d)
                          (number-to-string (plover-dict-priority d))
                          (if (plover-dict-enabled d) "yes" "no")
                          (number-to-string (plover-dict-count d))
                          (if (plover-dict-readonly d) "read-only" "writable")
                          (or (plover-dict-path d) "(in-memory)")))
            entries))
    (setq tabulated-list-entries (nreverse entries))))

(defun plover-dict-manage-add-entry ()
  "Add a stroke -> translation entry from the manager buffer."
  (interactive)
  (call-interactively #'plover-dict-add)
  (revert-buffer))

(defun plover-dict-manage-edit-entry ()
  "Edit an existing stroke -> translation entry from the manager buffer."
  (interactive)
  (call-interactively #'plover-dict-edit)
  (revert-buffer))

(defun plover-dict-manage-remove-entry ()
  "Remove a stroke entry from the manager buffer."
  (interactive)
  (call-interactively #'plover-dict-remove-entry)
  (revert-buffer))

(defun plover-dict-manage-load-file ()
  "Load an external Plover JSON dictionary file."
  (interactive)
  (call-interactively #'plover-dict-add-file)
  (revert-buffer))

(defun plover-dict-manage-download ()
  "Download an official Plover JSON dictionary from the manager buffer."
  (interactive)
  (call-interactively #'plover-dict-download-official)
  (revert-buffer))

(defun plover-dict-manage-toggle ()
  "Toggle enabled state of dictionary at point."
  (interactive)
  (let* ((name (tabulated-list-get-id))
         (lname (or plover-dict-manage--layout "english-stenotype"))
         (dict (cl-find name (plover-dict-get-extra-for-layout lname)
                        :key #'plover-dict-name :test #'equal)))
    (when dict
      (setf (plover-dict-enabled dict) (not (plover-dict-enabled dict)))
      (revert-buffer))))

(defun plover-dict-manage-save ()
  "Save writable user dictionary at point."
  (interactive)
  (let* ((name (tabulated-list-get-id))
         (lname (or plover-dict-manage--layout "english-stenotype"))
         (dict (cl-find name (plover-dict-get-extra-for-layout lname)
                        :key #'plover-dict-name :test #'equal)))
    (when (and dict (not (plover-dict-readonly dict)) (plover-dict-path dict))
      (plover-dict-save dict)
      (message "Saved %s" (plover-dict-path dict)))))

(defun plover-dict-manage--adjust-priority (delta)
  "Adjust priority of user dictionary at point by DELTA."
  (let* ((name (tabulated-list-get-id))
         (lname (or plover-dict-manage--layout "english-stenotype"))
         (dict (cl-find name (plover-dict-get-extra-for-layout lname)
                        :key #'plover-dict-name :test #'equal)))
    (when dict
      (setf (plover-dict-priority dict) (+ (plover-dict-priority dict) delta))
      (when (fboundp 'plover-refresh-active-session)
        (plover-refresh-active-session))
      (revert-buffer))))

(defun plover-dict-manage-priority-up ()
  "Increase priority of dictionary at point by 10."
  (interactive)
  (plover-dict-manage--adjust-priority 10))

(defun plover-dict-manage-priority-down ()
  "Decrease priority of dictionary at point by 10."
  (interactive)
  (plover-dict-manage--adjust-priority -10))

(defun plover-dict-manage-inspect ()
  "Open `plover-dict-entries-mode' editor for the dictionary at point."
  (interactive)
  (let* ((name (tabulated-list-get-id))
         (lname (or plover-dict-manage--layout "english-stenotype")))
    (when name
      (let ((buf (get-buffer-create "*Plover Dictionary Entries*")))
        (with-current-buffer buf
          (plover-dict-entries-mode)
          (setq plover-dict-entries--layout lname)
          (setq plover-dict-entries--dict-name name)
          (plover-dict-entries--refresh)
          (tabulated-list-print t))
        (pop-to-buffer buf)))))

(defun plover-dict-manage ()
  "Open the interactive Plover dictionary manager."
  (interactive)
  (let ((lname (or (and (boundp 'plover-current-layout-name) plover-current-layout-name)
                   "english-stenotype")))
    (plover-dict-ensure-user-dict lname)
    (let ((buf (get-buffer-create "*Plover Dictionaries*")))
      (with-current-buffer buf
        (plover-dict-manage-mode)
        (setq plover-dict-manage--layout lname)
        (plover-dict-manage--refresh)
        (tabulated-list-print t))
      (pop-to-buffer buf))))

(provide 'plover-dict)
;;; plover-dict.el ends here
