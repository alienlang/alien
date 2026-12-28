;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_probe.als -- Part 4 of the Parquet and Arrow reader driver: hostile and
;;; stale records for the four programs, which the C executor never produces.
;;; The reader calls the h_window, h_footer, h_open and h_batch leaves below, which pass each call on to its program. With
;;; probes on, they first enter the program with copies of its live records after changing a few words or lengths. It must
;;; return: a trap, a read outside a buffer or an endless loop raises a signal. The copies leave the traced run unchanged.

(extern-leaf enter "pqe_enter" ((e i64)) -> i64)
(extern-leaf empty_page_rc "pqe_empty_page" ((page i64) (none i64)) -> i64)
(extern-leaf catch_signals "pqs_catch_signals" () -> i64)
(extern-leaf c_setitimer "setitimer" ((which i64) (value i64) (old i64)) -> i64)

(def- draw ((n i64)) -> i64
  (call-leaf gset (offsetof G g_seed) (+ (* (call-leaf gget (offsetof G g_seed)) 6364136223846793005)
                                         1442695040888963407))
  (return (urem (shr (call-leaf gget (offsetof G g_seed)) 33) n)))

(def- program_name ((f i64)) -> i64
  (return (cond
    ((= f 0) (call-leaf t_s (bytes "pqa_open"))) ((= f 1) (call-leaf t_s (bytes "pqw_window")))
    ((= f 2) (call-leaf t_s (bytes "pqw_footer"))) (else (call-leaf t_s (bytes "pqa_batch"))))))

;; Called by the signal handler in pq_signal.als.
(def pqd_report_signal ((sig i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "PROBE signal ")) (call-leaf t_i (call-leaf c_int sig)) (call-leaf t_s (bytes " in "))
  (call-leaf program_name (call-leaf gget (offsetof G g_program))) (call-leaf t_byte 10)
  (return (call-leaf t_out 1)))

;; ---- Entering a program ----

;; The arguments of one entry and the program, as pq_enter.als reads them.
(struct-layout Entry
  (rd i64) (rn i64) (w i64) (wn i64) (b0 i64) (n0 i64) (b1 i64) (n1 i64) (b2 i64) (n2 i64) (g i64) (gn i64) (f i64))
;; Records: 0 the live call, 1 a randomly damaged copy, 2 a copy with one changed word, 3 a copy with other inputs.
(def- entry_at ((k i64)) -> i64 (return (+ (call-leaf gat (offsetof G entries)) (* k (sizeof Entry)))))
;; Raise SIGVTALRM after so many seconds of CPU time, or never. G.timer is a struct itimerval.
(def- cpu_timer ((seconds i64)) -> i64
  (call-leaf gset (+ (offsetof G timer) 16) seconds)
  (return (call-leaf c_int (call-leaf c_setitimer 1 (call-leaf gat (offsetof G timer)) 0))))
;; Enter under the timer. A signal ends the process.
(def- entered ((e i64)) -> i64
  (let ((rc i64 0))
    (call-leaf gset (offsetof G g_program) (call-leaf ld64 (+ e (offsetof Entry f))))
    (call-leaf cpu_timer 2)
    (set! rc (call-leaf enter e))
    (call-leaf cpu_timer 0)
    (return rc)))

;; A copy that starts one byte into its block, so that it is misaligned and still ends where the block does.
(def- copied ((p i64) (n i64)) -> i64
  (let ((q i64 (call-leaf g_realloc 0 (+ n 1)))) (if (!= n 0) (call-leaf c_memcpy (+ q 1) p n)) (return q)))
;; Give e fresh copies of its records, one byte into the blocks. The caller frees them with drop_copies.
(def- own_copies ((e i64)) -> i64
  (call-leaf st64 (+ e (offsetof Entry rd)) (+ (call-leaf copied (call-leaf ld64 (+ e (offsetof Entry rd)))
                                                   (call-leaf ld64 (+ e (offsetof Entry rn)))) 1))
  (call-leaf st64 (+ e (offsetof Entry w)) (+ (call-leaf copied (call-leaf ld64 (+ e (offsetof Entry w)))
                                                  (call-leaf ld64 (+ e (offsetof Entry wn)))) 1))
  (call-leaf st64 (+ e (offsetof Entry g)) (+ (call-leaf copied (call-leaf ld64 (+ e (offsetof Entry g)))
                                                  (call-leaf ld64 (+ e (offsetof Entry gn)))) 1))
  (return 0))
(def- drop_copies ((rd i64) (w i64) (g i64)) -> i64
  (call-leaf g_free (- rd 1)) (call-leaf g_free (- w 1))
  (return (call-leaf g_free (- g 1))))

;; ---- Random damage ----

(const-table odd_words (array u64 18)
  (0 1 2 3 7 8 31 63 64 65 65536 8388609 0x80000000 0x100000000 0x7fffffffffffffff 0x8000000000000000 0xffffffffffffffff
   0xfffffffffffffffb))
(const-table any_state (array i64 26)
  (-1 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 29 30 31 32 33 99 -9223372036854775808 9223372036854775807))

;; Change k words of the n bytes at p.
(def- changed ((p i64) (n i64) (k i64)) -> i64
  (let ((at i64 0) (v i64 0) (how i64 0))
    (while (> k 0)
      (set! at (+ p (* (call-leaf draw (udiv n 8)) 8)))
      (set! v (call-leaf ld64 at))
      (set! how (call-leaf draw 5))
      (set! v (cond
                ((= how 0) (+ v (- (call-leaf draw 9) 4)))
                ((= how 1) (bit-xor v (shl 1 (call-leaf draw 64))))
                ((= how 2) (call-leaf draw 100))
                (else (table-ref odd_words (call-leaf draw 18)))))
      (call-leaf st64 at v)
      (set! k (- k 1)))
    (return 0)))
;; Cut or lengthen by nothing one of the four inputs: a shorter tail of a buffer, a shorter table, or a negative length.
(def- resized ((e i64) (k i64)) -> i64
  (let ((at i64 (+ e (+ 32 (* k 16)))) (had i64 0) (n i64 0))
    (set! had (call-leaf ld64 (+ at 8)))
    (set! n (if (!= (call-leaf draw 3) 0) (call-leaf draw (+ had 1)) (- 0 (call-leaf draw 2))))
    (if (and (< k 3) (>= n 0)) (call-leaf st64 at (+ (call-leaf ld64 at) (- had n))))
    (call-leaf st64 (+ at 8) n)
    (return 0)))
(def- probe ((live i64)) -> i64
  (let ((e i64 (call-leaf entry_at 1)) (i i64 0) (rd i64 0) (w i64 0) (g i64 0) (how i64 0))
    (while (< i (call-leaf gget (offsetof G g_probe)))
      (call-leaf c_memcpy e live (sizeof Entry))
      (call-leaf own_copies e)
      (set! rd (call-leaf ld64 (+ e (offsetof Entry rd)))) (set! w (call-leaf ld64 (+ e (offsetof Entry w))))
      (set! g (call-leaf ld64 (+ e (offsetof Entry g))))
      (if (= (call-leaf draw 3) 0) (call-leaf st64 w (table-ref any_state (call-leaf draw 26))))
      (set! how (call-leaf draw 4))
      (cond
        ((= how 0) (call-leaf changed w 464 (+ 1 (call-leaf draw 3))))
        ((= how 1) (call-leaf changed w 1300 (+ 1 (call-leaf draw 3))))
        ((= how 2) (call-leaf changed rd 72 (+ 1 (call-leaf draw 2))))
        (else (call-leaf changed (+ rd (+ 6728 (* (call-leaf draw 3) 376))) 376 (+ 1 (call-leaf draw 3)))))
      (if (= (call-leaf draw 3) 0) (call-leaf resized e (call-leaf draw 4)))
      (if (= (call-leaf ld64 (+ e (offsetof Entry gn))) 0) (call-leaf st64 (+ e (offsetof Entry g)) 0))
      (call-leaf entered e)
      (call-leaf drop_copies rd w g)
      (set! i (+ i 1)))
    (return 0)))

;; ---- Directed damage ----

;; Enter with the word at offset `at` of a copy of the work record set to v.
(def- spoiled ((live i64) (at i64) (v i64)) -> i64
  (let ((e i64 (call-leaf entry_at 2)) (rd i64 0) (w i64 0) (g i64 0) (rc i64 0))
    (call-leaf c_memcpy e live (sizeof Entry))
    (call-leaf own_copies e)
    (set! rd (call-leaf ld64 (+ e (offsetof Entry rd)))) (set! w (call-leaf ld64 (+ e (offsetof Entry w))))
    (set! g (call-leaf ld64 (+ e (offsetof Entry g))))
    (if (= (call-leaf ld64 (+ e (offsetof Entry gn))) 0) (call-leaf st64 (+ e (offsetof Entry g)) 0))
    (call-leaf st64 (+ w at) v)
    (set! rc (call-leaf entered e))
    (call-leaf drop_copies rd w g)
    (return rc)))
;; What was wrong with a record.
(def- why_text ((k i64)) -> i64
  (return (cond
    ((= k 1) (call-leaf t_s (bytes "wrong state")))
    ((= k 2) (call-leaf t_s (bytes "state of the other program")))
    ((= k 3) (call-leaf t_s (bytes "no Arrow file")))
    ((= k 4) (call-leaf t_s (bytes "no buffer address")))
    ((= k 5) (call-leaf t_s (bytes "wrong page size")))
    ((= k 6) (call-leaf t_s (bytes "wrong message")))
    ((= k 7) (call-leaf t_s (bytes "skipped read")))
    ((= k 8) (call-leaf t_s (bytes "skipped page")))
    (else (call-leaf t_s (bytes "skipped operation"))))))
;; The program must have refused the record.
(def- refused ((f i64) (state i64) (why i64) (rc i64)) -> i64
  (if (= rc -1) (return 0))
  (call-leaf t_reset)
  (call-leaf t_s (bytes "PROBE ")) (call-leaf program_name f) (call-leaf t_s (bytes " state ")) (call-leaf t_i state)
  (call-leaf t_s (bytes ", ")) (call-leaf why_text why) (call-leaf t_s (bytes ": ")) (call-leaf t_i rc)
  (call-leaf t_byte 10)
  (call-leaf t_out 1)
  (return (call-leaf c_exit 3)))

(const-table bad_states (array u64 10) (7 9 13 14 31 33 99 0x7fffffffffffffff 0x8000000000000000 0xffffffffffffffff))
;; States of the other Arrow program, for pqa_open and then for pqa_batch.
(const-table other_states (array u8 10) (29 30 32 28 34 0 1 2 3 15))

;; A batch request for a file that is not an Arrow file.
(def- not_arrow ((live i64) (s i64)) -> i64
  (let ((e i64 (call-leaf entry_at 3)) (rd i64 (+ (call-leaf copied (call-leaf ld64 (+ live (offsetof Entry rd)))
                                                      (call-leaf ld64 (+ live (offsetof Entry rn)))) 1)))
    (call-leaf c_memcpy e live (sizeof Entry))
    (call-leaf st64 (+ e (offsetof Entry rd)) rd)
    (call-leaf st64 rd 0)
    (call-leaf refused 3 s 3 (call-leaf spoiled e 0 s))
    (return (call-leaf g_free (- rd 1)))))
;; Live records with a state that no program stores, without the address of a loaded buffer, or with another page size or
;; message kind.
(def- misplaced ((live i64)) -> i64
  (let ((f i64 (call-leaf ld64 (+ live (offsetof Entry f)))) (w i64 (call-leaf ld64 (+ live (offsetof Entry w))))
        (i i64 0) (s i64 0) (size i64 0) (loaded i64 0))
    (set! s (call-leaf ld64 w))
    (set! size (call-leaf ld64 (+ w 248)))
    (call-leaf gset (+ (offsetof G g_states) (* f 8)) (bit-or (call-leaf gget (+ (offsetof G g_states) (* f 8)))
                                                              (shl 1 s)))
    (while (< i 10)
      (call-leaf refused f s 1 (call-leaf spoiled live 0 (table-ref bad_states i)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (and (< i 5) (or (= f 0) (= f 3)))
      (call-leaf refused f s 2
                 (call-leaf spoiled live 0 (table-ref other_states (+ (if (= f 3) 5 0) i))))
      (set! i (+ i 1)))
    (if (= f 3) (call-leaf not_arrow live s))
    (set! loaded (cond
                   ((= f 1) (if (= s 2) 1 0))
                   ((= f 0) (if (or (= s 3) (= s 12)) 1 0))
                   ((= f 3) (if (or (= s 12) (and (= s 32) (!= (call-leaf ld64 (+ w 104)) 0))) 1 0))
                   (else 0)))
    (if (= loaded 1) (call-leaf refused f s 4 (call-leaf spoiled live 136 0)))
    (if (and (= f 1) (= s 2) (!= size 0)) (call-leaf refused f s 5 (call-leaf spoiled live 248 (- size 1))))
    (if (or (and (= f 0) (= s 15)) (and (= f 3) (= s 32))) (call-leaf refused f s 6 (call-leaf spoiled live 480 1)))
    (return 0)))

;; Enter a program again without doing what it asked for with operation op: it must not report success. After a read or a
;; page that did not happen it must fail, even if an older buffer has the right length. A page that was not inflated leaves
;; no trace in the record. A result above 1000 is neither an operation nor an error. Operations: 1 fill, 5 inflate, 6 decode.
(def- skipped ((live i64) (op i64)) -> i64
  (let ((e i64 (call-leaf entry_at 3)) (f i64 (call-leaf ld64 (+ live (offsetof Entry f))))
        (w i64 (call-leaf ld64 (+ live (offsetof Entry w)))) (old i64 0) (s i64 0) (n i64 0) (size i64 0)
        (buf i64 0) (rc i64 0))
    (call-leaf c_memcpy e live (sizeof Entry))
    (set! s (call-leaf ld64 w)) (set! n (call-leaf ld64 (+ w 104))) (set! buf (call-leaf ld64 (+ w 112)))
    (if (and (= op 1) (!= n 0))
      (progn
        (set! size (+ (call-leaf ld64 (+ w 88)) n))
        (set! old (call-leaf g_realloc 0 size))
        (call-leaf c_memset old 0 size)
        (call-leaf st64 (+ e (+ 32 (* buf 16))) old) (call-leaf st64 (+ e (+ 40 (* buf 16))) size)))
    (set! rc (call-leaf spoiled e 0 s))
    (if (!= old 0) (progn (call-leaf g_free old) (call-leaf refused f s 7 rc)))
    (if (= op 6) (call-leaf refused f s 8 rc))
    (if (or (> rc 1000) (and (= rc 0) (!= op 5) (not (and (= op 1) (= n 0))))) (call-leaf refused f s 9 rc))
    (return 0)))

;; Probe a live call of program f, then make the call itself.
(def- probed ((e i64)) -> i64
  (let ((op i64 0))
    (if (= (call-leaf gget (offsetof G g_probe)) 0) (return (call-leaf enter e)))
    (call-leaf probe e)
    (if (= (call-leaf gget (offsetof G g_probe)) 1) (call-leaf misplaced e))
    (set! op (call-leaf enter e))
    (if (> op 0) (call-leaf skipped e op))
    (return op)))
(def- set_entry ((e i64) (f i64) (rd i64) (rn i64) (w i64) (wn i64) (b0 i64) (n0 i64) (b1 i64) (n1 i64) (b2 i64)
                 (n2 i64)
                 (g i64) (gn i64)) -> i64
  (call-leaf st64 (+ e (offsetof Entry f)) f)
  (call-leaf st64 (+ e (offsetof Entry rd)) rd) (call-leaf st64 (+ e (offsetof Entry rn)) rn)
  (call-leaf st64 (+ e (offsetof Entry w)) w) (call-leaf st64 (+ e (offsetof Entry wn)) wn)
  (call-leaf st64 (+ e (offsetof Entry b0)) b0) (call-leaf st64 (+ e (offsetof Entry n0)) n0)
  (call-leaf st64 (+ e (offsetof Entry b1)) b1) (call-leaf st64 (+ e (offsetof Entry n1)) n1)
  (call-leaf st64 (+ e (offsetof Entry b2)) b2) (call-leaf st64 (+ e (offsetof Entry n2)) n2)
  (call-leaf st64 (+ e (offsetof Entry g)) g) (call-leaf st64 (+ e (offsetof Entry gn)) gn)
  (return 0))
(def h_open ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64)) ->
     i64
  (call-leaf set_entry (call-leaf entry_at 0) 0 rd rn w wn a an b bn c cn g gn)
  (return (call-leaf probed (call-leaf entry_at 0))))
(def h_window ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64))
     -> i64
  (call-leaf set_entry (call-leaf entry_at 0) 1 rd rn w wn a an b bn c cn g gn)
  (return (call-leaf probed (call-leaf entry_at 0))))
(def h_footer ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64))
     -> i64
  (call-leaf set_entry (call-leaf entry_at 0) 2 rd rn w wn a an b bn c cn g gn)
  (return (call-leaf probed (call-leaf entry_at 0))))
(def h_batch ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64))
     -> i64
  (call-leaf set_entry (call-leaf entry_at 0) 3 rd rn w wn a an b bn c cn g gn)
  (return (call-leaf probed (call-leaf entry_at 0))))

;; ---- Records without a file ----

;; Empty records with empty inputs are refused in every state. Each buffer ends at an unreadable page in guard mode.
;; v: bit 0 Arrow, bit 1 a column, bit 2 an initialized column, bits 3 and 4 the state that follows.
(def- empty_entry ((f i64) (s i64) (v i64) (rd i64) (w i64) (none i64)) -> i64
  (let ((e i64 (call-leaf entry_at 0)) (wn i64 (if (= f 1) 1944 7600)) (then i64 0) (hi i64 (shr v 3)))
    (set! then (cond ((= hi 0) 0) ((= hi 1) 13) ((= hi 2) 14) (else 31)))
    (call-leaf c_memset rd 0 35400) (call-leaf c_memset w 0 wn)
    (call-leaf st64 w s) (call-leaf st64 (+ w 232) then)
    (call-leaf st64 rd (bit-and v 1)) (call-leaf st64 (+ rd 16) (bit-and (shr v 1) 1))
    (call-leaf st8 (+ rd 7096) (bit-and (shr v 2) 1))
    (call-leaf set_entry e f rd 35400 w wn none 0 none 0 none 0 0 0)
    (if (!= (call-leaf entered e) -1) (call-leaf die (bytes "an empty record was accepted")))
    (if (!= (call-leaf ld8 (+ rd 7099)) 0) (call-leaf die (bytes "an empty record left a ready column")))
    (return 0)))
(def- empty_page ((phase i64) (none i64)) -> i64
  (let ((p i64 (call-leaf g_realloc 0 1480)))
    (call-leaf c_memset p 0 1480)
    (call-leaf st64 (+ p 240) phase)
    (if (!= (call-leaf empty_page_rc p none) 1)
      (call-leaf die (bytes "an empty page was decoded")))
    (return (call-leaf g_free p))))
(def- empties () -> i64
  (let ((rd i64 (call-leaf g_realloc 0 35400)) (meta i64 (call-leaf g_realloc 0 7600))
        (page i64 (call-leaf g_realloc 0 1944))
        (none i64 (call-leaf g_realloc 0 0)) (s i64 -1) (f i64 0) (v i64 0))
    (while (< s 40)
      (set! f 0)
      (while (< f 4)
        (set! v 0)
        (while (< v 32) (call-leaf empty_entry f s v rd (if (= f 1) page meta) none) (set! v (+ v 1)))
        (set! f (+ f 1)))
      (set! s (+ s 1)))
    (set! v 1) (while (< v 4) (call-leaf empty_page v none) (set! v (+ v 1)))
    (call-leaf g_free rd) (call-leaf g_free meta) (call-leaf g_free page)
    (return (call-leaf g_free none))))

;; Records of a refusal case, each in its own zeroed block.
;; Program f with a group table of gn bytes must refuse the records.
(def- refuse ((f i64) (gn i64)) -> i64
  (let ((e i64 (call-leaf entry_at 0)) (none i64 (call-leaf gget (offsetof G bare_none))))
    (call-leaf set_entry e f (call-leaf gget (offsetof G bare_rd)) 35400 (call-leaf gget (offsetof G bare_w)) 7600 none
        0 none 0 none 0 (call-leaf gget (offsetof G bare_g)) gn)
    (if (!= (call-leaf entered e) -1) (call-leaf die (bytes "a stale record was accepted")))
    (return 0)))
(def- set_w ((i i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf gget (offsetof G bare_w)) (* i 8)) v)))
(def- set_r ((i i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf gget (offsetof G bare_rd)) (* i 8)) v)))
(def- clear_w () -> i64 (return (call-leaf c_memset (call-leaf gget (offsetof G bare_w)) 0 7600)))
(const-table no_states (array i64 9) (-1 4 9 16 29 33 99 -9223372036854775808 9223372036854775807))
;; Unknown states, stale records and a short group table are refused, not run.
(def- refusals () -> i64
  (let ((i i64 0) (s i64 0))
    (call-leaf gset (offsetof G bare_rd) (call-leaf zalloc 35536))
    (call-leaf gset (offsetof G bare_w) (call-leaf zalloc 7600))
    (call-leaf gset (offsetof G bare_g) (call-leaf zalloc 512))
    (call-leaf gset (offsetof G bare_none) (call-leaf zalloc 1))
    (while (< i 9)
      (set! s (table-ref no_states i))
      (call-leaf clear_w) (call-leaf set_w 0 s)
      (call-leaf refuse 0 0) (call-leaf refuse 3 0) (call-leaf refuse 2 0)
      (if (and (!= s 4) (!= s 9)) (call-leaf refuse 1 0))
      (set! i (+ i 1)))
    (call-leaf set_r 5 8)
    (set! s 10)
    (while (< s 13) ; an empty message for an unknown state
      (call-leaf clear_w) (call-leaf set_w 0 s) (call-leaf set_w 29 99) (call-leaf refuse 0 0)
      (set! s (+ s 1)))
    ;; kind 3, 16 groups in 0 or 15 places
    (call-leaf clear_w) (call-leaf set_w 0 14) (call-leaf set_w 60 3) (call-leaf set_r 0 1) (call-leaf set_r 4 16)
    (call-leaf refuse 0 0) (call-leaf refuse 0 480)
    ;; a page of -5 bytes, a page past the input, then nothing wanted
    (call-leaf clear_w) (call-leaf set_w 0 2) (call-leaf set_w 31 1) (call-leaf set_w 60 -5) (call-leaf refuse 1 0)
    (call-leaf set_w 60 1) (call-leaf refuse 1 0)
    (call-leaf set_w 0 2) (call-leaf set_w 30 0) (call-leaf set_w 31 0) (call-leaf set_w 28 9) (call-leaf refuse 1 0)
    ;; an end mark before any schema
    (call-leaf clear_w) (call-leaf set_r 5 4) (call-leaf set_r 6 4) (call-leaf set_w 0 10) (call-leaf set_w 13 4)
    (call-leaf set_w 29 14) (call-leaf refuse 0 0)
    ;; in_list is a flag
    (call-leaf clear_w) (call-leaf set_w 0 5) (call-leaf set_w 81 0x100000000) (call-leaf refuse 1 0)
    (call-leaf c_free (call-leaf gget (offsetof G bare_rd))) (call-leaf c_free (call-leaf gget (offsetof G bare_w)))
    (call-leaf c_free (call-leaf gget (offsetof G bare_g)))
    (return (call-leaf c_free (call-leaf gget (offsetof G bare_none))))))

;; A Parquet file with every kind of page, and Arrow files with many batches, enter each stored state at least once.
(def- directed_files () -> i64
  (let ((c i64 (call-leaf cols_at)))
    (call-leaf col_set c 0 5 0 0 0 1 1 9 12 0 0 0 0)
    (call-leaf col_set c 1 1 4 0 1 0 0 5 0 0 0 0 0)
    (call-leaf col_set c 2 4 0 0 0 0 0 30 0 0 0 0 0)
    (call-leaf col_set c 3 5 3 2 0 0 0 8 9 0 0 3 0)
    (call-leaf col_set c 4 2 0 1 0 1 0 9 0 0 0 5 0)
    (call-leaf set_rows 40 9)
    (call-leaf gset (offsetof G g_rng) 5)
    (call-leaf write_file 5 2)
    (call-leaf scan_once 0 (bytes " 0,xxh64,1,97 1,ids 2,dense 3,murmur32,1,97 4,ids"))
    (call-leaf col_set c 0 2 0 0 0 0 0 90000 0 0 0 0 0) ; a page is read in two steps
    (call-leaf set_rows 180000 0)
    (call-leaf write_file 1 1)
    (return (call-leaf scan_once 0 (bytes " 0,ids")))))
(def- directed () -> i64
  (call-leaf gset (offsetof G g_probe) 1)
  (call-leaf directed_files)
  (call-leaf slurp_name (bytes "multi.arrow")) (call-leaf scan_once 1 (bytes " 0,raw 2,xxh64,1,97 3,ids"))
  (call-leaf slurp_name (bytes "ints.arrows")) (call-leaf scan_once 1 (bytes " 0,raw"))
  (call-leaf slurp_name (bytes "floats.arrow")) (call-leaf scan_once 1 (bytes " 1,raw"))
  ;; states 0..3, 10..12 and 15, then 0..6 and 8, then 0 and 1, then 10..12, 30 and 32
  (if (or (!= (call-leaf gget (offsetof G g_states)) 0x9c0f) (!= (call-leaf gget (+ (offsetof G g_states) 8)) 0x17f)
          (!= (call-leaf gget (+ (offsetof G g_states) 16)) 3)
          (!= (call-leaf gget (+ (offsetof G g_states) 24)) 0x140001c00))
    (call-leaf die (bytes "the directed files miss a stored state")))
  (call-leaf gset (offsetof G g_all) 0) (call-leaf gset (offsetof G g_ok) 0) (call-leaf gset (offsetof G g_bad) 0)
  (call-leaf gset (offsetof G g_probe) 0)
  (return (call-leaf st64 (call-leaf gget (offsetof G next_id)) 1)))

;; Handle signals, then run every directed check.
(def- probe_start () -> i64
  (call-leaf catch_signals)
  (call-leaf empties) (call-leaf refusals)
  (return (call-leaf directed)))
