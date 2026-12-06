/-
Wave-T18D EXPECTED-FAILURE fixture: passing `:port 0` into a refined record `(record (:host str) (:port Port))`
must FAIL its refined record predicate `isRecRef`. `bench/verify/run_verify.aln` runs this file and fails
`make verify` if Lean ever ACCEPTS it. The live `alien-lean` extractor and `aIsRecRef_<h>` predicates are
gated alongside this fixture via `[PASS] t18-refcontainers-records-lean4` in `alien-lean --self-test`.
-/
inductive V where
  | nil : V
  | int : Int -> V
  | str : String -> V
  | sym : String -> V
  | map : List (V × V) -> V

def keyEq : V -> V -> Bool
  | V.sym a, V.sym b => decide (a = b)
  | V.int a, V.int b => decide (a = b)
  | _, _ => false

def hasList (k : V) : List (V × V) -> Bool
  | [] => false
  | (k1, _) :: rest => keyEq k k1 || hasList k rest

def getList (k : V) : List (V × V) -> V
  | [] => V.nil
  | (k1, v) :: rest => if keyEq k k1 then v else getList k rest

def noDup : List (V × V) -> Bool
  | [] => true
  | (k, _) :: rest => !(hasList k rest) && noDup rest

def isStr : V -> Bool
  | V.str _ => true
  | _ => false

def isPort : V -> Bool
  | V.int n => decide (1 ≤ n) && decide (n ≤ 65535)
  | _ => false

def isRecRef : V -> Bool
  | V.map kvs =>
    noDup kvs && hasList (V.sym ":host") kvs && isStr (getList (V.sym ":host") kvs)
      && hasList (V.sym ":port") kvs && isPort (getList (V.sym ":port") kvs)
      && decide (kvs.length = 2)
  | _ => false

-- Forged call argument `(map ':host "h" ':port 0)`: must fail `isRecRef`.
theorem forged_port_zero :
    isRecRef (V.map [(V.sym ":host", V.str "h"), (V.sym ":port", V.int 0)]) = true := by
  decide
