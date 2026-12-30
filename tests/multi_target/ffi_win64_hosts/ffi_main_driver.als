;;; Driver for the stack and FFI module. Every call that takes an argument goes through a
;;; fixed-assembly caller in ffi_callers, which loads that call's literals and addresses
;;; into the registers its convention names before it reaches the register guard. A guard
;;; alone would forward whatever this compiler placed, so the compiler would sit on both
;;; sides of an argument it has to place and a symmetric register swap would go unseen. The
;;; residue cases keep their own anchor, since fixed assembly loads their one argument and
;;; poisons the rest, and a call with no arguments needs neither.
(extern-c g-overaligned ((v i64)) -> i64 "guard_s3_overaligned")
(extern-c g-clash ((v i64)) -> i64 "guard_s3_clash_4080")
(extern-c call-ptr-table () -> i64 "fwh_call_ptr_table")
(extern-c call-leaf-fp () -> f64 "fwh_call_leaf_fp")
(extern-c call-node () -> i64 "fwh_call_node_cb")
(extern-c call-param-diff-a () -> i64 "fwh_call_param_diff_a")
(extern-c call-param-diff-b () -> i64 "fwh_call_param_diff_b")
(extern-c call-param-diff-c () -> i64 "fwh_call_param_diff_c")
(extern-c call-let-star () -> i64 "fwh_call_let_star")
(extern-c call-par-swap () -> i64 "fwh_call_par_swap")
(extern-c g-nested () -> i64 "guard_s3_nested_let_slots")
(extern-c call-cptr-out () -> i64 "fwh_call_cptr_out")
(extern-c call-spill-i32 () -> i64 "fwh_call_spill_i32")
(extern-c call-af-put-a () -> i64 "fwh_call_af_put_a")
(extern-c call-af-put-b () -> i64 "fwh_call_af_put_b")
(extern-c call-cb-multi () -> i64 "fwh_call_cb_multi")
(extern-c call-bor-fn () -> i64 "fwh_call_bor_fn")
(extern-c call-wide20 () -> f64 "fwh_call_wide20")
(extern-c at-residue ((pad i64) (fn (c-fn ((x i64)) -> i64)) (arg i64)) -> i64 "fwh_at_residue")
(extern-c run-traps () -> i64 "fwh_run_traps")

;; One-word leaves the residue caller can reach by address.
(def- overaligned ((v i64)) -> i64 (return (g-overaligned v)))
(def- clash ((v i64)) -> i64 (return (g-clash v)))

;; Every known answer of the module, then the trap cases where the host has them.
(def run_tests () -> i64
  (let ((r i64 0))
    (while (< r 4)
      (if (!= (at-residue (* r 16) (leaf-addr overaligned) 10) 355) (return (+ 10 r)))
      (if (!= (at-residue (* r 16) (leaf-addr clash) 42) 142) (return (+ 20 r)))
      (set! r (+ r 1))))
  (if (!= (call-ptr-table) 537) (return 30))
  ;; The float checks state the range they accept rather than the faults they refuse,
  ;; because a NaN is neither below a bound nor above one and would pass the other form.
  (let ((fr f64 (call-leaf-fp)))
    (if (not (and (= (f64-ge fr 26.249) 1) (= (f64-le fr 26.251) 1))) (return 31)))
  (if (!= (call-node) 40) (return 32))
  (if (or (!= (call-param-diff-a) 5)
        (!= (call-param-diff-b) -5)
        (!= (call-param-diff-c) 0))
    (return 33))
  ;; 2394.5 is 102.5 kept across the call beside 1211 of weighted integers and 1081 of
  ;; weighted floats, where each of the twenty arguments carries a weight of its own.
  (let ((wr f64 (call-wide20)))
    (if (not (and (= (f64-ge wr 2394.499) 1) (= (f64-le wr 2394.501) 1))) (return 34)))
  (if (!= (call-let-star) 21782) (return 35))
  (if (!= (call-par-swap) 2011) (return 36))
  (if (!= (g-nested) 12) (return 37))
  (if (!= (call-cptr-out) 42) (return 38))
  (if (!= (call-spill-i32) -123) (return 39))
  (if (or (!= (call-af-put-a) 77) (!= (call-af-put-b) 88)) (return 40))
  (if (!= (call-cb-multi) 63) (return 41))
  (if (!= (call-bor-fn) 58) (return 42))
  (return (run-traps)))
