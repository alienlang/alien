;;; Hooks of the VLM Gate Z preload library. While armed they count calls of 8 allocation functions:
;;;   [0] cudaMalloc       [1] cudaMallocAsync   [2] cudaMallocManaged
;;;   [3] cudaHostAlloc    [4] cudaMallocHost
;;;   [5] cuMemAlloc_v2    [6] cuMemCreate       [7] cuMemMap
;;; build_gate_z.aln adds the thunks: every exported function enters here through one.

(extern-leaf c_dlsym "dlsym" ((handle i64) (name i64)) -> i64)
;; Calls fn with six argument words. The words that a shorter function doesn't expect are harmless.
(extern-leaf vlm_call ((fn i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
;; Address of the name of hook i.
(extern-leaf vlm_name ((i i64)) -> i64)

(static-u32 vlm_armed 0 :atomic)
(static-buf vlm_counts 64 :align 64)
(static-buf vlm_real 64 :align 64)

;; Hook i. Finds the next library's function, counts the call and forwards it. Without a next library it returns 3,
;; CUDA's status for a missing initialization, and counts nothing.
(def vlm_hook ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (ra i64) (i i64)) -> i64
  (let ((fn i64 (atomic-load-u64 vlm_real (* i 8) :acquire)))
    (if (= fn 0)
      (progn
        (set! fn (call-leaf c_dlsym -1 (call-leaf vlm_name i)))        ;; -1 is RTLD_NEXT
        (if (= fn 0) (return 3))
        (atomic-store-u64! vlm_real (* i 8) fn :release)))
    (if (!= (static-atomic-load vlm_armed) 0) (atomic-xadd-u64! vlm_counts (* i 8) 1))
    (return (call-leaf vlm_call fn a0 a1 a2 a3 a4 a5))))

;; Arming clears the counts.
(def vlm_s_arm ((on i32)) -> void
  (let ((i i64 0))
    (if (!= on 0)
      (while (< i 8)
        (atomic-store-u64! vlm_counts (* i 8) 0)
        (set! i (+ i 1)))))
  (static-atomic-store! vlm_armed (bit-and on 0xffffffff)))

(def- count ((i i64)) -> i64 (return (atomic-load-u64 vlm_counts (* i 8))))

;; Writes the 8 counts to out, unless it is null.
(def vlm_s_hook_counts ((out (ptr u64 mut))) -> void
  (let ((i i64 0))
    (if (not (ptr-null? out))
      (while (< i 8)
        (ptr-put-u64! out i (call-leaf count i))
        (set! i (+ i 1))))))

;; Total of all counts. Each pointer that isn't null gets a part: device memory, pinned host memory, driver calls.
(def vlm_s_counts ((dev (ptr u64 mut)) (pin (ptr u64 mut)) (drv (ptr u64 mut))) -> u64
  (let ((a i64 (+ (call-leaf count 0) (+ (call-leaf count 1) (call-leaf count 2))))
        (b i64 (+ (call-leaf count 3) (call-leaf count 4)))
        (c i64 (+ (call-leaf count 5) (+ (call-leaf count 6) (call-leaf count 7)))))
    (if (not (ptr-null? dev)) (ptr-put-u64! dev 0 a))
    (if (not (ptr-null? pin)) (ptr-put-u64! pin 0 b))
    (if (not (ptr-null? drv)) (ptr-put-u64! drv 0 c))
    (return (+ a (+ b c)))))
