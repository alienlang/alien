-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AcrHttpLineExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (s : List UInt8) -> (i : Int) -> (n : Int) -> Bool -/
def atom_loop (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_n : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_i __xal_var_n) then aTrue else (if aTruth (let __xal_var_b := (aCharCodeAt __xal_var_s __xal_var_i); (let __xal_or := (aFxLe __xal_var_b (AVal.int 32)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_b (AVal.int 127)))) then AVal.nil else (atom_loop fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n))))))

/-- Alien type: (s : List UInt8) -> Bool -/
def wire_atom_p (fuel : Nat) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (if aTruth (aStrP __xal_var_s) then (if aTruth (aFxGt (aLen __xal_var_s) (AVal.int 0)) then (atom_loop fuel __xal_var_s (AVal.int 0) (aLen __xal_var_s)) else AVal.nil) else AVal.nil))

namespace AlienNative

-- [alien-lean --typed] omitted AcrHttpLineExtracted.AlienNative.atom_loop: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted AcrHttpLineExtracted.AlienNative.wire_atom_p: unsupported body expression or callee
end AlienNative

end AcrHttpLineExtracted
