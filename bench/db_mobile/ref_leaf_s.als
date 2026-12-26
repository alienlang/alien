;;; bench/db_mobile/ref_leaf_s.als -- Corpus and query generation, FTS5 query rendering and result hashing of the SQLite
;;; reference benchmarks, shared by their Alien drivers and the timed C loops of sqlite_fts5_bench.c. Typed Alien-S, so a
;;; call from a timed loop costs a plain C call and allocates nothing.
;;;
;;; The generators reproduce the deterministic corpora of the C programs that they replaced, byte for byte. The check
;;; programs compare digests of everything here with digests taken from those C generators, because the Alien side of
;;; each benchmark generates the same corpora again and a shared fault would otherwise change both sides alike.

;; One xorshift32 step, in the low 32 bits of x.
(def- rng-step ((x i64)) -> i64
  (set! x (bit-and (bit-xor x (shl x 13)) 4294967295))
  (set! x (bit-xor x (shr x 17)))
  (return (bit-and (bit-xor x (shl x 5)) 4294967295)))

;; Vocabulary index in [0, 50000) for generator state x, skewed quadratically towards 0.
(def- zipf-index ((x i64)) -> i64
  (let ((u i64 (bit-and x 65535)))
    (return (shr (* (* u u) 50000) 32))))

;; The letters of vocabulary word v packed little-endian into one word, with zeros after them.
(def- pack-word ((v i64)) -> i64
  (let ((extra i64 (+ 1 (bit-and v 3))) (h i64 (bit-and (* v 2654435761) 4294967295)) (x i64 v) (w i64 0) (i i64 0))
    (while (< i 4)
      (let ((q i64 (/ x 26)))
        (set! w (bit-or w (shl (+ 97 (- x (* q 26))) (* i 8))))
        (set! x q))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i extra)
      (set! w (bit-or w (shl (+ 97 (mod (shr h (* i 5)) 26)) (* (+ 4 i) 8))))
      (set! i (+ i 1)))
    (return w)))

;; Write vocabulary word v and a NUL at out[off..]; returns its length.
(def- fmt-word ((v i64) (out (slice u8 mut)) (off i64)) -> i64
  (let ((n i64 (+ 5 (bit-and v 3))) (w i64 (call-leaf pack-word v)))
    (if (<= (+ off 8) (len out))
      (progn (put-u64! out off w) (if (< (+ off n) (len out)) (put! out (+ off n) 0)))
      (let ((i i64 0))
        (while (<= i n)
          (put! out (+ off i) (bit-and (shr w (* i 8)) 255))
          (set! i (+ i 1)))))
    (return n)))

;; Write count words, with blanks between them and a final NUL, into buf. A word that does not fit with the NUL is left
;; out, although its blank may stay, which is what the C generator did. Returns the next generator state. This runs
;; inside the bulk load timer, so the xorshift, the vocabulary index and the letters are written out in the loop and
;; each word lands in one eight-byte store.
(def- gen-words ((state i64) (count i64) (buf (slice u8 mut))) -> i64
  (let ((pos i64 0) (i i64 0))
    (while (< i count)
      (if (and (> i 0) (< (+ pos 1) (len buf)))
        (progn (put! buf pos 32) (set! pos (+ pos 1))))
      (set! state (bit-and (bit-xor state (shl state 13)) 4294967295))
      (set! state (bit-xor state (shr state 17)))
      (set! state (bit-and (bit-xor state (shl state 5)) 4294967295))
      (let* ((u i64 (bit-and state 65535)) (v i64 (shr (* (* u u) 50000) 32)) (n i64 (+ 5 (bit-and v 3))))
        (if (< (+ pos n) (len buf))
          (let* ((h i64 (bit-and (* v 2654435761) 4294967295))
                 (q1 i64 (/ v 26)) (q2 i64 (/ q1 26)) (q3 i64 (/ q2 26))
                 (w i64 (bit-or (+ 97 (- v (* q1 26)))
                                (bit-or (shl (+ 97 (- q1 (* q2 26))) 8)
                                        (bit-or (shl (+ 97 (- q2 (* q3 26))) 16)
                                                (bit-or (shl (+ 97 (mod q3 26)) 24)
                                                        (bit-or (shl (+ 97 (mod h 26)) 32)
                                                                (bit-or (shl (+ 97 (mod (shr h 5) 26)) 40)
                                                                        (bit-or (shl (+ 97 (mod (shr h 10) 26)) 48)
                                                                                (shl (+ 97 (mod (shr h 15) 26)) 56))))))))))
            ;; Zeros after the letters, which also end the text until the next blank overwrites one.
            (set! w (bit-and w (shr -1 (* (- 8 n) 8))))
            (if (<= (+ pos 8) (len buf))
              (put-u64! buf pos w)
              (let ((j i64 0))
                (while (<= j n)
                  (put! buf (+ pos j) (bit-and (shr w (* j 8)) 255))
                  (set! j (+ j 1)))))
            (set! pos (+ pos n)))))
      (set! i (+ i 1)))
    (put! buf pos 0)
    (return state)))

;; Generate the next FTS5 document: a title in title, a body in body, the next state in *state. Returns its timestamp.
(def ref_fts_doc ((state (ptr u32 mut)) (title (slice u8 mut)) (body (slice u8 mut))) -> i64
  (let ((x i64 (call-leaf rng-step (ptr-load-u32 state 0))) (ts i64 0) (texts i64 0) (bodies i64 0))
    (set! ts (mod x 1000000000))
    (set! x (call-leaf rng-step x))
    (set! texts (+ 3 (mod x 6)))
    (set! x (call-leaf rng-step x))
    (set! bodies (+ 20 (mod x 41)))
    (set! x (call-leaf gen-words x texts title))
    (set! x (call-leaf gen-words x bodies body))
    (ptr-put-u32! state 0 x)
    (return ts)))

;; A keystroke query record is 16 bytes: the length of its last token, 1 if it has one token, and its text with a NUL
;; in the last 14 bytes. ref_abi.aln holds the offsets that the driver reads them through.
(def- put-query ((out (slice u8 mut)) (at i64) (last i64) (single i64) (w1 (slice u8)) (n1 i64) (w2 (slice u8)) (n2 i64))
    -> i64
  (let ((p i64 (* at 16)))
    (slice-memset! out p 0 16)
    (put! out p last)
    (put! out (+ p 1) single)
    (slice-memcpy! out (+ p 2) w1 0 n1)
    (if (> n2 0)
      (progn (put! out (+ p (+ 2 n1)) 32) (slice-memcpy! out (+ p (+ 3 n1)) w2 0 n2)))
    (return (+ at 1))))

;; Fill out with the keystroke queries of n typed searches, eight records at most each: the prefixes of one word, then
;; that word and the prefixes of a second one. scratch holds the two words. Returns the number of records, or -1 if
;; either buffer is too small.
(def ref_fts_queries ((out (slice u8 mut)) (scratch (slice u8 mut)) (n i64)) -> i64
  (if (or (< n 0) (< (len out) (* n 128)) (< (len scratch) 32)) (return -1))
  (slice-sub w1 scratch 0 16)
  (slice-sub w2 scratch 16 16)
  (let ((state i64 1369944077) (q i64 0) (cnt i64 0))
    (while (< q n)
      (set! state (call-leaf rng-step state))
      (let ((l1 i64 (call-leaf fmt-word (call-leaf zipf-index state) w1 0)) (l2 i64 0) (k i64 1))
        (set! state (call-leaf rng-step state))
        (set! l2 (call-leaf fmt-word (call-leaf zipf-index state) w2 0))
        (while (<= k (if (< l1 5) l1 5))
          (set! cnt (call-leaf put-query out cnt k 1 w1 k w2 0))
          (set! k (+ k 1)))
        (set! k 1)
        (while (<= k (if (< l2 3) l2 3))
          (set! cnt (call-leaf put-query out cnt k 0 w1 l1 w2 k))
          (set! k (+ k 1))))
      (set! q (+ q 1)))
    (return cnt)))

;; Render the typed query q, which ends with a NUL, into FTS5 MATCH syntax in out: earlier tokens are exact, and the
;; last token is a prefix only when no trailing blank follows it. Blanks collapse to one, a token that does not fit
;; with its star and the final NUL is left out, and the result is the length written, or -1 where q has no NUL or out
;; cannot hold even the NUL.
(def ref_fts_query ((q (slice u8)) (out (slice u8 mut))) -> i64
  (let ((n i64 0) (pos i64 0) (i i64 0) (first i64 1) (trailing i64 0))
    (while (and (< n (len q)) (!= (at q n) 0)) (set! n (+ n 1)))
    (if (or (= n (len q)) (= (len out) 0)) (return -1))
    (if (and (> n 0) (= (at q (- n 1)) 32)) (set! trailing 1))
    (while (< i n)
      (while (and (< i n) (= (at q i) 32)) (set! i (+ i 1)))
      (if (>= i n) (break))
      (let ((s i64 i) (last i64 1) (j i64 0))
        (while (and (< i n) (!= (at q i) 32)) (set! i (+ i 1)))
        (set! j i)
        (while (< j n)
          (if (!= (at q j) 32) (set! last 0))
          (set! j (+ j 1)))
        (if (and (= first 0) (< (+ pos 1) (len out)))
          (progn (put! out pos 32) (set! pos (+ pos 1))))
        (set! first 0)
        (if (< (+ pos (+ (- i s) 2)) (len out))
          (progn
            (slice-memcpy! out pos q s (- i s))
            (set! pos (+ pos (- i s)))
            (if (and (= last 1) (= trailing 0)) (progn (put! out pos 42) (set! pos (+ pos 1))))))))
    (put! out pos 0)
    (return pos)))

;; Extend the 60-bit search hash *hash by the first n identifiers in ids, eight bytes each.
(def ref_fts_fold ((hash (ptr i64 mut)) (ids (slice u8)) (n i64)) -> i64
  (let ((h i64 (ptr-load-i64 hash 0)) (i i64 0))
    (if (or (< n 0) (> (* n 8) (len ids))) (return -1))
    (while (< i n)
      (set! h (bit-and (* (bit-xor h (load-u64 ids (* i 8))) 16777619) 1152921504606846975))
      (set! i (+ i 1)))
    (ptr-put-i64! hash 0 h)
    (return n)))

;; Extend the 64-bit FNV-1a hash *hash by every identifier in ids, eight little-endian bytes each.
(def ref_fnv_fold ((hash (ptr i64 mut)) (ids (slice u8))) -> i64
  (let ((h i64 (ptr-load-i64 hash 0)) (i i64 0))
    (if (!= (mod (len ids) 8) 0) (return -1))
    (while (< i (len ids))
      (set! h (* (bit-xor h (at ids i)) 1099511628211))
      (set! i (+ i 1)))
    (ptr-put-i64! hash 0 h)
    (return (/ (len ids) 8))))

;; Fill out with normalized vectors of dim f32 lanes, in 64 clusters, using tmp as f64 scratch for one vector at a
;; time. The 30-bit linear congruential generator starts at seed, every lane is a boost on the cluster's lanes plus
;; noise in [-1, 1], and the sum of squares runs in lane order, so the bytes match the C generator exactly. Returns
;; the next seed, or -1 if the shapes do not fit.
(def ref_vec_fill ((out (slice f32 mut)) (tmp (slice f64 mut)) (dim i64) (seed i64)) -> i64
  (if (or (<= dim 0) (< (len tmp) dim) (!= (mod (len out) dim) 0)) (return -1))
  (let ((i i64 0) (n i64 (/ (len out) dim)))
    (while (< i n)
      (let ((cid i64 (mod i 64)) (j i64 0) (n2 f64 0.0))
        (while (< j dim)
          (set! seed (bit-and (+ (* seed 1103515245) 12345) 1073741823))
          (let ((x f64 (f64+ (if (= (mod j 16) (mod cid 16)) 2.5 0.0)
                             (f64- (f64/ (i64->f64 (mod seed 2001)) 1000.0) 1.0))))
            (put-f64! tmp j x)
            (set! n2 (f64+ n2 (f64* x x))))
          (set! j (+ j 1)))
        (let ((inv f64 (f64/ 1.0 (f64-sqrt n2))) (k i64 0))
          (while (< k dim)
            (let ((f f32 (f64->f32 (f64* (load-f64 tmp k) inv))))
              (put-f32! out (+ (* i dim) k) (if (= (f32-eq f (f32 0.0)) 1) (f32 0.0) f)))
            (set! k (+ k 1)))))
      (set! i (+ i 1)))
    (return seed)))
