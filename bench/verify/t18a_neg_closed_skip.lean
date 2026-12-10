/-
Wave-T18 Pillar A EXPECTED-FAILURE fixture (docs/WAVE-T18-DESIGN.md section 12.2): a closed record pattern that skips a required key must never match a value of the closed record (record (:a i64) (:b i64)): (match r ((record (:a x)) 1) ((record (:a x) (:b y)) 2)) on {:a 1 :b 2} is 2, never 1.
bench/verify/run_verify.aln runs this file and fails `make verify` if Lean ever ACCEPTS it. The model mirrors the
untyped AVal emission of alien-lean for record and type patterns (aMapHasB, aMapGet, aMapLenN, aIsFix61). The
real prelude and the code alien-lean emits are gated separately: run_verify.aln requires `[PASS]
t18a-patterns-lean4` from `alien-lean --self-test`, whose kernel negatives refute the same claims live.
-/
inductive V where
  | nil : V
  | int : Int -> V
  | sym : String -> V
  | map : List (V × V) -> V
  | err : String -> V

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

-- aMapP / aMapHasB / aMapGet / aMapLenN / aIsErr / aIsInt and the existing prelude predicate aIsFix61.
def isMap : V -> Bool | V.map _ => true | _ => false
def hasB : V -> V -> Bool | V.map kvs, k => hasList k kvs | _, _ => false
def get : V -> V -> V | V.map kvs, k => getList k kvs | _, _ => V.nil
def lenN : V -> Nat | V.map kvs => kvs.length | _ => 0
def isErr : V -> Bool | V.err _ => true | _ => false
def isInt : V -> Bool | V.int _ => true | _ => false
def aIsFix61 : V -> V
  | V.int n => if decide (-1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975) then V.sym "t" else V.nil
  | _ => V.nil
def truth : V -> Bool | V.nil => false | _ => true
-- Result observers (V nests a list, so it has no derived DecidableEq; claims compare through Bool observers).
def isIntV (n : Int) : V -> Bool | V.int m => decide (m = n) | _ => false
def isSymV (s : String) : V -> Bool | V.sym t => decide (t = s) | _ => false
def cnt (v : V) (ks : List V) : Nat := (ks.map (fun k => if hasB v k then 1 else 0)).foldl (· + ·) 0

-- (match r ((record (:a x)) 1) ((record (:a x) (:b y)) 2)): closed patterns compare the length to the listed
-- present keys, so the first arm cannot match a map that also holds :b.
def cr (r : V) : V :=
  if isMap r && hasB r (V.sym ":a") && decide (lenN r = cnt r [V.sym ":a"]) then V.int 1
  else if isMap r && hasB r (V.sym ":a") && hasB r (V.sym ":b") && decide (lenN r = cnt r [V.sym ":a", V.sym ":b"]) then V.int 2
  else V.err "Match failure"

theorem t18a_neg_closed_skip : isIntV 1 (cr (V.map [(V.sym ":a", V.int 1), (V.sym ":b", V.int 2)])) = true := by decide
