/-
Wave-T18D EXPECTED-FAILURE fixture: passing a bad element `(list 80 0)` into `(list Port)` must FAIL the
universal list-element predicate `allList isPort`. `bench/verify/run_verify.aln` runs this file and fails
`make verify` if Lean ever ACCEPTS it. Live `aAllList` verification is also gated via
`[PASS] t18-refcontainers-records-lean4` in `alien-lean --self-test`.
-/
inductive V where
  | nil : V
  | int : Int -> V
  | pair : V -> V -> V

def isPort : V -> Bool
  | V.int n => decide (1 ≤ n) && decide (n ≤ 65535)
  | _ => false

def allList (P : V -> Bool) : V -> Bool
  | V.nil => true
  | V.pair hd tl => P hd && allList P tl
  | _ => false

-- Passing `(list 80 0)` to a `(list Port)` callee must fail `allList isPort`.
theorem forged_list_bad_elem :
    allList isPort (V.pair (V.int 80) (V.pair (V.int 0) V.nil)) = true := by
  decide
