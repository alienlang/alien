;;; Freestanding x86-64 optimizer and row-reduction leaves. Compile with --allow-fp-simd.
;;; All public kernels return 0 on success or -1 before any write on invalid arguments.
;;; Callers supply live, possibly unaligned spans. Counts are capped at 2^30 f32 elements
;;; (4 GiB per input span); rows and columns are also individually capped at 2^30.
;;; Empty calls still validate pointers and scalars. Empty norm writes +0.0; zero-column sum
;;; writes +0.0 per row, while zero-column min/max leave outputs untouched.
;;; The caller can accumulate the f64 squared norm across tensors before computing a clip factor.
;;; AdamW uses scalar code below 96 elements. Tiles use 1 KiB of stack scratch and the
;;; final partial vector uses 64 bytes; both take scalar roots.
;;; Under round-to-nearest with gradual underflow, fused AdamW and SGD can differ from
;;; scalar in the last bits (often 1-2 f32 ULP on well-scaled inputs, not a bound near
;;; cancellation). Norm can differ in the last bits at f32 precision, not f64 precision.
;;; Row sums match the rounded scalar f64 order bit for bit, including near cancellation.
;;; On EPYC Genoa (-O2), tiled AdamW was 1.70-1.81x the scalar fallback at 1-4 MiB total
;;; and 1.64-1.68x at 256 MiB (beyond the 32 MiB LLC), across 1 and 8 pinned threads.
;;; The 16-element version was faster on that host; see the commit for timings and method.

;; Checks a non-null byte span without interpreting the high address bit as a sign.
(def- v512-span-ok ((base u64) (bytes i64)) -> i64
  (return (if (and (!= base 0) (u>= (+ base bytes) base)) 1 0)))

;; Tests two distinct-sized, non-wrapping byte ranges; empty and adjacent ranges do not overlap.
(def- v512-overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (if (and (> an 0) (> bn 0) (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Returns 0 for four valid, disjoint f32 spans, or -1 for invalid n, addresses, or any overlap.
(def v512_optim_check_overlap ((p (ptr f32)) (g (ptr f32)) (m (ptr f32)) (v (ptr f32)) (n i64)) -> i64
  (if (u> n 1073741824) (return -1))
  (let ((a u64 (ptr-addr p)) (b u64 (ptr-addr g)) (c u64 (ptr-addr m)) (d u64 (ptr-addr v)) (bytes i64 (* n 4)))
    (if (or (= (call-leaf v512-span-ok a bytes) 0) (= (call-leaf v512-span-ok b bytes) 0)
            (= (call-leaf v512-span-ok c bytes) 0) (= (call-leaf v512-span-ok d bytes) 0)
            (= (call-leaf v512-overlap a bytes b bytes) 1) (= (call-leaf v512-overlap a bytes c bytes) 1)
            (= (call-leaf v512-overlap a bytes d bytes) 1) (= (call-leaf v512-overlap b bytes c bytes) 1)
            (= (call-leaf v512-overlap b bytes d bytes) 1) (= (call-leaf v512-overlap c bytes d bytes) 1))
      (return -1))
    (return 0)))

;; Baseline AdamW for hosts where AVX-512 is unavailable or disabled.
(def- v512-adam-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                        (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (inv-root f32) (eps f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((x f32 (load-f32 g i)) (a f32 (f32+ (f32* b1 (load-f32 m i)) (f32* c1 x)))
             (b f32 (f32+ (f32* b2 (load-f32 v i)) (f32* (f32* c2 x) x)))
             (den f32 (f32+ (f32* (f32-sqrt b) inv-root) eps)))
        (put-f32! m i a)
        (put-f32! v i b)
        (put-f32! p i (f32- (f32* decay (load-f32 p i)) (f32* step (f32/ a den)))))
      (set! i (+ i 1)))
    (return 0)))

;; Fill one scratch vector with scalar roots. Constant offsets certify stack writes.
(def- v512-sqrt-slots ((dst (slice u8 mut)) (v (ptr f32)) (i i64)) -> i64
  (if (< (len dst) 64) (return -1))
  (put-f32! dst 0 (f32-sqrt (load-f32 v i)))
  (put-f32! dst 4 (f32-sqrt (load-f32 v (+ i 1))))
  (put-f32! dst 8 (f32-sqrt (load-f32 v (+ i 2))))
  (put-f32! dst 12 (f32-sqrt (load-f32 v (+ i 3))))
  (put-f32! dst 16 (f32-sqrt (load-f32 v (+ i 4))))
  (put-f32! dst 20 (f32-sqrt (load-f32 v (+ i 5))))
  (put-f32! dst 24 (f32-sqrt (load-f32 v (+ i 6))))
  (put-f32! dst 28 (f32-sqrt (load-f32 v (+ i 7))))
  (put-f32! dst 32 (f32-sqrt (load-f32 v (+ i 8))))
  (put-f32! dst 36 (f32-sqrt (load-f32 v (+ i 9))))
  (put-f32! dst 40 (f32-sqrt (load-f32 v (+ i 10))))
  (put-f32! dst 44 (f32-sqrt (load-f32 v (+ i 11))))
  (put-f32! dst 48 (f32-sqrt (load-f32 v (+ i 12))))
  (put-f32! dst 52 (f32-sqrt (load-f32 v (+ i 13))))
  (put-f32! dst 56 (f32-sqrt (load-f32 v (+ i 14))))
  (put-f32! dst 60 (f32-sqrt (load-f32 v (+ i 15))))
  (return 0))

;; Take roots of the active full vectors in a 64-element group, without any padded arithmetic.
(def- v512-sqrt-group ((roots (slice u8 mut)) (v (ptr f32)) (start i64) (end i64)) -> i64
  (if (< (len roots) 256) (return -1))
  (if (< start end)
    (let ((dst (slice u8 mut) (slice-sub roots 0 64))) (call-leaf v512-sqrt-slots dst v start)))
  (if (< (+ start 16) end)
    (let ((dst (slice u8 mut) (slice-sub roots 64 64))) (call-leaf v512-sqrt-slots dst v (+ start 16))))
  (if (< (+ start 32) end)
    (let ((dst (slice u8 mut) (slice-sub roots 128 64))) (call-leaf v512-sqrt-slots dst v (+ start 32))))
  (if (< (+ start 48) end)
    (let ((dst (slice u8 mut) (slice-sub roots 192 64))) (call-leaf v512-sqrt-slots dst v (+ start 48))))
  (return 0))

;; Clear upper vector state only when entering this baseline tile, not for its scalar subcalls.
(def- v512-sqrt-tile ((roots (slice u8 mut)) (v (ptr f32)) (start i64) (end i64)) -> i64
  (if (< (len roots) 1024) (return -1))
  (let ((dst (slice u8 mut) (slice-sub roots 0 256))) (call-leaf v512-sqrt-group dst v start end))
  (if (< (+ start 64) end)
    (let ((dst (slice u8 mut) (slice-sub roots 256 256))) (call-leaf v512-sqrt-group dst v (+ start 64) end)))
  (if (< (+ start 128) end)
    (let ((dst (slice u8 mut) (slice-sub roots 512 256))) (call-leaf v512-sqrt-group dst v (+ start 128) end)))
  (if (< (+ start 192) end)
    (let ((dst (slice u8 mut) (slice-sub roots 768 256))) (call-leaf v512-sqrt-group dst v (+ start 192) end)))
  (return 0))

;; Applies each tile's roots to the first moments and decayed parameters.
;; Fixed byte offsets keep vector reads of the caller's stack tile verifiable.
(def- v512-adam-params ((p (ptr f32 mut)) (m (ptr f32)) (roots (slice u8)) (start i64) (end i64)
                        (lr f32) (decay f32) (inv-root f32) (eps f32)) -> i64
  (attrs avx512)
  (let ((i i64 start) (j i64 0) (l f32x16 (v512-set1-f32 lr)) (d f32x16 (v512-set1-f32 decay))
        (r f32x16 (v512-set1-f32 inv-root)) (e f32x16 (v512-set1-f32 eps)))
    (while (< i end)
      (let* ((root f32x16 (if (< j 8)
                            (if (< j 4)
                              (if (< j 2)
                                (if (= j 0) (v512-loadu-f32 roots 0) (v512-loadu-f32 roots 64))
                                (if (= j 2) (v512-loadu-f32 roots 128) (v512-loadu-f32 roots 192)))
                              (if (< j 6)
                                (if (= j 4) (v512-loadu-f32 roots 256) (v512-loadu-f32 roots 320))
                                (if (= j 6) (v512-loadu-f32 roots 384) (v512-loadu-f32 roots 448))))
                            (if (< j 12)
                              (if (< j 10)
                                (if (= j 8) (v512-loadu-f32 roots 512) (v512-loadu-f32 roots 576))
                                (if (= j 10) (v512-loadu-f32 roots 640) (v512-loadu-f32 roots 704)))
                              (if (< j 14)
                                (if (= j 12) (v512-loadu-f32 roots 768) (v512-loadu-f32 roots 832))
                                (if (= j 14) (v512-loadu-f32 roots 896) (v512-loadu-f32 roots 960))))))
             (den f32x16 (v512-fmadd-f32 root r e))
             (q f32x16 (v512-div-f32 (v512-loadu-f32 m i) den)))
        (v512-storeu-f32! p i (v512-fmadd-f32 l q (v512-mul-f32 d (v512-loadu-f32 p i)))))
      (set! i (+ i 16))
      (set! j (+ j 1)))
    (return 0)))

;; Rounds one zero-padded scratch vector's roots in place with baseline sqrtss.
(def- v512-sqrt-block ((roots (slice u8 mut))) -> i64
  (if (< (len roots) 64) (return -1))
  (put-f32! roots 0 (f32-sqrt (load-f32 roots 0)))
  (put-f32! roots 4 (f32-sqrt (load-f32 roots 4)))
  (put-f32! roots 8 (f32-sqrt (load-f32 roots 8)))
  (put-f32! roots 12 (f32-sqrt (load-f32 roots 12)))
  (put-f32! roots 16 (f32-sqrt (load-f32 roots 16)))
  (put-f32! roots 20 (f32-sqrt (load-f32 roots 20)))
  (put-f32! roots 24 (f32-sqrt (load-f32 roots 24)))
  (put-f32! roots 28 (f32-sqrt (load-f32 roots 28)))
  (put-f32! roots 32 (f32-sqrt (load-f32 roots 32)))
  (put-f32! roots 36 (f32-sqrt (load-f32 roots 36)))
  (put-f32! roots 40 (f32-sqrt (load-f32 roots 40)))
  (put-f32! roots 44 (f32-sqrt (load-f32 roots 44)))
  (put-f32! roots 48 (f32-sqrt (load-f32 roots 48)))
  (put-f32! roots 52 (f32-sqrt (load-f32 roots 52)))
  (put-f32! roots 56 (f32-sqrt (load-f32 roots 56)))
  (put-f32! roots 60 (f32-sqrt (load-f32 roots 60)))
  (return 0))

;; The tiled remainder uses the same fused operations as full tiles.
;; Masked loads zero inactive state before sqrt; divide inactive 0 by 1 even for tiny eps.
(def- v512-adam-compact ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (start i64) (n i64)
                         (b1 f32) (b2 f32) (c1 f32) (c2 f32) (lr f32) (decay f32) (inv-root f32) (eps f32)) -> i64
  (attrs avx512)
  (local-buf roots 64)
  (let ((i i64 start))
    (while (< i n)
      (let* ((left i64 (- n i)) (k i64 (if (< left 16) (- (shl 1 left) 1) 65535))
             (x f32x16 (v512-maskz-loadu-f32 k g i))
             (ma f32x16 (v512-fmadd-f32 (v512-set1-f32 b1) (v512-maskz-loadu-f32 k m i) (v512-mul-f32 (v512-set1-f32 c1) x)))
             (vb f32x16 (v512-fmadd-f32 (v512-mul-f32 (v512-set1-f32 c2) x) x (v512-mul-f32 (v512-set1-f32 b2) (v512-maskz-loadu-f32 k v i)))))
        (v512-storeu-f32! roots 0 vb)
        (v512-mask-storeu-f32! k m i ma)
        (v512-mask-storeu-f32! k v i vb)
        (call-leaf v512-sqrt-block roots)
        (let* ((e f32x16 (v512-set1-f32 eps))
               (den f32x16 (v512-fmadd-f32 (v512-loadu-f32 roots 0) (v512-set1-f32 inv-root)
                                (if (< left 16) (v512-maskz-mov-f32 k e) e))))
          (if (< left 16)
            (let ((live f32x16 (v512-maskz-mov-f32 k den)) (pad f32x16 (v512-maskz-mov-f32 (bit-xor 65535 k) (v512-set1-f32 1.0))))
              (set! den (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 live) (v512-cast-f32->i512 pad))))))
          (let ((q f32x16 (v512-div-f32 (v512-maskz-loadu-f32 k m i) den)) (w f32x16 (v512-maskz-loadu-f32 k p i)))
            (v512-mask-storeu-f32! k p i (v512-fmadd-f32 (v512-set1-f32 lr) q (v512-mul-f32 (v512-set1-f32 decay) w))))))
      (set! i (+ i 16)))
    (return 0)))

;; Stage only full vectors in 256-element tiles: update moments, clear upper SIMD state once
;; before the scalar roots, then update parameters. Reread the moments while hot in L1.
(def- v512-adam-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                      (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (inv-root f32) (eps f32)) -> i64
  (attrs avx512)
  (local-buf roots 1024)
  (let ((start i64 0) (full i64 (bit-and n -16)) (lr f32 (f32-neg step)))
    (while (< start full)
      (let ((end i64 (if (< (- full start) 256) full (+ start 256))) (i i64 start)
            (b1v f32x16 (v512-set1-f32 b1)) (b2v f32x16 (v512-set1-f32 b2))
            (c1v f32x16 (v512-set1-f32 c1)) (c2v f32x16 (v512-set1-f32 c2)))
        (while (< i end)
          (let ((x f32x16 (v512-loadu-f32 g i)))
            (v512-storeu-f32! m i (v512-fmadd-f32 b1v (v512-loadu-f32 m i) (v512-mul-f32 c1v x)))
            (v512-storeu-f32! v i (v512-fmadd-f32 (v512-mul-f32 c2v x) x (v512-mul-f32 b2v (v512-loadu-f32 v i)))))
          (set! i (+ i 16)))
        (call-leaf v512-sqrt-tile roots v start end)
        (call-leaf v512-adam-params p m roots start end lr decay inv-root eps)
        (set! start end)))
    (if (< full n) (return (call-leaf v512-adam-compact p g m v full n b1 b2 c1 c2 lr decay inv-root eps)))
    (return 0)))

;; Update p by (1 - lr*wd)*p - (lr/bc1)*m'/(sqrt(v'/bc2) + eps), with caller-supplied
;; bias corrections. Round beta and its f64 complement separately, as in the C ABI baseline.
;; Compute 1 - lr*wd in f64 before rounding to f32. Sharding preserves the operation
;; order only if each call stays in the same arithmetic mode (scalar or fused AVX-512).
(def v512_adamw_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                           (lr f32) (b1 f64) (b2 f64) (eps f32) (wd f32) (bc1 f32) (bc2 f32)) -> i64
  (if (not (and (= (f32-ge lr 0.0) 1) (= (f32-le lr 3.4028234663852886e38) 1)
                (= (f64-ge b1 0.0) 1) (= (f64-lt b1 1.0) 1)
                (= (f64-ge b2 0.0) 1) (= (f64-lt b2 1.0) 1)
                (= (f32-gt eps 0.0) 1) (= (f32-le eps 3.4028234663852886e38) 1)
                (= (f32-ge wd 0.0) 1) (= (f32-le wd 3.4028234663852886e38) 1)
                (= (f32-gt bc1 0.0) 1) (= (f32-le bc1 1.0) 1)
                (= (f32-gt bc2 0.0) 1) (= (f32-le bc2 1.0) 1)))
    (return -1))
  (if (!= (call-leaf v512_optim_check_overlap p g m v n) 0) (return -1))
  (let ((step f32 (f32/ lr bc1))
        (decay f32 (f64->f32 (f64- 1.0 (f64* (f32->f64 lr) (f32->f64 wd)))))
        (inv-root f32 (f64->f32 (f64/ 1.0 (f64-sqrt (f32->f64 bc2))))))
    (if (or (= (f32-gt step 3.4028234663852886e38) 1) (= (f32-lt decay -3.4028234663852886e38) 1))
      (return -1))
    (if (= n 0) (return 0))
    (let ((a f32 (f64->f32 b1)) (b f32 (f64->f32 b2))
          (c1 f32 (f64->f32 (f64- 1.0 b1))) (c2 f32 (f64->f32 (f64- 1.0 b2))))
      (if (and (>= n 96) (cpu-has-avx512))
        (return (call-leaf v512-adam-wide p g m v n a b c1 c2 step decay inv-root eps)))
      (return (call-leaf v512-adam-scalar p g m v n a b c1 c2 step decay inv-root eps)))))

;; Baseline SGD with coupled weight decay and a caller-initialized momentum buffer.
(def- v512-sgd-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                       (lr f32) (mu f32) (wd f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((w f32 (load-f32 p i)) (x f32 (load-f32 g i))
             (d f32 (if (= (f32-eq wd 0.0) 1) x (f32+ x (f32* wd w))))
             (a f32 (if (= (f32-eq mu 0.0) 1) d (f32+ d (f32* mu (load-f32 m i))))))
        (put-f32! m i a)
        (put-f32! p i (f32- w (f32* lr a))))
      (set! i (+ i 1)))
    (return 0)))

;; Zero decay/momentum ignores the unused term even if nonfinite. Inactive lanes load zero;
;; the finite coefficients leave all masked-off arithmetic at zero.
(def- v512-sgd-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                     (lr f32) (mu f32) (wd f32)) -> i64
  (attrs avx512)
  (let ((i i64 0) (l f32x16 (v512-set1-f32 (f32-neg lr))) (u f32x16 (v512-set1-f32 mu))
        (d f32x16 (v512-set1-f32 wd)) (no-d i64 (f32-eq wd 0.0)) (no-u i64 (f32-eq mu 0.0)))
    (while (< i n)
      (let* ((left i64 (- n i)) (k i64 (if (< left 16) (- (shl 1 left) 1) 65535))
             (w f32x16 (if (< left 16) (v512-maskz-loadu-f32 k p i) (v512-loadu-f32 p i)))
             (x f32x16 (if (< left 16) (v512-maskz-loadu-f32 k g i) (v512-loadu-f32 g i)))
             (a f32x16 (if (= no-d 1) x (v512-fmadd-f32 w d x))))
        (if (= no-u 0)
          (set! a (v512-fmadd-f32 u (if (< left 16) (v512-maskz-loadu-f32 k m i) (v512-loadu-f32 m i)) a)))
        (let ((wp f32x16 (v512-fmadd-f32 l a w)))
          (if (< left 16)
            (progn (v512-mask-storeu-f32! k m i a) (v512-mask-storeu-f32! k p i wp))
            (progn (v512-storeu-f32! m i a) (v512-storeu-f32! p i wp)))))
      (set! i (+ i 16)))
    (return 0)))

;; SGD computes m' = mu*m + (g + wd*p) and p' = p - lr*m'. A zero mu replaces old momentum.
;; AVX-512 fuses the multiply-adds; scalar rounds each product before addition.
(def v512_sgd_momentum_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                             (lr f32) (mu f32) (wd f32)) -> i64
  (if (or (u> n 1073741824)
          (not (and (= (f32-ge lr 0.0) 1) (= (f32-le lr 3.4028234663852886e38) 1)
                    (= (f32-ge mu 0.0) 1) (= (f32-le mu 1.0) 1)
                    (= (f32-ge wd 0.0) 1) (= (f32-le wd 3.4028234663852886e38) 1))))
    (return -1))
  (let ((a u64 (ptr-addr p)) (b u64 (ptr-addr g)) (c u64 (ptr-addr m)) (bytes i64 (* n 4)))
    (if (or (= (call-leaf v512-span-ok a bytes) 0) (= (call-leaf v512-span-ok b bytes) 0)
            (= (call-leaf v512-span-ok c bytes) 0) (= (call-leaf v512-overlap a bytes b bytes) 1)
            (= (call-leaf v512-overlap a bytes c bytes) 1) (= (call-leaf v512-overlap b bytes c bytes) 1))
      (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf v512-sgd-wide p g m n lr mu wd)))
  (return (call-leaf v512-sgd-scalar p g m n lr mu wd)))

;; Sums squares after exact widening, also handling f32 intermediate overflow and underflow.
(def- v512-square-scalar ((x (ptr f32)) (i i64) (end i64)) -> f64
  (let ((acc f64 0.0))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! acc (f64+ acc (f64* v v))))
      (set! i (+ i 1)))
    (return acc)))

;; Sums at most 128 squares per f32 block, then accumulates in f64. This bounds the f32
;; rounding depth (eight lane updates and four tree levels). A zero tail contributes nothing;
;; recompute extreme active blocks in f64 without clearing flags from the f32 attempt.
(def- v512-square-wide ((x (ptr f32)) (n i64)) -> f64
  (attrs avx512)
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let ((start i64 i) (end i64 (if (< (- n i) 128) n (+ i 128))) (acc f32x16 (v512-setzero-f32)))
        (while (<= (+ i 16) end)
          (let ((v f32x16 (v512-loadu-f32 x i)))
            (set! acc (v512-fmadd-f32 v v acc)))
          (set! i (+ i 16)))
        (if (< i end)
          (let* ((k i64 (- (shl 1 (- end i)) 1)) (v f32x16 (v512-maskz-loadu-f32 k x i)))
            (set! acc (v512-fmadd-f32 v v acc))))
        (let ((s f32 (v512-reduce-add-f32 acc)))
          (set! sum (f64+ sum (if (and (= (f32-ge s 1.0e-30) 1) (= (f32-le s 3.4028234663852886e38) 1))
                                (f32->f64 s) (call-leaf v512-square-scalar x start end)))))
        (set! i end)))
    (return sum)))

;; Writes the squared L2 norm to a disjoint f64 cell. NaN and infinity propagate as in a sum of squares.
;; AVX-512 rounds within 128-element blocks in f32; finite results can differ from scalar by
;; less than 1e-6 relative under round-to-nearest with gradual underflow.
(def v512_l2_norm_sq_f32 ((x (ptr f32)) (n i64) (out (ptr f64 mut))) -> i64
  (if (u> n 1073741824) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr out)) (bytes i64 (* n 4)))
    (if (or (= (call-leaf v512-span-ok a bytes) 0) (= (call-leaf v512-span-ok b 8) 0)
            (= (call-leaf v512-overlap a bytes b 8) 1))
      (return -1)))
  (if (= n 0) (progn (put-f64! out 0 0.0) (return 0)))
  (if (cpu-has-avx512) (put-f64! out 0 (call-leaf v512-square-wide x n))
    (put-f64! out 0 (call-leaf v512-square-scalar x 0 n)))
  (return 0))

;; Scales full vectors and masks a partial vector. The finite scale times zero padding is safe.
(def- v512-scale-wide ((x (ptr f32 mut)) (n i64) (s f32)) -> i64
  (attrs avx512)
  (let ((i i64 0) (a f32x16 (v512-set1-f32 s)))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! x i (v512-mul-f32 (v512-loadu-f32 x i) a))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k x i (v512-mul-f32 (v512-maskz-loadu-f32 k x i) a))))
    (return 0)))

;; Applies a finite nonnegative scale to all n elements, including IEEE nonfinite behavior at scale zero.
(def v512_scale_inplace_f32 ((x (ptr f32 mut)) (n i64) (s f32)) -> i64
  (if (or (u> n 1073741824) (= (call-leaf v512-span-ok (ptr-addr x) (* n 4)) 0)
          (not (and (= (f32-ge s 0.0) 1) (= (f32-le s 3.4028234663852886e38) 1))))
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf v512-scale-wide x n s)))
  (let ((i i64 0))
    (while (< i n)
      (put-f32! x i (f32* (load-f32 x i) s))
      (set! i (+ i 1)))
    (return 0)))

;; Baseline row sum widens before adding to avoid f32 intermediate overflow or loss to cancellation.
(def- v512-row-sum ((x (ptr f32)) (start i64) (end i64)) -> f32
  (let ((i i64 start) (a f64 0.0))
    (while (< i end)
      (set! a (f64+ a (f32->f64 (load-f32 x i))))
      (set! i (+ i 1)))
    (return (if (= (f64-eq a a) 1) (f64->f32 a) (bits->f32 0x7fc00000)))))

;; Sum in one pass with three f32 vectors per 256 inputs, then merge blocks in f64.
;; Prove exactness on a common grid or use a prefix error bound to certify f32 rounding.
(def- v512-row-sum-wide ((x (ptr f32)) (start i64) (end i64)) -> f32
  (attrs avx512)
  (let ((i i64 start) (sum f64 0.0) (prefix f64 0.0) (peak f32x16 (v512-setzero-f32))
        (least f32x16 (v512-set1-f32 4.0))
        (grid f32x16 (v512-set1-f32 768.0)) (fine f32x16 (v512-set1-f32 0.005859375))
        (abs-mask i32x16 (v512-set1-i32 0x7fffffff)))
    (while (< i end)
      (let ((stop i64 (if (< (- end i) 256) end (+ i 256)))
            (hi f32x16 (v512-setzero-f32)) (mid f32x16 (v512-setzero-f32)) (lo f32x16 (v512-setzero-f32)))
        (while (< i stop)
          (let* ((left i64 (- stop i))
                 (v f32x16 (if (< left 16) (v512-maskz-loadu-f32 (- (shl 1 left) 1) x i) (v512-loadu-f32 x i)))
                 (h f32x16 (v512-sub-f32 (v512-add-f32 v grid) grid))
                 (r f32x16 (v512-sub-f32 v h))
                 (m f32x16 (v512-sub-f32 (v512-add-f32 r fine) fine))
                 (mag f32x16 (v512-cast-i512->f32 (v512-and-i512 abs-mask (v512-cast-f32->i512 v)))))
            (set! hi (v512-add-f32 hi h))
            (set! mid (v512-add-f32 mid m))
            (set! lo (v512-add-f32 lo (v512-sub-f32 r m)))
            (set! peak (v512-max-f32 peak mag))
            (set! least (v512-min-f32 least mag)))
          (set! i (+ i 16)))
        (let* ((h f64 (f32->f64 (v512-reduce-add-f32 hi))) (m f64 (f32->f64 (v512-reduce-add-f32 mid)))
               (r f64 (f32->f64 (v512-reduce-add-f32 lo))))
          (set! sum (f64+ sum (f64+ (f64+ h m) r)))
          (set! prefix (f64-max prefix (f64-abs sum))))))
    ;; For |x| <= 4, the biases round to grids of 2^-14 and 2^-31. Both
    ;; residual subtractions are exact (Sterbenz, or subtract zero). Each grid
    ;; sums exactly in f32 (<= 2^24 units per block); h + m is exact in f64.
    ;; The last residual has |r| <= 2^-32, so its 20 f32 add levels cost < 3*n*u,
    ;; for n = end - start and u = 2^-53. Sixteen large subnormals can need 27 bits and round within this bound, even though
    ;; their operands are multiples of 2^-149.
    ;; Let P be the maximum computed f64 block-prefix magnitude and
    ;; R = 256*max|x| + 1. There are at most n/64 blocks for 64 <= n <= 32768.
    ;; The two rounded f64 adds per block cost at most 2*u*R and 2*u*P (from
    ;; their rounded magnitudes). P < 131073 since the absolute input mass is
    ;; <= 131072 and even 129 f64 add levels and the residual error add < 1.
    ;; Thus the wide prefix error is <= n*u*(3+(R+P)/32) < 1. Every exact
    ;; scalar prefix is bounded by P+R, including the inputs since its last
    ;; block start. The scalar recurrence e[k] <= (1+u)*e[k-1] + u*(P+R)
    ;; gives error <= 1.01*n*u*(P+R). The factor 2 below covers both errors
    ;; and rounding the interval, including its f64 endpoints.
    ;; A NaN ignored by max still poisons sum and takes the scalar path.
    (let ((max-input f32 (v512-reduce-max-f32 peak)))
      (if (and (= (f32-le max-input 4.0) 1) (= (f64-eq sum sum) 1))
        ;; All inputs are multiples of q = binade * 2^-23. The last residual is
        ;; also a multiple of q, or zero when q is coarser than the fine grid.
        ;; Its block mass is <= 2^-24, so a binade >= 2^-25 makes all its f32
        ;; adds exact. P+R bounds both scalar prefixes and whole blocks; the
        ;; half-limit 2^52*q ensures the f64 adds are exact, with rounding slack
        ;; in span. Actual and padded zeros conservatively disable this shortcut.
        (let* ((neg-least f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 0x80000000) (v512-cast-f32->i512 least))))
               (binade f64 (f32->f64 (bits->f32 (bit-and (f32->bits (v512-reduce-max-f32 neg-least)) 0x7f800000))))
               (span f64 (f64+ prefix (f64+ (f64* 256.0 (f32->f64 max-input)) 4.0)))
               (err f64 (if (and (= (f64-ge binade 2.98023223876953125e-8) 1) (= (f64-le span (f64* binade 536870912.0)) 1)) 0.0
                          (f64* (f64* (i64->f64 (- end start)) 2.220446049250313e-16) span)))
               (lo f32 (f64->f32 (f64- sum err))) (hi f32 (f64->f32 (f64+ sum err))))
          (if (= (f32->bits lo) (f32->bits hi)) (return lo)))))
    (return (call-leaf v512-row-sum x start end))))

;; Returns the scalar extreme with a canonical quiet NaN if any element is NaN. Signed zero
;; ties are resolved by OR for min and AND for max, independent of input order.
(def- v512-row-extreme ((x (ptr f32)) (start i64) (end i64) (op i64)) -> f32
  (let ((i i64 start) (a f32 (bits->f32 (if (= op 1) 0xff800000 0x7f800000))))
    (while (< i end)
      (let ((v f32 (load-f32 x i)))
        (if (= (f32-eq v v) 0) (return (bits->f32 0x7fc00000)))
        (cond
          ((and (= (f32-eq a 0.0) 1) (= (f32-eq v 0.0) 1))
           (set! a (bits->f32 (if (= op 1) (bit-and (f32->bits a) (f32->bits v))
                                (bit-or (f32->bits a) (f32->bits v))))))
          ((= op 1) (set! a (f32-max a v)))
          (else (set! a (f32-min a v)))))
      (set! i (+ i 1)))
    (return a)))

;; Track NaN independently: max(+Inf, v) is +Inf except where v is NaN, so sum
;; cannot produce a false NaN, including zero tail padding. The max accumulator uses -Inf
;; padding instead. For min, negate before max and reverse the sign at the end.
(def- v512-row-extreme-wide ((x (ptr f32)) (start i64) (end i64) (op i64)) -> f32
  (attrs avx512)
  (let ((i i64 start) (a f32x16 (v512-set1-f32 (bits->f32 0xff800000)))
        (nan-watch f32x16 (v512-setzero-f32)) (inf f32x16 (v512-set1-f32 (bits->f32 0x7f800000)))
        (sign i32x16 (v512-set1-i32 (if (= op 1) 0 0x80000000))))
    (while (<= (+ i 16) end)
      (let ((v f32x16 (v512-loadu-f32 x i)))
        (set! nan-watch (v512-add-f32 nan-watch (v512-max-f32 inf v)))
        (set! a (v512-max-f32 a (v512-cast-i512->f32 (v512-xor-i512 sign (v512-cast-f32->i512 v))))))
      (set! i (+ i 16)))
    (if (< i end)
      (let* ((k i64 (- (shl 1 (- end i)) 1)) (v f32x16 (v512-maskz-loadu-f32 k x i))
             (w f32x16 (v512-cast-i512->f32 (v512-xor-i512 sign (v512-cast-f32->i512 v))))
             (live i32x16 (v512-cast-f32->i512 (v512-maskz-mov-f32 k w)))
             (pad i32x16 (v512-cast-f32->i512
                           (v512-maskz-mov-f32 (bit-xor 65535 k) (v512-set1-f32 (bits->f32 0xff800000))))))
        (set! nan-watch (v512-add-f32 nan-watch (v512-max-f32 inf v)))
        (set! a (v512-max-f32 a (v512-cast-i512->f32 (v512-or-i512 live pad))))))
    (let* ((check f32 (v512-reduce-add-f32 nan-watch)) (raw f32 (v512-reduce-max-f32 a))
           (r f32 (if (= op 1) raw (f32-neg raw))))
      (if (= (f32-eq check check) 0) (return (bits->f32 0x7fc00000)))
      (if (= (f32-eq r 0.0) 1) (return (call-leaf v512-row-extreme x start end op)))
      (return r))))

;; Reduces all rows under one CPU guard, not one probe per row.
(def- v512-rows-wide ((x (ptr f32)) (out (ptr f32 mut)) (rows i64) (cols i64) (op i64)) -> i64
  (attrs avx512)
  (let ((row i64 0) (start i64 0))
    (while (< row rows)
      (let ((end i64 (+ start cols)))
        (if (= op 0) (put-f32! out row (call-leaf v512-row-sum-wide x start end))
          (put-f32! out row (call-leaf v512-row-extreme-wide x start end op)))
        (set! start end))
      (set! row (+ row 1)))
    (return 0)))

;; Reduces contiguous rows into one f32 per row (op: 0 sum, 1 max, 2 min).
;; The total cell count is capped at 2^30, and output may not overlap input. Any NaN
;; yields a canonical quiet NaN; max/min prefer +0/-0, respectively, on signed-zero ties.
;; Sum returns the left-to-right f64 sum rounded to f32 under round-to-nearest with
;; gradual underflow. SIMD certifies that rounding or uses the same scalar f64 loop.
(def v512_reduce_rows_f32 ((x (ptr f32)) (out (ptr f32 mut)) (rows i64) (cols i64) (op i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> op 2)) (return -1))
  (let* ((n i64 (* rows cols)) (a u64 (ptr-addr x)) (b u64 (ptr-addr out))
         (xb i64 (* n 4)) (ob i64 (* rows 4)))
    (if (or (> n 1073741824) (= (call-leaf v512-span-ok a xb) 0) (= (call-leaf v512-span-ok b ob) 0)
            (= (call-leaf v512-overlap a xb b ob) 1))
      (return -1)))
  (if (= rows 0) (return 0))
  (if (= cols 0)
    (let ((row i64 0))
      (if (= op 0)
        (while (< row rows)
          (put-f32! out row 0.0)
          (set! row (+ row 1))))
      (return 0)))
  (if (and (or (!= op 0) (and (>= cols 64) (<= cols 32768))) (cpu-has-avx512))
    (return (call-leaf v512-rows-wide x out rows cols op)))
  (let ((row i64 0) (start i64 0))
    (while (< row rows)
      (let ((end i64 (+ start cols)))
        (if (= op 0) (put-f32! out row (call-leaf v512-row-sum x start end))
          (put-f32! out row (call-leaf v512-row-extreme x start end op)))
        (set! start end))
      (set! row (+ row 1)))
    (return 0)))
