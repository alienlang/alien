/-
Wave-T18D EXPECTED-FAILURE fixture: assuming an unknown extra key `:extra` is absent on an open record
`(record (:host str) (:port i64) &open)` must be REFUTED by Lean because `&open` records omit the exact
length conjunct and admit arbitrary extra keys. `bench/verify/run_verify.aln` fails `make verify` if Lean
ever ACCEPTS this file. Live `aIsRec_<h>` open-record verification is also gated via
`[PASS] t18-refcontainers-records-lean4` in `alien-lean --self-test`.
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

def isInt : V -> Bool
  | V.int _ => true
  | _ => false

-- Open record `(record (:host str) (:port i64) &open)`: NO exact length conjunct.
def isOpenRec : V -> Bool
  | V.map kvs =>
    noDup kvs && hasList (V.sym ":host") kvs && isStr (getList (V.sym ":host") kvs)
      && hasList (V.sym ":port") kvs && isInt (getList (V.sym ":port") kvs)
  | _ => false

def openWithExtra : V :=
  V.map [(V.sym ":host", V.str "h"), (V.sym ":port", V.int 80), (V.sym ":extra", V.int 99)]

-- Assuming `:extra` is absent on an `&open` record is false on `openWithExtra` and must be refuted.
theorem forged_open_extra_absent :
    (!(isOpenRec openWithExtra) || !(hasList (V.sym ":extra") [(V.sym ":host", V.str "h"), (V.sym ":port", V.int 80), (V.sym ":extra", V.int 99)])) = true := by
  decide
