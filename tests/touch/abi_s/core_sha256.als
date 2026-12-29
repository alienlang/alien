;;; The same SHA wrapper serves both hosted and freestanding test drivers.
(extern-c digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64 "am_codec_s_digest")

;; The codec's result word is part of the digest, not a status. Check the spans separately.
(def am_t_sha256 ((msg (ptr u8)) (n u64) (out (ptr u8 mut))) -> void
  (let ((base u64 (ptr-addr msg)) (dst u64 (ptr-addr out)))
    (if (or (u>= n 0x800000000000000) (= dst 0) (u< (+ dst 32) dst)
            (and (!= n 0) (or (= base 0) (u< (+ base n) base))))
      (let ((trap i64 (udiv 1 0))) (return)))
    (digest base n 0 dst 32 0))
  (return))
