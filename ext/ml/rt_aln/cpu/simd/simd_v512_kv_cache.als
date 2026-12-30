;;; x86-64 ELF, --allow-fp-simd. Caller-owned, contiguous arrays; no heap or libc.
;;; A status of -1 means invalid arguments and no writes. A valid empty batch returns 0.
;;; Callers supply live spans of the implied sizes and keep inputs and tables stable for the call.
;;; RMSNorm and RoPE allow exact in-place operation, not partial overlap.

;; A span may end at the top of the address space, but may not wrap around it.
(def- kv-span-ok ((base u64) (bytes i64)) -> i64
  (return (if (and (>= bytes 0) (or (= bytes 0) (and (!= base 0) (u<= (- bytes 1) (bit-not base))))) 1 0)))

;; Unsigned half-open byte ranges: 1 for overlap, 0 for disjoint, -1 for an invalid span.
(def v512_kv_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (= (call-leaf kv-span-ok a an) 0) (= (call-leaf kv-span-ok b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Exposes the same CPU and environment check used by the dispatchers.
(def v512_kv_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Multiply previously checked nonnegative dimensions without overflowing a signed byte count.
(def- kv-bytes ((rows i64) (cols i64) (width i64)) -> i64
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (> rows (/ (/ 9223372036854775807 width) cols)) (return -1))
  (return (* (* rows cols) width)))

;; T may be empty; a head must have at least one lane.
(def- kv-shape-ok ((tokens i64) (heads i64) (dim i64)) -> i64
  (return (if (or (u> tokens 1073741824) (<= heads 0) (> heads 1073741824) (<= dim 0) (> dim 1073741824)) 0 1)))

;; Allow either exactly equal bases or byte-disjoint data arrays.
(def- kv-transform-ok ((out u64) (src u64) (bytes i64)) -> i64
  (if (or (= out 0) (= src 0)) (return 0))
  (if (= out src) (return (call-leaf kv-span-ok out bytes)))
  (return (if (= (call-leaf v512_kv_check_overlap out bytes src bytes) 0) 1 0)))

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
(def- kv-rms-range512 ((src (ptr f32)) (base i64) (end i64)) -> i64 (attrs avx512)
  (let ((i i64 base) (ok i32x16 (v512-set1-i32 0x80000000))
        (abs-mask i32x16 (v512-set1-i32 0x7fffffff)) (one i32x16 (v512-set1-i32 1))
        (lo-minus-one i32x16 (v512-set1-i32 0x21ffffff)) (hi i32x16 (v512-set1-i32 0x5d000000)))
    (while (< i end)
      (let* ((off i64 (if (<= (+ i 16) end) i (- end 16)))
             (bits i32x16 (v512-cast-f32->i512 (v512-loadu-f32 src off)))
             (mag i32x16 (v512-and-i512 bits abs-mask))
             (zero i32x16 (v512-sub-i32 mag one))
             (not-tiny i32x16 (v512-sub-i32 lo-minus-one mag))
             (not-big i32x16 (v512-sub-i32 mag hi)))
        ;; Only the sign bit matters: (zero or not tiny) and not big.
        (set! ok (v512-and-i512 ok (v512-and-i512 (v512-or-i512 zero not-tiny) not-big))))
      (set! i (+ i 16)))
    ;; The accumulator retains only sign bits. Reduce safe lanes as -1.0, unsafe as +1.0.
    (let ((marks f32x16 (v512-cast-i512->f32 (v512-or-i512 ok (v512-set1-i32 0x3f800000)))))
      (return (f32-lt (v512-reduce-max-f32 marks) 0.0)))))

;; Reduce blocks of at most 256 values and accumulate block sums in f64 to bound error for large heads.
(def- kv-rms-sumsq512 ((src (ptr f32)) (base i64) (end i64)) -> f64 (attrs avx512)
  (let ((i i64 base) (sum f64 0.0))
    (while (< i end)
      (let ((stop i64 (if (< (+ i 256) end) (+ i 256) end)) (acc f32x16 (v512-setzero-f32)))
        (while (<= (+ i 16) stop)
          (let ((x f32x16 (v512-loadu-f32 src i)))
            (set! acc (v512-fmadd-f32 x x acc)))
          (set! i (+ i 16)))
        (if (< i stop)
          (let* ((mask i64 (- (shl 1 (- stop i)) 1)) (x f32x16 (v512-maskz-loadu-f32 mask src i)))
            (set! acc (v512-fmadd-f32 x x acc))
            (set! i stop)))
        (set! sum (f64+ sum (f32->f64 (v512-reduce-add-f32 acc))))))
    (return sum)))

;; Normalize only after the prescan. The scale bounds keep every admitted product normal and finite.
(def- kv-rms-head512 ((out (ptr f32 mut)) (src (ptr f32)) (base i64) (dim i64) (eps f64)) -> i64 (attrs avx512)
  (let ((end i64 (+ base dim)))
    (if (= (call-leaf kv-rms-range512 src base end) 0)
      (return (call-leaf kv-rms-head-scalar out src base dim eps)))
    (let* ((sum f64 (call-leaf kv-rms-sumsq512 src base end))
           (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 dim)) eps)))))
      (if (or (= (f64-lt sum 1e-24) 1) (= (f64-lt r 1e-19) 1) (= (f64-gt r 1e19) 1))
        (return (call-leaf kv-rms-head-scalar out src base dim eps)))
      (let ((scale f32x16 (v512-set1-f32 (f64->f32 r))) (i i64 base))
        (while (<= (+ i 16) end)
          (v512-storeu-f32! out i (v512-mul-f32 (v512-loadu-f32 src i) scale))
          (set! i (+ i 16)))
        (if (< i end)
          (let ((mask i64 (- (shl 1 (- end i)) 1)))
            (v512-mask-storeu-f32! mask out i (v512-mul-f32 (v512-maskz-loadu-f32 mask src i) scale)))))))
  (return 0))

;; Read each head's statistics before overwriting it.
(def- kv-rms512 ((out (ptr f32 mut)) (src (ptr f32)) (count i64) (dim i64) (eps f64)) -> i64 (attrs avx512)
  (let ((base i64 0) (limit i64 (* count dim)))
    (while (< base limit)
      (call-leaf kv-rms-head512 out src base dim eps)
      (set! base (+ base dim))))
  (return 0))

;; Unit-weight per-head RMSNorm on [T,H,D]. Screen epsilon by bits so non-positive, infinite, NaN and subnormal
;; values return -1 without raising FE_INVALID on signaling NaN. Only normal finite positive f64 is accepted
;; (0x0010000000000000 <= ebits < 0x7ff0000000000000); subnormal and zero eps are refused so the kernel is immune
;; to DAZ/FTZ flushing of tiny epsilon to zero under live FP traps.
(def v512_qk_rmsnorm_f32 ((out (ptr f32 mut)) (src (ptr f32)) (tokens i64) (heads i64) (dim i64) (eps f64)) -> i64
  (let ((ebits u64 (f64->bits eps)))
    (if (or (= (call-leaf kv-shape-ok tokens heads dim) 0)
            (u< ebits 0x0010000000000000) (u>= ebits 0x7ff0000000000000))
      (return -1)))
  (let* ((count i64 (* tokens heads)) (bytes i64 (call-leaf kv-bytes count dim 4)))
    (if (= (call-leaf kv-transform-ok (ptr-addr out) (ptr-addr src) bytes) 0) (return -1))
    (if (= tokens 0) (return 0))
    (if (and (>= dim 16) (cpu-has-avx512)) (return (call-leaf kv-rms512 out src count dim eps)))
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

;; Float copy uses full-width loads/stores, then a masked tail at the exact row boundary.
(def- kv-copy-f32-512 ((out (ptr f32 mut)) (src (ptr f32)) (dst i64) (base i64) (n i64)) -> i64 (attrs avx512)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! out (+ dst i) (v512-loadu-f32 src (+ base i)))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((mask i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! mask out (+ dst i) (v512-maskz-loadu-f32 mask src (+ base i)))))
    (return 0)))

;; v512 has no lane-width narrowing. Stage 16 floats at a time and pack only live lanes.
(def- kv-copy-bf16-512 ((out (ptr f32 mut)) (src (ptr f32)) (dst i64) (base i64) (n i64)) -> i64 (attrs avx512)
  (local-buf tmp 64)
  (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
    (let ((i i64 0))
      (while (< i n)
        (let* ((left i64 (- n i)) (lanes i64 (if (< left 16) left 16)) (mask i64 (- (shl 1 lanes) 1)))
          (v512-storeu-i512! tmp 0 (v512-cast-f32->i512 (v512-maskz-loadu-f32 mask src (+ base i))))
          (let ((j i64 0) (o i64 (+ dst i)))
            (while (< (+ j 1) lanes)
              (let ((x i64 (call-leaf kv-rne2 (load-u64 tmp (shl j 2)))))
                (ptr-put-u16! bf (+ o j) (bit-and (shr x 16) 65535))
                (ptr-put-u16! bf (+ (+ o j) 1) (shr x 48)))
              (set! j (+ j 2)))
            (if (< j lanes)
              (ptr-put-u16! bf (+ o j) (call-leaf kv-rne (load-u32 tmp (shl j 2))))))
          (set! i (+ i 16))))))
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

;; Mask all four inputs, not just the stored results: inactive 0 * Inf must not raise invalid.
(def- kv-rope512 ((out (ptr f32 mut)) (src (ptr f32)) (cosines (ptr f32)) (sines (ptr f32))
                  (dst i64) (base i64) (table i64) (half i64) (width i64)) -> i64 (attrs avx512)
  (local-buf tmp0 64)
  (local-buf tmp1 64)
  (let-mv ((bf (ptr u16 mut)) (unused i64)) (call-leaf kv-bf16-out (ptr-addr out))
    (let ((i i64 0))
      (while (< i half)
        (let* ((left i64 (- half i)) (lanes i64 (if (< left 16) left 16)) (mask i64 (- (shl 1 lanes) 1))
               (o0 i64 (+ dst i)) (o1 i64 (+ o0 half)))
          (let* ((a f32x16 (v512-maskz-loadu-f32 mask src (+ base i)))
                 (b f32x16 (v512-maskz-loadu-f32 mask src (+ (+ base half) i)))
                 (c f32x16 (v512-maskz-loadu-f32 mask cosines (+ table i)))
                 (s f32x16 (v512-maskz-loadu-f32 mask sines (+ table i)))
                 (lo f32x16 (v512-sub-f32 (v512-mul-f32 a c) (v512-mul-f32 b s)))
                 (hi f32x16 (v512-add-f32 (v512-mul-f32 b c) (v512-mul-f32 a s))))
            (if (= width 4)
              (progn (v512-mask-storeu-f32! mask out o0 lo) (v512-mask-storeu-f32! mask out o1 hi))
              (progn (v512-storeu-i512! tmp0 0 (v512-cast-f32->i512 lo))
                     (v512-storeu-i512! tmp1 0 (v512-cast-f32->i512 hi)))))
          (if (= width 2)
            (let ((j i64 0))
              (while (< (+ j 1) lanes)
                (let ((x i64 (call-leaf kv-rne2 (load-u64 tmp0 (shl j 2))))
                      (y i64 (call-leaf kv-rne2 (load-u64 tmp1 (shl j 2)))))
                  (ptr-put-u16! bf (+ o0 j) (bit-and (shr x 16) 65535))
                  (ptr-put-u16! bf (+ (+ o0 j) 1) (shr x 48))
                  (ptr-put-u16! bf (+ o1 j) (bit-and (shr y 16) 65535))
                  (ptr-put-u16! bf (+ (+ o1 j) 1) (shr y 48)))
                (set! j (+ j 2)))
              (if (< j lanes)
                (progn (ptr-put-u16! bf (+ o0 j) (call-leaf kv-rne (load-u32 tmp0 (shl j 2))))
                       (ptr-put-u16! bf (+ o1 j) (call-leaf kv-rne (load-u32 tmp1 (shl j 2)))))))))
        (set! i (+ i 16)))))
  (return 0))

;; Split-half RoPE on [T,H,D]. Each [T,D/2] table is shared by all heads of a token.
(def v512_rope_neox_f32 ((out (ptr f32 mut)) (src (ptr f32)) (cosines (ptr f32)) (sines (ptr f32))
                         (tokens i64) (heads i64) (dim i64)) -> i64
  (if (or (= (call-leaf kv-shape-ok tokens heads dim) 0) (!= (bit-and dim 1) 0)
          (ptr-null? cosines) (ptr-null? sines)) (return -1))
  (let* ((half i64 (shr dim 1)) (bytes i64 (call-leaf kv-bytes (* tokens heads) dim 4))
         (tables i64 (call-leaf kv-bytes tokens half 4)) (addr u64 (ptr-addr out)))
    (if (or (= (call-leaf kv-transform-ok addr (ptr-addr src) bytes) 0)
            (!= (call-leaf v512_kv_check_overlap addr bytes (ptr-addr cosines) tables) 0)
            (!= (call-leaf v512_kv_check_overlap addr bytes (ptr-addr sines) tables) 0)) (return -1))
    (if (= tokens 0) (return 0))
    (let ((i i64 0) (base i64 0) (table i64 0))
      (while (< i tokens)
        (let ((h i64 0))
          (while (< h heads)
            (if (and (>= half 16) (cpu-has-avx512))
              (call-leaf kv-rope512 out src cosines sines base base table half 4)
              (call-leaf kv-rope-scalar out src cosines sines base base table half 4))
            (set! h (+ h 1))
            (set! base (+ base dim))))
        (set! table (+ table half))
        (set! i (+ i 1)))))
  (return 0))

;; All cache bytes must be disjoint from other cache storage and every input span.
(def- kv-cache-ok ((out u64) (bytes i64) (k u64) (v u64) (data i64) (slots u64) (slot-bytes i64)
                   (blocks u64) (block-bytes i64) (c u64) (s u64) (tables i64)) -> i64
  (return (if (and (= (call-leaf v512_kv_check_overlap out bytes k data) 0)
                   (= (call-leaf v512_kv_check_overlap out bytes v data) 0)
                   (= (call-leaf v512_kv_check_overlap out bytes slots slot-bytes) 0)
                   (= (call-leaf v512_kv_check_overlap out bytes blocks block-bytes) 0)
                   (= (call-leaf v512_kv_check_overlap out bytes c tables) 0)
                   (= (call-leaf v512_kv_check_overlap out bytes s tables) 0)) 1 0)))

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
        (if (and (>= row 16) (cpu-has-avx512))
          (if (= width 4) (call-leaf kv-copy-f32-512 vc v dst base row) (call-leaf kv-copy-bf16-512 vc v dst base row))
          (call-leaf kv-copy-scalar vc v dst base row width))
        (if (ptr-null? cosines)
          (if (and (>= row 16) (cpu-has-avx512))
            (if (= width 4) (call-leaf kv-copy-f32-512 kc k dst base row) (call-leaf kv-copy-bf16-512 kc k dst base row))
            (call-leaf kv-copy-scalar kc k dst base row width))
          (let ((h i64 0))
            (while (< h row)
              (if (and (>= half 16) (cpu-has-avx512))
                (call-leaf kv-rope512 kc k cosines sines (+ dst h) (+ base h) (* i half) half width)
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
    (if (or (!= (call-leaf v512_kv_check_overlap ka cache va cache) 0)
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
(def v512_paged_kv_append_f32 ((kc (ptr f32 mut)) (vc (ptr f32 mut)) (k (ptr f32)) (v (ptr f32))
                               (slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (heads i64) (dim i64) (page i64)
                               (logical i64) (physical i64) (cosines (ptr f32)) (sines (ptr f32))) -> i64
  (return (call-leaf kv-append (ptr-addr kc) (ptr-addr vc) k v slots blocks tokens heads dim page logical physical cosines sines 4)))

;; Same paging and optional fused rotation, with one f32-to-BF16 RNE conversion at each cache write.
(def v512_paged_kv_append_bf16 ((kc (ptr u16 mut)) (vc (ptr u16 mut)) (k (ptr f32)) (v (ptr f32))
                                (slots (ptr i64)) (blocks (ptr i64)) (tokens i64) (heads i64) (dim i64) (page i64)
                                (logical i64) (physical i64) (cosines (ptr f32)) (sines (ptr f32))) -> i64
  (return (call-leaf kv-append (ptr-addr kc) (ptr-addr vc) k v slots blocks tokens heads dim page logical physical cosines sines 2)))
