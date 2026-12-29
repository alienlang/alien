;; CPython FASTCALL callbacks keep the original no-GC native call boundary.
;; PyMethodDef is four pointer-sized slots, with flags in the low half of slot 2.
(extern-leaf py-ull "PyLong_AsUnsignedLongLong" ((p i64)) -> i64)
(extern-leaf py-long "PyLong_AsLong" ((p i64)) -> i64)
(extern-leaf py-result "PyLong_FromLong" ((n i64)) -> i64)
(extern-leaf arity-error "fsm_py_arity_error" ((which i64)) -> i64)
(extern-leaf fsm-init "fsm_runtime_init" () -> i32)
(extern-leaf fsm-fill "fsm_fill_bitmask" ((m i64) (out i64) (words i32)) -> i32)
(extern-leaf fsm-accept "fsm_accept_token" ((m i64) (token i32)) -> i32)
(extern-leaf fsm-rollback "fsm_rollback" ((m i64) (count i32)) -> i32)
;; LP64 PyModuleDef is 13 words, initialized as PyModuleDef_HEAD_INIT and m_size = -1.
(static-data module_def (array u64 13) (1 0 0 0 0 0 0 0xffffffffffffffff 0 0 0 0 0) :export)

(const-cstr name-init "init")
(const-cstr name-fill "fill_bitmask")
(const-cstr name-accept "accept_token")
(const-cstr name-rollback "rollback")
(const-cstr doc-init "Init Alien runtime")
(const-cstr doc-fill "Fill u64 bitmask")
(const-cstr doc-accept "Accept token")
(const-cstr doc-rollback "Rollback k tokens")
(const-ptr-table methods
  ((const-addr name-init) (leaf-addr py-init) 4 (const-addr doc-init)
   (const-addr name-fill) (leaf-addr py-fill) 128 (const-addr doc-fill)
   (const-addr name-accept) (leaf-addr py-accept) 128 (const-addr doc-accept)
   (const-addr name-rollback) (leaf-addr py-rollback) 128 (const-addr doc-rollback)
   null null 0 null) :export)

;; METH_NOARGS still accepts both C callback parameters and ignores them.
(def py-init ((self i64) (ignored i64)) -> i64
  (return (call-leaf py-result (call-leaf fsm-init))))

;; Match C's signed int32_t casts after PyLong_AsLong, including conversion errors.
(def py-fill ((self i64) (args (ptr u64)) (nargs i64)) -> i64
  (if (!= nargs 3) (return (call-leaf arity-error 1)))
  (let* ((m i64 (call-leaf py-ull (ptr-load-u64 args 0)))
         (out i64 (call-leaf py-ull (ptr-load-u64 args 1)))
         (words i64 (sar (shl (call-leaf py-long (ptr-load-u64 args 2)) 32) 32)))
    (return (call-leaf py-result (call-leaf fsm-fill m out words)))))

;; Forward token acceptance without adding runtime or allocation work to the hot path.
(def py-accept ((self i64) (args (ptr u64)) (nargs i64)) -> i64
  (if (!= nargs 2) (return (call-leaf arity-error 0)))
  (let* ((m i64 (call-leaf py-ull (ptr-load-u64 args 0)))
         (token i64 (sar (shl (call-leaf py-long (ptr-load-u64 args 1)) 32) 32)))
    (return (call-leaf py-result (call-leaf fsm-accept m token)))))

;; Forward rollback with the same int32_t count truncation as the C wrapper.
(def py-rollback ((self i64) (args (ptr u64)) (nargs i64)) -> i64
  (if (!= nargs 2) (return (call-leaf arity-error 0)))
  (let* ((m i64 (call-leaf py-ull (ptr-load-u64 args 0)))
         (count i64 (sar (shl (call-leaf py-long (ptr-load-u64 args 1)) 32) 32)))
    (return (call-leaf py-result (call-leaf fsm-rollback m count)))))
