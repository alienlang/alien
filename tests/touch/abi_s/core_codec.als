;;; Scalar test adapters over the same UTF-8 validator that the engine uses.
(extern-c utf8 ((p (ptr u8)) (n i64)) -> i64 "am_codec_s_utf8")

;; Visit the entire input regardless of the position of a mismatch.
(def am_t_ct_memeq ((a (ptr u8)) (b (ptr u8)) (n u64)) -> i32
  (let ((i i64 0) (diff i64 0))
    (while (u< i n)
      (set! diff (bit-or diff (bit-xor (ptr-load-u8 a i) (ptr-load-u8 b i))))
      (set! i (+ i 1)))
    (return (if (= diff 0) 1 0))))

;; Keep the C wrapper's boolean result, not the validator's private calling convention.
(def am_t_utf8_valid ((p (ptr u8)) (n u64)) -> i32
  (return (if (!= (utf8 p n) 0) 1 0)))

;; Count every non-continuation byte, even for input that does not pass validation.
(def am_t_utf8_cps ((p (ptr u8)) (n u64)) -> u32
  (let ((i i64 0) (count i64 0))
    (while (u< i n)
      (if (!= (bit-and (ptr-load-u8 p i) 192) 128) (set! count (+ count 1)))
      (set! i (+ i 1)))
    (return count)))
