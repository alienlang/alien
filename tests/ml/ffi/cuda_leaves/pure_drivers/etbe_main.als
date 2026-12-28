;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_main.als -- Main part of the ETBE driver.
;;; Usage: etbe-frames DIR N CASES [CASE]. CASES is a file with the requests of one case per line, and N the number of seeded runs
;;; of each. The program prints the digests of every case and runs the checks, or prints the trace of case number CASE.

(extern-leaf c_key_create "pthread_key_create" ((k i64) (dtor i64)) -> i64)
(extern-leaf c_signal "signal" ((sig i64) (handler i64)) -> i64)
(extern-leaf c_getpid "getpid" () -> i64)
(extern-leaf c_fopen "fopen" ((path i64) (mode i64)) -> i64)
(extern-leaf c_fread "fread" ((p i64) (w i64) (n i64) (f i64)) -> i64)
(extern-leaf c_fclose "fclose" ((f i64)) -> i64)

;; ---- Setup ----

;; Read the cases and note where each line starts.
(def- load_cases ((path i64)) -> i64
  (let ((mode i64 (call-leaf cstr (bytes "rb"))) (f i64 0) (b i64 (call-leaf zalloc 65536)) (n i64 0) (i i64 0) (k i64 0) (from i64 0))
    (set! f (call-leaf c_fopen path mode))
    (if (= f 0) (call-leaf die (bytes "cannot open the cases")))
    (set! n (call-leaf c_fread b 1 65535 f))
    (call-leaf c_fclose f)
    (call-leaf c_free mode)
    (while (< i n)
      (if (= (call-leaf ld8 (+ b i)) 10)
        (progn
          (if (>= k 128) (call-leaf die (bytes "too many cases")))
          (call-leaf st8 (+ b i) 0)
          (call-leaf gset (+ (offsetof G case_at) (* k 8)) (+ b from))
          (set! k (+ k 1))
          (set! from (+ i 1))))
      (set! i (+ i 1)))
    (if (or (= k 0) (!= from n)) (call-leaf die (bytes "cases without a last line")))
    (call-leaf gset (offsetof G ncase) k)
    (return (call-leaf gset (offsetof G cases) b))))
;; The snapshot file: DIR/etbe_frames_PID.bin.
(def- set_path ((dir i64)) -> i64
  (let ((p i64 (call-leaf gat (offsetof G path))) (n i64 (call-leaf c_strlen dir)))
    (if (> n 120) (call-leaf die (bytes "directory name too long")))
    (call-leaf c_memcpy p dir n)
    (call-leaf put_cstr (+ p n) (bytes "/etbe_frames_"))
    (call-leaf tok_u 0 (call-leaf c_int (call-leaf c_getpid)))
    (call-leaf c_memcpy (+ p (+ n 13)) (call-leaf tok 0) (call-leaf c_strlen (call-leaf tok 0)))
    (set! n (+ n (+ 13 (call-leaf c_strlen (call-leaf tok 0)))))
    (return (call-leaf put_cstr (+ p n) (bytes ".bin")))))
(def- set_up ((dir i64) (n i64) (cases i64)) -> i64
  (let ((key i64 (call-leaf zalloc 8)))
    (call-leaf gset (offsetof G main_thread) (call-leaf c_pthread_self))
    (if (!= (call-leaf c_int (call-leaf c_key_create key 0)) 0) (call-leaf die (bytes "pthread_key_create")))
    (call-leaf gset (offsetof G clock_key) (call-leaf ld64 key))
    (call-leaf c_free key)
    (call-leaf c_signal 25 1) ; SIGXFSZ is ignored, so that a write past the file limit fails instead
    (call-leaf gset (offsetof G st) (call-leaf zalloc (call-leaf state_size)))
    (call-leaf gset (offsetof G ptx) (call-leaf symbol (bytes "etbe_ptx")))
    (call-leaf gset (offsetof G groups) (call-leaf symbol (bytes "etbe_groups")))
    (call-leaf gset (offsetof G sweep) n)
    (call-leaf set_path dir)
    (return (call-leaf load_cases cases))))

;; ---- All runs of a case ----

;; Words after the verb of the last request, at most 26.
(def- last_words ((c i64)) -> i64
  (let ((p i64 c) (n i64 0))
    (while (!= (call-leaf ld8 c) 0) (if (= (call-leaf ld8 c) 59) (set! p (+ c 1))) (set! c (+ c 1)))
    (while (= (call-leaf ld8 p) 32) (set! p (+ p 1)))
    (while (!= (call-leaf ld8 p) 0) (if (= (call-leaf ld8 p) 32) (set! n (+ n 1))) (set! p (+ p 1)))
    (return (if (> n 26) 26 n))))
;; As written, in a capture, with each driver call and each allocation failing, with each lookup returning nothing, with seeded
;; changes, and with each word at each bound.
(def- trace_case ((c i64) (n i64)) -> i64
  (let ((calls i64 0) (allocs i64 0) (k i64 1) (last i64 0))
    (call-leaf run_case c 0 0 0 0)
    (set! calls (call-leaf gget (offsetof G calls)))
    (set! allocs (call-leaf gget (offsetof G allocs)))
    (if (> n 1)
      (progn
        (while (<= k calls) (call-leaf run_case c 0 k 0 0) (set! k (+ k 1)))
        (set! k 1)
        (while (and (<= k calls) (<= k (+ 1 (call-leaf kernels))))
          (call-leaf gset (offsetof G null_at) k)
          (call-leaf run_case c 0 0 0 0)
          (set! k (+ k 1)))
        (call-leaf gset (offsetof G null_at) 0)
        (set! k 1)
        (while (<= k allocs) (call-leaf run_case c 0 0 k 0) (set! k (+ k 1)))))
    (call-leaf run_case c 0 0 0 1)
    (set! allocs (call-leaf gget (offsetof G allocs)))
    (set! k 1)
    (if (> n 1) (while (<= k allocs) (call-leaf run_case c 0 0 k 1) (set! k (+ k 1))))
    (set! k 1)
    (while (< k n) (call-leaf run_case c k 0 0 0) (set! k (+ k 1)))
    (if (> n 1)
      (progn
        (set! last (+ n (* 31 (call-leaf last_words c))))
        (while (< k last) (call-leaf run_case c k 0 0 0) (set! k (+ k 1)))))
    (return 0)))

;; Print sixteen digits.
(def- print_x16 ((v i64)) -> i64
  (let ((i i64 60) (d i64 0))
    (while (>= i 0)
      (set! d (bit-and (shr v i) 15))
      (call-leaf show (+ d (if (< d 10) 48 87)))
      (set! i (- i 4)))
    (return 0)))
(def- print_digests () -> i64
  (call-leaf gset (offsetof G print) 1)
  (call-leaf print_x16 (call-leaf gget (offsetof G h)))
  (if (= (call-leaf fp_digest) 1) (progn (call-leaf show 32) (call-leaf print_x16 (call-leaf gget (offsetof G fh)))))
  (call-leaf show 10)
  (call-leaf flush_out)
  (return (call-leaf gset (offsetof G print) 0)))

;; Every kernel must have been launched by an unmodified request. Returns 1 when one was not.
(def- unused_kernels () -> i64
  (let ((i i64 0) (bad i64 0) (k i64 0) (n i64 (call-leaf gget (offsetof G nfn))))
    (while (< i n)
      (set! k (call-leaf gget (+ (offsetof G fns) (* i 8))))
      (if (= (call-leaf ld64 (+ k (offsetof Kernel used))) 0)
        (progn
          (call-leaf complain (call-leaf cstr (bytes "kernel never launched: ")))
          (call-leaf c_write 2 k (call-leaf c_strlen k))
          (call-leaf complain (call-leaf cstr (bytes "\n")))
          (set! bad 1)))
      (set! i (+ i 1)))
    (return bad)))
(def- tear_down () -> i64
  (let ((i i64 0))
    (while (< i (call-leaf gget (offsetof G nfn))) (call-leaf c_free (call-leaf gget (+ (offsetof G fns) (* i 8)))) (set! i (+ i 1)))
    (call-leaf c_free (call-leaf st_64 (call-leaf st_streams_state)))
    (call-leaf c_free (call-leaf gget (offsetof G st)))
    (return (call-leaf c_free (call-leaf gget (offsetof G cases))))))

(def etbe_main ((argc i64) (argv i64)) -> i64
  (let ((only i64 -1) (n i64 0) (c i64 0) (bad i64 0))
    (set! argc (call-leaf c_int argc))
    (if (or (< argc 4) (> argc 5)) (call-leaf die (bytes "usage: etbe-frames DIR N CASES [CASE]")))
    (set! n (call-leaf c_int (call-leaf c_atoi (call-leaf ld64 (+ argv 16)))))
    (if (= argc 5) (set! only (call-leaf c_int (call-leaf c_atoi (call-leaf ld64 (+ argv 32))))))
    (call-leaf set_up (call-leaf ld64 (+ argv 8)) n (call-leaf ld64 (+ argv 24)))
    (while (< c (call-leaf gget (offsetof G ncase)))
      (if (or (< only 0) (= only c))
        (progn
          (call-leaf gset (offsetof G h) 0xcbf29ce484222325)
          (call-leaf gset (offsetof G fh) 0xcbf29ce484222325)
          (call-leaf gset (offsetof G rng) (call-leaf c_uint (+ 0x9e3779b9 (* c 7919))))
          (call-leaf gset (offsetof G print) (if (>= only 0) 1 0))
          (call-leaf trace_case (call-leaf gget (+ (offsetof G case_at) (* c 8))) n)
          (call-leaf print_digests)))
      (set! c (+ c 1)))
    (if (< only 0) (progn (call-leaf run_checks) (set! bad (call-leaf unused_kernels))))
    (call-leaf tear_down)
    (return bad)))
