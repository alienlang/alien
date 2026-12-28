;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_env.als -- Part 1 of the Parquet and Arrow reader driver: the runtime
;;; around the reader. An in-memory file, fault injection and a trace of every side effect.
;;; Compiler flags rename the calls in ext/ml/rt_parquet_ops.h to the h_* leaves below. The test generates the first part of this
;;; module from the debug information of that C object: the layouts Slot, State and Reader, and state_size.

;; Driver state, all zeros at the start.
(struct-layout G
  (txt (array u8 20480)) (txt_n i64) (fill i64)
  ;; The file under test and the faults to inject: every n-th read interrupted or short, or one failing call.
  (g_file i64) (g_len i64) (g_size i64) (g_eintr i64) (g_short i64) (g_eio_at i64) (g_eof_at i64) (g_oom_at i64)
  (g_slot_at i64)
  (g_reads i64) (g_allocs i64) (g_live i64) (g_trace i64)
  (g_guard i64)     ; 1: every heap block of the reader ends at an unreadable page
  (g_page i64) (g_map_flags i64)
  (g_fe_div i64)    ; the libc's flag for a division by zero
  (reply (array u8 20481)) (g_reply_n i64)
  ;; Addresses of the runtime state, of the open readers and of the next reader id, and the reader's errno.
  (st i64) (readers i64) (next_id i64) (errno i64)
  ;; The writer: random state, byte strings, levels and dictionary ids of the page being built.
  (g_rng i64) (outs (array u64 39)) (lv_rep (array u32 70000)) (lv_def (array u32 70000)) (lv_ids (array u32 70000))
  (pg_n i64) (pg_vals i64) (pg_some i64) (pg_r i64) ; cells, non-null values, nulls and rows of that page
  (ch_key i64)                                      ; next value number
  (ch_at i64) (ch_dict i64) (ch_cells i64)          ; data offset, dictionary offset and cells of the last chunk
  (g_lie i64)
  ;; Files no writer makes: bytes of unknown page header fields, a dictionary offset, extra column chunks, wrong V2 totals.
  (odd_pad i64) (odd_dict_at i64) (odd_chunks i64) (odd_copies i64) (odd_rows i64) (odd_nulls i64)
  (file_cols (array i64 192)) (file_rows (array i64 3))
  ;; Results. Valgrind does not keep FP exception flags, so a run can leave them out.
  (g_all i64) (g_ok i64) (g_bad i64) (g_no_flags i64)
  ;; Probes: damaged copies per program entry, random state, the program entered last (0 open, 1 window, 2 footer, 3 batch),
  ;; and for each program the states it was entered in, one bit each.
  (g_probe i64) (g_seed i64) (g_program i64) (g_states (array u64 4)) (entries (array u64 52)) (timer (array u64 4))
  (bare_rd i64) (bare_w i64) (bare_g i64) (bare_none i64))

;; Static functions of the C reader, which its object also exports under these names.
(extern-leaf pq_dispatch "pqs_dispatch" ((st i64) (fd i64) (req i64) (verb i64) (rest i64)) -> i64)
(extern-leaf pq_cleanup "pqs_cleanup" () -> i64)
(extern-leaf pq_cleanup_owner "pqs_cleanup_owner" ((owner i64)) -> i64)
(extern-leaf c_tmpfile "tmpfile" () -> i64)
(extern-leaf c_fileno "fileno" ((f i64)) -> i64)
(extern-leaf c_dup2 "dup2" ((from i64) (to i64)) -> i64)
(extern-leaf c_ftruncate "ftruncate" ((fd i64) (n i64)) -> i64)
(extern-leaf c_fclose "fclose" ((f i64)) -> i64)
(extern-leaf c_feclearexcept "feclearexcept" ((mask i64)) -> i64)
(extern-leaf c_fetestexcept "fetestexcept" ((mask i64)) -> i64)
(extern-leaf c_getpagesize "getpagesize" () -> i64)
(extern-leaf c_mmap "mmap" ((p i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_mprotect "mprotect" ((p i64) (n i64) (prot i64)) -> i64)
(extern-leaf c_munmap "munmap" ((p i64) (n i64)) -> i64)

(def- readers () -> i64 (return (call-leaf gget (offsetof G readers))))
;; Host address and size of the tensor in slot i. The tests use the first 256 slots.
(def- slot_at ((i i64)) -> i64
  (return (+ (call-leaf gget (offsetof G st)) (+ (offsetof State slots) (+ (* i (sizeof Slot)) (offsetof Slot host))))))
(def- slot_bytes ((i i64)) -> i64
  (return (+ (call-leaf slot_at i) (- (offsetof Slot nbytes) (offsetof Slot host)))))

;; Change the size that fstat reports. File 77 is an unlinked temporary file without contents, and h_pread serves its bytes.
(def- set_size ((n i64)) -> i64
  (if (!= (call-leaf c_int (call-leaf c_ftruncate 77 n)) 0) (call-leaf die (bytes "ftruncate")))
  (return (call-leaf gset (offsetof G g_size) n)))
(def- open_env () -> i64
  (let ((f i64 (call-leaf c_tmpfile)))
    (if (= f 0) (call-leaf die (bytes "tmpfile")))
    (if (!= (call-leaf c_int (call-leaf c_dup2 (call-leaf c_int (call-leaf c_fileno f)) 77)) 77)
      (call-leaf die (bytes "dup2")))
    (call-leaf c_fclose f)
    (call-leaf gset (offsetof G st) (call-leaf zalloc (call-leaf state_size)))
    (call-leaf gset (offsetof G readers) (call-leaf symbol (bytes "pqs_readers")))
    (return (call-leaf gset (offsetof G next_id) (call-leaf symbol (bytes "pqs_next_id"))))))

;; ---- Trace ----

(def- mix ((h i64) (x i64)) -> i64
  (let ((y i64 (* (bit-xor h x) 0x9E3779B97F4A7C15))) (return (bit-xor y (shr y 29)))))
;; Hash n and then each of the n bytes at p.
(def- mixb ((h i64) (p i64) (n i64)) -> i64
  (set! h (call-leaf mix h n))
  (if (= n 0) (return h))
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8 p)
    (let ((i i64 0))
      (while (< i n)
        (set! h (* (bit-xor h (ptr-load-u8 b i)) 0x9E3779B97F4A7C15))
        (set! h (bit-xor h (shr h 29)))
        (set! i (+ i 1)))
      (return h))))
(def- ev ((k i64) (a i64) (b i64)) -> i64
  (call-leaf gset (offsetof G g_trace) (call-leaf mix (call-leaf mix
                                                          (call-leaf mix (call-leaf gget (offsetof G g_trace)) k) a) b))
  (return 0))
(def- set_errno ((e i64)) -> i64 (return (call-leaf st32 (call-leaf gat (offsetof G errno)) e)))

;; ---- FP exception flags ----

;; The flag of a division by zero is 4 on x86-64 and 2 on AArch64. Overflow and underflow are the next two bits on both, and
;; an invalid operation is bit 0.
(def- learn_flags () -> i64
  (call-leaf c_feclearexcept 31)
  ;; 1 / 0
  (call-leaf gset (offsetof G g_fe_div) (f64->bits (f64/ 1.0 (bits->f64 (call-leaf gget (offsetof G g_fe_div))))))
  (call-leaf gset (offsetof G g_fe_div) (bit-and (call-leaf c_fetestexcept 31) 31))
  (if (and (!= (call-leaf gget (offsetof G g_fe_div)) 4) (!= (call-leaf gget (offsetof G g_fe_div)) 2))
    (call-leaf die (bytes "FP exception flags are not kept")))
  (return 0))
;; 1 invalid, 2 division by zero, 4 overflow, 8 underflow.
(def- fp_flags () -> i64
  (let ((d i64 (call-leaf gget (offsetof G g_fe_div))) (f i64 (call-leaf c_int (call-leaf c_fetestexcept 31))))
    (return (+ (+ (bit-and f 1) (if (!= (bit-and f d) 0) 2 0))
               (+ (if (!= (bit-and f (shl d 1)) 0) 4 0) (if (!= (bit-and f (shl d 2)) 0) 8 0))))))

;; ---- Heap of the reader ----

;; With guard pages, a header page in front of each block holds its size and the size of the mapping.
(def- guard_head ((p i64)) -> i64
  (let ((pg i64 (call-leaf gget (offsetof G g_page)))) (return (- (bit-and p (bit-not (- pg 1))) pg))))
(def- guard_realloc ((p i64) (n i64)) -> i64
  (let ((pg i64 (call-leaf gget (offsetof G g_page))) (room i64 0) (m i64 0) (q i64 0))
    (set! room (+ (bit-and (+ n (- pg 1)) (bit-not (- pg 1))) (* 2 pg)))
    (set! m (call-leaf c_mmap 0 room 3 (call-leaf gget (offsetof G g_map_flags)) -1 0))
    (if (= m -1) ; Darwin has another MAP_ANONYMOUS and refuses the Linux one without a file
      (progn (call-leaf gset (offsetof G g_map_flags) 0x1002) (set! m (call-leaf c_mmap 0 room 3 0x1002 -1 0))))
    (if (= m -1) (call-leaf die (bytes "mmap")))
    (if (!= (call-leaf c_int (call-leaf c_mprotect (+ m (- room pg)) pg 0)) 0) (call-leaf die (bytes "mprotect")))
    (call-leaf c_memset (+ m pg) 0xA5 (- room (* 2 pg)))
    (call-leaf st64 m n)
    (call-leaf st64 (+ m 8) room)
    (set! q (- (+ m (- room pg)) n))
    (if (!= p 0)
      (let ((o i64 (call-leaf guard_head p)))
        (let ((had i64 (call-leaf ld64 o)))
          (call-leaf c_memcpy q p (if (u< had n) had n)))
        (call-leaf c_munmap o (call-leaf ld64 (+ o 8)))))
    (return q)))
(def- g_realloc ((p i64) (n i64)) -> i64
  (if (= (call-leaf gget (offsetof G g_guard)) 1) (return (call-leaf guard_realloc p n)))
  (let ((q i64 (call-leaf c_realloc p (if (= n 0) 1 n)))) (if (= q 0) (call-leaf die (bytes "realloc"))) (return q)))
(def- g_free ((p i64)) -> i64
  (if (= p 0) (return 0))
  (if (= (call-leaf gget (offsetof G g_guard)) 1)
    (let ((o i64 (call-leaf guard_head p))) (call-leaf c_munmap o (call-leaf ld64 (+ o 8))))
    (call-leaf c_free p))
  (return 0))

(def h_realloc ((p i64) (n i64)) -> i64
  (call-leaf ev 1 (if (= p 0) 0 1) n)
  (call-leaf gset (offsetof G g_allocs) (+ (call-leaf gget (offsetof G g_allocs)) 1))
  (if (= (call-leaf gget (offsetof G g_allocs)) (call-leaf gget (offsetof G g_oom_at)))
    (progn (call-leaf set_errno 12) (return 0)))
  (let ((q i64 (call-leaf g_realloc p n)))
    (if (= p 0) (call-leaf gset (offsetof G g_live) (+ (call-leaf gget (offsetof G g_live)) 1)))
    (return q)))
(def h_malloc ((n i64)) -> i64 (return (call-leaf h_realloc 0 n)))
(def h_free ((p i64)) -> i64
  (if (!= p 0) (call-leaf gset (offsetof G g_live) (- (call-leaf gget (offsetof G g_live)) 1)))
  (return (call-leaf g_free p)))

;; ---- File ----

(def h_pread ((fd i64) (b i64) (n i64) (at i64)) -> i64
  (if (!= (call-leaf c_int fd) 77) (call-leaf die (bytes "pread on another file")))
  (call-leaf ev 2 at n)
  (call-leaf gset (offsetof G g_reads) (+ (call-leaf gget (offsetof G g_reads)) 1))
  (let ((r i64 (call-leaf gget (offsetof G g_reads))) (size i64 (call-leaf gget (offsetof G g_len))))
    (if (and (!= (call-leaf gget (offsetof G g_eintr)) 0) (= (urem r (call-leaf gget (offsetof G g_eintr))) 0))
      (progn (call-leaf set_errno 4) (return -1)))
    (if (= r (call-leaf gget (offsetof G g_eio_at))) (progn (call-leaf set_errno 5) (return -1)))
    (if (or (= r (call-leaf gget (offsetof G g_eof_at))) (u>= at size)) (return 0))
    (if (u> n (- size at)) (set! n (- size at)))
    (if (and (!= (call-leaf gget (offsetof G g_short)) 0) (u> n 1))
      (set! n (+ 1 (udiv (- n 1) (call-leaf gget (offsetof G g_short))))))
    (call-leaf c_memcpy b (+ (call-leaf gget (offsetof G g_file)) at) n)
    (return n)))
(def h_close ((fd i64)) -> i64 (call-leaf ev 3 (call-leaf c_int fd) 0) (return 0))
;; The address of errno, as __errno_location or __error.
(def h_errno_at () -> i64 (return (call-leaf gat (offsetof G errno))))

;; ---- Tensors. Exact blocks without contents, so Memcheck reports a cell that the reader did not write. ----

(def h_slot ((st i64) (dt i64) (n i64) (cuda i64) (h i64) (eb i64) (es i64)) -> i64
  (let ((d i64 (bit-and dt 0xffffffff)) (w i64 8) (s i64 0))
    (if (or (= d 0) (= d 2)) (set! w 4))
    (call-leaf ev 4 d n)
    (if (!= (call-leaf gget (offsetof G g_slot_at)) 0)
      (progn
        (call-leaf gset (offsetof G g_slot_at) (- (call-leaf gget (offsetof G g_slot_at)) 1))
        (if (= (call-leaf gget (offsetof G g_slot_at)) 0) (return -1))))
    (while (!= (call-leaf ld64 (call-leaf slot_at s)) 0) (set! s (+ s 1)))
    (call-leaf st64 (call-leaf slot_at s) (call-leaf alloc (* n w)))
    (call-leaf st64 (call-leaf slot_bytes s) (* n w))
    (call-leaf st64 h (+ s 1))
    (return s)))
(def h_free_slot ((st i64) (s i64)) -> i64
  (let ((i i64 (call-leaf c_int s)))
    (call-leaf ev 5 i 0)
    (call-leaf c_free (call-leaf ld64 (call-leaf slot_at i)))
    (call-leaf st64 (call-leaf slot_at i) 0)
    (call-leaf st64 (call-leaf slot_bytes i) 0)
    (return 0)))

;; ---- Replies ----

;; Keep the built text as the reply.
(def- keep_reply () -> i64
  (let ((n i64 (call-leaf gget (offsetof G txt_n))))
    (call-leaf st8 (+ (call-leaf gat (offsetof G reply)) n) 0)
    (call-leaf c_memcpy (call-leaf gat (offsetof G reply)) (call-leaf gat (offsetof G txt)) n)
    (call-leaf gset (offsetof G g_reply_n) n)
    (return (call-leaf t_reset))))
(def h_send_err ((fd i64) (r i64) (at i64) (code i64) (msg i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "ERR ")) (call-leaf t_z code) (call-leaf t_byte 32) (call-leaf t_z msg)
  (return (call-leaf keep_reply)))
(def h_send_ok ((fd i64) (r i64) (p i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "OK "))
  (if (!= p 0) (call-leaf t_z p))
  (return (call-leaf keep_reply)))
(def h_send_ok_u64 ((fd i64) (r i64) (v i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "OK ")) (call-leaf t_u v)
  (return (call-leaf keep_reply)))
(def- reply_ok () -> i64 (return (if (= (call-leaf ld8 (call-leaf gat (offsetof G reply))) 79) 1 0)))
;; The number after "OK ".
(def- reply_num () -> i64 (return (call-leaf parse_u (+ (call-leaf gat (offsetof G reply)) 3))))

;; A stand-in for log1p without a math library, whose digits differ between hosts.
(def h_log1p ((x f64)) -> f64 (return (f64/ x (f64+ x 2.0))))
