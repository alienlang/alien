;;; Freestanding x86-64 diffusion kernels. Compile with --allow-fp-simd and --verify-ir.
;;; Lengths count f32 elements; declared capacities must fit without wrapping * 4 or base + bytes, and only the
;;; active spans participate in alias checks. The caller owns live storage.
;;; Return 0 on success (including empty work) and -1 before any write on bad dimensions, lengths, NULL, wrapping
;;; spans or unsafe overlap. Exact in-place output is allowed for tensor inputs and single-token conditioning.
;;; Read-only inputs may alias each other. Non-finite samples and coefficients take part in IEEE arithmetic.
;;; The AVX-512 path contracts multiply-adds; the baseline uses separate f32 operations on pre-AVX-512 CPUs.
;;; The CPU probe caches its first result. On Linux only, its optional weak environ reference enables the override.

;; Compare unsigned half-open byte ranges without adding addresses. Empty ranges never overlap; -1 means a
;; non-empty range cannot be represented (its last byte would wrap). An end one past UINT64_MAX is valid.
(def v512_diffusion_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u> (- an 1) (bit-not a)))
          (and (!= bn 0) (u> (- bn 1) (bit-not b))))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Reject negative, >= 2^62, or address-wrapping declared f32 capacities before multiplying by 4.
(def- diffusion-cap-ok ((base u64) (len i64)) -> i64
  (if (u> len 4611686018427387903) (return 0))
  (if (and (!= len 0) (u> (- (* len 4) 1) (bit-not base))) (return 0))
  (return 1))

;; Check the required byte ranges before allowing exact, equal-span in-place operation.
(def- diffusion-alias-ok ((out u64) (on i64) (in u64) (n i64) (exact i64)) -> i64
  (let ((overlap i64 (call-leaf v512_diffusion_check_overlap out (* on 4) in (* n 4))))
    (return (if (or (= overlap 0) (and (= overlap 1) (= exact 1) (= out in) (= on n))) 1 0))))

;; Return the tensor element count, capped so every byte offset fits in signed i64, or -1 for a bad shape.
(def- diffusion-elements ((batch i64) (tokens i64) (dim i64)) -> i64
  (if (or (u> batch 1073741824) (u> tokens 1073741824) (u> dim 1073741824)) (return -1))
  (let* ((rows i64 (* batch tokens)) (n i64 (* rows dim)))
    (if (or (!= (umulh rows dim) 0) (u> n 0x1fffffffffffffff)) (return -1))
    (return n)))

;; Apply AdaLN-Zero modulation over contiguous [batch, tokens, dim] tensors with [batch, dim] scale and shift.
(def v512_adaln_modulate_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                              (x (ptr f32)) (xlen i64) (scale (ptr f32)) (slen i64) (shift (ptr f32)) (hlen i64)) -> i64
  (let* ((n i64 (call-leaf diffusion-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
    (if (or (< n 0) (ptr-null? out) (ptr-null? x) (ptr-null? scale) (ptr-null? shift)
            (< olen n) (< xlen n) (< slen bd) (< hlen bd)
            (= (call-leaf diffusion-cap-ok (ptr-addr out) olen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr x) xlen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr scale) slen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr shift) hlen) 0))
      (return -1))
    (if (= n 0) (return 0))
    (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
      (if (or (= (call-leaf diffusion-alias-ok dst n (ptr-addr x) n 1) 0)
              (= (call-leaf diffusion-alias-ok dst n (ptr-addr scale) bd exact) 0)
              (= (call-leaf diffusion-alias-ok dst n (ptr-addr shift) bd exact) 0))
        (return -1)))
    (if (cpu-has-avx512) (return (call-leaf diffusion-mod-wide tokens dim n out x scale shift)))
    (return (call-leaf diffusion-mod-base tokens dim n out x scale shift))))

;; Broadcast each conditioning row over its tokens, never reading across a dim tail.
(def- diffusion-mod-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
                          (scale (ptr f32)) (shift (ptr f32))) -> i64
  (attrs avx512)
  (let ((one f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000)))
        (full i64 (bit-and dim -16)) (mask i64 (- (shl 1 (bit-and dim 15)) 1))
        (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d full)
              (let* ((j i64 (+ row d)) (k i64 (+ cond-base d))
                     (s f32x16 (v512-add-f32 one (v512-loadu-f32 scale k))))
                (v512-storeu-f32! out j (v512-fmadd-f32 (v512-loadu-f32 x j) s (v512-loadu-f32 shift k))))
              (set! d (+ d 16)))
            (if (!= mask 0)
              (let* ((j i64 (+ row full)) (k i64 (+ cond-base full))
                     (s f32x16 (v512-add-f32 one (v512-maskz-loadu-f32 mask scale k))))
                ;; Inactive lanes evaluate 0 * 1 + 0.
                (v512-mask-storeu-f32! mask out j
                  (v512-fmadd-f32 (v512-maskz-loadu-f32 mask x j) s (v512-maskz-loadu-f32 mask shift k))))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Baseline modulation is valid even on CPUs with no AVX instructions.
(def- diffusion-mod-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
                          (scale (ptr f32)) (shift (ptr f32))) -> i64
  (let ((stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d dim)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (ptr-put-f32! out j (f32+ (f32* (load-f32 x j) (f32+ 1.0 (load-f32 scale k)))
                                          (load-f32 shift k))))
              (set! d (+ d 1))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Combine gated activations and their residual in one pass, with gate broadcast over tokens only.
(def v512_adaln_gate_residual_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                                   (res (ptr f32)) (rlen i64) (x (ptr f32)) (xlen i64)
                                   (gate (ptr f32)) (glen i64)) -> i64
  (let* ((n i64 (call-leaf diffusion-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
    (if (or (< n 0) (ptr-null? out) (ptr-null? res) (ptr-null? x) (ptr-null? gate)
            (< olen n) (< rlen n) (< xlen n) (< glen bd)
            (= (call-leaf diffusion-cap-ok (ptr-addr out) olen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr res) rlen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr x) xlen) 0)
            (= (call-leaf diffusion-cap-ok (ptr-addr gate) glen) 0))
      (return -1))
    (if (= n 0) (return 0))
    (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
      (if (or (= (call-leaf diffusion-alias-ok dst n (ptr-addr res) n 1) 0)
              (= (call-leaf diffusion-alias-ok dst n (ptr-addr x) n 1) 0)
              (= (call-leaf diffusion-alias-ok dst n (ptr-addr gate) bd exact) 0))
        (return -1)))
    (if (cpu-has-avx512) (return (call-leaf diffusion-gate-wide tokens dim n out res x gate)))
    (return (call-leaf diffusion-gate-base tokens dim n out res x gate))))

;; Gate full vectors and one zero-padded masked vector per token.
(def- diffusion-gate-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
                           (x (ptr f32)) (gate (ptr f32))) -> i64
  (attrs avx512)
  (let ((full i64 (bit-and dim -16)) (mask i64 (- (shl 1 (bit-and dim 15)) 1))
        (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d full)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (v512-storeu-f32! out j
                  (v512-fmadd-f32 (v512-loadu-f32 gate k) (v512-loadu-f32 x j) (v512-loadu-f32 res j))))
              (set! d (+ d 16)))
            (if (!= mask 0)
              (let ((j i64 (+ row full)) (k i64 (+ cond-base full)))
                (v512-mask-storeu-f32! mask out j
                  (v512-fmadd-f32 (v512-maskz-loadu-f32 mask gate k) (v512-maskz-loadu-f32 mask x j)
                                 (v512-maskz-loadu-f32 mask res j))))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Baseline residual gating uses only scalar f32.
(def- diffusion-gate-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
                           (x (ptr f32)) (gate (ptr f32))) -> i64
  (let ((stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
    (while (< base n)
      (let ((row i64 base) (end i64 (+ base stride)))
        (while (< row end)
          (let ((d i64 0))
            (while (< d dim)
              (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                (ptr-put-f32! out j (f32+ (load-f32 res j) (f32* (load-f32 gate k) (load-f32 x j)))))
              (set! d (+ d 1))))
          (set! row (+ row dim))))
      (set! base (+ base stride))
      (set! cond-base (+ cond-base dim)))
    (return 0)))

;; Compute a * x + b * v + c * eps over n contiguous elements; coefficients are C-ABI floats.
(def v512_flow_euler_step_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (x (ptr f32)) (xlen i64)
                               (v (ptr f32)) (vlen i64) (eps (ptr f32)) (elen i64)
                               (a f32) (b f32) (c f32)) -> i64
  (if (or (u> n 1073741824) (ptr-null? out) (ptr-null? x) (ptr-null? v) (ptr-null? eps)
          (< olen n) (< xlen n) (< vlen n) (< elen n)
          (= (call-leaf diffusion-cap-ok (ptr-addr out) olen) 0)
          (= (call-leaf diffusion-cap-ok (ptr-addr x) xlen) 0)
          (= (call-leaf diffusion-cap-ok (ptr-addr v) vlen) 0)
          (= (call-leaf diffusion-cap-ok (ptr-addr eps) elen) 0))
    (return -1))
  (if (= n 0) (return 0))
  (let ((dst u64 (ptr-addr out)))
    (if (or (= (call-leaf diffusion-alias-ok dst n (ptr-addr x) n 1) 0)
            (= (call-leaf diffusion-alias-ok dst n (ptr-addr v) n 1) 0)
            (= (call-leaf diffusion-alias-ok dst n (ptr-addr eps) n 1) 0))
      (return -1)))
  (if (cpu-has-avx512) (return (call-leaf diffusion-flow-wide n out x v eps a b c)))
  (return (call-leaf diffusion-flow-base n out x v eps a b c)))

;; Broadcast raw coefficient bits. Mask coefficients as well as inputs before tail arithmetic (infinity * 0 is invalid).
(def- diffusion-flow-wide ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                           (a f32) (b f32) (c f32)) -> i64
  (attrs avx512)
  (local-buf bits 12)
  (put-u32! bits 0 (bit-and (f32->bits a) 0xffffffff))
  (put-u32! bits 4 (bit-and (f32->bits b) 0xffffffff))
  (put-u32! bits 8 (bit-and (f32->bits c) 0xffffffff))
  (let ((va f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (vb f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 4))))
        (vc f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 8))))
        (i i64 0) (full i64 (bit-and n -16)))
    (while (< i full)
      (let* ((ax f32x16 (v512-mul-f32 va (v512-loadu-f32 x i)))
             (sum f32x16 (v512-fmadd-f32 vb (v512-loadu-f32 v i) ax)))
        (v512-storeu-f32! out i (v512-fmadd-f32 vc (v512-loadu-f32 eps i) sum)))
      (set! i (+ i 16)))
    (if (< full n)
      (let* ((mask i64 (- (shl 1 (- n full)) 1))
             (ax f32x16 (v512-mul-f32 (v512-maskz-mov-f32 mask va) (v512-maskz-loadu-f32 mask x full)))
             (sum f32x16 (v512-fmadd-f32 (v512-maskz-mov-f32 mask vb) (v512-maskz-loadu-f32 mask v full) ax)))
        (v512-mask-storeu-f32! mask out full
          (v512-fmadd-f32 (v512-maskz-mov-f32 mask vc) (v512-maskz-loadu-f32 mask eps full) sum))))
    (return 0)))

;; Baseline Euler step preserves the order of operations without contracting multiply-adds.
(def- diffusion-flow-base ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                           (a f32) (b f32) (c f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! out i (f32+ (f32+ (f32* a (load-f32 x i)) (f32* b (load-f32 v i))) (f32* c (load-f32 eps i))))
      (set! i (+ i 1)))
    (return 0)))

;; Compute uncond + guidance * (cond - uncond) over contiguous tensors.
(def v512_cfg_guidance_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (uc (ptr f32)) (ulen i64)
                            (co (ptr f32)) (clen i64) (guidance f32)) -> i64
  (if (or (u> n 1073741824) (ptr-null? out) (ptr-null? uc) (ptr-null? co)
          (< olen n) (< ulen n) (< clen n)
          (= (call-leaf diffusion-cap-ok (ptr-addr out) olen) 0)
          (= (call-leaf diffusion-cap-ok (ptr-addr uc) ulen) 0)
          (= (call-leaf diffusion-cap-ok (ptr-addr co) clen) 0))
    (return -1))
  (if (= n 0) (return 0))
  (let ((dst u64 (ptr-addr out)))
    (if (or (= (call-leaf diffusion-alias-ok dst n (ptr-addr uc) n 1) 0)
            (= (call-leaf diffusion-alias-ok dst n (ptr-addr co) n 1) 0))
      (return -1)))
  (if (cpu-has-avx512) (return (call-leaf diffusion-cfg-wide n out uc co guidance)))
  (return (call-leaf diffusion-cfg-base n out uc co guidance)))

;; Blend full vectors and a masked tail; the inactive difference and guidance are both +0.
(def- diffusion-cfg-wide ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
  (attrs avx512)
  (local-buf bits 4)
  (put-u32! bits 0 (bit-and (f32->bits guidance) 0xffffffff))
  (let ((g f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0) (full i64 (bit-and n -16)))
    (while (< i full)
      (let* ((u f32x16 (v512-loadu-f32 uc i)) (d f32x16 (v512-sub-f32 (v512-loadu-f32 co i) u)))
        (v512-storeu-f32! out i (v512-fmadd-f32 g d u)))
      (set! i (+ i 16)))
    (if (< full n)
      (let* ((mask i64 (- (shl 1 (- n full)) 1)) (u f32x16 (v512-maskz-loadu-f32 mask uc full))
             (d f32x16 (v512-sub-f32 (v512-maskz-loadu-f32 mask co full) u)))
        (v512-mask-storeu-f32! mask out full (v512-fmadd-f32 (v512-maskz-mov-f32 mask g) d u))))
    (return 0)))

;; Baseline guidance uses only scalar f32.
(def- diffusion-cfg-base ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((u f32 (load-f32 uc i)))
        (ptr-put-f32! out i (f32+ u (f32* guidance (f32- (load-f32 co i) u)))))
      (set! i (+ i 1)))
    (return 0)))
