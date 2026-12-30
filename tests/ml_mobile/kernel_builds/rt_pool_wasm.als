;;; Runs the Wasm32 pool of ext/ml_mobile/runtime/ampk_pool_wasm_s.als through its C ABI.

(extern-c pool-bytes ((threads u32)) -> u32 "ampk_pool_struct_bytes")
(extern-c pool-init ((pool u32) (threads u32) (stack u32) (unpinned i32) (used (ptr u32 mut))) -> i32 "ampk_pool_init")
(extern-c pool-run ((pool u32) (total u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx (ptr u32 mut))) -> i32
  "ampk_pool_run")
(extern-c pool-run-dyn ((pool u32) (total u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx (ptr u32 mut)))
  -> i32 "ampk_pool_run_dyn")
(extern-c pool-destroy ((pool u32)) -> void "ampk_pool_destroy")
(extern-c pool-record ((pool u32) (tid u32) (addr u32)) -> void "ampk_pool_record_sp")

;; The calls that the task saw, its last worker, begin and end, and the status that it returns.
(static-buf seen 20 :align 4)

(def- task ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32
  (let ((p (ptr u32 mut) (ptr-cast ctx (ptr u32 mut))))
    (ptr-put-u32! p 0 (+ (ptr-load-u32 p 0) 1))
    (ptr-put-u32! p 1 tid) (ptr-put-u32! p 2 begin) (ptr-put-u32! p 3 end)
    (return (ptr-load-i32 (ptr-cast ctx (ptr i32)) 4))))

;; Run a job of total items whose task returns status. 1 if it ran once as worker 0 over all of them and returned its status.
(def- one-share ((dyn i64) (total i64) (status i64)) -> i64
  (slice-memset! seen 0 170 16)
  (put-u32! seen 0 0) (put-u32! seen 16 status)
  (let ((rc i64 (if (= dyn 0) (pool-run 64 total (leaf-addr task) seen) (pool-run-dyn 64 total (leaf-addr task) seen))))
    (return (if (and (= rc status) (= (load-u32 seen 0) 1) (= (load-u32 seen 4) 0) (= (load-u32 seen 8) 0) (= (load-u32 seen 12) total)) 1 0))))

;; The number of the first check that fails, or 0. A job without a task is AMPK_ERR_ARG (1).
(def mlm_pool_wasm_check () -> i32
  (if (or (!= (pool-bytes 1) 0) (!= (pool-bytes 64) 0)) (return 1))
  (put-u32! seen 0 7)
  (if (or (!= (pool-init 0 4 65536 0 seen) 0) (!= (load-u32 seen 0) 0)) (return 2))
  (if (!= (pool-init 64 4 65536 1 (null-ptr (ptr u32 mut))) 0) (return 3))
  (if (or (= (call-leaf one-share 0 10 0) 0) (= (call-leaf one-share 0 4294967295 5) 0)) (return 4))
  (if (or (= (call-leaf one-share 1 10 0) 0) (= (call-leaf one-share 1 0 7) 0)) (return 5))
  (put-u32! seen 0 0)
  (if (or (!= (pool-run 0 3 (null-ptr (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) seen) 1)
          (!= (pool-run-dyn 0 3 (null-ptr (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) seen) 1)
          (!= (load-u32 seen 0) 0))
    (return 6))
  (pool-record 64 1 4096)
  (pool-destroy 64)
  (return (if (= (load-u32 seen 0) 0) 0 7)))
