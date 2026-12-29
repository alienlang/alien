;;; Hosted file helpers. The builder selects the libc stat ABI and open flags.
(extern-c open-file ((path (ptr u8)) (flags i32)) -> i32 "open" :variadic 2)
(extern-c file-stat ((fd i32) (dst (ptr u8 mut))) -> i32 "fstat")
(extern-c close-file ((fd i32)) -> i32 "close")

;; Open without blocking; a directory or pipe must never reach the replay caller.
(def am_t_open_file ((path (ptr u8)) (size (ptr i64 mut))) -> i32
  (let ((fd i32 (open-file path (call-leaf open-flags))))
    (if (< fd 0) (return -1))
    (local-buf st 144)
    (if (or (!= (file-stat fd st) 0) (!= (bit-and (load-u16 st (call-leaf mode-offset)) 61440) 32768))
      (progn (let ((ignored i32 (close-file fd))) (return -1))))
    (ptr-put-i64! size 0 (load-u64 st (call-leaf size-offset)))
    (return fd)))

;; Fetch errno for this thread, not a cached value from a previous failed call.
(def am_t_errno () -> i32
  (return (ptr-load-i32 (errno-slot) 0)))
