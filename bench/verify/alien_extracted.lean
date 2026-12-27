-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AlienExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

def env_put (__xal_var_env : AVal) (__xal_var_k : AVal) (__xal_var_v : AVal) : AVal :=
  (if aTruth (aSymP __xal_var_k) then (aMapPut __xal_var_env __xal_var_k __xal_var_v) else __xal_var_env)

def env_get (__xal_var_env : AVal) (__xal_var_k : AVal) : AVal :=
  (if aTruth (aSymP __xal_var_k) then (aMapGet __xal_var_env __xal_var_k) else AVal.nil)

def opt_factor (__xal_var_expr : AVal) : AVal :=
  (if aTruth (if aTruth (aPairp __xal_var_expr) then (aEq (aCar __xal_var_expr) (AVal.sym "add")) else AVal.nil) then ((fun __xal_var_lhs __xal_var_rhs => (if aTruth (if aTruth (aPairp __xal_var_lhs) then (if aTruth (aEq (aCar __xal_var_lhs) (AVal.sym "mul")) then (if aTruth (aPairp __xal_var_rhs) then (aEq (aCar __xal_var_rhs) (AVal.sym "mul")) else AVal.nil) else AVal.nil) else AVal.nil) then ((fun __xal_var_a1 __xal_var_b __xal_var_a2 __xal_var_c => (if aTruth (aEqual __xal_var_a1 __xal_var_a2) then (aList [(AVal.sym "mul"), __xal_var_a1, (aList [(AVal.sym "add"), __xal_var_b, __xal_var_c])]) else __xal_var_expr)) (aCadr __xal_var_lhs) (aCar (aCddr __xal_var_lhs)) (aCadr __xal_var_rhs) (aCar (aCddr __xal_var_rhs))) else __xal_var_expr)) (aCadr __xal_var_expr) (aCar (aCddr __xal_var_expr))) else __xal_var_expr)

def opt_cancel (__xal_var_expr : AVal) : AVal :=
  (if aTruth (if aTruth (aPairp __xal_var_expr) then (aEq (aCar __xal_var_expr) (AVal.sym "sub")) else AVal.nil) then ((fun __xal_var_lhs __xal_var_y2 => (if aTruth (if aTruth (aPairp __xal_var_lhs) then (aEq (aCar __xal_var_lhs) (AVal.sym "add")) else AVal.nil) then ((fun __xal_var_x __xal_var_y1 => (if aTruth (aEqual __xal_var_y1 __xal_var_y2) then __xal_var_x else __xal_var_expr)) (aCadr __xal_var_lhs) (aCar (aCddr __xal_var_lhs))) else __xal_var_expr)) (aCadr __xal_var_expr) (aCar (aCddr __xal_var_expr))) else __xal_var_expr)

mutual
def pure_audit_list (fuel : Nat) (__xal_var_xs : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNull __xal_var_xs) then aTrue else (if aTruth (aPairp __xal_var_xs) then (if aTruth (pure_audit_expr fuel (aCar __xal_var_xs)) then (pure_audit_list fuel (aCdr __xal_var_xs)) else AVal.nil) else aTrue))

def pure_audit_binds (fuel : Nat) (__xal_var_binds : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNull __xal_var_binds) then aTrue else (if aTruth (aPairp __xal_var_binds) then (let __xal_var_b := (aCar __xal_var_binds); (if aTruth (if aTruth (if aTruth (aPairp __xal_var_b) then (aPairp (aCdr __xal_var_b)) else AVal.nil) then (pure_audit_expr fuel (aCadr __xal_var_b)) else aTrue) then (pure_audit_binds fuel (aCdr __xal_var_binds)) else AVal.nil)) else aTrue))

def pure_audit_cond (fuel : Nat) (__xal_var_clauses : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNull __xal_var_clauses) then aTrue else (if aTruth (aPairp __xal_var_clauses) then (if aTruth (pure_audit_list fuel (aCar __xal_var_clauses)) then (pure_audit_cond fuel (aCdr __xal_var_clauses)) else AVal.nil) else aTrue))

def pure_audit_case (fuel : Nat) (__xal_var_clauses : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNull __xal_var_clauses) then aTrue else (if aTruth (aPairp __xal_var_clauses) then (let __xal_var_cl := (aCar __xal_var_clauses); (if aTruth (if aTruth (aPairp __xal_var_cl) then (pure_audit_list fuel (aCdr __xal_var_cl)) else aTrue) then (pure_audit_case fuel (aCdr __xal_var_clauses)) else AVal.nil)) else aTrue))

def pure_audit_expr (fuel : Nat) (__xal_var_expr : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNot (aPairp __xal_var_expr)) then aTrue else (let __xal_var_hd := (aCar __xal_var_expr); (if aTruth (aEq __xal_var_hd (AVal.sym "quote")) then aTrue else (if aTruth (aEq __xal_var_hd (AVal.sym "defvar")) then AVal.nil else (if aTruth (aEq __xal_var_hd (AVal.sym "setq")) then AVal.nil else (if aTruth (let __xal_or := (aEq __xal_var_hd (AVal.sym "let")); if aTruth __xal_or then __xal_or else (aEq __xal_var_hd (AVal.sym "let*"))) then (if aTruth (pure_audit_binds fuel (aCadr __xal_var_expr)) then (pure_audit_list fuel (aCddr __xal_var_expr)) else AVal.nil) else (if aTruth (aEq __xal_var_hd (AVal.sym "cond")) then (pure_audit_cond fuel (aCdr __xal_var_expr)) else (if aTruth (aEq __xal_var_hd (AVal.sym "case")) then (if aTruth (pure_audit_expr fuel (aCadr __xal_var_expr)) then (pure_audit_case fuel (aCddr __xal_var_expr)) else AVal.nil) else (pure_audit_list fuel __xal_var_expr)))))))))

def eval_arith (fuel : Nat) (__xal_var_expr : AVal) (__xal_var_env : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNumP __xal_var_expr) then __xal_var_expr else (if aTruth (aNot (aPairp __xal_var_expr)) then AVal.nil else (let __xal_var_tag := (aCar __xal_var_expr); (if aTruth (aEq __xal_var_tag (AVal.sym "const")) then (aCadr __xal_var_expr) else (if aTruth (aEq __xal_var_tag (AVal.sym "var")) then (env_get __xal_var_env (aCadr __xal_var_expr)) else (if aTruth (aEq __xal_var_tag (AVal.sym "add")) then (aAdd (eval_arith fuel (aCadr __xal_var_expr) __xal_var_env) (eval_arith fuel (aCar (aCddr __xal_var_expr)) __xal_var_env)) else (if aTruth (aEq __xal_var_tag (AVal.sym "sub")) then (aSub (eval_arith fuel (aCadr __xal_var_expr) __xal_var_env) (eval_arith fuel (aCar (aCddr __xal_var_expr)) __xal_var_env)) else (if aTruth (aEq __xal_var_tag (AVal.sym "mul")) then (aMul (eval_arith fuel (aCadr __xal_var_expr) __xal_var_env) (eval_arith fuel (aCar (aCddr __xal_var_expr)) __xal_var_env)) else AVal.nil))))))))

def list_rev_acc (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (if aTruth (aNull __xal_var_xs) then __xal_var_acc else (list_rev_acc fuel (aCdr __xal_var_xs) (aCons (aCar __xal_var_xs) __xal_var_acc)))

end

def list_rev (fuel : Nat) (__xal_var_xs : AVal) : AVal :=
  (list_rev_acc fuel __xal_var_xs AVal.nil)

namespace AlienNative

-- [alien-lean --typed] omitted AlienExtracted.AlienNative.env_put: generic/variadic/untyped signature
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.env_get: generic/variadic/untyped signature
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.opt_factor: generic/variadic/untyped signature
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.opt_cancel: generic/variadic/untyped signature
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.eval_arith: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.list_rev_acc: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.pure_audit_list: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.pure_audit_binds: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.pure_audit_cond: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.pure_audit_case: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.pure_audit_expr: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AlienExtracted.AlienNative.list_rev: generic/variadic/untyped signature
end AlienNative

end AlienExtracted
