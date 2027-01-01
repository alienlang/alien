;;; tests/ml/w31_pure_drivers/m20_hooks.als
;;; State words, fake driver calls and thread bodies of the m20 whitebox suites (DMA, cuBLASLt workspace, sessions). A driver call
;;; that only records or injects a value and a plain pthread body need no Alien runtime, so they are leaves here. The suites read
;;; and write every word through the bridge table, by the name and width it has here; expected values and verdicts live only there.
;;; A C caller may pass more arguments than a leaf declares, which every supported C ABI lets a callee ignore.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir --allow-extern-leaf <the leaves below>.

(extern-leaf c-memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c-free "free" ((p i64)) -> void)
(extern-leaf c-usleep "usleep" ((us i64)) -> i64)
(extern-leaf c-lock "pthread_mutex_lock" ((m i64)) -> i64)
(extern-leaf c-unlock "pthread_mutex_unlock" ((m i64)) -> i64)
(extern-leaf c-broadcast "pthread_cond_broadcast" ((c i64)) -> i64)
(extern-leaf ffi-rpc "wb_alien_ml_ffi_rpc" ((st i64) (cmd i64) (n i64) (out i64) (cap i64) (out-n i64)) -> i32)

;; DMA control page: the only bytes the fake copies may touch, a host-registration fault, and where RtDmaRec keeps its rank.
(static-i64 g_c6a_cp_lo 0 :export)
(static-i64 g_c6a_cp_hi 0 :export)
(static-u32 g_c6a_cp_reg_fail 0 :export)
(static-i64 g_c6a_rank_offset 0 :export)
;; Workspace allocator.
(static-i64 g_c6a_ws_next_ptr 0x10000000 :export)
(static-u32 g_c6a_ws_allocs 0 :export)
(static-u32 g_c6a_ws_frees 0 :export)
(static-u32 g_c6a_ws_live 0 :export)
(static-u32 g_c6a_ws_fail_alloc 0 :export)
;; cuBLASLt events, streams, matmuls and the quarantine allocator.
(static-u32 g_c6a_lt_ev_rec_calls 0 :export)
(static-u32 g_c6a_lt_ev_sync_calls 0 :export)
(static-u32 g_c6a_lt_ev_query_calls 0 :export)
(static-u32 g_c6a_lt_matmul_calls 0 :export)
(static-u32 g_c6a_lt_stream_sync_calls 0 :export)
(static-u32 g_c6a_lt_quarantine_allocs 0 :export)
(static-u32 g_c6a_lt_quarantine_frees 0 :export)
(static-u32 g_c6a_lt_ev_sync_rc 0 :export)
(static-u32 g_c6a_lt_stream_sync_rc 0 :export)
;; cuBLAS GEMM calls. The observed session flag is copied from the address in g_c6a_xf_tf32_at.
(static-i64 g_c6a_xf_tf32_at 0 :export)
(static-u32 g_c6a_xf_sgemm_calls 0 :export)
(static-u32 g_c6a_xf_gemm_ex_calls 0 :export)
(static-u8 g_c6a_xf_observed_tf32 1 :export)
(static-u32 g_c6a_xf_observed_compute 0 :export)
;; ZERO_ONCE allocator.
(static-u32 g_c6a_zo_allocs 0 :export)
(static-u32 g_c6a_zo_frees 0 :export)
(static-u32 g_c6a_zo_memsets 0 :export)
(static-i64 g_c6a_zo_next_ptr 0x20000000 :export)
;; Batch-copy launches: up to four records at g_c6a_bcopy_rec, each the entry count (8 bytes) and the by-value parameter struct.
(static-u32 g_c6a_bcopy_launches 0 :export)
(static-u32 g_c6a_bcopy_bad_params 0 :export)
(static-i64 g_c6a_bcopy_rec 0 :export)
(static-i64 g_c6a_bcopy_bytes 0 :export)
(static-u32 g_c6a_ab_wgmma_freed 0 :export)
;; Mutex holder: 0 before it has the lock, 1 while it holds it, 2 to release it.
(static-u32 g_c6a_hold_state 0 :atomic :export)

;; Typed views of an address handed over by C.
(def- p64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- p32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- p8 ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))

;; Loads and stores one 64-bit word.
(def- get64 ((p i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf p64 p) (return (ptr-load-u64 a z))))
(def- put64 ((p i64) (v i64)) -> void
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf p64 p) (ptr-put-u64! a z v)))
;; Loads and stores one 32-bit word.
(def- get32 ((p i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p) (return (ptr-load-u32 a z))))
(def- put32 ((p i64) (v i64)) -> void
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p) (ptr-put-u32! a z (bit-and v 0xffffffff))))
;; Loads and stores one byte.
(def- get8 ((p i64)) -> i64
  (let-mv ((a (ptr u8 mut)) (z i64)) (call-leaf p8 p) (return (ptr-load-u8 a z))))
(def- put8 ((p i64) (v i64)) -> void
  (let-mv ((a (ptr u8 mut)) (z i64)) (call-leaf p8 p) (ptr-put-u8! a z (bit-and v 255))))

;; Any driver or cuBLAS call that succeeds without an effect.
(def c6a_ok () -> i32 (return 0))

;; ---- DMA control page ----

;; memcpy when the n bytes at the device address lie in the control page's shadow buffer.
(def- copy-inside ((dev i64) (d i64) (s i64) (n i64)) -> void
  (if (and (>= dev (static-get g_c6a_cp_lo)) (<= (+ dev n) (static-get g_c6a_cp_hi))) (call-leaf c-memcpy d s n)))
;; cuMemcpyHtoDAsync_v2 and cuMemcpyDtoHAsync_v2.
(def c6a_cp_h2d ((d i64) (s i64) (n i64)) -> i32 (call-leaf copy-inside d d s n) (return 0))
(def c6a_cp_d2h ((d i64) (s i64) (n i64)) -> i32 (call-leaf copy-inside s d s n) (return 0))
;; cuMemHostRegister that fails with CUDA_ERROR_OUT_OF_MEMORY on demand.
(def c6a_cp_reg () -> i32 (return (if (= (static-get g_c6a_cp_reg_fail) 0) 0 2)))
;; ncclAllGather of a two-rank group whose peer sent the same record with rank 1.
(def c6a_cp_allgather ((sb i64) (rb i64) (n i64)) -> i32
  (call-leaf c-memcpy rb sb n)
  (call-leaf c-memcpy (+ rb n) sb n)
  (call-leaf put32 (+ (+ rb n) (static-get g_c6a_rank_offset)) 1)
  (return 0))

;; ---- Workspace lease ----

;; cuMemAlloc_v2 that hands out made-up addresses at least 4 KiB apart.
(def c6a_ws_alloc ((out i64) (bytes i64)) -> i32
  (if (!= (static-get g_c6a_ws_fail_alloc) 0) (return 2))
  (if (or (= out 0) (= bytes 0)) (return 1))
  (static-set! g_c6a_ws_next_ptr (+ (static-get g_c6a_ws_next_ptr) (if (< bytes 4096) 4096 bytes)))
  (call-leaf put64 out (static-get g_c6a_ws_next_ptr))
  (static-set! g_c6a_ws_allocs (+ (static-get g_c6a_ws_allocs) 1))
  (static-set! g_c6a_ws_live (+ (static-get g_c6a_ws_live) 1))
  (return 0))
;; cuMemFree_v2.
(def c6a_ws_free ((p i64)) -> i32
  (if (= p 0) (return 1))
  (static-set! g_c6a_ws_frees (+ (static-get g_c6a_ws_frees) 1))
  (static-set! g_c6a_ws_live (bit-and (- (static-get g_c6a_ws_live) 1) 0xffffffff))
  (return 0))
;; cuStreamEndCapture and cuGraphInstantiateWithFlags.
(def c6a_cg_end ((s i64) (graph i64)) -> i32 (call-leaf put64 graph 0x6001) (return 0))
(def c6a_cg_inst ((exec i64)) -> i32 (call-leaf put64 exec 0x7001) (return 0))

;; ---- cuBLASLt deadline drain ----

;; Event and stream calls that count, return an injected result, or take 75 ms.
(def c6a_lt_ev_record () -> i32
  (static-set! g_c6a_lt_ev_rec_calls (+ (static-get g_c6a_lt_ev_rec_calls) 1))
  (return 0))
(def c6a_lt_ev_sync () -> i32
  (static-set! g_c6a_lt_ev_sync_calls (+ (static-get g_c6a_lt_ev_sync_calls) 1))
  (return (static-get g_c6a_lt_ev_sync_rc)))
(def c6a_lt_ev_sync_slow () -> i32
  (static-set! g_c6a_lt_ev_sync_calls (+ (static-get g_c6a_lt_ev_sync_calls) 1))
  (call-leaf c-usleep 75000)
  (return 0))
(def c6a_lt_ev_query_ready () -> i32
  (static-set! g_c6a_lt_ev_query_calls (+ (static-get g_c6a_lt_ev_query_calls) 1))
  (return 0))
(def c6a_lt_ev_query_slow () -> i32
  (static-set! g_c6a_lt_ev_query_calls (+ (static-get g_c6a_lt_ev_query_calls) 1))
  (call-leaf c-usleep 75000)
  (return 0))
(def c6a_lt_stream_sync () -> i32
  (static-set! g_c6a_lt_stream_sync_calls (+ (static-get g_c6a_lt_stream_sync_calls) 1))
  (return (static-get g_c6a_lt_stream_sync_rc)))
;; cublasLtMatmul.
(def c6a_lt_matmul_fast () -> i32
  (static-set! g_c6a_lt_matmul_calls (+ (static-get g_c6a_lt_matmul_calls) 1))
  (return 0))
(def c6a_lt_matmul_slow () -> i32
  (static-set! g_c6a_lt_matmul_calls (+ (static-get g_c6a_lt_matmul_calls) 1))
  (call-leaf c-usleep 75000)
  (return 0))
;; cuEventElapsedTime: 1.0f milliseconds.
(def c6a_lt_ev_elapsed ((ms i64)) -> i32 (if (!= ms 0) (call-leaf put32 ms 0x3f800000)) (return 0))
;; Allocator of the scratch that a failed drain must keep.
(def c6a_lt_quarantine_alloc ((out i64)) -> i32
  (static-set! g_c6a_lt_quarantine_allocs (+ (static-get g_c6a_lt_quarantine_allocs) 1))
  (call-leaf put64 out (+ 0x99000000 (* (static-get g_c6a_lt_quarantine_allocs) 0x1000)))
  (return 0))
(def c6a_lt_quarantine_free () -> i32
  (static-set! g_c6a_lt_quarantine_frees (+ (static-get g_c6a_lt_quarantine_frees) 1))
  (return 0))

;; ---- Packed GEMM ----

;; Copies the watched session flag.
(def- observe-tf32 () -> void
  (if (!= (static-get g_c6a_xf_tf32_at) 0) (static-set! g_c6a_xf_observed_tf32 (call-leaf get8 (static-get g_c6a_xf_tf32_at)))))
;; cublasSgemm_v2.
(def c6a_xf_sgemm () -> i32
  (static-set! g_c6a_xf_sgemm_calls (+ (static-get g_c6a_xf_sgemm_calls) 1))
  (call-leaf observe-tf32)
  (return 0))

;; The fake cublasGemmEx is the Pure Alien DSO's, because its compute type is the 18th argument and a leaf takes 16; the DSO carries the wide call in argument pairs.
;; It packs the arguments into a descriptor, with the compute type at offset 48, and returns what this answers for it: success.
(def mock_cublas_fs_validate ((desc i64)) -> i32
  (static-set! g_c6a_xf_gemm_ex_calls (+ (static-get g_c6a_xf_gemm_ex_calls) 1))
  (static-set! g_c6a_xf_observed_compute (call-leaf get32 (+ desc 48)))
  (call-leaf observe-tf32)
  (return 0))
;; The rest of that file's imports, which no call of these suites reaches.
(def mock_cublas_fs_snapshot_scalars () -> void (return))
(def mock_cublas_fs_exec_host () -> void (return))
(def mock_cublas_fs_batch_meta () -> void (return))
(def mock_cublas_fs_exec_batch_idx () -> void (return))
(def mock_cublas_fs_set_stream () -> i32 (return 7))
(def mock_cublas_fs_set_math_mode () -> i32 (return 7))

;; ---- ZERO_ONCE ----

;; cuMemAlloc_v2 that hands out made-up 256-byte-aligned addresses with a gap after each block.
(def c6a_zo_mem_alloc ((out i64) (bytes i64)) -> i32
  (static-set! g_c6a_zo_allocs (+ (static-get g_c6a_zo_allocs) 1))
  (call-leaf put64 out (static-get g_c6a_zo_next_ptr))
  (static-set! g_c6a_zo_next_ptr (+ (static-get g_c6a_zo_next_ptr) (+ (bit-and (+ bytes 255) -256) 256)))
  (return 0))
;; cuMemFree_v2 and cuMemsetD8Async.
(def c6a_zo_mem_free ((p i64)) -> i32
  (if (!= p 0) (static-set! g_c6a_zo_frees (+ (static-get g_c6a_zo_frees) 1)))
  (return 0))
(def c6a_zo_memset_d8 () -> i32
  (static-set! g_c6a_zo_memsets (+ (static-get g_c6a_zo_memsets) 1))
  (return 0))

;; ---- Sessions ----

;; cuGraphGetNodes of a graph with two nodes: 999 is CUDA_ERROR_UNKNOWN.
(def c6a_cgp_get_nodes ((graph i64) (nodes i64) (n i64)) -> i32
  (if (= n 0) (return 999))
  (if (!= nodes 0)
    (progn
      (if (and (>= (call-leaf get64 n) 0) (< (call-leaf get64 n) 2)) (return 999))
      (call-leaf put64 nodes 0x1001)
      (call-leaf put64 (+ nodes 8) 0x1002)))
  (call-leaf put64 n 2)
  (return 0))
;; cuGraphNodeGetType: every node is empty (5).
(def c6a_cgp_node_type ((node i64) (type i64)) -> i32
  (if (= type 0) (return 999))
  (call-leaf put32 type 5)
  (return 0))

;; cuLaunchKernel of the batch copy: records the entry count and the parameter struct of the first four launches.
(def c6a_bcopy_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (params i64)) -> i32
  (if (or (= params 0) (= (call-leaf get64 params) 0) (= (call-leaf get64 (+ params 8)) 0))
    (progn
      (static-set! g_c6a_bcopy_bad_params (+ (static-get g_c6a_bcopy_bad_params) 1))
      (return 999)))
  (let ((i i64 (static-get g_c6a_bcopy_launches)) (n i64 (static-get g_c6a_bcopy_bytes)))
    (if (< i 4)
      (let ((rec i64 (+ (static-get g_c6a_bcopy_rec) (* i (+ n 8)))))
        (call-leaf put64 rec (call-leaf get32 (call-leaf get64 (+ params 8))))
        (call-leaf c-memcpy (+ rec 8) (call-leaf get64 params) n)))
    (static-set! g_c6a_bcopy_launches (+ i 1)))
  (return 0))

;; Overwrites 4 KiB of the C stack with a pattern that starts at fill, so a parameter struct left partly unset shows it.
(def c6a_dirty_stack ((fill i64)) -> i64
  (local-buf junk 4096)
  (let ((i i64 0))
    (while (< i 4096)
      (mmio-put-u8! junk i (bit-and (bit-xor fill i) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Destructor of the WGMMA state.
(def c6a_ab_wgmma_free_cb ((st i64) (ctx i64)) -> void
  (static-set! g_c6a_ab_wgmma_freed (+ (static-get g_c6a_ab_wgmma_freed) 1))
  (call-leaf c-free ctx))

;; Thread body on a small stack. The block at p holds the session and three rows of five words from offset 8: command, its
;; length, the result, the reply length, and the reply buffer of 512 bytes.
(def c6a_ss_worker ((p i64)) -> i64
  (let ((i i64 0))
    (while (< i 3)
      (let ((row i64 (+ (+ p 8) (* i 40))))
        (call-leaf put64 (+ row 16)
          (call-leaf ffi-rpc (call-leaf get64 p) (call-leaf get64 row) (call-leaf get64 (+ row 8)) (call-leaf get64 (+ row 32)) 511
            (+ row 24))))
      (set! i (+ i 1)))
    (return 0)))

;; Thread body: holds the mutex at mu while g_c6a_hold_state is 1.
(def c6a_hold_worker ((mu i64)) -> i64
  (call-leaf c-lock mu)
  (static-atomic-store! g_c6a_hold_state 1)
  (while (!= (static-atomic-load g_c6a_hold_state) 2) (call-leaf c-usleep 1000))
  (call-leaf c-unlock mu)
  (return 0))
;; Sets the holder's state, and waits for one.
(def c6a_hold_set ((v i64)) -> i64 (static-atomic-store! g_c6a_hold_state v) (return 0))
(def c6a_hold_await ((v i64)) -> i64
  (while (!= (static-atomic-load g_c6a_hold_state) v) (call-leaf c-usleep 1000))
  (return 0))

;; Thread body: after 15 ms marks the checkpoint writer idle. The block at p holds the addresses of the mutex, of the bool
;; writer_busy and of the condition variable, and a word that it sets to 1 under the mutex.
(def c6a_idle_worker ((p i64)) -> i64
  (call-leaf c-usleep 15000)
  (call-leaf c-lock (call-leaf get64 p))
  (call-leaf put8 (call-leaf get64 (+ p 8)) 0)
  (call-leaf put64 (+ p 24) 1)
  (call-leaf c-broadcast (call-leaf get64 (+ p 16)))
  (call-leaf c-unlock (call-leaf get64 p))
  (return 0))
