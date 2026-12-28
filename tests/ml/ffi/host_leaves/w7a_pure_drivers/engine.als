;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/engine.als -- Dynamic embedding codecs, planners and the table
;;; engine of m18_w7a_parquet_dynemb_fs_test.aln, against a naive model.
;;;
;;; The model keeps rows in plain arrays and scans them, which is about as far from the leaves' hash table,
;;; linked list and heap as an implementation gets. It recomputes row initialization from the published
;;; Philox counter, so the weights compare byte for byte rather than against a recording.

;; Handle codecs, policy and verb parsers, and the bag validator.
(def- test_codecs () -> i64
  (let ((offs i64 (call-leaf buf 24))
        (req i64 (call-leaf zbuf 24))
        (out i64 (call-leaf buf 24))
        (g i64 (call-leaf buf 8))
        (h i64 0))
    (call-leaf ck (if (and (= (call-leaf de_as_advance_gen 274877906943) 1)
                           (= (call-leaf de_as_advance_gen 41) 42)) 1 0) 201)
    (call-leaf ck
      (if (and
            (= (call-leaf de_as_parse_policy (call-leaf dup (bytes "lru")) 3) 0)
            (= (call-leaf de_as_parse_policy (call-leaf dup (bytes "lfu")) 3) 1)
            (= (call-leaf de_as_parse_policy (call-leaf dup (bytes "bad")) 3) -1))
        1
        0)
      202)
    (call-leaf ck (if (and (= (call-leaf de_as_match_verb (call-leaf dup (bytes "DYN_EMB_CREATE")) 14) 1)
                           (= (call-leaf de_as_match_verb (call-leaf dup (bytes "DYN_EMB_FREE")) 12) 7)) 1 0) 203)
    (call-leaf ws offs 1 2)
    (call-leaf ws offs 2 5)
    (call-leaf ws req 0 1)
    (call-leaf ws req 1 3)
    (call-leaf ws req 2 5)
    (call-leaf ck
      (if (and (= (call-leaf de_as_validate_bags offs 24 req 24 out 24) 0)
            (= (call-leaf w out 0) 2)
            (= (call-leaf w out 2) 5))
        1
        0)
      204)
    (set! h (call-leaf de_as_make_handle 17 123456789))
    (call-leaf ck (if (and (= (call-leaf de_as_parse_handle h g 8) 17) (= (call-leaf ld g) 123456789)) 1 0) 205)
    (return 0)))

;; One planner table with the fields create reads.
(def- plan_tab ((tb i64) (rows i64) (dim i64) (dtype i64) (policy i64) (scale f64)) -> i64
  (call-leaf c_memset tb 0 224)
  (call-leaf ts tb 40 rows)
  (call-leaf ts tb 48 dim)
  (call-leaf ts tb 56 dtype)
  (call-leaf ts tb 64 policy)
  (call-leaf ts tb 72 (call-leaf f64_bits scale))
  (return 0))

;; Scale of planner case i, which a table of numbers cannot hold because two of them are not numbers.
(def- plan_scale ((i i64)) -> f64
  (if (= i 8) (return -0.05))
  (if (= i 9) (return 1e300))
  (if (or (= i 10) (= i 11)) (return (call-leaf nan_f64)))
  (if (= i 12) (return -0.0))
  (if (= i 13) (return 3.4028234663852886e38))
  (return 0.05))

;; Create planner: a table that just fits in 64 GiB, one a few rows larger that doesn'tb, and every error
;; leaving the table alone.
(def- test_create_planner () -> i64
  (let ((tb i64 (call-leaf zbuf 224))
        (a i64 (call-leaf buf 224))
        (was i64 (call-leaf buf 224))
        (i i64 0)
        (want i64 0))
    (call-leaf plan_tab tb 254697793 104 8 1 0.05)
    (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_init tb 224 0) 0) 211)
    (call-leaf ck
      (if (and (= (call-leaf tw tb 88) 52977140944)
            (= (call-leaf tw tb 96) 536870912)
            (= (call-leaf tw tb 32) 68588712484)
            (= (call-leaf tw tb 120) -1)
            (= (call-leaf tw tb 128) -1))
        1
        0)
      212)
    (call-leaf ck (call-leaf eqw (call-leaf tw tb 72) (call-leaf f32_bits_of 0.05)) 213)
    (while (< i 14)
      (let ((tab (slice u8) (bytes "256697793`104`8`1`0`5~536870912`65536`0`0`0`3~536870913`1`0`0`0`2~0`1`0`0`0`2~8`0`0`0`0`2~8`65537`0`0`0`2~8`4`1`0`0`2~8`4`0`2`0`2~8`4`0`0`0`2~8`4`0`0`0`2~8`4`0`0`0`2~0`0`9`9`1`1~8`4`0`0`0`0~8`4`0`0`0`0")))
        (call-leaf plan_tab a (call-leaf fld_i tab i 0) (call-leaf fld_i tab i 1)
          (call-leaf fld_i tab i 2) (call-leaf fld_i tab i 3) (call-leaf plan_scale i))
        (call-leaf c_memcpy was a 224)
        (set! want (call-leaf fld_i tab i 5))
        (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_init a 224 (call-leaf fld_i tab i 4)) want) 214)
        (call-leaf ck (if (or (= want 0) (= (call-leaf c_memcmp a was 224) 0)) 1 0) 215))
      (set! i (+ i 1)))
    (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_init tb 223 0) 2) 216)
    (return 0)))

;; The STATS reply against an independently formatted line, over every digit count and the widest values.
(def- test_stats () -> i64
  (let ((a i64 (call-leaf buf 224)) (want i64 (call-leaf buf 256)) (got i64 (call-leaf buf 192))
        (v i64 (call-leaf buf 48)) (i i64 0) (k i64 0) (d i64 0) (n i64 0) (cp i64 0))
    (while (< i 200)
      (set! k 0)
      (while (< k 6)
        (call-leaf ws v k 0)
        (set! d (mod (+ (* i 7) (* k 5)) 21))
        (while (> d 0)
          (call-leaf ws v k (+ (* (call-leaf w v k) 10) (mod (+ (+ i (* d 3)) k) 10)))
          (set! d (- d 1)))
        (if (< i 2) (call-leaf ws v k (if (= i 1) -1 0)))
        (set! k (+ k 1)))
      (call-leaf c_memset a 0 224)
      (call-leaf ts a 104 (shr (call-leaf w v 0) 1))
      (call-leaf ts a 40 (shr (call-leaf w v 1) 1))
      (call-leaf ts a 136 (call-leaf w v 2))
      (call-leaf ts a 144 (call-leaf w v 3))
      (call-leaf ts a 152 (call-leaf w v 4))
      (call-leaf ts a 160 (call-leaf w v 5))
      (set! cp (call-leaf add_i want (call-leaf add_lit want 0 (bytes "size=")) (call-leaf tw a 104)))
      (set! cp (call-leaf add_i want (call-leaf add_lit want cp (bytes " cap=")) (call-leaf tw a 40)))
      (set! cp (call-leaf add_u want (call-leaf add_lit want cp (bytes " hits=")) (call-leaf tw a 136)))
      (set! cp (call-leaf add_u want (call-leaf add_lit want cp (bytes " misses=")) (call-leaf tw a 144)))
      (set! cp (call-leaf add_u want (call-leaf add_lit want cp (bytes " inserts=")) (call-leaf tw a 152)))
      (set! n (call-leaf add_u want (call-leaf add_lit want cp (bytes " evictions=")) (call-leaf tw a 160)))
      (call-leaf c_memset got 120 192)
      (call-leaf ck (if (and (= (call-leaf de_as_fmt_stats a 224 got 192) n)
                             (= (call-leaf c_strcmp want got) 0)) 1 0) 221)
      (call-leaf c_memset got 120 192)
      (call-leaf ck (if (and (= (call-leaf de_as_fmt_stats a 224 got 191) -1)
                             (= (call-leaf ldb got) 120)) 1 0) 222)
      (set! i (+ i 1)))
    (return 0)))

;; Hyperparameters of backward case i, as three doubles at p.
(def- bwd_hy ((p i64) (i i64)) -> i64
  (if (= i 0) (call-leaf stod p -0.1) (call-leaf stod p 0.01))
  (cond
    ((= i 1) (call-leaf stod (+ p 8) 1e-46))
    ((= i 3) (call-leaf stod (+ p 8) 0.0))
    (t (call-leaf stod (+ p 8) 1e-8)))
  (if (= i 4) (call-leaf stod (+ p 16) (call-leaf nan_f64)) (call-leaf stod (+ p 16) 0.0))
  (return 0))

;; Backward planner: a bag count of -1 checks only the scalars that precede bag validation, then sizes and codes.
(def- test_bwd_planner () -> i64
  (let ((a i64 (call-leaf buf 224))
        (bp i64 (call-leaf buf 48))
        (hy i64 (call-leaf buf 24))
        (i i64 0)
        (want i64 0)
        (b i64 0)
        (nnz i64 0))
    (while (< i 13)
      (let ((tab (slice u8) (bytes "1`16`0`-1`0`4`1~1`16`0`-1`0`4`2~1`16`0`-1`0`4`0~1`16`0`-1`0`4`1~1`16`0`-1`0`4`1~0`16`0`-1`0`4`1~1`16`2`-1`0`4`1~1`16`1`4`30`9`0~1`15`1`4`30`9`3~1`16`1`9223372036854775807`30`9`3~1`16`1`4`0`9`5~1`16`1`4`30`0`5~1`16`1`4`600000000`600000000`4")))
        (call-leaf c_memset a 0 224)
        (call-leaf ts a 48 4)
        (call-leaf ts a 104 (call-leaf fld_i tab i 5))
        (call-leaf c_memset bp 0 48)
        (call-leaf bwd_hy hy i)
        (set! b (call-leaf fld_i tab i 3))
        (set! nnz (call-leaf fld_i tab i 4))
        (set! want (call-leaf fld_i tab i 6))
        (call-leaf ck (call-leaf eqw
          (call-leaf de_as_tab_plan_bwd a 224 hy 24 (call-leaf fld_i tab i 0) (call-leaf fld_i tab i 1)
            (call-leaf fld_i tab i 2) b nnz bp 48) want) 231)
        (if (= want 0)
          (call-leaf ck
            (if (and (= (call-leaf w bp 0) (call-leaf f32_bits_of 0.01))
                  (= (call-leaf w bp 1) (call-leaf f32_bits_of 1e-8))
                  (= (call-leaf w bp 2) 0))
              1
              0)
            232))
        (if (and (= want 0) (>= b 0))
          (call-leaf ck
            (if (and (= (call-leaf w bp 3) 9)
                  (= (call-leaf w bp 4) 32)
                  (= (call-leaf w bp 5) 36))
              1
              0)
            233))
        (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_plan_bwd a 224 hy 23 1 16 0 4 9 bp 48) 1) 234))
      (set! i (+ i 1)))
    (return 0)))

;; The model holds at most 40 rows of 5 elements. Its words are max_rows, size, policy, dtype, seed, tick,
;; hits, misses, inserts, evictions and scale bits, then arrays of keys, frequencies, use ticks and use
;; order, a use counter, accumulators and weights.
(static-i64 e-rng -7046029254386353131)

;; One draw from the engine's own generator.
(def- e_rnd () -> i64
  (let ((z i64 (static-get e-rng)))
    (set! z (bit-xor z (shl z 13)))
    (set! z (bit-xor z (shr z 7)))
    (set! z (bit-xor z (shl z 17)))
    (static-set! e-rng z)
    (return z)))

;; Unsigned remainder, for a draw that may have its top bit set.
(def- umod ((a i64) (b i64)) -> i64 (return (urem a b)))

;; Philox-4x32-10 of one element: counter {col / 4, ky low, ky high, tag}, ky {seed low, seed high}.
(def- ref_init ((seed i64) (ky i64) (col i64) (scale f32)) -> f32
  (let ((c0 i64 (shr col 2))
        (c1 i64 (bit-and ky 4294967295))
        (c2 i64 (shr ky 32))
        (c3 i64 1146703429)
        (k0 i64 (bit-and seed 4294967295))
        (k1 i64 (shr seed 32))
        (r i64 0)
        (pick i64 0))
    (while (< r 10)
      (let ((a i64 (* 3528531795 c0)) (b i64 (* 3449720151 c2)) (n0 i64 0) (n2 i64 0))
        (set! n0 (bit-and (bit-xor (bit-xor (shr b 32) c1) k0) 4294967295))
        (set! n2 (bit-and (bit-xor (bit-xor (shr a 32) c3) k1) 4294967295))
        (set! c0 n0)
        (set! c1 (bit-and b 4294967295))
        (set! c2 n2)
        (set! c3 (bit-and a 4294967295)))
      (set! k0 (bit-and (+ k0 2654435769) 4294967295))
      (set! k1 (bit-and (+ k1 3144134277) 4294967295))
      (set! r (+ r 1)))
    (set! pick
      (cond
        ((= (bit-and col 3) 0) c0)
        ((= (bit-and col 3) 1) c1)
        ((= (bit-and col 3) 2) c2)
        (t c3)))
    (return (f32* (f32* (i64->f32 (- (shr pick 8) 8388608)) (bits->f32 872415232)) scale))))

;; Initialize one model row, narrowing to bf16 with round-to-nearest-even when the table holds bf16.
(def- ref_row ((r i64) (s i64) (ky i64)) -> i64
  (let ((d i64 0) (p i64 (call-leaf c_malloc 4)))
    (call-leaf stoi p (call-leaf tw r 80))
    (while (< d 5)
      (let ((v f32 (call-leaf ref_init (call-leaf tw r 32) ky d (call-leaf ldf p))) (q i64 (call-leaf c_malloc 4)))
        (call-leaf stof q v)
        (if (= (call-leaf tw r 24) 0)
          (call-leaf stoi (+ (+ r 1536) (* (+ (* s 5) d) 4)) (call-leaf ldu q))
          (call-leaf stoh (+ (+ r 1536) (* (+ (* s 5) d) 2))
            (shr (bit-and (+ (call-leaf ldu q) (+ 32767 (bit-and (shr (call-leaf ldu q) 16) 1))) 4294967295) 16)))
        (call-leaf c_free q))
      (set! d (+ d 1)))
    (call-leaf c_free p)
    (return 0)))

;; True when a probe from a ky's home bucket meets no empty bucket before the one that holds its slot.
(def- ref_reachable ((tb i64) (ky i64) (slot i64)) -> i64
  (let ((x i64 ky) (n i64 0) (p i64 0) (cap i64 (call-leaf tw tb 96)))
    (set! x (bit-xor x (shr x 33)))
    (set! x (* x -49064778989728563))
    (set! x (bit-xor x (shr x 33)))
    (set! x (* x -4265267296055464877))
    (set! x (bit-xor x (shr x 33)))
    (set! p (bit-and x (- cap 1)))
    (while (and (< n cap) (>= (call-leaf q (call-leaf tw tb 208) p) 0))
      (if (= (call-leaf w (call-leaf tw tb 200) p) ky)
        (return (call-leaf eqw (call-leaf q (call-leaf tw tb 208) p) slot)))
      (set! n (+ n 1))
      (set! p (bit-and (+ p 1) (- cap 1))))
    (return 0)))

;; Model slot of a ky by scanning, or -1.
(def- ref_find ((r i64) (ky i64)) -> i64
  (let ((i i64 0))
    (while (< i (call-leaf tw r 8))
      (if (= (call-leaf w (+ r 88) i) ky) (return i))
      (set! i (+ i 1)))
    (return -1)))

;; True when row i goes before row v in eviction order.
(def- ref_less ((r i64) (i i64) (v i64)) -> i64
  (if (= (call-leaf tw r 16) 0)
    (return (if (< (call-leaf w (+ r 1048) i) (call-leaf w (+ r 1048) v)) 1 0)))
  (return (if (or (< (call-leaf w (+ r 408) i) (call-leaf w (+ r 408) v))
                  (and (= (call-leaf w (+ r 408) i) (call-leaf w (+ r 408) v))
                       (u< (call-leaf w (+ r 728) i) (call-leaf w (+ r 728) v)))) 1 0)))

;; Row the model evicts next.
(def- ref_victim ((r i64)) -> i64
  (let ((v i64 0) (i i64 1))
    (while (< i (call-leaf tw r 8))
      (if (= (call-leaf ref_less r i v) 1) (set! v i))
      (set! i (+ i 1)))
    (return v)))

;; Advance a model counter and return it, wrapping exactly as a 64-bit word does.
(def- bump ((r i64) (off i64)) -> i64
  (call-leaf ts r off (+ (call-leaf tw r off) 1))
  (return (call-leaf tw r off)))

;; One id in the model: flags 0 looks up, 1 inserts, 2 imports. Returns its slot, or -1 when absent.
(def- ref_step ((r i64) (ky i64) (flags i64)) -> i64
  (let ((s i64 (call-leaf ref_find r ky)))
    (if (>= s 0)
      (progn
        (if (!= flags 2) (call-leaf bump r 48))
        (call-leaf ws (+ r 408) s (+ (call-leaf w (+ r 408) s) 1))
        (call-leaf ws (+ r 728) s (call-leaf bump r 40))
        (call-leaf ws (+ r 1048) s (call-leaf bump r 1368))
        (return s)))
    (if (!= flags 2) (call-leaf bump r 56))
    (if (= flags 0) (return -1))
    (if (< (call-leaf tw r 8) (call-leaf tw r 0))
      (progn (set! s (call-leaf tw r 8)) (call-leaf bump r 8))
      (progn (set! s (call-leaf ref_victim r)) (call-leaf bump r 72)))
    (call-leaf bump r 64)
    (call-leaf ws (+ r 88) s ky)
    (call-leaf ws (+ r 408) s 1)
    (call-leaf ws (+ r 728) s (call-leaf bump r 40))
    (call-leaf ws (+ r 1048) s (call-leaf bump r 1368))
    (call-leaf stof (+ (+ r 1376) (shl s 2)) (bits->f32 0))
    (if (= flags 1) (call-leaf ref_row r s ky))
    (return s)))

;; Leaf lookup in a table's hash.
(def- e_find ((tb i64) (ky i64)) -> i64
  (return (call-leaf de_as_find (call-leaf tw tb 200) (* (call-leaf tw tb 96) 8)
            (call-leaf tw tb 208) (* (call-leaf tw tb 96) 4) (- (call-leaf tw tb 96) 1) ky)))

;; The same step on the leaves, as the production dispatcher calls them. Returns -2 if the table is corrupt.
(def- e_step ((tb i64) (ky i64) (flags i64)) -> i64
  (let ((s i64 0) (n i64 (call-leaf tw tb 40)) (rc i64 0))
    (if (!= (call-leaf de_as_tab_ok tb 224) 1) (return -2))
    (set! s (call-leaf e_find tb ky))
    (if (>= s 0)
      (progn
        (call-leaf ts tb 136 (+ (call-leaf tw tb 136) (if (!= flags 2) 1 0)))
        (set! rc (if (= (call-leaf tw tb 64) 0)
                   (call-leaf de_as_use_lru tb 224 (call-leaf tw tb 192) (* n 24) s)
                   (call-leaf de_as_use_lfu tb 224 (call-leaf tw tb 192) (* n 24) s)))
        (return (if (= rc 1) s -2))))
    (call-leaf ts tb 144 (+ (call-leaf tw tb 144) (if (!= flags 2) 1 0)))
    (if (= flags 0) (return -1))
    (set! s (call-leaf de_as_insert tb 224 (call-leaf tw tb 192) (* n 24) (call-leaf tw tb 184) (* n 8)
              (call-leaf tw tb 200) (* (call-leaf tw tb 96) 8) (call-leaf tw tb 208) (* (call-leaf tw tb 96) 4)
              (call-leaf tw tb 168) (call-leaf tw tb 88) ky (- -1 s) (if (= flags 1) 1 0)))
    (if (>= s 0) (call-leaf stof (+ (call-leaf tw tb 176) (shl s 2)) (bits->f32 0)))
    (return s)))

;; Allocate a table's arrays, each its own block and filled with a pattern the leaves must overwrite.
(def- e_alloc ((tb i64)) -> i64
  (let ((n i64 (call-leaf tw tb 40)) (c i64 (call-leaf tw tb 96)))
    (call-leaf ts tb 168 (call-leaf c_calloc 1 (call-leaf tw tb 88)))
    (call-leaf ts tb 176 (call-leaf c_malloc (* n 4)))
    (call-leaf ts tb 184 (call-leaf c_malloc (* n 8)))
    (call-leaf ts tb 192 (call-leaf c_malloc (* n 24)))
    (call-leaf ts tb 200 (call-leaf c_malloc (* c 8)))
    (call-leaf ts tb 208 (call-leaf c_malloc (* c 4)))
    (call-leaf c_memset (call-leaf tw tb 176) 165 (* n 4))
    (call-leaf c_memset (call-leaf tw tb 184) 165 (* n 8))
    (call-leaf c_memset (call-leaf tw tb 192) 165 (* n 24))
    (call-leaf c_memset (call-leaf tw tb 200) 165 (* c 8))
    (call-leaf c_memset (call-leaf tw tb 208) 255 (* c 4))
    (return 0)))

;; Free a table's arrays.
(def- e_free ((tb i64)) -> i64
  (let ((i i64 0))
    (while (< i 6)
      (call-leaf c_free (call-leaf tw tb (+ 168 (shl i 3))))
      (set! i (+ i 1)))
    (return 0)))

;; Counters, rows, accumulators, weights, hash reachability, and the exact list order or heap invariant.
(def- e_compare ((tb i64) (r i64)) -> i64
  (let ((i i64 0)
        (live i64 0)
        (m i64 (call-leaf tw tb 192)))
    (call-leaf ck
      (if (and (= (call-leaf tw tb 104) (call-leaf tw r 8))
            (= (call-leaf tw tb 112) (call-leaf tw r 40))
            (= (call-leaf tw tb 136) (call-leaf tw r 48))
            (= (call-leaf tw tb 144) (call-leaf tw r 56)))
        1
        0)
      241)
    (call-leaf ck (if (and (= (call-leaf tw tb 152) (call-leaf tw r 64))
                           (= (call-leaf tw tb 160) (call-leaf tw r 72))) 1 0) 242)
    (while (< i (call-leaf tw tb 96))
      (if (>= (call-leaf q (call-leaf tw tb 208) i) 0) (set! live (+ live 1)))
      (set! i (+ i 1)))
    (call-leaf ck (call-leaf eqw live (call-leaf tw tb 104)) 243)
    (set! i 0)
    (while (< i (call-leaf tw tb 104))
      (call-leaf ck
        (if (and
              (= (call-leaf w (call-leaf tw tb 184) i) (call-leaf w (+ r 88) i))
              (= (call-leaf w (+ m (* i 24)) 0) (call-leaf w (+ r 408) i))
              (= (call-leaf w (+ m (* i 24)) 1) (call-leaf w (+ r 728) i))
              (= (f32-eq (call-leaf ldf (+ (call-leaf tw tb 176) (shl i 2)))
                          (call-leaf ldf (+ (+ r 1376) (shl i 2)))) 1))
          1
          0)
        244)
      (call-leaf ck (call-leaf ref_reachable tb (call-leaf w (call-leaf tw tb 184) i) i) 245)
      (if (= (call-leaf tw tb 64) 1) (call-leaf e_heap tb i))
      (set! i (+ i 1)))
    (if (= (call-leaf tw tb 64) 0) (call-leaf e_list tb r))
    (call-leaf ck (call-leaf eqw (call-leaf c_memcmp (call-leaf tw tb 168) (+ r 1536) (call-leaf tw tb 88)) 0) 249)
    (return 0)))

;; One row's place in the heap, and its parent going strictly before it.
(def- e_heap ((tb i64) (i i64)) -> i64
  (let ((m i64 (call-leaf tw tb 192))
        (p i64 0)
        (u i64 0))
    (set! p (call-leaf ldi (+ (+ m (* i 24)) 16)))
    (call-leaf ck
      (if (and (>= p 0)
            (< p (call-leaf tw tb 104))
            (= (call-leaf ldi (+ (+ m (* p 24)) 20)) i))
        1
        0)
      246)
    (if (> p 0)
      (progn
        (set! u (+ m (* (call-leaf ldi (+ (+ m (* (shr (- p 1) 1) 24)) 20)) 24)))
        (call-leaf ck (if (or (u< (call-leaf ld u) (call-leaf ld (+ m (* i 24))))
                              (and (= (call-leaf ld u) (call-leaf ld (+ m (* i 24))))
                                   (u< (call-leaf ld (+ u 8)) (call-leaf ld (+ (+ m (* i 24)) 8))))) 1 0) 247)))
    (return 0)))

;; The linked list from head to tail, in exactly the model's use order.
(def- e_list ((tb i64) (r i64)) -> i64
  (let ((m i64 (call-leaf tw tb 192))
        (n i64 0)
        (prev i64 -1)
        (i i64 (call-leaf tw tb 120)))
    (while (>= i 0)
      (call-leaf ck
        (if (and (< n (call-leaf tw tb 104))
              (= (call-leaf ldi (+ (+ m (* i 24)) 16)) prev)
              (or (< prev 0) (< (call-leaf w (+ r 1048) i) (call-leaf w (+ r 1048) prev))))
          1
          0)
        248)
      (set! prev i)
      (set! i (call-leaf ldi (+ (+ m (* i 24)) 20)))
      (set! n (+ n 1)))
    (call-leaf ck (if (and (= n (call-leaf tw tb 104)) (= (call-leaf tw tb 128) prev)) 1 0) 250)
    (return 0)))

;; Backward dedup against a naive scan, then a scratch table that's too short or holds an index of 2^32.
(def- e_backward ((tb i64) (r i64) (ids i64) (n i64)) -> i64
  (let ((ht i64 (call-leaf c_calloc 1 3072))
        (act i64 (call-leaf c_malloc 160))
        (act2 i64 (call-leaf c_malloc 160))
        (n_act i64 0)
        (i i64 0)
        (s i64 0)
        (at i64 0))
    (call-leaf c_memset ht 255 1024)
    (while (< i n)
      (set! s (call-leaf e_find tb (call-leaf w ids i)))
      (if (< s 0) (set! s -1))
      (call-leaf ck (call-leaf eqw s (call-leaf ref_find r (call-leaf w ids i))) 251)
      (if (>= s 0)
        (progn
          (set! at 0)
          (while (and (< at n_act) (!= (call-leaf q act at) s)) (set! at (+ at 1)))
          (call-leaf ck (call-leaf eqw (call-leaf de_as_dedup ht 3072 act2 160 255 s n_act)
                          (+ (* at 2) (if (= at n_act) 1 0))) 252)
          (if (= at n_act) (progn (call-leaf qs act n_act s) (set! n_act (+ n_act 1))))))
      (set! i (+ i 1)))
    (call-leaf ck (call-leaf eqw (call-leaf c_memcmp act act2 (* n_act 4)) 0) 253)
    (if (> n_act 0)
      (progn
        (set! at 0)
        (while (!= (call-leaf q ht at) (call-leaf q act 0)) (set! at (+ at 1)))
        (set! i 0)
        (while (< i 3)
          (call-leaf sto
            (+ (+ ht 1024) (* at 8))
            (cond
              ((= i 0) 4294967296)
              ((= i 1) -1)
              (t n_act)))
          (call-leaf ck (call-leaf eqw (call-leaf de_as_dedup ht 3072 act2 160 255 (call-leaf q act 0) n_act) -1) 254)
          (set! i (+ i 1)))
        (call-leaf ck (call-leaf eqw (call-leaf de_as_dedup ht 3071 act2 160 255 (call-leaf q act 0) n_act) -1) 255)
        (call-leaf c_memset ht 255 1024)
        (call-leaf ck (call-leaf eqw (call-leaf de_as_dedup ht 3072 act2 3 255 (call-leaf q act 0) 0) -1) 256)))
    (call-leaf c_free ht)
    (call-leaf c_free act)
    (call-leaf c_free act2)
    (return 0)))

;; Scale of engine table group i. One of them makes exact rounding ties.
(def- e_scale ((i i64)) -> f64
  (if (= i 0) (return 0.125))
  (if (= i 1) (return 0.0137))
  (if (= i 2) (return 1.5))
  (if (= i 3) (return 0.333333333333333314829616256247390992939472198486328125))
  (if (= i 4) (return 3.1e38))
  (if (= i 5) (return 1e-39))
  (return 0.0))

;; An extreme ky, chosen by a draw.
(def- e_end ((i i64)) -> i64
  (if (= i 0) (return -2147483648))
  (if (= i 1) (return 2147483647))
  (if (= i 2) (return -2147483647))
  (if (= i 3) (return -1))
  (if (= i 4) (return -9223372036854775808))
  (if (= i 5) (return 9223372036854775807))
  (return -9223372036854775807))

;; 1,200 tables of mixed operations, with the use clock wrapping inside every fifth one.
(def- test_engine () -> i64
  (let ((r i64 (call-leaf buf 2336)) (tb i64 (call-leaf zbuf 224)) (ids i64 (call-leaf zbuf 720))
        (evictions i64 0) (wraps i64 0) (it i64 0))
    (while (< it 1200)
      (set! wraps (+ wraps (call-leaf e_table tb r ids it)))
      (set! evictions (+ evictions (call-leaf tw tb 160)))
      (call-leaf e_free tb)
      (set! it (+ it 1)))
    (call-leaf ck (if (and (> wraps 100) (> evictions 10000)) 1 0) 270)
    (return 0)))

;; One table of the fuzz, returning how many times its clock wrapped.
(def- e_table ((tb i64) (r i64) (ids i64) (it i64)) -> i64
  (let ((op i64 0)
        (wraps i64 0)
        (rows i64 0)
        (scale f64 (call-leaf e_scale (mod (shr it 2) 7))))
    (call-leaf c_memset r 0 2336)
    (call-leaf c_memset tb 0 224)
    (set! rows (+ 1 (call-leaf umod (call-leaf e_rnd) 40)))
    (call-leaf ts tb 40 rows)
    (call-leaf ts r 0 rows)
    (call-leaf ts tb 48 5)
    (call-leaf ts tb 64 (bit-and it 1))
    (call-leaf ts r 16 (bit-and it 1))
    (call-leaf ts tb 56 (if (!= (bit-and it 2) 0) 8 0))
    (call-leaf ts r 24 (if (!= (bit-and it 2) 0) 8 0))
    (call-leaf ts tb 80 (call-leaf e_rnd))
    (call-leaf ts r 32 (call-leaf tw tb 80))
    (call-leaf ts tb 72 (call-leaf f64_bits scale))
    (call-leaf ts r 80 (call-leaf f32_bits_of scale))
    (call-leaf ck (if (and (= (call-leaf de_as_tab_init tb 223 0) 2)
                           (= (call-leaf de_as_tab_init tb 224 1) 1)) 1 0) 261)
    (call-leaf ck
      (if (and (= (call-leaf de_as_tab_init tb 224 0) 0)
            (= (call-leaf tw tb 72) (call-leaf tw r 80))
            (= (call-leaf tw tb 120) -1)
            (= (call-leaf tw tb 128) -1))
        1
        0)
      262)
    (call-leaf ck
      (if (and (>= (call-leaf tw tb 96) 16)
            (>= (call-leaf tw tb 96) (* 2 rows))
            (= (bit-and (call-leaf tw tb 96) (- (call-leaf tw tb 96) 1)) 0))
        1
        0)
      263)
    (call-leaf ck (call-leaf eqw (call-leaf tw tb 88)
                    (* rows (* 5 (if (= (call-leaf tw tb 56) 0) 4 2)))) 264)
    (call-leaf ck (call-leaf eqw (call-leaf tw tb 32)
                    (+ (bit-and (+ (call-leaf tw tb 88) 63) -64)
                       (+ (* rows 36) (* (call-leaf tw tb 96) 12)))) 265)
    (call-leaf e_alloc tb)
    (if (= (mod it 5) 0)
      (progn
        (call-leaf ts tb 112 (- -1 (call-leaf umod (call-leaf e_rnd) 400)))
        (call-leaf ts r 40 (call-leaf tw tb 112))))
    (while (< op 14)
      (set! wraps (+ wraps (call-leaf e_batch tb r ids)))
      (set! op (+ op 1)))
    (return wraps)))

;; One batch of ids in both implementations, then a full comparison and the backward dedup.
(def- e_batch ((tb i64) (r i64) (ids i64)) -> i64
  (let ((n i64 (+ 1 (call-leaf umod (call-leaf e_rnd) 90))) (range i64 0) (start i64 (call-leaf tw tb 112))
        (wide i64 0) (flags i64 0) (i i64 0) (s i64 0) (b i64 0)
        (row_b i64 (/ (call-leaf tw tb 88) (call-leaf tw tb 40))))
    (set! range (+ 1 (call-leaf umod (call-leaf e_rnd) (+ (* 2 (call-leaf tw tb 40)) 3))))
    (set! wide (bit-and (call-leaf e_rnd) 1))
    (set! flags (call-leaf umod (call-leaf e_rnd) 5))
    (if (> flags 2) (set! flags 1))
    (while (< i n)
      (call-leaf ws ids i (* (- (call-leaf umod (call-leaf e_rnd) range) 3) (if (= wide 1) 1000000007 1)))
      (if (= (call-leaf umod (call-leaf e_rnd) 9) 0)
        (call-leaf ws ids i (call-leaf e_end (call-leaf umod (call-leaf e_rnd) 7))))
      (set! s (call-leaf e_step tb (call-leaf w ids i) flags))
      (call-leaf ck (call-leaf eqw s (call-leaf ref_step r (call-leaf w ids i) flags)) 266)
      (set! b 0)
      (while (and (< b row_b) (= flags 2))
        (call-leaf stob (+ (+ (call-leaf tw tb 168) (* s row_b)) b) (bit-and (+ i b) 255))
        (call-leaf stob (+ (+ (+ r 1536) (* s row_b)) b) (bit-and (+ i b) 255))
        (set! b (+ b 1)))
      (set! i (+ i 1)))
    (call-leaf e_compare tb r)
    (call-leaf e_backward tb r ids n)
    (set! i 0)
    (while (< i (call-leaf tw tb 104))
      (call-leaf stof (+ (+ r 1376) (shl i 2)) (i64->f32 (+ 1 i)))
      (call-leaf stof (+ (call-leaf tw tb 176) (shl i 2)) (i64->f32 (+ 1 i)))
      (set! i (+ i 1)))
    (return (if (u< (call-leaf tw tb 112) start) 1 0))))

;; A table of rows rows holding keys 10 and up in its first n slots.
(def- e_small ((tb i64) (policy i64) (rows i64) (n i64) (scale i64)) -> i64
  (let ((i i64 0))
    (call-leaf c_memset tb 0 224)
    (call-leaf ts tb 40 rows)
    (call-leaf ts tb 48 5)
    (call-leaf ts tb 64 policy)
    (call-leaf ts tb 80 42)
    (call-leaf ts tb 72 (call-leaf f64_bits 0.5))
    (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_init tb 224 0) 0) 271)
    (if (!= scale 0) (call-leaf ts tb 72 scale))
    (call-leaf e_alloc tb)
    (while (< i n)
      (call-leaf ck (call-leaf eqw (call-leaf e_step tb (+ 10 i) 1) i) 272)
      (set! i (+ i 1)))
    (return 0)))

;; Bucket holding a slot.
(def- e_bucket ((tb i64) (slot i64)) -> i64
  (let ((p i64 0))
    (while (!= (call-leaf q (call-leaf tw tb 208) p) slot) (set! p (+ p 1)))
    (return p)))

;; A damaging value, by index.
(def- bad_v ((i i64)) -> i64
  (return (call-leaf fld_i (bytes "4~5~7~8~99~536870912~2147483647~-2147483648~-5~9223372036854775807~-9223372036854775808~4294967296") i 0)))

;; Every field a table operation reads back, set to every kind of bad value: refused, and never a trap.
(def- test_corrupt () -> i64
  (let ((tb i64 (call-leaf zbuf 224)) (i i64 0) (v i64 0) (policy i64 0))
    (call-leaf e_small tb 0 4 4 4290847557)
    (while (< i 20)
      (call-leaf ck (call-leaf eqw (call-leaf qu (call-leaf tw tb 168) i) 4290847557) 281)
      (set! i (+ i 1)))
    (call-leaf e_free tb)
    (while (< v 12)
      (set! policy 0)
      (while (< policy 2)
        (call-leaf corrupt_ends tb v policy)
        (call-leaf corrupt_shape tb v policy)
        (call-leaf corrupt_links tb v policy)
        (set! policy (+ policy 1)))
      (set! v (+ v 1)))
    (call-leaf corrupt_wrong tb)
    (return 0)))

;; List ends out of range, a size past the rows, an unknown policy, and a hash slot that isn'tb live.
(def- corrupt_ends ((tb i64) (v i64) (policy i64)) -> i64
  (let ((n i64 0)
        (tail i64 0)
        (f i64 0)
        (tick i64 0)
        (p i64 0)
        (i i64 0)
        (x i64 0))
    (while (and (< n 8) (= policy 0))
      (set! tail 0)
      (while (< tail 2)
        (call-leaf e_small tb 0 8 n 0)
        (set! tick (call-leaf tw tb 112))
        (call-leaf ts tb (if (= tail 1) 128 120) (call-leaf bad_v v))
        (if (and (!= n 0) (= v 0)) (call-leaf ts tb (if (= tail 1) 128 120) -1))
        (set! f 0)
        (while (< f 3)
          (call-leaf ck (if (and (= (call-leaf e_step tb 10 f) -2) (= (call-leaf e_step tb 99 f) -2)) 1 0) 282)
          (set! f (+ f 1)))
        (if (= n 0)
          (progn
            (call-leaf ts tb 120 (if (= tail 1) -1 0))
            (call-leaf ts tb 128 (if (= tail 1) 0 -1))
            (call-leaf ck (call-leaf eqw (call-leaf e_step tb 10 1) -2) 283)))
        (call-leaf ck (if (and (= (call-leaf tw tb 112) tick) (= (call-leaf tw tb 104) n)) 1 0) 284)
        (call-leaf e_free tb)
        (set! tail (+ tail 1)))
      (set! n (+ n 4)))
    (call-leaf e_small tb policy 4 4 0)
    (call-leaf ts tb 104 (if (= (call-leaf bad_v v) 4) 5 (call-leaf bad_v v)))
    (call-leaf ck (if (and (= (call-leaf e_step tb 10 0) -2) (= (call-leaf e_step tb 99 1) -2)) 1 0) 285)
    (call-leaf ts tb 104 4)
    (call-leaf ts tb 64 (call-leaf bad_v v))
    (call-leaf ck (call-leaf eqw (call-leaf e_step tb 10 0) -2) 286)
    (call-leaf e_free tb)
    (call-leaf e_small tb policy 8 4 0)
    (set! tick (call-leaf tw tb 112))
    (set! p (call-leaf e_bucket tb 1))
    (set! x (call-leaf ldi (call-leaf fld_word (call-leaf bad_v v))))
    (set! i 4)
    (while (< i 8)
      (call-leaf stoi (+ (+ (call-leaf tw tb 192) (* i 24)) 16) 0)
      (call-leaf stoi (+ (+ (call-leaf tw tb 192) (* i 24)) 20) 1)
      (set! i (+ i 1)))
    (if (>= x 4)
      (progn
        (call-leaf qs (call-leaf tw tb 208) p x)
        (set! f 0)
        (while (< f 3)
          (call-leaf ck (call-leaf eqw (call-leaf e_step tb 11 f) -2) 287)
          (set! f (+ f 1)))
        (call-leaf ck
          (if (and (= (call-leaf e_find tb 11) x)
                (= (call-leaf tw tb 112) tick)
                (= (call-leaf tw tb 104) 4))
            1
            0)
          288)))
    (call-leaf qs (call-leaf tw tb 208) p 1)
    (call-leaf ts tb 104 0)
    (call-leaf ts tb 120 -1)
    (call-leaf ts tb 128 -1)
    (set! f 0)
    (while (< f 3)
      (call-leaf ck (call-leaf eqw (call-leaf e_step tb 11 f) -2) 289)
      (set! f (+ f 1)))
    (call-leaf e_free tb)
    (return 0)))

;; Address of a word holding a value, so a narrowing load can read its low half.
(def- fld_word ((v i64)) -> i64
  (let ((p i64 (call-leaf buf 8)))
    (call-leaf sto p v)
    (return p)))

;; One shape field that differs from what create set, several that agree with each other but that create
;; never sets, and two traded against each other at the same weight size.
(def- corrupt_shape ((tb i64) (v i64) (policy i64)) -> i64
  (let ((f i64 0)
        (i i64 0)
        (off i64 0)
        (o i64 0)
        (x i64 0)
        (was i64 (call-leaf buf 224)))
    (while (< f 7)
      (call-leaf e_small tb policy 8 4 0)
      (set! off (call-leaf fld_i (bytes "40~48~56~96~88~32~216") f 0))
      (set! o (call-leaf tw tb off))
      (call-leaf c_memcpy was tb 224)
      (set! i 0)
      (while (< i 8)
        (set! x
          (cond
            ((= i 0) (call-leaf bad_v v))
            ((= i 1) 0)
            ((= i 2) -1)
            ((= i 3) (- o 1))
            ((= i 4) (+ o 1))
            ((= i 5) (* o 2))
            ((= i 6) (/ o 2))
            (t (* o 4))))
        (call-leaf ts tb off x)
        (call-leaf ck (if (or (= x o) (= (call-leaf de_as_tab_ok tb 224) 0)) 1 0) 291)
        (set! i (+ i 1)))
      (call-leaf c_memcpy tb was 224)
      (call-leaf ck (if (and (= (call-leaf de_as_tab_ok tb 224) 1)
                             (= (call-leaf de_as_tab_ok tb 223) 0)) 1 0) 292)
      (call-leaf e_free tb)
      (set! f (+ f 1)))
    (set! i 0)
    (while (< i 15)
      (let ((tab (slice u8) (bytes "536870913`1`0`2147483648`4~0`5`0`16`4~8`65537`0`16`4~8`0`0`16`4~8`5`1`16`2~16`5`0`16`4~1`5`0`8`4~2`5`0`4`4~16`5`8`64`2~20`5`8`48`2~1`1`0`16`4~8`65536`8`16`2~9`5`0`32`4~16`5`8`32`2~536870912`1`0`1073741824`4")))
        (call-leaf c_memset tb 0 224)
        (call-leaf ts tb 40 (call-leaf fld_i tab i 0))
        (call-leaf ts tb 48 (call-leaf fld_i tab i 1))
        (call-leaf ts tb 56 (call-leaf fld_i tab i 2))
        (call-leaf ts tb 96 (call-leaf fld_i tab i 3))
        (call-leaf ts tb 88 (* (* (call-leaf fld_i tab i 0) (call-leaf fld_i tab i 1)) (call-leaf fld_i tab i 4)))
        (call-leaf ts tb 64 policy)
        (call-leaf ts tb 120 -1)
        (call-leaf ts tb 128 -1)
        (call-leaf ts tb 216 (+ (call-leaf tw tb 88)
                              (+ (* (call-leaf fld_i tab i 0) 36) (* (call-leaf fld_i tab i 3) 12))))
        (call-leaf ts tb 32 (+ (bit-and (+ (call-leaf tw tb 88) 63) -64)
                              (+ (* (call-leaf fld_i tab i 0) 36) (* (call-leaf fld_i tab i 3) 12))))
        (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_ok tb 224) (if (>= i 10) 1 0)) 293))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 8)
      (let ((tab (slice u8) (bytes "6`8`8`6~5`8`8`5~4`2`8`1~1`64`8`8~8`4`8`8~8`5`7`5~2`1`2`2~1`3`1`16")))
        (call-leaf c_memset tb 0 224)
        (call-leaf ts tb 40 (call-leaf fld_i tab i 0))
        (call-leaf ts tb 48 (call-leaf fld_i tab i 1))
        (call-leaf ts tb 64 policy)
        (call-leaf ts tb 72 (call-leaf f64_bits 0.5))
        (call-leaf ck (if (and (= (call-leaf de_as_tab_init tb 224 0) 0)
                               (= (call-leaf de_as_tab_ok tb 224) 1)) 1 0) 294)
        (call-leaf ts tb 40 (call-leaf fld_i tab i 2))
        (call-leaf ts tb 48 (call-leaf fld_i tab i 3))
        (call-leaf ts tb 88 (* (* (call-leaf fld_i tab i 2) (call-leaf fld_i tab i 3)) 4))
        (call-leaf ck (call-leaf eqw (call-leaf de_as_tab_ok tb 224) 0) 295))
      (set! i (+ i 1)))
    (return 0)))

;; Bad links: list neighbors of a hit and of the evicted tail, heap position, root and children.
(def- corrupt_links ((tb i64) (v i64) (policy i64)) -> i64
  (let ((k i64 0) (x i64 (call-leaf ldi (call-leaf fld_word (call-leaf bad_v v)))) (m i64 0)
        (was i64 (call-leaf buf 96)) (i i64 0))
    (while (< k 2)
      (if (!= (if (or (= x -1) (and (>= x 0) (< x 4))) 1 0) 1)
        (progn
          (call-leaf e_small tb policy 4 4 0)
          (set! m (call-leaf tw tb 192))
          (call-leaf stoi (+ (+ m 24) (if (= k 1) 20 16)) x)
          (if (= policy 0) (call-leaf c_memcpy was m 96))
          (call-leaf ck (call-leaf eqw (call-leaf e_step tb (if (and (= policy 1) (= k 1)) 10 11) 0) -2) 301)
          (if (= policy 0) (call-leaf ck (call-leaf eqw (call-leaf c_memcmp was m 96) 0) 302))
          (call-leaf e_free tb)
          (if (and (= policy 0) (= k 0)) (call-leaf corrupt_head tb x))
          (call-leaf e_small tb policy 4 4 0)
          (set! m (call-leaf tw tb 192))
          (call-leaf stoi (+ m (if (and (= k 1) (= policy 0)) 16 20)) x)
          (call-leaf ck (call-leaf eqw (call-leaf e_step tb 99 1) -2) 304)
          (call-leaf e_free tb)
          (call-leaf e_small tb policy 8 4 0)
          (set! m (call-leaf tw tb 192))
          (set! i 0)
          (while (< i 8)
            (call-leaf stoi (+ (+ m (* i 24)) 20) x)
            (set! i (+ i 1)))
          (if (= policy 1)
            (call-leaf ck (if (and (= (call-leaf e_step tb 10 0) -2) (= (call-leaf e_step tb 99 1) -2)) 1 0) 305))
          (call-leaf e_free tb)))
      (set! k (+ k 1)))
    (return 0)))

;; The list head must have no previous row.
(def- corrupt_head ((tb i64) (x i64)) -> i64
  (let ((m i64 0))
    (call-leaf e_small tb 0 4 4 0)
    (set! m (call-leaf tw tb 192))
    (call-leaf ck (call-leaf eqw (call-leaf tw tb 120) 3) 303)
    (call-leaf stoi (+ (+ m 72) 16) x)
    (call-leaf ck (call-leaf eqw (call-leaf e_step tb 13 0) -2) 306)
    (call-leaf stoi (+ (+ m 72) 16) 1)
    (call-leaf ck (if (and (= (call-leaf e_step tb 13 0) -2) (= (call-leaf tw tb 120) 3)) 1 0) 307)
    (call-leaf e_free tb)
    (return 0)))

;; Links in range but wrong, no empty bucket, a missing victim ky, and arrays shorter than the table says.
(def- corrupt_wrong ((tb i64)) -> i64
  (let ((m i64 0)
        (was i64 (call-leaf buf 96))
        (tick i64 0)
        (policy i64 0))
    (call-leaf e_small tb 0 4 4 0)
    (call-leaf stoi (+ (+ (call-leaf tw tb 192) 24) 20) -1)
    (call-leaf ck (if (and (= (call-leaf e_step tb 11 0) -2) (= (call-leaf tw tb 128) 0)) 1 0) 311)
    (call-leaf e_free tb)
    (call-leaf e_small tb 1 4 4 0)
    (set! m (call-leaf tw tb 192))
    (set! tick (call-leaf tw tb 112))
    (call-leaf stoi (+ (+ m 24) 16) 0)
    (call-leaf c_memcpy was m 96)
    (call-leaf ck
      (if (and (= (call-leaf e_step tb 11 0) -2)
            (= (call-leaf tw tb 112) tick)
            (= (call-leaf c_memcmp was m 96) 0))
        1
        0)
      312)
    (call-leaf e_free tb)
    (call-leaf e_small tb 1 8 4 0)
    (call-leaf stoi (+ (+ (call-leaf tw tb 192) 48) 20) 4)
    (call-leaf ck (call-leaf eqw (call-leaf e_step tb 10 0) -2) 313)
    (call-leaf e_free tb)
    (while (< policy 2)
      (call-leaf corrupt_full tb policy)
      (set! policy (+ policy 1)))
    (return 0)))

;; A full hash, a victim that can'tb be found, short weights, and a bucket index past the hash.
(def- corrupt_full ((tb i64) (policy i64)) -> i64
  (let ((p i64 0) (f i64 0) (full i64 0) (init i64 0))
    (call-leaf e_small tb policy 8 4 0)
    (while (< p (call-leaf tw tb 96))
      (if (< (call-leaf q (call-leaf tw tb 208) p) 0)
        (progn
          (call-leaf qs (call-leaf tw tb 208) p 0)
          (call-leaf ws (call-leaf tw tb 200) p (- -99 p))))
      (set! p (+ p 1)))
    (while (< f 3)
      (call-leaf ck (call-leaf eqw (call-leaf e_step tb 12345 f) -2) 314)
      (set! f (+ f 1)))
    (call-leaf e_free tb)
    (call-leaf e_small tb policy 4 4 0)
    (call-leaf ws (call-leaf tw tb 184) 0 777)
    (call-leaf ck (if (and (= (call-leaf e_step tb 99 1) -2) (= (call-leaf tw tb 160) 0)) 1 0) 315)
    (call-leaf ws (call-leaf tw tb 184) 0 11)
    (call-leaf ck (if (and (= (call-leaf e_step tb 99 2) -2) (= (call-leaf tw tb 160) 0)) 1 0) 316)
    (call-leaf e_free tb)
    (while (< full 2)
      (set! init 0)
      (while (< init 2)
        (call-leaf corrupt_short tb policy full init)
        (set! init (+ init 1)))
      (set! full (+ full 1)))
    (call-leaf e_small tb policy 8 4 0)
    (call-leaf ck (call-leaf eqw (call-leaf e_insert_at tb (call-leaf tw tb 96) 1
                    (call-leaf tw tb 88)) -2) 319)
    (call-leaf ck (if (and (= (call-leaf e_insert_at tb -1 1 (call-leaf tw tb 88)) -2)
                           (= (call-leaf tw tb 104) 4)) 1 0) 320)
    (call-leaf e_free tb)
    (return 0)))

;; One insert with a named bucket and weight size, for the refusal checks.
(def- e_insert_at ((tb i64) (atx i64) (init i64) (wb i64)) -> i64
  (return (call-leaf de_as_insert tb 224 (call-leaf tw tb 192) 192 (call-leaf tw tb 184) 64
            (call-leaf tw tb 200) (* (call-leaf tw tb 96) 8) (call-leaf tw tb 208) (* (call-leaf tw tb 96) 4)
            (call-leaf tw tb 168) wb 99 atx init)))

;; Weights shorter than the table says change no byte of anything, and the right size then inserts.
(def- corrupt_short ((tb i64) (policy i64) (full i64) (init i64)) -> i64
  (let ((was i64 (call-leaf buf 32)) (wt i64 (call-leaf buf 224)) (i i64 0) (at i64 0))
    (call-leaf e_small tb policy 8 (if (= full 1) 8 4) 0)
    (call-leaf c_memcpy wt tb 224)
    (while (< i 4)
      (let ((n i64 (if (= i 0) 192 (if (= i 1) 64 (if (= i 2) (* (call-leaf tw tb 96) 8) (* (call-leaf tw tb 96) 4))))))
        (call-leaf ws was i (call-leaf c_malloc n))
        (call-leaf c_memcpy (call-leaf w was i) (call-leaf tw tb (call-leaf fld_i (bytes "192~184~200~208") i 0)) n))
      (set! i (+ i 1)))
    (set! at (- -1 (call-leaf e_find tb 99)))
    (call-leaf ck (if (>= at 0) 1 0) 317)
    (call-leaf ck (call-leaf eqw (call-leaf e_insert_at tb at init (- (call-leaf tw tb 88) 1)) -2) 318)
    (call-leaf ck (call-leaf eqw (call-leaf c_memcmp wt tb 224) 0) 321)
    (set! i 0)
    (while (< i 4)
      (let ((n i64 (if (= i 0) 192 (if (= i 1) 64 (if (= i 2) (* (call-leaf tw wt 96) 8) (* (call-leaf tw wt 96) 4))))))
        (call-leaf ck (call-leaf eqw (call-leaf c_memcmp (call-leaf w was i) (call-leaf tw tb (call-leaf fld_i (bytes "192~184~200~208") i 0)) n) 0) 322)
        (call-leaf c_free (call-leaf w was i)))
      (set! i (+ i 1)))
    (call-leaf ck (call-leaf eqw (call-leaf e_insert_at tb at init (call-leaf tw tb 88))
                    (if (= full 1) 0 4)) 323)
    (call-leaf e_free tb)
    (return 0)))
