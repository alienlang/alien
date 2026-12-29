;;; Android JNI handle transitions, marshalling and the sequence of calls of every native method.
;;; Operations are numbered by the enum of ampk_jni.c: 0 tokenize, 1 prefill, 2 logits, 3 token bytes, 4 image, 5 VAD,
;;; 6 sample, 7 audio, 8 VAD reset, 9 append, 10 reset, 11 open, 12 close and 13 decode. The text table has a row of five
;;; diagnostics for each, argument, buffer, runtime error, missing result and full, but decode shares that of sample.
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
      ;; The table is exactly 1024 bytes, so this unsigned bound covers every 16-byte slot.
      ;; The first line rejects any slice whose length is not exactly 1024, hence (u<= off 1008)
      ;; proves every access inside [0, 1024). A shorter slice returns 0 at once.
      (while (u<= off 1008)
        (if (and (= (load-u64 slots off) 0) (= (load-u32 slots (+ off 12)) 0))
          (let ((g i64 (load-u32 slots (+ off 8))))
            (if (< g 16777215)
              (progn
                (put-u64! slots off arg)
                (put-u32! slots (+ off 8) (+ g 1))
                (return (bit-or (shl (+ g 1) 7) (+ (shr off 4) 1)))))))
        (set! off (+ off 16)))
      (return -3)))
  ;; Acquire (1), close (2), release (3). Reject high bits before decoding the generation.
  (let ((idx i64 (- (bit-and arg 127) 1)) (gen i64 (shr arg 7)))
    ;; Keep the unsigned slot proof on its own branch before generation checks can form a conditional compare.
    (if (u>= idx 64) (return 0))
    (if (or (= gen 0) (> gen 16777215) (u> op 3)) (return 0))
    (let ((off i64 (shl idx 4)))
      ;; Same admitted table as above: (u<= off 1008) with idx < 64 proves [off, off+16) inside [0, 1024).
      (if (u<= off 1008)
        (let ((model i64 (load-u64 slots off)) (busy i64 (load-u32 slots (+ off 12))))
          (if (or (= model 0) (!= gen (load-u32 slots (+ off 8))) (!= busy (if (= op 3) 1 0)))
            (return 1))
          (if (= op 2) (put-u64! slots off 0) (put-u32! slots (+ off 12) (if (= op 1) 1 0)))
          (return model))))
    (return 0)))

;; Copy a path of n bytes from a direct buffer and terminate it. A capacity of -2 stands for a missing buffer.
(def ampk_jni_path ((p i64) (cap i64) (dst (slice u8 mut)) (n i64) (threads i64) (weights i64) (ceiling i64)) -> i64
  (if (or (= cap -2) (<= n 0) (>= n 4096) (< threads 0) (< weights 0) (< ceiling 0)) (return -1))
  (if (or (= p 0) (slice-null? dst) (< cap n) (<= (len dst) n)) (return -2))
  (let ((src (slice u8) (slice-from-addr p n)))
    (let ((i i64 0))
      (while (and (< i n) (>= i 0) (< i (len src)) (< i (len dst)))
        (let ((c i64 (at src i)))
          (if (= c 0) (return -2))
          (put! dst i c))
        (set! i (+ i 1)))
      (if (!= i n) (return -2))))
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

;; One native method call, mirrored by jni_call in ampk_jni.c. C sets the words up to out, makes the calls and stores what each
;; returns in rc. The rest from script on is private. It ends with the 64 bytes of an ampk_open_opts, from weights on.
(struct-layout JniCall
  (op u64) (handle i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)
  (temperature u64) (top_k u64) (top_p u64) (min_p u64) (penalty u64) (seed u64)
  (env c-ptr) (mutex c-ptr) (error c-ptr) (path c-ptr) (in c-ptr) (out c-ptr)
  (rc i64) (result i64)
  (arg0 i64) (arg1 i64) (arg2 i64) (arg3 i64) (arg4 i64) (arg5 i64) (arg6 i64) (arg7 i64) (arg8 i64)
  (script i64) (phase i64) (last i64) (move i64) (outcome i64) (text i64)
  (in_p c-ptr) (in_cap i64) (out_p c-ptr) (out_cap i64) (cap i64)
  (model c-ptr) (code i32) (message c-ptr) (data c-ptr) (n u64) (value i32) (prob u32)
  (weights i32) (max_ctx u32) (threads i32) (backend u32) (ceiling u64) (margin u64) (no_avail u32) (no_pin u32)
  (max_input u32) (tier c-ptr) (policy u32))

;; The live handle table. Only ampk_jni_step uses it, while C holds the mutex.
(static-buf AMPK_JNI_SLOTS 1024)

;; Fill the options from the Java arguments, length, threads, weights, ceiling and the two flags, and copy the path.
(def- jni-open ((k (slice u8 mut)) (path (slice u8 mut))) -> i64
  (let ((threads i64 (field-get JniCall a1 k 0)) (weights i64 (field-get JniCall a2 k 0))
        (ceiling i64 (field-get JniCall a3 k 0)))
    (field-put! JniCall threads k 0 threads)
    (field-put! JniCall weights k 0 weights)
    (field-put! JniCall ceiling k 0 ceiling)
    (field-put! JniCall no_pin k 0 (if (= (field-get JniCall a4 k 0) 0) 0 1))
    (field-put! JniCall no_avail k 0 (if (= (field-get JniCall a5 k 0) 0) 0 1))
    (return (call-leaf ampk_jni_path (field-get JniCall in_p k 0) (field-get JniCall in_cap k 0) path
                       (field-get JniCall a0 k 0) threads weights ceiling))))

;; Check the arguments of an operation once its buffers are known. Negative results are those of ampk_jni_path and
;; ampk_jni_buffers.
(def- jni-check ((k (slice u8 mut)) (path (slice u8 mut)) (op i64)) -> i64
  (if (= op 11) (return (call-leaf jni-open k path)))
  (if (and (u> op 5) (!= op 7)) (return 0))
  (let ((checked i64 (call-leaf ampk_jni_buffers (if (= op 7) 1 op) (field-get JniCall out_p k 0)
                                (field-get JniCall out_cap k 0) (field-get JniCall in_p k 0) (field-get JniCall in_cap k 0)
                                (field-get JniCall a0 k 0) (field-get JniCall a1 k 0))))
    (field-put! JniCall cap k 0 checked)
    (return checked)))

;; Store the arguments of an action. Each is one word of the C ABI, whatever its type in the prototype of the callee. Most
;; actions take the model and up to three more words, w1 to w3.
(def- jni-marshal ((k (slice u8 mut)) (action i64)) -> i64
  (let* ((at i64 (slice-addr k)) (err i64 (+ at (offsetof JniCall code))) (value i64 (+ at (offsetof JniCall value)))
         (data i64 (+ at (offsetof JniCall data))) (in i64 (field-get JniCall in_p k 0))
         (out i64 (field-get JniCall out_p k 0)) (a i64 (field-get JniCall a0 k 0)) (b i64 (field-get JniCall a1 k 0))
         (w0 i64 (field-get JniCall model k 0)) (w1 i64 0) (w2 i64 0) (w3 i64 0))
    (cond
      ((= action 0)
       (set! w1 in) (set! w2 a) (set! w3 b)
       (field-put! JniCall arg4 k 0 out)
       (field-put! JniCall arg5 k 0 (field-get JniCall cap k 0))
       (field-put! JniCall arg6 k 0 value)
       (field-put! JniCall arg7 k 0 err))
      ((or (= action 1) (= action 7)) (set! w1 out) (set! w2 a) (set! w3 err))
      ((= action 2) (set! w1 value))
      ((= action 3) (set! w1 a) (set! w2 data) (set! w3 (+ at (offsetof JniCall n))))
      ((= action 4)
       (set! w1 in) (set! w2 (field-get JniCall in_cap k 0)) (set! w3 a)
       (field-put! JniCall arg4 k 0 b)
       (field-put! JniCall arg5 k 0 (field-get JniCall a2 k 0))
       (field-put! JniCall arg6 k 0 data)
       (field-put! JniCall arg7 k 0 value)
       (field-put! JniCall arg8 k 0 err))
      ((= action 5) (set! w1 in) (set! w2 (+ at (offsetof JniCall prob))) (set! w3 err))
      ((or (= action 6) (= action 13)) (set! w1 (+ at (offsetof JniCall temperature))) (set! w2 value) (set! w3 err))
      ((= action 8) (set! w1 err))
      ((or (= action 9) (= action 10)) (set! w1 a) (set! w2 err))
      ((= action 11)
       (set! w0 (field-get JniCall path k 0)) (set! w1 (+ at (offsetof JniCall weights)))
       (set! w2 (+ at (offsetof JniCall model))) (set! w3 err))
      ((or (= action 14) (= action 15)) (set! w0 (field-get JniCall mutex k 0)))
      ((= action 16) (set! w0 out) (set! w1 (field-get JniCall data k 0)) (set! w2 (field-get JniCall n k 0)))
      ((= action 17)
       (set! w0 (field-get JniCall error k 0)) (set! w1 160) (set! w2 (field-get JniCall text k 0))
       (set! w3 (field-get JniCall message k 0)))
      ;; Close (12) and the probe (24) take the model alone, or for the latter a null address for the number of logits.
      ((and (>= action 18) (< action 24))
       (set! w0 (field-get JniCall env k 0))
       (set! w1 (if (< action 21) (field-get JniCall in k 0) (field-get JniCall out k 0)))))
    (field-put! JniCall arg0 k 0 w0)
    (field-put! JniCall arg1 k 0 w1)
    (field-put! JniCall arg2 k 0 w2)
    (field-put! JniCall arg3 k 0 w3)
    (return 0)))

;; Keep what the last call returned, when it was one of the JNIEnv functions that read a buffer. JNI allows neither of the
;; other two while an exception is pending. Both are then skipped, and the call is refused as for a null reference. Returns
;; the rest of the script.
(def- jni-buffer ((k (slice u8 mut)) (last i64) (script i64)) -> i64
  (let ((rc i64 (field-get JniCall rc k 0)))
    (cond
      ((or (= last 18) (= last 21)) (if (!= (bit-and rc 255) 0) (return (shr script 10))))
      ((= last 19) (field-put! JniCall in_p k 0 rc))
      ((= last 20) (field-put! JniCall in_cap k 0 rc))
      ((= last 22) (field-put! JniCall out_p k 0 rc))
      ((= last 23) (field-put! JniCall out_cap k 0 rc))))
  (return script))

;; Next call of a native method, as an index of calls in ampk_jni.c with its arguments from arg0 on, or 21 when the method
;; returns result. An action below 14 is the runtime function of that operation. The others are LOCK (14), UNLOCK (15), COPY
;; (16), REPORT (17), and ExceptionCheck, GetDirectBufferAddress and GetDirectBufferCapacity for in (18 to 20) and for out
;; (21 to 23). PROBE (24) asks whether logits exist and DONE is 25. Asking for UNLOCK also makes the handle transition.
;; script holds the actions already decided, five bits each from the lowest. Once it is empty, phase tells what has just
;; finished: nothing (0), the buffers (1), a handle transition (2), the logits probe (3) or a runtime call (4). text is the
;; diagnostic, as an index of ampk_jni_text, or -1 for none.
(def ampk_jni_step ((k (slice u8 mut)) (path (slice u8 mut))) -> i64
  (if (or (slice-null? k) (< (len k) (sizeof JniCall))) (return 21))
  ;; An unknown operation has no action, and must not reach the handle table.
  (if (u> (field-get JniCall op k 0) 13) (return 21))
  (let ((script i64 (call-leaf jni-buffer k (field-get JniCall last k 0) (field-get JniCall script k 0)))
        (phase i64 (field-get JniCall phase k 0)) (action i64 0))
    ;; A missing buffer keeps the capacity -2, which is distinct from the -1 of one that is not direct.
    (if (and (= script 0) (= phase 0))
      (progn
        (field-put! JniCall in_cap k 0 -2)
        (field-put! JniCall out_cap k 0 -2)
        (if (!= (field-get JniCall out k 0) 0) (set! script (+ 21 (* 32 (+ 22 (* 32 23))))))
        (if (!= (field-get JniCall in k 0) 0) (set! script (+ 18 (* 32 (+ 19 (* 32 (+ 20 (* 32 script))))))))
        (set! phase 1)
        (field-put! JniCall phase k 0 1)))
    (if (= script 0)
      (let* ((op i64 (field-get JniCall op k 0)) (row i64 (* (if (= op 13) 6 op) 5)) (transition i64 (+ 14 (* 32 15)))
             (done i64 (+ 17 (* 32 25))) (release i64 (+ 17 (* 32 (+ 14 (* 32 (+ 15 (* 32 25)))))))
             ;; Errors of prefill, VAD, audio, append, resets and close stay positive. Those of a value or a new handle
             ;; are negative.
             (status i64 (bit-and (shr 0x17a2 op) 1)))
        ;; Release the lease after the next transition, and fail without a diagnostic, unless decided below.
        (field-put! JniCall move k 0 3)
        (field-put! JniCall result k 0 (- (* 2 status) 1))
        (field-put! JniCall text k 0 -1)
        (set! script done)
        (cond
          ((= phase 1)
           ;; Close goes straight to its handle. Everything else has arguments to check first.
           (let ((checked i64 (call-leaf jni-check k path op)))
             (cond
               ((< checked 0) (field-put! JniCall text k 0 (- (- row checked) 1)))
               ((= op 11) (field-put! JniCall phase k 0 4) (set! script op))
               (t
                (field-put! JniCall move k 0 (if (= op 12) 2 1))
                (field-put! JniCall phase k 0 2)
                (set! script transition)))))
          ((= phase 2)
           (let ((outcome i64 (field-get JniCall outcome k 0)))
             (cond
               ((= op 11)
                (field-put! JniCall result k 0 outcome)
                ;; A failed install takes the text of a full table.
                (if (< outcome 0)
                  (progn (field-put! JniCall text k 0 (+ row 4)) (set! script (+ 12 (* 32 done))))))
               ((u<= outcome 1)
                ;; Row 12 has the texts of a malformed and of a stale handle. Close leaves out the first.
                (if (or (= outcome 1) (!= op 12)) (field-put! JniCall text k 0 (+ 60 outcome))))
               (t
                (field-put! JniCall model k 0 outcome)
                (cond
                  ((= op 12) (field-put! JniCall result k 0 0) (set! script (+ 12 (* 32 done))))
                  (t
                   (field-put! JniCall phase k 0 4)
                   (set! script op)
                   (if (= row 30)
                     (progn
                       (put-u32! k (offsetof JniCall value) 4294967295)
                       (slice-sub sampling k (offsetof JniCall temperature) 48)
                       ;; Without logits the unsupported-model or readiness error of the runtime takes precedence.
                       (if (!= (call-leaf ampk_jni_sampling sampling) 0)
                         (progn (field-put! JniCall phase k 0 3) (set! script 24)))))))))))
          ((= phase 3)
           (field-put! JniCall text k 0 row)
           (set! script release)
           (if (= (field-get JniCall rc k 0) 0) (progn (field-put! JniCall phase k 0 4) (set! script op))))
          (t
           ;; Logits come back as an address. Every other call returns an int, whose upper half is undefined.
           (let ((rc i64 (field-get JniCall rc k 0)) (n i64 (field-get JniCall value k 0)) (bytes i64 0))
             (if (= op 2)
               (progn (field-put! JniCall data k 0 rc) (set! rc 0))
               (set! rc (sar (shl rc 32) 32)))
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
                   (field-put! JniCall phase k 0 2)
                   (set! script transition))
                  ((= op 5) (field-put! JniCall data k 0 (+ (slice-addr k) (offsetof JniCall prob))) (set! bytes 4))
                  ((and (>= op 2) (<= op 4))
                   (if (= op 3) (set! n (field-get JniCall n k 0)))
                   (set! bytes (call-leaf ampk_jni_bytes (field-get JniCall data k 0) n (field-get JniCall out_cap k 0)
                                          (if (= op 3) 1 4)))
                   (field-put! JniCall result k 0 (if (< bytes 0) -1 n))
                   (if (< bytes 0) (field-put! JniCall text k 0 (- (+ row 2) bytes)))))
                (if (> bytes 0)
                  (progn (field-put! JniCall n k 0 bytes) (set! script (+ 16 (* 32 release))))))))))))
    (field-put! JniCall script k 0 (shr script 5))
    (set! action (bit-and script 31))
    (field-put! JniCall last k 0 action)
    (if (>= action 25) (return 21))
    ;; UNLOCK follows LOCK, so C holds the mutex now.
    (if (= action 15)
      (field-put! JniCall outcome k 0
                  (call-leaf ampk_jni_slot AMPK_JNI_SLOTS (field-get JniCall handle k 0) (field-get JniCall move k 0))))
    (call-leaf jni-marshal k action)
    (return (cond ((= action 24) 2) ((> action 20) (- action 3)) (t action)))))
