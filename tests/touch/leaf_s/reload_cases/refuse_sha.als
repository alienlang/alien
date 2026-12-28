;;; A SHA-256 that refuses one call, as am_codec_s_sha256 does for a range that can't be: it returns -1 and writes nothing.
;;; The reload tests fill in the number of that call, 0 for none, and make a private copy of a reload source hash with
;;; am_test_sha256.

(static-i64 calls 0)

(extern-c c_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                    (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64 "am_codec_s_sha256")

;; Count the call, then refuse it or hash.
(def am_test_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                     (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64
  (static-set! calls (+ (static-get calls) 1))
  (if (= (static-get calls) @REFUSED@) (return -1))
  (return (c_sha256 msg n prefix prefix_n out out_n work work_n tail tail_n)))

;; How many hashes there were.
(def am_test_hash_calls () -> i64 (return (static-get calls)))
