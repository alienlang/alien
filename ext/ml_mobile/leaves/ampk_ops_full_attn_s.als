;;; ext/ml_mobile/leaves/ampk_ops_full_attn_s.als -- Bidirectional F32 attention for the Whisper and vision encoders, and
;;; the SigLIP attention pool (docs/designs/ml/alien-ml-mobile-design.md, Sections 5.5, 5.6, 9.3 and 9.4).
;;; Portable v128 without FMA, so every CPU tier and thread count produces the same bits. The speech, vision and full
;;; profiles link this object, and text doesn't. The pool adapter in ampk_run.c is its only runtime caller. The operands
;;; that the encoder operators of ampk_run.c take are resolved at the end.

;; Four query rows share each pass over the keys and values. Packed queries and a tile's sums keep the four rows in
;; turn, 16 bytes each. A package's head_dim is 32, 64, 80, 96, 128 or 256, so the leaf takes multiples of 16 only, and
;; no row needs padding.

;; A last row on its own, such as the SigLIP pool's only query, computes one row of scores and sums instead of four. Its
;; scores fill all four lanes, so the other steps don't change.

;; The caller owns the scratch. packed holds, by byte offset:
;;      0  the packed queries
;;   4096  the largest score of the tile, then of all tiles so far, then the weight sum, one lane for each query
;;   4144  the factors that rescale the output so far and the new tile
;;   4176  one row of scores, then weights, for each of up to 64 keys, with the four queries in lane order
;; s holds the sums of the tile. The output rows hold the attention so far.

;; The hot loops test (u<= i (- len 16)) after ruling out a shorter length, which proves every access in the body. A
;; loop that handles two steps at a time reads each through its own slice of that length, so one test covers both.

;; AArch64 has to quiet a possible signaling NaN in the second operand of a product or sum, which costs an instruction.
;; So a value fresh from memory goes first where the other side is already a result, and a second operand that a loop
;; reuses gets -0 added before the loop, which quiets it once.

;; Geometry of one call. Strides are bytes, and a fixed query has stride 0. fa_geom in ampk_run.c mirrors this layout.
(struct-layout AmpkFullAttn
  (q_stride i64) (k_stride i64) (v_stride i64) (o_stride i64) (rows i64) (heads i64) (kv_heads i64) (head_dim i64)
  (t_src i64))

;; Score n keys against the four packed queries, into the score rows, and store the tile's largest scores. The keys
;; start at byte a, stride bytes apart. Two keys share a pass over the partial sums 0-3 of Section 5.5, then one over
;; 4-7. An odd last key fills a spare row past the end as well. When only one query row is left, only its sums are
;; computed, and they fill the other lanes. Returns 5 on a non-finite score.
(def- fa_score ((packed (slice u8 mut)) (k (slice u8)) (a i64) (stride i64) (n i64) (nb i64) (left i64)
                (scale f32)) -> i64
  (slice-sub q packed 0 4096)
  (slice-sub st packed 4096 1104)
  (let* ((z v128 (v128-splat-f32 0.0)) (nz v128 (v128-splat-f32 -0.0)) (m v128 (v128-splat-f32 (bits->f32 0xFF800000)))
         (bad v128 z) (f v128 (v128-f32x4-add (v128-splat-f32 scale) nz)) (j i64 80))
    (if (or (< nb 64) (> nb 1024)) (return 1))
    (while (> n 0)
      (slice-sub ka k a nb)
      (slice-sub kb k (if (> n 1) (+ a stride) a) nb)
      (slice-sub kc ka 0 (- nb 32))
      (slice-sub kd kb 0 (- nb 32))
      (slice-sub ke ka 32 (- nb 32))
      (slice-sub kf kb 32 (- nb 32))
      (let ((h i64 0) (sa v128 z) (sb v128 z))
        (while (<= h 16)
          (slice-sub g q (* h 4) 192)
          ;; The first products start the sums. Only the sign of a zero score can differ, and no weight depends on it.
          (let* ((e i64 (+ h 32)) (x v128 (v128-f32x4-add (load-v128-f32 kc h) nz))
                 (y v128 (v128-f32x4-add (load-v128-f32 kd h) nz))
                 (w0 v128 (load-v128-f32 g 0)) (w1 v128 (load-v128-f32 g 16))
                 (w2 v128 (load-v128-f32 g 32)) (w3 v128 (load-v128-f32 g 48))
                 (a0 v128 (v128-f32x4-mul w0 x)) (a1 v128 (v128-f32x4-mul w1 x))
                 (a2 v128 (v128-f32x4-mul w2 x)) (a3 v128 (v128-f32x4-mul w3 x))
                 (b0 v128 (v128-f32x4-mul w0 y)) (b1 v128 (v128-f32x4-mul w1 y))
                 (b2 v128 (v128-f32x4-mul w2 y)) (b3 v128 (v128-f32x4-mul w3 y)))
            ;; The branch for four rows also gives AArch64 a place outside every loop for the constant that quiets keys.
            (if (= left 1)
              (progn
                (while (u<= e (- nb 16))
                  (slice-sub g q (* e 4) 64)
                  (let ((w0 v128 (load-v128-f32 g 0)))
                    (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul w0 (v128-f32x4-add (load-v128-f32 ka e) nz))))
                    (set! b0 (v128-f32x4-add b0 (v128-f32x4-mul w0 (v128-f32x4-add (load-v128-f32 kb e) nz)))))
                  (set! e (+ e 32)))
                (set! a1 a0)
                (set! a2 a0)
                (set! a3 a0)
                (set! b1 b0)
                (set! b2 b0)
                (set! b3 b0))
              (progn
                (let* ((x v128 (load-v128-f32 ke h))
                       (y v128 (load-v128-f32 kf h))
                       (w0 v128 (load-v128-f32 g 128)) (w1 v128 (load-v128-f32 g 144))
                       (w2 v128 (load-v128-f32 g 160)) (w3 v128 (load-v128-f32 g 176)))
                  (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul w0 x)))
                  (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul w1 x)))
                  (set! a2 (v128-f32x4-add a2 (v128-f32x4-mul w2 x)))
                  (set! a3 (v128-f32x4-add a3 (v128-f32x4-mul w3 x)))
                  (set! w0 (v128-f32x4-mul w0 y))
                  (set! w1 (v128-f32x4-mul w1 y))
                  (set! w2 (v128-f32x4-mul w2 y))
                  (set! w3 (v128-f32x4-mul w3 y))
                  (set! b0 (v128-f32x4-add b0 w0))
                  (set! b1 (v128-f32x4-add b1 w1))
                  (set! b2 (v128-f32x4-add b2 w2))
                  (set! b3 (v128-f32x4-add b3 w3)))
                (set! e (+ e 32))
                (while (u<= e (- nb 48))
                  (slice-sub g q (* e 4) 192)
                  (let* ((x v128 (load-v128-f32 kc e))
                         (y v128 (load-v128-f32 kd e))
                         (w0 v128 (load-v128-f32 g 0)) (w1 v128 (load-v128-f32 g 16))
                         (w2 v128 (load-v128-f32 g 32)) (w3 v128 (load-v128-f32 g 48)))
                    (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul w0 x)))
                    (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul w1 x)))
                    (set! a2 (v128-f32x4-add a2 (v128-f32x4-mul w2 x)))
                    (set! a3 (v128-f32x4-add a3 (v128-f32x4-mul w3 x)))
                    (set! w0 (v128-f32x4-mul w0 y))
                    (set! w1 (v128-f32x4-mul w1 y))
                    (set! w2 (v128-f32x4-mul w2 y))
                    (set! w3 (v128-f32x4-mul w3 y))
                    (set! b0 (v128-f32x4-add b0 w0))
                    (set! b1 (v128-f32x4-add b1 w1))
                    (set! b2 (v128-f32x4-add b2 w2))
                    (set! b3 (v128-f32x4-add b3 w3)))
                  (let* ((x v128 (load-v128-f32 ke e))
                         (y v128 (load-v128-f32 kf e))
                         (w0 v128 (load-v128-f32 g 128)) (w1 v128 (load-v128-f32 g 144))
                         (w2 v128 (load-v128-f32 g 160)) (w3 v128 (load-v128-f32 g 176)))
                    (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul w0 x)))
                    (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul w1 x)))
                    (set! a2 (v128-f32x4-add a2 (v128-f32x4-mul w2 x)))
                    (set! a3 (v128-f32x4-add a3 (v128-f32x4-mul w3 x)))
                    (set! w0 (v128-f32x4-mul w0 y))
                    (set! w1 (v128-f32x4-mul w1 y))
                    (set! w2 (v128-f32x4-mul w2 y))
                    (set! w3 (v128-f32x4-mul w3 y))
                    (set! b0 (v128-f32x4-add b0 w0))
                    (set! b1 (v128-f32x4-add b1 w1))
                    (set! b2 (v128-f32x4-add b2 w2))
                    (set! b3 (v128-f32x4-add b3 w3)))
                  (set! e (+ e 64)))))
          (let ((r v128 (v128-unpacklo-f32 a0 a2)) (u v128 (v128-unpackhi-f32 a0 a2))
                (v v128 (v128-unpacklo-f32 a1 a3)) (w v128 (v128-unpackhi-f32 a1 a3)))
            (set! sa (v128-f32x4-add sa
                       (v128-f32x4-add
                         (v128-f32x4-add (v128-unpacklo-f32 r v) (v128-f32x4-add (v128-unpackhi-f32 r v) nz))
                         (v128-f32x4-add (v128-unpacklo-f32 u w) (v128-f32x4-add (v128-unpackhi-f32 u w) nz))))))
          (let ((r v128 (v128-unpacklo-f32 b0 b2)) (u v128 (v128-unpackhi-f32 b0 b2))
                (v v128 (v128-unpacklo-f32 b1 b3)) (w v128 (v128-unpackhi-f32 b1 b3)))
            (set! sb (v128-f32x4-add sb
                       (v128-f32x4-add
                         (v128-f32x4-add (v128-unpacklo-f32 r v) (v128-f32x4-add (v128-unpackhi-f32 r v) nz))
                         (v128-f32x4-add (v128-unpacklo-f32 u w) (v128-f32x4-add (v128-unpackhi-f32 u w) nz)))))))
          (set! h (+ h 16)))
        (slice-sub row st j 32)
        (set! sa (v128-f32x4-mul sa f))
        (set! sb (v128-f32x4-mul sb f))
        (put-v128-f32! row 0 sa)
        (put-v128-f32! row 16 sb)
        (set! m (v128-f32x4-max (v128-f32x4-max m sa) sb))
        ;; Zero times a non-finite score is a NaN, which stays.
        (set! bad (v128-f32x4-mul (v128-f32x4-mul bad sa) sb)))
      (set! a (+ a (* stride 2)))
      (set! j (+ j 32))
      (set! n (- n 2)))
    (put-v128-f32! st 0 m)
    (return (if (= (f32-eq (v128-f32x4-hsum bad) 0.0) 0) 5 0))))

;; Turn the tile's n score rows into softmax weights, and update the largest scores, the weight sums and the factors.
;; Both come from exp(x - m), where x <= m, two rows at a time because they share the packs that build 2^(k + 65): the
;; magic number leaves k + 192 in the low byte of each lane. The coefficients carry 2^-65, so only the last product
;; rounds, and subnormal results match the scalar exponential. That one returns 0 from -103.972076 down. There the
;; clamped difference less the cutoff is 0 and the minimum picks it. Above, it is always larger than the weight.
;; The exponents cross from integer to float lanes through the memory that the weights fill next.
(def- fa_weigh ((packed (slice u8 mut)) (n i64)) -> i64
  (slice-sub s packed 4096 1104)
  (let* ((nz v128 (v128-splat-f32 -0.0)) (old v128 (load-v128-f32 s 16)) (m v128 (load-v128-f32 s 0))
         (magic v128 (v128-splat-f32 12583104.0)) (cut v128 (v128-splat-f32 (bits->f32 0xC2CFF1B4)))
         (inv v128 (v128-splat-f32 (bits->f32 0x3FB8AA3B))) (hi v128 (v128-splat-f32 (bits->f32 0x3F317200)))
         (lo v128 (v128-splat-f32 (bits->f32 0x35BFBE8E))) (c6 v128 (v128-splat-f32 (bits->f32 0x1A360B61)))
         (c5 v128 (v128-splat-f32 (bits->f32 0x1B888889))) (c4 v128 (v128-splat-f32 (bits->f32 0x1CAAAAAB)))
         (c3 v128 (v128-splat-f32 (bits->f32 0x1DAAAAAB))) (c2 v128 (v128-splat-f32 (bits->f32 0x1E800000)))
         (c1 v128 (v128-splat-f32 (bits->f32 0x1F000000))) (z v128 (v128-splat-i16 0))
         (by128 v128 (v128-unpacklo-u8 (v128-splat-u8 128) (v128-splat-u8 0))) (i i64 48) (nb i64 32))
    (put-v128-f32! s 48 old)
    (put-v128-f32! s 64 m)
    (set! m (v128-f32x4-max old m))
    (put-v128-f32! s 16 m)
    (set! m (v128-f32x4-add m nz))
    ;; First the two rows of factors, then the scores.
    (while (>= nb 32)
      (slice-sub w s i nb)
      (let ((j i64 0))
        (while (!= nb 0)
          (if (u> j (- nb 32)) (break))
          (slice-sub y w j 32)
          (let* ((da v128 (v128-f32x4-max (v128-f32x4-sub (load-v128-f32 y 0) m) cut))
                 (ta v128 (v128-f32x4-add (v128-f32x4-mul da inv) magic)) (ka v128 (v128-f32x4-sub ta magic))
                 (ra v128 (v128-f32x4-sub (v128-f32x4-sub da (v128-f32x4-mul ka hi)) (v128-f32x4-mul ka lo)))
                 (pa v128 (v128-f32x4-add (v128-f32x4-mul ra c6) c5))
                 (db v128 (v128-f32x4-max (v128-f32x4-sub (load-v128-f32 y 16) m) cut))
                 (tb v128 (v128-f32x4-add (v128-f32x4-mul db inv) magic)) (kb v128 (v128-f32x4-sub tb magic))
                 (rb v128 (v128-f32x4-sub (v128-f32x4-sub db (v128-f32x4-mul kb hi)) (v128-f32x4-mul kb lo)))
                 (pb v128 (v128-f32x4-add (v128-f32x4-mul rb c6) c5))
                 (v v128 (v128-pack-i16->u8 ta tb))
                 (e v128 (v128-pack-i32->i16 (v128-mull-lo-u8->u16 v by128) (v128-mull-hi-u8->u16 v by128))))
            (set! pa (v128-f32x4-add (v128-f32x4-mul pa ra) c4))
            (set! pa (v128-f32x4-add (v128-f32x4-mul pa ra) c3))
            (set! pa (v128-f32x4-add (v128-f32x4-mul pa ra) c2))
            (set! pa (v128-f32x4-add (v128-f32x4-mul pa ra) c1))
            (set! pa (v128-f32x4-add (v128-f32x4-mul pa ra) c1))
            (set! pb (v128-f32x4-add (v128-f32x4-mul pb rb) c4))
            (set! pb (v128-f32x4-add (v128-f32x4-mul pb rb) c3))
            (set! pb (v128-f32x4-add (v128-f32x4-mul pb rb) c2))
            (set! pb (v128-f32x4-add (v128-f32x4-mul pb rb) c1))
            (set! pb (v128-f32x4-add (v128-f32x4-mul pb rb) c1))
            (put-v128! y 0 (v128-unpacklo-i16 z e))
            (put-v128! y 16 (v128-unpackhi-i16 z e))
            (let ((ea v128 (load-v128-f32 y 0)) (eb v128 (load-v128-f32 y 16)))
              (put-v128-f32! y 0 (v128-f32x4-min (v128-f32x4-mul ea pa) (v128-f32x4-sub da cut)))
              (put-v128-f32! y 16 (v128-f32x4-min (v128-f32x4-mul eb pb) (v128-f32x4-sub db cut)))))
          (set! j (+ j 32))))
      (set! m (v128-f32x4-add (load-v128-f32 s 0) nz))
      (set! nb (if (= i 48) (* (bit-and (+ n 1) 126) 16) 0))
      (set! i 80)))
  (let* ((z v128 (v128-splat-f32 0.0)) (i i64 80) (end i64 (+ 80 (* n 16)))
         (p0 v128 z) (p1 v128 z) (p2 v128 z) (p3 v128 z) (p4 v128 z) (p5 v128 z) (p6 v128 z) (p7 v128 z))
    ;; Zero weights complete the last group of eight partial sums. They also replace the spare row of an odd n.
    (while (!= (bit-and end 127) 80)
      (put-v128-f32! s end z)
      (set! end (+ end 16)))
    (while (< i end)
      (slice-sub g s i 128)
      (let ((x v128 (load-v128-f32 g 0)) (y v128 (load-v128-f32 g 16)))
        (set! p0 (v128-f32x4-add x p0))
        (set! p1 (v128-f32x4-add y p1)))
      (let ((x v128 (load-v128-f32 g 32)) (y v128 (load-v128-f32 g 48)))
        (set! p2 (v128-f32x4-add x p2))
        (set! p3 (v128-f32x4-add y p3)))
      (let ((x v128 (load-v128-f32 g 64)) (y v128 (load-v128-f32 g 80)))
        (set! p4 (v128-f32x4-add x p4))
        (set! p5 (v128-f32x4-add y p5)))
      (let ((x v128 (load-v128-f32 g 96)) (y v128 (load-v128-f32 g 112)))
        (set! p6 (v128-f32x4-add x p6))
        (set! p7 (v128-f32x4-add y p7)))
      (set! i (+ i 128)))
    (put-v128-f32! s 32
      (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 s 48) (v128-f32x4-add (load-v128-f32 s 32) z))
                      (v128-f32x4-mul (load-v128-f32 s 64)
                        (v128-f32x4-add (v128-f32x4-add (v128-f32x4-add p0 p1) (v128-f32x4-add p2 p3))
                                        (v128-f32x4-add (v128-f32x4-add p4 p5) (v128-f32x4-add p6 p7))))))
    (return 0)))

;; Add n weighted value rows to the tile's sums. The values start at byte a, stride bytes apart. Four rows share a pass
;; over the dimensions, with their 16 weights in registers. Past the last row, zero weights repeat it. When only one
;; query row is left, only the first row of sums matters.
(def- fa_mix ((packed (slice u8)) (v (slice u8)) (sums (slice u8 mut)) (a i64) (stride i64) (n i64) (nb i64)
              (left i64)) -> i64
  (slice-sub c sums 0 4096)
  (slice-sub rows packed 4176 1024)
  (let ((j i64 0) (nz v128 (v128-splat-f32 -0.0)))
    (if (or (< nb 64) (> nb 1024)) (return 1))
    (while (> n 0)
      (slice-sub w rows j 64)
      (let* ((a1 i64 (+ a (if (> n 1) stride 0))) (a2 i64 (+ a1 (if (> n 2) stride 0)))
             (a3 i64 (+ a2 (if (> n 3) stride 0))) (d i64 0))
        (slice-sub r0 v a nb)
        (slice-sub r1 v a1 nb)
        (slice-sub r2 v a2 nb)
        (slice-sub r3 v a3 nb)
        (slice-sub u0 r0 0 (- nb 16))
        (slice-sub v0 r0 16 (- nb 16))
        (slice-sub u1 r1 0 (- nb 16))
        (slice-sub v1 r1 16 (- nb 16))
        (slice-sub u2 r2 0 (- nb 16))
        (slice-sub v2 r2 16 (- nb 16))
        (slice-sub u3 r3 0 (- nb 16))
        (slice-sub v3 r3 16 (- nb 16))
        (if (= left 1)
          (let* ((e v128 (v128-f32x4-add (load-v128-f32 w 0) nz)) (f v128 (v128-f32x4-add (load-v128-f32 w 16) nz))
                 (g v128 (v128-f32x4-add (load-v128-f32 w 32) nz)) (h v128 (v128-f32x4-add (load-v128-f32 w 48) nz)))
            (while (u<= d (- nb 16))
              (slice-sub t0 c (* d 4) 64)
              (let ((b v128 (load-v128-f32 t0 0)))
                (set! b (v128-f32x4-add b (v128-f32x4-mul (load-v128-f32 r0 d) e)))
                (set! b (v128-f32x4-add b (v128-f32x4-mul (load-v128-f32 r1 d) f)))
                (set! b (v128-f32x4-add b (v128-f32x4-mul (load-v128-f32 r2 d) g)))
                (put-v128-f32! t0 0 (v128-f32x4-add b (v128-f32x4-mul (load-v128-f32 r3 d) h))))
              (set! d (+ d 16))))
          (let* ((x0 v128 (load-v128-f32 w 0)) (x1 v128 (load-v128-f32 w 16)) (x2 v128 (load-v128-f32 w 32))
                 (x3 v128 (load-v128-f32 w 48))
                 (e0 v128 (v128-f32x4-add (v128-dup-lane-f32 x0 0) nz))
                 (e1 v128 (v128-f32x4-add (v128-dup-lane-f32 x0 1) nz))
                 (e2 v128 (v128-f32x4-add (v128-dup-lane-f32 x0 2) nz))
                 (e3 v128 (v128-f32x4-add (v128-dup-lane-f32 x0 3) nz))
                 (f0 v128 (v128-f32x4-add (v128-dup-lane-f32 x1 0) nz))
                 (f1 v128 (v128-f32x4-add (v128-dup-lane-f32 x1 1) nz))
                 (f2 v128 (v128-f32x4-add (v128-dup-lane-f32 x1 2) nz))
                 (f3 v128 (v128-f32x4-add (v128-dup-lane-f32 x1 3) nz))
                 (g0 v128 (v128-f32x4-add (v128-dup-lane-f32 x2 0) nz))
                 (g1 v128 (v128-f32x4-add (v128-dup-lane-f32 x2 1) nz))
                 (g2 v128 (v128-f32x4-add (v128-dup-lane-f32 x2 2) nz))
                 (g3 v128 (v128-f32x4-add (v128-dup-lane-f32 x2 3) nz))
                 (h0 v128 (v128-f32x4-add (v128-dup-lane-f32 x3 0) nz))
                 (h1 v128 (v128-f32x4-add (v128-dup-lane-f32 x3 1) nz))
                 (h2 v128 (v128-f32x4-add (v128-dup-lane-f32 x3 2) nz))
                 (h3 v128 (v128-f32x4-add (v128-dup-lane-f32 x3 3) nz)))
            ;; Leaving from the middle keeps the test ahead of the accesses that it proves in every iteration.
            (while (!= nb 0)
              (if (u> d (- nb 32)) (break))
              (slice-sub t0 c (* d 4) 128)
              (let ((b0 v128 (load-v128-f32 t0 0)) (b1 v128 (load-v128-f32 t0 16)) (b2 v128 (load-v128-f32 t0 32))
                    (b3 v128 (load-v128-f32 t0 48)) (y v128 (load-v128-f32 u0 d)))
                (let ((p0 v128 (v128-f32x4-mul y e0)) (p1 v128 (v128-f32x4-mul y e1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y e2))
                  (set! y (v128-f32x4-mul y e3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 u1 d))
                (let ((p0 v128 (v128-f32x4-mul y f0)) (p1 v128 (v128-f32x4-mul y f1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y f2))
                  (set! y (v128-f32x4-mul y f3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 u2 d))
                (let ((p0 v128 (v128-f32x4-mul y g0)) (p1 v128 (v128-f32x4-mul y g1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y g2))
                  (set! y (v128-f32x4-mul y g3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 u3 d))
                (let ((p0 v128 (v128-f32x4-mul y h0)) (p1 v128 (v128-f32x4-mul y h1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y h2))
                  (set! y (v128-f32x4-mul y h3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (put-v128-f32! t0 0 b0)
                (put-v128-f32! t0 16 b1)
                (put-v128-f32! t0 32 b2)
                (put-v128-f32! t0 48 b3))
              (let ((b0 v128 (load-v128-f32 t0 64)) (b1 v128 (load-v128-f32 t0 80)) (b2 v128 (load-v128-f32 t0 96))
                    (b3 v128 (load-v128-f32 t0 112)) (y v128 (load-v128-f32 v0 d)))
                (let ((p0 v128 (v128-f32x4-mul y e0)) (p1 v128 (v128-f32x4-mul y e1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y e2))
                  (set! y (v128-f32x4-mul y e3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 v1 d))
                (let ((p0 v128 (v128-f32x4-mul y f0)) (p1 v128 (v128-f32x4-mul y f1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y f2))
                  (set! y (v128-f32x4-mul y f3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 v2 d))
                (let ((p0 v128 (v128-f32x4-mul y g0)) (p1 v128 (v128-f32x4-mul y g1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y g2))
                  (set! y (v128-f32x4-mul y g3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (set! y (load-v128-f32 v3 d))
                (let ((p0 v128 (v128-f32x4-mul y h0)) (p1 v128 (v128-f32x4-mul y h1)))
                  (set! b0 (v128-f32x4-add b0 p0))
                  (set! b1 (v128-f32x4-add b1 p1))
                  (set! p0 (v128-f32x4-mul y h2))
                  (set! y (v128-f32x4-mul y h3))
                  (set! b2 (v128-f32x4-add b2 p0))
                  (set! b3 (v128-f32x4-add b3 y)))
                (put-v128-f32! t0 64 b0)
                (put-v128-f32! t0 80 b1)
                (put-v128-f32! t0 96 b2)
                (put-v128-f32! t0 112 b3))
              (set! d (+ d 32)))))
        (set! a (+ a3 stride)))
      (set! j (+ j 64))
      (set! n (- n 4)))
    (return 0)))

;; Rescale the output so far, add the rescaled sums of the tile, and clear them for the next one. Missing rows alias
;; the last one, which is why row 0 is stored last.
(def- fa_fold ((o (slice u8 mut)) (sums (slice u8 mut)) (packed (slice u8)) (dst i64) (stride i64) (left i64)
               (nb i64)) -> i64
  (slice-sub b packed 4144 32)
  (slice-sub s sums 0 4096)
  (let* ((d1 i64 (+ dst (if (> left 1) stride 0))) (d2 i64 (+ d1 (if (> left 2) stride 0)))
         (d3 i64 (+ d2 (if (> left 3) stride 0))) (c i64 0)
         (z v128 (v128-splat-f32 0.0)) (nz v128 (v128-splat-f32 -0.0)) (f v128 (load-v128-f32 b 0))
         (g v128 (load-v128-f32 b 16))
         (f0 v128 (v128-f32x4-add (v128-dup-lane-f32 f 0) nz)) (g0 v128 (v128-f32x4-add (v128-dup-lane-f32 g 0) nz))
         (f1 v128 (v128-f32x4-add (v128-dup-lane-f32 f 1) nz)) (g1 v128 (v128-f32x4-add (v128-dup-lane-f32 g 1) nz))
         (f2 v128 (v128-f32x4-add (v128-dup-lane-f32 f 2) nz)) (g2 v128 (v128-f32x4-add (v128-dup-lane-f32 g 2) nz))
         (f3 v128 (v128-f32x4-add (v128-dup-lane-f32 f 3) nz)) (g3 v128 (v128-f32x4-add (v128-dup-lane-f32 g 3) nz)))
    (slice-sub o0 o dst nb)
    (slice-sub o1 o d1 nb)
    (slice-sub o2 o d2 nb)
    (slice-sub o3 o d3 nb)
    (if (or (< nb 64) (> nb 1024)) (return 1))
    (while (!= nb 0)
      (if (u> c (- nb 16)) (break))
      (slice-sub y s (* c 4) 64)
      (let ((x0 v128 (v128-f32x4-mul (load-v128-f32 o0 c) f0)) (x1 v128 (v128-f32x4-mul (load-v128-f32 o1 c) f1))
            (x2 v128 (v128-f32x4-mul (load-v128-f32 o2 c) f2)) (x3 v128 (v128-f32x4-mul (load-v128-f32 o3 c) f3)))
        (let ((y0 v128 (v128-f32x4-mul (load-v128-f32 y 0) g0)) (y1 v128 (v128-f32x4-mul (load-v128-f32 y 16) g1))
              (y2 v128 (v128-f32x4-mul (load-v128-f32 y 32) g2)) (y3 v128 (v128-f32x4-mul (load-v128-f32 y 48) g3)))
          (put-v128-f32! o3 c (v128-f32x4-add x3 y3))
          (put-v128-f32! o2 c (v128-f32x4-add x2 y2))
          (put-v128-f32! o1 c (v128-f32x4-add x1 y1))
          (put-v128-f32! o0 c (v128-f32x4-add x0 y0))))
      (put-v128-f32! y 0 z)
      (put-v128-f32! y 16 z)
      (put-v128-f32! y 32 z)
      (put-v128-f32! y 48 z)
      (set! c (+ c 16)))
    (return 0)))

;; Interleave four query rows of nb bytes and clear their output rows. Rows past the last one repeat it, and their
;; results are dropped.
(def- fa_pack ((packed (slice u8 mut)) (q (slice u8)) (o (slice u8 mut)) (src i64) (stride i64) (dst i64)
               (ostride i64) (left i64) (nb i64)) -> i64
  (slice-sub p packed 0 4096)
  (let ((r i64 0))
    (if (or (< nb 64) (> nb 1024)) (return 1))
    (while (<= r 48)
      (slice-sub row q src nb)
      (slice-sub zero o dst nb)
      (slice-sub out p r 4048)
      (let ((c i64 0))
        (while (u<= c (- nb 16))
          (put-v128-f32! out (* c 4) (load-v128-f32 row c))
          (put-v128-f32! zero c (v128-splat-f32 0.0))
          (set! c (+ c 16))))
      (set! left (- left 1))
      (if (> left 0)
        (progn
          (set! src (+ src stride))
          (set! dst (+ dst ostride))))
      (set! r (+ r 16)))
    (return 0)))

;; Divide an output row by its weight sum. Returns 5 on a non-finite value.
(def- fa_finish ((o (slice u8 mut)) (dst i64) (sum f32) (nb i64)) -> i64
  (slice-sub w o dst nb)
  (if (or (< nb 64) (> nb 1024)) (return 1))
  (let ((c i64 0) (bad f32 0.0))
    (while (u<= c (- nb 16))
      (slice-sub x w c 16)
      (let ((x0 f32 (f32/ (load-f32 x 0) sum)) (x1 f32 (f32/ (load-f32 x 4) sum)) (x2 f32 (f32/ (load-f32 x 8) sum))
            (x3 f32 (f32/ (load-f32 x 12) sum)))
        (put-f32! x 0 x0)
        (put-f32! x 4 x1)
        (put-f32! x 8 x2)
        (put-f32! x 12 x3)
        (set! bad (f32* (f32* (f32* (f32* bad x0) x1) x2) x3)))
      (set! c (+ c 16)))
    (return (if (= (f32-eq bad 0.0) 0) 5 0))))

;; Check a strided view's extent without multiplying untrusted row counts and strides.
(def- fa_span ((bytes i64) (stride i64) (rows i64) (width i64)) -> i64
  (if (< bytes width) (return 0))
  (if (= stride 0) (return 1))
  (if (< stride width) (return 0))
  (return (if (<= (- rows 1) (/ (- bytes width) stride)) 1 0)))

;; Attend the work items begin to end, each four query rows of one key/value head and all of its query heads. Keys are
;; read in tiles of 64 with an online softmax. Returns 0, 1 for an unusable geometry or 5 for a non-finite result.
(def ampk_full_attn_rows ((q (slice u8)) (k (slice u8)) (v (slice u8)) (o (slice u8 mut)) (geom (slice u8))
                          (packed (slice u8 mut)) (s (slice u8 mut)) (begin i64) (end i64) (scale f32)) -> i64
  (if (or (slice-null? q) (slice-null? k) (slice-null? v) (slice-null? o) (slice-null? geom)
          (slice-null? packed) (slice-null? s) (< (len geom) 72) (< (len packed) 5200) (< (len s) 4096))
    (return 1))
  (slice-sub g geom 0 72)
  (slice-sub st packed 4096 48)
  (let* ((qs i64 (field-get AmpkFullAttn q_stride g 0)) (ks i64 (field-get AmpkFullAttn k_stride g 0))
         (vs i64 (field-get AmpkFullAttn v_stride g 0)) (os i64 (field-get AmpkFullAttn o_stride g 0))
         (rows i64 (field-get AmpkFullAttn rows g 0)) (heads i64 (field-get AmpkFullAttn heads g 0))
         (kvh i64 (field-get AmpkFullAttn kv_heads g 0)) (hd i64 (field-get AmpkFullAttn head_dim g 0))
         (t_src i64 (field-get AmpkFullAttn t_src g 0)) (nb i64 (* hd 4)) (c i64 0))
    ;; Counts run from 1 to 2^32, so no product below overflows. fa_span rejects negative strides.
    (if (or (u> (- hd 16) 240) (!= (bit-and hd 15) 0)
            (u> (bit-or (- rows 1) (bit-or (- t_src 1) (- heads 1))) 0xFFFFFFFF)
            (< kvh 1) (!= (mod heads kvh) 0) (u> end (* (/ (+ rows 3) 4) kvh)) (u> begin end)
            (= ks 0) (= vs 0) (= os 0)
            (= (call-leaf fa_span (len q) qs rows (* heads nb)) 0)
            (= (call-leaf fa_span (len k) ks t_src (* kvh nb)) 0)
            (= (call-leaf fa_span (len v) vs t_src (* kvh nb)) 0)
            (= (call-leaf fa_span (len o) os rows (* heads nb)) 0))
      (return 1))
    ;; The sums of a tile start at zero, and fa_fold clears them again.
    (while (< c 4096)
      (put-v128-f32! s c (v128-splat-f32 0.0))
      (set! c (+ c 16)))
    (let* ((qpk i64 (/ heads kvh)) (i i64 (* begin qpk)))
      ;; Each pass takes four rows of query head qh, from row r0 on.
      (while (< i (* end qpk))
        (let* ((r0 i64 (* (/ i heads) 4)) (qh i64 (mod i heads)) (kb i64 (* (/ qh qpk) nb)) (left i64 (- rows r0))
               (dst i64 (+ (* qh nb) (* r0 os))) (t0 i64 0) (r i64 0))
          (call-leaf fa_pack packed q o (+ (* qh nb) (* r0 qs)) qs dst os left nb)
          ;; The largest score so far is -inf, so the factors of the first tile are 0 and 1, and the weight sum that the
          ;; last pass left has no effect. It is finite, because fa_finish checked it.
          (put-v128-f32! st 16 (v128-splat-f32 (bits->f32 0xFF800000)))
          (put-v128-f32! st 32 (v128-splat-f32 0.0))
          (while (< t0 t_src)
            (let ((n i64 (- t_src t0)))
              (if (> n 64) (set! n 64))
              (let ((rc i64 (call-leaf fa_score packed k (+ kb (* t0 ks)) ks n nb left scale)))
                (if (!= rc 0) (return rc)))
              (call-leaf fa_weigh packed n)
              (call-leaf fa_mix packed v s (+ kb (* t0 vs)) vs n nb left)
              (call-leaf fa_fold o s packed dst os left nb))
            (set! t0 (+ t0 64)))
          (while (and (< r 4) (< r left))
            (let ((rc i64 (call-leaf fa_finish o (+ dst (* r os)) (load-f32 st (+ 32 (* r 4))) nb)))
              (if (!= rc 0) (return rc)))
            (set! r (+ r 1))))
        (set! i (+ i 1))))
    (return 0)))

;; ---- Operands of the encoder operators ----

;; Validation has bounded every view and record, so addresses are plain i64 values. Dereferencing zero traps.
(def- enc_words ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))

;; Address of view record vid (32 bytes, after the program table): target, row mode, u64 offset, stride, row bytes, rows.
(def- enc_view ((plan i64) (vid i64)) -> i64
  (let-mv ((p (ptr u64)) (_p i64)) (call-leaf enc_words plan)
    (return (+ (+ plan 16) (+ (shl (bit-and (ptr-load-u64 p 0) 0xffffffff) 4) (shl vid 5))))))

;; Resolve the operands of PLAN operator k into out and return its 64-byte record, which follows the views. An operand is
;; an ampk_span, four 64-bit words on every target: the address of the first row of its view, the bytes from there to the
;; end of its buffer or inline tensor, its stride and its rows. In an encoder program a view has one row or all of them.
(def ampk_enc_spans ((tensors (ptr u8)) (plan (ptr u64)) (mem (ptr u8)) (weights (ptr u8)) (r2 (ptr u8)) (k i64)
                     (out (ptr u64 mut))) -> c-ptr
  (let ((rec i64 (+ (call-leaf enc_view (ptr-addr plan) (bit-and (ptr-load-u64 plan 1) 0xffffffff)) (shl k 6))) (i i64 0))
    (let-mv ((r (ptr u64)) (_r i64)) (call-leaf enc_words rec)
      (let ((n i64 (bit-and (shr (ptr-load-u64 r 0) 32) 255)))
        (while (and (< i n) (< i 6))
          ;; Operand i is u32 word i + 2 of the record.
          (let ((vid i64 (bit-and (shr (ptr-load-u64 r (+ (shr i 1) 1)) (shl (bit-and i 1) 5)) 0xffffffff)) (j i64 (shl i 2)))
            (let-mv ((v (ptr u64)) (_v i64)) (call-leaf enc_words (call-leaf enc_view (ptr-addr plan) vid))
              (let* ((head i64 (ptr-load-u64 v 0)) (off i64 (ptr-load-u64 v 1)) (id i64 (bit-and head 0x7fffffff))
                     (base i64 (ptr-addr r2)) (at i64 (+ (+ (ptr-addr mem) 24) (shl id 5))))
                ;; Bit 31 selects a tensor, whose data offset and size are at byte 32 of its 64-byte record.
                (if (!= (bit-and head 0x80000000) 0)
                  (progn (set! base (ptr-addr weights)) (set! at (+ (+ (ptr-addr tensors) 48) (shl id 6)))))
                (let-mv ((b (ptr u64)) (_b i64)) (call-leaf enc_words at)
                  (ptr-put-u64! out j (+ (+ base off) (ptr-load-u64 b 0)))
                  (ptr-put-u64! out (+ j 1) (- (ptr-load-u64 b 1) off)))
                (ptr-put-u64! out (+ j 2) (bit-and (ptr-load-u64 v 2) 0xffffffff))
                (ptr-put-u64! out (+ j 3) (if (= (shr head 32) 2) 1 (bit-and (ptr-load-u64 v 3) 0xffffffff))))))
          (set! i (+ i 1)))))
    (return rec)))

;; 0 when n binary32 values are finite, else 5.
(def ampk_enc_finite ((x (ptr u32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (= (bit-and (ptr-load-u32 x i) 0x7f800000) 0x7f800000) (return 5))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Encoder dispatch ----

;; The target folds this layout size to the native word width.
(struct-layout EncWord (p c-ptr))

;; fa_ctx in ampk_run.c: the model and spans for the pool callback, the attention geometry, its scale, and the
;; row or work-item count of the call that ampk_enc_plan selects.
(struct-layout EncCtx (m c-ptr) (v c-ptr) (g AmpkFullAttn) (scale u32) (n i64))

;; A pointer field of ampk_model at its LP64 or ILP32 byte offset. mlm_abi_pins.aln pins both layouts.
(def- enc_model_ptr ((m (ptr u32)) (lp i64) (il i64)) -> i64
  (let ((i i64 (shr (if (= (sizeof EncWord) 8) lp il) 2)))
    (return (if (= (sizeof EncWord) 8)
              (bit-or (ptr-load-u32 m i) (shl (ptr-load-u32 m (+ i 1)) 32))
              (ptr-load-u32 m i)))))

;; Recover pointers stored in the model.
(def- enc_bytes ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))
(def- enc_ints ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))

;; Resolve PLAN operator k of a model, whose sections and regions the leaf reads itself, and decode its
;; record into an ampk_op_rec: the split first words, then the views, integers and f0 moved up by one word.
(def ampk_enc_op ((m (ptr u32)) (k i64) (out (ptr u64 mut)) (r (ptr u32 mut))) -> c-ptr
  (let-mv ((tensors (ptr u8)) (_t i64)) (call-leaf enc_bytes (call-leaf enc_model_ptr m 2120 2108))
    (let-mv ((plan (ptr u64)) (_p i64)) (call-leaf enc_words (call-leaf enc_model_ptr m 2128 2112))
      (let-mv ((mem (ptr u8)) (_m i64)) (call-leaf enc_bytes (call-leaf enc_model_ptr m 2136 2116))
        (let-mv ((weights (ptr u8)) (_w i64)) (call-leaf enc_bytes (call-leaf enc_model_ptr m 48 48))
          (let-mv ((r2 (ptr u8)) (_r i64)) (call-leaf enc_bytes (call-leaf enc_model_ptr m 2144 2120))
            (let ((o i64 (call-leaf ampk_enc_spans tensors plan mem weights r2 k out)) (i i64 2))
              (let-mv ((rec (ptr u32)) (_o i64)) (call-leaf enc_ints o)
                (ptr-put-u32! r 0 (bit-and (ptr-load-u32 rec 0) 0xffff))
                (ptr-put-u32! r 1 (shr (ptr-load-u32 rec 0) 16))
                (ptr-put-u32! r 2 (bit-and (ptr-load-u32 rec 1) 255))
                (while (< i 15)
                  (ptr-put-u32! r (+ i 1) (ptr-load-u32 rec i))
                  (set! i (+ i 1))))
              (return o))))))))

;; Plan one shared encoder operator, or full attention over rows query rows when rows is positive. The result
;; is 1 for a text operator over the rows in the context, 2 for attention over its work items, and 0 for an
;; operator the encoders do not share. MATMUL counts the rows of its second operand, and every u32 count wraps
;; as it did in C.
(def ampk_enc_plan ((c (slice u8 mut)) (m (ptr u32)) (r (ptr u32)) (v (ptr u64)) (rows i64)) -> i64
  (if (!= (len c) (sizeof EncCtx)) (return 0))
  (field-put! EncCtx m c 0 (ptr-addr m))
  (field-put! EncCtx v c 0 (ptr-addr v))
  (let ((op i64 (ptr-load-u32 r 0)) (g i64 (offsetof EncCtx g)))
    (if (= rows 0)
      (progn
        (if (or (= op 3) (= op 5) (= op 6) (= op 7) (= op 11) (= op 17))
          (progn
            (field-put! EncCtx n c 0 (bit-and (ptr-load-u64 v (if (= op 6) 7 3)) 0xffffffff))
            (return 1)))
        (if (or (!= op 20) (!= (ptr-load-u32 r 10) 1)) (return 0))))
    (let-mv ((meta (ptr u32)) (_m i64)) (call-leaf enc_ints (call-leaf enc_model_ptr m 672 672))
      (let ((kvh i64 (ptr-load-u32 meta 14)) (t-src i64 (ptr-load-u32 meta 22)))
        (if (= rows 0) (set! rows t-src))
        (field-put! AmpkFullAttn q_stride c g (ptr-load-u64 v 2))
        (field-put! AmpkFullAttn k_stride c g (ptr-load-u64 v 6))
        (field-put! AmpkFullAttn v_stride c g (ptr-load-u64 v 10))
        (field-put! AmpkFullAttn o_stride c g (ptr-load-u64 v 14))
        (field-put! AmpkFullAttn rows c g rows)
        (field-put! AmpkFullAttn heads c g (ptr-load-u32 meta 13))
        (field-put! AmpkFullAttn kv_heads c g kvh)
        (field-put! AmpkFullAttn head_dim c g (ptr-load-u32 meta 15))
        (field-put! AmpkFullAttn t_src c g t-src)
        (field-put! EncCtx scale c 0 (ptr-load-u32 r 15))
        (field-put! EncCtx n c 0 (bit-and (* (shr (+ rows 3) 2) kvh) 0xffffffff))
        (return 2)))))
