;;; bench/db_mobile/r2_leaf_s.als -- Zero-GC leaves of the R2 reopen and vector benchmark drivers: response parsing, parity
;;; hashing, request framing and /proc/self/status parsing. They run in the measured process, so they
;;; touch only memory that the driver owns. Every parser rejects malformed input, and a slice access past the end traps.

;; Offset basis of the 64-bit FNV-1a parity hash.
(def r2_fnv_start ((acc (slice u8 mut))) -> i64
  (put-u64! acc 0 0xcbf29ce484222325)
  (return 0))

;; Fold the eight little-endian bytes of v into hash h.
(def- fnv-word ((h i64) (v i64)) -> i64
  (let ((a i64 h) (w i64 v) (i i64 0))
    (while (< i 8)
      (set! a (* (bit-xor a (bit-and w 255)) 1099511628211))
      (set! w (shr w 8))
      (set! i (+ i 1)))
    (return a)))

;; Fold a row (key, score, text length, text) into the hash at acc.
(def r2_fold_row ((txt (slice u8)) (pk i64) (score i64) (acc (slice u8 mut))) -> i64
  (let* ((h0 i64 (call-leaf fnv-word (load-u64 acc 0) pk))
         (h1 i64 (call-leaf fnv-word h0 score))
         (h i64 (call-leaf fnv-word h1 (len txt)))
         (i i64 0))
    (while (< i (len txt))
      (set! h (* (bit-xor h (at txt i)) 1099511628211))
      (set! i (+ i 1)))
    (put-u64! acc 0 h)
    (return (len txt))))

;; Fold the number n of ids and then the ids themselves into the hash at acc.
(def r2_fold_ids ((ids (slice u8)) (n i64) (acc (slice u8 mut))) -> i64
  (let ((h i64 (call-leaf fnv-word (load-u64 acc 0) n)) (i i64 0))
    (while (< i n)
      (set! h (call-leaf fnv-word h (load-u64 ids (* i 8))))
      (set! i (+ i 1)))
    (put-u64! acc 0 h)
    (return n)))

;; Parse the adm_db_get_pk body [true, [pk, [pk, text, score]]]. Store pk, score, and the text's offset and length in out.
;; Return 1, or 0 for a miss or a malformed body.
(def r2_row_parse ((b (slice u8)) (out (slice u8 mut))) -> i64
  (if (< (len b) 48) (return 0))
  (if (or (!= (at b 0) 7) (!= (load-u32 b 1) 2)) (return 0))
  (if (or (!= (at b 5) 2) (!= (at b 6) 7)) (return 0))
  (if (or (!= (load-u32 b 7) 2) (!= (at b 11) 3)) (return 0))
  (if (or (!= (at b 20) 7) (!= (load-u32 b 21) 3)) (return 0))
  (if (or (!= (at b 25) 3) (!= (at b 34) 5)) (return 0))
  (let ((n i64 (load-u32 b 35)))
    (if (> n (- (len b) 48)) (return 0))
    (if (!= (at b (+ n 39)) 3) (return 0))
    (put-u64! out 0 (load-u64 b 26))
    (put-u64! out 8 (load-u64 b (+ n 40)))
    (put-u64! out 16 39)
    (put-u64! out 24 n)
    (return 1)))

;; Write tag and a 32-bit word at p, and return the position after them.
(def- put-tag32 ((b (slice u8 mut)) (p i64) (tag i64) (v i64)) -> i64
  (put! b p tag)
  (put-u32! b (+ p 1) v)
  (return (+ p 5)))

;; Write tag and a 64-bit word at p, and return the position after them.
(def- put-tag64 ((b (slice u8 mut)) (p i64) (tag i64) (v i64)) -> i64
  (put! b p tag)
  (put-u64! b (+ p 1) v)
  (return (+ p 9)))

;; Write the 16-byte ADMQ header of operation op for a frame of total bytes, and return 16.
(def- put-head ((b (slice u8 mut)) (total i64) (op i64)) -> i64
  (put-u32! b 0 0x514d4441)
  (put-u32! b 4 1)
  (put-u32! b 8 total)
  (put-u32! b 12 op)
  (return 16))

;; Write an OP-SEARCH request (search 1, text q, limit 20, no highlights) without its CRC; return the length before the CRC.
(def r2_search_req ((b (slice u8 mut)) (q (slice u8)) (unranked i64)) -> i64
  (let ((p i64 (call-leaf put-head b (+ (len q) 50) 20)))
    (set! p (call-leaf put-tag32 b p 7 5))
    (set! p (call-leaf put-tag64 b p 3 1))
    (set! p (call-leaf put-tag32 b p 5 (len q)))
    (slice-memcpy! b p q 0 (len q))
    (set! p (call-leaf put-tag64 b (+ p (len q)) 3 20))
    (put! b p 1)
    (put! b (+ p 1) (if (!= unranked 0) 2 1))
    (return (+ p 2))))

;; Write an OP-VECTOR-SEARCH request for the f64 lanes q without its CRC; return the length before the CRC.
(def r2_vector_req ((b (slice u8 mut)) (q (slice u8)) (k i64) (ef i64) (exact i64)) -> i64
  (let* ((dim i64 (shr (len q) 3)) (p i64 (call-leaf put-head b (+ (* dim 9) 69) 21)) (i i64 0))
    (set! p (call-leaf put-tag32 b p 7 8))
    (set! p (call-leaf put-tag64 b p 3 1))
    (set! p (call-leaf put-tag32 b p 7 dim))
    (while (< i dim)
      (set! p (call-leaf put-tag64 b p 4 (load-u64 q (* i 8))))
      (set! i (+ i 1)))
    (set! p (call-leaf put-tag64 b p 3 k))
    (set! p (call-leaf put-tag64 b p 3 ef))
    (put! b p (if (!= exact 0) 2 1))
    (put! b (+ p 1) 0)
    (put! b (+ p 2) 0)
    ;; The last field is the RRF constant 60.0.
    (return (call-leaf put-tag64 b (+ p 3) 4 0x404e000000000000))))

;; Parse a search response whose CRC32C over all but its last 4 bytes is crc: [hid, lsn, hits, cache-hit, gen], where a hit is
;; a key if unranked, else [key, real]. Store the keys in ids and return their number (at most 20), or -1.
(def r2_search_parse ((r (slice u8)) (crc i64) (unranked i64) (ids (slice u8 mut))) -> i64
  (let ((end i64 (- (len r) 4)) (pos i64 44) (i i64 0) (n i64 0))
    (if (< end 44) (return -1))
    (if (or (!= (load-u32 r 0) 0x524d4441) (!= (load-u32 r 4) 1)) (return -1))
    (if (or (!= (load-u32 r 8) (len r)) (!= (load-u32 r 12) 0)) (return -1))
    (if (!= (load-u32 r end) crc) (return -1))
    (if (or (!= (at r 16) 7) (!= (load-u32 r 17) 5)) (return -1))
    (if (or (!= (at r 21) 3) (!= (at r 30) 3)) (return -1))
    (if (!= (at r 39) 7) (return -1))
    (set! n (load-u32 r 40))
    (if (> n 20) (return -1))
    (while (< i n)
      (if (= unranked 0)
        (progn
          (if (> (+ pos 23) end) (return -1))
          (if (or (!= (at r pos) 7) (!= (load-u32 r (+ pos 1)) 2)) (return -1))
          (if (!= (at r (+ pos 14)) 4) (return -1))
          (set! pos (+ pos 5))))
      (if (> (+ pos 9) end) (return -1))
      (if (!= (at r pos) 3) (return -1))
      (put-u64! ids (* i 8) (load-u64 r (+ pos 1)))
      (set! pos (+ pos (if (= unranked 0) 18 9)))
      (set! i (+ i 1)))
    (if (!= (+ pos 10) end) (return -1))
    (if (and (!= (at r pos) 1) (!= (at r pos) 2)) (return -1))
    (if (!= (at r (+ pos 1)) 3) (return -1))
    (return n)))

;; Read the hit list header [[hit ...]] of a vector response; return the number of hits, or -1.
(def- hit-count ((r (slice u8))) -> i64
  (if (or (< (len r) 30) (!= (load-u32 r 12) 0)) (return -1))
  (if (or (!= (at r 16) 7) (!= (load-u32 r 17) 1)) (return -1))
  (if (!= (at r 21) 7) (return -1))
  (return (load-u32 r 22)))

;; Return 1 if hit i of a vector response is a complete [key, real] pair.
(def- hit-ok ((r (slice u8)) (i i64)) -> i64
  (let ((p i64 (+ (* i 23) 26)))
    (if (> (+ p 27) (len r)) (return 0))
    (if (or (!= (at r p) 7) (!= (load-u32 r (+ p 1)) 2)) (return 0))
    (if (or (!= (at r (+ p 5)) 3) (!= (at r (+ p 14)) 4)) (return 0))
    (return 1)))

;; Score one ANN response against the oracle's k keys and score bits. st holds the hash, the recall hits and a count of shared
;; keys whose score bits differ. Return 0, 7 for a failed query, 8 for a bad response shape or 9 for a bad hit.
(def r2_vector_score ((r (slice u8)) (pks (slice u8)) (bits (slice u8)) (st (slice u8 mut))) -> i64
  (if (or (< (len r) 20) (!= (load-u32 r 12) 0)) (return 7))
  (let ((n i64 (call-leaf hit-count r)) (i i64 0))
    (if (< n 0) (return 8))
    (while (< i n)
      (if (= (call-leaf hit-ok r i) 0) (return 9))
      (let ((pk i64 (load-u64 r (+ (* i 23) 32))) (sc i64 (load-u64 r (+ (* i 23) 41))) (j i64 0))
        (put-u64! st 0 (call-leaf fnv-word (call-leaf fnv-word (load-u64 st 0) pk) sc))
        (while (< j (len pks))
          (if (= (load-u64 pks j) pk)
            (progn
              (put-u64! st 8 (+ (load-u64 st 8) 1))
              (if (!= (load-u64 bits j) sc) (put-u64! st 16 (+ (load-u64 st 16) 1)))
              (break)))
          (set! j (+ j 8))))
      (set! i (+ i 1)))
    (return 0)))

;; Return 1 if an exact response holds exactly the oracle's keys and score bits, in order.
(def r2_vector_exact ((r (slice u8)) (pks (slice u8)) (bits (slice u8))) -> i64
  (let ((n i64 (call-leaf hit-count r)) (i i64 0))
    (if (!= (* n 8) (len pks)) (return 0))
    (while (< i n)
      (if (= (call-leaf hit-ok r i) 0) (return 0))
      (if (!= (load-u64 r (+ (* i 23) 32)) (load-u64 pks (* i 8))) (return 0))
      (if (!= (load-u64 r (+ (* i 23) 41)) (load-u64 bits (* i 8))) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; The decimal number after blanks at p, or -1 if there is none.
(def- number-at ((s (slice u8)) (p i64)) -> i64
  (let ((i i64 p) (v i64 0))
    (while (and (< i (len s)) (or (= (at s i) 32) (= (at s i) 9))) (set! i (+ i 1)))
    (if (or (>= i (len s)) (u> (- (at s i) 48) 9)) (return -1))
    (while (and (< i (len s)) (u<= (- (at s i) 48) 9))
      (set! v (+ (* v 10) (- (at s i) 48)))
      (set! i (+ i 1)))
    (return v)))

;; Store the VmHWM, RssAnon and RssFile values (KiB) of a /proc/<pid>/status text in out. Return how many of the three it
;; has, or -1 if one has no number.
(def r2_status_kib ((s (slice u8)) (out (slice u8 mut))) -> i64
  (let ((p i64 0) (seen i64 0))
    (while (<= p (- (len s) 8))
      (let ((w i64 (load-u64 s p)) (field i64 -1) (skip i64 8))
        ;; "VmHWM:" is six bytes, "RssAnon:" and "RssFile:" are eight.
        (cond
          ((= (bit-and w 0xffffffffffff) 0x3a4d57486d56) (set! field 0) (set! skip 6))
          ((= w 0x3a6e6f6e41737352) (set! field 1))
          ((= w 0x3a656c6946737352) (set! field 2)))
        (if (>= field 0)
          (let ((v i64 (call-leaf number-at s (+ p skip))))
            (if (< v 0) (return -1))
            (put-u64! out (shl field 3) v)
            (set! seen (bit-or seen (shl 1 field))))))
      (while (and (< p (len s)) (!= (at s p) 10)) (set! p (+ p 1)))
      (set! p (+ p 1)))
    (return (popcnt-swar seen))))

;; Count the bytes of v with bit 0 set (resident pages of a mincore vector).
(def r2_resident ((v (slice u8))) -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i (len v))
      (set! n (+ n (bit-and (at v i) 1)))
      (set! i (+ i 1)))
    (return n)))
