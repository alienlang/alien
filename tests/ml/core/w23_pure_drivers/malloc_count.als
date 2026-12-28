;;; tests/ml/core/w23_pure_drivers/malloc_count.als -- malloc of the mock CUDA driver process, which counts the bytes that any
;;; thread or library asks for between trk_beg and trk_end. A separate object, because the driver itself calls malloc.
;;; realloc of address 0 allocates and isn't replaced.

(extern-leaf c_realloc "realloc" ((p i64) (n i64)) -> i64)
(static-i64 tracking 0 :atomic)
(static-i64 bytes-asked 0 :atomic)

(def malloc ((n i64)) -> i64
  (if (!= (static-atomic-load tracking) 0) (static-atomic-xadd! bytes-asked n))
  (return (call-leaf c_realloc 0 n)))
(def trk_beg () -> i64
  (static-atomic-store! bytes-asked 0)
  (static-atomic-store! tracking 1)
  (return 0))
;; Bytes asked for since trk_beg.
(def trk_end () -> i64
  (static-atomic-store! tracking 0)
  (return (static-atomic-load bytes-asked)))
