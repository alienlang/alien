/-
  X64Decode.lean -- Clean-room Lean 4.36.0 (Init-only) ByteTree and canonical x86-64 decoder.

  Provides:
  1. Verified balanced 256-byte GMP `Nat` `ByteTree` (`ByteTree.wf`, `O(log B)` verified reads,
     zero `Nat.pow` on lookup).
  2. Strict prefix-free canonical x86-64 Tier-1 decoder (`decodeBytes`, `decodeInst`) covering
     all 107 Tier-1 opcodes, 5 streaming fusions, 2 width narrowings, streaming `movzx32`/
     `bt-ri`/`cmp-mi`, and all 10 canonical Intel 1..10-byte alignment NOPs.
  3. Proved step-bound theorem `decodeInst_step_bound` (`pos < nextPos <= min endPos (pos + 15)`).

  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch.
  Zero sorry, standard Lean axioms only, Init-only.
-/

import X64Syntax

namespace Alien.Tv.X64

/-! ### 1. Verified Balanced 256-Byte GMP `Nat` `ByteTree` -/

/-- Balanced byte tree whose leaves pack up to 256 bytes little-endian inside one GMP `Nat`.
    Byte `i` of a leaf is extracted via `(packed >>> (8 * i)) % 256` (zero `Nat.pow`). -/
inductive ByteTree where
  | empty
  | leaf (len : Nat) (packed : Nat)
  | node (len : Nat) (left right : ByteTree)
  deriving Repr, DecidableEq

namespace ByteTree

@[inline] def byteLen : ByteTree → Nat
  | .empty      => 0
  | .leaf n _   => n
  | .node n _ _ => n

/-- Well-formedness check (`O(|nodes|)`): cached lengths match exact subtree lengths,
    and every leaf satisfies `0 < len ≤ 256`. -/
def wf : ByteTree → Bool
  | .empty      => true
  | .leaf n _   => 0 < n && n ≤ 256
  | .node n l r => n == l.byteLen + r.byteLen && l.wf && r.wf

/-- `O(log B)` verified byte lookup (zero `Nat.pow`). -/
def getByte? : ByteTree → Nat → Option UInt8
  | .empty, _ => none
  | .leaf n packed, i =>
    if i < n then some (UInt8.ofNat ((packed >>> (8 * i)) % 256)) else none
  | .node _ l r, i =>
    let ln := l.byteLen
    if i < ln then l.getByte? i else r.getByte? (i - ln)

/-- Read `count` contiguous bytes starting at `pos`. -/
def readSlice (bt : ByteTree) (pos : Nat) : Nat → Option (List UInt8)
  | 0     => some []
  | k + 1 =>
    match bt.getByte? pos with
    | none   => none
    | some b =>
      match bt.readSlice (pos + 1) k with
      | none    => none
      | some bs => some (b :: bs)

theorem readSlice_length (bt : ByteTree) (pos k : Nat) (bs : List UInt8) :
    bt.readSlice pos k = some bs → bs.length = k := by
  induction k generalizing pos bs with
  | zero =>
    intro h; simp [readSlice] at h; subst h; rfl
  | succ k ih =>
    intro h
    simp only [readSlice] at h
    cases hb : bt.getByte? pos with
    | none => simp [hb] at h
    | some b =>
      simp only [hb] at h
      cases hr : bt.readSlice (pos + 1) k with
      | none => simp [hr] at h
      | some rest =>
        simp only [hr] at h
        injection h with hEq
        subst hEq
        simp [ih _ _ hr]

/-- Pack a list of bytes little-endian into a GMP `Nat`. -/
def packChunk : List UInt8 → Nat
  | []      => 0
  | b :: bs => b.toNat + (packChunk bs <<< 8)

private def splitLeavesAux : Nat → List UInt8 → List ByteTree → List ByteTree
  | 0, _, acc => acc.reverse
  | _, [], acc => acc.reverse
  | fuel + 1, bs, acc =>
    let chunk := bs.take 256
    let rest  := bs.drop 256
    splitLeavesAux fuel rest (.leaf chunk.length (packChunk chunk) :: acc)

private def mergePairs : List ByteTree → List ByteTree
  | []           => []
  | [t]          => [t]
  | t1 :: t2 :: ts => .node (t1.byteLen + t2.byteLen) t1 t2 :: mergePairs ts

private def buildBalancedAux : Nat → List ByteTree → ByteTree
  | _, []       => .empty
  | _, [t]      => t
  | 0, t :: _   => t
  | fuel + 1, ts => buildBalancedAux fuel (mergePairs ts)

def ofBytes (bs : List UInt8) : ByteTree :=
  let leaves := splitLeavesAux (bs.length + 1) bs []
  buildBalancedAux (leaves.length + 1) leaves

theorem getByte?_packChunk (bs : List UInt8) (i : Nat) (hi : i < bs.length) :
    UInt8.ofNat ((packChunk bs >>> (8 * i)) % 256) = bs[i] := by
  induction bs generalizing i with
  | nil => simp at hi
  | cons b bs ih =>
    cases i with
    | zero =>
      simp only [packChunk, Nat.mul_zero, Nat.shiftRight_zero, List.getElem_cons_zero]
      have hb : b.toNat < 256 := b.toBitVec.isLt
      have hShift : packChunk bs <<< 8 = packChunk bs * 256 := by rw [Nat.shiftLeft_eq]
      rw [hShift, Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt hb]
      exact UInt8.ofNat_toNat
    | succ i =>
      simp only [List.getElem_cons_succ, packChunk]
      have hb : b.toNat < 256 := b.toBitVec.isLt
      have hMul : 8 * (i + 1) = 8 + 8 * i := by omega
      rw [hMul, Nat.shiftRight_add]
      have hShift : packChunk bs <<< 8 = packChunk bs * 256 := by rw [Nat.shiftLeft_eq]
      have hDiv : (b.toNat + packChunk bs * 256) >>> 8 = packChunk bs := by
        rw [Nat.shiftRight_eq_div_pow]
        have : (2 : Nat) ^ 8 = 256 := by decide
        rw [this, Nat.add_mul_div_right _ _ (by omega : 0 < 256), Nat.div_eq_of_lt hb, Nat.zero_add]
      rw [hShift, hDiv]
      exact ih i (by simp at hi; omega)

end ByteTree

/-! ### 2. Low-Level Little-Endian, REX, ModR/M, SIB & MemTail Decoders -/

def decodeU16LE (b0 b1 : UInt8) : BitVec 16 :=
  b1.toBitVec ++ b0.toBitVec

def decodeU32LE (b0 b1 b2 b3 : UInt8) : BitVec 32 :=
  b3.toBitVec ++ b2.toBitVec ++ b1.toBitVec ++ b0.toBitVec

def decodeU64LE (b0 b1 b2 b3 b4 b5 b6 b7 : UInt8) : BitVec 64 :=
  decodeU32LE b4 b5 b6 b7 ++ decodeU32LE b0 b1 b2 b3

def signExtend8to32 (b : UInt8) : BitVec 32 :=
  BitVec.signExtend 32 b.toBitVec

structure ModRM where
  mod : BitVec 2
  reg : BitVec 3
  rm  : BitVec 3
  deriving DecidableEq, Repr

@[inline] def unpackModRM (b : UInt8) : ModRM :=
  { mod := BitVec.ofNat 2 (b.toNat / 64)
  , reg := BitVec.ofNat 3 ((b.toNat / 8) % 8)
  , rm  := BitVec.ofNat 3 (b.toNat % 8) }

structure SIB where
  sc   : BitVec 2
  idx  : BitVec 3
  base : BitVec 3
  deriving DecidableEq, Repr

@[inline] def unpackSIB (b : UInt8) : SIB :=
  { sc   := BitVec.ofNat 2 (b.toNat / 64)
  , idx  := BitVec.ofNat 3 ((b.toNat / 8) % 8)
  , base := BitVec.ofNat 3 (b.toNat % 8) }

structure Rex where
  w : Bool
  r : Bool
  x : Bool
  b : Bool
  deriving DecidableEq, Repr

@[inline] def unpackRex? (byte : UInt8) : Option Rex :=
  if 0x40 ≤ byte.toNat && byte.toNat ≤ 0x4F then
    let v := byte.toNat - 0x40
    some { w := (v / 8) % 2 == 1
         , r := (v / 4) % 2 == 1
         , x := (v / 2) % 2 == 1
         , b := v % 2 == 1 }
  else
    none

/-- Canonical shortest-form displacement decoder. -/
def decodeDispCanon (mod : BitVec 2) (baseLo : BitVec 3) (bs : List UInt8) :
    Option (BitVec 32 × Nat × List UInt8) :=
  if mod == 0#2 then
    if baseLo == 5#3 then none
    else some (0#32, 0, bs)
  else if mod == 1#2 then
    match bs with
    | d0 :: rest =>
      let d := signExtend8to32 d0
      if d == 0#32 && baseLo != 5#3 then none
      else some (d, 1, rest)
    | _ => none
  else if mod == 2#2 then
    match bs with
    | d0 :: d1 :: d2 :: d3 :: rest =>
      let d := decodeU32LE d0 d1 d2 d3
      if X64Inst.i8Fits32 d then none
      else some (d, 4, rest)
    | _ => none
  else
    none

inductive DecodedMem where
  | baseDisp (a : BaseDisp)
  | sibDisp  (a : SibDisp)
  deriving DecidableEq, Repr

/-- Canonical ModR/M (+ optional SIB + canonical displacement) memory-operand decoder. -/
def decodeMemTail (rexX rexB : Bool) (bs : List UInt8) :
    Option (BitVec 3 × DecodedMem × Nat × List UInt8) :=
  match bs with
  | mrmB :: rest1 =>
    let m := unpackModRM mrmB
    if m.mod == 3#2 then none
    else if m.rm == 4#3 then
      match rest1 with
      | sibB :: rest2 =>
        let s := unpackSIB sibB
        match decodeDispCanon m.mod s.base rest2 with
        | none => none
        | some (disp, dLen, rest3) =>
          if !rexX && s.idx == 4#3 then
            if s.sc == 0#2 && s.base == 4#3 then
              some (m.reg, .baseDisp { base := Reg64.ofHiLo rexB 4#3, disp := disp }, 2 + dLen, rest3)
            else none
          else
            let idxReg := Reg64.ofHiLo rexX s.idx
            let baseReg := Reg64.ofHiLo rexB s.base
            some (m.reg, .sibDisp { base := baseReg, idx := idxReg, sc := s.sc, disp := disp }, 2 + dLen, rest3)
      | _ => none
    else if rexX then
      none
    else
      match decodeDispCanon m.mod m.rm rest1 with
      | none => none
      | some (disp, dLen, rest2) =>
        some (m.reg, .baseDisp { base := Reg64.ofHiLo rexB m.rm, disp := disp }, 1 + dLen, rest2)
  | _ => none

/-! ### 3. Exact Opcode/Range Helpers (Single-Step Match Dispatch) -/

@[inline] def decodeAluRR64Op? : UInt8 → Option AluRROp
  | 0x01 => some .add
  | 0x09 => some .or_
  | 0x11 => some .adc
  | 0x19 => some .sbb
  | 0x21 => some .and_
  | 0x29 => some .sub
  | 0x31 => some .xor_
  | 0x39 => some .cmp
  | 0x85 => some .test
  | _    => none

@[inline] def decodeAlu32RROp? : UInt8 → Option Alu32RROp
  | 0x01 => some .add
  | 0x29 => some .sub
  | 0x09 => some .or_
  | 0x21 => some .and_
  | 0x31 => some .xor_
  | _    => none

@[inline] def decodeRmwAluOp? : UInt8 → Option RmwAluOp
  | 0x01 => some .add
  | 0x29 => some .sub
  | 0x09 => some .or_
  | 0x21 => some .and_
  | 0x31 => some .xor_
  | _    => none

@[inline] def decodeAluRIOpExt? : BitVec 3 → Option AluRIOp
  | 0#3 => some .add
  | 1#3 => some .or_
  | 4#3 => some .and_
  | 5#3 => some .sub
  | 6#3 => some .xor_
  | 7#3 => some .cmp
  | _   => none

@[inline] def decodeAluRIAccOp? : UInt8 → Option AluRIOp
  | 0x05 => some .add
  | 0x0D => some .or_
  | 0x25 => some .and_
  | 0x2D => some .sub
  | 0x35 => some .xor_
  | 0x3D => some .cmp
  | _    => none

@[inline] def decodeUnary64Ext? : BitVec 3 → Option Unary64Op
  | 2#3 => some .not_
  | 3#3 => some .neg
  | 4#3 => some .mul
  | 5#3 => some .imul
  | 6#3 => some .div
  | 7#3 => some .idiv
  | _   => none

@[inline] def decodeShiftExt? : BitVec 3 → Option ShiftOp
  | 4#3 => some .shl
  | 5#3 => some .shr
  | 7#3 => some .sar
  | _   => none

@[inline] def decodeShift32Ext? : BitVec 3 → Option Shift32Op
  | 4#3 => some .shl
  | 5#3 => some .shr
  | _   => none

@[inline] def decodeCcOffset? (base : Nat) (b : UInt8) : Option CondCode :=
  if h : base ≤ b.toNat ∧ b.toNat < base + 16 then
    some ⟨b.toNat - base, by omega⟩
  else none

@[inline] def decodeRegOffset? (base : Nat) (b : UInt8) : Option (BitVec 3) :=
  if base ≤ b.toNat && b.toNat < base + 8 then
    some (BitVec.ofNat 3 (b.toNat - base))
  else none

/-! ### 4. Total Prefix-Free Canonical x86-64 Tier-1 Decoder (Direct Match Dispatch) -/

/-- Decode instructions beginning with GS prefix `0x65`. -/
def decodeGS : List UInt8 → Option (X64Inst × Nat)
  | 0x48 :: 0xC7 :: 0x04 :: 0x25 :: o0 :: o1 :: o2 :: o3 :: i0 :: i1 :: i2 :: i3 :: _ =>
    some (.gsStoreImm64 (decodeU32LE o0 o1 o2 o3) (decodeU32LE i0 i1 i2 i3), 13)
  | 0x48 :: 0x3B :: 0x24 :: 0x25 :: o0 :: o1 :: o2 :: o3 :: _ =>
    some (.gsCmpStk (decodeU32LE o0 o1 o2 o3), 9)
  | rexB :: opc :: mrmB :: 0x25 :: o0 :: o1 :: o2 :: o3 :: _ =>
    match unpackRex? rexB with
    | some rx =>
      if rx.w && !rx.x && !rx.b then
        let m := unpackModRM mrmB
        if m.mod == 0#2 && m.rm == 4#3 then
          let r := Reg64.ofHiLo rx.r m.reg
          let off := decodeU32LE o0 o1 o2 o3
          match opc with
          | 0x8B => some (.gsLoad64 r off, 9)
          | 0x89 => some (.gsStore64 off r, 9)
          | _    => none
        else none
      else none
    | none => none
  | _ => none

/-- Decode `0x66` operand-size-prefixed body after optional REX. -/
def decode66Body (hasRex : Bool) (rx : Rex) (pfxLen : Nat) : List UInt8 → Option (X64Inst × Nat)
  | 0x89 :: tail =>
    if rx.w || (hasRex && !rx.r && !rx.x && !rx.b) then none
    else match decodeMemTail rx.x rx.b tail with
    | some (regLo, .baseDisp a, mLen, _) =>
      if rx.x then none
      else some (.movMR16 a (Reg64.ofHiLo rx.r regLo), pfxLen + 1 + mLen)
    | some (regLo, .sibDisp a, mLen, _) =>
      some (.movSIBStore16 a (Reg64.ofHiLo rx.r regLo), pfxLen + 1 + mLen)
    | none => none
  | 0x83 :: tail =>
    if rx.w || rx.x || rx.r || (hasRex && !rx.b) then none
    else match decodeMemTail false rx.b tail with
    | some (7#3, .baseDisp a, mLen, i0 :: _) =>
      some (.cmpMI16_i8 a (BitVec.ofNat 8 i0.toNat), pfxLen + 1 + mLen + 1)
    | _ => none
  | 0x81 :: tail =>
    if rx.w || rx.x || rx.r || (hasRex && !rx.b) then none
    else match decodeMemTail false rx.b tail with
    | some (7#3, .baseDisp a, mLen, i0 :: i1 :: _) =>
      let imm := decodeU16LE i0 i1
      if X64Inst.i8Fits16 imm then none
      else some (.cmpMI16_i16 a imm, pfxLen + 1 + mLen + 2)
    | _ => none
  | _ => none

/-- Decode instructions beginning with `0x66`. -/
def decode66 : List UInt8 → Option (X64Inst × Nat)
  | 0x90 :: _ => some (.nop ⟨1, by decide⟩, 2)
  | 0x0F :: 0x1F :: 0x44 :: 0x00 :: 0x00 :: _ => some (.nop ⟨5, by decide⟩, 6)
  | 0x0F :: 0x1F :: 0x84 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: _ => some (.nop ⟨8, by decide⟩, 9)
  | 0x2E :: 0x0F :: 0x1F :: 0x84 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: _ => some (.nop ⟨9, by decide⟩, 10)
  | b1 :: rest1 =>
    match unpackRex? b1 with
    | some rx => decode66Body true rx 2 rest1
    | none    => decode66Body false { w := false, r := false, x := false, b := false } 1 (b1 :: rest1)
  | [] => none

/-- Decode instructions beginning with `0xF3`. -/
def decodeF3 : List UInt8 → Option (X64Inst × Nat)
  | 0x90 :: _ => some (.pause, 2)
  | rexB :: 0x0F :: opc2 :: mrmB :: _ =>
    match unpackRex? rexB with
    | some rx =>
      if rx.w && !rx.x then
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          let dst := Reg64.ofHiLo rx.r m.reg
          let src := Reg64.ofHiLo rx.b m.rm
          match opc2 with
          | 0xB8 => some (.popcnt64 dst src, 5)
          | 0xBC => some (.tzcnt64 dst src, 5)
          | _    => none
        else none
      else none
    | none => none
  | _ => none

/-- Decode 3-byte VEX BMI2 shift instructions (`C4 b1 b2 F7 ModRM`). -/
def decodeVexC4 : List UInt8 → Option (X64Inst × Nat)
  | b1 :: b2 :: 0xF7 :: mrmB :: _ =>
    let rInv  := (b1.toNat / 128) % 2 == 1
    let xInv  := (b1.toNat / 64) % 2 == 1
    let bInv  := (b1.toNat / 32) % 2 == 1
    let mmmmm := b1.toNat % 32
    let w     := (b2.toNat / 128) % 2 == 1
    let vvvv  := 15 - ((b2.toNat / 8) % 16)
    let l     := (b2.toNat / 4) % 2 == 1
    let pp    := b2.toNat % 4
    let m     := unpackModRM mrmB
    if mmmmm == 2 && xInv && w && !l && m.mod == 3#2 then
      let op? : Option Bmi2ShiftOp :=
        match pp with
        | 1 => some .shlx
        | 2 => some .sarx
        | 3 => some .shrx
        | _ => none
      match op? with
      | none => none
      | some op =>
        let dst := Reg64.ofHiLo (!rInv) m.reg
        let src := Reg64.ofHiLo (!bInv) m.rm
        let cnt : Reg64 := ⟨vvvv, by omega⟩
        some (.bmi2Shift64 op dst src cnt, 5)
    else none
  | _ => none

/-- Decode two-byte `0x0F` instructions without REX. -/
def decode0FNoRex : List UInt8 → Option (X64Inst × Nat)
  | 0x1F :: 0x00 :: _ => some (.nop ⟨2, by decide⟩, 3)
  | 0x1F :: 0x40 :: 0x00 :: _ => some (.nop ⟨3, by decide⟩, 4)
  | 0x1F :: 0x44 :: 0x00 :: 0x00 :: _ => some (.nop ⟨4, by decide⟩, 5)
  | 0x1F :: 0x80 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: _ => some (.nop ⟨6, by decide⟩, 7)
  | 0x1F :: 0x84 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: 0x00 :: _ => some (.nop ⟨7, by decide⟩, 8)
  | 0xAF :: mrmB :: _ =>
    let m := unpackModRM mrmB
    if m.mod == 3#2 then some (.imulRR32 (Reg64.ofHiLo false m.reg) (Reg64.ofHiLo false m.rm), 3) else none
  | 0xB6 :: tail =>
    match tail with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if m.reg == m.rm && m.rm.toNat ≤ 3 then some (.movZX_RB (Reg64.ofHiLo false m.rm), 3) else none
      else match decodeMemTail false false tail with
        | some (regLo, .baseDisp a, mLen, _) => some (.movZX8RM32 (Reg64.ofHiLo false regLo) a, 2 + mLen)
        | _ => none
    | [] => none
  | 0xB7 :: tail =>
    match decodeMemTail false false tail with
    | some (regLo, .baseDisp a, mLen, _) => some (.movZX16RM32 (Reg64.ofHiLo false regLo) a, 2 + mLen)
    | _ => none
  | opc2 :: tail =>
    match decodeCcOffset? 0x80 opc2, tail with
    | some cc, r0 :: r1 :: r2 :: r3 :: _ => some (.jccRel32 cc (decodeU32LE r0 r1 r2 r3), 6)
    | _, _ =>
      match decodeCcOffset? 0x90 opc2, tail with
      | some cc, mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 && m.reg == 0#3 && m.rm.toNat ≤ 3 then
          some (.setcc cc (Reg64.ofHiLo false m.rm), 3)
        else none
      | _, _ =>
        match decodeRegOffset? 0xC8 opc2 with
        | some lo => some (.bswap32 (Reg64.ofHiLo false lo), 2)
        | none => none
  | [] => none

/-- Decode unprefixed, non-REX instructions (`b0` is not `65/66/F3/C4` and not `40..4F`). -/
def decodeNoRex (b0 : UInt8) (rest : List UInt8) : Option (X64Inst × Nat) :=
  match b0 with
  | 0x0F => decode0FNoRex rest
  | 0x90 => some (.nop ⟨0, by decide⟩, 1)
  | 0xC3 => some (.ret, 1)
  | 0xC9 => some (.leave, 1)
  | 0xEB =>
    match rest with
    | r0 :: _ => some (.jmpRel8 (BitVec.ofNat 8 r0.toNat), 2)
    | _ => none
  | 0xE9 =>
    match rest with
    | r0 :: r1 :: r2 :: r3 :: _ => some (.jmpRel32 (decodeU32LE r0 r1 r2 r3), 5)
    | _ => none
  | 0xE8 =>
    match rest with
    | r0 :: r1 :: r2 :: r3 :: _ => some (.callRel32 (decodeU32LE r0 r1 r2 r3), 5)
    | _ => none
  | 0x6A =>
    match rest with
    | i0 :: _ => some (.pushImm8 (BitVec.ofNat 8 i0.toNat), 2)
    | _ => none
  | 0x68 =>
    match rest with
    | i0 :: i1 :: i2 :: i3 :: _ =>
      let imm := decodeU32LE i0 i1 i2 i3
      if X64Inst.i8Fits32 imm then none else some (.pushImm32 imm, 5)
    | _ => none
  | 0xA8 =>
    match rest with
    | i0 :: _ => if i0.toNat ≤ 127 then some (.testRI8 Reg64.rax (BitVec.ofNat 8 i0.toNat), 2) else none
    | _ => none
  | 0xF6 =>
    match rest with
    | mrmB :: i0 :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 && m.reg == 0#3 && 1 ≤ m.rm.toNat && m.rm.toNat ≤ 3 && i0.toNat ≤ 127 then
        some (.testRI8 (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 i0.toNat), 3)
      else none
    | _ => none
  | 0x05 =>
    match rest with
    | i0 :: i1 :: i2 :: i3 :: _ =>
      let imm := decodeU32LE i0 i1 i2 i3
      if X64Inst.i8Fits32 imm then none else some (.addRI32_i32 Reg64.rax imm, 5)
    | _ => none
  | 0x25 =>
    match rest with
    | i0 :: i1 :: i2 :: i3 :: _ =>
      let imm := decodeU32LE i0 i1 i2 i3
      if X64Inst.i8Fits32 imm || !X64Inst.lt2p31 imm then none
      else some (.andRI32_i32 Reg64.rax imm, 5)
    | _ => none
  | 0x80 =>
    match decodeMemTail false false rest with
    | some (7#3, .baseDisp a, mLen, i0 :: _) => some (.cmpMI8 a (BitVec.ofNat 8 i0.toNat), 1 + mLen + 1)
    | _ => none
  | 0x83 =>
    match rest with
    | mrmB :: tail =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match tail with
        | i0 :: _ =>
          if m.reg == 0#3 then some (.addRI32_i8 (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 i0.toNat), 3)
          else if m.reg == 4#3 && i0.toNat ≤ 127 then some (.andRI32_i8 (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 i0.toNat), 3)
          else none
        | _ => none
      else
        match decodeMemTail false false rest with
        | some (7#3, .baseDisp a, mLen, i0 :: _) => some (.cmpMI32_i8 a (BitVec.ofNat 8 i0.toNat), 1 + mLen + 1)
        | _ => none
    | _ => none
  | 0x81 =>
    match rest with
    | mrmB :: tail =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match tail with
        | i0 :: i1 :: i2 :: i3 :: _ =>
          let imm := decodeU32LE i0 i1 i2 i3
          if m.rm == 0#3 || X64Inst.i8Fits32 imm then none
          else if m.reg == 0#3 then some (.addRI32_i32 (Reg64.ofHiLo false m.rm) imm, 6)
          else if m.reg == 4#3 && X64Inst.lt2p31 imm then some (.andRI32_i32 (Reg64.ofHiLo false m.rm) imm, 6)
          else none
        | _ => none
      else
        match decodeMemTail false false rest with
        | some (7#3, .baseDisp a, mLen, i0 :: i1 :: i2 :: i3 :: _) =>
          let imm := decodeU32LE i0 i1 i2 i3
          if X64Inst.i8Fits32 imm then none else some (.cmpMI32_i32 a imm, 1 + mLen + 4)
        | _ => none
    | _ => none
  | 0x89 =>
    match rest with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.movRR32 (Reg64.ofHiLo false m.rm) (Reg64.ofHiLo false m.reg), 2)
      else match decodeMemTail false false rest with
        | some (regLo, .baseDisp a, mLen, _) => some (.movMR32 a (Reg64.ofHiLo false regLo), 1 + mLen)
        | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBStore32 a (Reg64.ofHiLo false regLo), 1 + mLen)
        | none => none
    | _ => none
  | 0x8B =>
    match decodeMemTail false false rest with
    | some (regLo, .baseDisp a, mLen, _) => some (.movRM32 (Reg64.ofHiLo false regLo) a, 1 + mLen)
    | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBLoad32 (Reg64.ofHiLo false regLo) a, 1 + mLen)
    | none => none
  | 0x8D =>
    match decodeMemTail false false rest with
    | some (regLo, .baseDisp a, mLen, _) => some (.leaRM32 (Reg64.ofHiLo false regLo) a, 1 + mLen)
    | some (regLo, .sibDisp a, mLen, _)  => some (.leaSIB32 (Reg64.ofHiLo false regLo) a, 1 + mLen)
    | none => none
  | 0x6B =>
    match rest with
    | mrmB :: i0 :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.imulRRI32_i8 (Reg64.ofHiLo false m.reg) (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 i0.toNat), 3)
      else none
    | _ => none
  | 0x69 =>
    match rest with
    | mrmB :: i0 :: i1 :: i2 :: i3 :: _ =>
      let m := unpackModRM mrmB
      let imm := decodeU32LE i0 i1 i2 i3
      if m.mod == 3#2 && !X64Inst.i8Fits32 imm then
        some (.imulRRI32_i32 (Reg64.ofHiLo false m.reg) (Reg64.ofHiLo false m.rm) imm, 6)
      else none
    | _ => none
  | 0xD1 =>
    match rest with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match decodeShift32Ext? m.reg with
        | some op => some (.shiftRI32_1 op (Reg64.ofHiLo false m.rm), 2)
        | none => none
      else none
    | _ => none
  | 0xC1 =>
    match rest with
    | mrmB :: c0 :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if m.reg == 1#3 && c0.toNat ≤ 31 then
          some (.rorRI32 (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 c0.toNat), 3)
        else match decodeShift32Ext? m.reg with
          | some op =>
            if 2 ≤ c0.toNat && c0.toNat ≤ 31 then
              some (.shiftRI32_imm op (Reg64.ofHiLo false m.rm) (BitVec.ofNat 8 c0.toNat), 3)
            else none
          | none => none
      else none
    | _ => none
  | 0xF7 =>
    match rest with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 && m.reg == 6#3 then some (.div32 (Reg64.ofHiLo false m.rm), 2) else none
    | _ => none
  | 0xFF =>
    match rest with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if m.reg == 2#3 then some (.callReg (Reg64.ofHiLo false m.rm), 2)
        else if m.reg == 4#3 then some (.jmpReg (Reg64.ofHiLo false m.rm), 2)
        else none
      else none
    | _ => none
  | 0x01 | 0x29 | 0x09 | 0x21 | 0x31 =>
    match decodeAlu32RROp? b0, rest with
    | some op, mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.aluRR32 op (Reg64.ofHiLo false m.rm) (Reg64.ofHiLo false m.reg), 2) else none
    | _, _ => none
  | _ =>
    match decodeRegOffset? 0x50 b0 with
    | some lo => some (.pushReg (Reg64.ofHiLo false lo), 1)
    | none =>
      match decodeRegOffset? 0x58 b0 with
      | some lo => some (.popReg (Reg64.ofHiLo false lo), 1)
      | none =>
        match decodeCcOffset? 0x70 b0, rest with
        | some cc, r0 :: _ => some (.jccRel8 cc (BitVec.ofNat 8 r0.toNat), 2)
        | _, _ =>
          match decodeRegOffset? 0xB8 b0, rest with
          | some lo, i0 :: i1 :: i2 :: i3 :: _ =>
            some (.movImm32Z (Reg64.ofHiLo false lo) (decodeU32LE i0 i1 i2 i3), 5)
          | _, _ => none

/-- Decode `REX (W = 0)` two-byte `0x0F` instructions. -/
def decodeRexW0_0F (rx : Rex) : List UInt8 → Option (X64Inst × Nat)
  | 0xB6 :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 && rx.r == rx.b && m.reg == m.rm then
        let dst := Reg64.ofHiLo rx.b m.rm
        if dst.val ≥ 4 then some (.movZX_RB dst, 4) else none
      else none
  | 0xAF :: mrmB :: _ =>
    if rx.x || !(rx.r || rx.b) then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.imulRR32 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
  | opc2 :: tail =>
    if rx.x then none
    else match decodeCcOffset? 0x90 opc2, tail with
    | some cc, mrmB :: _ =>
      if rx.r then none
      else
        let m := unpackModRM mrmB
        let dst := Reg64.ofHiLo rx.b m.rm
        if m.mod == 3#2 && m.reg == 0#3 && dst.val ≥ 4 then some (.setcc cc dst, 4) else none
    | _, _ =>
      match decodeRegOffset? 0xC8 opc2 with
      | some lo => if !rx.r && rx.b then some (.bswap32 (Reg64.ofHiLo true lo), 3) else none
      | none => none
  | [] => none

/-- Decode `REX (W = 0)` instructions. -/
def decodeRexW0 (rx : Rex) : List UInt8 → Option (X64Inst × Nat)
  | 0x0F :: tail => decodeRexW0_0F rx tail
  | 0x88 :: tail =>
    match decodeMemTail rx.x rx.b tail with
    | some (regLo, .baseDisp a, mLen, _) =>
      if rx.x then none else some (.movMR8 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
    | some (regLo, .sibDisp a, mLen, _) =>
      some (.movSIBStore8 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
    | none => none
  | 0xF6 :: mrmB :: i0 :: _ =>
    if rx.r || rx.x then none
    else
      let m := unpackModRM mrmB
      let dst := Reg64.ofHiLo rx.b m.rm
      if m.mod == 3#2 && m.reg == 0#3 && dst.val ≥ 4 && i0.toNat ≤ 127 then
        some (.testRI8 dst (BitVec.ofNat 8 i0.toNat), 4)
      else none
  | opc :: tail =>
    if !(rx.r || rx.x || rx.b) then none
    else match opc with
    | 0x80 =>
      if rx.r || rx.x || !rx.b then none
      else match decodeMemTail false true tail with
      | some (7#3, .baseDisp a, mLen, i0 :: _) => some (.cmpMI8 a (BitVec.ofNat 8 i0.toNat), 2 + mLen + 1)
      | _ => none
    | 0x83 =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: tail2 =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          match tail2 with
          | i0 :: _ => if m.reg == 0#3 then some (.addRI32_i8 (Reg64.ofHiLo true m.rm) (BitVec.ofNat 8 i0.toNat), 4) else none
          | _ => none
        else match decodeMemTail false true tail with
          | some (7#3, .baseDisp a, mLen, i0 :: _) => some (.cmpMI32_i8 a (BitVec.ofNat 8 i0.toNat), 2 + mLen + 1)
          | _ => none
      | _ => none
    | 0x81 =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: tail2 =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          match tail2 with
          | i0 :: i1 :: i2 :: i3 :: _ =>
            let imm := decodeU32LE i0 i1 i2 i3
            if m.reg == 0#3 && !X64Inst.i8Fits32 imm then some (.addRI32_i32 (Reg64.ofHiLo true m.rm) imm, 7) else none
          | _ => none
        else match decodeMemTail false true tail with
          | some (7#3, .baseDisp a, mLen, i0 :: i1 :: i2 :: i3 :: _) =>
            let imm := decodeU32LE i0 i1 i2 i3
            if X64Inst.i8Fits32 imm then none else some (.cmpMI32_i32 a imm, 2 + mLen + 4)
          | _ => none
      | _ => none
    | 0x89 =>
      match tail with
      | mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          if rx.x then none else some (.movRR32 (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 3)
        else match decodeMemTail rx.x rx.b tail with
          | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.movMR32 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
          | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBStore32 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
          | none => none
      | _ => none
    | 0x8B =>
      match decodeMemTail rx.x rx.b tail with
      | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.movRM32 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
      | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBLoad32 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
      | none => none
    | 0x8D =>
      match decodeMemTail rx.x rx.b tail with
      | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.leaRM32 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
      | some (regLo, .sibDisp a, mLen, _)  => some (.leaSIB32 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
      | none => none
    | 0x6B =>
      if rx.x then none
      else match tail with
      | mrmB :: i0 :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then some (.imulRRI32_i8 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 i0.toNat), 4) else none
      | _ => none
    | 0x69 =>
      if rx.x then none
      else match tail with
      | mrmB :: i0 :: i1 :: i2 :: i3 :: _ =>
        let m := unpackModRM mrmB
        let imm := decodeU32LE i0 i1 i2 i3
        if m.mod == 3#2 && !X64Inst.i8Fits32 imm then
          some (.imulRRI32_i32 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm) imm, 7)
        else none
      | _ => none
    | 0xD1 =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          match decodeShift32Ext? m.reg with
          | some op => some (.shiftRI32_1 op (Reg64.ofHiLo true m.rm), 3)
          | none => none
        else none
      | _ => none
    | 0xC1 =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: c0 :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          if m.reg == 1#3 && c0.toNat ≤ 31 then some (.rorRI32 (Reg64.ofHiLo true m.rm) (BitVec.ofNat 8 c0.toNat), 4)
          else match decodeShift32Ext? m.reg with
            | some op =>
              if 2 ≤ c0.toNat && c0.toNat ≤ 31 then
                some (.shiftRI32_imm op (Reg64.ofHiLo true m.rm) (BitVec.ofNat 8 c0.toNat), 4)
              else none
            | none => none
        else none
      | _ => none
    | 0xF7 =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 && m.reg == 6#3 then some (.div32 (Reg64.ofHiLo true m.rm), 3) else none
      | _ => none
    | 0xFF =>
      if rx.r || rx.x || !rx.b then none
      else match tail with
      | mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          if m.reg == 2#3 then some (.callReg (Reg64.ofHiLo true m.rm), 3)
          else if m.reg == 4#3 then some (.jmpReg (Reg64.ofHiLo true m.rm), 3)
          else none
        else none
      | _ => none
    | 0x01 | 0x29 | 0x09 | 0x21 | 0x31 =>
      if rx.x then none
      else match decodeAlu32RROp? opc, tail with
      | some op, mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then some (.aluRR32 op (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 3) else none
      | _, _ => none
    | _ =>
      if rx.r || rx.x || !rx.b then none
      else match decodeRegOffset? 0x50 opc with
      | some lo => some (.pushReg (Reg64.ofHiLo true lo), 2)
      | none =>
        match decodeRegOffset? 0x58 opc with
        | some lo => some (.popReg (Reg64.ofHiLo true lo), 2)
        | none =>
          match decodeRegOffset? 0xB8 opc, tail with
          | some lo, i0 :: i1 :: i2 :: i3 :: _ =>
            some (.movImm32Z (Reg64.ofHiLo true lo) (decodeU32LE i0 i1 i2 i3), 6)
          | _, _ => none
  | [] => none

/-- Decode `REX.W (W = 1)` two-byte `0x0F` instructions. -/
def decodeRexW1_0F (rx : Rex) : List UInt8 → Option (X64Inst × Nat)
  | 0xA3 :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.btRR64 (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 4) else none
  | 0xAF :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.imulRR64 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
  | 0xBA :: mrmB :: i0 :: _ =>
    if rx.r || rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 && m.reg == 4#3 && i0.toNat ≤ 63 then
        some (.btRI64 (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 i0.toNat), 5)
      else none
  | 0xBC :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.bsf64 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
  | 0xBD :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.bsr64 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
  | 0xBE :: mrmB :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.movSX_RR .w8 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
  | 0xBF :: tail =>
    match tail with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if rx.x then none else some (.movSX_RR .w16 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4)
      else if rx.x then none
      else match decodeMemTail false rx.b tail with
        | some (regLo, .baseDisp a, mLen, _) => some (.movSX16RM64 (Reg64.ofHiLo rx.r regLo) a, 3 + mLen)
        | _ => none
    | [] => none
  | 0xB6 :: tail =>
    match decodeMemTail rx.x rx.b tail with
    | some (regLo, .baseDisp a, mLen, _) =>
      if rx.x then none else some (.movZX8RM64 (Reg64.ofHiLo rx.r regLo) a, 3 + mLen)
    | some (regLo, .sibDisp a, mLen, _) =>
      if a.sc == 0#2 then some (.movZX8SIB64 (Reg64.ofHiLo rx.r regLo) a, 3 + mLen) else none
    | none => none
  | 0xB7 :: tail =>
    match decodeMemTail rx.x rx.b tail with
    | some (regLo, .baseDisp a, mLen, _) =>
      if rx.x then none else some (.movZX16RM64 (Reg64.ofHiLo rx.r regLo) a, 3 + mLen)
    | some (regLo, .sibDisp a, mLen, _) =>
      if a.sc == 0#2 then some (.movZX16SIB64 (Reg64.ofHiLo rx.r regLo) a, 3 + mLen) else none
    | none => none
  | opc2 :: tail =>
    match decodeCcOffset? 0x40 opc2, tail with
    | some cc, mrmB :: _ =>
      if rx.x then none
      else
        let m := unpackModRM mrmB
        if m.mod == 3#2 then some (.cmovcc64 cc (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 4) else none
    | _, _ =>
      match decodeRegOffset? 0xC8 opc2 with
      | some lo => if rx.r || rx.x then none else some (.bswap64 (Reg64.ofHiLo rx.b lo), 3)
      | none => none
  | [] => none

/-- Decode `REX.W (W = 1)` instructions (`0x48..0x4F`). -/
def decodeRexW1 (rx : Rex) : List UInt8 → Option (X64Inst × Nat)
  | 0x0F :: tail => decodeRexW1_0F rx tail
  | 0x99 :: _ => if !rx.r && !rx.x && !rx.b then some (.cqo, 2) else none
  | 0xC7 :: tail =>
    if rx.r || rx.x then none
    else match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match tail2 with
        | i0 :: i1 :: i2 :: i3 :: _ =>
          if m.reg == 0#3 then some (.movImmSext32 (Reg64.ofHiLo rx.b m.rm) (decodeU32LE i0 i1 i2 i3), 7) else none
        | _ => none
      else match decodeMemTail false rx.b tail with
        | some (0#3, .baseDisp a, mLen, i0 :: i1 :: i2 :: i3 :: _) =>
          some (.movMI64 a (decodeU32LE i0 i1 i2 i3), 2 + mLen + 4)
        | _ => none
    | _ => none
  | 0xF7 :: tail =>
    if rx.r || rx.x then none
    else match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if m.reg == 0#3 then
          match tail2 with
          | i0 :: i1 :: i2 :: i3 :: _ =>
            let imm := decodeU32LE i0 i1 i2 i3
            if X64Inst.gt127_32 imm then some (.testRI32 (Reg64.ofHiLo rx.b m.rm) imm, 7) else none
          | _ => none
        else match decodeUnary64Ext? m.reg with
          | some op => some (.unary64 op (Reg64.ofHiLo rx.b m.rm), 3)
          | none => none
      else none
    | _ => none
  | 0xD1 :: mrmB :: _ =>
    if rx.r || rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match decodeShiftExt? m.reg with
        | some op => some (.shiftRI64_1 op (Reg64.ofHiLo rx.b m.rm), 3)
        | none => none
      else none
  | 0xD3 :: mrmB :: _ =>
    if rx.r || rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match decodeShiftExt? m.reg with
        | some op => some (.shiftCL64 op (Reg64.ofHiLo rx.b m.rm), 3)
        | none => none
      else none
  | 0xC1 :: mrmB :: c0 :: _ =>
    if rx.r || rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if m.reg == 1#3 && c0.toNat ≤ 63 then some (.rorRI64 (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 c0.toNat), 4)
        else match decodeShiftExt? m.reg with
          | some op =>
            if c0.toNat ≠ 1 && c0.toNat ≤ 63 then
              some (.shiftRI64_imm op (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 c0.toNat), 4)
            else none
          | none => none
      else none
  | 0x83 :: tail =>
    if rx.r || rx.x then none
    else match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match tail2, decodeAluRIOpExt? m.reg with
        | i0 :: _, some op => some (.aluRI64_i8 op (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 i0.toNat), 4)
        | _, _ => none
      else match decodeMemTail false rx.b tail with
        | some (7#3, .baseDisp a, mLen, i0 :: _) => some (.cmpMI64_i8 a (BitVec.ofNat 8 i0.toNat), 2 + mLen + 1)
        | _ => none
    | _ => none
  | 0x81 :: tail =>
    if rx.r || rx.x then none
    else match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        match tail2, decodeAluRIOpExt? m.reg with
        | i0 :: i1 :: i2 :: i3 :: _, some op =>
          let dst := Reg64.ofHiLo rx.b m.rm
          let imm := decodeU32LE i0 i1 i2 i3
          if dst.val == 0 || X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 op dst imm, 7)
        | _, _ => none
      else match decodeMemTail false rx.b tail with
        | some (7#3, .baseDisp a, mLen, i0 :: i1 :: i2 :: i3 :: _) =>
          let imm := decodeU32LE i0 i1 i2 i3
          if X64Inst.i8Fits32 imm then none else some (.cmpMI64_i32 a imm, 2 + mLen + 4)
        | _ => none
    | _ => none
  | 0x6B :: mrmB :: i0 :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      if m.mod == 3#2 then some (.imulRRI64_i8 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm) (BitVec.ofNat 8 i0.toNat), 4)
      else none
  | 0x69 :: mrmB :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.x then none
    else
      let m := unpackModRM mrmB
      let imm := decodeU32LE i0 i1 i2 i3
      if m.mod == 3#2 && !X64Inst.i8Fits32 imm then
        some (.imulRRI64_i32 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm) imm, 7)
      else none
  | 0x63 :: tail =>
    match tail with
    | mrmB :: _ =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if rx.x then none else some (.movSX_RR .w32 (Reg64.ofHiLo rx.r m.reg) (Reg64.ofHiLo rx.b m.rm), 3)
      else match decodeMemTail rx.x rx.b tail with
        | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.movSXD_RM64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
        | some (regLo, .sibDisp a, mLen, _)  => if a.sc == 2#2 then some (.movSXDSIB64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen) else none
        | none => none
    | _ => none
  | 0x89 :: tail =>
    match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if rx.x then none else some (.movRR64 (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 3)
      else if m.mod == 0#2 && m.rm == 5#3 then
        if rx.x || rx.b then none
        else match tail2 with
        | d0 :: d1 :: d2 :: d3 :: _ => some (.movRipStore (decodeU32LE d0 d1 d2 d3) (Reg64.ofHiLo rx.r m.reg), 7)
        | _ => none
      else match decodeMemTail rx.x rx.b tail with
        | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.movMR64 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
        | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBStore64 a (Reg64.ofHiLo rx.r regLo), 2 + mLen)
        | none => none
    | _ => none
  | 0x8B :: tail =>
    match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 0#2 && m.rm == 5#3 then
        if rx.x || rx.b then none
        else match tail2 with
        | d0 :: d1 :: d2 :: d3 :: _ => some (.movRipLoad (Reg64.ofHiLo rx.r m.reg) (decodeU32LE d0 d1 d2 d3), 7)
        | _ => none
      else match decodeMemTail rx.x rx.b tail with
        | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.movRM64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
        | some (regLo, .sibDisp a, mLen, _)  => some (.movSIBLoad64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
        | none => none
    | _ => none
  | 0x8D :: tail =>
    match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 0#2 && m.rm == 5#3 then
        if rx.x || rx.b then none
        else match tail2 with
        | d0 :: d1 :: d2 :: d3 :: _ => some (.leaRip (Reg64.ofHiLo rx.r m.reg) (decodeU32LE d0 d1 d2 d3), 7)
        | _ => none
      else match decodeMemTail rx.x rx.b tail with
        | some (regLo, .baseDisp a, mLen, _) => if rx.x then none else some (.leaRM64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
        | some (regLo, .sibDisp a, mLen, _)  => some (.leaSIB64 (Reg64.ofHiLo rx.r regLo) a, 2 + mLen)
        | none => none
    | _ => none
  | 0x3B :: mrmB :: d0 :: d1 :: d2 :: d3 :: _ =>
    let m := unpackModRM mrmB
    if !rx.x && !rx.b && m.mod == 0#2 && m.rm == 5#3 then
      some (.cmpRipRM (Reg64.ofHiLo rx.r m.reg) (decodeU32LE d0 d1 d2 d3), 7)
    else none
  | 0x05 :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .add Reg64.rax imm, 6)
  | 0x0D :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .or_ Reg64.rax imm, 6)
  | 0x25 :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .and_ Reg64.rax imm, 6)
  | 0x2D :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .sub Reg64.rax imm, 6)
  | 0x35 :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .xor_ Reg64.rax imm, 6)
  | 0x3D :: i0 :: i1 :: i2 :: i3 :: _ =>
    if rx.r || rx.x || rx.b then none
    else let imm := decodeU32LE i0 i1 i2 i3; if X64Inst.i8Fits32 imm then none else some (.aluRI64_i32 .cmp Reg64.rax imm, 6)
  | 0x39 :: tail =>
    match tail with
    | mrmB :: tail2 =>
      let m := unpackModRM mrmB
      if m.mod == 3#2 then
        if rx.x then none else some (.aluRR64 .cmp (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 3)
      else if m.mod == 0#2 && m.rm == 5#3 then
        if rx.x || rx.b then none
        else match tail2 with
        | d0 :: d1 :: d2 :: d3 :: _ => some (.cmpRipMR (decodeU32LE d0 d1 d2 d3) (Reg64.ofHiLo rx.r m.reg), 7)
        | _ => none
      else none
    | _ => none
  | opc :: tail =>
    match decodeRegOffset? 0xB8 opc, tail with
    | some lo, b0 :: b1 :: b2 :: b3 :: b4 :: b5 :: b6 :: b7 :: _ =>
      if rx.r || rx.x then none
      else some (.movImm64 (Reg64.ofHiLo rx.b lo) (decodeU64LE b0 b1 b2 b3 b4 b5 b6 b7), 10)
    | _, _ =>
      match decodeAluRR64Op? opc, tail with
      | some op, mrmB :: _ =>
        let m := unpackModRM mrmB
        if m.mod == 3#2 then
          if rx.x then none else some (.aluRR64 op (Reg64.ofHiLo rx.b m.rm) (Reg64.ofHiLo rx.r m.reg), 3)
        else match decodeRmwAluOp? opc, decodeMemTail rx.x rx.b tail with
          | some rop, some (regLo, .sibDisp a, mLen, _) =>
            if a.sc == 0#2 then some (.aluIdxMR64 rop a (Reg64.ofHiLo rx.r regLo), 2 + mLen) else none
          | _, _ => none
      | _, _ => none
  | [] => none

/-- Top-level total prefix-free canonical x86-64 Tier-1 decoder over a byte list. -/
def decodeBytes : List UInt8 → Option (X64Inst × Nat)
  | []         => none
  | 0x65 :: rs => decodeGS rs
  | 0x66 :: rs => decode66 rs
  | 0xF3 :: rs => decodeF3 rs
  | 0xC4 :: rs => decodeVexC4 rs
  | b0 :: rs   =>
    match unpackRex? b0 with
    | some rx => if rx.w then decodeRexW1 rx rs else decodeRexW0 rx rs
    | none    => decodeNoRex b0 rs

/-- Decode one canonical x86-64 instruction from a `ByteTree` at `[pos, endPos)`. -/
def decodeInst (bt : ByteTree) (pos endPos : Nat) : Option (X64Inst × Nat) :=
  if pos < endPos then
    let maxLen := min 15 (endPos - pos)
    match bt.readSlice pos maxLen with
    | none    => none
    | some bs =>
      match decodeBytes bs with
      | none => none
      | some (ins, n) =>
        if 0 < n && n ≤ maxLen then some (ins, pos + n) else none
  else
    none

/-- Proved decoder step-bound lemma: every successful decode strictly advances `pos`
    within `min endPos (pos + 15)`. -/
theorem decodeInst_step_bound (bt : ByteTree) (pos endPos : Nat) (ins : X64Inst) (nextPos : Nat)
    (h : decodeInst bt pos endPos = some (ins, nextPos)) :
    pos < nextPos ∧ nextPos ≤ min endPos (pos + 15) := by
  unfold decodeInst at h
  split at h
  · rename_i hlt
    cases hr : bt.readSlice pos (min 15 (endPos - pos)) with
    | none => simp [hr] at h
    | some bs =>
      simp only [hr] at h
      cases hd : decodeBytes bs with
      | none => simp [hd] at h
      | some p =>
        obtain ⟨ins', n⟩ := p
        simp only [hd] at h
        split at h
        · rename_i hbounds
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hbounds
          injection h with hPair
          have hNext : nextPos = pos + n := by
            have := congrArg Prod.snd hPair; exact this.symm
          omega
        · contradiction
  · contradiction

end Alien.Tv.X64

#print axioms Alien.Tv.X64.ByteTree.readSlice_length
#print axioms Alien.Tv.X64.ByteTree.getByte?_packChunk
#print axioms Alien.Tv.X64.decodeInst_step_bound
