/-
Wave-T15 EXPECTED-FAILURE fixture (docs/WAVE-T15-DESIGN.md section 6.1): a map carrying an extra key :x against the closed record (record (:host i64) (:port i64))
must FAIL its record predicate. bench/verify/run_verify.aln runs this file and fails `make verify` if Lean
ever ACCEPTS it. The model mirrors alien-lean's association-list map predicates (aMapHasB, aMapNoDup,
aMapLenN) for the record (record (:host i64) (:port i64)) and its open variant. The real prelude and the
predicates alien-lean emits are gated separately: run_verify.aln requires `[PASS] t15-traits-records-lean4`
from `alien-lean --self-test`, whose kernel negatives refute the same three values against live `aIsRec_<h>`.
-/
inductive V where
  | nil : V
  | int : Int -> V
  | sym : String -> V
  | map : List (V × V) -> V

def keyEq : V -> V -> Bool
  | V.sym a, V.sym b => decide (a = b)
  | V.int a, V.int b => decide (a = b)
  | _, _ => false

def hasList (k : V) : List (V × V) -> Bool
  | [] => false
  | (k', _) :: rest => keyEq k k' || hasList k rest

def getList (k : V) : List (V × V) -> V
  | [] => V.nil
  | (k', v) :: rest => if keyEq k k' then v else getList k rest

def noDup : List (V × V) -> Bool
  | [] => true
  | (k, _) :: rest => !(hasList k rest) && noDup rest

def isInt : V -> Bool
  | V.int _ => true
  | _ => false

-- Closed record (record (:host i64) (:port i64)): map, no duplicate keys, both keys present with their
-- field guards, and the exact entry count.
def isRec : V -> Bool
  | V.map kvs => noDup kvs && hasList (V.sym ":host") kvs && isInt (getList (V.sym ":host") kvs)
                 && hasList (V.sym ":port") kvs && isInt (getList (V.sym ":port") kvs) && decide (kvs.length = 2)
  | _ => false

-- Open record (record (:host i64) &open): no exactness conjunct, so only aMapNoDup rejects a duplicate key.
def isRecOpen : V -> Bool
  | V.map kvs => noDup kvs && hasList (V.sym ":host") kvs && isInt (getList (V.sym ":host") kvs)
  | _ => false

theorem t15_neg_extra : isRec (V.map [(V.sym ":host", V.int 1), (V.sym ":port", V.int 2), (V.sym ":x", V.int 3)]) = true := by decide
