;;; bench/leaf_cabi/harness.als -- Section 6.3 timing harness of docs/designs/compiler/alien-leaf-cabi-design.md, in
;;; Typed Alien-S. run_bench.aln appends one layout file and links the result with the kernels: harness_new.als for an
;;; object whose xa_lf_slow_<c-sym> symbols are globalized (it adds the forced-slow arms), or harness_base.als for a
;;; baseline object without them.
;;;
;;;   harness [CALLS [REPS [ARM]]]        defaults 5000000 7; ARM times that arm alone, for an external cycle counter
;;;
;;; Every arm's call is first checked against its expected result, so no arm is timed unless it executes cleanly. Each
;;; arm then prints "ARM <name> <median_ps> <median_mtsc> <min_ps>" (picoseconds and thousandths of a TSC tick per call),
;;; over REPS repetitions of CALLS calls, and BENCH_DONE ends the run. The cold-TLS arms also print
;;; "PMU <name> <median_cycles> <threads>": the median over fresh threads of each thread's own first-call core cycles
;;; from a per-thread perf_event counter, with an empty enable / disable window subtracted. The counted window holds the
;;; first call alone, never a clock read. Every thread, counter and first-call result is checked.
;;;
;;; Exit codes: 1 usage, setup or alien_lib_init failure, 2 VERIFY_FAIL <check>, 3 COLD_FAIL <reason>.
;;;
;;; There is no second Alien runtime in the process: the harness is raw leaves on the C startup, so the library under
;;; test sees the thread and gs: state of a plain C host. Calls to it are direct calls into another object. The /ref arms
;;; time the plain Typed Alien-S kernels below. They are a yardstick for the call itself, not a rival compiler.

(extern-leaf pkt_parse "pkt_parse" ((p i64) (out i64)) -> i64)
(extern-leaf add1 "add1_int_pure" ((x i64)) -> i64)
(extern-leaf read_u8 "read_u8" ((p i64)) -> i64)
(extern-leaf write_i32 "write_i32" ((p i64) (v i64)) -> i64)
(extern-leaf u64_mix "u64_mix" ((a i64) (b i64)) -> i64)
(extern-leaf noop_alloc "noop_alloc" ((x i64)) -> i64)
(extern-leaf hash_16 "u64_hash_16" ((p i64) (n i64)) -> i64)
(extern-leaf diff_32 "buf_diff_32" ((a i64) (b i64) (out i64) (n i64)) -> i64)
(extern-leaf ptr_add "ptr_add" ((p i64) (o i64)) -> i64)
(extern-leaf nest_run "nest_run" ((n i64)) -> i64)
;; alien_lib_init and alien_last_error, under names that a leaf may import.
(extern-leaf lib_init "hb_lib_init" () -> i64)
(extern-leaf lib_last_error "hb_lib_last_error" () -> i64)
(extern-leaf c_clock "clock_gettime" ((id i64) (ts i64)) -> i64)
(extern-leaf c_create "pthread_create" ((th i64) (attr i64) (fn i64) (arg i64)) -> i64)
(extern-leaf c_join "pthread_join" ((th i64) (res i64)) -> i64)

;; Working memory at `page`. The kernels, the kernel's system calls and the threads all need real addresses.
(struct-layout Work
  (buf (array u8 64)) (out u64) (w32 u64) (o1 u64) (o2 u64) (ts (array u64 2)) (ts_end (array u64 2)) (thread u64) (count u64)
  (da (array u32 16)) (db (array u32 16)) (dc (array u32 16)) (attr (array u64 8))
  (slot_kind u64) (slot_pmu u64) (slot_ok u64) (slot_value u64)
  (line (array u8 256)) (digits (array u8 32)) (xs (array u64 2000)) (ys (array u64 2000)))
;; The arms in report order, one per line: a line's index is the arm's number everywhere below.
(const-bytes ARMS "pkt_parse/leaf
add1_int_pure/leaf
read_u8/leaf
write_i32/leaf
u64_mix/leaf
noop_alloc/cs
u64_hash_16/cs
buf_diff_32/cs
pkt_parse/ref
add1_int_pure/ref
read_u8/ref
write_i32/ref
u64_mix/ref
pkt_parse/slow
add1_int_pure/slow
read_u8/slow
write_i32/slow
u64_mix/slow
arm1_add1_2p60/cs
arm1_add1_2p60/ref
arm1_ptr_add_2p56/cs
arm1_ptr_add_2p56/ref
arm4_trap_null_write/cs
arm3_nested_read_u8/leaf
arm3_nested_noop_alloc/cs
arm3_nested_read_u8/slow
arm2_cold_tls_read_u8/cs
arm2_cold_tls_noop_alloc/cs
")

(static-i64 page 0)
(static-i64 only 0)
(static-i64 nest_mode 0)
(static-i64 sink 0)

;; Typed views of an address.
(def- as_u8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; Load or store one 64-bit word, or one byte, at address a.
(def- rd64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (return (ptr-load-u64 p 0))))
(def- wr64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (ptr-put-u64! p 0 v) (return 0)))
(def- rd8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (return (ptr-load-u8 p 0))))
(def- wr8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (ptr-put-u8! p 0 v) (return 0)))

;; Address of a working-memory field.
(def- at_buf () -> i64 (return (static-get page)))
(def- at_out () -> i64 (return (+ (static-get page) (offsetof Work out))))
(def- at_w32 () -> i64 (return (+ (static-get page) (offsetof Work w32))))
(def- at_line () -> i64 (return (+ (static-get page) (offsetof Work line))))
(def- at_xs () -> i64 (return (+ (static-get page) (offsetof Work xs))))
(def- at_ys () -> i64 (return (+ (static-get page) (offsetof Work ys))))

;; ---- Output ----

;; Append text to the output line at pos and return the new end.
(def- put_text ((pos i64) (text (slice u8))) -> i64
  (let ((i i64 0) (line i64 (call-leaf at_line)))
    (while (< i (len text)) (call-leaf wr8 (+ line (+ pos i)) (at text i)) (set! i (+ i 1)))
    (return (+ pos i))))

;; Offset of the first byte of an arm's name.
(def- arm_name ((arm i64)) -> i64
  (let ((i i64 0) (line i64 0))
    (while (and (< line arm) (< i (len ARMS)))
      (if (= (at ARMS i) 10) (set! line (+ line 1)))
      (set! i (+ i 1)))
    (return i)))

;; Append "<tag> <arm name> " and return the new end.
(def- put_arm ((tag (slice u8)) (arm i64)) -> i64
  (let ((w i64 (call-leaf put_text 0 tag)) (i i64 (call-leaf arm_name arm)) (line i64 (call-leaf at_line)))
    (while (and (< i (len ARMS)) (!= (at ARMS i) 10))
      (call-leaf wr8 (+ line w) (at ARMS i))
      (set! w (+ w 1))
      (set! i (+ i 1)))
    (call-leaf wr8 (+ line w) 32)
    (return (+ w 1))))

;; Append the decimal form of v at pos and return the new end.
(def- put_dec ((pos i64) (v i64)) -> i64
  (let ((line i64 (call-leaf at_line)) (digits i64 (+ (static-get page) (offsetof Work digits)))
        (w i64 pos) (n i64 0) (x i64 v))
    (if (< v 0) (progn (call-leaf wr8 (+ line w) 45) (set! w (+ w 1)) (set! x (- 0 v))))
    (while (or (= n 0) (!= x 0))
      (call-leaf wr8 (+ digits n) (+ 48 (urem x 10)))
      (set! x (udiv x 10))
      (set! n (+ n 1)))
    (while (> n 0)
      (set! n (- n 1))
      (call-leaf wr8 (+ line w) (call-leaf rd8 (+ digits n)))
      (set! w (+ w 1)))
    (return w)))

;; End the process with a status.
(def- quit ((status i64)) -> i64 (return (x64-syscall0 231 status)))

;; Write the n-byte line and a newline to standard output. A result that can't be written ends the run.
(def- end_line ((n i64)) -> i64
  (let ((line i64 (call-leaf at_line)) (done i64 0))
    (call-leaf wr8 (+ line n) 10)
    (while (<= done n)
      (let ((r i64 (x64-syscall0 1 1 (+ line done) (- (+ n 1) done))))
        (cond
          ((> r 0) (set! done (+ done r)))
          ((!= r -4) (call-leaf quit 1)))))
    (return 0)))

;; ---- Reference kernels ----

;; Read a tag byte and a big-endian u32, and store their sum.
(def ref_pkt_parse ((p (ptr u8)) (o (ptr u64 mut))) -> i64
  (if (or (= (ptr-addr p) 0) (= (ptr-addr o) 0)) (return -1))
  (ptr-put-u64! o 0
    (+ (ptr-load-u8 p 0)
       (bit-or (bit-or (shl (ptr-load-u8 p 1) 24) (shl (ptr-load-u8 p 2) 16))
               (bit-or (shl (ptr-load-u8 p 3) 8) (ptr-load-u8 p 4)))))
  (return 1))

(def ref_add1 ((x i64)) -> i64 (return (+ x 1)))
(def ref_read_u8 ((p (ptr u8))) -> i64
  (if (= (ptr-addr p) 0) (return -1))
  (return (ptr-load-u8 p 0)))

;; Store v as an i32, or return 0 for NULL or a value outside the i32 range.
(def ref_write_i32 ((p (ptr u32 mut)) (v i64)) -> i64
  (if (or (= (ptr-addr p) 0) (< v -2147483648) (> v 2147483647))
    (return 0))
  (ptr-put-u32! p 0 (bit-and v 0xffffffff))
  (return 1))

(def ref_u64_mix ((a i64) (b i64)) -> i64
  (let ((x i64 (+ a b))) (return (* (bit-or (shl x 13) (shr x 51)) 0x9e3779b97f4a7c15))))

;; Add a signed offset to an address, or return 9 when the sum leaves the address space.
(def ref_ptr_add ((p i64) (o i64)) -> i64
  (return
    (cond
      ((>= o 0) (if (u<= p (- -1 o)) (+ p o) 9))
      ((u>= p (- 0 o)) (+ p o))
      (t 9))))

;; ---- Timed loops: n calls each, returning the sum of the results ----

(def- l_pkt ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_buf)) (o i64 (call-leaf at_out)))
    (while (< i n) (set! s (+ s (call-leaf pkt_parse p o))) (set! i (+ i 1)))
    (return s)))
(def- l_add1 ((n i64) (base i64) (mask i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf add1 (+ base (bit-and i mask))))) (set! i (+ i 1)))
    (return s)))
(def- l_rd ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_buf)))
    (while (< i n) (set! s (+ s (call-leaf read_u8 p))) (set! i (+ i 1)))
    (return s)))
(def- l_wr ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_w32)))
    (while (< i n) (set! s (+ s (call-leaf write_i32 p (bit-and i 1023)))) (set! i (+ i 1)))
    (return s)))
(def- l_mix ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n)
      (set! s (+ s (call-leaf u64_mix (bit-or i (shl 1 61)) (bit-or (shl i 3) (shl 1 63)))))
      (set! i (+ i 1)))
    (return s)))
(def- l_noop ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf noop_alloc (bit-and i 1023)))) (set! i (+ i 1)))
    (return s)))
(def- l_hash ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_buf)))
    (while (< i n) (set! s (+ s (call-leaf hash_16 p 16))) (set! i (+ i 1)))
    (return s)))
(def- l_diff ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (a i64 (+ (static-get page) (offsetof Work da)))
        (b i64 (+ (static-get page) (offsetof Work db))) (o i64 (+ (static-get page) (offsetof Work dc))))
    (while (< i n) (set! s (+ s (call-leaf diff_32 a b o 8))) (set! i (+ i 1)))
    (return s)))
(def- l_padd ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf ptr_add (+ (shl 1 56) (bit-and i 1023)) 8))) (set! i (+ i 1)))
    (return s)))
;; The trapped error path: a NULL write traps and returns the export's error value.
(def- l_trap ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf write_i32 0 1))) (set! i (+ i 1)))
    (return s)))

(def- r_pkt ((n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 (call-leaf at_buf))
    (let-mv ((o (ptr u64 mut)) (y i64)) (call-leaf as_u64 (call-leaf at_out))
      (let ((i i64 0) (s i64 0))
        (while (< i n) (set! s (+ s (call-leaf ref_pkt_parse p o))) (set! i (+ i 1)))
        (return s)))))
(def- r_add1 ((n i64) (base i64) (mask i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf ref_add1 (+ base (bit-and i mask))))) (set! i (+ i 1)))
    (return s)))
(def- r_rd ((n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 (call-leaf at_buf))
    (let ((i i64 0) (s i64 0))
      (while (< i n) (set! s (+ s (call-leaf ref_read_u8 p))) (set! i (+ i 1)))
      (return s))))
(def- r_wr ((n i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 (call-leaf at_w32))
    (let ((i i64 0) (s i64 0))
      (while (< i n) (set! s (+ s (call-leaf ref_write_i32 p (bit-and i 1023)))) (set! i (+ i 1)))
      (return s))))
(def- r_mix ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n)
      (set! s (+ s (call-leaf ref_u64_mix (bit-or i (shl 1 61)) (bit-or (shl i 3) (shl 1 63)))))
      (set! i (+ i 1)))
    (return s)))
(def- r_padd ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf ref_ptr_add (+ (shl 1 56) (bit-and i 1023)) 8))) (set! i (+ i 1)))
    (return s)))

;; The C function that the nest_run export calls: n export calls from inside an Alien -> C call, with an outer Alien
;; frame live on the thread. nest_mode picks the leaf read_u8 (0), the declined noop_alloc (1) or the forced-slow read_u8.
(def bench_nest ((n i64)) -> i64
  (let ((s i64 (cond ((= (static-get nest_mode) 0) (call-leaf l_rd n))
                     ((= (static-get nest_mode) 1) (call-leaf l_noop n))
                     (else (call-leaf slow_loop 2 n)))))
    (static-set! sink s)
    (return (bit-and s 1))))
(def- l_nest ((n i64) (mode i64)) -> i64
  (static-set! nest_mode mode)
  (return (+ (static-get sink) (call-leaf nest_run n))))

;; Run the loop of one arm. The choice is made once per timed repetition, outside the loop.
(def- run_arm ((arm i64) (n i64)) -> i64
  (cond
    ((= arm 0) (return (call-leaf l_pkt n)))
    ((= arm 1) (return (call-leaf l_add1 n 0 1023)))
    ((= arm 2) (return (call-leaf l_rd n)))
    ((= arm 3) (return (call-leaf l_wr n)))
    ((= arm 4) (return (call-leaf l_mix n)))
    ((= arm 5) (return (call-leaf l_noop n)))
    ((= arm 6) (return (call-leaf l_hash n)))
    ((= arm 7) (return (call-leaf l_diff n)))
    ((= arm 8) (return (call-leaf r_pkt n)))
    ((= arm 9) (return (call-leaf r_add1 n 0 1023)))
    ((= arm 10) (return (call-leaf r_rd n)))
    ((= arm 11) (return (call-leaf r_wr n)))
    ((= arm 12) (return (call-leaf r_mix n)))
    ((= arm 18) (return (call-leaf l_add1 n (shl 1 60) 7)))
    ((= arm 19) (return (call-leaf r_add1 n (shl 1 60) 7)))
    ((= arm 20) (return (call-leaf l_padd n)))
    ((= arm 21) (return (call-leaf r_padd n)))
    ((= arm 22) (return (call-leaf l_trap n)))
    ((= arm 23) (return (call-leaf l_nest n 0)))
    ((= arm 24) (return (call-leaf l_nest n 1)))
    ((= arm 25) (return (call-leaf l_nest n 2)))
    (else (return (call-leaf slow_loop (- arm 13) n)))))

;; ---- Statistics ----

;; Nanoseconds in the timespec at address ts.
(def- ts_ns ((ts i64)) -> i64
  (return (+ (* (call-leaf rd64 ts) 1000000000) (call-leaf rd64 (+ ts 8)))))

;; CLOCK_MONOTONIC in nanoseconds. A clock that can't be read ends the run.
(def- now_ns () -> i64
  (let ((ts i64 (+ (static-get page) (offsetof Work ts))))
    (if (!= (bit-and (call-leaf c_clock 1 ts) 0xffffffff) 0) (call-leaf quit 1))
    (return (call-leaf ts_ns ts))))

;; Thousandths of a unit per call: 1000 * total / calls, rounded to the nearest integer with ties to even.
(def- per_call ((total i64) (calls i64)) -> i64
  (let* ((q i64 (udiv (* total 1000) calls)) (twice i64 (* 2 (urem (* total 1000) calls))))
    (return (if (or (> twice calls) (and (= twice calls) (= (bit-and q 1) 1))) (+ q 1) q))))

;; Sort the n signed words at address a.
(def- sort_words ((a i64) (n i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a)
    (let ((i i64 1))
      (while (< i n)
        (let ((x i64 (ptr-load-u64 p i)) (j i64 i))
          (while (and (> j 0) (> (ptr-load-u64 p (- j 1)) x))
            (ptr-put-u64! p j (ptr-load-u64 p (- j 1)))
            (set! j (- j 1)))
          (ptr-put-u64! p j x))
        (set! i (+ i 1)))
      (return 0))))

;; 1 when this is the arm asked for on the command line, or none was.
(def- wanted ((arm i64)) -> i64
  (let ((i i64 (call-leaf arm_name arm)) (p i64 (static-get only)))
    (if (= p 0) (return 1))
    (while (and (< i (len ARMS)) (!= (at ARMS i) 10))
      (if (!= (call-leaf rd8 p) (at ARMS i)) (return 0))
      (set! p (+ p 1))
      (set! i (+ i 1)))
    (return (if (= (call-leaf rd8 p) 0) 1 0))))

;; Time one arm: a warm-up tenth, then reps repetitions of calls calls, and print the ARM line.
(def- report ((arm i64) (calls i64) (reps i64)) -> i64
  (if (= (call-leaf wanted arm) 0) (return 0))
  (static-set! sink (call-leaf run_arm arm (/ calls 10)))
  (let ((r i64 0) (xs i64 (call-leaf at_xs)) (ys i64 (call-leaf at_ys)))
    (while (< r reps)
      (let* ((t0 i64 (call-leaf now_ns)) (c0 i64 (x64-rdtsc)) (s i64 (call-leaf run_arm arm calls))
             (c1 i64 (x64-rdtsc)) (t1 i64 (call-leaf now_ns)))
        (static-set! sink s)
        (call-leaf wr64 (+ xs (* r 8)) (call-leaf per_call (- t1 t0) calls))
        (call-leaf wr64 (+ ys (* r 8)) (call-leaf per_call (- c1 c0) calls)))
      (set! r (+ r 1)))
    (call-leaf sort_words xs reps)
    (call-leaf sort_words ys reps)
    (let* ((mid i64 (* (/ reps 2) 8))
           (w0 i64 (call-leaf put_dec (call-leaf put_arm (bytes "ARM ") arm) (call-leaf rd64 (+ xs mid))))
           (w1 i64 (call-leaf put_dec (call-leaf put_text w0 (bytes " ")) (call-leaf rd64 (+ ys mid)))))
      (return (call-leaf end_line (call-leaf put_dec (call-leaf put_text w1 (bytes " ")) (call-leaf rd64 xs)))))))

;; ---- Checks before timing ----

;; 0 when every timed call returns its expected value, or the number of the first check that fails.
(def- verify () -> i64
  (let* ((buf i64 (call-leaf at_buf)) (b0 i64 (call-leaf rd8 buf)) (w32 i64 (call-leaf at_w32))
         (o1 i64 (+ buf (offsetof Work o1))) (o2 i64 (+ buf (offsetof Work o2)))
         (big i64 (shl 1 60)) (high i64 (+ (shl 1 56) 5)) (ma i64 (bit-or 5 (shl 1 61))) (mb i64 (bit-or 40 (shl 1 63))))
    (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 buf)
      (let-mv ((o (ptr u64 mut)) (y i64)) (call-leaf as_u64 o2)
        (if (or (!= (call-leaf pkt_parse buf o1) 1) (!= (call-leaf ref_pkt_parse p o) 1)) (return 1))))
    (if (!= (call-leaf rd64 o1) (call-leaf rd64 o2)) (return 1))
    (if (or (!= (call-leaf add1 5) 6) (!= (call-leaf add1 (+ big 3)) (+ big 4))) (return 2))
    (if (or (!= (call-leaf read_u8 buf) b0) (!= (call-leaf read_u8 0) -1)) (return 3))
    (if (or (!= (call-leaf write_i32 w32 77) 1) (!= (bit-and (call-leaf rd64 w32) 0xffffffff) 77)) (return 4))
    (if (!= (call-leaf u64_mix ma mb) (call-leaf ref_u64_mix ma mb)) (return 5))
    (if (!= (call-leaf noop_alloc 3) 1) (return 6))
    (if (= (call-leaf hash_16 buf 16) 0) (return 7))
    (if (!= (call-leaf diff_32 (+ buf (offsetof Work da)) (+ buf (offsetof Work db)) (+ buf (offsetof Work dc)) 8) 8) (return 7))
    (if (or (!= (call-leaf ptr_add high 8) (call-leaf ref_ptr_add high 8)) (!= (call-leaf ptr_add high 8) (+ high 8))) (return 8))
    ;; A trapped i64 export returns -1 under --strict-c-abi. Baseline compilers from before that default return 0.
    (let ((r i64 (call-leaf write_i32 0 1)))
      (if (and (!= r -1) (or (= (call-leaf new_layout) 1) (!= r 0))) (return 9)))
    (if (= (call-leaf lib_last_error) 0) (return 9))
    (static-set! nest_mode 0)
    (if (!= (call-leaf nest_run 3) (bit-and (* b0 3) 1)) (return 10))
    (static-set! nest_mode 1)
    (if (< (call-leaf nest_run 2) 0) (return 11))
    (return (call-leaf slow_verify buf o1 w32 ma mb))))

;; ---- First call on a fresh thread ----

;; Open a disabled counter of this thread's core cycles, in user and kernel mode as perf stat counts them.
(def- pmu_open () -> i64
  (let ((attr i64 (+ (static-get page) (offsetof Work attr))) (i i64 0))
    (while (< i 8) (call-leaf wr64 (+ attr (* i 8)) 0) (set! i (+ i 1)))
    (call-leaf wr64 attr (shl 64 32))         ; type hardware (0), size 64; config 0 counts cycles
    (call-leaf wr64 (+ attr 40) 65)           ; disabled, exclude_hv
    (return (x64-syscall0 298 attr 0 -1 -1 0))))

;; Reset and enable the counter: 0 when both worked.
(def- pmu_start ((fd i64)) -> i64
  (if (!= (x64-syscall0 16 fd 0x2403 0) 0) (return -1))
  (return (x64-syscall0 16 fd 0x2400 0)))

;; Disable the counter and return its count, or -1.
(def- pmu_stop ((fd i64)) -> i64
  (let ((count i64 (+ (static-get page) (offsetof Work count))))
    (if (!= (x64-syscall0 16 fd 0x2401 0) 0) (return -1))
    (if (!= (x64-syscall0 0 fd count 8) 8) (return -1))
    (return (call-leaf rd64 count))))

;; Record one thread's result: ok when the first call returned what it should and the measurement is valid.
(def- fresh_done ((kind i64) (v i64) (value i64) (valid i64)) -> i64
  (let ((g i64 (static-get page)) (want i64 (if (= kind 0) (call-leaf rd8 (call-leaf at_buf)) 1)))
    (call-leaf wr64 (+ g (offsetof Work slot_value)) value)
    (call-leaf wr64 (+ g (offsetof Work slot_ok)) (if (and (= valid 1) (= v want)) 1 0))
    (return 0)))

;; Count the first call. One discarded window warms the counter's system calls and one empty window measures them, so
;; the two that are subtracted differ only by the call. A cheap call can still come out slightly negative.
(def- fresh_pmu ((kind i64)) -> i64
  (let ((fd i64 (call-leaf pmu_open)) (empty i64 -1) (buf i64 (call-leaf at_buf)) (v i64 0))
    (if (< fd 0) (return 0))
    (if (= (call-leaf pmu_start fd) 0)
      (if (>= (call-leaf pmu_stop fd) 0)
        (if (= (call-leaf pmu_start fd) 0) (set! empty (call-leaf pmu_stop fd)))))
    (if (and (>= empty 0) (= (call-leaf pmu_start fd) 0))
      (progn
        (if (= kind 0) (set! v (call-leaf read_u8 buf)) (set! v (call-leaf noop_alloc 3)))
        (let ((full i64 (call-leaf pmu_stop fd)))
          (call-leaf fresh_done kind v (- full empty) (if (>= full 0) 1 0)))))
    (return (x64-syscall0 3 fd))))

;; Time the first call by wall clock. Only the call lies between the two clock reads: a helper leaf there would add the
;; cost of its own cold code.
(def- fresh_wall ((kind i64)) -> i64
  (let* ((buf i64 (call-leaf at_buf)) (ts i64 (+ buf (offsetof Work ts))) (end i64 (+ buf (offsetof Work ts_end))) (v i64 0)
         (e0 i64 (call-leaf c_clock 1 ts)))
    (if (= kind 0) (set! v (call-leaf read_u8 buf)) (set! v (call-leaf noop_alloc 3)))
    (let ((e1 i64 (call-leaf c_clock 1 end)))
      (return (call-leaf fresh_done kind v (- (call-leaf ts_ns end) (call-leaf ts_ns ts))
                         (if (= (bit-and (bit-or e0 e1) 0xffffffff) 0) 1 0))))))

;; Body of a fresh thread: measure its first export call, kind 0 read_u8(buf) or kind 1 noop_alloc(3), by wall clock or
;; by its own cycle counter. The main thread waits in pthread_join meanwhile, so the two never touch the working memory
;; together.
(def- fresh ((arg i64)) -> i64
  (let* ((g i64 (static-get page)) (kind i64 (call-leaf rd64 (+ g (offsetof Work slot_kind)))))
    (if (= (call-leaf rd64 (+ g (offsetof Work slot_pmu))) 0) (call-leaf fresh_wall kind) (call-leaf fresh_pmu kind))
    (return 0)))
(const-ptr-table thread_body ((leaf-addr fresh)))

;; Print "COLD_FAIL <what>[ <code>] at trial <trial>" and return 3.
(def- cold_fail ((what (slice u8)) (code i64) (trial i64)) -> i64
  (let* ((w0 i64 (call-leaf put_text (call-leaf put_text 0 (bytes "COLD_FAIL ")) what))
         (w1 i64 (if (= code 0) w0 (call-leaf put_dec (call-leaf put_text w0 (bytes " ")) code))))
    (call-leaf end_line (call-leaf put_dec (call-leaf put_text w1 (bytes " at trial ")) trial))
    (return 3)))

;; Run 2000 fresh threads one after another and store their samples at xs. 0, or 3 after reporting what failed.
(def- cold_pass ((kind i64) (pmu i64) (xs i64)) -> i64
  (let ((trial i64 0) (g i64 (static-get page)))
    (while (< trial 2000)
      (call-leaf wr64 (+ g (offsetof Work slot_kind)) kind)
      (call-leaf wr64 (+ g (offsetof Work slot_pmu)) pmu)
      (call-leaf wr64 (+ g (offsetof Work slot_ok)) 0)
      (let ((e i64 (bit-and (call-leaf c_create (+ g (offsetof Work thread)) 0 (table-ref thread_body 0) 0) 0xffffffff)))
        (if (!= e 0) (return (call-leaf cold_fail (bytes "pthread_create") e trial))))
      (let ((e i64 (bit-and (call-leaf c_join (call-leaf rd64 (+ g (offsetof Work thread))) 0) 0xffffffff)))
        (if (!= e 0) (return (call-leaf cold_fail (bytes "pthread_join") e trial))))
      (if (= (call-leaf rd64 (+ g (offsetof Work slot_ok))) 0)
        (if (= pmu 0)
          (return (call-leaf cold_fail (bytes "first-call result") 0 trial))
          (return (call-leaf cold_fail (bytes "PMU counter or first-call result") 0 trial))))
      (call-leaf wr64 (+ xs (* trial 8)) (call-leaf rd64 (+ g (offsetof Work slot_value))))
      (set! trial (+ trial 1)))
    (call-leaf sort_words xs 2000)
    (return 0)))

;; Measure one cold-TLS arm by wall clock and then by cycle counter, and print its ARM and PMU lines.
(def- cold_tls ((kind i64)) -> i64
  (if (= (call-leaf wanted (+ 26 kind)) 0) (return 0))
  (let ((xs i64 (call-leaf at_xs)))
    (if (!= (call-leaf cold_pass kind 0 xs) 0) (return 3))
    (let ((w i64 (call-leaf put_dec (call-leaf put_arm (bytes "ARM ") (+ 26 kind)) (* 1000 (call-leaf rd64 (+ xs 8000))))))
      (call-leaf end_line (call-leaf put_dec (call-leaf put_text w (bytes " 0 ")) (* 1000 (call-leaf rd64 xs)))))
    (if (!= (call-leaf cold_pass kind 1 xs) 0) (return 3))
    (let ((w i64 (call-leaf put_dec (call-leaf put_arm (bytes "PMU ") (+ 26 kind)) (call-leaf rd64 (+ xs 8000)))))
      (return (call-leaf end_line (call-leaf put_text w (bytes " 2000")))))))

;; ---- Entry ----

;; Map the working memory and fill the kernels' inputs: 0, or the negative errno of the mapping.
(def- setup () -> i64
  (let ((g i64 (x64-syscall0 9 0 (sizeof Work) 3 34 -1 0)) (i i64 0))
    (if (and (< g 0) (> g -4096)) (return g))
    (static-set! page g)
    (while (< i 64) (call-leaf wr8 (+ g i) (bit-and (+ (* i 13) 1) 255)) (set! i (+ i 1)))
    (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 g)
      (set! i 0)
      (while (< i 16)
        (ptr-put-u32! p (+ (/ (offsetof Work da) 4) i) (* i 1000))
        (ptr-put-u32! p (+ (/ (offsetof Work db) 4) i) (* i 7))
        (set! i (+ i 1))))
    (return 0)))

;; Time every arm in report order. A baseline object has no forced-slow arms, and the trapped error path runs a tenth
;; of the calls.
(def- report_all ((calls i64) (reps i64)) -> i64
  (let ((arm i64 0) (layout i64 (call-leaf new_layout)))
    (while (< arm 26)
      (if (or (= layout 1) (and (< arm 25) (or (< arm 13) (> arm 17))))
        (call-leaf report arm (if (= arm 22) (/ calls 10) calls) reps))
      (set! arm (+ arm 1)))
    (return 0)))

;; Decimal prefix of the text at address a, as atol reads it: leading blanks and a sign are allowed, 0 means no digits.
(def- parse_dec ((a i64)) -> i64
  (let ((p i64 a) (v i64 0) (neg i64 0))
    (while (or (= (call-leaf rd8 p) 32) (u<= (- (call-leaf rd8 p) 9) 4)) (set! p (+ p 1)))
    (if (= (call-leaf rd8 p) 45) (set! neg 1))
    (if (or (= neg 1) (= (call-leaf rd8 p) 43)) (set! p (+ p 1)))
    (while (and (u<= (- (call-leaf rd8 p) 48) 9) (< v 100000000000000000))
      (set! v (+ (* v 10) (- (call-leaf rd8 p) 48)))
      (set! p (+ p 1)))
    (return (if (= neg 1) (- 0 v) v))))

;; Linked as main. The sample arrays bound REPS, and arm 4 needs CALLS / 10 to be at least 1.
(def leaf_bench_main ((argc i64) (argv (ptr u64))) -> i64
  (let ((n i64 (bit-and argc 0xffffffff))
        (calls i64 5000000)
        (reps i64 7)
        (v i64 0))
    (if (> n 1) (set! calls (call-leaf parse_dec (ptr-load-u64 argv 1))))
    (if (> n 2) (set! reps (call-leaf parse_dec (ptr-load-u64 argv 2))))
    (if (> n 3) (static-set! only (ptr-load-u64 argv 3)))
    (if (!= (call-leaf setup) 0) (return 1))
    (if (or (< calls 10) (> calls 1000000000000) (< reps 1) (> reps 64))
      (progn
        (call-leaf end_line (call-leaf put_text 0 (bytes "usage: harness [CALLS >= 10 [REPS 1..64 [ARM]]]")))
        (return 1)))
    (if (!= (bit-and (call-leaf lib_init) 0xffffffff) 0) (return 1))
    (set! v (call-leaf verify))
    (if (!= v 0)
      (progn (call-leaf end_line (call-leaf put_dec (call-leaf put_text 0 (bytes "VERIFY_FAIL ")) v)) (return 2)))
    (call-leaf report_all calls reps)
    (if (!= (call-leaf cold_tls 0) 0) (return 3))
    (if (!= (call-leaf cold_tls 1) 0) (return 3))
    (call-leaf end_line (call-leaf put_text 0 (bytes "BENCH_DONE")))
    (return 0)))
