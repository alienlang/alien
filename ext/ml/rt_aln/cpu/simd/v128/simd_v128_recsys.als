;;; Portable RecSys kernels: four f32 lanes on x86-64 SSE2 and AArch64 NEON.
;;; Build with --allow-fp-simd --verify-ir and --quoted-def recsys-x86-64
;;; or recsys-aarch64, matching --target. No heap, libc or shared state. SIMD
;;; is baseline on these targets; bare-metal callers must enable FP/SIMD first.
;;; Pass the token returned by v128_recsys_init as the final `simd` argument.
;;; Hosted callers pass off=1 for ALIEN_NO_SIMD=1; the leaf never reads the environment.
;;;
;;; Dimensions and element counts are capped at 2^30; bases must be non-null even
;;; for empty work. AArch64 validates the low 56 address bits (TBI) and keeps the
;;; original tagged pointers for memory access; endpoints may equal 2^56. x86-64
;;; checks full unsigned addresses. Inputs may overlap one another. Output aliasing is specified per
;;; kernel. Callers supply mapped storage. Every 1..3 lane tail uses scalar accesses.
;;;
;;; Numerics assume round-to-nearest, gradual underflow and no concurrent writes
;;; to inputs. Fast dots use separate f32 multiply/add in blocks of at most 64,
;;; then add block totals and scalar-tail products in f64, and round once to f32.
;;; For finite fast dots the error before that final rounding is bounded by
;;; [gamma(19, 2^-24) + (1 + gamma(19, 2^-24)) * gamma(ceil(n/64)+3, 2^-53)]
;;; * sum |a[i]*b[i]|, where gamma(k,u) = k*u/(1-k*u). Cancellation precludes a
;;; general relative-to-result or ULP bound. The integer prescan selects f64 for
;;; extreme, subnormal and nonfinite operands before any dot arithmetic; finite
;;; f64 products are exact and their sum cannot overflow f64. Rounding a wide
;;; dot to f32 can still overflow, underflow or be inexact. IEEE-invalid input
;;; arithmetic (sNaN, 0*Inf, opposing infinities) can still raise FE_INVALID.
;;; For finite wide dots the f64 sum has error at most gamma(n, 2^-53) times
;;; sum |a[i]*b[i]| before the final f32 rounding.
;;; DCN uses the same f64 multiply-add expression, f32 rounding, then f32 add in
;;; both arms, given the same dot. This is not a correctly rounded f32 FMA in
;;; all cases, and the last addition can amplify differences near cancellation.
;;; Clip treats NaN in x as missing (clamp to hi without signaling), including
;;; sNaN. NaN bounds are rejected by bits; infinities are allowed. The arithmetic
;;; on active lanes can raise the usual IEEE exceptions; NaN payloads vary by ISA.

;; Select address semantics syntactically, without a runtime architecture probe.
(def- recsys-x86-64 () (append (recsys-x64-addresses) (recsys-body)))

;; TBI is an AArch64 address property, not a caller-controlled SIMD mode.
(def- recsys-aarch64 () (append (recsys-a64-addresses) (recsys-body)))

;; Keep the x86-64 unsigned address contract unchanged.
(def- recsys-x64-addresses () '(
;; Unsigned half-open byte ranges: -1 for a wrapping endpoint, 1 for overlap, 0 otherwise.
(def v128_recsys_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (bit-not a)) (u> bn (bit-not b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Divide the remaining address space by the element width before multiplying any span.
(def- rc-range-ok ((p (ptr f32)) (n i64)) -> i64
  (return (if (and (not (ptr-null? p)) (u<= n (shr (bit-not (ptr-addr p)) 2))) 1 0)))
))

;; Mask only check operands. Dereferences still use the caller's original pointer.
(def- recsys-a64-addresses () '(
;; Compare TBI-normalized byte ranges, allowing an endpoint exactly at 2^56.
(def v128_recsys_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (set! a (bit-and a 0x00ffffffffffffff))
  (set! b (bit-and b 0x00ffffffffffffff))
  (if (or (u> an (- 0x0100000000000000 a)) (u> bn (- 0x0100000000000000 b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Tagged zero is null even for empty work; divide before multiplying byte lengths.
(def- rc-range-ok ((p (ptr f32)) (n i64)) -> i64
  (let ((addr u64 (bit-and (ptr-addr p) 0x00ffffffffffffff)))
    (return (if (and (!= addr 0) (u<= n (shr (- 0x0100000000000000 addr) 2))) 1 0))))
))

;; Shared numerical leaves and dispatch, extracted identically for both targets.
(def- recsys-body () '(
;; Returns a caller-owned token; any nonzero off disables SIMD.
(def v128_recsys_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Only the enabled token selects the four-lane path.
(def v128_recsys_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Checks nonnegative factors against the element cap before any multiplication.
(def- rc-count ((a i64) (b i64) (c i64)) -> i64
  (if (or (= a 0) (= b 0) (= c 0)) (return 0))
  (if (> a (/ 1073741824 b)) (return -1))
  (let ((ab i64 (* a b)))
    (if (> c (/ 1073741824 ab)) (return -1))
    (return (* ab c))))

;; One of F and F-1 is even; divide it first and cap pairs independently of rows.
(def- rc-pairs ((flds i64)) -> i64
  (if (< flds 2) (return 0))
  (if (= (bit-and flds 1) 0)
    (return (call-leaf rc-count (/ flds 2) (- flds 1) 1)))
  (return (call-leaf rc-count flds (/ (- flds 1) 2) 1)))

;; Only an identical original pointer may alias exactly. Different tags must refuse.
(def- rc-partial ((a (ptr f32)) (b (ptr f32)) (bytes i64)) -> i64
  (if (= (ptr-addr a) (ptr-addr b)) (return 0))
  (return (call-leaf v128_recsys_check_overlap (ptr-addr a) bytes (ptr-addr b) bytes)))

;; Fast dot operands are signed zero or have magnitude in [2^-40, 2^41).
;; Every nonzero rounded product is a multiple of 2^-103 and every partial sum
;; is far below f32 overflow. A 64-element block limits the f32 rounding depth.
(def- rc-fast-span ((p (ptr f32)) (off i64) (n i64)) -> i64
  (let* ((i i64 0) (lo i32x4 (v128-splat-i32 0x2b800000)) (width i32x4 (v128-splat-i32 0x287fffff))
         (zero i32x4 (v128-splat-i32 0)) (outside i32x4 zero))
    (while (<= i (- n 4))
      (let* ((raw f32x4 (load-v128-f32 p (+ off i)))
             (mag i32x4 (v128-i32x4-lshr (v128-i32x4-shl raw 1) 1))
             (bad i32x4 (v128-u32x4-gt (v128-i32x4-sub mag lo) width))
             (z i32x4 (v128-i32x4-eq mag zero)))
        (set! outside (v128-i32x4-add outside (v128-i32x4-sub bad z))))
      (set! i (+ i 4)))
    ;; Each lane subtracts at most n / 4, so no lane count can wrap.
    (if (!= (v128-reduce-add-i32 outside) 0) (return 0))
    (while (< i n)
      (let ((mag i64 (bit-and (f32->bits (load-f32 p (+ off i))) 0x7fffffff)))
        (if (and (!= mag 0) (or (< mag 0x2b800000) (>= mag 0x54000000))) (return 0)))
      (set! i (+ i 1)))
    (return 1)))

;; Wide accumulator for scalar mode, extreme inputs and the short vector suffix.
(def- rc-dot-wide ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (i i64) (n i64) (sum f64)) -> f32
  (while (< i n)
    (set! sum (f64+ sum (f64* (f32->f64 (load-f32 a (+ ao i))) (f32->f64 (load-f32 b (+ bo i))))))
    (set! i (+ i 1)))
  (return (f64->f32 sum)))

;; Dot across complete vectors, draining once per block to cap f32 error growth.
;; Mode 1 means both spans were screened at the caller; 2 screens this pair only.
;; Mode 0 never enters the vector loop.
(def- rc-dot ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (n i64) (mode i64)) -> f32
  (let ((i i64 0) (sum f64 0.0))
    (if (or (= mode 1)
            (and (= mode 2) (= (call-leaf rc-fast-span a ao n) 1) (= (call-leaf rc-fast-span b bo n) 1)))
      (while (<= i (- n 4))
        (let ((stop i64 (if (< (+ i 64) n) (+ i 64) n)) (acc f32x4 (v128-splat-f32 0.0)))
          (while (<= i (- stop 4))
            (set! acc (v128-f32x4-add acc (v128-f32x4-mul (load-v128-f32 a (+ ao i)) (load-v128-f32 b (+ bo i)))))
            (set! i (+ i 4)))
          (set! sum (f64+ sum (f32->f64 (v128-reduce-add-f32 acc)))))))
    (return (call-leaf rc-dot-wide a ao b bo i n sum))))

;; DCN-v1: y[b,j] = round32(x0[b,j] * dot(x[b,:], w) + bias[j]) + x[b,j].
;; y may alias x or x0 exactly, but must be disjoint from w and bias.
(def v128_dcn_cross_f32 ((rows i64) (d i64) (y (ptr f32 mut)) (x (ptr f32)) (x0 (ptr f32))
                        (w (ptr f32)) (bias (ptr f32)) (simd i64)) -> i64
  (if (or (< rows 0) (> rows 1073741824) (< d 0) (> d 1073741824)) (return -1))
  (let ((n i64 (call-leaf rc-count rows d 1)))
    (if (or (< n 0) (= (call-leaf rc-range-ok y n) 0) (= (call-leaf rc-range-ok x n) 0)
            (= (call-leaf rc-range-ok x0 n) 0) (= (call-leaf rc-range-ok w d) 0)
            (= (call-leaf rc-range-ok bias d) 0)) (return -1))
    (let ((bytes i64 (* n 4)) (dbytes i64 (* d 4)) (ya i64 (ptr-addr y)))
      (if (or (!= (call-leaf rc-partial y x bytes) 0) (!= (call-leaf rc-partial y x0 bytes) 0)
              (!= (call-leaf v128_recsys_check_overlap ya bytes (ptr-addr w) dbytes) 0)
              (!= (call-leaf v128_recsys_check_overlap ya bytes (ptr-addr bias) dbytes) 0)) (return -1))))
  (if (or (= rows 0) (= d 0)) (return 0))
  ;; Prescreen/reduction overhead is not worthwhile below 24 columns.
  (let ((b i64 0) (fast-w i64 (if (and (= simd 1) (>= d 24)) (call-leaf rc-fast-span w 0 d) 0)))
    (while (< b rows)
      (let* ((off i64 (* b d))
             (mode i64 (if (= fast-w 1) (call-leaf rc-fast-span x off d) 0))
             (s f64 (f32->f64 (call-leaf rc-dot x off w 0 d mode))) (j i64 0))
        (while (< j d)
          (let* ((k i64 (+ off j))
                 (tmp f32 (f64->f32 (f64+ (f64* (f32->f64 (load-f32 x0 k)) s) (f32->f64 (load-f32 bias j))))))
            (put-f32! y k (f32+ tmp (load-f32 x k))))
          (set! j (+ j 1))))
      (set! b (+ b 1)))
    (return 0)))

;; DLRM pairwise embedding interaction: emit dot(E[b,i,:], E[b,j,:]) in
;; lexicographic (i,j) order for i<j. Output must be disjoint from embeddings.
(def v128_dot_interact_f32 ((rows i64) (flds i64) (d i64) (y (ptr f32 mut)) (e (ptr f32)) (simd i64)) -> i64
  (if (or (< rows 0) (> rows 1073741824) (< flds 0) (> flds 1073741824) (< d 0) (> d 1073741824))
    (return -1))
  (let ((pairs i64 (call-leaf rc-pairs flds)) (en i64 (call-leaf rc-count rows flds d)))
    (if (or (< pairs 0) (< en 0)) (return -1))
    (let ((yn i64 (call-leaf rc-count rows pairs 1)) (k i64 0))
      (if (or (< yn 0) (= (call-leaf rc-range-ok y yn) 0) (= (call-leaf rc-range-ok e en) 0)) (return -1))
      (if (!= (call-leaf v128_recsys_check_overlap (ptr-addr y) (* yn 4) (ptr-addr e) (* en 4)) 0) (return -1))
      (if (= yn 0) (return 0))
      (if (= d 0)
        (progn
          (while (< k yn) (put-f32! y k 0.0) (set! k (+ k 1)))
          (return 0)))
      (let ((b i64 0))
        (while (< b rows)
          (let* ((base i64 (* b (* flds d))) (i i64 0)
                 ;; Ordinary rows share one contiguous prescan across all pairs.
                 ;; For mixed rows, screen each pair so an unrelated NaN or extreme value cannot change its arm.
                 (mode i64 (if (and (= simd 1) (>= d 4))
                             (if (= (call-leaf rc-fast-span e base (* flds d)) 1) 1 (if (= flds 2) 0 2))
                             0)))
            (while (< i (- flds 1))
              (let ((ao i64 (+ base (* i d))) (j i64 (+ i 1)))
                (while (< j flds)
                  (put-f32! y k (call-leaf rc-dot e ao e (+ base (* j d)) d mode))
                  (set! k (+ k 1))
                  (set! j (+ j 1))))
              (set! i (+ i 1))))
          (set! b (+ b 1))))
      (return 0))))

;; Order non-NaN f32 values by bits, treating the two zeros as equal. Includes infinities.
(def- rc-bounds-ok ((lo f32) (hi f32)) -> i64
  (let* ((l i64 (f32->bits lo)) (h i64 (f32->bits hi))
         (lm i64 (bit-and l 0x7fffffff)) (hm i64 (bit-and h 0x7fffffff)))
    (if (or (> lm 0x7f800000) (> hm 0x7f800000)) (return 0))
    (if (and (= lm 0) (= hm 0)) (return 1))
    (if (= lm l) (return (if (and (= hm h) (<= lm hm)) 1 0)))
    (return (if (or (= hm h) (>= lm hm)) 1 0))))

;; Process a scalar suffix or a block with NaN in x, classifying it before FP min/max.
(def- rc-clip-scalar ((y (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (isd (ptr f32))
                      (lo f32) (hi f32) (i i64) (end i64)) -> i64
  (while (< i end)
    (let* ((v f32 (load-f32 x i))
           (clean f32 (if (> (bit-and (f32->bits v) 0x7fffffff) 0x7f800000) hi v))
           (c f32 (f32-max (f32-min clean hi) lo)))
      (put-f32! y i (f32* (f32- c (load-f32 mean i)) (load-f32 isd i))))
    (set! i (+ i 1)))
  (return 0))

;; Clamp then z-score in f32. Out may alias x exactly, never mean or isd.
(def v128_feat_clip_zscore_f32 ((n i64) (y (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (isd (ptr f32))
                               (lo f32) (hi f32) (simd i64)) -> i64
  (if (or (< n 0) (> n 1073741824) (= (call-leaf rc-bounds-ok lo hi) 0)
          (= (call-leaf rc-range-ok y n) 0) (= (call-leaf rc-range-ok x n) 0)
          (= (call-leaf rc-range-ok mean n) 0) (= (call-leaf rc-range-ok isd n) 0)) (return -1))
  (let ((bytes i64 (* n 4)) (ya i64 (ptr-addr y)))
    (if (or (!= (call-leaf rc-partial y x bytes) 0)
            (!= (call-leaf v128_recsys_check_overlap ya bytes (ptr-addr mean) bytes) 0)
            (!= (call-leaf v128_recsys_check_overlap ya bytes (ptr-addr isd) bytes) 0)) (return -1)))
  (if (= n 0) (return 0))
  (let ((i i64 0))
    (if (= simd 1)
      (let ((vlo f32x4 (v128-splat-f32 lo)) (vhi f32x4 (v128-splat-f32 hi))
            (inf i32x4 (v128-splat-i32 0x7f800000)))
        (while (<= i (- n 4))
          (let* ((raw f32x4 (load-v128-f32 x i))
                 (mag i32x4 (v128-i32x4-lshr (v128-i32x4-shl raw 1) 1))
                 (nan i32x4 (v128-i32x4-gt mag inf)))
            (if (= (v128-reduce-add-i32 nan) 0)
              (let ((c f32x4 (v128-f32x4-max (v128-f32x4-min raw vhi) vlo)))
                (put-v128-f32! y i (v128-f32x4-mul (v128-f32x4-sub c (load-v128-f32 mean i)) (load-v128-f32 isd i))))
              (call-leaf rc-clip-scalar y x mean isd lo hi i (+ i 4))))
          (set! i (+ i 4)))))
    (return (call-leaf rc-clip-scalar y x mean isd lo hi i n))))
))
