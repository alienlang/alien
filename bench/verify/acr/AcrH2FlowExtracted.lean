-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AcrH2FlowExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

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

inductive HpackCheckedHpackintres where
  | hpack_checked_hpackintres (val : Int) (next : Int) : HpackCheckedHpackintres
  deriving Repr, DecidableEq

inductive HpackCheckedH2framehdr where
  | hpack_checked_h2framehdr (length : Int) (ftype : Int) (flags : Int) (stream_id : Int) (next : Int) : HpackCheckedH2framehdr
  deriving Repr, DecidableEq

inductive HpackCheckedH2spanres where
  | hpack_checked_h2spanres (start : Int) (span_len : Int) (err : Int) : HpackCheckedH2spanres
  deriving Repr, DecidableEq

inductive HpackCheckedHpackdynstep where
  | hpack_checked_hpackdynstep (ok : Bool) (cur_size : Int) (n_updates : Int) : HpackCheckedHpackdynstep
  deriving Repr, DecidableEq

structure AcrH2HpackH2frame where
  ftype : Int
  flags : Int
  stream_id : Int
  payload : List UInt8
  deriving Repr, DecidableEq

@[simp] def acr_h2_hpack_make_h2frame (__xal_var_ftype : AVal) (__xal_var_flags : AVal) (__xal_var_stream_45_id : AVal) (__xal_var_payload : AVal) : AVal := (aGuard (aIn61 __xal_var_ftype) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_stream_45_id) (aGuardTy (aIsStr __xal_var_payload) __xal_var_payload (AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2frame", __xal_var_ftype, __xal_var_flags, __xal_var_stream_45_id, __xal_var_payload])))))
@[simp] def acr_h2_hpack_h2frame_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2frame", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_h2_hpack_h2frame_ftype (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def acr_h2_hpack_h2frame_with_ftype (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def acr_h2_hpack_h2frame_flags (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def acr_h2_hpack_h2frame_with_flags (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def acr_h2_hpack_h2frame_stream_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def acr_h2_hpack_h2frame_with_stream_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def acr_h2_hpack_h2frame_payload (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2frame_with_payload (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2frame" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 4) nv))

inductive AcrH2HpackHpintres where
  | acr_h2_hpack_hpintok (val : Int) (next_pos : Int) : AcrH2HpackHpintres
  | acr_h2_hpack_hpinterr (detail : List UInt8) : AcrH2HpackHpintres
  deriving Repr, DecidableEq

inductive AcrH2HpackHpackstrres where
  | acr_h2_hpack_hpackstrok (val : List UInt8) (next_pos : Int) : AcrH2HpackHpackstrres
  | acr_h2_hpack_hpackstrerr (detail : List UInt8) : AcrH2HpackHpackstrres
  deriving Repr, DecidableEq

structure AcrH2HpackH2settingsvals where
  ok : Bool
  err_code : Int
  hdr_tbl : Int
  init_win : Int
  max_frame : Int
  max_streams : Int
  min_hdr_tbl : Int
  peak_init_win : Int
  deriving Repr, DecidableEq

@[simp] def acr_h2_hpack_make_h2settingsvals (__xal_var_ok : AVal) (__xal_var_err_45_code : AVal) (__xal_var_hdr_45_tbl : AVal) (__xal_var_init_45_win : AVal) (__xal_var_max_45_frame : AVal) (__xal_var_max_45_streams : AVal) (__xal_var_min_45_hdr_45_tbl : AVal) (__xal_var_peak_45_init_45_win : AVal) : AVal := (aGuard (aIn61 __xal_var_err_45_code) (aGuard (aIn61 __xal_var_hdr_45_tbl) (aGuard (aIn61 __xal_var_init_45_win) (aGuard (aIn61 __xal_var_max_45_frame) (aGuard (aIn61 __xal_var_max_45_streams) (aGuard (aIn61 __xal_var_min_45_hdr_45_tbl) (aGuard (aIn61 __xal_var_peak_45_init_45_win) (AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2settingsvals", __xal_var_ok, __xal_var_err_45_code, __xal_var_hdr_45_tbl, __xal_var_init_45_win, __xal_var_max_45_frame, __xal_var_max_45_streams, __xal_var_min_45_hdr_45_tbl, __xal_var_peak_45_init_45_win]))))))))
@[simp] def acr_h2_hpack_h2settingsvals_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2settingsvals", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_h2_hpack_h2settingsvals_ok (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aVecRef v (AVal.int 1))
@[simp] def acr_h2_hpack_h2settingsvals_with_ok (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aVecSet v (AVal.int 1) nv)
@[simp] def acr_h2_hpack_h2settingsvals_err_code (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def acr_h2_hpack_h2settingsvals_with_err_code (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def acr_h2_hpack_h2settingsvals_hdr_tbl (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def acr_h2_hpack_h2settingsvals_with_hdr_tbl (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def acr_h2_hpack_h2settingsvals_init_win (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def acr_h2_hpack_h2settingsvals_with_init_win (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def acr_h2_hpack_h2settingsvals_max_frame (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def acr_h2_hpack_h2settingsvals_with_max_frame (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def acr_h2_hpack_h2settingsvals_max_streams (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def acr_h2_hpack_h2settingsvals_with_max_streams (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def acr_h2_hpack_h2settingsvals_min_hdr_tbl (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def acr_h2_hpack_h2settingsvals_with_min_hdr_tbl (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def acr_h2_hpack_h2settingsvals_peak_init_win (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def acr_h2_hpack_h2settingsvals_with_peak_init_win (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2settingsvals" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))

structure AcrH2HpackH2hufftable where
  codes : List Int
  lens : AVal
  trie_left : List Int
  trie_right : List Int
  trie_sym : List Int
  deriving Repr, DecidableEq

@[simp] def acr_h2_hpack_make_h2hufftable (__xal_var_codes : AVal) (__xal_var_lens : AVal) (__xal_var_trie_45_left : AVal) (__xal_var_trie_45_right : AVal) (__xal_var_trie_45_sym : AVal) : AVal := (aGuardTy (aIsI64Vec __xal_var_codes) __xal_var_codes (aGuardTy (aIsVec __xal_var_lens) __xal_var_lens (aGuardTy (aIsI64Vec __xal_var_trie_45_left) __xal_var_trie_45_left (aGuardTy (aIsI64Vec __xal_var_trie_45_right) __xal_var_trie_45_right (aGuardTy (aIsI64Vec __xal_var_trie_45_sym) __xal_var_trie_45_sym (AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2hufftable", __xal_var_codes, __xal_var_lens, __xal_var_trie_45_left, __xal_var_trie_45_right, __xal_var_trie_45_sym]))))))
@[simp] def acr_h2_hpack_h2hufftable_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_h2_hpack/h2hufftable", _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_h2_hpack_h2hufftable_codes (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2hufftable_with_codes (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_h2_hpack_h2hufftable_lens (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2hufftable_with_lens (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (aGuardTy (aIsVec nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def acr_h2_hpack_h2hufftable_trie_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2hufftable_with_trie_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def acr_h2_hpack_h2hufftable_trie_right (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2hufftable_with_trie_right (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def acr_h2_hpack_h2hufftable_trie_sym (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_h2hufftable_with_trie_sym (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 5) nv))

structure AcrH2HpackHpackctx where
  table : AVal
  tail : Int
  head : Int
  size : Int
  max_size : Int
  proto_max_size : Int
  huff : AcrH2HpackH2hufftable
  pending_upd : Int
  pending_shrink_to : Int
  static_names : AVal
  by_name : AVal
  by_pair : AVal
  indexed : Bool
  deriving Repr, DecidableEq

@[simp] def acr_h2_hpack_make_hpackctx (__xal_var_table : AVal) (__xal_var_tail : AVal) (__xal_var_head : AVal) (__xal_var_size : AVal) (__xal_var_max_45_size : AVal) (__xal_var_proto_45_max_45_size : AVal) (__xal_var_huff : AVal) (__xal_var_pending_45_upd : AVal) (__xal_var_pending_45_shrink_45_to : AVal) (__xal_var_static_45_names : AVal) (__xal_var_by_45_name : AVal) (__xal_var_by_45_pair : AVal) (__xal_var_indexed : AVal) : AVal := (aGuardTy (aIsMap __xal_var_table) __xal_var_table (aGuard (aIn61 __xal_var_tail) (aGuard (aIn61 __xal_var_head) (aGuard (aIn61 __xal_var_size) (aGuard (aIn61 __xal_var_max_45_size) (aGuard (aIn61 __xal_var_proto_45_max_45_size) (aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) __xal_var_huff) __xal_var_huff (aGuard (aIn61 __xal_var_pending_45_upd) (aGuard (aIn61 __xal_var_pending_45_shrink_45_to) (aGuardTy (aIsMap __xal_var_static_45_names) __xal_var_static_45_names (aGuardTy (aIsMap __xal_var_by_45_name) __xal_var_by_45_name (aGuardTy (aIsMap __xal_var_by_45_pair) __xal_var_by_45_pair (AVal.vec [AVal.sym "__struct_acr_h2_hpack/hpackctx", __xal_var_table, __xal_var_tail, __xal_var_head, __xal_var_size, __xal_var_max_45_size, __xal_var_proto_45_max_45_size, __xal_var_huff, __xal_var_pending_45_upd, __xal_var_pending_45_shrink_45_to, __xal_var_static_45_names, __xal_var_by_45_name, __xal_var_by_45_pair, __xal_var_indexed])))))))))))))
@[simp] def acr_h2_hpack_hpackctx_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_h2_hpack/hpackctx", _, _, _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_h2_hpack_hpackctx_table (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hpackctx_with_table (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_h2_hpack_hpackctx_tail (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def acr_h2_hpack_hpackctx_with_tail (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def acr_h2_hpack_hpackctx_head (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def acr_h2_hpack_hpackctx_with_head (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def acr_h2_hpack_hpackctx_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def acr_h2_hpack_hpackctx_with_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def acr_h2_hpack_hpackctx_max_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def acr_h2_hpack_hpackctx_with_max_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def acr_h2_hpack_hpackctx_proto_max_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def acr_h2_hpack_hpackctx_with_proto_max_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def acr_h2_hpack_hpackctx_huff (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hpackctx_with_huff (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/h2hufftable" 5) nv) nv (aVecSet v (AVal.int 7) nv))
@[simp] def acr_h2_hpack_hpackctx_pending_upd (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def acr_h2_hpack_hpackctx_with_pending_upd (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))
@[simp] def acr_h2_hpack_hpackctx_pending_shrink_to (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aRet61 (aVecRef v (AVal.int 9)))
@[simp] def acr_h2_hpack_hpackctx_with_pending_shrink_to (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 9) nv))
@[simp] def acr_h2_hpack_hpackctx_static_names (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 10)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hpackctx_with_static_names (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 10) nv))
@[simp] def acr_h2_hpack_hpackctx_by_name (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 11)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hpackctx_with_by_name (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 11) nv))
@[simp] def acr_h2_hpack_hpackctx_by_pair (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 12) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 12)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hpackctx_with_by_pair (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 12) nv))
@[simp] def acr_h2_hpack_hpackctx_indexed (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 13) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aVecRef v (AVal.int 13))
@[simp] def acr_h2_hpack_hpackctx_with_indexed (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hpackctx" 13) v) v (aVecSet v (AVal.int 13) nv)

inductive AcrH2HpackHpdecres where
  | acr_h2_hpack_hpdecok (headers : List AVal) (ctx : AcrH2HpackHpackctx) : AcrH2HpackHpdecres
  | acr_h2_hpack_hpdecerr (detail : List UInt8) : AcrH2HpackHpdecres
  deriving Repr, DecidableEq

structure AcrH2HpackHufftrieacc where
  left : List Int
  right : List Int
  syms : List Int
  alloc : Int
  deriving Repr, DecidableEq

@[simp] def acr_h2_hpack_make_hufftrieacc (__xal_var_left : AVal) (__xal_var_right : AVal) (__xal_var_syms : AVal) (__xal_var_alloc : AVal) : AVal := (aGuardTy (aIsI64Vec __xal_var_left) __xal_var_left (aGuardTy (aIsI64Vec __xal_var_right) __xal_var_right (aGuardTy (aIsI64Vec __xal_var_syms) __xal_var_syms (aGuard (aIn61 __xal_var_alloc) (AVal.vec [AVal.sym "__struct_acr_h2_hpack/hufftrieacc", __xal_var_left, __xal_var_right, __xal_var_syms, __xal_var_alloc])))))
@[simp] def acr_h2_hpack_hufftrieacc_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_h2_hpack/hufftrieacc", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_h2_hpack_hufftrieacc_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hufftrieacc_with_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_h2_hpack_hufftrieacc_right (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hufftrieacc_with_right (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def acr_h2_hpack_hufftrieacc_syms (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_h2_hpack_hufftrieacc_with_syms (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def acr_h2_hpack_hufftrieacc_alloc (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def acr_h2_hpack_hufftrieacc_with_alloc (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_h2_hpack/hufftrieacc" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def acr_h2_hpack_fx_min (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def acr_h2_hpack_fx_min_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def acr_h2_hpack_fx_min_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (win : Int) -> (inc : Int) -> Bool -/
def acr_h2_hpack_credit_over_p (__xal_var_win : AVal) (__xal_var_inc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_win) (aGuard (aIn61 __xal_var_inc) (aFxGt (aFxAdd __xal_var_win __xal_var_inc) (AVal.int 2147483647))))

@[simp] def acr_h2_hpack_credit_over_p_typed (__xal_var_win : Int) (__xal_var_inc : Int) : Bool :=
  (decide ((aFxWrap (aFxAddInt __xal_var_win __xal_var_inc)) > (aFxWrap 2147483647)))

/-- Alien type: (conn_win : Int) -> (stream_win : Int) -> (max_frame : Int) -> (rem : Int) -> (room : Int) -> Int -/
def acr_h2_hpack_send_quota (__xal_var_conn_45_win : AVal) (__xal_var_stream_45_win : AVal) (__xal_var_max_45_frame : AVal) (__xal_var_rem : AVal) (__xal_var_room : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_conn_45_win) (aGuard (aIn61 __xal_var_stream_45_win) (aGuard (aIn61 __xal_var_max_45_frame) (aGuard (aIn61 __xal_var_rem) (aGuard (aIn61 __xal_var_room) (aRet61 (acr_h2_hpack_fx_min (acr_h2_hpack_fx_min __xal_var_conn_45_win __xal_var_stream_45_win) (acr_h2_hpack_fx_min (acr_h2_hpack_fx_min __xal_var_max_45_frame __xal_var_rem) __xal_var_room))))))))

@[simp] def acr_h2_hpack_send_quota_typed (__xal_var_conn_45_win : Int) (__xal_var_stream_45_win : Int) (__xal_var_max_45_frame : Int) (__xal_var_rem : Int) (__xal_var_room : Int) : Int :=
  (acr_h2_hpack_fx_min_typed (acr_h2_hpack_fx_min_typed __xal_var_conn_45_win __xal_var_stream_45_win) (acr_h2_hpack_fx_min_typed (acr_h2_hpack_fx_min_typed __xal_var_max_45_frame __xal_var_rem) __xal_var_room))

/-- Alien type: (blen : Int) -> (conn_win : Int) -> (stream_win : Int) -> (max_frame : Int) -> Bool -/
def acr_h2_hpack_body_fits_p (__xal_var_blen : AVal) (__xal_var_conn_45_win : AVal) (__xal_var_stream_45_win : AVal) (__xal_var_max_45_frame : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_blen) (aGuard (aIn61 __xal_var_conn_45_win) (aGuard (aIn61 __xal_var_stream_45_win) (aGuard (aIn61 __xal_var_max_45_frame) (if aTruth (aFxLe __xal_var_blen __xal_var_conn_45_win) then (if aTruth (aFxLe __xal_var_blen __xal_var_stream_45_win) then (aFxLe __xal_var_blen __xal_var_max_45_frame) else AVal.nil) else AVal.nil)))))

@[simp] def acr_h2_hpack_body_fits_p_typed (__xal_var_blen : Int) (__xal_var_conn_45_win : Int) (__xal_var_stream_45_win : Int) (__xal_var_max_45_frame : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_blen) <= (aFxWrap __xal_var_conn_45_win))) && (decide ((aFxWrap __xal_var_blen) <= (aFxWrap __xal_var_stream_45_win)))) && (decide ((aFxWrap __xal_var_blen) <= (aFxWrap __xal_var_max_45_frame))))

/-- Alien type: (used : Int) -> (cap : Int) -> (rem : Int) -> Int -/
def acr_h2_hpack_batch_room (__xal_var_used : AVal) (__xal_var_cap : AVal) (__xal_var_rem : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_rem) (aRet61 (let __xal_var_fill := (aFxSub (aFxSub __xal_var_cap __xal_var_used) (AVal.int 9)); (if aTruth (if aTruth (aFxGt __xal_var_fill (AVal.int 0)) then (let __xal_or := (aFxGe __xal_var_fill __xal_var_rem); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_fill (AVal.int 1024))) else AVal.nil) then __xal_var_fill else (if aTruth (aFxGt __xal_var_cap (AVal.int 9)) then (aFxSub __xal_var_cap (AVal.int 9)) else (AVal.int 1))))))))

@[simp] def acr_h2_hpack_batch_room_typed (__xal_var_used : Int) (__xal_var_cap : Int) (__xal_var_rem : Int) : Int :=
  (let __xal_var_fill := (aFxSubInt (aFxSubInt __xal_var_cap __xal_var_used) 9); (if _h : ((decide ((aFxWrap __xal_var_fill) > (aFxWrap 0))) && ((decide ((aFxWrap __xal_var_fill) >= (aFxWrap __xal_var_rem))) || (decide ((aFxWrap __xal_var_fill) >= (aFxWrap 1024))))) then __xal_var_fill else (if _h : (aFxWrap __xal_var_cap) > (aFxWrap 9) then (aFxSubInt __xal_var_cap 9) else 1)))

/-- Alien type: (flen : Int) -> (win : Int) -> Bool -/
def acr_h2_hpack_recv_over_p (__xal_var_flen : AVal) (__xal_var_win : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_flen) (aGuard (aIn61 __xal_var_win) (aFxGt __xal_var_flen __xal_var_win)))

@[simp] def acr_h2_hpack_recv_over_p_typed (__xal_var_flen : Int) (__xal_var_win : Int) : Bool :=
  (decide ((aFxWrap __xal_var_flen) > (aFxWrap __xal_var_win)))

/-- Alien type: (consumed : Int) -> (flen : Int) -> Int -/
def acr_h2_hpack_recv_credit (__xal_var_consumed : AVal) (__xal_var_flen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_consumed) (aGuard (aIn61 __xal_var_flen) (aRet61 (aFxAdd __xal_var_consumed __xal_var_flen))))

def acr_h2_hpack_recv_credit_int (__xal_var_consumed : Int) (__xal_var_flen : Int) : Int :=
  (aFxAddInt __xal_var_consumed __xal_var_flen)

@[simp] def acr_h2_hpack_recv_credit_typed (__xal_var_consumed : Int) (__xal_var_flen : Int) : Int :=
  (aFxAddInt __xal_var_consumed __xal_var_flen)

/-- Alien type: (credit : Int) -> Bool -/
def acr_h2_hpack_recv_refill_p (__xal_var_credit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_credit) (aFxGe __xal_var_credit (AVal.int 16384)))

@[simp] def acr_h2_hpack_recv_refill_p_typed (__xal_var_credit : Int) : Bool :=
  (decide ((aFxWrap __xal_var_credit) >= (aFxWrap 16384)))

/-- Alien type: (win : Int) -> (flen : Int) -> (credit : Int) -> (refill : Bool) -> Int -/
def acr_h2_hpack_recv_win_next (__xal_var_win : AVal) (__xal_var_flen : AVal) (__xal_var_credit : AVal) (__xal_var_refill : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_win) (aGuard (aIn61 __xal_var_flen) (aGuard (aIn61 __xal_var_credit) (aRet61 (if aTruth __xal_var_refill then (aFxAdd (aFxSub __xal_var_win __xal_var_flen) __xal_var_credit) else (aFxSub __xal_var_win __xal_var_flen))))))

@[simp] def acr_h2_hpack_recv_win_next_typed (__xal_var_win : Int) (__xal_var_flen : Int) (__xal_var_credit : Int) (__xal_var_refill : Bool) : Int :=
  (if _h : __xal_var_refill then (aFxAddInt (aFxSubInt __xal_var_win __xal_var_flen) __xal_var_credit) else (aFxSubInt __xal_var_win __xal_var_flen))

/-- Alien type: (credit : Int) -> (refill : Bool) -> Int -/
def acr_h2_hpack_recv_owed_next (__xal_var_credit : AVal) (__xal_var_refill : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_credit) (aRet61 (if aTruth __xal_var_refill then (AVal.int 0) else __xal_var_credit)))

@[simp] def acr_h2_hpack_recv_owed_next_typed (__xal_var_credit : Int) (__xal_var_refill : Bool) : Int :=
  (if _h : __xal_var_refill then 0 else __xal_var_credit)

/-- Alien type: (name : List UInt8) -> (val : List UInt8) -> Int -/
def acr_h2_hpack_hpack_entry_size (__xal_var_name : AVal) (__xal_var_val : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_name) __xal_var_name (aGuardTy (aIsStr __xal_var_val) __xal_var_val (aRet61 (aFxAdd (aFxAdd (aLen __xal_var_name) (aLen __xal_var_val)) (AVal.int 32)))))

namespace AlienNative

structure AcrH2HpackH2frame where
  ftype : _root_.Int64
  flags : _root_.Int64
  stream_id : _root_.Int64
  payload : (_root_.Array _root_.UInt8)

def AcrH2HpackH2frame_valid (s : AcrH2HpackH2frame) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.ftype /\ _root_.AlienTypedPrelude.alienInFix61I64 s.flags /\ _root_.AlienTypedPrelude.alienInFix61I64 s.stream_id
def aOf_AcrH2HpackH2frame (s : AcrH2HpackH2frame) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_h2_hpack/h2frame" :: [_root_.AlienTypedPrelude.aOfI64 s.ftype, _root_.AlienTypedPrelude.aOfI64 s.flags, _root_.AlienTypedPrelude.aOfI64 s.stream_id, _root_.AlienTypedPrelude.aOfStr s.payload])

structure AcrH2HpackH2settingsvals where
  ok : _root_.Bool
  err_code : _root_.Int64
  hdr_tbl : _root_.Int64
  init_win : _root_.Int64
  max_frame : _root_.Int64
  max_streams : _root_.Int64
  min_hdr_tbl : _root_.Int64
  peak_init_win : _root_.Int64

def AcrH2HpackH2settingsvals_valid (s : AcrH2HpackH2settingsvals) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.err_code /\ _root_.AlienTypedPrelude.alienInFix61I64 s.hdr_tbl /\ _root_.AlienTypedPrelude.alienInFix61I64 s.init_win /\ _root_.AlienTypedPrelude.alienInFix61I64 s.max_frame /\ _root_.AlienTypedPrelude.alienInFix61I64 s.max_streams /\ _root_.AlienTypedPrelude.alienInFix61I64 s.min_hdr_tbl /\ _root_.AlienTypedPrelude.alienInFix61I64 s.peak_init_win
def aOf_AcrH2HpackH2settingsvals (s : AcrH2HpackH2settingsvals) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_h2_hpack/h2settingsvals" :: [_root_.AlienTypedPrelude.aOfBool s.ok, _root_.AlienTypedPrelude.aOfI64 s.err_code, _root_.AlienTypedPrelude.aOfI64 s.hdr_tbl, _root_.AlienTypedPrelude.aOfI64 s.init_win, _root_.AlienTypedPrelude.aOfI64 s.max_frame, _root_.AlienTypedPrelude.aOfI64 s.max_streams, _root_.AlienTypedPrelude.aOfI64 s.min_hdr_tbl, _root_.AlienTypedPrelude.aOfI64 s.peak_init_win])

structure AcrH2HpackH2hufftable where
  codes : (_root_.Array _root_.Int64)
  lens : (_root_.Array _root_.Int64)
  trie_left : (_root_.Array _root_.Int64)
  trie_right : (_root_.Array _root_.Int64)
  trie_sym : (_root_.Array _root_.Int64)

def AcrH2HpackH2hufftable_valid (s : AcrH2HpackH2hufftable) : Prop := True
def aOf_AcrH2HpackH2hufftable (s : AcrH2HpackH2hufftable) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_h2_hpack/h2hufftable" :: [_root_.AlienTypedPrelude.aOfI64Arr s.codes, (_root_.AlienTypedPrelude.aOfBoxedVec _root_.AlienTypedPrelude.aOfI64) s.lens, _root_.AlienTypedPrelude.aOfI64Arr s.trie_left, _root_.AlienTypedPrelude.aOfI64Arr s.trie_right, _root_.AlienTypedPrelude.aOfI64Arr s.trie_sym])

structure AcrH2HpackHufftrieacc where
  left : (_root_.Array _root_.Int64)
  right : (_root_.Array _root_.Int64)
  syms : (_root_.Array _root_.Int64)
  alloc : _root_.Int64

def AcrH2HpackHufftrieacc_valid (s : AcrH2HpackHufftrieacc) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.alloc
def aOf_AcrH2HpackHufftrieacc (s : AcrH2HpackHufftrieacc) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_h2_hpack/hufftrieacc" :: [_root_.AlienTypedPrelude.aOfI64Arr s.left, _root_.AlienTypedPrelude.aOfI64Arr s.right, _root_.AlienTypedPrelude.aOfI64Arr s.syms, _root_.AlienTypedPrelude.aOfI64 s.alloc])

def acr_h2_hpack_fx_min (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_a) (__xal_var_b))) then (__xal_var_a) else (__xal_var_b))

theorem acr_h2_hpack_fx_min_aval_bridge (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_a) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_b) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_fx_min (_root_.AlienTypedPrelude.aOfI64 __xal_var_a) (_root_.AlienTypedPrelude.aOfI64 __xal_var_b) = _root_.AlienTypedPrelude.aOfI64 (acr_h2_hpack_fx_min __xal_var_a __xal_var_b) := by
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_fx_min, acr_h2_hpack_fx_min, _hfx0, _hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_credit_over_p (__xal_var_win : _root_.Int64) (__xal_var_inc : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Gt ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_win) (__xal_var_inc))) ((_root_.Int64.ofInt ((2147483647 : _root_.Int)))))

theorem acr_h2_hpack_credit_over_p_aval_bridge (__xal_var_win : _root_.Int64) (__xal_var_inc : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_win) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_inc) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_credit_over_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_win) (_root_.AlienTypedPrelude.aOfI64 __xal_var_inc) = _root_.AlienTypedPrelude.aOfBool (acr_h2_hpack_credit_over_p __xal_var_win __xal_var_inc) := by
  have _he0 : (_root_.Int64.ofInt 2147483647).toInt = 2147483647 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 2147483647 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 2147483647) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 2147483647) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_credit_over_p, acr_h2_hpack_credit_over_p, _hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_send_quota (__xal_var_conn_45_win : _root_.Int64) (__xal_var_stream_45_win : _root_.Int64) (__xal_var_max_45_frame : _root_.Int64) (__xal_var_rem : _root_.Int64) (__xal_var_room : _root_.Int64) : _root_.Int64 :=
  (_root_.AcrH2FlowExtracted.AlienNative.acr_h2_hpack_fx_min (_root_.AcrH2FlowExtracted.AlienNative.acr_h2_hpack_fx_min __xal_var_conn_45_win __xal_var_stream_45_win) (_root_.AcrH2FlowExtracted.AlienNative.acr_h2_hpack_fx_min (_root_.AcrH2FlowExtracted.AlienNative.acr_h2_hpack_fx_min __xal_var_max_45_frame __xal_var_rem) __xal_var_room))

-- [unbridged: manual conditional AVal bridge required; reason: acr_h2_hpack_send_quota outside total auto-bridge fragment]

def acr_h2_hpack_body_fits_p (__xal_var_blen : _root_.Int64) (__xal_var_conn_45_win : _root_.Int64) (__xal_var_stream_45_win : _root_.Int64) (__xal_var_max_45_frame : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_blen) (__xal_var_conn_45_win))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_blen) (__xal_var_stream_45_win))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_blen) (__xal_var_max_45_frame)))))

theorem acr_h2_hpack_body_fits_p_aval_bridge (__xal_var_blen : _root_.Int64) (__xal_var_conn_45_win : _root_.Int64) (__xal_var_stream_45_win : _root_.Int64) (__xal_var_max_45_frame : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_blen) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_conn_45_win) (_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_stream_45_win) (_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_max_45_frame) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_body_fits_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_blen) (_root_.AlienTypedPrelude.aOfI64 __xal_var_conn_45_win) (_root_.AlienTypedPrelude.aOfI64 __xal_var_stream_45_win) (_root_.AlienTypedPrelude.aOfI64 __xal_var_max_45_frame) = _root_.AlienTypedPrelude.aOfBool (acr_h2_hpack_body_fits_p __xal_var_blen __xal_var_conn_45_win __xal_var_stream_45_win __xal_var_max_45_frame) := by
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_body_fits_p, acr_h2_hpack_body_fits_p, _hfx0, _hfx1, _hfx2, _hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_batch_room (__xal_var_used : _root_.Int64) (__xal_var_cap : _root_.Int64) (__xal_var_rem : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_fill := (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_cap) (__xal_var_used))) ((_root_.Int64.ofInt ((9 : _root_.Int))))); (if ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_fill) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fill) (__xal_var_rem))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fill) ((_root_.Int64.ofInt ((1024 : _root_.Int)))))))))) then ((__xal_var_fill).toInt) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_cap) ((_root_.Int64.ofInt ((9 : _root_.Int)))))) then (((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_cap) ((_root_.Int64.ofInt ((9 : _root_.Int)))))).toInt) else ((1 : _root_.Int)))))))

theorem acr_h2_hpack_batch_room_aval_bridge (__xal_var_used : _root_.Int64) (__xal_var_cap : _root_.Int64) (__xal_var_rem : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_used) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_cap) (_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_rem) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_batch_room (_root_.AlienTypedPrelude.aOfI64 __xal_var_used) (_root_.AlienTypedPrelude.aOfI64 __xal_var_cap) (_root_.AlienTypedPrelude.aOfI64 __xal_var_rem) = _root_.AlienTypedPrelude.aOfI64 (acr_h2_hpack_batch_room __xal_var_used __xal_var_cap __xal_var_rem) := by
  have _he0 : (_root_.Int64.ofInt 9).toInt = 9 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 9 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 9) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 9) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 1024).toInt = 1024 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 1024 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1024) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1024) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he3 : (_root_.Int64.ofInt 1).toInt = 1 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl3 : _root_.AlienPrelude.AVal.int 1 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1) := by rw [_root_.AlienTypedPrelude.aOfI64, _he3]
  have _hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_batch_room, acr_h2_hpack_batch_room, _hfx0, _hfx1, _hfx2, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_recv_over_p (__xal_var_flen : _root_.Int64) (__xal_var_win : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Gt (__xal_var_flen) (__xal_var_win))

theorem acr_h2_hpack_recv_over_p_aval_bridge (__xal_var_flen : _root_.Int64) (__xal_var_win : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_flen) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_win) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_recv_over_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_flen) (_root_.AlienTypedPrelude.aOfI64 __xal_var_win) = _root_.AlienTypedPrelude.aOfBool (acr_h2_hpack_recv_over_p __xal_var_flen __xal_var_win) := by
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_recv_over_p, acr_h2_hpack_recv_over_p, _hfx0, _hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_recv_credit (__xal_var_consumed : _root_.Int64) (__xal_var_flen : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Add (__xal_var_consumed) (__xal_var_flen))

theorem acr_h2_hpack_recv_credit_aval_bridge (__xal_var_consumed : _root_.Int64) (__xal_var_flen : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_consumed) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_flen) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_recv_credit (_root_.AlienTypedPrelude.aOfI64 __xal_var_consumed) (_root_.AlienTypedPrelude.aOfI64 __xal_var_flen) = _root_.AlienTypedPrelude.aOfI64 (acr_h2_hpack_recv_credit __xal_var_consumed __xal_var_flen) := by
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_recv_credit, acr_h2_hpack_recv_credit, _hfx0, _hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_recv_refill_p (__xal_var_credit : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Ge (__xal_var_credit) ((_root_.Int64.ofInt ((16384 : _root_.Int)))))

theorem acr_h2_hpack_recv_refill_p_aval_bridge (__xal_var_credit : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_credit) :
    _root_.AcrH2FlowExtracted.acr_h2_hpack_recv_refill_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_credit) = _root_.AlienTypedPrelude.aOfBool (acr_h2_hpack_recv_refill_p __xal_var_credit) := by
  have _he0 : (_root_.Int64.ofInt 16384).toInt = 16384 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 16384 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16384) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16384) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.AcrH2FlowExtracted.acr_h2_hpack_recv_refill_p, acr_h2_hpack_recv_refill_p, _hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_h2_hpack_recv_win_next (__xal_var_win : _root_.Int64) (__xal_var_flen : _root_.Int64) (__xal_var_credit : _root_.Int64) (__xal_var_refill : _root_.Bool) : _root_.Int64 :=
  (if (__xal_var_refill) then ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_win) (__xal_var_flen))) (__xal_var_credit))) else ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_win) (__xal_var_flen))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_h2_hpack_recv_win_next outside total auto-bridge fragment]

def acr_h2_hpack_recv_owed_next (__xal_var_credit : _root_.Int64) (__xal_var_refill : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (__xal_var_refill) then ((0 : _root_.Int)) else ((__xal_var_credit).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_h2_hpack_recv_owed_next outside total auto-bridge fragment]

def acr_h2_hpack_hpack_entry_size (__xal_var_name : (_root_.Array _root_.UInt8)) (__xal_var_val : (_root_.Array _root_.UInt8)) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Add ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_name).size)))) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_val).size)))))) ((_root_.Int64.ofInt ((32 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_h2_hpack_hpack_entry_size outside total auto-bridge fragment]

end AlienNative

end AcrH2FlowExtracted
