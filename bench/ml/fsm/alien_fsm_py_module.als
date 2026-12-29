;; Initialize the same single-phase CPython module with no generated C.
;; External data access is isolated here because its current compiler opt-in excludes --verify-ir.
(extern-data definition "module_def")
(extern-data methods "methods")
(extern-leaf create-module "PyModule_Create2" ((definition i64) (api i32)) -> i64)
(extern-data type-error "PyExc_TypeError")
(extern-leaf py-error "PyErr_SetString" ((kind i64) (msg i64)) -> void)
(const-cstr module-name "_alien_fsm_py")
(const-cstr expected-two "expected 2 args")
(const-cstr expected-three "expected 3 args")
(const-ptr-table names ((const-addr module-name) (const-addr expected-two) (const-addr expected-three)))

;; Preserve NULL and the original exact TypeError text for each wrong FASTCALL arity.
(def fsm_py_arity_error ((which i64)) -> i64
  (let ((kind (slice u8) (slice-from-addr (extern-addr type-error) 8)))
    (call-leaf py-error (load-u64 kind 0) (table-ref names (+ which 1))))
  (return 0))

;; Recover the caller-owned writable word view without copying or zeroing module state.
(def- word-pointer ((address i64)) -> (values (ptr u64 mut) i64)
  (return (values address 0)))

;; CPython owns mutations of the remaining PyModuleDef fields after creation.
(def module-init () -> i64
  (let* ((address i64 (extern-addr definition)))
    (let-mv ((words (ptr u64 mut)) (unused i64)) (call-leaf word-pointer address)
      (ptr-put-u64! words 5 (table-ref names 0))
      (ptr-put-u64! words 8 (extern-addr methods)))
    (return (call-leaf create-module address 1013))))
