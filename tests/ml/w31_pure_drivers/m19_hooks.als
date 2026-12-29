;;; tests/ml/w31_pure_drivers/m19_hooks.als
;;; State words and fake driver calls of the m19 whitebox suite. Each call only records or injects a value, so none needs the Alien
;;; runtime; the two spies that also forward to the function they replaced are in m19_fixtures.aln. The suite reads and writes every
;;; word through the bridge table, by the name and width it has here; expected values and verdicts live only there. A C caller may
;;; pass more arguments than a leaf declares, which every supported C ABI lets a callee ignore.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir --allow-extern-leaf memset:3.

(extern-leaf c-memset "memset" ((d i64) (v i64) (n i64)) -> i64)

;; Kernel launches: the result to return and the count.
(static-u32 g_w32b_launch_rc 0 :export)
(static-u32 g_w32b_launches 0 :export)
;; cuPointerGetAttribute: the allocation it reports and the count of calls.
(static-i64 g_w32b_range_base 0 :export)
(static-i64 g_w32b_range_size 0 :export)
(static-i64 g_w32b_attr_calls 0 :export)
;; cuMemcpyDtoDAsync_v2 spy: the replaced function, the count of calls, and the first 64 destinations.
(static-i64 g_w32b_dtod_orig 0 :export)
(static-i64 g_w32b_dtod_calls 0 :export)
(static-buf g_w32b_dtod_dsts 512 :align 8 :export)
;; cuLaunchKernel spy: the replaced function, the count of calls, and the f32 at the watched address when the last one began.
(static-i64 g_w32b_lk_orig 0 :export)
(static-i64 g_w32b_lk_calls 0 :export)
(static-i64 g_w32b_lk_watch 0 :export)
(static-u32 g_w32b_lk_seen 0 :export)
;; Fake CUDA graph: its nodes as rows of 32 bytes (kind and flags as i32, then three u64 operands), and four words that hold the
;; two kernel parameters after the addresses of both.
(static-i64 g_w32b_nodes 0 :export)
(static-i64 g_w32b_node_count 0 :export)
(static-i64 g_w32b_params 0 :export)
;; Calls that read a node's type, copy and memset parameters, and that write kernel, copy and memset parameters.
(static-i64 g_w32b_type_reads 0 :export)
(static-i64 g_w32b_copy_reads 0 :export)
(static-i64 g_w32b_memset_reads 0 :export)
(static-i64 g_w32b_kernel_writes 0 :export)
(static-i64 g_w32b_copy_writes 0 :export)
(static-i64 g_w32b_memset_writes 0 :export)
;; Node of the last kernel write, and its first parameter.
(static-i64 g_w32b_written_node 0 :export)
(static-i64 g_w32b_written_word 0 :export)

;; Typed views of an address handed over by C.
(def- p64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- p32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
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

;; ---- Hopper forward pass ----

;; Tensor-map encoder that writes an all-zero 128-byte descriptor.
(def w32b_tmap_encode ((map i64)) -> i32 (call-leaf c-memset map 0 128) (return 0))
;; cuLaunchKernel that counts and returns the injected result.
(def w32b_launch () -> i32
  (static-set! g_w32b_launches (+ (static-get g_w32b_launches) 1))
  (return (static-get g_w32b_launch_rc)))
;; cuStreamIsCapturing that fails with CUDA_ERROR_ILLEGAL_ADDRESS.
(def w32b_capture_query_fails () -> i32 (return 700))

;; ---- Pointer attributes ----

;; cuPointerGetAttribute: device memory (2) on device 0 inside the reported allocation. 999 is CUDA_ERROR_UNKNOWN.
(def w32b_ptr_attr ((out i64) (attr i32)) -> i32
  (static-set! g_w32b_attr_calls (+ (static-get g_w32b_attr_calls) 1))
  (if (= out 0) (return 999))
  (if (= attr 2) (progn (call-leaf put32 out 2) (return 0)))
  (if (= attr 9) (progn (call-leaf put32 out 0) (return 0)))
  (if (= attr 11) (progn (call-leaf put64 out (static-get g_w32b_range_base)) (return 0)))
  (if (= attr 12) (progn (call-leaf put64 out (static-get g_w32b_range_size)) (return 0)))
  (return 999))

;; ---- CUDA graph with node handles 0x8000, 0x8001, ... ----

;; Row of node handle nd, or 0 when it names no node.
(def- node-row ((nd i64)) -> i64
  (let ((i i64 (- nd 0x8000)))
    (if (or (< i 0) (>= i (static-get g_w32b_node_count))) (return 0))
    (return (+ (static-get g_w32b_nodes) (* i 32)))))

;; cuGraphGetNodes.
(def w32b_get_nodes ((graph i64) (nodes i64) (n i64)) -> i32
  (let ((count i64 (static-get g_w32b_node_count)) (i i64 0))
    (if (!= nodes 0)
      (progn
        (if (and (>= (call-leaf get64 n) 0) (< (call-leaf get64 n) count)) (return 999))
        (while (< i count)
          (call-leaf put64 (+ nodes (* i 8)) (+ 0x8000 i))
          (set! i (+ i 1)))))
    (call-leaf put64 n count)
    (return 0)))
;; cuGraphNodeGetType: the row's kind, or a kernel (0).
(def w32b_node_type ((nd i64) (type i64)) -> i32
  (static-set! g_w32b_type_reads (+ (static-get g_w32b_type_reads) 1))
  (let ((row i64 (call-leaf node-row nd)))
    (call-leaf put32 type (if (= row 0) 0 (call-leaf get32 row))))
  (return 0))

;; cuGraphKernelNodeGetParams_v2: fails for flag 1; function 0x4002, which takes both operands, for flag 2, else 0x4001.
(def w32b_kernel_get ((nd i64) (kp i64)) -> i32
  (let ((row i64 (call-leaf node-row nd)) (params i64 (static-get g_w32b_params)))
    (if (= row 0) (return 999))
    (if (!= (bit-and (call-leaf get32 (+ row 4)) 1) 0) (return 999))
    (call-leaf put64 (+ params 16) (call-leaf get64 (+ row 8)))
    (call-leaf put64 (+ params 24) (call-leaf get64 (+ row 16)))
    (call-leaf c-memset kp 0 72)
    (call-leaf put64 kp (if (= (bit-and (call-leaf get32 (+ row 4)) 2) 0) 0x4001 0x4002))
    (call-leaf put64 (+ kp 40) params))
  (return 0))
;; cuFuncGetParamInfo: 8-byte parameters, two for 0x4002 and one for any other function.
(def w32b_param_info ((fn i64) (i i64) (off i64) (size i64)) -> i32
  (if (>= i (if (= fn 0x4002) 2 1)) (return 1))
  (call-leaf put64 off (* i 8))
  (call-leaf put64 size 8)
  (return 0))
;; cuGraphExecKernelNodeSetParams_v2.
(def w32b_kernel_set ((exec i64) (nd i64) (kp i64)) -> i32
  (static-set! g_w32b_kernel_writes (+ (static-get g_w32b_kernel_writes) 1))
  (static-set! g_w32b_written_node nd)
  (if (!= kp 0)
    (let ((argv i64 (call-leaf get64 (+ kp 40))))
      (if (!= argv 0)
        (if (!= (call-leaf get64 argv) 0) (static-set! g_w32b_written_word (call-leaf get64 (call-leaf get64 argv)))))))
  (return 0))

;; cuGraphMemcpyNodeGetParams: operand 3 bytes from device address operand 1 to operand 2.
(def w32b_copy_get ((nd i64) (m i64)) -> i32
  (static-set! g_w32b_copy_reads (+ (static-get g_w32b_copy_reads) 1))
  (call-leaf c-memset m 0 200)
  (call-leaf put32 (+ m 32) 2)
  (call-leaf put32 (+ m 120) 2)
  (let ((row i64 (call-leaf node-row nd)))
    (if (!= row 0)
      (progn
        (call-leaf put64 (+ m 48) (call-leaf get64 (+ row 8)))
        (call-leaf put64 (+ m 136) (call-leaf get64 (+ row 16)))
        (call-leaf put64 (+ m 176) (call-leaf get64 (+ row 24))))))
  (call-leaf put64 (+ m 184) 1)
  (call-leaf put64 (+ m 192) 1)
  (return 0))
;; cuGraphMemsetNodeGetParams: operand 2 bytes at operand 1.
(def w32b_memset_get ((nd i64) (m i64)) -> i32
  (static-set! g_w32b_memset_reads (+ (static-get g_w32b_memset_reads) 1))
  (call-leaf c-memset m 0 40)
  (let ((row i64 (call-leaf node-row nd)))
    (if (!= row 0)
      (progn
        (call-leaf put64 m (call-leaf get64 (+ row 8)))
        (call-leaf put64 (+ m 24) (call-leaf get64 (+ row 16))))))
  (call-leaf put32 (+ m 20) 1)
  (call-leaf put64 (+ m 32) 1)
  (return 0))
;; cuGraphExecMemcpyNodeSetParams and cuGraphExecMemsetNodeSetParams.
(def w32b_copy_set () -> i32
  (static-set! g_w32b_copy_writes (+ (static-get g_w32b_copy_writes) 1))
  (return 0))
(def w32b_memset_set () -> i32
  (static-set! g_w32b_memset_writes (+ (static-get g_w32b_memset_writes) 1))
  (return 0))
