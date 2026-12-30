;;; AMPK text STEP operators (docs/designs/ml/alien-ml-mobile-design.md, Sections 5, 6.1, 6.2, 8 and 9.1).
;;; Walks the STEP program, plans each operation, resolves its views, and runs every computation that needs no indirect
;;; call: embedding lookup, norms, activations, RoPE, KV rows, attention, F32 and F16 tiles, and tile stores. All
;;; products and sums round separately (zero FMA) in the 8-partial order of Section 5.5, so results match every tier
;;; bit for bit, except for the sign and payload of a NaN that arithmetic gives. EMBED keeps the bits of every encoding.
;;; A leaf cannot call a function pointer. ampk_tx_next returns to ampk_ops_text.c when workers must run an operation,
;;; and ampk_tx_work when the next step needs a CPU tier kernel: it fills the call in its job, returns the kernel
;;; number, and resumes from the job on the next entry.
;;; Nor can a leaf test its target. text/build_text.aln appends half_dots and half_sums, the binary16 kernels of one
;;; target, to this file. Each returns 16 when it is done, or on Wasm the number of a C kernel that returns to the job.
;;; Addresses are plain i64 values taken from the C records below. Validation has already bounded every view.
;;; Operation numbers, META offsets and tensor types are those of lib/ml_mobile/ampk_defs.aln and ampk_run.c,
;;; and kernel numbers TX_ in ampk_ops_text.c. Results below 16 are AMPK_ERR_ codes: 5 is a value that is not finite.
;;;
;;; Three habits keep both targets small and fast. A leaf proves its record lengths once on entry, because one field
;;; left unproven makes the compiler duplicate the loop around it. Vector loops step addresses and use constant
;;; indices, which leaves one null check per pointer. The second operand of a lane operation is a computed value or
;;; has -0.0 added, because AArch64 needs a quiet one there to pick the same NaN as the other targets.

;; ---- Records in natural C layout. ampk_ops_text.c sizes Tx and Job, and each entry checks those sizes. ----

;; One weight matrix: row r starts at p + r*ps and q + r*qs. hs and qst step between K-quant super-blocks.
(struct-layout Mat (dt u64) (layout u64) (d0 u64) (rows u64) (bias u64) (p u64) (q u64) (inp u64) (outp u64) (ps u64)
  (qs u64) (hs u64) (qst u64) (vin u64) (vout u64) (rows_n u64) (nb u64) (items u64) (step u64) (check u64))

;; KV rows of one cache: its address and the strides between layers, keys and values, heads, and rows.
(struct-layout KvRows (at u64) (layer u64) (side u64) (head u64) (row u64))

;; One operation, written by the planner and then shared read-only by the workers. C reads total and dyn. op to f0 is an
;; ampk_op_rec. A program runs records idx up to count from address ops on, and ops is 0 for a single record. feat has
;; bits for batched kernels: 1 Q8_0 4 rows, 2 Q8_0 row groups, 4 those with 8 activations, 8 Q4_K and 16 Q6_K. blocks
;; is 1 when items are parts of rows, and 2 while LOGITS quantizes its input. own is the cache of the text model, enc the
;; address of the audio encoder's, and kv the one in use.
(struct-layout Tx
  (total u64) (dyn u64)
  (meta u64) (plan u64) (mem u64) (tensors u64) (weights u64) (r2 u64) (scratch u64) (logits u64) (per_thread u64)
  (idx u64) (ops u64) (count u64) (last u64) (threads u64) (feat u64) (pos u64) (n u64)
  (mats u64) (blocks u64) (t0 u64) (t1 u64) (enc u64) (own KvRows) (kv KvRows)
  (op u32) (fl u32) (n_ops u32) (v0 u32) (v1 u32) (v2 u32) (v3 u32) (v4 u32) (v5 u32)
  (i0 u32) (i1 u32) (i2 u32) (i3 u32) (i4 u32) (i5 u32) (f0 u32)
  (m0 Mat) (m1 Mat) (m2 Mat))

;; One worker's position and its pending tier call. C reads p to nb, a and the temporaries. a holds 16 activation rows,
;; and 2,208 bytes of temporaries follow.
(struct-layout Job
  (p c-ptr) (q c-ptr) (dst c-ptr) (ps u64) (qs u64) (hs u64) (qst u64) (g u64) (ng u64) (m u64) (nb u64)
  (tid u64) (begin u64) (end u64) (r u64) (h u64) (k u64) (phase u64) (x0 u64) (mean u32) (denom u32)
  (tk u64) (tb u64) (te u64) (rb u64) (re u64) (err u64) (a c-ptr))
(struct-layout Cell (p c-ptr))

;; ampk_tok_info, and ampk_model up to its STEP program. mlm_abi_check.aln checks every field against C.
(struct-layout TxTok (sec c-ptr) (size u64) (words (array u32 7)) (offs (array u64 4)) (trie c-ptr)
  (nodes (array u32 2)) (vocab c-ptr) (ids (array u32 257)))
(struct-layout Model
  (head (array u32 3)) (eff_threads u32) (rest (array u32 4)) (slab c-ptr) (slab_size u64) (weights c-ptr)
  (weights_size u64) (map c-ptr) (sizes (array u64 4)) (pi (array u64 71)) (meta c-ptr)
  (lay (array u64 14)) (per_thread u64) (kv_row u64) (kv_head u64) (kv_side u64) (kv_layer u64)
  (lay_rest (array u64 18))
  (tok TxTok) (meta_sec c-ptr) (tensors c-ptr) (plan c-ptr) (mem c-ptr) (r2 c-ptr) (r3 c-ptr) (r4 c-ptr) (r0 c-ptr)
  (roles (array c-ptr 4)) (logits c-ptr) (roles5 (array c-ptr 3)) (encoder_kv c-ptr) (roles9 (array c-ptr 5))
  (role_size (array u64 14)) (tier c-ptr) (pool c-ptr) (par_run c-ptr) (par_run_dyn c-ptr) (record_sp c-ptr)
  (step_first_op u32) (step_op_count u32))

;; ---- Addresses and scalar conversions ----

;; Turn addresses from the C records into typed pointers. Dereferencing zero traps. The Wasm target inlines such a
;; leaf while it has at most four call sites, which vector loops need, so the pair form comes in one copy per group of
;; loops.
(def- act_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- map_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- row_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- sum_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- rope_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- tail_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- mat_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- val_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- run_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- score_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- dot_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- u8_ptr ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- u16_ptr ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- u32_ptr ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))
(def- u64_ptr ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))

;; Element i of an array of 32-bit or 64-bit words, and pointer i of a C pointer array.
(def- u32_at ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u32)) (_a i64)) (call-leaf u32_ptr (+ a (shl i 2))) (return (ptr-load-u32 p 0))))
(def- u64_at ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u64)) (_a i64)) (call-leaf u64_ptr (+ a (shl i 3))) (return (ptr-load-u64 p 0))))
(def- cell_at ((a i64) (i i64)) -> i64
  (return (if (= (sizeof Cell) 4) (call-leaf u32_at a i) (call-leaf u64_at a i))))

;; Pointers 0 and 1 of such an array. One call for both keeps dot_rows fast on short rows. On Wasm32 one load reads both.
(def- cell_pair ((a i64)) -> (values i64 i64)
  (let-mv ((p (ptr u64)) (_a i64)) (call-leaf u64_ptr a)
    (if (= (sizeof Cell) 4) (let ((v i64 (ptr-load-u64 p 0))) (return (values (bit-and v 0xffffffff) (shr v 32)))))
    (return (values (ptr-load-u64 p 0) (ptr-load-u64 p 1)))))

;; The byte at an address, and the binary16 there widened exactly: zero signs, infinities and NaN payloads survive.
(def- byte_at ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (_a i64)) (call-leaf u8_ptr a) (return (ptr-load-u8 p 0))))
(def- half_at ((a i64)) -> f32
  (let-mv ((p (ptr u16 mut)) (_a i64)) (call-leaf u16_ptr a)
    (let* ((h i64 (ptr-load-u16 p 0)) (ax i64 (bit-and h 0x7fff)) (sign i64 (shl (bit-and h 0x8000) 16)))
      (if (>= ax 0x7c00) (return (bits->f32 (bit-or sign (bit-or 0x7f800000 (shl (bit-and ax 1023) 13))))))
      ;; Scaling by 2^112 rebiases normal and subnormal encodings alike.
      (return (bits->f32 (bit-or sign (f32->bits (f32* (bits->f32 (shl ax 13)) (bits->f32 0x77800000)))))))))

;; ---- Views and tensors ----

;; One model constant from META.
(def- meta32 ((c (slice u8)) (off i64)) -> i64 (return (call-leaf u32_at (+ (field-get Tx meta c 0) off) 0)))

;; Address of view record vid (32 bytes, after the program table).
(def- view_rec ((plan i64) (vid i64)) -> i64
  (return (+ (+ plan 16) (+ (shl (call-leaf u32_at plan 0) 4) (shl vid 5)))))

;; Address of row r of buffer view vid in Region 2.
(def- row_at ((c (slice u8)) (vid i64) (r i64)) -> i64
  (let* ((v i64 (call-leaf view_rec (field-get Tx plan c 0) vid))
         (b i64 (+ (+ (field-get Tx mem c 0) 24) (shl (call-leaf u32_at v 0) 5))))
    (return (+ (+ (field-get Tx r2 c 0) (call-leaf u64_at b 0))
               (+ (call-leaf u64_at v 1) (* r (call-leaf u32_at v 4)))))))

;; Tensor record behind a view (64 bytes, after the TENSORS header).
(def- ten_rec ((tensors i64) (view i64)) -> i64
  (return (+ (+ tensors 16) (shl (bit-and (call-leaf u32_at view 0) 0x7fffffff) 6))))

;; Data address of tensor record e under a view. Only the inline layout takes row slices.
(def- ten_data ((e i64) (view i64) (weights i64)) -> i64
  (return (+ (+ weights (call-leaf u64_at e 4)) (if (< (call-leaf u32_at e 1) 65536) (call-leaf u64_at view 1) 0))))

;; Data address of a tensor view that holds binary32 parameters.
(def- param_at ((c (slice u8)) (vid i64)) -> i64
  (let ((v i64 (call-leaf view_rec (field-get Tx plan c 0) vid)))
    (return (call-leaf ten_data (call-leaf ten_rec (field-get Tx tensors c 0) v) v (field-get Tx weights c 0)))))

;; Decode a 64-byte operation record into an ampk_op_rec. The views, the integers and f0 move up by one
;; word. Every word goes through an f32 lane, which keeps its bits. Production encoders decode in
;; ampk_enc_op, beside the spans, so this scalar form serves the direct tests.
(def ampk_decode_op_rec ((o (ptr f32)) (r (ptr f32 mut))) -> usize
  (let ((head i64 (f32->bits (load-f32 o 0))) (i i64 2))
    (put-f32! r 0 (bits->f32 (bit-and head 0xffff)))
    (put-f32! r 1 (bits->f32 (shr head 16)))
    (put-f32! r 2 (bits->f32 (bit-and (f32->bits (load-f32 o 1)) 255)))
    (while (< i 15)
      (put-f32! r (+ i 1) (load-f32 o i))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Binary32 exponential ----

;; exp(a - b): 1 for equal operands, 0 for a non-finite or tiny difference, and infinity past the largest result.
;; Cody-Waite reduction and a degree-6 Horner polynomial. A biased sum has unit spacing, so its bits give the
;; exponent.
(def- expdiff1 ((a f32) (b f32)) -> f32
  (if (= (f32-eq a b) 1) (return 1.0))
  (let ((x f32 (f32- a b)))
    (if (or (= (f32-gt x (bits->f32 0xc2cff1b4)) 0) (= (f32-gt x (bits->f32 0x7f7fffff)) 1)) (return 0.0))
    (if (= (f32-ge x (bits->f32 0x42b17218)) 1) (return (bits->f32 0x7f800000)))
    (let* ((biased f32 (f32+ (f32* x (bits->f32 0x3fb8aa3b)) 12582912.0))
           (kf f32 (f32- biased 12582912.0)) (k i64 (- (f32->bits biased) 0x4b400000))
           (r f32 (f32- (f32- x (f32* kf (bits->f32 0x3f317200))) (f32* kf (bits->f32 0x35bfbe8e))))
           (p f32 (f32+ (f32* (bits->f32 0x3ab60b61) r) (bits->f32 0x3c088889))) (far i64 (if (< k 0) 64 -64)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3d2aaaab)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3e2aaaab)))
      (set! p (f32+ (f32* p r) 0.5))
      (set! p (f32+ (f32* p r) 1.0))
      (set! p (f32+ (f32* p r) 1.0))
      ;; Two scales, the first exact, keep a subnormal result to one rounding, and 2^128 reaches infinity.
      (return (f32* (f32* p (bits->f32 (shl (+ (+ k far) 127) 23))) (bits->f32 (shl (- 127 far) 23)))))))

;; Replace n scores, a multiple of 4, by exp(score - m), for differences from -103 to 44.
(def- exp_blocks ((sa i64) (m f32) (n i64)) -> i64
  (let*
    ((nz f32x4 (v128-splat-f32 -0.0)) (vm f32x4 (v128-f32x4-add (v128-splat-f32 m) nz))
     (inv f32x4 (v128-splat-f32 (bits->f32 0x3fb8aa3b)))
     (magic f32x4 (v128-splat-f32 12582912.0)) (hi f32x4 (v128-splat-f32 (bits->f32 0x3f317200)))
     (lo f32x4 (v128-splat-f32 (bits->f32 0x35bfbe8e))) (c6 f32x4 (v128-splat-f32 (bits->f32 0x3ab60b61)))
     (c5 f32x4 (v128-splat-f32 (bits->f32 0x3c088889))) (c4 f32x4 (v128-splat-f32 (bits->f32 0x3d2aaaab)))
     (c3 f32x4 (v128-splat-f32 (bits->f32 0x3e2aaaab))) (half f32x4 (v128-splat-f32 0.5))
     (one f32x4 (v128-splat-f32 1.0)) (wide f32x4 (v128-splat-f32 128.0))
     ;; 128 * k plus this bias puts the exponent k + 64 + 127 at bit 7 of the low halfword. Two byte permutations and
     ;; an interleave move those halfwords up into 2^(k + 64), and last takes the factor 2^64 back out.
     (bias f32x4 (v128-splat-f32 12607360.0)) (last f32x4 (v128-splat-f32 (bits->f32 0x1f800000)))
     (even i64x2 (v128-splat-i64 0x0908101001001010)) (odd i64x2 (v128-splat-i64 0x0d0c101005041010))
     (e i64 (+ sa (shl n 2))))
    (while (< sa e)
      (let-mv ((s (ptr f32 mut)) (_s (ptr f32 mut))) (call-leaf row_ptrs sa sa)
        (let* ((x f32x4 (v128-f32x4-sub (load-v128-f32 s 0) vm))
               (kf f32x4 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul x inv) magic) magic))
               (r f32x4 (v128-f32x4-sub (v128-f32x4-sub x (v128-f32x4-mul kf hi)) (v128-f32x4-mul kf lo)))
               (p f32x4 (v128-f32x4-add (v128-f32x4-mul c6 r) c5))
               (kb f32x4 (v128-f32x4-add (v128-f32x4-mul kf wide) bias)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p r) c4))
          (set! p (v128-f32x4-add (v128-f32x4-mul p r) c3))
          (set! p (v128-f32x4-add (v128-f32x4-mul p r) half))
          (set! p (v128-f32x4-add (v128-f32x4-mul p r) one))
          (set! p (v128-f32x4-add (v128-f32x4-mul p r) one))
          (put-v128-f32! s 0
            (v128-f32x4-mul
              (v128-f32x4-mul (v128-unpacklo-f32 (v128-swizzle-u8 kb even) (v128-swizzle-u8 kb odd)) p) last))))
      (set! sa (+ sa 16)))
    (return 0)))

;; Replace n scores by exp(score - m). Whole blocks need near = 1, which promises differences from -103 to 44.
(def- exp_row ((sa i64) (m f32) (n i64) (near i64)) -> i64
  (let ((j i64 0))
    (if (= near 1) (progn (set! j (bit-and n -4)) (call-leaf exp_blocks sa m j)))
    (while (< j n)
      (let-mv ((s (ptr f32 mut)) (_s (ptr f32 mut))) (call-leaf act_ptrs (+ sa (shl j 2)) 0)
        (put-f32! s 0 (call-leaf expdiff1 (load-f32 s 0) m)))
      (set! j (+ j 1)))
    (return 0)))

;; The same for up to 64 scores with any differences. One that is not finite makes the sum of zero products NaN.
(def- exp_tile ((sa i64) (m f32) (n i64)) -> i64
  (let ((low f32 0.0) (top f32 0.0) (bad f32 0.0) (k i64 0))
    (while (< k n)
      (let-mv ((s (ptr f32 mut)) (_s (ptr f32 mut))) (call-leaf act_ptrs (+ sa (shl k 2)) 0)
        (let ((x f32 (f32- (load-f32 s 0) m)))
          (set! low (f32-min x low))
          (set! top (f32-max x top))
          (set! bad (f32+ bad (f32* x 0.0)))))
      (set! k (+ k 1)))
    (return (call-leaf exp_row sa m n (bit-and (f32-ge (f32+ low bad) -103.0) (f32-le top 44.0))))))

;; Replace n scores by exp(score - m) in tiles of 64, so that an extreme one only slows its tile.
(def ampk_expdiff_row_f32 ((sc (ptr f32 mut)) (m f32) (n i64)) -> i64
  (let ((sa i64 (ptr-addr sc)))
    (while (> n 0)
      (call-leaf exp_tile sa m (if (< n 64) n 64))
      (set! sa (+ sa 256))
      (set! n (- n 64)))
    (return 0)))

;; ---- Row maps over whole blocks of 4 lanes ----
;; v128 has no lane division. All four quotients are taken before the first one is inserted, so the divisions overlap.

;; First half of SiLU: e = -|gain * x|. Returns 1 when sums of squares over the 16 or fewer blocks prove e > -103.
(def- silu_exponents ((xa i64) (ea i64) (n i64) (gain f32)) -> i64
  (let* ((z f32x4 (v128-splat-f32 0.0)) (sq f32x4 z) (e i64 (+ xa (shl n 2)))
         (vg f32x4 (v128-f32x4-add (v128-splat-f32 gain) (v128-splat-f32 -0.0))))
    (while (< xa e)
      (let-mv ((x (ptr f32 mut)) (tp (ptr f32 mut))) (call-leaf act_ptrs xa ea)
        (let ((g f32x4 (v128-f32x4-mul (load-v128-f32 x 0) vg)))
          (set! sq (v128-f32x4-add sq (v128-f32x4-mul g g)))
          (put-v128-f32! tp 0 (v128-f32x4-min g (v128-f32x4-sub z g)))))
      (set! xa (+ xa 16))
      (set! ea (+ ea 16)))
    (return (bit-and (bit-and (f32-lt (v128-f32x4-extract sq 0) 10000.0) (f32-lt (v128-f32x4-extract sq 1) 10000.0))
              (bit-and (f32-lt (v128-f32x4-extract sq 2) 10000.0) (f32-lt (v128-f32x4-extract sq 3) 10000.0))))))

;; Second half of SiLU, given e = exp(-|gain * x|): dst = x * sigmoid(gain * x), times up when present. gain is 1, or
;; 1.702 for quick GELU. Returns 0, or 5 when an input or scaled gate is not finite.
(def- silu_finish ((xa i64) (upa i64) (da i64) (ea i64) (n i64) (gain f32)) -> i64
  (let* ((one f32x4 (v128-splat-f32 1.0)) (nz f32x4 (v128-splat-f32 -0.0))
         (vg f32x4 (v128-f32x4-add (v128-splat-f32 gain) nz)) (steep f32x4 (v128-splat-f32 1073741824.0))
         (z f32x4 (v128-splat-f32 0.0)) (bad f32x4 z) (u f32 1.0) (e i64 (+ xa (shl n 2))) (gap i64 (- upa xa)))
    (while (< xa e)
      (let-mv ((x (ptr f32 mut)) (tp (ptr f32 mut))) (call-leaf act_ptrs xa ea)
        ;; The sigmoid numerator is 1 from zero up, else e. Below 2^-30 both are 1, so a steep ramp selects it.
        (let* ((g f32x4 (load-v128-f32 x 0)) (sg f32x4 (v128-f32x4-mul g vg)) (ex f32x4 (load-v128-f32 tp 0))
               (y f32x4 (v128-f32x4-min (v128-f32x4-max ex (v128-f32x4-mul sg steep)) one)))
          (let ((q0 f32 (f32/ (v128-f32x4-extract y 0) (f32+ (v128-f32x4-extract ex 0) u)))
                (q1 f32 (f32/ (v128-f32x4-extract y 1) (f32+ (v128-f32x4-extract ex 1) u)))
                (q2 f32 (f32/ (v128-f32x4-extract y 2) (f32+ (v128-f32x4-extract ex 2) u)))
                (q3 f32 (f32/ (v128-f32x4-extract y 3) (f32+ (v128-f32x4-extract ex 3) u))))
            (set! y (v128-insert-f32 y 0 q0))
            (set! y (v128-insert-f32 y 1 q1))
            (set! y (v128-insert-f32 y 2 q2))
            (set! y (v128-insert-f32 y 3 q3)))
          (set! y (v128-f32x4-mul g (v128-f32x4-add y nz)))
          ;; A finite value times zero is zero; infinity and NaN leave NaN in the sum.
          (set! bad (v128-f32x4-add bad (v128-f32x4-mul sg z)))
          (let-mv ((d (ptr f32 mut)) (up (ptr f32 mut))) (call-leaf act_ptrs da (+ xa gap))
            (if (!= upa 0)
              (let ((w f32x4 (load-v128-f32 up 0)))
                (set! y (v128-f32x4-mul w y))
                (set! bad (v128-f32x4-add bad (v128-f32x4-mul w z)))))
            (put-v128-f32! d 0 y))))
      (set! xa (+ xa 16))
      (set! ea (+ ea 16))
      (set! da (+ da 16)))
    (return (if (= (f32-eq (v128-f32x4-hsum bad) 0.0) 1) 0 5))))

;; First half of GELU: with a the magnitude of the scaled input, e = -2a for the tanh form or -a^2 for erf. Returns 5
;; when an input or scaled input is not finite.
(def- gelu_exponents ((xa i64) (ea i64) (n i64) (tanh i64)) -> i64
  (let*
    ((outer f32x4
       (v128-f32x4-add (v128-splat-f32 (bits->f32 (if (= tanh 1) 0x3f4c422a 0x3f3504f3))) (v128-splat-f32 -0.0)))
         (inner f32x4 (v128-splat-f32 (bits->f32 0x3d372713))) (z f32x4 (v128-splat-f32 0.0)) (bad f32x4 z)
         (two f32x4 (v128-splat-f32 2.0)) (least f32x4 (v128-splat-f32 -64.0)) (e i64 (+ xa (shl n 2))))
    (while (< xa e)
      (let-mv ((x (ptr f32 mut)) (tp (ptr f32 mut))) (call-leaf act_ptrs xa ea)
        (let* ((v f32x4 (load-v128-f32 x 0)) (g f32x4 v))
          (if (= tanh 1) (set! g (v128-f32x4-add v (v128-f32x4-mul inner (v128-f32x4-mul v (v128-f32x4-mul v v))))))
          (set! g (v128-f32x4-mul g outer))
          (set! bad (v128-f32x4-add bad (v128-f32x4-mul g z)))
          (let ((a f32x4 (v128-f32x4-max g (v128-f32x4-sub z g))) (f f32x4 two))
            (if (!= tanh 1) (set! f a))
            ;; Past -64 the exponential no longer changes a result.
            (put-v128-f32! tp 0 (v128-f32x4-max (v128-f32x4-sub z (v128-f32x4-mul a f)) least)))))
      (set! xa (+ xa 16))
      (set! ea (+ ea 16)))
    (return (if (= (f32-eq (v128-f32x4-hsum bad) 0.0) 1) 0 5))))

;; Second half of GELU, given the exponentials e: the tanh form or the Abramowitz-Stegun erf. Large inputs saturate by
;; rounding, because e then no longer changes 1.
(def- gelu_finish ((x (ptr f32 mut)) (d (ptr f32 mut)) (ep (ptr f32 mut)) (n i64) (tanh i64)) -> i64
  (let* ((root f32x4 (v128-splat-f32 (bits->f32 0x3f3504f3))) (z f32x4 (v128-splat-f32 0.0))
         (one f32x4 (v128-splat-f32 1.0)) (c0 f32x4 (v128-splat-f32 (bits->f32 0x3ea7ba05)))
         (c1 f32x4 (v128-splat-f32 (bits->f32 0x3f87dc22))) (c2 f32x4 (v128-splat-f32 (bits->f32 0x3fba00e3)))
         (c3 f32x4 (v128-splat-f32 (bits->f32 0x3fb5f0e3))) (c4 f32x4 (v128-splat-f32 (bits->f32 0x3e91a98e)))
         (c5 f32x4 (v128-splat-f32 (bits->f32 0x3e827906))) (half f32x4 (v128-splat-f32 0.5))
         (steep f32x4 (v128-splat-f32 (bits->f32 0x7b800000)))
         (least f32x4 (v128-splat-f32 -1.0)) (nz f32x4 (v128-splat-f32 -0.0)) (u f32 1.0) (j i64 0))
    (while (< j n)
        (let* ((v f32x4 (load-v128-f32 x j)) (g f32x4 v) (ex f32x4 (load-v128-f32 ep j)) (y f32x4 one) (de f32x4 ex))
          (if (= tanh 1) (set! y (v128-f32x4-sub one (v128-f32x4-add ex z)))
            (progn (set! g (v128-f32x4-mul v root))
              (set! de (v128-f32x4-mul (v128-f32x4-max g (v128-f32x4-sub z g)) c0))))
          (let ((q0 f32 (f32/ (v128-f32x4-extract y 0) (f32+ (v128-f32x4-extract de 0) u)))
                (q1 f32 (f32/ (v128-f32x4-extract y 1) (f32+ (v128-f32x4-extract de 1) u)))
                (q2 f32 (f32/ (v128-f32x4-extract y 2) (f32+ (v128-f32x4-extract de 2) u)))
                (q3 f32 (f32/ (v128-f32x4-extract y 3) (f32+ (v128-f32x4-extract de 3) u))))
            (set! y (v128-insert-f32 y 0 q0))
            (set! y (v128-insert-f32 y 1 q1))
            (set! y (v128-insert-f32 y 2 q2))
            (set! y (v128-insert-f32 y 3 q3)))
          (if (!= tanh 1)
            (let ((p f32x4 (v128-f32x4-sub (v128-f32x4-mul y c1) c2)))
              (set! p (v128-f32x4-add (v128-f32x4-mul y p) c3))
              (set! p (v128-f32x4-sub (v128-f32x4-mul y p) c4))
              (set! p (v128-f32x4-add (v128-f32x4-mul y p) c5))
              (set! y (v128-f32x4-sub one (v128-f32x4-mul ex (v128-f32x4-mul y p))))))
          ;; A steep factor takes every input past one, which leaves its sign, unless y is too small to matter.
          (let ((s f32x4 (v128-f32x4-min (v128-f32x4-max (v128-f32x4-mul v steep) least) one)))
            (set! y
              (v128-f32x4-mul (v128-f32x4-mul v half) (v128-f32x4-add (v128-f32x4-mul s (v128-f32x4-add y nz)) one))))
          (put-v128-f32! d j y))
      (set! j (+ j 4)))
    (return 0)))

;; d = a + b, or a * b when mul is 1.
(def- add_mul_blocks ((aa i64) (ba i64) (da i64) (n i64) (mul i64)) -> i64
  (let ((nz f32x4 (v128-splat-f32 -0.0)) (e i64 (+ aa (shl n 2))))
    (while (< aa e)
      (let-mv ((a (ptr f32 mut)) (b (ptr f32 mut))) (call-leaf row_ptrs aa ba)
        (let ((x f32x4 (load-v128-f32 a 0)) (y f32x4 (v128-f32x4-add (load-v128-f32 b 0) nz)))
          (if (= mul 1) (set! y (v128-f32x4-mul x y)) (set! y (v128-f32x4-add x y)))
          (let-mv ((d (ptr f32 mut)) (_d (ptr f32 mut))) (call-leaf row_ptrs da 0) (put-v128-f32! d 0 y))))
      (set! aa (+ aa 16))
      (set! ba (+ ba 16))
      (set! da (+ da 16)))
    (return 0)))

;; d = (x - mean) / denom, then times w unless its address is zero, and then plus b likewise.
(def- scale_blocks ((xa i64) (wa i64) (ba i64) (da i64) (n i64) (mean f32) (denom f32)) -> i64
  (let* ((nz f32x4 (v128-splat-f32 -0.0)) (vm f32x4 (v128-f32x4-add (v128-splat-f32 mean) nz))
         (e i64 (+ xa (shl n 2))) (wgap i64 (- wa xa)) (bgap i64 (- ba xa)))
    (while (< xa e)
      (let-mv ((x (ptr f32 mut)) (d (ptr f32 mut))) (call-leaf map_ptrs xa da)
        (let ((y f32x4 (v128-f32x4-sub (load-v128-f32 x 0) vm)))
          (let ((q0 f32 (f32/ (v128-f32x4-extract y 0) denom))
                (q1 f32 (f32/ (v128-f32x4-extract y 1) denom))
                (q2 f32 (f32/ (v128-f32x4-extract y 2) denom))
                (q3 f32 (f32/ (v128-f32x4-extract y 3) denom)))
            (set! y (v128-insert-f32 y 0 q0))
            (set! y (v128-insert-f32 y 1 q1))
            (set! y (v128-insert-f32 y 2 q2))
            (set! y (v128-insert-f32 y 3 q3)))
          (if (!= wa 0)
            (let-mv ((w (ptr f32 mut)) (b (ptr f32 mut))) (call-leaf map_ptrs (+ xa wgap) (+ xa bgap))
              (set! y (v128-f32x4-mul (load-v128-f32 w 0) (v128-f32x4-add y nz)))
              (if (!= ba 0) (set! y (v128-f32x4-add (load-v128-f32 b 0) y)))))
          (put-v128-f32! d 0 y)))
      (set! xa (+ xa 16))
      (set! da (+ da 16)))
    (return 0)))

;; Copy n words. Past r words the first one repeats.
(def- copy32 ((sa i64) (da i64) (n i64) (r i64)) -> i64
  (let ((k i64 0))
    (while (< k n)
      (let-mv ((s (ptr f32 mut)) (d (ptr f32 mut)))
        (call-leaf row_ptrs (+ sa (if (< k r) (shl k 2) 0)) (+ da (shl k 2)))
        (put-f32! d 0 (load-f32 s 0)))
      (set! k (+ k 1)))
    (return 0)))

;; Map one row of n lanes. kind is a GELU variant (0 to 2), 3 for SiLU gated by w when present, 4 for (x - mean) /
;; denom with optional w and then b, 7 for x + w, or 8 for x * w. tmp holds 80 lanes: activations keep 64 exponents
;; there, and a short tail runs as one block.
(def- map_row ((kind i64) (xa i64) (wa i64) (ba i64) (da i64) (tmp i64) (n i64) (mean f32) (denom f32)) -> i64
  (let ((i i64 0) (rc i64 0))
    (while (and (< i n) (= rc 0))
      (let*
        ((left i64 (- n i)) (o i64 (shl i 2)) (c i64 (if (or (< left 64) (>= kind 4)) (bit-and left -4) 64))
         (x i64 (+ xa o))
             (w i64 (if (= wa 0) 0 (+ wa o))) (b i64 (if (= ba 0) 0 (+ ba o))) (d i64 (+ da o)))
        (if (= c 0)
          (progn
            (set! c 4)
            (set! d (+ tmp 304))
            (call-leaf copy32 x (+ tmp 256) 4 left)
            (set! x (+ tmp 256))
            (if (!= w 0) (progn (call-leaf copy32 w (+ tmp 272) 4 left) (set! w (+ tmp 272))))
            (if (!= b 0) (progn (call-leaf copy32 b (+ tmp 288) 4 left) (set! b (+ tmp 288))))))
        (cond
          ((< kind 2)
           (set! rc (call-leaf gelu_exponents x tmp c kind))
           (call-leaf exp_blocks tmp 0.0 c)
           (let-mv ((xp (ptr f32 mut)) (dp (ptr f32 mut))) (call-leaf map_ptrs x d)
             (let-mv ((ep (ptr f32 mut)) (_e (ptr f32 mut))) (call-leaf map_ptrs tmp tmp)
               (call-leaf gelu_finish xp dp ep c kind))))
          ((< kind 4)
           (let ((gain f32 (if (= kind 2) (bits->f32 0x3fd9db23) 1.0)))
             (call-leaf exp_row tmp 0.0 c (call-leaf silu_exponents x tmp c gain))
             (set! rc (call-leaf silu_finish x w d tmp c gain))))
          ((= kind 4) (call-leaf scale_blocks x w b d c mean denom))
          (t (call-leaf add_mul_blocks x w d c (- kind 7))))
        (if (< left 4) (call-leaf copy32 d (+ da o) left left))
        (set! i (+ i c))))
    (return rc)))

;; ---- Row primitives ----

;; Sum of x, or of (x - mean)^2 when square is 1, over 8 interleaved partials folded pairwise. A short tail runs as
;; one block at tmp padded with mean, whose terms are 0. No partial is ever -0, so adding 0 changes nothing.
(def- sum_row ((xa i64) (mean f32) (n i64) (square i64) (tmp i64)) -> f32
  (let* ((vm f32x4 (v128-f32x4-add (v128-splat-f32 mean) (v128-splat-f32 -0.0))) (lo f32x4 (v128-splat-f32 0.0))
         (hi f32x4 lo))
    (while (> n 0)
      (if (< n 8)
        (progn
          (let-mv ((p (ptr f32 mut)) (_p (ptr f32 mut))) (call-leaf sum_ptrs tmp 0)
            (put-v128-f32! p 0 vm)
            (put-v128-f32! p 4 vm))
          (call-leaf copy32 xa tmp n n)
          (set! xa tmp)))
      (let-mv ((x (ptr f32 mut)) (_x (ptr f32 mut))) (call-leaf sum_ptrs xa 0)
        (let ((u f32x4 (v128-f32x4-sub (load-v128-f32 x 0) vm)) (v f32x4 (v128-f32x4-sub (load-v128-f32 x 4) vm)))
          (if (= square 1) (progn (set! u (v128-f32x4-mul u u)) (set! v (v128-f32x4-mul v v))))
          (set! lo (v128-f32x4-add lo u))
          (set! hi (v128-f32x4-add hi v))))
      (set! xa (+ xa 32))
      (set! n (- n 8)))
    (return (f32+ (f32+ (f32+ (v128-f32x4-extract lo 0) (v128-f32x4-extract lo 1))
                        (f32+ (v128-f32x4-extract lo 2) (v128-f32x4-extract lo 3)))
                  (f32+ (f32+ (v128-f32x4-extract hi 0) (v128-f32x4-extract hi 1))
                        (f32+ (v128-f32x4-extract hi 2) (v128-f32x4-extract hi 3)))))))

;; Rotate the single pair at sa and sa + gap by the cosine at ca and the sine at na.
(def- rope_pair ((sa i64) (da i64) (ca i64) (na i64) (gap i64)) -> i64
  (let-mv ((s (ptr f32 mut)) (s2 (ptr f32 mut))) (call-leaf tail_ptrs sa (+ sa gap))
    (let-mv ((d (ptr f32 mut)) (d2 (ptr f32 mut))) (call-leaf tail_ptrs da (+ da gap))
      (let-mv ((co (ptr f32 mut)) (si (ptr f32 mut))) (call-leaf tail_ptrs ca na)
        (let ((u f32 (load-f32 s 0)) (v f32 (load-f32 s2 0)) (c f32 (load-f32 co 0)) (n f32 (load-f32 si 0)))
          (put-f32! d 0 (f32- (f32* u c) (f32* v n)))
          (put-f32! d2 0 (f32+ (f32* u n) (f32* v c)))
          (return 0))))))

;; Rotate one head. Mode 1 pairs adjacent lanes; any other mode pairs lane j with lane j + hd/2.
(def ampk_tx_rope_head ((sa i64) (da i64) (ca i64) (na i64) (hd i64) (mode i64)) -> i64
  (let* ((nz f32x4 (v128-splat-f32 -0.0)) (near i64 (if (= mode 1) 1 0)) (half i64 (shr hd 1))
         (gap i64 (if (= near 1) 16 (shl half 2))) (step i64 (shl 16 near)))
    (while (>= half 4)
      (let-mv ((s (ptr f32 mut)) (s2 (ptr f32 mut))) (call-leaf rope_ptrs sa (+ sa gap))
        (let-mv ((d (ptr f32 mut)) (d2 (ptr f32 mut))) (call-leaf rope_ptrs da (+ da gap))
          (let-mv ((co (ptr f32 mut)) (si (ptr f32 mut))) (call-leaf rope_ptrs ca na)
            (let* ((u f32x4 (load-v128-f32 s 0)) (v f32x4 (load-v128-f32 s2 0))
                   (c f32x4 (v128-f32x4-add (load-v128-f32 co 0) nz))
                   (n f32x4 (v128-f32x4-add (load-v128-f32 si 0) nz)))
              (if (= near 1)
                (let ((a f32x4 (v128-unpacklo-f32 u v)) (b f32x4 (v128-unpackhi-f32 u v)))
                  (set! u (v128-unpacklo-f32 a b)) (set! v (v128-unpackhi-f32 a b))))
              (let ((x f32x4 (v128-f32x4-sub (v128-f32x4-mul u c) (v128-f32x4-mul v n)))
                    (y f32x4 (v128-f32x4-add (v128-f32x4-mul u n) (v128-f32x4-mul v c))))
                (if (= near 1)
                  (let ((a f32x4 (v128-unpacklo-f32 x y))) (set! y (v128-unpackhi-f32 x y)) (set! x a)))
                (put-v128-f32! d 0 x)
                (put-v128-f32! d2 0 y))))))
      (set! sa (+ sa step))
      (set! da (+ da step))
      (set! ca (+ ca 16))
      (set! na (+ na 16))
      (set! half (- half 4)))
    (if (= near 1) (set! gap 4))
    (while (> half 0)
      (call-leaf rope_pair sa da ca na gap)
      (set! sa (+ sa (shl 4 near)))
      (set! da (+ da (shl 4 near)))
      (set! ca (+ ca 4))
      (set! na (+ na 4))
      (set! half (- half 1)))
    (return 0)))

;; Rotate the heads of one row in place.
(def- rope_row ((xa i64) (ca i64) (na i64) (hd i64) (mode i64) (heads i64)) -> i64
  (while (> heads 0)
    (call-leaf ampk_tx_rope_head xa xa ca na hd mode)
    (set! xa (+ xa (shl hd 2)))
    (set! heads (- heads 1)))
  (return 0))

;; Narrow n finite values to a binary16 KV row with ties to even, or return 5 at the first value outside its range.
(def- f16_row ((src i64) (dst i64) (n i64)) -> i64
  (let ((rc i64 0))
    (while (> n 0)
      (let-mv ((s (ptr u32)) (_s i64)) (call-leaf u32_ptr src)
        (let-mv ((d (ptr u16 mut)) (_d i64)) (call-leaf u16_ptr dst)
          (let* ((u i64 (ptr-load-u32 s 0)) (x i64 (bit-and u 0x7fffffff)) (v i64 (- x 0x38000000)) (shift i64 13)
                 (half i64 0xfff))
            (if (>= x 0x477ff000) (progn (set! rc 5) (break)))
            (if (< x 0x38800000)
              ;; A subnormal result shifts further. From 25 places on the value is below half of the smallest one.
              (progn (set! v (bit-or (bit-and x 0x7fffff) 0x800000))
                     (set! shift (- 126 (shr x 23)))
                     (if (> shift 25) (set! shift 25))
                     (set! half (- (shl 1 (- shift 1)) 1))))
            (ptr-put-u16! d 0
              (bit-or (bit-and (shr u 16) 0x8000) (shr (+ v (+ half (bit-and (shr v shift) 1))) shift))))))
      (set! src (+ src 4))
      (set! dst (+ dst 2))
      (set! n (- n 1)))
    (return rc)))

;; Repack nb A8_32 blocks (scale, sum, 32 lanes) as Q8_0 KV blocks (scale, 32 lanes).
(def ampk_tx_q8_row ((src i64) (dst i64) (nb i64)) -> i64
  (while (> nb 0)
    (let-mv ((s (ptr u8 mut)) (_s i64)) (call-leaf u8_ptr src)
      (let-mv ((d (ptr u8 mut)) (_d i64)) (call-leaf u8_ptr dst)
        (ptr-put-u8! d 0 (ptr-load-u8 s 0))
        (ptr-put-u8! d 1 (ptr-load-u8 s 1))
        (put-v128-u8! d 2 (load-v128-u8 s 4))
        (put-v128-u8! d 18 (load-v128-u8 s 20))))
    (set! src (+ src 36))
    (set! dst (+ dst 34))
    (set! nb (- nb 1)))
  (return 0))

;; Store n lanes as a KV row of tensor type fmt: binary16 for 1. For 8, Q8_0, check the lanes and ask for their quantizer,
;; whose blocks ampk_tx_q8_row then takes. No other type is supported.
(def ampk_tx_kv_row ((src i64) (dst i64) (n i64) (fmt i64)) -> i64
  (if (= fmt 1) (return (call-leaf f16_row src dst n)))
  (if (!= fmt 8) (return 4))
  (while (> n 0)
    (set! n (- n 1))
    (if (>= (bit-and (call-leaf u32_at src n) 0x7fffffff) 0x7f800000) (return 5)))
  (return 17))

;; ---- Dot products and attention kernels ----

;; Add the last r products, 0 to 7 of them, to the 8 partials of a dot product, and fold the partials pairwise.
(def- fold8 ((p0 f32) (p1 f32) (p2 f32) (p3 f32) (p4 f32) (p5 f32) (p6 f32) (p7 f32) (wa i64) (xa i64) (r i64)) -> f32
  (if (> r 0)
    (let-mv ((w (ptr f32 mut)) (x (ptr f32 mut))) (call-leaf dot_ptrs wa xa)
      (set! p0 (f32+ p0 (f32* (load-f32 w 0) (load-f32 x 0))))
      (if (> r 1) (set! p1 (f32+ p1 (f32* (load-f32 w 1) (load-f32 x 1)))))
      (if (> r 2) (set! p2 (f32+ p2 (f32* (load-f32 w 2) (load-f32 x 2)))))
      (if (> r 3) (set! p3 (f32+ p3 (f32* (load-f32 w 3) (load-f32 x 3)))))
      (if (> r 4) (set! p4 (f32+ p4 (f32* (load-f32 w 4) (load-f32 x 4)))))
      (if (> r 5) (set! p5 (f32+ p5 (f32* (load-f32 w 5) (load-f32 x 5)))))
      (if (> r 6) (set! p6 (f32+ p6 (f32* (load-f32 w 6) (load-f32 x 6)))))))
  (return (f32+ (f32+ (f32+ p0 p1) (f32+ p2 p3)) (f32+ (f32+ p4 p5) (f32+ p6 p7)))))

;; Dot products of one weight row with two activation rows, or of one activation row with two weight rows, 8 partials each.
;; Equal outputs mean there is no second row.
;; All loads come before the first store.
(def- dot_pair ((wa i64) (xa i64) (ya i64) (n i64) (outa i64) (outb i64)) -> i64
  ;; Adding -0 keeps every value and marks the weights quiet, which spares AArch64 a fix-up per product.
  (let* ((nz f32x4 (v128-splat-f32 -0.0)) (a0 f32x4 (v128-splat-f32 0.0)) (a1 f32x4 a0) (b0 f32x4 a0) (b1 f32x4 a0)
         (e i64 (+ wa (shl (bit-and n -8) 2))) (r i64 (bit-and n 7)))
    (while (< wa e)
      (let-mv ((w (ptr f32 mut)) (x (ptr f32 mut))) (call-leaf mat_ptrs wa xa)
        (let ((u f32x4 (v128-f32x4-add (load-v128-f32 w 0) nz)) (v f32x4 (v128-f32x4-add (load-v128-f32 w 4) nz)))
          (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul (load-v128-f32 x 0) u)))
          (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul (load-v128-f32 x 4) v)))
          (if (!= outa outb)
            (let-mv ((y (ptr f32 mut)) (_y (ptr f32 mut))) (call-leaf mat_ptrs ya ya)
              (set! b0 (v128-f32x4-add b0 (v128-f32x4-mul (load-v128-f32 y 0) u)))
              (set! b1 (v128-f32x4-add b1 (v128-f32x4-mul (load-v128-f32 y 4) v)))))))
      (set! wa (+ wa 32))
      (set! xa (+ xa 32))
      (set! ya (+ ya 32)))
    ;; A vector cannot stay live across a call, so the second row waits as scalars.
    (let ((q0 f32 (v128-f32x4-extract b0 0)) (q1 f32 (v128-f32x4-extract b0 1))
          (q2 f32 (v128-f32x4-extract b0 2)) (q3 f32 (v128-f32x4-extract b0 3))
          (q4 f32 (v128-f32x4-extract b1 0)) (q5 f32 (v128-f32x4-extract b1 1))
          (q6 f32 (v128-f32x4-extract b1 2)) (q7 f32 (v128-f32x4-extract b1 3)))
      (let-mv ((o (ptr f32 mut)) (p (ptr f32 mut))) (call-leaf mat_ptrs outa outb)
        (let ((s f32 (call-leaf fold8
                        (v128-f32x4-extract a0 0) (v128-f32x4-extract a0 1)
                        (v128-f32x4-extract a0 2) (v128-f32x4-extract a0 3)
                        (v128-f32x4-extract a1 0) (v128-f32x4-extract a1 1)
                        (v128-f32x4-extract a1 2) (v128-f32x4-extract a1 3) wa xa r)))
          (if (!= outa outb) (put-f32! p 0 (call-leaf fold8 q0 q1 q2 q3 q4 q5 q6 q7 wa ya r)))
          (put-f32! o 0 s))))
    (return 0)))

;; Dot products of g weight rows, ps bytes apart, with m activation rows of n lanes. xs and ys hold the addresses of the
;; activation rows and of their results. The first weight row's result goes to byte off, and the next follow it.
;; Activation rows run in pairs. An odd last one, such as the input of an LSTM gate, takes the weight rows in pairs
;; instead, because dot_pair computes two products in nearly the time of one.
(def- dot_rows ((wa i64) (ps i64) (g i64) (xs i64) (m i64) (n i64) (ys i64) (off i64)) -> i64
  (let ((w i64 wa) (o i64 off) (e i64 (bit-and m -2)) (i i64 0) (end i64 (+ off (shl g 2))))
    (while (and (< o end) (> e 0))
      (set! i 0)
      (while (< i e)
        (let-mv ((x i64) (y i64)) (call-leaf cell_pair (+ xs (* i (sizeof Cell))))
          (let-mv ((oa i64) (ob i64)) (call-leaf cell_pair (+ ys (* i (sizeof Cell))))
            (call-leaf dot_pair w x y n (+ oa o) (+ ob o))))
        (set! i (+ i 2)))
      (set! w (+ w ps))
      (set! o (+ o 4)))
    (if (= e m) (return 0))
    (let ((x i64 (call-leaf cell_at xs e)) (oa i64 (+ (call-leaf cell_at ys e) off)))
      (while (> g 0)
        (let ((k i64 (if (> g 1) 1 0)))
          (call-leaf dot_pair x wa (+ wa (* k ps)) n oa (+ oa (shl k 2))))
        (set! wa (+ wa (shl ps 1)))
        (set! oa (+ oa 8))
        (set! g (- g 2)))
      (return 0))))

;; GEMM of weight rows o to end with m activation rows of n lanes: ys[i][o] = w[o] . xs[i], plus bias[o] unless bias is
;; null. The speech and vision encoders call it from ampk_run.c. Returns 5 when a result is not finite.
(def ampk_gemm_f32_rows ((w (ptr f32)) (bias (ptr f32)) (xs (ptr u8)) (ys (ptr u8)) (m i64) (n i64) (o i64)
                         (end i64)) -> i64
  (let ((at i64 (shl o 2)) (rc i64 0))
    (call-leaf dot_rows (+ (ptr-addr w) (* at n)) (shl n 2) (- end o) (ptr-addr xs) m n (ptr-addr ys) at)
    (while (and (> m 0) (= rc 0))
      (set! m (- m 1))
      (let ((y i64 (+ (call-leaf cell_at (ptr-addr ys) m) at)))
        (set! rc (call-leaf store_run y y (- (+ (ptr-addr bias) at) y) (- end o) (if (ptr-null? bias) 0 1)))))
    (return rc)))

;; Add e * lane to each query's 64-lane sum for 16 lanes of a Q8_0 row at va with scale d. e is at sca, 256 bytes
;; apart per query like the sums at ta.
(def- value_q8 ((va i64) (d f32) (sca i64) (qc i64) (ta i64)) -> i64
  (let-mv ((v (ptr u8 mut)) (_v i64)) (call-leaf u8_ptr va)
    (let* ((up i16x8 (v128-splat-i16 0x4b00)) (zz u8x16 (v128-splat-u8 0))
           (perm f64x2 (v128-unpacklo-f64 (v128-splat-i64 0x0705030106040200) (v128-splat-i64 0x0f0d0b090e0c0a08)))
           ;; A flipped byte under exponent 0x4b00 is 2^23 + lane + 128, so one exact subtraction converts it.
           (off f32x4 (v128-splat-f32 8388736.0)) (dv f32x4 (v128-splat-f32 d))
           (bp u8x16 (v128-swizzle-u8 (v128-u8x16-xor (load-v128-u8 v 0) (v128-splat-u8 128)) perm))
           (lo u8x16 (v128-unpacklo-u8 bp zz)) (hi u8x16 (v128-unpackhi-u8 bp zz))
           (l0 i16x8 (v128-unpacklo-i16 lo up)) (l1 i16x8 (v128-unpackhi-i16 lo up))
           (h0 i16x8 (v128-unpacklo-i16 hi up)) (h1 i16x8 (v128-unpackhi-i16 hi up))
           (v0 f32x4 (v128-f32x4-mul dv (v128-f32x4-sub (v128-unpacklo-f32 l0 l1) off)))
           (v1 f32x4 (v128-f32x4-mul dv (v128-f32x4-sub (v128-unpackhi-f32 l0 l1) off)))
           (v2 f32x4 (v128-f32x4-mul dv (v128-f32x4-sub (v128-unpacklo-f32 h0 h1) off)))
           (v3 f32x4 (v128-f32x4-mul dv (v128-f32x4-sub (v128-unpackhi-f32 h0 h1) off))))
      (while (> qc 0)
        (let-mv ((s (ptr f32 mut)) (o (ptr f32 mut))) (call-leaf dot_ptrs sca ta)
          (let ((e f32x4 (v128-splat-f32 (load-f32 s 0))))
            (put-v128-f32! o 0 (v128-f32x4-add (load-v128-f32 o 0) (v128-f32x4-mul e v0)))
            (put-v128-f32! o 4 (v128-f32x4-add (load-v128-f32 o 4) (v128-f32x4-mul e v1)))
            (put-v128-f32! o 8 (v128-f32x4-add (load-v128-f32 o 8) (v128-f32x4-mul e v2)))
            (put-v128-f32! o 12 (v128-f32x4-add (load-v128-f32 o 12) (v128-f32x4-mul e v3)))))
        (set! sca (+ sca 256))
        (set! ta (+ ta 256))
        (set! qc (- qc 1)))
      (return 0))))

;; Weighted sums at ta of nb blocks (1 or 2) of tlen Q8_0 KV rows at va, step bytes apart, for qc queries.
(def- values_q8 ((va i64) (step i64) (sca i64) (tlen i64) (qc i64) (nb i64) (ta i64)) -> i64
  (let ((b i64 0) (end i64 (+ ta (shl qc 8))) (o i64 ta))
    (while (< o end)
      (let-mv ((p (ptr f32 mut)) (_p (ptr f32 mut))) (call-leaf val_ptrs o o)
        (put-v128-f32! p 0 (v128-splat-f32 0.0)))
      (set! o (+ o 16)))
    (while (> tlen 0)
      (let* ((block i64 (+ va (* b 34))) (d f32 (call-leaf half_at block)) (o i64 (+ ta (shl b 7))))
        (call-leaf value_q8 (+ block 2) d sca qc o)
        (call-leaf value_q8 (+ block 18) d sca qc (+ o 64)))
      (set! b (+ b 1))
      (if (= b nb) (progn (set! b 0) (set! va (+ va step)) (set! sca (+ sca 4)) (set! tlen (- tlen 1)))))
    (return 0)))

;; ---- Weight matrices ----
;; mo is the byte offset of a Mat inside the Tx record.

;; Resolve weight view vw into a Mat. Rows form groups of step, the smallest unit a worker owns.
(def- mat_init ((c (slice u8 mut)) (mo i64) (vw i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (u> mo (offsetof Tx m2))) (return 1))
  (let* ((v i64 (call-leaf view_rec (field-get Tx plan c 0) vw))
         (e i64 (call-leaf ten_rec (field-get Tx tensors c 0) v)) (weights i64 (field-get Tx weights c 0))
         (kind i64 (call-leaf u32_at e 1)) (dt i64 (bit-and kind 0xffff)) (layout i64 (shr kind 16))
         (k i64 (call-leaf u32_at e 4)) (rows i64 (call-leaf u32_at v 6)) (feat i64 (field-get Tx feat c 0))
         (q8 i64 (if (= dt 8) 1 0)) (q4k i64 (if (= dt 12) 1 0)) (nb i64 (shr k 5)) (inline i64 (if (= layout 0) 1 0))
         (p i64 (call-leaf ten_data e v weights)) (s i64 (+ weights (call-leaf u64_at e 6)))
         (q i64 s) (ps i64 0) (qs i64 (shl nb 1)) (hs i64 0) (qst i64 0) (step i64 1) (four i64 0))
    (cond
      ((<= dt 1) (set! nb k) (set! ps (shl k (- 2 dt))) (set! four dt))
      ((>= dt 12)
       (set! nb (shr k 8))
       (set! hs (if (= q4k 1) 144 210))
       (set! qst hs)
       (set! q p)
       (set! four (bit-and feat (if (= q4k 1) 8 16)))
       (cond
         ((= layout 3) (set! p s) (set! hs (if (= q4k 1) 16 18)) (set! qst (if (= q4k 1) 128 192)))
         ((= q4k 1) (set! q (+ q 16)))
         (t (set! p (+ p 192))))
       (set! ps (* nb hs))
       (set! qs (* nb qst)))
      ((= inline 1) (set! ps (* nb (if (= q8 1) 34 18))) (set! four (bit-and feat q8)))
      (t (set! ps (shl nb (+ q8 4))) (set! step (shl layout 2))))
    (if (!= four 0) (set! step 4))
    (field-put! Mat dt c mo dt)
    (field-put! Mat layout c mo layout)
    (field-put! Mat d0 c mo k)
    (field-put! Mat rows c mo rows)
    (field-put! Mat nb c mo nb)
    (field-put! Mat p c mo p)
    (field-put! Mat q c mo q)
    (field-put! Mat ps c mo ps)
    (field-put! Mat qs c mo qs)
    (field-put! Mat hs c mo hs)
    (field-put! Mat qst c mo qst)
    (field-put! Mat step c mo step)
    (field-put! Mat bias c mo 0)
    (field-put! Mat inp c mo 0)
    (field-put! Mat outp c mo 0)
    (field-put! Mat check c mo 0)
    (field-put! Mat items c mo (udiv (+ rows (- step 1)) step))
    ;; Bit layout of a mask per type: dense formats use the inline layout, K-quants also the split one, and 32-lane
    ;; blocks the interleaved ones.
    (return (if (and (< layout 4) (= (bit-and (shr (cond ((<= dt 1) 1) ((or (= q4k 1) (= dt 14)) 9)
                                                          ((or (= q8 1) (= dt 2)) 7) (t 0)) layout) 1) 1)) 0 4))))

;; The matrix of a MATMUL record: weights vw, inputs vin, outputs vout, and an optional bias.
(def- matmul_init ((c (slice u8 mut)) (mo i64) (fl i64) (vw i64) (vin i64) (vout i64) (vb i64)) -> i64
  (let ((rc i64 (call-leaf mat_init c mo vw)))
    (if (or (!= (len c) (sizeof Tx)) (u> mo (offsetof Tx m2))) (return 1))
    (field-put! Mat vin c mo vin)
    (field-put! Mat vout c mo vout)
    (field-put! Mat rows_n c mo (field-get Tx n c 0))
    (if (!= (bit-and fl 4) 0) (field-put! Mat bias c mo (call-leaf param_at c vb)))
    (return rc)))

;; Signed value of a byte.
(def- s8 ((b i64)) -> i64 (return (- (bit-xor b 128) 128)))

;; Expand row r of a matrix to binary32. F32 and F16 keep the bits of each value, NaN payloads and signaling NaNs too.
;; Every other format gives lane j as scale * x - low.
(def- dequant_row ((c (slice u8)) (mo i64) (r i64) (da i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (u> mo (offsetof Tx m2))) (return 1))
  (let*
    ((dt i64 (field-get Mat dt c mo)) (k i64 (field-get Mat d0 c mo)) (step i64 (field-get Mat step c mo))
     (inline i64 (if (= (field-get Mat layout c mo) 0) 1 0)) (wide i64 (if (= dt 8) 32 16))
     ;; An interleaved group holds rf rows in chunks of cw bytes, with its rf scales in q.
     (rf i64 (if (or (= inline 1) (>= dt 12)) 1 step)) (cw i64 (if (= rf 8) 8 wide)) (lane i64 (urem r rf))
     (p i64 (+ (field-get Mat p c mo) (* (- r lane) (field-get Mat ps c mo))))
     (q i64 (+ (field-get Mat q c mo) (* (- r lane) (field-get Mat qs c mo)))) (j i64 0))
    (if (= dt 0) (return (call-leaf copy32 p da k k)))
    (while (and (= dt 1) (< j k))
      (let-mv ((o (ptr f32 mut)) (_o (ptr f32 mut))) (call-leaf val_ptrs (+ da (shl j 2)) 0)
        (put-f32! o 0 (call-leaf half_at (+ p (shl j 1)))))
      (set! j (+ j 1)))
    (while (< j k)
      (let ((scale f32 1.0) (low f32 0.0) (x i64 1))
        (cond
          ((< dt 12)
           (let*
             ((b i64 (shr j 5)) (i i64 (bit-and j (- wide 1)))
              (base i64 (+ p (* (* b rf) (+ wide (shl inline 1))))))
             (set! scale (call-leaf half_at (if (= inline 1) base (+ q (shl (+ (* b rf) lane) 1)))))
             (set! x (call-leaf byte_at (+ (+ base (shl inline 1))
                                           (+ (* (+ (* (udiv i cw) rf) lane) cw) (bit-and i (- cw 1))))))
             (if (= dt 8) (set! x (call-leaf s8 x))
               (progn (if (= inline 0) (set! x (bit-xor x 0x88)))
                 (set! x (- (bit-and (shr x (shl (bit-and (shr j 4) 1) 2)) 15) 8))))))
          (t
           (let*
             ((sb i64 (shr j 8)) (hb i64 (+ p (* sb (field-get Mat hs c mo))))
              (qb i64 (+ q (* sb (field-get Mat qst c mo)))) (g i64 (bit-and (shr j 5) 7)) (l i64 (bit-and j 31))
              (sc i64 0))
             (if (= dt 12)
               ;; Q4_K: 8 groups of 32 lanes with 6-bit scales and minimums packed into 12 bytes.
               (let* ((s i64 (+ (+ hb 4) (bit-and g 3))) (mn i64 0) (b0 i64 (call-leaf byte_at s))
                      (b1 i64 (call-leaf byte_at (+ s 4))) (b2 i64 (call-leaf byte_at (+ s 8))))
                 (set! x (bit-and (shr (call-leaf byte_at (+ (+ qb (shl (shr g 1) 5)) l)) (shl (bit-and g 1) 2)) 15))
                 (if (< g 4) (progn (set! sc (bit-and b0 63)) (set! mn (bit-and b1 63)))
                   (progn (set! sc (bit-or (bit-and b2 15) (shl (shr b0 6) 4)))
                     (set! mn (bit-or (shr b2 4) (shl (shr b1 6) 4)))))
                 (set! low (f32* (call-leaf half_at (+ hb 2)) (i64->f32 mn))))
               ;; Q6_K: two halves of 4 groups, low nibbles first and then 2-bit tops, with 16 signed scales.
               (let* ((half i64 (shr g 2)) (gg i64 (bit-and g 3))
                      (lb i64 (call-leaf byte_at (+ (+ qb (shl half 6)) (+ l (shl (bit-and gg 1) 5)))))
                      (top i64 (shr (call-leaf byte_at (+ (+ qb 128) (+ (shl half 5) l))) (shl gg 1))))
                 (set! x (- (bit-or (bit-and (shr lb (shl (shr gg 1) 2)) 15) (shl (bit-and top 3) 4)) 32))
                 (set! sc (call-leaf s8 (call-leaf byte_at (+ (+ hb (shl half 3)) (+ (shr l 4) (shl gg 1))))))
                 (set! hb (+ hb 16))))
             (set! scale (f32* (call-leaf half_at hb) (i64->f32 sc))))))
        (let-mv ((o (ptr f32 mut)) (_o (ptr f32 mut))) (call-leaf val_ptrs (+ da (shl j 2)) 0)
          (put-f32! o 0 (f32- (f32* scale (i64->f32 x)) low))))
      (set! j (+ j 1)))
    (return 0)))

;; Copy cnt results at sa to da, plus the bias at da + gap when bias is 1. Returns 5 when a result is not finite.
(def- store_run ((sa i64) (da i64) (gap i64) (cnt i64) (bias i64)) -> i64
  (let ((z f32x4 (v128-splat-f32 0.0)) (nz f32x4 (v128-splat-f32 -0.0)) (bad f32x4 (v128-splat-f32 0.0)))
    (while (>= cnt 4)
      (let-mv ((s (ptr f32 mut)) (d (ptr f32 mut))) (call-leaf run_ptrs sa da)
        (let-mv ((b (ptr f32 mut)) (_b (ptr f32 mut))) (call-leaf run_ptrs (+ da gap) 0)
          (let ((v f32x4 (load-v128-f32 s 0)))
            (if (= bias 1) (set! v (v128-f32x4-add (load-v128-f32 b 0) (v128-f32x4-add v nz))))
            (set! bad (v128-f32x4-add bad (v128-f32x4-mul v z)))
            (put-v128-f32! d 0 v))))
      (set! sa (+ sa 16))
      (set! da (+ da 16))
      (set! cnt (- cnt 4)))
    (while (> cnt 0)
      (let-mv ((s (ptr f32 mut)) (d (ptr f32 mut))) (call-leaf run_ptrs sa da)
        (let-mv ((b (ptr f32 mut)) (_b (ptr f32 mut))) (call-leaf run_ptrs (+ da gap) 0)
          (let ((v f32 (load-f32 s 0)))
            (if (= bias 1) (set! v (f32+ (load-f32 b 0) v)))
            (set! bad (v128-f32x4-add bad (v128-f32x4-mul (v128-splat-f32 v) z)))
            (put-f32! d 0 v))))
      (set! sa (+ sa 4))
      (set! da (+ da 4))
      (set! cnt (- cnt 1)))
    (return (if (= (f32-eq (v128-f32x4-hsum bad) 0.0) 1) 0 5))))

;; Store the pending tile: ng groups of g rows by m activation rows, each run holding one group of one activation row.
;; Adds the bias. A matrix with check set reports a value that is not finite as 5.
(def- store_tile ((c (slice u8)) (mo i64) (j (slice u8)) (ya i64)) -> i64
  (if
    (or (!= (len c) (sizeof Tx)) (u> mo (offsetof Tx m2))
      (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let* ((m i64 (field-get Job m j 0)) (g i64 (field-get Job g j 0)) (ng i64 (field-get Job ng j 0))
         (r0 i64 (field-get Job r j 0)) (tk0 i64 (field-get Job tk j 0)) (left i64 (- (field-get Mat rows c mo) r0))
         (ba i64 (field-get Mat bias c mo)) (outp i64 (field-get Mat outp c mo)) (oa i64 outp) (k i64 0) (i i64 0)
         (rc i64 0))
    ;; A single activation row leaves its runs contiguous.
    (if (= m 1) (progn (set! g (* g ng)) (set! ng 1)))
    ;; Groups step slowest in the tile, but each output row is resolved once.
    (while (< k m)
      (if (and (= i 0) (= outp 0)) (set! oa (call-leaf row_at c (field-get Mat vout c mo) (+ tk0 k))))
      (let ((r i64 (* i g)))
        (set! rc (bit-or rc
                   (call-leaf store_run (+ ya (shl (* (+ (* i m) k) g) 2)) (+ oa (shl (+ r0 r) 2)) (- ba oa)
                     (if (< (- left r) g) (- left r) g) (if (= ba 0) 0 1)))))
      (set! i (+ i 1))
      (if (= i ng) (progn (set! i 0) (set! k (+ k 1)))))
    (return (if (= (field-get Mat check c mo) 0) 0 rc))))

;; Advance one matrix over rows rb to re. Each token class [tb, te) shares a tile width; inside it rows step slowest.
;; Returns the kernel number of the next tile, whose results are stored on the next entry, or 0 when done. A binary32
;; tile of several activation rows, or a binary16 one, is computed here and returns 16.
(def- mat_next ((c (slice u8)) (mo i64) (j (slice u8 mut)) (ya i64)) -> i64
  (if
    (or (!= (len c) (sizeof Tx)) (u> mo (offsetof Tx m2))
      (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208))))
    (return 1))
  (let* ((dt i64 (field-get Mat dt c mo))
         (layout i64 (field-get Mat layout c mo))
         (n i64 (field-get Mat rows_n c mo))
         (feat i64 (field-get Tx feat c 0))
         (nb i64 (field-get Mat nb c mo))
         (q4 i64 (if (= dt 8) 0 1))
         (paired i64 (if (and (= layout 2) (= dt 8)) (bit-and feat 2) 0))
         (wide i64 (if (= (bit-and feat 4) 0) 0 1))
         (r i64 (field-get Job r j 0))
         (re i64 (field-get Job re j 0))
         (tk i64 (field-get Job tk j 0))
         (tb i64 (field-get Job tb j 0))
         (te i64 (field-get Job te j 0))
         (done i64 (field-get Job ng j 0)))
    (if (!= done 0)
      (progn
        (if (!= (call-leaf store_tile c mo j ya) 0) (return 5))
        (set! tk (+ tk (field-get Job m j 0)))
        (if (>= tk te) (progn (set! tk tb) (set! r (+ r (* (field-get Job g j 0) done)))))))
    (if (>= r re)
      (let ((left i64 (- n te)))
        (if (<= left 0) (return 0))
        (set! tb te)
        (set! te n)
        (if (and (!= paired 0) (>= left 4)) (set! te (+ tb (bit-and left (if (and (>= left 8) (= wide 1)) -8 -4)))))
        (set! tk tb)
        (set! r (field-get Job rb j 0))))
    (let* ((left i64 (- re r))
           (span i64 (- te tb))
           (four i64 (if (and (= (field-get Mat step c mo) 4) (>= left 4)) 1 0))
           (fn i64 0)
           (g i64 1)
           (most i64 64)
           (tm i64 4)
           (i i64 0)
           (m i64 (- te tk))
           (ng i64 0)
           (inp i64 (field-get Mat inp c mo)))
      (cond
        ((<= dt 1) (set! fn (if (and (= dt 0) (= m 1)) 33 16)))
        ((= layout 2)
         (set! g 8)
         (if (and (!= paired 0) (>= span 4))
           (progn (set! fn 19) (if (and (>= span 8) (= wide 1)) (set! tm 8))
                  (set! most (if (and (= tm 4) (<= nb 32)) 16 8)))
           (progn (set! fn (+ 24 q4)) (set! tm 16))))
        ((= layout 1) (set! fn (+ 26 q4)) (set! g 4))
        ((>= dt 12)
         (set! fn (+ 22 (shr (- dt 12) 1)))
         (if (= four 1) (progn (set! fn (- fn 2)) (set! g 4) (set! most 16) (set! tm 8))))
        ((= four 1) (set! fn 30) (set! g 4))
        (t (set! fn (+ 31 q4))))
      (if (> m tm) (set! m tm))
      (if (and (= layout 1) (> m 1)) (set! fn (+ fn 2)))
      ;; A tile holds up to 512 results. Every tile of a row block takes the same rows, so size it for the widest.
      (if (> tm span) (set! tm span))
      (set! ng (udiv 512 (* g tm)))
      (if (> ng most) (set! ng most))
      (let ((whole i64 (udiv left g))) (if (> ng whole) (set! ng whole)))
      ;; Kernels for a single weight row take all rows of the tile as one group.
      (if (or (= fn 16) (>= fn 31)) (progn (set! g ng) (set! ng 1)))
      (field-put! Job r j 0 r)
      (field-put! Job tk j 0 tk)
      (field-put! Job tb j 0 tb)
      (field-put! Job te j 0 te)
      (field-put! Job g j 0 g)
      (field-put! Job ng j 0 ng)
      (field-put! Job m j 0 m)
      (field-put! Job nb j 0 nb)
      (field-put! Job hs j 0 (if (or (= fn 16) (>= fn 31)) g (field-get Mat hs c mo)))
      (field-put! Job qst j 0 (field-get Mat qst c mo))
      (let* ((qs i64 (field-get Mat qs c mo)) (ps i64 (field-get Mat ps c mo)) (wa i64 (+ (field-get Mat p c mo) (* r ps))) (oa i64 ya))
        (field-put! Job ps j 0 ps)
        (field-put! Job qs j 0 qs)
        (field-put! Job p j 0 wa)
        (field-put! Job q j 0 (+ (field-get Mat q c mo) (* r qs)))
        ;; Point at the activation rows, and at the results of each for dot_rows. Those pointers follow the 512 results.
        (while (< i m)
          (let ((at i64 (+ (offsetof Job a) (* (bit-and i 15) (sizeof Cell)))))
            (field-put! Cell p j (+ at (+ (* 16 (sizeof Cell)) 2048)) oa)
            (field-put! Cell p j at (if (= inp 0) (call-leaf row_at c (field-get Mat vin c mo) (+ tk i)) inp)))
          (set! oa (+ oa (shl g 2)))
          (set! i (+ i 1)))
        (if (= fn 16)
          (if (= dt 0) (call-leaf dot_rows wa ps g (- ya (* 16 (sizeof Cell))) m nb (+ ya 2048) 0)
            (set! fn (call-leaf half_dots wa ps g m nb ya g)))))
      (return fn))))

;; Run a share of the items of up to three fused matrices, numbered in sequence.
(def- mat_work ((c (slice u8)) (j (slice u8 mut)) (ya i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (while (< (field-get Job k j 0) (field-get Tx mats c 0))
    (let ((k i64 (field-get Job k j 0)) (mo i64 0) (rc i64 0))
      (if (u> k 2) (return 1))
      (set! mo (+ (offsetof Tx m0) (* k (sizeof Mat))))
      (if (= (field-get Job phase j 0) 0)
        (let*
          ((off i64 (field-get Job x0 j 0)) (b i64 (- (field-get Job begin j 0) off))
           (e i64 (- (field-get Job end j 0) off)) (items i64 (field-get Mat items c mo))
           (step i64 (field-get Mat step c mo)) (rows i64 (field-get Mat rows c mo)))
          (if (< b 0) (set! b 0))
          (if (> e items) (set! e items))
          (field-put! Job x0 j 0 (+ off items))
          (field-put! Job rb j 0 (* b step))
          (set! e (* e step))
          ;; Interleaved groups keep their padding rows.
          (if (and (> e rows) (= (bit-and (+ (field-get Mat layout c mo) 1) 2) 0)) (set! e rows))
          (field-put! Job re j 0 e) (field-put! Job r j 0 e) (field-put! Job te j 0 0) (field-put! Job ng j 0 0)
          (field-put! Job phase j 0 1)
          (if (>= (* b step) e) (field-put! Job te j 0 (field-get Mat rows_n c mo)))))
      (set! rc (call-leaf mat_next c mo j ya))
      (if (= rc 0) (progn (field-put! Job phase j 0 0) (field-put! Job k j 0 (+ k 1))))
      (if (and (!= rc 0) (!= rc 16)) (return rc))))
  (return 0))

;; ---- Row operators ----

;; Ask for a quantizer call over n lanes: one half-scale block per 32 lanes, or per 256 when wide is 1.
(def- ask_quant ((j (slice u8 mut)) (src i64) (n i64) (dst i64) (wide i64)) -> i64
  (if (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208))) (return 1))
  (field-put! Job p j 0 src) (field-put! Job nb j 0 n) (field-put! Job dst j 0 dst)
  (return (+ 17 wide)))

;; Mean and scale of one normalized row. Returns 5 when the variance is not finite.
(def- norm_stats ((c (slice u8)) (j (slice u8 mut)) (x i64) (dim i64) (tmp i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let* ((inv f32 (f32/ 1.0 (i64->f32 dim))) (mean f32 0.0) (ve f32 0.0))
    (if (= (field-get Tx op c 0) 3) (set! mean (f32* (call-leaf sum_row x 0.0 dim 0 tmp) inv)))
    (set! ve (f32+ (f32* (call-leaf sum_row x mean dim 1 tmp) inv) (bits->f32 (field-get Tx f0 c 0))))
    (field-put! Job mean j 0 (f32->bits mean))
    (field-put! Job denom j 0 (f32->bits (f32-sqrt ve)))
    (return (if (= (f32-eq (f32* ve 0.0) 0.0) 1) 0 5))))

;; Blocks h to he of a row whose result is quantized: a norm (op 2 or 3) or SwiGLU. Computes up to 256 lanes into the
;; temporaries and asks for their quantizer. A failing block is reported only after the blocks before it are stored.
(def- quant_blocks ((c (slice u8)) (j (slice u8 mut)) (ya i64) (x i64) (dst i64) (he i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let*
    ((h i64 (field-get Job h j 0)) (wide i64 (bit-xor (bit-and (field-get Tx fl c 0) 1) 1))
     (bsz i64 (if (= wide 1) 256 32)) (most i64 (if (= wide 1) 1 8)) (nb i64 (if (< (- he h) most) (- he h) most))
     (glu i64 (if (= (field-get Tx op c 0) 10) 1 0)) (off i64 (shl (* h bsz) 2)) (i i64 0) (rc i64 0))
    (while (and (< i nb) (= rc 0))
      (let ((o i64 (+ off (shl (* i bsz) 2))) (out i64 (+ ya (shl (* i bsz) 2))) (tmp i64 (+ ya 1024)))
        (if (= glu 1)
          (progn
            (set! rc (call-leaf map_row 3 (+ x o) (+ (+ x o) (shl (field-get Tx i0 c 0) 2)) 0 out tmp bsz 0.0 0.0))
            (if (= rc 0) (set! i (+ i 1))))
          (progn
            (call-leaf map_row 4 (+ x o) (+ (field-get Tx t0 c 0) o)
              (if (= (field-get Tx t1 c 0) 0) 0 (+ (field-get Tx t1 c 0) o)) out tmp (* nb bsz)
              (bits->f32 (field-get Job mean j 0)) (bits->f32 (field-get Job denom j 0)))
            (set! i nb)))))
    (if (= i 0) (return rc))
    (field-put! Job err j 0 rc)
    (field-put! Job h j 0 (+ h i))
    (return (call-leaf ask_quant j ya (* i bsz) (+ dst (* h (if (= wide 1) 276 36))) wide))))

;; Store head h/2 of row r in the KV cache, keys on even h and values on odd h. x is the key row. Returns 17 while a
;; Q8_0 row awaits its quantizer.
(def- kv_store ((c (slice u8)) (j (slice u8 mut)) (ya i64) (r i64) (x i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let* ((h i64 (field-get Job h j 0)) (hd i64 (call-leaf meta32 c 60)) (value i64 (bit-and h 1)) (head i64 (shr h 1))
         (row i64 (+ (field-get Tx pos c 0) r)) (ang i64 (shl (* row (shr hd 1)) 2))
         (src i64 (shl (* head hd) 2)) (t1 i64 (field-get Tx t1 c 0))
         (kv i64 (offsetof Tx kv))
         (dst i64 (+ (+ (field-get KvRows at c kv) (* (field-get Tx i0 c 0) (field-get KvRows layer c kv)))
                     (+ (+ (* value (field-get KvRows side c kv)) (* head (field-get KvRows head c kv)))
                        (* row (field-get KvRows row c kv))))))
    (if (!= (field-get Job phase j 0) 0)
      (progn (field-put! Job phase j 0 0)
             (return (call-leaf ampk_tx_q8_row (+ ya 1024) dst (shr hd 5)))))
    (set! src (+ src (if (= value 1) (call-leaf row_at c (field-get Tx v1 c 0) r) x)))
    (if (and (= value 0) (!= t1 0))
      (progn (call-leaf ampk_tx_rope_head src ya (+ (field-get Tx t0 c 0) ang) (+ t1 ang) hd (call-leaf meta32 c 80))
             (set! src ya)))
    (if (= (call-leaf meta32 c 76) 1) (return (call-leaf f16_row src dst hd)))
    ;; Copying the row checks that it is finite.
    (if (!= (call-leaf store_run src ya 0 hd 0) 0) (return 5))
    (field-put! Job phase j 0 1)
    (return (call-leaf ask_quant j ya hd (+ ya 1024) 0))))

;; Rows begin to end of one operator, or blocks begin to end of a single SwiGLU row. h counts heads or blocks in a
;; row.
(def- row_work ((c (slice u8)) (j (slice u8 mut)) (ya i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let*
    ((op i64 (field-get Tx op c 0)) (fl i64 (field-get Tx fl c 0)) (i0 i64 (field-get Tx i0 c 0))
     (t0 i64 (field-get Tx t0 c 0)) (t1 i64 (field-get Tx t1 c 0)) (hd i64 (call-leaf meta32 c 60))
     (solo i64 (field-get Tx blocks c 0)) (quant i64 (if (or (= op 10) (<= op 3)) (bit-and fl 3) 0))
     ;; Norms, sums and products (operators 2, 3, 7, 8 and 17) write view 2, activations and quantizers view 1. The
     ;; other operators work in place.
     (vout i64 (if (= (bit-and (shr 0x2018c op) 1) 1) (field-get Tx v2 c 0) (field-get Tx v1 c 0))) (out i64 0))
    (while (< (field-get Job r j 0) (field-get Job end j 0))
      (let*
        ((r i64 (if (= solo 1) 0 (field-get Job r j 0))) (x i64 (call-leaf row_at c (field-get Tx v0 c 0) r))
         (h i64 (field-get Job h j 0)) (rc i64 (field-get Job err j 0)) (row i64 (+ (field-get Tx pos c 0) r))
         (d i64 (if (or (= op 4) (>= op 18)) x (call-leaf row_at c vout r))) (more i64 0))
        (cond
          ((!= rc 0) (set! out rc) (break))
          ((= op 5)
           (field-put! Job r j 0 (+ r 1))
           (set! out (call-leaf ask_quant j x i0 d (bit-xor (bit-and fl 1) 1)))
           (break))
          ((!= quant 0)
           (let ((he i64 (if (= solo 1) (field-get Job end j 0) (shr i0 (if (= (bit-and fl 1) 1) 5 8)))))
             (if (and (= solo 1) (< h (field-get Job begin j 0)))
               (progn (set! h (field-get Job begin j 0)) (field-put! Job h j 0 h)))
             (if (and (!= op 10) (= h 0)) (set! rc (call-leaf norm_stats c j x i0 ya)))
             (if (and (= rc 0) (< h he)) (set! rc (call-leaf quant_blocks c j ya x d he)))
             (if (= solo 1) (progn (set! out rc) (break)))))
          ((<= op 4)
           ;; A plain norm covers one row of i0 lanes; HEAD_RMSNORM covers i0 heads in place.
           (let* ((dim i64 (if (= op 4) hd i0)) (o i64 (shl (* h dim) 2)))
             (set! rc (call-leaf norm_stats c j (+ x o) dim ya))
             (if (= rc 0)
               (call-leaf map_row 4 (+ x o) t0 t1 (+ d o) ya dim (bits->f32 (field-get Job mean j 0))
                 (bits->f32 (field-get Job denom j 0))))
             (if (and (= op 4) (< (+ h 1) i0)) (set! more 1))))
          ((= op 18)
           (let ((ang i64 (shl (* row (shr hd 1)) 2)))
             (call-leaf rope_row x (+ t0 ang) (+ t1 ang) hd (field-get Tx i1 c 0) i0)))
          ((= op 19)
           (set! rc (call-leaf kv_store c j ya r x))
           (if (< (+ h 1) (shl (call-leaf meta32 c 56) 1)) (set! more 1)))
          (t
           (let ((kind i64 3) (w i64 0) (n i64 i0))
             (if (<= op 8) (progn (set! kind op) (set! w (call-leaf row_at c (field-get Tx v1 c 0) r))))
             (if (= op 10) (set! w (+ x (shl i0 2))))
             (if (= op 11) (set! kind (field-get Tx i1 c 0)))
             (if (= op 17)
               (progn (set! kind 7) (set! n (call-leaf meta32 c 44)) (set! w (+ t0 (shl (* row n) 2)))))
             (set! rc (call-leaf map_row kind x w 0 d ya n 0.0 0.0)))))
        (if (!= rc 0) (progn (set! out rc) (break)))
        (if (= more 1) (field-put! Job h j 0 (+ h 1))
          (progn (field-put! Job h j 0 0) (field-put! Job r j 0 (+ r 1))))))
    (return out)))

;; ---- KV attention (Section 5.6) ----

;; Scale n dots at da into scores at sca, n a multiple of 4. Returns the largest and smallest score, the latter NaN
;; when one is not finite.
(def- score_blocks ((da i64) (sca i64) (n i64) (scale f32)) -> (values f32 f32)
  (let* ((vs f32x4 (v128-f32x4-add (v128-splat-f32 scale) (v128-splat-f32 -0.0))) (z f32x4 (v128-splat-f32 0.0))
         (bad f32x4 z) (top f32x4 (v128-splat-f32 (bits->f32 0xff7fffff)))
         (low f32x4 (v128-splat-f32 (bits->f32 0x7f7fffff))) (e i64 (+ da (shl n 2))))
    (while (< da e)
      (let-mv ((d (ptr f32 mut)) (s (ptr f32 mut))) (call-leaf val_ptrs da sca)
        (let ((v f32x4 (v128-f32x4-mul (load-v128-f32 d 0) vs)))
          (set! bad (v128-f32x4-add bad (v128-f32x4-mul v z)))
          (set! top (v128-f32x4-max v top))
          (set! low (v128-f32x4-min v low))
          (put-v128-f32! s 0 v)))
      (set! da (+ da 16))
      (set! sca (+ sca 16)))
    (return
      (values (f32-max (f32-max (v128-f32x4-extract top 0) (v128-f32x4-extract top 1))
                (f32-max (v128-f32x4-extract top 2) (v128-f32x4-extract top 3)))
              (f32+ (v128-f32x4-hsum bad)
                (f32-min (f32-min (v128-f32x4-extract low 0) (v128-f32x4-extract low 1))
                  (f32-min (v128-f32x4-extract low 2) (v128-f32x4-extract low 3))))))))

;; Turn the tlen dots of one query at da into softmax weights at sca, and merge the running maximum at mxa and sum at
;; mxa + gap. The two fold factors go to fa. Clobbers up to 3 lanes past each tile. Returns 5 when a score is not
;; finite.
(def- score_tile ((da i64) (sca i64) (mxa i64) (gap i64) (fa i64) (tlen i64) (scale f32) (first i64)) -> i64
  (let ((n i64 (bit-and (+ tlen 3) -4)) (a f32 0.0) (b f32 0.0) (l f32 0.0))
    (call-leaf copy32 da (+ da (shl tlen 2)) (- n tlen) 1)
    (let-mv ((m f32) (low f32)) (call-leaf score_blocks da sca n scale)
      (if (= (f32-eq low low) 0) (return 5))
      (call-leaf exp_row sca m n (f32-ge (f32- low m) -103.0))
      (set! l (call-leaf sum_row sca 0.0 tlen 0 da))
      (let-mv ((mx (ptr f32 mut)) (lx (ptr f32 mut))) (call-leaf score_ptrs mxa (+ mxa gap))
        (let-mv ((f (ptr f32 mut)) (_f (ptr f32 mut))) (call-leaf score_ptrs fa fa)
          (if (= first 0)
            (let* ((old f32 (load-f32 mx 0)) (all f32 (f32-max old m)))
              (set! a (call-leaf expdiff1 old all))
              (set! b (call-leaf expdiff1 m all))
              (set! l (f32+ (f32* (load-f32 lx 0) a) (f32* l b)))
              (set! m all)))
          (put-f32! mx 0 m)
          (put-f32! lx 0 l)
          (put-f32! f 0 a)
          (put-f32! f 1 b))))
    (return 0)))

;; Fold n sums at ta into the output row at oa with the two factors at fa: o * a + sum * b, or the sum itself for the
;; first tile. n is a multiple of 4.
(def- fold_row ((oa i64) (ta i64) (fa i64) (first i64) (n i64)) -> i64
  (let-mv ((f (ptr f32 mut)) (_f (ptr f32 mut))) (call-leaf score_ptrs fa fa)
    (let* ((nz f32x4 (v128-splat-f32 -0.0)) (va f32x4 (v128-f32x4-add (v128-splat-f32 (load-f32 f 0)) nz))
           (vb f32x4 (v128-f32x4-add (v128-splat-f32 (load-f32 f 1)) nz)) (e i64 (+ ta (shl n 2))))
      (while (< ta e)
        (let-mv ((o (ptr f32 mut)) (s (ptr f32 mut))) (call-leaf score_ptrs oa ta)
          (let ((x f32x4 (load-v128-f32 s 0)))
            (if (= first 0) (set! x (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 o 0) va) (v128-f32x4-mul x vb))))
            (put-v128-f32! o 0 x)))
        (set! oa (+ oa 16))
        (set! ta (+ ta 16)))
      (return 0))))

;; Attention items: one KV head of one row for all its queries, or a single query when blocks is 1. Up to four queries
;; share each 64-row tile. Per-thread scratch holds 64 weights, a maximum, a sum and an output row per query. Phase 0
;; gets the dots of a tile, phase 1 turns them into weights, and phase 2 folds the 64-lane sums from lane x0 on. Causal
;; attention sees the rows up to its own, and cross attention all rows of the encoder, of which there may be none.
(def- attn_work ((c (slice u8)) (j (slice u8 mut)) (ya i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208)))) (return 1))
  (let* ((heads i64 (call-leaf meta32 c 52)) (kvh i64 (call-leaf meta32 c 56)) (hd i64 (call-leaf meta32 c 60))
         (half i64 (if (= (call-leaf meta32 c 76) 1) 1 0)) (qpk i64 (udiv heads kvh))
         (solo i64 (field-get Tx blocks c 0)) (per i64 (if (= solo 1) heads kvh)) (group i64 (if (= solo 1) 1 qpk))
         (sca i64 (+ (field-get Tx scratch c 0) (* (field-get Job tid j 0) (field-get Tx per_thread c 0))))
         (mxa i64 (+ sca (shl qpk 8))) (oa i64 (+ mxa (shl qpk 3))) (fa i64 (+ ya 2176)) (a8 i64 (+ ya 1024))
         (self i64 (if (= (field-get Tx op c 0) 20) 1 0)) (kv i64 (offsetof Tx kv))
         (kv_row i64 (field-get KvRows row c kv)))
    (while (< (field-get Job r j 0) (field-get Job end j 0))
      (let*
        ((item i64 (field-get Job r j 0)) (row i64 (udiv item per)) (rest i64 (* (- item (* row per)) group))
         (h i64 (field-get Job h j 0)) (left i64 (- group h)) (qc i64 (if (< left 4) left 4))
         (kh i64 (udiv rest qpk)) (lane i64 (shl (* (+ rest h) hd) 2)) (tk i64 (field-get Job tk j 0))
         (vis i64 (if (= self 1) (+ (+ (field-get Tx pos c 0) row) 1) (call-leaf meta32 c 88)))
         (i i64 (field-get Job k j 0)) (phase i64 (field-get Job phase j 0))
         (x0 i64 (field-get Job x0 j 0)) (rc i64 0) (q i64 0) (fn i64 16))
        (cond
          ((<= left 0) (field-put! Job h j 0 0) (field-put! Job r j 0 (+ item 1)))
          ((< i qc)
           ;; Q8_0 keys take quantized queries, one tier call each.
           (let ((cell i64 (+ (offsetof Job a) (* (bit-and i 3) (sizeof Cell)))) (dst i64 (+ a8 (* i 288)))
                 (qi i64 (+ (+ (call-leaf row_at c (field-get Tx v0 c 0) row) lane) (shl (* i hd) 2))))
             (field-put! Job k j 0 (+ i 1))
             (field-put! Cell p j cell (if (= half 1) qi dst))
             (if (= half 0) (return (call-leaf ask_quant j qi hd dst 0)))))
          ((< tk vis)
           (let
             ((tlen i64 (if (< (- vis tk) 64) (- vis tk) 64)) (first i64 (if (= tk 0) 1 0))
              (ko i64 (+ (+ (field-get KvRows at c kv) (* (field-get Tx i0 c 0) (field-get KvRows layer c kv)))
                         (+ (* kh (field-get KvRows head c kv)) (* tk kv_row)))))
             (if (= phase 0)
               (progn
                 (set! phase 1)
                 (field-put! Job phase j 0 1)
                 (field-put! Job p j 0 ko) (field-put! Job q j 0 ko) (field-put! Job ps j 0 kv_row)
                 (field-put! Job qs j 0 0) (field-put! Job g j 0 tlen) (field-put! Job ng j 0 1)
                 (field-put! Job m j 0 qc) (field-put! Job nb j 0 (if (= half 1) hd (shr hd 5)))
                 (field-put! Job hs j 0 64)
                 (set! fn (if (= half 1) (call-leaf half_dots ko kv_row tlen qc hd ya 64) 31))
                 (if (!= fn 16) (return fn))))
             (while (< q qc)
               (if (= phase 1)
                 (set! rc (bit-or rc
                            (call-leaf score_tile (+ ya (shl q 8)) (+ sca (shl q 8)) (+ mxa (shl q 2)) (shl qpk 2)
                              (+ fa (shl q 3)) tlen (bits->f32 (field-get Tx f0 c 0)) first)))
                 (call-leaf fold_row (+ oa (shl (+ (* q hd) x0) 2)) (+ ya (shl q 8)) (+ fa (shl q 3)) first
                   (if (< (- hd x0) 64) (- hd x0) 64)))
               (set! q (+ q 1)))
             (if (!= rc 0) (return 5))
             (set! x0 (if (= phase 1) 0 (+ x0 64)))
             (field-put! Job x0 j 0 x0)
             (if (>= x0 hd) (progn (field-put! Job phase j 0 0) (field-put! Job tk j 0 (+ tk 64)))
               (let ((lanes i64 (if (< (- hd x0) 64) (- hd x0) 64)) (vo i64 (+ ko (field-get KvRows side c kv))))
                 (field-put! Job phase j 0 2)
                 (if (= half 0) (call-leaf values_q8 (+ vo (* (shr x0 5) 34)) kv_row sca tlen qc (shr lanes 5) ya)
                   (set! fn (call-leaf half_sums j (+ vo (shl x0 1)) kv_row sca tlen qc lanes ya)))
                 (if (!= fn 16) (return fn))))))
          (t
           ;; Divide by each sum to finish the online softmax. With no rows, both numerator and sum are 0.
           (if (= vis 0)
             (let ((p i64 oa) (end i64 (+ oa (shl (* qc hd) 2))))
               (while (< p end)
                 (let-mv ((o (ptr f32 mut)) (_o (ptr f32 mut))) (call-leaf score_ptrs p 0)
                   (put-f32! o 0 0.0))
                 (set! p (+ p 4)))))
           (let ((out i64 (+ (call-leaf row_at c (field-get Tx v1 c 0) row) lane)))
             (while (< q qc)
               (let-mv ((l (ptr f32 mut)) (_l (ptr f32 mut))) (call-leaf score_ptrs (+ mxa (shl (+ q qpk) 2)) 0)
                 (call-leaf map_row 4 (+ oa (shl (* q hd) 2)) 0 0 (+ out (shl (* q hd) 2)) ya hd 0.0
                   (if (= vis 0) 0.0 (load-f32 l 0))))
               (set! q (+ q 1))))
           (field-put! Job k j 0 0)
           (field-put! Job tk j 0 0)
           (field-put! Job h j 0 (+ h 4))))))
    (return 0)))

;; ---- Planning ----

;; First and last + 1 byte that buffer view vid covers for n rows, or zeros when that cannot be checked here. No rows
;; cover no bytes, and their end would precede their start.
(def- span ((c (slice u8)) (vid i64) (n i64)) -> (values i64 i64)
  (let* ((v i64 (call-leaf view_rec (field-get Tx plan c 0) vid))
         (mode i64 (call-leaf u32_at v 1))
         (rows i64 (call-leaf u32_at v 6))
         (width i64 (call-leaf u32_at v 5)))
    (if (= mode 1) (set! rows n))
    (if (= mode 2) (set! rows 1))
    (if (or (>= (call-leaf u32_at v 0) 0x80000000)
          (= width 0)
          (= n 0)
          (< rows n)
          (and (> rows 1) (= (call-leaf u32_at v 4) 0)))
      (return (values 0 0)))
    (return (values (call-leaf row_at c vid 0) (+ (call-leaf row_at c vid (- rows 1)) width)))))

;; 1 when buffer views a and b share no byte for n rows: separate spans, or separate columns of one strided buffer.
(def- disjoint ((c (slice u8)) (a i64) (b i64) (n i64)) -> i64
  (let-mv ((a0 i64) (a1 i64))
    (call-leaf span c a n)
    (let-mv ((b0 i64) (b1 i64))
      (call-leaf span c b n)
      (let* ((plan i64 (field-get Tx plan c 0))
             (va i64 (call-leaf view_rec plan a))
             (vb i64 (call-leaf view_rec plan b))
             (stride i64 (call-leaf u32_at va 4))
             (oa i64 (call-leaf u64_at va 1))
             (ob i64 (call-leaf u64_at vb 1))
             (ea i64 (+ oa (call-leaf u32_at va 5)))
             (eb i64 (+ ob (call-leaf u32_at vb 5))))
        (if (or (= a0 0) (= b0 0)) (return 0))
        (if (or (<= a1 b0) (<= b1 a0)) (return 1))
        ;; A zero stride fails both column checks, because no view is empty here.
        (return
          (if (and (= (call-leaf u32_at va 0) (call-leaf u32_at vb 0))
                (= stride (call-leaf u32_at vb 4))
                (<= ea stride)
                (<= eb stride)
                (or (<= ea ob) (<= eb oa)))
            1
            0))))))

;; Add up to two following MATMULs that read the same input and write separate outputs, so one parallel run covers
;; them.
(def- fuse ((c (slice u8 mut))) -> i64
  (if (!= (len c) (sizeof Tx)) (return 0))
  (let* ((plan i64 (field-get Tx plan c 0))
         (n i64 (field-get Tx n c 0))
         (vin i64 (field-get Tx v1 c 0))
         (v2 i64 (field-get Tx v2 c 0))
         (idx i64 (field-get Tx idx c 0))
         (left i64 (- (field-get Tx count c 0) idx))
         (o i64 (+ (field-get Tx ops c 0) (shl idx 6)))
         (mats i64 1)
         (ok i64 (call-leaf disjoint c vin v2 n)))
    (while (and (= ok 1) (< mats 3) (<= mats left))
      (let* ((head i64 (call-leaf u32_at o 0))
             (vout i64 (call-leaf u32_at o 4))
             (mo i64 (+ (offsetof Tx m0) (* mats (sizeof Mat)))))
        (set! ok 0)
        (if (and (= (bit-and head 0xffff) 6)
              (= (call-leaf u32_at o 3) vin)
              (= (call-leaf disjoint c vin vout n) 1))
          (set! ok (bit-and (call-leaf disjoint c v2 vout n)
                     (if (= mats 2) (call-leaf disjoint c (field-get Mat vout c (offsetof Tx m1)) vout n) 1))))
        (if (= ok 1)
          (if (!= (call-leaf matmul_init c mo (shr head 16) (call-leaf u32_at o 2) vin vout (call-leaf u32_at o 5)) 0)
            (set! ok 0)
            (progn (field-put! Tx total c 0 (+ (field-get Tx total c 0) (field-get Mat items c mo)))
                   (set! mats (+ mats 1))))))
      (set! o (+ o 64)))
    (field-put! Tx mats c 0 mats)
    (field-put! Tx idx c 0 (+ idx (- mats 1)))
    (return 0)))

;; Look up the n input tokens in the embedding matrix.
(def- embed ((c (slice u8 mut))) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (let* ((mo i64 (offsetof Tx m0)) (rc i64 (call-leaf mat_init c mo (field-get Tx v0 c 0))) (r i64 0))
    (while (and (< r (field-get Tx n c 0)) (= rc 0))
      (let ((tok i64 (call-leaf u32_at (call-leaf row_at c (field-get Tx v1 c 0) r) 0)))
        (if (>= tok (field-get Mat rows c mo)) (set! rc 1)
          (set! rc (call-leaf dequant_row c mo tok (call-leaf row_at c (field-get Tx v2 c 0) r)))))
      (set! r (+ r 1)))
    (return rc)))

;; Prepare the terminal LOGITS matrix, whose one input row is the last of view 0. Quantized weights first need a run
;; that quantizes the i0 lanes of that row from t0 into the scratch at t1.
(def- plan_logits ((c (slice u8 mut)) (vw i64)) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (let* ((x i64 (call-leaf row_at c (field-get Tx v0 c 0) (- (field-get Tx n c 0) 1)))
         (mo i64 (offsetof Tx m0))
         (scratch i64 (field-get Tx scratch c 0))
         (rc i64 (call-leaf mat_init c mo vw))
         (dense i64 (if (<= (field-get Mat dt c mo) 1) 1 0)))
    (field-put! Mat rows_n c mo 1)
    (field-put! Mat check c mo 1)
    (field-put! Mat outp c mo (field-get Tx logits c 0))
    (field-put! Mat inp c mo (if (= dense 1) x scratch))
    (field-put! Tx total c 0 (if (= dense 1) (field-get Mat items c mo) 1))
    (field-put! Tx blocks c 0 (if (= dense 1) 0 2))
    (field-put! Tx t0 c 0 x)
    (field-put! Tx t1 c 0 scratch)
    (field-put! Tx i0 c 0 (field-get Mat d0 c mo))
    (return rc)))

;; Select the KV rows of the text model, or for cross attention those of the audio encoder: one layer after another,
;; each with its keys before its values. Returns 8 when the model has no encoder.
(def- plan_kv ((c (slice u8 mut)) (cross i64)) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (let* ((kv i64 (offsetof Tx kv)) (own i64 (offsetof Tx own)) (at i64 (field-get KvRows at c own))
         (row i64 (field-get KvRows row c own)) (head i64 (field-get KvRows head c own)) (side i64 (field-get KvRows side c own))
         (layer i64 (field-get KvRows layer c own)))
    (if (= cross 1)
      (let ((hd i64 (call-leaf meta32 c 60)))
        (set! at (field-get Tx enc c 0))
        (set! row (if (= (call-leaf meta32 c 76) 1) (shl hd 1) (* 34 (shr hd 5))))
        (set! head (* (call-leaf meta32 c 88) row))
        (set! side (* (call-leaf meta32 c 56) head))
        (set! layer (shl side 1))))
    (field-put! KvRows at c kv at)
    (field-put! KvRows layer c kv layer)
    (field-put! KvRows side c kv side)
    (field-put! KvRows head c kv head)
    (field-put! KvRows row c kv row)
    (return (if (= at 0) (shl cross 3) 0))))

;; Prepare one operation. Returns 16 when workers must run total items (dyn 1 balances them, 2 stays on this thread),
;; 0 when nothing is left, or an error.
(def- plan_op ((c (slice u8 mut))) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (let* ((op i64 (field-get Tx op c 0))
         (fl i64 (field-get Tx fl c 0))
         (n i64 (field-get Tx n c 0))
         (threads i64 (field-get Tx threads c 0))
         (dyn i64 0)
         (rc i64 0)
         (v1 i64 (field-get Tx v1 c 0))
         (v2 i64 (field-get Tx v2 c 0))
         (v3 i64 (field-get Tx v3 c 0))
         (p0 i64 -1)
         (p1 i64 -1)
         (quant i64 (bit-and fl 3)))
    ;; Bit op of the mask is set for operators 1 to 11, 17 to 21 and 28.
    (if (or (> op 28) (= (bit-and (shr 0x103e0ffe op) 1) 0)) (return 4))
    (field-put! Tx mats c 0 1)
    (field-put! Tx total c 0 n)
    (field-put! Tx blocks c 0 0)
    ;; Parameters come from view 1 for norms and positions, views 1 and 2 for RoPE, and views 2 and 3 for fused RoPE.
    (if (or (<= op 4) (and (>= op 17) (<= op 18))) (set! p0 v1))
    (if (= op 18) (set! p1 v2))
    (if (and (= op 3) (!= (bit-and fl 4) 0)) (set! p1 v3))
    (if (and (= op 19) (!= (bit-and fl 8) 0)) (progn (set! p0 v2) (set! p1 v3)))
    (if (= op 1) (return (call-leaf embed c)))
    (field-put! Tx t0 c 0 (if (< p0 0) 0 (call-leaf param_at c p0)))
    (field-put! Tx t1 c 0 (if (< p1 0) 0 (call-leaf param_at c p1)))
    (if (and (= op 5) (= quant 0)) (return 4))
    (cond
      ((= op 6)
       (let ((mo i64 (offsetof Tx m0)))
         (set! rc (call-leaf matmul_init c mo fl (field-get Tx v0 c 0) v1 v2 v3))
         (field-put! Tx total c 0 (field-get Mat items c mo))
         (if (and (= rc 0) (> threads 1)) (call-leaf fuse c))))
      ((and (> op 6) (< op 20))
       (let ((nb i64 (shr (field-get Tx i0 c 0) (if (= (bit-and fl 1) 1) 5 8))))
         (if (< n (if (>= op 18) 4 2)) (set! dyn 2))
         ;; A single quantized SwiGLU row splits into its blocks.
         (if (and (= op 10)
               (= n 1)
               (!= quant 0)
               (> threads 1)
               (>= nb (shl threads 1)))
           (progn (set! dyn 0) (field-put! Tx blocks c 0 1) (field-put! Tx total c 0 nb)))))
      ((= op 21)
       (set! rc (call-leaf plan_logits c v1))
       (if (= (field-get Tx blocks c 0) 2) (set! dyn 2)))
      ((>= op 20)
       (let* ((heads i64 (call-leaf meta32 c 52))
              (kvh i64 (call-leaf meta32 c 56))
              (total i64 (* n kvh)))
         (if (and (> threads 1) (< total threads) (> heads kvh))
           (progn (set! total (* n heads)) (field-put! Tx blocks c 0 1)))
         (field-put! Tx total c 0 total)
         (if (and (= op 20) (>= n 4)) (set! dyn 1)))))
    (if (and (>= op 19) (!= op 21)) (set! rc (call-leaf plan_kv c (if (= op 28) 1 0))))
    (field-put! Tx dyn c 0 dyn)
    (return (if (= rc 0) 16 rc))))

;; Copy the 64-byte record at address a to byte offset o of an operation.
(def- put_rec ((c (slice u8 mut)) (o i64) (a i64)) -> i64
  (let-mv ((r (ptr u8 mut)) (_r i64)) (call-leaf u8_ptr a)
    (let ((k i64 0))
      (while (< k 64)
        (put-v128-u8! c (+ o k) (load-v128-u8 r k))
        (set! k (+ k 16)))
      (return 0))))

;; The batched kernels among slots 4, 11, 19 and 20 of an ampk_tier, as bits 1, 2, 8 and 16 of feat.
(def- tier_bits ((a i64) (b i64) (c i64) (d i64)) -> i64
  (return (+ (+ (if (= a 0) 0 1) (if (= b 0) 0 2)) (+ (if (= c 0) 0 8) (if (= d 0) 0 16)))))
(def- tier_feat ((tier i64)) -> i64
  (if (= (sizeof Cell) 4)
    (return (call-leaf tier_bits (call-leaf u32_at tier 4) (call-leaf u32_at tier 11) (call-leaf u32_at tier 19)
              (call-leaf u32_at tier 20))))
  (let-mv ((p (ptr u64)) (_p i64)) (call-leaf u64_ptr tier)
    (return (+ 4 (call-leaf tier_bits (ptr-load-u64 p 4) (ptr-load-u64 p 11) (ptr-load-u64 p 19)
                   (ptr-load-u64 p 20))))))

;; Point c at a model: at its STEP program, or at the single ampk_op_rec at rec unless that is 0. A nonzero last runs
;; the terminal LOGITS and LOGIT_RULES too.
(def ampk_tx_init ((c (slice u8 mut)) (m (slice u8)) (rec (ptr u8)) (pos i64) (n i64) (last i64)) -> i64
  (if (or (!= (len c) (sizeof Tx)) (< (len m) (sizeof Model))) (return 1))
  (let ((tier i64 (field-get Model tier m 0)) (feat i64 0) (own i64 (offsetof Tx own)))
    (if (!= tier 0) (set! feat (call-leaf tier_feat tier)))
    (field-put! Tx feat c 0 feat)
    (field-put! Tx meta c 0 (field-get Model meta m 0))
    (field-put! Tx plan c 0 (field-get Model plan m 0))
    (field-put! Tx mem c 0 (field-get Model mem m 0))
    (field-put! Tx tensors c 0 (field-get Model tensors m 0))
    (field-put! Tx weights c 0 (field-get Model weights m 0))
    (field-put! Tx r2 c 0 (field-get Model r2 m 0))
    (field-put! Tx scratch c 0 (field-get Model r4 m 0))
    (field-put! Tx logits c 0 (field-get Model logits m 0))
    (field-put! Tx per_thread c 0 (field-get Model per_thread m 0))
    (field-put! KvRows at c own (field-get Model r3 m 0))
    (field-put! KvRows layer c own (field-get Model kv_layer m 0))
    (field-put! KvRows side c own (field-get Model kv_side m 0))
    (field-put! KvRows head c own (field-get Model kv_head m 0))
    (field-put! KvRows row c own (field-get Model kv_row m 0))
    (field-put! Tx enc c 0 (field-get Model encoder_kv m 0))
    (field-put! Tx threads c 0
      (if (or (= (field-get Model par_run m 0) 0) (= (field-get Model pool m 0) 0)) 1
        (field-get Model eff_threads m 0)))
    (field-put! Tx pos c 0 pos)
    (field-put! Tx n c 0 n)
    (field-put! Tx last c 0 last)
    (field-put! Tx blocks c 0 0)
    (field-put! Tx idx c 0 0)
    (if (= (ptr-addr rec) 0)
      (let ((plan i64 (field-get Model plan m 0)))
        (field-put! Tx ops c 0
          (+ (call-leaf view_rec plan (call-leaf u32_at plan 2)) (shl (field-get Model step_first_op m 0) 6)))
        (field-put! Tx count c 0 (field-get Model step_op_count m 0)))
      (progn (field-put! Tx ops c 0 0) (field-put! Tx count c 0 1) (call-leaf put_rec c (offsetof Tx op) (ptr-addr rec))))
    (return 0)))

;; Go to the next operation that needs workers. Returns 16 when they must run it, 34 for LOGIT_RULES, 0 at the end, or
;; an error.
(def ampk_tx_next ((c (slice u8 mut))) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (if (= (field-get Tx blocks c 0) 2)
    ;; The LOGITS input is quantized, so its rows are next.
    (progn (field-put! Tx blocks c 0 0)
           (field-put! Tx dyn c 0 0)
           (field-put! Tx total c 0 (field-get Mat items c (offsetof Tx m0)))
           (return 16)))
  (while (< (field-get Tx idx c 0) (field-get Tx count c 0))
    (let ((i i64 (field-get Tx idx c 0)) (ops i64 (field-get Tx ops c 0)) (rc i64 0))
      (field-put! Tx idx c 0 (+ i 1))
      (if (!= ops 0)
        (let* ((o i64 (+ ops (shl i 6))) (head i64 (call-leaf u32_at o 0)))
          ;; Its views, integers and number lie 4 bytes further down than in an ampk_op_rec. The last 4 bytes reach into
          ;; m0, which every operation that uses it writes afterwards.
          (call-leaf put_rec c (offsetof Tx fl) o)
          (field-put! Tx op c 0 (bit-and head 0xffff))
          (field-put! Tx fl c 0 (shr head 16))))
      (cond
        ((and (<= (field-get Tx op c 0) 22) (>= (field-get Tx op c 0) 21) (= (field-get Tx last c 0) 0)) (set! rc 0))
        ((= (field-get Tx op c 0) 22) (return 34))
        (t (set! rc (call-leaf plan_op c))))
      (if (!= rc 0) (return rc))))
  (return 0))

;; Point job j of worker tid at items begin to end.
(def ampk_tx_start ((j (slice u8 mut)) (tid i64) (begin i64) (end i64)) -> i64
  (if (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208))) (return 1))
  (field-put! Job tid j 0 tid) (field-put! Job begin j 0 begin) (field-put! Job end j 0 end)
  (field-put! Job r j 0 begin) (field-put! Job h j 0 0) (field-put! Job k j 0 0) (field-put! Job phase j 0 0)
  (field-put! Job x0 j 0 0) (field-put! Job tk j 0 0) (field-put! Job tb j 0 0) (field-put! Job te j 0 0)
  (field-put! Job rb j 0 0) (field-put! Job re j 0 0) (field-put! Job ng j 0 0) (field-put! Job err j 0 0)
  (return 0))

;; Advance a started worker. y points at the job's temporaries. Returns 0 when it is done, an error, or
;; the number of a tier kernel to call before the next entry.
(def ampk_tx_work ((c (slice u8)) (j (slice u8 mut)) (y (ptr f32 mut))) -> i64
  (if (!= (len c) (sizeof Tx)) (return 1))
  (if (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208))) (return 1))
  (if (= (field-get Tx blocks c 0) 2)
    (progn (if (!= (field-get Job phase j 0) 0) (return 0))
           (field-put! Job phase j 0 1)
           (return (call-leaf ask_quant j (field-get Tx t0 c 0) (field-get Tx i0 c 0) (field-get Tx t1 c 0)
                     (if (>= (field-get Mat dt c (offsetof Tx m0)) 12) 1 0)))))
  (let ((op i64 (field-get Tx op c 0)) (ya i64 (ptr-addr y)))
    (if (or (= op 6) (= op 21)) (return (call-leaf mat_work c j ya)))
    (if (>= op 20) (return (call-leaf attn_work c j ya)))
    (return (call-leaf row_work c j ya))))

;; Run one Tile of ampk_run.c: output rows begin to end in groups of four, or every row when end is negative.
;; The Tile header is 56 bytes, and its weight, bias, input and output pointers follow in that order.
(def ampk_gemm_tile ((tile_ptr (ptr u8)) (begin i64) (end i64)) -> i64
  (let* ((tile i64 (ptr-addr tile_ptr)) (outs i64 (call-leaf u32_at tile 10)) (at i64 (+ tile 56)) (w i64 (sizeof Cell)))
    (let-mv ((weights (ptr f32 mut)) (bias (ptr f32 mut)))
        (call-leaf run_ptrs (call-leaf cell_at at 0) (call-leaf cell_at at 1))
        (let-mv ((xs (ptr u8 mut)) (_x i64)) (call-leaf u8_ptr (+ at (* 2 w)))
          (let-mv ((ys (ptr u8 mut)) (_y i64)) (call-leaf u8_ptr (+ at (* 34 w)))
            (return (call-leaf ampk_gemm_f32_rows weights bias xs ys
                      (call-leaf u32_at tile 9) (call-leaf u32_at tile 11)
                      (if (< end 0) 0 (* begin 4))
                      (if (or (< end 0) (> (* end 4) outs)) outs (* end 4)))))))))
