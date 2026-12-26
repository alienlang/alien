-- @alien-proof: proof-of-unshipped
-- This file does not detect regressions in shipped .aln code.
-- The extracted sources are example programs: examples/wasm_embedded/crc8_frame.aln,
--   examples/wasm_embedded/dsp_signal.aln, examples/wasm_embedded/interlock_fsm.aln.
/- Native Int64 results agree with the extracted integer projections used by
   EmbeddedKitProofs. These equalities transfer its behavioral claims without
   altering the original proof statements or the generated files. -/

import Crc8FrameExtracted
import InterlockExtracted
import DspSignalExtracted

namespace EmbeddedKitNativeBridges

open AlienPrelude AlienTypedPrelude

private theorem fxAnd_toInt (a b : Int64) : (aFx61And a b).toInt = aFxAndInt a.toInt b.toInt := by
  simp only [aFx61And, aFx61OfInt_toInt, aFxAndInt, alien_fxWrap_idemp]

private theorem fxOr_toInt (a b : Int64) : (aFx61Or a b).toInt = aFxOrInt a.toInt b.toInt := by
  simp only [aFx61Or, aFx61OfInt_toInt, aFxOrInt, alien_fxWrap_idemp]

private theorem fxXor_toInt (a b : Int64) : (aFx61Xor a b).toInt = aFxXorInt a.toInt b.toInt := by
  simp only [aFx61Xor, aFx61OfInt_toInt, aFxXorInt, alien_fxWrap_idemp]

private theorem fxShlLit_toInt (a : Int64) (k : Int) : (aFx61ShlLit a k).toInt = aFxShlInt a.toInt k := by
  simp only [aFx61ShlLit, aFx61OfInt_toInt, aFxShlInt, alien_fxWrap_idemp]

private theorem fxShrLit_toInt (a : Int64) (k : Int) : (aFx61ShrLit a k).toInt = aFxShrInt a.toInt k := by
  simp only [aFx61ShrLit, aFx61OfInt_toInt, aFxShrInt, alien_fxWrap_idemp]

private theorem fxAnd_wrap (a b : Int) : aFxWrap (aFxAndInt a b) = aFxAndInt a b := by
  simp only [aFxAndInt, alien_fxWrap_idemp]

theorem crc8_bit_native_eq (c : Int64) :
    (Crc8FrameExtracted.AlienNative.crc8_bit c).toInt = Crc8FrameExtracted.crc8_bit_typed c.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.crc8_bit, Crc8FrameExtracted.crc8_bit_typed,
    aFx61Eq, fxAnd_toInt, fxAnd_wrap, decide_eq_true_eq, dite_eq_ite, apply_ite Int64.toInt,
    fxXor_toInt, fxShlLit_toInt, show (Int64.ofInt 128).toInt = 128 by decide,
    show (Int64.ofInt 255).toInt = 255 by decide, show (Int64.ofInt 7).toInt = 7 by decide,
    show (Int64.ofInt 0).toInt = 0 by decide, show aFxWrap 0 = 0 by decide]

theorem crc8_byte_native_eq (c b : Int64) :
    (Crc8FrameExtracted.AlienNative.crc8_byte c b).toInt = Crc8FrameExtracted.crc8_byte_typed c.toInt b.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.crc8_byte, Crc8FrameExtracted.crc8_byte_typed,
    crc8_bit_native_eq, fxAnd_toInt, fxXor_toInt, show (Int64.ofInt 255).toInt = 255 by decide]

theorem crc8_hdr24_native_eq (b0 b1 b2 : Int64) :
    (Crc8FrameExtracted.AlienNative.crc8_hdr24 b0 b1 b2).toInt =
      Crc8FrameExtracted.crc8_hdr24_typed b0.toInt b1.toInt b2.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.crc8_hdr24, Crc8FrameExtracted.crc8_hdr24_typed,
    crc8_byte_native_eq, show (Int64.ofInt 0).toInt = 0 by decide]

theorem frame_pack_hdr_native_eq (mt seq plen : Int64) :
    (Crc8FrameExtracted.AlienNative.frame_pack_hdr mt seq plen).toInt =
      Crc8FrameExtracted.frame_pack_hdr_typed mt.toInt seq.toInt plen.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.frame_pack_hdr, Crc8FrameExtracted.frame_pack_hdr_typed,
    crc8_hdr24_native_eq, fxAnd_toInt, fxOr_toInt, fxShlLit_toInt, show (Int64.ofInt 255).toInt = 255 by decide]

private theorem crc8_bit_wrap (x : Int) :
    aFxWrap (Crc8FrameExtracted.crc8_bit_typed x) = Crc8FrameExtracted.crc8_bit_typed x := by
  unfold Crc8FrameExtracted.crc8_bit_typed
  split <;> exact fxAnd_wrap _ _

theorem frame_verify_hdr_native_eq (hdr : Int64) :
    (Crc8FrameExtracted.AlienNative.frame_verify_hdr hdr).toInt = Crc8FrameExtracted.frame_verify_hdr_typed hdr.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.frame_verify_hdr, Crc8FrameExtracted.frame_verify_hdr_typed,
    crc8_hdr24_native_eq, fxAnd_toInt, fxShrLit_toInt, show (Int64.ofInt 255).toInt = 255 by decide,
    aFx61Eq, decide_eq_true_eq, fxAnd_wrap, dite_eq_ite, crc8_bit_wrap,
    Crc8FrameExtracted.crc8_hdr24_typed, Crc8FrameExtracted.crc8_byte_typed]
  split <;> rfl

theorem interlock_pack_native_eq (ind sens therm flt tok : Int64) :
    (InterlockExtracted.AlienNative.interlock_pack ind sens therm flt tok).toInt =
      InterlockExtracted.interlock_pack_typed ind.toInt sens.toInt therm.toInt flt.toInt tok.toInt := by
  simp only [InterlockExtracted.AlienNative.interlock_pack, InterlockExtracted.interlock_pack_typed,
    fxAnd_toInt, fxOr_toInt, fxShlLit_toInt, show (Int64.ofInt 1).toInt = 1 by decide]

theorem interlock_step_native_eq (st act : Int64) (hact : alienInFix61I64 act) :
    (InterlockExtracted.AlienNative.interlock_step st act).toInt =
      InterlockExtracted.interlock_step_typed st.toInt act.toInt := by
  simp only [InterlockExtracted.AlienNative.interlock_step, InterlockExtracted.interlock_step_typed,
    apply_ite Int64.toInt, interlock_pack_native_eq, fxAnd_toInt, fxShrLit_toInt, fxAnd_wrap,
    aFx61Eq, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite, or_assoc, alien_fxWrap_of_bounds hact,
    show (Int64.ofInt 0).toInt = 0 by decide, show (Int64.ofInt 1).toInt = 1 by decide,
    show (Int64.ofInt 2).toInt = 2 by decide, show (Int64.ofInt 3).toInt = 3 by decide,
    show (Int64.ofInt 4).toInt = 4 by decide, show (Int64.ofInt 5).toInt = 5 by decide,
    show (Int64.ofInt 6).toInt = 6 by decide, show (Int64.ofInt 7).toInt = 7 by decide,
    show (Int64.ofInt 8).toInt = 8 by decide,
    show aFxWrap 0 = 0 by decide, show aFxWrap 1 = 1 by decide,
    show aFxWrap 2 = 2 by decide, show aFxWrap 3 = 3 by decide,
    show aFxWrap 4 = 4 by decide, show aFxWrap 5 = 5 by decide,
    show aFxWrap 6 = 6 by decide, show aFxWrap 7 = 7 by decide,
    show aFxWrap 8 = 8 by decide]

private theorem fxShr_toInt (a b : Int64) : (aFx61Shr a b).toInt = aFxShrInt a.toInt b.toInt := by
  simp only [aFx61Shr, aFx61OfInt_toInt, aFxShrInt, alien_fxWrap_idemp]

private theorem fxSub_toInt (a b : Int64) : (aFx61Sub a b).toInt = aFxSubInt a.toInt b.toInt := by
  simp only [aFx61Sub, aFx61OfInt_toInt, aFxSubInt, alien_fxWrap_idemp]

private theorem fxSub_wrap (a b : Int) : aFxWrap (aFxSubInt a b) = aFxSubInt a b := by
  simp only [aFxSubInt, alien_fxWrap_idemp]

theorem replay_window_accept_native_eq (hw mask seq : Int64)
    (hhw : alienInFix61I64 hw) (hseq : alienInFix61I64 seq) :
    (Crc8FrameExtracted.AlienNative.replay_window_accept hw mask seq).toInt =
      Crc8FrameExtracted.replay_window_accept_typed hw.toInt mask.toInt seq.toInt := by
  simp only [Crc8FrameExtracted.AlienNative.replay_window_accept, Crc8FrameExtracted.replay_window_accept_typed,
    aFx61Lt, aFx61Gt, aFx61Eq, decide_eq_true_eq, Bool.or_eq_true, dite_eq_ite,
    fxSub_toInt, fxSub_wrap, fxShr_toInt, fxAnd_toInt, fxAnd_wrap,
    alien_fxWrap_of_bounds hhw, alien_fxWrap_of_bounds hseq,
    show aFxWrap 0 = 0 by decide, show aFxWrap 31 = 31 by decide,
    show (Int64.ofInt 0).toInt = 0 by decide, show (Int64.ofInt 1).toInt = 1 by decide,
    show (Int64.ofInt 31).toInt = 31 by decide]
  split
  . rfl
  . split
    . rfl
    . split
      . rfl
      . split <;> rfl

theorem interlock_is_safe_native_eq (st : Int64) :
    (InterlockExtracted.AlienNative.interlock_is_safe st).toInt =
      InterlockExtracted.interlock_is_safe_typed st.toInt := by
  simp only [InterlockExtracted.AlienNative.interlock_is_safe, InterlockExtracted.interlock_is_safe_typed,
    aFx61Eq, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, and_assoc,
    fxAnd_toInt, fxShrLit_toInt, fxAnd_wrap, show aFxWrap 0 = 0 by decide, show aFxWrap 1 = 1 by decide,
    show (Int64.ofInt 0).toInt = 0 by decide, show (Int64.ofInt 1).toInt = 1 by decide]
  split <;> rfl

theorem dsp_ema_step_native_eq (prev cur : Int64) :
    (DspSignalExtracted.AlienNative.dsp_ema_step prev cur).toInt =
      DspSignalExtracted.dsp_ema_step_typed prev.toInt cur.toInt := by
  simp only [DspSignalExtracted.AlienNative.dsp_ema_step, DspSignalExtracted.dsp_ema_step_typed,
    fxShrLit_toInt, aFx61Add, aFx61Mul, aFx61OfInt_toInt, aFxAddInt, aFxMulInt,
    alien_fxWrap_idemp, show (Int64.ofInt 7).toInt = 7 by decide]

theorem dsp_clamp_native_eq (v lo hi : Int64)
    (hv : alienInFix61I64 v) (hlo : alienInFix61I64 lo) (hhi : alienInFix61I64 hi) :
    (DspSignalExtracted.AlienNative.dsp_clamp v lo hi).toInt =
      DspSignalExtracted.dsp_clamp_typed v.toInt lo.toInt hi.toInt := by
  simp only [DspSignalExtracted.AlienNative.dsp_clamp, DspSignalExtracted.dsp_clamp_typed,
    aFx61Lt, aFx61Gt, decide_eq_true_eq, dite_eq_ite, apply_ite Int64.toInt,
    alien_fxWrap_of_bounds hv, alien_fxWrap_of_bounds hlo, alien_fxWrap_of_bounds hhi]

#print axioms crc8_bit_native_eq
#print axioms crc8_byte_native_eq
#print axioms crc8_hdr24_native_eq
#print axioms frame_pack_hdr_native_eq
#print axioms frame_verify_hdr_native_eq
#print axioms interlock_pack_native_eq
#print axioms interlock_step_native_eq
#print axioms replay_window_accept_native_eq
#print axioms interlock_is_safe_native_eq
#print axioms dsp_ema_step_native_eq
#print axioms dsp_clamp_native_eq

end EmbeddedKitNativeBridges
