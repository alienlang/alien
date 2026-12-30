;;; Q4_0, Q4_K and Q6_K kernels for the Wasm Relaxed-SIMD tier. Private names carry a rel_ prefix where the
;;; SIMD128 leaves use the same name, because build_wasm.aln joins both files into the relaxed object.
;;; The relaxed dot's second byte operand is always in [0,63], making the result independent of how the host
;;; interprets its sign bit. No other relaxed instructions are used.

;; Q4_0 dots against A8_32 activations. Block b adds (float)(sum of products) * (weight scale * activation scale) to
;; partial b mod 2. A binary16 scale becomes its low 15 bits at bit 13, times 2^112. Only infinities and NaNs then have
;; all the bits of 65536, and those still lack the exponent bits 0x38000000.

(const-table rel_q4_lanes (array u8 112)
  (255  31   0 112 255  31   0 112 255  31   0 112 255  31   0 112   ;   0 the bits that a scale at bit 13 leaves clear
     0   0 128 119   0   0 128 119   0   0 128 119   0   0 128 119   ;  16 2^112
     0   0 128  71   0   0 128  71   0   0 128  71   0   0 128  71   ;  32 65536
   255 255 255 199 255 255 255 199 255 255 255 199 255 255 255 199   ;  48 all but the exponent bits 0x38000000
   192 192 192 192 192 192 192 192 192 192 192 192 192 192 192 192   ;  64 all but a 6-bit field
   207 207 207 207 207 207 207 207 207 207 207 207 207 207 207 207   ;  80 all but the top of one
   240 240 240 240 240 240 240 240 240 240 240 240 240 240 240 240)) ;  96 all but the low nibble of a byte

;; Views of block addresses. There are several, because the compiler only inlines a leaf that has few calls.
(def- rel_q4_row_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- rel_q4_token_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- rel_q4_pair_at ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
(def- rel_q4_scales_at ((a i64) (b i64)) -> (values (ptr u64) (ptr u32)) (return (values a b)))
(def- rel_q4_out_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8 mut)) (return (values a b)))

;; One Q4_0 row. A stored nibble is the weight plus 8, and the activation sum in the block header takes the 8 back out.
;; Both scales are decoded as lanes of one vector; the other lanes repeat the weight scale, so no lane is subnormal by
;; accident.
(def ampk_dot_q4_0_a8_32_wasm_relaxed ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32 (attrs wasm-relaxed-simd)
  (let* ((wa i64 (ptr-addr w)) (aa i64 (ptr-addr a)) (n i64 nb) (next f32 0.0) (cur f32 0.0)
         (zero i32x4 (v128-splat-i32 0)) (nzero f32x4 (v128-splat-f32 -0.0)) (low u8x16 (load-v128-u8 rel_q4_lanes 96))
         (gap u8x16 (load-v128-u8 rel_q4_lanes 0)) (up u8x16 (load-v128-u8 rel_q4_lanes 16))
         (top u8x16 (load-v128-u8 rel_q4_lanes 32)) (rest u8x16 (load-v128-u8 rel_q4_lanes 48)))
    (if (= n 0) (return 0.0))
    (while (!= 0 1)
      (let-mv ((wb (ptr u8)) (ab (ptr u8))) (call-leaf rel_q4_row_at wa aa)
        (let* ((p u8x16 (ptr-load-v128-u8 wb 2)) (x u8x16 (ptr-load-v128-u8 ab 4)) (y u8x16 (ptr-load-v128-u8 ab 20))
               (s i32x4 (v128-relaxed-dot-add-i8-i7->i32
                          (v128-relaxed-dot-add-i8-i7->i32 zero x (v128-andnot p low))
                          y (v128-andnot (v128-i16x8-lshr p 4) low)))
               (h i64 (v128-extract-i32 (ptr-load-v128-u8 ab 0) 0))
               (hs i32x4 (v128-insert-i32 (v128-splat-i32 (v128-extract-i32 (ptr-load-v128-u8 wb 0) 0)) 1 h))
               (r f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl hs 16) 3) gap) up))
               (d i32x4 (v128-i32x4-add r (v128-andnot (v128-i32x4-eq (v128-andnot top r) zero) rest)))
               (v f32 0.0))
          (set! s (v128-i32x4-add s (v128-shuffle-f32 s s 78)))
          (set! s (v128-i32x4-add s (v128-shuffle-f32 s s 177)))
          (set! v (f32+ next (f32* (i64->f32 (- (v128-extract-i32 s 0) (shl (sar h 16) 3)))
                                   (v128-f32x4-extract (v128-f32x4-mul (v128-shuffle-f32 d d 0)
                                                                        (v128-shuffle-f32 d d 85)) 0))))
          (set! next cur)
          (set! cur v)))
      (set! n (- n 1))
      (if (= n 0) (break))
      (set! wa (+ wa 18))
      (set! aa (+ aa 36)))
    ;; Partial 0 plus partial 1, as in the Q8_0 row.
    (if (!= (bit-and nb 1) 0)
      (return (v128-f32x4-extract (v128-f32x4-add (v128-splat-f32 cur) (v128-splat-f32 next)) 0)))
    (return (v128-f32x4-extract (v128-f32x4-add (v128-splat-f32 next) (v128-splat-f32 cur)) 0))))

;; A pair of tokens shares the decoded quants and scales of four Q4_0 rows.
;; L1 stores contiguous rows; L2 splits the two eight-byte halves across the block.
(def- rel_q4_0_rows ((qa0 i64) (sa0 i64) (k i64) (aa0 i64) (aa1 i64) (nb i64) (oa i64)) -> void
  (attrs wasm-relaxed-simd)
  (let* ((qa i64 qa0) (sa i64 sa0) (ax i64 aa0) (ay i64 aa1) (n i64 nb) (rs i64 32) (half i64 16)
         (zero i32x4 (v128-splat-i32 0)) (nzero f32x4 (v128-splat-f32 -0.0))
         (mask u8x16 (load-v128-u8 rel_q4_lanes 96)) (eight u8x16 (v128-splat-u8 8))
         (gap u8x16 (load-v128-u8 rel_q4_lanes 0)) (up u8x16 (load-v128-u8 rel_q4_lanes 16))
         (top u8x16 (load-v128-u8 rel_q4_lanes 32)) (rest u8x16 (load-v128-u8 rel_q4_lanes 48))
         (p0 f32x4 (v128-splat-f32 0.0)) (r0 f32x4 p0) (p1 f32x4 p0) (r1 f32x4 p0))
    (if (!= k 4) (progn (set! rs 16) (set! half 64)))
    (if (= aa1 0) (set! ay ax))
    (while (< 0 n)
      (let-mv ((a0 (ptr u8)) (a1 (ptr u8))) (call-leaf rel_q4_token_at ax ay)
        (let* ((x0 u8x16 (ptr-load-v128-u8 a0 4)) (y0 u8x16 (ptr-load-v128-u8 a0 20))
               (x1 u8x16 (ptr-load-v128-u8 a1 4)) (y1 u8x16 (ptr-load-v128-u8 a1 20))
               (s0a i32x4 zero) (s0b i32x4 zero) (s1a i32x4 zero) (s1b i32x4 zero)
               (w i64 qa) (r i64 2))
          (while (!= 0 1)
            (let-mv ((w0 (ptr f32)) (w1 (ptr f32))) (call-leaf rel_q4_pair_at w (+ w half))
              (let* ((p f32x4 (ptr-load-v128-f32 w0 0)) (q f32x4 (ptr-load-v128-f32 w1 0)))
                (if (!= k 4)
                  (let ((z f32x4 p)) (set! p (v128-unpacklo-f64 z q)) (set! q (v128-unpackhi-f64 z q))))
                (let* ((pl i32x4 (v128-andnot (v128-i8x16-add p eight) mask))
                       (ph i32x4 (v128-andnot (v128-i8x16-add (v128-i16x8-lshr p 4) eight) mask))
                       (ql i32x4 (v128-andnot (v128-i8x16-add q eight) mask))
                       (qh i32x4 (v128-andnot (v128-i8x16-add (v128-i16x8-lshr q 4) eight) mask)))
                  (set! s0a s0b)
                  (set! s0b (v128-i32x4-addp
                              (v128-relaxed-dot-add-i8-i7->i32 (v128-relaxed-dot-add-i8-i7->i32 zero x0 pl) y0 ph)
                              (v128-relaxed-dot-add-i8-i7->i32 (v128-relaxed-dot-add-i8-i7->i32 zero x0 ql) y0 qh)))
                  (if (!= aa1 0) (progn (set! s1a s1b)
                                   (set! s1b (v128-i32x4-addp
                                               (v128-relaxed-dot-add-i8-i7->i32
                                                 (v128-relaxed-dot-add-i8-i7->i32 zero x1 pl) y1 ph)
                                               (v128-relaxed-dot-add-i8-i7->i32
                                                 (v128-relaxed-dot-add-i8-i7->i32 zero x1 ql) y1 qh))))))))
            (set! r (- r 1)) (if (= r 0) (break))
            (set! w (+ w rs)))
          (let-mv ((sp (ptr u64)) (_h (ptr u32))) (call-leaf rel_q4_scales_at sa ax)
            (let* ((hs i32x4 (v128-widen-lo-u16->u32 (v128-splat-i64 (ptr-load-u64 sp 0))))
                   (f f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl hs 16) 3) gap) up))
                   (dw f32x4 (v128-fma-f32 nzero
                               (v128-i32x4-add f (v128-andnot (v128-i32x4-eq (v128-andnot top f) zero) rest))
                               (v128-splat-f32 1.0))))
              (let* ((h i64 (v128-extract-i32 (ptr-load-v128-u8 a0 0) 0)) (da f32 (call-leaf rel_qk_half h))
                     (term f32x4 (v128-f32x4-mul
                                   (v128-i32x4->f32x4 (v128-i32x4-sub (v128-i32x4-addp s0a s0b)
                                                        (v128-i32x4-shl (v128-i32x4-ashr
                                                                          (v128-splat-i32 h) 16) 3)))
                                   (v128-f32x4-mul dw (v128-splat-f32 da))))
                     (next f32x4 (v128-f32x4-add p0 term)))
                (set! p0 r0) (set! r0 next))
              (if (!= aa1 0) (let*
                               ((h i64 (v128-extract-i32 (ptr-load-v128-u8 a1 0) 0)) (da f32 (call-leaf rel_qk_half h))
                                (term f32x4 (v128-f32x4-mul
                                              (v128-i32x4->f32x4 (v128-i32x4-sub (v128-i32x4-addp s1a s1b)
                                                                   (v128-i32x4-shl (v128-i32x4-ashr
                                                                                     (v128-splat-i32 h) 16) 3)))
                                              (v128-f32x4-mul dw (v128-splat-f32 da))))
                                (next f32x4 (v128-f32x4-add p1 term)))
                               (set! p1 r1) (set! r1 next)))))))
      (set! n (- n 1)) (set! qa (+ qa (shl k 4))) (set! sa (+ sa (shl k 1)))
      (set! ax (+ ax 36)) (set! ay (+ ay 36)))
    (let-mv ((_ob (ptr u8)) (out (ptr u8 mut))) (call-leaf rel_q4_out_at oa oa)
      (if (!= (bit-and nb 1) 0)
        (progn
          (ptr-put-v128! out 0 (v128-f32x4-add r0 p0))
          (if (!= aa1 0) (ptr-put-v128! out (shl k 2) (v128-f32x4-add r1 p1))))
        (progn
          (ptr-put-v128! out 0 (v128-f32x4-add p0 r0))
          (if (!= aa1 0) (ptr-put-v128! out (shl k 2) (v128-f32x4-add p1 r1))))))))

;; Keep the output token-major while each tile walks the L1/L2 row groups.
(def- rel_q4_0_group ((wq i64) (ws i64) (k i64) (ap (ptr u32)) (m i64) (nb i64) (oa0 i64)) -> usize
  (if (= nb 0) (progn (call-leaf rel_zero_words oa0 (* k m)) (return 0)))
  (let ((tk i64 0) (oa i64 oa0))
    (while (< tk m)
      (let ((a0 i64 (ptr-load-u32 ap tk)) (a1 i64 0) (r i64 0))
        (if (< (+ tk 1) m) (set! a1 (ptr-load-u32 ap (+ tk 1))))
        (while (< r k)
          (call-leaf rel_q4_0_rows (+ wq (shl r 3)) (+ ws (shl r 1)) k a0 a1 nb (+ oa (shl r 2)))
          (set! r (+ r 4))))
      (set! oa (+ oa (shl k 3)))
      (set! tk (+ tk 2)))
    (return 0)))

(def ampk_dot_q4_0_l1_a8_32_wasm_relaxed
  ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> usize
  (call-leaf rel_q4_0_rows (ptr-addr wq) (ptr-addr ws) 4 (ptr-addr a) 0 nb (ptr-addr out))
  (return 0))
(def ampk_dot_q4_0_l1_mt_a8_32_wasm_relaxed
  ((wq (ptr u8)) (ws (ptr u8)) (a_ptrs (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf rel_q4_0_group (ptr-addr wq) (ptr-addr ws) 4 a_ptrs m nb (ptr-addr out))))
(def ampk_dot_q4_0_l2_a8_32_wasm_relaxed
  ((wq (ptr u8)) (ws (ptr u8)) (a_ptrs (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf rel_q4_0_group (ptr-addr wq) (ptr-addr ws) 8 a_ptrs m nb (ptr-addr out))))

;; Write exact positive zeros without inspecting any input address.
(def- rel_zero_words ((out i64) (n i64)) -> void
  (let-mv ((p (ptr f32 mut)) (_z i64)) (call-leaf rel_out_at out)
    (let ((i i64 0))
      (while (< i n)
        (ptr-put-f32! p i 0.0)
        (set! i (+ i 1))))))

;; Typed views of the byte-addressed Wasm ABI. Packed scales need not be naturally aligned.
(def- rel_out_at ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- rel_qk_4r_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- rel_qk_4r_q_at ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))
(def- rel_qk_4r_ab_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u16)) (return (values a b)))
(def- rel_qk_4r_hd_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))

;; Sign bytes of the four Q6_K subgroup scales, in the MSB of each i32 lane.
(const-table rel_q6_scale_lanes (array u8 16)
  (255 255 255 0  255 255 255 2  255 255 255 4  255 255 255 6))

;; Masks for the low nibble and the high two bits of a Q6 digit.
(const-table rel_q6_lanes (array u8 32)
 (207 207 207 207 207 207 207 207 207 207 207 207 207 207 207 207
  240 240 240 240 240 240 240 240 240 240 240 240 240 240 240 240))

(def- rel_qk_heads_at ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
(def- rel_qk_group_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u16)) (return (values a b)))
(def- rel_qk_quants_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- rel_qk_scale_at ((a i64) (b i64)) -> (values (ptr f32) (ptr u8)) (return (values a b)))

;; One Q4_K token and one or four rows. Rows without a stride repeat one header, so every lane then has the same scales.
(def- rel_q4_k_rows ((ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (aa0 i64) (nb i64) (rows i64) (oa i64)) -> f32 (attrs wasm-relaxed-simd)
  (let* ((ha i64 ha0) (qa i64 qa0) (aa i64 aa0) (n i64 nb) (zero i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (low u8x16 (load-v128-u8 rel_q4_lanes 96))
         (rest_bytes i32x4 (v128-splat-i32 -256)) (next f32x4 (v128-splat-f32 0.0)) (cur f32x4 next) (d0 i32x4 zero)
         (d1 i32x4 zero) (d2 i32x4 zero) (d3 i32x4 zero))
    (if (!= n 0)
        (while (!= 0 1)
          (let-mv ((h0 (ptr f32)) (h1 (ptr f32)))
            (call-leaf rel_qk_heads_at ha (+ ha hrs))
            (let-mv ((h2 (ptr f32)) (h3 (ptr f32)))
              (call-leaf rel_qk_heads_at (+ ha (shl hrs 1)) (+ ha (* hrs 3)))
              (let* ((a f32x4 (ptr-load-v128-f32 h0 0)) (b f32x4 (ptr-load-v128-f32 h1 0))
                     (c f32x4 (ptr-load-v128-f32 h2 0)) (d f32x4 (ptr-load-v128-f32 h3 0))
                     (ab f32x4 (v128-unpacklo-f32 a b)) (cd f32x4 (v128-unpacklo-f32 c d))
                     (hs4 f32x4 (v128-unpacklo-f64 ab cd)) (sc4 f32x4 (v128-unpackhi-f64 ab cd))
                     (six u8x16 (load-v128-u8 rel_q4_lanes 64)) (two u8x16 (load-v128-u8 rel_q4_lanes 80))
                     (four u8x16 (load-v128-u8 rel_q4_lanes 96)))
                (set! ab (v128-unpackhi-f32 a b))
                (set! cd (v128-unpackhi-f32 c d))
                (let* ((mn4 f32x4 (v128-unpacklo-f64 ab cd)) (hi4 f32x4 (v128-unpackhi-f64 ab cd))
                       (x i32x4 (v128-andnot sc4 six)) (mx i32x4 (v128-andnot mn4 six))
                       (y i32x4 (v128-i32x4-add (v128-andnot hi4 four) (v128-andnot (v128-i32x4-lshr sc4 2) two)))
                       (my i32x4
                           (v128-i32x4-add (v128-andnot (v128-i32x4-lshr hi4 4) four)
                                           (v128-andnot (v128-i32x4-lshr mn4 2) two)))
                       (s i32x4 zero) (m i32x4 zero) (j i64 0))
                  (while (!= 0 1)
                    (let-mv ((gb (ptr u8)) (sb (ptr u16)))
                      (call-leaf rel_qk_group_at (+ aa (shl j 5)) (+ aa (shl j 1)))
                      (set! m
                            (v128-i32x4-add m
                                            (v128-i32x4-dot-i16x8 (v128-andnot mx rest_bytes)
                                                                  (v128-splat-i32 (ptr-load-u16 sb 2)))))
                      (set! mx (v128-i32x4-lshr mx 8))
                      (let* ((v u8x16 (ptr-load-v128-u8 gb 20)) (w u8x16 (ptr-load-v128-u8 gb 36))
                             (q i64 (+ qa (shl (shr j 1) 5))) (r i64 rows))
                        (while (!= 0 1)
                          (let-mv ((qb (ptr u8)) (_qb (ptr u8)))
                            (call-leaf rel_qk_quants_at q q)
                            (let* ((p i32x4 (v128-andnot (ptr-load-v128-u8 qb 0) low))
                                   (u i32x4 (v128-andnot (ptr-load-v128-u8 qb 16) low)))
                              (if (!= (bit-and j 1) 0)
                                  (progn
                                    (set! p (v128-andnot (v128-i32x4-lshr (ptr-load-v128-u8 qb 0) 4) low))
                                    (set! u (v128-andnot (v128-i32x4-lshr (ptr-load-v128-u8 qb 16) 4) low))))
                              (set! d0 d1)
                              (set! d1 d2)
                              (set! d2 d3)
                              (set! d3
                                    (v128-relaxed-dot-add-i8-i7->i32 (v128-relaxed-dot-add-i8-i7->i32 zero v p) w u))))
                          (set! r (- r 1))
                          (if (= r 0) (break))
                          (set! q (+ q qrs)))
                        (if (= rows 4) (set! d3 (v128-i32x4-addp (v128-i32x4-addp d0 d1) (v128-i32x4-addp d2 d3))))
                        (set! s (v128-i32x4-add s (v128-i32x4-mul d3 (v128-andnot x rest_bytes))))
                        (set! x (v128-i32x4-lshr x 8))))
                    (set! j (+ j 1))
                    (if (= j 4) (progn (set! x y) (set! mx my)))
                    (if (= j 8) (break)))
                  (if (= rows 1) (progn (set! s (v128-i32x4-addp s s)) (set! s (v128-i32x4-addp s s))))
                  (let-mv ((fp (ptr f32)) (_ab (ptr u8)))
                    (call-leaf rel_qk_scale_at aa aa)
                    (let* ((da f32x4 (v128-splat-f32 (ptr-load-f32 fp 0))) (gap u8x16 (load-v128-u8 rel_q4_lanes 0))
                           (up u8x16 (load-v128-u8 rel_q4_lanes 16)) (top u8x16 (load-v128-u8 rel_q4_lanes 32))
                           (rest u8x16 (load-v128-u8 rel_q4_lanes 48))
                           (dw f32x4
                               (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl hs4 16) 3) gap) up))
                           (dm f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr hs4 3) gap) up)))
                      (set! dw
                            (v128-f32x4-mul (v128-i32x4->f32x4 s)
                                            (v128-fma-f32 nzero
                                                          (v128-i32x4-add dw
                                                                          (v128-andnot (v128-i32x4-eq (v128-andnot top
                                                                                                                   dw)
                                                                                                      zero)
                                                                                       rest))
                                                          da)))
                      (set! dm
                            (v128-f32x4-mul (v128-i32x4->f32x4 m)
                                            (v128-fma-f32 nzero
                                                          (v128-i32x4-add dm
                                                                          (v128-andnot (v128-i32x4-eq (v128-andnot top
                                                                                                                   dm)
                                                                                                      zero)
                                                                                       rest))
                                                          da)))
                      (set! dw (v128-f32x4-add next (v128-f32x4-sub dw dm)))
                      (set! next cur)
                      (set! cur dw)))))))
          (set! n (- n 1))
          (if (= n 0) (break))
          (set! ha (+ ha hs))
          (set! qa (+ qa qst))
          (set! aa (+ aa 276))))
    ;; Partial 0 plus partial 1.
    (if (!= (bit-and nb 1) 0) (let ((last f32x4 cur)) (set! cur next) (set! next last)))
    (set! cur (v128-f32x4-add next cur))
    (if (= rows 4) (let-mv ((op (ptr f32 mut)) (_z i64)) (call-leaf rel_q6k_out_at oa) (ptr-put-v128! op 0 cur)))
    (return (v128-f32x4-extract cur 0))))

(def- rel_q6_k_rows ((ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (aa0 i64) (nb i64) (rows i64) (oa i64)) -> f32 (attrs wasm-relaxed-simd)
  (let* ((ha i64 ha0) (qa i64 qa0) (aa i64 aa0) (n i64 nb) (z i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (notlo u8x16 (load-v128-u8 rel_q6_lanes 16))
         (nothi u8x16 (load-v128-u8 rel_q6_lanes 0)) (sc_lanes u8x16 (load-v128-u8 rel_q6_scale_lanes 0))
         (center u8x16 (v128-splat-u8 32)) (gap u8x16 (load-v128-u8 rel_q4_lanes 0)) (up u8x16 (load-v128-u8 rel_q4_lanes 16))
         (top u8x16 (load-v128-u8 rel_q4_lanes 32)) (rest u8x16 (load-v128-u8 rel_q4_lanes 48))
         (next f32x4 (v128-splat-f32 0.0)) (cur f32x4 next))
    (while (!= 0 1)
      (let ((d0 i32x4 z) (d1 i32x4 z) (d2 i32x4 z) (d3 i32x4 z) (j i64 0))
        (while (!= 0 1)
          (let* ((a_seg i64 (+ aa (+ (shl (bit-and j 2) 6) (shl (bit-and j 1) 4))))
                 (ql i64 (+ qa (+ (shl (bit-and j 2) 5) (shl (bit-and j 1) 4)))) (qh0 i64 (+ qa (+ 128 (shl j 4))))
                 (hp i64 (+ ha (+ (shl (bit-and j 2) 2) (bit-and j 1)))))
            (let-mv ((ab (ptr u8)) (_a i64))
              (call-leaf rel_qk_4r_q_at a_seg)
              (let* ((a0 u8x16 (ptr-load-v128-u8 ab 20)) (a1 u8x16 (ptr-load-v128-u8 ab 52))
                     (a2 u8x16 (ptr-load-v128-u8 ab 84)) (a3 u8x16 (ptr-load-v128-u8 ab 116))
                     (bias0 i32x4 (v128-relaxed-dot-i8x16-i7x16-add z a0 center))
                     (bias1 i32x4 (v128-relaxed-dot-i8x16-i7x16-add z a1 center))
                     (bias2 i32x4 (v128-relaxed-dot-i8x16-i7x16-add z a2 center))
                     (bias3 i32x4 (v128-relaxed-dot-i8x16-i7x16-add z a3 center)) (r i64 rows))
                (while (!= 0 1)
                  (let-mv ((qb (ptr u8)) (qh (ptr u8)))
                    (call-leaf rel_qk_4r_at ql qh0)
                    (let-mv ((cs (ptr u64)) (_cs (ptr u8)))
                      (call-leaf rel_qk_4r_cs_at hp hp)
                      (let* ((raw_sc i64x2 (v128-splat-i64 (ptr-load-u64 cs 0)))
                             (sv i32x4 (v128-i32x4-ashr (v128-swizzle-u8 raw_sc sc_lanes) 24))
                             (l0 u8x16 (ptr-load-v128-u8 qb 0)) (l1 u8x16 (ptr-load-v128-u8 qb 32))
                             (h u8x16 (ptr-load-v128-u8 qh 0))
                             (q0 u8x16
                                 (v128-i8x16-add (v128-andnot l0 notlo) (v128-andnot (v128-i16x8-shl h 4) nothi)))
                             (q1 u8x16
                                 (v128-i8x16-add (v128-andnot l1 notlo) (v128-andnot (v128-i16x8-shl h 2) nothi)))
                             (q2 u8x16
                                 (v128-i8x16-add (v128-andnot (v128-i16x8-lshr l0 4) notlo) (v128-andnot h nothi)))
                             (q3 u8x16
                                 (v128-i8x16-add (v128-andnot (v128-i16x8-lshr l1 4) notlo)
                                                 (v128-andnot (v128-i16x8-lshr h 2) nothi))))
                        (let ((next_row i32x4
                                        (v128-i32x4-add d0
                                                        (v128-i32x4-add (v128-i32x4-add (v128-i32x4-mul (v128-i32x4-sub (v128-relaxed-dot-i8x16-i7x16-add
                                                                                                                          z
                                                                                                                          a0
                                                                                                                          q0)
                                                                                                                        bias0)
                                                                                                        (v128-dup-lane-i32 sv
                                                                                                                           0))
                                                                                        (v128-i32x4-mul (v128-i32x4-sub (v128-relaxed-dot-i8x16-i7x16-add
                                                                                                                          z
                                                                                                                          a1
                                                                                                                          q1)
                                                                                                                        bias1)
                                                                                                        (v128-dup-lane-i32 sv
                                                                                                                           1)))
                                                                        (v128-i32x4-add (v128-i32x4-mul (v128-i32x4-sub (v128-relaxed-dot-i8x16-i7x16-add
                                                                                                                          z
                                                                                                                          a2
                                                                                                                          q2)
                                                                                                                        bias2)
                                                                                                        (v128-dup-lane-i32 sv
                                                                                                                           2))
                                                                                        (v128-i32x4-mul (v128-i32x4-sub (v128-relaxed-dot-i8x16-i7x16-add
                                                                                                                          z
                                                                                                                          a3
                                                                                                                          q3)
                                                                                                                        bias3)
                                                                                                        (v128-dup-lane-i32 sv
                                                                                                                           3)))))))
                          (set! d0 d1)
                          (set! d1 d2)
                          (set! d2 d3)
                          (set! d3 next_row)))))
                  (set! r (- r 1))
                  (if (= r 0) (break))
                  (set! ql (+ ql qrs))
                  (set! qh0 (+ qh0 qrs))
                  (set! hp (+ hp hrs))))))
          (set! j (+ j 1))
          (if (= j 4) (break)))
        (if (= rows 1) (set! d0 (v128-i32x4-add (v128-i32x4-add d0 d1) (v128-i32x4-add d2 d3))))
        (let-mv ((h0 (ptr u8)) (h1 (ptr u8)))
          (call-leaf rel_qk_4r_hd_at ha (+ ha hrs))
          (let-mv ((h2 (ptr u8)) (h3 (ptr u8)))
            (call-leaf rel_qk_4r_hd_at (+ ha (shl hrs 1)) (+ ha (* hrs 3)))
            (let-mv ((ab (ptr u8)) (_ab (ptr u16)))
              (call-leaf rel_qk_4r_ab_at aa aa)
              (let* ((v0 u8x16 (ptr-load-v128-u8 h0 2)) (v1 u8x16 (ptr-load-v128-u8 h1 2))
                     (v2 u8x16 (ptr-load-v128-u8 h2 2)) (v3 u8x16 (ptr-load-v128-u8 h3 2))
                     (h01 i32x4 (v128-i32x4-shuffle v0 v1 3 7 3 7)) (h23 i32x4 (v128-i32x4-shuffle v2 v3 3 7 3 7))
                     (h i32x4 (v128-i32x4-lshr (v128-shuffle-f32 h01 h23 68) 16))
                     (f f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl h 16) 3) gap) up))
                     (da f32x4 (v128-splat-f32 (bits->f32 (v128-extract-i32 (ptr-load-v128-u8 ab 0) 0))))
                     (vt f32x4
                         (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-addp (v128-i32x4-addp d0 d1)
                                                                             (v128-i32x4-addp d2 d3)))
                                         (v128-fma-f32 nzero
                                                       (v128-i32x4-add f
                                                                       (v128-andnot (v128-i32x4-eq (v128-andnot top f)
                                                                                                   z)
                                                                                    rest))
                                                       da))))
                (set! vt (v128-f32x4-add next vt))
                (set! next cur)
                (set! cur vt))))))
      (set! n (- n 1))
      (if (= n 0) (break))
      (set! ha (+ ha hs))
      (set! qa (+ qa qst))
      (set! aa (+ aa 276)))
    (if (!= (bit-and nb 1) 0) (let ((last f32x4 cur)) (set! cur next) (set! next last)))
    (set! cur (v128-f32x4-add next cur))
    (if (= rows 4) (let-mv ((op (ptr f32 mut)) (_z i64)) (call-leaf rel_q6k_out_at oa) (ptr-put-v128! op 0 cur)))
    (return (v128-f32x4-extract cur 0))))

(def- rel_q6k_out_at ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

(def- rel_qk_4r_cs_at ((a i64) (b i64)) -> (values (ptr u64) (ptr u8)) (return (values a b)))

(def- rel_qk_tile_u16 ((a i64)) -> (values (ptr u16) i64) (return (values a 0)))

;; Convert the packed scale, retaining the sign and payload of half NaNs.
(def- rel_qk_half ((h i64)) -> f32
  (let ((f f32 (f32* (bits->f32 (bit-and (sar (shl h 48) 35) 0x8FFFFFFF)) 5192296858534827628530496329220096.0)))
    (if (= (bit-and h 0x7C00) 0x7C00) (set! f (bits->f32 (bit-or (f32->bits f) 0x38000000))))
    (return f)))

;; Four tokens share each Q4_K nibble decode. Each relaxed dot lane sums at most
;; eight products of a nibble and a signed activation, so it fits in i16 (8*15*128).

;; Use the same two alternating float sums and final add order as SIMD128.
(def- rel_q4k_tile ((ha0 i64) (hs i64) (hrs i64) (wa0 i64) (ws i64) (qrs i64) (ap (ptr u32)) (tk i64) (nb i64) (oa0 i64)
                (rows i64) (nt i64)) -> void (attrs wasm-relaxed-simd)
  (let* ((hdr i64 ha0) (quants i64 wa0) (oa i64 oa0) (row i64 0) (t0 i64 (ptr-load-u32 ap (+ tk 0)))
         (t1 i64 (ptr-load-u32 ap (+ tk 1))) (t2 i64 (ptr-load-u32 ap (+ tk 2)))
         (t3 i64 (ptr-load-u32 ap (+ tk (- nt 1)))) (z i32x4 (v128-splat-i32 0)) (zero f32x4 (v128-splat-f32 0.0))
         (notlo u8x16 (load-v128-u8 rel_q6_lanes 16)))
    (while (< row rows)
      (let ((ha i64 hdr) (wa i64 quants) (n i64 nb) (a_off i64 0) (p f32x4 zero) (q f32x4 zero))
        (while (!= 0 1)
          (let-mv ((hb (ptr u8)) (_h (ptr u8)))
            (call-leaf rel_qk_4r_at ha ha)
            (let* ((hdr u8x16 (ptr-load-v128-u8 hb 0)) (dd i64 (v128-extract-i32 hdr 0))
                   (lo i64 (v128-extract-i32 hdr 1)) (mi i64 (v128-extract-i32 hdr 2))
                   (hi i64 (v128-extract-i32 hdr 3))
                   (scales i64
                           (bit-or (bit-and lo 0x3F3F3F3F)
                                   (shl (bit-or (bit-and hi 0x0F0F0F0F) (bit-and (shr lo 2) 0x30303030)) 32)))
                   (mins i64
                         (bit-or (bit-and mi 0x3F3F3F3F)
                                 (shl (bit-or (bit-and (shr hi 4) 0x0F0F0F0F) (bit-and (shr mi 2) 0x30303030)) 32)))
                   (minv i16x8 (v128-widen-lo-u8->i16 (v128-splat-i64 mins))) (dw f32 (call-leaf rel_qk_half dd))
                   (dm f32 (call-leaf rel_qk_half (shr dd 16))))
              (let ((s0 i32x4 z) (s1 i32x4 z) (s2 i32x4 z) (s3 i32x4 z))
                (let ((j i64 0))
                  (while (< j 128)
                    (let-mv ((wp (ptr u8)) (_w (ptr u8)))
                      (call-leaf rel_qk_4r_at (+ wa j) wa)
                      (let ((q0 i16x8 (v128-i16x8-lshr (ptr-load-v128-u8 wp 0) 0))
                            (q1 i16x8 (v128-i16x8-lshr (ptr-load-v128-u8 wp 16) 0)) (ao i64 (+ a_off (shl j 1)))
                            (sub i64 0))
                        (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                          (call-leaf rel_qk_4r_at (+ t0 ao) (+ t1 ao))
                          (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                            (call-leaf rel_qk_4r_at (+ t2 ao) (+ t3 ao))
                            (while (< sub 64)
                              (let* ((q0 i32x4 (v128-andnot q0 notlo)) (q1 i32x4 (v128-andnot q1 notlo))
                                     (scale i32x4 (v128-splat-i32 (bit-and scales 255)))
                                     (a0 u8x16 (ptr-load-v128-u8 p0 (+ sub 20)))
                                     (a1 u8x16 (ptr-load-v128-u8 p1 (+ sub 20)))
                                     (a2 u8x16 (ptr-load-v128-u8 p2 (+ sub 20)))
                                     (a3 u8x16 (ptr-load-v128-u8 p3 (+ sub 20)))
                                     (b0 u8x16 (ptr-load-v128-u8 p0 (+ sub 36)))
                                     (b1 u8x16 (ptr-load-v128-u8 p1 (+ sub 36)))
                                     (b2 u8x16 (ptr-load-v128-u8 p2 (+ sub 36)))
                                     (b3 u8x16 (ptr-load-v128-u8 p3 (+ sub 36))))
                                (set! s0
                                      (v128-i32x4-add s0
                                                      (v128-i32x4-dot-i16x8 (v128-relaxed-dot-add-i8-i7->i32
                                                                              (v128-relaxed-dot-add-i8-i7->i32
                                                                                z a0 q0)
                                                                              b0 q1)
                                                                            scale)))
                                (set! s1
                                      (v128-i32x4-add s1
                                                      (v128-i32x4-dot-i16x8 (v128-relaxed-dot-add-i8-i7->i32
                                                                              (v128-relaxed-dot-add-i8-i7->i32
                                                                                z a1 q0)
                                                                              b1 q1)
                                                                            scale)))
                                (set! s2
                                      (v128-i32x4-add s2
                                                      (v128-i32x4-dot-i16x8 (v128-relaxed-dot-add-i8-i7->i32
                                                                              (v128-relaxed-dot-add-i8-i7->i32
                                                                                z a2 q0)
                                                                              b2 q1)
                                                                            scale)))
                                (set! s3
                                      (v128-i32x4-add s3
                                                      (v128-i32x4-dot-i16x8 (v128-relaxed-dot-add-i8-i7->i32
                                                                              (v128-relaxed-dot-add-i8-i7->i32
                                                                                z a3 q0)
                                                                              b3 q1)
                                                                            scale))))
                              (set! q0 (v128-i16x8-lshr q0 4))
                              (set! q1 (v128-i16x8-lshr q1 4))
                              (set! scales (shr scales 8))
                              (set! sub (+ sub 32)))))))
                    (set! j (+ j 32))))
                (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                  (call-leaf rel_qk_4r_at (+ t0 a_off) (+ t1 a_off))
                  (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                    (call-leaf rel_qk_4r_at (+ t2 a_off) (+ t3 a_off))
                    (let* ((sums i32x4 (v128-i32x4-addp (v128-i32x4-addp s0 s1) (v128-i32x4-addp s2 s3)))
                           (da_bits i32x4
                                    (v128-i32x4-make (v128-extract-i32 (ptr-load-v128-u8 p0 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p1 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p2 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p3 0) 0)))
                           (da f32x4 (v128-shuffle-f32 da_bits da_bits 228))
                           (minsum i32x4
                                   (v128-i32x4-addp (v128-i32x4-addp (v128-i32x4-dot-i16x8 (ptr-load-v128-u8 p0 4)
                                                                                           minv)
                                                                     (v128-i32x4-dot-i16x8 (ptr-load-v128-u8 p1 4)
                                                                                           minv))
                                                    (v128-i32x4-addp (v128-i32x4-dot-i16x8 (ptr-load-v128-u8 p2 4)
                                                                                           minv)
                                                                     (v128-i32x4-dot-i16x8 (ptr-load-v128-u8 p3 4)
                                                                                           minv))))
                           (next f32x4
                                 (v128-f32x4-add p
                                                 (v128-f32x4-sub (v128-f32x4-mul (v128-i32x4->f32x4 sums)
                                                                                 (v128-f32x4-mul (v128-splat-f32 dw)
                                                                                                 da))
                                                                 (v128-f32x4-mul (v128-i32x4->f32x4 minsum)
                                                                                 (v128-f32x4-mul (v128-splat-f32 dm)
                                                                                                 da))))))
                      (set! p q)
                      (set! q next)))))))
          (set! n (- n 1))
          (if (= n 0) (break))
          (set! a_off (+ a_off 276))
          (set! ha (+ ha hs))
          (set! wa (+ wa ws)))
        (if (!= (bit-and nb 1) 0) (let ((tmp f32x4 p)) (set! p q) (set! q tmp)))
        (let ((res f32x4 (v128-f32x4-add p q)))
          (let-mv ((out (ptr f32 mut)) (_o i64))
            (call-leaf rel_q6k_out_at oa)
            (if (= rows 1)
                (ptr-put-v128! out 0 res)
                (progn
                  (ptr-put-f32! out 0 (v128-f32x4-extract res 0)) (ptr-put-f32! out 4 (v128-f32x4-extract res 1))
                  (ptr-put-f32! out 8 (v128-f32x4-extract res 2))
                  (if (< 3 nt) (ptr-put-f32! out 12 (v128-f32x4-extract res 3))))))))
      (set! hdr (+ hdr hrs))
      (set! quants (+ quants qrs))
      (set! oa (+ oa 4))
      (set! row (+ row 1)))))

;; Each of the four signed Q6_K scales of a run, in the high byte of both halfwords of a lane, for the tile's exact dots.
(const-table q6_tile_lanes (array u8 16)
  (255 0 255 0  255 2 255 2  255 4 255 4  255 6 255 6))

;; Four Q6_K tokens share each weight decode. A centered digit times its scale is at most 2^12, so it stays a halfword.
;; The two alternating sums and the order of the last addition are those of one token.
(def- rel_q6k_tile ((ha0 i64) (hs i64) (hrs i64) (wa0 i64) (ws i64) (qrs i64) (ap (ptr u32)) (tk i64) (nb i64) (oa0 i64)
                (rows i64) (nt i64)) -> void (attrs wasm-relaxed-simd)
  (let* ((hdr i64 ha0) (quants i64 wa0) (oa i64 oa0) (row i64 0) (t0 i64 (ptr-load-u32 ap tk))
         (t1 i64 (ptr-load-u32 ap (+ tk 1))) (t2 i64 (ptr-load-u32 ap (+ tk 2)))
         (t3 i64 (ptr-load-u32 ap (+ tk (- nt 1)))) (z i32x4 (v128-splat-i32 0)) (zero f32x4 (v128-splat-f32 0.0))
         (notlo u8x16 (load-v128-u8 rel_q6_lanes 16)) (nothi u8x16 (load-v128-u8 rel_q6_lanes 0))
         (center i32x4 (v128-splat-i32 2097184)) (odd i32x4 (v128-splat-i32 -16711936)) (sc_lanes u8x16 (load-v128-u8 q6_tile_lanes 0)))
    (while (< row rows)
      (let ((ha i64 hdr) (wa i64 quants) (n i64 nb) (a_off i64 0) (p f32x4 zero) (q f32x4 zero))
        (while (!= 0 1)
          (let-mv ((hb (ptr u16)) (_h i64))
            (call-leaf rel_qk_tile_u16 ha)
            (let* ((dw f32 (call-leaf rel_qk_half (ptr-load-u16 hb 8))))
              (let ((s0 i32x4 z) (s1 i32x4 z) (s2 i32x4 z) (s3 i32x4 z) (j i64 0))
                (while (!= 0 1)
                  (let ((two i64 (bit-and j 2)) (one i64 (bit-and j 1)))
                    (let-mv ((lp (ptr u8)) (hp (ptr u8)))
                      (call-leaf rel_qk_4r_at (+ wa (shl (+ (shl two 1) one) 4)) (+ wa (+ 128 (shl j 4))))
                      (let-mv ((sp (ptr u64)) (_s (ptr u8)))
                        (call-leaf rel_qk_4r_cs_at (+ ha (+ (shl two 2) one)) ha)
                        (let* ((l0 u8x16 (ptr-load-v128-u8 lp 0)) (l1 u8x16 (ptr-load-v128-u8 lp 32))
                               (h u8x16 (ptr-load-v128-u8 hp 0))
                               (q0 u8x16
                                   (v128-i8x16-add (v128-andnot l0 notlo) (v128-andnot (v128-i16x8-shl h 4) nothi)))
                               (q1 u8x16
                                   (v128-i8x16-add (v128-andnot l1 notlo) (v128-andnot (v128-i16x8-shl h 2) nothi)))
                               (q2 u8x16
                                   (v128-i8x16-add (v128-andnot (v128-i16x8-lshr l0 4) notlo) (v128-andnot h nothi)))
                               (q3 u8x16
                                   (v128-i8x16-add (v128-andnot (v128-i16x8-lshr l1 4) notlo)
                                                   (v128-andnot (v128-i16x8-lshr h 2) nothi)))
                               (sv i16x8
                                   (v128-i16x8-ashr (v128-swizzle-u8 (v128-splat-i64 (ptr-load-u64 sp 0)) sc_lanes) 8))
                               (sr f32x4 (v128-shuffle-f32 sv sv 228)) (ao i64 (+ a_off (shl (+ (shl two 2) one) 4)))
                               (sub i64 20))
                          (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                            (call-leaf rel_qk_4r_at (+ t0 ao) (+ t1 ao))
                            (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                              (call-leaf rel_qk_4r_at (+ t2 ao) (+ t3 ao))
                              (while (!= 0 1)
                                (let* ((scale i32x4 (v128-dup-lane-i32 sr 0))
                                       (we i16x8 (v128-i16x8-mul (v128-i16x8-sub (v128-andnot q0 odd) center) scale))
                                       (wo i16x8 (v128-i16x8-mul (v128-i16x8-sub (v128-i16x8-lshr q0 8) center) scale))
                                       (a0 u8x16 (ptr-load-v128-u8 p0 sub)) (a1 u8x16 (ptr-load-v128-u8 p1 sub))
                                       (a2 u8x16 (ptr-load-v128-u8 p2 sub)) (a3 u8x16 (ptr-load-v128-u8 p3 sub)))
                                  (set! s0
                                        (v128-i32x4-add s0
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a0 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a0 8) wo))))
                                  (set! s1
                                        (v128-i32x4-add s1
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a1 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a1 8) wo))))
                                  (set! s2
                                        (v128-i32x4-add s2
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a2 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a2 8) wo))))
                                  (set! s3
                                        (v128-i32x4-add s3
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a3 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a3 8) wo)))))
                                (let* ((scale i32x4 (v128-dup-lane-i32 sr 1))
                                       (we i16x8 (v128-i16x8-mul (v128-i16x8-sub (v128-andnot q1 odd) center) scale))
                                       (wo i16x8 (v128-i16x8-mul (v128-i16x8-sub (v128-i16x8-lshr q1 8) center) scale))
                                       (a0 u8x16 (ptr-load-v128-u8 p0 (+ sub 32)))
                                       (a1 u8x16 (ptr-load-v128-u8 p1 (+ sub 32)))
                                       (a2 u8x16 (ptr-load-v128-u8 p2 (+ sub 32)))
                                       (a3 u8x16 (ptr-load-v128-u8 p3 (+ sub 32))))
                                  (set! s0
                                        (v128-i32x4-add s0
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a0 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a0 8) wo))))
                                  (set! s1
                                        (v128-i32x4-add s1
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a1 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a1 8) wo))))
                                  (set! s2
                                        (v128-i32x4-add s2
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a2 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a2 8) wo))))
                                  (set! s3
                                        (v128-i32x4-add s3
                                                        (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl a3 8) 8) we)
                                                                        (v128-i32x4-dot-i16x8 (v128-i16x8-ashr a3 8) wo)))))
                                (set! sub (+ sub 64))
                                (if (= sub 148) (break))
                                (set! q0 q2)
                                (set! q1 q3)
                                (set! sr (v128-shuffle-f32 sr sr 78)))))))))
                  (set! j (+ j 1))
                  (if (= j 4) (break)))
                (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                  (call-leaf rel_qk_4r_at (+ t0 a_off) (+ t1 a_off))
                  (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                    (call-leaf rel_qk_4r_at (+ t2 a_off) (+ t3 a_off))
                    (let* ((sums i32x4
                                 (v128-i32x4-addp (v128-i32x4-addp s0 s1)
                                                  (v128-i32x4-addp s2 s3)))
                           (da_bits i32x4
                                    (v128-i32x4-make (v128-extract-i32 (ptr-load-v128-u8 p0 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p1 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p2 0) 0)
                                                     (v128-extract-i32 (ptr-load-v128-u8 p3 0) 0)))
                           (da f32x4 (v128-shuffle-f32 da_bits da_bits 228))
                           (next f32x4
                                 (v128-f32x4-add p
                                                 (v128-f32x4-mul (v128-i32x4->f32x4 sums)
                                                                 (v128-f32x4-mul (v128-splat-f32 dw) da)))))
                      (set! p q)
                      (set! q next)))))))
          (set! n (- n 1))
          (if (= n 0) (break))
          (set! a_off (+ a_off 276))
          (set! ha (+ ha hs))
          (set! wa (+ wa ws)))
        (if (!= (bit-and nb 1) 0) (let ((tmp f32x4 p)) (set! p q) (set! q tmp)))
        (let ((res f32x4 (v128-f32x4-add p q)))
          (let-mv ((out (ptr f32 mut)) (_o i64))
            (call-leaf rel_q6k_out_at oa)
            (if (= rows 1)
                (ptr-put-v128! out 0 res)
                (progn
                  (ptr-put-f32! out 0 (v128-f32x4-extract res 0)) (ptr-put-f32! out 4 (v128-f32x4-extract res 1))
                  (ptr-put-f32! out 8 (v128-f32x4-extract res 2))
                  (if (< 3 nt) (ptr-put-f32! out 12 (v128-f32x4-extract res 3))))))))
      (set! hdr (+ hdr hrs))
      (set! quants (+ quants qrs))
      (set! oa (+ oa 4))
      (set! row (+ row 1)))))

;; The multi-token Q4_K and Q6_K kernels: ng row groups of four rows, or one row (rows = 1, ng = 1). The output is in

;; row-group/token order. A positive block count is required before loading a token.
;; In the four-row case three leftover tokens also go through the tile: it takes nt = 3, reads the third activation
;; twice and leaves the fourth output lane alone.
(def- rel_qk_groups ((kind i64) (ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (ng i64) (ap (ptr u32)) (m i64)
                 (nb i64) (oa0 i64) (rows i64)) -> usize
  (if (= nb 0) (progn (call-leaf rel_zero_words oa0 (* (* ng m) rows)) (return 0)))
  (let ((ha i64 ha0) (qa i64 qa0) (oa i64 oa0) (g i64 0))
    (while (< g ng)
      (let ((t0 i64 0))
        (while (<= (+ t0 4) m)
          (if (= kind 4)
              (call-leaf rel_q4k_tile ha hs hrs qa qst qrs ap t0 nb oa rows 4)
              (call-leaf rel_q6k_tile ha hs hrs qa qst qrs ap t0 nb oa rows 4))
          (set! oa (+ oa (shl rows 4)))
          (set! t0 (+ t0 4)))
        (if (and (= rows 4) (< (+ t0 2) m))
            (progn
              (if (= kind 4)
                  (call-leaf rel_q4k_tile ha hs hrs qa qst qrs ap t0 nb oa 4 (- m t0))
                  (call-leaf rel_q6k_tile ha hs hrs qa qst qrs ap t0 nb oa 4 (- m t0)))
              (set! oa (+ oa (shl (- m t0) 4))) (set! t0 m)))
        (while (< t0 m)
          (let ((a i64 (ptr-load-u32 ap t0)) (v f32 0.0))
            (if (= kind 4)
                (set! v (call-leaf rel_q4_k_rows ha hs hrs qa qst qrs a nb rows oa))
                (set! v (call-leaf rel_q6_k_rows ha hs hrs qa qst qrs a nb rows oa)))
            (if (= rows 1) (let-mv ((op (ptr f32 mut)) (_o i64)) (call-leaf rel_q6k_out_at oa) (ptr-put-f32! op 0 v))))
          (set! oa (+ oa (shl rows 2)))
          (set! t0 (+ t0 1))))
      (set! ha (+ ha (shl hrs 2)))
      (set! qa (+ qa (shl qrs 2)))
      (set! g (+ g 1))))
  (return 0))

(def ampk_dot_q4_k_4r_a8_256_wasm_relaxed
  ((h (ptr u8)) (hs usize) (hrs usize) (q (ptr u8)) (qst usize) (qrs usize) (ng usize)
   (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> void
  (call-leaf rel_qk_groups 4 (ptr-addr h) hs hrs (ptr-addr q) qst qrs ng a m nb (ptr-addr out) 4))

(def ampk_dot_q6_k_4r_a8_256_wasm_relaxed
  ((h (ptr u8)) (hs usize) (hrs usize) (q (ptr u8)) (qst usize) (qrs usize) (ng usize)
   (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> void
  (call-leaf rel_qk_groups 6 (ptr-addr h) hs hrs (ptr-addr q) qst qrs ng a m nb (ptr-addr out) 4))

(def ampk_dot_q4_k_a8_256_wasm_relaxed ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf rel_q4_k_rows (ptr-addr w) 144 0 (+ (ptr-addr w) 16) 144 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q4_k_l3_a8_256_wasm_relaxed ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf rel_q4_k_rows (ptr-addr wh) 16 0 (ptr-addr wq) 128 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q4_k_mt_a8_256_wasm_relaxed
  ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf rel_qk_groups 4 (ptr-addr hdr) hs 0 (ptr-addr qs) qst 0 1 a m nb (ptr-addr out) 1)))

(def ampk_dot_q6_k_a8_256_wasm_relaxed ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (let ((wa i64 (ptr-addr w))) (return (call-leaf rel_q6_k_rows (+ wa 192) 210 0 (+ wa 0) 210 0 (ptr-addr a) nb 1 0))))

(def ampk_dot_q6_k_l3_a8_256_wasm_relaxed ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf rel_q6_k_rows (ptr-addr wh) 18 0 (ptr-addr wq) 192 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q6_k_mt_a8_256_wasm_relaxed
  ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf rel_qk_groups 6 (ptr-addr hdr) hs 0 (ptr-addr qs) qst 0 1 a m nb (ptr-addr out) 1)))
