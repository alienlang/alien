;;; Development-only test HMAC. Only SHA-256 comes from the shipped codec.
(extern-c hmac_hash ((p (ptr u8)) (n i64) (prefix (ptr u8)) (pn i64) (out (ptr u8 mut)) (on i64)
                     (work (ptr u8 mut)) (wn i64) (tail (ptr u8 mut)) (tn i64)) -> i64 "am_codec_s_sha256")
(extern-c hmac_calloc ((n u64) (size u64)) -> c-ptr "calloc")
(extern-c hmac_free ((p c-ptr)) -> void "free")

;; RFC 2104's second XOR changes the inner pad into the outer pad.
(def- hmac-pad ((pad (slice u8 mut)) (mask i64)) -> void
  (let ((i i64 0))
    (while (< i 64)
      (put! pad i (bit-xor (at pad i) mask))
      (set! i (+ i 1))))
  (return))

;; Refuse impossible spans before reading them; free the test scratch before trapping.
;; The pads stay on the stack and are not wiped after use, unlike the old header helper
;; which wiped pad and inner; harmless with test keys.
(def am_t_hmac_sha256 ((key (ptr u8)) (kn u64) (msg (ptr u8)) (mn u64) (out (ptr u8 mut))) -> void
  (local-buf pad 64) (local-buf inner 32)
  (let* ((work c-ptr (hmac_calloc 1 288))
         (bad i64 (if (or (= work 0) (ptr-null? out) (and (ptr-null? key) (!= kn 0))
                         (and (ptr-null? msg) (!= mn 0)) (!= (shr (bit-or kn mn) 59) 0)) 1 0)))
    (if (= bad 0)
      (if (u> kn 64)
        (set! bad (hmac_hash key kn (null-ptr) 0 pad 32 (ptr-cast work (ptr u8 mut)) 288 (null-ptr) 0))
        (let ((i i64 0))
          (while (u< i kn) (put! pad i (ptr-load-u8 key i)) (set! i (+ i 1))))))
    (call-leaf hmac-pad pad 54)
    (if (= bad 0) (set! bad (hmac_hash msg mn pad 64 inner 32 (ptr-cast work (ptr u8 mut)) 288 (null-ptr) 0)))
    (call-leaf hmac-pad pad 106)
    (if (= bad 0) (set! bad (hmac_hash inner 32 pad 64 out 32 (ptr-cast work (ptr u8 mut)) 288 (null-ptr) 0)))
    (hmac_free work)
    (if (!= bad 0) (let ((trap i64 (udiv 1 0))) (return))))
  (return))
