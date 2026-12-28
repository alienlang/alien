;;; am_t_sha256 of ../../touch_test_abi.c without a C library: SHA-256 of the codec leaf, for the bytecode builder and the
;;; patches of the shared test modules.
(extern-leaf am_codec_s_sha256 ((msg (slice u8)) (prefix (slice u8)) (out (slice u8 mut)) (work (slice u8 mut))
                                (tail (slice u8 mut))) -> i64)

;; Hash n bytes at msg into the 32 bytes at out.
(def am_t_sha256 ((msg (slice u8)) (out (ptr u8 mut))) -> i64
  (local-buf work 288) (local-buf tail 64) (local-buf digest 32) (local-buf pad 8)
  (slice-sub none pad 0 0)
  (call-leaf am_codec_s_sha256 msg none digest work tail)
  (let ((i i64 0))
    (while (< i 32) (ptr-put-u8! out i (at digest i)) (set! i (+ i 1))))
  (return 0))
