import Init

/-!
# Ed25519 and X25519 hand models

The field formulas model `exp.crypto` and `acr_tls` over residues modulo p.
Closed calculations use the numerical RFC parameters. The Euler residue is
computed in the kernel; the step from that residue to nonsquareness and field
cancellation uses Fermat's identity as an explicit hypothesis.

The scalar proofs model `exp.crypto_scalar25519` over integer limbs. They
prove congruence of the complete arithmetic schedule. The final stage has an
explicit input range contract; this file does not prove range propagation
through the whole schedule or byte packing. No machine-level constant-time
claim or extracted source correspondence is made.
-/

namespace Ed25519Proofs

abbrev p : Nat := 2^255 - 19
def d : Nat := 37095705934669439343138083508754565189542113879843219016388785533085940283555
def bx : Nat := 15112221349535400772501151409588531511454012693041857206046113283949847762202
def byCoord : Nat := 46316835694926478169428394003475163141307993866256225615783033603165251855960
def sqrtM1 : Nat := 19681161376707505956807079304988542015446066515923890162744021073123829784752

def powMod (x : Nat) : Nat → Nat → Nat
  | 0, _ => 1
  | fuel + 1, n =>
    let y := powMod x fuel (n / 2)
    let z := y * y % p
    if n % 2 = 0 then z else z * x % p

theorem powMod_spec (x fuel n : Nat) (h : n < 2^fuel) :
    powMod x fuel n = x^n % p := by
  induction fuel generalizing n with
  | zero =>
    have : n = 0 := by simpa using h
    subst n
    rfl
  | succ fuel ih =>
    have hhalf : n / 2 < 2^fuel := by rw [Nat.pow_succ] at h; omega
    have hn : n / 2 * 2 + n % 2 = n := by omega
    have hs : x^(n / 2) * x^(n / 2) = x^(n / 2 * 2) := by
      rw [Nat.pow_mul, Nat.pow_succ, Nat.pow_one]
    rw [powMod, ih _ hhalf, Nat.mod_mul_mod, Nat.mul_mod_mod, hs]
    split
    · congr 2 <;> omega
    · rw [Nat.mod_mul_mod, ← Nat.pow_succ]
      congr 2 <;> omega

theorem ed_parameter_residues :
    (121666 * d + 121665) % p = 0 ∧
    (5 * byCoord) % p = 4 ∧ (sqrtM1^2 + 1) % p = 0 := by decide

theorem ed_d_euler : d^((p - 1) / 2) % p = p - 1 := by
  rw [← powMod_spec d 254 _ (by decide)]
  decide +kernel

/-- A square root would have nonzero residue, and raising its square to
    `(p-1)/2` contradicts Fermat's identity for that residue. -/
theorem ed_d_nonsquare
    (fermat : ∀ r : Nat, r % p ≠ 0 → r^(p - 1) % p = 1)
    (r : Nat) : r^2 % p ≠ d := by
  intro hr
  have hn : r % p ≠ 0 := by
    intro hz
    rw [Nat.pow_mod, hz] at hr
    exact (show (0 : Nat) ≠ d by decide) hr
  have he : (r^2)^((p - 1) / 2) % p = p - 1 := by
    rw [Nat.pow_mod, hr, ed_d_euler]
  rw [← Nat.pow_mul, show 2 * ((p - 1) / 2) = p - 1 by decide, fermat r hn] at he
  exact (show (1 : Nat) ≠ p - 1 by decide) he

theorem ed_base_on_curve :
    ((byCoord^2 : Int) - (bx^2 : Int) - (1 + (d : Int) * bx^2 * byCoord^2)) % p = 0 := by
  decide

/-! ## Extended Edwards formulas -/

section Edwards

abbrev F := Fin p

def inverse (z : F) : F := Fin.ofNat p (powMod z.val 255 (p-2))

-- Cancellation is kept explicit, separate from the curve formula proof.
def InverseLaw : Prop := ∀ z : F, z ≠ 0 → z * inverse z = 1

theorem ed_field_from_fermat (fermat : ∀ r : Nat, r % p ≠ 0 → r^(p - 1) % p = 1) :
    InverseLaw ∧ (∀ r : F, r^2 ≠ Fin.ofNat p d) ∧ (Fin.ofNat p sqrtM1)^2 = -1 := by
  refine ⟨?_, ?_, by decide +kernel⟩
  · intro z hz
    have hn : z.val % p ≠ 0 := by
      rw [Nat.mod_eq_of_lt z.isLt]
      intro h
      apply hz
      exact Fin.ext h
    apply Fin.ext
    change (z * inverse z).val = 1
    rw [Fin.val_mul, inverse, Fin.val_ofNat, Nat.mul_mod_mod,
      powMod_spec _ _ _ (by decide), Nat.mul_mod_mod, ← Nat.pow_succ']
    exact fermat _ hn
  · intro r hr
    have hv := congrArg Fin.val hr
    rw [Fin.val_pow, Fin.val_ofNat, show d % p = d by decide] at hv
    exact ed_d_nonsquare fermat _ hv

theorem residue_zero_factor (invLaw : InverseLaw) (a b : F) (h : a*b = 0) : a = 0 ∨ b = 0 := by
  by_cases ha : a = 0
  · exact Or.inl ha
  · have hinv := invLaw a ha
    exact Or.inr (by grind)

structure Extended (F : Type) where
  x : F
  y : F
  z : F
  t : F

def affineCurve (δ x y : F) : Prop := y^2 - x^2 = 1 + δ * x^2 * y^2

abbrev onCurve (δ : F) (q : Extended F) : Prop :=
  q.z ≠ 0 ∧ q.x * q.y = q.z * q.t ∧ q.y^2 - q.x^2 = q.z^2 + δ * q.t^2

def lift (x y : F) : Extended F := ⟨x, y, 1, x * y⟩
def scale (k : F) (q : Extended F) : Extended F := ⟨k*q.x, k*q.y, k*q.z, k*q.t⟩
def identity : Extended F := lift 0 1
def neg (q : Extended F) : Extended F := ⟨-q.x, q.y, q.z, -q.t⟩

def finish (e f g h : F) : Extended F := ⟨e*f, g*h, f*g, e*h⟩

def edAdd (δ : F) (u v : Extended F) : Extended F :=
  let a := (u.y - u.x) * (v.y - v.x)
  let b := (u.y + u.x) * (v.y + v.x)
  let c := (2 * δ) * (u.t * v.t)
  let dd := 2 * (u.z * v.z)
  finish (b-a) (dd-c) (dd+c) (b+a)

def edDouble (u : Extended F) : Extended F :=
  let a := u.x^2
  let b := u.y^2
  let c := 2 * u.z^2
  let g := -a + b
  ⟨((u.x + u.y)^2-a-b)*(g-c), g*(-a-b), (g-c)*g, ((u.x + u.y)^2-a-b)*(-a-b)⟩

def combMadd (u : Extended F) (qp qm qt : F) : Extended F :=
  let a := (u.y - u.x) * qm
  let b := (u.y + u.x) * qp
  let c := u.t * qt
  let dd := u.z + u.z
  finish (b-a) (dd-c) (dd+c) (b+a)

theorem ed_comb_madd (δ : F) (u : Extended F) (x y : F) :
    combMadd u (y+x) (y-x) (2*δ*(x*y)) = edAdd δ u (lift x y) := by
  cases u
  simp only [combMadd, edAdd, lift, finish]
  congr 1 <;> grind

theorem ed_add_invariant (δ : F) (u v : Extended F) :
    (edAdd δ u v).x * (edAdd δ u v).y = (edAdd δ u v).z * (edAdd δ u v).t := by
  unfold edAdd finish
  grind

theorem ed_double_invariant (u : Extended F) :
    (edDouble u).x * (edDouble u).y = (edDouble u).z * (edDouble u).t := by
  unfold edDouble
  grind

theorem ed_denominators (invLaw : InverseLaw) (δ i x y u v : F) (hi : i^2 = -1)
    (ns : ∀ r : F, r^2 ≠ δ) (h₁ : affineCurve δ x y) (h₂ : affineCurve δ u v) :
    1 - δ*x*y*u*v ≠ 0 ∧ 1 + δ*x*y*u*v ≠ 0 := by
  have hn (hk : (δ*x*y*u*v)^2 = 1) : False := by
    unfold affineCurve at h₁ h₂
    have factor : (δ*x^2*v^2 - 1) * (δ*y^2*v^2 + 1) = 0 := by
      calc
        _ = δ^2*x^2*y^2*v^2*(v^2-1) - δ*v^2 - 1 := by grind -hom only
        _ = (δ*x*y*u*v)^2*(1+δ*v^2) - δ*v^2 - 1 := by grind -hom only
        _ = 0 := by grind -hom only
    rcases residue_zero_factor invLaw _ _ factor with h | h
    · exact ns (δ*x*v) (by grind -hom only)
    · exact ns (i*δ*y*v) (by grind -hom only)
  constructor <;> intro hz <;> exact hn (by grind -hom only)

-- Cross-multiplied affine group law on the normalized representatives.
theorem ed_add_affine (δ x y u v : F) :
    let q := edAdd δ (lift x y) (lift u v)
    let k := δ*x*y*u*v
    q.x*(1+k) = q.z*(x*v+y*u) ∧ q.y*(1-k) = q.z*(y*v+x*u) := by
  unfold edAdd lift finish
  constructor <;> grind

theorem ed_add_scale (δ a b : F) (u v : Extended F) :
    edAdd δ (scale a u) (scale b v) = scale ((a*b)^2) (edAdd δ u v) := by
  cases u
  cases v
  simp only [edAdd, scale, finish]
  congr 1 <;> grind

theorem ed_double_is_add (δ : F) (q : Extended F) (h : onCurve δ q) :
    edAdd δ q q = scale (-4) (edDouble q) := by
  obtain ⟨_, _, hc⟩ := h
  unfold edDouble edAdd scale finish
  rw [Extended.mk.injEq]
  refine ⟨?_, ?_, ?_, ?_⟩ <;> grind -hom only

theorem ed_identity_law (δ : F) (q : Extended F) (h : q.x*q.y = q.z*q.t) :
    edAdd δ q identity = scale (4*q.z) q := by
  unfold edAdd identity lift scale finish
  rw [Extended.mk.injEq]
  refine ⟨?_, ?_, ?_, ?_⟩ <;> grind -hom only

theorem ed_negation_law (δ : F) (q : Extended F) (h : onCurve δ q) :
    let r := edAdd δ q (neg q)
    r.x = 0 ∧ r.y = r.z := by
  obtain ⟨_, hxy, hc⟩ := h
  unfold edAdd neg finish
  dsimp
  constructor <;> grind

theorem ed_add_closed_affine (invLaw : InverseLaw) (δ i x y u v : F) (hi : i^2 = -1)
    (ns : ∀ r : F, r^2 ≠ δ) (h₁ : affineCurve δ x y) (h₂ : affineCurve δ u v) :
    onCurve δ (edAdd δ (lift x y) (lift u v)) := by
  obtain ⟨hf, hg⟩ := ed_denominators invLaw δ i x y u v hi ns h₁ h₂
  refine ⟨?_, ed_add_invariant .., ?_⟩
  · unfold edAdd lift finish
    dsimp
    intro hz
    rcases residue_zero_factor invLaw _ _ hz with hz | hz <;> grind
  · unfold edAdd lift finish affineCurve at *
    dsimp
    grind -hom (splits := 0) only

theorem ed_normalize (invLaw : InverseLaw) (δ : F) (q : Extended F) (h : onCurve δ q) :
    let x := q.x * inverse q.z
    let y := q.y * inverse q.z
    q = scale q.z (lift x y) ∧ affineCurve δ x y := by
  obtain ⟨hz, hxy, hc⟩ := h
  have hi := invLaw q.z hz
  refine ⟨?_, ?_⟩
  · cases q
    simp only [scale, lift] at hi hxy ⊢
    congr 1 <;> grind
  · unfold affineCurve
    grind

theorem ed_scale_closed (invLaw : InverseLaw) (δ k : F) (q : Extended F) (hk : k ≠ 0) (hq : onCurve δ q) :
    onCurve δ (scale k q) := by
  obtain ⟨hz, hxy, hc⟩ := hq
  unfold onCurve scale
  dsimp
  refine ⟨?_, ?_, ?_⟩
  · intro h
    exact (residue_zero_factor invLaw _ _ h).elim hk hz
  · grind
  · grind

theorem ed25519_group_law (invLaw : InverseLaw) (δ i : F) (u v : Extended F)
    (hi : i^2 = -1) (ns : ∀ r : F, r^2 ≠ δ)
    (hu : onCurve δ u) (hv : onCurve δ v) :
    onCurve δ (edAdd δ u v) ∧
    (let x := u.x*inverse u.z; let y := u.y*inverse u.z
     let s := v.x*inverse v.z; let t := v.y*inverse v.z
     let q := edAdd δ u v; let k := δ*x*y*s*t
     q.x*(1+k) = q.z*(x*t+y*s) ∧ q.y*(1-k) = q.z*(y*t+x*s)) := by
  obtain ⟨eu, cu⟩ := ed_normalize invLaw δ u hu
  obtain ⟨ev, cv⟩ := ed_normalize invLaw δ v hv
  dsimp at eu ev cu cv ⊢
  have eq : edAdd δ u v = scale ((u.z*v.z)^2)
      (edAdd δ (lift (u.x*inverse u.z) (u.y*inverse u.z))
        (lift (v.x*inverse v.z) (v.y*inverse v.z))) := by
    conv => lhs; rw (occs := [1]) [eu]; rw (occs := [1]) [ev]
    exact ed_add_scale ..
  rw [eq]
  refine ⟨ed_scale_closed invLaw δ _ _ ?_
    (ed_add_closed_affine invLaw δ i _ _ _ _ hi ns cu cv), ?_⟩
  · intro hz
    have hm (h : u.z*v.z = 0) : False := (residue_zero_factor invLaw _ _ h).elim hu.1 hv.1
    exact (residue_zero_factor invLaw _ _ (show (u.z*v.z)*(u.z*v.z) = 0 by grind)).elim hm hm
  · have ⟨hx, hy⟩ := ed_add_affine δ (u.x*inverse u.z) (u.y*inverse u.z)
      (v.x*inverse v.z) (v.y*inverse v.z)
    have scaledCross (k a b c e : F) (h : a*b = c*e) : (k*a)*b = (k*c)*e := by
      calc
        _ = k*(a*b) := by grind -hom only
        _ = k*(c*e) := congrArg (k*·) h
        _ = _ := by grind -hom only
    exact ⟨scaledCross _ _ _ _ _ hx, scaledCross _ _ _ _ _ hy⟩

theorem ed_double_closed (invLaw : InverseLaw) (δ i : F) (q : Extended F)
    (hi : i^2 = -1) (ns : ∀ r : F, r^2 ≠ δ) (hq : onCurve δ q) :
    onCurve δ (edDouble q) := by
  have hc := (ed25519_group_law invLaw δ i q q hi ns hq hq).1
  rw [ed_double_is_add δ q hq] at hc
  have h4 : (-4 : F) ≠ 0 := by decide
  have hInv := invLaw (-4) h4
  have hInvNZ : inverse (-4) ≠ 0 := by
    intro hz
    rw [hz] at hInv
    exfalso
    grind -hom only
  have hEq : scale (inverse (-4)) (scale (-4) (edDouble q)) = edDouble q := by
    generalize edDouble q = r
    cases r
    simp only [scale, Extended.mk.injEq]
    refine ⟨?_, ?_, ?_, ?_⟩ <;> grind -hom only
  rw [← hEq]
  exact ed_scale_closed invLaw δ _ _ hInvNZ hc

end Edwards

def double8 (q : Extended F) : Extended F := edDouble (edDouble (edDouble q))
def edBase : Extended F := lift (Fin.ofNat p bx) (Fin.ofNat p byCoord)

def smallOrderCheck (q : Extended F) : Bool :=
  let s := double8 q
  decide (s.x = 0 ∧ s.y = s.z)

theorem ed_base_residue_curve : onCurve (Fin.ofNat p d) edBase := by decide +kernel

theorem ed_eight_base_nonidentity : (double8 edBase).z ≠ 0 ∧ smallOrderCheck edBase = false := by
  decide +kernel

def edTorsionWitnesses : List (Extended F) :=
  let i := Fin.ofNat p sqrtM1
  let x : F := 43496726750457979451437558183816721346016168361625936758514574428539776020131
  let y : F := 55188659117513257062467267217118295137698188065244968500265048394206261417927
  [lift 0 1, lift 0 (-1), lift i 0, lift (-i) 0,
   lift x y, lift (-x) y, lift x (-y), lift (-x) (-y)]

theorem ed_small_order_eight_witnesses :
    ∀ q ∈ edTorsionWitnesses, onCurve (Fin.ofNat p d) q ∧
      (double8 q).z ≠ 0 ∧ smallOrderCheck q = true := by
  have check : (edTorsionWitnesses.map (fun q =>
      decide (onCurve (Fin.ofNat p d) q ∧ (double8 q).z ≠ 0 ∧ smallOrderCheck q = true))).all id = true := by
    decide +kernel
  intro q hq
  exact of_decide_eq_true (List.all_eq_true.mp check _ (List.mem_map_of_mem hq))

-- The two canonicality guards in ed-decode-point, once square-root
-- recovery has produced a candidate. This does not model root recovery.
def decodeCanonical (rawY : Nat) (zeroX sign : Bool) : Bool :=
  (rawY == rawY % p) && !(zeroX && sign)

theorem ed_decode_canonical (rawY : Nat) (zeroX sign : Bool) :
    decodeCanonical rawY zeroX sign = true ↔ rawY < p ∧ (zeroX = true → sign = false) := by
  have hp : 0 < p := by decide
  have hy : rawY = rawY % p ↔ rawY < p := by
    constructor
    · intro h
      exact h ▸ Nat.mod_lt rawY hp
    · intro h
      exact (Nat.mod_eq_of_lt h).symm
  cases zeroX <;> cases sign <;> simp [decodeCanonical, hy]

/-! ## RFC 7748 scalar and swap -/

-- The middle 30 bytes are taken as a single little-endian integer.
def clamp (lo : UInt8) (mid : Nat) (hi : UInt8) : Nat :=
  (lo &&& 248).toNat + 256 * mid + 2^248 * ((hi &&& 127) ||| 64).toNat

set_option maxRecDepth 4096 in
theorem x25519_clamp (lo : UInt8) (mid : Nat) (hi : UInt8) (hm : mid < 2^240) :
    clamp lo mid hi % 8 = 0 ∧ 2^254 ≤ clamp lo mid hi ∧ clamp lo mid hi ≤ 2^255 - 8 := by
  have hlo : ∀ b : Fin 256, (b.val &&& 248) % 8 = 0 := by decide
  have hhi : ∀ b : Fin 256,
      64 ≤ ((b.val &&& 127) ||| 64) ∧ ((b.val &&& 127) ||| 64) < 128 := by decide
  have h₀ : (lo &&& 248).toNat % 8 = 0 := by
    rw [UInt8.toNat_and]
    exact hlo ⟨lo.toNat, lo.toBitVec.isLt⟩
  have h₁ : 64 ≤ ((hi &&& 127) ||| 64).toNat ∧ ((hi &&& 127) ||| 64).toNat < 128 := by
    simp only [UInt8.toNat_and, UInt8.toNat_or]
    exact hhi ⟨hi.toNat, hi.toBitVec.isLt⟩
  have hl := (lo &&& 248).toBitVec.isLt
  change (lo &&& 248).toNat < 256 at hl
  unfold clamp
  omega

-- The current Alien source uses XOR with 64 after masking with 127.
-- For top byte 64 (and all other bytes zero) this produces scalar zero.
theorem alien_clamp_xor_counterexample :
    ((64 : UInt8) &&& 127 ^^^ 64).toNat = 0 ∧ clamp 0 0 64 = 2^254 := by decide

def cswap (bit : Bool) (a b : BitVec w) : BitVec w × BitVec w :=
  let mask := -(if bit then 1 else 0)
  let delta := mask &&& (a ^^^ b)
  (a ^^^ delta, b ^^^ delta)

theorem x25519_cswap (bit : Bool) (a b : BitVec w) :
    cswap bit a b = (if bit then (b, a) else (a, b)) := by
  cases bit with
  | false => simp [cswap]
  | true =>
    change (a ^^^ ((-(1 : BitVec w)) &&& (a ^^^ b)),
      b ^^^ ((-(1 : BitVec w)) &&& (a ^^^ b))) = (b, a)
    have mask : -(1 : BitVec w) = BitVec.allOnes w := BitVec.neg_one_eq_allOnes
    rw [mask, BitVec.allOnes_and]
    have cancel (x y : BitVec w) : x ^^^ (x ^^^ y) = y := by
      rw [← BitVec.xor_assoc, BitVec.xor_self, BitVec.zero_xor]
    rw [cancel a b, BitVec.xor_comm a b, cancel b a]

theorem x25519_cswap_involution (bit : Bool) (a b : BitVec w) :
    cswap bit (cswap bit a b).1 (cswap bit a b).2 = (a, b) := by
  cases bit <;> simp [x25519_cswap]

section Montgomery

abbrev XZ (K : Type) := K × K
abbrev LadderState (K : Type) := XZ K × XZ K

def xDouble (q : XZ F) : XZ F :=
  let aa := (q.1+q.2)^2
  let bb := (q.1-q.2)^2
  let e := aa-bb
  (aa*bb, e*(aa+121665*e))

def xDiffAdd (u : F) (q r : XZ F) : XZ F :=
  let da := (r.1-r.2)*(q.1+q.2)
  let cb := (r.1+r.2)*(q.1-q.2)
  ((da+cb)^2, u*(da-cb)^2)

def swapPair (bit : Bool) (s : LadderState F) : LadderState F :=
  if bit then (s.2, s.1) else s

def montStep (u : F) (s : LadderState F) : LadderState F :=
  (xDouble s.1, xDiffAdd u s.1 s.2)

-- The carried swap is exactly the RFC update; orienting the state after each
-- bit is equivalent to delaying that swap until the next bit (or the end).
def ladderStep (u : F) (s : LadderState F) (bit : Bool) : LadderState F :=
  swapPair bit (montStep u (swapPair bit s))

theorem x25519_ladder_swap_schedule (u : F) (s : LadderState F) (old bit : Bool) :
    swapPair bit (montStep u (swapPair (old ^^ bit) s)) =
      ladderStep u (swapPair old s) bit := by
  cases old <;> cases bit <;> cases s <;> rfl

def ladder (u : F) (bits : List Bool) : LadderState F :=
  bits.foldl (ladderStep u) ((1,0), (u,1))

def axis (q : XZ F) : Prop := q.1 = 0 ∨ q.2 = 0
def diagonal (q : XZ F) : Prop := q.1^2 = q.2^2

theorem xdouble_axis {q : XZ F} (h : axis q) : axis (xDouble q) := by
  unfold axis xDouble at *
  dsimp
  right
  rcases h with h | h <;> grind

theorem xdouble_diagonal {q : XZ F} (h : diagonal q) : axis (xDouble q) := by
  unfold axis diagonal xDouble at *
  dsimp
  left
  grind

theorem xdiffadd_diag (u : F) (q r : XZ F) (hu : u^2 = 1)
    (h : (axis q ∧ diagonal r) ∨ (diagonal q ∧ axis r)) : diagonal (xDiffAdd u q r) := by
  unfold axis diagonal xDiffAdd at *
  dsimp
  rcases h with ⟨h | h, hr⟩ | ⟨hq, h | h⟩ <;> grind (splits := 0)

theorem list_snoc_induction {α : Type} {P : List α → Prop} (xs : List α)
    (base : P []) (step : ∀ ys y, P ys → P (ys ++ [y])) : P xs := by
  have rev (ys : List α) : P ys.reverse := by
    induction ys with
    | nil => exact base
    | cons y ys ih => rw [List.reverse_cons]; exact step _ _ ih
  simpa only [List.reverse_reverse] using rev xs.reverse

theorem ladder_01_state (u : F) (hu : u^2 = 1) (bits : List Bool) :
    (axis (ladder u bits).1 ∧ diagonal (ladder u bits).2) ∨
    (diagonal (ladder u bits).1 ∧ axis (ladder u bits).2) := by
  induction bits using list_snoc_induction with
  | base => exact Or.inl ⟨Or.inr rfl, by change u^2 = (1 : F)^2; rw [hu]; decide⟩
  | step bits bit ih =>
    have hs (s : LadderState F) (h : (axis s.1 ∧ diagonal s.2) ∨ (diagonal s.1 ∧ axis s.2)) :
        axis (montStep u s).1 ∧ diagonal (montStep u s).2 := by
      exact ⟨h.elim (fun h => xdouble_axis h.1) (fun h => xdouble_diagonal h.1),
        xdiffadd_diag u _ _ hu h⟩
    have swapped : (axis (ladder u bits).2 ∧ diagonal (ladder u bits).1) ∨
        (diagonal (ladder u bits).2 ∧ axis (ladder u bits).1) :=
      ih.elim (fun h => Or.inr ⟨h.2,h.1⟩) (fun h => Or.inl ⟨h.2,h.1⟩)
    have step : ladder u (bits ++ [bit]) = ladderStep u (ladder u bits) bit := by
      simp [ladder, List.foldl_append]
    rw [step]
    cases bit
    · exact Or.inl (hs _ ih)
    · obtain ⟨h₁,h₂⟩ := hs ((ladder u bits).2, (ladder u bits).1) swapped
      exact Or.inr ⟨h₂,h₁⟩

theorem ladder_0_state (bits : List Bool) :
    axis (ladder (0 : F) bits).1 ∧ axis (ladder (0 : F) bits).2 := by
  induction bits using list_snoc_induction with
  | base => exact ⟨Or.inr rfl, Or.inl rfl⟩
  | step bits bit ih =>
    have step : ladder (0 : F) (bits ++ [bit]) = ladderStep 0 (ladder 0 bits) bit := by
      simp [ladder, List.foldl_append]
    have diff (a b : XZ F) : axis (xDiffAdd 0 a b) := by
      right
      unfold xDiffAdd
      grind
    rw [step]
    cases bit
    · exact ⟨xdouble_axis ih.1, diff _ _⟩
    · exact ⟨diff _ _, xdouble_axis ih.2⟩

theorem x25519_low_order_zero_or_unit (u : F) (bits : List Bool) (hu : u = 0 ∨ u^2 = 1) :
    axis (ladder u (bits ++ [false])).1 := by
  rcases hu with rfl | hu
  · exact (ladder_0_state _).1
  · have h := ladder_01_state u hu bits
    have step : (ladder u (bits ++ [false])).1 = xDouble (ladder u bits).1 := by
      simp [ladder, List.foldl_append, ladderStep, swapPair, montStep]
    rw [step]
    exact h.elim (fun h => xdouble_axis h.1) (fun h => xdouble_diagonal h.1)

def scaleXZ (k : F) (q : XZ F) : XZ F := (k*q.1, k*q.2)

def SharesState (s t : LadderState F) : Prop :=
  ∃ a b : F, s = (scaleXZ a t.1, scaleXZ b t.2)

theorem double_scale (q : XZ F) (a : F) : xDouble (scaleXZ a q) = scaleXZ (a^4) (xDouble q) := by
  simp only [xDouble, scaleXZ, Prod.mk.injEq]
  constructor <;> grind

theorem diffadd_scale (u : F) (q r : XZ F) (a b : F) :
    xDiffAdd u (scaleXZ a q) (scaleXZ b r) = scaleXZ ((a*b)^2) (xDiffAdd u q r) := by
  simp only [xDiffAdd, scaleXZ, Prod.mk.injEq]
  constructor <;> grind

theorem ladderStep_shares (u : F) (s t : LadderState F) (bit : Bool) (h : SharesState s t) :
    SharesState (ladderStep u s bit) (ladderStep u t bit) := by
  obtain ⟨a, b, rfl⟩ := h
  cases bit
  · exact ⟨a^4, (a*b)^2, by
      simp only [ladderStep, swapPair, montStep, Bool.false_eq_true, ite_false, double_scale, diffadd_scale]⟩
  · exact ⟨(b*a)^2, b^4, by
      simp only [ladderStep, swapPair, montStep, ite_true, double_scale, diffadd_scale]⟩

theorem shares_trans (s t v : LadderState F) (h₁ : SharesState s t) (h₂ : SharesState t v) :
    SharesState s v := by
  obtain ⟨a,b,rfl⟩ := h₁
  obtain ⟨c,d,rfl⟩ := h₂
  refine ⟨a*c,b*d, ?_⟩
  simp only [scaleXZ, Prod.mk.injEq]
  grind

end Montgomery

/- The order-eight Montgomery orbit, including infinity (1,0). Degenerate
   pairs (0,0) may occur in the formulas; SharesState allows zero scale, so
   the certificate does not assume that a ladder transition is invertible. -/

def low8 (which : Bool) : Fin p := if which then
  325606250916557431795983626356110631294008115727848805560023387167927233504
  else 39382357235489614581723060781553021112529911719440698176882885853963445705823

def orbit8 (which : Bool) (i : Fin 8) : XZ (Fin p) :=
  match i.val with
  | 0 => (1,0)
  | 1 | 7 => (low8 which, 1)
  | 2 | 6 => (1,1)
  | 3 | 5 => (low8 (!which), 1)
  | _ => (0,1)

def orbitState (which : Bool) (i : Fin 8) : LadderState (Fin p) :=
  (orbit8 which i, orbit8 which (i+1))

def advance8 (i : Fin 8) (bit : Bool) : Fin 8 := 2*i + (if bit then 1 else 0)

def scaleWitness (q t : XZ (Fin p)) : Fin p := if t.2 = 0 then q.1 else q.2

-- Check both branches at each of the eight states for both residues.
theorem orbit8_certificate : ∀ which (i : Fin 8) bit,
    let s := ladderStep (low8 which) (orbitState which i) bit
    let t := orbitState which (advance8 i bit)
    s = (scaleXZ (scaleWitness s.1 t.1) t.1, scaleXZ (scaleWitness s.2 t.2) t.2) := by
  decide +kernel

def prefix8 (bits : List Bool) : Fin 8 := bits.foldl advance8 0

theorem ladder_order8_state (which : Bool) (bits : List Bool) :
    SharesState (ladder (low8 which) bits) (orbitState which (prefix8 bits)) := by
  induction bits using list_snoc_induction with
  | base => exact ⟨1, 1, by decide +revert⟩
  | step bits bit ih =>
    simp only [ladder, prefix8, List.foldl_append, List.foldl_cons, List.foldl_nil] at ih ⊢
    exact shares_trans _ _ _ (ladderStep_shares _ _ _ _ ih)
      ⟨_, _, orbit8_certificate which _ bit⟩

theorem ladder_order8_axis (which : Bool) (bits : List Bool) :
    axis (ladder (low8 which) (bits ++ [false, false, false])).1 := by
  have h := ladder_order8_state which (bits ++ [false, false, false])
  have zeros : ∀ (i : Fin 8), advance8 (advance8 (advance8 i false) false) false = 0 := by decide
  simp only [prefix8, List.foldl_append, List.foldl_cons, List.foldl_nil, zeros] at h
  obtain ⟨a,b,hs⟩ := h
  right
  rw [hs]
  change a*0 = 0
  grind

-- RFC decoding ignores the high bit and accepts noncanonical u (p and
-- p+1 reduce to 0 and 1). The five distinct low-order residues are below.
def lowOrderU (u : Fin p) : Prop := u = 0 ∨ u = 1 ∨ u = -1 ∨ u = low8 false ∨ u = low8 true

def montEncode (r : XZ (Fin p)) : Nat := r.1.val * powMod r.2.val 255 (p-2) % p

theorem mont_encode_axis (r : XZ (Fin p)) (h : axis r) : montEncode r = 0 := by
  rcases h with h | h
  · simp [montEncode, h]
  · rw [montEncode, h, show (0 : Fin p).val = 0 by decide,
      show powMod 0 255 (p-2) = 0 by decide +kernel]
    simp

theorem x25519_low_order_zero (u : Fin p) (bits : List Bool) (hu : lowOrderU u) :
    montEncode (ladder u (bits ++ [false, false, false])).1 = 0 := by
  apply mont_encode_axis
  have h : (1 : Fin p)^2 = 1 ∧ (-1 : Fin p)^2 = 1 := by decide
  rcases hu with rfl | rfl | rfl | rfl | rfl
  · simpa only [List.append_assoc, List.cons_append, List.nil_append] using
      x25519_low_order_zero_or_unit (0 : Fin p) (bits ++ [false, false]) (Or.inl rfl)
  · simpa only [List.append_assoc, List.cons_append, List.nil_append] using
      x25519_low_order_zero_or_unit (1 : Fin p) (bits ++ [false, false]) (Or.inr h.1)
  · simpa only [List.append_assoc, List.cons_append, List.nil_append] using
      x25519_low_order_zero_or_unit (-1 : Fin p) (bits ++ [false, false]) (Or.inr h.2)
  · exact ladder_order8_axis false bits
  · exact ladder_order8_axis true bits

/-! ## Radix-2^21 scalar arithmetic -/

def R : Int := 2097152
def L : Int := 2^252 + 27742317777372353535851937790883648493

-- Horner evaluation in little-endian limb order.
def value : List Int → Int
  | [] => 0
  | a :: as => a + R * value as

def unsignedL : List Int :=
  [1430509, 1626855, 1442968, 997804, 1960495, 683900, 0, 0, 0, 0, 0, 0, 1]

def signedL : List Int := [-666643, -470296, -654183, 997805, -136657, 683901]

theorem scalar_constants : value unsignedL = L ∧ R^12 + value signedL = L := by decide

-- sub-l-borrow arithmetic-shifts each difference, including the incoming borrow.
def borrow : List Int → Int → Int
  | [], b => b
  | a :: as, b => borrow as ((a+b) / R)

theorem borrow_negative (as : List Int) (b : Int) :
    borrow as b < 0 ↔ value as + b < 0 := by
  induction as generalizing b with
  | nil => simp [borrow, value]
  | cons a as ih =>
    rw [borrow, ih, value]
    unfold R
    omega

def digits : Nat → Int → List Int
  | 0, _ => []
  | n+1, a => a % R :: digits n (a / R)

theorem digits_value (n : Nat) (a : Int) : 0 ≤ a → a < R^n → value (digits n a) = a := by
  induction n generalizing a with
  | zero => simp [digits, value]; omega
  | succ n ih =>
    intro ha hb
    rw [Int.pow_succ] at hb
    rw [digits, value, ih]
    · unfold R; omega
    · exact Int.ediv_nonneg ha (by decide)
    · exact (Int.ediv_lt_iff_lt_mul (by decide : 0 < R)).2 hb

theorem value_zip_sub (as bs : List Int) (h : as.length = bs.length) :
    value (List.zipWith (· - ·) as bs) = value as - value bs := by
  induction as generalizing bs with
  | nil => cases bs <;> simp_all [value]
  | cons a as ih =>
    cases bs with
    | nil => simp at h
    | cons b bs =>
      simp only [List.length_cons, Nat.succ.injEq] at h
      simp only [List.zipWith_cons_cons, value, ih _ h]
      unfold R
      omega

theorem digits_length (n : Nat) (a : Int) : (digits n a).length = n := by
  induction n generalizing a with
  | zero => rfl
  | succ n ih => simp [digits, ih]

def scalarLtL (a : Int) : Bool :=
  decide (borrow (List.zipWith (· - ·) (digits 13 a) unsignedL) 0 < 0)

theorem ed_scalar_lt_l_ct (a : Int) (ha : 0 ≤ a) (hb : a < 2^256) :
    scalarLtL a = true ↔ a < L := by
  have hlen : (digits 13 a).length = unsignedL.length := by rw [digits_length]; decide
  have hroom : (2^256 : Int) ≤ R^13 := by decide +kernel
  unfold scalarLtL
  rw [decide_eq_true_eq, borrow_negative, value_zip_sub _ _ hlen]
  rw [digits_value 13 a ha (Int.lt_of_lt_of_le hb hroom), scalar_constants.1]
  omega

theorem ed_reject_s_plus_l (s : Int) (hs : 0 ≤ s) (hb : s + L < 2^256) :
    scalarLtL (s + L) = false := by
  have hp : 0 < L := by decide +kernel
  have hc := ed_scalar_lt_l_ct (s+L) (by omega) hb
  cases h : scalarLtL (s+L)
  · rfl
  · have := hc.mp h
    omega

-- Local floor/centered carry at radix R. The same equation validates both
-- carry loops; c * R (the shifted carry) is accounted for explicitly.
def carryParts (center x next : Int) : Int × Int :=
  let c := (x+center) / R
  (x-c*R, next+c)

theorem scalar_carry_exact (center x next : Int) :
    (carryParts center x next).1 + R * (carryParts center x next).2 = x + R*next ∧
    -center ≤ (carryParts center x next).1 ∧ (carryParts center x next).1 < R-center := by
  unfold carryParts R
  dsimp
  omega

-- One fold replaces coefficient j of R^j by the six signed coefficients
-- at j-12 through j-7. Its exact delta is -(s*R^(j-12))*L.
theorem scalar_fold_exact (s : Int) (j : Nat) :
    -s * R^j * value signedL - s * R^(j+12) = -(s*R^j)*L := by
  rw [Int.pow_add, ← scalar_constants.2]
  grind

def addLimbs : List Int → List Int → List Int
  | [], ys => ys
  | x :: xs, [] => x :: xs
  | x :: xs, y :: ys => (x+y) :: addLimbs xs ys

def shiftLimbs (i : Nat) (v : List Int) : List Int := List.replicate i 0 ++ v

theorem value_add (xs ys : List Int) : value (addLimbs xs ys) = value xs + value ys := by
  induction xs generalizing ys with
  | nil => simp [addLimbs, value]
  | cons x xs ih =>
    cases ys <;> simp [addLimbs, value, ih] <;> grind

theorem value_scale (s : Int) (xs : List Int) : value (xs.map (s*·)) = s*value xs := by
  induction xs with
  | nil => simp [value]
  | cons x xs ih => simp only [List.map_cons, value, ih]; grind

theorem value_shift (i : Nat) (v : List Int) : value (shiftLimbs i v) = R^i * value v := by
  induction i with
  | zero => simp [shiftLimbs]
  | succ i ih =>
    simp only [shiftLimbs, List.replicate_succ, List.cons_append, value] at ih ⊢
    rw [Int.zero_add, ih, Int.pow_succ]
    grind

def carryAt (center : Int) (i : Nat) (v : List Int) : List Int :=
  let c := (v[i]?.getD 0 + center) / R
  addLimbs v (shiftLimbs i [-c*R, c])

-- Index i here is the first destination; the cleared source is i + 12.
def foldAt (i : Nat) (v : List Int) : List Int :=
  let s := v[i+12]?.getD 0
  addLimbs (addLimbs v (shiftLimbs (i+12) [-s])) (shiftLimbs i (signedL.map (-s*·)))

theorem carryAt_value (center : Int) (i : Nat) (v : List Int) :
    value (carryAt center i v) = value v := by
  unfold carryAt
  rw [value_add, value_shift]
  simp only [value]; grind

theorem foldAt_mod (i : Nat) (v : List Int) : value (foldAt i v) % L = value v % L := by
  let s := v[i+12]?.getD 0
  have h : value (foldAt i v) = value v - L * (s * R^i) := by
    unfold foldAt
    rw [value_add, value_add, value_shift, value_shift, value_scale]
    change value v + R^(i+12) * (-s + R * 0) + R^i * (-s * value signedL) = _
    have hf := scalar_fold_exact s i
    grind
  rw [h, Int.sub_mul_emod_self_left]

inductive ScalarStep where
  | carry (center : Int) (i : Nat)
  | fold (i : Nat)
  | addL

def scalarStep (v : List Int) : ScalarStep → List Int
  | .carry c i => carryAt c i v
  | .fold i => foldAt i v
  | .addL => if v[12]?.getD 0 < 0 then addLimbs v unsignedL else v

def carries (center : Int) (first count : Nat) : List ScalarStep :=
  (List.range count).map (fun i => .carry center (first+i))

def folds (lo count : Nat) : List ScalarStep :=
  (List.range count).reverse.map (fun i => .fold (lo+i))

def reductionSchedule : List ScalarStep :=
  carries 0 0 24 ++ folds 6 7 ++ carries 1048576 6 12 ++ folds 0 7 ++
  carries 1048576 0 12 ++ [.fold 0] ++ carries 0 0 12 ++ [.addL] ++ carries 0 0 12

def reduceLimbs (v : List Int) : List Int := reductionSchedule.foldl scalarStep v

theorem scalarStep_mod (v : List Int) (s : ScalarStep) :
    value (scalarStep v s) % L = value v % L := by
  cases s with
  | carry c i => rw [scalarStep, carryAt_value]
  | fold i => exact foldAt_mod i v
  | addL =>
    change value (if v[12]?.getD 0 < 0 then addLimbs v unsignedL else v) % L = value v % L
    split
    · rw [value_add, scalar_constants.1, Int.add_emod_right]
    · rfl

theorem scalar_schedule_mod (steps : List ScalarStep) (v : List Int) :
    value (steps.foldl scalarStep v) % L = value v % L := by
  induction steps generalizing v with
  | nil => rfl
  | cons s steps ih => rw [List.foldl_cons, ih, scalarStep_mod]

theorem ed_reduce64_congruent (a : Int) (ha : 0 ≤ a) (hb : a < 2^512) :
    value (reduceLimbs (digits 25 a)) % L = a % L := by
  have hroom : (2^512 : Int) ≤ R^25 := by decide +kernel
  rw [reduceLimbs, scalar_schedule_mod, digits_value _ _ ha (Int.lt_of_lt_of_le hb hroom)]

-- The coefficient of index i sums k[j]*a[i-j]. Consing the next row
-- shifts it by one radix digit, the same diagonals as muladd-outer.
def schoolbook (a : List Int) : List Int → List Int
  | [] => []
  | k :: ks => addLimbs (a.map (k*·)) (0 :: schoolbook a ks)

theorem schoolbook_value (a k : List Int) : value (schoolbook a k) = value k * value a := by
  induction k with
  | nil => simp [schoolbook, value]
  | cons k ks ih =>
    rw [schoolbook, value_add, value_scale]
    simp only [value, ih]
    grind

def scalarMulAdd (r k a : Int) : List Int :=
  reduceLimbs (addLimbs (digits 13 r) (schoolbook (digits 13 a) (digits 13 k)))

theorem ed_scalar_muladd_congruent (r k a : Int)
    (hr : 0 ≤ r ∧ r < 2^256) (hk : 0 ≤ k ∧ k < 2^256) (ha : 0 ≤ a ∧ a < 2^256) :
    value (scalarMulAdd r k a) % L = (r + k*a) % L := by
  have hroom : (2^256 : Int) ≤ R^13 := by decide +kernel
  unfold scalarMulAdd reduceLimbs
  rw [scalar_schedule_mod, value_add, schoolbook_value]
  rw [digits_value 13 r hr.1 (Int.lt_of_lt_of_le hr.2 hroom),
    digits_value 13 k hk.1 (Int.lt_of_lt_of_le hk.2 hroom),
    digits_value 13 a ha.1 (Int.lt_of_lt_of_le ha.2 hroom)]

-- Explicit range contract at entry to the final conditional-add stage.
-- The initial reduction schedule must establish this contract separately.
theorem value_unsigned (v : List Int) (hv : ∀ x ∈ v, 0 ≤ x ∧ x < R) :
    0 ≤ value v ∧ value v < R^v.length := by
  induction v with
  | nil => decide
  | cons x xs ih =>
    have hx := hv x (by simp)
    obtain ⟨hl, hh⟩ := ih (fun y hy => hv y (by simp [hy]))
    rw [List.length_cons, Int.pow_succ, value]
    unfold R at *
    omega

theorem value_append (v w : List Int) : value (v ++ w) = value v + R^v.length * value w := by
  induction v with
  | nil => simp [value]
  | cons a v ih =>
    simp only [List.cons_append, value, ih, List.length_cons, Int.pow_succ]
    grind

theorem scalar_final_value (low : List Int) (top : Int)
    (hlen : low.length = 12) (hd : ∀ x ∈ low, 0 ≤ x ∧ x < R) (ht : top = -1 ∨ top = 0) :
    let v := low ++ [top]
    let out := (carries 0 0 12).foldl scalarStep (scalarStep v .addL)
    value out = value v % L ∧ 0 ≤ value out ∧ value out < L := by
  dsimp
  have hidx : (low ++ [top])[12]?.getD 0 = top := by
    rw [List.getElem?_append_right (by omega), hlen]
    rfl
  have hcarry (steps : List ScalarStep) (v : List Int)
      (hs : ∀ s ∈ steps, ∃ c i, s = ScalarStep.carry c i) : value (steps.foldl scalarStep v) = value v := by
    induction steps generalizing v with
    | nil => rfl
    | cons s steps ih =>
      obtain ⟨c,i,rfl⟩ := hs s (by simp)
      rw [List.foldl_cons, ih _ (fun s h => hs s (by simp [h]))]
      exact carryAt_value c i v
  rw [hcarry _ _ (by
    intro s hs
    obtain ⟨i, _, rfl⟩ := List.mem_map.mp hs
    exact ⟨0, 0+i, rfl⟩)]
  have hmod := scalarStep_mod (low ++ [top]) .addL
  have hval : value (low ++ [top]) = value low + R^12 * top := by
    rw [value_append, hlen]
    simp [value]
  obtain ⟨hl, hh⟩ := value_unsigned low hd
  rw [hlen] at hh
  have hL : R^12 < L := by decide +kernel
  have hb : 0 ≤ value (scalarStep (low ++ [top]) .addL) ∧
      value (scalarStep (low ++ [top]) .addL) < L := by
    have stepEq : scalarStep (low ++ [top]) .addL = (if (low ++ [top])[12]?.getD 0 < 0
        then addLimbs (low ++ [top]) unsignedL else low ++ [top]) := rfl
    rw [stepEq, hidx]
    rcases ht with rfl | rfl
    · rw [ite_eq_left (show (-1 : Int) < 0 by decide), value_add, scalar_constants.1, hval]
      omega
    · rw [ite_eq_right (show ¬ (0 : Int) < 0 by decide), hval]
      omega
  rw [Int.emod_eq_of_lt hb.1 hb.2] at hmod
  exact ⟨hmod, hb⟩

-- Any prefix of a muladd diagonal has at most thirteen nonnegative terms.
-- It is enough to allow the full 21 bits even for the four-bit top digit.
theorem scalar_diagonal_no_overflow (products : List Int) (base : Int)
    (hb : 0 ≤ base ∧ base < R) (hlen : products.length ≤ 13)
    (hterms : ∀ x ∈ products, ∃ a b : Int, (0 ≤ a ∧ a < R) ∧ (0 ≤ b ∧ b < R) ∧ x = a*b) :
    0 ≤ base + products.sum ∧ base + products.sum < 2^46 := by
  have bound (xs : List Int) (h : ∀ x ∈ xs, ∃ a b : Int,
      (0 ≤ a ∧ a < R) ∧ (0 ≤ b ∧ b < R) ∧ x = a*b) :
      0 ≤ xs.sum ∧ xs.sum ≤ (xs.length : Int) * (R*R) := by
    induction xs with
    | nil => simp
    | cons x xs ih =>
      obtain ⟨a,b,ha,hb,rfl⟩ := h x (by simp)
      obtain ⟨hl,hh⟩ := ih (fun t ht => h t (by simp [ht]))
      have hmax := Int.mul_le_mul (Int.le_of_lt ha.2) (Int.le_of_lt hb.2) hb.1
        (show 0 ≤ R by decide)
      have hmin := Int.mul_nonneg ha.1 hb.1
      simp only [List.sum_cons, List.length_cons, Int.natCast_succ]
      unfold R at *
      omega
  obtain ⟨hl,hh⟩ := bound products hterms
  unfold R at *
  omega

theorem scalar_borrow_no_overflow (s l b : Int)
    (hs : 0 ≤ s ∧ s < R) (hl : 0 ≤ l ∧ l < R) (hb : -1 ≤ b ∧ b ≤ 0) :
    -R < s-l ∧ s-l < R ∧ -R ≤ s-l+b ∧ s-l+b < R ∧
    -1 ≤ (s-l+b)/R ∧ (s-l+b)/R ≤ 0 := by
  unfold R at *
  omega

theorem scalar_carry_no_overflow (center x next : Int)
    (hc : center = 0 ∨ center = 1048576)
    (hx : -(2^45 : Int) < x ∧ x < 2^45) (hn : -(2^45 : Int) < next ∧ next < 2^45) :
    let c := (x+center)/R;
    -(2^46 : Int) < x+center ∧ x+center < 2^46 ∧
    -(2^46 : Int) < c*R ∧ c*R < 2^46 ∧
    -(2^46 : Int) < x-c*R ∧ x-c*R < 2^46 ∧
    -(2^46 : Int) < next+c ∧ next+c < 2^46 := by
  unfold R
  dsimp
  omega

#print axioms powMod_spec
#print axioms ed_parameter_residues
#print axioms ed_d_euler
#print axioms ed_d_nonsquare
#print axioms ed_base_on_curve
#print axioms ed_field_from_fermat
#print axioms residue_zero_factor
#print axioms ed_comb_madd
#print axioms ed_add_invariant
#print axioms ed_double_invariant
#print axioms ed_denominators
#print axioms ed_add_affine
#print axioms ed_add_scale
#print axioms ed_double_is_add
#print axioms ed_identity_law
#print axioms ed_negation_law
#print axioms ed_add_closed_affine
#print axioms ed_normalize
#print axioms ed_scale_closed
#print axioms ed25519_group_law
#print axioms ed_double_closed
#print axioms ed_base_residue_curve
#print axioms ed_eight_base_nonidentity
#print axioms ed_small_order_eight_witnesses
#print axioms ed_decode_canonical
#print axioms alien_clamp_xor_counterexample
#print axioms x25519_clamp
#print axioms x25519_cswap
#print axioms x25519_cswap_involution
#print axioms x25519_ladder_swap_schedule
#print axioms xdouble_axis
#print axioms xdouble_diagonal
#print axioms xdiffadd_diag
#print axioms list_snoc_induction
#print axioms ladder_01_state
#print axioms ladder_0_state
#print axioms x25519_low_order_zero_or_unit
#print axioms double_scale
#print axioms diffadd_scale
#print axioms ladderStep_shares
#print axioms shares_trans
#print axioms orbit8_certificate
#print axioms ladder_order8_state
#print axioms ladder_order8_axis
#print axioms mont_encode_axis
#print axioms x25519_low_order_zero
#print axioms scalar_constants
#print axioms borrow_negative
#print axioms digits_value
#print axioms value_zip_sub
#print axioms digits_length
#print axioms ed_scalar_lt_l_ct
#print axioms ed_reject_s_plus_l
#print axioms scalar_carry_exact
#print axioms scalar_fold_exact
#print axioms value_add
#print axioms value_scale
#print axioms value_shift
#print axioms carryAt_value
#print axioms foldAt_mod
#print axioms scalarStep_mod
#print axioms scalar_schedule_mod
#print axioms ed_reduce64_congruent
#print axioms schoolbook_value
#print axioms ed_scalar_muladd_congruent
#print axioms value_unsigned
#print axioms value_append
#print axioms scalar_final_value
#print axioms scalar_diagonal_no_overflow
#print axioms scalar_borrow_no_overflow
#print axioms scalar_carry_no_overflow

end Ed25519Proofs
