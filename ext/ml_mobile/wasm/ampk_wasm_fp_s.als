;;; SIMD128 kernels for the AMPK Wasm tiers: A8 quantization, the f32 dot product, the Q8_0 row/4-row/L1/L2 dots,
;;; and the Q4_0, Q4_K and Q6_K dots (the tier record of ../ampk_abi_s.als). Bit-exact with the scalar tier.
;;;
;;; V8 rebuilds a vector literal at each use when a loop has more than one exit, and the pointer check of a group is an
;;; exit. A vector loaded before the loop stays in its register, so the loops take their constants from this table. Rows
;;; may start at any byte. (v128-shuffle-f32 v v 228) keeps every lane; it only views bytes as binary32.

(const-table lanes (array u8 128)
  (128 128 128 128 128 128 128 128 128 128 128 128 128 128 128 128   ;   0 sign bytes
     0   0 128 127   0   0 128 127   0   0 128 127   0   0 128 127   ;  16 infinity, the exponent field
   128   0  64  75 128   0  64  75 128   0  64  75 128   0  64  75   ;  32 1.5 * 2^23 + 128
   255   0 255   0 255   0 255   0 255   0 255   0 255   0 255   0   ;  48 even bytes
     0   0   0 112   0   0   0 112   0   0   0 112   0   0   0 112   ;  64 bits 28 to 30
     0   0 128 117   0   0 128 117   0   0 128 117   0   0 128 117   ;  80 2^108
     0   0 128  69   0   0 128  69   0   0 128  69   0   0 128  69   ;  96 2^12, for an infinite scale times 2^-4
     0   0   0  58   0   0   0  58   0   0   0  58   0   0   0  58))  ; 112 the exponent bits that it lacks

;; Name an address as a pointer, so a group is read by index off the hoisted pointer.
(def- floats_at ((a i64)) -> (values (ptr f32) i64) (return (values a 0)))

;; Bits of the largest magnitude in the n values at p, in groups of eight. The last group may overlap the one before.
;; An infinity or NaN gives infinity: min returns its second operand for a NaN.
(def- peak_bits ((p i64) (n i64)) -> i64
  (let* ((zero f32x4 (v128-splat-f32 0.0)) (hi f32x4 zero) (lo f32x4 zero) (hi2 f32x4 zero) (lo2 f32x4 zero)
         (top u8x16 (load-v128-u8 lanes 16)) (inf f32x4 (v128-shuffle-f32 top top 228))
         (off0 i64 (- n 8)) (at_elem i64 off0) (p_elem i64 0))
    (let-mv ((base (ptr f32)) (z0 i64)) (call-leaf floats_at p)
      (while (!= 0 1)
        (set! hi (v128-f32x4-max hi (v128-f32x4-min (ptr-load-v128-f32 base at_elem) inf)))
        (set! lo (v128-f32x4-min lo (ptr-load-v128-f32 base at_elem)))
        (set! hi2 (v128-f32x4-max hi2 (v128-f32x4-min (ptr-load-v128-f32 base (+ at_elem 4)) inf)))
        (set! lo2 (v128-f32x4-min lo2 (ptr-load-v128-f32 base (+ at_elem 4))))
        (if (>= p_elem off0) (break))
        (set! at_elem p_elem)
        (set! p_elem (+ p_elem 8)))
      ;; lo can hold a NaN only where hi holds infinity, so the NaN has to be the first operand here.
      (set! hi (v128-f32x4-max (v128-f32x4-sub zero (v128-f32x4-min lo lo2)) (v128-f32x4-max hi hi2)))
      (set! hi (v128-f32x4-max hi (v128-shuffle-f32 hi hi 78)))
      (return (v128-extract-i32 (v128-f32x4-max hi (v128-shuffle-f32 hi hi 177)) 0)))))

;; Round a magnitude to binary16, nearest even. The result is at least 0x7C00 from 65520 up, and for an infinity or NaN.
;; Adding and subtracting 2^13 times its power of two, but at least 2^-14 * 2^13, rounds to eleven significant bits or
;; to a multiple of 2^-24. Scaling by 2^-112 then puts the encoding at bit 13.
(def- half_bits ((ax i64)) -> i64
  (let ((e i64 (bit-and ax 0x7F800000)))
    (if (< e 0x38800000) (set! e 0x38800000))
    (let ((m f32 (bits->f32 (+ e 0x06800000))))
      (return (shr (f32->bits (f32* (f32- (f32+ (bits->f32 ax) m) m) (bits->f32 0x07800000))) 13)))))

(def- group_at ((a i64) (b i64)) -> (values (ptr f32) (ptr u8 mut)) (return (values a b)))

;; Quantize 32 values at p to bytes at o, q = nearest-even(x * inv) with |q| <= 127. The low 16 bits of the result are

;; the sum of q. Adding 1.5 * 2^23 + 128 leaves q + 128 in the low byte and 0x4B40 above it, so a signed pack keeps that
;; byte in each pair. A sum of two q is exact because the second operand is reduced before the addition.
(def- quant32 ((p i64) (inv f32) (o i64)) -> i64
  (let* ((v f32x4 (v128-splat-f32 inv)) (sum f32x4 (v128-splat-f32 0.0))
         (magic u8x16 (load-v128-u8 lanes 32)) (twice f32x4 (v128-splat-f32 25166080.0))
         (even u8x16 (load-v128-u8 lanes 48)) (sign u8x16 (load-v128-u8 lanes 0))
         (eoff i64 0))
    (let-mv ((xf (ptr f32)) (ob (ptr u8 mut))) (call-leaf group_at p o)
      (while (!= 0 1)
        (let* ((a f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 xf eoff) v))
               (b f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 xf (+ eoff 4)) v))
               (c f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 xf (+ eoff 8)) v))
               (e f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 xf (+ eoff 12)) v)))
          (ptr-put-v128-u8! ob eoff
            (v128-u8x16-xor sign
              (v128-pack-i16->u8 (v128-u8x16-and (v128-pack-i16->u8 a b) even)
                                 (v128-u8x16-and (v128-pack-i16->u8 c e) even))))
          (set! sum (v128-f32x4-add sum (v128-f32x4-add (v128-f32x4-add a (v128-f32x4-sub b twice))
                                                        (v128-f32x4-add c (v128-f32x4-sub e twice))))))
        (set! eoff (+ eoff 16))
        (if (>= eoff 32) (break)))
      (return (f32->bits (f32+ (v128-reduce-add-f32 sum) 12582912.0))))))

(def- half_at ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))

;; Quantize one block of n = 32 or 256 values at x to s. Return the end of the block, or an error below 7 that leaves it
;; unwritten. An A8_32 block is a binary16 scale, one sum and the bytes; an A8_256 block is a binary32 scale, eight sums
;; and the bytes. Halfwords go out in order: the scale from v, then the sum of each group of 32. A scale that rounds to
;; zero clears inv, which makes every q and sum zero.
(def- quant_block ((x i64) (s i64) (n i64)) -> i64
  (let* ((stop i64 (+ x (shl n 2))) (peak i64 (call-leaf peak_bits x n))
         (v i64 (f32->bits (f32/ (bits->f32 peak) 127.0))) (inv f32 (f32/ 127.0 (bits->f32 peak)))
         (o i64 (+ s (+ (shr n 7) (+ 2 (shr n 4))))) (soff i64 0)
         (woff i64 (shr n 8)))
    (if (>= peak 0x7F800000) (return 5))
    (if (= n 32)
      (progn
        (set! v (call-leaf half_bits v))
        (if (>= v 0x7C00) (return 6)))
      (progn
        (if (> peak 0x5F800000) (return 6))
        (if (< peak 0x17800000) (set! v 0))))
    (if (= v 0) (set! inv 0.0))
    (let-mv ((bases (ptr u16 mut)) (zs i64)) (call-leaf half_at s)
      (while (!= 0 1)
        (ptr-put-u16! bases soff (bit-and v 65535))
        (set! soff (+ soff 1))
        (set! v (shr v 16))
        ;; Only a binary32 scale has a second half; soff is never at woff for A8_32.
        (if (!= soff woff)
          (progn
            (if (= x stop) (break))
            (set! v (call-leaf quant32 x inv o))
            (set! x (+ x 128))
            (set! o (+ o 32)))))
      (return o))))

;; Quantize k values. Only whole blocks are valid, and the first error stops.
(def- quant_blocks ((x i64) (k i64) (out i64) (n i64)) -> i64
  (let ((end i64 (+ x (shl k 2))))
    (if (!= (bit-and k (- n 1)) 0) (return 1))
    (while (!= x end)
      (set! out (call-leaf quant_block x out n))
      (if (< out 7) (return out))
      (set! x (+ x (shl n 2))))
    (return 0)))

(def ampk_quant_a8_32_wasm ((x (ptr f32)) (k usize) (out (ptr u8 mut))) -> usize
  (return (call-leaf quant_blocks (ptr-addr x) k (ptr-addr out) 32)))
(def ampk_quant_a8_256_wasm ((x (ptr f32)) (k usize) (out (ptr u8 mut))) -> usize
  (return (call-leaf quant_blocks (ptr-addr x) k (ptr-addr out) 256)))

;; Exact 0-ULP f32 dot of n values at x and y, with the scalar tier's pairwise order.
;; Eight products per iteration into two partials, then a scalar tail and pairwise fold.
(def ampk_dot_f32_wasm ((x (ptr f32)) (y (ptr f32)) (n usize)) -> f32
  (local-buf pbuf 32)
  (let* ((lo f32x4 (v128-splat-f32 0.0)) (hi f32x4 (v128-splat-f32 0.0)) (e i64 0))
    (while (<= (+ e 8) n)
      (set! lo (v128-f32x4-add lo (v128-f32x4-mul (ptr-load-v128-f32 x e) (ptr-load-v128-f32 y e))))
      (set! hi (v128-f32x4-add hi (v128-f32x4-mul (ptr-load-v128-f32 x (+ e 4)) (ptr-load-v128-f32 y (+ e 4)))))
      (set! e (+ e 8)))
    (put-v128-f32! pbuf 0 lo)
    (put-v128-f32! pbuf 16 hi)
    (let ((j i64 0))
      (while (< e n)
        (put-f32! pbuf (* j 4) (f32+ (load-f32 pbuf (* j 4)) (f32* (ptr-load-f32 x e) (ptr-load-f32 y e))))
        (set! j (+ j 1))
        (set! e (+ e 1))))
    (return (f32+ (f32+ (f32+ (load-f32 pbuf 0) (load-f32 pbuf 4)) (f32+ (load-f32 pbuf 8) (load-f32 pbuf 12)))
                  (f32+ (f32+ (load-f32 pbuf 16) (load-f32 pbuf 20)) (f32+ (load-f32 pbuf 24) (load-f32 pbuf 28)))))))

;; Q8_0 dots against A8_32 activations. Block b adds (float)(sum of products) * (weight scale * activation scale) to
;; partial b mod 2.
;;
;; Widening bytes costs a multiplication by one here, so they split into halfwords in place. A weight stays in the high
;; byte of its halfword, so the sums are 256 times too large. They are exact in binary32, being at most 2^27 with eight
;; zero low bits, and taking both scales times 2^-4 removes the factor.
;;
;; A binary16 scale is its low 15 bits at bit 13, times 2^112. Infinities and NaNs then still lack exponent bits.
;;
;; The operand order of an addition or multiplication decides which of two NaNs it returns, so it is part of the result.

(def- blocks_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- halves_at ((a i64) (b i64)) -> (values (ptr u16) (ptr u16)) (return (values a b)))
(def- token_at ((a i64) (o i64)) -> (values (ptr u32) (ptr u8 mut)) (return (values a o)))

;; Liftoff clears every local on entry, which a dot of one block notices, so this has few of them.
(def ampk_dot_q8_0_a8_32_wasm ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (let ((wa i64 (ptr-addr w)) (aa i64 (ptr-addr a)) (n i64 nb) (even u8x16 (load-v128-u8 lanes 48))
        (next f32 0.0) (cur f32 0.0))
    (if (= n 0) (return 0.0))
    (while (!= 0 1)
      (let-mv ((wb (ptr u8)) (ab (ptr u8))) (call-leaf blocks_at wa aa)
        (let* ((q u8x16 (ptr-load-v128-u8 wb 2)) (x u8x16 (ptr-load-v128-u8 ab 4))
               (s i32x4 (v128-i32x4-add
                          (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl x 8) 8) (v128-i16x8-shl q 8))
                          (v128-i32x4-dot-i16x8 (v128-i16x8-ashr x 8) (v128-andnot q even)))))
          (set! q (ptr-load-v128-u8 wb 18))
          (set! x (ptr-load-v128-u8 ab 20))
          (set! s (v128-i32x4-add s
                    (v128-i32x4-add
                      (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl x 8) 8) (v128-i16x8-shl q 8))
                      (v128-i32x4-dot-i16x8 (v128-i16x8-ashr x 8) (v128-andnot q even)))))
          (set! s (v128-i32x4-add s (v128-shuffle-f32 s s 78)))
          (let* ((sum f32x4 (v128-i32x4->f32x4 s)) (v f32 0.0)
                 (h i64 (v128-extract-i32 (ptr-load-v128-u8 wb 0) 0))
                 (dw f32 (f32* (bits->f32 (bit-and (sar (shl h 48) 35) 0x8FFFFFFF))
                               324518553658426726783156020576256.0)))
            (if (= (bit-and h 0x7C00) 0x7C00) (set! dw (bits->f32 (bit-or (f32->bits dw) 0x3A000000))))
            (set! h (v128-extract-i32 (ptr-load-v128-u8 ab 0) 0))
            (set! v (f32* (bits->f32 (bit-and (sar (shl h 48) 35) 0x8FFFFFFF)) 324518553658426726783156020576256.0))
            (if (= (bit-and h 0x7C00) 0x7C00) (set! v (bits->f32 (bit-or (f32->bits v) 0x3A000000))))
            (set! v (f32+ next (f32* (f32* dw v) (f32+ (v128-f32x4-extract sum 0) (v128-f32x4-extract sum 1)))))
            (set! next cur)
            (set! cur v))))
      (set! wa (+ wa 34))
      (set! aa (+ aa 36))
      (set! n (- n 1))
      (if (= n 0) (break)))
    ;; Partial 0 plus partial 1. V8 may swap the operands of a scalar addition, but not those of a vector one.
    (if (!= (bit-and nb 1) 0)
      (return (v128-f32x4-extract (v128-f32x4-add (v128-splat-f32 cur) (v128-splat-f32 next)) 0)))
    (return (v128-f32x4-extract (v128-f32x4-add (v128-splat-f32 next) (v128-splat-f32 cur)) 0))))

;; Dot four rows with each of max(m, 1) tokens, and write four floats per token to oa0. For rs0 >= 0 the rows are Q8_0
;; rows rs0 bytes apart, with their first quants at wa0 and scales at sa0. Otherwise they are an L1 group, which has 128
;; bytes of quants and four scales per block. at0 is the activation if m = 0, and an array of m of them otherwise.
;;
;; The output also holds the sums of the first two rows. V8 orders the operations of a basic block by depth, so without
;; a store between the pairs it would load all four rows first and spill them.
(def- rows4 ((wa0 i64) (sa0 i64) (rs0 i64) (at0 i64) (m i64) (nb i64) (oa0 i64)) -> void
  (let* ((rs i64 rs0) (ss i64 rs0) (wstep i64 34) (sstep i64 34) (left i64 m) (ta i64 at0) (oa i64 oa0) (aa i64 at0)
         (wa i64 0) (sa i64 0) (n i64 0)
         (zero f32x4 (v128-splat-f32 0.0)) (nzero f32x4 (v128-splat-f32 -0.0)) (even u8x16 (load-v128-u8 lanes 48))
         (gap u8x16 (load-v128-u8 lanes 64)) (scale u8x16 (load-v128-u8 lanes 80)) (top u8x16 (load-v128-u8 lanes 96))
         (rest u8x16 (load-v128-u8 lanes 112)) (next f32x4 zero) (cur f32x4 zero))
    (if (< rs 0) (progn (set! rs 32) (set! ss 2) (set! wstep 128) (set! sstep 8)))
    (while (!= 0 1)
      (set! wa wa0)
      (set! sa sa0)
      (set! n nb)
      (set! next zero)
      (set! cur zero)
      (let-mv ((token (ptr u32)) (out (ptr u8 mut))) (call-leaf token_at ta oa)
        (if (!= n 0)
          (progn
            (if (!= m 0) (set! aa (ptr-load-u32 token 0)))
            (while (!= 0 1)
              (let ((v f32x4 zero) (da f32 0.0) (p1 i64 (+ wa rs)) (p2 i64 0))
                (set! p2 (+ p1 rs))
                (let-mv ((ab (ptr u8)) (_ab (ptr u8))) (call-leaf blocks_at aa aa)
                  (let* ((x u8x16 (ptr-load-v128-u8 ab 4)) (y u8x16 (ptr-load-v128-u8 ab 20))
                         (e0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x 8) 8)) (o0 i16x8 (v128-i16x8-ashr x 8))
                         (e1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y 8) 8)) (o1 i16x8 (v128-i16x8-ashr y 8))
                         (h i64 (v128-extract-i32 (ptr-load-v128-u8 ab 0) 0)))
                    (let-mv ((r0 (ptr u8)) (r1 (ptr u8))) (call-leaf blocks_at wa p1)
                      (let* ((w0 u8x16 (ptr-load-v128-u8 r0 0)) (x0 u8x16 (ptr-load-v128-u8 r0 16))
                             (s0 i32x4 (v128-i32x4-add
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e0 (v128-i16x8-shl w0 8))
                                                         (v128-i32x4-dot-i16x8 o0 (v128-andnot w0 even)))
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e1 (v128-i16x8-shl x0 8))
                                                         (v128-i32x4-dot-i16x8 o1 (v128-andnot x0 even)))))
                             (w1 u8x16 (ptr-load-v128-u8 r1 0)) (x1 u8x16 (ptr-load-v128-u8 r1 16))
                             (s1 i32x4 (v128-i32x4-add
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e0 (v128-i16x8-shl w1 8))
                                                         (v128-i32x4-dot-i16x8 o0 (v128-andnot w1 even)))
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e1 (v128-i16x8-shl x1 8))
                                                         (v128-i32x4-dot-i16x8 o1 (v128-andnot x1 even))))))
                        (ptr-put-v128! out 0
                          (v128-i32x4-add (v128-shuffle-f32 s0 s1 68) (v128-shuffle-f32 s0 s1 238)))))
                    (let-mv ((r2 (ptr u8)) (r3 (ptr u8))) (call-leaf blocks_at p2 (+ p2 rs))
                      (let* ((w2 u8x16 (ptr-load-v128-u8 r2 0)) (x2 u8x16 (ptr-load-v128-u8 r2 16))
                             (s2 i32x4 (v128-i32x4-add
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e0 (v128-i16x8-shl w2 8))
                                                         (v128-i32x4-dot-i16x8 o0 (v128-andnot w2 even)))
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e1 (v128-i16x8-shl x2 8))
                                                         (v128-i32x4-dot-i16x8 o1 (v128-andnot x2 even)))))
                             (w3 u8x16 (ptr-load-v128-u8 r3 0)) (x3 u8x16 (ptr-load-v128-u8 r3 16))
                             (s3 i32x4 (v128-i32x4-add
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e0 (v128-i16x8-shl w3 8))
                                                         (v128-i32x4-dot-i16x8 o0 (v128-andnot w3 even)))
                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 e1 (v128-i16x8-shl x3 8))
                                                         (v128-i32x4-dot-i16x8 o1 (v128-andnot x3 even)))))
                             (q i32x4 (v128-i32x4-add (v128-shuffle-f32 s2 s3 68) (v128-shuffle-f32 s2 s3 238)))
                             (p u8x16 (ptr-load-v128-u8 out 0)))
                        (set! v (v128-i32x4->f32x4
                                  (v128-i32x4-add (v128-shuffle-f32 p q 136) (v128-shuffle-f32 p q 221))))))
                    (set! da (f32* (bits->f32 (bit-and (sar (shl h 48) 35) 0x8FFFFFFF))
                                   324518553658426726783156020576256.0))
                    (if (= (bit-and h 0x7C00) 0x7C00) (set! da (bits->f32 (bit-or (f32->bits da) 0x3A000000))))))
                (set! p1 (+ sa ss))
                (set! p2 (+ p1 ss))
                (let-mv ((h0 (ptr u16)) (h1 (ptr u16))) (call-leaf halves_at sa p1)
                  (let-mv ((h2 (ptr u16)) (h3 (ptr u16))) (call-leaf halves_at p2 (+ p2 ss))
                    ;; An fma that starts from -0.0 is a multiplication that also takes integer lanes.
                    (let* ((h i32x4 (v128-insert-i32 (v128-insert-i32 (v128-insert-i32
                                      (v128-splat-i32 (ptr-load-u16 h0 0)) 1 (ptr-load-u16 h1 0)) 2 (ptr-load-u16 h2 0))
                                      3 (ptr-load-u16 h3 0)))
                           (bits i32x4 (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl h 16) 3) gap))
                           (r f32x4 (v128-fma-f32 nzero bits scale))
                           (dw i32x4 (v128-i32x4-add r (v128-andnot rest (v128-i32x4-gt (v128-andnot top r) zero)))))
                      (set! v (v128-f32x4-mul (v128-fma-f32 nzero (v128-splat-f32 da) dw) v)))))
                (if (= wstep 34) (set! v (v128-f32x4-add v next)) (set! v (v128-f32x4-add next v)))
                (set! next cur)
                (set! cur v))
              (set! wa (+ wa wstep))
              (set! sa (+ sa sstep))
              (set! aa (+ aa 36))
              (set! n (- n 1))
              (if (= n 0) (break)))))
        ;; Partial 0 plus partial 1 for an L1 group, and partial 1 plus partial 0 for rows.
        (if (= (bit-and nb 1) (shr wstep 7)) (let ((last f32x4 cur)) (set! cur next) (set! next last)))
        (ptr-put-v128! out 0 (v128-f32x4-add next cur)))
      (set! left (- left 1))
      (if (<= left 0) (break))
      (set! ta (+ ta 4))
      (set! oa (+ oa 16)))))

(def ampk_dot_q8_0_4r_a8_32_wasm ((w (ptr u8)) (wrs usize) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> void
  (call-leaf rows4 (+ (ptr-addr w) 2) (ptr-addr w) wrs (ptr-addr a) 0 nb (ptr-addr out)))
(def ampk_dot_q8_0_l1_a8_32_wasm ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> usize
  (call-leaf rows4 (ptr-addr wq) (ptr-addr ws) -1 (ptr-addr a) 0 nb (ptr-addr out))
  (return 0))
(def ampk_dot_q8_0_l1_mt_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (a_ptrs (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (if (!= m 0) (call-leaf rows4 (ptr-addr wq) (ptr-addr ws) -1 (ptr-addr a_ptrs) m nb (ptr-addr out)))
  (return 0))

;; Q4_0 dots against A8_32 activations. Block b adds (float)(sum of products) * (weight scale * activation scale) to
;; partial b mod 2. A binary16 scale becomes its low 15 bits at bit 13, times 2^112. Only infinities and NaNs then have
;; all the bits of 65536, and those still lack the exponent bits 0x38000000.

(const-table q4_lanes (array u8 144)
  (255  31   0 112 255  31   0 112 255  31   0 112 255  31   0 112   ;   0 the bits that a scale at bit 13 leaves clear
     0   0 128 119   0   0 128 119   0   0 128 119   0   0 128 119   ;  16 2^112
     0   0 128  71   0   0 128  71   0   0 128  71   0   0 128  71   ;  32 65536
   255 255 255 199 255 255 255 199 255 255 255 199 255 255 255 199   ;  48 all but the exponent bits 0x38000000
   192 192 192 192 192 192 192 192 192 192 192 192 192 192 192 192   ;  64 all but a 6-bit field
   207 207 207 207 207 207 207 207 207 207 207 207 207 207 207 207   ;  80 all but the top of one
   240 240 240 240 240 240 240 240 240 240 240 240 240 240 240 240   ;  96 all but the low nibble of a byte
   240 255 240 255 240 255 240 255 240 255 240 255 240 255 240 255   ; 112 all but the low nibble of a halfword
   255  15 255  15 255  15 255  15 255  15 255  15 255  15 255  15)) ; 128 all but the high one

;; Views of block addresses. There are several, because the compiler only inlines a leaf that has few calls.
(def- q4_row_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- q4_token_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- q4_pair_at ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
(def- q4_scales_at ((a i64) (b i64)) -> (values (ptr u64) (ptr u32)) (return (values a b)))
(def- q4_out_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8 mut)) (return (values a b)))

;; One Q4_0 row. A stored nibble is the weight plus 8, and the activation sum in the block header takes the 8 back out.
;; Both scales are decoded as lanes of one vector; the other lanes repeat the weight scale, so no lane is subnormal by
;; accident.
(def ampk_dot_q4_0_a8_32_wasm ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (let* ((wa i64 (ptr-addr w)) (aa i64 (ptr-addr a)) (n i64 nb) (next f32 0.0) (cur f32 0.0)
         (zero i32x4 (v128-splat-i32 0)) (nzero f32x4 (v128-splat-f32 -0.0)) (low u8x16 (load-v128-u8 q4_lanes 112))
         (gap u8x16 (load-v128-u8 q4_lanes 0)) (up u8x16 (load-v128-u8 q4_lanes 16))
         (top u8x16 (load-v128-u8 q4_lanes 32)) (rest u8x16 (load-v128-u8 q4_lanes 48)))
    (if (= n 0) (return 0.0))
    (while (!= 0 1)
      (let-mv ((wb (ptr u8)) (ab (ptr u8))) (call-leaf q4_row_at wa aa)
        (let* ((p u8x16 (ptr-load-v128-u8 wb 2)) (x u8x16 (ptr-load-v128-u8 ab 4)) (y u8x16 (ptr-load-v128-u8 ab 20))
               (s i32x4 (v128-i32x4-add
                          (v128-i32x4-add
                            (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl x 8) 8) (v128-andnot p low))
                            (v128-i32x4-dot-i16x8 (v128-i16x8-ashr x 8) (v128-andnot (v128-i16x8-lshr p 8) low)))
                          (v128-i32x4-add
                            (v128-i32x4-dot-i16x8 (v128-i16x8-ashr (v128-i16x8-shl y 8) 8)
                                                  (v128-andnot (v128-i16x8-lshr p 4) low))
                            (v128-i32x4-dot-i16x8 (v128-i16x8-ashr y 8) (v128-i16x8-lshr p 12)))))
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
(def- q4_0_rows ((qa0 i64) (sa0 i64) (k i64) (aa0 i64) (aa1 i64) (nb i64) (oa i64)) -> void
  (let* ((qa i64 qa0) (sa i64 sa0) (ax i64 aa0) (ay i64 aa1) (n i64 nb) (rs i64 32) (half i64 16)
         (zero i32x4 (v128-splat-i32 0)) (nzero f32x4 (v128-splat-f32 -0.0))
         (mask u8x16 (load-v128-u8 q4_lanes 128))
         (gap u8x16 (load-v128-u8 q4_lanes 0)) (up u8x16 (load-v128-u8 q4_lanes 16))
         (top u8x16 (load-v128-u8 q4_lanes 32)) (rest u8x16 (load-v128-u8 q4_lanes 48))
         (p0 f32x4 (v128-splat-f32 0.0)) (r0 f32x4 p0) (p1 f32x4 p0) (r1 f32x4 p0))
    (if (!= k 4) (progn (set! rs 16) (set! half 64)))
    (if (= aa1 0) (set! ay ax))
    (while (< 0 n)
      (let-mv ((a0 (ptr u8)) (a1 (ptr u8))) (call-leaf q4_token_at ax ay)
        (let* ((x0 u8x16 (ptr-load-v128-u8 a0 4)) (y0 u8x16 (ptr-load-v128-u8 a0 20))
               (xe0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x0 8) 8)) (xo0 i16x8 (v128-i16x8-ashr x0 8))
               (ye0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y0 8) 8)) (yo0 i16x8 (v128-i16x8-ashr y0 8))
               (x1 u8x16 (ptr-load-v128-u8 a1 4)) (y1 u8x16 (ptr-load-v128-u8 a1 20))
               (xe1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x1 8) 8)) (xo1 i16x8 (v128-i16x8-ashr x1 8))
               (ye1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y1 8) 8)) (yo1 i16x8 (v128-i16x8-ashr y1 8))
               (s0a i32x4 zero) (s0b i32x4 zero) (s1a i32x4 zero) (s1b i32x4 zero)
               (w i64 qa) (r i64 2))
          (while (!= 0 1)
            (let-mv ((w0 (ptr f32)) (w1 (ptr f32))) (call-leaf q4_pair_at w (+ w half))
              (let* ((p f32x4 (ptr-load-v128-f32 w0 0)) (q f32x4 (ptr-load-v128-f32 w1 0)))
                (if (!= k 4)
                  (let ((z f32x4 p)) (set! p (v128-unpacklo-f64 z q)) (set! q (v128-unpackhi-f64 z q))))
                (let* ((ple i16x8 (v128-i16x8-shl p 12))
                       (plo i32x4 (v128-andnot (v128-i16x8-shl p 4) mask))
                       (phe i32x4 (v128-andnot (v128-i16x8-shl p 8) mask))
                       (pho i32x4 (v128-andnot p mask))
                       (qle i16x8 (v128-i16x8-shl q 12))
                       (qlo i32x4 (v128-andnot (v128-i16x8-shl q 4) mask))
                       (qhe i32x4 (v128-andnot (v128-i16x8-shl q 8) mask))
                       (qho i32x4 (v128-andnot q mask)))
                  (set! s0a s0b)
                  (set! s0b (v128-i32x4-addp
                              (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe0 ple)
                                                (v128-i32x4-dot-i16x8 xo0 plo))
                                (v128-i32x4-add (v128-i32x4-dot-i16x8 ye0 phe) (v128-i32x4-dot-i16x8 yo0 pho)))
                              (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe0 qle)
                                                (v128-i32x4-dot-i16x8 xo0 qlo))
                                (v128-i32x4-add (v128-i32x4-dot-i16x8 ye0 qhe) (v128-i32x4-dot-i16x8 yo0 qho)))))
                  (if (!= aa1 0) (progn (set! s1a s1b)
                                   (set! s1b (v128-i32x4-addp
                                               (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe1 ple)
                                                                 (v128-i32x4-dot-i16x8 xo1 plo))
                                                 (v128-i32x4-add (v128-i32x4-dot-i16x8 ye1 phe)
                                                   (v128-i32x4-dot-i16x8 yo1 pho)))
                                               (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe1 qle)
                                                                 (v128-i32x4-dot-i16x8 xo1 qlo))
                                                 (v128-i32x4-add (v128-i32x4-dot-i16x8 ye1 qhe)
                                                   (v128-i32x4-dot-i16x8 yo1 qho))))))))))
            (set! r (- r 1)) (if (= r 0) (break))
            (set! w (+ w rs)))
          (let-mv ((sp (ptr u64)) (_h (ptr u32))) (call-leaf q4_scales_at sa ax)
            (let* ((hs i32x4 (v128-widen-lo-u16->u32 (v128-splat-i64 (ptr-load-u64 sp 0))))
                   (f f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl hs 16) 3) gap) up))
                   (dw f32x4 (v128-fma-f32 nzero
                               (v128-i32x4-add f (v128-andnot (v128-i32x4-eq (v128-andnot top f) zero) rest))
                               (v128-splat-f32 1.0))))
              (let* ((h i64 (v128-extract-i32 (ptr-load-v128-u8 a0 0) 0)) (da f32 (call-leaf qk_half h))
                     (term f32x4 (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s0a s0b) 12))
                                   (v128-f32x4-mul dw (v128-splat-f32 da))))
                     (next f32x4 (v128-f32x4-add p0 term)))
                (set! p0 r0) (set! r0 next))
              (if (!= aa1 0) (let*
                               ((h i64 (v128-extract-i32 (ptr-load-v128-u8 a1 0) 0)) (da f32 (call-leaf qk_half h))
                                (term f32x4 (v128-f32x4-mul
                                              (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s1a s1b) 12))
                                              (v128-f32x4-mul dw (v128-splat-f32 da))))
                                (next f32x4 (v128-f32x4-add p1 term)))
                               (set! p1 r1) (set! r1 next)))))))
      (set! n (- n 1)) (set! qa (+ qa (shl k 4))) (set! sa (+ sa (shl k 1)))
      (set! ax (+ ax 36)) (set! ay (+ ay 36)))
    (let-mv ((_ob (ptr u8)) (out (ptr u8 mut))) (call-leaf q4_out_at oa oa)
      (if (!= (bit-and nb 1) 0)
        (progn
          (ptr-put-v128! out 0 (v128-f32x4-add r0 p0))
          (if (!= aa1 0) (ptr-put-v128! out (shl k 2) (v128-f32x4-add r1 p1))))
        (progn
          (ptr-put-v128! out 0 (v128-f32x4-add p0 r0))
          (if (!= aa1 0) (ptr-put-v128! out (shl k 2) (v128-f32x4-add p1 r1))))))))

;; Keep the output token-major while each tile walks the L1/L2 row groups.
(def- q4_0_group ((wq i64) (ws i64) (k i64) (ap (ptr u32)) (m i64) (nb i64) (oa0 i64)) -> usize
  (if (= nb 0) (progn (call-leaf zero_words oa0 (* k m)) (return 0)))
  (let ((tk i64 0) (oa i64 oa0))
    (while (< tk m)
      (let ((a0 i64 (ptr-load-u32 ap tk)) (a1 i64 0) (r i64 0))
        (if (< (+ tk 1) m) (set! a1 (ptr-load-u32 ap (+ tk 1))))
        (while (< r k)
          (call-leaf q4_0_rows (+ wq (shl r 3)) (+ ws (shl r 1)) k a0 a1 nb (+ oa (shl r 2)))
          (set! r (+ r 4))))
      (set! oa (+ oa (shl k 3)))
      (set! tk (+ tk 2)))
    (return 0)))

(def ampk_dot_q4_0_l1_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> usize
  (call-leaf q4_0_rows (ptr-addr wq) (ptr-addr ws) 4 (ptr-addr a) 0 nb (ptr-addr out))
  (return 0))
(def ampk_dot_q4_0_l1_mt_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (a_ptrs (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf q4_0_group (ptr-addr wq) (ptr-addr ws) 4 a_ptrs m nb (ptr-addr out))))
(def ampk_dot_q4_0_l2_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (a_ptrs (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf q4_0_group (ptr-addr wq) (ptr-addr ws) 8 a_ptrs m nb (ptr-addr out))))

;; Write exact positive zeros without inspecting any input address.
(def- zero_words ((out i64) (n i64)) -> void
  (let-mv ((p (ptr f32 mut)) (_z i64)) (call-leaf out_at out)
    (let ((i i64 0))
      (while (< i n)
        (ptr-put-f32! p i 0.0)
        (set! i (+ i 1))))))

;; Typed views of the byte-addressed Wasm ABI. Packed scales need not be naturally aligned.
(def- out_at ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- qk_4r_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- qk_4r_q_at ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))
(def- qk_4r_ab_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u16)) (return (values a b)))
(def- qk_4r_hd_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))

;; Eight Q8_0 L2 rows and one token. A block keeps four columns of eight bytes per row, so a load holds one column of two
;; rows, and two shuffles make each row whole. Weights stay in the high byte of a halfword, as in the Q8_0 row.
(def- q8_l2_rows ((wa0 i64) (sa0 i64) (aa0 i64) (nb i64) (oa i64)) -> void
  (let* ((wa i64 wa0) (sa i64 sa0) (aa i64 aa0) (n i64 nb) (z i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (even u8x16 (load-v128-u8 lanes 48))
         (gap u8x16 (load-v128-u8 q4_lanes 0)) (up u8x16 (load-v128-u8 q4_lanes 16))
         (top u8x16 (load-v128-u8 q4_lanes 32)) (rest u8x16 (load-v128-u8 q4_lanes 48))
         (a0 f32x4 (v128-splat-f32 0.0)) (a1 f32x4 a0) (b0 f32x4 a0) (b1 f32x4 a0))
    (while (!= 0 1)
      (let-mv ((ab (ptr u8)) (sp (ptr u8)))
        (call-leaf qk_4r_at aa sa)
        (let* ((x u8x16 (ptr-load-v128-u8 ab 4)) (y u8x16 (ptr-load-v128-u8 ab 20))
               (xe i16x8 (v128-i16x8-ashr (v128-i16x8-shl x 8) 8)) (xo i16x8 (v128-i16x8-ashr x 8))
               (ye i16x8 (v128-i16x8-ashr (v128-i16x8-shl y 8) 8)) (yo i16x8 (v128-i16x8-ashr y 8)) (s0 i32x4 z)
               (s1 i32x4 z) (s2 i32x4 z) (s3 i32x4 z) (j i64 0))
          (while (!= 0 1)
            (let-mv ((wb (ptr u8)) (_w i64))
              (call-leaf qk_4r_q_at (+ wa j))
              (let* ((c0 u8x16 (ptr-load-v128-u8 wb 0)) (c1 u8x16 (ptr-load-v128-u8 wb 64))
                     (c2 u8x16 (ptr-load-v128-u8 wb 128)) (c3 u8x16 (ptr-load-v128-u8 wb 192))
                     (p f32x4 (v128-shuffle-f32 c0 c1 68)) (q f32x4 (v128-shuffle-f32 c2 c3 68))
                     (u f32x4 (v128-shuffle-f32 c0 c1 238)) (v f32x4 (v128-shuffle-f32 c2 c3 238)))
                (set! s0 s1)
                (set! s1 s2)
                (set! s2 s3)
                (set! s3
                      (v128-i32x4-addp (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe (v128-i16x8-shl p 8))
                                                                       (v128-i32x4-dot-i16x8 xo (v128-andnot p even)))
                                                       (v128-i32x4-add (v128-i32x4-dot-i16x8 ye (v128-i16x8-shl q 8))
                                                                       (v128-i32x4-dot-i16x8 yo (v128-andnot q even))))
                                       (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe (v128-i16x8-shl u 8))
                                                                       (v128-i32x4-dot-i16x8 xo (v128-andnot u even)))
                                                       (v128-i32x4-add (v128-i32x4-dot-i16x8 ye (v128-i16x8-shl v 8))
                                                                       (v128-i32x4-dot-i16x8 yo (v128-andnot v even))))))))
            (set! j (+ j 16))
            (if (= j 64) (break)))
          (let* ((h8 u8x16 (ptr-load-v128-u8 sp 0))
                 (vda f32x4 (v128-splat-f32 (call-leaf qk_half (v128-extract-i32 (ptr-load-v128-u8 ab 0) 0))))
                 (h0 i32x4 (v128-widen-lo-u16->u32 h8)) (h1 i32x4 (v128-widen-hi-u16->u32 h8))
                 (f0 f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl h0 16) 3) gap) up))
                 (f1 f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl h1 16) 3) gap) up)))
            (set! f0
                  (v128-fma-f32 nzero (v128-i32x4-add f0 (v128-andnot (v128-i32x4-eq (v128-andnot top f0) z) rest))
                                vda))
            (set! f1
                  (v128-fma-f32 nzero (v128-i32x4-add f1 (v128-andnot (v128-i32x4-eq (v128-andnot top f1) z) rest))
                                vda))
            (set! f0
                  (v128-f32x4-add a1
                                  (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s0 s1) 8)) f0)))
            (set! f1
                  (v128-f32x4-add b1
                                  (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s2 s3) 8)) f1)))
            (set! a1 a0)
            (set! a0 f0)
            (set! b1 b0)
            (set! b0 f1))))
      (set! n (- n 1))
      (if (= n 0) (break))
      (set! wa (+ wa 256))
      (set! sa (+ sa 16))
      (set! aa (+ aa 36)))
    ;; Partial 0 plus partial 1.
    (if (= (bit-and nb 1) 0) (let ((x f32x4 a0) (y f32x4 b0)) (set! a0 a1) (set! a1 x) (set! b0 b1) (set! b1 y)))
    (let-mv ((op (ptr f32 mut)) (_o i64))
      (call-leaf out_at oa)
      (ptr-put-v128! op 0 (v128-f32x4-add a0 a1))
      (ptr-put-v128! op 4 (v128-f32x4-add b0 b1)))))

;; Four of the eight rows of a Q8_0 L2 group and four tokens. Each pair of rows is decoded once for the four tokens.
(def- q8_l2_tile ((wa0 i64) (sa0 i64) (ap (ptr u32)) (tk i64) (nb i64) (oa i64)) -> void
  (let* ((wa i64 wa0) (sa i64 sa0) (n i64 nb) (off i64 0) (z i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (even u8x16 (load-v128-u8 lanes 48))
         (gap u8x16 (load-v128-u8 q4_lanes 0)) (up u8x16 (load-v128-u8 q4_lanes 16))
         (top u8x16 (load-v128-u8 q4_lanes 32)) (rest u8x16 (load-v128-u8 q4_lanes 48)) (t0 i64 (ptr-load-u32 ap tk))
         (t1 i64 (ptr-load-u32 ap (+ tk 1))) (t2 i64 (ptr-load-u32 ap (+ tk 2))) (t3 i64 (ptr-load-u32 ap (+ tk 3)))
         (p0 f32x4 (v128-splat-f32 0.0)) (q0 f32x4 p0) (p1 f32x4 p0) (q1 f32x4 p0) (p2 f32x4 p0) (q2 f32x4 p0)
         (p3 f32x4 p0) (q3 f32x4 p0))
    (while (!= 0 1)
      (let-mv ((a0 (ptr u8)) (a1 (ptr u8)))
        (call-leaf qk_4r_at (+ t0 off) (+ t1 off))
        (let-mv ((a2 (ptr u8)) (a3 (ptr u8)))
          (call-leaf qk_4r_at (+ t2 off) (+ t3 off))
          (let* ((x0 u8x16 (ptr-load-v128-u8 a0 4)) (y0 u8x16 (ptr-load-v128-u8 a0 20))
                 (xe0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x0 8) 8)) (xo0 i16x8 (v128-i16x8-ashr x0 8))
                 (ye0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y0 8) 8)) (yo0 i16x8 (v128-i16x8-ashr y0 8)) (s0 i32x4 z)
                 (r0 i32x4 z) (x1 u8x16 (ptr-load-v128-u8 a1 4)) (y1 u8x16 (ptr-load-v128-u8 a1 20))
                 (xe1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x1 8) 8)) (xo1 i16x8 (v128-i16x8-ashr x1 8))
                 (ye1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y1 8) 8)) (yo1 i16x8 (v128-i16x8-ashr y1 8)) (s1 i32x4 z)
                 (r1 i32x4 z) (x2 u8x16 (ptr-load-v128-u8 a2 4)) (y2 u8x16 (ptr-load-v128-u8 a2 20))
                 (xe2 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x2 8) 8)) (xo2 i16x8 (v128-i16x8-ashr x2 8))
                 (ye2 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y2 8) 8)) (yo2 i16x8 (v128-i16x8-ashr y2 8)) (s2 i32x4 z)
                 (r2 i32x4 z) (x3 u8x16 (ptr-load-v128-u8 a3 4)) (y3 u8x16 (ptr-load-v128-u8 a3 20))
                 (xe3 i16x8 (v128-i16x8-ashr (v128-i16x8-shl x3 8) 8)) (xo3 i16x8 (v128-i16x8-ashr x3 8))
                 (ye3 i16x8 (v128-i16x8-ashr (v128-i16x8-shl y3 8) 8)) (yo3 i16x8 (v128-i16x8-ashr y3 8)) (s3 i32x4 z)
                 (r3 i32x4 z) (j i64 0))
            (while (!= 0 1)
              (let-mv ((wb (ptr u8)) (_w i64))
                (call-leaf qk_4r_q_at (+ wa j))
                (let* ((c0 u8x16 (ptr-load-v128-u8 wb 0)) (c1 u8x16 (ptr-load-v128-u8 wb 64))
                       (c2 u8x16 (ptr-load-v128-u8 wb 128)) (c3 u8x16 (ptr-load-v128-u8 wb 192))
                       (u0 f32x4 (v128-shuffle-f32 c0 c1 68)) (u1 f32x4 (v128-shuffle-f32 c2 c3 68))
                       (v0 f32x4 (v128-shuffle-f32 c0 c1 238)) (v1 f32x4 (v128-shuffle-f32 c2 c3 238))
                       (p0e i16x8 (v128-i16x8-shl u0 8)) (p0o i32x4 (v128-andnot u0 even))
                       (p1e i16x8 (v128-i16x8-shl u1 8)) (p1o i32x4 (v128-andnot u1 even))
                       (q0e i16x8 (v128-i16x8-shl v0 8)) (q0o i32x4 (v128-andnot v0 even))
                       (q1e i16x8 (v128-i16x8-shl v1 8)) (q1o i32x4 (v128-andnot v1 even)))
                  (set! s0 r0)
                  (set! r0
                        (v128-i32x4-addp (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe0 p0e)
                                                                         (v128-i32x4-dot-i16x8 xo0 p0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye0 p1e)
                                                                         (v128-i32x4-dot-i16x8 yo0 p1o)))
                                         (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe0 q0e)
                                                                         (v128-i32x4-dot-i16x8 xo0 q0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye0 q1e)
                                                                         (v128-i32x4-dot-i16x8 yo0 q1o)))))
                  (set! s1 r1)
                  (set! r1
                        (v128-i32x4-addp (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe1 p0e)
                                                                         (v128-i32x4-dot-i16x8 xo1 p0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye1 p1e)
                                                                         (v128-i32x4-dot-i16x8 yo1 p1o)))
                                         (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe1 q0e)
                                                                         (v128-i32x4-dot-i16x8 xo1 q0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye1 q1e)
                                                                         (v128-i32x4-dot-i16x8 yo1 q1o)))))
                  (set! s2 r2)
                  (set! r2
                        (v128-i32x4-addp (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe2 p0e)
                                                                         (v128-i32x4-dot-i16x8 xo2 p0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye2 p1e)
                                                                         (v128-i32x4-dot-i16x8 yo2 p1o)))
                                         (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe2 q0e)
                                                                         (v128-i32x4-dot-i16x8 xo2 q0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye2 q1e)
                                                                         (v128-i32x4-dot-i16x8 yo2 q1o)))))
                  (set! s3 r3)
                  (set! r3
                        (v128-i32x4-addp (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe3 p0e)
                                                                         (v128-i32x4-dot-i16x8 xo3 p0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye3 p1e)
                                                                         (v128-i32x4-dot-i16x8 yo3 p1o)))
                                         (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 xe3 q0e)
                                                                         (v128-i32x4-dot-i16x8 xo3 q0o))
                                                         (v128-i32x4-add (v128-i32x4-dot-i16x8 ye3 q1e)
                                                                         (v128-i32x4-dot-i16x8 yo3 q1o)))))))
              (if (= j 16) (break))
              (set! j 16))
            (let-mv ((sp (ptr u64)) (_s (ptr u8)))
              (call-leaf qk_4r_cs_at sa sa)
              (let* ((hw i32x4 (v128-widen-lo-u16->u32 (v128-splat-i64 (ptr-load-u64 sp 0))))
                     (fw f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl hw 16) 3) gap) up))
                     (dw f32x4
                         (v128-fma-f32 nzero
                                       (v128-i32x4-add fw (v128-andnot (v128-i32x4-eq (v128-andnot top fw) z) rest))
                                       (v128-splat-f32 1.0)))
                     ;; dw holds four rows and da four tokens. Rows with a NaN weight scale clear every token's scale after it is
                     ;; splat, so the product keeps the weight's payload whichever operand order the engine picks.
                     (dn i32x4 (v128-i32x4-gt (v128-i32x4-lshr (v128-i32x4-shl dw 1) 1) (load-v128-u8 lanes 16)))
                     (ha i32x4
                         (v128-i32x4-make (v128-extract-i32 (ptr-load-v128-u8 a0 0) 0)
                                          (v128-extract-i32 (ptr-load-v128-u8 a1 0) 0)
                                          (v128-extract-i32 (ptr-load-v128-u8 a2 0) 0)
                                          (v128-extract-i32 (ptr-load-v128-u8 a3 0) 0)))
                     (fa f32x4 (v128-fma-f32 nzero (v128-andnot (v128-i32x4-ashr (v128-i32x4-shl ha 16) 3) gap) up))
                     (da i32x4 (v128-i32x4-add fa (v128-andnot (v128-i32x4-eq (v128-andnot top fa) z) rest))))
                (let ((v f32x4
                         (v128-f32x4-add p0
                                         (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s0 r0) 8))
                                                         (v128-fma-f32 nzero dw (v128-andnot (v128-shuffle-f32 da da 0) dn))))))
                  (set! p0 q0)
                  (set! q0 v))
                (let ((v f32x4
                         (v128-f32x4-add p1
                                         (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s1 r1) 8))
                                                         (v128-fma-f32 nzero dw (v128-andnot (v128-shuffle-f32 da da 85) dn))))))
                  (set! p1 q1)
                  (set! q1 v))
                (let ((v f32x4
                         (v128-f32x4-add p2
                                         (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s2 r2) 8))
                                                         (v128-fma-f32 nzero dw (v128-andnot (v128-shuffle-f32 da da 170) dn))))))
                  (set! p2 q2)
                  (set! q2 v))
                (let ((v f32x4
                         (v128-f32x4-add p3
                                         (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-ashr (v128-i32x4-addp s3 r3) 8))
                                                         (v128-fma-f32 nzero dw (v128-andnot (v128-shuffle-f32 da da 255) dn))))))
                  (set! p3 q3)
                  (set! q3 v)))))))
      (set! n (- n 1))
      (if (= n 0) (break))
      (set! wa (+ wa 256))
      (set! sa (+ sa 16))
      (set! off (+ off 36)))
    ;; Partial 0 plus partial 1.
    (if (!= (bit-and nb 1) 0)
        (let ((v0 f32x4 p0) (v1 f32x4 p1) (v2 f32x4 p2) (v3 f32x4 p3))
          (set! p0 q0)
          (set! q0 v0)
          (set! p1 q1)
          (set! q1 v1)
          (set! p2 q2)
          (set! q2 v2)
          (set! p3 q3)
          (set! q3 v3)))
    (let-mv ((out (ptr f32 mut)) (_o i64))
      (call-leaf out_at oa)
      (ptr-put-v128! out 0 (v128-f32x4-add p0 q0))
      (ptr-put-v128! out 8 (v128-f32x4-add p1 q1))
      (ptr-put-v128! out 16 (v128-f32x4-add p2 q2))
      (ptr-put-v128! out 24 (v128-f32x4-add p3 q3)))))

;; Store eight rows per token, in row-group/token order.
(def ampk_dot_q8_0_l2_rg_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (qrg usize) (srg usize) (ng usize) (ap (ptr u32)) (m usize)
   (nb usize) (out (ptr f32 mut))) -> void
  (if (= nb 0) (progn (call-leaf zero_words (ptr-addr out) (shl (* ng m) 3)) (return)))
  (let ((w i64 (ptr-addr wq)) (s i64 (ptr-addr ws)) (o i64 (ptr-addr out)) (rg i64 0))
    (while (< rg ng)
      (let ((tk i64 0))
        (while (<= (+ tk 4) m)
          (call-leaf q8_l2_tile w s ap tk nb o)
          (call-leaf q8_l2_tile (+ w 32) (+ s 8) ap tk nb (+ o 16))
          (set! o (+ o 128)) (set! tk (+ tk 4)))
        (while (< tk m)
          (call-leaf q8_l2_rows w s (ptr-load-u32 ap tk) nb o)
          (set! o (+ o 32)) (set! tk (+ tk 1))))
      (set! w (+ w qrg)) (set! s (+ s srg)) (set! rg (+ rg 1)))))

(def ampk_dot_q8_0_l2_a8_32_wasm
  ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (call-leaf ampk_dot_q8_0_l2_rg_a8_32_wasm wq ws 0 0 1 a m nb out)
  (return 0))

;; Each of the four signed Q6_K scales of a run, in the high byte of both halfwords of a lane.
(const-table q6_scale_lanes (array u8 16)
  (255 0 255 0  255 2 255 2  255 4 255 4  255 6 255 6))

(const-table q6_lanes (array u8 32)
 (207 207 207 207 207 207 207 207 207 207 207 207 207 207 207 207
  240 240 240 240 240 240 240 240 240 240 240 240 240 240 240 240))

(def- qk_heads_at ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
(def- qk_group_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u16)) (return (values a b)))
(def- qk_quants_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8)) (return (values a b)))
(def- qk_scale_at ((a i64) (b i64)) -> (values (ptr f32) (ptr u8)) (return (values a b)))

;; One Q4_K token and one or four rows. Rows without a stride repeat one header, so every lane then has the same scales.
(def- q4_k_rows ((ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (aa0 i64) (nb i64) (rows i64) (oa i64)) -> f32
  (let* ((ha i64 ha0) (qa i64 qa0) (aa i64 aa0) (n i64 nb) (zero i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (low u8x16 (load-v128-u8 q4_lanes 112))
         (rest_bytes i32x4 (v128-splat-i32 -256)) (next f32x4 (v128-splat-f32 0.0)) (cur f32x4 next) (d0 i32x4 zero)
         (d1 i32x4 zero) (d2 i32x4 zero) (d3 i32x4 zero))
    (if (!= n 0)
        (while (!= 0 1)
          (let-mv ((h0 (ptr f32)) (h1 (ptr f32)))
            (call-leaf qk_heads_at ha (+ ha hrs))
            (let-mv ((h2 (ptr f32)) (h3 (ptr f32)))
              (call-leaf qk_heads_at (+ ha (shl hrs 1)) (+ ha (* hrs 3)))
              (let* ((a f32x4 (ptr-load-v128-f32 h0 0)) (b f32x4 (ptr-load-v128-f32 h1 0))
                     (c f32x4 (ptr-load-v128-f32 h2 0)) (d f32x4 (ptr-load-v128-f32 h3 0))
                     (ab f32x4 (v128-unpacklo-f32 a b)) (cd f32x4 (v128-unpacklo-f32 c d))
                     (hs4 f32x4 (v128-unpacklo-f64 ab cd)) (sc4 f32x4 (v128-unpackhi-f64 ab cd))
                     (six u8x16 (load-v128-u8 q4_lanes 64)) (two u8x16 (load-v128-u8 q4_lanes 80))
                     (four u8x16 (load-v128-u8 q4_lanes 96)))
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
                      (call-leaf qk_group_at (+ aa (shl j 5)) (+ aa (shl j 1)))
                      (set! m
                            (v128-i32x4-add m
                                            (v128-i32x4-dot-i16x8 (v128-andnot mx rest_bytes)
                                                                  (v128-splat-i32 (ptr-load-u16 sb 2)))))
                      (set! mx (v128-i32x4-lshr mx 8))
                      (let* ((v u8x16 (ptr-load-v128-u8 gb 20)) (w u8x16 (ptr-load-v128-u8 gb 36))
                             (e0 i16x8 (v128-i16x8-ashr (v128-i16x8-shl v 8) 8)) (o0 i16x8 (v128-i16x8-ashr v 8))
                             (e1 i16x8 (v128-i16x8-ashr (v128-i16x8-shl w 8) 8)) (o1 i16x8 (v128-i16x8-ashr w 8))
                             (q i64 (+ qa (shl (shr j 1) 5))) (r i64 rows))
                        (while (!= 0 1)
                          (let-mv ((qb (ptr u8)) (_qb (ptr u8)))
                            (call-leaf qk_quants_at q q)
                            (let* ((p u8x16 (ptr-load-v128-u8 qb 0)) (u u8x16 (ptr-load-v128-u8 qb 16))
                                   (p0 i32x4 zero) (p1 i32x4 zero) (u0 i32x4 zero) (u1 i32x4 zero))
                              (if (= (bit-and j 1) 0)
                                  (progn
                                    (set! p0 (v128-andnot p low)) (set! p1 (v128-andnot (v128-i16x8-lshr p 8) low))
                                    (set! u0 (v128-andnot u low)) (set! u1 (v128-andnot (v128-i16x8-lshr u 8) low)))
                                  (progn
                                    (set! p0 (v128-andnot (v128-i16x8-lshr p 4) low))
                                    (set! p1 (v128-andnot (v128-i16x8-lshr p 12) low))
                                    (set! u0 (v128-andnot (v128-i16x8-lshr u 4) low))
                                    (set! u1 (v128-andnot (v128-i16x8-lshr u 12) low))))
                              (set! d0 d1)
                              (set! d1 d2)
                              (set! d2 d3)
                              (set! d3
                                    (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 e0 p0)
                                                                    (v128-i32x4-dot-i16x8 o0 p1))
                                                    (v128-i32x4-add (v128-i32x4-dot-i16x8 e1 u0)
                                                                    (v128-i32x4-dot-i16x8 o1 u1))))))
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
                    (call-leaf qk_scale_at aa aa)
                    (let* ((da f32x4 (v128-splat-f32 (ptr-load-f32 fp 0))) (gap u8x16 (load-v128-u8 q4_lanes 0))
                           (up u8x16 (load-v128-u8 q4_lanes 16)) (top u8x16 (load-v128-u8 q4_lanes 32))
                           (rest u8x16 (load-v128-u8 q4_lanes 48))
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
    (if (= rows 4) (let-mv ((op (ptr f32 mut)) (_z i64)) (call-leaf q6k_out_at oa) (ptr-put-v128! op 0 cur)))
    (return (v128-f32x4-extract cur 0))))

;; One Q6_K token and one or four rows. Bytes stay in the high half of each halfword, so a sum of products is exact in the
;; high half of its word, and a halfword dot multiplies it by the scale. Four rows go to oa; the result is lane 0.
(def- q6_k_rows ((ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (aa0 i64) (nb i64) (rows i64) (oa i64)) -> f32
  (let* ((ha i64 ha0) (qa i64 qa0) (aa i64 aa0) (n i64 nb) (z i32x4 (v128-splat-i32 0))
         (nzero f32x4 (v128-splat-f32 -0.0)) (notlo u8x16 (load-v128-u8 q6_lanes 16))
         (nothi u8x16 (load-v128-u8 q6_lanes 0)) (sc_lanes u8x16 (load-v128-u8 q6_scale_lanes 0))
         (center u8x16 (v128-splat-u8 224)) (even u8x16 (load-v128-u8 lanes 48)) (gap u8x16 (load-v128-u8 q4_lanes 0))
         (up u8x16 (load-v128-u8 q4_lanes 16)) (top u8x16 (load-v128-u8 q4_lanes 32))
         (rest u8x16 (load-v128-u8 q4_lanes 48)) (next f32x4 (v128-splat-f32 0.0)) (cur f32x4 next))
    (while (!= 0 1)
      (let ((d0 i32x4 z) (d1 i32x4 z) (d2 i32x4 z) (d3 i32x4 z) (j i64 0))
        (while (!= 0 1)
          (let* ((a_seg i64 (+ aa (+ (shl (bit-and j 2) 6) (shl (bit-and j 1) 4))))
                 (ql i64 (+ qa (+ (shl (bit-and j 2) 5) (shl (bit-and j 1) 4)))) (qh0 i64 (+ qa (+ 128 (shl j 4))))
                 (hp i64 (+ ha (+ (shl (bit-and j 2) 2) (bit-and j 1)))))
            (let-mv ((ab (ptr u8)) (_a i64))
              (call-leaf qk_4r_q_at a_seg)
              (let* ((a0 u8x16 (ptr-load-v128-u8 ab 20)) (a1 u8x16 (ptr-load-v128-u8 ab 52))
                     (a2 u8x16 (ptr-load-v128-u8 ab 84)) (a3 u8x16 (ptr-load-v128-u8 ab 116))
                     (e0 i16x8 (v128-i16x8-shl a0 8)) (o0 i32x4 (v128-andnot a0 even))
                     (e1 i16x8 (v128-i16x8-shl a1 8)) (o1 i32x4 (v128-andnot a1 even))
                     (e2 i16x8 (v128-i16x8-shl a2 8)) (o2 i32x4 (v128-andnot a2 even))
                     (e3 i16x8 (v128-i16x8-shl a3 8)) (o3 i32x4 (v128-andnot a3 even)) (r i64 rows))
                (while (!= 0 1)
                  (let-mv ((qb (ptr u8)) (qh (ptr u8)))
                    (call-leaf qk_4r_at ql qh0)
                    (let-mv ((cs (ptr u64)) (_cs (ptr u8)))
                      (call-leaf qk_4r_cs_at hp hp)
                      (let* ((sv i16x8
                                 (v128-i16x8-ashr (v128-swizzle-u8 (v128-splat-i64 (ptr-load-u64 cs 0)) sc_lanes) 8))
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
                                                 (v128-andnot (v128-i16x8-lshr h 2) nothi)))
                             (sum i32x4 d0))
                        (set! q0 (v128-i8x16-add q0 center))
                        (set! q1 (v128-i8x16-add q1 center))
                        (set! q2 (v128-i8x16-add q2 center))
                        (set! q3 (v128-i8x16-add q3 center))
                        (set! sum
                              (v128-i32x4-add sum
                                              (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i32x4-add (v128-i32x4-dot-i16x8 e0
                                                                                                                                          (v128-i16x8-shl q0
                                                                                                                                                          8))
                                                                                                                    (v128-i32x4-dot-i16x8 o0
                                                                                                                                          (v128-andnot q0
                                                                                                                                                       even)))
                                                                                                    (v128-dup-lane-i32 sv
                                                                                                                       0))
                                                                              (v128-i32x4-dot-i16x8 (v128-i32x4-add (v128-i32x4-dot-i16x8 e1
                                                                                                                                          (v128-i16x8-shl q1
                                                                                                                                                          8))
                                                                                                                    (v128-i32x4-dot-i16x8 o1
                                                                                                                                          (v128-andnot q1
                                                                                                                                                       even)))
                                                                                                    (v128-dup-lane-i32 sv
                                                                                                                       1)))
                                                              (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i32x4-add (v128-i32x4-dot-i16x8 e2
                                                                                                                                          (v128-i16x8-shl q2
                                                                                                                                                          8))
                                                                                                                    (v128-i32x4-dot-i16x8 o2
                                                                                                                                          (v128-andnot q2
                                                                                                                                                       even)))
                                                                                                    (v128-dup-lane-i32 sv
                                                                                                                       2))
                                                                              (v128-i32x4-dot-i16x8 (v128-i32x4-add (v128-i32x4-dot-i16x8 e3
                                                                                                                                          (v128-i16x8-shl q3
                                                                                                                                                          8))
                                                                                                                    (v128-i32x4-dot-i16x8 o3
                                                                                                                                          (v128-andnot q3
                                                                                                                                                       even)))
                                                                                                    (v128-dup-lane-i32 sv
                                                                                                                       3))))))
                        (set! d0 d1)
                        (set! d1 d2)
                        (set! d2 d3)
                        (set! d3 sum))))
                  (set! r (- r 1))
                  (if (= r 0) (break))
                  (set! ql (+ ql qrs))
                  (set! qh0 (+ qh0 qrs))
                  (set! hp (+ hp hrs))))))
          (set! j (+ j 1))
          (if (= j 4) (break)))
        (if (= rows 1) (set! d0 (v128-i32x4-add (v128-i32x4-add d0 d1) (v128-i32x4-add d2 d3))))
        (let-mv ((h0 (ptr u8)) (h1 (ptr u8)))
          (call-leaf qk_4r_hd_at ha (+ ha hrs))
          (let-mv ((h2 (ptr u8)) (h3 (ptr u8)))
            (call-leaf qk_4r_hd_at (+ ha (shl hrs 1)) (+ ha (* hrs 3)))
            (let-mv ((ab (ptr u8)) (_ab (ptr u16)))
              (call-leaf qk_4r_ab_at aa aa)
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
    (if (= rows 4) (let-mv ((op (ptr f32 mut)) (_z i64)) (call-leaf q6k_out_at oa) (ptr-put-v128! op 0 cur)))
    (return (v128-f32x4-extract cur 0))))

(def- q6k_out_at ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

(def- qk_4r_cs_at ((a i64) (b i64)) -> (values (ptr u64) (ptr u8)) (return (values a b)))

(def- qk_tile_u16 ((a i64)) -> (values (ptr u16) i64) (return (values a 0)))

;; Convert the packed scale, retaining the sign and payload of half NaNs.
(def- qk_half ((h i64)) -> f32
  (let ((f f32 (f32* (bits->f32 (bit-and (sar (shl h 48) 35) 0x8FFFFFFF)) 5192296858534827628530496329220096.0)))
    (if (= (bit-and h 0x7C00) 0x7C00) (set! f (bits->f32 (bit-or (f32->bits f) 0x38000000))))
    (return f)))

;; Four Q4_K tokens share each weight decode. A scaled nibble is at most 15*63, so it stays a halfword.
;; Activations stay in the high byte of a halfword, so a block sum is 256 times too large until the shift: a lane adds 64
;; products of at most 128*945, and 64*128*945*256 is below 2^31 for any activation bytes.
;; The two alternating sums and the order of the last addition are those of one token.
(def- q4k_tile ((ha0 i64) (hs i64) (hrs i64) (wa0 i64) (ws i64) (qrs i64) (ap (ptr u32)) (tk i64) (nb i64) (oa0 i64)
                (rows i64)) -> void
  (let* ((hdr i64 ha0) (quants i64 wa0) (oa i64 oa0) (row i64 0) (t0 i64 (ptr-load-u32 ap (+ tk 0)))
         (t1 i64 (ptr-load-u32 ap (+ tk 1))) (t2 i64 (ptr-load-u32 ap (+ tk 2))) (t3 i64 (ptr-load-u32 ap (+ tk 3)))
         (z i32x4 (v128-splat-i32 0)) (zero f32x4 (v128-splat-f32 0.0)) (low u8x16 (load-v128-u8 q4_lanes 112))
         (even u8x16 (load-v128-u8 lanes 48)))
    (while (< row rows)
      (let ((ha i64 hdr) (wa i64 quants) (n i64 nb) (a_off i64 0) (p f32x4 zero) (q f32x4 zero))
        (while (!= 0 1)
          (let-mv ((hb (ptr u8)) (_h (ptr u8)))
            (call-leaf qk_4r_at ha ha)
            (let* ((hdr u8x16 (ptr-load-v128-u8 hb 0)) (dd i64 (v128-extract-i32 hdr 0))
                   (lo i64 (v128-extract-i32 hdr 1)) (mi i64 (v128-extract-i32 hdr 2))
                   (hi i64 (v128-extract-i32 hdr 3))
                   (scales i64
                           (bit-or (bit-and lo 0x3F3F3F3F)
                                   (shl (bit-or (bit-and hi 0x0F0F0F0F) (bit-and (shr lo 2) 0x30303030)) 32)))
                   (mins i64
                         (bit-or (bit-and mi 0x3F3F3F3F)
                                 (shl (bit-or (bit-and (shr hi 4) 0x0F0F0F0F) (bit-and (shr mi 2) 0x30303030)) 32)))
                   (minv i16x8 (v128-widen-lo-u8->i16 (v128-splat-i64 mins))) (dw f32 (call-leaf qk_half dd))
                   (dm f32 (call-leaf qk_half (shr dd 16))))
              (let ((s0 i32x4 z) (s1 i32x4 z) (s2 i32x4 z) (s3 i32x4 z) (j i64 0))
                (while (!= 0 1)
                  (let-mv ((wp (ptr u8)) (_w i64))
                    (call-leaf qk_4r_q_at (+ wa j))
                    (let ((q0 i16x8 (v128-i16x8-lshr (ptr-load-v128-u8 wp 0) 0))
                          (q1 i16x8 (v128-i16x8-lshr (ptr-load-v128-u8 wp 16) 0)) (ao i64 (+ a_off (shl j 1)))
                          (sub i64 20))
                      (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                        (call-leaf qk_4r_at (+ t0 ao) (+ t1 ao))
                        (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                          (call-leaf qk_4r_at (+ t2 ao) (+ t3 ao))
                          (while (!= 0 1)
                            (let* ((scale i32x4 (v128-splat-i32 (* (bit-and scales 255) 65537)))
                                   (we0 i16x8 (v128-i16x8-mul (v128-andnot q0 low) scale))
                                   (wo0 i16x8 (v128-i16x8-mul (v128-andnot (v128-i16x8-lshr q0 8) low) scale))
                                   (we1 i16x8 (v128-i16x8-mul (v128-andnot q1 low) scale))
                                   (wo1 i16x8 (v128-i16x8-mul (v128-andnot (v128-i16x8-lshr q1 8) low) scale))
                                   (a0 u8x16 (ptr-load-v128-u8 p0 sub)) (b0 u8x16 (ptr-load-v128-u8 p0 (+ sub 16)))
                                   (a1 u8x16 (ptr-load-v128-u8 p1 sub)) (b1 u8x16 (ptr-load-v128-u8 p1 (+ sub 16)))
                                   (a2 u8x16 (ptr-load-v128-u8 p2 sub)) (b2 u8x16 (ptr-load-v128-u8 p2 (+ sub 16)))
                                   (a3 u8x16 (ptr-load-v128-u8 p3 sub)) (b3 u8x16 (ptr-load-v128-u8 p3 (+ sub 16))))
                              (set! s0
                                (v128-i32x4-add s0 (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl a0 8) we0) (v128-i32x4-dot-i16x8 (v128-andnot a0 even) wo0))
                                                                  (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl b0 8) we1) (v128-i32x4-dot-i16x8 (v128-andnot b0 even) wo1)))))
                              (set! s1
                                (v128-i32x4-add s1 (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl a1 8) we0) (v128-i32x4-dot-i16x8 (v128-andnot a1 even) wo0))
                                                                  (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl b1 8) we1) (v128-i32x4-dot-i16x8 (v128-andnot b1 even) wo1)))))
                              (set! s2
                                (v128-i32x4-add s2 (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl a2 8) we0) (v128-i32x4-dot-i16x8 (v128-andnot a2 even) wo0))
                                                                  (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl b2 8) we1) (v128-i32x4-dot-i16x8 (v128-andnot b2 even) wo1)))))
                              (set! s3
                                (v128-i32x4-add s3 (v128-i32x4-add (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl a3 8) we0) (v128-i32x4-dot-i16x8 (v128-andnot a3 even) wo0))
                                                                  (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-i16x8-shl b3 8) we1) (v128-i32x4-dot-i16x8 (v128-andnot b3 even) wo1))))))
                            (set! scales (shr scales 8))
                            (if (= sub 52) (break))
                            (set! q0 (v128-i16x8-lshr q0 4))
                            (set! q1 (v128-i16x8-lshr q1 4))
                            (set! sub 52))))))
                  (set! j (+ j 32))
                  (if (= j 128) (break)))
                (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                  (call-leaf qk_4r_at (+ t0 a_off) (+ t1 a_off))
                  (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                    (call-leaf qk_4r_at (+ t2 a_off) (+ t3 a_off))
                    (let* ((sums i32x4
                                 (v128-i32x4-addp (v128-i32x4-addp (v128-i32x4-ashr s0 8) (v128-i32x4-ashr s1 8))
                                                  (v128-i32x4-addp (v128-i32x4-ashr s2 8) (v128-i32x4-ashr s3 8))))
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
            (call-leaf q6k_out_at oa)
            (if (= rows 1)
                (ptr-put-v128! out 0 res)
                (progn
                  (ptr-put-f32! out 0 (v128-f32x4-extract res 0)) (ptr-put-f32! out 4 (v128-f32x4-extract res 1))
                  (ptr-put-f32! out 8 (v128-f32x4-extract res 2)) (ptr-put-f32! out 12 (v128-f32x4-extract res 3)))))))
      (set! hdr (+ hdr hrs))
      (set! quants (+ quants qrs))
      (set! oa (+ oa 4))
      (set! row (+ row 1)))))

;; Four tokens share each Q6_K weight decode. Center to [-32, 31] and apply the
;; signed subgroup scale once: the product fits in i16 even for scale -128.
;; Like Q4_K, keep the original alternating float sums and final add order.
(def- q6k_tile ((ha0 i64) (hs i64) (hrs i64) (wa0 i64) (ws i64) (qrs i64) (ap (ptr u32)) (tk i64) (nb i64) (oa0 i64)
                (rows i64)) -> void
  (let* ((hdr i64 ha0) (quants i64 wa0) (oa i64 oa0) (row i64 0) (t0 i64 (ptr-load-u32 ap (+ tk 0)))
         (t1 i64 (ptr-load-u32 ap (+ tk 1))) (t2 i64 (ptr-load-u32 ap (+ tk 2))) (t3 i64 (ptr-load-u32 ap (+ tk 3)))
         (z i32x4 (v128-splat-i32 0)) (zero f32x4 (v128-splat-f32 0.0)) (notlo u8x16 (load-v128-u8 q6_lanes 16))
         (nothi u8x16 (load-v128-u8 q6_lanes 0)) (center u8x16 (v128-splat-u8 224)))
    (while (< row rows)
      (let ((ha i64 hdr) (wa i64 quants) (n i64 nb) (a_off i64 0) (p f32x4 zero) (q f32x4 zero))
        (while (!= 0 1)
          (let-mv ((hb (ptr u16)) (_h i64))
            (call-leaf qk_tile_u16 ha)
            (let* ((dw f32 (call-leaf qk_half (ptr-load-u16 hb 8))))
              (let ((s0 i32x4 z) (s1 i32x4 z) (s2 i32x4 z) (s3 i32x4 z))
                (let ((j i64 0))
                  (while (< j 4)
                    (let* ((lo i64 (+ wa (+ (shl (bit-and j 2) 5) (shl (bit-and j 1) 4))))
                           (hi i64 (+ wa (+ 128 (shl j 4)))) (sc i64 (+ ha (+ (shl (bit-and j 2) 2) (bit-and j 1))))
                           (ao i64 (+ a_off (+ (shl (bit-and j 2) 6) (shl (bit-and j 1) 4)))))
                      (let-mv ((lp (ptr u8)) (hp (ptr u8)))
                        (call-leaf qk_4r_at lo hi)
                        (let-mv ((sp (ptr u64)) (_s (ptr u8)))
                          (call-leaf qk_4r_cs_at sc sc)
                          (let* ((w0 u8x16 (ptr-load-v128-u8 lp 0)) (w1 u8x16 (ptr-load-v128-u8 lp 32))
                                 (wh u8x16 (ptr-load-v128-u8 hp 0))
                                 (q0 u8x16
                                     (v128-i8x16-add (v128-andnot w0 notlo) (v128-andnot (v128-i16x8-shl wh 4) nothi)))
                                 (q1 u8x16
                                     (v128-i8x16-add (v128-andnot w1 notlo) (v128-andnot (v128-i16x8-shl wh 2) nothi)))
                                 (q2 u8x16
                                     (v128-i8x16-add (v128-andnot (v128-i16x8-lshr w0 4) notlo) (v128-andnot wh nothi)))
                                 (q3 u8x16
                                     (v128-i8x16-add (v128-andnot (v128-i16x8-lshr w1 4) notlo)
                                                     (v128-andnot (v128-i16x8-lshr wh 2) nothi)))
                                 (scales i64 (ptr-load-u64 sp 0)) (sub i64 0))
                            (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                              (call-leaf qk_4r_at (+ t0 ao) (+ t1 ao))
                              (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                                (call-leaf qk_4r_at (+ t2 ao) (+ t3 ao))
                                (while (< sub 128)
                                  (let* ((q0 u8x16 (v128-i8x16-add q0 center))
                                         (scale u8x16 (v128-splat-u8 (bit-and scales 255)))
                                         (q0l i16x8 (v128-mull-lo-i8->i16 q0 scale))
                                         (q0h i16x8 (v128-mull-hi-i8->i16 q0 scale))
                                         (a0 u8x16 (ptr-load-v128-u8 p0 (+ sub 20)))
                                         (a1 u8x16 (ptr-load-v128-u8 p1 (+ sub 20)))
                                         (a2 u8x16 (ptr-load-v128-u8 p2 (+ sub 20)))
                                         (a3 u8x16 (ptr-load-v128-u8 p3 (+ sub 20))))
                                    (set! s0
                                          (v128-i32x4-add s0
                                                          (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-widen-lo-i8->i16 a0)
                                                                                                q0l)
                                                                          (v128-i32x4-dot-i16x8 (v128-widen-hi-i8->i16 a0)
                                                                                                q0h))))
                                    (set! s1
                                          (v128-i32x4-add s1
                                                          (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-widen-lo-i8->i16 a1)
                                                                                                q0l)
                                                                          (v128-i32x4-dot-i16x8 (v128-widen-hi-i8->i16 a1)
                                                                                                q0h))))
                                    (set! s2
                                          (v128-i32x4-add s2
                                                          (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-widen-lo-i8->i16 a2)
                                                                                                q0l)
                                                                          (v128-i32x4-dot-i16x8 (v128-widen-hi-i8->i16 a2)
                                                                                                q0h))))
                                    (set! s3
                                          (v128-i32x4-add s3
                                                          (v128-i32x4-add (v128-i32x4-dot-i16x8 (v128-widen-lo-i8->i16 a3)
                                                                                                q0l)
                                                                          (v128-i32x4-dot-i16x8 (v128-widen-hi-i8->i16 a3)
                                                                                                q0h)))))
                                  (set! q0 q1)
                                  (set! q1 q2)
                                  (set! q2 q3)
                                  (set! scales (shr scales 16))
                                  (set! sub (+ sub 32)))))))))
                    (set! j (+ j 1))))
                (let-mv ((p0 (ptr u8)) (p1 (ptr u8)))
                  (call-leaf qk_4r_at (+ t0 a_off) (+ t1 a_off))
                  (let-mv ((p2 (ptr u8)) (p3 (ptr u8)))
                    (call-leaf qk_4r_at (+ t2 a_off) (+ t3 a_off))
                    (let* ((sums i32x4 (v128-i32x4-addp (v128-i32x4-addp s0 s1) (v128-i32x4-addp s2 s3)))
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
            (call-leaf q6k_out_at oa)
            (if (= rows 1)
                (ptr-put-v128! out 0 res)
                (progn
                  (ptr-put-f32! out 0 (v128-f32x4-extract res 0)) (ptr-put-f32! out 4 (v128-f32x4-extract res 1))
                  (ptr-put-f32! out 8 (v128-f32x4-extract res 2)) (ptr-put-f32! out 12 (v128-f32x4-extract res 3)))))))
      (set! hdr (+ hdr hrs))
      (set! quants (+ quants qrs))
      (set! oa (+ oa 4))
      (set! row (+ row 1)))))

;; The multi-token Q4_K and Q6_K kernels: ng row groups of four rows, or one row (rows = 1, ng = 1). The output is in

;; row-group/token order. A positive block count is required before loading a token.
(def- qk_groups ((kind i64) (ha0 i64) (hs i64) (hrs i64) (qa0 i64) (qst i64) (qrs i64) (ng i64) (ap (ptr u32)) (m i64)
                 (nb i64) (oa0 i64) (rows i64)) -> usize
  (if (= nb 0) (progn (call-leaf zero_words oa0 (* (* ng m) rows)) (return 0)))
  (let ((ha i64 ha0) (qa i64 qa0) (oa i64 oa0) (g i64 0))
    (while (< g ng)
      (let ((t0 i64 0))
        (while (<= (+ t0 4) m)
          (if (= kind 4)
              (call-leaf q4k_tile ha hs hrs qa qst qrs ap t0 nb oa rows)
              (call-leaf q6k_tile ha hs hrs qa qst qrs ap t0 nb oa rows))
          (set! oa (+ oa (shl rows 4)))
          (set! t0 (+ t0 4)))
        (while (< t0 m)
          (let ((a i64 (ptr-load-u32 ap t0)) (v f32 0.0))
            (if (= kind 4)
                (set! v (call-leaf q4_k_rows ha hs hrs qa qst qrs a nb rows oa))
                (set! v (call-leaf q6_k_rows ha hs hrs qa qst qrs a nb rows oa)))
            (if (= rows 1) (let-mv ((op (ptr f32 mut)) (_o i64)) (call-leaf q6k_out_at oa) (ptr-put-f32! op 0 v))))
          (set! oa (+ oa (shl rows 2)))
          (set! t0 (+ t0 1))))
      (set! ha (+ ha (shl hrs 2)))
      (set! qa (+ qa (shl qrs 2)))
      (set! g (+ g 1))))
  (return 0))

(def ampk_dot_q4_k_4r_a8_256_wasm
  ((h (ptr u8)) (hs usize) (hrs usize) (q (ptr u8)) (qst usize) (qrs usize) (ng usize)
   (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> void
  (call-leaf qk_groups 4 (ptr-addr h) hs hrs (ptr-addr q) qst qrs ng a m nb (ptr-addr out) 4))

(def ampk_dot_q6_k_4r_a8_256_wasm
  ((h (ptr u8)) (hs usize) (hrs usize) (q (ptr u8)) (qst usize) (qrs usize) (ng usize)
   (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> void
  (call-leaf qk_groups 6 (ptr-addr h) hs hrs (ptr-addr q) qst qrs ng a m nb (ptr-addr out) 4))

(def ampk_dot_q4_k_a8_256_wasm ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf q4_k_rows (ptr-addr w) 144 0 (+ (ptr-addr w) 16) 144 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q4_k_l3_a8_256_wasm ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf q4_k_rows (ptr-addr wh) 16 0 (ptr-addr wq) 128 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q4_k_mt_a8_256_wasm
  ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf qk_groups 4 (ptr-addr hdr) hs 0 (ptr-addr qs) qst 0 1 a m nb (ptr-addr out) 1)))

(def ampk_dot_q6_k_a8_256_wasm ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (let ((wa i64 (ptr-addr w))) (return (call-leaf q6_k_rows (+ wa 192) 210 0 (+ wa 0) 210 0 (ptr-addr a) nb 1 0))))

(def ampk_dot_q6_k_l3_a8_256_wasm ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32
  (if (= nb 0) (return 0.0))
  (return (call-leaf q6_k_rows (ptr-addr wh) 18 0 (ptr-addr wq) 192 0 (ptr-addr a) nb 1 0)))

(def ampk_dot_q6_k_mt_a8_256_wasm
  ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr u32)) (m usize) (nb usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf qk_groups 6 (ptr-addr hdr) hs 0 (ptr-addr qs) qst 0 1 a m nb (ptr-addr out) 1)))
