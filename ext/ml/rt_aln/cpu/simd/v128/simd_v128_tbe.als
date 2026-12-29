;;; Portable embedding-table kernels in freestanding Typed Alien-S: SSE2 on x86-64, NEON on AArch64.
;;; Build with --allow-fp-simd --verify-ir. No heap, libc, mutable state, or environment lookup. Pass the
;;; by-value mode from v128_tbe_init to each kernel (e.g. init(1) for ALIEN_NO_SIMD=1). Only mode 1 enables SIMD.
;;;
;;; A buffer holds total rows of dim elements. The table is [base, base + rows), and i64 indices are relative to base.
;;; All counts and dimensions are in [0, 2^30]. Required pointers are non-null, even for empty calls. Every declared
;;; byte range must fit before any operand access, and no output may overlap another operand. Offsets and used indices
;;; are validated before any write, even for zero-width rows. Returns -1 on invalid arguments, otherwise 0. Callers
;;; supply live buffers of the declared sizes and keep offsets/indices stable; no alignment or row padding is needed.
;;; Split independent bags or disjoint update rows between threads; repeated indices are processed in input order.
;;;
;;; Pooling and scatter-add preserve index order. Products and sums round separately on both architectures. Adagrad
;;; groups the f32 squares into four lanes before reduction; its f32 sum can overflow even when the mean would fit
;;; (e.g. 32 gradients of 1e19). With masked exceptions this gives an infinite accumulator. The initial lr/(sqrt+eps)
;;; can raise FE_OVERFLOW before the per-element division fallback. Data containing NaN/Inf, or a negative accumulator
;;; that is used by sqrt, can also raise FP exceptions. Nonfinite scalar parameters are rejected using integer bits.

;; A valid empty span overlaps nothing. A wrapping span is invalid even when the other span is empty.
(def v128_tbe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u< (+ a (- an 1)) a)) (and (!= bn 0) (u< (+ b (- bn 1)) b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Baseline SIMD is available on both architectures. A nonzero caller policy disables SIMD.
(def v128_tbe_init ((disable i64)) -> i64 (return (if (= disable 0) 1 0)))

;; Only the initialized SIMD value enables vector code; zero and other values select scalar.
(def v128_tbe_has_simd ((mode i64)) -> i64 (return (if (= mode 1) 1 0)))

;; Checks the range in element units before any conversion to bytes. A last byte of UINT64_MAX is valid.
(def- v1t-span-ok ((p u64) (n i64) (shift i64)) -> i64
  (if (= n 0) (return 1))
  (let ((room u64 (bit-not p)) (last u64 (- (shl 1 shift) 1)))
    (return (if (and (u>= room last) (u<= (- n 1) (shr (- room last) shift))) 1 0))))

;; Validates the table layout and count without overflowing any element-count product.
(def- v1t-shape-ok ((total i64) (base i64) (rows i64) (dim i64) (n i64)) -> i64
  (return (if (and (u<= total 1073741824) (u<= base total) (u<= rows (- total base))
                   (u<= dim 1073741824) (u<= n 1073741824)) 1 0)))

;; Validates just the indices the operation consumes. Unsigned comparison also rejects negative indices.
(def- v1t-indices-ok ((idx (ptr i64)) (lo i64) (hi i64) (rows i64)) -> i64
  (while (< lo hi)
    (if (u>= (ptr-load-i64 idx lo) rows) (return 0))
    (set! lo (+ lo 1)))
  (return 1))

;; Full declared extents, including unused table rows, indices, optional weights, and the last offset.
(def- v1t-fwd-ok ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64) (shift i64)
                  (out i64) (tab i64) (idx (ptr i64)) (off (ptr i64)) (psw i64)) -> i64
  (if (or (= (call-leaf v1t-shape-ok total base rows dim bags) 0) (u> nidx 1073741824) (u> mean 1)
          (= out 0) (= tab 0) (ptr-null? idx) (ptr-null? off))
    (return 0))
  (let ((on i64 (* bags dim)) (tn i64 (* total dim)) (fn i64 (+ bags 1))
        (ip i64 (ptr-addr idx)) (fp i64 (ptr-addr off)))
    (if (or (= (call-leaf v1t-span-ok out on 2) 0) (= (call-leaf v1t-span-ok tab tn shift) 0)
            (= (call-leaf v1t-span-ok ip nidx 3) 0) (= (call-leaf v1t-span-ok fp fn 3) 0)
            (and (!= psw 0) (= (call-leaf v1t-span-ok psw nidx 2) 0)))
      (return 0))
    (let ((ob i64 (shl on 2)))
      (if (or (= (call-leaf v128_tbe_check_overlap out ob tab (shl tn shift)) 1)
              (= (call-leaf v128_tbe_check_overlap out ob ip (shl nidx 3)) 1)
              (= (call-leaf v128_tbe_check_overlap out ob fp (shl fn 3)) 1)
              (and (!= psw 0) (= (call-leaf v128_tbe_check_overlap out ob psw (shl nidx 2)) 1)))
        (return 0))))
  (let ((b i64 0) (prev i64 0))
    (while (<= b bags)
      (let ((v i64 (ptr-load-i64 off b)))
        (if (< v prev) (return 0))
        (set! prev v))
      (set! b (+ b 1)))
    (if (> prev nidx) (return 0))
    (return (call-leaf v1t-indices-ok idx (ptr-load-i64 off 0) prev rows))))

;; Full declared extents shared by scatter-add and Adagrad. A null acc denotes scatter-add only.
(def- v1t-update-ok ((total i64) (base i64) (rows i64) (dim i64) (n i64) (w i64) (acc i64) (g i64)
                     (idx (ptr i64))) -> i64
  (if (or (= (call-leaf v1t-shape-ok total base rows dim n) 0) (= w 0) (= g 0) (ptr-null? idx))
    (return 0))
  (let ((wn i64 (* total dim)) (gn i64 (* n dim)) (ip i64 (ptr-addr idx)))
    (if (or (= (call-leaf v1t-span-ok w wn 2) 0) (= (call-leaf v1t-span-ok g gn 2) 0)
            (= (call-leaf v1t-span-ok ip n 3) 0) (and (!= acc 0) (= (call-leaf v1t-span-ok acc total 2) 0)))
      (return 0))
    (let ((wb i64 (shl wn 2)) (gb i64 (shl gn 2)) (ib i64 (shl n 3)) (ab i64 (shl total 2)))
      (if (or (= (call-leaf v128_tbe_check_overlap w wb g gb) 1)
              (= (call-leaf v128_tbe_check_overlap w wb ip ib) 1)
              (and (!= acc 0)
                   (or (= (call-leaf v128_tbe_check_overlap acc ab w wb) 1)
                       (= (call-leaf v128_tbe_check_overlap acc ab g gb) 1)
                       (= (call-leaf v128_tbe_check_overlap acc ab ip ib) 1))))
        (return 0))))
  (return (call-leaf v1t-indices-ok idx 0 n rows)))

;; Exclusive bound of the four-lane loops.
(def- v1t-vector-end ((n i64) (mode i64)) -> i64
  (return (if (= mode 1) (bit-and n -4) 0)))

;; Factor for a sum or an index-count mean. A bag with no indices produces zeros.
(def- v1t-factor ((mean i64) (n i64)) -> f32
  (if (or (= mean 0) (< n 2)) (return 1.0))
  (return (f32/ 1.0 (i64->f32 n))))

;; Accumulates a bag four columns at a time in registers, then visits the final 0..3 columns.
(def- v1t-pool-f32 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64)
                   (e i64) (psw (ptr f32)) (end i64) (f f32)) -> i64
  (let ((c i64 0) (vf v128 (v128-splat-f32 f)))
    (while (< c end)
      (let ((k i64 s) (sum v128 (v128-splat-f32 0.0)) (w v128 (v128-splat-f32 1.0)))
        (while (< k e)
          (if (not (ptr-null? psw)) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
          (let ((v v128 (ptr-load-v128 tab (+ (+ org (* (ptr-load-i64 idx k) dim)) c))))
            (set! sum (v128-f32x4-add sum (v128-f32x4-mul v w))))
          (set! k (+ k 1)))
        (ptr-put-v128! out (+ o c) (v128-f32x4-mul sum vf)))
      (set! c (+ c 4)))
    (while (< c dim)
      (let ((k i64 s) (sum f32 0.0) (w f32 1.0))
        (while (< k e)
          (if (not (ptr-null? psw)) (set! w (ptr-load-f32 psw k)))
          (let ((v f32 (ptr-load-f32 tab (+ (+ org (* (ptr-load-i64 idx k) dim)) c))))
            (set! sum (f32+ sum (f32* v w))))
          (set! k (+ k 1)))
        (ptr-put-f32! out (+ o c) (f32* sum f)))
      (set! c (+ c 1)))
    (return 0)))

;; The packed load is exactly 8 bytes, even for a row of width four or the final full group in an odd-width row.
(def- v1t-pool-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (dim i64) (org i64) (idx (ptr i64)) (s i64)
                    (e i64) (psw (ptr f32)) (end i64) (f f32)) -> i64
  (let ((c i64 0) (vf v128 (v128-splat-f32 f)))
    (while (< c end)
      (let ((k i64 s) (sum v128 (v128-splat-f32 0.0)) (w v128 (v128-splat-f32 1.0)))
        (while (< k e)
          (if (not (ptr-null? psw)) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
          (let* ((r i64 (+ (+ org (* (ptr-load-i64 idx k) dim)) c))
                 (bits i64 (call-leaf v1t-packed tab r))
                 (v v128 (v128-bf16x4->f32x4 (v128-splat-i64 bits))))
            (set! sum (v128-f32x4-add sum (v128-f32x4-mul v w))))
          (set! k (+ k 1)))
        (ptr-put-v128! out (+ o c) (v128-f32x4-mul sum vf)))
      (set! c (+ c 4)))
    (while (< c dim)
      (let ((k i64 s) (sum f32 0.0) (w f32 1.0))
        (while (< k e)
          (if (not (ptr-null? psw)) (set! w (ptr-load-f32 psw k)))
          (let ((v f32 (bits->f32 (shl (ptr-load-u16 tab (+ (+ org (* (ptr-load-i64 idx k) dim)) c)) 16))))
            (set! sum (f32+ sum (f32* v w))))
          (set! k (+ k 1)))
        (ptr-put-f32! out (+ o c) (f32* sum f)))
      (set! c (+ c 1)))
    (return 0)))

;; Loads four BF16 elements at the checked byte address. Only that eight-byte span is read.
(def- v1t-packed ((tab (ptr u16)) (r i64)) -> i64
  (let-mv ((packed (ptr u64)) (unused i64)) (call-leaf v1t-packed-address tab r)
    (return (ptr-load-u64 packed 0))))

;; Retypes the address of a four-element group, without introducing an alignment requirement.
(def- v1t-packed-address ((tab (ptr u16)) (r i64)) -> (values (ptr u64) i64)
  (return (values (+ (ptr-addr tab) (* 2 r)) 0)))

;; Pools an f32 table by CSR offsets. A null psw means unit weights; mean divides by the number of indices.
(def v128_tbe_fwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64)
                       (out (ptr f32 mut)) (tab (ptr f32)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32)) (mode i64)) -> i64
  (if (= (call-leaf v1t-fwd-ok total base rows dim bags nidx mean 2 (ptr-addr out) (ptr-addr tab) idx off (ptr-addr psw)) 0)
    (return -1))
  (if (= dim 0) (return 0))
  (let ((b i64 0) (org i64 (* base dim)) (end i64 (call-leaf v1t-vector-end dim mode)))
    (while (< b bags)
      (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1))) (f f32 (call-leaf v1t-factor mean (- e s))))
        (call-leaf v1t-pool-f32 out (* b dim) tab org dim idx s e psw end f))
      (set! b (+ b 1)))
    (return 0)))

;; Same pooling operation for BF16 storage. BF16 widens exactly to f32 before multiplication.
(def v128_tbe_fwd_bf16 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64)
                        (out (ptr f32 mut)) (tab (ptr u16)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32)) (mode i64)) -> i64
  (if (= (call-leaf v1t-fwd-ok total base rows dim bags nidx mean 1 (ptr-addr out) (ptr-addr tab) idx off (ptr-addr psw)) 0)
    (return -1))
  (if (= dim 0) (return 0))
  (let ((b i64 0) (org i64 (* base dim)) (end i64 (call-leaf v1t-vector-end dim mode)))
    (while (< b bags)
      (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1))) (f f32 (call-leaf v1t-factor mean (- e s))))
        (call-leaf v1t-pool-bf16 out (* b dim) tab dim org idx s e psw end f))
      (set! b (+ b 1)))
    (return 0)))

;; Bitwise validation accepts both signs of zero for nonnegative parameters, without evaluating an sNaN.
(def- v1t-scalar-ok ((bits i64)) -> i64
  (let ((mag i64 (bit-and bits 2147483647)))
    (return (if (or (= mag 0) (and (= (bit-and bits 2147483648) 0) (< mag 2139095040))) 1 0))))

;; Sums g'^2 in four independent lanes and a scalar tail, where g' includes weight decay when enabled.
(def- v1t-norm ((g (ptr f32)) (go i64) (w (ptr f32)) (wo i64) (n i64) (decay i64) (end i64) (wd f32)) -> f32
  (let ((i i64 0) (vd v128 (v128-splat-f32 wd))
        (sum v128 (v128-splat-f32 0.0)) (tail f32 0.0))
    (while (< i end)
      (let ((v v128 (ptr-load-v128 g (+ go i))))
        (if (!= decay 0) (set! v (v128-f32x4-add v (v128-f32x4-mul (ptr-load-v128 w (+ wo i)) vd))))
        (set! sum (v128-f32x4-add sum (v128-f32x4-mul v v))))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))))
        (if (!= decay 0) (set! v (f32+ v (f32* (ptr-load-f32 w (+ wo i)) wd))))
        (set! tail (f32+ tail (f32* v v))))
      (set! i (+ i 1)))
    (return (if (= end 0) tail (f32+ (v128-reduce-add-f32 sum) tail)))))

;; Detects the exact zero-gradient no-op separately from nonzero gradients whose squares underflow.
(def- v1t-nonzero ((g (ptr f32)) (go i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (bit-and (f32->bits (ptr-load-f32 g (+ go i))) 2147483647) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Updates w by the already-computed shared step. Separate arithmetic matches SSE2 even on NEON.
(def- v1t-step ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (end i64) (wd f32) (step f32)) -> i64
  (let ((i i64 0) (vd v128 (v128-splat-f32 wd)) (vs v128 (v128-splat-f32 step)))
    (while (< i end)
      (let ((v v128 (ptr-load-v128 g (+ go i))) (x v128 (ptr-load-v128 w (+ wo i))))
        (if (!= decay 0) (set! v (v128-f32x4-add v (v128-f32x4-mul x vd))))
        (ptr-put-v128! w (+ wo i) (v128-f32x4-add x (v128-f32x4-mul v vs))))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (!= decay 0) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32+ x (f32* v step))))
      (set! i (+ i 1)))
    (return 0)))

;; If the shared step overflowed or is subnormal or zero, it has lost digits: divide each gradient first.
(def- v1t-step-divide ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (wd f32)
                       (lr f32) (denom f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (!= decay 0) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32- x (f32* lr (f32/ v denom)))))
      (set! i (+ i 1)))
    (return 0)))

;; Updates one accumulator and then its row, or skips an exact zero gradient when decay is disabled.
(def- v1t-ada-row ((w (ptr f32 mut)) (acc (ptr f32 mut)) (g (ptr f32)) (r i64) (j i64) (dim i64)
                   (decay i64) (end i64) (inv f32) (lr f32) (eps f32) (wd f32)) -> i64
  (let* ((d i64 (* r dim)) (sq f32 (call-leaf v1t-norm g j w d dim decay end wd)))
    (if (and (= decay 0) (= (bit-and (f32->bits sq) 2147483647) 0) (= (call-leaf v1t-nonzero g j dim) 0))
      (return 0))
    (let* ((a f32 (f32+ (ptr-load-f32 acc r) (f32* sq inv))) (denom f32 (f32+ (f32-sqrt a) eps))
           (step f32 (f32/ lr denom)) (mag i64 (bit-and (f32->bits step) 2147483647)))
      (ptr-put-f32! acc r a)
      (if (or (= mag 2139095040) (and (< mag 8388608) (!= (bit-and (f32->bits lr) 2147483647) 0)))
        (return (call-leaf v1t-step-divide w d g j dim decay wd lr denom)))
      (return (call-leaf v1t-step w d g j dim decay end wd (f32-neg step))))))

;; Applies one rowwise Adagrad step per index. lr and wd must be finite and nonnegative; eps must be finite and > 0.
(def v128_tbe_adagrad_bwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (w (ptr f32 mut)) (acc (ptr f32 mut))
                               (grad (ptr f32)) (idx (ptr i64)) (lr f32) (eps f32) (wd f32) (mode i64)) -> i64
  (let ((lrb i64 (f32->bits lr)) (eb i64 (f32->bits eps)) (wdb i64 (f32->bits wd)))
    (if (or (ptr-null? acc) (= (call-leaf v1t-scalar-ok lrb) 0) (= (call-leaf v1t-scalar-ok eb) 0)
            (= (bit-and eb 2147483647) 0) (= (call-leaf v1t-scalar-ok wdb) 0)
            (= (call-leaf v1t-update-ok total base rows dim n (ptr-addr w) (ptr-addr acc) (ptr-addr grad) idx) 0))
      (return -1))
    (if (or (= dim 0) (= n 0)) (return 0))
    (let ((k i64 0) (end i64 (call-leaf v1t-vector-end dim mode))
          (inv f32 (f32/ 1.0 (i64->f32 dim))) (decay i64 (bit-and wdb 2147483647)))
      (while (< k n)
        (call-leaf v1t-ada-row w acc grad (+ base (ptr-load-i64 idx k)) (* k dim) dim decay end inv lr eps wd)
        (set! k (+ k 1)))
      (return 0))))

;; Scatter-adds one row with no unnecessary multiply or arithmetic on inactive lanes.
(def- v1t-scatter-row ((dst (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64) (dim i64) (end i64)) -> i64
  (let ((i i64 0))
    (while (< i end)
      (ptr-put-v128! dst (+ d i) (v128-f32x4-add (ptr-load-v128 dst (+ d i)) (ptr-load-v128 src (+ s i))))
      (set! i (+ i 4)))
    (while (< i dim)
      (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i)) (ptr-load-f32 src (+ s i))))
      (set! i (+ i 1)))
    (return 0)))

;; Adds each source row to dst[base + idx[k]], in input order even if the same row occurs more than once.
(def v128_scatter_add_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (dst (ptr f32 mut)) (src (ptr f32))
                           (idx (ptr i64)) (mode i64)) -> i64
  (if (= (call-leaf v1t-update-ok total base rows dim n (ptr-addr dst) 0 (ptr-addr src) idx) 0) (return -1))
  (if (= dim 0) (return 0))
  (let ((k i64 0) (end i64 (call-leaf v1t-vector-end dim mode)))
    (while (< k n)
      (call-leaf v1t-scatter-row dst (* (+ base (ptr-load-i64 idx k)) dim) src (* k dim) dim end)
      (set! k (+ k 1)))
    (return 0)))
