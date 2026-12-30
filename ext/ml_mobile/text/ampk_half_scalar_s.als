;;; Binary16 kernels of the AMPK text operators for a Wasm32 module whose C units are built without SIMD128. build_text.aln
;;; appends this file to ampk_ops_text_s.als for the target wasm32-scalar. Such a module picks the scalar tier, and one
;;; scalar loop keeps it small. The results have the bits of the 8-partial sums in Section 5.5.

(def- half_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))

;; Sum of n products at oa: binary16 values ws bytes apart at w by binary32 values xs bytes apart at x. Value i goes to
;; partial i & mask of the 8 at ta. A mask of 0 leaves the others at zero, which changes no sum.
(def- half_one ((w i64) (ws i64) (x i64) (xs i64) (n i64) (mask i64) (ta i64) (oa i64)) -> i64
  (let ((i i64 0))
    (let-mv ((c (ptr f32 mut)) (o (ptr f32 mut))) (call-leaf half_ptrs ta oa)
      (put-v128-f32! c 0 (v128-splat-f32 0.0))
      (put-v128-f32! c 4 (v128-splat-f32 0.0))
      (while (< i n)
        (let-mv ((p (ptr f32 mut)) (y (ptr f32 mut))) (call-leaf half_ptrs (+ ta (shl (bit-and i mask) 2)) x)
          (put-f32! p 0 (f32+ (load-f32 p 0) (f32* (load-f32 y 0) (call-leaf half_at w)))))
        (set! w (+ w ws))
        (set! x (+ x xs))
        (set! i (+ i 1)))
      (put-f32! o 0 (f32+ (v128-reduce-add-f32 (load-v128-f32 c 0)) (v128-reduce-add-f32 (load-v128-f32 c 4)))))
    (return 0)))

;; One binary16 dot product for C callers, with 12 lanes of temporaries at tp. xs holds the address of the row.
(def ampk_tx_dot_f16 ((w (ptr u8)) (xs (ptr u8)) (n i64) (tp (ptr f32 mut))) -> f32
  (call-leaf half_one (ptr-addr w) 2 (call-leaf cell_at (ptr-addr xs) 0) 4 n 7 (ptr-addr tp) (ptr-addr tp))
  (return (load-f32 tp 0)))

;; Dots of g binary16 weight rows at wa, ps bytes apart, with the m activation rows of a job whose temporaries start at
;; ya. Row i by activation row k is result k * os + i.
(def- half_dots ((wa i64) (ps i64) (g i64) (m i64) (n i64) (ya i64) (os i64)) -> i64
  (let ((i i64 0) (k i64 0))
    (while (< k m)
      (set! i 0)
      (while (< i g)
        (call-leaf half_one (+ wa (* i ps)) 2 (call-leaf cell_at (- ya (* 16 (sizeof Cell))) k) 4 n 7 (+ ya 1024)
          (+ ya (shl (+ (* k os) i) 2)))
        (set! i (+ i 1)))
      (set! k (+ k 1)))
    (return 0)))

;; Weighted sums at ta of lanes values from tlen binary16 KV rows at va, step bytes apart, for qc queries. Weights are
;; at sca, 256 bytes apart per query like the sums.
(def- half_sums ((va i64) (step i64) (sca i64) (tlen i64) (qc i64) (lanes i64) (ta i64)) -> i64
  (let ((d i64 0) (k i64 0))
    (while (< k qc)
      (set! d 0)
      (while (< d lanes)
        (call-leaf half_one (+ va (shl d 1)) step (+ sca (shl k 8)) 4 tlen 0 (+ ta 1024) (+ ta (shl (+ (shl k 6) d) 2)))
        (set! d (+ d 1)))
      (set! k (+ k 1)))
    (return 0)))
