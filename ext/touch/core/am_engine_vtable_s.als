;;; The AOT vtable dispatch, joined to every variant but the Wasm app core, whose functions
;;; the host imports instead. The table keeps the layout of AmAotVTable; its functions take
;;; addresses as words, because the runtime holds every record as bytes.

(struct-layout RtVt (abi_version u32) (cap_mask u32) (schema_hash u64) (schema_desc c-ptr)
  (schema_desc_len u32) (abi_pad u32)
  (fn_init (c-fn ((ctx @SIZE_T@) (out (ptr u64 mut) :borrowed)) -> i32))
  (fn_update (c-fn ((ctx @SIZE_T@) (state u64) (ev u64) (out (ptr u64 mut) :borrowed)) -> i32))
  (fn_view (c-fn ((ctx @SIZE_T@) (state u64) (out (ptr u64 mut) :borrowed)) -> i32))
  (fn_render_row (c-fn ((ctx @SIZE_T@) (state u64) (list-id i64) (idx i64) (out (ptr u64 mut) :borrowed)) -> i32))
  (fn_migrate (c-fn ((ctx @SIZE_T@) (amst u64) (hex u64) (out (ptr u64 mut) :borrowed)) -> i32)))

;; Run one operation through the module's table. A module with no migrate cannot take an
;; old State, so that operation answers AM_ERR_SCHEMA_MISMATCH.
(def- vtable ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64)) -> (values i64 i64)
  (let* ((vt (ptr RtVt) (ptr-cast (ptr-cast (call-leaf ptr-of (call-leaf getw slot-addr (offsetof AmCodeSlot aot))) c-ptr) (ptr RtVt)))
         (ctx i64 (bit-and (call-leaf ctx-of app) @AM_RT_ADDR_MASK@)) (out u64 outv))
    (let ((rc i64 (cond ((= op 0) (call-fn-ptr (field-get RtVt fn_init vt) ctx (slot-addr out)))
                  ((= op 1) (call-fn-ptr (field-get RtVt fn_update vt) ctx a b (slot-addr out)))
                  ((= op 2) (call-fn-ptr (field-get RtVt fn_view vt) ctx a (slot-addr out)))
                  ((= op 3) (if (ptr-null? (field-get RtVt fn_migrate vt)) -10
                              (call-fn-ptr (field-get RtVt fn_migrate vt) ctx a b (slot-addr out))))
                  (t (call-fn-ptr (field-get RtVt fn_render_row vt) ctx a b c (slot-addr out))))))
      (return (values rc out))))
)
