;;; tests/otel/lib_hosts/worker_spans.als -- The texts that shard_unmap_host.als hands to the C library: the setting for the number of
;;; workers, and the span names of the workers and of the main thread. The IR verifier refuses memory from malloc in a module
;;; that has the address of a leaf, as the host has, so this is a module of its own.

(extern-leaf c_malloc "malloc" ((n u64)) -> c-ptr)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_memmem "memmem" ((hay c-ptr) (n u64) (needle c-ptr) (m u64)) -> c-ptr)
(extern-leaf c_setenv "setenv" ((name c-ptr) (value c-ptr) (overwrite i32)) -> i32)

(def- chars ((a c-ptr)) -> (ptr u8 mut) (return (ptr-cast a (ptr u8 mut))))

;; A copy of s with a final NUL. The caller frees it.
(def- c-string ((s (slice u8))) -> c-ptr
  (let ((a c-ptr (call-leaf c_malloc (+ (len s) 1))))
    (let ((p (ptr u8 mut) (call-leaf chars a)) (i i64 0))
      (while (< i (len s)) (ptr-put-u8! p i (at s i)) (set! i (+ i 1)))
      (ptr-put-u8! p i 0))
    (return a)))

;; Asks for 24 workers. Returns 1 on success.
(def ask_for_workers () -> i64
  (let ((name c-ptr (call-leaf c-string (bytes "ALIEN_ACR_WORKERS"))) (value c-ptr (call-leaf c-string (bytes "24"))) (rc i64 -1))
    (set! rc (call-leaf c_setenv name value 1))
    (call-leaf c_free name)
    (call-leaf c_free value)
    (return (if (= rc 0) 1 0))))

;; Returns 1 when the n bytes at a hold the span name of the main thread ("xw.main", for main-span 1) or of the workers ("xw.s").
(def span_name_in ((a c-ptr) (n u64) (main-span i64)) -> i64
  (let ((name c-ptr 0) (found c-ptr 0))
    (set! name (if (= main-span 1) (call-leaf c-string (bytes "xw.main")) (call-leaf c-string (bytes "xw.s"))))
    (set! found (call-leaf c_memmem a n name (if (= main-span 1) 7 4)))
    (call-leaf c_free name)
    (return (if (= found 0) 0 1))))
