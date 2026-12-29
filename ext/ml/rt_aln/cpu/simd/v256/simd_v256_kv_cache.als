;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_kv_cache.als -- v256 (AVX2 + FMA + F16C) KV cache kernels
;;;
;;; Freestanding Typed Alien-S: no heap, no libc, no externs. x86-64 ELF only, built with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_kv_cache.als --target x86-64-linux -O2
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_kv_cache.o
;;; It is the 8-lane AVX2+FMA+F16C twin of simd_v512_kv_cache.als and exports the same
;;; logical ABI with the v256_ prefix: v256_kv_check_overlap, v256_kv_has_avx2,
;;; v256_kv_init, v256_qk_rmsnorm_f32, v256_rope_neox_f32,
;;; v256_paged_kv_append_f32 and v256_paged_kv_append_bf16.
;;;
;;; Dispatch: the host must call v256_kv_init once with the unified off flag before
;;; any kernel: off is 1 when ALIEN_NO_AVX2 is set to any non-empty value (including
;;; "0"), and 0 when it is unset or empty. On bare metal pass 0. The init probe
;;; requires CPUID leaf 1 ECX bits FMA, OSXSAVE, AVX and F16C, XCR0 SSE and AVX
;;; state, and CPUID leaf 7 EBX bit AVX2; when off is nonzero or any check fails the
;;; flag word stays 0 and every kernel runs its scalar path. Every wide path is
;;; gated on (cpu-has-avx2-fma). RMSNorm heads with dim < 32, copy rows with
;;; row < 8 and RoPE half-widths < 8 (dim < 16) run scalar even when the CPU
;;; allows AVX2. The RMSNorm cutoff comes from a D=8..64 sweep: the range
;;; prescan and the two scalar tails make short heads lose to the fallback,
;;; while every width from D=32 on wins with the accumulated prescan below.
;;; The test benchmark reports RMSNorm at D=8, 15, 16, 31, 32, 64 and 256.
;;; The width is only 8 lanes: there are no masked loads or stores, so every tail is a scalar loop that
;;; touches live lanes only. Vector loads and stores run only when a full 8 lanes
;;; remain inside the operand, so no guard-page access is possible.
;;;
;;; Rounding and exceptions: caller precondition -- FTZ and DAZ must be off
;;; (subnormals pass through exact, and subnormal epsilon values on zero rows
;;; remain positive rather than flushing to 0 and producing 0/0 NaN with
;;; FE_INVALID and FE_DIVBYZERO); the default rounding mode (round to nearest,
;;; ties to even) is assumed and never changed; BF16 narrowing is round to
;;; nearest even with quiet NaNs. Kernels never enable FP traps. Exact and
;;; overflow-free cases raise no flags (the suite checks fetestexcept is 0 after
;;; them); tiny results that underflow may set underflow and inexact; nonfinite
;;; INPUT data follows IEEE (quiet NaN propagation, Inf arithmetic, invalid on
;;; 0 * Inf); scalar PARAMETER checks are integer bit tests, so even a signaling
;;; NaN epsilon returns -1 without raising anything, including under live
;;; feenableexcept traps. Accuracy on finite inputs: unfused copies are bitwise,
;;; and fused rotation matches the f32-intermediate oracle bit for bit. The
;;; vector RMS scale carries one extra f32 rounding versus the scalar f64 scale,
;;; and the suite checks the exact bit on both arms. Out-of-place RoPE has no
;;; plain relative-error bound, because cancelling products can produce 0 where
;;; the f64 result is 4.2e-8. Provided the products a*c, b*s, a*s, b*c and their
;;; binary32 sum/difference do not overflow binary32 (overflowing products such
;;; as a = b = FLT_MAX, c = s = 2 can yield Inf - Inf = NaN where f64 is 0),
;;; RoPE's absolute error vs f64 stays bounded by 2^-22 * (|a c| + |b s|) +
;;; 2^-148 for a*c - b*s and 2^-22 * (|a s| + |b c|) + 2^-148 for a*s + b*c. For
;;; the suite's bounded RMSNorm and RoPE fixtures, the check is an absolute gap
;;; of at most 1e-6 * max(1, |want|), never 1e-6 * |want| on its own.
;;;
;;; Vector code shape: f32 vector constants inside AVX2 loops are integer broadcasts
;;; bit-cast to f32 (v256-set1-i32 plus v256-cast-i256->f32), never legacy SSE
;;; movss/movq constant materializations; objdump shows no FP constant loads in the
;;; wide loops. The compiler owns vzeroupper placement, since Typed Alien-S has
;;; no source-level vzeroupper operator. RMSNorm therefore makes the sumsq
;;; boundary explicit in the call graph: the vector leaf returns, and clears the
;;; upper YMM halves on exit, before the scalar sumsq tail runs. The scale loop
;;; likewise gets its vzeroupper before its scalar tail (checked in objdump).
;;;
;;; State: this file declares no static-i64, no atomics and no other mutable state.
;;; The one 8-byte mutable word this module reads and writes is the compiler-owned
;;; CPU feature flag xsd_xa_cpu_avx2_fma, set once per process image by
;;; (cpu-features-init! off) inside v256_kv_init and read by every
;;; (cpu-has-avx2-fma) check. Each separately linked object carries its own copy,
;;; so two dlopen'ed copies dispatch independently. That word is the whole state;
;;; callers are responsible for calling init before concurrent use.
;;;
;;; Layouts: caller-owned contiguous arrays. RMSNorm and RoPE take [T,H,D] f32
;;; tensors (row-major, D elements per head, H*D per token). RoPE tables are
;;; [T,D/2] f32 per tensor, shared by all heads of a token. Paged append writes
;;; f32 [physical,page,H,D] or BF16 [physical,page,H,D] caches from [T,H,D] K and
;;; V inputs through a logical-to-physical block table: token t takes slot
;;; slots[t], logical page slot/page, physical page blocks[logical], offset
;;; slot mod page. Without tables K is copied; with both tables K is rotated
;;; during append. V is always copied unchanged. Output element width is 4 for
;;; the f32 entry and 2 for the BF16 entry; BF16 conversion is round-to-nearest-
;;; even inline at each cache write with quiet NaNs.
;;;
;;; Contract: every entry point validates every argument first, including the full
;;; declared byte range of every span, before any empty early-return and before
;;; any write. A status of -1 means invalid arguments and no writes; 0 means
;;; success; a valid empty batch (tokens = 0) returns 0. A span may end exactly
;;; at 2^64 but may not wrap around it, and a wrapped or negative byte count is
;;; invalid. Dimensions are capped at 2^30; heads, dims, page sizes and table
;;; sizes must be positive. RMSNorm epsilon must be finite, ordered and strictly
;;; positive. Cosine/sine tables are either both NULL (no rotation) or both live
;;; [T,D/2] spans. Callers supply live spans of the implied sizes and keep inputs
;;; and tables stable for the call. RMSNorm and RoPE allow exact in-place
;;; operation (out and src the same base), not partial overlap. An output must
;;; otherwise be disjoint from every declared span, and the two paged caches
;;; must be disjoint from each other and from every input span. Read-only inputs
;;; may alias one another freely, though: cosines = sines, K = V, a source that
;;; shares a table, and slots = blocks all return 0 cleanly when the implied
;;; values are otherwise valid, because no kernel writes through them.
;;;
;;; Numeric notes: RMSNorm screens the magnitude bits of every lane (0x7fffffff
;;; mask, DAZ-safe because it reads bits, never floats) against 0x21ffffff and
;;; 0x5d000000, and routes heads whose exponents fall outside [-59, 58] to the
;;; f64 scalar path, so the 256-element f32 sum-of-squares blocks flushed to f64
;;; can never overflow for finite inputs. The vector path scales in f32 after
;;; the f64 sum, exactly like the v512 twin; tail lanes use the same f32 scale,
;;; so they agree bitwise. An exact zero row takes the scalar path and, with
;;; caller FTZ and DAZ off, writes exact signed zeros; epsilon keeps the scale
;;; at a finite 1/sqrt(eps), so the division is by that square root and there is
;;; never a 0/0. RoPE masks nothing: inactive lanes are never loaded, so 0 * Inf
;;; never arises from a tail. BF16 narrowing matches the v512 twin bit for bit,
;;; including ties, subnormals and NaN payloads. Caller FTZ and DAZ must stay
;;; off: results are IEEE-754 with default rounding, and the test suite verifies
;;; the FE contracts under live feenableexcept traps on the overflow-free cases.
;;;
;;; Threading: kernels share no state (aside from the init word) and may be
;;; called concurrently on disjoint outputs.

;; Startup probe. The host calls this once with the unified off flag (1 when
;; ALIEN_NO_AVX2 is set to any non-empty value, else 0), then the kernels
;; dispatch on (cpu-has-avx2-fma). On bare metal pass 0. Returns 0.
(def v256_kv_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; A span may end at the top of the address space, but may not wrap around it.
(def- kv-span-ok ((base u64) (bytes i64)) -> i64
  (return (if (and (>= bytes 0) (or (= bytes 0) (and (!= base 0) (u<= (- bytes 1) (bit-not base))))) 1 0)))

;; Unsigned half-open byte ranges: 1 for overlap, 0 for disjoint, -1 for an invalid span.
(def v256_kv_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (= (call-leaf kv-span-ok a an) 0) (= (call-leaf kv-span-ok b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Exposes the same CPU and environment check used by the dispatchers.
(def v256_kv_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Multiply previously checked nonnegative dimensions without overflowing a signed byte count.
(def- kv-bytes ((rows i64) (cols i64) (width i64)) -> i64
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (> rows (/ (/ 9223372036854775807 width) cols)) (return -1))
  (return (* (* rows cols) width)))

;; T may be empty; a head must have at least one lane.
(def- kv-shape-ok ((tokens i64) (heads i64) (dim i64)) -> i64
  (return (if (or (u> tokens 1073741824) (<= heads 0) (> heads 1073741824) (<= dim 0) (> dim 1073741824)) 0 1)))

;; Epsilon must be finite, ordered and strictly positive. The test reads integer
;; bits only, so even a signaling NaN returns -1 without raising FE_INVALID,
;; including under live feenableexcept traps.
(def- kv-eps-ok ((eps f64)) -> i64
  (let ((bits i64 (f64->bits eps)))
    (return (if (and (> bits 0) (< bits 0x7ff0000000000000)) 1 0))))

;; Allow either exactly equal bases or byte-disjoint data arrays.
(def- kv-transform-ok ((out u64) (src u64) (bytes i64)) -> i64
  (if (or (= out 0) (= src 0)) (return 0))
  (if (= out src) (return (call-leaf kv-span-ok out bytes)))
  (return (if (= (call-leaf v256_kv_check_overlap out bytes src bytes) 0) 1 0)))

;; RMSNorm of one head in f64; also handles extremes of the binary32 exponent range.
(def- kv-rms-head-scalar ((out (ptr f32 mut)) (src (ptr f32)) (base i64) (dim i64) (eps f64)) -> i64
  (let ((end i64 (+ base dim)) (i i64 base) (sum f64 0.0))
    (while (< i end)
      (let ((x f64 (f32->f64 (ptr-load-f32 src i))))
        (set! sum (f64+ sum (f64* x x))))
      (set! i (+ i 1)))
    (let ((scale f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 dim)) eps)))))
      (set! i base)
      (while (< i end)
        (ptr-put-f32! out i (f64->f32 (f64* (f32->f64 (ptr-load-f32 src i)) scale)))
        (set! i (+ i 1))))
    (return 0)))

;; Accept signed zeros or exponents -59 through 58, so 256 squares stay finite in f32.
;; 0x21ffffff is the largest magnitude below 2^-59, matching the v512 twin, and
;; 0x5d000000 is the first magnitude at 2^59. Only the sign bit of each lane's
;; verdict matters, so the loop ANDs verdicts into one vector and reduces through
;; a stack buffer once at the end, not once per vector. The last load backs up to
;; end - 8, which revisits lanes but never leaves the head. Returns 1 only when
;; every lane is safe.
(def- kv-rms-range256 ((src (ptr f32)) (base i64) (end i64)) -> i64 (attrs avx2-fma)
  (local-buf pad 32)
  (let ((i i64 base) (ok i32x8 (v256-set1-i32 0x80000000)))
    (while (< i end)
      (let* ((off i64 (if (<= (+ i 8) end) i (- end 8)))
             (bits i32x8 (v256-cast-f32->i256 (v256-loadu-f32 src off)))
             (mag i32x8 (v256-and-i256 bits (v256-set1-i32 0x7fffffff)))
             (zero i32x8 (v256-sub-i32 mag (v256-set1-i32 1)))
             (not-tiny i32x8 (v256-sub-i32 (v256-set1-i32 0x21ffffff) mag))
             (not-big i32x8 (v256-sub-i32 mag (v256-set1-i32 0x5d000000)))
             (both i32x8 (v256-and-i256 (v256-or-i256 zero not-tiny) not-big)))
        (set! ok (v256-and-i256 ok both)))
      (set! i (+ i 8)))
    (v256-storeu-i256 pad 0 ok)
    (let ((j i64 0) (m i64 0))
      (while (< j 8)
        (if (u> (load-u32 pad (shl j 2)) 2147483647) (set! m (bit-or m (shl 1 j))))
        (set! j (+ j 1)))
      (return (if (= m 255) 1 0)))))

;; Add the fewer-than-8 lanes after the vector part, each squared in f32 and then
;; widened, which is exactly what the block loop did before this was its own leaf.
;; It runs only after kv-rms-sumsq256 has returned, so the compiler's vzeroupper
;; on that leaf's exit puts the scalar tail behind cleared upper YMM halves.
(def- kv-rms-sumsq-tail ((src (ptr f32)) (i i64) (stop i64) (sum f64)) -> f64
  (let ((j i64 i) (acc f64 sum))
    (while (< j stop)
      (let ((w f32 (ptr-load-f32 src j)))
        (set! acc (f64+ acc (f32->f64 (f32* w w)))))
      (set! j (+ j 1)))
    (return acc)))

;; Reduce blocks of at most 256 values and accumulate block sums in f64 to bound error for large heads.
;; The caller hands over a whole number of 8-lane steps, so this leaf holds no scalar tail at all.
(def- kv-rms-sumsq256 ((src (ptr f32)) (base i64) (end i64)) -> f64 (attrs avx2-fma)
  (let ((i i64 base) (sum f64 0.0))
    (while (< i end)
      (let ((stop i64 (if (< (+ i 256) end) (+ i 256) end)) (acc f32x8 (v256-setzero-f32)))
        (while (<= (+ i 8) stop)
          (let ((x f32x8 (v256-loadu-f32 src i)))
            (set! acc (v256-fmadd-f32 x x acc)))
          (set! i (+ i 8)))
        (set! sum (f64+ sum (f32->f64 (v256-hsum-f32 acc))))))
    (return sum)))

;; Normalize only after the prescan. The scale bounds keep every admitted product normal and finite.
;; The scale is an integer broadcast bit-cast to f32, so the vector loop holds no SSE constant.
(def- kv-rms-head256 ((out (ptr f32 mut)) (src (ptr f32)) (base i64) (dim i64) (eps f64)) -> i64 (attrs avx2-fma)
  (let ((end i64 (+ base dim)))
    (if (= (call-leaf kv-rms-range256 src base end) 0)
      (return (call-leaf kv-rms-head-scalar out src base dim eps)))
    (let* ((vend i64 (- end (bit-and dim 7)))
           (sum f64 (call-leaf kv-rms-sumsq-tail src vend end (call-leaf kv-rms-sumsq256 src base vend)))
           (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 dim)) eps)))))
      (if (or (= (f64-lt sum 1e-24) 1) (= (f64-lt r 1e-19) 1) (= (f64-gt r 1e19) 1))
        (return (call-leaf kv-rms-head-scalar out src base dim eps)))
      (let ((scale f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits (f64->f32 r))))) (i i64 base))
        (while (<= (+ i 8) end)
          (v256-storeu-f32 out i (v256-mul-f32 (v256-loadu-f32 src i) scale))
          (set! i (+ i 8)))
        (while (< i end)
          (ptr-put-f32! out i (f32* (ptr-load-f32 src i) (f64->f32 r)))
          (set! i (+ i 1))))))
  (return 0))

;; Read each head's statistics before overwriting it.
(def- kv-rms256 ((out (ptr f32 mut)) (src (ptr f32)) (count i64) (dim i64) (eps f64)) -> i64 (attrs avx2-fma)
  (let ((base i64 0) (limit i64 (* count dim)))
    (while (< base limit)
      (call-leaf kv-rms-head256 out src base dim eps)
      (set! base (+ base dim))))
  (return 0))

;; Unit-weight per-head RMSNorm on [T,H,D]. Epsilon must be ordered and strictly positive.
(def v256_qk_rmsnorm_f32 ((out (ptr f32 mut)) (src (ptr f32)) (tokens i64) (heads i64) (dim i64) (eps f64)) -> i64
  (if (or (= (call-leaf kv-shape-ok tokens heads dim) 0) (= (call-leaf kv-eps-ok eps) 0)) (return -1))
  (let* ((count i64 (* tokens heads)) (bytes i64 (call-leaf kv-bytes count dim 4)))
    (if (= (call-leaf kv-transform-ok (ptr-addr out) (ptr-addr src) bytes) 0) (return -1))
    (if (= tokens 0) (return 0))
    (if (and (>= dim 32) (cpu-has-avx2-fma)) (return (call-leaf kv-rms256 out src count dim eps)))
    (let ((i i64 0))
      (while (< i count)
        (call-leaf kv-rms-head-scalar out src (* i dim) dim eps)
        (set! i (+ i 1))))
    (return 0)))

;; Reinterpret only the address; private helpers select the actual element type before accessing it.
(def- kv-f32-out ((addr i64)) -> (values (ptr f32 mut) i64) (return (values addr 0)))

;; Recover a BF16 cache's halfword pointer from its common address representation.
(def- kv-bf16-out ((addr i64)) -> (values (ptr u16 mut) i64) (return (values addr 0)))

;; f32 bits to BF16 with RNE; quiet NaNs while preserving sign and high payload bits.
(def- kv-rne ((bits i64)) -> i64
  (let ((hi i64 (bit-and (shr bits 16) 65535)))
    (if (> (bit-and bits 0x7fffffff) 0x7f800000) (return (bit-or hi 64)))
    (return (bit-and (shr (+ (+ bits 32767) (bit-and hi 1)) 16) 65535))))

;; Round two binary32 words in parallel. The bias cannot carry between lanes for non-NaN inputs.
;; Return each BF16 in the high half of its original word, ready for an independent halfword store.
(def- kv-rne2 ((bits i64)) -> i64
  (let ((mag i64 (bit-and bits 0x7fffffff7fffffff)))
    (if (!= (bit-and (+ mag 0x007fffff007fffff) 0x8000000080000000) 0)
      (return (bit-or (shl (call-leaf kv-rne (bit-and bits 0xffffffff)) 16)
                      (shl (call-leaf kv-rne (shr bits 32)) 48))))
    (return (+ (+ bits 0x00007fff00007fff) (bit-and (shr bits 16) 0x0000000100000001)))))

;; Copy a packed row into a cache without doing arithmetic on its input floats.
(def- kv-copy-scalar ((out (ptr f32 mut)) (src (ptr f32)) (dst i64) (base i64) (n i64) (width i64)) -> i64
  (let ((i i64 0))
    (if (= width 4)
      (while (< i n)
        (ptr-put-f32! out (+ dst i) (ptr-load-f32 src (+ base i)))
        (set! i (+ i 1)))
      (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
        (while (< i n)
          (ptr-put-u16! bf (+ dst i) (call-leaf kv-rne (f32->bits (ptr-load-f32 src (+ base i)))))
          (set! i (+ i 1)))))
    (return 0)))

;; Float copy uses full-width loads/stores, then a scalar tail at the exact row boundary.
(def- kv-copy-f32-256 ((out (ptr f32 mut)) (src (ptr f32)) (dst i64) (base i64) (n i64)) -> i64 (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 out (+ dst i) (v256-loadu-f32 src (+ base i)))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! out (+ dst i) (ptr-load-f32 src (+ base i)))
      (set! i (+ i 1)))
    (return 0)))

;; v256 has no lane-width narrowing. Stage 8 floats at a time and pack only live lanes.
(def- kv-copy-bf16-256 ((out (ptr f32 mut)) (src (ptr f32)) (dst i64) (base i64) (n i64)) -> i64 (attrs avx2-fma)
  (local-buf tmp 32)
  (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
    (let ((i i64 0))
      (while (< i n)
        (if (<= (+ i 8) n)
          (let ((j i64 0) (o i64 (+ dst i)))
            (v256-storeu-i256 tmp 0 (v256-cast-f32->i256 (v256-loadu-f32 src (+ base i))))
            (while (< (+ j 1) 8)
              (let ((x i64 (call-leaf kv-rne2 (load-u64 tmp (shl j 2)))))
                (ptr-put-u16! bf (+ o j) (bit-and (shr x 16) 65535))
                (ptr-put-u16! bf (+ (+ o j) 1) (shr x 48)))
              (set! j (+ j 2))))
          (let ((j i64 0) (o i64 (+ dst i)))
            (while (< j (- n i))
              (ptr-put-u16! bf (+ o j) (call-leaf kv-rne (f32->bits (ptr-load-f32 src (+ (+ base i) j)))))
              (set! j (+ j 1)))))
        (set! i (+ i 8)))))
  (return 0))

;; Rotate one head with the split-half convention and optionally narrow it into the cache.
(def- kv-rope-scalar ((out (ptr f32 mut)) (src (ptr f32)) (cosines (ptr f32)) (sines (ptr f32))
                      (dst i64) (base i64) (table i64) (half i64) (width i64)) -> i64
  (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
    (let ((i i64 0))
      (while (< i half)
        (let* ((a f32 (ptr-load-f32 src (+ base i))) (b f32 (ptr-load-f32 src (+ (+ base half) i)))
               (c f32 (ptr-load-f32 cosines (+ table i))) (s f32 (ptr-load-f32 sines (+ table i)))
               (lo f32 (f32- (f32* a c) (f32* b s))) (hi f32 (f32+ (f32* b c) (f32* a s)))
               (o0 i64 (+ dst i)) (o1 i64 (+ o0 half)))
          (if (= width 4)
            (progn (ptr-put-f32! out o0 lo) (ptr-put-f32! out o1 hi))
            (progn (ptr-put-u16! bf o0 (call-leaf kv-rne (f32->bits lo)))
                   (ptr-put-u16! bf o1 (call-leaf kv-rne (f32->bits hi))))))
        (set! i (+ i 1)))))
  (return 0))

;; Full 8-lane steps load and store only live lanes; the scalar tail loads and stores only live lanes too,
;; so inactive 0 * Inf can never arise and no guard page is ever touched.
(def- kv-rope256 ((out (ptr f32 mut)) (src (ptr f32)) (cosines (ptr f32)) (sines (ptr f32))
                  (dst i64) (base i64) (table i64) (half i64) (width i64)) -> i64 (attrs avx2-fma)
  (local-buf tmp0 32)
  (local-buf tmp1 32)
  (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
    (let ((i i64 0))
      (while (< i half)
        (if (<= (+ i 8) half)
          (let* ((a f32x8 (v256-loadu-f32 src (+ base i)))
                 (b f32x8 (v256-loadu-f32 src (+ (+ base half) i)))
                 (c f32x8 (v256-loadu-f32 cosines (+ table i)))
                 (s f32x8 (v256-loadu-f32 sines (+ table i)))
                 (lo f32x8 (v256-sub-f32 (v256-mul-f32 a c) (v256-mul-f32 b s)))
                 (hi f32x8 (v256-add-f32 (v256-mul-f32 b c) (v256-mul-f32 a s)))
                 (o0 i64 (+ dst i)) (o1 i64 (+ o0 half)))
            (if (= width 4)
              (progn (v256-storeu-f32 out o0 lo) (v256-storeu-f32 out o1 hi))
              (progn (v256-storeu-i256 tmp0 0 (v256-cast-f32->i256 lo))
                     (v256-storeu-i256 tmp1 0 (v256-cast-f32->i256 hi))))
            (if (= width 2)
              (let ((j i64 0))
                (while (< (+ j 1) 8)
                  (let ((x i64 (call-leaf kv-rne2 (load-u64 tmp0 (shl j 2))))
                        (y i64 (call-leaf kv-rne2 (load-u64 tmp1 (shl j 2)))))
                    (ptr-put-u16! bf (+ o0 j) (bit-and (shr x 16) 65535))
                    (ptr-put-u16! bf (+ (+ o0 j) 1) (shr x 48))
                    (ptr-put-u16! bf (+ o1 j) (bit-and (shr y 16) 65535))
                    (ptr-put-u16! bf (+ (+ o1 j) 1) (shr y 48)))
                  (set! j (+ j 2))))))
          (let ((j i64 0) (left i64 (- half i)))
            (while (< j left)
              (let* ((a f32 (ptr-load-f32 src (+ (+ base i) j))) (b f32 (ptr-load-f32 src (+ (+ base half) (+ i j))))
                     (c f32 (ptr-load-f32 cosines (+ (+ table i) j))) (s f32 (ptr-load-f32 sines (+ (+ table i) j)))
                     (lo f32 (f32- (f32* a c) (f32* b s))) (hi f32 (f32+ (f32* b c) (f32* a s)))
                     (o0 i64 (+ (+ dst i) j)) (o1 i64 (+ o0 half)))
                (if (= width 4)
                  (progn (ptr-put-f32! out o0 lo) (ptr-put-f32! out o1 hi))
                  (progn (ptr-put-u16! bf o0 (call-leaf kv-rne (f32->bits lo)))
                         (ptr-put-u16! bf o1 (call-leaf kv-rne (f32->bits hi))))))
              (set! j (+ j 1)))))
        (set! i (+ i 8)))))
  (return 0))

;; Split-half RoPE on [T,H,D]. Each [T,D/2] table is shared by all heads of a token.
(def v256_rope_neox_f32 ((out (ptr f32 mut)) (src (ptr f32)) (cosines (ptr f32)) (sines (ptr f32))
                         (tokens i64) (heads i64) (dim i64)) -> i64
  (if (or (= (call-leaf kv-shape-ok tokens heads dim) 0) (!= (bit-and dim 1) 0)
          (ptr-null? cosines) (ptr-null? sines)) (return -1))
  (let* ((half i64 (shr dim 1)) (bytes i64 (call-leaf kv-bytes (* tokens heads) dim 4))
         (tables i64 (call-leaf kv-bytes tokens half 4)) (addr u64 (ptr-addr out)))
    (if (or (= (call-leaf kv-transform-ok addr (ptr-addr src) bytes) 0)
            (!= (call-leaf v256_kv_check_overlap addr bytes (ptr-addr cosines) tables) 0)
            (!= (call-leaf v256_kv_check_overlap addr bytes (ptr-addr sines) tables) 0)) (return -1))
    (if (= tokens 0) (return 0))
    (let ((i i64 0) (base i64 0) (table i64 0))
      (while (< i tokens)
        (let ((h i64 0))
          (while (< h heads)
            (if (and (>= half 8) (cpu-has-avx2-fma))
              (call-leaf kv-rope256 out src cosines sines base base table half 4)
              (call-leaf kv-rope-scalar out src cosines sines base base table half 4))
            (set! h (+ h 1))
            (set! base (+ base dim))))
        (set! table (+ table half))
        (set! i (+ i 1)))))
  (return 0))

;; All cache bytes must be disjoint from other cache storage and every input span.
(def- kv-cache-ok ((out u64) (bytes i64) (k u64) (v u64) (data i64) (slots u64) (slot-bytes i64)
                   (blocks u64) (block-bytes i64) (c u64) (s u64) (tables i64)) -> i64
  (return (if (and (= (call-leaf v256_kv_check_overlap out bytes k data) 0)
                   (= (call-leaf v256_kv_check_overlap out bytes v data) 0)
                   (= (call-leaf v256_kv_check_overlap out bytes slots slot-bytes) 0)
                   (= (call-leaf v256_kv_check_overlap out bytes blocks block-bytes) 0)
                   (= (call-leaf v256_kv_check_overlap out bytes c tables) 0)
                   (= (call-leaf v256_kv_check_overlap out bytes s tables) 0)) 1 0)))

;; Preflight every referenced logical slot and physical block before either cache is written.
(def- kv-slots-ok ((slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (page i64) (logical i64) (physical i64)) -> i64
  (let ((i i64 0) (limit i64 (* page logical)))
    (while (< i tokens)
      (let ((slot i64 (ptr-load-i64 slots i)))
        (if (u>= slot limit) (return 0))
        (if (u>= (ptr-load-i64 blocks (/ slot page)) physical) (return 0)))
      (set! i (+ i 1)))
    (return 1)))

;; Append in token order. A repeated destination takes the last token, including through aliased block entries.
(def- kv-append-rows ((kc (ptr f32 mut)) (vc (ptr f32 mut)) (k (ptr f32)) (v (ptr f32))
                      (slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (heads i64) (dim i64) (page i64)
                      (cosines (ptr f32)) (sines (ptr f32)) (width i64)) -> i64
  (let ((i i64 0) (row i64 (* heads dim)) (half i64 (shr dim 1)))
    (while (< i tokens)
      (let* ((slot i64 (ptr-load-i64 slots i)) (logical i64 (/ slot page))
             (physical i64 (ptr-load-i64 blocks logical)) (offset i64 (- slot (* logical page)))
             (dst i64 (* (+ (* physical page) offset) row)) (base i64 (* i row)))
        (if (and (>= row 8) (cpu-has-avx2-fma))
          (if (= width 4) (call-leaf kv-copy-f32-256 vc v dst base row) (call-leaf kv-copy-bf16-256 vc v dst base row))
          (call-leaf kv-copy-scalar vc v dst base row width))
        (if (ptr-null? cosines)
          (if (and (>= row 8) (cpu-has-avx2-fma))
            (if (= width 4) (call-leaf kv-copy-f32-256 kc k dst base row)
              (call-leaf kv-copy-bf16-256 kc k dst base row))
            (call-leaf kv-copy-scalar kc k dst base row width))
          (let ((h i64 0))
            (while (< h row)
              (if (and (>= half 8) (cpu-has-avx2-fma))
                (call-leaf kv-rope256 kc k cosines sines (+ dst h) (+ base h) (* i half) half width)
                (call-leaf kv-rope-scalar kc k cosines sines (+ dst h) (+ base h) (* i half) half width))
              (set! h (+ h dim))))))
      (set! i (+ i 1))))
  (return 0))

;; Validate common append arguments; cosine/sine are either both NULL or both live [T,D/2] tables.
(def- kv-append ((ka u64) (va u64) (k (ptr f32)) (v (ptr f32)) (slots (ptr i64)) (blocks (ptr i64))
                 (tokens i64) (heads i64) (dim i64) (page i64) (logical i64) (physical i64)
                 (cosines (ptr f32)) (sines (ptr f32)) (width i64)) -> i64
  (if (or (= (call-leaf kv-shape-ok tokens heads dim) 0) (<= page 0) (> page 1073741824)
          (<= logical 0) (> logical 1073741824) (<= physical 0) (> physical 1073741824)
          (= ka 0) (= va 0) (ptr-null? k) (ptr-null? v) (ptr-null? slots) (ptr-null? blocks)
          (and (ptr-null? cosines) (not (ptr-null? sines)))
          (and (not (ptr-null? cosines)) (or (ptr-null? sines) (!= (bit-and dim 1) 0)))) (return -1))
  (let* ((data i64 (call-leaf kv-bytes (* tokens heads) dim 4))
         (cache i64 (call-leaf kv-bytes (* physical page) (* heads dim) width))
         (tables i64 (if (ptr-null? cosines) 0 (call-leaf kv-bytes tokens (shr dim 1) 4))))
    (if (or (!= (call-leaf v256_kv_check_overlap ka cache va cache) 0)
            (= (call-leaf kv-cache-ok ka cache (ptr-addr k) (ptr-addr v) data (ptr-addr slots) (* tokens 8)
                 (ptr-addr blocks) (* logical 8) (ptr-addr cosines) (ptr-addr sines) tables) 0)
            (= (call-leaf kv-cache-ok va cache (ptr-addr k) (ptr-addr v) data (ptr-addr slots) (* tokens 8)
                 (ptr-addr blocks) (* logical 8) (ptr-addr cosines) (ptr-addr sines) tables) 0)
            (= (call-leaf kv-slots-ok slots blocks tokens page logical physical) 0)) (return -1))
    (if (= tokens 0) (return 0))
    (let-mv ((kc (ptr f32 mut)) (u0 i64)) (call-leaf kv-f32-out ka)
      (let-mv ((vc (ptr f32 mut)) (u1 i64)) (call-leaf kv-f32-out va)
        (return (call-leaf kv-append-rows kc vc k v slots blocks tokens heads dim page cosines sines width))))))

;; Append [T,H,D] K and V into f32 [physical,page,H,D] caches via logical slots and a block table.
;; If the optional tables are present, rotate K during append; V is always copied unchanged.
(def v256_paged_kv_append_f32 ((kc (ptr f32 mut)) (vc (ptr f32 mut)) (k (ptr f32)) (v (ptr f32))
                               (slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (heads i64) (dim i64) (page i64)
                               (logical i64) (physical i64) (cosines (ptr f32)) (sines (ptr f32))) -> i64
  (return (call-leaf kv-append (ptr-addr kc) (ptr-addr vc) k v slots blocks tokens heads dim page
                     logical physical cosines sines 4)))

;; Same paging and optional fused rotation, with one f32-to-BF16 RNE conversion at each cache write.
(def v256_paged_kv_append_bf16 ((kc (ptr u16 mut)) (vc (ptr u16 mut)) (k (ptr f32)) (v (ptr f32))
                                (slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (heads i64) (dim i64) (page i64)
                                (logical i64) (physical i64) (cosines (ptr f32)) (sines (ptr f32))) -> i64
  (return (call-leaf kv-append (ptr-addr kc) (ptr-addr vc) k v slots blocks tokens heads dim page
                     logical physical cosines sines 2)))
