;;; Test-only stores for the native KV_WRITE replay.

;; Store a little-endian word without assuming alignment of the C fixture buffer.
(def ampk_fixture_store_le32 ((p (ptr u8 mut)) (v u32)) -> void
  (ptr-put-u8! p 0 (bit-and v 255))
  (ptr-put-u8! p 1 (bit-and (shr v 8) 255))
  (ptr-put-u8! p 2 (bit-and (shr v 16) 255))
  (ptr-put-u8! p 3 (shr v 24)))
