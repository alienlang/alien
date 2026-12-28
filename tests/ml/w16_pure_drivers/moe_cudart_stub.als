;;; Inert libcudart fixture for the link-flags test. The linker supplies the C symbol spellings.

;; Accept the warmup free without touching the pointer.
(def cuda_free ((p i64)) -> i64 (return 0))

;; Satisfy the stream creation reference without consuming either argument.
(def cuda_stream_create_with_flags ((stream i64) (flags i64)) -> i64 (return 0))
