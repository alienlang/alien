;;; ext/ml/rt_aln/cpu/simd/simd_v512_conv.als -- AVX-512 convolution and normalization for the CPU runtime
;;;
;;; Conv1D, depthwise Conv2D, GroupNorm and BatchNorm inference in freestanding Typed Alien-S for x86-64 ELF: no heap,
;;; no libc and one undefined symbol, a weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_conv.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v512_conv.o
;;;
;;; Dispatch: a kernel takes its 16-lane f32x16 path when (cpu-has-avx512) holds. Without AVX-512, or with
;;; ALIEN_NO_AVX512=1, it runs in scalar f64. So does every depthwise Conv2D that v5c-dw-wide sends there: rows of 1 or
;;; 2 outputs, column stride 2 where the fallback costs less, and column strides from 3 on.
;;;
;;; Calling convention:
;;;   - Dimensions first, then the destination, then the sources. Tensors are dense and row-major, channels before
;;;     space. Pointers need no alignment.
;;;   - A kernel checks every argument first, even when a dimension is 0. It returns -1 before any write if a dimension
;;;     or padding is negative or above 2^30, a kernel size, stride, dilation or group count is outside [1, 2^30],
;;;     groups do not divide the channels, the kernel is longer than the padded input, a tensor has more than 2^60
;;;     elements, a required pointer is NULL, an operand runs past the end of the address space, or dst overlaps a
;;;     source in a way the kernel does not allow. It returns 0 on success. Empty work returns 0 and touches no memory.
;;;   - The norms accept dst equal to x. Any other overlap of dst with a source is an error.
;;;   - No access leaves an operand: partial vectors go through masked loads and stores.
;;;
;;; Floating-point semantics:
;;;   - Padding is input that holds 0. A tap on padding still multiplies, so an infinite or NaN weight there gives NaN.
;;;   - Convolutions add the bias first and then the taps. NaN and infinities follow IEEE arithmetic. AVX-512 adds in
;;;     f32 with one rounding per tap, so the error grows with the number of taps, relative to |bias| + sum(|weight *
;;;     input|), and a partial sum outside the f32 range becomes infinite. The fallback adds in f64 and rounds once.
;;;   - A GroupNorm group holding NaN or an infinity becomes all NaN. With eps = 0, a variance of 0 divides by zero.
;;;   - Unused lanes of a partial vector compute on zeros, and squares that could overflow are taken in f64. So the
;;;     invalid, overflow and divide-by-zero flags report only the arithmetic above, never the vector width.

;; ---- Arguments ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and counts are unsigned. A
;; range that runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v512_conv_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX-512 paths, else 0.
(def v512_conv_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Returns 1 if lo <= v <= 2^30.
(def- v5c-in ((v i64) (lo i64)) -> i64
  (return (if (and (>= v lo) (<= v 1073741824)) 1 0)))

;; Product of two element counts, or -1 if either one is negative or the product is above 2^60.
(def- v5c-mul ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return -1))
  (if (or (= a 0) (= b 0)) (return 0))
  (if (> a (/ 1152921504606846976 b)) (return -1))
  (return (* a b)))

;; Output length of a convolution over w elements with kernel k, stride s, padding p on both sides and dilation d.
;; Returns 0 for an empty input without padding, and -1 for a bad argument or a kernel longer than the padded input.
(def v512_conv_out_len ((w i64) (k i64) (s i64) (p i64) (d i64)) -> i64
  (if (or (= (call-leaf v5c-in w 0) 0) (= (call-leaf v5c-in k 1) 0) (= (call-leaf v5c-in s 1) 0)
        (= (call-leaf v5c-in p 0) 0) (= (call-leaf v5c-in d 1) 0))
    (return -1))
  (let ((room i64 (- (+ w (* p 2)) (+ (* d (- k 1)) 1))))
    (if (= (+ w p) 0) (return 0))
    (if (< room 0) (return -1))
    (return (+ (/ room s) 1))))

;; Returns 1 if n f32 values at address a end within the address space.
(def- v5c-fits ((a i64) (n i64)) -> i64
  (return (if (or (= n 0) (u>= (+ a (- (* n 4) 1)) a)) 1 0)))

;; Returns 1 if dst (dn elements) and a source of sn elements both end within the address space, even when the other one
;; is empty, and are apart. A source at address 0 is absent.
(def- v5c-apart ((d i64) (dn i64) (s i64) (sn i64)) -> i64
  (if (or (= (call-leaf v5c-fits d dn) 0) (= (call-leaf v5c-fits s sn) 0)) (return 0))
  (if (= s 0) (return 1))
  (return (- 1 (call-leaf v512_conv_check_overlap d (* dn 4) s (* sn 4)))))

;; Returns 1 if n elements at d may be written while n elements at s are read: the same range or disjoint ones.
(def- v5c-inplace ((d i64) (s i64) (n i64)) -> i64
  (if (= d s) (return (call-leaf v5c-fits d n)))
  (return (call-leaf v5c-apart d n s n)))

;; The f32 values at address a. Edge tiles use a base 32 elements before x, so that a lane left of a line has an index
;; of at least 0. The mask of every such lane is 0, and a masked lane is not accessed.
(def- v5c-ptr ((a i64)) -> (values (ptr f32) i64)
  (return (values a 0)))

;; Output pointer and the bits of the f32 weights for a tile, from the byte addresses of both. A tile that loads a
;; weight into a general register and broadcasts it from there has no false dependency between taps; a scalar f32 load
;; would merge into the last broadcast.
(def- v5c-tile ((d i64) (k i64)) -> (values (ptr f32 mut) (ptr u32))
  (return (values d k)))

;; Returns 1 if eps is finite and not negative. NaN fails both tests.
(def- v5c-eps ((eps f64)) -> i64
  (return (if (and (= (f64-ge eps 0.0) 1) (= (f64-le eps 1.7976931348623157e308) 1)) 1 0)))

;; Element i of p in f64, or v if p is NULL.
(def- v5c-opt ((p (ptr f32)) (i i64) (v f64)) -> f64
  (if (ptr-null? p) (return v))
  (return (f32->f64 (load-f32 p i))))

;; ---- Convolution tiles ----

;; Both convolutions reduce to one job: add the products of nc <= 32 lines of nt taps to output rows of ow elements.
;;   - A line is an input channel for Conv1D and a kernel row for the depthwise kernel. Lines are xcs elements apart,
;;     and bit i of `rows` is 0 if line i lies outside the image, on padding. w is the length of a line.
;;   - Conv1D writes one row per output channel, from the same input and with weights wcs apart. The depthwise kernel
;;     writes several rows of one channel, with the same weights and from input xrs elements apart. So xrs is 0 for the
;;     one, and wcs for the other.
;;   - dil and st are the tap and output steps. A job has at most 64 taps, so its input stays in L1 while all rows use
;;     it.
;; A tile covers up to 64 outputs of all rows; m counts its passes. Fifteen vectors fit in registers.

;; Adds a job to 32 outputs of 4 * m Conv1D rows. Every tap must be inside its line.
(def- v5c-full4 ((d (ptr f32 mut)) (ow i64) (x (ptr f32)) (xo i64) (xcs i64) (k (ptr u32)) (wcs i64) (nc i64) (nt i64)
                 (dil i64) (m i64)) -> i64 (attrs avx512)
  (let ((o i64 0) (ko i64 0) (w2 i64 (* wcs 2)) (w3 i64 (* wcs 3)))
    (while (> m 0)
      (let* ((o1 i64 (+ o ow)) (o2 i64 (+ o1 ow)) (o3 i64 (+ o2 ow)) (c i64 0) (l i64 xo) (p i64 ko)
             (a0 f32x16 (v512-loadu-f32 d o)) (b0 f32x16 (v512-loadu-f32 d (+ o 16)))
             (a1 f32x16 (v512-loadu-f32 d o1)) (b1 f32x16 (v512-loadu-f32 d (+ o1 16)))
             (a2 f32x16 (v512-loadu-f32 d o2)) (b2 f32x16 (v512-loadu-f32 d (+ o2 16)))
             (a3 f32x16 (v512-loadu-f32 d o3)) (b3 f32x16 (v512-loadu-f32 d (+ o3 16))))
        (while (< c nc)
          (let ((r i64 0) (q i64 l))
            (while (< r nt)
              (let ((u f32x16 (v512-loadu-f32 x q)) (v f32x16 (v512-loadu-f32 x (+ q 16))))
                (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k p)))))
                  (set! a0 (v512-fmadd-f32 h u a0))
                  (set! b0 (v512-fmadd-f32 h v b0)))
                (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p wcs))))))
                  (set! a1 (v512-fmadd-f32 h u a1))
                  (set! b1 (v512-fmadd-f32 h v b1)))
                (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p w2))))))
                  (set! a2 (v512-fmadd-f32 h u a2))
                  (set! b2 (v512-fmadd-f32 h v b2)))
                (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p w3))))))
                  (set! a3 (v512-fmadd-f32 h u a3))
                  (set! b3 (v512-fmadd-f32 h v b3))))
              (set! p (+ p 1))
              (set! q (+ q dil))
              (set! r (+ r 1))))
          (set! l (+ l xcs))
          (set! c (+ c 1)))
        (v512-storeu-f32! d o a0)
        (v512-storeu-f32! d (+ o 16) b0)
        (v512-storeu-f32! d o1 a1)
        (v512-storeu-f32! d (+ o1 16) b1)
        (v512-storeu-f32! d o2 a2)
        (v512-storeu-f32! d (+ o2 16) b2)
        (v512-storeu-f32! d o3 a3)
        (v512-storeu-f32! d (+ o3 16) b3))
      (set! o (+ o (* ow 4)))
      (set! ko (+ ko (* wcs 4)))
      (set! m (- m 1)))
    (return 0)))

;; Adds a job to 64 outputs of m rows. Every tap must be inside its line.
(def- v5c-full1 ((d (ptr f32 mut)) (ow i64) (x (ptr f32)) (xo i64) (xcs i64) (xrs i64) (k (ptr u32)) (wcs i64) (nc i64)
                 (nt i64) (dil i64) (m i64)) -> i64 (attrs avx512)
  (let ((o i64 0) (ko i64 0))
    (while (> m 0)
      (let* ((c i64 0) (l i64 xo) (p i64 ko)
             (a0 f32x16 (v512-loadu-f32 d o)) (a1 f32x16 (v512-loadu-f32 d (+ o 16)))
             (a2 f32x16 (v512-loadu-f32 d (+ o 32))) (a3 f32x16 (v512-loadu-f32 d (+ o 48))))
        (while (< c nc)
          (let ((r i64 0) (q i64 l))
            (while (< r nt)
              (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k p)))))
                (set! a0 (v512-fmadd-f32 h (v512-loadu-f32 x q) a0))
                (set! a1 (v512-fmadd-f32 h (v512-loadu-f32 x (+ q 16)) a1))
                (set! a2 (v512-fmadd-f32 h (v512-loadu-f32 x (+ q 32)) a2))
                (set! a3 (v512-fmadd-f32 h (v512-loadu-f32 x (+ q 48)) a3)))
              (set! p (+ p 1))
              (set! q (+ q dil))
              (set! r (+ r 1))))
          (set! l (+ l xcs))
          (set! c (+ c 1)))
        (v512-storeu-f32! d o a0)
        (v512-storeu-f32! d (+ o 16) a1)
        (v512-storeu-f32! d (+ o 32) a2)
        (v512-storeu-f32! d (+ o 48) a3))
      (set! o (+ o ow))
      (set! ko (+ ko wcs))
      (set! xo (+ xo xrs))
      (set! m (- m 1)))
    (return 0)))

;; Adds a job with stride 1 to the first cnt <= 32 outputs of m rows, for taps that may touch padding. xb points 32
;; elements before x, and lane 0 of tap 0 reads element q of its line. For each tap, lanes [lo, hi) read inside the
;; line. The weight is 0 in lanes from cnt on: an infinite one would raise the invalid flag there.
(def- v5c-edge1 ((d (ptr f32 mut)) (ow i64) (xb (ptr f32)) (xo i64) (xcs i64) (xrs i64) (k (ptr u32)) (wcs i64) (nc i64)
                 (nt i64) (dil i64) (rows i64) (w i64) (q i64) (cnt i64) (m i64)) -> i64 (attrs avx512)
  (let* ((kd i64 (- (shl 1 cnt) 1)) (k0 i64 (bit-and kd 65535)) (k1 i64 (shr kd 16)) (o i64 0) (ko i64 0))
    (while (> m 0)
      (let ((c i64 0) (l i64 xo) (p i64 ko) (a f32x16 (v512-maskz-loadu-f32 k0 d o))
            (b f32x16 (v512-maskz-loadu-f32 k1 d (+ o 16))))
        (while (< c nc)
          (let ((r i64 0) (e i64 q) (on i64 (bit-and (shr rows c) 1)))
            (while (< r nt)
              (let* ((lo i64 (if (< e 0) (- 0 e) 0)) (hi i64 (if (< (- w e) cnt) (- w e) cnt))
                     (ks i64 (if (or (= on 0) (>= lo hi)) 0 (shl (- (shl 1 (- hi lo)) 1) lo)))
                     (i i64 (if (= ks 0) 32 (+ (+ l e) 32)))
                     (h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k p)))) (g f32x16 h))
                (if (< cnt 32)
                  (progn
                    (set! h (v512-maskz-mov-f32 k0 h))
                    (set! g (v512-maskz-mov-f32 k1 g))))
                (set! a (v512-fmadd-f32 h (v512-maskz-loadu-f32 (bit-and ks 65535) xb i) a))
                (set! b (v512-fmadd-f32 g (v512-maskz-loadu-f32 (shr ks 16) xb (+ i 16)) b)))
              (set! p (+ p 1))
              (set! e (+ e dil))
              (set! r (+ r 1))))
          (set! l (+ l xcs))
          (set! c (+ c 1)))
        (v512-mask-storeu-f32! k0 d o a)
        (v512-mask-storeu-f32! k1 d (+ o 16) b))
      (set! o (+ o ow))
      (set! ko (+ ko wcs))
      (set! xo (+ xo xrs))
      (set! m (- m 1)))
    (return 0)))

;; v5c-edge1 for 4 * m Conv1D rows.
(def- v5c-edge4 ((d (ptr f32 mut)) (ow i64) (xb (ptr f32)) (xo i64) (xcs i64) (k (ptr u32)) (wcs i64) (nc i64) (nt i64)
                 (dil i64) (rows i64) (w i64) (q i64) (cnt i64) (m i64)) -> i64 (attrs avx512)
  (let* ((kd i64 (- (shl 1 cnt) 1)) (k0 i64 (bit-and kd 65535)) (k1 i64 (shr kd 16)) (o i64 0) (ko i64 0)
         (w2 i64 (* wcs 2)) (w3 i64 (* wcs 3)))
    (while (> m 0)
      (let* ((o1 i64 (+ o ow)) (o2 i64 (+ o1 ow)) (o3 i64 (+ o2 ow)) (c i64 0) (l i64 xo) (p i64 ko)
             (a0 f32x16 (v512-maskz-loadu-f32 k0 d o)) (b0 f32x16 (v512-maskz-loadu-f32 k1 d (+ o 16)))
             (a1 f32x16 (v512-maskz-loadu-f32 k0 d o1)) (b1 f32x16 (v512-maskz-loadu-f32 k1 d (+ o1 16)))
             (a2 f32x16 (v512-maskz-loadu-f32 k0 d o2)) (b2 f32x16 (v512-maskz-loadu-f32 k1 d (+ o2 16)))
             (a3 f32x16 (v512-maskz-loadu-f32 k0 d o3)) (b3 f32x16 (v512-maskz-loadu-f32 k1 d (+ o3 16))))
        (while (< c nc)
          (let ((r i64 0) (e i64 q) (on i64 (bit-and (shr rows c) 1)))
            (while (< r nt)
              (let* ((lo i64 (if (< e 0) (- 0 e) 0)) (hi i64 (if (< (- w e) cnt) (- w e) cnt))
                     (ks i64 (if (or (= on 0) (>= lo hi)) 0 (shl (- (shl 1 (- hi lo)) 1) lo)))
                     (i i64 (if (= ks 0) 32 (+ (+ l e) 32)))
                     (u f32x16 (v512-maskz-loadu-f32 (bit-and ks 65535) xb i))
                     (v f32x16 (v512-maskz-loadu-f32 (shr ks 16) xb (+ i 16))))
                (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k p)))) (g f32x16 h))
                  (if (< cnt 32)
                    (progn
                      (set! h (v512-maskz-mov-f32 k0 h))
                      (set! g (v512-maskz-mov-f32 k1 g))))
                  (set! a0 (v512-fmadd-f32 h u a0))
                  (set! b0 (v512-fmadd-f32 g v b0)))
                (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p wcs))))) (g f32x16 h))
                  (if (< cnt 32)
                    (progn
                      (set! h (v512-maskz-mov-f32 k0 h))
                      (set! g (v512-maskz-mov-f32 k1 g))))
                  (set! a1 (v512-fmadd-f32 h u a1))
                  (set! b1 (v512-fmadd-f32 g v b1)))
                (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p w2))))) (g f32x16 h))
                  (if (< cnt 32)
                    (progn
                      (set! h (v512-maskz-mov-f32 k0 h))
                      (set! g (v512-maskz-mov-f32 k1 g))))
                  (set! a2 (v512-fmadd-f32 h u a2))
                  (set! b2 (v512-fmadd-f32 g v b2)))
                (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ p w3))))) (g f32x16 h))
                  (if (< cnt 32)
                    (progn
                      (set! h (v512-maskz-mov-f32 k0 h))
                      (set! g (v512-maskz-mov-f32 k1 g))))
                  (set! a3 (v512-fmadd-f32 h u a3))
                  (set! b3 (v512-fmadd-f32 g v b3))))
              (set! p (+ p 1))
              (set! e (+ e dil))
              (set! r (+ r 1))))
          (set! l (+ l xcs))
          (set! c (+ c 1)))
        (v512-mask-storeu-f32! k0 d o a0)
        (v512-mask-storeu-f32! k1 d (+ o 16) b0)
        (v512-mask-storeu-f32! k0 d o1 a1)
        (v512-mask-storeu-f32! k1 d (+ o1 16) b1)
        (v512-mask-storeu-f32! k0 d o2 a2)
        (v512-mask-storeu-f32! k1 d (+ o2 16) b2)
        (v512-mask-storeu-f32! k0 d o3 a3)
        (v512-mask-storeu-f32! k1 d (+ o3 16) b3))
      (set! o (+ o (* ow 4)))
      (set! ko (+ ko (* wcs 4)))
      (set! m (- m 1)))
    (return 0)))

;; ---- Strided convolutions ----

;; v512 has no gather, so with stride above 1 the inputs of three taps at a time are first packed into three stack
;; buffers of 32 lanes, which all output channels then share. Every access to them has a constant offset, and no other
;; leaf sees a stack address: --verify-ir can then prove that no vector load reads a spilled pointer and no store
;; overwrites one.

;; Bits of four lanes that read elements e, e + st, ... of the line at b. Lanes outside [0, w) are 0.
(def- v5c-gather4 ((x (ptr f32)) (b i64) (e i64) (w i64) (st i64)) -> (values i64 i64)
  (let ((lo i64 0) (hi i64 0) (j i64 0))
    (while (< j 4)
      (if (and (>= e 0) (< e w))
        (let ((v i64 (shl (bit-and (f32->bits (load-f32 x (+ b e))) 4294967295) (* (bit-and j 1) 32))))
          (if (< j 2) (set! lo (bit-or lo v)) (set! hi (bit-or hi v)))))
      (set! e (+ e st))
      (set! j (+ j 1)))
    (return (values lo hi))))

;; Packs tap p of a job, counted along its lines, for 32 lanes; the tiles zero the ones they do not need. Stride 2 takes
;; four lanes per shuffle. Other strides, and lanes near padding, go through v5c-gather4. A line on padding is empty.
(def- v5c-pack ((sc (slice u8 mut)) (x (ptr f32)) (xo i64) (xcs i64) (nt i64) (dil i64) (st i64) (rows i64) (lw i64)
                (q i64) (p i64)) -> i64
  (let* ((s4 i64 (* st 4)) (c i64 0) (b i64 xo) (w i64 0) (e i64 0))
    ;; A job has at most 32 lines, so this is cheaper than a division.
    (while (>= p nt)
      (set! p (- p nt))
      (set! b (+ b xcs))
      (set! c (+ c 1)))
    (if (= (bit-and (shr rows c) 1) 1) (set! w lw))
    (set! e (+ q (* p dil)))
    (if (and (= st 2) (>= e 0) (<= (+ e 64) w))
      (progn
        (set! b (+ b e))
        (put-v128-f32! sc 0 (v128-shuffle-f32 (load-v128-f32 x b) (load-v128-f32 x (+ b 4)) 136))
        (put-v128-f32! sc 16 (v128-shuffle-f32 (load-v128-f32 x (+ b 8)) (load-v128-f32 x (+ b 12)) 136))
        (put-v128-f32! sc 32 (v128-shuffle-f32 (load-v128-f32 x (+ b 16)) (load-v128-f32 x (+ b 20)) 136))
        (put-v128-f32! sc 48 (v128-shuffle-f32 (load-v128-f32 x (+ b 24)) (load-v128-f32 x (+ b 28)) 136))
        (put-v128-f32! sc 64 (v128-shuffle-f32 (load-v128-f32 x (+ b 32)) (load-v128-f32 x (+ b 36)) 136))
        (put-v128-f32! sc 80 (v128-shuffle-f32 (load-v128-f32 x (+ b 40)) (load-v128-f32 x (+ b 44)) 136))
        (put-v128-f32! sc 96 (v128-shuffle-f32 (load-v128-f32 x (+ b 48)) (load-v128-f32 x (+ b 52)) 136))
        (put-v128-f32! sc 112 (v128-shuffle-f32 (load-v128-f32 x (+ b 56)) (load-v128-f32 x (+ b 60)) 136))
        (return 0)))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 0 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 0 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 0 u)
          (put-u64! sc 8 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 16 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 16 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 16 u)
          (put-u64! sc 24 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 32 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 32 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 32 u)
          (put-u64! sc 40 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 48 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 48 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 48 u)
          (put-u64! sc 56 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 64 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 64 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 64 u)
          (put-u64! sc 72 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 80 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 80 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 80 u)
          (put-u64! sc 88 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 96 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 96 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 96 u)
          (put-u64! sc 104 v))))
    (set! e (+ e s4))
    (cond
      ((and (= st 2) (>= e 0) (<= (+ e 8) w))
       (put-v128-f32! sc 112 (v128-shuffle-f32 (load-v128-f32 x (+ b e)) (load-v128-f32 x (+ (+ b e) 4)) 136)))
      ((>= e w) (put-v128-f32! sc 112 (v128-splat-f32 0.0)))
      (t
        (let-mv ((u i64) (v i64)) (call-leaf v5c-gather4 x b e w st)
          (put-u64! sc 112 u)
          (put-u64! sc 120 v))))
    (return 0)))

;; Adds np <= 3 packed taps to the first cnt <= 32 outputs of four rows. Inputs and weights are 0 in lanes from cnt on.
;; One call per four rows leaves enough registers for the buffer addresses, which --verify-ir does not let a tile spill.
(def- v5c-packed4 ((s0 (slice u8)) (s1 (slice u8)) (s2 (slice u8)) (d (ptr f32 mut)) (ow i64) (k (ptr u32)) (wcs i64)
                   (np i64) (cnt i64)) -> i64 (attrs avx512)
  (let* ((kd i64 (- (shl 1 cnt) 1)) (k0 i64 (bit-and kd 65535)) (k1 i64 (shr kd 16)) (o i64 0) (o1 i64 ow)
         (o2 i64 (+ o1 ow)) (o3 i64 (+ o2 ow)) (r i64 0) (w2 i64 (* wcs 2)) (w3 i64 (* wcs 3))
         (a0 f32x16 (v512-maskz-loadu-f32 k0 d o)) (b0 f32x16 (v512-maskz-loadu-f32 k1 d (+ o 16)))
         (a1 f32x16 (v512-maskz-loadu-f32 k0 d o1)) (b1 f32x16 (v512-maskz-loadu-f32 k1 d (+ o1 16)))
         (a2 f32x16 (v512-maskz-loadu-f32 k0 d o2)) (b2 f32x16 (v512-maskz-loadu-f32 k1 d (+ o2 16)))
         (a3 f32x16 (v512-maskz-loadu-f32 k0 d o3)) (b3 f32x16 (v512-maskz-loadu-f32 k1 d (+ o3 16))))
    (while (< r np)
      (let ((u f32x16 (v512-setzero-f32)) (v f32x16 (v512-setzero-f32)))
        (cond
          ((= r 0)
           (set! u (v512-cast-i512->f32 (v512-loadu-i512 s0 0)))
           (set! v (v512-cast-i512->f32 (v512-loadu-i512 s0 64))))
          ((= r 1)
           (set! u (v512-cast-i512->f32 (v512-loadu-i512 s1 0)))
           (set! v (v512-cast-i512->f32 (v512-loadu-i512 s1 64))))
          (t
           (set! u (v512-cast-i512->f32 (v512-loadu-i512 s2 0)))
           (set! v (v512-cast-i512->f32 (v512-loadu-i512 s2 64)))))
        (if (!= k1 65535)
          (progn
            (set! u (v512-maskz-mov-f32 k0 u))
            (set! v (v512-maskz-mov-f32 k1 v))))
        (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k r)))) (g f32x16 h))
          (if (!= k1 65535)
            (progn
              (set! h (v512-maskz-mov-f32 k0 h))
              (set! g (v512-maskz-mov-f32 k1 g))))
          (set! a0 (v512-fmadd-f32 h u a0))
          (set! b0 (v512-fmadd-f32 g v b0)))
        (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ r wcs))))) (g f32x16 h))
          (if (!= k1 65535)
            (progn
              (set! h (v512-maskz-mov-f32 k0 h))
              (set! g (v512-maskz-mov-f32 k1 g))))
          (set! a1 (v512-fmadd-f32 h u a1))
          (set! b1 (v512-fmadd-f32 g v b1)))
        (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ r w2))))) (g f32x16 h))
          (if (!= k1 65535)
            (progn
              (set! h (v512-maskz-mov-f32 k0 h))
              (set! g (v512-maskz-mov-f32 k1 g))))
          (set! a2 (v512-fmadd-f32 h u a2))
          (set! b2 (v512-fmadd-f32 g v b2)))
        (let* ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ r w3))))) (g f32x16 h))
          (if (!= k1 65535)
            (progn
              (set! h (v512-maskz-mov-f32 k0 h))
              (set! g (v512-maskz-mov-f32 k1 g))))
          (set! a3 (v512-fmadd-f32 h u a3))
          (set! b3 (v512-fmadd-f32 g v b3))))
      (set! r (+ r 1)))
    (v512-mask-storeu-f32! k0 d o a0)
    (v512-mask-storeu-f32! k1 d (+ o 16) b0)
    (v512-mask-storeu-f32! k0 d o1 a1)
    (v512-mask-storeu-f32! k1 d (+ o1 16) b1)
    (v512-mask-storeu-f32! k0 d o2 a2)
    (v512-mask-storeu-f32! k1 d (+ o2 16) b2)
    (v512-mask-storeu-f32! k0 d o3 a3)
    (v512-mask-storeu-f32! k1 d (+ o3 16) b3)
    (return 0)))

;; v5c-packed4 for m rows.
(def- v5c-packed1 ((s0 (slice u8)) (s1 (slice u8)) (s2 (slice u8)) (d (ptr f32 mut)) (ow i64) (k (ptr u32)) (wcs i64)
                   (np i64) (cnt i64) (m i64)) -> i64 (attrs avx512)
  (let* ((kd i64 (- (shl 1 cnt) 1)) (k0 i64 (bit-and kd 65535)) (k1 i64 (shr kd 16)) (o i64 0) (ko i64 0))
    (while (> m 0)
      (let ((r i64 0) (a f32x16 (v512-maskz-loadu-f32 k0 d o)) (b f32x16 (v512-maskz-loadu-f32 k1 d (+ o 16))))
        (while (< r np)
          (let ((u f32x16 (v512-setzero-f32)) (v f32x16 (v512-setzero-f32))
                (h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 k (+ ko r)))))
                (g f32x16 (v512-setzero-f32)))
            (set! g h)
            (cond
              ((= r 0)
               (set! u (v512-cast-i512->f32 (v512-loadu-i512 s0 0)))
               (set! v (v512-cast-i512->f32 (v512-loadu-i512 s0 64))))
              ((= r 1)
               (set! u (v512-cast-i512->f32 (v512-loadu-i512 s1 0)))
               (set! v (v512-cast-i512->f32 (v512-loadu-i512 s1 64))))
              (t
               (set! u (v512-cast-i512->f32 (v512-loadu-i512 s2 0)))
               (set! v (v512-cast-i512->f32 (v512-loadu-i512 s2 64)))))
            (if (!= k1 65535)
              (progn
                (set! u (v512-maskz-mov-f32 k0 u))
                (set! v (v512-maskz-mov-f32 k1 v))
                (set! h (v512-maskz-mov-f32 k0 h))
                (set! g (v512-maskz-mov-f32 k1 g))))
            (set! a (v512-fmadd-f32 h u a))
            (set! b (v512-fmadd-f32 g v b)))
          (set! r (+ r 1)))
        (v512-mask-storeu-f32! k0 d o a)
        (v512-mask-storeu-f32! k1 d (+ o 16) b))
      (set! o (+ o ow))
      (set! ko (+ ko wcs))
      (set! m (- m 1)))
    (return 0)))

;; ---- Convolution rows ----

;; Adds a job with stride 1 to all outputs of oc rows with 16 lanes. Tap 0 reads element q of its line for output 0.
;; Input line 0 starts at element xo of x, which is negative for a kernel row above the image.
(def- v5c-row-512 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (xo i64) (nc i64) (nt i64) (rows i64) (q i64) (oc i64)
                   (ow i64) (xcs i64) (wcs i64) (xrs i64) (w i64) (dil i64)) -> i64 (attrs avx512)
  (let* ((j i64 0) (lo i64 (- 0 q)) (m4 i64 (if (= xrs 0) (/ oc 4) 0)) (m1 i64 (- oc (* m4 4)))
         ;; Outputs [lo, hi) read only input elements. One tap per line runs as one line of taps, xcs apart.
         (hi i64 (if (= rows (- (shl 1 nc) 1)) (- w (+ q (* (- nt 1) dil))) -1))
         (fc i64 (if (= nt 1) 1 nc)) (fr i64 (if (= nt 1) nc nt)) (fd i64 (if (= nt 1) xcs dil)))
    (let-mv ((xb (ptr f32)) (unused i64)) (call-leaf v5c-ptr (- (ptr-addr x) (if (= w 0) 0 128)))
      (if (> hi ow) (set! hi ow))
      (while (< j ow)
        (let ((n i64 (if (< (- ow j) 32) (- ow j) 32)) (full i64 (if (and (>= j lo) (<= (+ j 32) hi)) 1 0)))
          (if (and (= m4 0) (= full 1) (<= (+ j 64) hi)) (set! n 64))
          (if (> m4 0)
            (let-mv ((dp (ptr f32 mut)) (kp (ptr u32))) (call-leaf v5c-tile (+ (ptr-addr d) (* j 4)) (ptr-addr k))
              (if (= full 1)
                (call-leaf v5c-full4 dp ow x (+ (+ xo q) j) xcs kp wcs fc fr fd m4)
                (call-leaf v5c-edge4 dp ow xb xo xcs kp wcs nc nt dil rows w (+ q j) n m4))))
          (if (> m1 0)
            (let-mv ((dp (ptr f32 mut)) (kp (ptr u32)))
                (call-leaf v5c-tile (+ (ptr-addr d) (* (+ (* (* m4 4) ow) j) 4)) (+ (ptr-addr k) (* (* m4 wcs) 16)))
              (if (= n 64)
                (call-leaf v5c-full1 dp ow x (+ (+ xo q) j) xcs xrs kp wcs fc fr fd m1)
                (call-leaf v5c-edge1 dp ow xb xo xcs xrs kp wcs nc nt dil rows w (+ q j) n m1))))
          (set! j (+ j n))))
      (return 0))))

;; v5c-row-512 for stride st above 1. Rows that read different input are packed one at a time.
(def- v5c-row-strided ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (xo i64) (nc i64) (nt i64) (rows i64) (q i64)
                       (oc i64) (ow i64) (xcs i64) (wcs i64) (xrs i64) (w i64) (dil i64) (st i64)) -> i64 (attrs avx512)
  (local-buf s0 128)
  (local-buf s1 128)
  (local-buf s2 128)
  (let* ((i i64 0) (j i64 0) (p i64 0) (total i64 (* nc nt)) (each i64 (if (= xrs 0) oc 1)) (m4 i64 (/ each 4))
         (m1 i64 (- each (* m4 4))))
    (while (< i oc)
      (let ((n i64 (if (< (- ow j) 32) (- ow j) 32)) (np i64 (if (< (- total p) 3) (- total p) 3))
            (qj i64 (+ q (* j st)))
            (da i64 (+ (ptr-addr d) (* (+ (* i ow) j) 4))) (ka i64 (+ (ptr-addr k) (* p 4))) (c i64 0))
        (call-leaf v5c-pack s0 x xo xcs nt dil st rows w qj p)
        (if (> np 1) (call-leaf v5c-pack s1 x xo xcs nt dil st rows w qj (+ p 1)))
        (if (> np 2) (call-leaf v5c-pack s2 x xo xcs nt dil st rows w qj (+ p 2)))
        (while (< c m4)
          (let-mv ((dp (ptr f32 mut)) (kp (ptr u32)))
              (call-leaf v5c-tile (+ da (* (* c ow) 16)) (+ ka (* (* c wcs) 16)))
            (call-leaf v5c-packed4 s0 s1 s2 dp ow kp wcs np n))
          (set! c (+ c 1)))
        (if (> m1 0)
          (let-mv ((dp (ptr f32 mut)) (kp (ptr u32)))
              (call-leaf v5c-tile (+ da (* (* m4 ow) 16)) (+ ka (* (* m4 wcs) 16)))
            (call-leaf v5c-packed1 s0 s1 s2 dp ow kp wcs np n m1)))
        ;; Next taps, then the next outputs, then the next row.
        (set! p (+ p np))
        (if (>= p total)
          (progn
            (set! p 0)
            (set! j (+ j n))
            (if (>= j ow)
              (progn
                (set! j 0)
                (set! i (+ i each))
                (set! xo (+ xo xrs))))))))
    (return 0)))

;; ---- Fallback ----

;; Without AVX-512 each output row runs alone. Its nl lines of nt taps read rows y, y + dy, ... of the image at x,
;; which has h rows of w elements; for Conv1D a row is an input channel. k points to the weights of the channel. All
;; taps of an output add in f64 before the one rounding, so no partial sum overflows.

;; Pointers to an image and to the weights of a channel, from the byte addresses of both.
(def- v5c-image ((x i64) (k i64)) -> (values (ptr f32) (ptr f32))
  (return (values x k)))

;; Writes 8 outputs from o. Tap 0 of output 0 reads element q of x, the lines are ls elements apart, and every tap must
;; be inside its line.
(def- v5c-out8 ((d (ptr f32 mut)) (o i64) (v f64) (x (ptr f32)) (q i64) (ls i64) (k (ptr f32)) (nl i64) (nt i64)
                (dil i64) (st i64)) -> i64
  (let ((a0 f64 v) (a1 f64 v) (a2 f64 v) (a3 f64 v) (a4 f64 v) (a5 f64 v) (a6 f64 v) (a7 f64 v) (p i64 0) (r i64 0)
        (s2 i64 (* st 2)) (s3 i64 (* st 3)) (total i64 (* nl nt)) (skip i64 (- ls (* nt dil))))
    (while (< p total)
      (let ((h f64 (f32->f64 (load-f32 k p))) (q4 i64 (+ q (* st 4))))
        (set! a0 (f64+ a0 (f64* h (f32->f64 (load-f32 x q)))))
        (set! a1 (f64+ a1 (f64* h (f32->f64 (load-f32 x (+ q st))))))
        (set! a2 (f64+ a2 (f64* h (f32->f64 (load-f32 x (+ q s2))))))
        (set! a3 (f64+ a3 (f64* h (f32->f64 (load-f32 x (+ q s3))))))
        (set! a4 (f64+ a4 (f64* h (f32->f64 (load-f32 x q4)))))
        (set! a5 (f64+ a5 (f64* h (f32->f64 (load-f32 x (+ q4 st))))))
        (set! a6 (f64+ a6 (f64* h (f32->f64 (load-f32 x (+ q4 s2))))))
        (set! a7 (f64+ a7 (f64* h (f32->f64 (load-f32 x (+ q4 s3)))))))
      (set! p (+ p 1))
      (set! r (+ r 1))
      (set! q (+ q dil))
      (if (= r nt)
        (progn
          (set! r 0)
          (set! q (+ q skip)))))
    (put-f32! d o (f64->f32 a0))
    (put-f32! d (+ o 1) (f64->f32 a1))
    (put-f32! d (+ o 2) (f64->f32 a2))
    (put-f32! d (+ o 3) (f64->f32 a3))
    (put-f32! d (+ o 4) (f64->f32 a4))
    (put-f32! d (+ o 5) (f64->f32 a5))
    (put-f32! d (+ o 6) (f64->f32 a6))
    (put-f32! d (+ o 7) (f64->f32 a7))
    (return 0)))

;; Writes output o, whose tap 0 reads element q of its line. Taps on padding multiply by 0.
(def- v5c-out1 ((d (ptr f32 mut)) (o i64) (v f64) (x (ptr f32)) (y i64) (dy i64) (h i64) (w i64) (q i64)
                (k (ptr f32)) (nl i64) (nt i64) (dil i64)) -> i64
  (let ((p i64 0))
    (while (> nl 0)
      (let ((r i64 0) (e i64 q) (on i64 (if (and (>= y 0) (< y h)) 1 0)))
        (while (< r nt)
          (let ((u f64 0.0))
            (if (and (= on 1) (>= e 0) (< e w)) (set! u (f32->f64 (load-f32 x (+ (* y w) e)))))
            (set! v (f64+ v (f64* u (f32->f64 (load-f32 k p))))))
          (set! p (+ p 1))
          (set! e (+ e dil))
          (set! r (+ r 1))))
      (set! y (+ y dy))
      (set! nl (- nl 1)))
    (put-f32! d o (f64->f32 v))
    (return 0)))

;; Writes the ow outputs from o, with bias v and pw elements of padding before each line.
(def- v5c-out-row ((d (ptr f32 mut)) (o i64) (ow i64) (v f64) (x (ptr f32)) (y i64) (dy i64) (h i64) (w i64)
                   (pw i64) (k (ptr f32)) (nl i64) (nt i64) (dil i64) (st i64)) -> i64
  (let ((j i64 0) (q i64 (- 0 pw)) (in i64 (if (and (>= y 0) (< (+ y (* (- nl 1) dy)) h)) 1 0))
        (last i64 (- w (+ (* st 7) (* (- nt 1) dil)))))
    (while (< j ow)
      (if (and (= in 1) (>= q 0) (< q last) (<= (+ j 8) ow))
        (progn
          (call-leaf v5c-out8 d (+ o j) v x (+ (* y w) q) (* dy w) k nl nt dil st)
          (set! j (+ j 8))
          (set! q (+ q (* st 8))))
        (progn
          (call-leaf v5c-out1 d (+ o j) v x y dy h w q k nl nt dil)
          (set! j (+ j 1))
          (set! q (+ q st)))))
    (return 0)))

;; ---- Convolution jobs ----

;; Runs a job of any stride.
(def- v5c-row ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (xo i64) (nc i64) (nt i64) (rows i64) (q i64) (oc i64)
               (ow i64) (xcs i64) (wcs i64) (xrs i64) (w i64) (dil i64) (st i64)) -> i64 (attrs avx512)
  (if (= st 1) (return (call-leaf v5c-row-512 d x k xo nc nt rows q oc ow xcs wcs xrs w dil)))
  (return (call-leaf v5c-row-strided d x k xo nc nt rows q oc ow xcs wcs xrs w dil st)))

;; Stores v in n elements from o.
(def- v5c-fill ((d (ptr f32 mut)) (o i64) (n i64) (v f32)) -> i64 (attrs avx512)
  (let ((i i64 0) (h f32x16 (v512-set1-f32 v)))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! d (+ o i) h)
      (set! i (+ i 16)))
    (if (< i n) (v512-mask-storeu-f32! (- (shl 1 (- n i)) 1) d (+ o i) h))
    (return 0)))

;; Lines per job for kw taps per line.
(def- v5c-lines ((kw i64)) -> i64
  (return (cond ((< kw 2) 32) ((< kw 64) (/ 64 kw)) (t 1))))

;; ---- Conv1D ----

;; Fills cg output rows from o with their bias, or with 0. c0 is the first of these channels.
(def- v5c-bias ((d (ptr f32 mut)) (b (ptr f32)) (o i64) (c0 i64) (cg i64) (ow i64)) -> i64 (attrs avx512)
  (let ((c i64 0))
    (while (< c cg)
      (let ((v f32 0.0))
        (if (not (ptr-null? b)) (set! v (load-f32 b (+ c0 c))))
        (call-leaf v5c-fill d (+ o (* c ow)) ow v))
      (set! c (+ c 1)))
    (return 0)))

;; Pointers to an output row and to weights, from the byte addresses of both.
(def- v5c-job ((d i64) (k i64)) -> (values (ptr f32 mut) (ptr f32))
  (return (values d k)))

;; Runs a checked Conv1D with ci input and cg output channels per group.
(def- v5c-conv1d ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (g i64) (ci i64) (cg i64) (kw i64)
                  (p i64) (ow i64) (w i64) (dil i64) (st i64)) -> i64 (attrs avx512)
  (let* ((i i64 0) (total i64 (* n g)) (wcs i64 (* ci kw)) (cs i64 (call-leaf v5c-lines kw)))
    (while (< i total)
      (let* ((c0 i64 (* (mod i g) cg)) (o i64 (* (* i cg) ow)) (c i64 0))
        (call-leaf v5c-bias d b o c0 cg ow)
        (while (< c ci)
          (let ((nc i64 (if (< (- ci c) cs) (- ci c) cs)) (r i64 0))
            (while (< r kw)
              (let ((nt i64 (if (< (- kw r) 64) (- kw r) 64)))
                (let-mv ((dp (ptr f32 mut)) (kp (ptr f32)))
                    (call-leaf v5c-job (+ (ptr-addr d) (* o 4)) (+ (ptr-addr k) (* (+ (+ (* c0 wcs) (* c kw)) r) 4)))
                  (call-leaf v5c-row dp x kp (* (+ (* i ci) c) w) nc nt (- (shl 1 nc) 1) (- (* r dil) p) cg ow w wcs 0 w
                             dil st))
                (set! r (+ r nt))))
            (set! c (+ c nc)))))
      (set! i (+ i 1)))
    (return 0)))

;; v5c-conv1d without AVX-512.
(def- v5c-conv1d-64 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (g i64) (ci i64) (cg i64)
                     (kw i64) (p i64) (ow i64) (w i64) (dil i64) (st i64)) -> i64
  (let ((i i64 0) (co i64 (* g cg)) (total i64 (* n (* g cg))))
    (while (< i total)
      (let ((c i64 (mod i co)))
        (let-mv ((xp (ptr f32)) (kp (ptr f32)))
            (call-leaf v5c-image (+ (ptr-addr x) (* (* (* (/ i cg) ci) w) 4)) (+ (ptr-addr k) (* (* c (* ci kw)) 4)))
          (call-leaf v5c-out-row d (* i ow) ow (call-leaf v5c-opt b c 0.0) xp 0 1 ci w p kp ci kw dil st)))
      (set! i (+ i 1)))
    (return 0)))

;; 1D cross-correlation, as in deep-learning frameworks: dst[n][o] = bias[o] + sum over c of x[n][c] * k[o][c].
;;   x    n x ci x w
;;   k    co x (ci / g) x kw
;;   dst  n x co x v512_conv_out_len(w, kw, s, p, dil)
;;   bias co elements, or NULL for none
;; Split n, or the output channels when g = 1, to run a call on several threads.
(def v512_conv1d_f32 ((n i64) (ci i64) (co i64) (w i64) (kw i64) (s i64) (p i64) (dil i64) (g i64) (dst (ptr f32 mut))
                      (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (let ((ow i64 (call-leaf v512_conv_out_len w kw s p dil)))
    (if (or (< ow 0) (= (call-leaf v5c-in n 0) 0) (= (call-leaf v5c-in ci 0) 0) (= (call-leaf v5c-in co 0) 0)
          (= (call-leaf v5c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (ptr-null? k))
      (return -1))
    (if (or (!= (mod ci g) 0) (!= (mod co g) 0)) (return -1))
    (let* ((cg i64 (/ ci g)) (dn i64 (call-leaf v5c-mul (call-leaf v5c-mul n co) ow))
           (xn i64 (call-leaf v5c-mul (call-leaf v5c-mul n ci) w))
           (wn i64 (call-leaf v5c-mul (call-leaf v5c-mul co cg) kw)))
      (if (or (< dn 0) (< xn 0) (< wn 0)) (return -1))
      (if (or (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr k) wn) 0)
            (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr bias) co) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (if (cpu-has-avx512) (return (call-leaf v5c-conv1d dst x k bias n g cg (/ co g) kw p ow w dil s)))
      (return (call-leaf v5c-conv1d-64 dst x k bias n g cg (/ co g) kw p ow w dil s)))))

;; ---- Depthwise Conv2D ----

;; Bit i of the result is 1 if image row y + i * dh exists, for the nc <= 32 kernel rows of a job.
(def- v5c-inside ((y i64) (h i64) (dh i64) (nc i64)) -> i64
  (let* ((a i64 (if (< y 0) (/ (+ (- 0 y) (- dh 1)) dh) 0)) (e i64 (if (< y h) (/ (+ (- h y) (- dh 1)) dh) 0))
         (z i64 (if (< e nc) e nc)))
    (return (if (>= a z) 0 (shl (- (shl 1 (- z a)) 1) a)))))

;; Adds all taps to m output rows of one channel, for m = 1 or rows whose taps all read image rows. xo is the first
;; element of the image, and y the image row under row 0 of the kernel for the first output row.
(def- v5c-dw-rows ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (xo i64) (y i64) (h i64) (kh i64) (kw i64) (sh i64)
                   (dh i64) (ow i64) (w i64) (pw i64) (dw i64) (st i64) (m i64)) -> i64 (attrs avx512)
  (let ((r i64 0) (cs i64 (call-leaf v5c-lines kw)))
    (while (< r kh)
      (let* ((nc i64 (if (< (- kh r) cs) (- kh r) cs)) (yr i64 (+ y (* r dh))) (j i64 0)
             (rows i64 (call-leaf v5c-inside yr h dh nc)))
        (while (< j kw)
          (let ((nt i64 (if (< (- kw j) 64) (- kw j) 64)))
            (let-mv ((kp (ptr f32)) (unused i64)) (call-leaf v5c-ptr (+ (ptr-addr k) (* (+ (* r kw) j) 4)))
              (call-leaf v5c-row d x kp (+ xo (* yr w)) nc nt rows (- (* j dw) pw) m ow (* dh w) 0 (* sh w) w dw st))
            (set! j (+ j nt))))
        (set! r (+ r nc))))
    (return 0)))

;; Runs a checked depthwise Conv2D on nc images of one channel.
(def- v5c-dw ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (nc i64) (c i64) (h i64) (w i64) (kh i64)
              (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64) (dw i64)) -> i64 (attrs avx512)
  (let ((oh i64 (call-leaf v512_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v512_conv_out_len w kw sw pw dw))
        (i i64 0) (low i64 (- (+ h ph) (* (- kh 1) dh))))
    (while (< i nc)
      (let ((y i64 0) (j i64 (mod i c)))
        (while (< y oh)
          ;; Rows whose kernel lies inside the image run up to 4 at a time, others alone. More rows would save calls
          ;; but break up the memory streams of large images.
          (let* ((o i64 (* (+ (* i oh) y) ow)) (y0 i64 (* y sh)) (rest i64 (- oh y)) (m i64 (if (< rest 4) rest 4)))
            (if (or (< y0 ph) (>= (+ y0 (* (- m 1) sh)) low)) (set! m 1))
            (call-leaf v5c-bias d b o j 1 (* m ow))
            (let-mv ((dp (ptr f32 mut)) (kp (ptr f32)))
                (call-leaf v5c-job (+ (ptr-addr d) (* o 4)) (+ (ptr-addr k) (* (* j (* kh kw)) 4)))
              (call-leaf v5c-dw-rows dp x kp (* (* i h) w) (- y0 ph) h kh kw sh dh ow w pw dw sw m))
            (set! y (+ y m)))))
      (set! i (+ i 1)))
    (return 0)))

;; v5c-dw without AVX-512.
(def- v5c-dw-64 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (nc i64) (c i64) (h i64) (w i64) (kh i64)
                 (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64) (dw i64)) -> i64
  (let ((oh i64 (call-leaf v512_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v512_conv_out_len w kw sw pw dw))
        (i i64 0))
    (while (< i nc)
      (let ((y i64 0) (j i64 (mod i c)))
        (while (< y oh)
          (let-mv ((xp (ptr f32)) (kp (ptr f32)))
              (call-leaf v5c-image (+ (ptr-addr x) (* (* (* i h) w) 4)) (+ (ptr-addr k) (* (* j (* kh kw)) 4)))
            (call-leaf v5c-out-row d (* (+ (* i oh) y) ow) ow (call-leaf v5c-opt b j 0.0) xp (- (* y sh) ph) dh h w pw
                       kp kh kw dw sw))
          (set! y (+ y 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Kernel positions along one axis of w elements whose k taps all read input elements: stride s, padding p, dilation d.
(def- v5c-whole ((w i64) (k i64) (s i64) (p i64) (d i64)) -> i64
  (let ((a i64 (/ (+ p (- s 1)) s)) (room i64 (- (+ w p) (+ (* d (- k 1)) 1))))
    (return (if (or (< room 0) (< (/ room s) a)) 0 (- (+ (/ room s) 1) a)))))

;; Returns 1 if a depthwise call with oh x ow outputs per image takes the AVX-512 path:
;;   - Column stride 1 needs no packing. Rows of 3 outputs about tie, and longer ones win.
;;   - Column stride 2 takes the path of the lower cost per image, in units of about 1 ns. The fallback pays
;;     4 * taps + 8 for 8 outputs at once, and taps + kh + 4 for each single one: the rest of a row, and outputs with a
;;     tap on padding. AVX-512 packs every tap for each block of up to 32 outputs, which costs 18 * taps. It also pays 8
;;     per output row and 16 per image. No kernel size decides alone: a 7x7 kernel loses on a small image, where most
;;     vectors are partial, and wins on a large one.
;;   - From column stride 3 on, packing costs more than it saves. AVX-512 would win there only for 1x1 kernels and
;;     for images so low that most outputs have a tap on padding. Those run the fallback too.
;; A sum that wraps, for a call too long to finish, still picks a valid path.
;;
;; Column stride 2 on one thread of a Zen 4 CPU, median of 101 alternating runs in us, AVX-512 against the fallback.
;; Images have 8 channels, and s and p are the row stride and the padding (rows x columns).
;;   - The rule takes AVX-512:
;;       32x65: 1x4 s2 p1x1 11.6 / 19.9
;;       64x64, s2 p1x1: 1x5 27.7 / 39.6, 3x3 42.7 / 64.3, 3x4 56.6 / 80.0, 4x3 56.7 / 96.0, 5x5 117 / 131,
;;                       5x6 137 / 154, 6x5 138 / 160, 6x6 165 / 190
;;       64x64, s2: 5x1 p2x0 23.5 / 33.2, 5x5 p2x2 118 / 152, 7x7 p3x3 231 / 283
;;       24x32, s1 p1x1: 3x3 32.6 / 34.6
;;   - The rule takes the fallback:
;;       64x64, s2 p1x1: 5x1 48.5 / 32.7
;;       24x32, s1 p1x1: 5x5 78.4 / 60.0, 5x6 91.9 / 73.1, 6x5 89.9 / 66.9, 6x6 107 / 81.5, 7x5 100 / 72.7,
;;                       7x7 138 / 95.2
;; Over 6,988 shapes the pick took at most 1.24 times as long as the other path for 3 taps and more, and 1.35 times for
;; 1 or 2 taps. Those two images have at most 7 rows and take less than 0.4 us each. 34 shapes lost more than 1.1 times.
(def- v5c-dw-wide ((oh i64) (ow i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64)
                   (dw i64)) -> i64
  (if (= sw 1) (return (if (>= ow 3) 1 0)))
  (if (> sw 2) (return 0))
  (let* ((taps i64 (* kh kw)) (blocks i64 (* oh (/ (+ ow 31) 32)))
         (eights i64 (* (call-leaf v5c-whole h kh sh ph dh) (/ (call-leaf v5c-whole w kw sw pw dw) 8)))
         (singles i64 (- (* oh ow) (* eights 8)))
         (narrow i64 (+ (* singles (+ (+ taps kh) 4)) (* eights (+ (* taps 4) 8))))
         (wide i64 (+ (+ (* (* blocks taps) 18) (* oh 8)) 16)))
    (return (if (>= narrow wide) 1 0))))

;; Depthwise 2D cross-correlation with one kernel per channel:
;; dst[n][c][y][x] = bias[c] + sum over kernel rows i and columns j of x[n][c][y * sh - ph + i * dh][x * sw - pw + j *
;; dw] * k[c][i][j].
;;   x    n x c x h x w
;;   k    c x kh x kw
;;   dst  n x c x v512_conv_out_len(h, kh, sh, ph, dh) x v512_conv_out_len(w, kw, sw, pw, dw)
;;   bias c elements, or NULL for none
;; Split n, or the channels when n = 1, to run a call on several threads.
(def v512_dwconv2d_f32 ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64)
                        (dw i64) (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (let ((oh i64 (call-leaf v512_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v512_conv_out_len w kw sw pw dw)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v5c-in n 0) 0) (= (call-leaf v5c-in c 0) 0) (ptr-null? dst) (ptr-null? x)
          (ptr-null? k))
      (return -1))
    (let* ((nc i64 (call-leaf v5c-mul n c)) (dn i64 (call-leaf v5c-mul (call-leaf v5c-mul nc oh) ow))
           (xn i64 (call-leaf v5c-mul (call-leaf v5c-mul nc h) w))
           (wn i64 (call-leaf v5c-mul (call-leaf v5c-mul c kh) kw)))
      (if (or (< dn 0) (< xn 0) (< wn 0)) (return -1))
      (if (or (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr k) wn) 0)
            (= (call-leaf v5c-apart (ptr-addr dst) dn (ptr-addr bias) c) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (if (= (call-leaf v5c-dw-wide oh ow h w kh kw sh sw ph pw dh dw) 1)
        (if (cpu-has-avx512) (return (call-leaf v5c-dw dst x k bias nc c h w kh kw sh sw ph pw dh dw))))
      (return (call-leaf v5c-dw-64 dst x k bias nc c h w kh kw sh sw ph pw dh dw)))))

;; ---- GroupNorm and BatchNorm ----

;; Sum of m elements from o, and 1 if the sum of |x| over every block of 1024 elements is at most 10^18. Otherwise the
;; second result is 0 and the first has no meaning. Lanes add at most 16 values in f32 before they join the f64 total.
;; They add x / 4096, as a block of values near the f32 limit must not overflow.
(def- v5c-sum ((x (ptr f32)) (o i64) (m i64)) -> (values f64 i64) (attrs avx512)
  (let ((total f64 0.0) (i i64 0) (h f32x16 (v512-set1-f32 0.000244140625)) (abs i32x16 (v512-set1-i32 2147483647)))
    (while (< i m)
      (let ((s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32)) (s2 f32x16 (v512-setzero-f32))
            (s3 f32x16 (v512-setzero-f32)) (q0 f32x16 (v512-setzero-f32)) (q1 f32x16 (v512-setzero-f32))
            (q2 f32x16 (v512-setzero-f32)) (q3 f32x16 (v512-setzero-f32))
            (e i64 (if (< (- m i) 1024) m (+ i 1024))))
        (while (<= (+ i 64) e)
          (let* ((j i64 (+ o i)) (u0 f32x16 (v512-loadu-f32 x j)) (u1 f32x16 (v512-loadu-f32 x (+ j 16)))
                 (u2 f32x16 (v512-loadu-f32 x (+ j 32))) (u3 f32x16 (v512-loadu-f32 x (+ j 48))))
            (set! s0 (v512-fmadd-f32 u0 h s0))
            (set! s1 (v512-fmadd-f32 u1 h s1))
            (set! s2 (v512-fmadd-f32 u2 h s2))
            (set! s3 (v512-fmadd-f32 u3 h s3))
            (set! q0 (v512-fmadd-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u0) abs)) h q0))
            (set! q1 (v512-fmadd-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u1) abs)) h q1))
            (set! q2 (v512-fmadd-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u2) abs)) h q2))
            (set! q3 (v512-fmadd-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u3) abs)) h q3)))
          (set! i (+ i 64)))
        (while (< i e)
          (let* ((k i64 (if (< (- e i) 16) (- (shl 1 (- e i)) 1) 65535))
                 (u f32x16 (v512-maskz-loadu-f32 k x (+ o i))))
            (set! s0 (v512-fmadd-f32 u h s0))
            (set! q0 (v512-fmadd-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u) abs)) h q0)))
          (set! i (+ i 16)))
        (set! i e)
        ;; NaN fails the test too.
        (if (= (f64-le (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 q0 q1) (v512-add-f32 q2 q3))))
                       244140625000000.0) 0)
          (return (values 0.0 0)))
        (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 s0 s1)
                                                                             (v512-add-f32 s2 s3))))))))
    (return (values (f64* total 4096.0) 1))))

;; Sums of d and d^2 for d = x - c over m elements from o, in blocks like v5c-sum. If that accepts x and c is near the
;; mean, a block has sum(|d|) < 4 * 10^18 and its squares stay below 2 * 10^37.
(def- v5c-moments ((x (ptr f32)) (o i64) (m i64) (c f32)) -> (values f64 f64) (attrs avx512)
  (let ((ts f64 0.0) (tq f64 0.0) (i i64 0) (vc f32x16 (v512-set1-f32 c)))
    (while (< i m)
      (let ((s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32)) (s2 f32x16 (v512-setzero-f32))
            (s3 f32x16 (v512-setzero-f32)) (q0 f32x16 (v512-setzero-f32)) (q1 f32x16 (v512-setzero-f32))
            (q2 f32x16 (v512-setzero-f32)) (q3 f32x16 (v512-setzero-f32))
            (e i64 (if (< (- m i) 1024) m (+ i 1024))))
        (while (<= (+ i 64) e)
          (let* ((j i64 (+ o i)) (d0 f32x16 (v512-sub-f32 (v512-loadu-f32 x j) vc))
                 (d1 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 16)) vc))
                 (d2 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 32)) vc))
                 (d3 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 48)) vc)))
            (set! s0 (v512-add-f32 s0 d0))
            (set! s1 (v512-add-f32 s1 d1))
            (set! s2 (v512-add-f32 s2 d2))
            (set! s3 (v512-add-f32 s3 d3))
            (set! q0 (v512-fmadd-f32 d0 d0 q0))
            (set! q1 (v512-fmadd-f32 d1 d1 q1))
            (set! q2 (v512-fmadd-f32 d2 d2 q2))
            (set! q3 (v512-fmadd-f32 d3 d3 q3)))
          (set! i (+ i 64)))
        (while (< i e)
          (let* ((k i64 (if (< (- e i) 16) (- (shl 1 (- e i)) 1) 65535))
                 (d f32x16 (v512-maskz-mov-f32 k (v512-sub-f32 (v512-maskz-loadu-f32 k x (+ o i)) vc))))
            (set! s0 (v512-add-f32 s0 d))
            (set! q0 (v512-fmadd-f32 d d q0)))
          (set! i (+ i 16)))
        (set! i e)
        (set! ts (f64+ ts (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 s0 s1) (v512-add-f32 s2 s3))))))
        (set! tq (f64+ tq (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 q0 q1)
                                                                       (v512-add-f32 q2 q3))))))))
    (return (values ts tq))))

;; Mean and population variance of m elements from o, in f64.
(def- v5c-stats ((x (ptr f32)) (o i64) (m i64)) -> (values f64 f64)
  (let ((s f64 0.0) (q f64 0.0) (i i64 0) (fm f64 (i64->f64 m)))
    (while (< i m)
      (set! s (f64+ s (f32->f64 (load-f32 x (+ o i)))))
      (set! i (+ i 1)))
    (set! s (f64/ s fm))
    (set! i 0)
    (while (< i m)
      (let ((d f64 (f64- (f32->f64 (load-f32 x (+ o i))) s)))
        (set! q (f64+ q (f64* d d))))
      (set! i (+ i 1)))
    (return (values s (f64/ q fm)))))

;; dst = (x - c) * a + b for m elements from o, with one rounding for the difference and one for the rest. Unused lanes
;; take 0 for the difference, as (0 - c) * a may overflow.
(def- v5c-affine ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (m i64) (c f32) (a f32) (b f32)) -> i64 (attrs avx512)
  (let ((vc f32x16 (v512-set1-f32 c)) (va f32x16 (v512-set1-f32 a)) (vb f32x16 (v512-set1-f32 b)) (i i64 0))
    (while (<= (+ i 32) m)
      (let* ((j i64 (+ o i)) (u f32x16 (v512-loadu-f32 x j)) (v f32x16 (v512-loadu-f32 x (+ j 16))))
        (v512-storeu-f32! d j (v512-fmadd-f32 (v512-sub-f32 u vc) va vb))
        (v512-storeu-f32! d (+ j 16) (v512-fmadd-f32 (v512-sub-f32 v vc) va vb)))
      (set! i (+ i 32)))
    (while (< i m)
      (let ((k i64 (if (< (- m i) 16) (- (shl 1 (- m i)) 1) 65535)) (j i64 (+ o i)))
        (v512-mask-storeu-f32! k d j
          (v512-fmadd-f32 (v512-maskz-mov-f32 k (v512-sub-f32 (v512-maskz-loadu-f32 k x j) vc)) va vb)))
      (set! i (+ i 16)))
    (return 0)))

;; Normalizes one channel of m elements from o: dst = (x - (c + off)) * r * g + b. The f32 path needs a scale that is a
;; normal f32 or 0, a center far below the f32 limit and a finite shift. NaN fails every test. Other channels run in
;; f64, where each result rounds to f32 once.
(def- v5c-channel ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (m i64) (c f64) (off f64) (r f64) (g f64) (b f64) (wide i64))
    -> i64
  (let* ((a f64 (f64* r g)) (s f64 (f64- b (f64* off a))) (aa f64 (f64-abs a)) (i i64 0) (mu f64 (f64+ c off)))
    (if (cpu-has-avx512)
      (if (and (= wide 1) (= (f64-le aa 1e38) 1) (or (= (f64-ge aa 1e-37) 1) (= (f64-eq a 0.0) 1))
            (= (f64-le (f64-abs c) 1e30) 1) (= (f64-le (f64-abs s) 1e38) 1))
        (return (call-leaf v5c-affine d x o m (f64->f32 c) (f64->f32 a) (f64->f32 s)))))
    (while (< i m)
      (put-f32! d (+ o i) (f64->f32 (f64+ (f64* (f64* (f64- (f32->f64 (load-f32 x (+ o i))) mu) r) g) b)))
      (set! i (+ i 1)))
    (return 0)))

;; GroupNorm over g groups of c / g channels with l elements each: dst = (x - mean) / sqrt(variance + eps) * gamma +
;; beta. Mean and population variance cover a whole group of one image; g = c gives InstanceNorm. x and dst are n x c x
;; l, where l is the product of the spatial sizes. gamma and beta have c elements, or are NULL for ones and zeros. eps
;; must be finite and not negative.
;;
;; The first AVX-512 pass finds a value near the mean, and the second takes both moments around it. That gives the exact
;; offset of the mean, so a large common offset in x costs no accuracy. A group goes to f64 before the second pass if
;; its squares could leave the f32 range, and after it if the variance is so small that the offset would dominate it.
(def v512_groupnorm_f32 ((n i64) (c i64) (l i64) (g i64) (dst (ptr f32 mut)) (x (ptr f32)) (gamma (ptr f32))
                         (beta (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf v5c-in n 0) 0) (= (call-leaf v5c-in c 0) 0) (= (call-leaf v5c-in l 0) 0)
        (= (call-leaf v5c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (= (call-leaf v5c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v5c-mul (call-leaf v5c-mul n c) l)) (d i64 (ptr-addr dst)))
    (if (or (!= (mod c g) 0) (< total 0)) (return -1))
    (if (or (= (call-leaf v5c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v5c-apart d total (ptr-addr gamma) c) 0) (= (call-leaf v5c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (let* ((cg i64 (/ c g)) (m i64 (* cg l)) (fm f64 (i64->f64 m)) (i i64 0) (groups i64 (* n g)))
      (while (< i groups)
        (let ((o i64 (* i m)) (ce f64 0.0) (off f64 0.0) (v f64 0.0) (wide i64 0) (j i64 0))
          (if (cpu-has-avx512)
            (progn
              (let-mv ((sx f64) (small i64)) (call-leaf v5c-sum x o m)
                (set! ce (f32->f64 (f64->f32 (f64/ sx fm))))
                (set! wide small))
              (if (= wide 1)
                (let-mv ((sd f64) (sq f64)) (call-leaf v5c-moments x o m (f64->f32 ce))
                  (set! off (f64/ sd fm))
                  (set! v (f64- (f64/ sq fm) (f64* off off)))
                  (if (or (= (f64-ge (f64+ v eps) 1e-30) 0) (= (f64-ge (f64+ v eps) (f64* off off)) 0))
                    (set! wide 0))))))
          (if (= wide 0)
            (let-mv ((mu f64) (va f64)) (call-leaf v5c-stats x o m)
              (set! ce mu)
              (set! off 0.0)
              (set! v va)))
          (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ v eps)))) (c0 i64 (* (mod i g) cg)))
            (while (< j cg)
              (call-leaf v5c-channel dst x (+ o (* j l)) l ce off r (call-leaf v5c-opt gamma (+ c0 j) 1.0)
                         (call-leaf v5c-opt beta (+ c0 j) 0.0) wide)
              (set! j (+ j 1)))))
        (set! i (+ i 1)))
      (return 0))))

;; BatchNorm inference with running statistics: dst = (x - mean) / sqrt(var + eps) * gamma + beta per channel. x and dst
;; are n x c x l, and mean, var, gamma and beta have c elements; gamma and beta may be NULL for ones and zeros. eps must
;; be finite and not negative. A channel with var + eps below 0 becomes NaN.
(def v512_batchnorm_f32 ((n i64) (c i64) (l i64) (dst (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (var (ptr f32))
                         (gamma (ptr f32)) (beta (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf v5c-in n 0) 0) (= (call-leaf v5c-in c 0) 0) (= (call-leaf v5c-in l 0) 0) (ptr-null? dst)
        (ptr-null? x) (ptr-null? mean) (ptr-null? var) (= (call-leaf v5c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v5c-mul (call-leaf v5c-mul n c) l)) (d i64 (ptr-addr dst)) (i i64 0))
    (if (< total 0) (return -1))
    (if (or (= (call-leaf v5c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v5c-apart d total (ptr-addr mean) c) 0) (= (call-leaf v5c-apart d total (ptr-addr var) c) 0)
          (= (call-leaf v5c-apart d total (ptr-addr gamma) c) 0) (= (call-leaf v5c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (while (< i (* n c))
      (let* ((j i64 (mod i c)) (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f32->f64 (load-f32 var j)) eps)))))
        (call-leaf v5c-channel dst x (* i l) l (f32->f64 (load-f32 mean j)) 0.0 r (call-leaf v5c-opt gamma j 1.0)
                   (call-leaf v5c-opt beta j 0.0) 1))
      (set! i (+ i 1)))
    (return 0)))
