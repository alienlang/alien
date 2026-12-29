;;; bench/media/native/alloc_fault.als -- fault injection and request sizes behind alloc_hooks.als (design Section 9.1).
;;;
;;; Only fault-test builds link this. golden_build.aln renames malloc and calloc in their copy of the hooks to the two
;;; functions below, so the hooks of a scored or oracle build have no trace of it.

(extern-leaf c_malloc "malloc" ((n u64)) -> i64)
(extern-leaf c_calloc "calloc" ((nmemb u64) (size u64)) -> i64)
(extern-leaf c_free "free" ((block i64)) -> void)

(static-i64 largest 0)    ; largest request that reached the allocator, as a u64
(static-i64 countdown 0)  ; the request that takes it from 1 to 0 returns NULL
(static-i64 wanted 0)     ; the hook that it counts: 1 malloc, 2 calloc, 0 both
(static-i64 hit 0)        ; the hook that returned the injected NULL, or 0

;; Block p of n bytes from the hook of that kind, or NULL when it is the request to fail.
(def- filter ((p i64) (n u64) (kind i64)) -> i64
  (if (u> n (static-get largest)) (static-set! largest n))
  (if (or (<= (static-get countdown) 0) (and (!= (static-get wanted) 0) (!= (static-get wanted) kind))) (return p))
  (static-set! countdown (- (static-get countdown) 1))
  (if (!= (static-get countdown) 0) (return p))
  (call-leaf c_free p)
  (static-set! hit kind)
  (return 0))

;; What the hooks call as malloc and calloc in a fault-test build.
(def media_fault_malloc ((n u64)) -> i64 (return (call-leaf filter (call-leaf c_malloc n) n 1)))
(def media_fault_calloc ((nmemb u64) (size u64)) -> i64
  (return (call-leaf filter (call-leaf c_calloc nmemb size) (if (= (umulh nmemb size) 0) (* nmemb size) -1) 2)))

;; Arms request number n of a kind to fail, or none, and says how that went. fault_tests.aln calls these.
(def media_fail_arm ((n i64) (kind i32)) -> void
  (static-set! countdown n)
  (static-set! wanted kind)
  (static-set! hit 0))
(def media_fail_disarm () -> void
  (static-set! countdown 0)
  (static-set! wanted 0))
(def media_fail_left () -> i64 (return (static-get countdown)))
(def media_fail_hit_kind () -> i64 (return (static-get hit)))
(def media_largest_bytes () -> u64 (return (static-get largest)))
(def media_largest_reset () -> void (static-set! largest 0))
