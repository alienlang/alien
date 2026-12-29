;;; ext/touch/android/am_jni_aotreg_s.als -- AOT registry exports of the Touch Android bridge.
;;;
;;; Function-by-function port of nativeRegisterAot and am_jni_register_aot_vtable of
;;; am_jni_bridge.c (at 46c344637e). Names arrive as bounded modified UTF-8 (GetStringLength
;;; plus GetStringUTFRegion, never the UTF-16 bytes); every registry step serializes under
;;; the slot-table mutex, preserving alias support and the embedded
;;; fallback (vtable plus configured alias). Linked in dev and release builds, excluded from
;;; AOT-only and Wave 3: this module owns the registry table itself, so those links contain
;;; no mutable registry at all.
;;; Compile with --allow-extern-c --allow-static-mut -O2 --verify-ir (no layouts needed).

;; The 16-entry dense AOT registry, 144 bytes each, exactly as the C static table.
(static-buf am_jni_b_aot_tab 2304 :align 8)
(const-ptr-table am_jni_b_aot_addrs ((static-addr am_jni_b_aot_tab)))

(extern-c b_acquire "am_jni_b_acquire" ((hh i64) (op i64) (appo c-ptr)) -> i64)
(extern-c b_release "slot_release" ((idx i64)) -> void)
(extern-c b_lock "am_jni_b_slots_lock" () -> i64)
(extern-c b_unlock "am_jni_b_slots_unlock" () -> i64)
(extern-c s_registry "am_jni_s_registry"
  ((tab c-ptr) (nn i64) (name c-ptr) (vt i64) (reg i64) (alias i64)) -> i64)
(extern-c b_embed_vt "am_jni_b_embed_vt" () -> i64)
(extern-c b_embed_alias "am_jni_b_embed_alias" () -> i64)
(extern-c j_pending "am_jni_b_pending" ((env i64)) -> i64)
(extern-c j_str_len "am_jni_b_str_len" ((env i64) (ss i64)) -> i64)
(extern-c j_str_utflen "am_jni_b_str_utflen" ((env i64) (ss i64)) -> i64)
(extern-c j_str_utf_region "am_jni_b_str_utf_region" ((env i64) (ss i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c app_reg "am_app_register_aot" ((aa i64) (vt i64)) -> i32)

;; i64 address as an opaque pointer; sign-extend a 32-bit result.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))

;; Locked dense AOT registry step: register when reg is nonzero, else look up name with
;; the embedded fallback vt and alias. Mirrors lookup_aot_vtable.
(def- b-registry ((name c-ptr) (vt i64) (reg i64) (alias i64)) -> i64
  (if (= (b_lock) 0) (return (if (= reg 0) 0 -1)))
  (let ((rc i64 (s_registry am_jni_b_aot_tab (* 16 144) name vt reg alias)))
    (b_unlock)
    (return rc)))

;; Register one AOT vtable under a name (called by generated AOT modules at load).
(def am_jni_register_aot_vtable ((name c-ptr) (vt i64)) -> i32 (attrs (visibility default))
  (return (call-leaf b-registry name vt 1 (b_embed_alias))))

(def Java_com_alien_touch_AlienJniBridge_nativeRegisterAot
  ((env c-ptr) (cls c-ptr) (hh i64) (mod c-ptr)) -> i32 (attrs (visibility default))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (!= st 0) (return st))
      (if (= app 0) (return 0))
      (return (call-leaf reg-run env app (bit-and hh 4294967295) mod)))))

;; Read the module name into the C stack buffer and bind its vtable on an acquired slot.
(def- reg-run ((env i64) (app i64) (idx i64) (mod i64)) -> i64
  (local-buf nb 128)
  (return (call-leaf reg-bind nb env app idx mod)))

;; Bind a name already shaped for the registry, reading it first when Java supplied one.
(def- reg-bind ((nb (slice u8 mut) :borrowed) (env i64) (app i64) (idx i64) (mod i64)) -> i64
  (if (and (!= mod 0) (= (call-leaf read-name nb env mod) 0))
    (progn (b_release idx) (return -1)))
  (return (call-leaf reg-lookup nb app idx)))

;; Look up the stack name under the slot lock and register its vtable.
(def- reg-lookup ((nb (slice u8 mut) :borrowed) (app i64) (idx i64)) -> i64
  (let ((vt i64 0))
    (if (!= (b_lock) 0)
      (progn (set! vt (s_registry am_jni_b_aot_tab (* 16 144) nb (b_embed_vt) 0 (b_embed_alias))) (b_unlock)))
    (let ((rc i64 (if (= vt 0) -1 (call-leaf as-i32 (app_reg app vt)))))
      (b_release idx)
      (return rc))))

;; Read a bounded modified-UTF-8 name into nb (NUL-terminated). Returns 1 on success.
(def- read-name ((nb (slice u8 mut) :borrowed) (env i64) (mod i64)) -> i64
  (let ((cl i64 (j_str_len env mod)))
    (let ((ul i64 (if (and (= (j_pending env) 0) (>= cl 0) (< cl 128)) (j_str_utflen env mod) -1)))
      (if (or (!= (j_pending env) 0) (= (s_check_args 4 cl ul 0 0) 0)) (return 0))
      (if (> cl 0)
        (progn
          (j_str_utf_region env mod 0 cl nb)
          (if (!= (j_pending env) 0) (return 0))))
      (if (and (>= ul 0) (< ul 128)) (put! nb ul 0))
      (return 1))))
