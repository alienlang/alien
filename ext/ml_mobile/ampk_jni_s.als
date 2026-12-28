;;; Android JNI handle transitions and marshalling.
;;; The bridge operation enum and the text table both use rows of five
;;; diagnostics: argument, buffer, runtime error, missing result, and full.

(def ampk_jni_slot ((slots (slice u8 mut)) (arg i64) (op i64)) -> i64
  (if (or (slice-null? slots) (!= (len slots) 1024)) (return 0))
  ;; Install (0): reserve the lowest free slot. Pointer words 0 and 1 are lookup sentinels.
  (if (= op 0)
    (let ((off i64 0))
      (if (u<= arg 1) (return -1))
      (while (and (>= off 0) (<= off 1008) (<= (+ off 16) (len slots)))
        (let ((g i64 (load-u32 slots (+ off 8))))
          (if (and (= (load-u64 slots off) 0) (= (load-u32 slots (+ off 12)) 0) (< g 16777215))
            (progn
              (put-u64! slots off arg)
              (put-u32! slots (+ off 8) (+ g 1))
              (return (bit-or (shl (+ g 1) 7) (+ (shr off 4) 1))))))
        (set! off (+ off 16)))
      (return -3)))
  ;; Acquire (1), close (2), release (3). Reject high bits before decoding the generation.
  (let ((idx i64 (- (bit-and arg 127) 1)) (gen i64 (shr arg 7)))
    (if (or (u>= idx 64) (= gen 0) (> gen 16777215) (u> op 3)) (return 0))
    (let ((off i64 (shl idx 4)))
      (if (and (>= off 0) (<= off 1008) (<= (+ off 16) (len slots)))
        (let ((model i64 (load-u64 slots off)) (busy i64 (load-u32 slots (+ off 12))))
          (if (or (= model 0) (!= gen (load-u32 slots (+ off 8))) (!= busy (if (= op 3) 1 0)))
            (return 1))
          (if (= op 2) (put-u64! slots off 0) (put-u32! slots (+ off 12) (if (= op 1) 1 0)))
          (return model))))
    (return 0)))

(def ampk_jni_path ((src (slice u8)) (dst (slice u8 mut)) (n i64) (threads i64) (weights i64) (ceiling i64)) -> i64
  (if (or (= (len src) -2) (<= n 0) (>= n 4096) (< threads 0) (< weights 0) (< ceiling 0)) (return -1))
  (if (or (slice-null? src) (slice-null? dst) (< (len src) n) (<= (len dst) n)) (return -2))
  (let ((i i64 0))
    (while (and (< i n) (>= i 0) (< i (len src)) (< i (len dst)))
      (let ((c i64 (at src i)))
        (if (= c 0) (return -2))
        (put! dst i c))
      (set! i (+ i 1)))
    (if (!= i n) (return -2)))
  (put! dst n 0)
  (return 0))

;; Bound the thread-local JNI diagnostic, including the trailing NUL.
(def ampk_jni_error ((dst (slice u8 mut)) (msg (slice u8))) -> i64
  (if (or (slice-null? dst) (<= (len dst) 0)) (return 0))
  (let ((i i64 0))
    (if (not (slice-null? msg))
      (while (and (>= i 0) (< i (len msg)) (< i (- (len dst) 1)))
        (put! dst i (at msg i))
        (set! i (+ i 1))))
    (if (and (>= i 0) (< i (len dst))) (put! dst i 0))
    (return i)))

(def ampk_jni_buffers ((op i64) (p i64) (cap i64) (src i64) (scap i64) (n i64) (flags i64)) -> i64
  ;; 0 tokenize, 1 prefill/audio, 2 logits, 3 token bytes, 4 image, 5 VAD.
  (if (or (u> op 5) (= cap -2) (and (>= op 4) (= scap -2))
          (and (= op 0) (or (< n 0) (< flags 0))) (and (= op 1) (<= n 0))) (return -1))
  (if (or (= p 0) (< cap 0) (and (!= op 3) (!= (bit-and p 3) 0))) (return -2))
  (if (= op 0)
    (let ((limit i64 (shr cap 2)))
      (if (and (> n 0) (or (= src 0) (< scap n))) (return -2))
      (return (if (> limit 2147483647) 2147483647 limit))))
  (if (and (= op 1) (> n (shr cap 2))) (return -2))
  (if (and (>= op 4) (or (= src 0) (< scap 0))) (return -2))
  (if (and (= op 5) (or (< cap 4) (< scap 2048) (!= (bit-and src 3) 0))) (return -2))
  (return 0))

;; Checked byte count for the C ABI memcpy. Only an empty token may have no backing bytes. Check the unsigned size_t against INT32_MAX before multiplying or narrowing to jint.
(def ampk_jni_bytes ((src i64) (n i64) (cap i64) (width i64)) -> i64
  (if (and (= width 4) (or (= src 0) (<= n 0))) (return -1))
  (if (or (and (!= width 1) (!= width 4)) (u> n 2147483647) (and (!= n 0) (= src 0))) (return -2))
  (let ((size i64 (* n width)))
    (return (if (> size cap) -2 size))))

;; Status methods preserve any signed runtime error; value methods negate it in 64 bits.
(def ampk_jni_result ((rc i64) (value i64) (status i64)) -> i64
  (return
    (cond
      ((!= status 0) rc)
      ((= rc 0) value)
      (t (- 0 rc)))))

(def ampk_jni_sampling ((s (slice u8))) -> i64
  (if (or (slice-null? s) (< (len s) 48)) (return 1))
  (let ((temp i64 (load-u64 s 0)) (top i64 (load-u64 s 16)) (minp i64 (load-u64 s 24))
        (penalty i64 (load-u64 s 32)) (one i64 4607182418800017408))
    ;; temperature == 0 or [0.001,100], top_p in (0,1], min_p in [0,1], penalty in [1,10].
    (if (or (and (!= (shl temp 1) 0) (or (< temp 4562254508917369340) (> temp 4636737291354636288)))
            (> (load-u32 s 8) 2147483647) (<= top 0) (> top one)
            (and (!= (shl minp 1) 0) (u> minp one)) (< penalty one) (> penalty 4621819117588971520))
      (return 1))
    (return 0)))

;; Transition with a bridge diagnostic. Install returns a handle, acquire and
;; close return a model address, and the release return is discarded.
(def ampk_jni_transition ((slots (slice u8 mut)) (arg i64) (op i64)) -> (values i64 i64)
  ;; Diagnostic layout is named and statically pinned in ampk_jni.c: five causes,
  ;; OPEN=11, HANDLE=12. Install uses OPEN/FULL; lookup uses HANDLE/ARGUMENT or BUFFER.
  (let ((model i64 (call-leaf ampk_jni_slot slots arg op)) (open_row i64 (* 11 5)) (handle_row i64 (* 12 5)))
    (if (= op 0) (return (values model (if (u<= (- model 1) 2147483646) -1 (+ open_row 4)))))
    (if (or (= op 3) (u> model 1)) (return (values model -1)))
    (return
      (values 0
        (cond
          ((= model 1) (+ handle_row 1))
          ((= op 2) -1)
          (t handle_row))))))

;; Check the bridge's direct buffers. A negative result is the complemented diagnostic row.
(def ampk_jni_prepare ((op i64) (p i64) (cap i64) (src i64) (scap i64) (n i64) (flags i64)) -> i64
  (if (or (u<= op 5) (= op 7))
    (let ((checked i64 (call-leaf ampk_jni_buffers (if (= op 7) 1 op) p cap src scap n flags)))
      (return (if (< checked 0) (- checked (* op 5)) checked))))
  (return 0))

;; Translate runtime output into the JNI return and a copy plan. The second word
;; is a positive byte count, zero, or the complemented diagnostic row on failure.
;; C performs the copy while the model's buffer is still leased.
(def ampk_jni_reply ((op i64) (rc i64) (value i64) (data i64) (n i64) (cap i64)) -> (values i64 i64)
  (let ((status i64 (if (or (= op 1) (= op 5) (>= op 7)) 1 0)))
    (if (!= rc 0)
      (return (values (call-leaf ampk_jni_result rc value status)
                      (- 0 (+ (* op 5) 3)))))
    (if (and (>= op 2) (<= op 4))
      (let ((count i64 (if (= op 3) n value))
            (width i64 (if (= op 3) 1 4)))
        (let ((bytes i64 (call-leaf ampk_jni_bytes data count cap width)))
          (if (< bytes 0) (return (values -1 (+ (- 0 (* op 5)) (- bytes 3)))))
          (return (values count bytes)))))
    (return (values (call-leaf ampk_jni_result 0 value status) (if (= op 5) 4 0)))))

;; Copy and validate the path, then fill the non-default members of the
;; zero-initialized LP64 ampk_open_opts supplied by the bridge.
(def ampk_jni_open_path ((src (slice u8)) (dst (slice u8 mut)) (opts (slice u8 mut)) (n i64)
                        (threads i64) (weights i64) (ceiling i64) (no_pin i64) (no_avail i64)) -> i64
  ;; OPEN/ARGUMENT and OPEN/BUFFER share the layout pinned above and in C.
  (let ((open_row i64 (* 11 5)) (rc i64 (call-leaf ampk_jni_path src dst n threads weights ceiling)))
    (if (!= rc 0) (return (- rc open_row)))
    (if (or (slice-null? opts) (< (len opts) 40)) (return (- 0 (+ open_row 1)))))
  (put-u32! opts 0 weights)
  (put-u32! opts 8 threads)
  (put-u64! opts 16 ceiling)
  (put-u32! opts 32 (if (= no_avail 0) 0 1))
  (put-u32! opts 36 (if (= no_pin 0) 0 1))
  (return 0))
