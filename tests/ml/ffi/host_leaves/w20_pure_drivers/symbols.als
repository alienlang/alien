;;; tests/ml/ffi/host_leaves/w20_pure_drivers/symbols.als -- Addresses of C data. A module can import C functions but not C data, so
;;; the program exports its symbols (-rdynamic) and looks them up by name. c_object.aln gives static C data such names.

(extern-leaf c_dlopen "dlopen" ((name i64) (flags i64)) -> i64)
(extern-leaf c_dlsym "dlsym" ((lib i64) (name i64)) -> i64)

;; Address of an exported symbol of this program.
(def- symbol ((name (slice u8))) -> i64
  (let ((s i64 (call-leaf cstr name)) (p i64 0))
    (set! p (call-leaf c_dlsym (call-leaf c_dlopen 0 1) s))
    (if (= p 0) (call-leaf die name))
    (call-leaf c_free s)
    (return p)))
