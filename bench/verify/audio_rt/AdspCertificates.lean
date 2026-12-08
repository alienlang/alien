-- GENERATED FILE, do not edit. audio_rt.cert (lib/audio_rt/cert.aln) renders it from
-- bench/verify/audio_rt/AdspModel.lean.in and the checked-in kernels; regenerate it with
-- bench/verify/audio_rt/gen_certs.aln --write.

/-
  Shared Lean 4 model of the audio_rt scheduler template, index grammar, cost rules, ring protocol, and drain
  (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.4, 5.5, 6.2, 6.3, and 6.4). This is the hand-written source of
  bench/verify/audio_rt/AdspCertificates.lean: `audio_rt.cert` copies it verbatim, appends the theorems of every
  checked-in kernel, and adds a `#print axioms` line for every theorem. Init-only: no import.

  Limits, as section 6.4 states them: these theorems cover the shared templates over abstract steps. That a
  concrete kernel instantiates the templates with its own steps, that its packed execution equals frame-by-frame
  execution, and that its emitted code matches the IR are checker facts and audits, not theorems here. The
  segment-count theorem bounds the segments of a call's cut list; that the dynamic template's segment ends form
  that cut list is shown one segment at a time (`segLen_props`), not yet over a whole call. The grammar enters
  only as a predicate the classifier must be sound for, and the ring model is sequential.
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

/-- Every node is well formed, modular operands included: mask widths at most 30, and clamp bounds in the signed
32-bit range with `lo ≤ hi`. -/
def GrammarOk : IExpr → Prop
  | .const _ => True
  | .var _ => True
  | .add a b => GrammarOk a ∧ GrammarOk b
  | .mulc _ a => GrammarOk a
  | .mask k a => k ≤ 30 ∧ GrammarOk a
  | .clampS lo hi a => InR lo ∧ InR hi ∧ lo ≤ hi ∧ GrammarOk a

/-- The checker's obligation: every exact node lies in the signed 32-bit range, and every modular node is well
formed (its operand may wrap freely). -/
def AllInRange (env : Nat → Int) : IExpr → Prop
  | .const c => InR c
  | .var i => InR (env i)
  | .add a b => AllInRange env a ∧ AllInRange env b ∧ InR (exactEval env a + exactEval env b)
  | .mulc c a => InR c ∧ AllInRange env a ∧ InR (c * exactEval env a)
  | .mask k a => k ≤ 30 ∧ GrammarOk a
  | .clampS lo hi a => InR lo ∧ InR hi ∧ lo ≤ hi ∧ GrammarOk a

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
    obtain ⟨hlo, hhi, hle, _⟩ := h
    simp only [wordEval, exactEval]
    apply toInt_ofInt_of_inR
    have hc := clamp_range lo hi (wordEval env a).toInt hle
    unfold InR at hlo hhi ⊢
    omega

/-- `modular_range`: a well-formed modular node lies in its declared range in every environment: `mask k e` in
`[0, 2^k - 1]` and `clamp_s lo hi e` in `[lo, hi]`, however its operand wraps. -/
theorem modular_range (env : Nat → Int) (k : Nat) (lo hi : Int) (a : IExpr) :
    (k ≤ 30 → 0 ≤ exactEval env (.mask k a) ∧ exactEval env (.mask k a) ≤ 2 ^ k - 1) ∧
    (lo ≤ hi → lo ≤ exactEval env (.clampS lo hi a) ∧ exactEval env (.clampS lo hi a) ≤ hi) := by
  refine ⟨fun hk => ?_, fun hle => ?_⟩
  · exact mask_range k hk (wordEval env a)
  · exact clamp_range lo hi (wordEval env a).toInt hle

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

/-! ### Spaced boundary sources: crossfade ends

A crossfade starts at an accepted bank group's frame, or at the end of the previous fade when a bank is pending,
and lasts `L` frames, so consecutive fade ends of one filter are at least `L` frames apart; an in-flight fade at
call entry can end at any frame. -/

/-- Cuts in increasing order, the first at least `lo`, consecutive ones at least `L` apart. -/
def Spaced (L : Nat) : Nat → List Nat → Prop
  | _, [] => True
  | lo, c :: cs => lo ≤ c ∧ Spaced L (c + L) cs

/-- Spaced cuts up to `F` number at most `(F + L - lo) / L`, in multiplied form. -/
theorem spaced_mul_le (L F : Nat) :
    ∀ (cs : List Nat) (lo : Nat), Spaced L lo cs → (∀ c ∈ cs, c ≤ F) → cs.length * L ≤ F + L - lo := by
  intro cs
  induction cs with
  | nil => intro lo _ _; simp
  | cons c rest ih =>
    intro lo h hF
    obtain ⟨h1, h2⟩ := h
    have hc := hF c List.mem_cons_self
    have hr := ih (c + L) h2 (fun x hx => hF x (List.mem_cons_of_mem c hx))
    simp only [List.length_cons, Nat.succ_mul]
    omega

/-- `spaced_count_le`: the fade ends of one filter in a call of `F` frames number at most `(F + L - 1) / L`. -/
theorem spaced_count_le (L F : Nat) (hL : 0 < L) (cs : List Nat) (h : Spaced L 1 cs) (hF : ∀ c ∈ cs, c ≤ F) :
    cs.length ≤ (F + L - 1) / L := by
  have hm := spaced_mul_le L F cs 1 h hF
  exact (Nat.le_div_iff_mul_le hL).mpr hm

/-- All boundary cuts of a call: the admitted event frames, the completions of every periodic source given as
`(period, count)` pairs, and the fade ends of every crossfaded filter given as `(length, ends)` pairs. -/
def allCuts (ev : List Nat) (srcs : List (Nat × Nat)) (fls : List (Nat × List Nat)) (F : Nat) : List Nat :=
  ev ++ (srcs.map (fun bf => periodicCuts bf.1 bf.2 F)).flatten ++ (fls.map (·.2)).flatten

/-- The design's per-source charge `(F + B - 1) / B + 1`, summed over periodic sources. -/
def srcBound (srcs : List (Nat × Nat)) (F : Nat) : Nat :=
  (srcs.map (fun bf => (F + bf.1 - 1) / bf.1 + 1)).sum

/-- The design's per-filter charge `(F + L - 1) / L + 1`, summed over crossfaded filters. -/
def fadeBound (fls : List (Nat × List Nat)) (F : Nat) : Nat :=
  (fls.map (fun lf => (F + lf.1 - 1) / lf.1 + 1)).sum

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

/-- The crossfaded filters contribute at most their design charge in cuts. -/
theorem fade_total_le (fls : List (Nat × List Nat)) (F : Nat)
    (hfl : ∀ lf ∈ fls, 0 < lf.1 ∧ Spaced lf.1 1 lf.2 ∧ ∀ c ∈ lf.2, c ≤ F) :
    ((fls.map (·.2)).flatten).length ≤ fadeBound fls F := by
  induction fls with
  | nil => simp [fadeBound]
  | cons lf rest ih =>
    obtain ⟨h0, h1, h2⟩ := hfl lf List.mem_cons_self
    have hc := spaced_count_le lf.1 F h0 lf.2 h1 h2
    have hr := ih (fun x hx => hfl x (List.mem_cons_of_mem lf hx))
    simp only [List.map_cons, List.flatten_cons, List.length_append, fadeBound, List.sum_cons] at hr ⊢
    omega

/-- `segments_count_le`: a call has at most `E + 1 + Σ_b ((F + B_b - 1) / B_b + 1) + Σ_f ((F + L_f - 1) / L_f + 1)`
segments (design section 6.3), when at most `E` event frames are admitted, over its periodic sources (block
nodes and control ticks) and its crossfaded filters. -/
theorem segments_count_le (ev : List Nat) (E : Nat) (srcs : List (Nat × Nat)) (fls : List (Nat × List Nat))
    (F : Nat) (hev : ev.length ≤ E) (hsrc : ∀ bf ∈ srcs, 0 < bf.1 ∧ bf.2 < bf.1)
    (hfl : ∀ lf ∈ fls, 0 < lf.1 ∧ Spaced lf.1 1 lf.2 ∧ ∀ c ∈ lf.2, c ≤ F) :
    (segments (allCuts ev srcs fls F) F).length ≤ E + 1 + srcBound srcs F + fadeBound fls F := by
  have h1 := (segments_partition (allCuts ev srcs fls F) F).2.2.2
  have h2 := periodic_total_le srcs F hsrc
  have h3 := fade_total_le fls F hfl
  unfold allCuts at h1 ⊢
  rw [List.length_append, List.length_append] at h1
  omega

/-! ### Segment-loop cost (design section 6.3)

The template's segment loop, as a program: for each segment, the per-segment work `kseg` (event application,
block and control steps, crossfade steps), then a counted loop over the segment's frames of the fused frame body
`body`. -/

/-- The segment loop over `segs`, as a program of the cost model. -/
def segProg (kseg body : Prog) : List (Nat × Nat) → Prog
  | [] => .prim
  | sl :: rest => .chain (.chain kseg (.counted sl.2 body)) (segProg kseg body rest)

/-- The static bound of the segment loop: per-frame and per-segment charges. -/
theorem segProg_bound (kseg body : Prog) :
    ∀ segs, staticBound (segProg kseg body segs) =
      (staticBound body + 1) * (segs.map (·.2)).sum + (staticBound kseg + 1) * segs.length + 1 := by
  intro segs
  induction segs with
  | nil => simp [segProg, staticBound]
  | cons sl rest ih =>
    simp only [segProg, staticBound, ih, List.map_cons, List.sum_cons, List.length_cons]
    have e1 : (staticBound kseg + 1) * (rest.length + 1) =
        (staticBound kseg + 1) * rest.length + (staticBound kseg + 1) := Nat.mul_succ _ _
    have e2 : sl.2 * (staticBound body + 1) = (staticBound body + 1) * sl.2 := Nat.mul_comm _ _
    have e3 : (staticBound body + 1) * (sl.2 + (rest.map (·.2)).sum) =
        (staticBound body + 1) * sl.2 + (staticBound body + 1) * (rest.map (·.2)).sum := Nat.mul_add _ _ _
    omega

/-- Covering segments' lengths sum to the frames they cover. -/
theorem covers_sum : ∀ (segs : List (Nat × Nat)) (p F : Nat), Covers p F segs → p + (segs.map (·.2)).sum = F := by
  intro segs
  induction segs with
  | nil => intro p F h; simp only [Covers] at h; simp [h]
  | cons sl rest ih =>
    intro p F h
    obtain ⟨_, _, h3⟩ := h
    have := ih (p + sl.2) F h3
    simp only [List.map_cons, List.sum_cons]
    omega

/-- `cost_segments_le`: every execution of a call's segment loop, whatever its arms and early exits, costs at
most `A_seg * F + K_seg * (E + 1 + Σ_b ... + Σ_f ...) + 1`, with `A_seg = bound body + 1` and
`K_seg = bound kseg + 1` taken from the cost semantics. -/
theorem cost_segments_le (kseg body : Prog) (ev : List Nat) (E : Nat) (srcs : List (Nat × Nat))
    (fls : List (Nat × List Nat)) (F c : Nat) (hev : ev.length ≤ E) (hsrc : ∀ bf ∈ srcs, 0 < bf.1 ∧ bf.2 < bf.1)
    (hfl : ∀ lf ∈ fls, 0 < lf.1 ∧ Spaced lf.1 1 lf.2 ∧ ∀ c ∈ lf.2, c ≤ F)
    (hrun : Runs (segProg kseg body (segments (allCuts ev srcs fls F) F)) c) :
    c ≤ (staticBound body + 1) * F + (staticBound kseg + 1) * (E + 1 + srcBound srcs F + fadeBound fls F) + 1 := by
  have h1 := cost_le_bound hrun
  rw [segProg_bound] at h1
  have hcov := (segments_partition (allCuts ev srcs fls F) F).1
  have hsum := covers_sum _ 0 F hcov
  have hcnt := segments_count_le ev E srcs fls F hev hsrc hfl
  rw [Nat.zero_add] at hsum
  rw [hsum] at h1
  have := Nat.mul_le_mul_left (staticBound kseg + 1) hcnt
  omega

/-- `cost_blocks_le`: the block (or control) steps a node runs in a call, each an execution of its step
program, cost at most `((F + B - 1) / B + 1) * bound step` together, however many share a boundary. -/
theorem cost_blocks_le (B f F : Nat) (hB : 0 < B) (hf : f < B) (step : Prog) (cs : List Nat)
    (hlen : cs.length = (periodicCuts B f F).length) (hrun : ∀ c ∈ cs, Runs step c) :
    cs.sum ≤ ((F + B - 1) / B + 1) * staticBound step := by
  have h1 := sum_le_length_mul cs (staticBound step) (fun c hc => cost_le_bound (hrun c hc))
  have h2 := (blocks_partition B f F hB hf).2.2.2
  rw [hlen] at h1
  have := Nat.mul_le_mul_right (staticBound step) h2
  omega

/-! ## The scheduler template (design section 5.4)

The template over abstract steps, one frame at a time. A frame at absolute position `p` applies the admitted
events stamped `p` in order (an event step may start crossfades: an idle fade starts, a running one gets a
pending bank), runs the fused frame steps (which see every running fade's progress, the crossfade mix), then
advances the scheduler counters (phase 1) and runs what is due at the boundary after the frame (phase 2): every
fade that reaches its length retires its old instance and promotes a pending bank, then every block or control
source that completes runs its step over the frames the scheduler buffered for it. Steps are arbitrary functions
of their inputs and never see positions, segments, or calls. Positions are absolute stream frames; the emitted
code keeps them modulo `2^32` and compares them only through `when_delta_ok`. -/

/-- A block or control source: its period, and its step over the frames the scheduler buffered. -/
structure Periodic (σ In : Type) where
  period : Nat
  step : σ → List In → σ

/-- A crossfaded filter: its fade length, and the retirement step that runs when a fade ends. -/
structure Fade (σ : Type) where
  len : Nat
  retire : σ → σ

/-- The abstract kernel. -/
structure Kernel (σ In Out Ev : Type) where
  frame : σ → In → List (Option Nat) → σ × Out
  event : σ → Ev → σ × List Bool
  periodic : List (Periodic σ In)
  fades : List (Fade σ)

/-- A periodic source's scheduler state: its fill counter and its buffer. -/
structure PState (In : Type) where
  ctr : Nat
  buf : List In

/-- A fade's scheduler state: running, progress, and a pending bank. -/
structure FState where
  active : Bool
  prog : Nat
  pending : Bool

/-- Scheduler state: DSP state, absolute position, and the per-source and per-fade scheduler counters. -/
structure Sched (σ In : Type) where
  dsp : σ
  pos : Nat
  ps : List (PState In)
  fs : List FState

/-- Start the fades an event requests: an idle fade starts at progress 0, a running one gets a pending bank. -/
def startFades : List Bool → List FState → List FState
  | b :: bs, f :: fs =>
    (if b then (if f.active then { f with pending := true } else { active := true, prog := 0, pending := false })
     else f) :: startFades bs fs
  | _, fs => fs

/-- Apply the admitted events stamped exactly at the scheduler's position, in admission order. -/
def applyAt {σ In Ev : Type} (ev : σ → Ev → σ × List Bool) (evs : List (Nat × Ev)) (st : Sched σ In) :
    Sched σ In :=
  let r := (evs.filter (fun e => decide (e.1 = st.pos))).foldl
    (fun acc e => let x := ev acc.1 e.2; (x.1, startFades x.2 acc.2)) (st.dsp, st.fs)
  { st with dsp := r.1, fs := r.2 }

/-- The progress of every fade, as the crossfade mix sees it. -/
def progs (fs : List FState) : List (Option Nat) := fs.map (fun f => if f.active then some f.prog else none)

/-- Phase 1 for fades: every running fade advances one frame. -/
def advFades (fs : List FState) : List FState :=
  fs.map (fun f => if f.active then { f with prog := f.prog + 1 } else f)

/-- Phase 1 for periodic sources: every counter advances and every buffer takes the frame's input. -/
def advPeriodic {In : Type} (x : In) (ps : List (PState In)) : List (PState In) :=
  ps.map (fun p => { ctr := p.ctr + 1, buf := p.buf ++ [x] })

/-- Phase 2 for fades: a running fade at its length retires and promotes a pending bank. -/
def dueFades {σ : Type} : List (Fade σ) → List FState → σ → σ × List FState
  | fd :: fds, f :: fs, s =>
    let hit := f.active && decide (f.prog = fd.len)
    let s1 := if hit then fd.retire s else s
    let f1 : FState := if hit then { active := f.pending, prog := 0, pending := false } else f
    let r := dueFades fds fs s1
    (r.1, f1 :: r.2)
  | _, fs, s => (s, fs)

/-- Phase 2 for periodic sources: a source whose counter reached its period runs its step over its buffer. -/
def duePeriodic {σ In : Type} : List (Periodic σ In) → List (PState In) → σ → σ × List (PState In)
  | src :: srcs, p :: ps, s =>
    let hit := decide (p.ctr = src.period)
    let s1 := if hit then src.step s p.buf else s
    let p1 : PState In := if hit then { ctr := 0, buf := [] } else p
    let r := duePeriodic srcs ps s1
    (r.1, p1 :: r.2)
  | _, ps, s => (s, ps)

/-- Phase 2: fade ends first, then block and control completions. -/
def phase2 {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (st : Sched σ In) : Sched σ In :=
  let f := dueFades k.fades st.fs st.dsp
  let p := duePeriodic k.periodic st.ps f.1
  { st with dsp := p.1, ps := p.2, fs := f.2 }

/-- The frame steps and phase 1 at the current position, without events or phase 2. -/
def quiet1 {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) (st : Sched σ In) :
    Sched σ In × Out :=
  let r := k.frame st.dsp (inp st.pos) (progs st.fs)
  ({ dsp := r.1, pos := st.pos + 1, ps := advPeriodic (inp st.pos) st.ps, fs := advFades st.fs }, r.2)

/-- One frame of the template. -/
def frameAt {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (st : Sched σ In) : Sched σ In × Out :=
  let r := quiet1 k inp (applyAt k.event evs st)
  (phase2 k r.1, r.2)

/-- A call over `n` frames with its admitted events; inputs are indexed by absolute position. -/
def runCall {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    Nat → Sched σ In → Sched σ In × List Out
  | 0, st => (st, [])
  | n + 1, st =>
    let r := frameAt k evs inp st
    let q := runCall k evs inp n r.1
    (q.1, r.2 :: q.2)

/-- A frame advances the position by one. -/
theorem frameAt_pos {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (st : Sched σ In) : (frameAt k evs inp st).1.pos = st.pos + 1 := by
  simp [frameAt, phase2, quiet1, applyAt]

/-- Each frame advances the position by one. -/
theorem runCall_pos {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    ∀ n (st : Sched σ In), (runCall k evs inp n st).1.pos = st.pos + n := by
  intro n
  induction n with
  | zero => intro st; rfl
  | succ n ih =>
    intro st
    simp only [runCall]
    rw [ih, frameAt_pos]
    omega

/-- Running `a + b` frames is running `a` frames and then `b` frames with the same admitted events. -/
theorem runCall_add {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In) :
    ∀ a b (st : Sched σ In), runCall k evs inp (a + b) st =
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
    ∀ n (st : Sched σ In), (∀ p, st.pos ≤ p → p < st.pos + n →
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
    rw [frameAt_pos] at hp1 hp2
    exact h p (by omega) (by omega)

/-- Events stamped elsewhere do not change what a filter at `p` sees. -/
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
scheduler state (DSP state, position, every fill counter and block buffer, and every fade's progress and
pending bank) and the same outputs as a call over `a` frames admitting `e1` followed by a call over `b` frames
admitting `e2`, when each call's events are on time. -/
theorem split_invariant {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In)
    (e1 e2 : List (Nat × Ev)) (a b : Nat) (st : Sched σ In)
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
    List (Nat × List (Nat × Ev)) → Sched σ In → Sched σ In × List Out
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
    ∀ (cs : List (Nat × List (Nat × Ev))) (st : Sched σ In), AllOnTime st.pos cs →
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

/-! ### Segmented execution

The emitted template does not test boundaries frame by frame. At the start of a segment it applies the events
stamped there, computes the segment length (the frames to the call's stop position, to the next stamped event,
to the next completion of every source, and to the end of every running fade, whichever is nearest), runs that
many frames of frame steps and phase 1 only, and then runs phase 2 once. `runSeg_eq_runCall` proves this equals
frame-at-a-time execution. -/

/-- `n` quiet frames: frame steps and phase 1 only. -/
def quietRun {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) :
    Nat → Sched σ In → Sched σ In × List Out
  | 0, st => (st, [])
  | n + 1, st =>
    let r := quiet1 k inp st
    let q := quietRun k inp n r.1
    (q.1, r.2 :: q.2)

/-- The frames to the nearest completion of a periodic source, at most `cap`. -/
def minDue {σ In : Type} : List (Periodic σ In) → List (PState In) → Nat → Nat
  | s :: ss, p :: pp, cap => min (s.period - p.ctr) (minDue ss pp cap)
  | _, _, cap => cap

/-- The frames to the nearest end of a running fade, at most `cap`. -/
def minFade {σ : Type} : List (Fade σ) → List FState → Nat → Nat
  | fd :: fds, f :: fs, cap => if f.active then min (fd.len - f.prog) (minFade fds fs cap) else minFade fds fs cap
  | _, _, cap => cap

/-- The frames to the nearest event stamped strictly after `q`, at most `cap`. -/
def nextStamp {Ev : Type} (evs : List (Nat × Ev)) (q cap : Nat) : Nat :=
  evs.foldl (fun m e => if q < e.1 ∧ e.1 - q < m then e.1 - q else m) cap

/-- The template's segment length at a state whose segment-start events are applied. -/
def segLen {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (stop : Nat)
    (st : Sched σ In) : Nat :=
  min (nextStamp evs st.pos (stop - st.pos))
    (min (minDue k.periodic st.ps (stop - st.pos)) (minFade k.fades st.fs (stop - st.pos)))

/-- The segmented template up to absolute position `stop`, with `fuel` segments available. -/
def runSeg {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (stop : Nat) : Nat → Sched σ In → Sched σ In × List Out
  | 0, st => (st, [])
  | fuel + 1, st =>
    if st.pos < stop then
      let st1 := applyAt k.event evs st
      let r := quietRun k inp (segLen k evs stop st1) st1
      let q := runSeg k evs inp stop fuel (phase2 k r.1)
      (q.1, r.2 ++ q.2)
    else (st, [])

/-- Every source has room for `m` more frames before it completes. -/
def RoomP {σ In : Type} : List (Periodic σ In) → List (PState In) → Nat → Prop
  | s :: ss, p :: pp, m => p.ctr + m ≤ s.period ∧ RoomP ss pp m
  | _, _, _ => True

/-- Every running fade has room for `m` more frames before it ends. -/
def RoomF {σ : Type} : List (Fade σ) → List FState → Nat → Prop
  | fd :: fds, f :: fs, m => (f.active = true → f.prog + m ≤ fd.len) ∧ RoomF fds fs m
  | _, _, _ => True

/-- No admitted event is stamped in `[a, b)`. -/
def NoStamp {Ev : Type} (evs : List (Nat × Ev)) (a b : Nat) : Prop := ∀ e ∈ evs, ¬ (a ≤ e.1 ∧ e.1 < b)

/-- With no event stamped at the current position, applying events changes nothing. -/
theorem applyAt_none {σ In Ev : Type} (ev : σ → Ev → σ × List Bool) (evs : List (Nat × Ev))
    (st : Sched σ In) (h : ∀ e ∈ evs, e.1 ≠ st.pos) : applyAt ev evs st = st := by
  have hf : evs.filter (fun e => decide (e.1 = st.pos)) = [] := by
    rw [List.filter_eq_nil_iff]
    intro e he
    simp only [decide_eq_true_eq]
    exact h e he
  simp [applyAt, hf]

/-- Sources that have not reached their period are not due. -/
theorem duePeriodic_id {σ In : Type} :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (s : σ), RoomP srcs ps 1 →
      duePeriodic srcs ps s = (s, ps) := by
  intro srcs
  induction srcs with
  | nil => intro ps s _; cases ps <;> rfl
  | cons src srcs ih =>
    intro ps s hroom
    cases ps with
    | nil => rfl
    | cons p pp =>
      obtain ⟨h1, h2⟩ := hroom
      have hne : ¬ (p.ctr = src.period) := by omega
      simp [duePeriodic, hne, ih pp s h2]

/-- Fades that have not reached their length are not due. -/
theorem dueFades_id {σ : Type} :
    ∀ (fds : List (Fade σ)) (fs : List FState) (s : σ), RoomF fds fs 1 → dueFades fds fs s = (s, fs) := by
  intro fds
  induction fds with
  | nil => intro fs s _; cases fs <;> rfl
  | cons fd fds ih =>
    intro fs s hroom
    cases fs with
    | nil => rfl
    | cons f ff =>
      obtain ⟨h1, h2⟩ := hroom
      by_cases ha : f.active = true
      · have := h1 ha
        have hne : ¬ (f.prog = fd.len) := by omega
        simp [dueFades, ha, hne, ih ff s h2]
      · simp [dueFades, ha, ih ff s h2]

/-- Phase 2 changes nothing when nothing is due. -/
theorem phase2_id {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (st : Sched σ In)
    (hp : RoomP k.periodic st.ps 1) (hf : RoomF k.fades st.fs 1) : phase2 k st = st := by
  simp [phase2, dueFades_id k.fades st.fs st.dsp hf, duePeriodic_id k.periodic st.ps st.dsp hp]

/-- Room shrinks by one frame as counters advance. -/
theorem roomP_adv {σ In : Type} (x : In) :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (m : Nat), RoomP srcs ps (m + 1) →
      RoomP srcs (advPeriodic x ps) m := by
  intro srcs
  induction srcs with
  | nil => intro ps m _; cases ps <;> trivial
  | cons src srcs ih =>
    intro ps m h
    cases ps with
    | nil => trivial
    | cons p pp =>
      obtain ⟨h1, h2⟩ := h
      simp only [advPeriodic, List.map_cons] at ih ⊢
      exact ⟨by simp only; omega, ih pp m h2⟩

/-- Room shrinks by one frame as fades advance. -/
theorem roomF_adv {σ : Type} :
    ∀ (fds : List (Fade σ)) (fs : List FState) (m : Nat), RoomF fds fs (m + 1) → RoomF fds (advFades fs) m := by
  intro fds
  induction fds with
  | nil => intro fs m _; cases fs <;> trivial
  | cons fd fds ih =>
    intro fs m h
    cases fs with
    | nil => trivial
    | cons f ff =>
      obtain ⟨h1, h2⟩ := h
      simp only [advFades, List.map_cons] at ih ⊢
      refine ⟨?_, ih ff m h2⟩
      by_cases ha : f.active = true
      · intro _
        simp only [ha, ite_true]
        have := h1 ha
        omega
      · intro hc
        simp [ha] at hc

/-- Room for `m` frames gives room for fewer. -/
theorem roomP_mono {σ In : Type} :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (a b : Nat), a ≤ b → RoomP srcs ps b →
      RoomP srcs ps a := by
  intro srcs
  induction srcs with
  | nil => intro ps a b _ _; cases ps <;> trivial
  | cons src srcs ih =>
    intro ps a b hab h
    cases ps with
    | nil => trivial
    | cons p pp =>
      obtain ⟨h1, h2⟩ := h
      exact ⟨by omega, ih pp a b hab h2⟩

/-- Room for `m` frames gives room for fewer (fades). -/
theorem roomF_mono {σ : Type} :
    ∀ (fds : List (Fade σ)) (fs : List FState) (a b : Nat), a ≤ b → RoomF fds fs b → RoomF fds fs a := by
  intro fds
  induction fds with
  | nil => intro fs a b _ _; cases fs <;> trivial
  | cons fd fds ih =>
    intro fs a b hab h
    cases fs with
    | nil => trivial
    | cons f ff =>
      obtain ⟨h1, h2⟩ := h
      exact ⟨fun ha => by have := h1 ha; omega, ih ff a b hab h2⟩

/-- Applying events keeps the position and the periodic sources. -/
theorem applyAt_pos_ps {σ In Ev : Type} (ev : σ → Ev → σ × List Bool) (evs : List (Nat × Ev))
    (st : Sched σ In) : (applyAt ev evs st).pos = st.pos ∧ (applyAt ev evs st).ps = st.ps := by
  simp [applyAt]

/-- One more frame of a call. -/
theorem runCall_succ {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (n : Nat) (st : Sched σ In) :
    runCall k evs inp (n + 1) st =
      ((runCall k evs inp n (frameAt k evs inp st).1).1,
       (frameAt k evs inp st).2 :: (runCall k evs inp n (frameAt k evs inp st).1).2) := rfl

/-- One more quiet frame. -/
theorem quietRun_succ {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) (n : Nat)
    (st : Sched σ In) :
    quietRun k inp (n + 1) st =
      ((quietRun k inp n (quiet1 k inp st).1).1, (quiet1 k inp st).2 :: (quietRun k inp n (quiet1 k inp st).1).2) :=
  rfl

/-- Inside a segment, frame-at-a-time execution is quiet frames followed by one phase 2: no event is stamped
after the segment start, and no source or fade comes due before the segment's last frame. -/
theorem runCall_quiet {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev))
    (inp : Nat → In) :
    ∀ m (st : Sched σ In), 1 ≤ m → NoStamp evs (st.pos + 1) (st.pos + m) →
      RoomP k.periodic (applyAt k.event evs st).ps m → RoomF k.fades (applyAt k.event evs st).fs m →
      runCall k evs inp m st =
        (phase2 k (quietRun k inp m (applyAt k.event evs st)).1,
         (quietRun k inp m (applyAt k.event evs st)).2) := by
  intro m
  induction m with
  | zero => intro st h; omega
  | succ m ih =>
    intro st _ hns hp hf
    cases m with
    | zero => simp [runCall, frameAt, quietRun]
    | succ m =>
      have hp' := roomP_adv (inp (applyAt k.event evs st).pos) k.periodic _ _ hp
      have hf' := roomF_adv k.fades _ _ hf
      have hph : phase2 k (quiet1 k inp (applyAt k.event evs st)).1 =
          (quiet1 k inp (applyAt k.event evs st)).1 := by
        apply phase2_id
        · exact roomP_mono _ _ 1 (m + 1) (by omega) hp'
        · exact roomF_mono _ _ 1 (m + 1) (by omega) hf'
      have hpos := (applyAt_pos_ps k.event evs st).1
      have hq1pos : (quiet1 k inp (applyAt k.event evs st)).1.pos = st.pos + 1 := by
        simp [quiet1, hpos]
      have hnone : applyAt k.event evs (quiet1 k inp (applyAt k.event evs st)).1 =
          (quiet1 k inp (applyAt k.event evs st)).1 := by
        apply applyAt_none
        intro e he heq
        have := hns e he
        omega
      have hih := ih (quiet1 k inp (applyAt k.event evs st)).1 (by omega)
        (by intro e he hr; rw [hq1pos] at hr; exact hns e he ⟨by omega, by omega⟩)
        (by rw [hnone]; exact hp') (by rw [hnone]; exact hf')
      rw [hnone] at hih
      rw [runCall_succ]
      have hfr : frameAt k evs inp st =
          (phase2 k (quiet1 k inp (applyAt k.event evs st)).1, (quiet1 k inp (applyAt k.event evs st)).2) := rfl
      rw [hfr, hph, hih, quietRun_succ k inp (m + 1) (applyAt k.event evs st)]

/-- Every source is below its period (the scheduler state at a segment start). -/
def CtrLt {σ In : Type} : List (Periodic σ In) → List (PState In) → Prop
  | s :: ss, p :: pp => p.ctr < s.period ∧ CtrLt ss pp
  | _, _ => True

/-- Every running fade is below its length. -/
def ProgLt {σ : Type} : List (Fade σ) → List FState → Prop
  | fd :: fds, f :: fs => (f.active = true → f.prog < fd.len) ∧ ProgLt fds fs
  | _, _ => True

/-- A well-formed scheduler state at a segment start: positive periods and fade lengths, counters below them. -/
def SchedOk {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (st : Sched σ In) : Prop :=
  (∀ src ∈ k.periodic, 0 < src.period) ∧ (∀ fd ∈ k.fades, 0 < fd.len) ∧
  CtrLt k.periodic st.ps ∧ ProgLt k.fades st.fs

/-- The nearest stamp is at most the cap, and no stamp after `q` comes before it. -/
theorem nextStamp_bounds {Ev : Type} (q : Nat) :
    ∀ (evs : List (Nat × Ev)) (m : Nat), evs.foldl (fun m e => if q < e.1 ∧ e.1 - q < m then e.1 - q else m) m ≤ m ∧
      (∀ e ∈ evs, q < e.1 → evs.foldl (fun m e => if q < e.1 ∧ e.1 - q < m then e.1 - q else m) m ≤ e.1 - q) ∧
      (1 ≤ m → 1 ≤ evs.foldl (fun m e => if q < e.1 ∧ e.1 - q < m then e.1 - q else m) m) := by
  intro evs
  induction evs with
  | nil => intro m; simp
  | cons e es ih =>
    intro m
    simp only [List.foldl_cons, List.mem_cons]
    by_cases hc : q < e.1 ∧ e.1 - q < m
    · simp only [hc, and_self, ite_true]
      obtain ⟨h1, h2, h3⟩ := ih (e.1 - q)
      refine ⟨by omega, ?_, fun _ => h3 (by omega)⟩
      intro x hx hqx
      rcases hx with hx | hx
      · subst hx; exact h1
      · exact h2 x hx hqx
    · simp only [hc, ite_false]
      obtain ⟨h1, h2, h3⟩ := ih m
      refine ⟨h1, ?_, h3⟩
      intro x hx hqx
      rcases hx with hx | hx
      · subst hx
        have : ¬ (x.1 - q < m) := fun h => hc ⟨hqx, h⟩
        omega
      · exact h2 x hx hqx

/-- The nearest completion is at most the cap and at most every source's remaining room. -/
theorem minDue_bounds {σ In : Type} :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (cap : Nat),
      minDue srcs ps cap ≤ cap ∧ (CtrLt srcs ps → RoomP srcs ps (minDue srcs ps cap)) ∧
      (CtrLt srcs ps → 1 ≤ cap → 1 ≤ minDue srcs ps cap) := by
  intro srcs
  induction srcs with
  | nil => intro ps cap; cases ps <;> simp [minDue, RoomP]
  | cons src srcs ih =>
    intro ps cap
    cases ps with
    | nil => simp [minDue, RoomP]
    | cons p pp =>
      obtain ⟨h1, h2, h3⟩ := ih pp cap
      simp only [minDue, RoomP, CtrLt]
      refine ⟨by omega, ?_, ?_⟩
      · intro ⟨hl, hr⟩
        refine ⟨by omega, roomP_mono srcs pp _ _ (by omega) (h2 hr)⟩
      · intro ⟨hl, hr⟩ hc
        have := h3 hr hc
        omega

/-- The nearest fade end is at most the cap and at most every running fade's remaining room. -/
theorem minFade_bounds {σ : Type} :
    ∀ (fds : List (Fade σ)) (fs : List FState) (cap : Nat),
      minFade fds fs cap ≤ cap ∧ (ProgLt fds fs → RoomF fds fs (minFade fds fs cap)) ∧
      (ProgLt fds fs → 1 ≤ cap → 1 ≤ minFade fds fs cap) := by
  intro fds
  induction fds with
  | nil => intro fs cap; cases fs <;> simp [minFade, RoomF]
  | cons fd fds ih =>
    intro fs cap
    cases fs with
    | nil => simp [minFade, RoomF]
    | cons f ff =>
      obtain ⟨h1, h2, h3⟩ := ih ff cap
      by_cases ha : f.active = true
      · simp only [minFade, RoomF, ProgLt, ha, ite_true]
        refine ⟨by omega, ?_, ?_⟩
        · intro ⟨hl, hr⟩
          have := hl trivial
          refine ⟨fun _ => by omega, roomF_mono fds ff _ _ (by omega) (h2 hr)⟩
        · intro ⟨hl, hr⟩ hc
          have := hl trivial
          have := h3 hr hc
          omega
      · simp only [minFade, RoomF, ProgLt, ha]
        refine ⟨h1, ?_, ?_⟩
        · intro ⟨_, hr⟩
          exact ⟨fun h => by simp_all, h2 hr⟩
        · intro ⟨_, hr⟩ hc
          exact h3 hr hc

/-- The segment length at a well-formed state before the stop: at least one frame, at most to the stop, with
room in every source and fade and no event stamped inside the segment. -/
theorem segLen_props {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (stop : Nat)
    (st : Sched σ In) (hok : SchedOk k st) (hlt : st.pos < stop) :
    1 ≤ segLen k evs stop st ∧ segLen k evs stop st ≤ stop - st.pos ∧
    RoomP k.periodic st.ps (segLen k evs stop st) ∧ RoomF k.fades st.fs (segLen k evs stop st) ∧
    NoStamp evs (st.pos + 1) (st.pos + segLen k evs stop st) := by
  obtain ⟨_, _, hc, hp⟩ := hok
  obtain ⟨n1, n2, n3⟩ := nextStamp_bounds st.pos evs (stop - st.pos)
  obtain ⟨d1, d2, d3⟩ := minDue_bounds k.periodic st.ps (stop - st.pos)
  obtain ⟨f1, f2, f3⟩ := minFade_bounds k.fades st.fs (stop - st.pos)
  have hn3 := n3 (by omega)
  have hd3 := d3 hc (by omega)
  have hf3 := f3 hp (by omega)
  unfold segLen
  unfold nextStamp
  refine ⟨by omega, by omega, ?_, ?_, ?_⟩
  · exact roomP_mono _ _ _ _ (by omega) (d2 hc)
  · exact roomF_mono _ _ _ _ (by omega) (f2 hp)
  · intro e he hr
    have := n2 e he (by omega)
    omega

/-- Quiet frames advance the position, and use up room in every source and fade, one frame each. -/
theorem quietRun_effects {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (inp : Nat → In) :
    ∀ m (st : Sched σ In) j, (quietRun k inp m st).1.pos = st.pos + m ∧
      (RoomP k.periodic st.ps (m + j) → RoomP k.periodic (quietRun k inp m st).1.ps j) ∧
      (RoomF k.fades st.fs (m + j) → RoomF k.fades (quietRun k inp m st).1.fs j) := by
  intro m
  induction m with
  | zero => intro st j; simp [quietRun]
  | succ m ih =>
    intro st j
    obtain ⟨h1, h2, h3⟩ := ih (quiet1 k inp st).1 j
    rw [quietRun_succ]
    refine ⟨?_, ?_, ?_⟩
    · rw [h1]; simp [quiet1]; omega
    · intro h
      apply h2
      have : m + 1 + j = (m + j) + 1 := by omega
      rw [this] at h
      exact roomP_adv _ _ _ _ h
    · intro h
      apply h3
      have : m + 1 + j = (m + j) + 1 := by omega
      rw [this] at h
      exact roomF_adv _ _ _ h

/-- Starting fades keeps every running fade below its length. -/
theorem progLt_start {σ : Type} :
    ∀ (fds : List (Fade σ)) (bs : List Bool) (fs : List FState), (∀ fd ∈ fds, 0 < fd.len) → ProgLt fds fs →
      ProgLt fds (startFades bs fs) := by
  intro fds
  induction fds with
  | nil => intro bs fs _ _; cases bs <;> cases fs <;> trivial
  | cons fd fds ih =>
    intro bs fs hpos h
    cases bs with
    | nil => cases fs <;> exact h
    | cons b bs =>
      cases fs with
      | nil => trivial
      | cons f ff =>
        obtain ⟨h1, h2⟩ := h
        have hfd := hpos fd List.mem_cons_self
        have hrest := ih bs ff (fun x hx => hpos x (List.mem_cons_of_mem fd hx)) h2
        simp only [startFades, ProgLt]
        refine ⟨?_, hrest⟩
        cases b with
        | false => simpa using h1
        | true =>
          cases ha : f.active with
          | true => simpa [ha] using h1
          | false => simp [hfd]

/-- Applying events keeps a scheduler state well formed. -/
theorem ok_applyAt {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (st : Sched σ In)
    (h : SchedOk k st) : SchedOk k (applyAt k.event evs st) := by
  obtain ⟨hp, hf, hc, hpl⟩ := h
  refine ⟨hp, hf, by simp [applyAt]; exact hc, ?_⟩
  unfold applyAt
  simp only
  generalize evs.filter (fun e => decide (e.1 = st.pos)) = l
  suffices ∀ (l : List (Nat × Ev)) (acc : σ × List FState), ProgLt k.fades acc.2 →
      ProgLt k.fades (l.foldl (fun acc e => let x := k.event acc.1 e.2; (x.1, startFades x.2 acc.2)) acc).2 by
    exact this l (st.dsp, st.fs) hpl
  intro l
  induction l with
  | nil => intro acc h; exact h
  | cons e es ih =>
    intro acc h
    simp only [List.foldl_cons]
    exact ih _ (progLt_start k.fades _ _ hf h)

/-- Phase 2 leaves every source below its period. -/
theorem ctrLt_due {σ In : Type} :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (s : σ), (∀ src ∈ srcs, 0 < src.period) →
      RoomP srcs ps 0 → CtrLt srcs (duePeriodic srcs ps s).2 := by
  intro srcs
  induction srcs with
  | nil => intro ps s _ _; cases ps <;> trivial
  | cons src srcs ih =>
    intro ps s hpos h
    cases ps with
    | nil => trivial
    | cons p pp =>
      obtain ⟨h1, h2⟩ := h
      have hsrc := hpos src List.mem_cons_self
      have hrest := fun s' => ih pp s' (fun x hx => hpos x (List.mem_cons_of_mem src hx)) h2
      by_cases hd : p.ctr = src.period
      · simp only [duePeriodic, hd, decide_true, ite_true, CtrLt]
        exact ⟨hsrc, hrest _⟩
      · simp only [duePeriodic, hd, decide_false, Bool.false_eq_true, ite_false, CtrLt]
        exact ⟨by omega, hrest _⟩

/-- Phase 2 leaves every running fade below its length. -/
theorem progLt_due {σ : Type} :
    ∀ (fds : List (Fade σ)) (fs : List FState) (s : σ), (∀ fd ∈ fds, 0 < fd.len) →
      RoomF fds fs 0 → ProgLt fds (dueFades fds fs s).2 := by
  intro fds
  induction fds with
  | nil => intro fs s _ _; cases fs <;> trivial
  | cons fd fds ih =>
    intro fs s hpos h
    cases fs with
    | nil => trivial
    | cons f ff =>
      obtain ⟨h1, h2⟩ := h
      have hfd := hpos fd List.mem_cons_self
      have hrest := fun s' => ih ff s' (fun x hx => hpos x (List.mem_cons_of_mem fd hx)) h2
      cases hhit : (f.active && decide (f.prog = fd.len)) with
      | true =>
        simp only [dueFades, hhit, ite_true, ProgLt]
        exact ⟨fun _ => hfd, hrest _⟩
      | false =>
        simp only [dueFades, hhit, Bool.false_eq_true, ite_false, ProgLt]
        refine ⟨?_, hrest _⟩
        intro ha
        have := h1 ha
        simp only [ha, Bool.true_and, decide_eq_false_iff_not] at hhit
        omega

/-- `runSeg_eq_runCall`: the segmented template equals frame-at-a-time execution, from any well-formed state, for
any events, inputs, and stop position. -/
theorem runSeg_eq_runCall {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev))
    (inp : Nat → In) (stop : Nat) :
    ∀ fuel (st : Sched σ In), SchedOk k st → st.pos ≤ stop → stop - st.pos ≤ fuel →
      runSeg k evs inp stop fuel st = runCall k evs inp (stop - st.pos) st := by
  intro fuel
  induction fuel with
  | zero =>
    intro st _ _ hf
    have : stop - st.pos = 0 := by omega
    rw [this]
    simp [runSeg, runCall]
  | succ fuel ih =>
    intro st hok hle hf
    by_cases hlt : st.pos < stop
    · have hok1 := ok_applyAt k evs st hok
      have hpos1 := (applyAt_pos_ps k.event evs st).1
      have hlt1 : (applyAt k.event evs st).pos < stop := by rw [hpos1]; exact hlt
      obtain ⟨l1, l2, l3, l4, l5⟩ := segLen_props k evs stop (applyAt k.event evs st) hok1 hlt1
      rw [hpos1] at l2 l5
      generalize hl : segLen k evs stop (applyAt k.event evs st) = l at l1 l2 l3 l4 l5
      have hq := runCall_quiet k evs inp l st l1 l5 l3 l4
      obtain ⟨e1, e2, e3⟩ := quietRun_effects k inp l (applyAt k.event evs st) 0
      have hp0 := e2 (by simpa using l3)
      have hf0 := e3 (by simpa using l4)
      have hok2 : SchedOk k (phase2 k (quietRun k inp l (applyAt k.event evs st)).1) := by
        obtain ⟨hp, hfl, _, _⟩ := hok
        refine ⟨hp, hfl, ?_, ?_⟩
        · simp only [phase2]
          exact ctrLt_due k.periodic _ _ hp hp0
        · simp only [phase2]
          exact progLt_due k.fades _ _ hfl hf0
      have hpos2 : (phase2 k (quietRun k inp l (applyAt k.event evs st)).1).pos = st.pos + l := by
        simp only [phase2]; rw [e1, hpos1]
      have hsplit : stop - st.pos = l + (stop - (st.pos + l)) := by omega
      have hih := ih (phase2 k (quietRun k inp l (applyAt k.event evs st)).1) hok2 (by rw [hpos2]; omega)
        (by rw [hpos2]; omega)
      rw [hpos2] at hih
      rw [hsplit, runCall_add, hq]
      simp only [runSeg, hlt, ite_true, hl]
      rw [hih]
    · have : stop - st.pos = 0 := by omega
      rw [this]
      simp [runSeg, hlt, runCall]

/-! ### Block buffers -/

/-- Each source's buffer holds, in order, the inputs of the frames since its last completion. -/
def BufOk {σ In : Type} (inp : Nat → In) (pos : Nat) : List (Periodic σ In) → List (PState In) → Prop
  | _ :: ss, p :: pp =>
    p.ctr ≤ pos ∧ p.buf = (List.range p.ctr).map (fun j => inp (pos - p.ctr + j)) ∧ BufOk inp pos ss pp
  | _, _ => True

/-- The periods and buffers that phase 2 hands to the steps of the sources at their period. -/
def dueBufs {σ In : Type} : List (Periodic σ In) → List (PState In) → List (Nat × List In)
  | s :: ss, p :: pp => (if p.ctr = s.period then [(s.period, p.buf)] else []) ++ dueBufs ss pp
  | _, _ => []

/-- Appending the current frame's input keeps a buffer equal to the frames since the last completion. -/
theorem buf_step {In : Type} (inp : Nat → In) (pos c : Nat) (hc : c ≤ pos) :
    (List.range c).map (fun j => inp (pos - c + j)) ++ [inp pos] =
      (List.range (c + 1)).map (fun j => inp (pos + 1 - (c + 1) + j)) := by
  rw [List.range_succ, List.map_append]
  have h1 : pos + 1 - (c + 1) = pos - c := by omega
  have h2 : pos - c + c = pos := by omega
  simp [h1, h2]

/-- `block_step_frames`: every block or control step that runs after the frame at `pos` receives exactly the
inputs of the frames `pos + 1 - B .. pos`, in order, where `B` is its period. -/
theorem block_step_frames {σ In : Type} (inp : Nat → In) (pos : Nat) :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)), BufOk inp pos srcs ps →
      ∀ pb ∈ dueBufs srcs (advPeriodic (inp pos) ps),
        pb.2 = (List.range pb.1).map (fun j => inp (pos + 1 - pb.1 + j)) := by
  intro srcs
  induction srcs with
  | nil => intro ps _ pb hpb; cases ps <;> simp [dueBufs] at hpb
  | cons src srcs ih =>
    intro ps h pb hpb
    cases ps with
    | nil => simp [advPeriodic, dueBufs] at hpb
    | cons p pp =>
      obtain ⟨h1, h2, h3⟩ := h
      simp only [advPeriodic, List.map_cons, dueBufs, List.mem_append] at hpb
      rcases hpb with hpb | hpb
      · by_cases hd : p.ctr + 1 = src.period
        · simp only [hd, ite_true, List.mem_singleton] at hpb
          subst hpb
          simp only
          rw [h2, ← hd]
          exact buf_step inp pos p.ctr h1
        · simp [hd] at hpb
      · exact ih pp h3 pb (by simpa [advPeriodic] using hpb)

/-- Phase 2 for sources keeps every buffer equal to the frames since its last completion. -/
theorem bufOk_due {σ In : Type} (inp : Nat → In) (pos : Nat) :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)) (s : σ), BufOk inp pos srcs ps →
      BufOk inp pos srcs (duePeriodic srcs ps s).2 := by
  intro srcs
  induction srcs with
  | nil => intro ps s _; cases ps <;> trivial
  | cons src srcs ih =>
    intro ps s h
    cases ps with
    | nil => trivial
    | cons p pp =>
      obtain ⟨h1, h2, h3⟩ := h
      by_cases hd : p.ctr = src.period
      · simp only [duePeriodic, hd, decide_true, ite_true, BufOk]
        exact ⟨Nat.zero_le _, by simp, ih pp _ h3⟩
      · simp only [duePeriodic, hd, decide_false, Bool.false_eq_true, ite_false, BufOk]
        exact ⟨h1, h2, ih pp _ h3⟩

/-- Phase 1 for sources keeps every buffer equal to the frames since its last completion, one frame later. -/
theorem bufOk_adv {σ In : Type} (inp : Nat → In) (pos : Nat) :
    ∀ (srcs : List (Periodic σ In)) (ps : List (PState In)), BufOk inp pos srcs ps →
      BufOk inp (pos + 1) srcs (advPeriodic (inp pos) ps) := by
  intro srcs
  induction srcs with
  | nil => intro ps _; cases ps <;> trivial
  | cons src srcs ih =>
    intro ps h
    cases ps with
    | nil => trivial
    | cons p pp =>
      obtain ⟨h1, h2, h3⟩ := h
      simp only [advPeriodic, List.map_cons, BufOk]
      refine ⟨by omega, ?_, ih pp h3⟩
      rw [h2]
      exact buf_step inp pos p.ctr h1

/-- `bufOk_frame`: every frame keeps every block buffer equal to the inputs since its source's last completion. -/
theorem bufOk_frame {σ In Out Ev : Type} (k : Kernel σ In Out Ev) (evs : List (Nat × Ev)) (inp : Nat → In)
    (st : Sched σ In) (h : BufOk inp st.pos k.periodic st.ps) :
    BufOk inp (st.pos + 1) k.periodic (frameAt k evs inp st).1.ps := by
  have hpp := applyAt_pos_ps k.event evs st
  simp only [frameAt, phase2, quiet1]
  rw [hpp.1, hpp.2]
  exact bufOk_due inp (st.pos + 1) k.periodic _ _ (bufOk_adv inp st.pos k.periodic st.ps h)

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

/-! ### The ring protocol

A producer batch writes every record into the slots after `P`, which the consumer cannot see, and then publishes
them with one store of `P + n`. A drain copies the records of its snapshot prefix and then releases the slots it
consumed with one store of `C + k`. -/

/-- Write records into the slots of `P, P + 1, ...` without publishing them. -/
def writes {α : Type} (N : Nat) : (Nat → α) → Nat → List α → (Nat → α)
  | mem, _, [] => mem
  | mem, P, x :: xs => writes N (fun s => if s = P % N then x else mem s) (P + 1) xs

/-- A producer batch: write every record, then publish them all with one store of `P + n`. -/
def pushN {α : Type} (r : Ring α) (xs : List α) : Ring α :=
  { r with mem := writes r.N r.mem r.P xs, P := r.P + xs.length }

/-- A batch publish is a sequence of single-record publishes, so a batch appends its records in order. -/
theorem pushN_cons {α : Type} (r : Ring α) (x : α) (xs : List α) : pushN r (x :: xs) = pushN (push1 r x) xs := by
  simp only [pushN, push1, writes, List.length_cons]
  congr 1
  omega

/-- `contents_pushN`: a permitted batch publish appends its records to the consumer's view, in order. -/
theorem contents_pushN {α : Type} :
    ∀ (xs : List α) (r : Ring α), r.C ≤ r.P → r.P - r.C + xs.length ≤ r.N →
      contents (pushN r xs) = contents r ++ xs := by
  intro xs
  induction xs with
  | nil => intro r _ _; simp [pushN, writes]
  | cons x xs ih =>
    intro r hle hfree
    rw [pushN_cons, ih (push1 r x) (by simp only [push1]; omega) (by simp only [push1, List.length_cons] at *; omega),
      contents_push1 r x hle (by simp only [List.length_cons] at hfree; omega)]
    simp

/-- Writes leave every slot they do not name unchanged. -/
theorem writes_at {α : Type} (N : Nat) (s : Nat) :
    ∀ (xs : List α) (mem : Nat → α) (P : Nat), (∀ j, j < xs.length → (P + j) % N ≠ s) →
      writes N mem P xs s = mem s := by
  intro xs
  induction xs with
  | nil => intro mem P _; rfl
  | cons x xs ih =>
    intro mem P h
    simp only [writes]
    rw [ih _ (P + 1) (fun j hj => by
      have := h (j + 1) (by simp only [List.length_cons]; omega)
      rwa [show P + (j + 1) = P + 1 + j by omega] at this)]
    have h0 := h 0 (by simp only [List.length_cons]; omega)
    rw [Nat.add_zero] at h0
    simp only [Ne.symm h0, ite_false]

/-- `writes_invisible`: unpublished writes after `P` never change what the consumer can see. -/
theorem writes_invisible {α : Type} (xs : List α) (r : Ring α) (hle : r.C ≤ r.P)
    (hfree : r.P - r.C + xs.length ≤ r.N) :
    contents { r with mem := writes r.N r.mem r.P xs } = contents r := by
  unfold contents
  simp only
  apply List.map_congr_left
  intro i hi
  rw [List.mem_range] at hi
  apply writes_at
  intro j hj heq
  have hne := slot_ne r.N (r.C + i) (r.P + j - (r.C + i)) (by omega) (by omega)
  have h2 : r.C + i + (r.P + j - (r.C + i)) = r.P + j := by omega
  rw [h2] at hne
  exact hne heq

/-- `contents_release`: a release of `k` published slots drops the `k` oldest records from the consumer's view. -/
theorem contents_release {α : Type} (r : Ring α) (k : Nat) (hk : k ≤ r.P - r.C) :
    contents { r with C := r.C + k } = (contents r).drop k := by
  unfold contents
  simp only
  have hlen : r.P - r.C = k + (r.P - (r.C + k)) := by omega
  rw [hlen, List.range_add, List.map_append, List.drop_append_of_le_length (by simp)]
  rw [List.drop_of_length_le (by simp), List.nil_append, List.map_map]
  apply List.map_congr_left
  intro j _
  simp only [Function.comp]
  congr 2
  omega

/-- One step of the ring protocol: a producer batch, or a drain that copies and then releases `k` slots. -/
inductive ProtoOp (α : Type) where
  | publish (xs : List α)
  | consume (k : Nat)

/-- Run protocol steps, collecting the records the consumer copied. -/
def runProto {α : Type} : Ring α → List (ProtoOp α) → Ring α × List α
  | r, [] => (r, [])
  | r, .publish xs :: ops => runProto (pushN r xs) ops
  | r, .consume k :: ops =>
    let q := runProto { r with C := r.C + k } ops
    (q.1, (contents r).take k ++ q.2)

/-- Every step is permitted: a batch needs room for all of its records, a drain releases only published slots. -/
def ProtoOk {α : Type} : Ring α → List (ProtoOp α) → Prop
  | _, [] => True
  | r, .publish xs :: ops => r.P - r.C + xs.length ≤ r.N ∧ ProtoOk (pushN r xs) ops
  | r, .consume k :: ops => k ≤ r.P - r.C ∧ ProtoOk { r with C := r.C + k } ops

/-- The records a protocol trace publishes, in order. -/
def published {α : Type} : List (ProtoOp α) → List α
  | [] => []
  | .publish xs :: ops => xs ++ published ops
  | .consume _ :: ops => published ops

/-- `ring_protocol`: over any permitted trace of producer batches and drains, the records the consumer copied,
followed by the records still published, are the records that were published before, followed by every batch in
order (FIFO); occupancy never exceeds the capacity; and the 32-bit counters of the code refine the absolute
counts throughout (`occ_refines`, `slot_refines`). -/
theorem ring_protocol {α : Type} :
    ∀ (ops : List (ProtoOp α)) (r : Ring α), r.C ≤ r.P → r.P - r.C ≤ r.N → ProtoOk r ops →
      contents r ++ published ops = (runProto r ops).2 ++ contents (runProto r ops).1 ∧
      (runProto r ops).1.C ≤ (runProto r ops).1.P ∧ (runProto r ops).1.P - (runProto r ops).1.C ≤ r.N := by
  intro ops
  induction ops with
  | nil => intro r h1 h2 _; simp [runProto, published]; omega
  | cons op ops ih =>
    intro r h1 h2 hok
    cases op with
    | publish xs =>
      obtain ⟨hfree, hrest⟩ := hok
      have hN : (pushN r xs).N = r.N := rfl
      obtain ⟨i1, i2, i3⟩ := ih (pushN r xs) (by simp only [pushN]; omega)
        (by simp only [pushN]; omega) hrest
      simp only [published, runProto]
      refine ⟨?_, i2, by rw [← hN]; exact i3⟩
      rw [← List.append_assoc, ← contents_pushN xs r h1 hfree]
      exact i1
    | consume k =>
      obtain ⟨hk, hrest⟩ := hok
      obtain ⟨i1, i2, i3⟩ := ih { r with C := r.C + k } (by simp only; omega) (by simp only; omega) hrest
      simp only [published, runProto]
      refine ⟨?_, i2, i3⟩
      rw [List.append_assoc, ← i1, contents_release r k hk, ← List.append_assoc, List.take_append_drop]

/-- `occ_refines`: the 32-bit counters of the code give the absolute occupancy. -/
theorem occ_refines (P C : Nat) (hle : C ≤ P) (hlt : P - C < 2 ^ 32) :
    occ (BitVec.ofNat 32 P) (BitVec.ofNat 32 C) = P - C := by
  simp only [occ, BitVec.toNat_sub, BitVec.toNat_ofNat]
  omega

/-- `slot_refines`: the slot the code computes from a 32-bit counter is the absolute count modulo the capacity. -/
theorem slot_refines (c : Nat) (hc : CapOk c) (x : Nat) : slotOf c (BitVec.ofNat 32 x) = x % 2 ^ c := by
  have hk : c ≤ 30 := by unfold CapOk at hc; omega
  have hdvd : 2 ^ c ∣ 2 ^ 32 := Nat.pow_dvd_pow 2 (by unfold CapOk at hc; omega)
  unfold slotOf
  rw [mask_toNat c hk, BitVec.toNat_ofNat, Nat.mod_mod_of_dvd _ hdvd]

/-! ## The drain (design section 5.5)

The drain examines the published prefix `[C, P)` one unit at a time, in a loop bounded by the budget `E`. The
batch grammar is an abstract predicate `Valid` and the classifier any function that is sound for it, so these
theorems hold for any grammar and any slot contents. A malformed unit's first slot is skipped and counted, at a
cost of one budget slot; a well-formed unit is in the future (draining stops), does not fit the remaining
budget (draining stops), or applies whole, every member at frame `max(last, clamp(delta, 0, F - 1))`. -/

/-- The classifier's verdict on the unit starting at a slot. -/
inductive Cls where
  | bad
  | good (size : Nat) (delta : Int)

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

/-- The drain's result: applied units, every slot read, the stop reason, the consumer index to release, the
budget left, and the number of malformed slots skipped. -/
structure DrainOut where
  applied : List Applied
  reads : List Nat
  stop : Stop
  next : Nat
  left : Nat
  skipped : Nat

/-- The slot indexes of the window at `i`: at most `G` records, never past the published prefix end `P`. -/
def window (G P i : Nat) : List Nat := (List.range (min G (P - i))).map (fun j => i + j)

/-- The drain loop with `fuel` iterations, the remaining budget, and the last applied frame. A verdict whose unit
does not fit its window counts as malformed. -/
def drainLoop {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    Nat → Nat → Nat → Int → DrainOut
  | 0, i, b, _ => ⟨[], [], .budget, i, b, 0⟩
  | fuel + 1, i, b, last =>
    if P ≤ i then ⟨[], [], .endOfPrefix, i, b, 0⟩
    else if b = 0 then ⟨[], [], .budget, i, 0, 0⟩
    else
      match cls ((window G P i).map rec) with
      | .bad =>
        let r := drainLoop cls rec G P F fuel (i + 1) (b - 1) last
        ⟨r.applied, window G P i ++ r.reads, r.stop, r.next, r.left, r.skipped + 1⟩
      | .good size delta =>
        if 0 < size ∧ size ≤ (window G P i).length then
          if F ≤ delta then ⟨[], window G P i, .future, i, b, 0⟩
          else if b < size then ⟨[], window G P i, .noFit, i, b, 0⟩
          else
            let fr := max last (clampInt 0 (F - 1) delta)
            let r := drainLoop cls rec G P F fuel (i + size) (b - size) fr
            ⟨⟨i, size, fr⟩ :: r.applied, window G P i ++ r.reads, r.stop, r.next, r.left, r.skipped⟩
        else
          let r := drainLoop cls rec G P F fuel (i + 1) (b - 1) last
          ⟨r.applied, window G P i ++ r.reads, r.stop, r.next, r.left, r.skipped + 1⟩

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

/-- Every fact the drain theorems state about one run, from consumer index `C` with budget `b`. -/
def DrainFacts {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int)
    (C b : Nat) (o : DrainOut) : Prop :=
  -- reads stay inside the published prefix
  (∀ x ∈ o.reads, C ≤ x ∧ x < P) ∧
  -- the consumer index stays inside the prefix, and every consumed slot costs one budget slot
  C ≤ o.next ∧ o.next ≤ P ∧ o.next - C + o.left = b ∧
  -- applied units are whole, well-formed units inside `[C, next)`, at most `G` long, in order, disjoint
  (∀ a ∈ o.applied, ∃ delta, cls ((window G P a.start).map rec) = .good a.size delta ∧
      0 < a.size ∧ a.size ≤ G ∧ C ≤ a.start ∧ a.start + a.size ≤ o.next) ∧
  o.applied.Pairwise (fun a a' => a.start + a.size ≤ a'.start) ∧
  -- the stop reason holds at the stop position
  (match o.stop with
    | .endOfPrefix => o.next = P
    | .budget => True
    | .noFit => ∃ size delta, cls ((window G P o.next).map rec) = .good size delta ∧ 0 < size ∧
        size ≤ (window G P o.next).length ∧ delta < F ∧ o.left < size
    | .future => ∃ size delta, cls ((window G P o.next).map rec) = .good size delta ∧ 0 < size ∧
        size ≤ (window G P o.next).length ∧ F ≤ delta)

/-- `drain_facts`: from any consumer index inside the prefix, with any budget and any slot contents, the drain
reads only slots inside the published prefix; releases a consumer index inside `[C, P]`, having charged one
budget slot per consumed slot; applies only whole well-formed units of at most `G` records, in order and
disjoint, inside `[C, next)`; and stops at the end of the prefix, at the budget, at a well-formed unit that does
not fit the budget left, or at a well-formed future unit (`drain_within_prefix`, `malformed_skipped`, and
`group_atomic` are its parts). -/
theorem drain_facts {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C b last, C ≤ P → DrainFacts cls rec G P F C b (drainLoop cls rec G P F fuel C b last) := by
  intro fuel
  induction fuel with
  | zero => intro C b last hC; simp [drainLoop, DrainFacts]; omega
  | succ fuel ih =>
    intro C b last hC
    by_cases hP : P ≤ C
    · simp [drainLoop, hP, DrainFacts]; omega
    · by_cases hb : b = 0
      · simp [drainLoop, hP, hb, DrainFacts]; omega
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          obtain ⟨r1, r2, r3, r4, r5, r6, r7⟩ := ih (C + 1) (b - 1) last (by omega)
          simp only [drainLoop, hP, hb, hc, ↓reduceIte, DrainFacts]
          refine ⟨?_, by omega, r3, by omega, fun a ha => ?_, r6, r7⟩
          · intro x hx
            rw [List.mem_append] at hx
            rcases hx with hx | hx
            · exact window_bounds G P C x hx
            · have := r1 x hx; omega
          · obtain ⟨d, h1, h2, h3, h4, h5⟩ := r5 a ha
            exact ⟨d, h1, h2, h3, by omega, h5⟩
        | good size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · have hwl := window_length G P C
            by_cases hf : F ≤ delta
            · have heq : drainLoop cls rec G P F (fuel + 1) C b last =
                  ⟨[], window G P C, .future, C, b, 0⟩ := by
                simp [drainLoop, hP, hb, hc, hw, hf]
              rw [heq]
              simp only [DrainFacts]
              refine ⟨fun x hx => window_bounds G P C x hx, Nat.le_refl _, by omega, by omega,
                fun a ha => absurd ha List.not_mem_nil, List.Pairwise.nil, ?_⟩
              exact ⟨size, delta, hc, hw.1, hw.2, hf⟩
            · by_cases hbs : b < size
              · have heq : drainLoop cls rec G P F (fuel + 1) C b last =
                    ⟨[], window G P C, .noFit, C, b, 0⟩ := by
                  simp [drainLoop, hP, hb, hc, hw, hf, hbs]
                rw [heq]
                simp only [DrainFacts]
                refine ⟨fun x hx => window_bounds G P C x hx, Nat.le_refl _, by omega, by omega,
                  fun a ha => absurd ha List.not_mem_nil, List.Pairwise.nil, ?_⟩
                exact ⟨size, delta, hc, hw.1, hw.2, by omega, hbs⟩
              · have hsz : C + size ≤ P := by omega
                obtain ⟨r1, r2, r3, r4, r5, r6, r7⟩ :=
                  ih (C + size) (b - size) (max last (clampInt 0 (F - 1) delta)) hsz
                have heq : drainLoop cls rec G P F (fuel + 1) C b last =
                    let r := drainLoop cls rec G P F fuel (C + size) (b - size) (max last (clampInt 0 (F - 1) delta))
                    ⟨⟨C, size, max last (clampInt 0 (F - 1) delta)⟩ :: r.applied, window G P C ++ r.reads, r.stop,
                      r.next, r.left, r.skipped⟩ := by
                  simp [drainLoop, hP, hb, hc, hw, hf, hbs]
                rw [heq]
                simp only [DrainFacts]
                refine ⟨?_, by omega, r3, by omega, ?_, ?_, r7⟩
                · intro x hx
                  rw [List.mem_append] at hx
                  rcases hx with hx | hx
                  · exact window_bounds G P C x hx
                  · have := r1 x hx; omega
                · intro a ha
                  rw [List.mem_cons] at ha
                  rcases ha with ha | ha
                  · subst ha
                    refine ⟨delta, hc, hw.1, ?_, Nat.le_refl _, r2⟩
                    dsimp only
                    omega
                  · obtain ⟨d, h1, h2, h3, h4, h5⟩ := r5 a ha
                    exact ⟨d, h1, h2, h3, by omega, h5⟩
                · rw [List.pairwise_cons]
                  refine ⟨fun a' ha' => ?_, r6⟩
                  obtain ⟨_, _, _, _, h4, _⟩ := r5 a' ha'
                  exact h4
          · obtain ⟨r1, r2, r3, r4, r5, r6, r7⟩ := ih (C + 1) (b - 1) last (by omega)
            simp only [drainLoop, hP, hb, hc, hw, ↓reduceIte, DrainFacts]
            refine ⟨?_, by omega, r3, by omega, fun a ha => ?_, r6, r7⟩
            · intro x hx
              rw [List.mem_append] at hx
              rcases hx with hx | hx
              · exact window_bounds G P C x hx
              · have := r1 x hx; omega
            · obtain ⟨d, h1, h2, h3, h4, h5⟩ := r5 a ha
              exact ⟨d, h1, h2, h3, by omega, h5⟩

/-- `drain_budget_stop`: with fuel at least the budget, a budget stop means the whole budget was spent. -/
theorem drain_budget_stop {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C b last, b ≤ fuel → (drainLoop cls rec G P F fuel C b last).stop = .budget →
      (drainLoop cls rec G P F fuel C b last).left = 0 := by
  intro fuel
  induction fuel with
  | zero => intro C b last hb _; simp [drainLoop]; omega
  | succ fuel ih =>
    intro C b last hbf hs
    by_cases hP : P ≤ C
    · simp [drainLoop, hP] at hs
    · by_cases hb : b = 0
      · simp [drainLoop, hP, hb]
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          simp only [drainLoop, hP, hb, hc, ↓reduceIte] at hs ⊢
          exact ih (C + 1) (b - 1) last (by omega) hs
        | good size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf] at hs
            · by_cases hbs : b < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at hs
              · simp only [drainLoop, hP, hb, hc, hw, hf, hbs, ↓reduceIte, and_self] at hs ⊢
                exact ih (C + size) (b - size) _ (by omega) hs
          · simp only [drainLoop, hP, hb, hc, hw, ↓reduceIte] at hs ⊢
            exact ih (C + 1) (b - 1) last (by omega) hs

/-- `drain_skipped`: the consumed slots are the skipped malformed slots plus the records of the applied units. -/
theorem drain_skipped {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C b last, C ≤ P →
      (drainLoop cls rec G P F fuel C b last).next - C =
        (drainLoop cls rec G P F fuel C b last).skipped +
          ((drainLoop cls rec G P F fuel C b last).applied.map (·.size)).sum := by
  intro fuel
  induction fuel with
  | zero => intro C b last _; simp [drainLoop]
  | succ fuel ih =>
    intro C b last hC
    by_cases hP : P ≤ C
    · simp [drainLoop, hP]
    · by_cases hb : b = 0
      · simp [drainLoop, hP, hb]
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          have h := ih (C + 1) (b - 1) last (by omega)
          have hf := drain_facts cls rec G P F fuel (C + 1) (b - 1) last (by omega)
          simp only [drainLoop, hP, hb, hc, ↓reduceIte]
          have := hf.2.1
          omega
        | good size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf]
            · by_cases hbs : b < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs]
              · have hwl := window_length G P C
                have h := ih (C + size) (b - size) (max last (clampInt 0 (F - 1) delta)) (by omega)
                have hfa := drain_facts cls rec G P F fuel (C + size) (b - size)
                  (max last (clampInt 0 (F - 1) delta)) (by omega)
                simp only [drainLoop, hP, hb, hc, hw, hf, hbs, ↓reduceIte, and_self, List.map_cons,
                  List.sum_cons]
                have := hfa.2.1
                omega
          · have h := ih (C + 1) (b - 1) last (by omega)
            have hf := drain_facts cls rec G P F fuel (C + 1) (b - 1) last (by omega)
            simp only [drainLoop, hP, hb, hc, hw, ↓reduceIte]
            have := hf.2.1
            omega

/-- `applied_frames_monotone`: applied frames never decrease, start no earlier than the previous call's last
applied frame, and stay in `[0, F - 1]` when that frame does. -/
theorem applied_frames_monotone {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int) :
    ∀ fuel C b last,
      (∀ a ∈ (drainLoop cls rec G P F fuel C b last).applied, last ≤ a.frame) ∧
      ((drainLoop cls rec G P F fuel C b last).applied.Pairwise (fun a a' => a.frame ≤ a'.frame)) ∧
      (0 ≤ last → last ≤ F - 1 →
        ∀ a ∈ (drainLoop cls rec G P F fuel C b last).applied, 0 ≤ a.frame ∧ a.frame ≤ F - 1) := by
  intro fuel
  induction fuel with
  | zero => intro C b last; simp [drainLoop]
  | succ fuel ih =>
    intro C b last
    by_cases hP : P ≤ C
    · simp [drainLoop, hP]
    · by_cases hb : b = 0
      · simp [drainLoop, hP, hb]
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          have := ih (C + 1) (b - 1) last
          simp only [drainLoop, hP, hb, hc, ↓reduceIte]
          exact this
        | good size delta =>
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf]
            · by_cases hbs : b < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs]
              · obtain ⟨h1, h2, h3⟩ := ih (C + size) (b - size) (max last (clampInt 0 (F - 1) delta))
                simp only [drainLoop, hP, hb, hc, hw, hf, hbs, ↓reduceIte, and_self]
                refine ⟨?_, ?_, ?_⟩
                · intro a ha
                  rw [List.mem_cons] at ha
                  rcases ha with ha | ha
                  · subst ha; dsimp only; omega
                  · have := h1 a ha; omega
                · rw [List.pairwise_cons]
                  exact ⟨fun a ha => h1 a ha, h2⟩
                · intro h0 hl a ha
                  have hcl : 0 ≤ clampInt 0 (F - 1) delta ∧ clampInt 0 (F - 1) delta ≤ F - 1 := by
                    unfold clampInt
                    split <;> (try split) <;> omega
                  rw [List.mem_cons] at ha
                  rcases ha with ha | ha
                  · subst ha; dsimp only; omega
                  · exact h3 (by omega) (by omega) a ha
          · have := ih (C + 1) (b - 1) last
            simp only [drainLoop, hP, hb, hc, hw, ↓reduceIte]
            exact this

/-- The delta of the well-formed unit at slot `i`, if any. -/
def deltaAt {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P i : Nat) : Option Int :=
  match cls ((window G P i).map rec) with
  | .good _ delta => some delta
  | .bad => none

/-- `drain_exact`: when producers stamp nondecreasing times and every unit is on time (never late, in this call),
every applied unit applies exactly at its own delta, so its absolute frame is `pos + delta = when`
(`when_delta_ok`), independent of how a stream is split into calls. -/
theorem drain_exact {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int)
    (hmono : ∀ i j d d', i < j → deltaAt cls rec G P i = some d → deltaAt cls rec G P j = some d' → d ≤ d')
    (hlate : ∀ i d, deltaAt cls rec G P i = some d → 0 ≤ d) :
    ∀ fuel C b last, (∀ j d, C ≤ j → deltaAt cls rec G P j = some d → last ≤ d) →
      ∀ a ∈ (drainLoop cls rec G P F fuel C b last).applied, deltaAt cls rec G P a.start = some a.frame := by
  intro fuel
  induction fuel with
  | zero => intro C b last _ a ha; simp [drainLoop] at ha
  | succ fuel ih =>
    intro C b last hlast a ha
    by_cases hP : P ≤ C
    · simp [drainLoop, hP] at ha
    · by_cases hb : b = 0
      · simp [drainLoop, hP, hb] at ha
      · cases hc : cls ((window G P C).map rec) with
        | bad =>
          simp only [drainLoop, hP, hb, hc, ↓reduceIte] at ha
          exact ih (C + 1) (b - 1) last (fun j d hj hd => hlast j d (by omega) hd) a ha
        | good size delta =>
          have hdC : deltaAt cls rec G P C = some delta := by simp [deltaAt, hc]
          by_cases hw : 0 < size ∧ size ≤ (window G P C).length
          · by_cases hf : F ≤ delta
            · simp [drainLoop, hP, hb, hc, hw, hf] at ha
            · by_cases hbs : b < size
              · simp [drainLoop, hP, hb, hc, hw, hf, hbs] at ha
              · have h0 := hlate C delta hdC
                have hl := hlast C delta (Nat.le_refl _) hdC
                have hcl : clampInt 0 (F - 1) delta = delta := by
                  unfold clampInt
                  split <;> (try split) <;> omega
                have hfr : max last (clampInt 0 (F - 1) delta) = delta := by rw [hcl]; omega
                simp only [drainLoop, hP, hb, hc, hw, hf, hbs, ↓reduceIte, and_self, hfr] at ha
                rw [List.mem_cons] at ha
                rcases ha with ha | ha
                · subst ha; exact hdC
                · apply ih (C + size) (b - size) delta _ a ha
                  intro j d hj hd
                  exact hmono C j delta d (by omega) hdC hd
          · simp only [drainLoop, hP, hb, hc, hw, ↓reduceIte] at ha
            exact ih (C + 1) (b - 1) last (fun j d hj hd => hlast j d (by omega) hd) a ha

/-- The grammar soundness the classifier must have: a verdict of a unit of `n` records is a valid unit. -/
def Sound {R : Type} (Valid : List R → Nat → Prop) (cls : List R → Cls) : Prop :=
  ∀ w n d, cls w = .good n d → Valid w n

/-- The records of an applied unit, which the event template applies together at the unit's frame. -/
def unitRecords {R : Type} (rec : Nat → R) (a : Applied) : List R :=
  (List.range a.size).map (fun j => rec (a.start + j))

/-- `group_atomic`: every applied unit is a valid unit of the grammar for any classifier sound for it, and the
template applies all of its records together at the unit's frame; malformed units are skipped and apply nothing.
A group is therefore applied whole or not at all. -/
theorem group_atomic {R : Type} (Valid : List R → Nat → Prop) (cls : List R → Cls) (hs : Sound Valid cls)
    (rec : Nat → R) (G P : Nat) (F : Int) (fuel C b : Nat) (last : Int) (hC : C ≤ P) :
    ∀ a ∈ (drainLoop cls rec G P F fuel C b last).applied,
      Valid ((window G P a.start).map rec) a.size ∧ (unitRecords rec a).length = a.size ∧
      unitRecords rec a = ((window G P a.start).map rec).take a.size := by
  intro a ha
  obtain ⟨d, h1, h2, h3, h4, h5⟩ := (drain_facts cls rec G P F fuel C b last hC).2.2.2.2.1 a ha
  have hP := (drain_facts cls rec G P F fuel C b last hC).2.2.1
  refine ⟨hs _ _ _ h1, by simp [unitRecords], ?_⟩
  unfold unitRecords window
  rw [← List.map_take, ← List.map_take]
  rw [List.take_range]
  have : min a.size (min G (P - a.start)) = a.size := by omega
  rw [this, List.map_map]
  rfl

/-- `drain_within_prefix`: the drain reads only slots inside the published prefix `[C, P)`, whatever their
contents and whatever the grammar. -/
theorem drain_within_prefix {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int)
    (fuel C b : Nat) (last : Int) (hC : C ≤ P) :
    ∀ x ∈ (drainLoop cls rec G P F fuel C b last).reads, C ≤ x ∧ x < P :=
  (drain_facts cls rec G P F fuel C b last hC).1

/-- `malformed_skipped`: every malformed unit is skipped one slot at a time at a cost of one budget slot, and the
drain stops only at the end of the published prefix (including an empty one), at the budget after spending all
of it, at a well-formed unit that does not fit the budget left, or at a well-formed future unit. -/
theorem malformed_skipped {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (F : Int)
    (fuel C b : Nat) (last : Int) (hC : C ≤ P) (hfuel : b ≤ fuel) :
    ((drainLoop cls rec G P F fuel C b last).stop = .budget → (drainLoop cls rec G P F fuel C b last).left = 0) ∧
    (drainLoop cls rec G P F fuel C b last).next - C =
      (drainLoop cls rec G P F fuel C b last).skipped +
        ((drainLoop cls rec G P F fuel C b last).applied.map (·.size)).sum ∧
    (match (drainLoop cls rec G P F fuel C b last).stop with
      | .endOfPrefix => (drainLoop cls rec G P F fuel C b last).next = P
      | .budget => True
      | .noFit => ∃ size delta,
          cls ((window G P (drainLoop cls rec G P F fuel C b last).next).map rec) = .good size delta ∧ 0 < size ∧
          size ≤ (window G P (drainLoop cls rec G P F fuel C b last).next).length ∧ delta < F ∧
          (drainLoop cls rec G P F fuel C b last).left < size
      | .future => ∃ size delta,
          cls ((window G P (drainLoop cls rec G P F fuel C b last).next).map rec) = .good size delta ∧ 0 < size ∧
          size ≤ (window G P (drainLoop cls rec G P F fuel C b last).next).length ∧ F ≤ delta) :=
  ⟨drain_budget_stop cls rec G P F fuel C b last hfuel, drain_skipped cls rec G P F fuel C b last hC,
    (drain_facts cls rec G P F fuel C b last hC).2.2.2.2.2.2⟩

/-- The stamped events of a call from its drain: every applied unit at absolute frame `pos + frame`. -/
def schedule (pos : Nat) (o : DrainOut) : List (Nat × Applied) := o.applied.map (fun a => (pos + a.frame.toNat, a))

/-- `schedule_on_time`: a call of `n` frames whose previous applied frame lies in `[0, n - 1]` stamps every
applied unit inside its own frames, which is the on-time hypothesis of `split_invariant`; with `drain_exact` each
stamp is the unit's own `when`. -/
theorem schedule_on_time {R : Type} (cls : List R → Cls) (rec : Nat → R) (G P : Nat) (n : Nat)
    (fuel C b : Nat) (last : Int) (pos : Nat) (h0 : 0 ≤ last) (hl : last ≤ (n : Int) - 1) :
    OnTime (schedule pos (drainLoop cls rec G P (n : Int) fuel C b last)) pos n := by
  intro e he
  unfold schedule at he
  rw [List.mem_map] at he
  obtain ⟨a, ha, hae⟩ := he
  have := (applied_frames_monotone cls rec G P (n : Int) fuel C b last).2.2 h0 hl a ha
  subst hae
  simp only
  omega

end AdspCertificates

-- Axiom audit: one report for every theorem above.
#print axioms AdspCertificates.bmod_of_inR
#print axioms AdspCertificates.toInt_ofInt_of_inR
#print axioms AdspCertificates.mask_toNat
#print axioms AdspCertificates.mask_range
#print axioms AdspCertificates.clamp_range
#print axioms AdspCertificates.exact_eval_eq_word_eval
#print axioms AdspCertificates.modular_range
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
#print axioms AdspCertificates.spaced_mul_le
#print axioms AdspCertificates.spaced_count_le
#print axioms AdspCertificates.periodic_total_le
#print axioms AdspCertificates.fade_total_le
#print axioms AdspCertificates.segments_count_le
#print axioms AdspCertificates.segProg_bound
#print axioms AdspCertificates.covers_sum
#print axioms AdspCertificates.cost_segments_le
#print axioms AdspCertificates.cost_blocks_le
#print axioms AdspCertificates.frameAt_pos
#print axioms AdspCertificates.runCall_pos
#print axioms AdspCertificates.runCall_add
#print axioms AdspCertificates.runCall_congr
#print axioms AdspCertificates.filter_append_outside
#print axioms AdspCertificates.filter_append_outside_left
#print axioms AdspCertificates.split_invariant
#print axioms AdspCertificates.split_invariant_seq
#print axioms AdspCertificates.applyAt_none
#print axioms AdspCertificates.duePeriodic_id
#print axioms AdspCertificates.dueFades_id
#print axioms AdspCertificates.phase2_id
#print axioms AdspCertificates.roomP_adv
#print axioms AdspCertificates.roomF_adv
#print axioms AdspCertificates.roomP_mono
#print axioms AdspCertificates.roomF_mono
#print axioms AdspCertificates.applyAt_pos_ps
#print axioms AdspCertificates.runCall_succ
#print axioms AdspCertificates.quietRun_succ
#print axioms AdspCertificates.runCall_quiet
#print axioms AdspCertificates.nextStamp_bounds
#print axioms AdspCertificates.minDue_bounds
#print axioms AdspCertificates.minFade_bounds
#print axioms AdspCertificates.segLen_props
#print axioms AdspCertificates.quietRun_effects
#print axioms AdspCertificates.progLt_start
#print axioms AdspCertificates.ok_applyAt
#print axioms AdspCertificates.ctrLt_due
#print axioms AdspCertificates.progLt_due
#print axioms AdspCertificates.runSeg_eq_runCall
#print axioms AdspCertificates.buf_step
#print axioms AdspCertificates.block_step_frames
#print axioms AdspCertificates.bufOk_due
#print axioms AdspCertificates.bufOk_adv
#print axioms AdspCertificates.bufOk_frame
#print axioms AdspCertificates.ring_wrap_ok
#print axioms AdspCertificates.occ_push
#print axioms AdspCertificates.occ_pop
#print axioms AdspCertificates.ring_no_overflow
#print axioms AdspCertificates.when_delta_ok
#print axioms AdspCertificates.slot_ne
#print axioms AdspCertificates.contents_push1
#print axioms AdspCertificates.contents_pop1
#print axioms AdspCertificates.ring_fifo
#print axioms AdspCertificates.pushN_cons
#print axioms AdspCertificates.contents_pushN
#print axioms AdspCertificates.writes_at
#print axioms AdspCertificates.writes_invisible
#print axioms AdspCertificates.contents_release
#print axioms AdspCertificates.ring_protocol
#print axioms AdspCertificates.occ_refines
#print axioms AdspCertificates.slot_refines
#print axioms AdspCertificates.window_bounds
#print axioms AdspCertificates.window_length
#print axioms AdspCertificates.drain_facts
#print axioms AdspCertificates.drain_budget_stop
#print axioms AdspCertificates.drain_skipped
#print axioms AdspCertificates.applied_frames_monotone
#print axioms AdspCertificates.drain_exact
#print axioms AdspCertificates.group_atomic
#print axioms AdspCertificates.drain_within_prefix
#print axioms AdspCertificates.malformed_skipped
#print axioms AdspCertificates.schedule_on_time
