;;; Exact-size raw SDK buffers end at inaccessible pages, on both the read and write sides.

;; Check completely valid end-of-page arrays and rejection before reading an invalid array.
(def- sdk_guard_words ((a (ptr i64 mut)) (b (ptr i64 mut)) (blocked (ptr i64 mut))) -> i64
  (if (!= (call-leaf am_sdk_s_node_reset a 36 5) 0) (return 31))
  (if (!= (ptr-load-i64 a 0) 5) (return 32))
  (if (!= (call-leaf am_sdk_s_node_reset blocked 35 5) -1) (return 33))
  (if (!= (call-leaf am_sdk_s_tcache_op b 13 2 0 0 0 0 0) 0) (return 34))
  (if (!= (call-leaf am_sdk_s_tcache_op blocked 12 2 0 0 0 0 0) -1) (return 35))
  (if (!= (call-leaf am_sdk_s_gesture_op blocked 12 0 0 0 0 0 0 a) -1) (return 36))
  (return 0))

;; The signature sniffer can use only the advertised bytes, even when the next read would fault.
(def- sdk_guard_bytes ((jpeg (ptr u8 mut)) (blocked (ptr u8 mut)) (out (ptr i64 mut))) -> i64
  (ptr-put-u8! jpeg 0 255)
  (ptr-put-u8! jpeg 1 216)
  (ptr-put-u8! jpeg 2 255)
  (if (!= (call-leaf am_sdk_s_img_asset_op jpeg 3 0 0 0 0 out) 1) (return 37))
  (if (!= (call-leaf am_sdk_s_img_asset_op jpeg 2 0 0 0 0 out) 0) (return 38))
  (if (!= (call-leaf am_sdk_s_img_asset_op blocked 0 0 0 0 0 out) 0) (return 39))
  (return 0))

;; Each address points at the first byte of a separate inaccessible page.
(def- sdk_guard_cases ((first i64) (second i64)) -> i64
  (let-mv ((a (ptr i64 mut)) (b (ptr i64 mut))) (call-leaf words (- first 288) (- second 104))
    (let-mv ((jpeg (ptr u8 mut)) (blocked (ptr i64 mut))) (call-leaf text (- first 3) second)
      (let-mv ((blocked8 (ptr u8 mut)) (out (ptr i64 mut))) (call-leaf text first (- second 16))
        (let ((rc i64 (call-leaf sdk_guard_words a b blocked)))
          (if (!= rc 0) (return rc))
          (return (call-leaf sdk_guard_bytes jpeg blocked8 out)))))))
