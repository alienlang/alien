;;; ext/touch/android/am_jni_load_s.als -- Bytecode loading export of the Touch Android bridge.
;;;
;;; Function-by-function port of nativeLoadBytecode of am_jni_bridge.c (at 46c344637e): the
;;; input is bounded by app->cfg.bc_max_bytes (never a hardcoded cap), OOM reports -7, and
;;; the slot releases on every path. Linked in dev and release builds, excluded from AOT-only.
;;;
;;; The config offset comes from ext/touch/core/am_layouts.als (joined via compile_layout.aln).
;;; This module owns no static storage. Compile joined, --allow-extern-c -O2 --verify-ir.

(extern-c c_free "free" ((pp i64)) -> void)
(extern-c b_acquire "am_jni_b_acquire" ((hh i64) (op i64) (appo c-ptr)) -> i64)
(extern-c b_release "slot_release" ((idx i64)) -> void)
(extern-c j_copy_len "am_jni_b_copy_len" ((env i64) (arr i64) (req i64) (mode i64) (maxb i64)) -> i64)
(extern-c j_copy_fill "am_jni_b_copy_fill" ((env i64) (arr i64) (ln i64) (sb c-ptr) (sc i64) (out c-ptr)) -> i64)
(extern-c app_load "am_app_load_bytecode" ((aa i64) (bb i64) (nn i64)) -> i32)

;; i64 address as an opaque pointer; sign-extend a 32-bit result.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))

(def Java_com_alien_touch_AlienJniBridge_nativeLoadBytecode
  ((env c-ptr) (cls c-ptr) (hh i64) (bc c-ptr)) -> i32 (attrs (visibility default))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (!= st 0) (return st))
      (if (= app 0) (return 0))
      (return (call-leaf load-run env app (bit-and hh 4294967295) bc)))))

;; Copy the bytecode (bounded by the app's own config cap) and load it on an acquired
;; slot. Bytecode keeps the C heap copy, so only that variable input can report OOM.
(def- load-run ((env i64) (app i64) (idx i64) (bc i64)) -> i64
  (let ((maxb i64 (ptr-load-u32
                    (ptr-cast (call-leaf as-ptr (+ (+ app (offsetof AmApp cfg)) (offsetof AmSlabConfig bc_max_bytes)))
                              (ptr u32 mut)) 0)))
    (let ((ln i64 (j_copy_len env bc maxb 2 0)) (rc i64 0))
      (if (< ln 0) (set! rc ln)
        (let ((bb i64 0))
          (let ((cst i64 (if (= ln 0) 0 (j_copy_fill env bc ln 0 0 (slot-addr bb)))))
            (if (!= cst 0) (set! rc cst)
              (progn (set! rc (call-leaf as-i32 (app_load app bb ln))) (c_free bb))))))
      (b_release idx)
      (return rc))))
