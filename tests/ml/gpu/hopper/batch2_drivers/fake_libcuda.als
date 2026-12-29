;;; tests/ml/gpu/hopper/batch2_drivers/fake_libcuda.als -- Test-only CUDA driver for the Hopper Batch 2 host ABI test.
;;;
;;; m31_hopper_batch2_pure_aln_test.aln links this module as libcuda.so.1. Each thread has its own context stack, and a
;;; context is an address made from its ID: 0x10000 + 16 * ID. The fake_cu_* functions inject failures and read counters.
;;; Launches record the kernel name, grid and the 8 bytes behind every parameter pointer.
;;;
;;; Alien reads names without case, so each cu... leaf is lower case here and the linker gives it its exact C name. It also
;;; names fake_cond_wait pthread_cond_wait, so that this library sees when the code under test starts to wait. glibc accepts
;;; zero bytes as an unlocked mutex and as a condition variable without waiters.

(extern-leaf c_lock "pthread_mutex_lock" ((m (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_broadcast "pthread_cond_broadcast" ((c (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_timedwait "pthread_cond_timedwait" ((c i64) (m i64) (until i64)) -> i64)
(extern-leaf c_key_create "pthread_key_create" ((key i64) (dtor i64)) -> i64)
(extern-leaf c_getspecific "pthread_getspecific" ((key i64)) -> i64)
(extern-leaf c_setspecific "pthread_setspecific" ((key i64) (v i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_strncpy "strncpy" ((to i64) (from i64) (n i64)) -> i64)

;; Lock of all state below, and the condition behind the load gate and the context ID counter.
(static-buf mu 64 :align 8)
(static-buf cv 64 :align 8)
;; A deadline that never comes: 2^40 seconds, 0 nanoseconds.
(static-data never (array u64 2) (1099511627776 0) :align 8)

;; Device and driver properties, and the configured failures.
(static-i64 maj 9)
(static-i64 min_cc 0)
(static-i64 dver 12080)
(static-i64 dver_rc 0)
(static-i64 jfail 0)
(static-i64 kfail 0)
(static-i64 afail 0)
(static-i64 lrc 0)
(static-i64 fail_at 0)
(static-i64 sctx_rc 0)
(static-i64 sctx_fail_at 0)
(static-i64 sctx_calls 0)
(static-i64 cid_fail_at 0)
(static-i64 cid_calls 0)
(static-i64 pop_fail_at 0)
(static-i64 pop_calls 0)
(static-i64 notinit 0)
(static-i64 aba_mode 0)
(static-i64 aba_cid 5000)
(static-i64 load_gate 0)
(static-i64 load_entered 0)
(static-i64 load_go 0)
(static-i64 wait_mask 0 :atomic)

;; The one live asynchronous allocation.
(static-i64 alloc_ctx 0)
(static-i64 alloc_st 0)
(static-i64 alloc_seq 0)
(static-i64 alloc_dptr 0)
(static-i64 alloc_live 0)

;; Counters that fake_cu_stat reads by index: loads, unloads, launches, allocations, frees, stream context queries, primary
;; context retains, pushes, pops, wrong-context uses, uses of dead objects, cuInit calls, compute capability queries.
(static-buf stats 104 :align 8)

;; The last launch: its kernel name, grid (block counts, block shape, shared memory, stream) and parameters.
(static-buf last_fn 64 :align 8)
(static-buf last_grid 64 :align 8)
(static-buf last_args 128 :align 8)
(static-i64 last_nargs 0)

;; Libraries (a live flag each) and kernels (library address, then a 64-byte name). Neither is ever reused, so a stale
;; handle stays recognizable.
(static-buf libs 512 :align 8)
(static-buf kerns 18432 :align 8)
(static-i64 nlibs 0)
(static-i64 nkerns 0)

;; A thread's context stack: its depth, the ID that fake_cu_set_ctx gave its first context, 8 contexts, and the owner flag.
(struct-layout Stk
  (sp u64) (cid u64) (c0 u64) (c1 u64) (c2 u64) (c3 u64) (c4 u64) (c5 u64) (c6 u64) (c7 u64) (used u64))
(static-buf stks 5632 :align 8)
(static-buf key 8 :align 8)
(static-i64 key_ready 0)

(const-ptr-table addrs ((static-addr mu) (static-addr cv) (static-addr never) (static-addr last_fn) (static-addr last_grid)
                        (static-addr libs) (static-addr kerns) (static-addr key) (leaf-addr drop_stk)))

;; ---- Memory by address ----

;; An address as a pointer to 64-bit words, or to 32-bit words.
(def- as64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (return (ptr-load-u64 p z))))
(def- st ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; A C int argument: only its low 32 bits are defined.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- uint32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

(def- lock () -> i64 (return (call-leaf c_lock mu)))
(def- unlock () -> i64 (return (call-leaf c_unlock mu)))
;; Adds 1 to counter k. The caller holds the lock.
(def- hit ((k i64)) -> i64
  (put-u64! stats (shl k 3) (+ (load-u64 stats (shl k 3)) 1))
  (return 0))
;; Adds 1 to counter k.
(def- count ((k i64)) -> i64
  (call-leaf lock) (call-leaf hit k) (call-leaf unlock)
  (return 0))

;; Waits on the condition, which every state change that a waiter looks for broadcasts. The caller holds the lock.
(def- wait_change () -> i64
  (return (call-leaf c_timedwait (table-ref addrs 1) (table-ref addrs 0) (table-ref addrs 2))))

;; ---- Context stack of the calling thread ----

;; Gives stack v - 1 back when its thread ends.
(def- drop_stk ((v i64)) -> i64
  (call-leaf lock)
  (put-u64! stks (+ (* (- v 1) (sizeof Stk)) (offsetof Stk used)) 0)
  (call-leaf unlock)
  (return 0))

;; Offset of the calling thread's stack in stks. A new thread's is empty. More than 64 threads at once trap.
(def- stk () -> i64
  (let ((i i64 0) (k i64 0) (v i64 0))
    (call-leaf lock)
    (if (= (static-get key_ready) 0)
      (progn (call-leaf c_key_create (table-ref addrs 7) (table-ref addrs 8)) (static-set! key_ready 1)))
    (set! k (load-u32 key 0))
    (set! v (call-leaf c_getspecific k))
    (if (= v 0)
      (progn
        (while (!= (load-u64 stks (+ (* i (sizeof Stk)) (offsetof Stk used))) 0) (set! i (+ i 1)))
        (put-u64! stks (+ (* i (sizeof Stk)) (offsetof Stk sp)) 0)
        (put-u64! stks (+ (* i (sizeof Stk)) (offsetof Stk cid)) 0)
        (put-u64! stks (+ (* i (sizeof Stk)) (offsetof Stk used)) 1)
        (set! v (+ i 1))
        (call-leaf c_setspecific k v)))
    (call-leaf unlock)
    (return (* (- v 1) (sizeof Stk)))))
(def- depth () -> i64 (return (load-u64 stks (+ (call-leaf stk) (offsetof Stk sp)))))
(def- set_depth ((n i64)) -> i64 (put-u64! stks (+ (call-leaf stk) (offsetof Stk sp)) n) (return 0))
;; Context i of the stack.
(def- entry ((i i64)) -> i64
  (return (load-u64 stks (+ (+ (call-leaf stk) (offsetof Stk c0)) (shl i 3)))))
(def- set_entry ((i i64) (c i64)) -> i64
  (put-u64! stks (+ (+ (call-leaf stk) (offsetof Stk c0)) (shl i 3)) c)
  (return 0))
;; The current context, or 0.
(def- cur () -> i64
  (let ((n i64 (call-leaf depth)))
    (return (if (> n 0) (call-leaf entry (- n 1)) 0))))
;; The ID that fake_cu_set_ctx gave this thread.
(def- own_cid () -> i64 (return (load-u64 stks (+ (call-leaf stk) (offsetof Stk cid)))))
(def- set_own_cid ((cid i64)) -> i64
  (put-u64! stks (+ (call-leaf stk) (offsetof Stk cid)) cid)
  (return 0))

;; Address of the context with ID cid.
(def- ctx_at ((cid i64)) -> i64 (return (+ 0x10000 (* cid 16))))
;; ID of context c, or 0.
(def- id_of ((c i64)) -> i64
  (if (and (!= (static-get aba_mode) 0) (= c 0x90000)) (return (static-get aba_cid)))
  (if (> (call-leaf depth) 0)
    (if (and (= c (call-leaf entry 0)) (!= (call-leaf own_cid) 0)) (return (call-leaf own_cid))))
  (return (if (u>= c 0x10000) (shr (- c 0x10000) 4) 0)))
;; ID of the context that stream s belongs to.
(def- stream_cid ((s i64)) -> i64 (return (cond ((= s 0x5555) 11) ((= s 0x6666) 12) (else 13))))

;; ---- Test controls ----

;; Replaces this thread's stack with the context of ID cid, or empties it for 0.
(def fake_cu_set_ctx ((cid i64)) -> i64
  (call-leaf set_depth (if (= cid 0) 0 1))
  (call-leaf set_own_cid cid)
  (if (!= cid 0) (call-leaf set_entry 0 (call-leaf ctx_at (bit-and cid 0xfffff))))
  (return 0))
;; Turns address reuse on or off: with it on, context 0x90000 has ID cid.
(def fake_cu_set_aba ((on i64) (cid i64)) -> i64
  (let ((o i64 (call-leaf int32 on)))
    (call-leaf lock) (static-set! aba_mode o) (static-set! aba_cid cid) (call-leaf unlock)
    (if (!= o 0)
      (progn (call-leaf set_depth 1) (call-leaf set_entry 0 0x90000) (call-leaf set_own_cid cid)))
    (return 0)))
;; Sets the device and driver version and the failures of loads, allocations and launches, and clears all others.
(def fake_cu_cfg ((ma i64) (mi i64) (dv i64) (jf i64) (af i64) (lr i64) (fa i64)) -> i64
  (call-leaf lock)
  (static-set! maj (call-leaf int32 ma))
  (static-set! min_cc (call-leaf int32 mi))
  (static-set! dver (call-leaf int32 dv))
  (static-set! dver_rc 0)
  (static-set! jfail (call-leaf int32 jf))
  (static-set! kfail 0)
  (static-set! afail (call-leaf int32 af))
  (static-set! lrc (call-leaf int32 lr))
  (static-set! fail_at (call-leaf int32 fa))
  (static-set! sctx_rc 0) (static-set! sctx_fail_at 0) (static-set! sctx_calls 0)
  (static-set! cid_fail_at 0) (static-set! cid_calls 0)
  (static-set! pop_fail_at 0) (static-set! pop_calls 0)
  (call-leaf unlock)
  (return 0))
;; Fails cuDriverGetVersion and cuStreamGetCtx with the given codes, and the cid-at-th cuCtxGetId.
(def fake_cu_faults ((dv_rc i64) (sc_rc i64) (cid_at i64)) -> i64
  (call-leaf lock)
  (static-set! dver_rc (call-leaf int32 dv_rc))
  (static-set! sctx_rc (call-leaf int32 sc_rc))
  (static-set! sctx_fail_at 0) (static-set! sctx_calls 0)
  (static-set! cid_fail_at (call-leaf int32 cid_at)) (static-set! cid_calls 0)
  (call-leaf unlock)
  (return 0))
;; Fails the at-th cuStreamGetCtx from now on.
(def fake_cu_sctx_fail_at ((at i64)) -> i64
  (call-leaf lock) (static-set! sctx_fail_at (call-leaf int32 at)) (static-set! sctx_calls 0) (call-leaf unlock)
  (return 0))
;; Fails every kernel lookup.
(def fake_cu_kfail ((on i64)) -> i64
  (call-leaf lock) (static-set! kfail (call-leaf int32 on)) (call-leaf unlock)
  (return 0))
;; Makes cuCtxGetCurrent report an uninitialized driver on context 304 until cuInit runs.
(def fake_cu_arm_notinit () -> i64 (call-leaf lock) (static-set! notinit 1) (call-leaf unlock) (return 0))
;; Fails the at-th cuCtxPopCurrent from now on.
(def fake_cu_pop_fail_at ((at i64)) -> i64
  (call-leaf lock) (static-set! pop_fail_at (call-leaf int32 at)) (static-set! pop_calls 0) (call-leaf unlock)
  (return 0))
;; Makes library loads wait for fake_cu_load_release.
(def fake_cu_load_gate ((on i64)) -> i64
  (call-leaf lock)
  (static-set! load_gate (call-leaf int32 on)) (static-set! load_entered 0) (static-set! load_go 0)
  (call-leaf unlock)
  (return 0))
;; Waits until a library load is at the gate.
(def fake_cu_wait_load_entered () -> i64
  (call-leaf lock)
  (while (= (static-get load_entered) 0) (call-leaf wait_change))
  (call-leaf unlock)
  (return 0))
;; Opens the gate.
(def fake_cu_load_release () -> i64
  (call-leaf lock) (static-set! load_go 1) (call-leaf c_broadcast cv) (call-leaf unlock)
  (return 0))
(def fake_cu_reset_drv_waits () -> i64 (static-atomic-store! wait_mask 0) (return 0))
;; Bit i is set once the thread with context ID 400 + i has waited in the code under test.
(def fake_cu_drv_wait_mask () -> i64 (return (static-atomic-load wait_mask)))
;; Clears the counters.
(def fake_cu_reset_stats () -> i64
  (call-leaf lock) (slice-memset! stats 0 0 104) (static-set! cid_calls 0) (call-leaf unlock)
  (return 0))
;; Counter k, or -1 when there is none.
(def fake_cu_stat ((k i64)) -> i64
  (let ((i i64 (call-leaf int32 k)) (v i64 -1))
    (if (and (>= i 0) (< i 13))
      (progn (call-leaf lock) (set! v (load-u64 stats (shl i 3))) (call-leaf unlock)))
    (return v)))
(def fake_cu_cur_depth () -> i64 (return (call-leaf depth)))
(def fake_cu_cur_ctx_addr () -> i64 (return (call-leaf cur)))
(def fake_cu_last_dptr () -> i64 (return (static-get alloc_dptr)))
;; Name of the last kernel launched.
(def fake_cu_last_fn () -> i64 (return (table-ref addrs 3)))
;; Word k of the last grid, or 0.
(def fake_cu_last_grid ((k i64)) -> i64
  (let ((i i64 (call-leaf int32 k)))
    (return (if (and (>= i 0) (< i 8)) (load-u64 last_grid (shl i 3)) 0))))
;; Parameter k of the last launch, or 0.
(def fake_cu_last_arg ((k i64)) -> i64
  (let ((i i64 (call-leaf int32 k)))
    (return
      (if (and (>= i 0) (< i 16) (< i (static-get last_nargs)))
        (load-u64 last_args (shl i 3))
        0))))

;; pthread_cond_wait of the whole process. A wait without a deadline is a timed wait whose deadline never comes, and like
;; the original it can be cancelled.
(def fake_cond_wait ((c i64) (m i64)) -> i64
  (let ((id i64 (call-leaf own_cid)))
    (if (and (!= c (table-ref addrs 1)) (>= id 400) (<= id 402))
      (static-atomic-fetch-or! wait_mask (shl 1 (- id 400))))
    (return (call-leaf c_timedwait c m (table-ref addrs 2)))))

;; ---- Driver and contexts ----

(def cuinit ((flags i64)) -> i64
  (call-leaf lock) (call-leaf hit 11) (static-set! notinit 0) (call-leaf unlock)
  (return 0))
(def cudrivergetversion ((out i64)) -> i64
  (call-leaf st32 out (static-get dver))
  (return (static-get dver_rc)))
(def cuctxgetcurrent ((out i64)) -> i64
  (let ((r i64 0))
    (call-leaf st out (call-leaf cur))
    (if (> (call-leaf depth) 0)
      (progn
        (if (= (call-leaf own_cid) 303) (return 201))
        (if (= (call-leaf own_cid) 304)
          (progn (call-leaf lock) (set! r (static-get notinit)) (call-leaf unlock)))))
    (return (if (!= r 0) 3 0))))
(def cuctxpushcurrent_v2 ((c i64)) -> i64
  (let ((n i64 (call-leaf depth)))
    (if (>= n 8) (return 1))
    (call-leaf set_entry n c)
    (call-leaf set_depth (+ n 1))
    (call-leaf count 7)
    (return 0)))
;; The third pop fails after it has popped, all others before.
(def cuctxpopcurrent_v2 ((out i64)) -> i64
  (let ((n i64 (call-leaf depth)) (k i64 0) (at i64 0))
    (call-leaf lock)
    (set! k (+ (static-get pop_calls) 1))
    (static-set! pop_calls k)
    (set! at (static-get pop_fail_at))
    (call-leaf unlock)
    (if (and (> at 0) (= k at))
      (progn
        (if (and (= at 3) (> n 0)) (call-leaf set_depth (- n 1)))
        (return 201)))
    (if (<= n 0) (return 1))
    (call-leaf st out (call-leaf entry (- n 1)))
    (call-leaf set_depth (- n 1))
    (call-leaf count 8)
    (return 0)))
(def cuctxgetid ((c i64) (out i64)) -> i64
  (let ((k i64 0) (at i64 0) (v i64 0))
    (call-leaf lock)
    (set! k (+ (static-get cid_calls) 1))
    (static-set! cid_calls k)
    (set! at (static-get cid_fail_at))
    (call-leaf c_broadcast cv)
    (call-leaf unlock)
    (if (and (> at 0) (= k at)) (return 201))
    (set! v (call-leaf id_of c))
    (if (= v 0) (return 201))
    (call-leaf st out v)
    (return 0)))
(def cuctxgetdevice ((out i64)) -> i64 (return (call-leaf st32 out 0)))
(def custreamgetctx ((s i64) (out i64)) -> i64
  (let ((k i64 0)
        (rc i64 0))
    (if (= s 0) (return 1))
    (call-leaf lock)
    (call-leaf hit 5)
    (set! k (+ (static-get sctx_calls) 1))
    (static-set! sctx_calls k)
    (set! rc (static-get sctx_rc))
    (if (and (= rc 0)
          (> (static-get sctx_fail_at) 0)
          (= k (static-get sctx_fail_at)))
      (set! rc 201))
    (call-leaf unlock)
    (if (!= rc 0) (return rc))
    (return (call-leaf st out (call-leaf ctx_at (call-leaf stream_cid s))))))
(def cudeviceprimaryctxretain ((out i64) (d i64)) -> i64
  (call-leaf count 6)
  (return (call-leaf st out (call-leaf ctx_at 99))))
(def cudevicegetattribute ((out i64) (attr i64) (d i64)) -> i64
  (let ((a i64 (call-leaf int32 attr)))
    (if (= a 75) (call-leaf count 12))
    (return (call-leaf st32 out (cond ((= a 75) (static-get maj)) ((= a 76) (static-get min_cc)) (else 0))))))

;; ---- Libraries and kernels ----

;; Whether l is a loaded library. A handle that this module never made traps on its first use.
(def- lib_live ((l i64)) -> i64 (return (if (= l 0) 0 (call-leaf ld l))))
;; A failed load fills the 2048 bytes of the error log at jv[0].
(def culibraryloaddata ((out i64) (img i64) (jo i64) (jv i64) (nj i64) (lo i64) (lv i64) (nl i64)) -> i64
  (let ((l i64 0) (n i64 0))
    (if (!= (static-get jfail) 0)
      (progn
        (if (!= jv 0) (if (!= (call-leaf ld jv) 0) (call-leaf c_memset (call-leaf ld jv) 69 2048)))
        (call-leaf st out 0)
        (return 209)))
    (call-leaf lock)
    (if (!= (static-get load_gate) 0)
      (progn
        (static-set! load_entered (+ (static-get load_entered) 1))
        (call-leaf c_broadcast cv)
        (while (= (static-get load_go) 0) (call-leaf wait_change))))
    (call-leaf hit 0)
    (set! n (static-get nlibs))
    (static-set! nlibs (+ n 1))
    (put-u64! libs (shl n 3) 1)
    (set! l (+ (table-ref addrs 5) (shl n 3)))
    (call-leaf unlock)
    (return (call-leaf st out l))))
(def culibraryunload ((l i64)) -> i64
  (if (= (call-leaf lib_live l) 0) (progn (call-leaf count 10) (return 400)))
  (call-leaf st l 0)
  (call-leaf count 1)
  (return 0))
(def culibrarygetkernel ((out i64) (l i64) (name i64)) -> i64
  (let ((k i64 0) (n i64 0))
    (if (= (call-leaf lib_live l) 0) (return 400))
    (if (!= (static-get kfail) 0) (progn (call-leaf st out 0) (return 500)))
    (call-leaf lock)
    (set! n (static-get nkerns))
    (static-set! nkerns (+ n 1))
    (put-u64! kerns (* n 72) l)
    (set! k (+ (table-ref addrs 6) (* n 72)))
    (call-leaf c_strncpy (+ k 8) name 63)
    (call-leaf unlock)
    (return (call-leaf st out k))))
;; Whether kernel k belongs to a loaded library.
(def- kern_live ((k i64)) -> i64 (return (if (= k 0) 0 (call-leaf lib_live (call-leaf ld k)))))
;; Only the shared memory limit (attribute 8) of 82944 bytes is accepted.
(def cukernelsetattribute ((attr i64) (val i64) (k i64) (d i64)) -> i64
  (if (= (call-leaf kern_live k) 0) (return 400))
  (return (if (and (= (call-leaf int32 attr) 8) (= (call-leaf int32 val) 82944)) 0 1)))

;; Records the pointers of the null-terminated parameter array pp, at most 16.
(def- record_args ((pp i64)) -> i64
  (let ((i i64 0) (cell i64 0))
    (static-set! last_nargs 0)
    (if (= pp 0) (return 0))
    (while (< i 16)
      (set! cell (call-leaf ld (+ pp (shl i 3))))
      (if (= cell 0) (return 0))
      (put-u64! last_args (shl i 3) (call-leaf ld cell))
      (set! i (+ i 1))
      (static-set! last_nargs i))
    (return 0)))
(def culaunchkernel ((k i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (pp i64) (ex i64)) -> i64
  (let ((cid i64 (call-leaf id_of (call-leaf cur))) (n i64 0) (rc i64 0))
    (call-leaf lock)
    (if (= (call-leaf kern_live k) 0) (call-leaf hit 10))
    (if (u> s 2) (if (!= (call-leaf stream_cid s) cid) (call-leaf hit 9)))
    (if (= k 0) (put! last_fn 0 0) (call-leaf c_strncpy (table-ref addrs 3) (+ k 8) 63))
    (put-u64! last_grid 0 (call-leaf uint32 gx))
    (put-u64! last_grid 8 (call-leaf uint32 gy))
    (put-u64! last_grid 16 (call-leaf uint32 gz))
    (put-u64! last_grid 24 (call-leaf uint32 bx))
    (put-u64! last_grid 32 (call-leaf uint32 by))
    (put-u64! last_grid 40 (call-leaf uint32 bz))
    (put-u64! last_grid 48 (call-leaf uint32 smem))
    (put-u64! last_grid 56 s)
    (call-leaf record_args pp)
    (call-leaf hit 2)
    (set! n (load-u64 stats 16))
    (set! rc (if (and (> (static-get fail_at) 0) (= n (static-get fail_at))) 999 (static-get lrc)))
    (call-leaf unlock)
    (return rc)))

;; ---- Asynchronous memory ----

;; One allocation can be live at a time. A second one, or a free that differs from the allocation in address, context or
;; stream, counts as a use of the wrong context.
(def cumemallocasync ((out i64) (n i64) (s i64)) -> i64
  (let ((c i64 (call-leaf cur)) (d i64 0))
    (if (!= (static-get afail) 0) (return 2))
    (call-leaf lock)
    (if (!= (static-get alloc_live) 0) (progn (call-leaf hit 9) (call-leaf unlock) (return 201)))
    (call-leaf hit 3)
    (static-set! alloc_seq (+ (static-get alloc_seq) 1))
    (set! d (+ 0x90000000 (* (static-get alloc_seq) 0x1000)))
    (static-set! alloc_dptr d)
    (static-set! alloc_ctx c)
    (static-set! alloc_st s)
    (static-set! alloc_live 1)
    (call-leaf unlock)
    (return (call-leaf st out d))))
(def cumemfreeasync ((p i64) (s i64)) -> i64
  (let ((c i64 (call-leaf cur))
        (ok i64 0))
    (call-leaf lock)
    (if (and (!= (static-get alloc_live) 0)
          (= p (static-get alloc_dptr))
          (= c (static-get alloc_ctx))
          (= s (static-get alloc_st)))
      (progn (set! ok 1) (static-set! alloc_live 0) (call-leaf hit 4))
      (call-leaf hit 9))
    (call-leaf unlock)
    (return (if (= ok 1) 0 201))))
