;;; am_t_sha256 of ../../touch_test_abi.c without a C library: SHA-256 of the codec leaf, for the bytecode builder and the
;;; patches of the shared test modules.
(extern-leaf am_codec_s_digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64)

;; Hash n bytes at msg into the 32 bytes at out. The callers pass lengths that the leaf can't refuse.
(def am_t_sha256 ((msg (slice u8)) (out (ptr u8 mut))) -> i64
  (call-leaf am_codec_s_digest (slice-addr msg) (len msg) 0 (ptr-addr out) 32 0)
  (return 0))
