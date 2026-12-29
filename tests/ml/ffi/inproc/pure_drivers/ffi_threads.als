;;; tests/ml/ffi/inproc/pure_drivers/ffi_threads.als
;;; Threads that use the in-process runtime at the same time, for m11_inproc_gpu_ffi_cabi_test.aln: eight workers over four
;;; sessions against prepared inputs and expected outputs, then eight traffic threads next to one that creates and destroys
;;; sessions and one that polls a session while it is destroyed. A foreign thread cannot run Alien code with a heap, so this is
;;; Typed Alien-S. Every thread owns its buffers, each of exactly the size the runtime is told, so a sanitizer or Memcheck sees
;;; an access past them. Counts of errors go back to the caller.
;;;
;;; m11_inproc_gpu_ffi_test.aln joins base.als, this file and the values of the RT_FFI_ macros, and names the imports below
;;; alien_ml_ffi_NAME.

(extern-leaf ml_create "ml_gpu_create" ((backend i64) (device i32) (threads i32)) -> i64)
(extern-leaf ml_destroy "ml_destroy" ((st i64)) -> i32)
(extern-leaf ml_exec "ml_exec_cmd" ((st i64) (cmd i64) (len i64) (reply i64) (cap i64)) -> i64)
(extern-leaf ml_sync "ml_cuda_sync" ((st i64)) -> i32)
(extern-leaf ml_stats "ml_stats" ((st i64) (handles i64) (bytes i64) (limit i64)) -> i32)
(extern-leaf ml_free "ml_free" ((st i64) (h i64)) -> i32)
(extern-leaf ml_upload "ml_upload" ((st i64) (dtype i32) (src i64) (n i64) (h i64)) -> i32)
(extern-leaf ml_upload_direct "ml_upload_direct" ((st i64) (h i64) (src i64) (bytes i64)) -> i32)
(extern-leaf ml_upload_multi "ml_upload_multi" ((st i64) (n i32) (dtypes i64) (srcs i64) (numels i64) (hs i64)) -> i32)
(extern-leaf ml_download "ml_download" ((st i64) (h i64) (dst i64) (cap i64) (bytes i64)) -> i32)
(extern-leaf ml_download_multi "ml_download_multi" ((st i64) (n i32) (hs i64) (dsts i64) (caps i64) (bytes i64)) -> i32)

;; Set once the polling thread shall stop.
(static-i64 stop 0 :atomic)

;; 1 when a runtime call failed.
(def- bad ((rc i64)) -> i64 (return (if (= rc (call-leaf k_rt_ffi_ok)) 0 1)))

;; ---- Requests ----

;; Sends the text from cmd to end and returns the length of the reply, or 0 for a failed call. The buffer of cap bytes starts as
;; 0x5a. The length must fit it, and the only terminator must stand right behind that many bytes.
(def- ask ((st i64) (cmd i64) (end i64) (reply i64) (cap i64)) -> i64
  (call-leaf st8 end 0 0)
  (call-leaf c_memset reply 0x5a cap)
  (let ((n i64 (call-leaf ml_exec st cmd (- end cmd) reply cap)) (i i64 0))
    (if (or (<= n 0) (>= n cap)) (return 0))
    (while (< i n) (if (= (call-leaf ld8 reply i) 0) (return 0)) (set! i (+ i 1)))
    (return (if (= (call-leaf ld8 reply n) 0) n 0))))

;; 1 when the reply of n bytes starts with s and goes on.
(def- begins ((reply i64) (n i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (if (<= n (len s)) (return 0))
    (while (< i (len s)) (if (!= (call-leaf ld8 reply i) (at s i)) (return 0)) (set! i (+ i 1)))
    (return 1)))

;; Writes "VERB a b" at cmd and returns its end.
(def- binary ((cmd i64) (verb (slice u8)) (a i64) (b i64)) -> i64
  (return (call-leaf num (call-leaf txt (call-leaf num (call-leaf txt cmd verb) a) (bytes " ")) b)))

;; 1 when a handle whose top byte is 0xb4, like a tagged ARM64 address, comes back from text with every bit.
(def- keeps_tagged_handles () -> i64
  (let* ((p i64 (call-leaf marked 64)) (end i64 (call-leaf binary p (bytes "") 0xb400000000010000 0xb4ffffffffffffff)) (ok i64 0))
    (call-leaf st8 end 0 0)
    (if (and (= (call-leaf parsed p) 0xb400000000010000) (= (call-leaf parsed (+ p 21)) 0xb4ffffffffffffff)) (set! ok 1))
    (call-leaf c_free p)
    (return ok)))

;; ---- Workers ----

;; What a worker gets: its session, five arrays that start at its own part, its number of rounds, 1 for CUDA, and its count of
;; errors. The arrays are a, the values that replace a, b, and the two expected outputs; traffic has only a, b and one output.
(struct-layout Work (st u64) (a u64) (a2 u64) (b u64) (want u64) (want2 u64) (rounds u64) (cuda u64) (errs u64))
(def- get ((p i64) (off i64)) -> i64 (return (call-leaf ld64 (+ p off) 0)))
(def- put ((p i64) (off i64) (v i64)) -> void (call-leaf st64 (+ p off) 0 v))

;; Pairs of 64-bit words, for the arrays of the calls with two tensors.
(def- pair ((p i64) (x i64) (y i64)) -> i64 (call-leaf st64 p 0 x) (call-leaf st64 p 1 y) (return p))

;; Round it of a worker: uploads a and b together, replaces a, adds it to b, and downloads the sum and a together. ws is a block
;; of pairs, cmd holds 160 bytes and reply 256, and each output 32 floats. Returns the number of errors.
(def- worker_round ((w i64) (it i64) (ws i64) (cmd i64) (reply i64) (sum i64) (back i64)) -> i64
  (let* ((st i64 (call-leaf get w (offsetof Work st))) (off i64 (* it 128)) (hs i64 (+ ws 48)) (errs i64 0) (ha i64 0) (hb i64 0)
         (f32s i64 (call-leaf k_rt_ffi_f32)))
    (call-leaf pair ws (bit-or f32s (shl f32s 32)) 0)
    (call-leaf pair (+ ws 16) (+ (call-leaf get w (offsetof Work a)) off) (+ (call-leaf get w (offsetof Work b)) off))
    (call-leaf pair (+ ws 32) 32 32)
    (call-leaf pair hs 0 0)
    (if (= (call-leaf bad (call-leaf ml_upload_multi st 2 ws (+ ws 16) (+ ws 32) hs)) 1) (return 1))
    (set! ha (call-leaf ld64 hs 0))
    (set! hb (call-leaf ld64 hs 1))
    (set! errs (call-leaf bad (call-leaf ml_upload_direct st ha (+ (call-leaf get w (offsetof Work a2)) off) 128)))
    (if (= (call-leaf begins reply (call-leaf ask st cmd (call-leaf binary cmd (bytes "EW_BINARY add ") ha hb) reply 256)
                             (bytes "OK 1 ")) 0)
      (set! errs (+ errs 1))
      (let ((hc i64 (call-leaf parsed (+ reply 5))))
        (call-leaf c_memset sum 0x5a 128)
        (call-leaf c_memset back 0x5a 128)
        (call-leaf pair (+ ws 64) hc ha)
        (call-leaf pair (+ ws 80) sum back)
        (call-leaf pair (+ ws 96) 128 128)
        (if (or (= (call-leaf bad (call-leaf ml_download_multi st 2 (+ ws 64) (+ ws 80) (+ ws 96) 0)) 1)
                (= (call-leaf same sum (+ (call-leaf get w (offsetof Work want)) off) 128) 0)
                (= (call-leaf same back (+ (call-leaf get w (offsetof Work want2)) off) 128) 0))
          (set! errs (+ errs 1)))
        (set! errs (+ errs (call-leaf bad (call-leaf ml_free st hc))))))
    (set! errs (+ errs (call-leaf bad (call-leaf ml_sync st))))
    (if (or (= (call-leaf bad (call-leaf ml_free st ha)) 1) (= (call-leaf bad (call-leaf ml_free st hb)) 1)) (set! errs (+ errs 1)))
    (return errs)))

;; Thread body of a worker.
(def- worker ((w i64)) -> i64
  (let ((ws i64 (call-leaf zeros 112)) (cmd i64 (call-leaf raw 160)) (reply i64 (call-leaf raw 256)) (sum i64 (call-leaf raw 128))
        (back i64 (call-leaf raw 128)) (it i64 0) (errs i64 0))
    (while (< it (call-leaf get w (offsetof Work rounds)))
      (set! errs (+ errs (call-leaf worker_round w it ws cmd reply sum back)))
      (set! it (+ it 1)))
    (call-leaf put w (offsetof Work errs) errs)
    (call-leaf c_free ws) (call-leaf c_free cmd) (call-leaf c_free reply) (call-leaf c_free sum) (call-leaf c_free back)
    (return 0)))

;; ---- Traffic, churn and polling ----

;; Round it of a traffic thread: uploads a and b, multiplies them as 8 x 8 matrices on CUDA or adds them, and compares the 64
;; floats of the result. Returns the number of errors.
(def- traffic_round ((w i64) (it i64) (cmd i64) (reply i64) (out i64) (cell i64)) -> i64
  (let* ((st i64 (call-leaf get w (offsetof Work st))) (off i64 (* it 256)) (f32s i64 (call-leaf k_rt_ffi_f32)) (ha i64 0)
         (hb i64 0)
         (hc i64 0) (end i64 0) (errs i64 0) (up i64 0))
    (call-leaf st64 cell 0 0)
    (if (= (call-leaf bad (call-leaf ml_upload st f32s (+ (call-leaf get w (offsetof Work a)) off) 64 cell)) 0) (set! up 1))
    (set! ha (call-leaf ld64 cell 0))
    (call-leaf st64 cell 0 0)
    (if (= up 1)
      (if (= (call-leaf bad (call-leaf ml_upload st f32s (+ (call-leaf get w (offsetof Work b)) off) 64 cell)) 1) (set! up 0)))
    (set! hb (call-leaf ld64 cell 0))
    (if (= up 0)
      (progn
        (if (!= ha 0) (set! errs (call-leaf bad (call-leaf ml_free st ha))))
        (if (!= hb 0) (set! errs (+ errs (call-leaf bad (call-leaf ml_free st hb)))))
        (return (+ errs 1))))
    (if (= (call-leaf get w (offsetof Work cuda)) 1)
      (set! end (call-leaf txt (call-leaf binary cmd (bytes "GEMM ") ha hb) (bytes " 8 8 8 0 0")))
      (set! end (call-leaf binary cmd (bytes "EW_BINARY add ") ha hb)))
    (if (= (call-leaf begins reply (call-leaf ask st cmd end reply 160) (bytes "OK 1 ")) 1)
        (set! hc (call-leaf parsed (+ reply 5))))
    (call-leaf c_memset out 0x5a 256)
    (call-leaf st64 cell 0 -1)
    (if (or (= hc 0) (= (call-leaf bad (call-leaf ml_download st hc out 256 cell)) 1) (!= (call-leaf ld64 cell 0) 256)
            (= (call-leaf same out (+ (call-leaf get w (offsetof Work want)) off) 256) 0))
      (set! errs 1))
    (if (!= hc 0) (set! errs (+ errs (call-leaf bad (call-leaf ml_free st hc)))))
    (set! errs (+ errs (call-leaf bad (call-leaf ml_free st ha))))
    (return (+ errs (call-leaf bad (call-leaf ml_free st hb))))))

;; Thread body of a traffic thread.
(def- traffic ((w i64)) -> i64
  (let ((cmd i64 (call-leaf raw 160)) (reply i64 (call-leaf raw 160)) (out i64 (call-leaf raw 256)) (cell i64 (call-leaf raw 8))
        (it i64 0)
        (errs i64 0))
    (while (< it (call-leaf get w (offsetof Work rounds)))
      (set! errs (+ errs (call-leaf traffic_round w it cmd reply out cell)))
      (set! it (+ it 1)))
    (call-leaf put w (offsetof Work errs) errs)
    (call-leaf c_free cmd) (call-leaf c_free reply) (call-leaf c_free out) (call-leaf c_free cell)
    (return 0)))

;; Thread body that creates a session, gives it a tensor and an embedding table, and destroys it with both. Its Work has the
;; name of the backend as a and the device as b.
(def- churn ((w i64)) -> i64
  (let ((v i64 (call-leaf raw 32)) (cmd i64 (call-leaf raw 64)) (reply i64 (call-leaf raw 128)) (cell i64 (call-leaf raw 8))
        (i i64 0) (st i64 0)
        (end i64 0) (errs i64 0))
    (while (< i 8) (call-leaf stf v i (i64->f32 (+ i 1))) (set! i (+ i 1)))
    (set! i 0)
    (while (< i (call-leaf get w (offsetof Work rounds)))
      (set! i (+ i 1))
      (set! st (call-leaf ml_create (call-leaf get w (offsetof Work a)) (call-leaf get w (offsetof Work b)) 1))
      (if (= st 0) (progn (set! errs (+ errs 1)) (continue)))
      (set! errs (+ errs (call-leaf bad (call-leaf ml_upload st (call-leaf k_rt_ffi_f32) v 8 cell))))
      (set! end (call-leaf txt cmd (bytes "DYN_EMB_CREATE 16 4 f32 lru 0.01 3")))
      (if (= (call-leaf begins reply (call-leaf ask st cmd end reply 128) (bytes "OK ")) 0)
        (set! errs (+ errs 1)))
      (set! errs (+ errs (call-leaf bad (call-leaf ml_destroy st)))))
    (call-leaf put w (offsetof Work errs) errs)
    (call-leaf c_free v) (call-leaf c_free cmd) (call-leaf c_free reply) (call-leaf c_free cell)
    (return 0)))

;; 1 unless a call on a session that is being destroyed succeeded or found it closed.
(def- unexpected ((rc i64)) -> i64
  (return (if (or (= rc (call-leaf k_rt_ffi_ok)) (= rc (call-leaf k_rt_ffi_e_closed))) 0 1)))

;; Thread body that polls its session until stop is set.
(def- poller ((w i64)) -> i64
  (let ((st i64 (call-leaf get w (offsetof Work st))) (live i64 (call-leaf raw 8)) (errs i64 0))
    (while (= (static-atomic-load stop) 0)
      (set! errs (+ errs (call-leaf unexpected (call-leaf ml_sync st))))
      (set! errs (+ errs (call-leaf unexpected (call-leaf ml_stats st live 0 0)))))
    (call-leaf put w (offsetof Work errs) errs)
    (call-leaf c_free live)
    (return 0)))

(static-data bodies (array u64 4) ((leaf-addr worker) (leaf-addr traffic) (leaf-addr churn) (leaf-addr poller)) :ro)

;; ---- Starting and joining ----

;; Starts thread i of ths with body kind and record i of works. Returns 1 when it runs.
(def- start ((ths i64) (works i64) (i i64) (kind i64)) -> i64
  (if (or (< kind 0) (> kind 3)) (return 0))
  (return (if (= (call-leaf t_create (+ ths (* i 8)) 0 (table-ref bodies kind) (+ works (* i (sizeof Work)))) 0) 1 0)))

;; Joins thread i of ths and returns its count of errors.
(def- finish ((ths i64) (works i64) (i i64)) -> i64
  (let ((lost i64 (call-leaf t_join (call-leaf ld64 ths i) 0)))
    (return (+ (if (= lost 0) 0 1) (call-leaf get (+ works (* i (sizeof Work))) (offsetof Work errs))))))

;; Starts eight threads of body kind over the four sessions at sts. Thread i gets part i of each array, rounds * bytes long.
;; Returns how many run; it stops at the first that does not.
(def- start_eight ((ths i64) (works i64) (kind i64) (sts i64) (a i64) (a2 i64) (b i64) (want i64) (want2 i64) (rounds i64)
                   (bytes i64) (cuda i64))
    -> i64
  (let ((i i64 0) (w i64 works) (off i64 0))
    (while (< i 8)
      (set! w (+ works (* i (sizeof Work))))
      (set! off (* (* i rounds) bytes))
      (call-leaf put w (offsetof Work st) (call-leaf ld64 sts (bit-and i 3)))
      (call-leaf put w (offsetof Work a) (+ a off))
      (call-leaf put w (offsetof Work a2) (+ a2 off))
      (call-leaf put w (offsetof Work b) (+ b off))
      (call-leaf put w (offsetof Work want) (+ want off))
      (call-leaf put w (offsetof Work want2) (+ want2 off))
      (call-leaf put w (offsetof Work rounds) rounds)
      (call-leaf put w (offsetof Work cuda) cuda)
      (if (= (call-leaf start ths works i kind) 0) (return i))
      (set! i (+ i 1)))
    (return 8)))

;; Runs the eight workers and returns their errors, a thread that did not start included.
(def m11_run_tsan_workers ((sts i64) (a i64) (a2 i64) (b i64) (want i64) (want2 i64) (rounds i32)) -> i32
  (let ((ths i64 (call-leaf raw 64)) (works i64 (call-leaf zeros (* 8 (sizeof Work)))) (n i64 0) (i i64 0) (errs i64 0))
    (if (= (call-leaf keeps_tagged_handles) 0) (set! errs 1))
    (set! n (call-leaf start_eight ths works 0 sts a a2 b want want2 rounds 128 0))
    (if (< n 8) (set! errs (+ errs 1)))
    (while (< i n) (set! errs (+ errs (call-leaf finish ths works i))) (set! i (+ i 1)))
    (call-leaf c_free ths) (call-leaf c_free works)
    (return errs)))

;; Runs the traffic, churn and polling threads, destroys the polled session under the poller, and returns all errors.
(def m11_run_hammer_threads ((sts i64) (backend i64) (cuda i32) (a i64) (b i64) (want i64) (rounds i32) (churns i32)) -> i32
  (let* ((ths i64 (call-leaf raw 80)) (works i64 (call-leaf zeros (* 10 (sizeof Work)))) (c i64 (+ works (* 8 (sizeof Work))))
         (p i64 (+ c (sizeof Work))) (device i64 (if (= cuda 1) 0 -1)) (st i64 (call-leaf ml_create backend device 1)) (n i64 0)
           (i i64 0) (errs i64 0)
         (churning i64 0) (polling i64 0))
    (if (= st 0) (progn (call-leaf c_free ths) (call-leaf c_free works) (return 1)))
    (call-leaf put c (offsetof Work a) backend)
    (call-leaf put c (offsetof Work b) device)
    (call-leaf put c (offsetof Work rounds) churns)
    (call-leaf put p (offsetof Work st) st)
    (static-atomic-store! stop 0)
    (set! n (call-leaf start_eight ths works 1 sts a a b want want rounds 256 cuda))
    (if (= n 8) (set! churning (call-leaf start ths works 8 2)))
    (if (= churning 1) (set! polling (call-leaf start ths works 9 3)))
    (if (= polling 0) (set! errs 1))
    (while (< i n) (set! errs (+ errs (call-leaf finish ths works i))) (set! i (+ i 1)))
    (if (= churning 1) (set! errs (+ errs (call-leaf finish ths works 8))))
    (set! errs (+ errs (call-leaf bad (call-leaf ml_destroy st))))
    (static-atomic-store! stop 1)
    (if (= polling 1) (set! errs (+ errs (call-leaf finish ths works 9))))
    (call-leaf c_free ths) (call-leaf c_free works)
    (return errs)))
