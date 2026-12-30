;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_diffusion.als -- v256 (AVX2 + FMA + F16C) kernels
;;; Freestanding Typed Alien-S: no heap, no libc, no environment access. CPU dispatch
;;; reads the (cpu-has-avx2-fma) flag word set once by v256_diffusion_init from
;;; CPUID/XGETBV (AVX2, FMA, F16C, YMM state). The init probe reads only
;;; CPUID/XGETBV: it does not read, check or change MXCSR, and it does not fall
;;; back to scalar for FTZ/DAZ or a non-nearest rounding mode. The caller must
;;; keep FTZ and DAZ off and rounding to nearest even for the documented IEEE
;;; results; a caller that sets FTZ/DAZ or another rounding mode instead gets
;;; whatever that MXCSR state produces, such as flushed subnormals.
;;; Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_diffusion.als --target x86-64-linux
;;;     -O2 --allow-fp-simd --verify-ir --out-obj simd_v256_diffusion.o
;;; Dispatch: every kernel takes its v256 (cpu-has-avx2-fma) path when the CPU has
;;; AVX2 + FMA + F16C and the work is wide enough (dim >= 16 for modulate/gate,
;;; n >= 16 for flow/cfg); the same entry point runs the scalar path otherwise,
;;; including when ALIEN_NO_AVX2 holds any non-empty value (unified switch: any
;;; non-empty value forces scalar, "" or unset allows AVX2). Small widths route
;;; directly to scalar so no width below 16 loses to the baseline.
;;; The host must call v256_diffusion_init once with off = 1 when ALIEN_NO_AVX2 is
;;; set to any non-empty value, else 0 (or 0 on bare metal), before any kernel.
;;; Until then (cpu-has-avx2-fma) is 0 and kernels run scalar only. The dispatch word
;;; is an 8-byte compiler-owned CPU feature word; this file has no static i64 state
;;; and no atomics.
;;; Lengths count f32 elements; declared capacities must not exceed 4611686018427387903
;;; elements (so byte counts fit below 2^64) and are checked BEFORE byte multiplication
;;; to avoid wrap-to-zero. Only the active spans participate in alias checks. The caller
;;; owns live storage. Pointers need no alignment. No access leaves an operand: v256 has
;;; no masked loads, so tails are scalar loops, and the compiler places
;;; vzeroupper between the last vector FMA and the first scalar tail operation
;;; in every wide leaf (modulate, gate, flow and cfg alike).
;;; Return 0 on success (including empty work) and -1 before any write on bad dimensions,
;;; lengths, NULL, wrapping spans, NaN scalar coefficients or unsafe overlap. All range
;;; and overlap checks run BEFORE any empty early return, so n == 0 with wrapping
;;; declared pointers still returns -1. Exact in-place output is allowed for tensor
;;; inputs and single-token conditioning. Read-only inputs may alias each other.
;;; Non-finite samples take part in IEEE arithmetic. Scalar coefficients (flow a/b/c,
;;; cfg guidance) are tested by integer bits ((bits & 0x7fffffff) > 0x7f800000 means NaN)
;;; and any NaN (quiet or signaling, including real sNaN 0x7F800001) returns -1 with zero
;;; FE_INVALID trap and zero writes; infinite coefficients are honored in IEEE arithmetic.
;;; Refusing NaN coefficients deliberately differs from simd_v512_diffusion,
;;; whose coefficients all take part in IEEE arithmetic, so callers cannot
;;; assume the two kernels agree on a NaN flow coefficient or cfg guidance.
;;; Rounding is not bitwise uniform across lanes or widths, and the tests pin
;;; both forms. Eight-lane interior blocks contract each multiply-add into one
;;; FMA rounding. The 1..7 element tail of a wide call (per dim row for
;;; modulate/gate, at the end for flow/cfg) and every scalar dispatch, which
;;; includes all dim < 16 and n < 16 calls, round the f32 multiply and the f32
;;; add separately instead. One element can therefore land on different f32
;;; bits as an interior lane, as a tail element, and in a shorter scalar call.
;;; Accuracy: the absolute error against an f64 oracle stays O(eps_f32 times
;;; the magnitude of the terms), so a heavily canceling result may still sit
;;; many of its own ULPs from the oracle. Extreme or overflowing inputs may
;;; raise FE_INVALID/FE_OVERFLOW/FE_UNDERFLOW on either path, so callers must
;;; not trap on extreme inputs. All f32 vector constants inside AVX2
;;; loops are built by integer broadcasts (v256-set1-i32 plus v256-cast-i256->f32), so
;;; objdump shows vzeroupper and zero legacy movss/movq inside AVX2 loop bodies (scalar
;;; tails and baseline use SSE by design). Elementwise ops need no f64 repair.

;; Startup probe. The host calls this once with off = 1 when ALIEN_NO_AVX2 holds any
;; non-empty value, else 0, then the kernels dispatch on (cpu-has-avx2-fma).
;; On bare metal pass 0.
(def v256_diffusion_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Returns 1 when the kernels take their AVX2 + FMA + F16C paths, else 0.
(def v256_diffusion_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Compare unsigned half-open byte ranges without adding addresses. Empty ranges never overlap; -1 means a
;; non-empty range cannot be represented (its last byte would wrap). An end one past UINT64_MAX is valid.
(def v256_diffusion_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u> (- an 1) (bit-not a)))
          (and (!= bn 0) (u> (- bn 1) (bit-not b))))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Canonical coefficient bits: any NaN (quiet or signaling) becomes 0x7fc00000 by integer test.
;; NaN coefficients are rejected before dispatch, so this is defense in depth for allowed
;; finite and infinite inputs (identity on them) while keeping integer broadcasts.
(def- v256d-canon-bits ((x f32)) -> i64
  (let ((b i64 (bit-and (f32->bits x) 4294967295)))
    (if (> (bit-and b 2147483647) 2139095040) (return 2143289344))
    (return b)))

;; Returns 1 when x is a NaN (quiet or signaling) by integer-bit test, else 0.
;; Uses only integer ops so a real sNaN never raises FE_INVALID. Infinities are not NaN.
(def- v256d-is-nan ((x f32)) -> i64
  (let ((a i64 (bit-and (f32->bits x) 2147483647)))
    (return (if (> a 2139095040) 1 0))))

;; Returns 1 when a declared element count can be scaled to bytes below 2^64, else 0.
;; Must be checked BEFORE any (* len 4) so huge capacities cannot wrap to zero bytes.
;; 4611686018427387903 * 4 = 2^64 - 4 fits; 4611686018427387904 * 4 wraps to 0.
(def- v256d-len-ok ((n i64)) -> i64
  (return (if (u> n 4611686018427387903) 0 1)))

;; Check the required byte ranges before allowing exact, equal-span in-place operation.
(def- v256d-alias-ok ((out u64) (on i64) (in u64) (n i64) (exact i64)) -> i64
  (let ((overlap i64 (call-leaf v256_diffusion_check_overlap out (* on 4) in (* n 4))))
    (return (if (or (= overlap 0) (and (= overlap 1) (= exact 1) (= out in) (= on n))) 1 0))))

;; Return the tensor element count, capped so every byte offset fits in signed i64, or -1 for a bad shape.
(def- v256d-elements ((batch i64) (tokens i64) (dim i64)) -> i64
  (if (or (u> batch 1073741824) (u> tokens 1073741824) (u> dim 1073741824)) (return -1))
  (let* ((rows i64 (* batch tokens)) (n i64 (* rows dim)))
    (if (or (!= (umulh rows dim) 0) (u> n 0x1fffffffffffffff)) (return -1))
    (return n)))

;; Returns 1 if [a, a + len) wraps past 2^64, else 0. Empty spans never wrap.
(def- v256d-span-wraps ((a u64) (len u64)) -> i64
  (if (= len 0) (return 0))
  (return (if (u< (+ a (- len 1)) a) 1 0)))

;; Apply AdaLN-Zero modulation over contiguous [batch, tokens, dim] tensors with [batch, dim] scale and shift.
(def v256_adaln_modulate_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                              (x (ptr f32)) (xlen i64) (scale (ptr f32)) (slen i64) (shift (ptr f32)) (hlen i64)) -> i64
  (let* ((n i64 (call-leaf v256d-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
    (if (or (< n 0) (ptr-null? out) (ptr-null? x) (ptr-null? scale) (ptr-null? shift)
            (< olen n) (< xlen n) (< slen bd) (< hlen bd))
      (return -1))
    (if (or (= (call-leaf v256d-len-ok olen) 0) (= (call-leaf v256d-len-ok xlen) 0)
            (= (call-leaf v256d-len-ok slen) 0) (= (call-leaf v256d-len-ok hlen) 0))
      (return -1))
    (if (or (= (call-leaf v256d-span-wraps (ptr-addr out) (* olen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr x) (* xlen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr scale) (* slen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr shift) (* hlen 4)) 1))
      (return -1))
    (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
      (if (or (= (call-leaf v256d-alias-ok dst n (ptr-addr x) n 1) 0)
              (= (call-leaf v256d-alias-ok dst n (ptr-addr scale) bd exact) 0)
              (= (call-leaf v256d-alias-ok dst n (ptr-addr shift) bd exact) 0))
        (return -1)))
    (if (= n 0) (return 0))
    (if (and (cpu-has-avx2-fma) (>= dim 16))
      (return (call-leaf v256d-mod-wide tokens dim n out x scale shift)))
    (return (call-leaf v256d-mod-base tokens dim n out x scale shift))))

;; Broadcast each conditioning row over its tokens, never reading across a dim tail.
;; The vector blocks for every row run first and the scalar row tails follow, so no
;; 256-bit value stays live across a tail and vzeroupper precedes the scalar code.
(def- v256d-mod-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
                      (scale (ptr f32)) (shift (ptr f32))) -> i64
  (attrs avx2-fma)
  (let ((one f32x8 (v256-cast-i256->f32 (v256-set1-i32 1065353216)))
        (full i64 (bit-and dim -8)) (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d full)
              (let* ((j i64 (+ row d)) (k i64 (+ cond-base d))
                     (s f32x8 (v256-add-f32 one (v256-loadu-f32 scale k))))
                (v256-storeu-f32 out j (v256-fmadd-f32 (v256-loadu-f32 x j) s (v256-loadu-f32 shift k))))
              (set! d (+ d 8))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (if (< full dim)
      (let ((tbase i64 0) (tcond i64 0))
        (while (< tbase n)
          (let ((row i64 tbase) (end i64 (+ tbase stride)))
            (while (< row end)
              (let ((u i64 full))
                (while (< u dim)
                  (let ((j i64 (+ row u)) (k i64 (+ tcond u)))
                    (ptr-put-f32! out j (f32+ (f32* (ptr-load-f32 x j) (f32+ 1.0 (ptr-load-f32 scale k)))
                                              (ptr-load-f32 shift k))))
                  (set! u (+ u 1))))
              (set! row (+ row dim))))
          (set! tbase (+ tbase stride))
          (set! tcond (+ tcond dim)))))
    (return 0)))

;; Baseline modulation is valid even on CPUs with no AVX instructions.
(def- v256d-mod-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
                      (scale (ptr f32)) (shift (ptr f32))) -> i64
  (let ((stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d dim)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (ptr-put-f32! out j (f32+ (f32* (ptr-load-f32 x j) (f32+ 1.0 (ptr-load-f32 scale k)))
                                          (ptr-load-f32 shift k))))
              (set! d (+ d 1))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Combine gated activations and their residual in one pass, with gate broadcast over tokens only.
(def v256_adaln_gate_residual_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                                   (res (ptr f32)) (rlen i64) (x (ptr f32)) (xlen i64)
                                   (gate (ptr f32)) (glen i64)) -> i64
  (let* ((n i64 (call-leaf v256d-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
    (if (or (< n 0) (ptr-null? out) (ptr-null? res) (ptr-null? x) (ptr-null? gate)
            (< olen n) (< rlen n) (< xlen n) (< glen bd))
      (return -1))
    (if (or (= (call-leaf v256d-len-ok olen) 0) (= (call-leaf v256d-len-ok rlen) 0)
            (= (call-leaf v256d-len-ok xlen) 0) (= (call-leaf v256d-len-ok glen) 0))
      (return -1))
    (if (or (= (call-leaf v256d-span-wraps (ptr-addr out) (* olen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr res) (* rlen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr x) (* xlen 4)) 1)
            (= (call-leaf v256d-span-wraps (ptr-addr gate) (* glen 4)) 1))
      (return -1))
    (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
      (if (or (= (call-leaf v256d-alias-ok dst n (ptr-addr res) n 1) 0)
              (= (call-leaf v256d-alias-ok dst n (ptr-addr x) n 1) 0)
              (= (call-leaf v256d-alias-ok dst n (ptr-addr gate) bd exact) 0))
        (return -1)))
    (if (= n 0) (return 0))
    (if (and (cpu-has-avx2-fma) (>= dim 16))
      (return (call-leaf v256d-gate-wide tokens dim n out res x gate)))
    (return (call-leaf v256d-gate-base tokens dim n out res x gate))))

;; Gate full vectors and a scalar tail per token.
(def- v256d-gate-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
                       (x (ptr f32)) (gate (ptr f32))) -> i64
  (attrs avx2-fma)
  (let ((full i64 (bit-and dim -8)) (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d full)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (v256-storeu-f32 out j
                  (v256-fmadd-f32 (v256-loadu-f32 gate k) (v256-loadu-f32 x j) (v256-loadu-f32 res j))))
              (set! d (+ d 8)))
            (let ((u i64 full))
              (while (< u dim)
                (let ((j i64 (+ row u)) (k i64 (+ cond-base u)))
                  (ptr-put-f32! out j (f32+ (ptr-load-f32 res j)
                                            (f32* (ptr-load-f32 gate k) (ptr-load-f32 x j)))))
                (set! u (+ u 1)))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Baseline residual gating uses only scalar f32.
(def- v256d-gate-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
                       (x (ptr f32)) (gate (ptr f32))) -> i64
  (let ((stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d dim)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (ptr-put-f32! out j (f32+ (ptr-load-f32 res j)
                                          (f32* (ptr-load-f32 gate k) (ptr-load-f32 x j)))))
              (set! d (+ d 1))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Compute a * x + b * v + c * eps over n contiguous elements; coefficients are C-ABI floats.
;; Any NaN coefficient (quiet or signaling) returns -1 before any write; infinities flow in IEEE.
(def v256_flow_euler_step_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (x (ptr f32)) (xlen i64)
                               (v (ptr f32)) (vlen i64) (eps (ptr f32)) (elen i64)
                               (a f32) (b f32) (c f32)) -> i64
  (if (or (u> n 1073741824) (ptr-null? out) (ptr-null? x) (ptr-null? v) (ptr-null? eps)
          (< olen n) (< xlen n) (< vlen n) (< elen n))
    (return -1))
  (if (or (= (call-leaf v256d-len-ok olen) 0) (= (call-leaf v256d-len-ok xlen) 0)
          (= (call-leaf v256d-len-ok vlen) 0) (= (call-leaf v256d-len-ok elen) 0))
    (return -1))
  (if (or (= (call-leaf v256d-span-wraps (ptr-addr out) (* olen 4)) 1)
          (= (call-leaf v256d-span-wraps (ptr-addr x) (* xlen 4)) 1)
          (= (call-leaf v256d-span-wraps (ptr-addr v) (* vlen 4)) 1)
          (= (call-leaf v256d-span-wraps (ptr-addr eps) (* elen 4)) 1))
    (return -1))
  (let ((dst u64 (ptr-addr out)))
    (if (or (= (call-leaf v256d-alias-ok dst n (ptr-addr x) n 1) 0)
            (= (call-leaf v256d-alias-ok dst n (ptr-addr v) n 1) 0)
            (= (call-leaf v256d-alias-ok dst n (ptr-addr eps) n 1) 0))
      (return -1)))
  (if (or (= (call-leaf v256d-is-nan a) 1)
          (= (call-leaf v256d-is-nan b) 1)
          (= (call-leaf v256d-is-nan c) 1))
    (return -1))
  (if (= n 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 16))
    (return (call-leaf v256d-flow-wide n out x v eps a b c)))
  (return (call-leaf v256d-flow-base n out x v eps a b c)))

;; Broadcast canonicalized coefficient bits by integer broadcast.
(def- v256d-flow-wide ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                       (a f32) (b f32) (c f32)) -> i64
  (attrs avx2-fma)
  (let ((va f32x8 (v256-cast-i256->f32 (v256-set1-i32 (call-leaf v256d-canon-bits a))))
        (vb f32x8 (v256-cast-i256->f32 (v256-set1-i32 (call-leaf v256d-canon-bits b))))
        (vc f32x8 (v256-cast-i256->f32 (v256-set1-i32 (call-leaf v256d-canon-bits c))))
        (i i64 0) (full i64 (bit-and n -8)))
    (while (< i full)
      (let* ((ax f32x8 (v256-mul-f32 va (v256-loadu-f32 x i)))
             (sum f32x8 (v256-fmadd-f32 vb (v256-loadu-f32 v i) ax)))
        (v256-storeu-f32 out i (v256-fmadd-f32 vc (v256-loadu-f32 eps i) sum)))
      (set! i (+ i 8)))
    (let ((u i64 full))
      (while (< u n)
        (ptr-put-f32! out u (f32+ (f32+ (f32* (bits->f32 (call-leaf v256d-canon-bits a)) (ptr-load-f32 x u))
                                          (f32* (bits->f32 (call-leaf v256d-canon-bits b)) (ptr-load-f32 v u)))
                                  (f32* (bits->f32 (call-leaf v256d-canon-bits c)) (ptr-load-f32 eps u))))
        (set! u (+ u 1))))
    (return 0)))

;; Baseline Euler step preserves the order of operations without contracting multiply-adds.
(def- v256d-flow-base ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                       (a f32) (b f32) (c f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! out i (f32+ (f32+ (f32* a (ptr-load-f32 x i)) (f32* b (ptr-load-f32 v i)))
                                (f32* c (ptr-load-f32 eps i))))
      (set! i (+ i 1)))
    (return 0)))

;; Compute uncond + guidance * (cond - uncond) over contiguous tensors.
;; A NaN guidance (quiet or signaling) returns -1 before any write; infinite guidance flows in IEEE.
(def v256_cfg_guidance_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (uc (ptr f32)) (ulen i64)
                            (co (ptr f32)) (clen i64) (guidance f32)) -> i64
  (if (or (u> n 1073741824) (ptr-null? out) (ptr-null? uc) (ptr-null? co)
          (< olen n) (< ulen n) (< clen n))
    (return -1))
  (if (or (= (call-leaf v256d-len-ok olen) 0) (= (call-leaf v256d-len-ok ulen) 0)
          (= (call-leaf v256d-len-ok clen) 0))
    (return -1))
  (if (or (= (call-leaf v256d-span-wraps (ptr-addr out) (* olen 4)) 1)
          (= (call-leaf v256d-span-wraps (ptr-addr uc) (* ulen 4)) 1)
          (= (call-leaf v256d-span-wraps (ptr-addr co) (* clen 4)) 1))
    (return -1))
  (let ((dst u64 (ptr-addr out)))
    (if (or (= (call-leaf v256d-alias-ok dst n (ptr-addr uc) n 1) 0)
            (= (call-leaf v256d-alias-ok dst n (ptr-addr co) n 1) 0))
      (return -1)))
  (if (= (call-leaf v256d-is-nan guidance) 1) (return -1))
  (if (= n 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 16))
    (return (call-leaf v256d-cfg-wide n out uc co guidance)))
  (return (call-leaf v256d-cfg-base n out uc co guidance)))

;; Blend full vectors and a scalar tail.
(def- v256d-cfg-wide ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
  (attrs avx2-fma)
  (let ((g f32x8 (v256-cast-i256->f32 (v256-set1-i32 (call-leaf v256d-canon-bits guidance))))
        (i i64 0) (full i64 (bit-and n -8)))
    (while (< i full)
      (let* ((u f32x8 (v256-loadu-f32 uc i)) (d f32x8 (v256-sub-f32 (v256-loadu-f32 co i) u)))
        (v256-storeu-f32 out i (v256-fmadd-f32 g d u)))
      (set! i (+ i 8)))
    (let ((u i64 full))
      (while (< u n)
        (ptr-put-f32! out u (f32+ (ptr-load-f32 uc u)
                                  (f32* (bits->f32 (call-leaf v256d-canon-bits guidance))
                                        (f32- (ptr-load-f32 co u) (ptr-load-f32 uc u)))))
        (set! u (+ u 1))))
    (return 0)))

;; Baseline guidance uses only scalar f32.
(def- v256d-cfg-base ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! out i (f32+ (ptr-load-f32 uc i)
                                (f32* guidance (f32- (ptr-load-f32 co i) (ptr-load-f32 uc i)))))
      (set! i (+ i 1)))
    (return 0)))
