;;; Portable BF16 kernels for baseline x86-64 SSE2 and AArch64 NEON.
;;; Build with --allow-fp-simd --verify-ir and exactly one target-matched
;;; selector: --quoted-def v128-bf16-x64 for x86-64-linux and x86-64-none, or
;;; --quoted-def v128-bf16-a64 for aarch64-linux and aarch64-none. Typed
;;; Alien-S cannot query the target, so the selector supplies the address
;;; policy. Omitting --quoted-def, or selecting the shared kernels alone,
;;; fails to compile because no policy helpers exist. The wrong selector is
;;; not a harmless default, though: v128-bf16-x64 on AArch64 treats tagged
;;; aliases as disjoint memory, accepts a tagged null as a nonzero address,
;;; and lets a declared span cross 2^56, while v128-bf16-a64 on x86-64 strips
;;; a real top byte and so rejects or aliases valid high addresses. Never mix
;;; the selector and --target outside a test that exercises validation
;;; integers only and never dereferences a tagged pointer. There is no libc,
;;; heap, local buffer, or mutable state; byte views of BF16 spans use byte
;;; offsets (element index times 2), and f32 views keep element offsets.
;;;
;;; The host reads ALIEN_NO_SIMD (if applicable) and passes its boolean to init.
;;; Pass the returned mode as the last argument to each kernel. This makes even
;;; concurrent scalar and SIMD calls independent, on hosted and bare targets.
;;; With either mode, bad dimensions (outside [0, 2^30]), NULL pointers, wrapped
;;; declared ranges, and output/input overlap are rejected (-1) before any write,
;;; even for empty work. Inputs may alias each other. Pointers need no alignment.
;;; AArch64 untags a validation copy of every address with
;;; (bit-and addr 0x00ffffffffffffff) before the null, range, and overlap
;;; checks, so Top Byte Ignore applies in that order to every operand: a
;;; tagged null such as 0xb400000000000000 is null for empty and live shapes,
;;; an exclusive end of exactly 2^56 fits while 2^56 + 1 is refused, and the
;;; same low 56 bits under 0xb4, 0xb5, or no tag is the same memory. Loads
;;; and stores keep the caller's original tagged pointers; only validation
;;; copies lose the top byte. x86-64 checks all 64 bits exactly as before.
;;; Empty work succeeds without accessing memory, except K=0 writes +0.0.
;;;
;;; Like the v512 BF16 dot kernels, both arms treat BF16 subnormal factors as
;;; signed zero. Unlike VDPBF16PS, this SIMD arm uses gradual f32 underflow.
;;; SIMD sums four f32 lanes in each of two accumulators, plus a scalar tail;
;;; a nonfinite cell is recomputed in sequential f64, then rounded to f32 once.
;;; This repair is not exact summation, and does not undo sticky FP flags or
;;; prevent FP traps. Use nearest-even, gradual underflow and masked FP traps.
;;;
;;; For finite inputs with finite SIMD intermediates, let S = sum |a_i*b_i|
;;; after BF16 factor flushing, u = 2^-24, and d = max(floor(K/8)+4, 8).
;;; The longest scalar tail crosses seven additions plus the final merge.
;;; The absolute error is at most (u + 2*((1+u)^d-1))*S + K * 2^-150.
;;; Each product rounds with relative error u or absolute error <= 2^-150,
;;; and its rounded magnitude is at most twice its exact magnitude. Each
;;; product then crosses at most d additions, which are exact in the subnormal
;;; range. For d*u <= 1/2 the relative coefficient is <= (4*d+1)*u.
;;; F64 fallback has a separate sequential sum: finite BF16 products are exact
;;; in f64, with error <= gamma_(K-1) * S before the final f32 rounding, where
;;; gamma_j = j*2^-53/(1-j*2^-53). The final rounding can overflow to infinity.
;;; Conversions use only bits and work independently of the FP environment.

;; Shared kernels. The address policy helpers come from the target selector,
;; so these forms alone deliberately do not compile.
(def v128-bf16-common ()
  '(
;; Selects caller-owned mode 0 (scalar) or 1 (baseline SIMD).
(def v128_bf16_init ((disable-simd i64)) -> i64
  (return (if (= disable-simd 0) 1 0)))

;; Reports whether this mode selects SIMD. Other values select scalar.
(def v128_bf16_has_simd ((mode i64)) -> i64
  (return (if (= mode 1) 1 0)))

;; Byte overlap after the caller has normalized and validated both spans.
(def- bf16-overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 for overlap or for a span the target policy refuses, and 0 for
;; disjoint or empty spans. AArch64 refuses an untagged base of zero here as
;; well as in the kernels, for empty and live spans alike, because a tagged
;; null is still null; x86-64 keeps its unsigned-word query unchanged, where
;; only a nonempty span whose last byte wraps the word is invalid.
(def v128_bf16_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let* ((aa u64 (call-leaf bf16-address a)) (ba u64 (call-leaf bf16-address b)))
    (if (or (= (call-leaf bf16-span-invalid aa an) 1)
            (= (call-leaf bf16-span-invalid ba bn) 1)) (return 1))
    (return (call-leaf bf16-overlap aa an ba bn))))

;; Bounds dimensions so their products and byte lengths fit signed i64.
(def- bf16-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Reinterprets packed BF16 elements as bytes for unaligned SIMD loads.
(def- bf16-bytes ((p (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr p) 0)))

;; Reinterprets a BF16 destination as bytes for packed stores.
(def- bf16-bytes-mut ((p (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Converts f32 bits to BF16 with an integer rounding bias, quieting NaNs.
(def- bf16-rne ((w u64)) -> i64
  (let ((hi u64 (shr w 16)))
    (if (u> (bit-and w 0x7fffffff) 0x7f800000) (return (bit-or hi 64)))
    (return (shr (+ (+ w 32767) (bit-and hi 1)) 16))))

;; Fills an output for zero-length dots, without looking at either operand.
(def- bf16-zero ((dst (ptr f32 mut)) (count i64)) -> i64
  (let ((i i64 0))
    (while (< i count)
      (ptr-put-f32! dst i 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; Exact widening for arithmetic, matching the dot contract's BF16 factor flush.
(def- bf16-dp-val ((h i64)) -> f32
  (return (bits->f32 (shl (if (= (bit-and h 0x7f80) 0) (bit-and h 0x8000) h) 16))))

;; Sequential f64 dot for scalar dispatch and nonfinite SIMD result repair.
(def- bf16-dot-scalar ((k i64) (a (ptr u16)) (ao i64) (b (ptr u16)) (bo i64)) -> f32
  (let ((s f64 0.0) (i i64 0))
    (while (< i k)
      (set! s (f64+ s (f64* (f32->f64 (call-leaf bf16-dp-val (ptr-load-u16 a (+ ao i))))
                            (f32->f64 (call-leaf bf16-dp-val (ptr-load-u16 b (+ bo i)))))))
      (set! i (+ i 1)))
    (return (f64->f32 s))))

;; Four f32 lanes per accumulator. Load only full groups of eight BF16s;
;; turn off the mantissa of exponent-zero lanes without touching any FP flags.
(def- bf16-dot-fast ((k i64) (a (ptr u16)) (as (ptr u8)) (ao i64) (b (ptr u16)) (bs (ptr u8)) (bo i64)) -> f32
  (let ((s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0)) (i i64 0)
        (emin v128 (v128-splat-i16 128)))
    (while (<= i (- k 8))
      (let* ((av v128 (ptr-load-v128 as (* (+ ao i) 2))) (bv v128 (ptr-load-v128 bs (* (+ bo i) 2)))
             (am v128 (v128-i16x8-lshr (v128-i16x8-shl av 1) 1))
             (bm v128 (v128-i16x8-lshr (v128-i16x8-shl bv 1) 1))
             (aa v128 (v128-i16x8-add av (v128-i16x8-mul (v128-i16x8-gt emin am) am)))
             (bb v128 (v128-i16x8-add bv (v128-i16x8-mul (v128-i16x8-gt emin bm) bm))))
        (set! s0 (v128-f32x4-add s0 (v128-f32x4-mul (v128-bf16x4->f32x4 aa) (v128-bf16x4->f32x4 bb))))
        (set! s1 (v128-f32x4-add s1 (v128-f32x4-mul (v128-bf16x4->f32x4 (v128-unpackhi-f64 aa aa))
                                                   (v128-bf16x4->f32x4 (v128-unpackhi-f64 bb bb))))))
      (set! i (+ i 8)))
    (let ((tail f32 0.0))
      (while (< i k)
        (set! tail (f32+ tail (f32* (call-leaf bf16-dp-val (ptr-load-u16 a (+ ao i)))
                                   (call-leaf bf16-dp-val (ptr-load-u16 b (+ bo i))))))
        (set! i (+ i 1)))
      (let ((v f32 (f32+ (v128-reduce-add-f32 (v128-f32x4-add s0 s1)) tail)))
        (if (= (bit-and (f32->bits v) 0x7f800000) 0x7f800000)
          (return (call-leaf bf16-dot-scalar k a ao b bo)))
        (return v)))))

;; Visits the output in row-major order. GEMV is the n=1 case of the same layout.
(def- bf16-matmul ((m i64) (n i64) (k i64) (a (ptr u16)) (b (ptr u16)) (c (ptr f32 mut)) (simd i64)) -> i64
  (let-mv ((as (ptr u8)) (_a i64)) (call-leaf bf16-bytes a)
    (let-mv ((bs (ptr u8)) (_b i64)) (call-leaf bf16-bytes b)
      (let ((row i64 0))
        (while (< row m)
          (let ((col i64 0) (ao i64 (* row k)) (co i64 (* row n)))
            (while (< col n)
              (let ((bo i64 (* col k)))
                (ptr-put-f32! c (+ co col) (if (= simd 1)
                  (call-leaf bf16-dot-fast k a as ao b bs bo)
                  (call-leaf bf16-dot-scalar k a ao b bo))))
              (set! col (+ col 1))))
          (set! row (+ row 1))))))
  (return 0))

;; C[M,N] = A[M,K] @ B[N,K]^T, all row-major. Check both inputs even for empty output.
(def v128_bf16_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u16)) (b (ptr u16)) (c (ptr f32 mut)) (mode i64)) -> i64
  (if (or (= (call-leaf bf16-dim-ok m) 0) (= (call-leaf bf16-dim-ok n) 0) (= (call-leaf bf16-dim-ok k) 0))
    (return -1))
  (let* ((aa u64 (call-leaf bf16-address (ptr-addr a))) (ba u64 (call-leaf bf16-address (ptr-addr b)))
         (ca u64 (call-leaf bf16-address (ptr-addr c)))
         (cn i64 (* m n)) (ab u64 (* (* m k) 2)) (bb u64 (* (* n k) 2)) (cb u64 (* cn 4)))
    (if (or (= (call-leaf bf16-range-ok aa ab) 0)
            (= (call-leaf bf16-range-ok ba bb) 0)
            (= (call-leaf bf16-range-ok ca cb) 0)
            (= (call-leaf bf16-overlap ca cb aa ab) 1)
            (= (call-leaf bf16-overlap ca cb ba bb) 1))
      (return -1))
    (if (= cn 0) (return 0))
    (if (= k 0) (return (call-leaf bf16-zero c cn)))
    (return (call-leaf bf16-matmul m n k a b c mode))))

;; y[M] = A[M,K] @ x[K], with the same range and alias checks as GEMM.
(def v128_bf16_gemv_f32 ((m i64) (k i64) (a (ptr u16)) (x (ptr u16)) (y (ptr f32 mut)) (mode i64)) -> i64
  (return (call-leaf v128_bf16_gemm_f32 m 1 k a x y mode)))

;; Either direction requires the same disjoint BF16 and f32 byte spans.
(def- bf16-cvt-ok ((n i64) (wide u64) (packed u64)) -> i64
  (if (= (call-leaf bf16-dim-ok n) 0) (return 0))
  (let* ((wa u64 (call-leaf bf16-address wide)) (pa u64 (call-leaf bf16-address packed))
         (wb u64 (* n 4)) (pb u64 (* n 2)))
    (return (if (and (= (call-leaf bf16-range-ok wa wb) 1)
                     (= (call-leaf bf16-range-ok pa pb) 1)
                     (= (call-leaf bf16-overlap wa wb pa pb) 0)) 1 0))))

;; BF16 -> f32, preserving all bits including signaling NaNs.
(def v128_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16)) (mode i64)) -> i64
  (if (= (call-leaf bf16-cvt-ok n (ptr-addr dst) (ptr-addr src)) 0) (return -1))
  (let ((i i64 0))
    (if (= mode 1)
      (let-mv ((s (ptr u8)) (_z i64)) (call-leaf bf16-bytes src)
        (while (<= i (- n 8))
          (let ((w v128 (ptr-load-v128 s (* i 2))))
            (ptr-put-v128! dst i (v128-bf16x4->f32x4 w))
            (ptr-put-v128! dst (+ i 4) (v128-bf16x4->f32x4 (v128-unpackhi-f64 w w))))
          (set! i (+ i 8)))))
    (while (< i n)
      (ptr-put-f32! dst i (bits->f32 (shl (ptr-load-u16 src i) 16)))
      (set! i (+ i 1)))
    (return 0)))

;; f32 -> BF16, nearest even including subnormals, with NaNs quieted by integer operations.
(def v128_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32)) (mode i64)) -> i64
  (if (= (call-leaf bf16-cvt-ok n (ptr-addr src) (ptr-addr dst)) 0) (return -1))
  (let ((i i64 0))
    (if (= mode 1)
      (let-mv ((d (ptr u8 mut)) (_z i64)) (call-leaf bf16-bytes-mut dst)
        (while (<= i (- n 8))
          (let ((lo v128 (v128-f32x4->bf16x4 (ptr-load-v128 src i)))
                (hi v128 (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 4)))))
            (ptr-put-v128! d (* i 2) (v128-unpacklo-f64 lo hi)))
          (set! i (+ i 8)))))
    (while (< i n)
      (ptr-put-u16! dst i (call-leaf bf16-rne (f32->bits (ptr-load-f32 src i))))
      (set! i (+ i 1)))
    (return 0)))
))

;; AArch64 Top Byte Ignore policy. This group comes before the x86-64 group so
;; the test fault mutator finds these same-named helpers first.
(def v128-bf16-a64-policy ()
  '(
;; Strips the top byte for validation only; memory access keeps the original.
(def- bf16-address ((addr u64)) -> u64 (return (bit-and addr 0x00ffffffffffffff)))

;; An untagged base is non-null and its exclusive end stays at or below 2^56.
;; Subtracting from the ceiling cannot overflow, and it accepts exactly 2^56
;; while refusing 2^56 + 1 for any declared byte length.
(def- bf16-range-ok ((addr u64) (bytes u64)) -> i64
  (return (if (and (!= addr 0) (u<= bytes (- 0x0100000000000000 addr))) 1 0)))

;; The overlap query applies the same null and ceiling rules, empty or not.
(def- bf16-span-invalid ((addr u64) (bytes u64)) -> i64
  (return (if (or (= addr 0) (u> bytes (- 0x0100000000000000 addr))) 1 0)))
))

;; x86-64 policy: the full 64-bit word, with the original checks verbatim.
(def v128-bf16-x64-policy ()
  '(
;; Keeps all 64 address bits, so different top bytes are different memory.
(def- bf16-address ((addr u64)) -> u64 (return addr))

;; Non-null buffer bases leave at most 0xffffffffffffffff - addr + 1 bytes.
(def- bf16-range-ok ((addr u64) (bytes u64)) -> i64
  (return (if (and (!= addr 0) (u<= bytes (+ (- 0xffffffffffffffff addr) 1))) 1 0)))

;; Only a nonempty span can be invalid, when its last byte wraps the word.
;; Comparing the last occupied byte avoids adding an end that might overflow.
(def- bf16-span-invalid ((addr u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u> (- bytes 1) (- 0xffffffffffffffff addr))) 1 0)))
))

;; Full x86-64 module for x86-64-linux and x86-64-none.
(def v128-bf16-x64 () (append (v128-bf16-common) (v128-bf16-x64-policy)))

;; Full AArch64 module for aarch64-linux and aarch64-none.
(def v128-bf16-a64 () (append (v128-bf16-common) (v128-bf16-a64-policy)))
