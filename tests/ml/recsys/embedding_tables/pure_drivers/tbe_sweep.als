;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_sweep.als
;;; Last part of the TBE audit driver: extreme and invalid arguments, the random sweep of one session, and the entry point.

;; ---- Extreme and invalid arguments ----

;; Three words, and three doubles, as row i of the table at p.
(def- row3 ((p i64) (i i64) (x i64) (y i64) (z i64)) -> void
  (call-leaf st64 p (* i 3) x) (call-leaf st64 p (+ (* i 3) 1) y) (call-leaf st64 p (+ (* i 3) 2) z))
(def- rates3 ((p i64) (i i64) (x f64) (y f64) (z f64)) -> void
  (call-leaf std p (* i 3) x) (call-leaf std p (+ (* i 3) 1) y) (call-leaf std p (+ (* i 3) 2) z))

;; Eleven shapes (bags, tables, columns) that no operator may accept, in a new table.
(def- bad_shapes () -> i64
  (let ((p i64 (call-leaf raw 264)) (max i64 0x7fffffffffffffff) (min i64 0x8000000000000000))
    (call-leaf row3 p 0 max 1 4)
    (call-leaf row3 p 1 1 max 4)
    (call-leaf row3 p 2 1 1 max)
    (call-leaf row3 p 3 -1 1 4)
    (call-leaf row3 p 4 1 -1 4)
    (call-leaf row3 p 5 1 1 -1)
    (call-leaf row3 p 6 (udiv max 2) 3 4)
    (call-leaf row3 p 7 3 (udiv max 2) 4)
    (call-leaf row3 p 8 1 1 (+ (udiv max 3) 1))
    (call-leaf row3 p 9 min 1 4)
    (call-leaf row3 p 10 1 min 4)
    (return p)))
;; Ten learning rates, epsilons and weight decays that the backward operator may not accept, and row 10, which it does.
(def- bad_rates () -> i64
  (let ((p i64 (call-leaf raw 264)) (nan f64 (bits->f64 0x7ff8000000000000)) (inf f64 (bits->f64 0x7ff0000000000000)))
    (call-leaf rates3 p 0 nan 1.0e-8 0.0)
    (call-leaf rates3 p 1 -1.0 1.0e-8 0.0)
    (call-leaf rates3 p 2 inf 1.0e-8 0.0)
    (call-leaf rates3 p 3 0.1 0.0 0.0)
    (call-leaf rates3 p 4 0.1 -1.0 0.0)
    (call-leaf rates3 p 5 0.1 nan 0.0)
    (call-leaf rates3 p 6 0.1 inf 0.0)
    (call-leaf rates3 p 7 0.1 1.0e-8 -1.0)
    (call-leaf rates3 p 8 0.1 1.0e-8 nan)
    (call-leaf rates3 p 9 0.1 1.0e-8 inf)
    (call-leaf rates3 p 10 0.1 1.0e-8 0.0)
    (return p)))

;; Tensors of the small problem at q: three rows of four zeros, their row sums, one gradient, offsets 0 3, ids 1 2, bags 0 2 and
;; two weights of 1. Behind them, ids 1 3, bags 0 3, bags 2 1 2 and offsets 1 3, which do not fit it.
(def- small_tensors ((s i64) (q i64)) -> void
  (let ((v i64 (call-leaf zeros 48)) (i64s i64 (call-leaf k_dt_i64)) (i32s i64 (call-leaf k_dt_i32)))
    (call-leaf st64 q 0 (call-leaf floats s v 12))
    (call-leaf st64 q 1 (call-leaf floats s v 3))
    (call-leaf st64 q 2 (call-leaf floats s v 4))
    (call-leaf row3 v 0 0 3 0)
    (call-leaf st64 q 3 (call-leaf ids_of s i64s v 2))
    (call-leaf st64 q 8 (call-leaf ids_of s i32s v 2))
    (call-leaf row3 v 0 1 2 0)
    (call-leaf st64 q 4 (call-leaf ids_of s i64s v 2))
    (call-leaf row3 v 0 0 2 0)
    (call-leaf st64 q 5 (call-leaf ids_of s i64s v 2))
    (call-leaf row3 v 0 1 3 0)
    (call-leaf st64 q 7 (call-leaf ids_of s i32s v 2))
    (call-leaf st64 q 10 (call-leaf ids_of s i32s v 2))
    (call-leaf row3 v 0 2 1 2)
    (call-leaf st64 q 9 (call-leaf ids_of s i32s v 3))
    (call-leaf stf v 0 1.0)
    (call-leaf stf v 1 1.0)
    (call-leaf st64 q 6 (call-leaf floats s v 2))
    (call-leaf c_free v)))

;; Calls the forward operator on tensors of q: offsets ro, ids and bags by position, and the weights or none. The shape is row i of
;; the table at shapes.
(def- small_forward ((s i64) (q i64) (ro i64) (ids i64) (bags i64) (weighted i64) (shapes i64) (i i64) (mean i64)) -> i64
  (call-leaf fresh s)
  (return (call-leaf prod_forward (call-leaf get s (offsetof Session st)) (call-leaf ld64 q 0) (call-leaf ld64 q ro)
                                  (call-leaf ld64 q ids) (call-leaf ld64 q bags)
                     (if (= weighted 1) (call-leaf ld64 q 6) 0) (call-leaf ld64 shapes (* i 3))
                       (call-leaf ld64 shapes (+ (* i 3) 1))
                     (call-leaf ld64 shapes (+ (* i 3) 2)) mean (call-leaf get s (offsetof Session out))
                       (call-leaf get s (offsetof Session code))
                     (call-leaf get s (offsetof Session msg)) 256)))
;; The same for the backward operator in place, on the tensors at q with position 1 and 2 taken from acc and dout.
(def- small_backward ((s i64) (q i64) (acc i64) (dout i64) (weighted i64) (shape i64) (rates i64)) -> i64
  (let ((c i64 (call-leaf copy q 56)) (rc i64 0))
    (call-leaf st64 c 1 (call-leaf ld64 q acc))
    (call-leaf st64 c 2 (call-leaf ld64 q dout))
    (if (= weighted 0) (call-leaf st64 c 6 0))
    (call-leaf fresh s)
    (set! rc (call-leaf prod_backward (call-leaf get s (offsetof Session st)) c shape rates 0 1
                                      (call-leaf get s (offsetof Session out))
                        (call-leaf get s (offsetof Session code)) (call-leaf get s (offsetof Session msg)) 256))
    (call-leaf c_free c)
    (return rc)))
;; Calls the packing operator on tensor w.
(def- small_pack ((s i64) (w i64) (rows i64) (nd i64) (bits i64)) -> i64
  (call-leaf fresh s)
  (return (call-leaf prod_pack (call-leaf get s (offsetof Session st)) w rows nd bits (call-leaf get s (offsetof Session out))
                     (+ (call-leaf get s (offsetof Session out)) 8) (call-leaf get s (offsetof Session code))
                       (call-leaf get s (offsetof Session msg)) 256)))

;; 1 when a call on an empty shape succeeded with an empty output, which is freed.
(def- emptied ((s i64) (rc i64)) -> i64
  (let ((o i64 0) (n i64 -1))
    (if (= (call-leaf true_ rc) 1) (set! o (call-leaf output s 0)))
    (if (!= o 0) (set! n (call-leaf numel o)))
    (call-leaf give_back s o)
    (return (if (= n 0) 1 0))))

;; Invalid shapes, rates, aliases, ids and offsets for the forward and the backward operator.
(def- check_refusals ((s i64) (q i64) (shapes i64) (rates i64) (good i64)) -> void
  (let ((i i64 0) (valid i64 (+ rates 240)))
    (while (< i 11)
      (call-leaf check (bytes "TBE_FWD accepted a bad shape") s
                       (call-leaf refused s (call-leaf small_forward s q 3 4 5 1 shapes i 0)))
      (call-leaf check (bytes "TBE_BWD accepted a bad shape") s
                       (call-leaf refused s (call-leaf small_backward s q 1 2 1 (+ shapes (* i 24)) valid)))
      (set! i (+ i 1)))
    (call-leaf check (bytes "TBE_FWD without columns") s (call-leaf emptied s (call-leaf small_forward s q 3 4 5 1 good 1 0)))
    (call-leaf check (bytes "TBE_FWD without bags") s (call-leaf emptied s (call-leaf small_forward s q 3 4 5 0 good 2 0)))
    (call-leaf check (bytes "TBE_FWD without tables") s (call-leaf emptied s (call-leaf small_forward s q 3 4 5 0 good 3 1)))
    (set! i (call-leaf true_ (call-leaf small_backward s q 1 2 0 (+ good 48) valid)))
    (if (!= (call-leaf ld64 (call-leaf get s (offsetof Session out)) 2) 0) (set! i 0))
    (call-leaf check (bytes "TBE_BWD without bags") s i)
    (set! i 0)
    (while (< i 10)
      (call-leaf check (bytes "TBE_BWD accepted a bad rate") s
                       (call-leaf refused s (call-leaf small_backward s q 1 2 0 good (+ rates (* i 24)))))
      (set! i (+ i 1)))
    (call-leaf check (bytes "in-place weights == row_acc") s (call-leaf refused s (call-leaf small_backward s q 0 2 0 good valid)))
    (call-leaf check (bytes "in-place weights == dout") s (call-leaf refused s (call-leaf small_backward s q 1 0 0 good valid)))
    (call-leaf check (bytes "id outside its table") s (call-leaf refused s (call-leaf small_forward s q 3 7 5 0 good 0 0)))
    (call-leaf check (bytes "bag that ends behind the ids") s (call-leaf refused s (call-leaf small_forward s q 3 4 8 0 good 0 0)))
    (call-leaf check (bytes "decreasing bags") s (call-leaf refused s (call-leaf small_forward s q 3 4 9 0 good 4 0)))
    (call-leaf check (bytes "row offsets that do not start at 0") s
                     (call-leaf refused s (call-leaf small_forward s q 10 4 5 0 good 0 0)))))

;; Invalid arguments of the packing operator, then the quantized forward operator on bad shapes and on parameters that packing
;; never makes: an infinite and a NaN scale with huge offsets.
(def- check_quantized_refusals ((s i64) (q i64) (shapes i64)) -> void
  (let ((max i64 0x7fffffffffffffff) (w i64 (call-leaf ld64 q 0)) (v i64 (call-leaf zeros 16)) (bad i64 0) (hq i64 0) (hp i64 0)
        (i i64 0) (rc i64 0)
        (st i64 (call-leaf get s (offsetof Session st))) (out i64 (call-leaf get s (offsetof Session out)))
          (code i64 (call-leaf get s (offsetof Session code)))
        (msg i64 (call-leaf get s (offsetof Session msg))))
    (call-leaf check (bytes "QPACK of 2^63 - 1 rows") s (call-leaf refused s (call-leaf small_pack s w max 4 8)))
    (call-leaf check (bytes "QPACK of 2^63 - 1 columns") s (call-leaf refused s (call-leaf small_pack s w 1 max 4)))
    (call-leaf check (bytes "QPACK to 6 bits") s (call-leaf refused s (call-leaf small_pack s w 3 4 6)))
    (call-leaf stf v 0 0.0) (call-leaf stf v 1 (bits->f32 0x7fc00000)) (call-leaf stf v 2 1.0) (call-leaf stf v 3 2.0)
    (set! bad (call-leaf floats s v 4))
    (call-leaf c_free v)
    (call-leaf check (bytes "QPACK of a NaN") s (call-leaf refused s (call-leaf small_pack s bad 1 4 8)))
    (call-leaf give_back s bad)
    (if (= (call-leaf true_ (call-leaf small_pack s w 3 4 4)) 1)
        (progn (set! hq (call-leaf output s 0)) (set! hp (call-leaf output s 1))))
    (if (or (= hq 0) (= hp 0)) (progn (call-leaf check (bytes "QPACK of zeros") s 0) (return)))
    (while (< i 11)
      (call-leaf fresh s)
      (set! rc (call-leaf prod_quant_forward st hq hp (call-leaf ld64 q 3) (call-leaf ld64 q 4) (call-leaf ld64 q 5) 0
                                             (call-leaf ld64 shapes (* i 3))
                          (call-leaf ld64 shapes (+ (* i 3) 1)) (call-leaf ld64 shapes (+ (* i 3) 2)) 4 0 out code msg 256))
      (call-leaf check (bytes "TBE_QUANT_FWD accepted a bad shape") s (call-leaf refused s rc))
      (set! i (+ i 1)))
    (if (!= (call-leaf numel hp) 6) (progn (call-leaf check (bytes "QPACK params have another size") s 0) (return)))
    (set! v (call-leaf data hp))
    (call-leaf stf v 2 (bits->f32 0x7f800000)) (call-leaf stf v 4 (bits->f32 0x7fc00000)) (call-leaf stf v 3 -3.0e38)
      (call-leaf stf v 5 3.0e38)
    (call-leaf fresh s)
    (set! rc (call-leaf prod_quant_forward st hq hp (call-leaf ld64 q 3) (call-leaf ld64 q 4) (call-leaf ld64 q 5) 0 1 1 4 4 1 out
                                           code msg 256))
    (set! i 0)
    (if (= (call-leaf true_ rc) 1) (set! i (call-leaf output s 0)))
    (if (!= i 0) (if (!= (call-leaf numel i) 4) (set! rc 0)))
    (call-leaf check (bytes "TBE_QUANT_FWD on wild parameters") s (if (and (!= i 0) (= (call-leaf true_ rc) 1)) 1 0))
    (call-leaf give_back s i) (call-leaf give_back s hq) (call-leaf give_back s hp)))

;; Every invalid call above on one small problem.
(def- check_extremes ((s i64)) -> void
  (let ((q i64 (call-leaf zeros 88)) (shapes i64 (call-leaf bad_shapes)) (rates i64 (call-leaf bad_rates))
        (good i64 (call-leaf raw 120)))
    (call-leaf st8 (call-leaf txt (call-leaf get s (offsetof Session tag)) (bytes "extremes")) 0 0)
    ;; Shapes that fit: the whole problem, no columns, no bags, no tables, and two bags.
    (call-leaf row3 good 0 1 1 4) (call-leaf row3 good 1 1 1 0) (call-leaf row3 good 2 0 1 4) (call-leaf row3 good 3 1 0 4)
      (call-leaf row3 good 4 2 1 4)
    (call-leaf small_tensors s q)
    (call-leaf check_refusals s q shapes rates good)
    (call-leaf check_quantized_refusals s q shapes)
    (call-leaf c_free shapes) (call-leaf c_free rates) (call-leaf c_free good)
    (call-leaf give_back_all s q 11)))

;; ---- Sessions ----

;; A session without a runtime state, whose random numbers start at the common seed.
(def- session_new ((totals i64)) -> i64
  (let ((s i64 (call-leaf zeros (sizeof Session))))
    (call-leaf put s (offsetof Session totals) totals)
    (call-leaf put s (offsetof Session rng) 0x9e3779b97f4a7c15)
    (call-leaf put s (offsetof Session code) (call-leaf marked 64))
    (call-leaf put s (offsetof Session msg) (call-leaf marked 256))
    (call-leaf put s (offsetof Session out) (call-leaf marked 24))
    (call-leaf put s (offsetof Session tag) (call-leaf zeros 512))
    (return s)))
(def- session_free ((s i64)) -> void
  (call-leaf c_free (call-leaf get s (offsetof Session code))) (call-leaf c_free (call-leaf get s (offsetof Session msg)))
  (call-leaf c_free (call-leaf get s (offsetof Session out))) (call-leaf c_free (call-leaf get s (offsetof Session tag)))
  (call-leaf c_free s))

;; Sets ALIEN_ML_THREADS, which a new pool reads.
(def- set_threads ((n i64)) -> void
  (let ((p i64 (call-leaf raw 48)) (e i64 0))
    (call-leaf st8 (call-leaf txt p (bytes "ALIEN_ML_THREADS")) 0 0)
    (set! e (call-leaf num (+ p 24) n))
    (call-leaf st8 e 0 0)
    (if (!= (call-leaf c_setenv p (+ p 24) 1) 0) (call-leaf c_exit 95))
    (call-leaf c_free p)))
;; Gives session s a new runtime state with a pool of n threads, and frees that state with every tensor left in it.
(def- state_open ((s i64) (n i64)) -> void
  (let ((st i64 (call-leaf zeros (call-leaf k_sizeof_rtstate))))
    (call-leaf st64 (+ st (call-leaf k_rtstate_handle_seed)) 0 (bit-and 0x1234567 (call-leaf k_rt_handle_gen_mask)))
    (if (= (call-leaf get (call-leaf get s (offsetof Session totals)) (offsetof Totals alone)) 1) (call-leaf set_threads n))
    (call-leaf prod_pool_init (+ st (call-leaf k_rtstate_pool)))
    (call-leaf put s (offsetof Session st) st)))
(def- state_close ((s i64)) -> void
  (let ((st i64 (call-leaf get s (offsetof Session st))) (i i64 1))
    (while (< i (call-leaf k_rt_max_slots))
      (if (!= (call-leaf ld8 (+ (call-leaf slot_at st i) (call-leaf k_rtslot_in_use)) 0) 0) (call-leaf prod_free st i))
      (set! i (+ i 1)))
    (call-leaf prod_pool_destroy (+ st (call-leaf k_rtstate_pool)))
    (call-leaf prod_scratch_free st)
    (call-leaf prod_drain st)
    (call-leaf c_free st)))

;; Appends " NAME=v" to the description of the current case.
(def- note ((s i64) (name (slice u8)) (v i64)) -> void
  (let ((e i64 (call-leaf num (call-leaf txt (call-leaf get s (offsetof Session tag_end)) name) v)))
    (call-leaf st8 e 0 0)
    (call-leaf put s (offsetof Session tag_end) e)))

;; Draws the shape of round r: small, many tables, one table, one hot table, hot rows, or few bags for the n threads.
(def- draw_problem ((s i64) (n i64) (r i64)) -> i64
  (let ((kind i64 (urem r 6)) (nb i64 0) (nt i64 1) (nd i64 17) (rows i64 0) (most i64 0) (skew i64 0) (off0 i64 0) (p i64 0))
    (cond
      ((= kind 0)
       (set! nb (call-leaf between s 1 4))
       (set! nt (call-leaf between s 1 3))
       (set! nd (call-leaf between s 1 20))
       (set! rows 6)
       (set! most 3))
      ((= kind 1)
       (set! nb (call-leaf between s 64 200))
       (set! nt (call-leaf between s 2 6))
       (set! nd (call-leaf between s 16 40))
       (set! rows 50)
       (set! most 6))
      ((= kind 2)
       (set! nb (call-leaf between s 100 300))
       (set! nd (call-leaf between s 15 33))
       (set! rows 400)
       (set! most 8))
      ((= kind 3)
       (set! nb (call-leaf between s 100 300))
       (set! nt (call-leaf between s 2 4))
       (set! rows 300)
       (set! most 8)
       (set! skew 1))
      ((= kind 4)
       (set! nb (call-leaf between s 50 120))
       (set! nt (call-leaf between s 2 5))
       (set! nd (call-leaf between s 16 48))
       (set! rows 3)
       (set! most 9)
       (set! skew 2))
      (t
       (set! nb (call-leaf between s 3 (+ n 2)))
       (set! nt (call-leaf between s 1 3))
       (set! nd (call-leaf between s 1 70))
       (set! rows 30)
       (set! most 40)))
    (if (= (call-leaf coin s) 1) (set! off0 (urem (call-leaf rnd s) 5)))
    (set! p (call-leaf problem_new s nb nt nd rows most skew off0))
    (call-leaf put s (offsetof Session tag_end) (call-leaf get s (offsetof Session tag)))
    (call-leaf note s (bytes "threads=") n) (call-leaf note s (bytes " round=") r) (call-leaf note s (bytes " kind=") kind)
    (call-leaf note s (bytes " B=") nb) (call-leaf note s (bytes " T=") nt) (call-leaf note s (bytes " D=") nd)
    (call-leaf note s (bytes " rows=") (call-leaf get p (offsetof Problem rows)))
      (call-leaf note s (bytes " ids=") (call-leaf get p (offsetof Problem n)))
    (call-leaf note s (bytes " off0=") off0)
    (return p)))

;; Runs rounds random problems and the invalid calls in a new state of session s with n threads.
(def- sweep ((s i64) (n i64) (rounds i64)) -> void
  (let ((r i64 0) (p i64 0) (mean i64 0) (weighted i64 0) (bits i64 4) (wd f32 0.0))
    (call-leaf state_open s n)
    (while (< r rounds)
      (set! p (call-leaf draw_problem s n r))
      (set! mean (call-leaf coin s))
      (set! weighted (call-leaf coin s))
      (call-leaf note s (bytes " mean=") mean)
      (call-leaf note s (bytes " weighted=") weighted)
      (call-leaf run_forward s p weighted mean)
      (set! wd (if (= (call-leaf coin s) 1) 0.0 0.01))
      (call-leaf run_backward s p weighted mean 1 0 wd)
      (call-leaf run_backward s p weighted mean 0 0 wd)
      (if (> (call-leaf get p (offsetof Problem rows)) 0)
        (progn
          (call-leaf run_backward s p 0 mean 1 1 wd)
          (call-leaf run_backward s p 0 mean 1 2 wd)
          (call-leaf run_backward s p 0 mean 0 1 wd)
          (set! bits (if (= (call-leaf coin s) 1) 8 4))
          (call-leaf run_quantized s p bits weighted mean (call-leaf coin s))))
      (call-leaf problem_free p)
      (set! r (+ r 1)))
    (call-leaf check_extremes s)
    (call-leaf state_close s)))

;; Thread body: two sweeps of one session with pools of four. No state of the runtime may belong to the whole process.
(def tbe_session_thread ((totals i64)) -> i64
  (let ((s i64 (call-leaf session_new totals)))
    (call-leaf sweep s 4 12)
    (call-leaf sweep s 4 12)
    (call-leaf session_free s)
    (return 0)))
;; tbe_threads.als starts two such threads.
(extern-leaf start_two "tbe_run_two" ((totals i64)) -> i64)

;; Runs two sessions at once. The number of threads of a pool comes from the environment, so it is set before they start.
(def- run_two_sessions ((totals i64)) -> void
  (call-leaf set_threads 4)
  (call-leaf put totals (offsetof Totals alone) 0)
  (if (!= (call-leaf start_two totals) 0) (call-leaf c_exit 94)))

(const-table pools (array u8 6) (1 2 3 5 8 16))

;; Prints the hash and the coverage, and returns 1 when each path of the backward operator ran.
(def- report ((totals i64)) -> i64
  (let* ((p i64 (call-leaf zeros 200)) (e i64 0) (a i64 (call-leaf get totals (offsetof Totals path_a)))
         (b i64 (call-leaf get totals (offsetof Totals path_b)))
         (c i64 (call-leaf get totals (offsetof Totals path_c))))
    (call-leaf line 1 p (call-leaf hex (call-leaf txt p (bytes "DUMP_HASH=")) (call-leaf get totals (offsetof Totals hash))))
    (set! e (call-leaf num (call-leaf txt p (bytes "coverage: TBE_BWD path A=")) a))
    (set! e (call-leaf num (call-leaf txt e (bytes " B=")) b))
    (set! e (call-leaf num (call-leaf txt e (bytes " C=")) c))
    (call-leaf line 1 p e)
    (call-leaf c_free p)
    (return (if (and (> a 0) (> b 0) (> c 0)) 1 0))))

;; 1 when the C string at p is exactly the text s.
(def- is_text ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (!= (call-leaf ld8 p i) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return (if (= (call-leaf ld8 p i) 0) 1 0))))

;; Arguments: the number of rounds, then --concurrent to run two sessions at once as well.
(def driver_main ((argc i32) (argv i64)) -> i32
  (let ((i i64 0) (s i64 0) (e i64 0) (rounds i64 0) (lost i64 0) (p i64 (call-leaf zeros 200))
        (totals i64 (call-leaf zeros (sizeof Totals))))
    (if (< argc 2) (return 2))
    (set! rounds (call-leaf parsed (call-leaf ld64 argv 1)))
    (call-leaf put totals (offsetof Totals hash) 0xcbf29ce484222325)
    (call-leaf put totals (offsetof Totals alone) 1)
    ;; The same problems for every number of threads.
    (while (< i 6)
      (set! s (call-leaf session_new totals))
      (call-leaf sweep s (table-ref pools i) rounds)
      (call-leaf session_free s)
      (set! i (+ i 1)))
    (if (= (call-leaf report totals) 0)
      (progn (call-leaf line 2 p (call-leaf txt p (bytes "FAIL: TBE_BWD paths not all covered"))) (set! lost 1)))
    (if (> argc 2) (if (= (call-leaf is_text (call-leaf ld64 argv 2) (bytes "--concurrent")) 1) (call-leaf run_two_sessions totals)))
    (set! lost (+ lost (call-leaf get totals (offsetof Totals failures))))
    (if (= lost 0) (call-leaf line 1 p (call-leaf txt p (bytes "TBE_AUDIT_OK")))
      (call-leaf line 2 p (call-leaf txt (call-leaf num (call-leaf txt p (bytes "TBE_AUDIT: ")) lost) (bytes " failure(s)"))))
    (call-leaf c_free p) (call-leaf c_free totals)
    (return (if (= lost 0) 0 1))))
