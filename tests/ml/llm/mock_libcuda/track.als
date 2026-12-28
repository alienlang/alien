;;; tests/ml/llm/mock_libcuda/track.als -- Part 2 of the mock CUDA driver: which memory exists, which work still uses it,
;;; deferred copies, and the `calloc` and `fopen` interposers.

;; ---- Allocations ----

;; Row of the live device allocation that holds [p, p + n), or 0. n must be positive. The caller holds the lock.
(def- find_alloc ((p i64) (n i64)) -> i64
  (let ((base i64 (call-leaf at_alloc 0)) (end i64 (* 4 (call-leaf get (offsetof St allocs_hi)))) (j i64 0) (off i64 0))
    (let-mv ((r (ptr u64 mut)) (z i64)) (call-leaf as_u64p base)
      (while (< j end)
        (set! off (- p (ptr-load-u64 r j)))
        (if (and (u< off (ptr-load-u64 r (+ j 1))) (!= (ptr-load-u64 r (+ j 2)) 0))
          (if (u<= n (- (ptr-load-u64 r (+ j 1)) off))
            (return (+ base (shl j 3)))))
        (set! j (+ j 4))))
    (return 0)))

;; Row of the live pinned buffer that holds [p, p + n), or 0. The caller holds the lock.
(def- find_pin ((p i64) (n i64)) -> i64
  (let ((i i64 0) (row i64 (call-leaf at_pin 0)) (off i64 0))
    (while (< i 512)
      (set! off (- p (call-leaf ld row)))
      (if (and (!= (call-leaf ld (+ row (offsetof Pin live))) 0) (u<= off (call-leaf ld (+ row (offsetof Pin sz)))))
        (if (u<= n (- (call-leaf ld (+ row (offsetof Pin sz))) off))
          (return row)))
      (set! row (+ row (sizeof Pin)))
      (set! i (+ i 1)))
    (return 0)))

;; 1 if [p, p + n) lies inside one live device allocation.
(def- check_range ((p i64) (n i64)) -> i64
  (let ((row i64 0))
    (if (or (= p 0) (= n 0)) (return 0))
    (call-leaf lock)
    (set! row (call-leaf find_alloc p n))
    (call-leaf unlock)
    (return (if (!= row 0) 1 0))))

;; 1 if [p, p + n) lies inside one live pinned buffer. Memory of any other kind could be freed under a copy.
(def- is_pinned ((p i64) (n i64)) -> i64
  (let ((row i64 0))
    (call-leaf lock)
    (set! row (call-leaf find_pin p n))
    (call-leaf unlock)
    (return (if (!= row 0) 1 0))))

;; Drop every row of a table whose word at key_off is `key` and whose word at seq_off is at most `upto` (unsigned).
;; The last row fills each gap.
(def- retire ((base i64) (size i64) (cnt i64) (key_off i64) (key i64) (seq_off i64) (upto i64)) -> i64
  (let ((i i64 0) (n i64 0) (row i64 base) (last i64 0))
    (call-leaf lock)
    (set! n (call-leaf get cnt))
    (while (< i n)
      (if (and (= (call-leaf ld (+ row key_off)) key) (u<= (call-leaf ld (+ row seq_off)) upto))
        (progn
          (set! n (- n 1))
          (set! last (+ base (* n size)))
          (if (!= last row) (call-leaf c_memcpy row last size)))
        (progn
          (set! i (+ i 1))
          (set! row (+ row size)))))
    (call-leaf put cnt n)
    (call-leaf unlock)
    (return 0)))

;; ---- Staging buffers in flight ----

;; Record that stream s copies to (d2h = 1) or from [p, p + n).
(def- shaz_add ((s i64) (p i64) (n i64) (d2h i64)) -> i64
  (let ((sq i64 0) (k i64 0) (row i64 0))
    (if (= n 0) (return 0))
    (set! sq (+ (call-leaf hit (offsetof St seq)) 1))
    (call-leaf lock)
    (set! k (call-leaf get (offsetof St shaz_n)))
    (if (< k 256)
      (progn
        (set! row (call-leaf at_shaz k))
        (call-leaf sto (+ row (offsetof Shaz st)) s)
        (call-leaf sto (+ row (offsetof Shaz ctx)) (call-leaf ctx))
        (call-leaf sto (+ row (offsetof Shaz lo)) p)
        (call-leaf sto (+ row (offsetof Shaz hi)) (+ p n))
        (call-leaf sto (+ row (offsetof Shaz d2h)) d2h)
        (call-leaf sto (+ row (offsetof Shaz seq)) sq)
        (call-leaf put (offsetof St shaz_n) (+ k 1))))
    (call-leaf unlock)
    (return 0)))

;; Count a violation if another stream's copy overlaps [p, p + n): any copy for a download, a download for an upload.
(def- shaz_check ((s i64) (p i64) (n i64) (d2h i64)) -> i64
  (let ((i i64 0) (k i64 0) (row i64 (call-leaf at_shaz 0)) (bad i64 0))
    (if (= n 0) (return 0))
    (call-leaf lock)
    (set! k (call-leaf get (offsetof St shaz_n)))
    (while (and (< i k) (= bad 0))
      (if (and (!= (call-leaf ld (+ row (offsetof Shaz st))) s)
               (or (= d2h 1) (!= (call-leaf ld (+ row (offsetof Shaz d2h))) 0)))
        (if (and (u< p (call-leaf ld (+ row (offsetof Shaz hi)))) (u< (call-leaf ld (+ row (offsetof Shaz lo))) (+ p n)))
          (set! bad 1)))
      (set! row (+ row (sizeof Shaz)))
      (set! i (+ i 1)))
    (call-leaf unlock)
    (if (= bad 1) (call-leaf hit (offsetof St viol_shaz)))
    (return 0)))

;; ---- Buffers that a stream still uses ----

;; Record that the work of stream s uses the device or pinned buffer that holds p.
(def- sref_add ((s i64) (c i64) (p i64)) -> i64
  (let ((sq i64 0) (row i64 0) (base i64 0) (sz i64 0) (i i64 0) (n i64 0) (found i64 0))
    (if (or (= s 0) (= p 0)) (return 0))
    (set! sq (+ (call-leaf hit (offsetof St seq)) 1))
    (call-leaf lock)
    (set! row (call-leaf find_alloc p 1))
    (if (= row 0) (set! row (call-leaf find_pin p 1)))
    (if (!= row 0)
      (progn
        (set! base (call-leaf ld row))
        (set! sz (call-leaf ld (+ row 8)))
        (set! n (call-leaf get (offsetof St sref_n)))
        (set! row (call-leaf at_sref 0))
        (while (and (< i n) (= found 0))
          (if (and (= (call-leaf ld (+ row (offsetof Sref st))) s) (= (call-leaf ld (+ row (offsetof Sref base))) base))
            (progn
              (call-leaf sto (+ row (offsetof Sref seq)) sq)
              (set! found 1)))
          (set! row (+ row (sizeof Sref)))
          (set! i (+ i 1)))
        (if (and (= found 0) (< n 4096))
          (progn
            (set! row (call-leaf at_sref n))
            (call-leaf sto (+ row (offsetof Sref st)) s)
            (call-leaf sto (+ row (offsetof Sref ctx)) c)
            (call-leaf sto (+ row (offsetof Sref base)) base)
            (call-leaf sto (+ row (offsetof Sref sz)) sz)
            (call-leaf sto (+ row (offsetof Sref seq)) sq)
            (call-leaf put (offsetof St sref_n) (+ n 1))))))
    (call-leaf unlock)
    (return 0)))

;; 1 if a stream still uses a buffer that overlaps [lo, lo + n). The caller holds the lock.
(def- sref_busy_locked ((lo i64) (n i64)) -> i64
  (let ((i i64 0) (k i64 (call-leaf get (offsetof St sref_n))) (row i64 (call-leaf at_sref 0)) (base i64 0))
    (if (= n 0) (return 0))
    (while (< i k)
      (set! base (call-leaf ld (+ row (offsetof Sref base))))
      (if (and (u< lo (+ base (call-leaf ld (+ row (offsetof Sref sz))))) (u< base (+ lo n))) (return 1))
      (set! row (+ row (sizeof Sref)))
      (set! i (+ i 1)))
    (return 0)))

;; The work of stream s up to sequence number `upto` is done: forget its staging ranges and buffers.
(def- stream_done ((s i64) (upto i64)) -> i64
  (if (= s 0) (return 0))
  (call-leaf retire (call-leaf at_shaz 0) (sizeof Shaz) (offsetof St shaz_n) (offsetof Shaz st) s (offsetof Shaz seq) upto)
  (call-leaf retire (call-leaf at_sref 0) (sizeof Sref) (offsetof St sref_n) (offsetof Sref st) s (offsetof Sref seq) upto)
  (return 0))

;; ---- Legacy-stream DMA and busy kernel inputs ----

;; Mark the whole allocation that holds [d, d + n) as having pending legacy-stream DMA. A synchronous upload from pageable
;; memory returns once the data is staged.
(def- ldma_mark ((d i64) (n i64)) -> i64
  (let ((row i64 0) (k i64 0) (to i64 0))
    (call-leaf lock)
    (set! row (call-leaf find_alloc d n))
    (set! k (call-leaf get (offsetof St ldma_n)))
    (if (and (!= row 0) (< k 8192))
      (progn
        (set! to (call-leaf at_ldma k))
        (call-leaf sto (+ to (offsetof Ldma base)) (call-leaf ld row))
        (call-leaf sto (+ to (offsetof Ldma sz)) (call-leaf ld (+ row (offsetof Alloc sz))))
        (call-leaf sto (+ to (offsetof Ldma ctx)) (call-leaf ctx))
        (call-leaf put (offsetof St ldma_n) (+ k 1))))
    (call-leaf unlock)
    (return 0)))

;; 1 if v points into one of the first k ranges at `row`, whose rows start with a base and a size. The caller holds the
;; lock.
(def- in_ranges ((row i64) (size i64) (cnt i64) (v i64)) -> i64
  (let ((i i64 0) (k i64 (call-leaf get cnt)))
    (while (< i k)
      (if (u< (- v (call-leaf ld row)) (call-leaf ld (+ row 8))) (return 1))
      (set! row (+ row size))
      (set! i (+ i 1)))
    (return 0)))
(def- ldma_hit_locked ((v i64)) -> i64
  (return (call-leaf in_ranges (call-leaf at_ldma 0) (sizeof Ldma) (offsetof St ldma_n) v)))
(def- kbusy_hit_locked ((v i64)) -> i64
  (return (call-leaf in_ranges (call-leaf at_kbusy 0) (sizeof Kbusy) (offsetof St kbusy_n) v)))
(def- ldma_hit ((v i64)) -> i64
  (let ((r i64 0))
    (call-leaf lock)
    (set! r (call-leaf ldma_hit_locked v))
    (call-leaf unlock)
    (return r)))

;; Zero a table count under the lock.
(def- clear_table ((cnt i64)) -> i64
  (call-leaf lock)
  (call-leaf put cnt 0)
  (call-leaf unlock)
  (return 0))
;; Pending legacy-stream DMA of context c is done.
(def- ldma_done ((c i64)) -> i64
  (return (call-leaf retire (call-leaf at_ldma 0) (sizeof Ldma) (offsetof St ldma_n) (offsetof Ldma ctx) c (offsetof Ldma ctx) -1)))
(def- kbusy_done () -> i64 (return (call-leaf clear_table (offsetof St kbusy_n))))
;; Finish all pending legacy-stream DMA. Injected failures stay armed.
(def as_mock_ldma_settle () -> i64 (return (call-leaf clear_table (offsetof St ldma_n))))

;; Mark the allocation that starts at p as an input of an enqueued kernel.
(def- kbusy_add ((p i64)) -> i64
  (let ((row i64 0) (k i64 0) (to i64 0))
    (call-leaf lock)
    (set! row (call-leaf find_alloc p 1))
    (set! k (call-leaf get (offsetof St kbusy_n)))
    (if (and (!= row 0) (< k 8))
      (if (= (call-leaf ld row) p)
        (progn
          (set! to (call-leaf at_kbusy k))
          (call-leaf sto to p)
          (call-leaf sto (+ to 8) (call-leaf ld (+ row (offsetof Alloc sz))))
          (call-leaf put (offsetof St kbusy_n) (+ k 1)))))
    (call-leaf unlock)
    (return 0)))

;; ---- Deferred copies ----

;; Queue a copy. It runs at a synchronization, a query, or before the next kernel.
(def- enq ((d i64) (s i64) (n i64) (d2h i64)) -> i64
  (let ((k i64 0) (row i64 0))
    (call-leaf lock)
    (set! k (call-leaf get (offsetof St pq_n)))
    (if (< k 256)
      (progn
        (set! row (call-leaf at_pend k))
        (call-leaf sto (+ row (offsetof Pend dst)) d)
        (call-leaf sto (+ row (offsetof Pend src)) s)
        (call-leaf sto (+ row (offsetof Pend n)) n)
        (call-leaf sto (+ row (offsetof Pend d2h)) d2h)
        (call-leaf put (offsetof St pq_n) (+ k 1))))
    (call-leaf unlock)
    (return 0)))
(def as_mock_pending () -> i64
  (let ((n i64 0))
    (call-leaf lock)
    (set! n (call-leaf get (offsetof St pq_n)))
    (call-leaf unlock)
    (return n)))

;; Observe an upload of n bytes from s: hash ring (up to 4 MiB), word watch and capture.
(def- note_upload ((s i64) (n i64)) -> i64
  (let ((i i64 0) (h i64 1469598103934665603) (c i64 0) (w i64 0))
    (if (u<= n 4194304)
      (progn
        (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p s)
          (while (< i n)
            (set! h (* (bit-xor h (ptr-load-u8 b i)) 1099511628211))
            (set! i (+ i 1))))
        (call-leaf sto (call-leaf at_ring (call-leaf hit (offsetof St htod_n))) h)))
    (if (!= (call-leaf get (offsetof St watch_on)) 0)
      (progn
        (set! w (call-leaf get (offsetof St watch_v)))
        (set! i 0)
        (let-mv ((u (ptr u16 mut)) (z i64)) (call-leaf as_u16p s)
          (while (< i (shr n 1))
            (if (= (ptr-load-u16 u i) w) (set! c (+ c 1)))
            (set! i (+ i 1))))
        (call-leaf xadd (+ (call-leaf st) (offsetof St watch_hits)) c)))
    (if (and (= (call-leaf get (offsetof St cap_n)) n) (<= n 4096))
      (if (= (call-leaf get (offsetof St cap_done)) 0)
        (progn
          (call-leaf c_memcpy (call-leaf at_cap) s n)
          (call-leaf put (offsetof St cap_done) 1))))
    (return 0)))

;; Copy n bytes to device memory now. Returns a CUresult.
(def- htod_now ((d i64) (s i64) (n i64)) -> i64
  (if (= s 0) (return 1))
  (if (= (call-leaf check_range d n) 0) (return 1))
  (call-leaf c_memcpy d s n)
  (call-leaf note_upload s n)
  (return 0))

;; Run every queued copy.
(def- flush () -> i64
  (let ((n i64 0) (q i64 0) (row i64 0) (i i64 0))
    (call-leaf lock)
    (set! n (call-leaf get (offsetof St pq_n)))
    (if (> n 0)
      (progn
        (set! q (call-leaf c_malloc (* n (sizeof Pend))))
        (call-leaf c_memcpy q (call-leaf at_pend 0) (* n (sizeof Pend)))
        (call-leaf put (offsetof St pq_n) 0)))
    (call-leaf unlock)
    (if (= n 0) (return 0))
    (set! row q)
    (while (< i n)
      (if (!= (call-leaf ld (+ row (offsetof Pend d2h))) 0)
        (call-leaf c_memcpy (call-leaf ld (+ row (offsetof Pend dst))) (call-leaf ld (+ row (offsetof Pend src)))
          (call-leaf ld (+ row (offsetof Pend n))))
        (call-leaf htod_now (call-leaf ld (+ row (offsetof Pend dst))) (call-leaf ld (+ row (offsetof Pend src)))
          (call-leaf ld (+ row (offsetof Pend n)))))
      (set! row (+ row (sizeof Pend)))
      (set! i (+ i 1)))
    (call-leaf c_free q)
    (return 0)))

;; 1 if the host side (host = 1) or device side of a queued copy starts inside [base, base + sz). The caller holds the lock.
(def- queued_locked ((base i64) (sz i64) (host i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf get (offsetof St pq_n))) (row i64 (call-leaf at_pend 0)) (lo i64 0))
    (while (< i n)
      (set! lo (call-leaf ld (+ row (if (= (call-leaf ld (+ row (offsetof Pend d2h))) host) (offsetof Pend dst) (offsetof Pend src)))))
      (if (u< (- lo base) sz) (return 1))
      (set! row (+ row (sizeof Pend)))
      (set! i (+ i 1)))
    (return 0)))

;; Forget the self-test reader (which = 0) or writer (1).
(def- u64_forget ((which i64)) -> i64
  (call-leaf put (+ (offsetof St u64_r_st) (shl which 3)) 0)
  (return (call-leaf put (+ (offsetof St u64_r_buf) (shl which 3)) 0)))

;; ---- Teardown ----

;; Free every device allocation and forget the work that used it. The caller holds the lock.
(def- free_devices () -> i64
  (let ((i i64 0) (n i64 (call-leaf get (offsetof St allocs_hi))) (row i64 (call-leaf at_alloc 0)))
    (while (< i n)
      (if (!= (call-leaf ld (+ row (offsetof Alloc live))) 0)
        (progn
          (call-leaf c_free (call-leaf ld row))
          (call-leaf sto (+ row (offsetof Alloc live)) 0)))
      (set! row (+ row (sizeof Alloc)))
      (set! i (+ i 1)))
    (call-leaf clear_span (offsetof St sref_n) (offsetof St sref_n))
    (call-leaf clear_span (offsetof St ldma_n) (offsetof St kbusy_n))
    (call-leaf put (offsetof St mem_used) 0)
    (return (call-leaf put (offsetof St live_dev) 0))))

;; The driver forgets every device allocation, as after a context reset. Context references stay.
(def as_mock_forget () -> i64
  (call-leaf lock)
  (call-leaf free_devices)
  (call-leaf unlock)
  (return 0))

;; Free everything that an engine leaked on purpose, so that leak accounting restarts at zero.
(def as_mock_purge () -> i64
  (let ((i i64 0) (row i64 (call-leaf at_pin 0)))
    (call-leaf lock)
    (call-leaf free_devices)
    (while (< i 512)
      (if (!= (call-leaf ld (+ row (offsetof Pin live))) 0) (call-leaf c_free (call-leaf ld row)))
      (call-leaf sto (+ row (offsetof Pin live)) 0)
      (call-leaf sto (+ row (offsetof Pin invalidated)) 0)
      (call-leaf sto (+ row (offsetof Pin ctx)) 0)
      (set! row (+ row (sizeof Pin)))
      (set! i (+ i 1)))
    (call-leaf clear_span (offsetof St pq_n) (offsetof St shaz_n))
    (call-leaf u64_forget 0)
    (call-leaf u64_forget 1)
    (call-leaf clear_span (offsetof St ldma_drop) (offsetof St awq_arm))
    (set! i 0)
    (while (< i 1024) (call-leaf sto (call-leaf at_ref i) 0) (set! i (+ i 1)))
    (call-leaf set_ctx 0)
    (if (!= (call-leaf stk) 0) (progn (call-leaf c_free (call-leaf stk)) (call-leaf set_stk 0)))
    (call-leaf clear_span (offsetof St live_host) (offsetof St live_gexecs))
    (call-leaf unlock)
    (return 0)))

;; Free the PTX text of every loaded library. No kernel can be launched afterwards.
(def as_mock_unload_libs () -> i64
  (let ((i i64 0))
    (while (< i 16)
      (call-leaf c_free (call-leaf ld (call-leaf at_lib i)))
      (call-leaf sto (call-leaf at_lib i) 0)
      (set! i (+ i 1)))
    (return 0)))

;; ---- Interposers ----

;; Fail the next n callocs of `total` or `total2` bytes in all: the engine's quarantine records have 32 and 64 bytes.
(def as_mock_calloc_fail ((total i64) (total2 i64) (n i64)) -> i64
  (call-leaf put (offsetof St calloc_sz) total)
  (call-leaf put (offsetof St calloc_sz2) total2)
  (return (call-leaf put (offsetof St calloc_n) (call-leaf sx n))))
;; Do that at the next cuMemFree_v2 and without a limit, so that memory runs out only during a teardown.
(def as_mock_calloc_fail_at_free ((total i64) (total2 i64)) -> i64
  (call-leaf put (offsetof St cof_a) total)
  (call-leaf put (offsetof St cof_b) total2)
  (return (call-leaf put (offsetof St cof) 1)))

;; Interposed for the engine. calloc(4, 8) is the shape of the record that the engine reserves before it creates a buffer,
;; stream or event. This can run during thread start, so it must not use thread-specific data.
(def calloc ((a i64) (b i64)) -> i64
  (let ((n i64 (* a b)) (r i64 0))
    (if (!= (umulh a b) 0) (return 0))
    (if (> (call-leaf get (offsetof St calloc_n)) 0)
      (if (or (= n (call-leaf get (offsetof St calloc_sz))) (= n (call-leaf get (offsetof St calloc_sz2))))
        (if (= (call-leaf take_at (offsetof St calloc_n)) 1) (return 0))))
    (set! r (call-leaf c_malloc n))
    (if (= r 0) (return 0))
    (call-leaf c_memset r 0 n)
    (if (and (= a 4) (= b 8)) (call-leaf put (offsetof St res32) 1))
    (return r)))

;; Use up the reservation, or count a creation without one.
(def- take_res () -> i64
  (if (= (call-leaf xchg (+ (call-leaf st) (offsetof St res32)) 0) 0) (call-leaf hit (offsetof St unres)))
  (return 0))

;; Interposed for the engine: counts checkpoint opens, paths with "..", and paths with "nulprobe".
(def fopen ((p i64) (m i64)) -> i64
  (let ((n i64 0))
    (if (!= p 0)
      (progn
        (set! n (call-leaf c_strlen p))
        (if (> n 12)
          (if (!= (call-leaf c_memmem (- (+ p n) 12) 12 (bytes ".safetensors")) 0) (call-leaf hit (offsetof St st_opens))))
        (if (!= (call-leaf c_memmem p n (bytes "..")) 0) (call-leaf hit (offsetof St dotdot)))
        (if (!= (call-leaf c_memmem p n (bytes "nulprobe")) 0) (call-leaf hit (offsetof St nulprobe)))))
    (return (call-leaf c_fopen64 p m))))
