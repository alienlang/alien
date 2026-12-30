;;; Driver for the realigned-buffer loop. Every expected result below is a literal precomputed
;;; constant, derived from the fixed assembly semantics and nothing the compiler under test
;;; computes: an expected value this compiler also evaluates could miscompile identically with
;;; the module and pass spuriously. Fixed assembly loads the loop count into the register
;;; its convention names and poisons the rest before the wrapper below reaches the register
;;; guard, and the module's own call lands in a fixed callee.
(extern-c g-loop ((n i64)) -> i64 "guard_s3_realigned_loop")
(extern-c at-residue ((pad i64) (fn (c-fn ((x i64)) -> i64)) (arg i64)) -> i64 "fwh_at_residue")
(extern-c sum-count () -> i64 "fwh_nk")

;; Literal realigned results for n = 0..5 with nk = 12 sums.
(def- want-12 ((n i64)) -> i64
  (cond
    ((= n 0) (return 78))
    ((= n 1) (return 6177942))
    ((= n 2) (return 270624916))
    ((= n 3) (return 7712871540))
    ((= n 4) (return 286640937467))
    (t (return 8012189967782))))

;; Literal realigned results for n = 0..5 with nk = 4 sums.
(def- want-4 ((n i64)) -> i64
  (cond
    ((= n 0) (return 10))
    ((= n 1) (return 922))
    ((= n 2) (return 33350))
    ((= n 3) (return 862768))
    ((= n 4) (return 34990077))
    (t (return 892892664))))

;; The expected result for n iterations and nk sums; -1 unless the case carries a known nk.
(def- want ((n i64) (nk i64)) -> i64
  (cond
    ((= nk 12) (return (call-leaf want-12 n)))
    ((= nk 4) (return (call-leaf want-4 n)))
    (t (return -1))))

;; The one-word leaf the residue caller can reach by address.
(def- loop ((n i64)) -> i64 (return (g-loop n)))

;; Four stack positions, each with every short iteration count.
(def run_tests () -> i64
  (let ((r i64 0) (n i64 0) (nk i64 (sum-count)))
    (while (< r 4)
      (set! n 0)
      (while (< n 6)
        (if (!= (at-residue (* r 16) (leaf-addr loop) n) (call-leaf want n nk)) (return (+ r 1)))
        (set! n (+ n 1)))
      (set! r (+ r 1)))
    (return 0)))
