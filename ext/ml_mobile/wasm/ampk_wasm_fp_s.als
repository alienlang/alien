;;; SIMD128 binary32 kernels for the AMPK Wasm tiers: A8 quantization (include/ampk_kernels.h) and binary16 rows
;;; (include/ampk_wasm_f16.h). Both are bit-exact with the scalar tier.
;;;
;;; V8 rebuilds a vector literal at each use when a loop has more than one exit, and the pointer check of a group is an
;;; exit. A vector loaded before the loop stays in its register, so the loops take their constants from this table. Rows
;;; may start at any byte. (v128-shuffle-f32 v v 228) keeps every lane; it only views bytes as binary32.

(const-table lanes (array u8 144)
  (128 128 128 128 128 128 128 128 128 128 128 128 128 128 128 128   ;   0 sign bytes
     0   1   4   5   8   9  12  13 128 128 128 128 128 128 128 128   ;   8 low halves to the top; 16 to the bottom
     0   0 128 127   0   0 128 127   0   0 128 127   0   0 128 127   ;  32 infinity, the exponent field
   128   0  64  75 128   0  64  75 128   0  64  75 128   0  64  75   ;  48 1.5 * 2^23 + 128
   255   0 255   0 255   0 255   0 255   0 255   0 255   0 255   0   ;  64 even bytes
   255 255 255 127 255 255 255 127 255 255 255 127 255 255 255 127   ;  80 magnitude
   128   2   3 128 128   6   7 128 128  10  11 128 128  14  15 128   ;  96 each lane down one byte
     0   0 128  67   0   0 128  67   0   0 128  67   0   0 128  67   ; 112 256.0
   128   1 128   3 128   5 128   7 128   9 128  11 128  13 128  15)) ; 128 odd bytes in place

;; Name an address as a pointer, so a group reaches its lanes at constant offsets after one check.
(def- floats_at ((a i64)) -> (values (ptr f32) i64) (return (values a 0)))

;; Bits of the largest magnitude in the eight values at last and in the groups of eight from p up to it. The last group
;; may overlap the one before. An infinity or NaN gives infinity: min returns its second operand for a NaN.
(def- peak_bits ((p i64) (last i64)) -> i64
  (let* ((zero f32x4 (v128-splat-f32 0.0)) (hi f32x4 zero) (lo f32x4 zero) (hi2 f32x4 zero) (lo2 f32x4 zero)
         (top u8x16 (load-v128-u8 lanes 32)) (inf f32x4 (v128-shuffle-f32 top top 228)) (at i64 last))
    (while (!= 0 1)
      (let-mv ((x (ptr f32)) (z i64)) (call-leaf floats_at at)
        (set! hi (v128-f32x4-max hi (v128-f32x4-min (ptr-load-v128-f32 x 0) inf)))
        (set! lo (v128-f32x4-min lo (ptr-load-v128-f32 x 0)))
        (set! hi2 (v128-f32x4-max hi2 (v128-f32x4-min (ptr-load-v128-f32 x 4) inf)))
        (set! lo2 (v128-f32x4-min lo2 (ptr-load-v128-f32 x 4))))
      (if (>= p last) (break))
      (set! at p)
      (set! p (+ p 32)))
    ;; lo can hold a NaN only where hi holds infinity, so the NaN has to be the first operand here.
    (set! hi (v128-f32x4-max (v128-f32x4-sub zero (v128-f32x4-min lo lo2)) (v128-f32x4-max hi hi2)))
    (set! hi (v128-f32x4-max hi (v128-shuffle-f32 hi hi 78)))
    (return (v128-extract-i32 (v128-f32x4-max hi (v128-shuffle-f32 hi hi 177)) 0))))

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
  (let* ((v f32x4 (v128-splat-f32 inv)) (sum f32x4 (v128-splat-f32 0.0)) (end i64 (+ p 128))
         (magic u8x16 (load-v128-u8 lanes 48)) (twice f32x4 (v128-splat-f32 25166080.0))
         (even u8x16 (load-v128-u8 lanes 64)) (sign u8x16 (load-v128-u8 lanes 0)))
    (while (!= 0 1)
      (let-mv ((x (ptr f32)) (d (ptr u8 mut))) (call-leaf group_at p o)
        (let* ((a f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 x 0) v))
               (b f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 x 4) v))
               (c f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 x 8) v))
               (e f32x4 (v128-fma-f32 magic (ptr-load-v128-f32 x 12) v)))
          (ptr-put-v128-u8! d 0
            (v128-u8x16-xor sign
              (v128-pack-i16->u8 (v128-u8x16-and (v128-pack-i16->u8 a b) even)
                                 (v128-u8x16-and (v128-pack-i16->u8 c e) even))))
          (set! sum (v128-f32x4-add sum (v128-f32x4-add (v128-f32x4-add a (v128-f32x4-sub b twice))
                                                        (v128-f32x4-add c (v128-f32x4-sub e twice)))))))
      (set! p (+ p 64))
      (if (= p end) (break))
      (set! o (+ o 16)))
    (return (f32->bits (f32+ (v128-reduce-add-f32 sum) 12582912.0)))))

(def- half_at ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))

;; Quantize one block of n = 32 or 256 values at x to s. Return the end of the block, or an error below 7 that leaves it
;; unwritten. An A8_32 block is a binary16 scale, one sum and the bytes; an A8_256 block is a binary32 scale, eight sums
;; and the bytes. Halfwords go out in order: the scale from v, then the sum of each group of 32. A scale that rounds to
;; zero clears inv, which makes every q and sum zero.
(def- quant_block ((x i64) (s i64) (n i64)) -> i64
  (let* ((stop i64 (+ x (shl n 2))) (peak i64 (call-leaf peak_bits x (- stop 32)))
         (v i64 (f32->bits (f32/ (bits->f32 peak) 127.0))) (inv f32 (f32/ 127.0 (bits->f32 peak)))
         (wide i64 (+ s (shr n 7))) (o i64 (+ wide (+ 2 (shr n 4)))))
    (if (>= peak 0x7F800000) (return 5))
    (if (= n 32)
      (progn
        (set! v (call-leaf half_bits v))
        (if (>= v 0x7C00) (return 6)))
      (progn
        (if (> peak 0x5F800000) (return 6))
        (if (< peak 0x17800000) (set! v 0))))
    (if (= v 0) (set! inv 0.0))
    (while (!= 0 1)
      (let-mv ((d (ptr u16 mut)) (z i64)) (call-leaf half_at s)
        (ptr-put-u16! d 0 (bit-and v 65535)))
      (set! s (+ s 2))
      (set! v (shr v 16))
      ;; Only a binary32 scale has a second half; s is never at wide for A8_32.
      (if (!= s wide)
        (progn
          (if (= x stop) (break))
          (set! v (call-leaf quant32 x inv o))
          (set! x (+ x 128))
          (set! o (+ o 32)))))
    (return o)))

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

(def- row_at ((a i64) (b i64)) -> (values (ptr u8) (ptr u8 mut)) (return (values a b)))

;; Narrow magnitudes below 65520 at p to halves at q, eight at a time. The group at byte offset last of q goes first, then
;; the groups from the start up to it; they may overlap. Rounding is that of half_bits with m = max(2^e, 2^-14), but the
;; addend is m * (8192 + E - 1) for the binary16 exponent field E, which puts the whole encoding in the low half of
;; the sum. Moving the exponent field of m down one byte into 256.0 gives 368 + E.
(def- narrow_row ((p i64) (q i64) (last i64)) -> i64
  (let* ((expo u8x16 (load-v128-u8 lanes 32)) (mag u8x16 (load-v128-u8 lanes 80)) (down u8x16 (load-v128-u8 lanes 96))
         (base u8x16 (load-v128-u8 lanes 112)) (bottom u8x16 (load-v128-u8 lanes 16)) (upper u8x16 (load-v128-u8 lanes 8))
         (sign u8x16 (load-v128-u8 lanes 0)) (odd u8x16 (load-v128-u8 lanes 128))
         (least f32x4 (v128-splat-f32 0.00006103515625)) (bias f32x4 (v128-splat-f32 7823.0)) (at i64 last) (i i64 0))
    (while (!= 0 1)
      (let-mv ((s (ptr u8)) (d (ptr u8 mut))) (call-leaf row_at (+ p (shl at 1)) (+ q at))
        (let* ((x u8x16 (ptr-load-v128-u8 s 0)) (y u8x16 (ptr-load-v128-u8 s 16))
               (a u8x16 (v128-u8x16-and x expo)) (b u8x16 (v128-u8x16-and y expo))
               (m f32x4 (v128-f32x4-max (v128-shuffle-f32 a a 228) least))
               (n f32x4 (v128-f32x4-max (v128-shuffle-f32 b b 228) least)))
          (set! a (v128-u8x16-or (v128-swizzle-u8 m down) base))
          (set! b (v128-u8x16-or (v128-swizzle-u8 n down) base))
          ;; A signed pack leaves a negative value at 0x8000 and any other below it.
          (ptr-put-v128-u8! d 0
            (v128-u8x16-or
              (v128-u8x16-or
                (v128-swizzle-u8 (v128-fma-f32 (v128-u8x16-and x mag) m
                                               (v128-f32x4-add (v128-shuffle-f32 a a 228) bias)) bottom)
                (v128-swizzle-u8 (v128-fma-f32 (v128-u8x16-and y mag) n
                                               (v128-f32x4-add (v128-shuffle-f32 b b 228) bias)) upper))
              (v128-u8x16-and (v128-swizzle-u8 (v128-pack-i32->i16 x y) odd) sign)))))
      (if (>= i last) (break))
      (set! at i)
      (set! i (+ i 16)))
    (return 0)))

;; Narrow n values to packed halves. Return 5 at the first value whose encoding is not finite, leaving it and the rest of
;; dst unwritten. The src and dst rows must not overlap. Rows of heads have at least 32 values; shorter rows and rows
;; with an error take the scalar loop.
(def ampk_wasm_store_f16_row ((src (ptr f32)) (dst (ptr u16 mut)) (n usize)) -> usize
  (let ((p i64 (ptr-addr src)) (q i64 (ptr-addr dst)) (i i64 0))
    (if (>= n 8)
      (if (< (call-leaf peak_bits p (+ p (shl (- n 8) 2))) 0x477FF000)
        (return (call-leaf narrow_row p q (shl (- n 8) 1)))))
    (while (< i n)
      (let* ((b i64 (f32->bits (ptr-load-f32 src i))) (h i64 (call-leaf half_bits (bit-and b 0x7FFFFFFF))))
        (if (>= h 0x7C00) (return 5))
        (ptr-put-u16! dst i (bit-or h (bit-and (shr b 16) 0x8000))))
      (set! i (+ i 1)))
    (return 0)))
