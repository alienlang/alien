;;; A caller that declares the codec leaves without saying that they are hidden, as another object in a shared library
;;; would. test_codec_leaf_s.aln links it to the leaves and looks for dynamic relocations.
(extern-leaf am_codec_s_utf8 ((s (ptr u8)) (n i64)) -> i64)
(extern-leaf am_schema_hash ((desc (ptr u8)) (len u32)) -> u64)
(extern-leaf am_codec_s_digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64)

;; All cross-object calls must resolve without a dynamic relocation.
(def am_probe_uses ((s (ptr u8)) (n u32)) -> i64
  (return (+ (call-leaf am_codec_s_digest (ptr-addr s) n 0 0 0 0)
             (+ (call-leaf am_codec_s_utf8 s n) (call-leaf am_schema_hash s n)))))
