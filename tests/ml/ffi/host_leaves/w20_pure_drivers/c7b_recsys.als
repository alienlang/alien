;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_recsys.als -- Part 3 of the C7B leaf oracle: library binding plans,
;;; matrix layouts and heuristics of the remaining rt_c7b_recsys_e2e_leaves.aln.
;;; The math leaves that used to sit beside them are deleted; their policies live in
;;; ext/ml/rt_aln/engines/engine_recsys_e2e*.aln, pinned by engine_recsys_e2e_test.aln.

(extern-leaf load_plan "c7b_rs_api_load_plan" ((kind i64) (graph i64) (train i64) (gpus i64) (syms i64) (out i64) (n i64)) -> i64)
(extern-leaf layout_plan "c7b_rs_gemm_layout_plan" ((m i64) (n i64) (k i64) (flags i64) (out i64) (on i64)) -> i64)
(extern-leaf select_heuristic "c7b_rs_gemm_select_heuristic" ((hs i64) (hn i64) (count i64) (max i64)) -> i64)

(def- word ((p i64) (i i64)) -> i64 (return (call-leaf ld64 (+ p (* i 8)))))

;; ---- Library binding plans ----

(def- plan_is ((p i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (return (if (and (= (call-leaf word p 0) a) (= (call-leaf word p 1) b) (= (call-leaf word p 2) c)
                   (= (call-leaf word p 3) d)) 1 0)))
(def- plan_case ((graph i64) (train i64) (gpus i64)) -> i64
  (let ((p i64 (call-leaf alloc 32)) (q i64 (call-leaf alloc 32)) (cuda i64 (if (= graph 1) 33 27)) (rc i64 0))
    (if (!= (call-leaf load_plan 0 graph train gpus 51 p 32) cuda) (call-leaf die (bytes "CUDA bindings")))
    (if (= (call-leaf plan_is p 0 cuda 0 1) 0) (call-leaf die (bytes "CUDA range")))
    (if (!= (call-leaf load_plan 1 graph train gpus 51 q 32) 12) (call-leaf die (bytes "Lt bindings")))
    (if (= (call-leaf plan_is q 33 12 1 3) 0) (call-leaf die (bytes "Lt range")))
    (set! rc (call-leaf load_plan 2 graph train gpus 51 q 32))
    (if (and (> gpus 1) (= train 1))
      (if (or (!= rc 6) (= (call-leaf plan_is q 45 6 4 1) 0)) (call-leaf die (bytes "NCCL range")))
      (if (or (!= rc 0) (= (call-leaf plan_is q 33 12 1 3) 0)) (call-leaf die (bytes "NCCL omitted"))))
    (call-leaf c_free p)
    (return (call-leaf c_free q))))
(def- load_plans () -> i64
  (let ((gpus i64 0) (p i64 (call-leaf alloc 32)))
    (while (<= gpus 32)
      (call-leaf plan_case 0 0 gpus) (call-leaf plan_case 0 1 gpus) (call-leaf plan_case 1 0 gpus)
      (call-leaf plan_case 1 1 gpus)
      (set! gpus (+ gpus 1)))
    (if (!= (call-leaf load_plan 3 0 1 2 51 p 32) -1) (call-leaf die (bytes "bad kind")))
    (if (!= (call-leaf load_plan 0 0 1 2 50 p 32) -1) (call-leaf die (bytes "bad table")))
    (if (!= (call-leaf load_plan 0 0 1 2 51 p 31) -1) (call-leaf die (bytes "short plan")))
    (if (!= (call-leaf load_plan 2 0 0 1 51 0 32) -1) (call-leaf die (bytes "null plan")))
    (return (call-leaf c_free p))))

;; ---- Matrix layouts and heuristics ----

(def- layouts () -> i64
  (let ((it i64 0) (m i64 0) (n i64 0) (k i64 0) (fl i64 0) (p i64 0) (ok i64 0) (ta i64 0) (tb i64 0))
    (while (< it 512)
      (set! m (call-leaf pick 1024 0)) (set! n (call-leaf pick 1024 0)) (set! k (call-leaf pick 1024 0))
      (set! fl (call-leaf pick 6 -1))
      (set! ok (if (and (> m 0) (> n 0) (> k 0) (>= fl 0) (<= fl 3)) 1 0))
      (set! p (call-leaf alloc 64))
      (if (!= (call-leaf layout_plan m n k fl p 64) ok) (call-leaf die (bytes "gemm fuzz")))
      (set! ta (bit-and fl 1)) (set! tb (bit-and (shr fl 1) 1))
      (if (= ok 1)
        (if (or (= (call-leaf plan_is p ta tb (if (= ta 1) k m) (if (= ta 1) m k)) 0)
                (= (call-leaf plan_is (+ p 32) (if (= tb 1) n k) (if (= tb 1) k n) m n) 0))
          (call-leaf die (bytes "gemm fields"))))
      (call-leaf c_free p)
      (set! it (+ it 1)))
    (set! p (call-leaf alloc 64))
    (if (!= (call-leaf layout_plan 4294967296 1 1 0 p 64) 0) (call-leaf die (bytes "gemm u32+1")))
    (return (call-leaf c_free p))))

;; A cublasLtMatmulHeuristicResult_t: the algorithm, its workspace bytes, its state (0 is usable), then more.
(struct-layout Heuristic (algo (array u64 8)) (workspace u64) (state i32) (waves u32) (reserved (array u32 4)))
(def- heuristics () -> i64
  (let ((it i64 0) (i i64 0) (hs i64 0) (h i64 0) (n i64 0) (want i64 0) (space i64 0) (state i64 0))
    (while (< it 512)
      (set! hs (call-leaf zalloc (* 8 (sizeof Heuristic))))
      (set! n (call-leaf pick 10 0))
      (set! want -1) (set! i 0)
      (while (< i 8)
        (set! h (+ hs (* i (sizeof Heuristic))))
        (set! state (call-leaf pick 3 0))
        (set! space (if (= (call-leaf pick 4 0) 0) 0x8000000000000000 (call-leaf pick 8388608 0)))
        (call-leaf st32 (+ h (offsetof Heuristic state)) state)
        (call-leaf st64 (+ h (offsetof Heuristic workspace)) space)
        (if (and (= want -1) (<= n 8) (< i n) (= state 0) (u<= space 4194304)) (set! want i))
        (set! i (+ i 1)))
      (if (!= (call-leaf select_heuristic hs (* 8 (sizeof Heuristic)) n 4194304) want)
        (call-leaf die (bytes "heur fuzz")))
      (call-leaf c_free hs)
      (set! it (+ it 1)))
    (return 0)))
;; The program. The linker names it main. An argument says that it runs under Memcheck.
(def c7b_parity_main ((argc i64)) -> i64
  (call-leaf gset (offsetof G fill) (if (= (call-leaf c_int argc) 1) 1 0))
  (call-leaf gset (offsetof G g_rng) 0xC7B202612230001)
  (call-leaf test_interact)
  (call-leaf test_report_pack)
  (call-leaf load_plans) (call-leaf layouts) (call-leaf heuristics)
  (call-leaf t_reset) (call-leaf t_s (bytes "C7B_PARITY_FUZZ_OK\n")) (call-leaf t_out 1)
  (return 0))
