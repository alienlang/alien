-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/- The theorems pin the design model's expected slab sizes, not the shipped implementation.
   The separate train_core gate compares the model with the fresh typed extraction on these presets. -/
def alignUp64 (n : Nat) : Nat := (n + 63) / 64 * 64
def alignUp128 (n : Nat) : Nat := (n + 127) / 128 * 128
def alignUp256 (n : Nat) : Nat := (n + 255) / 256 * 256

def carveEnd (base : Nat) : List Nat → Nat
  | [] => base
  | sz :: rest => carveEnd (base + alignUp256 sz) rest

def lwMask1 : Nat → Nat
  | 0 => 4294311934 | 1 => 4293201853 | 2 => 4293201339 | 3 => 4294311927
  | 4 => 4293201327 | 5 => 4294311327 | 6 => 4175486985 | 7 => 4294311231
  | 8 => 4051700927 | 9 => 67371019   | 10 => 4294310335 | 11 => 4294309311
  | 12 => 4036029609 | 13 => 4040219881 | 14 => 4040211689 | 15 => 4040195305
  | 16 => 4293135551 | 18 => 4286647999 | 20 => 4185980073 | 21 => 4223732991
  | 22 => 4188138751 | 23 => 4285922815 | 24 => 4277472703 | 25 => 4255452351
  | 26 => 4219801279 | 27 => 4160031999 | 28 => 4025875967 | 29 => 3757440511
  | 30 => 3220569599 | 31 => 2146827775 | _ => 0

def lwMask0 : Nat → Nat
  | 0 => 140509802 | 1 => 328477    | 2 => 140574994 | 3 => 515
  | 4 => 262       | 5 => 4026535041 | 6 => 140566529 | 7 => 3360
  | 8 => 150       | 9 => 262155    | 10 => 2208     | 11 => 1184
  | 12 => 1105920  | 13 => 5296192  | 14 => 5288000  | 15 => 5271616
  | 16 => 262150   | 18 => 134283778 | 20 => 134279168 | 21 => 138412101
  | 22 => 136372293 | 27 => 7602245 | 28 => 3758096416 | 29 => 3489660960
  | 30 => 2952790048 | 31 => 1879048224 | _ => 0

def lwOrder : List Nat :=
  [16, 18, 5, 6, 13, 7, 20, 14, 15, 28, 29, 0, 1, 2, 8, 9, 21, 23, 27, 25, 24, 26, 10, 11, 12, 30, 31, 3, 4, 22]

def lwGet (idx : Nat) : List Nat → Nat
  | [] => 0
  | x :: xs => if idx = 0 then x else lwGet (idx - 1) xs

def lwScanPass (szs : List Nat) (mask sz : Nat) : List (Nat × Nat) → Nat → Bool → Nat × Bool
  | [], cur, chg => (cur, chg)
  | (p, po) :: rest, cur, chg =>
    let psz := lwGet p szs
    if psz > 0 && ((mask >>> p) &&& 1) != 0 && cur < po + psz && po < cur + sz then
      lwScanPass szs mask sz rest (po + psz) true
    else
      lwScanPass szs mask sz rest cur chg

def lwFindOff (placed : List (Nat × Nat)) (szs : List Nat) (mask sz cur : Nat) : Nat → Nat
  | 0 => cur
  | rem + 1 =>
    let (nxt, chg) := lwScanPass szs mask sz placed cur false
    if chg then lwFindOff placed szs mask sz nxt rem else nxt

def lwPackLoop (szs : List Nat) (ckpt : Nat) : List Nat → List (Nat × Nat) → Nat → Nat
  | [], _, tot => tot
  | bid :: rest, placed, tot =>
    let sz := lwGet bid szs
    if sz = 0 then
      lwPackLoop szs ckpt rest placed tot
    else
      let mask := if ckpt = 1 then lwMask1 bid else lwMask0 bid
      let cur := lwFindOff placed szs mask sz 0 30
      lwPackLoop szs ckpt rest ((bid, cur) :: placed) (max tot (cur + sz))

def calcSlabCore (mode L H I nh nkv Dh V tie B T r ckpt qk useFp8 : Nat) : Nat × Nat × Nat × Nat :=
  let M := B * T
  let q := nh * Dh
  let kv := nkv * Dh
  let qkv := q + 2 * kv
  let Vpad := alignUp128 V
  let emb := alignUp128 (V * H)
  let lm := if tie = 1 then 0 else alignUp128 (V * H)
  let l2d := alignUp128 (qkv * H) + alignUp128 (H * q) + alignUp128 (2 * I * H) + alignUp128 (H * I)
  let l1d := 2 * alignUp128 H + (if qk = 1 then 2 * alignUp128 Dh else 0)
  let body1d := L * l1d + alignUp128 H
  let ldb := body1d + emb + lm
  let baseAll := ldb + L * l2d
  let loraL :=
    if r > 0 then
      alignUp128 (3 * r * H) + alignUp128 (q * r) + 2 * alignUp128 (kv * r) +
      alignUp128 (r * q) + alignUp128 (H * r) +
      alignUp128 (2 * r * H) + 2 * alignUp128 (I * r) +
      alignUp128 (r * I) + alignUp128 (H * r)
    else 0
  let nBase := if mode = 0 then 0 else if useFp8 = 1 then ldb else baseAll
  let nTrain := if mode = 0 then baseAll else L * loraL
  let wBase := alignUp256 (nBase * 2)
  let wBf16 := alignUp256 (nTrain * 2)
  let wMaster := alignUp256 (nTrain * 2)
  let wFp32 := alignUp256 (nTrain * 4)
  let bMH2 := alignUp256 (M * H * 2)
  let ckptQk :=
    if qk = 1 then
      alignUp256 (M * q * 2) + alignUp256 (M * kv * 2) + alignUp256 (M * nh * 4) + alignUp256 (M * nkv * 4)
    else 0
  let ckptLora :=
    if r > 0 then
      alignUp256 (M * 3 * r * 2) + 2 * alignUp256 (M * r * 2) + alignUp256 (M * 2 * r * 2)
    else 0
  let clB :=
    if ckpt = 1 then bMH2
    else 2 * bMH2 + 2 * alignUp256 (M * 4) + alignUp256 (M * qkv * 2) +
         alignUp256 (M * q * 2) + 2 * alignUp256 (M * nh * 4) +
         alignUp256 (M * 2 * I * 2) + ckptQk + ckptLora
  let ckptB := L * clB
  let zpad := if mode = 0 then (H * I) % 128 = 0 else (H * r) % 128 = 0 && (I * r) % 128 = 0
  let ldbB := if mode = 0 then ldb * 4 else 0
  let glB := if mode = 0 then l2d * 4 else loraL * 4
  let shGc :=
    if zpad then
      alignUp256 (max (max wFp32 ckptB) (max (ldbB + glB + ckptB) (ldbB + L * glB + clB)))
    else wFp32 + ckptB
  let ropeOne := alignUp256 (T * (Dh / 2) * 4)
  let persistB :=
    3 * bMH2 + alignUp256 (M * 4) + (if mode = 2 then alignUp256 (M * 4) else 0) +
    alignUp256 (M * 16) + 256 + 2 * ropeOne + 512 + 4096
  let inPre := alignUp64 (M * 8 + (if mode = 2 then M * 8 else 0) + (3 * M + 2) * 4)
  let inSlot := alignUp256 (inPre + 256)
  let outSlot := 256
  let nfw := ckpt = 1 || mode = 2
  let bM4 := alignUp256 (M * 4)
  let bQkv2 := alignUp256 (M * qkv * 2)
  let bQ2 := alignUp256 (M * q * 2)
  let bKv2 := alignUp256 (M * kv * 2)
  let bMnh4 := alignUp256 (M * nh * 4)
  let bMnkv4 := alignUp256 (M * nkv * 4)
  let bQ4 := alignUp256 (M * q * 4)
  let bKv4 := alignUp256 (M * kv * 4)
  let b2I2 := alignUp256 (M * 2 * I * 2)
  let bI2 := alignUp256 (M * I * 2)
  let rmsW := max H Dh
  let bRms := alignUp256 (108 * rmsW * 4)
  let u3r := if r > 0 then alignUp256 (M * 3 * r * 2) else 0
  let u2r := if r > 0 then alignUp256 (M * 2 * r * 2) else 0
  let u1r := if r > 0 then alignUp256 (M * r * 2) else 0
  let szs : List Nat :=
    [bMH2, if nfw then bMH2 else 0, bMH2, if nfw then bM4 else 0, if nfw then bM4 else 0,
     if nfw then bQkv2 else 0, bQkv2, if nfw then bQ2 else 0, bMH2, bMH2,
     if nfw then bMnh4 else 0, if nfw then bMnh4 else 0, bMnh4, bQ4, bKv4, bKv4,
     if nfw then b2I2 else 0, 0, bI2, 0, bQ2, bMH2, bRms,
     if ckpt = 1 then u3r else 0, if ckpt = 1 then u1r else 0,
     if ckpt = 1 then u2r else 0, if ckpt = 1 then u1r else 0, u3r,
     if nfw && qk = 1 then bQ2 else 0, if nfw && qk = 1 then bKv2 else 0,
     if nfw && qk = 1 then bMnh4 else 0, if nfw && qk = 1 then bMnkv4 else 0]
  let layerW := lwPackLoop szs ckpt lwOrder [] 0
  let cEff := if mode = 2 then min M 512 else min M 1024
  let headBufs : List Nat :=
    if mode = 2 then [cEff * Vpad * 4, cEff * Vpad * 2] else [cEff * Vpad * 2]
  let headW := carveEnd 0 headBufs
  let maxProj := max (max (qkv * H) (H * q)) (max (2 * I * H) (H * I))
  let projStg := if mode != 0 && useFp8 = 1 then alignUp256 (maxProj * 2) else 0
  let workB := max (max layerW headW) projStg
  let topRegions : List Nat :=
    [wBase, wBf16, wMaster, wFp32, wFp32, shGc, persistB, inSlot, inSlot, outSlot, outSlot, workB]
  let slab := carveEnd 0 topRegions
  (slab, slab + 33554432, layerW, headW)

def calcSlab (mode L H I nh nkv Dh V tie B T r ckpt qk : Nat) : Nat × Nat × Nat × Nat :=
  calcSlabCore mode L H I nh nkv Dh V tie B T r ckpt qk 0

def calcSlabFp8Tail (mode L H I nh nkv Dh B T : Nat) : Nat × Nat × Nat × Nat :=
  let M := B * T
  let q := nh * Dh
  let kv := nkv * Dh
  let qkv := q + 2 * kv
  let fp8Layer := alignUp256 (qkv * H) + alignUp256 (H * q) + alignUp256 (2 * I * H) + alignUp256 (H * I)
  let wFp8 := if mode = 0 then fp8Layer else L * fp8Layer
  let scB := alignUp256 ((8 * L + 64) * 4)
  let maxD := max H (max qkv (2 * I))
  let actBuf := alignUp256 (M * maxD)
  let nBufs := if mode = 0 then 2 else 1
  let fp8Work := nBufs * actBuf
  (wFp8, wFp8, scB, fp8Work)

def calcSlabFp8 (mode L H I nh nkv Dh V tie B T r ckpt qk useFp8 : Nat) : Nat :=
  let base := (calcSlabCore mode L H I nh nkv Dh V tie B T r ckpt qk useFp8).1
  if useFp8 = 0 then base
  else
    let t := calcSlabFp8Tail mode L H I nh nkv Dh B T
    carveEnd base [t.1, t.2.1, t.2.2.1, t.2.2.2]

-- Exact byte totals in the design model:
theorem diff_w1_none : (calcSlab 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0).1 = 23233829120 := rfl
theorem diff_w1_full : (calcSlab 0 16 2048 8192 32 8 64 128256 1 4 2048 0 1 0).1 = 20497635584 := rfl
theorem diff_w2_full : (calcSlab 0 28 3072 8192 24 8 128 128256 1 2 2048 0 1 0).1 = 51850713344 := rfl
theorem diff_w3_lora : (calcSlab 1 32 4096 14336 32 8 128 128256 0 4 2048 16 1 0).1 = 19997964544 := rfl
theorem diff_w4_grpo : calcSlab 2 32 4096 14336 32 8 128 128256 0 32 512 16 1 0 =
    (23425333504, 23458887936, 2157051904, 394002432) := rfl
-- Hopper FP8 (useFp8 = 1) exact kernel-checked slab totals AND per-region 4-tuple FP8 tails:
theorem diff_w1_none_fp8 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0 1 = 23623900160 := rfl
theorem diff_w1_none_fp8_tail :
    calcSlabFp8Tail 0 16 2048 8192 32 8 64 4 2048 = (60817408, 60817408, 768, 268435456) := rfl
theorem diff_w1_full_fp8 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 1 0 1 = 20887706624 := rfl
theorem diff_w2_full_fp8 : calcSlabFp8 0 28 3072 8192 24 8 128 128256 1 2 2048 0 1 0 1 = 52186258944 := rfl
theorem diff_w2_full_fp8_tail :
    calcSlabFp8Tail 0 28 3072 8192 24 8 128 2 2048 = (100663296, 100663296, 1280, 134217728) := rfl
theorem diff_w3_lora_fp8 : calcSlabFp8 1 32 4096 14336 32 8 128 128256 0 4 2048 16 1 0 1 = 20232846848 := rfl
theorem diff_w3_lora_fp8_tail : calcSlabFp8Tail 1 32 4096 14336 32 8 128 4 2048 = (6979321856, 6979321856, 1280, 234881024) := rfl
theorem diff_w4_grpo_fp8 : calcSlabFp8 2 32 4096 14336 32 8 128 128256 0 32 512 16 1 0 1 = 23895096832 := rfl
theorem diff_w4_grpo_fp8_tail : calcSlabFp8Tail 2 32 4096 14336 32 8 128 32 512 = (6979321856, 6979321856, 1280, 469762048) := rfl
theorem diff_w1_fp8_off_eq_bf16 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0 0 = 23233829120 := rfl
-- Boundary shapes: Qwen3-4B (q_dim != H, QK-Norm), LoRA + QK-Norm + ckpt=none + odd T=3, and H=64 < Dh=128
theorem diff_qwen3_4b_aligned : (calcSlab 1 36 2560 9728 32 8 128 151936 1 2 1024 16 1 1).1 % 256 = 0 := rfl
theorem diff_edge_lora_qk_none_t3 : (calcSlab 1 1 128 256 2 2 64 256 0 1 3 8 0 1).1 % 256 = 0 := rfl
theorem diff_edge_h64_dh128 : (calcSlab 0 1 64 128 1 1 128 128 0 1 1 0 0 1).1 % 256 = 0 := rfl
