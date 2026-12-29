;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_diffusion.als -- Portable 128-bit diffusion timestep/AdaLN kernels.
;;;
;;; Freestanding Typed Alien-S: no allocation, no libc and no undefined symbols. Baseline v128 runs on
;;; x86-64 (SSE2) and AArch64 (ARMv8 NEON) with no CPU probe; the caller owns dispatch through init.
;;; Build with --allow-fp-simd and --allow-static-mut plus --verify-ir, selecting the address-tag
;;; helper that matches --target:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_diffusion.als \
;;;     --quoted-def v128-diff-common-src,v128-diff-tbi-x64-src --target x86-64-linux -O1 \
;;;     --allow-fp-simd --allow-static-mut --verify-ir --out-obj simd_v128_diffusion.o
;;; Use v128-diff-tbi-a64-src instead of v128-diff-tbi-x64-src for aarch64-linux and aarch64-none,
;;; and -O1, -O2 or -Os for the optimization level. All twelve combinations build with empty `nm -u`.
;;;
;;; The caller MUST match --quoted-def to --target, because the compiler cannot check that pairing.
;;; Pairing v128-diff-tbi-x64-src with an AArch64 target, or v128-diff-tbi-a64-src with an x86-64
;;; target, builds without error and violates the target address semantics: the first leaves tagged
;;; AArch64 aliases looking disjoint, while the second strips a real x86-64 top byte, so distinct
;;; x86-64 addresses that share their low 56 bits can look like aliases or null, and spans whose low
;;; 56 bits cross 2^56 are refused. Neither mismatched object is a supported build. The test suite
;;; makes the one deliberate exception when it builds a test-only x86-64 object with the AArch64
;;; helper, purely so a native host can execute x86-64 machine code compiled with the AArch64 TBI
;;; rule (no NEON code executes there); that object is never shipped, and the only tagged
;;; dereferences the suite ever attempts sit in forked children that must fault.
;;;
;;; Calling convention (mirrors simd_v512_diffusion.als, renamed to v128_diff_*):
;;;   - Lengths count f32 elements; only the active spans participate in alias checks. The caller owns
;;;     live storage. Return 0 on success (including empty work) and -1 before any write on bad modes,
;;;     bad dimensions, bad lengths, NULL, wrapping spans or unsafe overlap.
;;;   - The object is not stateless: it holds exactly one piece of mutable state, the process-wide
;;;     dispatch flag in each loaded copy. The kernels keep no other state and allocate nothing.
;;;     v128_diff_init takes 0 (enable the 4-lane vector path) or 1 (force the scalar path) and returns
;;;     0; any other mode (including 2 and -1) returns -1 and leaves the selection unchanged. The
;;;     selection starts at scalar so kernels are safe before the first init call. The caller translates
;;;     ALIEN_NO_SIMD=1 to init(1), since the object itself never reads the environment.
;;;   - The dispatch flag is a plain static, not an atomic, so init is not safe to call concurrently
;;;     with a kernel or with another init. The caller must finish init, with whatever synchronization
;;;     its own threads need, before concurrent kernel calls begin. Once init has finished, concurrent
;;;     kernels are safe whenever their buffers obey the alias rules above, because they only read the
;;;     flag.
;;;   - v128_diff_has_simd returns the live selection: 1 for vector, 0 for scalar. Kernels branch on
;;;     the same word the indicator reads, although the suite proves the vector arm ran from numerical
;;;     results rather than trusting this indicator.
;;;   - Exact in-place output is allowed for tensor inputs and single-token conditioning. Read-only
;;;     inputs may alias each other. Non-finite samples and coefficients take part in IEEE arithmetic.
;;;   - The wide and scalar arms agree bit for bit on every input on both targets: separate multiply
;;;     and add with one IEEE f32 rounding per statement on both arms (no contracted FMA anywhere), so
;;;     a cross-arm bitwise comparison is exact. That exactness is the whole error contract. It is not
;;;     a general absolute or relative error bound against real arithmetic, because each f32 rounding
;;;     scales with the magnitudes involved and cancellation can make the relative error arbitrarily
;;;     large. The f64 test oracle allows an absolute gap below 1e-5 only for its own inputs, whose
;;;     magnitudes stay within a few units, and that slack must not be read as a guarantee for callers.
;;;   - Address tags (AArch64 TBI): the tbi-a64 helper untags every checked address with
;;;     addr & 0x00ffffffffffffff while loads and stores keep the original tagged pointers (hardware
;;;     ignores the top byte). Untagged null is 0, so a tagged null with low bits 0 is still null; an
;;;     untagged end past 2^56 is refused with -1; tagged aliases that share low 56 bits (for example
;;;     0xb4.. and 0xb5.. over the same low bytes, or either against the untagged base) overlap with 1
;;;     and are refused unless exactly in place. The tbi-x64 helper is the identity, so x86-64 keeps
;;;     full 64-bit addresses unchanged. Exact in-place aliasing compares the original tagged bases.
;;;
;;; Tail elements run the same scalar statements as the baseline, never reading across a dim tail or
;;; past the active span, so buffers that start or end at a guard page are safe.

(def v128-diff-common-src ()
  '(
    ;; Dispatch selection: 1 enables the 4-lane vector path, 0 forces scalar. Starts scalar.
    (static-u32 v128-diff-flag 0)

    ;; Return the tensor element count, capped so every byte offset fits in signed i64, or -1 for a bad shape.
    (def- v128-diff-elements ((batch i64) (tokens i64) (dim i64)) -> i64
      (if (or (u> batch 1073741824) (u> tokens 1073741824) (u> dim 1073741824)) (return -1))
      (let* ((rows i64 (* batch tokens)) (n i64 (* rows dim)))
        (if (or (!= (umulh rows dim) 0) (u> n 0x1fffffffffffffff)) (return -1))
        (return n)))

    ;; 1 when the raw address is null under the target tag rule (untagged on AArch64), else 0.
    (def- v128-diff-is-null ((p u64)) -> i64
      (return (if (= (call-leaf v128-diff-untag p) 0) 1 0)))

    ;; Check the required byte ranges before allowing exact, equal-span in-place operation.
    (def- v128-diff-alias-ok ((out u64) (on i64) (in u64) (n i64) (exact i64)) -> i64
      (let ((overlap i64 (call-leaf v128_diff_check_overlap out (* on 4) in (* n 4))))
        (return (if (or (= overlap 0) (and (= overlap 1) (= exact 1) (= out in) (= on n))) 1 0))))

    ;; Unsigned overlap on the target address space. Wrapping and (on AArch64) out-of-range ends
    ;; return -1 even against an empty partner; empty ranges otherwise never overlap.
    (def v128_diff_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
      (let ((ua u64 (call-leaf v128-diff-untag a)) (ub u64 (call-leaf v128-diff-untag b)))
        (if (or (and (!= an 0) (u> (- an 1) (bit-not ua)))
                (and (!= bn 0) (u> (- bn 1) (bit-not ub))))
          (return -1))
        (if (or (= (call-leaf v128-diff-end-ok ua an) 0)
                (= (call-leaf v128-diff-end-ok ub bn) 0))
          (return -1))
        (if (or (= an 0) (= bn 0)) (return 0))
        (return (if (if (u<= ua ub) (u< (- ub ua) an) (u< (- ua ub) bn)) 1 0))))

    ;; Select the vector (0) or scalar (1) arm. Any other mode returns -1 without touching the flag.
    (def v128_diff_init ((mode i64)) -> i64
      (if (or (< mode 0) (> mode 1)) (return -1))
      (static-set! v128-diff-flag (if (= mode 0) 1 0))
      (return 0))

    ;; Live dispatch selection: 1 when kernels take the vector arm, 0 for the scalar arm.
    (def v128_diff_has_simd () -> i64
      (return (static-get v128-diff-flag)))

    ;; Apply AdaLN-Zero modulation over contiguous [batch, tokens, dim] tensors with [batch, dim] scale and shift.
    (def v128_diff_adaln_modulate_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                                       (x (ptr f32)) (xlen i64) (scale (ptr f32)) (slen i64)
                                       (shift (ptr f32)) (hlen i64)) -> i64
      (let* ((n i64 (call-leaf v128-diff-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
        (if (or (< n 0)
                (= (call-leaf v128-diff-is-null (ptr-addr out)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr x)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr scale)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr shift)) 1)
                (< olen n) (< xlen n) (< slen bd) (< hlen bd))
          (return -1))
        (if (= n 0) (return 0))
        (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
          (if (or (= (call-leaf v128-diff-alias-ok dst n (ptr-addr x) n 1) 0)
                  (= (call-leaf v128-diff-alias-ok dst n (ptr-addr scale) bd exact) 0)
                  (= (call-leaf v128-diff-alias-ok dst n (ptr-addr shift) bd exact) 0))
            (return -1)))
        (if (= (static-get v128-diff-flag) 1)
          (return (call-leaf v128-diff-mod-wide tokens dim n out x scale shift)))
        (return (call-leaf v128-diff-mod-base tokens dim n out x scale shift))))

    ;; Broadcast each conditioning row over its tokens, never reading across a dim tail.
    (def- v128-diff-mod-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
                              (scale (ptr f32)) (shift (ptr f32))) -> i64
      (let ((one f32x4 (v128-splat-f32 1.0))
            (full i64 (bit-and dim -4))
            (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
        (while (< base n)
          (let ((row i64 base) (end i64 (+ base stride)))
            (while (< row end)
              (let ((d i64 0))
                (while (< d full)
                  (let* ((j i64 (+ row d)) (k i64 (+ cond-base d))
                         (s f32x4 (v128-f32x4-add one (load-v128-f32 scale k))))
                    (put-v128-f32! out j
                      (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 x j) s) (load-v128-f32 shift k))))
                  (set! d (+ d 4)))
                (while (< d dim)
                  (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                    (ptr-put-f32! out j (f32+ (f32* (ptr-load-f32 x j) (f32+ 1.0 (ptr-load-f32 scale k)))
                                              (ptr-load-f32 shift k))))
                  (set! d (+ d 1))))
              (set! row (+ row dim))))
          (set! base (+ base stride))
          (set! cond-base (+ cond-base dim)))
        (return 0)))

    ;; Baseline modulation is valid on every target, with or without vector units.
    (def- v128-diff-mod-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (x (ptr f32))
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
    (def v128_diff_adaln_gate_residual_f32 ((batch i64) (tokens i64) (dim i64) (out (ptr f32 mut)) (olen i64)
                                            (res (ptr f32)) (rlen i64) (x (ptr f32)) (xlen i64)
                                            (gate (ptr f32)) (glen i64)) -> i64
      (let* ((n i64 (call-leaf v128-diff-elements batch tokens dim)) (bd i64 (if (= n 0) 0 (* batch dim))))
        (if (or (< n 0)
                (= (call-leaf v128-diff-is-null (ptr-addr out)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr res)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr x)) 1)
                (= (call-leaf v128-diff-is-null (ptr-addr gate)) 1)
                (< olen n) (< rlen n) (< xlen n) (< glen bd))
          (return -1))
        (if (= n 0) (return 0))
        (let ((dst u64 (ptr-addr out)) (exact i64 (if (= tokens 1) 1 0)))
          (if (or (= (call-leaf v128-diff-alias-ok dst n (ptr-addr res) n 1) 0)
                  (= (call-leaf v128-diff-alias-ok dst n (ptr-addr x) n 1) 0)
                  (= (call-leaf v128-diff-alias-ok dst n (ptr-addr gate) bd exact) 0))
            (return -1)))
        (if (= (static-get v128-diff-flag) 1)
          (return (call-leaf v128-diff-gate-wide tokens dim n out res x gate)))
        (return (call-leaf v128-diff-gate-base tokens dim n out res x gate))))

    ;; Gate full 4-lane groups per token row; ragged dims finish with scalar stores.
    (def- v128-diff-gate-wide ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
                               (x (ptr f32)) (gate (ptr f32))) -> i64
      (let ((full i64 (bit-and dim -4))
            (stride i64 (* tokens dim)) (base i64 0) (cond-base i64 0))
        (while (< base n)
          (let ((row i64 base) (end i64 (+ base stride)))
            (while (< row end)
              (let ((d i64 0))
                (while (< d full)
                  (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                    (put-v128-f32! out j
                      (v128-f32x4-add (load-v128-f32 res j)
                                      (v128-f32x4-mul (load-v128-f32 gate k) (load-v128-f32 x j)))))
                  (set! d (+ d 4)))
                (while (< d dim)
                  (let ((j i64 (+ row d)) (k i64 (+ cond-base d)))
                    (ptr-put-f32! out j (f32+ (ptr-load-f32 res j)
                                              (f32* (ptr-load-f32 gate k) (ptr-load-f32 x j)))))
                  (set! d (+ d 1))))
              (set! row (+ row dim))))
          (set! base (+ base stride))
          (set! cond-base (+ cond-base dim)))
        (return 0)))

    ;; Baseline residual gating uses only scalar f32.
    (def- v128-diff-gate-base ((tokens i64) (dim i64) (n i64) (out (ptr f32 mut)) (res (ptr f32))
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
    (def v128_diff_flow_euler_step_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (x (ptr f32)) (xlen i64)
                                        (v (ptr f32)) (vlen i64) (eps (ptr f32)) (elen i64)
                                        (a f32) (b f32) (c f32)) -> i64
      (if (or (u> n 1073741824)
              (= (call-leaf v128-diff-is-null (ptr-addr out)) 1)
              (= (call-leaf v128-diff-is-null (ptr-addr x)) 1)
              (= (call-leaf v128-diff-is-null (ptr-addr v)) 1)
              (= (call-leaf v128-diff-is-null (ptr-addr eps)) 1)
              (< olen n) (< xlen n) (< vlen n) (< elen n))
        (return -1))
      (if (= n 0) (return 0))
      (let ((dst u64 (ptr-addr out)))
        (if (or (= (call-leaf v128-diff-alias-ok dst n (ptr-addr x) n 1) 0)
                (= (call-leaf v128-diff-alias-ok dst n (ptr-addr v) n 1) 0)
                (= (call-leaf v128-diff-alias-ok dst n (ptr-addr eps) n 1) 0))
          (return -1)))
      (if (= (static-get v128-diff-flag) 1)
        (return (call-leaf v128-diff-flow-wide n out x v eps a b c)))
      (return (call-leaf v128-diff-flow-base n out x v eps a b c)))

    ;; Broadcast scalar coefficients per lane group, keeping the scalar statement order per lane.
    (def- v128-diff-flow-wide ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                               (a f32) (b f32) (c f32)) -> i64
      (let ((va f32x4 (v128-splat-f32 a)) (vb f32x4 (v128-splat-f32 b)) (vc f32x4 (v128-splat-f32 c))
            (i i64 0) (full i64 (bit-and n -4)))
        (while (< i full)
          (let* ((ax f32x4 (v128-f32x4-mul va (load-v128-f32 x i)))
                 (sum f32x4 (v128-f32x4-add ax (v128-f32x4-mul vb (load-v128-f32 v i)))))
            (put-v128-f32! out i (v128-f32x4-add sum (v128-f32x4-mul vc (load-v128-f32 eps i)))))
          (set! i (+ i 4)))
        (while (< i n)
          (ptr-put-f32! out i (f32+ (f32+ (f32* a (ptr-load-f32 x i)) (f32* b (ptr-load-f32 v i)))
                                    (f32* c (ptr-load-f32 eps i))))
          (set! i (+ i 1)))
        (return 0)))

    ;; Baseline Euler step preserves the order of operations without vector lanes.
    (def- v128-diff-flow-base ((n i64) (out (ptr f32 mut)) (x (ptr f32)) (v (ptr f32)) (eps (ptr f32))
                               (a f32) (b f32) (c f32)) -> i64
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f32! out i (f32+ (f32+ (f32* a (ptr-load-f32 x i)) (f32* b (ptr-load-f32 v i)))
                                    (f32* c (ptr-load-f32 eps i))))
          (set! i (+ i 1)))
        (return 0)))

    ;; Compute uncond + guidance * (cond - uncond) over contiguous tensors.
    (def v128_diff_cfg_guidance_f32 ((n i64) (out (ptr f32 mut)) (olen i64) (uc (ptr f32)) (ulen i64)
                                     (co (ptr f32)) (clen i64) (guidance f32)) -> i64
      (if (or (u> n 1073741824)
              (= (call-leaf v128-diff-is-null (ptr-addr out)) 1)
              (= (call-leaf v128-diff-is-null (ptr-addr uc)) 1)
              (= (call-leaf v128-diff-is-null (ptr-addr co)) 1)
              (< olen n) (< ulen n) (< clen n))
        (return -1))
      (if (= n 0) (return 0))
      (let ((dst u64 (ptr-addr out)))
        (if (or (= (call-leaf v128-diff-alias-ok dst n (ptr-addr uc) n 1) 0)
                (= (call-leaf v128-diff-alias-ok dst n (ptr-addr co) n 1) 0))
          (return -1)))
      (if (= (static-get v128-diff-flag) 1)
        (return (call-leaf v128-diff-cfg-wide n out uc co guidance)))
      (return (call-leaf v128-diff-cfg-base n out uc co guidance)))

    ;; Blend full 4-lane groups; the ragged tail runs the same scalar statement.
    (def- v128-diff-cfg-wide ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
      (let ((g f32x4 (v128-splat-f32 guidance)) (i i64 0) (full i64 (bit-and n -4)))
        (while (< i full)
          (let* ((u f32x4 (load-v128-f32 uc i))
                 (d f32x4 (v128-f32x4-sub (load-v128-f32 co i) u)))
            (put-v128-f32! out i (v128-f32x4-add u (v128-f32x4-mul g d))))
          (set! i (+ i 4)))
        (while (< i n)
          (let ((u f32 (ptr-load-f32 uc i)))
            (ptr-put-f32! out i (f32+ u (f32* guidance (f32- (ptr-load-f32 co i) u)))))
          (set! i (+ i 1)))
        (return 0)))

    ;; Baseline guidance uses only scalar f32.
    (def- v128-diff-cfg-base ((n i64) (out (ptr f32 mut)) (uc (ptr f32)) (co (ptr f32)) (guidance f32)) -> i64
      (let ((i i64 0))
        (while (< i n)
          (let ((u f32 (ptr-load-f32 uc i)))
            (ptr-put-f32! out i (f32+ u (f32* guidance (f32- (ptr-load-f32 co i) u)))))
          (set! i (+ i 1)))
        (return 0)))
    ))

;; x86-64 address-tag helper: full 64-bit addresses pass through unchanged.
(def v128-diff-tbi-x64-src ()
  '(
    (def- v128-diff-untag ((a u64)) -> u64
      (return a))
    (def- v128-diff-end-ok ((u u64) (n u64)) -> i64
      (return 1))
    ))

;; AArch64 address-tag helper: strip the top tag byte for checks, cap ends at 2^56.
(def v128-diff-tbi-a64-src ()
  '(
    (def- v128-diff-untag ((a u64)) -> u64
      (return (bit-and a 72057594037927935)))
    (def- v128-diff-end-ok ((u u64) (n u64)) -> i64
      (if (= n 0) (return 1))
      (return (if (u<= (+ u n) 72057594037927936) 1 0)))
    ))
