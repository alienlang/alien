
;;; The vision program: the pool with its F32 tiles, the shared encoder operators and the FP bracket around the leaves of
;;; ampk_ops_vision_s.als.
(extern-c vis-admit ((ready i64) (w i64) (h i64) (edge i64) (stride i64) (len i64) (gap i64) (cap i64)) -> i64 "ampk_vis_admit")
(extern-c vis-resize ((st word) (n i64) (ws word) (wn i64) (ring word) (rn i64) (src word) (sn i64) (out word) (on i64)) -> i64 "ampk_vis_resize")
(extern-c patch-gather ((img word) (n i64) (dst word) (dn i64) (s i64) (ps i64) (p i64)) -> i64 "ampk_vis_e10_patch_gather")
(extern-c vis-op ((o word) (on i64) (meta word) (mn i64) (in word) (inn i64) (x word) (xn i64) (cls word) (cn i64) (y word) (yn i64)
                  (lut word) (ln i64) (sin i64) (sout i64)) -> i64 "ampk_vis_op")
(extern-c enc-finite ((x word) (n i64)) -> i64 "ampk_enc_finite")

;; A GEMM of `rows` inputs with four weight rows for each pool item. 32 input and 32 output pointers follow.
(struct-layout VisTile (w u64) (bias u64) (rows u64) (outs u64) (dim u64))
(def- tile-worker ((ctx (ptr RunTask)) (tid u32) (begin u32) (end u32)) -> i32
  (field-slice v RunTask b ctx)
  (let ((outs i64 (field-get VisTile outs v 0)) (last i64 (* 4 end)))
    (return (gemm (bit-and (field-get VisTile w v 0) word-mask) (bit-and (field-get VisTile bias v 0) word-mask)
                  (bit-and (+ (ptr-addr ctx) (sizeof VisTile)) word-mask)
                  (bit-and (+ (ptr-addr ctx) (+ (sizeof VisTile) (* 32 (sizeof RunWord)))) word-mask)
                  (field-get VisTile rows v 0) (field-get VisTile dim v 0) (* 4 begin) (if (> last outs) outs last)))))

;; Embed the patches, up to 32 at a time in the larger of the vision workspace and one thread's scratch.
(static-buf tile-space 552 :align 16) ; @wasm32
(def- patch-embed ((m (ptr RunModelBytes)) (c (ptr RunTask))) -> i64
  (local-buf tile-space 552) ; @native
  (field-slice v RunModelBytes b m)
  (field-slice op RunTask b c)
  (let* ((s i64 (run-meta m 96)) (ps i64 (run-meta m 156)) (n i64 (field-get EncOp i0 op 0)) (k i64 (* 3 (* ps ps))) (p i64 0) (j i64 0) (rc i64 0)
         (lay i64 (offsetof RunModel lay)) (buf i64 (field-get RunModel r4_scratch v 0)) (room i64 (field-get RunLayout per_thread_scratch v lay)))
    (if (u> (load-u64 v (+ lay 280)) room)
      (progn
        (set! room (load-u64 v (+ lay 280)))
        (set! buf (+ buf (load-u64 v (+ lay 272))))))
    ;; Open has already validated s and ps. Keep the division total in internal callers too.
    (if (or (= k 0) (u< room (* 4 k))) (return 8))
    (set! room (udiv room (* 4 k)))
    (if (u> room 32) (set! room 32))
    ;; The image needs 3 s s floats in operand 0, and the largest batch of patches has to end within Region 4.
    (if (and (!= n 0)
             (or (u< (load-u64 op 8) (* 12 (* s s)))
                 (u> (+ (- buf (field-get RunModel r4_scratch v 0)) (* room (* 4 k)))
                     (bit-and (field-get RunLayout r4_size v lay) -4))))
      (return 8))
    (field-put! VisTile w tile-space 0 (load-u64 op 32))
    (field-put! VisTile bias tile-space 0 (if (= (bit-and (field-get EncOp flags op 0) 4) 0) 0 (load-u64 op 96)))
    (field-put! VisTile outs tile-space 0 (run-meta m 44))
    (field-put! VisTile dim tile-space 0 k)
    (while (and (= rc 0) (< p n))
      (if (< (- n p) room) (set! room (- n p)))
      (field-put! VisTile rows tile-space 0 room)
      (set! j 0)
      (while (< j room)
        (let ((x i64 (+ buf (* (* 4 k) j))) (at i64 (+ (sizeof VisTile) (* (bit-and j 31) (sizeof RunWord)))))
          (field-put! RunWord p tile-space at x)
          (field-put! RunWord p tile-space (+ at (* 32 (sizeof RunWord))) (+ (load-u64 op 64) (* (+ p j) (load-u64 op 80))))
          (if (= (patch-gather (bit-and (load-u64 op 0) word-mask) (* 3 (* s s)) (bit-and x word-mask) k s ps (+ p j)) 0) (return 8)))
        (set! j (+ j 1)))
      (set! rc (run-par (bit-and (ptr-addr m) word-mask) (bit-and (shr (+ (field-get VisTile outs tile-space 0) 3) 2) word-mask) (leaf-addr tile-worker)
                        (bit-and (address tile-space) word-mask) 0))
      (set! p (+ p room)))
    (return rc)))

;; Run a leaf on the rows of its operands. One dense output has at most 2^28 floats, the strided rows of CLS_PREPEND more.
;; IMAGE_NORM keeps its 1 KiB table at the start of R4: every vision model reserves at least one 12 KiB source row.
(def- leaf-op ((m (ptr RunModelBytes)) (o i64) (c (ptr RunTask))) -> i64
  (field-slice v RunModelBytes b m)
  (field-slice op RunTask b c)
  (let* ((cls i64 (if (= (field-get EncOp op op 0) 32) 32 0)) (y i64 (+ 32 cls)) (outs i64 (shr (load-u64 op (+ y 8)) 2)))
    (if (and (= cls 0) (> outs 268435456)) (set! outs 268435456))
    (return (vis-op (bit-and o word-mask) 64 (field-get RunPrefix meta v (offsetof RunModel pi)) 512 (bit-and (load-u64 op 0) word-mask) (load-u64 op 8)
                    (bit-and (load-u64 op 0) word-mask) (field-get EncOp i0 op 0) (bit-and (load-u64 op 32) word-mask) (load-u64 op 40)
                    (bit-and (load-u64 op y) word-mask) outs (field-get RunModel r4_scratch v 0) 256 (load-u64 op 16) (load-u64 op (+ y 16))))))

(static-buf image-space 336 :align 16) ; @wasm32
(def ampk_exec_image_encode ((m (ptr RunModelBytes))) -> i32
  (local-buf image-space 336) ; @native
  (field-slice v RunModelBytes b m)
  (field-put! EncOp model image-space 0 (ptr-addr m))
  (let ((c (ptr RunTask) (task-at image-space)) (i i64 0) (rc i64 0) (first i64 (field-get RunModel image_first_op v 0)) (count i64 (field-get RunModel image_op_count v 0)))
    (while (and (= rc 0) (< i count))
      (let* ((o i64 (call-leaf enc-op m (+ first i) c)) (op i64 (field-get EncOp op image-space 0)))
        (set! rc (cond ((= op 31) (call-leaf patch-embed m c))
                       ;; POOL mode 2 attends a fixed query, the probe.
                       ((and (= op 33) (= (field-get EncOp i0 image-space 0) 2)) (call-leaf ampk_full_attn m c 1))
                       ((>= op 30) (call-leaf leaf-op m o c))
                       (else (call-leaf ampk_exec_encoder_common_op m c)))))
      (set! i (+ i 1)))
    (return rc)))

;; Resize the image that st describes into the RGB input role and encode it.
(def- image-program ((m (ptr RunModelBytes)) (st i64) (s i64) (rgb word) (n i64)) -> i64
  (field-slice v RunModelBytes b m)
  (let* ((lay i64 (offsetof RunModel lay)) (ws i64 (+ (field-get RunModel r4_scratch v 0) (load-u64 v (+ lay 272)))) (wn i64 (load-u64 v (+ lay 280)))
         (rc i64 (- 0 (vis-resize (bit-and st word-mask) 32 (bit-and ws word-mask) wn (bit-and ws word-mask) wn rgb n (field-get RunModel rgb_in v 0) (* 3 (* s s))))))
    (if (= rc 0) (set! rc (call-leaf ampk_exec_image_encode m)))
    (if (= rc 0) (set! rc (enc-finite (field-get RunModel embedding_out v 0) (run-meta m 100))))
    (return rc)))

(static-buf request-space 32 :align 16) ; @wasm32
(def ampk_image_embed ((m (ptr RunModelBytes)) (rgb word) (size word) (w i32) (h i32) (stride i32) (out word) (dim word) (e (ptr RunErrBytes mut))) -> u32
  (attrs (visibility default))
  (if (ptr-null? m) (return (run-report e 7 0)))
  ;; The request of ampk_vis_resize: architecture, output edge, width, height and row stride.
  (local-buf request-space 32) ; @native
  (local-buf env 16) ; @native
  (field-slice v RunModelBytes b m)
  (let* ((emb i64 (field-get RunModel embedding_out v 0)) (s i64 (run-meta m 96)) (rc i64 0) (bad i64 0) (edge i64 4096) (gap i64 0) (cap i64 0x7fffffffffffffff)
         (n i64 (if (< size 0) 0x7fffffffffffffff size)))
    (set! edge (load-u32 v (offsetof RunModel wasm_max_input))) ; @wasm32
    (if (= edge 0) (set! edge 2048)) ; @wasm32
    (set! cap (load-u32 v (offsetof RunModel wasm_ingress_cap))) ; @wasm32
    (set! gap (load-u32 v (offsetof RunModel wasm_ingress_ptr))) ; @wasm32
    (set! gap (if (= gap 0) -1 (- rgb gap))) ; @wasm32
    (set! bad (vis-admit (if (or (!= (run-meta m 0) 4) (= (field-get RunModel image_op_count v 0) 0) (= (field-get RunModel rgb_in v 0) 0) (= emb 0)
                                 (= (load-u64 v (+ (offsetof RunModel lay) 280)) 0)) 0 1)
                         (if (or (= out 0) (= dim 0)) 0 w) h edge (if (= rgb 0) 0 stride) n gap cap))
    (if (!= bad 0) (return (run-report e (+ bad 47) 0)))
    (put-u32! request-space 0 (run-meta m 4))
    (put-u32! request-space 4 (bit-and s 0xffffffff))
    (put-u32! request-space 8 (bit-and w 0xffffffff))
    (put-u32! request-space 12 (bit-and h 0xffffffff))
    (put-u32! request-space 16 (bit-and stride 0xffffffff))
    (fenv-enter env) ; @native
    (set! rc (call-leaf image-program m (address request-space) s rgb n))
    (fenv-leave env) ; @native
    (if (= rc 0)
      (progn
        (call-leaf store-word out emb)
        (call-leaf store dim (run-meta m 100)))
      (progn
        (c-set (bit-and emb word-mask) 0 (load-u64 v (+ (offsetof RunModel role_size) 40)))
        (set! bad 54)))
    (return (run-report e bad rc))))
(def- store-word ((p c-ptr) (v i64)) -> i64
  (call-leaf store p v)
  (if (= (sizeof RunWord) 8) (call-leaf store (+ p 4) (shr v 32)))
  (return 0))
