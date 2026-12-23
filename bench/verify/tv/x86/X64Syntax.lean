/-
  X64Syntax.lean -- Clean-room Lean 4.36.0 (Init-only) x86-64 Tier-1 instruction syntax.

  Covers the complete 107-opcode Tier-1 x86-64 MIR subset emitted by `src/xa_ir_asm_enc.aln`,
  plus all 5 streaming fusions (`leave`, `and32-ri`, `lea-tag`, `rip-cmp`, `stk-guard`),
  2 canonical width narrowings (`test8`, `mov-ri` 32/sext32/64), streaming `movzx32` /
  `bt-ri` / `cmp-mi` forms, and all 10 canonical Intel 1..10-byte alignment NOPs.

  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch for Alien's Stage-3 TV pipeline.
  Zero sorry, standard Lean axioms only, Init-only.
-/

namespace Alien.Tv.X64

/-- Physical 64-bit x86-64 general-purpose register (`0 = rax .. 15 = r15`). -/
abbrev Reg64 := Fin 16

namespace Reg64

def rax : Reg64 := ⟨0, by decide⟩
def rcx : Reg64 := ⟨1, by decide⟩
def rdx : Reg64 := ⟨2, by decide⟩
def rbx : Reg64 := ⟨3, by decide⟩
def rsp : Reg64 := ⟨4, by decide⟩
def rbp : Reg64 := ⟨5, by decide⟩
def rsi : Reg64 := ⟨6, by decide⟩
def rdi : Reg64 := ⟨7, by decide⟩
def r8  : Reg64 := ⟨8, by decide⟩
def r9  : Reg64 := ⟨9, by decide⟩
def r10 : Reg64 := ⟨10, by decide⟩
def r11 : Reg64 := ⟨11, by decide⟩
def r12 : Reg64 := ⟨12, by decide⟩
def r13 : Reg64 := ⟨13, by decide⟩
def r14 : Reg64 := ⟨14, by decide⟩
def r15 : Reg64 := ⟨15, by decide⟩

@[inline] def hi (r : Reg64) : Bool := r.val ≥ 8
@[inline] def lo (r : Reg64) : BitVec 3 := BitVec.ofNat 3 (r.val % 8)

@[inline] def ofHiLo (h : Bool) (l : BitVec 3) : Reg64 :=
  ⟨(if h then 8 else 0) + l.toNat, by
    have hl : l.toNat < 8 := l.isLt
    cases h <;> simp <;> omega⟩

theorem ofHiLo_hi_lo (r : Reg64) : ofHiLo (hi r) (lo r) = r := by
  ext
  simp [ofHiLo, hi, lo]
  have hr := r.isLt
  split <;> omega

theorem hi_ofHiLo (h : Bool) (l : BitVec 3) : hi (ofHiLo h l) = h := by
  have hl : l.toNat < 8 := l.isLt
  cases h <;> simp [ofHiLo, hi] <;> omega

theorem lo_ofHiLo (h : Bool) (l : BitVec 3) : lo (ofHiLo h l) = l := by
  have hl : l.toNat < 8 := l.isLt
  apply BitVec.eq_of_toNat_eq
  cases h <;> simp [ofHiLo, lo] <;> omega

end Reg64

/-- All 16 Intel x86-64 condition-code nibbles (`0x0..0xF`).
    `xa-cc-code` emits the 14 non-parity codes (`p = 0xA`, `np = 0xB` rejected in MIR). -/
abbrev CondCode := Fin 16

namespace CondCode
def ccO  : CondCode := ⟨0,  by decide⟩
def ccNO : CondCode := ⟨1,  by decide⟩
def ccB  : CondCode := ⟨2,  by decide⟩
def ccAE : CondCode := ⟨3,  by decide⟩
def ccE  : CondCode := ⟨4,  by decide⟩
def ccNE : CondCode := ⟨5,  by decide⟩
def ccBE : CondCode := ⟨6,  by decide⟩
def ccA  : CondCode := ⟨7,  by decide⟩
def ccS  : CondCode := ⟨8,  by decide⟩
def ccNS : CondCode := ⟨9,  by decide⟩
def ccP  : CondCode := ⟨10, by decide⟩
def ccNP : CondCode := ⟨11, by decide⟩
def ccL  : CondCode := ⟨12, by decide⟩
def ccGE : CondCode := ⟨13, by decide⟩
def ccLE : CondCode := ⟨14, by decide⟩
def ccG  : CondCode := ⟨15, by decide⟩

def isNonParity (cc : CondCode) : Bool :=
  cc.val ≠ 10 && cc.val ≠ 11
end CondCode

/-- Operand width for moves, extends, and compares. -/
inductive OpWidth where
  | w8 | w16 | w32 | w64
  deriving DecidableEq, Repr, BEq

/-- Closed sign-extension source width (`movsx-rr`, `op 145`). -/
inductive SxWidth where
  | w8 | w16 | w32
  deriving DecidableEq, Repr, BEq

/-- Target CPU ISA feature vector (`prof ⊑ hw` partial order). -/
structure CpuFeatures where
  hasPopcnt : Bool := false
  hasBmi1   : Bool := false
  hasBmi2   : Bool := false
  deriving DecidableEq, Repr, BEq

namespace CpuFeatures

/-- Partial order `prof ⊑ hw`: every feature required by `prof` is present on `hw`. -/
def le (prof hw : CpuFeatures) : Prop :=
  (prof.hasPopcnt = true → hw.hasPopcnt = true) ∧
  (prof.hasBmi1   = true → hw.hasBmi1   = true) ∧
  (prof.hasBmi2   = true → hw.hasBmi2   = true)

def leBool (prof hw : CpuFeatures) : Bool :=
  (!prof.hasPopcnt || hw.hasPopcnt) &&
  (!prof.hasBmi1   || hw.hasBmi1)   &&
  (!prof.hasBmi2   || hw.hasBmi2)

theorem leBool_iff (prof hw : CpuFeatures) : leBool prof hw = true ↔ le prof hw := by
  cases prof with
  | mk p1 p2 p3 =>
    cases hw with
    | mk h1 h2 h3 =>
      cases p1 <;> cases p2 <;> cases p3 <;> cases h1 <;> cases h2 <;> cases h3 <;> simp [leBool, le]

def baseline : CpuFeatures := { hasPopcnt := false, hasBmi1 := false, hasBmi2 := false }
def full     : CpuFeatures := { hasPopcnt := true,  hasBmi1 := true,  hasBmi2 := true }

end CpuFeatures

/-- Register-register 64-bit ALU/compare/test operations (ops `22..30`). -/
inductive AluRROp where
  | add | or_ | adc | sbb | and_ | sub | xor_ | cmp | test
  deriving DecidableEq, Repr, BEq

/-- Register-immediate 64-bit ALU/compare operations (ops `10..12, 31..33`). -/
inductive AluRIOp where
  | add | or_ | and_ | sub | xor_ | cmp
  deriving DecidableEq, Repr, BEq

/-- Closed 5-op RMW ALU selector domain for numeric `190` (`alu-idx-mr`). -/
inductive RmwAluOp where
  | add | sub | or_ | and_ | xor_
  deriving DecidableEq, Repr, BEq

/-- 32-bit zero-extending ALU register-register operations (`ops 279..282, 163`). -/
inductive Alu32RROp where
  | add | sub | or_ | and_ | xor_
  deriving DecidableEq, Repr, BEq

/-- Shift operations (`shl = /4`, `shr = /5`, `sar = /7`). -/
inductive ShiftOp where
  | shl | shr | sar
  deriving DecidableEq, Repr, BEq

/-- 32-bit shift-by-immediate operations (`ops 285..286`, closed count `1..31`). -/
inductive Shift32Op where
  | shl | shr
  deriving DecidableEq, Repr, BEq

/-- 64-bit `0xF7` unary/wide-mul/div operations (`ops 61..66`). -/
inductive Unary64Op where
  | not_ | neg | mul | imul | div | idiv
  deriving DecidableEq, Repr, BEq

/-- BMI2 flag-preserving 3-operand shifts (`ops 384..386`). -/
inductive Bmi2ShiftOp where
  | shlx | shrx | sarx
  deriving DecidableEq, Repr, BEq

/-- Canonical base+displacement memory operand (`[base + disp32]`). -/
structure BaseDisp where
  base : Reg64
  disp : BitVec 32
  deriving DecidableEq, Repr, BEq

/-- Canonical scaled-index memory operand (`[base + idx * 2^sc + disp32]`, `idx ≠ rsp`). -/
structure SibDisp where
  base : Reg64
  idx  : Reg64
  sc   : BitVec 2
  disp : BitVec 32
  deriving DecidableEq, Repr, BEq

namespace SibDisp
@[inline] def wf (a : SibDisp) : Bool := a.idx.val ≠ 4
end SibDisp

/-- Purely byte-distinguishable x86-64 Tier-1 instruction AST.
    Every constructor maps 1-to-1 to a disjoint canonical machine-code encoding,
    carrying zero MIR fusion provenance. -/
inductive X64Inst where
  -- Moves (register, immediate, base+disp, RIP-relative, SIB, zero/sign-extend)
  | movRR64        (dst src : Reg64)
  | movRR32        (dst src : Reg64)
  | movImm32Z      (dst : Reg64) (imm : BitVec 32)
  | movImmSext32   (dst : Reg64) (imm : BitVec 32)
  | movImm64       (dst : Reg64) (imm : BitVec 64)
  | movRM64        (dst : Reg64) (addr : BaseDisp)
  | movMR64        (addr : BaseDisp) (src : Reg64)
  | movRM32        (dst : Reg64) (addr : BaseDisp)
  | movMR32        (addr : BaseDisp) (src : Reg64)
  | movMR16        (addr : BaseDisp) (src : Reg64)
  | movMR8         (addr : BaseDisp) (src : Reg64)
  | movMI64        (addr : BaseDisp) (imm : BitVec 32)
  | movZX8RM64     (dst : Reg64) (addr : BaseDisp)
  | movZX8RM32     (dst : Reg64) (addr : BaseDisp)
  | movZX16RM64    (dst : Reg64) (addr : BaseDisp)
  | movZX16RM32    (dst : Reg64) (addr : BaseDisp)
  | movSX16RM64    (dst : Reg64) (addr : BaseDisp)
  | movSXD_RM64    (dst : Reg64) (addr : BaseDisp)
  | movZX_RB       (dst : Reg64)
  | movSX_RR       (w : SxWidth) (dst src : Reg64)
  | movSIBLoad64   (dst : Reg64) (addr : SibDisp)
  | movSIBStore64  (addr : SibDisp) (src : Reg64)
  | movSIBLoad32   (dst : Reg64) (addr : SibDisp)
  | movSIBStore32  (addr : SibDisp) (src : Reg64)
  | movSIBStore16  (addr : SibDisp) (src : Reg64)
  | movSIBStore8   (addr : SibDisp) (src : Reg64)
  | movZX8SIB64    (dst : Reg64) (addr : SibDisp)
  | movZX16SIB64   (dst : Reg64) (addr : SibDisp)
  | movSXDSIB64    (dst : Reg64) (addr : SibDisp)
  | movRipLoad     (dst : Reg64) (disp : BitVec 32)
  | movRipStore    (disp : BitVec 32) (src : Reg64)
  -- Address computation
  | leaRM64        (dst : Reg64) (addr : BaseDisp)
  | leaRM32        (dst : Reg64) (addr : BaseDisp)
  | leaRip         (dst : Reg64) (disp : BitVec 32)
  | leaSIB64       (dst : Reg64) (addr : SibDisp)
  | leaSIB32       (dst : Reg64) (addr : SibDisp)
  -- 64-bit ALU, compare, test, multiply, RMW
  | aluRR64        (op : AluRROp) (dst src : Reg64)
  | aluRI64_i8     (op : AluRIOp) (dst : Reg64) (imm : BitVec 8)
  | aluRI64_i32    (op : AluRIOp) (dst : Reg64) (imm : BitVec 32)
  | testRI8        (dst : Reg64) (imm : BitVec 8)
  | testRI32       (dst : Reg64) (imm : BitVec 32)
  | imulRR64       (dst src : Reg64)
  | imulRRI64_i8   (dst src : Reg64) (imm : BitVec 8)
  | imulRRI64_i32  (dst src : Reg64) (imm : BitVec 32)
  | cqo
  | unary64        (op : Unary64Op) (src : Reg64)
  | aluIdxMR64     (op : RmwAluOp) (addr : SibDisp) (src : Reg64)
  -- Streaming fused memory-operand compares (`rip-cmp` and `cmp-mi`)
  | cmpRipRM       (reg : Reg64) (disp : BitVec 32)      -- `REX.W 3B /r [rip+disp]` (`cmp reg, [rip+disp]`)
  | cmpRipMR       (disp : BitVec 32) (reg : Reg64)      -- `REX.W 39 /r [rip+disp]` (`cmp [rip+disp], reg`)
  | cmpMI64_i8     (addr : BaseDisp) (imm : BitVec 8)
  | cmpMI64_i32    (addr : BaseDisp) (imm : BitVec 32)
  | cmpMI32_i8     (addr : BaseDisp) (imm : BitVec 8)
  | cmpMI32_i32    (addr : BaseDisp) (imm : BitVec 32)
  | cmpMI16_i8     (addr : BaseDisp) (imm : BitVec 8)
  | cmpMI16_i16    (addr : BaseDisp) (imm : BitVec 16)
  | cmpMI8         (addr : BaseDisp) (imm : BitVec 8)
  -- 32-bit zero-extending ALU, multiply, div, shifts
  | aluRR32        (op : Alu32RROp) (dst src : Reg64)
  | addRI32_i8     (dst : Reg64) (imm : BitVec 8)
  | addRI32_i32    (dst : Reg64) (imm : BitVec 32)
  | andRI32_i8     (dst : Reg64) (imm : BitVec 8)
  | andRI32_i32    (dst : Reg64) (imm : BitVec 32)
  | imulRR32       (dst src : Reg64)
  | imulRRI32_i8   (dst src : Reg64) (imm : BitVec 8)
  | imulRRI32_i32  (dst src : Reg64) (imm : BitVec 32)
  | div32          (src : Reg64)
  | shiftRI32_1    (op : Shift32Op) (dst : Reg64)
  | shiftRI32_imm  (op : Shift32Op) (dst : Reg64) (cnt : BitVec 8)
  -- Shifts, rotates, bit-ops & BMI2
  | shiftRI64_1    (op : ShiftOp) (dst : Reg64)
  | shiftRI64_imm  (op : ShiftOp) (dst : Reg64) (cnt : BitVec 8)
  | shiftCL64      (op : ShiftOp) (dst : Reg64)
  | rorRI32        (dst : Reg64) (cnt : BitVec 8)
  | rorRI64        (dst : Reg64) (cnt : BitVec 8)
  | bswap32        (dst : Reg64)
  | bswap64        (dst : Reg64)
  | popcnt64       (dst src : Reg64)
  | bsf64          (dst src : Reg64)
  | bsr64          (dst src : Reg64)
  | tzcnt64        (dst src : Reg64)
  | btRR64         (base bit : Reg64)
  | btRI64         (base : Reg64) (imm : BitVec 8)
  | bmi2Shift64    (op : Bmi2ShiftOp) (dst src cnt : Reg64)
  -- Conditional ops, control flow, frame & trap tail
  | jccRel8        (cc : CondCode) (rel : BitVec 8)
  | jccRel32       (cc : CondCode) (rel : BitVec 32)
  | jmpRel8        (rel : BitVec 8)
  | jmpRel32       (rel : BitVec 32)
  | callRel32      (rel : BitVec 32)
  | ret
  | leave
  | callReg        (target : Reg64)
  | jmpReg         (target : Reg64)
  | pause
  | cmovcc64       (cc : CondCode) (dst src : Reg64)
  | setcc          (cc : CondCode) (dst : Reg64)
  | pushReg        (src : Reg64)
  | popReg         (dst : Reg64)
  | pushImm8       (imm : BitVec 8)
  | pushImm32      (imm : BitVec 32)
  -- GS-segment Thread Context ops (`gs:[disp32]`, plus fused `stk-guard`)
  | gsLoad64       (dst : Reg64) (off : BitVec 32)
  | gsStore64      (off : BitVec 32) (src : Reg64)
  | gsStoreImm64   (off : BitVec 32) (imm : BitVec 32)
  | gsCmpStk       (off : BitVec 32)                     -- `65 48 3B 24 25 off32` (`cmp rsp, gs:[off]`)
  -- Canonical 1..10-byte Intel alignment NOPs (`k.val + 1` bytes)
  | nop            (lenM1 : Fin 10)
  deriving DecidableEq, Repr, BEq

namespace X64Inst

/-- Closed range predicates matching `src/xa_ir_asm_enc.aln` canonical emission rules.
    Written purely on `BitVec.signExtend`/`setWidth` with zero large `Nat` literals so
    Lean 4.36.0's kernel evaluates definitional equalities instantaneously. -/
def i8Fits32 (v : BitVec 32) : Bool :=
  BitVec.signExtend 32 (v.setWidth 8) == v

def i8Fits16 (v : BitVec 16) : Bool :=
  BitVec.signExtend 16 (v.setWidth 8) == v

/-- True iff `v : BitVec 32` is strictly greater than `127` unsigned (`test-ri` vs `test8`). -/
def gt127_32 (v : BitVec 32) : Bool :=
  v.extractLsb' 7 25 != 0#25

/-- True iff `v : BitVec 32` is strictly less than `2^31` unsigned (`and32-ri` fusion). -/
def lt2p31 (v : BitVec 32) : Bool :=
  !v.msb

/-- Well-formedness predicate enforced by both `decodeInst` and `encodeInst`.
    Guarantees every `wfInst` instruction has a unique canonical encoding and vice versa. -/
def wfInst : X64Inst → Bool
  | .movZX8RM32 dst addr => dst.val < 8 && addr.base.val < 8
  | .movZX16RM32 dst addr => dst.val < 8 && addr.base.val < 8
  | .movSIBLoad64 _ addr => addr.wf
  | .movSIBStore64 addr _ => addr.wf
  | .movSIBLoad32 _ addr => addr.wf
  | .movSIBStore32 addr _ => addr.wf
  | .movSIBStore16 addr _ => addr.wf
  | .movSIBStore8 addr _ => addr.wf
  | .movZX8SIB64 _ addr => addr.wf && addr.sc == 0#2
  | .movZX16SIB64 _ addr => addr.wf && addr.sc == 0#2
  | .movSXDSIB64 _ addr => addr.wf && addr.sc == 2#2
  | .leaSIB64 _ addr => addr.wf
  | .leaSIB32 _ addr => addr.wf
  | .aluIdxMR64 _ addr _ => addr.wf && addr.sc == 0#2
  | .aluRI64_i32 _ _ imm => !i8Fits32 imm
  | .addRI32_i32 _ imm => !i8Fits32 imm
  | .andRI32_i8 dst imm => dst.val < 8 && imm.toNat ≤ 127
  | .andRI32_i32 dst imm => dst.val < 8 && !i8Fits32 imm && lt2p31 imm
  | .imulRRI64_i32 _ _ imm => !i8Fits32 imm
  | .imulRRI32_i32 _ _ imm => !i8Fits32 imm
  | .cmpMI64_i32 _ imm => !i8Fits32 imm
  | .cmpMI32_i32 _ imm => !i8Fits32 imm
  | .cmpMI16_i16 _ imm => !i8Fits16 imm
  | .testRI8 _ imm => imm.toNat ≤ 127
  | .testRI32 _ imm => gt127_32 imm
  | .shiftRI32_imm _ _ cnt => 2 ≤ cnt.toNat && cnt.toNat ≤ 31
  | .shiftRI64_imm _ _ cnt => cnt.toNat ≠ 1 && cnt.toNat ≤ 63
  | .rorRI32 _ cnt => cnt.toNat ≤ 31
  | .rorRI64 _ cnt => cnt.toNat ≤ 63
  | .btRI64 _ imm => imm.toNat ≤ 63
  | .pushImm32 imm => !i8Fits32 imm
  | _ => true

/-- Exhaustive memory-write classifier across the entire `X64Inst` grammar,
    including implicit 8-byte stack pushes by `push*` and `call`/`call-r`. -/
def writesMem : X64Inst → Bool
  | .movMR64 _ _       => true
  | .movMR32 _ _       => true
  | .movMR16 _ _       => true
  | .movMR8 _ _        => true
  | .movMI64 _ _       => true
  | .movSIBStore64 _ _ => true
  | .movSIBStore32 _ _ => true
  | .movSIBStore16 _ _ => true
  | .movSIBStore8 _ _  => true
  | .movRipStore _ _   => true
  | .aluIdxMR64 _ _ _  => true
  | .pushReg _         => true
  | .pushImm8 _        => true
  | .pushImm32 _       => true
  | .callRel32 _       => true
  | .callReg _         => true
  | .gsStore64 _ _     => true
  | .gsStoreImm64 _ _  => true
  | _                  => false

/-- True strictly for plain overwrite stores (never RMW `aluIdxMR64`) permitted on TC slots. -/
def isPlainStore : X64Inst → Bool
  | .movMR64 _ _       => true
  | .movMR32 _ _       => true
  | .movMR16 _ _       => true
  | .movMR8 _ _        => true
  | .movMI64 _ _       => true
  | .movSIBStore64 _ _ => true
  | .movSIBStore32 _ _ => true
  | .movSIBStore16 _ _ => true
  | .movSIBStore8 _ _  => true
  | .gsStore64 _ _     => true
  | .gsStoreImm64 _ _  => true
  | _                  => false

/-- True strictly for RMW memory instructions (`aluIdxMR64`, numeric `190`),
    unconditionally forbidden on TC addresses in v1. -/
def isRmwMem : X64Inst → Bool
  | .aluIdxMR64 _ _ _ => true
  | _                 => false

theorem isRmwMem_not_plainStore (ins : X64Inst) :
    ins.isRmwMem = true → ins.isPlainStore = false := by
  cases ins <;> simp [isRmwMem, isPlainStore]

end X64Inst

end Alien.Tv.X64

#print axioms Alien.Tv.X64.Reg64.ofHiLo_hi_lo
#print axioms Alien.Tv.X64.Reg64.hi_ofHiLo
#print axioms Alien.Tv.X64.Reg64.lo_ofHiLo
#print axioms Alien.Tv.X64.CpuFeatures.leBool_iff
#print axioms Alien.Tv.X64.X64Inst.isRmwMem_not_plainStore
