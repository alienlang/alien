;;; A caller that declares the codec leaves without saying that they are hidden, as another object in a shared library
;;; would. test_codec_leaf_s.aln links it to the leaves and looks for dynamic relocations.
(extern-leaf am_codec_s_scan ((s (slice u8)) (limit i64) (mode i64)) -> i64)
(extern-leaf am_codec_s_event ((w (slice u8)) (r (slice u8 mut)) (profile i64)) -> i64)
(extern-leaf am_codec_s_digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64)

;; All cross-object calls must resolve without a dynamic relocation.
(def am_probe_uses ((s (slice u8)) (r (slice u8 mut))) -> i64
  (return (+ (call-leaf am_codec_s_digest (slice-addr s) (len s) 0 0 0 0)
             (+ (call-leaf am_codec_s_scan s (len s) 0) (call-leaf am_codec_s_event s r 2)))))
