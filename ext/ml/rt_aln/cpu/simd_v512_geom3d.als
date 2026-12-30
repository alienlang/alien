;;; Freestanding SoA 3D geometry kernels. Build with --allow-fp-simd --verify-ir --out-obj.
;;; ABI: (n, mode-or-m, frame, frame_bytes), except quaternion: (n, frame, frame_bytes).
;;; Each frame slot is two little-endian u64 words: f32 pointer and declared element length.
;;; cdist slots: dst, ax, ay, az, bx, by, bz. dst is row-major n*m.
;;; transform slots: ox, oy, oz, x, y, z, row-major matrix[16]; mode 0 affine, 1 divide.
;;; quaternion slots: ox, oy, oz, x, y, z, qx, qy, qz, qw; zero quaternion is identity.
;;; ray slots: dst, ox, oy, oz, dx, dy, dz, lx, ly, lz, hx, hy, hz.
;;; Ray mode 0: n rays, one box. Mode 1: one ray, n boxes. Hits start at t>=0 (in default
;;; round-to-nearest-even mode, a hit at the origin is +0 in both arms), misses=-1. Any other
;;; transform or ray mode returns -1.
;;; Inputs must be finite. Results outside f32 range become infinity via bits, without overflow.
;;; Perspective w=0 produces (0,0,0). All declared spans, including empty work, are validated.
;;; Outputs must be disjoint from inputs, other outputs and the entire declared frame.
;;; Counts are capped at 2^28; descriptor byte lengths fit signed i64 and endpoints cannot wrap.
;;; Counts below 16 on the vectorized axis use scalar directly; tails never load inactive lanes.
;;; Screens run before the arithmetic they protect, so finite data raises no invalid, division or
;;; overflow flag. A quaternion block leaves for f64 scalar code when a nonzero point's largest
;;; coordinate falls outside [2^-50, 2^50]; inside it, each quaternion gets its own exact
;;; power-of-two rescale before any product, so quaternion length alone never underflows or
;;; overflows a rotation. Distances lift differences by 2^24, which keeps even subnormal
;;; differences normal until the final rounding.
;;; Wide distances have small relative rounding error (plus subnormal rounding); near-tied
;;; distances can round to the same value or swap order. Quaternion error is relative to point size.
;;; cpu-has-avx512 performs runtime CPUID/XGETBV and honors ALIEN_NO_AVX512=1 on Linux, where
;;; only the exact value "1" selects scalar code.

;; Recover a read-only f32 pointer from a checked descriptor address.
(def- g3-read-ptr ((p i64)) -> (values (ptr f32) i64)
  (return (values p 0)))

;; Recover a writable f32 pointer from a checked descriptor address.
(def- g3-write-ptr ((p i64)) -> (values (ptr f32 mut) i64)
  (return (values p 0)))

;; Recover typed integer pointers for descriptor and bit-preserving scalar loads.
(def- g3-u64-ptr ((p i64)) -> (values (ptr u64) i64)
  (return (values p 0)))

;; Recover a read-only raw float-bit pointer for integer SIMD broadcasts.
(def- g3-u32-ptr ((p i64)) -> (values (ptr u32) i64)
  (return (values p 0)))

;; Read a descriptor's base pointer or element length.
(def- g3-word ((f (ptr u8)) (slot i64) (word i64)) -> i64
  (let-mv ((p (ptr u64)) (_ i64)) (call-leaf g3-u64-ptr (ptr-addr f))
    (return (ptr-load-u64 p (+ (* slot 2) word)))))

;; Round finite f64 results without raising FE_OVERFLOW on unrepresentable f32 outputs.
(def- g3-round ((x f64)) -> f32
  (if (= (f64-gt x 3.4028234663852886e38) 1) (return (bits->f32 0x7f800000)))
  (if (= (f64-lt x -3.4028234663852886e38) 1) (return (bits->f32 0xff800000)))
  (return (f64->f32 x)))

;; Check a byte span without dereferencing it; signed lengths and unsigned address wrap fail closed.
(def- g3-bad-bytes ((p i64) (bytes i64)) -> i64
  (if (or (< bytes 0) (and (> bytes 0) (= p 0)) (u< (+ p bytes) p)) (return 1))
  (return 0))

;; Check a complete f32 descriptor before any dimension-dependent empty return.
(def- g3-bad-span ((p i64) (n i64)) -> i64
  (if (or (< n 0) (> n 2305843009213693951)) (return 1))
  (return (call-leaf g3-bad-bytes p (* n 4))))

;; Half-open byte intervals overlap only when both lengths are nonzero.
(def- g3-overlap ((a i64) (al i64) (b i64) (bl i64)) -> i64
  (return (if (and (> al 0) (> bl 0) (u< a (+ b bl)) (u< b (+ a al))) 1 0)))

;; Validate frame storage, every full declared span, and every output/input/output overlap.
(def- g3-check ((f (ptr u8)) (flen i64) (slots i64) (outputs i64)) -> i64
  (let ((fa i64 (ptr-addr f)))
    (if (or (< flen (* slots 16)) (= (call-leaf g3-bad-bytes fa flen) 1)) (return -1))
    (let ((i i64 0))
      (while (< i slots)
        (if (= (call-leaf g3-bad-span (call-leaf g3-word f i 0) (call-leaf g3-word f i 1)) 1)
          (return -1))
        (set! i (+ i 1))))
    (let ((i i64 0))
      (while (< i outputs)
        (let ((a i64 (call-leaf g3-word f i 0)) (al i64 (* 4 (call-leaf g3-word f i 1))) (j i64 0))
          (if (= (call-leaf g3-overlap a al fa flen) 1) (return -1))
          (while (< j slots)
            (if (and (!= i j)
                     (= (call-leaf g3-overlap a al (call-leaf g3-word f j 0)
                           (* 4 (call-leaf g3-word f j 1))) 1))
              (return -1))
            (set! j (+ j 1))))
        (set! i (+ i 1))))
    (return 0)))

;; Require a contiguous group of descriptors to contain at least n elements each.
(def- g3-fit ((f (ptr u8)) (begin i64) (end i64) (n i64)) -> i64
  (let ((i i64 begin))
    (while (< i end)
      (if (< (call-leaf g3-word f i 1) n) (return -1))
      (set! i (+ i 1)))
    (return 0)))

;; Expose the actual CPU/environment dispatch probe for parity checks.
(def v512_geom3d_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Reuse the widened source point for a scalar row, a rejected block or a tail.
(def- g3-cdist-range ((ax f64) (ay f64) (az f64) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (base i64) (j i64) (end i64)) -> i64
  (while (< j end)
    (let ((x f64 (f64- ax (f32->f64 (ptr-load-f32 bx j))))
          (y f64 (f64- ay (f32->f64 (ptr-load-f32 by j))))
          (z f64 (f64- az (f32->f64 (ptr-load-f32 bz j)))))
      (ptr-put-f32! out (+ base j) (call-leaf g3-round
        (f64-sqrt (f64+ (f64+ (f64* x x) (f64* y y)) (f64* z z))))))
    (set! j (+ j 1)))
  (return 0))

;; Walk a row with one broadcast per axis; widen unsafe blocks and short tails.
(def- g3-cdist-wide-row ((ab i64) (bb i64) (cb i64) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (base i64) (m i64)) -> i64 (attrs avx512)
  (let* ((ax f32x16 (v512-cast-i512->f32 (v512-set1-i32 ab)))
         (ay f32x16 (v512-cast-i512->f32 (v512-set1-i32 bb)))
         (az f32x16 (v512-cast-i512->f32 (v512-set1-i32 cb)))
         (abs-mask i32x16 (v512-set1-i32 0x7fffffff))
         (lift i64 (shl 24 23))
         (limit i64 0x6f800000) (j i64 0) (blocks i64 0))
    (if (or (> (bit-and ab 0x7fffffff) limit) (> (bit-and bb 0x7fffffff) limit) (> (bit-and cb 0x7fffffff) limit))
      (return (call-leaf g3-cdist-range (f32->f64 (bits->f32 ab)) (f32->f64 (bits->f32 bb))
        (f32->f64 (bits->f32 cb)) bx by bz out base j m)))
    (while (<= j (- m 16))
      (let* ((vx f32x16 (v512-loadu-f32 bx j)) (vy f32x16 (v512-loadu-f32 by j)) (vz f32x16 (v512-loadu-f32 bz j))
             (bound f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vx) abs-mask)))
             (bound f32x16 (v512-max-f32 bound (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vy) abs-mask))))
             (bound f32x16 (v512-max-f32 bound (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vz) abs-mask)))))
        ;; Before subtraction limit coordinates to 2^96. Lift differences by
        ;; 2^24 so even the smallest nonzero f32 becomes normal.
        (if (> (f32->bits (v512-reduce-max-f32 bound)) limit)
          (call-leaf g3-cdist-range (f32->f64 (bits->f32 ab)) (f32->f64 (bits->f32 bb))
            (f32->f64 (bits->f32 cb)) bx by bz out base j (+ j 16))
          (let* ((up f32x16 (v512-cast-i512->f32 (v512-set1-i32 (+ 0x3f800000 lift))))
                 (dx f32x16 (v512-mul-f32 (v512-sub-f32 ax vx) up))
                 (dy f32x16 (v512-mul-f32 (v512-sub-f32 ay vy) up))
                 (dz f32x16 (v512-mul-f32 (v512-sub-f32 az vz) up))
                 (scale f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 dx) abs-mask))
                                 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 dy) abs-mask))
                                               (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 dz) abs-mask)))))
                 (one f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000)))
                 (den f32x16 (v512-max-f32 scale (v512-cast-i512->f32 (v512-set1-i32 0x01000000))))
                 (inv f32x16 (v512-div-f32 one den))
                 (x f32x16 (v512-mul-f32 dx inv)) (y f32x16 (v512-mul-f32 dy inv)) (z f32x16 (v512-mul-f32 dz inv))
                 (sum f32x16 (v512-max-f32 one (v512-add-f32
                               (v512-add-f32 (v512-mul-f32 x x) (v512-mul-f32 y y)) (v512-mul-f32 z z))))
                 ;; Degree-9 Chebyshev interpolation of sqrt(2+t) at the ten
                 ;; roots of T10, converted to powers of t and rounded to f32.
                 (t0 f32x16 (v512-sub-f32 sum (v512-set1-f32 2.0)))
                 (t2 f32x16 (v512-mul-f32 t0 t0)) (t4 f32x16 (v512-mul-f32 t2 t2))
                 (p0 f32x16 (v512-fmadd-f32 t0 (v512-cast-i512->f32 (v512-set1-i32 0x3eb504f4)) (v512-cast-i512->f32 (v512-set1-i32 0x3fb504f3))))
                 (p1 f32x16 (v512-fmadd-f32 t0 (v512-cast-i512->f32 (v512-set1-i32 0x3c35011d)) (v512-cast-i512->f32 (v512-set1-i32 0xbd3502c2))))
                 (p2 f32x16 (v512-fmadd-f32 t0 (v512-cast-i512->f32 (v512-set1-i32 0x3a9f54ce)) (v512-cast-i512->f32 (v512-set1-i32 0xbb635950))))
                 (p3 f32x16 (v512-fmadd-f32 t0 (v512-cast-i512->f32 (v512-set1-i32 0x39269659)) (v512-cast-i512->f32 (v512-set1-i32 0xb9d694e6))))
                 (p4 f32x16 (v512-fmadd-f32 t0 (v512-cast-i512->f32 (v512-set1-i32 0x38512dca)) (v512-cast-i512->f32 (v512-set1-i32 0xb8f6b163))))
                 (hi f32x16 (v512-fmadd-f32 t4 p4 (v512-fmadd-f32 t2 p3 p2)))
                 (root f32x16 (v512-fmadd-f32 t4 hi (v512-fmadd-f32 t2 p1 p0))))
            (v512-storeu-f32! out (+ base j)
              (v512-mul-f32 (v512-mul-f32 scale root) (v512-cast-i512->f32 (v512-set1-i32 (- 0x3f800000 lift)))))
            (set! blocks (+ blocks 1)))))
      (set! j (+ j 16)))
    (if (< j m) (call-leaf g3-cdist-range (f32->f64 (bits->f32 ab)) (f32->f64 (bits->f32 bb))
                  (f32->f64 (bits->f32 cb)) bx by bz out base j m))
    (return blocks)))

;; Keep the scalar row inputs identical for full scalar rows and wide repairs.
(def- g3-cdist-repair ((ax (ptr f32)) (ay (ptr f32)) (az (ptr f32)) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (i i64) (base i64) (j i64) (end i64)) -> i64
  (return (call-leaf g3-cdist-range (f32->f64 (ptr-load-f32 ax i)) (f32->f64 (ptr-load-f32 ay i))
    (f32->f64 (ptr-load-f32 az i)) bx by bz out base j end)))

;; Walk each wide row, widening only rejected blocks and short tails.
(def- g3-cdist-wide ((ax (ptr f32)) (ay (ptr f32)) (az (ptr f32)) (bx (ptr f32)) (by (ptr f32)) (bz (ptr f32))
    (out (ptr f32 mut)) (n i64) (m i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (blocks i64 0))
    (while (< i n)
      (set! blocks (+ blocks (call-leaf g3-cdist-wide-row (f32->bits (ptr-load-f32 ax i))
                               (f32->bits (ptr-load-f32 ay i)) (f32->bits (ptr-load-f32 az i))
                               bx by bz out (* i m) m)))
      (set! i (+ i 1)))
    (return blocks)))

;; Pairwise n by m 3D distances; returns -1 before writes on any invalid descriptor or dimension.
(def v512_cdist3d_f32 ((n i64) (m i64) (f (ptr u8)) (flen i64)) -> i64
  (if (or (!= (call-leaf g3-check f flen 7 1) 0) (< n 0) (< m 0) (> n 268435456) (> m 268435456))
    (return -1))
  (if (or (!= (call-leaf g3-fit f 0 1 (* n m)) 0)
          (!= (call-leaf g3-fit f 1 4 n) 0) (!= (call-leaf g3-fit f 4 7 m) 0)) (return -1))
  (if (or (= n 0) (= m 0)) (return 0))
  (let-mv ((out (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 0 0))
    (let-mv ((ax (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 1 0))
      (let-mv ((ay (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 2 0))
        (let-mv ((az (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 3 0))
          (let-mv ((bx (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 4 0))
            (let-mv ((by (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 5 0))
              (let-mv ((bz (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 6 0))
                (if (>= m 16)
                  (if (cpu-has-avx512) (return (call-leaf g3-cdist-wide ax ay az bx by bz out n m))))
                (let ((i i64 0))
                  (while (< i n)
                    (call-leaf g3-cdist-repair ax ay az bx by bz out i (* i m) 0 m)
                    (set! i (+ i 1))))
                (return 0)))))))))

;; Dot one matrix row in f64, keeping the original addition order.
(def- g3-row ((mat (ptr f32)) (x f64) (y f64) (z f64) (b i64)) -> f64
  (return (f64+ (f64+ (f64* (f32->f64 (ptr-load-f32 mat b)) x)
                      (f64* (f32->f64 (ptr-load-f32 mat (+ b 1))) y))
                (f64+ (f64* (f32->f64 (ptr-load-f32 mat (+ b 2))) z)
                      (f32->f64 (ptr-load-f32 mat (+ b 3)))))))

;; Store one scalar coordinate, guarding zero homogeneous weight before division.
(def- g3-project ((mat (ptr f32)) (x f64) (y f64) (z f64) (w f64) (b i64)) -> f32
  (if (= (f64-eq w 0.0) 1) (return (bits->f32 0)))
  (return (call-leaf g3-round (f64/ (call-leaf g3-row mat x y z b) w))))

;; The scalar arm and wide repairs share a range loop over decoded pointers.
(def- g3-transform-range ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut))
    (xp (ptr f32)) (yp (ptr f32)) (zp (ptr f32)) (mat (ptr f32)) (i i64) (end i64) (mode i64)) -> i64
  (while (< i end)
    (let* ((x f64 (f32->f64 (ptr-load-f32 xp i))) (y f64 (f32->f64 (ptr-load-f32 yp i)))
           (z f64 (f32->f64 (ptr-load-f32 zp i))) (w f64 (if (= mode 1) (call-leaf g3-row mat x y z 12) 1.0)))
      (ptr-put-f32! ox i (call-leaf g3-project mat x y z w 0))
      (ptr-put-f32! oy i (call-leaf g3-project mat x y z w 4))
      (ptr-put-f32! oz i (call-leaf g3-project mat x y z w 8)))
    (set! i (+ i 1)))
  (return 0))

;; Transform packed rows with compensated arithmetic; rejected blocks are recomputed in f64.
(def- g3-transform-block ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32))
    (yp (ptr f32)) (zp (ptr f32)) (mat (ptr u32))
    (i i64) (mode i64)) -> i64 (attrs avx512)
  (let ((zero f32x16 (v512-setzero-f32)))
    ;; An identically zero weight row has defined zero outputs, even for giant points.
    (if (and (= mode 1)
             (= (bit-and (bit-or (bit-or (ptr-load-u32 mat 12) (ptr-load-u32 mat 13))
                                (bit-or (ptr-load-u32 mat 14) (ptr-load-u32 mat 15))) 0x7fffffff) 0))
      (progn (v512-storeu-f32! ox i zero) (v512-storeu-f32! oy i zero) (v512-storeu-f32! oz i zero) (return 1))))
  (let* ((x f32x16 (v512-loadu-f32 xp i)) (y f32x16 (v512-loadu-f32 yp i)) (z f32x16 (v512-loadu-f32 zp i))
         (abs-mask i32x16 (v512-set1-i32 0x7fffffff))
         (bound f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 x) abs-mask)) (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 y) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 z) abs-mask)))))
         (weight f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000))) (r i64 (+ 2 mode)))
    (if (> (f32->bits (v512-reduce-max-f32 bound)) 0x53800000) (return 0))
    (while (>= r 0)
      (let* ((k i64 (* r 4))
             (a i64 (ptr-load-u32 mat k)) (b i64 (ptr-load-u32 mat (+ k 1)))
             (c i64 (ptr-load-u32 mat (+ k 2))) (d i64 (ptr-load-u32 mat (+ k 3))))
        ;; Products are at most 2^80, so neither products nor the compensated sums overflow.
        (if (or (> (bit-and a 0x7fffffff) 0x53800000) (> (bit-and b 0x7fffffff) 0x53800000)
                (> (bit-and c 0x7fffffff) 0x53800000) (> (bit-and d 0x7fffffff) 0x53800000)) (return 0))
        (let* ((va f32x16 (v512-cast-i512->f32 (v512-set1-i32 a)))
               (vb f32x16 (v512-cast-i512->f32 (v512-set1-i32 b)))
               (p f32x16 (v512-mul-f32 va x)) (q f32x16 (v512-mul-f32 vb y))
               (pe f32x16 (v512-fmadd-f32 va x (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 p) (v512-set1-i32 0x80000000))))) (qe f32x16 (v512-fmadd-f32 vb y (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 q) (v512-set1-i32 0x80000000)))))
               ;; Recover product errors with FMA and addition errors with TwoSum.
               (pq f32x16 (v512-add-f32 p q)) (q0 f32x16 (v512-sub-f32 pq p))
               (eq f32x16 (v512-add-f32 (v512-sub-f32 p (v512-sub-f32 pq q0)) (v512-sub-f32 q q0)))
               (epq f32x16 (v512-add-f32 (v512-add-f32 pe qe) eq))
               (pmax f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 p) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 q) abs-mask))))
               (vc f32x16 (v512-cast-i512->f32 (v512-set1-i32 c)))
               (vd f32x16 (v512-cast-i512->f32 (v512-set1-i32 d)))
               (u f32x16 (v512-mul-f32 vc z)) (ue f32x16 (v512-fmadd-f32 vc z (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 u) (v512-set1-i32 0x80000000)))))
               (ud f32x16 (v512-add-f32 u vd)) (d0 f32x16 (v512-sub-f32 ud u))
               (ed f32x16 (v512-add-f32 (v512-sub-f32 u (v512-sub-f32 ud d0)) (v512-sub-f32 vd d0)))
               (eud f32x16 (v512-add-f32 ue ed))
               (sum f32x16 (v512-add-f32 pq ud)) (ud0 f32x16 (v512-sub-f32 sum pq))
               (es f32x16 (v512-add-f32 (v512-sub-f32 pq (v512-sub-f32 sum ud0)) (v512-sub-f32 ud ud0)))
               (row f32x16 (v512-add-f32 sum (v512-add-f32 (v512-add-f32 epq eud) es)))
               (largest f32x16 (v512-max-f32 pmax (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 u) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vd) abs-mask)))))
               (mag f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 row) abs-mask))))
          ;; The correction has O(u^2) error. Widen if cancellation amplifies it
          ;; or the weight can be zero. A zero numerator needs no correction when terms are zero.
          (if (= r 3)
            (progn
              (if (= (f32-gt (v512-reduce-max-f32 (v512-sub-f32
                               (v512-max-f32 (v512-mul-f32 largest (v512-cast-i512->f32 (v512-set1-i32 0x35800000))) (v512-cast-i512->f32 (v512-set1-i32 0x2b800000))) mag)) 0.0) 1)
                (return 0))
              (set! weight row))
            (progn
              (if (= (f32-gt (v512-reduce-max-f32 (v512-sub-f32 (v512-mul-f32 largest (v512-cast-i512->f32 (v512-set1-i32 0x35800000)))
                               (v512-max-f32 mag (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 weight) abs-mask))))) 0.0) 1) (return 0))
              (let ((value f32x16 (if (= mode 1) (v512-div-f32 row weight) row)))
                (cond ((= r 0) (v512-storeu-f32! ox i value))
                      ((= r 1) (v512-storeu-f32! oy i value))
                      (t (v512-storeu-f32! oz i value))))))))
      (set! r (- r 1)))
    (return 1)))

;; Process blocks once, continuing with the same f64 leaf on rejected blocks and tails.
(def- g3-transform-wide ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut))
    (xp (ptr f32)) (yp (ptr f32)) (zp (ptr f32)) (mat (ptr f32)) (n i64) (mode i64)) -> i64 (attrs avx512)
  (let-mv ((raw (ptr u32)) (_ i64)) (call-leaf g3-u32-ptr (ptr-addr mat))
    (let ((i i64 0) (blocks i64 0))
      (while (<= i (- n 16))
        (if (= (call-leaf g3-transform-block ox oy oz xp yp zp raw i mode) 1)
          (set! blocks (+ blocks 1))
          (call-leaf g3-transform-range ox oy oz xp yp zp mat i (+ i 16) mode))
        (set! i (+ i 16)))
      (if (< i n) (call-leaf g3-transform-range ox oy oz xp yp zp mat i n mode))
      (return blocks))))

;; Batched matrix transform. Nonnegative return is the number of AVX-512 blocks actually executed.
(def v512_transform4x4_f32 ((n i64) (mode i64) (f (ptr u8)) (flen i64)) -> i64
  (if (or (!= (call-leaf g3-check f flen 7 3) 0) (< n 0) (> n 268435456)
          (and (!= mode 0) (!= mode 1))) (return -1))
  (if (or (!= (call-leaf g3-fit f 0 6 n) 0) (!= (call-leaf g3-fit f 6 7 16) 0)) (return -1))
  (if (= n 0) (return 0))
  (let-mv ((ox (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 0 0))
    (let-mv ((oy (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 1 0))
      (let-mv ((oz (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 2 0))
        (let-mv ((xp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 3 0))
          (let-mv ((yp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 4 0))
            (let-mv ((zp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 5 0))
              (let-mv ((mat (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 6 0))
                (if (>= n 16)
                  (if (cpu-has-avx512) (return (call-leaf g3-transform-wide ox oy oz xp yp zp mat n mode))))
                (return (call-leaf g3-transform-range ox oy oz xp yp zp mat 0 n mode))))))))))

;; Safe scalar normalization uses f64 squares (all finite f32 squares fit), zero norm means identity.
(def- g3-quat-range ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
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
      (ptr-put-f32! ox i (call-leaf g3-round (f64+ (f64+ x (f64* d tx)) (f64- (f64* b tz) (f64* c ty)))))
      (ptr-put-f32! oy i (call-leaf g3-round (f64+ (f64+ y (f64* d ty)) (f64- (f64* c tx) (f64* a tz)))))
      (ptr-put-f32! oz i (call-leaf g3-round (f64+ (f64+ z (f64* d tz)) (f64- (f64* a ty) (f64* b tx))))))
    (set! i (+ i 1)))
  (return 0))

;; Rotate sixteen points using the scaled quaternion directly, with no per-lane square roots.
(def- g3-quat-block ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
    (zp (ptr f32)) (ap (ptr f32)) (bp (ptr f32)) (cp (ptr f32)) (dp (ptr f32))
    (i i64)) -> i64 (attrs avx512)
  (let* ((abs-mask i32x16 (v512-set1-i32 0x7fffffff))
         (x f32x16 (v512-loadu-f32 xp i)) (y f32x16 (v512-loadu-f32 yp i)) (z f32x16 (v512-loadu-f32 zp i))
         (largest f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 x) abs-mask)) (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 y) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 z) abs-mask)))))
         (mag-bits i32x16 (v512-cast-f32->i512 largest))
         (sign i32x16 (v512-set1-i32 0x80000000)))
    ;; Keep each nonzero point's max norm in [2^-50, 2^50]. Smaller components
    ;; can underflow only far below the error budget relative to that point.
    (if (> (f32->bits (v512-reduce-max-f32 largest)) 0x58800000) (return 0))
    (let* ((nonzero i32x16 (v512-sub-i32 (v512-setzero-i512) mag-bits))
           (below i32x16 (v512-sub-i32 mag-bits (v512-set1-i32 0x26800000)))
           (tiny i32x16 (v512-and-i512 sign (v512-and-i512 nonzero below))))
      (if (= (f32-gt (v512-reduce-max-f32 (v512-cast-i512->f32
                       (v512-or-i512 (v512-xor-i512 tiny sign) (v512-set1-i32 0x3f800000)))) 0.0) 1)
        (return 0)))
    (let* ((qa f32x16 (v512-loadu-f32 ap i)) (qb f32x16 (v512-loadu-f32 bp i))
           (qc f32x16 (v512-loadu-f32 cp i)) (qd f32x16 (v512-loadu-f32 dp i))
           ;; Clamp the exponent to [-126,126] and negate it in the biased encoding.
           ;; This power-of-two rescale is exact except for negligible underflow.
           (mag f32x16 (v512-max-f32 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 qa) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 qb) abs-mask)))
                                     (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 qc) abs-mask)) (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 qd) abs-mask)))))
           (clamp f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-set1-i32 0x800000)) (v512-min-f32 (v512-cast-i512->f32 (v512-set1-i32 0x7e800000)) mag)))
           (exp i32x16 (v512-and-i512 (v512-cast-f32->i512 clamp) (v512-set1-i32 0x7f800000)))
           (inv f32x16 (v512-cast-i512->f32 (v512-sub-i32 (v512-set1-i32 0x7f000000) exp)))
           (a f32x16 (v512-mul-f32 qa inv)) (b f32x16 (v512-mul-f32 qb inv))
           (c f32x16 (v512-mul-f32 qc inv)) (d f32x16 (v512-mul-f32 qd inv))
           (sq f32x16 (v512-add-f32 (v512-add-f32 (v512-mul-f32 a a) (v512-mul-f32 b b))
                                   (v512-add-f32 (v512-mul-f32 c c) (v512-mul-f32 d d))))
           ;; Every nonzero norm is at least 2^-46 after rescaling. The floor only changes zero.
           (factor f32x16 (v512-div-f32 (v512-cast-i512->f32 (v512-set1-i32 0x40000000)) (v512-max-f32 sq (v512-cast-i512->f32 (v512-set1-i32 0x27800000)))))
           (cx f32x16 (v512-sub-f32 (v512-mul-f32 b z) (v512-mul-f32 c y)))
           (cy f32x16 (v512-sub-f32 (v512-mul-f32 c x) (v512-mul-f32 a z)))
           (cz f32x16 (v512-sub-f32 (v512-mul-f32 a y) (v512-mul-f32 b x))))
      ;; Rotation is normwise stable even when one result component cancels to zero.
      (v512-storeu-f32! ox i (v512-fmadd-f32 factor (v512-add-f32 (v512-mul-f32 d cx)
        (v512-sub-f32 (v512-mul-f32 b cz) (v512-mul-f32 c cy))) x))
      (v512-storeu-f32! oy i (v512-fmadd-f32 factor (v512-add-f32 (v512-mul-f32 d cy)
        (v512-sub-f32 (v512-mul-f32 c cx) (v512-mul-f32 a cz))) y))
      (v512-storeu-f32! oz i (v512-fmadd-f32 factor (v512-add-f32 (v512-mul-f32 d cz)
        (v512-sub-f32 (v512-mul-f32 a cy) (v512-mul-f32 b cx))) z))
      (return 1))))

;; Process blocks once, continuing with the same f64 leaf on rejected blocks and tails.
(def- g3-quat-wide ((ox (ptr f32 mut)) (oy (ptr f32 mut)) (oz (ptr f32 mut)) (xp (ptr f32)) (yp (ptr f32))
    (zp (ptr f32)) (ap (ptr f32)) (bp (ptr f32)) (cp (ptr f32)) (dp (ptr f32)) (n i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (blocks i64 0))
    (while (<= i (- n 16))
      (if (= (call-leaf g3-quat-block ox oy oz xp yp zp ap bp cp dp i) 1)
        (set! blocks (+ blocks 1))
        (call-leaf g3-quat-range ox oy oz xp yp zp ap bp cp dp i (+ i 16)))
      (set! i (+ i 16)))
    (if (< i n) (call-leaf g3-quat-range ox oy oz xp yp zp ap bp cp dp i n))
    (return blocks)))

;; Batched quaternion normalization and rotation with safe zero-norm behavior.
(def v512_quat_rot_f32 ((n i64) (f (ptr u8)) (flen i64)) -> i64
  (if (or (!= (call-leaf g3-check f flen 10 3) 0) (< n 0) (> n 268435456)
          (!= (call-leaf g3-fit f 0 10 n) 0)) (return -1))
  (if (= n 0) (return 0))
  (let-mv ((ox (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 0 0))
    (let-mv ((oy (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 1 0))
      (let-mv ((oz (ptr f32 mut)) (_ i64)) (call-leaf g3-write-ptr (call-leaf g3-word f 2 0))
        (let-mv ((xp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 3 0))
          (let-mv ((yp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 4 0))
            (let-mv ((zp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 5 0))
              (let-mv ((ap (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 6 0))
                (let-mv ((bp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 7 0))
                  (let-mv ((cp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 8 0))
                    (let-mv ((dp (ptr f32)) (_ i64)) (call-leaf g3-read-ptr (call-leaf g3-word f 9 0))
                      (if (>= n 16)
                        (if (cpu-has-avx512)
                          (return (call-leaf g3-quat-wide ox oy oz xp yp zp ap bp cp dp n))))
                      (return (call-leaf g3-quat-range ox oy oz xp yp zp ap bp cp dp 0 n)))))))))))))

;; Scalar slab intersection divides differences directly in f64, never forming reciprocal infinity.
(def- g3-ray-slab ((lo0 (ptr f32)) (hi0 (ptr f32)) (bits i64) (i i64) (mode i64)) -> (values f64 f64)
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

;; Keep each ray/box span decoded and use the original x, y, z reduction order.
(def- g3-ray-range ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32)) (bx i64) (by i64) (bz i64) (i i64) (end i64) (mode i64)) -> i64
  (while (< i end)
    (let-mv ((xl f64) (xh f64))
      (call-leaf g3-ray-slab x0 x1 bx i mode)
      (let-mv ((yl f64) (yh f64))
        (call-leaf g3-ray-slab y0 y1 by i mode)
        (let-mv ((zl f64) (zh f64))
          (call-leaf g3-ray-slab z0 z1 bz i mode)
          ;; A face hit can reduce to -0 here, while the wide arm stores +0. Adding
          ;; +0 keeps the bit pattern independent of call size and of which arm ran.
          (let ((enter f64 (f64+ (f64-max (f64-max (f64-max 0.0 xl) yl) zl) 0.0))
                (leave f64 (f64-min (f64-min xh yh) zh)))
            (ptr-put-f32! out i (call-leaf g3-round (if (= (f64-lt leave enter) 1) -1.0 enter)))))))
    (set! i (+ i 1)))
  (return 0))

;; Intersect packed slabs directly and reconcile grazing or degenerate blocks in f64.
(def- g3-ray-block ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32))
    (bx i64) (by i64) (bz i64) (start-mode i64)) -> i64 (attrs avx512)
  (let* ((zero f32x16 (v512-setzero-f32)) (enter f32x16 zero)
         (leave f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x73800000)))
         (invalid f32x16 zero)
         (abs-mask i32x16 (v512-set1-i32 0x7fffffff))
         (sign i32x16 (v512-set1-i32 0x80000000)) (axis i64 0))
    (while (< axis 3)
      (let* ((i i64 (shr start-mode 1)) (mode i64 (bit-and start-mode 1))
             (bits i64 (if (= axis 0) bx (if (= axis 1) by bz)))
             (v0 f32x16 (if (= axis 0) (v512-loadu-f32 x0 i)
                         (if (= axis 1) (v512-loadu-f32 y0 i) (v512-loadu-f32 z0 i))))
             (v1 f32x16 (if (= axis 0) (v512-loadu-f32 x1 i)
                         (if (= axis 1) (v512-loadu-f32 y1 i) (v512-loadu-f32 z1 i))))
             (s0 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (bit-and bits 0xffffffff))))
             (s1 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr bits 32))))
             (o f32x16 (if (= mode 0) v0 s0)) (d f32x16 (if (= mode 0) v1 s1))
             (lo f32x16 (if (= mode 0) s0 v0)) (hi f32x16 (if (= mode 0) s1 v1))
             (db i32x16 (v512-and-i512 (v512-cast-f32->i512 d) abs-mask))
             (largest f32x16 (v512-max-f32 (v512-cast-i512->f32 db)
                               (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 o) abs-mask))
                                 (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 lo) abs-mask))
                                               (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 hi) abs-mask))))))
             (parallel f32x16 zero))
        ;; The raw magnitude bounds keep all deltas and quotients finite.
        (if (> (f32->bits (v512-reduce-max-f32 largest)) 0x58800000) (return 0))
        (if (< (bit-and (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32 (v512-or-i512 db sign))))
                        0x7fffffff) 0x26800000)
          (let* ((minus i32x16 (v512-sub-i32 (v512-setzero-i512) db))
                 (small i32x16 (v512-sub-i32 db (v512-set1-i32 0x26800000)))
                 (tiny-sign i32x16 (v512-and-i512 (v512-and-i512 minus small) sign))
                 (one-bits i32x16 (v512-set1-i32 0x3f800000)))
            ;; Only nonzero tiny directions need f64. Encode a sign test as +/-1.
            (if (= (f32-gt (v512-reduce-max-f32 (v512-cast-i512->f32
                             (v512-or-i512 (v512-xor-i512 tiny-sign sign) one-bits))) 0.0) 1)
              (return 0))
            (set! parallel (v512-max-f32 zero (v512-cast-i512->f32
                              (v512-or-i512 (v512-and-i512 minus sign) one-bits))))
            (set! d (v512-add-f32 d parallel))))
        (let* ((da f32x16 (v512-sub-f32 lo o)) (db f32x16 (v512-sub-f32 hi o))
               (inv f32x16 (v512-div-f32 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000)) d))
               (a f32x16 (v512-mul-f32 da inv)) (b f32x16 (v512-mul-f32 db inv))
               (pad f32x16 (v512-mul-f32 parallel (v512-cast-i512->f32 (v512-set1-i32 0x73000000))))
               (outside f32x16 (v512-max-f32 da (v512-sub-f32 zero db))))
          ;; Parallel axes impose no interval; outside and inverted slabs mark a lane as a miss.
          (set! invalid (v512-max-f32 invalid (v512-max-f32 (v512-sub-f32 lo hi) (v512-mul-f32 parallel outside))))
          (set! enter (v512-max-f32 enter (v512-sub-f32 (v512-min-f32 a b) pad)))
          (set! leave (v512-min-f32 leave (v512-add-f32 (v512-max-f32 a b) pad)))))
      (set! axis (+ axis 1)))
    (let* ((one f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000)))
           (gap f32x16 (v512-sub-f32 leave enter))
           (ls f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 leave) abs-mask)))
           (gs f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 gap) abs-mask)))
           (tol f32x16 (v512-max-f32 (v512-cast-i512->f32 (v512-set1-i32 0x00800000))
                         (v512-mul-f32 (v512-cast-i512->f32 (v512-set1-i32 0x358637bd)) (v512-max-f32 enter ls)))))
      ;; Widen only when the rounded slabs cannot order the two endpoints reliably.
      (if (= (f32-ge (v512-reduce-max-f32 (v512-sub-f32 tol gs)) 0.0) 1) (return 0))
      (let* ((bad i32x16 (v512-sub-i32 (v512-setzero-i512)
                           (v512-and-i512 (v512-cast-f32->i512 invalid) abs-mask)))
             (direction i32x16 (v512-and-i512 (v512-or-i512 bad (v512-cast-f32->i512 gap)) sign))
             (hit f32x16 (v512-max-f32 zero (v512-cast-i512->f32 (v512-or-i512 direction (v512-cast-f32->i512 one)))))
             (result f32x16 (v512-fmadd-f32 enter hit (v512-sub-f32 hit one))))
        (v512-storeu-f32! out (shr start-mode 1) result))
      (return 1))))

;; Two broadcast f32 bit patterns occupy one word; no stack vector or fenv is involved.
(def- g3-ray-pack ((f (ptr u8)) (slot i64)) -> i64
  (let-mv ((lo (ptr u32)) (_ i64)) (call-leaf g3-u32-ptr (call-leaf g3-word f slot 0))
    (let-mv ((hi (ptr u32)) (_ i64)) (call-leaf g3-u32-ptr (call-leaf g3-word f (+ slot 3) 0))
      (return (bit-or (shl (ptr-load-u32 hi 0) 32) (ptr-load-u32 lo 0))))))

;; Walk wide blocks, reusing the same varying operands and broadcasts for repairs.
(def- g3-ray-wide ((out (ptr f32 mut)) (x0 (ptr f32)) (y0 (ptr f32)) (z0 (ptr f32))
    (x1 (ptr f32)) (y1 (ptr f32)) (z1 (ptr f32)) (bx i64) (by i64) (bz i64) (n i64) (mode i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (blocks i64 0))
    (while (<= i (- n 16))
      (if (= (call-leaf g3-ray-block out x0 y0 z0 x1 y1 z1 bx by bz (+ (* i 2) mode)) 1)
        (set! blocks (+ blocks 1))
        (call-leaf g3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz i (+ i 16) mode))
      (set! i (+ i 16)))
    (if (< i n) (call-leaf g3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz i n mode))
    (return blocks)))

;; Slab intersections in either broadcast mode. Returns actual SIMD block count, or -1 on invalid spans.
(def v512_ray_aabb_f32 ((n i64) (mode i64) (f (ptr u8)) (flen i64)) -> i64
  (if (or (!= (call-leaf g3-check f flen 13 1) 0) (< n 0) (> n 268435456)
          (and (!= mode 0) (!= mode 1))) (return -1))
  (if (or (!= (call-leaf g3-fit f 0 1 n) 0)
          (!= (call-leaf g3-fit f 1 7 (if (= mode 0) n 1)) 0)
          (!= (call-leaf g3-fit f 7 13 (if (= mode 0) 1 n)) 0)) (return -1))
  (if (= n 0) (return 0))
  (let ((varying i64 (if (= mode 0) 1 7)) (broadcast i64 (if (= mode 0) 7 1)))
    (let-mv ((out (ptr f32 mut)) (_ i64))
      (call-leaf g3-write-ptr (call-leaf g3-word f 0 0))
      (let-mv ((x0 (ptr f32)) (_ i64))
        (call-leaf g3-read-ptr (call-leaf g3-word f varying 0))
        (let-mv ((y0 (ptr f32)) (_ i64))
          (call-leaf g3-read-ptr (call-leaf g3-word f (+ varying 1) 0))
          (let-mv ((z0 (ptr f32)) (_ i64))
            (call-leaf g3-read-ptr (call-leaf g3-word f (+ varying 2) 0))
            (let-mv ((x1 (ptr f32)) (_ i64))
              (call-leaf g3-read-ptr (call-leaf g3-word f (+ varying 3) 0))
              (let-mv ((y1 (ptr f32)) (_ i64))
                (call-leaf g3-read-ptr (call-leaf g3-word f (+ varying 4) 0))
                (let-mv ((z1 (ptr f32)) (_ i64))
                  (call-leaf g3-read-ptr (call-leaf g3-word f (+ varying 5) 0))
                  (let ((bx i64 (call-leaf g3-ray-pack f broadcast))
                        (by i64 (call-leaf g3-ray-pack f (+ broadcast 1)))
                        (bz i64 (call-leaf g3-ray-pack f (+ broadcast 2))))
                    (if (>= n 16)
                      (if (cpu-has-avx512)
                        (return (call-leaf g3-ray-wide out x0 y0 z0 x1 y1 z1 bx by bz n mode))))
                    (return (call-leaf g3-ray-range out x0 y0 z0 x1 y1 z1 bx by bz 0 n mode))))))))))))
