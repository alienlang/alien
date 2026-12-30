;;; Freestanding 8-lane AVX2+FMA3 SoA 3D geometry kernels, the v256 twin of simd_v512_geom3d.als.
;;; Build with --allow-fp-simd --verify-ir --out-obj on x86-64-linux or x86-64-none.
;;; Vector constants are bound before each loop, which keeps the object reproducible: the compiler can move
;;; constants out of a loop in a different order from one run to the next.
;;;
;;; ABI. Each compute export returns 0 on success, empty work included, and -1 before any write
;;; when an argument is rejected:
;;;   v256_geom3d_cdist3d_f32(n, m, frame, frame_bytes)
;;;   v256_geom3d_transform4x4_f32(n, mode, frame, frame_bytes)
;;;   v256_geom3d_quat_rot_f32(n, frame, frame_bytes)
;;;   v256_geom3d_ray_aabb_f32(n, mode, frame, frame_bytes)
;;; A frame slot is two little-endian u64 words: an f32 pointer and its declared element length.
;;;   cdist:      dst, ax, ay, az, bx, by, bz. dst is row-major n*m.
;;;   transform:  ox, oy, oz, x, y, z, row-major matrix[16]. Mode 0 is affine, mode 1 divides by w.
;;;   quaternion: ox, oy, oz, x, y, z, qx, qy, qz, qw. A zero quaternion is the identity.
;;;   ray:        dst, ox, oy, oz, dx, dy, dz, lx, ly, lz, hx, hy, hz. Mode 0 is n rays against one
;;;               box, mode 1 is one ray against n boxes. A hit is its entry t >= 0, a miss is -1.
;;;
;;; Validation runs before the empty return, so it also covers n = 0 and m = 0:
;;;   - n and m are in [0, 2^30], and every slot declares at least the elements the call uses.
;;;   - Every pointer is non-null, even with length 0. A length is at most 2^61 - 1 elements, and a
;;;     span that ends at or past 2^64 is rejected.
;;;   - The full declared span of each output is disjoint from every other declared span and from the
;;;     frame. Inputs may overlap each other. No pointer needs any alignment.
;;;
;;; Dispatch. Call v256_geom3d_init(off) once before any kernel, with off nonzero to force the scalar
;;; arm. The host maps any non-empty ALIEN_NO_AVX2 to off = 1, and bare metal passes 0. Until then every
;;; call is scalar. The wide arm needs AVX2, FMA3, F16C and OS-enabled YMM state, and at least 8
;;; elements on the vector axis (m for cdist, n otherwise).
;;; The last block of a wide call is moved back to end at the last element, so it can recompute up to
;;; 7 earlier ones. No access leaves a declared span.
;;;
;;; Numerics. FTZ and DAZ must be off and rounding must be to nearest even. The scalar arm evaluates in
;;; f64 and rounds once. The wide arm evaluates in f32 and hands a block to the scalar arm when one of its
;;; lanes is outside the ranges below. Results stay accurate there, at scalar speed for long calls:
;;; back-to-back rejections widen the scalar span from 8 to at most 512 elements before the next wide
;;; attempt. A short call pays for its few attempts: one row of 15 can take about twice scalar time.
;;; After the first rejection, cdist looks for tiny differences before it squares them, because subnormal
;;; squares are slow. With 8 targets per row and tiny differences only, that leaves about 1.3 times scalar time.
;;;   - cdist: coordinates up to 2^60, squared distance 0 or at least 2^-100. Relative error is at most
;;;     2^-22.
;;;   - transform: points and matrix entries up to 2^40, |w| at least 2^-40, and 2^-20 of a row's largest
;;;     term T at most max(|row|, |w|), where w is 1 in mode 0. Error is at most
;;;     2^-20 * |result| + min(2^-22, 2^-42 * T / |w|) + 2^-147 / |w|. The scalar arm is subject to
;;;     cancellation too. With Tw the largest term of the w row and e = 2^-50 * Tw, its error before the final
;;;     rounding is at most (2^-50 * T + |result| * e) / (|w| - e). If |w| is not above e, no digit is certain.
;;;   - quaternion: points that are 0 or have max norm in [2^-50, 2^50], any finite quaternion. Error is
;;;     at most 2^-20 times the max norm of the point, not of the result component.
;;;   - ray: |o|, |d| and box bounds up to 2^50, |d| 0 or at least 2^-50, low corners at most the high
;;;     ones, and an entry and exit that differ by more than 1e-6 of the larger one. Relative error of a
;;;     hit is at most 2^-21, and hits and misses match f64.
;;; Subnormal results add at most 2^-149. The two arms can differ within these bounds, and so can one
;;; element in calls of different lengths, so nearly equal distances may swap order.
;;; A result beyond FLT_MAX is an infinity made from bits. Finite inputs never raise FE_INVALID,
;;; FE_DIVBYZERO or FE_OVERFLOW. FE_INEXACT and FE_UNDERFLOW can be raised.
;;; w = 0 gives (0, 0, 0). Inputs should be finite: a block with a NaN or an infinity takes the scalar
;;; arm, where it follows f64 arithmetic and can raise FE_INVALID. No address depends on element values.

;; Set the private dispatch word once at startup. A nonzero off keeps every kernel scalar.
(def v256_geom3d_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; 1 when kernels take the AVX2 arm, else 0.
(def v256_geom3d_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Recover a read-only f32 pointer from a checked descriptor address.
(def- vg3-read-ptr ((p i64)) -> (values (ptr f32) i64)
  (return (values p 0)))

;; Recover a writable f32 pointer from a checked descriptor address.
(def- vg3-write-ptr ((p i64)) -> (values (ptr f32 mut) i64)
  (return (values p 0)))

;; Recover a raw float-bit pointer for integer broadcasts and range checks.
(def- vg3-u32-ptr ((p i64)) -> (values (ptr u32) i64)
  (return (values p 0)))

;; A slot's pointer.
(def- vg3-at ((f (ptr u64)) (slot i64)) -> i64
  (return (ptr-load-u64 f (* slot 2))))

;; Round to f32, producing infinities from bits so that an unrepresentable result raises no overflow.
(def- vg3-round ((x f64)) -> f32
  (if (= (f64-gt x 3.4028234663852886e38) 1) (return (bits->f32 0x7f800000)))
  (if (= (f64-lt x -3.4028234663852886e38) 1) (return (bits->f32 0xff800000)))
  (return (f64->f32 x)))

;; 1 for a null pointer or a span of up to 2^63 - 1 bytes that ends at or past 2^64.
(def- vg3-bad-bytes ((p i64) (bytes i64)) -> i64
  (if (or (= p 0) (u< (+ p bytes) p)) (return 1))
  (return 0))

;; Validate the frame, every declared span, and each output against the frame and all other slots.
(def- vg3-check ((f (ptr u64)) (flen i64) (slots i64) (outputs i64)) -> i64
  (let ((fa i64 (ptr-addr f)) (i i64 0))
    (if (or (< flen (* slots 16)) (= (call-leaf vg3-bad-bytes fa flen) 1)) (return -1))
    (while (< i slots)
      (let ((p i64 (ptr-load-u64 f (* i 2))) (n i64 (ptr-load-u64 f (+ (* i 2) 1))))
        ;; Bound the element count before scaling it, so that the byte count cannot wrap.
        (if (or (u> n 2305843009213693951) (= (call-leaf vg3-bad-bytes p (* n 4)) 1)) (return -1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i outputs)
      (let* ((a i64 (ptr-load-u64 f (* i 2))) (al i64 (* 4 (ptr-load-u64 f (+ (* i 2) 1))))
             (end i64 (+ a al)) (j i64 0))
        ;; Half-open byte intervals overlap only when both are nonempty. The frame is never empty.
        (if (> al 0)
          (progn
            (if (and (u< a (+ fa flen)) (u< fa end)) (return -1))
            (while (< j slots)
              (let ((b i64 (ptr-load-u64 f (* j 2))) (bl i64 (* 4 (ptr-load-u64 f (+ (* j 2) 1)))))
                (if (and (u< a (+ b bl)) (u< b end) (!= i j) (> bl 0)) (return -1)))
              (set! j (+ j 1))))))
      (set! i (+ i 1)))
    (return 0)))

;; Require slots [begin, end) to declare at least n elements each.
(def- vg3-fit ((f (ptr u64)) (begin i64) (end i64) (n i64)) -> i64
  (let ((i i64 begin))
    (while (< i end)
      (if (< (ptr-load-u64 f (+ (* i 2) 1)) n) (return -1))
      (set! i (+ i 1)))
    (return 0)))

;; End of a scalar repair of span items from i, at most n.
(def- vg3-repair-end ((i i64) (span i64) (n i64)) -> i64
  (return (if (< (+ i span) n) (+ i span) n)))

;; Where wide work resumes after a repair that ended at end. A short rest moves back to the last block.
(def- vg3-resume ((end i64) (n i64)) -> i64
  (return (if (or (= end n) (<= (+ end 8) n)) end (- n 8))))

;; Next repair span: back-to-back rejections double it to at most 512, so that input which the wide arm
;; cannot take costs few failed attempts.
(def- vg3-widen ((span i64)) -> i64
  (return (if (< span 512) (* span 2) span)))

;; Scalar distances from one source point to targets [j, end), in f64.
(def- vg3-cdist-range ((ax f64) (ay f64) (az f64) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (base i64) (j i64) (end i64)) -> i64
  (while (< j end)
    (let ((x f64 (f64- ax (f32->f64 (ptr-load-f32 bx j))))
          (y f64 (f64- ay (f32->f64 (ptr-load-f32 by j))))
          (z f64 (f64- az (f32->f64 (ptr-load-f32 bz j)))))
      (ptr-put-f32! out (+ base j) (call-leaf vg3-round
        (f64-sqrt (f64+ (f64+ (f64* x x) (f64* y y)) (f64* z z))))))
    (set! j (+ j 1)))
  (return 0))

;; Run wide blocks of one row from target j. Returns the start of the first block that needs the
;; scalar arm, or m when the row is done. The source point arrives as raw bits within 2^60.
(def- vg3-cdist-run ((ab i64) (bb i64) (cb i64) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (base i64) (j i64) (m i64)) -> i64
  (attrs avx2-fma)
  (let* ((ax f32x8 (v256-cast-i256->f32 (v256-set1-i32 ab)))
         (ay f32x8 (v256-cast-i256->f32 (v256-set1-i32 bb)))
         (az f32x8 (v256-cast-i256->f32 (v256-set1-i32 cb)))
         (abs-mask i32x8 (v256-set1-i32 0x7fffffff))
         (sign f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x80000000)))
         (half f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f000000)))
         (zero i32x8 (v256-setzero-i256))
         (range i32x8 (v256-set1-i32 0x5d800000))
         (tiny i32x8 (v256-set1-i32 0x0d800000))
         (guess i32x8 (v256-set1-i32 0x5f375a86))
         (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
         (cubic f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3ec00000)))
         (last i64 (- m 8)))
    (while (<= j last)
      (let* ((vx f32x8 (v256-loadu-f32 bx j)) (vy f32x8 (v256-loadu-f32 by j)) (vz f32x8 (v256-loadu-f32 bz j))
             (top i32x8 (v256-max-i32 (v256-and-i256 (v256-cast-f32->i256 vx) abs-mask)
                          (v256-max-i32 (v256-and-i256 (v256-cast-f32->i256 vy) abs-mask)
                                        (v256-and-i256 (v256-cast-f32->i256 vz) abs-mask)))))
        ;; Magnitudes compare as integers, so NaN and infinity also fail the 2^60 limit.
        (if (!= (v256-movemask-i8 (v256-cmpgt-i32 top range)) 0) (return j))
        (let* ((dx f32x8 (v256-sub-f32 ax vx)) (dy f32x8 (v256-sub-f32 ay vy)) (dz f32x8 (v256-sub-f32 az vz))
               (s f32x8 (v256-fmadd-f32 dz dz (v256-fmadd-f32 dy dy (v256-mul-f32 dx dx))))
               (low i32x8 (v256-cmpgt-i32 tiny (v256-cast-f32->i256 s))))
          ;; Below 2^-100 a square can lose bits to underflow. An exact zero distance is fine.
          (if (!= (v256-movemask-i8 low) 0)
            (let ((some i32x8 (v256-and-i256 (v256-cast-f32->i256 (v256-or-f32 dx (v256-or-f32 dy dz))) abs-mask)))
              (if (!= (v256-movemask-i8 (v256-and-i256 low (v256-cmpgt-i32 some zero))) 0)
                (return j))))
          ;; Reciprocal square root from an exponent-halving guess (3.5 percent) and one third-order step
          ;; (1.1e-4), then a residual step on the root g = s * y1 that leaves about 2e-8.
          (let* ((ns f32x8 (v256-xor-f32 s sign))
                 (y0 f32x8 (v256-cast-i256->f32 (v256-sub-i32 guess
                                                  (v256-srli-i32 (v256-cast-f32->i256 s) 1))))
                 (e0 f32x8 (v256-fmadd-f32 (v256-mul-f32 ns y0) y0 one))
                 (y1 f32x8 (v256-fmadd-f32 (v256-mul-f32 y0 e0)
                             (v256-fmadd-f32 e0 cubic half) y0))
                 (g f32x8 (v256-mul-f32 s y1))
                 (rest f32x8 (v256-fmadd-f32 (v256-xor-f32 g sign) g s)))
            (v256-storeu-f32 out (+ base j) (v256-fmadd-f32 rest (v256-mul-f32 y1 half) g)))))
      (set! j
        (cond
          ((<= (+ j 8) last) (+ j 8))
          ((= j last) m)
          (t last))))
    (return j)))

;; Start of the first block from j on, among those that vg3-cdist-run would visit, whose differences are all below
;; 2^-51 in one lane and not all zero there, or m. Such a block is always rejected, and only after squares that
;; underflow, which cost more time than the rest of the block. This looks at integers only.
(def- vg3-tiny-run ((ab i64) (bb i64) (cb i64) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32)) (j i64) (m i64)) -> i64
  (attrs avx2-fma)
  (let ((ax f32x8 (v256-cast-i256->f32 (v256-set1-i32 ab)))
        (ay f32x8 (v256-cast-i256->f32 (v256-set1-i32 bb)))
        (az f32x8 (v256-cast-i256->f32 (v256-set1-i32 cb)))
        (abs-mask i32x8 (v256-set1-i32 0x7fffffff))
        (near i32x8 (v256-set1-i32 0xa5ffffff))    ; 2^-51 plus abs-mask
        (last i64 (- m 8)))
    (while (<= j last)
      (let* ((dx i32x8 (v256-and-i256 (v256-cast-f32->i256 (v256-sub-f32 ax (v256-loadu-f32 bx j))) abs-mask))
             (dy i32x8 (v256-and-i256 (v256-cast-f32->i256 (v256-sub-f32 ay (v256-loadu-f32 by j))) abs-mask))
             (dz i32x8 (v256-and-i256 (v256-cast-f32->i256 (v256-sub-f32 az (v256-loadu-f32 bz j))) abs-mask))
             (mx i32x8 (v256-max-i32 dx (v256-max-i32 dy dz))))
        ;; Adding 2^31 - 1 lifts a zero above all other magnitudes; max avoids ORing exponent bits across axes.
        (if (!= (v256-movemask-i8 (v256-cmpgt-i32 near (v256-add-i32 mx abs-mask))) 0)
          (return j)))
      (set! j
        (cond
          ((<= (+ j 8) last) (+ j 8))
          ((= j last) m)
          (t last))))
    (return m)))

;; Fill the matrix row by row, sending rejected blocks and out-of-range source points to f64. After the first
;; rejection of a call, wide runs stop before the next block with tiny differences.
(def- vg3-cdist-wide ((ax (ptr f32)) (ay (ptr f32)) (az (ptr f32)) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (n i64) (m i64)) -> i64 (attrs avx2-fma)
  (let ((i i64 0) (span i64 8) (careful i64 0))
    (while (< i n)
      (let ((ab i64 (f32->bits (ptr-load-f32 ax i))) (bb i64 (f32->bits (ptr-load-f32 ay i)))
            (cb i64 (f32->bits (ptr-load-f32 az i))) (base i64 (* i m)) (j i64 0) (stop i64 -1)
            (limit i64 0x5d800000))
        (if (or (> (bit-and ab 0x7fffffff) limit) (> (bit-and bb 0x7fffffff) limit)
                (> (bit-and cb 0x7fffffff) limit))
          (call-leaf vg3-cdist-range (f32->f64 (bits->f32 ab)) (f32->f64 (bits->f32 bb))
            (f32->f64 (bits->f32 cb)) bx by bz out base 0 m)
          (while (< j m)
            ;; Lanes before stop have no tiny differences, so a rejection there needs no second look.
            (if (> j stop) (set! stop (if (= careful 0) m (call-leaf vg3-tiny-run ab bb cb bx by bz j m))))
            (let* ((at i64 (if (> stop j) (call-leaf vg3-cdist-run ab bb cb bx by bz out base j stop) j)))
              (if (> at j) (set! span 8))
              (set! j at)
              (if (< at m)
                (let ((end i64 (call-leaf vg3-repair-end at span m)))
                  (call-leaf vg3-cdist-range (f32->f64 (bits->f32 ab)) (f32->f64 (bits->f32 bb))
                    (f32->f64 (bits->f32 cb)) bx by bz out base at end)
                  (if (= careful 0) (set! stop -1))
                  (set! careful 1)
                  (set! span (call-leaf vg3-widen span))
                  (set! j (call-leaf vg3-resume end m))))))))
      (set! i (+ i 1)))
    (return 0)))

;; Pairwise n by m distances.
(def v256_geom3d_cdist3d_f32 ((n i64) (m i64) (f (ptr u64)) (flen i64)) -> i64
  (if (or (u> n 1073741824) (u> m 1073741824) (!= (call-leaf vg3-check f flen 7 1) 0)) (return -1))
  (if (or (!= (call-leaf vg3-fit f 0 1 (* n m)) 0)
          (!= (call-leaf vg3-fit f 1 4 n) 0) (!= (call-leaf vg3-fit f 4 7 m) 0)) (return -1))
  (if (or (= n 0) (= m 0)) (return 0))
  (let-mv ((out (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 0))
    (let-mv ((ax (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 1))
      (let-mv ((ay (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 2))
        (let-mv ((az (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 3))
          (let-mv ((bx (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 4))
            (let-mv ((by (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 5))
              (let-mv ((bz (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 6))
                (if (>= m 8)
                  (if (cpu-has-avx2-fma) (return (call-leaf vg3-cdist-wide ax ay az bx by bz out n m))))
                (let ((i i64 0))
                  (while (< i n)
                    (call-leaf vg3-cdist-range (f32->f64 (ptr-load-f32 ax i)) (f32->f64 (ptr-load-f32 ay i))
                      (f32->f64 (ptr-load-f32 az i)) bx by bz out (* i m) 0 m)
                    (set! i (+ i 1))))
                (return 0)))))))))

;; Dot one matrix row in f64.
(def- vg3-row ((mat (ptr f32)) (x f64) (y f64) (z f64) (b i64)) -> f64
  (return (f64+ (f64+ (f64* (f32->f64 (ptr-load-f32 mat b)) x)
                      (f64* (f32->f64 (ptr-load-f32 mat (+ b 1))) y))
                (f64+ (f64* (f32->f64 (ptr-load-f32 mat (+ b 2))) z)
                      (f32->f64 (ptr-load-f32 mat (+ b 3)))))))

;; One scalar output coordinate, with a zero weight handled before the division.
(def- vg3-project ((mat (ptr f32)) (x f64) (y f64) (z f64) (w f64) (b i64)) -> f32
  (if (= (f64-eq w 0.0) 1) (return (bits->f32 0)))
  (return (call-leaf vg3-round (f64/ (call-leaf vg3-row mat x y z b) w))))

;; Scalar transform of points [i, end).
(def- vg3-transform-range ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut))
    (xp (ptr f32)) (yp (ptr f32)) (zp (ptr f32)) (mat (ptr f32)) (i i64) (end i64) (mode i64)) -> i64
  (while (< i end)
    (let* ((x f64 (f32->f64 (ptr-load-f32 xp i))) (y f64 (f32->f64 (ptr-load-f32 yp i)))
           (z f64 (f32->f64 (ptr-load-f32 zp i))) (w f64 (if (= mode 1) (call-leaf vg3-row mat x y z 12) 1.0)))
      (ptr-put-f32! ox i (call-leaf vg3-project mat x y z w 0))
      (ptr-put-f32! oy i (call-leaf vg3-project mat x y z w 4))
      (ptr-put-f32! oz i (call-leaf vg3-project mat x y z w 8)))
    (set! i (+ i 1)))
  (return 0))

;; Run wide blocks from point i. Returns the first block start that needs f64, or n when done. A row is
;; summed with compensation: FMA recovers each product error and TwoSum each addition error, so it is
;; off by about 2^-44 of its largest term before the final rounding. Coordinates are reloaded per row and
;; negated factors come from integer registers, so no intermediate vector has to go to the stack.
(def- vg3-transform-run ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32))
    (yp (ptr f32)) (zp (ptr f32)) (mat (ptr u32)) (i i64) (n i64) (mode i64)) -> i64
  (attrs avx2-fma)
  (let* ((abs-mask f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x7fffffff)))
         (sign f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x80000000)))
         (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
         (guess i32x8 (v256-set1-i32 0x7ef311c7))
         (range i32x8 (v256-set1-i32 0x53800000))
         (cancel f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x35800000)))
         (small f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x2b800000)))
         (last i64 (- n 8)))
    (while (<= i last)
      (if (!= (v256-movemask-i8 (v256-cmpgt-i32
                (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 xp i) abs-mask))
                  (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 yp i) abs-mask))
                                (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 zp i) abs-mask))))
                range)) 0)
        (return i))
      ;; |w| and 1/w. An affine call keeps both at 1.
      (let* ((weight f32x8 one) (inv f32x8 weight) (r i64 (+ 2 mode)))
        (while (>= r 0)
          (let* ((k i64 (* r 4)) (a i64 (ptr-load-u32 mat k)) (b i64 (ptr-load-u32 mat (+ k 1)))
                 (c i64 (ptr-load-u32 mat (+ k 2))) (d i64 (ptr-load-u32 mat (+ k 3)))
                 (x f32x8 (v256-loadu-f32 xp i))
                 (s f32x8 (v256-mul-f32 (v256-cast-i256->f32 (v256-set1-i32 a)) x))
                 ;; neg is minus the sum of all rounding errors so far.
                 (neg f32x8 (v256-fmadd-f32 (v256-cast-i256->f32 (v256-set1-i32 (bit-xor a 0x80000000))) x s))
                 (big f32x8 (v256-and-f32 s abs-mask))
                 (y f32x8 (v256-loadu-f32 yp i))
                 (q f32x8 (v256-mul-f32 (v256-cast-i256->f32 (v256-set1-i32 b)) y)))
            (set! neg (v256-add-f32 neg
              (v256-fmadd-f32 (v256-cast-i256->f32 (v256-set1-i32 (bit-xor b 0x80000000))) y q)))
            (set! big (v256-max-f32 big (v256-and-f32 q abs-mask)))
            (let* ((s1 f32x8 (v256-add-f32 s q)) (t1 f32x8 (v256-sub-f32 s1 s)))
              (set! neg (v256-add-f32 neg (v256-sub-f32 t1 q)))
              (set! neg (v256-add-f32 neg (v256-sub-f32 (v256-sub-f32 s1 t1) s)))
              (let* ((z f32x8 (v256-loadu-f32 zp i))
                     (u f32x8 (v256-mul-f32 (v256-cast-i256->f32 (v256-set1-i32 c)) z)))
                (set! neg (v256-add-f32 neg
                  (v256-fmadd-f32 (v256-cast-i256->f32 (v256-set1-i32 (bit-xor c 0x80000000))) z u)))
                (set! big (v256-max-f32 big (v256-and-f32 u abs-mask)))
                (let* ((s2 f32x8 (v256-add-f32 s1 u)) (t2 f32x8 (v256-sub-f32 s2 s1)))
                  (set! neg (v256-add-f32 neg (v256-sub-f32 t2 u)))
                  (set! neg (v256-add-f32 neg (v256-sub-f32 (v256-sub-f32 s2 t2) s1)))
                  (let ((vd f32x8 (v256-cast-i256->f32 (v256-set1-i32 d))))
                    (set! big (v256-max-f32 big (v256-and-f32 vd abs-mask)))
                    (let* ((s3 f32x8 (v256-add-f32 s2 vd)) (t3 f32x8 (v256-sub-f32 s3 s2)))
                      (set! neg (v256-add-f32 neg (v256-sub-f32 t3 vd)))
                      (set! neg (v256-add-f32 neg (v256-sub-f32 (v256-sub-f32 s3 t3) s2)))
                      ;; The smallest row that cancellation leaves trustworthy is 2^-20 of its largest term.
                      (let* ((row f32x8 (v256-sub-f32 s3 neg)) (mag f32x8 (v256-and-f32 row abs-mask))
                             (floor f32x8 (v256-mul-f32 big cancel)))
                        (if (= r 3)
                          (progn
                            ;; A weight below 2^-40 may be zero, so f64 decides.
                            (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-cast-f32->i256
                                      (v256-max-f32 floor small))
                                      (v256-cast-f32->i256 mag))) 0)
                              (return i))
                            ;; Reciprocal from an exponent-negating guess (12 percent) and two third-order steps.
                            (let* ((nw f32x8 (v256-xor-f32 row sign))
                                   (v f32x8 (v256-cast-i256->f32 (v256-sub-i32 guess
                                                                   (v256-cast-f32->i256 row))))
                                   (e f32x8 (v256-fmadd-f32 nw v one)))
                              (set! v (v256-fmadd-f32 v (v256-fmadd-f32 e e e) v))
                              (set! e (v256-fmadd-f32 nw v one))
                              (set! inv (v256-fmadd-f32 v (v256-fmadd-f32 e e e) v))
                              (set! weight mag)))
                          (progn
                            (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-cast-f32->i256 floor)
                                      (v256-cast-f32->i256 (v256-max-f32 mag weight)))) 0)
                              (return i))
                            (let ((value f32x8 (v256-mul-f32 row inv)))
                              (cond ((= r 0) (v256-storeu-f32 ox i value))
                                    ((= r 1) (v256-storeu-f32 oy i value))
                                    (t (v256-storeu-f32 oz i value))))))))))))
            (set! r (- r 1)))))
      (set! i
        (cond
          ((<= (+ i 8) last) (+ i 8))
          ((= i last) n)
          (t last))))
    (return i)))

;; 1 when all used matrix entries are within 2^40, so that wide products stay below 2^80.
(def- vg3-matrix-ok ((mat (ptr u32)) (count i64)) -> i64
  (let ((k i64 0))
    (while (< k count)
      (if (> (bit-and (ptr-load-u32 mat k) 0x7fffffff) 0x53800000) (return 0))
      (set! k (+ k 1)))
    (return 1)))

;; Alternate wide runs with f64 repair of rejected blocks.
(def- vg3-transform-wide ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut))
    (xp (ptr f32)) (yp (ptr f32)) (zp (ptr f32)) (mat (ptr f32)) (n i64) (mode i64)) -> i64 (attrs avx2-fma)
  (let-mv ((raw (ptr u32)) (_ i64)) (call-leaf vg3-u32-ptr (ptr-addr mat))
    (if (= (call-leaf vg3-matrix-ok raw (+ 12 (* mode 4))) 0)
      (return (call-leaf vg3-transform-range ox oy oz xp yp zp mat 0 n mode)))
    (let ((i i64 0) (span i64 8))
      (while (< i n)
        (let ((at i64 (call-leaf vg3-transform-run ox oy oz xp yp zp raw i n mode)))
          (if (> at i) (set! span 8))
          (set! i at)
          (if (< at n)
            (let ((end i64 (call-leaf vg3-repair-end at span n)))
              (call-leaf vg3-transform-range ox oy oz xp yp zp mat at end mode)
              (set! span (call-leaf vg3-widen span))
              (set! i (call-leaf vg3-resume end n))))))
      (return 0))))

;; Transform n points by one 4x4 matrix.
(def v256_geom3d_transform4x4_f32 ((n i64) (mode i64) (f (ptr u64)) (flen i64)) -> i64
  (if (or (u> n 1073741824) (u> mode 1) (!= (call-leaf vg3-check f flen 7 3) 0)) (return -1))
  (if (or (!= (call-leaf vg3-fit f 0 6 n) 0) (!= (call-leaf vg3-fit f 6 7 16) 0)) (return -1))
  (if (= n 0) (return 0))
  (let-mv ((ox (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 0))
    (let-mv ((oy (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 1))
      (let-mv ((oz (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 2))
        (let-mv ((xp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 3))
          (let-mv ((yp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 4))
            (let-mv ((zp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 5))
              (let-mv ((mat (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 6))
                (if (>= n 8)
                  (if (cpu-has-avx2-fma) (return (call-leaf vg3-transform-wide ox oy oz xp yp zp mat n mode))))
                (return (call-leaf vg3-transform-range ox oy oz xp yp zp mat 0 n mode))))))))))

;; Scalar normalize-and-rotate of points [i, end). Squares of finite f32 values always fit f64.
(def- vg3-quat-range ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
    (zp (ptr f32)) (ap (ptr f32)) (bp (ptr f32)) (cp (ptr f32)) (dp (ptr f32)) (i i64) (end i64)) -> i64
  (while (< i end)
    (let* ((qx f64 (f32->f64 (ptr-load-f32 ap i))) (qy f64 (f32->f64 (ptr-load-f32 bp i)))
           (qz f64 (f32->f64 (ptr-load-f32 cp i))) (qw f64 (f32->f64 (ptr-load-f32 dp i)))
           (s f64 (f64+ (f64+ (f64* qx qx) (f64* qy qy)) (f64+ (f64* qz qz) (f64* qw qw))))
           (den f64 (if (= (f64-eq s 0.0) 1) 1.0 (f64-sqrt s)))
           (a f64 (f64/ qx den)) (b f64 (f64/ qy den)) (c f64 (f64/ qz den)) (d f64 (f64/ qw den))
           (x f64 (f32->f64 (ptr-load-f32 xp i))) (y f64 (f32->f64 (ptr-load-f32 yp i)))
           (z f64 (f32->f64 (ptr-load-f32 zp i)))
           (tx f64 (f64* 2.0 (f64- (f64* b z) (f64* c y))))
           (ty f64 (f64* 2.0 (f64- (f64* c x) (f64* a z))))
           (tz f64 (f64* 2.0 (f64- (f64* a y) (f64* b x)))))
      (ptr-put-f32! ox i (call-leaf vg3-round (f64+ (f64+ x (f64* d tx)) (f64- (f64* b tz) (f64* c ty)))))
      (ptr-put-f32! oy i (call-leaf vg3-round (f64+ (f64+ y (f64* d ty)) (f64- (f64* c tx) (f64* a tz)))))
      (ptr-put-f32! oz i (call-leaf vg3-round (f64+ (f64+ z (f64* d tz)) (f64- (f64* a ty) (f64* b tx))))))
    (set! i (+ i 1)))
  (return 0))

;; Run wide blocks from point i. Returns the first block start that needs f64, or n when done.
;; With c = q x p and t = 2/|q|^2 * c, the result p + w*t + q x t needs no square root.
(def- vg3-quat-run ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
    (zp (ptr f32)) (ap (ptr f32)) (bp (ptr f32)) (cp (ptr f32)) (dp (ptr f32))
    (i i64) (n i64)) -> i64
  (attrs avx2-fma)
  (let* ((abs-mask f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x7fffffff)))
         (zero i32x8 (v256-setzero-i256))
         (sign f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x80000000)))
         (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
         (guess i32x8 (v256-set1-i32 0x7ef311c7))
         (far i32x8 (v256-set1-i32 0x58800000))
         (tiny i32x8 (v256-set1-i32 0x26800000))
         (finite i32x8 (v256-set1-i32 0x7f7fffff))
         (flip i32x8 (v256-set1-i32 0x7f000000))
         (exponent i32x8 (v256-set1-i32 0x7f800000))
         (clamp i32x8 (v256-set1-i32 0x7e800000))
         (floor f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x27800000)))
         (last i64 (- n 8)))
    (while (<= i last)
      (let ((top i32x8 (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 xp i) abs-mask))
                         (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 yp i) abs-mask))
                                       (v256-cast-f32->i256 (v256-and-f32 (v256-loadu-f32 zp i) abs-mask))))))
        (if (!= (v256-movemask-i8 (v256-or-i256 (v256-cmpgt-i32 top far)
                  (v256-and-i256 (v256-cmpgt-i32 tiny top)
                                 (v256-cmpgt-i32 top zero)))) 0)
          (return i)))
      (let* ((a f32x8 (v256-loadu-f32 ap i)) (b f32x8 (v256-loadu-f32 bp i))
             (c f32x8 (v256-loadu-f32 cp i)) (d f32x8 (v256-loadu-f32 dp i))
             (mag i32x8 (v256-max-i32
                          (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 a abs-mask))
                                        (v256-cast-f32->i256 (v256-and-f32 b abs-mask)))
                          (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 c abs-mask))
                                        (v256-cast-f32->i256 (v256-and-f32 d abs-mask))))))
        (if (!= (v256-movemask-i8 (v256-cmpgt-i32 mag finite)) 0) (return i))
        ;; Scale the largest component into [1, 4) by an exact power of two. Clamping the magnitude keeps the
        ;; factor nonzero, and a subnormal quaternion ends up at 2^-22 or more.
        (let ((scale f32x8 (v256-cast-i256->f32 (v256-sub-i32 flip
                (v256-and-i256 exponent (v256-min-i32 clamp mag))))))
          (set! a (v256-mul-f32 a scale)) (set! b (v256-mul-f32 b scale))
          (set! c (v256-mul-f32 c scale)) (set! d (v256-mul-f32 d scale)))
        ;; Every nonzero squared norm is at least 2^-44 here, so the floor only changes zero. Its reciprocal
        ;; starts from an exponent-negating guess (12 percent) and takes two third-order steps.
        (let* ((sq f32x8 (v256-max-f32 floor
                 (v256-fmadd-f32 a a (v256-fmadd-f32 b b (v256-fmadd-f32 c c (v256-mul-f32 d d))))))
               (f f32x8 (v256-cast-i256->f32 (v256-sub-i32 guess (v256-cast-f32->i256 sq)))))
          (set! sq (v256-xor-f32 sq sign))
          (let ((e f32x8 (v256-fmadd-f32 sq f one)))
            (set! f (v256-fmadd-f32 f (v256-fmadd-f32 e e e) f)))
          (let ((e f32x8 (v256-fmadd-f32 sq f one)))
            (set! f (v256-fmadd-f32 f (v256-fmadd-f32 e e e) f)))
          (set! f (v256-add-f32 f f))
          ;; Points are reloaded for each use, which keeps the other vectors in registers.
          (let* ((tx f32x8 (v256-mul-f32 f (v256-sub-f32 (v256-mul-f32 b (v256-loadu-f32 zp i))
                                                         (v256-mul-f32 c (v256-loadu-f32 yp i)))))
                 (ty f32x8 (v256-mul-f32 f (v256-sub-f32 (v256-mul-f32 c (v256-loadu-f32 xp i))
                                                         (v256-mul-f32 a (v256-loadu-f32 zp i)))))
                 (tz f32x8 (v256-mul-f32 f (v256-sub-f32 (v256-mul-f32 a (v256-loadu-f32 yp i))
                                                         (v256-mul-f32 b (v256-loadu-f32 xp i))))))
            (v256-storeu-f32 ox i (v256-add-f32 (v256-loadu-f32 xp i)
              (v256-fmadd-f32 d tx (v256-sub-f32 (v256-mul-f32 b tz) (v256-mul-f32 c ty)))))
            (v256-storeu-f32 oy i (v256-add-f32 (v256-loadu-f32 yp i)
              (v256-fmadd-f32 d ty (v256-sub-f32 (v256-mul-f32 c tx) (v256-mul-f32 a tz)))))
            (v256-storeu-f32 oz i (v256-add-f32 (v256-loadu-f32 zp i)
              (v256-fmadd-f32 d tz (v256-sub-f32 (v256-mul-f32 a ty) (v256-mul-f32 b tx))))))))
      (set! i
        (cond
          ((<= (+ i 8) last) (+ i 8))
          ((= i last) n)
          (t last))))
    (return i)))

;; Alternate wide runs with f64 repair of rejected blocks.
(def- vg3-quat-wide ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
    (zp (ptr f32)) (ap (ptr f32)) (bp (ptr f32)) (cp (ptr f32)) (dp (ptr f32)) (n i64)) -> i64 (attrs avx2-fma)
  (let ((i i64 0) (span i64 8))
    (while (< i n)
      (let ((at i64 (call-leaf vg3-quat-run ox oy oz xp yp zp ap bp cp dp i n)))
        (if (> at i) (set! span 8))
        (set! i at)
        (if (< at n)
          (let ((end i64 (call-leaf vg3-repair-end at span n)))
            (call-leaf vg3-quat-range ox oy oz xp yp zp ap bp cp dp at end)
            (set! span (call-leaf vg3-widen span))
            (set! i (call-leaf vg3-resume end n))))))
    (return 0)))

;; Normalize n quaternions and rotate n points by them.
(def v256_geom3d_quat_rot_f32 ((n i64) (f (ptr u64)) (flen i64)) -> i64
  (if (or (u> n 1073741824) (!= (call-leaf vg3-check f flen 10 3) 0)
          (!= (call-leaf vg3-fit f 0 10 n) 0)) (return -1))
  (if (= n 0) (return 0))
  (let-mv ((ox (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 0))
    (let-mv ((oy (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 1))
      (let-mv ((oz (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 2))
        (let-mv ((xp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 3))
          (let-mv ((yp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 4))
            (let-mv ((zp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 5))
              (let-mv ((ap (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 6))
                (let-mv ((bp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 7))
                  (let-mv ((cp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 8))
                    (let-mv ((dp (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f 9))
                      (if (>= n 8)
                        (if (cpu-has-avx2-fma)
                          (return (call-leaf vg3-quat-wide ox oy oz xp yp zp ap bp cp dp n))))
                      (return (call-leaf vg3-quat-range ox oy oz xp yp zp ap bp cp dp 0 n)))))))))))))

;; One scalar slab as [near, far], or [0, -1] when it cannot be hit. A parallel ray inside the slab
;; gets an unbounded interval.
(def- vg3-ray-slab ((lo0 (ptr f32)) (hi0 (ptr f32)) (bits i64) (i i64) (mode i64)) -> (values f64 f64)
  (let* ((v0 f64 (f32->f64 (ptr-load-f32 lo0 i))) (v1 f64 (f32->f64 (ptr-load-f32 hi0 i)))
         (s0 f64 (f32->f64 (bits->f32 (bit-and bits 0xffffffff)))) (s1 f64 (f32->f64 (bits->f32 (shr bits 32))))
         (o f64 (if (= mode 0) v0 s0)) (d f64 (if (= mode 0) v1 s1))
         (lo f64 (if (= mode 0) s0 v0)) (hi f64 (if (= mode 0) s1 v1)))
    (if (= (f64-gt lo hi) 1) (return (values 0.0 -1.0)))
    (if (= (f64-eq d 0.0) 1)
      (if (or (= (f64-lt o lo) 1) (= (f64-gt o hi) 1)) (return (values 0.0 -1.0))
        (return (values (bits->f64 0xfff0000000000000) (bits->f64 0x7ff0000000000000)))))
    (let ((a f64 (f64/ (f64- lo o) d)) (b f64 (f64/ (f64- hi o) d)))
      (return (values (f64-min a b) (f64-max a b))))))

;; Scalar slab tests [i, end). x0..z1 are the varying side, bx..bz the packed broadcast side.
(def- vg3-ray-range ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32)) (bx i64) (by i64) (bz i64) (i i64) (end i64) (mode i64)) -> i64
  (while (< i end)
    (let-mv ((xl f64) (xh f64)) (call-leaf vg3-ray-slab x0 x1 bx i mode)
      (let-mv ((yl f64) (yh f64)) (call-leaf vg3-ray-slab y0 y1 by i mode)
        (let-mv ((zl f64) (zh f64)) (call-leaf vg3-ray-slab z0 z1 bz i mode)
          (let ((enter f64 (f64-max (f64-max (f64-max 0.0 xl) yl) zl))
                (leave f64 (f64-min (f64-min xh yh) zh)))
            (ptr-put-f32! out i (call-leaf vg3-round (if (= (f64-lt leave enter) 1) -1.0 enter)))))))
    (set! i (+ i 1)))
  (return 0))

;; Run wide blocks from item i. Returns the first block start that needs f64, or n when done. The
;; caller has already checked the broadcast side against 2^50.
(def- vg3-ray-run ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32))
    (bx i64) (by i64) (bz i64) (i i64) (n i64) (mode i64)) -> i64
  (attrs avx2-fma)
  (let* ((abs-mask f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x7fffffff)))
         (zero i32x8 (v256-setzero-i256))
         (unbounded f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x73800000)))
         (sign f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x80000000)))
         (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
         (guess i32x8 (v256-set1-i32 0x7ef311c7))
         (range i32x8 (v256-set1-i32 0x58800000))
         (tiny i32x8 (v256-set1-i32 0x26800000))
         (least f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x00800000)))
         (graze f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x358637bd)))
         (lost i32x8 (v256-set1-i32 0xbf800000))
         (last i64 (- n 8)))
    (while (<= i last)
      ;; 2^104 stands for an unbounded exit. It exceeds every finite endpoint, which is at most 2^101.
      (let* ((enter f32x8 (v256-cast-i256->f32 zero)) (leave f32x8 unbounded) (axis i64 0))
        (while (< axis 3)
          (let* ((bits i64 (if (= axis 0) bx (if (= axis 1) by bz)))
                 (v0 f32x8 (if (= axis 0) (v256-loadu-f32 x0 i)
                             (if (= axis 1) (v256-loadu-f32 y0 i) (v256-loadu-f32 z0 i))))
                 (v1 f32x8 (if (= axis 0) (v256-loadu-f32 x1 i)
                             (if (= axis 1) (v256-loadu-f32 y1 i) (v256-loadu-f32 z1 i)))))
            ;; Within 2^50 and, for a nonzero direction, above 2^-50, no quotient can overflow.
            (if (!= (v256-movemask-i8 (v256-cmpgt-i32
                      (v256-max-i32 (v256-cast-f32->i256 (v256-and-f32 v0 abs-mask))
                                    (v256-cast-f32->i256 (v256-and-f32 v1 abs-mask))) range)) 0)
              (return i))
            (let* ((s0 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (bit-and bits 0xffffffff))))
                   (s1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (shr bits 32))))
                   (a f32x8 v0) (b f32x8 v1) (d f32x8 s1))
              ;; f64 takes inverted boxes. A difference is a positive integer only when it is strictly
              ;; positive, not +-0. a and b become the box bounds relative to the origin.
              (if (= mode 0)
                (progn
                  (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-cast-f32->i256 (v256-sub-f32 s0 s1)) zero)) 0)
                    (return i))
                  (set! a (v256-sub-f32 s0 v0)) (set! b (v256-sub-f32 s1 v0)) (set! d v1))
                (progn
                  (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-cast-f32->i256 (v256-sub-f32 v0 v1)) zero)) 0)
                    (return i))
                  (set! a (v256-sub-f32 v0 s0)) (set! b (v256-sub-f32 v1 s0))))
              (let ((slow i64 (v256-movemask-i8 (v256-cmpgt-i32 tiny (v256-cast-f32->i256 (v256-and-f32 d abs-mask))))))
                (if (!= slow 0)
                  (let ((moving i32x8 (v256-cmpgt-i32 (v256-cast-f32->i256 (v256-and-f32 d abs-mask)) zero)))
                    ;; f64 also takes tiny nonzero directions. A parallel lane gets direction 1 and an interval
                    ;; wider than any finite one, or if it starts outside the slab, one that ends before 0.
                    (if (!= (bit-and (v256-movemask-i8 moving) slow) 0) (return i))
                    (set! d (v256-cast-i256->f32 (v256-blendv-i8
                      (v256-cast-f32->i256 one) (v256-cast-f32->i256 d) moving)))
                    (let ((out-low i32x8 (v256-cmpgt-i32 (v256-cast-f32->i256 a) zero)))
                      (set! a (v256-cast-i256->f32 (v256-blendv-i8
                        (v256-cast-f32->i256 (v256-xor-f32 unbounded sign)) (v256-cast-f32->i256 a) moving)))
                      (let ((side f32x8 (v256-and-f32 sign (v256-cast-i256->f32 (v256-or-i256 out-low
                              (v256-cmpgt-i32 (v256-cast-f32->i256 (v256-xor-f32 b sign)) zero))))))
                        (set! b (v256-cast-i256->f32 (v256-blendv-i8
                          (v256-cast-f32->i256 (v256-xor-f32 unbounded side)) (v256-cast-f32->i256 b) moving))))))))
              ;; Reciprocal from an exponent-negating guess (12 percent) and two third-order steps.
              (let ((inv f32x8 (v256-cast-i256->f32 (v256-sub-i32 guess (v256-cast-f32->i256 d)))))
                (set! d (v256-xor-f32 d sign))
                (let ((e f32x8 (v256-fmadd-f32 d inv one)))
                  (set! inv (v256-fmadd-f32 inv (v256-fmadd-f32 e e e) inv)))
                (let ((e f32x8 (v256-fmadd-f32 d inv one)))
                  (set! inv (v256-fmadd-f32 inv (v256-fmadd-f32 e e e) inv)))
                (set! a (v256-mul-f32 a inv))
                (set! b (v256-mul-f32 b inv)))
              ;; max returns its second operand on equal zeros, so enter stays +0.
              (set! enter (v256-max-f32 (v256-min-f32 a b) enter))
              (set! leave (v256-min-f32 (v256-max-f32 a b) leave))))
          (set! axis (+ axis 1)))
        (let* ((gap f32x8 (v256-sub-f32 leave enter))
               (reach f32x8 (v256-max-f32 enter (v256-and-f32 leave abs-mask)))
               (tol f32x8 (v256-max-f32 least (v256-mul-f32 reach graze))))
          ;; f64 decides a graze, where rounding could swap the two endpoints.
          (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-cast-f32->i256 (v256-and-f32 gap abs-mask))
                                                    (v256-cast-f32->i256 tol))) 0xffffffff)
            (return i))
          (v256-storeu-f32 out i (v256-cast-i256->f32 (v256-blendv-i8 (v256-cast-f32->i256 enter) lost
            (v256-cmpgt-i32 zero (v256-cast-f32->i256 gap)))))))
      (set! i
        (cond
          ((<= (+ i 8) last) (+ i 8))
          ((= i last) n)
          (t last))))
    (return i)))

;; Pack the first element of two slots, 3 apart, as raw bits: low word from slot, high from slot + 3.
(def- vg3-ray-pack ((f (ptr u64)) (slot i64)) -> i64
  (let-mv ((lo (ptr u32)) (_ i64)) (call-leaf vg3-u32-ptr (call-leaf vg3-at f slot))
    (let-mv ((hi (ptr u32)) (_ i64)) (call-leaf vg3-u32-ptr (call-leaf vg3-at f (+ slot 3)))
      (return (bit-or (shl (ptr-load-u32 hi 0) 32) (ptr-load-u32 lo 0))))))

;; 1 when both values of a packed broadcast pair are within 2^50.
(def- vg3-ray-ok ((bits i64)) -> i64
  (return (if (or (> (bit-and bits 0x7fffffff) 0x58800000) (> (bit-and (shr bits 32) 0x7fffffff) 0x58800000)) 0 1)))

;; Alternate wide runs with f64 repair of rejected blocks. A bad broadcast side makes the call scalar.
(def- vg3-ray-wide ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32)) (bx i64) (by i64) (bz i64) (n i64) (mode i64)) -> i64
  (attrs avx2-fma)
  (if (or (= (call-leaf vg3-ray-ok bx) 0) (= (call-leaf vg3-ray-ok by) 0) (= (call-leaf vg3-ray-ok bz) 0))
    (return (call-leaf vg3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz 0 n mode)))
  (let ((i i64 0) (span i64 8))
    (while (< i n)
      (let ((at i64 (call-leaf vg3-ray-run out x0 y0 z0 x1 y1 z1 bx by bz i n mode)))
        (if (> at i) (set! span 8))
        (set! i at)
        (if (< at n)
          (let ((end i64 (call-leaf vg3-repair-end at span n)))
            (call-leaf vg3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz at end mode)
            (set! span (call-leaf vg3-widen span))
            (set! i (call-leaf vg3-resume end n))))))
    (return 0)))

;; Intersect n rays with one box, or one ray with n boxes.
(def v256_geom3d_ray_aabb_f32 ((n i64) (mode i64) (f (ptr u64)) (flen i64)) -> i64
  (if (or (u> n 1073741824) (u> mode 1) (!= (call-leaf vg3-check f flen 13 1) 0)) (return -1))
  (if (or (!= (call-leaf vg3-fit f 0 1 n) 0)
          (!= (call-leaf vg3-fit f 1 7 (if (= mode 0) n 1)) 0)
          (!= (call-leaf vg3-fit f 7 13 (if (= mode 0) 1 n)) 0)) (return -1))
  (if (= n 0) (return 0))
  (let ((varying i64 (if (= mode 0) 1 7)) (broadcast i64 (if (= mode 0) 7 1)))
    (let-mv ((out (ptr f32 mut)) (_ i64)) (call-leaf vg3-write-ptr (call-leaf vg3-at f 0))
      (let-mv ((x0 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f varying))
        (let-mv ((y0 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f (+ varying 1)))
          (let-mv ((z0 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f (+ varying 2)))
            (let-mv ((x1 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f (+ varying 3)))
              (let-mv ((y1 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f (+ varying 4)))
                (let-mv ((z1 (ptr f32)) (_ i64)) (call-leaf vg3-read-ptr (call-leaf vg3-at f (+ varying 5)))
                  (let ((bx i64 (call-leaf vg3-ray-pack f broadcast))
                        (by i64 (call-leaf vg3-ray-pack f (+ broadcast 1)))
                        (bz i64 (call-leaf vg3-ray-pack f (+ broadcast 2))))
                    (if (>= n 8)
                      (if (cpu-has-avx2-fma)
                        (return (call-leaf vg3-ray-wide out x0 y0 z0 x1 y1 z1 bx by bz n mode))))
                    (return (call-leaf vg3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz 0 n mode))))))))))))
