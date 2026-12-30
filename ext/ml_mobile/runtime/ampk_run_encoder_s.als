
;;; Operators that the speech and vision encoders share, and the pool adapter of the full attention leaf.
;; The context of a pool task, in bytes: a SpeechOp, an EncOp or, the largest, a RunTile.
(struct-layout RunTask (b (array u8 584)))
(extern-c enc-spans ((tensors word) (plan word) (mem word) (weights word) (r2 word) (k i64) (out word)) -> word "ampk_enc_spans")
(extern-c decode-op ((o word) (rec word)) -> word "ampk_decode_op_rec")
(extern-c exec-ops ((m word) (rec word) (pos word) (n word) (last word)) -> int "ampk_exec_ops")
(extern-c run-par ((m word) (total word) (fn (c-fn ((ctx (ptr RunTask)) (tid u32) (begin u32) (end u32)) -> i32)) (ctx word) (dyn word)) -> int "ampk_run_par")
(extern-c gemm ((w word) (bias word) (xs word) (ys word) (m i64) (n i64) (o i64) (end i64)) -> i64 "ampk_gemm_f32_rows")
(extern-c attn-rows ((q word) (qn i64) (k word) (kn i64) (v word) (vn i64) (o word) (on i64) (geom word) (gn i64) (packed word) (pn i64)
                     (sums word) (sn i64) (begin i64) (end i64) (scale f32)) -> i64 "ampk_full_attn_rows")

;; One encoder operator: its six operands and its decoded record, ampk_op_rec, then the geometry of the attention leaf and
;; the model. Each operand has the address of its first row, the bytes from there to the end of its buffer or tensor, the
;; row stride and the row count.
(struct-layout EncSpan (at u64) (room u64) (stride u64) (rows u64))
(struct-layout EncOp
  (spans (array u64 24)) (op u32) (flags u32) (n_ops u32) (v (array u32 6)) (i0 u32) (i1 u32) (rest (array u32 4)) (f0 u32)
  (geom (array u64 9)) (model u64))

(extern-c task-at ((w (ptr u8 mut))) -> (ptr RunTask) "ampk_run_task")
(extern-c attn-items ((m (ptr RunModelBytes)) (c word) (n i64) (rows i64)) -> i64 "ampk_run_attn")

;; Fill the EncOp c, which already names its model, with PLAN operator k and return the address of its record.
(def- enc-op ((m (ptr RunModelBytes)) (k i64) (c (ptr RunTask))) -> i64
  (field-slice v RunModelBytes b m)
  (let ((o i64 (enc-spans (field-get RunModel tensors_sec v 0) (field-get RunModel plan_sec v 0) (field-get RunModel memplan_sec v 0)
                          (field-get RunModel weights_base v 0) (field-get RunModel r2_static v 0) k (bit-and (ptr-addr c) word-mask))))
    (decode-op (bit-and o word-mask) (bit-and (+ (ptr-addr c) (offsetof EncOp op)) word-mask))
    (return o)))

;; Attend rows [begin, end) with the scratch of the leaf on this stack. The bound of 12288 bytes, the most that the scratch,
;; the leaf and their frames use, keeps attention on the stack that touch_stack in ampk_pool_s.als maps.
(static-buf attn-space 9296 :align 16) ; @wasm32
(def- fa_worker ((ctx (ptr RunTask)) (tid u32) (begin u32) (end u32)) -> i32
  (local-buf attn-space 9296) ; @native
  (field-slice v RunTask b ctx)
  (let ((a i64 (address attn-space)))
    (call-leaf record-sp (load-u64 v (offsetof EncOp model)) tid (- a 2992)) ; @native
    (return (attn-rows (bit-and (load-u64 v 0) word-mask) (load-u64 v 8) (bit-and (load-u64 v 32) word-mask) (load-u64 v 40) (bit-and (load-u64 v 64) word-mask) (load-u64 v 72)
                       (bit-and (load-u64 v 96) word-mask) (load-u64 v 104) (bit-and (+ (ptr-addr ctx) (offsetof EncOp geom)) word-mask) 72 (bit-and a word-mask) 5200 (bit-and (+ a 5200) word-mask) 4096
                       begin end (bits->f32 (field-get EncOp f0 v 0))))))

;; Attend `rows` query rows of operand 0 over the T_src rows of the key and value operands 1 and 2.
(def ampk_full_attn ((m (ptr RunModelBytes)) (c (ptr RunTask)) (rows i64)) -> i64
  (return (run-par (bit-and (ptr-addr m) word-mask) (bit-and (attn-items m (bit-and (ptr-addr c) word-mask) 336 rows) word-mask) (leaf-addr fa_worker) (bit-and (ptr-addr c) word-mask) 0)))

;; LAYERNORM, QUANT_A8, MATMUL, ADD, GELU, POS_EMBED and full ATTN mean the same in both encoders.
(def ampk_exec_encoder_common_op ((m (ptr RunModelBytes)) (c (ptr RunTask))) -> i64
  (field-slice v RunTask b c)
  (let ((op i64 (field-get EncOp op v 0)))
    (if (and (= op 20) (= (field-get EncOp i1 v 0) 1)) (return (call-leaf ampk_full_attn m c (run-meta m 88))))
    ;; The mask ends at bit 17, and a shift by a larger op would wrap around it.
    (if (> op 28) (return 4))
    (if (= (bit-and (shr 0x208e8 op) 1) 0) (return 4))
    (return (exec-ops (bit-and (ptr-addr m) word-mask) (bit-and (+ (ptr-addr c) (offsetof EncOp op)) word-mask) 0
                      (bit-and (if (= op 6) (load-u64 v 56) (load-u64 v 24)) word-mask) 1))))
