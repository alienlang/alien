-- Proof-only static tactic pack for `alien-lean --typed` proofs.
-- Never imported by extracted files; restricted strictly to 4 static tactic macros.
import Init
import AlienPrelude
import AlienTypedPrelude

namespace AlienSimp

macro "alien_simp" : tactic =>
  `(tactic| (simp only [AlienTypedPrelude.alien_aGuard_true, AlienTypedPrelude.alien_aGuardTy_true,
    AlienTypedPrelude.alien_in61_of_bounds, AlienTypedPrelude.alien_ret61_of_bounds,
    AlienTypedPrelude.alien_isFix_of_bounds, AlienTypedPrelude.alien_aIsFix61_of_bounds,
    AlienTypedPrelude.aTruth_aOfBool, AlienTypedPrelude.aIn64_aOfI64,
    AlienTypedPrelude.aIn61_aOfU8, AlienTypedPrelude.aIn61_aOfI32,
    AlienTypedPrelude.aIn61_aOfU32, AlienTypedPrelude.aU64Val_eq_aOfU64,
    AlienTypedPrelude.aU64OfInt_aOfU64, AlienTypedPrelude.alien_u8Wrap_of_u8,
    AlienTypedPrelude.alien_i32Wrap_of_i32, AlienTypedPrelude.aOfList_nil,
    AlienTypedPrelude.aOfList_cons, AlienTypedPrelude.aU8ArrSet_size,
    AlienTypedPrelude.aI32ArrSet_size, AlienTypedPrelude.aI64ArrSet_size,
    AlienTypedPrelude.aU8VecLen_aOfU8Arr, AlienTypedPrelude.aI32VecLen_aOfI32Arr,
    AlienTypedPrelude.aI64VecLen_aOfI64Arr, AlienTypedPrelude.aVecLen_aOfBoxedVec,
    AlienTypedPrelude.aLen_aOfStr, AlienTypedPrelude.aLen_aOfU8Arr,
    AlienTypedPrelude.aLen_aOfI32Arr, AlienTypedPrelude.aLen_aOfI64Arr,
    AlienTypedPrelude.aLen_aOfBoxedVec, AlienTypedPrelude.aLen_aOfList,
    AlienTypedPrelude.aAdd_aOfInt, AlienTypedPrelude.aSub_aOfInt,
    AlienTypedPrelude.aMul_aOfInt, AlienTypedPrelude.aLt_aOfInt,
    AlienTypedPrelude.aGt_aOfInt, AlienTypedPrelude.aLe_aOfInt,
    AlienTypedPrelude.aGe_aOfInt, AlienTypedPrelude.aNumEq_aOfInt,
    AlienTypedPrelude.aNot_aOfBool, AlienTypedPrelude.aCons_aOfPair,
    AlienTypedPrelude.aCar_aOfPair, AlienTypedPrelude.aCdr_aOfPair,
    AlienTypedPrelude.aCar_aOfList_cons, AlienTypedPrelude.aCdr_aOfList_cons,
    AlienTypedPrelude.aNull_aOfList_nil, AlienTypedPrelude.aNull_aOfList_cons,
    AlienTypedPrelude.aU64_aOfU64, AlienTypedPrelude.aU64ToI64_aOfU64,
    AlienTypedPrelude.aU64Not_aOfU64, AlienTypedPrelude.aU64Bswap_aOfU64,
    AlienTypedPrelude.aU64Add_aOfU64, AlienTypedPrelude.aU64Sub_aOfU64,
    AlienTypedPrelude.aU64Mul_aOfU64, AlienTypedPrelude.aU64MulHi_aOfU64,
    AlienTypedPrelude.aU64AddCarry_aOfU64, AlienTypedPrelude.aU64SubBorrow_aOfU64,
    AlienTypedPrelude.aU64And_aOfU64, AlienTypedPrelude.aU64Or_aOfU64,
    AlienTypedPrelude.aU64Xor_aOfU64, AlienTypedPrelude.aU64Shl_aOfU64,
    AlienTypedPrelude.aU64Shr_aOfU64, AlienTypedPrelude.aU64Sar_aOfU64,
    AlienTypedPrelude.aU64Rotl_aOfU64, AlienTypedPrelude.aU64Rotr_aOfU64,
    AlienTypedPrelude.aU64Eq_aOfU64, AlienTypedPrelude.aU64Lt_aOfU64,
    AlienTypedPrelude.aU64Le_aOfU64, AlienTypedPrelude.aU64Gt_aOfU64,
    AlienTypedPrelude.aU64Ge_aOfU64, AlienTypedPrelude.aI64Popcnt_aOfU64,
    AlienTypedPrelude.aI64Ctz_aOfU64, AlienTypedPrelude.aI64Clz_aOfU64,
    AlienTypedPrelude.alien_nat_fold_zero, AlienTypedPrelude.alien_nat_fold_succ,
    AlienTypedPrelude.aIsTuple_aOfTuple1, AlienTypedPrelude.aIsTuple_aOfTuple2,
    AlienTypedPrelude.aIsTuple_aOfTuple3, AlienTypedPrelude.aIsTuple_aOfTuple4,
    AlienTypedPrelude.aIsOpt_aOfOpt_none, AlienTypedPrelude.aIsRawStruct_of_rawStruct,
    AlienTypedPrelude.aIsBoxedStruct_of_vec]))

macro "alien_simp_all" : tactic =>
  `(tactic| (simp_all only [AlienTypedPrelude.alien_aGuard_true, AlienTypedPrelude.alien_aGuardTy_true,
    AlienTypedPrelude.alien_in61_of_bounds, AlienTypedPrelude.alien_ret61_of_bounds,
    AlienTypedPrelude.alien_isFix_of_bounds, AlienTypedPrelude.alien_aIsFix61_of_bounds,
    AlienTypedPrelude.aTruth_aOfBool, AlienTypedPrelude.aIn64_aOfI64,
    AlienTypedPrelude.aIn61_aOfU8, AlienTypedPrelude.aIn61_aOfI32,
    AlienTypedPrelude.aIn61_aOfU32, AlienTypedPrelude.aU64Val_eq_aOfU64,
    AlienTypedPrelude.aU64OfInt_aOfU64, AlienTypedPrelude.alien_u8Wrap_of_u8,
    AlienTypedPrelude.alien_i32Wrap_of_i32, AlienTypedPrelude.aOfList_nil,
    AlienTypedPrelude.aOfList_cons, AlienTypedPrelude.aU8ArrSet_size,
    AlienTypedPrelude.aI32ArrSet_size, AlienTypedPrelude.aI64ArrSet_size,
    AlienTypedPrelude.aU8VecLen_aOfU8Arr, AlienTypedPrelude.aI32VecLen_aOfI32Arr,
    AlienTypedPrelude.aI64VecLen_aOfI64Arr, AlienTypedPrelude.aVecLen_aOfBoxedVec,
    AlienTypedPrelude.aLen_aOfStr, AlienTypedPrelude.aLen_aOfU8Arr,
    AlienTypedPrelude.aLen_aOfI32Arr, AlienTypedPrelude.aLen_aOfI64Arr,
    AlienTypedPrelude.aLen_aOfBoxedVec, AlienTypedPrelude.aLen_aOfList,
    AlienTypedPrelude.aAdd_aOfInt, AlienTypedPrelude.aSub_aOfInt,
    AlienTypedPrelude.aMul_aOfInt, AlienTypedPrelude.aLt_aOfInt,
    AlienTypedPrelude.aGt_aOfInt, AlienTypedPrelude.aLe_aOfInt,
    AlienTypedPrelude.aGe_aOfInt, AlienTypedPrelude.aNumEq_aOfInt,
    AlienTypedPrelude.aNot_aOfBool, AlienTypedPrelude.aCons_aOfPair,
    AlienTypedPrelude.aCar_aOfPair, AlienTypedPrelude.aCdr_aOfPair,
    AlienTypedPrelude.aCar_aOfList_cons, AlienTypedPrelude.aCdr_aOfList_cons,
    AlienTypedPrelude.aNull_aOfList_nil, AlienTypedPrelude.aNull_aOfList_cons,
    AlienTypedPrelude.aU64_aOfU64, AlienTypedPrelude.aU64ToI64_aOfU64,
    AlienTypedPrelude.aU64Not_aOfU64, AlienTypedPrelude.aU64Bswap_aOfU64,
    AlienTypedPrelude.aU64Add_aOfU64, AlienTypedPrelude.aU64Sub_aOfU64,
    AlienTypedPrelude.aU64Mul_aOfU64, AlienTypedPrelude.aU64MulHi_aOfU64,
    AlienTypedPrelude.aU64AddCarry_aOfU64, AlienTypedPrelude.aU64SubBorrow_aOfU64,
    AlienTypedPrelude.aU64And_aOfU64, AlienTypedPrelude.aU64Or_aOfU64,
    AlienTypedPrelude.aU64Xor_aOfU64, AlienTypedPrelude.aU64Shl_aOfU64,
    AlienTypedPrelude.aU64Shr_aOfU64, AlienTypedPrelude.aU64Sar_aOfU64,
    AlienTypedPrelude.aU64Rotl_aOfU64, AlienTypedPrelude.aU64Rotr_aOfU64,
    AlienTypedPrelude.aU64Eq_aOfU64, AlienTypedPrelude.aU64Lt_aOfU64,
    AlienTypedPrelude.aU64Le_aOfU64, AlienTypedPrelude.aU64Gt_aOfU64,
    AlienTypedPrelude.aU64Ge_aOfU64, AlienTypedPrelude.aI64Popcnt_aOfU64,
    AlienTypedPrelude.aI64Ctz_aOfU64, AlienTypedPrelude.aI64Clz_aOfU64,
    AlienTypedPrelude.alien_nat_fold_zero, AlienTypedPrelude.alien_nat_fold_succ,
    AlienTypedPrelude.aIsTuple_aOfTuple1, AlienTypedPrelude.aIsTuple_aOfTuple2,
    AlienTypedPrelude.aIsTuple_aOfTuple3, AlienTypedPrelude.aIsTuple_aOfTuple4,
    AlienTypedPrelude.aIsOpt_aOfOpt_none, AlienTypedPrelude.aIsRawStruct_of_rawStruct,
    AlienTypedPrelude.aIsBoxedStruct_of_vec, and_self, true_and, and_true]))

macro "alien_omega" : tactic =>
  `(tactic| ((try alien_simp_all); first | done | omega | (constructor <;> omega)))

macro "alien_bounds" : tactic =>
  `(tactic| ((try simp only [AlienTypedPrelude.alienInFix61, AlienTypedPrelude.alienInFix61I64,
    AlienPrelude.aFxHalf, AlienPrelude.aFxModVal, AlienTypedPrelude.aU8ArrSet_size,
    AlienTypedPrelude.aI32ArrSet_size, AlienTypedPrelude.aI64ArrSet_size,
    Int.ofNat_eq_natCast] at *); (try alien_simp_all); first | done | omega | (constructor <;> omega)))

end AlienSimp
