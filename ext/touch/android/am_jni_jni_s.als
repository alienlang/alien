;;; ext/touch/android/am_jni_jni_s.als -- JNI transfer helpers of the AlienTouch Android JNI
;;; bridge: exception checks, array lengths, throws, byte copies in and out, receipt and
;;; staged-response publication. Function-by-function port of jni_pending, jni_arr_len,
;;; throw_java_exception, copy_in_bytes_slice, pack_receipts, write_receipts, copy_out_bytes
;;; of am_jni_bridge.c (at 46c344637e); am_jni_finish_s.als publishes staged turns.
;;;
;;; JNI functions are reached through a typed mirror of struct JNINativeInterface_ at the
;;; real slot numbers (6, 14, 23, 164, 168, 171, 176, 200, 204, 208, 211, 212, 221, 228),
;;; called via call-fn-ptr exactly like the iOS host calls its Ops table. Transfer buffers
;;; keep the C model's stack fast paths and heap fallbacks, so fixed-size work can't fail
;;; on allocation and only genuinely variable copies can report OOM.
;;;
;;; Envelope sizes and field offsets come from ext/touch/core/am_layouts.als (joined via
;;; compile_layout.aln), so none are guessed. Limits match the C pins and the leaf.
;;;
;;; Compile joined with am_layouts.als, --allow-extern-c --allow-static-mut -O2 --verify-ir.
;;; Test hooks: copy_in_bytes_slice and pack_receipts keep their C ABI and symbol names.

;; Mirror of struct JNINativeInterface_ at the real JNI slot numbers. Unused slots are pads.
(struct-layout JniTable
  (pad00 (array u8 48))
  (find_class (c-fn ((env i64) (name i64)) -> i64))
  (pad07 (array u8 56))
  (throw_new (c-fn ((env i64) (cls i64) (msg i64)) -> i32))
  (pad15 (array u8 64))
  (delete_local (c-fn ((env i64) (ref i64)) -> void))
  (pad24 (array u8 1120))
  (str_len (c-fn ((env i64) (ss i64)) -> i32))
  (pad165 (array u8 24))
  (str_utflen (c-fn ((env i64) (ss i64)) -> i32))
  (pad169 (array u8 16))
  (arr_len (c-fn ((env i64) (arr i64)) -> i32))
  (pad172 (array u8 32))
  (new_bytes (c-fn ((env i64) (nn i64)) -> i64))
  (pad177 (array u8 184))
  (get_bytes (c-fn ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (pad201 (array u8 24))
  (get_longs (c-fn ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (pad205 (array u8 24))
  (set_bytes (c-fn ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (pad209 (array u8 16))
  (set_ints (c-fn ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (set_longs (c-fn ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (pad213 (array u8 64))
  (str_utf_region (c-fn ((env i64) (ss i64) (off i64) (nn i64) (buf c-ptr :borrowed)) -> void))
  (pad222 (array u8 48))
  (exc_check (c-fn ((env i64)) -> i32)))

(static-data s-iae (array u8 35) (106 97 118 97 47 108 97 110 103 47 73 108 108 101 103 97 108 65 114 103 117 109 101 110 116 69 120 99 101 112 116 105 111 110 0))
(static-data s-oom (array u8 27) (106 97 118 97 47 108 97 110 103 47 79 117 116 79 102 77 101 109 111 114 121 69 114 114 111 114 0))
(static-data s-msg0 (array u8 46) (70 97 105 108 101 100 32 116 111 32 97 108 108 111 99 97 116 101 32 98 121 116 101 91 93 32 102 111 114 32 115 116 97 103 101 100 32 114 101 115 112 111 110 115 101 0))
(static-data s-msg1 (array u8 43) (73 110 118 97 108 105 100 32 111 117 116 77 101 116 97 32 98 117 102 102 101 114 32 102 111 114 32 115 116 97 103 101 100 32 114 101 115 112 111 110 115 101 0))
(static-data s-msg2 (array u8 61) (73 110 118 97 108 105 100 32 111 117 116 82 101 99 101 105 112 116 115 32 98 117 102 102 101 114 32 102 111 114 32 115 116 97 103 101 100 32 80 65 84 67 72 95 80 69 78 68 73 78 71 32 114 101 115 112 111 110 115 101 0))
(static-data s-msg3 (array u8 36) (83 116 97 103 101 100 32 114 101 115 112 111 110 115 101 32 112 97 121 108 111 97 100 32 101 120 99 101 101 100 115 32 99 97 112 0))
(static-data s-outlen (array u8 34) (111 117 116 76 101 110 32 109 117 115 116 32 98 101 32 97 32 110 111 110 45 110 117 108 108 32 105 110 116 91 49 43 93 0))
(const-ptr-table am_jni_j_strs ((static-addr s-iae) (static-addr s-oom) (static-addr s-msg0)
                                (static-addr s-msg1) (static-addr s-msg2) (static-addr s-msg3)
                                (static-addr s-outlen)))

(extern-c c_malloc "malloc" ((nn u64)) -> c-ptr)
(extern-c c_free "free" ((pp i64)) -> void)
(extern-c c_memset "memset" ((pp i64) (vv i32) (nn u64)) -> c-ptr)
(extern-c s_check_len "am_jni_s_check_len" ((mm i64) (aa i64) (bb i64) (cc i64)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c s_pack_receipts "am_jni_s_pack_receipts"
  ((dst c-ptr) (cap i64) (envb i64) (elen i64) (ev i64) (rv i64) (ak i64)) -> i64)

;; i64 address as an opaque pointer.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))

;; Sign-extend a 32-bit C/JNI result, and mask a 32-bit unsigned one.
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))
(def- as-u32 ((vv i64)) -> i64 (return (bit-and vv 4294967295)))

;; The JNI function table behind a JNIEnv*.
(def- jni-table ((env i64)) -> (ptr JniTable)
  (let ((ep (ptr u64) (ptr-cast (call-leaf as-ptr env) (ptr u64))))
    (return (ptr-cast (call-leaf as-ptr (ptr-load-u64 ep 0)) (ptr JniTable)))))

;; 1 when a Java exception is pending.
(def- jni-pending ((env i64)) -> i64
  (let ((rr i64 (call-fn-ptr (field-get JniTable exc_check (call-leaf jni-table env)) env)))
    (return (if (= (bit-and rr 255) 0) 0 1))))

;; Length of a Java array, or -1 on null, failure, or a pending exception.
(def- jni-arr-len ((env i64) (arr i64)) -> i64
  (if (= arr 0) (return -1))
  (let ((nn i64 (call-leaf as-i32 (call-fn-ptr (field-get JniTable arr_len (call-leaf jni-table env)) env arr))))
    (return (if (= (call-leaf jni-pending env) 0) nn -1))))

;; Throw a Java exception unless one is already pending. cls_nm and msg are addresses.
(def- throw-exc ((env i64) (cls_nm i64) (msg i64)) -> i64
  (if (= (call-leaf jni-pending env) 0)
    (let ((cc i64 (call-fn-ptr (field-get JniTable find_class (call-leaf jni-table env)) env cls_nm)))
      (if (!= cc 0)
        (progn
          (if (= (call-leaf jni-pending env) 0)
            (call-fn-ptr (field-get JniTable throw_new (call-leaf jni-table env)) env cc msg))
          (call-fn-ptr (field-get JniTable delete_local (call-leaf jni-table env)) env cc)))))
  (return 0))

;; Checked length of one Java byte range, 0 for an empty copy, or a negative status.
;; Splitting length from fill keeps a caller's stack scratch in a register.
(def am_jni_b_copy_len ((env i64) (arr i64) (req_len i64) (mode i64) (max_bb i64)) -> i64
  (return (s_check_len mode (call-leaf jni-arr-len env arr) req_len max_bb)))

;; Fill a checked nonzero range into caller scratch when it fits, else a fresh heap
;; block, exactly like the C copy. The buffer goes to out and the return value is only
;; the signed status (0, -7 on OOM, or -1 when JNI left an exception pending, freeing a
;; heap block it made): an AArch64 MTE/TBI tagged heap pointer has its top bits set and
;; would read as a negative status if the two shared one word. Out is cleared first, so
;; no failure path leaves a stale pointer behind.
(def am_jni_b_copy_fill ((env i64) (arr i64) (ln i64) (sbuf c-ptr) (scap i64) (out i64)) -> i64
  (call-leaf put-word out 0)
  (if (and (!= sbuf 0) (<= ln scap))
    (progn
      (call-fn-ptr (field-get JniTable get_bytes (call-leaf jni-table env)) env arr 0 ln sbuf)
      (if (!= (call-leaf jni-pending env) 0) (return -1))
      (call-leaf put-word out sbuf)
      (return 0)))
  (let ((buf c-ptr (c_malloc ln)))
    (if (= buf 0) (return -7))
    (call-fn-ptr (field-get JniTable get_bytes (call-leaf jni-table env)) env arr 0 ln buf)
    (if (= (call-leaf jni-pending env) 0) (progn (call-leaf put-word out buf) (return 0)))
    (c_free buf)
    (return -1)))

;; C ABI test hook over the two calls above. Out words are cleared first, and caller
;; scratch isn't freed on any path.
(def copy_in_bytes_slice ((env i64) (arr i64) (req_len i64) (mode i64) (max_bb i64) (sbuf c-ptr)
                           (scap i64) (out_buf i64) (out_len i64)) -> i32
  (call-leaf clear-outs out_buf out_len)
  (let ((ln i64 (call-leaf am_jni_b_copy_len env arr req_len mode max_bb)))
    (if (<= ln 0) (return (if (< ln 0) ln 0)))
    (let ((rc i64 (call-leaf am_jni_b_copy_fill env arr ln sbuf scap out_buf)))
      (if (!= rc 0) (return rc))
      (call-leaf put-word out_len ln)
      (return 0))))

;; Store one pointer word through an out slot.
(def- put-word ((out i64) (vv i64)) -> i64
  (ptr-put-u64! (ptr-cast (call-leaf as-ptr out) (ptr u64 mut)) 0 vv)
  (return 0))

;; Clear and publish the test hook's out words.
(def- clear-outs ((out_buf i64) (out_len i64)) -> i64
  (ptr-put-u64! (ptr-cast (call-leaf as-ptr out_buf) (ptr u64 mut)) 0 0)
  (ptr-put-u64! (ptr-cast (call-leaf as-ptr out_len) (ptr u64 mut)) 0 0)
  (return 0))
;; Count (null dst, zero cap) or pack the three receipt spans of a patch envelope.
(def pack_receipts ((pp i64) (dst c-ptr) (cap i64)) -> i32
  (if (= pp 0) (return (s_pack_receipts dst cap 0 (sizeof AmPatchEnvelope) 0 0 0)))
  (let ((ep (ptr u64) (ptr-cast (call-leaf as-ptr pp) (ptr u64))))
    (return (s_pack_receipts dst cap pp (sizeof AmPatchEnvelope)
                             (ptr-load-u64 ep (shr (offsetof AmPatchEnvelope consumed_async) 3))
                             (ptr-load-u64 ep (shr (offsetof AmPatchEnvelope committed_text_revs) 3))
                             (ptr-load-u64 ep (shr (offsetof AmPatchEnvelope committed_scroll_acks) 3))))))

;; Publish the receipt span into out_r (nullable). Returns 1 on success. Receipts keep
;; the C stack path through 128 words and use the heap only past it.
(def am_jni_b_write_receipts ((env i64) (out_r i64) (pp i64)) -> i64
  (if (= out_r 0) (return 1))
  (let ((tw i64 (call-leaf as-i32 (call-leaf pack_receipts pp 0 0))))
    (if (<= tw 0) (return (if (= tw 0) 1 0)))
    (if (< (call-leaf jni-arr-len env out_r) tw) (return 0))
    (if (<= tw 128) (return (call-leaf receipts-stack env out_r pp tw)))
    (let ((buf c-ptr (c_malloc (* tw 4))))
      (if (= buf 0) (return 0))
      (let ((ok i64 (call-leaf receipts-fill env out_r pp tw buf)))
        (c_free buf)
        (return ok)))))

;; One pointer word of an envelope.
(def- env-word ((pp i64) (off i64)) -> i64
  (return (ptr-load-u64 (ptr-cast (call-leaf as-ptr pp) (ptr u64)) (shr off 3))))

;; Stack receipt buffer for the common case.
(def- receipts-stack ((env i64) (out_r i64) (pp i64) (tw i64)) -> i64
  (local-buf buf 512)
  (let ((ok i64 (if (= (call-leaf as-i32 (s_pack_receipts buf tw pp (sizeof AmPatchEnvelope)
                             (call-leaf env-word pp (offsetof AmPatchEnvelope consumed_async))
                             (call-leaf env-word pp (offsetof AmPatchEnvelope committed_text_revs))
                             (call-leaf env-word pp (offsetof AmPatchEnvelope committed_scroll_acks)))) tw) 1 0)))
    (if (= ok 1) (call-fn-ptr (field-get JniTable set_ints (call-leaf jni-table env)) env out_r 0 tw buf))
    (return (if (and (= ok 1) (= (call-leaf jni-pending env) 0)) 1 0))))

;; Heap receipt buffer past the stack cap.
(def- receipts-fill ((env i64) (out_r i64) (pp i64) (tw i64) (buf c-ptr)) -> i64
  (let ((ok i64 (if (= (call-leaf as-i32 (call-leaf pack_receipts pp buf tw)) tw) 1 0)))
    (if (= ok 1) (call-fn-ptr (field-get JniTable set_ints (call-leaf jni-table env)) env out_r 0 tw buf))
    (return (if (and (= ok 1) (= (call-leaf jni-pending env) 0)) 1 0))))

;; Publish len bytes at src to buf (reused when it fits) or a fresh byte[], writing the
;; length to out_len when set. Returns the fresh array, or 0 on reuse/failure.
(def am_jni_b_copy_out ((env i64) (src c-ptr) (ln i64) (max_bb i64) (buf i64) (out_len i64)) -> i64
  (let ((bl i64 (if (= buf 0) -2 (call-leaf jni-arr-len env buf))))
    (let ((plan i64 (s_check_args 6 ln max_bb src bl)))
      (if (= plan 0) (return 0))
      (let ((out i64 (if (= plan 2) buf (call-fn-ptr (field-get JniTable new_bytes (call-leaf jni-table env)) env ln))))
        (if (= out 0) (return 0))
        (if (and (!= ln 0) (or (= plan 2) (= (call-leaf jni-pending env) 0)))
          (call-fn-ptr (field-get JniTable set_bytes (call-leaf jni-table env)) env out 0 ln src))
        (if (and (!= out_len 0) (= (call-leaf jni-pending env) 0))
          (call-leaf write-out-len env out_len ln))
        (if (= (call-leaf jni-pending env) 0) (return out))
        (if (= plan 1)
          (call-fn-ptr (field-get JniTable delete_local (call-leaf jni-table env)) env out))
        (return 0)))))

;; Write one u32 length into a Java int[1+]. Stack storage means a published payload
;; can't be reported with a stale zero length just because four bytes didn't allocate.
(def- write-out-len ((env i64) (out_len i64) (ln i64)) -> i64
  (local-buf tmp 4)
  (put-u32! tmp 0 ln)
  (call-fn-ptr (field-get JniTable set_ints (call-leaf jni-table env)) env out_len 0 1 tmp)
  (return 0))

;; Staged-publication throw: IllegalArgumentException for ek 1/2, else OutOfMemoryError.
(def am_jni_b_throw_staged ((env i64) (ek i64)) -> i64
  (return (call-leaf throw-exc env (table-ref am_jni_j_strs (if (or (= ek 1) (= ek 2)) 0 1))
                       (table-ref am_jni_j_strs (+ 2 ek)))))

;; Cross-module JNI primitives, so the bridge, registry and V2 modules share one table.
(def am_jni_b_pending ((env i64)) -> i64 (return (call-leaf jni-pending env)))
(def am_jni_b_arr_len ((env i64) (arr i64)) -> i64 (return (call-leaf jni-arr-len env arr)))
(def am_jni_b_set_longs ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64
  (call-fn-ptr (field-get JniTable set_longs (call-leaf jni-table env)) env arr off nn buf)
  (return (call-leaf jni-pending env)))
(def am_jni_b_set_ints ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64
  (call-fn-ptr (field-get JniTable set_ints (call-leaf jni-table env)) env arr off nn buf)
  (return (call-leaf jni-pending env)))
(def am_jni_b_get_longs ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64
  (call-fn-ptr (field-get JniTable get_longs (call-leaf jni-table env)) env arr off nn buf)
  (return (call-leaf jni-pending env)))
(def am_jni_b_get_bytes ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64
  (call-fn-ptr (field-get JniTable get_bytes (call-leaf jni-table env)) env arr off nn buf)
  (return (call-leaf jni-pending env)))
(def am_jni_b_str_len ((env i64) (ss i64)) -> i64
  (return (call-leaf as-i32 (call-fn-ptr (field-get JniTable str_len (call-leaf jni-table env)) env ss))))
(def am_jni_b_str_utflen ((env i64) (ss i64)) -> i64
  (return (call-leaf as-i32 (call-fn-ptr (field-get JniTable str_utflen (call-leaf jni-table env)) env ss))))
(def am_jni_b_str_utf_region ((env i64) (ss i64) (off i64) (nn i64) (buf c-ptr)) -> i64
  (call-fn-ptr (field-get JniTable str_utf_region (call-leaf jni-table env)) env ss off nn buf)
  (return (call-leaf jni-pending env)))
(def am_jni_b_throw_msg ((env i64) (cls_nm i64) (msg i64)) -> i64
  (return (call-leaf throw-exc env cls_nm msg)))
(def am_jni_b_throw_outlen ((env i64)) -> i64
  (return (call-leaf throw-exc env (table-ref am_jni_j_strs 0) (table-ref am_jni_j_strs 6))))
