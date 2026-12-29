;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_problem.als
;;; Random embedding-table problems for the parallel TBE audit: sessions, their random numbers, and the tables with their bags in
;;; CSR form. m10_tbe_parallel_audit_test.aln joins base.als, tbe_problem.als, tbe_reference.als and tbe_driver.als to one
;;; module. Everything belongs to a session, so that two of them can run in two threads. Arrays have exactly their size, and
;;; start as zeros: MemorySanitizer, which sees no store of an Alien leaf, would call them uninitialized otherwise.

;; One session: the runtime's state, the state of the random numbers, the runtime's error code (64 bytes) and message (256), two
;; output handles followed by the number of active rows, the description of the current case with its end, and the Totals.
(struct-layout Session (st u64) (rng u64) (code u64) (msg u64) (out u64) (tag u64) (tag_end u64) (totals u64))

;; B bags for each of T tables of D columns, and rows rows in all. Table t owns the rows from row_offs[t] on, and bag b of it the
;; ids from bag_offs[t * B + b] on; ids count from the first row of their table. psw has a weight for each of the n ids, and
;; dout the gradient of each output. The last three words are the dtypes of the offsets, the ids and the bags.
(struct-layout Problem (nb u64) (nt u64) (nd u64) (rows u64) (n u64) (row_offs u64) (bag_offs u64) (ids u64) (weights u64)
               (row_acc u64)
  (psw u64) (dout u64) (ro_dt u64) (ids_dt u64) (bags_dt u64))

;; The word at offset off of a record.
(def- get ((p i64) (off i64)) -> i64 (return (call-leaf ld64 (+ p off) 0)))
(def- put ((p i64) (off i64) (v i64)) -> void (call-leaf st64 (+ p off) 0 v))

;; Next xorshift64 word of session s.
(def- rnd ((s i64)) -> i64
  (let ((x i64 (call-leaf get s (offsetof Session rng))))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (call-leaf put s (offsetof Session rng) x)
    (return x)))
;; A number from lo to hi, a coin, and the choice between two dtypes.
(def- between ((s i64) (lo i64) (hi i64)) -> i64 (return (+ lo (urem (call-leaf rnd s) (+ (- hi lo) 1)))))
(def- coin ((s i64)) -> i64 (return (bit-and (call-leaf rnd s) 1)))
(def- index_dtype ((s i64)) -> i64
  (if (= (call-leaf coin s) 1) (return (call-leaf k_dt_i64)))
  (return (call-leaf k_dt_i32)))

;; A float from -1 to 1; one in 64 each is huge, tiny, 0 and -0.
(def- real ((s i64)) -> f32
  (let* ((r i64 (call-leaf rnd s)) (kind i64 (bit-and r 63))
         (v f32 (f32- (f32* (f64->f32 (f64/ (i64->f64 (shr r 11)) 9007199254740992.0)) 2.0) 1.0)))
    (if (= kind 0) (return (f32* v 1.0e30)))
    (if (= kind 1) (return (f32* v 1.0e-30)))
    (if (= kind 2) (return 0.0))
    (if (= kind 3) (return (bits->f32 0x80000000)))
    (return v)))
;; n such floats in a new array.
(def- reals ((s i64) (n i64)) -> i64
  (let ((p i64 (call-leaf zeros (+ (* n 4) (if (= n 0) 1 0)))) (i i64 0))
    (while (< i n) (call-leaf stf p i (call-leaf real s)) (set! i (+ i 1)))
    (return p)))

;; Draws the ids of one bag of a table of rows rows: up to most of them, and only row 0 when skew is 2. Skew 1 leaves at most one
;; id in the bags of all tables but the first. Returns the position after the last id, which starts at k.
(def- draw_bag ((s i64) (ids i64) (k i64) (rows i64) (most i64) (skew i64) (table i64)) -> i64
  (let ((n i64 0) (j i64 0) (id i64 0))
    (if (> rows 0) (set! n (call-leaf between s 0 most)))
    (if (and (= skew 1) (!= table 0) (> n 1)) (set! n 1))
    (while (< j n)
      (set! id 0)
      (if (!= skew 2) (set! id (call-leaf between s 0 (- rows 1))))
      (if (= (bit-and (call-leaf rnd s) 3) 0) (if (> j 0) (set! id (call-leaf ld64 ids (- k 1)))))
      (call-leaf st64 ids k id)
      (set! k (+ k 1))
      (set! j (+ j 1)))
    (return k)))

;; A problem with nb bags in each of nt tables of nd columns and at most most_rows rows, and at most most ids in a bag. The first
;; bag starts at off0; what stands before it and after the last bag must never be read.
(def- problem_new ((s i64) (nb i64) (nt i64) (nd i64) (most_rows i64) (most i64) (skew i64) (off0 i64)) -> i64
  (let ((p i64 (call-leaf zeros (sizeof Problem))) (ro i64 (call-leaf zeros (* (+ nt 1) 8)))
        (bo i64 (call-leaf zeros (* (+ (* nt nb) 1) 8)))
        (ids i64 (call-leaf zeros (* (+ off0 (+ (* (* nt nb) most) 2)) 8))) (k i64 off0) (i i64 0) (b i64 0) (n i64 0) (rows i64 0))
    (while (< i nt)
      (call-leaf st64 ro (+ i 1) (+ (call-leaf ld64 ro i) (call-leaf between s (if (= skew 2) 1 0) most_rows)))
      (set! i (+ i 1)))
    (set! rows (call-leaf ld64 ro nt))
    (set! i 0)
    (while (< i off0) (call-leaf st64 ids i -999) (set! i (+ i 1)))
    (call-leaf st64 bo 0 off0)
    (set! i 0)
    (while (< i nt)
      (set! b 0)
      (while (< b nb)
        (set! k (call-leaf draw_bag s ids k (- (call-leaf ld64 ro (+ i 1)) (call-leaf ld64 ro i)) most skew i))
        (call-leaf st64 bo (+ (+ (* i nb) b) 1) k)
        (set! b (+ b 1)))
      (set! i (+ i 1)))
    (set! n (+ k (urem (call-leaf rnd s) 3)))
    (while (< k n) (call-leaf st64 ids k -7) (set! k (+ k 1)))
    (call-leaf put p (offsetof Problem nb) nb)
    (call-leaf put p (offsetof Problem nt) nt)
    (call-leaf put p (offsetof Problem nd) nd)
    (call-leaf put p (offsetof Problem rows) rows)
    (call-leaf put p (offsetof Problem n) n)
    (call-leaf put p (offsetof Problem row_offs) ro)
    (call-leaf put p (offsetof Problem bag_offs) bo)
    (call-leaf put p (offsetof Problem ids) ids)
    (call-leaf put p (offsetof Problem weights) (call-leaf reals s (* rows nd)))
    (let ((acc i64 (call-leaf zeros (+ (* rows 4) (if (= rows 0) 1 0)))))
      (set! i 0)
      (while (< i rows)
        (if (= (call-leaf coin s) 1) (call-leaf stf acc i 0.0) (call-leaf stf acc i (f32-abs (call-leaf real s))))
        (set! i (+ i 1)))
      (call-leaf put p (offsetof Problem row_acc) acc))
    (call-leaf put p (offsetof Problem psw) (call-leaf reals s n))
    (call-leaf put p (offsetof Problem dout) (call-leaf reals s (* (* nb nt) nd)))
    (call-leaf put p (offsetof Problem ro_dt) (call-leaf index_dtype s))
    (call-leaf put p (offsetof Problem ids_dt) (call-leaf index_dtype s))
    (call-leaf put p (offsetof Problem bags_dt) (call-leaf index_dtype s))
    (return p)))

;; Frees a problem and its arrays.
(def- problem_free ((p i64)) -> void
  (call-leaf c_free (call-leaf get p (offsetof Problem row_offs)))
  (call-leaf c_free (call-leaf get p (offsetof Problem bag_offs)))
  (call-leaf c_free (call-leaf get p (offsetof Problem ids)))
  (call-leaf c_free (call-leaf get p (offsetof Problem weights)))
  (call-leaf c_free (call-leaf get p (offsetof Problem row_acc)))
  (call-leaf c_free (call-leaf get p (offsetof Problem psw)))
  (call-leaf c_free (call-leaf get p (offsetof Problem dout)))
  (call-leaf c_free p))
