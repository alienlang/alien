;;; Portable AMPK quantization and packed dot products (Sections 5.1, 5.4 and 5.5), with the C entry points
;;; that the tier record of ampk_abi_s.als names. A size_t is usize. Offsets are bytes unless noted, and a
;;; packed address is an i64 because the same block holds 16-bit scales and unaligned 64-bit payloads.

;; Quantize complete blocks only. Preserve the error order and leave the failing block untouched.

;; Typed views of packed addresses. Where the second value is an i64 it is not used.
(def- at8 ((a i64)) -> (values (ptr u8) i64) (return (values a a)))
(def- at16 ((a i64)) -> (values (ptr u16) i64) (return (values a a)))
(def- at32 ((a i64)) -> (values (ptr u32) i64) (return (values a a)))
(def- at64s ((a i64) (b i64)) -> (values (ptr u64) (ptr u64)) (return (values a b)))
(def- atf ((a i64)) -> (values (ptr f32) i64) (return (values a a)))
(def- out32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a a)))

;; Round a nonnegative finite scale to binary16, including ties at zero and the normal boundary.
(def- scale_half ((x i64)) -> i64
  (if (>= x 0x477ff000) (return 0x7c00))
  (if (< x 0x33000000) (return 0))
  (let ((v i64 (- x 0x38000000)) (shift i64 13))
    (if (< x 0x38800000)
      (progn (set! v (bit-or (bit-and x 0x7fffff) 0x800000)) (set! shift (- 126 (shr x 23)))))
    (let ((bias i64 (- (shl 1 (- shift 1)) 1)) (odd i64 (bit-and (shr v shift) 1)))
      (return (shr (+ v (+ bias odd)) shift)))))

;; Compare absolute encodings as integers, so signaling NaNs cannot reach a floating operation. Two adjacent
;; values share a word: the whole word orders the upper one.
(def- scan_amax ((x i64) (n i64)) -> i64
  (let-mv ((p (ptr u64)) (z (ptr u64))) (call-leaf at64s x x)
    (let ((hi i64 0) (lo i64 0) (i i64 0) (end i64 (bit-and (shr n 1) 255)))
      (while (< i end)
        (let* ((v i64 (bit-and (ptr-load-u64 p i) 0x7fffffff7fffffff)) (u i64 (bit-and v 0x7fffffff)))
          (if (> v hi) (set! hi v))
          (if (> u lo) (set! lo u)))
        (set! i (+ i 1)))
      (set! hi (shr hi 32))
      (return (if (> hi lo) hi lo)))))

;; |x| <= peak: even rounding both division and multiply up gives <= 127*(1+2^-23)^2 < 127.5. Adding
;; 1.5 * 2^23 + 128 rounds q to an integer in bits 0x4b400080 + q, whose low byte is q + 128 without a borrow.
;; Those bits minus 128 vanish modulo 65536, and 32 of the 128s leave 4096 in the sum.
(def- quant_group32 ((x i64) (inv f32) (dst i64)) -> i64
  (let-mv ((p (ptr f32)) (z i64)) (call-leaf atf x)
    (let-mv ((o (ptr u32 mut)) (y i64)) (call-leaf out32 dst)
      (let ((w i64 0) (sum i64 0))
        (while (< w 8)
          (let* ((i i64 (shl w 2))
                 (a i64 (f32->bits (f32+ (f32* (ptr-load-f32 p i) inv) 12583040.0)))
                 (b i64 (f32->bits (f32+ (f32* (ptr-load-f32 p (+ i 1)) inv) 12583040.0)))
                 (c i64 (f32->bits (f32+ (f32* (ptr-load-f32 p (+ i 2)) inv) 12583040.0)))
                 (d i64 (f32->bits (f32+ (f32* (ptr-load-f32 p (+ i 3)) inv) 12583040.0))))
            ;; 0x8b400000 is 0x4b400000 * 0x01010101 modulo 2^32.
            (ptr-put-u32! o w (bit-and (bit-xor (- (+ (+ a (shl b 8)) (+ (shl c 16) (shl d 24))) 0x8b400000)
                                                0x80808080) 0xffffffff))
            (set! sum (+ sum (+ (+ a b) (+ c d)))))
          (set! w (+ w 1)))
        (return (bit-and (- sum 4096) 65535))))))

;; A8_32 is nine words: a half scale with one sum, then 32 bytes. A8_256 is 69 words: a binary32 scale,
;; eight sums, then 256 bytes.
(def- quant_blocks ((x i64) (k i64) (out (ptr u32 mut)) (ne i64)) -> i64
  (let ((words i64 (if (= ne 256) 69 9)) (base i64 0) (end i64 (+ x (shl k 2))))
    (if (!= (bit-and k (- ne 1)) 0) (return 1))
    (while (!= x end)
      (let* ((peak i64 (call-leaf scan_amax x ne)) (scale i64 0) (g i64 0) (dst i64 (+ (ptr-addr out) (shl base 2))))
        (if (>= peak 0x7f800000) (return 5))
        (let ((step f32 (f32/ (bits->f32 peak) 127.0)))
          (if (= ne 256)
            (progn
              (if (> peak 0x5f800000) (return 6))
              (if (>= peak 0x17800000) (set! scale (f32->bits step))))
            (progn
              (set! scale (call-leaf scale_half (f32->bits step)))
              (if (= scale 0x7c00) (return 6)))))
        (if (= scale 0)
          (while (< g words)
            (ptr-put-u32! out (+ base g) 0)
            (set! g (+ g 1)))
          (let ((inv f32 (f32/ 127.0 (bits->f32 peak))))
            (if (= ne 256)
              (progn
                (ptr-put-u32! out base (bit-and scale 0xffffffff))
                (while (< g 4)
                  (let* ((h i64 (shl g 8)) (b i64 (+ dst (+ 20 (shl g 6))))
                         (lo i64 (call-leaf quant_group32 (+ x h) inv b))
                         (hi i64 (call-leaf quant_group32 (+ x (+ h 128)) inv (+ b 32))))
                    (ptr-put-u32! out (+ base (+ 1 g)) (bit-or lo (shl hi 16))))
                  (set! g (+ g 1))))
              (ptr-put-u32! out base
                (bit-or (bit-and scale 65535) (shl (call-leaf quant_group32 x inv (+ dst 4)) 16)))))))
      (set! x (+ x (shl ne 2)))
      (set! base (+ base words)))
    (return 0)))

(def ampk_quant_a8_32_scalar ((x (ptr f32)) (k usize) (out (ptr u32 mut))) -> usize
  (return (call-leaf quant_blocks (ptr-addr x) k out 32)))
(def ampk_quant_a8_256_scalar ((x (ptr f32)) (k usize) (out (ptr u32 mut))) -> usize
  (return (call-leaf quant_blocks (ptr-addr x) k out 256)))

;; Binary16 decoding and the three Q8_0 and Q4_0 layouts.

(struct-layout Activation (address c-ptr))
;; Entry i of the caller's activation pointer array.
(def- activation ((a (ptr u64)) (i i64)) -> i64
  (if (= (sizeof Activation) 8) (return (ptr-load-u64 a i)))
  (let-mv ((p (ptr u32)) (z i64)) (call-leaf at32 (ptr-addr a))
    (return (ptr-load-u32 p i))))

;; One binary16 encoding widened exactly for the scalar kernels and C callers alike, with integer
;; arithmetic alone, so the kernels keep agreeing with the other tiers outside the contract
;; environment too. Preserve both zero signs and NaN payloads, and shift the leading subnormal bit
;; into bit ten. Alien-S has no u16 parameter, so the encoding arrives as u32 and the masks drop
;; anything above it.
(def ampk_f16_to_f32 ((h u32)) -> f32
  (let* ((sign i64 (shl (bit-and h 0x8000) 16)) (ax i64 (bit-and h 0x7fff))
         (v i64 (+ ax 0x1c000)))
    (cond
      ((u< (- ax 1024) 0x7800) (return (bits->f32 (bit-or sign (shl v 13)))))
      ((= ax 0) (set! v 0))
      ((< ax 1024)
       (let ((s i64 (- (clz ax) 53)))
         (set! v (+ (shl (- 112 s) 10) (shl ax s)))))
      (t (set! v (+ 0x3fc00 (bit-and ax 1023)))))
    (return (bits->f32 (bit-or sign (shl v 13))))))

;; The binary16 at a packed address.
(def- half_at ((a i64)) -> f32
  (let-mv ((p (ptr u16)) (z i64)) (call-leaf at16 a)
    (return (call-leaf ampk_f16_to_f32 (ptr-load-u16 p 0)))))

;; Every dot multiplies even and odd bytes separately as four base-65536 digits. Reversing a puts matching
;; products at bit 48. The next digit has at most 6 cross terms per eight lanes, and adding half a digit (bit 47)
;; removes their signed carry before extracting the result.

;; Weight digits stay unsigned over the 32 lanes. Subtracting their bias of 8 afterwards, as 8 * tot with tot's top
;; digit the sum of the activations, leaves digits of [-8,7]. The products then sum to [-32512,32768], which fits
;; unsigned after adding 32512, and the cross terms stay below 24 * 8 * 128 < 32768.

;; 32 signed bytes of a row whose eight-byte chunks are step words apart, split as 16 * high + low - 128.
;; The activations are contiguous.
(def- block8 ((w i64) (a i64) (step i64)) -> i64
  (let-mv ((p (ptr u64)) (q (ptr u64))) (call-leaf at64s w a)
    (let ((j i64 0) (lo i64 0) (hi i64 0) (tot i64 0) (m i64 0x000f000f000f000f))
      (while (< j 4)
        (let* ((x i64 (bit-xor (ptr-load-u64 p (* j step)) 0x8080808080808080))
               (y i64 (bit-xor (bswap64 (ptr-load-u64 q j)) 0x8080808080808080))
               (ae i64 (- (bit-and (shr y 8) 0x00ff00ff00ff00ff) 0x0080008000800080))
               (ao i64 (- (bit-and y 0x00ff00ff00ff00ff) 0x0080008000800080)))
          (set! lo (+ lo (+ (* (bit-and x m) ae) (* (bit-and (shr x 8) m) ao))))
          (set! hi (+ hi (+ (* (bit-and (shr x 4) m) ae) (* (bit-and (shr x 12) m) ao))))
          (set! tot (+ tot (+ ae ao))))
        (set! j (+ j 1)))
      (set! tot (* tot 0x0001000100010001))
      (set! lo (shr (+ (- lo (shl tot 3)) 0x7f00800000000000) 48))
      (set! hi (shr (+ (- hi (shl tot 3)) 0x7f00800000000000) 48))
      ;; 812800 = 32512 * (1 + 16 + 8).
      (return (- (+ lo (+ (shl hi 4) (shl (shr (+ tot 0x7f00800000000000) 48) 3))) 812800)))))

;; 32 nibbles, 8 + weight after the mask. The two halves of the activations pair with the low and high nibbles.
(def- block4 ((w i64) (a i64) (step i64) (mask i64)) -> i64
  (let-mv ((p (ptr u64)) (q (ptr u64))) (call-leaf at64s w a)
    (let ((j i64 0) (sum i64 0) (tot i64 0) (m i64 0x000f000f000f000f))
      (while (< j 4)
        (let* ((x i64 (shr (bit-xor (ptr-load-u64 p (* (bit-and j 1) step)) mask) (shl (bit-and j 2) 1)))
               (y i64 (bit-xor (bswap64 (ptr-load-u64 q j)) 0x8080808080808080))
               (ae i64 (- (bit-and (shr y 8) 0x00ff00ff00ff00ff) 0x0080008000800080))
               (ao i64 (- (bit-and y 0x00ff00ff00ff00ff) 0x0080008000800080)))
          (set! sum (+ sum (+ (* (bit-and x m) ae) (* (bit-and (shr x 8) m) ao))))
          (set! tot (+ tot (+ ae ao))))
        (set! j (+ j 1)))
      (return (- (shr (+ (- sum (* tot 0x0008000800080008)) 0x7f00800000000000) 48) 32512)))))

;; Sums of even and odd blocks stay separate. The last block's sum is in odd, so put the even blocks first.
(def- join ((even f32) (odd f32) (n i64)) -> f32
  (return (if (= (bit-and n 1) 0) (f32+ even odd) (f32+ odd even))))

;; L0: n blocks of one row, each with its scale inline.
(def- inline_dot ((w i64) (a i64) (n i64) (q4 i64)) -> f32
  (let ((even f32 0.0) (odd f32 0.0) (i i64 0))
    (while (< i n)
      (let* ((sum i64 (if (= q4 0) (call-leaf block8 (+ w 2) (+ a 4) 1) (call-leaf block4 (+ w 2) (+ a 4) 1 0)))
             (v f32 (f32* (i64->f32 sum) (f32* (call-leaf half_at w) (call-leaf half_at a)))) (t0 f32 even))
        (set! even odd)
        (set! odd (f32+ t0 v)))
      (set! w (+ w (if (= q4 0) 34 18)))
      (set! a (+ a 36))
      (set! i (+ i 1)))
    (return (call-leaf join even odd n))))

;; Row r of L1 (nr = 4) or L2 (nr = 8, striped in eight-byte chunks), with the scales at sc.
(def- row_dot ((w i64) (sc i64) (a i64) (n i64) (q4 i64) (nr i64) (r i64)) -> f32
  (let* ((width i64 (if (= q4 0) 32 16)) (stride i64 (* nr width)) (step i64 (if (= nr 8) 8 1))
         (even f32 0.0) (odd f32 0.0) (i i64 0))
    (set! w (+ w (* r (if (= nr 8) 8 width))))
    (set! sc (+ sc (* 2 r)))
    (while (< i n)
      (let* ((sum i64 (if (= q4 0) (call-leaf block8 w (+ a 4) step)
                        (call-leaf block4 w (+ a 4) step 0x8888888888888888)))
             (v f32 (f32* (i64->f32 sum) (f32* (call-leaf half_at sc) (call-leaf half_at a)))) (t0 f32 even))
        (set! even odd)
        (set! odd (f32+ t0 v)))
      (set! w (+ w stride))
      (set! sc (+ sc (* 2 nr)))
      (set! a (+ a 36))
      (set! i (+ i 1)))
    (return (call-leaf join even odd n))))

(def ampk_dot_q8_0_a8_32_scalar ((w (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf inline_dot (ptr-addr w) (ptr-addr a) n 0)))
(def ampk_dot_q4_0_a8_32_scalar ((w (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf inline_dot (ptr-addr w) (ptr-addr a) n 1)))

;; m tokens of L1 (nr = 4) or L2 (nr = 8). The activation pointers are not read when n is zero.
(def- scalar_rows ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))
                   (q4 usize) (nr usize) (direct usize)) -> usize
  (let ((i i64 0) (o i64 0))
    (while (u< i m)
      (let ((act i64 (if (= n 0) 0 (if (= direct 1) (ptr-addr a) (call-leaf activation a i)))) (r i64 0))
        (while (< r nr)
          (ptr-put-f32! out (+ o r) (call-leaf row_dot (ptr-addr w) (ptr-addr sc) act n q4 nr r))
          (set! r (+ r 1))))
      (set! i (+ i 1))
      (set! o (+ o nr)))
    (return 0)))

;; K blocks have separate header and payload addresses and strides for split rows and multi-token calls.

;; Eight 6-bit weights with bias 32: [-32512,32768] fits unsigned after adding 32512.
(def- dot6 ((w i64) (a i64)) -> i64
  (let* ((m i64 0x00ff00ff00ff00ff) (b i64 0x0080008000800080) (bias i64 0x0020002000200020)
         (y i64 (bit-xor (bswap64 a) 0x8080808080808080))
         (p i64 (* (- (bit-and w m) bias) (- (bit-and (shr y 8) m) b)))
         (q i64 (* (- (bit-and (shr w 8) m) bias) (- (bit-and y m) b))))
    (return (- (shr (+ (+ p q) 0x7f00800000000000) 48) 32512))))

;; 32 unsigned nibbles at one shift. Remove a bias of 8 as above, then add it back.
(def- group4 ((w i64) (a i64) (shift i64)) -> i64
  (let-mv ((p (ptr u64)) (q (ptr u64))) (call-leaf at64s w a)
    (let ((j i64 0) (sum i64 0) (tot i64 0) (m i64 0x000f000f000f000f))
      (while (< j 4)
        (let* ((x i64 (shr (ptr-load-u64 p j) shift))
               (y i64 (bit-xor (bswap64 (ptr-load-u64 q j)) 0x8080808080808080))
               (ae i64 (- (bit-and (shr y 8) 0x00ff00ff00ff00ff) 0x0080008000800080))
               (ao i64 (- (bit-and y 0x00ff00ff00ff00ff) 0x0080008000800080)))
          (set! sum (+ sum (+ (* (bit-and x m) ae) (* (bit-and (shr x 8) m) ao))))
          (set! tot (+ tot (+ ae ao))))
        (set! j (+ j 1)))
      (set! tot (* tot 0x0001000100010001))
      ;; 292608 = 32512 * (1 + 8).
      (return (- (+ (shr (+ (- sum (shl tot 3)) 0x7f00800000000000) 48)
                    (shl (shr (+ tot 0x7f00800000000000) 48) 3)) 292608)))))

;; Decode the eight 6-bit scale/min pairs from twelve bytes. The upper four pairs share
;; nibbles and borrow two high bits each from the corresponding lower pair.
(def- dot_q4_k ((h i64) (q i64) (a i64)) -> f32
  (let ((ss i64 0) (sm i64 0) (g i64 0))
    (let-mv ((hb (ptr u8)) (z0 i64)) (call-leaf at8 h)
      (let-mv ((aw (ptr u16)) (z1 i64)) (call-leaf at16 a)
        (while (< g 8)
          (let* ((u i64 (ptr-load-u8 hb (+ g 4))) (v i64 (ptr-load-u8 hb (+ g 8)))
                 (sc i64 (bit-and u 63)) (mn i64 (bit-and v 63)))
            (if (>= g 4)
              (progn
                (set! sc (bit-or (bit-and v 15) (shl (shr (ptr-load-u8 hb g) 6) 4)))
                (set! mn (bit-or (shr v 4) (shl (shr u 6) 4)))))
            (set! ss (+ ss (* sc (call-leaf group4 (+ q (shl (shr g 1) 5)) (+ a (+ 20 (shl g 5)))
                                            (shl (bit-and g 1) 2)))))
            (set! sm (+ sm (* mn (- (bit-xor (ptr-load-u16 aw (+ g 2)) 32768) 32768)))))
          (set! g (+ g 1)))
        (let-mv ((as (ptr u32)) (z4 i64)) (call-leaf at32 a)
          (let ((dw f32 (call-leaf half_at h)) (dm f32 (call-leaf half_at (+ h 2)))
                (da f32 (bits->f32 (ptr-load-u32 as 0))))
            (return (f32- (f32* (i64->f32 ss) (f32* dw da)) (f32* (i64->f32 sm) (f32* dm da))))))))))

;; Walk 16-element scale groups in activation order. Each half packs four 32-lane groups
;; into two low-nibble arrays and one shared high-pair array.
(def- dot_q6_k ((h i64) (q i64) (a i64)) -> f32
  (let ((ss i64 0) (g i64 0))
    (let-mv ((hb (ptr u8)) (z0 i64)) (call-leaf at8 h)
      (let-mv ((qd (ptr u64)) (ad (ptr u64))) (call-leaf at64s q (+ a 20))
        (while (< g 16)
          ;; Offsets count 64-bit words.
          (let* ((half i64 (shr g 3)) (lane i64 (shl (bit-and g 1) 1)) (pair i64 (bit-and g 6))
                 (lo i64 (+ (shl half 3) (+ lane (shl (bit-and g 2) 1))))
                 (high i64 (+ 16 (+ (shl half 2) lane))) (shift i64 (bit-and g 4))
                 (ai i64 (shl g 1)) (sum i64 0) (j i64 0))
            (while (< j 2)
              (let* ((l i64 (bit-and (shr (ptr-load-u64 qd (+ lo j)) shift) 0x0f0f0f0f0f0f0f0f))
                     (u i64 (bit-and (shr (ptr-load-u64 qd (+ high j)) pair) 0x0303030303030303))
                     (w i64 (bit-or l (shl u 4))))
                (set! sum (+ sum (call-leaf dot6 w (ptr-load-u64 ad (+ ai j))))))
              (set! j (+ j 1)))
            (set! ss (+ ss (* (sar (shl (ptr-load-u8 hb g) 56) 56) sum))))
          (set! g (+ g 1)))
        (let-mv ((as (ptr u32)) (z3 i64)) (call-leaf at32 a)
          (return (f32* (i64->f32 ss) (f32* (call-leaf half_at (+ h 16)) (bits->f32 (ptr-load-u32 as 0))))))))))

;; L0, L3 and each token of MT reduce even and odd superblocks separately.
(def- k_dot ((h i64) (hs i64) (q i64) (qs i64) (a i64) (n i64) (six i64)) -> f32
  (let ((even f32 0.0) (odd f32 0.0) (i i64 0))
    (while (< i n)
      (let ((v f32 (if (= six 0) (call-leaf dot_q4_k h q a) (call-leaf dot_q6_k h q a))) (t0 f32 even))
        (set! even odd)
        (set! odd (f32+ t0 v)))
      (set! h (+ h hs))
      (set! q (+ q qs))
      (set! a (+ a 276))
      (set! i (+ i 1)))
    (return (call-leaf join even odd n))))

;; Q4_K is a 16-byte header, then 128 payload bytes. Q6_K is 192 payload bytes, then an 18-byte header.
(def ampk_dot_q4_k_a8_256_scalar ((w (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf k_dot (ptr-addr w) 144 (+ (ptr-addr w) 16) 144 (ptr-addr a) n 0)))
(def ampk_dot_q6_k_a8_256_scalar ((w (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf k_dot (+ (ptr-addr w) 192) 210 (ptr-addr w) 210 (ptr-addr a) n 1)))
(def ampk_dot_q4_k_l3_a8_256_scalar ((q (ptr u8)) (h (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf k_dot (ptr-addr h) 16 (ptr-addr q) 128 (ptr-addr a) n 0)))
(def ampk_dot_q6_k_l3_a8_256_scalar ((q (ptr u8)) (h (ptr u8)) (a (ptr u8)) (n usize)) -> f32
  (return (call-leaf k_dot (ptr-addr h) 18 (ptr-addr q) 192 (ptr-addr a) n 1)))

(def- scalar_k_mt ((h (ptr u8)) (hs usize) (q (ptr u8)) (qs usize) (a (ptr u64)) (m usize) (n usize)
                       (out (ptr f32 mut)) (six usize)) -> usize
  (let ((i i64 0))
    (while (u< i m)
      (ptr-put-f32! out i (call-leaf k_dot (ptr-addr h) hs (ptr-addr q) qs
                                     (if (= n 0) 0 (call-leaf activation a i)) n six))
      (set! i (+ i 1)))
    (return 0)))

;; Process eight products per iteration and retain the scalar tier's pairwise reduction order.

;; C entry point ampk_dot_f32_scalar: exact 0-ULP 8-partial pairwise dot product, with a scalar tail.
(def ampk_dot_f32_scalar ((x (ptr f32)) (y (ptr f32)) (n usize)) -> f32
  (if (u> n 268435456) (return 0.0))
  (let ((e i64 0)
        (lo v128 (v128-splat-f32 0.0))
        (hi v128 (v128-splat-f32 0.0)))
    (while (<= (+ e 8) n)
      (let ((i i64 (bit-and e 268435455)))
        (set! lo (v128-f32x4-add lo (v128-f32x4-mul (load-v128 x i) (load-v128 y i))))
        (set! hi (v128-f32x4-add hi (v128-f32x4-mul (load-v128 x (+ i 4)) (load-v128 y (+ i 4))))))
      (set! e (+ e 8)))
    (let ((p0 f32 (v128-f32x4-extract lo 0))
          (p1 f32 (v128-f32x4-extract lo 1))
          (p2 f32 (v128-f32x4-extract lo 2))
          (p3 f32 (v128-f32x4-extract lo 3))
          (p4 f32 (v128-f32x4-extract hi 0))
          (p5 f32 (v128-f32x4-extract hi 1))
          (p6 f32 (v128-f32x4-extract hi 2))
          (p7 f32 (v128-f32x4-extract hi 3)))
      (while (< e n)
        (let* ((k i64 (bit-and e 268435455))
               (m i64 (bit-and e 7))
               (t0 f32 (f32* (ptr-load-f32 x k) (ptr-load-f32 y k))))
          (cond
            ((= m 0) (set! p0 (f32+ p0 t0)))
            ((= m 1) (set! p1 (f32+ p1 t0)))
            ((= m 2) (set! p2 (f32+ p2 t0)))
            ((= m 3) (set! p3 (f32+ p3 t0)))
            ((= m 4) (set! p4 (f32+ p4 t0)))
            ((= m 5) (set! p5 (f32+ p5 t0)))
            (t (set! p6 (f32+ p6 t0)))))
        (set! e (+ e 1)))
      (return (f32+ (f32+ (f32+ p0 p1) (f32+ p2 p3)) (f32+ (f32+ p4 p5) (f32+ p6 p7)))))))

(def ampk_dot_q8_0_l1_a8_32_scalar ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a 1 n out 0 4 1)))

(def ampk_dot_q8_0_l1_mt_a8_32_scalar
    ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a m n out 0 4 0)))

(def ampk_dot_q8_0_l2_a8_32_scalar
    ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a m n out 0 8 0)))

(def ampk_dot_q4_k_mt_a8_256_scalar
    ((h (ptr u8)) (hs usize) (q (ptr u8)) (qs usize) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_k_mt h hs q qs a m n out 0)))

(def ampk_dot_q4_0_l1_a8_32_scalar ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a 1 n out 1 4 1)))

(def ampk_dot_q4_0_l1_mt_a8_32_scalar
    ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a m n out 1 4 0)))

(def ampk_dot_q4_0_l2_a8_32_scalar
    ((w (ptr u8)) (sc (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_rows w sc a m n out 1 8 0)))

(def ampk_dot_q6_k_mt_a8_256_scalar
    ((h (ptr u8)) (hs usize) (q (ptr u8)) (qs usize) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf scalar_k_mt h hs q qs a m n out 1)))

;; Zero the outputs of an empty reduction, for every tier. n counts floats at the native width. If n is 0, out may be null.
(def ampk_zero_f32 ((out (ptr f32 mut)) (n usize)) -> void
  (let ((i usize 0))
    (while (u< i n)
      (ptr-put-f32! out i 0.0)
      (set! i (+ i 1))))
  (return))
