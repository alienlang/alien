;;; bench/perf_guard/leaf_call_host.als -- Leaf C-ABI call-latency driver for tools/scripts/check_perf_guard.aln, in Typed
;;; Alien-S. Linked with bench/perf_guard/leaf_call.aln built -O2 --lib --strict-c-abi --strict-types --caps ffi.
;;;
;;;   leaf_call CALLS alien|c
;;;
;;; Initializes the Alien library and checks every target against its expected results, then makes CALLS calls of each: the
;;; two exports in "alien" mode, or two bare reference leaves with the same signatures and results in "c" mode. Prints
;;; "RESULT leaf mode=<m> calls=<n> add1_ps=<ps per call> mix_ps=<ps per call> verify=OK".
;;; Exit codes: 2 usage, a wrong result or a drifted reference leaf, 3 alien_lib_init failure.
;;;
;;; The guard subtracts the "c" run's instructions from the "alien" run's, so the loop, the call and library init cancel
;;; and the metric is the export overhead alone. That only holds while the reference leaves stay the shortest code for
;;; their results. This file is built by the compiler under test, so the driver compares their machine code with the pinned
;;; words below and refuses to run when it differs: a codegen regression can't slow both sides and cancel itself out.

(extern-leaf add1 "pg_add1" ((x i64)) -> i64)
(extern-leaf mix "pg_mix" ((a i64) (b i64)) -> i64)
(extern-leaf lib_init "pgh_lib_init" () -> i32)
(extern-leaf c_atol "atol" ((s i64)) -> i64)
(extern-leaf c_clock "clock_gettime" ((id i64) (ts (slice u8 mut) :borrowed)) -> i32)

;; Reference leaves: x + 1, and rotl(a + b, 13) times the 64-bit golden ratio.
(def pgh_ref_add1 ((x i64)) -> i64 (return (+ x 1)))
(def pgh_ref_mix ((a i64) (b i64)) -> i64
  (let ((x i64 (+ a b))) (return (* (bit-or (shl x 13) (shr x 51)) 0x9e3779b97f4a7c15))))
(static-data REFS (array u64 2) ((leaf-addr pgh_ref_add1) (leaf-addr pgh_ref_mix)) :ro)

;; Their machine code as little-endian words, zero-padded after the return.
;; x86-64: lea rax,[rdi+1]; ret, then lea rax,[rdi+rsi]; ror rax,51; movabs r11,K; imul rax,r11; ret.
(const-table PIN_X64 (array u64 4) (0xc301478d48 0x33c8c14837048d48 0x79b97f4a7c15bb49 0xc3c3af0f499e37))
;; AArch64: add x0,x0,#1; ret, then the constant in x16 interleaved with add x0,x0,x1; ror x1,x0,#51; mul x0,x1,x16; ret.
(const-table PIN_A64 (array u64 5)
  (0xd65f03c091000400 0xf2afe950d28f82b0 0xf2cf37308b010000 0xf2f3c6f093c0cc01 0xd65f03c09b107c20))

;; Typed view of a code address.
(def- as_code ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))

;; 1 when both reference leaves match the pins of one target. The last word of each x86-64 leaf holds 5 and 7 code bytes.
(def- pinned_x64 ((f (ptr u64)) (g (ptr u64))) -> i64
  (return (if (and (= (bit-and (ptr-load-u64 f 0) 0xffffffffff) (table-ref PIN_X64 0))
                   (= (ptr-load-u64 g 0) (table-ref PIN_X64 1))
                   (= (ptr-load-u64 g 1) (table-ref PIN_X64 2))
                   (= (bit-and (ptr-load-u64 g 2) 0xffffffffffffff) (table-ref PIN_X64 3))) 1 0)))
(def- pinned_a64 ((f (ptr u64)) (g (ptr u64))) -> i64
  (if (!= (ptr-load-u64 f 0) (table-ref PIN_A64 0)) (return 0))
  (let ((i i64 0))
    (while (< i 4)
      (if (!= (ptr-load-u64 g i) (table-ref PIN_A64 (+ i 1))) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; 1 when the reference leaves are the pinned code of either target.
(def- pinned () -> i64
  (let-mv ((f (ptr u64)) (y i64)) (call-leaf as_code (table-ref REFS 0))
    (let-mv ((g (ptr u64)) (z i64)) (call-leaf as_code (table-ref REFS 1))
      (return (bit-or (call-leaf pinned_x64 f g) (call-leaf pinned_a64 f g))))))

;; 1 when every target returns the values computed by hand: mix(1, 2) and mix(2^64 - 1, 7).
(def- verified () -> i64
  (return (if (and (= (call-leaf add1 41) 42) (= (call-leaf add1 -1) 0) (= (call-leaf pgh_ref_add1 41) 42)
                   (= (call-leaf mix 1 2) 0xcda58fbbee87e000) (= (call-leaf mix -1 7) 0x9b4b1f77dd0fc000)
                   (= (call-leaf pgh_ref_mix 1 2) 0xcda58fbbee87e000) (= (call-leaf pgh_ref_mix -1 7) 0x9b4b1f77dd0fc000)) 1 0)))

;; The timed loops: n chained calls each, returning the last result.
(def- add1_alien ((n i64)) -> i64
  (let ((i i64 0) (acc i64 0))
    (while (< i n) (set! acc (call-leaf add1 acc)) (set! i (+ i 1)))
    (return acc)))
(def- add1_ref ((n i64)) -> i64
  (let ((i i64 0) (acc i64 0))
    (while (< i n) (set! acc (call-leaf pgh_ref_add1 acc)) (set! i (+ i 1)))
    (return acc)))
(def- mix_alien ((n i64)) -> i64
  (let ((i i64 0) (acc i64 0))
    (while (< i n) (set! acc (call-leaf mix acc i)) (set! i (+ i 1)))
    (return acc)))
(def- mix_ref ((n i64)) -> i64
  (let ((i i64 0) (acc i64 0))
    (while (< i n) (set! acc (call-leaf pgh_ref_mix acc i)) (set! i (+ i 1)))
    (return acc)))

(static-buf ts 16)

;; CLOCK_MONOTONIC in nanoseconds, or 0 without one. Its id is 1 on Linux and 6 on Darwin, where 1 is not a clock.
(def- now_ns () -> i64
  (let ((err i64 (call-leaf c_clock 1 ts)))
    (if (!= err 0) (set! err (call-leaf c_clock 6 ts)))
    (return (if (= err 0) (+ (* (load-u64 ts 0) 1000000000) (load-u64 ts 8)) 0))))

;; 1 when the NUL-terminated string s is word.
(def- arg_is ((s (ptr u8)) (word (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len word))
      (if (!= (ptr-load-u8 s i) (at word i)) (return 0))
      (set! i (+ i 1)))
    (return (if (= (ptr-load-u8 s i) 0) 1 0))))
;; Typed view of a string address.
(def- as_text ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; Picoseconds per call, rounded down, and 0 for a run without calls.
(def- ps_per_call ((ns i64) (calls i64)) -> i64 (return (if (= calls 0) 0 (udiv (* ns 1000) calls))))

;; Times both targets of one mode and prints the RESULT line. Returns the exit code. The last mix result goes into the
;; buffer that write receives, past the printed text, so the compiler can't drop the reference loop as unused.
(def- report ((alien i64) (calls i64)) -> i64
  (let* ((t0 i64 (call-leaf now_ns)) (sum i64 (if (= alien 1) (call-leaf add1_alien calls) (call-leaf add1_ref calls)))
         (t1 i64 (call-leaf now_ns)) (hash i64 (if (= alien 1) (call-leaf mix_alien calls) (call-leaf mix_ref calls)))
         (t2 i64 (call-leaf now_ns))
         (a i64 (call-leaf put_text 0 (bytes "RESULT leaf mode=")))
         (b i64 (if (= alien 1) (call-leaf put_text a (bytes "alien")) (call-leaf put_text a (bytes "c"))))
         (c i64 (call-leaf put_field b (bytes " calls=") calls))
         (d i64 (call-leaf put_field c (bytes " add1_ps=") (call-leaf ps_per_call (- t1 t0) calls)))
         (e i64 (call-leaf put_field d (bytes " mix_ps=") (call-leaf ps_per_call (- t2 t1) calls)))
         (n i64 (call-leaf put_text e (bytes " verify=OK\n"))))
    (put-u64! line 248 hash)
    (if (!= sum calls) (return 2))
    (return (* 2 (call-leaf emit 1 n)))))

;; The driver.
(def leaf_call_main ((argc i32) (argv (ptr i64))) -> i64
  (if (!= argc 3) (return 2))
  (let ((calls i64 (call-leaf c_atol (ptr-load-i64 argv 1))))
    (let-mv ((mode (ptr u8)) (z i64)) (call-leaf as_text (ptr-load-i64 argv 2))
      (let ((alien i64 (call-leaf arg_is mode (bytes "alien"))))
        (if (or (< calls 0) (and (= alien 0) (= (call-leaf arg_is mode (bytes "c")) 0))) (return 2))
        (if (!= (call-leaf lib_init) 0) (return 3))
        (if (or (= (call-leaf verified) 0) (= (call-leaf pinned) 0)) (return 2))
        (return (call-leaf report alien calls))))))
