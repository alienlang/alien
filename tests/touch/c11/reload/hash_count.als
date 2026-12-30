;;; tests/touch/c11/reload/hash_count.als -- Counts the bytes that code compiled against its test hashes hashes.
;;; run_touch_tests.aln links this probe, joined with am_layouts.als, in one test program.

(static-i64 hash_bytes 0)

(extern-c c_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                    (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64 "am_codec_s_sha256")

;; Count the message and hash it.
(def am_test_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                     (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64
  (static-set! hash_bytes (+ (static-get hash_bytes) n))
  (return (c_sha256 msg n prefix prefix_n out out_n work work_n tail tail_n)))

;; The runtime's own image hash, which is a leaf of the codec rather than the reload's entry above.
(extern-c c_image_sha256 ((msg (ptr u8)) (n u64) (out (ptr u8 mut))) -> void "am_sha256")
(def am_test_image_sha256 ((msg (ptr u8)) (n u64) (out (ptr u8 mut))) -> void
  (static-set! hash_bytes (+ (static-get hash_bytes) n))
  (c_image_sha256 msg n out)
  (return))

;; The codec's own digest, which the bytecode loader hashes an image through.
(extern-c c_digest ((msg i64) (n i64) (prefix i64) (out i64) (out-len i64) (wipe i64)) -> i64 "am_codec_s_digest")
(def am_test_digest ((msg i64) (n i64) (prefix i64) (out i64) (out-len i64) (wipe i64)) -> i64
  (static-set! hash_bytes (+ (static-get hash_bytes) n))
  (return (c_digest msg n prefix out out-len wipe)))

;; The bytes counted so far.
(def am_test_hash_count () -> i64 (return (static-get hash_bytes)))

(struct-layout HashCodePtr (p (ptr u8)))

;; Inspect which bytecode copy the app published after a reload.
(def am_test_active_code ((app (ptr u8))) -> (ptr u8)
  (let* ((active (ptr u32) (ptr-cast (ptr-cast (ptr-add app (offsetof AmApp code_active)) (ptr void)) (ptr u32)))
         (idx i64 (ptr-load-u32 active 0))
         (raw (ptr u8) (ptr-add app (+ (+ (offsetof AmApp code) (offsetof AmCodeSlot bc)) (* idx (sizeof AmCodeSlot)))))
         (bc (ptr HashCodePtr) (ptr-cast (ptr-cast raw (ptr void)) (ptr HashCodePtr))))
    (return (field-get HashCodePtr p bc))))
