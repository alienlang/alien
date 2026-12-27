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

def atom_loop (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_i) (__xal_var_n))) then (true) else ((if ((let __xal_var_b := (_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((__xal_var_i).toInt)); (((_root_.AlienTypedPrelude.aFx61Le ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).toNat)))) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).toNat)))) ((_root_.Int64.ofInt ((127 : _root_.Int))))))))) then (false) else ((atom_loop __xal_fuel __xal_var_s (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int))))) __xal_var_n)))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def atom_loop]

def wire_atom_p (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (((_root_.AlienPrelude.aIsStr ((_root_.AlienTypedPrelude.aOfStr (__xal_var_s))))) && ((((_root_.AlienTypedPrelude.aFx61Gt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_s).size)))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((atom_loop fuel __xal_var_s (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_s).size))))))))

-- [unbridged: manual conditional AVal bridge required; reason: wire_atom_p outside total auto-bridge fragment]

end AlienNative

end AcrHttpLineExtracted
