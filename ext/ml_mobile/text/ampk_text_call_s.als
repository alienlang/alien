;;; Calls through function pointers for the AMPK text STEP operators, and the records that these calls share with
;;; ampk_text_host_s.als. text/build_text_host.aln selects the parts of one target. mlm_abi_check.aln compares the records with
;;; ampk_model, and with Tx and Job of ampk_ops_text_s.als.
;;;
;;; A kernel number of ampk_ops_text_s.als is 16 times a slot of ampk_tier plus the argument list of that slot:
;;;   1 (x, nb, dst), a quantizer that returns a status          2 (p, q, 8 ps, 8 qs, ng, a, m, nb, y)
;;;   3 (p, hs, ps, q, qst, qs, ng, a, m, nb, y)                 4 (p, hs, q, qst, a, m, nb, y)
;;;   5 (p, q, a[0], nb, y)                                      6 (p, q, a, m, nb, y)
;;;   7 (p, ps, a[k], nb, y)                                     8 (p, a[k], nb), whose binary32 result goes to y
;;; Lists 2 and 3 take all groups of weight rows at once, 4 to 6 one group, 7 one group and one activation row, and 8 one
;;; weight row and one activation row.

;; TextModel mirrors the prefix through the callbacks; the arithmetic leaf gets the full model length.
;;; ---- records, native ----
(struct-layout TextModel (head (array u32 3)) (eff_threads u32) (rest (array u64 298)) (tier c-ptr) (pool c-ptr)
  (par_run (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32))
  (par_run_dyn (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32))
  (record_sp (c-fn ((pool usize) (tid u32) (sp usize)) -> void)) (step (array u32 2)))
(struct-layout TextTier (name c-ptr) (quant_32 (c-fn ((x usize) (n usize) (out (ptr u64 mut) :borrowed)) -> u32)))
(struct-layout TextOp (total u32) (total_top u32) (dyn i32) (dyn_top u32) (rest (array u64 100)))
;; y starts the 552 temporaries.
(struct-layout TextCall (p c-ptr) (q c-ptr) (dst c-ptr) (ps u64) (qs u64) (hs u64) (qst u64) (g u64) (ng u64) (m u64)
  (nb u64) (own (array u64 15)) (a (array c-ptr 16)) (y f32) (more (array f32 551)))
;; The caller's job lies apart from the operation, so that its writes do not take cache lines from the workers.
(struct-layout TextRun (model (ptr TextModel)) (op TextOp) (apart (array u64 8)) (job TextCall))

;; Wasm32 reads the low word of each count, which holds all of it.
;;; ---- records, wasm ----
(struct-layout TextModel (head (array u32 3)) (eff_threads u32) (rest (array u64 286)) (tier c-ptr) (pool c-ptr)
  (par_run (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32))
  (par_run_dyn (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32))
  (record_sp (c-fn ((pool usize) (tid u32) (sp usize)) -> void)) (step (array u32 2)))
(struct-layout TextTier (name c-ptr) (quant_32 (c-fn ((x usize) (n usize) (out (ptr u64 mut) :borrowed)) -> u32)))
(struct-layout TextOp (total u32) (total_top u32) (dyn i32) (dyn_top u32) (rest (array u64 100)))
(struct-layout TextCall (p c-ptr) (q c-ptr) (dst c-ptr) (pad usize) (ps usize) (ps_top usize) (qs usize) (qs_top usize)
  (hs usize) (hs_top usize) (qst usize) (qst_top usize) (g usize) (g_top usize) (ng usize) (ng_top usize) (m usize)
  (m_top usize) (nb usize) (nb_top usize) (own (array u64 15)) (a (array c-ptr 16)) (y f32) (more (array f32 551)))
(struct-layout TextRun (model (ptr TextModel)) (op TextOp) (job TextCall))

;; Native integer-argument ABIs let these non-variadic kernels ignore trailing registers and stack words. Only the
;; required prefix is used for each list. Results of the batched kernels are ignored; quantizers have their own call.
;;; ---- native ----
(def ampk_text_call
   ((fn (c-fn ((a usize) (b usize) (c usize) (d usize) (e usize) (f usize) (g usize) (h usize) (i usize) (k usize) (l usize))
          -> void)) (list i64) (j (ptr TextCall))) -> void
  (let* ((p i64 (field-get TextCall p j)) (q i64 (field-get TextCall q j)) (k i64 0)
         (n i64 (field-get TextCall ng j)) (y i64 (+ (ptr-addr j) (offsetof TextCall y))))
    (while (> n 0)
      (let* ((m i64 (field-get TextCall m j)) (nb i64 (field-get TextCall nb j)) (qst i64 (field-get TextCall qst j))
             (ps i64 (field-get TextCall ps j)) (hs i64 (field-get TextCall hs j)) (rows i64 (field-get TextCall g j))
             (a i64 (+ (ptr-addr j) (offsetof TextCall a))) (b i64 q) (c i64 a) (d i64 m) (e i64 nb) (f i64 y) (g i64 m)
             (h i64 nb) (i i64 y))
        (cond
          ((= list 6) (set! b q))
          ((> list 4)
           (if (= list 7) (set! b ps))
           (set! c (field-at TextCall a j k))
           (set! d nb)
           (set! e (+ y (shl (* k rows) 2))))
          (t
           (let ((qs i64 (field-get TextCall qs j)))
             (if (= list 2) (progn (set! c (shl ps 3)) (set! d (shl qs 3)) (set! e n) (set! f a))
               (progn (set! b hs) (set! c ps) (set! d q) (set! e qst) (set! f qs) (set! g n) (set! h a) (set! i m))))))
        (call-fn-ptr fn p b c d e f g h i nb y)
        (if (< list 4) (return))
        (set! k (+ k 1))
        (if (or (< list 7) (>= k (field-get TextCall m j)))
          (let ((step i64 (field-get TextCall g j)))
            (set! k 0)
            (set! p (+ p (* step (field-get TextCall ps j))))
            (set! q (+ q (* step (field-get TextCall qs j))))
            (set! y (+ y (shl (* step (field-get TextCall m j)) 2)))
            (set! n (- n 1))))))
    (return)))

;; The common K-quant matmul path calls the exact eight-argument entry and advances one group at a time.
(def ampk_text_kmt_native
   ((f (c-fn ((p usize) (hs usize) (q usize) (qst usize) (a usize) (m usize) (nb usize) (y usize)) -> usize))
    (j (ptr TextCall))) -> void
  (let* ((p usize (field-get TextCall p j)) (q usize (field-get TextCall q j)) (n i64 (field-get TextCall ng j))
         (g i64 (field-get TextCall g j)) (hs usize (field-get TextCall hs j)) (qst usize (field-get TextCall qst j))
         (m usize (field-get TextCall m j)) (nb usize (field-get TextCall nb j))
         (a usize (+ (ptr-addr j) (offsetof TextCall a))) (y usize (+ (ptr-addr j) (offsetof TextCall y)))
         (dp usize (* g (field-get TextCall ps j))) (dq usize (* g (field-get TextCall qs j))) (dy usize (shl (* g m) 2)))
    (while (> n 0)
      (call-fn-ptr f p hs q qst a m nb y)
      (set! p (+ p dp)) (set! q (+ q dq)) (set! y (+ y dy)) (set! n (- n 1))))
  (return))

;; Wasm32 checks the type of an indirect call, so each list has its own.
;;; ---- wasm ----
(def ampk_text_rg
   ((f (c-fn ((p usize) (q usize) (ps usize) (qs usize) (n usize) (a usize) (m usize) (nb usize) (y usize)) -> void))
    (j (ptr TextCall))) -> void
  (call-fn-ptr f (field-get TextCall p j) (field-get TextCall q j) (bit-and (shl (field-get TextCall ps j) 3) 0xffffffff)
    (bit-and (shl (field-get TextCall qs j) 3) 0xffffffff) (field-get TextCall ng j) (bit-and (+ (ptr-addr j) (offsetof TextCall a)) 0xffffffff) (field-get TextCall m j)
    (field-get TextCall nb j) (bit-and (+ (ptr-addr j) (offsetof TextCall y)) 0xffffffff))
  (return))
(def ampk_text_k4
   ((f (c-fn ((p usize) (hs usize) (ps usize) (q usize) (qst usize) (qs usize) (ng usize)
             (a usize) (m usize) (nb usize) (y usize)) -> void)) (j (ptr TextCall))) -> void
  (call-fn-ptr f (field-get TextCall p j) (field-get TextCall hs j) (field-get TextCall ps j) (field-get TextCall q j)
    (field-get TextCall qst j) (field-get TextCall qs j) (field-get TextCall ng j)
    (bit-and (+ (ptr-addr j) (offsetof TextCall a)) 0xffffffff) (field-get TextCall m j)
    (field-get TextCall nb j) (bit-and (+ (ptr-addr j) (offsetof TextCall y)) 0xffffffff))
  (return))
(def ampk_text_kmt
   ((f (c-fn ((p usize) (hs usize) (q usize) (qst usize) (a usize) (m usize) (nb usize) (y usize)) -> usize))
    (j (ptr TextCall)) (y i64)) -> void
  (call-fn-ptr f (field-get TextCall p j) (field-get TextCall hs j) (field-get TextCall q j) (field-get TextCall qst j) (bit-and (+ (ptr-addr j) (offsetof TextCall a)) 0xffffffff)
    (field-get TextCall m j) (field-get TextCall nb j) (bit-and (+ (ptr-addr j) (+ (offsetof TextCall y) (shl y 2))) 0xffffffff))
  (return))
(def ampk_text_l1 ((f (c-fn ((p usize) (q usize) (a usize) (nb usize) (y usize)) -> usize)) (j (ptr TextCall)) (y i64))
    -> void
  (call-fn-ptr f (field-get TextCall p j) (field-get TextCall q j) (field-at TextCall a j 0) (field-get TextCall nb j) (bit-and (+ (ptr-addr j) (+ (offsetof TextCall y) (shl y 2))) 0xffffffff))
  (return))
(def ampk_text_mt
   ((f (c-fn ((p usize) (q usize) (a usize) (m usize) (nb usize) (y usize)) -> usize)) (j (ptr TextCall)) (y i64)) -> void
  (call-fn-ptr f (field-get TextCall p j) (field-get TextCall q j) (bit-and (+ (ptr-addr j) (offsetof TextCall a)) 0xffffffff) (field-get TextCall m j) (field-get TextCall nb j) (bit-and (+ (ptr-addr j) (+ (offsetof TextCall y) (shl y 2))) 0xffffffff))
  (return))
(def ampk_text_4r
   ((f (c-fn ((p usize) (ps usize) (a usize) (nb usize) (y usize)) -> void)) (j (ptr TextCall)) (y i64)) -> void
  (let ((k i64 0) (out i64 (+ (ptr-addr j) (+ (offsetof TextCall y) (shl y 2)))))
    (while (< k (field-get TextCall m j))
      (call-fn-ptr f (field-get TextCall p j) (field-get TextCall ps j) (field-at TextCall a j k)
        (field-get TextCall nb j) (bit-and out 0xffffffff))
      (set! out (+ out 16)) (set! k (+ k 1))))
  (return))

;;; ---- all ----
(def ampk_text_quant ((f (c-fn ((x usize) (n usize) (out usize)) -> usize)) (j (ptr TextCall))) -> i64
  (return (call-fn-ptr f (field-get TextCall p j) (field-get TextCall nb j) (field-get TextCall dst j))))

;; List 8: the g weight rows of the only group against each activation row. Row i of activation row k gives y[k * hs + i].
(def ampk_text_dots ((f (c-fn ((p usize) (a usize) (nb usize)) -> f32)) (j (ptr TextCall mut))) -> void
  (let ((i i64 0) (p i64 (field-get TextCall p j)) (y (ptr f32 mut) (ptr-field TextCall y j)))
    (while (< i (field-get TextCall g j))
      (let ((k i64 0) (o i64 i))
        (while (< k (field-get TextCall m j))
          (let ((v f32 (call-fn-ptr f p (field-at TextCall a j k) (field-get TextCall nb j)))) (put-f32! y o v))
          (set! o (+ o (field-get TextCall hs j)))
          (set! k (+ k 1))))
      (set! p (+ p (field-get TextCall ps j)))
      (set! i (+ i 1)))
    (return)))

;;; ---- frames ----
(extern-c text_job ((c (ptr TextRun mut)) (own (ptr TextCall mut)) (tid u32) (begin u32) (end u32)) -> i32 "ampk_text_job")

;;; ---- entries ----
(extern-c text_init ((c (ptr TextOp mut)) (cn i64) (m (ptr TextModel)) (mn i64) (rec (ptr u8)) (pos i64) (n i64)
                     (last i64)) -> i64 "ampk_tx_init")
(extern-c text_next ((c (ptr TextOp mut)) (cn i64)) -> i64 "ampk_tx_next")
(extern-c run_par
  ((m (ptr TextModel)) (total u32)
   (fn (c-fn ((c (ptr TextRun mut) :borrowed) (tid u32) (begin u32) (end u32)) -> i32)) (c (ptr TextRun mut)) (dyn i32))
  -> i32 "ampk_run_par")
(extern-c logit_rules ((m (ptr TextModel)) (total u32)) -> i32 "ampk_exec_logit_rules")
(extern-c kv_row ((src i64) (dst i64) (n i64) (fmt i64)) -> i64 "ampk_tx_kv_row")
(extern-c q8_row ((src (ptr void)) (dst i64) (nb i64)) -> i64 "ampk_tx_q8_row")

;; Run the record at rec, or the STEP program when rec is null, over n rows from pos on. Kernel number 34 stands for
;; LOGIT_RULES. The job of this thread is cleared once here and not in every operation.
(def ampk_exec_ops ((m (ptr TextModel)) (rec (ptr u8)) (pos u32) (n u32) (last i32)) -> i32
  (alloca-fixed c TextRun
    (field-put! TextRun model c m)
    (let ((rc i64 (text_init (ptr-field TextRun op c) (sizeof TextOp) m (sizeof TextModel) rec pos n last)))
      (while (= rc 0)
        (set! rc (text_next (ptr-field TextRun op c) (sizeof TextOp)))
        (cond
          ((= rc 16)
           (let ((total u32 (field-get TextOp total (ptr-field TextRun op c))))
             (if (= (sizeof TextTier) 8)
               (set! rc (if (= total 0) 0 (call-leaf text_worker c 0 0 total)))
               (let ((dyn i32 (field-get TextOp dyn (ptr-field TextRun op c))))
                 (set! rc (if (= dyn 2) (call-leaf text_worker c 0 0 total)
                            (run_par m total (leaf-addr text_worker) c dyn)))))))
          ((= rc 34) (set! rc (logit_rules m (bit-and (+ pos n) 0xffffffff))))
          (t (break))))
      (return rc))))
(def ampk_exec_step ((m (ptr TextModel)) (pos u32) (n u32) (last i32)) -> i32
  (return (call-leaf ampk_exec_ops m (null-ptr) pos n last)))

;; Store one KV head row in binary16 or Q8_0 (Section 5.7). Any other fmt is AMPK_ERR_UNSUPPORTED and stores nothing.
(def ampk_store_kv_row ((m (ptr TextModel)) (src usize) (dst usize) (n u32) (fmt u32)) -> i32
  (let ((rc i64 (kv_row src dst n fmt)))
    (if (!= rc 17) (return rc))
    (alloca-fixed a8 (array u64 36)
      (set! rc (call-fn-ptr (field-get TextTier quant_32 (ptr-cast (field-get TextModel tier m) (ptr TextTier))) src n a8))
      (if (= rc 0) (set! rc (q8_row (ptr-cast a8 (ptr void)) dst (shr n 5)))))
    (return rc)))

;; A pool thread owns its job, and the calling thread uses the job of the run.
;;; ---- frames, native ----
(def- text_worker ((c (ptr TextRun mut) :borrowed) (tid u32) (begin u32) (end u32)) -> i32
  (if (= tid 0) (return (text_job c (null-ptr) tid begin end)))
  (alloca-fixed j TextCall (return (text_job c j tid begin end))))
;;; ---- frames, wasm ----
(def- text_worker ((c (ptr TextRun mut) :borrowed) (tid u32) (begin u32) (end u32)) -> i32
  (return (text_job c (null-ptr) tid begin end)))
