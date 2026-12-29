;;; bench/media/native/alloc_hooks.als -- allocation-failure and cap-refusal signals of the C arms (design Section 9.1).
;;;
;;; run.aln patches src/utils/utils.c of the pinned libwebp, so WebPSafeMalloc and WebPSafeCalloc call media_rec_malloc
;;; and media_rec_calloc, and a request past WEBP_MAX_ALLOCABLE_MEMORY reports itself to media_cap_refusal. libpng's
;;; allocator callbacks and the harness's own blocks use the same functions, and every arm links this object.
;;; c/alloc_hooks.h declares it for the arms that are still C. Only a NULL for a nonzero request counts as a failure,
;;; because malloc(0) and calloc(0, n) may return NULL. alloc_fault.als adds the fault injection of the fault tests.

(extern-leaf c_malloc "malloc" ((n u64)) -> i64)
(extern-leaf c_calloc "calloc" ((nmemb u64) (size u64)) -> i64)

(static-i64 media_null_returns 0 :export)  ; NULL returns for nonzero requests: always a harness failure
(static-i64 media_cap_refusals 0 :export)  ; requests that a build-time cap refused before the allocator saw them
(static-i64 media_last_refused 0 :export)  ; bytes of the last refused request, at most the largest u64

;; malloc and calloc that count a NULL.
(def media_rec_malloc ((n u64)) -> i64
  (let ((p i64 (call-leaf c_malloc n)))
    (if (and (= p 0) (!= n 0)) (static-set! media_null_returns (+ (static-get media_null_returns) 1)))
    (return p)))

(def media_rec_calloc ((nmemb u64) (size u64)) -> i64
  (let ((p i64 (call-leaf c_calloc nmemb size)))
    (if (and (= p 0) (!= nmemb 0) (!= size 0))
      (static-set! media_null_returns (+ (static-get media_null_returns) 1)))
    (return p)))

;; Counts a refused request and keeps its size.
(def media_cap_refusal ((nmemb u64) (size u64)) -> void
  (static-set! media_cap_refusals (+ (static-get media_cap_refusals) 1))
  (static-set! media_last_refused (if (= (umulh nmemb size) 0) (* nmemb size) -1)))

;; Forgets everything recorded so far.
(def media_signals_reset () -> void
  (static-set! media_null_returns 0)
  (static-set! media_cap_refusals 0)
  (static-set! media_last_refused 0))

;; The counts for typed FFI, which names functions and not data.
(def media_null_count () -> i64 (return (static-get media_null_returns)))
(def media_cap_count () -> i64 (return (static-get media_cap_refusals)))
(def media_last_refused_bytes () -> u64 (return (static-get media_last_refused)))
