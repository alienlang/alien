;;; tests/ml/cpu/w23_pure_drivers/fuzz_driver.als -- Deterministic stand-in for the libFuzzer runtime:
;;;
;;;   driver RUNS MAX_LEN [SEED-FILE...]
;;;
;;; Runs every seed, then RUNS xorshift64 inputs (half random bytes, half byte mutations of a seed), and prints DRIVER_OK.
;;; Each input is a block of exactly its length. m14_w34_safety_safetensors_test.aln joins this file to prelude.als and links it
;;; with a harness of tests/ml/fuzz. Exit statuses: 2 usage, 4 unreadable seed, 5 failed initialization, 6 or 7 a nonzero
;;; result for a seed or a generated input.

(extern-leaf fuzz_init "LLVMFuzzerInitialize" ((argc i64) (argv i64)) -> i64)
(extern-leaf fuzz_one "LLVMFuzzerTestOneInput" ((data i64) (n i64)) -> i64)
(extern-leaf c_strtol "strtol" ((s i64) (end i64) (base i64)) -> i64)
(extern-leaf c_fopen "fopen" ((path i64) (mode i64)) -> i64)
(extern-leaf c_fread "fread" ((p i64) (size i64) (n i64) (f i64)) -> i64)
(extern-leaf c_fclose "fclose" ((f i64)) -> i64)

;; The first 65,536 bytes of a file, as a block whose first word is their number, or 0.
(def- read_seed ((path i64)) -> i64
  (let ((f i64 (call-leaf c_fopen path (call-leaf cstr (bytes "rb")))) (p i64 0))
    (if (= f 0) (return 0))
    (set! p (call-leaf raw 65544))
    (call-leaf st p (call-leaf c_fread (+ p 8) 1 65536 f))
    (call-leaf c_fclose f)
    (return p)))

;; Runs the n bytes at p from a block of their own. Returns the harness's result.
(def- run_copy ((p i64) (n i64)) -> i64
  (let ((from i64 (call-leaf mark)) (b i64 (call-leaf raw n)) (rc i64 0))
    (call-leaf c_memcpy b p n)
    (set! rc (call-leaf sx (call-leaf fuzz_one b n)))
    (call-leaf drop from)
    (return rc)))

;; Generates input number r into buf and returns its length. `seeds` holds n-seeds seed blocks.
(def- generate ((r i64) (buf i64) (max-len i64) (seeds i64) (n-seeds i64)) -> i64
  (let ((n i64 0) (s i64 0) (i i64 0) (v i64 0))
    (if (and (> n-seeds 0) (= (bit-and r 1) 1))
      (progn
        (set! s (call-leaf ld (+ seeds (* 8 (call-leaf below n-seeds)))))
        (set! n (call-leaf ld s))
        (call-leaf c_memcpy buf (+ s 8) n)
        (while (and (< i 4) (> n 0))
          (set! v (call-leaf rnd))
          (call-leaf stb (+ buf (call-leaf below n)) v)
          (set! i (+ i 1))))
      (progn
        (if (> max-len 0) (set! n (call-leaf below (+ max-len 1))))
        (while (< i n)
          (call-leaf stb (+ buf i) (call-leaf rnd))
          (set! i (+ i 1)))))
    (return n)))

(def fuzz_driver_main ((argc0 i64) (argv i64)) -> i64
  (let* ((argc i64 (call-leaf sx argc0)) (n i64 (- argc 3)) (runs i64 0) (max-len i64 0) (seeds i64 0) (buf i64 0) (i i64 0) (s i64 0) (e i64 0))
    (if (< argc 3) (return 2))
    (set! runs (call-leaf c_strtol (call-leaf ld (+ argv 8)) 0 10))
    (set! max-len (call-leaf c_strtol (call-leaf ld (+ argv 16)) 0 10))
    (if (!= (call-leaf sx (call-leaf fuzz_init (call-leaf w1 argc) (call-leaf q1 argv))) 0) (return 5))
    (set! seeds (call-leaf raw (* 8 n)))
    (while (< i n)
      (set! s (call-leaf read_seed (call-leaf ld (+ argv (* 8 (+ i 3))))))
      (if (= s 0) (return 4))
      (call-leaf st (+ seeds (* 8 i)) s)
      (if (!= (call-leaf run_copy (+ s 8) (call-leaf ld s)) 0) (return 6))
      (set! i (+ i 1)))
    (set! buf (call-leaf raw (+ max-len 65536)))
    (set! i 0)
    (while (< i runs)
      (if (!= (call-leaf run_copy buf (call-leaf generate i buf max-len seeds n)) 0) (return 7))
      (set! i (+ i 1)))
    (set! e (call-leaf appd (call-leaf app buf (bytes "DRIVER_OK seeds=")) n))
    (set! e (call-leaf appd (call-leaf app e (bytes " runs=")) runs))
    (call-leaf emit 1 buf (call-leaf app e (bytes "\n")))
    (call-leaf drop 0)
    (return 0)))
