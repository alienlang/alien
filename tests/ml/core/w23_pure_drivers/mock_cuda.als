;;; tests/ml/core/w23_pure_drivers/mock_cuda.als -- Kernels of the mock CUDA driver through its public launch path: stable
;;; argsort, top-k, FP8 matmul rounding, activations, embedding tables with concurrent insertion, signaling NaN copies, jagged
;;; and HSTU edge shapes, scratch sizes, and injected sync failures.
;;;
;;; m15_wave3_fs_leaves_legacy_c_test.aln joins this file to prelude.als, links it with malloc_count.als, the Pure Alien
;;; libmock_cuda.so and the freestanding object of the mock, and runs it natively and under Memcheck and Helgrind. The old
;;; trapping-UBSan run covered only the mock's C shim, so the cutover drops it instead of pretending a second native run
;;; replaces it. Every buffer, scalar and parameter block has its own exact-size block. The exit status is the number of the step
;;; that failed, or 0.

(extern-leaf cu_init "cuInit" ((flags i64)) -> i64)
(extern-leaf cu_load "cuModuleLoadDataEx" ((m i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64)
(extern-leaf cu_function "cuModuleGetFunction" ((f i64) (m i64) (name i64)) -> i64)
(extern-leaf cu_unload "cuModuleUnload" ((m i64)) -> i64)
(extern-leaf cu_launch "cuLaunchKernel"
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (ps i64) (extra i64)) -> i64)
(extern-leaf cu_stream "cuStreamCreate" ((s i64) (flags i64)) -> i64)
(extern-leaf cu_stream_free "cuStreamDestroy_v2" ((s i64)) -> i64)
(extern-leaf cu_sync "cuStreamSynchronize" ((s i64)) -> i64)
(extern-leaf cu_begin "cuStreamBeginCapture_v2" ((s i64) (mode i64)) -> i64)
(extern-leaf cu_end "cuStreamEndCapture" ((s i64) (g i64)) -> i64)
(extern-leaf cu_instantiate "cuGraphInstantiateWithFlags" ((ge i64) (g i64) (flags i64)) -> i64)
(extern-leaf cu_replay "cuGraphLaunch" ((ge i64) (s i64)) -> i64)
(extern-leaf cu_graph_free "cuGraphDestroy" ((g i64)) -> i64)
(extern-leaf cu_exec_free "cuGraphExecDestroy" ((ge i64)) -> i64)
(extern-leaf fs_schema "mock_cu_fs_kernel_schema" ((name i64) (kinds i64) (n i64)) -> i64)
(extern-leaf fs_scratch "mock_cu_fs_kernel_scratch_bytes" ((name i64) (ps i64)) -> i64)
(extern-leaf fs_dispatch "mock_cu_fs_dispatch_kernel" ((name i64) (ps i64) (gx i64) (gz i64) (scratch i64)) -> i64)
(extern-leaf trk_beg "trk_beg" () -> i64)
(extern-leaf trk_end "trk_end" () -> i64)
(extern-leaf c_fmaf "fmaf" ((x f32) (y f32) (z f32)) -> f32)
(extern-leaf c_expf "expf" ((x f32)) -> f32)
(extern-leaf c_setenv "setenv" ((name i64) (v i64) (over i64)) -> i64)
(extern-leaf c_unsetenv "unsetenv" ((name i64)) -> i64)
(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (fn i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (ret i64)) -> i64)
(extern-leaf bar_init "pthread_barrier_init" ((b i64) (attr i64) (n i64)) -> i64)
(extern-leaf bar_wait "pthread_barrier_wait" ((b i64)) -> i64)
(extern-leaf bar_destroy "pthread_barrier_destroy" ((b i64)) -> i64)

;; Module, stream, and whether malloc_count.als sees the mock's allocations (not under every checker).
(static-i64 module 0)
(static-i64 stream 0)
(static-i64 hook 0)

;; Ends the process with status `step` unless ok.
(def- need ((ok i64) (step i64)) -> i64
  (if (= ok 0)
    (let* ((b i64 (call-leaf raw 64)) (e i64 (call-leaf app b (bytes "mock CUDA step "))))
      (set! e (call-leaf appd e step))
      (set! e (call-leaf app e (bytes " failed\n")))
      (call-leaf emit 2 b e)
      (call-leaf c_exit step)))
  (return ok))
;; need that a equals b.
(def- same ((a i64) (b i64) (step i64)) -> i64 (return (call-leaf need (if (= a b) 1 0) step)))
;; need that a CUDA call returned success.
(def- okay ((rc i64) (step i64)) -> i64 (return (call-leaf same (call-leaf sx rc) 0 step)))

;; ---- Typed blocks ----

(def- f1 ((a f32)) -> i64 (let ((p i64 (call-leaf raw 4))) (call-leaf stf p a) (return p)))
(def- f2 ((a f32) (b f32)) -> i64
  (let ((p i64 (call-leaf raw 8))) (call-leaf stf p a) (call-leaf stf (+ p 4) b) (return p)))
;; n copies of a float or a 64-bit word.
(def- fn_of ((n i64) (a f32)) -> i64
  (let ((p i64 (call-leaf raw (* n 4))) (i i64 0))
    (while (< i n) (call-leaf stf (+ p (* i 4)) a) (set! i (+ i 1)))
    (return p)))
(def- qn_of ((n i64) (a i64)) -> i64
  (let ((p i64 (call-leaf raw (* n 8))) (i i64 0))
    (while (< i n) (call-leaf st (+ p (* i 8)) a) (set! i (+ i 1)))
    (return p)))
(def- bytes2 ((a i64) (b i64)) -> i64
  (let ((p i64 (call-leaf raw 2))) (call-leaf stb p a) (call-leaf stb (+ p 1) b) (return p)))
;; Bits of float i, 1 if it is NaN, and 1 if it equals x.
(def- bits ((p i64) (i i64)) -> i64 (return (call-leaf ldw (+ p (* i 4)))))
(def- nan ((p i64) (i i64)) -> i64 (return (if (> (bit-and (call-leaf bits p i) 0x7fffffff) 0x7f800000) 1 0)))
(def- is ((p i64) (i i64) (x f32)) -> i64 (return (f32-eq (call-leaf ldf (+ p (* i 4))) x)))
(def- is2 ((p i64) (x f32) (y f32)) -> i64 (return (bit-and (call-leaf is p 0 x) (call-leaf is p 1 y))))
;; 1 if float i is within tol of x.
(def- near ((p i64) (i i64) (x f32) (tol f32)) -> i64
  (return (f32-le (f32-abs (f32- (call-leaf ldf (+ p (* i 4))) x)) tol)))

;; ---- Kernel parameters. Each push makes a cell of the parameter's size, and pack returns the array of cell addresses ----

(static-buf cells 512)
(static-i64 cells-n 0)
(def- cell ((p i64)) -> i64
  (put-u64! cells (* 8 (static-get cells-n)) p)
  (static-set! cells-n (+ (static-get cells-n) 1))
  (return p))
;; 64-bit parameters: addresses and int64_t.
(def- ap ((a i64)) -> i64 (return (call-leaf cell (call-leaf q1 a))))
(def- ap3 ((a i64) (b i64) (c i64)) -> i64 (call-leaf ap a) (call-leaf ap b) (return (call-leaf ap c)))
(def- ap6 ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64
  (call-leaf ap3 a b c) (return (call-leaf ap3 d e f)))
;; int32_t, or the bits of a float.
(def- ai ((a i64)) -> i64 (return (call-leaf cell (call-leaf w1 a))))
(def- ai3 ((a i64) (b i64) (c i64)) -> i64 (call-leaf ai a) (call-leaf ai b) (return (call-leaf ai c)))
(def- af ((a f32)) -> i64 (return (call-leaf cell (call-leaf f1 a))))
(def- pack () -> i64
  (let ((n i64 (static-get cells-n)) (i i64 0) (p i64 (call-leaf raw (* 8 (static-get cells-n)))))
    (while (< i n) (call-leaf st (+ p (* 8 i)) (load-u64 cells (* 8 i))) (set! i (+ i 1)))
    (static-set! cells-n 0)
    (return p)))

;; Kernel `name`.
(def- kernel ((name (slice u8)) (step i64)) -> i64
  (let ((box i64 (call-leaf zeroed 8)))
    (call-leaf okay (call-leaf cu_function box (static-get module) (call-leaf cstr name)) step)
    (return (call-leaf ld box))))
;; Launches f on a grid with the parameters ps, or with the pushed ones on a 1 x 1 x 1 grid.
(def- launch ((f i64) (gx i64) (gy i64) (gz i64) (ps i64) (step i64)) -> i64
  (return (call-leaf okay (call-leaf cu_launch f gx gy gz 1 1 1 0 (static-get stream) ps 0) step)))
(def- go ((f i64) (step i64)) -> i64 (return (call-leaf launch f 1 1 1 (call-leaf pack) step)))
;; Captures one launch. The result holds the graph and its executable.
(def- capture ((f i64) (gx i64) (gy i64) (gz i64) (ps i64) (step i64)) -> i64
  (let ((g i64 (call-leaf zeroed 16)))
    (call-leaf okay (call-leaf cu_begin (static-get stream) 0) step)
    (call-leaf launch f gx gy gz ps step)
    (call-leaf okay (call-leaf cu_end (static-get stream) g) step)
    (call-leaf okay (call-leaf cu_instantiate (+ g 8) (call-leaf ld g) 0) step)
    (return g)))
(def- replay ((g i64) (step i64)) -> i64
  (return (call-leaf okay (call-leaf cu_replay (call-leaf ld (+ g 8)) (static-get stream)) step)))
(def- uncapture ((g i64)) -> i64
  (call-leaf cu_exec_free (call-leaf ld (+ g 8)))
  (return (call-leaf cu_graph_free (call-leaf ld g))))
;; need that the mock asked for n bytes since trk_beg, where that can be seen.
(def- asked ((n i64) (step i64)) -> i64
  (let ((got i64 (call-leaf trk_end)))
    (if (= (static-get hook) 0) (return 0))
    (return (call-leaf same got n step))))

;; ---- Steps 10 to 15: sorting ----

(def- argsort () -> i64
  (let* ((f i64 (call-leaf kernel (bytes "alien_plan_argsort_i64_rank") 10)) (x i64 (call-leaf raw 48)) (o i64 (call-leaf zeroed 48))
         (want i64 (call-leaf raw 48)))
    (call-leaf st x 9223372036854775807) (call-leaf st (+ x 8) 5) (call-leaf st (+ x 16) -9223372036854775808)
    (call-leaf st (+ x 24) 5) (call-leaf st (+ x 32) -9223372036854775808) (call-leaf st (+ x 40) 5)
    (call-leaf ap3 x o 6) (call-leaf ai 0) (call-leaf ap 1)
    (call-leaf go f 11)
    (call-leaf st want 2) (call-leaf st (+ want 8) 4) (call-leaf st (+ want 16) 1)
    (call-leaf st (+ want 24) 3) (call-leaf st (+ want 32) 5) (call-leaf st (+ want 40) 0)
    (call-leaf okay (call-leaf c_memcmp o want 48) 12)
    (call-leaf ap3 x o 0) (call-leaf ai 0) (call-leaf ap 100000000)
    (return (call-leaf go f 12))))

;; Top-k puts NaN first, treats -0 as +0 and breaks ties by the lowest index.
(def- topk ((f i64)) -> i64
  (let ((x i64 (call-leaf raw 24)) (v i64 (call-leaf zeroed 16)) (idx i64 (call-leaf zeroed 32)) (g i64 0) (tp i64 (call-leaf zeroed 48)))
    (call-leaf sti x 0x80000000) (call-leaf sti (+ x 4) 0) (call-leaf stf (+ x 8) 1.0)
    (call-leaf sti (+ x 12) 0x7fc00000) (call-leaf stf (+ x 16) 1.0) (call-leaf stf (+ x 20) -2.0)
    (call-leaf ap3 x v idx) (call-leaf ai3 6 4 6)
    (set! g (call-leaf capture f 1 1 1 (call-leaf pack) 14))
    (call-leaf replay g 14)
    (call-leaf need (if (and (= (call-leaf nan v 0) 1) (= (call-leaf ld idx) 3) (= (call-leaf ld (+ idx 8)) 2)
                             (= (call-leaf ld (+ idx 16)) 4) (= (call-leaf ld (+ idx 24)) 0)) 1 0) 15)
    (call-leaf st (+ tp 24) 6) (call-leaf st (+ tp 40) 6)
    (call-leaf same (call-leaf fs_scratch (call-leaf cstr (bytes "alien_topk_f32_radix")) tp) 0 15)
    (call-leaf ap3 x v idx) (call-leaf ai3 6 0 6)
    (call-leaf go f 15)
    (return (call-leaf uncapture g))))
;; An empty x or z grid. `direct` launches, else a captured graph does.
(def- topk_grid ((f i64) (gx i64) (gz i64) (scratch i64) (g i64) (ps i64) (v i64) (idx i64)) -> i64
  (let ((runs i64 gx))
    (if (= runs 1) (progn (call-leaf stf v 0.0) (call-leaf st idx -1)) (progn (call-leaf stf v -5.0) (call-leaf st idx -2)))
    (call-leaf trk_beg)
    (if (= g 0) (call-leaf launch f gx 1 gz ps 15) (call-leaf replay g 15))
    (call-leaf asked scratch 15)
    (if (= runs 1) (return (call-leaf need (if (and (= (call-leaf is v 0 42.0) 1) (= (call-leaf ld idx) 27)) 1 0) 15)))
    (return (call-leaf need (if (and (= (call-leaf is v 0 -5.0) 1) (= (call-leaf ld idx) -2)) 1 0) 15))))
(def- topk_edges ((f i64)) -> i64
  (let ((x i64 (call-leaf zeroed 128)) (v i64 (call-leaf raw 4)) (idx i64 (call-leaf raw 8)) (ps i64 0) (g i64 0) (h i64 0))
    (call-leaf stf (+ x 108) 42.0)
    (call-leaf ap3 x v idx) (call-leaf ai3 32 1 32)
    (set! ps (call-leaf pack))
    (call-leaf topk_grid f 1 0 256 0 ps v idx)
    (call-leaf topk_grid f 0 1 0 0 ps v idx)
    (set! g (call-leaf capture f 1 1 0 ps 15))
    (call-leaf topk_grid f 1 0 256 g ps v idx)
    (set! h (call-leaf capture f 0 1 1 ps 15))
    (call-leaf topk_grid f 0 1 0 h ps v idx)
    (call-leaf uncapture h)
    (return (call-leaf uncapture g))))

;; ---- Steps 16 to 22: rounding ----

;; FP8 matmul: -1 + (1 + e)(1 - e) must come from one fused step. K = 0 writes zeros and never reads the null inputs.
(def- fp8 () -> i64
  (let* ((f i64 (call-leaf kernel (bytes "alien_fp8_qgemm") 16)) (e f32 0.0001220703125) (a f32 (f32+ 1.0 e)) (s f32 (f32- 1.0 e))
         (c i64 (call-leaf zeroed 4)))
    (call-leaf ap3 (call-leaf f2 -1.0 a) (call-leaf bytes2 0x38 0x38) (call-leaf f1 s)) (call-leaf ap c)
    (call-leaf ap3 1 1 2) (call-leaf ap 0) (call-leaf ai 0) (call-leaf ap 0)
    (call-leaf go f 17)
    (call-leaf need (call-leaf is c 0 (call-leaf c_fmaf a s (f32-neg s))) 17)
    (call-leaf sti c 0xdeadbeef)
    (call-leaf ap3 0 0 0) (call-leaf ap c) (call-leaf ap3 1 1 0) (call-leaf ap 0) (call-leaf ai 0) (call-leaf ap 0)
    (call-leaf go f 18)
    (return (call-leaf same (call-leaf bits c 0) 0 18))))

;; Activation, input bits, and the output bits for correctly rounded exp, erf and tanh, computed with 80-bit exp, erf and tanh.
(const-table Activations (array u32 15)
  (2 0xbf894863 0xbe8bfc91 3 0x3fe24600 0x3fd98cee 4 0xc0885c74 0xb79fcc58 4 0x39e75f29 0x39677405 5 0xc126efba 0x37f6dca1))
(def- activate ((f i64) (c i64) (r i64) (act i64) (step i64)) -> i64
  (call-leaf ap3 c 0 r) (call-leaf ap 1) (call-leaf ap 1) (call-leaf ai act) (call-leaf ap 0) (call-leaf ap 0)
  (return (call-leaf go f step)))
(def- activations () -> i64
  (let ((f i64 (call-leaf kernel (bytes "alien_pr_gemm_epi") 19)) (i i64 0) (c i64 (call-leaf raw 4)) (one i64 (call-leaf f1 1.0)))
    (while (< i 5)
      (call-leaf sti c (table-ref Activations (+ (* i 3) 1)))
      (call-leaf activate f c 0 (table-ref Activations (* i 3)) 20)
      (call-leaf same (call-leaf bits c 0) (table-ref Activations (+ (* i 3) 2)) 21)
      (set! i (+ i 1)))
    ;; Identity, ReLU and activation 6 pass a signaling NaN through.
    (set! i 0)
    (while (< i 3)
      (call-leaf sti c 0x7fa01234)
      (call-leaf activate f c (if (= i 2) one 0) (if (= i 2) 6 i) 22)
      (call-leaf same (call-leaf bits c 0) 0x7fa01234 22)
      (set! i (+ i 1)))
    (return 0)))

;; ---- Steps 23 to 31: embedding tables ----

;; Quantized lookup with 4-bit, 8-bit and FP8 rows.
(def- tbe_quant ((f i64) (w i64) (q i64) (qs i64) (width i64) (x f32) (y f32) (step i64)) -> i64
  (let ((out i64 (call-leaf zeroed 8)))
    (call-leaf ap6 w q (call-leaf q2 0 1) (call-leaf q1 0) (call-leaf q2 0 1) 0)
    (call-leaf ap out)
    (call-leaf ap6 1 1 2 1 1 qs)
    (call-leaf ai width) (call-leaf ai 0) (call-leaf ai3 1 1 1)
    (call-leaf go f step)
    (return (call-leaf need (call-leaf is2 out x y) step))))

;; Row offsets of 2^60 and more: insert two keys, give them slots, then accumulate their gradients.
(def- tbe_far () -> i64
  (let* ((fi i64 (call-leaf kernel (bytes "alien_pr_tbe_insert") 23)) (fa i64 (call-leaf kernel (bytes "alien_pr_tbe_assign") 23))
         (fc i64 (call-leaf kernel (bytes "alien_pr_tbe_accum") 23)) (big i64 1152921504606846976) (max i64 9223372036854775807)
         (ro i64 (call-leaf q2 big (+ big 4))) (ix i64 (call-leaf q2 0 3)) (bo i64 (call-leaf q2 0 2)) (keys i64 (call-leaf qn_of 8 -1))
         (vals i64 (call-leaf qn_of 8 -1)) (rows i64 (call-leaf raw 32)) (count i64 (call-leaf q1 0)) (g i64 (call-leaf zeroed 32)))
    (call-leaf ap6 ro ix bo keys 1 1) (call-leaf ap3 2 max 7) (call-leaf ai3 1 1 1)
    (call-leaf go fi 27)
    (call-leaf ap6 keys vals rows count 8 4) (call-leaf ap 0)
    (call-leaf go fa 27)
    (call-leaf same (call-leaf ld count) 2 27)
    (call-leaf ap6 ro ix bo 0 (call-leaf f2 3.0 6.0) keys) (call-leaf ap6 vals g 1 1 2 2) (call-leaf ap max) (call-leaf ap 7)
    (call-leaf ai 0) (call-leaf ai3 1 1 1)
    (call-leaf go fc 28)
    (return (call-leaf need (bit-and (call-leaf is2 g 3.0 6.0) (call-leaf is2 (+ g 8) 3.0 6.0)) 28))))

;; One of two streams that assign slots at the same time.
(struct-layout Assign (f u64) (s u64) (ps u64) (bar u64) (rc u64))
(def- assign_thread ((a i64)) -> i64
  (let ((s i64 (call-leaf ld (+ a (offsetof Assign s)))) (rc i64 0))
    (call-leaf bar_wait (call-leaf ld (+ a (offsetof Assign bar))))
    (set! rc (call-leaf sx (call-leaf cu_launch (call-leaf ld a) 1 1 1 1 1 1 0 s (call-leaf ld (+ a (offsetof Assign ps))) 0)))
    (set! rc (bit-or rc (call-leaf sx (call-leaf cu_sync s))))
    (call-leaf st (+ a (offsetof Assign rc)) rc)
    (return 0)))
;; One of eight streams that synchronize at the same time.
(struct-layout Sync (s u64) (bar u64) (ok u64))
(def- sync_thread ((a i64)) -> i64
  (call-leaf bar_wait (call-leaf ld (+ a (offsetof Sync bar))))
  (return (call-leaf st (+ a (offsetof Sync ok)) (if (= (call-leaf sx (call-leaf cu_sync (call-leaf ld a))) 0) 1 0))))
(const-ptr-table Bodies ((leaf-addr assign_thread) (leaf-addr sync_thread)))
(def- spawn ((body i64) (arg i64)) -> i64
  (let ((th i64 (call-leaf raw 8)))
    (call-leaf okay (call-leaf t_create th 0 (table-ref Bodies body) arg) 95)
    (return (call-leaf ld th))))
(def- barrier ((n i64)) -> i64
  (let ((b i64 (call-leaf raw 64))) (call-leaf okay (call-leaf bar_init b 0 n) 95) (return b)))

;; Assign block of a stream with keys k, k + 2, ... for rows that both streams share.
(def- assign_block ((f i64) (s i64) (k i64) (vals i64) (rows i64) (count i64) (claimed i64) (bar i64)) -> i64
  (let ((a i64 (call-leaf zeroed (sizeof Assign))) (keys i64 (call-leaf raw 16000)) (i i64 0))
    (while (< i 2000) (call-leaf st (+ keys (* i 8)) (+ k (* i 2))) (set! i (+ i 1)))
    (call-leaf ap6 keys vals rows count 2000 4000) (call-leaf ap claimed)
    (call-leaf st a f)
    (call-leaf st (+ a (offsetof Assign s)) s)
    (call-leaf st (+ a (offsetof Assign ps)) (call-leaf pack))
    (call-leaf st (+ a (offsetof Assign bar)) bar)
    (return a)))
;; 1 if the 2,000 slots in vals are in range and new, and hold their keys k, k + 2, ...
(def- slots_ok ((vals i64) (rows i64) (seen i64) (k i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i 2000)
      (set! s (call-leaf ld (+ vals (* i 8))))
      (if (or (< s 0) (>= s 4000)) (return 0))
      (if (or (= (call-leaf ldb (+ seen s)) 1) (!= (call-leaf ld (+ rows (* s 8))) (+ k (* i 2)))) (return 0))
      (call-leaf stb (+ seen s) 1)
      (set! i (+ i 1)))
    (return 1)))
(def- tbe_race ((f i64)) -> i64
  (let* ((box i64 (call-leaf zeroed 8)) (bar i64 (call-leaf barrier 2)) (v1 i64 (call-leaf zeroed 16000)) (v2 i64 (call-leaf zeroed 16000))
         (rows i64 (call-leaf zeroed 32000)) (count i64 (call-leaf q1 0)) (claimed i64 (call-leaf q1 0)) (seen i64 (call-leaf zeroed 4000))
         (a i64 0) (b i64 0) (ta i64 0) (tb i64 0))
    (call-leaf okay (call-leaf cu_stream box 0) 3)
    (set! a (call-leaf assign_block f (static-get stream) 10 v1 rows count claimed bar))
    (set! b (call-leaf assign_block f (call-leaf ld box) 11 v2 rows count claimed bar))
    (set! ta (call-leaf spawn 0 a))
    (set! tb (call-leaf spawn 0 b))
    (call-leaf t_join ta 0)
    (call-leaf t_join tb 0)
    (call-leaf bar_destroy bar)
    (call-leaf okay (call-leaf ld (+ a (offsetof Assign rc))) 29)
    (call-leaf okay (call-leaf ld (+ b (offsetof Assign rc))) 29)
    (call-leaf same (call-leaf ld count) 4000 29)
    (call-leaf same (call-leaf ld claimed) 4000 29)
    (call-leaf need (call-leaf slots_ok v1 rows seen 10) 29)
    (call-leaf need (call-leaf slots_ok v2 rows seen 11) 29)
    (return (call-leaf cu_stream_free (call-leaf ld box)))))

;; The leaf itself with a slot counter of `from`, which must give slot `from` and leave from + 1.
(def- assign_direct ((from i64) (limit i64)) -> i64
  (let ((v i64 (call-leaf q1 9)) (count i64 (call-leaf q1 from)) (ps i64 (call-leaf zeroed 56)))
    (call-leaf st ps (call-leaf q1 42)) (call-leaf st (+ ps 8) v) (call-leaf st (+ ps 16) (call-leaf q2 0 0))
    (call-leaf st (+ ps 24) count) (call-leaf st (+ ps 32) 1) (call-leaf st (+ ps 40) limit)
    (call-leaf fs_dispatch (call-leaf cstr (bytes "alien_pr_tbe_assign")) ps 1 1 (call-leaf zeroed 64))
    (call-leaf same (call-leaf ld count) (+ from 1) 30)
    (return (call-leaf same (call-leaf ld v) from 30))))

(def- tables () -> i64
  (let ((f i64 (call-leaf kernel (bytes "alien_pr_tbe_quant_fwd") 23)) (q i64 (call-leaf f2 0.5 1.0)) (w4 i64 (call-leaf raw 1))
        (acc i64 (call-leaf zeroed 4)))
    (call-leaf stb w4 0x21)
    (call-leaf tbe_quant f w4 q 1 4 1.5 2.0 24)
    (call-leaf tbe_quant f (call-leaf bytes2 2 4) q 2 8 2.0 3.0 25)
    (call-leaf tbe_quant f (call-leaf bytes2 0x38 0x40) (call-leaf f1 2.0) 2 9 2.0 4.0 26)
    (call-leaf tbe_far)
    (call-leaf tbe_race (call-leaf kernel (bytes "alien_pr_tbe_assign") 23))
    (call-leaf assign_direct 1152921504606846976 1152921504606846978)
    (call-leaf assign_direct -2 2)
    ;; Adagrad with a row count of 2^59.
    (call-leaf ap6 (call-leaf f2 1.0 2.0) acc (call-leaf q1 0) (call-leaf f2 0.5 0.5) (call-leaf q1 576460752303423488) 2)
    (call-leaf ap 1) (call-leaf ap 1)
    (call-leaf af 0.1) (call-leaf af 0.0001) (call-leaf af 0.0) (call-leaf af 0.5) (call-leaf ai 0)
    (call-leaf go (call-leaf kernel (bytes "alien_pr_tbe_adagrad") 23) 31)
    (return (call-leaf need (f32-gt (call-leaf ldf acc) 0.0) 31))))

;; ---- Steps 32 to 40: copies that keep signaling NaN bits, and 64-bit bounds ----

(def- jagged () -> i64
  (let* ((s1 i64 0x7fa01234) (s2 i64 0x7fa54321) (f i64 (call-leaf kernel (bytes "alien_plan_jagged_to_padded_f32") 32))
         (x i64 (call-leaf w1 s1)) (of i64 (call-leaf w2 0 1)) (out i64 (call-leaf zeroed 8)) (po i64 (call-leaf zeroed 4))
         (far i64 576460752303423488) (o i64 (call-leaf f1 -17.0)))
    (call-leaf ap3 x of out) (call-leaf ap 1) (call-leaf ap 1) (call-leaf ai3 1 2 0) (call-leaf ai s2)
    (call-leaf go f 34)
    (call-leaf same (call-leaf bits out 0) s1 34)
    (call-leaf same (call-leaf bits out 1) s2 34)
    (call-leaf ap3 (call-leaf f1 123.0) (call-leaf q2 0 far) o) (call-leaf ap 1) (call-leaf ap far) (call-leaf ai3 1 1 1) (call-leaf af -17.0)
    (call-leaf go f 34)
    (call-leaf need (call-leaf is o 0 123.0) 34)
    (call-leaf ap3 out of (call-leaf w1 0)) (call-leaf ap3 po 1 1) (call-leaf ai3 1 2 0)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_padded_to_jagged_f32") 32) 35)
    (return (call-leaf same (call-leaf bits po 0) s1 35))))

(def- nan_copies () -> i64
  (let* ((s1 i64 0x7fa01234) (s2 i64 0x7fa54321) (x i64 (call-leaf w1 s1)) (g i64 (call-leaf f1 0.0)) (one i64 (call-leaf f1 1.0))
         (o i64 (call-leaf zeroed 4)) (o2 i64 (call-leaf zeroed 8)))
    (call-leaf ap6 x g one o 1 1) (call-leaf af 0.1) (call-leaf af 0.00001) (call-leaf af 0.0)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_rowwise_adagrad_param_f32") 32) 36)
    (call-leaf same (call-leaf bits o 0) s1 36)
    (set! o (call-leaf zeroed 4))
    (call-leaf ap6 x g o 1 1 0) (call-leaf af 0.0)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_rowwise_adagrad_state_f32") 32) 37)
    (call-leaf same (call-leaf bits o 0) s1 37)
    (set! o (call-leaf zeroed 4))
    (call-leaf ap6 x one o 1 0 1)
    (call-leaf go (call-leaf kernel (bytes "alien_pr_interact_fwd") 32) 38)
    (call-leaf same (call-leaf bits o 0) s1 38)
    (call-leaf ap6 (call-leaf w2 s1 s2) x one o2 1 0) (call-leaf ap 2)
    (call-leaf go (call-leaf kernel (bytes "alien_pr_interact_bwd") 32) 38)
    (call-leaf same (call-leaf bits o2 0) s1 38)
    (return (call-leaf same (call-leaf bits o2 1) s2 38))))

(def- far_bounds () -> i64
  (let ((o i64 (call-leaf f1 5.0)) (max i64 9223372036854775807) (b i64 (call-leaf q2 9 9)) (x i64 (call-leaf w2 0x3fc00000 0x7fc00000)))
    ;; An embedding bag whose last offset exceeds the 2^60 indices reads nothing.
    (call-leaf ap6 (call-leaf f1 9.0) (call-leaf q1 0) (call-leaf q2 0 max) 0 o 1) (call-leaf ap 1) (call-leaf ap 1152921504606846976)
    (call-leaf ai3 1 0 0) (call-leaf ai 1) (call-leaf ai 1)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_embedding_bag_f32") 32) 33)
    (call-leaf same (call-leaf bits o 0) 0 33)
    (set! o (call-leaf zeroed 4))
    (call-leaf ap6 (call-leaf f1 123.0) (call-leaf q2 0 max) o 1 1 1) (call-leaf ap 1) (call-leaf ai 1) (call-leaf ai 0)
    (call-leaf go (call-leaf kernel (bytes "alien_pr_p2j_bsearch") 32) 39)
    (call-leaf need (call-leaf is o 0 123.0) 39)
    (call-leaf ap3 x (call-leaf f1 0.0) b) (call-leaf ap 2) (call-leaf ap -7) (call-leaf ai 0)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_bucketize_f32_i64") 32) 40)
    (call-leaf same (call-leaf ld b) 0 40)
    (return (call-leaf same (call-leaf ld (+ b 8)) -7 40))))

;; ---- Step 41: HSTU attention ----

;; Parameters of an HSTU kernel: inputs x and offsets of; outputs o, y and z; total tokens n; dimensions a, b and c; bias mode m.
(def- hstu ((x i64) (of i64) (o i64) (y i64) (z i64) (n i64) (a i64) (b i64) (c i64) (m i64)) -> i64
  (call-leaf ap6 x x x of 0 o) (call-leaf ap3 y z n)
  (call-leaf ai3 a b c) (call-leaf ai3 m 0 0) (call-leaf ai3 0 2 0) (call-leaf ai3 0 0 0) (call-leaf ai 0) (call-leaf af 1.0)
  (return (call-leaf pack)))

;; Launches or replays the forward kernel, which must ask for `scratch` bytes.
(def- fwd ((f i64) (g i64) (gx i64) (gz i64) (ps i64) (scratch i64)) -> i64
  (call-leaf trk_beg)
  (if (= g 0) (call-leaf launch f gx 1 gz ps 41) (call-leaf replay g 41))
  (return (call-leaf asked scratch 41)))
;; 32 / (1 + e^-32) in the first and last of 32 outputs.
(def- gated ((o i64)) -> i64
  (call-leaf need (call-leaf near o 0 (f32/ 32.0 (f32+ 1.0 (call-leaf c_expf -32.0))) 0.001) 41)
  (return (call-leaf need (call-leaf near o 31 (call-leaf ldf o) 0.000001) 41)))

;; No token (n = 0), no z grid and no x grid, launched and then replayed from graphs.
(def- hstu_forward ((q i64) (of i64) (o i64)) -> i64
  (let* ((f i64 (call-leaf kernel (bytes "alien_pr_hstu_fwd") 41)) (max i64 2147483647) (hp i64 (call-leaf zeroed 184))
         (none i64 (call-leaf hstu q of o 0 0 0 64 max 1 0)) (flat i64 (call-leaf hstu q of o 0 0 1 64 max 1 0))
         (out i64 (call-leaf zeroed 128)) (thin i64 (call-leaf hstu (call-leaf fn_of 32 1.0) (call-leaf w2 0 1) out 0 0 1 1 32 1 0))
         (g1 i64 0) (g2 i64 0) (g3 i64 0))
    (call-leaf st hp q) (call-leaf st (+ hp 8) q) (call-leaf st (+ hp 16) q) (call-leaf st (+ hp 24) q) (call-leaf st (+ hp 40) q)
    (call-leaf st (+ hp 72) 64) (call-leaf st (+ hp 80) max)
    (call-leaf same (call-leaf fs_scratch (call-leaf cstr (bytes "alien_pr_hstu_fwd")) hp) 0 41)
    (call-leaf fwd f 0 1 100000 none 0)
    (call-leaf need (call-leaf is o 0 -7.0) 41)
    (call-leaf fwd f 0 1 0 flat 0)
    (call-leaf need (call-leaf is o 0 -7.0) 41)
    (call-leaf fwd f 0 0 1 thin 128)
    (call-leaf gated out)
    (set! g1 (call-leaf capture f 1 1 100000 none 41))
    (call-leaf fwd f g1 0 0 0 0)
    (call-leaf need (call-leaf is o 0 -7.0) 41)
    (set! g2 (call-leaf capture f 1 1 0 flat 41))
    (call-leaf fwd f g2 0 0 0 0)
    (call-leaf need (call-leaf is o 0 -7.0) 41)
    (set! g3 (call-leaf capture f 0 1 1 thin 41))
    (call-leaf c_memset out 0 128)
    (call-leaf fwd f g3 0 0 0 128)
    (call-leaf gated out)
    (call-leaf uncapture g3)
    (call-leaf uncapture g2)
    (return (call-leaf uncapture g1))))

(def- hstu_steps () -> i64
  (let* ((f i64 (call-leaf kernel (bytes "alien_pr_hstu_dq") 32)) (q i64 (call-leaf f2 1.0 1.0)) (db i64 (call-leaf fn_of 4 7.0))
         (of i64 (call-leaf zeroed 4100)) (q64 i64 (call-leaf zeroed 256)) (o i64 (call-leaf zeroed 256)) (dt i64 (call-leaf f2 5.0 6.0))
         (ix i64 (call-leaf q1 0)))
    (call-leaf launch f 1 1 1 (call-leaf hstu q (call-leaf w2 0 2) (call-leaf fn_of 2 0.0) q db 2 1 1 2 3) 41)
    (call-leaf need (bit-and (call-leaf is db 0 7.0) (call-leaf is db 3 7.0)) 41)
    ;; 1,023 empty spans, then one token.
    (call-leaf sti (+ of 4096) 1)
    (call-leaf stf q64 1.0)
    (call-leaf stf o 1.0)
    (call-leaf stf (+ o 4) 2.0)
    (call-leaf launch f 1 1 1024 (call-leaf hstu q64 of o q64 0 1 64 1 1 0) 41)
    (call-leaf need (bit-and (call-leaf near o 0 1.9276705 0.0001) (call-leaf is o 1 2.0)) 41)
    ;; No tokens at all: nothing is written.
    (call-leaf stf o -7.0)
    (call-leaf launch f 1 1 100000 (call-leaf hstu q64 of o q64 0 0 64 1 1 0) 41)
    (call-leaf need (call-leaf is o 0 -7.0) 41)
    (call-leaf hstu_forward q64 of o)
    ;; The backward embedding bag without indices zeroes the table gradient.
    (call-leaf ap6 (call-leaf f1 1.0) ix ix 0 dt 2) (call-leaf ap 1) (call-leaf ap 0)
    (call-leaf ai3 100000 0 0) (call-leaf ai 1) (call-leaf ai 1)
    (call-leaf go (call-leaf kernel (bytes "alien_plan_embedding_bag_bwd_f32") 41) 41)
    (return (call-leaf need (call-leaf is2 dt 0.0 0.0) 41))))

;; ---- Steps 42 to 46 ----

(def- vectors () -> i64
  (let ((h i64 (call-leaf raw 4)) (c i64 (call-leaf zeroed 8)) (o i64 (call-leaf zeroed 8)))
    (call-leaf sth h 0x7f81) (call-leaf sth (+ h 2) 0x3f80)
    (call-leaf ap3 h c 0) (call-leaf ap 2)
    (call-leaf go (call-leaf kernel (bytes "alien_cr9_cast_bf16_f32") 32) 42)
    (call-leaf same (call-leaf bits c 0) 0x7f810000 42)
    (call-leaf same (call-leaf bits c 1) 0x3f800000 42)
    ;; The maximum of -0 and +0 is +0, and NaN wins.
    (call-leaf ap3 (call-leaf w2 0x80000000 0x3f800000) (call-leaf w2 0 0x7fc00000) o) (call-leaf ap 2)
    (call-leaf go (call-leaf kernel (bytes "alien_vec_max_f32") 32) 43)
    (call-leaf same (shr (call-leaf bits o 0) 31) 0 43)
    (return (call-leaf need (call-leaf nan o 1) 43))))

;; A kernel name in a block that ends at its 0 is never read past it.
(def- short_name ((name (slice u8))) -> i64
  (let ((s i64 (call-leaf cstr name)) (zp i64 (call-leaf zeroed 256)))
    (call-leaf same (call-leaf sx (call-leaf fs_schema s (call-leaf raw 128) 32)) 0 44)
    (call-leaf same (call-leaf fs_scratch s zp) 0 44)
    (return (call-leaf fs_dispatch s zp 1 1 (call-leaf zeroed 64)))))

;; Eight streams synchronize at once, in eight rounds. The environment fails every sync after the first 3 + round, a count that
;; the process has reached in every round but by one call.
(def- sync_race () -> i64
  (let* ((name i64 (call-leaf cstr (bytes "ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER"))) (bar i64 (call-leaf barrier 8)) (n i64 (sizeof Sync))
         (a i64 (call-leaf zeroed (* 8 (sizeof Sync)))) (th i64 (call-leaf raw 64)) (r i64 0) (i i64 0) (oks i64 0) (v i64 (call-leaf raw 16)))
    (while (< i 8)
      (call-leaf okay (call-leaf cu_stream (+ a (* i n)) 0) 45)
      (call-leaf st (+ (+ a (* i n)) (offsetof Sync bar)) bar)
      (set! i (+ i 1)))
    (while (< r 8)
      (call-leaf stb (call-leaf appd v (+ 3 r)) 0)
      (call-leaf c_setenv name v 1)
      (set! i 0)
      (while (< i 8)
        (call-leaf st (+ th (* i 8)) (call-leaf spawn 1 (+ a (* i n))))
        (set! i (+ i 1)))
      (set! i 0)
      (set! oks 0)
      (while (< i 8)
        (call-leaf t_join (call-leaf ld (+ th (* i 8))) 0)
        (set! oks (+ oks (call-leaf ld (+ (+ a (* i n)) (offsetof Sync ok)))))
        (set! i (+ i 1)))
      (call-leaf same oks 1 46)
      (set! r (+ r 1)))
    (set! i 0)
    (while (< i 8) (call-leaf cu_stream_free (call-leaf ld (+ a (* i n)))) (set! i (+ i 1)))
    (call-leaf bar_destroy bar)
    (return (call-leaf c_unsetenv name))))

;; Appends an empty entry of each kernel in the space-separated names to PTX text at p.
(def- entries ((p i64) (names (slice u8))) -> i64
  (let ((i i64 0) (open i64 0))
    (while (< i (len names))
      (if (= open 0) (progn (set! p (call-leaf app p (bytes ".visible .entry "))) (set! open 1)))
      (if (= (at names i) 32)
        (progn (set! p (call-leaf app p (bytes "(){ret;}\n"))) (set! open 0))
        (progn (call-leaf stb p (at names i)) (set! p (+ p 1))))
      (set! i (+ i 1)))
    (return p)))
(def- load_module () -> i64
  (let* ((box i64 (call-leaf zeroed 8)) (ptx i64 (call-leaf raw 2048)) (p i64 (call-leaf app ptx (bytes ".version 8.0\n.target sm_80\n"))))
    (set! p (call-leaf entries p (bytes "alien_plan_argsort_i64_rank alien_topk_f32_radix alien_fp8_qgemm alien_pr_gemm_epi ")))
    (set! p (call-leaf entries p (bytes "alien_cr9_cast_bf16_f32 alien_vec_max_f32 ")))
    (set! p (call-leaf entries p (bytes "alien_pr_tbe_quant_fwd alien_pr_tbe_insert alien_pr_tbe_assign alien_pr_tbe_accum alien_pr_tbe_adagrad ")))
    (set! p (call-leaf entries p (bytes "alien_plan_jagged_to_padded_f32 alien_plan_padded_to_jagged_f32 alien_plan_rowwise_adagrad_state_f32 ")))
    (set! p (call-leaf entries p (bytes "alien_plan_rowwise_adagrad_param_f32 alien_pr_interact_fwd alien_pr_interact_bwd alien_pr_p2j_bsearch ")))
    (set! p (call-leaf entries p (bytes "alien_plan_bucketize_f32_i64 alien_pr_hstu_dq alien_pr_hstu_fwd ")))
    (set! p (call-leaf entries p (bytes "alien_plan_embedding_bag_f32 alien_plan_embedding_bag_bwd_f32 ")))
    (call-leaf stb p 0)
    (call-leaf cu_init 0)
    ;; The mock copies the PTX text into a block of its own, so this shows whether its mallocs are counted.
    (call-leaf trk_beg)
    (call-leaf okay (call-leaf cu_load box ptx 0 0 0) 3)
    (static-set! hook (if (>= (call-leaf trk_end) (- p ptx)) 1 0))
    (static-set! module (call-leaf ld box))
    (call-leaf okay (call-leaf cu_stream box 0) 3)
    (static-set! stream (call-leaf ld box))
    (return 0)))

(def mock_cuda_main ((argc i64) (argv i64)) -> i64
  (let ((f i64 0))
    (call-leaf load_module)
    (call-leaf argsort)
    (set! f (call-leaf kernel (bytes "alien_topk_f32_radix") 13))
    (call-leaf topk f)
    (call-leaf topk_edges f)
    (call-leaf fp8)
    (call-leaf activations)
    (call-leaf tables)
    (call-leaf jagged)
    (call-leaf nan_copies)
    (call-leaf far_bounds)
    (call-leaf hstu_steps)
    (call-leaf vectors)
    (call-leaf short_name (bytes "alien_vec_"))
    (call-leaf short_name (bytes "alien_vec_a"))
    (call-leaf short_name (bytes "alien_vec_ad"))
    (call-leaf short_name (bytes "alien_cr9_"))
    (call-leaf short_name (bytes ""))
    (call-leaf sync_race)
    (call-leaf cu_stream_free (static-get stream))
    (call-leaf cu_unload (static-get module))
    (set! f (call-leaf raw 64))
    (if (= (static-get hook) 1) (call-leaf emit 1 f (call-leaf app f (bytes "MOCK_CUDA_OK scratch bytes checked\n")))
      (call-leaf emit 1 f (call-leaf app f (bytes "MOCK_CUDA_OK\n"))))
    (call-leaf drop 0)
    (return 0)))
