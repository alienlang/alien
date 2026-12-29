;;; SIMD128 kernels for the AMPK Wasm tiers: A8 quantization, the f32 dot product, and the Q8_0 row, 4-row and L1 dots
;;; (include/ampk_kernels.h). Bit-exact with the scalar tier.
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
