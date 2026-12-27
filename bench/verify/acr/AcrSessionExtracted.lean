-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AcrSessionExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive Protocolstep where
  | protocolend : Protocolstep
  | protocolsend (label : AVal) (next : Int) : Protocolstep
  | protocolrecv (label : AVal) (next : Int) : Protocolstep
  | protocoloffer (left : Int) (right : Int) : Protocolstep
  | protocolselect (left : Int) (right : Int) : Protocolstep
  deriving Repr, DecidableEq

/-- Alien type: (capacity : Int) -> Int -/
def credit_batch (__xal_var_capacity : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_capacity) (aRet61 (aFxAdd (aFxDiv __xal_var_capacity (AVal.int 2)) (aFxAnd __xal_var_capacity (AVal.int 1)))))

def credit_batch_int (__xal_var_capacity : Int) : Int :=
  (aFxAddInt (aFxDivInt __xal_var_capacity 2) (aFxAndInt __xal_var_capacity 1))

@[simp] def credit_batch_typed (__xal_var_capacity : Int) : Int :=
  (aFxAddInt (aFxDivInt __xal_var_capacity 2) (aFxAndInt __xal_var_capacity 1))

/-- Alien type: (step : Protocolstep) -> Protocolstep -/
def dual_step (__xal_var_step : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_12:protocolstep:protocolend" __xal_v || aIsDataTag "__data_12:protocolstep:protocolsend" __xal_v || aIsDataTag "__data_12:protocolstep:protocolrecv" __xal_v || aIsDataTag "__data_12:protocolstep:protocoloffer" __xal_v || aIsDataTag "__data_12:protocolstep:protocolselect" __xal_v) __xal_var_step) __xal_var_step (let __xal_ret := (let __xal_m := __xal_var_step; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_12:protocolstep:protocolend")) (aUnmodelled "match:157-14-2316-2376041958-21018896-3999935752-3403688478" __xal_m)) then __xal_var_step else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_12:protocolstep:protocolsend")) (aUnmodelled "match:158-302-1735-2817522195-381605685-1089086469-1269955963" __xal_m)) then (let __xal_var_label := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_next := (aVecRef __xal_m (AVal.int 2)); (let __xg1 := __xal_var_label; let __xg2 := __xal_var_next; (aGuardTy (aIsSym __xg1) __xg1 (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_12:protocolstep:protocolrecv", __xg1, __xg2])))))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_12:protocolstep:protocolrecv")) (aUnmodelled "match:158-302-1155-3610856740-2298412626-852723964-233934868" __xal_m)) then (let __xal_var_label := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_next := (aVecRef __xal_m (AVal.int 2)); (let __xg1 := __xal_var_label; let __xg2 := __xal_var_next; (aGuardTy (aIsSym __xg1) __xg1 (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_12:protocolstep:protocolsend", __xg1, __xg2])))))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_12:protocolstep:protocoloffer")) (aUnmodelled "match:159-295-581-1750700749-3807876619-287298419-2055529285" __xal_m)) then (let __xal_var_left := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_right := (aVecRef __xal_m (AVal.int 2)); (let __xg1 := __xal_var_left; let __xg2 := __xal_var_right; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_12:protocolstep:protocolselect", __xg1, __xg2])))))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_12:protocolstep:protocolselect")) (aUnmodelled "match:160-294-8-1886281749-3460714839-2740826137-3098097973" __xal_m)) then (let __xal_var_left := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_right := (aVecRef __xal_m (AVal.int 2)); (let __xg1 := __xal_var_left; let __xg2 := __xal_var_right; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_12:protocolstep:protocoloffer", __xg1, __xg2])))))) else AVal.nil)))))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_12:protocolstep:protocolend" __xal_v || aIsDataTag "__data_12:protocolstep:protocolsend" __xal_v || aIsDataTag "__data_12:protocolstep:protocolrecv" __xal_v || aIsDataTag "__data_12:protocolstep:protocoloffer" __xal_v || aIsDataTag "__data_12:protocolstep:protocolselect" __xal_v) __xal_ret) __xal_ret __xal_ret)))

@[simp] def dual_step_typed (__xal_var_step : Protocolstep) : Protocolstep :=
  (match __xal_var_step with | .protocolend => __xal_var_step | .protocolsend __xal_var_label __xal_var_next => (Protocolstep.protocolrecv __xal_var_label __xal_var_next) | .protocolrecv __xal_var_label __xal_var_next => (Protocolstep.protocolsend __xal_var_label __xal_var_next) | .protocoloffer __xal_var_left __xal_var_right => (Protocolstep.protocolselect __xal_var_left __xal_var_right) | .protocolselect __xal_var_left __xal_var_right => (Protocolstep.protocoloffer __xal_var_left __xal_var_right))

/-- Alien type: (p : AVal) -> (i : Int) -> (n : Int) -> (acc : AVal) -> AVal -/
def dual_nodes (fuel : Nat) (__xal_var_p : AVal) (__xal_var_i : AVal) (__xal_var_n : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsVec __xal_var_p) __xal_var_p (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n) (aGuardTy (aIsVec __xal_var_acc) __xal_var_acc (let __xal_ret := (if aTruth (aFxGe __xal_var_i __xal_var_n) then __xal_var_acc else (dual_nodes fuel __xal_var_p (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n (aPut __xal_var_acc __xal_var_i (dual_step (aAt __xal_var_p __xal_var_i))))); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (p : AVal) -> AVal -/
def protocol_dual (fuel : Nat) (__xal_var_p : AVal) : AVal :=
  (aGuardTy (aIsVec __xal_var_p) __xal_var_p (let __xal_ret := (dual_nodes fuel __xal_var_p (AVal.int 0) (aLen __xal_var_p) __xal_var_p); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret)))

namespace AlienNative

def credit_batch (__xal_var_capacity : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Div (__xal_var_capacity) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61And (__xal_var_capacity) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: credit_batch outside total auto-bridge fragment]

-- [alien-lean --typed] omitted AcrSessionExtracted.AlienNative.dual_step: unsupported parameter or return type
-- [alien-lean --typed] omitted AcrSessionExtracted.AlienNative.dual_nodes: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted AcrSessionExtracted.AlienNative.protocol_dual: unsupported parameter or return type
end AlienNative

end AcrSessionExtracted
