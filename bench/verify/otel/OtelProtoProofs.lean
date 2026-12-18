/-
  bench/verify/otel/OtelProtoProofs.lean
  Dependency-free Lean 4.37.1 (Init-only, zero Mathlib, 0 sorry, 0 sorryAx) mechanized proofs
  for pure integer/byte `lib/otel/proto_wire.aln` (ZERO f64, ZERO sjson; ALIEN-OTEL-DESIGN.md Section 6.2):
    - Frozen `OTEL_RAW_V1` header, `otel_flags_u32` bit layout, non-zero top-level trace_id/span_id,
      all-zero parent_span_id root sentinel, TLV tag/singleton/count-parity, and cap enforcement
    - Protobuf varint & tag encoding validity and exact round-trip decoding
    - Exact Protobuf submessage length-delimited framing length conservation & decode round-trip
    - RFC 3629 `otel-sanitize-utf8` output well-formedness & idempotence on valid UTF-8
-/

namespace Alien.Otel.ProtoProofs

/-! ## 1. Frozen `OTEL_RAW_V1` Header, Flags, TLV & Cap Validation -/

def RAW_HDR_LEN : Nat := 80
def RAW_MAX_NAME : Nat := 1024
def RAW_MAX_INLINE_TLV : Nat := 2048
def RAW_MAX_DYN_TLV : Nat := 16384
def RAW_MAX_VAL_DEPTH : Nat := 8
def RAW_MAX_VAL_NODES : Nat := 256
def RAW_MAX_VAL_BYTES : Nat := 4096
def RAW_MAX_ATTRS : Nat := 128
def RAW_MAX_EVENTS : Nat := 128
def RAW_MAX_LINKS : Nat := 128

structure RawHeader where
  magic : Nat
  flags : Nat
  tidNonZero : Bool
  sidNonZero : Bool
  pidNonZero : Bool
  eventCnt : Nat
  nameLen : Nat
  inlineTlvLen : Nat
  dynTlvLen : Nat
  reserved : Nat
  totalBytes : Nat
  deriving DecidableEq

/-- Exact bit layout of `otel_flags_u32` (Section 4.4). -/
def flagsValid (fl : Nat) : Bool :=
  let hasRem := (fl / 256) % 2
  let isRem := (fl / 512) % 2
  let rMid := (fl / 1024) % 64
  let skind := (fl / 65536) % 8
  let scode := (fl / 524288) % 4
  let rHi1 := (fl / 2097152) % 8
  let icnt := (fl / 16777216) % 8
  let rHi2 := (fl / 134217728) % 32
  (rMid == 0) && (rHi1 == 0) && (rHi2 == 0) &&
  (!(isRem == 1 && hasRem == 0)) &&
  (skind ≤ 5) && (scode ≤ 2) && (icnt ≤ 4)

def MAGIC_OTR1 : Nat := 0x3152544F

def headerValid (h : RawHeader) : Bool :=
  (h.magic == MAGIC_OTR1) &&
  flagsValid h.flags &&
  (h.reserved == 0) &&
  h.tidNonZero &&
  h.sidNonZero &&
  (h.nameLen ≤ RAW_MAX_NAME) &&
  (h.inlineTlvLen ≤ RAW_MAX_INLINE_TLV) &&
  (h.dynTlvLen ≤ RAW_MAX_DYN_TLV) &&
  (h.eventCnt ≤ RAW_MAX_EVENTS) &&
  (RAW_HDR_LEN + h.nameLen + h.inlineTlvLen + h.dynTlvLen == h.totalBytes)

theorem flagsValid_rejects_remote_without_has (fl : Nat)
    (his : (fl / 512) % 2 = 1) (hno : (fl / 256) % 2 = 0) :
    flagsValid fl = false := by
  unfold flagsValid
  simp [his, hno]

theorem flagsValid_rejects_reserved_mid (fl : Nat) (h : (fl / 1024) % 64 ≠ 0) :
    flagsValid fl = false := by
  unfold flagsValid
  have h1 : ((fl / 1024) % 64 == 0) = false := beq_false_of_ne h
  simp [h1]

theorem flagsValid_rejects_reserved_hi1 (fl : Nat) (h : (fl / 2097152) % 8 ≠ 0) :
    flagsValid fl = false := by
  unfold flagsValid
  have h1 : ((fl / 2097152) % 8 == 0) = false := beq_false_of_ne h
  simp [h1]

theorem flagsValid_rejects_reserved_hi2 (fl : Nat) (h : (fl / 134217728) % 32 ≠ 0) :
    flagsValid fl = false := by
  unfold flagsValid
  have h1 : ((fl / 134217728) % 32 == 0) = false := beq_false_of_ne h
  simp [h1]

theorem flagsValid_rejects_bad_span_kind (fl : Nat) (h : (fl / 65536) % 8 ≥ 6) :
    flagsValid fl = false := by
  unfold flagsValid
  have h1 : decide ((fl / 65536) % 8 ≤ 5) = false := by simp; omega
  simp [h1]

theorem flagsValid_rejects_bad_status_code (fl : Nat) (h : (fl / 524288) % 4 = 3) :
    flagsValid fl = false := by
  unfold flagsValid
  simp [h]

theorem flagsValid_rejects_bad_inline_cnt (fl : Nat) (h : (fl / 16777216) % 8 ≥ 5) :
    flagsValid fl = false := by
  unfold flagsValid
  have h1 : decide ((fl / 16777216) % 8 ≤ 4) = false := by simp; omega
  simp [h1]

theorem headerValid_rejects_zero_tid (h : RawHeader) (hz : h.tidNonZero = false) :
    headerValid h = false := by
  unfold headerValid; simp [hz]

theorem headerValid_rejects_zero_sid (h : RawHeader) (hz : h.sidNonZero = false) :
    headerValid h = false := by
  unfold headerValid; simp [hz]

/-- Root-span sentinel: flipping `pidNonZero` to `false` (all-zero `parent_span_id`) leaves header validity unchanged. -/
theorem headerValid_accepts_zero_parent_span_id (h : RawHeader) :
    headerValid { h with pidNonZero := false } = headerValid h := by
  rfl

theorem headerValid_rejects_length_mismatch (h : RawHeader)
    (hne : RAW_HDR_LEN + h.nameLen + h.inlineTlvLen + h.dynTlvLen ≠ h.totalBytes) :
    headerValid h = false := by
  unfold headerValid
  have h1 : (RAW_HDR_LEN + h.nameLen + h.inlineTlvLen + h.dynTlvLen == h.totalBytes) = false :=
    beq_false_of_ne hne
  simp [h1]

theorem headerValid_total_size_bound (h : RawHeader) (hv : headerValid h = true) :
    h.totalBytes ≤ 19536 := by
  unfold headerValid RAW_HDR_LEN RAW_MAX_NAME RAW_MAX_INLINE_TLV RAW_MAX_DYN_TLV at hv
  simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hv
  omega

/-- Abstract TLV stream validator enforcing inline `0x04`-only, dyn singleton `0x02`/`0x03`, and cap parity. -/
def inlineTlvsValid (expectedCnt : Nat) (tags : List Nat) : Bool :=
  (tags.length == expectedCnt) && (expectedCnt ≤ 4) && tags.all (fun t => t == 4)

theorem inlineTlvsValid_rejects_non04 (cnt : Nat) (pfx sfx : List Nat) (t : Nat) (ht : t ≠ 4) :
    inlineTlvsValid cnt (pfx ++ t :: sfx) = false := by
  unfold inlineTlvsValid
  have h1 : (t == 4) = false := beq_false_of_ne ht
  simp [h1]

structure DynState where
  hasStatusMsg : Bool
  hasTracestate : Bool
  attrCnt : Nat
  evCnt : Nat
  lkCnt : Nat
  deriving DecidableEq

def stepDynTlv (st : DynState) (tag : Nat) : Option DynState :=
  match tag with
  | 2 => if st.hasStatusMsg then none else some { st with hasStatusMsg := true }
  | 3 => if st.hasTracestate then none else some { st with hasTracestate := true }
  | 4 => if st.attrCnt ≥ RAW_MAX_ATTRS then none else some { st with attrCnt := st.attrCnt + 1 }
  | 5 => if st.evCnt ≥ RAW_MAX_EVENTS then none else some { st with evCnt := st.evCnt + 1 }
  | 6 => if st.lkCnt ≥ RAW_MAX_LINKS then none else some { st with lkCnt := st.lkCnt + 1 }
  | _ => none

def foldDynTlvs : DynState → List Nat → Option DynState
  | st, [] => some st
  | st, t :: rest =>
    match stepDynTlv st t with
    | none => none
    | some st' => foldDynTlvs st' rest

theorem stepDynTlv_preserves_caps (st st' : DynState) (tag : Nat)
    (ha : st.attrCnt ≤ RAW_MAX_ATTRS) (he : st.evCnt ≤ RAW_MAX_EVENTS) (hl : st.lkCnt ≤ RAW_MAX_LINKS)
    (h : stepDynTlv st tag = some st') :
    st'.attrCnt ≤ RAW_MAX_ATTRS ∧ st'.evCnt ≤ RAW_MAX_EVENTS ∧ st'.lkCnt ≤ RAW_MAX_LINKS := by
  match tag with
  | 2 =>
    simp only [stepDynTlv] at h
    split at h
    · contradiction
    · injection h with hs; subst hs; exact ⟨ha, he, hl⟩
  | 3 =>
    simp only [stepDynTlv] at h
    split at h
    · contradiction
    · injection h with hs; subst hs; exact ⟨ha, he, hl⟩
  | 4 =>
    simp only [stepDynTlv] at h
    split at h
    · contradiction
    · injection h with hs; subst hs; simp only; exact ⟨by omega, he, hl⟩
  | 5 =>
    simp only [stepDynTlv] at h
    split at h
    · contradiction
    · injection h with hs; subst hs; simp only; exact ⟨ha, by omega, hl⟩
  | 6 =>
    simp only [stepDynTlv] at h
    split at h
    · contradiction
    · injection h with hs; subst hs; simp only; exact ⟨ha, he, by omega⟩
  | 0 | 1 | _ + 7 =>
    simp [stepDynTlv] at h

theorem foldDynTlvs_enforces_caps (st st' : DynState) (tags : List Nat)
    (ha : st.attrCnt ≤ RAW_MAX_ATTRS) (he : st.evCnt ≤ RAW_MAX_EVENTS) (hl : st.lkCnt ≤ RAW_MAX_LINKS)
    (h : foldDynTlvs st tags = some st') :
    st'.attrCnt ≤ RAW_MAX_ATTRS ∧ st'.evCnt ≤ RAW_MAX_EVENTS ∧ st'.lkCnt ≤ RAW_MAX_LINKS := by
  induction tags generalizing st with
  | nil =>
    injection h with hs; subst hs; exact ⟨ha, he, hl⟩
  | cons t rest ih =>
    unfold foldDynTlvs at h
    cases hs : stepDynTlv st t with
    | none => simp [hs] at h
    | some st1 =>
      simp only [hs] at h
      have hc := stepDynTlv_preserves_caps st st1 t ha he hl hs
      exact ih st1 hc.1 hc.2.1 hc.2.2 h

theorem stepDynTlv_rejects_dup_status_msg (st : DynState) (h : st.hasStatusMsg = true) :
    stepDynTlv st 2 = none := by
  simp [stepDynTlv, h]

theorem stepDynTlv_rejects_dup_tracestate (st : DynState) (h : st.hasTracestate = true) :
    stepDynTlv st 3 = none := by
  simp [stepDynTlv, h]

theorem stepDynTlv_rejects_unknown_tag (st : DynState) (t : Nat) (h : t < 2 ∨ t > 6) :
    stepDynTlv st t = none := by
  match t with
  | 0 | 1 => rfl
  | 2 | 3 | 4 | 5 | 6 => omega
  | _ + 7 => rfl

/-! ## 2. Protobuf Varint, Tag & Submessage Framing Length Conservation -/

def encodeVarint (n : Nat) : List Nat :=
  if h : n < 128 then [n]
  else ((n % 128) + 128) :: encodeVarint (n / 128)
termination_by n
decreasing_by omega

def decodeVarintAux : List Nat → Nat → Nat → Option (Nat × List Nat)
  | [], _, _ => none
  | b :: rest, shift, acc =>
    if b < 128 then some (acc + b * shift, rest)
    else decodeVarintAux rest (shift * 128) (acc + (b - 128) * shift)

def decodeVarint (bs : List Nat) : Option (Nat × List Nat) :=
  decodeVarintAux bs 1 0

theorem encodeVarint_nonempty (n : Nat) : encodeVarint n ≠ [] := by
  unfold encodeVarint
  split <;> simp

private theorem decodeVarintAux_encodeVarint (n shift acc : Nat) (tail : List Nat) :
    decodeVarintAux (encodeVarint n ++ tail) shift acc = some (acc + n * shift, tail) := by
  induction n using Nat.strongRecOn generalizing shift acc with
  | ind n ih =>
    unfold encodeVarint
    split
    · rename_i hlt
      simp [decodeVarintAux, hlt]
    · rename_i hge
      have hsub : n / 128 < n := by omega
      have hnotlt : ¬ ((n % 128) + 128 < 128) := by omega
      simp only [List.cons_append, decodeVarintAux, hnotlt, ↓reduceIte, Nat.add_sub_cancel]
      rw [ih (n / 128) hsub (shift * 128) (acc + (n % 128) * shift)]
      congr 2
      have hdm : n = 128 * (n / 128) + n % 128 := (Nat.div_add_mod n 128).symm
      calc
        acc + n % 128 * shift + n / 128 * (shift * 128)
            = acc + (n % 128 * shift + (128 * (n / 128)) * shift) := by
              rw [Nat.add_assoc]; congr 1
              rw [Nat.mul_comm shift 128, ← Nat.mul_assoc, Nat.mul_comm (n / 128) 128]
        _ = acc + (n % 128 + 128 * (n / 128)) * shift := by rw [← Nat.add_mul]
        _ = acc + n * shift := by rw [Nat.add_comm (n % 128), ← hdm]

/-- Exact Protobuf varint decode-after-encode round-trip with arbitrary trailing bytes. -/
theorem decodeVarint_encodeVarint (n : Nat) (tail : List Nat) :
    decodeVarint (encodeVarint n ++ tail) = some (n, tail) := by
  unfold decodeVarint
  rw [decodeVarintAux_encodeVarint]
  simp

def encodeTag (fnum wt : Nat) : List Nat :=
  encodeVarint (fnum * 8 + wt)

def decodeTag (bs : List Nat) : Option (Nat × Nat × List Nat) :=
  match decodeVarint bs with
  | none => none
  | some (raw, rest) =>
    let fnum := raw / 8
    let wt := raw % 8
    if fnum == 0 || wt > 5 then none
    else some (fnum, wt, rest)

theorem decodeTag_encodeTag (fnum wt : Nat) (tail : List Nat) (hf : fnum ≥ 1) (hwt : wt ≤ 5) :
    decodeTag (encodeTag fnum wt ++ tail) = some (fnum, wt, tail) := by
  unfold decodeTag encodeTag
  rw [decodeVarint_encodeVarint]
  have hdiv : (fnum * 8 + wt) / 8 = fnum := by omega
  have hmod : (fnum * 8 + wt) % 8 = wt := by omega
  have hf0 : (fnum == 0) = false := beq_false_of_ne (by omega)
  have hwt5 : decide (wt > 5) = false := by simp; omega
  dsimp only
  simp [hdiv, hmod, hf0, hwt5]

/-- Length-delimited Protobuf submessage framing (`tag(fnum, 2) || varint(|body|) || body`). -/
def frameSubmsg (fnum : Nat) (body : List Nat) : List Nat :=
  encodeTag fnum 2 ++ encodeVarint body.length ++ body

def unframeSubmsg (bs : List Nat) : Option (Nat × List Nat × List Nat) :=
  match decodeTag bs with
  | some (fnum, 2, r1) =>
    match decodeVarint r1 with
    | some (n, r2) =>
      if r2.length < n then none
      else some (fnum, r2.take n, r2.drop n)
    | none => none
  | _ => none

/-- Exact submessage framing length conservation. -/
theorem frameSubmsg_length (fnum : Nat) (body : List Nat) :
    (frameSubmsg fnum body).length =
      (encodeTag fnum 2).length + (encodeVarint body.length).length + body.length := by
  simp [frameSubmsg, List.length_append, Nat.add_assoc]

/-- Exact submessage framing round-trip with arbitrary trailing fields. -/
theorem unframeSubmsg_frameSubmsg (fnum : Nat) (body tail : List Nat) (hf : fnum ≥ 1) :
    unframeSubmsg (frameSubmsg fnum body ++ tail) = some (fnum, body, tail) := by
  unfold unframeSubmsg frameSubmsg
  rw [List.append_assoc, List.append_assoc]
  simp only [decodeTag_encodeTag fnum 2 (encodeVarint body.length ++ (body ++ tail)) hf (by decide)]
  simp only [decodeVarint_encodeVarint body.length (body ++ tail)]
  simp

/-! ## 3. RFC 3629 `otel-sanitize-utf8` Well-Formedness & Idempotence -/

def isCont (b : Nat) : Bool := 128 ≤ b && b ≤ 191

def isUtf8Lead2 (b : Nat) : Bool := 194 ≤ b && b ≤ 223
def isUtf8Lead3 (b : Nat) : Bool := 224 ≤ b && b ≤ 239
def isUtf8Lead4 (b : Nat) : Bool := 240 ≤ b && b ≤ 244

def utf8Ok3 (b b1 b2 : Nat) : Bool :=
  (if b == 224 then (160 ≤ b1 && b1 ≤ 191)
   else if b == 237 then (128 ≤ b1 && b1 ≤ 159)
   else isCont b1) && isCont b2

def utf8Ok4 (b b1 b2 b3 : Nat) : Bool :=
  (if b == 240 then (144 ≤ b1 && b1 ≤ 191)
   else if b == 244 then (128 ≤ b1 && b1 ≤ 143)
   else isCont b1) && isCont b2 && isCont b3

def validUtf8 : List Nat → Bool
  | [] => true
  | b :: rest =>
    if b < 128 then validUtf8 rest
    else if isUtf8Lead2 b then
      match rest with
      | b1 :: r1 => isCont b1 && validUtf8 r1
      | [] => false
    else if isUtf8Lead3 b then
      match rest with
      | b1 :: b2 :: r2 => utf8Ok3 b b1 b2 && validUtf8 r2
      | _ => false
    else if isUtf8Lead4 b then
      match rest with
      | b1 :: b2 :: b3 :: r3 => utf8Ok4 b b1 b2 b3 && validUtf8 r3
      | _ => false
    else false

def FFFD_BYTES : List Nat := [239, 191, 189]

def sanitizeUtf8 : List Nat → List Nat
  | [] => []
  | b :: rest =>
    if b < 128 then b :: sanitizeUtf8 rest
    else if isUtf8Lead2 b then
      match rest with
      | b1 :: r1 => if isCont b1 then b :: b1 :: sanitizeUtf8 r1 else FFFD_BYTES ++ sanitizeUtf8 (b1 :: r1)
      | [] => FFFD_BYTES
    else if isUtf8Lead3 b then
      match rest with
      | b1 :: b2 :: r2 =>
        if utf8Ok3 b b1 b2 then b :: b1 :: b2 :: sanitizeUtf8 r2
        else FFFD_BYTES ++ sanitizeUtf8 (b1 :: b2 :: r2)
      | r => FFFD_BYTES ++ sanitizeUtf8 r
    else if isUtf8Lead4 b then
      match rest with
      | b1 :: b2 :: b3 :: r3 =>
        if utf8Ok4 b b1 b2 b3 then b :: b1 :: b2 :: b3 :: sanitizeUtf8 r3
        else FFFD_BYTES ++ sanitizeUtf8 (b1 :: b2 :: b3 :: r3)
      | r => FFFD_BYTES ++ sanitizeUtf8 r
    else FFFD_BYTES ++ sanitizeUtf8 rest

private theorem validUtf8_fffd_cons (xs : List Nat) (h : validUtf8 xs = true) :
    validUtf8 (FFFD_BYTES ++ xs) = true := by
  simp [FFFD_BYTES, validUtf8, isUtf8Lead2, isUtf8Lead3, utf8Ok3, isCont, h]

private theorem sanitizeUtf8_valid_aux (n : Nat) :
    ∀ bs : List Nat, bs.length ≤ n → validUtf8 (sanitizeUtf8 bs) = true := by
  induction n with
  | zero =>
    intro bs hlen
    cases bs with
    | nil => rfl
    | cons _ _ => simp at hlen
  | succ n ih =>
    intro bs hlen
    cases bs with
    | nil => rfl
    | cons b rest =>
      simp only [List.length_cons] at hlen
      have hrest : validUtf8 (sanitizeUtf8 rest) = true := ih rest (by omega)
      unfold sanitizeUtf8
      by_cases hb1 : b < 128
      · simp only [hb1, ↓reduceIte]
        unfold validUtf8; simp [hb1, hrest]
      · simp only [hb1, ↓reduceIte]
        cases h2 : isUtf8Lead2 b
        · simp only [Bool.false_eq_true, ↓reduceIte]
          cases h3 : isUtf8Lead3 b
          · simp only [Bool.false_eq_true, ↓reduceIte]
            cases h4 : isUtf8Lead4 b
            · simp only [Bool.false_eq_true, ↓reduceIte]
              exact validUtf8_fffd_cons _ hrest
            · simp only [↓reduceIte]
              cases rest with
              | nil => exact validUtf8_fffd_cons [] rfl
              | cons b1 rest1 =>
                cases rest1 with
                | nil => exact validUtf8_fffd_cons _ hrest
                | cons b2 rest2 =>
                  cases rest2 with
                  | nil => exact validUtf8_fffd_cons _ hrest
                  | cons b3 r3 =>
                    cases hok4 : utf8Ok4 b b1 b2 b3
                    · simp only [hok4, Bool.false_eq_true, ↓reduceIte]
                      exact validUtf8_fffd_cons _ hrest
                    · simp only [hok4, ↓reduceIte]
                      have hr3 : validUtf8 (sanitizeUtf8 r3) = true := ih r3 (by simp at hlen; omega)
                      simp [validUtf8, hb1, h2, h3, h4, hok4, hr3]
          · simp only [↓reduceIte]
            cases rest with
            | nil => exact validUtf8_fffd_cons [] rfl
            | cons b1 rest1 =>
              cases rest1 with
              | nil => exact validUtf8_fffd_cons _ hrest
              | cons b2 r2 =>
                cases hok3 : utf8Ok3 b b1 b2
                · simp only [hok3, Bool.false_eq_true, ↓reduceIte]
                  exact validUtf8_fffd_cons _ hrest
                · simp only [hok3, ↓reduceIte]
                  have hr2 : validUtf8 (sanitizeUtf8 r2) = true := ih r2 (by simp at hlen; omega)
                  simp [validUtf8, hb1, h2, h3, hok3, hr2]
        · simp only [↓reduceIte]
          cases rest with
          | nil => exact validUtf8_fffd_cons [] rfl
          | cons b1 r1 =>
            cases hc1 : isCont b1
            · simp only [hc1, Bool.false_eq_true, ↓reduceIte]
              exact validUtf8_fffd_cons _ hrest
            · simp only [hc1, ↓reduceIte]
              have hr1 : validUtf8 (sanitizeUtf8 r1) = true := ih r1 (by simp at hlen; omega)
              simp [validUtf8, hb1, h2, hc1, hr1]

/-- `sanitizeUtf8` ALWAYS produces strictly valid RFC 3629 UTF-8 for every arbitrary byte sequence. -/
theorem sanitizeUtf8_always_valid (bs : List Nat) :
    validUtf8 (sanitizeUtf8 bs) = true :=
  sanitizeUtf8_valid_aux bs.length bs (Nat.le_refl _)

private theorem sanitizeUtf8_idemp_aux (n : Nat) :
    ∀ bs : List Nat, bs.length ≤ n → validUtf8 bs = true → sanitizeUtf8 bs = bs := by
  induction n with
  | zero =>
    intro bs hlen _
    cases bs with
    | nil => rfl
    | cons _ _ => simp at hlen
  | succ n ih =>
    intro bs hlen hv
    cases bs with
    | nil => rfl
    | cons b rest =>
      simp only [List.length_cons] at hlen
      unfold sanitizeUtf8
      by_cases hb1 : b < 128
      · unfold validUtf8 at hv; simp only [hb1, ↓reduceIte] at hv
        simp [hb1, ih rest (by omega) hv]
      · simp only [hb1, ↓reduceIte]
        unfold validUtf8 at hv
        simp only [hb1, ↓reduceIte] at hv
        cases h2 : isUtf8Lead2 b
        · simp only [h2, Bool.false_eq_true, ↓reduceIte] at hv ⊢
          cases h3 : isUtf8Lead3 b
          · simp only [h3, Bool.false_eq_true, ↓reduceIte] at hv ⊢
            cases h4 : isUtf8Lead4 b
            · simp [h4] at hv
            · simp only [h4, ↓reduceIte] at hv ⊢
              cases rest with
              | nil => simp at hv
              | cons b1 rest1 =>
                cases rest1 with
                | nil => simp at hv
                | cons b2 rest2 =>
                  cases rest2 with
                  | nil => simp at hv
                  | cons b3 r3 =>
                    simp only [Bool.and_eq_true] at hv
                    simp [hv.1, ih r3 (by simp at hlen; omega) hv.2]
          · simp only [h3, ↓reduceIte] at hv ⊢
            cases rest with
            | nil => simp at hv
            | cons b1 rest1 =>
              cases rest1 with
              | nil => simp at hv
              | cons b2 r2 =>
                simp only [Bool.and_eq_true] at hv
                simp [hv.1, ih r2 (by simp at hlen; omega) hv.2]
        · simp only [h2, ↓reduceIte] at hv ⊢
          cases rest with
          | nil => simp at hv
          | cons b1 r1 =>
            simp only [Bool.and_eq_true] at hv
            simp [hv.1, ih r1 (by simp at hlen; omega) hv.2]

/-- `sanitizeUtf8` is the identity on all already-valid RFC 3629 UTF-8 byte sequences (zero-copy fast path). -/
theorem sanitizeUtf8_idempotent (bs : List Nat) (h : validUtf8 bs = true) :
    sanitizeUtf8 bs = bs :=
  sanitizeUtf8_idemp_aux bs.length bs (Nat.le_refl _) h

end Alien.Otel.ProtoProofs
