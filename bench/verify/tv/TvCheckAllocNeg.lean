/-
  TvCheckAllocNeg.lean -- Clean-room Lean 4.36.0 (Init-only) atomic mutant matrix (36 H2-A
  mutants `AM1..AM22`, each with positive partner + single-mutation negative + forged-witness
  variants), special positive proofs (proved non-pointer fixnum `l.val.bits`, reinitialized
  slot, allocation-return advanced `hp`, stock x86-64 `r11` copy cycle, AArch64 spilled
  allocation, pure leaf NHR), and wide-`M_slots` (`M_slots = 135 >= 128`, high fan-in,
  `|E_max| = 2`) pure-kernel reduction benchmark.

  Architectural attribution: Inspired by `anthropics/rattle`
  (https://github.com/anthropics/rattle, Anthropic PBC, Apache-2.0) and Rideau & Leroy,
  "Validating Register Allocation and Spilling" (CC 2010). Authored 100% clean-room for
  Alien with zero verbatim external code. Zero sorry, standard Lean axioms only, Init-only.
-/

import TvCheckAlloc

namespace Alien.Tv.Alloc.Mutants

open Alien.Tv.Alloc

/-! ### 1. Compact Fixture Builders -/

private def mkSig (name : FnName) (pReps rReps : List RepKind)
    (v : AbiVariant := .normalTc) : FnSig :=
  { name := name, paramReps := pReps, retReps := rReps, abiVariant := v }

private def mkVFn (name : FnName) (params : List (VarId × RepKind))
    (retReps : List RepKind) (varReps : List (VarId × RepKind))
    (blocks : List VRegBlock) (v : AbiVariant := .normalTc)
    (framed : Bool := false) (entry : BlockId := 0) : VRegFn :=
  { name := name, abiVariant := v, isFramed := framed,
    params := params, retReps := retReps,
    varReps := mapOfList (params ++ varReps),
    entryBlk := entry, blocks := blocks, ghostBase := 100 }

private def mkPFn (name : FnName) (ly : FrameLayout) (blocks : List PhysBlock)
    (v : AbiVariant := .normalTc) (framed : Bool := false)
    (nhr : NhrConfig := {}) (entry : BlockId := 0) : PhysFn :=
  { name := name, abiVariant := v, isFramed := framed,
    layout := ly, nhr := nhr, entryBlk := entry, blocks := blocks }

/-- Single-block witness builder (`bid = 0`, entry derived deterministically from `abi`). -/
private def mkSingleWit (abi : TargetAbiGc) (vFn : VRegFn) (ly : FrameLayout) : AllocWitness :=
  let nArg := abi.argRegs.length
  let ex0 := if vFn.params.length > nArg then vFn.params.length - nArg else 0
  let fnWit : FnAllocWitness := {
    blkMap         := mapSingleton 0 vFn.entryBlk
    stutterBlks    := .empty
    entryEqs       := mapSingleton 0 (buildEntryEqs abi vFn)
    entrySlotState := mapSingleton 0 (deriveEntrySlotTree abi ly vFn.params)
    entryFlagEq    := mapSingleton 0 none
    entryGcCount   := mapSingleton 0 0
    entryExtraArgc := mapSingleton 0 ex0
    entryFramed    := mapSingleton 0 false
    physRank       := mapSingleton 0 0
    domParent      := .empty
    domDepth       := mapSingleton vFn.entryBlk 0
  }
  { fnWitnesses := [(vFn.name, fnWit)] }

private def mkMod (vFn : VRegFn) (exts : List FnSig := []) : VRegMirMod :=
  { fns := [vFn], extSigs := exts }

private def mkPMod (pFn : PhysFn) : PhysMirMod := { fns := [pFn] }

private def lyBasic : FrameLayout := { maxGcSlots := 4, maxRawSlots := 4, maxExtraArgc := 4 }

private def lyWideExtra : FrameLayout := { maxGcSlots := 4, maxRawSlots := 4, maxExtraArgc := 8 }

/-- Helper to construct a `SlotTree` from entry tree with overrides at specific `PhysLoc`s. -/
private def slotsWith (abi : TargetAbiGc) (ly : FrameLayout)
    (params : List (VarId × RepKind)) (upds : List (PhysLoc × SlotKind)) : SlotTree :=
  upds.foldl (fun s u => updateSlot abi ly s u.1 u.2) (deriveEntrySlotTree abi ly params)

/-! ### 2. All 36 Atomic H2-A Mutants (`AM1 .. AM22`, Positive Partner + Single-Mutation Negative) -/

/-! #### AM1: Sequentialized parallel-copy swap clobber (paired with stock x86-64 `r11` copy cycle) -/
private def am1VFn : VRegFn :=
  mkVFn "am1" [(0, .raw), (1, .raw)] [.raw, .raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [1, 0] }]
    (v := .rawMv)

-- Positive: stock x86-64 `r11` parallel-copy cycle swaps `rdi (7)` and `rsi (6)` cleanly into `rax (0)` and `rdx (2)`
-- (actually swaps `rax (0)` and `rdx (2)` via `r11 (11)`!).
private def am1PosPFn : PhysFn :=
  mkPFn "am1" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 0) (.reg 7), .pMov (.reg 2) (.reg 6),
                 .pMov (.reg 11) (.reg 0), .pMov (.reg 0) (.reg 2), .pMov (.reg 2) (.reg 11)],
       term := .pRet }]
    (v := .rawMv)

-- Negative: single mutation omits temp `r11` and sequentializes swap (`mov rax, rdx; mov rdx, rax`), clobbering `rax`!
private def am1NegPFn : PhysFn :=
  mkPFn "am1" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 0) (.reg 7), .pMov (.reg 2) (.reg 6),
                 .pMov (.reg 0) (.reg 2), .pMov (.reg 2) (.reg 0)],
       term := .pRet }]
    (v := .rawMv)

theorem am1_pos :
    checkAllocMod (mkMod am1VFn) (mkPMod am1PosPFn) x64AbiGc (mkSingleWit x64AbiGc am1VFn lyBasic) = true := by
  rfl

theorem am1_neg :
    checkAllocMod (mkMod am1VFn) (mkPMod am1NegPFn) x64AbiGc (mkSingleWit x64AbiGc am1VFn lyBasic) = false := by
  rfl

/-! #### AM2: Live register clobbered by two-address instruction before last use -/
private def am2VFn : VRegFn :=
  mkVFn "am2" [(0, .raw), (1, .raw)] [.raw] [(2, .raw), (3, .raw)]
    [{ bid := 0, params := [],
       insts := [.alu .add 2 0 1, .alu .sub 3 0 2],
       term := .ret [3] }]
    (v := .rawMv)

private def am2PosPFn : PhysFn :=
  mkPFn "am2" lyBasic
    [{ bid := 0,
       insts := [.pAlu .add (.reg 0) (.reg 7) (.reg 6),
                 .pAlu .sub (.reg 0) (.reg 7) (.reg 0)],
       term := .pRet }]
    (v := .rawMv)

-- Mutation: two-address add overwrites `rdi (7)` holding live `v0` before `sub 3 0 2` reads `rdi`!
private def am2NegPFn : PhysFn :=
  mkPFn "am2" lyBasic
    [{ bid := 0,
       insts := [.pAlu .add (.reg 7) (.reg 7) (.reg 6),
                 .pAlu .sub (.reg 0) (.reg 7) (.reg 7)],
       term := .pRet }]
    (v := .rawMv)

theorem am2_pos :
    checkAllocMod (mkMod am2VFn) (mkPMod am2PosPFn) x64AbiGc (mkSingleWit x64AbiGc am2VFn lyBasic) = true := by
  rfl

theorem am2_neg :
    checkAllocMod (mkMod am2VFn) (mkPMod am2NegPFn) x64AbiGc (mkSingleWit x64AbiGc am2VFn lyBasic) = false := by
  rfl

/-! #### AM3a: Callee-saved register (`rbx`) clobbered and not restored before `ret` -/
private def am3aVFn : VRegFn :=
  mkVFn "am3a" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [], insts := [.copy 1 0], term := .ret [1] }]
    (v := .rawMv) (framed := true)

private def am3aPosPFn : PhysFn :=
  mkPFn "am3a" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pCopy (.reg 3) (.reg 7),
                 .pMov (.reg 0) (.reg 3), .pMov (.reg 3) (.gcSlot 0), .pEpilogue],
       term := .pRet }]
    (v := .rawMv) (framed := true)

-- Mutation: omit restoring `rbx (3)` from `.gcSlot 0` before `ret`.
private def am3aNegPFn : PhysFn :=
  mkPFn "am3a" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pCopy (.reg 3) (.reg 7),
                 .pMov (.reg 0) (.reg 3), .pEpilogue],
       term := .pRet }]
    (v := .rawMv) (framed := true)

theorem am3a_pos :
    checkAllocMod (mkMod am3aVFn) (mkPMod am3aPosPFn) x64AbiGc (mkSingleWit x64AbiGc am3aVFn lyBasic) = true := by
  rfl

theorem am3a_neg :
    checkAllocMod (mkMod am3aVFn) (mkPMod am3aNegPFn) x64AbiGc (mkSingleWit x64AbiGc am3aVFn lyBasic) = false := by
  rfl

/-! #### AM3b: Callee-saved register (`rbx`) clobbered and not restored before `tailcall` -/
private def sigTail1 : FnSig := mkSig "callee1" [.raw] [.raw] .rawMv

private def am3bVFn : VRegFn :=
  mkVFn "am3b" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [], insts := [.copy 1 0], term := .tailcall "callee1" [1] }]
    (v := .rawMv) (framed := true)

private def am3bPosPFn : PhysFn :=
  mkPFn "am3b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pCopy (.reg 3) (.reg 7),
                 .pMov (.reg 7) (.reg 3), .pMov (.reg 3) (.gcSlot 0), .pEpilogue],
       term := .pTailcall "callee1" 1 }]
    (v := .rawMv) (framed := true)

private def am3bNegPFn : PhysFn :=
  mkPFn "am3b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pCopy (.reg 3) (.reg 7),
                 .pMov (.reg 7) (.reg 3), .pEpilogue],
       term := .pTailcall "callee1" 1 }]
    (v := .rawMv) (framed := true)

theorem am3b_pos :
    checkAllocMod (mkMod am3bVFn [sigTail1]) (mkPMod am3bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am3bVFn lyBasic) = true := by
  rfl

theorem am3b_neg :
    checkAllocMod (mkMod am3bVFn [sigTail1]) (mkPMod am3bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am3bVFn lyBasic) = false := by
  rfl

/-! #### AM4: Live GC-traced `.val` stored in untraced `.rawSlot` across collecting safepoint -/
private def sigVoid : FnSig := mkSig "gc_callee" [] [] .normalTc

private def am4VFn : VRegFn :=
  mkVFn "am4" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "gc_callee" [] [] true],
       term := .ret [0] }]
    (framed := true)

private def am4PosPFn : PhysFn :=
  mkPFn "am4" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: spill `.val` param `0` into `.rawSlot 0` instead of counted `.gcSlot 0` across collecting call!
private def am4NegPFn : PhysFn :=
  mkPFn "am4" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7),
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am4_pos :
    checkAllocMod (mkMod am4VFn [sigVoid]) (mkPMod am4PosPFn) x64AbiGc (mkSingleWit x64AbiGc am4VFn lyBasic) = true := by
  rfl

theorem am4_neg :
    checkAllocMod (mkMod am4VFn [sigVoid]) (mkPMod am4NegPFn) x64AbiGc (mkSingleWit x64AbiGc am4VFn lyBasic) = false := by
  rfl

/-! #### AM5: Raw untraced `i64` stored in counted `.gcSlot` across collecting safepoint -/
private def am5VFn : VRegFn :=
  mkVFn "am5" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [],
       insts := [.call "gc_callee" [] [] true],
       term := .ret [0] }]
    (framed := true)

private def am5PosPFn : PhysFn :=
  mkPFn "am5" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7),
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: spill `.raw` param `0` into counted `.gcSlot 0` (`curGcCount = 1`) across collecting call!
private def am5NegPFn : PhysFn :=
  mkPFn "am5" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am5_pos :
    checkAllocMod (mkMod am5VFn [sigVoid]) (mkPMod am5PosPFn) x64AbiGc (mkSingleWit x64AbiGc am5VFn lyBasic) = true := by
  rfl

theorem am5_neg :
    checkAllocMod (mkMod am5VFn [sigVoid]) (mkPMod am5NegPFn) x64AbiGc (mkSingleWit x64AbiGc am5VFn lyBasic) = false := by
  rfl

/-! #### AM6a: Wrong scalar rematerialized constant (`41` for `v = 42`) -/
private def am6aVFn : VRegFn :=
  mkVFn "am6a" [] [.raw] [(0, .raw)]
    [{ bid := 0, params := [],
       insts := [.constI64 0 42, .call "gc_callee" [] [] true],
       term := .ret [0] }]

private def am6aPosPFn : PhysFn :=
  mkPFn "am6a" lyBasic
    [{ bid := 0,
       insts := [.pConstI64 (.reg 0) 42, .pCall "gc_callee" 0 0 true,
                 .pRemat 0 (.reg 0) 42, .pSetMvMarker .zero],
       term := .pRet }]

-- Mutation: rematerialize `41` instead of `42`!
private def am6aNegPFn : PhysFn :=
  mkPFn "am6a" lyBasic
    [{ bid := 0,
       insts := [.pConstI64 (.reg 0) 42, .pCall "gc_callee" 0 0 true,
                 .pRemat 0 (.reg 0) 41, .pSetMvMarker .zero],
       term := .pRet }]

theorem am6a_pos :
    checkAllocMod (mkMod am6aVFn [sigVoid]) (mkPMod am6aPosPFn) x64AbiGc (mkSingleWit x64AbiGc am6aVFn lyBasic) = true := by
  rfl

theorem am6a_neg :
    checkAllocMod (mkMod am6aVFn [sigVoid]) (mkPMod am6aNegPFn) x64AbiGc (mkSingleWit x64AbiGc am6aVFn lyBasic) = false := by
  rfl

/-! #### AM6b: Non-dominating SSA variable rematerialization -/
-- Diamond: b0 branches to b1 (defines `constI64 2 42`, jumps to b3) and b2 (does not define `2`, jumps to b3).
-- In b3, `b1` does NOT dominate `b3` (idom(b3) = b0). Positive rematerializes `v1 = 42` defined in `b0`;
-- Negative attempts `pRemat 2 (.reg 0) 42` in `b3` (and even with a forged `domParent[3] = 1`, `checkDomTree` rejects!).
private def am6bPosVFn : VRegFn :=
  mkVFn "am6b" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [],
       insts := [.constI64 1 42, .cmp .eq 0 1],
       term := .br .eq 0 1 1 [] 2 [] },
     { bid := 1, params := [], insts := [], term := .jmp 3 [] },
     { bid := 2, params := [], insts := [], term := .jmp 3 [] },
     { bid := 3, params := [], insts := [], term := .ret [1] }]
    (v := .rawMv)

private def am6bNegVFn : VRegFn :=
  mkVFn "am6b" [(0, .raw)] [.raw] [(1, .raw), (2, .raw)]
    [{ bid := 0, params := [],
       insts := [.constI64 1 0, .cmp .eq 0 1],
       term := .br .eq 0 1 1 [] 2 [] },
     { bid := 1, params := [], insts := [.constI64 2 42], term := .jmp 3 [] },
     { bid := 2, params := [], insts := [], term := .jmp 3 [] },
     { bid := 3, params := [], insts := [], term := .ret [2] }]
    (v := .rawMv)

private def am6bPosPFn : PhysFn :=
  mkPFn "am6b" lyBasic
    [{ bid := 0, insts := [.pConstI64 (.reg 0) 42, .pCmp .eq (.reg 7) (.reg 0)], term := .pBr .eq 1 2 },
     { bid := 1, insts := [], term := .pJmp 3 },
     { bid := 2, insts := [], term := .pJmp 3 },
     { bid := 3, insts := [.pRemat 1 (.reg 0) 42], term := .pRet }]
    (v := .rawMv)

private def am6bNegPFn : PhysFn :=
  mkPFn "am6b" lyBasic
    [{ bid := 0, insts := [.pConstI64 (.reg 0) 0, .pCmp .eq (.reg 7) (.reg 0)], term := .pBr .eq 1 2 },
     { bid := 1, insts := [.pConstI64 (.reg 0) 42], term := .pJmp 3 },
     { bid := 2, insts := [], term := .pJmp 3 },
     { bid := 3, insts := [.pRemat 2 (.reg 0) 42], term := .pRet }]
    (v := .rawMv)

private def am6bWit (vFn : VRegFn) (dom3 : BlockId := 0) : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc vFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId vFn r) (.reg r)) eqEmpty
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic vFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1), (2, 2), (3, 3)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, eG), (2, eG), (3, eG)]
    entrySlotState := mapOfList [(0, s0), (1, s0), (2, s0), (3, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none), (2, none), (3, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    entryFramed    := mapOfList [(0, false), (1, false), (2, false), (3, false)]
    physRank       := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    domParent      := mapOfList [(1, 0), (2, 0), (3, dom3)]
    domDepth       := mapOfList [(0, 0), (1, 1), (2, 1), (3, if dom3 == 0 then 1 else 2)]
  }
  { fnWitnesses := [("am6b", fnWit)] }

theorem am6b_pos :
    checkAllocMod (mkMod am6bPosVFn) (mkPMod am6bPosPFn) x64AbiGc (am6bWit am6bPosVFn 0) = true := by
  rfl

theorem am6b_neg :
    checkAllocMod (mkMod am6bNegVFn) (mkPMod am6bNegPFn) x64AbiGc (am6bWit am6bNegVFn 0) = false := by
  rfl

-- Even with a forged `domParent[3] = 1`, Cooper-Harvey-Kennedy dom-tree verification rejects!
theorem am6b_forged_dom_neg :
    checkAllocMod (mkMod am6bNegVFn) (mkPMod am6bNegPFn) x64AbiGc (am6bWit am6bNegVFn 1) = false := by
  rfl

/-! #### AM6c: Mismatched simultaneous phi-edge swap -/
private def am6cVFn : VRegFn :=
  mkVFn "am6c" [(0, .raw), (1, .raw)] [.raw, .raw] [(2, .raw), (3, .raw)]
    [{ bid := 0, params := [], insts := [], term := .jmp 1 [1, 0] },
     { bid := 1, params := [2, 3], insts := [], term := .ret [2, 3] }]
    (v := .rawMv)

private def am6cPosPFn : PhysFn :=
  mkPFn "am6c" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 6), .pMov (.reg 2) (.reg 7)], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pRet }]
    (v := .rawMv)

-- Mutation: move `rdi (0)` into `rax` and `rdi (0)` into `rdx` instead of swapping `[1, 0]`!
private def am6cNegPFn : PhysFn :=
  mkPFn "am6c" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7), .pMov (.reg 2) (.reg 7)], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pRet }]
    (v := .rawMv)

private def am6cWit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am6cVFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId am6cVFn r) (.reg r)) eqEmpty
  let e1 := eqAdd (eqAdd eG 2 (.reg 0)) 3 (.reg 2)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am6cVFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, e1)]
    entrySlotState := mapOfList [(0, s0), (1, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0)]
    entryFramed    := mapOfList [(0, false), (1, false)]
    physRank       := mapOfList [(0, 0), (1, 0)]
    domParent      := mapSingleton 1 0
    domDepth       := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("am6c", fnWit)] }

theorem am6c_pos :
    checkAllocMod (mkMod am6cVFn) (mkPMod am6cPosPFn) x64AbiGc am6cWit = true := by
  rfl

theorem am6c_neg :
    checkAllocMod (mkMod am6cVFn) (mkPMod am6cNegPFn) x64AbiGc am6cWit = false := by
  rfl

/-! #### AM7a: Flag-clobbering op (`pClobberFlags` / `xor32`) inserted between `cmp` and `jcc` -/
private def am7aVFn : VRegFn :=
  mkVFn "am7a" [(0, .raw), (1, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [.cmp .lt 0 1], term := .br .lt 0 1 1 [] 2 [] },
     { bid := 1, params := [], insts := [], term := .ret [0] },
     { bid := 2, params := [], insts := [], term := .ret [1] }]
    (v := .rawMv)

private def am7aPosPFn : PhysFn :=
  mkPFn "am7a" lyBasic
    [{ bid := 0, insts := [.pCmp .lt (.reg 7) (.reg 6)], term := .pBr .lt 1 2 },
     { bid := 1, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet },
     { bid := 2, insts := [.pMov (.reg 0) (.reg 6)], term := .pRet }]
    (v := .rawMv)

-- Mutation: insert `pClobberFlags` between `pCmp` and `pBr`!
private def am7aNegPFn : PhysFn :=
  mkPFn "am7a" lyBasic
    [{ bid := 0, insts := [.pCmp .lt (.reg 7) (.reg 6), .pClobberFlags], term := .pBr .lt 1 2 },
     { bid := 1, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet },
     { bid := 2, insts := [.pMov (.reg 0) (.reg 6)], term := .pRet }]
    (v := .rawMv)

private def am7aWit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am7aVFn
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am7aVFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1), (2, 2)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, e0), (2, e0)]
    entrySlotState := mapOfList [(0, s0), (1, s0), (2, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none), (2, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0), (2, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0), (2, 0)]
    entryFramed    := mapOfList [(0, false), (1, false), (2, false)]
    physRank       := mapOfList [(0, 0), (1, 0), (2, 0)]
    domParent      := mapOfList [(1, 0), (2, 0)]
    domDepth       := mapOfList [(0, 0), (1, 1), (2, 1)]
  }
  { fnWitnesses := [("am7a", fnWit)] }

theorem am7a_pos :
    checkAllocMod (mkMod am7aVFn) (mkPMod am7aPosPFn) x64AbiGc am7aWit = true := by
  rfl

theorem am7a_neg :
    checkAllocMod (mkMod am7aVFn) (mkPMod am7aNegPFn) x64AbiGc am7aWit = false := by
  rfl

/-! #### AM7b: Stale `flagEq` reused across a phi-edge rebinding of compared variable `x` -/
-- Positive: `b0` compares `0 < 1`, jumps to `b1` with NO rebinding of `0` or `1`, `b1` branches on `0 < 1`.
-- Negative: `b0` compares `0 < 1`, jumps to `b1(0)` rebinding `0` from `1`, `b1` tries to reuse stale `flagEq = (.lt, 0, 1)`!
private def am7bPosVFn : VRegFn :=
  mkVFn "am7b" [(0, .raw), (1, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [.cmp .lt 0 1], term := .jmp 1 [] },
     { bid := 1, params := [], insts := [], term := .br .lt 0 1 2 [] 3 [] },
     { bid := 2, params := [], insts := [], term := .ret [0] },
     { bid := 3, params := [], insts := [], term := .ret [1] }]
    (v := .rawMv)

private def am7bNegVFn : VRegFn :=
  mkVFn "am7b" [(0, .raw), (1, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [.cmp .lt 0 1], term := .jmp 1 [1] },
     { bid := 1, params := [0], insts := [], term := .br .lt 0 1 2 [] 3 [] },
     { bid := 2, params := [], insts := [], term := .ret [0] },
     { bid := 3, params := [], insts := [], term := .ret [1] }]
    (v := .rawMv)

private def am7bPFn : PhysFn :=
  mkPFn "am7b" lyBasic
    [{ bid := 0, insts := [.pCmp .lt (.reg 7) (.reg 6)], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pBr .lt 2 3 },
     { bid := 2, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet },
     { bid := 3, insts := [.pMov (.reg 0) (.reg 6)], term := .pRet }]
    (v := .rawMv)

private def am7bWit (vFn : VRegFn) (hasParam : Bool) : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc vFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId vFn r) (.reg r)) eqEmpty
  let e1 := eqAdd (eqAdd eG 0 (.reg 6)) 1 (.reg 6)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic vFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1), (2, 2), (3, 3)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, if hasParam then e1 else e0), (2, e0), (3, e0)]
    entrySlotState := mapOfList [(0, s0), (1, s0), (2, s0), (3, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, some (.lt, 0, 1)), (2, none), (3, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    entryFramed    := mapOfList [(0, false), (1, false), (2, false), (3, false)]
    physRank       := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    domParent      := mapOfList [(1, 0), (2, 1), (3, 1)]
    domDepth       := mapOfList [(0, 0), (1, 1), (2, 2), (3, 2)]
  }
  { fnWitnesses := [("am7b", fnWit)] }

theorem am7b_pos :
    checkAllocMod (mkMod am7bPosVFn) (mkPMod am7bPFn) x64AbiGc (am7bWit am7bPosVFn false) = true := by
  rfl

theorem am7b_neg :
    checkAllocMod (mkMod am7bNegVFn) (mkPMod am7bPFn) x64AbiGc (am7bWit am7bNegVFn true) = false := by
  rfl

/-! #### AM8a: Forged `.valSafe` join on diamond where one arm leaves dead `.gcSlot 0` `.unknown` -/
private def am8aVFn : VRegFn :=
  mkVFn "am8a" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [], insts := [.constI64 1 0, .cmp .eq 0 1], term := .br .eq 0 1 1 [] 2 [] },
     { bid := 1, params := [], insts := [], term := .jmp 3 [] },
     { bid := 2, params := [], insts := [], term := .jmp 3 [] },
     { bid := 3, params := [], insts := [.call "gc_callee" [] [] true], term := .ret [0] }]
    (framed := true)

private def am8aPosPFn : PhysFn :=
  mkPFn "am8a" lyBasic
    [{ bid := 0, insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7), .pConstI64 (.reg 0) 0, .pCmp .eq (.reg 7) (.reg 0)], term := .pBr .eq 1 2 },
     { bid := 1, insts := [.pInitGcImm (.gcSlot 0) 7, .pSetGcHeader 1], term := .pJmp 3 },
     { bid := 2, insts := [.pInitGcImm (.gcSlot 0) 7, .pSetGcHeader 1], term := .pJmp 3 },
     { bid := 3, insts := [.pCall "gc_callee" 0 0 true, .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue], term := .pRet }]
    (framed := true)

-- Mutation: arm 2 omits `.pInitGcImm (.gcSlot 0) 7`, leaving `.gcSlot 0` `.unknown`, while witness forges `.valSafe` at join `b3`!
private def am8aNegPFn : PhysFn :=
  mkPFn "am8a" lyBasic
    [{ bid := 0, insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7), .pConstI64 (.reg 0) 0, .pCmp .eq (.reg 7) (.reg 0)], term := .pBr .eq 1 2 },
     { bid := 1, insts := [.pInitGcImm (.gcSlot 0) 7, .pSetGcHeader 1], term := .pJmp 3 },
     { bid := 2, insts := [.pSetGcHeader 1], term := .pJmp 3 },
     { bid := 3, insts := [.pCall "gc_callee" 0 0 true, .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue], term := .pRet }]
    (framed := true)

private def am8aWit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am8aVFn
  let eR := eqAdd (eqAdd ((ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId am8aVFn r) (.reg r)) eqEmpty)
              (ghostVarId am8aVFn x64AbiGc.fpReg) .fpSave) 0 (.rawSlot 0)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am8aVFn.params
  let sSafe := slotsWith x64AbiGc lyBasic am8aVFn.params [(.gcSlot 0, .valSafe)]
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1), (2, 2), (3, 3)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, eR), (2, eR), (3, eR)]
    entrySlotState := mapOfList [(0, s0), (1, s0), (2, s0), (3, sSafe)]
    entryFlagEq    := mapOfList [(0, none), (1, none), (2, none), (3, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0), (2, 0), (3, 1)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    entryFramed    := mapOfList [(0, false), (1, true), (2, true), (3, true)]
    physRank       := mapOfList [(0, 0), (1, 0), (2, 0), (3, 0)]
    domParent      := mapOfList [(1, 0), (2, 0), (3, 0)]
    domDepth       := mapOfList [(0, 0), (1, 1), (2, 1), (3, 1)]
  }
  { fnWitnesses := [("am8a", fnWit)] }

theorem am8a_pos :
    checkAllocMod (mkMod am8aVFn [sigVoid]) (mkPMod am8aPosPFn) x64AbiGc am8aWit = true := by
  rfl

theorem am8a_neg :
    checkAllocMod (mkMod am8aVFn [sigVoid]) (mkPMod am8aNegPFn) x64AbiGc am8aWit = false := by
  rfl

/-! #### AM8b: Raw value held in `rootReg` (`r14`) at collecting safepoint -/
private def am8bVFn : VRegFn :=
  mkVFn "am8b" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [.call "gc_callee" [] [] true], term := .ret [0] }]
    (framed := true)

private def am8bPosPFn : PhysFn :=
  mkPFn "am8b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7), .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: hold raw param `0` in `r14 (14)` across collecting call (even though `ghostCallee 14` was saved in `.gcSlot 0`)!
private def am8bNegPFn : PhysFn :=
  mkPFn "am8b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 14), .pSetGcHeader 1,
                 .pMov (.reg 14) (.reg 7),
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.reg 14), .pMov (.reg 14) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am8b_pos :
    checkAllocMod (mkMod am8bVFn [sigVoid]) (mkPMod am8bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am8bVFn lyBasic) = true := by
  rfl

theorem am8b_neg :
    checkAllocMod (mkMod am8bVFn [sigVoid]) (mkPMod am8bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am8bVFn lyBasic) = false := by
  rfl

/-! #### AM8c: Raw value held in TC MV-root slot `[tc + 232]` at collecting safepoint -/
private def am8cVFn : VRegFn := am8bVFn
private def am8cPosPFn : PhysFn := am8bPosPFn

-- Mutation: place raw param `0` into TC MV-root `.tcSlot 232` before collecting call!
private def am8cNegPFn : PhysFn :=
  mkPFn "am8b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7), .pMov (.tcSlot 232) (.reg 7),
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am8c_pos :
    checkAllocMod (mkMod am8cVFn [sigVoid]) (mkPMod am8cPosPFn) x64AbiGc (mkSingleWit x64AbiGc am8cVFn lyBasic) = true := by
  rfl

theorem am8c_neg :
    checkAllocMod (mkMod am8cVFn [sigVoid]) (mkPMod am8cNegPFn) x64AbiGc (mkSingleWit x64AbiGc am8cVFn lyBasic) = false := by
  rfl

/-! #### AM9: Stale `v_ret` equation retained in a callee-saved location across a loop `call` -/
private def sigRetVal : FnSig := mkSig "mk_val" [] [.val] .normalTc

private def am9VFn : VRegFn :=
  mkVFn "am9" [] [.val] [(0, .val)]
    [{ bid := 0, params := [],
       insts := [.call "mk_val" [] [0] true, .call "mk_val" [] [0] true],
       term := .ret [0] }]
    (framed := true)

private def am9PosPFn : PhysFn :=
  mkPFn "am9" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pSetGcHeader 1,
                 .pCall "mk_val" 0 1 true, .pMov (.reg 3) (.reg 0),
                 .pCall "mk_val" 0 1 true,
                 .pMov (.reg 3) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: after second `call` redefines `v0` in `rax (0)`, copy stale `v0` from `rbx (3)` into `rax (0)`!
private def am9NegPFn : PhysFn :=
  mkPFn "am9" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 3), .pSetGcHeader 1,
                 .pCall "mk_val" 0 1 true, .pMov (.reg 3) (.reg 0),
                 .pCall "mk_val" 0 1 true,
                 .pMov (.reg 0) (.reg 3), .pMov (.reg 3) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am9_pos :
    checkAllocMod (mkMod am9VFn [sigRetVal]) (mkPMod am9PosPFn) x64AbiGc (mkSingleWit x64AbiGc am9VFn lyBasic) = true := by
  rfl

theorem am9_neg :
    checkAllocMod (mkMod am9VFn [sigRetVal]) (mkPMod am9NegPFn) x64AbiGc (mkSingleWit x64AbiGc am9VFn lyBasic) = false := by
  rfl

/-! #### AM10: Wrong semantic ALU opcode (`add` replaced by `sub` with identical equations) -/
private def am10VFn : VRegFn :=
  mkVFn "am10" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [.alu .add 2 0 1], term := .ret [2] }]
    (v := .rawMv)

private def am10PosPFn : PhysFn :=
  mkPFn "am10" lyBasic
    [{ bid := 0, insts := [.pAlu .add (.reg 0) (.reg 7) (.reg 6)], term := .pRet }]
    (v := .rawMv)

private def am10NegPFn : PhysFn :=
  mkPFn "am10" lyBasic
    [{ bid := 0, insts := [.pAlu .sub (.reg 0) (.reg 7) (.reg 6)], term := .pRet }]
    (v := .rawMv)

theorem am10_pos :
    checkAllocMod (mkMod am10VFn) (mkPMod am10PosPFn) x64AbiGc (mkSingleWit x64AbiGc am10VFn lyBasic) = true := by
  rfl

theorem am10_neg :
    checkAllocMod (mkMod am10VFn) (mkPMod am10NegPFn) x64AbiGc (mkSingleWit x64AbiGc am10VFn lyBasic) = false := by
  rfl

/-! #### AM11: Forged entry equation witness `entryEqs[b0]` swapping parameters `a <-> b` -/
private def am11VFn : VRegFn :=
  mkVFn "am11" [(0, .raw), (1, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]
    (v := .rawMv)

private def am11PosPFn : PhysFn :=
  mkPFn "am11" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

private def am11NegPFn : PhysFn :=
  mkPFn "am11" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 6)], term := .pRet }]
    (v := .rawMv)

-- Forged witness swapping `(0, rsi)` and `(1, rdi)` at `entryEqs[0]`!
private def am11ForgedWit : AllocWitness :=
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId am11VFn r) (.reg r)) eqEmpty
  let eForged := eqAdd (eqAdd eG 0 (.reg 6)) 1 (.reg 7)
  let fnWit : FnAllocWitness := {
    blkMap         := mapSingleton 0 0
    stutterBlks    := .empty
    entryEqs       := mapSingleton 0 eForged
    entrySlotState := mapSingleton 0 (deriveEntrySlotTree x64AbiGc lyBasic am11VFn.params)
    entryFlagEq    := mapSingleton 0 none
    entryGcCount   := mapSingleton 0 0
    entryExtraArgc := mapSingleton 0 0
    entryFramed    := mapSingleton 0 false
    physRank       := mapSingleton 0 0
    domParent      := .empty
    domDepth       := mapSingleton 0 0
  }
  { fnWitnesses := [("am11", fnWit)] }

theorem am11_pos :
    checkAllocMod (mkMod am11VFn) (mkPMod am11PosPFn) x64AbiGc (mkSingleWit x64AbiGc am11VFn lyBasic) = true := by
  rfl

theorem am11_neg :
    checkAllocMod (mkMod am11VFn) (mkPMod am11NegPFn) x64AbiGc am11ForgedWit = false := by
  rfl

/-! #### AM12: Physical stuttering cycle `p1 -> p2 -> p1` (`M32` silent-loop injection) -/
private def am12VFn : VRegFn :=
  mkVFn "am12" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .jmp 1 [] },
     { bid := 1, params := [], insts := [], term := .ret [0] }]
    (v := .rawMv)

-- Positive: acyclic stuttering bridge `p1 (rank 2) -> p2 (rank 1) -> p3 (rank 0, non-stutter)`
private def am12PosPFn : PhysFn :=
  mkPFn "am12" lyBasic
    [{ bid := 0, insts := [], term := .pJmp 1 },
     { bid := 1, insts := [.pMov (.reg 0) (.reg 7)], term := .pJmp 2 },
     { bid := 2, insts := [], term := .pRet }]
    (v := .rawMv)

-- Negative: stuttering cycle `p1 -> p2 -> p1` (cannot satisfy strict `physRank` decrease on both edges)!
private def am12NegPFn : PhysFn :=
  mkPFn "am12" lyBasic
    [{ bid := 0, insts := [], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pJmp 2 },
     { bid := 2, insts := [], term := .pJmp 1 }]
    (v := .rawMv)

private def am12Wit (stut2 : Bool) : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am12VFn
  let e1 := eqAdd e0 0 (.reg 0)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am12VFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1), (2, 1)]
    stutterBlks    := if stut2 then setOfList [1, 2] else setOfList [1]
    entryEqs       := mapOfList [(0, e0), (1, e0), (2, if stut2 then e0 else e1)]
    entrySlotState := mapOfList [(0, s0), (1, s0), (2, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none), (2, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0), (2, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0), (2, 0)]
    entryFramed    := mapOfList [(0, false), (1, false), (2, false)]
    physRank       := mapOfList [(0, 0), (1, 2), (2, 1)]
    domParent      := mapSingleton 1 0
    domDepth       := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("am12", fnWit)] }

theorem am12_pos :
    checkAllocMod (mkMod am12VFn) (mkPMod am12PosPFn) x64AbiGc (am12Wit false) = true := by
  rfl

theorem am12_neg :
    checkAllocMod (mkMod am12VFn) (mkPMod am12NegPFn) x64AbiGc (am12Wit true) = false := by
  rfl

/-! #### AM13: Forged non-entry `entryEqs[join]` asserting `(p, rax)` when pred passes `a` in `rbx` while `rax` holds `b` -/
private def am13VFn : VRegFn :=
  mkVFn "am13" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [], term := .jmp 1 [0] },
     { bid := 1, params := [2], insts := [], term := .ret [2] }]
    (v := .rawMv)

private def am13PosPFn : PhysFn :=
  mkPFn "am13" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7)], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pRet }]
    (v := .rawMv)

-- Negative: predecessor puts `b (1)` in `rax (0)` and `a (0)` in `rcx (1)`, while forged witness claims `(p=2, rax)`!
private def am13NegPFn : PhysFn :=
  mkPFn "am13" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 1) (.reg 7), .pMov (.reg 0) (.reg 6)], term := .pJmp 1 },
     { bid := 1, insts := [], term := .pRet }]
    (v := .rawMv)

private def am13Wit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am13VFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId am13VFn r) (.reg r)) eqEmpty
  let eJoin := eqAdd eG 2 (.reg 0)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am13VFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, eJoin)]
    entrySlotState := mapOfList [(0, s0), (1, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0)]
    entryFramed    := mapOfList [(0, false), (1, false)]
    physRank       := mapOfList [(0, 0), (1, 0)]
    domParent      := mapSingleton 1 0
    domDepth       := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("am13", fnWit)] }

theorem am13_pos :
    checkAllocMod (mkMod am13VFn) (mkPMod am13PosPFn) x64AbiGc am13Wit = true := by
  rfl

theorem am13_neg :
    checkAllocMod (mkMod am13VFn) (mkPMod am13NegPFn) x64AbiGc am13Wit = false := by
  rfl

/-! #### AM14: Stale TC MV-root slot `[tc + 232]` equation reused across a `call` -/
private def am14VFn : VRegFn :=
  mkVFn "am14" [(0, .val)] [.val] []
    [{ bid := 0, params := [], insts := [.call "gc_callee" [] [] true], term := .ret [0] }]
    (framed := true)

private def am14PosPFn : PhysFn :=
  mkPFn "am14" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: keep `v0` only in `.tcSlot 232` across `call` (clobbered by full-bank MV-root clobber)!
private def am14NegPFn : PhysFn :=
  mkPFn "am14" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.tcSlot 232) (.reg 7),
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.tcSlot 232), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am14_pos :
    checkAllocMod (mkMod am14VFn [sigVoid]) (mkPMod am14PosPFn) x64AbiGc (mkSingleWit x64AbiGc am14VFn lyBasic) = true := by
  rfl

theorem am14_neg :
    checkAllocMod (mkMod am14VFn [sigVoid]) (mkPMod am14NegPFn) x64AbiGc (mkSingleWit x64AbiGc am14VFn lyBasic) = false := by
  rfl

/-! #### AM15a: Phi-mediated `l.ptr.to.i64 (l.addr v)` passed into successor containing collecting safepoint (AIR P1) -/
private def am15aPosVFn : VRegFn :=
  mkVFn "am15a" [(0, .val)] [.raw] [(1, .derived), (2, .raw), (3, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 1 0, .ptrToI64 2 1],
       term := .jmp 1 [2] },
     { bid := 1, params := [3],
       insts := [.i64ToPtr 1 3, .loadMem 2 1 0, .call "gc_callee" [] [] true],
       term := .ret [2] }]

-- Wait: in `am15aPosVFn`, `2` was seeded derived via `ptrToI64`, so let's make `4` the loaded non-derived `.raw` result!
private def am15aPosVFn' : VRegFn :=
  mkVFn "am15a" [(0, .val)] [.raw] [(1, .derived), (2, .derived), (3, .derived), (4, .derived), (5, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 1 0, .ptrToI64 2 1],
       term := .jmp 1 [2] },
     { bid := 1, params := [3],
       insts := [.i64ToPtr 4 3, .loadMem 5 4 0, .call "gc_callee" [] [] true],
       term := .ret [5] }]
    (framed := true)

-- Negative: move `call` BEFORE `i64ToPtr 4 3`, so phi-mediated derived `3` is live THROUGH collecting safepoint!
private def am15aNegVFn : VRegFn :=
  mkVFn "am15a" [(0, .val)] [.raw] [(1, .derived), (2, .derived), (3, .derived), (4, .derived), (5, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 1 0, .ptrToI64 2 1],
       term := .jmp 1 [2] },
     { bid := 1, params := [3],
       insts := [.call "gc_callee" [] [] true, .i64ToPtr 4 3, .loadMem 5 4 0],
       term := .ret [5] }]
    (framed := true)

private def am15aPosPFn : PhysFn :=
  mkPFn "am15a" lyBasic
    [{ bid := 0, insts := [.pPrologue, .pAddr (.reg 0) (.reg 7), .pPtrToI64 (.reg 0) (.reg 0)], term := .pJmp 1 },
     { bid := 1,
       insts := [.pI64ToPtr (.reg 0) (.reg 0), .pLoadMem (.rawSlot 0) (.reg 0) 0,
                 .pCall "gc_callee" 0 0 true, .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

private def am15aNegPFn : PhysFn :=
  mkPFn "am15a" lyBasic
    [{ bid := 0, insts := [.pPrologue, .pAddr (.reg 0) (.reg 7), .pPtrToI64 (.rawSlot 0) (.reg 0)], term := .pJmp 1 },
     { bid := 1,
       insts := [.pCall "gc_callee" 0 0 true, .pI64ToPtr (.reg 0) (.rawSlot 0),
                 .pLoadMem (.reg 0) (.reg 0) 0, .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

private def am15aWit (vFn : VRegFn) (loc3 : PhysLoc) : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc vFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId vFn r) (.reg r)) eqEmpty
  let e1 := eqAdd (eqAdd eG (ghostVarId vFn x64AbiGc.fpReg) .fpSave) 3 loc3
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic vFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, e1)]
    entrySlotState := mapOfList [(0, s0), (1, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0)]
    entryFramed    := mapOfList [(0, false), (1, true)]
    physRank       := mapOfList [(0, 0), (1, 0)]
    domParent      := mapSingleton 1 0
    domDepth       := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("am15a", fnWit)] }

theorem am15a_pos :
    checkAllocMod (mkMod am15aPosVFn' [sigVoid]) (mkPMod am15aPosPFn) x64AbiGc (am15aWit am15aPosVFn' (.reg 0)) = true := by
  rfl

theorem am15a_neg :
    checkAllocMod (mkMod am15aNegVFn [sigVoid]) (mkPMod am15aNegPFn) x64AbiGc (am15aWit am15aNegVFn (.rawSlot 0)) = false := by
  rfl

/-! #### AM15b: Heap-derived `ptr` from `l.addr` live through a collecting `call` (AIR P1) -/
private def am15bPosVFn : VRegFn :=
  mkVFn "am15b" [(0, .val)] [.raw] [(1, .derived), (2, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 1 0, .loadMem 2 1 0, .call "gc_callee" [] [] true],
       term := .ret [2] }]
    (framed := true)

private def am15bNegVFn : VRegFn :=
  mkVFn "am15b" [(0, .val)] [.raw] [(1, .derived), (2, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 1 0, .call "gc_callee" [] [] true, .loadMem 2 1 0],
       term := .ret [2] }]
    (framed := true)

private def am15bPosPFn : PhysFn :=
  mkPFn "am15b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pAddr (.reg 0) (.reg 7), .pLoadMem (.rawSlot 0) (.reg 0) 0,
                 .pCall "gc_callee" 0 0 true, .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

private def am15bNegPFn : PhysFn :=
  mkPFn "am15b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pAddr (.rawSlot 0) (.reg 7), .pCall "gc_callee" 0 0 true,
                 .pLoadMem (.reg 0) (.rawSlot 0) 0, .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am15b_pos :
    checkAllocMod (mkMod am15bPosVFn [sigVoid]) (mkPMod am15bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am15bPosVFn lyBasic) = true := by
  rfl

theorem am15b_neg :
    checkAllocMod (mkMod am15bNegVFn [sigVoid]) (mkPMod am15bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am15bNegVFn lyBasic) = false := by
  rfl

/-! #### AM15c: `select`-mediated derived heap pointer live through a collecting safepoint (AIR P1) -/
private def am15cPosVFn : VRegFn :=
  mkVFn "am15c" [(0, .val), (1, .raw)] [.raw] [(2, .derived), (3, .derived), (4, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 2 0, .select 3 1 2 2, .loadMem 4 3 0, .call "gc_callee" [] [] true],
       term := .ret [4] }]
    (framed := true)

private def am15cNegVFn : VRegFn :=
  mkVFn "am15c" [(0, .val), (1, .raw)] [.raw] [(2, .derived), (3, .derived), (4, .raw)]
    [{ bid := 0, params := [],
       insts := [.addr 2 0, .select 3 1 2 2, .call "gc_callee" [] [] true, .loadMem 4 3 0],
       term := .ret [4] }]
    (framed := true)

private def am15cPosPFn : PhysFn :=
  mkPFn "am15c" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pAddr (.reg 0) (.reg 7), .pSelect (.reg 0) (.reg 6) (.reg 0) (.reg 0),
                 .pLoadMem (.rawSlot 0) (.reg 0) 0, .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

private def am15cNegPFn : PhysFn :=
  mkPFn "am15c" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pAddr (.reg 0) (.reg 7), .pSelect (.rawSlot 0) (.reg 6) (.reg 0) (.reg 0),
                 .pCall "gc_callee" 0 0 true, .pLoadMem (.reg 0) (.rawSlot 0) 0, .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am15c_pos :
    checkAllocMod (mkMod am15cPosVFn [sigVoid]) (mkPMod am15cPosPFn) x64AbiGc (mkSingleWit x64AbiGc am15cPosVFn lyBasic) = true := by
  rfl

theorem am15c_neg :
    checkAllocMod (mkMod am15cNegVFn [sigVoid]) (mkPMod am15cNegPFn) x64AbiGc (mkSingleWit x64AbiGc am15cNegVFn lyBasic) = false := by
  rfl

/-! #### AM15d: Unproved potentially-heap-valued `l.val.bits v` live through moving GC
         (paired with proved non-pointer fixnum `l.val.bits` positive passing across collecting call!) -/
private def am15dPosVFn : VRegFn :=
  mkVFn "am15d" [(0, .val)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [],
       insts := [.valBits 1 0 .knownFixnumKind, .call "gc_callee" [] [] true],
       term := .ret [1] }]
    (framed := true)

-- Mutation: change `.knownFixnumKind` -> `.unproved` (seeds `derivedSet`, rejected live across GC & escape into `ret`)!
private def am15dNegVFn : VRegFn :=
  mkVFn "am15d" [(0, .val)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [],
       insts := [.valBits 1 0 .unproved, .call "gc_callee" [] [] true],
       term := .ret [1] }]
    (framed := true)

private def am15dPFn : PhysFn :=
  mkPFn "am15d" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pValBits (.rawSlot 0) (.reg 7), .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am15d_pos :
    checkAllocMod (mkMod am15dPosVFn [sigVoid]) (mkPMod am15dPFn) x64AbiGc (mkSingleWit x64AbiGc am15dPosVFn lyBasic) = true := by
  rfl

theorem am15d_neg :
    checkAllocMod (mkMod am15dNegVFn [sigVoid]) (mkPMod am15dPFn) x64AbiGc (mkSingleWit x64AbiGc am15dNegVFn lyBasic) = false := by
  rfl

/-! #### AM16a: x86-64 `.normalTc` single-value return omitting `mov [tc + 224], 0` -/
private def am16aVFn : VRegFn :=
  mkVFn "am16a" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]
    (v := .normalTc)

private def am16aPosPFn : PhysFn :=
  mkPFn "am16a" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7), .pSetMvMarker .zero], term := .pRet }]
    (v := .normalTc)

-- Mutation: omit `.pSetMvMarker .zero` (`mov [tc + 224], 0`)!
private def am16aNegPFn : PhysFn :=
  mkPFn "am16a" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .normalTc)

theorem am16a_pos :
    checkAllocMod (mkMod am16aVFn) (mkPMod am16aPosPFn) x64AbiGc (mkSingleWit x64AbiGc am16aVFn lyBasic) = true := by
  rfl

theorem am16a_neg :
    checkAllocMod (mkMod am16aVFn) (mkPMod am16aNegPFn) x64AbiGc (mkSingleWit x64AbiGc am16aVFn lyBasic) = false := by
  rfl

/-! #### AM16b: AArch64 `.normalTc` framed multi-value return publishing wrong frame marker in `[x28, #224]` -/
private def am16bVFn : VRegFn :=
  mkVFn "am16b" [(0, .raw), (1, .raw)] [.raw, .raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0, 1] }]
    (v := .normalTc) (framed := true)

private def am16bPosPFn : PhysFn :=
  mkPFn "am16b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pSetMvCount 2, .pSetMvMarker .a64Framed, .pEpilogue],
       term := .pRet }]
    (v := .normalTc) (framed := true)

-- Mutation: publish `.a64Frameless` instead of `.a64Framed` in `[x28, #224]`!
private def am16bNegPFn : PhysFn :=
  mkPFn "am16b" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pSetMvCount 2, .pSetMvMarker .a64Frameless, .pEpilogue],
       term := .pRet }]
    (v := .normalTc) (framed := true)

theorem am16b_pos :
    checkAllocMod (mkMod am16bVFn) (mkPMod am16bPosPFn) a64AbiGc (mkSingleWit a64AbiGc am16bVFn lyBasic) = true := by
  rfl

theorem am16b_neg :
    checkAllocMod (mkMod am16bVFn) (mkPMod am16bNegPFn) a64AbiGc (mkSingleWit a64AbiGc am16bVFn lyBasic) = false := by
  rfl

/-! #### AM17a: 7-argument call retaining a stale equation in `[tc + 520]` overwritten by nested 8-arg call -/
private def sig7 : FnSig := mkSig "f7" [.val, .val, .val, .val, .val, .val, .val] [] .normalTc
private def sig8 : FnSig := mkSig "f8" [.val, .val, .val, .val, .val, .val, .val, .val] [] .normalTc

private def am17aVFn : VRegFn :=
  mkVFn "am17a" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "f8" [0, 0, 0, 0, 0, 0, 0, 0] [] true,
                 .call "f7" [0, 0, 0, 0, 0, 0, 0] [] true],
       term := .ret [0] }]
    (framed := true)

private def am17aPosPFn : PhysFn :=
  mkPFn "am17a" lyWideExtra
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pMov (.reg 6) (.reg 7), .pMov (.reg 2) (.reg 7), .pMov (.reg 1) (.reg 7),
                 .pMov (.reg 8) (.reg 7), .pMov (.reg 9) (.reg 7),
                 .pMov (.tcSlot 512) (.reg 7), .pMov (.tcSlot 520) (.reg 7), .pSetExtraArgc 2,
                 .pCall "f8" 8 0 true,
                 -- Restage from `.gcSlot 0` after nested 8-arg call clobbered the entire TC extra bank:
                 .pMov (.reg 7) (.gcSlot 0), .pMov (.reg 6) (.gcSlot 0), .pMov (.reg 2) (.gcSlot 0),
                 .pMov (.reg 1) (.gcSlot 0), .pMov (.reg 8) (.gcSlot 0), .pMov (.reg 9) (.gcSlot 0),
                 .pMov (.tcSlot 512) (.gcSlot 0), .pSetExtraArgc 1,
                 .pCall "f7" 7 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Mutation: read `v0` from stale `.tcSlot 520` after nested 8-arg call!
private def am17aNegPFn : PhysFn :=
  mkPFn "am17a" lyWideExtra
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pMov (.reg 6) (.reg 7), .pMov (.reg 2) (.reg 7), .pMov (.reg 1) (.reg 7),
                 .pMov (.reg 8) (.reg 7), .pMov (.reg 9) (.reg 7),
                 .pMov (.tcSlot 512) (.reg 7), .pMov (.tcSlot 520) (.reg 7), .pSetExtraArgc 2,
                 .pCall "f8" 8 0 true,
                 .pMov (.reg 7) (.tcSlot 520), .pMov (.reg 6) (.gcSlot 0), .pMov (.reg 2) (.gcSlot 0),
                 .pMov (.reg 1) (.gcSlot 0), .pMov (.reg 8) (.gcSlot 0), .pMov (.reg 9) (.gcSlot 0),
                 .pMov (.tcSlot 512) (.gcSlot 0), .pSetExtraArgc 1,
                 .pCall "f7" 7 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am17a_pos :
    checkAllocMod (mkMod am17aVFn [sig7, sig8]) (mkPMod am17aPosPFn) x64AbiGc (mkSingleWit x64AbiGc am17aVFn lyWideExtra) = true := by
  rfl

theorem am17a_neg :
    checkAllocMod (mkMod am17aVFn [sig7, sig8]) (mkPMod am17aNegPFn) x64AbiGc (mkSingleWit x64AbiGc am17aVFn lyWideExtra) = false := by
  rfl

/-! #### AM17b: Callee with overflow parameters (`7 > 6`) returning without clearing `[tc + 200] := 0` -/
private def am17bVFn : VRegFn :=
  mkVFn "am17b" [(0, .val), (1, .val), (2, .val), (3, .val), (4, .val), (5, .val), (6, .val)] [.val] []
    [{ bid := 0, params := [], insts := [], term := .ret [6] }]

private def am17bPosPFn : PhysFn :=
  mkPFn "am17b" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 0) (.tcSlot 512), .pSetExtraArgc 0, .pSetMvMarker .zero],
       term := .pRet }]

-- Mutation: omit `.pSetExtraArgc 0` (`mov [tc + 200], 0`) before `ret`!
private def am17bNegPFn : PhysFn :=
  mkPFn "am17b" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 0) (.tcSlot 512), .pSetMvMarker .zero],
       term := .pRet }]

theorem am17b_pos :
    checkAllocMod (mkMod am17bVFn) (mkPMod am17bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am17bVFn lyBasic) = true := by
  rfl

theorem am17b_neg :
    checkAllocMod (mkMod am17bVFn) (mkPMod am17bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am17bVFn lyBasic) = false := by
  rfl

/-! #### AM17c: Non-collecting callee writing a raw value to unused TC MV-root `[tc + 256]` and returning `.rawVal` -/
private def am17cVFn : VRegFn :=
  mkVFn "am17c" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]

private def am17cPosPFn : PhysFn :=
  mkPFn "am17c" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7), .pSetMvMarker .zero], term := .pRet }]

-- Mutation: write raw param `0` into unused TC MV-root `.tcSlot 256` without restoring `.valSafe` before `ret`!
private def am17cNegPFn : PhysFn :=
  mkPFn "am17c" lyBasic
    [{ bid := 0, insts := [.pMov (.tcSlot 256) (.reg 7), .pMov (.reg 0) (.reg 7), .pSetMvMarker .zero], term := .pRet }]

theorem am17c_pos :
    checkAllocMod (mkMod am17cVFn) (mkPMod am17cPosPFn) x64AbiGc (mkSingleWit x64AbiGc am17cVFn lyBasic) = true := by
  rfl

theorem am17c_neg :
    checkAllocMod (mkMod am17cVFn) (mkPMod am17cNegPFn) x64AbiGc (mkSingleWit x64AbiGc am17cVFn lyBasic) = false := by
  rfl

/-! #### AM18: Two-collection stale-pointer reactivation (paired with reinitialized-slot positive!) -/
private def am18VFn : VRegFn :=
  mkVFn "am18" [(0, .val)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [],
       insts := [.constI64 1 0, .call "gc_callee" [] [] true, .call "gc_callee" [] [] true],
       term := .ret [1] }]
    (framed := true)

-- Positive: reinitialize `.gcSlot 0` with GC-safe immediate `nil = 7` before raising `curGcCount` `0 -> 1` for 2nd GC!
private def am18PosPFn : PhysFn :=
  mkPFn "am18" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pConstI64 (.rawSlot 0) 0,
                 .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 0,
                 .pCall "gc_callee" 0 0 true,
                 .pInitGcImm (.gcSlot 0) 7, .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

-- Negative: omit `.pInitGcImm (.gcSlot 0) 7`, raising `curGcCount` `0 -> 1` over stale pre-GC `.gcSlot 0`!
private def am18NegPFn : PhysFn :=
  mkPFn "am18" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pConstI64 (.rawSlot 0) 0,
                 .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 0,
                 .pCall "gc_callee" 0 0 true,
                 .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem am18_pos :
    checkAllocMod (mkMod am18VFn [sigVoid]) (mkPMod am18PosPFn) x64AbiGc (mkSingleWit x64AbiGc am18VFn lyBasic) = true := by
  rfl

theorem am18_neg :
    checkAllocMod (mkMod am18VFn [sigVoid]) (mkPMod am18NegPFn) x64AbiGc (mkSingleWit x64AbiGc am18VFn lyBasic) = false := by
  rfl

/-! #### AM19: `nhrMode = true` borrowing `r12` while containing a `trap` or `call` (paired with pure leaf NHR positive!) -/
private def nhrCfg12 : NhrConfig := { enabled := true, q12 := 2, q13 := 0 }

private def am19PosVFn : VRegFn :=
  mkVFn "am19" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [.alu .add 2 0 1], term := .ret [2] }]
    (v := .rawMv)

-- Negative VReg: single mutation adds a `trap` to the `nhrMode = true` function!
private def am19NegVFn : VRegFn :=
  mkVFn "am19" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [.alu .add 2 0 1], term := .trap .div0 none }]
    (v := .rawMv)

private def am19PosPFn : PhysFn :=
  mkPFn "am19" lyBasic
    [{ bid := 0,
       insts := [.pNhrInit (nhrSentinel 2 0) 2 0,
                 .pAlu .add (.reg 12) (.reg 7) (.reg 6),
                 .pMov (.reg 0) (.reg 12),
                 .pNhrRestore 2 0],
       term := .pRet }]
    (v := .rawMv) (nhr := nhrCfg12)

private def am19NegPFn : PhysFn :=
  mkPFn "am19" lyBasic
    [{ bid := 0,
       insts := [.pNhrInit (nhrSentinel 2 0) 2 0,
                 .pAlu .add (.reg 12) (.reg 7) (.reg 6),
                 .pNhrRestore 2 0],
       term := .pTrap .div0 none }]
    (v := .rawMv) (nhr := nhrCfg12)

theorem am19_pos :
    checkAllocMod (mkMod am19PosVFn) (mkPMod am19PosPFn) x64AbiGc (mkSingleWit x64AbiGc am19PosVFn lyBasic) = true := by
  rfl

theorem am19_neg :
    checkAllocMod (mkMod am19NegVFn) (mkPMod am19NegPFn) x64AbiGc (mkSingleWit x64AbiGc am19NegVFn lyBasic) = false := by
  rfl

/-! #### AM20a: Unpaired allocation edit writing protected TC slot `.tcSlot 296` (`jit_exp`) -/
private def am20aVFn : VRegFn :=
  mkVFn "am20a" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]
    (v := .rawMv)

private def am20aPosPFn : PhysFn :=
  mkPFn "am20a" lyBasic
    [{ bid := 0, insts := [.pMov (.tcSlot 512) (.reg 7), .pMov (.reg 0) (.tcSlot 512)], term := .pRet }]
    (v := .rawMv)

-- Mutation: target protected TC slot `.tcSlot 296` (`jit_exp`) instead of allowed `.tcSlot 512`!
private def am20aNegPFn : PhysFn :=
  mkPFn "am20a" lyBasic
    [{ bid := 0, insts := [.pMov (.tcSlot 296) (.reg 7), .pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

theorem am20a_pos :
    checkAllocMod (mkMod am20aVFn) (mkPMod am20aPosPFn) x64AbiGc (mkSingleWit x64AbiGc am20aVFn lyBasic) = true := by
  rfl

theorem am20a_neg :
    checkAllocMod (mkMod am20aVFn) (mkPMod am20aNegPFn) x64AbiGc (mkSingleWit x64AbiGc am20aVFn lyBasic) = false := by
  rfl

/-! #### AM20b: Paired physical instruction binding protected TC slot `.tcSlot 296` as destination -/
private def am20bVFn : VRegFn :=
  mkVFn "am20b" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [], insts := [.constI64 1 0], term := .ret [0] }]
    (v := .rawMv)

private def am20bPosPFn : PhysFn :=
  mkPFn "am20b" lyBasic
    [{ bid := 0, insts := [.pConstI64 (.tcSlot 512) 0, .pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

-- Mutation: paired `pConstI64` targets protected `.tcSlot 296`!
private def am20bNegPFn : PhysFn :=
  mkPFn "am20b" lyBasic
    [{ bid := 0, insts := [.pConstI64 (.tcSlot 296) 0, .pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

theorem am20b_pos :
    checkAllocMod (mkMod am20bVFn) (mkPMod am20bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am20bVFn lyBasic) = true := by
  rfl

theorem am20b_neg :
    checkAllocMod (mkMod am20bVFn) (mkPMod am20bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am20bVFn lyBasic) = false := by
  rfl

/-! #### AM21: Dead allocation move overwriting pinned heap-limit register `r13` (`hl`) outside `allocatableRegs` -/
private def am21VFn : VRegFn :=
  mkVFn "am21" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]
    (v := .rawMv)

private def am21PosPFn : PhysFn :=
  mkPFn "am21" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 10) (.reg 7), .pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

-- Mutation: dead move targets pinned heap-limit `r13 (13)` outside `allocatableRegs`!
private def am21NegPFn : PhysFn :=
  mkPFn "am21" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 13) (.reg 7), .pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .rawMv)

theorem am21_pos :
    checkAllocMod (mkMod am21VFn) (mkPMod am21PosPFn) x64AbiGc (mkSingleWit x64AbiGc am21VFn lyBasic) = true := by
  rfl

theorem am21_neg :
    checkAllocMod (mkMod am21VFn) (mkPMod am21NegPFn) x64AbiGc (mkSingleWit x64AbiGc am21VFn lyBasic) = false := by
  rfl

/-! #### AM21b: Live virtual value carried in scratch register (`r11` / `x16`) across paired op or in `entryEqs[b]`
         (paired with stock x86-64 `r11` copy-cycle positive AND AArch64 spilled-allocation positive!) -/
private def am21bVFn : VRegFn :=
  mkVFn "am21b" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [.alu .add 2 0 1], term := .ret [2] }]
    (v := .rawMv)

-- Positive: `r11` used strictly as local edit temp before paired `pAlu` (which reads only allocatable regs).
private def am21bPosPFn : PhysFn :=
  mkPFn "am21b" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 11) (.reg 7), .pMov (.reg 10) (.reg 11),
                 .pAlu .add (.reg 0) (.reg 10) (.reg 6)],
       term := .pRet }]
    (v := .rawMv)

-- Negative 1: paired `pAlu` attempts to read operand directly from scratch register `r11`!
private def am21bNegPFn : PhysFn :=
  mkPFn "am21b" lyBasic
    [{ bid := 0,
       insts := [.pMov (.reg 11) (.reg 7),
                 .pAlu .add (.reg 0) (.reg 11) (.reg 6)],
       term := .pRet }]
    (v := .rawMv)

-- Negative 2: forged `entryEqs[1]` naming scratch register `r11` rejected upfront!
private def am21bBoundaryVFn : VRegFn :=
  mkVFn "am21b_b" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .jmp 1 [] },
     { bid := 1, params := [], insts := [], term := .ret [0] }]
    (v := .rawMv)

private def am21bBoundaryPFn : PhysFn :=
  mkPFn "am21b_b" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 11) (.reg 7)], term := .pJmp 1 },
     { bid := 1, insts := [.pMov (.reg 0) (.reg 11)], term := .pRet }]
    (v := .rawMv)

private def am21bForgedWit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc am21bBoundaryVFn
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId am21bBoundaryVFn r) (.reg r)) eqEmpty
  let e1 := eqAdd eG 0 (.reg 11)
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic am21bBoundaryVFn.params
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList [(0, 0), (1, 1)]
    stutterBlks    := .empty
    entryEqs       := mapOfList [(0, e0), (1, e1)]
    entrySlotState := mapOfList [(0, s0), (1, s0)]
    entryFlagEq    := mapOfList [(0, none), (1, none)]
    entryGcCount   := mapOfList [(0, 0), (1, 0)]
    entryExtraArgc := mapOfList [(0, 0), (1, 0)]
    entryFramed    := mapOfList [(0, false), (1, false)]
    physRank       := mapOfList [(0, 0), (1, 0)]
    domParent      := mapSingleton 1 0
    domDepth       := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("am21b_b", fnWit)] }

theorem am21b_pos :
    checkAllocMod (mkMod am21bVFn) (mkPMod am21bPosPFn) x64AbiGc (mkSingleWit x64AbiGc am21bVFn lyBasic) = true := by
  rfl

theorem am21b_neg :
    checkAllocMod (mkMod am21bVFn) (mkPMod am21bNegPFn) x64AbiGc (mkSingleWit x64AbiGc am21bVFn lyBasic) = false := by
  rfl

theorem am21b_forged_entryEqs_neg :
    checkAllocMod (mkMod am21bBoundaryVFn) (mkPMod am21bBoundaryPFn) x64AbiGc am21bForgedWit = false := by
  rfl

/-! #### AM22: Forged entry `SlotTree` changing a single inactive TC overflow leaf from `.unknown` to `.valSafe` -/
private def am22VFn : VRegFn :=
  mkVFn "am22" [(0, .val)] [.val] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]

private def am22PFn : PhysFn :=
  mkPFn "am22" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7), .pSetMvMarker .zero], term := .pRet }]

-- Forged witness flipping inactive TC overflow slot 0 (`.tcSlot 512`, `0 >= entryExtraArgc = 0`) to `.valSafe`!
private def am22ForgedWit : AllocWitness :=
  let sForged := slotsWith x64AbiGc lyBasic am22VFn.params [(.tcSlot 512, .valSafe)]
  let fnWit : FnAllocWitness := {
    blkMap         := mapSingleton 0 0
    stutterBlks    := .empty
    entryEqs       := mapSingleton 0 (buildEntryEqs x64AbiGc am22VFn)
    entrySlotState := mapSingleton 0 sForged
    entryFlagEq    := mapSingleton 0 none
    entryGcCount   := mapSingleton 0 0
    entryExtraArgc := mapSingleton 0 0
    entryFramed    := mapSingleton 0 false
    physRank       := mapSingleton 0 0
    domParent      := .empty
    domDepth       := mapSingleton 0 0
  }
  { fnWitnesses := [("am22", fnWit)] }

theorem am22_pos :
    checkAllocMod (mkMod am22VFn) (mkPMod am22PFn) x64AbiGc (mkSingleWit x64AbiGc am22VFn lyBasic) = true := by
  rfl

theorem am22_neg :
    checkAllocMod (mkMod am22VFn) (mkPMod am22PFn) x64AbiGc am22ForgedWit = false := by
  rfl

/-! ### 3. Additional Required Positive & Fail-Closed Controls -/

/-! #### Allocation-return advanced-`hp` positive (allocating via `allocVal` and returning with bumped `hp`) -/
private def allocRetVFn : VRegFn :=
  mkVFn "alloc_ret" [] [.val] [(0, .val)]
    [{ bid := 0, params := [], insts := [.allocVal 0 4], term := .ret [0] }]

private def allocRetPFn : PhysFn :=
  mkPFn "alloc_ret" lyBasic
    [{ bid := 0, insts := [.pAllocVal (.reg 0) 4, .pSetMvMarker .zero], term := .pRet }]

theorem alloc_ret_advanced_hp_pos :
    checkAllocMod (mkMod allocRetVFn) (mkPMod allocRetPFn) x64AbiGc (mkSingleWit x64AbiGc allocRetVFn lyBasic) = true := by
  rfl

/-! #### AArch64 spilled-allocation positive (using `a64AbiGc`, `x16` scratch edit temp, framed prologue/epilogue) -/
private def a64SpillVFn : VRegFn :=
  mkVFn "a64_spill" [(0, .val)] [.val] [(1, .val)]
    [{ bid := 0, params := [],
       insts := [.allocVal 1 2],
       term := .ret [0] }]
    (v := .normalTc) (framed := true)

private def a64SpillPFn : PhysFn :=
  mkPFn "a64_spill" lyBasic
    [{ bid := 0,
       insts := [.pPrologue,
                 .pMov (.reg 16) (.reg 0), .pMov (.gcSlot 0) (.reg 16), .pSetGcHeader 1,
                 .pAllocVal (.reg 1) 2,
                 .pMov (.reg 16) (.gcSlot 0), .pMov (.reg 0) (.reg 16),
                 .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (v := .normalTc) (framed := true)

theorem a64_spilled_alloc_pos :
    checkAllocMod (mkMod a64SpillVFn) (mkPMod a64SpillPFn) a64AbiGc (mkSingleWit a64AbiGc a64SpillVFn lyBasic) = true := by
  rfl

/-! #### `.noTc` fail-closed rejection control -/
private def noTcVFn : VRegFn :=
  mkVFn "no_tc" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [], insts := [], term := .ret [0] }]
    (v := .noTc)

private def noTcPFn : PhysFn :=
  mkPFn "no_tc" lyBasic
    [{ bid := 0, insts := [.pMov (.reg 0) (.reg 7)], term := .pRet }]
    (v := .noTc)

theorem noTc_rejected_neg :
    checkAllocMod (mkMod noTcVFn) (mkPMod noTcPFn) x64AbiGc (mkSingleWit x64AbiGc noTcVFn lyBasic) = false := by
  rfl

/-! ### 4. Wide-`M_slots` (`M_slots = 135 >= 128`, High Fan-In = 8, `|E_max| = 2`) Kernel Reduction Benchmark -/

-- `maxGcSlots = 120`, `|rootRegs| = 3`, `4` MV-roots, `maxExtraArgc = 8` -> `M_slots = 135 >= 128`!
-- 8 predecessor blocks (`b1..b8`) fanning into join block `b9` with narrow equation set (`|E_max| = 2` real eqs + ghosts),
-- verifying single-pass `SlotTree` kernel reduction completes well under 5 seconds via `by rfl`!
private def lyWide135 : FrameLayout := { maxGcSlots := 120, maxRawSlots := 4, maxExtraArgc := 8 }

theorem wide135_m_slots_ge_128 : totalGcSlots x64AbiGc lyWide135 = 135 := by rfl

private def wideVFn : VRegFn :=
  mkVFn "wide_fanin_135" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [.cmp .eq 0 1], term := .br .eq 0 1 1 [] 2 [] },
     { bid := 1, params := [], insts := [.cmp .lt 0 1], term := .br .lt 0 1 3 [] 4 [] },
     { bid := 2, params := [], insts := [.cmp .lt 0 1], term := .br .lt 0 1 5 [] 6 [] },
     { bid := 3, params := [], insts := [.cmp .gt 0 1], term := .br .gt 0 1 7 [] 8 [] },
     { bid := 4, params := [], insts := [.cmp .gt 0 1], term := .br .gt 0 1 9 [] 10 [] },
     { bid := 5, params := [], insts := [.cmp .gt 0 1], term := .br .gt 0 1 11 [] 12 [] },
     { bid := 6, params := [], insts := [.cmp .gt 0 1], term := .br .gt 0 1 13 [] 14 [] },
     -- 8 fan-in predecessors `7..14` all jumping into join block `15`:
     { bid := 7,  params := [], insts := [], term := .jmp 15 [0] },
     { bid := 8,  params := [], insts := [], term := .jmp 15 [1] },
     { bid := 9,  params := [], insts := [], term := .jmp 15 [0] },
     { bid := 10, params := [], insts := [], term := .jmp 15 [1] },
     { bid := 11, params := [], insts := [], term := .jmp 15 [0] },
     { bid := 12, params := [], insts := [], term := .jmp 15 [1] },
     { bid := 13, params := [], insts := [], term := .jmp 15 [0] },
     { bid := 14, params := [], insts := [], term := .jmp 15 [1] },
     { bid := 15, params := [2], insts := [.call "gc_callee" [] [] true], term := .ret [2] }]
    (framed := true)

private def widePFn : PhysFn :=
  mkPFn "wide_fanin_135" lyWide135
    [{ bid := 0, insts := [.pPrologue, .pInitGcImm (.gcSlot 0) 7, .pSetGcHeader 1, .pCmp .eq (.reg 7) (.reg 6)], term := .pBr .eq 1 2 },
     { bid := 1, insts := [.pCmp .lt (.reg 7) (.reg 6)], term := .pBr .lt 3 4 },
     { bid := 2, insts := [.pCmp .lt (.reg 7) (.reg 6)], term := .pBr .lt 5 6 },
     { bid := 3, insts := [.pCmp .gt (.reg 7) (.reg 6)], term := .pBr .gt 7 8 },
     { bid := 4, insts := [.pCmp .gt (.reg 7) (.reg 6)], term := .pBr .gt 9 10 },
     { bid := 5, insts := [.pCmp .gt (.reg 7) (.reg 6)], term := .pBr .gt 11 12 },
     { bid := 6, insts := [.pCmp .gt (.reg 7) (.reg 6)], term := .pBr .gt 13 14 },
     { bid := 7,  insts := [.pMov (.rawSlot 0) (.reg 7)], term := .pJmp 15 },
     { bid := 8,  insts := [.pMov (.rawSlot 0) (.reg 6)], term := .pJmp 15 },
     { bid := 9,  insts := [.pMov (.rawSlot 0) (.reg 7)], term := .pJmp 15 },
     { bid := 10, insts := [.pMov (.rawSlot 0) (.reg 6)], term := .pJmp 15 },
     { bid := 11, insts := [.pMov (.rawSlot 0) (.reg 7)], term := .pJmp 15 },
     { bid := 12, insts := [.pMov (.rawSlot 0) (.reg 6)], term := .pJmp 15 },
     { bid := 13, insts := [.pMov (.rawSlot 0) (.reg 7)], term := .pJmp 15 },
     { bid := 14, insts := [.pMov (.rawSlot 0) (.reg 6)], term := .pJmp 15 },
     { bid := 15, insts := [.pCall "gc_callee" 0 0 true, .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue], term := .pRet }]
    (framed := true)

private def wideWit : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc wideVFn
  let e0Fr := eqAdd e0 (ghostVarId wideVFn x64AbiGc.fpReg) .fpSave
  let eG := (ghostRegs x64AbiGc).foldl (fun e r => eqAdd e (ghostVarId wideVFn r) (.reg r)) eqEmpty
  let eJoin := eqAdd (eqAdd eG (ghostVarId wideVFn x64AbiGc.fpReg) .fpSave) 2 (.rawSlot 0)
  let s0 := deriveEntrySlotTree x64AbiGc lyWide135 wideVFn.params
  let s1 := updateSlot x64AbiGc lyWide135 s0 (.gcSlot 0) .valSafe
  let blks := List.range 16
  let fnWit : FnAllocWitness := {
    blkMap         := mapOfList (blks.map (fun b => (b, b)))
    stutterBlks    := .empty
    entryEqs       := mapOfList ((0, e0) :: (15, eJoin) :: (List.range 14).map (fun i => (i + 1, e0Fr)))
    entrySlotState := mapOfList ((0, s0) :: (List.range 15).map (fun i => (i + 1, s1)))
    entryFlagEq    := mapOfList (blks.map (fun b => (b, none)))
    entryGcCount   := mapOfList ((0, 0) :: (List.range 15).map (fun i => (i + 1, 1)))
    entryExtraArgc := mapOfList (blks.map (fun b => (b, 0)))
    entryFramed    := mapOfList ((0, false) :: (List.range 15).map (fun i => (i + 1, true)))
    physRank       := mapOfList (blks.map (fun b => (b, 0)))
    domParent      := mapOfList [(1, 0), (2, 0), (3, 1), (4, 1), (5, 2), (6, 2),
                                 (7, 3), (8, 3), (9, 4), (10, 4), (11, 5), (12, 5),
                                 (13, 6), (14, 6), (15, 0)]
    domDepth       := mapOfList [(0, 0), (1, 1), (2, 1), (3, 2), (4, 2), (5, 2), (6, 2),
                                 (7, 3), (8, 3), (9, 3), (10, 3), (11, 3), (12, 3),
                                 (13, 3), (14, 3), (15, 1)]
  }
  { fnWitnesses := [("wide_fanin_135", fnWit)] }

theorem wide_slots_135_high_fanin_pos :
    checkAllocMod (mkMod wideVFn [sigVoid]) (mkPMod widePFn) x64AbiGc wideWit = true := by
  rfl

/-! ### 5. Adversarial Audit R1 Regression Tests (`H2` NHR CFG/Clobber/Tailcall ABI + `M1` `mayCollect`) -/

/-! #### H2a: Multi-block `nhrMode` bypass without `pNhrInit` (paired with valid multi-block NHR positive) -/
private def nhrMultiVFn : VRegFn :=
  mkVFn "nhr_multi" [(0, .raw), (1, .raw)] [.raw] [(2, .raw)]
    [{ bid := 0, params := [], insts := [], term := .jmp 1 [] },
     { bid := 1, params := [], insts := [.alu .add 2 0 1], term := .ret [2] }]
    (v := .rawMv)

-- Positive: `b0` runs `pNhrInit` before jumping to `b1`, where `r12` is borrowed and restored.
private def nhrMultiPosPFn : PhysFn :=
  mkPFn "nhr_multi" lyBasic
    [{ bid := 0, insts := [.pNhrInit (nhrSentinel 2 0) 2 0], term := .pJmp 1 },
     { bid := 1, insts := [.pAlu .add (.reg 12) (.reg 7) (.reg 6), .pMov (.reg 0) (.reg 12), .pNhrRestore 2 0], term := .pRet }]
    (v := .rawMv) (nhr := nhrCfg12)

-- Exploit: `b0` omits `pNhrInit` and jumps directly to `b1`, then borrows `r12` and calls `pNhrRestore`!
private def nhrBypassNegPFn : PhysFn :=
  mkPFn "nhr_multi" lyBasic
    [{ bid := 0, insts := [], term := .pJmp 1 },
     { bid := 1, insts := [.pAlu .add (.reg 12) (.reg 7) (.reg 6), .pMov (.reg 0) (.reg 12), .pNhrRestore 2 0], term := .pRet }]
    (v := .rawMv) (nhr := nhrCfg12)

private def mkNhrMultiWit (b1InitDone : Bool) : AllocWitness :=
  let e0 := buildEntryEqs x64AbiGc nhrMultiVFn
  let s0 := deriveEntrySlotTree x64AbiGc lyBasic nhrMultiVFn.params
  let fnWit : FnAllocWitness := {
    blkMap           := mapOfList [(0, 0), (1, 1)]
    stutterBlks      := .empty
    entryEqs         := mapOfList [(0, e0), (1, e0)]
    entrySlotState   := mapOfList [(0, s0), (1, s0)]
    entryFlagEq      := mapOfList [(0, none), (1, none)]
    entryGcCount     := mapOfList [(0, 0), (1, 0)]
    entryExtraArgc   := mapOfList [(0, 0), (1, 0)]
    entryFramed      := mapOfList [(0, false), (1, false)]
    entryNhrInitDone := mapOfList [(0, false), (1, b1InitDone)]
    entryNhrRestored := mapOfList [(0, false), (1, false)]
    physRank         := mapOfList [(0, 0), (1, 0)]
    domParent        := mapSingleton 1 0
    domDepth         := mapOfList [(0, 0), (1, 1)]
  }
  { fnWitnesses := [("nhr_multi", fnWit)] }

theorem nhr_multiblock_pos :
    checkAllocMod (mkMod nhrMultiVFn) (mkPMod nhrMultiPosPFn) x64AbiGc (mkNhrMultiWit true) = true := by
  rfl

theorem exploit_nhr_bypass_no_init_neg :
    checkAllocMod (mkMod nhrMultiVFn) (mkPMod nhrBypassNegPFn) x64AbiGc (mkNhrMultiWit false) = false := by
  rfl

theorem exploit_nhr_bypass_no_init_forged_wit_neg :
    checkAllocMod (mkMod nhrMultiVFn) (mkPMod nhrBypassNegPFn) x64AbiGc (mkNhrMultiWit true) = false := by
  rfl

/-! #### H2b: Clobbering borrowed `r12` after `pNhrRestore` before `pRet` -/
private def nhrClobberAfterRestorePFn : PhysFn :=
  mkPFn "am19" lyBasic
    [{ bid := 0,
       insts := [.pNhrInit (nhrSentinel 2 0) 2 0,
                 .pAlu .add (.reg 12) (.reg 7) (.reg 6),
                 .pMov (.reg 0) (.reg 12),
                 .pNhrRestore 2 0,
                 .pMov (.reg 12) (.reg 7)],
       term := .pRet }]
    (v := .rawMv) (nhr := nhrCfg12)

theorem exploit_nhr_clobber_after_restore_neg :
    checkAllocMod (mkMod am19PosVFn) (mkPMod nhrClobberAfterRestorePFn) x64AbiGc (mkSingleWit x64AbiGc am19PosVFn lyBasic) = false := by
  rfl

/-! #### H2c: `.normalTc` function tail-calling `.rawMv` callee (`abiVariant` mismatch) -/
private def tailAbiMismatchVFn : VRegFn :=
  mkVFn "tail_abi_mismatch" [(0, .raw)] [.raw] [(1, .raw)]
    [{ bid := 0, params := [], insts := [.copy 1 0], term := .tailcall "callee1" [1] }]
    (v := .normalTc)

private def tailAbiMismatchPFn : PhysFn :=
  mkPFn "tail_abi_mismatch" lyBasic
    [{ bid := 0,
       insts := [.pCopy (.reg 7) (.reg 7)],
       term := .pTailcall "callee1" 1 }]
    (v := .normalTc)

theorem exploit_tailcall_abi_variant_mismatch_neg :
    checkAllocMod (mkMod tailAbiMismatchVFn [sigTail1]) (mkPMod tailAbiMismatchPFn) x64AbiGc
      (mkSingleWit x64AbiGc tailAbiMismatchVFn lyBasic) = false := by
  rfl

/-! #### M1: Both sides lying `mayCollect = false` against a collecting `FnSig` (`AM4` bypass attempt) -/
private def mayCollectLieVFn : VRegFn :=
  mkVFn "am4_lie" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "gc_callee" [] [] false],
       term := .ret [0] }]
    (framed := true)

private def mayCollectLiePFn : PhysFn :=
  mkPFn "am4_lie" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7),
                 .pCall "gc_callee" 0 0 false,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem exploit_may_collect_lie_neg :
    checkAllocMod (mkMod mayCollectLieVFn [sigVoid]) (mkPMod mayCollectLiePFn) x64AbiGc
      (mkSingleWit x64AbiGc mayCollectLieVFn lyBasic) = false := by
  rfl

-- Positive control: explicitly declared non-collecting pure leaf helper (`mayCollect := false`) in trusted `extSigs`.
private def sigLeafNonGc : FnSig :=
  { name := "leaf_helper", paramReps := [], retReps := [], abiVariant := .normalTc, mayCollect := false }

private def nonGcHelperVFn : VRegFn :=
  mkVFn "non_gc_helper" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "leaf_helper" [] [] false],
       term := .ret [0] }]
    (framed := true)

private def nonGcHelperPFn : PhysFn :=
  mkPFn "non_gc_helper" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7),
                 .pCall "leaf_helper" 0 0 false,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem non_collecting_declared_helper_pos :
    checkAllocMod (mkMod nonGcHelperVFn [sigLeafNonGc]) (mkPMod nonGcHelperPFn) x64AbiGc
      (mkSingleWit x64AbiGc nonGcHelperVFn lyBasic) = true := by
  rfl

/-! ### 6. Adversarial Audit R2 Regression Tests (`C4` Unframed Counted GC Roots) -/

-- Exploit C4a: frameless function sets `pSetGcHeader 1` without a live allocated frame
-- (runtime `rbp`-chain frame walker scans ZERO slots in an unframed function!).
private def unframedGcHdrVFn : VRegFn :=
  mkVFn "unframed_gc_hdr" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "gc_callee" [] [] true],
       term := .ret [0] }]
    (framed := false)

private def unframedGcHdrNegPFn : PhysFn :=
  mkPFn "unframed_gc_hdr" lyBasic
    [{ bid := 0,
       insts := [.pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero],
       term := .pRet }]
    (framed := false)

theorem exploit_unframed_gc_hdr_neg :
    checkAllocMod (mkMod unframedGcHdrVFn [sigVoid]) (mkPMod unframedGcHdrNegPFn) x64AbiGc
      (mkSingleWit x64AbiGc unframedGcHdrVFn lyBasic) = false := by
  rfl

-- Exploit C4b: framed function sets `pSetGcHeader 1`, tears down frame with `pEpilogue`,
-- and then executes a collecting safepoint with `curGcCount = 1` and `framed = false`!
private def postEpilogueGcNegPFn : PhysFn :=
  mkPFn "am4" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pEpilogue,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero],
       term := .pRet }]
    (framed := true)

theorem exploit_post_epilogue_gc_safepoint_neg :
    checkAllocMod (mkMod am4VFn [sigVoid]) (mkPMod postEpilogueGcNegPFn) x64AbiGc
      (mkSingleWit x64AbiGc am4VFn lyBasic) = false := by
  rfl

/-! ### 7. Adversarial Audit R3 Regression Tests (`C3` Frame-Lifetime Discipline for Stack Slots) -/

-- Exploit C3a: re-prologue stale GC slot survival across frame teardown and non-collecting call:
-- `prologue; mov gc0<-rdi; setGcHdr 1; epilogue; call leaf; prologue; call gc; mov rax<-gc0; epilogue; ret`
private def rePrologueStaleGcVFn : VRegFn :=
  mkVFn "reprologue_stale_gc" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "leaf_helper" [] [] false, .call "gc_callee" [] [] true],
       term := .ret [0] }]
    (framed := true)

private def rePrologueStaleGcNegPFn : PhysFn :=
  mkPFn "reprologue_stale_gc" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.gcSlot 0) (.reg 7), .pSetGcHeader 1,
                 .pEpilogue,
                 .pCall "leaf_helper" 0 0 false,
                 .pPrologue,
                 .pCall "gc_callee" 0 0 true,
                 .pMov (.reg 0) (.gcSlot 0), .pSetMvMarker .zero, .pEpilogue],
       term := .pRet }]
    (framed := true)

theorem exploit_reprologue_stale_gc_slot_neg :
    checkAllocMod (mkMod rePrologueStaleGcVFn [sigLeafNonGc, sigVoid])
      (mkPMod rePrologueStaleGcNegPFn) x64AbiGc
      (mkSingleWit x64AbiGc rePrologueStaleGcVFn lyBasic) = false := by
  rfl

-- Exploit C3b: post-epilogue raw slot reload across non-collecting call:
-- `prologue; mov raw0<-rdi; epilogue; call leaf; mov rax<-raw0; ret`
private def postEpilogueRawVFn : VRegFn :=
  mkVFn "post_epilogue_raw" [(0, .raw)] [.raw] []
    [{ bid := 0, params := [],
       insts := [.call "leaf_helper" [] [] false],
       term := .ret [0] }]
    (framed := true)

private def postEpilogueRawNegPFn : PhysFn :=
  mkPFn "post_epilogue_raw" lyBasic
    [{ bid := 0,
       insts := [.pPrologue, .pMov (.rawSlot 0) (.reg 7), .pEpilogue,
                 .pCall "leaf_helper" 0 0 false,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero],
       term := .pRet }]
    (framed := true)

theorem exploit_post_epilogue_raw_slot_reload_neg :
    checkAllocMod (mkMod postEpilogueRawVFn [sigLeafNonGc])
      (mkPMod postEpilogueRawNegPFn) x64AbiGc
      (mkSingleWit x64AbiGc postEpilogueRawVFn lyBasic) = false := by
  rfl

-- Exploit C3c: frameless function spilling to `raw0` across a call (corrupts caller's `rbp`-relative frame!):
private def framelessRawSpillVFn : VRegFn :=
  mkVFn "frameless_raw_spill" [(0, .val)] [.val] []
    [{ bid := 0, params := [],
       insts := [.call "leaf_helper" [] [] false],
       term := .ret [0] }]
    (framed := false)

private def framelessRawSpillNegPFn : PhysFn :=
  mkPFn "frameless_raw_spill" lyBasic
    [{ bid := 0,
       insts := [.pMov (.rawSlot 0) (.reg 7),
                 .pCall "leaf_helper" 0 0 false,
                 .pMov (.reg 0) (.rawSlot 0), .pSetMvMarker .zero],
       term := .pRet }]
    (framed := false)

theorem exploit_frameless_raw_slot_spill_neg :
    checkAllocMod (mkMod framelessRawSpillVFn [sigLeafNonGc])
      (mkPMod framelessRawSpillNegPFn) x64AbiGc
      (mkSingleWit x64AbiGc framelessRawSpillVFn lyBasic) = false := by
  rfl

end Alien.Tv.Alloc.Mutants

#print axioms Alien.Tv.Alloc.Mutants.am1_pos
#print axioms Alien.Tv.Alloc.Mutants.am1_neg
#print axioms Alien.Tv.Alloc.Mutants.am2_pos
#print axioms Alien.Tv.Alloc.Mutants.am2_neg
#print axioms Alien.Tv.Alloc.Mutants.am3a_pos
#print axioms Alien.Tv.Alloc.Mutants.am3a_neg
#print axioms Alien.Tv.Alloc.Mutants.am3b_pos
#print axioms Alien.Tv.Alloc.Mutants.am3b_neg
#print axioms Alien.Tv.Alloc.Mutants.am4_pos
#print axioms Alien.Tv.Alloc.Mutants.am4_neg
#print axioms Alien.Tv.Alloc.Mutants.am5_pos
#print axioms Alien.Tv.Alloc.Mutants.am5_neg
#print axioms Alien.Tv.Alloc.Mutants.am6a_pos
#print axioms Alien.Tv.Alloc.Mutants.am6a_neg
#print axioms Alien.Tv.Alloc.Mutants.am6b_pos
#print axioms Alien.Tv.Alloc.Mutants.am6b_neg
#print axioms Alien.Tv.Alloc.Mutants.am6b_forged_dom_neg
#print axioms Alien.Tv.Alloc.Mutants.am6c_pos
#print axioms Alien.Tv.Alloc.Mutants.am6c_neg
#print axioms Alien.Tv.Alloc.Mutants.am7a_pos
#print axioms Alien.Tv.Alloc.Mutants.am7a_neg
#print axioms Alien.Tv.Alloc.Mutants.am7b_pos
#print axioms Alien.Tv.Alloc.Mutants.am7b_neg
#print axioms Alien.Tv.Alloc.Mutants.am8a_pos
#print axioms Alien.Tv.Alloc.Mutants.am8a_neg
#print axioms Alien.Tv.Alloc.Mutants.am8b_pos
#print axioms Alien.Tv.Alloc.Mutants.am8b_neg
#print axioms Alien.Tv.Alloc.Mutants.am8c_pos
#print axioms Alien.Tv.Alloc.Mutants.am8c_neg
#print axioms Alien.Tv.Alloc.Mutants.am9_pos
#print axioms Alien.Tv.Alloc.Mutants.am9_neg
#print axioms Alien.Tv.Alloc.Mutants.am10_pos
#print axioms Alien.Tv.Alloc.Mutants.am10_neg
#print axioms Alien.Tv.Alloc.Mutants.am11_pos
#print axioms Alien.Tv.Alloc.Mutants.am11_neg
#print axioms Alien.Tv.Alloc.Mutants.am12_pos
#print axioms Alien.Tv.Alloc.Mutants.am12_neg
#print axioms Alien.Tv.Alloc.Mutants.am13_pos
#print axioms Alien.Tv.Alloc.Mutants.am13_neg
#print axioms Alien.Tv.Alloc.Mutants.am14_pos
#print axioms Alien.Tv.Alloc.Mutants.am14_neg
#print axioms Alien.Tv.Alloc.Mutants.am15a_pos
#print axioms Alien.Tv.Alloc.Mutants.am15a_neg
#print axioms Alien.Tv.Alloc.Mutants.am15b_pos
#print axioms Alien.Tv.Alloc.Mutants.am15b_neg
#print axioms Alien.Tv.Alloc.Mutants.am15c_pos
#print axioms Alien.Tv.Alloc.Mutants.am15c_neg
#print axioms Alien.Tv.Alloc.Mutants.am15d_pos
#print axioms Alien.Tv.Alloc.Mutants.am15d_neg
#print axioms Alien.Tv.Alloc.Mutants.am16a_pos
#print axioms Alien.Tv.Alloc.Mutants.am16a_neg
#print axioms Alien.Tv.Alloc.Mutants.am16b_pos
#print axioms Alien.Tv.Alloc.Mutants.am16b_neg
#print axioms Alien.Tv.Alloc.Mutants.am17a_pos
#print axioms Alien.Tv.Alloc.Mutants.am17a_neg
#print axioms Alien.Tv.Alloc.Mutants.am17b_pos
#print axioms Alien.Tv.Alloc.Mutants.am17b_neg
#print axioms Alien.Tv.Alloc.Mutants.am17c_pos
#print axioms Alien.Tv.Alloc.Mutants.am17c_neg
#print axioms Alien.Tv.Alloc.Mutants.am18_pos
#print axioms Alien.Tv.Alloc.Mutants.am18_neg
#print axioms Alien.Tv.Alloc.Mutants.am19_pos
#print axioms Alien.Tv.Alloc.Mutants.am19_neg
#print axioms Alien.Tv.Alloc.Mutants.am20a_pos
#print axioms Alien.Tv.Alloc.Mutants.am20a_neg
#print axioms Alien.Tv.Alloc.Mutants.am20b_pos
#print axioms Alien.Tv.Alloc.Mutants.am20b_neg
#print axioms Alien.Tv.Alloc.Mutants.am21_pos
#print axioms Alien.Tv.Alloc.Mutants.am21_neg
#print axioms Alien.Tv.Alloc.Mutants.am21b_pos
#print axioms Alien.Tv.Alloc.Mutants.am21b_neg
#print axioms Alien.Tv.Alloc.Mutants.am21b_forged_entryEqs_neg
#print axioms Alien.Tv.Alloc.Mutants.am22_pos
#print axioms Alien.Tv.Alloc.Mutants.am22_neg
#print axioms Alien.Tv.Alloc.Mutants.alloc_ret_advanced_hp_pos
#print axioms Alien.Tv.Alloc.Mutants.a64_spilled_alloc_pos
#print axioms Alien.Tv.Alloc.Mutants.noTc_rejected_neg
#print axioms Alien.Tv.Alloc.Mutants.wide135_m_slots_ge_128
#print axioms Alien.Tv.Alloc.Mutants.wide_slots_135_high_fanin_pos
#print axioms Alien.Tv.Alloc.Mutants.nhr_multiblock_pos
#print axioms Alien.Tv.Alloc.Mutants.exploit_nhr_bypass_no_init_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_nhr_bypass_no_init_forged_wit_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_nhr_clobber_after_restore_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_tailcall_abi_variant_mismatch_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_may_collect_lie_neg
#print axioms Alien.Tv.Alloc.Mutants.non_collecting_declared_helper_pos
#print axioms Alien.Tv.Alloc.Mutants.exploit_unframed_gc_hdr_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_post_epilogue_gc_safepoint_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_reprologue_stale_gc_slot_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_post_epilogue_raw_slot_reload_neg
#print axioms Alien.Tv.Alloc.Mutants.exploit_frameless_raw_slot_spill_neg
