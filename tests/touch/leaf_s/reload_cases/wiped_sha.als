;;; A SHA-256 that refuses one call like refuse_sha.als, and what the handshake calls instead of its trap in a private copy.
;;; That exits with 43 if every buffer of the refused hash is zero by then, or with 44. The test fills in the call's number.

(static-i64 calls 0)
(static-i64 at_msg 0)
(static-i64 at_pad 0)
(static-i64 at_out 0)
(static-i64 at_work 0)

(extern-c c_sha256 ((msg i64) (n i64) (prefix i64) (prefix_n i64) (out i64) (out_n i64) (work i64) (work_n i64)
                    (tail i64) (tail_n i64)) -> i64 "am_codec_s_sha256")
(extern-c c_exit ((status i64)) -> i64 "exit")

;; Count the call, then refuse it and note its buffers, or hash. A body, which has no prefix, is the caller's.
(def am_test_sha256 ((msg i64) (n i64) (prefix i64) (prefix_n i64) (out i64) (out_n i64) (work i64) (work_n i64)
                     (tail i64) (tail_n i64)) -> i64
  (static-set! calls (+ (static-get calls) 1))
  (if (= (static-get calls) @REFUSED@)
    (progn
      (if (!= prefix 0) (progn (static-set! at_msg msg) (static-set! at_pad prefix)))
      (static-set! at_out out)
      (static-set! at_work work)
      (return -1)))
  (return (c_sha256 msg n prefix prefix_n out out_n work work_n tail tail_n)))

;; How many hashes there were.
(def am_test_hash_calls () -> i64 (return (static-get calls)))

;; An address as a pointer. Only a leaf with two results may turn a number into one.
(def- bytes-at ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; All bits of n bytes, or 0 without an address.
(def- bits ((a i64) (n i64)) -> i64
  (if (= a 0) (return 0))
  (let-mv ((p (ptr u8)) (v i64)) (call-leaf bytes-at a)
    (let ((i i64 0))
      (while (< i n)
        (set! v (bit-or v (ptr-load-u8 p i)))
        (set! i (+ i 1)))
      (return v))))

;; End the program after a refused hash, with what is left in its buffers.
(def am_test_stopped ((rc i64)) -> i64
  (if (= rc 0) (return 0))
  (let ((v i64 (call-leaf bits (static-get at_pad) 64)))
    (set! v (bit-or v (call-leaf bits (static-get at_msg) 92)))
    (set! v (bit-or v (call-leaf bits (static-get at_out) 32)))
    (set! v (bit-or v (call-leaf bits (static-get at_work) 288)))
    (return (c_exit (if (= v 0) 43 44)))))
