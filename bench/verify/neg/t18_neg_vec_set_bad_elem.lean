/-
Wave-T18D EXPECTED-FAILURE fixture: writing an invalid element `0` with `vec-set` into a `(vec Port)` must
FAIL the universal vector-element predicate `allVec isPort`. `bench/verify/run_verify.aln` runs this file
and fails `make verify` if Lean ever ACCEPTS it. Live `aAllVec` and `aVecSetChecked` verification is also
gated via `[PASS] t18-refcontainers-records-lean4` in `alien-lean --self-test`.
-/
inductive V where
  | nil : V
  | int : Int -> V
  | vec : List V -> V

def isPort : V -> Bool
  | V.int n => decide (1 ≤ n) && decide (n ≤ 65535)
  | _ => false

def allElems (P : V -> Bool) : List V -> Bool
  | [] => true
  | hd :: tl => P hd && allElems P tl

def allVec (P : V -> Bool) : V -> Bool
  | V.vec xs => allElems P xs
  | _ => false

def vecSet (v : V) (i : Nat) (x : V) : V :=
  match v with
  | V.vec xs => V.vec (xs.set i x)
  | _ => V.nil

-- Writing `0` into `(vec 80 443)` must fail `allVec isPort`.
theorem forged_vec_set_bad_elem :
    allVec isPort (vecSet (V.vec [V.int 80, V.int 443]) 0 (V.int 0)) = true := by
  decide
