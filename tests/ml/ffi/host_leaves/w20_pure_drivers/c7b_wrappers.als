;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_wrappers.als -- Driver of the C dispatch wrappers in ext/ml/rt_interact_ops.h:
;;; valid small, multi-thread and empty shapes, the trap-safe path with infinities, and every rejection. Where the C library
;;; has feenableexcept, invalid operations and overflows trap, and a child process first shows that such a trap is SIGFPE.

;; Driver state: the next tensor allocation fails while fail_alloc is 1.
(struct-layout G (txt (array u8 4096)) (txt_n i64) (fill i64) (fail_alloc i64))

;; Static functions of the C header, which its object also exports under these names. The last argument of the wrappers is the
;; size of the message buffer.
(extern-leaf fwd "c7w_fwd"
  ((st i64) (dense i64) (sparse i64) (b i64) (n i64) (d i64) (h i64) (ec i64) (eb i64) (ebn i64)) -> i64)
(extern-leaf bwd "c7w_bwd"
  ((st i64) (dout i64) (dense i64) (sparse i64) (b i64) (n i64) (d i64) (h i64) (ec i64) (eb i64) (ebn i64)) -> i64)
(extern-leaf c_feclearexcept "feclearexcept" ((mask i64)) -> i64)
(extern-leaf c_fork "fork" () -> i64)
(extern-leaf c_waitpid "waitpid" ((pid i64) (status i64) (options i64)) -> i64)

;; ---- Records of the runtime ----

;; The test generates the first part of this module: the layouts Slot and State and state_size from the debug information of the C object,
;; trapsafe_worker, c_feenableexcept, and can_trap, which is 1 if the C library has feenableexcept.
(def- slot_at ((st i64) (i i64)) -> i64 (return (+ st (+ (offsetof State slots) (* i (sizeof Slot))))))
(def- set_cuda ((st i64) (v i64)) -> i64 (return (call-leaf st8 (+ st (offsetof State is_cuda)) v)))
;; Data types here are 0 for f32 and 8 for bf16.
(def- set_dtype ((slot i64) (v i64)) -> i64 (return (call-leaf st32 (+ slot (offsetof Slot dtype)) v)))
;; A slot of its own for a CPU f32 tensor of n values at p.
(def- new_slot ((p i64) (n i64)) -> i64
  (let ((s i64 (call-leaf zalloc (sizeof Slot))))
    (call-leaf st8 (+ s (offsetof Slot in_use)) 1)
    (call-leaf set_dtype s 0)
    (call-leaf st64 (+ s (offsetof Slot numel)) n)
    (call-leaf st64 (+ s (offsetof Slot host)) p)
    (return s)))

;; rt_alloc_slot_ex and rt_free_slot_idx of the runtime, which compiler flags rename. Allocate a tensor in the first free of 64 slots: an exact block whose contents nobody wrote yet.
(def w_alloc ((st i64) (dt i64) (n i64) (clear i64) (h i64) (eb i64) (cap i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (if (or (= (call-leaf gget (offsetof G fail_alloc)) 1) (< n 0)) (return -1))
    (while (< i 64)
      (set! s (call-leaf slot_at st i))
      (if (= (call-leaf ld8 (+ s (offsetof Slot in_use))) 0)
        (progn
          (call-leaf st8 (+ s (offsetof Slot in_use)) 1)
          (call-leaf set_dtype s dt)
          (call-leaf st64 (+ s (offsetof Slot numel)) n)
          (call-leaf st64 (+ s (offsetof Slot host)) (call-leaf alloc (* n 4)))
          (call-leaf st8 (+ s (offsetof Slot is_cuda)) 0)
          (if (!= h 0) (call-leaf st64 h (+ i 1)))
          (return i)))
      (set! i (+ i 1)))
    (return -1)))
(def w_free_slot ((st i64) (i i64)) -> i64
  (let ((k i64 (call-leaf c_int i)) (s i64 0))
    (if (or (< k 0) (>= k 64)) (return 0))
    (set! s (call-leaf slot_at st k))
    (if (= (call-leaf ld8 (+ s (offsetof Slot in_use))) 0) (return 0))
    (call-leaf c_free (call-leaf ld64 (+ s (offsetof Slot host))))
    (call-leaf st64 (+ s (offsetof Slot host)) 0)
    (return (call-leaf st8 (+ s (offsetof Slot in_use)) 0))))

;; ---- Traps ----

(def- quotient ((a i64) (b i64)) -> i64 (return (f32->bits
                                                    (f32/ (bits->f32 (call-leaf ld32 a))
                                                          (bits->f32 (call-leaf ld32 b))))))
;; Clear all exceptions, then trap invalid operations and overflows (1 and 8 on x86-64). Returns 0 if both calls succeeded.
(def- trap_on () -> i64
  (if (!= (call-leaf c_int (call-leaf c_feclearexcept 61)) 0) (return 1))
  (return (if (= (call-leaf c_int (call-leaf c_feenableexcept 9)) -1) 1 0)))
;; Trap in a child by dividing zero by zero. Returns 0 if SIGFPE ended it.
(def- trap_probe () -> i64
  (let ((pid i64 0) (status i64 (call-leaf zalloc 4)) (zero i64 (call-leaf zalloc 4)) (got i64 0))
    (set! pid (call-leaf c_int (call-leaf c_fork)))
    (if (< pid 0) (call-leaf die (bytes "fork")))
    (if (= pid 0)
      (progn
        (if (!= (call-leaf trap_on) 0) (call-leaf c_exit 3))
        (call-leaf st32 zero (call-leaf quotient zero zero))
        (call-leaf c_exit 4)))
    (if (!= (call-leaf c_int (call-leaf c_waitpid pid status 0)) pid) (call-leaf die (bytes "waitpid")))
    (set! got (call-leaf ld32 status))
    (call-leaf c_free status) (call-leaf c_free zero)
    (return (if (= (bit-and got 127) 8) 0 1))))
(def- arm_traps () -> i64
  (if (= (call-leaf can_trap) 0) (return 0))
  (if (!= (call-leaf trap_probe) 0) (call-leaf die (bytes "deliberate FP-trap probe did not raise SIGFPE")))
  (if (!= (call-leaf trap_on) 0)
    (call-leaf die (bytes "feenableexcept(FE_INVALID | FE_OVERFLOW) failed")))
  (return 0))

;; ---- Valid shapes ----

;; Shared arguments of a call: the state, the dense and sparse slots, a handle cell, and the error code and message buffers.
(struct-layout Args (st i64) (dense i64) (sparse i64) (h i64) (ec i64) (eb i64))
(def- arg ((a i64) (off i64)) -> i64 (return (call-leaf ld64 (+ a off))))
(def- run_fwd ((a i64) (dense i64) (sparse i64) (b i64) (n i64) (d i64)) -> i64
  (return (bit-and 255 (call-leaf fwd (call-leaf arg a (offsetof Args st)) dense sparse b n d
                           (call-leaf arg a (offsetof Args h))
                                  (call-leaf arg a (offsetof Args ec)) (call-leaf arg a (offsetof Args eb)) 128))))
(def- run_bwd ((a i64) (dout i64) (dense i64) (sparse i64) (b i64) (n i64) (d i64)) -> i64
  (return (bit-and 255 (call-leaf bwd (call-leaf arg a (offsetof Args st)) dout dense sparse b n d
                                  (call-leaf arg a (offsetof Args h)) (call-leaf arg a (offsetof Args ec))
                                  (call-leaf arg a (offsetof Args eb)) 128))))
;; The slot that the last call allocated, and freeing it.
(def- result_slot ((a i64)) -> i64
  (return (call-leaf slot_at (call-leaf arg a (offsetof Args st))
              (- (call-leaf ld64 (call-leaf arg a (offsetof Args h))) 1))))
(def- result_numel ((a i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf result_slot a) (offsetof Slot numel)))))
(def- free_result ((a i64)) -> i64
  (return (call-leaf w_free_slot (call-leaf arg a (offsetof Args st))
              (- (call-leaf ld64 (call-leaf arg a (offsetof Args h))) 1))))

(def- f32_bits ((n i64) (scale i64)) -> i64 ; n * scale / 8
  (return (f32->bits (f32/ (i64->f32 (* n scale)) (f32 8.0)))))
(const-table small_dense (array u8 8) (1 2 3 4 2 0 1 1))
(const-table small_sparse (array u8 16) (1 0 0 0 0 1 0 0 1 1 0 0 0 0 1 1))
;; Positions and values of the forward result that the test knows.
(const-table small_at (array u8 8) (0 4 5 6 7 11 12 13))
(const-table small_want (array u8 8) (1 1 2 0 2 2 2 0))
;; B = 2, T = 2, D = 4. Keeps the forward result for the backward call.
(def- small_shape ((a i64)) -> i64
  (let ((dense i64 (call-leaf arg a (offsetof Args dense))) (sparse i64 (call-leaf arg a (offsetof Args sparse)))
        (i i64 0) (y i64 0)
        (p i64 0) (v i64 0))
    (if (!= (call-leaf run_fwd a dense sparse 2 2 4) 1) (call-leaf die (bytes "wrapper small fwd")))
    (set! y (call-leaf ld64 (call-leaf arg a (offsetof Args h))))
    (set! p (call-leaf ld64 (+ (call-leaf result_slot a) (offsetof Slot host))))
    (if (!= (call-leaf result_numel a) 14) (call-leaf die (bytes "wrapper small fwd numel")))
    (while (< i 8)
      (set! v (call-leaf ld32 (+ p (* 4 (table-ref small_at i)))))
      (if (= v 0x80000000) (set! v 0))
      (if (!= v (call-leaf f32_bits (table-ref small_want i) 8)) (call-leaf die (bytes "wrapper small fwd vals")))
      (set! i (+ i 1)))
    (if (!= (call-leaf run_bwd a (call-leaf result_slot a) dense sparse 2 2 4) 1)
      (call-leaf die (bytes "wrapper small bwd")))
    (if (!= (call-leaf result_numel a) 24) (call-leaf die (bytes "wrapper small bwd numel")))
    (call-leaf free_result a)
    (return (call-leaf w_free_slot (call-leaf arg a (offsetof Args st)) (- y 1)))))

;; n floats of pattern (i mod m + add) * scale / 8, with an infinity where i mod every is at.
(def- pattern ((n i64) (m i64) (add i64) (scale i64) (every i64) (at i64)) -> i64
  (let ((p i64 (call-leaf alloc (* n 4))) (i i64 0))
    (while (< i n)
      (call-leaf st32 (+ p (* i 4)) (if (and (!= every 0) (= (urem i every) at)) 0x7F800000
                                        (call-leaf f32_bits (+ (urem i m) add) scale)))
      (set! i (+ i 1)))
    (return p)))
;; The context record of the trap-safe worker.
(struct-layout Fwd (dense i64) (sparse i64) (out i64) (b i64) (n i64) (d i64) (p i64) (od i64))
(def- workers ((de i64) (sp i64) (out i64) (b i64) (n i64) (d i64) (p i64) (od i64)) -> i64
  (let ((c i64 (call-leaf alloc (sizeof Fwd))) (tid i64 0))
    (call-leaf st64 (+ c (offsetof Fwd dense)) de) (call-leaf st64 (+ c (offsetof Fwd sparse)) sp)
    (call-leaf st64 (+ c (offsetof Fwd out)) out) (call-leaf st64 (+ c (offsetof Fwd b)) b)
    (call-leaf st64 (+ c (offsetof Fwd n)) n)
    (call-leaf st64 (+ c (offsetof Fwd d)) d) (call-leaf st64 (+ c (offsetof Fwd p)) p)
    (call-leaf st64 (+ c (offsetof Fwd od)) od)
    (while (< tid 3) (call-leaf trapsafe_worker c tid 3) (set! tid (+ tid 1)))
    (return (call-leaf c_free c))))
;; B = 8, T = 17, D = 19: enough work for the thread pool, with infinities in the inputs.
(def- large_shape ((a i64)) -> i64
  (let ((p i64 153) (od i64 172) (dn i64 152) (sn i64 2584) (fn i64 1376) (de i64 0) (sp i64 0) (go i64 0) (sd i64 0)
        (ss i64 0)
        (sg i64 0) (y i64 0))
    (set! de (call-leaf pattern dn 7 2 2 19 0)) (set! sp (call-leaf pattern sn 11 1 1 0 0))
    (set! go (call-leaf pattern fn 5 1 2 od 19))
    (set! sd (call-leaf new_slot de dn)) (set! ss (call-leaf new_slot sp sn)) (set! sg (call-leaf new_slot go fn))
    (if (!= (call-leaf run_fwd a sd ss 8 17 19) 1) (call-leaf die (bytes "wrapper large fwd trapsafe")))
    (set! y (call-leaf ld64 (call-leaf arg a (offsetof Args h))))
    (if (!= (call-leaf result_numel a) fn) (call-leaf die (bytes "wrapper large fwd numel")))
    (if (!= (call-leaf run_bwd a sg sd ss 8 17 19) 1) (call-leaf die (bytes "wrapper large bwd trapsafe")))
    (if (!= (call-leaf result_numel a) (+ dn sn)) (call-leaf die (bytes "wrapper large bwd numel")))
    (call-leaf workers de sp
               (call-leaf ld64 (+ (call-leaf slot_at (call-leaf arg a (offsetof Args st)) (- y 1)) (offsetof Slot host)))
               8 17 19 p od)
    (call-leaf free_result a)
    (call-leaf w_free_slot (call-leaf arg a (offsetof Args st)) (- y 1))
    (call-leaf c_free sd) (call-leaf c_free ss) (call-leaf c_free sg)
    (call-leaf c_free de) (call-leaf c_free sp)
    (return (call-leaf c_free go))))
(def- empty_shapes ((a i64)) -> i64
  (let ((dense i64 (call-leaf arg a (offsetof Args dense))) (sparse i64 (call-leaf arg a (offsetof Args sparse))))
    (if (!= (call-leaf run_fwd a dense sparse 0 2 4) 1) (call-leaf die (bytes "wrapper B=0 fwd")))
    (call-leaf free_result a)
    (if (!= (call-leaf run_bwd a dense dense sparse 2 0 0) 1) (call-leaf die (bytes "wrapper T=0 D=0 bwd")))
    (return (call-leaf free_result a))))

;; ---- Rejections ----

;; 1 if a call returned false with this error code.
(def- rejected ((a i64) (rc i64) (kind i64)) -> i64
  (let ((ec i64 (call-leaf arg a (offsetof Args ec))))
    (if (!= rc 0) (return 0))
    (cond
      ((= kind 1) (return (call-leaf is_text ec (bytes "ERR_INVALID_ARG"))))
      ((= kind 2) (return (call-leaf is_text ec (bytes "ERR_STALE_HANDLE"))))
      ((= kind 3) (return (call-leaf is_text ec (bytes "ERR_RANGE"))))
      (else (return (call-leaf is_text ec (bytes "ERR_OOM")))))))
(def- rejections ((a i64)) -> i64
  (let ((st i64 (call-leaf arg a (offsetof Args st))) (x i64 (call-leaf arg a (offsetof Args dense)))
        (s i64 (call-leaf arg a (offsetof Args sparse))))
    (call-leaf set_cuda st 1)
    (if (= (call-leaf rejected a (call-leaf run_fwd a x s 2 2 4) 1) 0) (call-leaf die (bytes "rej cuda fwd")))
    (if (= (call-leaf rejected a (call-leaf run_bwd a x x s 2 2 4) 1) 0) (call-leaf die (bytes "rej cuda bwd")))
    (call-leaf set_cuda st 0)
    (if (= (call-leaf rejected a (call-leaf run_fwd a 0 s 2 2 4) 2) 0) (call-leaf die (bytes "rej stale fwd")))
    (if (= (call-leaf rejected a (call-leaf run_bwd a 0 x s 2 2 4) 2) 0) (call-leaf die (bytes "rej stale bwd")))
    (call-leaf set_dtype x 8)
    (if (= (call-leaf rejected a (call-leaf run_fwd a x s 2 2 4) 1) 0) (call-leaf die (bytes "rej dtype fwd")))
    (call-leaf set_dtype x 0)
    (if (= (call-leaf rejected a (call-leaf run_fwd a x s -1 2 4) 1) 0) (call-leaf die (bytes "rej neg B fwd")))
    (if (= (call-leaf rejected a (call-leaf run_bwd a x x s 2 4294967296 4) 1) 0)
      (call-leaf die (bytes "rej ovf T bwd")))
    (if (= (call-leaf rejected a (call-leaf run_fwd a x s 2 2 5) 3) 0) (call-leaf die (bytes "rej oob range fwd")))
    (if (= (call-leaf rejected a (call-leaf run_bwd a x x s 2 2 4) 3) 0) (call-leaf die (bytes "rej oob range bwd")))
    (call-leaf gset (offsetof G fail_alloc) 1)
    (if (= (call-leaf rejected a (call-leaf run_fwd a x s 2 2 4) 4) 0) (call-leaf die (bytes "rej oom fwd")))
    (return (call-leaf gset (offsetof G fail_alloc) 0))))

;; Entry point. Filled tensors hold no NaN, so reading one doesn't trap.
(def c7w_main () -> i64
  (call-leaf gset (offsetof G fill) 1)
  (let ((a i64 (call-leaf zalloc (sizeof Args))) (st i64 (call-leaf zalloc (call-leaf state_size)))
        (d i64 (call-leaf alloc 32))
        (s i64 (call-leaf alloc 64)) (i i64 0) (h i64 (call-leaf alloc 8)) (ec i64 (call-leaf alloc 32))
        (eb i64 (call-leaf alloc 128)))
    (call-leaf arm_traps)
    (while (< i 8) (call-leaf st32 (+ d (* i 4)) (call-leaf f32_bits (table-ref small_dense i) 8)) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 16) (call-leaf st32 (+ s (* i 4)) (call-leaf f32_bits (table-ref small_sparse i) 8)) (set! i (+ i 1)))
    (call-leaf st64 (+ a (offsetof Args st)) st)
    (call-leaf st64 (+ a (offsetof Args dense)) (call-leaf new_slot d 8))
    (call-leaf st64 (+ a (offsetof Args sparse)) (call-leaf new_slot s 16))
    (call-leaf st64 (+ a (offsetof Args h)) h)
    (call-leaf st64 (+ a (offsetof Args ec)) ec) (call-leaf st64 (+ a (offsetof Args eb)) eb)
    (call-leaf small_shape a) (call-leaf large_shape a) (call-leaf empty_shapes a) (call-leaf rejections a)
    ;; The threads of the pool still use st, and end with the process. alien-ml-rt in Gate 4 shuts its pool down.
    (call-leaf c_free (call-leaf arg a (offsetof Args dense)))
    (call-leaf c_free (call-leaf arg a (offsetof Args sparse)))
    (call-leaf c_free h) (call-leaf c_free ec) (call-leaf c_free eb) (call-leaf c_free d) (call-leaf c_free s)
    (call-leaf c_free a)
    (call-leaf t_reset) (call-leaf t_s (bytes "C7B_FP_TRAP_OK\n")) (call-leaf t_out 1)
    (return 0)))
