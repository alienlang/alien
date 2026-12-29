;;; tests/ml/recsys/regressions/w99_pure_drivers/bp14_shim.als
;;; Typed Alien-S C-ABI shim for m13_bp_bug14_recsys_test (0 lines of C).
;;; Calls the static CPU_FUSED, BUCKETIZE, and ROWWISE_ADAGRAD_PARAM ops of unmodified alien_ml_rt.c.

(extern-leaf c_calloc "calloc" ((n u64) (sz u64)) -> u64)
(extern-leaf c_malloc "malloc" ((n u64)) -> u64)
(extern-leaf c_memset "memset" ((p u64) (v i32) (n u64)) -> u64)
(extern-leaf c_memcpy "memcpy" ((d u64) (s u64) (n u64)) -> u64)
(extern-leaf c_free "free" ((p u64)) -> void)
(extern-leaf c_exit "exit" ((code i32)) -> void)
(extern-leaf c_feenable "feenableexcept" ((mask i32)) -> i32)

(extern-leaf w99_fe_inv "w99_c_fe_invalid" () -> i64)
(extern-leaf w99_fe_ovf "w99_c_fe_overflow" () -> i64)
(extern-leaf w99_fe_div "w99_c_fe_divbyzero" () -> i64)
(extern-leaf w99_max_slots "w99_c_rt_max_slots" () -> i64)
(extern-leaf w99_dt_f32 "w99_c_dt_f32" () -> i64)
(extern-leaf w99_dt_f64 "w99_c_dt_f64" () -> i64)
(extern-leaf w99_sz_state "w99_sz_rtstate" () -> i64)
(extern-leaf w99_sz_slot "w99_sz_rtslot" () -> i64)
(extern-leaf w99_sz_op "w99_sz_rtplanop" () -> i64)
(extern-leaf w99_sz_span "w99_sz_w6pspan" () -> i64)
(extern-leaf w99_o_slots "w99_off_rtstate_slots" () -> i64)
(extern-leaf w99_o_s_use "w99_off_rtslot_in_use" () -> i64)
(extern-leaf w99_o_s_hp "w99_off_rtslot_host_ptr" () -> i64)
(extern-leaf w99_o_op_cf "w99_off_rtplanop_cpu_fused" () -> i64)

(extern-leaf ml_free_slot "w50_rt_free_slot_idx" ((st u64) (s i32)) -> void)
(extern-leaf ml_pool_drain "w50_rt_host_pool_drain" ((st u64)) -> void)
(extern-leaf ml_alloc_slot "w50_rt_alloc_slot_ex"
  ((st u64) (dt i32) (n i64) (zi i32) (oh u64) (eb u64) (esz u64)) -> i32)
(extern-leaf ml_lookup "w50_rt_lookup_handle" ((st u64) (h u64)) -> u64)
(extern-leaf w6p_split "w6p_split_line_spans" ((line u64) (llen i64) (sp u64) (spb i64) (maxt i64)) -> i64)
(extern-leaf ml_parse_cf "w50_rt_plan_parse_cpu_fused_spans"
  ((line u64) (llen u64) (sp u64) (nt i32) (nin i32) (op u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_run_cf "w50_rt_plan_cpu_fused"
  ((st u64) (cf u64) (ins u64) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_bkt "w50_rt_op_bucketize"
  ((st u64) (in u64) (bs u64) (right i32) (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)
(extern-leaf ml_ada "w50_rt_op_rowwise_adagrad_param"
  ((st u64) (w u64) (g u64) (s u64) (v i64) (d i64) (lr f64) (wd f64) (eps f64)
   (oh u64) (ec u64) (eb u64) (esz u64)) -> u32)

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

(def- put_w ((dst i64) (pos i64) (w i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (call-leaf st8 (+ dst (+ pos i)) (bit-and (shr w (shl i 3)) 255))
      (set! i (+ i 1)))
    (return (+ pos n))))

(def- append_u64 ((dst i64) (pos i64) (v i64)) -> i64
  (let ((tmp i64 (call-leaf c_malloc 24)) (k i64 0))
    (if (= v 0)
      (progn (call-leaf st8 tmp 48) (set! k 1))
      (while (!= v 0)
        (call-leaf st8 (+ tmp k) (+ 48 (urem v 10)))
        (set! v (udiv v 10))
        (set! k (+ k 1))))
    (while (> k 0)
      (set! k (- k 1))
      (call-leaf st8 (+ dst pos) (call-leaf ld8 (+ tmp k)))
      (set! pos (+ pos 1)))
    (call-leaf c_free tmp)
    (return pos)))

(def bp14_shim_arm_traps () -> i32
  (let ((m i64 (bit-or (call-leaf w99_fe_inv) (bit-or (call-leaf w99_fe_ovf) (call-leaf w99_fe_div)))))
    (return (call-leaf c_feenable m))))

(def bp14_shim_state_new () -> u64
  (return (call-leaf c_calloc 1 (call-leaf w99_sz_state))))

(def bp14_shim_state_free ((st u64)) -> void
  (call-leaf ml_pool_drain st)
  (call-leaf c_free st))

(def bp14_shim_reset ((st u64)) -> void
  (let* ((base i64 (+ st (call-leaf w99_o_slots)))
         (ssz i64 (call-leaf w99_sz_slot))
         (ouse i64 (call-leaf w99_o_s_use))
         (n i64 (call-leaf w99_max_slots))
         (s i64 1))
    (while (< s n)
      (if (!= (call-leaf ld8 (+ base (+ (* s ssz) ouse))) 0)
        (call-leaf ml_free_slot st s))
      (set! s (+ s 1)))))

(def- fill_slot ((st u64) (dt i64) (vals i64) (n i64) (esz i64)) -> i64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (eb i64 (call-leaf dirty_buf 128))
         (s i64 (call-leaf ml_alloc_slot st dt n 1 oh eb 128)))
    (call-leaf c_free eb) (call-leaf c_free oh)
    (if (< s 0) (call-leaf c_exit 2))
    (let ((sl i64 (+ (+ st (call-leaf w99_o_slots)) (* s (call-leaf w99_sz_slot)))))
      (call-leaf c_memcpy (call-leaf ld64 (+ sl (call-leaf w99_o_s_hp))) vals (* n esz))
      (return sl))))

(def bp14_shim_f32 ((st u64) (vals u64) (n i64)) -> u64
  (return (call-leaf fill_slot st (call-leaf w99_dt_f32) vals n 4)))

(def bp14_shim_f64 ((st u64) (vals u64) (n i64)) -> u64
  (return (call-leaf fill_slot st (call-leaf w99_dt_f64) vals n 8)))

(def bp14_shim_out_ptr ((st u64) (h u64)) -> u64
  (let ((s i64 (call-leaf ml_lookup st h)))
    (return (if (= s 0) 0 (call-leaf ld64 (+ s (call-leaf w99_o_s_hp)))))))

(def bp14_shim_fused_relu ((st u64) (rows i64) (cols i64) (wide i32) (in u64)) -> u64
  (let* ((line i64 (call-leaf c_calloc 1 96))
         (sp_bytes i64 (* 8 (call-leaf w99_sz_span)))
         (sp i64 (call-leaf c_calloc 1 sp_bytes))
         (op i64 (call-leaf c_calloc 1 (call-leaf w99_sz_op)))
         (ec i64 (call-leaf c_calloc 1 64))
         (eb i64 (call-leaf c_calloc 1 256))
         (oh i64 (call-leaf c_calloc 1 8))
         (ins i64 (call-leaf c_calloc 1 8))
         (is_w i64 (if (= (bit-and wide 0xffffffff) 0) 0 1))
         (pos i64 0)
         (nt i64 0)
         (h i64 0))
    (set! pos (call-leaf put_w line pos 0x455355465f555043 8))
    (set! pos (call-leaf put_w line pos 0x2044 2))
    (set! pos (call-leaf append_u64 line pos rows))
    (set! pos (call-leaf put_w line pos 0x20 1))
    (set! pos (call-leaf append_u64 line pos cols))
    (set! pos (call-leaf put_w line pos 0x303a7475706e6920 8))
    (set! pos (call-leaf put_w line pos 0x20333a 3))
    (if (= is_w 0)
      (set! pos (call-leaf put_w line pos 0x333a303a756c6572 8))
      (progn
        (set! pos (call-leaf put_w line pos 0x3a303a6e65646977 8))
        (set! pos (call-leaf put_w line pos 0x313a756c65722033 8))
        (set! pos (call-leaf put_w line pos 0x6f7272616e20333a 8))
        (set! pos (call-leaf put_w line pos 0x333a323a77 5))))
    (call-leaf st8 (+ line pos) 0)
    (set! nt (call-leaf w6p_split line pos sp sp_bytes 8))
    (if (and (= nt (if (= is_w 0) 5 7))
             (!= (bit-and (call-leaf ml_parse_cf line pos sp nt 1 op eb 256) 255) 0))
      (let ((cf i64 (call-leaf ld64 (+ op (call-leaf w99_o_op_cf)))))
        (call-leaf st64 ins in)
        (if (!= (bit-and (call-leaf ml_run_cf st cf ins oh ec eb 256) 255) 0)
          (set! h (call-leaf ld64 oh)))
        (call-leaf c_free cf)))
    (call-leaf c_free ins) (call-leaf c_free oh) (call-leaf c_free eb) (call-leaf c_free ec)
    (call-leaf c_free op) (call-leaf c_free sp) (call-leaf c_free line)
    (return h)))

(def bp14_shim_bucketize ((st u64) (in u64) (bs u64) (right i32)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (rf i64 (if (= (bit-and right 0xffffffff) 0) 0 1))
         (ok i64 (bit-and (call-leaf ml_bkt st in bs rf oh ec eb 256) 255))
         (h i64 (call-leaf ld64 oh)))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))

(def bp14_shim_adagrad ((st u64) (w u64) (g u64) (s u64) (v i64) (d i64) (lr f64) (wd f64) (eps f64)) -> u64
  (let* ((oh i64 (call-leaf c_calloc 1 8))
         (ec i64 (call-leaf dirty_buf 64))
         (eb i64 (call-leaf dirty_buf 256))
         (ok i64 (bit-and (call-leaf ml_ada st w g s v d lr wd eps oh ec eb 256) 255))
         (h i64 (call-leaf ld64 oh)))
    (call-leaf c_free eb) (call-leaf c_free ec) (call-leaf c_free oh)
    (return (if (= ok 0) 0 h))))
