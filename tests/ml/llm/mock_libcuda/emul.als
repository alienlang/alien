;;; tests/ml/llm/mock_libcuda/emul.als -- Part 3 of the mock CUDA driver: CPU versions of the sampler, AWQ, fused-epilogue,
;;; RoPE and block-table kernels. All arithmetic is f32 where the kernel's is, so results are exact to the bit.
;;; `pp` is the launch parameter array: an array of addresses, one for each parameter value.

;; ---- Parameters and element access ----

;; Parameter i as a 64-bit word, a signed 32-bit word and an f32.
(def- pu ((pp i64) (i i64)) -> i64 (return (call-leaf ld (call-leaf ld (+ pp (shl i 3))))))
(def- pint ((pp i64) (i i64)) -> i64 (return (call-leaf ldi (call-leaf ld (+ pp (shl i 3))))))
(def- ldf ((a i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (ptr-load-f32 p z))))
(def- pf ((pp i64) (i i64)) -> f32 (return (call-leaf ldf (call-leaf ld (+ pp (shl i 3))))))
(def- stof ((a i64) (v f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (ptr-put-f32! p z v) (return 0)))

;; bf16 bits to f32.
(def- bf_f32 ((u i64)) -> f32 (return (bits->f32 (shl u 16))))
;; f32 to bf16 bits, round to nearest even.
(def- f32_bf ((x f32)) -> i64
  (let ((u i64 (f32->bits x)))
    (return (shr (bit-and (+ (+ u 32767) (bit-and (shr u 16) 1)) 0xffffffff) 16))))
;; bf16 load and store.
(def- ldbf ((a i64)) -> f32 (return (call-leaf bf_f32 (call-leaf ldh a))))
(def- stbf ((a i64) (x f32)) -> i64 (return (call-leaf stoh a (call-leaf f32_bf x))))

;; Round m >> sh to nearest even, given m and the shift.
(def- shr_even ((m i64) (sh i64)) -> i64
  (let* ((r i64 (shr m sh)) (rem i64 (bit-and m (- (shl 1 sh) 1))) (half i64 (shl 1 (- sh 1))))
    (if (or (> rem half) (and (= rem half) (= (bit-and r 1) 1))) (set! r (+ r 1)))
    (return r)))
;; f32 to IEEE half bits, round to nearest even.
(def- f32_f16 ((v f32)) -> i64
  (let* ((x i64 (f32->bits v)) (s i64 (bit-and (shr x 16) 32768)) (be i64 (bit-and (shr x 23) 255)) (m i64 (bit-and x 8388607))
         (e i64 (- be 112)))
    (if (= be 255) (return (bit-or (bit-or s 31744) (if (!= m 0) 512 0))))
    (if (>= e 31) (return (bit-or s 31744)))
    (if (< e -10) (return s))
    (if (<= e 0) (return (bit-or s (call-leaf shr_even (bit-or m 8388608) (- 14 e)))))
    (return (+ s (+ (shl e 10) (call-leaf shr_even m 13))))))

;; Token count in the step descriptor at parameter i, or 0 without a descriptor.
(def- ntok ((pp i64) (i i64)) -> i64
  (let ((d i64 (call-leaf pu pp i)))
    (if (= d 0) (return 0))
    (return (call-leaf ldi (+ d 8)))))
;; Sum of sk partial results that lie `stride` bytes apart.
(def- sum_parts ((a i64) (stride i64) (sk i64)) -> f32
  (let ((k i64 0) (x f32 0.0))
    (while (< k sk)
      (set! x (f32+ x (call-leaf ldf a)))
      (set! a (+ a stride))
      (set! k (+ k 1)))
    (return x)))
;; 1 if n floats are neither all zero nor all equal, so that swapped or missing inputs would change the result.
(def- asym ((a i64) (n i64)) -> i64
  (let ((i i64 0) (nz i64 0) (df i64 0) (x f32 0.0) (first f32 (call-leaf ldf a)))
    (while (< i n)
      (set! x (call-leaf ldf (+ a (shl i 2))))
      (set! nz (bit-or nz (f32-ne x 0.0)))
      (set! df (bit-or df (f32-ne x first)))
      (set! i (+ i 1)))
    (return (bit-and nz df))))
;; 1 if any of n 16-bit words is not zero.
(def- nz16 ((a i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (call-leaf ldh (+ a (shl i 1))) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))
;; Flip the low bit of a 16-bit result when a test asks for a corrupt fused kernel.
(def- corrupt_if_armed ((a i64) (nt i64)) -> i64
  (if (and (!= a 0) (> nt 0))
    (if (!= (call-leaf get (offsetof St corrupt_fused)) 0) (call-leaf stoh a (bit-xor (call-leaf ldh a) 1))))
  (return 0))

;; ---- Sampler ----

;; Uniform value in (0, 1) from Philox 4x32-10, keyed by the seed and the absolute position.
(def- philox ((seed i64) (apos i64)) -> f32
  (let* ((c0 i64 (bit-and apos 0xffffffff)) (c1 i64 (shr seed 32)) (c2 i64 (bit-and seed 0xffffffff)) (c3 i64 0x9E3779B9)
         (k0 i64 (bit-xor c2 0xBB67AE85)) (k1 i64 (bit-xor c1 0x3C6EF372)) (p0 i64 0) (p1 i64 0) (r i64 0))
    (while (< r 10)
      (set! p0 (* 0xD2511F53 c0))
      (set! p1 (* 0xCD9E8D57 c2))
      (set! c0 (bit-xor (bit-xor (shr p1 32) c1) k0))
      (set! c1 (bit-and p1 0xffffffff))
      (set! c2 (bit-xor (bit-xor (shr p0 32) c3) k1))
      (set! c3 (bit-and p0 0xffffffff))
      (set! k0 (bit-and (+ k0 0x9E3779B9) 0xffffffff))
      (set! k1 (bit-and (+ k1 0xBB67AE85) 0xffffffff))
      (set! r (+ r 1)))
    (return (f32* (f32+ (i64->f32 (shr c0 9)) 0.5) (bits->f32 0x34000000)))))

;; Sort n signed words in descending order (Shell sort).
(def- sort_desc ((a i64) (n i64)) -> i64
  (let ((gap i64 (shr n 1)) (i i64 0) (j i64 0) (x i64 0))
    (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a)
      (while (> gap 0)
        (set! i gap)
        (while (< i n)
          (set! x (ptr-load-u64 p i))
          (set! j i)
          (while (and (>= j gap) (< (ptr-load-u64 p (- j gap)) x))
            (ptr-put-u64! p j (ptr-load-u64 p (- j gap)))
            (set! j (- j gap)))
          (ptr-put-u64! p j x)
          (set! i (+ i 1)))
        (set! gap (shr gap 1))))
    (return 0)))

;; Token of the largest finite logit of a row of v, the first one on a tie, or -1. Signed magnitudes compare like the values.
(def- argmax ((row i64) (v i64)) -> i64
  (let ((i i64 0) (u i64 0) (best i64 -1) (top i64 -65536))
    (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p row)
      (while (< i v)
        (set! u (ptr-load-u16 p i))
        (if (!= (bit-and u 32640) 32640)
          (progn
            (set! u (if (>= u 32768) (- 32768 u) u))
            (if (> u top)
              (progn
                (set! top u)
                (set! best i)))))
        (set! i (+ i 1))))
    (return best)))

;; Fill `keys` with one word for each finite logit of a row and return their count. Descending order of the words is
;; descending order of the logits, then ascending order of the token. The low half is 0x7fffffff - token.
(def- logit_keys ((keys i64) (row i64) (v i64)) -> i64
  (let ((i i64 0) (n i64 0) (u i64 0))
    (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p row)
      (let-mv ((k (ptr u64 mut)) (y i64)) (call-leaf as_u64p keys)
        (while (< i v)
          (set! u (ptr-load-u16 p i))
          (if (!= (bit-and u 32640) 32640)
            (progn
              (ptr-put-u64! k n (+ (shl (if (>= u 32768) (- 32768 u) u) 32) (- 2147483647 i)))
              (set! n (+ n 1))))
          (set! i (+ i 1)))))
    (return n)))

;; Temperature, top-k and top-p choice among nc sorted keys. `ps` has room for nc floats.
(def- pick_token ((keys i64) (ps i64) (row i64) (nc i64) (temp f32) (topp f32) (unit f32)) -> i64
  (let ((i i64 0) (kept i64 nc) (acc f64 0.0) (z f64 0.0) (x f32 0.0) (best f32 0.0))
    (while (< i nc)
      (set! x (call-leaf ldbf (+ row (shl (- 2147483647 (bit-and (call-leaf ld (+ keys (shl i 3))) 0xffffffff)) 1))))
      (if (= i 0) (set! best x))
      (set! x (call-leaf c_expf (f32/ (f32- x best) temp)))
      (call-leaf stof (+ ps (shl i 2)) x)
      (set! z (f64+ z (f32->f64 x)))
      (set! i (+ i 1)))
    (if (and (= (f32-gt topp 0.0) 1) (= (f32-lt topp (f32 0.9999)) 1))
      (progn
        (set! kept 0)
        (while (< kept nc)
          (set! acc (f64+ acc (f32->f64 (call-leaf ldf (+ ps (shl kept 2))))))
          (set! kept (+ kept 1))
          (if (= (f64-ge acc (f64* (f32->f64 topp) z)) 1) (break)))))
    (set! z 0.0)
    (set! i 0)
    (while (< i kept)
      (set! z (f64+ z (f32->f64 (call-leaf ldf (+ ps (shl i 2))))))
      (set! i (+ i 1)))
    (set! z (f64* (f32->f64 unit) z))
    (set! acc 0.0)
    (set! i 0)
    (while (< i (- kept 1))
      (set! acc (f64+ acc (f32->f64 (call-leaf ldf (+ ps (shl i 2))))))
      (if (= (f64-ge acc z) 1) (break))
      (set! i (+ i 1)))
    (return (- 2147483647 (bit-and (call-leaf ld (+ keys (shl i 3))) 0xffffffff)))))

;; k_sample_rows: greedy or stochastic token for each logits row. A row without a finite logit gives -1.
(def- emul_sample_rows ((pp i64)) -> i64
  (let* ((out i64 (call-leaf pu pp 0))
         (lg i64 (call-leaf pu pp 1))
         (desc i64 (call-leaf pu pp 2))
         (v i64 (call-leaf pint pp 3))
         (nr i64 (call-leaf ldi (+ desc 20)))
         (r i64 0)
         (row i64 lg)
         (r4 i64 0)
         (nc i64 0)
         (topk i64 0)
         (best i64 0)
         (keys i64 0)
         (ps i64 0)
         (temp f32 0.0))
    (if (<= nr 0) (return 0))
    (set! keys (call-leaf c_malloc (+ (shl v 3) 8)))
    (set! ps (call-leaf c_malloc (+ (shl v 2) 8)))
    (while (< r nr)
      (set! r4 (+ desc (shl r 2)))
      (set! temp (call-leaf ldf (+ r4 72812)))
      (set! topk (call-leaf ldi (+ r4 74860)))
      (set! best (call-leaf argmax row v))
      (if (and (>= best 0) (= (f32-le temp (f32 0.00001)) 0) (!= topk 1))
        (progn
          (set! nc (call-leaf logit_keys keys row v))
          (call-leaf sort_desc keys nc)
          (if (and (> topk 1) (< topk nc)) (set! nc topk))
          (set! best (call-leaf pick_token keys ps row nc temp (call-leaf ldf (+ r4 73836))
                       (call-leaf philox (call-leaf ld (+ (+ desc 75888) (shl r 3))) (call-leaf ldi (+ r4 77936)))))))
      (call-leaf stoi (+ out (shl r 2)) best)
      (set! row (+ row (shl v 1)))
      (set! r (+ r 1)))
    (call-leaf c_free ps)
    (call-leaf c_free keys)
    (return 0)))

;; Mark element 0 of the first four logits rows with a bf16 that names the submission, so that tests can tell which step
;; wrote them.
(def- stamp_logits ((pp i64)) -> i64
  (let* ((lg i64 (call-leaf pu pp 1)) (v i64 (call-leaf pint pp 3)) (nr i64 (call-leaf ldi (+ (call-leaf pu pp 2) 20)))
         (g i64 (+ (call-leaf hit (offsetof St gen)) 1)) (r i64 0))
    (while (and (< r nr) (< r 4))
      (call-leaf stbf (+ lg (shl (* r v) 1)) (i64->f32 (+ (+ (* (bit-and g 63) 4) r) 1)))
      (set! r (+ r 1)))
    (return 0)))

;; ---- AWQ ----

;; k_awq_dequant_to_fp32: 4-bit weights in groups of 128 to f32.
(def- emul_awq_dequant ((pp i64)) -> i64
  (let* ((dst i64 (call-leaf pu pp 0)) (qw i64 (call-leaf pu pp 1)) (sc i64 (call-leaf pu pp 2)) (zr i64 (call-leaf pu pp 3))
         (nn i64 (call-leaf pint pp 4)) (kk i64 (call-leaf pint pp 5)) (k8 i64 (sar kk 3)) (ng i64 (sar kk 7))
         (n i64 0) (kw i64 0) (j i64 0) (pk i64 0) (g i64 0) (s f32 0.0) (z f32 0.0))
    (while (< n nn)
      (set! kw 0)
      (while (< kw k8)
        (set! pk (call-leaf ldi (+ qw (shl (+ (* n k8) kw) 2))))
        (set! g (+ (* n ng) (shr kw 4)))
        (set! s (call-leaf ldf (+ sc (shl g 2))))
        (set! z (i64->f32 (call-leaf ldb (+ zr g))))
        (set! j 0)
        (while (< j 8)
          (call-leaf stof (+ dst (shl (+ (+ (* n kk) (shl kw 3)) j) 2))
            (f32* (f32- (i64->f32 (bit-and (shr pk (shl j 2)) 15)) z) s))
          (set! j (+ j 1)))
        (set! kw (+ kw 1)))
      (set! n (+ n 1)))
    (return 0)))

;; k_awq_repack: column-major checkpoint words to row-major words, with scales and zero points transposed.
(def- emul_awq_repack ((pp i64)) -> i64
  (let* ((qwp i64 (call-leaf pu pp 0)) (sct i64 (call-leaf pu pp 1)) (zrt i64 (call-leaf pu pp 2)) (qw i64 (call-leaf pu pp 3))
         (qz i64 (call-leaf pu pp 4)) (sc i64 (call-leaf pu pp 5)) (nn i64 (call-leaf pint pp 6)) (kk i64 (call-leaf pint pp 7))
         (k8 i64 (sar kk 3)) (n8 i64 (sar nn 3)) (ng i64 (sar kk 7)) (n i64 0) (i i64 0) (j i64 0) (ash i64 0) (pk i64 0))
    (while (< n nn)
      ;; Rows 0 to 7 of a word sit at nibbles 0, 4, 1, 5, 2, 6, 3, 7.
      (set! ash (shl (bit-or (shr (bit-and n 7) 1) (shl (bit-and n 1) 2)) 2))
      (set! i 0)
      (while (< i k8)
        (set! pk 0)
        (set! j 0)
        (while (< j 8)
          (set! pk (bit-or pk (shl (bit-and (shr (call-leaf ldi (+ qw (shl (+ (* (+ (shl i 3) j) n8) (shr n 3)) 2))) ash) 15) (shl j 2))))
          (set! j (+ j 1)))
        (call-leaf stoi (+ qwp (shl (+ (* n k8) i) 2)) pk)
        (set! i (+ i 1)))
      (set! i 0)
      (while (< i ng)
        (call-leaf stoi (+ sct (shl (+ (* n ng) i) 2)) (call-leaf ldi (+ sc (shl (+ (* i nn) n) 2))))
        (let-mv ((zp (ptr u8 mut)) (z i64)) (call-leaf as_u8p zrt)
          (ptr-put-u8! zp (+ (* n ng) i) (bit-and (shr (call-leaf ldi (+ qz (shl (+ (* i n8) (shr n 3)) 2))) ash) 15)))
        (set! i (+ i 1)))
      (set! n (+ n 1)))
    (return 0)))

;; ---- RMSNorm ----

;; Add dv (h floats) to the residual row `res`, then write its RMSNorm with weights w to o (bf16) and o16 (half) if set.
(def- rms_row ((res i64) (dv i64) (w i64) (h i64) (eps f32) (o i64) (o16 i64)) -> i64
  (let ((i i64 0) (b i64 0) (ssq f32 0.0) (x f32 0.0) (inv f32 0.0))
    (while (< i h)
      (set! b (shl i 1))
      (set! x (f32+ (call-leaf ldbf (+ res b)) (call-leaf ldf (+ dv (shl i 2)))))
      (call-leaf stbf (+ res b) x)
      (set! ssq (call-leaf c_fmaf x x ssq))
      (set! i (+ i 1)))
    (set! inv (f32/ 1.0 (f32-sqrt (f32+ (f32/ ssq (i64->f32 h)) eps))))
    (set! i 0)
    (while (< i h)
      (set! b (shl i 1))
      (set! x (f32* (f32* (call-leaf ldbf (+ res b)) inv) (call-leaf ldbf (+ w b))))
      (call-leaf stbf (+ o b) x)
      (if (!= o16 0) (call-leaf stoh (+ o16 b) (call-leaf f32_f16 x)))
      (set! i (+ i 1)))
    (return 0)))

;; k_add_rmsnorm.
(def- emul_add_rms ((pp i64)) -> i64
  (let* ((o i64 (call-leaf pu pp 0)) (o16 i64 (call-leaf pu pp 1)) (res i64 (call-leaf pu pp 2)) (dl i64 (call-leaf pu pp 3))
         (w i64 (call-leaf pu pp 4)) (nt i64 (call-leaf ntok pp 5)) (h i64 (call-leaf pint pp 6)) (eps f32 (call-leaf pf pp 7))
         (dv i64 (call-leaf c_malloc (+ (shl h 2) 8))) (r i64 0) (i i64 0) (b i64 0))
    (while (< r nt)
      (set! b (* r (shl h 1)))
      (set! i 0)
      (while (< i h)
        (call-leaf stof (+ dv (shl i 2)) (call-leaf ldbf (+ (+ dl b) (shl i 1))))
        (set! i (+ i 1)))
      (call-leaf rms_row (+ res b) dv w h eps (+ o b) (if (!= o16 0) (+ o16 b) 0))
      (set! r (+ r 1)))
    (call-leaf c_free dv)
    (return 0)))

;; k_splitk_reduce_add_rmsnorm: k_marlin_splitk_reduce and k_add_rmsnorm in one kernel.
(def- emul_fused_rms ((pp i64)) -> i64
  (let* ((res i64 (call-leaf pu pp 0))
         (o i64 (call-leaf pu pp 1))
         (o16 i64 (call-leaf pu pp 2))
         (part i64 (call-leaf pu pp 3))
         (w i64 (call-leaf pu pp 4))
         (nt i64 (call-leaf ntok pp 5))
         (stride i64 0)
         (h i64 (call-leaf pint pp 7))
         (sk i64 (call-leaf pint pp 8))
         (eps f32 (call-leaf pf pp 9))
         (dv i64 (call-leaf c_malloc (+ (shl h 2) 8)))
         (r i64 0)
         (i i64 0)
         (b i64 0))
    (set! stride (shl (* (call-leaf pint pp 6) h) 2))
    (if (and (= (call-leaf asym part h) 1)
          (= (call-leaf nz16 res h) 1)
          (= (call-leaf nz16 w h) 1))
      (call-leaf hit (offsetof St fused_live)))
    (while (< r nt)
      (set! i 0)
      (while (< i h)
        (call-leaf stof (+ dv (shl i 2))
          (call-leaf bf_f32 (call-leaf f32_bf (call-leaf sum_parts (+ part (shl (+ (* r h) i) 2)) stride sk))))
        (set! i (+ i 1)))
      (set! b (* r (shl h 1)))
      (call-leaf rms_row (+ res b) dv w h eps (+ o b) (if (!= o16 0) (+ o16 b) 0))
      (set! r (+ r 1)))
    (call-leaf corrupt_if_armed o nt)
    (call-leaf c_free dv)
    (return 0)))

;; k_marlin_splitk_reduce: add up the split-K partial products.
(def- emul_marlin_reduce ((pp i64)) -> i64
  (let* ((y i64 (call-leaf pu pp 0)) (part i64 (call-leaf pu pp 1)) (mb i64 (call-leaf pint pp 3)) (n i64 (call-leaf pint pp 4))
         (sk i64 (call-leaf pint pp 5)) (total i64 (* (if (!= (call-leaf pu pp 2) 0) (call-leaf ntok pp 2) mb) n))
         (stride i64 (shl (* mb n) 2)) (i i64 0))
    (while (< i total)
      (call-leaf stbf (+ y (shl i 1)) (call-leaf sum_parts (+ part (shl i 2)) stride sk))
      (set! i (+ i 1)))
    (return 0)))

;; ---- SwiGLU ----

;; silu(g) * u, stored as a half in o16 if set, else as a bf16 in o.
(def- silu_store ((g f32) (u f32) (o i64) (o16 i64) (i i64)) -> i64
  (let ((y f32 (f32* (f32/ g (f32+ 1.0 (call-leaf c_expf (f32-neg g)))) u)))
    (if (!= o16 0)
      (call-leaf stoh (+ o16 (shl i 1)) (call-leaf f32_f16 y))
      (call-leaf stbf (+ o (shl i 1)) y))
    (return 0)))

;; k_silu_mul.
(def- emul_silu_mul ((pp i64)) -> i64
  (let* ((o i64 (call-leaf pu pp 0)) (o16 i64 (call-leaf pu pp 1)) (gu i64 (call-leaf pu pp 2)) (nt i64 (call-leaf ntok pp 3))
         (ffn i64 (call-leaf pint pp 4)) (r i64 0) (c i64 0) (a i64 0))
    (while (< r nt)
      (set! c 0)
      (while (< c ffn)
        (set! a (+ gu (shl (+ (* (shl r 1) ffn) c) 1)))
        (call-leaf silu_store (call-leaf ldbf a) (call-leaf ldbf (+ a (shl ffn 1))) o o16 (+ (* r ffn) c))
        (set! c (+ c 1)))
      (set! r (+ r 1)))
    (return 0)))

;; k_splitk_reduce_silu_f16: k_marlin_splitk_reduce and k_silu_mul in one kernel.
(def- emul_splitk_silu ((pp i64)) -> i64
  (let* ((o i64 (call-leaf pu pp 0)) (o16 i64 (call-leaf pu pp 1)) (part i64 (call-leaf pu pp 2)) (nt i64 (call-leaf ntok pp 3))
         (ffn i64 (call-leaf pint pp 5)) (sk i64 (call-leaf pint pp 6)) (stride i64 (shl (* (call-leaf pint pp 4) ffn) 3))
         (r i64 0) (c i64 0) (a i64 0) (g f32 0.0) (u f32 0.0))
    (if (= (call-leaf asym part (shl ffn 1)) 1) (call-leaf hit (offsetof St fused_live)))
    (while (< r nt)
      (set! c 0)
      (while (< c ffn)
        (set! a (+ part (shl (+ (* (shl r 1) ffn) c) 2)))
        (set! g (call-leaf bf_f32 (call-leaf f32_bf (call-leaf sum_parts a stride sk))))
        (set! u (call-leaf bf_f32 (call-leaf f32_bf (call-leaf sum_parts (+ a (shl ffn 2)) stride sk))))
        (call-leaf silu_store g u o o16 (+ (* r ffn) c))
        (set! c (+ c 1)))
      (set! r (+ r 1)))
    (return (call-leaf corrupt_if_armed o16 nt))))

;; ---- Rotary embedding ----

;; Normalize (weights w, unless 0) and rotate one 128-float head from src, and store it as bf16 at dst.
(def- rope_head ((dst i64) (src i64) (w i64) (inv i64) (pos i64) (eps f32)) -> i64
  (let ((d i64 0) (x0 f32 0.0) (x1 f32 0.0) (tot f32 0.0) (iv f32 0.0) (ang f32 0.0) (cs f32 0.0) (sn f32 0.0))
    (while (and (!= w 0) (< d 64))
      (set! x0 (call-leaf ldf (+ src (shl d 2))))
      (set! x1 (call-leaf ldf (+ src (+ (shl d 2) 256))))
      (set! tot (f32+ tot (f32+ (f32* x0 x0) (f32* x1 x1))))
      (set! d (+ d 1)))
    (set! iv (f32/ 1.0 (f32-sqrt (f32+ (f32* tot 0.0078125) eps))))
    (set! d 0)
    (while (< d 64)
      (set! x0 (call-leaf ldf (+ src (shl d 2))))
      (set! x1 (call-leaf ldf (+ src (+ (shl d 2) 256))))
      (if (!= w 0)
        (progn
          (set! x0 (f32* (f32* x0 iv) (call-leaf ldbf (+ w (shl d 1)))))
          (set! x1 (f32* (f32* x1 iv) (call-leaf ldbf (+ w (+ (shl d 1) 128)))))))
      (set! ang (f32* (i64->f32 pos) (call-leaf ldf (+ inv (shl d 2)))))
      (set! cs (call-leaf c_cosf ang))
      (set! sn (call-leaf c_sinf ang))
      (call-leaf stbf (+ dst (shl d 1)) (f32- (f32* x0 cs) (f32* x1 sn)))
      (call-leaf stbf (+ dst (+ (shl d 1) 128)) (f32+ (f32* x0 sn) (f32* x1 cs)))
      (set! d (+ d 1)))
    (return 0)))

;; Rotate nt rows of nq query and nkv key heads. Queries go to q. Keys and values go to the KV block that the block table
;; bt gives for the row's sequence and position, unless the block is not mapped.
(def- rope_rows ((q i64) (kv i64) (qkv i64) (qn i64) (kn i64) (inv i64) (bt i64) (desc i64) (nq i64) (nkv i64) (eps f32) (nt i64))
  -> i64
  (let ((r i64 0) (h i64 0) (d i64 0) (pos i64 0) (pb i64 0) (src i64 qkv) (kd i64 0) (vs i64 0))
    (while (< r nt)
      (set! pos (call-leaf ldi (+ (+ desc 16492) (shl r 2))))
      (set! h 0)
      (while (< h nq)
        (call-leaf rope_head (+ q (shl (+ (* r nq) h) 8)) (+ src (shl h 9)) qn inv pos eps)
        (set! h (+ h 1)))
      (set! pb (call-leaf ldi (+ bt (shl (+ (* (call-leaf ldi (+ (+ desc 32876) (shl r 2))) 2560) (sar pos 4)) 2))))
      (set! h (if (< pb 0) nkv 0))
      (while (< h nkv)
        (set! kd (+ kv (shl (+ (+ (* pb (* nkv 4096)) (* h 2048)) (shl (bit-and pos 15) 7)) 1)))
        (call-leaf rope_head kd (+ src (shl (+ nq h) 9)) kn inv pos eps)
        (set! kd (+ kd (* nkv 4096)))
        (set! vs (+ src (shl (+ (+ nq nkv) h) 9)))
        (set! d 0)
        (while (< d 128)
          (call-leaf stbf (+ kd (shl d 1)) (call-leaf ldf (+ vs (shl d 2))))
          (set! d (+ d 1)))
        (set! h (+ h 1)))
      (set! src (+ src (shl (+ nq (shl nkv 1)) 9)))
      (set! r (+ r 1)))
    (return 0)))

;; k_qknorm_rope_kv_scatter.
(def- emul_qknorm_rope ((pp i64)) -> i64
  (let* ((qk i64 (call-leaf pu pp 2)) (nq i64 (call-leaf pint pp 8)) (nkv i64 (call-leaf pint pp 9)) (nt i64 (call-leaf ntok pp 7))
         (n i64 (* nt (shl (+ nq (shl nkv 1)) 7))) (f i64 (call-leaf c_malloc (+ (shl n 2) 8))) (i i64 0))
    (while (< i n)
      (call-leaf stof (+ f (shl i 2)) (call-leaf ldbf (+ qk (shl i 1))))
      (set! i (+ i 1)))
    (call-leaf rope_rows (call-leaf pu pp 0) (call-leaf pu pp 1) f (call-leaf pu pp 3) (call-leaf pu pp 4) (call-leaf pu pp 5)
      (call-leaf pu pp 6) (call-leaf pu pp 7) nq nkv (call-leaf pf pp 10) nt)
    (call-leaf c_free f)
    (return 0)))

;; k_splitk_reduce_rope_kv_scatter: k_marlin_splitk_reduce and k_qknorm_rope_kv_scatter in one kernel.
(def- emul_splitk_rope ((pp i64)) -> i64
  (let* ((q i64 (call-leaf pu pp 0)) (part i64 (call-leaf pu pp 2)) (inv i64 (call-leaf pu pp 5)) (nt i64 (call-leaf ntok pp 7))
         (nq i64 (call-leaf pint pp 9)) (nkv i64 (call-leaf pint pp 10)) (sk i64 (call-leaf pint pp 11))
         (qw i64 (shl (+ nq (shl nkv 1)) 7)) (stride i64 (shl (* (call-leaf pint pp 8) qw) 2)) (n i64 (* nt qw))
         (f i64 (call-leaf c_malloc (+ (shl n 2) 8))) (i i64 0))
    (while (< i n)
      (call-leaf stof (+ f (shl i 2))
        (call-leaf bf_f32 (call-leaf f32_bf (call-leaf sum_parts (+ part (shl i 2)) stride sk))))
      (set! i (+ i 1)))
    (if (and (= (call-leaf asym part qw) 1) (= (f32-ne (call-leaf ldf inv) 0.0) 1)) (call-leaf hit (offsetof St fused_live)))
    (call-leaf rope_rows q (call-leaf pu pp 1) f (call-leaf pu pp 3) (call-leaf pu pp 4) inv (call-leaf pu pp 6)
      (call-leaf pu pp 7) nq nkv (call-leaf pf pp 12) nt)
    (call-leaf c_free f)
    (return (call-leaf corrupt_if_armed q nt))))

;; ---- Block table and self-test data ----

;; k_apply_block_deltas: write the descriptor's (sequence, index, block) entries to the block table.
(def- emul_apply_deltas ((pp i64)) -> i64
  (let* ((bt i64 (call-leaf pu pp 0)) (d i64 (call-leaf pu pp 1)) (n i64 (call-leaf ldi (+ d 24))) (e i64 (+ d 78960))
         (i i64 0) (s i64 0) (x i64 0))
    (while (and (< i n) (< i 8192))
      (set! s (call-leaf ldi e))
      (set! x (call-leaf ldi (+ e 4)))
      (if (and (u< s 256) (u< x 2560)) (call-leaf stoi (+ bt (shl (+ (* s 2560) x) 2)) (call-leaf ldi (+ e 8))))
      (set! e (+ e 12))
      (set! i (+ i 1)))
    (return 0)))

;; k_selftest_dma_gen: the pattern of layer pp[1] and rank pp[2] that the peer-copy self-test compares.
(def- emul_dma_gen ((pp i64)) -> i64
  (let* ((ob i64 (call-leaf pu pp 0)) (ly i64 (call-leaf pint pp 1)) (rk i64 (call-leaf pint pp 2))
         (n i64 (* (call-leaf pint pp 3) (call-leaf pint pp 4))) (i i64 0) (mx i64 0))
    (call-leaf xadd (call-leaf at_trace (if (!= rk 0) 11 10)) 1)
    (if (<= n 0) (return 0))
    (if (= (call-leaf check_range ob (shl n 1)) 0) (return 0))
    (while (< i n)
      (set! mx (bit-xor (+ (* i 2654435761) (* ly 131)) (shl rk 7)))
      (call-leaf stbf (+ ob (shl i 1)) (f32* (i64->f32 (bit-and mx 1023)) (f32 0.001)))
      (set! i (+ i 1)))
    (return 0)))
