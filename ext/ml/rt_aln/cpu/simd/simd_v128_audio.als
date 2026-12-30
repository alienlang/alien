;;; Freestanding audio on baseline x86-64 SSE2 and AArch64 NEON. Build with
;;; --allow-fp-simd --verify-ir. No allocation, imports, or mutable state.
;;; The four kernels take a final by-value dispatch word from v128_audio_init.
;;; Hosts pass nonzero to init to disable SIMD (e.g. for ALIEN_NO_SIMD=1).
;;;
;;; Target selection via --quoted-def (Typed Alien-S has no arch-id query, so
;;; the caller picks address validation at compile time to match --target):
;;;   --quoted-def v128-audio-x64 for --target x86-64-linux and x86-64-none.
;;;     Keeps the full 64-bit checks verbatim: null means the address itself
;;;     is zero, no range may wrap past 2^64, and different top bytes are
;;;     different memory (tagged aliases are disjoint). The exported overlap
;;;     checker still treats an empty range as overlapping nothing, even at
;;;     null, although every kernel span must be non-null.
;;;   --quoted-def v128-audio-a64 for --target aarch64-linux and aarch64-none.
;;;     Applies AArch64 Top Byte Ignore (TBI), where the hardware ignores
;;;     bits[63:56]. Android MTE and HWASan tags such as 0xb4 and 0xb5 live in
;;;     that byte, so validation untags every address copy with AND
;;;     0x00ffffffffffffff before the null, range and overlap tests. Untagged
;;;     zero counts as null and is refused even for empty work, an empty range
;;;     or a zero capacity (so 0xb400000000000000 and 0xb500000000000000 are
;;;     null). A declared span or checked range may end exactly at 2^56, but
;;;     one byte past that limit is refused. The same low 56 bits under 0xb4
;;;     versus 0xb5, or 0xb4 versus untagged, are the same memory, while
;;;     read-only spans may still alias each other. Memory accesses keep the
;;;     caller's original tagged pointer, because only the validation copies
;;;     lose the top byte.
;;; Omitting the selector fails closed, because the file then contains no
;;; leaves. A wrong selector is unsafe, not merely strict. The x64 definitions
;;; on AArch64 would accept a tagged null, treat differently tagged aliases as
;;; disjoint and then overwrite an unread input, and accept a span crossing
;;; 2^56 whose accesses wrap in the low 56 bits. The a64 definitions on
;;; x86-64 would strip meaningful high bits, reject valid high ranges, and
;;; conflate distinct addresses. Only the test suite builds the a64
;;; definitions for an x86-64 host. There, kernels get tagged pointers only in
;;; refused or empty calls, and the overlap checker never dereferences any.
;;; Inner quoted forms start at column zero for the test fault mutator.
;;;
;;; Capacities count f32 samples or u32 bounds, not bytes. Supply non-null,
;;; caller-owned spans. Before writing, validate all dimensions, declared byte
;;; ranges and bounds; declared write spans must not intersect any other span,
;;; even for empty work. Read-only spans may alias. Only used elements are accessed.
;;; Return -1 on invalid input, 0 for empty work or scalar, 1 if SIMD did work.
;;; Use round-to-nearest with gradual underflow (no DAZ/FTZ). Windowing and
;;; overlap-add require 1 <= hop <= n_fft and consume only complete frames.
;;; Overlap-add clears sound and scratch. The scalar loop adds each full f64
;;; product to the previous f32 running sum before narrowing, and AArch64
;;; NEON fused multiply-add likewise rounds only the updated f32 sum. A
;;; product outside f32 range can cancel; an already overflowed f32 running
;;; sum cannot recover. Baseline SSE2 has no fused multiply-add and Typed
;;; Alien-S has no packed f32-to-f64 conversion, so v128-fma-f32 would round
;;; x86-64 products early. Both x86-64 modes therefore use the same unrolled
;;; f64 scalar overlap-add and return 0 for that kernel.
;;;
;;; Mel reads only [lo, hi) of each band. Widths below 20 go straight to
;;; scalar (no magnitude scan); widths above 4096 stay in f64 to limit f32
;;; accumulation error. Intermediate widths screen both operands per band
;;; before the dot. For K terms in a SIMD dot, let
;;; u = 2^-24 and g = (K+1)*u / (1 - (K+1)*u). For finite inputs and no
;;; intermediate overflow the absolute error versus the exact dot is bounded
;;; by g * sum(|p*w|) + (1+g) * K * 2^-150. Each product can contribute one
;;; underflow rounding error; adding two f32s cannot round a subnormal sum.
;;; Scalar dots add exact f64 products in bin order, then narrow once. Their
;;; bound is (1+u)*gamma(K, 2^-53)*sum(|p*w|) + u*sum(|p*w|) + 2^-150,
;;; with gamma(k, e) = k*e / (1 - k*e), for finite non-overflowing results.

;; Shared kernels and arch-independent helpers. Extracted only as part of
;; v128-audio-x64 or v128-audio-a64, never alone (address helpers come from
;; the matching addr group).
(def v128-audio-common ()
  '(
(def v128_audio_init ((disable i64)) -> i64
  (return (if (= disable 0) 1 0)))

;; Only the initialized SIMD value enables vector code. Zero initializes to scalar.
(def v128_audio_has_simd ((mode i64)) -> i64
  (return (if (= mode 1) 1 0)))

;; After span validation, compares declared extents in elements rather than used
;; lengths. The selected address group supplies audio-span-ok and the exported
;; checker below, and those two helpers are the only pointer validation here.
(def- audio-overlaps ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (call-leaf v128_audio_check_overlap a (shl an 2) b (shl bn 2))))

;; Caps products and their byte offsets at 2^60 elements and 2^62 bytes.
(def- audio-frame-ok ((frames i64) (n i64) (hop i64)) -> i64
  (return (if (or (u> frames 1073741824) (u> n 1073741824) (< hop 1) (> hop n)) 0 1)))

;; Extent of a complete, strided frame sequence after dimension validation.
(def- audio-samples ((frames i64) (n i64) (hop i64)) -> i64
  (return (if (= frames 0) 0 (+ (* (- frames 1) hop) n))))

;; Writes consecutive windowed rows. Scalar tails never touch adjacent memory.
(def v128_apply_window_f32 ((out (ptr f32 mut)) (out_len i64) (x (ptr f32)) (x_len i64) (win (ptr f32)) (win_len i64)
                           (frames i64) (n_fft i64) (hop i64) (mode i64)) -> i64
  (if (= (call-leaf audio-frame-ok frames n_fft hop) 0) (return -1))
  (let ((nx i64 (call-leaf audio-samples frames n_fft hop)) (ny i64 (* frames n_fft)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr x) x_len) 0)
          (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr win) win_len) 0))
      (return -1)))
  (if (= frames 0) (return 0))
  (let* ((full i64 (if (= mode 1) (bit-and n_fft -4) 0)) (f i64 0) (xo i64 0) (yo i64 0))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i full)
          (ptr-put-v128! out (+ yo i) (v128-f32x4-mul (ptr-load-v128 x (+ xo i)) (ptr-load-v128 win i)))
          (set! i (+ i 4)))
        (while (< i n_fft)
          (ptr-put-f32! out (+ yo i) (f32* (ptr-load-f32 x (+ xo i)) (ptr-load-f32 win i)))
          (set! i (+ i 1))))
      (set! xo (+ xo hop))
      (set! yo (+ yo n_fft))
      (set! f (+ f 1)))
    (return (if (> full 0) 1 0))))

;; Writes the sum of two f32 squares, rounded separately on both architectures.
(def v128_power_spectrum_f32 ((out (ptr f32 mut)) (out_len i64) (re (ptr f32)) (re_len i64) (im (ptr f32)) (im_len i64)
                              (n i64) (mode i64)) -> i64
  (if (u> n 1073741824) (return -1))
  (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len n) 0)
        (= (call-leaf audio-span-ok (ptr-addr re) re_len n) 0)
        (= (call-leaf audio-span-ok (ptr-addr im) im_len n) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr re) re_len) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr im) im_len) 0))
    (return -1))
  (let ((i i64 0) (full i64 (if (= mode 1) (bit-and n -4) 0)))
    (while (< i full)
      (let ((r v128 (ptr-load-v128 re i)) (j v128 (ptr-load-v128 im i)))
        (ptr-put-v128! out i (v128-f32x4-add (v128-f32x4-mul r r) (v128-f32x4-mul j j))))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((r f32 (ptr-load-f32 re i)) (j f32 (ptr-load-f32 im i)))
        (ptr-put-f32! out i (f32+ (f32* r r) (f32* j j))))
      (set! i (+ i 1)))
    (return (if (> full 0) 1 0))))

;; Accumulates one band in f64, including any cancellation, then narrows once.
(def- audio-mel-dot64 ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> f32
  (let ((acc f64 0.0))
    (while (< i end)
      (set! acc (f64+ acc (f64* (f32->f64 (ptr-load-f32 p (+ po i))) (f32->f64 (ptr-load-f32 w (+ wo i))))))
      (set! i (+ i 1)))
    (return (f64->f32 acc))))

;; Integer-only scan of this band's operands, including the tail. One exponent
;; of at least 174 (|x| >= 2^47, Inf or NaN) sends only this dot to f64. At
;; most 4096 products below 2^94 keep every f32 sum far below overflow.
(def- audio-mel-needs-f64 ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> i64
  (let ((limit v128 (v128-splat-i32 173)) (bad v128 (v128-splat-i32 0)))
    (while (<= (+ i 4) end)
      (let ((pe v128 (v128-i32x4-lshr (v128-i32x4-shl (ptr-load-v128 p (+ po i)) 1) 24))
            (we v128 (v128-i32x4-lshr (v128-i32x4-shl (ptr-load-v128 w (+ wo i)) 1) 24)))
        (set! bad (v128-i32x4-add bad (v128-i32x4-add (v128-i32x4-gt pe limit) (v128-i32x4-gt we limit)))))
      (set! i (+ i 4)))
    (if (!= (v128-reduce-add-i32 bad) 0) (return 1))
    (while (< i end)
      (if (or (>= (bit-and (f32->bits (ptr-load-f32 p (+ po i))) 0x7fffffff) 0x57000000)
            (>= (bit-and (f32->bits (ptr-load-f32 w (+ wo i))) 0x7fffffff) 0x57000000))
        (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Four partial sums and a scalar tail; called only for bounded safe bands.
(def- audio-mel-dot32 ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> f32
  (let ((acc v128 (v128-splat-f32 0.0)) (tail f32 0.0))
    (while (<= (+ i 4) end)
      (set! acc (v128-f32x4-add acc (v128-f32x4-mul (ptr-load-v128 p (+ po i)) (ptr-load-v128 w (+ wo i)))))
      (set! i (+ i 4)))
    (while (< i end)
      (set! tail (f32+ tail (f32* (ptr-load-f32 p (+ po i)) (ptr-load-f32 w (+ wo i)))))
      (set! i (+ i 1)))
    (return (f32+ (v128-reduce-add-f32 acc) tail))))

;; Validates all bands before writing, even when the frame count is zero. Returns
;; the maximum width so narrow banks take the exact same inner loop in both modes.
(def- audio-mel-max-width ((lo (ptr u32)) (hi (ptr u32)) (bins i64) (bands i64)) -> i64
  (let ((m i64 0) (width i64 0))
    (while (< m bands)
      (let* ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)) (n i64 (- end start)))
        (if (or (< n 0) (> end bins)) (return -1))
        (if (> n width) (set! width n)))
      (set! m (+ m 1)))
    (return width)))

;; Projects packed power rows through packed weight rows with half-open u32 bounds.
(def v128_mel_filterbank_f32 ((out (ptr f32 mut)) (out_len i64) (p (ptr f32)) (p_len i64) (w (ptr f32)) (w_len i64)
                              (lo (ptr u32)) (lo_len i64) (hi (ptr u32)) (hi_len i64)
                              (frames i64) (bins i64) (bands i64) (mode i64)) -> i64
  (if (or (u> frames 1073741824) (u> bins 1073741824) (< bins 1) (u> bands 1073741824)) (return -1))
  (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len (* frames bands)) 0)
        (= (call-leaf audio-span-ok (ptr-addr p) p_len (* frames bins)) 0)
        (= (call-leaf audio-span-ok (ptr-addr w) w_len (* bands bins)) 0)
        (= (call-leaf audio-span-ok (ptr-addr lo) lo_len bands) 0)
        (= (call-leaf audio-span-ok (ptr-addr hi) hi_len bands) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr p) p_len) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr w) w_len) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr lo) lo_len) 0)
        (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr hi) hi_len) 0))
    (return -1))
  (let* ((max-width i64 (call-leaf audio-mel-max-width lo hi bins bands))
         (wide i64 (if (and (>= max-width 20) (= mode 1)) 1 0))
         (f i64 0) (po i64 0) (y i64 0) (used i64 0))
    (if (< max-width 0) (return -1))
    (if (or (= frames 0) (= bands 0)) (return 0))
    (while (< f frames)
      (let ((m i64 0) (wo i64 0))
        (while (< m bands)
          (let* ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)) (width i64 (- end start)))
            (if (and (= wide 1) (>= width 20) (<= width 4096)
                     (= (call-leaf audio-mel-needs-f64 p w po wo start end) 0))
              (progn
                (ptr-put-f32! out (+ y m) (call-leaf audio-mel-dot32 p w po wo start end))
                (set! used 1))
              (ptr-put-f32! out (+ y m) (call-leaf audio-mel-dot64 p w po wo start end))))
          (set! wo (+ wo bins))
          (set! m (+ m 1))))
      (set! po (+ po bins))
      (set! y (+ y bands))
      (set! f (+ f 1)))
    (return used)))

;; Clears both synthesis spans four samples at a time, then any tail.
(def- audio-ola-clear ((out (ptr f32 mut)) (energy (ptr f32 mut)) (samples i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 4) samples)
      (ptr-put-f32! out i 0.0) (ptr-put-f32! energy i 0.0)
      (ptr-put-f32! out (+ i 1) 0.0) (ptr-put-f32! energy (+ i 1) 0.0)
      (ptr-put-f32! out (+ i 2) 0.0) (ptr-put-f32! energy (+ i 2) 0.0)
      (ptr-put-f32! out (+ i 3) 0.0) (ptr-put-f32! energy (+ i 3) 0.0)
      (set! i (+ i 4)))
    (while (< i samples)
      (ptr-put-f32! out i 0.0)
      (ptr-put-f32! energy i 0.0)
      (set! i (+ i 1))))
  (return 0))

;; Divides by the squared-window energy four samples at a time. Zero energy
;; yields +0, including when a nonzero window's square underflows.
(def- audio-ola-normalize ((out (ptr f32 mut)) (energy (ptr f32)) (samples i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 4) samples)
      (let ((e0 f32 (ptr-load-f32 energy i)))
        (ptr-put-f32! out i (if (= (bit-and (f32->bits e0) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out i) e0))))
      (let ((e1 f32 (ptr-load-f32 energy (+ i 1))))
        (ptr-put-f32! out (+ i 1) (if (= (bit-and (f32->bits e1) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out (+ i 1)) e1))))
      (let ((e2 f32 (ptr-load-f32 energy (+ i 2))))
        (ptr-put-f32! out (+ i 2) (if (= (bit-and (f32->bits e2) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out (+ i 2)) e2))))
      (let ((e3 f32 (ptr-load-f32 energy (+ i 3))))
        (ptr-put-f32! out (+ i 3) (if (= (bit-and (f32->bits e3) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out (+ i 3)) e3))))
      (set! i (+ i 4)))
    (while (< i samples)
      (let ((e f32 (ptr-load-f32 energy i)))
        (ptr-put-f32! out i (if (= (bit-and (f32->bits e) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out i) e))))
      (set! i (+ i 1))))
  (return 0))

;; Adds consecutive inverse FFT rows with four independent f64 updates per
;; iteration. Every product of finite f32 operands is exact in f64, so the
;; unrolling changes only instruction scheduling, never rounding or order
;; within a sample: frames still arrive in order and each running sum is
;; narrowed to f32 before the next frame touches it.
(def- audio-ola-scalar ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                        (frames i64) (n i64) (hop i64) (samples i64)) -> i64
  (call-leaf audio-ola-clear out energy samples)
  (let ((f i64 0) (xo i64 0) (yo i64 0) (n4 i64 (bit-and n -4)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i n4)
          (let ((v0 f64 (f32->f64 (ptr-load-f32 win i))) (j0 i64 (+ yo i)))
            (ptr-put-f32! out j0
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo i))) v0) (f32->f64 (ptr-load-f32 out j0)))))
            (ptr-put-f32! energy j0 (f64->f32 (f64+ (f64* v0 v0) (f32->f64 (ptr-load-f32 energy j0))))))
          (let ((v1 f64 (f32->f64 (ptr-load-f32 win (+ i 1)))) (j1 i64 (+ yo (+ i 1))))
            (ptr-put-f32! out j1
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo (+ i 1)))) v1) (f32->f64 (ptr-load-f32 out j1)))))
            (ptr-put-f32! energy j1 (f64->f32 (f64+ (f64* v1 v1) (f32->f64 (ptr-load-f32 energy j1))))))
          (let ((v2 f64 (f32->f64 (ptr-load-f32 win (+ i 2)))) (j2 i64 (+ yo (+ i 2))))
            (ptr-put-f32! out j2
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo (+ i 2)))) v2) (f32->f64 (ptr-load-f32 out j2)))))
            (ptr-put-f32! energy j2 (f64->f32 (f64+ (f64* v2 v2) (f32->f64 (ptr-load-f32 energy j2))))))
          (let ((v3 f64 (f32->f64 (ptr-load-f32 win (+ i 3)))) (j3 i64 (+ yo (+ i 3))))
            (ptr-put-f32! out j3
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo (+ i 3)))) v3) (f32->f64 (ptr-load-f32 out j3)))))
            (ptr-put-f32! energy j3 (f64->f32 (f64+ (f64* v3 v3) (f32->f64 (ptr-load-f32 energy j3))))))
          (set! i (+ i 4)))
        (while (< i n)
          (let ((v f64 (f32->f64 (ptr-load-f32 win i))) (j i64 (+ yo i)))
            (ptr-put-f32! out j
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo i))) v) (f32->f64 (ptr-load-f32 out j)))))
            (ptr-put-f32! energy j (f64->f32 (f64+ (f64* v v) (f32->f64 (ptr-load-f32 energy j))))))
          (set! i (+ i 1))))
      (set! xo (+ xo n))
      (set! yo (+ yo hop))
      (set! f (+ f 1))))
  (call-leaf audio-ola-normalize out energy samples)
  (return 0))

;; Writes the strided synthesis span and a same-length squared-window scratch.
(def v128_overlap_add_f32 ((out (ptr f32 mut)) (out_len i64) (energy (ptr f32 mut)) (e_len i64) (x (ptr f32)) (x_len i64)
                           (win (ptr f32)) (win_len i64) (frames i64) (n_fft i64) (hop i64) (mode i64)) -> i64
  (if (= (call-leaf audio-frame-ok frames n_fft hop) 0) (return -1))
  (let ((ny i64 (call-leaf audio-samples frames n_fft hop)) (nx i64 (* frames n_fft)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr energy) e_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr energy) e_len) 0)
          (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr x) x_len) 0)
          (!= (call-leaf audio-overlaps (ptr-addr out) out_len (ptr-addr win) win_len) 0)
          (!= (call-leaf audio-overlaps (ptr-addr energy) e_len (ptr-addr x) x_len) 0)
          (!= (call-leaf audio-overlaps (ptr-addr energy) e_len (ptr-addr win) win_len) 0))
      (return -1))
    (if (= frames 0) (return 0))
    (return (call-leaf audio-ola-run out energy x win frames n_fft hop ny mode))))
))

;; Full 64-bit address validation for x86-64 targets.
(def v128-audio-x64-addr ()
  '(
;; Full 64-bit overlap: null means the tagged address is zero and any
;; non-wrapping range is valid. Different top bytes are different memory.
;; Returns 1 for intersecting half-open bytes, 0 for disjoint, -1 for null/wrap.
;; Empty spans do not intersect, but cannot hide an invalid other span.
(def v128_audio_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (and (!= an 0) (or (= a 0) (u< ae a)))
          (and (!= bn 0) (or (= b 0) (u< be b))))
      (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Full 64-bit span check: null means the tagged address is zero.
;; Reject invalid capacities before scaling by four, then check the full extent.
(def- audio-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (if (or (= p 0) (< cap need) (u> cap 0x3fffffffffffffff)) (return 0))
  (return (if (u< (+ p (shl cap 2)) p) 0 1)))

;; Baseline SSE2 overlap-add stays scalar in both modes (see the header): a
;; packed f32 product would round before the running sum could cancel it.
(def- audio-ola-run ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                     (frames i64) (n i64) (hop i64) (samples i64) (mode i64)) -> i64
  (return (call-leaf audio-ola-scalar out energy x win frames n hop samples)))
))

;; TBI address validation for AArch64 targets.
(def v128-audio-a64-addr ()
  '(
;; AArch64 TBI overlap: untag both bases (the hardware ignores the top byte)
;; before the null, range and intersection tests. The same low 56 bits under
;; different tags are the same memory. Untagged zero is null even for an empty
;; range, and comparing each length with the room below 2^56 allows an end
;; exactly there while refusing one byte more, without ever forming a
;; wrapping end address. An empty range at a real address overlaps nothing.
(def v128_audio_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= ua 0) (= ub 0)
            (u> an (- 0x0100000000000000 ua))
            (u> bn (- 0x0100000000000000 ub))) (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< ua (+ ub bn)) (u< ub (+ ua an))) 1 0))))

;; AArch64 TBI span check: untag the declared base before the null test, so a
;; tagged null fails even when the work and the capacity are both empty. The
;; word-count bound keeps cap*4 inside u64, and that byte count may use all the
;; room below 2^56 but not one byte more. Access keeps the original pointer.
(def- audio-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (let ((up u64 (bit-and p 0x00ffffffffffffff)))
    (if (or (= up 0) (< cap need) (u> cap 0x3fffffffffffffff)) (return 0))
    (return (if (u<= (shl cap 2) (- 0x0100000000000000 up)) 1 0))))

;; NEON fused multiply-add keeps each full product until it rounds the updated
;; f32 running sum, matching the scalar loop's range. Tails use that scalar
;; f64 update, and normalization is shared.
(def- audio-ola-wide ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                      (frames i64) (n i64) (hop i64) (samples i64)) -> i64
  (let ((i i64 0) (z v128 (v128-splat-f32 0.0)))
    (while (<= (+ i 4) samples)
      (ptr-put-v128! out i z)
      (ptr-put-v128! energy i z)
      (set! i (+ i 4)))
    (while (< i samples)
      (ptr-put-f32! out i 0.0)
      (ptr-put-f32! energy i 0.0)
      (set! i (+ i 1))))
  (let ((f i64 0) (xo i64 0) (yo i64 0) (n4 i64 (bit-and n -4)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i n4)
          (let ((v v128 (ptr-load-v128 win i)) (j i64 (+ yo i)))
            (ptr-put-v128! out j (v128-fma-f32 (ptr-load-v128 out j) (ptr-load-v128 x (+ xo i)) v))
            (ptr-put-v128! energy j (v128-fma-f32 (ptr-load-v128 energy j) v v)))
          (set! i (+ i 4)))
        (while (< i n)
          (let ((v f64 (f32->f64 (ptr-load-f32 win i))) (j i64 (+ yo i)))
            (ptr-put-f32! out j
              (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo i))) v) (f32->f64 (ptr-load-f32 out j)))))
            (ptr-put-f32! energy j (f64->f32 (f64+ (f64* v v) (f32->f64 (ptr-load-f32 energy j))))))
          (set! i (+ i 1))))
      (set! xo (+ xo n))
      (set! yo (+ yo hop))
      (set! f (+ f 1))))
  (call-leaf audio-ola-normalize out energy samples)
  (return 1))

;; AArch64 uses NEON only when a full four-lane block exists in every frame.
(def- audio-ola-run ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                     (frames i64) (n i64) (hop i64) (samples i64) (mode i64)) -> i64
  (return (if (and (= mode 1) (>= n 4))
            (call-leaf audio-ola-wide out energy x win frames n hop samples)
            (call-leaf audio-ola-scalar out energy x win frames n hop samples))))

))

;; Full x86-64 module: shared code plus 64-bit address validation.
(def v128-audio-x64 () (append (v128-audio-common) (v128-audio-x64-addr)))

;; Full AArch64 module: shared code plus TBI address validation.
(def v128-audio-a64 () (append (v128-audio-common) (v128-audio-a64-addr)))
