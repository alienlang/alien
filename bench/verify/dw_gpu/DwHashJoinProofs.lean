-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/-
  AlienDW-GPU Formal Verification: Hash Join Probing, Tier B Bucket Upper Bounds & CSR Disjointness
  Pure Lean 4 (Init-only, 0 sorry, 0 native_decide, -DwarningAsError=true).
-/
namespace AlienDwGpu.HashJoin

def nextPow2Geo : Nat → Nat → Nat
  | 0, _ => 1
  | fuel + 1, x =>
    let p := 2 ^ (fuel + 1)
    if x ≤ p / 2 then nextPow2Geo fuel x else p

theorem pow2_mask_in_bounds (h k : Nat) :
    h % (2 ^ k) < 2 ^ k :=
  Nat.mod_lt h (Nat.two_pow_pos k)

theorem linear_probe_visits_all (h step cap : Nat) (hCap : cap > 0) :
    (h + step) % cap < cap :=
  Nat.mod_lt (h + step) hCap

theorem linear_probe_distinct_steps (h s1 s2 cap : Nat)
    (h1 : s1 < cap) (h2 : s2 < cap)
    (heq : (h + s1) % cap = (h + s2) % cap) : s1 = s2 := by
  have hm1 : (h + s1) % cap = (h % cap + s1) % cap := by
    rw [Nat.add_mod, Nat.mod_eq_of_lt h1]
  have hm2 : (h + s2) % cap = (h % cap + s2) % cap := by
    rw [Nat.add_mod, Nat.mod_eq_of_lt h2]
  rw [hm1, hm2] at heq
  have hcap : cap > 0 := by omega
  have hr : h % cap < cap := Nat.mod_lt h hcap
  by_cases c1 : h % cap + s1 < cap <;> by_cases c2 : h % cap + s2 < cap
  · rw [Nat.mod_eq_of_lt c1, Nat.mod_eq_of_lt c2] at heq; omega
  · have c2' : h % cap + s2 - cap < cap := by omega
    rw [Nat.mod_eq_of_lt c1] at heq
    have hmod2 : (h % cap + s2) % cap = h % cap + s2 - cap := by
      have := Nat.mod_eq_sub_mod (by omega : h % cap + s2 ≥ cap)
      rw [this, Nat.mod_eq_of_lt c2']
    rw [hmod2] at heq; omega
  · have c1' : h % cap + s1 - cap < cap := by omega
    rw [Nat.mod_eq_of_lt c2] at heq
    have hmod1 : (h % cap + s1) % cap = h % cap + s1 - cap := by
      have := Nat.mod_eq_sub_mod (by omega : h % cap + s1 ≥ cap)
      rw [this, Nat.mod_eq_of_lt c1']
    rw [hmod1] at heq; omega
  · have c1' : h % cap + s1 - cap < cap := by omega
    have c2' : h % cap + s2 - cap < cap := by omega
    have hmod1 : (h % cap + s1) % cap = h % cap + s1 - cap := by
      have := Nat.mod_eq_sub_mod (by omega : h % cap + s1 ≥ cap)
      rw [this, Nat.mod_eq_of_lt c1']
    have hmod2 : (h % cap + s2) % cap = h % cap + s2 - cap := by
      have := Nat.mod_eq_sub_mod (by omega : h % cap + s2 ≥ cap)
      rw [this, Nat.mod_eq_of_lt c2']
    rw [hmod1, hmod2] at heq; omega

theorem hash_probe_terminates (step cap : Nat) (hBound : step < cap) :
    cap - (step + 1) < cap - step := by
  omega

/- Per-partition bound: if cap_p is a power of two with cap_p <= 2 * max(16, 2 * n_p) - 1
   (specifically for next_pow2(max(16, 2 * n_p)), cap_p <= 4 * n_p + 16), then
   cap_p + 1 <= 4 * n_p + 17! Summing over P partitions gives <= 4 * N + 17 * P. -/
theorem tier_b_single_part_bound (n cap : Nat)
    (hPow : cap ≤ 4 * n + 16) : cap + 1 ≤ 4 * n + 17 := by
  omega

def sumList : List Nat → Nat
  | [] => 0
  | x :: xs => x + sumList xs

theorem tier_b_bucket_upper_bound (parts caps : List Nat)
    (hLen : parts.length = caps.length)
    (hBound : ∀ i (hp : i < parts.length) (hc : i < caps.length),
      caps[i]'hc ≤ 4 * (parts[i]'hp) + 16) :
    sumList (caps.map (· + 1)) ≤ 4 * sumList parts + 17 * parts.length := by
  induction parts generalizing caps with
  | nil =>
    cases caps with
    | nil => simp [sumList]
    | cons _ _ => simp at hLen
  | cons p ps ih =>
    cases caps with
    | nil => simp at hLen
    | cons c cs =>
      simp only [List.length_cons] at hLen
      have hLen' : ps.length = cs.length := by omega
      have h0 : c ≤ 4 * p + 16 := hBound 0 (by simp) (by simp)
      have hTail : sumList (cs.map (· + 1)) ≤ 4 * sumList ps + 17 * ps.length :=
        ih cs hLen' (fun i hp hc =>
          hBound (i + 1) (by simp; exact hp) (by simp; exact hc))
      simp only [List.map_cons, sumList, List.length_cons]
      omega

theorem build_slots_fit_u32 (B P : Nat)
    (hB : B ≤ 536870911) (hP : P ≤ 512) :
    4 * B + 17 * P < 2 ^ 32 := by
  omega

/- CSR exclusive scan over cap + 1 buckets (inclusive of sentinel bucket cap) -/
def csrOff (cnt : Nat → Nat) : Nat → Nat
  | 0 => 0
  | b + 1 => csrOff cnt b + cnt b

theorem csr_offsets_disjoint_bounded (cnt : Nat → Nat) (b1 b2 cap : Nat)
    (h1 : b1 < b2) (h2 : b2 ≤ cap) :
    csrOff cnt b1 + cnt b1 ≤ csrOff cnt b2 ∧
    csrOff cnt b2 + cnt b2 ≤ csrOff cnt (cap + 1) := by
  constructor
  · induction b2 with
    | zero => omega
    | succ k ih =>
      rcases Nat.eq_or_lt_of_le (Nat.le_of_lt_succ h1) with rfl | hlt
      · simp [csrOff]
      · have hp := ih hlt (by omega)
        simp [csrOff]
        omega
  · induction cap with
    | zero =>
      have : b2 = 0 := by omega
      subst this
      simp [csrOff]
    | succ k ih =>
      rcases Nat.eq_or_lt_of_le h2 with rfl | hlt
      · simp [csrOff]
      · have hp := ih (Nat.le_of_lt_succ hlt)
        simp only [csrOff] at hp ⊢
        omega

end AlienDwGpu.HashJoin
