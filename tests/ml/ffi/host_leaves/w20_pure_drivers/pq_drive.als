;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_drive.als -- Part 3 of the Parquet and Arrow reader driver: requests,
;;; random sessions over intact and damaged files, one fault at every step, and files that no writer makes.

(extern-leaf c_fopen "fopen" ((path i64) (mode i64)) -> i64)
(extern-leaf c_fread "fread" ((p i64) (w i64) (n i64) (f i64)) -> i64)

;; Fields of the first open reader.
(def- rd_word ((off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf readers) off))))
(def- rd_id () -> i64 (return (call-leaf rd_word (offsetof Reader id))))

;; The verb PARQUET_x or ARROW_x in its own block. op: 0 open, 1 schema, 2 read a batch, 3 close.
(def- verb ((arrow i64) (op i64)) -> i64
  (call-leaf t_reset)
  (if (= arrow 1) (call-leaf t_s (bytes "ARROW")) (call-leaf t_s (bytes "PARQUET")))
  (cond
    ((= op 0) (call-leaf t_s (bytes "_OPEN")))
    ((= op 1) (call-leaf t_s (bytes "_SCHEMA")))
    ((= op 2) (call-leaf t_s (bytes "_READ_BATCH")))
    (else (call-leaf t_s (bytes "_CLOSE"))))
  (return (call-leaf t_dup)))

;; Hash and free every tensor of the last request.
(def- take_tensors () -> i64
  (let ((i i64 0) (p i64 0))
    (while (< i 256)
      (set! p (call-leaf ld64 (call-leaf slot_at i)))
      (if (!= p 0)
        (progn
          (call-leaf gset (offsetof G g_trace) (call-leaf mixb (call-leaf gget (offsetof G g_trace)) p
                                                   (call-leaf ld64 (call-leaf slot_bytes i))))
          (call-leaf h_free_slot 0 i)))
      (set! i (+ i 1)))
    (return 0)))

;; One request with the arguments in the block `rest`, which it frees. The trace takes in its reads, allocations, tensors,
;; reply, errno and FP flags.
(def- call ((arrow i64) (op i64) (rest i64)) -> i64
  (let ((v i64 (call-leaf verb arrow op)) (rc i64 0) (e i64 0) (flags i64 0))
    (call-leaf gset (offsetof G g_reads) 0) (call-leaf gset (offsetof G g_allocs) 0)
    (call-leaf st8 (call-leaf gat (offsetof G reply)) 0) (call-leaf gset (offsetof G g_reply_n) 0)
    (call-leaf set_errno 5555)
    (call-leaf c_feclearexcept 31)
    (set! rc (call-leaf pq_dispatch (call-leaf gget (offsetof G st)) 3 9 v rest))
    (set! e (call-leaf lds32 (call-leaf gat (offsetof G errno))))
    (if (= (call-leaf gget (offsetof G g_no_flags)) 0) (set! flags (call-leaf fp_flags)))
    (if (!= (bit-and rc 255) 1) (call-leaf die (bytes "the reader does not know the verb")))
    (call-leaf ev 9 e flags)
    (call-leaf gset (offsetof G g_trace) (call-leaf mixb (call-leaf gget (offsetof G g_trace))
                                             (call-leaf gat (offsetof G reply))
                                             (call-leaf gget (offsetof G g_reply_n))))
    (if (= (call-leaf reply_ok) 1)
      (call-leaf gset (offsetof G g_ok) (+ (call-leaf gget (offsetof G g_ok)) 1))
      (call-leaf gset (offsetof G g_bad) (+ (call-leaf gget (offsetof G g_bad)) 1)))
    (call-leaf take_tensors)
    (call-leaf c_free v)
    (return (call-leaf c_free rest))))
(def- open_file ((arrow i64)) -> i64 (return (call-leaf call arrow 0 (call-leaf cstr (bytes "2f78")))))
;; Schema or close request for reader id.
(def- call_id ((arrow i64) (op i64) (id i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_u id)
  (return (call-leaf call arrow op (call-leaf t_dup))))
;; Start the arguments of a read: reader, first row and row count. The caller appends the projections.
(def- read_args ((id i64) (row i64) (want i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_u id) (call-leaf t_byte 32) (call-leaf t_u row) (call-leaf t_byte 32)
  (return (call-leaf t_u want)))

;; ---- Projections ----

(def- mode_name ((m i64)) -> i64
  (return (cond
    ((= m 0) (call-leaf t_s (bytes "raw"))) ((= m 1) (call-leaf t_s (bytes "dense")))
    ((= m 2) (call-leaf t_s (bytes "prep")))
    ((= m 3) (call-leaf t_s (bytes "ids"))) ((= m 4) (call-leaf t_s (bytes "mod")))
    ((= m 5) (call-leaf t_s (bytes "murmur32")))
    ((= m 6) (call-leaf t_s (bytes "murmur128"))) (else (call-leaf t_s (bytes "xxh64"))))))
(def- comma_u ((v i64)) -> i64 (call-leaf t_byte 44) (return (call-leaf t_u v)))
(def- buckets () -> i64 (return (if (!= (call-leaf rnd 2) 0) 1024 1000003)))
;; The bits of a small integer as a double.
(def- dbl ((n i64)) -> i64 (return (f64->bits (i64->f64 n))))

;; Append a projection list that is usually valid for the open file with nc columns.
(def- proj ((nc i64)) -> i64
  (let ((k i64 (+ 1 (call-leaf rnd 4))) (i i64 0) (c i64 0) (ty i64 0) (ls i64 0) (m i64 0) (log i64 0) (norm i64 0))
    (if (= (call-leaf rnd 6) 0) (set! k nc))
    (while (< i k)
      (set! c (if (= k nc) i (call-leaf rnd nc)))
      (set! ty (call-leaf ld32 (+ (call-leaf readers) (+ (* c 96) 136))))
      (set! ls (call-leaf ld32 (+ (call-leaf readers) (+ (* c 96) 140))))
      (set! m (cond
                ((= ty 5) (+ 5 (call-leaf rnd 3)))
                ((!= ls 0) (+ 3 (call-leaf rnd 5)))
                ((>= ty 3) (call-leaf rnd 3))
                (else (call-leaf rnd 8))))
      (if (= (call-leaf rnd 200) 0) (set! m (call-leaf rnd 8)))
      (call-leaf t_byte 32) (call-leaf t_u c) (call-leaf t_byte 44) (call-leaf mode_name m)
      (set! log (call-leaf rnd 2))
      (set! norm (call-leaf rnd 3))
      (cond
        ((= m 2) ; 0.5, -50, 50, log, norm, 1, 2, 0.001
         (call-leaf comma_u 0x3FE0000000000000) (call-leaf comma_u 0xC049000000000000)
         (call-leaf comma_u 0x4049000000000000)
         (call-leaf comma_u (call-leaf dbl log)) (call-leaf comma_u (call-leaf dbl norm))
         (call-leaf comma_u 0x3FF0000000000000)
         (call-leaf comma_u 0x4000000000000000) (call-leaf comma_u 0x3F50624DD2F1A9FC))
        ((= m 4) (call-leaf comma_u (call-leaf buckets)))
        ((>= m 5) (call-leaf comma_u 17) (call-leaf comma_u (call-leaf buckets))))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Files ----

;; Columns and row counts of the file being written.
(def- cols_at () -> i64 (return (call-leaf gat (offsetof G file_cols))))
(def- rows_put ((group i64) (n i64)) -> i64 (return (call-leaf gset (+ (offsetof G file_rows) (* group 8)) n)))
(def- set_rows ((a i64) (b i64)) -> i64 (call-leaf rows_put 0 a) (return (call-leaf rows_put 1 b)))
;; Write nc columns in the given number of groups and make the result the file under test.
(def- write_file ((nc i64) (groups i64)) -> i64
  (call-leaf parquet (call-leaf f_out) (call-leaf cols_at) nc (call-leaf gat (offsetof G file_rows)) groups)
  (return (call-leaf use_file (call-leaf f_out))))

(def- quiet () -> i64
  (call-leaf gset (offsetof G g_eintr) 0) (call-leaf gset (offsetof G g_short) 0)
  (call-leaf gset (offsetof G g_eio_at) 0) (call-leaf gset (offsetof G g_eof_at) 0)
  (call-leaf gset (offsetof G g_oom_at) 0)
  (call-leaf gset (offsetof G g_slot_at) 0)
  (return 0))
(def- finish () -> i64
  (call-leaf pq_cleanup_owner (call-leaf gget (offsetof G st))) (call-leaf pq_cleanup)
  (call-leaf quiet)
  (if (!= (call-leaf gget (offsetof G g_live)) 0) (call-leaf die (bytes "the reader kept or lost a heap block")))
  (call-leaf gset (offsetof G g_all) (call-leaf mix (call-leaf gget (offsetof G g_all))
                                         (call-leaf gget (offsetof G g_trace))))
  (return 0))

(def- set_len ((n i64)) -> i64 (call-leaf gset (offsetof G g_len) n) (call-leaf set_size n) (return 0))
;; Take over a written file as the file under test, in a block of its exact size.
(def- use_file ((o i64)) -> i64
  (call-leaf c_free (call-leaf gget (offsetof G g_file)))
  (call-leaf gset (offsetof G g_file) (call-leaf dup (call-leaf ld64 o) (call-leaf ld64 (+ o (offsetof Out n)))))
  (call-leaf set_len (call-leaf ld64 (+ o (offsetof Out n))))
  (return (call-leaf drop_out o)))
;; Load tests/data/arrow/NAME, where the C string `name` includes the extension.
(def- slurp ((path i64)) -> i64
  (let ((o i64 (call-leaf load_out)) (mode i64 (call-leaf cstr (bytes "rb"))) (f i64 0) (b i64 (call-leaf alloc 4096))
        (n i64 1))
    (set! f (call-leaf c_fopen path mode))
    (if (= f 0) (call-leaf die (bytes "cannot open an Arrow sample")))
    (while (> n 0) (set! n (call-leaf c_fread b 1 4096 f)) (call-leaf put o b n))
    (call-leaf c_fclose f)
    (call-leaf use_file o)
    (call-leaf c_free b) (call-leaf c_free mode)
    (return (call-leaf c_free path))))
(def- slurp_name ((s (slice u8))) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "tests/data/arrow/")) (call-leaf t_s s)
  (return (call-leaf slurp (call-leaf t_dup))))

;; Flip or replace k bytes, half of the time near the footer. Sometimes cut the file short.
(def- mutate ((k i64)) -> i64
  (let ((from i64 0) (n i64 (call-leaf gget (offsetof G g_len))) (i i64 0) (at i64 0) (v i64 0))
    (if (= (call-leaf rnd 2) 0) (if (> n 600) (set! from (- n 600))))
    (while (< i k)
      (set! at (+ (call-leaf gget (offsetof G g_file)) (+ from (call-leaf rnd (- n from)))))
      (if (!= (call-leaf rnd 3) 0)
        (set! v (bit-xor (call-leaf ld8 at) (shl 1 (call-leaf rnd 8))))
        (set! v (call-leaf rnd 256)))
      (call-leaf st8 at v)
      (set! i (+ i 1)))
    (if (= (call-leaf rnd 12) 0) (call-leaf gset (offsetof G g_len) (call-leaf rnd (+ n 1))))
    (return 0)))

;; ---- Random sessions ----

;; base + rnd(span) with probability 1/one_in, otherwise 0.
(def- maybe ((one_in i64) (base i64) (span i64)) -> i64
  (if (!= (call-leaf rnd one_in) 0) (return 0))
  (return (+ base (call-leaf rnd span))))
;; New faults before a read of the session, and now and then another file size.
(def- read_faults () -> i64
  (call-leaf gset (offsetof G g_eio_at) (call-leaf maybe 8 1 4))
  (call-leaf gset (offsetof G g_eof_at) (call-leaf maybe 8 1 4))
  (call-leaf gset (offsetof G g_oom_at) (call-leaf maybe 5 1 12))
  (call-leaf gset (offsetof G g_slot_at) (call-leaf maybe 9 1 4))
  (call-leaf set_size (- (call-leaf gget (offsetof G g_len)) (if (= (call-leaf rnd 40) 0) 1 0)))
  (return 0))
(def- row_count () -> i64
  (if (= (call-leaf rnd 3) 0) (return (+ 1 (call-leaf rnd 4))))
  (if (!= (call-leaf rnd 4) 0) (return (+ 1 (call-leaf rnd 900))))
  (return (+ 1 (call-leaf rnd 1048576))))

;; Read a file in an order drawn from the seed: scans, seeks, tiny and large batches, with faults.
(def- session ((arrow i64) (reads i64) (faults i64)) -> i64
  (let ((id i64 0) (rows i64 0) (row i64 0) (nc i64 0) (i i64 0) (want i64 0))
    (call-leaf gset (offsetof G g_trace) 1) (call-leaf set_size (call-leaf gget (offsetof G g_len)))
    (call-leaf quiet)
    (if (= faults 1)
      (progn
        (call-leaf gset (offsetof G g_eintr) (call-leaf maybe 3 2 3))
        (call-leaf gset (offsetof G g_short) (call-leaf maybe 3 1 3))
        (call-leaf gset (offsetof G g_eio_at) (call-leaf maybe 6 1 8))
        (call-leaf gset (offsetof G g_eof_at) (call-leaf maybe 6 1 8))
        (call-leaf gset (offsetof G g_oom_at) (call-leaf maybe 6 1 8))))
    (call-leaf open_file arrow)
    (if (= (call-leaf reply_ok) 1)
      (progn
        (set! id (call-leaf reply_num))
        (set! rows (call-leaf rd_word (offsetof Reader rows)))
        (set! nc (call-leaf rd_word (offsetof Reader cols)))
        (call-leaf call_id arrow 1 id)
        (while (and (< i reads) (!= nc 0))
          (if (= faults 1) (call-leaf read_faults))
          (set! want (call-leaf row_count))
          (if (= (call-leaf rnd 4) 0)
            (set! row (call-leaf rnd (+ rows 2)))
            (if (u> row rows) (set! row (call-leaf rnd (+ rows 2)))))
          (if (= (call-leaf rnd 3) 0) ; no room to keep another dictionary
            (call-leaf st64 (+ (call-leaf readers) (offsetof Reader dict_used)) 16777216))
          (call-leaf read_args id row want)
          (call-leaf proj nc)
          (call-leaf call arrow 2 (call-leaf t_dup))
          (if (= (call-leaf reply_ok) 1) (set! row (+ row (call-leaf reply_num))))
          (set! i (+ i 1)))
        (call-leaf call_id arrow 3 id)))
    (return (call-leaf finish))))

;; Fill entry k of the column array with a random column.
(def- rcol ((c i64) (k i64)) -> i64
  (let ((ty i64 (+ 1 (call-leaf rnd 5))) (rep i64 0) (dict i64 0) (v2 i64 0) (codec i64 0) (crc i64 0) (page i64 5000)
        (n i64 12)
        (nulls i64 0) (packed i64 0) (uniq i64 0) (index i64 0))
    (set! rep (call-leaf rnd (if (or (= ty 3) (= ty 4)) 2 5)))
    (set! dict (call-leaf rnd 3)) (set! v2 (call-leaf rnd 2)) (set! codec (call-leaf rnd 2))
    (set! crc (call-leaf rnd 2))
    (if (!= (call-leaf rnd 3) 0) (set! page (+ 1 (call-leaf rnd 400))))
    (if (= (call-leaf rnd 4) 0) (set! n (if (!= (call-leaf rnd 8) 0) 300 3000)))
    (set! nulls (if (= (call-leaf rnd 5) 0) 1 0))
    (set! packed (call-leaf rnd 4))
    (set! uniq (+ 1 (call-leaf rnd 300)))
    (set! index (if (= (call-leaf rnd 8) 0) 1 0))
    (return (call-leaf col_set c k ty rep dict v2 codec crc page n nulls packed uniq index))))

;; Append the extension of Arrow sample number a. Samples 1, 11 and 16 have no stream form.
(def- arrow_sample ((a i64)) -> i64
  (let ((stream i64 (call-leaf rnd 2)))
    (call-leaf t_reset)
    (call-leaf t_s (bytes "tests/data/arrow/"))
    (cond
      ((= a 0) (call-leaf t_s (bytes "ints"))) ((= a 1) (call-leaf t_s (bytes "multi")))
      ((= a 2) (call-leaf t_s (bytes "floats")))
      ((= a 3) (call-leaf t_s (bytes "bools"))) ((= a 4) (call-leaf t_s (bytes "strings")))
      ((= a 5) (call-leaf t_s (bytes "nulls"))) ((= a 6) (call-leaf t_s (bytes "lists")))
      ((= a 7) (call-leaf t_s (bytes "temporal"))) ((= a 8) (call-leaf t_s (bytes "decimals")))
      ((= a 9) (call-leaf t_s (bytes "empty"))) ((= a 10) (call-leaf t_s (bytes "structs")))
      ((= a 11) (call-leaf t_s (bytes "v4"))) ((= a 12) (call-leaf t_s (bytes "meta")))
      ((= a 13) (call-leaf t_s (bytes "big")))
      ((= a 14) (call-leaf t_s (bytes "dicts"))) ((= a 15) (call-leaf t_s (bytes "deep")))
      (else (call-leaf t_s (bytes "ints_lz4"))))
    (call-leaf t_s (bytes ".arrow"))
    (if (and (!= stream 0) (!= a 1) (!= a 11) (!= a 16)) (call-leaf t_byte 115))
    (return (call-leaf slurp (call-leaf t_dup)))))

;; Random files number from to to - 1: a quarter Arrow samples, the others written here, some of them damaged.
(def- files ((from i64) (to i64)) -> i64
  (let ((c i64 (call-leaf cols_at)) (s i64 from) (nc i64 0) (groups i64 0) (i i64 0) (n i64 0))
    (while (u< s to)
      (call-leaf gset (offsetof G g_rng) (+ (* s 1000003) 17))
      (if (= (urem s 4) 3)
        (progn
          (call-leaf arrow_sample (call-leaf rnd 17))
          (call-leaf mutate (call-leaf rnd 3))
          (call-leaf session 1 6 (call-leaf rnd 2)))
        (progn
          (set! nc (+ 1 (call-leaf rnd (if (!= (call-leaf rnd 4) 0) 4 16))))
          (set! groups (+ 1 (call-leaf rnd 3)))
          (set! i 0) (while (< i nc) (call-leaf rcol c i) (set! i (+ i 1)))
          (set! i 0)
          (while (< i groups)
            (set! n 0)
            (if (!= (call-leaf rnd 8) 0) (set! n (+ 1 (call-leaf rnd (if (!= (call-leaf rnd 3) 0) 2000 20)))))
            (call-leaf rows_put i n)
            (set! i (+ i 1)))
          (call-leaf gset (offsetof G g_lie) (if (= (urem s 4) 2) 1 0))
          (call-leaf write_file nc groups)
          (call-leaf gset (offsetof G g_lie) 0)
          (if (= (urem s 4) 1) (call-leaf mutate (call-leaf rnd 4)))
          (call-leaf session 0 14 (urem s 2))))
      (set! s (+ s 1)))
    (return 0)))

;; ---- One fault at every step ----

;; Open, scan and close with one fault at step k: kind 0 failed read, 1 end of file, 2 failed allocation, 3 failed tensor,
;; 4 none. flip is the address of a byte that changes after the file was indexed, or 0. Returns 1 once k is past the last step.
(def- scan ((arrow i64) (cols i64) (kind i64) (k i64) (flip i64)) -> i64
  (let ((fired i64 0) (op i64 0))
    (call-leaf gset (offsetof G g_trace) 1) (call-leaf quiet)
    (while (< op 4)
      (call-leaf gset (offsetof G g_eio_at) (if (= kind 0) k 0))
      (call-leaf gset (offsetof G g_eof_at) (if (= kind 1) k 0))
      (call-leaf gset (offsetof G g_oom_at) (if (= kind 2) k 0))
      (call-leaf gset (offsetof G g_slot_at) (if (= kind 3) k 0))
      (if (= op 0)
        (call-leaf open_file arrow)
        (progn
          (call-leaf read_args (call-leaf rd_id) (- (* op 7) 7) 7)
          (call-leaf t_z cols)
          (call-leaf call arrow 2 (call-leaf t_dup))))
      (if (and (= op 0) (!= flip 0)) (call-leaf st8 flip (bit-xor (call-leaf ld8 flip) (shl 1 (urem k 8)))))
      (cond
        ((< kind 2) (if (>= (call-leaf gget (offsetof G g_reads)) k) (set! fired 1)))
        ((= kind 2) (if (>= (call-leaf gget (offsetof G g_allocs)) k) (set! fired 1)))
        ((= kind 3) (if (= (call-leaf gget (offsetof G g_slot_at)) 0) (set! fired 1))))
      (if (= (call-leaf rd_id) 0) (break))
      (set! op (+ op 1)))
    (call-leaf finish)
    (return (- 1 fired))))

;; Open, scan and close without a fault.
(def- scan_once ((arrow i64) (columns (slice u8))) -> i64
  (let ((cols i64 (call-leaf cstr columns)))
    (call-leaf scan arrow cols 4 0 0)
    (return (call-leaf c_free cols))))

;; Fail every read, end the file at every read, fail every allocation and tensor. Change every byte after the open.
;; Then cut the file at every length.
(def- sweep ((arrow i64) (columns (slice u8))) -> i64
  (let ((cols i64 (call-leaf cstr columns)) (kind i64 0) (k i64 0) (i i64 0)
        (n i64 (call-leaf gget (offsetof G g_len))) (was i64 0) (at i64 0))
    (while (< kind 4)
      (set! k 1)
      (while (= (call-leaf scan arrow cols kind k 0) 0)
        (if (>= k 200) (call-leaf die (bytes "a fault still fires after 200 steps")))
        (set! k (+ k 1)))
      (set! kind (+ kind 1)))
    (while (< i n)
      (set! at (+ (call-leaf gget (offsetof G g_file)) i))
      (set! was (call-leaf ld8 at))
      (call-leaf scan arrow cols 4 (urem i 8) at)
      (call-leaf st8 at was)
      (set! i (+ i 1)))
    (while (> n 0)
      (call-leaf gset (offsetof G g_len) (- n 1))
      (if (= (urem n 2) 1) (call-leaf set_size (- n 1)))
      (if (!= (call-leaf gget (offsetof G g_size)) 0) (call-leaf scan arrow cols 0 0 0))
      (set! n (- n 1)))
    (return (call-leaf c_free cols))))

;; ---- Files that no writer makes ----

;; Bytes after the end mark of a stream: zeros, another mark, garbage and a copy of its first message.
(def- trailers () -> i64
  (call-leaf slurp_name (bytes "ints.arrows"))
  (let ((n i64 (call-leaf gget (offsetof G g_len))) (f i64 (call-leaf gget (offsetof G g_file))) (k i64 1) (kind i64 0)
        (i i64 0) (b i64 0) (g i64 0))
    (while (<= k 400)
      (set! kind 0)
      (while (< kind 4)
        (set! g (call-leaf alloc (+ n k)))
        (call-leaf c_memcpy g f n)
        (set! i 0)
        (while (< i k)
          (set! b (cond
                    ((= kind 0) 0)
                    ((= kind 1) (if (< (urem i 8) 4) 255 0))
                    ((= kind 2) (+ (* i 37) 1))
                    (else (call-leaf ld8 (+ f i)))))
          (call-leaf st8 (+ g (+ n i)) b)
          (set! i (+ i 1)))
        (call-leaf gset (offsetof G g_file) g)
        (call-leaf set_len (+ n k))
        (call-leaf scan_once 1 (bytes " 0,ids"))
        (call-leaf c_free g)
        (set! kind (+ kind 1)))
      (set! k (+ k (if (< k 24) 1 47))))
    (call-leaf gset (offsetof G g_file) f)
    (call-leaf gset (offsetof G g_len) n)
    (return 0)))

;; Metadata of exactly 64 MiB is read and parsed. One byte more is rejected before it is read. Case i: two sizes each for
;; Parquet, Arrow files and Arrow streams.
(def- limit_case ((i i64) (magic (slice u8))) -> i64
  (let ((o i64 (call-leaf zalloc 70000000)) (size i64 70000000) (k i64 (len magic)) (j i64 0) (over i64 (bit-and i 1))
        (long i64 0))
    (while (< j k)
      (call-leaf st8 (+ o j) (at magic j)) (call-leaf st8 (+ o (+ (- size k) j)) (at magic j))
      (set! j (+ j 1)))
    (call-leaf st32 (if (> k 0) (+ o (- size (+ k 4))) o) (+ 67108864 over))
    (call-leaf c_free (call-leaf gget (offsetof G g_file)))
    (call-leaf gset (offsetof G g_file) o)
    (call-leaf set_len size)
    (call-leaf quiet) (call-leaf gset (offsetof G g_trace) 1)
    (call-leaf open_file (if (< i 2) 0 1))
    (set! long (call-leaf has_text (call-leaf gat (offsetof G reply)) (bytes "64 MiB")))
    (if (or (!= (call-leaf ld8 (call-leaf gat (offsetof G reply))) 69) (!= long over))
      (call-leaf die (bytes "wrong answer to metadata of about 64 MiB")))
    (if (and (<= (call-leaf gget (offsetof G g_reads)) 2) (!= k 0) (= over 0))
      (call-leaf die (bytes "metadata of 64 MiB was not read")))
    (return (call-leaf finish))))
(def- limits () -> i64
  (let ((e i64 0))
    (while (< e 2) (call-leaf limit_case e (bytes "PAR1")) (set! e (+ e 1)))
    (while (< e 4) (call-leaf limit_case e (bytes "ARROW1")) (set! e (+ e 1)))
    (while (< e 6)
      (call-leaf limit_case e (bytes ""))
      (set! e (+ e 1)))
    (return 0)))

;; A projection of column 0: 0 its cells as they are, 1 as integers, 2 their hashes.
(def- column_0 ((k i64)) -> i64
  (if (= k 0) (return (call-leaf cstr (bytes "0,raw"))))
  (if (= k 1) (return (call-leaf cstr (bytes "0,ids"))))
  (return (call-leaf cstr (bytes "0,xxh64,1,97"))))
;; Write a file of the first column with the current oddities and read it. Returns the accepted requests.
(def- odd_file ((rows i64) (want i64) (k i64)) -> i64
  (let ((cols i64 (call-leaf column_0 k)) (ok i64 (call-leaf gget (offsetof G g_ok))) (i i64 0))
    (call-leaf gset (offsetof G g_rng) 9)
    (call-leaf set_rows rows 0)
    (call-leaf write_file 1 1)
    (call-leaf quiet) (call-leaf gset (offsetof G g_trace) 1)
    (call-leaf open_file 0)
    (if (= (call-leaf reply_ok) 1)
      (while (< i 3)
        (call-leaf read_args (call-leaf rd_id) (udiv (* (cond ((= i 0) 0) ((= i 1) 1) (else 5)) rows) 6) want)
        (call-leaf t_byte 32) (call-leaf t_z cols)
        (call-leaf call 0 2 (call-leaf t_dup))
        (set! i (+ i 1))))
    (call-leaf finish)
    (call-leaf c_free cols)
    (return (- (call-leaf gget (offsetof G g_ok)) ok))))

;; Page headers larger than the first 4 KiB that are read while more than 1 MiB is left.
(def- long_headers () -> i64
  (let ((i i64 0) (c i64 (call-leaf cols_at)))
    (while (< i 6)
      (call-leaf gset (offsetof G odd_pad) (cond ((= i 0) 0) ((= i 1) 3000) ((= i 2) 4090) ((= i 3) 5000)
                                             ((= i 4) 9000) (else 70000)))
      (call-leaf col_set c 0 2 0 0 0 0 0 90000 0 0 0 0 0)
      (if (!= (call-leaf odd_file 180000 5000 1) 4) (call-leaf die (bytes "integers behind long page headers")))
      (call-leaf col_set c 0 5 0 0 0 0 0 20000 60 0 0 0 0)
      (if (!= (call-leaf odd_file 60000 900 2) 4) (call-leaf die (bytes "strings behind long page headers")))
      (set! i (+ i 1)))
    (call-leaf gset (offsetof G odd_pad) 0)
    (return 0)))

;; Null and row count offsets of V2 case k.
(def- v2_totals ((k i64)) -> i64
  (call-leaf gset (offsetof G odd_nulls) (cond ((= k 1) 1) ((= k 2) -1) (else 0)))
  (call-leaf gset (offsetof G odd_rows) (cond ((= k 3) 1) ((= k 4) -1) ((= k 5) 40) (else 0)))
  (return 0))
;; False dictionary offsets, column counts and V2 totals.
(def- false_claims () -> i64
  (let ((k i64 0) (rep i64 0) (c i64 (call-leaf cols_at)))
    (call-leaf col_set c 0 2 0 0 0 0 0 50 0 0 0 0 0)
    (while (< k 5) ; 0 means no dictionary
      (call-leaf gset (offsetof G odd_dict_at) k)
      (if (!= (call-leaf odd_file 200 60 0) (if (= k 0) 4 1)) (call-leaf die (bytes "false dictionary offset")))
      (set! k (+ k 1)))
    (call-leaf gset (offsetof G odd_dict_at) -1)
    (call-leaf gset (offsetof G odd_chunks) 1) ; a row group that lists one column more, with and without its chunk
    (call-leaf gset (offsetof G odd_copies) 0)
    (if (!= (call-leaf odd_file 200 60 0) 0) (call-leaf die (bytes "missing column chunk")))
    (call-leaf gset (offsetof G odd_copies) 1)
    (if (!= (call-leaf odd_file 200 60 0) 0) (call-leaf die (bytes "extra column chunk")))
    (call-leaf gset (offsetof G odd_copies) 0) (call-leaf gset (offsetof G odd_chunks) 0)
    (set! k 0)
    (while (< k 6) ; V2 pages that claim nulls or other row counts
      (set! rep 0)
      (while (< rep 2)
        (call-leaf v2_totals k)
        (call-leaf col_set c 0 2 rep 0 1 0 0 50 0 0 0 0 0)
        (if (!= (call-leaf odd_file 200 60 0) (if (= k 0) 4 1)) (call-leaf die (bytes "V2 totals of integers")))
        (call-leaf col_set c 0 5 rep 0 1 0 0 50 9 0 0 0 0)
        (if (!= (call-leaf odd_file 200 60 2) (if (= k 0) 4 1)) (call-leaf die (bytes "V2 totals of strings")))
        (set! rep (+ rep 1)))
      (set! k (+ k 1)))
    (return (call-leaf v2_totals 0))))

;; With little read-ahead, pages past the buffered input show where a window resumes: go on, go back a little and start again.
(def- resumed_windows () -> i64
  (let ((c i64 (call-leaf cols_at)) (row i64 0) (i i64 0) (want i64 0) (how i64 0))
    (call-leaf col_set c 0 5 0 0 0 0 0 700 60 0 0 0 0)
    (call-leaf col_set c 1 2 2 0 0 0 0 900 0 0 0 0 0)
    (call-leaf set_rows 70000 0)
    (call-leaf gset (offsetof G g_rng) 4)
    (call-leaf write_file 2 1)
    (call-leaf quiet) (call-leaf gset (offsetof G g_trace) 1)
    (call-leaf open_file 0)
    (while (< i 160)
      (set! want (+ 1 (call-leaf rnd (if (!= (urem i 3) 0) 300 3000))))
      (if (> i 0) (call-leaf st64 (+ (call-leaf readers) (offsetof Reader prefetch_cap)) 100000))
      (call-leaf read_args (call-leaf rd_id) row want)
      (call-leaf t_byte 32)
      (if (!= (urem (udiv i 40) 2) 0) (call-leaf t_s (bytes "1,ids")) (call-leaf t_s (bytes "0,xxh64,1,97")))
      (call-leaf call 0 2 (call-leaf t_dup))
      (set! how (call-leaf rnd 5))
      (cond
        ((= how 0) (set! row (- row (if (< row want) row (call-leaf rnd want)))))
        ((!= how 1) (set! row (+ row want))))
      (if (>= row 69000)
        (set! row (call-leaf rnd 60000))
        (if (= (call-leaf rnd 40) 0) (set! row (call-leaf rnd 60000))))
      (set! i (+ i 1)))
    (return (call-leaf finish))))

(def- sweeps () -> i64
  (let ((c i64 (call-leaf cols_at)))
    (call-leaf col_set c 0 5 0 0 0 1 1 9 12 0 0 0 0)
    (call-leaf col_set c 1 1 4 1 1 0 0 5 0 0 1 9 0)
    (call-leaf col_set c 2 4 1 0 0 0 0 30 0 0 0 0 0)
    (call-leaf col_set c 3 5 3 2 0 0 0 8 9 0 0 3 0)
    (call-leaf set_rows 17 6)
    (call-leaf gset (offsetof G g_rng) 5)
    (call-leaf write_file 4 2)
    (call-leaf sweep 0 (bytes " 0,xxh64,1,97 1,ids 2,dense 3,murmur32,1,97"))
    (call-leaf slurp_name (bytes "multi.arrow")) (call-leaf sweep 1 (bytes " 0,raw 2,xxh64,1,97 3,ids"))
    (call-leaf slurp_name (bytes "strings.arrows")) (call-leaf sweep 1 (bytes " 1,xxh64,1,97"))
    (call-leaf limits) (call-leaf trailers)
    (call-leaf long_headers) (call-leaf false_claims)
    (return (call-leaf resumed_windows))))

;; Entry point: MODE FROM TO [no-flags] [PROBES]. MODE is a string of letters: g puts every heap block of the reader
;; before an unreadable page, p enters the programs with damaged records, and v allows for Valgrind, which keeps no FP flags.
;; FROM = TO = 0 selects the sweeps.
(def h_main ((argc i64) (argv i64)) -> i64
  (let ((n i64 (call-leaf c_int argc)) (mode i64 0) (from i64 0) (to i64 0))
    (if (< n 4) (call-leaf die (bytes "usage: MODE FROM TO [no-flags] [PROBES]")))
    (set! mode (call-leaf ld64 (+ argv 8)))
    (set! from (call-leaf parse_u (call-leaf ld64 (+ argv 16))))
    (set! to (call-leaf parse_u (call-leaf ld64 (+ argv 24))))
    (call-leaf gset (offsetof G fill) (- 1 (call-leaf has_text mode (bytes "v"))))
    (call-leaf gset (offsetof G g_map_flags) 0x22) ; MAP_PRIVATE | MAP_ANONYMOUS on Linux
    (call-leaf gset (offsetof G odd_dict_at) -1)
    (call-leaf gset (offsetof G g_seed) 1)
    (call-leaf open_env)
    (call-leaf gset (offsetof G g_page) (call-leaf c_int (call-leaf c_getpagesize)))
    (if (= (call-leaf has_text mode (bytes "g")) 1) (call-leaf gset (offsetof G g_guard) 1))
    (if (= (call-leaf has_text mode (bytes "p")) 1)
      (progn
        (call-leaf probe_start)
        (if (> n 5) (call-leaf gset (offsetof G g_probe) (call-leaf parse_u (call-leaf ld64 (+ argv 40)))))))
    (cond
      ((> n 4) (call-leaf gset (offsetof G g_no_flags) 1))
      ((= (call-leaf has_text mode (bytes "v")) 0) (call-leaf learn_flags)))
    (if (!= to 0) (call-leaf files from to) (call-leaf sweeps))
    (call-leaf t_reset)
    (call-leaf t_s (bytes "PQ ok=")) (call-leaf t_u (call-leaf gget (offsetof G g_ok)))
    (call-leaf t_s (bytes " bad=")) (call-leaf t_u (call-leaf gget (offsetof G g_bad)))
    (call-leaf t_s (bytes " digest=")) (call-leaf t_x16 (call-leaf gget (offsetof G g_all))) (call-leaf t_byte 10)
    (call-leaf t_out 1)
    (call-leaf c_free (call-leaf gget (offsetof G g_file))) (call-leaf c_free (call-leaf gget (offsetof G st)))
    (return 0)))
