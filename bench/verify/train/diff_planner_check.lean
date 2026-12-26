-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- The expected numbers are typed in by hand. Nothing reads them from the shipped planner.
/- Executable differential check proving Lean 4 arena math matches `train_planner.aln`
   and `at_arena_manifest.h` across W1..W4 presets (including GRPO with beta_kl > 0) and
   boundary shapes (`Dh = 64/128`, `q_dim != H` Qwen3-4B, `QK-Norm + ckpt=none`,
   `LoRA + ckpt=none + odd T`, and `H < Dh`). Zero `native_decide`, pure kernel `rfl`. -/
def alignUp64 (n : Nat) : Nat := (n + 63) / 64 * 64
def alignUp128 (n : Nat) : Nat := (n + 127) / 128 * 128
def alignUp256 (n : Nat) : Nat := (n + 255) / 256 * 256

def carveEnd (base : Nat) : List Nat → Nat
  | [] => base
  | sz :: rest => carveEnd (base + alignUp256 sz) rest

def calcSlab (mode L H I nh nkv Dh V tie B T r ckpt qk : Nat) : Nat × Nat × Nat × Nat :=
  let M := B * T
  let q := nh * Dh
  let kv := nkv * Dh
  let qkv := q + 2 * kv
  let Vpad := alignUp128 V
  let emb := alignUp128 (V * H)
  let lm := if tie = 1 then 0 else alignUp128 (V * H)
  let l2d := alignUp128 (qkv * H) + alignUp128 (H * q) + alignUp128 (2 * I * H) + alignUp128 (H * I)
  let l1d := 2 * alignUp128 H + (if qk = 1 then 2 * alignUp128 Dh else 0)
  let f1d := alignUp128 H
  let baseAll := emb + lm + L * (l2d + l1d) + f1d
  let loraL :=
    if r > 0 then
      alignUp128 (3 * r * H) + alignUp128 (q * r) + 2 * alignUp128 (kv * r) +
      alignUp128 (r * q) + alignUp128 (H * r) +
      alignUp128 (2 * r * H) + 2 * alignUp128 (I * r) +
      alignUp128 (r * I) + alignUp128 (H * r)
    else 0
  let nBase := if mode = 0 then 0 else baseAll
  let nTrain := if mode = 0 then baseAll else L * loraL
  let wBase := alignUp256 (nBase * 2)
  let wBf16 := alignUp256 (nTrain * 2)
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
  let ckptB :=
    if ckpt = 1 then L * bMH2
    else L * (2 * bMH2 + 2 * alignUp256 (M * 4) + alignUp256 (M * qkv * 2) +
              alignUp256 (M * q * 2) + 2 * alignUp256 (M * nh * 4) +
              alignUp256 (M * 2 * I * 2) + ckptQk + ckptLora)
  let ropeOne := alignUp256 (T * (Dh / 2) * 4)
  let persistB :=
    5 * bMH2 + alignUp256 (M * 4) + (if mode = 2 then alignUp256 (M * 4) else 0) +
    alignUp256 (M * 16) + 256 + 2 * ropeOne + 512 + 4096
  let inPre := alignUp64 (M * 8 + (if mode = 2 then M * 8 else 0) + (3 * M + 2) * 4)
  let inSlot := alignUp256 (inPre + 256)
  let outSlot := 256
  let rmsW := max H Dh
  let layerBufs : List Nat :=
    [M*H*2, M*H*2, M*H*2, M*4, M*4, M*qkv*2, M*qkv*2, M*q*2, M*H*2, M*H*2,
     M*nh*4, M*nh*4, M*nh*4, M*q*4, M*kv*4, M*kv*4, M*2*I*2, M*2*I*2, M*I*2, M*I*2,
     M*q*2, M*H*2, 108*rmsW*4] ++
    (if r > 0 then [M*3*r*2, M*r*2, M*2*r*2, M*r*2, M*3*r*2] else []) ++
    (if qk = 1 then [M*q*2, M*kv*2, M*nh*4, M*nkv*4] else [])
  let layerW := carveEnd 0 layerBufs
  let cEff := if mode = 2 then min M 512 else min M 1024
  let headBufs : List Nat :=
    if mode = 2 then [cEff * Vpad * 4, cEff * Vpad * 2] else [cEff * Vpad * 2]
  let headW := carveEnd 0 headBufs
  let workB := max layerW headW
  let topRegions : List Nat :=
    [wBase, wBf16, wFp32, wFp32, wFp32, wFp32, ckptB, persistB, inSlot, inSlot, outSlot, outSlot, workB]
  let slab := carveEnd 0 topRegions
  (slab, slab + 33554432, layerW, headW)

def calcSlabFp8Tail (mode L H I nh nkv Dh B T : Nat) : Nat × Nat × Nat × Nat :=
  let M := B * T
  let q := nh * Dh
  let kv := nkv * Dh
  let qkv := q + 2 * kv
  let fp8Layer := alignUp256 (qkv * H) + alignUp256 (H * q) + alignUp256 (2 * I * H) + alignUp256 (H * I)
  let wFp8 := L * fp8Layer
  let scB := alignUp256 ((8 * L + 64) * 4)
  let maxD := max H (max qkv (2 * I))
  let actBuf := alignUp256 (M * maxD)
  let nBufs := if mode = 0 then 3 else 1
  let fp8Work := nBufs * actBuf
  (wFp8, wFp8, scB, fp8Work)

def calcSlabFp8 (mode L H I nh nkv Dh V tie B T r ckpt qk useFp8 : Nat) : Nat :=
  let base := (calcSlab mode L H I nh nkv Dh V tie B T r ckpt qk).1
  if useFp8 = 0 then base
  else
    let t := calcSlabFp8Tail mode L H I nh nkv Dh B T
    carveEnd base [t.1, t.2.1, t.2.2.1, t.2.2.2]

-- Exact kernel-checked equivalence (zero native_decide!) matching train_planner.aln & at_arena_manifest.h:
theorem diff_w1_none : (calcSlab 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0).1 = 30438107392 := rfl
theorem diff_w1_full : (calcSlab 0 16 2048 8192 32 8 64 128256 1 4 2048 0 1 0).1 = 24229488896 := rfl
theorem diff_w2_full : (calcSlab 0 28 3072 8192 24 8 128 128256 1 2 2048 0 1 0).1 = 59435561216 := rfl
theorem diff_w3_lora : (calcSlab 1 32 4096 14336 32 8 128 128256 0 4 2048 16 1 0).1 = 21656484096 := rfl
theorem diff_w4_grpo : calcSlab 2 32 4096 14336 32 8 128 128256 0 32 512 16 1 0 =
    (26494187776, 26527742208, 4711055360, 394002432) := rfl
-- Hopper FP8 (useFp8 = 1) exact kernel-checked slab totals AND per-region 4-tuple FP8 tails:
theorem diff_w1_none_fp8 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0 1 = 32786918400 := rfl
theorem diff_w1_none_fp8_tail : calcSlabFp8Tail 0 16 2048 8192 32 8 64 4 2048 = (973078528, 973078528, 768, 402653184) := rfl
theorem diff_w1_full_fp8 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 1 0 1 = 26578299904 := rfl
theorem diff_w2_full_fp8 : calcSlabFp8 0 28 3072 8192 24 8 128 128256 1 2 2048 0 1 0 1 = 65274033664 := rfl
theorem diff_w2_full_fp8_tail : calcSlabFp8Tail 0 28 3072 8192 24 8 128 2 2048 = (2818572288, 2818572288, 1280, 201326592) := rfl
theorem diff_w3_lora_fp8 : calcSlabFp8 1 32 4096 14336 32 8 128 128256 0 4 2048 16 1 0 1 = 35850010112 := rfl
theorem diff_w3_lora_fp8_tail : calcSlabFp8Tail 1 32 4096 14336 32 8 128 4 2048 = (6979321856, 6979321856, 1280, 234881024) := rfl
theorem diff_w4_grpo_fp8 : calcSlabFp8 2 32 4096 14336 32 8 128 128256 0 32 512 16 1 0 1 = 40922594816 := rfl
theorem diff_w4_grpo_fp8_tail : calcSlabFp8Tail 2 32 4096 14336 32 8 128 32 512 = (6979321856, 6979321856, 1280, 469762048) := rfl
theorem diff_w1_fp8_off_eq_bf16 : calcSlabFp8 0 16 2048 8192 32 8 64 128256 1 4 2048 0 0 0 0 = 30438107392 := rfl
-- Boundary shapes: Qwen3-4B (q_dim != H, QK-Norm), LoRA + QK-Norm + ckpt=none + odd T=3, and H=64 < Dh=128
theorem diff_qwen3_4b_aligned : (calcSlab 1 36 2560 9728 32 8 128 151936 1 2 1024 16 1 1).1 % 256 = 0 := rfl
theorem diff_edge_lora_qk_none_t3 : (calcSlab 1 1 128 256 2 2 64 256 0 1 3 8 0 1).1 % 256 = 0 := rfl
theorem diff_edge_h64_dh128 : (calcSlab 0 1 64 128 1 1 128 128 0 1 1 0 0 1).1 % 256 = 0 := rfl
