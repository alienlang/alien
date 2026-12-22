/-
  TvElfObj.lean -- Verified ELF64 `ET_REL` Relocatable Object Decoder & Structural Binder
  Over Balanced 256-Byte GMP Nat ByteTree (O(B/256) slice equality, zero sorry).

  Zero sorry, standard Lean axioms only (propext, Classical.choice, Quot.sound),
  zero native_decide, Init-only.

  Provides fail-closed structural and cryptographic commitment of ELF64 `.o` C-ABI object
  binaries produced by `alien --lib --out-obj` for x86-64 (`e_machine = 62`) and AArch64
  (`e_machine = 183`):
  - Complete 64-byte `Elf64_Ehdr` validation (`ET_REL`, class, endianness, `EI_OSABI`,
    `EI_ABIVERSION`, zero `EI_PAD`, `e_flags == 0`, bounds).
  - Strict positive 12-section allowlist (`""`, `.text`, `.data`, `.rodata`, `.bss`,
    `.rela.text`, `.rela.data`, `.symtab`, `.strtab`, `.shstrtab`, mandatory non-exec
    `.note.GNU-stack`, optional non-alloc `.note.alien.leaf`) with zero duplicates, exact
    section flags (`SHF_ALLOC|SHF_EXECINSTR` on `.text`, `SHF_ALLOC|SHF_WRITE` on `.data`/`.bss`,
    `SHF_ALLOC` on `.rodata`, `0` on `.note.*`), committed power-of-2 alignments, committed
    `.bss` size, and O(S log S) pairwise-disjoint file spans (disjoint from section header table).
  - 100% byte-for-byte commitment of `.text`, `.data`, and `.rodata` via O(leaves) GMP-chunked
    `checkBtSliceEqTrusted`.
  - Strict `.symtab` validation: null entry 0, `sh_info` local/global split, `STB_LOCAL`/`STB_GLOBAL`
    only (zero `STB_WEAK`), `STT_NOTYPE`/`OBJECT`/`FUNC`/`SECTION` only (zero `STT_GNU_IFUNC`,
    zero `STT_FILE`), `st_other == 0` (`STV_DEFAULT`) on every symbol, zero `SHN_COMMON`/`SHN_ABS`/
    `SHN_XINDEX`, `st_value == 0` on every `STT_SECTION` symbol, section-relative bounds, NUL-terminated
    `.strtab` validity, O(S log S) duplicate-name rejection across ALL local and global symbols,
    `STT_FUNC` required on every defined global, exact global symbol table match, and O((S+V) log S)
    exact verified function symbol presence in `.text`.
  - Strict `.rela.text` & `.rela.data` validation: non-zero `r_sym`, split text/data machine-specific
    relocation type allowlists, AArch64 4-byte instruction alignment, target section bounds, `.bss`
    target `symValue + addend` bounds, O(R log R) non-overlapping patch intervals, and exact 1-to-1
    equality pinning full target symbol identity `(symName, symSecName, symValue, symType, symBind)`.
  - O(B_names * log N * log |strtab|) `StrBst`-indexed cross-module export binding (zero-copy `.strtab`
    byte spans, zero BigNat rebuilding) linking every certified C export to `srcMod`, `mirMod`,
    a global `.text` `STT_FUNC` symbol, and its verified inner body symbol.
-/

import TvSemantics
import TvStage2
import TvWasmDecode

namespace AlienTV

-- ============================================================================
-- 1. ELF64 Object Specification & Expectation Structures
-- ============================================================================

structure Elf64SymExpect where
  name : String
  secName : String -- ".text", ".data", ".rodata", ".bss", "" (SHN_UNDEF)
  symBind : Nat    -- 0=LOCAL, 1=GLOBAL (STB_WEAK=2 forbidden)
  symType : Nat    -- 0=NOTYPE, 1=OBJECT, 2=FUNC, 3=SECTION (STT_GNU_IFUNC forbidden)
  value : Nat
  size : Nat
  deriving Repr, BEq, DecidableEq

structure Elf64RelaExpect where
  rOffset : Nat
  symName : String
  symSecName : String -- target symbol's section name (".text", ".data", ".rodata", ".bss", "" for UND)
  symValue : Nat      -- target symbol's st_value (0 for STT_SECTION and SHN_UNDEF)
  symType : Nat       -- target symbol's STT_* (0..3)
  symBind : Nat       -- target symbol's STB_* (0 or 1)
  rType : Nat
  rAddend : Int
  deriving Repr, BEq, DecidableEq

structure Elf64ExportExpect where
  cSym : String
  airFn : String
  mirLbl : String
  hasLeafFast : Bool
  deriving Repr, BEq, DecidableEq

structure Elf64ObjSpec where
  eMachine : Nat                  -- 62 (x86-64) or 183 (aarch64)
  textAlign : Nat                 -- exact .text sh_addralign (power of 2, >= 16)
  dataAlign : Nat                 -- exact .data sh_addralign (power of 2, or 0 if absent)
  rodataAlign : Nat               -- exact .rodata sh_addralign (power of 2, or 0 if absent)
  bssAlign : Nat                  -- exact .bss sh_addralign (power of 2, or 0 if absent)
  expectedBssSize : Nat           -- exact .bss sh_size (0 if absent)
  expectedTextBT : ByteTree
  expectedTextLen : Nat
  expectedDataBT : ByteTree
  expectedDataLen : Nat
  expectedRodataBT : ByteTree
  expectedRodataLen : Nat
  globalSyms : List Elf64SymExpect
  verifiedFnSyms : List Elf64SymExpect
  textRelocs : List Elf64RelaExpect
  dataRelocs : List Elf64RelaExpect
  certifiedExports : List Elf64ExportExpect
  deriving Repr, BEq, DecidableEq

-- ============================================================================
-- 2. Fast ByteTree Structural Helpers, Multi-Byte Readers & O(leaves) Slice Eq
-- ============================================================================

/-- Single-pass O(N) well-formedness and byte-length check (`some totalLen` iff every `.node ll l r` has `ll = l.byteLen`). -/
def ByteTree.checkWF? : ByteTree → Option Nat
  | .leaf _ n => some n
  | .node ll l r =>
      match l.checkWF?, r.checkWF? with
      | some lLen, some rLen => if Nat.beq ll lLen then some (Nat.add ll rLen) else none
      | _, _ => none

/-- Check that every internal `ByteTree.node` caches the exact `byteLen` of its left subtree. -/
def ByteTree.wellFormed (bt : ByteTree) : Bool :=
  bt.checkWF?.isSome

/-- Mask `val` to its low `n` bytes (discarding any high bits above `n * 8`). -/
def maskBytes (val n : Nat) : Nat :=
  Nat.land val (Nat.sub (Nat.shiftLeft 1 (Nat.mul n 8)) 1)

/-- Check that `n` is a positive power of two (`n > 0 && (n & (n - 1)) == 0`). -/
def isPowerOfTwo (n : Nat) : Bool :=
  n > 0 && Nat.beq (Nat.land n (Nat.sub n 1)) 0

/-- Read `k` little-endian bytes starting at offset `i` as a single GMP `Nat` in O(log B) tree descents. -/
def ByteTree.readLeNat : ByteTree → Nat → Nat → Nat
  | _, _, 0 => 0
  | .leaf val n, i, k =>
      if Nat.ble n i then 0
      else if Nat.ble (Nat.add i k) n then maskBytes (Nat.shiftRight val (Nat.mul i 8)) k
      else maskBytes (Nat.shiftRight val (Nat.mul i 8)) (Nat.sub n i)
  | .node ll l r, i, k =>
      if Nat.ble (Nat.add i k) ll then l.readLeNat i k
      else if Nat.ble ll i then r.readLeNat (Nat.sub i ll) k
      else
        let loLen := Nat.sub ll i
        let lo := l.readLeNat i loLen
        let hi := r.readLeNat 0 (Nat.sub k loLen)
        Nat.lor lo (Nat.shiftLeft hi (Nat.mul loLen 8))

/-- Read an unsigned 16-bit little-endian integer at `pos`. -/
def readU16LE (bt : ByteTree) (pos : Nat) : Nat :=
  bt.readLeNat pos 2

/-- Read an unsigned 32-bit little-endian integer at `pos`. -/
def readU32LE (bt : ByteTree) (pos : Nat) : Nat :=
  bt.readLeNat pos 4

/-- Read an unsigned 64-bit little-endian integer at `pos`. -/
def readU64LE (bt : ByteTree) (pos : Nat) : Nat :=
  bt.readLeNat pos 8

/-- Precomputed masks for 24-byte ELF64 records (`Elf64_Sym`, `Elf64_Rela`) and 64-bit two's complement. -/
def mask192 : Nat := 0xffffffffffffffffffffffffffffffffffffffffffffffff
def pow2_63 : Nat := 0x8000000000000000
def pow2_64 : Nat := 0x10000000000000000

/-- Pull `need` bytes from a `(val, len)` leaf stream, accumulating little-endian into `acc` at `shift`. -/
def pullBytesAux (need shift acc : Nat) : List (Nat × Nat) → Option (Nat × List (Nat × Nat))
  | [] => if Nat.beq need 0 then some (acc, []) else none
  | (v, n) :: rest =>
      if Nat.beq n 0 then pullBytesAux need shift acc rest
      else if Nat.ble need n then
        let lo := Nat.land v (Nat.sub (Nat.shiftLeft 1 (Nat.mul need 8)) 1)
        let acc' := Nat.lor acc (Nat.shiftLeft lo shift)
        let rest' := if Nat.beq n need then rest else (Nat.shiftRight v (Nat.mul need 8), Nat.sub n need) :: rest
        some (acc', rest')
      else
        let acc' := Nat.lor acc (Nat.shiftLeft v shift)
        pullBytesAux (Nat.sub need n) (Nat.add shift (Nat.mul n 8)) acc' rest

/-- Fast O(1)-amortized 24-byte record reader over a flattened leaf stream (zero `ByteTree` descents!). -/
def pull24Bytes : List (Nat × Nat) → Option (Nat × List (Nat × Nat))
  | [] => none
  | (v, n) :: rest =>
      if Nat.ble 24 n then
        let w := Nat.land v mask192
        let rest' := if Nat.beq n 24 then rest else (Nat.shiftRight v 192, Nat.sub n 24) :: rest
        some (w, rest')
      else
        pullBytesAux 24 0 0 ((v, n) :: rest)

/-- Convert an unsigned 64-bit natural number to exact signed two's-complement `Int`. -/
def u64ToS64 (u : Nat) : Int :=
  if Nat.ble pow2_63 u then Int.ofNat u - Int.ofNat pow2_64 else Int.ofNat u

/-- Read a signed 64-bit little-endian two's-complement integer at `pos`. -/
def readS64LE (bt : ByteTree) (pos : Nat) : Int :=
  u64ToS64 (readU64LE bt pos)

/-- Count leading non-NUL bytes in little-endian `cur` up to `rem`, returning `(count, foundNul)` in pure `Nat` primitives! -/
def scanNulLenAux (cur cnt : Nat) : Nat → Nat × Bool
  | 0 => (cnt, false)
  | rem + 1 =>
      if Nat.beq (Nat.land cur 255) 0 then (cnt, true)
      else scanNulLenAux (Nat.shiftRight cur 8) (Nat.add cnt 1) rem

/-- Bounded chunked NUL-terminated C-string length scanner over `[pos, lim)` using fixed 32-byte chunks
    (zero growing BigNat rebuilds: O(L * log |bt|) in symbol-name length `L`). -/
def scanCStringLenAux (bt : ByteTree) (pos lim byteCnt : Nat) : Nat → Option Nat
  | 0 => none
  | fuel + 1 =>
      if Nat.ble lim pos then none
      else
        let rem := Nat.sub lim pos
        let chunkLen := if Nat.ble 32 rem then 32 else rem
        let chunk := bt.readLeNat pos chunkLen
        let (n, found) := scanNulLenAux chunk 0 chunkLen
        let byteCnt' := Nat.add byteCnt n
        if found then some byteCnt'
        else scanCStringLenAux bt (Nat.add pos chunkLen) lim byteCnt' fuel

/-- Scan a bounded NUL-terminated C string at `base + off` strictly within `[base, lim)`, returning its
    exact byte length without building a growing packed `Nat`. -/
def scanCStringLenTrusted? (bt : ByteTree) (btLen base lim off : Nat) : Option Nat :=
  let start := Nat.add base off
  if Nat.ble lim start || !Nat.ble lim btLen then none
  else
    let rem := Nat.sub lim start
    scanCStringLenAux bt start lim 0 (Nat.add (Nat.div rem 32) 2)

/-- Bounded chunked NUL-terminated packed-`Nat` reader strictly for short fixed-length section names (`<= 16` B). -/
def readShortSecNameTrusted? (bt : ByteTree) (btLen base lim off : Nat) : Option (Nat × Nat) :=
  let start := Nat.add base off
  if Nat.ble lim start || !Nat.ble lim btLen then none
  else
    let rem := Nat.sub lim start
    let chunkLen := if Nat.ble 17 rem then 17 else rem
    let chunk := bt.readLeNat start chunkLen
    let (n, found) := scanNulLenAux chunk 0 chunkLen
    if found then some (if Nat.beq n chunkLen then chunk else maskBytes chunk n, n)
    else none

/-- Pack at most 32 bytes from a `List UInt8` into a fixed-width (`<= 256`-bit) little-endian `Nat` chunk,
    returning `(chunkVal, chunkLen, rest, hasZeroByte)`. Never constructs an unbounded BigNat. -/
def packChunk32Aux (shift acc : Nat) : Nat → List UInt8 → Nat × Nat × List UInt8 × Bool
  | 0, bs => (acc, Nat.div shift 8, bs, false)
  | _, [] => (acc, Nat.div shift 8, [], false)
  | rem + 1, b :: bs =>
      let n := b.toNat
      if Nat.beq n 0 then (0, 0, [], true)
      else packChunk32Aux (Nat.add shift 8) (Nat.lor acc (Nat.shiftLeft n shift)) rem bs

/-- Fixed-width 32-byte-chunked lexicographic comparator of two equal-length `.strtab` spans `[off1..off1+rem)`
    and `[off2..off2+rem)` in `O(rem * log |strtab|)` with zero growing BigNat work. -/
def cmpSpanSpanEqLenAux (bt : ByteTree) (off1 off2 rem : Nat) : Nat → Ordering
  | 0 => .eq
  | fuel + 1 =>
      if Nat.beq rem 0 then .eq
      else
        let c := if Nat.ble 32 rem then 32 else rem
        let v1 := bt.readLeNat off1 c
        let v2 := bt.readLeNat off2 c
        if Nat.beq v1 v2 then
          cmpSpanSpanEqLenAux bt (Nat.add off1 c) (Nat.add off2 c) (Nat.sub rem c) fuel
        else if !Nat.ble v2 v1 then .lt
        else .gt

/-- Total ordering on `.strtab` byte spans `(off, len)` by `(len, chunked-LE-bytes)` in `O(min(l1,l2) * log |strtab|)`. -/
def cmpSpanSpan (bt : ByteTree) (off1 len1 off2 len2 : Nat) : Ordering :=
  if !Nat.beq len1 len2 then
    if !Nat.ble len2 len1 then .lt else .gt
  else
    cmpSpanSpanEqLenAux bt off1 off2 len1 (Nat.add (Nat.div len1 32) 2)

/-- Fixed-width 32-byte-chunked comparator between `.strtab` span `[off..off+rem)` and remaining bytes `bs`
    of an expected `String` (length already known equal, zero BigNat growth). -/
def cmpSpanBytesEqLenAux (bt : ByteTree) (off : Nat) : Nat → List UInt8 → Option Ordering
  | 0, [] => some .eq
  | 0, _ => none
  | _, [] => some .eq
  | fuel + 1, bs =>
      let (v2, c, rest, hasZero) := packChunk32Aux 0 0 32 bs
      if hasZero then none
      else
        let v1 := bt.readLeNat off c
        if Nat.beq v1 v2 then cmpSpanBytesEqLenAux bt (Nat.add off c) fuel rest
        else if !Nat.ble v2 v1 then some .lt
        else some .gt

/-- Exact O(L * log |strtab|) comparison of `.strtab` span `(off, len)` against `expected : String`
    (rejects embedded NUL bytes; zero growing BigNat). -/
def spanMatchesString (bt : ByteTree) (off len : Nat) (expected : String) : Bool :=
  let bs := expected.toByteArray.data.toList
  if !Nat.beq len bs.length then false
  else
    match cmpSpanBytesEqLenAux bt off (Nat.add (Nat.div len 32) 2) bs with
    | some .eq => true
    | _ => false

/-- Total ordering between `.strtab` span `(off, len)` and `(expectedBytes, expectedLen)` matching `cmpSpanSpan`. -/
def cmpSpanAgainstBytes (bt : ByteTree) (off len : Nat) (bs : List UInt8) (blen : Nat) : Option Ordering :=
  if !Nat.beq len blen then
    some (if !Nat.ble blen len then .lt else .gt)
  else
    cmpSpanBytesEqLenAux bt off (Nat.add (Nat.div len 32) 2) bs

/-- Pack at most 32 bytes from a `List UInt8` into a fixed-width (`<= 256`-bit) little-endian `Nat` chunk
    (strictly total on all byte lists including NUL; never constructs an unbounded BigNat). -/
def packChunk32RawAux (shift acc : Nat) : Nat → List UInt8 → Nat × List UInt8
  | 0, bs => (acc, bs)
  | _, [] => (acc, [])
  | rem + 1, b :: bs =>
      packChunk32RawAux (Nat.add shift 8) (Nat.lor acc (Nat.shiftLeft b.toNat shift)) rem bs

/-- Fixed-width 32-byte-chunked total ordering on equal-length `List UInt8` matching `cmpSpanSpan`
    (O(min(l1,l2)), zero BigNat, strictly total on all byte lists). -/
def cmpByteListsEqLenAux : Nat → List UInt8 → List UInt8 → Ordering
  | 0, _, _ => .eq
  | _, [], [] => .eq
  | _, [], _ => .lt
  | _, _, [] => .gt
  | fuel + 1, a, b =>
      let (va, ra) := packChunk32RawAux 0 0 32 a
      let (vb, rb) := packChunk32RawAux 0 0 32 b
      if Nat.beq va vb then cmpByteListsEqLenAux fuel ra rb
      else if !Nat.ble vb va then .lt
      else .gt

/-- Total ordering on `List UInt8` using precomputed lengths `la`/`lb` (O(1) on unequal lengths, zero rescans). -/
def cmpByteListsWithLen (a : List UInt8) (la : Nat) (b : List UInt8) (lb : Nat) : Ordering :=
  if !Nat.beq la lb then
    if !Nat.ble lb la then .lt else .gt
  else
    cmpByteListsEqLenAux (Nat.add (Nat.div la 32) 2) a b

def cmpByteLists (a b : List UInt8) : Ordering :=
  cmpByteListsWithLen a a.length b b.length

/-- Pure kernel-reducible byte-by-byte strict total order on `String` (`O(min(|a|, |b|))`, zero BigNat!). -/
def strKeyLt (a b : String) : Bool :=
  match cmpByteLists a.toByteArray.data.toList b.toByteArray.data.toList with
  | .lt => true
  | _ => false

def strKeyLe (a b : String) : Bool :=
  match cmpByteLists a.toByteArray.data.toList b.toByteArray.data.toList with
  | .gt => false
  | _ => true

/-- Decode a `.strtab` span `(off, len)` to `String` strictly for public `readCString?`. -/
def readCharsAux (bt : ByteTree) (pos : Nat) (acc : List Char) : Nat → List Char
  | 0 => acc.reverse
  | rem + 1 => readCharsAux bt (Nat.add pos 1) (Char.ofNat (bt.readLeNat pos 1) :: acc) rem

/-- Read a bounded NUL-terminated C string at `base + off` strictly within `[base, lim)`. -/
def readCString? (bt : ByteTree) (base lim off : Nat) : Option String :=
  match scanCStringLenTrusted? bt bt.byteLen base lim off with
  | none => none
  | some n => some (String.ofList (readCharsAux bt (Nat.add base off) [] n))

/-- Exact O(L * log |bt|) check that the NUL-terminated C string at `bt[base + off .. lim)` equals `expected`,
    using pre-verified `btLen = bt.byteLen` (zero growing BigNat!). -/
def checkCStringEqTrusted (bt : ByteTree) (btLen base lim off : Nat) (expected : String) : Bool :=
  let bs := expected.toByteArray.data.toList
  let n := bs.length
  let start := Nat.add base off
  Nat.ble (Nat.add start (Nat.add n 1)) lim &&
  Nat.ble lim btLen &&
  Nat.beq (bt.readLeNat (Nat.add start n) 1) 0 &&
  spanMatchesString bt start n expected

/-- Exact check that the NUL-terminated C string at `bt[base + off .. lim)` equals `expected`. -/
def checkCStringEq (bt : ByteTree) (base lim off : Nat) (expected : String) : Bool :=
  checkCStringEqTrusted bt bt.byteLen base lim off expected

/-- Collect `(maskedVal, chunkLen)` leaves from `bt` covering `[skip, skip + take)` in forward order. -/
def collectSliceLeavesAux : ByteTree → Nat → Nat → List (Nat × Nat) → List (Nat × Nat)
  | _, _, 0, acc => acc
  | .leaf val n, skip, take, acc =>
      if Nat.ble n skip then acc
      else
        let avail := Nat.sub n skip
        let cnt := if Nat.ble avail take then avail else take
        let chunk := maskBytes (Nat.shiftRight val (Nat.mul skip 8)) cnt
        (chunk, cnt) :: acc
  | .node ll l r, skip, take, acc =>
      if Nat.ble ll skip then
        collectSliceLeavesAux r (Nat.sub skip ll) take acc
      else
        let leftAvail := Nat.sub ll skip
        if Nat.ble take leftAvail then
          collectSliceLeavesAux l skip take acc
        else
          let accR := collectSliceLeavesAux r 0 (Nat.sub take leftAvail) acc
          collectSliceLeavesAux l skip leftAvail accR

/-- Build a balanced `ByteTree` directly from a `(val, len)` leaf list (used to isolate `.strtab` into a tiny 5-level tree!). -/
def mergeBtLayerAux (acc : List (Nat × ByteTree)) : List (Nat × ByteTree) → List (Nat × ByteTree)
  | [] => acc.reverse
  | [x] => (x :: acc).reverse
  | (na, a) :: (nb, b) :: rest =>
      mergeBtLayerAux ((Nat.add na nb, ByteTree.node na a b) :: acc) rest

def buildBtFromLeavesAux : Nat → List (Nat × ByteTree) → ByteTree
  | 0, xs => match xs with | (_, t) :: _ => t | [] => .leaf 0 0
  | _, [] => .leaf 0 0
  | _, [(_, t)] => t
  | fuel + 1, xs => buildBtFromLeavesAux fuel (mergeBtLayerAux [] xs)

def buildSliceByteTree (bt : ByteTree) (off len : Nat) : ByteTree :=
  let ls := (collectSliceLeavesAux bt off len []).map (fun (v, n) => (n, ByteTree.leaf v n))
  buildBtFromLeavesAux (Nat.add ls.length 1) ls

/-- Two-pointer GMP-chunked equality check between two arbitrary-boundary byte-chunk streams. -/
def eqChunkStreamsAux : Nat → List (Nat × Nat) → List (Nat × Nat) → Bool
  | 0, [], [] => true
  | 0, _, _ => false
  | _, [], [] => true
  | _, [], _ => false
  | _, _, [] => false
  | fuel + 1, (v1, n1) :: r1, (v2, n2) :: r2 =>
      if Nat.beq n1 0 then eqChunkStreamsAux fuel r1 ((v2, n2) :: r2)
      else if Nat.beq n2 0 then eqChunkStreamsAux fuel ((v1, n1) :: r1) r2
      else if Nat.beq n1 n2 then
        Nat.beq v1 v2 && eqChunkStreamsAux fuel r1 r2
      else if Nat.ble (Nat.add n1 1) n2 then
        let lo2 := maskBytes v2 n1
        Nat.beq v1 lo2 && eqChunkStreamsAux fuel r1 ((Nat.shiftRight v2 (Nat.mul n1 8), Nat.sub n2 n1) :: r2)
      else
        let lo1 := maskBytes v1 n2
        Nat.beq lo1 v2 && eqChunkStreamsAux fuel ((Nat.shiftRight v1 (Nat.mul n2 8), Nat.sub n1 n2) :: r1) r2

/-- Fast O(leaves) exact byte-for-byte comparison assuming `bt.wellFormed` and `bt.byteLen = btLen` are already verified. -/
def checkBtSliceEqTrusted (bt : ByteTree) (btLen off len : Nat) (expected : ByteTree) : Bool :=
  match expected.checkWF? with
  | none => false
  | some expLen =>
      Nat.beq expLen len &&
      Nat.ble (Nat.add off len) btLen &&
      let xs := collectSliceLeavesAux bt off len []
      let ys := collectSliceLeavesAux expected 0 len []
      eqChunkStreamsAux (Nat.add (Nat.add xs.length ys.length) 1) xs ys

/-- Fast O(leaves) exact byte-for-byte comparison of `bt[off .. off + len)` against `expected[0 .. len)`. -/
def checkBtSliceEq (bt : ByteTree) (off len : Nat) (expected : ByteTree) : Bool :=
  match bt.checkWF? with
  | none => false
  | some btLen => checkBtSliceEqTrusted bt btLen off len expected

-- ============================================================================
-- 3. O(N) Sorted Fast-Path + O(N log N) General Pairwise Disjoint Interval Check
-- ============================================================================

def mergeIntervalsAux : Nat → List (Nat × Nat) → List (Nat × Nat) → List (Nat × Nat) → List (Nat × Nat)
  | 0, xs, ys, acc => acc.reverse ++ xs ++ ys
  | _, [], ys, acc => acc.reverse ++ ys
  | _, xs, [], acc => acc.reverse ++ xs
  | fuel + 1, x :: xs, y :: ys, acc =>
      if x.1 ≤ y.1 then mergeIntervalsAux fuel xs (y :: ys) (x :: acc)
      else mergeIntervalsAux fuel (x :: xs) ys (y :: acc)

def mergeSortIntervalsAux : Nat → List (Nat × Nat) → List (Nat × Nat)
  | 0, xs => xs
  | _, [] => []
  | _, [x] => [x]
  | fuel + 1, xs =>
      let mid := xs.length / 2
      let l := mergeSortIntervalsAux fuel (xs.take mid)
      let r := mergeSortIntervalsAux fuel (xs.drop mid)
      mergeIntervalsAux (l.length + r.length + 1) l r []

def checkSortedIntervalsDisjoint : List (Nat × Nat) → Bool
  | [] => true
  | [(lo, hi)] => Nat.ble lo hi
  | (lo1, hi1) :: (lo2, hi2) :: rest =>
      Nat.ble lo1 hi1 && Nat.ble hi1 lo2 && checkSortedIntervalsDisjoint ((lo2, hi2) :: rest)

def checkRevSortedIntervalsDisjoint : List (Nat × Nat) → Bool
  | [] => true
  | [(lo, hi)] => Nat.ble lo hi
  | (lo1, hi1) :: (lo2, hi2) :: rest =>
      Nat.ble lo1 hi1 && Nat.ble hi2 lo1 && checkRevSortedIntervalsDisjoint ((lo2, hi2) :: rest)

/-- Verify all half-open `[lo, hi)` intervals are valid (`lo <= hi`) and pairwise disjoint
    (O(N) fast-path when ascending or descending; O(N log N) merge-sort fallback otherwise). -/
def checkIntervalsDisjoint (ivs : List (Nat × Nat)) : Bool :=
  if checkRevSortedIntervalsDisjoint ivs || checkSortedIntervalsDisjoint ivs then true
  else checkSortedIntervalsDisjoint (mergeSortIntervalsAux (ivs.length + 1) ivs)

-- ============================================================================
-- 4. ELF64 `ET_REL` Decoded Structures & Pure-Nat Fail-Closed Structural Decoder
-- ============================================================================

structure Elf64Shdr where
  idx : Nat
  nameOff : Nat
  name : String
  shType : Nat
  shFlags : Nat
  shAddr : Nat
  shOff : Nat
  shSize : Nat
  shLink : Nat
  shInfo : Nat
  shAddralign : Nat
  shEntsize : Nat
  deriving Repr, BEq, DecidableEq

/-- Compact raw symbol record storing zero-copy `.strtab` byte span `(stName, nameLen)` (zero growing BigNat!). -/
structure Elf64RawSym where
  stName : Nat
  nameLen : Nat
  secName : String
  symBind : Nat
  symType : Nat
  value : Nat
  size : Nat
  deriving Repr, BEq, DecidableEq

/-- Compact raw relocation record pinning FULL target symbol identity (`symStName`, `symNameLen`, `secName`, `value`, `symType`, `symBind`). -/
structure Elf64RawRela where
  rOffset : Nat
  symStName : Nat
  symNameLen : Nat
  symIsSection : Bool
  symSecName : String
  symValue : Nat
  symType : Nat
  symBind : Nat
  rType : Nat
  rAddend : Int
  deriving Repr, BEq, DecidableEq

/-- Compact balanced indexed tree for O(S) bottom-up construction and O(log S) `r_sym` lookups. -/
inductive Elf64SymTree where
  | empty
  | leaf (s : Elf64RawSym)
  | node (leftCount : Nat) (l r : Elf64SymTree)

def Elf64SymTree.get? : Elf64SymTree → Nat → Option Elf64RawSym
  | .empty, _ => none
  | .leaf s, i => if Nat.beq i 0 then some s else none
  | .node lc l r, i => if Nat.ble lc i then r.get? (Nat.sub i lc) else l.get? i

def mergeElfSymLayerAux (acc : List (Nat × Elf64SymTree)) : List (Nat × Elf64SymTree) → List (Nat × Elf64SymTree)
  | [] => acc.reverse
  | [x] => (x :: acc).reverse
  | (na, a) :: (nb, b) :: rest =>
      mergeElfSymLayerAux ((Nat.add na nb, .node na a b) :: acc) rest

def buildElfSymTreeAux : Nat → List (Nat × Elf64SymTree) → Elf64SymTree
  | 0, xs => match xs with | (_, t) :: _ => t | [] => .empty
  | _, [] => .empty
  | _, [(_, t)] => t
  | fuel + 1, xs => buildElfSymTreeAux fuel (mergeElfSymLayerAux [] xs)

def buildElfSymTree (syms : List Elf64RawSym) : Elf64SymTree :=
  let leaves := syms.map (fun s => (1, Elf64SymTree.leaf s))
  buildElfSymTreeAux (Nat.add leaves.length 1) leaves

structure Elf64ObjDecoded where
  eMachine : Nat
  shnum : Nat
  textSec : Elf64Shdr
  dataSec? : Option Elf64Shdr
  rodataSec? : Option Elf64Shdr
  bssSec? : Option Elf64Shdr
  symtabSec : Elf64Shdr
  strtabSec : Elf64Shdr
  strBT : ByteTree
  relaTextSec? : Option Elf64Shdr
  relaDataSec? : Option Elf64Shdr
  globalSymsRaw : List Elf64RawSym
  textSymsRaw : List Elf64RawSym
  textRelocsRaw : List Elf64RawRela
  dataRelocsRaw : List Elf64RawRela

/-- Split machine-specific ELF64 relocation allowlists & byte widths (`.rela.text` vs `.rela.data`, synchronized with driver). -/
def elf64RelocWidth? (eMachine : Nat) (isData : Bool) (rType : Nat) : Option Nat :=
  if Nat.beq eMachine 62 then
    if isData then
      if Nat.beq rType 1 then some 8 else none
    else
      if Nat.beq rType 2 || Nat.beq rType 4 || Nat.beq rType 9 || Nat.beq rType 10 ||
         Nat.beq rType 11 || Nat.beq rType 41 || Nat.beq rType 42 then some 4
      else if Nat.beq rType 1 then some 8
      else none
  else if Nat.beq eMachine 183 then
    if isData then
      if Nat.beq rType 257 then some 8 else none
    else
      if Nat.beq rType 274 || Nat.beq rType 275 || Nat.beq rType 277 || Nat.beq rType 278 ||
         Nat.beq rType 279 || Nat.beq rType 280 || Nat.beq rType 282 || Nat.beq rType 283 ||
         Nat.beq rType 284 || Nat.beq rType 285 || Nat.beq rType 286 || Nat.beq rType 299 then some 4
      else none
  else none

/-- Precomputed little-endian packed `Nat` constants for the strict 12-section positive allowlist. -/
def secPkText : Nat := 0x747865742e                                 -- ".text" (5)
def secPkData : Nat := 0x617461642e                                 -- ".data" (5)
def secPkRodata : Nat := 0x617461646f722e                           -- ".rodata" (7)
def secPkBss : Nat := 0x7373622e                                    -- ".bss" (4)
def secPkSymtab : Nat := 0x6261746d79732e                           -- ".symtab" (7)
def secPkStrtab : Nat := 0x6261747274732e                           -- ".strtab" (7)
def secPkShstrtab : Nat := 0x62617472747368732e                     -- ".shstrtab" (9)
def secPkRelaText : Nat := 0x747865742e616c65722e                   -- ".rela.text" (10)
def secPkRelaData : Nat := 0x617461642e616c65722e                   -- ".rela.data" (10)
def secPkGnuStack : Nat := 0x6b636174732d554e472e65746f6e2e         -- ".note.GNU-stack" (15)
def secPkAlienLeaf : Nat := 0x6661656c2e6e65696c612e65746f6e2e      -- ".note.alien.leaf" (16)

/-- Strict positive 12-section allowlist mapper (rejects ALL unknown sections, incl. `.jcr`, `.init_array`, `.ctors`, `SHT_GROUP`, `.eh_frame`, `.note.gnu.property`). -/
def allowSecNamePacked? (p n : Nat) : Option String :=
  if n == 0 then some ""
  else if n == 5 && p == secPkText then some ".text"
  else if n == 5 && p == secPkData then some ".data"
  else if n == 7 && p == secPkRodata then some ".rodata"
  else if n == 4 && p == secPkBss then some ".bss"
  else if n == 7 && p == secPkSymtab then some ".symtab"
  else if n == 7 && p == secPkStrtab then some ".strtab"
  else if n == 9 && p == secPkShstrtab then some ".shstrtab"
  else if n == 10 && p == secPkRelaText then some ".rela.text"
  else if n == 10 && p == secPkRelaData then some ".rela.data"
  else if n == 15 && p == secPkGnuStack then some ".note.GNU-stack"
  else if n == 16 && p == secPkAlienLeaf then some ".note.alien.leaf"
  else none

/-- Read one raw 64-byte `Elf64_Shdr` at file offset `pos` in two 32-byte `ByteTree` reads. -/
def readRawShdr (bt : ByteTree) (idx pos : Nat) : Elf64Shdr :=
  let lo := bt.readLeNat pos 32
  let hi := bt.readLeNat (pos + 32) 32
  { idx := idx
    nameOff := lo &&& 0xffffffff
    name := ""
    shType := (lo >>> 32) &&& 0xffffffff
    shFlags := (lo >>> 64) &&& 0xffffffffffffffff
    shAddr := (lo >>> 128) &&& 0xffffffffffffffff
    shOff := (lo >>> 192) &&& 0xffffffffffffffff
    shSize := hi &&& 0xffffffffffffffff
    shLink := (hi >>> 64) &&& 0xffffffff
    shInfo := (hi >>> 96) &&& 0xffffffff
    shAddralign := (hi >>> 128) &&& 0xffffffffffffffff
    shEntsize := (hi >>> 192) &&& 0xffffffffffffffff }

/-- Read all `shnum` raw section headers into a forward-ordered list. -/
def readAllRawShdrsAux (bt : ByteTree) (shoff : Nat) (idx : Nat) (acc : List Elf64Shdr) :
    Nat → List Elf64Shdr
  | 0 => acc.reverse
  | rem + 1 =>
      let sh := readRawShdr bt idx (shoff + idx * 64)
      readAllRawShdrsAux bt shoff (idx + 1) (sh :: acc) rem

/-- Resolve section names against the strict 12-section positive allowlist, validate file bounds,
    enforce SHT_NULL on index 0 and non-empty names on `idx > 0`, and build a `NatMap` index. -/
def resolveAndGuardShdrsAux (bt : ByteTree) (len shstrOff shstrLim : Nat) :
    List Elf64Shdr → List Elf64Shdr → NatMap Elf64Shdr → List (Nat × Nat) →
    Option (List Elf64Shdr × NatMap Elf64Shdr × List (Nat × Nat))
  | [], acc, secMap, spans => some (acc.reverse, secMap, spans)
  | sh :: rest, acc, secMap, spans =>
      match readShortSecNameTrusted? bt len shstrOff shstrLim sh.nameOff with
      | none => none
      | some (p, n) =>
          match allowSecNamePacked? p n with
          | none => none
          | some nm =>
              if sh.idx == 0 then
                if nm != "" || sh.shType != 0 || sh.shSize != 0 || sh.shFlags != 0 || sh.shOff != 0 || sh.shAddr != 0 then
                  none
                else
                  let sh' := { sh with name := "" }
                  resolveAndGuardShdrsAux bt len shstrOff shstrLim rest (sh' :: acc) (secMap.insert 0 sh') spans
              else if nm == "" || sh.shAddr != 0 then
                none
              else
                let sh' := { sh with name := nm }
                if sh'.shType != 8 && sh'.shSize > 0 then
                  if sh'.shOff < 64 || sh'.shOff + sh'.shSize > len then none
                  else
                    resolveAndGuardShdrsAux bt len shstrOff shstrLim rest
                      (sh' :: acc) (secMap.insert sh'.idx sh') ((sh'.shOff, sh'.shOff + sh'.shSize) :: spans)
                else
                  resolveAndGuardShdrsAux bt len shstrOff shstrLim rest
                    (sh' :: acc) (secMap.insert sh'.idx sh') spans

structure Elf64CoreSecs where
  text? : Option Elf64Shdr := none
  data? : Option Elf64Shdr := none
  rodata? : Option Elf64Shdr := none
  bss? : Option Elf64Shdr := none
  symtab? : Option Elf64Shdr := none
  strtab? : Option Elf64Shdr := none
  shstrtab? : Option Elf64Shdr := none
  relaText? : Option Elf64Shdr := none
  relaData? : Option Elf64Shdr := none
  gnuStack? : Option Elf64Shdr := none
  alienLeaf? : Option Elf64Shdr := none

/-- Locate every section from the positive 12-section allowlist while rejecting ANY duplicates. -/
def collectCoreSecsAux : List Elf64Shdr → Elf64CoreSecs → Option Elf64CoreSecs
  | [], cs => some cs
  | sh :: rest, cs =>
      if sh.idx == 0 then collectCoreSecsAux rest cs
      else if sh.name == ".text" then
        if cs.text?.isSome then none else collectCoreSecsAux rest { cs with text? := some sh }
      else if sh.name == ".data" then
        if cs.data?.isSome then none else collectCoreSecsAux rest { cs with data? := some sh }
      else if sh.name == ".rodata" then
        if cs.rodata?.isSome then none else collectCoreSecsAux rest { cs with rodata? := some sh }
      else if sh.name == ".bss" then
        if cs.bss?.isSome then none else collectCoreSecsAux rest { cs with bss? := some sh }
      else if sh.name == ".symtab" then
        if cs.symtab?.isSome then none else collectCoreSecsAux rest { cs with symtab? := some sh }
      else if sh.name == ".strtab" then
        if cs.strtab?.isSome then none else collectCoreSecsAux rest { cs with strtab? := some sh }
      else if sh.name == ".shstrtab" then
        if cs.shstrtab?.isSome then none else collectCoreSecsAux rest { cs with shstrtab? := some sh }
      else if sh.name == ".rela.text" then
        if cs.relaText?.isSome then none else collectCoreSecsAux rest { cs with relaText? := some sh }
      else if sh.name == ".rela.data" then
        if cs.relaData?.isSome then none else collectCoreSecsAux rest { cs with relaData? := some sh }
      else if sh.name == ".note.GNU-stack" then
        if cs.gnuStack?.isSome then none else collectCoreSecsAux rest { cs with gnuStack? := some sh }
      else if sh.name == ".note.alien.leaf" then
        if cs.alienLeaf?.isSome then none else collectCoreSecsAux rest { cs with alienLeaf? := some sh }
      else
        none

/-- Strict worst-case O(B_names * log S * log |strtab|) merge-sort + adjacent-equality check for unique
    `.strtab` symbol name spans `(stName, nameLen)` across ALL local and global symbols (zero growing BigNat!). -/
def spanPairLe (strBT : ByteTree) (a b : Nat × Nat) : Bool :=
  match cmpSpanSpan strBT a.1 a.2 b.1 b.2 with
  | .gt => false
  | _ => true

def mergeSpanNamesAux (strBT : ByteTree) : Nat → List (Nat × Nat) → List (Nat × Nat) → List (Nat × Nat) → List (Nat × Nat)
  | 0, xs, ys, acc => acc.reverse ++ xs ++ ys
  | _, [], ys, acc => acc.reverse ++ ys
  | _, xs, [], acc => acc.reverse ++ xs
  | fuel + 1, x :: xs, y :: ys, acc =>
      if spanPairLe strBT x y then mergeSpanNamesAux strBT fuel xs (y :: ys) (x :: acc)
      else mergeSpanNamesAux strBT fuel (x :: xs) ys (y :: acc)

def sortSpanNamesAux (strBT : ByteTree) : Nat → List (Nat × Nat) → List (Nat × Nat)
  | 0, xs => xs
  | _, [] => []
  | _, [x] => [x]
  | fuel + 1, xs =>
      let mid := Nat.div xs.length 2
      let l := sortSpanNamesAux strBT fuel (xs.take mid)
      let r := sortSpanNamesAux strBT fuel (xs.drop mid)
      mergeSpanNamesAux strBT (Nat.add (Nat.add l.length r.length) 1) l r []

def noAdjDupSpanNames (strBT : ByteTree) : List (Nat × Nat) → Bool
  | [] => true
  | [_] => true
  | a :: b :: rest =>
      match cmpSpanSpan strBT a.1 a.2 b.1 b.2 with
      | .eq => false
      | _ => noAdjDupSpanNames strBT (b :: rest)

/-- Balanced BST of all `.strtab` NUL byte offsets built ONCE in `O(|strtab|)`.
    Answers `nextGe(stName)` in `O(log |strtab|)` with ZERO rescanning of overlapping `.strtab` suffixes! -/
inductive NulBst where
  | empty
  | node (val : Nat) (l r : NulBst)
  deriving Repr

def scanWordNulsAux (word pos : Nat) (acc : List Nat) : Nat → List Nat
  | 0 => acc
  | rem + 1 =>
      let acc' := if Nat.beq (Nat.land word 255) 0 then pos :: acc else acc
      scanWordNulsAux (Nat.shiftRight word 8) (Nat.add pos 1) acc' rem

def collectLeafNulsAux (pos : Nat) : List (Nat × Nat) → List Nat → List Nat
  | [], acc => acc.reverse
  | (w, n) :: rest, acc =>
      collectLeafNulsAux (Nat.add pos n) rest (scanWordNulsAux w pos acc n)

def buildNulBstAux : Nat → List Nat → Nat → NulBst × List Nat
  | 0, xs, _ => (.empty, xs)
  | _, xs, 0 => (.empty, xs)
  | fuel + 1, xs, n =>
      let lsz := Nat.div n 2
      let (lt, rest1) := buildNulBstAux fuel xs lsz
      match rest1 with
      | [] => (lt, [])
      | v :: rest2 =>
          let (rt, rest3) := buildNulBstAux fuel rest2 (Nat.sub (Nat.sub n lsz) 1)
          (.node v lt rt, rest3)

def buildNulBst (sortedNuls : List Nat) : NulBst :=
  let n := sortedNuls.length
  (buildNulBstAux (Nat.add n 1) sortedNuls n).1

/-- Return the smallest NUL offset `>= target` in `O(log |strtab|)`. -/
def NulBst.nextGe : NulBst → Nat → Option Nat
  | .empty, _ => none
  | .node v l r, target =>
      if Nat.ble target v then
        match l.nextGe target with
        | some lv => some lv
        | none => some v
      else
        r.nextGe target

/-- Decode and validate all `.symtab` entries in strict worst-case O(|strtab| + B_names * log S * log |strtab|) time:
    - Uses single-pass `NulBst` so overlapping `.strtab` suffixes are NEVER rescanned (`O(log |strtab|)` per symbol)
    - `st_other == 0` (`STV_DEFAULT`) on every symbol
    - `symBind ∈ {0, 1}` (no `STB_WEAK`), `symType ∈ {0, 1, 2, 3}` (no `STT_GNU_IFUNC`, no `STT_FILE`)
    - `STT_SECTION` requires local bind, `stName == 0`, `stValue == 0`, `stSize == 0`, valid section
    - zero duplicate non-empty names across ALL local AND global symbols via zero-BigNat byte-span merge-sort
    - defined global symbols MUST be `STT_FUNC` in `.text` with `size > 0`. -/
def decodeSymtabAux (strBT : ByteTree) (strNuls : NulBst) (strSize shnum shInfo textIdx : Nat)
    (secMap : NatMap Elf64Shdr) (idx : Nat) (stream : List (Nat × Nat))
    (allAcc : List Elf64RawSym)
    (textAcc : List Elf64RawSym)
    (namesAcc : List (Nat × Nat))
    (globAcc : List Elf64RawSym) :
    Nat → Option (List Elf64RawSym × List Elf64RawSym × List Elf64RawSym)
  | 0 =>
      let sorted := sortSpanNamesAux strBT (Nat.add namesAcc.length 1) namesAcc
      if noAdjDupSpanNames strBT sorted then some (allAcc.reverse, textAcc, globAcc.reverse) else none
  | rem + 1 =>
      match pull24Bytes stream with
      | none => none
      | some (w, stream') =>
          let stName := Nat.land w 0xffffffff
          let stInfo := Nat.land (Nat.shiftRight w 32) 0xff
          let stOther := Nat.land (Nat.shiftRight w 40) 0xff
          let stShndx := Nat.land (Nat.shiftRight w 48) 0xffff
          let stValue := Nat.land (Nat.shiftRight w 64) 0xffffffffffffffff
          let stSize := Nat.land (Nat.shiftRight w 128) 0xffffffffffffffff
          let bind := Nat.shiftRight stInfo 4
          let symType := Nat.land stInfo 0xf
          if Nat.beq idx 0 then
            if !(Nat.beq stName 0 && Nat.beq stInfo 0 && Nat.beq stOther 0 &&
                 Nat.beq stShndx 0 && Nat.beq stValue 0 && Nat.beq stSize 0) then
              none
            else
              let s0 : Elf64RawSym :=
                { stName := 0, nameLen := 0, secName := "", symBind := 0, symType := 0, value := 0, size := 0 }
              decodeSymtabAux strBT strNuls strSize shnum shInfo textIdx secMap (Nat.add idx 1) stream'
                (s0 :: allAcc) textAcc namesAcc globAcc rem
          else
            let isLoc := !Nat.ble shInfo idx
            let bindOk := if isLoc then Nat.beq bind 0 else Nat.beq bind 1
            let typeOk := Nat.ble symType 3
            if !bindOk || !typeOk || !Nat.beq stOther 0 || Nat.ble strSize stName then none
            else
              let secName? : Option String :=
                if Nat.beq stShndx 0 then
                  if Nat.beq stValue 0 && Nat.beq stSize 0 && !Nat.beq symType 3 then some "" else none
                else if !Nat.ble shnum stShndx then
                  match secMap.find? stShndx with
                  | none => none
                  | some sec =>
                      if Nat.beq symType 3 then
                        if isLoc && Nat.beq stName 0 && Nat.beq stValue 0 && Nat.beq stSize 0 then some sec.name else none
                      else if Nat.ble (Nat.add stValue stSize) sec.shSize then some sec.name
                      else none
                else
                  none
              match secName? with
              | none => none
              | some sName =>
                  let globDefOk :=
                    if isLoc || Nat.beq stShndx 0 then true
                    else Nat.beq stShndx textIdx && Nat.beq symType 2 && stSize > 0
                  if !globDefOk then none
                  else if Nat.beq symType 3 then
                    let raw : Elf64RawSym :=
                      { stName := stName, nameLen := 0, secName := sName, symBind := bind,
                        symType := symType, value := stValue, size := stSize }
                    let textAcc' := if Nat.beq stShndx textIdx then raw :: textAcc else textAcc
                    let globAcc' := if isLoc then globAcc else raw :: globAcc
                    decodeSymtabAux strBT strNuls strSize shnum shInfo textIdx secMap (Nat.add idx 1) stream'
                      (raw :: allAcc) textAcc' namesAcc globAcc' rem
                  else
                    match strNuls.nextGe stName with
                    | none => none
                    | some nulPos =>
                        let n := Nat.sub nulPos stName
                        if Nat.beq n 0 then none
                        else
                          let raw : Elf64RawSym :=
                            { stName := stName, nameLen := n, secName := sName, symBind := bind,
                              symType := symType, value := stValue, size := stSize }
                          let textAcc' := if Nat.beq stShndx textIdx then raw :: textAcc else textAcc
                          let globAcc' := if isLoc then globAcc else raw :: globAcc
                          decodeSymtabAux strBT strNuls strSize shnum shInfo textIdx secMap (Nat.add idx 1) stream'
                            (raw :: allAcc) textAcc' ((stName, n) :: namesAcc) globAcc' rem

/-- Decode and validate all entries of an `SHT_RELA` section from a flattened leaf stream:
    rejects `r_sym == 0`, enforces split text/data relocation allowlists, bounds `.bss`/`.data`/`.rodata`
    target addresses strictly inside their section extent, and pins full target symbol identity
    `(stName, secName, value, symType, symBind)`. -/
def decodeRelaEntriesAux (eMachine : Nat) (isData : Bool) (tsecSize dataSize rodataSize bssSize nsyms : Nat)
    (symTree : Elf64SymTree) (stream : List (Nat × Nat))
    (acc : List Elf64RawRela) (ivs : List (Nat × Nat)) :
    Nat → Option (List Elf64RawRela × List (Nat × Nat))
  | 0 => some (acc.reverse, ivs)
  | rem + 1 =>
      match pull24Bytes stream with
      | none => none
      | some (w, stream') =>
          let rOffset := Nat.land w 0xffffffffffffffff
          let rType := Nat.land (Nat.shiftRight w 64) 0xffffffff
          let rSym := Nat.land (Nat.shiftRight w 96) 0xffffffff
          let rAddend := u64ToS64 (Nat.land (Nat.shiftRight w 128) 0xffffffffffffffff)
          match elf64RelocWidth? eMachine isData rType with
          | none => none
          | some width =>
              let alignOk := if Nat.beq eMachine 183 && !isData then Nat.beq (Nat.mod rOffset 4) 0 else true
              let endOff := Nat.add rOffset width
              if !alignOk || Nat.beq rSym 0 || Nat.ble nsyms rSym || !Nat.ble endOff tsecSize then none
              else
                match symTree.get? rSym with
                | none => none
                | some sym =>
                    let secSz? : Option Nat :=
                      if sym.secName == ".bss" then some bssSize
                      else if sym.secName == ".data" then some dataSize
                      else if sym.secName == ".rodata" then some rodataSize
                      else none
                    let targetBoundsOk := match secSz? with
                      | none => true
                      | some secSz =>
                          let isPcRel := Nat.beq eMachine 62 &&
                            (Nat.beq rType 2 || Nat.beq rType 4 || Nat.beq rType 9 || Nat.beq rType 41 || Nat.beq rType 42)
                          let base := Int.ofNat sym.value + rAddend
                          if isPcRel then
                            decide (-8 ≤ rAddend) && decide (0 ≤ base + 4) && decide (base + 4 ≤ Int.ofNat secSz)
                          else
                            decide (0 ≤ base) && decide (base ≤ Int.ofNat secSz)
                    if !targetBoundsOk then none
                    else
                      let entry : Elf64RawRela :=
                        { rOffset := rOffset
                          symStName := sym.stName
                          symNameLen := sym.nameLen
                          symIsSection := Nat.beq sym.symType 3
                          symSecName := sym.secName
                          symValue := sym.value
                          symType := sym.symType
                          symBind := sym.symBind
                          rType := rType
                          rAddend := rAddend }
                      decodeRelaEntriesAux eMachine isData tsecSize dataSize rodataSize bssSize nsyms symTree stream'
                        (entry :: acc) ((rOffset, endOff) :: ivs) rem

def decodeRelaSection? (bt : ByteTree) (eMachine : Nat) (isData : Bool) (nsyms dataSize rodataSize bssSize : Nat)
    (symTree : Elf64SymTree) (tsecSize : Nat) :
    Option Elf64Shdr → Option (List Elf64RawRela)
  | none => some []
  | some rsec =>
      let nents := rsec.shSize / 24
      let stream := collectSliceLeavesAux bt rsec.shOff rsec.shSize []
      match decodeRelaEntriesAux eMachine isData tsecSize dataSize rodataSize bssSize nsyms symTree stream [] [] nents with
      | none => none
      | some (rels, ivs) =>
          if checkIntervalsDisjoint ivs then some rels else none

/-- Complete fail-closed ELF64 `ET_REL` object decoder and structural validator. -/
def decodeElf64RelObj (bt : ByteTree) (len : Nat) : Option Elf64ObjDecoded :=
  match bt.checkWF? with
  | none => none
  | some btLen =>
  if !Nat.beq btLen len || !Nat.ble 64 len then none
  else
    let ehLo := bt.readLeNat 0 32
    let ehHi := bt.readLeNat 32 32
    let magic := ehLo &&& 0xffffffff
    let eiClass := (ehLo >>> 32) &&& 0xff
    let eiData := (ehLo >>> 40) &&& 0xff
    let eiVer := (ehLo >>> 48) &&& 0xff
    let eiOsabi := (ehLo >>> 56) &&& 0xff
    let eiAbiver := (ehLo >>> 64) &&& 0xff
    let eiPad := (ehLo >>> 72) &&& 0xffffffffffffff
    let eType := (ehLo >>> 128) &&& 0xffff
    let eMachine := (ehLo >>> 144) &&& 0xffff
    let eVersion := (ehLo >>> 160) &&& 0xffffffff
    let eEntry := (ehLo >>> 192) &&& 0xffffffffffffffff
    let ePhoff := ehHi &&& 0xffffffffffffffff
    let eShoff := (ehHi >>> 64) &&& 0xffffffffffffffff
    let eFlags := (ehHi >>> 128) &&& 0xffffffff
    let eEhsize := (ehHi >>> 160) &&& 0xffff
    let ePhentsize := (ehHi >>> 176) &&& 0xffff
    let ePhnum := (ehHi >>> 192) &&& 0xffff
    let eShentsize := (ehHi >>> 208) &&& 0xffff
    let eShnum := (ehHi >>> 224) &&& 0xffff
    let eShstrndx := (ehHi >>> 240) &&& 0xffff
    if magic != 0x464c457f || eiClass != 2 || eiData != 1 || eiVer != 1 ||
       (eiOsabi != 0 && eiOsabi != 3) || eiAbiver != 0 || eiPad != 0 ||
       eType != 1 || (eMachine != 62 && eMachine != 183) || eVersion != 1 ||
       eEntry != 0 || ePhoff != 0 || eFlags != 0 || eEhsize != 64 || ePhentsize != 0 ||
       ePhnum != 0 || eShentsize != 64 || eShnum == 0 || eShnum ≥ 0xff00 ||
       eShstrndx == 0 || eShstrndx ≥ eShnum || eShoff < 64 ||
       eShoff + eShnum * 64 > len then
      none
    else
      let rawShdrs := readAllRawShdrsAux bt eShoff 0 [] eShnum
      let shstr := readRawShdr bt eShstrndx (eShoff + eShstrndx * 64)
      if shstr.shType != 3 || shstr.shSize == 0 || shstr.shOff < 64 ||
         shstr.shOff + shstr.shSize > len then
        none
      else
        match resolveAndGuardShdrsAux bt len shstr.shOff (shstr.shOff + shstr.shSize)
                rawShdrs [] .empty [(eShoff, eShoff + eShnum * 64)] with
        | none => none
        | some (shdrs, secMap, spans) =>
            if !checkIntervalsDisjoint spans then none
            else
              match collectCoreSecsAux shdrs {} with
              | none => none
              | some cs =>
                  match cs.text?, cs.symtab?, cs.strtab?, cs.shstrtab?, cs.gnuStack? with
                  | some textSec, some symtabSec, some strtabSec, some shstrtabSec, some gnuStackSec =>
                      let textOk :=
                        textSec.shType == 1 && textSec.shFlags == 6 &&
                        isPowerOfTwo textSec.shAddralign && textSec.shAddralign ≥ 16
                      let strtabOk :=
                        strtabSec.shType == 3 && strtabSec.shFlags == 0 && strtabSec.shSize > 0 &&
                        bt.getByteD strtabSec.shOff == 0 &&
                        bt.getByteD (strtabSec.shOff + strtabSec.shSize - 1) == 0
                      let shstrtabOk :=
                        shstrtabSec.idx == eShstrndx && shstrtabSec.shType == 3 && shstrtabSec.shFlags == 0
                      let gnuStackOk :=
                        gnuStackSec.shType == 1 && gnuStackSec.shFlags == 0 && gnuStackSec.shSize == 0
                      let alienLeafOk := match cs.alienLeaf? with
                        | none => true
                        | some al => al.shType == 7 && al.shFlags == 0
                      let symtabOk :=
                        symtabSec.shType == 2 && symtabSec.shFlags == 0 && symtabSec.shEntsize == 24 &&
                        symtabSec.shSize > 0 && symtabSec.shSize % 24 == 0 &&
                        symtabSec.shLink == strtabSec.idx
                      let dataOk := match cs.data? with
                        | none => true
                        | some d => d.shType == 1 && d.shFlags == 3 && isPowerOfTwo d.shAddralign
                      let rodataOk := match cs.rodata? with
                        | none => true
                        | some r => r.shType == 1 && r.shFlags == 2 && isPowerOfTwo r.shAddralign
                      let bssOk := match cs.bss? with
                        | none => true
                        | some b => b.shType == 8 && b.shFlags == 3 && isPowerOfTwo b.shAddralign
                      let relaTextOk := match cs.relaText? with
                        | none => true
                        | some rt =>
                            rt.shType == 4 && (rt.shFlags == 0 || rt.shFlags == 0x40) &&
                            rt.shEntsize == 24 && rt.shSize % 24 == 0 &&
                            rt.shLink == symtabSec.idx && rt.shInfo == textSec.idx
                      let relaDataOk := match cs.relaData? with
                        | none => true
                        | some rd =>
                            match cs.data? with
                            | none => false
                            | some d =>
                                rd.shType == 4 && (rd.shFlags == 0 || rd.shFlags == 0x40) &&
                                rd.shEntsize == 24 && rd.shSize % 24 == 0 &&
                                rd.shLink == symtabSec.idx && rd.shInfo == d.idx
                      if !(textOk && strtabOk && shstrtabOk && gnuStackOk && alienLeafOk &&
                           symtabOk && dataOk && rodataOk && bssOk && relaTextOk && relaDataOk) then
                        none
                      else
                        let nsyms := symtabSec.shSize / 24
                        if symtabSec.shInfo == 0 || symtabSec.shInfo > nsyms then none
                        else
                          let symStream := collectSliceLeavesAux bt symtabSec.shOff symtabSec.shSize []
                          let strLeaves := collectSliceLeavesAux bt strtabSec.shOff strtabSec.shSize []
                          let strNuls := buildNulBst (collectLeafNulsAux 0 strLeaves [])
                          let strBT := buildSliceByteTree bt strtabSec.shOff strtabSec.shSize
                          match decodeSymtabAux strBT strNuls strtabSec.shSize eShnum symtabSec.shInfo textSec.idx secMap
                                  0 symStream [] [] [] [] nsyms with
                          | none => none
                          | some (allSyms, textSymsRaw, globalSymsRaw) =>
                              let symTree := buildElfSymTree allSyms
                              let dataSize := match cs.data? with | some d => d.shSize | none => 0
                              let rodataSize := match cs.rodata? with | some r => r.shSize | none => 0
                              let bssSize := match cs.bss? with | some b => b.shSize | none => 0
                              match decodeRelaSection? bt eMachine false nsyms dataSize rodataSize bssSize symTree textSec.shSize cs.relaText?,
                                    decodeRelaSection? bt eMachine true nsyms dataSize rodataSize bssSize symTree dataSize cs.relaData? with
                              | some textRelocsRaw, some dataRelocsRaw =>
                                  some
                                    { eMachine := eMachine
                                      shnum := eShnum
                                      textSec := textSec
                                      dataSec? := cs.data?
                                      rodataSec? := cs.rodata?
                                      bssSec? := cs.bss?
                                      symtabSec := symtabSec
                                      strtabSec := strtabSec
                                      strBT := strBT
                                      relaTextSec? := cs.relaText?
                                      relaDataSec? := cs.relaData?
                                      globalSymsRaw := globalSymsRaw
                                      textSymsRaw := textSymsRaw
                                      textRelocsRaw := textRelocsRaw
                                      dataRelocsRaw := dataRelocsRaw }
                              | _, _ => none
                  | _, _, _, _, _ => none

-- ============================================================================
-- 5. Exact Section Bytes/Aligns/BSS + Symbol/Relocation + O(N log N) Export Check
-- ============================================================================

/-- Check ABI-to-ELF `e_machine` correspondence (`x64Abi -> 62`, `a64Abi -> 183`). -/
def checkAbiMachineMatch (abi : TargetAbi) (eMachine : Nat) : Bool :=
  if abi == x64Abi then eMachine == 62
  else if abi == a64Abi then eMachine == 183
  else false

/-- Check optional section (`.data` or `.rodata`) alignment and byte commitment. -/
def checkOptSecBytes (bt : ByteTree) (btLen : Nat) (sec? : Option Elf64Shdr)
    (expectedAlign : Nat) (expectedBT : ByteTree) (expectedLen : Nat) : Bool :=
  match sec? with
  | none =>
      expectedAlign == 0 && expectedLen == 0 && expectedBT.wellFormed && expectedBT.byteLen == 0
  | some s =>
      s.shAddralign == expectedAlign && s.shSize == expectedLen &&
      (if expectedLen == 0 then expectedBT.wellFormed && expectedBT.byteLen == 0
       else checkBtSliceEqTrusted bt btLen s.shOff s.shSize expectedBT)

/-- Check `.bss` section alignment and exact committed size. -/
def checkBssSection (sec? : Option Elf64Shdr) (expectedAlign expectedSize : Nat) : Bool :=
  match sec? with
  | none => expectedAlign == 0 && expectedSize == 0
  | some s => s.shAddralign == expectedAlign && s.shSize == expectedSize

/-- Exact equality check between a decoded raw symbol and `Elf64SymExpect` via fixed-chunk `.strtab` byte spans. -/
def rawSymMatchesExpect (strBT : ByteTree) (v : Elf64SymExpect) (r : Elf64RawSym) : Bool :=
  Nat.beq r.symBind v.symBind &&
  Nat.beq r.symType v.symType &&
  Nat.beq r.value v.value &&
  Nat.beq r.size v.size &&
  r.secName == v.secName &&
  spanMatchesString strBT r.stName r.nameLen v.name

/-- Exact 1-to-1 equality check between decoded global symbol list and `spec.globalSyms`. -/
def checkGlobalSymsExact (strBT : ByteTree) : List Elf64RawSym → List Elf64SymExpect → Bool
  | [], [] => true
  | r :: rs, e :: es =>
      rawSymMatchesExpect strBT e r && checkGlobalSymsExact strBT rs es
  | _, _ => false

/-- Exact 1-to-1 equality check between decoded relocation list and `List Elf64RelaExpect`,
    pinning FULL target symbol identity (`symName`, `symSecName`, `symValue`, `symType`, `symBind`). -/
def checkRelocsExact (strBT : ByteTree) : List Elf64RawRela → List Elf64RelaExpect → Bool
  | [], [] => true
  | r :: rs, e :: es =>
      Nat.beq r.rOffset e.rOffset &&
      Nat.beq r.rType e.rType &&
      r.rAddend == e.rAddend &&
      r.symSecName == e.symSecName &&
      Nat.beq r.symValue e.symValue &&
      Nat.beq r.symType e.symType &&
      Nat.beq r.symBind e.symBind &&
      (if r.symIsSection then e.symName == ""
       else spanMatchesString strBT r.symStName r.symNameLen e.symName) &&
      checkRelocsExact strBT rs es
  | _, _ => false

/-- Strict worst-case O(B_names * log N * log |strtab|) merge-sort + two-pointer verified `.text` symbol matcher:
    orders BOTH raw `.text` symbols and expected symbols lexicographically by `(value, nameLen, chunked-LE-bytes)`.
    Because all non-section names in `.symtab` are proven unique by `decodeSymtabAux`, every `(value, name)`
    key is strictly unique, so the two-pointer scan visits each entry at most once with ZERO BigNat rebuilding! -/
def rawSymKeyLe (strBT : ByteTree) (a b : Elf64RawSym) : Bool :=
  if !Nat.beq a.value b.value then Nat.ble a.value b.value
  else
    match cmpSpanSpan strBT a.stName a.nameLen b.stName b.nameLen with
    | .gt => false
    | _ => true

def mergeRawSymsByKeyAux (strBT : ByteTree) : Nat → List Elf64RawSym → List Elf64RawSym → List Elf64RawSym → List Elf64RawSym
  | 0, xs, ys, acc => acc.reverse ++ xs ++ ys
  | _, [], ys, acc => acc.reverse ++ ys
  | _, xs, [], acc => acc.reverse ++ xs
  | fuel + 1, x :: xs, y :: ys, acc =>
      if rawSymKeyLe strBT x y then
        mergeRawSymsByKeyAux strBT fuel xs (y :: ys) (x :: acc)
      else
        mergeRawSymsByKeyAux strBT fuel (x :: xs) ys (y :: acc)

def sortRawSymsByKeyAux (strBT : ByteTree) : Nat → List Elf64RawSym → List Elf64RawSym
  | 0, xs => xs
  | _, [] => []
  | _, [x] => [x]
  | fuel + 1, xs =>
      let mid := Nat.div xs.length 2
      let l := sortRawSymsByKeyAux strBT fuel (xs.take mid)
      let r := sortRawSymsByKeyAux strBT fuel (xs.drop mid)
      mergeRawSymsByKeyAux strBT (Nat.add (Nat.add l.length r.length) 1) l r []

abbrev BytesSymExpect := Elf64SymExpect × List UInt8 × Nat

def expSymKeyLe (a b : BytesSymExpect) : Bool :=
  if !Nat.beq a.1.value b.1.value then Nat.ble a.1.value b.1.value
  else
    match cmpByteListsWithLen a.2.1 a.2.2 b.2.1 b.2.2 with
    | .gt => false
    | _ => true

def mergeExpSymsByKeyAux : Nat → List BytesSymExpect → List BytesSymExpect → List BytesSymExpect → List BytesSymExpect
  | 0, xs, ys, acc => acc.reverse ++ xs ++ ys
  | _, [], ys, acc => acc.reverse ++ ys
  | _, xs, [], acc => acc.reverse ++ xs
  | fuel + 1, x :: xs, y :: ys, acc =>
      if expSymKeyLe x y then
        mergeExpSymsByKeyAux fuel xs (y :: ys) (x :: acc)
      else
        mergeExpSymsByKeyAux fuel (x :: xs) ys (y :: acc)

def sortExpSymsByKeyAux : Nat → List BytesSymExpect → List BytesSymExpect
  | 0, xs => xs
  | _, [] => []
  | _, [x] => [x]
  | fuel + 1, xs =>
      let mid := Nat.div xs.length 2
      let l := sortExpSymsByKeyAux fuel (xs.take mid)
      let r := sortExpSymsByKeyAux fuel (xs.drop mid)
      mergeExpSymsByKeyAux (Nat.add (Nat.add l.length r.length) 1) l r []

def matchSortedExpAgainstRaw (strBT : ByteTree) : Nat → List BytesSymExpect → List Elf64RawSym → Bool
  | 0, [], _ => true
  | 0, _, _ => false
  | _, [], _ => true
  | _, _ :: _, [] => false
  | fuel + 1, (v, vbs, vlen) :: vs, r :: rs =>
      if v.secName != ".text" then false
      else if !Nat.beq r.value v.value then
        if !Nat.ble v.value r.value then
          matchSortedExpAgainstRaw strBT fuel ((v, vbs, vlen) :: vs) rs
        else false
      else
        match cmpSpanAgainstBytes strBT r.stName r.nameLen vbs vlen with
        | some .eq =>
            Nat.beq r.symBind v.symBind &&
            Nat.beq r.symType v.symType &&
            Nat.beq r.size v.size &&
            r.secName == ".text" &&
            matchSortedExpAgainstRaw strBT fuel vs (r :: rs)
        | some .lt =>
            matchSortedExpAgainstRaw strBT fuel ((v, vbs, vlen) :: vs) rs
        | _ => false

/-- Check that every verified function symbol exists in `.symtab` inside `.text` with exact fields.
    Strict worst-case O(B_names * log N * log |strtab|) merge-sort + single-pass two-pointer match (with O(B)
    direct pass when `V <= 8`!). -/
def checkVerifiedFnSymsInSymtab (strBT : ByteTree) (textSymsRaw : List Elf64RawSym) (vs : List Elf64SymExpect) : Bool :=
  if Nat.ble vs.length 8 then
    vs.all (fun v =>
      v.secName == ".text" &&
      textSymsRaw.any (fun r => Nat.beq r.value v.value && rawSymMatchesExpect strBT v r))
  else
    let sRaw := sortRawSymsByKeyAux strBT (Nat.add textSymsRaw.length 1) textSymsRaw
    let pExp := vs.map (fun v => let bs := v.name.toByteArray.data.toList; (v, bs, bs.length))
    let sExp := sortExpSymsByKeyAux (Nat.add pExp.length 1) pExp
    matchSortedExpAgainstRaw strBT (Nat.add (Nat.add sRaw.length sExp.length) 1) sExp sRaw

/-- Balanced string-keyed BST with strict worst-case O(N log N) construction and O(log N) lookup
    (zero hash collisions). -/
inductive StrBst (α : Type) where
  | leaf
  | node (k : String) (v : α) (l r : StrBst α)

def StrBst.find? {α : Type} (q : String) : StrBst α → Option α
  | .leaf => none
  | .node k v l r =>
      if q == k then some v
      else if strKeyLt q k then l.find? q
      else r.find? q

def mergeStrPairsAux {α : Type} : Nat → List (String × α) → List (String × α) → List (String × α) → List (String × α)
  | 0, xs, ys, acc => acc.reverse ++ xs ++ ys
  | _, [], ys, acc => acc.reverse ++ ys
  | _, xs, [], acc => acc.reverse ++ xs
  | fuel + 1, x :: xs, y :: ys, acc =>
      if strKeyLe x.1 y.1 then mergeStrPairsAux fuel xs (y :: ys) (x :: acc)
      else mergeStrPairsAux fuel (x :: xs) ys (y :: acc)

def sortStrPairsAux {α : Type} : Nat → List (String × α) → List (String × α)
  | 0, xs => xs
  | _, [] => []
  | _, [x] => [x]
  | fuel + 1, xs =>
      let mid := Nat.div xs.length 2
      let l := sortStrPairsAux fuel (xs.take mid)
      let r := sortStrPairsAux fuel (xs.drop mid)
      mergeStrPairsAux (Nat.add (Nat.add l.length r.length) 1) l r []

def buildStrBstSortedAux {α : Type} : Nat → List (String × α) → StrBst α
  | 0, _ => .leaf
  | _, [] => .leaf
  | fuel + 1, xs =>
      let mid := Nat.div xs.length 2
      let l := xs.take mid
      match xs.drop mid with
      | [] => .leaf
      | (k, v) :: r => .node k v (buildStrBstSortedAux fuel l) (buildStrBstSortedAux fuel r)

def buildStrBst {α : Type} (xs : List (String × α)) : StrBst α :=
  let sorted := sortStrPairsAux (Nat.add xs.length 1) xs
  buildStrBstSortedAux (Nat.add sorted.length 1) sorted

private theorem strBst_find?_imp_mem_aux {α : Type} (fuel : Nat) (xs : List (String × α)) (q : String) (v : α)
    (h : (buildStrBstSortedAux fuel xs).find? q = some v) : (q, v) ∈ xs := by
  induction fuel generalizing xs with
  | zero => simp [buildStrBstSortedAux, StrBst.find?] at h
  | succ f ih =>
      cases xs with
      | nil => simp [buildStrBstSortedAux, StrBst.find?] at h
      | cons x rest =>
          simp only [buildStrBstSortedAux] at h
          have hsplit : (x :: rest).take (Nat.div (x :: rest).length 2) ++
              (x :: rest).drop (Nat.div (x :: rest).length 2) = x :: rest :=
            List.take_append_drop (Nat.div (x :: rest).length 2) (x :: rest)
          cases hd : (x :: rest).drop (Nat.div (x :: rest).length 2) with
          | nil => rw [hd] at h; simp [StrBst.find?] at h
          | cons kv r =>
              rw [hd] at h hsplit
              simp only [StrBst.find?] at h
              by_cases hqk : (q == kv.1) = true
              · simp only [hqk, ite_true, Option.some.injEq] at h
                have hqeq : q = kv.1 := beq_iff_eq.mp hqk
                have hmem : (q, v) ∈ kv :: r := by
                  cases kv; simp only at hqeq h; subst hqeq; subst h; exact List.mem_cons_self
                rw [← hsplit]; exact List.mem_append_right _ hmem
              · have hqkf : (q == kv.1) = false := Bool.eq_false_iff.mpr hqk
                simp only [hqkf, Bool.false_eq_true, ite_false] at h
                by_cases hlt : strKeyLt q kv.1 = true
                · simp only [hlt, ite_true] at h
                  have hm := ih ((x :: rest).take (Nat.div (x :: rest).length 2)) h
                  rw [← hsplit]; exact List.mem_append_left _ hm
                · have hltf : strKeyLt q kv.1 = false := Bool.eq_false_iff.mpr hlt
                  simp only [hltf, Bool.false_eq_true, ite_false] at h
                  have hm := ih r h
                  rw [← hsplit]; exact List.mem_append_right _ (List.mem_cons_of_mem _ hm)

private theorem mergeStrPairsAux_mem {α : Type} (fuel : Nat) (xs ys acc : List (String × α)) (p : String × α)
    (h : p ∈ mergeStrPairsAux fuel xs ys acc) : p ∈ acc ∨ p ∈ xs ∨ p ∈ ys := by
  induction fuel generalizing xs ys acc with
  | zero =>
      simp only [mergeStrPairsAux, List.mem_append, List.mem_reverse] at h
      rcases h with (h1 | h2) | h3
      · exact Or.inl h1
      · exact Or.inr (Or.inl h2)
      · exact Or.inr (Or.inr h3)
  | succ f ih =>
      cases xs with
      | nil =>
          simp only [mergeStrPairsAux, List.mem_append, List.mem_reverse] at h
          rcases h with h1 | h2
          · exact Or.inl h1
          · exact Or.inr (Or.inr h2)
      | cons x xt =>
          cases ys with
          | nil =>
              simp only [mergeStrPairsAux, List.mem_append, List.mem_reverse] at h
              rcases h with h1 | h2
              · exact Or.inl h1
              · exact Or.inr (Or.inl h2)
          | cons y yt =>
              simp only [mergeStrPairsAux] at h
              split at h
              · rcases ih xt (y :: yt) (x :: acc) h with h1 | h2 | h3
                · rcases List.mem_cons.mp h1 with rfl | ha
                  · exact Or.inr (Or.inl List.mem_cons_self)
                  · exact Or.inl ha
                · exact Or.inr (Or.inl (List.mem_cons_of_mem _ h2))
                · exact Or.inr (Or.inr h3)
              · rcases ih (x :: xt) yt (y :: acc) h with h1 | h2 | h3
                · rcases List.mem_cons.mp h1 with rfl | ha
                  · exact Or.inr (Or.inr List.mem_cons_self)
                  · exact Or.inl ha
                · exact Or.inr (Or.inl h2)
                · exact Or.inr (Or.inr (List.mem_cons_of_mem _ h3))

private theorem sortStrPairsAux_mem {α : Type} (fuel : Nat) (xs : List (String × α)) (p : String × α)
    (h : p ∈ sortStrPairsAux fuel xs) : p ∈ xs := by
  induction fuel generalizing xs with
  | zero => exact h
  | succ f ih =>
      match xs with
      | [] => exact h
      | [x] => exact h
      | x :: y :: rest =>
          simp only [sortStrPairsAux] at h
          rcases mergeStrPairsAux_mem _ _ _ [] p h with h1 | h2 | h3
          · cases h1
          · exact List.mem_of_mem_take (ih _ h2)
          · exact List.mem_of_mem_drop (ih _ h3)

private theorem buildStrBst_find?_mem {α : Type} (xs : List (String × α)) (q : String) (v : α)
    (h : (buildStrBst xs).find? q = some v) : (q, v) ∈ xs :=
  sortStrPairsAux_mem _ xs (q, v) (strBst_find?_imp_mem_aux _ _ q v h)

private theorem list_find?_exists_of_mem {α : Type} (p : α → Bool) :
    ∀ (xs : List α) (a : α), a ∈ xs → p a = true → ∃ b, xs.find? p = some b
  | [], _, h, _ => by cases h
  | x :: xs, a, h, hp => by
      simp only [List.find?_cons]
      cases hpx : p x with
      | true => exact ⟨x, rfl⟩
      | false =>
          rcases List.mem_cons.mp h with rfl | hrest
          · rw [hp] at hpx; cases hpx
          · exact list_find?_exists_of_mem p xs a hrest hp

/-- Strict worst-case O(E log E) distinctness check for export symbol lists via merge-sort + adjacent scan. -/
def noAdjDupStrs : List (String × Unit) → Bool
  | [] => true
  | [_] => true
  | a :: b :: rest => if a.1 == b.1 then false else noAdjDupStrs (b :: rest)

def exportNamesDistinct (ss : List String) : Bool :=
  let ps := ss.map (fun s => (s, ()))
  noAdjDupStrs (sortStrPairsAux (Nat.add ps.length 1) ps)

/-- Strict worst-case O((E + G + F + V) log N) cross-module export binding check: non-empty distinct `cSym` exports,
    each bound to a global `.text` `STT_FUNC` symbol with `size > 0`, both `srcMod` and `mirMod`,
    and its verified inner body symbol in `.text` (zero hash collisions). -/
def checkCertifiedExportsBind (srcMod : AirMod) (mirMod : MirMod) (spec : Elf64ObjSpec) : Bool :=
  let srcMap := buildStrBst (srcMod.funcs.map (fun f => (f.name, f)))
  let mirMap := buildStrBst (mirMod.funcs.map (fun f => (f.name, f)))
  let globMap := buildStrBst (spec.globalSyms.map (fun s => (s.name, s)))
  let verMap := buildStrBst (spec.verifiedFnSyms.map (fun s => (s.name, s)))
  !spec.certifiedExports.isEmpty &&
  exportNamesDistinct (spec.certifiedExports.map (·.cSym)) &&
  spec.certifiedExports.all (fun ce =>
    let globOk := match globMap.find? ce.cSym with
      | some gs => gs.secName == ".text" && gs.symBind == 1 && gs.symType == 2 && gs.size > 0
      | none => false
    let srcOk := (srcMap.find? ce.airFn).isSome
    let mirOk := (mirMap.find? ce.airFn).isSome
    let innerNm := if ce.hasLeafFast then "xa_lf_fast_" ++ ce.cSym else ce.mirLbl
    let innerOk := match verMap.find? innerNm with
      | some s => s.secName == ".text" && s.size > 0
      | none => false
    globOk && srcOk && mirOk && innerOk)

/-- Complete fail-closed ELF64 `ET_REL` object binder checking header, strict 12-section allowlist,
    mandatory NX `.note.GNU-stack`, exact flags/alignments/`.bss` size, exact bytes of `.text`/`.data`/`.rodata`,
    full `.symtab`, full target-pinned `.rela.text`/`.rela.data`, and all certified exports. -/
def checkElf64ObjBind (srcMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (bt : ByteTree) (len : Nat) (spec : Elf64ObjSpec) : Bool :=
  checkAbiMachineMatch abi spec.eMachine &&
  match decodeElf64RelObj bt len with
  | none => false
  | some dec =>
      dec.eMachine == spec.eMachine &&
      dec.textSec.shAddralign == spec.textAlign &&
      dec.textSec.shSize == spec.expectedTextLen &&
      checkBtSliceEqTrusted bt len dec.textSec.shOff dec.textSec.shSize spec.expectedTextBT &&
      checkOptSecBytes bt len dec.dataSec? spec.dataAlign spec.expectedDataBT spec.expectedDataLen &&
      checkOptSecBytes bt len dec.rodataSec? spec.rodataAlign spec.expectedRodataBT spec.expectedRodataLen &&
      checkBssSection dec.bssSec? spec.bssAlign spec.expectedBssSize &&
      checkGlobalSymsExact dec.strBT dec.globalSymsRaw spec.globalSyms &&
      checkVerifiedFnSymsInSymtab dec.strBT dec.textSymsRaw spec.verifiedFnSyms &&
      checkRelocsExact dec.strBT dec.textRelocsRaw spec.textRelocs &&
      checkRelocsExact dec.strBT dec.dataRelocsRaw spec.dataRelocs &&
      checkCertifiedExportsBind srcMod mirMod spec

-- ============================================================================
-- 6. Structural Extraction Lemmas for `TvCompose`
-- ============================================================================

theorem checkElf64ObjBind_decoded (srcMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (bt : ByteTree) (len : Nat) (spec : Elf64ObjSpec)
    (h : checkElf64ObjBind srcMod mirMod abi bt len spec = true) :
    ∃ dec, decodeElf64RelObj bt len = some dec ∧ dec.eMachine = spec.eMachine := by
  simp only [checkElf64ObjBind, Bool.and_eq_true] at h
  cases hdec : decodeElf64RelObj bt len with
  | none => simp [hdec] at h
  | some dec =>
      simp only [hdec, Bool.and_eq_true, beq_iff_eq] at h
      exact ⟨dec, rfl, h.2.1.1.1.1.1.1.1.1.1.1.1⟩

theorem checkElf64ObjBind_export_in_mods (srcMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (bt : ByteTree) (len : Nat) (spec : Elf64ObjSpec)
    (h : checkElf64ObjBind srcMod mirMod abi bt len spec = true)
    (ce : Elf64ExportExpect) (hce : ce ∈ spec.certifiedExports) :
    (∃ fH, findFn? srcMod ce.airFn = some fH) ∧ (∃ fM, findMirFn? mirMod ce.airFn = some fM) := by
  simp only [checkElf64ObjBind, Bool.and_eq_true] at h
  cases hdec : decodeElf64RelObj bt len with
  | none => simp [hdec] at h
  | some dec =>
      simp only [hdec, Bool.and_eq_true] at h
      have hExp := h.2.2
      simp only [checkCertifiedExportsBind, Bool.and_eq_true, List.all_eq_true] at hExp
      have hceOk := hExp.2 ce hce
      constructor
      · have hSrc : ((buildStrBst (srcMod.funcs.map (fun f => (f.name, f)))).find? ce.airFn).isSome = true := hceOk.1.1.2
        cases hf : (buildStrBst (srcMod.funcs.map (fun f => (f.name, f)))).find? ce.airFn with
        | none => rw [hf] at hSrc; cases hSrc
        | some fH =>
            have hmem := buildStrBst_find?_mem _ ce.airFn fH hf
            rcases List.mem_map.mp hmem with ⟨g, hg, heq⟩
            have hnm : g.name = ce.airFn := congrArg Prod.fst heq
            exact list_find?_exists_of_mem (fun f => f.name == ce.airFn) srcMod.funcs g hg (by rw [hnm]; exact beq_self_eq_true _)
      · have hMir : ((buildStrBst (mirMod.funcs.map (fun f => (f.name, f)))).find? ce.airFn).isSome = true := hceOk.1.2
        cases hf : (buildStrBst (mirMod.funcs.map (fun f => (f.name, f)))).find? ce.airFn with
        | none => rw [hf] at hMir; cases hMir
        | some fM =>
            have hmem := buildStrBst_find?_mem _ ce.airFn fM hf
            rcases List.mem_map.mp hmem with ⟨g, hg, heq⟩
            have hnm : g.name = ce.airFn := congrArg Prod.fst heq
            exact list_find?_exists_of_mem (fun f => f.name == ce.airFn) mirMod.funcs g hg (by rw [hnm]; exact beq_self_eq_true _)

#print axioms checkElf64ObjBind_decoded
#print axioms checkElf64ObjBind_export_in_mods

end AlienTV
