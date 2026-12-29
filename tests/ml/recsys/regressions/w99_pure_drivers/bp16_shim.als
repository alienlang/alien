;;; tests/ml/recsys/regressions/w99_pure_drivers/bp16_shim.als
;;; Typed Alien-S C-ABI shim for m13_bp_bug16_recsys_test (0 lines of C).
;;; Calls the static ml_cpu_fused_exec and slot helpers of unmodified alien_ml_rt.c.

(extern-leaf c_calloc "calloc" ((n u64) (sz u64)) -> u64)
(extern-leaf c_malloc "malloc" ((n u64)) -> u64)
(extern-leaf c_memset "memset" ((p u64) (v i32) (n u64)) -> u64)
(extern-leaf c_memcpy "memcpy" ((d u64) (s u64) (n u64)) -> u64)
(extern-leaf c_free "free" ((p u64)) -> void)
(extern-leaf c_exit "exit" ((code i32)) -> void)
(extern-leaf c_puts "puts" ((buf u64)) -> void)
(extern-leaf c_feclear "feclearexcept" ((mask i32)) -> void)
(extern-leaf c_feenable "feenableexcept" ((mask i32)) -> i32)

(extern-leaf w99_fe_all "w99_c_fe_all_except" () -> i64)
(extern-leaf w99_fe_inv "w99_c_fe_invalid" () -> i64)
(extern-leaf w99_fe_ovf "w99_c_fe_overflow" () -> i64)
(extern-leaf w99_fe_div "w99_c_fe_divbyzero" () -> i64)
(extern-leaf w99_max_slots "w99_c_rt_max_slots" () -> i64)
(extern-leaf w99_dt_f32 "w99_c_dt_f32" () -> i64)
(extern-leaf w99_dt_f64 "w99_c_dt_f64" () -> i64)
(extern-leaf w99_sz_state "w99_sz_rtstate" () -> i64)
(extern-leaf w99_sz_slot "w99_sz_rtslot" () -> i64)
(extern-leaf w99_o_slots "w99_off_rtstate_slots" () -> i64)
(extern-leaf w99_o_s_use "w99_off_rtslot_in_use" () -> i64)
(extern-leaf w99_o_s_gen "w99_off_rtslot_gen" () -> i64)
(extern-leaf w99_o_s_hp "w99_off_rtslot_host_ptr" () -> i64)

(extern-leaf ml_free_slot "w50_rt_free_slot_idx" ((st u64) (s i32)) -> void)
(extern-leaf ml_pool_drain "w50_rt_host_pool_drain" ((st u64)) -> void)
(extern-leaf ml_alloc_slot "w50_rt_alloc_slot_ex"
  ((st u64) (dt i32) (n i64) (zi i32) (oh u64) (eb u64) (esz u64)) -> i32)
(extern-leaf ml_make_h "w50_rt_make_handle" ((slot i32) (gen u64)) -> u64)
(extern-leaf ml_lookup "w50_rt_lookup_handle" ((st u64) (h u64)) -> u64)
(extern-leaf ml_cfo_exec "w50_rt_cpu_fused_exec"
  ((st u64) (toks u64) (ntoks i32) (inb i32) (regh u64) (curop i32) (oh u64) (ec u64) (eb u64) (esz u64)) -> i32)
(extern-leaf ml_silu_d "w50_rt_cfo_silu_d" ((x f64)) -> f64)
(extern-leaf ml_dsilu_d "w50_rt_cfo_dsilu_d" ((x f64)) -> f64)

(def- p8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (return (ptr-load-u8 p z))))
(def- st8 ((a i64) (v i64)) -> void (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (ptr-put-u8! p z v)))
(def- ld64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- st64 ((a i64) (v i64)) -> void (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v)))

(def- dirty_buf ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc n)))
    (call-leaf c_memset p 165 n)
    (return p)))

(def- fmt_u64 ((dst i64) (v i64)) -> void
  (let ((tmp i64 (call-leaf c_malloc 24)) (k i64 0) (i i64 0))
    (if (= v 0)
      (progn (call-leaf st8 tmp 48) (set! k 1))
      (while (!= v 0)
        (call-leaf st8 (+ tmp k) (+ 48 (urem v 10)))
        (set! v (udiv v 10))
        (set! k (+ k 1))))
    (while (> k 0)
      (set! k (- k 1))
      (call-leaf st8 (+ dst i) (call-leaf ld8 (+ tmp k)))
      (set! i (+ i 1)))
    (call-leaf st8 (+ dst i) 0)
    (call-leaf c_free tmp)))

(def- copy_cstr ((dst i64) (src i64) (cap i64)) -> void
  (let ((i i64 0) (b i64 1))
    (while (and (< (+ i 1) cap) (!= b 0))
      (set! b (call-leaf ld8 (+ src i)))
      (call-leaf st8 (+ dst i) b)
      (set! i (+ i 1)))
    (call-leaf st8 (+ dst (- cap 1)) 0)))

(def- fail_eb ((eb i64)) -> void
  (call-leaf c_puts eb))

(def bp16_shim_arm_traps () -> i32
  (let ((m i64 (bit-or (call-leaf w99_fe_inv) (bit-or (call-leaf w99_fe_ovf) (call-leaf w99_fe_div)))))
    (call-leaf c_feclear (call-leaf w99_fe_all))
    (return (call-leaf c_feenable m))))

(def bp16_shim_state_new () -> u64
  (return (call-leaf c_calloc 1 (call-leaf w99_sz_state))))

(def bp16_shim_state_free ((st u64)) -> void
  (call-leaf ml_pool_drain st)
  (call-leaf c_free st))

(def bp16_shim_reset ((st u64)) -> void
  (let* ((base i64 (+ st (call-leaf w99_o_slots)))
         (ssz i64 (call-leaf w99_sz_slot))
         (ouse i64 (call-leaf w99_o_s_use))
         (n i64 (call-leaf w99_max_slots))
         (s i64 1))
    (while (< s n)
      (if (!= (call-leaf ld8 (+ base (+ (* s ssz) ouse))) 0)
        (call-leaf ml_free_slot st s))
      (set! s (+ s 1)))))

(def- fill_slot_h ((st u64) (dt i64) (vals i64) (n i64) (esz i64)) -> i64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (eb i64 (call-leaf dirty_buf 128))
         (s i64 (call-leaf ml_alloc_slot st dt n 1 oh eb 128)))
    (call-leaf c_free eb) (call-leaf c_free oh)
    (if (< s 0) (call-leaf c_exit 2))
    (let* ((sl i64 (+ (+ st (call-leaf w99_o_slots)) (* s (call-leaf w99_sz_slot))))
           (gen i64 (call-leaf ld64 (+ sl (call-leaf w99_o_s_gen)))))
      (call-leaf c_memcpy (call-leaf ld64 (+ sl (call-leaf w99_o_s_hp))) vals (* n esz))
      (return (call-leaf ml_make_h s gen)))))

(def bp16_shim_f32 ((st u64) (vals u64) (n i64)) -> u64
  (return (call-leaf fill_slot_h st (call-leaf w99_dt_f32) vals n 4)))

(def bp16_shim_f64 ((st u64) (vals u64) (n i64)) -> u64
  (return (call-leaf fill_slot_h st (call-leaf w99_dt_f64) vals n 8)))

(def bp16_shim_exec_cfo ((st u64) (verb u64) (h0 u64) (h1 u64) (h2 u64) (nh i32)) -> u64
  (let* ((vb i64 (call-leaf c_malloc 64))
         (b0 i64 (call-leaf c_malloc 32))
         (b1 i64 (call-leaf c_malloc 32))
         (b2 i64 (call-leaf c_malloc 32))
         (toks i64 (call-leaf c_calloc 4 8))
         (oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf c_calloc 1 64))
         (eb i64 (call-leaf c_calloc 1 256))
         (rc i64 0)
         (out_h i64 0)
         (res i64 0))
    (call-leaf copy_cstr vb verb 64)
    (call-leaf fmt_u64 b0 h0)
    (call-leaf fmt_u64 b1 h1)
    (call-leaf fmt_u64 b2 h2)
    (call-leaf st64 toks vb)
    (call-leaf st64 (+ toks 8) b0)
    (call-leaf st64 (+ toks 16) b1)
    (call-leaf st64 (+ toks 24) b2)
    (set! rc (call-leaf ml_cfo_exec st toks (+ (bit-and nh 0xffffffff) 1) 0 0 0 oh ec eb 256))
    (set! out_h (call-leaf ld64 oh))
    (if (or (!= rc 1) (= out_h 0))
      (call-leaf fail_eb eb)
      (let ((slot i64 (call-leaf ml_lookup st out_h)))
        (if (!= slot 0)
          (set! res (call-leaf ld64 (+ slot (call-leaf w99_o_s_hp)))))))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (call-leaf c_free toks) (call-leaf c_free b2) (call-leaf c_free b1)
    (call-leaf c_free b0) (call-leaf c_free vb)
    (return res)))

(def bp16_shim_silu_d ((x f64)) -> f64
  (return (call-leaf ml_silu_d x)))

(def bp16_shim_dsilu_d ((x f64)) -> f64
  (return (call-leaf ml_dsilu_d x)))
