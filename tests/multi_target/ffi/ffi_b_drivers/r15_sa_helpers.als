;;; tests/multi_target/ffi/ffi_b_drivers/r15_sa_helpers.als -- Typed Alien-S helpers for all 11 standalone
;;; --out-obj %gs, foreign-pthread, arena-epoch, and getauxval-interposer checks in e2e_mt_harden_r15_test.
;;; Exports and callbacks are called through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf pthread_create "pthread_create" ((th c-ptr) (attr c-ptr) (fn u64) (arg c-ptr)) -> i64)
(extern-leaf pthread_join "pthread_join" ((th u64) (ret c-ptr)) -> i64)
(extern-leaf usleep "usleep" ((usec u32)) -> i64)
(extern-leaf dlsym "dlsym" ((h c-ptr) (sym c-ptr)) -> u64)
(extern-leaf r15_call_fn1 "r15_call_fn1" ((fn u64) (x i64)) -> i64)
(extern-leaf al_sa_exp_gs "guard_al_sa_exp_gs" ((x i64)) -> i64)
(extern-leaf al_sa_actor_exp "guard_al_sa_actor_exp" ((x i64)) -> i64)
(extern-leaf al_sa_arena_exp "guard_al_sa_arena_exp" ((x i64)) -> i64)

(static-buf g_obj_marker 64 :align 16)
(static-buf g_gs_tmp 8 :align 8)
(static-buf g_th_slot 8 :align 8)
(static-buf g_rv_slot 8 :align 8)
(static-buf g_fp_arg 16 :align 8)
(static-buf g_nofs_str 16 :align 8)
(static-buf g_gav_name 16 :align 8)
(static-i64 g_obj_exp 0)
(static-i64 g_real_getauxval 0 :atomic)
(static-i64 g_nofs_hit 0 :atomic)

(static-data g_sa_ptrs (array u64 7)
  ((static-addr g_obj_marker) (static-addr g_gs_tmp) (static-addr g_th_slot)
   (static-addr g_rv_slot) (static-addr g_fp_arg) (static-addr g_nofs_str)
   (static-addr g_gav_name)) :ro)

;; Constructor hook (referenced from .init_array when host %gs != 0 is tested): set %gs = &g_obj_marker.
(def r15_set_obj_gs () -> void
  (let ((m u64 (at g_sa_ptrs 0)))
    (static-set! g_obj_exp m)
    (let ((_r i64 (linux-syscall 158 4097 m)))
      (return))))

(def c_exp_gs () -> u64 (return (static-get g_obj_exp)))

;; Read current thread %gs base via Linux x86-64 SYS_arch_prctl (158), ARCH_GET_GS (0x1004 = 4100).
(def c_get_gs () -> u64
  (put-u64! g_gs_tmp 0 0)
  (let ((_r i64 (linux-syscall 158 4100 (at g_sa_ptrs 1))))
    (return (load-u64 g_gs_tmp 0))))

(def c_add ((a i64) (b i64)) -> i64 (return (+ a b)))

(def c_sum10 ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64) (j i64)) -> i64
  (let ((gs u64 (call-leaf c_get_gs))
        (s i64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h (+ i j)))))))))))
    (return (+ s (if (!= gs 0) 0 100000)))))

;; Foreign pthread bodies (must fail closed with 0 on standalone export-c and ffi-callback).
(def sa_foreign_exp_gs ((x i64)) -> i64 (return (call-leaf al_sa_exp_gs x)))
(def sa_foreign_actor_exp ((x i64)) -> i64 (return (call-leaf al_sa_actor_exp x)))
(def sa_foreign_arena_exp ((x i64)) -> i64 (return (call-leaf al_sa_arena_exp x)))
(def sa_foreign_cb ((arg (ptr u64))) -> i64
  (return (call-leaf r15_call_fn1 (ptr-load-u64 arg 0) (ptr-load-u64 arg 1))))

(static-data SaForeignFns (array u64 4)
  ((leaf-addr sa_foreign_exp_gs) (leaf-addr sa_foreign_actor_exp)
   (leaf-addr sa_foreign_arena_exp) (leaf-addr sa_foreign_cb)) :ro)

;; Spawn foreign pthread `SaForeignFns[kind](arg)` and join, returning the thread's i64 return value (or -999 on error).
(def- run_foreign ((kind i64) (arg c-ptr)) -> i64
  (if (or (< kind 0) (>= kind 4)) (return -999))
  (put-u64! g_th_slot 0 0)
  (put-u64! g_rv_slot 0 1)
  (if (!= (bit-and (call-leaf pthread_create (at g_sa_ptrs 2) 0 (at SaForeignFns kind) arg) 0xffffffff) 0)
    (return -999))
  (if (!= (bit-and (call-leaf pthread_join (load-u64 g_th_slot 0) (at g_sa_ptrs 3)) 0xffffffff) 0)
    (return -999))
  (return (load-i64 g_rv_slot 0)))

;; Callback driver for obj_cb_gs (checks %gs == g_obj_exp and foreign pthread al_sa_exp_gs == 0).
(def r15_cb_gs_drive ((f u64) (x i64)) -> i64
  (let ((eg u64 (static-get g_obj_exp)))
    (if (!= (call-leaf c_get_gs) eg) (return -1))
    (let ((r i64 (call-leaf r15_call_fn1 f x)))
      (if (!= (call-leaf c_get_gs) eg) (return -2))
      (if (!= (call-leaf run_foreign 0 x) 0) (return -3))
      (if (!= (call-leaf c_get_gs) eg) (return -4))
      (return r))))

;; 10-arg stack-spilled driver for obj_cb_gs.
(def c_drive10 ((f u64) (a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (h i64) (i i64) (j i64)) -> i64
  (let ((eg u64 (static-get g_obj_exp)))
    (if (!= (call-leaf c_get_gs) eg) (return -10))
    (let* ((s i64 (+ a (+ b (+ c (+ d (+ e (+ g (+ h (+ i j)))))))))
           (r1 i64 (call-leaf r15_call_fn1 f 12)))
      (if (!= (call-leaf c_get_gs) eg) (return -11))
      (let ((r2 i64 (call-leaf al_sa_exp_gs 12)))
        (if (!= (call-leaf c_get_gs) eg) (return -12))
        (return (+ s (+ r1 r2)))))))

;; Callback driver for obj_act_cb (handles both g_obj_exp == 0 and g_obj_exp != 0, plus foreign callback pthread).
(def r15_act_cb_drive ((f u64) (x i64)) -> i64
  (let ((eg u64 (static-get g_obj_exp)))
    (if (and (!= eg 0) (!= (call-leaf c_get_gs) eg)) (return -1))
    (let ((r i64 (call-leaf r15_call_fn1 f x)))
      (if (and (!= eg 0) (!= (call-leaf c_get_gs) eg)) (return -2))
      (put-u64! g_fp_arg 0 f)
      (put-u64! g_fp_arg 8 x)
      (if (!= (call-leaf run_foreign 3 (at g_sa_ptrs 4)) 0) (return -3))
      (if (and (!= eg 0) (!= (call-leaf c_get_gs) eg)) (return -4))
      (return r))))

;; Export-c driver for obj_act_cb (main/actor thread succeeds, foreign pthread fails closed with 0).
(def c_call_exp ((x i64)) -> i64
  (let ((eg u64 (static-get g_obj_exp)))
    (if (and (!= eg 0) (!= (call-leaf c_get_gs) eg)) (return -10))
    (let ((r i64 (call-leaf al_sa_actor_exp x)))
      (if (and (!= eg 0) (!= (call-leaf c_get_gs) eg)) (return -11))
      (if (!= (call-leaf run_foreign 1 x) 0) (return -12))
      (return r))))

;; Helpers for obj_act_arena.
(def c_tick ((x i64)) -> i64
  (if (= x 0)
    (let ((_u i64 (call-leaf usleep 1000))) (return 0)))
  (return 0))

(def c_foreign ((x i64)) -> i64
  (return (call-leaf run_foreign 2 x)))

;; Populate "getauxval\0" in g_gav_name and resolve real libc getauxval via dlsym(RTLD_NEXT = -1).
(def- resolve_real_getauxval () -> u64
  (let ((cur u64 (static-atomic-load g_real_getauxval)))
    (if (!= cur 0) (return cur))
    ;; "getauxval\0" = 103 101 116 97 117 120 118 97 108 0
    (put-u8! g_gav_name 0 103)
    (put-u8! g_gav_name 1 101)
    (put-u8! g_gav_name 2 116)
    (put-u8! g_gav_name 3 97)
    (put-u8! g_gav_name 4 117)
    (put-u8! g_gav_name 5 120)
    (put-u8! g_gav_name 6 118)
    (put-u8! g_gav_name 7 97)
    (put-u8! g_gav_name 8 108)
    (put-u8! g_gav_name 9 0)
    (let ((fn u64 (call-leaf dlsym 0xffffffffffffffff (at g_sa_ptrs 6))))
      (let ((_old u64 (static-atomic-xchg! g_real_getauxval fn :release)))
        (return fn)))))

;; Interposer hiding HWCAP2_FSGSBASE (AT_HWCAP2 = 26, bit 1) so runtime takes arch_prctl fallback.
(def r15_getauxval ((t0 u64)) -> u64
  (let* ((fn u64 (call-leaf resolve_real_getauxval))
         (v u64 (if (!= fn 0) (call-leaf r15_call_fn1 fn t0) 0)))
    (if (= t0 26)
      (let ((_old i64 (static-atomic-xchg! g_nofs_hit 1 :release)))
        (return (bit-and v -3))))
    (return v)))

;; Destructor hook (referenced from .fini_array on _nofs builds): print "NOFS_HIT\n" when AT_HWCAP2 was queried.
(def r15_nofs_report () -> void
  (if (!= (static-atomic-load g_nofs_hit) 0)
    (progn
      ;; "NOFS_HIT\n" = 78 79 70 83 95 72 73 84 10
      (put-u8! g_nofs_str 0 78)
      (put-u8! g_nofs_str 1 79)
      (put-u8! g_nofs_str 2 70)
      (put-u8! g_nofs_str 3 83)
      (put-u8! g_nofs_str 4 95)
      (put-u8! g_nofs_str 5 72)
      (put-u8! g_nofs_str 6 73)
      (put-u8! g_nofs_str 7 84)
      (put-u8! g_nofs_str 8 10)
      (let ((_w i64 (linux-syscall 1 1 (at g_sa_ptrs 5) 9)))
        (return))))
  (return))
