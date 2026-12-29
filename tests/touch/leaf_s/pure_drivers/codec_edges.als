;;; Calls the wire codec where a wrong bound, a signed comparison or another order of loads and stores shows: inputs that
;;; end or start next to memory that can't be read, extreme budgets and arena sizes, outputs that overlap the input, and
;;; the depth and node limits. test_codec_leaf_s.aln joins this file to the leaves. Each family folds what its calls
;;; return and store into a digest. The pins are the digests of the C codec that am_codec_leaf_s.als replaced.
;;;
;;; b is a buffer of 3,400,000 bytes, by offset: 0 context, 128 arena, 160 values, 192 a second arena record, 256 outputs,
;;; 504 its own address, 640 a fixture's bytes, 1024 a patch or effect writer, 2048 the region for overlaps and
;;; descriptors, 4096 arena bytes. The 64 KiB before the address `end` are accessible too. Nothing behind them is, and on
;;; native targets nothing before them.

(struct-layout EdgeWord (word usize))

;; Typed views of two addresses.
(def- e8 ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- e16 ((a i64) (b i64)) -> (values (ptr u16 mut) (ptr u16 mut)) (return (values a b)))
(def- e32 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- e64 ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))

;; The entries under test, with plain addresses.
(def- x-events ((profile i64) (p i64) (n i64) (hdr i64) (recs i64) (max i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (h (ptr u32 mut))) (call-leaf e32 p hdr)
    (let-mv ((r (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 recs 0)
      (return (call-leaf am_amev_decode_profile profile q n h r max)))))
(def- x-effects ((p i64) (n i64) (epoch i64) (count i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (e (ptr u32 mut))) (call-leaf e32 p epoch)
    (let-mv ((c (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf e32 count 0)
      (return (call-leaf am_amef_parse_header q n e c)))))
(def- x-replies ((p i64) (n i64) (round i64) (token i64) (gen i64) (count i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (g (ptr u32 mut))) (call-leaf e32 p gen)
    (let-mv ((c (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf e32 count 0)
      (let-mv ((r (ptr u16 mut)) (y (ptr u16 mut))) (call-leaf e16 round 0)
        (let-mv ((k (ptr u64 mut)) (x (ptr u64 mut))) (call-leaf e64 token 0)
          (return (call-leaf am_ammr_parse_header q n r k g c)))))))
(def- x-patch ((p i64) (n i64) (flags i64) (epoch i64) (seq i64) (count i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (e (ptr u32 mut))) (call-leaf e32 p epoch)
    (let-mv ((s (ptr u32 mut)) (c (ptr u32 mut))) (call-leaf e32 seq count)
      (let-mv ((f (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf e16 flags 0)
        (return (call-leaf am_ambp_parse_header q n f e s c))))))
(def- x-op ((p i64) (n i64) (pos i64) (op i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 p 0)
    (let-mv ((at (ptr u32 mut)) (o (ptr u32 mut))) (call-leaf e32 pos op)
      (return (call-leaf am_ambp_next_op_profile 2 q n at o)))))
(def- x-state ((p i64) (n i64) (hash i64) (desc i64) (desc_len i64) (off i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (d (ptr u32 mut))) (call-leaf e32 p desc)
    (let-mv ((l (ptr u32 mut)) (v (ptr u32 mut))) (call-leaf e32 desc_len off)
      (let-mv ((h (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf e64 hash 0)
        (return (call-leaf am_amst_header q n h d l v))))))
(def- x-direct ((c i64) (p i64) (n i64) (desc i64) (dn i64) (out i64)) -> i64
  (let-mv ((x (ptr u8 mut)) (d (ptr u8 mut))) (call-leaf e8 c desc)
    (let-mv ((q (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf e32 p 0)
      (let-mv ((o (ptr u64 mut)) (y (ptr u64 mut))) (call-leaf e64 out 0)
        (return (call-leaf am_amst_decode_direct x q n d dn o))))))
(def- x-any ((c i64) (p i64) (n i64) (out i64)) -> i64
  (let-mv ((x (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 c 0)
    (let-mv ((q (ptr u32 mut)) (y (ptr u32 mut))) (call-leaf e32 p 0)
      (let-mv ((o (ptr u64 mut)) (w (ptr u64 mut))) (call-leaf e64 out 0)
        (return (call-leaf am_amst_decode_amstval x q n o))))))
(def- x-encode ((c i64) (v i64) (desc i64) (dn i64) (out i64) (cap i64) (out_len i64)) -> i64
  (let-mv ((x (ptr u8 mut)) (d (ptr u8 mut))) (call-leaf e8 c desc)
    (let-mv ((o (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 out 0)
      (let-mv ((l (ptr u32 mut)) (y (ptr u32 mut))) (call-leaf e32 out_len 0)
        (return (call-leaf am_amst_encode x v d dn o cap l))))))
(def- x-conforms ((c i64) (v i64) (desc i64) (dn i64)) -> i64
  (let-mv ((x (ptr u8 mut)) (d (ptr u8 mut))) (call-leaf e8 c desc)
    (return (call-leaf am_state_conforms x v d dn))))
(def- x-index ((c i64) (desc i64) (dn i64) (types i64) (count i64)) -> i64
  (let-mv ((x (ptr u8 mut)) (d (ptr u8 mut))) (call-leaf e8 c desc)
    (let-mv ((ty (ptr u32 mut)) (n (ptr u32 mut))) (call-leaf e32 types count)
      (return (call-leaf am_sd_index x d dn ty n)))))
(def- x-hash ((p i64) (n i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 p 0) (return (call-leaf am_schema_hash q n))))
(def- x-write ((p i64) (cap i64) (rec i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (r (ptr u32 mut))) (call-leaf e32 p rec) (return (call-leaf am_amev_write_record q cap r))))

;; The entries that take only text or a descriptor of n bytes: 0 schema, 1 hash, 2 ID, 3 route, 4 NUL, 5 payload, 6 UTF-8.
(def- x-text ((k i64) (p i64) (n i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 p 0)
    (return (cond ((= k 0) (call-leaf am_schema_check q n)) ((= k 1) (call-leaf am_schema_hash q n))
                  ((= k 2) (call-leaf am_ascii_id_valid q n 64)) ((= k 3) (call-leaf am_deep_link_route_valid q n))
                  ((= k 4) (call-leaf am_bytes_have_nul q n)) ((= k 5) (call-leaf am_eff_native_validate_payload q n))
                  (t (call-leaf am_codec_s_utf8 q n))))))

;; Start a writer at w for `at` bytes that are already in buf, append n bytes from s with one of the entries that take
;; text, and return the new length: 0 an effect, 1 a string property, 2 a presentation entry.
(def- x-append ((k i64) (w i64) (buf i64) (at i64) (s i64) (n i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf e32 w 0)
    (let-mv ((b (ptr u8 mut)) (text (ptr u8 mut))) (call-leaf e8 buf s)
      (let ((len i64 (+ (shr (sizeof EdgeWord) 2) 1)) (rc i64 0))
        (if (= k 0) (call-leaf am_amef_begin q b 400) (call-leaf am_pw_begin q b 400 0))
        (ptr-put-u32! q len at)
        (cond
          ((= k 0) (set! rc (call-leaf am_amef_add q 0x01020304 5 text n)))
          ((= k 1) (call-leaf am_pw_set_str q 0x01020304 0x0506 text n))
          (t (call-leaf am_pw_present_entry q 0x01020304 0x05060708 9 text n)))
        (return (+ rc (ptr-load-u32 q len)))))))

;;; Digests and fixtures.

;; Fold v, or the n bytes of b from `at` on, into a digest.
(def- e-mix ((h i64) (v i64)) -> i64
  (let ((x i64 (* (bit-xor h v) 0x100000001b3))) (return (bit-xor x (shr x 29)))))
(def- e-fold ((b (slice u8)) (at i64) (n i64) (h i64)) -> i64
  (let ((i i64 0) (x i64 h))
    (while (<= i (- n 8))
      (set! x (call-leaf e-mix x (load-u64 b (+ at i))))
      (set! i (+ i 8)))
    (while (< i n)
      (set! x (call-leaf e-mix x (at b (+ at i))))
      (set! i (+ i 1)))
    (return x)))

;; Replace the pointer at `at`, if it is p, by a word that does not depend on the address or its width.
(def- e-rel ((b (slice u8 mut)) (at i64) (p i64)) -> i64
  (let ((v i64 (if (= (sizeof EdgeWord) 8) (load-u64 b at) (load-u32 b at))))
    (if (= v p) (put-u64! b at 0x7265746e696f70))
    (return 0)))

;; Copy n bytes of b to an address.
(def- e-place ((b (slice u8)) (from i64) (to i64) (n i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf e8 to 0)
    (let ((i i64 0))
      (while (< i n)
        (ptr-put-u8! q i (at b (+ from i)))
        (set! i (+ i 1)))
      (return to))))
(def- e-word ((b (slice u8 mut)) (at i64) (v i64)) -> i64
  (if (= (sizeof EdgeWord) 8) (put-u64! b at v) (put-u32! b at (bit-and v 4294967295)))
  (return 0))

;; A context with one arena that has `cap` of its bytes from `base` on.
(def- e-reset ((b (slice u8 mut)) (work i64) (base i64) (cap i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (w i64 (sizeof EdgeWord)))
    (slice-memset! b 0 0 192)
    (call-leaf e-word b w (+ a 128))
    (call-leaf e-word b (* 2 w) (+ a 128))
    (put-u32! b (* 10 w) 1)
    (put-u64! b (+ (* 10 w) 16) work)
    (call-leaf e-word b 128 base)
    (call-leaf e-word b (+ 128 w) cap)
    (return a)))
(def- e-work ((b (slice u8))) -> i64 (return (load-u64 b (+ (* 10 (sizeof EdgeWord)) 16))))
(def- e-trap ((b (slice u8))) -> i64 (return (load-u32 b (+ (* 10 (sizeof EdgeWord)) 28))))
(def- e-used ((b (slice u8))) -> i64
  (return (if (= (sizeof EdgeWord) 8) (load-u64 b 144) (load-u32 b 136))))

;; Fold a status, the arena mark, the work left, the trap and the value at 160, whose address part is relative.
(def- e-outcome ((b (slice u8)) (h i64) (rc i64)) -> i64
  (let ((v i64 (load-u64 b 160)))
    (if (> (bit-and v 7) 1) (set! v (- v (load-u64 b 504))))
    (return (call-leaf e-mix (call-leaf e-mix (call-leaf e-mix (call-leaf e-mix (call-leaf e-mix h rc) (call-leaf e-used b))
                                                (call-leaf e-work b)) (call-leaf e-trap b)) v))))

;; ADT A is N or S of an A and an i59. Struct B has an A x, a list y of strings and a boolean z. The root is a vector of B.
(const-table Schema (array u8 47)
  (2 0  7 1 0 65 2 0 1 0 78 0 0 1 0 83 2 0 8 0 0 2  6 1 0 66 3 0 1 0 120 8 0 0 1 0 121 4 3 1 0 122 1  5 8 1 0))
;; A vector of one B: S of N and 7, the strings "\xc3\xa9" and "", and true.
(const-table State (array u8 66)
  (5 1 0 0 0  6 1 0 66 3 0  1 0 120  7 1 0 65 1 0 83 2 0  7 1 0 65 1 0 78 0 0  2 7 0 0 0 0 0 0 0
   1 0 121  4 2 0 0 0  3 2 0 0 0 195 169  3 0 0 0 0  1 0 122  1 1))
;; A deep link to "/a", then a text change to "\xc3\xa9". The header claims both.
(const-table Events (array u8 112)
  (65 77 69 86 1 0 1 0 5 0 0 0 6 0 0 0 2 0 0 0
   14 0 2 0  0 0 0 0  0 0 0 0  9 0 0 0  0 0 0 0 0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  47 97
   4 0 2 0  1 0 0 0  2 0 0 0  10 0 0 0  0 0 0 0 0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  0 0 0 0  195 169))
;; One operation of each shape: create, remove child, insert child, i32, string, unset, bind, frame, list window, scroll
;; and a stack of two screens.
(const-table Patch (array u8 207)
  (65 77 66 80 1 0 1 0 7 0 0 0 8 0 0 0 11 0 0 0
   1 5 0 0 0 3  4 1 0 0 0 2 0 0 0  7 1 0 0 0 2 0 0 0 3 0 0 0  8 5 0 0 0 3 0 32 0 0 0
   9 5 0 0 0 100 0 2 0 195 169  10 5 0 0 0 100 0  11 5 0 0 0 2 7 0 0 0
   12 5 0 0 0 1 0 0 0 2 0 0 0 3 0 0 0 4 0 0 0
   13 5 0 0 0 6 0 0 0 10 0 0 0 1 0 0 0 3 0 0 0 20 0 0 0 200 0 0 0 0 0 0 0 20 0 0 0 0 0 0 0 5 0 0 0 0 0 0 0
   7 0 0 0 8 0 0 0
   14 5 0 0 0 9 0 0 0 0 0 0 0 4 0 0 0
   3 2 1 0 0 0 2 0 0 0 1 1 0 65 2 0 0 0 3 0 0 0 2 0 0))
;; Two effects, of 3 bytes and of none.
(const-table Effects (array u8 35)
  (65 77 69 70 1 0 0 0 3 0 0 0 2 0 0 0  7 0 0 0 6 0 3 0 97 98 99  8 0 0 0 6 0 0 0))
;; Two replies.
(const-table Replies (array u8 48)
  (65 77 77 82 1 0 3 0 1 2 3 4 5 6 7 8 9 0 0 0 2 0 0 0  1 0 0 0 2 0 0 0 3 0 0 0  4 0 0 0 5 0 0 0 6 0 0 0))
;; "svc", a newline and a body with one character of 3 bytes.
(const-table Payload (array u8 12) (115 118 99 10 97 226 130 172 98 99 100 101))

;; Byte i of fixture k, from its table. It is a leaf of its own, because --verify-ir can take the byte for a table's
;; address where all these branches meet a store.
(def- e-byte ((k i64) (i i64)) -> i64
  (cond
    ((= k 0) (return (table-ref Events i)))
    ((= k 1) (return (table-ref Effects i)))
    ((= k 2) (return (table-ref Replies i)))
    ((= k 3) (return (table-ref Patch i)))
    ((= k 4)
     (cond
       ((< i 20) (return 0))
       ((< i 67) (return (table-ref Schema (- i 20))))
       (t (return (table-ref State (- i 67))))))
    ((= k 5) (return (table-ref Schema i)))
    ((= k 6) (return (table-ref Payload i)))
    ((= k 8) (cond ((< i 20) (return (table-ref Events i))) ((< i 64) (return (table-ref Events (+ i 46)))) (t (return 97))))
    (t (return (if (= i 0) 47 97)))))

;; Write fixture k at 640 and return its length: 0 events, 1 effects, 2 replies, 3 a patch, 4 a snapshot, 5 its
;; descriptor, 6 a payload, 7 a route and 8 events whose first has so much text that the second has no bytes left.
(def- e-fixture ((b (slice u8 mut)) (k i64)) -> i64
  (let ((n i64 (cond ((= k 0) 112) ((= k 1) 35) ((= k 2) 48) ((= k 3) 207) ((= k 4) 133) ((= k 5) 47) ((= k 8) 108) (t 12)))
        (i i64 0))
    (while (< i n)
      (put! b (+ 640 i) (call-leaf e-byte k i))
      (set! i (+ i 1)))
    (if (= k 8) (put! b 662 44))
    (if (= k 4)
      (progn
        (put-u64! b 640 0x154534d41)
        (put-u64! b 648 (call-leaf x-hash (+ (load-u64 b 504) 660) 47))
        (put-u32! b 656 47)))
    (return n)))

;;; Truncated inputs.

;; Fold one operation: 32-bit fields up to 44, text and its length, 32-bit fields up to 84, 64-bit fields up to 112, and
;; the payload with its length. Where pointers have 4 bytes, the text is at 44 and the payload at 112.
(def- e-op ((b (slice u8)) (at i64) (p i64) (h i64)) -> i64
  (let ((i i64 0) (x i64 h) (wide i64 (if (= (sizeof EdgeWord) 8) 1 0)))
    (while (< i 44)
      (set! x (call-leaf e-mix x (load-u32 b (+ at i))))
      (set! i (+ i 4)))
    (let ((s i64 (if (= wide 1) (load-u64 b (+ at 48)) (load-u32 b (+ at 44)))))
      (set! x (call-leaf e-mix x (if (= s 0) -1 (- s p)))))
    (set! i (if (= wide 1) 56 48))
    (while (< i (if (= wide 1) 88 80))
      (set! x (call-leaf e-mix x (load-u32 b (+ at i))))
      (set! i (+ i 4)))
    (while (< i (if (= wide 1) 120 112))
      (set! x (call-leaf e-mix x (load-u64 b (+ at i))))
      (set! i (+ i 8)))
    (let ((s i64 (if (= wide 1) (load-u64 b (+ at 120)) (load-u32 b (+ at 112)))))
      (return (call-leaf e-mix (call-leaf e-mix x (if (= s 0) -1 (- s p)))
                (load-u32 b (+ at (if (= wide 1) 128 116))))))))

;; Read operations from 20 on until one is refused. Nothing behind an AmBpOp may change. A refusal inside the packet comes
;; after the record is cleared, so its last word, the payload's length, is 0 then.
(def- e-ops ((b (slice u8 mut)) (p i64) (n i64) (h i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (x i64 h) (rc i64 0) (size i64 (if (= (sizeof EdgeWord) 8) 136 120)) (i i64 0))
    (slice-memset! b 256 0 16)
    (put-u32! b 256 20)
    (while (= rc 0)
      (slice-memset! b 272 165 192)
      (set! rc (call-leaf x-op p n (+ a 256) (+ a 272)))
      (set! x (call-leaf e-mix (call-leaf e-mix x rc) (load-u64 b 256)))
      (if (= rc 0) (set! x (call-leaf e-op b 272 p x))
        (if (and (u< (if (= size 136) (load-u64 b 256) (load-u32 b 256)) n)
                 (!= (load-u32 b (+ 272 (if (= size 136) 128 116))) 0)) (return 0)))
      (set! i size)
      (while (< i 192)
        (if (!= (at b (+ 272 i)) 165) (return 0))
        (set! i (+ i 1))))
    (return x)))

;; Parse the n bytes at p as fixture k would be, and fold the status and the outputs.
(def- e-parse ((b (slice u8 mut)) (k i64) (p i64) (n i64) (v i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (h i64 1) (i i64 0) (rc i64 0))
    (slice-memset! b 256 165 192)
    (cond
      ((or (= k 0) (= k 8))
       (set! rc (call-leaf x-events 2 p n (+ a 256) (+ a 272) 2))
       (call-leaf e-rel b 328 (+ p 64))
       (call-leaf e-rel b 392 (+ p 110)))
      ((= k 1) (set! rc (call-leaf x-effects p n (+ a 256) (+ a 264))))
      ((= k 2) (set! rc (call-leaf x-replies p n (+ a 256) (+ a 264) (+ a 272) (+ a 280))))
      ((= k 3)
       (set! rc (call-leaf x-patch p n (+ a 256) (+ a 264) (+ a 272) (+ a 280)))
       (set! h (call-leaf e-fold b 256 32 h))
       (set! h (call-leaf e-ops b p n h))
       (if (= h 0) (return 0))
       (slice-memset! b 256 0 192))
      ((= k 4)
       (set! rc (call-leaf x-state p n (+ a 256) (+ a 264) (+ a 272) (+ a 280)))
       (call-leaf e-rel b 264 (+ p 20))
       (call-leaf e-reset b 1000 (+ a 4096) 6144)
       (set! h (call-leaf e-outcome b h (call-leaf x-direct a p n (+ a 2048) 47 (+ a 160))))
       (call-leaf e-reset b 1000 (+ a 4096) 6144)
       (set! h (call-leaf e-outcome b h (call-leaf x-any a p n (+ a 160)))))
      (t
       (while (< i 7)
         (set! h (call-leaf e-mix h (call-leaf x-text i p n)))
         (set! i (+ i 1)))
       ;; As a descriptor: its types' offsets, and v checked and encoded against it.
       (call-leaf e-reset b 1000 (+ a 4096) 6144)
       (set! rc (call-leaf x-index a p n (+ a 256) (+ a 264)))
       (call-leaf e-rel b 256 (+ a 4096))
       (call-leaf e-reset b 1000 (+ a 12288) 1024)
       (call-leaf e-word b (* 3 (sizeof EdgeWord)) (+ a 192))
       (call-leaf e-word b 192 (+ a 14336))
       (call-leaf e-word b (+ 192 (* 2 (sizeof EdgeWord))) 1024)
       (put-u32! b (* 10 (sizeof EdgeWord)) 2)
       (set! h (call-leaf e-outcome b h (call-leaf x-conforms a v p n)))
       (put-u32! b 448 0)
       (set! h (call-leaf e-outcome b h (call-leaf x-encode a v p n (+ a 2560) 512 (+ a 448))))
       (set! h (call-leaf e-fold b 2560 (load-u32 b 448) h))))
    (return (call-leaf e-fold b 256 192 (call-leaf e-mix h rc)))))

;; Decode the snapshot of fixture 4 into an arena at 14336 and return its value.
(def- e-value ((b (slice u8 mut))) -> i64
  (let ((a i64 (load-u64 b 504)) (i i64 0))
    (while (< i 47)
      (put! b (+ 2048 i) (table-ref Schema i))
      (set! i (+ i 1)))
    (call-leaf e-fixture b 4)
    (call-leaf e-reset b 1000 (+ a 14336) 1024)
    (if (!= (call-leaf x-direct a (+ a 640) 133 (+ a 2048) 47 (+ a 160)) 0) (return 0))
    (return (load-u64 b 160))))

;; Every fixture cut at every length, in the middle of memory with 0xff behind it, at the end of memory and at its start.
(def- e-cuts ((b (slice u8 mut)) (end i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (h i64 1) (k i64 0) (v i64 (call-leaf e-value b)))
    (if (= v 0) (return 0))
    (while (< k 9)
      (let ((full i64 (call-leaf e-fixture b k)) (n i64 0))
        (while (<= n full)
          (slice-memset! b 3072 255 512)
          (slice-memcpy! b 3072 b 640 n)
          (let ((x i64 (call-leaf e-parse b k (+ a 3072) n v))
                (y i64 (call-leaf e-parse b k (call-leaf e-place b 640 (- end n) n) n v))
                (z i64 (call-leaf e-parse b k (call-leaf e-place b 640 (- end 65536) n) n v)))
            (if (or (= x 0) (!= x y) (!= x z)) (return 0))
            (set! h (call-leaf e-mix h x)))
          (set! n (+ n 1))))
      (set! k (+ k 1)))
    (return h)))

;;; Objects at the edges of their arena.

;; Check and encode v against the descriptor of n bytes at 2048, after `deep` more vectors around it.
(def- e-try ((b (slice u8 mut)) (v i64) (n i64) (h i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (x i64 0))
    (set! x (call-leaf e-mix h (call-leaf x-conforms a v (+ a 2048) n)))
    (put-u32! b 448 0)
    (slice-memset! b 2560 165 128)
    (set! x (call-leaf e-mix x (call-leaf x-encode a v (+ a 2048) n (+ a 2560) 128 (+ a 448))))
    (return (call-leaf e-mix (call-leaf e-fold b 2560 128 x) (load-u32 b 448)))))

;; Objects of each kind that claim up to 40 bytes and have room for 0 to 32 before the end of memory, then values that
;; name the start of memory and what lies before it. The struct has no fields.
(def- e-objects ((b (slice u8 mut)) (end i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (h i64 1) (tag i64 2) (w i64 (sizeof EdgeWord)) (n i64 0))
    (while (<= tag 6)
      (if (!= tag 5)
        (progn
          (put-u64! b 2048 (cond ((= tag 2) 0x30000) ((= tag 3) 0x50000) ((= tag 6) 0x40000) (t 0x420001060001)))
          (put-u32! b 2056 8)
          (set! n (cond ((= tag 2) 3) ((= tag 4) 11) (t 4)))
          (let ((room i64 0))
            (while (<= room 32)
              (let ((len i64 0) (p i64 (- (- end 8) room)))
                (while (<= len 40)
                  (put-u32! b 640 tag)
                  (put-u32! b 644 len)
                  (slice-memset! b 648 0 32)
                  (put-u64! b 648 (cond ((= tag 4) 0x10000) ((= tag 2) 0x6161616161616161) (t 1)))
                  (if (= tag 6) (put-u64! b 656 1))
                  (if (= tag 3) (progn (put-u64! b 656 1) (put-u64! b 664 1) (put-u64! b 672 1)))
                  (call-leaf e-place b 640 p (+ room 8))
                  (call-leaf e-reset b 1000 (+ a 12288) 1024)
                  (call-leaf e-word b (* 3 w) (+ a 192))
                  (call-leaf e-word b 192 (- end 128))
                  (call-leaf e-word b (+ 192 (* 2 w)) 128)
                  (put-u32! b (* 10 w) 2)
                  (set! h (call-leaf e-try b (+ p tag) n h))
                  (set! len (+ len 1))))
              (set! room (+ room 8))))
          ;; The same as the first object of the memory, and 8 bytes before it.
          (put-u32! b 644 (cond ((= tag 4) 8) ((= tag 6) 16) (t 0)))
          (call-leaf e-place b 640 (- end 65536) 32)
          (call-leaf e-word b 192 (- end 65536))
          (set! h (call-leaf e-try b (+ (- end 65536) tag) n h))
          (set! h (call-leaf e-try b (+ (- end 65544) tag) n h))
          ;; An arena that holds one header and nothing else, in the last bytes of the memory. The empty string and the
          ;; empty vector fit.
          (call-leaf e-place b 640 (- end 8) 8)
          (call-leaf e-word b 192 (- end 8))
          (call-leaf e-word b (+ 192 (* 2 w)) 8)
          (set! h (call-leaf e-try b (+ (- end 8) tag) n h))
          ;; An arena whose used size is the largest number there is.
          (call-leaf e-word b 192 8)
          (call-leaf e-word b (+ 192 (* 2 w)) -1)
          (set! h (call-leaf e-try b (+ (- end 65536) tag) n h))))
      (set! tag (+ tag 1)))
    (return h)))

;;; Budgets and arena sizes.

;; Budget number i: the lowest and highest numbers, then those around 0 and up to more than any call here needs.
(def- e-budget ((i i64)) -> i64
  (return (cond ((= i 0) -0x8000000000000000) ((= i 1) -0x7fffffffffffffff) ((= i 2) -0x7fffffffffffffe0)
                ((= i 3) 0x7fffffffffffffff) ((= i 4) -4294967296) (t (- i 6)))))
(def- e-budgets ((b (slice u8 mut)) (end i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (h i64 1) (i i64 0) (w i64 (sizeof EdgeWord)) (v i64 (call-leaf e-value b)))
    (if (= v 0) (return 0))
    (while (< i 48)
      (let ((k i64 0))
        (while (< k 4)
          (call-leaf e-reset b (call-leaf e-budget i) (+ a 4096) 6144)
          (call-leaf e-word b (* 3 w) (+ a 192))
          (call-leaf e-word b 192 (+ a 14336))
          (call-leaf e-word b (+ 192 (* 2 w)) 1024)
          (put-u32! b (* 10 w) 2)
          (let ((rc i64 (cond ((= k 0) (call-leaf x-conforms a v (+ a 2048) 47))
                              ((= k 1) (call-leaf x-encode a v (+ a 2048) 47 (+ a 2560) 512 (+ a 448)))
                              ((= k 2) (call-leaf x-direct a (+ a 640) 133 (+ a 2048) 47 (+ a 160)))
                              (t (call-leaf x-any a (+ a 640) 133 (+ a 160))))))
            (set! h (call-leaf e-outcome b h rc)))
          (set! k (+ k 1))))
      (set! i (+ i 1)))
    ;; Caps and marks around the highest bit and the highest number of the address width. Only marks of 0 and 8 leave room.
    (let ((top i64 (shl 1 (- (shl w 3) 1))) (max i64 (if (= w 8) -1 4294967295)) (j i64 0))
      (while (< j 11)
        (let ((k i64 0)
              (cap i64 (cond ((= j 0) max) ((= j 1) top) ((= j 2) (- top 1)) ((= j 3) max) ((= j 4) (+ top 7)) ((= j 5) max)
                             ((= j 6) max) ((= j 7) 8) ((= j 8) (- top 1)) ((= j 9) 0) (t 7)))
              (used i64 (cond ((< j 3) 0) ((= j 3) 8) ((= j 4) top) ((= j 5) (- max 7)) ((= j 6) max) ((= j 7) top)
                              ((= j 8) max) ((= j 9) 0) (t 0))))
          (while (< k 4)
            (call-leaf e-reset b 1000 (+ a 4096) cap)
            (call-leaf e-word b (+ 128 (* 2 w)) used)
            (call-leaf e-word b (* 3 w) (+ a 192))
            (call-leaf e-word b 192 (+ a 14336))
            (call-leaf e-word b (+ 192 (* 2 w)) 1024)
            (put-u32! b (* 10 w) 2)
            (let ((rc i64 (cond ((= k 0) (call-leaf x-conforms a v (+ a 2048) 47))
                                ((= k 1) (call-leaf x-encode a v (+ a 2048) 47 (+ a 2560) 512 (+ a 448)))
                                ((= k 2) (call-leaf x-direct a (+ a 640) 133 (+ a 2048) 47 (+ a 160)))
                                (t (call-leaf x-any a (+ a 640) 133 (+ a 160))))))
              (set! h (call-leaf e-mix (call-leaf e-mix h rc) (- (call-leaf e-used b) used))))
            (set! k (+ k 1))))
        (set! j (+ j 1))))
    (return h)))

;;; Outputs that overlap the input. Each case fills the region at 2048 anew, puts a packet at 2176 and folds all of it.

(def- e-region ((b (slice u8 mut)) (k i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf e-fixture b k)))
    (while (< i 512)
      (put! b (+ 2048 i) (bit-and (+ (* i 7) 3) 255))
      (set! i (+ i 1)))
    (slice-memcpy! b 2176 b 640 n)
    (return n)))

;; Output `slot` of header parser k at every offset around the packet, with the others out of the way.
(def- e-headers ((b (slice u8 mut)) (h0 i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (p i64 (+ (load-u64 b 504) 2176)) (h i64 h0) (k i64 1))
    (while (<= k 4)
      (let ((slot i64 0))
        (while (< slot (if (= k 1) 2 4))
          (let ((at i64 -8))
            (while (<= at 72)
              (let ((n i64 (call-leaf e-region b k)) (o0 i64 (+ a 2496)) (o1 i64 (+ a 2504)) (o2 i64 (+ a 2512))
                    (o3 i64 (+ a 2520)) (rc i64 0))
                (cond ((= slot 0) (set! o0 (+ p at))) ((= slot 1) (set! o1 (+ p at)))
                      ((= slot 2) (set! o2 (+ p at))) (t (set! o3 (+ p at))))
                (set! rc (cond ((= k 1) (call-leaf x-effects p n o0 o1)) ((= k 2) (call-leaf x-replies p n o0 o1 o2 o3))
                               ((= k 3) (call-leaf x-patch p n o0 o1 o2 o3)) (t (call-leaf x-state p n o0 o1 o2 o3))))
                (if (= k 4) (call-leaf e-rel b (- o1 a) (+ p 20)))
                (set! h (call-leaf e-fold b 2048 512 (call-leaf e-mix h rc)))
                (set! at (+ at 1)))))
          (set! slot (+ slot 1))))
      (set! k (+ k 1)))
    (return h)))

;; Put one event of a kind below 20 without text at 2196, with fields that profile 2 admits. Its time starts with the
;; kind of a deep link, which counts if it lands on the first byte of the event, and is too large for arg3.
(def- e-event ((b (slice u8 mut)) (kind i64)) -> i64
  (let ((mask i64 (shl 1 kind)))
    (slice-memset! b 2196 0 44)
    (put! b 2196 kind)
    (put-u32! b 2208 0xe000000e)
    (if (!= (bit-and mask 0x79808) 0) (put-u64! b 2200 0x100000001))
    (if (!= (bit-and mask 0x2042) 0) (put-u32! b 2236 1))
    (put-u64! b 2212 (cond ((= kind 11) 768) ((= kind 12) 1024) ((or (= kind 1) (= kind 15)) 16) (t 0)))
    (if (= kind 11) (progn (put-u32! b 2220 2) (put-u32! b 2232 1)))
    (return 0)))

;; The header, then the records of the event decoder. Records hold the address of their text, so they stay away from bytes
;; that are read later. Mode 0 has one text change, modes 1 to 19 one event of that kind and mode 20 two taps.
(def- e-events ((b (slice u8 mut)) (h0 i64)) -> i64
  (let ((p i64 (+ (load-u64 b 504) 2176)) (h i64 h0) (mode i64 0))
    (while (<= mode 20)
      (let ((at i64 -128) (n i64 (if (= mode 0) 66 (if (= mode 20) 108 64))))
        (while (<= at 128)
          (let ((part i64 0) (s0 i64 (+ at 56)) (s1 i64 (+ at 120)))
            (while (< part 2)
              (let ((rc i64 1))
                (call-leaf e-region b 0)
                (if (= mode 0) (slice-memcpy! b 2196 b 706 46) (call-leaf e-event b (if (= mode 20) 2 mode)))
                (if (= mode 20) (slice-memcpy! b 2240 b 2196 44))
                (put-u32! b 2192 (if (= mode 20) 2 1))
                (if (= part 0) (set! rc (call-leaf x-events 2 p n (+ p at) (+ p 256) 2))
                  (if (not (or (and (< s0 21) (> s0 12)) (and (= mode 0) (< s0 66) (> s0 56))
                               (and (= mode 20) (or (and (< s0 108) (> s0 56)) (and (< s1 65) (> s1 56))))))
                    (set! rc (call-leaf x-events 2 p n (+ p 256) (+ p at) 2))))
                (call-leaf e-rel b (+ (if (= part 0) 256 at) 2232) (+ p 64))
                (call-leaf e-rel b (+ (if (= part 0) 256 at) 2296) (+ p 108))
                (set! h (call-leaf e-fold b 2048 512 (call-leaf e-mix h rc))))
              (set! part (+ part 1))))
          (set! at (+ at 1))))
      (set! mode (+ mode 1)))
    (return h)))

;; Appended text that lies in the bytes of its own header, or where it goes, or after that. Then a record that is written
;; over itself, and an operation or its cursor over the packet that it comes from.
(def- e-writes ((b (slice u8 mut)) (h0 i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (r i64 (+ (load-u64 b 504) 2048)) (h i64 h0) (k i64 0) (at i64 -72))
    (while (< k 3)
      (let ((head i64 (if (= k 0) 8 (if (= k 1) 9 11))) (n i64 1))
        (while (<= n 40)
          (let ((d i64 -24))
            (while (<= d 24)
              (if (or (>= d 0) (<= d (- 0 n)))
                (progn
                  (call-leaf e-region b 3)
                  (set! h (call-leaf e-mix h (call-leaf x-append k (+ a 1024) r 40 (+ (+ r (+ 40 head)) d) n)))
                  (set! h (call-leaf e-fold b 2048 512 h))))
              (set! d (+ d 1))))
          (set! n (+ n 1))))
      (set! k (+ k 1)))
    (while (<= at 72)
      (call-leaf e-region b 0)
      (slice-memmove! b 2176 b 2196 44)
      (put-u16! b 2178 0)
      (put-u64! b 2232 0)
      (set! h (call-leaf e-mix h (call-leaf x-write (+ (+ r 128) at) 44 (+ r 128))))
      (set! h (call-leaf e-fold b 2048 512 h))
      (set! at (+ at 1)))
    (return h)))

;; A snapshot of 32 bytes at 2176 whose descriptor lies d bytes from its start, then with 40 bytes of room. The encoder
;; refuses the ones that overlap the room before it stores anything. In C they were garbage or a crash.
(def- e-snapshots ((b (slice u8 mut)) (h0 i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (o i64 (+ (load-u64 b 504) 2176)) (h i64 h0) (d i64 -16) (ok i64 1))
    (while (<= d 48)
      (call-leaf e-region b 1)
      (put-u64! b 640 0x420001060001)
      (put! b 648 1)
      (call-leaf e-place b 640 (+ o d) 9)
      (slice-memcpy! b 3072 b 2048 512)
      (call-leaf e-reset b 1000 (+ a 4096) 1024)
      (put-u32! b 448 7)
      (let ((rc i64 (call-leaf x-encode a 17 (+ o d) 9 o 40 (+ a 448))))
        (if (or (<= d -9) (>= d 40)) (set! h (call-leaf e-fold b 2048 512 (call-leaf e-mix h rc)))
          (if (or (!= rc -1) (!= (load-u32 b 448) 7) (!= (slice-memcmp b 2048 b 3072 512) 0)) (set! ok 0))))
      (set! d (+ d 1)))
    ;; The index of a descriptor whose first bytes its own output replaces: the count is what is there then.
    (call-leaf e-region b 5)
    (call-leaf e-reset b 1000 (+ a 4096) 1024)
    (set! h (call-leaf e-mix h (call-leaf x-index a o 47 o (+ a 448))))
    (if (!= (load-u32 b 448) (load-u16 b 2176)) (return 0))
    (return (if (= ok 1) h 0))))

;; An operation or its cursor over the packet. A record has the width of the target, so only 64-bit targets fold the
;; region. The string's bytes stay clear of the addresses.
(def- e-cursors ((b (slice u8 mut)) (h0 i64)) -> i64
  (let ((a i64 (load-u64 b 504))
        (p i64 (+ (load-u64 b 504) 2176))
        (h i64 h0)
        (at i64 -127))
    (if (= (sizeof EdgeWord) 4) (return h0))
    (while (<= at 207)
      (let ((k i64 0))
        (while (< k 12)
          (let ((n i64 (call-leaf e-region b 3))
                (from i64 0)
                (rc i64 0))
            (set! from (cond ((= k 0) 20) ((= k 1) 26) ((= k 2) 35) ((= k 3) 48) ((= k 4) 59) ((= k 5) 70) ((= k 6) 77)
                             ((= k 7) 87) ((= k 8) 108) ((= k 9) 165) ((= k 10) 182) (t 48)))
            (put-u64! b 2600 from)
            (cond
              ((= k 11)
               (progn (put-u64! b (+ 2176 at) 48) (set! rc (call-leaf x-op p n (+ p at) (+ a 2432)))))
              ((and (= k 4) (< (+ at 48) 70) (> (+ at 48) 51)) (set! rc 1))
              (t (set! rc (call-leaf x-op p n (+ a 2600) (+ p at)))))
            (let ((o i64 (if (= k 11) 256 at)))
              (call-leaf e-rel b (+ o 2224) (+ p 68))
              (call-leaf e-rel b (+ o 2296) (+ (+ p from) 1)))
            (set! h (call-leaf e-mix (call-leaf e-fold b 2048 520 (call-leaf e-mix h rc)) (if (= k 11) 0 (load-u64 b 2600)))))
          (set! k (+ k 1))))
      (set! at (+ at 1)))
    (return h)))

;;; Depth and node limits.

;; ADT A is N, or S of another A, and the root is an A.
(const-table Chain (array u8 24) (1 0  7 1 0 65 2 0  1 0 78 0 0  1 0 83 1 0 8 0 0  8 0 0))

;; A snapshot at 2048 of an N inside `deep` values S. Return its length.
(def- e-chain ((b (slice u8 mut)) (deep i64)) -> i64
  (let ((i i64 0) (p i64 2092))
    (while (< i 24)
      (put! b (+ 2068 i) (table-ref Chain i))
      (set! i (+ i 1)))
    (set! i 0)
    (while (<= i deep)
      (put-u64! b p (if (= i deep) 0x004e000141000107 0x0153000141000107))
      (put! b (+ p 8) 0)
      (set! p (+ p 9))
      (set! i (+ i 1)))
    (put-u64! b 2048 0x154534d41)
    (put-u64! b 2056 (call-leaf x-hash (+ (load-u64 b 504) 2068) 24))
    (put-u32! b 2064 24)
    (return (- p 2048))))

;; Values of 1 to 66 levels through both decoders, then through the checker and the encoder. A decoder makes no value of
;; more than 64 levels, so those get their outer levels here.
(def- e-depths ((b (slice u8 mut))) -> i64
  (let ((a i64 (load-u64 b 504)) (h i64 1) (deep i64 0) (ok i64 1))
    (while (< deep 66)
      (let ((n i64 (call-leaf e-chain b deep)) (want i64 (if (< deep 64) 0 -9)) (extra i64 (if (< deep 64) 0 (- deep 63))) (v i64 0))
        (call-leaf e-reset b 100000 (+ a 8192) 65536)
        (let ((rc i64 (call-leaf x-direct a (+ a 2048) n (+ a 2068) 24 (+ a 160))))
          (if (!= rc want) (set! ok 0))
          (set! h (call-leaf e-outcome b h rc)))
        (call-leaf e-reset b 100000 (+ a 8192) 65536)
        (let ((rc i64 (call-leaf x-any a (+ a 2048) n (+ a 160))))
          (if (!= rc want) (set! ok 0))
          (set! h (call-leaf e-outcome b h rc)))
        (set! n (call-leaf e-chain b (- deep extra)))
        (call-leaf e-reset b 100000 (+ a 8192) 65536)
        (if (!= (call-leaf x-direct a (+ a 2048) n (+ a 2068) 24 (+ a 160)) 0) (return 0))
        (set! v (load-u64 b 160))
        (while (> extra 0)
          (let ((at i64 (call-leaf e-used b)))
            (put-u64! b (+ 8192 at) 0x1000000004)
            (put-u64! b (+ 8200 at) 0x100010001)
            (put-u64! b (+ 8208 at) v)
            (set! v (+ (+ a (+ 8192 at)) 4))
            (call-leaf e-word b (+ 128 (* 2 (sizeof EdgeWord))) (+ at 24)))
          (set! extra (- extra 1)))
        (let ((rc i64 (call-leaf x-conforms a v (+ a 2068) 24)))
          (if (!= rc want) (set! ok 0))
          (set! h (call-leaf e-outcome b h rc)))
        (let ((rc i64 (call-leaf x-encode a v (+ a 2068) 24 (+ a 4096) 2048 (+ a 448))))
          (if (or (!= rc want) (and (= rc 0) (!= (slice-memcmp b 4096 b 2048 n) 0))) (set! ok 0))
          (set! h (call-leaf e-outcome b h rc))))
      (set! deep (+ deep 1)))
    (return (if (= ok 0) 0 h))))

;; A vector at `at` of n values x. Return its value.
(def- e-vector ((b (slice u8 mut)) (at i64) (n i64) (x i64)) -> i64
  (let ((i i64 0))
    (put-u64! b at (bit-or 3 (shl n 35)))
    (while (< i n)
      (put-u64! b (+ (+ at 8) (shl i 3)) x)
      (set! i (+ i 1)))
    (return (+ (+ (load-u64 b 504) at) 3))))

;; Values of 100,000 and 100,001 nodes, which is one too many, for the checker and the encoder: 100 vectors of nils in
;; one, and that one alone and inside 9 more. Then vectors of 99,999 and 100,000 nils for both decoders. The arena is too
;; small for the generic one's result, which is another error than the limit.
(def- e-nodes ((b (slice u8 mut))) -> i64
  (let ((a i64 (load-u64 b 504))
        (h i64 1)
        (k i64 0)
        (ok i64 1))
    (while (< k 4)
      (let* ((over i64 (bit-and k 1)) (outer i64 (if (< k 2) 0 9)) (want i64 (* over -9)) (n i64 (+ outer 5)) (i i64 0)
             (v i64 (call-leaf e-vector b 24576 100 (call-leaf e-vector b 8192 999 1))))
        (put-u64! b 24584 (call-leaf e-vector b 16384 (- (+ 998 over) outer) 1))
        (while (< i outer)
          (set! v (call-leaf e-vector b (+ 28672 (* i 16)) 1 v))
          (set! i (+ i 1)))
        (slice-memset! b 2048 0 32)
        (slice-memset! b 2050 5 (+ outer 2))
        (call-leaf e-reset b 200000 (+ a 8192) 24576)
        (call-leaf e-word b (+ 128 (* 2 (sizeof EdgeWord))) 24576)
        (let ((rc i64 (call-leaf x-conforms a v (+ a 2048) n)) (rc2 i64 0))
          (put-u64! b (+ (* 10 (sizeof EdgeWord)) 16) 200000)
          (set! rc2 (call-leaf x-encode a v (+ a 2048) n (+ a 65536) 200000 (+ a 448)))
          (if (or (!= rc want) (!= rc2 want)) (set! ok 0))
          (set! h (call-leaf e-mix (call-leaf e-mix h rc) rc2))))
      (set! k (+ k 1)))
    (set! k 0)
    (while (< k 4)
      (let* ((over i64 (bit-and k 1))
             (n i64 (+ 99999 over))
             (rc i64 0))
        (slice-memset! b 65536 0 100100)
        (put-u64! b 65536 0x154534d41)
        (put-u32! b 65552 4)
        (put-u32! b 65556 0x50000)
        (put-u64! b 65544 (call-leaf x-hash (+ a 65556) 4))
        (put! b 65560 5)
        (put-u32! b 65561 n)
        (call-leaf e-reset b 400000 (+ a 700000) 2600000)
        (set! rc (if (< k 2) (call-leaf x-direct a (+ a 65536) (+ n 29) (+ a 65556) 4 (+ a 160))
                   (call-leaf x-any a (+ a 65536) (+ n 29) (+ a 160))))
        (if (!= rc
              (cond
                ((= over 1) -9)
                ((< k 2) 0)
                (t -7)))
          (set! ok 0))
        (set! h (call-leaf e-mix h rc)))
      (set! k (+ k 1)))
    (return (if (= ok 0) 0 h))))

;;; Missing outputs. They are refused before anything is read, here a packet that can't be.

(def- e-missing ((b (slice u8 mut)) (end i64)) -> i64
  (let ((a i64 (load-u64 b 504)) (k i64 0) (bad i64 0))
    (call-leaf e-reset b 1000 (+ a 4096) 1024)
    (while (< k 4)
      (let ((o0 i64 (if (= k 0) 0 (+ a 256))) (o1 i64 (if (= k 1) 0 (+ a 264))) (o2 i64 (if (= k 2) 0 (+ a 272)))
            (o3 i64 (if (= k 3) 0 (+ a 280))))
        (if (< k 2)
          (set! bad (bit-or bad (+ (call-leaf x-effects end 16 o0 o1) 1))))
        (set! bad (bit-or bad (+ (call-leaf x-replies end 24 o0 o1 o2 o3) 1)))
        (set! bad (bit-or bad (+ (call-leaf x-patch end 20 o0 o1 o2 o3) 1)))
        (set! bad (bit-or bad (+ (call-leaf x-state end 24 o0 o1 o2 o3) 1))))
      (set! k (+ k 1)))
    (set! bad (bit-or bad (+ (call-leaf x-events 2 end 64 0 (+ a 256) 1) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-events 3 end 64 (+ a 240) (+ a 256) 1) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-op end 64 0 (+ a 256)) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-write end 64 0) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-direct 0 end 64 end 3 (+ a 160)) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-direct a end 64 end 3 0) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-any a end 64 0) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-encode a 1 end 3 0 100 (+ a 448)) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-encode a 1 end 3 (+ a 2048) 100 0) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-index a end 3 0 (+ a 448)) 1)))
    (set! bad (bit-or bad (+ (call-leaf x-index a end 3 (+ a 448) 0) 1)))
    (return (if (= bad 0) 1 0))))

;; The digest of each family.
(const-table EdgePins (array u64 11)
  (0xf7e22ddb7bcd2ab1 0x27c21256d9d3b071 0x6223b97a618061a0 0xfca1f3687bfe2433 0x7c5c9389466c5187 0x3a2f87de9a661922
   0xa2e4d22cefb12cf0 0x5c085857d8369489 0x6e673f54f92aeabc 0xf8f3ccfcadc4947d 1))

;; Whether h is pin k.
(def- e-pinned ((h i64) (k i64)) -> i64 (return (if (= h (table-ref EdgePins k)) 1 0)))

;; Run family k on the buffer b, which lies at addr, and store its digest there. Return 1 if it is the pinned one.
(def am_codec_edges ((b (slice u8 mut)) (addr i64) (end i64) (k i64)) -> i64
  (slice-memset! b 0 0 32768)
  (put-u64! b 504 addr)
  (let ((h i64 (cond ((= k 0) (call-leaf e-cuts b end)) ((= k 1) (call-leaf e-objects b end))
                     ((= k 2) (call-leaf e-budgets b end)) ((= k 3) (call-leaf e-headers b 1))
                     ((= k 4) (call-leaf e-events b 1)) ((= k 5) (call-leaf e-writes b 1))
                     ((= k 6) (call-leaf e-snapshots b 1)) ((= k 7) (call-leaf e-cursors b 1))
                     ((= k 8) (call-leaf e-depths b)) ((= k 9) (call-leaf e-nodes b)) (t (call-leaf e-missing b end)))))
    (put-u64! b 0 h)
    ;; Family 7 has nothing to compare where pointers have 4 bytes.
    (if (and (= k 7) (= (sizeof EdgeWord) 4)) (return h))
    (return (call-leaf e-pinned h k))))
