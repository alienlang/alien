;;; tests/ml/ffi/host_leaves/w23_pure_drivers/kv_oom.als -- KV_POOL_APPLY when the slot_map scratch can't be allocated.
;;; The kvo_* functions are the C boundary in m18_w1c_rt_ops_fs_test.aln, which includes the ML runtime. That test links
;;; with --wrap=malloc and --wrap=calloc, and binds the two wrappers to kvo_malloc and kvo_calloc below, which fail only a
;;; block of the armed size: the 8 KiB bitset of a 4096 x 16 pool, or the 16 KiB hash table of a 524288 x 64 pool, for
;;; 1,024 tokens. Prints the error code of each apply.

(extern-leaf c_realloc "realloc" ((p i64) (n i64)) -> i64)
(extern-leaf kvo_state "kvo_state" () -> i64)
(extern-leaf kvo_pool "kvo_pool" ((s i64) (blocks i64) (bsz i64) (h i64) (ec i64) (eb i64)) -> i64)
(extern-leaf kvo_slot "kvo_slot" ((s i64) (ints i64) (n i64) (h i64) (eb i64)) -> i64)
(extern-leaf kvo_apply "kvo_apply" ((s i64) (h i64) (ec i64) (eb i64)) -> i64)

(static-i64 fail-bytes 0)

;; malloc and calloc of the whole process. realloc of address 0 allocates and isn't wrapped.
(def kvo_malloc ((n i64)) -> i64
  (if (and (!= n 0) (= n (static-get fail-bytes))) (return 0))
  (return (call-leaf c_realloc 0 n)))
(def kvo_calloc ((n i64) (size i64)) -> i64
  (let ((p i64 0))
    (if (!= (umulh n size) 0) (return 0))
    (set! p (call-leaf kvo_malloc (* n size)))
    (if (!= p 0) (call-leaf c_memset p 0 (* n size)))
    (return p)))

;; Prints "name=" and the result of one 1,024-token KV_POOL_APPLY on a [blocks, 1, bsz, 1] pool whose first slot_map block is
;; out of range: "ok", an error code, or "setup" when the pools or buffers can't be made. h holds the handles of the key
;; and value pools, of the new keys and values, and of the slot map.
(def- apply_bad_first ((name (slice u8)) (blocks i64) (bsz i64) (fail i64)) -> i64
  (let ((s i64 (call-leaf kvo_state)) (h i64 (call-leaf zeroed 40)) (ec i64 (call-leaf zeroed 64)) (eb i64 (call-leaf zeroed 256))
        (m i64 0) (i i64 0) (b i64 (call-leaf raw 512)) (e i64 0) (ok i64 0))
    (set! e (call-leaf app (call-leaf app b name) (bytes "=")))
    (if (!= s 0)
      (if (and (= (call-leaf kvo_pool s blocks bsz h ec eb) 1) (= (call-leaf kvo_pool s blocks bsz (+ h 8) ec eb) 1)
               (!= (call-leaf kvo_slot s 0 1024 (+ h 16) eb) 0) (!= (call-leaf kvo_slot s 0 1024 (+ h 24) eb) 0))
        (set! m (call-leaf kvo_slot s 1 2048 (+ h 32) eb))))
    (if (= m 0)
      (set! e (call-leaf app e (bytes "setup\n")))
      (progn
        (while (< i 1024)
          (call-leaf sti (+ m (* 8 i)) i)
          (call-leaf sti (+ m (+ (* 8 i) 4)) 0)
          (set! i (+ i 1)))
        (call-leaf sti m blocks)
        (static-set! fail-bytes fail)
        (set! ok (call-leaf kvo_apply s h ec eb))
        (static-set! fail-bytes 0)
        (if (= ok 1) (set! e (call-leaf app e (bytes "ok"))) (set! e (call-leaf appz e ec)))
        (set! e (call-leaf app e (bytes "\n")))))
    (return (call-leaf emit 1 b e))))

;; Runs the four cases. The caller judges the output.
(def kv_oom_main ((argc i64) (argv i64)) -> i64
  (call-leaf apply_bad_first (bytes "bitset_fail") 4096 16 8192)
  (call-leaf apply_bad_first (bytes "bitset") 4096 16 0)
  (call-leaf apply_bad_first (bytes "hash_fail") 524288 64 16384)
  (call-leaf apply_bad_first (bytes "hash") 524288 64 0)
  (return 0))
