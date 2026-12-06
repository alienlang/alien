/- AlienWeb Formal Safety Models (`bench/verify/web/AlienWebSafety.lean`)
   Dependency-free Lean 4 (Init core only, no Lake, no Mathlib, 0 sorry, 0 admit, 0 custom axioms).

   Proves eight abstract safety models corresponding to `docs/ALIEN-WEB-DESIGN.md` Section 9:
   1. `HtmlEscapeSafety`: Byte-level HTML text escaping (`escapeText`), JSON-script escaping (`escapeJsonScript`),
      real byte-prefix URL scheme allowlist (`safeUrlBytes` checking `http://`, `https://`, `mailto:`, single-slash
      `/`, `./`, `../`, `#`, `?` while rejecting C0/DEL controls, backslash `\`, and `//`), and `u-` user ID prefixing.
   2. `AlpnTlsSafety`: Single-writer monotonic write-sequence uniqueness (`sentNonces.Nodup`), FIFO KeyUpdate
      queueing, and `ConnSupervisor` close-once + single `SocketBudget` release strictly after both halves exit.
   3. `AlnrStreamSafety`: Monotonic odd stream IDs (`NoDup`), single-stream directional phase machine
      (`idle -> open -> halfClosedRemote | drainingEarly -> closed`), `GOAWAY` last-stream freeze, and
      directional credit bounds (`used <= granted`, `avail <= maxWin`).
   4. `WebSessionProto`: Finite-state binary protocol graph duality involution (`dualGraph (dualGraph g) = g`)
      for unary, server-stream, and live-view session descriptors.
   5. `LiveCdcFreshness`: Single-shard monotonic `lastApplied` watermark, `shardCommit`/`applyContiguous`/
      `watermarkSweep`/`resyncSnap` invariants, and conditional convergence reaching `shardHead` once a sweep
      and fresh snapshot (`snapTx >= max lastApplied targetTx`) complete.
   6. `ReaderFenceLease`: Multi-reader count fencing ensuring `pinReleased = true -> revoked = true /\ activeReaders = 0`.
   7. `Http1FramingSafety`: HTTP/1.1 request smuggling state machine (`Transfer-Encoding` -> 501, duplicate
      `Content-Length` -> 400, obs-fold/CTL/DEL header values -> 400, non-canonical paths `//`/`.`/`..` -> 400).
   8. `SafeHtmlBuilderSoundness`: Streaming `SafeHtmlBuilder` state machine equivalence to `HtmlEscapeSafety.escapeText`,
      zero raw unescaped HTML bytes on `pushText`, and `safeUrlBytes` allowlist + control/protocol-relative safety.

   Model assumptions (honest scope): these are abstract transition-system and byte-automaton models of the pure
   Alien modules under `lib/exp/web/`, paired with differential conformance and live integration tests in
   `tests/web/`. They are not mechanically extracted from compiled machine code. -/

namespace AlienWebSafety

-- ============================================================================
-- 1. HtmlEscapeSafety
-- ============================================================================
namespace HtmlEscapeSafety

def escapeByte (b : UInt8) : List UInt8 :=
  if b == 38 then [38, 97, 109, 112, 59]
  else if b == 60 then [38, 108, 116, 59]
  else if b == 62 then [38, 103, 116, 59]
  else if b == 34 then [38, 113, 117, 111, 116, 59]
  else if b == 39 then [38, 35, 120, 50, 55, 59]
  else [b]

def escapeText : List UInt8 -> List UInt8
  | [] => []
  | b :: rest => escapeByte b ++ escapeText rest

def noRawTagOrQuote (xs : List UInt8) : Prop :=
  ∀ c ∈ xs, c ≠ 60 ∧ c ≠ 62 ∧ c ≠ 34 ∧ c ≠ 39

theorem escapeByte_no_raw (b : UInt8) : noRawTagOrQuote (escapeByte b) := by
  unfold escapeByte noRawTagOrQuote
  split
  · intro c hc; simp at hc; rcases hc with rfl | rfl | rfl | rfl | rfl <;> decide
  · split
    · intro c hc; simp at hc; rcases hc with rfl | rfl | rfl | rfl <;> decide
    · split
      · intro c hc; simp at hc; rcases hc with rfl | rfl | rfl | rfl <;> decide
      · split
        · intro c hc; simp at hc; rcases hc with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
        · split
          · intro c hc; simp at hc; rcases hc with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
          · intro c hc
            simp at hc
            subst hc
            rename_i h38 h60 h62 h34 h39
            refine ⟨?_, ?_, ?_, ?_⟩
            · intro h; subst h; exact h60 rfl
            · intro h; subst h; exact h62 rfl
            · intro h; subst h; exact h34 rfl
            · intro h; subst h; exact h39 rfl

theorem escapeText_no_raw (xs : List UInt8) : noRawTagOrQuote (escapeText xs) := by
  induction xs with
  | nil => intro c hc; simp [escapeText] at hc
  | cons b rest ih =>
    intro c hc
    simp [escapeText] at hc
    rcases hc with h1 | h2
    · exact escapeByte_no_raw b c h1
    · exact ih c h2

def escapeJsonScriptByte (b : UInt8) : List UInt8 :=
  if b == 60 then [92, 117, 48, 48, 51, 99]
  else if b == 62 then [92, 117, 48, 48, 51, 101]
  else if b == 38 then [92, 117, 48, 48, 50, 54]
  else [b]

def escapeJsonScript : List UInt8 -> List UInt8
  | [] => []
  | b :: rest => escapeJsonScriptByte b ++ escapeJsonScript rest

theorem escapeJsonScript_no_angle_or_amp (xs : List UInt8) :
    ∀ c ∈ escapeJsonScript xs, c ≠ 60 ∧ c ≠ 62 ∧ c ≠ 38 := by
  induction xs with
  | nil => intro c hc; simp [escapeJsonScript] at hc
  | cons b rest ih =>
    intro c hc
    simp [escapeJsonScript] at hc
    rcases hc with h1 | h2
    · unfold escapeJsonScriptByte at h1
      split at h1
      · simp at h1; rcases h1 with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
      · split at h1
        · simp at h1; rcases h1 with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
        · split at h1
          · simp at h1; rcases h1 with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
          · simp at h1
            subst h1
            rename_i h60 h62 h38
            refine ⟨?_, ?_, ?_⟩
            · intro h; subst h; exact h60 rfl
            · intro h; subst h; exact h62 rfl
            · intro h; subst h; exact h38 rfl
    · exact ih c h2

def isBadUrlByte (b : UInt8) : Bool :=
  b <= 31 || b == 127 || b == 92

def hasBadUrlByte : List UInt8 -> Bool
  | [] => false
  | b :: rest => isBadUrlByte b || hasBadUrlByte rest

def isProtocolRelative : List UInt8 -> Bool
  | 47 :: 47 :: _ => true
  | _ => false

def asciiLowerByte (b : UInt8) : UInt8 :=
  if 65 ≤ b && b ≤ 90 then b + 32 else b

def startsWithCi : List UInt8 -> List UInt8 -> Bool
  | _, [] => true
  | [], _ :: _ => false
  | x :: xs, y :: ys => asciiLowerByte x == y && startsWithCi xs ys

def hasAllowedUrlPrefix (u : List UInt8) : Bool :=
  startsWithCi u [104, 116, 116, 112, 115, 58, 47, 47] || -- https://
  startsWithCi u [104, 116, 116, 112, 58, 47, 47] ||      -- http://
  startsWithCi u [109, 97, 105, 108, 116, 111, 58] ||     -- mailto:
  (match u with
   | 47 :: [] => true
   | 47 :: b :: _ => b != 47 && b != 92
   | 46 :: 47 :: _ => true
   | 46 :: 46 :: 47 :: _ => true
   | 35 :: _ => true
   | 63 :: _ => true
   | _ => false)

def safeUrlBytes (u : List UInt8) : List UInt8 :=
  if u.isEmpty || hasBadUrlByte u || isProtocolRelative u || !(hasAllowedUrlPrefix u) then
    [35, 98, 108, 111, 99, 107, 101, 100]
  else u

theorem hasBadUrlByte_false_forall (u : List UInt8) (h : hasBadUrlByte u = false) :
    ∀ b ∈ u, b > 31 ∧ b ≠ 127 ∧ b ≠ 92 := by
  induction u with
  | nil => intro b hb; simp at hb
  | cons x rest ih =>
    simp [hasBadUrlByte, isBadUrlByte] at h
    rcases h with ⟨⟨⟨h1, h2⟩, h3⟩, hrest⟩
    intro b hb
    simp at hb
    rcases hb with rfl | hmem
    · refine ⟨?_, h2, h3⟩
      omega
    · exact ih hrest b hmem

theorem safeUrl_no_controls_or_backslash (u : List UInt8) :
    ∀ b ∈ safeUrlBytes u, b > 31 ∧ b ≠ 127 ∧ b ≠ 92 := by
  unfold safeUrlBytes
  split
  · intro b hb; simp at hb
    rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · rename_i hcond
    have hbad : hasBadUrlByte u = false := by
      cases hb : hasBadUrlByte u
      · rfl
      · exfalso; apply hcond; simp [hb]
    exact hasBadUrlByte_false_forall u hbad

theorem safeUrl_not_protocol_relative (u : List UInt8) :
    isProtocolRelative (safeUrlBytes u) = false := by
  unfold safeUrlBytes
  split
  · decide
  · rename_i hcond
    cases hp : isProtocolRelative u
    · rfl
    · exfalso; apply hcond; simp [hp]

theorem safeUrl_enforces_prefix_allowlist (u : List UInt8) :
    hasAllowedUrlPrefix (safeUrlBytes u) = true := by
  unfold safeUrlBytes
  split
  · decide
  · rename_i hcond
    cases hp : hasAllowedUrlPrefix u
    · exfalso; apply hcond; simp [hp]
    · rfl

theorem safeUrl_blocks_javascript_and_tab :
    safeUrlBytes [106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 49] = [35, 98, 108, 111, 99, 107, 101, 100] ∧
    safeUrlBytes [106, 97, 118, 97, 9, 115, 99, 114, 105, 112, 116, 58, 49] = [35, 98, 108, 111, 99, 107, 101, 100] := by
  decide

def prefixUserId (xs : List UInt8) : List UInt8 :=
  117 :: 45 :: xs -- "u-"

theorem prefixUserId_never_starts_aw (xs : List UInt8) :
    startsWithCi (prefixUserId xs) [97, 119, 45] = false := by
  simp [prefixUserId, startsWithCi, asciiLowerByte]

theorem html_escape_witness :
    escapeText [60, 115, 62] = [38, 108, 116, 59, 115, 38, 103, 116, 59] ∧
    safeUrlBytes [47, 47, 101] = [35, 98, 108, 111, 99, 107, 101, 100] ∧
    safeUrlBytes [104, 116, 116, 112, 115, 58, 47, 47, 120] = [104, 116, 116, 112, 115, 58, 47, 47, 120] := by
  decide

end HtmlEscapeSafety

-- ============================================================================
-- 2. AlpnTlsSafety (Single-Owner Nonce Monotonicity & ConnSupervisor Close-Once)
-- ============================================================================
namespace AlpnTlsSafety

structure TlsConnState where
  readerAlive   : Bool
  writerAlive   : Bool
  writeSeq      : Nat
  sentNonces    : List Nat
  fdClosedCount : Nat
  budgetRelCnt  : Nat
  keyEpoch      : Nat
  pendingKU     : Nat
  deriving DecidableEq

def TlsConnState.init : TlsConnState :=
  { readerAlive := true, writerAlive := true, writeSeq := 0, sentNonces := [],
    fdClosedCount := 0, budgetRelCnt := 0, keyEpoch := 0, pendingKU := 0 }

inductive TlsStep : TlsConnState -> TlsConnState -> Prop where
  | writeRecord {s : TlsConnState} (hw : s.writerAlive = true) (hopen : s.fdClosedCount = 0) :
      TlsStep s { s with writeSeq := s.writeSeq + 1, sentNonces := s.writeSeq :: s.sentNonces }
  | enqueueKeyUpdate {s : TlsConnState} (hr : s.readerAlive = true) (hopen : s.fdClosedCount = 0) :
      TlsStep s { s with pendingKU := s.pendingKU + 1 }
  | applyKeyUpdate {s : TlsConnState} (hw : s.writerAlive = true) (hku : s.pendingKU > 0) (hopen : s.fdClosedCount = 0) :
      TlsStep s { s with keyEpoch := s.keyEpoch + 1, pendingKU := s.pendingKU - 1 }
  | readerExit {s : TlsConnState} (hr : s.readerAlive = true) :
      TlsStep s { s with readerAlive := false }
  | writerExit {s : TlsConnState} (hw : s.writerAlive = true) :
      TlsStep s { s with writerAlive := false }
  | supervisorClose {s : TlsConnState} (hr : s.readerAlive = false) (hw : s.writerAlive = false)
      (hopen : s.fdClosedCount = 0) :
      TlsStep s { s with fdClosedCount := 1, budgetRelCnt := 1 }

inductive Reachable : TlsConnState -> Prop where
  | base : Reachable TlsConnState.init
  | step {s s'} : Reachable s -> TlsStep s s' -> Reachable s'

def Inv (s : TlsConnState) : Prop :=
  (∀ x ∈ s.sentNonces, x < s.writeSeq) ∧
  s.sentNonces.Nodup ∧
  s.fdClosedCount ≤ 1 ∧
  s.budgetRelCnt = s.fdClosedCount ∧
  (s.fdClosedCount = 1 -> s.readerAlive = false ∧ s.writerAlive = false)

theorem init_inv : Inv TlsConnState.init := by
  refine ⟨?_, by simp [TlsConnState.init], by decide, rfl, ?_⟩
  · intro x hx; simp [TlsConnState.init] at hx
  · intro h; simp [TlsConnState.init] at h

theorem step_inv {s s'} (hi : Inv s) (hs : TlsStep s s') : Inv s' := by
  rcases hi with ⟨hlt, hnd, hfc, hbr, hcl⟩
  cases hs with
  | writeRecord hw hopen =>
    dsimp [Inv]
    refine ⟨?_, ?_, hfc, hbr, ?_⟩
    · intro x hx
      simp at hx
      rcases hx with rfl | hm
      · omega
      · have := hlt x hm; omega
    · refine List.nodup_cons.mpr ⟨?_, hnd⟩
      intro hmem
      have := hlt s.writeSeq hmem
      omega
    · intro h1; rw [hopen] at h1; cases h1
  | enqueueKeyUpdate hr hopen =>
    exact ⟨hlt, hnd, hfc, hbr, hcl⟩
  | applyKeyUpdate hw hku hopen =>
    exact ⟨hlt, hnd, hfc, hbr, hcl⟩
  | readerExit hr =>
    dsimp [Inv]
    refine ⟨hlt, hnd, hfc, hbr, ?_⟩
    intro h1; exact ⟨rfl, (hcl h1).2⟩
  | writerExit hw =>
    dsimp [Inv]
    refine ⟨hlt, hnd, hfc, hbr, ?_⟩
    intro h1; exact ⟨(hcl h1).1, rfl⟩
  | supervisorClose hr hw hopen =>
    dsimp [Inv]
    refine ⟨hlt, hnd, by decide, rfl, ?_⟩
    intro _; exact ⟨hr, hw⟩

theorem reachable_inv {s} (hr : Reachable s) : Inv s := by
  induction hr with
  | base => exact init_inv
  | step _ hs ih => exact step_inv ih hs

theorem tls_nonce_unique {s} (hr : Reachable s) : s.sentNonces.Nodup :=
  (reachable_inv hr).2.1

theorem tls_close_once_and_single_budget {s} (hr : Reachable s) :
    s.fdClosedCount ≤ 1 ∧ s.budgetRelCnt = s.fdClosedCount :=
  ⟨(reachable_inv hr).2.2.1, (reachable_inv hr).2.2.2.1⟩

theorem tls_never_closes_while_half_alive {s} (hr : Reachable s) (h : s.fdClosedCount = 1) :
    s.readerAlive = false ∧ s.writerAlive = false :=
  (reachable_inv hr).2.2.2.2 h

theorem tls_crash_close_witness :
    ∃ s, Reachable s ∧ s.sentNonces = [0] ∧ s.fdClosedCount = 1 ∧ s.budgetRelCnt = 1 := by
  let s1 := { TlsConnState.init with writeSeq := 1, sentNonces := [0] }
  let s2 := { s1 with writerAlive := false }
  let s3 := { s2 with readerAlive := false }
  let s4 := { s3 with fdClosedCount := 1, budgetRelCnt := 1 }
  refine ⟨s4, ?_, rfl, rfl, rfl⟩
  have r1 : Reachable s1 := Reachable.step Reachable.base (TlsStep.writeRecord rfl rfl)
  have r2 : Reachable s2 := Reachable.step r1 (TlsStep.writerExit rfl)
  have r3 : Reachable s3 := Reachable.step r2 (TlsStep.readerExit rfl)
  exact Reachable.step r3 (TlsStep.supervisorClose rfl rfl rfl)

end AlpnTlsSafety

-- ============================================================================
-- 3. AlnrStreamSafety (Monotonic Odd Stream IDs, DRAINING_EARLY & Credits)
-- ============================================================================
namespace AlnrStreamSafety

inductive StreamPhase where
  | idle | open_ | halfClosedRemote | drainingEarly | closed
  deriving DecidableEq

structure AlnrState where
  phase       : StreamPhase
  lastSid     : Nat
  openedSids  : List Nat
  c2sGranted  : Nat
  c2sUsed     : Nat
  s2cGranted  : Nat
  s2cUsed     : Nat
  maxWin      : Nat
  goawaySent  : Bool
  goawaySid   : Nat
  deriving DecidableEq

def AlnrState.init (mw : Nat) : AlnrState :=
  { phase := .idle, lastSid := 0, openedSids := [], c2sGranted := 0, c2sUsed := 0,
    s2cGranted := 0, s2cUsed := 0, maxWin := mw, goawaySent := false, goawaySid := 0 }

inductive AlnrStep : AlnrState -> AlnrState -> Prop where
  | openStream {s : AlnrState} (sid c2s s2c : Nat) (hodd : sid % 2 = 1) (hgt : sid > s.lastSid)
      (hnga : s.goawaySent = false) (hc : c2s ≤ s.maxWin) (hs : s2c ≤ s.maxWin) :
      AlnrStep s { s with phase := .open_, lastSid := sid, openedSids := sid :: s.openedSids,
                          c2sGranted := c2s, c2sUsed := 0, s2cGranted := s2c, s2cUsed := 0 }
  | clientData {s : AlnrState} (bytes : Nat) (hph : s.phase = .open_ ∨ s.phase = .drainingEarly)
      (hcred : s.c2sUsed + bytes ≤ s.c2sGranted) :
      AlnrStep s { s with c2sUsed := s.c2sUsed + bytes }
  | clientFinOpen {s : AlnrState} (hph : s.phase = .open_) :
      AlnrStep s { s with phase := .halfClosedRemote }
  | clientFinEarly {s : AlnrState} (hph : s.phase = .drainingEarly) :
      AlnrStep s { s with phase := .closed }
  | serverData {s : AlnrState} (bytes : Nat) (hph : s.phase = .open_ ∨ s.phase = .halfClosedRemote)
      (hcred : s.s2cUsed + bytes ≤ s.s2cGranted) :
      AlnrStep s { s with s2cUsed := s.s2cUsed + bytes }
  | serverEarlyFin {s : AlnrState} (hph : s.phase = .open_) :
      AlnrStep s { s with phase := .drainingEarly }
  | serverFinClosed {s : AlnrState} (hph : s.phase = .halfClosedRemote) :
      AlnrStep s { s with phase := .closed }
  | grantS2C {s : AlnrState} (add : Nat) (hph : s.phase = .open_ ∨ s.phase = .halfClosedRemote)
      (hcap : (s.s2cGranted - s.s2cUsed) + add ≤ s.maxWin) :
      AlnrStep s { s with s2cGranted := s.s2cGranted + add }
  | clientCancel {s : AlnrState} (hph : s.phase ≠ .idle) :
      AlnrStep s { s with phase := .closed }
  | sendGoaway {s : AlnrState} (hnga : s.goawaySent = false) :
      AlnrStep s { s with goawaySent := true, goawaySid := s.lastSid }

inductive Reachable (mw : Nat) : AlnrState -> Prop where
  | base : Reachable mw (AlnrState.init mw)
  | step {s s'} : Reachable mw s -> AlnrStep s s' -> Reachable mw s'

def Inv (s : AlnrState) : Prop :=
  (∀ x ∈ s.openedSids, x % 2 = 1 ∧ x ≤ s.lastSid) ∧
  s.openedSids.Nodup ∧
  s.c2sUsed ≤ s.c2sGranted ∧
  s.s2cUsed ≤ s.s2cGranted ∧
  s.c2sGranted - s.c2sUsed ≤ s.maxWin ∧
  s.s2cGranted - s.s2cUsed ≤ s.maxWin ∧
  (s.goawaySent = true -> s.lastSid = s.goawaySid)

theorem init_inv (mw : Nat) : Inv (AlnrState.init mw) := by
  dsimp [Inv, AlnrState.init]
  refine ⟨?_, by simp, by omega, by omega, by omega, by omega, ?_⟩
  · intro x hx; simp at hx
  · intro h; cases h

theorem step_inv {s s'} (hi : Inv s) (hs : AlnrStep s s') : Inv s' := by
  rcases hi with ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  cases hs with
  | openStream sid c2s s2c hodd hgt hnga hcm hsm =>
    dsimp [Inv]
    refine ⟨?_, ?_, by omega, by omega, by omega, by omega, ?_⟩
    · intro x hx; simp at hx
      rcases hx with rfl | hm
      · exact ⟨hodd, Nat.le_refl _⟩
      · have := hsids x hm; exact ⟨this.1, by omega⟩
    · refine List.nodup_cons.mpr ⟨?_, hnd⟩
      intro hm; have := (hsids sid hm).2; omega
    · intro h; rw [hnga] at h; cases h
  | clientData bytes _ hcred =>
    dsimp [Inv]
    exact ⟨hsids, hnd, hcred, hsc, by omega, hsw, hga⟩
  | clientFinOpen _ => exact ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  | clientFinEarly _ => exact ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  | serverData bytes _ hcred =>
    dsimp [Inv]
    exact ⟨hsids, hnd, hc, hcred, hcw, by omega, hga⟩
  | serverEarlyFin _ => exact ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  | serverFinClosed _ => exact ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  | grantS2C add _ hcap =>
    dsimp [Inv]
    exact ⟨hsids, hnd, hc, by omega, hcw, by omega, hga⟩
  | clientCancel _ => exact ⟨hsids, hnd, hc, hsc, hcw, hsw, hga⟩
  | sendGoaway _ =>
    dsimp [Inv]
    exact ⟨hsids, hnd, hc, hsc, hcw, hsw, fun _ => rfl⟩

theorem reachable_inv {mw s} (hr : Reachable mw s) : Inv s := by
  induction hr with
  | base => exact init_inv mw
  | step _ hs ih => exact step_inv ih hs

theorem alnr_stream_ids_odd_unique {mw s} (hr : Reachable mw s) :
    (∀ x ∈ s.openedSids, x % 2 = 1) ∧ s.openedSids.Nodup :=
  ⟨fun x hx => ((reachable_inv hr).1 x hx).1, (reachable_inv hr).2.1⟩

theorem alnr_credit_conservation {mw s} (hr : Reachable mw s) :
    s.c2sUsed ≤ s.c2sGranted ∧ s.s2cUsed ≤ s.s2cGranted ∧
    s.c2sGranted - s.c2sUsed ≤ s.maxWin ∧ s.s2cGranted - s.s2cUsed ≤ s.maxWin :=
  ⟨(reachable_inv hr).2.2.1, (reachable_inv hr).2.2.2.1,
   (reachable_inv hr).2.2.2.2.1, (reachable_inv hr).2.2.2.2.2.1⟩

theorem alnr_goaway_freezes_last_sid {mw s} (hr : Reachable mw s) (hga : s.goawaySent = true) :
    s.lastSid = s.goawaySid :=
  (reachable_inv hr).2.2.2.2.2.2 hga

theorem alnr_draining_early_witness :
    ∃ s, Reachable 1024 s ∧ s.phase = .closed ∧ s.c2sUsed = 256 ∧ s.openedSids = [1] := by
  let s1 : AlnrState :=
    { AlnrState.init 1024 with
      phase := .open_, lastSid := 1, openedSids := [1],
      c2sGranted := 512, c2sUsed := 0, s2cGranted := 512, s2cUsed := 0 }
  let s2 : AlnrState := { s1 with phase := .drainingEarly }
  let s3 : AlnrState := { s2 with c2sUsed := 256 }
  let s4 : AlnrState := { s3 with phase := .closed }
  refine ⟨s4, ?_, rfl, rfl, rfl⟩
  have r1 : Reachable 1024 s1 := Reachable.step Reachable.base
    (AlnrStep.openStream 1 512 512 rfl (by decide) rfl (by decide) (by decide))
  have r2 : Reachable 1024 s2 := Reachable.step r1 (AlnrStep.serverEarlyFin rfl)
  have r3 : Reachable 1024 s3 := Reachable.step r2 (AlnrStep.clientData 256 (Or.inr rfl) (by decide))
  exact Reachable.step r3 (AlnrStep.clientFinEarly rfl)

end AlnrStreamSafety

-- ============================================================================
-- 4. WebSessionProto (ACR Binary Session Protocol Duality)
-- ============================================================================
namespace WebSessionProto

inductive Step where
  | end_
  | send (label : Nat) (next : Nat)
  | recv (label : Nat) (next : Nat)
  | offer (l r : Nat)
  | select (l r : Nat)
  deriving DecidableEq

def dualStep : Step -> Step
  | .end_ => .end_
  | .send lbl nxt => .recv lbl nxt
  | .recv lbl nxt => .send lbl nxt
  | .offer l r => .select l r
  | .select l r => .offer l r

def dualGraph (g : List Step) : List Step := g.map dualStep

theorem dualStep_involutive (st : Step) : dualStep (dualStep st) = st := by
  cases st <;> rfl

theorem dualGraph_involutive (g : List Step) : dualGraph (dualGraph g) = g := by
  induction g with
  | nil => rfl
  | cons st rest ih =>
    unfold dualGraph at *
    simp [dualStep_involutive, ih]

def unaryProto : List Step := [.send 1 1, .recv 2 2, .end_]
def serverStreamProto : List Step := [.send 1 1, .offer 2 3, .recv 3 1, .recv 4 4, .end_]
def liveViewProto : List Step := [.send 10 1, .recv 11 2, .select 3 5, .send 12 4, .recv 13 2, .send 14 6, .end_]

theorem builtin_protocols_dual_involutive :
    dualGraph (dualGraph unaryProto) = unaryProto ∧
    dualGraph (dualGraph serverStreamProto) = serverStreamProto ∧
    dualGraph (dualGraph liveViewProto) = liveViewProto :=
  ⟨dualGraph_involutive _, dualGraph_involutive _, dualGraph_involutive _⟩

end WebSessionProto

-- ============================================================================
-- 5. LiveCdcFreshness (Per-Shard Watermark & Lost-Final-Commit Convergence)
-- ============================================================================
namespace LiveCdcFreshness

structure CdcState where
  shardHead    : Nat
  lastApplied  : Nat
  gapPending   : Bool
  targetTx     : Nat
  deriving DecidableEq

def CdcState.init : CdcState :=
  { shardHead := 0, lastApplied := 0, gapPending := false, targetTx := 0 }

inductive CdcStep : CdcState -> CdcState -> Prop where
  | shardCommit {s : CdcState} :
      CdcStep s { s with shardHead := s.shardHead + 1 }
  | applyContiguous {s : CdcState} (hgap : s.gapPending = false) (hnext : s.lastApplied + 1 ≤ s.shardHead) :
      CdcStep s { s with lastApplied := s.lastApplied + 1 }
  | watermarkSweep {s : CdcState} (hbehind : s.lastApplied < s.shardHead) :
      CdcStep s { s with gapPending := true, targetTx := max s.targetTx s.shardHead }
  | resyncSnap {s : CdcState} (snapTx : Nat)
      (hbound : snapTx ≤ s.shardHead)
      (hfresh : snapTx ≥ max s.lastApplied s.targetTx) :
      CdcStep s { s with lastApplied := snapTx, gapPending := false, targetTx := snapTx }

inductive Reachable : CdcState -> Prop where
  | base : Reachable CdcState.init
  | step {s s'} : Reachable s -> CdcStep s s' -> Reachable s'

def Inv (s : CdcState) : Prop :=
  s.lastApplied ≤ s.shardHead ∧ s.targetTx ≤ s.shardHead

theorem init_inv : Inv CdcState.init := ⟨Nat.le_refl 0, Nat.le_refl 0⟩

theorem step_inv {s s'} (hi : Inv s) (hs : CdcStep s s') : Inv s' := by
  rcases hi with ⟨hla, ht⟩
  cases hs with
  | shardCommit => dsimp [Inv]; exact ⟨by omega, by omega⟩
  | applyContiguous _ hnext => dsimp [Inv]; exact ⟨hnext, ht⟩
  | watermarkSweep _ => dsimp [Inv]; exact ⟨hla, by omega⟩
  | resyncSnap snapTx hbound _ => dsimp [Inv]; exact ⟨hbound, hbound⟩

theorem reachable_inv {s} (hr : Reachable s) : Inv s := by
  induction hr with
  | base => exact init_inv
  | step _ hs ih => exact step_inv ih hs

theorem cdc_monotonic_step {s s'} (hs : CdcStep s s') : s.lastApplied ≤ s'.lastApplied := by
  cases hs with
  | shardCommit => dsimp; omega
  | applyContiguous _ _ => dsimp; omega
  | watermarkSweep _ => dsimp; omega
  | resyncSnap snapTx _ hfresh => dsimp; omega

theorem cdc_resync_reaches_advertised_head {s} (hr : Reachable s) (hbehind : s.lastApplied < s.shardHead) :
    ∃ s1 s2, CdcStep s s1 ∧ CdcStep s1 s2 ∧ s2.lastApplied = s.shardHead ∧ s2.gapPending = false := by
  have hi := reachable_inv hr
  rcases hi with ⟨hla, ht⟩
  let s1 : CdcState := { s with gapPending := true, targetTx := max s.targetTx s.shardHead }
  let s2 : CdcState := { s1 with lastApplied := s.shardHead, gapPending := false, targetTx := s.shardHead }
  refine ⟨s1, s2, CdcStep.watermarkSweep hbehind, ?_, rfl, rfl⟩
  exact CdcStep.resyncSnap (s := s1) s.shardHead (Nat.le_refl _) (by dsimp [s1]; omega)

end LiveCdcFreshness

-- ============================================================================
-- 6. ReaderFenceLease (All-Path All-Reader-Fenced MVCC Pin Safety)
-- ============================================================================
namespace ReaderFenceLease

structure LeaseState where
  revoked       : Bool
  activeReaders : Nat
  pinReleased   : Bool
  deriving DecidableEq

def LeaseState.init : LeaseState :=
  { revoked := false, activeReaders := 1, pinReleased := false }

inductive LeaseStep : LeaseState -> LeaseState -> Prop where
  | addReader {s : LeaseState} (hopen : s.revoked = false) (hpin : s.pinReleased = false) :
      LeaseStep s { s with activeReaders := s.activeReaders + 1 }
  | doneReader {s : LeaseState} (hpos : s.activeReaders > 0) :
      LeaseStep s { s with activeReaders := s.activeReaders - 1 }
  | revoke {s : LeaseState} :
      LeaseStep s { s with revoked := true }
  | killReader {s : LeaseState} (hrev : s.revoked = true) (hpos : s.activeReaders > 0) :
      LeaseStep s { s with activeReaders := s.activeReaders - 1 }
  | releasePin {s : LeaseState} (hrev : s.revoked = true) (hempty : s.activeReaders = 0) :
      LeaseStep s { s with pinReleased := true }

inductive Reachable : LeaseState -> Prop where
  | base : Reachable LeaseState.init
  | step {s s'} : Reachable s -> LeaseStep s s' -> Reachable s'

def Inv (s : LeaseState) : Prop :=
  s.pinReleased = true -> s.revoked = true ∧ s.activeReaders = 0

theorem init_inv : Inv LeaseState.init := by
  intro h; simp [LeaseState.init] at h

theorem step_inv {s s'} (hi : Inv s) (hs : LeaseStep s s') : Inv s' := by
  cases hs with
  | addReader hopen hpin => dsimp [Inv]; intro h; rw [hpin] at h; cases h
  | doneReader hpos => dsimp [Inv]; intro h; have := hi h; omega
  | revoke => dsimp [Inv]; intro h; exact ⟨rfl, (hi h).2⟩
  | killReader hrev hpos => dsimp [Inv]; intro h; exact ⟨hrev, by have := (hi h).2; omega⟩
  | releasePin hrev hempty => dsimp [Inv]; intro _; exact ⟨hrev, hempty⟩

theorem reachable_inv {s} (hr : Reachable s) : Inv s := by
  induction hr with
  | base => exact init_inv
  | step _ hs ih => exact step_inv ih hs

theorem lease_no_active_reader_after_pin_release {s} (hr : Reachable s) (hrel : s.pinReleased = true) :
    s.activeReaders = 0 ∧ s.revoked = true :=
  let h := reachable_inv hr hrel; ⟨h.2, h.1⟩

theorem lease_multi_reader_fence_witness :
    ∃ s, Reachable s ∧ s.pinReleased = true ∧ s.activeReaders = 0 := by
  let s1 : LeaseState := { LeaseState.init with activeReaders := 2 }
  let s2 : LeaseState := { s1 with revoked := true }
  let s3 : LeaseState := { s2 with activeReaders := 1 }
  let s4 : LeaseState := { s3 with activeReaders := 0 }
  let s5 : LeaseState := { s4 with pinReleased := true }
  refine ⟨s5, ?_, rfl, rfl⟩
  have r1 : Reachable s1 := Reachable.step Reachable.base (LeaseStep.addReader rfl rfl)
  have r2 : Reachable s2 := Reachable.step r1 LeaseStep.revoke
  have r3 : Reachable s3 := Reachable.step r2 (LeaseStep.killReader rfl (by decide))
  have r4 : Reachable s4 := Reachable.step r3 (LeaseStep.killReader rfl (by decide))
  exact Reachable.step r4 (LeaseStep.releasePin rfl rfl)

end ReaderFenceLease

-- ============================================================================
-- 7. Http1FramingSafety (HTTP/1.1 Request Smuggling & Path Canonicalization)
-- ============================================================================
namespace Http1FramingSafety

def isCtlOrDel (b : UInt8) : Bool :=
  b ≤ 31 || b == 127

def hasCtlOrDel : List UInt8 -> Bool
  | [] => false
  | b :: rest => isCtlOrDel b || hasCtlOrDel rest

def isObsFoldName : List UInt8 -> Bool
  | [] => true
  | b :: _ => b == 32 || b == 9

def hasDoubleSlash : List UInt8 -> Bool
  | 47 :: 47 :: _ => true
  | _ :: rest => hasDoubleSlash rest
  | [] => false

def hasDotSegment : List UInt8 -> Bool
  | 47 :: 46 :: [] => true
  | 47 :: 46 :: 47 :: _ => true
  | 47 :: 46 :: 46 :: [] => true
  | 47 :: 46 :: 46 :: 47 :: _ => true
  | _ :: rest => hasDotSegment rest
  | [] => false

def startsWithSlash : List UInt8 -> Bool
  | 47 :: _ => true
  | _ => false

def isCanonicalPath (p : List UInt8) : Bool :=
  startsWithSlash p && !(hasDoubleSlash p) && !(hasDotSegment p) && !(hasCtlOrDel p)

inductive H1Status where
  | parsing | accepted | rejected400 | rejected501
  deriving DecidableEq

structure H1State where
  status      : H1Status
  hasTE       : Bool
  clCount     : Nat
  bodyLen     : Nat
  headers     : List (List UInt8 × List UInt8)
  path        : List UInt8
  pathChecked : Bool
  deriving DecidableEq

def H1State.init : H1State :=
  { status := .parsing, hasTE := false, clCount := 0, bodyLen := 0,
    headers := [], path := [], pathChecked := false }

inductive H1Step : H1State -> H1State -> Prop where
  | acceptPath {s : H1State} (p : List UInt8) (hp : s.status = .parsing) (hnc : s.pathChecked = false)
      (hcan : isCanonicalPath p = true) :
      H1Step s { s with path := p, pathChecked := true }
  | rejectPath {s : H1State} (p : List UInt8) (hp : s.status = .parsing) (hnc : s.pathChecked = false)
      (hbad : isCanonicalPath p = false) :
      H1Step s { s with status := .rejected400 }
  | rejectTE {s : H1State} (hp : s.status = .parsing) :
      H1Step s { s with status := .rejected501, hasTE := true }
  | acceptCL {s : H1State} (n : Nat) (val : List UInt8) (hp : s.status = .parsing)
      (hfirst : s.clCount = 0) (hclean : hasCtlOrDel val = false) :
      H1Step s { s with clCount := 1, bodyLen := n,
                        headers := ([99, 111, 110, 116, 101, 110, 116, 45, 108, 101, 110, 103, 116, 104], val) :: s.headers }
  | rejectDupCL {s : H1State} (hp : s.status = .parsing) (hdup : s.clCount > 0) :
      H1Step s { s with status := .rejected400, clCount := s.clCount + 1 }
  | acceptHeader {s : H1State} (k v : List UInt8) (hp : s.status = .parsing)
      (hnf : isObsFoldName k = false) (hclean : hasCtlOrDel v = false) :
      H1Step s { s with headers := (k, v) :: s.headers }
  | rejectBadHeader {s : H1State} (k v : List UInt8) (hp : s.status = .parsing)
      (hbad : isObsFoldName k = true ∨ hasCtlOrDel v = true) :
      H1Step s { s with status := .rejected400 }
  | finalizeAccept {s : H1State} (hp : s.status = .parsing) (hpath : s.pathChecked = true) :
      H1Step s { s with status := .accepted }

inductive Reachable : H1State -> Prop where
  | base : Reachable H1State.init
  | step {s s'} : Reachable s -> H1Step s s' -> Reachable s'

theorem hasCtlOrDel_false_forall (xs : List UInt8) (h : hasCtlOrDel xs = false) :
    ∀ b ∈ xs, b > 31 ∧ b ≠ 127 := by
  induction xs with
  | nil => intro b hb; simp at hb
  | cons x rest ih =>
    simp [hasCtlOrDel, isCtlOrDel] at h
    rcases h with ⟨⟨h1, h2⟩, hrest⟩
    intro b hb
    simp at hb
    rcases hb with rfl | hmem
    · exact ⟨by omega, h2⟩
    · exact ih hrest b hmem

def Inv (s : H1State) : Prop :=
  ((s.status = .parsing ∨ s.status = .accepted) ->
    s.hasTE = false ∧
    s.clCount ≤ 1 ∧
    (s.clCount = 0 -> s.bodyLen = 0) ∧
    (s.pathChecked = true -> isCanonicalPath s.path = true) ∧
    (∀ kv ∈ s.headers, ∀ b ∈ kv.2, b > 31 ∧ b ≠ 127)) ∧
  (s.status = .accepted -> s.pathChecked = true)

theorem init_inv : Inv H1State.init := by
  refine ⟨?_, ?_⟩
  · intro _
    refine ⟨rfl, by decide, fun _ => rfl, ?_, ?_⟩
    · intro h; simp [H1State.init] at h
    · intro kv hkv; simp [H1State.init] at hkv
  · intro h; simp [H1State.init] at h

theorem step_inv {s s'} (hi : Inv s) (hs : H1Step s s') : Inv s' := by
  rcases hi with ⟨hpa, hacc⟩
  cases hs with
  | acceptPath p hp hnc hcan =>
    have h0 := hpa (Or.inl hp)
    rcases h0 with ⟨hte, hcl, hbl, _, hhdrs⟩
    refine ⟨?_, ?_⟩
    · intro _; exact ⟨hte, hcl, hbl, fun _ => hcan, hhdrs⟩
    · intro _; rfl
  | rejectPath p hp hnc hbad =>
    refine ⟨?_, ?_⟩
    · intro h; rcases h with h | h <;> cases h
    · intro h; cases h
  | rejectTE hp =>
    refine ⟨?_, ?_⟩
    · intro h; rcases h with h | h <;> cases h
    · intro h; cases h
  | acceptCL n val hp hfirst hclean =>
    have h0 := hpa (Or.inl hp)
    rcases h0 with ⟨hte, _, _, hpc, hhdrs⟩
    refine ⟨?_, ?_⟩
    · intro _
      refine ⟨hte, Nat.le_refl 1, ?_, hpc, ?_⟩
      · intro h; cases h
      · intro kv hkv
        simp at hkv
        rcases hkv with rfl | hmem
        · exact hasCtlOrDel_false_forall val hclean
        · exact hhdrs kv hmem
    · intro h; simp at h; rw [hp] at h; cases h
  | rejectDupCL hp hdup =>
    refine ⟨?_, ?_⟩
    · intro h; rcases h with h | h <;> cases h
    · intro h; cases h
  | acceptHeader k v hp hnf hclean =>
    have h0 := hpa (Or.inl hp)
    rcases h0 with ⟨hte, hcl, hbl, hpc, hhdrs⟩
    refine ⟨?_, ?_⟩
    · intro _
      refine ⟨hte, hcl, hbl, hpc, ?_⟩
      intro kv hkv
      simp at hkv
      rcases hkv with rfl | hmem
      · exact hasCtlOrDel_false_forall v hclean
      · exact hhdrs kv hmem
    · intro h; simp at h; rw [hp] at h; cases h
  | rejectBadHeader k v hp hbad =>
    refine ⟨?_, ?_⟩
    · intro h; rcases h with h | h <;> cases h
    · intro h; cases h
  | finalizeAccept hp hpath =>
    have h0 := hpa (Or.inl hp)
    refine ⟨fun _ => h0, fun _ => hpath⟩

theorem reachable_inv {s} (hr : Reachable s) : Inv s := by
  induction hr with
  | base => exact init_inv
  | step _ hs ih => exact step_inv ih hs

theorem accepted_request_has_unique_body_length {s} (hr : Reachable s) (ha : s.status = .accepted) :
    s.hasTE = false ∧ s.clCount ≤ 1 ∧ (s.clCount = 0 -> s.bodyLen = 0) := by
  have h0 := (reachable_inv hr).1 (Or.inr ha)
  exact ⟨h0.1, h0.2.1, h0.2.2.1⟩

theorem accepted_header_val_no_ctl_or_del {s} (hr : Reachable s) (ha : s.status = .accepted) :
    ∀ kv ∈ s.headers, ∀ b ∈ kv.2, b > 31 ∧ b ≠ 127 := by
  have h0 := (reachable_inv hr).1 (Or.inr ha)
  exact h0.2.2.2.2

theorem accepted_route_path_canonical {s} (hr : Reachable s) (ha : s.status = .accepted) :
    isCanonicalPath s.path = true := by
  have hi := reachable_inv hr
  exact (hi.1 (Or.inr ha)).2.2.2.1 (hi.2 ha)

theorem h1_framing_witness :
    (∃ s, Reachable s ∧ s.status = .accepted ∧ s.clCount = 1 ∧ s.bodyLen = 42 ∧
          isCanonicalPath s.path = true) ∧
    (∃ s, Reachable s ∧ s.status = .rejected501) ∧
    (∃ s, Reachable s ∧ s.status = .rejected400) := by
  let p : List UInt8 := [47, 117, 115, 101, 114, 115, 47, 49] -- "/users/1"
  let clv : List UInt8 := [52, 50] -- "42"
  let s1 : H1State := { H1State.init with path := p, pathChecked := true }
  let clHdr : List UInt8 × List UInt8 := ([99, 111, 110, 116, 101, 110, 116, 45, 108, 101, 110, 103, 116, 104], clv)
  let s2 : H1State := { s1 with clCount := 1, bodyLen := 42, headers := [clHdr] }
  let s3 : H1State := { s2 with status := .accepted }
  let s501 : H1State := { H1State.init with status := .rejected501, hasTE := true }
  let s400 : H1State := { H1State.init with status := .rejected400 }
  refine ⟨⟨s3, ?_, rfl, rfl, rfl, by decide⟩, ⟨s501, ?_, rfl⟩, ⟨s400, ?_, rfl⟩⟩
  · have r1 : Reachable s1 := Reachable.step Reachable.base (H1Step.acceptPath p rfl rfl (by decide))
    have r2 : Reachable s2 := Reachable.step r1 (H1Step.acceptCL 42 clv rfl rfl (by decide))
    exact Reachable.step r2 (H1Step.finalizeAccept rfl rfl)
  · exact Reachable.step Reachable.base (H1Step.rejectTE rfl)
  · exact Reachable.step Reachable.base (H1Step.rejectPath [47, 46, 46, 47, 120] rfl rfl (by decide))

end Http1FramingSafety

-- ============================================================================
-- 8. SafeHtmlBuilderSoundness (Zero-AST Streaming SafeHtmlBuilder Soundness)
-- ============================================================================
namespace SafeHtmlBuilderSoundness

open HtmlEscapeSafety

structure BuilderState where
  buf      : List UInt8
  urlAttrs : List (List UInt8)
  deriving DecidableEq

def BuilderState.init : BuilderState :=
  { buf := [], urlAttrs := [] }

def pushTextLoop : List UInt8 -> List UInt8 -> List UInt8
  | [], acc => acc
  | b :: rest, acc => pushTextLoop rest (acc ++ escapeByte b)

def pushTextBytes (xs : List UInt8) : List UInt8 :=
  pushTextLoop xs []

def pushStaticTag (st : BuilderState) (tagBytes : List UInt8) : BuilderState :=
  { st with buf := st.buf ++ tagBytes }

def pushText (st : BuilderState) (txt : List UInt8) : BuilderState :=
  { st with buf := st.buf ++ pushTextBytes txt }

def pushAttr (st : BuilderState) (name val : List UInt8) : BuilderState :=
  { st with buf := st.buf ++ [32] ++ name ++ [61, 34] ++ pushTextBytes val ++ [34] }

def pushSafeUrlAttr (st : BuilderState) (name url : List UInt8) : BuilderState :=
  let su := safeUrlBytes url
  { buf := st.buf ++ [32] ++ name ++ [61, 34] ++ pushTextBytes su ++ [34],
    urlAttrs := su :: st.urlAttrs }

inductive BuilderStep : BuilderState -> BuilderState -> Prop where
  | staticTag {st : BuilderState} (tagBytes : List UInt8) :
      BuilderStep st (pushStaticTag st tagBytes)
  | text {st : BuilderState} (txt : List UInt8) :
      BuilderStep st (pushText st txt)
  | attr {st : BuilderState} (name val : List UInt8) :
      BuilderStep st (pushAttr st name val)
  | safeUrlAttr {st : BuilderState} (name url : List UInt8) :
      BuilderStep st (pushSafeUrlAttr st name url)

inductive Reachable : BuilderState -> Prop where
  | base : Reachable BuilderState.init
  | step {st st'} : Reachable st -> BuilderStep st st' -> Reachable st'

theorem pushTextLoop_eq_append (xs acc : List UInt8) :
    pushTextLoop xs acc = acc ++ escapeText xs := by
  induction xs generalizing acc with
  | nil => simp [pushTextLoop, escapeText]
  | cons b rest ih =>
    simp [pushTextLoop, escapeText, ih, List.append_assoc]

theorem builder_equiv_to_tree_escape (st : BuilderState) (txt : List UInt8) :
    pushTextBytes txt = escapeText txt ∧ (pushText st txt).buf = st.buf ++ escapeText txt := by
  have h : pushTextBytes txt = escapeText txt := by
    unfold pushTextBytes
    rw [pushTextLoop_eq_append]
    simp
  exact ⟨h, by simp [pushText, h]⟩

theorem builder_text_step_no_raw_unescaped (txt : List UInt8) :
    noRawTagOrQuote (pushTextBytes txt) := by
  have h := (builder_equiv_to_tree_escape BuilderState.init txt).1
  rw [h]
  exact escapeText_no_raw txt

def UrlSafeInv (u : List UInt8) : Prop :=
  hasAllowedUrlPrefix u = true ∧
  isProtocolRelative u = false ∧
  (∀ b ∈ u, b > 31 ∧ b ≠ 127 ∧ b ≠ 92)

theorem builder_url_attr_safe {st : BuilderState} (hr : Reachable st) :
    ∀ u ∈ st.urlAttrs, UrlSafeInv u := by
  induction hr with
  | base =>
    intro u hu
    simp [BuilderState.init] at hu
  | step _ hs ih =>
    cases hs with
    | staticTag _ => exact ih
    | text _ => exact ih
    | attr _ _ => exact ih
    | safeUrlAttr name url =>
      intro u hu
      simp [pushSafeUrlAttr] at hu
      rcases hu with rfl | hmem
      · exact ⟨safeUrl_enforces_prefix_allowlist url,
               safeUrl_not_protocol_relative url,
               safeUrl_no_controls_or_backslash url⟩
      · exact ih u hmem

theorem builder_soundness_witness :
    ∃ st, Reachable st ∧
      st.urlAttrs = [[104, 116, 116, 112, 115, 58, 47, 47, 120], [35, 98, 108, 111, 99, 107, 101, 100]] ∧
      pushTextBytes [60, 38, 62] = [38, 108, 116, 59, 38, 97, 109, 112, 59, 38, 103, 116, 59] := by
  let st1 := pushStaticTag BuilderState.init [60, 97] -- "<a"
  let st2 := pushSafeUrlAttr st1 [104, 114, 101, 102] [106, 97, 118, 97, 115, 99, 114, 105, 112, 116, 58, 49]
  let st3 := pushSafeUrlAttr st2 [104, 114, 101, 102] [104, 116, 116, 112, 115, 58, 47, 47, 120]
  let st4 := pushText st3 [60, 38, 62]
  refine ⟨st4, ?_, by decide, by decide⟩
  have r1 : Reachable st1 := Reachable.step Reachable.base (BuilderStep.staticTag _)
  have r2 : Reachable st2 := Reachable.step r1 (BuilderStep.safeUrlAttr _ _)
  have r3 : Reachable st3 := Reachable.step r2 (BuilderStep.safeUrlAttr _ _)
  exact Reachable.step r3 (BuilderStep.text _)

end SafeHtmlBuilderSoundness

end AlienWebSafety

-- Axiom audits (every public theorem uses only standard Lean axioms, 0 sorryAx, 0 custom axioms)
#print axioms AlienWebSafety.HtmlEscapeSafety.escapeByte_no_raw
#print axioms AlienWebSafety.HtmlEscapeSafety.escapeText_no_raw
#print axioms AlienWebSafety.HtmlEscapeSafety.escapeJsonScript_no_angle_or_amp
#print axioms AlienWebSafety.HtmlEscapeSafety.hasBadUrlByte_false_forall
#print axioms AlienWebSafety.HtmlEscapeSafety.safeUrl_no_controls_or_backslash
#print axioms AlienWebSafety.HtmlEscapeSafety.safeUrl_not_protocol_relative
#print axioms AlienWebSafety.HtmlEscapeSafety.safeUrl_enforces_prefix_allowlist
#print axioms AlienWebSafety.HtmlEscapeSafety.safeUrl_blocks_javascript_and_tab
#print axioms AlienWebSafety.HtmlEscapeSafety.prefixUserId_never_starts_aw
#print axioms AlienWebSafety.HtmlEscapeSafety.html_escape_witness
#print axioms AlienWebSafety.AlpnTlsSafety.init_inv
#print axioms AlienWebSafety.AlpnTlsSafety.step_inv
#print axioms AlienWebSafety.AlpnTlsSafety.reachable_inv
#print axioms AlienWebSafety.AlpnTlsSafety.tls_nonce_unique
#print axioms AlienWebSafety.AlpnTlsSafety.tls_close_once_and_single_budget
#print axioms AlienWebSafety.AlpnTlsSafety.tls_never_closes_while_half_alive
#print axioms AlienWebSafety.AlpnTlsSafety.tls_crash_close_witness
#print axioms AlienWebSafety.AlnrStreamSafety.init_inv
#print axioms AlienWebSafety.AlnrStreamSafety.step_inv
#print axioms AlienWebSafety.AlnrStreamSafety.reachable_inv
#print axioms AlienWebSafety.AlnrStreamSafety.alnr_stream_ids_odd_unique
#print axioms AlienWebSafety.AlnrStreamSafety.alnr_credit_conservation
#print axioms AlienWebSafety.AlnrStreamSafety.alnr_goaway_freezes_last_sid
#print axioms AlienWebSafety.AlnrStreamSafety.alnr_draining_early_witness
#print axioms AlienWebSafety.WebSessionProto.dualStep_involutive
#print axioms AlienWebSafety.WebSessionProto.dualGraph_involutive
#print axioms AlienWebSafety.WebSessionProto.builtin_protocols_dual_involutive
#print axioms AlienWebSafety.LiveCdcFreshness.init_inv
#print axioms AlienWebSafety.LiveCdcFreshness.step_inv
#print axioms AlienWebSafety.LiveCdcFreshness.reachable_inv
#print axioms AlienWebSafety.LiveCdcFreshness.cdc_monotonic_step
#print axioms AlienWebSafety.LiveCdcFreshness.cdc_resync_reaches_advertised_head
#print axioms AlienWebSafety.ReaderFenceLease.init_inv
#print axioms AlienWebSafety.ReaderFenceLease.step_inv
#print axioms AlienWebSafety.ReaderFenceLease.reachable_inv
#print axioms AlienWebSafety.ReaderFenceLease.lease_no_active_reader_after_pin_release
#print axioms AlienWebSafety.ReaderFenceLease.lease_multi_reader_fence_witness
#print axioms AlienWebSafety.Http1FramingSafety.hasCtlOrDel_false_forall
#print axioms AlienWebSafety.Http1FramingSafety.init_inv
#print axioms AlienWebSafety.Http1FramingSafety.step_inv
#print axioms AlienWebSafety.Http1FramingSafety.reachable_inv
#print axioms AlienWebSafety.Http1FramingSafety.accepted_request_has_unique_body_length
#print axioms AlienWebSafety.Http1FramingSafety.accepted_header_val_no_ctl_or_del
#print axioms AlienWebSafety.Http1FramingSafety.accepted_route_path_canonical
#print axioms AlienWebSafety.Http1FramingSafety.h1_framing_witness
#print axioms AlienWebSafety.SafeHtmlBuilderSoundness.pushTextLoop_eq_append
#print axioms AlienWebSafety.SafeHtmlBuilderSoundness.builder_equiv_to_tree_escape
#print axioms AlienWebSafety.SafeHtmlBuilderSoundness.builder_text_step_no_raw_unescaped
#print axioms AlienWebSafety.SafeHtmlBuilderSoundness.builder_url_attr_safe
#print axioms AlienWebSafety.SafeHtmlBuilderSoundness.builder_soundness_witness
