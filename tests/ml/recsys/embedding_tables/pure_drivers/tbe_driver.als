;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_driver.als
;;; Runs the parallel CPU TBE operators of the runtime on random problems with pools of 1 to 16 threads and compares every output
;;; bit for bit with tbe_reference.als, then calls them with extreme and invalid arguments. m10_tbe_parallel_audit_test.aln links
;;; it with ext/ml/alien_ml_rt.c, whose static function rt_NAME is prod_NAME here, and gives it the layouts it uses (k_NAME).
;;;
;;;   driver ROUNDS [--concurrent]
;;;
;;; It prints an FNV-1a hash of every output, so that builds for different processors can be compared, and how often each path of
;;; the backward operator ran. With --concurrent, two sessions run at the same time afterwards.

(extern-leaf prod_alloc "prod_alloc_slot_ex" ((st i64) (dtype i32) (n i64) (zero i64) (h i64) (msg i64) (size i64)) -> i32)
(extern-leaf prod_free "prod_free_slot_idx" ((st i64) (slot i32)) -> void)
(extern-leaf prod_lookup "prod_lookup_handle" ((st i64) (h i64)) -> i64)
(extern-leaf prod_pool_init "prod_pool_init" ((pool i64)) -> void)
(extern-leaf prod_pool_destroy "prod_pool_destroy" ((pool i64)) -> void)
(extern-leaf prod_scratch_free "prod_tbe_scratch_free" ((st i64)) -> void)
(extern-leaf prod_drain "prod_host_pool_drain" ((st i64)) -> void)
(extern-leaf prod_forward "prod_op_tbe_fwd"
  ((st i64) (w i64) (ro i64) (ids i64) (bags i64) (psw i64) (nb i64) (nt i64) (nd i64) (mean i32) (h i64) (code i64) (msg i64)
   (size i64)) -> i64)
(extern-leaf prod_pack "prod_op_tbe_quant_pack"
  ((st i64) (w i64) (rows i64) (nd i64) (bits i32) (hq i64) (hp i64) (code i64) (msg i64) (size i64)) -> i64)
(extern-leaf prod_quant_forward "prod_op_tbe_quant_fwd"
  ((st i64) (q i64) (prm i64) (ro i64) (ids i64) (bags i64) (psw i64) (nb i64) (nt i64) (nd i64) (bits i32) (mean i32) (h i64)
   (code i64) (msg i64)
   (size i64)) -> i64)
;; The backward operator takes 19 integer arguments and Typed Alien-S passes 16, so the tensors, the shape and the outputs go
;; through arrays.
(extern-leaf prod_backward "tbe_backward"
  ((st i64) (tensors i64) (shape i64) (rates i64) (mean i32) (in_place i64) (out i64) (code i64) (msg i64) (size i64)) -> i64)

;; What all sessions count together, atomically: failures and the paths of the backward operator. The hash and the flag alone
;; belong to the main thread; alone is 1 while outputs go into the hash and sessions set the number of threads, which is until
;; two of them run at once. A record on the heap instead of statics keeps the IR verifier from following their addresses.
(struct-layout Totals (failures u64) (path_a u64) (path_b u64) (path_c u64) (hash u64) (alone u64))
(def- count_up ((s i64) (off i64)) -> void
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 (+ (call-leaf get s (offsetof Session totals)) off))
    (atomic-xadd-u64! p z 1)))

;; ---- Checks ----

;; Counts a failure unless ok, and reports it with the case and what the runtime said.
(def- check ((what (slice u8)) (s i64) (ok i64)) -> void
  (if (= ok 0)
    (let* ((p i64 (call-leaf zeros 1200)) (e i64 (call-leaf txt (+ p 6) what)))
      (call-leaf txt p (bytes "FAIL: "))
      (call-leaf st8 (call-leaf get s (offsetof Session code)) 63 0)
      (call-leaf st8 (call-leaf get s (offsetof Session msg)) 255 0)
      (set! e (call-leaf str (call-leaf txt e (bytes ": ")) (call-leaf get s (offsetof Session tag))))
      (set! e (call-leaf str (call-leaf txt e (bytes " | ")) (call-leaf get s (offsetof Session code))))
      (set! e (call-leaf str (call-leaf txt e (bytes " ")) (call-leaf get s (offsetof Session msg))))
      (call-leaf line 2 p e)
      (call-leaf c_free p)
      (call-leaf count_up s (offsetof Totals failures)))))

;; Adds n bytes to the hash.
(def- record ((s i64) (p i64) (n i64)) -> void
  (let ((i i64 0) (all i64 (call-leaf get s (offsetof Session totals))) (h i64 0))
    (if (= (call-leaf get all (offsetof Totals alone)) 0) (return))
    (set! h (call-leaf get all (offsetof Totals hash)))
    (while (< i n) (set! h (* (bit-xor h (call-leaf ld8 p i)) 0x100000001b3)) (set! i (+ i 1)))
    (call-leaf put all (offsetof Totals hash) h)))

;; Fills the texts and the output cells of session s with 0x5a before a call. Both texts start empty, so that an untouched one is.
(def- fresh ((s i64)) -> void
  (call-leaf c_memset (call-leaf get s (offsetof Session code)) 0x5a 64)
  (call-leaf st8 (call-leaf get s (offsetof Session code)) 0 0)
  (call-leaf c_memset (call-leaf get s (offsetof Session msg)) 0x5a 256)
  (call-leaf st8 (call-leaf get s (offsetof Session msg)) 0 0)
  (call-leaf c_memset (call-leaf get s (offsetof Session out)) 0x5a 24))
;; Position of the terminator among n bytes at p, or 0 for an empty or an endless text.
(def- text_end ((p i64) (n i64)) -> i64
  (let ((i i64 0)) (while (< i n) (if (= (call-leaf ld8 p i) 0) (return i)) (set! i (+ i 1))) (return 0)))
;; 1 when a call returned false and left a code and a message that both end.
(def- refused ((s i64) (rc i64)) -> i64
  (return (if (and (= (bit-and rc 255) 0) (> (call-leaf text_end (call-leaf get s (offsetof Session code)) 64) 0)
                   (> (call-leaf text_end (call-leaf get s (offsetof Session msg)) 256) 0)) 1 0)))
;; C bool of a call.
(def- true_ ((rc i64)) -> i64 (return (bit-and rc 255)))

;; ---- Tensors ----

;; Address of the slot number i, and what a slot holds.
(def- slot_at ((st i64) (i i64)) -> i64 (return (+ (+ st (call-leaf k_rtstate_slots)) (* i (call-leaf k_sizeof_rtslot)))))
(def- data ((slot i64)) -> i64 (return (call-leaf ld64 (+ slot (call-leaf k_rtslot_host_ptr)) 0)))
(def- numel ((slot i64)) -> i64 (return (call-leaf ld64 (+ slot (call-leaf k_rtslot_numel)) 0)))
;; Frees the tensor in a slot, if there is one.
(def- give_back ((s i64) (slot i64)) -> void
  (let ((st i64 (call-leaf get s (offsetof Session st))))
    (if (!= slot 0) (call-leaf prod_free st (udiv (- slot (call-leaf slot_at st 0)) (call-leaf k_sizeof_rtslot))))))
;; The slot of output i of the last call, or 0.
(def- output ((s i64) (i i64)) -> i64
  (return (call-leaf prod_lookup (call-leaf get s (offsetof Session st))
                                 (call-leaf ld64 (call-leaf get s (offsetof Session out)) i))))

;; A new zeroed tensor of n elements.
(def- tensor ((s i64) (dtype i64) (n i64)) -> i64
  (let* ((st i64 (call-leaf get s (offsetof Session st))) (cell_ i64 (call-leaf raw 8))
         (slot i64 (call-leaf prod_alloc st dtype n 1 cell_ (call-leaf get s (offsetof Session msg)) 256)))
    (call-leaf c_free cell_)
    (if (<= slot 0) (progn (call-leaf check (bytes "no slot for a tensor") s 0) (call-leaf c_exit 1)))
    (return (call-leaf slot_at st slot))))
;; Tensors with n floats from p, and with n ids from p in 64 or 32 bits.
(def- floats ((s i64) (p i64) (n i64)) -> i64
  (let ((slot i64 (call-leaf tensor s (call-leaf k_dt_f32) n)))
    (if (> n 0) (call-leaf c_memcpy (call-leaf data slot) p (* n 4)))
    (return slot)))
(def- ids_of ((s i64) (dtype i64) (p i64) (n i64)) -> i64
  (let ((slot i64 (call-leaf tensor s dtype n)) (i i64 0) (to i64 0))
    (set! to (call-leaf data slot))
    (while (< i n)
      (if (= dtype (call-leaf k_dt_i64)) (call-leaf st64 to i (call-leaf ld64 p i)) (call-leaf st32 to i (call-leaf ld64 p i)))
      (set! i (+ i 1)))
    (return slot)))
;; The offsets, ids and bags of a problem as three tensors at q.
(def- index_tensors ((s i64) (p i64) (q i64)) -> void
  (call-leaf st64 q 0 (call-leaf ids_of s (call-leaf get p (offsetof Problem ro_dt)) (call-leaf get p (offsetof Problem row_offs))
                                 (+ (call-leaf get p (offsetof Problem nt)) 1)))
  (call-leaf st64 q 1 (call-leaf ids_of s (call-leaf get p (offsetof Problem ids_dt)) (call-leaf get p (offsetof Problem ids))
                                 (call-leaf get p (offsetof Problem n))))
  (call-leaf st64 q 2 (call-leaf ids_of s (call-leaf get p (offsetof Problem bags_dt)) (call-leaf get p (offsetof Problem bag_offs))
                                 (+ (* (call-leaf get p (offsetof Problem nt)) (call-leaf get p (offsetof Problem nb))) 1))))
;; Frees the n tensors at q, and q.
(def- give_back_all ((s i64) (q i64) (n i64)) -> void
  (let ((i i64 0))
    (while (< i n) (call-leaf give_back s (call-leaf ld64 q i)) (set! i (+ i 1)))
    (call-leaf c_free q)))
;; The per-sample weights of a problem as a tensor, or 0 when the case has none.
(def- sample_weights ((s i64) (p i64) (weighted i64)) -> i64
  (if (= weighted 0) (return 0))
  (return (call-leaf floats s (call-leaf get p (offsetof Problem psw)) (call-leaf get p (offsetof Problem n)))))

;; ---- Operators against their references ----

;; Compares output 0 of a forward operator, which must be there with one float for each bag and column, with the reference on w.
(def- check_forward ((s i64) (p i64) (w i64) (weighted i64) (mean i64)) -> void
  (let* ((n i64 (* (* (call-leaf get p (offsetof Problem nb)) (call-leaf get p (offsetof Problem nt)))
                   (call-leaf get p (offsetof Problem nd))))
         (o i64 (call-leaf output s 0)) (ref i64 0))
    (if (= o 0) (progn (call-leaf check (bytes "forward output is missing") s 0) (return)))
    (set! ref (call-leaf zeros (+ (* n 4) 1)))
    (call-leaf ref_forward p w (if (= weighted 1) (call-leaf get p (offsetof Problem psw)) 0) mean ref)
    (if (!= (call-leaf numel o) n) (call-leaf check (bytes "forward output has another size") s 0)
      (progn
        (call-leaf check (bytes "forward output != reference") s (call-leaf same ref (call-leaf data o) (* n 4)))
        (call-leaf record s (call-leaf data o) (* n 4))))
    (call-leaf c_free ref)
    (call-leaf give_back s o)))

;; The forward operator on a problem.
(def- run_forward ((s i64) (p i64) (weighted i64) (mean i64)) -> void
  (let* ((nd i64 (call-leaf get p (offsetof Problem nd))) (q i64 (call-leaf zeros 40)) (rc i64 0))
    (call-leaf index_tensors s p q)
    (call-leaf st64 q 3 (call-leaf floats s (call-leaf get p (offsetof Problem weights))
                                          (* (call-leaf get p (offsetof Problem rows)) nd)))
    (call-leaf st64 q 4 (call-leaf sample_weights s p weighted))
    (call-leaf fresh s)
    (set! rc (call-leaf prod_forward (call-leaf get s (offsetof Session st)) (call-leaf ld64 q 3) (call-leaf ld64 q 0)
                                     (call-leaf ld64 q 1) (call-leaf ld64 q 2)
                        (call-leaf ld64 q 4) (call-leaf get p (offsetof Problem nb)) (call-leaf get p (offsetof Problem nt)) nd mean
                        (call-leaf get s (offsetof Session out)) (call-leaf get s (offsetof Session code))
                          (call-leaf get s (offsetof Session msg)) 256))
    (if (= (call-leaf true_ rc) 1) (call-leaf check_forward s p (call-leaf get p (offsetof Problem weights)) weighted mean)
      (call-leaf check (bytes "TBE_FWD failed") s 0))
    (call-leaf give_back_all s q 5)))

;; Counts the path that the backward operator takes: A splits the tables between threads, B the rows, and C is serial. serial is 1
;; when the weights alias a tensor that changes in place.
(def- count_path ((s i64) (p i64) (serial i64)) -> void
  (let* ((nb i64 (call-leaf get p (offsetof Problem nb))) (nt i64 (call-leaf get p (offsetof Problem nt)))
         (ids i64 (- (call-leaf bag_start p nt 0) (call-leaf bag_start p 0 0)))
           (pool i64 (+ (call-leaf get s (offsetof Session st)) (call-leaf k_rtstate_pool)))
         (threads i64 1) (full i64 0) (most i64 0) (i i64 0) (n i64 0))
    (if (!= (call-leaf ld8 (+ pool (call-leaf k_rtpool_initialized)) 0) 0)
        (set! threads (call-leaf lds32 (+ pool (call-leaf k_rtpool_nthreads)) 0)))
    (if (or (= serial 1) (< (* ids (call-leaf get p (offsetof Problem nd))) 8192) (< ids 64)) (set! threads 1))
    (if (> threads ids) (set! threads ids))
    (while (< i nt)
      (set! n (- (call-leaf bag_start p (+ i 1) 0) (call-leaf bag_start p i 0)))
      (if (> n 0) (set! full (+ full 1)))
      (if (> n most) (set! most n))
      (set! i (+ i 1)))
    (cond
      ((or (<= threads 1) (<= nb 0)) (call-leaf count_up s (offsetof Totals path_c)))
      ((and (>= full 2) (or (>= full threads) (<= most (udiv ids 2)))) (call-leaf count_up s (offsetof Totals path_a)))
      ((>= (call-leaf get p (offsetof Problem rows)) 2) (call-leaf count_up s (offsetof Totals path_b)))
      (t (call-leaf count_up s (offsetof Totals path_c))))))

;; A copy of the have floats at p with room for n, where random floats, or their magnitudes for abs 1, follow.
(def- extended ((s i64) (p i64) (have i64) (n i64) (abs i64)) -> i64
  (let ((c i64 (call-leaf zeros (+ (* n 4) 1))) (i i64 have))
    (call-leaf c_memcpy c p (* have 4))
    (while (< i n)
      (if (= abs 1) (call-leaf stf c i (f32-abs (call-leaf real s))) (call-leaf stf c i (call-leaf real s)))
      (set! i (+ i 1)))
    (return c)))
;; An exact copy of n bytes.
(def- copy ((p i64) (n i64)) -> i64
  (let ((c i64 (call-leaf zeros (+ n 1)))) (call-leaf c_memcpy c p n) (return c)))

;; Compares the weights and row sums of a finished backward pass with the reference, and for in_place 0 also that the inputs, which
;; were w0 and a0, did not change.
(def- check_backward ((s i64) (q i64) (in_place i64) (w0 i64) (a0 i64) (w i64) (a i64) (wn i64) (an i64) (active i64)) -> void
  (let ((ow i64 (call-leaf ld64 q 0)) (oa i64 (call-leaf ld64 q 1)))
    (call-leaf check (bytes "TBE_BWD active rows != reference") s
                     (if (= (call-leaf ld64 (call-leaf get s (offsetof Session out)) 2) active) 1 0))
    (if (= in_place 0)
      (progn
        (call-leaf check (bytes "out-of-place TBE_BWD changed its inputs") s
                         (if (and (= (call-leaf same w0 (call-leaf data ow) (* wn 4)) 1)
                                  (= (call-leaf same a0 (call-leaf data oa) (* an 4)) 1)) 1 0))
        (set! ow (call-leaf output s 0))
        (set! oa (call-leaf output s 1))))
    (if (or (= ow 0) (= oa 0)) (progn (call-leaf check (bytes "TBE_BWD output is missing") s 0) (return)))
    (if (or (!= (call-leaf numel ow) wn) (!= (call-leaf numel oa) an))
      (progn (call-leaf check (bytes "TBE_BWD output has another size") s 0) (return)))
    (call-leaf check (bytes "TBE_BWD weights != reference") s (call-leaf same w (call-leaf data ow) (* wn 4)))
    (call-leaf check (bytes "TBE_BWD row_acc != reference") s (call-leaf same a (call-leaf data oa) (* an 4)))
    (call-leaf record s (call-leaf data ow) (* wn 4))
    (call-leaf record s (call-leaf data oa) (* an 4))
    (if (= in_place 0) (progn (call-leaf give_back s ow) (call-leaf give_back s oa)))))

;; The backward operator on a problem. The per-sample weights are the weight tensor for alias 1 and the row sums for alias 2, which
;; then hold at least one float for each id.
(def- run_backward ((s i64) (p i64) (weighted i64) (mean i64) (in_place i64) (alias i64) (wd f32)) -> void
  (let* ((nd i64 (call-leaf get p (offsetof Problem nd))) (rows i64 (call-leaf get p (offsetof Problem rows)))
         (ids i64 (call-leaf get p (offsetof Problem n)))
         (wn i64 (* rows nd)) (an i64 rows) (lr f32 0.05) (eps f32 0.000001) (psw i64 0) (active i64 0) (rc i64 0)
         (q i64 (call-leaf zeros 56)) (shape i64 (call-leaf raw 24)) (rates i64 (call-leaf raw 24)) (w0 i64 0) (a0 i64 0) (w i64 0)
           (a i64 0))
    (if (and (= alias 1) (< wn ids)) (set! wn ids))
    (if (and (= alias 2) (< an ids)) (set! an ids))
    (set! w0 (call-leaf extended s (call-leaf get p (offsetof Problem weights)) (* rows nd) wn 0))
    (set! a0 (call-leaf extended s (call-leaf get p (offsetof Problem row_acc)) rows an 1))
    (set! w (call-leaf copy w0 (* wn 4)))
    (set! a (call-leaf copy a0 (* an 4)))
    ;; Tensors in the order of the operator: weights, row sums, gradients, offsets, ids, bags and per-sample weights.
    (call-leaf st64 q 0 (call-leaf floats s w0 wn))
    (call-leaf st64 q 1 (call-leaf floats s a0 an))
    (call-leaf st64 q 2 (call-leaf floats s (call-leaf get p (offsetof Problem dout))
                                   (* (* (call-leaf get p (offsetof Problem nb)) (call-leaf get p (offsetof Problem nt))) nd)))
    (call-leaf index_tensors s p (+ q 24))
    (if (= weighted 1) (set! psw (call-leaf get p (offsetof Problem psw))))
    (if (= alias 1) (set! psw w0))
    (if (= alias 2) (set! psw a0))
    (if (= alias 0) (call-leaf st64 q 6 (call-leaf sample_weights s p weighted))
        (call-leaf st64 q 6 (call-leaf ld64 q (- alias 1))))
    (set! active (call-leaf ref_backward p psw mean lr eps wd w a))
    (call-leaf count_path s p (if (and (= in_place 1) (!= alias 0)) 1 0))
    (call-leaf st64 shape 0 (call-leaf get p (offsetof Problem nb)))
    (call-leaf st64 shape 1 (call-leaf get p (offsetof Problem nt)))
    (call-leaf st64 shape 2 nd)
    (call-leaf std rates 0 (f32->f64 lr))
    (call-leaf std rates 1 (f32->f64 eps))
    (call-leaf std rates 2 (f32->f64 wd))
    (call-leaf fresh s)
    (set! rc (call-leaf prod_backward (call-leaf get s (offsetof Session st)) q shape rates mean in_place
                                      (call-leaf get s (offsetof Session out))
                        (call-leaf get s (offsetof Session code)) (call-leaf get s (offsetof Session msg)) 256))
    (if (= (call-leaf true_ rc) 1) (call-leaf check_backward s q in_place w0 a0 w a wn an active)
      (call-leaf check (bytes "TBE_BWD failed") s 0))
    (call-leaf c_free w0) (call-leaf c_free a0) (call-leaf c_free w) (call-leaf c_free a) (call-leaf c_free shape)
      (call-leaf c_free rates)
    (call-leaf give_back_all s q (if (= alias 0) 7 6))))

;; Packs the weights of a problem into codes of 8 or 4 bits and runs the quantized forward operator on them. With extreme, every
;; other row spans -3e38 to 3e38.
(def- run_quantized ((s i64) (p i64) (bits i64) (weighted i64) (mean i64) (extreme i64)) -> void
  (let* ((nd i64 (call-leaf get p (offsetof Problem nd)))
         (rows i64 (call-leaf get p (offsetof Problem rows)))
         (st i64 (call-leaf get s (offsetof Session st)))
         (qn i64 (* rows (call-leaf code_bytes nd bits)))
         (w i64 (call-leaf copy (call-leaf get p (offsetof Problem weights)) (* (* rows nd) 4)))
         (q i64 (call-leaf zeros 56))
         (codes i64 (call-leaf zeros (+ qn 1)))
         (prm i64 (call-leaf zeros (+ (* rows 8) 1)))
         (r i64 0)
         (rc i64 0)
         (hq i64 0)
         (hp i64 0))
    (while (and (= extreme 1) (< r rows))
      (call-leaf stf w (* r nd) -3.0e38)
      (if (> nd 1) (call-leaf stf w (- (* (+ r 1) nd) 1) 3.0e38))
      (set! r (+ r 2)))
    (call-leaf st64 q 0 (call-leaf floats s w (* rows nd)))
    (call-leaf ref_pack w rows nd bits codes prm)
    (call-leaf fresh s)
    (set! rc (call-leaf prod_pack st (call-leaf ld64 q 0) rows nd bits (call-leaf get s (offsetof Session out))
                                  (+ (call-leaf get s (offsetof Session out)) 8)
                        (call-leaf get s (offsetof Session code)) (call-leaf get s (offsetof Session msg)) 256))
    (if (= (call-leaf true_ rc) 1) (progn (set! hq (call-leaf output s 0)) (set! hp (call-leaf output s 1))))
    (call-leaf st64 q 1 hq)
    (call-leaf st64 q 2 hp)
    (cond
      ((or (= hq 0) (= hp 0))
       (call-leaf check (bytes "TBE_QUANT_PACK failed") s 0))
      ((or (!= (call-leaf numel hq) qn) (!= (call-leaf numel hp) (* rows 2)))
       (call-leaf check (bytes "QUANT_PACK outputs have another size") s 0))
      (t
       (progn
         (call-leaf check (bytes "QUANT_PACK codes != reference") s (call-leaf same codes (call-leaf data hq) qn))
         (call-leaf check (bytes "QUANT_PACK params != reference") s (call-leaf same prm (call-leaf data hp) (* rows 8)))
         (call-leaf record s (call-leaf data hq) qn)
         (call-leaf record s (call-leaf data hp) (* rows 8))
         (call-leaf index_tensors s p (+ q 24))
         (call-leaf st64 q 6 (call-leaf sample_weights s p weighted))
         (call-leaf fresh s)
         (set! rc (call-leaf prod_quant_forward st hq hp (call-leaf ld64 q 3) (call-leaf ld64 q 4) (call-leaf ld64 q 5)
                                                (call-leaf ld64 q 6)
                             (call-leaf get p (offsetof Problem nb)) (call-leaf get p (offsetof Problem nt)) nd bits mean
                               (call-leaf get s (offsetof Session out))
                             (call-leaf get s (offsetof Session code)) (call-leaf get s (offsetof Session msg)) 256))
         (if (= (call-leaf true_ rc) 0) (call-leaf check (bytes "TBE_QUANT_FWD failed") s 0)
           (let ((rebuilt i64 (call-leaf ref_unpack codes prm rows nd bits)))
             (call-leaf check_forward s p rebuilt weighted mean)
             (call-leaf c_free rebuilt))))))
    (call-leaf c_free w)
    (call-leaf c_free codes)
    (call-leaf c_free prm)
    (call-leaf give_back_all s q 7)))
