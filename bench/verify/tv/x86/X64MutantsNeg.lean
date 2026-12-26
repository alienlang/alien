/-
  Alien Translation Validation: H1 x86-64 Atomic Planted-Fault Mutant Matrix (65 IDs)
  + Audit R1 Regression Exploits & Big-O Scaling Witnesses
  ====================================================================================

  Clean-room Lean 4.36.0 (Init-only) proof suite killing ALL 65 atomic H1 mutants
  (`XM1`..`XM39`) PLUS all 8 adversarial audit exploits and all 3 Big-O scaling
  witnesses (wide-frame join, repeated straight-line `gs:[200]` publication,
  alternating raw/`.val` slot-0 straight-line rewrite), proved by pure Lean 4.36.0
  kernel reduction (`0 sorry`, `0 native_decide`, standard axioms only, explicit
  `#print axioms` on every public theorem).

  Clean-room architecture inspired by `anthropics/rattle`
  (https://github.com/anthropics/rattle, Anthropic PBC, Apache-2.0).
-/

import X64Bridge

namespace Alien.Tv.X64.Mutants

open Alien.Tv.X64

/-! ### 1. Fast Pure-Kernel Packed ELF64 Fixture Builder -/

/-- Direct GMP `Nat` word/byte packers (depth `O(1)` per field, zero intermediate `List.append`!). -/
private def putU16   (off v : Nat) : Nat := (v % 65536) <<< (8 * off)
private def putU32   (off v : Nat) : Nat := (v % 4294967296) <<< (8 * off)
private def putU64   (off v : Nat) : Nat := (v % 18446744073709551616) <<< (8 * off)
private def packBytesAux (sh acc : Nat) : List UInt8 → Nat
  | [] => acc | b :: bs => packBytesAux (sh + 8) (acc + (b.toNat <<< sh)) bs
private def putBytes (off : Nat) (bs : List UInt8) : Nat := packBytesAux (8 * off) 0 bs

/-- Encode a list of `X64Inst`s canonically into bytes (tail-recursive, `O(1)` kernel stack depth). -/
private def encSeqAux (acc : List UInt8) : List X64Inst → List UInt8
  | [] => acc.reverse | i :: is => encSeqAux ((encodeInstRaw i).reverse ++ acc) is
private def encSeq (ins : List X64Inst) : List UInt8 := encSeqAux [] ins
private def zeroLeaf256 : ByteTree := .leaf 256 0
private def zeroLeaf128 : ByteTree := .leaf 128 0

/-- 3,456 zero bytes (`640..4096`), checked in `O(1)` per leaf. -/
private def zeroMid3584 (dirtyByte : Option UInt8 := none) : ByteTree :=
  let l0 := match dirtyByte with | none => zeroLeaf128 | some b => .leaf 128 b.toNat
  let z2 := ByteTree.node 512 zeroLeaf256 zeroLeaf256; let z4 := ByteTree.node 1024 z2 z2
  let z8 := ByteTree.node 2048 z4 z4; let z6 := ByteTree.node 1536 z4 z2
  let z13 := ByteTree.node 3328 (ByteTree.node 1280 z4 zeroLeaf256) z8; let _ := z6; ByteTree.node 3456 l0 z13
private def packEhdr (entryVA phnum : Nat) : Nat := putBytes 0 [0x7F, 0x45, 0x4C, 0x46, 2, 1, 1, 0] + putU16 16 2 +
  putU16 18 62 + putU32 20 1 + putU64 24 entryVA + putU64 32 64 + putU64 40 0 + putU32 48 0 + putU16 52 64 + putU16 54
  56 + putU16 56 phnum
private def packPhdr (base ptype pflags poff pvaddr pfilesz pmemsz palign : Nat) : Nat := putU32 base ptype + putU32
  (base + 4) pflags + putU64 (base + 8) poff + putU64 (base + 16) pvaddr + putU64 (base + 24) pvaddr + putU64
  (base + 32) pfilesz + putU64 (base + 40) pmemsz + putU64 (base + 48) palign

/-- Fast literal 8-byte relocated Tier-2 `.framedRuntime` stub (`syscall; call <tgt>; ret`)
    at `codeVA` targeting grounded `tgtVA` (`tgtSym`) for hardened `checkTier2Stub` (zero `encodeInstRaw` overhead). -/
private def mkFramedStub8Lit (codeVA : BitVec 64) (d0 d1 d2 d3 : UInt8) (sym tgtSym : String) : GroundedRuntimeStub :=
  { sym := sym, codeVA := codeVA, expectedBytes := [0x0F, 0x05, 0xE8, d0, d1, d2, d3,
  0xC3], relocs := [{ byteOff := 3, targetSym := tgtSym, expectedMsgBytes := none }] }

/-- Helper constructing a verified 5-byte Tier-1 `.trapNoReturn` stub (`jmp rt_fatal_exit`)
    at `codeVA` (`0x400180` -> `disp = 0x4001F0 - 0x400185 = 0x6B`) targeting grounded `rt_fatal_exit`. -/
private def mkTier1TrapStub5 (codeVA : BitVec 64) (sym : String) : GroundedRuntimeStub :=
  { sym := sym, codeVA := codeVA, expectedBytes := [0xE9, 0x6B, 0x00, 0x00,
  0x00], relocs := [{ byteOff := 1, targetSym := "rt_fatal_exit", expectedMsgBytes := none }] }

/-- Canonical 14-byte Tier-2 non-returning terminal `exit_group(1); ud2` stub at `0x4001F0..0x4001FD`. -/
private def fatalExitStub14 : List UInt8 :=
  [0xB8, 0xE7, 0x00, 0x00, 0x00, 0xBF, 0x01, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x0F, 0x0B]

/-- Canonical 3-byte leaf helper stub (`xor eax, eax; ret`) satisfying `.leafHelper` role. -/
private def leafStub3 : List UInt8 := [0x31, 0xC0, 0xC3]

/-- Fast literal 16-byte `.framedRuntime` alias stubs packed into `w2` (`0x400200..0x400270`, zero relocs). -/
private def aliasPackW2 : Nat := putBytes 0x00 witFramedStub16 + putBytes 0x10 witFramedStub16 + putBytes 0x20
  witFramedStub16 + putBytes 0x30 witFramedStub16 + putBytes 0x40 witFramedStub16 + putBytes 0x50 witFramedStub16 +
  putBytes 0x60 witFramedStub16
private def aliasLeafW2 : ByteTree := .leaf 128 aliasPackW2

/-- Pack freeze alias at `0x4001B0` + `rt_fatal_exit` at `0x4001F0` into `w1`. -/
private def packAliasStubsW1 (freeze : FreezeAlias := .noop) : Nat :=
  let fBs := if freeze == .noop then [0xC3] else witFramedStub16; putBytes 0xB0 fBs + putBytes 0xF0 fatalExitStub14

/-- Grounded runtime alias stubs matching `packAliasStubsW1` (`0x4001B0`, `0x4001F0`) +
    `aliasLeafW2` (`0x400200..0x40026F`, zero relocs for fast pure-kernel `rfl`!). -/
private def defaultAliasStubs (freeze : FreezeAlias := .noop) (applyAlias : ApplyListAlias := .full)
    (fmt : RouteBFormatter := .generic) (marshReal : Bool := true) : List GroundedRuntimeStub :=
  let fSym := freezeAliasSym freeze; let fmtSym := formatterAliasSym fmt
  let fStub : GroundedRuntimeStub :=
    if freeze == .noop then { sym := fSym, codeVA := 0x4001B0#64, expectedBytes := [0xC3] }
    else { sym := fSym, codeVA := 0x4001B0#64, expectedBytes := witFramedStub16 }
  let baseStubs : List GroundedRuntimeStub :=
    [ fStub, { sym := "rt_fatal_exit", codeVA := 0x4001F0#64, expectedBytes := fatalExitStub14 }
    , { sym := fmtSym,                      codeVA := 0x400200#64, expectedBytes := witFramedStub16 }
    , { sym := applyListAliasSym applyAlias, codeVA := 0x400210#64, expectedBytes := witFramedStub16 } ]
  let marshStubs : List GroundedRuntimeStub :=
    if marshReal then
      [ { sym := "rt_cstr_to_num", codeVA := 0x400220#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_cons",      codeVA := 0x400230#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_reverse",   codeVA := 0x400240#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_car",       codeVA := 0x400250#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_cdr",       codeVA := 0x400260#64, expectedBytes := witFramedStub16 } ]
    else []
  baseStubs ++ marshStubs

/-- Build a canonical 2-PHDR ELF64 header + RX `.text` (`0..640`, `codeOff = 192`).
    Layout in `w1` (`0x400100..0x4001FF`):
    - `0x400100..0x40013F`: overflow of `mainBytes` (`drop 64`)
    - `0x400140..0x40015F`: `helperBytes` (32 bytes for certified extra user functions)
    - `0x400160..0x40017F`: `initBytes` (`xa_init_program`)
    - `0x400180..0x4001AF`: custom test `stubBytes`
    - `0x4001B0..0x4001BF`: grounded freeze alias (`[0xC3]` or `witFramedStub16`)
    - `0x4001F0..0x4001FD`: grounded `rt_fatal_exit` (`exit_group(1); ud2`)
    Layout in `w2` (`0x400200..0x40027F`):
    - `0x400200..0x40026F`: 7 grounded 16-byte formatter/applyList/marshalling alias stubs -/
private def hdr56 : Nat :=
  packEhdr 0x4000C0 2 + packPhdr 64 1 5 0 0x400000 640 640 4096 +
  packPhdr 120 1 6 4096 0x401000 256 256 4096

private def packAliasStubsW1Rel (freeze : FreezeAlias := .noop) : Nat :=
  let fBs := if freeze == .noop then [0xC3] else witFramedStub16
  putBytes 0 fBs + putBytes 0x40 fatalExitStub14

private def mkHdrAndRx2 (rxFlags rwFlags : BitVec 32) (mainBytes helperBytes initBytes stubBytes : List UInt8)
    (freeze : FreezeAlias := .noop) : ByteTree :=
  let hdr := if rxFlags == 5#32 && rwFlags == 6#32 then hdr56 else
    packEhdr 0x4000C0 2 + packPhdr 64 1 rxFlags.toNat 0 0x400000 640 640 4096 +
    packPhdr 120 1 rwFlags.toNat 4096 0x401000 256 256 4096
  let w0 := ByteTree.node 256 (.leaf 192 hdr) (.leaf 64 (putBytes 0 (mainBytes.take 64)))
  let w1Body := putBytes 0 (mainBytes.drop 64) + putBytes 64 helperBytes + putBytes 96 initBytes + putBytes 128 stubBytes
  let w1 := ByteTree.node 256 (.leaf 176 w1Body) (.leaf 80 (packAliasStubsW1Rel freeze))
  ByteTree.node 640 (ByteTree.node 512 w0 w1) aliasLeafW2

/-- Build a canonical 3-PHDR `PT_NOTE` ELF64 header + RX `.text` (`0..640`, `codeOff = 288`),
    carrying exact 12-byte name `"ALIEN_AIR_1\0"` at `244..255` and exact 16-byte descriptor
    `"M4B_X64_JIT_V01\0"` at `256..271` (`w1 + 0..15`). -/
private def mkHdrAndRx3 (noteType noteFlags : BitVec 32) (mainBytes initBytes : List UInt8) : ByteTree :=
  let w0 := packEhdr 0x400120 3 + packPhdr 64 1 5 0 0x400000 640 640 4096 +
    packPhdr 120 1 6 4096 0x401000 256 256 4096 +
    packPhdr 176 noteType.toNat noteFlags.toNat 232 (elfBaseVA + 232) 40 40 4 +
    putU32 232 12 + putU32 236 16 + putU32 240 0x41495201 + putBytes 244 alienNoteName
  let w1 := putBytes 0 alienJitNoteDesc + putBytes 32 mainBytes + putBytes 128 initBytes + packAliasStubsW1 .noop
  ByteTree.node 640 (ByteTree.node 512 (.leaf 256 w0) (.leaf 256 w1)) aliasLeafW2

/-- Default 256-byte RW `.data` page (`0x401000..0x401100`) matching live Alien wire formats (GPT-A H1/M7):
    - `0x00..0x17`: `xa_exports_table` entry 0 = `(namePtr, cloPtr = 0x4010B8, arity)` (3 x u64)
    - `0x18..0x2F`: closing 24-byte `BTBL2` sentinel `(0, 1112817987, 0)` (ends at `0x401030`)
    - `0x30..0x3F`: live 16-byte `BTBL2` entry 0 = `(namePtr, fnStart)` immediately at `derivedBtbl2VA = 0x401030`
    - `0x40..0x4F`: closing 16-byte `BTBL2` terminator `(0, 0)`
    - `0x60..0x77`: export C string bytes
    - `0x78..0x8F`: `xstr_0` (8B length + payload)
    - `0x90..0xA7`: `xjtbl_0` (two 8B case target VAs)
    - `0xA8..0xB7`: trap message C strings (`"div0\0"`, `"oob!\0"`)
    - `0xB8..0xDF`: 40-byte 5-qword static closure descriptor `(10272, codePtr, arity, 0, 7)` (`cloPtr = 0x4010B8`) -/
private def mkRwDataNat (expName : List UInt8 := cliMainTok) (expArity : Int64 := 0) (codePtr : BitVec 64 := 0x4000C0#64)
    (btblNamePtr : BitVec 64 := 0x401060#64) (btblFnStart : BitVec 64 := 0x4000C0#64) (strLenWord : BitVec 64 := 2#64)
    (strPayload : List UInt8 := [0x68, 0x69]) (jtbl0 : BitVec 64 := 0x4000C0#64) (jtbl1 : BitVec 64 := 0x4000C0#64)
    (sentinel : BitVec 64 := btbl2Sentinel) (cloHdrWord : BitVec 64 := staticClosureHdrWord) : Nat :=
  putU64 0x00 0x401060 + putU64 0x08 0x4010B8 + putU64 0x10 expArity.toBitVec.toNat +
  putU64 0x18 0 + putU64 0x20 sentinel.toNat + putU64 0x28 0 +
  putU64 0x30 btblNamePtr.toNat + putU64 0x38 btblFnStart.toNat +
  putBytes 0x60 expName +
  putU64 0x78 strLenWord.toNat + putBytes 0x80 strPayload +
  putU64 0x90 jtbl0.toNat + putU64 0x98 jtbl1.toNat +
  putBytes 0xA8 [0x64, 0x69, 0x76, 0x30] +
  putBytes 0xB0 [0x6F, 0x6F, 0x62, 0x21] +
  putU64 0xB8 cloHdrWord.toNat + putU64 0xC0 codePtr.toNat +
  putU64 0xC8 expArity.toBitVec.toNat + putU64 0xD0 0 + putU64 0xD8 7

private def mkRwData (expName : List UInt8 := cliMainTok) (expArity : Int64 := 0) (codePtr : BitVec 64 := 0x4000C0#64)
    (btblNamePtr : BitVec 64 := 0x401060#64) (btblFnStart : BitVec 64 := 0x4000C0#64) (strLenWord : BitVec 64 := 2#64)
    (strPayload : List UInt8 := [0x68, 0x69]) (jtbl0 : BitVec 64 := 0x4000C0#64) (jtbl1 : BitVec 64 := 0x4000C0#64)
    (sentinel : BitVec 64 := btbl2Sentinel) (cloHdrWord : BitVec 64 := staticClosureHdrWord) : ByteTree :=
  .leaf 256 (mkRwDataNat expName expArity codePtr btblNamePtr btblFnStart strLenWord strPayload jtbl0 jtbl1 sentinel cloHdrWord)

/-- Assemble a complete 4,352-byte `ByteTree` ELF64 image. -/
private def mkElfBT (rxTree midTree rwTree : ByteTree) : ByteTree :=
  ByteTree.node 4352 (ByteTree.node 4096 rxTree midTree) rwTree

/-- Canonical 3-class RW static data manifest matching `mkRwData`. -/
private def baseDataSpec (freeze : FreezeAlias := .noop) : X64StaticDataSpec :=
  { rwConst      := [⟨0x401000, 0x4010E0⟩]
  , rwInitCpu    := [⟨0x4010E0, 0x4010E8⟩]
  , rwInitConst  := []
  , rwRuntimeMut := [⟨0x4010E8, 0x401100⟩]
  , freezeAlias  := freeze }

/-- Canonical symbol table for a single-function Route A image (`xa-cli-main` at `0x4000C0`). -/
private def mkSymTbl (fnName : String := "xa-cli-main") (fnVA : BitVec 64 := 0x4000C0#64) (fnArity : Nat := 0)
    (expName : List UInt8 := cliMainTok) (expArity : Int64 := 0)
    (extraFns : List (String × BitVec 64 × Nat) := [])
    (extraLabels : List (String × BitVec 64) := [])
    (stubs : List GroundedRuntimeStub := []) (jtbls : List JumpTableSpec := [])
    (strs : List StaticStrSpec := [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }])
    (btbl : List GroundedBtbl2 := [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }])
    (initVA : BitVec 64 := 0x400160#64) (initEndVA : BitVec 64 := 0x400161#64)
    (initCallTgt : Option (BitVec 64) := none) (applyAlias : ApplyListAlias := .full) (marshReal : Bool := true)
    (freeze : FreezeAlias := .noop) : X64SymTable :=
  { userFns          := (fnName, fnVA, fnArity) :: extraFns
  , labels           := ("rt_d_msg_div0", 0x4010A8#64) :: ("rt_d_msg_oob", 0x4010B0#64) :: extraLabels
  , runtimeStubs := defaultAliasStubs freeze applyAlias .generic marshReal ++ stubs, jumpTables := jtbls
  , staticStrs := strs, bmi2FlagVA := 0x4010E0#64, initProgramVA := initVA, initProgramEndVA := initEndVA
  , launcherInfo     :=
    { exportsTableVA  := 0x401000#64
    , exports         := [{ nameBytes := expName, arity := expArity, cloPtr := 0x4010B8#64, codePtr := fnVA, retShape := 1 }]
    , btbl2VA := 0x401030#64, btbl2 := btbl, initProgramVA := initVA, formatterAlias := .generic
    , applyListAlias := applyAlias, marshallingReal := marshReal, initCallTarget := initCallTgt } }

/-- Minimal straight-line entry block spec for a function at `startVA` (`entryR11Poison := true`, GPT-A H3). -/
private def mkEntryBlk (startVA : BitVec 64) (arity : Nat := 0) (prof : CpuFeatures := CpuFeatures.baseline)
    (prov : List (Reg64 × RegProv) := []) : X64BlockSpec :=
  { pc := startVA, entryFrame := FrameState.entry arity, entryFlagDef := FlagMask.empty
  , entryBmi2 := prof.hasBmi2, entryJtblBound := none, entryR11Poison := true, entryProv := prov }

/-- Minimal single-block witness for a function. -/
private def mkSimpleWit (fnName : String) (startVA : BitVec 64)
    (arity : Nat := 0) (extraMax : Nat := 0) (maxGc : Nat := 0) (prof : CpuFeatures := CpuFeatures.baseline)
    (prov : List (Reg64 × RegProv) := [])
    (extraBlks : List X64BlockSpec := [])
    (extraInitGc : List (BitVec 64 × List Nat) := []) : X64FnWitness :=
  let inEx := if arity > 6 then arity - 6 else 0; let entryKeys := (List.range inEx).map (fun i => maxGc + i)
  { fnName := fnName, extraMax := extraMax
  , blockInitGc := (startVA, entryKeys) :: extraInitGc, blocks := mkEntryBlk startVA arity prof prov :: extraBlks }

/-- Build certified stub bytes + `X64MirFn` + `X64FnWitness` for one extra user function at `va`
    (placed relative to `0x400140` inside the 32-byte helper region `0x400140..0x40015F`). -/
private def mkCertifiedExtraFn (spec : String × BitVec 64 × Nat) (prof : CpuFeatures) :
    List X64Inst × X64MirFn × X64FnWitness :=
  let (nm, va, ar) := spec; let ins : List X64Inst := if ar > 6 then [.gsStoreImm64 200#32 0#32, .ret] else [.ret]
  let bs := encSeq ins; let endVA := BitVec.ofNat 64 (va.toNat + bs.length)
  let fn : X64MirFn :=
    { name := nm, codeStartVA := va, codeEndVA := endVA
    , arity := ar, retShape := 1, maxGcSlots := 0, items := ins.map (.inst · none) }
  let exMax := if ar > 6 then ar - 6 else 0; let wit := mkSimpleWit nm va ar exMax 0 prof; (ins, fn, wit)

/-- Pack certified extra user functions into the 32-byte helper byte buffer starting at `0x400140`. -/
private def packHelperRegion (extraFns : List (String × BitVec 64 × Nat)) (prof : CpuFeatures) :
    List UInt8 × List X64MirFn × List X64FnWitness :=
  let built := extraFns.map (fun s => (s.2.1.toNat - 0x400140, mkCertifiedExtraFn s prof))
  let rec writeAt (buf : List UInt8) (off : Nat) (bs : List UInt8) : List UInt8 :=
    let pad := if off > buf.length then List.replicate (off - buf.length) (0 : UInt8) else []; let base := buf ++ pad
    base.take off ++ bs ++ base.drop (off + bs.length)
  let bytes := built.foldl (fun acc (off, ins, _, _) => writeAt acc off (encSeq ins)) []
  let fns := built.map (fun (_, _, fn, _) => fn); let wits := built.map (fun (_, _, _, w) => w); (bytes, fns, wits)

/-- Helper running `checkX64ElfStage3` on a single-function Route A image with `init = [ret]`.
    All `extraFns` are genuinely certified in `x64Mir.fns` & `wits` (satisfying H2), while
    `uncertifiedExtraFns` + `rawHelperBytes` allow testing uncertified-userFn exploits directly. -/
private def runSingleFn (mirItems : List X64MirItem) (elfIns : List X64Inst)
    (prof : CpuFeatures := CpuFeatures.baseline) (arity : Nat := 0) (maxGc : Nat := 0) (extraMax : Nat := 0)
    (prov : List (Reg64 × RegProv) := [])
    (extraBlks : List X64BlockSpec := [])
    (extraInitGc : List (BitVec 64 × List Nat) := [])
    (extraFns : List (String × BitVec 64 × Nat) := [])
    (uncertifiedExtraFns : List (String × BitVec 64 × Nat) := [])
    (rawHelperBytes : Option (List UInt8) := none) (stubs : List GroundedRuntimeStub := [])
    (jtbls : List JumpTableSpec := []) (jtbl0 : BitVec 64 := 0x4000C0#64) (jtbl1 : BitVec 64 := 0x4000C0#64)
    (extraLabels : List (String × BitVec 64) := []) : Bool :=
  let bs := encSeq elfIns; let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length); let initBs := encodeInstRaw .ret
  let stubBs := stubs.foldr (fun s acc => s.expectedBytes ++ acc) []
  let (certHelperBs, certExtraFns, certExtraWits) := packHelperRegion extraFns prof
  let helperBs := rawHelperBytes.getD certHelperBs
  let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 bs helperBs initBs stubBs) (zeroMid3584)
                       (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] jtbl0 jtbl1)
  let fn : X64MirFn :=
    { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
    , arity := arity, retShape := 1, maxGcSlots := maxGc, items := mirItems }
  let mirMod : X64MirMod := { fns := fn :: certExtraFns, initRoot := none }
  let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 (extraFns ++ uncertifiedExtraFns) extraLabels stubs jtbls
                  [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                  [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
  let wit := mkSimpleWit "xa-cli-main" 0x4000C0#64 arity extraMax maxGc prof prov extraBlks extraInitGc
  checkX64ElfStage3 elfBT mirMod symTbl (baseDataSpec) none ["xa-cli-main"] prof (wit :: certExtraWits)

/-! ### 1B. Pure-Kernel Parametric Stage-3 Factorization & Short-Circuit Lemmas (0 Sorry) -/

private def baseElfOf (m0 w1Body rwVal : Nat) : ByteTree :=
  let w0 := ByteTree.node 256 (.leaf 192 hdr56) (.leaf 64 m0)
  let w1 := ByteTree.node 256 (.leaf 176 w1Body) (.leaf 80 (packAliasStubsW1Rel .noop))
  mkElfBT (ByteTree.node 640 (ByteTree.node 512 w0 w1) aliasLeafW2) (zeroMid3584 none) (.leaf 256 rwVal)
private def baseImgOf (m0 w1Body rwVal : Nat) : Elf64Image :=
  { elfBT := baseElfOf m0 w1Body rwVal, phnum := 2, entryVA := 0x4000C0#64, codeOff := 192
  , textEnd := 640, dataOff := 4096, dataFilesz := 256, dataMemsz := 256, hasJitNote := false }
private theorem getByte_node_left (n : Nat) (l r : ByteTree) (i : Nat) (h : i < l.byteLen) :
    (ByteTree.node n l r).getByte? i = l.getByte? i := by simp only [ByteTree.getByte?, h, ite_true]
private theorem bool_rec_reflects_false {P : Prop} {A : Type}
    (f : Bool.Reflects false P -> A) (t : Bool.Reflects true P -> A)
    (b : Bool) (hb : b.Reflects P) (h : b = false) :
    Bool.rec (motive := fun x => x.Reflects P -> A) f t b hb = f (Eq.mp (congrArg (fun x => x.Reflects P) h) hb) := by subst h; rfl
private theorem bool_rec_reflects_true {P : Prop} {A : Type}
    (f : Bool.Reflects false P -> A) (t : Bool.Reflects true P -> A)
    (b : Bool) (hb : b.Reflects P) (h : b = true) :
    Bool.rec (motive := fun x => x.Reflects P -> A) f t b hb = t (Eq.mp (congrArg (fun x => x.Reflects P) h) hb) := by subst h; rfl
private theorem checkBytesEqBT_node_right (n : Nat) (l r : ByteTree) (pos : Nat) (bs : List UInt8)
    (h : l.byteLen <= pos) : checkBytesEqBT (ByteTree.node n l r) pos bs = checkBytesEqBT r (pos - l.byteLen) bs := by
  cases bs with | nil => rfl | cons b rest =>
    have hlt : Not (pos < l.byteLen) := Nat.not_lt.mpr h
    unfold checkBytesEqBT; simp only [List.length_cons]
    congr 1; conv => lhs; whnf; rw [bool_rec_reflects_false _ _ _ _ (decide_eq_false hlt)]
private theorem checkBytesEqBT_node_left (n : Nat) (l r : ByteTree) (pos : Nat) (bs : List UInt8)
    (h : pos + bs.length <= l.byteLen) : checkBytesEqBT (ByteTree.node n l r) pos bs = checkBytesEqBT l pos bs := by
  cases bs with | nil => rfl | cons b rest =>
    simp only [List.length_cons] at h; have h1 : pos < l.byteLen := by omega
    unfold checkBytesEqBT; simp only [List.length_cons]
    congr 1; conv => lhs; whnf; rw [bool_rec_reflects_true _ _ _ _ (decide_eq_true h1)]; simp only [h, ite_true]
private theorem checkAllZeroRangeBT_node_left (n : Nat) (l r : ByteTree) (lo hi : Nat)
    (hlo : lo < hi) (hhi : hi <= l.byteLen) :
    checkAllZeroRangeBT (ByteTree.node n l r) lo hi = checkAllZeroRangeBT l lo hi := by
  conv => lhs; unfold checkAllZeroRangeBT
  have h1 : Not (lo >= hi) := by omega
  have h2 : lo < l.byteLen := by omega
  have h3 : Not (hi > l.byteLen) := by omega
  have h4 : min hi l.byteLen = hi := Nat.min_eq_left hhi
  simp only [h1, h2, h3, h4, ite_false, ite_true, Bool.and_true]
private theorem checkAllZeroRangeBT_node_right (n : Nat) (l r : ByteTree) (lo hi : Nat)
    (hlo : l.byteLen <= lo) (hhi : lo < hi) :
    checkAllZeroRangeBT (ByteTree.node n l r) lo hi = checkAllZeroRangeBT r (lo - l.byteLen) (hi - l.byteLen) := by
  conv => lhs; unfold checkAllZeroRangeBT
  have h1 : Not (lo >= hi) := by omega
  have h2 : Not (lo < l.byteLen) := by omega
  have h3 : hi > l.byteLen := by omega
  by_cases heq : lo > l.byteLen
  . simp only [h1, h2, h3, heq, ite_false, ite_true, Bool.true_and]
  . have hsub : lo - l.byteLen = 0 := by omega
    simp only [h1, h2, h3, heq, hsub, ite_false, ite_true, Bool.true_and]
private theorem checkBytes_w1Alias (m0 w1Body rwVal : Nat) (off : Nat) (bs : List UInt8) (hlen : off + bs.length <= 80) :
    checkBytesEqBT (baseElfOf m0 w1Body rwVal) (432 + off) bs = checkBytesEqBT (.leaf 80 (packAliasStubsW1Rel .noop)) off bs := by
  unfold baseElfOf mkElfBT
  rw [checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
      checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
      checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
      checkBytesEqBT_node_right _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
      checkBytesEqBT_node_right _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega)]
  simp only [ByteTree.byteLen]; rw [show 432 + off - 256 - 176 = off by omega]
private theorem checkBytes_w2Alias (m0 w1Body rwVal : Nat) (off : Nat) (bs : List UInt8) (hlen : off + bs.length <= 128) :
    checkBytesEqBT (baseElfOf m0 w1Body rwVal) (512 + off) bs = checkBytesEqBT aliasLeafW2 off bs := by
  unfold baseElfOf mkElfBT
  rw [checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega)]
  rw [checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega)]
  rw [checkBytesEqBT_node_right _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega)]
  simp only [ByteTree.byteLen]; rw [show 512 + off - 512 = off by omega]
private theorem zeroPad_base (m0 w1Body rwVal : Nat) : checkInterSegmentZeroPad (baseImgOf m0 w1Body rwVal) = true := by
  unfold checkInterSegmentZeroPad baseImgOf baseElfOf mkElfBT; dsimp only
  rw [checkAllZeroRangeBT_node_left _ _ _ _ _ (by omega) (by simp only [ByteTree.byteLen]; omega)]
  rw [checkAllZeroRangeBT_node_right _ _ _ _ _ (by simp only [ByteTree.byteLen]; omega) (by omega)]
  simp only [ByteTree.byteLen]; decide +kernel
private theorem parseElf_base (m0 w1Body rwVal : Nat) :
    parseElf64Packed (baseElfOf m0 w1Body rwVal) = some (baseImgOf m0 w1Body rwVal) := by
  have hwf : (baseElfOf m0 w1Body rwVal).wf = true := by
    unfold baseElfOf mkElfBT; simp only [ByteTree.wf, ByteTree.byteLen]; decide +kernel
  have hget : forall i, i < 192 -> (baseElfOf m0 w1Body rwVal).getByte? i = (ByteTree.leaf 192 hdr56).getByte? i := by
    intro i hi; unfold baseElfOf mkElfBT
    rw [getByte_node_left _ _ _ _ (by simp only [ByteTree.byteLen]; omega), getByte_node_left _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
        getByte_node_left _ _ _ _ (by simp only [ByteTree.byteLen]; omega), getByte_node_left _ _ _ _ (by simp only [ByteTree.byteLen]; omega),
        getByte_node_left _ _ _ _ (by simp only [ByteTree.byteLen]; omega)]
  have hslice : forall pos k, pos + k <= 192 -> (baseElfOf m0 w1Body rwVal).readSlice pos k = (ByteTree.leaf 192 hdr56).readSlice pos k := by
    intro pos k hk; induction k generalizing pos with
    | zero => rfl
    | succ k ih =>
      simp only [ByteTree.readSlice, hget pos (by omega)]
      cases (ByteTree.leaf 192 hdr56).getByte? pos with | none => rfl | some b => rw [ih (pos + 1) (by omega)]
  have hzero : forall pos k, pos + k <= 192 -> checkAllZeroBT (baseElfOf m0 w1Body rwVal) pos k = checkAllZeroBT (ByteTree.leaf 192 hdr56) pos k := by
    intro pos k hk; induction k generalizing pos with
    | zero => rfl
    | succ k ih =>
      simp only [checkAllZeroBT, hget pos (by omega)]
      cases (ByteTree.leaf 192 hdr56).getByte? pos with | none => rfl | some b => simp only [ih (pos + 1) (by omega)]
  have h16 : forall off, off + 2 <= 192 -> readBTU16 (baseElfOf m0 w1Body rwVal) off = readBTU16 (ByteTree.leaf 192 hdr56) off := fun off ho => by simp only [readBTU16, hslice off 2 ho]
  have h32 : forall off, off + 4 <= 192 -> readBTU32 (baseElfOf m0 w1Body rwVal) off = readBTU32 (ByteTree.leaf 192 hdr56) off := fun off ho => by simp only [readBTU32, hslice off 4 ho]
  have h64 : forall off, off + 8 <= 192 -> readBTU64 (baseElfOf m0 w1Body rwVal) off = readBTU64 (ByteTree.leaf 192 hdr56) off := fun off ho => by simp only [readBTU64, hslice off 8 ho]
  have hmag : checkBytesEqBT (baseElfOf m0 w1Body rwVal) 0 [0x7F, 0x45, 0x4C, 0x46, 2, 1, 1, 0] = true := by
    unfold baseElfOf mkElfBT
    rw [checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; decide), checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; decide),
        checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; decide), checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; decide),
        checkBytesEqBT_node_left _ _ _ _ _ (by simp only [ByteTree.byteLen]; decide)]; decide +kernel
  have hlen : (baseElfOf m0 w1Body rwVal).byteLen = 4352 := rfl
  unfold parseElf64Packed; rw [hwf, hlen, hmag, hzero 8 8 (by omega)]
  rw [h16 16 (by omega), h16 18 (by omega), h32 20 (by omega), h64 24 (by omega), h64 32 (by omega), h64 40 (by omega),
      h32 48 (by omega), h16 52 (by omega), h16 54 (by omega), h16 56 (by omega), h16 58 (by omega), h16 60 (by omega),
      h16 62 (by omega), h32 64 (by omega), h32 68 (by omega), h64 72 (by omega), h64 80 (by omega), h64 88 (by omega),
      h64 96 (by omega), h64 104 (by omega), h64 112 (by omega), h32 120 (by omega), h32 124 (by omega), h64 128 (by omega),
      h64 136 (by omega), h64 144 (by omega), h64 152 (by omega), h64 160 (by omega), h64 168 (by omega)]
  have hz8 : checkAllZeroBT (.leaf 192 hdr56) 8 8 = true := (by decide +kernel); have hz16 : checkAllZeroBT (.leaf 192 hdr56) 176 16 = true := by decide +kernel
  have h16v : readBTU16 (.leaf 192 hdr56) 16 = some 2#16 := (by decide +kernel); have h18v : readBTU16 (.leaf 192 hdr56) 18 = some 62#16 := by decide +kernel
  have h20v : readBTU32 (.leaf 192 hdr56) 20 = some 1#32 := (by decide +kernel); have h24v : readBTU64 (.leaf 192 hdr56) 24 = some 0x4000C0#64 := by decide +kernel
  have h32v : readBTU64 (.leaf 192 hdr56) 32 = some 64#64 := (by decide +kernel); have h40v : readBTU64 (.leaf 192 hdr56) 40 = some 0#64 := by decide +kernel
  have h48v : readBTU32 (.leaf 192 hdr56) 48 = some 0#32 := (by decide +kernel); have h52v : readBTU16 (.leaf 192 hdr56) 52 = some 64#16 := by decide +kernel
  have h54v : readBTU16 (.leaf 192 hdr56) 54 = some 56#16 := (by decide +kernel); have h56v : readBTU16 (.leaf 192 hdr56) 56 = some 2#16 := by decide +kernel
  have h58v : readBTU16 (.leaf 192 hdr56) 58 = some 0#16 := (by decide +kernel); have h60v : readBTU16 (.leaf 192 hdr56) 60 = some 0#16 := by decide +kernel
  have h62v : readBTU16 (.leaf 192 hdr56) 62 = some 0#16 := (by decide +kernel); have h64v : readBTU32 (.leaf 192 hdr56) 64 = some 1#32 := by decide +kernel
  have h68v : readBTU32 (.leaf 192 hdr56) 68 = some 5#32 := (by decide +kernel); have h72v : readBTU64 (.leaf 192 hdr56) 72 = some 0#64 := by decide +kernel
  have h80v : readBTU64 (.leaf 192 hdr56) 80 = some 0x400000#64 := (by decide +kernel); have h88v : readBTU64 (.leaf 192 hdr56) 88 = some 0x400000#64 := by decide +kernel
  have h96v : readBTU64 (.leaf 192 hdr56) 96 = some 640#64 := (by decide +kernel); have h104v : readBTU64 (.leaf 192 hdr56) 104 = some 640#64 := by decide +kernel
  have h112v : readBTU64 (.leaf 192 hdr56) 112 = some 4096#64 := (by decide +kernel); have h120v : readBTU32 (.leaf 192 hdr56) 120 = some 1#32 := by decide +kernel
  have h124v : readBTU32 (.leaf 192 hdr56) 124 = some 6#32 := (by decide +kernel); have h128v : readBTU64 (.leaf 192 hdr56) 128 = some 4096#64 := by decide +kernel
  have h136v : readBTU64 (.leaf 192 hdr56) 136 = some 0x401000#64 := (by decide +kernel); have h144v : readBTU64 (.leaf 192 hdr56) 144 = some 0x401000#64 := by decide +kernel
  have h152v : readBTU64 (.leaf 192 hdr56) 152 = some 256#64 := (by decide +kernel); have h160v : readBTU64 (.leaf 192 hdr56) 160 = some 256#64 := by decide +kernel
  have h168v : readBTU64 (.leaf 192 hdr56) 168 = some 4096#64 := by decide +kernel
  rw [hz8, h16v, h18v, h20v, h24v, h32v, h40v, h48v, h52v, h54v, h56v, h58v, h60v, h62v,
      h64v, h68v, h72v, h80v, h88v, h96v, h104v, h112v, h120v, h124v, h128v, h136v, h144v, h152v, h160v, h168v]
  dsimp only
  rw [show (2#16).toNat = 2 from rfl, show (if (2 == 2) = true then 176 else 272) = 176 from rfl,
      show (if (2 == 2) = true then 192 else 288) = 192 from rfl, hzero 176 16 (by omega), hz16]; rfl
private theorem checkRxBytes_w1Alias (m0 w1Body rwVal : Nat) (va : BitVec 64) (off : Nat) (bs : List UInt8)
    (hva : va.toNat = elfBaseVA + (432 + off)) (hlen : off + bs.length <= 80)
    (hchk : checkBytesEqBT (.leaf 80 (packAliasStubsW1Rel .noop)) off bs = true) :
    checkRxBytesAt (baseImgOf m0 w1Body rwVal) va bs = true := by
  unfold checkRxBytesAt baseImgOf; dsimp only
  have h1 : Not (va.toNat < elfBaseVA + 192) := by omega
  have h2 : va.toNat - elfBaseVA = 432 + off := by omega
  have h3 : Not (432 + off + bs.length > 640) := by omega
  simp only [h1, h2, h3, ite_false]; rw [checkBytes_w1Alias m0 w1Body rwVal off bs hlen, hchk]
private theorem checkRxBytes_w2Alias (m0 w1Body rwVal : Nat) (va : BitVec 64) (off : Nat) (bs : List UInt8)
    (hva : va.toNat = elfBaseVA + (512 + off)) (hlen : off + bs.length <= 128)
    (hchk : checkBytesEqBT aliasLeafW2 off bs = true) :
    checkRxBytesAt (baseImgOf m0 w1Body rwVal) va bs = true := by
  unfold checkRxBytesAt baseImgOf; dsimp only
  have h1 : Not (va.toNat < elfBaseVA + 192) := by omega
  have h2 : va.toNat - elfBaseVA = 512 + off := by omega
  have h3 : Not (512 + off + bs.length > 640) := by omega
  simp only [h1, h2, h3, ite_false]; rw [checkBytes_w2Alias m0 w1Body rwVal off bs hlen, hchk]
private theorem defaultAliasStubs_all_ok (m0 w1Body rwVal : Nat)
    (symIdx : SymIndex) (dataSpec : X64StaticDataSpec) (rwIdx : RwConstIndex dataSpec)
    (callCloBmap : Option (Prod Nat (Array Bool))) (isStubEntryVA isNoReturnEntryVA : Nat -> Bool) :
    let img := baseImgOf m0 w1Body rwVal
    let rxLo := elfBaseVA + img.codeOff; let rxHi := elfBaseVA + img.textEnd
    (defaultAliasStubs .noop .full .generic true).all (fun stub =>
      let bsLen := stub.expectedBytes.length
      let allowBmap := if stub.sym == "rt_call_clo_vec" then callCloBmap else none
      stub.sym != "rt_err_val" && stub.sym != "rt_b_xa_try" && bsLen > 0 &&
      checkRxBytesAt img stub.codeVA stub.expectedBytes &&
      checkStubTemplate stub rxLo rxHi allowBmap isStubEntryVA symIdx.isCodeEntryVA
        symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA &&
      stub.relocs.all (fun r => checkGroundedReloc img symIdx dataSpec stub r bsLen rwIdx)) = true := by
  have hdef : defaultAliasStubs .noop .full .generic true =
      [ { sym := "rt_freeze_noop", codeVA := 0x4001B0#64, expectedBytes := [0xC3] }
      , { sym := "rt_fatal_exit", codeVA := 0x4001F0#64, expectedBytes := fatalExitStub14 }
      , { sym := "rt_cli_emit_result", codeVA := 0x400200#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_apply_list", codeVA := 0x400210#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_cstr_to_num", codeVA := 0x400220#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_cons", codeVA := 0x400230#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_reverse", codeVA := 0x400240#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_car", codeVA := 0x400250#64, expectedBytes := witFramedStub16 }
      , { sym := "rt_b_cdr", codeVA := 0x400260#64, expectedBytes := witFramedStub16 } ] := rfl
  dsimp only; rw [hdef]; simp only [List.all_cons, List.all_nil, Bool.and_true]
  have hr0 := checkRxBytes_w1Alias m0 w1Body rwVal 0x4001B0#64 0 [0xC3] (by decide) (by decide) (by decide +kernel)
  have hr1 := checkRxBytes_w1Alias m0 w1Body rwVal 0x4001F0#64 0x40 fatalExitStub14 (by decide) (by decide) (by decide +kernel)
  have hr2 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400200#64 0x00 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr3 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400210#64 0x10 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr4 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400220#64 0x20 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr5 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400230#64 0x30 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr6 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400240#64 0x40 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr7 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400250#64 0x50 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hr8 := checkRxBytes_w2Alias m0 w1Body rwVal 0x400260#64 0x60 witFramedStub16 (by decide) (by decide) (by decide +kernel)
  have hco : (baseImgOf m0 w1Body rwVal).codeOff = 192 := rfl
  have hte : (baseImgOf m0 w1Body rwVal).textEnd = 640 := rfl
  rw [hco, hte, hr0, hr1, hr2, hr3, hr4, hr5, hr6, hr7, hr8]
  have ht0 : checkStubTemplate { sym := "rt_freeze_noop", codeVA := 0x4001B0#64, expectedBytes := [0xC3] } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht1 : checkStubTemplate { sym := "rt_fatal_exit", codeVA := 0x4001F0#64, expectedBytes := fatalExitStub14 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht2 : checkStubTemplate { sym := "rt_cli_emit_result", codeVA := 0x400200#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht3 : checkStubTemplate { sym := "rt_apply_list", codeVA := 0x400210#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht4 : checkStubTemplate { sym := "rt_cstr_to_num", codeVA := 0x400220#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht5 : checkStubTemplate { sym := "rt_b_cons", codeVA := 0x400230#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht6 : checkStubTemplate { sym := "rt_b_reverse", codeVA := 0x400240#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht7 : checkStubTemplate { sym := "rt_b_car", codeVA := 0x400250#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  have ht8 : checkStubTemplate { sym := "rt_b_cdr", codeVA := 0x400260#64, expectedBytes := witFramedStub16 } (elfBaseVA + 192) (elfBaseVA + 640) none isStubEntryVA symIdx.isCodeEntryVA symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA = true := Eq.refl true
  simp only [show ("rt_freeze_noop" == "rt_call_clo_vec") = false from rfl,
             show ("rt_fatal_exit" == "rt_call_clo_vec") = false from rfl,
             show ("rt_cli_emit_result" == "rt_call_clo_vec") = false from rfl,
             show ("rt_apply_list" == "rt_call_clo_vec") = false from rfl,
             show ("rt_cstr_to_num" == "rt_call_clo_vec") = false from rfl,
             show ("rt_b_cons" == "rt_call_clo_vec") = false from rfl,
             show ("rt_b_reverse" == "rt_call_clo_vec") = false from rfl,
             show ("rt_b_car" == "rt_call_clo_vec") = false from rfl,
             show ("rt_b_cdr" == "rt_call_clo_vec") = false from rfl, Bool.false_eq_true, ite_false]
  rw [ht0, ht1, ht2, ht3, ht4, ht5, ht6, ht7, ht8]; decide +kernel
private theorem checkGroundedRuntimeClosure_base_eq (m0 w1Body rwVal : Nat)
    (symIdx : SymIndex) (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec)
    (x64Mir : X64MirMod) (rwIdx : RwConstIndex dataSpec) (extraStubs : List GroundedRuntimeStub) (hStubs : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true ++ extraStubs) (hNoCCV : extraStubs.all (fun s => s.sym != "rt_call_clo_vec") = true) :
    checkGroundedRuntimeClosure (baseImgOf m0 w1Body rwVal) symIdx symTbl dataSpec x64Mir rwIdx =
      (let img := baseImgOf m0 w1Body rwVal
       let allCodeSyms := "xa_init_program" :: (symTbl.userFns.map (fun x => x.1) ++ symTbl.runtimeStubs.map (fun x => x.sym))
       let symsDistinct := listDistinctStr (allCodeSyms ++ symTbl.labels.map (fun x => x.1))
       let codeIvs : List (Prod Nat Nat) :=
         x64Mir.fns.map (fun f => (f.codeStartVA.toNat, f.codeEndVA.toNat)) ++
         symTbl.runtimeStubs.map (fun s => (s.codeVA.toNat, s.codeVA.toNat + s.expectedBytes.length))
       let ivsDisjoint := intervalsNonEmptyDisjoint codeIvs
       let rxLo := elfBaseVA + img.codeOff; let rxHi := elfBaseVA + img.textEnd
       let isStubEntryVA (va : Nat) : Bool := (symIdx.findRuntimeStubByVA (BitVec.ofNat 64 va)).isSome
       let isNoReturnEntryVA (va : Nat) : Bool :=
         match symIdx.findRuntimeStubByVA (BitVec.ofNat 64 va) with
         | some s => isNoReturnRuntimeSym s.sym | none => false
       let extraOk := extraStubs.all (fun stub =>
         let bsLen := stub.expectedBytes.length
         stub.sym != "rt_err_val" && stub.sym != "rt_b_xa_try" && bsLen > 0 &&
         checkRxBytesAt img stub.codeVA stub.expectedBytes &&
         checkStubTemplate stub rxLo rxHi none isStubEntryVA symIdx.isCodeEntryVA
           symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA &&
         stub.relocs.all (fun r => checkGroundedReloc img symIdx dataSpec stub r bsLen rwIdx))
       symsDistinct && ivsDisjoint && extraOk) := by
  unfold checkGroundedRuntimeClosure; dsimp only; congr 1
  rw [hStubs, List.all_append]
  have hdef := defaultAliasStubs_all_ok m0 w1Body rwVal symIdx dataSpec rwIdx
  dsimp only [checkStubTemplate] at hdef; rw [hdef, Bool.true_and]
  clear hStubs
  induction extraStubs with
  | nil => rfl
  | cons s ss ih =>
    simp only [List.all_cons, Bool.and_eq_true] at hNoCCV; simp only [List.all_cons]
    have hneq : (s.sym == "rt_call_clo_vec") = false := by
      have h := hNoCCV.1
      cases heq : (s.sym == "rt_call_clo_vec")
      . rfl
      . simp [bne, heq] at h
    simp only [hneq, Bool.false_eq_true, ite_false]; rw [ih hNoCCV.2]; rfl
private theorem checkStaticDataSpec_base (m0 w1Body rwVal : Nat) :
    checkStaticDataSpec (baseImgOf m0 w1Body rwVal) (baseDataSpec .noop) = true := by
  unfold checkStaticDataSpec baseImgOf Elf64Image.rwStartVA Elf64Image.rwMappedEndVA baseDataSpec
  dsimp only; decide +kernel
private theorem checkGroundedAliases_defaultNoop (m0 w1Body rwVal : Nat)
    (symIdx : SymIndex) (symTbl : X64SymTable) (hStubs : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true) (hApp : symTbl.launcherInfo.applyListAlias = .full) (hFmt : symTbl.launcherInfo.formatterAlias = .generic) (hMarsh : symTbl.launcherInfo.marshallingReal = true) (hInit : symTbl.launcherInfo.initProgramVA = symTbl.initProgramVA) (hTgt : symTbl.launcherInfo.initCallTarget = none) :
    checkGroundedAliases (baseImgOf m0 w1Body rwVal) symIdx symTbl (baseDataSpec .noop) =
      (match symIdx.findUserFnByVA 0x4000C0#64 with
       | some _ => true
       | none =>
         match symIdx.findRuntimeStubByVA 0x4000C0#64 with
         | some startStub =>
           startStub.sym == "_start" &&
           startStub.relocs.any (fun r => r.targetSym == "rt_cli_emit_result" || r.targetSym == "rt_apply_list" || r.targetSym == "xa_init_program")
         | none => false) := by
  unfold checkGroundedAliases; dsimp only [baseImgOf, baseDataSpec, freezeAliasSym]
  rw [hStubs, hApp, hFmt, hMarsh, hInit, hTgt]; dsimp only [applyListAliasSym, formatterAliasSym]
  let dummySym : X64SymTable :=
    { userFns := [("xa-cli-main", 0x4000C0#64, 0)], labels := []
    , runtimeStubs := defaultAliasStubs .noop .full .generic true, jumpTables := []
    , staticStrs := [], bmi2FlagVA := 0x4010E0#64, initProgramVA := 0x400160#64, initProgramEndVA := 0x400161#64
    , launcherInfo := { exportsTableVA := 0x401000#64, exports := [], btbl2VA := 0x401030#64, btbl2 := []
                      , initProgramVA := 0x400160#64, formatterAlias := .generic, applyListAlias := .full
                      , marshallingReal := true, initCallTarget := none } }
  have htrue : checkGroundedAliases (baseImgOf 0 0 0) dummySym.buildIndex dummySym (baseDataSpec .noop) = true := by decide +kernel
  unfold checkGroundedAliases at htrue
  dsimp only [dummySym, baseImgOf, baseDataSpec, freezeAliasSym, applyListAliasSym, formatterAliasSym] at htrue
  simp only [beq_self_eq_true, Bool.and_true] at htrue; simp only [beq_self_eq_true, Bool.and_true]
  have hAl := (Bool.and_eq_true _ _).mp htrue; rw [hAl.1, Bool.true_and]; rfl
private theorem listDistinctStr_base13 :
    listDistinctStr (("xa_init_program" :: (("xa-cli-main" :: []) ++ (defaultAliasStubs .noop .full .generic true).map (fun x => x.sym))) ++ ["rt_d_msg_div0", "rt_d_msg_oob"]) = true := by
  decide +kernel
private def fastStage3 (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (extraStubs : List GroundedRuntimeStub) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness) (skipAliases skipDist : Bool) : Bool :=
  let img := baseImgOf m0 w1Body rwVal
  let dataSpec := baseDataSpec .noop
  let rootMap := StrMap.ofList (roots.map (fun x => (x, ())))
  let certRoots : List CertRootSpec :=
    x64Mir.fns.filterMap (fun f =>
      if rootMap.contains f.name || initRoot == some f.name then
        some { name := f.name, codeVA := f.codeStartVA, arity := f.arity, retShape := f.retShape }
      else none)
  match buildLauncherRouteTable symTbl.launcherInfo certRoots initRoot with
  | none => false
  | some rt =>
    let rwIdx := RwConstIndex.ofSpec dataSpec
    match checkGroundedExports img dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty rwIdx with
    | none => false
    | some derivedBtbl2VA =>
      let symIdx := symTbl.buildIndex
      let witsMap := StrMap.ofList (wits.map (fun w => (w.fnName, w)))
      let allCodeSyms := "xa_init_program" :: (symTbl.userFns.map (fun x => x.1) ++ symTbl.runtimeStubs.map (fun x => x.sym))
      let symsDistinct := if skipDist then true else listDistinctStr (allCodeSyms ++ symTbl.labels.map (fun x => x.1))
      let codeIvs : List (Prod Nat Nat) :=
        x64Mir.fns.map (fun f => (f.codeStartVA.toNat, f.codeEndVA.toNat)) ++
        symTbl.runtimeStubs.map (fun s => (s.codeVA.toNat, s.codeVA.toNat + s.expectedBytes.length))
      let ivsDisjoint := intervalsNonEmptyDisjoint codeIvs
      let rxLo := elfBaseVA + img.codeOff; let rxHi := elfBaseVA + img.textEnd
      let isStubEntryVA (va : Nat) : Bool := (symIdx.findRuntimeStubByVA (BitVec.ofNat 64 va)).isSome
      let isNoReturnEntryVA (va : Nat) : Bool :=
        match symIdx.findRuntimeStubByVA (BitVec.ofNat 64 va) with
        | some s => isNoReturnRuntimeSym s.sym | none => false
      let extraOk := extraStubs.all (fun stub =>
        let bsLen := stub.expectedBytes.length
        stub.sym != "rt_err_val" && stub.sym != "rt_b_xa_try" && bsLen > 0 &&
        checkRxBytesAt img stub.codeVA stub.expectedBytes &&
        checkStubTemplate stub rxLo rxHi none isStubEntryVA symIdx.isCodeEntryVA
          symIdx.isVerifiedNoReturnStubTarget isNoReturnEntryVA &&
        stub.relocs.all (fun r => checkGroundedReloc img symIdx dataSpec stub r bsLen rwIdx))
      let aliasesOk :=
        if skipAliases then
          match symIdx.findUserFnByVA 0x4000C0#64 with
          | some _ => true
          | none =>
            match symIdx.findRuntimeStubByVA 0x4000C0#64 with
            | some startStub =>
              startStub.sym == "_start" &&
              startStub.relocs.any (fun r => r.targetSym == "rt_cli_emit_result" || r.targetSym == "rt_apply_list" || r.targetSym == "xa_init_program")
            | none => false
        else checkGroundedAliases img symIdx symTbl dataSpec
      launcherCoverageNonempty rt &&
      (symTbl.launcherInfo.exportsTableVA.toNat >= img.rwStartVA) &&
      (symTbl.launcherInfo.btbl2VA == derivedBtbl2VA) &&
      checkBtbl2Table img dataSpec derivedBtbl2VA symTbl.launcherInfo.btbl2 rwIdx &&
      (symsDistinct && ivsDisjoint && extraOk) &&
      checkRxCompleteCoverage img symTbl x64Mir &&
      aliasesOk &&
      checkUserFnsCertified symTbl x64Mir &&
      checkJumpTablesInRwConst img dataSpec symTbl.jumpTables rwIdx &&
      checkStaticStrsInRwConst img dataSpec symTbl.staticStrs rwIdx &&
      checkInitProgram img symIdx symTbl dataSpec initRoot rwIdx &&
      (x64Mir.initRoot == initRoot) &&
      x64Mir.fns.all (fun fn =>
        match witsMap.find? fn.name with | none => false | some wit => (verifyX64MirFn img symIdx symTbl prof fn wit).isSome)
private theorem checkX64ElfStage3_base_eq (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (extraStubs : List GroundedRuntimeStub) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness) (hStubs : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true ++ extraStubs) (hNoCCV : extraStubs.all (fun s => s.sym != "rt_call_clo_vec") = true) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl (baseDataSpec .noop) initRoot roots prof wits =
    fastStage3 m0 w1Body rwVal x64Mir symTbl extraStubs initRoot roots prof wits false false := by
  unfold checkX64ElfStage3 fastStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some rt =>
    dsimp only
    cases checkGroundedExports (baseImgOf m0 w1Body rwVal) _ symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some derivedBtbl2VA =>
      dsimp only; rw [zeroPad_base, checkStaticDataSpec_base, Bool.and_true, Bool.and_true]
      rw [checkGroundedRuntimeClosure_base_eq m0 w1Body rwVal _ symTbl _ x64Mir _ extraStubs hStubs hNoCCV]; rfl
private theorem checkX64ElfStage3_noStubs_eq (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness) (skipDist : Bool) (hStubs : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true) (hApp : symTbl.launcherInfo.applyListAlias = .full) (hFmt : symTbl.launcherInfo.formatterAlias = .generic) (hMarsh : symTbl.launcherInfo.marshallingReal = true) (hInit : symTbl.launcherInfo.initProgramVA = symTbl.initProgramVA) (hTgt : symTbl.launcherInfo.initCallTarget = none)
    (hDist : skipDist = true -> listDistinctStr (("xa_init_program" :: (symTbl.userFns.map (fun x => x.1) ++ (defaultAliasStubs .noop .full .generic true).map (fun x => x.sym))) ++ symTbl.labels.map (fun x => x.1)) = true) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl (baseDataSpec .noop) initRoot roots prof wits =
    fastStage3 m0 w1Body rwVal x64Mir symTbl [] initRoot roots prof wits true skipDist := by
  have hS : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true ++ [] := by rw [List.append_nil]; exact hStubs
  rw [checkX64ElfStage3_base_eq m0 w1Body rwVal x64Mir symTbl [] initRoot roots prof wits hS rfl]
  unfold fastStage3; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some rt =>
    dsimp only
    cases checkGroundedExports (baseImgOf m0 w1Body rwVal) _ symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some derivedBtbl2VA =>
      dsimp only; rw [checkGroundedAliases_defaultNoop m0 w1Body rwVal _ symTbl hStubs hApp hFmt hMarsh hInit hTgt]
      cases skipDist with | false => rfl | true => rw [hStubs, hDist rfl]; rfl
private theorem runSingleFn_fast_eq (mirItems : List X64MirItem) (elfIns : List X64Inst) (prof : CpuFeatures) (arity maxGc extraMax : Nat)
    (prov : List (Prod Reg64 RegProv)) (extraBlks : List X64BlockSpec) (extraInitGc : List (Prod (BitVec 64) (List Nat))) (extraFns uncertifiedExtraFns : List (Prod String (Prod (BitVec 64) Nat))) (rawHelperBytes : Option (List UInt8)) (stubs : List GroundedRuntimeStub) (jtbls : List JumpTableSpec) (jtbl0 jtbl1 : BitVec 64) (extraLabels : List (Prod String (BitVec 64))) (hNoCCV : stubs.all (fun s => s.sym != "rt_call_clo_vec") = true) :
    runSingleFn mirItems elfIns prof arity maxGc extraMax prov extraBlks extraInitGc
      extraFns uncertifiedExtraFns rawHelperBytes stubs jtbls jtbl0 jtbl1 extraLabels =
    (let bs := encSeq elfIns; let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length); let initBs := encodeInstRaw .ret
     let stubBs := stubs.foldr (fun s acc => s.expectedBytes ++ acc) []
     let (certHelperBs, certExtraFns, certExtraWits) := packHelperRegion extraFns prof
     let helperBs := rawHelperBytes.getD certHelperBs
     let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
                          , arity := arity, retShape := 1, maxGcSlots := maxGc, items := mirItems }
     let mirMod : X64MirMod := { fns := fn :: certExtraFns, initRoot := none }
     let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 (extraFns ++ uncertifiedExtraFns) extraLabels stubs jtbls
                     [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                     [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
     let wit := mkSimpleWit "xa-cli-main" 0x4000C0#64 arity extraMax maxGc prof prov extraBlks extraInitGc
     fastStage3 (putBytes 0 (bs.take 64))
       (putBytes 0 (bs.drop 64) + putBytes 64 helperBs + putBytes 96 initBs + putBytes 128 stubBs)
       (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] jtbl0 jtbl1)
       mirMod symTbl stubs none ["xa-cli-main"] prof (wit :: certExtraWits) false false) := by
  unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_base_eq _ _ _ _ _ stubs _ _ _ _ rfl hNoCCV
private theorem runSingleFn_noStubs_eq (mirItems : List X64MirItem) (elfIns : List X64Inst) (prof : CpuFeatures) (arity maxGc extraMax : Nat)
    (prov : List (Prod Reg64 RegProv)) (extraBlks : List X64BlockSpec) (extraInitGc : List (Prod (BitVec 64) (List Nat))) (extraFns uncertifiedExtraFns : List (Prod String (Prod (BitVec 64) Nat))) (rawHelperBytes : Option (List UInt8)) (jtbls : List JumpTableSpec) (jtbl0 jtbl1 : BitVec 64) (extraLabels : List (Prod String (BitVec 64))) :
    runSingleFn mirItems elfIns prof arity maxGc extraMax prov extraBlks extraInitGc
      extraFns uncertifiedExtraFns rawHelperBytes [] jtbls jtbl0 jtbl1 extraLabels =
    (let bs := encSeq elfIns; let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length); let initBs := encodeInstRaw .ret
     let (certHelperBs, certExtraFns, certExtraWits) := packHelperRegion extraFns prof
     let helperBs := rawHelperBytes.getD certHelperBs
     let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
                          , arity := arity, retShape := 1, maxGcSlots := maxGc, items := mirItems }
     let mirMod : X64MirMod := { fns := fn :: certExtraFns, initRoot := none }
     let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 (extraFns ++ uncertifiedExtraFns) extraLabels [] jtbls
                     [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                     [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
     let wit := mkSimpleWit "xa-cli-main" 0x4000C0#64 arity extraMax maxGc prof prov extraBlks extraInitGc
     fastStage3 (putBytes 0 (bs.take 64))
       (putBytes 0 (bs.drop 64) + putBytes 64 helperBs + putBytes 96 initBs + putBytes 128 [])
       (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] jtbl0 jtbl1)
       mirMod symTbl [] none ["xa-cli-main"] prof (wit :: certExtraWits) true false) := by
  unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ false (List.append_nil _) rfl rfl rfl rfl rfl (by intro h; cases h)
private theorem runSingleFn_plain_eq (mirItems : List X64MirItem) (elfIns : List X64Inst) (prof : CpuFeatures) (arity maxGc extraMax : Nat)
    (prov : List (Prod Reg64 RegProv)) (extraBlks : List X64BlockSpec) (extraInitGc : List (Prod (BitVec 64) (List Nat))) (rawHelperBytes : Option (List UInt8)) (jtbls : List JumpTableSpec) (jtbl0 jtbl1 : BitVec 64) :
    runSingleFn mirItems elfIns prof arity maxGc extraMax prov extraBlks extraInitGc
      [] [] rawHelperBytes [] jtbls jtbl0 jtbl1 [] =
    (let bs := encSeq elfIns; let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length); let initBs := encodeInstRaw .ret
     let helperBs := rawHelperBytes.getD []
     let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
                          , arity := arity, retShape := 1, maxGcSlots := maxGc, items := mirItems }
     let mirMod : X64MirMod := { fns := [fn], initRoot := none }
     let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 [] [] [] jtbls
                     [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                     [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
     let wit := mkSimpleWit "xa-cli-main" 0x4000C0#64 arity extraMax maxGc prof prov extraBlks extraInitGc
     fastStage3 (putBytes 0 (bs.take 64))
       (putBytes 0 (bs.drop 64) + putBytes 64 helperBs + putBytes 96 initBs + putBytes 128 [])
       (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] jtbl0 jtbl1)
       mirMod symTbl [] none ["xa-cli-main"] prof [wit] true true) := by
  unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData, packHelperRegion, List.map, List.foldl]
  exact checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ true (List.append_nil _) rfl rfl rfl rfl rfl
    (fun _ => listDistinctStr_base13)
/-- Short-circuit soundness lemma: if `verifyX64MirFn` rejects `xa-cli-main`, then `runSingleFn = false`
    directly by `Bool.and_false` on `checkX64ElfStage3` (100% sound, zero weakening). -/
private theorem checkX64ElfStage3_false_of_fn_head (m0 w1Body rwVal : Nat) (fn : X64MirFn) (restFns : List X64MirFn) (initRootM : Option String) (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hMir : (match (StrMap.ofList (wits.map (fun w => (w.fnName, w)))).find? fn.name with
             | none => false | some wit => (verifyX64MirFn (baseImgOf m0 w1Body rwVal) symTbl.buildIndex symTbl prof fn wit).isSome) = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) { fns := fn :: restFns, initRoot := initRootM } symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some rt =>
    dsimp only
    cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some _ =>
      dsimp only; rw [List.all_cons]
      cases hf : (StrMap.ofList (wits.map (fun w => (w.fnName, w)))).find? fn.name with
      | none => simp only [Bool.false_and, Bool.and_false]
      | some wit => simp only [hf] at hMir; dsimp only; rw [hMir]; simp only [Bool.false_and, Bool.and_false]
private theorem checkX64ElfStage3_false_of_init (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness) (hInit : checkInitProgram (baseImgOf m0 w1Body rwVal) symTbl.buildIndex symTbl dataSpec initRoot (RwConstIndex.ofSpec dataSpec) = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some rt => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some _ => dsimp only; rw [hInit]; simp only [Bool.false_and, Bool.and_false]
private theorem checkX64ElfStage3_false_of_launcher (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBad : (match buildLauncherRouteTable symTbl.launcherInfo
      (x64Mir.fns.filterMap (fun f => if (StrMap.ofList (roots.map (fun x => (x, ())))).contains f.name || initRoot == some f.name then
        some { name := f.name, codeVA := f.codeStartVA, arity := f.arity, retShape := f.retShape } else none)) initRoot with
      | none => true | some rt => !launcherCoverageNonempty rt) = true) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases hrt : buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some rt =>
    simp only [hrt, Bool.not_eq_true'] at hBad; dsimp only
    cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl | some _ => dsimp only; rw [hBad]; simp only [Bool.false_and]
private theorem checkX64ElfStage3_false_of_exports_none (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hExp : checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA
      symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty (RwConstIndex.ofSpec dataSpec) = none) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some _ => dsimp only; rw [hExp]
private theorem checkX64ElfStage3_false_of_btbl2 (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness) (dVA : BitVec 64)
    (hExp : checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA
      symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty (RwConstIndex.ofSpec dataSpec) = some dVA)
    (hBad : (symTbl.launcherInfo.btbl2VA == dVA && checkBtbl2Table (baseImgOf m0 w1Body rwVal) dataSpec dVA symTbl.launcherInfo.btbl2 (RwConstIndex.ofSpec dataSpec)) = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some _ =>
    dsimp only; rw [hExp]; dsimp only
    rcases Bool.and_eq_false_iff.mp hBad with h1 | h2
    . rw [h1]; simp only [Bool.false_and, Bool.and_false]
    . rw [h2]; simp only [Bool.false_and, Bool.and_false]
private theorem checkX64ElfStage3_false_of_userFns (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBad : checkUserFnsCertified symTbl x64Mir = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some _ => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl | some _ => dsimp only; rw [hBad]; simp only [Bool.false_and, Bool.and_false]
private theorem checkX64ElfStage3_false_of_rxCov (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBad : checkRxCompleteCoverage (baseImgOf m0 w1Body rwVal) symTbl x64Mir = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) x64Mir symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some _ => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl | some _ => dsimp only; rw [hBad]; simp only [Bool.false_and, Bool.and_false]
private theorem checkX64ElfStage3_false_of_fn2 (m0 w1Body rwVal : Nat) (f0 f1 : X64MirFn) (restFns : List X64MirFn) (initRootM : Option String) (symTbl : X64SymTable) (dataSpec : X64StaticDataSpec) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hMir : (match (StrMap.ofList (wits.map (fun w => (w.fnName, w)))).find? f1.name with
             | none => false | some wit => (verifyX64MirFn (baseImgOf m0 w1Body rwVal) symTbl.buildIndex symTbl prof f1 wit).isSome) = false) :
    checkX64ElfStage3 (baseElfOf m0 w1Body rwVal) { fns := f0 :: f1 :: restFns, initRoot := initRootM } symTbl dataSpec initRoot roots prof wits = false := by
  unfold checkX64ElfStage3; rw [parseElf_base]; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with
  | none => rfl
  | some _ =>
    dsimp only
    cases checkGroundedExports (baseImgOf m0 w1Body rwVal) dataSpec symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some _ =>
      dsimp only; rw [List.all_cons, List.all_cons]
      cases hf : (StrMap.ofList (wits.map (fun w => (w.fnName, w)))).find? f1.name with
      | none => simp only [Bool.false_and, Bool.and_false]
      | some wit => simp only [hf] at hMir; dsimp only; rw [hMir]; simp only [Bool.false_and, Bool.and_false]
private theorem fastStage3_false_of_extra_sym_banned (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (badStub : GroundedRuntimeStub) (restStubs : List GroundedRuntimeStub) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBan : (badStub.sym != "rt_err_val" && badStub.sym != "rt_b_xa_try") = false) :
    fastStage3 m0 w1Body rwVal x64Mir symTbl (badStub :: restStubs) initRoot roots prof wits false false = false := by
  unfold fastStage3; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some _ => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) (baseDataSpec .noop) symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl | some _ => dsimp only [List.all_cons]; rw [hBan]; simp only [Bool.and_false, Bool.false_and]
private theorem fastStage3_false_of_extra2_bad (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (s0 badStub : GroundedRuntimeStub) (restStubs : List GroundedRuntimeStub) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBad : checkStubTemplate badStub (elfBaseVA + 192) (elfBaseVA + 640) none
              (fun va => (symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va)).isSome)
              symTbl.buildIndex.isCodeEntryVA symTbl.buildIndex.isVerifiedNoReturnStubTarget
              (fun va => match symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va) with
                         | some s => isNoReturnRuntimeSym s.sym | none => false) = false) :
    fastStage3 m0 w1Body rwVal x64Mir symTbl (s0 :: badStub :: restStubs) initRoot roots prof wits false false = false := by
  unfold fastStage3; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some _ => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) (baseDataSpec .noop) symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl | some _ => dsimp only [List.all_cons, baseImgOf]; rw [hBad]; simp only [Bool.and_false, Bool.false_and]
private theorem fastStage3_false_of_extra_head (m0 w1Body rwVal : Nat) (x64Mir : X64MirMod)
    (symTbl : X64SymTable) (badStub : GroundedRuntimeStub) (restStubs : List GroundedRuntimeStub) (initRoot : Option String) (roots : List String) (prof : CpuFeatures) (wits : List X64FnWitness)
    (hBad : checkStubTemplate badStub (elfBaseVA + 192) (elfBaseVA + 640) none
              (fun va => (symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va)).isSome)
              symTbl.buildIndex.isCodeEntryVA symTbl.buildIndex.isVerifiedNoReturnStubTarget
              (fun va => match symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va) with
                         | some s => isNoReturnRuntimeSym s.sym | none => false) = false) :
    fastStage3 m0 w1Body rwVal x64Mir symTbl (badStub :: restStubs) initRoot roots prof wits false false = false := by
  unfold fastStage3; dsimp only
  cases buildLauncherRouteTable symTbl.launcherInfo _ initRoot with | none => rfl | some rt => dsimp only; cases checkGroundedExports (baseImgOf m0 w1Body rwVal) (baseDataSpec .noop) symTbl.launcherInfo.exportsTableVA symTbl.launcherInfo.exports symTbl.launcherInfo.btbl2.isEmpty _ with
    | none => rfl
    | some _ => dsimp only [List.all_cons, baseImgOf]; rw [hBad]; simp only [Bool.and_false, Bool.false_and]
private theorem runSingleFn_false_of_mir_false (mirItems : List X64MirItem) (elfIns : List X64Inst) (prof : CpuFeatures) (arity maxGc extraMax : Nat)
    (prov : List (Prod Reg64 RegProv)) (extraBlks : List X64BlockSpec) (extraInitGc : List (Prod (BitVec 64) (List Nat))) (extraFns uncertifiedExtraFns : List (Prod String (Prod (BitVec 64) Nat))) (rawHelperBytes : Option (List UInt8)) (stubs : List GroundedRuntimeStub) (jtbls : List JumpTableSpec) (jtbl0 jtbl1 : BitVec 64) (extraLabels : List (Prod String (BitVec 64)))
    (hMir : let bs := encSeq elfIns; let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length); let initBs := encodeInstRaw .ret
            let stubBs := stubs.foldr (fun s acc => s.expectedBytes ++ acc) []
            let (certHelperBs, _, certExtraWits) := packHelperRegion extraFns prof
            let helperBs := rawHelperBytes.getD certHelperBs
            let img := baseImgOf (putBytes 0 (bs.take 64))
              (putBytes 0 (bs.drop 64) + putBytes 64 helperBs + putBytes 96 initBs + putBytes 128 stubBs)
              (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] jtbl0 jtbl1)
            let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
                                 , arity := arity, retShape := 1, maxGcSlots := maxGc, items := mirItems }
            let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 (extraFns ++ uncertifiedExtraFns) extraLabels stubs jtbls
                            [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                            [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
            let wit := mkSimpleWit "xa-cli-main" 0x4000C0#64 arity extraMax maxGc prof prov extraBlks extraInitGc
            let witsMap := StrMap.ofList ((wit :: certExtraWits).map (fun w => (w.fnName, w)))
            (match witsMap.find? "xa-cli-main" with | none => false | some w => (verifyX64MirFn img symTbl.buildIndex symTbl prof fn w).isSome) = false) :
    runSingleFn mirItems elfIns prof arity maxGc extraMax prov extraBlks extraInitGc
      extraFns uncertifiedExtraFns rawHelperBytes stubs jtbls jtbl0 jtbl1 extraLabels = false := by
  unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_false_of_fn_head _ _ _ _ _ _ _ _ _ _ _ _ hMir
private theorem runSingleFn_false_of_bad_stub (mirItems : List X64MirItem) (elfIns : List X64Inst) (prof : CpuFeatures) (arity maxGc extraMax : Nat)
    (prov : List (Prod Reg64 RegProv)) (extraBlks : List X64BlockSpec) (extraInitGc : List (Prod (BitVec 64) (List Nat))) (extraFns uncertifiedExtraFns : List (Prod String (Prod (BitVec 64) Nat))) (rawHelperBytes : Option (List UInt8))
    (badStub : GroundedRuntimeStub) (restStubs : List GroundedRuntimeStub) (jtbls : List JumpTableSpec) (jtbl0 jtbl1 : BitVec 64) (extraLabels : List (Prod String (BitVec 64))) (hNoCCV : (badStub :: restStubs).all (fun s => s.sym != "rt_call_clo_vec") = true)
    (hBad : let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 arity cliMainTok 0 (extraFns ++ uncertifiedExtraFns) extraLabels (badStub :: restStubs) jtbls
                            [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
                            [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
            checkStubTemplate badStub (elfBaseVA + 192) (elfBaseVA + 640) none
              (fun va => (symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va)).isSome)
              symTbl.buildIndex.isCodeEntryVA symTbl.buildIndex.isVerifiedNoReturnStubTarget
              (fun va => match symTbl.buildIndex.findRuntimeStubByVA (BitVec.ofNat 64 va) with
                         | some s => isNoReturnRuntimeSym s.sym | none => false) = false) :
    runSingleFn mirItems elfIns prof arity maxGc extraMax prov extraBlks extraInitGc
      extraFns uncertifiedExtraFns rawHelperBytes (badStub :: restStubs) jtbls jtbl0 jtbl1 extraLabels = false := by
  rw [runSingleFn_fast_eq (hNoCCV := hNoCCV)]
  exact fastStage3_false_of_extra_head _ _ _ _ _ _ _ _ _ _ _ hBad

/-! ### 2. `XM1`..`XM10`: Instruction Opcode, REX, ModR/M, SIB, Prefix, Branch & Call Tamper Mutants -/

-- XM1: `.text` opcode flip (`add` -> `sub`)
private def xm1Mir : List X64MirItem := [.inst (.aluRR64 .add Reg64.rax Reg64.rdi), .inst .ret]
theorem xm1_pos : runSingleFn xm1Mir [.aluRR64 .add Reg64.rax Reg64.rdi, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm1_neg : runSingleFn xm1Mir [.aluRR64 .sub Reg64.rax Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM2: `.text` shift opcode flip (`sar` -> `shr`)
private def xm2Mir : List X64MirItem := [.inst (.shiftRI64_1 .sar Reg64.rax), .inst .ret]
theorem xm2_pos : runSingleFn xm2Mir [.shiftRI64_1 .sar Reg64.rax, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm2_neg : runSingleFn xm2Mir [.shiftRI64_1 .shr Reg64.rax, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM3: `jcc` condition nibble flip (`jle` -> `jl`)
private def xm3Mir : List X64MirItem :=
  [.inst (.aluRR64 .cmp Reg64.rax Reg64.rdi), .inst (.jccRel8 CondCode.ccLE 0#8), .inst .ret]
private def xm3Blk2 : X64BlockSpec :=
  { pc := 0x4000C5#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
  , entryBmi2 := false, entryJtblBound := none, entryProv := [] }
theorem xm3_pos : runSingleFn xm3Mir [.aluRR64 .cmp Reg64.rax Reg64.rdi, .jccRel8 CondCode.ccLE 0#8, .ret]
    (extraBlks := [xm3Blk2]) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm3_neg : runSingleFn xm3Mir [.aluRR64 .cmp Reg64.rax Reg64.rdi, .jccRel8 CondCode.ccL 0#8, .ret]
    (extraBlks := [xm3Blk2]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM4: `REX.W` bit flip (`0x48` -> `0x40`, 64-bit `movRR64` -> 32-bit `movRR32`)
private def xm4Mir : List X64MirItem := [.inst (.movRR64 Reg64.rax Reg64.rdi), .inst .ret]
theorem xm4_pos : runSingleFn xm4Mir [.movRR64 Reg64.rax Reg64.rdi, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm4_neg : runSingleFn xm4Mir [.movRR32 Reg64.rax Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM5: `REX.R` bit flip (`rax` <-> `r8`)
theorem xm5_pos : runSingleFn xm4Mir [.movRR64 Reg64.rax Reg64.rdi, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm5_neg : runSingleFn xm4Mir [.movRR64 Reg64.r8  Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM6: ModR/M displacement off-by-8 tamper on stack slot load
private def xm6Mir : List X64MirItem :=
  [.inst (.movRM64 Reg64.rax ⟨Reg64.rsp, BitVec.ofInt 32 (-8)⟩), .inst .ret]
theorem xm6_pos : runSingleFn xm6Mir [.movRM64 Reg64.rax { base := Reg64.rsp, disp := BitVec.ofInt 32 (-8) }, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm6_neg : runSingleFn xm6Mir [.movRM64 Reg64.rax { base := Reg64.rsp, disp := BitVec.ofInt 32 (-16) }, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM7: SIB scale tamper (`scale = 2` -> `scale = 3`) on indexed load
private def xm7Mir : List X64MirItem :=
  [.inst (.movSIBLoad64 Reg64.rax ⟨Reg64.rdi, Reg64.rsi, 2#2, 0#32⟩), .inst .ret]
theorem xm7_pos : runSingleFn xm7Mir [.movSIBLoad64 Reg64.rax { base := Reg64.rdi, idx := Reg64.rsi, sc := 2#2, disp := 0#32 }, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm7_neg : runSingleFn xm7Mir [.movSIBLoad64 Reg64.rax { base := Reg64.rdi, idx := Reg64.rsi, sc := 3#2, disp := 0#32 }, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM8: Overlong `> 15`-byte redundant prefix sequence rejected by `X64Decode`
theorem xm8_pos : decodeBytes (encodeInstRaw (.nop (Fin.mk 9 (by decide)))) = some (.nop (Fin.mk 9 (by decide)), 10) := by decide +kernel
theorem xm8_neg : decodeBytes [0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x66,0x90] = none := by decide +kernel

-- XM9a: Short branch `rel8` target off-by-1 byte tamper
private def xm9aMir : List X64MirItem := [.inst (.jmpRel8 0#8), .inst .ret]
private def xm9aBlk2 : X64BlockSpec := mkEntryBlk 0x4000C2#64
theorem xm9a_pos : runSingleFn xm9aMir [.jmpRel8 0#8, .ret] (extraBlks := [xm9aBlk2]) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm9a_neg : runSingleFn xm9aMir [.jmpRel8 1#8, .ret] (extraBlks := [xm9aBlk2]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM9b: Near branch `rel32` target off-by-1 byte tamper
private def xm9bMir : List X64MirItem := [.inst (.jmpRel32 0#32), .inst .ret]
private def xm9bBlk2 : X64BlockSpec := mkEntryBlk 0x4000C5#64
theorem xm9b_pos : runSingleFn xm9bMir [.jmpRel32 0#32, .ret] (extraBlks := [xm9bBlk2]) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm9b_neg : runSingleFn xm9bMir [.jmpRel32 1#32, .ret] (extraBlks := [xm9bBlk2]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM10: Cross-function `call` target VA substitution
private def xm10Mir : List X64MirItem := [ .inst (.pushReg Reg64.rbp), .inst (.movRR64 Reg64.rbp Reg64.rsp)
  , .inst (.pushImm8 0#8), .inst (.aluRI64_i8 .sub Reg64.rsp 8#8), .inst (.callRel32 0x71#32) (some "fn_a")
  , .inst .leave, .inst .ret ]
private def xm10PosIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .callRel32 0x71#32, .leave, .ret ]
private def xm10NegIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .callRel32 0x79#32, .leave, .ret ]
private def xm10Fns : List (String × BitVec 64 × Nat) := [("fn_a", 0x400140#64, 0), ("fn_b", 0x400148#64, 0)]
theorem xm10_pos : runSingleFn xm10Mir xm10PosIns (extraFns := xm10Fns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm10_neg : runSingleFn xm10Mir xm10NegIns (extraFns := xm10Fns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

/-! ### 3. `XM11a`..`XM15b`: Streaming Fusion & Flag-Definedness Mutants -/

-- XM11a: Illegal `leave` where MIR has `mov rsp, rbp` without adjacent `pop rbp`
private def xm11PosMir : List X64MirItem := [ .inst (.pushReg Reg64.rbp), .inst (.movRR64 Reg64.rbp Reg64.rsp)
  , .inst (.movRR64 Reg64.rsp Reg64.rbp), .inst (.popReg Reg64.rbp), .inst .ret ]
private def xm11aNegMir : List X64MirItem :=
  [ .inst (.pushReg Reg64.rbp), .inst (.movRR64 Reg64.rbp Reg64.rsp), .inst (.movRR64 Reg64.rsp Reg64.rbp), .inst .ret ]
private def xm11Elf : List X64Inst := [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .leave, .ret]
theorem xm11a_pos : runSingleFn xm11PosMir  xm11Elf = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm11a_neg : runSingleFn xm11aNegMir xm11Elf = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM11b: Illegal `leave` with branch-targeted interior `.label` between `mov rsp, rbp` and `pop rbp`
private def xm11bNegMir : List X64MirItem := [ .inst (.pushReg Reg64.rbp), .inst (.movRR64 Reg64.rbp Reg64.rsp)
  , .inst (.movRR64 Reg64.rsp Reg64.rbp), .label "L_interior", .inst (.popReg Reg64.rbp), .inst .ret ]
theorem xm11b_pos : runSingleFn xm11PosMir  xm11Elf = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm11b_neg : runSingleFn xm11bNegMir xm11Elf = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM12a: Illegal `and32-ri` fusion on negative immediate (`-1`)
theorem xm12a_pos : runSingleFn [.inst (.aluRI64_i8 .and_ Reg64.rax 7#8), .inst .ret]
    [.andRI32_i8 Reg64.rax 7#8, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm12a_neg : runSingleFn [.inst (.aluRI64_i8 .and_ Reg64.rax (BitVec.ofInt 8 (-1))), .inst .ret]
    [.andRI32_i8 Reg64.rax (BitVec.ofInt 8 (-1)), .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM12b: Illegal `and32-ri` fusion on `imm = 2^31` (`0x80000000`)
theorem xm12b_pos : runSingleFn [.inst (.aluRI64_i32 .and_ Reg64.rax 0x123456#32), .inst .ret]
    [.andRI32_i32 Reg64.rax 0x123456#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm12b_neg : runSingleFn [.inst (.aluRI64_i32 .and_ Reg64.rax 0x80000000#32), .inst .ret]
    [.andRI32_i32 Reg64.rax 0x80000000#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM13: Illegal `lea-tag` fusion when `RFlags` is read by a following `jcc`
private def xm13PosMir : List X64MirItem :=
  [.inst (.leaRip Reg64.rax 0x10#32), .inst (.aluRI64_i8 .add Reg64.rax 2#8), .inst .ret]
private def xm13NegMir : List X64MirItem := [ .inst (.leaRip Reg64.rax 0x10#32), .inst (.aluRI64_i8 .add Reg64.rax 2#8)
  , .inst (.jccRel8 CondCode.ccE 0#8), .inst .ret ]
theorem xm13_pos : runSingleFn xm13PosMir [.leaRip Reg64.rax 0x12#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm13_neg : runSingleFn xm13NegMir [.leaRip Reg64.rax 0x12#32, .jccRel8 CondCode.ccE 0#8, .ret]
    (extraBlks := [mkEntryBlk 0x4000C9#64]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM14a: Illegal `rip-cmp` fusion when `r11` is live afterward
private def xm14aPosMir : List X64MirItem :=
  [.inst (.movRipLoad Reg64.r11 0x10#32), .inst (.aluRR64 .cmp Reg64.rax Reg64.r11), .inst .ret]
private def xm14aNegMir : List X64MirItem := [ .inst (.movRipLoad Reg64.r11 0x10#32),
  .inst (.aluRR64 .cmp Reg64.rax Reg64.r11), .inst (.movRR64 Reg64.rax Reg64.r11), .inst .ret ]
theorem xm14a_pos : runSingleFn xm14aPosMir [.cmpRipRM Reg64.rax 0x10#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm14a_neg : runSingleFn xm14aNegMir [.cmpRipRM Reg64.rax 0x10#32, .movRR64 Reg64.rax Reg64.r11, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM14b: Illegal `stk-guard` fusion at live offset `504#32` (`0x1f8`, H8) when `r11` is live on fallthrough
private def xm14bPosMir : List X64MirItem :=
  [.inst (.gsLoad64 Reg64.r11 504#32), .inst (.aluRR64 .cmp Reg64.rsp Reg64.r11), .inst .ret]
private def xm14bNegMir : List X64MirItem := [ .inst (.gsLoad64 Reg64.r11 504#32),
  .inst (.aluRR64 .cmp Reg64.rsp Reg64.r11), .inst (.movRR64 Reg64.rax Reg64.r11), .inst .ret ]
theorem xm14b_pos : runSingleFn xm14bPosMir [.gsCmpStk 504#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm14b_neg : runSingleFn xm14bNegMir [.gsCmpStk 504#32, .movRR64 Reg64.rax Reg64.r11, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM14c: Illegal `rip-cmp` fusion matching `cmp r11, r11`
private def xm14cNegMir : List X64MirItem :=
  [.inst (.movRipLoad Reg64.r11 0x10#32), .inst (.aluRR64 .cmp Reg64.r11 Reg64.r11), .inst .ret]
theorem xm14c_pos : runSingleFn xm14aPosMir [.cmpRipRM Reg64.rax 0x10#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm14c_neg : runSingleFn xm14cNegMir [.cmpRipRM Reg64.r11 0x10#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM14d: Illegal `rip-cmp` fusion where neither operand of `cmp a, b` is `r11`
private def xm14dNegMir : List X64MirItem :=
  [.inst (.movRipLoad Reg64.r11 0x10#32), .inst (.aluRR64 .cmp Reg64.rax Reg64.rdi), .inst .ret]
theorem xm14d_pos : runSingleFn xm14aPosMir [.cmpRipRM Reg64.rax 0x10#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm14d_neg : runSingleFn xm14dNegMir [.cmpRipRM Reg64.rax 0x10#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM15a: `jcc` reading undefined `ZF` after `imul` (proved `.ub` in `X64Sem` AND rejected by `X64Bridge`)
private def xm15aPosMir : List X64MirItem :=
  [.inst (.imulRR64 Reg64.rax Reg64.rdi), .inst (.jccRel8 CondCode.ccO 0#8), .inst .ret]
private def xm15aNegMir : List X64MirItem :=
  [.inst (.imulRR64 Reg64.rax Reg64.rdi), .inst (.jccRel8 CondCode.ccE 0#8), .inst .ret]
private def xm15aBlk2 : X64BlockSpec :=
  { pc := 0x4000C6#64, entryFrame := FrameState.entry 0
  , entryFlagDef := { cf := true, pf := false, af := false, zf := false, sf := false, of := true }
  , entryBmi2 := false, entryJtblBound := none, entryProv := [] }
theorem xm15a_pos : runSingleFn xm15aPosMir [.imulRR64 Reg64.rax Reg64.rdi, .jccRel8 CondCode.ccO 0#8, .ret]
    (extraBlks := [xm15aBlk2]) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm15a_neg : runSingleFn xm15aNegMir [.imulRR64 Reg64.rax Reg64.rdi, .jccRel8 CondCode.ccE 0#8, .ret]
    (extraBlks := [xm15aBlk2]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm15a_sem_ub (hw : CpuFeatures) (st : X64State)
    (hDefA : (st.regs Reg64.rax).isDefined = true) (hDefD : (st.regs Reg64.rdi).isDefined = true) :
    stepSeq hw st [(.imulRR64 Reg64.rax Reg64.rdi, 4), (.jccRel8 CondCode.ccE 0#8, 2)] = .ub := by
  simp [stepSeq, stepX64, X64Flags.condHolds, X64Flags.allUndef, CondCode.ccE, hDefA, hDefD]; rfl

-- XM15b: `jcc` reading undefined `OF` after `shl r, 2` (proved `.ub` in `X64Sem` AND rejected by `X64Bridge`)
private def xm15bPosMir : List X64MirItem :=
  [.inst (.shiftRI64_imm .shl Reg64.rax 2#8), .inst (.jccRel8 CondCode.ccE 0#8), .inst .ret]
private def xm15bNegMir : List X64MirItem :=
  [.inst (.shiftRI64_imm .shl Reg64.rax 2#8), .inst (.jccRel8 CondCode.ccO 0#8), .inst .ret]
private def xm15bBlk2 : X64BlockSpec :=
  { pc := 0x4000C6#64, entryFrame := FrameState.entry 0
  , entryFlagDef := { cf := true, pf := true, af := false, zf := true, sf := true, of := false }
  , entryBmi2 := false, entryJtblBound := none, entryProv := [] }
theorem xm15b_pos : runSingleFn xm15bPosMir [.shiftRI64_imm .shl Reg64.rax 2#8, .jccRel8 CondCode.ccE 0#8, .ret]
    (extraBlks := [xm15bBlk2]) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm15b_neg : runSingleFn xm15bNegMir [.shiftRI64_imm .shl Reg64.rax 2#8, .jccRel8 CondCode.ccO 0#8, .ret]
    (extraBlks := [xm15bBlk2]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm15b_sem_ub (hw : CpuFeatures) (st : X64State) (hDefA : (st.regs Reg64.rax).isDefined = true) :
    stepSeq hw st [(.shiftRI64_imm .shl Reg64.rax 2#8, 4), (.jccRel8 CondCode.ccO 0#8, 2)] = .ub := by
  simp [stepSeq, stepX64, execShift64, X64Flags.condHolds, CondCode.ccO, hDefA]

/-! ### 4. `XM16a`..`XM22b`: ELF64 PHDR, Padding, `rwConst` Data, `BTBL2`, `PT_NOTE`, Narrowing & Relocation Mutants -/

private def runRawElfCheck (elfBT : ByteTree) (symTbl : X64SymTable)
    (fnVA : BitVec 64 := 0x4000C0#64) (fnName : String := "xa-cli-main")
    (roots : List String := ["xa-cli-main"]) (initRoot : Option String := none)
    (arity : Nat := 0) (dataSpec : X64StaticDataSpec := baseDataSpec) : Bool :=
  let fn : X64MirFn :=
    { name := fnName, codeStartVA := fnVA, codeEndVA := fnVA + 1#64
    , arity := arity, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
  let mirMod : X64MirMod := { fns := [fn], initRoot := initRoot }; let wit := mkSimpleWit fnName fnVA arity
  checkX64ElfStage3 elfBT mirMod symTbl dataSpec initRoot roots CpuFeatures.baseline [wit]
private def baseRetSymTbl : X64SymTable := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
private def baseRetElf (rxFlags rwFlags : BitVec 32 := 5#32) (rwF : BitVec 32 := 6#32)
    (dirtyPad : Option UInt8 := none) (rwTree : ByteTree := mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64) : ByteTree :=
  let _ := rwFlags; mkElfBT (mkHdrAndRx2 rxFlags rwF [0xC3] [] [0xC3] []) (zeroMid3584 dirtyPad) rwTree

private theorem runRawElfCheck_base_eq (rwFlags : BitVec 32) (rwVal : Nat) (symTbl : X64SymTable)
    (fnVA : BitVec 64) (fnName : String) (roots : List String) (initRoot : Option String) (arity : Nat) (skipDist : Bool)
    (hStubs : symTbl.runtimeStubs = defaultAliasStubs .noop .full .generic true)
    (hApp : symTbl.launcherInfo.applyListAlias = .full)
    (hFmt : symTbl.launcherInfo.formatterAlias = .generic)
    (hMarsh : symTbl.launcherInfo.marshallingReal = true)
    (hInit : symTbl.launcherInfo.initProgramVA = symTbl.initProgramVA)
    (hTgt : symTbl.launcherInfo.initCallTarget = none)
    (hDist : skipDist = true -> listDistinctStr (("xa_init_program" :: (symTbl.userFns.map (fun x => x.1) ++ (defaultAliasStubs .noop .full .generic true).map (fun s => s.sym))) ++ symTbl.labels.map (fun x => x.1)) = true) :
    runRawElfCheck (baseRetElf 5#32 rwFlags 6#32 none (.leaf 256 rwVal)) symTbl fnVA fnName roots initRoot arity (baseDataSpec .noop) =
    (let fn : X64MirFn := { name := fnName, codeStartVA := fnVA, codeEndVA := fnVA + 1#64
                          , arity := arity, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
     fastStage3 (putBytes 0 ([0xC3].take 64))
       (putBytes 0 ([0xC3].drop 64) + putBytes 64 [] + putBytes 96 [0xC3] + putBytes 128 []) rwVal
       { fns := [fn], initRoot := initRoot } symTbl [] initRoot roots CpuFeatures.baseline
       [mkSimpleWit fnName fnVA arity] true skipDist) := by
  unfold runRawElfCheck baseRetElf; dsimp only [mkHdrAndRx2]
  exact checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ skipDist hStubs hApp hFmt hMarsh hInit hTgt hDist

-- XM16a: ELF64 W+X PHDR #0 (`.text`) tamper (`PF_R|PF_W|PF_X = 7`)
theorem xm16a_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm16a_neg : runRawElfCheck (baseRetElf 7#32 6#32 6#32) baseRetSymTbl = false := by decide +kernel

-- XM16b: ELF64 W+X PHDR #1 (`.data`) tamper (`PF_R|PF_W|PF_X = 7`)
theorem xm16b_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm16b_neg : runRawElfCheck (baseRetElf 5#32 7#32 7#32) baseRetSymTbl = false := by decide +kernel

-- XM17: Non-zero inter-segment padding byte between RX and RW `PT_LOAD`
theorem xm17_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm17_neg : runRawElfCheck (baseRetElf 5#32 6#32 6#32 (some 0xFF)) baseRetSymTbl = false := by decide +kernel

-- XM18a: RW `.data` 1-byte tamper inside `xstr_*` payload (`"hi"` -> `"h!"`)
theorem xm18a_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69])) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm18a_neg : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x21])) baseRetSymTbl = false := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel

-- XM18b: RW `.data` `xstr_*` length word tamper (`2` -> `3`)
theorem xm18b_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69])) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm18b_neg : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 3#64 [0x68, 0x69])) baseRetSymTbl = false := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel

-- XM18c: RW `.data` `xjtbl_*` jump-table case-0 entry pointed to case-1 block VA
private def xm18cSymTbl : X64SymTable := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] []
    [{ tblLabel := "xjtbl_0", tblVA := 0x401090#64, targets := [0x4000C0#64, 0x4000C1#64] }]
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
theorem xm18c_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C1#64)) xm18cSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm18c_neg : runRawElfCheck (baseRetElf 5#32 6#32 6#32 none
    (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] 0x4000C1#64 0x4000C1#64)) xm18cSymTbl = false := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel

-- XM18d: Valid `BTBL2` sentinel followed by mutated real `BTBL2` bytes in ELF image (`namePtr = 0xDEAD0000`, H1)
private def xm18dBadElf : ByteTree :=
  baseRetElf 5#32 6#32 6#32 none (mkRwData cliMainTok 0 0x4000C0#64 0xDEAD0000#64 0x4000C0#64)
private def xm18dBadSymTbl : X64SymTable := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0xDEAD0000#64, fnStart := 0x4000C0#64 }]
theorem xm18d_pos : runRawElfCheck (baseRetElf 5#32 6#32 6#32) baseRetSymTbl = true := by dsimp only [mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel
theorem xm18d_neg : runRawElfCheck xm18dBadElf xm18dBadSymTbl = false := by dsimp only [xm18dBadElf, mkRwData]; rw [runRawElfCheck_base_eq (skipDist := true) (hStubs := rfl) (hApp := rfl) (hFmt := rfl) (hMarsh := rfl) (hInit := rfl) (hTgt := rfl) (hDist := fun _ => by exact listDistinctStr_base13)]; decide +kernel

-- XM19a & XM19b: 3-PHDR `PT_NOTE` `p_flags` tamper (`4 -> 7`) & `p_type` tamper (`4 -> 1`)
private def elf3Phdr (nType nFlags : BitVec 32) : ByteTree := mkElfBT (mkHdrAndRx3 nType nFlags [0xC3] [0xC3])
  (zeroMid3584) (mkRwData cliMainTok 0 0x400120#64 0x401060#64 0x400120#64)
private def symTbl3Phdr : X64SymTable := mkSymTbl "xa-cli-main" 0x400120#64 0 cliMainTok 0 [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x400120#64 }] 0x400180#64 0x400181#64
theorem xm19a_pos : runRawElfCheck (elf3Phdr 4#32 4#32) symTbl3Phdr 0x400120#64 = true := by decide +kernel
theorem xm19a_neg : runRawElfCheck (elf3Phdr 4#32 7#32) symTbl3Phdr 0x400120#64 = false := by decide +kernel
theorem xm19b_pos : runRawElfCheck (elf3Phdr 4#32 4#32) symTbl3Phdr 0x400120#64 = true := by decide +kernel
theorem xm19b_neg : runRawElfCheck (elf3Phdr 1#32 4#32) symTbl3Phdr 0x400120#64 = false := by decide +kernel

-- XM20: Un-REXed 8-bit register code `4..7` (`AH..BH`) rejected by `X64Decode`
theorem xm20_pos : decodeBytes [0x40, 0xF6, 0xC4, 0x07] = some (.testRI8 Reg64.rsp 7#8, 4) := by decide +kernel
theorem xm20_neg : decodeBytes [0xF6, 0xC4, 0x07] = none := by decide +kernel

-- XM21: Illegal `test8` narrowing on `imm8 = 0x80` (`SF` bit-7 mismatch)
theorem xm21_pos : runSingleFn [.inst (.testRI32 Reg64.rax 0x7F#32), .inst .ret]
    [.testRI8 Reg64.rax 0x7F#8, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm21_neg : runSingleFn [.inst (.testRI32 Reg64.rax 0x80#32), .inst .ret]
    [.testRI8 Reg64.rax 0x80#8, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM22a: `call rt_x64_wr_slow` target VA pointed to `rt_alloc_slow` entry rejected by template grounding
private def xm22aMir : List X64MirItem := [ .inst (.pushReg Reg64.rbp), .inst (.movRR64 Reg64.rbp Reg64.rsp)
  , .inst (.pushImm8 0#8), .inst (.aluRI64_i8 .sub Reg64.rsp 8#8), .inst (.callRel32 0xB1#32) (some "rt_x64_wr_slow")
  , .inst .leave, .inst .ret ]
private def xm22aStubs : List GroundedRuntimeStub :=
  [ { sym := "rt_x64_wr_slow", codeVA := 0x400180#64, expectedBytes := leafStub3 }
  , mkFramedStub8Lit 0x400183#64 0x26 0x00 0x00 0x00 "rt_alloc_slow" "rt_freeze_noop" ]
theorem xm22a_pos : runSingleFn xm22aMir [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .callRel32 0xB1#32, .leave, .ret] (stubs := xm22aStubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm22a_neg : runSingleFn xm22aMir [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .callRel32 0xB4#32, .leave, .ret] (stubs := xm22aStubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM22b: Single trap-stub `@SB` relocation tamper (`rt_div_zero`'s `@SB` pointed to `rt_d_msg_oob`)
private def xm22bPosStub : GroundedRuntimeStub :=
  { sym := "rt_div_zero", codeVA := 0x400180#64
  , expectedBytes := encodeInstRaw (.leaRip Reg64.rdi 0xF21#32) ++ encodeInstRaw (.jmpRel32 0x64#32)
  , relocs :=
    [ { byteOff := 3, targetSym := "rt_d_msg_div0", expectedMsgBytes := some [0x64, 0x69, 0x76, 0x30, 0x00] }
    , { byteOff := 8, targetSym := "rt_fatal_exit", expectedMsgBytes := none } ] }
private def xm22bNegStub : GroundedRuntimeStub :=
  { sym := "rt_div_zero", codeVA := 0x400180#64
  , expectedBytes := encodeInstRaw (.leaRip Reg64.rdi 0xF29#32) ++ encodeInstRaw (.jmpRel32 0x64#32)
  , relocs :=
    [ { byteOff := 3, targetSym := "rt_d_msg_div0", expectedMsgBytes := some [0x64, 0x69, 0x76, 0x30, 0x00] }
    , { byteOff := 8, targetSym := "rt_fatal_exit", expectedMsgBytes := none } ] }
theorem xm22b_pos : runSingleFn [.inst .ret] [.ret] (stubs := [xm22bPosStub]) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm22b_neg : runSingleFn [.inst .ret] [.ret] (stubs := [xm22bNegStub]) = false := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel

/-! ### 5. `XM23a`..`XM29b`: `tzcnt`, Frame/Header, Jump-Table, BMI2, `rt_err_val` & Store-Auth Mutants -/

-- XM23a: `tzcnt` under `prof.hasBmi1 = false` with intervening read of `dst`/`ZF` before `test s, s; cmove`
private def xm23PosIns : List X64Inst := [ .movImm32Z Reg64.rsi 64#32, .tzcnt64 Reg64.rax Reg64.rdi,
  .aluRR64 .test Reg64.rdi Reg64.rdi, .cmovcc64 CondCode.ccE Reg64.rax Reg64.rsi, .ret ]
private def xm23aNegIns : List X64Inst := [ .movImm32Z Reg64.rsi 64#32, .tzcnt64 Reg64.rax Reg64.rdi,
  .movRR64 Reg64.rdx Reg64.rax, .aluRR64 .test Reg64.rdi Reg64.rdi, .cmovcc64 CondCode.ccE Reg64.rax Reg64.rsi, .ret ]
theorem xm23a_pos : runSingleFn (xm23PosIns.map (fun i => .inst i none))  xm23PosIns  = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm23a_neg : runSingleFn (xm23aNegIns.map (fun i => .inst i none)) xm23aNegIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM23b: `tzcnt dst, dst` (`dst == src` alias) under `prof.hasBmi1 = false`
private def xm23bNegIns : List X64Inst := [ .movImm32Z Reg64.rsi 64#32, .tzcnt64 Reg64.rax Reg64.rax,
  .aluRR64 .test Reg64.rax Reg64.rax, .cmovcc64 CondCode.ccE Reg64.rax Reg64.rsi, .ret ]
theorem xm23b_pos : runSingleFn (xm23PosIns.map (fun i => .inst i none))  xm23PosIns  = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm23b_neg : runSingleFn (xm23bNegIns.map (fun i => .inst i none)) xm23bNegIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM24: Post-epilogue `mov rbp, rax` clobbering caller frame link before `ret`
private def xm24PosIns : List X64Inst := [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .leave, .ret]
private def xm24NegIns : List X64Inst := [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .leave, .movRR64 Reg64.rbp Reg64.rax, .ret]
theorem xm24_pos : runSingleFn (xm24PosIns.map (fun i => .inst i none)) xm24PosIns = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm24_neg : runSingleFn (xm24NegIns.map (fun i => .inst i none)) xm24NegIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM25a & XM25b: Jump-table bounds guard missing (`XM25a`) and taken-`jae` rejoin before load (`XM25b`)
private def xm25PosIns : List X64Inst :=
  [ .aluRI64_i8 .cmp Reg64.rdi 2#8, .jccRel8 CondCode.ccAE 14#8, .leaRip Reg64.r10 0xFC3#32
  , .movSIBLoad64 Reg64.r11 ⟨Reg64.r10, Reg64.rdi, 3#2, 0#32⟩
  , .jmpReg Reg64.r11, .ret, .ret ]
private def xm25Jtbl : List JumpTableSpec :=
  [{ tblLabel := "xjtbl_0", tblVA := 0x401090#64, targets := [0x4000D4#64, 0x4000D5#64] }]
private def xm25Blks : List X64BlockSpec :=
  [ { pc := 0x4000C6#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
    , entryBmi2 := false, entryJtblBound := some (Reg64.rdi, 2), entryProv := [] }
  , { pc := 0x4000D4#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
    , entryBmi2 := false, entryJtblBound := none, entryProv := [] }
  , { pc := 0x4000D5#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
    , entryBmi2 := false, entryJtblBound := none, entryProv := [] } ]
theorem xm25a_pos : runSingleFn (xm25PosIns.map (.inst · none)) xm25PosIns
    (extraBlks := xm25Blks) (jtbls := xm25Jtbl) (jtbl0 := 0x4000D4#64) (jtbl1 := 0x4000D5#64) = true := by rw [runSingleFn_plain_eq]; decide +kernel
private def xm25aNegIns : List X64Inst := [ .leaRip Reg64.r10 0xFC9#32
  , .movSIBLoad64 Reg64.r11 ⟨Reg64.r10, Reg64.rdi, 3#2, 0#32⟩
  , .jmpReg Reg64.r11, .ret, .ret ]
theorem xm25a_neg : runSingleFn (xm25aNegIns.map (.inst · none)) xm25aNegIns
    (extraBlks := [mkEntryBlk 0x4000CE#64, mkEntryBlk 0x4000CF#64])
    (jtbls := [{ tblLabel := "xjtbl_0", tblVA := 0x401090#64, targets := [0x4000CE#64, 0x4000CF#64] }])
    (jtbl0 := 0x4000CE#64) (jtbl1 := 0x4000CF#64) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
private def xm25bNegIns : List X64Inst :=
  [ .aluRI64_i8 .cmp Reg64.rdi 2#8, .jccRel8 CondCode.ccAE 0#8, .leaRip Reg64.r10 0xFC3#32
  , .movSIBLoad64 Reg64.r11 ⟨Reg64.r10, Reg64.rdi, 3#2, 0#32⟩
  , .jmpReg Reg64.r11, .ret, .ret ]
theorem xm25b_pos : runSingleFn (xm25PosIns.map (.inst · none)) xm25PosIns
    (extraBlks := xm25Blks) (jtbls := xm25Jtbl) (jtbl0 := 0x4000D4#64) (jtbl1 := 0x4000D5#64) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm25b_neg : runSingleFn (xm25bNegIns.map (.inst · none)) xm25bNegIns
    (extraBlks := xm25Blks) (jtbls := xm25Jtbl) (jtbl0 := 0x4000D4#64) (jtbl1 := 0x4000D5#64) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM26: Unbalanced per-call mini-frame
private def xm26NegIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .callRel32 0x71#32, .ret ]
theorem xm26_pos : runSingleFn xm10Mir xm10PosIns (extraFns := xm10Fns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm26_neg : runSingleFn (xm26NegIns.map (fun i => .inst i none)) xm26NegIns (extraFns := xm10Fns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM26b: Walker-reaching call inside balanced framed mini-frame with UNINITIALIZED `[rbp - 8]` header
private def xm26bNegIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp,
  .aluRI64_i8 .sub Reg64.rsp 16#8, .callRel32 0x73#32, .leave, .ret ]
theorem xm26b_pos : runSingleFn xm10Mir xm10PosIns (extraFns := xm10Fns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm26b_neg : runSingleFn (xm26bNegIns.map (fun i => .inst i none)) xm26bNegIns (extraFns := xm10Fns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM26c: Walker-reaching call AFTER freeing/deallocating the `[rbp - 8]` header region (`add rsp, 16`)
private def xm26cNegIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .aluRI64_i8 .add Reg64.rsp 16#8, .callRel32 0x6D#32, .leave, .ret ]
theorem xm26c_pos : runSingleFn xm10Mir xm10PosIns (extraFns := xm10Fns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm26c_neg : runSingleFn (xm26cNegIns.map (fun i => .inst i none)) xm26cNegIns (extraFns := xm10Fns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM27: BMI2 `shrx` under `prof.hasBmi2 = false` where `rt_has_bmi2 == 0` false arm rejoins before `shrx`
private def xm27PosIns : List X64Inst := [ .aluRR32 .xor_ Reg64.rax Reg64.rax, .cmpRipRM Reg64.rax 0x1017#32,
  .jccRel8 CondCode.ccE 5#8, .bmi2Shift64 .shrx Reg64.rax Reg64.rdi Reg64.rsi, .ret ]
private def xm27NegIns : List X64Inst := [ .aluRR32 .xor_ Reg64.rax Reg64.rax, .cmpRipRM Reg64.rax 0x1017#32,
  .jccRel8 CondCode.ccE 0#8, .bmi2Shift64 .shrx Reg64.rax Reg64.rdi Reg64.rsi, .ret ]
private def xm27Blks : List X64BlockSpec :=
  [ { pc := 0x4000CB#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
    , entryBmi2 := true, entryJtblBound := none, entryProv := [] }
  , { pc := 0x4000D0#64, entryFrame := FrameState.entry 0, entryFlagDef := FlagMask.all
    , entryBmi2 := false, entryJtblBound := none, entryProv := [] } ]
theorem xm27_pos : runSingleFn (xm27PosIns.map (fun i => .inst i none)) xm27PosIns (extraBlks := xm27Blks) = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm27_neg : runSingleFn (xm27NegIns.map (fun i => .inst i none)) xm27NegIns (extraBlks := xm27Blks) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM28: Allocating `rt_err_val` rejected fail-closed vs proved non-collecting `rt_err_i64_val` positive
private def xm28Ins : List X64Inst := [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .callRel32 0xB7#32, .pause]
theorem xm28_pos : runSingleFn (xm28Ins.map (.inst · none)) xm28Ins
    (stubs := [mkTier1TrapStub5 0x400180#64 "rt_err_i64_val"]) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm28_neg : runSingleFn (xm28Ins.map (.inst · none)) xm28Ins
    (stubs := [mkTier1TrapStub5 0x400180#64 "rt_err_val"]) = false := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; exact fastStage3_false_of_extra_sym_banned _ _ _ _ _ _ _ _ _ _ _ rfl

-- XM29a: Forbidden direct GS write targeting private TC word `gs:[296]` (`jit_exp`)
theorem xm29a_pos : runSingleFn [.inst (.gsStoreImm64 232#32 0#32), .inst .ret]
    [.gsStoreImm64 232#32 0#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm29a_neg : runSingleFn [.inst (.gsStoreImm64 296#32 0#32), .inst .ret]
    [.gsStoreImm64 296#32 0#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM29b: Memory store through unknown-provenance register vs legitimate `rt_alloc_slow` raw heap ptr (C2/H3)
-- Positive: `push rbp`(1,0xC0) `mov rbp,rsp`(3,0xC1) `push 0`(2,0xC4) `sub rsp,8`(4,0xC6)
--   `mov edi, 16`(5,0xCA) `call rt_alloc_slow`(5,0xCF,next=0xD4->rel=0xAC) `mov [rax+0], rcx`(3,0xD4) `leave`(1) `ret`(1)
private def xm30Stubs : List GroundedRuntimeStub :=
  [mkFramedStub8Lit 0x400180#64 0x29 0x00 0x00 0x00 "rt_alloc_slow" "rt_freeze_noop"]
private def xm29bPosIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .movImm32Z Reg64.rdi 16#32, .callRel32 0xAC#32
  , .movMR64 ⟨Reg64.rax, 0#32⟩ Reg64.rcx, .leave, .ret ]
theorem xm29b_pos : runSingleFn (xm29bPosIns.map (fun i => .inst i none)) xm29bPosIns (stubs := xm30Stubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm29b_neg : runSingleFn [.inst (.movMR64 ⟨Reg64.rdi, 0#32⟩ Reg64.rax), .inst .ret]
    [.movMR64 { base := Reg64.rdi, disp := 0#32 } Reg64.rax, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

/-! ### 6. `XM30`..`XM39`: GC Reactivation, `blockInitGc`, `syscall`, `initRoot`, Launcher & TC Transfer Mutants -/

-- XM30: H1 two-collection stale-pointer reactivation
private def xm30PosIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .aluRI64_i8 .sub Reg64.rsp 16#8
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ 0#32, .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 0#32
  , .callRel32 0xA3#32
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ 0#32, .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 1#32
  , .callRel32 0x8E#32, .leave, .ret ]
private def xm30NegIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .aluRI64_i8 .sub Reg64.rsp 16#8
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ 0#32, .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 0#32
  , .callRel32 0xA3#32
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 1#32
  , .callRel32 0x96#32, .leave, .ret ]
theorem xm30_pos : runSingleFn (xm30PosIns.map (fun i => .inst i none)) xm30PosIns (maxGc := 1) (stubs := xm30Stubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm30_neg : runSingleFn (xm30NegIns.map (fun i => .inst i none)) xm30NegIns (maxGc := 1) (stubs := xm30Stubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM31a: Forged `blockInitGc[entry]` claiming stack slot `0` on entry
private def xm31aCheck (entryKeys : List Nat) : Bool :=
  let fn : X64MirFn :=
    { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
    , arity := 0, retShape := 1, maxGcSlots := 2, items := [.inst .ret] }
  let wit : X64FnWitness :=
    { fnName := "xa-cli-main", extraMax := 4, blockInitGc := [(0x4000C0#64, entryKeys)]
    , blocks := [mkEntryBlk 0x4000C0#64] }
  checkX64ElfStage3 (baseRetElf) { fns := [fn], initRoot := none } baseRetSymTbl
    (baseDataSpec) none ["xa-cli-main"] CpuFeatures.baseline [wit]
theorem xm31a_pos : xm31aCheck []  = true := by unfold xm31aCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; refine Eq.trans (checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ true (List.append_nil _) rfl rfl rfl rfl rfl (fun _ => listDistinctStr_base13)) (by decide +kernel)
theorem xm31a_neg : xm31aCheck [0] = false := by unfold xm31aCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_fn_head _ _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM31b: Oversized / out-of-domain `blockInitGc` witness
private def xm31bCheck (bInit : List (BitVec 64 × List Nat)) : Bool :=
  let fn : X64MirFn :=
    { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
    , arity := 0, retShape := 1, maxGcSlots := 2, items := [.inst .ret] }
  let wit : X64FnWitness :=
    { fnName := "xa-cli-main", extraMax := 4, blockInitGc := bInit, blocks := [mkEntryBlk 0x4000C0#64] }
  checkX64ElfStage3 (baseRetElf) { fns := [fn], initRoot := none } baseRetSymTbl
    (baseDataSpec) none ["xa-cli-main"] CpuFeatures.baseline [wit]
theorem xm31b_pos : xm31bCheck [(0x4000C0#64, [])] = true := by unfold xm31bCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; refine Eq.trans (checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ true (List.append_nil _) rfl rfl rfl rfl rfl (fun _ => listDistinctStr_base13)) (by decide +kernel)
theorem xm31b_neg : xm31bCheck [(0x4000C0#64, []), (0x4000D0#64, [99])] = false := by unfold xm31bCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_fn_head _ _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM32: `syscall` (`0F 05`) inside certified user function rejected fail-closed vs grounded Tier-2 runtime stub positive
private def xm32RuntimeSyscallStub : GroundedRuntimeStub :=
  { sym := "rt_write_all", codeVA := 0x400180#64, expectedBytes := witFramedStub16 }
theorem xm32_pos : runSingleFn [.inst .ret] [.ret] (stubs := [xm32RuntimeSyscallStub]) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm32_neg : let elfBad := mkElfBT (mkHdrAndRx2 5#32 6#32 [0x0F, 0x05, 0xC3] [] [0xC3] []) (zeroMid3584)
                          (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let fn : X64MirFn :=
      { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C3#64
      , arity := 0, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
    checkX64ElfStage3 elfBad { fns := [fn], initRoot := none } baseRetSymTbl (baseDataSpec)
      none ["xa-cli-main"] CpuFeatures.baseline [mkSimpleWit "xa-cli-main" 0x4000C0#64] = false := by dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_fn_head _ _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM33: Manifest `initRoot = none` paired with ELF whose `xa_init_program` calls `__init`
-- Properly framed for SysV AMD64 16-byte stack alignment (`spDelta = -8` at `call`, GPT-A #4):
-- `push rbp`(1,0x160) `mov rbp,rsp`(3,0x161) `call __init`(5,0x164,next=0x169->rel=-0xA9) `pop rbp`(1,0x169) `ret`(1,0x16A) = 11B
private def xm33InitWithCall : List UInt8 :=
  encSeq [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .callRel32 (BitVec.ofInt 32 (-0xA9)), .popReg Reg64.rbp, .ret]
private def xm33Elf (initBs : List UInt8) : ByteTree := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs [])
  (zeroMid3584) (mkRwData [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 0x4000C0#64 0x401060#64 0x4000C0#64)
private def xm33Sym (initEndVA : BitVec 64) (initTgt : Option (BitVec 64)) : X64SymTable :=
  mkSymTbl "__init" 0x4000C0#64 0 [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }] 0x400160#64 initEndVA initTgt
theorem xm33_pos : runRawElfCheck (xm33Elf xm33InitWithCall)
    (xm33Sym 0x40016B#64 (some 0x4000C0#64)) 0x4000C0#64 "__init" ["__init"] (some "__init") = true := by decide +kernel
theorem xm33_neg : runRawElfCheck (xm33Elf xm33InitWithCall)
    (xm33Sym 0x40016B#64 none) 0x4000C0#64 "__init" ["__init"] none = false := by unfold runRawElfCheck xm33Elf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM34: Image exporting strictly variadic (`arity = -1`) Route B function (no Route A, no Route C)
private def xm34Elf (expArity : Int64) : ByteTree := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] [0xC3] []) (zeroMid3584)
          (mkRwData [0x66] expArity 0x4000C0#64 0x401060#64 0x4000C0#64)
private def xm34Sym (expArity : Int64) : X64SymTable := mkSymTbl "f" 0x4000C0#64 0 [0x66] expArity [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
theorem xm34_pos : runRawElfCheck (xm34Elf 0)    (xm34Sym 0)    0x4000C0#64 "f" ["f"] none = true := by unfold runRawElfCheck xm34Elf; dsimp only [mkHdrAndRx2, mkRwData]; refine Eq.trans (checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ false (List.append_nil _) rfl rfl rfl rfl rfl (by intro h; cases h)) (by decide +kernel)
theorem xm34_neg : runRawElfCheck (xm34Elf (-1)) (xm34Sym (-1)) 0x4000C0#64 "f" ["f"] none = false := by unfold runRawElfCheck xm34Elf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_launcher _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM35a: Authorized write storing raw non-`.val` word (`1`) into TC MV-root `gs:[232]` before `ret`
theorem xm35a_pos : runSingleFn [.inst (.gsStoreImm64 232#32 0#32), .inst .ret]
    [.gsStoreImm64 232#32 0#32, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm35a_neg : runSingleFn [.inst (.gsStoreImm64 232#32 1#32), .inst .ret]
    [.gsStoreImm64 232#32 1#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM35b: Call with mismatched/undercounted `gs:[200]` (`curExtraArgc = 0 != 1` for 7-arg callee)
private def xm35bFns : List (String × BitVec 64 × Nat) := [("fn7", 0x400140#64, 7)]
private def xm35bPosIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .gsStoreImm64 512#32 0#32, .gsStoreImm64 200#32 1#32, .callRel32 0x57#32, .leave, .ret ]
private def xm35bNegIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .gsStoreImm64 512#32 0#32, .callRel32 0x64#32, .leave, .ret ]
theorem xm35b_pos : runSingleFn (xm35bPosIns.map (fun i => .inst i none)) xm35bPosIns (extraMax := 2) (extraFns := xm35bFns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm35b_neg : runSingleFn (xm35bNegIns.map (fun i => .inst i none)) xm35bNegIns (extraMax := 2) (extraFns := xm35bFns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM35c: Publishing `gs:[200] := 1` when active staged `[512]` is uninitialized/raw (`1`)
private def xm35cNegIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .gsStoreImm64 512#32 1#32, .gsStoreImm64 200#32 1#32, .callRel32 0x57#32, .leave, .ret ]
theorem xm35c_pos : runSingleFn (xm35bPosIns.map (fun i => .inst i none)) xm35bPosIns (extraMax := 2) (extraFns := xm35bFns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm35c_neg : runSingleFn (xm35cNegIns.map (fun i => .inst i none)) xm35cNegIns (extraMax := 2) (extraFns := xm35bFns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM35d: Returning tail-`jmp` carrying unsafe root register (`rbx`) into separately checked callee
private def xm35dFns : List (String × BitVec 64 × Nat) := [("callee0", 0x400140#64, 0)]
theorem xm35d_pos : runSingleFn [.inst (.jmpRel32 0x7B#32)] [.jmpRel32 0x7B#32] (extraFns := xm35dFns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm35d_neg : runSingleFn [.inst (.movImm32Z Reg64.rbx 1#32), .inst (.jmpRel32 0x76#32)]
    [.movImm32Z Reg64.rbx 1#32, .jmpRel32 0x76#32] (extraFns := xm35dFns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM35e: Holding 0-arg user callee fixed, deleting ONLY caller's post-call restaging before `gs:[200] := 1`
private def xm35eFns : List (String × BitVec 64 × Nat) := [("fn0", 0x400140#64, 0), ("fn7", 0x400148#64, 7)]
private def xm35ePosIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .gsStoreImm64 512#32 0#32, .callRel32 0x64#32, .gsStoreImm64 512#32 0#32,
  .gsStoreImm64 200#32 1#32, .callRel32 0x4D#32, .leave, .ret ]
private def xm35eNegIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .gsStoreImm64 512#32 0#32, .callRel32 0x64#32, .gsStoreImm64 200#32 1#32, .callRel32 0x5A#32, .leave, .ret ]
theorem xm35e_pos : runSingleFn (xm35ePosIns.map (fun i => .inst i none)) xm35ePosIns (extraMax := 2) (extraFns := xm35eFns) = true := by rw [runSingleFn_noStubs_eq]; decide +kernel
theorem xm35e_neg : runSingleFn (xm35eNegIns.map (fun i => .inst i none)) xm35eNegIns (extraMax := 2) (extraFns := xm35eFns) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM35f: Publishing `gs:[200] := 1` before calling collecting helper `rt_alloc_slow`
private def xm35fPosIns : List X64Inst := [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8,
  .aluRI64_i8 .sub Reg64.rsp 8#8, .gsStoreImm64 512#32 0#32, .callRel32 0xA4#32, .leave, .ret ]
private def xm35fNegIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .gsStoreImm64 512#32 0#32, .gsStoreImm64 200#32 1#32, .callRel32 0x97#32, .leave, .ret ]
theorem xm35f_pos : runSingleFn (xm35fPosIns.map (fun i => .inst i none)) xm35fPosIns (extraMax := 2) (stubs := xm30Stubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel
theorem xm35f_neg : runSingleFn (xm35fNegIns.map (fun i => .inst i none)) xm35fNegIns (extraMax := 2) (stubs := xm30Stubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM36: Sole grounded fixed-arity Route B export named `--gc-size` (Pass-1 forbidden token)
private def gcSizeTok : List UInt8 := [0x2D, 0x2D, 0x67, 0x63, 0x2D, 0x73, 0x69, 0x7A, 0x65]
private def xm36Elf : ByteTree := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] [0xC3] []) (zeroMid3584)
          (mkRwData gcSizeTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
private def xm36Sym : X64SymTable := mkSymTbl "--gc-size" 0x4000C0#64 0 gcSizeTok 0 [] [] [] []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
theorem xm36_pos : runRawElfCheck (xm34Elf 0) (xm34Sym 0) 0x4000C0#64 "f" ["f"] none = true := xm34_pos
theorem xm36_neg : runRawElfCheck xm36Elf xm36Sym 0x4000C0#64 "--gc-size" ["--gc-size"] none = false := by unfold runRawElfCheck xm36Elf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_launcher _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- XM36b: Sole grounded fixed-arity Route B export exceeding conservative Linux `execve` launch envelope (`byteLen = 4097`)
private theorem foldl_strBytes_pairs (k acc : Nat) :
    (canonicalRouteBArgv.pairs k).foldl (fun a tok => a + tok.length + 1) acc = acc + 12 * k := by
  induction k generalizing acc with
  | zero => rfl
  | succ k ih => ?_
  simp only [canonicalRouteBArgv.pairs, List.foldl_cons, intArgFlagTok, zeroTok, List.length_cons, List.length_nil]
  rw [ih]; omega
private theorem length_pairs (k : Nat) : (canonicalRouteBArgv.pairs k).length = 2 * k := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [canonicalRouteBArgv.pairs, List.length_cons, ih]; omega
private theorem all_pairs_ok (k : Nat) :
    (canonicalRouteBArgv.pairs k).all (fun tok => tok.length ≤ 4096 && !tok.contains 0) = true := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [canonicalRouteBArgv.pairs, List.all_cons, ih, Bool.and_true]; decide
private theorem canonicalRouteBArgv_fits_all (k : Nat) (hk : k ≤ 1030) :
    fitsLinuxLaunchEnvelope (canonicalRouteBArgv [0x66] k) = true := by
  unfold fitsLinuxLaunchEnvelope canonicalRouteBArgv; dsimp only
  have hAll : (progTok :: callFlagTok :: [0x66] :: canonicalRouteBArgv.pairs k).all
      (fun tok => tok.length ≤ 4096 && !tok.contains 0) = true := by
    simp only [List.all_cons, all_pairs_ok, Bool.and_true]; decide
  rw [hAll]
  simp only [Bool.true_and, List.length_cons, length_pairs, List.foldl_cons,
             progTok, callFlagTok, List.length_nil, foldl_strBytes_pairs, decide_eq_true_eq]
  omega
theorem xm36b_pos : fitsLinuxLaunchEnvelope (canonicalRouteBArgv [0x66] 1030) = true :=
  canonicalRouteBArgv_fits_all 1030 (by decide)
private theorem checkRouteBExport_rejects_long (n : Nat) (hn : n > 4096) :
    let longName := List.replicate n (0x61 : UInt8)
    let info : GroundedLauncherInfo :=
      { exportsTableVA := 0x401000#64
      , exports := [{ nameBytes := longName, arity := 0, cloPtr := 0x401030#64, codePtr := 0x4000C0#64, retShape := 1 }]
      , btbl2VA := 0x401040#64, btbl2 := []
      , initProgramVA := 0x400160#64, formatterAlias := .generic
      , applyListAlias := .full, marshallingReal := true, initCallTarget := none }
    let r : CertRootSpec := { name := String.ofList (List.replicate n 'a'), codeVA := 0x4000C0#64, arity := 0, retShape := 1 }
    checkRouteBExport info r { nameBytes := longName, arity := 0, cloPtr := 0x401030#64, codePtr := 0x4000C0#64, retShape := 1 } = false := by
  dsimp only
  have hLen : (asciiBytes (String.ofList (List.replicate n 'a'))).length = n := by
    unfold asciiBytes
    rw [String.toList_ofList]
    exact utf8EncodeChars_replicate_ascii n 'a' (by decide)
  have hF : decide ((asciiBytes (String.ofList (List.replicate n 'a'))).length ≤ 4096) = false := by
    rw [hLen]; simp only [decide_eq_false_iff_not]; omega
  unfold checkRouteBExport checkRouteBExportWithFirstMatch
  simp only [hF, Bool.false_and, Bool.and_false]
theorem xm36b_neg : let longName := List.replicate 4097 (0x61 : UInt8)
    let info : GroundedLauncherInfo :=
      { exportsTableVA := 0x401000#64
      , exports := [{ nameBytes := longName, arity := 0, cloPtr := 0x401030#64, codePtr := 0x4000C0#64, retShape := 1 }]
      , btbl2VA := 0x401040#64, btbl2 := []
      , initProgramVA := 0x400160#64, formatterAlias := .generic
      , applyListAlias := .full, marshallingReal := true, initCallTarget := none }
    let r : CertRootSpec := { name := String.ofList (List.replicate 4097 'a'), codeVA := 0x4000C0#64, arity := 0, retShape := 1 }
    checkRouteBExport info r { nameBytes := longName, arity := 0, cloPtr := 0x401030#64, codePtr := 0x4000C0#64, retShape := 1 } = false :=
  checkRouteBExport_rejects_long 4097 (by decide)

-- XM37a: Unproved-register / partial / RMW (`aluIdxMR64` op `190`) store overlapping `gs:[200]`
theorem xm37a_pos : runSingleFn [.inst (.aluRR32 .xor_ Reg64.rax Reg64.rax), .inst (.gsStore64 200#32 Reg64.rax),
  .inst .ret] [.aluRR32 .xor_ Reg64.rax Reg64.rax, .gsStore64 200#32 Reg64.rax, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm37a_neg : runSingleFn [.inst (.gsStore64 200#32 Reg64.rdi), .inst .ret]
    [.gsStore64 200#32 Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm37a_neg_unproved : runSingleFn [.inst (.gsStore64 200#32 Reg64.rdi), .inst .ret]
    [.gsStore64 200#32 Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm37a_neg_rmw :
    checkTcStoreTransfer (.aluIdxMR64 .add ⟨Reg64.rax, Reg64.rcx, 0#2, 200#32⟩ Reg64.rdi)
      200 8 (.constNat 0 true) 0 15#4 (SafePrefixTree.reset 4) = none := by decide +kernel

-- XM37b: Partial / unaligned / RMW store overlapping TC root word `[232, 264)`
theorem xm37b_pos : runSingleFn
    [.inst (.gsLoad64 Reg64.r10 0#32), .inst (.aluRR32 .xor_ Reg64.rax Reg64.rax),
     .inst (.movMR64 ⟨Reg64.r10, 232#32⟩ Reg64.rax), .inst .ret]
    [.gsLoad64 Reg64.r10 0#32, .aluRR32 .xor_ Reg64.rax Reg64.rax,
     .movMR64 { base := Reg64.r10, disp := 232#32 } Reg64.rax, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm37b_neg : runSingleFn
    [.inst (.gsLoad64 Reg64.r10 0#32), .inst (.movMR32 ⟨Reg64.r10, 232#32⟩ Reg64.rax), .inst .ret]
    [.gsLoad64 Reg64.r10 0#32, .movMR32 { base := Reg64.r10, disp := 232#32 } Reg64.rax, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm37b_neg_partial : runSingleFn
    [.inst (.gsLoad64 Reg64.r10 0#32), .inst (.movMR32 ⟨Reg64.r10, 232#32⟩ Reg64.rax), .inst .ret]
    [.gsLoad64 Reg64.r10 0#32, .movMR32 { base := Reg64.r10, disp := 232#32 } Reg64.rax, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)
theorem xm37b_neg_rmw : runSingleFn
    [.inst (.gsLoad64 Reg64.r10 0#32), .inst (.aluIdxMR64 .add ⟨Reg64.r10, Reg64.rcx, 0#2, 232#32⟩ Reg64.rax), .inst .ret]
    [.gsLoad64 Reg64.r10 0#32, .aluIdxMR64 .add { base := Reg64.r10, idx := Reg64.rcx, sc := 0#2, disp := 232#32 } Reg64.rax, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM38: Compacted `mov-gsr` corresponding to MIR `mov-gsi64` mutated by changing ONLY source register
private def xm38Mir : List X64MirItem :=
  [.inst (.aluRR32 .xor_ Reg64.rax Reg64.rax), .inst (.gsStoreImm64 200#32 0#32), .inst .ret]
theorem xm38_pos : runSingleFn xm38Mir
    [.aluRR32 .xor_ Reg64.rax Reg64.rax, .gsStore64 200#32 Reg64.rax, .ret] = true := by rw [runSingleFn_plain_eq]; decide +kernel
theorem xm38_neg : runSingleFn xm38Mir
    [.aluRR32 .xor_ Reg64.rax Reg64.rax, .gsStore64 200#32 Reg64.rdi, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- XM39: Relocation-only mismatch linking `rt_apply_list_zero` (or stub marshalling) on a sole 1-arg Route B export
private def xm39Sym (alias_ : ApplyListAlias) (mReal : Bool) : X64SymTable := mkSymTbl "f" 0x4000C0#64 1 [0x66] 1 []
  [] [] [] [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
  [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }] 0x400160#64 0x400161#64 none alias_ mReal
theorem xm39_pos : runRawElfCheck (xm34Elf 1) (xm39Sym .full  true)  0x4000C0#64 "f" ["f"] none 1 = true := by unfold runRawElfCheck xm34Elf; dsimp only [mkHdrAndRx2, mkRwData]; refine Eq.trans (checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ false (List.append_nil _) rfl rfl rfl rfl rfl (by intro h; cases h)) (by decide +kernel)
theorem xm39_neg : runRawElfCheck (xm34Elf 1) (xm39Sym .zero  true)  0x4000C0#64 "f" ["f"] none 1 = false := by unfold runRawElfCheck xm34Elf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_launcher _ _ _ _ _ _ _ _ _ _ (by decide +kernel)
theorem xm39_neg_stub_marshal : runRawElfCheck (xm34Elf 1) (xm39Sym .full false) 0x4000C0#64 "f" ["f"] none 1 = false := by unfold runRawElfCheck xm34Elf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_launcher _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

/-! ### 7. Audit R1 Regression Exploits (C2, C3.1, H2, H3, C3.2, C3.3, M3, H8) -/

-- Exploit 1 (C2): Forged `entryProv := [(rdi, .rawHeapPtrInit 64)]` at function entry rejected fail-closed
theorem exploit_forged_entry_prov_neg :
    runSingleFn [.inst (.movMR64 ⟨Reg64.rdi, 0#32⟩ Reg64.rax), .inst .ret]
      [.movMR64 ⟨Reg64.rdi, 0#32⟩ Reg64.rax, .ret]
      (prov := [(Reg64.rdi, .rawHeapPtrInit 64)]) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 2 (C3.1): `.pause` fallthrough without preceding `noReturn` call in `.trapTail` rejected fail-closed
private def exploitPauseIns : List X64Inst := [.pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pause, .ret]
theorem exploit_pause_fallthrough_neg :
    runSingleFn (exploitPauseIns.map (fun i => .inst i none)) exploitPauseIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 3 (H2): Uncertified `symTbl.userFns` entry (`evil` with `syscall; ret`) rejected fail-closed
theorem exploit_uncertified_user_fn_neg : runSingleFn [.inst .ret] [.ret]
      (uncertifiedExtraFns := [("evil", 0x400140#64, 0)]) (rawHelperBytes := some [0x0F, 0x05, 0xC3]) = false := by unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_userFns _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- Exploit 4 (H3): Untagged `.rawHeapPtr` from `rt_alloc_slow` placed in GC root register `rbx` across `rt_gc_entry` rejected
private def exploitRawAllocStubs : List GroundedRuntimeStub :=
  [ mkFramedStub8Lit 0x400180#64 0x29 0x00 0x00 0x00 "rt_alloc_slow" "rt_freeze_noop"
  , mkFramedStub8Lit 0x400188#64 0x21 0x00 0x00 0x00 "rt_gc_entry"   "rt_freeze_noop" ]
private def exploitRawAllocIns : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .movImm32Z Reg64.rdi 16#32, .callRel32 0xAC#32, .movRR64 Reg64.rbx Reg64.rax, .callRel32 0xAC#32, .leave, .ret ]
theorem exploit_raw_alloc_in_gc_root_neg :
    runSingleFn (exploitRawAllocIns.map (.inst · none)) exploitRawAllocIns
      (stubs := exploitRawAllocStubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 5 (C3.2): `tzcnt` poison cleared by unrelated flag-clobbering `add rcx, 1` rejected fail-closed
private def exploitTzcntIns : List X64Inst :=
  [ .tzcnt64 Reg64.rax Reg64.rdi, .aluRI64_i8 .add Reg64.rcx 1#8, .movRR64 Reg64.rdx Reg64.rax, .ret ]
theorem exploit_tzcnt_unrelated_flags_neg :
    runSingleFn (exploitTzcntIns.map (fun i => .inst i none)) exploitTzcntIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 6 (C3.3): Out-of-bounds jump-table `movSIBLoad64` BEFORE `and rdi, 1` mask rejected at load time
-- 0xC0 (7B): `lea r10, [rip + 0xFC9]` -> `0x4000C7 + 0xFC9 = 0x401090` (`xjtbl_0`)
-- 0xC7 (4B): `mov r11, [r10 + rdi*8]` (UNBOUNDED at load time!)
-- 0xCB (4B): `and rdi, 1`
-- 0xCF (3B): `jmp r11`
-- 0xD2 (1B): `ret`, 0xD3 (1B): `ret`
private def exploitJtblIns : List X64Inst := [ .leaRip Reg64.r10 0xFC9#32
  , .movSIBLoad64 Reg64.r11 ⟨Reg64.r10, Reg64.rdi, 3#2, 0#32⟩
  , .aluRI64_i8 .and_ Reg64.rdi 1#8, .jmpReg Reg64.r11, .ret, .ret ]
theorem exploit_jtbl_load_before_mask_neg :
    runSingleFn (exploitJtblIns.map (.inst · none)) exploitJtblIns
      (extraBlks := [mkEntryBlk 0x4000D2#64, mkEntryBlk 0x4000D3#64])
      (jtbls := [{ tblLabel := "xjtbl_0", tblVA := 0x401090#64, targets := [0x4000D2#64, 0x4000D3#64] }])
      (jtbl0 := 0x4000D2#64) (jtbl1 := 0x4000D3#64) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 7 (M3): Callee-saved register `rbx` clobbered (`xor rbx, rbx`) without restoration before `ret` rejected
private def exploitCalleeIns : List X64Inst := [.aluRR64 .xor_ Reg64.rbx Reg64.rbx, .ret]
theorem exploit_callee_saved_clobber_neg :
    runSingleFn (exploitCalleeIns.map (fun i => .inst i none)) exploitCalleeIns = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Exploit 8 (H8): Fused `rip-cmp` pointing to wrong symbol target (`0x4000D7 != VA(rt_d_msg_div0) = 0x4010A8`) rejected
private def exploitRipCmpMir : List X64MirItem := [ .inst (.movRipLoad Reg64.r11 0x10#32) (some "rt_d_msg_div0"),
  .inst (.aluRR64 .cmp Reg64.rax Reg64.r11), .inst .ret ]
theorem exploit_fused_rip_cmp_bad_target_neg :
    runSingleFn exploitRipCmpMir [.cmpRipRM Reg64.rax 0x10#32, .ret] = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

/-! ### 8. Audit R2 Regression Exploits (Gemini C2, Claude H1/H4, GPT-A C2/C3/C4/C5/H1/H2/H3) -/

-- R2 Exploit 1 (Gemini C2 + GPT-A H2): Saving `rbx` into an UNSCANNED stack slot (`liveHeader 0`)
-- across `rt_gc_entry` and reloading it MUST be rejected (GC does not scan slot `0` when `n = 0`)!
private def exploitUnscannedCalleeStubs : List GroundedRuntimeStub :=
  [mkFramedStub8Lit 0x400180#64 0x29 0x00 0x00 0x00 "rt_gc_entry" "rt_freeze_noop"]
private def exploitUnscannedCalleeIns : List X64Inst := [ .pushReg Reg64.rbp -- 0xC0 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0xC1 (3B)
  , .aluRI64_i8 .sub Reg64.rsp 32#8                       -- 0xC4 (4B), stkDepth = -40
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 0#32       -- 0xC8 (8B), liveHeader 0
  , .movMR64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ Reg64.rbx -- 0xD0 (4B), unscanned slot k=0
  , .aluRR64 .xor_ Reg64.rbx Reg64.rbx                    -- 0xD4 (3B), clobbers rbx
  , .callRel32 0xA4#32                                    -- 0xD7 (5B), next=0xDC -> 0x400180
  , .movRM64 Reg64.rbx ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ -- 0xDC (4B), stale reload!
  , .leave, .ret ]
theorem exploit_unscanned_callee_save_gc_neg :
    runSingleFn (exploitUnscannedCalleeIns.map (.inst · none)) exploitUnscannedCalleeIns
      (maxGc := 1) (stubs := exploitUnscannedCalleeStubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- R2 Exploit 2 (Gemini C2 + GPT-A H2): Saving `r12` (`hp`) across `rt_alloc_slow` and reloading it
-- to rewind the bump-allocator heap pointer MUST be rejected!
private def exploitSavedHpIns : List X64Inst := [ .pushReg Reg64.rbp -- 0xC0 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0xC1 (3B)
  , .aluRI64_i8 .sub Reg64.rsp 32#8                       -- 0xC4 (4B), stkDepth = -40
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 0#32       -- 0xC8 (8B), liveHeader 0
  , .movMR64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ Reg64.r12 -- 0xD0 (4B), saves r12 (hp)
  , .aluRR64 .xor_ Reg64.r12 Reg64.r12                    -- 0xD4 (3B), clobbers r12
  , .movImm32Z Reg64.rdi 16#32                            -- 0xD7 (5B)
  , .callRel32 0x9F#32                                    -- 0xDC (5B), next=0xE1 -> 0x400180
  , .movRM64 Reg64.r12 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ -- 0xE1 (4B), rewinds hp!
  , .leave, .ret ]
theorem exploit_saved_hp_r12_rewind_neg :
    runSingleFn (exploitSavedHpIns.map (.inst · none)) exploitSavedHpIns
      (maxGc := 1) (stubs := xm30Stubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- R2 Exploit 3 (Claude H4): Tagging an UNINITIALIZED `.rawHeapPtrUninit` returned by `rt_alloc_slow`
-- via `lea rbx, [rax+1]` (or `or rax, 1`) before writing the header `[rax+0]` MUST be rejected,
-- while writing the 8-byte header `[rax+0]` first upgrades `.rawHeapPtrUninit` -> `.rawHeapPtrInit`
-- so tagging + GC is accepted!
private def exploitUninitTagIns : List X64Inst := [ .pushReg Reg64.rbp -- 0xC0 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0xC1 (3B)
  , .pushImm8 0#8                                         -- 0xC4 (2B), liveHeader 0
  , .aluRI64_i8 .sub Reg64.rsp 8#8                        -- 0xC6 (4B), stkDepth = -24
  , .movImm32Z Reg64.rdi 16#32                            -- 0xCA (5B)
  , .callRel32 0xAC#32                                    -- 0xCF (5B), next=0xD4 -> 0x400180 (rt_alloc_slow)
  , .leaRM64 Reg64.rbx ⟨Reg64.rax, 1#32⟩                  -- 0xD4 (4B), UNINIT tag bypass attempt!
  , .callRel32 0xAB#32                                    -- 0xD8 (5B), next=0xDD -> 0x400188 (rt_gc_entry)
  , .leave, .ret ]
theorem exploit_uninit_raw_alloc_tagged_root_neg :
    runSingleFn (exploitUninitTagIns.map (.inst · none)) exploitUninitTagIns
      (stubs := exploitRawAllocStubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- R3 Exploit (GPT-A H6): Writing an unknown/unverified word (`rcx`) into `[rax+0]` on `.rawHeapPtrUninit`
-- MUST NOT upgrade it to `.rawHeapPtrInit`, so tagging + GC is rejected fail-closed!
private def exploitRawHdrStoreUninitIns : List X64Inst := [ .pushReg Reg64.rbp -- 0xC0 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0xC1 (3B)
  , .aluRI64_i8 .sub Reg64.rsp 32#8                       -- 0xC4 (4B), stkDepth = -40
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 1#32       -- 0xC8 (8B), liveHeader 1
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ 0#32      -- 0xD0 (8B), slot 0 := 0
  , .movImm32Z Reg64.rdi 16#32                            -- 0xD8 (5B)
  , .callRel32 0x9E#32                                    -- 0xDD (5B), next=0xE2 -> 0x400180 (rt_alloc_slow)
  , .movMR64 ⟨Reg64.rax, 0#32⟩ Reg64.rcx                  -- 0xE2 (3B), unknown rcx is NOT a valid GC header!
  , .leaRM64 Reg64.rax ⟨Reg64.rax, 1#32⟩                  -- 0xE5 (4B), must reject tagging!
  , .movMR64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ Reg64.rax -- 0xE9 (4B)
  , .callRel32 0x96#32                                    -- 0xED (5B), next=0xF2 -> 0x400188 (rt_gc_entry)
  , .leave, .ret ]
theorem exploit_raw_header_store_uninit_alloc_neg :
    runSingleFn (exploitRawHdrStoreUninitIns.map (.inst · none)) exploitRawHdrStoreUninitIns
      (maxGc := 1) (stubs := exploitRawAllocStubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- Positive companion (GPT-A H6): Writing a valid GC header (`(16 << 8) | 8 = 0x1008`) into `[rax+0]`
-- upgrades `.rawHeapPtrUninit 16` -> `.rawHeapPtrInit 16` so tagging + GC succeeds!
private def initRawAllocTaggedPosIns : List X64Inst := [ .pushReg Reg64.rbp -- 0xC0 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0xC1 (3B)
  , .aluRI64_i8 .sub Reg64.rsp 32#8                       -- 0xC4 (4B), stkDepth = -40
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-8)⟩ 1#32       -- 0xC8 (8B), liveHeader 1
  , .movMI64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ 0#32      -- 0xD0 (8B), slot 0 := 0
  , .movImm32Z Reg64.rdi 16#32                            -- 0xD8 (5B)
  , .callRel32 0x9E#32                                    -- 0xDD (5B), next=0xE2 -> 0x400180 (rt_alloc_slow)
  , .movMI64 ⟨Reg64.rax, 0#32⟩ 0x1008#32                  -- 0xE2 (7B), valid GC header upgrades to .rawHeapPtrInit 16!
  , .leaRM64 Reg64.rax ⟨Reg64.rax, 1#32⟩                  -- 0xE9 (4B), promotes .rawHeapPtrInit -> .valSafe!
  , .movMR64 ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ Reg64.rax -- 0xED (4B), stores .valSafe in GC slot 0
  , .callRel32 0x92#32                                    -- 0xF1 (5B), next=0xF6 -> 0x400188 (rt_gc_entry)
  , .leave, .ret ]
theorem init_raw_alloc_tagged_root_pos :
    runSingleFn (initRawAllocTaggedPosIns.map (.inst · none)) initRawAllocTaggedPosIns
      (maxGc := 1) (stubs := exploitRawAllocStubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel

-- R2 Exploit 4 (GPT-A H3): Fused `rip-cmp` poisoning `r11` followed by a tail-call into another
-- certified user function that immediately reads `r11` MUST be rejected (`entryR11Poison = true`)!
theorem exploit_r11_poison_tail_entry_neg :
    let callerIns : List X64Inst := [.cmpRipRM Reg64.rax 0x10#32, .jmpRel32 0x74#32]
    let callerMir : List X64MirItem :=
      [ .inst (.movRipLoad Reg64.r11 0x10#32), .inst (.aluRR64 .cmp Reg64.rax Reg64.r11), .inst (.jmpRel32 0x74#32) ]
    let calleeIns : List X64Inst := [.movRR64 Reg64.rax Reg64.r11, .ret]; let calleeBs := encSeq calleeIns
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 (encSeq callerIns) calleeBs [0xC3] []) (zeroMid3584)
                         (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let callerFn : X64MirFn :=
      { name := "xa-cli-main", codeStartVA := 0x4000C0#64
      , codeEndVA := BitVec.ofNat 64 (0x4000C0 + (encSeq callerIns).length)
      , arity := 0, retShape := 1, maxGcSlots := 0, items := callerMir }
    let calleeFn : X64MirFn :=
      { name := "r11_reader", codeStartVA := 0x400140#64
      , codeEndVA := BitVec.ofNat 64 (0x400140 + calleeBs.length)
      , arity := 0, retShape := 1, maxGcSlots := 0, items := calleeIns.map (.inst · none) }
    let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [("r11_reader", 0x400140#64, 0)]
    let wits := [mkSimpleWit "xa-cli-main" 0x4000C0#64, mkSimpleWit "r11_reader" 0x400140#64]
    checkX64ElfStage3 elfBT { fns := [callerFn, calleeFn], initRoot := none } symTbl (baseDataSpec)
      none ["xa-cli-main"] CpuFeatures.baseline wits = false := by dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_fn2 _ _ _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R2 Exploit 5 (GPT-A C4): Empty `initProgram` range (`initProgramVA == initProgramEndVA`) rejected even when `initRoot = none`!
theorem exploit_empty_init_program_neg :
    let emptyInitSym := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 0x400160#64 none
    runRawElfCheck (baseRetElf) emptyInitSym = false := by dsimp only; unfold runRawElfCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R2 Exploit 6 (GPT-A H1) + Post-Rebase BTBL3 Regressions (GPT H1/M1, Gemini H1/M1/L1):
-- 1. Detached witness `info.btbl2VA = 0x401040` (pointing at `(0, 0)` past `derivedBtbl2VA = 0x401030`)
--    MUST be rejected fail-closed.
-- 2. Valid compact `BTBL3` table (sentinel `0x42544144`, live named record + live `lo32 == 1#32`
--    anonymous record + 8-byte zero trailer) MUST pass Stage-3.
-- 3. Forged `BTBL3` record with `lo32 = 1 - 0x401030` (`lo32 != 1#32` yet `va + sext(lo32) == 1#64`)
--    MUST be rejected fail-closed (never granted the raw `lo32 == 1#32` anonymous exemption).
-- 4. Mid-table `BTBL3` premature terminator `lo32 == 0#32` MUST be rejected fail-closed.
-- 5. Mid-table `BTBL3` zero function displacement `hi32 == 0#32` MUST be rejected fail-closed.
theorem exploit_detached_btbl2_va_neg : let baseSym := baseRetSymTbl
    let detachedSym : X64SymTable :=
      { baseSym with launcherInfo := { baseSym.launcherInfo with btbl2VA := 0x401040#64, btbl2 := [] } }
    -- Valid BTBL3 at 0x401030: entry 0 = (name 0x401060 -> +0x30, fn 0x4000C0 -> -0xF74),
    -- entry 1 at 0x401038 = (anon lo32=1, fn 0x4000C0 -> -0xF7C), 0x401040 = 0 trailer.
    let e0Valid : BitVec 64 := BitVec.ofNat 64 (0x30 + (0xFFFFF08C <<< 32))
    let e1Anon  : BitVec 64 := BitVec.ofNat 64 (0x01 + (0xFFFFF084 <<< 32))
    let btbl3OkElf := baseRetElf (rwTree :=
      mkRwData cliMainTok 0 0x4000C0#64 e0Valid e1Anon 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C0#64 btbl3Sentinel)
    let btbl3OkSym : X64SymTable :=
      { baseSym with launcherInfo := { baseSym.launcherInfo with
          btbl2 := [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 },
                    { namePtr := 1#64,        fnStart := 0x4000C0#64 }] } }
    -- Negative 1 (HIGH): lo32 = (1 - 0x401030) mod 2^32 = 0xFFBFEFD1 != 1, resolving to namePtr = 1#64.
    let e0ForgedAnon : BitVec 64 := BitVec.ofNat 64 (0xFFBFEFD1 + (0xFFFFF08C <<< 32))
    let btbl3ForgedElf := baseRetElf (rwTree :=
      mkRwData cliMainTok 0 0x4000C0#64 e0ForgedAnon 0#64 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C0#64 btbl3Sentinel)
    let btbl3ForgedSym : X64SymTable :=
      { baseSym with launcherInfo := { baseSym.launcherInfo with
          btbl2 := [{ namePtr := 1#64, fnStart := 0x4000C0#64 }] } }
    -- Negative 2 (MEDIUM): lo32 == 0#32 premature terminator inside live record.
    let e0ZeroLo : BitVec 64 := BitVec.ofNat 64 (0x00 + (0xFFFFF08C <<< 32))
    let btbl3ZeroLoElf := baseRetElf (rwTree :=
      mkRwData cliMainTok 0 0x4000C0#64 e0ZeroLo 0#64 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C0#64 btbl3Sentinel)
    let btbl3ZeroLoSym : X64SymTable :=
      { baseSym with launcherInfo := { baseSym.launcherInfo with
          btbl2 := [{ namePtr := 0x401030#64, fnStart := 0x4000C0#64 }] } }
    -- Negative 3 (MEDIUM): hi32 == 0#32 zero function displacement.
    let e0ZeroHi : BitVec 64 := BitVec.ofNat 64 0x30
    let btbl3ZeroHiElf := baseRetElf (rwTree :=
      mkRwData cliMainTok 0 0x4000C0#64 e0ZeroHi 0#64 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C0#64 btbl3Sentinel)
    let btbl3ZeroHiSym : X64SymTable :=
      { baseSym with launcherInfo := { baseSym.launcherInfo with
          btbl2 := [{ namePtr := 0x401060#64, fnStart := 0x401034#64 }] } }
    runRawElfCheck (baseRetElf) detachedSym = false ∧
    runRawElfCheck btbl3OkElf btbl3OkSym = true ∧
    runRawElfCheck btbl3ForgedElf btbl3ForgedSym = false ∧
    runRawElfCheck btbl3ZeroLoElf btbl3ZeroLoSym = false ∧
    runRawElfCheck btbl3ZeroHiElf btbl3ZeroHiSym = false := by
  dsimp only
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))
  . unfold runRawElfCheck baseRetElf mkHdrAndRx2 mkRwData; exact checkX64ElfStage3_false_of_btbl2 _ _ _ _ _ _ _ _ _ _ 0x401030#64 (by decide +kernel) (by decide +kernel)
  . unfold runRawElfCheck baseRetElf; dsimp only [mkHdrAndRx2, mkRwData]; refine Eq.trans (checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ true (List.append_nil _) rfl rfl rfl rfl rfl (fun _ => listDistinctStr_base13)) (by decide +kernel)
  . unfold runRawElfCheck baseRetElf mkHdrAndRx2 mkRwData; exact checkX64ElfStage3_false_of_btbl2 _ _ _ _ _ _ _ _ _ _ 0x401030#64 (by decide +kernel) (by decide +kernel)
  . unfold runRawElfCheck baseRetElf mkHdrAndRx2 mkRwData; exact checkX64ElfStage3_false_of_btbl2 _ _ _ _ _ _ _ _ _ _ 0x401030#64 (by decide +kernel) (by decide +kernel)
  . unfold runRawElfCheck baseRetElf mkHdrAndRx2 mkRwData; exact checkX64ElfStage3_false_of_btbl2 _ _ _ _ _ _ _ _ _ _ 0x401030#64 (by decide +kernel) (by decide +kernel)

-- R2 Positive 7 (Claude H1 + GPT-A #1): `X64RuntimeContract` is constructively satisfiable for
-- `x86_64_v1_base` (`hasPopcnt = false, hasBmi1 = false, hasBmi2 = false`) with concrete `execX64ElfN`
-- and `TerminalSyscallTrace` helper execution witnesses!
theorem contract_satisfiable_v1_nobmi2_pos :
    let hw : CpuFeatures := { hasPopcnt := false, hasBmi1 := false, hasBmi2 := false }
    ∃ img info dataSpec initRoot routeTable bmi2FlagVA stubEntry R P,
      parseElf64Packed img.elfBT = some img ∧
      X64RuntimeContract img info dataSpec initRoot routeTable bmi2FlagVA stubEntry hw R P ∧
      (∃ sym args h0 res h1 io st0 st1,
        R.stepHelper sym args h0 = some (res, h1, io) ∧
        RuntimeCallStep img info R sym args st0 st1 io) ∧
      (∃ allocVA sEntry st0 st1 io,
        stubEntry "rt_alloc_slow" = some allocVA ∧
        R.helperOutcome "rt_alloc_slow" [Val64.defined 32#64] st0 = .returning st1 io ∧
        RuntimeCallStep img info R "rt_alloc_slow" [Val64.defined 32#64] st0 st1 io ∧
        HelperMachineExec img hw "rt_alloc_slow" allocVA sEntry (.returning st1 io) ∧
        (st1.regs Reg64.rax).val = (st0.regs Reg64.r12).val ∧
        (st1.regs Reg64.r12).val = (st0.regs Reg64.r12).val + 32#64) ∧
      (∃ div0VA sEntry st0 diagIo,
        stubEntry "rt_div_zero" = some div0VA ∧
        R.helperOutcome "rt_div_zero" [] st0 = .terminalTrap 1 diagIo ∧
        HelperMachineExec img hw "rt_div_zero" div0VA sEntry (.terminalTrap 1 diagIo) ∧
        ∀ e ∈ diagIo, e.origin = .trapDiag ∧ e.fd = 2) :=
  X64RuntimeContract_satisfiable_v1

-- R2 Positive 8 (GPT-A C5): `jccRel32` to a grounded `noReturn` trap helper (`jbe rt_sb_stack_err`)
-- falls through cleanly straight-line with the non-taken condition!
private def jccTrapStubs : List GroundedRuntimeStub := [mkTier1TrapStub5 0x400180#64 "rt_sb_stack_err"]
private def jccTrapPosIns : List X64Inst := [ .gsCmpStk 504#32 -- 0xC0 (9B: 65 48 3B 24 25 F8 01 00 00)
  , .jccRel32 CondCode.ccBE 0xB1#32         -- 0xC9 (6B: 0F 86 ...), next=0xCF -> 0x400180
  , .ret ]
private def jccTrapPosMir : List X64MirItem := [ .inst (.gsLoad64 Reg64.r11 504#32),
  .inst (.aluRR64 .cmp Reg64.rsp Reg64.r11), .inst (.jccRel32 CondCode.ccBE 0xB1#32), .inst .ret ]
theorem jcc_noreturn_trap_fallthrough_pos :
    runSingleFn jccTrapPosMir jccTrapPosIns (stubs := jccTrapStubs) = true := by rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel

/-! ### 8B. Round-3 Adversarial Exploit Regressions (Claude C2, Gemini F1, GPT-A C4/H6/M7/M8) -/

-- R3 Exploit 1 (Claude C2): `r12` (`hp`) constant provenance MUST be dropped across collecting
-- `rt_alloc_slow` (which mutates `r12`/`r13`), so a compacted `gs:[200]` store relying on stale
-- `prov(r12) = const64 0` after `rt_alloc_slow` MUST be rejected fail-closed!
private def exploitStaleR12ConstMir : List X64MirItem := [ .inst (.pushReg Reg64.rbp),
  .inst (.movRR64 Reg64.rbp Reg64.rsp), .inst (.pushImm8 0#8), .inst (.aluRI64_i8 .sub Reg64.rsp 8#8),
  .inst (.aluRR32 .xor_ Reg64.r12 Reg64.r12), .inst (.movImm32Z Reg64.rdi 16#32), .inst (.callRel32 0xA9#32),
  .inst (.gsStoreImm64 200#32 0#32), .inst .leave, .inst .ret ]
private def exploitStaleR12ConstElf : List X64Inst :=
  [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp, .pushImm8 0#8, .aluRI64_i8 .sub Reg64.rsp 8#8
  , .aluRR32 .xor_ Reg64.r12 Reg64.r12                    -- 0xCA (3B: 45 31 E4)
  , .movImm32Z Reg64.rdi 16#32                            -- 0xCD (5B)
  , .callRel32 0xA9#32                                    -- 0xD2 (5B), next=0xD7 -> 0x400180 (rt_alloc_slow)
  , .gsStore64 200#32 Reg64.r12                           -- 0xD7: compacted store using stale r12!
  , .leave, .ret ]
theorem exploit_stale_r12_const_across_alloc_neg : runSingleFn exploitStaleR12ConstMir exploitStaleR12ConstElf
      (stubs := xm30Stubs) = false := by exact runSingleFn_false_of_mir_false (hMir := by decide +kernel)

-- R3 Exploit 2 (Gemini F1): Indirect jump `.jmpReg` inside `xa_init_program` MUST be rejected!
theorem exploit_init_jmp_reg_neg : let initBs := encSeq [.jmpReg Reg64.rax]
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs []) (zeroMid3584)
                         (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
    runRawElfCheck elfBT symTbl = false := by dsimp only; unfold runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R3 Exploit 3 (Gemini F1): Non-final `.jmpRel8` inside `xa_init_program` (skipping over code) MUST be rejected!
theorem exploit_init_nonfinal_jmp_neg : let initBs := encSeq [.jmpRel8 0#8, .ret]
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs []) (zeroMid3584)
                         (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
    runRawElfCheck elfBT symTbl = false := by dsimp only; unfold runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R3 Exploit 4 (GPT-A C4): Dead suffix after `.ret` inside `xa_init_program` MUST be rejected!
theorem exploit_init_dead_suffix_after_ret_neg : let initBs := encSeq [.ret, .ret]
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs []) (zeroMid3584)
                         (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
    runRawElfCheck elfBT symTbl = false := by dsimp only; unfold runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R3 Exploit 5 (Gemini F1): Tail-jumping to `rt_freeze_const_globals` AFTER calling `initRoot`
-- (`call __init; jmp rt_freeze_const_globals`) MUST be rejected (`freezeCalls.all (· < rootIdx)` fails)!
theorem exploit_init_freeze_after_root_tailjmp_neg : -- 0x400160: call 0x4000C0 (5B, next=0x400165 -> rel = -0xA5)
    -- 0x400165: jmp  0x4001B0 (5B, next=0x40016A -> rel = +0x46 = rt_freeze_const_globals)
    let initBs := encSeq [.callRel32 (BitVec.ofInt 32 (-0xA5)), .jmpRel32 0x46#32]
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs [] .constGlobals) (zeroMid3584)
                         (mkRwData [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let symTbl := mkSymTbl "__init" 0x4000C0#64 0 [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) (some 0x4000C0#64) .full true .constGlobals
    let fn : X64MirFn :=
      { name := "__init", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
      , arity := 0, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
    checkX64ElfStage3 elfBT { fns := [fn], initRoot := some "__init" } symTbl
      (baseDataSpec .constGlobals) (some "__init") ["__init"] CpuFeatures.baseline
      [mkSimpleWit "__init" 0x4000C0#64] = false := by decide +kernel

-- R3 Exploit 6 (GPT-A M8): Route B export table declaring `arity = 2` while certified MIR function
-- has `arity = 1` MUST be rejected fail-closed!
theorem exploit_routeB_arity_mismatch_neg : let elfBT := xm34Elf 2
    let symTbl := mkSymTbl "f" 0x4000C0#64 1 [0x66] 2 [] [] [] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
    runRawElfCheck elfBT symTbl 0x4000C0#64 "f" ["f"] none 1 = false := by dsimp only [xm34Elf]; unfold runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_launcher _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R3 Exploit 7 (GPT-A M7): Static closure descriptor header word with corrupted middle bits
-- (`10272#64 ||| (1#64 <<< 32)` instead of exact `10272#64`) MUST be rejected fail-closed!
theorem exploit_closure_hdr_corrupt_mid_bits_neg : let badHdr : BitVec 64 := staticClosureHdrWord ||| (1#64 <<< 32)
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] [0xC3] []) (zeroMid3584)
                         (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64 2#64 [0x68, 0x69] 0x4000C0#64 0x4000C0#64 btbl2Sentinel badHdr)
    runRawElfCheck elfBT baseRetSymTbl = false := by dsimp only; unfold runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_exports_none _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

/-! ### 8C. Round-4 Adversarial Exploit Regressions (Claude H-1, H-2, L-1 & GPT-A C3, C4) -/

private def runInitCheck (initIns : List X64Inst) (extraStubs : List GroundedRuntimeStub := []) : Bool :=
  let initBs := encSeq initIns; let stubBytes := extraStubs.foldr (fun s acc => s.expectedBytes ++ acc) []
  let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs stubBytes) (zeroMid3584)
                       (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
  let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] extraStubs []
    [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
    [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
    0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
  runRawElfCheck elfBT symTbl

private theorem runInitCheck_noStubs_eq (initIns : List X64Inst) :
    runInitCheck initIns [] =
    (let initBs := encSeq initIns
     let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] [] []
       [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
       [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
       0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
     let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
                          , arity := 0, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
     fastStage3 (putBytes 0 ([0xC3].take 64))
       (putBytes 0 ([0xC3].drop 64) + putBytes 64 [] + putBytes 96 initBs + putBytes 128 [])
       (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
       { fns := [fn], initRoot := none } symTbl [] none ["xa-cli-main"]
       CpuFeatures.baseline [mkSimpleWit "xa-cli-main" 0x4000C0#64] true true) := by
  unfold runInitCheck runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_noStubs_eq _ _ _ _ _ _ _ _ _ true (List.append_nil _) rfl rfl rfl rfl rfl
    (fun _ => listDistinctStr_base13)

private theorem runInitCheck_false_of_init_false (initIns : List X64Inst) (extraStubs : List GroundedRuntimeStub)
    (hInit : let initBs := encSeq initIns; let stubBytes := extraStubs.foldr (fun s acc => s.expectedBytes ++ acc) []
             let img := baseImgOf (putBytes 0 ([0xC3].take 64))
               (putBytes 0 ([0xC3].drop 64) + putBytes 64 [] + putBytes 96 initBs + putBytes 128 stubBytes)
               (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
             let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] extraStubs []
               [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
               [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
               0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
             checkInitProgram img symTbl.buildIndex symTbl (baseDataSpec .noop) none (RwConstIndex.ofSpec (baseDataSpec .noop)) = false) :
    runInitCheck initIns extraStubs = false := by
  unfold runInitCheck runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ hInit

private theorem runInitCheck_fast_eq (initIns : List X64Inst) (extraStubs : List GroundedRuntimeStub)
    (hNoCCV : extraStubs.all (fun s => s.sym != "rt_call_clo_vec") = true) :
    runInitCheck initIns extraStubs =
    (let initBs := encSeq initIns; let stubBytes := extraStubs.foldr (fun s acc => s.expectedBytes ++ acc) []
     let symTbl := mkSymTbl "xa-cli-main" 0x4000C0#64 0 cliMainTok 0 [] [] extraStubs []
       [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
       [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
       0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) none
     let fn : X64MirFn := { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
                          , arity := 0, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
     fastStage3 (putBytes 0 ([0xC3].take 64))
       (putBytes 0 ([0xC3].drop 64) + putBytes 64 [] + putBytes 96 initBs + putBytes 128 stubBytes)
       (mkRwDataNat cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
       { fns := [fn], initRoot := none } symTbl extraStubs none ["xa-cli-main"]
       CpuFeatures.baseline [mkSimpleWit "xa-cli-main" 0x4000C0#64] false false) := by
  unfold runInitCheck runRawElfCheck; dsimp only [mkHdrAndRx2, mkRwData]
  exact checkX64ElfStage3_base_eq _ _ _ _ _ extraStubs _ _ _ _ rfl hNoCCV

-- Claude H-1 Exploit 1: `mov qword ptr gs:[296], 1; ret` inside `xa_init_program` MUST be rejected!
theorem exploit_init_gs296_write_neg : runInitCheck [.gsStoreImm64 296#32 1#32, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 2: `mov gs:[304], rax; ret` inside `xa_init_program` MUST be rejected!
theorem exploit_init_gs304_write_neg : runInitCheck [.gsStore64 304#32 Reg64.rax, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 3: RIP-relative store into `rwConst` (`0x401000`, exports table) inside `xa_init_program` MUST be rejected!
-- `mov [rip + disp32], rax` at `0x400160` (7B, nextPC = 0x400167) -> disp = 0x401000 - 0x400167 = 0xE99
theorem exploit_init_rwconst_write_neg : runInitCheck [.movRipStore 0xE99#32 Reg64.rax, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 4: `[rsp]` return-address overwrite (`mov [rsp], rax; ret`) inside `xa_init_program` MUST be rejected!
theorem exploit_init_rsp_retaddr_write_neg :
    runInitCheck [.movMR64 { base := Reg64.rsp, disp := 0#32 } Reg64.rax, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 5: Unbalanced stack (`pop rax; ret`) inside `xa_init_program` MUST be rejected!
theorem exploit_init_unbalanced_pop_neg : runInitCheck [.popReg Reg64.rax, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 6: Clobbering callee-saved `r12` (`xor r12, r12; ret`) inside `xa_init_program` MUST be rejected!
theorem exploit_init_clobber_r12_neg : runInitCheck [.aluRR64 .xor_ Reg64.r12 Reg64.r12, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 7: Clobbering callee-saved `rbx` (`mov ebx, 1; ret`) inside `xa_init_program` MUST be rejected!
theorem exploit_init_clobber_rbx_neg : runInitCheck [.movImm32Z Reg64.rbx 1#32, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Exploit 8: Arbitrary base-register memory store (`mov qword ptr [rdi], 0; ret`) inside `xa_init_program` MUST be rejected!
theorem exploit_init_arb_mem_write_neg :
    runInitCheck [.movMI64 { base := Reg64.rdi, disp := 0#32 } 0#32, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- Claude H-1 Positive: Real Alien 33-byte framed `xa_init_program`
-- (`push rbp; mov rbp, rsp; push 3; push rbx; push r14; push r15; call rt_freeze_noop;
--   mov r15, [rbp-0x20]; mov r14, [rbp-0x18]; mov rbx, [rbp-0x10]; mov rsp, rbp; pop rbp; ret`)
private def realAlienInitProgramIns : List X64Inst := [ .pushReg Reg64.rbp -- 0x160 (1B)
  , .movRR64 Reg64.rbp Reg64.rsp                          -- 0x161 (3B)
  , .pushImm8 3#8                                         -- 0x164 (2B)
  , .pushReg Reg64.rbx                                    -- 0x166 (1B)
  , .pushReg Reg64.r14                                    -- 0x167 (2B)
  , .pushReg Reg64.r15                                    -- 0x169 (2B)
  , .callRel32 0x40#32                                    -- 0x16B (5B), next=0x170 -> 0x4001B0 (`rt_freeze_noop`)
  , .movRM64 Reg64.r15 ⟨Reg64.rbp, BitVec.ofInt 32 (-32)⟩ -- 0x170 (4B)
  , .movRM64 Reg64.r14 ⟨Reg64.rbp, BitVec.ofInt 32 (-24)⟩ -- 0x174 (4B)
  , .movRM64 Reg64.rbx ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩ -- 0x178 (4B)
  , .movRR64 Reg64.rsp Reg64.rbp                          -- 0x17C (3B)
  , .popReg Reg64.rbp                                     -- 0x17F (1B)
  , .ret ]                                                -- 0x180 (1B), total = 33 bytes
theorem real_xa_init_program_framed_pos :
    (encSeq realAlienInitProgramIns).length = 33 /\ runInitCheck realAlienInitProgramIns = true := by rw [runInitCheck_noStubs_eq]; decide +kernel

-- GPT-A C4 Exploit: Interior `noReturn` runtime call (`call rt_err_arity`) before `rt_freeze_noop` and `initRoot`
-- inside `xa_init_program` MUST be rejected fail-closed!
theorem exploit_init_noreturn_before_freeze_neg :
    -- 0x400160: call 0x400180 (rt_err_arity, 5B, next=0x400165 -> rel = +0x1B)
    -- 0x400165: call 0x4001B0 (rt_freeze_noop, 5B, next=0x40016A -> rel = +0x46)
    -- 0x40016A: call 0x4000C0 (__init, 5B, next=0x40016F -> rel = -0xAF)
    -- 0x40016F: ret (1B)
    let initBs := encSeq [ .callRel32 0x1B#32, .callRel32 0x46#32, .callRel32 (BitVec.ofInt 32 (-0xAF)), .ret ]
    let errStub : GroundedRuntimeStub := mkTier1TrapStub5 0x400180#64 "rt_err_arity"
    let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 [0xC3] [] initBs errStub.expectedBytes) (zeroMid3584)
                         (mkRwData [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 0x4000C0#64 0x401060#64 0x4000C0#64)
    let symTbl := mkSymTbl "__init" 0x4000C0#64 0 [0x5F, 0x5F, 0x69, 0x6E, 0x69, 0x74] 0 [] [] [errStub] []
      [{ strLabel := "xstr_0", strVA := 0x401078#64, payloadBytes := [0x68, 0x69] }]
      [{ namePtr := 0x401060#64, fnStart := 0x4000C0#64 }]
      0x400160#64 (BitVec.ofNat 64 (0x400160 + initBs.length)) (some 0x4000C0#64)
    let fn : X64MirFn :=
      { name := "__init", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000C1#64
      , arity := 0, retShape := 1, maxGcSlots := 0, items := [.inst .ret] }
    checkX64ElfStage3 elfBT { fns := [fn], initRoot := some "__init" } symTbl (baseDataSpec)
      (some "__init") ["__init"] CpuFeatures.baseline [mkSimpleWit "__init" 0x4000C0#64] = false := by dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_init _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- Claude H-2 Exploit 1: `rt_x64_wr_slow` writing `gs:[200] := 5` MUST be rejected by `checkStubTemplate`!
theorem exploit_wr_slow_gs200_write_neg : let badWrSlow : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64, expectedBytes := encSeq [.gsStoreImm64 200#32 5#32, .ret] }
    checkStubTemplate badWrSlow = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badWrSlow]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- Claude H-2 & GPT-A C3 Exploit 2: Empty no-op framed `rt_alloc_slow` (`55 48 89 E5 5D C3`) MUST be rejected!
theorem exploit_alloc_slow_noop_framed_neg : let noopAlloc : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64, expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x5D, 0xC3] }
    checkStubTemplate noopAlloc = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [noopAlloc]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- Claude H-2 & GPT-A C3 Exploit 3: Returning `rt_div_zero` (`0F 05 C3` = `syscall; ret`) MUST be rejected!
theorem exploit_div_zero_returning_neg : let retDivZero : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0xC3] }
    checkStubTemplate retDivZero = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [retDivZero]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- GPT-A C3 Exploit 4: Unrelocated `call rel32` at byte offset 5 inside a framed stub
-- (`55 48 89 E5 90 E8 00 00 00 00 5D C3`) MUST be rejected by Tier-1 decoded relocation coverage!
theorem exploit_unrelocated_call_offset5_neg : let badStub : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64, expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x90, 0xE8, 0x00, 0x00,
      0x00, 0x00, 0x5D, 0xC3], relocs := [] }
    checkStubTemplate badStub = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badStub]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- Claude L-1 Isolated `r12` Provenance Regression & Positive Partner (NO overwrite of `r12` in body):
-- Starts in a valid framed state with `hpHlValid == 3#2` and `prov(r12) = .const64 0#64 true`.
-- Positive: `mov gs:[240], r12` directly preserves `tcMvSafe == 15#4` (valid MV-root slot 1) so `leave; ret` succeeds.
-- Negative: `call rt_alloc_slow` SUCCEEDS (`hpHlValid == 3#2` passes!), drops `prov(r12)` to `.unknown`,
-- and subsequent `mov gs:[240], r12` clears `tcMvSafe` bit 1 (`13#4 != 15#4`), rejecting `ret`!
private def claudeL1Fn : X64MirFn :=
  { name := "l1_iso", codeStartVA := 0x4000C0#64, codeEndVA := 0x4000E0#64
  , arity := 0, retShape := 1, maxGcSlots := 0, items := [] }
private def claudeL1Wit : X64FnWitness := { fnName := "l1_iso", extraMax := 0, blockInitGc := [], blocks := [] }
private def claudeL1Sym : X64SymTable := mkSymTbl "l1_iso" 0x4000C0#64 0 cliMainTok 0 [] [] xm30Stubs
private def claudeL1InitState : BlockExecState :=
  { fs := { FrameState.entry 0 with
            mode := .framed, stkDepth := -24, rbpRel := some (-8), frameMinDepth := -24
          , hdrState := .liveHeader 0, rootRegSafe := 7#3, tcMvSafe := 15#4
          , curExtraArgc := 0, calleeIntact := 31#5, hpHlValid := 3#2 }
  , stackInit := [], extraSafe := SafePrefixTree.reset 0, flagDef := FlagMask.empty
  , bmi2Known := false, jtblBound := none, r11Poison := true, prov := [(Reg64.r12, .const64 0#64 true)]
  , savedCalleeRegs := [], nonzeroRegs := [], afterNoReturnCall := false
  , pendingBmi2Cmp := false, pendingJtblCmp := none, pendingZeroCmp := none, pendingTzcnt := none }
private def claudeL1AllocStep : AlignedStep :=
  -- `call rt_alloc_slow` at `0x4000C0` (5B, next = `0x4000C5`, target = `0x400180` -> rel = `0xBB`)
  { pc := 0x4000C0#64, len := 5, elfIns := .callRel32 0xBB#32
  , mirSrc := .directInst (.callRel32 0xBB#32) 5, kind := .direct, symTarget := some "rt_alloc_slow" }
private def claudeL1MovRaxR12Step : AlignedStep :=
  { pc := 0x4000C5#64, len := 3, elfIns := .movRR64 Reg64.rax Reg64.r12
  , mirSrc := .directInst (.movRR64 Reg64.rax Reg64.r12) 3, kind := .direct, symTarget := none }
private def claudeL1Gs240Step : AlignedStep :=
  { pc := 0x4000C8#64, len := 9, elfIns := .gsStore64 240#32 Reg64.rax
  , mirSrc := .directInst (.gsStore64 240#32 Reg64.rax) 9, kind := .direct, symTarget := none }
private def claudeL1LeaveStep : AlignedStep :=
  { pc := 0x4000D1#64, len := 1, elfIns := .leave, mirSrc := .directInst .leave 1, kind := .direct, symTarget := none }
theorem r12_const_provenance_gs240_pos : let symIdx := claudeL1Sym.buildIndex
    match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit claudeL1InitState claudeL1MovRaxR12Step none with
    | none => false
    | some st0' =>
      match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit st0' claudeL1Gs240Step none with
      | none => false
      | some st1 =>
        match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit st1 claudeL1LeaveStep none with
        | none => false | some st2 => st1.fs.tcMvSafe == 15#4 && checkRetBoundary st2.fs
    := Eq.refl true
theorem exploit_r12_const_provenance_gs240_neg : let symIdx := claudeL1Sym.buildIndex
    match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit claudeL1InitState claudeL1AllocStep none with
    | none => false
    | some stAfterAlloc => provGet stAfterAlloc.prov Reg64.r12 == .unknown &&
      match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit stAfterAlloc claudeL1MovRaxR12Step none with
      | none => false
      | some stAfterMov =>
        match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit stAfterMov claudeL1Gs240Step none with
        | none => false
        | some stAfterStore =>
          match stepAlignedInst symIdx claudeL1Sym CpuFeatures.baseline claudeL1Fn claudeL1Wit stAfterStore claudeL1LeaveStep none with
          | none => false | some stAfterLeave => stAfterStore.fs.tcMvSafe == 13#4 && !checkRetBoundary stAfterLeave.fs
    := Eq.refl true

/-! ### 8D. Round-5 Adversarial Exploit Regressions (Claude HIGH-1/HIGH-2 & GPT-A #1/#2/#3/#4) -/

-- R5 Claude HIGH-1 Exploit 1: Properly aligned `xa_init_program` calling `rt_apply_list` (`0x400210`)
-- closure dispatch (`next=0x400169`, `rel = 0x400210 - 0x400169 = 0xA7`) MUST be rejected by the closed init call allowlist!
theorem exploit_init_apply_list_dispatch_neg : runInitCheck [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp
      , .callRel32 0xA7#32, .popReg Reg64.rbp, .ret ] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- R5 Claude HIGH-1 Exploit 2: Properly aligned `xa_init_program` calling `rt_cli_emit_result` (`0x400200`)
-- stdout formatter (`next=0x400169`, `rel = 0x400200 - 0x400169 = 0x97`) MUST be rejected by the closed init call allowlist!
theorem exploit_init_cli_emit_stdout_neg : runInitCheck [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp
      , .callRel32 0x97#32, .popReg Reg64.rbp, .ret ] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- R5 Claude HIGH-1 Exploit 3: Unclaimed executable gadget (`syscall; ret`) at `0x400140` inside `.text`
-- MUST be rejected immediately by `checkRxCompleteCoverage` even with trivial `xa_init_program = [0xC3]`!
theorem exploit_unclaimed_rx_gadget_neg :
    runSingleFn [.inst .ret] [.ret] (rawHelperBytes := some [0x0F, 0x05, 0xC3]) = false := by unfold runSingleFn; dsimp only [mkHdrAndRx2, mkRwData]; exact checkX64ElfStage3_false_of_rxCov _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R5 GPT-A #4 Exploit 4: Unframed / 16-byte misaligned `call rt_freeze_noop` (`spDelta = 0`, `0 % 16 != 8`)
-- inside `xa_init_program` MUST be rejected by SysV AMD64 stack-alignment enforcement!
theorem exploit_init_misaligned_call_neg : runInitCheck [.callRel32 0x4B#32, .ret] = false := by exact runInitCheck_false_of_init_false (hInit := by decide +kernel)

-- R5 Claude HIGH-2 & GPT-A #2/#3 Exploit 5: `rt_div_zero` returning trap padded with NOP (`0F 05 C3 90`)
-- MUST be rejected fail-closed (strict `.tier1Decoded` forbids `0F 05` fallback AND forbids any `.ret`)!
theorem exploit_div_zero_syscall_ret_nop_neg : let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0xC3, 0x90] }
    checkStubTemplate badDiv0 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 Claude HIGH-2 & GPT-A #2/#3 Exploit 6: Bare `syscall` (`0F 05`) in `rt_div_zero` MUST be rejected!
theorem exploit_div_zero_bare_syscall_neg : let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05] }
    checkStubTemplate badDiv0 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 GPT-A #2 Exploit 7: `rt_x64_wr_slow` falling through (`48 89 C0` = `mov rax, rax`, no `.ret`/reloc `jmp`)
-- MUST be rejected by Tier-1 explicit terminator verification!
theorem exploit_wr_slow_fallthrough_neg : let badWrSlow : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64, expectedBytes := [0x48, 0x89, 0xC0] }
    checkStubTemplate badWrSlow = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badWrSlow]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 GPT-A #2 Exploit 8: `rt_x64_wr_slow` escaping its stub via `.jmpRel8 0x20` MUST be rejected
-- by Tier-1 intra-stub CFG boundary verification!
theorem exploit_wr_slow_escape_jmp_neg : let badWrSlow : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64, expectedBytes := encSeq [.jmpRel8 0x20#8, .ret] }
    checkStubTemplate badWrSlow = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badWrSlow]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 Claude HIGH-2 & GPT-A #3 Exploit 9: Tier-2 `rt_alloc_slow` hiding an unrelocated `call rel32` (`disp = 0`)
-- behind `0F 05` (`55 48 89 E5 0F 05 90 E8 00000000 5D C3`) MUST be rejected by any-offset Tier-2 reloc coverage!
theorem exploit_alloc_slow_tier2_unrelocated_call_neg : let badAlloc : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64, expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x90, 0xE8,
      0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3], relocs := [] }
    checkStubTemplate badAlloc = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badAlloc]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 Claude HIGH-2 Exploit 10: Tier-2 `rt_alloc_slow` writing `gs:[296]` (`jit_exp`) behind `0F 05`
-- (`mov qword ptr gs:[296], 1`) MUST be rejected fail-closed!
theorem exploit_alloc_slow_gs296_write_neg : let badAlloc : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [ 0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05
                         , 0x65, 0x48, 0xC7, 0x04, 0x25, 0x28, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00
                         , 0x5D, 0xC3 ]
      , relocs := [] }
    checkStubTemplate badAlloc = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badAlloc]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R5 GPT-A #1 Positive 11: Real `checkX64ElfStage3 = true` accepted ELF at non-BMI2 `x86_64_v1_base`
-- with concrete `execX64ElfN` execution of grounded `rt_alloc_slow` (advancing `r12` by 32) AND
-- concrete `TerminalSyscallTrace` execution of grounded `rt_div_zero` (`write(2, "div0\n")` + `exit_group(1)`)!
theorem contract_satisfiable_stage3_pos :
    let hw : CpuFeatures := { hasPopcnt := false, hasBmi1 := false, hasBmi2 := false }
    ∃ img x64Mir symTbl dataSpec routeTable R P wits,
      parseElf64Packed img.elfBT = some img ∧
      checkX64ElfStage3 img.elfBT x64Mir symTbl dataSpec none ["xa-cli-main"] CpuFeatures.baseline wits = true ∧
      X64RuntimeContract img symTbl.launcherInfo dataSpec none routeTable symTbl.bmi2FlagVA symTbl.buildIndex.findRuntimeStubVA hw R P ∧
      (∃ stub ∈ symTbl.runtimeStubs, stub.sym = "rt_alloc_slow" ∧
        ∃ sEntry st0 st1 io,
          R.helperOutcome "rt_alloc_slow" [Val64.defined 32#64] st0 = .returning st1 io ∧
          HelperMachineExec img hw "rt_alloc_slow" stub.codeVA sEntry (.returning st1 io) ∧
          (st1.regs Reg64.rax).val = (st0.regs Reg64.r12).val ∧
          (st1.regs Reg64.r12).val = (st0.regs Reg64.r12).val + 32#64) ∧
      (∃ stub ∈ symTbl.runtimeStubs, stub.sym = "rt_div_zero" ∧
        ∃ sEntry st0 diagIo,
          R.helperOutcome "rt_div_zero" [] st0 = .terminalTrap 1 diagIo ∧
          HelperMachineExec img hw "rt_div_zero" stub.codeVA sEntry (.terminalTrap 1 diagIo) ∧
          ∀ e ∈ diagIo, e.origin = .trapDiag ∧ e.fd = 2) :=
  X64RuntimeContract_satisfiable_stage3 { hasPopcnt := false, hasBmi1 := false, hasBmi2 := false }

/-! ### 8E. Round-6 Adversarial Exploit Regressions (Gemini 5H/2M/2L + Claude 1H/3M/3L + GPT #1/#2/#3) -/

-- R6-1 (GPT #1): `rt_x64_wr_slow` jumping into a trailing alignment NOP (`[0xEB, 1, 0xC3, 0x90]`)
-- MUST be rejected because `offMap` is built strictly over `bodyInsns` after stripping trailing NOPs!
theorem exploit_wr_slow_jmp_to_trailing_nop_neg : let badWr : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64, expectedBytes := [0xEB, 0x01, 0xC3, 0x90] }
    checkStubTemplate badWr = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badWr]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-2 (Gemini H1 + Claude H-1): `rt_div_zero` executing `pop rax; jmp rax; jmp rt_fatal_exit`
-- MUST be rejected because `.jmpReg _` is unconditionally forbidden across ALL Tier-1 stubs!
theorem exploit_div_zero_pop_jmp_reg_neg : let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64, expectedBytes := [0x58, 0xFF, 0xE0, 0xE9, 0x68, 0x00, 0x00,
      0x00], relocs := [{ byteOff := 4, targetSym := "rt_fatal_exit" }] }
    checkStubTemplate badDiv0 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-3 (Gemini H1 + Claude H-1): `rt_div_zero` jumping to returning `rt_x64_wr_slow` before a dead
-- `jmp rt_fatal_exit` MUST be rejected because EVERY relocated `.jmpRel32` in `.trapNoReturn` must
-- target `isNoReturnRuntimeSym`!
theorem exploit_div_zero_jmp_returning_stub_neg : let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64, expectedBytes := [0xE9, 0x05, 0x00, 0x00, 0x00, 0xE9, 0x66, 0x00,
      0x00, 0x00], relocs := [ { byteOff := 1, targetSym := "rt_x64_wr_slow" },
      { byteOff := 6, targetSym := "rt_fatal_exit" } ] }
    let wrStub : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x40018A#64, expectedBytes := witWrSlowBytes }
    checkStubTemplate badDiv0 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0, wrStub]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-4 (Gemini H1 + Claude H-1): `rt_div_zero` writing `gs:[296]` (`jit_exp`) before `jmp rt_fatal_exit`
-- MUST be rejected across ALL Tier-1 stubs!
theorem exploit_div_zero_gs296_write_neg : let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64
      , expectedBytes := encSeq [.gsStoreImm64 296#32 1#32] ++ [0xE9, 0x5E, 0x00, 0x00, 0x00]
      , relocs := [{ byteOff := 14, targetSym := "rt_fatal_exit" }] }
    checkStubTemplate badDiv0 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-5 (Gemini H1): Unknown Tier-1 leaf stub executing `jmp rax; ret` (`FF E0 C3`) MUST be rejected!
theorem exploit_unknown_tier1_leaf_jmp_reg_neg : let badLeaf : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0xFF, 0xE0, 0xC3] }
    checkStubTemplate badLeaf = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badLeaf]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-6 (Gemini H2 + Claude H-1): Tier-2 `rt_fatal_exit` with leading `ret` (`0xC3`) before `exit_group(1); ud2`
-- MUST be rejected because ZERO `.retInst` may precede `exit_group(1)`!
theorem exploit_fatal_exit_leading_ret_neg : let badFatal : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x4001F0#64
      , expectedBytes := [0xC3, 0xB8, 0xE7, 0x00, 0x00, 0x00, 0xBF, 0x01, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x0F, 0x0B] }
    checkStubTemplate badFatal = false := by decide +kernel

-- R6-7 (Gemini H2 + Claude H-1 + GPT H2): Tier-2 `rt_fatal_exit` jumping over `exit_group(1)` to a
-- trailing `nop; xor eax, eax; ret` (clearing `afterSyscall` so `syscall; nop*; ret` does not mask it)
-- MUST be rejected because every pre-`exit_group(1)` branch must satisfy `maxPreEgBranch <= egSetupOff`!
theorem exploit_fatal_exit_jmp_over_exit_group_neg : let badFatal : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x4001F0#64
      , expectedBytes := [0xEB, 0x0C, 0xB8, 0xE7, 0x00, 0x00, 0x00, 0xBF, 0x01, 0x00, 0x00, 0x00,
                          0x0F, 0x05, 0x90, 0x31, 0xC0, 0xC3] }
    checkStubTemplate badFatal = false := by decide +kernel

-- R6-8 (Gemini H3 + Claude M-2 + GPT #2): Tier-2 `rt_alloc_slow` attempting to mask an unrelocated
-- `0xE8` `call rel32` behind `48 B0 45` OR a real Tier-1 `add rax, 0x45` (`48 83 C0 45`) MUST be rejected!
theorem exploit_tier2_rbp_disp8_mask_call_neg : let bad1 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x48, 0xB0, 0x45, 0xE8, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    let bad2 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x48, 0x83, 0xC0, 0x45, 0xE8, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    checkStubTemplate bad1 = false ∧ checkStubTemplate bad2 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [bad1]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-9 (Gemini H3 + Claude M-2 + GPT #2): Tier-2 `rt_alloc_slow` attempting to mask an unrelocated
-- `0xE9` `jmp rel32` behind `B0 74` OR a real Tier-1 `add rax, 0x74` (`48 83 C0 74`) MUST be rejected!
theorem exploit_tier2_jcc8_mask_jmp_neg : let bad1 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0xB0, 0x74, 0xE9, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    let bad2 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x48, 0x83, 0xC0, 0x74, 0xE9, 0x31, 0xFF, 0xFF, 0xFF, 0x5D, 0xC3] }
    let bad3 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x48, 0x83, 0xC0, 0x74, 0xE9, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    checkStubTemplate bad1 = false ∧ checkStubTemplate bad2 = false ∧ checkStubTemplate bad3 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [bad1]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-10 (Gemini H3 + GPT #3): Tier-2 `rt_alloc_slow` with unrelocated REX `0x4D` RIP-relative `lea`
-- (`4D 8D 05 00 00 00 00`) MUST be rejected!
theorem exploit_tier2_lea_rip_rex4d_neg : let bad : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x4D, 0x8D, 0x05, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    checkStubTemplate bad = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [bad]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-11 (Gemini H3 + GPT #3): Tier-2 `rt_alloc_slow` with indirect RIP-relative `call [rip+0]` (`FF 15`)
-- MUST fail closed in `decodeTier2Step`!
theorem exploit_tier2_indirect_rip_call_ff15_neg : let bad : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0xFF, 0x15, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    checkStubTemplate bad = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [bad]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-12 (Gemini H4 + Claude M-1): Tier-2 `rt_alloc_slow` with 8-bit `gs:[296]` byte stores
-- (`65 88 04 25 28 01 00 00` and `65 C6 04 25 28 01 00 00 01`) MUST fail closed!
theorem exploit_tier2_gs296_byte_store_neg : let bad1 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x88, 0x04, 0x25, 0x28, 0x01, 0x00, 0x00, 0x5D, 0xC3] }
    let bad2 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0xC6, 0x04, 0x25, 0x28, 0x01, 0x00, 0x00, 0x01, 0x5D, 0xC3] }
    checkStubTemplate bad1 = false ∧ checkStubTemplate bad2 = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [bad1]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R6-13 (Gemini H4 + Claude M-1): Tier-2 `rt_alloc_slow` with REX `0x41` (`65 41 C7 04 25 28 01 ...`)
-- AND non-canonical SIB `0x65` (`65 48 C7 04 65 28 01 ...`) `gs:[296]` writes MUST fail closed!
theorem exploit_tier2_gs296_sib65_and_rex41_neg : let badRex41 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x41, 0xC7, 0x04, 0x25, 0x28, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    let badSib65 : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x48, 0xC7, 0x04, 0x65, 0x28, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    checkStubTemplate badRex41 = false /\ checkStubTemplate badSib65 = false := by decide +kernel

-- R6-14 (Gemini H4 + Claude M-1): Tier-2 `rt_alloc_slow` with misaligned `gs:[300]` overlapping `[296, 312)`,
-- `moffs` store (`65 48 A3 ...`), and register-indirect `gs:[rbx]` (`65 48 89 03`) MUST ALL fail closed!
theorem exploit_tier2_gs300_misaligned_and_moffs_and_indirect_neg : let badMisaligned : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x48, 0x89, 0x04, 0x25, 0x2C, 0x01, 0x00, 0x00, 0x5D, 0xC3] }
    let badMoffs : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x48, 0xA3, 0x28, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x5D, 0xC3] }
    let badIndirect : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x0F, 0x05, 0x65, 0x48, 0x89, 0x03, 0x5D, 0xC3] }
    checkStubTemplate badMisaligned = false ∧
    checkStubTemplate badMoffs = false ∧
    checkStubTemplate badIndirect = false := by decide +kernel

-- R6-15 (Gemini H5): `rt_str_alloc = [0x0F, 0x05, 0xC3]` called from framed 16B-aligned `xa_init_program`
-- MUST be rejected because `rt_str_alloc` now defaults fail-closed to `.tier1Decoded` (and `syscall; ret` is forbidden)!
theorem exploit_init_str_alloc_syscall_ret_neg : let badStrAlloc : GroundedRuntimeStub :=
      { sym := "rt_str_alloc", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0xC3] }
    (lookupRuntimeTemplate "rt_str_alloc").tier = .tier1Decoded ∧
    checkStubTemplate badStrAlloc = false ∧
    runInitCheck
      [ .pushReg Reg64.rbp, .movRR64 Reg64.rbp Reg64.rsp
      , .callRel32 0x17#32, .popReg Reg64.rbp, .ret ] [badStrAlloc] = false := by dsimp only; refine And.intro rfl (And.intro (by decide +kernel) ?_); rw [runInitCheck_fast_eq (hNoCCV := rfl)]; exact fastStage3_false_of_extra_head _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R6-16 (Gemini H5): Invented symbol `rt_str_pwn = [0x0F, 0x05, 0xC3]` MUST be rejected because
-- `isKnownTier2LeafSym` is a closed exact set with ZERO open prefix wildcards!
theorem exploit_invented_rt_str_pwn_rx_bypass_neg : let badPwn : GroundedRuntimeStub :=
      { sym := "rt_str_pwn", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0xC3] }
    (lookupRuntimeTemplate "rt_str_pwn").tier = .tier1Decoded ∧
    checkStubTemplate badPwn = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badPwn]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

/-! ### 8F. Round-7 Adversarial Exploit Regressions (Gemini 3H/1M/2L + Claude 2H/2M/3L + GPT 4H/6M/1L) -/

-- R7-1 (Gemini H1): `rt_x64_wr_slow` with a relocated intra-stub `.jmpRel32` landing mid-instruction
-- inside a 10-byte `movabs rax, imm64` (`48 B8 ...`) MUST be rejected!
theorem exploit_wr_slow_mid_insn_reloc_neg : let badWr : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64
      , expectedBytes := [0xE9, 0x01, 0x00, 0x00, 0x00,
                          0x48, 0xB8, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0xC3]
      , relocs := [{ byteOff := 1, targetSym := "wr_mid_lbl" }] }
    checkStubTemplate badWr = false ∧
    runSingleFn [.inst .ret] [.ret]
      (extraLabels := [("wr_mid_lbl", 0x400186#64)]) (stubs := [badWr]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R7-2 (Gemini H1 + GPT H1): `rt_x64_wr_slow` ending with an external relocated `.jmpRel32`
-- tail-jumping to `rt_freeze_noop` (`0x400170`) MUST be rejected!
theorem exploit_wr_slow_ext_tail_jmp_neg : let badWr : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64
      , expectedBytes := [0xE9, 0xEB, 0xFF, 0xFF, 0xFF]
      , relocs := [{ byteOff := 1, targetSym := "rt_freeze_noop" }] }
    checkStubTemplate badWr = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badWr]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R7-3 (Gemini H1 + Claude L-2): `m4b_detect_sse42` jumping via a relocated `.jmpRel32` into its
-- post-`ret` 29-byte ASCII literal tail (`"ALIEN_NO_SSE42=ALIEN_NO_AVX2="`) OR carrying a tampered
-- printable-ASCII tail MUST be rejected!
theorem exploit_m4b_sse42_ascii_tail_jmp_neg : let tailBytes : List UInt8 :=
      [ 0x41, 0x4C, 0x49, 0x45, 0x4E, 0x5F, 0x4E, 0x4F, 0x5F, 0x53, 0x53, 0x45, 0x34, 0x32, 0x3D
      , 0x41, 0x4C, 0x49, 0x45, 0x4E, 0x5F, 0x4E, 0x4F, 0x5F, 0x41, 0x56, 0x58, 0x32, 0x3D ]
    let badJmpTail : GroundedRuntimeStub :=
      { sym := "m4b_detect_sse42", codeVA := 0x400180#64
      , expectedBytes := [0xE9, 0x01, 0x00, 0x00, 0x00, 0xC3] ++ tailBytes
      , relocs := [{ byteOff := 1, targetSym := "sse42_tail_lbl" }] }
    let badTamperTail : GroundedRuntimeStub :=
      { sym := "m4b_detect_sse42", codeVA := 0x400180#64, expectedBytes := [0x31, 0xC0, 0xC3, 0x50, 0x58, 0x41, 0x42] }
    checkStubTemplate badJmpTail = false /\ checkStubTemplate badTamperTail = false := by decide +kernel

-- R7-4 (Gemini H1 + Claude H-2): Tier-2 `rt_alloc_slow` calling mid-instruction inside its own
-- `movabs rax, imm64` OR calling a non-entry mid-stub offset of another stub MUST be rejected!
theorem exploit_tier2_mid_insn_movabs_call_neg : let badIntra : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0xE8, 0x01, 0x00, 0x00, 0x00,
                          0x48, 0xB8, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x5D, 0xC3]
      , relocs := [{ byteOff := 5, targetSym := "alloc_mid_lbl" }] }
    let badCross : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64, expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0xE8, 0xF0, 0xFF, 0xFF,
      0xFF, 0x5D, 0xC3], relocs := [{ byteOff := 5, targetSym := "mid_emit_lbl" }] }
    checkStubTemplate badIntra = false ∧
    runSingleFn [.inst .ret] [.ret]
      (extraLabels := [("mid_emit_lbl", 0x400179#64)]) (stubs := [badCross]) = false := by dsimp only; rw [runSingleFn_false_of_bad_stub (hNoCCV := rfl) (hBad := by decide +kernel)]; decide +kernel

-- R7-5 (Claude H-2 + GPT H1): Shadowing a code/no-return stub name (`rt_fatal_exit`) inside
-- `symTbl.labels` OR targeting a fake non-stub label `rt_err_notfn` pointing to returning
-- `rt_freeze_noop` (`0x400170`) MUST be rejected fail-closed!
theorem exploit_label_shadow_noreturn_stub_neg : let divToFakeNoRet : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64
      , expectedBytes := [0xE9, 0xEB, 0xFF, 0xFF, 0xFF]
      , relocs := [{ byteOff := 1, targetSym := "rt_err_notfn" }] }
    runSingleFn [.inst .ret] [.ret]
      (extraLabels := [("rt_fatal_exit", 0x400170#64)]) = false ∧
    runSingleFn [.inst .ret] [.ret]
      (extraLabels := [("rt_err_notfn", 0x400170#64)]) (stubs := [divToFakeNoRet]) = false := by dsimp only; rw [runSingleFn_fast_eq (hNoCCV := rfl)]; decide +kernel

-- R7-6 (Gemini H2 + Claude H-1 + GPT H2): Tier-2 `rt_fatal_exit` jumping past `mov eax, 231`
-- directly onto `mov edi, 1; syscall` MUST be rejected because `maxPreEgBranch > egSetupOff`!
theorem exploit_fatal_exit_jmp_to_mov_edi_ret_neg : let badFatal : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x4001F0#64
      , expectedBytes := [0xEB, 0x05, 0xB8, 0xE7, 0x00, 0x00, 0x00,
                          0xBF, 0x01, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x0F, 0x0B] }
    checkStubTemplate badFatal = false := by decide +kernel

-- R7-7 (Gemini H2 + GPT H2): Tier-2 `rt_fatal_exit` zeroing `edi` and jumping past `mov edi, 1`
-- directly onto `mov eax, 231; syscall` (`exit_group(0)` fake success!) MUST be rejected!
theorem exploit_fatal_exit_skip_mov_edi_exit0_neg : let badFatal : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x4001F0#64
      , expectedBytes := [0x31, 0xFF, 0xEB, 0x05, 0xBF, 0x01, 0x00, 0x00, 0x00,
                          0xB8, 0xE7, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x0F, 0x0B] }
    checkStubTemplate badFatal = false := by decide +kernel

-- R7-8 (Gemini H3): `rt_err_arity_clo` MUST be classified `.trapNoReturn` in `lookupRuntimeTemplate`
-- (matching `isNoReturnRuntimeSym`), so a returning `rt_err_arity_clo` and a `rt_div_zero` jumping
-- to a returning `rt_err_arity_clo` MUST BOTH be rejected!
theorem exploit_div_zero_to_returning_arity_clo_neg : let badArityClo : GroundedRuntimeStub :=
      { sym := "rt_err_arity_clo", codeVA := 0x400190#64, expectedBytes := [0x31, 0xC0, 0xC3] }
    let badDiv0 : GroundedRuntimeStub :=
      { sym := "rt_div_zero", codeVA := 0x400180#64
      , expectedBytes := [0xE9, 0x0B, 0x00, 0x00, 0x00]
      , relocs := [{ byteOff := 1, targetSym := "rt_err_arity_clo" }] }
    (lookupRuntimeTemplate "rt_err_arity_clo").role = .trapNoReturn ∧
    isNoReturnRuntimeSym "rt_err_arity_clo" = true ∧
    checkStubTemplate badArityClo = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [badDiv0, badArityClo]) = false := by dsimp only; refine And.intro rfl (And.intro rfl (And.intro (by decide +kernel) ?_)); rw [runSingleFn_fast_eq (hNoCCV := rfl)]; exact fastStage3_false_of_extra2_bad _ _ _ _ _ _ _ _ _ _ _ _ (by decide +kernel)

-- R7-9 (GPT H4): Framed Tier-2 `rt_alloc_slow` (and Tier-1 leaf) carrying an unused decoy
-- `GroundedReloc` not matched 1-to-1 by a real `call`/`jmp`/`lea` MUST be rejected!
theorem exploit_framed_unused_reloc_decoy_neg : let badFramed : GroundedRuntimeStub :=
      { sym := "rt_alloc_slow", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x5D, 0xC3]
      , relocs := [{ byteOff := 1, targetSym := "rt_d_msg_div0" }] }
    let badTier1 : GroundedRuntimeStub :=
      { sym := "rt_x64_wr_slow", codeVA := 0x400180#64
      , expectedBytes := [0x4D, 0x31, 0xD2, 0x90, 0x90, 0xC3]
      , relocs := [{ byteOff := 1, targetSym := "rt_d_msg_div0" }] }
    checkStubTemplate badFramed = false /\ checkStubTemplate badTier1 = false := by decide +kernel

-- R7-10 (GPT M1): Tier-2 architectural validation MUST reject `LOCK` (`0xF0`) with register
-- destination (`mod = 3`, `#UD`), `PMOVMSKB` (`66 0F D7`) with memory operand (`mod != 3`, `#UD`),
-- and invalid SSE2 mandatory-prefix / opcode combinations (`F2 0F 6F`)!
theorem exploit_tier2_lock_mod3_and_pmovmskb_mem_neg : let badLockCmpxchg : List UInt8 := [0xF0, 0x48, 0x0F, 0xB1, 0xC8]
    let badLockXchg    : List UInt8 := [0xF0, 0x48, 0x87, 0xC8]
    let badPmovmskbMem : List UInt8 := [0x66, 0x0F, 0xD7, 0x00]
    let badSsePrefix   : List UInt8 := [0xF2, 0x0F, 0x6F, 0xC0]
    let okPunpcklbw    : List UInt8 := [0x66, 0x0F, 0x60, 0xC0]
    let badPunpckF2    : List UInt8 := [0xF2, 0x0F, 0x60, 0xC0]
    let badPunpckF3    : List UInt8 := [0xF3, 0x0F, 0x60, 0xC0]
    let badStub : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64, expectedBytes := badPmovmskbMem ++ [0xC3] }
    let okMmapLeaf : GroundedRuntimeStub :=
      { sym := "rt_w1s_mmap_or_drain", codeVA := 0x400180#64, expectedBytes := okPunpcklbw ++ [0xC3] }
    let badMmapLeaf : GroundedRuntimeStub :=
      { sym := "rt_w1s_mmap_or_drain", codeVA := 0x400180#64, expectedBytes := badPunpckF2 ++ [0xC3] }
    let okOldPfStep : GroundedRuntimeStub :=
      { sym := "rt_w1s_old_pf_step", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x3B, 0x75, 0xE8, 0xC3] } -- cmp rsi, [rbp-0x18]; ret
    let badOldPfStep : GroundedRuntimeStub :=
      { sym := "rt_w1s_old_pf_step", codeVA := 0x400180#64
      , expectedBytes := [0x50, 0xC3] } -- unbalanced push rax; ret
    let okMinorFastLoop : GroundedRuntimeStub :=
      { sym := "rt_w1s_gc_scan_minor_fast_loop", codeVA := 0x400180#64
      , expectedBytes := [0xF3, 0x0F, 0x6F, 0x06, 0xC3] } -- movdqu xmm0, [rsi]; ret
    let badMinorFastLoop : GroundedRuntimeStub :=
      { sym := "rt_w1s_gc_scan_minor_fast_loop", codeVA := 0x400180#64
      , expectedBytes := [0xF0, 0x48, 0x0F, 0xB1, 0xCF, 0xC3] } -- #UD lock cmpxchg rdi, rcx (mod=3); ret
    decodeTier2Step badLockCmpxchg = none ∧
    decodeTier2Step badLockXchg = none ∧
    decodeTier2Step badPmovmskbMem = none ∧
    decodeTier2Step badSsePrefix = none ∧
    decodeTier2Step okPunpcklbw = some (.normal, 4) ∧
    decodeTier2Step badPunpckF2 = none ∧
    decodeTier2Step badPunpckF3 = none ∧
    (lookupRuntimeTemplate "rt_w1s_mmap_or_drain").tier = .tier2Contracted ∧
    (lookupRuntimeTemplate "rt_w1s_old_map_to").tier = .tier2Contracted ∧
    (lookupRuntimeTemplate "rt_w1s_old_pf_step").tier = .tier2Contracted ∧
    (lookupRuntimeTemplate "rt_w1s_gc_scan_minor_fast_loop").tier = .tier2Contracted ∧
    (lookupRuntimeTemplate "rt_w1s_bogus_unknown").tier = .tier1Decoded ∧
    checkStubTemplate badStub = false ∧
    checkStubTemplate okMmapLeaf = true ∧
    checkStubTemplate badMmapLeaf = false ∧
    checkStubTemplate okOldPfStep = true ∧
    checkStubTemplate badOldPfStep = false ∧
    checkStubTemplate okMinorFastLoop = true ∧
    checkStubTemplate badMinorFastLoop = false ∧
    encodeInstRaw (.shiftRI64_1 .shl Reg64.rax) = [0x48, 0xD1, 0xE0] ∧
    encodeInstRaw (.shiftRI64_1 .shr Reg64.rax) = [0x48, 0xD1, 0xE8] ∧
    And (encodeInstRaw (.shiftRI64_1 .sar Reg64.rax) = [0x48, 0xD1, 0xF8])
    (let okGcRingTrim : GroundedRuntimeStub :=
       { sym := "rt_w1s_gc_ring_trim", codeVA := 0x400180#64, expectedBytes := [0x48, 0x3B, 0x75, 0xE8, 0xC3] }
     let badGcRingTrim : GroundedRuntimeStub :=
       { sym := "rt_w1s_gc_ring_trim", codeVA := 0x400180#64, expectedBytes := [0x50, 0xC3] }
     let okRingTrimOne : GroundedRuntimeStub :=
       { sym := "rt_w1s_ring_trim_one", codeVA := 0x400180#64, expectedBytes := [0x48, 0x3B, 0x75, 0xE8, 0xC3] }
     let badRingTrimOne : GroundedRuntimeStub :=
       { sym := "rt_w1s_ring_trim_one", codeVA := 0x400180#64, expectedBytes := [0x50, 0xC3] }
     let okSlabPoolNoar : GroundedRuntimeStub :=
       { sym := "rt_w1s_slab_pool_op_noar", codeVA := 0x400180#64, expectedBytes := [0x48, 0x3B, 0x75, 0xE8, 0xC3] }
     let badSlabPoolNoar : GroundedRuntimeStub :=
       { sym := "rt_w1s_slab_pool_op_noar", codeVA := 0x400180#64, expectedBytes := [0x50, 0xC3] }
     And ((lookupRuntimeTemplate "rt_w1s_gc_ring_trim").tier = .tier2Contracted)
     (And ((lookupRuntimeTemplate "rt_w1s_ring_trim_one").tier = .tier2Contracted)
     (And ((lookupRuntimeTemplate "rt_w1s_slab_pool_op_noar").tier = .tier2Contracted)
     (And (checkStubTemplate okGcRingTrim = true)
     (And (checkStubTemplate badGcRingTrim = false)
     (And (checkStubTemplate okRingTrimOne = true)
     (And (checkStubTemplate badRingTrimOne = false)
     (And (checkStubTemplate okSlabPoolNoar = true)
          (checkStubTemplate badSlabPoolNoar = false))))))))) := by decide +kernel

-- R7-11 (Claude M-1): Stack-imbalance and return-address-overwrite gadgets (`push rax; ret`,
-- `push r11; ret`, `add rsp, 8; ret`, and `mov [rsp], rax; ret`) MUST ALL be rejected on both
-- Tier-1 and Tier-2 returning stubs!
theorem exploit_stack_push_ret_and_add_rsp_ret_neg : let badPushRax : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x50, 0xC3] }
    let badPushR11 : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x41, 0x53, 0xC3] }
    let badAddRsp8 : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x48, 0x83, 0xC4, 0x08, 0xC3] }
    let badWrRetAddr : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x48, 0x89, 0x04, 0x24, 0xC3] }
    let badTier2Push : GroundedRuntimeStub :=
      { sym := "rt_f64_box", codeVA := 0x400180#64, expectedBytes := [0x50, 0xC3] }
    checkStubTemplate badPushRax = false ∧
    checkStubTemplate badPushR11 = false ∧
    checkStubTemplate badAddRsp8 = false ∧
    checkStubTemplate badWrRetAddr = false ∧
    checkStubTemplate badTier2Push = false := by decide +kernel

-- R7-12 (Claude M-2 + L-1 + Gemini L1): `rt_call_clo_vec` jumping mid-instruction into `rt_call_clo`
-- (offset `+1` of `mov rax, rdi; ret`) AND Tier-2 `syscall; nop+; ret` MUST BOTH be rejected!
theorem exploit_call_clo_vec_mid_insn_jmp_and_syscall_nop_ret_neg : let callClo : GroundedRuntimeStub :=
      { sym := "rt_call_clo", codeVA := 0x4001A0#64, expectedBytes := [0x48, 0x89, 0xF8, 0xC3] }
    let badCallCloVec : GroundedRuntimeStub :=
      { sym := "rt_call_clo_vec", codeVA := 0x4001B0#64, expectedBytes := [0xE9, 0xEC, 0xFF, 0xFF, 0xFF] }
    let badSysNopRet1 : GroundedRuntimeStub :=
      { sym := "rt_write_all", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0x90, 0xC3] }
    let badSysNopRet2 : GroundedRuntimeStub :=
      { sym := "rt_write_all", codeVA := 0x400180#64, expectedBytes := [0x0F, 0x05, 0x90, 0x90, 0xC3] }
    checkStubTemplate badCallCloVec elfBaseVA (elfBaseVA + 0x1000000)
      (some (0x4001A0, #[true, false, false, true])) = false ∧
    runSingleFn [.inst .ret] [.ret] (stubs := [callClo, badCallCloVec]) = false ∧
    checkStubTemplate badSysNopRet1 = false ∧
    checkStubTemplate badSysNopRet2 = false := by decide +kernel

-- R8-1 (Gemini H1 + GPT H1): Negative stack depth underflow gadgets (`pop rax; push r11; ret`,
-- `add rsp, 8; push rax; ret`, and `mov rbp, rsp; leave; push rax; ret`) that clobber the
-- caller's return address slot before rebalancing to `depth = 0` MUST ALL be rejected!
theorem exploit_stack_neg_depth_pop_push_and_add_push_neg : let badPopPush : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x58, 0x41, 0x53, 0xC3] }
    let badAddPush : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x48, 0x83, 0xC4, 0x08, 0x50, 0xC3] }
    let badLeavePush : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x48, 0x89, 0xE5, 0xC9, 0x50, 0xC3] }
    checkStubTemplate badPopPush = false ∧
    checkStubTemplate badAddPush = false ∧
    checkStubTemplate badLeavePush = false := by decide +kernel

-- R8-2 (Gemini H1 + Claude M2 + GPT H2): Unbalanced external tail jumps and conditional branches
-- (`push rax; jmp rt_freeze_noop`, `add rsp, 8; jmp rt_freeze_noop`, and `push rax; je rt_freeze_noop;
-- pop rax; ret`) targeting a RETURNING stub MUST ALL be rejected!
theorem exploit_stack_unbalanced_tail_jmp_and_jcc_neg : let badPushTailJmp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x50, 0xE9, 0xEA, 0xFF, 0xFF, 0xFF]
      , relocs := [{ byteOff := 2, targetSym := "rt_freeze_noop" }] }
    let badAddTailJmp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x48, 0x83, 0xC4, 0x08, 0xE9, 0xE7, 0xFF,
      0xFF, 0xFF], relocs := [{ byteOff := 5, targetSym := "rt_freeze_noop" }] }
    let badUnbalExtJcc : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x50, 0x0F, 0x84, 0xE9, 0xFF, 0xFF, 0xFF, 0x58, 0xC3] }
    checkStubTemplate badPushTailJmp = false ∧
    checkStubTemplate badAddTailJmp = false ∧
    checkStubTemplate badUnbalExtJcc elfBaseVA (elfBaseVA + 0x1000000) none
      (fun va => va == 0x400170) (fun _ => true) (fun sym _ => isNoReturnRuntimeSym sym)
      (fun _ => false) = false := by decide +kernel

-- R8-3 (Gemini H2 + Claude M1 + GPT H1/H3): Indexed `[rsp+idx]` SIB stores (`push rbx; mov [rsp+rax], rcx;
-- pop rbx; ret`), SSE2 disp32 `[rsp+0x10]` (`movdqu`), indexed SSE2 `[rsp+rcx]` (`movdqu`), and
-- SSE2 `[rbp+8]` return-slot stores (`movsd [rbp+8], xmm0`) MUST ALL be rejected!
theorem exploit_stack_write_rsp_sib_and_sse2_rbp_disp32_neg : let badTier1Sib : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x53, 0x48, 0x89, 0x0C, 0x04, 0x5B, 0xC3] }
    let badSseDisp32 : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x83, 0xEC, 0x10, 0xF3, 0x0F, 0x7F, 0x84, 0x24,
                          0x10, 0x00, 0x00, 0x00, 0x48, 0x83, 0xC4, 0x10, 0xC3] }
    let badSseRspSib : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64
      , expectedBytes := [0x53, 0xF3, 0x0F, 0x7F, 0x04, 0x0C, 0x5B, 0xC3] }
    let badSseRbpRet : GroundedRuntimeStub :=
      { sym := "rt_f64_box", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0xF2, 0x0F, 0x11, 0x45, 0x08, 0x5D, 0xC3] }
    checkStubTemplate badTier1Sib = false ∧
    checkStubTemplate badSseDisp32 = false ∧
    checkStubTemplate badSseRspSib = false ∧
    checkStubTemplate badSseRbpRet = false := by decide +kernel

-- R8-4 (Gemini H2 + Claude M1 + GPT H3): Tier-2 `LOCK` memory/register writes to `[rsp]`/`rsp`
-- (`lock xchg [rsp], rax; ret`, `lock xadd [rax], rsp; ret`) AND Tier-2 GPR-writing SSE2/bit-op
-- `rsp` clobbers (`pmovmskb esp, xmm0; ret`, `tzcnt esp, eax; ret`) MUST ALL be rejected!
theorem exploit_tier2_lock_and_gpr_rsp_clobber_neg : let badLockXchgRsp : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64, expectedBytes := [0xF0, 0x48, 0x87, 0x04, 0x24, 0xC3] }
    let badLockXaddRsp : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64, expectedBytes := [0xF0, 0x48, 0x0F, 0xC1, 0x20, 0xC3] }
    let badPmovmskbEsp : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64, expectedBytes := [0x66, 0x0F, 0xD7, 0xE0, 0xC3] }
    let badTzcntEsp : GroundedRuntimeStub :=
      { sym := "rt_w1x_find_byte_sse", codeVA := 0x400180#64, expectedBytes := [0xF3, 0x0F, 0xBC, 0xE0, 0xC3] }
    checkStubTemplate badLockXchgRsp = false ∧
    checkStubTemplate badLockXaddRsp = false ∧
    checkStubTemplate badPmovmskbEsp = false ∧
    checkStubTemplate badTzcntEsp = false := by decide +kernel

-- R8-5 (Claude Probe C + Probe L + LOW-1 + GPT H2/M4): Balanced, fully reachable non-zero intra-stub
-- `nop; call $+5; mov rax, rdi; ret` (Tier-1 & Tier-2, ONLY caught by the `tgtVA == stubLo` guard!)
-- AND reachable `mov eax, 231` with a conditional branch directly into `syscall` (`test rsi, rsi;
-- je +13; push rax; test rdi, rdi; jne +5; mov eax, 231; syscall; xor eax, eax; ret`, where every
-- instruction is reachable and ONLY `!isBranchTgt.getD idx false` catches it!) MUST ALL be rejected!
theorem exploit_stack_cfg_intra_call_and_jmp_to_syscall_neg : let badIntraCallT1 : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64, expectedBytes := [0x90, 0xE8, 0x00, 0x00, 0x00, 0x00, 0x48,
      0x89, 0xF8, 0xC3], relocs := [{ byteOff := 2, targetSym := "__loc_6" }] }
    let badIntraCallT2 : GroundedRuntimeStub :=
      { sym := "rt_f64_box", codeVA := 0x400180#64, expectedBytes := [0x90, 0xE8, 0x00, 0x00, 0x00, 0x00, 0x48, 0x89,
      0xF8, 0xC3], relocs := [{ byteOff := 2, targetSym := "__loc_6" }] }
    let badJccToSyscallReachable : GroundedRuntimeStub :=
      { sym := "rt_write_all", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x85, 0xF6, 0x74, 0x0D, 0x50, 0x48, 0x85, 0xFF, 0x75, 0x05,
                          0xB8, 0xE7, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x31, 0xC0, 0xC3] }
    let badJmpToSyscall : GroundedRuntimeStub :=
      { sym := "rt_write_all", codeVA := 0x400180#64
      , expectedBytes := [0xB8, 0x27, 0x00, 0x00, 0x00, 0xEB, 0x05,
                          0xB8, 0xE7, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x50, 0xC3] }
    checkStubTemplate badIntraCallT1 = false ∧
    checkStubTemplate badIntraCallT2 = false ∧
    checkStubTemplate badJccToSyscallReachable = false ∧
    checkStubTemplate badJmpToSyscall = false := by decide +kernel

-- R8-6 (GPT H4): Tier-2 `.trapNoReturn` `rt_fatal_exit` executing an earlier `exit_group(0)`
-- syscall (`mov eax, 231; mov edi, 0; syscall`) before `mov eax, 231; mov edi, 1; syscall; ud2`
-- MUST be rejected, while canonical `witFatalExitBytes` (`write(2, ...); exit_group(1); ud2`) passes!
theorem exploit_trap_early_exit0_syscall_neg : let badEarlyExit0 : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x4001F0#64
      , expectedBytes := [0xB8, 0xE7, 0x00, 0x00, 0x00, 0xBF, 0x00, 0x00, 0x00, 0x00, 0x0F, 0x05,
                          0xB8, 0xE7, 0x00, 0x00, 0x00, 0xBF, 0x01, 0x00, 0x00, 0x00, 0x0F, 0x05, 0x0F, 0x0B] }
    let goodFatalExit : GroundedRuntimeStub :=
      { sym := "rt_fatal_exit", codeVA := 0x400110#64, expectedBytes := witFatalExitBytes }
    checkStubTemplate badEarlyExit0 = false ∧
    checkStubTemplate goodFatalExit = true := by decide +kernel

-- R9-1 (GPT H1/H2 + Claude LOW-2/LOW-3):
-- 1. Tier-1 indexed `[rbp+rcx+8]` SIB store (`push rbp; mov rbp, rsp; xor ecx, ecx;
--    mov [rbp+rcx+8], rax; pop rbp; ret`) MUST be rejected!
-- 2. CFG join merging tracked `rbp` (`.exact 0`) with clobbered `rbp` (`.none`) before `[rbp+0]`
--    return-slot store (`mov rbp, rsp; test rax, rax; je L; xor ebp, ebp; L: mov [rbp+0], rax; ret`)
--    MUST be rejected (via `FpState.conflict` fail-closed join)!
-- 3. Non-canonical positive mask `and rsp, 0x7F` (`push rbp; mov rbp, rsp; and rsp, 0x7F; push rax;
--    mov rsp, rbp; pop rbp; ret`) MUST be rejected, while canonical `and rsp, -16` (`0xF0`) passes!
theorem exploit_stack_rbp_sib_fp_join_and_bad_align_mask_neg : let badRbpSibT1 : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x31, 0xC9, 0x48, 0x89, 0x44, 0x0D, 0x08, 0x5D, 0xC3] }
    let badFpJoinErase : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x48, 0x85, 0xC0, 0x74, 0x02, 0x31, 0xED, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let badAlignPosMask : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x48, 0x83, 0xE4, 0x7F, 0x50, 0x48, 0x89, 0xEC, 0x5D, 0xC3] }
    let goodAlignNeg16 : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x55, 0x48, 0x89, 0xE5, 0x48, 0x83, 0xE4, 0xF0, 0x50, 0x48, 0x89, 0xEC, 0x5D, 0xC3] }
    checkStubTemplate badRbpSibT1 = false ∧
    checkStubTemplate badFpJoinErase = false ∧
    checkStubTemplate badAlignPosMask = false ∧
    checkStubTemplate goodAlignNeg16 = true := by decide +kernel

-- R10-1 (GPT M1):
-- 1. Identity write `mov rbp, rbp` preserves tracked `fp = .exact 0`, so
--    `mov rbp, rsp; mov rbp, rbp; mov [rbp+0], rax; ret` MUST be rejected (`= false`)!
-- 2. Conditional/non-identity write `cmove rbp, rcx` while tracking `fp = .exact 0` transitions
--    `fp` to `joinFpState (.exact 0) .none = .conflict`, so
--    `mov rbp, rsp; cmove rbp, rcx; mov [rbp+0], rax; ret` MUST be rejected (`= false`)!
-- 3. `pop rbp` while tracking `fp = .exact 0` transitions `fp` to `.conflict`, so
--    `mov rbp, rsp; push rbp; pop rbp; mov [rbp+0], rax; ret` MUST be rejected (`= false`)!
-- 4. `leave` (`0xC9`, architecturally `mov rsp, rbp; pop rbp`, Gemini R11 M1 / Claude R11 L1)
--    also transitions `fp` from `.exact f` to `.conflict`, so
--    `mov rbp, rsp; push rbp; mov rbp, rsp; leave; mov [rbp+0], rax; ret` MUST be rejected (`= false`)!
-- 5. Direct stack-derived `lea rbp, [rsp]` (`0x48 0x8D 0x2C 0x24`, Claude R11 L1) taints `fp`
--    to `.conflict`, so `lea rbp, [rsp]; mov [rbp+0], rax; ret` MUST be rejected (`= false`)!
-- 6. Positive control (Claude R11 L2): `mov rbp, rsp; push rax; mov rbp, rbp; mov rsp, rbp; ret`
--    MUST be accepted (`= true`), proving identity `mov rbp, rbp` preserves `.exact f`.
theorem exploit_stack_rbp_identity_and_cmov_clobber_neg : let badIdRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x48, 0x89, 0xED, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let badCmovRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x48, 0x0F, 0x44, 0xE9, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let badPopRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x55, 0x5D, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let badLeaveRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x55, 0x48, 0x89, 0xE5, 0xC9, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let badLeaRspRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x8D, 0x2C, 0x24, 0x48, 0x89, 0x45, 0x00, 0xC3] }
    let okIdRbp : GroundedRuntimeStub :=
      { sym := "rt_custom_leaf", codeVA := 0x400180#64
      , expectedBytes := [0x48, 0x89, 0xE5, 0x50, 0x48, 0x89, 0xED, 0x48, 0x89, 0xEC, 0xC3] }
    checkStubTemplate badIdRbp = false ∧
    checkStubTemplate badCmovRbp = false ∧
    checkStubTemplate badPopRbp = false ∧
    checkStubTemplate badLeaveRbp = false ∧
    checkStubTemplate badLeaRspRbp = false ∧
    checkStubTemplate okIdRbp = true := by decide +kernel

/-! ### 9. Kernel-Checked H1 Big-O Scaling Witnesses (`SafePrefixTree` & Multi-Size `checkX64MirFn` CFG Sweeps) -/

/-- Alternating raw/`.val` slot-0 straight-line rewrite sweep with slots `1..63` already set:
    strict worst-case `O(log 64)` per rewrite and `O(1)` `prefixLen` query. -/
theorem scale_alternating_slot0_sweep : let t0 := SafePrefixTree.ofIndices 64 (List.range 64)
    let t1 := t0.setSlot 0 false; let t2 := t1.setSlot 0 true
    t0.prefixLen == 64 && t1.prefixLen == 0 && t2.prefixLen == 64 := by decide +kernel

/-- Repeated straight-line `gs:[200]` publication sweep (`K` / `K - 1`) in `O(1)` per publish. -/
theorem scale_repeated_publish_sweep : let t := SafePrefixTree.ofIndices 64 (List.range 32)
    (checkTcStoreTransfer (.gsStoreImm64 200#32 32#32) 200 8 (.constNat 32 true) 0 15#4 t).isSome &&
    (checkTcStoreTransfer (.gsStoreImm64 200#32 31#32) 200 8 (.constNat 31 true) 32 15#4 t).isSome &&
    (checkTcStoreTransfer (.gsStoreImm64 200#32 33#32) 200 8 (.constNat 33 true) 31 15#4 t).isNone := by decide +kernel

/-- Wide-frame join Big-O scaling witness (L5): verifies lazy `.allFalse` subtree skipping
    and `SafePrefixTree.subset` across a 1024-slot wide extra-arg bank joined into a 64-slot
    target frame + full 64-slot `SafePrefixTree` subset rejection on a single missing slot. -/
theorem scale_wide_frame_join_sweep : let wideHave := SafePrefixTree.ofIndices 1024 (List.range 64)
    let wideReq := SafePrefixTree.ofIndices 1024 (List.range 64); let wideMiss := wideHave.setSlot 37 false
    let wideZero := SafePrefixTree.reset 1024; SafePrefixTree.subset wideZero wideHave &&
    SafePrefixTree.subset wideReq wideHave &&
    !SafePrefixTree.subset wideReq wideMiss &&
    wideHave.prefixLen == 64 &&
    wideMiss.prefixLen == 37 := by decide +kernel
private def buildCfgJoinTail : Nat → List X64Inst
  | 0     => [.ret]
  | k + 1 => let rel : BitVec 8 := if k == 0 then 0#8 else 2#8; .jccRel8 CondCode.ccE rel :: buildCfgJoinTail k

/-- Build and verify a genuine `numBlocks`-block non-trivial CFG join diamond/chain function
    end-to-end through `checkX64MirFn` (`NatMap` `O((I + E) log B)` lookup + `sortedNatSubset` joins).
    Block 0 sets flags via `cmp rax, rdi` and branches to block 2 (taken) & block 1 (fallthrough);
    each block `i ∈ [1, numBlocks - 3]` branches to `i + 2` (taken) & `i + 1` (fallthrough),
    creating real 2-predecessor CFG joins at blocks `2 .. numBlocks - 1` (`2 * (numBlocks - 1)` edges). -/
private def runCfgJoinScale (numBlocks : Nat) : Bool :=
  let ins : List X64Inst := .aluRR64 .cmp Reg64.rax Reg64.rdi :: buildCfgJoinTail (numBlocks - 1); let bs := encSeq ins
  let endVA := BitVec.ofNat 64 (0x4000C0 + bs.length)
  let blkPC (i : Nat) : BitVec 64 := if i == 0 then 0x4000C0#64 else BitVec.ofNat 64 (0x4000C3 + 2 * i)
  let blks : List X64BlockSpec :=
    (List.range numBlocks).map (fun i =>
      { pc := blkPC i
      , entryFrame := FrameState.entry 0, entryFlagDef := if i == 0 then FlagMask.empty else FlagMask.all
      , entryBmi2 := false, entryJtblBound := none, entryR11Poison := true, entryProv := [] })
  let initGc : List (BitVec 64 × List Nat) :=
    (List.range numBlocks).map (fun i => (blkPC i, []))
  let elfBT := mkElfBT (mkHdrAndRx2 5#32 6#32 bs [] [0xC3] []) (zeroMid3584)
                       (mkRwData cliMainTok 0 0x4000C0#64 0x401060#64 0x4000C0#64)
  match parseElf64Packed elfBT with
  | none => false
  | some img =>
    let fn : X64MirFn :=
      { name := "xa-cli-main", codeStartVA := 0x4000C0#64, codeEndVA := endVA
      , arity := 0, retShape := 1, maxGcSlots := 0, items := ins.map (.inst · none) }
    let wit : X64FnWitness := { fnName := "xa-cli-main", extraMax := 0, blockInitGc := initGc, blocks := blks }
    checkX64MirFn img baseRetSymTbl CpuFeatures.baseline fn wit

/-- Genuine 16-block CFG join sweep verified end-to-end through `checkX64MirFn` (`O((I + E) log B)`). -/
theorem scale_cfg_join_16_pos : runCfgJoinScale 16 = true := by decide +kernel
theorem scale_cfg_join_32_pos : runCfgJoinScale 32 = true := by decide +kernel
/-- `cmpRM64` (`0x3B`, 108th Tier-1 opcode): 7 canonical encoding forms + non-canonical/wrong-disp mutants. -/
theorem cmpRM64_7forms_and_mutants_pos_neg :
    let f7 : List (X64Inst × List UInt8) :=
      [ (.cmpRM64 Reg64.rax ⟨Reg64.rdi, 0#32⟩, [0x48, 0x3B, 0x07]), (.cmpRM64 Reg64.r9 ⟨Reg64.r13, 0#32⟩, [0x4D, 0x3B, 0x4D, 0x00]), (.cmpRM64 Reg64.rsi ⟨Reg64.rbp, BitVec.ofInt 32 (-24)⟩, [0x48, 0x3B, 0x75, 0xE8]), (.cmpRM64 Reg64.rax ⟨Reg64.r8, 0x1234#32⟩, [0x49, 0x3B, 0x80, 0x34, 0x12, 0x00, 0x00]), (.cmpRM64 Reg64.rax ⟨Reg64.rsp, 0#32⟩, [0x48, 0x3B, 0x04, 0x24]), (.cmpRM64 Reg64.r11 ⟨Reg64.r12, 16#32⟩, [0x4D, 0x3B, 0x5C, 0x24, 0x10]), (.cmpRM64 Reg64.r15 ⟨Reg64.rsp, 0x200#32⟩, [0x4C, 0x3B, 0xBC, 0x24, 0x00, 0x02, 0x00, 0x00]) ]
    f7.all (fun (i, b) => encodeInstRaw i == b && decodeBytes b == some (i, b.length)) ∧ decodeBytes [0x48, 0x3B, 0x47, 0x00] = none ∧ decodeBytes [0x48, 0x3B, 0x87, 0x10, 0x00, 0x00, 0x00] = none ∧ decodeBytes [0x48, 0x3B, 0xC7] = none ∧ decodeBytes [0x4A, 0x3B, 0x07] = none ∧ runSingleFn [.inst (.cmpRM64 Reg64.rsi ⟨Reg64.rbp, BitVec.ofInt 32 (-24)⟩), .inst .ret] [.cmpRM64 Reg64.rsi ⟨Reg64.rbp, BitVec.ofInt 32 (-24)⟩, .ret] = true ∧ runSingleFn [.inst (.cmpRM64 Reg64.rsi ⟨Reg64.rbp, BitVec.ofInt 32 (-24)⟩), .inst .ret] [.cmpRM64 Reg64.rsi ⟨Reg64.rbp, BitVec.ofInt 32 (-16)⟩, .ret] = false := by decide +kernel
end Alien.Tv.X64.Mutants

#print axioms Alien.Tv.X64.Mutants.xm1_pos
#print axioms Alien.Tv.X64.Mutants.xm1_neg
#print axioms Alien.Tv.X64.Mutants.xm2_pos
#print axioms Alien.Tv.X64.Mutants.xm2_neg
#print axioms Alien.Tv.X64.Mutants.xm3_pos
#print axioms Alien.Tv.X64.Mutants.xm3_neg
#print axioms Alien.Tv.X64.Mutants.xm4_pos
#print axioms Alien.Tv.X64.Mutants.xm4_neg
#print axioms Alien.Tv.X64.Mutants.xm5_pos
#print axioms Alien.Tv.X64.Mutants.xm5_neg
#print axioms Alien.Tv.X64.Mutants.xm6_pos
#print axioms Alien.Tv.X64.Mutants.xm6_neg
#print axioms Alien.Tv.X64.Mutants.xm7_pos
#print axioms Alien.Tv.X64.Mutants.xm7_neg
#print axioms Alien.Tv.X64.Mutants.xm8_pos
#print axioms Alien.Tv.X64.Mutants.xm8_neg
#print axioms Alien.Tv.X64.Mutants.xm9a_pos
#print axioms Alien.Tv.X64.Mutants.xm9a_neg
#print axioms Alien.Tv.X64.Mutants.xm9b_pos
#print axioms Alien.Tv.X64.Mutants.xm9b_neg
#print axioms Alien.Tv.X64.Mutants.xm10_pos
#print axioms Alien.Tv.X64.Mutants.xm10_neg
#print axioms Alien.Tv.X64.Mutants.xm11a_pos
#print axioms Alien.Tv.X64.Mutants.xm11a_neg
#print axioms Alien.Tv.X64.Mutants.xm11b_pos
#print axioms Alien.Tv.X64.Mutants.xm11b_neg
#print axioms Alien.Tv.X64.Mutants.xm12a_pos
#print axioms Alien.Tv.X64.Mutants.xm12a_neg
#print axioms Alien.Tv.X64.Mutants.xm12b_pos
#print axioms Alien.Tv.X64.Mutants.xm12b_neg
#print axioms Alien.Tv.X64.Mutants.xm13_pos
#print axioms Alien.Tv.X64.Mutants.xm13_neg
#print axioms Alien.Tv.X64.Mutants.xm14a_pos
#print axioms Alien.Tv.X64.Mutants.xm14a_neg
#print axioms Alien.Tv.X64.Mutants.xm14b_pos
#print axioms Alien.Tv.X64.Mutants.xm14b_neg
#print axioms Alien.Tv.X64.Mutants.xm14c_pos
#print axioms Alien.Tv.X64.Mutants.xm14c_neg
#print axioms Alien.Tv.X64.Mutants.xm14d_pos
#print axioms Alien.Tv.X64.Mutants.xm14d_neg
#print axioms Alien.Tv.X64.Mutants.xm15a_pos
#print axioms Alien.Tv.X64.Mutants.xm15a_neg
#print axioms Alien.Tv.X64.Mutants.xm15a_sem_ub
#print axioms Alien.Tv.X64.Mutants.xm15b_pos
#print axioms Alien.Tv.X64.Mutants.xm15b_neg
#print axioms Alien.Tv.X64.Mutants.xm15b_sem_ub
#print axioms Alien.Tv.X64.Mutants.xm16a_pos
#print axioms Alien.Tv.X64.Mutants.xm16a_neg
#print axioms Alien.Tv.X64.Mutants.xm16b_pos
#print axioms Alien.Tv.X64.Mutants.xm16b_neg
#print axioms Alien.Tv.X64.Mutants.xm17_pos
#print axioms Alien.Tv.X64.Mutants.xm17_neg
#print axioms Alien.Tv.X64.Mutants.xm18a_pos
#print axioms Alien.Tv.X64.Mutants.xm18a_neg
#print axioms Alien.Tv.X64.Mutants.xm18b_pos
#print axioms Alien.Tv.X64.Mutants.xm18b_neg
#print axioms Alien.Tv.X64.Mutants.xm18c_pos
#print axioms Alien.Tv.X64.Mutants.xm18c_neg
#print axioms Alien.Tv.X64.Mutants.xm18d_pos
#print axioms Alien.Tv.X64.Mutants.xm18d_neg
#print axioms Alien.Tv.X64.Mutants.xm19a_pos
#print axioms Alien.Tv.X64.Mutants.xm19a_neg
#print axioms Alien.Tv.X64.Mutants.xm19b_pos
#print axioms Alien.Tv.X64.Mutants.xm19b_neg
#print axioms Alien.Tv.X64.Mutants.xm20_pos
#print axioms Alien.Tv.X64.Mutants.xm20_neg
#print axioms Alien.Tv.X64.Mutants.xm21_pos
#print axioms Alien.Tv.X64.Mutants.xm21_neg
#print axioms Alien.Tv.X64.Mutants.xm22a_pos
#print axioms Alien.Tv.X64.Mutants.xm22a_neg
#print axioms Alien.Tv.X64.Mutants.xm22b_pos
#print axioms Alien.Tv.X64.Mutants.xm22b_neg
#print axioms Alien.Tv.X64.Mutants.xm23a_pos
#print axioms Alien.Tv.X64.Mutants.xm23a_neg
#print axioms Alien.Tv.X64.Mutants.xm23b_pos
#print axioms Alien.Tv.X64.Mutants.xm23b_neg
#print axioms Alien.Tv.X64.Mutants.xm24_pos
#print axioms Alien.Tv.X64.Mutants.xm24_neg
#print axioms Alien.Tv.X64.Mutants.xm25a_pos
#print axioms Alien.Tv.X64.Mutants.xm25a_neg
#print axioms Alien.Tv.X64.Mutants.xm25b_pos
#print axioms Alien.Tv.X64.Mutants.xm25b_neg
#print axioms Alien.Tv.X64.Mutants.xm26_pos
#print axioms Alien.Tv.X64.Mutants.xm26_neg
#print axioms Alien.Tv.X64.Mutants.xm26b_pos
#print axioms Alien.Tv.X64.Mutants.xm26b_neg
#print axioms Alien.Tv.X64.Mutants.xm26c_pos
#print axioms Alien.Tv.X64.Mutants.xm26c_neg
#print axioms Alien.Tv.X64.Mutants.xm27_pos
#print axioms Alien.Tv.X64.Mutants.xm27_neg
#print axioms Alien.Tv.X64.Mutants.xm28_pos
#print axioms Alien.Tv.X64.Mutants.xm28_neg
#print axioms Alien.Tv.X64.Mutants.xm29a_pos
#print axioms Alien.Tv.X64.Mutants.xm29a_neg
#print axioms Alien.Tv.X64.Mutants.xm29b_pos
#print axioms Alien.Tv.X64.Mutants.xm29b_neg
#print axioms Alien.Tv.X64.Mutants.xm30_pos
#print axioms Alien.Tv.X64.Mutants.xm30_neg
#print axioms Alien.Tv.X64.Mutants.xm31a_pos
#print axioms Alien.Tv.X64.Mutants.xm31a_neg
#print axioms Alien.Tv.X64.Mutants.xm31b_pos
#print axioms Alien.Tv.X64.Mutants.xm31b_neg
#print axioms Alien.Tv.X64.Mutants.xm32_pos
#print axioms Alien.Tv.X64.Mutants.xm32_neg
#print axioms Alien.Tv.X64.Mutants.xm33_pos
#print axioms Alien.Tv.X64.Mutants.xm33_neg
#print axioms Alien.Tv.X64.Mutants.xm34_pos
#print axioms Alien.Tv.X64.Mutants.xm34_neg
#print axioms Alien.Tv.X64.Mutants.xm35a_pos
#print axioms Alien.Tv.X64.Mutants.xm35a_neg
#print axioms Alien.Tv.X64.Mutants.xm35b_pos
#print axioms Alien.Tv.X64.Mutants.xm35b_neg
#print axioms Alien.Tv.X64.Mutants.xm35c_pos
#print axioms Alien.Tv.X64.Mutants.xm35c_neg
#print axioms Alien.Tv.X64.Mutants.xm35d_pos
#print axioms Alien.Tv.X64.Mutants.xm35d_neg
#print axioms Alien.Tv.X64.Mutants.xm35e_pos
#print axioms Alien.Tv.X64.Mutants.xm35e_neg
#print axioms Alien.Tv.X64.Mutants.xm35f_pos
#print axioms Alien.Tv.X64.Mutants.xm35f_neg
#print axioms Alien.Tv.X64.Mutants.xm36_pos
#print axioms Alien.Tv.X64.Mutants.xm36_neg
#print axioms Alien.Tv.X64.Mutants.xm36b_pos
#print axioms Alien.Tv.X64.Mutants.xm36b_neg
#print axioms Alien.Tv.X64.Mutants.xm37a_pos
#print axioms Alien.Tv.X64.Mutants.xm37a_neg
#print axioms Alien.Tv.X64.Mutants.xm37a_neg_unproved
#print axioms Alien.Tv.X64.Mutants.xm37a_neg_rmw
#print axioms Alien.Tv.X64.Mutants.xm37b_pos
#print axioms Alien.Tv.X64.Mutants.xm37b_neg
#print axioms Alien.Tv.X64.Mutants.xm37b_neg_partial
#print axioms Alien.Tv.X64.Mutants.xm37b_neg_rmw
#print axioms Alien.Tv.X64.Mutants.xm38_pos
#print axioms Alien.Tv.X64.Mutants.xm38_neg
#print axioms Alien.Tv.X64.Mutants.xm39_pos
#print axioms Alien.Tv.X64.Mutants.xm39_neg
#print axioms Alien.Tv.X64.Mutants.xm39_neg_stub_marshal
#print axioms Alien.Tv.X64.Mutants.exploit_forged_entry_prov_neg
#print axioms Alien.Tv.X64.Mutants.exploit_pause_fallthrough_neg
#print axioms Alien.Tv.X64.Mutants.exploit_uncertified_user_fn_neg
#print axioms Alien.Tv.X64.Mutants.exploit_raw_alloc_in_gc_root_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tzcnt_unrelated_flags_neg
#print axioms Alien.Tv.X64.Mutants.exploit_jtbl_load_before_mask_neg
#print axioms Alien.Tv.X64.Mutants.exploit_callee_saved_clobber_neg
#print axioms Alien.Tv.X64.Mutants.exploit_fused_rip_cmp_bad_target_neg
#print axioms Alien.Tv.X64.Mutants.exploit_unscanned_callee_save_gc_neg
#print axioms Alien.Tv.X64.Mutants.exploit_saved_hp_r12_rewind_neg
#print axioms Alien.Tv.X64.Mutants.exploit_uninit_raw_alloc_tagged_root_neg
#print axioms Alien.Tv.X64.Mutants.exploit_raw_header_store_uninit_alloc_neg
#print axioms Alien.Tv.X64.Mutants.init_raw_alloc_tagged_root_pos
#print axioms Alien.Tv.X64.Mutants.exploit_r11_poison_tail_entry_neg
#print axioms Alien.Tv.X64.Mutants.exploit_empty_init_program_neg
#print axioms Alien.Tv.X64.Mutants.exploit_detached_btbl2_va_neg
#print axioms Alien.Tv.X64.Mutants.contract_satisfiable_v1_nobmi2_pos
#print axioms Alien.Tv.X64.Mutants.jcc_noreturn_trap_fallthrough_pos
#print axioms Alien.Tv.X64.Mutants.exploit_stale_r12_const_across_alloc_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_jmp_reg_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_nonfinal_jmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_dead_suffix_after_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_freeze_after_root_tailjmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_routeB_arity_mismatch_neg
#print axioms Alien.Tv.X64.Mutants.exploit_closure_hdr_corrupt_mid_bits_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_gs296_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_gs304_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_rwconst_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_rsp_retaddr_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_unbalanced_pop_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_clobber_r12_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_clobber_rbx_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_arb_mem_write_neg
#print axioms Alien.Tv.X64.Mutants.real_xa_init_program_framed_pos
#print axioms Alien.Tv.X64.Mutants.exploit_init_noreturn_before_freeze_neg
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_gs200_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_alloc_slow_noop_framed_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_returning_neg
#print axioms Alien.Tv.X64.Mutants.exploit_unrelocated_call_offset5_neg
#print axioms Alien.Tv.X64.Mutants.r12_const_provenance_gs240_pos
#print axioms Alien.Tv.X64.Mutants.exploit_r12_const_provenance_gs240_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_apply_list_dispatch_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_cli_emit_stdout_neg
#print axioms Alien.Tv.X64.Mutants.exploit_unclaimed_rx_gadget_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_misaligned_call_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_syscall_ret_nop_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_bare_syscall_neg
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_fallthrough_neg
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_escape_jmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_alloc_slow_tier2_unrelocated_call_neg
#print axioms Alien.Tv.X64.Mutants.exploit_alloc_slow_gs296_write_neg
#print axioms Alien.Tv.X64.Mutants.contract_satisfiable_stage3_pos
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_jmp_to_trailing_nop_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_pop_jmp_reg_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_jmp_returning_stub_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_gs296_write_neg
#print axioms Alien.Tv.X64.Mutants.exploit_unknown_tier1_leaf_jmp_reg_neg
#print axioms Alien.Tv.X64.Mutants.exploit_fatal_exit_leading_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_fatal_exit_jmp_over_exit_group_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_rbp_disp8_mask_call_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_jcc8_mask_jmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_lea_rip_rex4d_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_indirect_rip_call_ff15_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_gs296_byte_store_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_gs296_sib65_and_rex41_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_gs300_misaligned_and_moffs_and_indirect_neg
#print axioms Alien.Tv.X64.Mutants.exploit_init_str_alloc_syscall_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_invented_rt_str_pwn_rx_bypass_neg
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_mid_insn_reloc_neg
#print axioms Alien.Tv.X64.Mutants.exploit_wr_slow_ext_tail_jmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_m4b_sse42_ascii_tail_jmp_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_mid_insn_movabs_call_neg
#print axioms Alien.Tv.X64.Mutants.exploit_label_shadow_noreturn_stub_neg
#print axioms Alien.Tv.X64.Mutants.exploit_fatal_exit_jmp_to_mov_edi_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_fatal_exit_skip_mov_edi_exit0_neg
#print axioms Alien.Tv.X64.Mutants.exploit_div_zero_to_returning_arity_clo_neg
#print axioms Alien.Tv.X64.Mutants.exploit_framed_unused_reloc_decoy_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_lock_mod3_and_pmovmskb_mem_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_push_ret_and_add_rsp_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_call_clo_vec_mid_insn_jmp_and_syscall_nop_ret_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_neg_depth_pop_push_and_add_push_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_unbalanced_tail_jmp_and_jcc_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_write_rsp_sib_and_sse2_rbp_disp32_neg
#print axioms Alien.Tv.X64.Mutants.exploit_tier2_lock_and_gpr_rsp_clobber_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_cfg_intra_call_and_jmp_to_syscall_neg
#print axioms Alien.Tv.X64.Mutants.exploit_trap_early_exit0_syscall_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_rbp_sib_fp_join_and_bad_align_mask_neg
#print axioms Alien.Tv.X64.Mutants.exploit_stack_rbp_identity_and_cmov_clobber_neg
#print axioms Alien.Tv.X64.Mutants.scale_alternating_slot0_sweep
#print axioms Alien.Tv.X64.Mutants.scale_repeated_publish_sweep
#print axioms Alien.Tv.X64.Mutants.scale_wide_frame_join_sweep
#print axioms Alien.Tv.X64.Mutants.scale_cfg_join_16_pos
#print axioms Alien.Tv.X64.Mutants.scale_cfg_join_32_pos
#print axioms Alien.Tv.X64.Mutants.cmpRM64_7forms_and_mutants_pos_neg
