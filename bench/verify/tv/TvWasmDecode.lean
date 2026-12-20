/-
  TvWasmDecode.lean -- Verified Wasm32 Binary Decoder & Whole-Module Structural Validator
  Over Balanced 256-Byte GMP Nat ByteTree (O(log B) kernel reads, zero Nat.pow).

  Zero sorry, standard Lean axioms only, zero native_decide, Init-only.

  Fixes & enforces:
  - Strict 5-byte ULEB32 / SLEB32 with canonical final-byte unused-bit checks, and 10-byte SLEB64.
  - Full Sections 0..13 parsing including Section 4 Table `0x70` funcref validation,
    Section 12 DataCount (`dataCount == datas.length`), and Section 13 Tag validation.
  - O(N) reverse-cons local decoding with aggregate local limit (`<= 50000`).
  - Full instruction decoding including `0x43` (`f32.const`), `0x1c` (typed `select`),
    `0xfd` (SIMD128 prefix + sub-opcode + immediates), and strict control-frame depth
    balance ending at trailing `0x0b`.
  - `validateWasmModuleFull`: validates ALL Section 10 bodies (including skipped runtime bodies,
    killing M33a), plus exact direct-only decoding for certified bodies (forbidding
    `call_indirect`/`return_call_indirect`/`table.*`).
-/

import TvSemantics

namespace AlienTV

-- ============================================================================
-- 0. Balanced 256-Byte GMP Nat ByteTree (O(log B) byte reads, zero Nat.pow)
-- ============================================================================

inductive ByteTree where
  | leaf (val : Nat) (len : Nat)
  | node (leftLen : Nat) (l r : ByteTree)
  deriving Repr, BEq, DecidableEq

namespace ByteTree

def byteLen : ByteTree → Nat
  | .leaf _ n => n
  | .node ll _ r => ll + r.byteLen

def getByteD : ByteTree → Nat → UInt8
  | .leaf val n, i =>
      if i < n then UInt8.ofNat ((val >>> (i * 8)) &&& 255) else 0
  | .node ll l r, i =>
      if i < ll then l.getByteD i else r.getByteD (i - ll)

def readBytesAux (bt : ByteTree) (pos : Nat) : Nat → List UInt8 → List UInt8
  | 0, acc => acc.reverse
  | n + 1, acc => readBytesAux bt (pos + 1) n (bt.getByteD pos :: acc)

def readBytes? (bt : ByteTree) (pos len : Nat) : Option (List UInt8) :=
  if pos + len ≤ bt.byteLen then some (readBytesAux bt pos len []) else none

def packChunk (bs : List UInt8) : Nat :=
  let rec go (shift acc : Nat) : List UInt8 → Nat
    | [] => acc
    | b :: rest => go (shift + 8) (acc ||| (b.toNat <<< shift)) rest
  go 0 0 bs

def splitChunks (bs : List UInt8) : List ByteTree :=
  let rec go (fuel : Nat) (rem : List UInt8) (acc : List ByteTree) : List ByteTree :=
    match fuel, rem with
    | 0, _ => acc.reverse
    | _, [] => acc.reverse
    | fuel' + 1, xs =>
        let hd := xs.take 256
        let tl := xs.drop 256
        go fuel' tl (.leaf (packChunk hd) hd.length :: acc)
  go (bs.length + 1) bs []

def mergeLayer : List ByteTree → List ByteTree
  | [] => []
  | [x] => [x]
  | a :: b :: rest => .node a.byteLen a b :: mergeLayer rest

def ofByteList (bs : List UInt8) : ByteTree :=
  let leaves := splitChunks bs
  let rec go : Nat → List ByteTree → ByteTree
    | 0, ts => match ts with | t :: _ => t | [] => .leaf 0 0
    | _, [] => .leaf 0 0
    | _, [t] => t
    | fuel + 1, ts => go fuel (mergeLayer ts)
  go (leaves.length + 1) leaves

end ByteTree

-- ============================================================================
-- 1. Strict Bounded Cursor & Canonical ULEB32 / SLEB32 / SLEB64 Decoders
-- ============================================================================

/-- Strict 5-byte ULEB32 decoder (rejects >5 bytes and non-canonical 5th-byte high bits `>= 16`). -/
def readUleb32Aux (bt : ByteTree) (pos lim shift acc : Nat) : Nat → Option (Nat × Nat)
  | 0 => none
  | fuel + 1 =>
      if pos ≥ lim then none
      else
        let b := (bt.getByteD pos).toNat
        let lo := b &&& 127
        if (b &&& 128) == 0 then
          -- On the 5th byte (shift = 28), only lower 4 bits are valid in u32!
          if shift == 28 && lo ≥ 16 then none
          else some (acc ||| (lo <<< shift), pos + 1)
        else
          if shift ≥ 28 then none
          else readUleb32Aux bt (pos + 1) lim (shift + 7) (acc ||| (lo <<< shift)) fuel

def readUleb (bt : ByteTree) (pos lim : Nat) : Option (Nat × Nat) :=
  readUleb32Aux bt pos lim 0 0 5

/-- Strict 5-byte SLEB32 decoder with canonical final-byte sign-extension bit check. -/
def readSleb32Aux (bt : ByteTree) (pos lim shift : Nat) (acc : Int) : Nat → Option (Int × Nat)
  | 0 => none
  | fuel + 1 =>
      if pos ≥ lim then none
      else
        let b := (bt.getByteD pos).toNat
        let lo := b &&& 127
        let acc' := acc + Int.ofNat lo * Int.ofNat (1 <<< shift)
        let shift' := shift + 7
        if (b &&& 128) == 0 then
          if shift == 28 then
            -- 5th byte of s32: bits 3..6 must all match sign bit (bit 3): either `< 8` (pos) or `>= 120` (neg)
            if lo < 8 then some (acc', pos + 1)
            else if lo ≥ 120 then some (acc' - Int.ofNat (1 <<< shift'), pos + 1)
            else none
          else
            let signed := if (b &&& 64) != 0 then acc' - Int.ofNat (1 <<< shift') else acc'
            some (signed, pos + 1)
        else
          if shift ≥ 28 then none
          else readSleb32Aux bt (pos + 1) lim shift' acc' fuel

def readSleb32 (bt : ByteTree) (pos lim : Nat) : Option (Int × Nat) :=
  readSleb32Aux bt pos lim 0 0 5

/-- Read Wasm 2.0 blocktype: negative tags (`0x40` / valtypes) MUST be a single byte;
    multi-byte encodings MUST be non-negative type indices. -/
def readBlockType (bt : ByteTree) (pos lim : Nat) : Option (Int × Nat) :=
  match readSleb32 bt pos lim with
  | some (v, p1) => if v < 0 && p1 != pos + 1 then none else some (v, p1)
  | none => none

/-- Strict 10-byte SLEB64 decoder with canonical 10th-byte sign-extension bit check. -/
def readSleb64Aux (bt : ByteTree) (pos lim shift : Nat) (acc : Int) : Nat → Option (Int × Nat)
  | 0 => none
  | fuel + 1 =>
      if pos ≥ lim then none
      else
        let b := (bt.getByteD pos).toNat
        let lo := b &&& 127
        let acc' := acc + Int.ofNat lo * Int.ofNat (1 <<< shift)
        let shift' := shift + 7
        if (b &&& 128) == 0 then
          if shift == 63 then
            if lo == 0 then some (acc', pos + 1)
            else if lo == 127 then some (acc' - Int.ofNat (1 <<< shift'), pos + 1)
            else none
          else
            let signed := if (b &&& 64) != 0 then acc' - Int.ofNat (1 <<< shift') else acc'
            some (signed, pos + 1)
        else
          if shift ≥ 63 then none
          else readSleb64Aux bt (pos + 1) lim shift' acc' fuel

def readSleb (bt : ByteTree) (pos lim : Nat) : Option (Int × Nat) :=
  readSleb64Aux bt pos lim 0 0 10

def isValidValType (b : Nat) : Bool :=
  b == 0x7f || b == 0x7e || b == 0x7d || b == 0x7c || b == 0x7b || b == 0x70 || b == 0x6f

def readUtf8Name (bt : ByteTree) (pos lim : Nat) : Option (String × Nat) :=
  match readUleb bt pos lim with
  | none => none
  | some (slen, p1) =>
      if p1 + slen > lim then none
      else
        match bt.readBytes? p1 slen with
        | none => none
        | some bs => some (String.ofList (bs.map (fun b => Char.ofNat b.toNat)), p1 + slen)

-- ============================================================================
-- 2. Wasm32 Section Structures & Canonical Section Ordering (Sections 0..13)
-- ============================================================================

structure WasmFuncType where
  params : List Nat
  rets : List Nat
  deriving Repr, BEq, DecidableEq

structure WasmGlobalDesc where
  valType : Nat
  isMut : Bool
  initVal : Int
  deriving Repr, BEq, DecidableEq

structure WasmExportDesc where
  name : String
  kind : Nat
  idx : Nat
  deriving Repr, BEq, DecidableEq

structure WasmCodeSlice where
  bodyStart : Nat
  bodyLen : Nat
  deriving Repr, BEq, DecidableEq

structure WasmDataSeg where
  memOff : Nat
  dataStart : Nat
  dataLen : Nat
  deriving Repr, BEq, DecidableEq

structure WasmElemSeg where
  tableOff : Nat
  funcIdxs : List Nat
  deriving Repr, BEq, DecidableEq

structure WasmModuleIndex where
  types : List WasmFuncType
  funcTypes : List Nat
  numTables : Nat := 0
  tableInitLimit : Nat
  numMems : Nat := 0
  memInitPages : Nat
  tags : List Nat
  globals : List WasmGlobalDesc
  exports : List WasmExportDesc
  elems : List WasmElemSeg
  dataCount : Option Nat
  codes : List WasmCodeSlice
  datas : List WasmDataSeg
  deriving Repr, BEq, DecidableEq

/-- Canonical Wasm32 section rank (Section 13 Tag sits between 5 and 6; Section 12 DataCount sits between 9 and 10). -/
def wasmSectionRank : Nat → Option Nat
  | 1 => some 1   -- Type
  | 2 => some 2   -- Import
  | 3 => some 3   -- Function
  | 4 => some 4   -- Table
  | 5 => some 5   -- Memory
  | 13 => some 6  -- Tag (EH)
  | 6 => some 7   -- Global
  | 7 => some 8   -- Export
  | 8 => some 9   -- Start
  | 9 => some 10  -- Element
  | 12 => some 11 -- DataCount
  | 10 => some 12 -- Code
  | 11 => some 13 -- Data
  | _ => none

def parseValTypesAux (bt : ByteTree) (pos lim : Nat) (acc : List Nat) : Nat → Option (List Nat × Nat)
  | 0 => some (acc.reverse, pos)
  | n + 1 =>
      if pos ≥ lim then none
      else
        let vt := (bt.getByteD pos).toNat
        if isValidValType vt then parseValTypesAux bt (pos + 1) lim (vt :: acc) n
        else none

def parseTypesAux (bt : ByteTree) (pos lim : Nat) (acc : List WasmFuncType) : Nat → Option (List WasmFuncType)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      if pos ≥ lim || (bt.getByteD pos).toNat != 0x60 then none
      else
        match readUleb bt (pos + 1) lim with
        | none => none
        | some (np, p1) =>
            match parseValTypesAux bt p1 lim [] np with
            | none => none
            | some (ps, p2) =>
                match readUleb bt p2 lim with
                | none => none
                | some (nr, p3) =>
                    match parseValTypesAux bt p3 lim [] nr with
                    | none => none
                    | some (rs, p4) => parseTypesAux bt p4 lim ({ params := ps, rets := rs } :: acc) n

def parseUlebListAux (bt : ByteTree) (pos lim : Nat) (acc : List Nat) : Nat → Option (List Nat × Nat)
  | 0 => some (acc.reverse, pos)
  | n + 1 =>
      match readUleb bt pos lim with
      | none => none
      | some (v, p1) => parseUlebListAux bt p1 lim (v :: acc) n

def parseTagsAux (bt : ByteTree) (pos lim : Nat) (typesArr : Array WasmFuncType) (acc : List Nat) : Nat → Option (List Nat)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      if pos ≥ lim || (bt.getByteD pos).toNat != 0x00 then none
      else
        match readUleb bt (pos + 1) lim with
        | none => none
        | some (tidx, p1) =>
            match typesArr[tidx]? with
            | some ft => if ft.rets.isEmpty then parseTagsAux bt p1 lim typesArr (tidx :: acc) n else none
            | none => none

def parseConstExpr (bt : ByteTree) (pos lim : Nat) : Option (Nat × Int × Nat) :=
  if pos ≥ lim then none
  else
    let op := (bt.getByteD pos).toNat
    if op == 0x41 then
      match readSleb32 bt (pos + 1) lim with
      | some (v, p1) => if p1 < lim && (bt.getByteD p1).toNat == 0x0b then some (0x7f, v, p1 + 1) else none
      | none => none
    else if op == 0x42 then
      match readSleb bt (pos + 1) lim with
      | some (v, p1) => if p1 < lim && (bt.getByteD p1).toNat == 0x0b then some (0x7e, v, p1 + 1) else none
      | none => none
    else if op == 0x44 then
      if pos + 9 < lim && (bt.getByteD (pos + 9)).toNat == 0x0b then some (0x7c, 0, pos + 10) else none
    else if op == 0x43 then
      if pos + 5 < lim && (bt.getByteD (pos + 5)).toNat == 0x0b then some (0x7d, 0, pos + 6) else none
    else none

def parseGlobalsAux (bt : ByteTree) (pos lim : Nat) (acc : List WasmGlobalDesc) : Nat → Option (List WasmGlobalDesc)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      if pos + 2 > lim then none
      else
        let vt := (bt.getByteD pos).toNat
        let mutb := (bt.getByteD (pos + 1)).toNat
        if !isValidValType vt || mutb > 1 then none
        else
          match parseConstExpr bt (pos + 2) lim with
          | none => none
          | some (ceTy, iv, p1) =>
              if ceTy != vt then none
              else parseGlobalsAux bt p1 lim ({ valType := vt, isMut := mutb == 1, initVal := iv } :: acc) n

def parseExportsAux (bt : ByteTree) (pos lim : Nat) (acc : List WasmExportDesc) : Nat → Option (List WasmExportDesc)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      match readUtf8Name bt pos lim with
      | none => none
      | some (nm, p1) =>
          if p1 ≥ lim then none
          else
            let kd := (bt.getByteD p1).toNat
            if kd > 3 then none
            else
              match readUleb bt (p1 + 1) lim with
              | none => none
              | some (idx, p2) => parseExportsAux bt p2 lim ({ name := nm, kind := kd, idx := idx } :: acc) n

def parseElemsAux (bt : ByteTree) (pos lim numTables tableLimit numFuncs : Nat) (acc : List WasmElemSeg) : Nat → Option (List WasmElemSeg)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      if numTables == 0 then none
      else
        match readUleb bt pos lim with
        | some (0, p1) =>
            match parseConstExpr bt p1 lim with
            | none => none
            | some (ceTy, offI, p2) =>
                if ceTy != 0x7f || offI < 0 then none
                else
                  let off := offI.toNat
                  match readUleb bt p2 lim with
                  | none => none
                  | some (cnt, p3) =>
                      if off + cnt > tableLimit then none
                      else
                        match parseUlebListAux bt p3 lim [] cnt with
                        | none => none
                        | some (fidxs, p4) =>
                            if !fidxs.all (fun fi => fi < numFuncs) then none
                            else parseElemsAux bt p4 lim numTables tableLimit numFuncs ({ tableOff := off, funcIdxs := fidxs } :: acc) n
        | _ => none

def parseCodesAux (bt : ByteTree) (pos lim : Nat) (acc : List WasmCodeSlice) : Nat → Option (List WasmCodeSlice)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      match readUleb bt pos lim with
      | none => none
      | some (blen, p1) =>
          if p1 + blen > lim || blen == 0 then none
          else parseCodesAux bt (p1 + blen) lim ({ bodyStart := p1, bodyLen := blen } :: acc) n

def parseDatasAux (bt : ByteTree) (pos lim numMems memBytes : Nat) (acc : List WasmDataSeg) : Nat → Option (List WasmDataSeg)
  | 0 => if pos == lim then some acc.reverse else none
  | n + 1 =>
      if numMems == 0 || memBytes == 0 then none
      else
        match readUleb bt pos lim with
        | some (0, p1) =>
            match parseConstExpr bt p1 lim with
            | none => none
            | some (ceTy, offI, p2) =>
                if ceTy != 0x7f || offI < 0 then none
                else
                  let off := offI.toNat
                  match readUleb bt p2 lim with
                  | none => none
                  | some (dlen, p3) =>
                      if p3 + dlen > lim || off + dlen > memBytes then none
                      else parseDatasAux bt (p3 + dlen) lim numMems memBytes ({ memOff := off, dataStart := p3, dataLen := dlen } :: acc) n
        | _ => none

def parseSectionsLoop (bt : ByteTree) (totalLen : Nat) :
    Nat → Nat → Nat → WasmModuleIndex → Option WasmModuleIndex
  | 0, pos, _, idx =>
      if pos == totalLen && idx.funcTypes.length == idx.codes.length then
        match idx.dataCount with
        | none => some idx
        | some dc => if dc == idx.datas.length then some idx else none
      else none
  | fuel + 1, pos, prevRank, idx =>
      if pos == totalLen then
        if idx.funcTypes.length == idx.codes.length then
          match idx.dataCount with
          | none => some idx
          | some dc => if dc == idx.datas.length then some idx else none
        else none
      else if pos > totalLen then none
      else
        let sid := (bt.getByteD pos).toNat
        match readUleb bt (pos + 1) totalLen with
        | none => none
        | some (slen, sStart) =>
            let sEnd := sStart + slen
            if sEnd > totalLen then none
            else if sid == 0 then
              match readUleb bt sStart sEnd with
              | some (nlen, np) =>
                  if np + nlen ≤ sEnd then parseSectionsLoop bt totalLen fuel sEnd prevRank idx
                  else none
              | none => none
            else
              match wasmSectionRank sid with
              | none => none
              | some rank =>
                  if rank ≤ prevRank then none
                  else
                    match sid with
                    | 1 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseTypesAux bt p1 sEnd [] cnt with
                            | some ts => parseSectionsLoop bt totalLen fuel sEnd rank { idx with types := ts }
                            | none => none
                        | none => none
                    | 2 => -- Zero imports required in v1!
                        match readUleb bt sStart sEnd with
                        | some (0, p1) =>
                            if p1 == sEnd then parseSectionsLoop bt totalLen fuel sEnd rank idx else none
                        | _ => none
                    | 3 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseUlebListAux bt p1 sEnd [] cnt with
                            | some (fts, p2) =>
                                let numTypes := idx.types.length
                                if p2 == sEnd && fts.all (fun t => t < numTypes) then
                                  parseSectionsLoop bt totalLen fuel sEnd rank { idx with funcTypes := fts }
                                else none
                            | none => none
                        | none => none
                    | 4 => -- Table: strictly verify `0x70` funcref elemtype!
                        match readUleb bt sStart sEnd with
                        | some (0, p1) =>
                            if p1 == sEnd then parseSectionsLoop bt totalLen fuel sEnd rank idx else none
                        | some (1, p1) =>
                            if p1 + 2 > sEnd || (bt.getByteD p1).toNat != 0x70 then none
                            else
                              let limKind := (bt.getByteD (p1 + 1)).toNat
                              match readUleb bt (p1 + 2) sEnd with
                              | some (tMin, p2) =>
                                  let okEnd :=
                                    if limKind == 0 then p2 == sEnd
                                    else if limKind == 1 then
                                      match readUleb bt p2 sEnd with
                                      | some (tMax, p3) => tMin ≤ tMax && p3 == sEnd
                                      | none => false
                                    else false
                                  if okEnd then parseSectionsLoop bt totalLen fuel sEnd rank { idx with numTables := 1, tableInitLimit := tMin }
                                  else none
                              | none => none
                        | _ => none
                    | 5 =>
                        match readUleb bt sStart sEnd with
                        | some (1, p1) =>
                            if p1 ≥ sEnd then none
                            else
                              let limKind := (bt.getByteD p1).toNat
                              match readUleb bt (p1 + 1) sEnd with
                              | some (mMin, p2) =>
                                  let okEnd :=
                                    mMin ≤ 65536 &&
                                    if limKind == 0 then p2 == sEnd
                                    else if limKind == 1 then
                                      match readUleb bt p2 sEnd with
                                      | some (mMax, p3) => mMin ≤ mMax && mMax ≤ 65536 && p3 == sEnd
                                      | none => false
                                    else false
                                  if okEnd then parseSectionsLoop bt totalLen fuel sEnd rank { idx with numMems := 1, memInitPages := mMin }
                                  else none
                              | none => none
                        | _ => none
                    | 13 => -- Section 13 (Tag): strictly parse & validate attribute=0, typeIdx, and empty results!
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseTagsAux bt p1 sEnd idx.types.toArray [] cnt with
                            | some tgs => parseSectionsLoop bt totalLen fuel sEnd rank { idx with tags := tgs }
                            | none => none
                        | none => none
                    | 6 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseGlobalsAux bt p1 sEnd [] cnt with
                            | some gs => parseSectionsLoop bt totalLen fuel sEnd rank { idx with globals := gs }
                            | none => none
                        | none => none
                    | 7 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseExportsAux bt p1 sEnd [] cnt with
                            | some exps => parseSectionsLoop bt totalLen fuel sEnd rank { idx with exports := exps }
                            | none => none
                        | none => none
                    | 8 => none -- Start section forbidden!
                    | 9 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseElemsAux bt p1 sEnd idx.numTables idx.tableInitLimit idx.funcTypes.length [] cnt with
                            | some els => parseSectionsLoop bt totalLen fuel sEnd rank { idx with elems := els }
                            | none => none
                        | none => none
                    | 12 => -- Section 12 (DataCount): strictly parse & validate against Section 11!
                        match readUleb bt sStart sEnd with
                        | some (dc, p1) =>
                            if p1 == sEnd then parseSectionsLoop bt totalLen fuel sEnd rank { idx with dataCount := some dc }
                            else none
                        | none => none
                    | 10 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseCodesAux bt p1 sEnd [] cnt with
                            | some cs => parseSectionsLoop bt totalLen fuel sEnd rank { idx with codes := cs }
                            | none => none
                        | none => none
                    | 11 =>
                        match readUleb bt sStart sEnd with
                        | some (cnt, p1) =>
                            match parseDatasAux bt p1 sEnd idx.numMems (idx.memInitPages * 65536) [] cnt with
                            | some ds => parseSectionsLoop bt totalLen fuel sEnd rank { idx with datas := ds }
                            | none => none
                        | none => none
                    | _ => none

def emptyWasmIndex : WasmModuleIndex :=
  { types := [], funcTypes := [], tableInitLimit := 0, memInitPages := 0,
    tags := [], globals := [], exports := [], elems := [], dataCount := none, codes := [], datas := [] }

/-- Single-pass structural & instantiability decoder over `ByteTree` (Sections 0..13). -/
def decodeWasmModuleOnce (bt : ByteTree) (totalLen : Nat) : Option WasmModuleIndex :=
  if totalLen < 8 || bt.byteLen != totalLen then none
  else if bt.getByteD 0 != 0x00 || bt.getByteD 1 != 0x61 || bt.getByteD 2 != 0x73 || bt.getByteD 3 != 0x6d ||
          bt.getByteD 4 != 0x01 || bt.getByteD 5 != 0x00 || bt.getByteD 6 != 0x00 || bt.getByteD 7 != 0x00 then
    none
  else
    parseSectionsLoop bt totalLen 64 8 0 emptyWasmIndex

-- ============================================================================
-- 3. Wasm32 Instruction AST, O(N) Local Decoder, & Frame-Balanced Body Decoder
-- ============================================================================

inductive WasmInst where
  | wasmTrap
  | nop
  | block : Int → WasmInst
  | loop : Int → WasmInst
  | ifOp : Int → WasmInst
  | elseOp
  | tryOp : Int → WasmInst
  | catchOp : Nat → WasmInst
  | catchAll
  | throwOp : Nat → WasmInst
  | rethrowOp : Nat → WasmInst
  | delegateOp : Nat → WasmInst
  | endOp
  | br : Nat → WasmInst
  | brIf : Nat → WasmInst
  | brTable : List Nat → Nat → WasmInst
  | returnOp
  | call : Nat → WasmInst
  | callIndirect : Nat → Nat → WasmInst
  | returnCall : Nat → WasmInst
  | returnCallIndirect : Nat → Nat → WasmInst
  | drop
  | select
  | selectTyped : List Nat → WasmInst
  | localGet : Nat → WasmInst
  | localSet : Nat → WasmInst
  | localTee : Nat → WasmInst
  | globalGet : Nat → WasmInst
  | globalSet : Nat → WasmInst
  | tableOp : Nat → Nat → Nat → WasmInst
  | memLoad : Nat → Nat → Nat → WasmInst
  | memStore : Nat → Nat → Nat → WasmInst
  | memSize
  | memGrow
  | memCopy
  | memFill
  | i32Const : Int → WasmInst
  | i64Const : Int → WasmInst
  | f32Const
  | f64Const
  | simdOp : Nat → WasmInst
  | arithOp : Nat → WasmInst
  deriving Repr, BEq, DecidableEq

structure WasmFuncBody where
  localTypes : List Nat
  insts : List WasmInst
  deriving Repr, BEq, DecidableEq

/-- O(N) reverse-cons local declaration decoder with aggregate local cap `<= 50000`. -/
def consRepeat {α : Type} (x : α) : Nat → List α → List α
  | 0, acc => acc
  | n + 1, acc => consRepeat x n (x :: acc)

def decodeLocalsAux (bt : ByteTree) (pos lim total : Nat) (accRev : List Nat) :
    Nat → Option (List Nat × Nat)
  | 0 => some (accRev.reverse, pos)
  | n + 1 =>
      match readUleb bt pos lim with
      | none => none
      | some (cnt, p1) =>
          let total' := total + cnt
          if p1 ≥ lim || total' > 50000 then none
          else
            let vt := (bt.getByteD p1).toNat
            if !isValidValType vt then none
            else decodeLocalsAux bt (p1 + 1) lim total' (consRepeat vt cnt accRev) n

def wasmScalarMemMaxAlign (op : Nat) : Nat :=
  if op == 0x2c || op == 0x2d || op == 0x30 || op == 0x31 || op == 0x3a || op == 0x3c then 0
  else if op == 0x2e || op == 0x2f || op == 0x32 || op == 0x33 || op == 0x3b || op == 0x3d then 1
  else if op == 0x28 || op == 0x2a || op == 0x34 || op == 0x35 || op == 0x36 || op == 0x38 || op == 0x3e then 2
  else 3

def wasmSimdMaxAlign (subOp : Nat) : Nat :=
  if subOp == 0 || subOp == 11 then 4
  else if (1 ≤ subOp && subOp ≤ 6) || subOp == 10 || subOp == 87 || subOp == 91 || subOp == 93 then 3
  else if subOp == 9 || subOp == 86 || subOp == 90 || subOp == 92 then 2
  else if subOp == 8 || subOp == 85 || subOp == 89 then 1
  else 0

def wasmSimdMaxLane (subOp : Nat) : Nat :=
  if subOp == 21 || subOp == 22 || subOp == 23 || subOp == 84 || subOp == 88 then 16
  else if subOp == 24 || subOp == 25 || subOp == 26 || subOp == 85 || subOp == 89 then 8
  else if subOp == 27 || subOp == 28 || subOp == 31 || subOp == 32 || subOp == 86 || subOp == 90 then 4
  else 2

def checkShuffleLanes (bt : ByteTree) (p : Nat) : Nat → Bool
  | 0 => true
  | n + 1 => (bt.getByteD (p + n)).toNat < 32 && checkShuffleLanes bt p n

/-- Exact Wasm 2.0 SIMD128 reserved/undefined sub-opcodes in `0x00..0xff` (all `> 255` are also rejected). -/
def wasmSimdIsReserved (sub : Nat) : Bool :=
  sub > 255 ||
  sub == 154 || sub == 162 || sub == 165 || sub == 166 ||
  sub == 175 || sub == 176 || sub == 178 || sub == 179 || sub == 180 || sub == 187 ||
  sub == 194 || sub == 197 || sub == 198 ||
  sub == 207 || sub == 208 || sub == 210 || sub == 211 || sub == 212 ||
  sub == 226 || sub == 238

/-- Decode SIMD128 (`0xfd`) immediate bytes according to exact Wasm 2.0 SIMD128 specification (with align, lane & opcode allowlist!). -/
def decodeSimdImm (bt : ByteTree) (subOp p lim : Nat) : Option Nat :=
  if wasmSimdIsReserved subOp then none
  else if subOp ≤ 11 then
    match readUleb bt p lim with
    | some (al, p1) => if al ≤ wasmSimdMaxAlign subOp then (readUleb bt p1 lim).map Prod.snd else none
    | none => none
  else if subOp == 12 then
    if p + 16 ≤ lim then some (p + 16) else none
  else if subOp == 13 then
    if p + 16 ≤ lim && checkShuffleLanes bt p 16 then some (p + 16) else none
  else if (21 ≤ subOp && subOp ≤ 34) then
    if p + 1 ≤ lim && (bt.getByteD p).toNat < wasmSimdMaxLane subOp then some (p + 1) else none
  else if (84 ≤ subOp && subOp ≤ 91) then
    match readUleb bt p lim with
    | some (al, p1) =>
        if al > wasmSimdMaxAlign subOp then none
        else match readUleb bt p1 lim with
        | some (_, p2) =>
            if p2 + 1 ≤ lim && (bt.getByteD p2).toNat < wasmSimdMaxLane subOp then some (p2 + 1) else none
        | none => none
    | none => none
  else if subOp == 92 || subOp == 93 then
    match readUleb bt p lim with
    | some (al, p1) => if al ≤ wasmSimdMaxAlign subOp then (readUleb bt p1 lim).map Prod.snd else none
    | none => none
  else if subOp ≤ 255 then
    some p
  else none

/-- Instruction decoder tracking control-frame nesting depth `depth` (starts at 1, must hit 0 at exact `lim`!). -/
def decodeInstsLoop (bt : ByteTree) (lim : Nat) (allowIndirect : Bool) :
    Nat → Nat → Nat → List WasmInst → Option (List WasmInst)
  | 0, pos, depth, acc => if pos == lim && depth == 0 then some acc.reverse else none
  | fuel + 1, pos, depth, acc =>
      if pos == lim then
        if depth == 0 then some acc.reverse else none
      else if pos > lim || depth == 0 then none
      else
        let op := (bt.getByteD pos).toNat
        let p := pos + 1
        match op with
        | 0x00 => decodeInstsLoop bt lim allowIndirect fuel p depth (.wasmTrap :: acc)
        | 0x01 => decodeInstsLoop bt lim allowIndirect fuel p depth (.nop :: acc)
        | 0x02 =>
            match readBlockType bt p lim with
            | some (btv, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 (depth + 1) (.block btv :: acc)
            | none => none
        | 0x03 =>
            match readBlockType bt p lim with
            | some (btv, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 (depth + 1) (.loop btv :: acc)
            | none => none
        | 0x04 =>
            match readBlockType bt p lim with
            | some (btv, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 (depth + 1) (.ifOp btv :: acc)
            | none => none
        | 0x05 =>
            if depth < 2 then none else decodeInstsLoop bt lim allowIndirect fuel p depth (.elseOp :: acc)
        | 0x06 =>
            match readBlockType bt p lim with
            | some (btv, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 (depth + 1) (.tryOp btv :: acc)
            | none => none
        | 0x07 =>
            if depth < 2 then none
            else match readUleb bt p lim with
              | some (t, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.catchOp t :: acc)
              | none => none
        | 0x08 =>
            match readUleb bt p lim with
            | some (t, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.throwOp t :: acc)
            | none => none
        | 0x09 =>
            match readUleb bt p lim with
            | some (d, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.rethrowOp d :: acc)
            | none => none
        | 0x0b =>
            decodeInstsLoop bt lim allowIndirect fuel p (depth - 1) (.endOp :: acc)
        | 0x0c =>
            match readUleb bt p lim with
            | some (d, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.br d :: acc)
            | none => none
        | 0x0d =>
            match readUleb bt p lim with
            | some (d, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.brIf d :: acc)
            | none => none
        | 0x0e =>
            match readUleb bt p lim with
            | some (cnt, p1) =>
                match parseUlebListAux bt p1 lim [] cnt with
                | some (lbls, p2) =>
                    match readUleb bt p2 lim with
                    | some (dflt, p3) => decodeInstsLoop bt lim allowIndirect fuel p3 depth (.brTable lbls dflt :: acc)
                    | none => none
                | none => none
            | none => none
        | 0x0f => decodeInstsLoop bt lim allowIndirect fuel p depth (.returnOp :: acc)
        | 0x10 =>
            match readUleb bt p lim with
            | some (fidx, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.call fidx :: acc)
            | none => none
        | 0x11 => -- call_indirect: forbidden in direct-only user bodies (`allowIndirect = false`)!
            if !allowIndirect then none
            else match readUleb bt p lim with
              | some (tidx, p1) =>
                  match readUleb bt p1 lim with
                  | some (tbl, p2) => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.callIndirect tidx tbl :: acc)
                  | none => none
              | none => none
        | 0x12 =>
            match readUleb bt p lim with
            | some (fidx, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.returnCall fidx :: acc)
            | none => none
        | 0x13 => -- return_call_indirect: forbidden in direct-only user bodies!
            if !allowIndirect then none
            else match readUleb bt p lim with
              | some (tidx, p1) =>
                  match readUleb bt p1 lim with
                  | some (tbl, p2) => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.returnCallIndirect tidx tbl :: acc)
                  | none => none
              | none => none
        | 0x18 =>
            if depth < 2 then none
            else match readUleb bt p lim with
              | some (d, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 (depth - 1) (.delegateOp d :: acc)
              | none => none
        | 0x19 =>
            if depth < 2 then none else decodeInstsLoop bt lim allowIndirect fuel p depth (.catchAll :: acc)
        | 0x1a => decodeInstsLoop bt lim allowIndirect fuel p depth (.drop :: acc)
        | 0x1b => decodeInstsLoop bt lim allowIndirect fuel p depth (.select :: acc)
        | 0x1c => -- typed select
            match readUleb bt p lim with
            | some (cnt, p1) =>
                match parseValTypesAux bt p1 lim [] cnt with
                | some (vts, p2) => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.selectTyped vts :: acc)
                | none => none
            | none => none
        | 0x20 =>
            match readUleb bt p lim with
            | some (l, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.localGet l :: acc)
            | none => none
        | 0x21 =>
            match readUleb bt p lim with
            | some (l, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.localSet l :: acc)
            | none => none
        | 0x22 =>
            match readUleb bt p lim with
            | some (l, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.localTee l :: acc)
            | none => none
        | 0x23 =>
            match readUleb bt p lim with
            | some (g, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.globalGet g :: acc)
            | none => none
        | 0x24 =>
            match readUleb bt p lim with
            | some (g, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.globalSet g :: acc)
            | none => none
        | 0x25 | 0x26 => -- table.get / table.set: forbidden in direct-only user bodies!
            if !allowIndirect then none
            else match readUleb bt p lim with
              | some (tidx, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.tableOp op tidx 0 :: acc)
              | none => none
        | 0x3f =>
            if p < lim && (bt.getByteD p).toNat == 0 then decodeInstsLoop bt lim allowIndirect fuel (p + 1) depth (.memSize :: acc)
            else none
        | 0x40 =>
            if p < lim && (bt.getByteD p).toNat == 0 then decodeInstsLoop bt lim allowIndirect fuel (p + 1) depth (.memGrow :: acc)
            else none
        | 0x41 =>
            match readSleb32 bt p lim with
            | some (v, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.i32Const v :: acc)
            | none => none
        | 0x42 =>
            match readSleb bt p lim with
            | some (v, p1) => decodeInstsLoop bt lim allowIndirect fuel p1 depth (.i64Const v :: acc)
            | none => none
        | 0x43 => -- f32.const (4 bytes)
            if p + 4 ≤ lim then decodeInstsLoop bt lim allowIndirect fuel (p + 4) depth (.f32Const :: acc) else none
        | 0x44 => -- f64.const (8 bytes)
            if p + 8 ≤ lim then decodeInstsLoop bt lim allowIndirect fuel (p + 8) depth (.f64Const :: acc) else none
        | 0xfc => -- bulk memory, trunc_sat, & table.* (table.* forbidden when `!allowIndirect`)
            match readUleb bt p lim with
            | some (0x0a, p1) =>
                if p1 + 2 ≤ lim && (bt.getByteD p1).toNat == 0 && (bt.getByteD (p1 + 1)).toNat == 0 then
                  decodeInstsLoop bt lim allowIndirect fuel (p1 + 2) depth (.memCopy :: acc)
                else none
            | some (0x0b, p1) =>
                if p1 + 1 ≤ lim && (bt.getByteD p1).toNat == 0 then
                  decodeInstsLoop bt lim allowIndirect fuel (p1 + 1) depth (.memFill :: acc)
                else none
            | some (subOp, p1) =>
                if subOp ≤ 7 then decodeInstsLoop bt lim allowIndirect fuel p1 depth (.arithOp (0xfc00 + subOp) :: acc)
                else if allowIndirect && (0x0c ≤ subOp && subOp ≤ 0x11) then
                  -- table.init/elem.drop/table.copy/table.grow/table.size/table.fill (allowed only in skipped runtime)
                  match readUleb bt p1 lim with
                  | some (i1, p2) =>
                      if subOp == 0x0c || subOp == 0x0e then
                        match readUleb bt p2 lim with
                        | some (i2, p3) => decodeInstsLoop bt lim allowIndirect fuel p3 depth (.tableOp subOp i1 i2 :: acc)
                        | none => none
                      else decodeInstsLoop bt lim allowIndirect fuel p2 depth (.tableOp subOp i1 0 :: acc)
                  | none => none
                else none
            | none => none
        | 0xfd => -- SIMD128 prefix
            match readUleb bt p lim with
            | some (subOp, p1) =>
                match decodeSimdImm bt subOp p1 lim with
                | some p2 => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.simdOp subOp :: acc)
                | none => none
            | none => none
        | _ =>
            if 0x28 ≤ op && op ≤ 0x35 then
              match readUleb bt p lim with
              | some (al, p1) =>
                  if al > wasmScalarMemMaxAlign op then none
                  else match readUleb bt p1 lim with
                  | some (off, p2) => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.memLoad op al off :: acc)
                  | none => none
              | none => none
            else if 0x36 ≤ op && op ≤ 0x3e then
              match readUleb bt p lim with
              | some (al, p1) =>
                  if al > wasmScalarMemMaxAlign op then none
                  else match readUleb bt p1 lim with
                  | some (off, p2) => decodeInstsLoop bt lim allowIndirect fuel p2 depth (.memStore op al off :: acc)
                  | none => none
              | none => none
            else if 0x45 ≤ op && op ≤ 0xc4 then
              decodeInstsLoop bt lim allowIndirect fuel p depth (.arithOp op :: acc)
            else
              none

/-- Direct-only verified body decoder (rejects `call_indirect`, `return_call_indirect`, and `table.*`). -/
def decodeWasmFuncBody (bt : ByteTree) (sl : WasmCodeSlice) : Option WasmFuncBody :=
  let lim := sl.bodyStart + sl.bodyLen
  match readUleb bt sl.bodyStart lim with
  | none => none
  | some (nDecls, p1) =>
      match decodeLocalsAux bt p1 lim 0 [] nDecls with
      | none => none
      | some (ltypes, p2) =>
          match decodeInstsLoop bt lim false (sl.bodyLen + 1) p2 1 [] with
          | none => none
          | some insts => some { localTypes := ltypes, insts := insts }

/-- Whole-module body decoder (permits runtime `call_indirect`/`table.*` ONLY when validating skipped runtime bodies). -/
def decodeWasmFuncBodyAny (bt : ByteTree) (sl : WasmCodeSlice) : Option WasmFuncBody :=
  let lim := sl.bodyStart + sl.bodyLen
  match readUleb bt sl.bodyStart lim with
  | none => none
  | some (nDecls, p1) =>
      match decodeLocalsAux bt p1 lim 0 [] nDecls with
      | none => none
      | some (ltypes, p2) =>
          match decodeInstsLoop bt lim true (sl.bodyLen + 1) p2 1 [] with
          | none => none
          | some insts => some { localTypes := ltypes, insts := insts }

/-- Decode Wasm32 blocktype `btv : Int` into `(paramTypes, resultTypes)`. -/
def wasmBlockSig (typesArr : Array WasmFuncType) (btv : Int) : Option (List Nat × List Nat) :=
  if btv == -64 then some ([], [])
  else if btv == -1 then some ([], [0x7f])
  else if btv == -2 then some ([], [0x7e])
  else if btv == -3 then some ([], [0x7d])
  else if btv == -4 then some ([], [0x7c])
  else if btv == -5 then some ([], [0x7b])
  else if btv ≥ 0 then
    match typesArr[btv.toNat]? with
    | some ft => some (ft.params, ft.rets)
    | none => none
  else none

/-- Stack element: `0` means polymorphic unknown, else Wasm valtype (`0x7f`/`0x7e`/`0x7d`/`0x7c`/`0x7b`). -/
def vtCompat (actual expected : Nat) : Bool :=
  actual == 0 || expected == 0 || actual == expected

/-- Pop one typed value from a control frame's operand stack (respecting polymorphism!). -/
def popOneVal (poly : Bool) (stk : List Nat) (exp : Nat) : Option (Nat × List Nat) :=
  match stk with
  | t :: rest => if vtCompat t exp then some (if t == 0 then exp else t, rest) else none
  | [] => if poly then some (exp, []) else none

/-- Pop `ts` (in forward parameter order: last param is top of stack!) from operand stack. -/
def popTypesRev (poly : Bool) (stk : List Nat) : List Nat → Option (List Nat)
  | [] => some stk
  | t :: rest =>
      match popOneVal poly stk t with
      | some (_, stk') => popTypesRev poly stk' rest
      | none => none

def popTypes (poly : Bool) (stk : List Nat) (ts : List Nat) : Option (List Nat) :=
  popTypesRev poly stk ts.reverse

def pushTypes (stk : List Nat) (ts : List Nat) : List Nat :=
  ts.reverse ++ stk

/-- Exact operand signature `(pops, pushes)` for scalar Wasm32 `arithOp` (`0x45..0xc4` and `0xfc00..0xfc07`). -/
def wasmArithSig (op : Nat) : Option (List Nat × List Nat) :=
  if op == 0x45 then some ([0x7f], [0x7f])                          -- i32.eqz
  else if 0x46 ≤ op && op ≤ 0x4f then some ([0x7f, 0x7f], [0x7f])  -- i32 relops
  else if op == 0x50 then some ([0x7e], [0x7f])                     -- i64.eqz
  else if 0x51 ≤ op && op ≤ 0x5a then some ([0x7e, 0x7e], [0x7f])  -- i64 relops
  else if 0x5b ≤ op && op ≤ 0x60 then some ([0x7d, 0x7d], [0x7f])  -- f32 relops
  else if 0x61 ≤ op && op ≤ 0x66 then some ([0x7c, 0x7c], [0x7f])  -- f64 relops
  else if 0x67 ≤ op && op ≤ 0x69 then some ([0x7f], [0x7f])        -- i32 clz/ctz/popcnt
  else if 0x6a ≤ op && op ≤ 0x78 then some ([0x7f, 0x7f], [0x7f])  -- i32 binops
  else if 0x79 ≤ op && op ≤ 0x7b then some ([0x7e], [0x7e])        -- i64 clz/ctz/popcnt
  else if 0x7c ≤ op && op ≤ 0x8a then some ([0x7e, 0x7e], [0x7e])  -- i64 binops
  else if 0x8b ≤ op && op ≤ 0x91 then some ([0x7d], [0x7d])        -- f32 unops
  else if 0x92 ≤ op && op ≤ 0x98 then some ([0x7d, 0x7d], [0x7d])  -- f32 binops
  else if 0x99 ≤ op && op ≤ 0x9f then some ([0x7c], [0x7c])        -- f64 unops
  else if 0xa0 ≤ op && op ≤ 0xa6 then some ([0x7c, 0x7c], [0x7c])  -- f64 binops
  else if op == 0xa7 then some ([0x7e], [0x7f])                     -- i32.wrap_i64
  else if op == 0xa8 || op == 0xa9 then some ([0x7d], [0x7f])       -- i32.trunc_f32_*
  else if op == 0xaa || op == 0xab then some ([0x7c], [0x7f])       -- i32.trunc_f64_*
  else if op == 0xac || op == 0xad then some ([0x7f], [0x7e])       -- i64.extend_i32_*
  else if op == 0xae || op == 0xaf then some ([0x7d], [0x7e])       -- i64.trunc_f32_*
  else if op == 0xb0 || op == 0xb1 then some ([0x7c], [0x7e])       -- i64.trunc_f64_*
  else if op == 0xb2 || op == 0xb3 then some ([0x7f], [0x7d])       -- f32.convert_i32_*
  else if op == 0xb4 || op == 0xb5 then some ([0x7e], [0x7d])       -- f32.convert_i64_*
  else if op == 0xb6 then some ([0x7c], [0x7d])                     -- f32.demote_f64
  else if op == 0xb7 || op == 0xb8 then some ([0x7f], [0x7c])       -- f64.convert_i32_*
  else if op == 0xb9 || op == 0xba then some ([0x7e], [0x7c])       -- f64.convert_i64_*
  else if op == 0xbb then some ([0x7d], [0x7c])                     -- f64.promote_f32
  else if op == 0xbc then some ([0x7d], [0x7f])                     -- i32.reinterpret_f32
  else if op == 0xbd then some ([0x7c], [0x7e])                     -- i64.reinterpret_f64
  else if op == 0xbe then some ([0x7f], [0x7d])                     -- f32.reinterpret_i32
  else if op == 0xbf then some ([0x7e], [0x7c])                     -- f64.reinterpret_i64
  else if op == 0xc0 || op == 0xc1 then some ([0x7f], [0x7f])       -- i32.extend{8,16}_s
  else if 0xc2 ≤ op && op ≤ 0xc4 then some ([0x7e], [0x7e])        -- i64.extend{8,16,32}_s
  else if op == 0xfc00 || op == 0xfc01 then some ([0x7d], [0x7f])   -- i32.trunc_sat_f32_*
  else if op == 0xfc02 || op == 0xfc03 then some ([0x7c], [0x7f])   -- i32.trunc_sat_f64_*
  else if op == 0xfc04 || op == 0xfc05 then some ([0x7d], [0x7e])   -- i64.trunc_sat_f32_*
  else if op == 0xfc06 || op == 0xfc07 then some ([0x7c], [0x7e])   -- i64.trunc_sat_f64_*
  else none

def wasmLoadRetType (op : Nat) : Option Nat :=
  if op == 0x28 || (0x2c ≤ op && op ≤ 0x2f) then some 0x7f
  else if op == 0x29 || (0x30 ≤ op && op ≤ 0x35) then some 0x7e
  else if op == 0x2a then some 0x7d
  else if op == 0x2b then some 0x7c
  else none

def wasmStoreValType (op : Nat) : Option Nat :=
  if op == 0x36 || op == 0x3a || op == 0x3b then some 0x7f
  else if op == 0x37 || (0x3c ≤ op && op ≤ 0x3e) then some 0x7e
  else if op == 0x38 then some 0x7d
  else if op == 0x39 then some 0x7c
  else none

/-- Structural O(L) trie interning Wasm32 `List Nat` signatures over all 7 valid valtypes (`0x7f..0x7b, 0x70, 0x6f`)
    to canonical `Nat` IDs so `br_table` compares label signatures in O(1) per entry (`O(K)` total, zero `A` factor!). -/
inductive SigTrie where
  | empty
  | node (id? : Option Nat) (c7f c7e c7d c7c c7b c70 c6f : SigTrie)

def SigTrie.intern (ts : List Nat) (nextId : Nat) : SigTrie → SigTrie × Nat × Nat
  | .empty =>
      match ts with
      | [] => (.node (some nextId) .empty .empty .empty .empty .empty .empty .empty, nextId, nextId + 1)
      | t :: rest =>
          let (sub, id, nxt) := SigTrie.intern rest nextId .empty
          let nd :=
            if t == 0x7f then SigTrie.node none sub .empty .empty .empty .empty .empty .empty
            else if t == 0x7e then SigTrie.node none .empty sub .empty .empty .empty .empty .empty
            else if t == 0x7d then SigTrie.node none .empty .empty sub .empty .empty .empty .empty
            else if t == 0x7c then SigTrie.node none .empty .empty .empty sub .empty .empty .empty
            else if t == 0x7b then SigTrie.node none .empty .empty .empty .empty sub .empty .empty
            else if t == 0x70 then SigTrie.node none .empty .empty .empty .empty .empty sub .empty
            else SigTrie.node none .empty .empty .empty .empty .empty .empty sub
          (nd, id, nxt)
  | .node id? c7f c7e c7d c7c c7b c70 c6f =>
      match ts with
      | [] =>
          match id? with
          | some id => (.node (some id) c7f c7e c7d c7c c7b c70 c6f, id, nextId)
          | none => (.node (some nextId) c7f c7e c7d c7c c7b c70 c6f, nextId, nextId + 1)
      | t :: rest =>
          if t == 0x7f then
            let (c', id, nxt) := SigTrie.intern rest nextId c7f
            (.node id? c' c7e c7d c7c c7b c70 c6f, id, nxt)
          else if t == 0x7e then
            let (c', id, nxt) := SigTrie.intern rest nextId c7e
            (.node id? c7f c' c7d c7c c7b c70 c6f, id, nxt)
          else if t == 0x7d then
            let (c', id, nxt) := SigTrie.intern rest nextId c7d
            (.node id? c7f c7e c' c7c c7b c70 c6f, id, nxt)
          else if t == 0x7c then
            let (c', id, nxt) := SigTrie.intern rest nextId c7c
            (.node id? c7f c7e c7d c' c7b c70 c6f, id, nxt)
          else if t == 0x7b then
            let (c', id, nxt) := SigTrie.intern rest nextId c7b
            (.node id? c7f c7e c7d c7c c' c70 c6f, id, nxt)
          else if t == 0x70 then
            let (c', id, nxt) := SigTrie.intern rest nextId c70
            (.node id? c7f c7e c7d c7c c7b c' c6f, id, nxt)
          else
            let (c', id, nxt) := SigTrie.intern rest nextId c6f
            (.node id? c7f c7e c7d c7c c7b c70 c', id, nxt)

/-- O(1) fast-path ID for empty/singleton signatures (`0..7`); only multi-value signatures (`len >= 2`) touch `SigTrie`! -/
private def fastSigId? : List Nat → Option Nat
  | [] => some 0
  | [0x7f] => some 1
  | [0x7e] => some 2
  | [0x7d] => some 3
  | [0x7c] => some 4
  | [0x7b] => some 5
  | [0x70] => some 6
  | [0x6f] => some 7
  | _ => none

/-- Pre-intern every Section 1 function type's `params`/`rets` ONCE per module via direct `List` recursion
    (O(1) fast path for len <= 1, O(L) trie for multi-value, zero kernel-slow `Array.foldl`/`Array.push`!). -/
def buildTypeSigIds (types : List WasmFuncType) : Array Nat × Array Nat :=
  let internOne (tr : SigTrie) (nxt : Nat) (ts : List Nat) : SigTrie × Nat × Nat :=
    match fastSigId? ts with
    | some id => (tr, id, nxt)
    | none => SigTrie.intern ts nxt tr
  let rec go (tr : SigTrie) (nxt : Nat) (pAcc rAcc : List Nat) : List WasmFuncType → Array Nat × Array Nat
    | [] => (pAcc.reverse.toArray, rAcc.reverse.toArray)
    | ft :: rest =>
        let (tr1, pid, nxt1) := internOne tr nxt ft.params
        let (tr2, rid, nxt2) := internOne tr1 nxt1 ft.rets
        go tr2 nxt2 (pid :: pAcc) (rid :: rAcc) rest
  go .empty 8 [] [] types

def wasmBlockSigWithIds (typesArr : Array WasmFuncType) (pIds rIds : Array Nat) (btv : Int) :
    Option (List Nat × List Nat × Nat × Nat) :=
  if btv == -64 then some ([], [], 0, 0)
  else if btv == -1 then some ([], [0x7f], 0, 1)
  else if btv == -2 then some ([], [0x7e], 0, 2)
  else if btv == -3 then some ([], [0x7d], 0, 3)
  else if btv == -4 then some ([], [0x7c], 0, 4)
  else if btv == -5 then some ([], [0x7b], 0, 5)
  else if btv ≥ 0 then
    let i := btv.toNat
    match typesArr[i]?, pIds[i]?, rIds[i]? with
    | some ft, some pid, some rid => some (ft.params, ft.rets, pid, rid)
    | _, _, _ => none
  else none

/-- Control-frame record for linear-time Wasm32 operand-stack validation (carries O(1) interned `labelSigId`!). -/
structure WasmValFrame where
  kind : Nat         -- 0=fn, 1=block, 2=loop, 3=if, 4=try
  params : List Nat
  rets : List Nat
  labelSigId : Nat
  savedStk : List Nat
  savedPoly : Bool
  hasElse : Bool := false
  inCatch : Bool := false
  hasCatchAll : Bool := false
  deriving Repr, BEq

def wasmLabelTypes (fr : WasmValFrame) : List Nat :=
  if fr.kind == 2 then fr.params else fr.rets

/-- Exact operand signature allowlist for Wasm 2.0 SIMD128 (`0xfd`) sub-opcodes (zero catch-all for reserved/invalid opcodes!). -/
def wasmSimdSig (sub : Nat) : Option (List Nat × List Nat) :=
  if wasmSimdIsReserved sub then none
  else if sub ≤ 10 then some ([0x7f], [0x7b])                        -- v128.load*
  else if sub == 11 then some ([0x7f, 0x7b], [])                     -- v128.store
  else if sub == 12 then some ([], [0x7b])                           -- v128.const
  else if sub == 13 || sub == 14 then some ([0x7b, 0x7b], [0x7b])    -- shuffle / swizzle
  else if sub == 15 || sub == 16 || sub == 17 then some ([0x7f], [0x7b]) -- i8x16/i16x8/i32x4.splat
  else if sub == 18 then some ([0x7e], [0x7b])                       -- i64x2.splat
  else if sub == 19 then some ([0x7d], [0x7b])                       -- f32x4.splat
  else if sub == 20 then some ([0x7c], [0x7b])                       -- f64x2.splat
  else if sub == 21 || sub == 22 || sub == 24 || sub == 25 || sub == 27 then some ([0x7b], [0x7f]) -- extract_lane -> i32
  else if sub == 23 || sub == 26 || sub == 28 then some ([0x7b, 0x7f], [0x7b]) -- i8x16/16x8/32x4 replace_lane
  else if sub == 29 then some ([0x7b], [0x7e])                       -- i64x2.extract_lane
  else if sub == 30 then some ([0x7b, 0x7e], [0x7b])                 -- i64x2.replace_lane
  else if sub == 31 then some ([0x7b], [0x7d])                       -- f32x4.extract_lane
  else if sub == 32 then some ([0x7b, 0x7d], [0x7b])                 -- f32x4.replace_lane
  else if sub == 33 then some ([0x7b], [0x7c])                       -- f64x2.extract_lane
  else if sub == 34 then some ([0x7b, 0x7c], [0x7b])                 -- f64x2.replace_lane
  else if sub == 82 then some ([0x7b, 0x7b, 0x7b], [0x7b])           -- v128.bitselect
  else if sub == 83 || sub == 99 || sub == 100 || sub == 131 || sub == 132 ||
          sub == 163 || sub == 164 || sub == 195 || sub == 196 then some ([0x7b], [0x7f]) -- any_true/all_true/bitmask
  else if 84 ≤ sub && sub ≤ 87 then some ([0x7f, 0x7b], [0x7b])      -- loadN_lane
  else if 88 ≤ sub && sub ≤ 91 then some ([0x7f, 0x7b], [])          -- storeN_lane
  else if sub == 92 || sub == 93 then some ([0x7f], [0x7b])          -- load{32,64}_zero
  else if sub == 77 || sub == 94 || sub == 95 || sub == 96 || sub == 97 || sub == 98 ||
          sub == 103 || sub == 104 || sub == 105 || sub == 106 || sub == 116 || sub == 117 ||
          sub == 122 || sub == 124 || sub == 125 || sub == 126 || sub == 127 ||
          sub == 128 || sub == 129 || sub == 135 || sub == 136 || sub == 137 || sub == 138 ||
          sub == 148 || sub == 160 || sub == 161 || sub == 167 || sub == 168 || sub == 169 || sub == 170 ||
          sub == 192 || sub == 193 || sub == 199 || sub == 200 || sub == 201 || sub == 202 ||
          sub == 224 || sub == 225 || sub == 227 || sub == 236 || sub == 237 || sub == 239 ||
          sub == 248 || sub == 249 || sub == 250 || sub == 251 || sub == 252 || sub == 253 || sub == 254 || sub == 255 then
    some ([0x7b], [0x7b]) -- exact Wasm SIMD128 v128 unary ops
  else if sub == 107 || sub == 108 || sub == 109 || sub == 139 || sub == 140 || sub == 141 ||
          sub == 171 || sub == 172 || sub == 173 || sub == 203 || sub == 204 || sub == 205 then
    some ([0x7b, 0x7f], [0x7b]) -- v128 shifts (v128, i32) -> v128
  else some ([0x7b, 0x7b], [0x7b]) -- remaining v128 binary ops

/-- Linear-time Wasm32 index + operand-stack type validator over one decoded body:
    keeps `topFr` in a register (O(1) on 90%+ of instructions, ZERO Array push/pop in kernel `whnf`!) and stores
    enclosing frames `0..depth-1` in `NatMap WasmValFrame` (`O(1)` at `d=0`, `O(log D)` at `d>0`, `O(1)` sig-ID `br_table`!). -/
def checkWasmBodyTyped (typesArr : Array WasmFuncType) (pSigIds rSigIds : Array Nat) (funcTypesArr : Array Nat)
    (globalsArr : Array WasmGlobalDesc) (tagsArr : Array Nat) (numTables numMems numElems : Nat)
    (ft : WasmFuncType) (fnRetSigId : Nat) (b : WasmFuncBody) : Bool :=
  let localsArr : Array Nat := (ft.params ++ b.localTypes).toArray
  let nFuncs := funcTypesArr.size
  let nTypes := typesArr.size
  let initFr : WasmValFrame :=
    { kind := 0, params := ft.params, rets := ft.rets, labelSigId := fnRetSigId, savedStk := [], savedPoly := false }
  let rec go (stk : List Nat) (poly : Bool) (fr : WasmValFrame) (depth : Nat) (frs : NatMap WasmValFrame) : List WasmInst → Bool
    | [] => false
    | ins :: rest =>
        let frDepth (d : Nat) : Option WasmValFrame :=
          if d == 0 then some fr
          else if d ≤ depth then frs.find? (depth - d)
          else none
        match ins with
        | .nop => go stk poly fr depth frs rest
        | .wasmTrap => go [] true fr depth frs rest
        | .i32Const _ => go (0x7f :: stk) poly fr depth frs rest
        | .i64Const _ => go (0x7e :: stk) poly fr depth frs rest
        | .f32Const => go (0x7d :: stk) poly fr depth frs rest
        | .f64Const => go (0x7c :: stk) poly fr depth frs rest
        | .localGet l =>
            match localsArr[l]? with
            | some vt => go (vt :: stk) poly fr depth frs rest
            | none => false
        | .localSet l =>
            match localsArr[l]? >>= (fun vt => popOneVal poly stk vt) with
            | some (_, stk') => go stk' poly fr depth frs rest
            | none => false
        | .localTee l =>
            match localsArr[l]? >>= (fun vt => popOneVal poly stk vt) with
            | some (vt', stk') => go (vt' :: stk') poly fr depth frs rest
            | none => false
        | .globalGet g =>
            match globalsArr[g]? with
            | some gd => go (gd.valType :: stk) poly fr depth frs rest
            | none => false
        | .globalSet g =>
            match globalsArr[g]? with
            | some gd =>
                if !gd.isMut then false
                else match popOneVal poly stk gd.valType with
                  | some (_, stk') => go stk' poly fr depth frs rest
                  | none => false
            | none => false
        | .drop =>
            match popOneVal poly stk 0 with
            | some (_, stk') => go stk' poly fr depth frs rest
            | none => false
        | .select =>
            match popOneVal poly stk 0x7f with
            | some (_, stk1) =>
                match popOneVal poly stk1 0 with
                | some (t2, stk2) =>
                    if t2 == 0x70 || t2 == 0x6f then false
                    else match popOneVal poly stk2 t2 with
                    | some (t1, stk3) => go (t1 :: stk3) poly fr depth frs rest
                    | none => false
                | none => false
            | none => false
        | .selectTyped vts =>
            match vts with
            | [vt] =>
                match popTypes poly stk [vt, vt, 0x7f] with
                | some stk' => go (vt :: stk') poly fr depth frs rest
                | none => false
            | _ => false
        | .memLoad op _ _ =>
            if numMems == 0 then false
            else match wasmLoadRetType op, popOneVal poly stk 0x7f with
            | some rt, some (_, stk') => go (rt :: stk') poly fr depth frs rest
            | _, _ => false
        | .memStore op _ _ =>
            if numMems == 0 then false
            else match wasmStoreValType op >>= (fun vt => popTypes poly stk [0x7f, vt]) with
            | some stk' => go stk' poly fr depth frs rest
            | none => false
        | .memSize =>
            if numMems == 0 then false else go (0x7f :: stk) poly fr depth frs rest
        | .memGrow =>
            if numMems == 0 then false
            else match popOneVal poly stk 0x7f with
            | some (_, stk') => go (0x7f :: stk') poly fr depth frs rest
            | none => false
        | .memCopy | .memFill =>
            if numMems == 0 then false
            else match popTypes poly stk [0x7f, 0x7f, 0x7f] with
            | some stk' => go stk' poly fr depth frs rest
            | none => false
        | .arithOp op =>
            match wasmArithSig op with
            | some (ps, rs) =>
                match popTypes poly stk ps with
                | some stk' => go (pushTypes stk' rs) poly fr depth frs rest
                | none => false
            | none => false
        | .simdOp sub =>
            if (sub ≤ 11 || (84 ≤ sub && sub ≤ 93)) && numMems == 0 then false
            else match wasmSimdSig sub with
            | some (ps, rs) =>
                match popTypes poly stk ps with
                | some stk' => go (pushTypes stk' rs) poly fr depth frs rest
                | none => false
            | none => false
        | .call f =>
            if f ≥ nFuncs then false
            else match funcTypesArr[f]? >>= (fun ti => typesArr[ti]?) with
              | some cft =>
                  match popTypes poly stk cft.params with
                  | some stk' => go (pushTypes stk' cft.rets) poly fr depth frs rest
                  | none => false
              | none => false
        | .returnCall f =>
            if f ≥ nFuncs then false
            else match funcTypesArr[f]? >>= (fun ti => typesArr[ti]?) with
              | some cft =>
                  if cft.rets != ft.rets then false
                  else match popTypes poly stk cft.params with
                    | some _ => go [] true fr depth frs rest
                    | none => false
              | none => false
        | .callIndirect tidx tbl =>
            if tidx ≥ nTypes || tbl ≥ numTables then false
            else match typesArr[tidx]? with
              | some cft =>
                  match popTypes poly stk (cft.params ++ [0x7f]) with
                  | some stk' => go (pushTypes stk' cft.rets) poly fr depth frs rest
                  | none => false
              | none => false
        | .returnCallIndirect tidx tbl =>
            if tidx ≥ nTypes || tbl ≥ numTables then false
            else match typesArr[tidx]? with
              | some cft =>
                  if cft.rets != ft.rets then false
                  else match popTypes poly stk (cft.params ++ [0x7f]) with
                    | some _ => go [] true fr depth frs rest
                    | none => false
              | none => false
        | .returnOp =>
            match popTypes poly stk ft.rets with
            | some _ => go [] true fr depth frs rest
            | none => false
        | .block btv =>
            match wasmBlockSigWithIds typesArr pSigIds rSigIds btv with
            | some (ps, rs, _, rid) =>
                match popTypes poly stk ps with
                | some stk' =>
                    let nf : WasmValFrame := { kind := 1, params := ps, rets := rs, labelSigId := rid, savedStk := stk', savedPoly := poly }
                    go (pushTypes [] ps) false nf (depth + 1) (frs.insert depth fr) rest
                | none => false
            | none => false
        | .loop btv =>
            match wasmBlockSigWithIds typesArr pSigIds rSigIds btv with
            | some (ps, rs, pid, _) =>
                match popTypes poly stk ps with
                | some stk' =>
                    let nf : WasmValFrame := { kind := 2, params := ps, rets := rs, labelSigId := pid, savedStk := stk', savedPoly := poly }
                    go (pushTypes [] ps) false nf (depth + 1) (frs.insert depth fr) rest
                | none => false
            | none => false
        | .ifOp btv =>
            match popOneVal poly stk 0x7f, wasmBlockSigWithIds typesArr pSigIds rSigIds btv with
            | some (_, stk0), some (ps, rs, _, rid) =>
                match popTypes poly stk0 ps with
                | some stk' =>
                    let nf : WasmValFrame := { kind := 3, params := ps, rets := rs, labelSigId := rid, savedStk := stk', savedPoly := poly }
                    go (pushTypes [] ps) false nf (depth + 1) (frs.insert depth fr) rest
                | none => false
            | _, _ => false
        | .elseOp =>
            if fr.kind != 3 || fr.hasElse then false
            else match popTypes poly stk fr.rets with
              | some [] => go (pushTypes [] fr.params) false { fr with hasElse := true } depth frs rest
              | _ => false
        | .tryOp btv =>
            match wasmBlockSigWithIds typesArr pSigIds rSigIds btv with
            | some (ps, rs, _, rid) =>
                match popTypes poly stk ps with
                | some stk' =>
                    let nf : WasmValFrame := { kind := 4, params := ps, rets := rs, labelSigId := rid, savedStk := stk', savedPoly := poly }
                    go (pushTypes [] ps) false nf (depth + 1) (frs.insert depth fr) rest
                | none => false
            | none => false
        | .catchOp t =>
            if fr.kind != 4 || fr.hasCatchAll then false
            else match tagsArr[t]? >>= (fun ti => typesArr[ti]?), popTypes poly stk fr.rets with
              | some tft, some [] => go (pushTypes [] tft.params) false { fr with inCatch := true } depth frs rest
              | _, _ => false
        | .catchAll =>
            if fr.kind != 4 || fr.hasCatchAll then false
            else match popTypes poly stk fr.rets with
              | some [] => go [] false { fr with inCatch := true, hasCatchAll := true } depth frs rest
              | _ => false
        | .throwOp t =>
            match tagsArr[t]? >>= (fun ti => typesArr[ti]?) with
            | some tft =>
                match popTypes poly stk tft.params with
                | some _ => go [] true fr depth frs rest
                | none => false
            | none => false
        | .rethrowOp d =>
            match frDepth d with
            | some tfr => if tfr.kind == 4 && tfr.inCatch then go [] true fr depth frs rest else false
            | none => false
        | .delegateOp d =>
            if fr.kind != 4 || fr.inCatch || fr.hasCatchAll || d ≥ depth then false
            else match popTypes poly stk fr.rets with
              | some [] =>
                  if depth == 0 then false
                  else match frs.find? (depth - 1) with
                    | some pfr => go (pushTypes fr.savedStk fr.rets) fr.savedPoly pfr (depth - 1) frs rest
                    | none => false
              | _ => false
        | .br d =>
            match frDepth d with
            | some tfr =>
                match popTypes poly stk (wasmLabelTypes tfr) with
                | some _ => go [] true fr depth frs rest
                | none => false
            | none => false
        | .brIf d =>
            match frDepth d, popOneVal poly stk 0x7f with
            | some tfr, some (_, stk0) =>
                let lts := wasmLabelTypes tfr
                match popTypes poly stk0 lts with
                | some stk' => go (pushTypes stk' lts) poly fr depth frs rest
                | none => false
            | _, _ => false
        | .brTable lbls dflt =>
            match popOneVal poly stk 0x7f, frDepth dflt with
            | some (_, stk0), some dfr =>
                let dSig := dfr.labelSigId
                if lbls.all (fun l => match frDepth l with | some lfr => lfr.labelSigId == dSig | none => false) then
                  match popTypes poly stk0 (wasmLabelTypes dfr) with
                  | some _ => go [] true fr depth frs rest
                  | none => false
                else false
            | _, _ => false
        | .endOp =>
            if fr.kind == 3 && !fr.hasElse && fr.params != fr.rets then false
            else match popTypes poly stk fr.rets with
              | some [] =>
                  if depth == 0 then rest.isEmpty
                  else match frs.find? (depth - 1) with
                    | some pfr => go (pushTypes fr.savedStk fr.rets) fr.savedPoly pfr (depth - 1) frs rest
                    | none => false
              | _ => false
        | .tableOp op idx1 idx2 =>
            let idxOk : Bool :=
              match op with
              | 0x25 | 0x26 | 0x0f | 0x10 | 0x11 => idx1 < numTables
              | 0x0c => idx1 < numElems && idx2 < numTables
              | 0x0d => idx1 < numElems
              | 0x0e => idx1 < numTables && idx2 < numTables
              | _ => false
            let sig? : Option (List Nat × List Nat) :=
              if !idxOk then none
              else match op with
              | 0x25 => some ([0x7f], [0x70])
              | 0x26 => some ([0x7f, 0x70], [])
              | 0x0c | 0x0e => some ([0x7f, 0x7f, 0x7f], [])
              | 0x0d => some ([], [])
              | 0x0f => some ([0x70, 0x7f], [0x7f])
              | 0x10 => some ([], [0x7f])
              | 0x11 => some ([0x7f, 0x70, 0x7f], [])
              | _ => none
            match sig? with
            | some (ps, rs) =>
                match popTypes poly stk ps with
                | some stk' => go (pushTypes stk' rs) poly fr depth frs rest
                | none => false
            | none => false
  go [] false initFr 0 .empty b.insts

/-- Whole-module O(N) structural & stack-type validator over exact candidate bytes (validates ALL sections AND ALL Section 10 bodies, killing M33a/b/c and type-invalid bodies!). -/
def validateWasmModuleFull (bt : ByteTree) (totalLen : Nat) : Bool :=
  match decodeWasmModuleOnce bt totalLen with
  | none => false
  | some idx =>
      let typesArr := idx.types.toArray
      let (pSigIds, rSigIds) := buildTypeSigIds idx.types
      let funcTypesArr := idx.funcTypes.toArray
      let globalsArr := idx.globals.toArray
      let tagsArr := idx.tags.toArray
      let numElems := idx.elems.length
      let expNamesOk :=
        let rec goUniq (seen : TvStrMap Unit) : List WasmExportDesc → Bool
          | [] => true
          | e :: es =>
              match seen.find? e.name with
              | some _ => false
              | none => goUniq (seen.insert e.name ()) es
        goUniq {} idx.exports
      let expOk := expNamesOk && idx.exports.all (fun e =>
        match e.kind with
        | 0 => e.idx < funcTypesArr.size
        | 1 => e.idx < idx.numTables
        | 2 => e.idx < idx.numMems
        | 3 => e.idx < globalsArr.size
        | _ => false)
      let rec checkCodes (i : Nat) (cs : List WasmCodeSlice) : Bool :=
        match cs with
        | [] => true
        | sl :: rest =>
            match funcTypesArr[i]? with
            | some ti =>
                match typesArr[ti]?, rSigIds[ti]?, decodeWasmFuncBodyAny bt sl with
                | some ft, some rSig, some body =>
                    checkWasmBodyTyped typesArr pSigIds rSigIds funcTypesArr globalsArr tagsArr idx.numTables idx.numMems numElems ft rSig body &&
                    checkCodes (i + 1) rest
                | _, _, _ => false
            | none => false
      expOk && checkCodes 0 idx.codes

/-- Negative proof (Panel C probe): empty body `[0x0b]` for `() -> i64` MUST be rejected by `validateWasmModuleFull`! -/
def typeBadEmptyBodyWasm : List UInt8 :=
  [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
   0x01, 0x05, 0x01, 0x60, 0x00, 0x01, 0x7e,
   0x03, 0x02, 0x01, 0x00,
   0x0a, 0x04, 0x01, 0x02, 0x00, 0x0b]

theorem type_bad_empty_body_rejected :
    validateWasmModuleFull (ByteTree.ofByteList typeBadEmptyBodyWasm) typeBadEmptyBodyWasm.length = false := rfl

-- ============================================================================
-- 4. Self-Contained Wasm Binary Negative Sanity Proofs (M33a, M33b, M33c!)
-- ============================================================================

/-- M33a: Malformed skipped Section 10 body (invalid opcode `0xfe` in non-exported body 0) MUST be rejected by `validateWasmModuleFull`! -/
def m33aMalformedBodyWasm : List UInt8 :=
  [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
   0x01, 0x04, 0x01, 0x60, 0x00, 0x00, -- Type 0: () -> ()
   0x03, 0x02, 0x01, 0x00,             -- Func 0: type 0
   0x0a, 0x05, 0x01, 0x03, 0x00, 0xfe, 0x0b] -- Code 0: 0 locals, invalid opcode 0xfe, end

theorem m33a_malformed_skipped_body_rejected :
    validateWasmModuleFull (ByteTree.ofByteList m33aMalformedBodyWasm) m33aMalformedBodyWasm.length = false := rfl

/-- M33b: Active Data segment at offset 65536 on 1-page memory MUST be rejected by `decodeWasmModuleOnce`. -/
def m33bOobDataWasm : List UInt8 :=
  [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
   0x05, 0x03, 0x01, 0x00, 0x01,
   0x0b, 0x09, 0x01, 0x00, 0x41, 0x80, 0x80, 0x04, 0x0b, 0x01, 0x41]

theorem m33b_rejected_by_decoder :
    decodeWasmModuleOnce (ByteTree.ofByteList m33bOobDataWasm) m33bOobDataWasm.length = none := rfl

/-- M33c: Section 3 (Function count=1) vs Section 10 (Code count=0) MUST be rejected by `decodeWasmModuleOnce`. -/
def m33cCountMismatchWasm : List UInt8 :=
  [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
   0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
   0x03, 0x02, 0x01, 0x00,
   0x0a, 0x01, 0x00]

theorem m33c_rejected_by_decoder :
    decodeWasmModuleOnce (ByteTree.ofByteList m33cCountMismatchWasm) m33cCountMismatchWasm.length = none := rfl

#print axioms type_bad_empty_body_rejected
#print axioms m33a_malformed_skipped_body_rejected
#print axioms m33b_rejected_by_decoder
#print axioms m33c_rejected_by_decoder

end AlienTV
