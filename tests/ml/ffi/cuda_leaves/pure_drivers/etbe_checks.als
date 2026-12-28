;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_checks.als -- Checks of the ETBE driver on buffers that end at an unreadable page
;;; and with FP traps on.

(extern-leaf etb_parse_wire_args "etbe_parse_wire_args" ((vid i64) (toks i64) (ntoks i64) (max_n i64) (u i64) (iv i64)) -> i64)
(extern-leaf etb_parse_f64 "etbe_parse_f64" ((tok i64) (out i64)) -> i64)
(extern-leaf etb_lookup "etbe_lookup" ((st i64) (hs i64) (n i64) (d i64)) -> i64)
(extern-leaf w7_verb_id "w7_etbe_verb_id" ((v i64) (n i64)) -> i64)
(extern-leaf w7_parse_csv "w7_etbe_parse_csv" ((s i64) (n i64) (w i64) (sep i64) (out i64) (cap i64)) -> i64)
(extern-leaf w7_parse_wire "w7_etbe_parse_wire"
  ((vid i64) (ntoks i64) (s i64) (n i64) (sp i64) (spn i64) (u i64) (un i64) (iv i64) (ivn i64)) -> i64)
(extern-leaf w7_run "w7_etbe_run" ((vid i64) (f i64) (n i64)) -> i64)
(extern-leaf w7_plan_snap "w7_etbe_plan_snap" ((f i64) (n i64) (d i64) (dn i64)) -> i64)
(extern-leaf w7_snap_xfer "w7_etbe_snap_xfer" ((f i64) (n i64) (g i64) (d i64) (dn i64) (cp i64) (cpn i64)) -> i64)
(extern-leaf w7_snap_begin "w7_etbe_snap_begin"
  ((f i64) (n i64) (d i64) (dn i64) (h i64) (hn i64) (s i64) (sn i64)) -> i64)
(extern-leaf w7_plan_write "w7_etbe_plan_write"
  ((h i64) (hn i64) (s i64) (sn i64) (p i64) (pn i64) (dirty i64) (sg i64) (sgn i64)) -> i64)
(extern-leaf w7_apply_check "w7_etbe_apply_check" ((f i64) (n i64) (d i64) (dn i64)) -> i64)
(extern-leaf w7_apply_hdr "w7_etbe_apply_hdr" ((f i64) (n i64) (h i64) (hn i64) (size i64)) -> i64)
(extern-leaf w7_apply_body "w7_etbe_apply_body"
  ((f i64) (n i64) (h i64) (hn i64) (b i64) (bn i64) (d i64) (dn i64)) -> i64)
(extern-leaf w7_apply_xfer "w7_etbe_apply_xfer" ((f i64) (n i64) (g i64) (d i64) (dn i64) (cp i64) (cpn i64)) -> i64)
(extern-leaf c_mmap "mmap" ((p i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_mprotect "mprotect" ((p i64) (n i64) (prot i64)) -> i64)
(extern-leaf c_munmap "munmap" ((p i64) (n i64)) -> i64)
(extern-leaf c_getpagesize "getpagesize" () -> i64)

;; Copy n bytes so that they end at the unreadable page behind mapping i, and return where they start.
(def- at_guard ((i i64) (p i64) (n i64)) -> i64
  (let ((room i64 (call-leaf gget (offsetof G room))) (q i64 0))
    (if (u> n room) (call-leaf die (bytes "guarded buffer too large")))
    (set! q (- (+ (call-leaf gget (+ (offsetof G map) (* i 8))) room) n))
    (if (!= n 0) (call-leaf c_memcpy q p n))
    (return q)))

;; The call frame of a verb: u64 arguments from byte 16, integers from byte 88, doubles from byte 144 and operands from byte 168.
(def- frame () -> i64 (return (call-leaf gat (offsetof G frame))))
(def- frame_iv ((i i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf frame) (+ 88 (* i 8))))))
(def- clear_frame () -> i64 (return (call-leaf c_memset (call-leaf frame) 0 (countof G frame))))
;; Row vid of the runtime's table of launch verbs, and its signed byte at an offset.
(def- op_row ((vid i64)) -> i64 (return (+ (call-leaf symbol (bytes "etbe_ops")) (* vid (call-leaf op_size)))))
(def- op_i8 ((row i64) (off i64)) -> i64 (return (sar (shl (call-leaf ld8 (+ row off)) 56) 56)))

;; Parse the three lists of a shard verb into the frame. Returns 0 when one is refused.
(def- fill_lists () -> i64
  (let ((i i64 0) (w_at i64 0))
    (while (< i 3)
      (set! w_at (call-leaf tok (+ 10 i)))
      (if (< (call-leaf w7_parse_csv w_at (call-leaf c_strlen w_at) (call-leaf frame_iv 4) (if (< i 2) 1 0)
                        (+ (call-leaf frame) (+ 216 (* 64 i))) (if (< i 2) 64 128)) 0)
        (return 0))
      (set! i (+ i 1)))
    (return 1)))
;; Read the arguments and operands of a launch request into the call frame, as rt_etbe_h_op does.
(def- fill_frame ((vid i64)) -> i64
  (let ((row i64 (call-leaf op_row vid)) (f i64 (call-leaf frame)) (i i64 0) (ftok i64 0))
    (call-leaf clear_frame)
    (if (= (bit-and (call-leaf etb_parse_wire_args vid (call-leaf gat (offsetof G toks)) (call-leaf nt) (call-leaf op_i8 row (call-leaf op_max_n))
                               (+ f 16) (+ f 88)) 255) 0)
      (return 0))
    (set! ftok (call-leaf op_i8 row (call-leaf op_ftok)))
    (while (< i (call-leaf op_i8 row (call-leaf op_nf)))
      (if (= (bit-and (call-leaf etb_parse_f64 (call-leaf tok (+ ftok i)) (+ f (+ 144 (* i 8)))) 255) 0) (return 0))
      (set! i (+ i 1)))
    (if (>= vid 14) (if (= (call-leaf fill_lists) 0) (return 0)))
    (call-leaf etb_lookup (call-leaf gget (offsetof G st)) (+ f 16) (call-leaf op_i8 row (call-leaf op_ns)) (+ f 168))
    (return 1)))

;; Every prefix of the verb gives the same answer when it ends at the page. Returns the number of the whole verb.
(def- check_verb () -> i64
  (let ((v i64 (call-leaf tok 2)) (vn i64 0) (n i64 0))
    (set! vn (call-leaf c_strlen v))
    (while (<= n vn)
      (if (!= (call-leaf w7_verb_id (call-leaf at_guard 0 v n) n) (call-leaf w7_verb_id v n))
        (call-leaf die (bytes "verb at the end of a page")))
      (set! n (+ n 1)))
    (return (call-leaf c_int (call-leaf w7_verb_id v vn)))))
;; Run the frame of verb vid in place, at the end of a page and one byte short. Returns the bit of an accepted verb.
(def- check_frame ((vid i64)) -> i64
  (let ((f i64 (call-leaf frame)) (fz i64 0) (g i64 0) (h i64 0) (rc i64 0) (i i64 0) (w_at i64 0) (n i64 0) (w i64 0))
    (set! fz (bit-and (call-leaf ld32 (+ (call-leaf op_row vid) (call-leaf op_frame_size))) 65535))
    (set! g (call-leaf at_guard 0 f fz))
    (set! h (call-leaf at_guard 1 f (- fz 1)))
    (set! rc (call-leaf w7_run vid f fz))
    (if (!= (call-leaf w7_run vid g fz) rc) (call-leaf die (bytes "frame at the end of a page")))
    (if (!= (call-leaf c_int (call-leaf c_memcmp g f fz)) 0) (call-leaf die (bytes "plan at the end of a page")))
    (if (!= (call-leaf w7_run vid h (- fz 1)) -1) (call-leaf die (bytes "frame that is one byte short")))
    (set! w (call-leaf frame_iv 4))
    (while (and (>= vid 14) (< i 3))
      (set! w_at (call-leaf tok (+ 10 i)))
      (set! n (call-leaf c_strlen w_at))
      (if (!= (call-leaf w7_parse_csv (call-leaf at_guard 0 w_at n) n w 0 (call-leaf at_guard 1 f (* w 8)) (* w 8)) w)
        (call-leaf die (bytes "list at the end of a page")))
      (set! i (+ i 1)))
    (return (if (= rc 0) (shl 1 vid) 0))))

;; A token of 1 to 8 digits that ends at the page.
(def- check_digits () -> i64
  (let ((num i64 (call-leaf alloc 9)) (sp i64 (call-leaf zalloc 8)) (u i64 (call-leaf zalloc 72)) (iv i64 (call-leaf zalloc 56)) (n i64 1))
    (call-leaf c_memset num 55 9)
    (while (< n 9)
      (call-leaf st32 (+ sp 4) n)
      (if (!= (call-leaf w7_parse_wire 1 4 (call-leaf at_guard 0 num n) n (call-leaf at_guard 1 sp 8) 8 (call-leaf at_guard 2 u 72) 72
                         (call-leaf at_guard 3 iv 56) 56) 0)
        (call-leaf die (bytes "number at the end of a page")))
      (set! n (+ n 1)))
    (call-leaf c_free num) (call-leaf c_free sp) (call-leaf c_free u) (call-leaf c_free iv)
    (return 0)))

;; No leaf reads or writes past its verb, tokens or frame, and a frame that is one byte short is refused.
(def- test_frames () -> i64
  (let ((seen i64 0) (c i64 0) (vid i64 0) (launches i64 0))
    (while (< c (call-leaf gget (offsetof G ncase)))
      (call-leaf fresh)
      (call-leaf gset (offsetof G next) (call-leaf gget (+ (offsetof G case_at) (* c 8))))
      (call-leaf gset (offsetof G ns) 0)
      (while (= (call-leaf next_req) 1)
        (set! vid (call-leaf check_verb))
        (set! launches 0)
        (if (>= vid 1) (set! launches (call-leaf ld64 (+ (call-leaf op_row vid) (call-leaf op_args)))))
        (if (!= launches 0) (if (= (call-leaf fill_frame vid) 1) (set! seen (bit-or seen (call-leaf check_frame vid))))))
      (set! c (+ c 1)))
    (if (!= seen 0xc1dc) (call-leaf die (bytes "a launch verb without an accepted frame")))
    (return (call-leaf check_digits))))

;; ---- Snapshot files ----

;; Operand i of the frame at f: a CUDA tensor of dtype dt.
(def- put_operand ((i i64) (dt i64) (numel i64) (dev i64)) -> i64
  (let ((p i64 (+ (call-leaf frame) (+ 168 (* i 24)))))
    (call-leaf st64 p (bit-or 3 (shl dt 8)))
    (call-leaf st64 (+ p 8) numel)
    (return (call-leaf st64 (+ p 16) dev))))
(def- put_iv ((i i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf frame) (+ 88 (* i 8))) v)))

;; Plan a snapshot with nd dirty rows and a dense tensor, and its file. Then check and apply the body of that file.
(def- check_file ((nd i64) (dn i64) (raw i64) (cp i64) (hdr i64) (sz i64) (sg i64) (body i64)) -> i64
  (let ((sf i64 (call-leaf snap_frame)) (af i64 (call-leaf apply_frame)) (f i64 (call-leaf frame)) (d i64 0) (g i64 0) (w i64 0)
        (h i64 0) (p i64 0) (s i64 0) (ns i64 0) (n i64 0) (i i64 1) (b i64 0) (size i64 0) (from i64 0) (which i64 0))
    (call-leaf clear_frame)
    (call-leaf put_iv 1 1) (call-leaf put_iv 2 4) (call-leaf put_iv 3 64) (call-leaf put_iv 4 1)
    (call-leaf put_operand 0 (call-leaf dt_bf16) 1024 1) (call-leaf put_operand 1 (call-leaf dt_f32) 16 2)
    (call-leaf put_operand 2 (call-leaf dt_i32) 4 3) (call-leaf put_operand 3 (call-leaf dt_i32) 1 4)
    (set! d (call-leaf at_guard 3 dn 24))
    (set! g (call-leaf at_guard 1 f sf))
    (set! w (+ g (* (call-leaf snap_word) 8)))
    (if (!= (call-leaf w7_plan_snap g sf d 24) 0) (call-leaf die (bytes "snapshot plan")))
    (if (!= (call-leaf ld64 (+ w 32)) 576) (call-leaf die (bytes "snapshot bytes")))
    (if (!= (call-leaf w7_snap_xfer g sf 4096 d 24 (call-leaf at_guard 0 cp 120) 120) 5) (call-leaf die (bytes "snapshot copies")))
    (set! h (call-leaf at_guard 0 hdr 80))
    (set! p (call-leaf at_guard 2 raw 576))
    (if (!= (call-leaf w7_snap_begin g sf d 24 h 80 sz 8) 0) (call-leaf die (bytes "snapshot header")))
    (call-leaf st32 p nd)
    (set! s (call-leaf at_guard 1 sz 8))
    (set! ns (call-leaf w7_plan_write h 80 s 8 p 576 4 sg 144))
    (if (!= ns (if (!= nd 0) 6 3)) (call-leaf die (bytes "snapshot segments")))
    (while (< i ns)
      (set! which (call-leaf ld64 (+ sg (* i 24))))
      (set! from (call-leaf ld64 (+ sg (+ (* i 24) 8))))
      (set! size (call-leaf ld64 (+ sg (+ (* i 24) 16))))
      (call-leaf c_memcpy (+ body n) (+ (cond ((= which 0) h) ((= which 1) s) (else p)) from) size)
      (set! n (+ n size))
      (set! i (+ i 1)))
    (call-leaf clear_frame)
    (call-leaf st64 (+ f 40) 16)
    (call-leaf put_iv 0 64) (call-leaf put_iv 1 1) (call-leaf put_iv 2 1)
    (call-leaf put_operand 0 (call-leaf dt_bf16) 1024 1) (call-leaf put_operand 1 (call-leaf dt_f32) 16 2)
    (set! g (call-leaf at_guard 2 f af))
    (set! w (+ g (* (call-leaf apply_word) 8)))
    (if (!= (call-leaf w7_apply_check g af d 24) 0) (call-leaf die (bytes "apply check")))
    (if (!= (call-leaf w7_apply_hdr g af h 80 (+ 80 n)) 1) (call-leaf die (bytes "apply header")))
    (if (!= (call-leaf ld64 w) (if (> nd 4) 4 nd)) (call-leaf die (bytes "dirty rows of the file")))
    (set! b (call-leaf at_guard 1 body n))
    (if (!= (call-leaf w7_apply_body g af h 80 b n d 24) 0) (call-leaf die (bytes "apply body")))
    (call-leaf st8 (+ b (- n 1)) (bit-xor (call-leaf ld8 (+ b (- n 1))) 1))
    (if (!= (call-leaf w7_apply_body g af h 80 b n d 24) -1) (call-leaf die (bytes "damaged body")))
    (if (!= (call-leaf w7_apply_xfer g af 4096 d 24 (call-leaf at_guard 0 cp 96) 96) (if (!= nd 0) 65539 65536)) (call-leaf die (bytes "apply copies")))
    (return 0)))
;; A snapshot, its file and its apply on buffers and frames that end at the page.
(def- test_file () -> i64
  (let ((dn i64 (call-leaf alloc 24)) (raw i64 (call-leaf alloc 4096)) (cp i64 (call-leaf zalloc 120)) (hdr i64 (call-leaf zalloc 80))
        (sz i64 (call-leaf zalloc 8)) (sg i64 (call-leaf alloc 144)) (body i64 (call-leaf alloc 1024)) (i i64 0))
    (call-leaf st64 dn 3) (call-leaf st64 (+ dn 8) 0x8000) (call-leaf st64 (+ dn 16) 16)
    (while (< i 4096) (call-leaf st8 (+ raw i) (+ (* i 29) 3)) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 6) (call-leaf check_file i dn raw cp hdr sz sg body) (set! i (+ i 1)))
    (call-leaf c_free dn) (call-leaf c_free raw) (call-leaf c_free cp) (call-leaf c_free hdr) (call-leaf c_free sz)
    (call-leaf c_free sg)
    (return (call-leaf c_free body))))

;; ---- Pages ----

(def- run_checks () -> i64
  (let ((pg i64 (call-leaf c_int (call-leaf c_getpagesize))) (room i64 0) (i i64 0) (m i64 0))
    (if (<= pg 0) (call-leaf die (bytes "page size")))
    (set! room (* (udiv (+ 8191 pg) pg) pg))
    (call-leaf gset (offsetof G pg) pg)
    (call-leaf gset (offsetof G room) room)
    (while (< i 4)
      (set! m (call-leaf c_mmap 0 (+ room pg) 3 (call-leaf map_flags) -1 0))
      (if (= m -1) (call-leaf die (bytes "mmap")))
      (if (!= (call-leaf c_int (call-leaf c_mprotect (+ m room) pg 0)) 0) (call-leaf die (bytes "mprotect")))
      (call-leaf gset (+ (offsetof G map) (* i 8)) m)
      (set! i (+ i 1)))
    (call-leaf test_frames)
    (call-leaf test_file)
    (call-leaf test_fp_traps)
    (set! i 0)
    (while (< i 4) (call-leaf c_munmap (call-leaf gget (+ (offsetof G map) (* i 8))) (+ room pg)) (set! i (+ i 1)))
    (return 0)))
