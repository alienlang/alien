/-
  X64Elf.lean -- Clean-room Lean 4.36.0 (Init-only) closed packed ELF64 validator,
  24-byte `xa_exports_table` + `BTBL2` + closure-descriptor grounding, per-alias freeze
  and 3-class RW static-data verification, and static route-indexed `LauncherCoverage`
  with conservative Linux `execve` launch-envelope & Route B alias-compatibility checks.

  Matches `src/xa_ir_asm_enc.aln`, `src/xa_comp_mod_m4b*.aln`, and `src/xa_air_rt_link_b.aln`.
  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch.
  Zero sorry, standard Lean axioms only, Init-only.
-/

import X64Sem

namespace Alien.Tv.X64

/-! ### 1. ByteTree Little-Endian Readers & Page Alignment -/

@[inline] def pageAlign4096 (n : Nat) : Nat :=
  let rem := n % 4096
  if rem == 0 then n else n + (4096 - rem)

def readBTU16 (bt : ByteTree) (off : Nat) : Option (BitVec 16) :=
  match bt.readSlice off 2 with
  | some [b0, b1] => some (decodeU16LE b0 b1)
  | _             => none

def readBTU32 (bt : ByteTree) (off : Nat) : Option (BitVec 32) :=
  match bt.readSlice off 4 with
  | some [b0, b1, b2, b3] => some (decodeU32LE b0 b1 b2 b3)
  | _                     => none

def readBTU64 (bt : ByteTree) (off : Nat) : Option (BitVec 64) :=
  match bt.readSlice off 8 with
  | some [b0, b1, b2, b3, b4, b5, b6, b7] => some (decodeU64LE b0 b1 b2 b3 b4 b5 b6 b7)
  | _                                     => none

def checkAllZeroBT (bt : ByteTree) (pos : Nat) : Nat → Bool
  | 0     => true
  | k + 1 =>
    match bt.getByte? pos with
    | some 0 => checkAllZeroBT bt (pos + 1) k
    | _      => false

def checkBytesEqBT (bt : ByteTree) (pos : Nat) : List UInt8 → Bool
  | []      => true
  | b :: bs =>
    match bt.getByte? pos with
    | some b' => b' == b && checkBytesEqBT bt (pos + 1) bs
    | none    => false

/-! ### 2. Closed Packed Linux x86-64 ELF64 Validator (`parseElf64Packed`) -/

def elfBaseVA : Nat := 0x400000

/-- Validated closed packed Alien ELF64 executable image (`2`-PHDR standard or `3`-PHDR `PT_NOTE`). -/
structure Elf64Image where
  elfBT       : ByteTree
  entryVA     : BitVec 64
  phnum       : Nat        -- strictly `2` or `3`
  codeOff     : Nat        -- `0xC0` (2-PHDR) or `0x120` (3-PHDR)
  textEnd     : Nat        -- RX segment `p_filesz = p_memsz`
  dataOff     : Nat        -- RW segment `p_offset` (`% 4096 = 0`)
  dataFilesz  : Nat        -- RW segment `p_filesz`
  dataMemsz   : Nat        -- RW segment `p_memsz >= dataFilesz`
  hasJitNote  : Bool       -- `true` iff `phnum = 3` with valid 40B `ALIEN_AIR_1` note
  deriving Repr

/-- Exact 12-byte `ALIEN_AIR_1\0` note name bytes. -/
def alienNoteName : List UInt8 :=
  [0x41, 0x4C, 0x49, 0x45, 0x4E, 0x5F, 0x41, 0x49, 0x52, 0x5F, 0x31, 0x00]

/-- Validate the optional 3rd `PT_NOTE` PHDR (at offset `176`) and its 40-byte `ALIEN_AIR_1` note (at `232..272`). -/
def checkAirJitNote (bt : ByteTree) : Bool :=
  match readBTU32 bt 176, readBTU32 bt 180, readBTU64 bt 184, readBTU64 bt 192,
        readBTU64 bt 200, readBTU64 bt 208, readBTU64 bt 216, readBTU64 bt 224,
        readBTU32 bt 232, readBTU32 bt 236, readBTU32 bt 240, bt.getByte? 271 with
  | some ptype, some pflags, some poff, some pvaddr,
    some ppaddr, some pfilesz, some pmemsz, some palign,
    some namesz, some descsz, some ntype, some nulEnd =>
    ptype == 4#32 && pflags == 4#32 && poff == 232#64 &&
    pvaddr == BitVec.ofNat 64 (elfBaseVA + 232) && ppaddr == pvaddr &&
    pfilesz == 40#64 && pmemsz == 40#64 && palign == 4#64 &&
    namesz == 12#32 && descsz == 16#32 && ntype == 0x41495201#32 &&
    checkBytesEqBT bt 244 alienNoteName && nulEnd == 0
  | _, _, _, _, _, _, _, _, _, _, _, _ => false

/-- Parse and validate a closed packed Linux x86-64 static ELF64 image from a single `ByteTree`.
    Rejects non-`wf` `ByteTree`s, non-`ET_EXEC`/non-`EM_X86_64`, section headers,
    `phnum ∉ {2, 3}`, non-page-aligned RW offsets, overlapping RX/RW pages, unzeroed header
    padding, and any trailing bytes past `dataOff + dataFilesz`. -/
def parseElf64Packed (elfBT : ByteTree) : Option Elf64Image :=
  if !elfBT.wf then none
  else
    let elfLen := elfBT.byteLen
    if elfLen < 192 then none
    else
      -- Check ELF magic + ELFCLASS64 + ELFDATA2LSB + EV_CURRENT + OSABI 0 + 8-byte pad
      let magicOk := checkBytesEqBT elfBT 0 [0x7F, 0x45, 0x4C, 0x46, 2, 1, 1, 0] && checkAllZeroBT elfBT 8 8
      if !magicOk then none
      else
        match readBTU16 elfBT 16, readBTU16 elfBT 18, readBTU32 elfBT 20, readBTU64 elfBT 24,
              readBTU64 elfBT 32, readBTU64 elfBT 40, readBTU32 elfBT 48,
              readBTU16 elfBT 52, readBTU16 elfBT 54, readBTU16 elfBT 56,
              readBTU16 elfBT 58, readBTU16 elfBT 60, readBTU16 elfBT 62 with
        | some eType, some eMach, some eVer, some eEntry,
          some ePhoff, some eShoff, some eFlags,
          some eEhsz, some ePhentsz, some ePhnum,
          some eShentsz, some eShnum, some eShstrndx =>
          let phnum := ePhnum.toNat
          let hdrOk := eType == 2#16 && eMach == 62#16 && eVer == 1#32 &&
                       ePhoff == 64#64 && eShoff == 0#64 && eFlags == 0#32 &&
                       eEhsz == 64#16 && ePhentsz == 56#16 && (phnum == 2 || phnum == 3) &&
                       eShentsz == 0#16 && eShnum == 0#16 && eShstrndx == 0#16
          if !hdrOk then none
          else
            -- PHDR 0 (RX at offset 64..120) and PHDR 1 (RW at offset 120..176)
            match readBTU32 elfBT 64, readBTU32 elfBT 68, readBTU64 elfBT 72, readBTU64 elfBT 80,
                  readBTU64 elfBT 88, readBTU64 elfBT 96, readBTU64 elfBT 104, readBTU64 elfBT 112,
                  readBTU32 elfBT 120, readBTU32 elfBT 124, readBTU64 elfBT 128, readBTU64 elfBT 136,
                  readBTU64 elfBT 144, readBTU64 elfBT 152, readBTU64 elfBT 160, readBTU64 elfBT 168 with
            | some rxType, some rxFlags, some rxOff, some rxVaddr,
              some rxPaddr, some rxFilesz, some rxMemsz, some rxAlign,
              some rwType, some rwFlags, some rwOff, some rwVaddr,
              some rwPaddr, some rwFilesz, some rwMemsz, some rwAlign =>
              let codeOff  := if phnum == 2 then 192 else 288
              let hdrBytes := if phnum == 2 then 176 else 272
              let textEnd  := rxFilesz.toNat
              let dataOff  := rwOff.toNat
              let dFilesz  := rwFilesz.toNat
              let dMemsz   := rwMemsz.toNat
              let noteOk   := if phnum == 3 then checkAirJitNote elfBT else true
              let rxOk := rxType == 1#32 && rxFlags == 5#32 && rxOff == 0#64 &&
                          rxVaddr == BitVec.ofNat 64 elfBaseVA && rxPaddr == rxVaddr &&
                          rxFilesz == rxMemsz && rxAlign == 4096#64 &&
                          codeOff ≤ textEnd && textEnd ≤ elfLen
              let rwOk := rwType == 1#32 && rwFlags == 6#32 &&
                          dataOff % 4096 == 0 && pageAlign4096 textEnd ≤ dataOff &&
                          rwVaddr == BitVec.ofNat 64 (elfBaseVA + dataOff) && rwPaddr == rwVaddr &&
                          dFilesz ≤ dMemsz && rwAlign == 4096#64 &&
                          dataOff + dFilesz == elfLen
              let entryOk := elfBaseVA + codeOff ≤ eEntry.toNat && eEntry.toNat < elfBaseVA + textEnd
              let padOk := checkAllZeroBT elfBT hdrBytes (codeOff - hdrBytes)
              if noteOk && rxOk && rwOk && entryOk && padOk then
                some { elfBT      := elfBT
                     , entryVA    := eEntry
                     , phnum      := phnum
                     , codeOff    := codeOff
                     , textEnd    := textEnd
                     , dataOff    := dataOff
                     , dataFilesz := dFilesz
                     , dataMemsz  := dMemsz
                     , hasJitNote := phnum == 3 }
              else none
            | _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _ => none
        | _, _, _, _, _, _, _, _, _, _, _, _, _ => none

namespace Elf64Image

/-- Page-granular virtual address range checks for RX and RW segments. -/
@[inline] def rxMappedEndVA (img : Elf64Image) : Nat := elfBaseVA + pageAlign4096 img.textEnd
@[inline] def rwStartVA     (img : Elf64Image) : Nat := elfBaseVA + img.dataOff
@[inline] def rwFileszEndVA (img : Elf64Image) : Nat := elfBaseVA + img.dataOff + img.dataFilesz
@[inline] def rwMappedEndVA (img : Elf64Image) : Nat := elfBaseVA + img.dataOff + pageAlign4096 img.dataMemsz

/-- Read byte at virtual address `va` from the loaded ELF64 image (including `.bss` zero-fill
    and page-granular RX/RW permissions). -/
def readImageByte (img : Elf64Image) (va : BitVec 64) : Option (UInt8 × MemPerm) :=
  let a := va.toNat
  if elfBaseVA ≤ a && a < img.rxMappedEndVA then
    let off := a - elfBaseVA
    let b := if off < img.textEnd then (img.elfBT.getByte? off).getD 0 else 0
    some (b, .rx)
  else if img.rwStartVA ≤ a && a < img.rwMappedEndVA then
    let off := a - elfBaseVA
    let b := if off < img.dataOff + img.dataFilesz then (img.elfBT.getByte? off).getD 0 else 0
    some (b, .rw)
  else none

/-- Read an exact little-endian 64-bit word from the ELF64 image at `va`. -/
def readImageU64 (img : Elf64Image) (va : BitVec 64) : Option (BitVec 64) :=
  let a := va.toNat
  if elfBaseVA ≤ a && a + 8 ≤ elfBaseVA + img.textEnd then
    readBTU64 img.elfBT (a - elfBaseVA)
  else if img.rwStartVA ≤ a && a + 8 ≤ img.rwFileszEndVA then
    readBTU64 img.elfBT (a - elfBaseVA)
  else if img.rwFileszEndVA ≤ a && a + 8 ≤ img.rwMappedEndVA then
    some 0#64
  else none

/-- Read a bounded NUL-terminated C string from the ELF64 image at `va` (up to `maxLen` bytes). -/
def readImageCString (img : Elf64Image) (va : BitVec 64) (maxLen : Nat) : Option (List UInt8) :=
  let rec go (a : Nat) : Nat → List UInt8 → Option (List UInt8)
    | 0, _ => none
    | k + 1, acc =>
      match img.readImageByte (BitVec.ofNat 64 a) with
      | some (0, _) => some acc.reverse
      | some (b, _) => go (a + 1) k (b :: acc)
      | none        => none
  go va.toNat (maxLen + 1) []

/-- Proved non-overlap of RX and RW page mappings for every parsed `Elf64Image`. -/
theorem parseElf64Packed_rx_rw_disjoint (bt : ByteTree) (img : Elf64Image)
    (h : parseElf64Packed bt = some img) :
    img.rxMappedEndVA ≤ img.rwStartVA := by
  unfold parseElf64Packed at h
  simp only [Option.ite_none_left_eq_some] at h
  obtain ⟨_, _, _, hM1⟩ := h
  split at hM1
  · simp only [Option.ite_none_left_eq_some] at hM1
    obtain ⟨_, hM2⟩ := hM1
    split at hM2
    · simp only [Option.ite_none_right_eq_some, Bool.and_eq_true, decide_eq_true_eq] at hM2
      obtain ⟨hAll, hImg⟩ := hM2
      injection hImg with hEq; subst hEq
      simp only [rxMappedEndVA, rwStartVA]
      have hOrd := hAll.1.1.2.1.1.1.1.1.2
      omega
    · contradiction
  · contradiction

end Elf64Image

/-! ### 3. Phase-Indexed 3-Class RW Static-Data Spec & Grounded Runtime Closure -/

/-- Half-open virtual address interval `[startVA, endVA)`. -/
structure VaInterval where
  startVA : Nat
  endVA   : Nat
  deriving DecidableEq, Repr

namespace VaInterval
@[inline] def wf (iv : VaInterval) : Bool := iv.startVA ≤ iv.endVA
@[inline] def isEmpty (iv : VaInterval) : Bool := iv.startVA == iv.endVA
@[inline] def disjoint (a b : VaInterval) : Bool :=
  a.isEmpty || b.isEmpty || a.endVA ≤ b.startVA || b.endVA ≤ a.startVA
@[inline] def within (iv outer : VaInterval) : Bool :=
  iv.wf && outer.startVA ≤ iv.startVA && iv.endVA ≤ outer.endVA
@[inline] def containsAddr (iv : VaInterval) (a : Nat) : Bool :=
  iv.startVA ≤ a && a < iv.endVA
end VaInterval

/-- All 3 grounded freeze aliases emitted by `src/xa_air_rt_link_b.aln`. -/
inductive FreezeAlias where
  | constGlobals -- `rt_freeze_const_globals`: promotes `xa_const_globals_*` and sets `rt_const_frozen := 1`
  | noop         -- `rt_freeze_noop`: zero-bit empty-interval alias (`xa_const_globals_start == end`)
  | softInit     -- `rt_freeze_soft_init`: guarded two-branch empty-interval alias (`xa_const_globals_start == end`)
  deriving DecidableEq, Repr

/-- All 3 grounded `rt_apply_list` aliases (`src/xa_air_rt_link_b.aln:276-279`). -/
inductive ApplyListAlias where
  | full  -- `rt_apply_list`
  | plain -- `rt_apply_list_plain`
  | zero  -- `rt_apply_list_zero` (traps on any nonempty argument list!)
  deriving DecidableEq, Repr

/-- Disjoint 3-class RW static-data manifest (`rwConst`, `rwInitOnce = rwInitCpu + rwInitConst`, `rwRuntimeMut`). -/
structure X64StaticDataSpec where
  rwConst      : List VaInterval  -- immutable throughout entire process (e.g. `xa_exports_table`, `BTBL2`, string/symbol/closure descriptors)
  rwInitCpu    : List VaInterval  -- written once in `m4b_detect_cpu_features` (`rt_has_bmi2`, `rt_has_sse42`)
  rwInitConst  : List VaInterval  -- `xa_const_globals_start..end` + `rt_d_sym_t_obj`, frozen before post-init root dispatch
  rwRuntimeMut : List VaInterval  -- mutable runtime globals (`rt_const_frozen`, `xa_mut_globals_*`, GC/CLI globals)
  freezeAlias  : FreezeAlias
  deriving Repr

def allPairwiseDisjoint : List VaInterval → Bool
  | []      => true
  | x :: xs => xs.all (VaInterval.disjoint x) && allPairwiseDisjoint xs

def intervalsDisjoint (xs ys : List VaInterval) : Bool :=
  xs.all (fun x => ys.all (VaInterval.disjoint x))

/-- Verify static-data manifest well-formedness, disjointness, RW containment, and per-alias freeze rules:
    `rt_freeze_noop` and `rt_freeze_soft_init` are admitted STRICTLY when `rwInitConst` is empty
    (nonempty `rt_freeze_soft_init` fails closed!). -/
def checkStaticDataSpec (img : Elf64Image) (spec : X64StaticDataSpec) : Bool :=
  let rwSpan : VaInterval := ⟨img.rwStartVA, img.rwMappedEndVA⟩
  let allIvs := spec.rwConst ++ spec.rwInitCpu ++ spec.rwInitConst ++ spec.rwRuntimeMut
  let inRw := allIvs.all (fun iv => iv.within rwSpan)
  let disj := allPairwiseDisjoint allIvs
  let freezeOk :=
    match spec.freezeAlias with
    | .constGlobals => true
    | .noop         => spec.rwInitConst.all VaInterval.isEmpty
    | .softInit     => spec.rwInitConst.all VaInterval.isEmpty
  inRw && disj && freezeOk

/-! ### 4. Grounded 24-Byte `xa_exports_table`, `BTBL2`, Closure Descriptors & Static `LauncherCoverage` -/

/-- Grounded 24-byte `xa_exports_table` entry (`name_ptr`, `arity`, `clo_ptr`) + resolved closure `code_ptr`. -/
structure GroundedExport where
  nameBytes : List UInt8
  arity     : Int64
  cloPtr    : BitVec 64
  codePtr   : BitVec 64
  retShape  : Nat        -- number of return values (`1` = single primary value in `rax`)
  deriving DecidableEq, Repr

/-- Grounded 16-byte `BTBL2` backtrace index record (`fn_start`, `fn_end`, `name_ptr`). -/
structure GroundedBtbl2 where
  fnStart : BitVec 64
  fnEnd   : BitVec 64
  namePtr : BitVec 64
  deriving DecidableEq, Repr

/-- Read and ground the complete `xa_exports_table` (24-byte entries terminated by `(0, 0, 0)`),
    verifying every closure descriptor's `code_ptr` at `clo_ptr + 8` lies inside RX. -/
def checkExportsTable (img : Elf64Image) (tableVA : BitVec 64)
    (expected : List GroundedExport) : Bool :=
  let rec go (va : Nat) : List GroundedExport → Bool
    | [] =>
      -- Closing 24-byte `(0, 0, 0)` terminator required
      match img.readImageU64 (BitVec.ofNat 64 va),
            img.readImageU64 (BitVec.ofNat 64 (va + 8)),
            img.readImageU64 (BitVec.ofNat 64 (va + 16)) with
      | some 0#64, some 0#64, some 0#64 => true
      | _, _, _ => false
    | e :: es =>
      match img.readImageU64 (BitVec.ofNat 64 va),
            img.readImageU64 (BitVec.ofNat 64 (va + 8)),
            img.readImageU64 (BitVec.ofNat 64 (va + 16)),
            img.readImageU64 (e.cloPtr + 8#64) with
      | some namePtr, some arityW, some cloPtr, some codePtr =>
        let nameOk := match img.readImageCString namePtr 4096 with
          | some bs => bs == e.nameBytes
          | none    => false
        let arityOk := arityW == e.arity.toBitVec
        let cloOk := cloPtr == e.cloPtr && codePtr == e.codePtr &&
                     elfBaseVA + img.codeOff ≤ codePtr.toNat && codePtr.toNat < elfBaseVA + img.textEnd
        nameOk && arityOk && cloOk && go (va + 24) es
      | _, _, _, _ => false
  go tableVA.toNat expected

/-- First-match lookup in `xa_exports_table` matching `rt_find_export`. -/
def findExportFirstMatch (name : List UInt8) : List GroundedExport → Option GroundedExport
  | []      => none
  | e :: es => if e.nameBytes == name then some e else findExportFirstMatch name es

/-- Check complete bounded `BTBL2` index records + closing `(0, 0)` terminator. -/
def checkBtbl2Table (img : Elf64Image) (btblVA : BitVec 64)
    (entries : List GroundedBtbl2) : Bool :=
  let rec go (va : Nat) : List GroundedBtbl2 → Bool
    | [] =>
      match img.readImageU64 (BitVec.ofNat 64 va), img.readImageU64 (BitVec.ofNat 64 (va + 8)) with
      | some 0#64, some 0#64 => true
      | _, _ => false
    | e :: es =>
      match img.readImageU64 (BitVec.ofNat 64 va), img.readImageU64 (BitVec.ofNat 64 (va + 8)) with
      | some lo, some hi =>
        let s := e.fnStart.toNat
        let t := e.fnEnd.toNat
        lo == e.fnStart && hi == e.fnEnd &&
        elfBaseVA + img.codeOff ≤ s && s ≤ t && t ≤ elfBaseVA + img.textEnd &&
        go (va + 16) es
      | _, _ => false
  go btblVA.toNat entries

/-- Concrete ASCII byte tokens (zero opaque `String.toUTF8` in kernel reduction). -/
def progTok       : List UInt8 := [0x70, 0x72, 0x6F, 0x67]                                           -- "prog"
def callFlagTok   : List UInt8 := [0x2D, 0x2D, 0x63, 0x61, 0x6C, 0x6C]                               -- "--call"
def intArgFlagTok : List UInt8 := [0x2D, 0x2D, 0x69, 0x6E, 0x74, 0x2D, 0x61, 0x72, 0x67]             -- "--int-arg"
def zeroTok       : List UInt8 := [0x30]                                                             -- "0"
def cliMainTok    : List UInt8 := [0x78, 0x61, 0x2D, 0x63, 0x6C, 0x69, 0x2D, 0x6D, 0x61, 0x69, 0x6E] -- "xa-cli-main"

/-- Pass-1 forbidden raw CLI tokens (`src/xa_comp_mod_tramp.aln`). -/
def pass1ForbiddenTokens : List (List UInt8) :=
  [ [0x2D, 0x2D, 0x73, 0x61, 0x6E, 0x64, 0x62, 0x6F, 0x78, 0x2D, 0x77, 0x6F, 0x72, 0x6B, 0x65, 0x72] -- "--sandbox-worker"
  , [0x2D, 0x2D, 0x67, 0x63, 0x2D, 0x73, 0x69, 0x7A, 0x65]                                           -- "--gc-size"
  , [0x2D, 0x2D, 0x67, 0x63, 0x2D, 0x74, 0x68, 0x72, 0x65, 0x73, 0x68]                               -- "--gc-thresh"
  , [0x2D, 0x73]                                                                                     -- "-s"
  , [0x2D, 0x2D] ]                                                                                   -- "--"

/-- Canonical Route B `argv` witness: `["prog", "--call", r] ++ arity × ["--int-arg", "0"]`. -/
def canonicalRouteBArgv (name : List UInt8) (arity : Nat) : List (List UInt8) :=
  let rec pairs : Nat → List (List UInt8)
    | 0     => []
    | k + 1 => intArgFlagTok :: zeroTok :: pairs k
  progTok :: callFlagTok :: name :: pairs arity

/-- Conservative Linux `execve` launch envelope check (`RLIMIT_STACK >= 512 KiB`, `envp = {}`,
    `PATH_MAX = 4096`): `byteLen(r) ≤ 4096` AND `(argc + 2) * 8 + 4096 + Σ(byteLen(tok) + 1) ≤ 131072`. -/
def fitsLinuxLaunchEnvelope (argv : List (List UInt8)) : Bool :=
  let argc := argv.length
  let strBytes := argv.foldl (fun acc tok => acc + tok.length + 1) 0
  let total := (argc + 2) * 8 + 4096 + strBytes
  argv.all (fun tok => tok.length ≤ 4096 && !tok.contains 0) && total ≤ 131072

/-- Grounded startup/runtime symbol & alias metadata extracted from the ELF64 image. -/
structure GroundedLauncherInfo where
  exportsTableVA  : BitVec 64
  exports         : List GroundedExport
  btbl2VA         : BitVec 64
  btbl2           : List GroundedBtbl2
  initProgramVA   : BitVec 64
  initCallTarget  : Option (BitVec 64)   -- exact grounded call target inside `xa_init_program` (if any)
  formatterAlias  : RouteBFormatter      -- exact linked `rt_cli_emit_result*` alias
  applyListAlias  : ApplyListAlias       -- exact linked `rt_apply_list*` alias
  marshallingReal : Bool                 -- `rt_cstr_to_num`/`rt_b_cons`/`rt_b_reverse`/`rt_b_car`/`rt_b_cdr` are real routines (not `rt_err_arity`/`rt_cli_noop_id`)
  deriving Repr

/-- Certified root function descriptor in `certManifest`. -/
structure CertRootSpec where
  name     : String
  codeVA   : BitVec 64
  arity    : Nat
  retShape : Nat
  deriving DecidableEq, Repr

/-- Static route-indexed launcher coverage table computed by `X64Elf`. -/
structure LauncherRouteTable where
  routeA : Option String         -- `some "xa-cli-main"` when arity-0 single-value `xa-cli-main` is exported & certified
  routeB : List String           -- certified exports passing ALL 6 static Route B realizability checks
  routeC : Option String         -- `some initSym` when `"xa-cli-main"` absent, `initRoot = some initSym`, and `xa_init_program` calls `initSym`
  deriving DecidableEq, Repr

@[inline] def int64NonnegLe (x : Int64) (hi : Nat) : Bool :=
  let bv := x.toBitVec
  !bv.msb && bv.toNat ≤ hi

/-- Check all 6 static Route B realizability obligations for export `e` matching certified root `r`:
    (1) fixed non-negative arity `0 ≤ arity ≤ 1030`,
    (2) exact single-value return (`retShape == 1`),
    (3) not a Pass-1 forbidden token and contains no NUL byte,
    (4) canonical `argv` fits conservative Linux `execve` launch envelope (`RLIMIT_STACK >= 512 KiB`, `envp = {}`),
    (5) grounded first-match lookup resolves to `e`,
    (6) grounded Route B marshalling & dispatch alias compatibility (`arity == 0` OR (`applyListAlias ≠ .zero ∧ marshallingReal`)). -/
def checkRouteBExport (info : GroundedLauncherInfo) (r : CertRootSpec) (e : GroundedExport) : Bool :=
  let nameBytes := r.name.toUTF8.toList
  let arityOk := int64NonnegLe e.arity 1030 && e.arity.toBitVec == BitVec.ofNat 64 r.arity
  let retOk := e.retShape == 1 && r.retShape == 1
  let tokOk := !pass1ForbiddenTokens.contains nameBytes && !nameBytes.contains 0
  let envOk := nameBytes.length ≤ 4096 && fitsLinuxLaunchEnvelope (canonicalRouteBArgv nameBytes r.arity)
  let firstOk := findExportFirstMatch nameBytes info.exports == some e
  let aliasOk := r.arity == 0 || (info.applyListAlias != .zero && info.marshallingReal)
  e.nameBytes == nameBytes && e.codePtr == r.codeVA &&
  arityOk && retOk && tokOk && envOk && firstOk && aliasOk

/-- Compute static `LauncherRouteTable` taking explicit `initRoot : Option String` (`certManifest.initRoot`).
    Fails closed (`none`) if `xa_init_program`'s grounded user-init call disagrees with `initRoot` (`XM33`). -/
def buildLauncherRouteTable (info : GroundedLauncherInfo)
    (certRoots : List CertRootSpec) (initRoot : Option String) : Option LauncherRouteTable :=
  -- Check `initRoot` <-> `xa_init_program` call target agreement (`XM33`)
  let initOk : Bool :=
    match initRoot with
    | none => info.initCallTarget.isNone
    | some initSym =>
      match certRoots.find? (fun r => r.name == initSym), info.initCallTarget with
      | some r, some tgt => r.codeVA == tgt && r.arity == 0
      | _, _             => false
  if !initOk then none
  else
    match findExportFirstMatch cliMainTok info.exports with
    | some eCli =>
      -- Route A present: must be certified arity-0 single-value return
      match certRoots.find? (fun r => r.name == "xa-cli-main") with
      | some rCli =>
        if eCli.codePtr == rCli.codeVA && eCli.arity == 0 && rCli.arity == 0 &&
           eCli.retShape == 1 && rCli.retShape == 1 then
          some { routeA := some "xa-cli-main", routeB := [], routeC := none }
        else none
      | none => none
    | none =>
      -- Route B & Route C
      let routeB := certRoots.filterMap (fun r =>
        match findExportFirstMatch r.name.toUTF8.toList info.exports with
        | some e => if checkRouteBExport info r e then some r.name else none
        | none   => none)
      let routeC := initRoot
      some { routeA := none, routeB := routeB, routeC := routeC }

/-- Static non-vacuous launcher coverage gate (`LauncherCoverageNonempty`). -/
def launcherCoverageNonempty (rt : LauncherRouteTable) : Bool :=
  rt.routeA.isSome || !rt.routeB.isEmpty || rt.routeC.isSome

/-- Two-pass CLI invocation classification matching stock `_start` (`ParsedCliInvocation`). -/
inductive ParsedCliRoute where
  | routeA
  | routeB (name : String) (arity : Nat)
  | routeC (initSym : String)
  deriving DecidableEq, Repr

/-- Check whether `argv` selects a covered route in `rt` with compatible aliases and launch envelope. -/
def ParsedCliInvocation (info : GroundedLauncherInfo) (rt : LauncherRouteTable)
    (argv : List (List UInt8)) (route : ParsedCliRoute) : Prop :=
  fitsLinuxLaunchEnvelope argv = true ∧
  match route with
  | .routeA =>
    rt.routeA = some "xa-cli-main" ∧ argv = [progTok]
  | .routeB name arity =>
    name ∈ rt.routeB ∧
    argv = canonicalRouteBArgv name.toUTF8.toList arity ∧
    ¬ (name.toUTF8.toList ∈ pass1ForbiddenTokens) ∧
    (arity = 0 ∨ (info.applyListAlias ≠ .zero ∧ info.marshallingReal = true))
  | .routeC initSym =>
    rt.routeA = none ∧ rt.routeC = some initSym ∧ argv = [progTok]

/-- Proved constructive realizability theorem (`0 sorry`):
    whenever `buildLauncherRouteTable info certRoots initRoot = some rt` and
    `launcherCoverageNonempty rt = true`, there constructively exists BOTH a concrete legal
    `argv` within `fitsLinuxLaunchEnvelope` AND a matching `route : ParsedCliRoute`
    satisfying `ParsedCliInvocation info rt argv route`! -/
theorem launcherCoverage_realizable_argv (info : GroundedLauncherInfo)
    (certRoots : List CertRootSpec) (initRoot : Option String) (rt : LauncherRouteTable)
    (hBuild : buildLauncherRouteTable info certRoots initRoot = some rt)
    (hNonEmpty : launcherCoverageNonempty rt = true) :
    ∃ argv route, ParsedCliInvocation info rt argv route := by
  have hProg : fitsLinuxLaunchEnvelope [progTok] = true := by decide
  unfold buildLauncherRouteTable at hBuild
  simp only [Option.ite_none_left_eq_some] at hBuild
  obtain ⟨_, hBuild⟩ := hBuild
  cases hCli : findExportFirstMatch cliMainTok info.exports with
  | some eCli =>
    simp only [hCli] at hBuild
    cases hFind : certRoots.find? (fun r => r.name == "xa-cli-main") with
    | none => simp [hFind] at hBuild
    | some rCli =>
      simp only [hFind, Option.ite_none_right_eq_some] at hBuild
      obtain ⟨_, hRt⟩ := hBuild
      injection hRt with hEq; subst hEq
      exact ⟨[progTok], .routeA, hProg, rfl, rfl⟩
  | none =>
    simp only [hCli] at hBuild
    injection hBuild with hRt; subst hRt
    simp only [launcherCoverageNonempty, Option.isSome_none, Bool.false_or, Bool.or_eq_true] at hNonEmpty
    rcases hNonEmpty with hB | hC
    · cases hList : certRoots.filterMap (fun r =>
          match findExportFirstMatch r.name.toUTF8.toList info.exports with
          | some e => if checkRouteBExport info r e then some r.name else none
          | none => none) with
      | nil => rw [hList] at hB; simp at hB
      | cons nm rest =>
        have hMem : nm ∈ certRoots.filterMap (fun r =>
            match findExportFirstMatch r.name.toUTF8.toList info.exports with
            | some e => if checkRouteBExport info r e then some r.name else none
            | none => none) := by rw [hList]; exact List.mem_cons_self
        rw [List.mem_filterMap] at hMem
        obtain ⟨r, _, hR⟩ := hMem
        cases hFE : findExportFirstMatch r.name.toUTF8.toList info.exports with
        | none => rw [hFE] at hR; simp at hR
        | some e =>
          simp only [hFE, Option.ite_none_right_eq_some] at hR
          obtain ⟨hChk, hNm⟩ := hR
          injection hNm with hNmEq; subst hNmEq
          simp only [checkRouteBExport, Bool.and_eq_true, Bool.not_eq_true', Bool.or_eq_true,
            beq_iff_eq, bne_iff_ne, decide_eq_true_eq] at hChk
          obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, ⟨hNotForb, _⟩⟩, ⟨_, hEnv⟩⟩, _⟩, hAlias⟩ := hChk
          have hNotMem : ¬ (r.name.toUTF8.toList ∈ pass1ForbiddenTokens) := by
            intro hm
            have hC : (pass1ForbiddenTokens.contains r.name.toUTF8.toList) = true :=
              List.elem_eq_true_of_mem hm
            rw [hNotForb] at hC; cases hC
          have hAliasP : r.arity = 0 ∨ (info.applyListAlias ≠ .zero ∧ info.marshallingReal = true) := by
            rcases hAlias with h0 | ⟨hNZ, hMR⟩
            · exact Or.inl h0
            · exact Or.inr ⟨hNZ, hMR⟩
          exact ⟨canonicalRouteBArgv r.name.toUTF8.toList r.arity, .routeB r.name r.arity,
            hEnv, List.mem_cons_self, rfl, hNotMem, hAliasP⟩
    · cases hIR : initRoot with
      | none => simp [hIR] at hC
      | some sym =>
        exact ⟨[progTok], .routeC sym, hProg, rfl, rfl, rfl⟩

end Alien.Tv.X64

#print axioms Alien.Tv.X64.Elf64Image.parseElf64Packed_rx_rw_disjoint
#print axioms Alien.Tv.X64.launcherCoverage_realizable_argv
