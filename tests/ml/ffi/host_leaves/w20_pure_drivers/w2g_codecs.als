;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_codecs.als -- Checks without a mock device: the pair scan of
;;; w2gf_as_check_disjoint, the rounding helpers of the INT8 matrix product, every E4M3 and half-precision number, a CPU
;;; session through the C ABI, and the verb, epilogue and token parsers.

(extern-leaf check_disjoint "w2gf_as_check_disjoint"
  ((s i64) (sn i64) (count i64) (mask i64) (pair i64) (pn i64)) -> i64)
(extern-leaf e4m3_bits "w2gf_as_e4m3_to_f32_bits" ((b i64)) -> i64)
(extern-leaf qm_f32 "w2s_qm_f32" ((d f64)) -> f32)
(extern-leaf qm_i8 "w2s_qm_i8" ((d f64)) -> i64)
(extern-leaf pt_epilogue "w2s_epilogue"
  ((name i64) (ep i64) (bias_in i64) (bias_out i64) (aux_in i64) (aux_out i64)) -> i64)
(extern-leaf c_nextafterf "nextafterf" ((a f32) (b f32)) -> f32)
(extern-leaf c_nearbyint "nearbyint" ((d f64)) -> f64)
;; The C ABI of the runtime library under other names, because the alien_ prefix is reserved.
(extern-leaf ffi_create "w2f_create" ((backend i64) (device i64) (threads i64)) -> i64)
(extern-leaf ffi_upload "w2f_upload" ((st i64) (p i64) (n i64) (h i64)) -> i64)
(extern-leaf ffi_swish_fwd "w2f_swish_fwd" ((st i64) (desc i64)) -> i64)
(extern-leaf ffi_shampoo_create "w2f_shampoo_create"
  ((st i64) (r i64) (c i64) (b i64) (rank i64) (world i64) (h i64)) -> i64)
(extern-leaf ffi_shampoo_step "w2f_shampoo_step" ((st i64) (s i64) (w i64) (g i64) (opts i64)) -> i64)
(extern-leaf ffi_shampoo_destroy "w2f_shampoo_destroy" ((st i64) (s i64)) -> i64)
(extern-leaf ffi_free "w2f_free" ((st i64) (h i64)) -> i64)
(extern-leaf ffi_destroy "w2f_destroy" ((st i64)) -> i64)

(def- rnd () -> i64
  (let ((x i64 (call-leaf gget (offsetof G g_rng))))
    (set! x (bit-xor x (shl x 13))) (set! x (bit-xor x (shr x 7))) (set! x (bit-xor x (shl x 17)))
    (call-leaf gset (offsetof G g_rng) x)
    (return x)))
(def- below ((n i64)) -> i64 (return (urem (call-leaf rnd) n)))

;; ---- Disjoint slots ----

;; Bit 16 of meta marks a present slot, and bit 17 a device one.
(struct-layout Ref (handle u64) (addr u64) (nbytes u64) (alloc_bytes u64) (numel i64) (meta u64))
(def- ref_get ((s i64) (i i64) (off i64)) -> i64 (return (call-leaf ld64 (+ s (+ (* i (sizeof Ref)) off)))))
;; 1 if slots i and j may not be used together: one is writable, both hold bytes, and they are one tensor or share memory.
(def- clash ((s i64) (i i64) (j i64) (mask i64)) -> i64
  (let ((ma i64 (call-leaf ref_get s i (offsetof Ref meta))) (mb i64 (call-leaf ref_get s j (offsetof Ref meta)))
        (na i64 (call-leaf ref_get s i (offsetof Ref nbytes))) (nb i64 (call-leaf ref_get s j (offsetof Ref nbytes)))
        (a i64 (call-leaf ref_get s i (offsetof Ref addr))) (b i64 (call-leaf ref_get s j (offsetof Ref addr)))
        (meet i64 0))
    (if (or (= (bit-and ma 0x10000) 0) (= (bit-and mb 0x10000) 0) (= na 0) (= nb 0)) (return 0))
    (if (= (bit-and mask (bit-or (shl 1 i) (shl 1 j))) 0) (return 0))
    (if (= (call-leaf ref_get s i (offsetof Ref handle)) (call-leaf ref_get s j (offsetof Ref handle))) (return 1))
    (if (or (!= (bit-and ma 0x20000) (bit-and mb 0x20000)) (= a 0) (= b 0)) (return 0))
    (if (u<= a b) (if (u< (- b a) na) (set! meet 1)) (if (u< (- a b) nb) (set! meet 1)))
    (return meet)))
;; Every pair i < j in order. The first clash goes to pair.
(def- ref_disjoint ((s i64) (n i64) (mask i64) (pair i64)) -> i64
  (let ((i i64 0) (j i64 0))
    (while (< i n)
      (set! j (+ i 1))
      (while (< j n)
        (if (= (call-leaf clash s i j mask) 1)
          (progn (call-leaf st64 pair i) (call-leaf st64 (+ pair 8) j) (return 1)))
        (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return 0)))
;; An address: null, just above null, near the top, or in one small arena.
(def- random_addr ((span i64)) -> i64
  (let ((w i64 (call-leaf below 16)))
    (cond
      ((= w 0) (return 0))
      ((= w 1) (return (+ 1 (call-leaf below 32))))
      ((= w 2) (return (- -1 (call-leaf below 64))))
      (else (return (+ 0x1000 (* (call-leaf below span) 16)))))))
(def- random_ref ((p i64) (span i64)) -> i64
  (let ((n i64 0) (meta i64 0))
    (call-leaf st64 (+ p (offsetof Ref handle)) (+ 1 (call-leaf below (* 4 span))))
    (call-leaf st64 (+ p (offsetof Ref addr)) (call-leaf random_addr span))
    (if (!= (call-leaf below 8) 0) (set! n (+ 1 (call-leaf below 40))))
    (call-leaf st64 (+ p (offsetof Ref nbytes)) n) (call-leaf st64 (+ p (offsetof Ref alloc_bytes)) n)
    (call-leaf st64 (+ p (offsetof Ref numel)) 1)
    (if (!= (call-leaf below 8) 0) (set! meta 0x10000))
    (if (= (call-leaf below 4) 0) (set! meta (bit-or meta 0x20000)))
    (return (call-leaf st64 (+ p (offsetof Ref meta)) meta))))
;; Two words of -7, which a call without a clash must leave alone.
(def- blank_pair () -> i64
  (let ((p i64 (call-leaf alloc 16))) (call-leaf st64 p -7) (call-leaf st64 (+ p 8) -7) (return p)))
;; One random set of at most 32 slots. Crowded sets collide early, and sparse ones often stay disjoint. Returns the result.
(def- disjoint_case () -> i64
  (let ((n i64 (call-leaf below 33)) (mask i64 0xffffffff) (span i64 0) (s i64 0) (i i64 0)
        (got i64 (call-leaf blank_pair))
        (want i64 (call-leaf blank_pair)) (rc i64 0))
    (if (!= (call-leaf below 3) 0) (set! mask (bit-and 0xffffffff (bit-and (call-leaf rnd) (call-leaf rnd)))))
    (set! span (if (!= (call-leaf below 2) 0) 64 4096))
    (set! s (call-leaf alloc (* n (sizeof Ref))))
    (while (< i n) (call-leaf random_ref (+ s (* i (sizeof Ref))) span) (set! i (+ i 1)))
    (set! rc (call-leaf check_disjoint s (* n (sizeof Ref)) n mask got 16))
    (if (!= rc (call-leaf ref_disjoint s n mask want)) (call-leaf die (bytes "check_disjoint result")))
    (if (!= (call-leaf c_int (call-leaf c_memcmp got want 16)) 0) (call-leaf die (bytes "check_disjoint pair")))
    (call-leaf c_free s) (call-leaf c_free got) (call-leaf c_free want)
    (return rc)))
(def- check_disjoint_pairs () -> i64
  (let ((it i64 0) (hits i64 0) (s i64 (call-leaf zalloc 1584)) (short i64 (call-leaf zalloc 47))
        (pair i64 (call-leaf blank_pair)))
    (while (< it 40000) (if (= (call-leaf disjoint_case) 1) (set! hits (+ hits 1))) (set! it (+ it 1)))
    (if (or (<= hits 4000) (>= hits 36000)) (call-leaf die (bytes "random slots are not varied")))
    (if (!= (call-leaf check_disjoint s -48 1 1 pair 16) -1) (call-leaf die (bytes "negative slot length")))
    (if (!= (call-leaf check_disjoint short 47 1 1 pair 16) -1) (call-leaf die (bytes "short slot length")))
    (if (!= (call-leaf check_disjoint s 1584 -1 1 pair 16) -1) (call-leaf die (bytes "negative slot count")))
    ;; 33 slots are one more than the leaf accepts.
    (if (or (!= (call-leaf check_disjoint s 1584 33 1 pair 16) -1) (!= (call-leaf ld64 pair) -7))
      (call-leaf die (bytes "too many slots")))
    (call-leaf c_free s) (call-leaf c_free short)
    (return (call-leaf c_free pair))))

;; ---- Rounding helpers of the INT8 matrix product ----

(def- is_nan ((x f64)) -> i64 (return (- 1 (f64-eq x x))))
;; Rounding to odd is exact, or gives an odd f32 with the exact value strictly between it and its neighbor. d is the value
;; and f the result, with its bits in u.
(def- odd_ok ((d f64) (f f64) (rn f64) (u i64)) -> i64
  (let ((next f64 0.0))
    (if (= (call-leaf is_nan d) 1) (return (call-leaf is_nan f)))
    (if (or (= (f64-eq (f64-abs rn) (bits->f64 0x7FF0000000000000)) 1) (= (f64-eq d 0.0) 1))
      (return (if (= (f64->bits f) (f64->bits rn)) 1 0)))
    (if (= (f64-eq f d) 1) (return 1))
    (if (= (bit-and u 1) 0) (return 0))
    (if (= (f64-lt f d) 1)
      (progn (set! next (f32->f64 (call-leaf c_nextafterf (bits->f32 u) (bits->f32 0x7F800000))))
        (return (f64-gt next d))))
    (set! next (f32->f64 (call-leaf c_nextafterf (bits->f32 u) (bits->f32 0xFF800000))))
    (return (f64-lt next d))))
;; Nearest integer with ties to even, limited to -127 and 127, or 0 for NaN.
(def- ref_i8 ((d f64)) -> i64
  (if (= (call-leaf is_nan d) 1) (return 0))
  (if (= (f64-ge d 127.0) 1) (return 127))
  (if (= (f64-le d -127.0) 1) (return -127))
  (return (f64->i64 (call-leaf c_nearbyint d))))
(def- check_qm ((bits i64)) -> i64
  (let ((d f64 (bits->f64 bits)) (u i64 0) (small i64 0))
    (set! u (f32->bits (call-leaf qm_f32 d))) (set! small (call-leaf qm_i8 d))
    (if (= (call-leaf odd_ok d (f32->f64 (bits->f32 u)) (f32->f64 (f64->f32 d)) u) 0)
      (call-leaf die (bytes "f64 to f32 rounding to odd")))
    (if (!= (sar (shl small 56) 56) (call-leaf ref_i8 d)) (call-leaf die (bytes "f64 to i8 rounding")))
    (return 0)))
(const-table qm_edges (array u64 19)
  (0 0x8000000000000000 1 0x369fffffffffffff 0x36a0000000000000 0x36a0000000000001 0x380fffffffffffff 0x3810000000000000
   0x3fe0000000000000 0x3fe0000000000001 0x3ff8000000000000 0x4004000000000000 0x405fc00000000000 0x405fe00000000000
   0x47efffffefffffff 0x47effffff0000000 0x7ff0000000000000 0xfff0000000000000 0x7ff8000000000000))
(def- check_qm_rounding () -> i64
  (let ((i i64 0) (v i64 -32768))
    (while (< i 19) (call-leaf check_qm (table-ref qm_edges i)) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 20000) (call-leaf check_qm (call-leaf rnd)) (set! i (+ i 1)))
    (while (<= v 32768) (call-leaf check_qm (f64->bits (f64/ (i64->f64 v) 256.0))) (set! v (+ v 1)))
    (return 0)))

;; ---- Narrow floats ----

(def- ref_f16 ((h i64)) -> i64
  (let ((s i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 31)) (m i64 (bit-and h 1023)))
    (if (= e 31) (return (bit-or s (bit-or 0x7f800000 (shl m 13)))))
    (if (!= e 0) (return (bit-or s (bit-or (shl (+ e 112) 23) (shl m 13)))))
    (if (= m 0) (return s))
    (set! e 113)
    (while (= (bit-and m 0x400) 0) (set! m (shl m 1)) (set! e (- e 1)))
    (return (bit-or s (bit-or (shl e 23) (shl (bit-and m 1023) 13))))))
(def- ref_e4m3 ((b i64)) -> i64
  (let ((s i64 (shl (bit-and b 0x80) 24)) (e i64 (bit-and (shr b 3) 15)) (m i64 (bit-and b 7)) (sh i64 0))
    (if (and (= e 15) (= m 7)) (return 0x7fc00000))
    (if (> e 0) (return (bit-or s (bit-or (shl (+ e 120) 23) (shl m 20)))))
    (if (= m 0) (return s))
    (set! sh (cond ((>= m 4) 1) ((>= m 2) 2) (else 3)))
    (return (bit-or s (bit-or (shl (- 121 sh) 23) (shl (bit-and (shl m sh) 7) 20))))))
(def- check_codecs () -> i64
  (let ((b i64 0))
    (while (< b 256)
      (if (!= (bit-and (call-leaf e4m3_bits b) 0xffffffff) (call-leaf ref_e4m3 b))
        (call-leaf die (bytes "E4M3 to f32")))
      (set! b (+ b 1)))
    (set! b 0)
    (while (< b 65536)
      (if (!= (bit-and (call-leaf a_f16_to_f32_bits b) 0xffffffff) (call-leaf ref_f16 b))
        (call-leaf die (bytes "f16 to f32")))
      (set! b (+ b 1)))
    (return 0)))

;; ---- CPU session ----

(struct-layout SwishDesc
  (x u64) (res u64) (gamma u64) (beta u64) (res_out u64) (y u64) (rest (array u64 5)) (m i64) (d i64) (eps u32)
  (scale u32) (mode u32)
  (reserved u32))
;; lr, two betas, eps, weight decay, then Adam grafting and adaptive root iterations: 0.05, 0.75, 0.875, 0.001, 0.01, 0, 0.
(const-table shampoo_opts (array u32 7) (0x3D4CCCCD 0x3F400000 0x3F600000 0x3A83126F 0x3C23D70A 0 0))
(def- ok ((rc i64) (what i64)) -> i64
  (if (= (call-leaf c_int rc) 0) (return 0))
  (call-leaf t_reset) (call-leaf t_s (bytes "CPU session call ")) (call-leaf t_u what)
  (call-leaf t_s (bytes " returned "))
  (call-leaf t_i (call-leaf c_int rc)) (call-leaf t_byte 10) (call-leaf t_out 2)
  (return (call-leaf c_exit 1)))
(def- eighths ((n i64)) -> i64 (return (f32->bits (f32/ (i64->f32 n) (f32 8.0)))))
;; Upload 16 floats (i * step + first) / 8 and return the handle.
(def- upload ((st i64) (first i64) (step i64)) -> i64
  (let ((p i64 (call-leaf alloc 64)) (h i64 (call-leaf alloc 8)) (i i64 0) (r i64 0))
    (while (< i 16) (call-leaf st32 (+ p (* i 4)) (call-leaf eighths (+ (* i step) first))) (set! i (+ i 1)))
    (call-leaf ok (call-leaf ffi_upload st p 16 h) 1)
    (set! r (call-leaf ld64 h))
    (call-leaf c_free p) (call-leaf c_free h)
    (return r)))
(def- cpu_session () -> i64
  (let ((cpu i64 (call-leaf cstr (bytes "cpu"))) (st i64 0) (x i64 0) (g i64 0) (y i64 0)
        (d i64 (call-leaf zalloc (sizeof SwishDesc)))
        (h i64 (call-leaf alloc 8)) (o i64 (call-leaf alloc 28)) (i i64 0))
    (set! st (call-leaf ffi_create cpu -1 1))
    (if (= st 0) (call-leaf die (bytes "no CPU session")))
    (set! x (call-leaf upload st -16 2)) (set! g (call-leaf upload st 4 0)) (set! y (call-leaf upload st 0 0))
    (call-leaf st64 (+ d (offsetof SwishDesc x)) x) (call-leaf st64 (+ d (offsetof SwishDesc y)) y)
    (call-leaf st64 (+ d (offsetof SwishDesc m)) 4) (call-leaf st64 (+ d (offsetof SwishDesc d)) 4)
    (call-leaf st32 (+ d (offsetof SwishDesc eps)) 0x3727C5AC) ; 1e-5
    (call-leaf ok (call-leaf ffi_swish_fwd st d) 2)
    (call-leaf ok (call-leaf ffi_shampoo_create st 4 4 4 0 1 h) 3)
    (while (< i 7) (call-leaf st32 (+ o (* i 4)) (table-ref shampoo_opts i)) (set! i (+ i 1)))
    (call-leaf ok (call-leaf ffi_shampoo_step st (call-leaf ld64 h) x g o) 4)
    (call-leaf ok (call-leaf ffi_shampoo_destroy st (call-leaf ld64 h)) 5)
    (call-leaf ok (call-leaf ffi_free st x) 6) (call-leaf ok (call-leaf ffi_free st g) 7)
    (call-leaf ok (call-leaf ffi_free st y) 8)
    (call-leaf ffi_destroy st)
    (call-leaf c_free cpu) (call-leaf c_free d) (call-leaf c_free h)
    (return (call-leaf c_free o))))

;; ---- Parsers ----

;; The built text must be a MoE verb. Returns the first word of its description.
(def- verb_word () -> i64
  (let ((n i64 (call-leaf gget (offsetof G txt_n))) (v i64 0) (o i64 (call-leaf alloc 64)) (r i64 0))
    (set! v (call-leaf t_dup))
    (if (!= (call-leaf m_parse_verb v n o 64) 1) (call-leaf die (bytes "MoE verb not recognized")))
    (set! r (call-leaf ld64 o))
    (call-leaf c_free v) (call-leaf c_free o)
    (return r)))
(def- verb ((s (slice u8))) -> i64 (call-leaf t_reset) (call-leaf t_s s) (return (call-leaf verb_word)))
(def- check_verbs () -> i64
  (call-leaf verb (bytes "MOE_ROUTER_TOPK")) (call-leaf verb (bytes "MOE_PERMUTE_FWD"))
  (call-leaf verb (bytes "MOE_UNPERMUTE_COMBINE"))
  (call-leaf verb (bytes "MOE_UNPERMUTE_BWD")) (call-leaf verb (bytes "MOE_ROUTER_BWD"))
  (call-leaf verb (bytes "MOE_GROUPED_GEMM_F32"))
  (call-leaf verb (bytes "MOE_GROUPED_GEMM_BF16")) (call-leaf verb (bytes "MOE_GROUPED_GEMM_BWD_F32"))
  (call-leaf verb (bytes "MOE_GROUPED_GEMM_BWD_BF16"))
  (if (!= (call-leaf verb (bytes "MOE_PERMUTE_BWD")) 7) (call-leaf die (bytes "MOE_PERMUTE_BWD is not verb 7")))
  (return 0))
;; cuBLASLt epilogue of a name, or -1.
(def- epilogue ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf cstr s)) (ep i64 (call-leaf alloc 4)) (b i64 (call-leaf alloc 4)) (r i64 -1))
    (if (!= (bit-and 255 (call-leaf pt_epilogue p ep b (+ b 1) (+ b 2) (+ b 3))) 0) (set! r (call-leaf lds32 ep)))
    (call-leaf c_free p) (call-leaf c_free ep) (call-leaf c_free b)
    (return r)))
(def- check_epilogues () -> i64
  (if (or (!= (call-leaf epilogue (bytes "none")) 1) (!= (call-leaf epilogue (bytes "bias")) 4)
          (!= (call-leaf epilogue (bytes "gelu")) 32)
          (!= (call-leaf epilogue (bytes "gelu_aux")) 160) (!= (call-leaf epilogue (bytes "dgelu")) 192)
          (!= (call-leaf epilogue (bytes "gelu_bias")) 36) (!= (call-leaf epilogue (bytes "gelu_aux_bias")) 164)
          (!= (call-leaf epilogue (bytes "dgelu_bgrad")) 208))
    (call-leaf die (bytes "epilogue value")))
  (if (!= (call-leaf epilogue (bytes "unknown")) -1) (call-leaf die (bytes "unknown epilogue accepted")))
  (return 0))
;; A sliced tensor name with an escaped dot: rows 0 to 8 and columns 0 to 128.
(def- check_token () -> i64
  (let ((tok i64 (call-leaf cstr (bytes "blk%2E0@0:8:0:128"))) (pfx i64 (call-leaf alloc 64))
        (o i64 (call-leaf alloc 48)))
    (if (or (= (call-leaf a_parse_sym_tok tok 17 pfx 64 o 48) 0) (= (call-leaf ld64 o) 0)
            (= (call-leaf is_text pfx (bytes "blk.0")) 0)
            (!= (call-leaf ld64 (+ o 16)) 8) (!= (call-leaf ld64 (+ o 32)) 128))
      (call-leaf die (bytes "sliced tensor name")))
    (call-leaf c_free tok) (call-leaf c_free pfx)
    (return (call-leaf c_free o))))
