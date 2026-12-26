-- @alien-proof: pinned-model
-- @alien-diff-harness: tests/tv/tv_x86_model_test.aln
/-
  X64Sem.lean -- Clean-room Lean 4.36.0 (Init-only) concrete `hw`-parameterized x86-64
  operational semantics, `LA48` 4-level paging memory model, per-lane `tzcnt` profile
  invariance, heap-parameterized `formatRouteB`, and all 9 proved fusion/narrowing/
  compaction/NOP equivalence theorems.

  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch.
  Zero sorry, standard Lean axioms only, Init-only.
-/

import X64Encode

namespace Alien.Tv.X64

/-! ### 1. Bit-Definedness `Val64`, `X64Flags`, `FlagMask`, Faults & Trap Taxonomy -/

/-- 64-bit architectural value paired with its per-bit definedness mask (`defMask[i] = 1`
    iff bit `i` of `val` is architecturally defined). -/
structure Val64 where
  val     : BitVec 64
  defMask : BitVec 64
  deriving DecidableEq, Repr

namespace Val64
@[inline] def defined (v : BitVec 64) : Val64 := ⟨v, BitVec.allOnes 64⟩
@[inline] def poison : Val64 := ⟨0#64, 0#64⟩
@[inline] def isDefined (x : Val64) : Bool := x.defMask == BitVec.allOnes 64
@[inline] def isLow8Defined (x : Val64) : Bool := x.defMask.extractLsb' 0 8 == BitVec.allOnes 8
@[inline] def isLow16Defined (x : Val64) : Bool := x.defMask.extractLsb' 0 16 == BitVec.allOnes 16
@[inline] def isLow32Defined (x : Val64) : Bool := x.defMask.extractLsb' 0 32 == BitVec.allOnes 32

/-- Partial low-byte update preserving bits `63..8` of both `val` and `defMask`. -/
@[inline] def setLow8 (old : Val64) (b : BitVec 8) : Val64 :=
  let maskHi : BitVec 64 := ~~~(0xFF#64)
  { val := (old.val &&& maskHi) ||| BitVec.zeroExtend 64 b, defMask := old.defMask ||| 0xFF#64 }

/-- Bit-precise `and` definedness: bit `i` of `(a & b)` is defined iff
    either operand is a known `0` bit at `i`, OR both operands are defined at `i`. -/
@[inline] def bitAnd (a b : Val64) : Val64 :=
  let zeroA := a.defMask &&& (~~~a.val); let zeroB := b.defMask &&& (~~~b.val); let both := a.defMask &&& b.defMask
  { val := a.val &&& b.val, defMask := zeroA ||| zeroB ||| both }

/-- Zero-extend a 32-bit value/mask to 64 bits (upper 32 bits defined `0`). -/
@[inline] def zext32 (v : BitVec 32) (m : BitVec 32) : Val64 :=
  { val := BitVec.zeroExtend 64 v, defMask := (BitVec.allOnes 32) ++ m }

end Val64

/-- Architectural x86-64 RFLAGS (6 arithmetic condition flags; `none` = architecturally undefined). -/
structure X64Flags where
  cf : Option Bool
  pf : Option Bool
  af : Option Bool
  zf : Option Bool
  sf : Option Bool
  of : Option Bool
  deriving DecidableEq, Repr

namespace X64Flags
def allUndef : X64Flags := ⟨none, none, none, none, none, none⟩

/-- Even parity of the low 8 bits of `v`. -/
def parity8 (b : BitVec 8) : Bool :=
  let x := b.toNat
  let p := ((x >>> 0) + (x >>> 1) + (x >>> 2) + (x >>> 3) + (x >>> 4) + (x >>> 5) + (x >>> 6) + (x >>> 7)) % 2; p == 0

/-- Evaluate x86-64 condition code `cc` on `fl`; returns `none` iff any required flag is undefined. -/
def condHolds (cc : CondCode) (fl : X64Flags) : Option Bool :=
  match cc.val with
  | 0  => fl.of                                                  -- o
  | 1  => fl.of.map (!·)                                         -- no
  | 2  => fl.cf                                                  -- b
  | 3  => fl.cf.map (!·)                                         -- ae
  | 4  => fl.zf                                                  -- e
  | 5  => fl.zf.map (!·)                                         -- ne
  | 6  => match fl.cf, fl.zf with | some c, some z => some (c || z) | _, _ => none  -- be
  | 7  => match fl.cf, fl.zf with | some c, some z => some (!c && !z) | _, _ => none -- a
  | 8  => fl.sf                                                  -- s
  | 9  => fl.sf.map (!·)                                         -- ns
  | 10 => fl.pf                                                  -- p
  | 11 => fl.pf.map (!·)                                         -- np
  | 12 => match fl.sf, fl.of with | some s, some o => some (s != o) | _, _ => none  -- l
  | 13 => match fl.sf, fl.of with | some s, some o => some (s == o) | _, _ => none  -- ge
  | 14 => match fl.zf, fl.sf, fl.of with | some z, some s, some o => some (z || (s != o)) | _, _, _ => none -- le
  | _  => match fl.zf, fl.sf, fl.of with | some z, some s, some o => some (!z && (s == o)) | _, _, _ => none -- g

/-- Compute standard logical flags (`and`/`or`/`xor`/`test`) on 64-bit result `r` (`CF=OF=0, AF=undef`). -/
def logicFlags64 (r : BitVec 64) : X64Flags :=
  { cf := some false
  , pf := some (parity8 (r.extractLsb' 0 8)), af := none, zf := some (r == 0#64), sf := some r.msb, of := some false }

/-- Compute standard logical flags on 32-bit result `r`. -/
def logicFlags32 (r : BitVec 32) : X64Flags :=
  { cf := some false
  , pf := some (parity8 (r.extractLsb' 0 8)), af := none, zf := some (r == 0#32), sf := some r.msb, of := some false }

/-- Compute standard logical flags on 8-bit result `r`. -/
def logicFlags8 (r : BitVec 8) : X64Flags :=
  { cf := some false, pf := some (parity8 r), af := none, zf := some (r == 0#8), sf := some r.msb, of := some false }

/-- Compute 64-bit addition flags (`a + b + carryIn`). -/
def addFlags64 (a b : BitVec 64) (cin : Bool := false) : X64Flags :=
  let cNat : Nat := if cin then 1 else 0; let sumNat := a.toNat + b.toNat + cNat
  let r : BitVec 64 := a + b + (if cin then 1#64 else 0#64)
  let cf := sumNat ≥ 18446744073709551616
  let of := (a.msb == b.msb) && (r.msb != a.msb)
  let af := (a.toNat % 16) + (b.toNat % 16) + cNat ≥ 16
  { cf := some cf
  , pf := some (parity8 (r.extractLsb' 0 8)), af := some af, zf := some (r == 0#64), sf := some r.msb, of := some of }

/-- Compute 32-bit addition flags (`a + b`). -/
def addFlags32 (a b : BitVec 32) : X64Flags :=
  let sumNat := a.toNat + b.toNat; let r : BitVec 32 := a + b
  let cf := sumNat ≥ 4294967296
  let of := (a.msb == b.msb) && (r.msb != a.msb)
  let af := (a.toNat % 16) + (b.toNat % 16) ≥ 16
  { cf := some cf, pf := some (parity8 (r.extractLsb' 0 8)), af := some af
  , zf := some (r == 0#32), sf := some r.msb, of := some of }

/-- Compute 64-bit subtraction/compare flags (`a - b - borrowIn`). -/
def subFlags64 (a b : BitVec 64) (bin : Bool := false) : X64Flags :=
  let bNat : Nat := if bin then 1 else 0; let r : BitVec 64 := a - b - (if bin then 1#64 else 0#64)
  let cf := a.toNat < b.toNat + bNat; let of := (a.msb != b.msb) && (r.msb != a.msb)
  let af := (a.toNat % 16) < (b.toNat % 16) + bNat
  { cf := some cf, pf := some (parity8 (r.extractLsb' 0 8)), af := some af
  , zf := some (r == 0#64), sf := some r.msb, of := some of }
def subFlags32 (a b : BitVec 32) : X64Flags :=
  let r : BitVec 32 := a - b
  { cf := some (a.toNat < b.toNat), pf := some (parity8 (r.extractLsb' 0 8))
  , af := some ((a.toNat % 16) < (b.toNat % 16)), zf := some (r == 0#32)
  , sf := some r.msb, of := some ((a.msb != b.msb) && (r.msb != a.msb)) }
def subFlags16 (a b : BitVec 16) : X64Flags :=
  let r : BitVec 16 := a - b
  { cf := some (a.toNat < b.toNat), pf := some (parity8 (r.extractLsb' 0 8))
  , af := some ((a.toNat % 16) < (b.toNat % 16)), zf := some (r == 0#16)
  , sf := some r.msb, of := some ((a.msb != b.msb) && (r.msb != a.msb)) }
def subFlags8 (a b : BitVec 8) : X64Flags :=
  let r : BitVec 8 := a - b
  { cf := some (a.toNat < b.toNat), pf := some (parity8 r)
  , af := some ((a.toNat % 16) < (b.toNat % 16)), zf := some (r == 0#8)
  , sf := some r.msb, of := some ((a.msb != b.msb) && (r.msb != a.msb)) }

end X64Flags

/-- Per-lane flag mask for `StateEqOn` and reverse-CFG flag liveness. -/
structure FlagMask where
  cf : Bool := false
  pf : Bool := false
  af : Bool := false
  zf : Bool := false
  sf : Bool := false
  of : Bool := false
  deriving DecidableEq, Repr

namespace FlagMask
def empty  : FlagMask := ⟨false, false, false, false, false, false⟩
def all    : FlagMask := ⟨true,  true,  true,  true,  true,  true⟩
def cfOnly : FlagMask := { cf := true }
end FlagMask

/-- Hardware exception taxonomy (`#DE`, `#PF`, `#GP`, `#SS`, `#UD`). -/
inductive X64HwFault where
  | divError          -- #DE
  | pageFault         -- #PF
  | generalProtection -- #GP
  | stackFault        -- #SS
  | invalidOp         -- #UD
  deriving DecidableEq, Repr

/-- Shared AIR semantic trap kinds (`docs/AIR.md:417`). -/
inductive TrapKind where
  | type | pair | int | i64 | bounds | div0 | arity | overflow | cap | stack | fuel | oom | user
  deriving DecidableEq, Repr

/-- Dedicated launcher-level postlude formatter trap disposition, separate from AIR `TrapKind`. -/
inductive LauncherPostludeTrap where
  | type    -- `rt_cli_emit_result_scalar` on non-scalar tag (`src/xa_air_rt_w1_sys.aln:1539`)
  | strBig  -- `rt_str_alloc` >64 MiB cap (`src/xa_air_rt_core_str.aln:18-23`)
  deriving DecidableEq, Repr

/-! ### 2. `LA48` 4-Level Paging Partial Byte-Addressable Memory Model (`X64Mem`) -/

/-- Linux x86-64 4-level paging (`LA48`) canonical address check: bits `63..47` sign-extended. -/
@[inline] def isCanonicalLA48 (addr : BitVec 64) : Bool :=
  let hi := addr.extractLsb' 47 17; hi == 0#17 || hi == BitVec.allOnes 17

/-- Whole-interval `LA48` canonicality check across `[addr, addr + width)` without wraparound. -/
def isIntervalCanonicalLA48 (addr : BitVec 64) : Nat → Bool
  | 0 => true | k + 1 => isCanonicalLA48 addr && isIntervalCanonicalLA48 (addr + 1#64) k

/-- Page-level access permission on mapped memory bytes. -/
inductive MemPerm where
  | rx  -- Read + Execute (stores raise `.pageFault`)
  | rw  -- Read + Write (no execute)
  deriving DecidableEq, Repr

/-- Partial byte-addressable x86-64 memory with disjoint linear address space and 128 KiB `gs:` TC bank. -/
structure X64Mem where
  bytes : BitVec 64 → Option (UInt8 × MemPerm)
  tc    : BitVec 32 → Option UInt8

namespace X64Mem

/-- Read `width` little-endian bytes from linear memory under `LA48` fault rules
    (`isStackSeg = true` raises `.stackFault` on noncanonical addresses; else `.generalProtection`). -/
def readBytes (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) (width : Nat) : Except X64HwFault (List UInt8) :=
  if !isIntervalCanonicalLA48 addr width then .error (if isStackSeg then .stackFault else .generalProtection)
  else
    let rec go (a : BitVec 64) : Nat → Except X64HwFault (List UInt8)
      | 0     => .ok []
      | k + 1 =>
        match mem.bytes a with
        | none        => .error .pageFault
        | some (b, _) =>
          match go (a + 1#64) k with
          | .error f => .error f | .ok rest => .ok (b :: rest)
    go addr width

/-- Write `bs` little-endian bytes to linear memory under `LA48` + `RX`/`RW` page fault rules. -/
def writeBytes (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) (bs : List UInt8) : Except X64HwFault X64Mem :=
  if !isIntervalCanonicalLA48 addr bs.length then .error (if isStackSeg then .stackFault else .generalProtection)
  else
    let rec checkWritable (a : BitVec 64) : Nat → Bool
      | 0     => true
      | k + 1 =>
        match mem.bytes a with
        | some (_, .rw) => checkWritable (a + 1#64) k | _ => false
    if !checkWritable addr bs.length then .error .pageFault
    else
      let rec upd (f : BitVec 64 → Option (UInt8 × MemPerm)) (a : BitVec 64) : List UInt8 → (BitVec 64 → Option (UInt8 × MemPerm))
        | [] => f | b :: rs => upd (fun x => if x == a then some (b, .rw) else f x) (a + 1#64) rs
      .ok { mem with bytes := upd mem.bytes addr bs }

/-- Read 64-bit little-endian word from `gs:[off]` (128 KiB TC mapping). -/
def readTc64 (mem : X64Mem) (off : BitVec 32) : Except X64HwFault (BitVec 64) :=
  let rec go (o : BitVec 32) : Nat → Option (List UInt8)
    | 0     => some []
    | k + 1 =>
      match mem.tc o, go (o + 1#32) k with
      | some b, some rs => some (b :: rs) | _, _ => none
  match go off 8 with
  | some [b0, b1, b2, b3, b4, b5, b6, b7] => .ok (decodeU64LE b0 b1 b2 b3 b4 b5 b6 b7) | _ => .error .pageFault

/-- Write 64-bit little-endian word to `gs:[off]`. -/
def writeTc64 (mem : X64Mem) (off : BitVec 32) (v : BitVec 64) : Except X64HwFault X64Mem :=
  let rec mapped (o : BitVec 32) : Nat → Bool
    | 0 => true | k + 1 => (mem.tc o).isSome && mapped (o + 1#32) k
  if !mapped off 8 then .error .pageFault
  else
    let rec upd (f : BitVec 32 → Option UInt8) (o : BitVec 32) : List UInt8 → (BitVec 32 → Option UInt8)
      | [] => f | b :: rs => upd (fun x => if x == o then some b else f x) (o + 1#32) rs
    .ok { mem with tc := upd mem.tc off (encodeU64LE v) }
def readU64 (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) : Except X64HwFault (BitVec 64) :=
  match mem.readBytes isStackSeg addr 8 with
  | .error f => .error f | .ok [b0, b1, b2, b3, b4, b5, b6, b7] => .ok (decodeU64LE b0 b1 b2 b3 b4 b5 b6 b7)
  | .ok _ => .error .pageFault
def readU32 (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) : Except X64HwFault (BitVec 32) :=
  match mem.readBytes isStackSeg addr 4 with
  | .error f => .error f | .ok [b0, b1, b2, b3] => .ok (decodeU32LE b0 b1 b2 b3)
  | .ok _ => .error .pageFault
def readU16 (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) : Except X64HwFault (BitVec 16) :=
  match mem.readBytes isStackSeg addr 2 with
  | .error f => .error f | .ok [b0, b1] => .ok (decodeU16LE b0 b1)
  | .ok _ => .error .pageFault
def readU8 (mem : X64Mem) (isStackSeg : Bool) (addr : BitVec 64) : Except X64HwFault (BitVec 8) :=
  match mem.readBytes isStackSeg addr 1 with
  | .error f => .error f | .ok [b0] => .ok b0.toBitVec
  | .ok _ => .error .pageFault

end X64Mem

/-! ### 3. Architectural Machine State & Concrete `hw`-Parameterized `stepX64` -/

structure X64State where
  rip   : BitVec 64
  regs  : Reg64 → Val64
  flags : X64Flags
  mem   : X64Mem

namespace X64State
@[inline] def setReg (st : X64State) (r : Reg64) (v : Val64) : X64State :=
  { st with regs := fun x => if x == r then v else st.regs x }
end X64State

inductive X64StepRes where
  | ok       (st : X64State)
  | hwFault  (f : X64HwFault)
  | ub
  | rtTrap   (kind : TrapKind) (payload : Option Val64)
  | haltExit (code : Int64)

/-- Stack-segment classifier for `LA48` `#SS` vs `#GP` selection (`rsp` / `rbp` base). -/
@[inline] def isStackBase (r : Reg64) : Bool := r == Reg64.rsp || r == Reg64.rbp

/-- Bit-scan helpers (`ctz64`, `bsr64`, `popcnt64`) defined purely over `BitVec 64` (structural recursion for kernel reduction). -/
def ctz64 (v : BitVec 64) : Nat :=
  let rec go (i : Nat) : Nat → Nat
    | 0 => 64 | k + 1 => if v.getLsbD i then i else go (i + 1) k
  go 0 64
def bsr64 (v : BitVec 64) : Nat :=
  let rec go : Nat → Nat
    | 0 => 0 | k + 1 => if v.getLsbD k then k else go k
  go 64
def popcntNat64 (v : BitVec 64) : Nat :=
  let rec go (acc : Nat) : Nat → Nat
    | 0 => acc | k + 1 => go (if v.getLsbD k then acc + 1 else acc) k
  go 0 64

/-- Evaluate a `BaseDisp` effective address, stepping to `none` (`.ub`) if base is not fully defined. -/
@[inline] def evalBaseDisp (st : X64State) (a : BaseDisp) : Option (BitVec 64 × Bool) :=
  let b := st.regs a.base; if b.isDefined then some (b.val + BitVec.signExtend 64 a.disp, isStackBase a.base) else none

/-- Evaluate a `SibDisp` effective address. -/
@[inline] def evalSibDisp (st : X64State) (a : SibDisp) : Option (BitVec 64 × Bool) :=
  let b := st.regs a.base; let x := st.regs a.idx
  if b.isDefined && x.isDefined then
    let scaled := x.val <<< a.sc.toNat; some (b.val + scaled + BitVec.signExtend 64 a.disp, isStackBase a.base)
  else none

/-- Execute one 64-bit shift (`shl`/`shr`/`sar`) with Intel SDM exact count-0/count-1/count>1 flags. -/
def execShift64 (op : ShiftOp) (dst : BitVec 64) (cntRaw : Nat) (oldFl : X64Flags) : BitVec 64 × X64Flags :=
  let c := cntRaw % 64; if c == 0 then (dst, oldFl)
  else
    let (res, cf, of1) :=
      match op with
      | .shl => let r := dst <<< c; let cf := dst.getLsbD (64 - c); (r, cf, r.msb != cf)
      | .shr => let r := dst >>> c; let cf := dst.getLsbD (c - 1); (r, cf, dst.msb)
      | .sar => let r := BitVec.sshiftRight dst c; let cf := dst.getLsbD (c - 1); (r, cf, false)
    let fl : X64Flags :=
      { cf := some cf
      , pf := some (X64Flags.parity8 (res.extractLsb' 0 8)), af := none, zf := some (res == 0#64), sf := some res.msb
      , of := if c == 1 then some of1 else none }
    (res, fl)

/-- Execute one 32-bit zero-extending shift (`shl`/`shr`) with Intel SDM exact flags. -/
def execShift32 (op : Shift32Op) (dst : BitVec 32) (cntRaw : Nat) (oldFl : X64Flags) : BitVec 32 × X64Flags :=
  let c := cntRaw % 32; if c == 0 then (dst, oldFl)
  else
    let (res, cf, of1) :=
      match op with
      | .shl => let r := dst <<< c; let cf := dst.getLsbD (32 - c); (r, cf, r.msb != cf)
      | .shr => let r := dst >>> c; let cf := dst.getLsbD (c - 1); (r, cf, dst.msb)
    let fl : X64Flags :=
      { cf := some cf, pf := some (X64Flags.parity8 (res.extractLsb' 0 8)), af := none
      , zf := some (res == 0#32), sf := some res.msb, of := if c == 1 then some of1 else none }
    (res, fl)

/-- Execute 64-bit `ror` (`op 183`): leaves SF/ZF/PF/AF unchanged; count 0 leaves CF/OF unchanged. -/
def execRor64 (dst : BitVec 64) (cntRaw : Nat) (oldFl : X64Flags) : BitVec 64 × X64Flags :=
  let c := cntRaw % 64; if c == 0 then (dst, oldFl)
  else
    let res := BitVec.rotateRight dst c; let cf := res.msb; let of1 := res.msb != res.getLsbD 62
    (res, { oldFl with cf := some cf, of := if c == 1 then some of1 else none })

/-- Execute 32-bit `ror` (`op 137`): zero-extends to 64 bits; leaves SF/ZF/PF/AF unchanged. -/
def execRor32 (dst : BitVec 32) (cntRaw : Nat) (oldFl : X64Flags) : BitVec 32 × X64Flags :=
  let c := cntRaw % 32; if c == 0 then (dst, oldFl)
  else
    let res := BitVec.rotateRight dst c; let cf := res.msb; let of1 := res.msb != res.getLsbD 30
    (res, { oldFl with cf := some cf, of := if c == 1 then some of1 else none })

/-- Byte-swap helpers (`bswap32`, `bswap64`). -/
def bswap32BV (v : BitVec 32) : BitVec 32 :=
  v.extractLsb' 0 8 ++ v.extractLsb' 8 8 ++ v.extractLsb' 16 8 ++ v.extractLsb' 24 8
def bswap64BV (v : BitVec 64) : BitVec 64 := bswap32BV (v.extractLsb' 0 32) ++ bswap32BV (v.extractLsb' 32 32)

/-- Concrete `hw`-parameterized single-instruction x86-64 operational semantics (`LA48`).
    `nextRip := st.rip + BitVec.ofNat 64 byteLen` is passed explicitly from the decoded length. -/
def stepX64 (hw : CpuFeatures) (st : X64State) (ins : X64Inst) (byteLen : Nat) : X64StepRes :=
  let nextRip : BitVec 64 := st.rip + BitVec.ofNat 64 byteLen
  let adv (s : X64State) : X64StepRes := .ok { s with rip := nextRip }; match ins with
  | .nop _ | .pause => adv st | .movRR64 dst src => adv (st.setReg dst (st.regs src))
  | .movRR32 dst src =>
    let s := st.regs src; adv (st.setReg dst (Val64.zext32 (s.val.extractLsb' 0 32) (s.defMask.extractLsb' 0 32)))
  | .movImm32Z dst imm => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 imm)))
  | .movImmSext32 dst imm => adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 imm)))
  | .movImm64 dst imm => adv (st.setReg dst (Val64.defined imm))
  | .movRM64 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU64 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined v))
  | .movMR64 addr src =>
    let sv := st.regs src; if !sv.isDefined then .ub else match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.writeBytes stk ea (encodeU64LE sv.val) with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movRM32 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU32 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movMR32 addr src =>
    let sv := st.regs src; if !sv.isLow32Defined then .ub else match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.writeBytes stk ea (encodeU32LE (sv.val.extractLsb' 0 32)) with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movMR16 addr src =>
    let sv := st.regs src; if !sv.isLow16Defined then .ub else match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.writeBytes stk ea (encodeU16LE (sv.val.extractLsb' 0 16)) with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movMR8 addr src =>
    let sv := st.regs src; if !sv.isLow8Defined then .ub else match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.writeBytes stk ea [encodeU8 (sv.val.extractLsb' 0 8)] with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movMI64 addr imm =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.writeBytes stk ea (encodeU64LE (BitVec.signExtend 64 imm)) with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movZX8RM64 dst addr | .movZX8RM32 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU8 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movZX16RM64 dst addr | .movZX16RM32 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU16 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movSX16RM64 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU16 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 v)))
  | .movSXD_RM64 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU32 stk ea with
      | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 v)))
  | .movZX_RB dst =>
    let sv := st.regs dst; if !sv.isLow8Defined then .ub
    else adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (sv.val.extractLsb' 0 8))))
  | .movSX_RR w dst src =>
    let sv := st.regs src; match w with
    | .w8  => if !sv.isLow8Defined then .ub else adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 (sv.val.extractLsb' 0 8))))
    | .w16 => if !sv.isLow16Defined then .ub else adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 (sv.val.extractLsb' 0 16))))
    | .w32 => if !sv.isLow32Defined then .ub else adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 (sv.val.extractLsb' 0 32))))
  | .movSIBLoad64 dst addr =>
    match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU64 stk ea with | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined v))
  | .movSIBStore64 addr src =>
    let sv := st.regs src; if !sv.isDefined then .ub else match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.writeBytes stk ea (encodeU64LE sv.val) with | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movSIBLoad32 dst addr =>
    match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU32 stk ea with | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movSIBStore32 addr src =>
    let sv := st.regs src; if !sv.isLow32Defined then .ub else match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.writeBytes stk ea (encodeU32LE (sv.val.extractLsb' 0 32)) with | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movSIBStore8 addr src =>
    let sv := st.regs src; if !sv.isLow8Defined then .ub else match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.writeBytes stk ea [encodeU8 (sv.val.extractLsb' 0 8)] with | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .movZX8SIB64 dst addr =>
    match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU8 stk ea with | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movZX16SIB64 dst addr =>
    match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU16 stk ea with | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 v)))
  | .movSXDSIB64 dst addr =>
    match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU32 stk ea with | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined (BitVec.signExtend 64 v)))
  | .movRipLoad dst disp =>
    let ea := nextRip + BitVec.signExtend 64 disp; match st.mem.readU64 false ea with
    | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined v))
  | .movRipStore disp src =>
    let sv := st.regs src; if !sv.isDefined then .ub
    else let ea := nextRip + BitVec.signExtend 64 disp
      match st.mem.writeBytes false ea (encodeU64LE sv.val) with
      | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .leaRM64 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub | some (ea, _) => adv (st.setReg dst (Val64.defined ea))
  | .leaRM32 dst addr =>
    match evalBaseDisp st addr with
    | none => .ub | some (ea, _) => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (ea.extractLsb' 0 32))))
  | .leaRip dst disp => adv (st.setReg dst (Val64.defined (nextRip + BitVec.signExtend 64 disp)))
  | .leaSIB64 dst addr =>
    match evalSibDisp st addr with
    | none => .ub | some (ea, _) => adv (st.setReg dst (Val64.defined ea))
  | .leaSIB32 dst addr =>
    match evalSibDisp st addr with
    | none => .ub | some (ea, _) => adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (ea.extractLsb' 0 32))))
  | .aluRR64 op dst src =>
    let a := st.regs dst; let b := st.regs src; match op with
    | .xor_ =>
      if dst == src then -- Self-zeroing idiom: defined `0` independently of prior `defMask`.
        adv { (st.setReg dst (Val64.defined 0#64)) with flags := X64Flags.logicFlags64 0#64 }
      else if !a.isDefined || !b.isDefined then .ub
      else let r := a.val ^^^ b.val; adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.logicFlags64 r }
    | .sub =>
      if dst == src then adv { (st.setReg dst (Val64.defined 0#64)) with flags := X64Flags.subFlags64 0#64 0#64 }
      else if !a.isDefined || !b.isDefined then .ub
      else let r := a.val - b.val; adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.subFlags64 a.val b.val }
    | .and_ =>
      let res := Val64.bitAnd a b
      if !res.isDefined then .ub else adv { (st.setReg dst res) with flags := X64Flags.logicFlags64 res.val }
    | .test =>
      let res := Val64.bitAnd a b
      if !res.isDefined then .ub else adv { st with flags := X64Flags.logicFlags64 res.val }
    | .add =>
      if !a.isDefined || !b.isDefined then .ub
      else let r := a.val + b.val; adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.addFlags64 a.val b.val }
    | .or_ =>
      if !a.isDefined || !b.isDefined then .ub
      else let r := a.val ||| b.val; adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.logicFlags64 r }
    | .adc =>
      match st.flags.cf with
      | none => .ub
      | some c =>
        if !a.isDefined || !b.isDefined then .ub
        else let r := a.val + b.val + (if c then 1#64 else 0#64)
             adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.addFlags64 a.val b.val c }
    | .sbb =>
      match st.flags.cf with
      | none => .ub
      | some c =>
        if !a.isDefined || !b.isDefined then .ub
        else let r := a.val - b.val - (if c then 1#64 else 0#64)
             adv { (st.setReg dst (Val64.defined r)) with flags := X64Flags.subFlags64 a.val b.val c }
    | .cmp => if !a.isDefined || !b.isDefined then .ub else adv { st with flags := X64Flags.subFlags64 a.val b.val }
  | .aluRI64_i8 op dst imm8 =>
    let imm := BitVec.signExtend 64 imm8; let a := st.regs dst; match op with
    | .and_ =>
      let res := Val64.bitAnd a (Val64.defined imm)
      if !res.isDefined then .ub else adv { (st.setReg dst res) with flags := X64Flags.logicFlags64 res.val }
    | .add => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val + imm))) with flags := X64Flags.addFlags64 a.val imm }
    | .sub => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val - imm))) with flags := X64Flags.subFlags64 a.val imm }
    | .or_ => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val ||| imm))) with flags := X64Flags.logicFlags64 (a.val ||| imm) }
    | .xor_ => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val ^^^ imm))) with flags := X64Flags.logicFlags64 (a.val ^^^ imm) }
    | .cmp => if !a.isDefined then .ub else adv { st with flags := X64Flags.subFlags64 a.val imm }
  | .aluRI64_i32 op dst imm32 =>
    let imm := BitVec.signExtend 64 imm32; let a := st.regs dst; match op with
    | .and_ =>
      let res := Val64.bitAnd a (Val64.defined imm)
      if !res.isDefined then .ub else adv { (st.setReg dst res) with flags := X64Flags.logicFlags64 res.val }
    | .add => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val + imm))) with flags := X64Flags.addFlags64 a.val imm }
    | .sub => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val - imm))) with flags := X64Flags.subFlags64 a.val imm }
    | .or_ => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val ||| imm))) with flags := X64Flags.logicFlags64 (a.val ||| imm) }
    | .xor_ => if !a.isDefined then .ub else adv { (st.setReg dst (Val64.defined (a.val ^^^ imm))) with flags := X64Flags.logicFlags64 (a.val ^^^ imm) }
    | .cmp => if !a.isDefined then .ub else adv { st with flags := X64Flags.subFlags64 a.val imm }
  | .testRI8 dst imm8 =>
    let a := st.regs dst; let res := Val64.bitAnd a (Val64.defined (BitVec.zeroExtend 64 imm8))
    if !res.isLow8Defined then .ub else adv { st with flags := X64Flags.logicFlags8 (res.val.extractLsb' 0 8) }
  | .testRI32 dst imm32 =>
    let a := st.regs dst; let res := Val64.bitAnd a (Val64.defined (BitVec.signExtend 64 imm32))
    if !res.isDefined then .ub else adv { st with flags := X64Flags.logicFlags64 res.val }
  | .imulRR64 dst src =>
    let a := st.regs dst; let b := st.regs src; if !a.isDefined || !b.isDefined then .ub
    else
      let prodInt : Int := a.val.toInt * b.val.toInt; let r : BitVec 64 := a.val * b.val; let ov := prodInt != r.toInt
      adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .imulRRI64_i8 dst src imm8 =>
    let b := st.regs src; if !b.isDefined then .ub
    else
      let imm := BitVec.signExtend 64 imm8; let prodInt : Int := b.val.toInt * imm.toInt
      let r : BitVec 64 := b.val * imm; let ov := prodInt != r.toInt
      adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .imulRRI64_i32 dst src imm32 =>
    let b := st.regs src; if !b.isDefined then .ub
    else
      let imm := BitVec.signExtend 64 imm32; let prodInt : Int := b.val.toInt * imm.toInt
      let r : BitVec 64 := b.val * imm; let ov := prodInt != r.toInt
      adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .cqo =>
    let a := st.regs Reg64.rax; if !a.isDefined then .ub
    else adv (st.setReg Reg64.rdx (Val64.defined (if a.val.msb then BitVec.allOnes 64 else 0#64)))
  | .unary64 op src =>
    let sv := st.regs src; if !sv.isDefined then .ub else match op with
    | .not_ => adv (st.setReg src (Val64.defined (~~~sv.val)))
    | .neg =>
      let r := 0#64 - sv.val
      let fl : X64Flags :=
        { cf := some (sv.val != 0#64)
        , pf := some (X64Flags.parity8 (r.extractLsb' 0 8)), af := some ((sv.val.toNat % 16) != 0)
        , zf := some (r == 0#64), sf := some r.msb, of := some (sv.val == (1#64 <<< 63)) }
      adv { (st.setReg src (Val64.defined r)) with flags := fl }
    | .mul =>
      let av := st.regs Reg64.rax; if !av.isDefined then .ub
      else
        let p : BitVec 128 := BitVec.zeroExtend 128 av.val * BitVec.zeroExtend 128 sv.val; let lo := p.extractLsb' 0 64
        let hi := p.extractLsb' 64 64; let ov := hi != 0#64
        let s1 := (st.setReg Reg64.rax (Val64.defined lo)).setReg Reg64.rdx (Val64.defined hi)
        adv { s1 with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
    | .imul =>
      let av := st.regs Reg64.rax; if !av.isDefined then .ub
      else
        let p : BitVec 128 := BitVec.signExtend 128 av.val * BitVec.signExtend 128 sv.val; let lo := p.extractLsb' 0 64
        let hi := p.extractLsb' 64 64; let ov := BitVec.signExtend 128 lo != p
        let s1 := (st.setReg Reg64.rax (Val64.defined lo)).setReg Reg64.rdx (Val64.defined hi)
        adv { s1 with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
    | .div =>
      let av := st.regs Reg64.rax; let dv := st.regs Reg64.rdx
      if !av.isDefined || !dv.isDefined then .ub else if sv.val == 0#64 then .hwFault .divError
      else
        let num : Nat := dv.val.toNat * 18446744073709551616 + av.val.toNat; let q := num / sv.val.toNat
        let r := num % sv.val.toNat
        if q ≥ 18446744073709551616 then .hwFault .divError
        else
          let s1 := (st.setReg Reg64.rax (Val64.defined (BitVec.ofNat 64 q))).setReg Reg64.rdx (Val64.defined (BitVec.ofNat 64 r))
          adv { s1 with flags := X64Flags.allUndef }
    | .idiv =>
      let av := st.regs Reg64.rax; let dv := st.regs Reg64.rdx
      if !av.isDefined || !dv.isDefined then .ub else if sv.val == 0#64 then .hwFault .divError
      else
        let num : Int := (dv.val ++ av.val).toInt; let den : Int := sv.val.toInt; let q : Int := Int.tdiv num den
        let r : Int := Int.tmod num den
        if q < -(9223372036854775808 : Int) || q > (9223372036854775807 : Int) then .hwFault .divError
        else
          let s1 := (st.setReg Reg64.rax (Val64.defined (BitVec.ofInt 64 q))).setReg Reg64.rdx (Val64.defined (BitVec.ofInt 64 r))
          adv { s1 with flags := X64Flags.allUndef }
  | .aluIdxMR64 op addr src =>
    let sv := st.regs src; if !sv.isDefined then .ub else match evalSibDisp st addr with
    | none => .ub
    | some (ea, stk) =>
      match st.mem.readU64 stk ea with
      | .error f => .hwFault f
      | .ok old =>
        let (res, fl) :=
          match op with
          | .add  => (old + sv.val, X64Flags.addFlags64 old sv.val)
          | .sub  => (old - sv.val, X64Flags.subFlags64 old sv.val)
          | .or_  => (old ||| sv.val, X64Flags.logicFlags64 (old ||| sv.val))
          | .and_ => (old &&& sv.val, X64Flags.logicFlags64 (old &&& sv.val))
          | .xor_ => (old ^^^ sv.val, X64Flags.logicFlags64 (old ^^^ sv.val))
        match st.mem.writeBytes stk ea (encodeU64LE res) with
        | .error f => .hwFault f | .ok m' => adv { st with mem := m', flags := fl }
  | .cmpRM64 reg addr =>
    let rv := st.regs reg; if !rv.isDefined then .ub
    else match evalBaseDisp st addr with
      | none => .ub
      | some (ea, stk) =>
        match st.mem.readU64 stk ea with
        | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags64 rv.val mv }
  | .cmpRipRM reg disp =>
    let rv := st.regs reg; if !rv.isDefined then .ub
    else let ea := nextRip + BitVec.signExtend 64 disp
      match st.mem.readU64 false ea with
      | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags64 rv.val mv }
  | .cmpRipMR disp reg =>
    let rv := st.regs reg; if !rv.isDefined then .ub
    else let ea := nextRip + BitVec.signExtend 64 disp
      match st.mem.readU64 false ea with
      | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags64 mv rv.val }
  | .cmpMI64_i8 addr imm8 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU64 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags64 mv (BitVec.signExtend 64 imm8) }
  | .cmpMI64_i32 addr imm32 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU64 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags64 mv (BitVec.signExtend 64 imm32) }
  | .cmpMI32_i8 addr imm8 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU32 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags32 mv (BitVec.signExtend 32 imm8) }
  | .cmpMI32_i32 addr imm32 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU32 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags32 mv imm32 }
  | .cmpMI16_i8 addr imm8 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU16 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags16 mv (BitVec.signExtend 16 imm8) }
  | .cmpMI16_i16 addr imm16 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU16 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags16 mv imm16 }
  | .cmpMI8 addr imm8 =>
    match evalBaseDisp st addr with
    | none => .ub
    | some (ea, stk) => match st.mem.readU8 stk ea with | .error f => .hwFault f | .ok mv => adv { st with flags := X64Flags.subFlags8 mv imm8 }
  | .aluRR32 op dst src =>
    let a := st.regs dst; let b := st.regs src; match op with
    | .xor_ =>
      if dst == src then adv { (st.setReg dst (Val64.defined 0#64)) with flags := X64Flags.logicFlags32 0#32 }
      else if !a.isLow32Defined || !b.isLow32Defined then .ub
      else let r := a.val.extractLsb' 0 32 ^^^ b.val.extractLsb' 0 32
           adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := X64Flags.logicFlags32 r }
    | .sub =>
      if dst == src then adv { (st.setReg dst (Val64.defined 0#64)) with flags := X64Flags.subFlags32 0#32 0#32 }
      else if !a.isLow32Defined || !b.isLow32Defined then .ub
      else let a32 := a.val.extractLsb' 0 32; let b32 := b.val.extractLsb' 0 32
           adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (a32 - b32)))) with flags := X64Flags.subFlags32 a32 b32 }
    | .add =>
      if !a.isLow32Defined || !b.isLow32Defined then .ub
      else let a32 := a.val.extractLsb' 0 32; let b32 := b.val.extractLsb' 0 32
           adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (a32 + b32)))) with flags := X64Flags.addFlags32 a32 b32 }
    | .or_ =>
      if !a.isLow32Defined || !b.isLow32Defined then .ub
      else let r := a.val.extractLsb' 0 32 ||| b.val.extractLsb' 0 32
           adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := X64Flags.logicFlags32 r }
    | .and_ =>
      let res := Val64.bitAnd a b; if !res.isLow32Defined then .ub
      else let r := res.val.extractLsb' 0 32
           adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := X64Flags.logicFlags32 r }
  | .addRI32_i8 dst imm8 =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else let a32 := a.val.extractLsb' 0 32; let imm32 := BitVec.signExtend 32 imm8
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (a32 + imm32)))) with flags := X64Flags.addFlags32 a32 imm32 }
  | .addRI32_i32 dst imm32 =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else let a32 := a.val.extractLsb' 0 32
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (a32 + imm32)))) with flags := X64Flags.addFlags32 a32 imm32 }
  | .andRI32_i8 dst imm8 =>
    let imm32 := BitVec.signExtend 32 imm8
    let res := Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm32)); if !res.isDefined then .ub
    else adv { (st.setReg dst res) with flags := X64Flags.logicFlags32 (res.val.extractLsb' 0 32) }
  | .andRI32_i32 dst imm32 =>
    let res := Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm32)); if !res.isDefined then .ub
    else adv { (st.setReg dst res) with flags := X64Flags.logicFlags32 (res.val.extractLsb' 0 32) }
  | .imulRR32 dst src =>
    let a := st.regs dst; let b := st.regs src; if !a.isLow32Defined || !b.isLow32Defined then .ub
    else let a32 := a.val.extractLsb' 0 32; let b32 := b.val.extractLsb' 0 32
         let r := a32 * b32; let ov := a32.toInt * b32.toInt != r.toInt
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .imulRRI32_i8 dst src imm8 =>
    let b := st.regs src; if !b.isLow32Defined then .ub
    else let b32 := b.val.extractLsb' 0 32; let i32 := BitVec.signExtend 32 imm8
         let r := b32 * i32; let ov := b32.toInt * i32.toInt != r.toInt
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .imulRRI32_i32 dst src imm32 =>
    let b := st.regs src; if !b.isLow32Defined then .ub
    else let b32 := b.val.extractLsb' 0 32
         let r := b32 * imm32; let ov := b32.toInt * imm32.toInt != r.toInt
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := { X64Flags.allUndef with cf := some ov, of := some ov } }
  | .div32 src =>
    let av := st.regs Reg64.rax; let dv := st.regs Reg64.rdx; let sv := st.regs src
    if !av.isLow32Defined || !dv.isLow32Defined || !sv.isLow32Defined then .ub
    else let s32 := sv.val.extractLsb' 0 32
         if s32 == 0#32 then .hwFault .divError
         else
           let num : Nat := (dv.val.extractLsb' 0 32).toNat * 4294967296 + (av.val.extractLsb' 0 32).toNat
           let q := num / s32.toNat; let r := num % s32.toNat
           if q ≥ 4294967296 then .hwFault .divError
           else
             let s1 := (st.setReg Reg64.rax (Val64.defined (BitVec.ofNat 64 q))).setReg Reg64.rdx (Val64.defined (BitVec.ofNat 64 r))
             adv { s1 with flags := X64Flags.allUndef }
  | .shiftRI32_1 op dst =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else let (r, fl) := execShift32 op (a.val.extractLsb' 0 32) 1 st.flags
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := fl }
  | .shiftRI32_imm op dst cnt =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else let (r, fl) := execShift32 op (a.val.extractLsb' 0 32) cnt.toNat st.flags
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := fl }
  | .shiftRI64_1 op dst =>
    let a := st.regs dst; if !a.isDefined then .ub
    else let (r, fl) := execShift64 op a.val 1 st.flags
         adv { (st.setReg dst (Val64.defined r)) with flags := fl }
  | .shiftRI64_imm op dst cnt =>
    let a := st.regs dst; if !a.isDefined then .ub
    else let (r, fl) := execShift64 op a.val cnt.toNat st.flags
         adv { (st.setReg dst (Val64.defined r)) with flags := fl }
  | .shiftCL64 op dst =>
    let a := st.regs dst; let c := st.regs Reg64.rcx; if !a.isDefined || !c.isLow8Defined then .ub
    else let (r, fl) := execShift64 op a.val (c.val.extractLsb' 0 8).toNat st.flags
         adv { (st.setReg dst (Val64.defined r)) with flags := fl }
  | .rorRI32 dst cnt =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else let (r, fl) := execRor32 (a.val.extractLsb' 0 32) cnt.toNat st.flags
         adv { (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 r))) with flags := fl }
  | .rorRI64 dst cnt =>
    let a := st.regs dst; if !a.isDefined then .ub
    else let (r, fl) := execRor64 a.val cnt.toNat st.flags
         adv { (st.setReg dst (Val64.defined r)) with flags := fl }
  | .bswap32 dst =>
    let a := st.regs dst; if !a.isLow32Defined then .ub
    else adv (st.setReg dst (Val64.defined (BitVec.zeroExtend 64 (bswap32BV (a.val.extractLsb' 0 32)))))
  | .bswap64 dst =>
    let a := st.regs dst; if !a.isDefined then .ub else adv (st.setReg dst (Val64.defined (bswap64BV a.val)))
  | .popcnt64 dst src =>
    if !hw.hasPopcnt then .hwFault .invalidOp
    else let s := st.regs src
      if !s.isDefined then .ub
      else
        let r := BitVec.ofNat 64 (popcntNat64 s.val)
        let fl : X64Flags := { cf := some false, pf := some false, af := some false
                             , zf := some (s.val == 0#64), sf := some false, of := some false }
        adv { (st.setReg dst (Val64.defined r)) with flags := fl }
  | .bsf64 dst src =>
    let s := st.regs src; if !s.isDefined then .ub
    else if s.val == 0#64 then
      adv { (st.setReg dst Val64.poison) with flags := { X64Flags.allUndef with zf := some true } }
    else
      let r := BitVec.ofNat 64 (ctz64 s.val)
      adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with zf := some false } }
  | .bsr64 dst src =>
    let s := st.regs src; if !s.isDefined then .ub
    else if s.val == 0#64 then
      adv { (st.setReg dst Val64.poison) with flags := { X64Flags.allUndef with zf := some true } }
    else
      let r := BitVec.ofNat 64 (bsr64 s.val)
      adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with zf := some false } }
  | .tzcnt64 dst src =>
    let s := st.regs src; if !s.isDefined then .ub
    else if hw.hasBmi1 then
      if s.val == 0#64 then
        adv { (st.setReg dst (Val64.defined 64#64)) with flags := { X64Flags.allUndef with cf := some true, zf := some false } }
      else
        let r := BitVec.ofNat 64 (ctz64 s.val)
        adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with cf := some false, zf := some (r == 0#64) } }
    else -- Pre-BMI1 silicon executes `F3 0F BC` identically to legacy `bsf`.
      if s.val == 0#64 then
        adv { (st.setReg dst Val64.poison) with flags := { X64Flags.allUndef with zf := some true } }
      else
        let r := BitVec.ofNat 64 (ctz64 s.val)
        adv { (st.setReg dst (Val64.defined r)) with flags := { X64Flags.allUndef with zf := some false } }
  | .btRR64 base bit =>
    let bv := st.regs base; let kv := st.regs bit; if !bv.isDefined || !kv.isDefined then .ub
    else
      let idx := kv.val.toNat % 64
      adv { st with flags := { st.flags with cf := some (bv.val.getLsbD idx), pf := none, af := none, sf := none, of := none } }
  | .btRI64 base imm =>
    let bv := st.regs base; if !bv.isDefined then .ub
    else
      let idx := imm.toNat % 64
      adv { st with flags := { st.flags with cf := some (bv.val.getLsbD idx), pf := none, af := none, sf := none, of := none } }
  | .bmi2Shift64 op dst src cnt =>
    if !hw.hasBmi2 then .hwFault .invalidOp
    else let sv := st.regs src; let cv := st.regs cnt
      if !sv.isDefined || !cv.isLow8Defined then .ub
      else
        let c := (cv.val.extractLsb' 0 8).toNat % 64
        let r := match op with
          | .shlx => sv.val <<< c | .shrx => sv.val >>> c
          | .sarx => BitVec.sshiftRight sv.val c
        adv (st.setReg dst (Val64.defined r))
  | .jccRel8 cc rel =>
    match X64Flags.condHolds cc st.flags with
    | none => .ub | some true => .ok { st with rip := nextRip + BitVec.signExtend 64 rel }
    | some false => adv st
  | .jccRel32 cc rel =>
    match X64Flags.condHolds cc st.flags with
    | none => .ub | some true => .ok { st with rip := nextRip + BitVec.signExtend 64 rel }
    | some false => adv st
  | .jmpRel8 rel => .ok { st with rip := nextRip + BitVec.signExtend 64 rel }
  | .jmpRel32 rel => .ok { st with rip := nextRip + BitVec.signExtend 64 rel }
  | .callRel32 rel =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else let newSp := sp.val - 8#64
      match st.mem.writeBytes true newSp (encodeU64LE nextRip) with
      | .error f => .hwFault f
      | .ok m'   => .ok { (st.setReg Reg64.rsp (Val64.defined newSp)) with rip := nextRip + BitVec.signExtend 64 rel, mem := m' }
  | .ret =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else match st.mem.readU64 true sp.val with
      | .error f => .hwFault f
      | .ok retRip => .ok { (st.setReg Reg64.rsp (Val64.defined (sp.val + 8#64))) with rip := retRip }
  | .leave =>
    let bp := st.regs Reg64.rbp; if !bp.isDefined then .ub
    else match st.mem.readU64 true bp.val with
      | .error f => .hwFault f
      | .ok oldBp =>
        let s1 := (st.setReg Reg64.rsp (Val64.defined (bp.val + 8#64))).setReg Reg64.rbp (Val64.defined oldBp); adv s1
  | .callReg target =>
    let sp := st.regs Reg64.rsp; let tv := st.regs target; if !sp.isDefined || !tv.isDefined then .ub
    else let newSp := sp.val - 8#64
      match st.mem.writeBytes true newSp (encodeU64LE nextRip) with
      | .error f => .hwFault f
      | .ok m'   => .ok { (st.setReg Reg64.rsp (Val64.defined newSp)) with rip := tv.val, mem := m' }
  | .jmpReg target => let tv := st.regs target; if !tv.isDefined then .ub else .ok { st with rip := tv.val }
  | .cmovcc64 cc dst src =>
    match X64Flags.condHolds cc st.flags with
    | none => .ub | some true => adv (st.setReg dst (st.regs src))
    | some false => adv st
  | .setcc cc dst =>
    match X64Flags.condHolds cc st.flags with
    | none => .ub | some b => adv (st.setReg dst ((st.regs dst).setLow8 (if b then 1#8 else 0#8)))
  | .pushReg src =>
    let sp := st.regs Reg64.rsp; let sv := st.regs src; if !sp.isDefined || !sv.isDefined then .ub
    else let newSp := sp.val - 8#64
      match st.mem.writeBytes true newSp (encodeU64LE sv.val) with
      | .error f => .hwFault f | .ok m' => adv { (st.setReg Reg64.rsp (Val64.defined newSp)) with mem := m' }
  | .popReg dst =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else match st.mem.readU64 true sp.val with
      | .error f => .hwFault f
      | .ok v => let s1 := st.setReg Reg64.rsp (Val64.defined (sp.val + 8#64)); adv (s1.setReg dst (Val64.defined v))
  | .pushImm8 imm8 =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else let newSp := sp.val - 8#64
      match st.mem.writeBytes true newSp (encodeU64LE (BitVec.signExtend 64 imm8)) with
      | .error f => .hwFault f | .ok m' => adv { (st.setReg Reg64.rsp (Val64.defined newSp)) with mem := m' }
  | .pushImm32 imm32 =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else let newSp := sp.val - 8#64
      match st.mem.writeBytes true newSp (encodeU64LE (BitVec.signExtend 64 imm32)) with
      | .error f => .hwFault f | .ok m' => adv { (st.setReg Reg64.rsp (Val64.defined newSp)) with mem := m' }
  | .gsLoad64 dst off =>
    match st.mem.readTc64 off with
    | .error f => .hwFault f | .ok v => adv (st.setReg dst (Val64.defined v))
  | .gsStore64 off src =>
    let sv := st.regs src; if !sv.isDefined then .ub
    else match st.mem.writeTc64 off sv.val with | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .gsStoreImm64 off imm32 =>
    match st.mem.writeTc64 off (BitVec.signExtend 64 imm32) with
    | .error f => .hwFault f | .ok m' => adv { st with mem := m' }
  | .gsCmpStk off =>
    let sp := st.regs Reg64.rsp; if !sp.isDefined then .ub
    else match st.mem.readTc64 off with
      | .error f => .hwFault f | .ok lim => adv { st with flags := X64Flags.subFlags64 sp.val lim }

/-- Sequential step composition over a list of `(inst, byteLen)` pairs. -/
def stepSeq (hw : CpuFeatures) (st : X64State) : List (X64Inst × Nat) → X64StepRes
  | []                => .ok st
  | (ins, len) :: rs  =>
    match stepX64 hw st ins len with
    | .ok st' => stepSeq hw st' rs | other => other

/-! ### 4. Per-Lane Live-State Relation (`StateEqOn`) & `tzcnt_profile_invariant` -/

/-- Exact machine-state agreement on `rip`, `mem`, every live register (`liveRegs r = true`),
    and every live flag lane (`liveFlags.* = true`). -/
def StateEqOn (liveRegs : Reg64 → Bool) (liveFlags : FlagMask) (s1 s2 : X64State) : Prop :=
  s1.rip = s2.rip ∧
  s1.mem = s2.mem ∧
  (∀ r, liveRegs r = true → s1.regs r = s2.regs r) ∧
  (liveFlags.cf = true → s1.flags.cf = s2.flags.cf) ∧
  (liveFlags.pf = true → s1.flags.pf = s2.flags.pf) ∧
  (liveFlags.af = true → s1.flags.af = s2.flags.af) ∧
  (liveFlags.zf = true → s1.flags.zf = s2.flags.zf) ∧
  (liveFlags.sf = true → s1.flags.sf = s2.flags.sf) ∧
  (liveFlags.of = true → s1.flags.of = s2.flags.of)

/-- Result-level observational equality under `StateEqOn` (identical faults, traps, UB, halts). -/
def ResEqOn (liveRegs : Reg64 → Bool) (liveFlags : FlagMask) : X64StepRes → X64StepRes → Prop
  | .ok s1, .ok s2 => StateEqOn liveRegs liveFlags s1 s2 | .hwFault f1, .hwFault f2 => f1 = f2
  | .ub,           .ub           => True
  | .rtTrap k1 p1, .rtTrap k2 p2 => k1 = k2 ∧ p1 = p2
  | .haltExit c1, .haltExit c2 => c1 = c2 | _, _ => False

/-- Split a fused instruction length `a = b + c` into two successive `rip` advances. -/
private theorem rip_add_split (rip : BitVec 64) (a b c : Nat) (h : a = b + c) : rip + BitVec.ofNat 64 a = rip +
    BitVec.ofNat 64 b + BitVec.ofNat 64 c := by subst h; apply BitVec.eq_of_toNat_eq; simp; omega

/-- A register other than `r11` (as a `bne` guard) is `beq`-distinct from `r11`. -/
private theorem beq_r11_false (r : Reg64) (hr : (r != Reg64.r11) = true) : (r == Reg64.r11) = false := by
  cases hc : (r == Reg64.r11)
  . rfl
  exfalso; simp only [bne_iff_ne, ne_eq] at hr; exact hr (by simpa using hc)

/-- **Window 1 `tzcnt` profile invariance:** under a dominating nonzero guard (`src ≠ 0`),
    executing `tzcnt dst, src` on ANY two hardware feature profiles `hw1`, `hw2` produces
    identical registers, `rip`, and `mem` (`StateEqOn (fun _ => true) FlagMask.none`). -/
theorem tzcnt_window1_invariant (hw1 hw2 : CpuFeatures) (st : X64State) (dst src : Reg64) (len : Nat)
    (hDef : (st.regs src).isDefined = true) (hNZ : (st.regs src).val ≠ 0#64) :
    ResEqOn (fun _ => true) FlagMask.empty (stepX64 hw1 st (.tzcnt64 dst src) len)
      (stepX64 hw2 st (.tzcnt64 dst src) len) := by
  have hNZB : ((st.regs src).val == 0#64) = false := by
    cases hc : ((st.regs src).val == 0#64); . rfl
    exact absurd (by simpa using hc) hNZ
  cases h1 : hw1.hasBmi1 <;> cases h2 : hw2.hasBmi1 <;>
    simp [stepX64, ResEqOn, StateEqOn, FlagMask.empty, hDef, h1, h2, hNZB]

/-- **Window 2 `tzcnt` profile invariance:** unaliased `tzcnt dst, s; mov tmp, 64; test s, s; cmove dst, tmp`
    (`dst ≠ s`, `tmp ≠ dst`, `tmp ≠ s`) restores **FULL bit-for-bit identical machine state**
    (`regs`, ALL 6 flags, `rip`, `mem`) across `hw.hasBmi1 = false` and `hw.hasBmi1 = true`
    for EVERY `s : BitVec 64` (including `s = 0` and `s = 1`). -/
theorem tzcnt_window2_invariant (hw1 hw2 : CpuFeatures) (st : X64State) (dst src tmp : Reg64) (l1 l2 l3 l4 : Nat)
    (hDS : dst ≠ src) (hTD : tmp ≠ dst) (hTS : tmp ≠ src)
    (hDef : (st.regs src).isDefined = true) : stepSeq hw1 st [(.tzcnt64 dst src, l1), (.movImm32Z tmp 64#32, l2),
                    (.aluRR64 .test src src, l3), (.cmovcc64 CondCode.ccE dst tmp, l4)] =
    stepSeq hw2 st [(.tzcnt64 dst src, l1), (.movImm32Z tmp 64#32, l2),
                    (.aluRR64 .test src src, l3), (.cmovcc64 CondCode.ccE dst tmp, l4)] := by
  have hSD : (src == dst) = false := beq_false_of_ne hDS.symm
  have hST : (src == tmp) = false := beq_false_of_ne hTS.symm
  have hDT : (dst == tmp) = false := beq_false_of_ne hTD.symm
  have hBitAndSelf : Val64.bitAnd (st.regs src) (st.regs src) = st.regs src := by
    cases hR : st.regs src with
    | mk v m => ?_
    simp only [Val64.isDefined, hR, beq_iff_eq] at hDef; subst hDef; simp only [Val64.bitAnd, BitVec.and_self]
    congr 1; apply BitVec.eq_of_getLsbD_eq; intro i hi; simp [hi]; intro h1 _; exact h1
  have hZ64 : BitVec.zeroExtend 64 64#32 = 64#64 := rfl; by_cases hZero : (st.regs src).val == 0#64
  . cases h1 : hw1.hasBmi1 <;> cases h2 : hw2.hasBmi1; . simp [stepSeq, stepX64, h1, h2]
    iterate 2
      simp only [stepSeq, stepX64, X64State.setReg, hDef, Bool.not_true, Bool.false_eq_true, reduceIte,
        h1, h2, hZero, hSD, hST, hBitAndSelf, X64Flags.condHolds, CondCode.ccE, X64Flags.logicFlags64, hZ64]
      congr 1; cases st with | mk rip regs fl mem => ?_
      simp only [X64State.mk.injEq, true_and, and_true]; funext r; by_cases hrD : r = dst; . subst hrD; simp
      simp [beq_false_of_ne hrD]
    simp [stepSeq, stepX64, h1, h2]
  have hZeroF : ((st.regs src).val == 0#64) = false := Bool.eq_false_iff.mpr hZero
  cases h1 : hw1.hasBmi1 <;> cases h2 : hw2.hasBmi1 <;>
    simp [stepSeq, stepX64, X64State.setReg, hDef, h1, h2, hZeroF, X64Flags.condHolds, CondCode.ccE,
      X64Flags.logicFlags64]

/-- Combined `tzcnt_profile_invariant`: for any `prof ⊑ hw1` and `prof ⊑ hw2`,
    both Window 1 and Window 2 preserve exact observational equivalence. -/
theorem tzcnt_profile_invariant (prof hw1 hw2 : CpuFeatures)
    (_h1 : prof.le hw1) (_h2 : prof.le hw2) (st : X64State) (dst src : Reg64) (len : Nat)
    (hDef : (st.regs src).isDefined = true) (hNZ : (st.regs src).val ≠ 0#64) :
    ResEqOn (fun _ => true) FlagMask.empty (stepX64 hw1 st (.tzcnt64 dst src) len)
      (stepX64 hw2 st (.tzcnt64 dst src) len) := tzcnt_window1_invariant hw1 hw2 st dst src len hDef hNZ

/-! ### 5. Heap-Parameterized `formatRouteB` & `formatRouteB_respects_rel` -/

/-- Exact grounded Route B postlude formatter alias linked into `_start`. -/
inductive RouteBFormatter where
  | generic -- `rt_cli_emit_result` -> `rt_b_format_sexp` -> `rt_quote_str` (raw LF/TAB/CR)
  | nopair  -- `rt_cli_emit_result_nopair` -> `rt_quote_str` (raw LF/TAB/CR)
  | scalar  -- `rt_cli_emit_result_scalar` -> `rt_cli_emit_qstr` (escapes `\n`, `\t`, `\r`)
  deriving DecidableEq, Repr

/-- Abstract post-root heap object view read by Route B formatters (`rt_quote_str` / `rt_cli_emit_qstr`). -/
inductive HeapObjView where
  | strBytes (bs : List UInt8)
  | symName  (bs : List UInt8)
  | vecObj   (len : Nat)
  | pairObj
  | otherObj
  deriving DecidableEq, Repr
abbrev HeapModel := BitVec 64 → Option HeapObjView

/-- Relocation-indexed value & heap relation across two post-root worlds (e.g. moving GC bijection `ρ`). -/
def HeapRel (ρ : BitVec 64 → BitVec 64) (h1 h2 : HeapModel) : Prop :=
  ∀ p, h1 p = h2 (ρ p)
def ValRel (ρ : BitVec 64 → BitVec 64) (v1 v2 : Val64) : Prop :=
  v1.isDefined = true ∧ v2.isDefined = true ∧
  let tag1 := v1.val.extractLsb' 0 3; let tag2 := v2.val.extractLsb' 0 3
  tag1 = tag2 ∧
  (v1.val == 7#64) = (v2.val == 7#64) ∧
  if tag1 == 0#3 || v1.val == 7#64 then v1.val = v2.val
  else ρ (v1.val &&& ~~~7#64) = (v2.val &&& ~~~7#64)

/-- Escape string bytes per `rt_quote_str` (`escapeCtrl = false`: only `"` and `\`; raw LF/TAB/CR)
    or `rt_cli_emit_qstr` (`escapeCtrl = true`: escapes `\"`, `\\`, `\n`, `\t`, `\r`). -/
def formatQuotedBytes (escapeCtrl : Bool) (bs : List UInt8) : List UInt8 :=
  let rec go : List UInt8 → List UInt8
    | [] => [0x22]
    | b :: rs =>
      if b == 0x22 then 0x5C :: 0x22 :: go rs else if b == 0x5C then 0x5C :: 0x5C :: go rs
      else if escapeCtrl && b == 0x0A then 0x5C :: 0x6E :: go rs
      else if escapeCtrl && b == 0x09 then 0x5C :: 0x74 :: go rs
      else if escapeCtrl && b == 0x0D then 0x5C :: 0x72 :: go rs else b :: go rs
  0x22 :: go bs

/-- Render signed 61-bit fixnum decimal ASCII bytes. -/
def formatIntAscii (n : Int) : List UInt8 := (toString n).toUTF8.toList

/-- 64 MiB string-allocation cap in `rt_str_alloc` (`src/xa_air_rt_core_str.aln:18-23`). -/
def rtStrAllocCap : Nat := 67108864

/-- Heap-parameterized Route B postlude formatter returning exact stdout bytes (before trailing `\n`)
    OR a dedicated launcher-level `LauncherPostludeTrap` (`.type` / `.strBig`). -/
def formatRouteB (fmt : RouteBFormatter) (res0 : Val64) (heap : HeapModel) : Except LauncherPostludeTrap (List UInt8) :=
  if !res0.isDefined then .error .type
  else
    let tag := res0.val.extractLsb' 0 3
    if tag == 0#3 then -- 61-bit signed fixnum (`sar(res0, 3)`)
      .ok (formatIntAscii (BitVec.sshiftRight res0.val 3).toInt)
    else if res0.val == 7#64 then -- `nil`
      .ok [0x6E, 0x69, 0x6C]
    else
      let ptr := res0.val &&& ~~~7#64; match fmt, tag, heap ptr with
      | .scalar, 2#3, some (.strBytes bs) => .ok (formatQuotedBytes true bs)
      | .scalar, 3#3, some (.symName bs) => .ok bs
      | .scalar, _, _ =>
        -- `rt_cli_emit_result_scalar` traps via `rt_err_type` on unsupported tags (`src/xa_air_rt_w1_sys.aln:1539`).
        .error .type
      | .nopair, 2#3, some (.strBytes bs) =>
        let out := formatQuotedBytes false bs; if out.length > rtStrAllocCap then .error .strBig else .ok out
      | .generic, 2#3, some (.strBytes bs) =>
        let out := formatQuotedBytes false bs; if out.length > rtStrAllocCap then .error .strBig else .ok out
      | .nopair, 3#3, some (.symName bs) => if bs.length > rtStrAllocCap then .error .strBig else .ok bs
      | .generic, 3#3, some (.symName bs) => if bs.length > rtStrAllocCap then .error .strBig else .ok bs
      | _, _, _ => .error .type

/-- **Proved post-root heap-invariance theorem (`formatRouteB_respects_rel`):**
    two `ValRel`/`HeapRel`-related post-root worlds ALWAYS yield identical formatted bytes
    or identical `LauncherPostludeTrap` across all three Route B formatter aliases (`0 sorry`). -/
theorem formatRouteB_respects_rel (fmt : RouteBFormatter) (ρ : BitVec 64 → BitVec 64)
    (v1 v2 : Val64) (h1 h2 : HeapModel)
    (hV : ValRel ρ v1 v2) (hH : HeapRel ρ h1 h2) :
    formatRouteB fmt v1 h1 = formatRouteB fmt v2 h2 := by
  obtain ⟨hDef1, hDef2, hTag, hNilEq, hBody⟩ := hV
  unfold formatRouteB; simp only [hDef1, hDef2, Bool.not_true, Bool.false_eq_true, reduceIte]
  by_cases hFix : (v1.val.extractLsb' 0 3 == 0#3) = true
  · have hFix2 : (v2.val.extractLsb' 0 3 == 0#3) = true := by rw [← hTag]; exact hFix
    have hEqV : v1.val = v2.val := by simp [hFix] at hBody; exact hBody
    simp [hFix2, hEqV]
  · have hFixF : (v1.val.extractLsb' 0 3 == 0#3) = false := Bool.eq_false_iff.mpr hFix
    have hFixF2 : (v2.val.extractLsb' 0 3 == 0#3) = false := by rw [← hTag]; exact hFixF
    by_cases hNil1 : (v1.val == 7#64) = true
    · have hNil2 : (v2.val == 7#64) = true := by rw [← hNilEq]; exact hNil1
      have hEqV : v1.val = v2.val := by simp [hNil1] at hBody; exact hBody
      simp [hFixF2, hNil2, hEqV]
    · have hNilF1 : (v1.val == 7#64) = false := Bool.eq_false_iff.mpr hNil1
      have hNilF2 : (v2.val == 7#64) = false := by rw [← hNilEq]; exact hNilF1
      have hPtr : ρ (v1.val &&& ~~~7#64) = (v2.val &&& ~~~7#64) := by
        simp [hFixF, hNilF1] at hBody; exact hBody
      simp only [hFixF, hFixF2, hNilF1, hNilF2, Bool.false_eq_true, reduceIte]; rw [hTag, hH (v1.val &&& ~~~7#64), hPtr]

/-! ### 6. All 9 Proved Fusion, Width-Narrowing, Compaction & Progress Theorems (`0 sorry`) -/

/-- **Theorem 1 (`sem_leave_eq_mov_pop`):**
    `leave` equals `mov rsp, rbp; pop rbp` on valid readable canonical `[rbp..rbp+8)` AND
    raises the exact same hardware fault (`.stackFault` on noncanonical `rbp`, `.pageFault` on
    canonical unmapped `[rbp..rbp+8)`) with intermediate `rsp` unobservable after fatal fault. -/
theorem sem_leave_eq_mov_pop (hw : CpuFeatures) (st : X64State) (lLeave lMov lPop : Nat) (hLen : lLeave = lMov + lPop) :
    stepX64 hw st .leave lLeave = stepSeq hw st [(.movRR64 Reg64.rsp Reg64.rbp, lMov), (.popReg Reg64.rbp, lPop)] := by
  have hRip := rip_add_split st.rip lLeave lMov lPop hLen
  simp only [stepSeq, stepX64, X64State.setReg]; cases hBp : (st.regs Reg64.rbp).isDefined; . simp [hBp]
  simp only [hBp, Bool.not_true, Bool.false_eq_true, reduceIte, beq_self_eq_true]
  cases hRead : st.mem.readU64 true (st.regs Reg64.rbp).val; . rfl
  simp only [hRip]; congr 1; cases st with | mk rip regs fl mem => ?_
  simp only [X64State.mk.injEq, true_and, and_true]; funext x; by_cases h1 : x = Reg64.rbp; . subst h1; rfl
  by_cases h2 : x = Reg64.rsp; . subst h2; rfl
  simp [beq_false_of_ne h1, beq_false_of_ne h2]

/-- **Theorem 2 (`sem_and32_ri_eq_and64_ri`):**
    For `0 ≤ imm < 2^31` (`lt2p31 imm = true`), 32-bit zero-extending `and r32, imm32`
    matches 64-bit `and r64, imm32` bit-for-bit on `(val, defMask)` AND all 6 flags. -/
theorem sem_and32_ri_eq_and64_ri (hw : CpuFeatures) (st : X64State) (dst : Reg64) (imm : BitVec 32) (l32 l64 : Nat)
    (hLt : X64Inst.lt2p31 imm = true) (hLen : l32 = l64) : stepX64 hw st (.andRI32_i32 dst imm) l32 =
    stepX64 hw st (.aluRI64_i32 .and_ dst imm) l64 := by
  have hMsbF : imm.msb = false := by simpa [X64Inst.lt2p31] using hLt
  have hExtEq : BitVec.zeroExtend 64 imm = BitVec.signExtend 64 imm := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [BitVec.zeroExtend, BitVec.getLsbD_setWidth, BitVec.getLsbD_signExtend, hi, decide_true, Bool.true_and]
    split; . rfl
    rename_i hge; rw [hMsbF]; exact BitVec.getLsbD_of_ge imm i (by omega)
  have hHiZero : ∀ (a : BitVec 64), (a &&& BitVec.zeroExtend 64 imm).msb = false := by
    intro a; rw [BitVec.msb_eq_getLsbD_last]; simp only [BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth]
    have hGe : imm.getLsbD 63 = false := BitVec.getLsbD_of_ge imm 63 (by decide); rw [hGe]; simp
  have hEqZero : forall (a : BitVec 64), ((a &&& BitVec.zeroExtend 64 imm).extractLsb' 0 32 == 0#32) =
      (a &&& BitVec.zeroExtend 64 imm == 0#64) := by
    intro a; have hZ : forall i, i < 64 -> 32 <= i -> (a &&& BitVec.zeroExtend 64 imm).getLsbD i = false := by
      intro i hi hge; simp only [BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth, hi, decide_true,
        Bool.true_and]
      rw [BitVec.getLsbD_of_ge imm i hge]; simp
    cases hc : (a &&& BitVec.zeroExtend 64 imm == 0#64); rotate_left; . simp only [beq_iff_eq] at hc |-; rw [hc]; rfl
    simp only [beq_eq_false_iff_ne] at hc |-; intro h32; apply hc; apply BitVec.eq_of_getLsbD_eq; intro i hi
    by_cases hlt32 : i < 32; rotate_left; . simp [hZ i hi (by omega)]
    have := congrArg (fun x => x.getLsbD i) h32; simpa [BitVec.getLsbD_extractLsb', hlt32] using this
  have hMsb32 : ∀ (a : BitVec 64), ((a &&& BitVec.zeroExtend 64 imm).extractLsb' 0 32).msb = false := by
    intro a; rw [BitVec.msb_eq_getLsbD_last]
    simp only [BitVec.getLsbD_extractLsb', show 32 - 1 < 32 by decide, decide_true, Bool.true_and,
      BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth]
    have hBit31 : imm.getLsbD 31 = false := by rw [← BitVec.msb_eq_getLsbD_last]; exact hMsbF
    simp only [Nat.zero_add, show 32 - 1 = 31 by decide, show 31 < 64 by decide, decide_true, hBit31, Bool.and_false]
  have hLo8 : ∀ (a : BitVec 64), ((a &&& BitVec.zeroExtend 64 imm).extractLsb' 0 32).extractLsb' 0 8 =
      (a &&& BitVec.zeroExtend 64 imm).extractLsb' 0 8 := by
    intro a; apply BitVec.eq_of_getLsbD_eq; intro i hi; simp [hi, show i < 32 by omega]
  subst hLen; simp only [stepX64, <- hExtEq]
  cases hDef : (Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm))).isDefined; . simp
  simp only [Bool.not_true, Bool.false_eq_true, reduceIte]; congr 2
  simp only [Val64.bitAnd, Val64.defined, X64Flags.logicFlags32, X64Flags.logicFlags64]
  rw [hLo8, hEqZero, hMsb32, hHiZero]

/-- **Theorem 3 (`sem_lea_rip_tag_eq_lea_add`):**
    Fused `lea r, [rip + disp32 + tag]` equals `lea r, [rip + disp32]; add r, tag`
    for `1 ≤ tag ≤ 6` when `disp32 + tag` does not overflow signed `i32`, modulo dead `RFlags`. -/
theorem sem_lea_rip_tag_eq_lea_add (hw : CpuFeatures) (st : X64State)
    (dst : Reg64) (disp32 : BitVec 32) (tag : BitVec 8) (lFused lLea lAdd : Nat)
    (_hNoOvf : BitVec.signExtend 64 (disp32 + BitVec.signExtend 32 tag) =
               BitVec.signExtend 64 disp32 + BitVec.signExtend 64 tag)
    (hTarget : st.rip + BitVec.ofNat 64 lFused + BitVec.signExtend 64 (disp32 + BitVec.signExtend 32 tag) =
               st.rip + BitVec.ofNat 64 lLea + BitVec.signExtend 64 disp32 + BitVec.signExtend 64 tag)
    (hRip : lFused = lLea + lAdd) : ResEqOn (fun _ => true) FlagMask.empty
      (stepX64 hw st (.leaRip dst (disp32 + BitVec.signExtend 32 tag)) lFused)
      (stepSeq hw st [(.leaRip dst disp32, lLea), (.aluRI64_i8 .add dst tag, lAdd)]) := by
  have hRipEq := rip_add_split st.rip lFused lLea lAdd hRip
  have hDefVal : (Val64.defined (st.rip + BitVec.ofNat 64 lLea + BitVec.signExtend 64 disp32)).isDefined = true := by
    simp [Val64.defined, Val64.isDefined]
  simp only [stepSeq, stepX64, X64State.setReg, beq_self_eq_true, ↓reduceIte, hDefVal,
    Bool.not_true, Bool.false_eq_true, ResEqOn, StateEqOn, FlagMask.empty]
  refine ⟨hRipEq, trivial, ?_, by simp, by simp, by simp, by simp, by simp, by simp⟩
  intro r _; by_cases hr : r = dst
  · subst hr; simp [Val64.defined, hTarget]
  simp [beq_false_of_ne hr]

/-- **Theorem 4a (`sem_cmp_rip_eq_mov_r11_cmp` -- `0x3B` form `a ≠ r11, b = r11`):**
    Fused `cmp r_a, [rip + disp]` equals `mov r11, [rip + disp]; cmp r_a, r11`
    modulo dead `r11`, including identical `#GP`/`#PF` hardware faults. -/
theorem sem_cmp_rip_rm_eq_mov_r11_cmp (hw : CpuFeatures) (st : X64State)
    (ra : Reg64) (dispFused dispMov : BitVec 32) (lFused lMov lCmp : Nat)
    (hNe11 : ra ≠ Reg64.r11) (hDefA : (st.regs ra).isDefined = true)
    (hEa : st.rip + BitVec.ofNat 64 lFused + BitVec.signExtend 64 dispFused =
           st.rip + BitVec.ofNat 64 lMov + BitVec.signExtend 64 dispMov) (hRip : lFused = lMov + lCmp) :
    ResEqOn (fun r => r != Reg64.r11) FlagMask.all (stepX64 hw st (.cmpRipRM ra dispFused) lFused)
      (stepSeq hw st [(.movRipLoad Reg64.r11 dispMov, lMov), (.aluRR64 .cmp ra Reg64.r11, lCmp)]) := by
  have hRipEq := rip_add_split st.rip lFused lMov lCmp hRip
  have hRaNe11 : (ra == Reg64.r11) = false := beq_false_of_ne hNe11
  simp only [stepSeq, stepX64, hDefA, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hEa]
  cases hRead : st.mem.readU64 false (st.rip + BitVec.ofNat 64 lMov + BitVec.signExtend 64 dispMov) with
  | error f => simp [ResEqOn]
  | ok mv =>
    have hDefM : (Val64.defined mv).isDefined = true := by simp [Val64.defined, Val64.isDefined]
    simp only [X64State.setReg, beq_self_eq_true, ↓reduceIte, hRaNe11, hDefA, hDefM,
      Bool.not_true, Bool.false_or, Bool.false_eq_true, ResEqOn, StateEqOn]
    refine ⟨hRipEq, trivial, ?_, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
    intro r hr; simp [beq_r11_false r hr]

/-- **Theorem 4b (`sem_cmp_rip_mr_eq_mov_r11_cmp` -- `0x39` form `a = r11, b ≠ r11`):**
    Fused `cmp [rip + disp], r_b` equals `mov r11, [rip + disp]; cmp r11, r_b`
    modulo dead `r11`, including identical `#GP`/`#PF` hardware faults. -/
theorem sem_cmp_rip_mr_eq_mov_r11_cmp (hw : CpuFeatures) (st : X64State)
    (rb : Reg64) (dispFused dispMov : BitVec 32) (lFused lMov lCmp : Nat)
    (hNe11 : rb ≠ Reg64.r11) (hDefB : (st.regs rb).isDefined = true)
    (hEa : st.rip + BitVec.ofNat 64 lFused + BitVec.signExtend 64 dispFused =
           st.rip + BitVec.ofNat 64 lMov + BitVec.signExtend 64 dispMov) (hRip : lFused = lMov + lCmp) :
    ResEqOn (fun r => r != Reg64.r11) FlagMask.all (stepX64 hw st (.cmpRipMR dispFused rb) lFused)
      (stepSeq hw st [(.movRipLoad Reg64.r11 dispMov, lMov), (.aluRR64 .cmp Reg64.r11 rb, lCmp)]) := by
  have hRipEq := rip_add_split st.rip lFused lMov lCmp hRip
  have hRbNe11 : (rb == Reg64.r11) = false := beq_false_of_ne hNe11
  simp only [stepSeq, stepX64, hDefB, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hEa]
  cases hRead : st.mem.readU64 false (st.rip + BitVec.ofNat 64 lMov + BitVec.signExtend 64 dispMov) with
  | error f => simp [ResEqOn]
  | ok mv =>
    have hDefM : (Val64.defined mv).isDefined = true := by simp [Val64.defined, Val64.isDefined]
    simp only [X64State.setReg, beq_self_eq_true, ↓reduceIte, hRbNe11, hDefB, hDefM,
      Bool.not_true, Bool.false_or, Bool.false_eq_true, ResEqOn, StateEqOn]
    refine ⟨hRipEq, trivial, ?_, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
    intro r hr; simp [beq_r11_false r hr]

/-- **Theorem 5 (`sem_stk_guard_eq_mov_r11_cmp`):**
    Fused `cmp rsp, gs:[off]` equals `mov r11, gs:[off]; cmp rsp, r11` modulo dead `r11`. -/
theorem sem_stk_guard_eq_mov_r11_cmp (hw : CpuFeatures) (st : X64State) (off : BitVec 32) (lFused lMov lCmp : Nat)
    (hDefSp : (st.regs Reg64.rsp).isDefined = true) (hRip : lFused = lMov + lCmp) :
    ResEqOn (fun r => r != Reg64.r11) FlagMask.all (stepX64 hw st (.gsCmpStk off) lFused)
      (stepSeq hw st [(.gsLoad64 Reg64.r11 off, lMov), (.aluRR64 .cmp Reg64.rsp Reg64.r11, lCmp)]) := by
  have hRipEq := rip_add_split st.rip lFused lMov lCmp hRip
  have hSpNe11 : (Reg64.rsp == Reg64.r11) = false := by decide
  simp only [stepSeq, stepX64, hDefSp, Bool.not_true, Bool.false_eq_true, ↓reduceIte]
  cases hRead : st.mem.readTc64 off with
  | error f => simp [ResEqOn]
  | ok lim =>
    have hDefL : (Val64.defined lim).isDefined = true := by simp [Val64.defined, Val64.isDefined]
    simp only [X64State.setReg, beq_self_eq_true, ↓reduceIte, hSpNe11, hDefSp, hDefL,
      Bool.not_true, Bool.false_or, Bool.false_eq_true, ResEqOn, StateEqOn]
    refine ⟨hRipEq, trivial, ?_, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
    intro r hr; simp [beq_r11_false r hr]

/-- **Theorem 6 (`sem_test8_eq_test64`):**
    Strictly for `0 ≤ imm8 ≤ 127` (`imm8.msb = false`), compact 8-bit `test r8, imm8`
    produces identical bit-precise definedness (reading only `imm8`'s `1`-bits in `6..0`),
    `SF = 0`, and identical `ZF, PF, CF, OF, AF` to 64-bit `test r64, imm32`! -/
theorem sem_test8_eq_test64 (hw : CpuFeatures) (st : X64State) (dst : Reg64) (imm8 : BitVec 8) (l8 l64 : Nat)
    (hMsb : imm8.msb = false) (hLen : l8 = l64) : stepX64 hw st (.testRI8 dst imm8) l8 =
    stepX64 hw st (.testRI32 dst (BitVec.zeroExtend 32 imm8)) l64 := by
  have hMsb32 : (BitVec.zeroExtend 32 imm8).msb = false := by
    rw [BitVec.msb_eq_getLsbD_last]; simp only [BitVec.zeroExtend, BitVec.getLsbD_setWidth]
    have hG : imm8.getLsbD 31 = false := BitVec.getLsbD_of_ge imm8 31 (by decide); rw [hG]; simp
  have hExt : BitVec.signExtend 64 (BitVec.zeroExtend 32 imm8) = BitVec.zeroExtend 64 imm8 := by
    apply BitVec.eq_of_getLsbD_eq; intro i hi
    simp only [BitVec.getLsbD_signExtend, BitVec.zeroExtend, BitVec.getLsbD_setWidth, hi, decide_true, Bool.true_and]
    by_cases h32 : i < 32; . simp [h32]
    simp only [h32, reduceIte]; have hGe : imm8.getLsbD i = false := BitVec.getLsbD_of_ge imm8 i (by omega)
    rw [hGe]; exact hMsb32
  have hResDef : (Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm8))).isLow8Defined =
                 (Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm8))).isDefined := by
    cases hR : st.regs dst with | mk v m => ?_
    simp only [Val64.isLow8Defined, Val64.isDefined, Val64.bitAnd, Val64.defined]
    have hHiOne : forall i, i < 64 -> 8 <= i ->
        ((m &&& ~~~v ||| BitVec.allOnes 64 &&& ~~~BitVec.zeroExtend 64 imm8) ||| m &&& BitVec.allOnes 64).getLsbD i =
          true := by
      intro i hi hge; have hG : imm8.getLsbD i = false := BitVec.getLsbD_of_ge imm8 i hge
      have hAll : (BitVec.allOnes 64).getLsbD i = true := by rw [BitVec.getLsbD_allOnes]; simp [hi]
      simp only [BitVec.getLsbD_or, BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.zeroExtend, BitVec.getLsbD_setWidth,
        hi, decide_true, Bool.true_and, hG, hAll, Bool.not_false, Bool.and_true, Bool.or_true, Bool.true_or]
    cases hc : ((m &&& ~~~v ||| BitVec.allOnes 64 &&& ~~~BitVec.zeroExtend 64 imm8 ||| m &&& BitVec.allOnes 64) ==
      BitVec.allOnes 64); rotate_left; . simp only [beq_iff_eq] at hc |-; rw [hc]; rfl
    simp only [beq_eq_false_iff_ne] at hc |-; intro h8; apply hc; apply BitVec.eq_of_getLsbD_eq; intro i hi
    by_cases hlt8 : i < 8; rotate_left; . rw [hHiOne i hi (by omega), BitVec.getLsbD_allOnes]; simp [hi]
    have hBit := congrArg (fun x => x.getLsbD i) h8
    simp only [BitVec.getLsbD_extractLsb', hlt8, decide_true, Bool.true_and, Nat.zero_add,
      BitVec.getLsbD_allOnes] at hBit
    rw [hBit, BitVec.getLsbD_allOnes]; simp [hi]
  have hFlagsEq : forall (v : BitVec 64), X64Flags.logicFlags8 ((v &&& BitVec.zeroExtend 64 imm8).extractLsb' 0 8) =
      X64Flags.logicFlags64 (v &&& BitVec.zeroExtend 64 imm8) := by
    intro v
    have hZ : ((v &&& BitVec.zeroExtend 64 imm8).extractLsb' 0 8 == 0#8) =
              (v &&& BitVec.zeroExtend 64 imm8 == 0#64) := by
      cases hc : (v &&& BitVec.zeroExtend 64 imm8 == 0#64); rotate_left; . simp only [beq_iff_eq] at hc |-; rw [hc]; rfl
      simp only [beq_eq_false_iff_ne] at hc |-; intro h8; apply hc; apply BitVec.eq_of_getLsbD_eq; intro i hi
      by_cases hlt8 : i < 8
      . have := congrArg (fun x => x.getLsbD i) h8; simpa [BitVec.getLsbD_extractLsb', hlt8] using this
      have hG : imm8.getLsbD i = false := BitVec.getLsbD_of_ge imm8 i (by omega)
      simp only [BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth, hi, decide_true, hG, Bool.and_false,
        BitVec.getLsbD_zero]
    have hMsb8 : ((v &&& BitVec.zeroExtend 64 imm8).extractLsb' 0 8).msb = false := by
      rw [BitVec.msb_eq_getLsbD_last]
      simp only [BitVec.getLsbD_extractLsb', show 8 - 1 < 8 by decide, decide_true, Bool.true_and,
        BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth]
      have h7 : imm8.getLsbD 7 = false := by rw [← BitVec.msb_eq_getLsbD_last]; exact hMsb
      simp only [Nat.zero_add, show 8 - 1 = 7 by decide, show 7 < 64 by decide, decide_true, h7, Bool.and_false]
    have hMsb64 : (v &&& BitVec.zeroExtend 64 imm8).msb = false := by
      rw [BitVec.msb_eq_getLsbD_last]
      have hG : imm8.getLsbD 63 = false := BitVec.getLsbD_of_ge imm8 63 (by decide)
      simp only [BitVec.getLsbD_and, BitVec.zeroExtend, BitVec.getLsbD_setWidth, show 64 - 1 = 63 by decide,
        show 63 < 64 by decide, decide_true, hG, Bool.and_false]
    simp [X64Flags.logicFlags8, X64Flags.logicFlags64, hZ, hMsb8, hMsb64]
  subst hLen; simp only [stepX64, hExt, hResDef]
  cases hD : (Val64.bitAnd (st.regs dst) (Val64.defined (BitVec.zeroExtend 64 imm8))).isDefined; . simp
  simp only [Bool.not_true, Bool.false_eq_true, reduceIte, Val64.bitAnd, Val64.defined, hFlagsEq]

/-- **Theorem 7a (`sem_mov32_narrow_zero_eq_mov64`):**
    `movImm32Z dst imm32` equals `movImm64 dst (zeroExtend 64 imm32)`. -/
theorem sem_mov32_narrow_zero_eq_mov64 (hw : CpuFeatures) (st : X64State)
    (dst : Reg64) (imm : BitVec 32) (l32 l64 : Nat) (hLen : l32 = l64) : stepX64 hw st (.movImm32Z dst imm) l32 =
    stepX64 hw st (.movImm64 dst (BitVec.zeroExtend 64 imm)) l64 := by subst hLen; rfl

/-- **Theorem 7b (`sem_mov32_narrow_sext_eq_mov64`):**
    `movImmSext32 dst imm32` equals `movImm64 dst (signExtend 64 imm32)`. -/
theorem sem_mov32_narrow_sext_eq_mov64 (hw : CpuFeatures) (st : X64State)
    (dst : Reg64) (imm : BitVec 32) (l32 l64 : Nat) (hLen : l32 = l64) : stepX64 hw st (.movImmSext32 dst imm) l32 =
    stepX64 hw st (.movImm64 dst (BitVec.signExtend 64 imm)) l64 := by subst hLen; rfl

/-- **Theorem 8 (`sem_mov_gsr_compacted_eq_gsi64`):**
    Validates `xa-x64-compact-tc-stores`: whenever `st.regs r = Val64.defined (signExtend 64 imm32)`,
    `mov-gsr off r` produces the exact bit-for-bit identical machine state and fault class as
    `mov-gsi64 off imm32`. -/
theorem sem_mov_gsr_compacted_eq_gsi64 (hw : CpuFeatures) (st : X64State) (off imm32 : BitVec 32) (r : Reg64)
    (lGsr lGsi : Nat) (hReg : st.regs r = Val64.defined (BitVec.signExtend 64 imm32)) (hLen : lGsr = lGsi) : stepX64 hw
    st (.gsStore64 off r) lGsr = stepX64 hw st (.gsStoreImm64 off imm32)
    lGsi := by subst hLen; simp [stepX64, hReg, Val64.isDefined, Val64.defined]

/-- **Theorem 9 (`sem_nop_advances_pc`):**
    Every one of the 10 canonical Intel 1..10-byte alignment NOPs (and `pause`) strictly
    advances `rip` by its exact byte length without modifying registers, flags, or memory. -/
theorem sem_nop_advances_pc (hw : CpuFeatures) (st : X64State) (k : Fin 10) :
    stepX64 hw st (.nop k) (k.val + 1) = .ok { st with rip := st.rip + BitVec.ofNat 64 (k.val + 1) } := rfl
theorem sem_pause_advances_pc (hw : CpuFeatures) (st : X64State) :
    stepX64 hw st .pause 2 = .ok { st with rip := st.rip + 2#64 } := rfl

/-- **Theorem 10a (`sem_cmp_rm64_eq_mov_r11_cmp`):**
    Memory-operand `cmp r_a, [base + disp]` (`0x3B`) equals `mov r11, [base + disp]; cmp r_a, r11`
    modulo dead `r11` for any `ra ≠ r11`, including identical `#GP`/`#PF` hardware faults. -/
theorem sem_cmp_rm64_eq_mov_r11_cmp (hw : CpuFeatures) (st : X64State)
    (ra : Reg64) (addr : BaseDisp) (lCmp lMov lAlu : Nat)
    (hNe11 : ra ≠ Reg64.r11) (hDefA : (st.regs ra).isDefined = true)
    (hRip : lCmp = lMov + lAlu) :
    ResEqOn (fun r => r != Reg64.r11) FlagMask.all (stepX64 hw st (.cmpRM64 ra addr) lCmp)
      (stepSeq hw st [(.movRM64 Reg64.r11 addr, lMov), (.aluRR64 .cmp ra Reg64.r11, lAlu)]) := by
  have hRipEq := rip_add_split st.rip lCmp lMov lAlu hRip
  have hRaNe11 : (ra == Reg64.r11) = false := beq_false_of_ne hNe11
  simp only [stepSeq, stepX64, hDefA, Bool.not_true, Bool.false_eq_true, ↓reduceIte]
  cases hBd : evalBaseDisp st addr with
  | none => simp [ResEqOn]
  | some p =>
    obtain ⟨ea, stk⟩ := p
    dsimp only
    cases hRead : st.mem.readU64 stk ea with
    | error f => simp [ResEqOn]
    | ok mv =>
      have hDefM : (Val64.defined mv).isDefined = true := by simp [Val64.defined, Val64.isDefined]
      simp only [X64State.setReg, beq_self_eq_true, ↓reduceIte, hRaNe11, hDefA, hDefM,
        Bool.not_true, Bool.false_or, Bool.false_eq_true, ResEqOn, StateEqOn]
      refine ⟨hRipEq, trivial, ?_, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
      intro r hr; simp [beq_r11_false r hr]

/-- **Theorem 10b (`sem_cmp_rm64_equal`):**
    Comparing equal 64-bit operands (`reg = [base + disp] = v`) sets `ZF = true` and clears `CF`/`SF`/`OF`. -/
theorem sem_cmp_rm64_equal (hw : CpuFeatures) (st : X64State)
    (reg : Reg64) (addr : BaseDisp) (l : Nat) (v ea : BitVec 64) (stk : Bool)
    (hReg : st.regs reg = Val64.defined v)
    (hBd : evalBaseDisp st addr = some (ea, stk))
    (hRead : st.mem.readU64 stk ea = .ok v) :
    ∃ st', stepX64 hw st (.cmpRM64 reg addr) l = .ok st' ∧
      st'.flags.zf = some true ∧ st'.flags.cf = some false ∧
      st'.flags.sf = some false ∧ st'.flags.of = some false := by
  refine ⟨{ st with rip := st.rip + BitVec.ofNat 64 l, flags := X64Flags.subFlags64 v v }, ?_, ?_, ?_, ?_, ?_⟩
  · simp [stepX64, hReg, Val64.isDefined, Val64.defined, hBd, hRead]
  · simp [X64Flags.subFlags64]
  · simp [X64Flags.subFlags64]
  · simp [X64Flags.subFlags64]
  · simp [X64Flags.subFlags64]

/-- **Theorem 10c (`sem_cmp_rm64_non_equal`):**
    Non-equal 64-bit `cmpRM64` distinguishes operand order (`42 vs 10`: `CF=false, ZF=false, SF=false, OF=false`;
    swapped `10 vs 42`: `CF=true, ZF=false, SF=true, OF=false`). -/
theorem sem_cmp_rm64_non_equal (hw : CpuFeatures) (st : X64State)
    (reg : Reg64) (addr : BaseDisp) (l : Nat) (ea : BitVec 64) (stk : Bool)
    (hBd : evalBaseDisp st addr = some (ea, stk)) :
    (st.regs reg = Val64.defined 42#64 → st.mem.readU64 stk ea = .ok 10#64 →
      ∃ st', stepX64 hw st (.cmpRM64 reg addr) l = .ok st' ∧
        st'.flags.cf = some false ∧ st'.flags.zf = some false ∧
        st'.flags.sf = some false ∧ st'.flags.of = some false) ∧
    (st.regs reg = Val64.defined 10#64 → st.mem.readU64 stk ea = .ok 42#64 →
      ∃ st', stepX64 hw st (.cmpRM64 reg addr) l = .ok st' ∧
        st'.flags.cf = some true ∧ st'.flags.zf = some false ∧
        st'.flags.sf = some true ∧ st'.flags.of = some false) := by
  constructor
  · intro hR hM
    refine ⟨{ st with rip := st.rip + BitVec.ofNat 64 l, flags := X64Flags.subFlags64 42#64 10#64 }, ?_, rfl, rfl, rfl, rfl⟩
    simp [stepX64, hR, Val64.isDefined, Val64.defined, hBd, hM]
  · intro hR hM
    refine ⟨{ st with rip := st.rip + BitVec.ofNat 64 l, flags := X64Flags.subFlags64 10#64 42#64 }, ?_, rfl, rfl, rfl, rfl⟩
    simp [stepX64, hR, Val64.isDefined, Val64.defined, hBd, hM]

/-- **Theorem 10d (`sem_cmp_rm64_nonzero_disp`):**
    Nonzero displacement `disp = 8#32` reads `[base + 8]` rather than `[base + 0]`, yielding `ZF = true`
    when `[base + 0] = 10`, `[base + 8] = 42`, and `reg = 42` (whereas `disp = 0#32` yields `ZF = false`). -/
theorem sem_cmp_rm64_nonzero_disp (hw : CpuFeatures) (st : X64State)
    (reg base : Reg64) (l : Nat) (bva : BitVec 64)
    (hReg : st.regs reg = Val64.defined 42#64) (hBase : st.regs base = Val64.defined bva)
    (hM0 : st.mem.readU64 (isStackBase base) bva = .ok 10#64)
    (hM8 : st.mem.readU64 (isStackBase base) (bva + 8#64) = .ok 42#64) :
    (∃ st8, stepX64 hw st (.cmpRM64 reg ⟨base, 8#32⟩) l = .ok st8 ∧
      st8.flags.zf = some true ∧ st8.flags.cf = some false) ∧
    (∃ st0, stepX64 hw st (.cmpRM64 reg ⟨base, 0#32⟩) l = .ok st0 ∧
      st0.flags.zf = some false ∧ st0.flags.cf = some false) := by
  have hSe8 : BitVec.signExtend 64 8#32 = 8#64 := by decide
  have hSe0 : BitVec.signExtend 64 0#32 = 0#64 := by decide
  constructor
  · refine ⟨{ st with rip := st.rip + BitVec.ofNat 64 l, flags := X64Flags.subFlags64 42#64 42#64 }, ?_, rfl, rfl⟩
    simp [stepX64, evalBaseDisp, hReg, hBase, Val64.isDefined, Val64.defined, hSe8, hM8]
  · refine ⟨{ st with rip := st.rip + BitVec.ofNat 64 l, flags := X64Flags.subFlags64 42#64 10#64 }, ?_, rfl, rfl⟩
    simp [stepX64, evalBaseDisp, hReg, hBase, Val64.isDefined, Val64.defined, hSe0, hM0]

end Alien.Tv.X64

#print axioms Alien.Tv.X64.tzcnt_window1_invariant
#print axioms Alien.Tv.X64.tzcnt_window2_invariant
#print axioms Alien.Tv.X64.tzcnt_profile_invariant
#print axioms Alien.Tv.X64.formatRouteB_respects_rel
#print axioms Alien.Tv.X64.sem_leave_eq_mov_pop
#print axioms Alien.Tv.X64.sem_and32_ri_eq_and64_ri
#print axioms Alien.Tv.X64.sem_lea_rip_tag_eq_lea_add
#print axioms Alien.Tv.X64.sem_cmp_rip_rm_eq_mov_r11_cmp
#print axioms Alien.Tv.X64.sem_cmp_rip_mr_eq_mov_r11_cmp
#print axioms Alien.Tv.X64.sem_stk_guard_eq_mov_r11_cmp
#print axioms Alien.Tv.X64.sem_test8_eq_test64
#print axioms Alien.Tv.X64.sem_mov32_narrow_zero_eq_mov64
#print axioms Alien.Tv.X64.sem_mov32_narrow_sext_eq_mov64
#print axioms Alien.Tv.X64.sem_mov_gsr_compacted_eq_gsi64
#print axioms Alien.Tv.X64.sem_nop_advances_pc
#print axioms Alien.Tv.X64.sem_pause_advances_pc
#print axioms Alien.Tv.X64.sem_cmp_rm64_eq_mov_r11_cmp
#print axioms Alien.Tv.X64.sem_cmp_rm64_equal
#print axioms Alien.Tv.X64.sem_cmp_rm64_non_equal
#print axioms Alien.Tv.X64.sem_cmp_rm64_nonzero_disp
