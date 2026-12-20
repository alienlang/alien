-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace ZstdFrameExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

inductive ResultOption (a : Type) where
  | result_none : ResultOption a
  | result_some (val : a) : ResultOption a
  deriving Repr, DecidableEq

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

inductive CompressOutputDecodefault where
  | compress_output_outputlimit : CompressOutputDecodefault
  | compress_output_worklimit : CompressOutputDecodefault
  | compress_output_unsupported (reason : List UInt8) : CompressOutputDecodefault
  deriving Repr, DecidableEq

inductive CompressOutputStep (a : Type) where
  | compress_output_sequence (state : a) (source : List UInt8) (start : Int) (length : Int) (distance : Int) (match_length : Int) : CompressOutputStep a
  | compress_output_done (next : Int) : CompressOutputStep a
  | compress_output_fail (message : List UInt8) : CompressOutputStep a
  | compress_output_stop (fault : CompressOutputDecodefault) : CompressOutputStep a
  deriving Repr, DecidableEq

inductive CompressOutputEmit where
  | compress_output_decoded (output : List UInt8) (next : Int) : CompressOutputEmit
  | compress_output_invalid (message : List UInt8) : CompressOutputEmit
  deriving Repr, DecidableEq

inductive CompressOutputBudgetemit where
  | compress_output_bdecoded (output : List UInt8) (next : Int) : CompressOutputBudgetemit
  | compress_output_binvalid (message : List UInt8) : CompressOutputBudgetemit
  | compress_output_stopped (fault : CompressOutputDecodefault) : CompressOutputBudgetemit
  deriving Repr, DecidableEq

structure ZstdFseFse where
  log : Int
  tab : List Int
  deriving Repr, DecidableEq

@[simp] def zstd_fse_make_fse (__xal_var_log : AVal) (__xal_var_tab : AVal) : AVal := (aGuard (aIn61 __xal_var_log) (aGuardTy (aIsI64Vec __xal_var_tab) __xal_var_tab (AVal.vec [AVal.sym "__struct_zstd_fse/fse", __xal_var_log, __xal_var_tab])))
@[simp] def zstd_fse_fse_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_fse/fse", _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_fse_fse_log (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_fse_fse_with_log (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_fse_fse_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_fse_fse_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 2) nv))

structure ZstdHuffHuff where
  depth : Int
  tab : AVal
  tab2 : AVal
  meta2 : AVal
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_huff (__xal_var_depth : AVal) (__xal_var_tab : AVal) (__xal_var_tab2 : AVal) (__xal_var_meta2 : AVal) : AVal := (aGuard (aIn61 __xal_var_depth) (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab) __xal_var_tab (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab2) __xal_var_tab2 (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_var_meta2) __xal_var_meta2 (AVal.vec [AVal.sym "__struct_zstd_huff/huff", __xal_var_depth, __xal_var_tab, __xal_var_tab2, __xal_var_meta2])))))
@[simp] def zstd_huff_huff_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/huff", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_huff_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_huff_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_huff_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_huff_tab2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_huff_huff_meta2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_meta2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsU8VecLen 2048) nv) nv (aVecSet v (AVal.int 4) nv))

structure ZstdHuffQuadend where
  a : Int
  c : Int
  d : Int
  e : Int
  end_v : Int
  lbase : Int
  left : Int
  last : Int
  depth : Int
  mask : Int
  orig : List Int
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_quadend (__xal_var_a : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) (__xal_var_e : AVal) (__xal_var_end : AVal) (__xal_var_lbase : AVal) (__xal_var_left : AVal) (__xal_var_last : AVal) (__xal_var_depth : AVal) (__xal_var_mask : AVal) (__xal_var_orig : AVal) : AVal := (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_lbase) (aGuard (aIn61 __xal_var_left) (aGuard (aIn61 __xal_var_last) (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_mask) (aGuardTy ((aIsI32VecLen 2048) __xal_var_orig) __xal_var_orig (AVal.vec [AVal.sym "__struct_zstd_huff/quadend", __xal_var_a, __xal_var_c, __xal_var_d, __xal_var_e, __xal_var_end, __xal_var_lbase, __xal_var_left, __xal_var_last, __xal_var_depth, __xal_var_mask, __xal_var_orig]))))))))))))
@[simp] def zstd_huff_quadend_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/quadend", _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_quadend_a (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_quadend_with_a (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_quadend_c (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def zstd_huff_quadend_with_c (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_quadend_d (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def zstd_huff_quadend_with_d (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_huff_quadend_e (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def zstd_huff_quadend_with_e (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_huff_quadend_end (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def zstd_huff_quadend_with_end (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_huff_quadend_lbase (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def zstd_huff_quadend_with_lbase (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_huff_quadend_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def zstd_huff_quadend_with_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_huff_quadend_last (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def zstd_huff_quadend_with_last (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))
@[simp] def zstd_huff_quadend_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 9)))
@[simp] def zstd_huff_quadend_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 9) nv))
@[simp] def zstd_huff_quadend_mask (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aRet61 (aVecRef v (AVal.int 10)))
@[simp] def zstd_huff_quadend_with_mask (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 10) nv))
@[simp] def zstd_huff_quadend_orig (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (let __xal_ret := (aVecRef v (AVal.int 11)); (aGuardTy ((aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_quadend_with_orig (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 11) v) v (aGuardTy ((aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 11) nv))

structure ZstdSeqEntropy where
  huff : ZstdHuffHuff
  ll : ZstdFseFse
  of_v : ZstdFseFse
  ml : ZstdFseFse
  r1 : Int
  r2 : Int
  r3 : Int
  packed : AVal
  deriving Repr, DecidableEq

@[simp] def zstd_seq_make_entropy (__xal_var_huff : AVal) (__xal_var_ll : AVal) (__xal_var_of : AVal) (__xal_var_ml : AVal) (__xal_var_r1 : AVal) (__xal_var_r2 : AVal) (__xal_var_r3 : AVal) (__xal_var_packed : AVal) : AVal := (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) __xal_var_huff) __xal_var_huff (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_ll) __xal_var_ll (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_of) __xal_var_of (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_ml) __xal_var_ml (aGuard (aIn61 __xal_var_r1) (aGuard (aIn61 __xal_var_r2) (aGuard (aIn61 __xal_var_r3) (aGuardTy (aIsOpt (aIsI64VecLen 1280) __xal_var_packed) __xal_var_packed (AVal.vec [AVal.sym "__struct_zstd_seq/entropy", __xal_var_huff, __xal_var_ll, __xal_var_of, __xal_var_ml, __xal_var_r1, __xal_var_r2, __xal_var_r3, __xal_var_packed])))))))))
@[simp] def zstd_seq_entropy_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_seq/entropy", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_seq_entropy_huff (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_entropy_with_huff (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_seq_entropy_ll (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_entropy_with_ll (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_seq_entropy_of (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_entropy_with_of (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_seq_entropy_ml (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_entropy_with_ml (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_seq_entropy_r1 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def zstd_seq_entropy_with_r1 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_seq_entropy_r2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def zstd_seq_entropy_with_r2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_seq_entropy_r3 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def zstd_seq_entropy_with_r3 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_seq_entropy_packed (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 8)); (aGuardTy (aIsOpt (aIsI64VecLen 1280) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_entropy_with_packed (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) v) v (aGuardTy (aIsOpt (aIsI64VecLen 1280) nv) nv (aVecSet v (AVal.int 8) nv))

structure ZstdSeqSeqblock where
  end_v : Int
  floor : Int
  stop : Bool
  cap : Int
  message : List UInt8
  lit : List UInt8
  lit_u8 : AVal
  lit_end : Int
  tree : ZstdHuffHuff
  ll : ZstdFseFse
  of_v : ZstdFseFse
  ml : ZstdFseFse
  packed : AVal
  budget : Int
  output_limit : Bool
  deriving Repr, DecidableEq

@[simp] def zstd_seq_make_seqblock (__xal_var_end : AVal) (__xal_var_floor : AVal) (__xal_var_stop : AVal) (__xal_var_cap : AVal) (__xal_var_message : AVal) (__xal_var_lit : AVal) (__xal_var_lit_45_u8 : AVal) (__xal_var_lit_45_end : AVal) (__xal_var_tree : AVal) (__xal_var_ll : AVal) (__xal_var_of : AVal) (__xal_var_ml : AVal) (__xal_var_packed : AVal) (__xal_var_budget : AVal) (__xal_var_output_45_limit : AVal) : AVal := (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_floor) (aGuard (aIn61 __xal_var_cap) (aGuardTy (aIsStr __xal_var_message) __xal_var_message (aGuardTy (aIsStr __xal_var_lit) __xal_var_lit (aGuardTy (aIsOpt aIsU8Vec __xal_var_lit_45_u8) __xal_var_lit_45_u8 (aGuard (aIn61 __xal_var_lit_45_end) (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) __xal_var_tree) __xal_var_tree (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_ll) __xal_var_ll (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_of) __xal_var_of (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_var_ml) __xal_var_ml (aGuardTy (aIsOpt (aIsI64VecLen 1280) __xal_var_packed) __xal_var_packed (aGuard (aIn61 __xal_var_budget) (AVal.vec [AVal.sym "__struct_zstd_seq/seqblock", __xal_var_end, __xal_var_floor, __xal_var_stop, __xal_var_cap, __xal_var_message, __xal_var_lit, __xal_var_lit_45_u8, __xal_var_lit_45_end, __xal_var_tree, __xal_var_ll, __xal_var_of, __xal_var_ml, __xal_var_packed, __xal_var_budget, __xal_var_output_45_limit]))))))))))))))
@[simp] def zstd_seq_seqblock_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_seq/seqblock", _, _, _, _, _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_seq_seqblock_end (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_seq_seqblock_with_end (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_seq_seqblock_floor (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def zstd_seq_seqblock_with_floor (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_seq_seqblock_stop (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aVecRef v (AVal.int 3))
@[simp] def zstd_seq_seqblock_with_stop (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aVecSet v (AVal.int 3) nv)
@[simp] def zstd_seq_seqblock_cap (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def zstd_seq_seqblock_with_cap (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_seq_seqblock_message (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_message (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_seq_seqblock_lit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 6)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_lit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_seq_seqblock_lit_u8 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy (aIsOpt aIsU8Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_lit_u8 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy (aIsOpt aIsU8Vec nv) nv (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_seq_seqblock_lit_end (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def zstd_seq_seqblock_with_lit_end (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))
@[simp] def zstd_seq_seqblock_tree (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 9)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_tree (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) nv) nv (aVecSet v (AVal.int 9) nv))
@[simp] def zstd_seq_seqblock_ll (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 10)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_ll (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 10) nv))
@[simp] def zstd_seq_seqblock_of (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 11)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_of (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 11) nv))
@[simp] def zstd_seq_seqblock_ml (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 12) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 12)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_ml (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) nv) nv (aVecSet v (AVal.int 12) nv))
@[simp] def zstd_seq_seqblock_packed (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 13) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (let __xal_ret := (aVecRef v (AVal.int 13)); (aGuardTy (aIsOpt (aIsI64VecLen 1280) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_seqblock_with_packed (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuardTy (aIsOpt (aIsI64VecLen 1280) nv) nv (aVecSet v (AVal.int 13) nv))
@[simp] def zstd_seq_seqblock_budget (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 14) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aRet61 (aVecRef v (AVal.int 14)))
@[simp] def zstd_seq_seqblock_with_budget (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 14) nv))
@[simp] def zstd_seq_seqblock_output_limit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 15) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aVecRef v (AVal.int 15))
@[simp] def zstd_seq_seqblock_with_output_limit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) v) v (aVecSet v (AVal.int 15) nv)

inductive ZstdSeqCursor where
  | zstd_seq_atblock (p : Int) (entropy : ZstdSeqEntropy) (budget : Int) : ZstdSeqCursor
  | zstd_seq_atsequence (info : ZstdSeqSeqblock) (bit : Int) (count : Int) (literal : Int) (ll : Int) (of_v : Int) (ml : Int) (a : Int) (b : Int) (c : Int) : ZstdSeqCursor
  | zstd_seq_finish (p : Int) (budget : Int) : ZstdSeqCursor
  deriving Repr, DecidableEq

inductive ZstdSeqStreamemit where
  | zstd_seq_sdecoded (output : List UInt8) (next : Int) (seqs_left : Int) (empty_left : Int) : ZstdSeqStreamemit
  | zstd_seq_sinvalid (message : List UInt8) : ZstdSeqStreamemit
  | zstd_seq_sstopped (fault : CompressOutputDecodefault) : ZstdSeqStreamemit
  deriving Repr, DecidableEq

structure ZstdSeqFramework where
  data_left : Int
  empty_left : Int
  deriving Repr, DecidableEq

@[simp] def zstd_seq_make_framework (__xal_var_data_45_left : AVal) (__xal_var_empty_45_left : AVal) : AVal := (aGuard (aIn64 __xal_var_data_45_left) (aGuard (aIn64 __xal_var_empty_45_left) (AVal.rawStruct 0 "__struct_zstd_seq/framework" [__xal_var_data_45_left, __xal_var_empty_45_left])))
@[simp] def zstd_seq_framework_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_zstd_seq/framework" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_seq_framework_data_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_zstd_seq/framework" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def zstd_seq_framework_with_data_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_zstd_seq/framework" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_seq_framework_empty_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_zstd_seq/framework" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def zstd_seq_framework_with_empty_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_zstd_seq/framework" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

structure ZstdSeqFrame where
  src : List UInt8
  dict : List UInt8
  dict_start : Int
  dict_u8 : List Int
  window : Int
  open_v : AVal
  work : AVal
  deriving Repr, DecidableEq

@[simp] def zstd_seq_make_frame (__xal_var_src : AVal) (__xal_var_dict : AVal) (__xal_var_dict_45_start : AVal) (__xal_var_dict_45_u8 : AVal) (__xal_var_window : AVal) (__xal_var_open : AVal) (__xal_var_work : AVal) : AVal := (aGuardTy (aIsStr __xal_var_src) __xal_var_src (aGuardTy (aIsStr __xal_var_dict) __xal_var_dict (aGuard (aIn61 __xal_var_dict_45_start) (aGuardTy (aIsU8Vec __xal_var_dict_45_u8) __xal_var_dict_45_u8 (aGuard (aIn61 __xal_var_window) (aGuardUnmodelled "guard-fn" __xal_var_open (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_zstd_seq/framework" 2) __xal_var_work) __xal_var_work (AVal.vec [AVal.sym "__struct_zstd_seq/frame", __xal_var_src, __xal_var_dict, __xal_var_dict_45_start, __xal_var_dict_45_u8, __xal_var_window, __xal_var_open, __xal_var_work]))))))))
@[simp] def zstd_seq_frame_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_seq/frame", _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_seq_frame_src (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_frame_with_src (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_seq_frame_dict (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_frame_with_dict (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_seq_frame_dict_start (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def zstd_seq_frame_with_dict_start (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_seq_frame_dict_u8 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_frame_with_dict_u8 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuardTy (aIsU8Vec nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_seq_frame_window (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def zstd_seq_frame_with_window (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_seq_frame_open (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (let __xal_ret := (aVecRef v (AVal.int 6)); (aGuardUnmodelled "guard-fn" __xal_ret __xal_ret))
@[simp] def zstd_seq_frame_with_open (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuardUnmodelled "guard-fn" nv (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_seq_frame_work (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_zstd_seq/framework" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_frame_with_work (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) v) v (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_zstd_seq/framework" 2) nv) nv (aVecSet v (AVal.int 7) nv))

structure ZstdSeqRunctx where
  fr : ZstdSeqFrame
  cursor : ZstdSeqCursor
  sb : AVal
  end_v : Int
  floor : Int
  lend : Int
  cap : Int
  win : Int
  dn : Int
  deriving Repr, DecidableEq

@[simp] def zstd_seq_make_runctx (__xal_var_fr : AVal) (__xal_var_cursor : AVal) (__xal_var_sb : AVal) (__xal_var_end : AVal) (__xal_var_floor : AVal) (__xal_var_lend : AVal) (__xal_var_cap : AVal) (__xal_var_win : AVal) (__xal_var_dn : AVal) : AVal := (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) __xal_var_fr) __xal_var_fr (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atblock" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atsequence" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/finish" __xal_v) __xal_var_cursor) __xal_var_cursor (aGuardTy (aIsOpt (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) __xal_var_sb) __xal_var_sb (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_floor) (aGuard (aIn61 __xal_var_lend) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_win) (aGuard (aIn61 __xal_var_dn) (AVal.vec [AVal.sym "__struct_zstd_seq/runctx", __xal_var_fr, __xal_var_cursor, __xal_var_sb, __xal_var_end, __xal_var_floor, __xal_var_lend, __xal_var_cap, __xal_var_win, __xal_var_dn]))))))))))
@[simp] def zstd_seq_runctx_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_seq/runctx", _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_seq_runctx_fr (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_runctx_with_fr (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/frame" 7) nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_seq_runctx_cursor (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atblock" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atsequence" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/finish" __xal_v) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_runctx_with_cursor (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atblock" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atsequence" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/finish" __xal_v) nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_seq_runctx_sb (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsOpt (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_seq_runctx_with_sb (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuardTy (aIsOpt (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_seq_runctx_end (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def zstd_seq_runctx_with_end (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_seq_runctx_floor (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def zstd_seq_runctx_with_floor (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_seq_runctx_lend (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def zstd_seq_runctx_with_lend (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_seq_runctx_cap (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def zstd_seq_runctx_with_cap (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_seq_runctx_win (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def zstd_seq_runctx_with_win (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))
@[simp] def zstd_seq_runctx_dn (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aRet61 (aVecRef v (AVal.int 9)))
@[simp] def zstd_seq_runctx_with_dn (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/runctx" 9) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 9) nv))

structure ZstdDictionary where
  dict_id : Int
  content : List UInt8
  content_start : Int
  content_u8 : List Int
  entropy : ZstdSeqEntropy
  deriving Repr, DecidableEq

@[simp] def zstd_make_dictionary (__xal_var_dict_45_id : AVal) (__xal_var_content : AVal) (__xal_var_content_45_start : AVal) (__xal_var_content_45_u8 : AVal) (__xal_var_entropy : AVal) : AVal := (aGuard (aIn61 __xal_var_dict_45_id) (aGuardTy (aIsStr __xal_var_content) __xal_var_content (aGuard (aIn61 __xal_var_content_45_start) (aGuardTy (aIsU8Vec __xal_var_content_45_u8) __xal_var_content_45_u8 (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) __xal_var_entropy) __xal_var_entropy (AVal.vec [AVal.sym "__struct_zstd/dictionary", __xal_var_dict_45_id, __xal_var_content, __xal_var_content_45_start, __xal_var_content_45_u8, __xal_var_entropy]))))))
@[simp] def zstd_dictionary_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd/dictionary", _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_dictionary_dict_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_dictionary_with_dict_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_dictionary_content (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_dictionary_with_content (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_dictionary_content_start (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def zstd_dictionary_with_content_start (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_dictionary_content_u8 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_dictionary_with_content_u8 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aGuardTy (aIsU8Vec nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_dictionary_entropy (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_dictionary_with_entropy (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/dictionary" 5) v) v (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) nv) nv (aVecSet v (AVal.int 5) nv))

structure ZstdHeader where
  window : Int
  block_max : Int
  content_size : Int
  cap : Int
  message : List UInt8
  checksum : Bool
  empty : AVal
  caller_cap : Int
  deriving Repr, DecidableEq

@[simp] def zstd_make_header (__xal_var_window : AVal) (__xal_var_block_45_max : AVal) (__xal_var_content_45_size : AVal) (__xal_var_cap : AVal) (__xal_var_message : AVal) (__xal_var_checksum : AVal) (__xal_var_empty : AVal) (__xal_var_caller_45_cap : AVal) : AVal := (aGuard (aIn61 __xal_var_window) (aGuard (aIn61 __xal_var_block_45_max) (aGuard (aIn61 __xal_var_content_45_size) (aGuard (aIn61 __xal_var_cap) (aGuardTy (aIsStr __xal_var_message) __xal_var_message (aGuardTy (aIsOpt aIn61 __xal_var_empty) __xal_var_empty (aGuard (aIn61 __xal_var_caller_45_cap) (AVal.vec [AVal.sym "__struct_zstd/header", __xal_var_window, __xal_var_block_45_max, __xal_var_content_45_size, __xal_var_cap, __xal_var_message, __xal_var_checksum, __xal_var_empty, __xal_var_caller_45_cap]))))))))
@[simp] def zstd_header_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd/header", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_header_window (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_header_with_window (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_header_block_max (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def zstd_header_with_block_max (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_header_content_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def zstd_header_with_content_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_header_cap (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def zstd_header_with_cap (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_header_message (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_header_with_message (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_header_checksum (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aVecRef v (AVal.int 6))
@[simp] def zstd_header_with_checksum (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aVecSet v (AVal.int 6) nv)
@[simp] def zstd_header_empty (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy (aIsOpt aIn61 __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_header_with_empty (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuardTy (aIsOpt aIn61 nv) nv (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_header_caller_cap (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def zstd_header_with_caller_cap (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd/header" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))

inductive ZstdZstderr where
  | zstd_zstdoutputlimit : ZstdZstderr
  | zstd_zstdworkbudget : ZstdZstderr
  | zstd_zstdunsupported (reason : List UInt8) : ZstdZstderr
  | zstd_zstdcorrupt (reason : List UInt8) : ZstdZstderr
  | zstd_zstdtrailing : ZstdZstderr
  deriving Repr, DecidableEq

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def compress_bytes_min_size (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def compress_bytes_min_size_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def compress_bytes_min_size_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (sb : ZstdSeqSeqblock) -> ZstdSeqStreamemit -/
def zstd_seq_block_limit (__xal_var_sb : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) __xal_var_sb) __xal_var_sb (let __xal_ret := (if aTruth (zstd_seq_seqblock_output_limit __xal_var_sb) then (let __xg1 := ((AVal.vec [AVal.err "__data_27:compress_output/decodefault:compress_output/outputlimit"])); (aGuardTy ((fun __xal_v => aIsDataTag "__data_27:compress_output/decodefault:compress_output/outputlimit" __xal_v || aIsDataTag "__data_27:compress_output/decodefault:compress_output/worklimit" __xal_v || aIsDataTag "__data_27:compress_output/decodefault:compress_output/unsupported" __xal_v) __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sstopped", __xg1]))) else (let __xg1 := (zstd_seq_seqblock_message __xal_var_sb); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1])))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sdecoded" __xal_v || aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid" __xal_v || aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sstopped" __xal_v) __xal_ret) __xal_ret __xal_ret)))

@[simp] def zstd_seq_block_limit_typed (__xal_var_sb : ZstdSeqSeqblock) : ZstdSeqStreamemit :=
  (if _h : __xal_var_sb.output_limit then (ZstdSeqStreamemit.zstd_seq_sstopped CompressOutputDecodefault.compress_output_outputlimit) else (ZstdSeqStreamemit.zstd_seq_sinvalid __xal_var_sb.message))

/-- Alien type: (code : Int) -> (sb : AVal) -> ZstdSeqStreamemit -/
def zstd_seq_seq_err (__xal_var_code : AVal) (__xal_var_sb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_code) (aGuardTy (aIsOpt (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) __xal_var_sb) __xal_var_sb (let __xal_ret := (let __xal_sc := __xal_var_code; (if aTruth (aCaseHit __xal_sc [(AVal.int 1)]) then (let __xg1 := (AVal.str ([122, 115, 116, 100, 58, 32, 116, 114, 117, 110, 99, 97, 116, 101, 100, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 98, 105, 116, 115] : List UInt8)); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1]))) else (if aTruth (aCaseHit __xal_sc [(AVal.int 2)]) then (let __xg1 := (AVal.str ([122, 115, 116, 100, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 101, 110, 100, 32, 111, 102, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 98, 105, 116, 115, 116, 114, 101, 97, 109] : List UInt8)); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1]))) else (if aTruth (aCaseHit __xal_sc [(AVal.int 3)]) then (let __xg1 := (AVal.str ([122, 115, 116, 100, 58, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 111, 118, 101, 114, 114, 117, 110, 115, 32, 108, 105, 116, 101, 114, 97, 108, 115] : List UInt8)); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1]))) else (if aTruth (aCaseHit __xal_sc [(AVal.int 4)]) then (if aTruth (aNull __xal_var_sb) then (let __xg1 := (AVal.str ([122, 115, 116, 100, 58, 32, 111, 117, 116, 112, 117, 116, 32, 108, 105, 109, 105, 116] : List UInt8)); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1]))) else (zstd_seq_block_limit __xal_var_sb)) else (let __xg1 := (AVal.str ([122, 115, 116, 100, 58, 32, 111, 102, 102, 115, 101, 116, 32, 101, 120, 99, 101, 101, 100, 115, 32, 119, 105, 110, 100, 111, 119, 32, 111, 114, 32, 97, 118, 97, 105, 108, 97, 98, 108, 101, 32, 104, 105, 115, 116, 111, 114, 121] : List UInt8)); (aGuardTy (aIsStr __xg1) __xg1 (AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", __xg1])))))))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sdecoded" __xal_v || aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid" __xal_v || aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sstopped" __xal_v) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (v : Int) -> (l : Int) -> Int -/
def zstd_seq_resolve_offset_rep (__xal_var_v : AVal) (__xal_var_l : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_l) (aRet61 (if aTruth (aFxGt __xal_var_v (AVal.int 3)) then (AVal.int 4) else (aFxAdd __xal_var_v (if aTruth (aFxEq __xal_var_l (AVal.int 0)) then (AVal.int 1) else (AVal.int 0)))))))

def zstd_seq_resolve_offset_rep_int (__xal_var_v : Int) (__xal_var_l : Int) : Int :=
  (if (aFxWrap __xal_var_v) > (aFxWrap 3) then 4 else (aFxAddInt __xal_var_v (if (aFxWrap __xal_var_l) = (aFxWrap 0) then 1 else 0)))

@[simp] def zstd_seq_resolve_offset_rep_typed (__xal_var_v : Int) (__xal_var_l : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) > (aFxWrap 3) then 4 else (aFxAddInt __xal_var_v (if _h : (aFxWrap __xal_var_l) = (aFxWrap 0) then 1 else 0)))

/-- Alien type: (v : Int) -> (rep : Int) -> (a : Int) -> (c : Int) -> (d : Int) -> Int -/
def zstd_seq_resolve_offset_dist (__xal_var_v : AVal) (__xal_var_rep : AVal) (__xal_var_a : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_rep) (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (aFxGt __xal_var_v (AVal.int 3)) then (aFxSub __xal_var_v (AVal.int 3)) else (if aTruth (aFxEq __xal_var_rep (AVal.int 1)) then __xal_var_a else (if aTruth (aFxEq __xal_var_rep (AVal.int 2)) then __xal_var_c else (if aTruth (aFxEq __xal_var_rep (AVal.int 3)) then __xal_var_d else (aFxSub __xal_var_a (AVal.int 1))))))))))))

@[simp] def zstd_seq_resolve_offset_dist_typed (__xal_var_v : Int) (__xal_var_rep : Int) (__xal_var_a : Int) (__xal_var_c : Int) (__xal_var_d : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) > (aFxWrap 3) then (aFxSubInt __xal_var_v 3) else (if _h : (aFxWrap __xal_var_rep) = (aFxWrap 1) then __xal_var_a else (if _h : (aFxWrap __xal_var_rep) = (aFxWrap 2) then __xal_var_c else (if _h : (aFxWrap __xal_var_rep) = (aFxWrap 3) then __xal_var_d else (aFxSubInt __xal_var_a 1)))))

/-- Alien type: (rep : Int) -> (a : Int) -> (c : Int) -> Int -/
def zstd_seq_next_repeat_c (__xal_var_rep : AVal) (__xal_var_a : AVal) (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rep) (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_c) (aRet61 (if aTruth (aFxEq __xal_var_rep (AVal.int 1)) then __xal_var_c else __xal_var_a)))))

def zstd_seq_next_repeat_c_int (__xal_var_rep : Int) (__xal_var_a : Int) (__xal_var_c : Int) : Int :=
  (if (aFxWrap __xal_var_rep) = (aFxWrap 1) then __xal_var_c else __xal_var_a)

@[simp] def zstd_seq_next_repeat_c_typed (__xal_var_rep : Int) (__xal_var_a : Int) (__xal_var_c : Int) : Int :=
  (if _h : (aFxWrap __xal_var_rep) = (aFxWrap 1) then __xal_var_c else __xal_var_a)

/-- Alien type: (rep : Int) -> (c : Int) -> (d : Int) -> Int -/
def zstd_seq_next_repeat_d (__xal_var_rep : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rep) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (aFxLe __xal_var_rep (AVal.int 2)) then __xal_var_d else __xal_var_c)))))

def zstd_seq_next_repeat_d_int (__xal_var_rep : Int) (__xal_var_c : Int) (__xal_var_d : Int) : Int :=
  (if (aFxWrap __xal_var_rep) <= (aFxWrap 2) then __xal_var_d else __xal_var_c)

@[simp] def zstd_seq_next_repeat_d_typed (__xal_var_rep : Int) (__xal_var_c : Int) (__xal_var_d : Int) : Int :=
  (if _h : (aFxWrap __xal_var_rep) <= (aFxWrap 2) then __xal_var_d else __xal_var_c)

/-- Alien type: (charge_d : Bool) -> (empty : Bool) -> (d0 : Int) -> (e0 : Int) -> Bool -/
def zstd_seq_charge_work_ok_p (__xal_var_charge_45_d : AVal) (__xal_var_empty : AVal) (__xal_var_d0 : AVal) (__xal_var_e0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d0) (aGuard (aIn61 __xal_var_e0) ((fun __xal_var_d __xal_var_e => (if aTruth (let __xal_or := (aNot __xal_var_charge_45_d); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_d (AVal.int 0))) then (aFxGe __xal_var_e (AVal.int 0)) else AVal.nil)) (if aTruth __xal_var_charge_45_d then (aFxSub __xal_var_d0 (AVal.int 1)) else __xal_var_d0) (aFxSub __xal_var_e0 (if aTruth __xal_var_empty then (AVal.int 1) else (AVal.int 0))))))

@[simp] def zstd_seq_charge_work_ok_p_typed (__xal_var_charge_45_d : Bool) (__xal_var_empty : Bool) (__xal_var_d0 : Int) (__xal_var_e0 : Int) : Bool :=
  (let __xal_pb_0 := (if _h : __xal_var_charge_45_d then (aFxSubInt __xal_var_d0 1) else __xal_var_d0); (let __xal_pb_1 := (aFxSubInt __xal_var_e0 (if _h : __xal_var_empty then 1 else 0)); (let __xal_var_d := __xal_pb_0; (let __xal_var_e := __xal_pb_1; (((!__xal_var_charge_45_d) || (decide ((aFxWrap __xal_var_d) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_e) >= (aFxWrap 0))))))))

/-- Alien type: (hint : Int) -> Int -/
def zstd_seq_clamp_hint (__xal_var_hint : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hint) (aRet61 (if aTruth (aFxLt __xal_var_hint (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_hint (AVal.int 67108864)) then (AVal.int 67108864) else __xal_var_hint))))

@[simp] def zstd_seq_clamp_hint_typed (__xal_var_hint : Int) : Int :=
  (if _h : (aFxWrap __xal_var_hint) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_hint) > (aFxWrap 67108864) then 67108864 else __xal_var_hint))

/-- Alien type: (usable : Int) -> (req : Int) -> Int -/
def zstd_seq_next_u8_cap (__xal_var_usable : AVal) (__xal_var_req : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_usable) (aGuard (aIn61 __xal_var_req) (aRet61 (let __xal_var_dbl := (aFxShl (if aTruth (aFxLt __xal_var_usable (AVal.int 64)) then (AVal.int 64) else __xal_var_usable) (AVal.int 1)); (let __xal_var_capped := (if aTruth (aFxGt __xal_var_dbl (AVal.int 67239936)) then (AVal.int 67239936) else __xal_var_dbl); (if aTruth (aFxGt __xal_var_req __xal_var_capped) then __xal_var_req else __xal_var_capped))))))

def zstd_seq_next_u8_cap_int (__xal_var_usable : Int) (__xal_var_req : Int) : Int :=
  (let __xal_var_dbl := (aFxShlInt (if (aFxWrap __xal_var_usable) < (aFxWrap 64) then 64 else __xal_var_usable) 1); (let __xal_var_capped := (if (aFxWrap __xal_var_dbl) > (aFxWrap 67239936) then 67239936 else __xal_var_dbl); (if (aFxWrap __xal_var_req) > (aFxWrap __xal_var_capped) then __xal_var_req else __xal_var_capped)))

@[simp] def zstd_seq_next_u8_cap_typed (__xal_var_usable : Int) (__xal_var_req : Int) : Int :=
  (let __xal_var_dbl := (aFxShlInt (if _h : (aFxWrap __xal_var_usable) < (aFxWrap 64) then 64 else __xal_var_usable) 1); (let __xal_var_capped := (if _h : (aFxWrap __xal_var_dbl) > (aFxWrap 67239936) then 67239936 else __xal_var_dbl); (if _h : (aFxWrap __xal_var_req) > (aFxWrap __xal_var_capped) then __xal_var_req else __xal_var_capped)))

/-- Alien type: (kind : Int) -> (n : Int) -> (max : Int) -> (cmax : Int) -> (end_v : Int) -> (send : Int) -> Int -/
def zstd_seq_validate_block_header (__xal_var_kind : AVal) (__xal_var_n : AVal) (__xal_var_max : AVal) (__xal_var_cmax : AVal) (__xal_var_end : AVal) (__xal_var_send : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_max) (aGuard (aIn61 __xal_var_cmax) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_send) (aRet61 (if aTruth (aFxEq __xal_var_kind (AVal.int 3)) then (AVal.int 1) else (if aTruth (let __xal_or := (aFxGt __xal_var_n (if aTruth (aFxEq __xal_var_kind (AVal.int 2)) then __xal_var_cmax else __xal_var_max)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_end __xal_var_send)) then (AVal.int 2) else (AVal.int 0))))))))))

@[simp] def zstd_seq_validate_block_header_typed (__xal_var_kind : Int) (__xal_var_n : Int) (__xal_var_max : Int) (__xal_var_cmax : Int) (__xal_var_end : Int) (__xal_var_send : Int) : Int :=
  (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 3) then 1 else (if _h : ((decide ((aFxWrap __xal_var_n) > (aFxWrap (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 2) then __xal_var_cmax else __xal_var_max)))) || (decide ((aFxWrap __xal_var_end) > (aFxWrap __xal_var_send)))) then 2 else 0))

/-- Alien type: (count : Int) -> (bit : Int) -> (end8 : Int) -> (a : Int) -> (c : Int) -> (d : Int) -> (base : Int) -> (cap : Int) -> Bool -/
def zstd_seq_can_enter_leaf_p (__xal_var_count : AVal) (__xal_var_bit : AVal) (__xal_var_end8 : AVal) (__xal_var_a : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) (__xal_var_base : AVal) (__xal_var_cap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_count) (aGuard (aIn61 __xal_var_bit) (aGuard (aIn61 __xal_var_end8) (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_cap) (if aTruth (aFxGt __xal_var_count (AVal.int 1)) then (if aTruth (aFxLe __xal_var_bit __xal_var_end8) then (if aTruth (aFxGe __xal_var_a (AVal.int 0)) then (if aTruth (aFxLt __xal_var_a (AVal.int 268435456)) then (if aTruth (aFxGe __xal_var_c (AVal.int 0)) then (if aTruth (aFxLt __xal_var_c (AVal.int 268435456)) then (if aTruth (aFxGe __xal_var_d (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d (AVal.int 268435456)) then (aFxLt (aFxAdd __xal_var_base __xal_var_cap) (AVal.int 268435456)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

def zstd_seq_can_enter_leaf_p_typed (__xal_var_count : Int) (__xal_var_bit : Int) (__xal_var_end8 : Int) (__xal_var_a : Int) (__xal_var_c : Int) (__xal_var_d : Int) (__xal_var_base : Int) (__xal_var_cap : Int) : Bool :=
  (((((((((decide ((aFxWrap __xal_var_count) > (aFxWrap 1))) && (decide ((aFxWrap __xal_var_bit) <= (aFxWrap __xal_var_end8)))) && (decide ((aFxWrap __xal_var_a) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_a) < (aFxWrap 268435456)))) && (decide ((aFxWrap __xal_var_c) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_c) < (aFxWrap 268435456)))) && (decide ((aFxWrap __xal_var_d) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_d) < (aFxWrap 268435456)))) && (decide ((aFxWrap (aFxAddInt __xal_var_base __xal_var_cap)) < (aFxWrap 268435456))))

/-- Alien type: (last : Bool) -> (end_v : Int) -> (entropy : ZstdSeqEntropy) -> (budget : Int) -> ZstdSeqCursor -/
def zstd_after_block (__xal_var_last : AVal) (__xal_var_end : AVal) (__xal_var_entropy : AVal) (__xal_var_budget : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_end) (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) __xal_var_entropy) __xal_var_entropy (aGuard (aIn61 __xal_var_budget) (let __xal_ret := (if aTruth __xal_var_last then (let __xg1 := __xal_var_end; let __xg2 := __xal_var_budget; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_15:zstd_seq/cursor:zstd_seq/finish", __xg1, __xg2])))) else (let __xg1 := __xal_var_end; let __xg2 := __xal_var_entropy; let __xg3 := __xal_var_budget; (aGuard (aIn61 __xg1) (aGuardTy ((aIsBoxedStruct "__struct_zstd_seq/entropy" 8) __xg2) __xg2 (aGuard (aIn61 __xg3) (AVal.vec [AVal.err "__data_15:zstd_seq/cursor:zstd_seq/atblock", __xg1, __xg2, __xg3])))))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atblock" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/atsequence" __xal_v || aIsDataTag "__data_15:zstd_seq/cursor:zstd_seq/finish" __xal_v) __xal_ret) __xal_ret __xal_ret)))))

@[simp] def zstd_after_block_typed (__xal_var_last : Bool) (__xal_var_end : Int) (__xal_var_entropy : ZstdSeqEntropy) (__xal_var_budget : Int) : ZstdSeqCursor :=
  (if _h : __xal_var_last then (ZstdSeqCursor.zstd_seq_finish __xal_var_end __xal_var_budget) else (ZstdSeqCursor.zstd_seq_atblock __xal_var_end __xal_var_entropy __xal_var_budget))

/-- Alien type: (kind : Int) -> (n : Int) -> (max : Int) -> (cmax : Int) -> (end_v : Int) -> (send : Int) -> Int -/
def zstd_validate_block_header (__xal_var_kind : AVal) (__xal_var_n : AVal) (__xal_var_max : AVal) (__xal_var_cmax : AVal) (__xal_var_end : AVal) (__xal_var_send : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_max) (aGuard (aIn61 __xal_var_cmax) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_send) (aRet61 (zstd_seq_validate_block_header __xal_var_kind __xal_var_n __xal_var_max __xal_var_cmax __xal_var_end __xal_var_send))))))))

@[simp] def zstd_validate_block_header_typed (__xal_var_kind : Int) (__xal_var_n : Int) (__xal_var_max : Int) (__xal_var_cmax : Int) (__xal_var_end : Int) (__xal_var_send : Int) : Int :=
  (zstd_seq_validate_block_header_typed __xal_var_kind __xal_var_n __xal_var_max __xal_var_cmax __xal_var_end __xal_var_send)

/-- Alien type: (wd : Int) -> Int -/
def zstd_window_size (__xal_var_wd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_wd) (aRet61 (let __xal_var_base := (aFxShl (AVal.int 1) (aFxAdd (AVal.int 10) (aFxShr __xal_var_wd (AVal.int 3)))); (aFxAdd __xal_var_base (aFxMul (aFxShr __xal_var_base (AVal.int 3)) (aFxAnd __xal_var_wd (AVal.int 7)))))))

def zstd_window_size_int (__xal_var_wd : Int) : Int :=
  (let __xal_var_base := (aFxShlInt 1 (aFxAddInt 10 (aFxShrInt __xal_var_wd 3))); (aFxAddInt __xal_var_base (aFxMulInt (aFxShrInt __xal_var_base 3) (aFxAndInt __xal_var_wd 7))))

@[simp] def zstd_window_size_typed (__xal_var_wd : Int) : Int :=
  (let __xal_var_base := (aFxShlInt 1 (aFxAddInt 10 (aFxShrInt __xal_var_wd 3))); (aFxAddInt __xal_var_base (aFxMulInt (aFxShrInt __xal_var_base 3) (aFxAndInt __xal_var_wd 7))))

/-- Alien type: (one : Bool) -> (win : Int) -> Int -/
def zstd_block_max_for_frame (__xal_var_one : AVal) (__xal_var_win : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_win) (aRet61 (if aTruth __xal_var_one then (AVal.int 131072) else (compress_bytes_min_size __xal_var_win (AVal.int 131072)))))

@[simp] def zstd_block_max_for_frame_typed (__xal_var_one : Bool) (__xal_var_win : Int) : Int :=
  (if _h : __xal_var_one then 131072 else (compress_bytes_min_size_typed __xal_var_win 131072))

/-- Alien type: (typed : Bool) -> (one : Bool) -> (n : Int) -> (win : Int) -> (cap : Int) -> (window_cap : Int) -> (id : Int) -> (dict_id : Int) -> Int -/
def zstd_validate_frame_params (__xal_var_typed : AVal) (__xal_var_one : AVal) (__xal_var_n : AVal) (__xal_var_win : AVal) (__xal_var_cap : AVal) (__xal_var_window_45_cap : AVal) (__xal_var_id : AVal) (__xal_var_dict_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_win) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_window_45_cap) (aGuard (aIn61 __xal_var_id) (aGuard (aIn61 __xal_var_dict_45_id) (aRet61 (if aTruth (if aTruth __xal_var_typed then (aNot (aFxEq __xal_var_id (AVal.int 0))) else AVal.nil) then (AVal.int 1) else (if aTruth (if aTruth __xal_var_one then (aFxGt __xal_var_n __xal_var_cap) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth __xal_var_typed then (aFxGt __xal_var_win __xal_var_window_45_cap) else AVal.nil) then (AVal.int 3) else (if aTruth (aFxGt __xal_var_n __xal_var_cap) then (AVal.int 2) else (if aTruth (aFxGt __xal_var_win __xal_var_window_45_cap) then (AVal.int 4) else (if aTruth (if aTruth (aNot (aFxEq __xal_var_id (AVal.int 0))) then (aNot (aFxEq __xal_var_id __xal_var_dict_45_id)) else AVal.nil) then (AVal.int 5) else (AVal.int 0))))))))))))))

def zstd_validate_frame_params_typed (__xal_var_typed : Bool) (__xal_var_one : Bool) (__xal_var_n : Int) (__xal_var_win : Int) (__xal_var_cap : Int) (__xal_var_window_45_cap : Int) (__xal_var_id : Int) (__xal_var_dict_45_id : Int) : Int :=
  (if _h : (__xal_var_typed && (!(decide ((aFxWrap __xal_var_id) = (aFxWrap 0))))) then 1 else (if _h : (__xal_var_one && (decide ((aFxWrap __xal_var_n) > (aFxWrap __xal_var_cap)))) then 2 else (if _h : (__xal_var_typed && (decide ((aFxWrap __xal_var_win) > (aFxWrap __xal_var_window_45_cap)))) then 3 else (if _h : (aFxWrap __xal_var_n) > (aFxWrap __xal_var_cap) then 2 else (if _h : (aFxWrap __xal_var_win) > (aFxWrap __xal_var_window_45_cap) then 4 else (if _h : ((!(decide ((aFxWrap __xal_var_id) = (aFxWrap 0)))) && (!(decide ((aFxWrap __xal_var_id) = (aFxWrap __xal_var_dict_45_id))))) then 5 else 0))))))

/-- Alien type: (s : List UInt8) -> (p : Int) -> (send : Int) -> Int -/
def zstd_skip_frame_in (__xal_var_s : AVal) (__xal_var_p : AVal) (__xal_var_send : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_send) (aRet61 (if aTruth (aFxGt (aFxAdd __xal_var_p (AVal.int 8)) __xal_var_send) then (AVal.int (-1)) else (let __xal_var_n := (aBytesU32At __xal_var_s (aFxAdd __xal_var_p (AVal.int 4))); (if aTruth (aFxGt __xal_var_n (aFxSub __xal_var_send (aFxAdd __xal_var_p (AVal.int 8)))) then (AVal.int (-1)) else (aFxAdd (aFxAdd __xal_var_p (AVal.int 8)) __xal_var_n))))))))

end ZstdFrameExtracted
