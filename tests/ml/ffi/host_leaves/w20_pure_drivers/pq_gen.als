;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_gen.als -- Part 2 of the Parquet and Arrow reader driver: a small Parquet
;;; writer that produces every encoding, level layout and codec the reader accepts, from a seed.

;; A growing byte string: address, length, capacity. Each use in the writer has a record of its own, which is all zeros while
;; the string is empty. Functions take the address of a record, because the IR verifier follows every path of a local buffer.
(struct-layout Out (p u64) (n u64) (cap u64))
(def- out_at ((k i64)) -> i64 (return (+ (call-leaf gat (offsetof G outs)) (* k (sizeof Out)))))
(def- f_out () -> i64 (return (call-leaf out_at 0)))      ; the file
(def- meta_out () -> i64 (return (call-leaf out_at 1)))   ; its footer
(def- groups_out () -> i64 (return (call-leaf out_at 2))) ; the row groups of the footer
(def- group_out () -> i64 (return (call-leaf out_at 3)))  ; the columns of one group
(def- body_out () -> i64 (return (call-leaf out_at 4)))   ; the stored bytes of a page
(def- raw_out () -> i64 (return (call-leaf out_at 5)))    ; the part of a page that may be compressed
(def- head_out () -> i64 (return (call-leaf out_at 6)))   ; a page header
(def- vals_out () -> i64 (return (call-leaf out_at 7)))   ; the values of a data page
(def- levs_out () -> i64 (return (call-leaf out_at 8)))   ; the levels of a data page
(def- runs_out () -> i64 (return (call-leaf out_at 9)))   ; one kind of level
(def- lead_out () -> i64 (return (call-leaf out_at 10)))  ; the contents of a dictionary or index page
(def- none_out () -> i64 (return (call-leaf out_at 11)))  ; always empty
(def- load_out () -> i64 (return (call-leaf out_at 12)))  ; a sample file

(def- rnd ((n i64)) -> i64
  (let ((x i64 0))
    (call-leaf gset (offsetof G g_rng) (+ (* (call-leaf gget (offsetof G g_rng)) 6364136223846793005)
                                          1442695040888963407))
    (set! x (call-leaf gget (offsetof G g_rng)))
    (set! x (* (bit-xor x (shr x 33)) 0xff51afd7ed558ccd))
    (set! x (bit-xor x (shr x 33)))
    (if (= n 0) (return x))
    (return (urem x n))))

;; ---- Appending ----

(def- room ((o i64) (n i64)) -> i64
  (let ((need i64 (+ (call-leaf ld64 (+ o (offsetof Out n))) n)))
    (if (u> need (call-leaf ld64 (+ o (offsetof Out cap))))
      (progn
        (call-leaf st64 (+ o (offsetof Out cap)) (+ (* need 2) 64))
        (call-leaf st64 o (call-leaf c_realloc (call-leaf ld64 o) (call-leaf ld64 (+ o (offsetof Out cap)))))
        (if (= (call-leaf ld64 o) 0) (call-leaf die (bytes "writer realloc")))))
    (return (+ (call-leaf ld64 o) (call-leaf ld64 (+ o (offsetof Out n)))))))
(def- put ((o i64) (p i64) (n i64)) -> i64
  (if (= n 0) (return 0))
  (call-leaf c_memcpy (call-leaf room o n) p n)
  (call-leaf st64 (+ o (offsetof Out n)) (+ (call-leaf ld64 (+ o (offsetof Out n))) n))
  (return 0))
(def- put_out ((o i64) (s i64)) -> i64
  (return (call-leaf put o (call-leaf ld64 s) (call-leaf ld64 (+ s (offsetof Out n))))))
(def- byte ((o i64) (b i64)) -> i64
  (call-leaf st8 (call-leaf room o 1) b)
  (call-leaf st64 (+ o (offsetof Out n)) (+ (call-leaf ld64 (+ o (offsetof Out n))) 1))
  (return 0))
;; The low w bytes of v, least significant first.
(def- put_le ((o i64) (v i64) (w i64)) -> i64
  (while (> w 0) (call-leaf byte o v) (set! v (shr v 8)) (set! w (- w 1)))
  (return 0))
(def- put_lit ((o i64) (s (slice u8))) -> i64
  (let ((i i64 0)) (while (< i (len s)) (call-leaf byte o (at s i)) (set! i (+ i 1))) (return 0)))
(def- drop_out ((o i64)) -> i64
  (call-leaf c_free (call-leaf ld64 o))
  (call-leaf st64 o 0) (call-leaf st64 (+ o (offsetof Out n)) 0) (call-leaf st64 (+ o (offsetof Out cap)) 0)
  (return 0))

(def- var ((o i64) (v i64)) -> i64
  (while (u> v 127) (call-leaf byte o (bit-or (bit-and v 127) 128)) (set! v (shr v 7)))
  (return (call-leaf byte o v)))
(def- zig ((o i64) (v i64)) -> i64
  (return (call-leaf var o (bit-xor (shl v 1) (sar v 63)))))
;; A Thrift compact field: id delta d, type t, and the value of an integer.
(def- fld ((o i64) (d i64) (ty i64) (v i64)) -> i64
  (call-leaf byte o (bit-or (shl d 4) ty))
  (if (or (= ty 5) (= ty 6)) (call-leaf zig o v))
  (return 0))
(def- name ((o i64) (s (slice u8))) -> i64
  (call-leaf var o (len s))
  (return (call-leaf put_lit o s)))
;; Column name c0 to c99.
(def- col_name ((o i64) (k i64)) -> i64
  (call-leaf var o (if (< k 10) 2 3))
  (call-leaf byte o 99)
  (if (>= k 10) (call-leaf byte o (+ 48 (udiv k 10))))
  (return (call-leaf byte o (+ 48 (urem k 10)))))

(def- crc ((s i64)) -> i64
  (let ((c i64 0xffffffff) (i i64 0) (b i64 0) (n i64 (call-leaf ld64 (+ s (offsetof Out n))))
        (p i64 (call-leaf ld64 s)))
    (while (< i n)
      (set! c (bit-xor c (call-leaf ld8 (+ p i))))
      (set! b 0)
      (while (< b 8)
        (set! c (bit-xor (shr c 1) (bit-and 0xEDB88320 (- 0 (bit-and c 1)))))
        (set! b (+ b 1)))
      (set! i (+ i 1)))
    (return (bit-xor c 0xffffffff))))

;; ---- Encodings ----

(def- w32 ((v i64) (i i64)) -> i64 (return (call-leaf ld32 (+ v (* i 4)))))

;; Hybrid runs of the n 32-bit values at v: repeated runs where they are long enough, otherwise packed groups of eight.
(def- runs ((o i64) (v i64) (n i64) (w i64) (packed i64)) -> i64
  (let ((i i64 0) (k i64 0) (g i64 0) (acc i64 0) (have i64 0) (j i64 0) (first i64 0))
    (while (< i n)
      (set! first (call-leaf w32 v i))
      (set! k 1)
      (while (and (< (+ i k) n) (= (call-leaf w32 v (+ i k)) first)) (set! k (+ k 1)))
      (if (or (= packed 0) (and (= packed 2) (>= k 8)))
        (progn
          (call-leaf var o (shl k 1))
          (call-leaf put_le o first (shr (+ w 7) 3))
          (set! i (+ i k))
          (continue)))
      (set! g (if (= packed 1) (udiv (+ (- n i) 7) 8) 1))
      (call-leaf var o (bit-or (shl g 1) 1))
      (set! acc 0) (set! have 0) (set! j 0)
      (while (< j (* g 8))
        (if (< (+ i j) n) (set! acc (bit-or acc (shl (call-leaf w32 v (+ i j)) have))))
        (set! have (+ have w))
        (while (>= have 8) (call-leaf byte o acc) (set! acc (shr acc 8)) (set! have (- have 8)))
        (set! j (+ j 1)))
      (set! i (+ i (* g 8)))
      (if (> i n) (set! i n)))
    (return 0)))

;; Snappy literals for the m bytes at p, at most 300 at a time.
(def- literals ((o i64) (p i64) (left i64)) -> i64
  (let ((m i64 0))
    (while (> left 0)
      (set! m (if (< left 300) left 300))
      (cond
        ((<= m 60) (call-leaf byte o (shl (- m 1) 2)))
        ((<= m 256) (call-leaf byte o 240) (call-leaf byte o (- m 1)))
        (else (call-leaf byte o 244) (call-leaf byte o (- m 1)) (call-leaf byte o (shr (- m 1) 8))))
      (call-leaf put o p m)
      (set! p (+ p m))
      (set! left (- left m)))
    (return 0)))
;; Length of the match of p[i..n) with the bytes eight before it, at most 60.
(def- match_len ((p i64) (i i64) (n i64)) -> i64
  (let ((k i64 0))
    (if (< i 8) (return 0))
    (while (and (< (+ i k) n) (< k 60) (= (call-leaf ld8 (+ p (+ i k))) (call-leaf ld8 (- (+ p (+ i k)) 8))))
      (set! k (+ k 1)))
    (return k)))
(def- snappy ((o i64) (s i64)) -> i64
  (let ((p i64 (call-leaf ld64 s)) (n i64 (call-leaf ld64 (+ s (offsetof Out n)))) (lit i64 0) (i i64 0) (k i64 0))
    (call-leaf var o n)
    (while (<= i n)
      (set! k (call-leaf match_len p i n))
      (if (or (>= k 6) (= i n))
        (progn
          (call-leaf literals o (+ p lit) (- i lit))
          (if (= i n) (break))
          (call-leaf byte o (bit-or (shl (- k 1) 2) 2)) (call-leaf byte o 8) (call-leaf byte o 0)
          (set! i (+ i k))
          (set! lit i))
        (set! i (+ i 1))))
    (return 0)))

;; ---- Columns and pages ----

;; rep: 0 required, 1 optional, 2 repeated, 3 list of required, 4 optional list of optional.
(struct-layout Col
  (type i64) (rep i64) (dict i64) (v2 i64) (codec i64) (crc i64) (page i64) (len i64) (nulls i64) (packed i64)
  (uniq i64)
  (index i64))
;; The field at a byte offset of the column at c.
(def- col_of ((c i64) (field i64)) -> i64 (return (call-leaf ld64 (+ c field))))
;; Set column k of the array at c.
(def- col_set ((c i64) (k i64) (type i64) (rep i64) (dict i64) (v2 i64) (codec i64) (crc i64) (page i64) (len i64)
               (nulls i64) (packed i64) (uniq i64) (index i64)) -> i64
  (let ((b i64 (+ c (* k (sizeof Col)))))
    (call-leaf st64 (+ b (offsetof Col type)) type) (call-leaf st64 (+ b (offsetof Col rep)) rep)
    (call-leaf st64 (+ b (offsetof Col dict)) dict) (call-leaf st64 (+ b (offsetof Col v2)) v2)
    (call-leaf st64 (+ b (offsetof Col codec)) codec) (call-leaf st64 (+ b (offsetof Col crc)) crc)
    (call-leaf st64 (+ b (offsetof Col page)) page) (call-leaf st64 (+ b (offsetof Col len)) len)
    (call-leaf st64 (+ b (offsetof Col nulls)) nulls) (call-leaf st64 (+ b (offsetof Col packed)) packed)
    (call-leaf st64 (+ b (offsetof Col uniq)) uniq) (call-leaf st64 (+ b (offsetof Col index)) index)
    (return 0)))

(def- f32_of ((n i64)) -> f32 (return (f32- (f32/ (i64->f32 n) (f32 7.0)) (f32 100.0))))
(def- f64_of ((n i64)) -> f64 (return (f64- (f64/ (i64->f64 n) 7.0) 100.0)))

;; Append value number k of a column. The writer's random state does not change.
(def- value ((o i64) (c i64) (k i64)) -> i64
  (let ((s i64 (call-leaf gget (offsetof G g_rng))) (ty i64 (call-leaf col_of c (offsetof Col type))) (n i64 0)
        (i i64 0) (at i64 0))
    (call-leaf gset (offsetof G g_rng) (+ (* k 77) 5))
    (cond
      ((= ty 5)
       (if (!= (call-leaf col_of c (offsetof Col len)) 0)
         (set! n (call-leaf rnd (call-leaf col_of c (offsetof Col len)))))
       (call-leaf put_le o n 4)
       (if (> n 0)
         (progn
           (set! at (call-leaf room o n))
           (call-leaf c_memset at (+ 97 (urem k 26)) n)
           (while (< i n) (call-leaf st8 (+ at i) (call-leaf rnd 256)) (set! i (+ i 7)))
           (call-leaf st64 (+ o (offsetof Out n)) (+ (call-leaf ld64 (+ o (offsetof Out n))) n)))))
      ((= ty 1) (call-leaf put_le o (call-leaf rnd 0) 4))
      ((= ty 2) (call-leaf put_le o (call-leaf rnd 0) 8))
      ((= ty 3)
       (set! n (f32->bits (call-leaf f32_of (call-leaf rnd 2000))))
       (call-leaf put_le o (if (= (urem k 97) 5) 0x7fc00000 n) 4))
      (else (call-leaf put_le o (f64->bits (call-leaf f64_of (call-leaf rnd 200000))) 8)))
    (call-leaf gset (offsetof G g_rng) s)
    (return 0)))


;; Append one page: kind 0 data, 1 index, 2 dictionary, 3 data V2, with n cells and the levels before the values.
(def- page ((f i64) (c i64) (kind i64) (n i64) (enc i64) (lev i64) (rlen i64) (val i64)
            (rows i64) (nulls i64)) -> i64
  (let ((body i64 (call-leaf body_out)) (z i64 (call-leaf raw_out)) (h i64 (call-leaf head_out))
        (v2 i64 (if (= kind 3) 1 0)) (codec i64 (call-leaf col_of c (offsetof Col codec)))
        (ln i64 (call-leaf ld64 (+ lev (offsetof Out n)))) (raw i64 0)
        (comp i64 0) (at i64 3) (i i64 0))
    (if (= v2 1) (call-leaf put_out body lev) (call-leaf put_out z lev))
    (call-leaf put_out z val)
    (set! raw (+ (if (= v2 1) ln 0) (call-leaf ld64 (+ z (offsetof Out n)))))
    (if (and (!= codec 0) (or (= v2 0) (= (bit-and (call-leaf col_of c (offsetof Col page)) 1) 1))) (set! comp 1))
    (if (= comp 1) (call-leaf snappy body z) (call-leaf put_out body z))
    (call-leaf fld h 1 5 kind) (call-leaf fld h 1 5 raw)
    (call-leaf fld h 1 5 (call-leaf ld64 (+ body (offsetof Out n))))
    (if (!= (call-leaf col_of c (offsetof Col crc)) 0)
      (progn (call-leaf fld h 1 5 (call-leaf c_int (call-leaf crc body))) (set! at 4)))
    (call-leaf fld h (- (+ 5 kind) at) 12 0)
    (call-leaf fld h 1 5 n)
    (cond
      ((= kind 0) (call-leaf fld h 1 5 enc) (call-leaf fld h 1 5 3) (call-leaf fld h 1 5 3))
      ((= kind 2) (call-leaf fld h 1 5 enc))
      ((= v2 1)
       (call-leaf fld h 1 5 (+ nulls (call-leaf gget (offsetof G odd_nulls))))
       (call-leaf fld h 1 5 (+ rows (call-leaf gget (offsetof G odd_rows))))
       (call-leaf fld h 1 5 enc) (call-leaf fld h 1 5 (- ln rlen)) (call-leaf fld h 1 5 rlen)
       (if (and (!= codec 0) (= comp 0)) (call-leaf fld h 1 2 0))))
    (call-leaf byte h 0)
    (if (!= (call-leaf gget (offsetof G odd_pad)) 0)
      (progn
        (call-leaf fld h 7 8 0)
        (call-leaf var h (call-leaf gget (offsetof G odd_pad)))
        (while (< i (call-leaf gget (offsetof G odd_pad))) (call-leaf byte h i) (set! i (+ i 1)))))
    (call-leaf byte h 0)
    (call-leaf put_out f h) (call-leaf put_out f body)
    (call-leaf drop_out body) (call-leaf drop_out z) (call-leaf drop_out h)
    (return 0)))

(def- levels ((o i64) (v i64) (n i64) (max i64) (c i64)) -> i64
  (if (= max 0) (return 0))
  (let ((r i64 (call-leaf runs_out)))
    (call-leaf runs r v n (if (> max 1) 2 1) (call-leaf col_of c (offsetof Col packed)))
    (if (= (call-leaf col_of c (offsetof Col v2)) 0) (call-leaf put_le o (call-leaf ld64 (+ r (offsetof Out n))) 4))
    (call-leaf put_out o r)
    (return (call-leaf drop_out r))))
(def- def_max ((c i64)) -> i64
  (let ((r i64 (call-leaf col_of c (offsetof Col rep)))) (return (cond ((= r 0) 0) ((= r 4) 3) (else 1)))))

;; Store cell i of a level or id array, given by its offset in the state.
(def- lv_put ((off i64) (i i64) (v i64)) -> i64 (return (call-leaf st32 (+ (call-leaf gat off) (* i 4)) v)))

;; Append the cells of one row to the page.
(def- row_cells ((v i64) (c i64) (lists i64) (dm i64)) -> i64
  (let ((items i64 1) (n i64 (call-leaf gget (offsetof G pg_n))) (i i64 0)
        (vals i64 (call-leaf gget (offsetof G pg_vals))) (some i64 (call-leaf gget (offsetof G pg_some)))
        (id i64 0) (null i64 0))
    (if (= lists 1)
      (progn (set! items (call-leaf rnd 5)) (if (= (call-leaf rnd 40) 0) (set! items 30))))
    (if (= items 0)
      (progn
        (call-leaf lv_put (offsetof G lv_rep) n 0)
        (set! id (if (= dm 3) (if (!= (call-leaf rnd 2) 0) 0 1) 0))
        (call-leaf lv_put (offsetof G lv_def) n id)
        (set! n (+ n 1)) (set! some (+ some 1))))
    (while (< i items)
      (call-leaf lv_put (offsetof G lv_rep) n (if (= i 0) 0 1))
      (set! null 0)
      (if (and (!= (call-leaf col_of c (offsetof Col nulls)) 0) (!= dm 0)) (if (= (call-leaf rnd 300) 0) (set! null 1)))
      (call-leaf lv_put (offsetof G lv_def) n (- dm null))
      (if (= null 1)
        (set! some (+ some 1))
        (progn
          (set! id 0)
          (if (and (> (call-leaf col_of c (offsetof Col uniq)) 1) (!= (call-leaf col_of c (offsetof Col packed)) 3))
            (set! id (call-leaf rnd (call-leaf col_of c (offsetof Col uniq)))))
          (call-leaf lv_put (offsetof G lv_ids) vals id)
          (set! vals (+ vals 1))
          (if (= (call-leaf col_of c (offsetof Col dict)) 0)
            (progn (call-leaf value v c (call-leaf gget (offsetof G ch_key)))
              (call-leaf gset (offsetof G ch_key) (+ (call-leaf gget (offsetof G ch_key)) 1))))))
      (set! n (+ n 1))
      (set! i (+ i 1)))
    (call-leaf gset (offsetof G pg_n) n) (call-leaf gset (offsetof G pg_vals) vals)
    (call-leaf gset (offsetof G pg_some) some)
    (return 0)))

;; The dictionary and index pages in front of a chunk's data.
(def- leading_pages ((f i64) (c i64)) -> i64
  (let ((v i64 (call-leaf lead_out)) (none i64 (call-leaf none_out)) (k i64 0)
        (uniq i64 (call-leaf col_of c (offsetof Col uniq))) (dict i64 (call-leaf col_of c (offsetof Col dict)))
        (at i64 -1))
    (if (!= dict 0)
      (progn
        (while (< k uniq) (call-leaf value v c k) (set! k (+ k 1)))
        (set! at (call-leaf ld64 (+ f (offsetof Out n))))
        (call-leaf page f c 2 uniq (if (= dict 2) 2 0) none 0 v 0 0)
        (call-leaf drop_out v)))
    (if (!= (call-leaf col_of c (offsetof Col index)) 0)
      (progn (call-leaf put_lit v (bytes "indexpage")) (call-leaf page f c 1 1 0 none 0 v 0 0) (call-leaf drop_out v)))
    (return at)))

(def- chunk ((f i64) (c i64) (rows i64) (seed i64)) -> i64
  (let ((v i64 (call-leaf vals_out)) (l i64 (call-leaf levs_out)) (row i64 0)
        (lists i64 (if (>= (call-leaf col_of c (offsetof Col rep)) 2) 1 0)) (dm i64 (call-leaf def_max c)) (rlen i64 0)
        (w i64 0)
        (dict i64 (call-leaf col_of c (offsetof Col dict))) (packed i64 (call-leaf col_of c (offsetof Col packed))))
    (call-leaf gset (offsetof G ch_key) seed) (call-leaf gset (offsetof G ch_cells) 0)
    (call-leaf gset (offsetof G ch_dict) (call-leaf leading_pages f c))
    (call-leaf gset (offsetof G ch_at) (call-leaf ld64 (+ f (offsetof Out n))))
    (while (or (< row rows) (= row 0))
      (call-leaf gset (offsetof G pg_n) 0) (call-leaf gset (offsetof G pg_r) 0) (call-leaf gset (offsetof G pg_vals) 0)
      (call-leaf gset (offsetof G pg_some) 0)
      (while (and (< row rows) (< (+ (call-leaf gget (offsetof G pg_n)) 40) 70000)
                  (< (call-leaf gget (offsetof G pg_r)) (call-leaf col_of c (offsetof Col page))))
        (call-leaf row_cells v c lists dm)
        (set! row (+ row 1))
        (call-leaf gset (offsetof G pg_r) (+ (call-leaf gget (offsetof G pg_r)) 1)))
      (if (= lists 1) (call-leaf levels l (call-leaf gat (offsetof G lv_rep)) (call-leaf gget (offsetof G pg_n)) 1 c))
      (set! rlen (call-leaf ld64 (+ l (offsetof Out n))))
      (call-leaf levels l (call-leaf gat (offsetof G lv_def)) (call-leaf gget (offsetof G pg_n)) dm c)
      (if (!= dict 0)
        (progn
          (set! w 0)
          (while (< (shl 1 w) (call-leaf col_of c (offsetof Col uniq))) (set! w (+ w 1)))
          (call-leaf byte v w)
          (call-leaf runs v (call-leaf gat (offsetof G lv_ids)) (call-leaf gget (offsetof G pg_vals)) w
              (cond ((= packed 3) 0) ((= packed 0) 2) (else packed)))))
      (call-leaf page f c (if (!= (call-leaf col_of c (offsetof Col v2)) 0) 3 0) (call-leaf gget (offsetof G pg_n))
          (if (!= dict 0) 8 0) l rlen v
                 (call-leaf gget (offsetof G pg_r)) (call-leaf gget (offsetof G pg_some)))
      (call-leaf gset (offsetof G ch_cells) (+ (call-leaf gget (offsetof G ch_cells))
                                               (call-leaf gget (offsetof G pg_n))))
      (call-leaf drop_out v) (call-leaf drop_out l)
      (if (= rows 0) (break)))
    (return 0)))

;; ---- Footer ----

;; A lying footer is off by a few rows or cells, or by whole pages.
(def- claim ((n i64)) -> i64
  (let ((d i64 0))
    (if (= (call-leaf gget (offsetof G g_lie)) 0) (return n))
    (if (!= (call-leaf rnd 3) 0) (return n))
    (set! d (if (!= (call-leaf rnd 2) 0) 3 900))
    (set! d (+ (call-leaf rnd d) 1))
    (if (= (call-leaf rnd 3) 0) (return (+ n d)))
    (return (if (>= n d) (- n d) (+ n d)))))

(const-table phys (array u8 6) (0 1 2 4 5 6))

;; Write the chunk of column c (number k) in group i and append its footer entry to cs.
(def- column_entry ((f i64) (cs i64) (c i64) (rows i64) (i i64) (k i64)) -> i64
  (let ((start i64 (call-leaf ld64 (+ f (offsetof Out n)))) (dict_at i64 0)
        (nested i64 (if (>= (call-leaf col_of c (offsetof Col rep)) 3) 1 0)))
    (call-leaf chunk f c rows (* (+ (* i 1000) k) 100000))
    (call-leaf fld cs 2 6 0) (call-leaf fld cs 1 12 0)
    (call-leaf fld cs 1 5 (table-ref phys (call-leaf col_of c (offsetof Col type))))
    (call-leaf fld cs 1 9 0) (call-leaf byte cs 0x15) (call-leaf zig cs 0) (call-leaf fld cs 1 9 0)
    (call-leaf byte cs (if (= nested 1) 56 24))
    (call-leaf col_name cs k)
    (if (= nested 1) (progn (call-leaf name cs (bytes "list")) (call-leaf name cs (bytes "element"))))
    (call-leaf fld cs 1 5 (call-leaf col_of c (offsetof Col codec)))
    (call-leaf fld cs 1 6 (call-leaf claim (call-leaf gget (offsetof G ch_cells))))
    (call-leaf fld cs 1 6 1) (call-leaf fld cs 1 6 (- (call-leaf ld64 (+ f (offsetof Out n))) start))
    (call-leaf fld cs 2 6 (call-leaf gget (offsetof G ch_at)))
    (set! dict_at (if (>= (call-leaf gget (offsetof G odd_dict_at)) 0) (call-leaf gget (offsetof G odd_dict_at))
                      (call-leaf gget (offsetof G ch_dict))))
    (if (>= dict_at 0) (call-leaf fld cs 2 6 dict_at))
    (call-leaf byte cs 0)
    (return (call-leaf byte cs 0))))

;; The schema entries of column c.
(def- column_schema ((m i64) (c i64) (k i64)) -> i64
  (let ((rep i64 (call-leaf col_of c (offsetof Col rep))))
    (if (>= rep 3)
      (progn
        (call-leaf fld m 3 5 (if (= rep 4) 1 0)) (call-leaf fld m 1 8 0) (call-leaf col_name m k)
        (call-leaf fld m 1 5 1)
        (call-leaf fld m 1 5 3) (call-leaf byte m 0)
        (call-leaf fld m 3 5 2) (call-leaf fld m 1 8 0) (call-leaf name m (bytes "list")) (call-leaf fld m 1 5 1)
        (call-leaf byte m 0)))
    (call-leaf fld m 1 5 (table-ref phys (call-leaf col_of c (offsetof Col type))))
    (call-leaf fld m 2 5 (cond ((< rep 3) rep) ((= rep 4) 1) (else 0)))
    (call-leaf fld m 1 8 0)
    (if (>= rep 3) (call-leaf name m (bytes "element")) (call-leaf col_name m k))
    (return (call-leaf byte m 0))))

;; Write a file into f with nc columns at c. rows has a 64-bit row count for each of its groups.
(def- parquet ((f i64) (c i64) (nc i64) (rows i64) (groups i64)) -> i64
  (let ((m i64 (call-leaf meta_out)) (g i64 (call-leaf groups_out)) (cs i64 (call-leaf group_out)) (i i64 0) (k i64 0)
        (total i64 0) (says i64 0) (all i64 (+ nc (call-leaf gget (offsetof G odd_chunks)))) (elems i64 1))
    (call-leaf put_lit f (bytes "PAR1"))
    (while (< i groups)
      (set! says (call-leaf claim (call-leaf ld64 (+ rows (* i 8)))))
      (set! total (+ total says))
      (set! k 0)
      (while (< k nc)
        (call-leaf column_entry f cs (+ c (* k (sizeof Col))) (call-leaf ld64 (+ rows (* i 8))) i k)
        (set! k (+ k 1)))
      (call-leaf fld g 1 9 0)
      (if (> all 14) (progn (call-leaf byte g 0xfc) (call-leaf var g all)) (call-leaf byte g (bit-or (shl all 4) 12)))
      (call-leaf put_out g cs)
      (if (and (!= (call-leaf gget (offsetof G odd_chunks)) 0) (!= (call-leaf gget (offsetof G odd_copies)) 0))
        (call-leaf put_out g cs))
      (call-leaf fld g 1 6 1) (call-leaf fld g 1 6 says) (call-leaf byte g 0)
      (call-leaf drop_out cs)
      (set! i (+ i 1)))
    (set! k 0)
    (while (< k nc)
      (set! elems (+ elems (if (>= (call-leaf col_of (+ c (* k (sizeof Col))) (offsetof Col rep)) 3) 3 1)))
      (set! k (+ k 1)))
    (call-leaf fld m 1 5 1) (call-leaf fld m 1 9 0) (call-leaf byte m 0xfc) (call-leaf var m elems)
    (call-leaf fld m 4 8 0)
    (call-leaf name m (bytes "r")) (call-leaf fld m 1 5 nc) (call-leaf byte m 0)
    (set! k 0)
    (while (< k nc)
      (call-leaf column_schema m (+ c (* k (sizeof Col))) k)
      (set! k (+ k 1)))
    (call-leaf fld m 1 6 total) (call-leaf fld m 1 9 0) (call-leaf byte m 0xfc) (call-leaf var m groups)
    (call-leaf put_out m g) (call-leaf byte m 0)
    (call-leaf put_out f m) (call-leaf put_le f (call-leaf ld64 (+ m (offsetof Out n))) 4)
    (call-leaf put_lit f (bytes "PAR1"))
    (call-leaf drop_out m)
    (return (call-leaf drop_out g))))
