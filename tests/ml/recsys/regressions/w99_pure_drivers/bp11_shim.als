;;; tests/ml/recsys/regressions/w99_pure_drivers/bp11_shim.als
;;; Typed Alien-S C-ABI shim for m13_bp_bug11_recsys_test (0 lines of C).
;;; Calls the static elementwise, reduce, and GEMM-epilogue ops of unmodified alien_ml_rt.c.

(extern-leaf c_calloc "calloc" ((n u64) (sz u64)) -> u64)
(extern-leaf c_malloc "malloc" ((n u64)) -> u64)
(extern-leaf c_memset "memset" ((p u64) (v i32) (n u64)) -> u64)
(extern-leaf c_free "free" ((p u64)) -> void)
(extern-leaf c_exit "exit" ((code i32)) -> void)
(extern-leaf c_feenable "feenableexcept" ((mask i32)) -> i32)

(extern-leaf w99_fe_inv "w99_c_fe_invalid" () -> i64)
(extern-leaf w99_fe_ovf "w99_c_fe_overflow" () -> i64)
(extern-leaf w99_fe_div "w99_c_fe_divbyzero" () -> i64)
(extern-leaf w99_max_slots "w99_c_rt_max_slots" () -> i64)
(extern-leaf w99_dt_f32 "w99_c_dt_f32" () -> i64)
(extern-leaf w99_dt_f64 "w99_c_dt_f64" () -> i64)
(extern-leaf w99_dt_bf16 "w99_c_dt_bf16" () -> i64)
(extern-leaf w99_dt_f16 "w99_c_dt_f16" () -> i64)
(extern-leaf w99_dt_bool "w99_c_dt_bool" () -> i64)
(extern-leaf w99_sz_state "w99_sz_rtstate" () -> i64)
(extern-leaf w99_sz_slot "w99_sz_rtslot" () -> i64)
(extern-leaf w99_o_slots "w99_off_rtstate_slots" () -> i64)
(extern-leaf w99_o_s_use "w99_off_rtslot_in_use" () -> i64)
(extern-leaf w99_o_s_dt "w99_off_rtslot_dtype" () -> i64)
(extern-leaf w99_o_s_nm "w99_off_rtslot_numel" () -> i64)
(extern-leaf w99_o_s_hp "w99_off_rtslot_host_ptr" () -> i64)

(extern-leaf ml_free_slot "w50_rt_free_slot_idx" ((st u64) (s i32)) -> void)
(extern-leaf ml_pool_drain "w50_rt_host_pool_drain" ((st u64)) -> void)
(extern-leaf ml_alloc_slot "w50_rt_alloc_slot_ex"
  ((st u64) (dt i32) (n i64) (zi i32) (oh u64) (eb u64) (esz u64)) -> i32)
(extern-leaf ml_lookup "w50_rt_lookup_handle" ((st u64) (h u64)) -> u64)
(extern-leaf ml_f2bf "w50_rt_f32_to_bf16" ((x f32)) -> u32)
(extern-leaf ml_f2f16 "w50_rt_f32_to_f16" ((x f32)) -> u32)
(extern-leaf ml_reduce "w50_rt_op_reduce_axis"
  ((st u64) (op u64) (in u64) (o i64) (a i64) (in2 i64) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_unary "w50_rt_op_ew_unary"
  ((st u64) (op u64) (in u64) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_binary "w50_rt_op_ew_binary"
  ((st u64) (op u64) (a u64) (b u64) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_gemm "w50_rt_op_gemm_epi"
  ((st u64) (act u64) (a u64) (b u64) (bi u64) (r u64) (m i64) (n i64) (k i64)
   (ta i32) (tb i32) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)

(def- p8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- p16 ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- pf32 ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- pf64 ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (return (ptr-load-u8 p z))))
(def- ld16 ((a i64)) -> i64 (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf p16 a) (return (ptr-load-u16 p z))))
(def- ld32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (return (ptr-load-u32 p z))))
(def- ld64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- st16 ((a i64) (v i64)) -> void (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf p16 a) (ptr-put-u16! p z v)))
(def- st32 ((a i64) (v i64)) -> void (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (ptr-put-u32! p z v)))
(def- ldf32 ((a i64)) -> f32 (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf pf32 a) (return (ptr-load-f32 p z))))
(def- stf64 ((a i64) (v f64)) -> void (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf pf64 a) (ptr-put-f64! p z v)))

(def- dirty_buf ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc n)))
    (call-leaf c_memset p 165 n)
    (return p)))

(def bp11_shim_arm_traps () -> i32
  (let ((m i64 (bit-or (call-leaf w99_fe_inv) (bit-or (call-leaf w99_fe_ovf) (call-leaf w99_fe_div)))))
    (return (call-leaf c_feenable m))))

(def bp11_shim_state_new () -> u64
  (return (call-leaf c_calloc 1 (call-leaf w99_sz_state))))

(def bp11_shim_state_free ((st u64)) -> void
  (call-leaf ml_pool_drain st)
  (call-leaf c_free st))

(def bp11_shim_reset ((st u64)) -> void
  (let* ((base i64 (+ st (call-leaf w99_o_slots)))
         (ssz i64 (call-leaf w99_sz_slot))
         (ouse i64 (call-leaf w99_o_s_use))
         (n i64 (call-leaf w99_max_slots))
         (s i64 1))
    (while (< s n)
      (if (!= (call-leaf ld8 (+ base (+ (* s ssz) ouse))) 0)
        (call-leaf ml_free_slot st s))
      (set! s (+ s 1)))))

(def bp11_shim_slot ((st u64) (d i32) (n i64)) -> u64
  (let* ((di i64 (bit-and d 3))
         (dt i64 (cond ((= di 1) (call-leaf w99_dt_f64))
                       ((= di 2) (call-leaf w99_dt_bf16))
                       ((= di 3) (call-leaf w99_dt_f16))
                       (t (call-leaf w99_dt_f32))))
         (oh i64 (call-leaf c_calloc 1 8))
         (eb i64 (call-leaf dirty_buf 128))
         (s i64 (call-leaf ml_alloc_slot st dt n 1 oh eb 128)))
    (call-leaf c_free eb)
    (call-leaf c_free oh)
    (if (< s 0) (call-leaf c_exit 2))
    (return (+ (+ st (call-leaf w99_o_slots)) (* s (call-leaf w99_sz_slot))))))

(def bp11_shim_out ((st u64) (h u64)) -> u64
  (return (call-leaf ml_lookup st h)))

(def bp11_shim_slot_numel ((s u64)) -> i64
  (return (call-leaf ld64 (+ s (call-leaf w99_o_s_nm)))))

(def bp11_shim_put_f32_bits ((s u64) (i i64) (u u32)) -> void
  (let ((dt i64 (call-leaf ld32 (+ s (call-leaf w99_o_s_dt))))
        (hp i64 (call-leaf ld64 (+ s (call-leaf w99_o_s_hp))))
        (scr i64 (call-leaf c_malloc 4)))
    (call-leaf st32 scr u)
    (let ((f f32 (call-leaf ldf32 scr)))
      (call-leaf c_free scr)
      (cond
        ((= dt (call-leaf w99_dt_f64)) (call-leaf stf64 (+ hp (shl i 3)) (f32->f64 f)))
        ((= dt (call-leaf w99_dt_bf16)) (call-leaf st16 (+ hp (shl i 1)) (bit-and (call-leaf ml_f2bf f) 65535)))
        ((= dt (call-leaf w99_dt_f16)) (call-leaf st16 (+ hp (shl i 1)) (bit-and (call-leaf ml_f2f16 f) 65535)))
        (t (call-leaf st32 (+ hp (shl i 2)) u))))))

(def bp11_shim_get_bits ((s u64) (i i64)) -> u64
  (let* ((dt i64 (call-leaf ld32 (+ s (call-leaf w99_o_s_dt))))
         (hp i64 (call-leaf ld64 (+ s (call-leaf w99_o_s_hp)))))
    (cond
      ((= dt (call-leaf w99_dt_f64)) (return (call-leaf ld64 (+ hp (shl i 3)))))
      ((or (= dt (call-leaf w99_dt_bf16)) (= dt (call-leaf w99_dt_f16)))
       (return (call-leaf ld16 (+ hp (shl i 1)))))
      ((= dt (call-leaf w99_dt_bool)) (return (call-leaf ld8 (+ hp i))))
      (t (return (call-leaf ld32 (+ hp (shl i 2))))))))

(def bp11_shim_is_nan ((s u64) (i i64)) -> i32
  (let* ((dt i64 (call-leaf ld32 (+ s (call-leaf w99_o_s_dt))))
         (u i64 (call-leaf bp11_shim_get_bits s i)))
    (cond
      ((= dt (call-leaf w99_dt_f64))
       (return (if (> (bit-and u 0x7fffffffffffffff) 0x7ff0000000000000) 1 0)))
      ((= dt (call-leaf w99_dt_bf16))
       (return (if (> (bit-and u 0x7fff) 0x7f80) 1 0)))
      ((= dt (call-leaf w99_dt_f16))
       (return (if (> (bit-and u 0x7fff) 0x7c00) 1 0)))
      (t (return (if (> (bit-and u 0x7fffffff) 0x7f800000) 1 0))))))

(def bp11_shim_reduce_max ((st u64) (in u64) (o i64) (a i64) (in2 i64)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (op i64 (call-leaf c_calloc 1 4))
         (ok i64 0)
         (h i64 0))
    (call-leaf st32 op 0x0078616d)
    (set! ok (bit-and (call-leaf ml_reduce st op in o a in2 oh ec eb 256) 255))
    (set! h (call-leaf ld64 oh))
    (call-leaf c_free op) (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))

(def bp11_shim_ew_unary ((st u64) (op u64) (in u64)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (ok i64 (bit-and (call-leaf ml_unary st op in oh ec eb 256) 255))
         (h i64 (call-leaf ld64 oh)))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))

(def bp11_shim_ew_binary ((st u64) (op u64) (a u64) (b u64)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (ok i64 (bit-and (call-leaf ml_binary st op a b oh ec eb 256) 255))
         (h i64 (call-leaf ld64 oh)))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))

(def bp11_shim_gemm_epi ((st u64) (act u64) (a u64) (b u64) (bi u64) (r u64) (m i64) (n i64) (k i64)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (ok i64 (bit-and (call-leaf ml_gemm st act a b bi r m n k 0 0 oh ec eb 256) 255))
         (h i64 (call-leaf ld64 oh)))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))
