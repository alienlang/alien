;;; tests/ml/llm/mock_libcuda/thread_check.als -- Thread checks of the mock CUDA driver, linked into the host suite
;;; (tests/ml/llm/alien_serve_host_test.aln). Two threads free the same buffer at the same time, round after round: one
;;; free must succeed and the other must report an unknown pointer. Both threads then exit with a pushed context, whose
;;; stack Memcheck reports if the driver keeps it.

(extern-leaf t_malloc "malloc" ((n i64)) -> i64)
(extern-leaf t_free "free" ((p i64)) -> i64)
(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (fn i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (ret i64)) -> i64)
(extern-leaf t_bar_init "pthread_barrier_init" ((b i64) (attr i64) (n i64)) -> i64)
(extern-leaf t_bar_wait "pthread_barrier_wait" ((b i64)) -> i64)
(extern-leaf t_bar_destroy "pthread_barrier_destroy" ((b i64)) -> i64)
(extern-leaf cu_push "cuCtxPushCurrent_v2" ((c i64)) -> i64)
(extern-leaf cu_alloc "cuMemAlloc_v2" ((out i64) (n i64)) -> i64)
(extern-leaf cu_free "cuMemFree_v2" ((p i64)) -> i64)
(extern-leaf cu_alloc_host "cuMemAllocHost_v2" ((out i64) (n i64)) -> i64)
(extern-leaf cu_free_host "cuMemFreeHost" ((p i64)) -> i64)

;; State that both threads share. `host` selects pinned buffers. `won` and `lost` count frees that returned 0 and 1.
(struct-layout Race
  (bar0 u64) (bar1 u64) (bar2 u64) (bar3 u64) (buf u64) (ctx u64) (host u64) (rounds u64) (won u64) (lost u64) (t0 u64)
  (t1 u64))

;; View of an address as 64-bit words, then a plain load, a plain store, and an atomic add of 1.
(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- rd ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (ptr-load-u64 p z))))
(def- wr ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (ptr-put-u64! p z v) (return 0)))
(def- inc ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (atomic-xadd-u64! p z 1))))

;; Body of each thread. The first barrier's serial thread (-1, or 0xffffffff as an int) allocates the round's buffer.
(def- racer ((g i64)) -> i64
  (let ((i i64 0) (p i64 0) (rc i64 0) (host i64 (call-leaf rd (+ g (offsetof Race host)))))
    (call-leaf cu_push (call-leaf rd (+ g (offsetof Race ctx))))
    (while (< i (call-leaf rd (+ g (offsetof Race rounds))))
      (if (!= (bit-and (call-leaf t_bar_wait g) 0xffffffff) 0)
        (if (= host 0)
          (call-leaf cu_alloc (+ g (offsetof Race buf)) 64)
          (call-leaf cu_alloc_host (+ g (offsetof Race buf)) 64)))
      (call-leaf t_bar_wait g)
      (set! p (call-leaf rd (+ g (offsetof Race buf))))
      (set! rc (if (= host 0) (call-leaf cu_free p) (call-leaf cu_free_host p)))
      (if (= rc 0) (call-leaf inc (+ g (offsetof Race won))))
      (if (= rc 1) (call-leaf inc (+ g (offsetof Race lost))))
      (set! i (+ i 1)))
    (return 0)))
(const-ptr-table thread-bodies ((leaf-addr racer)))

;; Race `rounds` frees in context c. Returns 1 if every round had one winner and one loser.
(def mock_race_frees ((c i64) (host i64) (rounds i64)) -> i64
  (let ((g i64 (call-leaf t_malloc (sizeof Race))) (ok i64 0) (f i64 (table-ref thread-bodies 0)))
    (call-leaf t_bar_init g 0 2)
    (call-leaf wr (+ g (offsetof Race ctx)) c)
    (call-leaf wr (+ g (offsetof Race host)) host)
    (call-leaf wr (+ g (offsetof Race rounds)) rounds)
    (call-leaf wr (+ g (offsetof Race won)) 0)
    (call-leaf wr (+ g (offsetof Race lost)) 0)
    (if (!= (bit-and (call-leaf t_create (+ g (offsetof Race t0)) 0 f g) 0xffffffff) 0) (return 0))
    (if (!= (bit-and (call-leaf t_create (+ g (offsetof Race t1)) 0 f g) 0xffffffff) 0) (return 0))
    (call-leaf t_join (call-leaf rd (+ g (offsetof Race t0))) 0)
    (call-leaf t_join (call-leaf rd (+ g (offsetof Race t1))) 0)
    (if (and (= (call-leaf rd (+ g (offsetof Race won))) rounds) (= (call-leaf rd (+ g (offsetof Race lost))) rounds)) (set! ok 1))
    (call-leaf t_bar_destroy g)
    (call-leaf t_free g)
    (return ok)))
