;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_recsys.als -- Part 3 of the C7B leaf oracle: the standalone RecSys program's
;;; label synthesis, option checks, library and matrix plans, run validation, path comparison and JSON report.

(extern-leaf c_fegetround "fegetround" () -> i64)
(extern-leaf c_fesetround "fesetround" ((mode i64)) -> i64)
(extern-leaf synthetic "rs_as_synthetic" ((out i64) (n i64) (plan i64) (pn i64)) -> i64)
(extern-leaf valid_steps "rs_valid_steps" ((steps i64) (warmup i64)) -> i64)
(extern-leaf preflight "rs_preflight" ((rc i64) (a i64) (b i64)) -> i64)
(extern-leaf set_option "rs_option" ((cfg i64) (mask i64) (id i64) (txt i64) (n i64) (word i64)) -> i64)
(extern-leaf run_validate "c7b_rs_run_validate" ((graph i64) (gpus i64) (steps i64) (warmup i64) (endian i64)) -> i64)
(extern-leaf same_path "c7b_rs_same_path" ((eq i64) (stat i64) (d0 i64) (i0 i64) (d1 i64) (i1 i64)) -> i64)
(extern-leaf format_json "c7b_rs_report_format_json"
  ((nums i64) (nn i64) (fp8 i64) (world i64) (out i64) (n i64)) -> i64)
(extern-leaf load_plan "c7b_rs_api_load_plan" ((kind i64) (graph i64) (train i64) (gpus i64) (syms i64) (out i64) (n i64)) -> i64)
(extern-leaf layout_plan "c7b_rs_gemm_layout_plan" ((m i64) (n i64) (k i64) (flags i64) (out i64) (on i64)) -> i64)
(extern-leaf select_heuristic "c7b_rs_gemm_select_heuristic" ((hs i64) (hn i64) (count i64) (max i64)) -> i64)

(def- word ((p i64) (i i64)) -> i64 (return (call-leaf ld64 (+ p (* i 8)))))
(def- set_word ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf st64 (+ p (* i 8)) v)))
(def- round_to ((mode i64)) -> i64 (return (call-leaf c_int (call-leaf c_fesetround mode))))

;; ---- Labels ----

(const-table label_plan (array u64 10) (1 1 4294967295 1 8 63 128 2016 3040 3136))
;; Bit-exact labels whatever the rounding mode, and no output for a bad plan.
(def- labels () -> i64
  (let ((p i64 (call-leaf alloc 80)) (a i64 (call-leaf alloc 3232)) (b i64 (call-leaf alloc 3232)) (i i64 0) (was i64 0)
        (mode i64 (call-leaf c_int (call-leaf c_fegetround))) (down i64 0))
    (while (< i 10) (call-leaf set_word p i (table-ref label_plan i)) (set! i (+ i 1)))
    (if (or (!= (call-leaf round_to 0) 0) (!= (call-leaf synthetic a 3232 p 80) 1)) (call-leaf die (bytes "nearest")))
    (set! down (call-leaf round_to 0x400)) ; FE_DOWNWARD of x86-64, then of AArch64, whose libc refuses the first
    (if (!= down 0) (set! down (call-leaf round_to 0x800000)))
    (if (or (!= down 0) (= (call-leaf c_int (call-leaf c_fegetround)) 0) (!= (call-leaf synthetic b 3232 p 80) 1))
      (call-leaf die (bytes "downward")))
    (if (or (!= (call-leaf round_to mode) 0) (= (call-leaf same a b 3232) 0))
      (call-leaf die (bytes "bit-exact labels")))
    (set! i 4)
    (while (< i 10)
      (set! was (call-leaf word p i))
      (call-leaf set_word p i (cond ((= i 5) 0) ((< i 7) -1) (else 3232)))
      (if (or (!= (call-leaf synthetic a 3232 p 80) 0) (= (call-leaf same a b 3232) 0))
        (call-leaf die (bytes "reject before writing")))
      (call-leaf set_word p i was)
      (set! i (+ i 1)))
    (call-leaf refused_arguments a b)
    (call-leaf c_free p) (call-leaf c_free a)
    (return (call-leaf c_free b))))
;; Full-width arguments. a and b are equal blocks of 3232 bytes, and a must stay as it is.
(def- refused_arguments ((a i64) (b i64)) -> i64
  (let ((min i64 -9223372036854775808) (max i64 9223372036854775807) (x i64 (call-leaf cstr (bytes "x")))
        (out i64 (call-leaf alloc 3232)))
    (if (!= (call-leaf run_validate min 2 1 0 (+ min 1)) 2) (call-leaf die (bytes "full-width flags")))
    (if (!= (call-leaf same_path min 0 0 0 1 1) 1) (call-leaf die (bytes "full-width equality")))
    (if (or (!= (call-leaf valid_steps 0 0) 0) (!= (call-leaf valid_steps -1 0) 0) (!= (call-leaf valid_steps 1 -1) 0)
            (!= (call-leaf valid_steps 1073741824 0) 0) (!= (call-leaf valid_steps 1 1152921504606846975) 0)
            (= (call-leaf valid_steps 1 4294967294) 0))
      (call-leaf die (bytes "counter bounds")))
    (if (or (!= (call-leaf set_option a -2 0 x 1 1) -1) (= (call-leaf same a b 3232) 0))
      (call-leaf die (bytes "bad option mask")))
    (if (!= (call-leaf preflight max 1 1) 4) (call-leaf die (bytes "bad validation")))
    (if (!= (call-leaf format_json a 608 0 max out 3232) -1) (call-leaf die (bytes "bad world")))
    (if (!= (call-leaf format_json a 608 0 1 out min) -1) (call-leaf die (bytes "bad capacity")))
    (call-leaf c_free x)
    (return (call-leaf c_free out))))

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

;; ---- Run validation and paths ----

;; The order of the C checks: byte order, then counters, then graph capture on more than one GPU.
(def- ref_run_validate ((graph i64) (gpus i64) (steps i64) (warmup i64) (endian i64)) -> i64
  (if (!= (bit-and endian 255) 1) (return 1))
  (if (or (<= steps 0) (< warmup 0) (> steps 4294967295) (> warmup 4294967295)) (return 3))
  (if (and (!= graph 0) (> gpus 1)) (return 2))
  (return 0))
(def- run_checks () -> i64
  (let ((it i64 0) (g i64 0) (n i64 0) (st i64 0) (wu i64 0) (en i64 0))
    (if (!= (call-leaf run_validate 1 2 0 0 1) 3) (call-leaf die (bytes "prec steps before graph")))
    (if (!= (call-leaf run_validate 1 2 0 0 0) 1) (call-leaf die (bytes "prec endian first")))
    (if (!= (call-leaf run_validate 1 2 -1 0 1) 3) (call-leaf die (bytes "full-width counter")))
    (while (< it 512)
      (set! g (call-leaf pick 2 0)) (set! n (call-leaf pick 8 0)) (set! st (call-leaf pick 10 -2))
      (set! wu (call-leaf pick 10 -2))
      (set! en (call-leaf pick 3 0))
      (if (!= (call-leaf run_validate g n st wu en) (call-leaf ref_run_validate g n st wu en))
        (call-leaf die (bytes "runval fuzz")))
      (set! it (+ it 1)))
    (if (!= (call-leaf same_path 0 1 7 -1 7 9223372036854775807) 0) (call-leaf die (bytes "full-width inode")))
    (if (!= (call-leaf same_path 1 0 0 0 0 0) 1) (call-leaf die (bytes "same path eq shortcut")))
    (if (!= (call-leaf same_path 0 0 42 99 42 99) 0) (call-leaf die (bytes "diff path stat fail")))
    (if (!= (call-leaf same_path 0 1 42 99 42 99) 1) (call-leaf die (bytes "same ino")))
    (if (!= (call-leaf same_path 0 1 42 99 42 100) 0) (call-leaf die (bytes "diff ino")))
    (if (!= (call-leaf same_path 0 1 42 99 43 99) 0) (call-leaf die (bytes "diff dev")))
    (return 0)))

;; ---- JSON report ----

(def- times_pow10 ((bits i64) (k i64)) -> f64
  (let ((x f64 (bits->f64 bits)))
    (while (> k 0) (set! x (f64* x 10.0)) (set! k (- k 1)))
    (while (< k 0) (set! x (f64/ x 10.0)) (set! k (+ k 1)))
    (return x)))
(def- nearest ((x f64)) -> i64 (return (f64->i64 (f64+ x 0.5))))
;; Append the digits of m, which has nine, with the point after the first `whole` of them, without zeros at the end.
(def- digits ((m i64) (whole i64)) -> i64
  (let ((p i64 100000000) (i i64 0) (rest i64 m))
    (if (<= whole 0) (progn (call-leaf t_byte 48) (call-leaf t_byte 46)))
    (while (< whole 0) (call-leaf t_byte 48) (set! whole (+ whole 1)))
    (while (and (> p 0) (or (< i whole) (!= rest 0)))
      (if (and (= i whole) (> i 0)) (call-leaf t_byte 46))
      (call-leaf t_byte (+ 48 (udiv rest p)))
      (set! rest (urem rest p))
      (set! p (udiv p 10))
      (set! i (+ i 1)))
    (return 0)))
;; Append a finite f64 of magnitude 0 or 0.001 to 99999 as %.9g does. The last digit may differ from the C library, which
;; doesn't matter: the leaf copies this text, and the expected document contains the same text.
(def- t_g9 ((bits i64)) -> i64
  (let ((abs i64 (bit-and bits 0x7fffffffffffffff)) (e i64 4) (m i64 0))
    (if (= abs 0) (return (call-leaf t_byte 48)))
    (if (< bits 0) (call-leaf t_byte 45))
    (while (and (> e -4) (< (call-leaf nearest (call-leaf times_pow10 abs (- 8 e))) 100000000)) (set! e (- e 1)))
    (set! m (call-leaf nearest (call-leaf times_pow10 abs (- 8 e))))
    (return (call-leaf digits m (+ e 1)))))

(def- t_value ((bits i64)) -> i64
  (return (if (= (call-leaf finite bits) 1) (call-leaf t_g9 bits) (call-leaf t_s (bytes "null")))))
(def- stat_key ((i i64)) -> i64
  (return (cond
    ((= i 0) (call-leaf t_s (bytes "  \"compile_startup_ms\": ")))
    ((= i 1) (call-leaf t_s (bytes "  \"steady_step_ms\": ")))
    ((= i 2) (call-leaf t_s (bytes "  \"p50_ms\": "))) ((= i 3) (call-leaf t_s (bytes "  \"p95_ms\": ")))
    ((= i 4) (call-leaf t_s (bytes "  \"qps_global\": "))) ((= i 5) (call-leaf t_s (bytes "  \"peak_hbm_gb\": ")))
    (else (call-leaf t_s (bytes "  \"cpu_util_cores\": "))))))
(def- task_key ((i i64)) -> i64
  (return (cond
    ((= i 0) (call-leaf t_s (bytes "  \"per_task_loss\": ["))) ((= i 1) (call-leaf t_s (bytes "  \"per_task_ne\": [")))
    ((= i 2) (call-leaf t_s (bytes "  \"per_task_cal\": ["))) (else (call-leaf t_s (bytes "  \"per_task_ctr\": ["))))))
;; The document that the C code printed for the 19 values at `all`.
(def- ref_json ((all i64) (fp8 i64) (world i64)) -> i64
  (let ((i i64 0) (j i64 0))
    (call-leaf t_s (bytes "{\n"))
    (while (< i 7)
      (call-leaf stat_key i) (call-leaf t_value (call-leaf word all i)) (call-leaf t_s (bytes ",\n"))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 4)
      (call-leaf task_key i)
      (set! j 0)
      (while (< j 3)
        (if (> j 0) (call-leaf t_s (bytes ", ")))
        (call-leaf t_value (call-leaf word all (+ 7 (+ (* j 4) i))))
        (set! j (+ j 1)))
      (call-leaf t_s (bytes "],\n"))
      (set! i (+ i 1)))
    (call-leaf t_s (bytes "  \"fp8_active\": "))
    (if (= fp8 1) (call-leaf t_s (bytes "true")) (call-leaf t_s (bytes "false")))
    (call-leaf t_s (bytes ",\n  \"world_size\": ")) (call-leaf t_u world) (call-leaf t_s (bytes "\n}\n"))
    (return 0)))

(def- random_value () -> i64
  (let ((r i64 (call-leaf rnd)) (k i64 0))
    (set! k (urem r 7))
    (if (= k 0) (return 0x7FF8000000000000))
    (if (= k 1) (return (if (!= (bit-and r 8) 0) 0x7FF0000000000000 0xFFF0000000000000)))
    (return (f64->bits (f64/ (i64->f64 (- (urem r 1000000) 500000)) 137.0)))))
(def- json_case ((it i64)) -> i64
  (let ((all i64 (call-leaf alloc 152)) (nums i64 (call-leaf zalloc 608)) (got i64 (call-leaf alloc 1536)) (i i64 0)
        (v i64 0)
        (txt i64 0) (fp8 i64 0) (world i64 0) (want i64 0) (n i64 0))
    (while (< i 19)
      (set! v (call-leaf random_value))
      (call-leaf set_word all i v)
      (if (= (call-leaf finite v) 1)
        (progn
          (call-leaf t_reset) (call-leaf t_g9 v) (set! txt (call-leaf t_dup))
          (call-leaf c_memcpy (+ nums (* i 32)) txt (+ (call-leaf c_strlen txt) 1))
          (call-leaf c_free txt)))
      (set! i (+ i 1)))
    (set! fp8 (call-leaf pick 2 0))
    (set! world (cond ((= it 0) 0) ((= it 1) 4294967295) (else (call-leaf pick 1024 0))))
    (set! n (call-leaf format_json nums 608 fp8 world got 1536))
    (call-leaf t_reset) (call-leaf ref_json all fp8 world) (set! want (call-leaf t_dup))
    (if (or (!= n (call-leaf c_strlen want)) (!= (call-leaf c_int (call-leaf c_strcmp got want)) 0))
      (call-leaf die (bytes "json oracle parity")))
    (call-leaf c_free all) (call-leaf c_free nums) (call-leaf c_free got)
    (return (call-leaf c_free want))))
(def- json_checks () -> i64
  (let ((it i64 0) (bad i64 (call-leaf zalloc 608)) (out i64 (call-leaf alloc 1536))
        (inject i64 (call-leaf cstr (bytes "1,\"x\":2"))))
    (while (< it 128) (call-leaf json_case it) (set! it (+ it 1)))
    (call-leaf c_memcpy bad inject 8)
    (if (!= (call-leaf format_json bad 608 0 1 out 1536) -1) (call-leaf die (bytes "json inject")))
    (call-leaf c_memset bad 57 32)
    (if (!= (call-leaf format_json bad 608 0 1 out 1536) -1) (call-leaf die (bytes "json unterm")))
    (call-leaf c_free bad) (call-leaf c_free out)
    (return (call-leaf c_free inject))))

;; The program. The linker names it main. An argument says that it runs under Memcheck.
(def c7b_parity_main ((argc i64)) -> i64
  (call-leaf gset (offsetof G fill) (if (= (call-leaf c_int argc) 1) 1 0))
  (call-leaf gset (offsetof G g_rng) 0xC7B202612230001)
  (call-leaf test_interact)
  (call-leaf test_report_pack)
  (call-leaf labels) (call-leaf load_plans) (call-leaf layouts) (call-leaf heuristics) (call-leaf run_checks)
  (call-leaf json_checks)
  (call-leaf t_reset) (call-leaf t_s (bytes "C7B_PARITY_FUZZ_OK\n")) (call-leaf t_out 1)
  (return 0))
