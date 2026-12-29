;;; SIMD128 binary32 kernels for the AMPK Wasm tiers: A8 quantization and the f32 dot product
;;; (include/ampk_kernels.h). Bit-exact with the scalar tier.
;;;
;;; V8 rebuilds a vector literal at each use when a loop has more than one exit, and the pointer check of a group is an
;;; exit. A vector loaded before the loop stays in its register, so the loops take their constants from this table. Rows
;;; may start at any byte. (v128-shuffle-f32 v v 228) keeps every lane; it only views bytes as binary32.

(const-table lanes (array u8 64)
  (128 128 128 128 128 128 128 128 128 128 128 128 128 128 128 128   ;   0 sign bytes
     0   0 128 127   0   0 128 127   0   0 128 127   0   0 128 127   ;  16 infinity, the exponent field
   128   0  64  75 128   0  64  75 128   0  64  75 128   0  64  75   ;  32 1.5 * 2^23 + 128
   255   0 255   0 255   0 255   0 255   0 255   0 255   0 255   0))   ;  48 even bytes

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
