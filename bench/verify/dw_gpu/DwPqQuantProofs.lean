-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/-
  AlienDW-GPU Formal Verification: PQ Subspaces, IVF Padding, Integer Cauchy-Schwarz,
  5-Rank Total Comparator, & Deduplicated Top-K Merge
  Pure Lean 4 (Init-only, 0 sorry, 0 native_decide, -DwarningAsError=true).
-/
namespace AlienDwGpu.PqQuant

def alignUp32 (x : Nat) : Nat := ((x + 31) / 32) * 32

theorem pq_subspace_partition (D Msub : Nat) (_hM : Msub > 0) (hDiv : D % Msub = 0) :
    Msub * (D / Msub) = D := by
  have h := Nat.div_add_mod D Msub
  rw [hDiv, Nat.add_zero] at h
  exact h

theorem pq_lut_index_in_bounds (m code Msub : Nat) (hm : m < Msub) (hc : code < 256) :
    m * 256 + code < Msub * 256 := by
  have h1 : (m + 1) * 256 ≤ Msub * 256 := Nat.mul_le_mul_right 256 hm
  rw [Nat.add_mul, Nat.one_mul] at h1
  omega

theorem pq_ivf_single_pad (L : Nat) : alignUp32 L ≤ L + 31 := by
  unfold alignUp32
  omega

def sumList : List Nat → Nat
  | [] => 0
  | x :: xs => x + sumList xs

theorem pq_ivf_pad_bound (lens : List Nat) :
    sumList (lens.map alignUp32) ≤ sumList lens + 31 * lens.length := by
  induction lens with
  | nil => simp [sumList]
  | cons l ls ih =>
    have h0 : alignUp32 l ≤ l + 31 := pq_ivf_single_pad l
    simp only [List.map_cons, sumList, List.length_cons]
    omega

/- Exact ADC L2 additivity over concatenated subspaces -/
def sqDistInt : List Int → List Int → Int
  | [], [] => 0
  | a :: as, b :: bs => (a - b) * (a - b) + sqDistInt as bs
  | _, _ => 0

theorem pq_adc_l2_additive (q1 q2 x1 x2 : List Int) (hLen : q1.length = x1.length) :
    sqDistInt (q1 ++ q2) (x1 ++ x2) = sqDistInt q1 x1 + sqDistInt q2 x2 := by
  induction q1 generalizing x1 with
  | nil =>
    cases x1 with
    | nil => simp [sqDistInt]
    | cons _ _ => simp at hLen
  | cons a as ih =>
    cases x1 with
    | nil => simp at hLen
    | cons b bs =>
      simp only [List.length_cons] at hLen
      have hSub := ih bs (by omega)
      simp only [List.cons_append, sqDistInt, hSub]
      omega

/- Exact square-root-free integer Cauchy-Schwarz bound for quantization error:
   Let u_i = q_i - x_i, v_i = x_i - xhat_i, so q_i - xhat_i = u_i + v_i.
   Then (sum (u_i+v_i)^2 - sum u_i^2 - sum v_i^2)^2 = (2 * sum u_i v_i)^2 <= 4 * (sum u_i^2) * (sum v_i^2)! -/
def dotInt : List Int → List Int → Int
  | [], [] => 0
  | a :: as, b :: bs => a * b + dotInt as bs
  | _, _ => 0

def normSqInt : List Int → Int
  | [] => 0
  | a :: as => a * a + normSqInt as

theorem int_sq_nonneg (x : Int) : 0 ≤ x * x := by
  cases x with
  | ofNat n => exact Int.natCast_nonneg (n * n)
  | negSucc n =>
    have h : Int.negSucc n * Int.negSucc n = Int.ofNat ((n + 1) * (n + 1)) := by
      simp [Int.negSucc_mul_negSucc]
    rw [h]
    exact Int.natCast_nonneg _

theorem normSqInt_nonneg (u : List Int) : 0 ≤ normSqInt u := by
  induction u with
  | nil => simp [normSqInt]
  | cons a as ih =>
    simp only [normSqInt]
    have hsq : 0 ≤ a * a := int_sq_nonneg a
    omega

theorem cross_sq_nonneg (a b : Int) (as bs : List Int) (hLen : as.length = bs.length) :
    0 ≤ normSqInt as * (b * b) + normSqInt bs * (a * a) - 2 * ((a * b) * dotInt as bs) := by
  induction as generalizing bs with
  | nil =>
    cases bs with
    | nil => simp [normSqInt, dotInt]
    | cons _ _ => simp at hLen
  | cons x xs ih =>
    cases bs with
    | nil => simp at hLen
    | cons y ys =>
      simp only [List.length_cons] at hLen
      have h2 := ih ys (by omega)
      have hsq : 0 ≤ (b * x - a * y) * (b * x - a * y) := int_sq_nonneg _
      have hId : (b * x - a * y) * (b * x - a * y) =
                 x * x * (b * b) + y * y * (a * a) - 2 * ((a * b) * (x * y)) := by
        have t1 : (b * x - a * y) * (b * x - a * y) =
                  (b * x) * (b * x) - (b * x) * (a * y) - (a * y) * (b * x) + (a * y) * (a * y) := by
          rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]; omega
        have t2 : (b * x) * (b * x) = x * x * (b * b) := by
          rw [Int.mul_comm b x, Int.mul_assoc, ← Int.mul_assoc b x b, Int.mul_comm b x,
              Int.mul_assoc, Int.mul_assoc]
        have t3 : (a * y) * (a * y) = y * y * (a * a) := by
          rw [Int.mul_comm a y, Int.mul_assoc, ← Int.mul_assoc a y a, Int.mul_comm a y,
              Int.mul_assoc, Int.mul_assoc]
        have t4 : (b * x) * (a * y) = (a * b) * (x * y) := by
          rw [Int.mul_assoc, ← Int.mul_assoc x a y, Int.mul_comm x a,
              Int.mul_assoc a x y, ← Int.mul_assoc b a, Int.mul_comm b a, Int.mul_assoc]
        have t5 : (a * y) * (b * x) = (a * b) * (x * y) := by
          rw [Int.mul_comm (a * y) (b * x), t4]
        rw [t1, t2, t3, t4, t5]; omega
      simp only [normSqInt, dotInt]
      rw [Int.add_mul, Int.add_mul, Int.mul_add]
      omega

theorem cauchy_schwarz_int (u v : List Int) (hLen : u.length = v.length) :
    dotInt u v * dotInt u v ≤ normSqInt u * normSqInt v := by
  induction u generalizing v with
  | nil =>
    cases v with
    | nil => simp [dotInt, normSqInt]
    | cons _ _ => simp at hLen
  | cons a as ih =>
    cases v with
    | nil => simp at hLen
    | cons b bs =>
      simp only [List.length_cons] at hLen
      have hSub := ih bs (by omega)
      have hCross := cross_sq_nonneg a b as bs (by omega)
      simp only [dotInt, normSqInt]
      have hExpandL : (a * b + dotInt as bs) * (a * b + dotInt as bs) =
                      (a * b) * (a * b) + 2 * ((a * b) * dotInt as bs) +
                      dotInt as bs * dotInt as bs := by
        rw [Int.add_mul, Int.mul_add, Int.mul_add, Int.mul_comm (dotInt as bs) (a * b)]; omega
      have hExpandR : (a * a + normSqInt as) * (b * b + normSqInt bs) =
                      (a * a) * (b * b) + normSqInt as * (b * b) + normSqInt bs * (a * a) +
                      normSqInt as * normSqInt bs := by
        rw [Int.add_mul, Int.mul_add, Int.mul_add, Int.mul_comm (a * a) (normSqInt bs)]; omega
      have hAB : (a * b) * (a * b) = (a * a) * (b * b) := by
        rw [Int.mul_assoc, ← Int.mul_assoc b a b, Int.mul_comm b a, Int.mul_assoc, Int.mul_assoc]
      rw [hExpandL, hExpandR, hAB]
      omega

theorem pq_quant_error_bound (u v : List Int) (hLen : u.length = v.length) :
    (2 * dotInt u v) * (2 * dotInt u v) ≤ 4 * (normSqInt u * normSqInt v) := by
  have hCS := cauchy_schwarz_int u v hLen
  have hL : (2 * dotInt u v) * (2 * dotInt u v) = 4 * (dotInt u v * dotInt u v) := by
    rw [Int.mul_assoc, ← Int.mul_assoc (dotInt u v) 2, Int.mul_comm (dotInt u v) 2,
        Int.mul_assoc, ← Int.mul_assoc 2 2]; rfl
  rw [hL]
  exact Int.mul_le_mul_of_nonneg_left hCS (by decide)

/- 5-rank strict total comparator on (rank : Fin 5, scoreKey : Int, id : Nat) -/
structure CandKey where
  rank : Nat
  scoreKey : Int
  id : Nat
  deriving Repr, DecidableEq

def candLt (a b : CandKey) : Prop :=
  a.rank < b.rank ∨
  (a.rank = b.rank ∧ a.scoreKey < b.scoreKey) ∨
  (a.rank = b.rank ∧ a.scoreKey = b.scoreKey ∧ a.id < b.id)

theorem total_comparator_irrefl (a : CandKey) : ¬ candLt a a := by
  unfold candLt; omega

theorem total_comparator_trans (a b c : CandKey)
    (hab : candLt a b) (hbc : candLt b c) : candLt a c := by
  unfold candLt at *; omega

theorem total_comparator_total (a b : CandKey) :
    candLt a b ∨ a = b ∨ candLt b a := by
  cases a with | mk r1 s1 i1 =>
  cases b with | mk r2 s2 i2 =>
  unfold candLt
  by_cases hr : r1 = r2
  · subst hr
    by_cases hs : s1 = s2
    · subst hs
      by_cases hi : i1 = i2
      · subst hi; right; left; rfl
      · rcases Nat.lt_or_gt_of_ne hi with hlt | hgt
        · left; right; right; exact ⟨rfl, rfl, hlt⟩
        · right; right; right; right; exact ⟨rfl, rfl, hgt⟩
    · rcases Int.lt_or_gt_of_ne hs with hlt | hgt
      · left; right; left; exact ⟨rfl, hlt⟩
      · right; right; right; left; exact ⟨rfl, hgt⟩
  · rcases Nat.lt_or_gt_of_ne hr with hlt | hgt
    · left; left; exact hlt
    · right; right; left; exact hgt

/- Deduplicated Top-K insertion preserves strict ID uniqueness and length <= K -/
def uniqueIds : List Nat → Prop
  | [] => True
  | x :: xs => (x ∉ xs) ∧ uniqueIds xs

def insertDedup (id : Nat) (xs : List Nat) : List Nat :=
  if id ∈ xs then xs else id :: xs

theorem insertDedup_unique (id : Nat) (xs : List Nat) (hu : uniqueIds xs) :
    uniqueIds (insertDedup id xs) := by
  unfold insertDedup
  split
  · exact hu
  · next hni => exact ⟨hni, hu⟩

theorem topk_dedup_take_unique (k : Nat) (xs : List Nat) (hu : uniqueIds xs) :
    uniqueIds (xs.take k) ∧ (xs.take k).length ≤ k := by
  constructor
  · induction xs generalizing k with
    | nil => cases k <;> simp [uniqueIds]
    | cons y ys ih =>
      cases k with
      | zero => simp [uniqueIds]
      | succ k' =>
        simp only [List.take_succ_cons, uniqueIds]
        refine ⟨?_, ih k' hu.2⟩
        intro hMem
        exact hu.1 (List.mem_of_mem_take hMem)
  · exact List.length_take_le k xs

end AlienDwGpu.PqQuant
