-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- The expected numbers are typed in by hand. Nothing reads them from the shipped planner.
/-
  AlienDW-GPU Pure-Kernel Planner Preset Checks (rfl, 0 sorry, 0 native_decide).
  Matched byte-for-byte against C `dw_compute_plan_inline` and Pure-Alien `dw_gpu_planner.aln`.
-/
import DwArenaProofs

open AlienDwGpu.Arena

def presetRelOnly : DwCfg :=
  { maxColSlots := 16, maxRowsPerSlot := 1048576, maxColElemBytes := 8
    maxHashTables := 6, maxHashPartitions := 256, maxHashKeyBytes := 8
    maxGroups := 100000, maxVecN := 0, maxVecD := 0, vecDtype := 0
    maxQueries := 0, maxK := 0, maxR := 0, maxNlist := 0, maxMSub := 0
    maxGraphDeg := 0, maxUpperLevels := 0, maxUpperNodes := 0, maxUpperEdges := 0
    maxGraphVisitedCap := 0, maxItopk := 0, maxSearchWidth := 0
    rerankFp32Enabled := 0, ivfpqBuildEnabled := 0
    maxBuildRows := [65536, 65536, 65536, 65536, 65536, 0] }

def presetHybridVec : DwCfg :=
  { maxColSlots := 8, maxRowsPerSlot := 65536, maxColElemBytes := 8
    maxHashTables := 2, maxHashPartitions := 64, maxHashKeyBytes := 4
    maxGroups := 16384, maxVecN := 100000, maxVecD := 128, vecDtype := 5
    maxQueries := 64, maxK := 10, maxR := 128, maxNlist := 256, maxMSub := 16
    maxGraphDeg := 32, maxUpperLevels := 4, maxUpperNodes := 4096, maxUpperEdges := 16384
    maxGraphVisitedCap := 2048, maxItopk := 64, maxSearchWidth := 4
    rerankFp32Enabled := 1, ivfpqBuildEnabled := 1
    maxBuildRows := [16384, 16384, 0, 0, 0, 0] }

def planRelOnly : DwPlan := computePlan presetRelOnly
def planHybridVec : DwPlan := computePlan presetHybridVec

theorem relOnly_r2_zero : planRelOnly.szR2 = 0 := rfl
theorem relOnly_r3_ctrl : planRelOnly.szR3 = 2048 := rfl
theorem relOnly_aligned_total : planRelOnly.totalSlabBytes % 256 = 0 := rfl
theorem relOnly_exact_total : planRelOnly.totalSlabBytes = 278654976 := by decide
theorem hybridVec_aligned_total : planHybridVec.totalSlabBytes % 256 = 0 := by decide
theorem hybridVec_r2_pos : planHybridVec.szR2 > 0 := by decide
theorem hybridVec_exact_r2 : planHybridVec.szR2 = 119410432 := by decide
theorem hybridVec_exact_vec_work : planHybridVec.szVecWork = 135398400 := by decide
theorem hybridVec_exact_total : planHybridVec.totalSlabBytes = 260806912 := by decide
theorem hybridVec_r4_covers_vec : planHybridVec.szVecWork ≤ planHybridVec.szR4 := by decide
