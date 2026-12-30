;;; Vision runtime for ampk_run.c: admission, AMPK-RS1 resize, IMAGE_NORM, PATCH_EMBED gather, CLS_PREPEND, POOL and L2_NORM.
;;; Compiled with --allow-fp-simd --hidden -Os for x86-64-none, aarch64-none, aarch64-apple-none and wasm32-none:
;;; 0 UND, 0 libm, 0 FMA, bit-exact with C11 -ffp-contract=off. C keeps the worker pool and the FP bracket,
;;; because Typed Alien-S has no indirect calls, callback addresses or C calls on wasm32-none.

;; The target folds this layout size to the native word width.
(struct-layout VisWord (word usize))

;; Private helper: Q22 fixed-point clip to [0, 255].
(def- vi_clip8 ((v i64)) -> i64
  (if (<= v 0) (return 0))
  (let ((q i64 (shr v 22)))
    (return (if (> q 255) 255 q))))

;; Q22 bicubic (a = -0.5) coefficients of output index o for an n -> big_n axis; returns tap count (0 on overflow).
(def ampk_vis_e10_axis_coefs ((n i64) (big_n i64) (o i64) (kmax i64)
                              (out_min (slice u8 mut)) (k_out (slice u8 mut))) -> i64
  (if (or (<= n 0) (> n 4096) (<= big_n 0) (> big_n 16777216) (< o 0) (>= o big_n)
          (<= kmax 0) (> kmax 16385) (slice-null? out_min) (slice-null? k_out) (< (len out_min) 4)
          (< (len k_out) (shl kmax 2))) (return 0))
  (let* ((sn i64 (if (> n big_n) n big_n))
         (c2 i64 (* (+ (shl o 1) 1) n))
         (lo i64 (+ (- c2 (shl sn 2)) big_n))
         (hi i64 (+ (+ c2 (shl sn 2)) big_n))
         (bn2 i64 (shl big_n 1)))
    (let* ((xmin i64 (if (<= lo 0) 0 (udiv lo bn2)))
           (xmax0 i64 (if (<= hi 0) 0 (udiv hi bn2)))
           (xmax i64 (if (> xmax0 n) n xmax0))
           (sn2 i64 (shl sn 1)) (sn4 i64 (shl sn 2)))
      (if (or (<= xmax xmin) (> (- xmax xmin) kmax)) (return 0))
      (let ((cnt i64 (- xmax xmin)) (ww i64 0) (i i64 0))
        (while (< i cnt)
          (let* ((d i64 (- (* (+ (shl (+ xmin i) 1) 1) big_n) c2))
                 (a i64 (if (< d 0) (- 0 d) d))
                 (tv i64 (udiv (+ (* a 131072) sn2) sn4))
                 (w i64 0) (ko i64 (shl i 2)))
            (if (< tv 0x20000)
              (let* ((t2 i64 (* tv tv))
                     (t3 i64 (* t2 tv))
                     (num i64 (if (< tv 0x10000)
                                (+ (- (* 3 t3) (* 5 (shl t2 16))) 0x2000000000000)
                                (+ (- (+ (- 0 t3) (* 5 (shl t2 16))) (shl tv 35)) 0x4000000000000))))
                (set! w (if (>= num 0) (shr (+ num 0x100000000) 33) (- 0 (shr (+ (- 0 num) 0x100000000) 33))))))
            (put-u32! k_out ko (bit-and w 0xFFFFFFFF))
            (set! ww (+ ww w)))
          (set! i (+ i 1)))
        (let ((j i64 0) (ww2 i64 (shl ww 1)))
          (while (< j cnt)
            (let* ((ko i64 (shl j 2))
                   (w i64 (sar (shl (load-u32 k_out ko) 32) 32))
                       (aw i64 (if (< w 0) (- 0 w) w))
                       (q i64 (if (> ww 0) (udiv (+ (shl aw 23) ww) ww2) 0))
                       (qs i64 (if (< w 0) (- 0 q) q)))
                  (put-u32! k_out ko (bit-and qs 0xFFFFFFFF)))
            (set! j (+ j 1))))
        (put-u32! out_min 0 (bit-and xmin 0xFFFFFFFF))
        (return cnt)))))

;; Horizontal Q22 bicubic pass over one HWC RGB source row into dst[0..3*s).
(def ampk_vis_e10_hrow ((xmin (slice u8)) (xlen (slice u8)) (xk (slice u8))
                        (src (slice u8)) (dst (slice u8 mut)) (s i64) (km i64)) -> i64
  (if (or (<= s 0) (> s 4096) (<= km 0) (> km 16385)) (return 0))
  (let* ((s4 i64 (shl s 2)) (s3 i64 (* 3 s)) (km4 i64 (shl km 2)) (xk_need i64 (shl (* s km) 2)))
    (if (or (slice-null? xmin) (slice-null? xlen) (slice-null? xk) (slice-null? src) (slice-null? dst)
            (< (len dst) s3) (< (len xmin) s4) (< (len xlen) s4) (< (len xk) xk_need) (> (len src) 12288)) (return 0))
    (let ((j4 i64 0) (d i64 0) (kb i64 0))
      (while (< j4 s4)
        (let* ((xl i64 (load-u32 xlen j4))
               (p i64 (* 3 (load-u32 xmin j4)))
               (p_end i64 (+ p (* 3 xl)))
               (ko i64 kb)
               (k_end i64 (+ kb (shl xl 2)))
               (a0 i64 0x200000) (a1 i64 0x200000) (a2 i64 0x200000))
          ;; p starts at 3*xmin and advances 3 per tap. The coefficient cursor advances 4 per tap.
          ;; The full pixel span check covers all three source reads for every tap.
          (if (or (= xl 0) (> xl km) (> p_end (len src))) (return 0))
          ;; Native 64-bit targets load and sign-extend two taps at a time.
          ;; Wasm32 uses single taps to keep its checked address arithmetic compact.
          (while (and (= (sizeof VisWord) 8) (< (+ ko 4) k_end))
            (let* ((pair i64 (load-u64 xk ko))
                   (k0 i64 (sar (shl pair 32) 32)) (k1 i64 (sar pair 32)))
              (set! a0 (+ (+ a0 (* (at-unchecked src p) k0)) (* (at-unchecked src (+ p 3)) k1)))
              (set! a1 (+ (+ a1 (* (at-unchecked src (+ p 1)) k0)) (* (at-unchecked src (+ p 4)) k1)))
              (set! a2 (+ (+ a2 (* (at-unchecked src (+ p 2)) k0)) (* (at-unchecked src (+ p 5)) k1))))
            (set! p (+ p 6))
            (set! ko (+ ko 8)))
          (while (< ko k_end)
            (let ((ki i64 (sar (shl (load-u32 xk ko) 32) 32)))
              (set! a0 (+ a0 (* (at-unchecked src p) ki)))
              (set! a1 (+ a1 (* (at-unchecked src (+ p 1)) ki)))
              (set! a2 (+ a2 (* (at-unchecked src (+ p 2)) ki))))
            ;; The paired loop leaves at most one tap on a 64-bit target.
            (if (= (sizeof VisWord) 8) (break))
            (set! p (+ p 3))
            (set! ko (+ ko 4)))
          (let* ((q0 i64 (shr a0 22)) (q1 i64 (shr a1 22)) (q2 i64 (shr a2 22))
                 (c0 i64 (if (<= a0 0) 0 (if (> q0 255) 255 q0)))
                 (c1 i64 (if (<= a1 0) 0 (if (> q1 255) 255 q1)))
                 (c2 i64 (if (<= a2 0) 0 (if (> q2 255) 255 q2))))
            (put-u16! dst d (bit-and (bit-or c0 (shl c1 8)) 65535))
            (put! dst (+ d 2) (bit-and c2 255))))
        (set! j4 (+ j4 4))
        (set! d (+ d 3))
        (set! kb (+ kb km4)))
      (return 1))))

;; Vertical Q22 bicubic pass over km-row ring buffer into dst[0..rb) (4-byte unrolled + scalar tail).
(def ampk_vis_e10_vrow ((ring (slice u8)) (yk (slice u8)) (dst (slice u8 mut))
                        (rb i64) (sl0 i64) (km i64) (ylen i64)) -> i64
  (if (or (<= rb 0) (> rb 12288) (<= km 0) (> km 16385) (< sl0 0) (>= sl0 km) (<= ylen 0) (> ylen km)) (return 0))
  (let* ((k_end i64 (shl ylen 2)) (r_off i64 (* sl0 rb))
         (first i64 (- km sl0)) (split i64 (shl (if (< first ylen) first ylen) 2))
         (b i64 0))
    (if (or (slice-null? ring) (slice-null? yk) (slice-null? dst)
            (< (len dst) rb) (< (len ring) (* rb km)) (< (len yk) k_end)) (return 0))
    ;; rp is a ring slot times rb plus b. It wraps once because ylen <= km.
    ;; b <= rb - 4 covers all four byte loads, including the overlapping last word.
    (if (>= rb 4)
      (let ((last i64 (- rb 4)))
        (while (<= b last)
          (let ((a0 i64 0x200000) (a1 i64 0x200000) (a2 i64 0x200000) (a3 i64 0x200000)
                (ko i64 0) (rp i64 (+ r_off b)))
            (while (< ko k_end)
              (let ((ki i64 (sar (shl (load-u32 yk ko) 32) 32)))
                (set! a0 (+ a0 (* (at-unchecked ring rp) ki)))
                (set! a1 (+ a1 (* (at-unchecked ring (+ rp 1)) ki)))
                (set! a2 (+ a2 (* (at-unchecked ring (+ rp 2)) ki)))
                (set! a3 (+ a3 (* (at-unchecked ring (+ rp 3)) ki))))
              (set! ko (+ ko 4))
              (set! rp (if (= ko split) b (+ rp rb))))
            (let ((c0 i64 (call-leaf vi_clip8 a0)) (c1 i64 (call-leaf vi_clip8 a1))
                  (c2 i64 (call-leaf vi_clip8 a2)) (c3 i64 (call-leaf vi_clip8 a3)))
              (put-u32! dst b (bit-and (bit-or (bit-or c0 (shl c1 8)) (bit-or (shl c2 16) (shl c3 24))) 0xFFFFFFFF))))
          (if (= b last) (return 1))
          (set! b (if (> (+ b 4) last) last (+ b 4))))))
    ;; The same ring invariant covers each byte of a row shorter than four.
    (while (< b rb)
      (let ((acc i64 0x200000) (ko i64 0) (rp i64 (+ r_off b)))
        (while (< ko k_end)
          (let ((ki i64 (sar (shl (load-u32 yk ko) 32) 32)))
            (set! acc (+ acc (* (at-unchecked ring rp) ki))))
          (set! ko (+ ko 4))
          (set! rp (if (= ko split) b (+ rp rb))))
        (put! dst b (bit-and (call-leaf vi_clip8 acc) 255)))
      (set! b (+ b 1)))
    (return 1)))

;; Op 30: IMAGE_NORM HWC u8 RGB -> CHW planar F32 with pinned CLIP/SigLIP mean & std.
(def ampk_vis_e10_image_norm ((in_rgb (slice u8)) (out_chw (slice f32 mut)) (lut (slice f32 mut))
                              (s i64) (is_clip i64)) -> i64
  (if (or (<= s 0) (> s 4096) (slice-null? in_rgb)
          (> (len out_chw) 268435456) (!= (len lut) 256)) (return 1))
  (let ((plane i64 (* s s)) (k255 f32 (bits->f32 0x437F0000)) (c i64 0))
    (if (or (< (len in_rgb) (* 3 plane)) (< (len out_chw) (* 3 plane))) (return 1))
    (while (< c 3)
      (let ((mean f32 (bits->f32 (if (= is_clip 0) 0x3F000000
                                   (if (= c 0) 0x3EF6813A (if (= c 1) 0x3EEA685E 0x3ED100FF)))))
            (sd f32 (bits->f32 (if (= is_clip 0) 0x3F000000
                                 (if (= c 0) 0x3E8989D0 (if (= c 1) 0x3E85C974 0x3E8D32A8)))))
            (dbase i64 (* c plane)) (i i64 0))
        ;; Reuse the same lookup table for all three SigLIP channels.
        (if (or (= c 0) (!= is_clip 0))
          (let ((k i64 0))
            (while (< k (len lut))
              (put-f32! lut k (f32/ (f32- (f32/ (i64->f32 k) k255) mean) sd))
              (set! k (+ k 1)))))
        (while (< i plane)
          (let ((si i64 (+ (* 3 i) c)) (di i64 (+ dbase i)))
            (put-f32! out_chw di (load-f32 lut (at in_rgb si))))
          (set! i (+ i 1))))
      (set! c (+ c 1)))
    (return 0)))

;; Gather one ps x ps x 3 CHW patch p0 from s x s x 3 CHW image into dst at element offset at. The image
;; may run past the pixels, to the end of its buffer.
(def- vi_gather ((img (slice f32)) (dst (slice f32 mut)) (at i64) (s i64) (ps i64) (p0 i64)) -> i64
  (if (or (<= s 0) (> s 4096) (<= ps 0) (> ps s) (< p0 0) (< at 0) (< (len img) (* 3 (* s s)))
          (> (* 3 (* ps ps)) (- (len dst) at))) (return 0))
  (let* ((side i64 (udiv s ps))
         (py i64 (udiv p0 side))
         (px i64 (- p0 (* py side)))
         (plane i64 (* s s)) (ps2 i64 (* ps ps)) (ch i64 0))
    (if (>= p0 (* side side)) (return 0))
    (while (< ch 3)
      (let ((ky i64 0))
        (while (< ky ps)
          (let ((doff i64 (+ at (+ (* ch ps2) (* ky ps))))
                (soff i64 (+ (+ (* ch plane) (* (+ (* py ps) ky) s)) (* px ps))) (kx i64 0))
            (while (<= (+ kx 4) ps)
              (let ((di i64 (+ doff kx)) (si i64 (+ soff kx)))
                (put-v128! dst di (load-v128 img si)))
              (set! kx (+ kx 4)))
            (while (< kx ps)
              (let ((di i64 (+ doff kx)) (si i64 (+ soff kx)))
                (put-f32! dst di (load-f32 img si)))
              (set! kx (+ kx 1))))
          (set! ky (+ ky 1))))
      (set! ch (+ ch 1)))
    (return 1)))

;; Gather one patch into dst[0..3*ps*ps), with the exact spans of the C boundary.
(def ampk_vis_e10_patch_gather ((img (slice f32)) (dst (slice f32 mut)) (s i64) (ps i64) (p0 i64)) -> i64
  (if (or (> (len img) 268435456) (> (len dst) 268435456)) (return 0))
  (return (call-leaf vi_gather img dst 0 s ps p0)))

;; Pairwise 8-partial reduction helper.
(def- vi_red8 ((p0 f32) (p1 f32) (p2 f32) (p3 f32) (p4 f32) (p5 f32) (p6 f32) (p7 f32)) -> f32
  (return (f32+ (f32+ (f32+ p0 p1) (f32+ p2 p3)) (f32+ (f32+ p4 p5) (f32+ p6 p7)))))

;; POOL_MEAN uses eight partials over strided rows; return 5 on non-finite results.
(def ampk_vis_e10_pool_mean ((base (slice u8)) (out (slice f32 mut))
                             (emb i64) (tsrc i64) (stride i64)) -> i64
  (if (or (<= emb 0) (<= tsrc 0) (< (len out) emb) (> (len out) 268435456)
          (slice-null? base)) (return 1))
  (let ((row_bytes i64 (shl emb 2)))
    (if (or (< (len base) row_bytes) (< stride 0)
            (and (> tsrc 1) (or (< stride row_bytes)
                               (> (- tsrc 1) (udiv (- (len base) row_bytes) stride))))) (return 1)))
  (let ((nf f32 (i64->f32 tsrc))
        (d i64 0))
    ;; Reduce four adjacent channels in parallel, preserving the eight-way row order.
    (while (<= (+ d 4) emb)
      (let* ((zero v128 (v128-splat-f32 0.0))
             (p0 v128 zero)
             (p1 v128 zero)
             (p2 v128 zero)
             (p3 v128 zero)
             (p4 v128 zero)
             (p5 v128 zero)
             (p6 v128 zero)
             (p7 v128 zero)
             (j i64 0)
             (bo i64 (shl d 2)))
        ;; Eight rows at a time avoid a lane-selection branch for every Wasm load.
        (while (<= (+ j 8) tsrc)
          (set! p0 (v128-f32x4-add p0 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p1 (v128-f32x4-add p1 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p2 (v128-f32x4-add p2 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p3 (v128-f32x4-add p3 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p4 (v128-f32x4-add p4 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p5 (v128-f32x4-add p5 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p6 (v128-f32x4-add p6 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! p7 (v128-f32x4-add p7 (load-v128-f32 base bo))) (set! bo (+ bo stride))
          (set! j (+ j 8)))
        (while (< j tsrc)
          (let ((v v128 (load-v128-f32 base bo))
                (m i64 (bit-and j 7)))
            (cond
              ((< m 4)
               (cond
                 ((< m 2)
                  (if (= m 0) (set! p0 (v128-f32x4-add p0 v)) (set! p1 (v128-f32x4-add p1 v))))
                 ((= m 2) (set! p2 (v128-f32x4-add p2 v)))
                 (t (set! p3 (v128-f32x4-add p3 v)))))
              ((< m 6)
               (if (= m 4) (set! p4 (v128-f32x4-add p4 v)) (set! p5 (v128-f32x4-add p5 v))))
              ((= m 6) (set! p6 (v128-f32x4-add p6 v)))
              (t (set! p7 (v128-f32x4-add p7 v)))))
          (set! bo (+ bo stride))
          (set! j (+ j 1)))
        (let* ((lo v128 (v128-f32x4-add (v128-f32x4-add p0 p1) (v128-f32x4-add p2 p3)))
               (hi v128 (v128-f32x4-add (v128-f32x4-add p4 p5) (v128-f32x4-add p6 p7)))
               (sum v128 (v128-f32x4-add lo hi)) (k i64 0))
          (while (< k 4)
            (let* ((v f32 (if (< k 2)
                            (if (= k 0) (v128-f32x4-extract sum 0) (v128-f32x4-extract sum 1))
                            (if (= k 2) (v128-f32x4-extract sum 2) (v128-f32x4-extract sum 3))))
                   (y f32 (f32/ v nf)) (dk i64 (+ d k)))
              (if (= (bit-and (f32->bits y) 0x7F800000) 0x7F800000) (return 5))
              (put-f32! out dk y))
            (set! k (+ k 1)))))
      (set! d (+ d 4)))
    (while (< d emb)
      (let ((p0 f32 0.0)
            (p1 f32 0.0)
            (p2 f32 0.0)
            (p3 f32 0.0)
            (p4 f32 0.0)
            (p5 f32 0.0)
            (p6 f32 0.0)
            (p7 f32 0.0)
            (d4 i64 (shl d 2))
            (j i64 0))
        (while (< j tsrc)
          (let ((bo i64 (+ (* j stride) d4)))
            (let ((v f32 (load-f32 base bo))
                  (m i64 (bit-and j 7)))
              (cond
                ((= m 0) (set! p0 (f32+ p0 v)))
                ((= m 1) (set! p1 (f32+ p1 v)))
                ((= m 2) (set! p2 (f32+ p2 v)))
                ((= m 3) (set! p3 (f32+ p3 v)))
                ((= m 4) (set! p4 (f32+ p4 v)))
                ((= m 5) (set! p5 (f32+ p5 v)))
                ((= m 6) (set! p6 (f32+ p6 v)))
                (t (set! p7 (f32+ p7 v))))))
          (set! j (+ j 1)))
        (let* ((s f32 (call-leaf vi_red8 p0 p1 p2 p3 p4 p5 p6 p7))
               (y f32 (f32/ s nf)) (dk i64 d))
          (if (= (bit-and (f32->bits y) 0x7F800000) 0x7F800000) (return 5))
          (put-f32! out dk y)))
      (set! d (+ d 1)))
    (return 0)))

;; L2_NORM prescales by max absolute value and returns 5 on non-finite results.
(def ampk_vis_e10_l2_norm ((x (slice f32)) (y (slice f32 mut))) -> i64
  (if (or (< (len x) 0) (> (len x) 268435456) (> (len y) 268435456) (< (len y) (len x))) (return 1))
  (let ((dim i64 (len x))
        (amax i64 0)
        (j i64 0))
    (while (< j (len x))
      (let ((u i64 (f32->bits (load-f32 x j))))
        (if (= (bit-and u 0x7F800000) 0x7F800000) (return 5))
        (let ((au i64 (bit-and u 0x7FFFFFFF)))
          (if (> au amax) (set! amax au))))
      (set! j (+ j 1)))
    (if (= amax 0)
      (let ((z i64 0) (zf f32 (bits->f32 0)))
        (while (< z dim) (put-f32! y z zf) (set! z (+ z 1)))
        (return 0)))
    (let ((a f32 (bits->f32 amax))
          (p0 f32 0.0)
          (p1 f32 0.0)
          (p2 f32 0.0)
          (p3 f32 0.0)
          (p4 f32 0.0)
          (p5 f32 0.0)
          (p6 f32 0.0)
          (p7 f32 0.0)
          (k i64 0))
      (while (< k dim)
        (let* ((v f32 (f32/ (load-f32 x k) a))
               (sq f32 (f32* v v))
               (m i64 (bit-and k 7)))
          (put-f32! y k v)
          (cond
            ((= m 0) (set! p0 (f32+ p0 sq)))
            ((= m 1) (set! p1 (f32+ p1 sq)))
            ((= m 2) (set! p2 (f32+ p2 sq)))
            ((= m 3) (set! p3 (f32+ p3 sq)))
            ((= m 4) (set! p4 (f32+ p4 sq)))
            ((= m 5) (set! p5 (f32+ p5 sq)))
            ((= m 6) (set! p6 (f32+ p6 sq)))
            (t (set! p7 (f32+ p7 sq)))))
        (set! k (+ k 1)))
      (let* ((ss f32 (call-leaf vi_red8 p0 p1 p2 p3 p4 p5 p6 p7))
             (nrm f32 (f32-sqrt ss)) (q i64 0))
        (while (< q dim)
          (put-f32! y q (f32/ (load-f32 y q) nrm))
          (set! q (+ q 1)))
        (return 0)))))

;; Request checks in their reporting order. The result indexes the messages in ampk_run.c.
;; ready: IMAGE_ENCODE is runnable. The image holds len bytes, gap bytes into an ingress span of cap bytes.
;; A caller without outputs passes w = 0, and one without an image passes stride = 0.
(def ampk_vis_admit ((ready i64) (w i64) (h i64) (edge i64) (stride i64) (len i64) (gap i64) (cap i64)) -> i64
  (if (= ready 0) (return 1))
  (if (or (u>= (- w 1) 4096) (u>= (- h 1) 4096)) (return 2))
  (if (or (> w edge) (> h edge)) (return 3))
  (if (or (< stride (* 3 w)) (> stride 1048576)) (return 4))
  ;; At most 4095 strides of 1 MiB and one row, so the extent stays below 2^33.
  (let ((extent i64 (+ (* (- h 1) stride) (* 3 w))))
    (if (< len extent) (return 5))
    (return (if (or (< gap 0) (> gap cap) (> extent (- cap gap))) 6 0))))

;; One resize request, five u32 words from C and two words of scratch for the axis coefficients.
(struct-layout VisResize (arch u32) (s u32) (w u32) (h u32) (stride u32) (min u32) (pad u32) (pad1 u32))

;; Write the starts, counts and weights of the horizontal taps. Returns 0 when they do not fit.
(def- vi_resize_taps ((st (slice u8 mut)) (ws (slice u8 mut)) (s i64) (w i64) (fw i64) (km i64) (a4 i64)) -> i64
  (let ((km4 i64 (shl km 2)) (j i64 0))
    (while (< j s)
      (slice-sub lo st (offsetof VisResize min) 4)
      (slice-sub taps ws (+ (* 2 a4) (* j km4)) km4)
      (let ((n i64 (call-leaf ampk_vis_e10_axis_coefs w fw (+ (shr (- fw s) 1) j) km lo taps)))
        (if (= n 0) (return 0))
        (put-u32! ws (shl j 2) (load-u32 lo 0))
        (put-u32! ws (+ a4 (shl j 2)) (bit-and n 0xFFFFFFFF)))
      (set! j (+ j 1)))
    (return 1)))

;; Resize a strided image into s x s x 3 HWC. Returns 0, or -8 on failure.
;; st and ws are private to one request. ring aliases ws and writes only the ring slots.
(def ampk_vis_resize ((st (slice u8 mut)) (ws (slice u8 mut)) (ring (slice u8 mut)) (src (slice u8))
                      (out (slice u8 mut))) -> i64
  (if (or (slice-null? st) (slice-null? ws) (slice-null? ring) (slice-null? src) (slice-null? out)
          (< (len st) (sizeof VisResize)) (!= (len ws) (len ring))) (return -8))
  (let* ((s i64 (field-get VisResize s st 0)) (w i64 (field-get VisResize w st 0))
         (h i64 (field-get VisResize h st 0)) (w3 i64 (* 3 w)) (fw i64 s) (fh i64 s)
         (stride i64 (field-get VisResize stride st 0)) (rb i64 (* 3 s)))
    (if (or (u>= (- s 1) 4096) (u>= (- w 1) 4096) (u>= (- h 1) 4096)
            (< (len out) (* s rb)) (> stride 1048576) (< stride w3)
            (< (len src) (+ (* (- h 1) stride) w3))) (return -8))
    ;; CLIP scales the short edge to s, then centre-crops. SigLIP stretches both edges.
    (if (= (field-get VisResize arch st 0) 8)
      (if (<= w h) (set! fh (udiv (* s h) w)) (set! fw (udiv (* s w) h))))
    ;; Workspace sections use the 64-byte alignment in ampk_open_vis_ws.
    (let* ((s4 i64 (shl s 2)) (k i64 (+ (udiv 16384 s) 1)) (km i64 (if (< k 5) 5 k))
           (a4 i64 (bit-and (+ s4 63) -64)) (km4 i64 (shl km 2)) (xk_n i64 (* s km4))
           (yk i64 (+ (* 2 a4) (bit-and (+ xk_n 63) -64)))
           (off i64 (+ yk (bit-and (+ km4 63) -64))) (ring_n i64 (* rb km))
           (y i64 0) (r i64 0))
      ;; ampk_open_vis_ws adds one 12 KiB source row after the ring.
      (if (< (len ws) (+ (+ off (bit-and (+ ring_n 63) -64)) 12288)) (return -8))
      (if (= (call-leaf vi_resize_taps st ws s w fw km a4) 0) (return -8))
      (slice-sub xmin ws 0 s4)
      (slice-sub xlen ws a4 s4)
      (slice-sub xk ws (* 2 a4) xk_n)
      (slice-sub rows ws off ring_n)
      (slice-sub taps ws yk km4)
      (while (< r s)
        (slice-sub lo st (offsetof VisResize min) 4)
        (let* ((ylen i64 (call-leaf ampk_vis_e10_axis_coefs h fh (+ (shr (- fh s) 1) r) km lo taps))
               (ymin i64 (load-u32 lo 0)) (yend i64 (+ ymin ylen)))
          (if (or (= ylen 0) (> yend h)) (return -8))
          (if (< y ymin) (set! y ymin))
          (while (< y yend)
            (slice-sub row src (* y stride) w3)
            (slice-sub dst ring (+ off (* (urem y km) rb)) rb)
            (if (= (call-leaf ampk_vis_e10_hrow xmin xlen xk row dst s km) 0) (return -8))
            (set! y (+ y 1)))
          (slice-sub dst out (* r rb) rb)
          (if (= (call-leaf ampk_vis_e10_vrow rows taps dst rb (urem ymin km) km ylen) 0) (return -8)))
        (set! r (+ r 1)))
      (return 0))))

;; Copy n floats from byte offset s to element d.
(def- vi_copy ((dst (slice f32 mut)) (d i64) (src (slice u8)) (s i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (put-v128-f32! dst (+ d i) (load-v128-f32 src (+ s (shl i 2))))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! dst (+ d i) (load-f32 src (+ s (shl i 2))))
      (set! i (+ i 1)))
    (return 0)))

;; Verify n strided rows of width row_bytes within span; zero rows need no input storage.
(def- vi_rows_fit ((span i64) (row_bytes i64) (stride i64) (n i64)) -> i64
  (if (= n 0) (return 1))
  (if (or (< span row_bytes) (< stride row_bytes) (u> stride 0xFFFFFFFF)) (return 0))
  (return (if (<= (- n 1) (udiv (- span row_bytes) stride)) 1 0)))

;; o is the 64-byte PLAN record and a the META prefix. in and y hold exactly the bytes and floats that the op reads and
;; writes from the first row of its input and output views. sin and sout are the byte strides of those views, so the
;; spans of CLS_PREPEND reach the whole 4 GiB static region. x is the input of L2_NORM, cls the class token tensor.
(def ampk_vis_op ((o (slice u8)) (a (slice u8)) (in (slice u8)) (x (slice f32)) (cls (slice u8)) (y (slice f32 mut))
                  (lut (slice f32 mut)) (sin i64) (sout i64)) -> i64
  (if (or (slice-null? o) (slice-null? a) (< (len o) 64) (< (len a) 100)) (return 8))
  (let ((op i64 (load-u16 o 0)) (n i64 (load-u32 o 32)) (emb i64 (load-u32 a 44)) (r i64 0))
    (cond
      ((= op 30) (return (call-leaf ampk_vis_e10_image_norm in y lut (load-u32 a 96) (if (= (load-u32 a 4) 8) 1 0))))
      ((= op 32)
       (let ((w i64 (shl emb 2)))
         (if (or (= emb 0) (slice-null? cls) (< (len cls) w)
                 (and (> n 0) (or (slice-null? in) (!= (bit-and sin 3) 0)))
                 (!= (bit-and sout 3) 0) (u> (len y) 0x40000000)
                 (= (call-leaf vi_rows_fit (len in) w sin n) 0)
                 (= (call-leaf vi_rows_fit (shl (len y) 2) w sout (+ n 1)) 0)) (return 8)))
       (call-leaf vi_copy y 0 cls 0 emb)
       (while (< r n)
         (call-leaf vi_copy y (* (+ r 1) (shr sout 2)) in (* r sin) emb)
         (set! r (+ r 1)))
       (return 0))
      ((= op 33)
       (if (= n 0)
         (progn
           (if (or (slice-null? in) (> (len y) 268435456)
                   (< (len y) emb) (< (len in) (shl emb 2))) (return 8))
           (return (call-leaf vi_copy y 0 in 0 emb))))
       (return (call-leaf ampk_vis_e10_pool_mean in y emb (load-u32 a 88) sin)))
      ((= op 34)
       (return (if (or (u> (len x) 268435456) (> (shl (len x) 2) (len in))) 8 (call-leaf ampk_vis_e10_l2_norm x y)))))
    (return 4)))

;; ---- Image requests and PATCH_EMBED batches ----

;; vis_image in ampk_run.c: one admitted request, with the resize state, the workspace and roles that the
;; program runs over, and the embedding it publishes.
(struct-layout VisImage
  (m c-ptr) (rgb c-ptr) (len i64) (st VisResize) (ws c-ptr) (rgb_in c-ptr) (emb c-ptr)
  (ws_size i64) (emb_size i64) (dim i64) (n i64))

;; A pointer, u32 or u64 field of ampk_model. Pointer-bearing tails move between LP64 and ILP32, and
;; mlm_abi_pins.aln pins both layouts.
(def- vi_model_ptr ((m (ptr u32)) (lp i64) (il i64)) -> i64
  (let ((i i64 (shr (if (= (sizeof VisWord) 8) lp il) 2)))
    (return (if (= (sizeof VisWord) 8)
              (bit-or (ptr-load-u32 m i) (shl (ptr-load-u32 m (+ i 1)) 32))
              (ptr-load-u32 m i)))))
(def- vi_model_u32 ((m (ptr u32)) (lp i64) (il i64)) -> i64
  (return (ptr-load-u32 m (shr (if (= (sizeof VisWord) 8) lp il) 2))))
(def- vi_model_u64 ((m (ptr u32)) (off i64)) -> i64
  (let ((i i64 (shr off 2)))
    (return (bit-or (ptr-load-u32 m i) (shl (ptr-load-u32 m (+ i 1)) 32)))))
(def- vi_role ((m (ptr u32)) (role i64)) -> i64
  (let ((base i64 (if (= (sizeof VisWord) 8) 2176 2136)))
    (return (call-leaf vi_model_ptr m (+ base (* role (sizeof VisWord))) (+ base (* role (sizeof VisWord)))))))
(def- vi_ints ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))

;; Fill one image request and admit it. A missing model is -1, and every other result indexes the messages
;; in ampk_run.c, with 0 for a request that may run. The length arrives as size_t bits, so a value past
;; INT64_MAX clamps there. Wasm32, the four-byte word target, bounds the image by its ingress buffer.
(def ampk_vis_request ((c (slice u8 mut)) (m (ptr u32)) (rgb_ptr (ptr u8)) (len i64) (w i64) (h i64) (stride i64)
                       (outputs i64)) -> i64
  (if (or (ptr-null? m) (!= (len c) (sizeof VisImage))) (return -1))
  (let-mv ((meta (ptr u32)) (_m i64)) (call-leaf vi_ints (call-leaf vi_model_ptr m 672 672))
    (let* ((s i64 (ptr-load-u32 meta 24)) (rgb-in i64 (call-leaf vi_role m 3)) (emb i64 (call-leaf vi_role m 5))
           (ws-size i64 (call-leaf vi_model_u64 m 960)) (edge i64 4096) (gap i64 0) (cap i64 9223372036854775807)
           (n i64 (if (< len 0) 9223372036854775807 len)))
      (field-put! VisImage m c 0 (ptr-addr m))
      (field-put! VisImage rgb c 0 (ptr-addr rgb_ptr))
      (field-put! VisImage len c 0 n)
      (let ((st i64 (offsetof VisImage st)))
        (field-put! VisResize arch c st (ptr-load-u32 meta 1))
        (field-put! VisResize s c st s)
        (field-put! VisResize w c st (bit-and w 0xffffffff))
        (field-put! VisResize h c st (bit-and h 0xffffffff))
        (field-put! VisResize stride c st (bit-and stride 0xffffffff))
        (field-put! VisResize min c st 0)
        (field-put! VisResize pad c st 0)
        (field-put! VisResize pad1 c st 0))
      (field-put! VisImage ws c 0 (+ (call-leaf vi_model_ptr m 2160 2128) (call-leaf vi_model_u64 m 952)))
      (field-put! VisImage rgb_in c 0 rgb-in)
      (field-put! VisImage emb c 0 emb)
      (field-put! VisImage ws_size c 0 ws-size)
      (field-put! VisImage emb_size c 0
        (call-leaf vi_model_u64 m (+ (if (= (sizeof VisWord) 8) 2288 2192) 40)))
      (field-put! VisImage dim c 0 (ptr-load-u32 meta 25))
      (field-put! VisImage n c 0 (* 3 (* s s)))
      (if (= (sizeof VisWord) 4)
        (let ((max-input i64 (call-leaf vi_model_u32 m 3636 3512)) (in i64 (call-leaf vi_model_ptr m 3624 3504)))
          (set! edge (if (= max-input 0) 2048 max-input))
          (set! cap (call-leaf vi_model_u32 m 3632 3508))
          (set! gap (if (= in 0) -1 (- (ptr-addr rgb_ptr) in)))))
      (return (call-leaf ampk_vis_admit
                (if (and (= (ptr-load-u32 meta 0) 4) (!= (call-leaf vi_model_u32 m 2468 2352) 0)
                         (!= rgb-in 0) (!= emb 0) (!= ws-size 0)) 1 0)
                (if (= outputs 0) 0 w) h edge (if (ptr-null? rgb_ptr) 0 stride) n gap cap)))))

;; How IMAGE_ENCODE runs one record: 1 PATCH_EMBED, 2 the attention probe of POOL mode 2, 3 a vision leaf
;; operator, and 0 an operator shared with speech. A leaf operator's spans go in args, because C must form
;; its slices: input, class token and output with their lengths, the strides, META and Region 4. The leaf
;; checks the rows it needs against the room of its operands. One dense output has at most 2^28 floats, and
;; the strided rows of CLS_PREPEND more.
(def ampk_vis_action ((m (ptr u32)) (o (ptr u32)) (v (ptr u64)) (args (ptr u64 mut))) -> i64
  (let ((op i64 (bit-and (ptr-load-u32 o 0) 0xffff)))
    (cond ((= op 31) (return 1))
          ((and (= op 33) (= (ptr-load-u32 o 8) 2)) (return 2))
          ((< op 30) (return 0)))
    (let* ((y i64 (if (= op 32) 8 4)) (outs i64 (shr (ptr-load-u64 v (+ y 1)) 2)))
      (ptr-put-u64! args 0 (ptr-load-u64 v 0))
      (ptr-put-u64! args 1 (ptr-load-u64 v 1))
      (ptr-put-u64! args 2 (ptr-load-u32 o 8))
      (ptr-put-u64! args 3 (ptr-load-u64 v 4))
      (ptr-put-u64! args 4 (ptr-load-u64 v 5))
      (ptr-put-u64! args 5 (ptr-load-u64 v y))
      (ptr-put-u64! args 6 (if (and (!= op 32) (> outs 268435456)) 268435456 outs))
      (ptr-put-u64! args 7 (ptr-load-u64 v 2))
      (ptr-put-u64! args 8 (ptr-load-u64 v (+ y 2)))
      (ptr-put-u64! args 9 (call-leaf vi_model_ptr m 672 672))
      (ptr-put-u64! args 10 (call-leaf vi_model_ptr m 2160 2128))
      (return 3))))

;; Store pointer number k of a Tile, after its 56-byte header.
(def- vi_place ((tile (ptr u64 mut)) (k i64) (addr i64)) -> i64
  (if (= (sizeof VisWord) 4)
    (let-mv ((slot (ptr u32)) (_s i64)) (call-leaf vi_ints (ptr-addr tile))
      (let-mv ((mut (ptr u32 mut)) (_m i64)) (call-leaf vi_mut_ints (ptr-addr slot))
        (ptr-put-u32! mut (+ 14 k) (bit-and addr 0xffffffff))))
    (ptr-put-u64! tile (+ 7 k) addr))
  (return 0))
(def- vi_mut_ints ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; Gather the next batch of up to 32 patches into the larger of the vision workspace and one thread's
;; scratch, and fill the Tile that the pool multiplies. The result is the pool's work items, 0 when every
;; patch is done, or -8 when no patch fits or a gather fails. Open has already validated the image and
;; patch sizes, and the scratch division stays total in internal callers too.
(def ampk_vis_patch ((p (ptr u64 mut)) (tile (ptr u64 mut)) (m (ptr u32)) (o (ptr u32)) (v (ptr u64))
                     (img (slice f32)) (r4 (slice f32 mut))) -> i64
  (let-mv ((meta (ptr u32)) (_m i64)) (call-leaf vi_ints (call-leaf vi_model_ptr m 672 672))
    (let* ((s i64 (ptr-load-u32 meta 24)) (ps i64 (ptr-load-u32 meta 39)) (n i64 (ptr-load-u32 o 8))
           (k i64 (* 3 (* ps ps))) (ws-size i64 (call-leaf vi_model_u64 m 960))
           (scratch i64 (call-leaf vi_model_u64 m 792)) (ws i64 (if (u> ws-size scratch) 1 0))
           (off i64 (if (= ws 0) 0 (call-leaf vi_model_u64 m 952)))
           (cap i64 (if (= k 0) 0 (udiv (if (= ws 0) scratch ws-size) (* 4 k))))
           (at i64 (ptr-load-u64 p 0)) (outs i64 (ptr-load-u32 meta 11)))
      (if (= cap 0) (return -8))
      (if (u>= at n) (return 0))
      (if (or (< (len img) (* 3 (* s s))) (u> (+ off (* 4 (* (if (u> cap 32) 32 cap) k))) (shl (len r4) 2)))
        (return -8))
      (let ((rows i64 (if (u> cap 32) 32 cap)) (j i64 0) (base i64 (+ (call-leaf vi_model_ptr m 2160 2128) off)))
        (if (u> rows (- n at)) (set! rows (- n at)))
        (ptr-put-u64! tile 4 (shl rows 32))
        (ptr-put-u64! tile 5 (bit-or outs (shl k 32)))
        (ptr-put-u64! tile 6 0)
        (call-leaf vi_place tile 0 (ptr-load-u64 v 4))
        (call-leaf vi_place tile 1 (if (= (bit-and (shr (ptr-load-u32 o 0) 16) 4) 0) 0 (ptr-load-u64 v 12)))
        (while (< j rows)
          (call-leaf vi_place tile (+ 2 j) (+ base (* 4 (* j k))))
          (call-leaf vi_place tile (+ 34 j) (+ (ptr-load-u64 v 8) (* (+ at j) (ptr-load-u64 v 10))))
          (if (= (call-leaf vi_gather img r4 (+ (shr off 2) (* j k)) s ps (+ at j)) 0) (return -8))
          (set! j (+ j 1)))
        (ptr-put-u64! p 0 (+ at rows))
        (return (shr (+ outs 3) 2))))))
