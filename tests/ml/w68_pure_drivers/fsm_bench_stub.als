;;; Stand-in for libcpp_ref_bench.so, the library that tests/ml/fsm/bench_all_test.aln runs the FSM benchmark against. It
;;; checks every argument, logs each call to the file ALIEN_FSM_STUB_LOG, and reports fixed timings.
;;;   ALIEN_FSM_STUB_FAULT names the one fault to inject, ALIEN_FSM_STUB_DELAY_MS slows vocabulary and grammar setup, and
;;;   ALIEN_FSM_STUB_EXPECT_ROUNDS is the round count that the benchmark has to ask for.
;;; Alien reserves the prefix alien_, so the build adds it to the names of the exports that need it.

;; A slice passes its address and then its length: the third argument of strncmp and the item size of fwrite. getenv and
;; fopen ignore it.
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> c-ptr)
(extern-leaf c_strlen "strlen" ((text c-ptr)) -> i64)
(extern-leaf c_strncmp "strncmp" ((a c-ptr) (b (slice u8))) -> i32)
(extern-leaf c_strtol "strtol" ((text c-ptr) (end i64) (base i32)) -> i64)
(extern-leaf c_nanosleep "nanosleep" ((delay i64) (left i64)) -> void)
(extern-leaf c_fopen "fopen" ((path c-ptr) (mode (slice u8))) -> c-ptr)
(extern-leaf c_fwrite "fwrite" ((text (slice u8)) (items i64) (file c-ptr)) -> void)
(extern-leaf c_fputc "fputc" ((c i32) (file c-ptr)) -> void)
(extern-leaf c_fclose "fclose" ((file c-ptr)) -> void)

(const-cstr fault-var "ALIEN_FSM_STUB_FAULT")
(const-cstr delay-var "ALIEN_FSM_STUB_DELAY_MS")
(const-cstr log-var "ALIEN_FSM_STUB_LOG")
(const-cstr rounds-var "ALIEN_FSM_STUB_EXPECT_ROUNDS")
(const-cstr append-mode "a")

;; "stub_ok", a struct timespec, and the addresses of both.
(static-data no-error (array u8 8) (115 116 117 98 95 111 107 0) :ro)
(static-buf delay-spec 16 :align 8)
(static-data addrs (array u64 2) ((static-addr no-error) (static-addr delay-spec)) :ro)

;; What the benchmarks report, a struct NativeBenchResult of 12 words: percentiles 50, 95 and 99 of the fill and of the step
;; time in us, then the times of a 64-node leg, a 64-node mask and a 128-node leg, cache hits, cache misses and the checksum.
;; The times of benchmark A alternate between two sets, so the median over the rounds is known.
(static-data alien-times (array f64 18)
  (0.10 0.16 0.19 0.18 0.25 0.28 0.90 4.20 1.50
   0.14 0.15 0.17 0.22 0.25 0.30 1.10 4.20 1.50) :ro)
(static-data cpp-times (array f64 9) (0.08 0.11 0.13 0.12 0.14 0.16 0.72 2.48 1.07) :ro)

;; Size of the vocabulary, and the calls so far of each benchmark function.
(static-i64 vocab-size 0)
(static-i64 alien-runs 0)
(static-i64 cpp-runs 0)

;; Address of the environment variable, or 0 when it is unset or empty.
(def- setting ((name (slice u8))) -> i64
  (let ((text i64 (call-leaf c_getenv name)))
    (if (= text 0) (return 0))
    (return (if (= (call-leaf c_strlen text) 0) 0 text))))

;; 1 when the fault is the one to inject.
(def- fault ((name (slice u8))) -> i64
  (let ((text i64 (call-leaf setting fault-var)))
    (if (= text 0) (return 0))
    (if (!= (call-leaf c_strlen text) (len name)) (return 0))
    (return (if (= (call-leaf c_strncmp text name) 0) 1 0))))

;; Waits for the number of milliseconds asked for.
(def- delay () -> void
  (let ((text i64 (call-leaf setting delay-var)) (ms i64 0))
    (if (!= text 0) (set! ms (call-leaf c_strtol text 0 10)))
    (if (> ms 0)
      (progn
        (put-u64! delay-spec 0 (/ ms 1000))
        (put-u64! delay-spec 8 (* (mod ms 1000) 1000000))
        (call-leaf c_nanosleep (table-ref addrs 1) 0)))))

;; Opens the log to append to it, or returns 0 when there is none.
(def- open_log () -> i64
  (let ((path i64 (call-leaf setting log-var)))
    (if (= path 0) (return 0))
    (return (call-leaf c_fopen path append-mode))))

;; Logs one line.
(def- log ((line (slice u8))) -> void
  (let ((file i64 (call-leaf open_log)))
    (if (!= file 0)
      (progn (call-leaf c_fwrite line 1 file) (call-leaf c_fclose file)))))

;; Logs "compile:KIND:SIZE".
(def- log_compile ((kind (slice u8)) (size i64)) -> void
  (let ((file i64 (call-leaf open_log)) (unit i64 1))
    (if (!= file 0)
      (progn
        (call-leaf c_fwrite (bytes "compile:") 1 file)
        (call-leaf c_fwrite kind 1 file)
        (call-leaf c_fputc 58 file)
        (while (>= (/ size unit) 10) (set! unit (* unit 10)))
        (while (> unit 0)
          (call-leaf c_fputc (+ 48 (mod (/ size unit) 10)) file)
          (set! unit (/ unit 10)))
        (call-leaf c_fputc 10 file)
        (call-leaf c_fclose file)))))

;; Number i of an int32_t array.
(def- int_at ((p (ptr u32)) (i i64)) -> i64 (return (sar (shl (ptr-load-u32 p i) 32) 32)))

;; ---- Vocabulary, grammars and matcher ----

(def lib_init () -> i32
  (call-leaf log (bytes "init\n"))
  (return (if (= (call-leaf fault (bytes "init_fail")) 1) -1 0)))

(def last_error () -> c-ptr (return (table-ref addrs 0)))

(def fsm_vocab_size_bytes ((v i32) (text_len i32)) -> i64
  (if (= (call-leaf fault (bytes "vocab_sz_bad")) 1) (return -5))
  (if (or (< v 329) (<= text_len 0)) (return -1))
  (return 4096))

(def fsm_vocab_init ((vm (ptr u32 mut)) (size i64) (v i32) (text (ptr u8)) (text_len i32)
                     (offsets (ptr u32)) (eos (ptr u32)) (n_eos i32) (special (ptr u8))) -> i32
  (call-leaf log (bytes "vocab_init\n"))
  (call-leaf delay)
  (if (= (call-leaf fault (bytes "vocab_init_fail")) 1) (return -2))
  (if (or (ptr-null? vm) (!= (bit-and (ptr-addr vm) 63) 0) (< size 4096)) (return -3))
  (if (or (ptr-null? text) (ptr-null? offsets) (ptr-null? eos) (!= n_eos 1) (ptr-null? special)) (return -3))
  (if (or (!= (call-leaf int_at offsets 0) 0) (!= (call-leaf int_at offsets v) text_len)) (return -4))
  (if (or (!= (call-leaf int_at eos 0) (- v 2)) (!= (ptr-load-u8 special (- v 1)) 1)) (return -4))
  (static-set! vocab-size v)
  (ptr-put-u32! vm 0 v)
  (return 0))

;; Without gm, the size a grammar of size bytes needs. With it, builds the grammar there.
(def- compile_grammar ((kind (slice u8)) (vm c-ptr) (spec c-ptr) (size i64) (gm (ptr u32 mut)) (cap i64)) -> i64
  (if (or (= vm 0) (= spec 0) (<= size 0)) (return -1))
  (if (ptr-null? gm)
    (return (if (= (call-leaf fault (bytes "compile_sz_bad")) 1) -6 (+ 1024 size))))
  (if (or (!= (bit-and (ptr-addr gm) 63) 0) (< cap (+ 1024 size))) (return -7))
  (call-leaf delay)
  (call-leaf log_compile kind size)
  (if (= (call-leaf fault (bytes "compile_used_mismatch")) 1) (return (- cap 1)))
  (ptr-put-u32! gm 0 size)
  (return cap))
(def fsm_compile_json_schema ((vm c-ptr) (spec c-ptr) (size i32) (flags i32) (gm (ptr u32 mut)) (cap i64)) -> i64
  (return (call-leaf compile_grammar (bytes "json") vm spec size gm cap)))
(def fsm_compile_regex ((vm c-ptr) (spec c-ptr) (size i32) (flags i32) (gm (ptr u32 mut)) (cap i64)) -> i64
  (return (call-leaf compile_grammar (bytes "regex") vm spec size gm cap)))
(def fsm_compile_ebnf ((vm c-ptr) (spec c-ptr) (size i32) (flags i32) (gm (ptr u32 mut)) (cap i64)) -> i64
  (return (call-leaf compile_grammar (bytes "ebnf") vm spec size gm cap)))

(def fsm_matcher_size_bytes ((depth i32)) -> i64
  (if (= (call-leaf fault (bytes "matcher_sz_bad")) 1) (return 0))
  (return (if (= depth 128) 2048 -1)))
(def fsm_matcher_init ((mm c-ptr) (size i64) (vm c-ptr) (gm c-ptr) (gm_size i64) (depth i32)) -> i32
  (call-leaf log (bytes "matcher_init\n"))
  (if (= (call-leaf fault (bytes "matcher_init_fail")) 1) (return -8))
  (if (or (= mm 0) (!= (bit-and mm 63) 0) (< size 2048)) (return -9))
  (if (or (= vm 0) (= gm 0) (<= gm_size 0) (!= depth 128)) (return -9))
  (return 0))
(def fsm_matcher_reset ((mm c-ptr)) -> i32 (return (if (= mm 0) -1 0)))
(def fsm_fill_bitmask ((mm c-ptr) (out (ptr u64 mut)) (words i32)) -> i32
  (if (or (= mm 0) (ptr-null? out) (<= words 0)) (return -1))
  (ptr-put-u64! out 0 1)
  (return 0))
(def fsm_accept_token ((mm c-ptr) (token i32)) -> i32 (return (if (or (= mm 0) (< token 0)) -1 0)))
(def fsm_rollback ((mm c-ptr) (k i32)) -> i32 (return (if (or (= mm 0) (< k 0)) -1 0)))

;; ---- Benchmarks ----

;; 1 when the round count is even, at least 2, and the expected one.
(def- rounds_ok ((n i64)) -> i64
  (if (or (< n 2) (!= (bit-and n 1) 0)) (return 0))
  (let ((want i64 (call-leaf setting rounds-var)))
    (if (= want 0) (return 1))
    (return (if (= (bit-and (call-leaf c_strtol want 0 10) 0xffffffff) n) 1 0))))

;; 1 when the 64- and 128-node drafts start at the root with the first token, and nodes 64 to 127 have the parent of a
;; tree with four children each.
(def- trees_ok ((p64 (ptr u32)) (d64 (ptr u32)) (p128 (ptr u32)) (d128 (ptr u32)) (token i64)) -> i64
  (let ((i i64 64))
    (if (or (!= (call-leaf int_at p64 0) -1) (!= (call-leaf int_at p128 0) -1)) (return 0))
    (if (or (!= (call-leaf int_at d64 0) token) (!= (call-leaf int_at d128 0) token)) (return 0))
    (while (< i 128)
      (if (!= (call-leaf int_at p128 i) (/ (- i 1) 4)) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; 1 when each byte of the result is still the caller's 0x5a.
(def- poisoned ((out (ptr u64))) -> i64
  (let ((i i64 0))
    (while (< i 12)
      (if (!= (ptr-load-u64 out i) 0x5a5a5a5a5a5a5a5a) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; The checks both benchmarks share. Returns 0, bad for a bad argument, bad - 1 for bad trees, bad - 3 for a bitmask size that
;; does not fit the vocabulary, and -77 when the caller did not poison the result.
(def- bench_error ((bad i64) (words i64) (trace (ptr u32)) (n i64) (rounds i64) (p64 (ptr u32)) (d64 (ptr u32))
                   (p128 (ptr u32)) (d128 (ptr u32)) (out (ptr u64))) -> i64
  (if (or (ptr-null? trace) (<= n 0) (= (call-leaf rounds_ok rounds) 0)) (return bad))
  (if (or (ptr-null? p64) (ptr-null? d64) (ptr-null? p128) (ptr-null? d128) (ptr-null? out)) (return bad))
  (if (and (> (static-get vocab-size) 0) (!= words (/ (+ (static-get vocab-size) 63) 64))) (return (- bad 3)))
  (if (= (call-leaf trees_ok p64 d64 p128 d128 (call-leaf int_at trace 0)) 0) (return (- bad 1)))
  (return (if (= (call-leaf poisoned out) 1) 0 -77)))

;; Checksum of a run, the same for both benchmarks.
(def- checksum ((words i64) (n i64)) -> i64 (return (bit-xor (bit-xor 0xdeadbeefcafebabe words) n)))

;; Benchmark A. Three faults leave a word as it was, and two report a time that no benchmark can have.
(def run_native_bench_alien ((mm c-ptr) (words i32) (trace (ptr u32)) (n i32) (rounds i32) (p64 (ptr u32)) (d64 (ptr u32))
                             (p128 (ptr u32)) (d128 (ptr u32)) (out (ptr u64 mut))) -> i32
  (call-leaf log (bytes "bench:A\n"))
  (if (= (call-leaf fault (bytes "alien_bench_fail")) 1) (return -10))
  (if (= mm 0) (return -11))
  (let ((err i64 (call-leaf bench_error -11 words trace n rounds p64 d64 p128 d128 out))
        (first i64 (* 9 (bit-and (static-get alien-runs) 1))) (i i64 (call-leaf fault (bytes "skip_poison_write"))))
    (if (!= err 0) (return err))
    (static-set! alien-runs (+ (static-get alien-runs) 1))
    (while (< i 9)
      (ptr-put-u64! out i (f64->bits (load-f64 alien-times (+ first i))))
      (set! i (+ i 1)))
    (ptr-put-u64! out 9 (+ 1000 n))
    (if (= (call-leaf fault (bytes "skip_cache_misses_write")) 0) (ptr-put-u64! out 10 42))
    (if (= (call-leaf fault (bytes "skip_checksum_write")) 0) (ptr-put-u64! out 11 (call-leaf checksum words n)))
    (if (= (call-leaf fault (bytes "nan_metric")) 1) (ptr-put-u64! out 0 0x7ff8000000000000))
    (if (= (call-leaf fault (bytes "neg_metric")) 1) (ptr-put-u64! out 3 (f64->bits -0.5)))
    (return 0)))

;; Benchmark C. The checksum faults flip bit 0, bit 32, or bit 0 in every second run.
(def run_native_bench_cpp ((vm c-ptr) (gm c-ptr) (words i32) (trace (ptr u32)) (n i32) (rounds i32) (p64 (ptr u32))
                           (d64 (ptr u32)) (p128 (ptr u32)) (d128 (ptr u32)) (out (ptr u64 mut))) -> i32
  (call-leaf log (bytes "bench:C\n"))
  (if (= (call-leaf fault (bytes "cpp_bench_fail")) 1) (return -20))
  (if (or (= vm 0) (= gm 0)) (return -21))
  (let ((err i64 (call-leaf bench_error -21 words trace n rounds p64 d64 p128 d128 out))
        (odd i64 (bit-and (static-get cpp-runs) 1)) (sum i64 (call-leaf checksum words n)) (i i64 0))
    (if (!= err 0) (return err))
    (static-set! cpp-runs (+ (static-get cpp-runs) 1))
    (while (< i 9)
      (ptr-put-u64! out i (f64->bits (load-f64 cpp-times i)))
      (set! i (+ i 1)))
    (ptr-put-u64! out 9 (+ 1000 n))
    (ptr-put-u64! out 10 42)
    (if (= (call-leaf fault (bytes "checksum_mismatch")) 1) (set! sum (bit-xor sum 1)))
    (if (= (call-leaf fault (bytes "checksum_mismatch_hi")) 1) (set! sum (bit-xor sum (shl 1 32))))
    (if (= (call-leaf fault (bytes "checksum_mismatch_pair2")) 1) (set! sum (bit-xor sum odd)))
    (if (= (call-leaf fault (bytes "skip_checksum_write")) 0) (ptr-put-u64! out 11 sum))
    (return 0)))
