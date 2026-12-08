-- GENERATED FILE, do not edit. audio_rt.cert (lib/audio_rt/cert.aln) renders it from
-- bench/verify/audio_rt/AdspModel.lean.in and the checked-in kernels; regenerate it with
-- bench/verify/audio_rt/gen_certs.aln --write.

/-
  Shared Lean 4 model of the audio_rt scheduler template, index grammar, cost rules, ring, and drain
  (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.4, 5.5, 6.2, 6.3, and 6.4). This is the hand-written source of
  bench/verify/audio_rt/AdspCertificates.lean: `audio_rt.cert` copies it verbatim, appends the theorems of every
  checked-in kernel, and adds a `#print axioms` line for every theorem. Init-only: no import.
-/

namespace AdspCertificates

/-! ## Index grammar (design section 6.2)

Indexes have two domains. Exact-domain nodes are sums of constants, variables (loop counters, segment
starts, remainder bases) and constant multiples; the checker proves every exact node lies in the signed
32-bit range, so wrapping machine evaluation equals mathematical evaluation. Modular nodes (`mask`,
`clampS`) take an inner expression that may wrap freely and produce a bounded result. -/

/-- The signed 32-bit range. -/
def InR (x : Int) : Prop := -2 ^ 31 ≤ x ∧ x < 2 ^ 31

/-- Index expressions of the ADSP IR. -/
inductive IExpr where
  | const (c : Int)
  | var (i : Nat)
  | add (a b : IExpr)
  | mulc (c : Int) (a : IExpr)
  | mask (k : Nat) (a : IExpr)
  | clampS (lo hi : Int) (a : IExpr)

/-- Signed clamp of an integer to `[lo, hi]`. -/
def clampInt (lo hi x : Int) : Int := if x < lo then lo else if hi < x then hi else x

/-- The low-bit mask `2^k - 1` as a 32-bit word. -/
def maskWord (k : Nat) : BitVec 32 := BitVec.ofNat 32 (2 ^ k - 1)

/-- Wrapping 32-bit machine evaluation, as emitted code computes it. -/
def wordEval (env : Nat → Int) : IExpr → BitVec 32
  | .const c => BitVec.ofInt 32 c
  | .var i => BitVec.ofInt 32 (env i)
  | .add a b => wordEval env a + wordEval env b
  | .mulc c a => BitVec.ofInt 32 c * wordEval env a
  | .mask k a => wordEval env a &&& maskWord k
  | .clampS lo hi a => BitVec.ofInt 32 (clampInt lo hi (wordEval env a).toInt)

/-- Mathematical evaluation of the exact domain; a modular node's value is its bounded result. -/
def exactEval (env : Nat → Int) : IExpr → Int
  | .const c => c
  | .var i => env i
  | .add a b => exactEval env a + exactEval env b
  | .mulc c a => c * exactEval env a
  | .mask k a => (wordEval env a &&& maskWord k).toInt
  | .clampS lo hi a => clampInt lo hi (wordEval env a).toInt

/-- The checker's range obligation: every exact node, and every clamp bound, lies in the signed 32-bit range,
and every mask width is at most 30. -/
def AllInRange (env : Nat → Int) : IExpr → Prop
  | .const c => InR c
  | .var i => InR (env i)
  | .add a b => AllInRange env a ∧ AllInRange env b ∧ InR (exactEval env a + exactEval env b)
  | .mulc c a => InR c ∧ AllInRange env a ∧ InR (c * exactEval env a)
  | .mask k _ => k ≤ 30
  | .clampS lo hi _ => InR lo ∧ InR hi ∧ lo ≤ hi

/-- A value in the signed 32-bit range is unchanged by balanced reduction modulo `2^32`. -/
theorem bmod_of_inR (x : Int) (h : InR x) : x.bmod (2 ^ 32) = x := by
  unfold InR at h
  simp only [Int.bmod]
  omega

/-- `toInt` of a word built from an in-range integer is that integer. -/
theorem toInt_ofInt_of_inR (x : Int) (h : InR x) : (BitVec.ofInt 32 x).toInt = x := by
  rw [BitVec.toInt_ofInt]
  exact bmod_of_inR x h

/-- Masking keeps the low `k` bits: as a natural number it is the value modulo `2^k`. -/
theorem mask_toNat (k : Nat) (hk : k ≤ 30) (e : BitVec 32) :
    (e &&& maskWord k).toNat = e.toNat % 2 ^ k := by
  have hp : 2 ^ k ≤ 2 ^ 30 := Nat.pow_le_pow_right (by decide) hk
  have hlt : 2 ^ k - 1 < 2 ^ 32 := by omega
  rw [BitVec.toNat_and, maskWord, BitVec.toNat_ofNat, Nat.mod_eq_of_lt hlt,
    Nat.and_two_pow_sub_one_eq_mod]

/-- `mask_range`: `mask k e` lies in `[0, 2^k - 1]` for every 32-bit `e` (design section 6.2). -/
theorem mask_range (k : Nat) (hk : k ≤ 30) (e : BitVec 32) :
    0 ≤ (e &&& maskWord k).toInt ∧ (e &&& maskWord k).toInt ≤ 2 ^ k - 1 := by
  have hp : 2 ^ k ≤ 2 ^ 30 := Nat.pow_le_pow_right (by decide) hk
  have hpos : 0 < 2 ^ k := Nat.two_pow_pos k
  have hm : (e &&& maskWord k).toNat < 2 ^ k := by
    rw [mask_toNat k hk e]
    exact Nat.mod_lt _ hpos
  have hti : (e &&& maskWord k).toInt = ((e &&& maskWord k).toNat : Int) := by
    apply BitVec.toInt_eq_toNat_of_lt
    omega
  rw [hti]
  constructor
  · omega
  · have : ((e &&& maskWord k).toNat : Int) < ((2 ^ k : Nat) : Int) := by exact_mod_cast hm
    have h2 : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by norm_cast
    omega

/-- `clamp_range`: `clamp_s lo hi e` lies in `[lo, hi]` whenever `lo ≤ hi`. -/
theorem clamp_range (lo hi x : Int) (h : lo ≤ hi) : lo ≤ clampInt lo hi x ∧ clampInt lo hi x ≤ hi := by
  unfold clampInt
  split <;> (try split) <;> omega

/-- `exact_eval_eq_word_eval`: when every exact node lies in the signed 32-bit range, wrapping machine
evaluation equals mathematical evaluation (design section 6.2). -/
theorem exact_eval_eq_word_eval (env : Nat → Int) :
    ∀ e : IExpr, AllInRange env e → (wordEval env e).toInt = exactEval env e := by
  intro e
  induction e with
  | const c =>
    intro h
    exact toInt_ofInt_of_inR c h
  | var i =>
    intro h
    exact toInt_ofInt_of_inR (env i) h
  | add a b iha ihb =>
    intro h
    obtain ⟨ha, hb, hs⟩ := h
    simp only [wordEval, exactEval]
    rw [BitVec.toInt_add, iha ha, ihb hb]
    exact bmod_of_inR _ hs
  | mulc c a iha =>
    intro h
    obtain ⟨hc, ha, hs⟩ := h
    simp only [wordEval, exactEval]
    rw [BitVec.toInt_mul, iha ha, toInt_ofInt_of_inR c hc]
    exact bmod_of_inR _ hs
  | mask k a _ =>
    intro _
    rfl
  | clampS lo hi a _ =>
    intro h
    obtain ⟨hlo, hhi, hle⟩ := h
    simp only [wordEval, exactEval]
    apply toInt_ofInt_of_inR
    have hc := clamp_range lo hi (wordEval env a).toInt hle
    unfold InR at hlo hhi ⊢
    omega

/-! ## Program cost model (design section 6.3)

Step and template code is straight-line operations, `if`, counted loops, and loops bounded by a constant that
may exit early. Each executed operation costs 1; a counted loop costs, per iteration, its body plus 1 for the
test and step, plus 1 to exit; a bounded loop is charged at its maximum iteration count; an `if` costs 1 plus
the arm taken. -/

/-- Program shapes of the step dialect and the template. -/
inductive Prog where
  | prim
  | chain (a b : Prog)
  | branch (t e : Prog)
  | counted (n : Nat) (body : Prog)
  | upTo (m : Nat) (body : Prog)

/-- The checker's static cost bound. -/
def staticBound : Prog → Nat
  | .prim => 1
  | .chain a b => staticBound a + staticBound b
  | .branch t e => 1 + max (staticBound t) (staticBound e)
  | .counted n b => n * (staticBound b + 1) + 1
  | .upTo m b => m * (staticBound b + 1) + 1

/-- `Runs p c`: some execution of `p` (any arm choices, any early exits) costs `c`. -/
inductive Runs : Prog → Nat → Prop where
  | prim : Runs .prim 1
  | chain {a b ca cb} : Runs a ca → Runs b cb → Runs (.chain a b) (ca + cb)
  | branchT {t e c} : Runs t c → Runs (.branch t e) (1 + c)
  | branchE {t e c} : Runs e c → Runs (.branch t e) (1 + c)
  | counted {n body} (cs : List Nat) : cs.length = n → (∀ c ∈ cs, Runs body c) →
      Runs (.counted n body) (cs.sum + n + 1)
  | upTo {m body} (cs : List Nat) : cs.length ≤ m → (∀ c ∈ cs, Runs body c) →
      Runs (.upTo m body) (cs.sum + cs.length + 1)

/-- A list of per-iteration costs, each within `b`, sums to at most `length * b`. -/
theorem sum_le_length_mul (cs : List Nat) (b : Nat) (h : ∀ c ∈ cs, c ≤ b) : cs.sum ≤ cs.length * b := by
  induction cs with
  | nil => simp
  | cons x xs ih =>
    have hx := h x (List.mem_cons_self)
    have hxs := ih (fun c hc => h c (List.mem_cons_of_mem x hc))
    simp only [List.sum_cons, List.length_cons, Nat.succ_mul]
    omega

/-- `cost_le_bound`: every execution of a program, whatever arms it takes and however early its bounded loops
exit, costs at most the checker's static bound. -/
theorem cost_le_bound : ∀ {p c}, Runs p c → c ≤ staticBound p := by
  intro p c h
  induction h with
  | prim => simp [staticBound]
  | chain _ _ iha ihb => simp only [staticBound]; omega
  | branchT _ ih => simp only [staticBound]; omega
  | branchE _ ih => simp only [staticBound]; omega
  | @counted n body cs hlen _ ih =>
    simp only [staticBound]
    have := sum_le_length_mul cs (staticBound body) ih
    rw [hlen] at this
    have : n * (staticBound body + 1) = n * staticBound body + n := by rw [Nat.mul_succ]
    omega
  | @upTo m body cs hlen _ ih =>
    simp only [staticBound]
    have h1 := sum_le_length_mul cs (staticBound body) ih
    have h2 : cs.length * staticBound body ≤ m * staticBound body := Nat.mul_le_mul_right _ hlen
    have : m * (staticBound body + 1) = m * staticBound body + m := by rw [Nat.mul_succ]
    omega

/-! ## Segments and blocks (design sections 5.4 and 6.3)

The scheduler template splits a call of `F` frames into segments at every boundary: admitted event frames,
block completions, control ticks, and crossfade ends. A boundary source contributes its cut positions; the
template's next segment end is the smallest cut after the current position, or `F`. -/

/-- The cuts strictly inside `(p, F)`. -/
def cutsAfter (cuts : List Nat) (F p : Nat) : List Nat := cuts.filter (fun c => decide (p < c ∧ c < F))

/-- The template's next segment end after `p`: the smallest cut in `(p, F)`, or `F` when there is none. -/
def nextEnd (cuts : List Nat) (F p : Nat) : Nat := (cutsAfter cuts F p).foldl min F

/-- A left fold of `min` stays at most its seed and at most every element. -/
theorem foldl_min_le (l : List Nat) (a : Nat) : l.foldl min a ≤ a ∧ ∀ x ∈ l, l.foldl min a ≤ x := by
  induction l generalizing a with
  | nil => simp
  | cons y ys ih =>
    simp only [List.foldl_cons, List.mem_cons]
    obtain ⟨h1, h2⟩ := ih (min a y)
    refine ⟨Nat.le_trans h1 (Nat.min_le_left a y), ?_⟩
    intro x hx
    rcases hx with hx | hx
    · subst hx; exact Nat.le_trans h1 (Nat.min_le_right a x)
    · exact h2 x hx

/-- A left fold of `min` returns its seed or one of the elements. -/
theorem foldl_min_mem (l : List Nat) (a : Nat) : l.foldl min a = a ∨ l.foldl min a ∈ l := by
  induction l generalizing a with
  | nil => simp
  | cons y ys ih =>
    simp only [List.foldl_cons, List.mem_cons]
    rcases ih (min a y) with h | h
    · rw [h]
      rcases Nat.le_total a y with hle | hle
      · left; exact Nat.min_eq_left hle
      · right; left; exact Nat.min_eq_right hle
    · right; right; exact h

/-- The next segment end lies in `(p, F]`. -/
theorem nextEnd_bounds (cuts : List Nat) (F p : Nat) (h : p < F) :
    p < nextEnd cuts F p ∧ nextEnd cuts F p ≤ F := by
  unfold nextEnd
  obtain ⟨hle, _⟩ := foldl_min_le (cutsAfter cuts F p) F
  refine ⟨?_, hle⟩
  rcases foldl_min_mem (cutsAfter cuts F p) F with hm | hm
  · rw [hm]; exact h
  · unfold cutsAfter at hm
    rw [List.mem_filter] at hm
    have := hm.2
    simp only [decide_eq_true_eq] at this
    exact this.1

/-- A next segment end before `F` is one of the cuts. -/
theorem nextEnd_mem (cuts : List Nat) (F p : Nat) (h : nextEnd cuts F p < F) :
    nextEnd cuts F p ∈ cutsAfter cuts F p := by
  unfold nextEnd at *
  rcases foldl_min_mem (cutsAfter cuts F p) F with hm | hm
  · rw [hm] at h; exact absurd h (Nat.lt_irrefl F)
  · exact hm

/-- No cut lies strictly between `p` and the next segment end. -/
theorem nextEnd_min (cuts : List Nat) (F p : Nat) (c : Nat) (hc : c ∈ cuts) (h1 : p < c) (h2 : c < F) :
    nextEnd cuts F p ≤ c := by
  unfold nextEnd
  apply (foldl_min_le (cutsAfter cuts F p) F).2
  unfold cutsAfter
  rw [List.mem_filter]
  exact ⟨hc, by simp only [decide_eq_true_eq]; exact ⟨h1, h2⟩⟩

/-- The segments of `[p, F)` as `(start, length)` pairs, computed the way the template computes them, with
`fuel` iterations available. -/
def segsAux (cuts : List Nat) (F : Nat) : Nat → Nat → List (Nat × Nat)
  | 0, _ => []
  | n + 1, p => if p < F then (p, nextEnd cuts F p - p) :: segsAux cuts F n (nextEnd cuts F p) else []

/-- The segments of a call of `F` frames (each segment advances at least one frame, so `F` iterations
suffice). -/
def segments (cuts : List Nat) (F : Nat) : List (Nat × Nat) := segsAux cuts F F 0

/-- Segments cover `[p, F)` exactly: in order, contiguous, each nonempty. -/
def Covers : Nat → Nat → List (Nat × Nat) → Prop
  | p, F, [] => p = F
  | p, F, (s, l) :: rest => s = p ∧ 0 < l ∧ Covers (p + l) F rest

/-- With enough fuel, segments from `p ≤ F` cover `[p, F)`. -/
theorem segsAux_covers (cuts : List Nat) (F : Nat) :
    ∀ n p, p ≤ F → F - p ≤ n → Covers p F (segsAux cuts F n p) := by
  intro n
  induction n with
  | zero =>
    intro p hp hn
    simp only [segsAux, Covers]
    omega
  | succ n ih =>
    intro p hp hn
    simp only [segsAux]
    split
    · rename_i hlt
      obtain ⟨h1, h2⟩ := nextEnd_bounds cuts F p hlt
      simp only [Covers, true_and]
      refine ⟨by omega, ?_⟩
      have heq : p + (nextEnd cuts F p - p) = nextEnd cuts F p := by omega
      rw [heq]
      exact ih (nextEnd cuts F p) h2 (by omega)
    · simp only [Covers]
      omega

/-- Filtering by a weaker predicate keeps at least as many elements. -/
theorem filter_length_mono (l : List Nat) (q r : Nat → Bool) (hqr : ∀ x, q x = true → r x = true) :
    (l.filter q).length ≤ (l.filter r).length := by
  induction l with
  | nil => simp
  | cons a as ih =>
    by_cases hq : q a = true
    · have hr := hqr a hq
      simp [hq, hr] <;> omega
    · by_cases hr : r a = true
      · simp [hq, hr] <;> omega
      · simp [hq, hr] <;> omega

/-- Strictly fewer cuts remain after a cut that was still ahead. -/
theorem filter_length_lt (l : List Nat) (q r : Nat → Bool) (hqr : ∀ x, q x = true → r x = true)
    (x : Nat) (hx : x ∈ l) (hrx : r x = true) (hqx : q x = false) :
    (l.filter q).length < (l.filter r).length := by
  induction l with
  | nil => simp at hx
  | cons a as ih =>
    have hmono := filter_length_mono as q r hqr
    rcases List.mem_cons.mp hx with hxa | hxa
    · subst hxa
      simp [hqx, hrx] <;> omega
    · have := ih hxa
      by_cases hq : q a = true
      · have hr := hqr a hq
        simp [hq, hr] <;> omega
      · by_cases hr : r a = true
        · simp [hq, hr] <;> omega
        · simp [hq, hr] <;> omega

/-- Each segment that ends before `F` consumes at least one remaining cut. -/
theorem cutsAfter_shrink (cuts : List Nat) (F p : Nat) (hlt : p < F) (hend : nextEnd cuts F p < F) :
    (cutsAfter cuts F (nextEnd cuts F p)).length < (cutsAfter cuts F p).length := by
  have hmem := nextEnd_mem cuts F p hend
  unfold cutsAfter at *
  rw [List.mem_filter] at hmem
  obtain ⟨hin, hdec⟩ := hmem
  have hb := nextEnd_bounds cuts F p hlt
  apply filter_length_lt cuts _ _ _ (nextEnd cuts F p) hin hdec
  · simp only [decide_eq_false_iff_not, Nat.lt_irrefl, false_and, not_false_eq_true]
  · intro x hx
    simp only [decide_eq_true_eq] at hx ⊢
    omega

/-- With enough fuel, the number of segments from `p` is at most one more than the cuts still ahead. -/
theorem segsAux_length (cuts : List Nat) (F : Nat) :
    ∀ n p, (segsAux cuts F n p).length ≤ 1 + (cutsAfter cuts F p).length := by
  intro n
  induction n with
  | zero => intro p; simp [segsAux]
  | succ n ih =>
    intro p
    simp only [segsAux]
    split
    · rename_i hlt
      simp only [List.length_cons]
      by_cases hend : nextEnd cuts F p < F
      · have h1 := ih (nextEnd cuts F p)
        have h2 := cutsAfter_shrink cuts F p hlt hend
        omega
      · have hge : F ≤ nextEnd cuts F p := Nat.le_of_not_lt hend
        have hnil : segsAux cuts F n (nextEnd cuts F p) = [] := by
          cases n with
          | zero => rfl
          | succ m =>
            simp only [segsAux]
            split
            · omega
            · rfl
        rw [hnil]
        simp
    · simp

/-- Every segment start after `0` is a cut. -/
theorem segsAux_starts (cuts : List Nat) (F : Nat) :
    ∀ n p, (p = 0 ∨ p ∈ cuts) → ∀ sl ∈ segsAux cuts F n p, sl.1 = 0 ∨ sl.1 ∈ cuts := by
  intro n
  induction n with
  | zero => intro p _ sl hsl; simp [segsAux] at hsl
  | succ n ih =>
    intro p hp sl hsl
    simp only [segsAux] at hsl
    split at hsl
    · rename_i hlt
      simp only [List.mem_cons] at hsl
      rcases hsl with hsl | hsl
      · subst hsl; exact hp
      · apply ih (nextEnd cuts F p) _ sl hsl
        by_cases hend : nextEnd cuts F p < F
        · have hm := nextEnd_mem cuts F p hend
          unfold cutsAfter at hm
          rw [List.mem_filter] at hm
          exact Or.inr hm.1
        · -- the next end is F: no further segment exists, so any start claim is vacuous
          right
          have hge : F ≤ nextEnd cuts F p := Nat.le_of_not_lt hend
          cases n with
          | zero => simp [segsAux] at hsl
          | succ m =>
            simp only [segsAux] at hsl
            split at hsl
            · omega
            · simp at hsl
    · simp at hsl

/-- Every cut inside `(p, F)` starts a segment. -/
theorem segsAux_cut_starts (cuts : List Nat) (F : Nat) :
    ∀ n p, p ≤ F → F - p ≤ n → ∀ c ∈ cuts, p < c → c < F → ∃ l, (c, l) ∈ segsAux cuts F n p := by
  intro n
  induction n with
  | zero => intro p hp hn c _ h1 h2; omega
  | succ n ih =>
    intro p hp hn c hc h1 h2
    have hlt : p < F := by omega
    obtain ⟨hb1, hb2⟩ := nextEnd_bounds cuts F p hlt
    have hmin := nextEnd_min cuts F p c hc h1 h2
    simp only [segsAux, hlt, ite_true, List.mem_cons]
    rcases Nat.lt_or_eq_of_le hmin with hl | he
    · obtain ⟨l, hl'⟩ := ih (nextEnd cuts F p) hb2 (by omega) c hc hl h2
      exact ⟨l, Or.inr hl'⟩
    · cases n with
      | zero => omega
      | succ m =>
        refine ⟨nextEnd cuts F c - c, Or.inr ?_⟩
        rw [he]
        simp [segsAux, h2]

/-- `segments_partition`: the template's segments cover `[0, F)` exactly, in order and contiguously, each
segment nonempty; they start only at `0` or at a boundary, every boundary inside `(0, F)` starts a segment, and
there are at most one more segments than boundaries (design sections 5.4 and 6.3). -/
theorem segments_partition (cuts : List Nat) (F : Nat) :
    Covers 0 F (segments cuts F) ∧
    (∀ sl ∈ segments cuts F, sl.1 = 0 ∨ sl.1 ∈ cuts) ∧
    (∀ c ∈ cuts, 0 < c → c < F → ∃ l, (c, l) ∈ segments cuts F) ∧
    (segments cuts F).length ≤ 1 + cuts.length := by
  refine ⟨segsAux_covers cuts F F 0 (Nat.zero_le F) (by omega), ?_, ?_, ?_⟩
  · exact segsAux_starts cuts F F 0 (Or.inl rfl)
  · intro c hc h1 h2
    exact segsAux_cut_starts cuts F F 0 (Nat.zero_le F) (by omega) c hc h1 h2
  · have h := segsAux_length cuts F F 0
    have h2 : (cutsAfter cuts F 0).length ≤ cuts.length := List.length_filter_le _ _
    unfold segments
    omega

/-! ### Periodic boundary sources

Block nodes, control-rate nodes and crossfades complete periodically: a source of period `B` that has already
counted `f` frames (`0 ≤ f < B`) completes after the frame positions `p` with `(f + p) % B = 0`. -/

/-- The completion positions in `(0, F]` of a periodic source of period `B` that has counted `f` frames. -/
def periodicCuts (B f F : Nat) : List Nat :=
  (List.range (F + 1)).filter (fun p => decide (0 < p ∧ (f + p) % B = 0))

/-- Membership in the periodic cuts. -/
theorem periodicCuts_mem (B f F p : Nat) :
    p ∈ periodicCuts B f F ↔ 0 < p ∧ p ≤ F ∧ (f + p) % B = 0 := by
  unfold periodicCuts
  rw [List.mem_filter, List.mem_range]
  simp only [decide_eq_true_eq]
  omega

/-- The number of completions of a periodic source in a call of `F` frames is `(f + F) / B`. -/
theorem periodicCuts_length (B f : Nat) (hf : f < B) :
    ∀ F, (periodicCuts B f F).length = (f + F) / B := by
  intro F
  induction F with
  | zero =>
    unfold periodicCuts
    simp only [Nat.add_zero, Nat.zero_add, List.range_one]
    rw [Nat.div_eq_of_lt hf]
    simp
  | succ n ih =>
    unfold periodicCuts at *
    rw [List.range_succ, List.filter_append, List.length_append, ih, ← Nat.add_assoc, Nat.succ_div]
    by_cases hd : (f + (n + 1)) % B = 0
    · have hdv : B ∣ f + n + 1 := by
        rw [Nat.dvd_iff_mod_eq_zero]
        rw [Nat.add_assoc]
        exact hd
      simp [hd, hdv]
    · have hdv : ¬ B ∣ f + n + 1 := by
        rw [Nat.dvd_iff_mod_eq_zero]
        rw [Nat.add_assoc]
        exact hd
      simp [hd, hdv]

/-- `blocks_partition`: a block node of size `B` with fill `f < B` completes exactly at the positions `p` in
`(0, F]` with `(f + p) % B = 0`, in increasing order, and at most `(F + B - 1) / B + 1` times per call, so each
block step sees exactly `B` frames that the scheduler filled (design sections 5.4 and 6.3). -/
theorem blocks_partition (B f F : Nat) (hB : 0 < B) (hf : f < B) :
    (∀ p, p ∈ periodicCuts B f F ↔ 0 < p ∧ p ≤ F ∧ (f + p) % B = 0) ∧
    (periodicCuts B f F).Pairwise (· < ·) ∧
    (periodicCuts B f F).length = (f + F) / B ∧
    (periodicCuts B f F).length ≤ (F + B - 1) / B + 1 := by
  refine ⟨periodicCuts_mem B f F, ?_, periodicCuts_length B f hf F, ?_⟩
  · exact List.Pairwise.filter _ List.pairwise_lt_range
  · rw [periodicCuts_length B f hf F]
    have : (f + F) / B ≤ (F + B - 1) / B := Nat.div_le_div_right (by omega)
    omega

/-- All boundary cuts of a call: the admitted event frames and the completions of every periodic source,
given as `(period, count)` pairs. -/
def allCuts (ev : List Nat) (srcs : List (Nat × Nat)) (F : Nat) : List Nat :=
  ev ++ (srcs.map (fun bf => periodicCuts bf.1 bf.2 F)).flatten

/-- The design's per-source charge `(F + B - 1) / B + 1`, summed over periodic sources. -/
def srcBound (srcs : List (Nat × Nat)) (F : Nat) : Nat :=
  (srcs.map (fun bf => (F + bf.1 - 1) / bf.1 + 1)).sum

/-- The periodic sources contribute at most their design charge in cuts. -/
theorem periodic_total_le (srcs : List (Nat × Nat)) (F : Nat)
    (hsrc : ∀ bf ∈ srcs, 0 < bf.1 ∧ bf.2 < bf.1) :
    ((srcs.map (fun bf => periodicCuts bf.1 bf.2 F)).flatten).length ≤ srcBound srcs F := by
  induction srcs with
  | nil => simp [srcBound]
  | cons bf rest ih =>
    have hbf := hsrc bf (List.mem_cons_self)
    have hrest : ∀ x ∈ rest, 0 < x.1 ∧ x.2 < x.1 := fun x hx => hsrc x (List.mem_cons_of_mem bf hx)
    have h1 := (blocks_partition bf.1 bf.2 F hbf.1 hbf.2).2.2.2
    have h2 := ih hrest
    simp only [List.map_cons, List.flatten_cons, List.length_append, srcBound, List.sum_cons] at h2 ⊢
    omega

/-- The segment count of section 6.3: a call has at most `E + 1 + Σ ((F + B - 1) / B + 1)` segments over its
periodic sources (blocks, control ticks, crossfade ends), when at most `E` event frames are admitted. -/
theorem segments_count_le (ev : List Nat) (E : Nat) (srcs : List (Nat × Nat)) (F : Nat)
    (hev : ev.length ≤ E) (hsrc : ∀ bf ∈ srcs, 0 < bf.1 ∧ bf.2 < bf.1) :
    (segments (allCuts ev srcs F) F).length ≤ E + 1 + srcBound srcs F := by
  have h1 := (segments_partition (allCuts ev srcs F) F).2.2.2
  have h2 := periodic_total_le srcs F hsrc
  unfold allCuts at h1 ⊢
  rw [List.length_append] at h1
  omega

/-! ### Cost rules (design section 6.3) -/

/-- A segment loop costs `A_seg` per frame and `K_seg` per segment. -/
def segLoopCost (A K F nseg : Nat) : Nat := A * F + K * nseg

/-- `cost_segments_le`: the segment-loop cost of a call is at most `A_seg * F + K_seg * (E + 1 + Σ ...)`. -/
theorem cost_segments_le (A K : Nat) (ev : List Nat) (E : Nat) (srcs : List (Nat × Nat)) (F : Nat)
    (hev : ev.length ≤ E) (hsrc : ∀ bf ∈ srcs, 0 < bf.1 ∧ bf.2 < bf.1) :
    segLoopCost A K F (segments (allCuts ev srcs F) F).length ≤ A * F + K * (E + 1 + srcBound srcs F) := by
  unfold segLoopCost
  have h := segments_count_le ev E srcs F hev hsrc
  exact Nat.add_le_add_left (Nat.mul_le_mul_left K h) (A * F)

/-- `cost_blocks_le`: a block (or control) node with step cost `C` is charged at most
`((F + B - 1) / B + 1) * C` per call, however many of its completions share a boundary with other sources. -/
theorem cost_blocks_le (B f F C : Nat) (hB : 0 < B) (hf : f < B) :
    (periodicCuts B f F).length * C ≤ ((F + B - 1) / B + 1) * C :=
  Nat.mul_le_mul_right C (blocks_partition B f F hB hf).2.2.2

/-! ## Split invariance (design section 5.4)

The scheduler template over abstract steps, executed one frame at a time. Each frame at absolute stream
position `p` first applies the admitted events stamped `p` (in admission order), then the fused frame steps,
then the crossfade-end hook and every periodic step due at the boundary after the frame (block completions
and control ticks), in source order. A step is an arbitrary function of its inputs and never sees `pos`,
segments or calls. -/

/-- A periodic source: its period and its step. -/
structure Periodic (σ : Type) where
  period : Nat
  step : σ → σ

/-- The abstract kernel: frame step, event step, crossfade-end hook, and periodic sources. -/
structure Kernel (σ In Out Ev : Type) where
  frame : σ → In → σ × Out
  event : σ → Ev → σ
  xfadeEnd : σ → σ
  periodic : List (Periodic σ)

/-- Scheduler state: the DSP state (`state`, `param`, `bank`, `stage`, `table`), the absolute position, and
one counter per periodic source. -/
structure Sched (σ : Type) where
  dsp : σ
  pos : Nat
  ctr : List Nat

/-- Advance every periodic counter by one frame and run the steps due, in source order. -/
def tickAll {σ : Type} : List (Periodic σ) → List Nat → σ → σ × List Nat
  | [], cs, s => (s, cs)
  | src :: srcs, c :: cs, s =>
    let c' := c + 1
    let s1 := if c' = src.period then src.step s else s
    let r := tickAll srcs cs s1
    (r.1, (if c' = src.period then 0 else c') :: r.2)
  | _ :: _, [], s => (s, [])

/-- Apply the admitted events stamped exactly `p`, in admission order. -/
def applyAt {σ Ev : Type} (ev : σ → Ev → σ) (evs : List (Nat × Ev)) (p : Nat) (s : σ) : σ :=
  (evs.filter (fun e => decide (e.1 = p))).foldl (fun acc e => ev acc e.2) s

/-- One frame of the template at the scheduler's current position. -/
def frameAt {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (st : Sched σ) : Sched σ × Out :=
  let s1 := applyAt k.event evs st.pos st.dsp
  let r := k.frame s1 (inp st.pos)
  let s2 := k.xfadeEnd r.1
  let t := tickAll k.periodic st.ctr s2
  ({ dsp := t.1, pos := st.pos + 1, ctr := t.2 }, r.2)

/-- A call over `n` frames with its admitted events; inputs are indexed by absolute position. -/
def runCall {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    Nat → Sched σ → Sched σ × List Out
  | 0, st => (st, [])
  | n + 1, st =>
    let r := frameAt k evs inp st
    let q := runCall k evs inp n r.1
    (q.1, r.2 :: q.2)

/-- Each frame advances the position by one. -/
theorem runCall_pos {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    ∀ n st, (runCall k evs inp n st).1.pos = st.pos + n := by
  intro n
  induction n with
  | zero => intro st; rfl
  | succ n ih =>
    intro st
    simp only [runCall]
    rw [ih]
    simp only [frameAt]
    omega

/-- Running `a + b` frames is running `a` frames and then `b` frames with the same admitted events. -/
theorem runCall_add {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    ∀ a b st, runCall k evs inp (a + b) st =
      ((runCall k evs inp b (runCall k evs inp a st).1).1,
       (runCall k evs inp a st).2 ++ (runCall k evs inp b (runCall k evs inp a st).1).2) := by
  intro a
  induction a with
  | zero => intro b st; simp [runCall]
  | succ a ih =>
    intro b st
    rw [Nat.add_right_comm]
    simp only [runCall]
    rw [ih]
    simp

/-- A call depends on its admitted events only through the events stamped at the positions it visits. -/
theorem runCall_congr {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs evs' : List (Nat × Ev))
    (inp : Nat → In) :
    ∀ n st, (∀ p, st.pos ≤ p → p < st.pos + n →
      evs.filter (fun e => decide (e.1 = p)) = evs'.filter (fun e => decide (e.1 = p))) →
      runCall k evs inp n st = runCall k evs' inp n st := by
  intro n
  induction n with
  | zero => intro st _; rfl
  | succ n ih =>
    intro st h
    have h0 := h st.pos (Nat.le_refl _) (by omega)
    have hf : frameAt k evs inp st = frameAt k evs' inp st := by
      simp only [frameAt, applyAt, h0]
    simp only [runCall]
    rw [hf]
    rw [ih (frameAt k evs' inp st).1]
    intro p hp1 hp2
    have hpos : (frameAt k evs' inp st).1.pos = st.pos + 1 := by simp [frameAt]
    rw [hpos] at hp1 hp2
    exact h p (by omega) (by omega)

/-- Events stamped outside `[lo, hi)` do not change what a filter at `p ∈ [lo, hi)` sees. -/
theorem filter_append_outside {Ev : Type} (e1 e2 : List (Nat × Ev)) (p : Nat)
    (h2 : ∀ e ∈ e2, e.1 ≠ p) :
    (e1 ++ e2).filter (fun e => decide (e.1 = p)) = e1.filter (fun e => decide (e.1 = p)) := by
  rw [List.filter_append]
  have : e2.filter (fun e => decide (e.1 = p)) = [] := by
    rw [List.filter_eq_nil_iff]
    intro e he
    simp only [decide_eq_true_eq]
    exact h2 e he
  rw [this, List.append_nil]

/-- Symmetric form: events of the first list stamped elsewhere do not change the filter. -/
theorem filter_append_outside_left {Ev : Type} (e1 e2 : List (Nat × Ev)) (p : Nat)
    (h1 : ∀ e ∈ e1, e.1 ≠ p) :
    (e1 ++ e2).filter (fun e => decide (e.1 = p)) = e2.filter (fun e => decide (e.1 = p)) := by
  rw [List.filter_append]
  have : e1.filter (fun e => decide (e.1 = p)) = [] := by
    rw [List.filter_eq_nil_iff]
    intro e he
    simp only [decide_eq_true_eq]
    exact h1 e he
  rw [this, List.nil_append]

/-- Every admitted event of a call is on time: stamped inside the frames of that call. -/
def OnTime {Ev : Type} (evs : List (Nat × Ev)) (lo n : Nat) : Prop := ∀ e ∈ evs, lo ≤ e.1 ∧ e.1 < lo + n

/-- `split_invariant` (two calls): one call over `a + b` frames that admits `e1 ++ e2` gives the same final
scheduler state (DSP state, position, and every scheduler counter) and the same outputs as a call over `a`
frames admitting `e1` followed by a call over `b` frames admitting `e2`, when each call's events are on time. -/
theorem split_invariant {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In)
    (e1 e2 : List (Nat × Ev)) (a b : Nat) (st : Sched σ)
    (h1 : OnTime e1 st.pos a) (h2 : OnTime e2 (st.pos + a) b) :
    runCall k (e1 ++ e2) inp (a + b) st =
      ((runCall k e2 inp b (runCall k e1 inp a st).1).1,
       (runCall k e1 inp a st).2 ++ (runCall k e2 inp b (runCall k e1 inp a st).1).2) := by
  rw [runCall_add]
  have hA : runCall k (e1 ++ e2) inp a st = runCall k e1 inp a st := by
    apply runCall_congr
    intro p hp1 hp2
    apply filter_append_outside
    intro e he heq
    have := h2 e he
    omega
  rw [hA]
  have hB : runCall k (e1 ++ e2) inp b (runCall k e1 inp a st).1 =
      runCall k e2 inp b (runCall k e1 inp a st).1 := by
    apply runCall_congr
    intro p hp1 hp2
    rw [runCall_pos] at hp1 hp2
    apply filter_append_outside_left
    intro e he heq
    have := h1 e he
    omega
  rw [hB]

/-- Run a sequence of calls, each given by its frame count and its admitted events. -/
def runCalls {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) :
    List (Nat × List (Nat × Ev)) → Sched σ → Sched σ × List Out
  | [], st => (st, [])
  | c :: cs, st =>
    let r := runCall k c.2 inp c.1 st
    let q := runCalls k inp cs r.1
    (q.1, r.2 ++ q.2)

/-- Every call of a sequence admits only events stamped inside its own frames. -/
def AllOnTime {Ev : Type} : Nat → List (Nat × List (Nat × Ev)) → Prop
  | _, [] => True
  | lo, c :: cs => OnTime c.2 lo c.1 ∧ AllOnTime (lo + c.1) cs

/-- `split_invariant_seq`: any sequence of calls covering the same frames, with each admitted event on time,
gives the outputs and final state of the single call that admits all of their events. -/
theorem split_invariant_seq {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) :
    ∀ (cs : List (Nat × List (Nat × Ev))) (st : Sched σ), AllOnTime st.pos cs →
      runCall k (cs.map (·.2)).flatten inp (cs.map (·.1)).sum st = runCalls k inp cs st := by
  intro cs
  induction cs with
  | nil => intro st _; simp [runCall, runCalls]
  | cons c cs ih =>
    intro st h
    obtain ⟨hc, hcs⟩ := h
    simp only [List.map_cons, List.flatten_cons, List.sum_cons]
    have hon : OnTime (cs.map (·.2)).flatten (st.pos + c.1) (cs.map (·.1)).sum := by
      clear ih hc
      revert hcs
      generalize st.pos + c.1 = lo
      intro hcs
      induction cs generalizing lo with
      | nil => intro e he; simp at he
      | cons d ds ihd =>
        obtain ⟨hd, hds⟩ := hcs
        intro e he
        simp only [List.map_cons, List.flatten_cons, List.mem_append, List.sum_cons] at he ⊢
        rcases he with he | he
        · have := hd e he; omega
        · have := ihd (lo + d.1) hds e he; omega
    rw [split_invariant k inp c.2 _ c.1 _ st hc hon]
    simp only [runCalls]
    rw [ih _ (by rw [runCall_pos]; exact hcs)]

/-! ## Ring arithmetic (design section 5.5)

The event ring has `2^c` slots (`4 ≤ c ≤ 12`) and free-running 32-bit producer and consumer counters.
Occupancy is `(prod - cons) mod 2^32`, and a counter's slot is `counter & (2^c - 1)`. -/

/-- A ring capacity exponent the design admits. -/
def CapOk (c : Nat) : Prop := 4 ≤ c ∧ c ≤ 12

/-- The slot a counter names. -/
def slotOf (c : Nat) (x : BitVec 32) : Nat := (x &&& maskWord c).toNat

/-- Occupancy of the ring. -/
def occ (prod cons : BitVec 32) : Nat := (prod - cons).toNat

/-- `ring_wrap_ok`: the slot of `x + i` is the slot of `x` advanced by `i` modulo the capacity, across the
`2^32` wraparound of the counter, because `2^c` divides `2^32`. -/
theorem ring_wrap_ok (c : Nat) (hc : CapOk c) (x : BitVec 32) (i : Nat) :
    slotOf c (x + BitVec.ofNat 32 i) = (slotOf c x + i) % 2 ^ c := by
  have hk : c ≤ 30 := by unfold CapOk at hc; omega
  have hdvd : 2 ^ c ∣ 2 ^ 32 := Nat.pow_dvd_pow 2 (by unfold CapOk at hc; omega)
  unfold slotOf
  rw [mask_toNat c hk, mask_toNat c hk, BitVec.toNat_add, BitVec.toNat_ofNat,
    Nat.mod_mod_of_dvd _ hdvd, Nat.add_mod x.toNat (i % 2 ^ 32), Nat.mod_mod_of_dvd _ hdvd,
    ← Nat.add_mod, Nat.add_mod (x.toNat % 2 ^ c) i, Nat.mod_mod, ← Nat.add_mod]

/-- One ring operation: a producer push of `n` events, or a consumer release of `k` slots. -/
inductive RingOp where
  | push (n : Nat)
  | pop (k : Nat)

/-- Ring counters. -/
structure RingState where
  prod : BitVec 32
  cons : BitVec 32

/-- An operation is permitted by the protocol: a push needs `n` free slots, a release at most the occupancy. -/
def RingOp.ok (c : Nat) (s : RingState) : RingOp → Prop
  | .push n => occ s.prod s.cons + n ≤ 2 ^ c
  | .pop k => k ≤ occ s.prod s.cons

/-- The effect of an operation on the counters. -/
def RingOp.apply (s : RingState) : RingOp → RingState
  | .push n => { s with prod := s.prod + BitVec.ofNat 32 n }
  | .pop k => { s with cons := s.cons + BitVec.ofNat 32 k }

/-- Occupancy after a permitted push grows by exactly `n`. -/
theorem occ_push (c : Nat) (hc : CapOk c) (s : RingState) (n : Nat) (h : occ s.prod s.cons + n ≤ 2 ^ c) :
    occ (s.prod + BitVec.ofNat 32 n) s.cons = occ s.prod s.cons + n := by
  have hcap : 2 ^ c ≤ 2 ^ 12 := Nat.pow_le_pow_right (by decide) (by unfold CapOk at hc; omega)
  have hp := s.prod.isLt
  have hq := s.cons.isLt
  simp only [occ, BitVec.toNat_sub, BitVec.toNat_add, BitVec.toNat_ofNat] at h ⊢
  omega

/-- Occupancy after a permitted release shrinks by exactly `k`. -/
theorem occ_pop (s : RingState) (k : Nat) (h : k ≤ occ s.prod s.cons) :
    occ s.prod (s.cons + BitVec.ofNat 32 k) = occ s.prod s.cons - k := by
  have hp := s.prod.isLt
  have hq := s.cons.isLt
  simp only [occ, BitVec.toNat_sub, BitVec.toNat_add, BitVec.toNat_ofNat] at h ⊢
  omega

/-- Apply a trace of operations left to right. -/
def runTrace (s : RingState) : List RingOp → RingState
  | [] => s
  | op :: ops => runTrace (op.apply s) ops

/-- Every operation of a trace is permitted in the state it meets. -/
def TraceOk (c : Nat) (s : RingState) : List RingOp → Prop
  | [] => True
  | op :: ops => op.ok c s ∧ TraceOk c (op.apply s) ops

/-- `ring_no_overflow`: over any trace of permitted pushes and releases that starts within capacity, the
occupancy never exceeds the capacity. -/
theorem ring_no_overflow (c : Nat) (hc : CapOk c) :
    ∀ (ops : List RingOp) (s : RingState), occ s.prod s.cons ≤ 2 ^ c → TraceOk c s ops →
      occ (runTrace s ops).prod (runTrace s ops).cons ≤ 2 ^ c := by
  intro ops
  induction ops with
  | nil => intro s h _; exact h
  | cons op ops ih =>
    intro s h hok
    obtain ⟨hop, hrest⟩ := hok
    apply ih (op.apply s) _ hrest
    cases op with
    | push n =>
      simp only [RingOp.apply]
      rw [occ_push c hc s n hop]
      exact hop
    | pop k =>
      simp only [RingOp.apply]
      rw [occ_pop s k hop]
      omega

/-! ## Modular time (design section 5.5)

Stream positions are frames modulo `2^32`. The drain computes `delta = (int32)(when - pos)`. -/

/-- `when_delta_ok`: while the absolute times are within `2^30` of each other, the 32-bit signed difference of
their wrapped encodings equals their true difference, so "due" and "future" decisions are correct across the
`2^32` wrap of `pos`. -/
theorem when_delta_ok (W P : Nat) (h1 : W ≤ P + 2 ^ 30) (h2 : P ≤ W + 2 ^ 30) :
    ((BitVec.ofNat 32 W) - (BitVec.ofNat 32 P)).toInt = (W : Int) - (P : Int) := by
  rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_sub, BitVec.toNat_ofNat, BitVec.toNat_ofNat]
  split <;> omega

/-! ## Ring FIFO (design section 5.5)

The ring as seen by the consumer: slots indexed modulo the capacity `N`, with absolute producer and consumer
counts. `ring_wrap_ok` connects these absolute counts to the 32-bit counters the code uses. A batch push is a
sequence of single-record writes followed by one publish; the consumer sees only published records, so single
pushes model it. -/

/-- The ring: capacity, slot memory, and absolute producer and consumer counts. -/
structure Ring (α : Type) where
  N : Nat
  mem : Nat → α
  P : Nat
  C : Nat

/-- The records a consumer would read, oldest first. -/
def contents {α : Type} (r : Ring α) : List α :=
  (List.range (r.P - r.C)).map (fun j => r.mem ((r.C + j) % r.N))

/-- Producer write of one record into the slot of `P`, then publish. -/
def push1 {α : Type} (r : Ring α) (x : α) : Ring α :=
  { r with mem := fun s => if s = r.P % r.N then x else r.mem s, P := r.P + 1 }

/-- Consumer release of one record. -/
def pop1 {α : Type} (r : Ring α) : Ring α := { r with C := r.C + 1 }

/-- Distinct counts less than `N` apart name distinct slots. -/
theorem slot_ne (N x d : Nat) (hd : 0 < d) (hdN : d < N) : (x + d) % N ≠ x % N := by
  intro h
  have h1 := Nat.sub_mod_eq_zero_of_mod_eq h
  have h2 : x + d - x = d := by omega
  rw [h2, Nat.mod_eq_of_lt hdN] at h1
  omega

/-- A permitted push appends the record to the consumer's view. -/
theorem contents_push1 {α : Type} (r : Ring α) (x : α) (hle : r.C ≤ r.P) (hfree : r.P - r.C < r.N) :
    contents (push1 r x) = contents r ++ [x] := by
  unfold contents push1
  simp only
  have hlen : r.P + 1 - r.C = (r.P - r.C) + 1 := by omega
  rw [hlen, List.range_succ, List.map_append]
  congr 1
  · apply List.map_congr_left
    intro j hj
    rw [List.mem_range] at hj
    have hne := slot_ne r.N (r.C + j) (r.P - (r.C + j)) (by omega) (by omega)
    have heq : r.C + j + (r.P - (r.C + j)) = r.P := by omega
    rw [heq] at hne
    simp only [Ne.symm hne, ite_false]
  · simp only [List.map_cons, List.map_nil]
    have heq : r.C + (r.P - r.C) = r.P := by omega
    rw [heq]
    simp

/-- A permitted release drops the oldest record from the consumer's view. -/
theorem contents_pop1 {α : Type} (r : Ring α) (hne : r.C < r.P) :
    contents r = r.mem (r.C % r.N) :: contents (pop1 r) := by
  unfold contents pop1
  simp only
  have hlen : r.P - r.C = (r.P - (r.C + 1)) + 1 := by omega
  rw [hlen, List.range_succ_eq_map, List.map_cons, List.map_map]
  simp only [Nat.add_zero, List.cons.injEq, true_and]
  apply List.map_congr_left
  intro j _
  simp only [Function.comp]
  have h : r.C + (j + 1) = r.C + 1 + j := by omega
  simp only [Nat.succ_eq_add_one, h]

/-- One ring operation of the FIFO model. -/
inductive FifoOp (α : Type) where
  | push (x : α)
  | pop

/-- Run a trace, collecting the records the consumer read. -/
def runFifo {α : Type} : Ring α → List (FifoOp α) → Ring α × List α
  | r, [] => (r, [])
  | r, .push x :: ops => runFifo (push1 r x) ops
  | r, .pop :: ops =>
    let q := runFifo (pop1 r) ops
    (q.1, r.mem (r.C % r.N) :: q.2)

/-- The records a trace pushes. -/
def pushed {α : Type} : List (FifoOp α) → List α
  | [] => []
  | .push x :: ops => x :: pushed ops
  | .pop :: ops => pushed ops

/-- Every operation of a trace is permitted: a push needs a free slot, a release a published record. -/
def FifoOk {α : Type} : Ring α → List (FifoOp α) → Prop
  | _, [] => True
  | r, .push x :: ops => r.P - r.C < r.N ∧ FifoOk (push1 r x) ops
  | r, .pop :: ops => r.C < r.P ∧ FifoOk (pop1 r) ops

/-- `ring_fifo`: over any permitted trace, the records read, followed by the records still in the ring, are the
records that were in the ring followed by the records pushed, in order. -/
theorem ring_fifo {α : Type} :
    ∀ (ops : List (FifoOp α)) (r : Ring α), r.C ≤ r.P → FifoOk r ops →
      contents r ++ pushed ops = (runFifo r ops).2 ++ contents (runFifo r ops).1 := by
  intro ops
  induction ops with
  | nil => intro r _ _; simp [runFifo, pushed]
  | cons op ops ih =>
    intro r hle hok
    cases op with
    | push x =>
      obtain ⟨hfree, hrest⟩ := hok
      simp only [pushed, runFifo]
      have := ih (push1 r x) (by simp only [push1]; omega) hrest
      rw [← this, contents_push1 r x hle hfree]
      simp
    | pop =>
      obtain ⟨hne, hrest⟩ := hok
      simp only [pushed, runFifo]
      have := ih (pop1 r) (by simp only [pop1]; omega) hrest
      rw [contents_pop1 r hne]
      simp only [List.cons_append]
      rw [this]

/-! ## The drain (design section 5.5)

The drain examines the published prefix `[C, P)` one unit at a time, in a bounded loop. The batch grammar is
an abstract classifier over a window of at most `G` visible records, so these theorems hold for any grammar
and any slot contents. A malformed unit's first slot is skipped and counted; a well-formed unit is in the
future (draining stops), does not fit the remaining budget (draining stops), or applies whole at frame
`max(last, clamp(delta, 0, F - 1))`. -/

/-- The classifier's verdict on the unit starting at a slot. -/
inductive Cls where
  | bad
  | unit (size : Nat) (delta : Int)

/-- Why the drain stopped. -/
inductive Stop where
  | endOfPrefix
  | budget
  | noFit
  | future

/-- An applied unit: its first slot, its size, and the frame it applies at. -/
structure Applied where
  start : Nat
  size : Nat
  frame : Int

/-- The drain's result: applied units, every slot index read, the stop reason, and the final slot index. -/
structure DrainOut where
  applied : List Applied
  reads : List Nat
  stop : Stop
  next : Nat

/-- The slot indexes of the window at `i`: at most `G` records, never past the published prefix end `P`. -/
def window (G P i : Nat) : List Nat := (List.range (min G (P - i))).map (fun j => i + j)

/-- The drain loop with `fuel` steps (the kernel's budget `E` bounds it), budget, and the last applied frame.
A unit whose verdict does not fit its window is treated as malformed. -/
def drainLoop {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    Nat → Nat → Nat → Int → DrainOut
  | 0, i, _, _ => ⟨[], [], .budget, i⟩
  | fuel + 1, i, budget, last =>
    if P ≤ i then ⟨[], [], .endOfPrefix, i⟩
    else if budget = 0 then ⟨[], [], .budget, i⟩
    else
      match cls ((window G P i).map rec) with
      | .bad =>
        let r := drainLoop cls rec G P F fuel (i + 1) (budget - 1) last
        ⟨r.applied, window G P i ++ r.reads, r.stop, r.next⟩
      | .unit size delta =>
        if 0 < size ∧ size ≤ (window G P i).length then
          if F ≤ delta then ⟨[], window G P i, .future, i⟩
          else if budget < size then ⟨[], window G P i, .noFit, i⟩
          else
            let fr := max last (clampInt 0 (F - 1) delta)
            let r := drainLoop cls rec G P F fuel (i + size) (budget - size) fr
            ⟨⟨i, size, fr⟩ :: r.applied, window G P i ++ r.reads, r.stop, r.next⟩
        else
          let r := drainLoop cls rec G P F fuel (i + 1) (budget - 1) last
          ⟨r.applied, window G P i ++ r.reads, r.stop, r.next⟩

/-- Window indexes lie in `[i, P)`. -/
theorem window_bounds (G P i x : Nat) (hx : x ∈ window G P i) : i ≤ x ∧ x < P := by
  unfold window at hx
  rw [List.mem_map] at hx
  obtain ⟨j, hj, hjx⟩ := hx
  rw [List.mem_range] at hj
  have : j < P - i := Nat.lt_of_lt_of_le hj (Nat.min_le_right G (P - i))
  omega

/-- The window's length. -/
theorem window_length (G P i : Nat) : (window G P i).length = min G (P - i) := by
  simp [window]

/-- `drain_within_prefix`: the drain reads only slots inside the published prefix `[C, P)`, whatever their
contents and whatever the grammar. -/
theorem drain_within_prefix {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C budget last, ∀ x ∈ (drainLoop cls rec G P F fuel C budget last).reads, C ≤ x ∧ x < P := by
  intro fuel
  induction fuel with
  | zero => intro C budget last x hx; simp [drainLoop] at hx
  | succ fuel ih =>
    intro C budget last x hx
    by_cases hP : P ≤ C
    · simp [drainLoop, hP] at hx
    · by_cases hb : budget = 0
      · simp [drainLoop, hP, hb] at hx
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          simp [drainLoop, hP, hb, hc] at hx
          rcases hx with hx | hx
          · exact window_bounds G P C x hx
          · have := ih (C + 1) _ _ x hx
            omega
        | unit size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf] at hx
              exact window_bounds G P C x hx
            · by_cases hbs : budget < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at hx
                exact window_bounds G P C x hx
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at hx
                rcases hx with hx | hx
                · exact window_bounds G P C x hx
                · have := ih (C + size) _ _ x hx
                  omega
          · simp [drainLoop, hP, hb, hc, hw] at hx
            rcases hx with hx | hx
            · exact window_bounds G P C x hx
            · have := ih (C + 1) _ _ x hx
              omega

/-- The drain stops only at the end of the prefix, at the budget, or at a well-formed unit (one that does not
fit, or one in the future). -/
def StopOk {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (o : DrainOut) : Prop :=
  match o.stop with
  | .endOfPrefix => P ≤ o.next
  | .budget => True
  | .noFit => ∃ size delta, cls ((window G P o.next).map rec) = .unit size delta ∧
      0 < size ∧ size ≤ (window G P o.next).length
  | .future => ∃ size delta, cls ((window G P o.next).map rec) = .unit size delta ∧
      0 < size ∧ size ≤ (window G P o.next).length

/-- `malformed_skipped`: every malformed unit is skipped one slot at a time, so the drain stops only at the end
of the published prefix (including an empty one), at the budget, at a group that does not fit, or at a
well-formed future unit, never at a malformed unit. -/
theorem malformed_skipped {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C budget last, StopOk cls rec G P (drainLoop cls rec G P F fuel C budget last) := by
  intro fuel
  induction fuel with
  | zero => intro C budget last; simp [drainLoop, StopOk]
  | succ fuel ih =>
    intro C budget last
    by_cases hP : P ≤ C
    · simp [drainLoop, hP, StopOk]
    · by_cases hb : budget = 0
      · simp [drainLoop, hP, hb, StopOk]
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          have := ih (C + 1) (budget - 1) last
          simp [drainLoop, hP, hb, hc]
          exact this
        | unit size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf, StopOk]
            · by_cases hbs : budget < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs, StopOk]
              · have := ih (C + size) (budget - size) (max last (clampInt 0 (F - 1) delta))
                simp [drainLoop, hP, hb, hc, hw, hf, hbs]
                exact this
          · have := ih (C + 1) (budget - 1) last
            simp [drainLoop, hP, hb, hc, hw]
            exact this

/-- An applied unit was validated whole before it applied. -/
def WholeUnit {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (a : Applied) : Prop :=
  ∃ delta, cls ((window G P a.start).map rec) = .unit a.size delta ∧ 0 < a.size ∧ a.start + a.size ≤ P

/-- `group_atomic`: a unit's effects apply only after the whole unit validates: every applied unit is a
well-formed unit that lies entirely inside the published prefix, applied as one transaction. -/
theorem group_atomic {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C budget last, ∀ a ∈ (drainLoop cls rec G P F fuel C budget last).applied,
      WholeUnit cls rec G P a := by
  intro fuel
  induction fuel with
  | zero => intro C budget last a ha; simp [drainLoop] at ha
  | succ fuel ih =>
    intro C budget last a ha
    by_cases hP : P ≤ C
    · simp [drainLoop, hP] at ha
    · by_cases hb : budget = 0
      · simp [drainLoop, hP, hb] at ha
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          simp [drainLoop, hP, hb, hc] at ha
          exact ih (C + 1) (budget - 1) last a ha
        | unit size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf] at ha
            · by_cases hbs : budget < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at ha
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at ha
                rcases ha with ha | ha
                · subst ha
                  refine ⟨delta, hc, hw.1, ?_⟩
                  have := hw.2
                  rw [window_length] at this
                  simp only
                  omega
                · exact ih (C + size) _ _ a ha
          · simp [drainLoop, hP, hb, hc, hw] at ha
            exact ih (C + 1) (budget - 1) last a ha

/-- `applied_frames_monotone`: applied frames never decrease, start no earlier than the previous call's last
applied frame, and stay in `[0, F - 1]` when that frame does. -/
theorem applied_frames_monotone {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C budget last,
      (∀ a ∈ (drainLoop cls rec G P F fuel C budget last).applied, last ≤ a.frame) ∧
      ((drainLoop cls rec G P F fuel C budget last).applied.Pairwise (fun a b => a.frame ≤ b.frame)) ∧
      (0 ≤ last → last ≤ F - 1 →
        ∀ a ∈ (drainLoop cls rec G P F fuel C budget last).applied, 0 ≤ a.frame ∧ a.frame ≤ F - 1) := by
  intro fuel
  induction fuel with
  | zero => intro C budget last; simp [drainLoop]
  | succ fuel ih =>
    intro C budget last
    by_cases hP : P ≤ C
    · simp [drainLoop, hP]
    · by_cases hb : budget = 0
      · simp [drainLoop, hP, hb]
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          have := ih (C + 1) (budget - 1) last
          simp [drainLoop, hP, hb, hc]
          exact this
        | unit size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf]
            · by_cases hbs : budget < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs]
              · obtain ⟨h1, h2, h3⟩ := ih (C + size) (budget - size) (max last (clampInt 0 (F - 1) delta))
                have heq : drainLoop cls rec G P F (fuel + 1) C budget last =
                    ⟨⟨C, size, max last (clampInt 0 (F - 1) delta)⟩ ::
                        (drainLoop cls rec G P F fuel (C + size) (budget - size)
                          (max last (clampInt 0 (F - 1) delta))).applied,
                      window G P C ++ (drainLoop cls rec G P F fuel (C + size) (budget - size)
                          (max last (clampInt 0 (F - 1) delta))).reads,
                      (drainLoop cls rec G P F fuel (C + size) (budget - size)
                          (max last (clampInt 0 (F - 1) delta))).stop,
                      (drainLoop cls rec G P F fuel (C + size) (budget - size)
                          (max last (clampInt 0 (F - 1) delta))).next⟩ := by
                  simp [drainLoop, hP, hb, hc, hw, hf, hbs]
                rw [heq]
                refine ⟨?_, ?_, ?_⟩
                · intro a ha
                  simp only [List.mem_cons] at ha
                  rcases ha with ha | ha
                  · subst ha
                    simp only
                    omega
                  · have := h1 a ha
                    omega
                · rw [List.pairwise_cons]
                  exact ⟨fun a ha => h1 a ha, h2⟩
                · intro h0 hl a ha
                  have hcl : 0 ≤ clampInt 0 (F - 1) delta ∧ clampInt 0 (F - 1) delta ≤ F - 1 := by
                    unfold clampInt
                    split <;> (try split) <;> omega
                  simp only [List.mem_cons] at ha
                  rcases ha with ha | ha
                  · subst ha
                    simp only
                    omega
                  · exact h3 (by omega) (by omega) a ha
          · have := ih (C + 1) (budget - 1) last
            simp [drainLoop, hP, hb, hc, hw]
            exact this

end AdspCertificates

-- Axiom audit: one report for every theorem above.
#print axioms AdspCertificates.bmod_of_inR
#print axioms AdspCertificates.toInt_ofInt_of_inR
#print axioms AdspCertificates.mask_toNat
#print axioms AdspCertificates.mask_range
#print axioms AdspCertificates.clamp_range
#print axioms AdspCertificates.exact_eval_eq_word_eval
#print axioms AdspCertificates.sum_le_length_mul
#print axioms AdspCertificates.cost_le_bound
#print axioms AdspCertificates.foldl_min_le
#print axioms AdspCertificates.foldl_min_mem
#print axioms AdspCertificates.nextEnd_bounds
#print axioms AdspCertificates.nextEnd_mem
#print axioms AdspCertificates.nextEnd_min
#print axioms AdspCertificates.segsAux_covers
#print axioms AdspCertificates.filter_length_mono
#print axioms AdspCertificates.filter_length_lt
#print axioms AdspCertificates.cutsAfter_shrink
#print axioms AdspCertificates.segsAux_length
#print axioms AdspCertificates.segsAux_starts
#print axioms AdspCertificates.segsAux_cut_starts
#print axioms AdspCertificates.segments_partition
#print axioms AdspCertificates.periodicCuts_mem
#print axioms AdspCertificates.periodicCuts_length
#print axioms AdspCertificates.blocks_partition
#print axioms AdspCertificates.periodic_total_le
#print axioms AdspCertificates.segments_count_le
#print axioms AdspCertificates.cost_segments_le
#print axioms AdspCertificates.cost_blocks_le
#print axioms AdspCertificates.runCall_pos
#print axioms AdspCertificates.runCall_add
#print axioms AdspCertificates.runCall_congr
#print axioms AdspCertificates.filter_append_outside
#print axioms AdspCertificates.filter_append_outside_left
#print axioms AdspCertificates.split_invariant
#print axioms AdspCertificates.split_invariant_seq
#print axioms AdspCertificates.ring_wrap_ok
#print axioms AdspCertificates.occ_push
#print axioms AdspCertificates.occ_pop
#print axioms AdspCertificates.ring_no_overflow
#print axioms AdspCertificates.when_delta_ok
#print axioms AdspCertificates.slot_ne
#print axioms AdspCertificates.contents_push1
#print axioms AdspCertificates.contents_pop1
#print axioms AdspCertificates.ring_fifo
#print axioms AdspCertificates.window_bounds
#print axioms AdspCertificates.window_length
#print axioms AdspCertificates.drain_within_prefix
#print axioms AdspCertificates.malformed_skipped
#print axioms AdspCertificates.group_atomic
#print axioms AdspCertificates.applied_frames_monotone
