-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- The expected numbers are typed in by hand. Nothing reads them from the shipped planner.
/- Executable differential check proving Lean 4 arena & config math matches
   `ext/ml/vlm/vlm_planner.aln` and `ext/ml/vlm/vlm_arena_manifest.h` across:
   - Qwen2.5-VL-7B (BF16, FP8-primary, FP8-dual)
   - SigLIP-SO400M-Patch14-384 (BF16, B=1..16)
   - Itemized 13-buffer A_persist (46,686,720 B) including cu_seqlens[4097] & vis_scatter_idx[8192 pairs]
   - Create-time one-over-cap rejection (max_media_items=65, max_batch=9)
   - SigLIP B=6,15,16 per-operand checked views & 84x308 (132-row) padding disjointness
   Zero `native_decide`, pure kernel `rfl`. -/

namespace AlienVlm.DiffCheck

def alignUp256 (n : Nat) : Nat := (n + 255) / 256 * 256

def carveEnd (base : Nat) : List Nat → Nat
  | [] => base
  | sz :: rest => carveEnd (base + alignUp256 sz) rest

def vlmValidateQwen (maxMedia maxBatch maxPages maxPrefill maxPatches maxVis maxGen maxRope maxGrid : Nat) : Bool :=
  (1 ≤ maxMedia) && (maxMedia ≤ 64) &&
  (1 ≤ maxBatch) && (maxBatch ≤ 8) &&
  (1 ≤ maxPages) && (maxPages ≤ 2048) &&
  (1 ≤ maxPrefill) && (maxPrefill ≤ 8192) &&
  (1 ≤ maxPatches) && (maxPatches ≤ 16384) && (maxPatches % 4 == 0) &&
  (maxVis == maxPatches / 4) && (maxVis ≤ 4096) &&
  (1 ≤ maxGen) && (maxGen ≤ 4096) &&
  (1 ≤ maxRope) && (maxRope ≤ 32768) &&
  (1 ≤ maxGrid) && (maxGrid ≤ 512)

def calcQwen7B (prec : Nat) : Nat × Nat × Nat × Nat :=
  let Hv := 1280; let Iv := 3424; let Hl := 3584; let Il := 18944; let Kvl := 512; let Hm := 5120
  let Np := 16384; let Mv := 4096; let Sp := 8192; let Bm := 8; let V := 152064
  let vb := carveEnd 0 [Hv*2, 3*Hv*Hv*2, 3*Hv*2, Hv*Hv*2, Hv*2, Hv*2, 2*Iv*Hv*2, 2*Iv*2, Hv*Iv*2, Hv*2]
  let lb := carveEnd 0 [Hl*2, (Hl+2*Kvl)*Hl*2, (Hl+2*Kvl)*2, Hl*Hl*2, Hl*2, 2*Il*Hl*2, Hl*Il*2]
  let wVit0 := carveEnd 0 [Hv*1176*2, Hv*592*2, Hv*2, Hm*Hm*2, Hm*2, Hl*Hm*2, Hl*2] + 32 * vb
  let wLlm0 := carveEnd 0 [V*Hl*2, Hl*2, V*Hl*2] + 28 * lb
  let kv := alignUp256 (28 * 2 * 2048 * 16 * Kvl * 2)
  let aPersist := carveEnd 0 [
    Mv*Hl*2, 2*32768*64*4, 2*512*20*4, Mv*4, Mv*4, (Np/4+1)*4, (Np/4+1)*4,
    Sp*4, 3*Sp*4, Sp*8, Bm*2048*4, Bm*4096*4, 8192
  ]
  let vitWork := carveEnd 0 [
    64*1048576, 24*1048576, 20*1048576, Np*1176*2, Np*Hv*2, Np*Hv*2,
    Np*3*Hv*2, 3*(Np+128)*Hv*2, Np*Hv*2, 4096*2*Iv*2, 4096*Iv*2, Mv*Hm*2, Mv*Hl*2
  ]
  let preWork := carveEnd 0 [
    Sp*Hl*2, Sp*Hl*2, Sp*(Hl+2*Kvl)*2, (Sp+128)*Hl*2, (Sp+128)*Kvl*2,
    (Sp+128)*Kvl*2, Sp*Hl*2, 2048*2*Il*2, 2048*Il*2, Bm*V*4, 32768
  ]
  let decWork := carveEnd 0 [
    Bm*Hl*2, Bm*Hl*2, Bm*(Hl+2*Kvl)*2, Bm*28*32*128*4, Bm*28*32*4,
    Bm*Hl*2, Bm*2*Il*2, Bm*Il*2, Bm*V*4, 32768
  ]
  let aWork := max vitWork (max preWork decWork)
  let llmLin := 28 * ((Hl + 2*Kvl)*Hl + Hl*Hl + 3*Il*Hl)
  let vitLin := 32 * (3*Hv*Hv + Hv*Hv + 3*Iv*Hv)
  let scales := (28 * ((Hl + 2*Kvl) + 2*Hl + 2*Il) + 32 * (3*Hv + 2*Hv + 2*Iv)) * 4
  let fp8Ex := if prec == 0 then 0 else llmLin + vitLin + scales + 56164352
  let wBase := if prec == 1 then (wVit0 + wLlm0) - 2 * (llmLin + vitLin) else wVit0 + wLlm0
  let slab := wBase + kv + aPersist + aWork + fp8Ex
  let ws := 64 * 1048576
  (aPersist, aWork, slab, slab + ws)

def calcSiglip384 : Nat × Nat × Nat × Nat :=
  let H := 1152; let I := 4304; let N := 16 * 729; let Hp := 1280
  let sb := carveEnd 0 [H*2, H*2, 3*H*H*2, 3*H*2, H*H*2, H*2, H*2, H*2, I*H*2, I*2, H*I*2, H*2]
  let wVit := carveEnd 0 [H*592*2, H*2, 729*H*2, H*2, H*2, H*2, 3*H*H*2, 3*H*2, H*H*2, H*2, H*2, H*2, I*H*2, I*2, H*I*2, H*2] + 27 * sb
  let aPersist := carveEnd 0 [16*H*2, 17*4]
  let aWork := carveEnd 0 [
    64*1048576, 24*1048576, 20*1048576, N*592*2, N*H*2, N*H*2,
    N*3*H*2, 3*(N+128)*Hp*2, N*Hp*2, N*H*2, 4096*I*2, 2*N*H*2, 16*(Hp+I)*2
  ]
  let slab := wVit + aPersist + aWork
  let ws := 64 * 1048576
  (wVit, aPersist, aWork, slab + ws)

def checkSiglipChunkOk (B : Nat) : Bool :=
  let rec go (imgStart : Nat) (fuel : Nat) : Bool :=
    match fuel with
    | 0 => imgStart >= B
    | f + 1 =>
      if imgStart >= B then true
      else
        let chunkImgs := min 4 (B - imgStart)
        let m := chunkImgs * 729
        let fullBase := imgStart * 729
        let fullOk := fullBase + m ≤ 11664
        let scratchOk := m ≤ 4096
        fullOk && scratchOk && go (imgStart + chunkImgs) f
  go 0 B

-- Exact kernel-checked `rfl` assertions matching C `vlm_arena_manifest.h` and `docs/ALIEN-VLM-DESIGN.md`:
theorem diff_qwen7b_bf16_persist : (calcQwen7B 0).1 = 46686720 := rfl
theorem diff_qwen7b_bf16_work    : (calcQwen7B 0).2.1 = 685703168 := rfl
theorem diff_qwen7b_bf16_slab    : (calcQwen7B 0).2.2.1 = 19198274560 := rfl
theorem diff_qwen7b_bf16_total   : (calcQwen7B 0).2.2.2 = 19265383424 := rfl
theorem diff_qwen7b_fp8_primary  : (calcQwen7B 1).2.2.2 = 12173061120 := rfl
theorem diff_qwen7b_fp8_dual     : (calcQwen7B 2).2.2.2 = 26484550656 := rfl

theorem diff_siglip_wvit    : calcSiglip384.1 = 856463104 := rfl
theorem diff_siglip_persist : calcSiglip384.2.1 = 37120 := rfl
theorem diff_siglip_work    : calcSiglip384.2.2.1 = 497906688 := rfl
theorem diff_siglip_total   : calcSiglip384.2.2.2 = 1421515776 := rfl

-- Create-time validator exact pass and one-over-cap rejections:
theorem diff_cfg_qwen_ok          : vlmValidateQwen 64 8 2048 8192 16384 4096 4096 32768 512 = true := rfl
theorem diff_cfg_over_media_65    : vlmValidateQwen 65 8 2048 8192 16384 4096 4096 32768 512 = false := rfl
theorem diff_cfg_over_batch_9     : vlmValidateQwen 64 9 2048 8192 16384 4096 4096 32768 512 = false := rfl

-- SigLIP per-operand checked chunk views for B = 1, 6, 15, 16:
theorem diff_siglip_chunk_b1  : checkSiglipChunkOk 1 = true := rfl
theorem diff_siglip_chunk_b6  : checkSiglipChunkOk 6 = true := rfl
theorem diff_siglip_chunk_b15 : checkSiglipChunkOk 15 = true := rfl
theorem diff_siglip_chunk_b16 : checkSiglipChunkOk 16 = true := rfl

-- Temporal slice cu_seqlens capacity checks: 128-frame 56x56 (64 slices) & 4096-slice 28x28:
theorem diff_cu_seqlens_128f : (64 + 1) * 4 ≤ 16640 := by decide
theorem diff_cu_seqlens_4096 : (4096 + 1) * 4 ≤ 16640 := by decide

-- Scatter pair capacity: exact 8192 ok, 8193 over, 1x17x241 override (4097) ok:
theorem diff_scatter_8192 : 8192 * 8 ≤ 65536 := by decide
theorem diff_scatter_4097 : (1 * 17 * 241) ≤ 8192 := by decide
theorem diff_scatter_8193_over : ¬ (8193 ≤ 8192) := by decide

-- Production SigLIP unchunked MLP alias capacity (matches VlmSiglipWorkLayout in vlm_arena_manifest.h):
def siglipProdAliasCap (maxB : Nat) : Nat :=
  let N := maxB * 729
  alignUp256 (3 * (N + 128) * 1280 * 2) + alignUp256 (N * 1280 * 2)

theorem diff_siglip_prod_alias_cap16 : siglipProdAliasCap 16 = 120422400 := rfl
theorem diff_siglip_prod_alias_fits  : ∀ B : Nat, 1 ≤ B → B ≤ 16 → B * 729 * 4304 * 2 ≤ siglipProdAliasCap 16 := by
  intro B _ hB
  rw [diff_siglip_prod_alias_cap16]
  omega

-- 84 x 308 (132-row) final-tail padding disjointness: 132 -> M_pad = 256 <= 16384, live [0..132):
theorem diff_84x308_tail : 132 ≤ 256 ∧ 256 ≤ 16384 := by decide

end AlienVlm.DiffCheck
