;;; Wasm32 has no worker threads: a pool owns no memory, and a job runs as one share on the thread that asks for it.
;;; Sizes and addresses are 32-bit words, as in the C ABI of the native pool in ampk_pool_host_s.als.

(def ampk_pool_struct_bytes ((n u32)) -> u32 (return 0))

;; No worker has used any stack.
(def ampk_pool_init ((p u32) (n u32) (stack u32) (unpinned i32) (used (ptr u32 mut))) -> i32
  (if (not (ptr-null? used)) (ptr-put-u32! used 0 0))
  (return 0))

;; Run the pool task of ampk_model.par_run as one share, or AMPK_ERR_ARG (1) without one.
(def ampk_pool_run ((p u32) (n u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx c-ptr)) -> i32
  (if (ptr-null? fn) (return 1))
  (return (call-fn-ptr fn ctx 0 0 n)))
(def ampk_pool_run_dyn ((p u32) (n u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx c-ptr)) -> i32
  (return (call-leaf ampk_pool_run p n fn ctx)))

(def ampk_pool_destroy ((p u32)) -> void (return))
(def ampk_pool_record_sp ((p u32) (tid u32) (addr u32)) -> void (return))
