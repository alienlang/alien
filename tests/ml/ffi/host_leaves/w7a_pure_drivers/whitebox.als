;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/whitebox.als -- Production dynamic embedding registry checks
;;; for m18_w7a_parquet_dynemb_fs_test.aln.
;;;
;;; The suite compiles ext/ml/alien_ml_rt_lib.c as it ships, makes the statics this driver needs global under
;;; names the dialect accepts, and reads every offset from that object's DWARF. The thread-local owner is the
;;; one variable both sides must share, so the driver defines it and the link takes this copy.

(extern-leaf host_fe_all "w7a_fe_all" () -> i64)
(extern-leaf host_fe_inexact "w7a_fe_inexact" () -> i64)
(extern-leaf dyn_dispatch "w7a_dyn_dispatch" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64)) -> i64)
(extern-leaf alloc_slot "w7a_alloc_slot" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64)) -> i64)
(extern-leaf lookup_handle "w7a_lookup_handle" ((a0 i64) (a1 i64)) -> i64)
(extern-leaf free_slot "w7a_free_slot" ((a0 i64) (a1 i64)) -> i64)
(extern-leaf dyn_active_count "w7a_dyn_count" () -> i64)
(extern-leaf dyn_active_bytes "w7a_dyn_bytes" () -> i64)
(extern-leaf dyn_epoch_sweep "w7a_dyn_sweep" ((a0 i64) (a1 i64)) -> i64)
(extern-leaf dyn_release_owner "w7a_dyn_release" ((a0 i64)) -> i64)
(extern-leaf real_malloc "w7a_real_malloc" ((a0 i64)) -> i64)
(extern-leaf real_free "w7a_real_free" ((a0 i64)) -> i64)

(static-i64 w7a_owner 0 :tls :export)
(static-i64 guard-n 0)
(static-i64 guard-k 0)
(static-i64 guard-pg 0)
(static-i64 guard-p 0)
(static-i64 guard-m 0)
(static-i64 guarded 0)

;; The malloc the program links against. The one allocation of the named size ends at an unmapped page, so a
;; prefetch past the resolved rows faults instead of reading a neighbor.
(def w7a_malloc_wrap ((n i64)) -> i64
  (let ((p i64 0))
    (if (or (= n 0) (!= n (static-get guard-n))) (return (call-leaf real_malloc n)))
    (set! p (call-leaf c_sysconf 30))
    (if (or (<= p 0) (!= (bit-and p (- p 1)) 0)) (call-leaf c_abort))
    (static-set! guard-pg p)
    (static-set! guard-k (bit-and (+ (+ n p) -1) (neg p)))
    (static-set! guard-m (call-leaf c_mmap 0 (+ (static-get guard-k) p) 3 34 -1 0))
    (if (or (= (static-get guard-m) -1)
            (!= (call-leaf c_mprotect (+ (static-get guard-m) (static-get guard-k)) p 0) 0))
      (call-leaf c_abort))
    (static-set! guarded (+ (static-get guarded) 1))
    (static-set! guard-p (- (+ (static-get guard-m) (static-get guard-k)) n))
    (return (static-get guard-p))))

;; Its free, which unmaps the guarded block.
(def w7a_free_wrap ((p i64)) -> i64
  (if (and (!= p 0) (= p (static-get guard-p)))
    (progn
      (call-leaf c_munmap (static-get guard-m) (+ (static-get guard-k) (static-get guard-pg)))
      (static-set! guard-p 0))
    (call-leaf real_free p))
  (return 0))

;; Fail with the production code and message beside the check number.
(def- need ((x i64) (cond i64) (id i64)) -> i64
  (if (= cond 0)
    (progn
      (call-leaf ewrite (call-leaf w x 2) (call-leaf c_strlen (call-leaf w x 2)))
      (call-leaf ewrite (call-leaf w x 3) (call-leaf c_strlen (call-leaf w x 3)))
      (call-leaf fail id)))
  (return 0))

;; Split a command line in place and dispatch it, as the daemon's own tokenizer hands it over.
(def- run_cmd ((x i64) (line i64)) -> i64
  (let ((toks i64 (call-leaf c_calloc 1 128)) (n i64 2) (p i64 0) (rc i64 0))
    (set! p line)
    (call-leaf ws toks 0 line)
    (call-leaf ws toks 1 line)
    (while (and (!= (call-leaf ldb p) 0) (< n 16))
      (call-leaf ws toks n p)
      (set! n (+ n 1))
      (while (and (!= (call-leaf ldb p) 0) (!= (call-leaf ldb p) 32)) (set! p (+ p 1)))
      (if (= (call-leaf ldb p) 32)
        (progn
          (call-leaf stob p 0)
          (set! p (+ p 1))
          (while (= (call-leaf ldb p) 32) (set! p (+ p 1))))))
    (call-leaf stob (call-leaf w x 2) 0)
    (call-leaf stob (call-leaf w x 3) 0)
    (set! rc (call-leaf dyn_dispatch (call-leaf w x 0) (call-leaf w toks 2) toks n
               (call-leaf w x 1) 512 (call-leaf w x 2) (call-leaf w x 3) 256))
    (call-leaf c_free toks)
    (return (call-leaf cint rc))))

;; A command built from a literal and up to four unsigned words, with a literal tail.
(def- cmd4 ((x i64) (head (slice u8)) (a i64) (b i64) (c i64) (d i64) (n i64) (tail (slice u8))) -> i64
  (let ((line i64 (call-leaf c_calloc 1 256)) (cp i64 0) (rc i64 0))
    (set! cp (call-leaf add_lit line 0 head))
    (if (>= n 1) (set! cp (call-leaf add_u line cp a)))
    (if (>= n 2) (set! cp (call-leaf add_u line (call-leaf add_lit line cp (bytes " ")) b)))
    (if (>= n 3) (set! cp (call-leaf add_u line (call-leaf add_lit line cp (bytes " ")) c)))
    (if (>= n 4) (set! cp (call-leaf add_u line (call-leaf add_lit line cp (bytes " ")) d)))
    (call-leaf add_lit line cp tail)
    (set! rc (call-leaf run_cmd x line))
    (call-leaf c_free line)
    (return rc)))

;; Handle in the reply.
(def- out_h ((x i64)) -> i64 (return (call-leaf c_strtoull (call-leaf w x 1) 0 10)))

;; Allocate one slot and leave its data pointer at p.
(def- up ((x i64) (dt i64) (n i64) (p i64)) -> i64
  (let ((h i64 (call-leaf c_calloc 1 8)) (s i64 0) (v i64 0))
    (set! s (call-leaf alloc_slot (call-leaf w x 0) dt n 1 h (call-leaf w x 3) 256))
    (if (< s 0) (call-leaf c_exit 2))
    (call-leaf sto p (call-leaf ld (+ (+ (+ (call-leaf w x 0) (call-leaf st_slots))
                                         (* s (call-leaf sz_slot))) (call-leaf sl_host))))
    (set! v (call-leaf ld h))
    (call-leaf c_free h)
    (return v)))

;; Registry entry for a handle, following the inline production lookup: parse, then check use, generation
;; and owner.
(def- dyn_lookup ((h i64)) -> i64
  (let ((gen i64 (call-leaf c_calloc 1 8)) (idx i64 0) (e i64 0))
    (set! idx (call-leaf de_as_parse_handle h gen 8))
    (if (< idx 0) (progn (call-leaf c_free gen) (return 0)))
    (set! e (+ (call-leaf sym_addr (bytes "w7a_dyn_registry")) (* idx (call-leaf sz_dyn))))
    (let ((ok i64 (if (and (!= (call-leaf ld (+ e (call-leaf dy_in_use))) 0)
                           (and (= (call-leaf ld (+ e (call-leaf dy_gen))) (call-leaf ld gen))
                                (= (call-leaf ld (+ e (call-leaf dy_owner))) (static-get w7a_owner)))) 1 0)))
      (call-leaf c_free gen)
      (return (if (= ok 1) e 0)))))

;; Free the slot a handle names.
(def- free_handle ((x i64) (h i64)) -> i64
  (let ((r i64 (call-leaf lookup_handle (call-leaf w x 0) h)))
    (return (call-leaf free_slot (call-leaf w x 0)
              (/ (- r (+ (call-leaf w x 0) (call-leaf st_slots))) (call-leaf sz_slot))))))

;; Digest of an export's keys and weights, freeing both slots.
(def- export_hash ((x i64) (h i64) (hash i64)) -> i64
  (let ((q i64 (call-leaf c_calloc 1 8)) (two i64 (call-leaf c_calloc 1 16)) (i i64 0) (k i64 0))
    (if (!= (call-leaf cmd4 x (bytes "DYN_EMB_EXPORT ") h 0 0 0 1 (bytes "")) 1)
      (progn (call-leaf c_free q) (call-leaf c_free two) (return 0)))
    (call-leaf ws two 0 (call-leaf c_strtoull (call-leaf w x 1) q 10))
    (call-leaf ws two 1 (call-leaf c_strtoull (call-leaf ld q) 0 10))
    (call-leaf sto hash 1469598103934665603)
    (while (< i 2)
      (let ((s i64 (call-leaf lookup_handle (call-leaf w x 0) (call-leaf w two i))))
        (set! k 0)
        (while (< k (call-leaf ld (+ s (call-leaf sl_nbytes))))
          (call-leaf sto hash (* (bit-xor (call-leaf ld hash)
                                   (call-leaf ldb (+ (call-leaf ld (+ s (call-leaf sl_host))) k)))
                                 1099511628211))
          (set! k (+ k 1)))
        (call-leaf free_handle x (call-leaf w two i)))
      (set! i (+ i 1)))
    (call-leaf c_free q)
    (call-leaf c_free two)
    (return 1)))

;; Create one table and return its handle.
(def- dyn_create ((x i64) (rows i64) (d i64) (tail (slice u8)) (id i64)) -> i64
  (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_CREATE ") rows d 0 0 2 tail) 1) id)
  (return (call-leaf out_h x)))

;; Active handles in the state.
(def- live_n ((x i64)) -> i64
  (return (call-leaf ldi (+ (call-leaf w x 0) (call-leaf st_active)))))

;; Every operation on table contents refuses an entry with one damaged field, and the restored table hasn't
;; changed. An import first compares its own weights with the dimension, so that one case reports a range.
(def- damaged ((x i64) (k i64) (o4 i64) (o6 i64) (w i64) (live i64)) -> i64
  (let ((lfu i64 0) (h i64 0) (before i64 (call-leaf buf 8)) (after i64 (call-leaf buf 8)) (e i64 0)
        (was i64 (call-leaf buf 224)) (f i64 0))
    (while (< lfu 2)
      (set! h (if (= lfu 1)
                (call-leaf dyn_create x 8 5 (bytes " f32 lfu 0.5 7") 701)
                (call-leaf dyn_create x 8 5 (bytes " f32 lru 0.5 7") 701)))
      (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o4 0 3 (bytes " 0 1")) 1) 702)
      (call-leaf free_handle x (call-leaf out_h x))
      (set! e (call-leaf dyn_lookup h))
      (call-leaf need x (call-leaf export_hash x h before) 703)
      (call-leaf c_memcpy was e (call-leaf sz_dyn))
      (set! f 0)
      (while (< f 9)
        (call-leaf damaged_field x h k o6 w live e was f)
        (set! f (+ f 1)))
      (call-leaf need x (if (and (!= (call-leaf export_hash x h after) 0)
                                 (= (call-leaf ld before) (call-leaf ld after))) 1 0) 706)
      (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 707)
      (set! lfu (+ lfu 1)))
    (return 0)))

;; One field of an entry, at every kind of bad value and under every operation.
(def- damaged_field ((x i64) (h i64) (k i64) (o6 i64) (w i64) (live i64) (e i64) (was i64) (f i64)) -> i64
  (let ((off i64 (call-leaf dyn_field f))
        (v i64 0)
        (i i64 0)
        (op i64 0)
        (xv i64 0)
        (rc i64 0))
    (set! v (call-leaf ld (+ e off)))
    (while (< i 8)
      (set! xv
        (cond
          ((= i 0) (- v 1))
          ((= i 1) (+ v 1))
          ((= i 2) (* v 2))
          ((= i 3) (/ v 2))
          ((= i 4) 0)
          ((= i 5) -1)
          ((= i 6) 9223372036854775807)
          (t -9223372036854775808)))
      (set! op 0)
      (while (< op 6)
        (if (=
              (if (or (= xv v)
                    (and (= f 5) (>= xv 0) (<= xv 8))
                    (and (= f 6) (or (= xv 0) (= xv 1))))
                1
                0)
              0)
          (progn
            (call-leaf sto (+ e off) xv)
            (set! rc (call-leaf damaged_op x h k o6 w op))
            (call-leaf need
              x
              (if (and (= rc -1)
                    (or
                      (= (call-leaf eq_lit (call-leaf w x 2) (bytes "ERR_INVALID_ARG")) 1)
                      (and (= op 2)
                        (= f 1)
                        (= (call-leaf eq_lit (call-leaf w x 2) (bytes "ERR_RANGE")) 1))))
                1
                0)
              704)
            (call-leaf sto (+ e off) v)
            (call-leaf need x (if (and (= (call-leaf c_memcmp e was (call-leaf sz_dyn)) 0)
                                       (= (call-leaf live_n x) live)) 1 0) 705)
            (call-leaf ws x 4 (+ (call-leaf w x 4) 1))))
        (set! op (+ op 1)))
      (set! i (+ i 1)))
    (return 0)))

;; Offset of damaged field f, from the generated layout.
(def- dyn_field ((f i64)) -> i64
  (if (= f 0) (return (call-leaf dy_max_rows)))
  (if (= f 1) (return (call-leaf dy_dim)))
  (if (= f 2) (return (call-leaf dy_dtype)))
  (if (= f 3) (return (call-leaf dy_ht_cap)))
  (if (= f 4) (return (call-leaf dy_w_bytes)))
  (if (= f 5) (return (call-leaf dy_size)))
  (if (= f 6) (return (call-leaf dy_policy)))
  (if (= f 7) (return (call-leaf dy_total)))
  (return (call-leaf dy_exact)))

;; One operation against a damaged entry.
(def- damaged_op ((x i64) (h i64) (k i64) (o6 i64) (w i64) (op i64)) -> i64
  (if (= op 0)
    (return (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o6 0 3 (bytes " 0 0"))))
  (if (= op 1)
    (return (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o6 0 3 (bytes " 0 1"))))
  (if (= op 2) (return (call-leaf cmd4 x (bytes "DYN_EMB_IMPORT ") h k w 0 3 (bytes ""))))
  (if (= op 3)
    (return (call-leaf cmd4 x (bytes "DYN_EMB_BWD_ADAGRAD ") h w k o6 4 (bytes " 0.1 1e-5 0 0"))))
  (if (= op 4) (return (call-leaf cmd4 x (bytes "DYN_EMB_EXPORT ") h 0 0 0 1 (bytes ""))))
  (return (call-leaf cmd4 x (bytes "DYN_EMB_STATS ") h 0 0 0 1 (bytes ""))))

;; The third of four ids maps to a row that isn't live: one thread stepping, all resolved first, backward and
;; import. The two ids before it count as used and the fourth doesn't, and the third counts as a hit.
(def- dead_row ((x i64) (k i64) (o4 i64) (o1 i64) (dg i64) (live i64)) -> i64
  (let ((d i64 5)
        (lfu i64 0)
        (h i64 0)
        (e i64 0)
        (hs i64 0)
        (at i64 0)
        (op i64 0)
        (tick i64 0)
        (hits i64 0)
        (rc i64 0))
    (while (<= d 2048)
      (set! lfu 0)
      (while (< lfu 2)
        (set! h (if (= lfu 1) (call-leaf dyn_create x 8 d (bytes " f32 lfu 0.5 7") 711)
                              (call-leaf dyn_create x 8 d (bytes " f32 lru 0.5 7") 711)))
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o4 0 3 (bytes " 0 1")) 1) 712)
        (call-leaf free_handle x (call-leaf out_h x))
        (set! e (call-leaf dyn_lookup h))
        (set! hs (call-leaf ld (+ e (call-leaf dy_ht_slots))))
        (set! at 0)
        (while (!= (call-leaf q hs at) 2) (set! at (+ at 1)))
        (set! op 0)
        (while (< op 4)
          (set! tick (call-leaf ld (+ e (call-leaf dy_tick))))
          (set! hits (call-leaf ld (+ e (call-leaf dy_hits))))
          (call-leaf qs hs at (+ 4 op))
          (set! rc
            (cond
              ((= op 0)
               (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o1 0 3 (bytes " 0 0")))
              ((= op 1)
               (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o1 0 3 (bytes " 0 1")))
              ((= op 2)
               (call-leaf cmd4 x (bytes "DYN_EMB_BWD_ADAGRAD ") h dg k o1 4 (bytes " 0.1 1e-5 0 0")))
              (t
               (call-leaf cmd4 x (bytes "DYN_EMB_IMPORT ") h k dg 0 3 (bytes "")))))
          (call-leaf qs hs at 2)
          (if (= (if (and (= d 2048) (= op 3)) 1 0) 0)
            (progn
              (call-leaf need x (if (and (= (- (call-leaf ld (+ e (call-leaf dy_tick))) tick)
                                            (if (= op 2) 0 2))
                                         (= (- (call-leaf ld (+ e (call-leaf dy_hits))) hits)
                                            (if (< op 2) 3 0))) 1 0) 713)
              (call-leaf need
                x
                (if (and (= rc -1)
                      (= (call-leaf eq_lit (call-leaf w x 2) (bytes "ERR_INVALID_ARG")) 1)
                      (= (call-leaf live_n x) live))
                  1
                  0)
                714)
              (call-leaf ws x 4 (+ (call-leaf w x 4) 1))))
          (set! op (+ op 1)))
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 715)
        (set! lfu (+ lfu 1)))
      (set! d (+ d 2043)))
    (return 0)))

;; Empty bags read as zero in memory that wasn't: first, between and last, in both modes.
(def- empty_bags ((x i64) (k i64)) -> i64
  (let ((dirty i64 (call-leaf buf 57344)) (d i64 5) (mode i64 0) (h i64 0) (of i64 0)
        (p i64 (call-leaf buf 8)) (i i64 0) (b i64 0) (zero i64 0) (r i64 0))
    (while (<= d 2048)
      (set! mode 0)
      (while (< mode 2)
        (set! h (call-leaf dyn_create x 8 d (bytes " f32 lru 0.5 7") 721))
        (set! of (call-leaf up x 4 8 p))
        (set! i 0)
        (while (< i 8)
          (call-leaf ws (call-leaf ld p) i (call-leaf fld_i (bytes "0~0~1~1~1~3~4~4") i 0))
          (set! i (+ i 1)))
        (call-leaf c_memset dirty 127 57344)
        (call-leaf sto (+ (call-leaf w x 0) (call-leaf st_arena_ptr)) dirty)
        (call-leaf sto (+ (call-leaf w x 0) (call-leaf st_arena_n)) (* (* 7 d) 4))
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k of mode 4 (bytes " 1")) 1) 722)
        (set! r (call-leaf lookup_handle (call-leaf w x 0) (call-leaf out_h x)))
        (call-leaf need x (call-leaf eqw (call-leaf ld (+ r (call-leaf sl_host))) dirty) 723)
        (set! b 0)
        (while (< b 7)
          (set! zero 1)
          (set! i 0)
          (while (< i d)
            (if (= (f32-eq (call-leaf ldf (+ dirty (shl (+ (* b d) i) 2))) (bits->f32 0)) 0) (set! zero 0))
            (set! i (+ i 1)))
          (call-leaf need x (call-leaf eqw zero
                              (if (= (call-leaf fld_i (bytes "0~0~1~1~1~3~4~4") b 0)
                                     (call-leaf fld_i (bytes "0~0~1~1~1~3~4~4") (+ b 1) 0)) 1 0)) 724)
          (set! b (+ b 1)))
        (call-leaf free_handle x (call-leaf out_h x))
        (call-leaf free_handle x of)
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 725)
        (set! mode (+ mode 1)))
      (set! d (+ d 2043)))
    (return 0)))

;; The count, the byte total, the epoch sweep and a closing context see one owner's tables and leave the
;; other's alone.
(def- two_owners ((x i64)) -> i64
  (let ((was i64 (static-get w7a_owner))
        (own i64 (call-leaf buf 16))
        (h i64 (call-leaf buf 16))
        (round i64 0)
        (i i64 0)
        (e i64 0))
    (while (< round 2)
      (set! i 0)
      (while (< i 2)
        (static-set! w7a_owner (+ own (shl i 3)))
        (call-leaf ws h i (call-leaf dyn_create x (shl 4 i) 5 (bytes " f32 lru 0.5 7") 731))
        (set! i (+ i 1)))
      (set! i 0)
      (while (< i 2)
        (static-set! w7a_owner (+ own (shl i 3)))
        (set! e (call-leaf dyn_lookup (call-leaf w h i)))
        (call-leaf need
          x
          (if (and (!= e 0)
                (!= (call-leaf ld (+ e (call-leaf dy_total)))
                    (call-leaf ld (+ e (call-leaf dy_exact))))
                (= (call-leaf dyn_active_count) 1)
                (= (call-leaf dyn_active_bytes)
                   (call-leaf ld (+ e (call-leaf dy_total)))))
            1
            0)
          732)
        (set! i (+ i 1)))
      (static-set! w7a_owner own)
      (if (= round 1)
        (call-leaf dyn_release_owner own)
        (call-leaf need x (if (and (= (call-leaf dyn_epoch_sweep (call-leaf w x 0) 1) 0)
                                   (= (call-leaf dyn_epoch_sweep (call-leaf w x 0) 0) 1)) 1 0) 733))
      (call-leaf need
        x
        (if (and (= (call-leaf dyn_lookup (call-leaf w h 0)) 0)
              (= (call-leaf dyn_active_count) 0)
              (= (call-leaf dyn_active_bytes) 0))
          1
          0)
        734)
      (static-set! w7a_owner (+ own 8))
      (call-leaf need x (if (and (!= (call-leaf dyn_lookup (call-leaf w h 1)) 0)
                                 (= (call-leaf dyn_active_count) 1)) 1 0) 735)
      (call-leaf dyn_release_owner (+ own 8))
      (call-leaf need x (call-leaf eqw (call-leaf dyn_active_count) 0) 736)
      (set! round (+ round 1)))
    (static-set! w7a_owner was)
    (return 0)))

;; A new row of any dimension starts like one of dimension 16, and nothing past its end is written.
(def- new_rows ((x i64) (k i64)) -> i64
  (let ((bf i64 0) (want i64 (call-leaf buf 64)) (d i64 0) (h i64 0) (one i64 0)
        (p i64 (call-leaf buf 8)) (row i64 0) (i i64 0) (es i64 0))
    (while (< bf 2)
      (set! es (if (= bf 1) 2 4))
      (set! d 16)
      (while (>= d 1)
        (set! h (if (= bf 1) (call-leaf dyn_create x 2 d (bytes " bf16 lfu 0.7 9") 741)
                             (call-leaf dyn_create x 2 d (bytes " f32 lfu 0.7 9") 741)))
        (set! one (call-leaf up x 4 2 p))
        (call-leaf ws (call-leaf ld p) 1 1)
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k one 0 3 (bytes " 0 1")) 1) 742)
        (call-leaf free_handle x (call-leaf out_h x))
        (set! row (call-leaf ld (+ (call-leaf dyn_lookup h) (call-leaf dy_weights))))
        (if (= d 16) (call-leaf c_memcpy want row (* 16 es)))
        (set! i 0)
        (while (< i d)
          (call-leaf need x (if (!= (if (= es 2) (call-leaf ldh (+ row (* i 2)))
                                        (call-leaf ldu (+ row (* i 4)))) 0) 1 0) 743)
          (set! i (+ i 1)))
        (call-leaf need x (call-leaf eqw (call-leaf c_memcmp row want (* d es)) 0) 744)
        (set! i (* d es))
        (while (< i (* 2 (* d es)))
          (call-leaf need x (call-leaf eqw (call-leaf ldb (+ row i)) 0) 745)
          (set! i (+ i 1)))
        (call-leaf free_handle x one)
        (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 746)
        (set! d (- d 1)))
      (set! bf (+ bf 1)))
    (return 0)))

;; Rows carrying NaN of different payload and sign: a pooled element is NaN exactly where a row of the bag
;; is, and exact everywhere else.
(def- nan_rows ((x i64)) -> i64
  (let ((bf i64 0) (d i64 0) (nb i64 0) (mode i64 0))
    (while (< bf 2)
      (set! d 1)
      (while (<= d 40)
        (set! nb 1)
        (while (<= nb 600)
          (set! mode 0)
          (while (< mode 2)
            (call-leaf nan_case x bf d nb mode)
            (set! mode (+ mode 1)))
          (set! nb (+ nb 599)))
        (set! d (+ d 1)))
      (set! bf (+ bf 1)))
    (return 0)))

;; One NaN case.
(def- nan_case ((x i64) (bf i64) (d i64) (nb i64) (mode i64)) -> i64
  (let ((h i64 0) (k3 i64 0) (rows i64 0) (p i64 (call-leaf c_malloc 8)) (sum i64 (call-leaf c_calloc 1 160))
        (nan_at i64 (call-leaf c_calloc 1 320)) (i i64 0) (ids i64 0) (of i64 0) (res i64 0))
    (set! h (if (= bf 1) (call-leaf dyn_create x 3 d (bytes " bf16 lru 0 7") 751)
                         (call-leaf dyn_create x 3 d (bytes " f32 lru 0 7") 751)))
    (set! k3 (call-leaf up x 4 3 p))
    (while (< i 3)
      (call-leaf ws (call-leaf ld p) i i)
      (set! i (+ i 1)))
    (set! rows (call-leaf up x (if (= bf 1) 8 0) (* 3 d) p))
    (call-leaf nan_fill (call-leaf ld p) bf d sum nan_at)
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_IMPORT ") h k3 rows 0 3 (bytes "")) 1) 752)
    (set! ids (call-leaf up x 4 (* 3 nb) p))
    (set! i 0)
    (while (< i (* 3 nb))
      (call-leaf ws (call-leaf ld p) i (mod i 3))
      (set! i (+ i 1)))
    (set! of (call-leaf up x 4 (+ nb 1) p))
    (set! i 0)
    (while (<= i nb)
      (call-leaf ws (call-leaf ld p) i (* 3 i))
      (set! i (+ i 1)))
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h ids of mode 4 (bytes " 0")) 1) 753)
    (set! res (call-leaf out_h x))
    (call-leaf nan_check x res d nb mode sum nan_at)
    (call-leaf free_handle x k3)
    (call-leaf free_handle x rows)
    (call-leaf free_handle x ids)
    (call-leaf free_handle x of)
    (call-leaf free_handle x res)
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 755)
    (call-leaf c_free p)
    (call-leaf c_free sum)
    (call-leaf c_free nan_at)
    (return 0)))

;; Fill three rows and their exact sums. A bf16 row holds the top half of each float, which is exact for
;; these values, so the sums stay the floats themselves.
(def- nan_fill ((p i64) (bf i64) (d i64) (sum i64) (nan_at i64)) -> i64
  (let ((i i64 0) (q i64 (call-leaf c_malloc 4)))
    (while (< i (* 3 d))
      (let ((r i64 (/ i d)) (e i64 (mod i d)) (bad i64 0) (u i64 0))
        (set! bad (if (= (mod (+ (* 7 e) (* 3 r)) 5) 0) 1 0))
        (call-leaf stof q (f32+ (i64->f32 (+ r 1)) (f32* (bits->f32 1056964608) (i64->f32 e))))
        (set! u (call-leaf ldu q))
        (if (= bad 1)
          (set! u (+ (if (= (mod r 2) 1) 4290838528 2143420416) (shl r 17)))
          (call-leaf stof (+ sum (shl e 2)) (f32+ (call-leaf ldf (+ sum (shl e 2))) (call-leaf ldf q))))
        (if (= bad 1) (call-leaf ws nan_at e 1))
        (if (= bf 1) (call-leaf stoh (+ p (shl i 1)) (shr u 16)) (call-leaf stoi (+ p (shl i 2)) u)))
      (set! i (+ i 1)))
    (call-leaf c_free q)
    (return 0)))

;; Every pooled element.
(def- nan_check ((x i64) (res i64) (d i64) (nb i64) (mode i64) (sum i64) (nan_at i64)) -> i64
  (let ((got i64 (call-leaf ld (+ (call-leaf lookup_handle (call-leaf w x 0) res) (call-leaf sl_host))))
        (i i64 0))
    (while (< i (* nb d))
      (let ((g f32 (call-leaf ldf (+ got (shl i 2)))))
        (call-leaf need x (if (= (call-leaf w nan_at (mod i d)) 1)
                              (if (= (f32-eq g g) 0) 1 0)
                              (f32-eq g (if (= mode 1)
                                          (f32* (call-leaf ldf (+ sum (shl (mod i d) 2))) (bits->f32 1051372203))
                                          (call-leaf ldf (+ sum (shl (mod i d) 2)))))) 754))
      (set! i (+ i 1)))
    (return 0)))

;; Backward on bf16 rows wider than the stack row buffer, and the exception flags an absent id leaves.
(def- wide_backward ((x i64)) -> i64
  (let ((d i64 255)
        (h i64 0)
        (k2 i64 0)
        (one i64 0)
        (g i64 0)
        (o2 i64 0)
        (p i64 (call-leaf buf 8))
        (i i64 0)
        (got i64 0))
    (while (<= d 300)
      (set! h (call-leaf dyn_create x 2 d (bytes " bf16 lru 0 7") 761))
      (set! k2 (call-leaf up x 4 2 p))
      (call-leaf ws (call-leaf ld p) 1 1)
      (set! one (call-leaf up x 8 (* 2 d) p))
      (set! i 0)
      (while (< i (* 2 d))
        (call-leaf stoh (+ (call-leaf ld p) (shl i 1)) 16256)
        (set! i (+ i 1)))
      (set! g (call-leaf up x 0 (* 2 d) p))
      (set! i 0)
      (while (< i (* 2 d))
        (call-leaf stof (+ (call-leaf ld p) (shl i 2)) (bits->f32 1065353216))
        (set! i (+ i 1)))
      (set! o2 (call-leaf up x 4 3 p))
      (call-leaf ws (call-leaf ld p) 1 1)
      (call-leaf ws (call-leaf ld p) 2 2)
      (call-leaf need
        x
        (if (and
              (= (call-leaf cmd4 x (bytes "DYN_EMB_IMPORT ") h k2 one 0 3 (bytes "")) 1)
              (= (call-leaf cmd4 x (bytes "DYN_EMB_BWD_ADAGRAD ") h g k2 o2 4
                   (bytes " 0.5 1e-12 0 0")) 1)
              (= (call-leaf eq_lit (call-leaf w x 1) (bytes "2")) 1))
          1
          0)
        762)
      (set! got (call-leaf ld (+ (call-leaf dyn_lookup h) (call-leaf dy_weights))))
      (set! i 0)
      (while (< i (* 2 d))
        (call-leaf need x (call-leaf eqw (call-leaf ldh (+ got (shl i 1))) 16128) 763)
        (set! i (+ i 1)))
      (let ((hp i64 (call-leaf ld (+ (call-leaf lookup_handle (call-leaf w x 0) k2) (call-leaf sl_host)))))
        (call-leaf ws hp 0 77)
        (call-leaf ws hp 1 78))
      (call-leaf c_feclearexcept (call-leaf host_fe_all))
      (call-leaf need
        x
        (if (and
              (= (call-leaf cmd4 x (bytes "DYN_EMB_BWD_ADAGRAD ") h g k2 o2 4 (bytes " 0.5 1 0 0")) 1)
              (= (call-leaf eq_lit (call-leaf w x 1) (bytes "0")) 1)
              (or (!= (call-leaf w x 5) 0)
                  (= (call-leaf c_fetestexcept (call-leaf host_fe_all)) (if (!= (bit-and d (- d 1)) 0) (call-leaf host_fe_inexact) 0))))
          1
          0)
        764)
      (call-leaf free_handle x k2)
      (call-leaf free_handle x one)
      (call-leaf free_handle x g)
      (call-leaf free_handle x o2)
      (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 765)
      (set! d (+ d (if (< d 257) 1 43))))
    (return 0)))

;; Offsets past the ids, an export that gets its keys but no slot for its weights, and rows ending at a page.
(def- export_oom ((x i64) (k i64) (o4 i64)) -> i64
  (let ((h i64 0)
        (p i64 (call-leaf buf 8))
        (of i64 0)
        (g i64 0)
        (live i64 0)
        (off i64 0)
        (i i64 0)
        (op i64 0)
        (rc i64 0)
        (head i64 0)
        (last i64 0))
    (set! h (call-leaf dyn_create x 8 5 (bytes " f32 lru 0.5 7") 771))
    (set! of (call-leaf up x 4 3 p))
    (set! g (call-leaf up x 0 10 p))
    (set! live (call-leaf live_n x))
    (set! off (call-leaf ld (+ (call-leaf lookup_handle (call-leaf w x 0) of) (call-leaf sl_host))))
    (while (< i 3)
      (set! op 0)
      (while (< op 2)
        (call-leaf ws off 0 0)
        (call-leaf ws off 1 (if (= i 0) 7 3))
        (call-leaf ws off 2 (if (= i 2) 9223372036854775807 7))
        (set! rc (if (= op 1)
                   (call-leaf cmd4 x (bytes "DYN_EMB_BWD_ADAGRAD ") h g k of 4 (bytes " 0.5 1 0 0"))
                   (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k of 0 3 (bytes " 0 1"))))
        (call-leaf need
          x
          (if (and (= rc -1)
                (= (call-leaf eq_lit (call-leaf w x 2) (bytes "ERR_RANGE")) 1)
                (= (call-leaf live_n x) live))
            1
            0)
          772)
        (set! op (+ op 1)))
      (set! i (+ i 1)))
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h k o4 0 3 (bytes " 0 1")) 1) 773)
    (call-leaf free_handle x (call-leaf out_h x))
    (set! head (call-leaf ldi (+ (call-leaf w x 0) (call-leaf st_free_head))))
    (set! last (call-leaf ldi (+ (call-leaf w x 0) (call-leaf st_last_slot))))
    (call-leaf stoi (+ (call-leaf w x 0) (call-leaf st_free_head)) 0)
    (call-leaf stoi (+ (call-leaf w x 0) (call-leaf st_last_slot)) (- (call-leaf max_slots) 2))
    (call-leaf need
      x
      (if (and
            (= (call-leaf cmd4 x (bytes "DYN_EMB_EXPORT ") h 0 0 0 1 (bytes "")) -1)
            (= (call-leaf eq_lit (call-leaf w x 2) (bytes "ERR_OOM")) 1)
            (= (call-leaf live_n x) live))
        1
        0)
      774)
    (call-leaf stoi (+ (call-leaf w x 0) (call-leaf st_free_head)) head)
    (call-leaf stoi (+ (call-leaf w x 0) (call-leaf st_last_slot)) last)
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_EXPORT ") h 0 0 0 1 (bytes "")) 1) 775)
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 776)
    (call-leaf guarded_rows x)
    (return 0)))

;; Resolved rows ending at an unmapped page, with the first offset far past their number.
(def- guarded_rows ((x i64)) -> i64
  (let ((n i64 4099)
        (h i64 0)
        (ids i64 0)
        (of i64 0)
        (p i64 (call-leaf buf 8))
        (i i64 0))
    (set! h (call-leaf dyn_create x 64 1100 (bytes " f32 lru 0.5 7") 781))
    (set! ids (call-leaf up x 4 (* 3 n) p))
    (while (< i (* 3 n))
      (call-leaf ws (call-leaf ld p) i (mod i 64))
      (set! i (+ i 1)))
    (set! of (call-leaf up x 4 5 p))
    (set! i 0)
    (while (< i 5)
      (call-leaf ws (call-leaf ld p) i (+ (* 2 n) (/ (* n i) 4)))
      (set! i (+ i 1)))
    (static-set! guard-n (* n 4))
    (call-leaf need
      x
      (if (and
            (= (call-leaf cmd4 x (bytes "DYN_EMB_LOOKUP ") h ids of 0 3 (bytes " 0 0")) 1)
            (= (static-get guarded) 1)
            (= (static-get guard-p) 0))
        1
        0)
      782)
    (static-set! guard-n 0)
    (call-leaf need x (call-leaf eqw (call-leaf cmd4 x (bytes "DYN_EMB_FREE ") h 0 0 0 1 (bytes "")) 1) 783)
    (return 0)))

;; The whole white-box driver. A memcheck argument drops only the exception flags, which Valgrind doesn't keep.
(def whitebox_entry ((argc i64) (argv i64)) -> i64
  (let ((x i64 (call-leaf buf 64)) (p i64 (call-leaf buf 8)) (k i64 0) (o4 i64 0) (o6 i64 0)
        (w i64 0) (i i64 0) (o1 i64 0) (dg i64 0) (line i64 (call-leaf buf 64)))
    (call-leaf ws x 5 (if (and (> argc 1) (= (call-leaf ldb (call-leaf w argv 1)) 109)) 1 0))
    (call-leaf ws x 0 (call-leaf c_calloc 1 (call-leaf sz_state)))
    (call-leaf ws x 1 (call-leaf buf 512))
    (call-leaf ws x 2 (call-leaf buf 64))
    (call-leaf ws x 3 (call-leaf buf 256))
    (call-leaf sto (+ (call-leaf w x 0) (call-leaf st_handle_seed)) 5)
    (set! k (call-leaf up x 4 6 p))
    (while (< i 6)
      (call-leaf ws (call-leaf ld p) i (+ 10 i))
      (set! i (+ i 1)))
    (set! o4 (call-leaf up x 4 2 p))
    (call-leaf ws (call-leaf ld p) 1 4)
    (set! o6 (call-leaf up x 4 2 p))
    (call-leaf ws (call-leaf ld p) 1 6)
    (set! w (call-leaf up x 0 64 p))
    (call-leaf damaged x k o4 o6 w (call-leaf live_n x))
    (set! o1 (call-leaf up x 4 5 p))
    (set! i 0)
    (while (< i 5)
      (call-leaf ws (call-leaf ld p) i i)
      (set! i (+ i 1)))
    (set! dg (call-leaf up x 0 8192 p))
    (call-leaf dead_row x k o4 o1 dg (call-leaf live_n x))
    (call-leaf empty_bags x k)
    (call-leaf two_owners x)
    (call-leaf new_rows x k)
    (call-leaf nan_rows x)
    (call-leaf wide_backward x)
    (call-leaf export_oom x k o4)
    (call-leaf add_u line (call-leaf add_lit line 0 (bytes "W7A_WHITEBOX_OK ")) (call-leaf w x 4))
    (call-leaf c_write 1 line (call-leaf c_strlen line))
    (call-leaf stob line 10)
    (call-leaf c_write 1 line 1)
    (return 0)))
