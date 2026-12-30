;;; Runs the text STEP operators: starts workers, and makes the kernel calls that ampk_ops_text_s.als asks for. No leaf here
;;; owns a frame that others read. ampk_text_call_s.als holds those frames, the records and the calls themselves, because
;;; the compiler takes an address for a typed function only as an argument of another module's leaf.

;;; ---- all ----
(extern-c tx_start ((j (ptr TextCall mut)) (jn i64) (tid i64) (begin i64) (end i64)) -> i64 "ampk_tx_start")
(extern-c tx_work ((c (ptr u64)) (cn i64) (j (ptr TextCall mut)) (jn i64) (y i64)) -> i64 "ampk_tx_work")
(extern-c call_dots ((f (ptr u8)) (j (ptr TextCall mut))) -> void "ampk_text_dots")
(extern-c call_quant ((f (ptr u8)) (j (ptr TextCall))) -> i64 "ampk_text_quant")
(def- u64_ptr ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))

;; The kernel in a slot of the model's tier, as an address. A Wasm32 module has no pool, and one word of it is 4 bytes.
(struct-layout TextWord (w c-ptr))
(struct-layout TextSlots (slots (array c-ptr 22)))
(def- kernel ((tier (ptr TextSlots)) (slot i64)) -> (values (ptr u8) i64)
  (return (values (field-at TextSlots slots tier slot) 0)))

;; Pool task: advance job j over items begin to end, and run each kernel it asks for. A null j stands for the job of the
;; run, which belongs to the thread that started the operation.
(def ampk_text_job ((c (ptr TextRun mut)) (own (ptr TextCall mut)) (tid u32) (begin u32) (end u32)) -> i32
  (let* ((j (ptr TextCall mut) (if (or (= (sizeof TextWord) 4) (ptr-null? own)) (ptr-field TextRun job c) own)) (rc i64 0)
         (m (ptr TextModel) (field-get TextRun model c)))
    ;; A pool thread first records how deep the kernels under its job can reach: at most 8,192 bytes with this unit and the
    ;; call, which native_bounds.aln checks for the I8MM tier (matmulProbeSp in MlMobilePlanProofs.lean).
    (if (and (= (sizeof TextWord) 8) (> tid 0))
      (let ((pool i64 (field-get TextModel pool m)) (sp i64 (ptr-addr j))
            (record (c-fn ((pool usize) (tid u32) (sp usize)) -> void) (field-get TextModel record_sp m)))
        (if (and (!= pool 0) (not (ptr-null? record))) (call-fn-ptr record pool tid (if (u> sp 8192) (- sp 8192) 0)))))
    (set! rc (if (= (sizeof TextWord) 4) (tx_start j (sizeof TextCall) 0 0 end)
               (tx_start j (sizeof TextCall) tid begin end)))
    (let-mv ((op (ptr u64)) (_op i64)) (call-leaf u64_ptr (+ (ptr-addr c) (offsetof TextRun op)))
      (while (= rc 0)
        (set! rc (tx_work op (sizeof TextOp) j (sizeof TextCall) (+ (ptr-addr j) (offsetof TextCall y))))
        (if (<= rc 16) (break))
        (let ((list i64 (bit-and rc 15)))
          (let-mv ((f (ptr u8)) (_f i64)) (call-leaf kernel (ptr-cast (field-get TextModel tier m) (ptr TextSlots)) (shr rc 4))
            (cond ((= list 1) (set! rc (call_quant f j)))
                  ((= list 8) (call_dots f j) (set! rc 0))
                  (t (call-leaf text_call f list j) (set! rc 0)))))))
    (return rc)))

;;; ---- native ----
;; Run fn over total items: in the pool when the model has one with several threads and a runner for it, else here. dyn 1
;; asks for balanced shares, which a pool need not offer. The text dispatcher handles its own explicit serial mode.
;; The runner gets (pool, total,
;; fn, ctx), and fn gets (ctx, 0, 0, total).
(def ampk_run_par
   ((m (ptr TextModel)) (total u32) (fn (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32)) (ctx usize) (dyn i32)) -> i32
  (if (= total 0) (return 0))
  (let ((f (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32) fn) (a usize ctx) (b i64 0) (c usize 0) (d usize total))
    (if (and (> total 1) (> (field-get TextModel eff_threads m) 1) (!= (field-get TextModel pool m) 0))
      (let ((run (c-fn ((a usize) (b u32) (c usize) (d usize)) -> i32) (field-get TextModel par_run_dyn m)))
        (if (or (= dyn 0) (ptr-null? run)) (set! run (field-get TextModel par_run m)))
        (if (not (ptr-null? run))
          (progn (set! f run) (set! a (field-get TextModel pool m)) (set! b total) (set! c (ptr-addr fn)) (set! d ctx)))))
    (return (call-fn-ptr f a b c d))))

(extern-c call_list ((f (ptr u8)) (list i64) (j (ptr TextCall))) -> void "ampk_text_call")
(extern-c call_kmt ((f (ptr u8)) (j (ptr TextCall))) -> void "ampk_text_kmt_native")
(def- text_call ((f (ptr u8)) (list i64) (j (ptr TextCall mut))) -> void
  (if (= list 4) (call_kmt f j) (call_list f list j))
  (return))

;;; ---- wasm ----
;; Wasm32 has no worker pool. Zero work does not invoke the callback.
(def ampk_run_par
   ((_m (ptr TextModel)) (total u32) (fn (c-fn ((ctx usize) (tid u32) (begin u32) (end u32)) -> i32)) (ctx usize) (_dyn i32)) -> i32
  (if (= total 0) (return 0))
  (return (call-fn-ptr fn ctx 0 0 total)))

(extern-c call_rg ((f (ptr u8)) (j (ptr TextCall))) -> void "ampk_text_rg")
(extern-c call_k4 ((f (ptr u8)) (j (ptr TextCall))) -> void "ampk_text_k4")
(extern-c call_kmt ((f (ptr u8)) (j (ptr TextCall)) (y i64)) -> void "ampk_text_kmt")
(extern-c call_l1 ((f (ptr u8)) (j (ptr TextCall)) (y i64)) -> void "ampk_text_l1")
(extern-c call_mt ((f (ptr u8)) (j (ptr TextCall)) (y i64)) -> void "ampk_text_mt")
(extern-c call_4r ((f (ptr u8)) (j (ptr TextCall)) (y i64)) -> void "ampk_text_4r")
;; Lists 4 to 7 consume one group of g weight rows per iteration.
(def- text_call ((f (ptr u8)) (list i64) (j (ptr TextCall mut))) -> void
  (if (= list 2) (progn (call_rg f j) (return)))
  (if (= list 3) (progn (call_k4 f j) (return)))
  (let* ((y i64 0) (n i64 (field-get TextCall ng j)) (g i64 (field-get TextCall g j)) (m i64 (field-get TextCall m j)))
    (while (> n 0)
      (cond
        ((= list 4) (call_kmt f j y)) ((= list 5) (call_l1 f j y)) ((= list 6) (call_mt f j y))
        (t (call_4r f j y)))
      (field-put! TextCall p j (bit-and (+ (field-get TextCall p j) (* g (field-get TextCall ps j))) 0xffffffff))
      (field-put! TextCall q j (bit-and (+ (field-get TextCall q j) (* g (field-get TextCall qs j))) 0xffffffff))
      (set! y (+ y (* g m)))
      (set! n (- n 1)))
    (return)))
