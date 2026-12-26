-- @alien-proof: pinned-model
-- @alien-pins: bench/verify/acr/RaftWalMembershipSafety.pins
/- Wave 12F ACR Raft durability and membership formal verification (Proof #14): the `RWL2`
   chained-CRC32C write-ahead log with atomic snapshots and crash recovery, Raft §6 single-server
   dynamic membership, and the Wave 12C packed `AppendEntriesResp` wire plus `acr-make-ref`.
   Dependency-free Lean 4 (core Init only, no imports, no Lake, no Mathlib). 0 sorry, 0 axiom,
   0 admit, 0 native_decide, 0 partial, 0 unsafe.

   Sources modeled (`origin/main` after Wave 11E and Wave 12C, mid-file fail-closed):
   - `lib/acr_raft_store.aln`: `RaftRecovered` (:39), `voters-has` (:85), `voters-add` (:101),
     `voters-rem` (:112), `sb-u32-be!` (:140), `sb-wal-entries!` (:166), `sb-meta-body!` (:181),
     `dec-u32` (:195), `dec-u60` (:198), `dec-voters-loop` (:210), `dec-voters` (:215),
     `dec-wal-entry!` (:234), `wal-entries-end` (:259), `wal-init-crc`..`wal-u60-hi-lim`
     (:282-291), `wal-body-crc-slice` (:294), `frame-wal-rec` (:308), `dec-meta-body` (:316),
     `wal-header` (:351), `encode-wal-meta` / `-append` / `-truncate` (:354-373),
     `append-sync` (:398), `write-atomic` (:408), `truncate-wal-file` (:431),
     `ReplayAcc` (:447), `drop-after-dense` (:460), `drop-after` (:466),
     `apply-wal-meta` (:477), `u60-hi-byte-ok-p`..`torn-entries-ok-p` (:488-558),
     `torn-header-p` (:600), `torn-body-plausible-p` (:627),
     `frame-header-plausible-p` (:663), `wal-body-end` (:668), `probe-valid-frame` (:686),
     `plausible-torn-tail-check` (:703), `valid-frame-chain-p` (:715),
     `has-reconstructed-frame-after` (:727), `has-valid-frame-after-loop` (:748),
     `classify-tail-scan` (:780), `replay-mlog-batch` (:813), `replay-wal-loop` (:824),
     `collect-post-snap` (:931), `recover-dir-with-crc` (:973), `recover-wal-stage` (:1006),
     `handle-init-node` (:1074), `handle-save-snap` (:1102), `append-chained-frame` (:1134).
   - `lib/acr_raft.aln`: `raft-majority` (:175), `raft-log-up-to-date` (:179), `raft-term-at`
     (:186), `raft-log-entries` (:209), `st-append` (:221), `st-truncate-after` (:226),
     `step-down-if-higher` (:265), `raft-request-vote` (:313), `merge-contiguous` (:361),
     `replay-config` (:513), `recompute-config` (:521), `start-election` (:837),
     `send-append-reply` (:867), `config-after-append` (:875), `first-conflict` (:887),
     `persist-after-append` (:896), `reset-leader-contact` (:944), `node-handle-rpc`
     (:975, the Sec. 4.2.3 `RpcVoteReq` guard), `handle-config-write` (:1051),
     `node-progress` (:1332, self-removal step-down), `node-tick` (:1409), `node-loop` (:1456),
     `drain-stale` (:1790), `await-reply` (:1809).
   - `lib/acr_raft_wire.aln`: `pack-append` (:23), `packed-from` / `-to` / `-term` / `-ok` /
     `-match` / `-round` (:96-106), `min-election-ticks` (:115), `min-election-ticks-for`
     (:118), `election-stagger-for` (:120), `election-ticks-calc` (:139), `config-cmd-p`
     (:160), `apply-cfg-cmd` (:164), `count-replicated-voters` (:174),
     `count-votes-voters` (:189).
   - `lib/acr_ref.aln`: `acr-make-ref` (:11); `src/acr/xa_acr_runtime.aln`: `acr_next_ref`
     (:94, initial `1`), `rt_acr_make_ref` (:798, CAS loop saturating at `2^60 - 1`,
     `fix-word (shl next 3)`).
   - `bench/verify/acr/RaftSafety.lean` proves election safety, log matching, leader completeness
     and state-machine safety for a fixed cluster; this file adds the storage, membership and wire
     layers underneath it.

   What is proved:
   1. `Rwl2WalRecovery`: an executable byte-level model of the `RWL2` frame chain
      (`[u32 len][u32 crc][body]`, `crc = CRC32C("RWLF" ++ prev_crc ++ len ++ body)`, seeded with
      `"RWL2"`), of `replay-wal-loop` with its O(n) torn-tail scan, and of `recover-dir-with-crc`.
      For every body codec and checksum satisfying `Fmt.Lawful`: a written chain recovers exactly,
      with the writer's chain CRC (`recoverWal_chain`), and stays exact across restart plus append
      (`restart_append_continues`); a torn tail recovers exactly the committed prefix or fails
      closed, and unconditionally so for tails of at most 9 bytes (`torn_tail_prefix_or_fail_closed`,
      `torn_tail_short_exact`); a corrupted interior frame that keeps its CRC word, its length
      word, or an intact self-delimiting body (`has-reconstructed-frame-after`), or any 9+ B /
      constant-fill (`0x00..0xFF`, including `0x01`) / sector / page overwrite failing
      `torn-header-p` followed by at least two valid frames (seedless rescan in
      `has-valid-frame-after-loop`), makes recovery fail closed
      (`mid_wal_corruption_fail_closed`, `mid_wal_fill01_fail_closed`);
      a forged or mis-chained last frame is never applied (`forged_tail_never_applied`,
      `bad_crc_tail_never_applied`); every crash point of `handle-save-snap` after its first rename
      recovers exactly the new `(term, voted-for, voters, snapshot index, term, voters, KV,
      retained entries)`
      (`save_snap_crash_atomic`); the Wave 12C `first-conflict` records replay to exactly the new
      in-memory log (`persist_after_append_exact`) and, on a conflict, to the same log as
      truncating at `prev-index` and re-appending the whole range (`firstConflict_eq_naive`).
   2. `SingleServerMembership`: every majority of `C` and every majority of `voters-add C x` or
      `voters-rem C x` intersect (`single_step_quorum_intersect`); `handle-config-write` only makes
      single-server steps and blocks a second change while one is uncommitted
      (`configWrite_single_step`, `configWrite_blocks_second`); two simultaneous changes admit
      disjoint majorities, and the gate without its pending-config check reaches that split brain
      (`two_change_split_brain`, `noPending_gate_split_brain`); `config-after-append` equals
      `recompute-config` after every accepted AppendEntries (`config_after_append_correct`); a
      removed leader steps down once its removal commits, a removed node never campaigns, and a
      `RequestVote` arriving within the lease of leader contact (five ticks in memory, nine for a
      disk-backed replica) is dropped
      (`removed_leader_steps_down`, `removed_node_never_campaigns`, `disruptive_vote_ignored`).
   3. `PackedWireAndRef`: the packed reply is an exact bijection on its range with both words
      below `2^60` (`pack_roundtrip`), falls back to the full-width RPC exactly out of range
      (`pack_none_iff`), and the addressee always decodes the exact reply
      (`reply_delivered_exact`); without the guard, masked fields and the term alias
      (`unguarded_masked_fields_collide`, `unguarded_term_escapes_fixnum`). Every
      `rt_acr_make_ref` reference is unique, positive, at most `2^60 - 1` and larger than every
      earlier one under any interleaving of CAS loops (`refs_unique`, `refs_positive_bounded`,
      `ref_strictly_increasing`); `await-reply` accepts only its own reference
      (`await_only_matching`, `drain_stale_sound`).
   4. Kernel-reduced (`decide +kernel`) witnesses with the exact RWL2 record bodies and a real
      bitwise CRC32C (`wit_crc32c_check_value` checks the standard `0xE3069283`): chain, torn-tail,
      mid-WAL rejection, the silent-truncation mutation, forged tail, snapshot crash points,
      `first-conflict` parity, the stale-batch mutation, config replay parity, the lease trace,
      packed boundaries and a racing `rt_acr_make_ref` trace.

   Modeling boundaries (see `bench/verify/acr/README.md`):
   - The checksum is abstract in Sections 1 to 3: `Fmt.Lawful` asks only for `dec (enc r) = some r`,
     plausible real bodies and a 32-bit CRC. Corruption theorems assume the corruption is detected
     (`Detected`: the recomputed chained CRC differs or the body fails to decode), which is what
     CRC32C guarantees for bursts of at most 32 bits; collisions are outside the model.
   - Mid-file double-header overwrites with an intact body are rejected by
     `has-reconstructed-frame-after` (including consecutive trailing zeroed headers), and
     9+ B / `0x01`-fill / 512 B sector / 4 KiB page overwrites failing `torn-header-p`
     are rejected by the seedless rescan in `has-valid-frame-after-loop` whenever at least two
     valid chained frames follow (`mid_wal_corruption_fail_closed`,
     `mid_wal_fill01_fail_closed`, `wit_boundary_double_header_fails_closed`,
     `wit_fill01_midfile_fails_closed`). This also fails closed on a lost trailing-frame
     header whose payload happens to contain >= 2 valid chained frames. Torn-tail truncation
     applies only to writer-plausible partial trailing headers (`torn-header-p`), or damaged
     non-torn headers with < 2 valid chained frames after them.
   - Files are byte lists; `fd-write-append`, `fdatasync`, `rename` and `fsync-dir` are taken to
     make each `append-sync` frame and each `write-atomic` file all-or-nothing, except that a crash
     inside `append-sync` may leave any strict prefix of the frame (the torn tail). `snap.bin` and
     `meta.bin` are modeled decoded (absent, corrupt, or present); their own CRC trailers are not
     re-modeled.
   - The in-memory log is a function from indices to entries; `raft-term-at` reads the entry at
     `last-index` instead of the cached `last-term` (they agree in every state the replica builds).
     `config-after-append`'s pointer test `(eq log (raftnodestate-log old))` is a Boolean whose
     truth implies equal log, `last-index` and `snapshot-index`.
   - Node ids are naturals (`parse-node-id` maps malformed keys to `none`). Packed words are
     naturals; `fix61` models the 61-bit fixnum wrap only for the unguarded mutations.
   - `rt_acr_make_ref` steps are atomic (`load-acq`, `cas`, the saturation exit under sequential
     consistency); `await-reply` is the first match of a selective receive.
-/

/-! ## Shared voter-list helpers -/

namespace RaftWalMembershipSafety

/-- A Raft state-machine command; the `cfg-add` / `cfg-rem` node key is `none` when
`parse-node-id` returns `-1`. -/
inductive Cmd where
  | put (k v : Nat)
  | del (k : Nat)
  | cas (k e v : Nat)
  | noop
  | cfgAdd (node : Option Nat)
  | cfgRem (node : Option Nat)
  deriving DecidableEq, Repr

/-- `WalEntry` / `RaftLogEntry`: term, absolute index and command. -/
structure Entry where
  term : Nat
  index : Nat
  cmd : Cmd
  deriving DecidableEq, Repr

/-- Point update of a function. -/
def upd {β : Type} (f : Nat → β) (k : Nat) (v : β) : Nat → β :=
  fun j => if j = k then v else f j

theorem upd_same {β : Type} (f : Nat → β) (k : Nat) (v : β) : upd f k v k = v := by
  simp [upd]

theorem upd_other {β : Type} (f : Nat → β) (k j : Nat) (v : β) (h : j ≠ k) :
    upd f k v j = f j := by simp_all [upd]

/-- `voters-has`, `lib/acr_raft_store.aln:85`. -/
def vHas : List Nat -> Nat -> Bool
  | [], _ => false
  | v :: vs, nid => if v = nid then true else vHas vs nid

/-- `voters-add`, `lib/acr_raft_store.aln:101`: sorted insert without duplicates. -/
def vAdd : List Nat -> Nat -> List Nat
  | [], nid => [nid]
  | v :: vs, nid =>
    if v = nid then v :: vs else if nid < v then nid :: v :: vs else v :: vAdd vs nid

/-- `voters-rem`, `lib/acr_raft_store.aln:112`: remove the first occurrence. -/
def vRem : List Nat → Nat → List Nat
  | [], _ => []
  | v :: vs, nid => if v = nid then vs else v :: vRem vs nid

theorem vHas_iff (vs : List Nat) (nid : Nat) : vHas vs nid = true ↔ nid ∈ vs := by
  induction vs with
  | nil => simp [vHas]
  | cons v vs ih =>
    by_cases h : v = nid
    · subst h; simp [vHas]
    . simp [vHas, h, ih]; intro h'; exact absurd h'.symm h

theorem mem_vAdd (vs : List Nat) (x y : Nat) : y ∈ vAdd vs x ↔ y = x ∨ y ∈ vs := by
  induction vs with
  | nil => simp [vAdd]
  | cons v vs ih =>
    by_cases h1 : v = x
    · subst h1; simp [vAdd]
    · by_cases h2 : x < v
      · simp [vAdd, h1, h2]
      . simp [vAdd, h1, h2, ih]; constructor
        · intro hm; rcases hm with hm | hm | hm
          · exact Or.inr (Or.inl hm)
          · exact Or.inl hm
          · exact Or.inr (Or.inr hm)
        · intro hm; rcases hm with hm | hm | hm
          · exact Or.inr (Or.inl hm)
          · exact Or.inl hm
          · exact Or.inr (Or.inr hm)

theorem length_vAdd (vs : List Nat) (x : Nat) (hx : x ∉ vs) :
    (vAdd vs x).length = vs.length + 1 := by
  induction vs with
  | nil => simp [vAdd]
  | cons v vs ih =>
    have h1 : v ≠ x := fun h => hx (by simp [h])
    have hx' : x ∉ vs := fun h => hx (by simp [h])
    by_cases h2 : x < v
    · simp [vAdd, h1, h2]
    · simp [vAdd, h1, h2, ih hx']

theorem mem_vRem (vs : List Nat) (x y : Nat) (hnd : vs.Nodup) :
    y ∈ vRem vs x ↔ y ≠ x ∧ y ∈ vs := by
  induction vs with
  | nil => simp [vRem]
  | cons v vs ih =>
    have hv : v ∉ vs := (List.nodup_cons.mp hnd).1
    have hnd' : vs.Nodup := (List.nodup_cons.mp hnd).2; by_cases h1 : v = x
    . subst h1; simp [vRem]; constructor
      · intro hm; exact ⟨fun h => hv (h ▸ hm), Or.inr hm⟩
      · intro hm; exact hm.2.resolve_left hm.1
    . simp [vRem, h1, ih hnd']; constructor
      · intro hm; rcases hm with hm | hm
        · subst hm; exact ⟨h1, Or.inl rfl⟩
        · exact ⟨hm.1, Or.inr hm.2⟩
      · intro hm; rcases hm.2 with h | h
        · exact Or.inl h
        · exact Or.inr ⟨hm.1, h⟩

theorem length_vRem (vs : List Nat) (x : Nat) (hx : x ∈ vs) :
    (vRem vs x).length + 1 = vs.length := by
  induction vs with
  | nil => simp at hx
  | cons v vs ih =>
    by_cases h1 : v = x
    · simp [vRem, h1]
    · have hx' : x ∈ vs := by
        rcases List.mem_cons.mp hx with h | h <;> omega
      simp [vRem, h1, ih hx']

theorem nodup_vAdd (vs : List Nat) (x : Nat) (hnd : vs.Nodup) (hx : x ∉ vs) :
    (vAdd vs x).Nodup := by
  induction vs with
  | nil => simp [vAdd]
  | cons v vs ih =>
    have hv : v ∉ vs := (List.nodup_cons.mp hnd).1
    have hnd' : vs.Nodup := (List.nodup_cons.mp hnd).2; by_cases h1 : v = x
    · simp [vAdd, h1]; subst h1; exact ⟨hv, hnd'⟩
    · by_cases h2 : x < v
      . simp only [vAdd, h1, h2, reduceIte]; simp_all
      · simp only [vAdd, h1, h2, ↓reduceIte]
        refine List.nodup_cons.mpr ⟨?_, ih hnd' (fun h => hx (List.mem_cons_of_mem v h))⟩
        intro hm; rcases (mem_vAdd vs x v).mp hm with h | h
        · exact h1 h
        · exact hv h

end RaftWalMembershipSafety

/-! ## Section 1: `Rwl2WalRecovery` (`RWL2` WAL, snapshots and crash recovery, `lib/acr_raft_store.aln`) -/

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

abbrev Bytes := List Nat

/-- `sb-u32-be!`, `lib/acr_raft_store.aln:144`: four big-endian bytes. -/
def u32be (v : Nat) : Bytes := [v / 16777216 % 256, v / 65536 % 256, v / 256 % 256, v % 256]

/-- `byte`: one byte of the file image (`0` past the end; every read is bounds-checked first). -/
def rd (d : Bytes) (i : Nat) : Nat := d.getD i 0

/-- `dec-u32`, `lib/acr_raft_store.aln:194` (OR of disjoint shifted bytes is their sum). -/
def dec32 (d : Bytes) (o : Nat) : Nat :=
  rd d o * 16777216 + rd d (o + 1) * 65536 + rd d (o + 2) * 256 + rd d (o + 3)

/-- `sub`: the byte range `[a, b)`. -/
def slice (d : Bytes) (a b : Nat) : Bytes := (d.drop a).take (b - a)

/-- `"RWL2"`. -/
def magicRwl2 : Bytes := [82, 87, 76, 50]
/-- `"RWLF"`, the domain tag of `wal-body-crc-slice`. -/
def tagRwlf : Bytes := [82, 87, 76, 70]
/-- `wal-header`, `lib/acr_raft_store.aln:354`: `"RWL2"` plus version `2`. -/
def walHeader : Bytes := magicRwl2 ++ u32be 2
/-- `wal-init-crc`, `lib/acr_raft_store.aln:293`. -/
def walInitCrc : Nat := 1381452850
/-- `wal-max-rec`, `lib/acr_raft_store.aln:294`: 32 MiB record cap. -/
def maxRec : Nat := 33554432
/-- `wal-scan-budget-extra`, `lib/acr_raft_store.aln:295`: additive scan CRC budget. -/
def scanBudgetExtra : Nat := 33554432
/-- `wal-hdr-bytes`, `lib/acr_raft_store.aln:296`: 8-byte frame header `[len][crc]`. -/
def walHdrBytes : Nat := 8
/-- `wal-meta-min-len`, `lib/acr_raft_store.aln:297`: minimum WAL-META body bytes. -/
def walMetaMinLen : Nat := 22
/-- `wal-max-voters`, `lib/acr_raft_store.aln:298`: max voters per meta/snap record. -/
def walMaxVoters : Nat := 4096
/-- `wal-max-entries`, `lib/acr_raft_store.aln:299`: max entries per WAL-APPEND batch. -/
def walMaxEntries : Nat := 1048576
/-- `wal-min-entry-bytes`, `lib/acr_raft_store.aln:300`: minimum valid WalEntry bytes. -/
def walMinEntryBytes : Nat := 33
/-- `wal-trunc-len`, `lib/acr_raft_store.aln:301`: exact WAL-TRUNCATE body bytes. -/
def walTruncLen : Nat := 9
/-- `wal-u60-hi-lim`, `lib/acr_raft_store.aln:302`: high u32 bound (`2^28` => `< 2^60`). -/
def walU60HiLim : Nat := 268435456

theorem walInitCrc_is_magic : walInitCrc = dec32 magicRwl2 0 := by decide

/-- The three WAL record kinds: `WAL-META` (type 1), `WAL-APPEND` (type 2), `WAL-TRUNCATE` (type 3). -/
inductive Rec where
  | hard (term : Nat) (vf : Option Nat) (voters : List Nat)
  | app (es : List Entry)
  | trunc (keep : Nat)
  deriving DecidableEq, Repr

/-- Body codec and checksum: `enc` is `encode-wal-meta` / `-append` / `-truncate` body,
`dec` is the body check of `wal-body-end` / `apply-wal-meta` / `dec-wal-entry`, `plaus` is the
body-dependent part of `frame-header-plausible-p`, `crc` is `bytes-crc32c`, and `bodyEnd` is
`wal-body-end` (returning the exact end offset of a complete valid body starting at `b0`). -/
structure Fmt where
  enc : Rec -> Bytes
  dec : Bytes -> Option Rec
  plaus : Bytes -> Bool
  crc : Bytes -> Nat
  bodyEnd : Bytes -> Nat -> Nat -> Option Nat

/-- The laws every theorem assumes of the codec: decoding inverts encoding, a real record passes
the plausibility pre-filter, and the checksum is a 32-bit word. -/
structure Fmt.Lawful (F : Fmt) : Prop where
  dec_enc : ∀ r, F.dec (F.enc r) = some r
  plaus_enc : ∀ r, F.plaus (F.enc r) = true
  crc_lt : ∀ b, F.crc b < 4294967296

/-- A record body the writer can frame: non-empty and at most 32 MiB. -/
def Fmt.Small (F : Fmt) (r : Rec) : Prop := 1 ≤ (F.enc r).length ∧ (F.enc r).length ≤ maxRec

/-- `wal-body-crc-slice`, `lib/acr_raft_store.aln:305`: CRC32C of `"RWLF"++prev++len++body`. -/
def chainCrc (F : Fmt) (prev : Nat) (lenBytes body : Bytes) : Nat :=
  F.crc (tagRwlf ++ u32be prev ++ lenBytes ++ body)

/-- The chained CRC of one framed record. -/
def frameCrc (F : Fmt) (prev : Nat) (r : Rec) : Nat :=
  chainCrc F prev (u32be (F.enc r).length) (F.enc r)

/-- `frame-wal-rec`, `lib/acr_raft_store.aln:311`: `[u32 len][u32 chained-crc][body]`. -/
def frameBytes (F : Fmt) (prev : Nat) (r : Rec) : Bytes :=
  u32be (F.enc r).length ++ u32be (frameCrc F prev r) ++ F.enc r

/-- A chain of frames written by `append-chained-frame`, each chained from the previous CRC. -/
def chainBytes (F : Fmt) : Nat -> List Rec -> Bytes
  | _, [] => []
  | prev, r :: rs => frameBytes F prev r ++ chainBytes F (frameCrc F prev r) rs

/-- The chain CRC after a list of frames (the `crcs` entry of `StoreHandles`). -/
def chainEnd (F : Fmt) : Nat -> List Rec -> Nat
  | prev, [] => prev
  | prev, r :: rs => chainEnd F (frameCrc F prev r) rs

/-- `ReplayAcc`, `lib/acr_raft_store.aln:442`. -/
structure ReplayAcc where
  term : Nat
  vf : Option Nat
  voters : List Nat
  log : Nat -> Option Entry
  hi : Nat

/-- `drop-after-dense` / `drop-after`, `lib/acr_raft_store.aln:455-461`: delete `[lo, hi]`. -/
def dropRange (L : Nat -> Option Entry) (lo hi : Nat) : Nat -> Option Entry :=
  fun j => if lo <= j /\ j <= hi then none else L j

/-- Entry map update of `replay-mlog-batch` / `replay-wal-loop` (`:631-644`). -/
def putAll (L : Nat -> Option Entry) : List Entry -> Nat -> Option Entry
  | [] => L
  | e :: es => putAll (upd L e.index (some e)) es

/-- Max-index update of `replay-mlog-batch` / `replay-wal-loop` (`:631-644`). -/
def maxIdx (h : Nat) : List Entry -> Nat
  | [] => h
  | e :: es => maxIdx (max h e.index) es

/-- `apply-wal-meta` (`:472`) + `replay-wal-loop` (`:644`) record application. -/
def applyRec (acc : ReplayAcc) : Rec -> ReplayAcc
  | .hard t v vs => { acc with term := t, vf := v, voters := vs }
  | .app es => { acc with log := putAll acc.log es, hi := maxIdx acc.hi es }
  | .trunc k => { acc with log := dropRange acc.log (k + 1) acc.hi, hi := min k acc.hi }

/-- Scan status: `'found`, `'miss` (`'none` of the tail scans), `'budget-exhausted`. -/
inductive Scan where
  | found
  | miss
  | exhausted
  deriving DecidableEq, Repr

/-- `u60-hi-byte-ok-p`, `lib/acr_raft_store.aln:483`: true iff high byte fits `< 2^60`. -/
def u60HiByteOk (d : Bytes) (off : Nat) : Bool :=
  decide (rd d off * 16777216 < walU60HiLim)

/-- `all-zero-bytes-p`, `lib/acr_raft_store.aln:487`: true iff `k` bytes at `off` are `0`. -/
def allZeroBytes (d : Bytes) : Nat -> Nat -> Bool
  | _, 0 => true
  | off, k + 1 => decide (rd d off = 0) && allZeroBytes d (off + 1) k

/-- `partial-u32-lo`, `lib/acr_raft_store.aln:494`: min u32 matching `avail - off` bytes. -/
def partialU32Lo (d : Bytes) (off avail : Nat) : Nat :=
  let k := avail - off
  if k = 1 then rd d off * 16777216
  else if k = 2 then rd d off * 16777216 + rd d (off + 1) * 65536
  else rd d off * 16777216 + rd d (off + 1) * 65536 + rd d (off + 2) * 256

/-- `bytes-prefix-eq`, `lib/acr_raft_store.aln:503`. -/
def bytesPrefixEq (d : Bytes) (off : Nat) (lit : Bytes) : Nat -> Nat -> Bool
  | _, 0 => true
  | i, k + 1 => decide (rd d (off + i) = rd lit i) && bytesPrefixEq d off lit (i + 1) k

/-- `tag-prefix-ok-p`, `lib/acr_raft_store.aln:510`: canonical command tag prefix. -/
def tagPrefixOk (d : Bytes) (off tlen plen : Nat) : Bool :=
  if tlen = 3 then
    bytesPrefixEq d off [112, 117, 116] 0 plen ||
    bytesPrefixEq d off [100, 101, 108] 0 plen ||
    bytesPrefixEq d off [99, 97, 115] 0 plen
  else if tlen = 4 then
    bytesPrefixEq d off [110, 111, 111, 112] 0 plen
  else if tlen = 7 then
    bytesPrefixEq d off [99, 102, 103, 45, 97, 100, 100] 0 plen ||
    bytesPrefixEq d off [99, 102, 103, 45, 114, 101, 109] 0 plen
  else false

/-- `torn-voters-ok-p`, `lib/acr_raft_store.aln:523`: every available voter has `< 2^60` hi. -/
def tornVotersOk (d : Bytes) (avail : Nat) : Nat -> Nat -> Bool
  | 0, _ => true
  | fuel + 1, off =>
    if avail <= off then true
    else u60HiByteOk d off && tornVotersOk d avail fuel (off + 8)

/-- Outcome of `torn-skip-str`: continue at `p`, validly torn, or impossible (`bad`). -/
inductive TornSkip where
  | next (p : Nat)
  | torn
  | bad
  deriving DecidableEq, Repr

/-- `torn-skip-str`, `lib/acr_raft_store.aln:531`. -/
def tornSkipStr (d : Bytes) (pos avail maxEnd : Nat) (exactP : Bool) : TornSkip :=
  if maxEnd < pos + 4 then .bad
  else if avail < pos + 4 then
    let maxLen := maxEnd - (pos + 4)
    if exactP then
      let k := avail - pos
      if rd d pos = maxLen / 16777216 % 256 &&
         (k < 2 || rd d (pos + 1) = maxLen / 65536 % 256) &&
         (k < 3 || rd d (pos + 2) = maxLen / 256 % 256) then .torn
      else .bad
    else if maxLen < partialU32Lo d pos avail then .bad else .torn
  else
    let send := pos + 4 + dec32 d pos
    if (if exactP then decide (send != maxEnd) else decide (maxEnd < send)) then .bad
    else if avail <= send then .torn
    else .next send

/-- `torn-entries-ok-p`, `lib/acr_raft_store.aln:553`. -/
def tornEntriesOk (d : Bytes) (avail declEnd : Nat) : Nat -> Nat -> Bool
  | 0, pos => decide (pos = declEnd)
  | rem + 1, pos =>
    if avail <= pos then true
    else if u60HiByteOk d pos = false then false
    else if avail <= pos + 8 then true
    else if u60HiByteOk d (pos + 8) = false then false
    else if avail < pos + 16 then true
    else if dec32 d (pos + 8) = 0 && dec32 d (pos + 12) = 0 then false
    else if avail = pos + 16 then true
    else if rd d (pos + 16) != 0 then false
    else if avail = pos + 17 then true
    else
      let tlen := rd d (pos + 17)
      let restMin := rem * walMinEntryBytes
      let tEnd := pos + 18 + tlen
      if !(tlen = 3 || tlen = 4 || tlen = 7) then false
      else if declEnd < tEnd + 12 + restMin then false
      else if avail = pos + 18 then true
      else if avail < tEnd then tagPrefixOk d (pos + 18) tlen (avail - (pos + 18))
      else if tagPrefixOk d (pos + 18) tlen tlen = false then false
      else if avail = tEnd then true
      else match tornSkipStr d tEnd avail (declEnd - (8 + restMin)) false with
        | .bad => false
        | .torn => true
        | .next k1 =>
          match tornSkipStr d k1 avail (declEnd - (4 + restMin)) false with
          | .bad => false
          | .torn => true
          | .next v1 =>
            match tornSkipStr d v1 avail (declEnd - restMin) (decide (rem = 0)) with
            | .bad => false
            | .torn => true
            | .next v2 => tornEntriesOk d avail declEnd rem v2

/-- `torn-header-p`, `lib/acr_raft_store.aln:595`: O(1) writer-plausible WAL header check. -/
def tornHeader (d : Bytes) (off n : Nat) : Bool :=
  let b0 := off + walHdrBytes
  if n < b0 then false
  else
    let rlen := dec32 d off
    if rlen < 1 || maxRec < rlen then false
    else if n <= b0 then true
    else
      let ty := rd d b0
      if ty = 3 then decide (rlen = walTruncLen)
      else if ty = 1 then
        decide (walMetaMinLen <= rlen) &&
          decide (rlen <= walMetaMinLen + walMaxVoters * 8) &&
          decide ((rlen - walMetaMinLen) % 8 = 0) &&
          (decide (n <= b0 + 9) || decide (rd d (b0 + 9) <= 1)) &&
          (decide (n < b0 + walMetaMinLen) ||
           decide (rlen = walMetaMinLen + dec32 d (b0 + 18) * 8))
      else if ty = 2 then
        if b0 + 5 <= n then
          if dec32 d (b0 + 1) = 0 then decide (rlen = 5)
          else decide (5 + dec32 d (b0 + 1) * walMinEntryBytes <= rlen)
        else decide (rlen = 5) || decide (5 + walMinEntryBytes <= rlen)
      else false

/-- `torn-body-plausible-p`, `lib/acr_raft_store.aln:622`: O(n) header + partial-body check. -/
def tornBodyPlausible (d : Bytes) (off n : Nat) : Bool :=
  if tornHeader d off n = false then false
  else
    let b0 := off + walHdrBytes
    let rlen := dec32 d off
    let declEnd := b0 + rlen
    let avail := if n < declEnd then n else declEnd
    if avail <= b0 then true
    else
      let ty := rd d b0
      if ty = 3 then decide (avail <= b0 + 1) || u60HiByteOk d (b0 + 1)
      else if ty = 1 then
        let mm := walMetaMinLen
        let vcnt := (rlen - mm) / 8
        let vfEnd := if avail < b0 + 18 then avail else b0 + 18
        (decide (avail <= b0 + 1) || u60HiByteOk d (b0 + 1)) &&
          (decide (avail <= b0 + 10) ||
            if rd d (b0 + 9) = 1 then u60HiByteOk d (b0 + 10)
            else allZeroBytes d (b0 + 10) (vfEnd - (b0 + 10))) &&
          (decide (avail <= b0 + 18) || decide (rd d (b0 + 18) = 0)) &&
          (decide (avail <= b0 + 19) || decide (rd d (b0 + 19) = 0)) &&
          (decide (avail <= b0 + 20) || decide (rd d (b0 + 20) = vcnt / 256)) &&
          (decide (avail <= b0 + 21) || decide (rd d (b0 + 21) = vcnt % 256)) &&
          tornVotersOk d avail (avail - (b0 + mm) + 1) (b0 + mm)
      else if ty = 2 then
        if avail <= b0 + 1 then true
        else if avail < b0 + 5 then
          if rlen = 5 then allZeroBytes d (b0 + 1) (avail - (b0 + 1))
          else decide (5 + partialU32Lo d (b0 + 1) avail * walMinEntryBytes <= rlen)
        else tornEntriesOk d avail declEnd (dec32 d (b0 + 1)) (b0 + 5)
      else false

/-- Non-torn guard of `classify-tail-scan` (`lib/acr_raft_store.aln:768`):
true iff `d[off..n)` fails `torn-body-plausible-p` and triggers seedless rescan. -/
def nonTornHdr (d : Bytes) (off n : Nat) : Bool := !(tornBodyPlausible d off n)

/-- `plausible-torn-tail-check`, `lib/acr_raft_store.aln:693`: bounded O(n) check that
`d[pos..n)` is a genuine plausible torn tail (length `< 8` or plausible torn frame
extending past `n`). -/
def plausibleTornTailCheck (d : Bytes) (pos n budget : Nat) : Prod Scan Nat :=
  let rem := n - pos
  if rem < walHdrBytes then (.found, budget)
  else if pos + walHdrBytes + dec32 d pos <= n || tornHeader d pos n = false then
    (.miss, budget)
  else if budget < rem then (.exhausted, 0)
  else (if tornBodyPlausible d pos n then .found else .miss, budget - rem)

/-- Proposition characterizing exact EOF or a genuine plausible torn tail at `d[pos..n)`. -/
def PlausibleTornTail (d : Bytes) (pos n : Nat) : Prop :=
  pos = n \/ n - pos < walHdrBytes \/
    (n < pos + walHdrBytes + dec32 d pos /\ tornBodyPlausible d pos n = true)

/-- `frame-header-plausible-p`, `lib/acr_raft_store.aln:658`. -/
def plausible (F : Fmt) (d : Bytes) (pos n : Nat) : Bool :=
  decide (pos + 9 <= n) && decide (rd d pos <= 2) && decide (1 <= dec32 d pos) &&
    decide (dec32 d pos <= maxRec) && decide (pos + walHdrBytes + dec32 d pos <= n) &&
    F.plaus (slice d (pos + walHdrBytes) (pos + walHdrBytes + dec32 d pos))

/-- Result of probing one WAL frame at `pos` (`probe-valid-frame`, `lib/acr_raft_store.aln:686`). -/
inductive Probe where
  | found
  | miss
  | badBody
  | exhausted
  deriving DecidableEq, Repr

/-- `probe-valid-frame`, `lib/acr_raft_store.aln:686`: probe one chained-CRC frame at `pos`. -/
def probeFrame (F : Fmt) (d : Bytes) (n pos prev budget : Nat) : Prod Probe Nat :=
  if plausible F d pos n = false then (.miss, budget)
  else if budget < dec32 d pos then (.exhausted, 0)
  else if chainCrc F prev (slice d pos (pos + 4))
        (slice d (pos + 8) (pos + 8 + dec32 d pos)) = dec32 d (pos + 4) then
    if (F.dec (slice d (pos + 8) (pos + 8 + dec32 d pos))).isSome = true then
      (.found, budget - dec32 d pos)
    else (.badBody, budget - dec32 d pos)
  else (.miss, budget - dec32 d pos)

/-- `valid-frame-chain-p`, `lib/acr_raft_store.aln:715`, with fuel (exhausted fuel fails).
Accepts `>= 1` chained-CRC valid frames ending at exact EOF or a genuine plausible torn tail. -/
def chainScan (F : Fmt) (d : Bytes) (n : Nat) :
    Nat -> Nat -> Nat -> Nat -> Nat -> Prod Scan Nat
  | 0, _, _, _, _ => (.exhausted, 0)
  | fuel + 1, pos, prev, frames, budget =>
    if pos = n then (if 0 < frames then .found else .miss, budget)
    else
      match probeFrame F d n pos prev budget with
      | (.found, b1) =>
        chainScan F d n fuel (pos + 8 + dec32 d pos) (dec32 d (pos + 4)) (frames + 1) b1
      | (.exhausted, _) => (.exhausted, 0)
      | (.miss, b1) =>
        if 0 < frames then plausibleTornTailCheck d pos n b1
        else (.miss, b1)
      | (.badBody, b1) =>
        if 0 < frames then plausibleTornTailCheck d pos n b1
        else (.miss, b1)

/-- `has-reconstructed-frame-after`, `lib/acr_raft_store.aln:727`: reconstruct chained CRCs
across header-corrupted intact bodies from `pos` within `budget` (`frames` counts prior
reconstructed bodies; after `>= 2`, exact EOF or a genuine plausible torn tail fails closed;
CRC-authenticated malformed frames `.badBody` stop reconstruction). -/
def reconScan (F : Fmt) (d : Bytes) (n : Nat) : Nat -> Nat -> Nat -> Nat -> Nat -> Scan
  | 0, _, _, _, _ => .exhausted
  | fuel + 1, pos, prev, budget, frames =>
    match F.bodyEnd d (pos + walHdrBytes) n with
    | none =>
      if 2 <= frames then (plausibleTornTailCheck d pos n budget).1 else .miss
    | some b1 =>
      if b1 <= pos + walHdrBytes \/ n < b1 then
        if 2 <= frames then (plausibleTornTailCheck d pos n budget).1 else .miss
      else if b1 = n then (if 1 <= frames then .found else .miss)
      else
        let crc1 :=
          chainCrc F prev (u32be (b1 - (pos + walHdrBytes))) (slice d (pos + walHdrBytes) b1)
        match probeFrame F d n b1 crc1 budget with
        | (.found, _) => .found
        | (.exhausted, _) => .exhausted
        | (.badBody, _) => .miss
        | (.miss, rem) => reconScan F d n fuel b1 crc1 rem (frames + 1)

/-- `has-valid-frame-after-loop` (seeded), `lib/acr_raft_store.aln:730`. -/
def scanLoop (F : Fmt) (d : Bytes) (n : Nat) : Nat -> Nat -> Nat -> Nat -> Scan
  | 0, pos, _, _ => if n < pos + 9 then .miss else .exhausted
  | s + 1, pos, prev, cb =>
    if n < pos + 9 then .miss
    else if cb = 0 then .exhausted
    else if plausible F d pos n = false then scanLoop F d n s (pos + 1) prev cb
    else match chainScan F d n (n + 1) pos prev 0 cb with
      | (.found, _) => .found
      | (.exhausted, _) => .exhausted
      | (.miss, cb') => scanLoop F d n s (pos + 1) prev cb'

/-- Seeded call to `has-valid-frame-after-loop` (`n` steps, `n + 32 MiB` CRC budget). -/
def hasValidAfter (F : Fmt) (d : Bytes) (n pos prev : Nat) : Scan :=
  scanLoop F d n n pos prev (n + scanBudgetExtra)

/-- Pure combiner for one candidate probe in seedless mode (keeps proofs O(1)). -/
def seedlessCombine (pv : Prod Probe Nat) (ok : Bool) : Prod Scan Nat :=
  match pv with
  | (.exhausted, _) => (.exhausted, 0)
  | (.found, rem) => if ok = true then (.found, rem) else (.miss, rem)
  | (.miss, rem) => (.miss, rem)
  | (.badBody, rem) => (.miss, rem)

/-- One candidate probe in seedless mode of `has-valid-frame-after-loop` (`prev-crc < 0`). -/
def seedlessStep (F : Fmt) (d : Bytes) (n pos cb : Nat) : Prod Scan Nat :=
  seedlessCombine
    (probeFrame F d n (pos + walHdrBytes + dec32 d pos) (dec32 d (pos + 4)) cb)
    (F.dec (slice d (pos + walHdrBytes) (pos + walHdrBytes + dec32 d pos))).isSome

/-- Bounded forward loop parameterized by one candidate step (O(1) equation lemmas). -/
def scanWith (F : Fmt) (d : Bytes) (n : Nat) (step : Nat -> Nat -> Prod Scan Nat) :
    Nat -> Nat -> Nat -> Scan
  | 0, pos, _ => if n < pos + 9 then .miss else .exhausted
  | s + 1, pos, cb =>
    if n < pos + 9 then .miss
    else if cb = 0 then .exhausted
    else if plausible F d pos n = false then scanWith F d n step s (pos + 1) cb
    else match step pos cb with
      | (.found, _) => .found
      | (.exhausted, _) => .exhausted
      | (.miss, rem) => scanWith F d n step s (pos + 1) rem

/-- `has-valid-frame-after-loop` (seedless `prev-crc < 0`), `lib/acr_raft_store.aln:738`:
each plausible frame's own stored CRC seeds a `probe-valid-frame` check at its end offset. -/
def seedlessLoop (F : Fmt) (d : Bytes) (n steps pos cb : Nat) : Scan :=
  scanWith F d n (seedlessStep F d n) steps pos cb

/-- Replay errors (the `Err` strings of `replay-wal-loop` and `recover-wal-stage`). -/
inductive WalErr where
  | badLen (off : Nat)
  | badCrc (off : Nat)
  | badBody (off : Nat)
  | scanBudget
  | fuel
  | magic
  deriving DecidableEq, Repr

/-- `(Ok #(acc valid-end truncated-p last-crc))` or `(Err msg)`. -/
inductive Outcome where
  | ok (acc : ReplayAcc) (validEnd : Nat) (torn : Bool) (lastCrc : Nat)
  | err (e : WalErr)

/-- True for an `Err` outcome. -/
def Outcome.isErr : Outcome → Bool
  | .ok .. => false
  | .err _ => true

/-- Pure status combiner for `classify-tail-scan` (keeps all case proofs O(1)). -/
def classifyCombine (r s1 s2 : Scan) (nt : Bool) (acc : ReplayAcc)
    (off prev : Nat) (e : WalErr) : Outcome :=
  match r with
  | .found => .err e
  | .exhausted => .err .scanBudget
  | .miss =>
    match s1 with
    | .found => .err e
    | .exhausted => .err .scanBudget
    | .miss =>
      if nt then
        match s2 with
        | .found => .err e
        | .exhausted => .err .scanBudget
        | .miss => .ok acc off true prev
      else .ok acc off true prev

/-- `classify-tail-scan`, `lib/acr_raft_store.aln:780`. -/
def classify (F : Fmt) (d : Bytes) (n off rcrc prev : Nat) (acc : ReplayAcc)
    (e : WalErr) : Outcome :=
  classifyCombine
    (reconScan F d n (n + 1) off prev (n + scanBudgetExtra) 0)
    (hasValidAfter F d n (off + 1) rcrc)
    (seedlessLoop F d n n (off + walHdrBytes) (n + scanBudgetExtra))
    (nonTornHdr d off n) acc off prev e

/-- `replay-wal-loop`, `lib/acr_raft_store.aln:644`, with fuel. -/
def replay (F : Fmt) (d : Bytes) (n : Nat) : Nat -> Nat -> Nat -> ReplayAcc -> Outcome
  | 0, _, _, _ => .err .fuel
  | f + 1, off, prev, acc =>
    if off = n then .ok acc off false prev
    else if n < off + 8 then .ok acc off true prev
    else if dec32 d off = 0 \/ maxRec < dec32 d off \/ n < off + 8 + dec32 d off then
      classify F d n off (dec32 d (off + 4)) prev acc (.badLen off)
    else if Not (chainCrc F prev (slice d off (off + 4))
        (slice d (off + 8) (off + 8 + dec32 d off)) = dec32 d (off + 4)) then
      (if off + 8 + dec32 d off = n then
        classify F d n off (dec32 d (off + 4)) prev acc (.badCrc off)
      else .err (.badCrc off))
    else match F.dec (slice d (off + 8) (off + 8 + dec32 d off)) with
      | none =>
        if off + 8 + dec32 d off = n then
          classify F d n off (dec32 d (off + 4)) prev acc (.badBody off)
        else .err (.badBody off)
      | some r => replay F d n f (off + 8 + dec32 d off) (dec32 d (off + 4)) (applyRec acc r)

/-- `recover-wal-stage`, `lib/acr_raft_store.aln:825`, on the bytes of `wal.bin`. -/
def recoverWal (F : Fmt) (d : Bytes) (acc0 : ReplayAcc) : Outcome :=
  if d.length = 0 then .ok acc0 0 false walInitCrc
  else if d.length < 8 then .ok acc0 0 true walInitCrc
  else if slice d 0 4 ≠ magicRwl2 ∨ dec32 d 4 ≠ 2 then .err .magic
  else replay F d d.length (d.length + 1) 8 walInitCrc acc0

/-! ### Byte-level lemmas -/

theorem rd_append_left (a b : Bytes) (i : Nat) (h : i < a.length) : rd (a ++ b) i = rd a i := by grind [rd]

theorem rd_append_right (a b : Bytes) (i : Nat) : rd (a ++ b) (a.length + i) = rd b i := by
  simp only [rd, List.getD_eq_getElem?_getD, List.getElem?_append_right (Nat.le_add_right _ _),
    Nat.add_sub_cancel_left]

theorem dec32_append_right (a b : Bytes) (o : Nat) : dec32 (a ++ b) (a.length + o) = dec32 b o := by
  simp only [dec32, Nat.add_assoc, rd_append_right]

theorem dec32_u32be (v : Nat) (b : Bytes) (h : v < 4294967296) : dec32 (u32be v ++ b) 0 = v := by
  simp [dec32, rd, u32be] <;> omega

theorem slice_append_right (a b : Bytes) (i j : Nat) :
    slice (a ++ b) (a.length + i) (a.length + j) = slice b i j := by simp only [slice, Nat.add_sub_add_left] <;> simp

theorem slice_zero_append (a b : Bytes) : slice (a ++ b) 0 a.length = a := by
  simp [slice]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem u32be_length (v : Nat) : (u32be v).length = 4 := rfl

theorem frameBytes_length (F : Fmt) (prev : Nat) (r : Rec) :
    (frameBytes F prev r).length = 8 + (F.enc r).length := by simp [frameBytes, u32be] <;> omega

/-- Reading the header and body of a well-formed frame at offset `pre.length`. -/
theorem frame_fields (F : Fmt) (hF : F.Lawful) (r : Rec) (hs : F.Small r) (pre post : Bytes)
    (prev : Nat) :
    dec32 (pre ++ (frameBytes F prev r ++ post)) pre.length = (F.enc r).length ∧
    dec32 (pre ++ (frameBytes F prev r ++ post)) (pre.length + 4) = frameCrc F prev r ∧
    slice (pre ++ (frameBytes F prev r ++ post)) pre.length (pre.length + 4) =
      u32be (F.enc r).length ∧
    slice (pre ++ (frameBytes F prev r ++ post)) (pre.length + 8)
      (pre.length + 8 + (F.enc r).length) = F.enc r := by
  have hL : (F.enc r).length < 4294967296 := by
    have := hs.2; simp [maxRec] at this; omega
  have hc := hF.crc_lt (tagRwlf ++ u32be prev ++ u32be (F.enc r).length ++ F.enc r)
  refine ⟨?_, ?_, ?_, ?_⟩
  . have := dec32_append_right pre (frameBytes F prev r ++ post) 0; simp only [Nat.add_zero] at this
    rw [this]; simp only [frameBytes, List.append_assoc]; exact dec32_u32be _ _ hL
  . rw [dec32_append_right]; simp only [frameBytes, List.append_assoc]
    have := dec32_append_right (u32be (F.enc r).length)
      (u32be (frameCrc F prev r) ++ (F.enc r ++ post)) 0
    simp only [u32be_length, Nat.add_zero] at this; rw [this]; exact dec32_u32be _ _ hc
  . have := slice_append_right pre (frameBytes F prev r ++ post) 0 4; trivial
  · have := slice_append_right pre (frameBytes F prev r ++ post) 8 (8 + (F.enc r).length)
    simp [slice, frameBytes, u32be]

/-- One replay step over a well-formed, correctly chained frame applies its record. -/
theorem replay_frame (F : Fmt) (hF : F.Lawful) (r : Rec) (hs : F.Small r) (pre post : Bytes)
    (prev f : Nat) (acc : ReplayAcc) (d : Bytes) (hd : d = pre ++ (frameBytes F prev r ++ post)) :
    replay F d d.length (f + 1) pre.length prev acc =
      replay F d d.length f (pre.length + 8 + (F.enc r).length) (frameCrc F prev r)
        (applyRec acc r) := by
  obtain ⟨h1, h2, h3, h4⟩ := frame_fields F hF r hs pre post prev
  rw [← hd] at h1 h2 h3 h4
  have hlen : d.length = pre.length + 8 + (F.enc r).length + post.length := by
    rw [hd]; simp [frameBytes_length]; omega
  have hs1 := hs.1; have hs2 := hs.2; simp only [replay, h1, h2, h3, h4]
  have e1 : (pre.length = d.length) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have e2 : (d.length < pre.length + 8) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have e3 : ((F.enc r).length = 0 ∨ maxRec < (F.enc r).length ∨
      d.length < pre.length + 8 + (F.enc r).length) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have e4 : (chainCrc F prev (u32be (F.enc r).length) (F.enc r) ≠ frameCrc F prev r) = False := by
    apply propext; constructor
    · intro h; exact h rfl
    · intro h; exact h.elim
  simp only [e1, e2, e3, e4, ↓reduceIte, hF.dec_enc]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem chainBytes_length_ge (F : Fmt) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r) :
    ∀ prev, 9 * rs.length ≤ (chainBytes F prev rs).length := by
  induction rs with
  | nil => intro prev; simp [chainBytes]
  | cons r rs ih =>
    intro prev; have h1 := (hs r (List.mem_cons_self ..)).1
    have h2 := ih (fun x hx => hs x (List.mem_cons_of_mem r hx)) (frameCrc F prev r)
    simp only [chainBytes, List.length_append, frameBytes_length, List.length_cons] <;> omega

/-- Replaying a whole chain of well-formed frames applies every record in order and ends on the
writer's chain CRC. -/
theorem replay_chain (F : Fmt) (hF : F.Lawful) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r) :
    ∀ (pre post : Bytes) (prev f : Nat) (acc : ReplayAcc) (d : Bytes),
      d = pre ++ (chainBytes F prev rs ++ post) →
      replay F d d.length (f + rs.length) pre.length prev acc =
        replay F d d.length f (pre.length + (chainBytes F prev rs).length) (chainEnd F prev rs)
          (rs.foldl applyRec acc) := by
  induction rs with
  | nil => intro pre post prev f acc d _; simp [chainBytes, chainEnd]
  | cons r rs ih =>
    intro pre post prev f acc d hd; have hr := hs r (List.mem_cons_self ..)
    have hrest : ∀ x ∈ rs, F.Small x := fun x hx => hs x (List.mem_cons_of_mem r hx)
    have hd1 : d = pre ++ (frameBytes F prev r ++ (chainBytes F (frameCrc F prev r) rs ++ post)) := by
      rw [hd]; simp [chainBytes, List.append_assoc]
    have step := replay_frame F hF r hr pre (chainBytes F (frameCrc F prev r) rs ++ post) prev
      (f + rs.length) acc d hd1
    have hd2 : d = (pre ++ frameBytes F prev r) ++ (chainBytes F (frameCrc F prev r) rs ++ post) := by
      rw [hd1]; simp [List.append_assoc]
    have ih' := ih hrest (pre ++ frameBytes F prev r) post (frameCrc F prev r) f (applyRec acc r) d hd2
    have hl : (pre ++ frameBytes F prev r).length = pre.length + 8 + (F.enc r).length := by
      simp [frameBytes_length]; omega
    rw [hl] at ih'
    have e : f + (r :: rs).length = f + rs.length + 1 := by simp; omega
    rw [e, step, ih']
    simp only [chainBytes, chainEnd, List.foldl, List.length_append, frameBytes_length]; congr 1
    omega

theorem header_facts (X : Bytes) :
    slice (walHeader ++ X) 0 4 = magicRwl2 ∧ dec32 (walHeader ++ X) 4 = 2 ∧
      (walHeader ++ X).length = 8 + X.length := by simp [dec32, magicRwl2, rd, slice, u32be, walHeader] <;> omega

/-- **Durable round trip.** Recovering `wal.bin = header ++ chain` replays every record exactly,
reports no torn tail, and returns the writer's chain CRC (the `crcs` entry kept by the store). -/
theorem recoverWal_chain (F : Fmt) (hF : F.Lawful) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r)
    (acc0 : ReplayAcc) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs) acc0 =
      .ok (rs.foldl applyRec acc0) (8 + (chainBytes F walInitCrc rs).length) false
        (chainEnd F walInitCrc rs) := by
  obtain ⟨h1, h2, h3⟩ := header_facts (chainBytes F walInitCrc rs)
  have hge := chainBytes_length_ge F rs hs walInitCrc
  have hrc := replay_chain F hF rs hs walHeader [] walInitCrc
    ((walHeader ++ chainBytes F walInitCrc rs).length + 1 - rs.length) acc0
    (walHeader ++ chainBytes F walInitCrc rs) (by simp)
  have hwl : walHeader.length = 8 := rfl; rw [hwl] at hrc
  have e : (walHeader ++ chainBytes F walInitCrc rs).length + 1 - rs.length + rs.length =
      (walHeader ++ chainBytes F walInitCrc rs).length + 1 := by omega
  rw [e] at hrc; unfold recoverWal
  have c1 : ((walHeader ++ chainBytes F walInitCrc rs).length = 0) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have c2 : ((walHeader ++ chainBytes F walInitCrc rs).length < 8) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  simp only [c1, c2, h1, h2, ne_eq, not_true_eq_false, or_self, reduceIte]; rw [hrc]
  have e2 : (walHeader ++ chainBytes F walInitCrc rs).length + 1 - rs.length =
      ((walHeader ++ chainBytes F walInitCrc rs).length - rs.length) + 1 := by omega
  rw [e2]; simp only [replay]
  have c3 : (8 + (chainBytes F walInitCrc rs).length = (walHeader ++ chainBytes F walInitCrc rs).length)
      = True := by
    apply propext; constructor
    · intro _; trivial
    · intro _; omega
  simp only [c3, ↓reduceIte]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem chainBytes_append (F : Fmt) (rs rs2 : List Rec) :
    ∀ p, chainBytes F p (rs ++ rs2) = chainBytes F p rs ++ chainBytes F (chainEnd F p rs) rs2 := by
  induction rs with
  | nil => intro p; simp [chainBytes, chainEnd]
  | cons r rs ih => intro p; simp [chainBytes, chainEnd, ih, List.append_assoc]

theorem chainEnd_append (F : Fmt) (rs rs2 : List Rec) :
    ∀ p, chainEnd F p (rs ++ rs2) = chainEnd F (chainEnd F p rs) rs2 := by
  induction rs with
  | nil => intro p; simp [chainEnd]
  | cons r rs ih => intro p; simp [chainEnd, ih]

/-- **Crash and restart keep the chain.** `handle-init-node` stores the recovered chain CRC, so
frames appended after a restart extend the same chain and a second recovery replays both runs. -/
theorem restart_append_continues (F : Fmt) (hF : F.Lawful) (rs rs2 : List Rec)
    (hs : ∀ r ∈ rs, F.Small r) (hs2 : ∀ r ∈ rs2, F.Small r) (acc0 : ReplayAcc) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs ++
        chainBytes F (chainEnd F walInitCrc rs) rs2) acc0 =
      .ok ((rs ++ rs2).foldl applyRec acc0)
        (8 + (chainBytes F walInitCrc rs).length +
          (chainBytes F (chainEnd F walInitCrc rs) rs2).length) false
        (chainEnd F (chainEnd F walInitCrc rs) rs2) := by
  have hall : ∀ r ∈ rs ++ rs2, F.Small r := by
    intro r hr; rcases List.mem_append.mp hr with h | h <;> simp_all
  have := recoverWal_chain F hF (rs ++ rs2) hall acc0
  rw [chainBytes_append, chainEnd_append] at this; rw [List.append_assoc, this]
  simp [Nat.add_assoc]

theorem rd_frame_head (F : Fmt) (r : Rec) (pre post : Bytes) (prev : Nat) :
    rd (pre ++ (frameBytes F prev r ++ post)) pre.length = (F.enc r).length / 16777216 % 256 := by
  simp [frameBytes, rd, u32be]

/-- A genuine frame passes the `frame-header-plausible-p` pre-filter. -/
theorem plausible_frame (F : Fmt) (hF : F.Lawful) (r : Rec) (hs : F.Small r) (pre post : Bytes)
    (prev : Nat) (d : Bytes) (hd : d = pre ++ (frameBytes F prev r ++ post)) :
    plausible F d pre.length d.length = true := by
  obtain ⟨h1, -, -, h4⟩ := frame_fields F hF r hs pre post prev
  have h0 := rd_frame_head F r pre post prev; rw [<- hd] at h0 h1 h4
  have hlen : d.length = pre.length + 8 + (F.enc r).length + post.length := by
    rw [hd]; simp [frameBytes_length]; omega
  have hs1 := hs.1; have hs2 := hs.2; simp only [maxRec] at hs2
  simp only [plausible, walHdrBytes, h0, h1, h4, hF.plaus_enc, Bool.and_true, Bool.and_eq_true,
    decide_eq_true_eq, maxRec] <;> omega

/-- A genuine chain ending at exact EOF or a genuine plausible torn tail is never reported
`'miss` by `valid-frame-chain-p` (`chainScan`). -/
theorem chainScan_genuine_tail (F : Fmt) (hF : F.Lawful) (rs : List Rec)
    (hs : forall r, List.Mem r rs -> F.Small r) (T : Bytes) :
    forall (pre : Bytes) (prev frames budget fuel : Nat) (d : Bytes),
      d = pre ++ chainBytes F prev rs ++ T -> rs.length < fuel -> 0 < frames + rs.length ->
      PlausibleTornTail d (pre.length + (chainBytes F prev rs).length) d.length ->
      Not ((chainScan F d d.length fuel pre.length prev frames budget).1 = .miss) := by
  induction rs with
  | nil =>
    intro pre prev frames budget fuel d hd hf hfr htorn
    cases fuel with
    | zero => simp at hf
    | succ f =>
      simp only [chainBytes, List.length_nil, Nat.add_zero] at htorn hfr
      by_cases heof : pre.length = d.length
      . simp [chainScan, heof, hfr]
      . have hpl : plausible F d pre.length d.length = false := by
          rcases htorn with heq | hshort | hlong
          . exact absurd heq heof
          . have h1 : decide (pre.length + 9 <= d.length) = false := by
              simp [walHdrBytes] at hshort; simp; omega
            simp [plausible, h1]
          . have h1 : decide (pre.length + walHdrBytes + dec32 d pre.length <= d.length) = false := by
              have := hlong.1; simp; omega
            simp [plausible, h1]
        have hpf : probeFrame F d d.length pre.length prev budget = (.miss, budget) := by
          unfold probeFrame; simp [hpl]
        simp only [chainScan, heof, reduceIte, hpf, hfr]
        unfold plausibleTornTailCheck
        rcases htorn with heq | hshort | hlong
        . exact absurd heq heof
        . simp [hshort]
        . by_cases hsh : d.length - pre.length < walHdrBytes
          . simp [hsh]
          . have hth : tornHeader d pre.length d.length = true := by
              have htb := hlong.2
              unfold tornBodyPlausible at htb
              cases h : tornHeader d pre.length d.length
              . rw [h] at htb; simp at htb
              . rfl
            have hgt : Not (pre.length + walHdrBytes + dec32 d pre.length <= d.length) := by
              have := hlong.1; omega
            simp only [hsh, hgt, hth, reduceIte, Bool.true_eq_false]
            by_cases hbud : budget < d.length - pre.length
            . simp [hbud]
            . simp [hbud, hlong.2]
  | cons r rs ih =>
    intro pre prev frames budget fuel d hd hf hfr htorn
    have hr := hs r (List.mem_cons_self ..)
    have hrest : forall x, List.Mem x rs -> F.Small x := fun x hx =>
      hs x (List.mem_cons_of_mem r hx)
    have hd1 : d = pre ++ (frameBytes F prev r ++
        (chainBytes F (frameCrc F prev r) rs ++ T)) := by
      rw [hd]; simp [chainBytes, List.append_assoc]
    obtain ⟨h1, h2, h3, h4⟩ := frame_fields F hF r hr pre
      (chainBytes F (frameCrc F prev r) rs ++ T) prev
    rw [<- hd1] at h1 h2 h3 h4
    have hp := plausible_frame F hF r hr pre _ prev d hd1
    have hlen : d.length = pre.length + 8 + (F.enc r).length +
        (chainBytes F (frameCrc F prev r) rs).length + T.length := by
      rw [hd1]; simp [frameBytes_length]; omega
    have hs1 := hr.1
    cases fuel with
    | zero => simp at hf
    | succ f =>
      have hne : (pre.length = d.length) = False := by
        apply propext; constructor
        . intro h; omega
        . intro h; exact h.elim
      have hcc : chainCrc F prev (u32be (F.enc r).length) (F.enc r) = frameCrc F prev r := rfl
      have hpf : probeFrame F d d.length pre.length prev budget =
          if budget < (F.enc r).length then (.exhausted, 0)
          else (.found, budget - (F.enc r).length) := by
        unfold probeFrame
        simp only [hp, Bool.true_eq_false, reduceIte, h1, h2, h3, h4, hF.dec_enc,
          Option.isSome_some, hcc]
      simp only [chainScan, hne, reduceIte, hpf]
      by_cases hb : budget < (F.enc r).length
      . simp [hb]
      . simp only [hb, reduceIte, h1, h2]
        have hd2 : d = (pre ++ frameBytes F prev r) ++
            chainBytes F (frameCrc F prev r) rs ++ T := by
          rw [hd1]; simp [List.append_assoc]
        have hl : (pre ++ frameBytes F prev r).length = pre.length + 8 + (F.enc r).length := by
          simp [frameBytes_length]; omega
        have htorn2 : PlausibleTornTail d ((pre ++ frameBytes F prev r).length +
            (chainBytes F (frameCrc F prev r) rs).length) d.length := by
          have heq : (pre ++ frameBytes F prev r).length +
              (chainBytes F (frameCrc F prev r) rs).length =
              pre.length + (chainBytes F prev (r :: rs)).length := by
            simp [chainBytes, frameBytes_length]; omega
          rw [heq]; exact htorn
        have hrec := ih hrest (pre ++ frameBytes F prev r) (frameCrc F prev r) (frames + 1)
          (budget - (F.enc r).length) f d hd2 (by simp at hf; omega) (by omega) htorn2
        rw [hl] at hrec; exact hrec

/-- A genuine chain that runs to end of file is never reported `'miss` by `valid-frame-chain-p`. -/
theorem chainScan_genuine (F : Fmt) (hF : F.Lawful) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r) :
    ∀ (pre : Bytes) (prev frames budget fuel : Nat) (d : Bytes),
      d = pre ++ chainBytes F prev rs → rs.length < fuel → 0 < frames + rs.length →
      (chainScan F d d.length fuel pre.length prev frames budget).1 ≠ .miss := by
  intro pre prev frames budget fuel d hd hf hfr
  apply chainScan_genuine_tail F hF rs hs [] pre prev frames budget fuel d
    (by simp [hd]) hf hfr
  left; rw [hd]; simp

/-- A genuine chain from frame boundary `p` ending at exact EOF or a genuine plausible torn
tail, chained from `prev`. -/
def GenuineWithTornTailAt (F : Fmt) (d : Bytes) (p prev : Nat) : Prop :=
  exists (pre : Bytes) (rs : List Rec) (T : Bytes),
    pre.length = p /\ Not (rs = []) /\ (forall r, List.Mem r rs -> F.Small r) /\
      d = pre ++ chainBytes F prev rs ++ T /\
      PlausibleTornTail d (p + (chainBytes F prev rs).length) d.length

/-- A genuine chain from frame boundary `p` to end of file, chained from `prev`. -/
def GenuineAt (F : Fmt) (d : Bytes) (p prev : Nat) : Prop :=
  ∃ (pre : Bytes) (rs : List Rec), pre.length = p ∧ rs ≠ [] ∧ (∀ r ∈ rs, F.Small r) ∧
    d = pre ++ chainBytes F prev rs

/-- **H2: the torn-tail scan never misses a genuine suffix even when a genuine torn tail sits
at EOF.** -/
theorem scanLoop_not_miss_tail (F : Fmt) (hF : F.Lawful) (d : Bytes) (p prev : Nat)
    (hg : GenuineWithTornTailAt F d p prev) :
    forall steps pos cb, pos <= p -> p - pos < steps ->
      Not (scanLoop F d d.length steps pos prev cb = .miss) := by
  obtain ⟨pre, rs, T, hpre, hne, hs, hd, htorn⟩ := hg
  have hlen9 := chainBytes_length_ge F rs hs prev
  have hp9 : p + 9 <= d.length := by
    cases rs with
    | nil => exact absurd rfl hne
    | cons r rs =>
      have := chainBytes_length_ge F (r :: rs) hs prev; rw [hd]; simp at this; simp; omega
  have hdl : d.length = pre.length + (chainBytes F prev rs).length + T.length := by
    rw [hd]; simp [Nat.add_assoc]
  intro steps
  induction steps with
  | zero => intro pos cb _ h; omega
  | succ s ih =>
    intro pos cb hpos hst
    have c1 : (d.length < pos + 9) = False := by
      apply propext; constructor
      . intro h; omega
      . intro h; exact h.elim
    simp only [scanLoop, c1, reduceIte]; by_cases hcb : cb = 0
    . simp [hcb]
    . simp only [hcb, reduceIte]
      have hplaus_p : plausible F d p d.length = true := by
        cases rs with
        | nil => exact absurd rfl hne
        | cons r rs' =>
          have hd' : d = pre ++ (frameBytes F prev r ++
              (chainBytes F (frameCrc F prev r) rs' ++ T)) := by
            rw [hd]; simp [chainBytes, List.append_assoc]
          rw [<- hpre]
          exact plausible_frame F hF r (hs r (List.mem_cons_self ..)) pre _ prev d hd'
      by_cases hpl : plausible F d pos d.length = false
      . simp only [hpl, reduceIte]
        have hlt : Not (pos = p) := by
          intro h; rw [h] at hpl; rw [hplaus_p] at hpl; exact Bool.noConfusion hpl
        exact ih (pos + 1) cb (by omega) (by omega)
      . simp only [hpl]
        cases hcs : chainScan F d d.length (d.length + 1) pos prev 0 cb with
        | mk st cb' =>
          cases st with
          | found => simp
          | exhausted => simp
          | miss =>
            simp only; by_cases hpp : pos = p
            . exfalso
              have htorn' : PlausibleTornTail d
                  (pre.length + (chainBytes F prev rs).length) d.length := by
                rw [hpre]; exact htorn
              have g := chainScan_genuine_tail F hF rs hs T pre prev 0 cb (d.length + 1) d
                hd (by omega)
                (by cases rs with
                    | nil => exact absurd rfl hne
                    | cons _ _ => simp)
                htorn'
              rw [hpre, <- hpp, hcs] at g; exact g rfl
            . exact ih (pos + 1) cb' (by omega) (by omega)

/-- **The torn-tail scan never misses a genuine suffix.** If a genuine chained suffix starts at
some offset `p` in the scanned window, `has-valid-frame-after-loop` returns `'found` or fails closed
with `'budget-exhausted`; it never returns `'none`. -/
theorem scanLoop_not_miss (F : Fmt) (hF : F.Lawful) (d : Bytes) (p prev : Nat)
    (hg : GenuineAt F d p prev) :
    ∀ steps pos cb, pos ≤ p → p - pos < steps → scanLoop F d d.length steps pos prev cb ≠ .miss := by
  obtain ⟨pre, rs, hpre, hne, hs, hd⟩ := hg
  apply scanLoop_not_miss_tail F hF d p prev
  refine ⟨pre, rs, [], hpre, hne, hs, by simp [hd], Or.inl ?_⟩
  rw [hd, <- hpre]; simp

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem scanLoop_short (F : Fmt) (d : Bytes) (n steps pos prev cb : Nat) (h : n < pos + 9) :
    scanLoop F d n steps pos prev cb = .miss := by unfold scanLoop; split <;> simp_all

/-- `classify-tail-scan` either truncates back to the frame start with the prefix state, or fails
closed; it never yields any other state. -/
theorem classify_cases (F : Fmt) (d : Bytes) (n off rcrc prev : Nat) (acc : ReplayAcc)
    (e : WalErr) :
    classify F d n off rcrc prev acc e = .ok acc off true prev \/
      (classify F d n off rcrc prev acc e).isErr = true := by
  have hcomb : forall (r s1 s2 : Scan) (nt : Bool),
      classifyCombine r s1 s2 nt acc off prev e = .ok acc off true prev \/
        (classifyCombine r s1 s2 nt acc off prev e).isErr = true := by
    intro r s1 s2 nt
    cases r <;> cases s1 <;> cases nt <;> cases s2 <;> simp [classifyCombine, Outcome.isErr]
  exact hcomb _ _ _ _

/-- `classify-tail-scan` fails closed whenever a genuine chained suffix (ending at EOF or a
plausible torn tail) follows the bad frame. -/
theorem classify_err_of_genuine_tail (F : Fmt) (hF : F.Lawful) (d : Bytes)
    (off rcrc prev p : Nat) (acc : ReplayAcc) (e : WalErr)
    (hg : GenuineWithTornTailAt F d p rcrc) (hp : off + 1 <= p) :
    (classify F d d.length off rcrc prev acc e).isErr = true := by
  have hpl : p <= d.length := by
    obtain ⟨pre, rs, T, hpre, _, _, hd, _⟩ := hg
    rw [hd, <- hpre]; simp
  have hnm := scanLoop_not_miss_tail F hF d p rcrc hg d.length (off + 1)
    (d.length + scanBudgetExtra) hp (by omega)
  have hcomb : forall (r s1 s2 : Scan) (nt : Bool), Not (s1 = .miss) ->
      (classifyCombine r s1 s2 nt acc off prev e).isErr = true := by
    intro r s1 s2 nt hs1
    cases r <;> try rfl
    cases s1 <;> first | rfl | exact absurd rfl hs1
  exact hcomb _ _ _ _ hnm

/-- `classify-tail-scan` fails closed whenever a genuine chained suffix follows the bad frame. -/
theorem classify_err_of_genuine (F : Fmt) (hF : F.Lawful) (d : Bytes) (off rcrc prev p : Nat)
    (acc : ReplayAcc) (e : WalErr) (hg : GenuineAt F d p rcrc) (hp : off + 1 <= p) :
    (classify F d d.length off rcrc prev acc e).isErr = true := by
  obtain ⟨pre, rs, hpre, hne, hs, hd⟩ := hg
  apply classify_err_of_genuine_tail F hF d off rcrc prev p acc e _ hp
  refine ⟨pre, rs, [], hpre, hne, hs, by simp [hd], Or.inl ?_⟩
  rw [hd, <- hpre]; simp

/-- Every recovery of `header ++ chain ++ T` reaches offset `8 + |chain|` with the chain applied. -/
theorem recoverWal_reach (F : Fmt) (hF : F.Lawful) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r)
    (T : Bytes) (acc0 : ReplayAcc) :
    ∃ k, recoverWal F (walHeader ++ chainBytes F walInitCrc rs ++ T) acc0 =
      replay F (walHeader ++ chainBytes F walInitCrc rs ++ T)
        (walHeader ++ chainBytes F walInitCrc rs ++ T).length (k + 1)
        (8 + (chainBytes F walInitCrc rs).length) (chainEnd F walInitCrc rs)
        (rs.foldl applyRec acc0) := by
  have hd : walHeader ++ chainBytes F walInitCrc rs ++ T =
      walHeader ++ (chainBytes F walInitCrc rs ++ T) := by simp
  obtain ⟨h1, h2, h3⟩ := header_facts (chainBytes F walInitCrc rs ++ T)
  rw [<- hd] at h1 h2 h3; have hge := chainBytes_length_ge F rs hs walInitCrc
  have hl : (chainBytes F walInitCrc rs ++ T).length = (chainBytes F walInitCrc rs).length + T.length :=
    by simp
  refine ⟨(walHeader ++ chainBytes F walInitCrc rs ++ T).length - rs.length, ?_⟩
  have hrc := replay_chain F hF rs hs walHeader T walInitCrc
    ((walHeader ++ chainBytes F walInitCrc rs ++ T).length - rs.length + 1) acc0
    (walHeader ++ chainBytes F walInitCrc rs ++ T) hd
  have hwl : walHeader.length = 8 := rfl; rw [hwl] at hrc
  have e : (walHeader ++ chainBytes F walInitCrc rs ++ T).length - rs.length + 1 + rs.length =
      (walHeader ++ chainBytes F walInitCrc rs ++ T).length + 1 := by omega
  rw [e] at hrc; unfold recoverWal
  have c1 : ((walHeader ++ chainBytes F walInitCrc rs ++ T).length = 0) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have c2 : ((walHeader ++ chainBytes F walInitCrc rs ++ T).length < 8) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  simp only [c1, c2, h1, h2, ne_eq, not_true_eq_false, or_self, reduceIte]; exact hrc

/-- The replay step at the start of a torn frame: an incomplete header is a torn tail, otherwise
the intact length field points past EOF and the frame goes to `classify-tail-scan`. -/
theorem torn_step (F : Fmt) (rs : List Rec) (r : Rec) (hr : F.Small r) (t k : Nat)
    (ht0 : 0 < t) (ht : t < (frameBytes F (chainEnd F walInitCrc rs) r).length) (A : ReplayAcc) :
    replay F (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t)
      (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t).length (k + 1)
      (8 + (chainBytes F walInitCrc rs).length) (chainEnd F walInitCrc rs) A =
    (if t < 8 then .ok A (8 + (chainBytes F walInitCrc rs).length) true (chainEnd F walInitCrc rs)
     else classify F (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t)
      (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t).length
      (8 + (chainBytes F walInitCrc rs).length)
      (dec32 (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t)
        (8 + (chainBytes F walInitCrc rs).length + 4))
      (chainEnd F walInitCrc rs) A (.badLen (8 + (chainBytes F walInitCrc rs).length))) := by
  generalize hc : chainEnd F walInitCrc rs = c at *
  generalize hD : walHeader ++ chainBytes F walInitCrc rs ++ (frameBytes F c r).take t = d
  have hpre : (walHeader ++ chainBytes F walInitCrc rs).length =
      8 + (chainBytes F walInitCrc rs).length := by simp [walHeader, magicRwl2, u32be]; omega
  generalize hoff : 8 + (chainBytes F walInitCrc rs).length = off at *
  have hfl := frameBytes_length F c r
  have hdl : d.length = off + t := by
    rw [← hD]; simp only [List.length_append, List.length_take]
    rw [List.length_append] at hpre; omega
  simp only [replay]
  have c1 : (off = d.length) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  simp only [c1, reduceIte]; by_cases h8 : t < 8
  . simp_all
  · have h8' : ¬ d.length < off + 8 := by omega
    simp only [h8, h8', ↓reduceIte]
    have hL : dec32 d off = (F.enc r).length := by
      have hT : (frameBytes F c r).take t =
          u32be (F.enc r).length ++ (u32be (frameCrc F c r) ++ F.enc r).take (t - 4) := by
        have e : t = (u32be (F.enc r).length).length + (t - 4) := by simp [u32be]; omega
        rw [e]; simp only [frameBytes, List.append_assoc]
        rw [List.take_length_add_append]; simp [u32be]
      rw [← hD, ← hpre, hT]
      have := dec32_append_right (walHeader ++ chainBytes F walInitCrc rs)
        (u32be (F.enc r).length ++ (u32be (frameCrc F c r) ++ F.enc r).take (t - 4)) 0
      simp only [Nat.add_zero] at this; rw [this]; have hl := hr.2; simp only [maxRec] at hl
      exact dec32_u32be _ _ (by omega)
    have c2 : (dec32 d off = 0 ∨ maxRec < dec32 d off ∨ d.length < off + 8 + dec32 d off) = True := by
      apply propext; constructor
      · intro _; trivial
      · intro _; right; right; omega
    simp only [c2, ↓reduceIte]

/-- **Torn tail: exact prefix or fail closed.** A crash in the middle of `append-sync` leaves a
strict prefix of the next frame at EOF. Recovery either reports a torn tail at the frame start
with exactly the committed prefix state and chain CRC, or fails closed; it never applies the
partial record or invents any other state. -/
theorem torn_tail_prefix_or_fail_closed (F : Fmt) (hF : F.Lawful) (rs : List Rec)
    (hs : ∀ r ∈ rs, F.Small r) (r : Rec) (hr : F.Small r) (t : Nat) (ht0 : 0 < t)
    (ht : t < (frameBytes F (chainEnd F walInitCrc rs) r).length) (acc0 : ReplayAcc) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t) acc0 =
      .ok (rs.foldl applyRec acc0) (8 + (chainBytes F walInitCrc rs).length) true
        (chainEnd F walInitCrc rs) ∨
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t) acc0).isErr = true := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs hs
    ((frameBytes F (chainEnd F walInitCrc rs) r).take t) acc0
  rw [hk, torn_step F rs r hr t k ht0 ht]; by_cases h8 : t < 8
  · simp [h8]
  . simp only [h8, reduceIte]; exact classify_cases F _ _ _ _ _ _ _

/-- **Torn tail: unconditional exact recovery for short tails.** With at most 9 torn bytes (an
incomplete 8-byte header, or a header plus one body byte) recovery always truncates to exactly the
committed prefix. -/
theorem torn_tail_short_exact (F : Fmt) (hF : F.Lawful) (rs : List Rec)
    (hs : ∀ r ∈ rs, F.Small r) (r : Rec) (hr : F.Small r) (t : Nat) (ht0 : 0 < t) (ht9 : t ≤ 9)
    (ht : t < (frameBytes F (chainEnd F walInitCrc rs) r).length) (acc0 : ReplayAcc) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t) acc0 =
      .ok (rs.foldl applyRec acc0) (8 + (chainBytes F walInitCrc rs).length) true
        (chainEnd F walInitCrc rs) := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs hs
    ((frameBytes F (chainEnd F walInitCrc rs) r).take t) acc0
  rw [hk, torn_step F rs r hr t k ht0 ht]; by_cases h8 : t < 8
  · simp [h8]
  · simp only [h8, ↓reduceIte]
    have hpre : (walHeader ++ chainBytes F walInitCrc rs).length =
        8 + (chainBytes F walInitCrc rs).length := by simp [walHeader, magicRwl2, u32be]; omega
    have hdl : (walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t).length =
        8 + (chainBytes F walInitCrc rs).length + t := by
      simp only [List.length_append, List.length_take]
      rw [List.length_append] at hpre; omega
    generalize hd : walHeader ++ chainBytes F walInitCrc rs ++
        (frameBytes F (chainEnd F walInitCrc rs) r).take t = d at hdl |-
    generalize hoff : 8 + (chainBytes F walInitCrc rs).length = off at hdl |-
    have hrec : reconScan F d d.length (d.length + 1) off
        (chainEnd F walInitCrc rs) (d.length + scanBudgetExtra) 0 = .miss := by
      rw [reconScan.eq_2]
      cases F.bodyEnd d (off + walHdrBytes) d.length with
      | none => simp
      | some b1 =>
        dsimp only
        by_cases h1 : b1 <= off + walHdrBytes \/ d.length < b1
        . simp [h1]
        . have hb1 : b1 = d.length := by simp [walHdrBytes] at h1; omega
          simp [hb1]
    have hsl : forall (n steps pos cb : Nat), n < pos + 9 ->
        seedlessLoop F d n steps pos cb = .miss := by
      intro n steps pos cb hlt
      unfold seedlessLoop
      cases steps with
      | zero => rw [scanWith.eq_1]; simp only [hlt, reduceIte]
      | succ s => rw [scanWith.eq_2]; simp only [hlt, reduceIte]
    unfold classify hasValidAfter
    rw [hrec, scanLoop_short F d d.length d.length (off + 1) _ (d.length + scanBudgetExtra)
        (by omega),
      hsl d.length d.length (off + walHdrBytes) (d.length + scanBudgetExtra)
        (by simp [walHdrBytes]; omega)]
    have hcomb : forall (nt : Bool),
        classifyCombine .miss .miss .miss nt (rs.foldl applyRec acc0) off
          (chainEnd F walInitCrc rs) (.badLen off) =
        .ok (rs.foldl applyRec acc0) off true (chainEnd F walInitCrc rs) := by
      intro nt; cases nt <;> rfl
    exact hcomb _
end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem drop_len_add (a b : Bytes) (i : Nat) : (a ++ b).drop (a.length + i) = b.drop i := by simp

theorem rd_window (d : Bytes) (o i : Nat) (hi : i < 4) :
    rd d (o + i) = rd ((d.drop o).take 4) i := by
  simp only [rd, List.getD_eq_getElem?_getD, List.getElem?_take_of_lt hi, List.getElem?_drop]

theorem dec32_of_window (d : Bytes) (o v : Nat) (hw : (d.drop o).take 4 = u32be v)
    (hv : v < 4294967296) : dec32 d o = v := by
  have e : dec32 d o = dec32 ((d.drop o).take 4) 0 := by
    simp only [dec32]
    rw [← rd_window d o 0 (by omega), ← rd_window d o 1 (by omega), ← rd_window d o 2 (by omega),
      <- rd_window d o 3 (by omega)] <;> rfl
  rw [e, hw]; have := dec32_u32be v [] hv; simpa using this

/-- The CRC32C check or the body decoder catches a corrupted frame at `off`: whenever its length
field is in range and the frame fits in the file, the chained CRC differs or the body is invalid.
This is the checksum assumption (CRC32C detects every burst error of at most 32 bits). -/
def Detected (F : Fmt) (d : Bytes) (off prev : Nat) : Prop :=
  1 ≤ dec32 d off → dec32 d off ≤ maxRec → off + 8 + dec32 d off ≤ d.length →
    chainCrc F prev (slice d off (off + 4)) (slice d (off + 8) (off + 8 + dec32 d off)) ≠
      dec32 d (off + 4) ∨
    F.dec (slice d (off + 8) (off + 8 + dec32 d off)) = none

/-- **Mid-WAL corruption fails closed.** Replace one interior frame (any record `0 <= i < k`
followed by at least one genuine frame) by detected bytes `X` (`8 <= X.length`) in any of four
regimes: (1) intact CRC word (caught by seeded `has-valid-frame-after-loop`), (2) intact
consistent length word (rejected directly on `b1 < n`), (3) both header words destroyed with
intact self-delimiting body (`has-reconstructed-frame-after`), or (4) 9+ B / `0x01`-fill /
sector / page overwrite failing `torn-header-p` (`nonTornHdr = true`) followed by at least two
genuine frames (caught by seedless `has-valid-frame-after-loop`). -/
theorem mid_wal_corruption_fail_closed (F : Fmt) (hF : F.Lawful) (rs1 rs2 : List Rec)
    (hs1 : forall r, List.Mem r rs1 -> F.Small r)
    (hs2 : forall r, List.Mem r rs2 -> F.Small r) (hne : Not (rs2 = [])) (X : Bytes)
    (c : Nat) (acc0 : ReplayAcc) (hX : 8 <= X.length)
    (hfield : (X.drop 4).take 4 = u32be c \/
      (dec32 X 0 + 8 = X.length /\ 1 <= dec32 X 0 /\ dec32 X 0 <= maxRec) \/
      (exists r : Rec, F.Small r /\ X.length = 8 + (F.enc r).length /\
        slice X 8 X.length = F.enc r /\ c = frameCrc F (chainEnd F walInitCrc rs1) r /\
        F.bodyEnd (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2))
          (8 + (chainBytes F walInitCrc rs1).length + walHdrBytes)
          (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2)).length =
          some (8 + (chainBytes F walInitCrc rs1).length + X.length)) \/
      (nonTornHdr (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2))
        (8 + (chainBytes F walInitCrc rs1).length)
        (walHeader ++ chainBytes F walInitCrc rs1 ++
          (X ++ chainBytes F c rs2)).length = true /\
        2 <= rs2.length))
    (hc : c < 4294967296)
    (hdet : Detected F (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2))
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2))
      acc0).isErr = true := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs1 hs1 (X ++ chainBytes F c rs2) acc0
  rw [hk]
  generalize hD : walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2) = d at *
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by simp [walHeader, magicRwl2, u32be]; omega
  generalize hoff : 8 + (chainBytes F walInitCrc rs1).length = off at *
  have h9 := chainBytes_length_ge F rs2 hs2 c
  have hrs2 : 1 <= rs2.length := by
    cases rs2 with
    | nil => exact absurd rfl hne
    | cons _ _ => simp
  have hdl : d.length = off + X.length + (chainBytes F c rs2).length := by
    rw [<- hD]; simp only [List.length_append]; rw [List.length_append] at hpre; omega
  have hlen0 : dec32 d off = dec32 X 0 := by
    rw [<- hD, <- hpre]
    have := dec32_append_right (walHeader ++ chainBytes F walInitCrc rs1)
      (X ++ chainBytes F c rs2) 0
    simp only [Nat.add_zero] at this; rw [this]; simp only [dec32]
    rw [rd_append_left X (chainBytes F c rs2) 0 (by omega),
      rd_append_left X (chainBytes F c rs2) 1 (by omega),
      rd_append_left X (chainBytes F c rs2) 2 (by omega),
      rd_append_left X (chainBytes F c rs2) 3 (by omega)]
  have hcrcw : (X.drop 4).take 4 = u32be c -> dec32 d (off + 4) = c := by
    intro hw; apply dec32_of_window _ _ _ _ hc
    rw [<- hD, <- hpre, drop_len_add, List.drop_append_of_le_length (by omega),
      List.take_append_of_le_length (by simp; omega)]
    exact hw
  have hgen : GenuineAt F d (off + X.length) c :=
    Exists.intro (walHeader ++ chainBytes F walInitCrc rs1 ++ X)
      (Exists.intro rs2
        (And.intro (by simp only [List.length_append]; rw [List.length_append] at hpre; omega)
          (And.intro hne
            (And.intro hs2 (by rw [<- hD]; simp [List.append_assoc])))))
  have hprobe_gen : forall (pre : Bytes) (r : Rec) (post : Bytes) (pr cb : Nat),
      F.Small r -> d = pre ++ (frameBytes F pr r ++ post) ->
      (probeFrame F d d.length pre.length pr cb).1 = .found \/
      (probeFrame F d d.length pre.length pr cb).1 = .exhausted := by
    intro pre r post pr cb hr hdp
    have hff := frame_fields F hF r hr pre post pr
    have h1 := hff.1; have h2 := hff.2.1; have h3 := hff.2.2.1; have h4 := hff.2.2.2
    rw [<- hdp] at h1 h2 h3 h4
    have hp := plausible_frame F hF r hr pre post pr d hdp
    unfold probeFrame
    simp only [hp, Bool.true_eq_false, reduceIte, h1, h2, h3, h4,
      hF.dec_enc, Option.isSome_some]
    by_cases hcb : cb < (F.enc r).length
    . right; simp [hcb]
    . have hcc : chainCrc F pr (u32be (F.enc r).length) (F.enc r) = frameCrc F pr r := rfl
      left; simp only [hcb, reduceIte, hcc]
  have herr_recon : forall acc e,
      (exists r : Rec, F.Small r /\ X.length = 8 + (F.enc r).length /\
        slice X 8 X.length = F.enc r /\ c = frameCrc F (chainEnd F walInitCrc rs1) r /\
        F.bodyEnd d (off + walHdrBytes) d.length = some (off + X.length)) ->
      (classify F d d.length off (dec32 d (off + 4))
        (chainEnd F walInitCrc rs1) acc e).isErr = true := by
    intro acc e hex
    cases hex with
    | intro r hrest =>
      have hr := hrest.1; have hXl := hrest.2.1; have hXs := hrest.2.2.1
      have hcr := hrest.2.2.2.1; have hbe := hrest.2.2.2.2
      have hsl : slice d (off + walHdrBytes) (off + X.length) = F.enc r := by
        rw [<- hD, <- hpre, slice_append_right]
        have : slice (X ++ chainBytes F c rs2) walHdrBytes X.length = slice X 8 X.length := by
          simp only [slice, walHdrBytes]
          rw [List.drop_append_of_le_length (by omega),
            List.take_append_of_le_length (by simp)]
        rw [this, hXs]
      have hlen_sub : off + X.length - (off + walHdrBytes) = (F.enc r).length := by
        simp [walHdrBytes]; omega
      have hrc_eq : reconScan F d d.length (d.length + 1) off (chainEnd F walInitCrc rs1)
          (d.length + scanBudgetExtra) 0 = .found \/
          reconScan F d d.length (d.length + 1) off (chainEnd F walInitCrc rs1)
            (d.length + scanBudgetExtra) 0 = .exhausted := by
        rw [reconScan.eq_2, hbe]
        dsimp only
        have h1 : Not (off + X.length <= off + walHdrBytes \/ d.length < off + X.length) := by
          have := hr.1; simp [walHdrBytes]; omega
        have h2 : Not (off + X.length = d.length) := by omega
        simp only [h1, h2, reduceIte, hlen_sub, hsl]
        have hcc : chainCrc F (chainEnd F walInitCrc rs1)
            (u32be (F.enc r).length) (F.enc r) = c := by
          rw [hcr]; rfl
        rw [hcc]
        cases rs2 with
        | nil => exact absurd rfl hne
        | cons r2 rs2' =>
          have hr2 := hs2 r2 (List.mem_cons_self ..)
          have hpre2 : (walHeader ++ chainBytes F walInitCrc rs1 ++ X).length =
              off + X.length := by
            simp only [List.length_append]; rw [List.length_append] at hpre; omega
          have hd2 : d = (walHeader ++ chainBytes F walInitCrc rs1 ++ X) ++
              (frameBytes F c r2 ++ chainBytes F (frameCrc F c r2) rs2') := by
            rw [<- hD]; simp [chainBytes, List.append_assoc]
          have hpf := hprobe_gen (walHeader ++ chainBytes F walInitCrc rs1 ++ X) r2
            (chainBytes F (frameCrc F c r2) rs2') c (d.length + scanBudgetExtra) hr2 hd2
          rw [hpre2] at hpf
          have hmatchp : forall (pv : Prod Probe Nat) (k : Nat -> Scan),
              (pv.1 = Probe.found \/ pv.1 = Probe.exhausted) ->
              (match pv with
               | (Probe.found, _) => Scan.found
               | (Probe.exhausted, _) => Scan.exhausted
               | (Probe.badBody, _) => Scan.miss
               | (Probe.miss, rem) => k rem) = Scan.found \/
              (match pv with
               | (Probe.found, _) => Scan.found
               | (Probe.exhausted, _) => Scan.exhausted
               | (Probe.badBody, _) => Scan.miss
               | (Probe.miss, rem) => k rem) = Scan.exhausted := by
            intro pv k hst
            cases pv with
            | mk st rem =>
              rcases hst with hs | hs <;> (dsimp only at hs; rw [hs]; simp)
          exact hmatchp _ _ hpf
      unfold classify
      rcases hrc_eq with hrc | hrc <;> (rw [hrc]; rfl)
  have herr_seedless : forall acc e,
      (nonTornHdr d off d.length = true /\ 2 <= rs2.length) ->
      (classify F d d.length off (dec32 d (off + 4))
        (chainEnd F walInitCrc rs1) acc e).isErr = true := by
    intro acc e hpair
    have hnt := hpair.1; have hrs2ge2 := hpair.2
    cases rs2 with
    | nil => simp at hrs2ge2
    | cons ra rest =>
      cases rest with
      | nil => simp at hrs2ge2
      | cons rb rs2' =>
        have hra := hs2 ra (List.mem_cons_self ..)
        have hrb := hs2 rb (List.mem_cons_of_mem ra (List.mem_cons_self ..))
        let p := off + X.length
        have hpre_p : (walHeader ++ chainBytes F walInitCrc rs1 ++ X).length = p := by
          simp only [List.length_append, p]; rw [List.length_append] at hpre; omega
        have hda : d = (walHeader ++ chainBytes F walInitCrc rs1 ++ X) ++
            (frameBytes F c ra ++
              (frameBytes F (frameCrc F c ra) rb ++
                chainBytes F (frameCrc F (frameCrc F c ra) rb) rs2')) := by
          rw [<- hD]; simp [chainBytes, List.append_assoc]
        have hpl_p := plausible_frame F hF ra hra _ _ c d hda
        rw [hpre_p] at hpl_p
        have hffa := frame_fields F hF ra hra
          (walHeader ++ chainBytes F walInitCrc rs1 ++ X)
          (frameBytes F (frameCrc F c ra) rb ++
            chainBytes F (frameCrc F (frameCrc F c ra) rb) rs2') c
        have ha1 := hffa.1; have ha2 := hffa.2.1; have ha4 := hffa.2.2.2
        rw [<- hda, hpre_p] at ha1 ha2 ha4
        have hpre_b1 : (walHeader ++ chainBytes F walInitCrc rs1 ++ X ++
            frameBytes F c ra).length = p + 8 + (F.enc ra).length := by
          simp only [List.length_append, frameBytes_length, p]
          rw [List.length_append] at hpre; omega
        have hdb : d = (walHeader ++ chainBytes F walInitCrc rs1 ++ X ++ frameBytes F c ra) ++
            (frameBytes F (frameCrc F c ra) rb ++
              chainBytes F (frameCrc F (frameCrc F c ra) rb) rs2') := by
          rw [hda]; simp [List.append_assoc]
        have hp9 : p + 9 <= d.length := by
          have := hra.1; simp [p]; omega
        have hsl_nm : forall steps pos cb,
            pos <= p -> p - pos < steps ->
            Not (seedlessLoop F d d.length steps pos cb = .miss) := by
          intro steps
          induction steps with
          | zero => intro pos cb _ h; omega
          | succ s ih =>
            intro pos cb hpos hst
            have c1 : (d.length < pos + 9) = False := by
              apply propext; constructor
              . intro h; omega
              . intro h; exact h.elim
            unfold seedlessLoop at *
            rw [scanWith.eq_2]; simp only [c1, reduceIte]
            by_cases hcb : cb = 0
            . simp only [hcb, reduceIte]; intro h; exact Scan.noConfusion h
            . simp only [hcb, reduceIte]
              by_cases hpl : plausible F d pos d.length = false
              . simp only [hpl, reduceIte]
                have hne_p : Not (pos = p) := by
                  intro heq; rw [heq, hpl_p] at hpl; exact Bool.noConfusion hpl
                exact ih (pos + 1) cb (by omega) (by omega)
              . simp only [hpl, Bool.true_eq_false, reduceIte]
                by_cases hpp : pos = p
                . rw [hpp]
                  have hss : (seedlessStep F d d.length p cb).1 = Scan.found \/
                      (seedlessStep F d d.length p cb).1 = Scan.exhausted := by
                    have hok :
                        (F.dec (slice d (p + walHdrBytes)
                          (p + walHdrBytes + dec32 d p))).isSome = true := by
                      change (F.dec (slice d (p + 8) (p + 8 + dec32 d p))).isSome = true
                      rw [ha1, ha4, hF.dec_enc]; rfl
                    have hpf' : (probeFrame F d d.length (p + walHdrBytes + dec32 d p)
                        (dec32 d (p + 4)) cb).1 = Probe.found \/
                        (probeFrame F d d.length (p + walHdrBytes + dec32 d p)
                          (dec32 d (p + 4)) cb).1 = Probe.exhausted := by
                      change (probeFrame F d d.length (p + 8 + dec32 d p)
                        (dec32 d (p + 4)) cb).1 = Probe.found \/
                        (probeFrame F d d.length (p + 8 + dec32 d p)
                          (dec32 d (p + 4)) cb).1 = Probe.exhausted
                      rw [ha1, ha2, <- hpre_b1]
                      exact hprobe_gen
                        (walHeader ++ chainBytes F walInitCrc rs1 ++ X ++ frameBytes F c ra)
                        rb (chainBytes F (frameCrc F (frameCrc F c ra) rb) rs2')
                        (frameCrc F c ra) cb hrb hdb
                    have hstep : forall (pv : Prod Probe Nat) (ok : Bool),
                        ok = true ->
                        (pv.1 = Probe.found \/ pv.1 = Probe.exhausted) ->
                        (seedlessCombine pv ok).1 = Scan.found \/
                        (seedlessCombine pv ok).1 = Scan.exhausted := by
                      intro pv ok hok' hst
                      cases pv with
                      | mk st rem =>
                        subst hok'
                        cases st with
                        | found => left; rfl
                        | exhausted => right; rfl
                        | miss => rcases hst with h | h <;> exact Probe.noConfusion h
                        | badBody => rcases hst with h | h <;> exact Probe.noConfusion h
                    exact hstep _ _ hok hpf'
                  have hmatch : forall (ss : Prod Scan Nat) (k : Nat -> Scan),
                      (ss.1 = Scan.found \/ ss.1 = Scan.exhausted) ->
                      Not ((match ss with
                            | (Scan.found, _) => Scan.found
                            | (Scan.exhausted, _) => Scan.exhausted
                            | (Scan.miss, rem) => k rem) = Scan.miss) := by
                    intro ss k hst
                    cases ss with
                    | mk st rem =>
                      rcases hst with hs | hs <;>
                        (dsimp only at hs; rw [hs]; intro h; exact Scan.noConfusion h)
                  exact hmatch _ _ hss
                . have hmatch2 : forall (ss : Prod Scan Nat) (k : Nat -> Scan),
                      (forall rem, Not (k rem = Scan.miss)) ->
                      Not ((match ss with
                            | (Scan.found, _) => Scan.found
                            | (Scan.exhausted, _) => Scan.exhausted
                            | (Scan.miss, rem) => k rem) = Scan.miss) := by
                    intro ss k hk
                    cases ss with
                    | mk st rem =>
                      cases st with
                      | found => intro h; exact Scan.noConfusion h
                      | exhausted => intro h; exact Scan.noConfusion h
                      | miss => exact hk rem
                  exact hmatch2 _ _ (fun rem => ih (pos + 1) rem (by omega) (by omega))
        have hnm := hsl_nm d.length (off + walHdrBytes) (d.length + scanBudgetExtra)
          (by show off + walHdrBytes <= off + X.length; simp [walHdrBytes]; omega)
          (by show off + X.length - (off + walHdrBytes) < d.length; simp [walHdrBytes]; omega)
        have hcl : forall (r s1 s2 : Scan), Not (s2 = .miss) ->
            (classifyCombine r s1 s2 true acc off
              (chainEnd F walInitCrc rs1) e).isErr = true := by
          intro r s1 s2 hs2
          cases r <;> try rfl
          cases s1 <;> try rfl
          cases s2 <;> first | rfl | exact absurd rfl hs2
        unfold classify; rw [hnt]
        exact hcl _ _ _ hnm
  have herr_crc : forall prev acc e, (X.drop 4).take 4 = u32be c ->
      (classify F d d.length off (dec32 d (off + 4)) prev acc e).isErr = true := by
    intro prev acc e hw
    rw [hcrcw hw]
    exact classify_err_of_genuine F hF d off c prev (off + X.length) acc e hgen (by omega)
  have herr_any : forall acc e,
      Not (dec32 X 0 + 8 = X.length /\ 1 <= dec32 X 0 /\ dec32 X 0 <= maxRec) ->
      (classify F d d.length off (dec32 d (off + 4))
        (chainEnd F walInitCrc rs1) acc e).isErr = true := by
    intro acc e hnotlen
    rcases hfield with hw | hlen_ok | hrec_ok | hseed_ok
    . exact herr_crc _ _ _ hw
    . exact absurd hlen_ok hnotlen
    . exact herr_recon acc e hrec_ok
    . exact herr_seedless acc e hseed_ok
  simp only [replay]
  have c1 : (off = d.length) = False := by
    apply propext; constructor
    . intro h; omega
    . intro h; exact h.elim
  have c2 : (d.length < off + 8) = False := by
    apply propext; constructor
    . intro h; omega
    . intro h; exact h.elim
  simp only [c1, c2, reduceIte]; split
  . rename_i hbad
    exact herr_any _ _ (by
      intro h; have hl1 := h.1; have hl2 := h.2.1; have hl3 := h.2.2
      rw [hlen0] at hbad; omega)
  . rename_i hgood; rw [hlen0] at hgood; split
    . split
      . rename_i _ hend
        exact herr_any _ _ (by
          intro h; have hl1 := h.1; have hl2 := h.2.1; have hl3 := h.2.2
          rw [hlen0] at hend; omega)
      . simp [Outcome.isErr]
    . rename_i hcrc; split
      . split
        . rename_i _ _ hend
          exact herr_any _ _ (by
            intro h; have hl1 := h.1; have hl2 := h.2.1; have hl3 := h.2.2
            rw [hlen0] at hend; omega)
        . simp [Outcome.isErr]
      . rename_i r hdec; exfalso
        have := hdet (by rw [hlen0]; omega) (by rw [hlen0]; omega) (by rw [hlen0]; omega)
        rcases this with h | h
        . exact h (Classical.byContradiction hcrc)
        . rw [h] at hdec; cases hdec

theorem rd_replicate (k b i : Nat) (hi : i < k) : rd (List.replicate k b) i = b := by
  simp [rd, List.getD_eq_getElem?_getD, hi]

/-- Any `k >= 9`-byte constant-byte overwrite `b < 256` (`0x00..0xFF`, including `0x01`)
fails `torn-header-p` (`nonTornHdr = true`): `b = 0` has `rlen = 0`, `b = 1` has `typ = 1`
with `rlen = 16843009 > 32790`, and `b >= 2` has `rlen >= 33686018 > 33554432`. -/
theorem nonTornHdr_const_fill (pre post : Bytes) (k b : Nat) (hk : 9 <= k) (hb : b < 256) :
    nonTornHdr (pre ++ (List.replicate k b ++ post)) pre.length
      (pre ++ (List.replicate k b ++ post)).length = true := by
  have hdl : (pre ++ (List.replicate k b ++ post)).length =
      pre.length + k + post.length := by simp; omega
  have hdec : dec32 (pre ++ (List.replicate k b ++ post)) pre.length = b * 16843009 := by
    have h1 := dec32_append_right pre (List.replicate k b ++ post) 0
    simp only [Nat.add_zero] at h1; rw [h1]; simp only [dec32]
    rw [rd_append_left (List.replicate k b) post 0 (by simp; omega),
      rd_append_left (List.replicate k b) post 1 (by simp; omega),
      rd_append_left (List.replicate k b) post 2 (by simp; omega),
      rd_append_left (List.replicate k b) post 3 (by simp; omega),
      rd_replicate k b 0 (by omega), rd_replicate k b 1 (by omega),
      rd_replicate k b 2 (by omega), rd_replicate k b 3 (by omega)]
    omega
  have hty : rd (pre ++ (List.replicate k b ++ post)) (pre.length + walHdrBytes) = b := by
    rw [rd_append_right, rd_append_left (List.replicate k b) post walHdrBytes
      (by simp [walHdrBytes]; omega),
      rd_replicate k b walHdrBytes (by simp [walHdrBytes]; omega)]
  have hlt1 : Not ((pre ++ (List.replicate k b ++ post)).length <
      pre.length + walHdrBytes) := by simp [walHdrBytes]; omega
  have hlt2 : Not ((pre ++ (List.replicate k b ++ post)).length <=
      pre.length + walHdrBytes) := by simp [walHdrBytes]; omega
  unfold nonTornHdr tornBodyPlausible tornHeader
  simp only [hlt1, hlt2, reduceIte, hdec, hty]
  by_cases hb0 : b = 0
  . subst hb0; simp [maxRec]
  . by_cases hb1 : b = 1
    . subst hb1; simp [maxRec, walMetaMinLen, walMaxVoters]
    . have : maxRec < b * 16843009 := by simp [maxRec]; omega
      simp [this]

/-- **H1 (`typ=2` partial body with unencodable `term >= 2^60` fails `torn-body-plausible-p`).**
Any partial `WAL-APPEND` body whose already-present `term` high byte satisfies
`b >= 16` (`>= 2^60`) has `nonTornHdr = true`, triggering the seedless rescan. -/
theorem nonTornHdr_t2_bad_term (pre X post : Bytes)
    (hX : 14 <= X.length) (hty : rd X 8 = 2) (hcnt : 1 <= dec32 X 9)
    (htm : walU60HiLim <= rd X 13 * 16777216) :
    nonTornHdr (pre ++ (X ++ post)) pre.length (pre ++ (X ++ post)).length = true := by
  generalize hD : pre ++ (X ++ post) = d
  have hdl : d.length = pre.length + X.length + post.length := by rw [<- hD]; simp; omega
  have hrlen : dec32 d pre.length = dec32 X 0 := by
    rw [<- hD]
    have h1 := dec32_append_right pre (X ++ post) 0
    simp only [Nat.add_zero] at h1; rw [h1]; simp only [dec32]
    rw [rd_append_left X post 0 (by omega), rd_append_left X post 1 (by omega),
      rd_append_left X post 2 (by omega), rd_append_left X post 3 (by omega)]
  have hty_d : rd d (pre.length + walHdrBytes) = 2 := by
    rw [<- hD, rd_append_right, rd_append_left X post walHdrBytes (by simp [walHdrBytes]; omega)]
    exact hty
  have hcnt_d : dec32 d (pre.length + walHdrBytes + 1) = dec32 X 9 := by
    rw [<- hD, Nat.add_assoc, dec32_append_right]; simp only [dec32, walHdrBytes]
    rw [rd_append_left X post 9 (by omega), rd_append_left X post 10 (by omega),
      rd_append_left X post 11 (by omega), rd_append_left X post 12 (by omega)]
  have htm_d : rd d (pre.length + walHdrBytes + 5) = rd X 13 := by
    rw [<- hD, Nat.add_assoc, rd_append_right,
      rd_append_left X post (walHdrBytes + 5) (by simp [walHdrBytes]; omega)]
    rfl
  have h23 : Not ((2 : Nat) = 3) := by decide
  have h21 : Not ((2 : Nat) = 1) := by decide
  unfold nonTornHdr tornBodyPlausible
  cases hth : tornHeader d pre.length d.length with
  | false => rfl
  | true =>
    have hrlen_ge : 5 + dec32 X 9 * walMinEntryBytes <= dec32 d pre.length := by
      unfold tornHeader at hth
      have h1 : Not (d.length < pre.length + walHdrBytes) := by simp [walHdrBytes]; omega
      have h2 : Not (d.length <= pre.length + walHdrBytes) := by simp [walHdrBytes]; omega
      have h3 : pre.length + walHdrBytes + 5 <= d.length := by simp [walHdrBytes]; omega
      have hc0 : Not (dec32 X 9 = 0) := by omega
      simp only [h1, h2, hty_d, h23, h21, h3, hcnt_d, hc0, reduceIte] at hth
      cases hbad : (decide (dec32 d pre.length < 1) || decide (maxRec < dec32 d pre.length))
      . rw [hbad] at hth; simp only [Bool.false_eq_true, reduceIte, decide_eq_true_eq] at hth
        exact hth
      . rw [hbad] at hth; simp at hth
    have havail : pre.length + walHdrBytes + 6 <=
        (if d.length < pre.length + walHdrBytes + dec32 d pre.length
         then d.length else pre.length + walHdrBytes + dec32 d pre.length) := by
      split <;> simp [walHdrBytes, walMinEntryBytes] at * <;> omega
    dsimp only
    generalize (if d.length < pre.length + walHdrBytes + dec32 d pre.length
         then d.length else pre.length + walHdrBytes + dec32 d pre.length) = avail at havail |-
    have hgt0 : Not (avail <= pre.length + walHdrBytes) := by omega
    have hgt1 : Not (avail <= pre.length + walHdrBytes + 1) := by omega
    have hge5 : Not (avail < pre.length + walHdrBytes + 5) := by omega
    simp only [Bool.true_eq_false, reduceIte, hgt0, hgt1, hge5, hty_d, h23, h21, hcnt_d]
    have hcnt_succ : exists m, dec32 X 9 = m + 1 := ⟨dec32 X 9 - 1, by omega⟩
    obtain ⟨m, hm⟩ := hcnt_succ
    rw [hm, tornEntriesOk.eq_2]
    have hnotle : Not (avail <= pre.length + walHdrBytes + 5) := by omega
    have hu60 : u60HiByteOk d (pre.length + walHdrBytes + 5) = false := by
      unfold u60HiByteOk; rw [htm_d]; simp only [decide_eq_false_iff_not]; omega
    simp only [hnotle, hu60, reduceIte]; rfl

/-- **H1 fail-closed theorem:** replacing an interior frame by a `typ=2, cnt>=1` partial body
with unencodable `term >= 2^60` followed by `>= 2` valid frames always makes `recoverWal`
return `Err`. -/
theorem mid_wal_h1_bad_term_fail_closed (F : Fmt) (hF : F.Lawful) (rs1 rs2 : List Rec)
    (hs1 : forall r, List.Mem r rs1 -> F.Small r)
    (hs2 : forall r, List.Mem r rs2 -> F.Small r)
    (h2 : 2 <= rs2.length) (X : Bytes) (c : Nat) (hX : 14 <= X.length)
    (hty : rd X 8 = 2) (hcnt : 1 <= dec32 X 9) (htm : walU60HiLim <= rd X 13 * 16777216)
    (hc : c < 4294967296) (acc0 : ReplayAcc)
    (hdet : Detected F (walHeader ++ chainBytes F walInitCrc rs1 ++
      (X ++ chainBytes F c rs2))
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++
      (X ++ chainBytes F c rs2)) acc0).isErr = true := by
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by
    simp [walHeader, magicRwl2, u32be]; omega
  apply mid_wal_corruption_fail_closed F hF rs1 rs2 hs1 hs2
    (by cases rs2 with | nil => simp at h2 | cons _ _ => simp)
    X c acc0 (by omega)
    (Or.inr (Or.inr (Or.inr (And.intro ?_ h2)))) hc hdet
  rw [<- hpre]
  exact nonTornHdr_t2_bad_term (walHeader ++ chainBytes F walInitCrc rs1)
    X (chainBytes F c rs2) hX hty hcnt htm

/-- **H2 fail-closed theorem (mid-WAL corruption + genuine EOF tear):** a damaged interior
frame with preserved CRC word `c`, followed by at least one intact successor frame `rs2 != []`
AND a genuine EOF torn tail `T` (`T = []`, `T.length < 8`, or a plausible torn frame extending
past EOF), always makes `recoverWal` return `Err` instead of silently truncating. -/
theorem mid_wal_corruption_with_torn_tail_fail_closed (F : Fmt) (hF : F.Lawful)
    (rs1 rs2 : List Rec) (hs1 : forall r, List.Mem r rs1 -> F.Small r)
    (hs2 : forall r, List.Mem r rs2 -> F.Small r) (hne : Not (rs2 = []))
    (X T : Bytes) (c : Nat) (acc0 : ReplayAcc) (hX : 8 <= X.length)
    (hcrc_w : (X.drop 4).take 4 = u32be c) (hc : c < 4294967296)
    (htorn : PlausibleTornTail
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2 ++ T))
      (8 + (chainBytes F walInitCrc rs1).length + X.length + (chainBytes F c rs2).length)
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2 ++ T)).length)
    (hdet : Detected F
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2 ++ T))
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    (recoverWal F
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X ++ chainBytes F c rs2 ++ T))
      acc0).isErr = true := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs1 hs1 (X ++ chainBytes F c rs2 ++ T) acc0
  rw [hk]
  generalize hD : walHeader ++ chainBytes F walInitCrc rs1 ++
      (X ++ chainBytes F c rs2 ++ T) = d at *
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by simp [walHeader, magicRwl2, u32be]; omega
  generalize hoff : 8 + (chainBytes F walInitCrc rs1).length = off at *
  have h9 := chainBytes_length_ge F rs2 hs2 c
  have hrs2 : 1 <= rs2.length := by
    cases rs2 with
    | nil => exact absurd rfl hne
    | cons _ _ => simp
  have hdl : d.length = off + X.length + (chainBytes F c rs2).length + T.length := by
    rw [<- hD]; simp only [List.length_append]; rw [List.length_append] at hpre; omega
  have hcrc_d : dec32 d (off + 4) = c := by
    apply dec32_of_window _ _ _ _ hc
    rw [<- hD, <- hpre, drop_len_add, List.append_assoc,
      List.drop_append_of_le_length (by omega),
      List.take_append_of_le_length (by simp; omega)]
    exact hcrc_w
  have hgen : GenuineWithTornTailAt F d (off + X.length) c :=
    ⟨walHeader ++ chainBytes F walInitCrc rs1 ++ X, rs2, T,
      by simp only [List.length_append]; rw [List.length_append] at hpre; omega,
      hne, hs2, by rw [<- hD]; simp [List.append_assoc], htorn⟩
  have herr_crc : forall acc e,
      (classify F d d.length off (dec32 d (off + 4))
        (chainEnd F walInitCrc rs1) acc e).isErr = true := by
    intro acc e; rw [hcrc_d]
    exact classify_err_of_genuine_tail F hF d off c (chainEnd F walInitCrc rs1)
      (off + X.length) acc e hgen (by omega)
  simp only [replay]
  have c1 : (off = d.length) = False := by
    apply propext; constructor
    . intro h; omega
    . intro h; exact h.elim
  have c2 : (d.length < off + 8) = False := by
    apply propext; constructor
    . intro h; omega
    . intro h; exact h.elim
  simp only [c1, c2, reduceIte]; split
  . exact herr_crc _ _
  . rename_i hgood; split
    . split
      . exact herr_crc _ _
      . simp [Outcome.isErr]
    . rename_i hcrc; split
      . split
        . exact herr_crc _ _
        . simp [Outcome.isErr]
      . rename_i r hdec; exfalso
        have := hdet (by omega) (by omega) (by omega)
        rcases this with h | h
        . exact h (Classical.byContradiction hcrc)
        . rw [h] at hdec; cases hdec

/-- `plausible-torn-tail-check` never returns `.miss` when `pos < n` and `PlausibleTornTail`
holds at `d[pos..n)`. -/
theorem plausibleTornTailCheck_not_miss (d : Bytes) (pos n budget : Nat)
    (hlt : pos < n) (ht : PlausibleTornTail d pos n) :
    Not ((plausibleTornTailCheck d pos n budget).1 = .miss) := by
  unfold plausibleTornTailCheck
  rcases ht with heq | hshort | hlong
  . omega
  . simp [hshort]
  . by_cases hsh : n - pos < walHdrBytes
    . simp [hsh]
    . have hth : tornHeader d pos n = true := by
        have htb := hlong.2
        unfold tornBodyPlausible at htb
        cases h : tornHeader d pos n
        . rw [h] at htb; simp at htb
        . rfl
      have hgt : Not (pos + walHdrBytes + dec32 d pos <= n) := by
        have := hlong.1; omega
      simp only [hsh, hgt, hth, reduceIte, Bool.true_eq_false]
      by_cases hbud : budget < n - pos
      . simp [hbud]
      . simp [hbud, hlong.2]

/-- **Two reconstructed bodies + exact EOF or genuine plausible torn tail never returns `.miss`.**
After reconstructing two consecutive header-corrupted intact bodies `[pos..b1)` and `[b1..b2)`
(where the second header at `b1` is corrupted, not a CRC-authenticated malformed frame),
ending at exact EOF (`b2 = n`) or a genuine plausible torn tail at `b2` (`PlausibleTornTail`
with `F.bodyEnd d (b2 + 8) n = none`), `reconScan` returns `.found` or `.exhausted`. -/
theorem reconScan_two_bodies_with_torn_tail_not_miss (F : Fmt) (d : Bytes) (n : Nat)
    (fuel pos b1 b2 prev budget : Nat) (hfuel : 3 <= fuel)
    (hb1_lo : pos + walHdrBytes < b1) (hb1_hi : b1 < n)
    (hb2_lo : b1 + walHdrBytes < b2) (hb2_hi : b2 <= n)
    (hbe1 : F.bodyEnd d (pos + walHdrBytes) n = some b1)
    (hbe2 : F.bodyEnd d (b1 + walHdrBytes) n = some b2)
    (hcorrupt2 : dec32 d b1 = 0 \/ maxRec < dec32 d b1 \/
      n < b1 + walHdrBytes + dec32 d b1 \/
      Not (chainCrc F
        (chainCrc F prev (u32be (b1 - (pos + walHdrBytes))) (slice d (pos + walHdrBytes) b1))
        (slice d b1 (b1 + 4)) (slice d (b1 + 8) (b1 + 8 + dec32 d b1)) = dec32 d (b1 + 4)))
    (htail : b2 = n \/
      (b2 < n /\ F.bodyEnd d (b2 + walHdrBytes) n = none /\ PlausibleTornTail d b2 n)) :
    Not (reconScan F d n fuel pos prev budget 0 = .miss) := by
  obtain ⟨f0, rfl⟩ : exists f0, fuel = f0 + 3 := ⟨fuel - 3, by omega⟩
  rw [reconScan.eq_2, hbe1]; dsimp only
  have h1a : Not (b1 <= pos + walHdrBytes \/ n < b1) := by omega
  have h1b : Not (b1 = n) := by omega
  simp only [h1a, h1b, reduceIte]
  have hnotbb1 : Not ((probeFrame F d n b1
      (chainCrc F prev (u32be (b1 - (pos + walHdrBytes))) (slice d (pos + walHdrBytes) b1))
      budget).1 = .badBody) := by
    unfold probeFrame
    rcases hcorrupt2 with h0 | hhi | hlen | hcrc
    . have hpl : plausible F d b1 n = false := by
        unfold plausible; have : decide (1 <= dec32 d b1) = false := by simp [h0]
        simp [this]
      simp [hpl]
    . have hpl : plausible F d b1 n = false := by
        unfold plausible; have : decide (dec32 d b1 <= maxRec) = false := by simp; omega
        simp [this]
      simp [hpl]
    . have hpl : plausible F d b1 n = false := by
        unfold plausible
        have : decide (b1 + walHdrBytes + dec32 d b1 <= n) = false := by simp; omega
        simp [this]
      simp [hpl]
    . by_cases hpl : plausible F d b1 n = false
      . simp [hpl]
      . by_cases hbud : budget < dec32 d b1
        . simp [hpl, hbud]
        . simp [hpl, hbud, hcrc]
  cases hp1 : probeFrame F d n b1
      (chainCrc F prev (u32be (b1 - (pos + walHdrBytes))) (slice d (pos + walHdrBytes) b1))
      budget with
  | mk st1 rem1 =>
    cases st1 with
    | found => simp
    | exhausted => simp
    | badBody => rw [hp1] at hnotbb1; exact absurd rfl hnotbb1
    | miss =>
      dsimp only
      rw [reconScan.eq_2, hbe2]; dsimp only
      have h2a : Not (b2 <= b1 + walHdrBytes \/ n < b2) := by omega
      simp only [h2a, reduceIte]
      rcases htail with heof | ⟨hb2_lt, hbe3, htorn⟩
      . simp [heof]
      . have h2b : Not (b2 = n) := by omega
        simp only [h2b, reduceIte]
        have hpl2 : plausible F d b2 n = false := by
          rcases htorn with heq | hshort | hlong
          . exact absurd heq h2b
          . have h1 : decide (b2 + 9 <= n) = false := by
              simp [walHdrBytes] at hshort; simp; omega
            simp [plausible, h1]
          . have h1 : decide (b2 + walHdrBytes + dec32 d b2 <= n) = false := by
              have := hlong.1; simp; omega
            simp [plausible, h1]
        have hp2 : probeFrame F d n b2
            (chainCrc F
              (chainCrc F prev (u32be (b1 - (pos + walHdrBytes))) (slice d (pos + walHdrBytes) b1))
              (u32be (b2 - (b1 + walHdrBytes))) (slice d (b1 + walHdrBytes) b2))
            rem1 = (.miss, rem1) := by
          unfold probeFrame; simp [hpl2]
        rw [hp2]; dsimp only
        rw [reconScan.eq_2, hbe3]; dsimp only
        have hge2 : (2 : Nat) <= 0 + 1 + 1 := by decide
        simp only [hge2, reduceIte]
        exact plausibleTornTailCheck_not_miss d b2 n rem1 hb2_lt htorn

/-- **R5 H1 fail-closed theorem (two consecutive zeroed/corrupted headers + genuine EOF tear):**
after any valid prefix `rs1`, two consecutive header-corrupted intact bodies `X1 ++ X2`
(detected at `off`, with `X2` having a corrupted header) followed by exact EOF (`T = []`) or a
genuine plausible torn tail `T` (`PlausibleTornTail` at `off + X1.length + X2.length`, e.g.,
7-byte tear in a 119-byte WAL or a plausible partial frame) always make `recoverWal` return
`Err` instead of silently truncating. -/
theorem mid_wal_two_zeroed_headers_with_torn_tail_fail_closed (F : Fmt) (hF : F.Lawful)
    (rs1 : List Rec) (hs1 : forall r, List.Mem r rs1 -> F.Small r)
    (X1 X2 T : Bytes) (acc0 : ReplayAcc)
    (hX1 : walHdrBytes < X1.length) (hX2 : walHdrBytes < X2.length)
    (hbe1 : F.bodyEnd
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
      (8 + (chainBytes F walInitCrc rs1).length + walHdrBytes)
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T)).length =
      some (8 + (chainBytes F walInitCrc rs1).length + X1.length))
    (hbe2 : F.bodyEnd
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
      (8 + (chainBytes F walInitCrc rs1).length + X1.length + walHdrBytes)
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T)).length =
      some (8 + (chainBytes F walInitCrc rs1).length + X1.length + X2.length))
    (hcorrupt2 :
      let d := walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T)
      let off := 8 + (chainBytes F walInitCrc rs1).length
      let b1 := off + X1.length
      dec32 d b1 = 0 \/ maxRec < dec32 d b1 \/ d.length < b1 + walHdrBytes + dec32 d b1 \/
      Not (chainCrc F
        (chainCrc F (chainEnd F walInitCrc rs1) (u32be (b1 - (off + walHdrBytes)))
          (slice d (off + walHdrBytes) b1))
        (slice d b1 (b1 + 4)) (slice d (b1 + 8) (b1 + 8 + dec32 d b1)) = dec32 d (b1 + 4)))
    (htail : T = [] \/
      (0 < T.length /\
       F.bodyEnd (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
         (8 + (chainBytes F walInitCrc rs1).length + X1.length + X2.length + walHdrBytes)
         (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T)).length = none /\
       PlausibleTornTail (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
         (8 + (chainBytes F walInitCrc rs1).length + X1.length + X2.length)
         (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T)).length))
    (hdet : Detected F
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    (recoverWal F
      (walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T))
      acc0).isErr = true := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs1 hs1 (X1 ++ X2 ++ T) acc0
  rw [hk]
  generalize hD : walHeader ++ chainBytes F walInitCrc rs1 ++ (X1 ++ X2 ++ T) = d at *
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by simp [walHeader, magicRwl2, u32be]; omega
  generalize hoff : 8 + (chainBytes F walInitCrc rs1).length = off at *
  have hdl : d.length = off + X1.length + X2.length + T.length := by
    rw [<- hD]; simp only [List.length_append]; rw [List.length_append] at hpre; omega
  have hrc_nm : Not (reconScan F d d.length (d.length + 1) off (chainEnd F walInitCrc rs1)
      (d.length + scanBudgetExtra) 0 = .miss) := by
    apply reconScan_two_bodies_with_torn_tail_not_miss F d d.length (d.length + 1)
      off (off + X1.length) (off + X1.length + X2.length)
      (chainEnd F walInitCrc rs1) (d.length + scanBudgetExtra)
      (by simp [walHdrBytes] at hX1; omega)
      (by omega) (by simp [walHdrBytes] at hX2; omega)
      (by omega) (by omega) hbe1 hbe2 hcorrupt2
    rcases htail with rfl | ⟨hTp, hbe3, hpl⟩
    . left; simp [hdl]
    . right; exact ⟨by omega, hbe3, hpl⟩
  have herr_recon : forall acc e,
      (classify F d d.length off (dec32 d (off + 4))
        (chainEnd F walInitCrc rs1) acc e).isErr = true := by
    intro acc e
    unfold classify
    cases hrc : reconScan F d d.length (d.length + 1) off (chainEnd F walInitCrc rs1)
        (d.length + scanBudgetExtra) 0 with
    | found => rfl
    | exhausted => rfl
    | miss => exact absurd hrc hrc_nm
  simp only [replay]
  have c1 : (off = d.length) = False := by
    apply propext; constructor
    . intro h; simp [walHdrBytes] at hX1; omega
    . intro h; exact h.elim
  have c2 : (d.length < off + 8) = False := by
    apply propext; constructor
    . intro h; simp [walHdrBytes] at hX1; omega
    . intro h; exact h.elim
  simp only [c1, c2, reduceIte]; split
  . exact herr_recon _ _
  . rename_i hgood; split
    . split
      . exact herr_recon _ _
      . simp [Outcome.isErr]
    . rename_i hcrc; split
      . split
        . exact herr_recon _ _
        . simp [Outcome.isErr]
      . rename_i r hdec; exfalso
        have := hdet (by omega) (by omega) (by omega)
        rcases this with h | h
        . exact h (Classical.byContradiction hcrc)
        . rw [h] at hdec; cases hdec

/-- **M1 (`0x01`-fill mid-file overwrite fails closed).** Overwriting `k >= 9` bytes at any
interior frame boundary with `0x01` (`rlen = 0x01010101 = 16843009`, `typ = 1`) fails
`torn-header-p` and fails closed whenever at least two valid frames follow. -/
theorem mid_wal_fill01_fail_closed (F : Fmt) (hF : F.Lawful) (rs1 rs2 : List Rec)
    (hs1 : forall r, List.Mem r rs1 -> F.Small r)
    (hs2 : forall r, List.Mem r rs2 -> F.Small r)
    (h2 : 2 <= rs2.length) (k c : Nat) (hk : 9 <= k) (hc : c < 4294967296)
    (acc0 : ReplayAcc)
    (hdet : Detected F (walHeader ++ chainBytes F walInitCrc rs1 ++
      (List.replicate k 1 ++ chainBytes F c rs2))
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++
      (List.replicate k 1 ++ chainBytes F c rs2)) acc0).isErr = true := by
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by
    simp [walHeader, magicRwl2, u32be]; omega
  apply mid_wal_corruption_fail_closed F hF rs1 rs2 hs1 hs2
    (by cases rs2 with | nil => simp at h2 | cons _ _ => simp)
    (List.replicate k 1) c acc0 (by simp; omega)
    (Or.inr (Or.inr (Or.inr (And.intro ?_ h2)))) hc hdet
  rw [<- hpre]
  exact nonTornHdr_const_fill (walHeader ++ chainBytes F walInitCrc rs1)
    (chainBytes F c rs2) k 1 hk (by omega)

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- **A forged or mis-chained final record is never applied.** A complete-looking last frame whose
chained CRC (or body) does not verify is classified by the tail scan: recovery truncates it away and
returns exactly the committed prefix, or fails closed. -/
theorem forged_tail_never_applied (F : Fmt) (hF : F.Lawful) (rs1 : List Rec)
    (hs1 : ∀ r ∈ rs1, F.Small r) (X : Bytes) (acc0 : ReplayAcc) (hlen : dec32 X 0 + 8 = X.length)
    (h1 : 1 ≤ dec32 X 0) (h2 : dec32 X 0 ≤ maxRec)
    (hdet : Detected F (walHeader ++ chainBytes F walInitCrc rs1 ++ X)
      (8 + (chainBytes F walInitCrc rs1).length) (chainEnd F walInitCrc rs1)) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++ X) acc0 =
      .ok (rs1.foldl applyRec acc0) (8 + (chainBytes F walInitCrc rs1).length) true
        (chainEnd F walInitCrc rs1) ∨
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++ X) acc0).isErr = true := by
  obtain ⟨k, hk⟩ := recoverWal_reach F hF rs1 hs1 X acc0
  rw [hk]; generalize hD : walHeader ++ chainBytes F walInitCrc rs1 ++ X = d at *
  have hpre : (walHeader ++ chainBytes F walInitCrc rs1).length =
      8 + (chainBytes F walInitCrc rs1).length := by simp [walHeader, magicRwl2, u32be]; omega
  generalize hoff : 8 + (chainBytes F walInitCrc rs1).length = off at *
  generalize hc1 : chainEnd F walInitCrc rs1 = c1 at *; generalize hA : rs1.foldl applyRec acc0 = A
  have hdl : d.length = off + X.length := by
    rw [← hD]; simp only [List.length_append]; rw [List.length_append] at hpre; omega
  have hlen0 : dec32 d off = dec32 X 0 := by
    rw [<- hD, <- hpre]; have := dec32_append_right (walHeader ++ chainBytes F walInitCrc rs1) X 0
    simp only [Nat.add_zero] at this; exact this
  simp only [replay]
  have c1 : (off = d.length) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have c2 : (d.length < off + 8) = False := by
    apply propext; constructor
    · intro h; omega
    · intro h; exact h.elim
  have c3 : (dec32 d off = 0 ∨ maxRec < dec32 d off ∨ d.length < off + 8 + dec32 d off) = False := by
    apply propext; constructor
    · intro h; rw [hlen0] at h; omega
    · intro h; exact h.elim
  have c4 : (off + 8 + dec32 d off = d.length) = True := by
    apply propext; constructor
    · intro _; trivial
    · intro _; rw [hlen0]; omega
  simp only [c1, c2, c3, c4, reduceIte]; split
  · exact classify_cases F _ _ _ _ _ _ _
  . rename_i hcrc; split
    · exact classify_cases F _ _ _ _ _ _ _
    . rename_i r hdec; exfalso
      rcases hdet (by rw [hlen0]; omega) (by rw [hlen0]; omega) (by rw [hlen0]; omega) with h | h
      · exact h (Classical.byContradiction hcrc)
      · rw [h] at hdec; cases hdec

/-- **Wrong `prev_crc` or bad `rec_crc` is rejected.** A final frame `[len][w][body]` whose CRC word
`w` is not the chained CRC from the real predecessor (for instance a frame spliced from another WAL
position, chained from a different `prev_crc`) is never applied. -/
theorem bad_crc_tail_never_applied (F : Fmt) (hF : F.Lawful) (rs1 : List Rec)
    (hs1 : ∀ r ∈ rs1, F.Small r) (r : Rec) (hr : F.Small r) (w : Nat) (hw : w < 4294967296)
    (hbad : w ≠ frameCrc F (chainEnd F walInitCrc rs1) r) (acc0 : ReplayAcc) :
    recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++
        (u32be (F.enc r).length ++ u32be w ++ F.enc r)) acc0 =
      .ok (rs1.foldl applyRec acc0) (8 + (chainBytes F walInitCrc rs1).length) true
        (chainEnd F walInitCrc rs1) ∨
    (recoverWal F (walHeader ++ chainBytes F walInitCrc rs1 ++
        (u32be (F.enc r).length ++ u32be w ++ F.enc r)) acc0).isErr = true := by
  have hL : (F.enc r).length < 4294967296 := by have := hr.2; simp [maxRec] at this; omega
  have hX0 : dec32 (u32be (F.enc r).length ++ u32be w ++ F.enc r) 0 = (F.enc r).length := by
    rw [List.append_assoc]; exact dec32_u32be _ _ hL
  have hXl : (u32be (F.enc r).length ++ u32be w ++ F.enc r).length = 8 + (F.enc r).length := by
    simp [u32be]; omega
  apply forged_tail_never_applied F hF rs1 hs1 _ acc0 (by rw [hX0, hXl]; omega)
    (by rw [hX0]; exact hr.1) (by rw [hX0]; exact hr.2)
  intro _ _ _; left; generalize hP : walHeader ++ chainBytes F walInitCrc rs1 = P
  have hpre : P.length = 8 + (chainBytes F walInitCrc rs1).length := by
    rw [← hP]; simp [walHeader, magicRwl2, u32be]; omega
  rw [← hpre]
  have hd0 : dec32 (P ++ (u32be (F.enc r).length ++ u32be w ++ F.enc r)) P.length =
      (F.enc r).length := by
    have := dec32_append_right P (u32be (F.enc r).length ++ u32be w ++ F.enc r) 0
    simp only [Nat.add_zero] at this; rw [this, hX0]
  have hd4 : dec32 (P ++ (u32be (F.enc r).length ++ u32be w ++ F.enc r)) (P.length + 4) = w := by
    rw [dec32_append_right, List.append_assoc]
    have := dec32_append_right (u32be (F.enc r).length) (u32be w ++ F.enc r) 0
    simp only [u32be_length, Nat.add_zero] at this; rw [this]; exact dec32_u32be _ _ hw
  have hs04 : slice (P ++ (u32be (F.enc r).length ++ u32be w ++ F.enc r)) P.length (P.length + 4) =
      u32be (F.enc r).length := by
    have := slice_append_right P (u32be (F.enc r).length ++ u32be w ++ F.enc r) 0 4
    simp only [Nat.add_zero] at this; rw [this]; simp [slice, u32be]
  have hsb : slice (P ++ (u32be (F.enc r).length ++ u32be w ++ F.enc r)) (P.length + 8)
      (P.length + 8 + (F.enc r).length) = F.enc r := by
    have := slice_append_right P (u32be (F.enc r).length ++ u32be w ++ F.enc r) 8
      (8 + (F.enc r).length)
    rw [Nat.add_assoc, this]; simp [slice, u32be]
  rw [hd0, hd4, hs04, hsb]
  exact fun h => hbad h.symm

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- `collect-post-snap`, `lib/acr_raft_store.aln:750`: present entries at `lo..lo+k-1`. -/
def collect (L : Nat → Option Entry) (lo : Nat) : Nat → List Entry
  | 0 => []
  | k + 1 => (match L lo with
      | some e => [e]
      | none => []) ++ collect L (lo + 1) k

/-- Every stored entry sits at its own index. -/
def IdxOk (L : Nat → Option Entry) : Prop := ∀ j e, L j = some e → e.index = j

/-- No stored entry above `h`. -/
def KeysLe (L : Nat → Option Entry) (h : Nat) : Prop := ∀ j, L j ≠ none → j ≤ h

/-- Strictly increasing indices, all at least `b`. -/
def IncGe : Nat → List Entry → Prop
  | _, [] => True
  | b, e :: es => b ≤ e.index ∧ IncGe (e.index + 1) es

theorem collect_split (L : Nat → Option Entry) (a b : Nat) :
    ∀ lo, collect L lo (a + b) = collect L lo a ++ collect L (lo + a) b := by
  induction a with
  | zero => intro lo; simp [collect]
  | succ a ih =>
    rw [show a + 1 + b = (a + b) + 1 by omega]
    simp only [collect, ih, List.append_assoc] <;> grind

theorem collect_congr (L M : Nat → Option Entry) (k : Nat) :
    ∀ lo, (∀ j, lo ≤ j → j < lo + k → L j = M j) → collect L lo k = collect M lo k := by
  induction k with
  | zero => intro lo _; rfl
  | succ k ih =>
    intro lo h; simp only [collect]
    rw [h lo (by omega) (by omega), ih (lo + 1) (fun j h1 h2 => h j (by omega) (by omega))]

theorem collect_none (L : Nat → Option Entry) (k : Nat) :
    ∀ lo, (∀ j, lo ≤ j → j < lo + k → L j = none) → collect L lo k = [] := by
  induction k with
  | zero => intro lo _; rfl
  | succ k ih =>
    intro lo h
    simp only [collect, h lo (by omega) (by omega), ih (lo + 1) (fun j h1 h2 => h j (by omega) (by omega))] <;> rfl

theorem mem_collect (L : Nat → Option Entry) (k : Nat) :
    ∀ lo e, e ∈ collect L lo k → ∃ j, lo ≤ j ∧ j < lo + k ∧ L j = some e := by
  induction k with
  | zero => intro lo e h; simp [collect] at h
  | succ k ih =>
    intro lo e h; simp only [collect, List.mem_append] at h
    rcases h with h | h
    · cases hL : L lo with
      | none => rw [hL] at h; simp at h
      | some e' =>
        rw [hL] at h; simp at h; subst h
        exact ⟨lo, by omega, by omega, hL⟩
    · obtain ⟨j, h1, h2, h3⟩ := ih (lo + 1) e h
      exact ⟨j, by omega, by omega, h3⟩

theorem IncGe_mono (l : List Entry) : ∀ b b', b ≤ b' → IncGe b' l → IncGe b l := by
  cases l with
  | nil => intros; trivial
  | cons e es => intro b b' hb h; exact ⟨Nat.le_trans hb h.1, h.2⟩

theorem IncGe_le (l : List Entry) : ∀ b, IncGe b l → ∀ e ∈ l, b ≤ e.index := by
  induction l with
  | nil => intro b _ e he; simp at he
  | cons e es ih =>
    intro b h x hx
    rcases List.mem_cons.mp hx with hx | hx
    · subst hx; exact h.1
    · have := ih (e.index + 1) h.2 x hx; have := h.1; omega

theorem collect_IncGe (L : Nat → Option Entry) (hL : IdxOk L) (k : Nat) :
    ∀ lo, IncGe lo (collect L lo k) := by
  induction k with
  | zero => intro lo; trivial
  | succ k ih =>
    intro lo; simp only [collect]
    cases h : L lo with
    | none => exact IncGe_mono _ lo (lo + 1) (by omega) (ih (lo + 1))
    | some e =>
      have := hL lo e h
      exact ⟨by omega, by rw [this]; exact ih (lo + 1)⟩

theorem IncGe_filter (s : Nat) (l : List Entry) :
    ∀ b, IncGe b l → IncGe (max b (s + 1)) (l.filter (fun e => decide (s < e.index))) := by
  induction l with
  | nil => intros; trivial
  | cons e es ih =>
    intro b h; by_cases hs : s < e.index
    · simp only [List.filter_cons, hs, decide_true, ↓reduceIte]
      refine ⟨by have := h.1; omega, ?_⟩
      have := ih (e.index + 1) h.2
      rwa [show max (e.index + 1) (s + 1) = e.index + 1 by omega] at this
    · simp only [List.filter_cons, hs, decide_false, Bool.false_eq_true, ↓reduceIte]
      exact IncGe_mono _ _ _ (by have := h.1; omega) (ih (e.index + 1) h.2)

theorem putAll_untouched (es : List Entry) :
    ∀ (L : Nat → Option Entry) j, (∀ e ∈ es, e.index ≠ j) → putAll L es j = L j := by
  induction es with
  | nil => intros; rfl
  | cons e es ih =>
    intro L j h; simp only [putAll]
    rw [ih _ j (fun x hx => h x (List.mem_cons_of_mem e hx))]
    exact upd_other _ _ _ _ (fun hj => h e (List.mem_cons_self ..) hj.symm)

theorem maxIdx_eq (es : List Entry) : ∀ h, maxIdx h es = max h (maxIdx 0 es) := by
  induction es with
  | nil => intro h; simp [maxIdx]
  | cons e es ih =>
    intro h; simp only [maxIdx]
    rw [ih (max h e.index), ih (max 0 e.index)] <;> simp

theorem maxIdx_ge (es : List Entry) (h : Nat) : h ≤ maxIdx h es := by
  rw [maxIdx_eq]; omega

/-- Replaying one `WAL-APPEND` of increasing entries above `s` into an empty range collects them
back exactly. -/
theorem collect_putAll_inc (rem : List Entry) :
    ∀ (s : Nat) (L : Nat → Option Entry), IncGe (s + 1) rem → (∀ j, s < j → L j = none) →
      collect (putAll L rem) (s + 1) (maxIdx s rem - s) = rem := by
  induction rem with
  | nil => intro s L _ _; simp [maxIdx, collect]
  | cons e rest ih =>
    intro s L hinc hnone; have hi : s + 1 <= e.index := hinc.1
    have hrest := IncGe_le rest (e.index + 1) hinc.2
    have hm : maxIdx s (e :: rest) = maxIdx e.index rest := by
      simp only [maxIdx]; rw [show max s e.index = e.index by omega]
    have hge := maxIdx_ge rest e.index
    rw [hm, show maxIdx e.index rest - s = (e.index - (s + 1)) + (1 + (maxIdx e.index rest - e.index))
      by omega, collect_split, collect_split]
    simp only [putAll]
    have hunt : ∀ j, j ≤ e.index → putAll (upd L e.index (some e)) rest j = upd L e.index (some e) j :=
      fun j hj => putAll_untouched rest _ j (fun x hx => by have := hrest x hx; omega)
    rw [collect_none _ _ _ (fun j h1 h2 => by
      rw [hunt j (by omega), upd_other _ _ _ _ (by omega)]; exact hnone j (by omega))]
    rw [show s + 1 + (e.index - (s + 1)) = e.index by omega]
    simp only [collect, hunt e.index (Nat.le_refl _), upd_same, List.nil_append, List.singleton_append]
    congr 1
    exact ih e.index (upd L e.index (some e)) hinc.2
      (fun j hj => by rw [upd_other _ _ _ _ (by omega)]; exact hnone j (by omega))

/-- Filtering the recovered entries above a new snapshot index is collecting from it. -/
theorem collect_filter_gt (L : Nat → Option Entry) (hL : IdxOk L) (a s h : Nat) (has : a ≤ s) :
    (collect L (a + 1) (h - a)).filter (fun e => decide (s < e.index)) = collect L (s + 1) (h - s) := by
  by_cases hh : h ≤ s
  · rw [show h - s = 0 by omega]
    simp only [collect]; rw [List.filter_eq_nil_iff]; intro e he
    obtain ⟨j, h1, h2, h3⟩ := mem_collect L _ _ e he
    have := hL j e h3; simp; omega
  · rw [show h - a = (s - a) + (h - s) by omega, collect_split, List.filter_append,
      show a + 1 + (s - a) = s + 1 by omega]
    have e1 : (collect L (a + 1) (s - a)).filter (fun e => decide (s < e.index)) = [] := by
      rw [List.filter_eq_nil_iff]; intro e he
      obtain ⟨j, h1, h2, h3⟩ := mem_collect L _ _ e he
      have := hL j e h3; simp; omega
    have e2 : (collect L (s + 1) (h - s)).filter (fun e => decide (s < e.index)) =
        collect L (s + 1) (h - s) := by
      rw [List.filter_eq_self]
      intro e he
      obtain ⟨j, h1, h2, h3⟩ := mem_collect L _ _ e he
      have := hL j e h3
      simp; omega
    rw [e1, e2, List.nil_append]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- The replay accumulator invariant: entries sit at their own index and none lies above `hi`. -/
def AccWF (acc : ReplayAcc) : Prop := IdxOk acc.log ∧ KeysLe acc.log acc.hi

theorem putAll_IdxOk (es : List Entry) : ∀ L, IdxOk L → IdxOk (putAll L es) := by
  induction es with
  | nil => intro L h; exact h
  | cons e es ih =>
    intro L h; apply ih; intro j x hx; by_cases hj : j = e.index
    · subst hj; rw [upd_same] at hx; cases hx; rfl
    · rw [upd_other _ _ _ _ hj] at hx; exact h j x hx

theorem putAll_KeysLe (es : List Entry) : ∀ L h, KeysLe L h → KeysLe (putAll L es) (maxIdx h es) := by
  induction es with
  | nil => intro L h hk; exact hk
  | cons e es ih =>
    intro L h hk; apply ih; intro j hj; by_cases he : j = e.index
    · omega
    · rw [upd_other _ _ _ _ he] at hj; have := hk j hj; omega

theorem applyRec_WF (acc : ReplayAcc) (r : Rec) (h : AccWF acc) : AccWF (applyRec acc r) := by
  cases r with
  | hard t v vs => exact h
  | app es => exact ⟨putAll_IdxOk es _ h.1, putAll_KeysLe es _ _ h.2⟩
  | trunc k =>
    refine ⟨?_, ?_⟩
    . intro j e hj; simp only [applyRec, dropRange] at hj; split at hj
      · cases hj
      · exact h.1 j e hj
    · intro j hj
      simp only [applyRec, dropRange] at hj ⊢
      split at hj
      · exact absurd rfl hj
      · have := h.2 j hj; omega

theorem fold_WF (rs : List Rec) : ∀ acc, AccWF acc → AccWF (rs.foldl applyRec acc) := by
  induction rs with
  | nil => intro acc h; exact h
  | cons r rs ih => intro acc h; exact ih _ (applyRec_WF acc r h)

/-- The hard state `(term, voted-for, voters)` after a record list: the last `WAL-META`, if any. -/
def hardOf : Nat × Option Nat × List Nat → List Rec → Nat × Option Nat × List Nat
  | x, [] => x
  | _, .hard t v vs :: rs => hardOf (t, v, vs) rs
  | x, _ :: rs => hardOf x rs

theorem fold_hard (rs : List Rec) :
    ∀ acc, ((rs.foldl applyRec acc).term, (rs.foldl applyRec acc).vf,
      (rs.foldl applyRec acc).voters) = hardOf (acc.term, acc.vf, acc.voters) rs := by
  induction rs with
  | nil => intro acc; rfl
  | cons r rs ih =>
    intro acc
    cases r with
    | hard t v vs => simp only [List.foldl, hardOf]; rw [ih]; rfl
    | app es => simp only [List.foldl, hardOf]; rw [ih]; rfl
    | trunc k => simp only [List.foldl, hardOf]; rw [ih]; rfl

theorem hardOf_cases (rs : List Rec) :
    ∀ x y, hardOf x rs = hardOf y rs ∨ (hardOf x rs = x ∧ hardOf y rs = y) := by
  induction rs with
  | nil => intro x y; right; exact ⟨rfl, rfl⟩
  | cons r rs ih =>
    intro x y
    cases r with
    | hard t v vs => left; rfl
    | app es => exact ih x y
    | trunc k => exact ih x y

theorem hardOf_idem (rs : List Rec) (x : Nat × Option Nat × List Nat) :
    hardOf (hardOf x rs) rs = hardOf x rs := by grind [hardOf, hardOf_cases]

/-- The log and `last-idx` of a replay depend on the initial `last-idx` only through the bound
`b`: starting one replay at `A.hi` and another at `B.hi` with `A.hi <= B.hi <= max A.hi b` keeps
the logs equal and the bounds related. -/
theorem fold_shift (b : Nat) (rs : List Rec) :
    ∀ A B : ReplayAcc, A.log = B.log → KeysLe A.log A.hi → A.hi ≤ B.hi → B.hi ≤ max A.hi b →
      (rs.foldl applyRec A).log = (rs.foldl applyRec B).log ∧
      KeysLe (rs.foldl applyRec A).log (rs.foldl applyRec A).hi ∧
      (rs.foldl applyRec A).hi ≤ (rs.foldl applyRec B).hi ∧
      (rs.foldl applyRec B).hi ≤ max (rs.foldl applyRec A).hi b := by
  induction rs with
  | nil => intro A B h1 h2 h3 h4; exact ⟨h1, h2, h3, h4⟩
  | cons r rs ih =>
    intro A B h1 h2 h3 h4; apply ih
    · cases r with
      | hard t v vs => exact h1
      | app es => simp only [applyRec]; rw [h1]
      | trunc k =>
        simp only [applyRec]; funext j; simp only [dropRange]; by_cases hA : k + 1 <= j /\ j <= A.hi
        · have hB : k + 1 ≤ j ∧ j ≤ B.hi := ⟨hA.1, by omega⟩
          simp [hA, hB]
        · by_cases hB : k + 1 ≤ j ∧ j ≤ B.hi
          · have hn : A.log j = none := by
              cases hj : A.log j with
              | none => rfl
              | some e =>
                have := h2 j (by rw [hj]; simp)
                omega
            simp [hB, hn]
          · simp only [hA, hB, ↓reduceIte]; rw [h1]
    · exact (applyRec_WF_keys A r h2)
    · cases r with
      | hard t v vs => exact h3
      | app es => simp only [applyRec]; rw [maxIdx_eq es A.hi, maxIdx_eq es B.hi]; omega
      | trunc k => simp only [applyRec]; omega
    · cases r with
      | hard t v vs => exact h4
      | app es => simp only [applyRec]; rw [maxIdx_eq es A.hi, maxIdx_eq es B.hi]; omega
      | trunc k => simp only [applyRec]; omega
where
  applyRec_WF_keys (A : ReplayAcc) (r : Rec) (h2 : KeysLe A.log A.hi) :
      KeysLe (applyRec A r).log (applyRec A r).hi := by
    cases r with
    | hard t v vs => exact h2
    | app es => exact putAll_KeysLe es _ _ h2
    | trunc k =>
      intro j hj
      simp only [applyRec, dropRange] at hj ⊢
      split at hj
      · exact absurd rfl hj
      · have := h2 j hj; omega

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- Decoded `snap.bin` (`decode-snap-file`): index, term, snapshot voters and KV image. -/
structure SnapF where
  idx : Nat
  term : Nat
  voters : List Nat
  kv : List (Nat × Nat)
  deriving DecidableEq, Repr

/-- Decoded `meta.bin` v2 (`decode-meta-file`): hard state plus the immutable base voters. -/
structure HardF where
  term : Nat
  vf : Option Nat
  voters : List Nat
  base : List Nat
  deriving DecidableEq, Repr

/-- A file as `read-optional-file` and its decoder see it: missing (`ENOENT`), failing its own
CRC32C trailer, or decoded. -/
inductive FileSt (α : Type) where
  | absent
  | corrupt
  | present (v : α)

/-- One replica directory `node-<id>`: `snap.bin`, `meta.bin` and the bytes of `wal.bin`. -/
structure Disk where
  snap : FileSt SnapF
  hard : FileSt HardF
  wal : Bytes

/-- `RaftRecovered`, `lib/acr_raft_store.aln:39`. -/
structure Recovered where
  term : Nat
  vf : Option Nat
  voters : List Nat
  snapIdx : Nat
  snapTerm : Nat
  snapVoters : List Nat
  snapKv : List (Nat × Nat)
  entries : List Entry
  torn : Bool
  deriving DecidableEq, Repr

/-- Result of `raft-store-recover-dir`. -/
inductive DirRes where
  | ok (r : Recovered)
  | snapCorrupt
  | hardCorrupt
  | walErr (e : WalErr)
  deriving DecidableEq, Repr

/-- The snapshot used for replay (`(vec 0 0 default-voters (map))` when `snap.bin` is absent). -/
def snapView (dflt : List Nat) : FileSt SnapF → SnapF
  | .present s => s
  | _ => ⟨0, 0, dflt, []⟩

/-- The hard state used for replay (`(vec 0 nil voters voters)` when `meta.bin` is absent). -/
def hardView (sp0 : SnapF) : FileSt HardF → HardF
  | .present m => m
  | _ => ⟨0, none, sp0.voters, sp0.voters⟩

/-- True for a missing file. -/
def FileSt.isAbsent {α : Type} : FileSt α → Bool
  | .absent => true
  | _ => false

/-- The replay accumulator `acc0` of `recover-wal-stage`. -/
def acc0Of (m : HardF) (sp : SnapF) : ReplayAcc := ⟨m.term, m.vf, m.voters, fun _ => none, sp.idx⟩

/-- `recover-dir-with-crc` + `recover-wal-stage`, `lib/acr_raft_store.aln:792-864`. -/
def recoverDir (F : Fmt) (dk : Disk) (dflt : List Nat) : DirRes :=
  match dk.snap, dk.hard with
  | .corrupt, _ => .snapCorrupt
  | _, .corrupt => .hardCorrupt
  | sf, hf =>
    match recoverWal F dk.wal (acc0Of (hardView (snapView dflt sf) hf) (snapView dflt sf)) with
    | .err e => .walErr e
    | .ok acc _ torn _ =>
      .ok ⟨acc.term, acc.vf, acc.voters, (snapView dflt sf).idx, (snapView dflt sf).term,
        (if sf.isAbsent && !(hardView (snapView dflt sf) hf).base.isEmpty
         then (hardView (snapView dflt sf) hf).base else (snapView dflt sf).voters),
        (snapView dflt sf).kv,
        collect acc.log ((snapView dflt sf).idx + 1) (acc.hi - (snapView dflt sf).idx), torn⟩

/-- The compacted `wal.bin` that `handle-save-snap` writes: one `WAL-META` frame, then one
`WAL-APPEND` frame with the retained suffix when it is non-empty. -/
def snapRecs (term : Nat) (vf : Option Nat) (voters : List Nat) (rem : List Entry) : List Rec :=
  .hard term vf voters :: (if rem = [] then [] else [.app rem])

/-- The disk after crash point `k` of `handle-save-snap` (`lib/acr_raft_store.aln:921`): each
`write-atomic` (temp file, `fdatasync`, `rename`, `fsync-dir`) installs the old or the new file. -/
def saveSnapDisk (F : Fmt) (old : Disk) (term : Nat) (vf : Option Nat) (voters : List Nat)
    (s : SnapF) (rem : List Entry) : Nat → Disk
  | 0 => old
  | 1 => { old with snap := .present s }
  | 2 => { old with snap := .present s, hard := .present ⟨term, vf, voters, s.voters⟩ }
  | _ => ⟨.present s, .present ⟨term, vf, voters, s.voters⟩,
      walHeader ++ chainBytes F walInitCrc (snapRecs term vf voters rem)⟩

theorem recoverDir_chain (F : Fmt) (hF : F.Lawful) (sf : FileSt SnapF) (hsf : sf.isAbsent = true ∨
    ∃ s, sf = .present s) (m : HardF) (rs : List Rec) (hs : ∀ r ∈ rs, F.Small r) (dflt : List Nat) :
    recoverDir F ⟨sf, .present m, walHeader ++ chainBytes F walInitCrc rs⟩ dflt =
      .ok ⟨(rs.foldl applyRec (acc0Of m (snapView dflt sf))).term,
        (rs.foldl applyRec (acc0Of m (snapView dflt sf))).vf,
        (rs.foldl applyRec (acc0Of m (snapView dflt sf))).voters,
        (snapView dflt sf).idx, (snapView dflt sf).term,
        (if sf.isAbsent && !m.base.isEmpty then m.base else (snapView dflt sf).voters),
        (snapView dflt sf).kv,
        collect (rs.foldl applyRec (acc0Of m (snapView dflt sf))).log ((snapView dflt sf).idx + 1)
          ((rs.foldl applyRec (acc0Of m (snapView dflt sf))).hi - (snapView dflt sf).idx), false⟩ := by
  rcases hsf with h | ⟨s, h⟩
  · cases sf with
    | absent => simp only [recoverDir, hardView, recoverWal_chain F hF rs hs]; rfl
    | corrupt => simp [FileSt.isAbsent] at h
    | present s => simp [FileSt.isAbsent] at h
  · subst h; simp only [recoverDir, hardView, recoverWal_chain F hF rs hs]; rfl

/-- Entries above `b` agree between replays that start at `last-idx = a` and `last-idx = b`. -/
theorem collect_shift (rs : List Rec) (A B : ReplayAcc) (b : Nat) (hlog : A.log = B.log)
    (hk : KeysLe A.log A.hi) (h1 : A.hi ≤ B.hi) (h2 : B.hi ≤ max A.hi b) :
    collect (rs.foldl applyRec B).log (b + 1) ((rs.foldl applyRec B).hi - b) =
      collect (rs.foldl applyRec A).log (b + 1) ((rs.foldl applyRec A).hi - b) := by
  obtain ⟨e1, -, e3, e4⟩ := fold_shift b rs A B hlog hk h1 h2
  grind

/-- **Atomic snapshot + WAL compaction under crash.** `handle-save-snap` writes `snap.bin`, then
`meta.bin`, then the compacted `wal.bin`, each with `write-atomic`. For every crash point after the
first rename, recovery returns exactly the new view: the same hard state, the new snapshot
(index, term, voters, KV image) and the retained entries `rem` above the new snapshot index, with
no torn tail. (Crash point `0` is the untouched old directory.) The hypothesis that the hard state
`(R.term, R.vf, R.voters)` and `rem` equal the durable ones holds for local compaction
(`node-compact-now` -> `persist-snap`); an `RpcSnapReq` that raises the term or discards a
conflicting suffix before `persist-snap` is outside this theorem's hypothesis. -/
theorem save_snap_crash_atomic (F : Fmt) (hF : F.Lawful) (old : Disk) (rs : List Rec)
    (hs : ∀ r ∈ rs, F.Small r) (hwal : old.wal = walHeader ++ chainBytes F walInitCrc rs)
    (h0 : HardF) (hhard : old.hard = .present h0)
    (hsnap : old.snap.isAbsent = true ∨ ∃ s0, old.snap = .present s0) (dflt : List Nat)
    (R : Recovered) (hR : recoverDir F old dflt = .ok R) (s : SnapF)
    (hmono : (snapView dflt old.snap).idx ≤ s.idx)
    (rem : List Entry) (hrem : rem = R.entries.filter (fun e => decide (s.idx < e.index)))
    (hsm : ∀ r ∈ snapRecs R.term R.vf R.voters rem, F.Small r) (k : Nat) (hk : 1 ≤ k) :
    recoverDir F (saveSnapDisk F old R.term R.vf R.voters s rem k) dflt =
      .ok ⟨R.term, R.vf, R.voters, s.idx, s.term, s.voters, s.kv, rem, false⟩ := by
  have hold : old = ⟨old.snap, .present h0, walHeader ++ chainBytes F walInitCrc rs⟩ := by
    cases old; simp_all
  rw [hold, recoverDir_chain F hF old.snap hsnap h0 rs hs dflt] at hR
  injection hR with hR
  subst hR; generalize hA : rs.foldl applyRec (acc0Of h0 (snapView dflt old.snap)) = A at *
  have hWF : AccWF A := by
    rw [← hA]; exact fold_WF rs _ ⟨fun _ _ h => (by cases h), fun _ h => absurd rfl h⟩
  have hremc : rem = collect A.log (s.idx + 1) (A.hi - s.idx) := by
    rw [hrem]; exact collect_filter_gt A.log hWF.1 _ s.idx A.hi hmono
  have hhard0 : (A.term, A.vf, A.voters) = hardOf (h0.term, h0.vf, h0.voters) rs := by
    rw [← hA]; exact fold_hard rs _
  -- crash points 1 and 2 replay the old WAL from the new snapshot index
  have mid : ∀ m : HardF, hardOf (m.term, m.vf, m.voters) rs = (A.term, A.vf, A.voters) →
      recoverDir F ⟨.present s, .present m, walHeader ++ chainBytes F walInitCrc rs⟩ dflt =
        .ok ⟨A.term, A.vf, A.voters, s.idx, s.term, s.voters, s.kv, rem, false⟩ := by
    intro m hm
    rw [recoverDir_chain F hF (.present s) (Or.inr ⟨s, rfl⟩) m rs hs dflt]
    have hh : ((rs.foldl applyRec (acc0Of m s)).term, (rs.foldl applyRec (acc0Of m s)).vf,
        (rs.foldl applyRec (acc0Of m s)).voters) = (A.term, A.vf, A.voters) := by
      rw [← hm]; exact fold_hard rs (acc0Of m s)
    have hc := collect_shift rs (acc0Of h0 (snapView dflt old.snap)) (acc0Of m (snapView dflt (.present s)))
      s.idx rfl (fun _ h => absurd rfl h) hmono
      (by show s.idx ≤ max (snapView dflt old.snap).idx s.idx; omega)
    rw [hA] at hc
    simp only [snapView] at hc ⊢
    rw [hc, ← hremc]
    simp only [FileSt.isAbsent, Bool.false_and, Bool.false_eq_true, ↓reduceIte]
    simp only [Prod.mk.injEq] at hh
    rw [hh.1, hh.2.1, hh.2.2]
  match k, hk with
  | 0, h => exact absurd h (by decide)
  | 1, _ =>
    have e : saveSnapDisk F old A.term A.vf A.voters s rem 1 = ⟨.present s, old.hard, old.wal⟩ := rfl
    rw [e, hhard, hwal]; exact mid h0 hhard0.symm
  | 2, _ =>
    have e : saveSnapDisk F old A.term A.vf A.voters s rem 2 =
        ⟨.present s, .present ⟨A.term, A.vf, A.voters, s.voters⟩, old.wal⟩ := rfl
    rw [e, hwal]
    exact mid ⟨A.term, A.vf, A.voters, s.voters⟩ (by
      rw [hhard0, hardOf_idem])
  | j + 3, _ =>
    have e : saveSnapDisk F old A.term A.vf A.voters s rem (j + 3) =
        ⟨.present s, .present ⟨A.term, A.vf, A.voters, s.voters⟩,
          walHeader ++ chainBytes F walInitCrc (snapRecs A.term A.vf A.voters rem)⟩ := rfl
    rw [e]
    rw [recoverDir_chain F hF (.present s) (Or.inr ⟨s, rfl⟩) _ _ hsm dflt]
    simp only [snapView, acc0Of, FileSt.isAbsent, Bool.false_and, Bool.false_eq_true, ↓reduceIte]
    have hinc : IncGe (s.idx + 1) rem := by
      rw [hrem]
      have := IncGe_filter s.idx _ _ (collect_IncGe A.log hWF.1 (A.hi - (snapView dflt old.snap).idx)
        ((snapView dflt old.snap).idx + 1))
      exact IncGe_mono _ _ _ (by omega) this
    by_cases hr0 : rem = []
    · simp only [snapRecs, hr0, ↓reduceIte, List.foldl, applyRec]
      rw [show s.idx - s.idx = 0 by omega]
      rfl
    · simp only [snapRecs, hr0, ↓reduceIte, List.foldl, applyRec]
      rw [collect_putAll_inc rem s.idx _ hinc (fun _ _ => rfl)]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-! ### Wave 12C `first-conflict` persistence -/

/-- The fields of `RaftNodeState` that `raft-append-entries` reads and writes. -/
structure Mem where
  log : Nat → Option Entry
  last : Nat
  snap : Nat
  snapTerm : Nat
  commit : Nat

/-- `raft-term-at`, `lib/acr_raft.aln:186` (`none` is `-1`; cached `last-term` is the term of
the entry at `last-index`). -/
def termAt (m : Mem) (i : Nat) : Option Nat :=
  if i < m.snap then none
  else if i = m.snap then some m.snapTerm
  else if m.last < i then none
  else (m.log i).map (·.term)

/-- `st-append`, `lib/acr_raft.aln:221`. -/
def stAppend (m : Mem) (e : Entry) : Mem := { m with log := upd m.log e.index (some e), last := e.index }

/-- `st-truncate-after`, `lib/acr_raft.aln:226`. -/
def stTruncAfter (m : Mem) (k : Nat) : Mem := { m with log := dropRange m.log (k + 1) m.last, last := k }

/-- `merge-contiguous`, `lib/acr_raft.aln:361`. -/
def merge : Mem -> List Entry -> Nat -> Option (Prod Mem Nat)
  | m, [], exp => some (m, exp - 1)
  | m, e :: es, exp =>
    if Not (e.index = exp) then none
    else if e.index < m.snap then merge m es (exp + 1)
    else if e.index = m.snap then (if e.term = m.snapTerm then merge m es (exp + 1) else none)
    else if m.last + 1 < e.index then none
    else if e.index = m.last + 1 then merge (stAppend m e) es (exp + 1)
    else if termAt m e.index = some e.term then merge m es (exp + 1)
    else if e.index <= m.commit then none
    else merge (stAppend (stTruncAfter m (e.index - 1)) e) es (exp + 1)

/-- `first-conflict`, `lib/acr_raft.aln:887`: first overwritten retained index, `0` if none. -/
def firstConflict (old : Mem) : List Entry -> Nat
  | [] => 0
  | e :: es =>
    if old.last < e.index then 0
    else if old.snap < e.index /\ Not (termAt old e.index = some e.term) then e.index
    else firstConflict old es

/-- `log-range` over `[lo, hi]`. -/
def logRange (L : Nat -> Option Entry) (lo hi : Nat) : List Entry := collect L lo (hi + 1 - lo)

/-- WAL records `persist-after-append` (`lib/acr_raft.aln:896`) writes for an accepted batch:
`WAL-TRUNCATE (conflict - 1)` when a conflict exists, then `WAL-APPEND` of `[append-from, new-last]`. -/
def persistRecs (old st1 : Mem) (prev : Nat) (es : List Entry) : List Rec :=
  (if 0 < (if prev < old.last then firstConflict old es else 0)
   then [Rec.trunc ((if prev < old.last then firstConflict old es else 0) - 1)] else []) ++
  (if (if (if 0 < (if prev < old.last then firstConflict old es else 0)
           then (if prev < old.last then firstConflict old es else 0) else old.last + 1) ≤ st1.last
       then logRange st1.log (if 0 < (if prev < old.last then firstConflict old es else 0)
           then (if prev < old.last then firstConflict old es else 0) else old.last + 1) st1.last
       else []) = [] then []
   else [Rec.app (if (if 0 < (if prev < old.last then firstConflict old es else 0)
           then (if prev < old.last then firstConflict old es else 0) else old.last + 1) ≤ st1.last
       then logRange st1.log (if 0 < (if prev < old.last then firstConflict old es else 0)
           then (if prev < old.last then firstConflict old es else 0) else old.last + 1) st1.last
       else [])])

/-- The same records written from a conflict index `c` (`0` = no conflict). -/
def recsFrom (old st1 : Mem) (c : Nat) : List Rec :=
  (if 0 < c then [Rec.trunc (c - 1)] else []) ++
  (if (if (if 0 < c then c else old.last + 1) ≤ st1.last
       then logRange st1.log (if 0 < c then c else old.last + 1) st1.last else []) = [] then []
   else [Rec.app (if (if 0 < c then c else old.last + 1) ≤ st1.last
       then logRange st1.log (if 0 < c then c else old.last + 1) st1.last else [])])

theorem persistRecs_eq (old st1 : Mem) (prev : Nat) (es : List Entry) :
    persistRecs old st1 prev es =
      recsFrom old st1 (if prev < old.last then firstConflict old es else 0) := rfl

/-- The WAL view of an in-memory log (`last-idx = last-index`). -/
def memAcc (m : Mem) (t : Nat) (v : Option Nat) (vs : List Nat) : ReplayAcc := ⟨t, v, vs, m.log, m.last⟩

/-- Consecutive indices starting at `b`. -/
def Contig : Nat → List Entry → Prop
  | _, [] => True
  | b, e :: es => e.index = b ∧ Contig (b + 1) es

theorem Contig_le (es : List Entry) : ∀ b, Contig b es → ∀ e ∈ es, b ≤ e.index := by
  induction es with
  | nil => intro b _ e he; simp at he
  | cons x xs ih =>
    intro b h e he
    rcases List.mem_cons.mp he with he | he
    · subst he; have := h.1; omega
    · have := ih (b + 1) h.2 e he; omega

theorem maxIdx_contig (es : List Entry) : ∀ h b, Contig b es → h + 1 = b → maxIdx h es = h + es.length := by
  induction es with
  | nil => intro h b _ _; simp [maxIdx]
  | cons e es ih =>
    intro h b hc hb; simp only [maxIdx, List.length_cons]
    rw [show max h e.index = e.index by have := hc.1; omega,
      ih e.index (b + 1) hc.2 (by have := hc.1; omega)]
    have := hc.1; omega

theorem collect_putAll_contig (es : List Entry) :
    ∀ (L : Nat → Option Entry) i, Contig i es → collect (putAll L es) i es.length = es := by
  induction es with
  | nil => intros; rfl
  | cons e es ih =>
    intro L i hc; simp only [List.length_cons, collect, putAll]
    have hu : putAll (upd L e.index (some e)) es i = some e := by
      rw [putAll_untouched es _ i (fun x hx => by have := Contig_le es (i + 1) hc.2 x hx; omega),
        hc.1, upd_same]
    rw [hu, ih _ (i + 1) hc.2] <;> rfl

theorem merge_contig (es : List Entry) : ∀ m exp r, merge m es exp = some r → Contig exp es := by
  induction es with
  | nil => intros; trivial
  | cons e es ih =>
    intro m exp r h; simp only [merge] at h
    by_cases h1 : e.index ≠ exp
    · simp [h1] at h
    · have he : e.index = exp := Classical.byContradiction h1
      refine ⟨he, ?_⟩
      grind

/-- Once the batch reaches `last-index + 1`, `merge-contiguous` only appends. -/
theorem append_phase (es : List Entry) :
    ∀ (m : Mem) exp, m.last + 1 = exp → m.snap ≤ m.last → Contig exp es →
      merge m es exp = some ({ m with log := putAll m.log es, last := maxIdx m.last es },
        exp + es.length - 1) := by
  induction es with
  | nil => intro m exp _ _ _; simp only [merge, putAll, maxIdx, List.length_nil, Nat.add_zero]
  | cons e es ih =>
    intro m exp h1 h2 hc; have he : e.index = exp := hc.1; simp only [merge]
    rw [ih (stAppend m e) (exp + 1) (by simp [stAppend]; omega) (by simp [stAppend]; omega) hc.2]
    simp only [stAppend, putAll, maxIdx, List.length_cons] <;> grind

theorem firstConflict_tail (old : Mem) (e : Entry) (es : List Entry) (h1 : ¬ old.last < e.index)
    (h2 : ¬ (old.snap < e.index ∧ termAt old e.index ≠ some e.term)) :
    firstConflict old (e :: es) = firstConflict old es := by
  simp only [firstConflict, h1, h2, ↓reduceIte]

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

theorem recsFrom_zero (old st1 : Mem) (w : List Entry) (hle : old.last + 1 ≤ st1.last)
    (hw : logRange st1.log (old.last + 1) st1.last = w) (hne : w ≠ []) :
    recsFrom old st1 0 = [Rec.app w] := by simp_all [recsFrom]

theorem recsFrom_pos (old st1 : Mem) (c : Nat) (w : List Entry) (hc : 0 < c) (hle : c ≤ st1.last)
    (hw : logRange st1.log c st1.last = w) (hne : w ≠ []) :
    recsFrom old st1 c = [Rec.trunc (c - 1), Rec.app w] := by simp_all [recsFrom]

theorem logRange_contig (L : Nat → Option Entry) (e : Entry) (es : List Entry)
    (hc : Contig e.index (e :: es)) :
    logRange (putAll L (e :: es)) e.index (e.index + es.length) = e :: es := by
  simp only [logRange]
  rw [show e.index + es.length + 1 - e.index = (e :: es).length by simp; omega]
  exact collect_putAll_contig (e :: es) L e.index hc

/-- **Wave 12C `first-conflict` persistence is exact.** For every batch that `merge-contiguous`
accepts, replaying the records `persist-after-append` writes (`WAL-TRUNCATE (conflict - 1)` when
`first-conflict` finds an overwritten index, then `WAL-APPEND [append-from, new-last]`) on top of the
old durable log yields exactly the new in-memory log and `last-index`. -/
theorem firstConflict_persist_exact (old : Mem) (hsl : old.snap ≤ old.last) (t : Nat)
    (v : Option Nat) (vs : List Nat) (es : List Entry) :
    ∀ exp st1 ln, merge old es exp = some (st1, ln) →
      ((recsFrom old st1 (firstConflict old es)).foldl applyRec (memAcc old t v vs)).log = st1.log ∧
      ((recsFrom old st1 (firstConflict old es)).foldl applyRec (memAcc old t v vs)).hi = st1.last := by
  induction es with
  | nil =>
    intro exp st1 ln h
    obtain ⟨rfl, -⟩ := h
    have : ¬ old.last + 1 ≤ old.last := by omega
    simp [recsFrom, firstConflict, this, memAcc]
  | cons e es ih =>
    intro exp st1 ln h; have hc := merge_contig (e :: es) old exp (st1, ln) h
    have he : e.index = exp := hc.1
    have hc' : Contig e.index (e :: es) := by rw [he]; exact hc
    have hml := maxIdx_contig es e.index (exp + 1) hc.2 (by omega)
    simp only [merge] at h
    have c1 : (e.index ≠ exp) = False := by simp [he]
    simp only [c1, reduceIte] at h; by_cases ha : e.index < old.snap
    · simp only [ha, ↓reduceIte] at h
      rw [firstConflict_tail old e es (by omega) (by omega)] <;> grind
    . simp only [ha, reduceIte] at h; by_cases hb : e.index = old.snap
      . simp only [hb, reduceIte] at h; split at h
        · rw [firstConflict_tail old e es (by omega) (by omega)]
          exact ih _ _ _ h
        · cases h
      . simp only [hb, reduceIte] at h; by_cases hcc : old.last + 1 < e.index
        · simp [hcc] at h
        . simp only [hcc, reduceIte] at h; by_cases hd : e.index = old.last + 1
          · -- tail extension: no conflict, append everything
            simp only [hd, ↓reduceIte] at h
            rw [append_phase es (stAppend old e) (exp + 1) (by simp [stAppend]; omega)
              (by simp [stAppend]; omega) hc.2] at h
            simp only [Option.some.injEq, Prod.mk.injEq] at h
            obtain ⟨hst, -⟩ := h
            have hlog : st1.log = putAll old.log (e :: es) := by rw [← hst]; rfl
            have hlast : st1.last = e.index + es.length := by rw [← hst]; exact hml
            have hfc : firstConflict old (e :: es) = 0 := by simp [firstConflict]; omega
            rw [hfc, recsFrom_zero old st1 (e :: es) (by omega)
              (by rw [hlog, hlast, ← hd]; exact logRange_contig old.log e es hc') (by simp)]
            simp only [List.foldl, applyRec, memAcc]
            refine ⟨hlog.symm, ?_⟩
            rw [hlast]; simp only [maxIdx]; rw [show max old.last e.index = e.index by omega, hml]
          . simp only [hd, reduceIte] at h; by_cases he2 : termAt old e.index = some e.term
            · simp only [he2, ↓reduceIte] at h
              rw [firstConflict_tail old e es (by omega) (by simp [he2])] <;> grind
            . simp only [he2, reduceIte] at h; by_cases hf : e.index <= old.commit
              · simp [hf] at h
              · -- conflict: truncate after index - 1, then append everything
                simp only [hf, ↓reduceIte] at h
                rw [append_phase es (stAppend (stTruncAfter old (e.index - 1)) e) (exp + 1)
                  (by simp [stAppend]; omega) (by simp [stAppend, stTruncAfter]; omega) hc.2] at h
                simp only [Option.some.injEq, Prod.mk.injEq] at h
                obtain ⟨hst, -⟩ := h
                have hlog : st1.log = putAll (dropRange old.log (e.index - 1 + 1) old.last) (e :: es) := by
                  rw [← hst]; rfl
                have hlast : st1.last = e.index + es.length := by rw [← hst]; exact hml
                have hfc : firstConflict old (e :: es) = e.index := by
                  simp only [firstConflict] <;> grind
                rw [hfc, recsFrom_pos old st1 e.index (e :: es) (by omega) (by omega)
                  (by rw [hlog, hlast]; exact logRange_contig _ e es hc') (by simp)]
                simp only [List.foldl, applyRec, memAcc]
                rw [hlast]; simp only [maxIdx] <;> simp_all

/-- The `prev-index < old-last` guard of `persist-after-append` never hides a conflict: for an
accepted batch it equals `first-conflict` itself. -/
theorem conflict_guard_exact (old : Mem) (es : List Entry) (p : Nat) (r : Mem × Nat) (h : merge old es (p + 1) = some r) :
    (if p < old.last then firstConflict old es else 0) = firstConflict old es := by
  by_cases hp : p < old.last
  · simp [hp]
  · simp only [hp, ↓reduceIte]
    cases es with
    | nil => rfl
    | cons e es =>
      have := (merge_contig (e :: es) old (p + 1) r h).1; simp [firstConflict]; omega

/-- **`persist-after-append` keeps `wal.bin` equal to the in-memory log.** -/
theorem persist_after_append_exact (old : Mem) (hsl : old.snap ≤ old.last) (t : Nat)
    (v : Option Nat) (vs : List Nat) (es : List Entry) (prev : Nat) (st1 : Mem) (ln : Nat)
    (h : merge old es (prev + 1) = some (st1, ln)) :
    ((persistRecs old st1 prev es).foldl applyRec (memAcc old t v vs)).log = st1.log ∧
    ((persistRecs old st1 prev es).foldl applyRec (memAcc old t v vs)).hi = st1.last := by
  rw [persistRecs_eq, conflict_guard_exact old es prev _ h]
  exact firstConflict_persist_exact old hsl t v vs es _ _ _ h

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- The shape of an accepted batch with a conflict at `c = first-conflict`: the old log is cut at
`c` and a contiguous non-empty suffix from `c` is appended. -/
theorem merge_conflict_shape (old : Mem) (hsl : old.snap ≤ old.last) (es : List Entry) :
    ∀ exp st1 ln, merge old es exp = some (st1, ln) → 0 < firstConflict old es →
      ∃ esc : List Entry, esc ≠ [] ∧ Contig (firstConflict old es) esc ∧
        firstConflict old es ≤ old.last ∧
        st1.log = putAll (dropRange old.log (firstConflict old es) old.last) esc ∧
        st1.last = firstConflict old es + esc.length - 1 := by
  induction es with
  | nil => intro exp st1 ln _ h; simp [firstConflict] at h
  | cons e es ih =>
    intro exp st1 ln h hpos; have hc := merge_contig (e :: es) old exp (st1, ln) h
    have he : e.index = exp := hc.1
    have hc' : Contig e.index (e :: es) := by rw [he]; exact hc
    have hml := maxIdx_contig es e.index (exp + 1) hc.2 (by omega)
    simp only [merge] at h
    have c1 : (e.index ≠ exp) = False := by simp [he]
    simp only [c1, reduceIte] at h; by_cases ha : e.index < old.snap
    · simp only [ha, ↓reduceIte] at h
      rw [firstConflict_tail old e es (by omega) (by omega)] at hpos ⊢
      exact ih _ _ _ h hpos
    . simp only [ha, reduceIte] at h; by_cases hb : e.index = old.snap
      . simp only [hb, reduceIte] at h; split at h
        · rw [firstConflict_tail old e es (by omega) (by omega)] at hpos ⊢
          exact ih _ _ _ h hpos
        · cases h
      . simp only [hb, reduceIte] at h; by_cases hcc : old.last + 1 < e.index
        · simp [hcc] at h
        . simp only [hcc, reduceIte] at h; by_cases hd : e.index = old.last + 1
          · have : firstConflict old (e :: es) = 0 := by simp [firstConflict]; omega
            omega
          . simp only [hd, reduceIte] at h; by_cases he2 : termAt old e.index = some e.term
            · simp only [he2, ↓reduceIte] at h
              rw [firstConflict_tail old e es (by omega) (by simp [he2])] at hpos ⊢
              exact ih _ _ _ h hpos
            . simp only [he2, reduceIte] at h; by_cases hf : e.index <= old.commit
              · simp [hf] at h
              · simp only [hf, ↓reduceIte] at h
                rw [append_phase es (stAppend (stTruncAfter old (e.index - 1)) e) (exp + 1)
                  (by simp [stAppend]; omega) (by simp [stAppend, stTruncAfter]; omega) hc.2] at h
                simp only [Option.some.injEq, Prod.mk.injEq] at h
                obtain ⟨hst, -⟩ := h
                have hfc : firstConflict old (e :: es) = e.index := by
                  simp only [firstConflict]
                  have h1 : ¬ old.last < e.index := by omega
                  simp [h1, show old.snap < e.index by omega, he2]
                rw [hfc]
                refine ⟨e :: es, by simp, hc', by omega, ?_, ?_⟩
                · rw [← hst, show e.index = e.index - 1 + 1 by omega]; rfl
                · rw [← hst]; simp only [stAppend]; rw [hml]; simp

theorem firstConflict_ge (old : Mem) (es : List Entry) :
    ∀ b, Contig b es → 0 < firstConflict old es → b ≤ firstConflict old es := by
  induction es with
  | nil => intro b _ h; simp [firstConflict] at h
  | cons e es ih =>
    intro b hc h
    simp only [firstConflict] at h ⊢
    split
    · simp_all
    · split
      · have := hc.1; omega
      . rename_i h1 h2; simp only [h1, h2, reduceIte] at h; have := ih (b + 1) hc.2 h; omega

theorem putAll_append (L : Nat → Option Entry) (l1 l2 : List Entry) :
    putAll L (l1 ++ l2) = putAll (putAll L l1) l2 := by
  induction l1 generalizing L with
  | nil => rfl
  | cons e es ih => exact ih _

theorem maxIdx_append (h : Nat) (l1 l2 : List Entry) : maxIdx h (l1 ++ l2) = maxIdx (maxIdx h l1) l2 := by
  induction l1 generalizing h with
  | nil => rfl
  | cons e es ih => exact ih _

theorem maxIdx_le (l : List Entry) : ∀ h b, h ≤ b → (∀ e ∈ l, e.index ≤ b) → maxIdx h l ≤ b := by
  induction l with
  | nil => intro h b hb _; exact hb
  | cons e es ih =>
    intro h b hb hl
    exact ih _ _ (by have := hl e (List.mem_cons_self ..); omega)
      (fun x hx => hl x (List.mem_cons_of_mem e hx))

/-- Pointwise effect of replaying a collected range. -/
theorem putAll_collect (L D : Nat → Option Entry) (hL : IdxOk L) (k : Nat) :
    ∀ lo j, putAll D (collect L lo k) j =
      if lo ≤ j ∧ j < lo + k ∧ L j ≠ none then L j else D j := by
  induction k generalizing D with
  | zero => intro lo j; simp [collect, putAll]; omega
  | succ k ih =>
    intro lo j; simp only [collect]
    cases hlo : L lo with
    | none => grind
    | some e =>
      have hei := hL lo e hlo; simp only [List.singleton_append, putAll]; rw [ih _ (lo + 1) j]
      by_cases hj : j = lo
      . subst hj; simp [hlo, upd, hei]
      · rw [upd_other _ _ _ _ (by omega)]
        grind

/-- The pre-Wave 12C persistence (`naive`): truncate after `prev-index`, then append the whole
shipped range `[prev-index + 1, new-last]`. -/
def naiveRecs (st1 : Mem) (prev : Nat) : List Rec :=
  [Rec.trunc prev] ++
    (if logRange st1.log (prev + 1) st1.last = [] then [] else [Rec.app (logRange st1.log (prev + 1) st1.last)])

/-- **Prefix/suffix equivalence of `first-conflict` truncation.** When a batch overwrites a
retained entry, truncating only at `conflict - 1` and appending the suffix from `conflict` replays
to exactly the same log and `last-index` as truncating at `prev-index` and re-appending the whole
batch: the matching prefix `[prev-index + 1, conflict - 1]` is identical either way. -/
theorem firstConflict_eq_naive (old : Mem) (hsl : old.snap ≤ old.last) (hid : IdxOk old.log)
    (t : Nat) (v : Option Nat) (vs : List Nat) (es : List Entry)
    (prev : Nat) (st1 : Mem) (ln : Nat) (h : merge old es (prev + 1) = some (st1, ln))
    (hpos : 0 < firstConflict old es) :
    ((naiveRecs st1 prev).foldl applyRec (memAcc old t v vs)).log =
      ((persistRecs old st1 prev es).foldl applyRec (memAcc old t v vs)).log ∧
    ((naiveRecs st1 prev).foldl applyRec (memAcc old t v vs)).hi =
      ((persistRecs old st1 prev es).foldl applyRec (memAcc old t v vs)).hi := by
  obtain ⟨hl, hh⟩ := persist_after_append_exact old hsl t v vs es prev st1 ln h
  rw [hl, hh]
  obtain ⟨esc, hne, hcc, hcl, hlog, hlast⟩ := merge_conflict_shape old hsl es _ _ _ h hpos
  generalize hcv : firstConflict old es = c at *
  have hge : prev + 1 ≤ c := by
    rw [← hcv]; exact firstConflict_ge old es (prev + 1) (merge_contig es old (prev + 1) _ h)
      (by rw [hcv]; exact hpos)
  obtain ⟨e0, es0, rfl⟩ : ∃ e0 es0, esc = e0 :: es0 := by
    cases esc with
    | nil => exact absurd rfl hne
    | cons a b => exact ⟨a, b, rfl⟩
  have hcl0 : st1.last = c + es0.length := by rw [hlast]; simp
  have hesc_ge := Contig_le (e0 :: es0) c hcc
  have hD : ∀ j, j < c → st1.log j = old.log j := by
    intro j hj
    rw [hlog, putAll_untouched _ _ j (fun x hx => by have := hesc_ge x hx; omega)]
    simp only [dropRange]; split
    · omega
    · rfl
  generalize hM : collect old.log (prev + 1) (c - 1 - prev) = M
  have hW : logRange st1.log (prev + 1) st1.last = M ++ (e0 :: es0) := by
    simp only [logRange]
    rw [show st1.last + 1 - (prev + 1) = (c - 1 - prev) + (e0 :: es0).length by
      rw [hcl0]; simp; omega, collect_split, show prev + 1 + (c - 1 - prev) = c by omega]
    rw [← hM, collect_congr st1.log old.log _ _ (fun j _ h2 => hD j (by omega))]
    rw [hlog]; exact congrArg _ (collect_putAll_contig _ _ c hcc)
  simp only [naiveRecs, hW, List.append_eq_nil_iff, reduceCtorEq, and_false, ↓reduceIte,
    List.singleton_append, List.foldl, applyRec, memAcc]
  constructor
  . rw [putAll_append, hlog]; congr 1; funext j; rw [<- hM, putAll_collect old.log _ hid]
    by_cases hj : prev + 1 ≤ j ∧ j < prev + 1 + (c - 1 - prev) ∧ old.log j ≠ none
    · rw [ite_eq_left hj]; simp only [dropRange]
      rw [ite_eq_right (by have := hj.2.1; omega)]
    . rw [ite_eq_right hj]; simp only [dropRange]; by_cases h1 : prev + 1 <= j /\ j <= old.last
      . rw [ite_eq_left h1]; by_cases h2 : c <= j /\ j <= old.last
        · rw [ite_eq_left h2]
        · rw [ite_eq_right h2]
          cases hjl : old.log j with
          | none => rfl
          | some x =>
            exfalso; apply hj
            refine ⟨h1.1, by omega, by rw [hjl]; simp⟩
      · rw [ite_eq_right h1, ite_eq_right (by omega)]
  · rw [maxIdx_append, show min prev old.last = prev by omega]
    have hMle : maxIdx prev M ≤ c := by
      apply maxIdx_le _ _ _ (by omega)
      intro x hx; rw [<- hM] at hx
      obtain ⟨j, h1, h2, h3⟩ := mem_collect old.log _ _ x hx
      have := hid j x h3; omega
    rw [hcl0]; simp only [maxIdx]
    rw [show max (maxIdx prev M) e0.index = c by have := hcc.1; omega,
      maxIdx_contig es0 c (c + 1) hcc.2 rfl]

end Rwl2WalRecovery

/-! ## Section 2: `SingleServerMembership` (Raft §6 single-server changes, `lib/acr_raft.aln`) -/

namespace SingleServerMembership
open RaftWalMembershipSafety

/-- `count-votes-voters` (`lib/acr_raft_wire.aln:189`) / `count-replicated-voters` (`:174`):
members of `C` in the quorum `q`. -/
def votesIn (C : List Nat) (q : Nat -> Bool) : Nat := (C.filter q).length

/-- `raft-majority` (`lib/acr_raft.aln:175`): strict majority of a non-empty voter list. -/
def Maj (C : List Nat) (q : Nat → Bool) : Prop := 0 < C.length ∧ C.length < 2 * votesIn C q

/-- Constructive pigeonhole: two quorums whose sizes inside `C` sum past `|C|` share a member. -/
theorem overlap (C : List Nat) (q q' : Nat → Bool) (h : C.length < votesIn C q + votesIn C q') :
    ∃ v, v ∈ C ∧ q v = true ∧ q' v = true := by
  induction C with
  | nil => simp [votesIn] at h
  | cons x xs ih =>
    by_cases hq : q x = true
    · by_cases hq' : q' x = true
      · exact ⟨x, List.mem_cons_self .., hq, hq'⟩
      · have hq'f : q' x = false := by simpa using hq'
        have : xs.length < votesIn xs q + votesIn xs q' := by
          simp [votesIn, hq, hq'f] at h ⊢; omega
        simp_all
    · have hqf : q x = false := by simpa using hq
      have : xs.length < votesIn xs q + votesIn xs q' := by
        have h3 : votesIn (x :: xs) q' ≤ votesIn xs q' + 1 := by
          simp only [votesIn, List.filter_cons]; split <;> simp
        simp [votesIn, List.filter_cons, hqf] at h h3 ⊢; omega
      simp_all

theorem votesIn_vAdd (C : List Nat) (x : Nat) (q : Nat → Bool) (hx : x ∉ C) :
    votesIn (vAdd C x) q = votesIn C q + (if q x then 1 else 0) := by
  induction C with
  | nil => simp [vAdd, votesIn, List.filter_cons]; split <;> simp
  | cons v vs ih =>
    have h1 : v ≠ x := fun h => hx (by simp [h])
    have hx' : x ∉ vs := fun h => hx (by simp [h])
    by_cases h2 : x < v
    · simp only [vAdd, h1, h2, ↓reduceIte]
      simp only [votesIn, List.filter_cons] <;> grind
    . simp only [vAdd, h1, h2, reduceIte]; have := ih hx'
      simp only [votesIn, List.filter_cons] at this ⊢
      split <;> simp [this] <;> omega

theorem votesIn_vRem (C : List Nat) (x : Nat) (q : Nat → Bool) (hx : x ∈ C) :
    votesIn C q = votesIn (vRem C x) q + (if q x then 1 else 0) := by
  induction C with
  | nil => simp at hx
  | cons v vs ih =>
    by_cases h1 : v = x
    · subst h1; simp only [vRem, ↓reduceIte, votesIn, List.filter_cons]
      split <;> simp
    · have hx' : x ∈ vs := by
        grind
      simp only [vRem, h1, reduceIte]; have := ih hx'
      simp only [votesIn, List.filter_cons] at this ⊢
      split <;> simp [this] <;> omega

/-- **Single-server addition: quorum intersection.** For any duplicate-free voter list `C` and a
new server `x`, every majority of `C` and every majority of `voters-add C x` share a voter of `C`. -/
theorem add_quorum_intersect (C : List Nat) (x : Nat) (hx : x ∉ C) (q q' : Nat → Bool)
    (hq : Maj C q) (hq' : Maj (vAdd C x) q') :
    ∃ v, v ∈ C ∧ v ∈ vAdd C x ∧ q v = true ∧ q' v = true := by
  have hl := length_vAdd C x hx; have hv := votesIn_vAdd C x q' hx
  have : C.length < votesIn C q + votesIn C q' := by
    obtain ⟨_, h1⟩ := hq; obtain ⟨_, h2⟩ := hq'
    grind
  obtain ⟨v, hvC, h1, h2⟩ := overlap C q q' this
  exact ⟨v, hvC, (mem_vAdd C x v).mpr (Or.inr hvC), h1, h2⟩

/-- **Single-server removal: quorum intersection.** For any duplicate-free voter list `C` with at
least two voters and a member `x`, every majority of `C` and every majority of `voters-rem C x`
share a voter that stays in the new configuration. -/
theorem rem_quorum_intersect (C : List Nat) (hnd : C.Nodup) (x : Nat) (hx : x ∈ C)
    (q q' : Nat → Bool) (hq : Maj C q) (hq' : Maj (vRem C x) q') :
    ∃ v, v ∈ C ∧ v ∈ vRem C x ∧ q v = true ∧ q' v = true := by
  have hl := length_vRem C x hx; have hv := votesIn_vRem C x q hx
  have : (vRem C x).length < votesIn (vRem C x) q + votesIn (vRem C x) q' := by
    obtain ⟨_, h1⟩ := hq; obtain ⟨_, h2⟩ := hq'
    grind
  obtain ⟨v, hvC, h1, h2⟩ := overlap (vRem C x) q q' this
  exact ⟨v, ((mem_vRem C x v hnd).mp hvC).2, hvC, h1, h2⟩

/-- One Raft §6 single-server configuration step: add a non-member, or remove a member while at
least two voters remain (the `handle-config-write` guards). -/
def Step1 (C C' : List Nat) : Prop :=
  (∃ x, x ∉ C ∧ C' = vAdd C x) ∨ (∃ x, x ∈ C ∧ 2 ≤ C.length ∧ C' = vRem C x)

/-- **Single-step quorum intersection theorem.** Across any single-server change, every majority
of the old configuration and every majority of the new one intersect. -/
theorem single_step_quorum_intersect (C C' : List Nat) (hnd : C.Nodup) (hs : Step1 C C')
    (q q' : Nat → Bool) (hq : Maj C q) (hq' : Maj C' q') :
    ∃ v, v ∈ C ∧ v ∈ C' ∧ q v = true ∧ q' v = true := by
  rcases hs with ⟨x, hx, rfl⟩ | ⟨x, hx, _, rfl⟩
  · exact add_quorum_intersect C x hx q q' hq hq'
  · exact rem_quorum_intersect C hnd x hx q q' hq hq'

/-- The same intersection read from the new configuration's side. -/
theorem single_step_quorum_intersect_symm (C C' : List Nat) (hnd : C.Nodup) (hs : Step1 C C')
    (q q' : Nat → Bool) (hq : Maj C' q) (hq' : Maj C q') :
    ∃ v, v ∈ C' ∧ v ∈ C ∧ q v = true ∧ q' v = true := by
  obtain ⟨v, h1, h2, h3, h4⟩ := single_step_quorum_intersect C C' hnd hs q' q hq' hq
  exact ⟨v, h2, h1, h4, h3⟩

/-- A removal never empties the configuration: `|C'| >= 1`. -/
theorem step_nonempty (C C' : List Nat) (hs : Step1 C C') : 1 ≤ C'.length := by
  rcases hs with ⟨x, hx, rfl⟩ | ⟨x, hx, h2, rfl⟩
  · rw [length_vAdd C x hx]; omega
  · have := length_vRem C x hx; omega

/-- A single step preserves duplicate freedom. -/
theorem step_nodup (C C' : List Nat) (hnd : C.Nodup) (hs : Step1 C C') : C'.Nodup := by
  rcases hs with ⟨x, hx, rfl⟩ | ⟨x, hx, _, rfl⟩
  · exact nodup_vAdd C x hnd hx
  · exact vRem_nodup C x hnd
where
  vRem_nodup (C : List Nat) (x : Nat) (hnd : C.Nodup) : (vRem C x).Nodup := by
    induction C with
    | nil => simp [vRem]
    | cons v vs ih =>
      have hv : v ∉ vs := (List.nodup_cons.mp hnd).1
      have hnd' : vs.Nodup := (List.nodup_cons.mp hnd).2
      by_cases h1 : v = x
      · simp only [vRem, h1, ↓reduceIte]; exact hnd'
      · simp only [vRem, h1, ↓reduceIte]
        refine List.nodup_cons.mpr ⟨fun hm => hv ((mem_vRem vs x v hnd').mp hm).2, ih hnd'⟩

end SingleServerMembership

namespace SingleServerMembership
open RaftWalMembershipSafety

/-- `config-cmd-p`, `lib/acr_raft_wire.aln:160`. -/
def isCfg : Cmd -> Bool
  | .cfgAdd _ => true
  | .cfgRem _ => true
  | _ => false

/-- `apply-cfg-cmd`, `lib/acr_raft_wire.aln:164` (malformed node key leaves voters intact). -/
def applyCfgCmd (vs : List Nat) : Cmd -> List Nat
  | .cfgAdd (some n) => vAdd vs n
  | .cfgRem (some n) => vRem vs n
  | _ => vs

/-- `replay-config`, `lib/acr_raft.aln:513`. -/
def replayConfig : List Entry -> List Nat -> Nat -> Prod (List Nat) Nat
  | [], vs, ci => (vs, ci)
  | e :: es, vs, ci =>
    if isCfg e.cmd then replayConfig es (applyCfgCmd vs e.cmd) e.index
    else replayConfig es vs ci

/-- `raft-log-entries`, `lib/acr_raft.aln:209`: retained entries in `(snap, last]`. -/
def entriesOf (m : Rwl2WalRecovery.Mem) : List Entry :=
  Rwl2WalRecovery.collect m.log (m.snap + 1) (m.last - m.snap)

/-- `recompute-config`, `lib/acr_raft.aln:521`. -/
def recomputeConfig (svs : List Nat) (m : Rwl2WalRecovery.Mem) : Prod (List Nat) Nat :=
  replayConfig (entriesOf m) svs 0

/-- `config-after-append`, `lib/acr_raft.aln:875`. `same` is the pointer test
`(eq log (raftnodestate-log old))`. -/
def configAfterAppend (vs : List Nat) (ci : Nat) (svs : List Nat) (same : Bool)
    (old st : Rwl2WalRecovery.Mem) (prev : Nat) (es : List Entry) : List Nat × Nat :=
  if same then (vs, ci)
  else if prev = old.last then replayConfig es vs ci
  else recomputeConfig svs st

theorem replayConfig_append (A B : List Entry) :
    ∀ vs ci, replayConfig (A ++ B) vs ci =
      replayConfig B (replayConfig A vs ci).1 (replayConfig A vs ci).2 := by
  induction A with
  | nil => intro vs ci; rfl
  | cons e es ih =>
    intro vs ci; simp only [List.cons_append, replayConfig]
    split <;> exact ih _ _

/-- A pure tail extension appends the batch to the retained entries. -/
theorem entriesOf_tail (old : Rwl2WalRecovery.Mem) (hsl : old.snap ≤ old.last) (es : List Entry)
    (st1 : Rwl2WalRecovery.Mem) (ln : Nat)
    (h : Rwl2WalRecovery.merge old es (old.last + 1) = some (st1, ln)) :
    entriesOf st1 = entriesOf old ++ es ∧ st1.snap = old.snap := by
  have hc := Rwl2WalRecovery.merge_contig es old (old.last + 1) _ h
  rw [Rwl2WalRecovery.append_phase es old (old.last + 1) rfl hsl hc] at h
  obtain ⟨rfl, -⟩ := h
  refine ⟨?_, rfl⟩
  have hml := Rwl2WalRecovery.maxIdx_contig es old.last (old.last + 1) hc rfl
  have hge := Rwl2WalRecovery.Contig_le es (old.last + 1) hc; simp only [entriesOf]
  rw [hml, show old.last + es.length - old.snap = (old.last - old.snap) + es.length by omega,
    Rwl2WalRecovery.collect_split, show old.snap + 1 + (old.last - old.snap) = old.last + 1 by omega]
  congr 1
  . apply Rwl2WalRecovery.collect_congr; intro j _ h2
    exact Rwl2WalRecovery.putAll_untouched es _ j (fun x hx => by have := hge x hx; omega)
  · exact Rwl2WalRecovery.collect_putAll_contig es old.log (old.last + 1) hc

/-- **Incremental `config-after-append` equals full `recompute-config`.** If the replica's
`(voters, config-index)` is the full recomputation from `snap-voters` over its retained log, then
after any accepted AppendEntries the Wave 12C incremental result (unchanged log, pure-tail replay of
just the batch when `prev-index = old-last`, or the full fallback) is again exactly the full
recomputation over the new log. -/
theorem config_after_append_correct (old st1 : Rwl2WalRecovery.Mem) (hsl : old.snap ≤ old.last)
    (svs vs : List Nat) (ci : Nat) (hinv : (vs, ci) = recomputeConfig svs old) (same : Bool)
    (hsame : same = true → st1.log = old.log ∧ st1.last = old.last ∧ st1.snap = old.snap)
    (prev : Nat) (es : List Entry) (ln : Nat)
    (h : Rwl2WalRecovery.merge old es (prev + 1) = some (st1, ln)) :
    configAfterAppend vs ci svs same old st1 prev es = recomputeConfig svs st1 := by
  unfold configAfterAppend
  cases same with
  | true =>
    obtain ⟨h1, h2, h3⟩ := hsame rfl
    simp only [reduceIte]; rw [hinv]; simp only [recomputeConfig, entriesOf, h1, h2, h3]
  | false =>
    simp only [Bool.false_eq_true, reduceIte]; split
    . rename_i hp; subst hp
      obtain ⟨he, -⟩ := entriesOf_tail old hsl es st1 ln h
      simp only [recomputeConfig, he, replayConfig_append]
      rw [show (replayConfig (entriesOf old) svs 0) = (vs, ci) from hinv.symm]
    · rfl

/-! ### One-uncommitted-configuration gate (`handle-config-write`, `lib/acr_raft.aln:1051`) -/

/-- The leader fields `handle-config-write` reads. `ready` is `raft-read-ready`. -/
structure Ldr where
  voters : List Nat
  ci : Nat
  commit : Nat
  last : Nat
  ready : Bool

/-- The acceptance guard of `handle-config-write`: ReadIndex-ready, no uncommitted configuration
(`config-index <= commit-index`), a well-formed node id, a fresh id for `cfg-add`, and a member for
`cfg-rem` that leaves at least one voter. -/
def gateOk (ld : Ldr) (c : Cmd) : Bool :=
  ld.ready && decide (ld.ci ≤ ld.commit) &&
  (match c with
   | .cfgAdd (some n) => !vHas ld.voters n
   | .cfgRem (some n) => vHas ld.voters n && decide (1 < ld.voters.length)
   | _ => false)

/-- An accepted change appends the config entry at `last-index + 1` and switches the leader to the
new voters at once (`config-index = idx`). -/
def configWrite (ld : Ldr) (c : Cmd) : Option Ldr :=
  if gateOk ld c then some ⟨applyCfgCmd ld.voters c, ld.last + 1, ld.commit, ld.last + 1, ld.ready⟩
  else none

/-- **Every accepted change is a single-server step.** -/
theorem configWrite_single_step (ld ld' : Ldr) (c : Cmd) (h : configWrite ld c = some ld') :
    Step1 ld.voters ld'.voters := by
  unfold configWrite at h; split at h
  . rename_i hg; simp only [Option.some.injEq] at h; subst h; unfold gateOk at hg
    cases c with
    | cfgAdd n =>
      cases n with
      | none => simp at hg
      | some n =>
        left; refine ⟨n, ?_, rfl⟩
        simp only [Bool.and_eq_true, Bool.not_eq_true'] at hg
        intro hm; rw [(vHas_iff _ _).mpr hm] at hg; simp at hg
    | cfgRem n =>
      cases n with
      | none => simp at hg
      | some n =>
        right; simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
        exact ⟨n, (vHas_iff _ _).mp hg.2.1, by omega, rfl⟩
    | put _ _ => simp at hg
    | del _ => simp at hg
    | cas _ _ _ => simp at hg
    | noop => simp at hg
  · cases h

/-- **The gate admits one uncommitted configuration at a time.** Right after an accepted change
(whose entry is not yet committed), every further membership change is rejected until
`commit-index` reaches the new `config-index`. -/
theorem configWrite_blocks_second (ld ld' : Ldr) (c c' : Cmd) (hcl : ld.commit ≤ ld.last)
    (h : configWrite ld c = some ld') : configWrite ld' c' = none := by
  unfold configWrite at h; split at h
  . simp only [Option.some.injEq] at h; subst h; unfold configWrite gateOk
    have : ¬ ld.last + 1 ≤ ld.commit := by omega
    simp [this]
  · cases h

/-- **Gate plus intersection.** Any configuration the leader adopts and the committed one it
replaces have intersecting majorities. -/
theorem configWrite_quorum_intersect (ld ld' : Ldr) (c : Cmd) (hnd : ld.voters.Nodup)
    (h : configWrite ld c = some ld') (q q' : Nat → Bool) (hq : Maj ld.voters q)
    (hq' : Maj ld'.voters q') :
    ∃ v, v ∈ ld.voters ∧ v ∈ ld'.voters ∧ q v = true ∧ q' v = true :=
  single_step_quorum_intersect _ _ hnd (configWrite_single_step ld ld' c h) q q' hq hq'

/-- The mutation: `handle-config-write` without the `config-index > commit-index` rejection. -/
def gateOkNoPending (ld : Ldr) (c : Cmd) : Bool :=
  ld.ready &&
  (match c with
   | .cfgAdd (some n) => !vHas ld.voters n
   | .cfgRem (some n) => vHas ld.voters n && decide (1 < ld.voters.length)
   | _ => false)

/-- `configWrite` with the mutated gate. -/
def configWriteNoPending (ld : Ldr) (c : Cmd) : Option Ldr :=
  if gateOkNoPending ld c then some ⟨applyCfgCmd ld.voters c, ld.last + 1, ld.commit, ld.last + 1, ld.ready⟩
  else none

/-- **Two-simultaneous-change counterexample.** Adding two servers to `{0, 1, 2}` without an
intervening commit yields `{0, 1, 2, 3, 4}`; `{0, 1}` is a majority of the old configuration and
`{2, 3, 4}` a majority of the new one, and they are disjoint (split brain). -/
theorem two_change_split_brain :
    Maj [0, 1, 2] (fun v => decide (v ∈ [0, 1])) ∧
    Maj (vAdd (vAdd [0, 1, 2] 3) 4) (fun v => decide (v ∈ [2, 3, 4])) ∧
    (∀ v, ¬ (decide (v ∈ [0, 1]) = true ∧ decide (v ∈ [2, 3, 4]) = true)) := by
  refine ⟨by unfold Maj; decide, by unfold Maj; decide, ?_⟩
  simp

/-- The same split brain for two removals: `{0, 1, 2, 3, 4}` to `{0, 1, 2}`. -/
theorem two_removal_split_brain :
    Maj [0, 1, 2, 3, 4] (fun v => decide (v ∈ [2, 3, 4])) ∧
    Maj (vRem (vRem [0, 1, 2, 3, 4] 3) 4) (fun v => decide (v ∈ [0, 1])) ∧
    (∀ v, ¬ (decide (v ∈ [2, 3, 4]) = true ∧ decide (v ∈ [0, 1]) = true)) := by
  refine ⟨by unfold Maj; decide, by unfold Maj; decide, ?_⟩
  simp

/-- **The gate is necessary.** From a leader of `{0, 1, 2}` with everything committed, the mutated
gate accepts a second addition while the first is uncommitted (the faithful gate rejects it), and
the resulting configuration is two servers away from the committed one, with disjoint majorities. -/
theorem noPending_gate_split_brain :
    let ld : Ldr := ⟨[0, 1, 2], 0, 7, 7, true⟩
    (∃ ld1, configWrite ld (.cfgAdd (some 3)) = some ld1 ∧
      configWrite ld1 (.cfgAdd (some 4)) = none) ∧
    (∃ ld1 ld2, configWriteNoPending ld (.cfgAdd (some 3)) = some ld1 ∧
      configWriteNoPending ld1 (.cfgAdd (some 4)) = some ld2 ∧
      ld2.voters = [0, 1, 2, 3, 4] ∧
      Maj ld.voters (fun v => decide (v ∈ [0, 1])) ∧ Maj ld2.voters (fun v => decide (v ∈ [2, 3, 4]))) := by
  refine ⟨⟨_, rfl, by decide⟩, ⟨_, _, rfl, rfl, by decide, by unfold Maj; decide, by unfold Maj; decide⟩⟩

end SingleServerMembership

namespace SingleServerMembership
open RaftWalMembershipSafety

/-! ### Leader self-removal and the §4.2.3 disruption guard -/

/-- `RaftRole`. -/
inductive Role where
  | follower
  | candidate
  | leader
  deriving DecidableEq, Repr

/-- The replica fields (`RaftNodeState` + `RaftNodeRt`) that the membership and election rules read;
`store` records a disk-backed replica (a non-nil `raftnodert-store`), which uses wider election timers. -/
structure Node where
  nid : Nat
  term : Nat
  role : Role
  vf : Option Nat
  voters : List Nat
  ci : Nat
  commit : Nat
  lastIdx : Nat
  lastTerm : Nat
  idle : Nat
  leaderIdle : Nat
  store : Bool
  deriving DecidableEq, Repr

/-- `min-election-ticks`, `lib/acr_raft_wire.aln:115`. -/
def minElectionTicks : Nat := 6

/-- `min-election-ticks-for`, `lib/acr_raft_wire.aln:118`: the Sec. 4.2.3 lease and minimum
election timeout, 10 ticks for a disk-backed replica and `min-election-ticks` in memory. -/
def minElectionTicksFor (store : Bool) : Nat := if store then 10 else minElectionTicks

/-- `election-stagger-for`, `lib/acr_raft_wire.aln:120`: per-slot election stagger, 4 ticks
for a disk-backed replica and 2 in memory. -/
def electionStaggerFor (store : Bool) : Nat := if store then 4 else 2

/-- The self-removal step of `node-progress` (`lib/acr_raft.aln:1332`): a leader that is no
longer a voter steps down once its removal entry is committed. -/
def stepDownIfRemoved (nd : Node) : Node :=
  if nd.role = .leader /\ vHas nd.voters nd.nid = false /\ nd.ci <= nd.commit then
    { nd with role := .follower }
  else nd

/-- `election-ticks-calc`, `lib/acr_raft_wire.aln:139`. -/
def electionTicks (store : Bool) (nid term n : Nat) : Nat :=
  minElectionTicksFor store +
    electionStaggerFor store * ((nid + 3 * term) % (if 0 < n then n else 1))

/-- `start-election`, `lib/acr_raft.aln:837` (state part). -/
def startElection (nd : Node) : Node :=
  { nd with term := nd.term + 1, role := .candidate, vf := some nd.nid, idle := 0 }

/-- What one tick does. -/
inductive TickOut where
  | heartbeat
  | election
  | quiet
  deriving DecidableEq, Repr

/-- The saturating `leader-idle` increment of `node-tick` (capped at 100). -/
def bumpIdle (x : Nat) : Nat := if x < 100 then x + 1 else 100

/-- `node-tick`, `lib/acr_raft.aln:1409`. -/
def tick (nd : Node) : Prod Node TickOut :=
  match nd.role with
  | .leader =>
    ({ nd with leaderIdle := (if nd.voters.length = 1 /\ vHas nd.voters nd.nid = true then 0
        else bumpIdle nd.leaderIdle) }, .heartbeat)
  | _ =>
    if vHas nd.voters nd.nid = false then
      ({ nd with leaderIdle := bumpIdle nd.leaderIdle }, .quiet)
    else if electionTicks nd.store nd.nid nd.term nd.voters.length <= nd.idle + 1 then
      (startElection { nd with leaderIdle := bumpIdle nd.leaderIdle }, .election)
    else ({ nd with leaderIdle := bumpIdle nd.leaderIdle, idle := nd.idle + 1 }, .quiet)

/-- `reset-leader-contact`, `lib/acr_raft.aln:944`, on an AppendEntries or InstallSnapshot
whose term is current. -/
def resetLeaderContact (nd : Node) : Node := { nd with idle := 0, leaderIdle := 0 }

/-- `raft-log-up-to-date`, `lib/acr_raft.aln:179`. -/
def upToDate (ct ci vt vi : Nat) : Bool :=
  decide (vt < ct) || (decide (ct = vt) && decide (vi <= ci))

/-- `step-down-if-higher`, `lib/acr_raft.aln:265`. -/
def stepDownIfHigher (nd : Node) (t : Nat) : Node :=
  if nd.term < t then { nd with term := t, role := .follower, vf := none } else nd

/-- `raft-request-vote`, `lib/acr_raft.aln:313`. -/
def requestVote (nd : Node) (cand term lastTerm lastIdx : Nat) : Prod Node Bool :=
  if term < nd.term then (nd, false)
  else
    let s1 := stepDownIfHigher nd term
    if (decide (s1.vf = none) || decide (s1.vf = some cand)) &&
        upToDate lastTerm lastIdx s1.lastTerm s1.lastIdx then
      let rl := if cand = nd.nid then s1.role else .follower
      ({ s1 with vf := some cand, role := rl }, true)
    else (s1, false)

/-- The `RpcVoteReq` arm of `node-handle-rpc` (`lib/acr_raft.aln:975`): ignored while
`leader-idle < min-election-ticks-for store`; otherwise answered with `RpcVoteResp`. -/
def onVoteReq (nd : Node) (frm term lastIdx lastTerm : Nat) : Node × Option (Nat × Bool) :=
  if nd.leaderIdle < minElectionTicksFor nd.store then (nd, none)
  else
    ((if (requestVote nd frm term lastTerm lastIdx).2 then
        { (requestVote nd frm term lastTerm lastIdx).1 with idle := 0 }
      else (requestVote nd frm term lastTerm lastIdx).1),
     some ((requestVote nd frm term lastTerm lastIdx).1.term, (requestVote nd frm term lastTerm lastIdx).2))

/-- **A removed leader steps down once its removal commits.** -/
theorem removed_leader_steps_down (nd : Node) (hl : nd.role = .leader)
    (hrm : vHas nd.voters nd.nid = false) (hc : nd.ci ≤ nd.commit) :
    (stepDownIfRemoved nd).role = .follower ∧ (stepDownIfRemoved nd).term = nd.term := by
  simp_all [stepDownIfRemoved]

/-- **A removed leader keeps leading until its own removal entry commits** (Raft §4.2.2: it still
replicates the configuration that excludes it). -/
theorem removed_leader_waits_for_commit (nd : Node) (hc : nd.commit < nd.ci) :
    stepDownIfRemoved nd = nd := by (simp [stepDownIfRemoved] at *; omega)

/-- A voter is never stepped down by the self-removal rule. -/
theorem member_never_self_removed (nd : Node) (hm : vHas nd.voters nd.nid = true) :
    stepDownIfRemoved nd = nd := by simp_all [stepDownIfRemoved]

/-- **Removed nodes stay silent.** A follower or candidate that is not a voter never starts an
election on a tick and keeps its term, role and vote. -/
theorem removed_node_never_campaigns (nd : Node) (hr : nd.role ≠ .leader)
    (hrm : vHas nd.voters nd.nid = false) :
    (tick nd).2 = .quiet ∧ (tick nd).1.term = nd.term ∧ (tick nd).1.role = nd.role ∧
      (tick nd).1.vf = nd.vf := by simp_all [tick]

/-- Election timeouts are at least `min-election-ticks-for store` and at most `n - 1` staggers more:
`[6, 6 + 2 (n - 1)]` ticks in memory and `[10, 10 + 4 (n - 1)]` for a disk-backed replica. -/
theorem election_ticks_bounds (store : Bool) (nid term n : Nat) (hn : 0 < n) :
    minElectionTicksFor store ≤ electionTicks store nid term n ∧
      electionTicks store nid term n ≤ minElectionTicksFor store + electionStaggerFor store * (n - 1) := by
  have := Nat.mod_lt (nid + 3 * term) hn
  cases store <;> simp only [electionTicks, minElectionTicksFor, electionStaggerFor, minElectionTicks, hn,
    Bool.false_eq_true, ↓reduceIte] <;> omega

/-- **§4.2.3 lease guard.** While `leader-idle < min-election-ticks-for store` (6, or 10 for a
disk-backed replica), a `RequestVote` of any term is dropped: no term change, no vote, no reply. -/
theorem lease_guard_rejects (nd : Node) (frm term lastIdx lastTerm : Nat)
    (h : nd.leaderIdle < minElectionTicksFor nd.store) : onVoteReq nd frm term lastIdx lastTerm = (nd, none) := by
  simp_all [onVoteReq]

/-- Past the lease the request is evaluated by `raft-request-vote` and answered. -/
theorem lease_open_evaluates (nd : Node) (frm term lastIdx lastTerm : Nat)
    (h : minElectionTicksFor nd.store ≤ nd.leaderIdle) :
    (onVoteReq nd frm term lastIdx lastTerm).2 =
      some ((requestVote nd frm term lastTerm lastIdx).1.term, (requestVote nd frm term lastTerm lastIdx).2) := by
  grind [minElectionTicksFor, onVoteReq]

/-- A restarted replica (`leader-idle := min-election-ticks-for store`, `node-restart`) can vote at once. -/
theorem restarted_can_vote (nd : Node) (frm term lastIdx lastTerm : Nat) :
    (onVoteReq { nd with leaderIdle := minElectionTicksFor nd.store } frm term lastIdx lastTerm).2 ≠ none := by
  simp [onVoteReq]

/-- Ticks of a follower or candidate. -/
def ticks : Nat → Node → Node
  | 0, nd => nd
  | k + 1, nd => ticks k (tick nd).1

/-- **Leader contact holds the lease** (five ticks in memory, nine for a disk-backed replica). After an
AppendEntries from the current leader, a follower or candidate that ticks `k < min-election-ticks-for store`
more times without new contact has `leader-idle = k`, starts no election, and keeps its term, vote, role
and storage. -/
theorem ticks_after_contact (nd : Node) (hr : nd.role ≠ .leader) (k : Nat) (hk : k < minElectionTicksFor nd.store) :
    (ticks k (resetLeaderContact nd)).leaderIdle = k ∧
    (ticks k (resetLeaderContact nd)).term = nd.term ∧ (ticks k (resetLeaderContact nd)).vf = nd.vf ∧
    (ticks k (resetLeaderContact nd)).role = nd.role ∧ (ticks k (resetLeaderContact nd)).store = nd.store := by
  have key : ∀ j (m : Node), m.role ≠ .leader → m.leaderIdle + j < minElectionTicksFor m.store →
      m.idle ≤ m.leaderIdle →
      (ticks j m).leaderIdle = m.leaderIdle + j ∧
      (ticks j m).term = m.term ∧ (ticks j m).vf = m.vf ∧ (ticks j m).role = m.role ∧
      (ticks j m).store = m.store := by
    intro j
    induction j with
    | zero => intro m _ _ _; simp [ticks]
    | succ j ih =>
      intro m hr hj hi
      have hmin : minElectionTicksFor m.store ≤ 10 := by
        unfold minElectionTicksFor minElectionTicks; split <;> omega
      have hel : minElectionTicksFor m.store ≤ electionTicks m.store m.nid m.term m.voters.length := by
        simp only [electionTicks]; exact Nat.le_add_right _ _
      have hl : bumpIdle m.leaderIdle = m.leaderIdle + 1 := by
        simp only [bumpIdle]; split <;> omega
      have hne : ¬ electionTicks m.store m.nid m.term m.voters.length ≤ m.idle + 1 := by omega
      have ht : ∃ i, i ≤ m.leaderIdle + 1 ∧
          (tick m).1 = { m with leaderIdle := m.leaderIdle + 1, idle := i } := by
        cases hrole : m.role with
        | leader => exact absurd hrole hr
        | follower =>
          by_cases hv : vHas m.voters m.nid = false
          · exact ⟨m.idle, by omega, by simp [tick, hrole, hv, hl]⟩
          · have hv' : vHas m.voters m.nid = true := by simpa using hv
            exact ⟨m.idle + 1, by omega, by simp [tick, hrole, hv', hne, hl]⟩
        | candidate =>
          by_cases hv : vHas m.voters m.nid = false
          · exact ⟨m.idle, by omega, by simp [tick, hrole, hv, hl]⟩
          · have hv' : vHas m.voters m.nid = true := by simpa using hv
            exact ⟨m.idle + 1, by omega, by simp [tick, hrole, hv', hne, hl]⟩
      obtain ⟨i, hi', ht⟩ := ht
      have := ih (tick m).1 (by rw [ht]; exact hr) (by rw [ht]; simp only; omega)
        (by rw [ht]; simp only; omega)
      simp only [ticks]; rw [ht] at this ⊢; simp only at this ⊢
      obtain ⟨a1, a2, a3, a4, a5⟩ := this
      exact ⟨by omega, a2, a3, a4, a5⟩
  have := key k (resetLeaderContact nd) (by simp [resetLeaderContact]; exact hr)
    (by simp [resetLeaderContact]; exact hk) (by simp [resetLeaderContact])
  simpa [resetLeaderContact] using this

/-- **Disruption guard.** A removed or partitioned server that times out and sends `RequestVote`
with any (higher) term to a replica that heard from the leader within its lease (the last five ticks
in memory, nine for a disk-backed replica) changes nothing there: the term and vote stay, and no reply
is sent. -/
theorem disruptive_vote_ignored (nd : Node) (hr : nd.role ≠ .leader) (k : Nat)
    (hk : k < minElectionTicksFor nd.store) (frm term lastIdx lastTerm : Nat) :
    (onVoteReq (ticks k (resetLeaderContact nd)) frm term lastIdx lastTerm).2 = none ∧
    (onVoteReq (ticks k (resetLeaderContact nd)) frm term lastIdx lastTerm).1.term = nd.term ∧
    (onVoteReq (ticks k (resetLeaderContact nd)) frm term lastIdx lastTerm).1.vf = nd.vf := by
  simp_all [lease_guard_rejects, ticks_after_contact]

/-- A granted vote records the candidate and requires a log at least as up to date. -/
theorem requestVote_grant_sound (nd : Node) (cand term lastTerm lastIdx : Nat)
    (h : (requestVote nd cand term lastTerm lastIdx).2 = true) :
    nd.term ≤ term ∧ (requestVote nd cand term lastTerm lastIdx).1.vf = some cand ∧
    upToDate lastTerm lastIdx (stepDownIfHigher nd term).lastTerm (stepDownIfHigher nd term).lastIdx = true := by
  grind [requestVote]

/-- One vote per term: a replica that already voted for another candidate in the request's term
does not grant. -/
theorem requestVote_one_vote (nd : Node) (cand c' term lastTerm lastIdx : Nat)
    (hv : nd.vf = some c') (hne : c' ≠ cand) (ht : term = nd.term) :
    (requestVote nd cand term lastTerm lastIdx).2 = false := by simp_all [requestVote, stepDownIfHigher]

end SingleServerMembership

/-! ## Section 3: `PackedWireAndRef` (`lib/acr_raft_wire.aln`, `lib/acr_ref.aln`, `rt_acr_make_ref`) -/

namespace PackedWireAndRef

/-- `(fxor (fxshl a i) b)` with `b < 2^i` is `a * 2^i + b` (disjoint bits). Alien `fxor` is
bitwise OR (`rt_b_fxor`, `src/xa_air_rt_core.aln`), modeled as `|||`; XOR is `fxxor`. -/
theorem shl_or_eq_add (a i b : Nat) (hb : b < 2 ^ i) : a <<< i ||| b = a * 2 ^ i + b := by
  rw [← Nat.shiftLeft_eq, Nat.shiftLeft_add_eq_or_of_lt hb]

/-- The acceptance bit. -/
def okBit (ok : Bool) : Nat := if ok then 1 else 0

/-- `pack-append`, `lib/acr_raft_wire.aln:23`: `[term:39 | to:10 | from:10 | ok:1]` and
`[match:29 | round:29]`, or `nil` (full-width `RpcAppendResp`) when out of range. -/
def packAppend (frm to term : Int) (ok : Bool) (idx round : Int) : Option (Prod Nat Nat) :=
  if 0 <= frm /\ frm < 1024 /\ 0 <= to /\ to < 1024 /\ 0 <= term /\ term < 549755813888 /\
      0 <= idx /\ idx < 536870912 /\ 0 <= round /\ round < 536870912 then
    some ((term.toNat <<< 21) ||| ((to.toNat <<< 11) ||| ((frm.toNat <<< 1) ||| okBit ok)),
      (idx.toNat <<< 29) ||| round.toNat)
  else none

/-- `packed-from`, `lib/acr_raft_wire.aln:96`. -/
def packedFrom (w : Nat) : Nat := (w >>> 1) &&& 1023
/-- `packed-to`, `lib/acr_raft_wire.aln:98`. -/
def packedTo (w : Nat) : Nat := (w >>> 11) &&& 1023
/-- `packed-term`, `lib/acr_raft_wire.aln:100`. -/
def packedTerm (w : Nat) : Nat := w >>> 21
/-- `packed-ok`, `lib/acr_raft_wire.aln:102`. -/
def packedOk (w : Nat) : Bool := (w &&& 1) == 1
/-- `packed-match`, `lib/acr_raft_wire.aln:104`. -/
def packedMatch (w : Nat) : Nat := w >>> 29
/-- `packed-round`, `lib/acr_raft_wire.aln:106`. -/
def packedRound (w : Nat) : Nat := w &&& 536870911

theorem and_mask (w k : Nat) : w &&& (2 ^ k - 1) = w % 2 ^ k := Nat.and_two_pow_sub_one_eq_mod w k

theorem packedFrom_eq (w : Nat) : packedFrom w = w / 2 % 1024 := by
  simp only [packedFrom, Nat.shiftRight_eq_div_pow]; exact and_mask (w / 2 ^ 1) 10
theorem packedTo_eq (w : Nat) : packedTo w = w / 2048 % 1024 := by grind [packedTo]
theorem packedTerm_eq (w : Nat) : packedTerm w = w / 2097152 := by
  simp [packedTerm, Nat.shiftRight_eq_div_pow]
theorem packedOk_eq (w : Nat) : packedOk w = (w % 2 == 1) := by simp [packedOk]
theorem packedMatch_eq (w : Nat) : packedMatch w = w / 536870912 := by
  simp [packedMatch, Nat.shiftRight_eq_div_pow]
theorem packedRound_eq (w : Nat) : packedRound w = w % 536870912 := by grind [packedRound]

/-- The packed words in arithmetic form. -/
theorem pack_words (frm to term : Nat) (ok : Bool) (idx round : Nat) (hf : frm < 1024)
    (ht : to < 1024) (hr : round < 536870912) :
    (term <<< 21) ||| ((to <<< 11) ||| ((frm <<< 1) ||| okBit ok)) =
      term * 2097152 + to * 2048 + frm * 2 + okBit ok ∧
    (idx <<< 29) ||| round = idx * 536870912 + round := by
  have hok : okBit ok < 2 := by unfold okBit; split <;> omega
  have e1 : (frm <<< 1) ||| okBit ok = frm * 2 + okBit ok := shl_or_eq_add frm 1 _ (by simpa using hok)
  have e2 : (to <<< 11) ||| (frm * 2 + okBit ok) = to * 2048 + (frm * 2 + okBit ok) :=
    shl_or_eq_add to 11 _ (by simp; omega)
  have e3 : (term <<< 21) ||| (to * 2048 + (frm * 2 + okBit ok)) =
      term * 2097152 + (to * 2048 + (frm * 2 + okBit ok)) := shl_or_eq_add term 21 _ (by simp; omega)
  refine ⟨?_, shl_or_eq_add idx 29 round (by simpa using hr)⟩
  rw [e1, e2, e3]; omega

/-- **Exact round-trip bijection.** For every in-range `(from, to, term, ok, idx, round)`,
`pack-append` succeeds, all six unpackers recover the original fields, and both words are
non-negative fixnums below `2^60` (so the 61-bit fixnum shifts never wrap). -/
theorem pack_roundtrip (frm to term idx round : Nat) (ok : Bool) (hf : frm < 1024) (ht : to < 1024)
    (htm : term < 549755813888) (hi : idx < 536870912) (hr : round < 536870912) :
    ∃ w0 w1, packAppend frm to term ok idx round = some (w0, w1) ∧
      packedFrom w0 = frm ∧ packedTo w0 = to ∧ packedTerm w0 = term ∧ packedOk w0 = ok ∧
      packedMatch w1 = idx ∧ packedRound w1 = round ∧ w0 < 2 ^ 60 ∧ w1 < 2 ^ 60 := by
  obtain ⟨e0, e1⟩ := pack_words frm to term ok idx round hf ht hr
  refine ⟨term * 2097152 + to * 2048 + frm * 2 + okBit ok, idx * 536870912 + round, ?_, ?_⟩
  · unfold packAppend
    have hc : 0 ≤ (frm : Int) ∧ (frm : Int) < 1024 ∧ 0 ≤ (to : Int) ∧ (to : Int) < 1024 ∧
        0 ≤ (term : Int) ∧ (term : Int) < 549755813888 ∧ 0 ≤ (idx : Int) ∧ (idx : Int) < 536870912 ∧
        0 ≤ (round : Int) ∧ (round : Int) < 536870912 := by omega
    rw [ite_eq_left hc]; simp only [Int.toNat_natCast, e0, e1]
  · rw [packedFrom_eq, packedTo_eq, packedTerm_eq, packedOk_eq, packedMatch_eq, packedRound_eq]
    have hok : okBit ok < 2 := by unfold okBit; split <;> omega
    refine ⟨by omega, by omega, by omega, ?_, by omega, by omega, by omega, by omega⟩
    cases ok <;> simp [okBit] <;> omega

/-- **Out-of-range fail-safe fallback.** `pack-append` returns `nil` exactly when some field is
outside its unsigned range; the caller then sends the full-width RPC (no silent truncation). -/
theorem pack_none_iff (frm to term : Int) (ok : Bool) (idx round : Int) :
    packAppend frm to term ok idx round = none ↔
      ¬ (0 ≤ frm ∧ frm < 1024 ∧ 0 ≤ to ∧ to < 1024 ∧ 0 ≤ term ∧ term < 549755813888 ∧
        0 ≤ idx ∧ idx < 536870912 ∧ 0 ≤ round ∧ round < 536870912) := by
  simp [packAppend]

/-- The boundary values are exact: `term = 2^39 - 1`, `idx = round = 2^29 - 1`, ids `1023`. -/
theorem pack_boundary_max :
    packAppend 1023 1023 549755813887 true 536870911 536870911 =
      some (1152921504606846975, 288230376151711743) := by rfl

/-- One past each bound falls back. -/
theorem pack_boundary_fallback :
    packAppend 1024 0 0 true 0 0 = none ∧ packAppend 0 1024 0 true 0 0 = none ∧
    packAppend 0 0 549755813888 true 0 0 = none ∧ packAppend 0 0 0 true 536870912 0 = none ∧
    packAppend 0 0 0 true 0 536870912 = none ∧ packAppend (-1) 0 0 true 0 0 = none ∧
    packAppend 0 0 0 true (-1) 0 = none := by decide

/-! ### Mutation: the encoding without the range guard -/

/-- Word 0 without the guard. -/
def rawW0 (frm to term : Nat) (ok : Bool) : Nat := (term <<< 21) ||| ((to <<< 11) ||| ((frm <<< 1) ||| okBit ok))
/-- Word 1 without the guard. -/
def rawW1 (idx round : Nat) : Nat := (idx <<< 29) ||| round

/-- A 61-bit two's-complement fixnum view of a word (Alien fixnum shifts wrap modulo `2^61`). -/
def fix61 (x : Nat) : Int :=
  if x % 2 ^ 61 < 2 ^ 60 then ((x % 2 ^ 61 : Nat) : Int) else ((x % 2 ^ 61 : Nat) : Int) - 2 ^ 61

/-- **Masked fields collide without the guard.** `from = 1024` spills into `to` (decoded as from 0,
to 1) and `round = 2^29` spills into `match` (decoded as match 5, round 0 instead of 4, 2^29).
The overlapping-1s cases lock in bitwise-OR (`fxor`) semantics: `from = 1024, to = 1` and
`idx = 5, round = 2^29` set an already-set bit, so they collide with `(0, 1)` and `(5, 0)`
(under XOR they would cancel to `to = 0` and `match = 4` instead). -/
theorem unguarded_masked_fields_collide :
    rawW0 1024 0 5 false = rawW0 0 1 5 false ∧
    packedFrom (rawW0 1024 0 5 false) = 0 ∧ packedTo (rawW0 1024 0 5 false) = 1 ∧
    rawW1 4 536870912 = rawW1 5 0 ∧
    rawW0 1024 1 5 false = rawW0 0 1 5 false ∧ packedTo (rawW0 1024 1 5 false) = 1 ∧
    rawW1 5 536870912 = rawW1 5 0 ∧ packedMatch (rawW1 5 536870912) = 5 := by decide

/-- **The term guard is tight.** `term = 2^39` makes word 0 equal `2^60`, one past the largest
fixnum: as a 61-bit fixnum it is `-2^60`, a negative word; `term = 2^40 + 5` wraps onto the
genuine term-5 reply. -/
theorem unguarded_term_escapes_fixnum :
    rawW0 0 0 549755813888 false = 2 ^ 60 ∧ fix61 (rawW0 0 0 549755813888 false) = -(2 ^ 60) ∧
    fix61 (rawW0 0 0 (2 ^ 40 + 5) false) = (rawW0 0 0 5 false : Int) := by decide

/-- The `idx < 2^29` guard is conservative: without it every `idx < 2^31` still decodes exactly
inside a fixnum; `idx = 2^31` reaches `2^60` and `idx = 2^32` aliases `idx = 0`. -/
theorem idx_guard_conservative (idx round : Nat) (hi : idx < 2 ^ 31) (hr : round < 536870912) :
    packedMatch (rawW1 idx round) = idx ∧ packedRound (rawW1 idx round) = round ∧
      rawW1 idx round < 2 ^ 60 := by
  have e := shl_or_eq_add idx 29 round (by simpa using hr)
  simp only [rawW1, e, packedMatch_eq, packedRound_eq] <;> omega

theorem unguarded_idx_wraps :
    rawW1 (2 ^ 31) 0 = 2 ^ 60 ∧ fix61 (rawW1 (2 ^ 32) 7) = (rawW1 0 7 : Int) := by decide

/-! ### Delivery: packed or full width, the receiver sees the exact reply -/

/-- What `send-append-reply` (`lib/acr_raft.aln:867`) puts in the mailbox. -/
inductive Wire where
  | packed (a b : Nat)
  | full (frm to term : Int) (ok : Bool) (idx round : Int)
  deriving DecidableEq, Repr

/-- `send-append-reply`. -/
def sendAppendReply (frm to term : Int) (ok : Bool) (idx round : Int) : Wire :=
  match packAppend frm to term ok idx round with
  | some (a, b) => .packed a b
  | none => .full frm to term ok idx round

/-- The `(cons a b)` arm of `node-loop` (`lib/acr_raft.aln:1456`), which ignores a pair not
addressed to this node, and the `RpcAppendResp` arm (the router routes full-width replies by `to`). -/
def receive (self : Nat) : Wire → Option (Int × Int × Bool × Int × Int)
  | .packed a b =>
    if packedTo a = self then
      some (packedFrom a, packedTerm a, packedOk a, packedMatch b, packedRound b)
    else none
  | .full frm _ term ok idx round => some (frm, term, ok, idx, round)

/-- **Zero silent truncation end to end.** For every reply, in range or not, the addressee
decodes exactly `(from, term, ok, match, round)`. -/
theorem reply_delivered_exact (frm : Int) (to : Nat) (term : Int) (ok : Bool) (idx round : Int) :
    receive to (sendAppendReply frm to term ok idx round) = some (frm, term, ok, idx, round) := by
  unfold sendAppendReply
  cases hp : packAppend frm to term ok idx round with
  | none => rfl
  | some p =>
    have hin : 0 ≤ frm ∧ frm < 1024 ∧ 0 ≤ (to : Int) ∧ (to : Int) < 1024 ∧ 0 ≤ term ∧
        term < 549755813888 ∧ 0 ≤ idx ∧ idx < 536870912 ∧ 0 ≤ round ∧ round < 536870912 := by
      refine Classical.byContradiction fun hn => ?_
      have := (pack_none_iff frm to term ok idx round).mpr hn
      rw [hp] at this; cases this
    obtain ⟨w0, w1, hw, h1, h2, h3, h4, h5, h6, -, -⟩ :=
      pack_roundtrip frm.toNat to term.toNat idx.toNat round.toNat ok (by omega) (by omega)
        (by omega) (by omega) (by omega)
    have hcast : packAppend (frm.toNat : Int) (to : Int) (term.toNat : Int) ok (idx.toNat : Int)
        (round.toNat : Int) = packAppend frm to term ok idx round := by
      rw [Int.toNat_of_nonneg hin.1, Int.toNat_of_nonneg hin.2.2.2.2.1, Int.toNat_of_nonneg hin.2.2.2.2.2.2.1,
        Int.toNat_of_nonneg hin.2.2.2.2.2.2.2.2.1]
    rw [hcast, hp] at hw
    obtain ⟨rfl, rfl⟩ := hw
    simp only [receive, h2, ↓reduceIte, h1, h3, h4, h5, h6, Int.toNat_of_nonneg hin.1,
      Int.toNat_of_nonneg hin.2.2.2.2.1, Int.toNat_of_nonneg hin.2.2.2.2.2.2.1,
      Int.toNat_of_nonneg hin.2.2.2.2.2.2.2.2.1]

/-- A packed reply for another node is dropped, never applied. -/
theorem misrouted_packed_ignored (a b self : Nat) (h : packedTo a ≠ self) :
    receive self (.packed a b) = none := by simp_all [receive]

end PackedWireAndRef

namespace PackedWireAndRef
open RaftWalMembershipSafety

/-! ### `rt_acr_make_ref` (`src/acr/xa_acr_runtime.aln:798`) and `await-reply` -/

/-- The largest fixnum `2^60 - 1`, the saturation bound of `rt_acr_make_ref`. -/
def maxRef : Nat := 1152921504606846975

/-- One caller inside `rt_acr_make_ref`: not calling, in the CAS loop with its snapshot `next`, or
returned with its reference. -/
inductive Caller where
  | idle
  | trying (next : Nat)
  | done (ref : Nat)
  deriving DecidableEq, Repr

/-- The `acr_next_ref` word (initially `1`), every caller, the issued references (newest first)
and the `rt_fatal_str` overflow flag. -/
structure RefSys where
  word : Nat
  caller : Nat → Caller
  issued : List Nat
  fatal : Bool

/-- `("acr_next_ref" . 1)` in `src/acr/xa_acr_runtime.aln:94`. -/
def RefSys.init : RefSys := ⟨1, fun _ => .idle, [], false⟩

/-- Atomic steps of the CAS loop: `load-acq`, a successful `cas` (returns `next` and publishes
`next + 1`), a failed `cas` (retries with the observed word), the saturation exit, and a caller
consuming its reference. -/
inductive RefStep : RefSys → RefSys → Prop where
  | load (s : RefSys) (a : Nat) (h : s.caller a = .idle) :
      RefStep s { s with caller := upd s.caller a (.trying s.word) }
  | casOk (s : RefSys) (a n : Nat) (h : s.caller a = .trying n) (hn : n ≤ maxRef) (hw : s.word = n) :
      RefStep s ⟨n + 1, upd s.caller a (.done n), n :: s.issued, s.fatal⟩
  | casFail (s : RefSys) (a n : Nat) (h : s.caller a = .trying n) (hn : n ≤ maxRef) (hw : s.word ≠ n) :
      RefStep s { s with caller := upd s.caller a (.trying s.word) }
  | saturate (s : RefSys) (a n : Nat) (h : s.caller a = .trying n) (hn : maxRef < n) :
      RefStep s { s with fatal := true }
  | consume (s : RefSys) (a r : Nat) (h : s.caller a = .done r) :
      RefStep s { s with caller := upd s.caller a .idle }

/-- Reachable states of the reference allocator. -/
inductive RefReach : RefSys → Prop where
  | init : RefReach RefSys.init
  | step (s t : RefSys) (h : RefReach s) (hs : RefStep s t) : RefReach t

/-- Issued references are strictly decreasing newest-first (strictly increasing in time). -/
def Desc : List Nat → Prop
  | [] => True
  | x :: xs => (∀ y ∈ xs, y < x) ∧ Desc xs

/-- The allocator invariant. -/
def RefInv (s : RefSys) : Prop :=
  1 ≤ s.word ∧ s.word ≤ maxRef + 1 ∧ Desc s.issued ∧ (∀ r ∈ s.issued, 1 ≤ r ∧ r < s.word) ∧
  (∀ a n, s.caller a = .trying n → n ≤ s.word) ∧ (∀ a r, s.caller a = .done r → r ∈ s.issued)

theorem refStep_inv (s t : RefSys) (h : RefInv s) (hs : RefStep s t) : RefInv t := by
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := h
  cases hs with
  | load a ha =>
    refine ⟨h1, h2, h3, h4, ?_, ?_⟩
    · intro b n hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb; exact Nat.le_refl _
      · rw [upd_other _ _ _ _ hab] at hb; exact h5 b n hb
    · intro b r hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ _ _ hab] at hb; exact h6 b r hb
  | casOk a n ha hn hw =>
    simp only [RefInv]
    refine ⟨by omega, by omega, ⟨fun y hy => by have := h4 y hy; omega, h3⟩, ?_, ?_, ?_⟩
    · intro r hr
      rcases List.mem_cons.mp hr with hr | hr
      · omega
      · have := h4 r hr; omega
    . intro b m hb; by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ _ _ hab] at hb; have := h5 b m hb; omega
    . intro b r hb; by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb; exact List.mem_cons_self ..
      · rw [upd_other _ _ _ _ hab] at hb; exact List.mem_cons_of_mem _ (h6 b r hb)
  | casFail a n ha hn hw =>
    refine ⟨h1, h2, h3, h4, ?_, ?_⟩
    · intro b m hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb; exact Nat.le_refl _
      · rw [upd_other _ _ _ _ hab] at hb; exact h5 b m hb
    · intro b r hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ _ _ hab] at hb; exact h6 b r hb
  | saturate a n ha hn => exact ⟨h1, h2, h3, h4, h5, h6⟩
  | consume a r ha =>
    refine ⟨h1, h2, h3, h4, ?_, ?_⟩
    · intro b m hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ _ _ hab] at hb; exact h5 b m hb
    · intro b r' hb
      try simp only at hb ⊢
      by_cases hab : b = a
      · subst hab; rw [upd_same] at hb; cases hb
      · rw [upd_other _ _ _ _ hab] at hb; exact h6 b r' hb

/-- The allocator invariant holds in every reachable state. -/
theorem ref_reachable_inv (s : RefSys) (h : RefReach s) : RefInv s := by
  induction h with
  | init =>
    refine ⟨Nat.le_refl _, by simp [maxRef, RefSys.init], trivial, by simp [RefSys.init], ?_, ?_⟩
    · intro a n h; simp [RefSys.init] at h
    · intro a r h; simp [RefSys.init] at h
  | step s t _ hs ih => exact refStep_inv s t ih hs

theorem Desc_nodup (l : List Nat) (h : Desc l) : l.Nodup := by
  induction l with
  | nil => exact List.nodup_nil
  | cons x xs ih =>
    exact List.nodup_cons.mpr ⟨fun hx => by have := h.1 x hx; omega, ih h.2⟩

/-- **Zero duplicate references.** Across any number of concurrent callers, no reference is ever
returned twice. -/
theorem refs_unique (s : RefSys) (h : RefReach s) : s.issued.Nodup :=
  Desc_nodup _ (ref_reachable_inv s h).2.2.1

/-- Every reference is a positive fixnum at most `2^60 - 1`. -/
theorem refs_positive_bounded (s : RefSys) (h : RefReach s) (r : Nat) (hr : r ∈ s.issued) :
    1 ≤ r ∧ r ≤ maxRef := by
  obtain ⟨_, h2, _, h4, _, _⟩ := ref_reachable_inv s h
  have := h4 r hr; omega

/-- **Strict monotonicity.** The next reference a successful CAS can return (the current
`acr_next_ref` word) is larger than every reference issued so far. -/
theorem ref_strictly_increasing (s : RefSys) (h : RefReach s) : ∀ r ∈ s.issued, r < s.word := by
  obtain ⟨_, _, _, h4, _, _⟩ := ref_reachable_inv s h
  intro r hr; exact (h4 r hr).2

/-- A successful CAS returns exactly the current word. -/
theorem casOk_returns_word (s : RefSys) (h : RefReach s) (a n : Nat) (ha : s.caller a = .trying n)
    (hw : s.word = n) : n ≤ s.word ∧ ∀ r ∈ s.issued, r < n := by
  obtain ⟨_, _, _, h4, h5, _⟩ := ref_reachable_inv s h
  exact ⟨h5 a n ha, fun r hr => by have := (h4 r hr).2; omega⟩

/-- The fixnum tag: `(fix-word (shl next 3))` is `next * 8`, a 64-bit word with clear tag bits
that decodes back to `next`, and distinct references give distinct words. -/
theorem fix_word_tag (n : Nat) (hn : n ≤ maxRef) :
    n <<< 3 = n * 8 ∧ n <<< 3 < 2 ^ 63 ∧ (n <<< 3) % 8 = 0 ∧ (n <<< 3) >>> 3 = n := by
  simp_all [maxRef] <;> omega

/-- Mailbox entries `await-reply` can see. -/
inductive Msg where
  | reply (ref : Int) (res : Nat)
  | writeOk (ref : Int)
  | other
  deriving DecidableEq, Repr

/-- The two clauses of `await-reply-slice` / `await-reply` (`lib/acr_raft.aln:1798-1809`). -/
def matchesRef (ref : Int) : Msg -> Bool
  | .reply r _ => r == ref
  | .writeOk r => r == ref
  | .other => false

/-- `await-reply`: the selective receive takes the first matching message. -/
def awaitReply (ref : Int) (mb : List Msg) : Option Msg := mb.find? (matchesRef ref)

/-- The clauses of `drain-stale` (`lib/acr_raft.aln:1790`): replies to older references. -/
def stale (ref : Int) : Msg → Bool
  | .reply r _ => decide (r < ref)
  | .writeOk r => decide (r < ref)
  | .other => false

/-- `drain-stale` removes every stale reply. -/
def drainStale (ref : Int) (mb : List Msg) : List Msg := mb.filter (fun m => !stale ref m)

/-- **Stale replies are never accepted.** `await-reply` only returns a message carrying exactly
the request's reference. -/
theorem await_only_matching (ref : Int) (mb : List Msg) (m : Msg) (h : awaitReply ref mb = some m) :
    matchesRef ref m = true := by grind [awaitReply]

/-- A reply to an earlier (smaller, by `ref_strictly_increasing`) reference is never accepted. -/
theorem await_rejects_older (ref r : Int) (res : Nat) (hr : r < ref) :
    matchesRef ref (.reply r res) = false ∧ matchesRef ref (.writeOk r) = false := by
  simp [matchesRef] <;> omega

/-- `drain-stale` leaves no stale reply and keeps every reply for the current reference. -/
theorem drain_stale_sound (ref : Int) (mb : List Msg) :
    (∀ m ∈ drainStale ref mb, stale ref m = false) ∧
    (∀ m ∈ mb, matchesRef ref m = true → m ∈ drainStale ref mb) := by
  constructor
  · intro m hm
    simp only [drainStale, List.mem_filter, Bool.not_eq_true'] at hm <;> simp_all
  . intro m hm hmatch; simp only [drainStale, List.mem_filter, Bool.not_eq_true']
    refine ⟨hm, ?_⟩
    cases m with
    | reply r x => simp [matchesRef] at hmatch; simp [stale, hmatch]
    | writeOk r => simp [matchesRef] at hmatch; simp [stale, hmatch]
    | other => simp [matchesRef] at hmatch

end PackedWireAndRef

/-! ## Section 4: concrete kernel-reduced traces and witnesses -/

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- One bit step of reflected CRC32C (Castagnoli polynomial `0x82F63B78`). -/
def crcStep (c : Nat) : Nat := if c % 2 = 1 then (c / 2) ^^^ 2197175160 else c / 2

/-- One byte of CRC32C. -/
def crcByte (c b : Nat) : Nat :=
  crcStep (crcStep (crcStep (crcStep (crcStep (crcStep (crcStep (crcStep (c ^^^ b))))))))

/-- CRC32C (`bytes-crc32c`): initial value and final XOR `0xFFFFFFFF`. -/
def crc32c (bs : Bytes) : Nat := (bs.foldl crcByte 4294967295) ^^^ 4294967295

/-- The standard CRC32C check value: `crc32c("123456789") = 0xE3069283`. -/
theorem wit_crc32c_check_value : crc32c [49, 50, 51, 52, 53, 54, 55, 56, 57] = 3808858755 := by
  decide +kernel

/-- `enc-i64`. -/
def i64be (v : Nat) : Bytes := u32be (v / 4294967296 % 4294967296) ++ u32be (v % 4294967296)
/-- `dec-i64` (non-negative values). -/
def dec64 (d : Bytes) (o : Nat) : Nat := dec32 d o * 4294967296 + dec32 d (o + 4)
/-- `enc-u16`. -/
def u16be (v : Nat) : Bytes := [v / 256 % 256, v % 256]
/-- `enc-str`. -/
def strB (s : Bytes) : Bytes := u32be s.length ++ s

/-- Tag bytes `"put"`, `"del"`, `"cas"`, `"noop"`, `"cfg-add"`, `"cfg-rem"`. -/
def tPut : Bytes := [112, 117, 116]
def tDel : Bytes := [100, 101, 108]
def tCas : Bytes := [99, 97, 115]
def tNoop : Bytes := [110, 111, 111, 112]
def tAdd : Bytes := [99, 102, 103, 45, 97, 100, 100]
def tRem : Bytes := [99, 102, 103, 45, 114, 101, 109]

/-- `(tag key v1 v2)` of a command; keys and values are one-byte strings and node ids one decimal
digit in the witnesses. -/
def cmdFields : Cmd → Bytes × Bytes × Bytes × Bytes
  | .put k v => (tPut, [k], [v], [])
  | .del k => (tDel, [k], [], [])
  | .cas k e v => (tCas, [k], [e], [v])
  | .noop => (tNoop, [], [], [])
  | .cfgAdd (some n) => (tAdd, [48 + n], [], [])
  | .cfgAdd none => (tAdd, [120], [], [])
  | .cfgRem (some n) => (tRem, [48 + n], [], [])
  | .cfgRem none => (tRem, [120], [], [])

/-- `sb-wal-entry!`, `lib/acr_raft_store.aln:170`. -/
def encEntry (e : Entry) : Bytes :=
  i64be e.term ++ i64be e.index ++ u16be (cmdFields e.cmd).1.length ++ (cmdFields e.cmd).1 ++
    strB (cmdFields e.cmd).2.1 ++ strB (cmdFields e.cmd).2.2.1 ++ strB (cmdFields e.cmd).2.2.2

/-- The exact RWL2 record bodies: `encode-wal-meta` (`sb-meta-body!`), `encode-wal-append`,
`encode-wal-truncate` (`lib/acr_raft_store.aln:357-369`). -/
def wenc : Rec → Bytes
  | .hard t v vs => [1] ++ i64be t ++ [if v.isSome then 1 else 0] ++ i64be (v.getD 0) ++
      u32be vs.length ++ vs.flatMap i64be
  | .app es => [2] ++ u32be es.length ++ es.flatMap encEntry
  | .trunc k => [3] ++ i64be k

/-- `parse-node-id` on a one-digit key. -/
def digitKey : Bytes → Option Nat
  | [c] => if 48 ≤ c ∧ c ≤ 57 then some (c - 48) else none
  | _ => none

/-- `tag-from-str` plus the command shape. -/
def decCmd (tag key v1 v2 : Bytes) : Option Cmd :=
  if tag = tPut then (match key, v1, v2 with
    | [k], [v], [] => some (.put k v)
    | _, _, _ => none)
  else if tag = tDel then (match key, v1, v2 with
    | [k], [], [] => some (.del k)
    | _, _, _ => none)
  else if tag = tCas then (match key, v1, v2 with
    | [k], [e], [v] => some (.cas k e v)
    | _, _, _ => none)
  else if tag = tNoop then (match key, v1, v2 with
    | [], [], [] => some .noop
    | _, _, _ => none)
  else if tag = tAdd then (if v1 = [] ∧ v2 = [] then some (.cfgAdd (digitKey key)) else none)
  else if tag = tRem then (if v1 = [] ∧ v2 = [] then some (.cfgRem (digitKey key)) else none)
  else none

/-- `dec-str`. -/
def decStr (d : Bytes) (off e : Nat) : Option (Bytes × Nat) :=
  if e < off + 4 then none
  else if e < off + 4 + dec32 d off then none
  else some (slice d (off + 4) (off + 4 + dec32 d off), off + 4 + dec32 d off)

/-- `dec-u60`, `lib/acr_raft_store.aln:197`: unsigned 60-bit integer (`hi < 2^28`). -/
def decU60 (d : Bytes) (o : Nat) : Option Nat :=
  if dec32 d o < walU60HiLim then some (dec64 d o) else none

/-- `dec-wal-entry`, `lib/acr_raft_store.aln:241`. -/
def decEntry (d : Bytes) (off e : Nat) : Option (Prod Entry Nat) :=
  if e < off + 18 then none
  else
    match decU60 d off, decU60 d (off + 8) with
    | some tm, some idx =>
      if idx < 1 then none
      else
        let tlen := rd d (off + 16) * 256 + rd d (off + 17)
        let tend := off + 18 + tlen
        if e < tend then none
        else
          match decStr d tend e with
          | none => none
          | some (k, o1) =>
            match decStr d o1 e with
            | none => none
            | some (a, o2) =>
              match decStr d o2 e with
              | none => none
              | some (b, o3) =>
                match decCmd (slice d (off + 18) tend) k a b with
                | none => none
                | some c => some (Entry.mk tm idx c, o3)
    | _, _ => none

/-- `wal-entries-end` / entry-batch decoder (`lib/acr_raft_store.aln:270`). -/
def decEntries (d : Bytes) (e : Nat) : Nat -> Nat -> Option (Prod (List Entry) Nat)
  | 0, off => some ([], off)
  | k + 1, off =>
    match decEntry d off e with
    | none => none
    | some (x, o) =>
      match decEntries d e k o with
      | none => none
      | some (xs, o') => some (x :: xs, o')

/-- `dec-voters-loop`, `lib/acr_raft_store.aln:210`: `k` unsigned 60-bit voter IDs. -/
def decVoters (d : Bytes) : Nat -> Nat -> Option (List Nat)
  | 0, _ => some []
  | k + 1, off =>
    match decU60 d off, decVoters d k (off + 8) with
    | some v, some vs => some (v :: vs)
    | _, _ => none

/-- Body decoder matching `wal-body-end` / `apply-wal-meta` / `dec-wal-entry` (`< 2^60`). -/
def wdec (b : Bytes) : Option Rec :=
  if b.length < 1 then none
  else if rd b 0 = 1 then
    (if b.length < walMetaMinLen then none
     else
       let hv := rd b 9
       let vcnt := dec32 b 18
       if 1 < hv \/ walMaxVoters < vcnt \/ Not (b.length = walMetaMinLen + 8 * vcnt) then none
       else
         match decU60 b 1, decVoters b vcnt walMetaMinLen with
         | some tm, some vs =>
           if hv = 1 then
             match decU60 b 10 with
             | some vf => some (.hard tm (some vf) vs)
             | none => none
           else some (.hard tm none vs)
         | _, _ => none)
  else if rd b 0 = 2 then
    (if b.length < 5 then none
     else if walMaxEntries < dec32 b 1 then none
     else match decEntries b b.length (dec32 b 1) 5 with
       | some (es, o) => if o = b.length then some (.app es) else none
       | none => none)
  else if rd b 0 = 3 then
    if b.length = walTruncLen then
      match decU60 b 1 with
      | some k => some (.trunc k)
      | none => none
    else none
  else none

/-- `wal-body-end`, `lib/acr_raft_store.aln:515`, on exact RWL2 wire bodies (`< 2^60`). -/
def wbodyEnd (d : Bytes) (b0 e : Nat) : Option Nat :=
  if e <= b0 then none
  else
    let lim := if maxRec < e - b0 then b0 + maxRec else e
    let typ := rd d b0
    if typ = 1 then
      if lim < b0 + walMetaMinLen then none
      else
        let hv := rd d (b0 + 9)
        let vcnt := dec32 d (b0 + 18)
        let b1 := b0 + walMetaMinLen + 8 * vcnt
        if 1 < hv \/ walMaxVoters < vcnt \/ lim < b1 then none
        else if (decU60 d (b0 + 1)).isSome &&
            (hv = 0 || (decU60 d (b0 + 10)).isSome) &&
            (decVoters d vcnt (b0 + walMetaMinLen)).isSome then some b1
        else none
    else if typ = 2 then
      if lim < b0 + 5 then none
      else
        let cnt := dec32 d (b0 + 1)
        if walMaxEntries < cnt then none
        else match decEntries d lim cnt (b0 + 5) with
          | some (_, b1) => some b1
          | none => none
    else if typ = 3 then
      if b0 + walTruncLen <= lim && (decU60 d (b0 + 1)).isSome then
        some (b0 + walTruncLen)
      else none
    else none

/-- The body-dependent checks of `torn-header-p` / `frame-header-plausible-p` (:483-513). -/
def wplaus (b : Bytes) : Bool :=
  if rd b 0 = 3 then decide (b.length = walTruncLen)
  else if rd b 0 = 1 then
    decide (walMetaMinLen <= b.length) && decide (rd b 9 <= 1) &&
      decide (dec32 b 18 <= walMaxVoters) &&
      decide (b.length = walMetaMinLen + 8 * dec32 b 18)
  else if rd b 0 = 2 then
    decide (5 <= b.length) && decide (dec32 b 1 <= walMaxEntries) &&
      (if dec32 b 1 = 0 then decide (b.length = 5)
       else decide (5 + walMinEntryBytes * dec32 b 1 <= b.length))
  else false

/-- The witness format: exact RWL2 bodies with real CRC32C and `wal-body-end`. -/
def wfmt : Fmt := Fmt.mk wenc wdec wplaus crc32c wbodyEnd

/-- A decidable summary of a replay outcome (term, vote, voters, entries, valid end, torn flag,
chain CRC). -/
inductive View where
  | ok (term : Nat) (vf : Option Nat) (voters : List Nat) (entries : List Entry) (validEnd : Nat)
      (torn : Bool) (lastCrc : Nat)
  | err (e : WalErr)
  deriving DecidableEq, Repr

/-- The summary of an outcome. -/
def Outcome.view : Outcome → View
  | .ok acc ve torn c => .ok acc.term acc.vf acc.voters (collect acc.log 1 acc.hi) ve torn c
  | .err e => .err e

/-- An empty replay accumulator. -/
def acc00 : ReplayAcc := ⟨0, none, [0, 1, 2], fun _ => none, 0⟩

def e1 : Entry := ⟨1, 1, .noop⟩
def e2 : Entry := ⟨1, 2, .put 7 42⟩
def e3 : Entry := ⟨1, 3, .cfgAdd (some 3)⟩
def r1 : Rec := .hard 1 (some 0) [0, 1, 2]
def r2 : Rec := .app [e1, e2]
def r3 : Rec := .app [e3]

/-- A three-frame `wal.bin`: hard state, then two appends. -/
def wal3 : Bytes := walHeader ++ chainBytes wfmt walInitCrc [r1, r2, r3]

/-- **RWL2 chain recovery.** -/
theorem wit_rwl2_chain_recovery :
    (recoverWal wfmt wal3 acc00).view =
      .ok 1 (some 0) [0, 1, 2] [e1, e2, e3] wal3.length false (chainEnd wfmt walInitCrc [r1, r2, r3]) := by
  decide +kernel

/-- The witness codec round-trips the witness records and they are framable. -/
theorem wit_codec_roundtrip :
    wdec (wenc r1) = some r1 ∧ wdec (wenc r2) = some r2 ∧ wdec (wenc r3) = some r3 ∧
    wplaus (wenc r1) = true ∧ wplaus (wenc r2) = true ∧ wplaus (wenc r3) = true := by
  decide +kernel

end Rwl2WalRecovery

namespace Rwl2WalRecovery
open RaftWalMembershipSafety

/-- The chain CRC after the first two frames. -/
def c2 : Nat := chainEnd wfmt walInitCrc [r1, r2]
/-- Offset of the second frame (`r2`). -/
def off2 : Nat := 8 + (frameBytes wfmt walInitCrc r1).length

/-- **Torn tail recovery.** A crash 13 bytes into the third frame (a complete header and 5 body
bytes) truncates back to exactly the two committed frames. -/
theorem wit_torn_tail_recovery :
    (recoverWal wfmt (walHeader ++ chainBytes wfmt walInitCrc [r1, r2] ++ (frameBytes wfmt c2 r3).take 13)
      acc00).view =
      .ok 1 (some 0) [0, 1, 2] [e1, e2] (8 + (chainBytes wfmt walInitCrc [r1, r2]).length) true c2 := by
  decide +kernel

/-- `wal3` with one body byte of the second frame flipped (a mid-WAL bit flip). -/
def walFlip : Bytes := wal3.set (off2 + 8 + 30) (rd wal3 (off2 + 8 + 30) ^^^ 1)

/-- **Mid-WAL corruption fails closed.** -/
theorem wit_mid_wal_corruption_rejected :
    (recoverWal wfmt walFlip acc00).view = .err (.badCrc off2) := by
  decide +kernel

/-- The mutation of `replay-wal-loop` that treats every bad frame as a torn tail (it truncates
silently instead of rejecting mid-WAL corruption). -/
def replayMut (F : Fmt) (d : Bytes) (n : Nat) : Nat → Nat → Nat → ReplayAcc → Outcome
  | 0, _, _, _ => .err .fuel
  | f + 1, off, prev, acc =>
    if off = n then .ok acc off false prev
    else if n < off + 8 then .ok acc off true prev
    else if dec32 d off = 0 ∨ maxRec < dec32 d off ∨ n < off + 8 + dec32 d off then .ok acc off true prev
    else if chainCrc F prev (slice d off (off + 4)) (slice d (off + 8) (off + 8 + dec32 d off)) ≠
        dec32 d (off + 4) then .ok acc off true prev
    else match F.dec (slice d (off + 8) (off + 8 + dec32 d off)) with
      | none => .ok acc off true prev
      | some r => replayMut F d n f (off + 8 + dec32 d off) (dec32 d (off + 4)) (applyRec acc r)

/-- `recover-wal-stage` with the mutated replay. -/
def recoverWalMut (F : Fmt) (d : Bytes) (acc0 : ReplayAcc) : Outcome :=
  if d.length = 0 then .ok acc0 0 false walInitCrc
  else if d.length < 8 then .ok acc0 0 true walInitCrc
  else if slice d 0 4 ≠ magicRwl2 ∨ dec32 d 4 ≠ 2 then .err .magic
  else replayMut F d d.length (d.length + 1) 8 walInitCrc acc0

/-- **Mutation counterexample: silent truncation loses committed entries.** On the bit-flipped WAL
the mutated recovery succeeds with no entries at all, silently dropping `e1`, `e2` and the durable
`e3` written after the corrupted frame; the faithful recovery rejects the file. On the intact file
(the faithful control) both recover all three entries. -/
theorem wit_silent_truncation_loses_committed :
    (recoverWalMut wfmt walFlip acc00).view = .ok 1 (some 0) [0, 1, 2] [] off2 true
      (chainEnd wfmt walInitCrc [r1]) ∧
    (recoverWal wfmt walFlip acc00).isErr = true ∧
    (recoverWalMut wfmt wal3 acc00).view = (recoverWal wfmt wal3 acc00).view ∧
    (recoverWal wfmt wal3 acc00).view =
      .ok 1 (some 0) [0, 1, 2] [e1, e2, e3] wal3.length false (chainEnd wfmt walInitCrc [r1, r2, r3]) := by
  decide +kernel

/-- `wal3` with both header words of the second frame overwritten (`0xFFFFFFFF`, `0`). -/
def walHdr2 : Bytes :=
  (List.range wal3.length).map fun i =>
    if off2 <= i /\ i < off2 + 4 then 255
    else if off2 + 4 <= i /\ i < off2 + 8 then 0
    else rd wal3 i

/-- Four-frame WAL (`r1, r2, r3, r4`) with 16 bytes zeroed from `off2` (destroying both header
words AND `r2`'s type byte and body prefix, with two valid frames `r3, r4` remaining). -/
def wal4 : Bytes := walHeader ++ chainBytes wfmt walInitCrc [r1, r2, r3, .trunc 1]

def walZero16 : Bytes :=
  (List.range wal4.length).map fun i =>
    if off2 <= i /\ i < off2 + 16 then 0 else rd wal4 i

/-- Offset of the third frame (`r3`) in `wal3`. -/
def off3 : Nat := 8 + (chainBytes wfmt walInitCrc [r1, r2]).length

/-- `wal3` with consecutive trailing headers (`r2` and `r3`) zeroed. -/
def walTrail2Zero : Bytes :=
  (List.range wal3.length).map fun i =>
    if (off2 <= i /\ i < off2 + 8) \/ (off3 <= i /\ i < off3 + 8) then 0 else rd wal3 i

/-- `wal3` with only the single trailing header (`r3`) zeroed. -/
def walLastZero : Bytes :=
  (List.range wal3.length).map fun i =>
    if off3 <= i /\ i < off3 + 8 then 0 else rd wal3 i

/-- **Mid-WAL double-header, block-overwrite, and consecutive-trailing witnesses.**
Destroying both header words (`walHdr2`) is rejected by `has-reconstructed-frame-after`,
zeroing 16 bytes across header + type byte + body (`walZero16`) is rejected by the seedless
rescan, and zeroing consecutive trailing headers (`walTrail2Zero`) is rejected at the 2nd
reconstructed EOF body, while a single trailing zeroed header (`walLastZero`) still recovers
cleanly as a torn tail. -/
theorem wit_boundary_double_header_fails_closed :
    (recoverWal wfmt walHdr2 acc00).view = .err (.badLen off2) /\
    (recoverWal wfmt walZero16 acc00).view = .err (.badLen off2) /\
    (recoverWal wfmt walTrail2Zero acc00).view = .err (.badLen off2) /\
    (recoverWal wfmt walLastZero acc00).view =
      .ok 1 (some 0) [0, 1, 2] [e1, e2] off3 true c2 := by
  decide +kernel

/-- Legacy-named negative control retained for provenance-ratchet obligation stability:
the unhardened mutation `recoverWalMut` still silently truncates `walHdr2`, while faithful
`recoverWal` fails closed (`wit_boundary_double_header_fails_closed`). -/
theorem wit_boundary_double_header_truncates :
    (recoverWal wfmt walHdr2 acc00).view = .err (.badLen off2) /\
    (recoverWalMut wfmt walHdr2 acc00).view = .ok 1 (some 0) [0, 1, 2] [] off2 true
      (chainEnd wfmt walInitCrc [r1]) := by
  exact And.intro wit_boundary_double_header_fails_closed.1 (by decide +kernel)

/-- `wal4` with 9 bytes or 16 bytes filled with `0x01` starting at `off2`. -/
def walFill01_9 : Bytes :=
  (List.range wal4.length).map fun i =>
    if off2 <= i /\ i < off2 + 9 then 1 else rd wal4 i

def walFill01_16 : Bytes :=
  (List.range wal4.length).map fun i =>
    if off2 <= i /\ i < off2 + 16 then 1 else rd wal4 i

/-- **M1 witness (`0x01`-fill mid-file overwrite fails closed).** Both 9 B and 16 B `0x01`
fills at `off2` (`rlen = 0x01010101`, `typ = 1`) fail `torn-header-p` and are rejected loudly
with real CRC32C, whereas `recoverWalMut` silently truncates them. -/
theorem wit_fill01_midfile_fails_closed :
    (recoverWal wfmt walFill01_9 acc00).view = .err (.badLen off2) /\
    (recoverWal wfmt walFill01_16 acc00).view = .err (.badLen off2) /\
    (recoverWalMut wfmt walFill01_16 acc00).view = .ok 1 (some 0) [0, 1, 2] [] off2 true
      (chainEnd wfmt walInitCrc [r1]) := by
  decide +kernel

/-- **L2 witness (`< 2^60` parity in `wdec` and `wbodyEnd`).** Both decoders reject `2^60`
(`hi = 2^28`) in `typ=1` (`term`, `vf`, `voters`), `typ=2` (`term`, `index`, plus `idx=0`),
and `typ=3` (`keep`), matching production `dec-u60` and `dec-wal-entry`. -/
theorem wit_u60_overflow_rejected :
    let big := 1152921504606846976
    let b1tm := wenc (.hard big none [0])
    let b1vf := wenc (.hard 1 (some big) [0])
    let b1vs := wenc (.hard 1 none [big])
    let b2tm := wenc (.app [Entry.mk big 1 .noop])
    let b2ix := wenc (.app [Entry.mk 1 big .noop])
    let b2z := wenc (.app [Entry.mk 1 0 .noop])
    let b3 := wenc (.trunc big)
    wdec b1tm = none /\ wbodyEnd b1tm 0 b1tm.length = none /\
    wdec b1vf = none /\ wbodyEnd b1vf 0 b1vf.length = none /\
    wdec b1vs = none /\ wbodyEnd b1vs 0 b1vs.length = none /\
    wdec b2tm = none /\ wbodyEnd b2tm 0 b2tm.length = none /\
    wdec b2ix = none /\ wbodyEnd b2ix 0 b2ix.length = none /\
    wdec b2z = none /\ wbodyEnd b2z 0 b2z.length = none /\
    wdec b3 = none /\ wbodyEnd b3 0 b3.length = none := by
  decide +kernel

/-- **Impossible torn-body witness (`typ=2` partial body with unencodable `term = 2^60`).**
A torn `typ=2, cnt=1` header (`rlen = 200` extending past EOF) whose partial body carries
unencodable `term = 2^60` followed by two intact frames is rejected loudly by faithful
`recoverWal` (whereas unhardened `recoverWalMut` silently truncates to offset `8`). -/
def walH1BadTerm : Bytes :=
  let tornBad := u32be 200 ++ u32be 0 ++ [2] ++ u32be 1 ++
    i64be 1152921504606846976 ++ i64be 1 ++ u16be 3 ++ [112, 117]
  walHeader ++ tornBad ++ chainBytes wfmt 11111 [r2, r3]

theorem wit_h1_unencodable_term_fails_closed :
    (recoverWal wfmt walH1BadTerm acc00).view = .err (.badLen 8) /\
    (recoverWalMut wfmt walH1BadTerm acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc := by
  decide +kernel

/-- **EOF-tear masking witness (damaged interior frame with preserved CRC + intact successor +
7-byte genuine EOF torn tail fails closed).** -/
def walH2Torn7 : Bytes :=
  let f1 := frameBytes wfmt walInitCrc r2
  let c1 := frameCrc wfmt walInitCrc r2
  let f2 := frameBytes wfmt c1 r3
  let c2' := frameCrc wfmt c1 r3
  let f3 := frameBytes wfmt c2' (.trunc 1)
  let f1Dmg := u32be 9999 ++ slice f1 4 8 ++ [2] ++ u32be 1 ++
    i64be 1152921504606846976 ++ slice f1 21 f1.length
  walHeader ++ f1Dmg ++ f2 ++ f3.take 7

theorem wit_h2_damaged_interior_plus_eof_tear_fails_closed :
    (recoverWal wfmt walH2Torn7 acc00).view = .err (.badLen 8) /\
    (recoverWalMut wfmt walH2Torn7 acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc := by
  decide +kernel

/-- **EOF-tear plausibility witness (plausible partial `typ=2` torn frame at EOF fails closed,
while an implausible `>= 8`-byte bad-term trailer stays a torn tail).** -/
def walH2PlausFrame : Bytes :=
  let f1 := frameBytes wfmt walInitCrc r2
  let c1 := frameCrc wfmt walInitCrc r2
  let f2 := frameBytes wfmt c1 r3
  let c2' := frameCrc wfmt c1 r3
  let f3 := frameBytes wfmt c2' r2
  let f1Dmg := u32be 9999 ++ slice f1 4 8 ++ [2] ++ u32be 1 ++
    i64be 1152921504606846976 ++ slice f1 21 f1.length
  walHeader ++ f1Dmg ++ f2 ++ f3.take 24

def walH2ImplausTail : Bytes :=
  let f1 := frameBytes wfmt walInitCrc r2
  let c1 := frameCrc wfmt walInitCrc r2
  let f2 := frameBytes wfmt c1 r3
  let f1Dmg := u32be 9999 ++ slice f1 4 8 ++ [2] ++ u32be 1 ++
    i64be 1152921504606846976 ++ slice f1 21 f1.length
  let badTail := u32be 200 ++ u32be 0 ++ [2] ++ u32be 1 ++ i64be 1152921504606846976
  walHeader ++ f1Dmg ++ f2 ++ badTail

theorem wit_h2_damaged_interior_plus_plausible_torn_frame_fails_closed :
    (recoverWal wfmt walH2PlausFrame acc00).view = .err (.badLen 8) /\
    (recoverWal wfmt walH2ImplausTail acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc := by
  decide +kernel

/-- **R5 H1 witness (exact 119-byte WAL: two consecutive zeroed-header frames + 7-byte EOF tear,
plus plausible torn frame variant and implausible-trailer / single-body negative controls).** -/
def walR5Z1 : Bytes :=
  let f1 := frameBytes wfmt walInitCrc (.app [⟨1, 1, .cas 7 1 2⟩, ⟨1, 2, .cfgAdd (some 3)⟩])
  List.replicate 8 0 ++ f1.drop 8

def walR5Z2 : Bytes :=
  let c1 := frameCrc wfmt walInitCrc (.app [⟨1, 1, .cas 7 1 2⟩, ⟨1, 2, .cfgAdd (some 3)⟩])
  let f2 := frameBytes wfmt c1 (.trunc 1)
  List.replicate 8 0 ++ f2.drop 8

def walR5F3 : Bytes :=
  let c1 := frameCrc wfmt walInitCrc (.app [⟨1, 1, .cas 7 1 2⟩, ⟨1, 2, .cfgAdd (some 3)⟩])
  let c2' := frameCrc wfmt c1 (.trunc 1)
  frameBytes wfmt c2' r3

def walR5Zero2Torn7 : Bytes := walHeader ++ walR5Z1 ++ walR5Z2 ++ walR5F3.take 7

def walR5Zero2Plaus : Bytes := walHeader ++ walR5Z1 ++ walR5Z2 ++ walR5F3.take 24

def walR5Zero2Implaus : Bytes :=
  let badTail := u32be 200 ++ u32be 0 ++ [2] ++ u32be 1 ++ i64be 1152921504606846976
  walHeader ++ walR5Z1 ++ walR5Z2 ++ badTail

def walR5Zero1Torn7 : Bytes := walHeader ++ walR5Z1 ++ walR5F3.take 7

def walR5BadBodyTrail : Bytes :=
  let c1 := frameCrc wfmt walInitCrc (.app [⟨1, 1, .cas 7 1 2⟩, ⟨1, 2, .cfgAdd (some 3)⟩])
  let badBody := wenc (.app [e1]) ++ [120, 120, 120, 120]
  let badFrame := u32be badBody.length ++
    u32be (chainCrc wfmt c1 (u32be badBody.length) badBody) ++ badBody
  walHeader ++ walR5Z1 ++ badFrame

theorem wit_r5_two_zeroed_headers_plus_eof_tear_119_fails_closed :
    walR5Zero2Torn7.length = 119 /\
    (recoverWal wfmt walR5Zero2Torn7 acc00).view = .err (.badLen 8) /\
    (recoverWalMut wfmt walR5Zero2Torn7 acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc /\
    (recoverWal wfmt walR5Zero2Plaus acc00).view = .err (.badLen 8) /\
    (recoverWal wfmt walR5Zero2Implaus acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc /\
    (recoverWal wfmt walR5Zero1Torn7 acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc /\
    (recoverWal wfmt walR5BadBodyTrail acc00).view =
      .ok 0 none [0, 1, 2] [] 8 true walInitCrc := by
  decide +kernel

/-- **Minimum entry boundary witness (exact 33-byte `WalEntry`).** A real `put "" "" ""` entry
is 33 bytes (`typ=2, cnt=1` body 38 bytes, frame 46 bytes) and passes `wplaus`, `tornHeader`,
and `tornBodyPlausible`, while `rlen = 37` (`5 + 32`) fails all three. -/
theorem wit_min_entry_33_boundary :
    let min33 := i64be 1 ++ i64be 1 ++ u16be 3 ++ tPut ++ u32be 0 ++ u32be 0 ++ u32be 0
    let body38 := [2] ++ u32be 1 ++ min33
    let fr46 := u32be 38 ++ u32be 0 ++ body38
    let bad37 := u32be 37 ++ u32be 0 ++ [2] ++ u32be 1 ++ i64be 1 ++ i64be 1
    min33.length = 33 /\ body38.length = 38 /\ fr46.length = 46 /\
    wplaus body38 = true /\
    tornHeader fr46 0 fr46.length = true /\
    tornBodyPlausible fr46 0 fr46.length = true /\
    wplaus (body38.take 37) = false /\
    tornHeader bad37 0 bad37.length = false /\
    tornBodyPlausible bad37 0 bad37.length = false := by
  decide +kernel

/-- A length-only corruption of the same frame is rejected: the scan finds the genuine suffix
chained from the intact CRC word. -/
def walLen2 : Bytes :=
  (List.range wal3.length).map fun i => if off2 ≤ i ∧ i < off2 + 4 then 255 else rd wal3 i

theorem wit_length_only_corruption_rejected :
    (recoverWal wfmt walLen2 acc00).view = .err (.badLen off2) := by
  decide +kernel

/-- **Forged tail.** A last frame chained from the wrong predecessor (the header seed instead of
`c2`, as if spliced from another WAL) is not applied: recovery returns the two committed frames. -/
theorem wit_forged_tail_rejected :
    (recoverWal wfmt (walHeader ++ chainBytes wfmt walInitCrc [r1, r2] ++ frameBytes wfmt walInitCrc r3)
      acc00).view =
      .ok 1 (some 0) [0, 1, 2] [e1, e2] (8 + (chainBytes wfmt walInitCrc [r1, r2]).length) true c2 := by
  decide +kernel

/-- After a torn-tail truncation the store continues the chain from the recovered CRC, and a second
recovery sees the re-appended frame. -/
theorem wit_restart_continues_chain :
    (recoverWal wfmt (walHeader ++ chainBytes wfmt walInitCrc [r1, r2] ++ frameBytes wfmt c2 r3)
      acc00).view = (recoverWal wfmt wal3 acc00).view := by
  decide +kernel

/-- A replica directory after `handle-init-node`: no snapshot yet, `meta.bin`, and `wal3`. -/
def diskOld : Disk := ⟨.absent, .present ⟨1, some 0, [0, 1, 2], [0, 1, 2]⟩, wal3⟩

/-- **Snapshot + WAL atomic recovery trace.** Compacting `diskOld` at index 2 (KV image `{7: 42}`,
retained suffix `[e3]`): the old directory recovers all three entries, and each of the three crash
points of `handle-save-snap` recovers the new snapshot with exactly `[e3]`. -/
theorem wit_snapshot_crash_points :
    recoverDir wfmt diskOld [0, 1, 2] = .ok ⟨1, some 0, [0, 1, 2], 0, 0, [0, 1, 2], [], [e1, e2, e3], false⟩ ∧
    (∀ k, k ∈ [1, 2, 3] → recoverDir wfmt (saveSnapDisk wfmt diskOld 1 (some 0) [0, 1, 2]
      ⟨2, 1, [0, 1, 2], [(7, 42)]⟩ [e3] k) [0, 1, 2] =
        .ok ⟨1, some 0, [0, 1, 2], 2, 1, [0, 1, 2], [(7, 42)], [e3], false⟩) := by
  decide +kernel

/-! ### `first-conflict` witnesses -/

/-- A follower log `1..4` with terms `1, 1, 2, 2`, commit `1`. -/
def memOld : Mem :=
  ⟨fun j => if j = 1 then some ⟨1, 1, .noop⟩ else if j = 2 then some ⟨1, 2, .put 1 1⟩
    else if j = 3 then some ⟨2, 3, .put 2 2⟩ else if j = 4 then some ⟨2, 4, .put 3 3⟩ else none,
   4, 0, 0, 1⟩

/-- A batch at `prev-index = 1`: index 2 matches, index 3 conflicts (term 3). -/
def batchC : List Entry := [⟨1, 2, .put 1 1⟩, ⟨3, 3, .put 9 9⟩, ⟨3, 4, .put 8 8⟩]

/-- A WAL-view summary of a log. -/
def logView (acc : ReplayAcc) : List Entry × Nat := (collect acc.log 0 (acc.hi + 1), acc.hi)

theorem wit_first_conflict_parity :
    firstConflict memOld batchC = 3 ∧
    (∃ st1 ln, merge memOld batchC 2 = some (st1, ln) ∧
      persistRecs memOld st1 1 batchC = [.trunc 2, .app [⟨3, 3, .put 9 9⟩, ⟨3, 4, .put 8 8⟩]] ∧
      logView ((persistRecs memOld st1 1 batchC).foldl applyRec (memAcc memOld 0 none [])) =
        logView ((naiveRecs st1 1).foldl applyRec (memAcc memOld 0 none [])) ∧
      logView ((persistRecs memOld st1 1 batchC).foldl applyRec (memAcc memOld 0 none [])) =
        ([⟨1, 1, .noop⟩, ⟨1, 2, .put 1 1⟩, ⟨3, 3, .put 9 9⟩, ⟨3, 4, .put 8 8⟩], 4)) := by
  refine ⟨by decide, _, _, rfl, by decide, by decide +kernel, by decide +kernel⟩

/-- A stale, short heartbeat batch at `prev-index = 1` carrying only the matching index 2. -/
def batchS : List Entry := [⟨1, 2, .put 1 1⟩]

/-- The mutation that persists exactly the shipped batch: truncate after `prev-index`, then append
the batch entries. -/
def batchRecs (prev : Nat) (es : List Entry) : List Rec :=
  [Rec.trunc prev] ++ (if es = [] then [] else [Rec.app es])

/-- **Why truncate only at the first conflict.** The stale short batch matches, so
`persist-after-append` writes nothing and the durable log keeps indices `3, 4`; persisting the
shipped batch after a truncation at `prev-index` instead (`batchRecs`) would drop the matching
suffix `3, 4` from `wal.bin` while the in-memory log keeps it. -/
theorem wit_stale_batch_keeps_suffix :
    ∃ st1 ln, merge memOld batchS 2 = some (st1, ln) ∧
      persistRecs memOld st1 1 batchS = [] ∧
      (logView ((batchRecs 1 batchS).foldl applyRec (memAcc memOld 0 none []))).2 = 2 ∧
      (logView ((persistRecs memOld st1 1 batchS).foldl applyRec (memAcc memOld 0 none []))).2 = 4 := by
  refine ⟨_, _, rfl, by decide +kernel, by decide +kernel, by decide +kernel⟩

end Rwl2WalRecovery

namespace SingleServerMembership
open RaftWalMembershipSafety

/-- A replica log `1..2` (`noop`, `cfg-add 3`) over snapshot voters `{0, 1, 2}`. -/
def memCfg : Rwl2WalRecovery.Mem :=
  ⟨fun j => if j = 1 then some ⟨1, 1, .noop⟩ else if j = 2 then some ⟨1, 2, .cfgAdd (some 3)⟩ else none,
   2, 0, 0, 2⟩

/-- **Incremental `config-after-append` parity.** Appending `cfg-rem 0` at `prev-index = 2` and
replaying only the batch gives the same `(voters, config-index)` as the full recomputation. -/
theorem wit_config_after_append_parity :
    ∃ st1 ln, Rwl2WalRecovery.merge memCfg [⟨2, 3, .cfgRem (some 0)⟩] 3 = some (st1, ln) ∧
      configAfterAppend (recomputeConfig [0, 1, 2] memCfg).1 (recomputeConfig [0, 1, 2] memCfg).2
        [0, 1, 2] false memCfg st1 2 [⟨2, 3, .cfgRem (some 0)⟩] = recomputeConfig [0, 1, 2] st1 ∧
      recomputeConfig [0, 1, 2] st1 = ([1, 2, 3], 3) ∧ recomputeConfig [0, 1, 2] memCfg = ([0, 1, 2, 3], 2) := by
  refine ⟨_, _, rfl, by decide, by decide, by decide⟩

/-- An in-memory follower of `{0, 1, 2}` in term 4. -/
def nd0 : Node := ⟨1, 4, .follower, some 0, [0, 1, 2], 0, 5, 5, 4, 3, 9, false⟩

/-- **§4.2.3 lease vote rejection trace.** After leader contact and three quiet ticks, a removed
server's `RequestVote` with term 9 is dropped (term 4 and the vote stay, no reply); after six quiet
ticks the lease has expired and the request is evaluated and granted at term 9. The same replica backed
by a store still drops it after six quiet ticks and grants it after ten. -/
theorem wit_lease_vote_rejection :
    (ticks 3 (resetLeaderContact nd0)).leaderIdle = 3 ∧
    onVoteReq (ticks 3 (resetLeaderContact nd0)) 7 9 5 4 = (ticks 3 (resetLeaderContact nd0), none) ∧
    (ticks 6 (resetLeaderContact nd0)).leaderIdle = 6 ∧
    (onVoteReq (ticks 6 (resetLeaderContact nd0)) 7 9 5 4).2 = some (9, true) ∧
    (onVoteReq (ticks 6 (resetLeaderContact { nd0 with store := true })) 7 9 5 4).2 = none ∧
    (onVoteReq (ticks 10 (resetLeaderContact { nd0 with store := true })) 7 9 5 4).2 = some (9, true) := by decide

/-- A removed leader of term 4 that committed its own removal steps down; a removed follower never
campaigns. -/
theorem wit_self_removal :
    (stepDownIfRemoved ⟨3, 4, .leader, some 3, [0, 1, 2], 6, 6, 6, 4, 0, 0, false⟩).role = .follower ∧
    (stepDownIfRemoved ⟨3, 4, .leader, some 3, [0, 1, 2], 6, 5, 6, 4, 0, 0, false⟩).role = .leader ∧
    (ticks 20 ⟨3, 4, .follower, none, [0, 1, 2], 6, 6, 6, 4, 0, 0, true⟩).term = 4 := by
  decide

/-- Single-step intersection on a concrete pair: majorities `{0, 1}` of `{0, 1, 2}` and
`{1, 2, 3}` of `{0, 1, 2, 3}` share voter `1`. -/
theorem wit_single_step_intersection :
    Maj [0, 1, 2] (fun v => decide (v ∈ [0, 1])) ∧ Maj (vAdd [0, 1, 2] 3) (fun v => decide (v ∈ [1, 2, 3])) ∧
    vAdd [0, 1, 2] 3 = [0, 1, 2, 3] ∧ (decide (1 ∈ [0, 1]) && decide (1 ∈ [1, 2, 3])) = true := by
  refine ⟨by unfold Maj; decide, by unfold Maj; decide, by decide, by decide⟩

end SingleServerMembership

namespace PackedWireAndRef
open RaftWalMembershipSafety

/-- **Packed boundary round trip.** The all-maximum reply decodes field by field. -/
theorem wit_packed_boundary_roundtrip :
    packedFrom 1152921504606846975 = 1023 ∧ packedTo 1152921504606846975 = 1023 ∧
    packedTerm 1152921504606846975 = 549755813887 ∧ packedOk 1152921504606846975 = true ∧
    packedMatch 288230376151711743 = 536870911 ∧ packedRound 288230376151711743 = 536870911 := by
  decide

/-- A concrete reply and its overflow fallback: `term = 2^39` goes full width and still arrives
exactly. -/
theorem wit_packed_overflow_fallback :
    sendAppendReply 2 1 549755813888 true 77 5 = .full 2 1 549755813888 true 77 5 ∧
    receive 1 (sendAppendReply 2 1 549755813888 true 77 5) = some (2, 549755813888, true, 77, 5) ∧
    receive 1 (sendAppendReply 2 1 7 true 77 5) = some (2, 7, true, 77, 5) ∧
    receive 3 (sendAppendReply 2 1 7 true 77 5) = none := by decide

/-- **Monotonic reference uniqueness trace.** Two callers race in `rt_acr_make_ref`: both load `1`,
caller 0 wins the CAS, caller 1's CAS fails, it retries with `2` and wins. The trace is reachable
and issues `1` then `2`: distinct, positive, strictly increasing. -/
theorem wit_make_ref_race :
    ∃ s, RefReach s ∧ s.issued = [2, 1] ∧ s.caller 0 = .done 1 ∧ s.caller 1 = .done 2 := by
  let s0 := RefSys.init
  let s1 : RefSys := { s0 with caller := upd s0.caller 0 (.trying 1) }
  let s2 : RefSys := { s1 with caller := upd s1.caller 1 (.trying 1) }
  let s3 : RefSys := ⟨2, upd s2.caller 0 (.done 1), [1], false⟩
  let s4 : RefSys := { s3 with caller := upd s3.caller 1 (.trying 2) }
  let s5 : RefSys := ⟨3, upd s4.caller 1 (.done 2), [2, 1], false⟩
  have h1 : RefReach s1 := RefReach.step _ _ RefReach.init (RefStep.load s0 0 rfl)
  have h2 : RefReach s2 := RefReach.step _ _ h1 (RefStep.load s1 1 rfl)
  have h3 : RefReach s3 := RefReach.step _ _ h2 (RefStep.casOk s2 0 1 rfl (by decide) rfl)
  have h4 : RefReach s4 := RefReach.step _ _ h3 (RefStep.casFail s3 1 1 rfl (by decide) (by decide))
  have h5 : RefReach s5 := RefReach.step _ _ h4 (RefStep.casOk s4 1 2 rfl (by decide) rfl)
  exact ⟨s5, h5, rfl, rfl, rfl⟩

/-- A stale reply in the mailbox is skipped: `await-reply 5` takes the reply for `5` behind the
stale reply for `4`, and `drain-stale` removes the stale one. -/
theorem wit_await_skips_stale :
    awaitReply 5 [.reply 4 10, .other, .reply 5 20] = some (.reply 5 20) ∧
    drainStale 5 [.reply 4 10, .other, .reply 5 20] = [.other, .reply 5 20] := by
  decide

end PackedWireAndRef

