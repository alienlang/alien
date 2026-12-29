;;; ext/ml/rt_aln/cpu/simd/simd_v512_vnni_q4.als -- AVX-512 VNNI GEMM and GEMV over GGML Q4_0 and Q8_0 weights
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no heap, no libc and no constant pool. Build with --allow-fp-simd.
;;;
;;;   v512_q4_0_gemm_q8a   C[m,n] = A[m,k] * W[n,k]^T with Q8_0 rows in A. v512_q8_0_gemm_q8a takes Q8_0 weights.
;;;   v512_q4_0_gemv_f32   y[n] = W[n,k] * x[k], f32 x. v512_q8_0_gemv_f32 is the same for Q8_0 weights.
;;;
;;; Every kernel checks (cpu-has-avx512-vnni). Without that, or with ALIEN_NO_AVX512=1 in the environment at the first
;;; call, it runs a 128-bit path that needs only SSE2. v512_vnni_active returns 1 when the 512-bit path is in use.
;;;
;;; Weight rows are contiguous runs of ceil(k / 32) blocks, each a scale and 32 weights:
;;;   Q4_0  16 bytes; byte i holds weight i in its low nibble and weight 16 + i in its high nibble, both biased by 8.
;;;   Q8_0  32 signed bytes.
;;; The scale is binary16 (18 and 34 byte blocks) when `wide` is 0 and binary32 (20 and 36) when it is 1. In a GEMM bit
;;; 0 of `wide` is the width of W's scales and bit 1 that of A's. Weights and activations past k in the last block are
;;; ignored, whatever their scale. C, x and y are dense row-major f32; ldc counts elements. No address needs alignment.
;;;
;;; Every buffer comes with its length in bytes. The result is 0, or -1 for a dimension or stride outside [0, 2^30],
;;; ldc shorter than a row, a bad `wide`, a null buffer, a negative length, a buffer too short for the shape, or an
;;; output or workspace that overlaps the other or an input. Every argument is checked before anything is written, even
;;; for an empty product: m = 0 or n = 0 then writes nothing and k = 0 stores zeros. The bound on dimensions keeps
;;; every size and byte offset below 2^63. v512_vnni_check_overlap makes the overlap test for whole buffers. A and W
;;; may share bytes.
;;;
;;; ws holds v512_vnni_ws_bytes() bytes that no other running call uses. Its contents need not be set.
;;;
;;; Numerics, in the default rounding and subnormal modes:
;;;   GEMM  Each block's integer dot product d is exact, and so is d times the activation scale in f64. That product
;;;         times the weight scale is rounded once, added in block order to an f64 sum, and the sum is rounded to f32. No
;;;         finite scale can overflow or vanish on the way. A block with d = 0 adds nothing, even if a scale is infinite
;;;         or NaN. Both paths give the same bits, and so does any split of m or n across calls.
;;;   GEMV  Sums weight * x in f32 over at most 8 weights of a block (all 32 on the 128-bit path). Everything after that has
;;;         f64's reach: the 128-bit path adds scale times each such sum to an f64, and the 512-bit path keeps with each
;;;         lane's f32 sum what its additions round away, then adds both to an f64 at the end of a slab of 4,096 depths.
;;;         Slabs add up in f64 and the result is rounded to f32 once. So small terms count however large k is: for every
;;;         k, the error of a normal f32 result is at most 2^-21 times the sum of |scale * weight * x|. The two paths can
;;;         differ in the last bits. A row whose result is not finite or is below 2^-80, where f32 steps can overflow or
;;;         lose bits, runs again in f64 throughout, and blocks whose sum is 0 then add nothing.
;;;
;;; How VPDPBUSD fits: it multiplies unsigned by signed bytes. The packed weight byte is 16 * nibble for Q4_0 and
;;; weight + 128 for Q8_0, so both are unsigned with a bias of 128, and a block's sum without the bias is at most 2^19.
;;; Starting each sum at -128 * (sum of the block's activations) removes the bias exactly, without any sign handling in
;;; the loop. A Q4_0 sum is 16 times the dot product, and a division of the activation scale by 16 takes that back.

;; ---- Argument checks ----

;; Workspace, from the first multiple of 64 bytes. A GEMM uses
;;   0        f64 sums of up to 128 x 256 cells, in tiles of 4 x 32
;;   262144   packed weight bytes: 8 panels of 32 rows by 128 depths
;;   294912   their f64 scales: 8 panels of 4 blocks by 32 rows
;;   303104   packed activations: 4 rows by 4 blocks, each block 32 bytes repeated across a vector, a start and a scale
;;   313344   f32 scales of up to 128 blocks
;;   313920   one block of activations with zeros past k
;;   313984   the problem, as i64: k, address of A or x, bytes of an A row, address of W, bytes of a W row, q4, wide, ldc,
;;            bytes of an A block, bytes of a W block, address of C or y; then the GEMM block being computed: first
;;            row, rows, first column, columns, first depth block of the slab, and row or column being packed
;; and a GEMV uses
;;   0        x in the order of a weight row's bytes (20,480 bytes), or a zero-padded copy of x
;;   20480    one f32 scale per vector lane
;;   32768    f64 sums of up to 2,048 rows
;;   313344   f32 scales, as above
;;   313920   the f32 sums of 16 lanes
;;   313984   the problem, as above; then in slot 11 the first row of the batch being computed, in 12 its rows, in 15 the
;;            first depth block of the slab and in 16 the row within the batch
;; Inner leaves take the aligned workspace as an address and read the problem there. --verify-ir analyzes a leaf again
;; for each state its callers can be in, so arguments and loop counters that it can bound would multiply that work.

;; Bytes of workspace that every kernel requires.
(def v512_vnni_ws_bytes () -> i64
  (return 314240))

;; 1 when the kernels use AVX-512 VNNI in this process, 0 when they use the 128-bit path.
(def v512_vnni_active () -> i64
  (return (if (cpu-has-avx512-vnni) 1 0)))

;; 1 when both sizes are in [0, 2^30].
(def- in_range ((x i64) (y i64)) -> i64
  (return (if (or (u> x 1073741824) (u> y 1073741824)) 0 1)))

;; Bytes from the first to the last of `rows` rows of `cols` units, ld >= cols units apart. Dimensions that passed
;; in_range keep it below 2^62.
(def- span ((rows i64) (cols i64) (ld i64)) -> i64
  (return (if (or (= rows 0) (= cols 0)) 0 (+ (* (- rows 1) ld) cols))))

;; 1 when no buffer is null, no length is negative and ws is long enough.
(def- buffers_ok ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64) (ws (ptr u8)) (sl i64)) -> i64
  (if (or (ptr-null? a) (ptr-null? w) (ptr-null? c) (ptr-null? ws)) (return 0))
  (return (if (or (< al 0) (< wl 0) (< cl 0) (< sl 314240)) 0 1)))

;; 1 when neither span wraps around 2^64 and the pn bytes at p and the qn bytes at q share none.
(def- apart ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (if (or (and (!= pn 0) (u> (- pn 1) (bit-not p)))
          (and (!= qn 0) (u> (- qn 1) (bit-not q)))) (return 0))
  (if (or (= pn 0) (= qn 0)) (return 1))
  (return (if (and (u>= (- q p) pn) (u>= (- p q) qn)) 1 0)))

;; Returns 0 when C and ws overlap neither each other nor A (or x) nor W, and -1 when they do or a length is negative.
;; Every buffer is an address and a length in bytes. Nothing is read or written.
(def v512_vnni_check_overlap ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64)
                              (ws (ptr u8)) (sl i64)) -> i64
  (let ((pa i64 (ptr-addr a)) (pw i64 (ptr-addr w)) (pc i64 (ptr-addr c)) (ps i64 (ptr-addr ws)))
    (if (or (< al 0) (< wl 0) (< cl 0) (< sl 0)) (return -1))
    (if (or (= (call-leaf apart pc cl pa al) 0) (= (call-leaf apart pc cl pw wl) 0) (= (call-leaf apart pc cl ps sl) 0))
      (return -1))
    (return (if (or (= (call-leaf apart ps sl pa al) 0) (= (call-leaf apart ps sl pw wl) 0)) -1 0))))

;; Blocks that hold k weights.
(def- block_count ((k i64)) -> i64
  (return (shr (+ k 31) 5)))

;; Bytes of one block.
(def- block_bytes ((q4 i64) (wide i64)) -> i64
  (return (+ (if (= q4 1) 18 34) (* wide 2))))

;; ---- Pointers and small loops ----

;; Pointers from addresses. Leaves that take typed pointers with small known indices need no bounds check in their
;; loops.
(def- bytes_at ((p i64)) -> (values (ptr u8) i64)
  (return (values p 0)))
(def- out_bytes_at ((p i64)) -> (values (ptr u8 mut) i64)
  (return (values p 0)))
(def- u16_at ((p i64)) -> (values (ptr u16) i64)
  (return (values p 0)))
(def- u32_at ((p i64)) -> (values (ptr u32) i64)
  (return (values p 0)))
(def- i64_at ((p i64)) -> (values (ptr i64 mut) i64)
  (return (values p 0)))
(def- f32_at ((p i64)) -> (values (ptr f32 mut) i64)
  (return (values p 0)))
(def- f64_at ((p i64)) -> (values (ptr f64 mut) i64)
  (return (values p 0)))

;; Zeroes n f32 values, rounded up to a multiple of 16.
(def- zero_f32 ((p (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0) (z v128 (v128-splat-f32 0.0)))
    (while (< i n)
      (put-v128-f32! p i z) (put-v128-f32! p (+ i 4) z) (put-v128-f32! p (+ i 8) z) (put-v128-f32! p (+ i 12) z)
      (set! i (+ i 16))))
  (return 0))

;; Zeroes an m x n output, for k = 0.
(def- zero_out ((c (ptr f32 mut)) (m i64) (n i64) (ldc i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let ((j i64 0) (o i64 (* i ldc)))
        (while (< j n)
          (put-f32! c (+ o j) 0.0)
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Writes the binary32 scales of nb blocks, bb bytes apart from w, as consecutive f32 from s, and returns 1 if one is
;; infinite or NaN.
(def- read_wide ((s (ptr f32 mut)) (w i64) (bb i64) (nb i64)) -> i64
  (let ((b i64 0) (bad i64 0) (step i64 (shr bb 2)))
    (let-mv ((p (ptr u32)) (_p i64)) (call-leaf u32_at w)
      (while (< b nb)
        (let ((bits i64 (load-u32 p (* b step))))
          (put-f32! s b (bits->f32 bits))
          (set! bad (bit-or bad (shr (+ (bit-and bits 0x7fffffff) 0x00800000) 31))))
        (set! b (+ b 1))))
    (return bad)))

;; The same for binary16 scales, four at a time, which may write up to three more values. No step handles a subnormal f32,
;; which would be slow. For a scale with exponent field e and fraction f, setting its top bit and multiplying by 8192 as a
;; signed integer gives the bits of the f32 p = -2^(97 + e) * (1 + f), and e = 31 gives an infinity or a NaN again. If e = 0
;; the scale is subnormal and stands for -2^98 * f instead, which is 2 * p + 2^98. For every other e that is at most p. So
;; the larger of the two is right in all cases, and a multiplication by 2^-112 with the opposite sign completes it. (Zero
;; may change its sign, which no sum can show.)
(def- read_half ((s (ptr f32 mut)) (w i64) (bb i64) (nb i64)) -> i64
  (let ((b i64 0) (o i64 0) (bad i64 0) (step i64 (shr bb 1)) (z v128 (v128-splat-i16 0)) (up v128 (v128-splat-i16 8192))
        (two v128 (v128-splat-f32 2.0)) (two98 v128 (v128-splat-f32 316912650057057350374175801344.0)))
    (let-mv ((p (ptr u16)) (_p i64)) (call-leaf u16_at w)
      (while (< b nb)
        (let ((bits i64 (load-u16 p o)) (left i64 (- nb b)))
          (if (> left 1) (set! bits (bit-or bits (shl (load-u16 p (+ o step)) 16))))
          (if (> left 2) (set! bits (bit-or bits (shl (load-u16 p (+ o (* 2 step))) 32))))
          (if (> left 3) (set! bits (bit-or bits (shl (load-u16 p (+ o (* 3 step))) 48))))
          ;; 0x8780 is the upper half of -2^-112 as f32.
          (let ((m v128 (v128-mull-lo-i16->i32 (v128-splat-i64 (bit-or bits 0x8000800080008000)) up))
                (scale v128 (v128-unpacklo-i16 z (v128-splat-i64 (bit-xor (bit-and bits 0x8000800080008000) 0x8780878087808780)))))
            (put-v128-f32! s b (v128-fma-f32 (v128-splat-f32 0.0)
                                 (v128-f32x4-max (v128-shuffle-f32 m m 228) (v128-fma-f32 two98 m two)) scale)))
          (if (!= (bit-and (+ (bit-and bits 0x7c007c007c007c00) 0x0400040004000400) 0x8000800080008000) 0) (set! bad 1)))
        (set! o (+ o (* 4 step))) (set! b (+ b 4))))
    (return bad)))

;; Scales of nb blocks of either width.
(def- read_scales ((s (ptr f32 mut)) (w i64) (bb i64) (nb i64) (wide i64)) -> i64
  (if (= wide 1) (return (call-leaf read_wide s w bb nb)))
  (return (call-leaf read_half s w bb nb)))

;; ---- GEMM: packing ----

;; Turns the raw weights that pack_w stored for one panel of nb <= 4 blocks into the unsigned bytes that VPDPBUSD
;; takes: 16 * nibble for Q4_0, where depth groups 0 to 3 of a block hold both nibbles, and weight + 128 for Q8_0.
;; Nibbles double four times inside their bytes, so 32-bit additions do not carry between them.
(def- unsigned_v512 ((d (ptr f32 mut)) (nb i64) (q4 i64)) -> i64
  (attrs avx512-vnni)
  (let ((b i64 0) (low i32x16 (v512-set1-i32 0x0F0F0F0F)) (flip i32x16 (v512-set1-i32 0x80808080)))
    (while (< b nb)
      (let ((o i64 (* (bit-and b 3) 256)) (i i64 0))
        (if (= q4 1)
          (while (< i 8)
            (let* ((p i64 (+ o (* i 16))) (v i32x16 (v512-loadu-i512 d p)) (n i32x16 (v512-and-i512 v low))
                   (n2 i32x16 (v512-add-i32 n n)) (n4 i32x16 (v512-add-i32 n2 n2)) (n8 i32x16 (v512-add-i32 n4 n4)))
              (v512-storeu-i512! d p (v512-add-i32 n8 n8))
              (v512-storeu-i512! d (+ p 128) (v512-xor-i512 v n)))
            (set! i (+ i 1)))
          (while (< i 16)
            (let ((p i64 (+ o (* i 16))))
              (v512-storeu-i512! d p (v512-xor-i512 (v512-loadu-i512 d p) flip)))
            (set! i (+ i 1)))))
      (set! b (+ b 1))))
  (return 0))

;; The same for the 128-bit path, whose dot product takes two signed bytes: 16 * weight for Q4_0. Q8_0 needs no change.
(def- signed_v128 ((d (ptr u8 mut)) (nb i64)) -> i64
  (let ((i i64 0) (low v128 (v128-splat-u8 15)) (flip v128 (v128-splat-u8 128)))
    (while (< i (* nb 1024))
      (let* ((v v128 (load-v128 d i)) (n v128 (v128-u8x16-and v low)) (n2 v128 (v128-u8x16-add-sat n n))
             (n4 v128 (v128-u8x16-add-sat n2 n2)) (n8 v128 (v128-u8x16-add-sat n4 n4)))
        (put-v128! d i (v128-u8x16-xor (v128-u8x16-add-sat n8 n8) flip))
        (put-v128! d (+ i 512) (v128-u8x16-xor (v128-u8x16-xor v n) flip)))
      (set! i (+ i 16))
      (if (= (bit-and i 511) 0) (set! i (+ i 512)))))
  (return 0))

;; Runs the form that this CPU's tile needs on the panel at address p.
(def- finish_w ((p i64) (nb i64) (q4 i64)) -> i64
  (if (cpu-has-avx512-vnni)
    (let-mv ((d (ptr f32 mut)) (_d i64)) (call-leaf f32_at p)
      (return (call-leaf unsigned_v512 d nb q4))))
  (if (= q4 1)
    (let-mv ((d (ptr u8 mut)) (_d i64)) (call-leaf out_bytes_at p)
      (return (call-leaf signed_v128 d nb))))
  (return 0))

;; Stores the bytes of weight rows j + 32 * v + c for one group of four rows, c = h, h + 8, h + 1 and h + 9, from w,
;; over nb blocks. Rows are rb bytes apart and `last` is the last one. `half` is the number of 16-byte pieces of a
;; block.
(def- pack_group ((d (ptr f32 mut)) (w (ptr u8)) (g i64) (last i64) (nb i64) (half i64) (rb i64) (bb i64)) -> i64
  (let* ((c i64 (+ (* (shr g 2) 16) (* (bit-and g 3) 2))) (b i64 0) (head i64 (- bb (* half 16)))
         (o0 i64 (+ head (* (if (< c last) c last) rb))) (o1 i64 (+ head (* (if (< (+ c 8) last) (+ c 8) last) rb)))
         (o2 i64 (+ head (* (if (< (+ c 1) last) (+ c 1) last) rb)))
         (o3 i64 (+ head (* (if (< (+ c 9) last) (+ c 9) last) rb))))
    (while (< b nb)
      (let ((h i64 0))
        (while (< h half)
          (let* ((p i64 (+ (* b bb) (* h 16))) (o i64 (+ (+ (* b 256) (* h 128)) (* g 4)))
                 (r0 v128 (load-v128 w (+ o0 p))) (r1 v128 (load-v128 w (+ o1 p)))
                 (r2 v128 (load-v128 w (+ o2 p))) (r3 v128 (load-v128 w (+ o3 p)))
                 (u v128 (v128-unpacklo-f32 r0 r1)) (v v128 (v128-unpacklo-f32 r2 r3))
                 (x v128 (v128-unpackhi-f32 r0 r1)) (y v128 (v128-unpackhi-f32 r2 r3)))
            (put-v128! d o (v128-unpacklo-f64 u v)) (put-v128! d (+ o 32) (v128-unpackhi-f64 u v))
            (put-v128! d (+ o 64) (v128-unpacklo-f64 x y)) (put-v128! d (+ o 96) (v128-unpackhi-f64 x y)))
          (set! h (+ h 1))))
      (set! b (+ b 1))))
  (return 0))

;; Depth blocks in the current slab, at most 4.
(def- slab_blocks ((h (ptr i64 mut))) -> i64
  (let ((left i64 (- (call-leaf block_count (load-i64 h 0)) (load-i64 h 15))))
    (return (if (< left 4) left 4))))

;; Packs up to 32 weight rows of the current block, from the row in slot 16, over the current slab. A depth group (4
;; weights of each row, or 4 bytes of nibble pairs) is a line of 128 bytes with 4 bytes per row, and a block has 8
;; lines. Even 32-bit lanes of a vector hold its first eight rows and odd ones its last eight, because the tile widens
;; them that way. Missing rows repeat the last one. Row c's scales go to slots 32 * block + c. Returns 1 if a scale is
;; infinite or NaN.
(def- pack_w ((ws i64)) -> i64
  (let ((g i64 0) (c i64 0) (bad i64 0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let* ((q i64 (load-i64 h 16)) (panel i64 (shr q 5)) (nb i64 (call-leaf slab_blocks h))
             (left i64 (- (load-i64 h 14) q)) (cols i64 (if (< left 32) left 32))
             (rb i64 (load-i64 h 4)) (bb i64 (load-i64 h 9)) (q4 i64 (load-i64 h 5)) (wide i64 (bit-and (load-i64 h 6) 1))
             (from i64 (+ (load-i64 h 3) (+ (* (+ (load-i64 h 13) q) rb) (* (load-i64 h 15) bb)))))
        (let-mv ((d (ptr f32 mut)) (_d i64)) (call-leaf f32_at (+ ws (+ 262144 (* panel 4096))))
          (let-mv ((w (ptr u8)) (_w i64)) (call-leaf bytes_at from)
            (while (< g 8)
              (call-leaf pack_group d w g (- cols 1) nb (if (= q4 1) 1 2) rb bb)
              (set! g (+ g 1)))))
        (call-leaf finish_w (+ ws (+ 262144 (* panel 4096))) nb q4)
        (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 313344))
          (let-mv ((sw (ptr f64 mut)) (_t i64)) (call-leaf f64_at (+ ws (+ 294912 (* panel 1024))))
            (while (< c 32)
              (if (< c cols) (set! bad (bit-or bad (call-leaf read_scales s (+ from (* c rb)) bb nb wide))))
              (let ((b i64 0))
                (while (< b nb)
                  (put-f64! sw (+ (* b 32) c) (f32->f64 (load-f32 s b)))
                  (set! b (+ b 1))))
              (set! c (+ c 1)))))))
    (return bad)))

;; Packs one row's block of 32 activations at p: eight lines of 4 activations repeated over a vector, 256 bytes apart
;; from d. At e go the integer that each sum starts from and the scale, each over a vector. Even lanes start at 2^31
;; and odd lanes at the high word of 1.5 * 2^20, both less 128 times the sum of the activations.
(def- pack_block_v512 ((d (ptr f32 mut)) (e (ptr f64 mut)) (p (ptr u32)) (q (ptr u8)) (scale f64)) -> i64
  (attrs avx512-vnni)
  (let ((i i64 0)
        (bias i64 (* 128 (v512-reduce-add-i32 (v512-dpbusd-i32 (v512-setzero-i512) (v512-set1-i32 0x01010101)
                                                (v512-maskz-loadu-i8 0xFFFFFFFF q 0))))))
    (v512-storeu-f64! e 0 (v512-set1-f64 (bits->f64 (bit-or (shl (- 0x41380000 bias) 32) (- 0x80000000 bias)))))
    (v512-storeu-f64! e 8 (v512-set1-f64 scale))
    (while (< i 8)
      (v512-storeu-i512! d (* i 64) (v512-set1-i32 (load-u32 p i)))
      (set! i (+ i 1))))
  (return 0))

;; The same for the 128-bit path, which needs neither the start nor more than one repetition of the lines and the
;; scale.
(def- pack_block_v128 ((d (ptr f32 mut)) (e (ptr f64 mut)) (p (ptr u8)) (scale f64)) -> i64
  (let ((i i64 0) (v v128 (load-v128 p 0)))
    (put-v128! e 8 (v128-splat-f64 scale))
    (while (< i 512)
      (put-v128! d i (v128-dup-lane-f32 v 0)) (put-v128! d (+ i 64) (v128-dup-lane-f32 v 1))
      (put-v128! d (+ i 128) (v128-dup-lane-f32 v 2)) (put-v128! d (+ i 192) (v128-dup-lane-f32 v 3))
      (set! v (load-v128 p 16))
      (set! i (+ i 256))))
  (return 0))

;; Packs the block at address p for row slot r of depth block b.
(def- pack_block ((ws i64) (slot i64) (p i64) (scale f64)) -> i64
  (let ((o i64 (+ (+ ws 303104) (* (shr slot 2) 2560))) (r i64 (bit-and slot 3)))
    (let-mv ((d (ptr f32 mut)) (_d i64)) (call-leaf f32_at (+ o (* r 64)))
      (let-mv ((e (ptr f64 mut)) (_e i64)) (call-leaf f64_at (+ (+ o 2048) (* r 128)))
        (let-mv ((q (ptr u8)) (_q i64)) (call-leaf bytes_at p)
          (if (cpu-has-avx512-vnni)
            (let-mv ((u (ptr u32)) (_u i64)) (call-leaf u32_at p)
              (return (call-leaf pack_block_v512 d e u q scale))))
          (return (call-leaf pack_block_v128 d e q scale)))))))

;; Copies the block of 32 activations at `from` to ws and zeroes all but the first `keep`. Returns the copy's address.
(def- pad_block ((ws i64) (from i64) (keep i64)) -> i64
  (let ((i i64 0))
    (let-mv ((d (ptr u8 mut)) (_d i64)) (call-leaf out_bytes_at (+ ws 313920))
      (let-mv ((p (ptr u8)) (_p i64)) (call-leaf bytes_at from)
        (while (< i 32)
          (put! d i (if (< i keep) (load-u8 p i) 0))
          (set! i (+ i 1))))))
  (return (+ ws 313920)))

;; Packs up to 4 activation rows of the current block, from the row in slot 16, over the current slab. A depth block
;; takes 2,560 bytes: its lines, each with a vector per row, then a start and a scale per row. The scale of A is
;; divided by 16 for Q4_0 weights. Activations past k count as 0. Missing rows repeat the last one. Returns 1 if a
;; scale is infinite or NaN.
(def- pack_a ((ws i64)) -> i64
  (let ((r i64 0) (bad i64 0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let* ((i i64 (load-i64 h 16)) (nb i64 (call-leaf slab_blocks h)) (left i64 (- (load-i64 h 12) i))
             (pb i64 (load-i64 h 15)) (k i64 (load-i64 h 0)) (ra i64 (load-i64 h 2)) (ab i64 (load-i64 h 8))
             (unit f64 (if (= (load-i64 h 5) 1) 0.0625 1.0)))
        (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 313344))
          (while (< r 4)
            (let ((from i64 (+ (load-i64 h 1) (+ (* (+ (+ (load-i64 h 11) i) (if (< r left) r (- left 1))) ra) (* pb ab))))
                  (b i64 0))
              (set! bad (bit-or bad (call-leaf read_scales s from ab nb (shr (load-i64 h 6) 1))))
              (while (< b nb)
                (let ((p i64 (+ from (+ (* b ab) (- ab 32)))) (keep i64 (- k (* (+ pb b) 32))))
                  (if (< keep 32) (set! p (call-leaf pad_block ws p keep)))
                  (call-leaf pack_block ws (+ (* b 4) r) p (f64* (f32->f64 (load-f32 s b)) unit)))
                (set! b (+ b 1))))
            (set! r (+ r 1))))))
    (return bad)))

;; ---- GEMM: register tiles ----

;; Adds four packed activation rows times `panels` <= 8 weight panels over nb <= 4 blocks to f64 sums, which hold 4 x
;; 32 cells per panel. `shape` is panels * 8 + nb. z and y are the sums of the first and last 16 columns. An even lane
;; of a sum, under the high word of 2^52, reads as the f64 2^52 + 2^31 plus the dot product. An odd lane over a zero
;; low word reads as 1.5 * 2^20 plus it, which stays exact up to the largest product, 2^19. The start values in the
;; packed rows set that up.
(def- tiles_v512 ((w (ptr f32)) (sw (ptr f64)) (a (ptr f32)) (e (ptr f64)) (acc (ptr f64 mut)) (shape i64)) -> i64
  (attrs avx512-vnni)
  (let ((at i64 0) (panels i64 (shr shape 3)) (nb i64 (bit-and shape 7))
        (low i32x16 (v512-cast-f64->i512 (v512-set1-f64 (bits->f64 0x00000000FFFFFFFF))))
        (exp i32x16 (v512-cast-f64->i512 (v512-set1-f64 (bits->f64 0x4330000000000000))))
        (minl f64x8 (v512-set1-f64 4503601774854144.0)) (minh f64x8 (v512-set1-f64 1572864.0)))
    (while (< at (* panels 4))
      (let* ((bb i64 (bit-and at 3)) (oa i64 (* bb 640)) (os i64 (* (bit-and at 31) 32)) (ow i64 (* os 8)) (oc i64 (bit-and os 896))
             (oe i64 (* bb 320)) (i i64 0)
             (z0 i32x16 (v512-loadu-i512 a (+ oa 512))) (y0 i32x16 z0) (z1 i32x16 (v512-loadu-i512 a (+ oa 544))) (y1 i32x16 z1)
             (z2 i32x16 (v512-loadu-i512 a (+ oa 576))) (y2 i32x16 z2) (z3 i32x16 (v512-loadu-i512 a (+ oa 608))) (y3 i32x16 z3))
        (while (< i 8)
          (let* ((p i64 (+ oa (* i 64))) (q i64 (+ ow (* i 32)))
                 (u0 i32x16 (v512-loadu-i512 w q)) (u1 i32x16 (v512-loadu-i512 w (+ q 16))))
            (let ((x i32x16 (v512-loadu-i512 a p)))
              (set! z0 (v512-dpbusd-i32 z0 u0 x)) (set! y0 (v512-dpbusd-i32 y0 u1 x)))
            (let ((x i32x16 (v512-loadu-i512 a (+ p 16))))
              (set! z1 (v512-dpbusd-i32 z1 u0 x)) (set! y1 (v512-dpbusd-i32 y1 u1 x)))
            (let ((x i32x16 (v512-loadu-i512 a (+ p 32))))
              (set! z2 (v512-dpbusd-i32 z2 u0 x)) (set! y2 (v512-dpbusd-i32 y2 u1 x)))
            (let ((x i32x16 (v512-loadu-i512 a (+ p 48))))
              (set! z3 (v512-dpbusd-i32 z3 u0 x)) (set! y3 (v512-dpbusd-i32 y3 u1 x))))
          (set! i (+ i 1)))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 264))) (lo i32x16 (v512-and-i512 z0 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 z0 lo)) minh) s)))
          (v512-storeu-f64! acc oc (v512-add-f64 (v512-loadu-f64 acc oc) (v512-mul-f64 dl (v512-loadu-f64 sw os))))
          (v512-storeu-f64! acc (+ oc 8) (v512-add-f64 (v512-loadu-f64 acc (+ oc 8)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 8))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 264))) (lo i32x16 (v512-and-i512 y0 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 y0 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 16) (v512-add-f64 (v512-loadu-f64 acc (+ oc 16)) (v512-mul-f64 dl (v512-loadu-f64 sw (+ os 16)))))
          (v512-storeu-f64! acc (+ oc 24) (v512-add-f64 (v512-loadu-f64 acc (+ oc 24)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 24))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 280))) (lo i32x16 (v512-and-i512 z1 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 z1 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 32) (v512-add-f64 (v512-loadu-f64 acc (+ oc 32)) (v512-mul-f64 dl (v512-loadu-f64 sw os))))
          (v512-storeu-f64! acc (+ oc 40) (v512-add-f64 (v512-loadu-f64 acc (+ oc 40)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 8))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 280))) (lo i32x16 (v512-and-i512 y1 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 y1 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 48) (v512-add-f64 (v512-loadu-f64 acc (+ oc 48)) (v512-mul-f64 dl (v512-loadu-f64 sw (+ os 16)))))
          (v512-storeu-f64! acc (+ oc 56) (v512-add-f64 (v512-loadu-f64 acc (+ oc 56)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 24))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 296))) (lo i32x16 (v512-and-i512 z2 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 z2 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 64) (v512-add-f64 (v512-loadu-f64 acc (+ oc 64)) (v512-mul-f64 dl (v512-loadu-f64 sw os))))
          (v512-storeu-f64! acc (+ oc 72) (v512-add-f64 (v512-loadu-f64 acc (+ oc 72)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 8))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 296))) (lo i32x16 (v512-and-i512 y2 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 y2 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 80) (v512-add-f64 (v512-loadu-f64 acc (+ oc 80)) (v512-mul-f64 dl (v512-loadu-f64 sw (+ os 16)))))
          (v512-storeu-f64! acc (+ oc 88) (v512-add-f64 (v512-loadu-f64 acc (+ oc 88)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 24))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 312))) (lo i32x16 (v512-and-i512 z3 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 z3 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 96) (v512-add-f64 (v512-loadu-f64 acc (+ oc 96)) (v512-mul-f64 dl (v512-loadu-f64 sw os))))
          (v512-storeu-f64! acc (+ oc 104) (v512-add-f64 (v512-loadu-f64 acc (+ oc 104)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 8))))))
        (let* ((s f64x8 (v512-loadu-f64 e (+ oe 312))) (lo i32x16 (v512-and-i512 y3 low))
               (dl f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-or-i512 lo exp)) minl) s))
               (dh f64x8 (v512-mul-f64 (v512-sub-f64 (v512-cast-i512->f64 (v512-xor-i512 y3 lo)) minh) s)))
          (v512-storeu-f64! acc (+ oc 112) (v512-add-f64 (v512-loadu-f64 acc (+ oc 112)) (v512-mul-f64 dl (v512-loadu-f64 sw (+ os 16)))))
          (v512-storeu-f64! acc (+ oc 120) (v512-add-f64 (v512-loadu-f64 acc (+ oc 120)) (v512-mul-f64 dh (v512-loadu-f64 sw (+ os 24)))))))
      ;; `at` counts blocks, four to a panel; go to the next panel after block nb - 1.
      (set! at (+ at (if (= (+ (bit-and at 3) 1) nb) (- 5 nb) 1)))))
  (return 0))

;; The same sums with 128-bit vectors, four columns at a time. The packed weights are signed here, so there is no bias
;; to remove and the start values in the packed rows go unused: every lane starts at 2^31.
(def- tiles_v128 ((w (ptr f32)) (sw (ptr f64)) (a (ptr f32)) (e (ptr f64)) (acc (ptr f64 mut)) (shape i64)) -> i64
  (let ((jp i64 0) (panels i64 (shr shape 3)) (nb i64 (bit-and shape 7)) (exp v128 (v128-splat-i32 0x43300000))
        (zero v128 (v128-splat-f64 0.0)) (one v128 (v128-splat-f64 1.0))
        (base v128 (v128-splat-f64 -4503601774854144.0)))
    (while (< jp panels)
      (let ((b i64 0))
        (while (< b nb)
          (let ((r i64 0) (os i64 (+ (* jp 128) (* b 32))))
            (while (< r 4)
              (let ((g i64 0) (sa v128 (v128-splat-f64 (load-f64 e (+ (* b 320) (+ 264 (* r 16)))))))
                (while (< g 8)
                  (let* ((i i64 0) (z v128 (v128-splat-i32 0x80000000)) (p i64 (+ (* b 640) (* r 16)))
                         (q i64 (+ (+ (* jp 1024) (* b 256)) (* g 4))) (c i64 (+ (* (shr g 2) 16) (* (bit-and g 3) 2)))
                         (o i64 (+ (+ (* jp 128) (* r 32)) c)))
                    (while (< i 8)
                      (set! z (v128-sdot-i8->i32 z (load-v128 a (+ p (* i 64))) (load-v128 w (+ q (* i 32)))))
                      (set! i (+ i 1)))
                    (let* ((x v128 (v128-shuffle-f32 z z 216))
                           (lo v128 (v128-fma-f64 zero (v128-fma-f64 base (v128-unpacklo-i32 x exp) one) sa))
                           (hi v128 (v128-fma-f64 zero (v128-fma-f64 base (v128-unpackhi-i32 x exp) one) sa)))
                      (put-v128! acc o (v128-fma-f64 (load-v128 acc o) lo (load-v128 sw (+ os c))))
                      (put-v128! acc (+ o 8) (v128-fma-f64 (load-v128 acc (+ o 8)) hi (load-v128 sw (+ (+ os c) 8))))))
                  (set! g (+ g 1))))
              (set! r (+ r 1))))
          (set! b (+ b 1))))
      (set! jp (+ jp 1))))
  (return 0))

;; Runs the tiles that this CPU supports on the packed operands, adding to the sums of the rows that
;; pack_a packed.
(def- tiles ((ws i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (let ((shape i64 (+ (* (shr (+ (load-i64 h 14) 31) 5) 8) (call-leaf slab_blocks h))))
      (let-mv ((w (ptr f32 mut)) (_w i64)) (call-leaf f32_at (+ ws 262144))
        (let-mv ((sw (ptr f64 mut)) (_s i64)) (call-leaf f64_at (+ ws 294912))
          (let-mv ((a (ptr f32 mut)) (_a i64)) (call-leaf f32_at (+ ws 303104))
            (let-mv ((e (ptr f64 mut)) (_e i64)) (call-leaf f64_at (+ ws 303104))
              (let-mv ((acc (ptr f64 mut)) (_c i64)) (call-leaf f64_at (+ ws (* (load-i64 h 16) 2048)))
                (if (cpu-has-avx512-vnni) (return (call-leaf tiles_v512 w sw a e acc shape)))
                (return (call-leaf tiles_v128 w sw a e acc shape))))))))))

;; ---- GEMM: results ----

;; Rounds the sums of `rows` <= 4 rows of `cols` cells to f32.
(def- store_rows ((acc (ptr f64)) (c (ptr f32 mut)) (ldc i64) (rows i64) (cols i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0) (o i64 (* r ldc)))
        (while (< j cols)
          (let ((i i64 0) (s i64 (+ (* j 4) (* r 32))) (d i64 (+ o j)) (n i64 (if (< (- cols j) 32) (- cols j) 32)))
            (while (<= i (- n 4))
              (put-f32! c (+ d i) (f64->f32 (load-f64 acc (+ s i))))
              (put-f32! c (+ (+ d i) 1) (f64->f32 (load-f64 acc (+ (+ s i) 1))))
              (put-f32! c (+ (+ d i) 2) (f64->f32 (load-f64 acc (+ (+ s i) 2))))
              (put-f32! c (+ (+ d i) 3) (f64->f32 (load-f64 acc (+ (+ s i) 3))))
              (set! i (+ i 4)))
            (while (< i n)
              (put-f32! c (+ d i) (f64->f32 (load-f64 acc (+ s i))))
              (set! i (+ i 1))))
          (set! j (+ j 32))))
      (set! r (+ r 1))))
  (return 0))

;; Weight i of a block whose data starts at p.
(def- weight_at ((p (ptr u8)) (i i64) (q4 i64)) -> i64
  (if (= q4 1) (return (- (bit-and (shr (load-u8 p (bit-and i 15)) (if (< i 16) 0 4)) 15) 8)))
  (return (- (bit-xor (load-u8 p i) 128) 128)))

;; Cell (i, j) of a GEMM from its definition, for infinite and NaN scales: a block whose dot product is 0 adds nothing.
(def- cell_exact ((ws i64) (i i64) (j i64)) -> f64
  (let ((b i64 0) (sum f64 0.0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let ((k i64 (load-i64 h 0)) (q4 i64 (load-i64 h 5)) (wide i64 (load-i64 h 6)) (ab i64 (load-i64 h 8))
            (wb i64 (load-i64 h 9))
            (a i64 (+ (load-i64 h 1) (* i (load-i64 h 2)))) (w i64 (+ (load-i64 h 3) (* j (load-i64 h 4)))))
        (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 313344))
          (while (< (* b 32) k)
            (let ((p i64 0) (dot i64 0) (n i64 (- k (* b 32))))
              (let-mv ((x (ptr u8)) (_x i64)) (call-leaf bytes_at (+ (+ a (* b ab)) (- ab 32)))
                (let-mv ((y (ptr u8)) (_y i64)) (call-leaf bytes_at (+ (+ w (* b wb)) (- wb (if (= q4 1) 16 32))))
                  (while (and (< p 32) (< p n))
                    (set! dot (+ dot (* (call-leaf weight_at x p 0) (call-leaf weight_at y p q4))))
                    (set! p (+ p 1)))))
              (if (!= dot 0)
                (progn
                  (call-leaf read_scales s (+ a (* b ab)) ab 1 (shr wide 1))
                  (let ((sa f64 (f32->f64 (load-f32 s 0))))
                    (call-leaf read_scales s (+ w (* b wb)) wb 1 (bit-and wide 1))
                    (set! sum (f64+ sum (f64* (f64* (i64->f64 dot) sa) (f32->f64 (load-f32 s 0)))))))))
            (set! b (+ b 1))))))
    (return sum)))

;; Recomputes the cells of up to 4 rows of the current block, from the row in slot 16, whose sum is not finite.
(def- fix_rows ((ws i64)) -> i64
  (let ((r i64 0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let-mv ((acc (ptr f64 mut)) (_a i64)) (call-leaf f64_at (+ ws (* (load-i64 h 16) 2048)))
        (let-mv ((c (ptr f32 mut)) (_c i64)) (call-leaf f32_at (load-i64 h 10))
          (while (and (< r 4) (< (+ (load-i64 h 16) r) (load-i64 h 12)))
            (let ((q i64 0) (row i64 (+ (load-i64 h 11) (+ (load-i64 h 16) r))))
              (while (< q (load-i64 h 14))
                (let ((v f64 (load-f64 acc (+ (+ (* (shr q 5) 128) (* r 32)) (bit-and q 31))))
                      (col i64 (+ (load-i64 h 13) q)))
                  (if (= (if (< (bit-and (f64->bits v) 0x7fffffffffffffff) 0x7ff0000000000000) 1 0) 0)
                    (put-f32! c (+ (* row (load-i64 h 7)) col) (f64->f32 (call-leaf cell_exact ws row col)))))
                (set! q (+ q 1))))
            (set! r (+ r 1)))))))
  (return 0))

;; ---- GEMM: driver ----

;; Computes the current block, at most 128 rows by 256 columns, at every depth. The sums stay in f64 in the workspace
;; until the end, so each cell is rounded once. A slab is 128 depths: packed activations and a weight panel then fit a
;; 32 KiB L1 cache, and the sums and all packed weights fit L2.
(def- gemm_block ((ws i64)) -> i64
  (let ((bad i64 0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let ((blocks i64 (call-leaf block_count (load-i64 h 0))) (ldc i64 (load-i64 h 7))
            (m i64 (load-i64 h 12)) (n i64 (load-i64 h 14)))
        (let-mv ((z (ptr f32 mut)) (_z i64)) (call-leaf f32_at ws)
          (call-leaf zero_f32 z (* (* (shr (+ m 3) 2) 8) 256)))
        (put-i64! h 15 0)
        (while (< (load-i64 h 15) blocks)
          (put-i64! h 16 0)
          (while (< (load-i64 h 16) n)
            (set! bad (bit-or bad (call-leaf pack_w ws)))
            (put-i64! h 16 (+ (load-i64 h 16) 32)))
          (put-i64! h 16 0)
          (while (< (load-i64 h 16) m)
            (set! bad (bit-or bad (call-leaf pack_a ws)))
            (call-leaf tiles ws)
            (put-i64! h 16 (+ (load-i64 h 16) 4)))
          (put-i64! h 15 (+ (load-i64 h 15) 4)))
        (put-i64! h 16 0)
        (while (< (load-i64 h 16) m)
          (let ((r i64 (load-i64 h 16)))
            (let-mv ((acc (ptr f64 mut)) (_a i64)) (call-leaf f64_at (+ ws (* r 2048)))
              (let-mv ((c (ptr f32 mut)) (_c i64)) (call-leaf f32_at (+ (load-i64 h 10)
                                                                       (* (+ (* (+ (load-i64 h 11) r) ldc) (load-i64 h 13)) 4)))
                (call-leaf store_rows acc c ldc (if (< (- m r) 4) (- m r) 4) n))))
          (if (= bad 1) (call-leaf fix_rows ws))
          (put-i64! h 16 (+ (load-i64 h 16) 4))))))
  (return 0))

;; Runs the m x n product that set_problem wrote to ws.
(def- gemm_blocks ((ws i64) (m i64) (n i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (put-i64! h 11 0)
    (while (< (load-i64 h 11) m)
      (let ((left i64 (- m (load-i64 h 11))))
        (put-i64! h 12 (if (< left 128) left 128)))
      (put-i64! h 13 0)
      (while (< (load-i64 h 13) n)
        (let ((left i64 (- n (load-i64 h 13))))
          (put-i64! h 14 (if (< left 256) left 256)))
        (call-leaf gemm_block ws)
        (put-i64! h 13 (+ (load-i64 h 13) 256)))
      (put-i64! h 11 (+ (load-i64 h 11) 128))))
  (return 0))

;; Writes the problem into the workspace at ws, rounded up to 64 bytes, and returns that address.
(def- set_problem ((ws (ptr u8 mut)) (k i64) (a i64) (w i64) (c i64) (q4 i64) (wide i64) (ldc i64)) -> i64
  (let ((base i64 (bit-and (+ (ptr-addr ws) 63) -64)) (ab i64 (call-leaf block_bytes 0 (shr wide 1)))
        (wb i64 (call-leaf block_bytes q4 (bit-and wide 1))) (blocks i64 (call-leaf block_count k)))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ base 313984))
      (put-i64! h 0 k) (put-i64! h 1 a) (put-i64! h 2 (* blocks ab)) (put-i64! h 3 w) (put-i64! h 4 (* blocks wb))
      (put-i64! h 5 q4) (put-i64! h 6 wide) (put-i64! h 7 ldc) (put-i64! h 8 ab) (put-i64! h 9 wb) (put-i64! h 10 c))
    (return base)))

;; Validates a product with Q8_0 activations, then runs it. Bit 0 of `wide` selects binary32 weight scales and bit 1
;; binary32 activation scales.
(def- run_gemm ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64)
                (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (= (call-leaf in_range m n) 0) (= (call-leaf in_range k ldc) 0) (u> wide 3) (< ldc n)
          (= (call-leaf buffers_ok a al w wl c cl ws sl) 0))
    (return -1))
  (let* ((blocks i64 (call-leaf block_count k)) (an i64 (* m (* blocks (call-leaf block_bytes 0 (shr wide 1)))))
         (wn i64 (* n (* blocks (call-leaf block_bytes q4 (bit-and wide 1))))) (cn i64 (* (call-leaf span m n ldc) 4)))
    (if (or (> an al) (> wn wl) (> cn cl) (< (call-leaf v512_vnni_check_overlap a an w wn c cn ws 314240) 0)) (return -1))
    (if (= cn 0) (return 0))
    (if (= k 0)
      (let-mv ((out (ptr f32 mut)) (_o i64)) (call-leaf f32_at (ptr-addr c))
        (return (call-leaf zero_out out m n ldc))))
    (return (call-leaf gemm_blocks (call-leaf set_problem ws k (ptr-addr a) (ptr-addr w) (ptr-addr c) q4 wide ldc) m n))))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 rows A and Q4_0 rows W.
(def v512_q4_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                         (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemm m n k a al w wl 1 wide c cl ldc ws sl)))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 rows A and Q8_0 rows W.
(def v512_q8_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                         (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemm m n k a al w wl 0 wide c cl ldc ws sl)))

;; ---- GEMV: preparation ----

;; A vector of 64 weight bytes covers parts of several blocks and the scales between them. Counted from the weights of
;; a slab's first block, every block starts at an even offset with at least two scale bytes before it, so no aligned
;; group of four bytes holds weights of two blocks. x is therefore stored in the order of the weight bytes: stream j
;; holds the operands of the bytes at 4 * lane + j, or zero under a scale or past k, and stream 4 + j those of the high
;; nibbles. A vector of byte j of each group then meets a vector of x, and each lane has one scale.

;; Writes the operands of depths [p, p + 4096) for a row of the problem at ws to the streams of the 512-bit path.
(def- order_x ((ws i64) (p i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (let* ((left i64 (- (load-i64 h 0) p)) (n i64 (if (< left 4096) left 4096)) (bb i64 (load-i64 h 9)) (q4 i64 (load-i64 h 5))
           (data i64 (if (= q4 1) 16 32)) (lanes i64 (if (= q4 1) 640 1152)) (b i64 0))
      (let-mv ((d (ptr f32 mut)) (_d i64)) (call-leaf f32_at ws)
        (let-mv ((x (ptr f32 mut)) (_x i64)) (call-leaf f32_at (+ (load-i64 h 1) (* p 4)))
          (call-leaf zero_f32 d (* lanes (if (= q4 1) 8 4)))
          (while (< (* b 32) n)
            (let ((i i64 0) (at i64 (* b bb)) (f i64 (* b 32)))
              (while (and (< i data) (< (+ f i) n))
                (let ((o i64 (+ (* (bit-and (+ at i) 3) lanes) (shr (+ at i) 2))))
                  (put-f32! d o (load-f32 x (+ f i)))
                  (if (and (= q4 1) (< (+ (+ f i) 16) n)) (put-f32! d (+ o 2560) (load-f32 x (+ (+ f i) 16)))))
                (set! i (+ i 1))))
            (set! b (+ b 1)))))))
  (return 0))

;; Copies depths [p, p + 4096) of x to ws for the 128-bit path, with zeros up to the end of the last block.
(def- copy_x ((ws i64) (p i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (let ((left i64 (- (load-i64 h 0) p)) (i i64 0))
      (let-mv ((d (ptr f32 mut)) (_d i64)) (call-leaf f32_at ws)
        (let-mv ((x (ptr f32 mut)) (_x i64)) (call-leaf f32_at (+ (load-i64 h 1) (* p 4)))
          (while (and (< i 4096) (or (< i left) (!= (bit-and i 31) 0)))
            (put-f32! d i (if (< i left) (load-f32 x i) 0.0))
            (set! i (+ i 1)))))))
  (return 0))

;; The leaves below repeat the scales of a slab's blocks over the lanes that hold their weights: 4 lanes for Q4_0 and 8
;; for Q8_0, plus one for a block that starts in the middle of a group of four bytes. gemv_batch has set all lanes to 0,
;; so a lane that meets no weight never holds a NaN of the caller's.

;; Binary16 scales of `groups` <= 32 groups of four Q4_0 blocks. y holds bytes 0 of the four scales and then their bytes 1,
;; and h the scales as halfwords. They convert as in read_half.
(def- spread_q4 ((d (ptr f32 mut)) (w (ptr u8)) (groups i64)) -> i64
  (let ((i i64 0) (z v128 (v128-splat-f32 0.0)) (up v128 (v128-splat-i16 8192)) (two v128 (v128-splat-f32 2.0))
        (two98 v128 (v128-splat-f32 316912650057057350374175801344.0)) (sign v128 (v128-unpacklo-u8 (v128-splat-u8 0) (v128-splat-u8 128)))
        (high v128 (v128-unpacklo-u8 (v128-splat-u8 128) (v128-splat-u8 135))))
    (while (< i groups)
      (let* ((o i64 (* (bit-and i 31) 72)) (g i64 (* (bit-and i 31) 18))
             (y v128 (v128-unpacklo-u8 (v128-unpacklo-u8 (load-v128 w o) (load-v128 w (+ o 36)))
                       (v128-unpacklo-u8 (load-v128 w (+ o 18)) (load-v128 w (+ o 54)))))
             (h v128 (v128-unpacklo-u8 y (v128-shuffle-f32 y y 1)))
             (m v128 (v128-mull-lo-i16->i32 (v128-u8x16-or h sign) up))
             (v v128 (v128-fma-f32 z (v128-f32x4-max (v128-shuffle-f32 m m 228) (v128-fma-f32 two98 m two))
                       (v128-unpacklo-i16 z (v128-u8x16-xor (v128-u8x16-and h sign) high))))
             (v0 v128 (v128-dup-lane-f32 v 0)) (v1 v128 (v128-dup-lane-f32 v 1)) (v2 v128 (v128-dup-lane-f32 v 2))
             (v3 v128 (v128-dup-lane-f32 v 3)))
        (put-v128-f32! d g v0) (put-v128-f32! d (+ g 4) v1) (put-v128-f32! d (+ g 5) v1)
        (put-v128-f32! d (+ g 9) v2) (put-v128-f32! d (+ g 13) v3) (put-v128-f32! d (+ g 14) v3))
      (set! i (+ i 1))))
  (return 0))

;; The same for Q8_0 blocks.
(def- spread_q8 ((d (ptr f32 mut)) (w (ptr u8)) (groups i64)) -> i64
  (let ((i i64 0) (z v128 (v128-splat-f32 0.0)) (up v128 (v128-splat-i16 8192)) (two v128 (v128-splat-f32 2.0))
        (two98 v128 (v128-splat-f32 316912650057057350374175801344.0)) (sign v128 (v128-unpacklo-u8 (v128-splat-u8 0) (v128-splat-u8 128)))
        (high v128 (v128-unpacklo-u8 (v128-splat-u8 128) (v128-splat-u8 135))))
    (while (< i groups)
      (let* ((o i64 (* (bit-and i 31) 136)) (g i64 (* (bit-and i 31) 34))
             (y v128 (v128-unpacklo-u8 (v128-unpacklo-u8 (load-v128 w o) (load-v128 w (+ o 68)))
                       (v128-unpacklo-u8 (load-v128 w (+ o 34)) (load-v128 w (+ o 102)))))
             (h v128 (v128-unpacklo-u8 y (v128-shuffle-f32 y y 1)))
             (m v128 (v128-mull-lo-i16->i32 (v128-u8x16-or h sign) up))
             (v v128 (v128-fma-f32 z (v128-f32x4-max (v128-shuffle-f32 m m 228) (v128-fma-f32 two98 m two))
                       (v128-unpacklo-i16 z (v128-u8x16-xor (v128-u8x16-and h sign) high))))
             (v0 v128 (v128-dup-lane-f32 v 0)) (v1 v128 (v128-dup-lane-f32 v 1)) (v2 v128 (v128-dup-lane-f32 v 2))
             (v3 v128 (v128-dup-lane-f32 v 3)))
        (put-v128-f32! d g v0) (put-v128-f32! d (+ g 4) v0) (put-v128-f32! d (+ g 8) v1)
        (put-v128-f32! d (+ g 12) v1) (put-v128-f32! d (+ g 13) v1)
        (put-v128-f32! d (+ g 17) v2) (put-v128-f32! d (+ g 21) v2) (put-v128-f32! d (+ g 25) v3)
        (put-v128-f32! d (+ g 29) v3) (put-v128-f32! d (+ g 30) v3))
      (set! i (+ i 1))))
  (return 0))

;; Binary16 scales of blocks b to nb - 1, one at a time through s.
(def- spread_rest ((d (ptr f32 mut)) (s (ptr f32 mut)) (from i64) (b i64) (nb i64) (bb i64)) -> i64
  (let ((i i64 b))
    (while (< i nb)
      (call-leaf read_half s (+ from (* i bb)) bb 1)
      (let ((g i64 (shr (* i bb) 2)) (v v128 (v128-splat-f32 (load-f32 s 0))))
        (put-v128-f32! d g v)
        (if (= bb 34) (put-v128-f32! d (+ g 4) v))
        (put-v128-f32! d (+ g (if (= bb 34) 5 1)) v))
      (set! i (+ i 1))))
  (return 0))

;; Binary32 scales, whose blocks all start at lane 0 of a group.
(def- spread_wide ((d (ptr f32 mut)) (w (ptr f32)) (nb i64) (lanes i64)) -> i64
  (let ((b i64 0) (g i64 0))
    (while (< b nb)
      (let ((v v128 (v128-splat-f32 (load-f32 w g))))
        (put-v128-f32! d g v)
        (if (= lanes 9) (put-v128-f32! d (+ g 4) v)))
      (set! g (+ g lanes)) (set! b (+ b 1))))
  (return 0))

;; ---- GEMV: rows ----

;; Sums one row over the n weight bytes at w with the ordered x and spread scales. VPDPBUSD with a 1 in byte j extracts
;; that byte of each lane and adds it to the bits of 2^23, which gives the f32 2^23 + nibble. A high nibble in place is
;; 16 times its value, and the bits of 2^19 divide that by 16. The low and high nibbles add up separately, which keeps
;; the chain of dependent steps short. The last vector loads only the bytes that remain.
;;
;; A lane meets many blocks, so an f32 sum alone would drop small terms. `err` collects what each addition to `sum`
;; rounds away, which Knuth's two-sum gives exactly in f32. Stores the 16 sums at `out` and returns the sum of the errors.
(def- row_q4_v512 ((x (ptr f32)) (s (ptr f32)) (w (ptr u8)) (n i64) (out (ptr f32 mut))) -> f32
  (attrs avx512-vnni)
  (let ((c i64 0) (sum f32x16 (v512-setzero-f32)) (err f32x16 (v512-setzero-f32)) (low i32x16 (v512-set1-i32 0x0F0F0F0F))
        (el i32x16 (v512-set1-i32 0x4B000000)) (eh i32x16 (v512-set1-i32 0x49000000))
        (bl f32x16 (v512-set1-f32 8388616.0)) (bh f32x16 (v512-set1-f32 524296.0))
        (p0 i32x16 (v512-set1-i32 1)) (p1 i32x16 (v512-set1-i32 256))
        (p2 i32x16 (v512-set1-i32 65536)) (p3 i32x16 (v512-set1-i32 16777216)))
    (while (< (* c 64) n)
      (let* ((left i64 (- n (* c 64))) (o i64 (* (bit-and c 63) 16))
             (v i32x16 (v512-maskz-loadu-i8 (if (< left 64) (- (shl 1 left) 1) -1) w (* c 64)))
             (lo i32x16 (v512-and-i512 v low)) (hi i32x16 (v512-xor-i512 v lo))
             (y f32x16 (v512-mul-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 el lo p0)) bl) (v512-loadu-f32 x o))))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 el lo p1)) bl) (v512-loadu-f32 x (+ o 640)) y))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 el lo p2)) bl) (v512-loadu-f32 x (+ o 1280)) y))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 el lo p3)) bl) (v512-loadu-f32 x (+ o 1920)) y))
        (let ((z f32x16 (v512-mul-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 eh hi p0)) bh) (v512-loadu-f32 x (+ o 2560)))))
          (set! z (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 eh hi p1)) bh) (v512-loadu-f32 x (+ o 3200)) z))
          (set! z (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 eh hi p2)) bh) (v512-loadu-f32 x (+ o 3840)) z))
          (set! z (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 eh hi p3)) bh) (v512-loadu-f32 x (+ o 4480)) z))
          (let* ((term f32x16 (v512-mul-f32 (v512-add-f32 y z) (v512-loadu-f32 s o))) (next f32x16 (v512-add-f32 sum term))
                 (part f32x16 (v512-sub-f32 next sum)))
            (set! err (v512-add-f32 err (v512-add-f32 (v512-sub-f32 sum (v512-sub-f32 next part)) (v512-sub-f32 term part))))
            (set! sum next))))
      (set! c (+ c 1)))
    (v512-storeu-f32! out 0 sum)
    (return (v512-reduce-add-f32 err))))

;; The same for Q8_0. The weight is the signed operand of VPDPBUSD, and the sum starts at the bits of 1.5 * 2^23.
(def- row_q8_v512 ((x (ptr f32)) (s (ptr f32)) (w (ptr u8)) (n i64) (out (ptr f32 mut))) -> f32
  (attrs avx512-vnni)
  (let ((c i64 0) (sum f32x16 (v512-setzero-f32)) (err f32x16 (v512-setzero-f32)) (e i32x16 (v512-set1-i32 0x4B400000)) (bias f32x16 (v512-set1-f32 12582912.0))
        (p0 i32x16 (v512-set1-i32 1)) (p1 i32x16 (v512-set1-i32 256))
        (p2 i32x16 (v512-set1-i32 65536)) (p3 i32x16 (v512-set1-i32 16777216)))
    (while (< (* c 64) n)
      (let* ((left i64 (- n (* c 64))) (o i64 (* (bit-and c 127) 16))
             (v i32x16 (v512-maskz-loadu-i8 (if (< left 64) (- (shl 1 left) 1) -1) w (* c 64)))
             (y f32x16 (v512-mul-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 e p0 v)) bias) (v512-loadu-f32 x o))))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 e p1 v)) bias) (v512-loadu-f32 x (+ o 1152)) y))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 e p2 v)) bias) (v512-loadu-f32 x (+ o 2304)) y))
        (set! y (v512-fmadd-f32 (v512-sub-f32 (v512-cast-i512->f32 (v512-dpbusd-i32 e p3 v)) bias) (v512-loadu-f32 x (+ o 3456)) y))
        (let* ((term f32x16 (v512-mul-f32 y (v512-loadu-f32 s o))) (next f32x16 (v512-add-f32 sum term))
               (part f32x16 (v512-sub-f32 next sum)))
          (set! err (v512-add-f32 err (v512-add-f32 (v512-sub-f32 sum (v512-sub-f32 next part)) (v512-sub-f32 term part))))
          (set! sum next)))
      (set! c (+ c 1)))
    (v512-storeu-f32! out 0 sum)
    (return (v512-reduce-add-f32 err))))

;; f64 sum of 16 f32 lanes, in four chains.
(def- lanes_sum ((p (ptr f32))) -> f64
  (let ((i i64 0) (a f64 0.0) (b f64 0.0) (c f64 0.0) (d f64 0.0))
    (while (< i 16)
      (set! a (f64+ a (f32->f64 (load-f32 p i)))) (set! b (f64+ b (f32->f64 (load-f32 p (+ i 1)))))
      (set! c (f64+ c (f32->f64 (load-f32 p (+ i 2))))) (set! d (f64+ d (f32->f64 (load-f32 p (+ i 3)))))
      (set! i (+ i 4)))
    (return (f64+ (f64+ a b) (f64+ c d)))))

;; Sums one row over nb blocks at w with the padded x and one scale per block. Sixteen bytes widen to f32 by bit
;; insertion: a low nibble u or a Q8_0 weight + 128 becomes 2^23 plus it, and a high nibble in place becomes 2^19 plus
;; its value. Products add up in pairs, so that a block's f32 sum rounds each only a few times. Scale times that sum is
;; exact in f64, and the row adds up in f64.
(def- row_v128 ((x (ptr f32)) (s (ptr f32)) (w (ptr u8)) (nb i64) (bb i64) (q4 i64)) -> f64
  (let ((b i64 0) (sum f64 0.0) (z v128 (v128-splat-u8 0)) (one v128 (v128-splat-f32 1.0)))
    (while (< b nb)
      (let ((y v128 (v128-splat-f32 0.0)) (h i64 0) (o i64 (+ (* b bb) (- bb (if (= q4 1) 16 32)))) (scale f64 (f32->f64 (load-f32 s b))))
        (while (< h 2)
          (let ((v v128 (load-v128 w (if (= q4 1) o (+ o (* h 16))))) (i i64 (+ (* b 32) (* h 16)))
                (e v128 (v128-splat-i16 0x4B00)) (bias v128 (v128-splat-f32 -8388616.0)))
            (cond
              ((= q4 0) (set! v (v128-u8x16-xor v (v128-splat-u8 128))) (set! bias (v128-splat-f32 -8388736.0)))
              ((= h 0) (set! v (v128-u8x16-and v (v128-splat-u8 15))))
              (else (set! v (v128-u8x16-and v (v128-splat-u8 240))) (set! e (v128-splat-i16 0x4900)) (set! bias (v128-splat-f32 -524296.0))))
            (let* ((lo v128 (v128-unpacklo-u8 v z)) (hi v128 (v128-unpackhi-u8 v z))
                   (p v128 (v128-f32x4-mul (v128-fma-f32 bias (v128-unpacklo-i16 lo e) one) (load-v128-f32 x i)))
                   (q v128 (v128-f32x4-mul (v128-fma-f32 bias (v128-unpacklo-i16 hi e) one) (load-v128-f32 x (+ i 8)))))
              (set! p (v128-fma-f32 p (v128-fma-f32 bias (v128-unpackhi-i16 lo e) one) (load-v128-f32 x (+ i 4))))
              (set! q (v128-fma-f32 q (v128-fma-f32 bias (v128-unpackhi-i16 hi e) one) (load-v128-f32 x (+ i 12))))
              (set! y (v128-f32x4-add y (v128-f32x4-add p q)))))
          (set! h (+ h 1)))
        (set! sum (f64+ sum (f64* (f32->f64 (v128-reduce-add-f32 y)) scale))))
      (set! b (+ b 1)))
    (return sum)))

;; Row j of a GEMV in f64: weight * x is exact, and a block whose sum is 0 adds nothing.
(def- row_exact ((ws i64) (j i64)) -> f64
  (let ((b i64 0) (sum f64 0.0))
    (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
      (let ((k i64 (load-i64 h 0)) (q4 i64 (load-i64 h 5)) (bb i64 (load-i64 h 9))
            (w i64 (+ (load-i64 h 3) (* j (load-i64 h 4)))))
        (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 313344))
          (let-mv ((x (ptr f32 mut)) (_x i64)) (call-leaf f32_at (load-i64 h 1))
            (while (< (* b 32) k)
              (let ((p i64 0) (dot f64 0.0))
                (let-mv ((y (ptr u8)) (_y i64)) (call-leaf bytes_at (+ (+ w (* b bb)) (- bb (if (= q4 1) 16 32))))
                  (while (and (< p 32) (< (+ (* b 32) p) k))
                    (set! dot (f64+ dot (f64* (i64->f64 (call-leaf weight_at y p q4)) (f32->f64 (load-f32 x (+ (* b 32) p))))))
                    (set! p (+ p 1))))
                (if (= (f64-ne dot 0.0) 1)
                  (progn
                    (call-leaf read_scales s (+ w (* b bb)) bb 1 (load-i64 h 6))
                    (set! sum (f64+ sum (f64* dot (f32->f64 (load-f32 s 0))))))))
              (set! b (+ b 1)))))))
    (return sum)))

;; ---- GEMV: driver ----

;; Sum of one row over the nb blocks at `from` on the 512-bit path.
(def- row_v512 ((ws i64) (from i64) (nb i64) (bb i64)) -> f64
  (let ((data i64 (if (< bb 21) 16 32)))
    (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 20480))
      (if (= (- bb data) 2)
        (let-mv ((b (ptr u8)) (_b i64)) (call-leaf bytes_at from)
          (if (= data 16) (call-leaf spread_q4 s b (shr nb 2)) (call-leaf spread_q8 s b (shr nb 2)))
          (let-mv ((one (ptr f32 mut)) (_o i64)) (call-leaf f32_at (+ ws 313344))
            (call-leaf spread_rest s one from (bit-and nb -4) nb bb)))
        (let-mv ((f (ptr f32 mut)) (_f i64)) (call-leaf f32_at from)
          (call-leaf spread_wide s f nb (shr bb 2))))
      (let-mv ((x (ptr f32 mut)) (_x i64)) (call-leaf f32_at ws)
        (let-mv ((w (ptr u8)) (_w i64)) (call-leaf bytes_at (+ from (- bb data)))
          (let-mv ((out (ptr f32 mut)) (_l i64)) (call-leaf f32_at (+ ws 313920))
            (let ((n i64 (+ (* (- nb 1) bb) data)) (err f32 0.0))
              (if (cpu-has-avx512-vnni)
                (progn
                  (if (= data 16) (set! err (call-leaf row_q4_v512 x s w n out)) (set! err (call-leaf row_q8_v512 x s w n out)))
                  (return (f64+ (call-leaf lanes_sum out) (f32->f64 err)))))))))))
  ;; Not reached: row_sum has made the same check.
  (return 0.0))

;; Sum of row slot 11 + slot 16 over the slab that starts at depth block slot 15.
(def- row_sum ((ws i64)) -> f64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (let* ((left i64 (- (call-leaf block_count (load-i64 h 0)) (load-i64 h 15))) (nb i64 (if (< left 128) left 128))
           (bb i64 (load-i64 h 9))
           (from i64 (+ (load-i64 h 3) (+ (* (+ (load-i64 h 11) (load-i64 h 16)) (load-i64 h 4)) (* (load-i64 h 15) bb)))))
      (if (cpu-has-avx512-vnni) (return (call-leaf row_v512 ws from nb bb)))
      (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 313344))
        (call-leaf read_scales s from bb nb (load-i64 h 6))
        (let-mv ((x (ptr f32 mut)) (_x i64)) (call-leaf f32_at ws)
          (let-mv ((w (ptr u8)) (_w i64)) (call-leaf bytes_at from)
            (return (call-leaf row_v128 x s w nb bb (load-i64 h 5)))))))))

;; Computes the batch of slot 12 <= 2,048 rows from row slot 11, over depth slabs of 4,096. The sums stay in f64 in the
;; workspace until the end, so each is rounded once. A result that is not finite or is below 2^-80 is replaced by that of
;; row_exact: f32 steps lose at most 2^-149 each to underflow, which is nothing next to a larger one.
(def- gemv_batch ((ws i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (let-mv ((acc (ptr f64 mut)) (_a i64)) (call-leaf f64_at (+ ws 32768))
      (put-i64! h 15 0)
      (while (< (* (load-i64 h 15) 32) (load-i64 h 0))
        (if (cpu-has-avx512-vnni)
          (let-mv ((s (ptr f32 mut)) (_s i64)) (call-leaf f32_at (+ ws 20480))
            (call-leaf zero_f32 s 1168)
            (call-leaf order_x ws (* (load-i64 h 15) 32)))
          (call-leaf copy_x ws (* (load-i64 h 15) 32)))
        (put-i64! h 16 0)
        (while (< (load-i64 h 16) (load-i64 h 12))
          (let ((v f64 (call-leaf row_sum ws)) (j i64 (load-i64 h 16)))
            (put-f64! acc j (if (= (load-i64 h 15) 0) v (f64+ (load-f64 acc j) v))))
          (put-i64! h 16 (+ (load-i64 h 16) 1)))
        (put-i64! h 15 (+ (load-i64 h 15) 128)))
      (put-i64! h 16 0)
      (let-mv ((y (ptr f32 mut)) (_y i64)) (call-leaf f32_at (load-i64 h 10))
        (while (< (load-i64 h 16) (load-i64 h 12))
          (let* ((j i64 (+ (load-i64 h 11) (load-i64 h 16))) (v f32 (f64->f32 (load-f64 acc (load-i64 h 16))))
                 (size i64 (bit-and (f32->bits v) 0x7fffffff)))
            (if (or (< size 0x17800000) (>= size 0x7f800000)) (set! v (f64->f32 (call-leaf row_exact ws j))))
            (put-f32! y j v))
          (put-i64! h 16 (+ (load-i64 h 16) 1))))))
  (return 0))

;; Runs the matrix-vector product that set_problem wrote to ws, over n rows.
(def- gemv_rows ((ws i64) (n i64)) -> i64
  (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (+ ws 313984))
    (put-i64! h 11 0)
    (while (< (load-i64 h 11) n)
      (let ((left i64 (- n (load-i64 h 11))))
        (put-i64! h 12 (if (< left 2048) left 2048)))
      (call-leaf gemv_batch ws)
      (put-i64! h 11 (+ (load-i64 h 11) 2048))))
  (return 0))

;; 1 when one of k values is not 0.
(def- any_nonzero ((x (ptr f32)) (k i64)) -> i64
  (let ((i i64 0))
    (while (< i k)
      (if (= (f32-ne (load-f32 x i) 0.0) 1) (return 1))
      (set! i (+ i 1))))
  (return 0))

;; Validates a matrix-vector product, then runs it. x = 0 gives y = 0 without the f64 rows that every sum would need.
(def- run_gemv ((n i64) (k i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64) (x (ptr u8)) (xl i64) (y (ptr u8 mut)) (yl i64)
                (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (= (call-leaf in_range n k) 0) (u> wide 1) (= (call-leaf buffers_ok x xl w wl y yl ws sl) 0)) (return -1))
  (let ((wn i64 (* n (* (call-leaf block_count k) (call-leaf block_bytes q4 wide)))) (xn i64 (* k 4)))
    (if (or (> xn xl) (> wn wl) (> (* n 4) yl) (< (call-leaf v512_vnni_check_overlap x xn w wn y (* n 4) ws 314240) 0))
      (return -1))
    (if (= n 0) (return 0))
    (let-mv ((v (ptr f32 mut)) (_v i64)) (call-leaf f32_at (ptr-addr x))
      (if (= (call-leaf any_nonzero v k) 0)
        (let-mv ((out (ptr f32 mut)) (_o i64)) (call-leaf f32_at (ptr-addr y))
          (return (call-leaf zero_out out 1 n n)))))
    (return (call-leaf gemv_rows (call-leaf set_problem ws k (ptr-addr x) (ptr-addr w) (ptr-addr y) q4 wide n) n))))

;; y[n] = W[n,k] * x[k] for Q4_0 rows W.
(def v512_q4_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64) (y (ptr u8 mut)) (yl i64)
                         (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 1 wide x xl y yl ws sl)))

;; y[n] = W[n,k] * x[k] for Q8_0 rows W.
(def v512_q8_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64) (y (ptr u8 mut)) (yl i64)
                         (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 0 wide x xl y yl ws sl)))
