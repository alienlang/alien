;;; Android JNI handle transitions, marshalling and the action sequence of every native call.
;;; Operations are numbered by the enum of ampk_jni.c, which pins them: OPEN is 11 and HANDLE, which only closes, is 12.
;;; The text table has a row of five diagnostics for each: argument, buffer, runtime error, missing result, and full.
;;; Compile with --allow-static-mut, because the live handle table is static storage of this file.

;; Handle transition on a table of 64 slots, each a model address, the generation of its handle and a busy flag. Returns the
;; new handle or the model address. A failed install returns a negative number, and a failed lookup 0 for a malformed
;; handle or 1 for a stale or busy one.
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

;; One native method call, mirrored by jni_call in ampk_jni.c.
(struct-layout JniCall
  (script i64) (phase i64) (handle i64) (move i64) (outcome i64) (rc i64) (result i64) (text i64)
  (op u32) (a i32) (b i32) (cap i32) (value i32) (prob u32)
  (in c-ptr) (in_cap i64) (out c-ptr) (out_cap i64) (model c-ptr) (code i32) (message c-ptr) (data c-ptr) (n u64))

;; ampk_open_opts at the start of jni_open. The path buffer follows it.
(struct-layout JniOpen
  (weights i32) (max_ctx u32) (threads i32) (backend u32) (ceiling u64) (margin u64) (no_avail u32) (no_pin u32)
  (max_input u32) (tier c-ptr) (policy u32))

;; The live handle table. Only ampk_jni_step uses it, while C holds the mutex.
(static-buf AMPK_JNI_SLOTS 1024)

;; Normalize the flags of the options and copy the path behind them.
(def- jni-open ((open (slice u8 mut)) (path (slice u8)) (n i64)) -> i64
  (if (or (slice-null? open) (< (len open) (+ (sizeof JniOpen) 4096))) (return -2))
  (field-put! JniOpen no_avail open 0 (if (= (field-get JniOpen no_avail open 0) 0) 0 1))
  (field-put! JniOpen no_pin open 0 (if (= (field-get JniOpen no_pin open 0) 0) 0 1))
  (slice-sub dst open (sizeof JniOpen) 4096)
  (return (call-leaf ampk_jni_path path dst n (field-get JniOpen threads open 0) (field-get JniOpen weights open 0)
                     (field-get JniOpen ceiling open 0))))

;; Next action of a native method call: an operation of ampk_jni.c, whose runtime call C then makes, or PROBE (13),
;; LOCK (14), COPY (15), DISCARD (16), REPORT (17), DONE (18), UNLOCK (19) or DECODE (22). Asking for UNLOCK also makes the
;; handle transition. script holds the actions already decided, five bits each from the lowest. Once it is empty, phase
;; tells what has just finished: nothing (0), a handle transition (1), the logits probe (2) or a runtime call (3). text is
;; the diagnostic, as an index of ampk_jni_text, or -1 for none.
(def ampk_jni_step ((k (slice u8 mut)) (arg (slice u8 mut)) (in (slice u8))) -> i64
  (if (or (slice-null? k) (< (len k) (sizeof JniCall))) (return 18))
  ;; An unknown operation has no action, and must not reach the handle table.
  (if (u> (field-get JniCall op k 0) 12) (return 18))
  (let ((script i64 (field-get JniCall script k 0)) (phase i64 (field-get JniCall phase k 0)) (action i64 0))
    (if (= script 0)
      (let* ((op i64 (field-get JniCall op k 0)) (row i64 (* op 5)) (transition i64 (+ 14 (* 32 19)))
             (done i64 (+ 17 (* 32 18))) (release i64 (+ 17 (* 32 (+ 14 (* 32 (+ 19 (* 32 18)))))))
             ;; Errors of prefill, VAD, audio, append, resets and close stay positive. Those of a value or a new handle
             ;; are negative.
             (status i64 (bit-and (shr 0x17a2 op) 1)))
        ;; Release the lease after the next transition, and fail without a diagnostic, unless decided below.
        (field-put! JniCall move k 0 3)
        (field-put! JniCall result k 0 (- (* 2 status) 1))
        (field-put! JniCall text k 0 -1)
        (set! script done)
        (cond
          ((= phase 0)
           ;; Close goes straight to its handle. Everything else has arguments to check first.
           (let ((checked i64 0))
             (cond
               ((= op 11) (set! checked (call-leaf jni-open arg in (field-get JniCall a k 0))))
               ((or (u<= op 5) (= op 7))
                (set! checked
                  (call-leaf ampk_jni_buffers (if (= op 7) 1 op) (field-get JniCall out k 0)
                             (field-get JniCall out_cap k 0) (field-get JniCall in k 0) (field-get JniCall in_cap k 0)
                             (field-get JniCall a k 0) (field-get JniCall b k 0)))
                (field-put! JniCall cap k 0 (bit-and checked 2147483647))))
             (cond
               ((< checked 0) (field-put! JniCall text k 0 (- (- row checked) 1)))
               ((= op 11) (field-put! JniCall phase k 0 3) (set! script op))
               (t
                (field-put! JniCall move k 0 (if (= op 12) 2 1))
                (field-put! JniCall phase k 0 1)
                (set! script transition)))))
          ((= phase 1)
           (let ((outcome i64 (field-get JniCall outcome k 0)))
             (cond
               ((= op 11)
                (field-put! JniCall result k 0 outcome)
                ;; A failed install takes the text of a full table.
                (if (< outcome 0)
                  (progn (field-put! JniCall text k 0 (+ row 4)) (set! script (+ 16 (* 32 done))))))
               ((u<= outcome 1)
                ;; Row 12 has the texts of a malformed and of a stale handle. Close leaves out the first.
                (if (or (= outcome 1) (!= op 12)) (field-put! JniCall text k 0 (+ 60 outcome))))
               (t
                (field-put! JniCall model k 0 outcome)
                (cond
                  ((= op 12) (field-put! JniCall result k 0 0) (set! script (+ 16 (* 32 done))))
                  (t
                   (field-put! JniCall phase k 0 3)
                   (set! script op)
                   (if (= op 6)
                     (progn
                       (put-u32! k (offsetof JniCall value) 4294967295)
                       ;; Without logits the unsupported-model or readiness error of the runtime takes precedence.
                       (if (!= (call-leaf ampk_jni_sampling arg) 0)
                         (progn (field-put! JniCall phase k 0 2) (set! script 13)))))))))))
          ((= phase 2)
           (field-put! JniCall text k 0 row)
           (set! script release)
           (if (= (field-get JniCall data k 0) 0) (progn (field-put! JniCall phase k 0 3) (set! script op))))
          (t
           (let ((rc i64 (field-get JniCall rc k 0)) (n i64 (field-get JniCall value k 0)) (bytes i64 0))
             (field-put! JniCall result k 0 (call-leaf ampk_jni_result rc n status))
             (if (!= op 11) (set! script release))
             (cond
               ((!= rc 0) (field-put! JniCall text k 0 (+ row 2)))
               (t
                ;; A successful call may leave a message, which must not explain an unusable result.
                (field-put! JniCall message k 0 0)
                (cond
                  ((= op 11)
                   (field-put! JniCall handle k 0 (field-get JniCall model k 0))
                   (field-put! JniCall move k 0 0)
                   (field-put! JniCall phase k 0 1)
                   (set! script transition))
                  ((= op 5) (field-put! JniCall data k 0 (+ (slice-addr k) (offsetof JniCall prob))) (set! bytes 4))
                  ((and (>= op 2) (<= op 4))
                   (if (= op 3) (set! n (field-get JniCall n k 0)))
                   (set! bytes (call-leaf ampk_jni_bytes (field-get JniCall data k 0) n (field-get JniCall out_cap k 0)
                                          (if (= op 3) 1 4)))
                   (field-put! JniCall result k 0 (if (< bytes 0) -1 n))
                   (if (< bytes 0) (field-put! JniCall text k 0 (- (+ row 2) bytes)))))
                (if (> bytes 0)
                  (progn (field-put! JniCall n k 0 bytes) (set! script (+ 15 (* 32 release))))))))))))
    (field-put! JniCall script k 0 (shr script 5))
    (set! action (bit-and script 31))
    ;; UNLOCK follows LOCK, so C holds the mutex now.
    (if (= action 19)
      (field-put! JniCall outcome k 0
                  (call-leaf ampk_jni_slot AMPK_JNI_SLOTS (field-get JniCall handle k 0) (field-get JniCall move k 0))))
    ;; a is nonzero for a decode.
    (if (and (= action 6) (!= (field-get JniCall a k 0) 0)) (set! action 22))
    (return action)))
