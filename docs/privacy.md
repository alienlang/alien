# Alien Verified Privacy Guide (`privacy`, `mvc.privacy`)

**Alien Verified Privacy** provides practical, low-ceremony privacy enforcement across **UI views, live sync, AlienDW analytics, Alien-ML features, and AI prompts**, where **machine-checked Lean 4 proofs come free as a byproduct of writing your runtime privacy checks**.

It is designed as a direct, practical improvement over mainstream frameworks (Rails, Django, Next.js, Phoenix, Supabase RLS) without academic overhead: we intentionally **do not** impose differential privacy noise budgets or hermetic OS hypervisors.

> **Related docs:** [App Builder Guide](app-builder.md) · [AlienMVC User Guide](mvc.md) · [Privacy, WH & ML Design Spec](designs/ml/alien-privacy-wh-ml-design.md) · [AlienDB Guide](db.md) · [AlienDW Guide](dw.md) · [Alien-ML Guide](ml.md)

---

## 1. Core Idea: One Policy -> Runtime Checks + Free Lean 4 Proofs

In most frameworks, privacy rules are scattered across serializers, controller guards, ETL scripts, feature pipelines, and prompt templates, so private fields quietly leak whenever one code path forgets a filter.

In Alien, you declare **one `PrivacyPolicy` per table** in `lib/privacy/policy.aln` (`--caps none --strict-types`, `wasm32-web` clean):

```lisp
(import result :as res)
(import privacy.policy :as pol)

(def photo-policy () -> pol/PrivacyPolicy
  (match (pol/privacy-policy-new "alienpic_photo" 10 "creator-id"
           (list
             (pol/privacy-rule-new "id"            (pol/VIS-PUBLIC) 15 0 nil)
             (pol/privacy-rule-new "creator-id"    (pol/VIS-PUBLIC) 15 0 nil)
             (pol/privacy-rule-new "title"         (pol/VIS-PUBLIC) 23 0 t)
             (pol/privacy-rule-new "caption"       (pol/VIS-PUBLIC) 23 0 t)
             (pol/privacy-rule-new "private_notes" (pol/VIS-OWNER)  (pol/PURP-CORE) 0 nil)))
    ((res/Ok p) p)
    ((res/Err e) (error e))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
import result as res;

import privacy.policy as pol;

pub fn photo_policy() -> pol::privacypolicy {
  match
    pol::privacy_policy_new(
      "alienpic_photo",
      10,
      "creator-id",
      list(
        pol::privacy_rule_new("id", pol::vis_public(), 15, 0, nil),
        pol::privacy_rule_new("creator-id", pol::vis_public(), 15, 0, nil),
        pol::privacy_rule_new("title", pol::vis_public(), 23, 0, t),
        pol::privacy_rule_new("caption", pol::vis_public(), 23, 0, t),
        pol::privacy_rule_new(
          "private_notes",
          pol::vis_owner(),
          pol::purp_core(),
          0,
          nil
        )
      )
    )
  {
    res::ok(p) => p,
    res::err(e) => error(e),
  }
}
```

</details>

That single declaration automatically powers **four layers**:
1. **Runtime projection (`mvc-privacy-project-row`)**: Derives `owner-id` authoritatively from the DB row (`creator-id`, never from client input) and strips undeclared or unauthorized fields (deny-by-default).
2. **Sync, Warehouse, ML & AI gates**: `mvc-privacy-guard-sync-delta`, `mvc-dw-derive-schema` / `mvc-dw-project-snap`, `mvc-ml-validate-feature-spec`, and `mvc-ai-build-chat-prompt` all call the exact same extracted decision kernel.
3. **Startup sink audits (`mvc-privacy-audit-sink`)**: Rejects view/CDC/ML/AI field lists that reference disallowed fields before serving traffic.
4. **Free Lean 4 proofs (`privacy-emit-lean-cert` + `make verify-mvc`)**:
   - `build/alien-lean` mechanically extracts the real executable checker from `lib/privacy/policy.aln` into `bench/verify/privacy/PrivacyPolicyExtracted.lean`, and `bench/verify/privacy/PrivacySafety.lean` proves universal theorems (`P1`-`P9` and `P11`) directly over that extracted Alien code. `P10` covers a separate erasure model.
   - `privacy-emit-lean-cert` emits concrete, named Lean 4 theorems for your app's own fields with **zero Lean written by you** (see [`bench/verify/privacy/AlienPicPrivacyCert.lean`](../bench/verify/privacy/AlienPicPrivacyCert.lean)).

---

## 2. Closed Visibility Lattice & Purpose Bitmasks

### Visibility Codes (`vis`)

- **`VIS-PUBLIC`:**
  - **Code:** `0`
  - **Who May Read:** Anyone (including guests)
  - **Shared WH / ML Training Export?:** Allowed if purpose + consent match
- **`VIS-AUTH`:**
  - **Code:** `1`
  - **Who May Read:** Any authenticated viewer (`1 <= viewer-id <= 2^52 - 1`)
  - **Shared WH / ML Training Export?:** Allowed if purpose + consent match
- **`VIS-OWNER`:**
  - **Code:** `2`
  - **Who May Read:** **Strictly the owner ONLY** (`viewer-id == owner-id`; ignores all admin roles!)
  - **Shared WH / ML Training Export?:** **NEVER** (proved by `P4`)
- **`VIS-OWNER-OR-ROLE`:**
  - **Code:** `3`
  - **Who May Read:** Owner OR viewer holding all `req-roles` bits (`req-roles > 0`)
  - **Shared WH / ML Training Export?:** **NEVER** (proved by `P4`)
- **`VIS-ROLE`:**
  - **Code:** `4`
  - **Who May Read:** Viewer holding all `req-roles` bits (`req-roles > 0`)
  - **Shared WH / ML Training Export?:** **NEVER** (proved by `P4`)
- **`VIS-DENY` (or any other code):**
  - **Code:** `5`
  - **Who May Read:** Nobody (fail closed)
  - **Shared WH / ML Training Export?:** **NEVER** (proved by `P7`)

### Purpose Bits (`req-purpose`, Fixed by Each Sink)

- **`PURP-CORE`:**
  - **Bit:** `1`
  - **Sink:** Interactive UI, API responses, owner Sync
  - **Opt-In Consent (`req-consent = t`):** Always exempt (core operation never deadlocks)
- **`PURP-ANALYTICS`:**
  - **Bit:** `2`
  - **Sink:** AlienDW zero-ETL CDC & AQL analytics
  - **Opt-In Consent (`req-consent = t`):** Enforced when `req-consent = t`
- **`PURP-ML-RANKING`:**
  - **Bit:** `4`
  - **Sink:** Online RecSys scoring & filtered ANN
  - **Opt-In Consent (`req-consent = t`):** Enforced when `req-consent = t`
- **`PURP-ML-TRAINING`:**
  - **Bit:** `8`
  - **Sink:** Offline AlienDW -> Alien-ML matrix export
  - **Opt-In Consent (`req-consent = t`):** Enforced when `req-consent = t`
- **`PURP-AI-ASSIST`:**
  - **Bit:** `16`
  - **Sink:** Policy-checked record-field LLM prompt projection
  - **Opt-In Consent (`req-consent = t`):** Enforced when `req-consent = t`
- **`PURP-SECURITY`:**
  - **Bit:** `32`
  - **Sink:** Security audit & erasure verification
  - **Opt-In Consent (`req-consent = t`):** Always exempt (erasure/audit never deadlocks)

All masks are range-checked unconditionally inside the extracted kernel (`0 <= purposes/consent <= 63`, `0 <= roles <= 2^30 - 1`, single-bit purpose only), so negative sentinels like `-1` always fail closed.

---

## 3. Durable Erasure & Consent Withdrawal (`privacy.erasure`)

Level 2 stays completely decoupled from AlienDW and Alien-ML by persisting two reserved AlienDB tables:
- **Table `65510` (`_privacy_erased_subjects`)**: Restart-durable logical deny fence checked immediately by every read path across OLTP, Sync, AlienDW, and Alien-ML.
- **Table `65511` (`_privacy_cleanup_journal`)**: Persists target `(table_id, pk)` rows, `revoked_purpose_bit`, `required_sinks_mask` (`SINK-SYNC=1 | SINK-DW=2 | SINK-ML=4`), and `acked_sinks_mask`.

1. **Atomic OLTP Phase (`privacy-begin-erasure-disk`)**: Inside one `db.storage/disk-db-exec-txn-checked` transaction, writes `_privacy_erased_subjects[uid]`, persists the cleanup intent, and deletes OLTP rows. Even if the process crashes immediately before draining downstream sinks, reopening `DiskDb` preserves the deny fence and pending worklist.
2. **Idempotent Sink Drain**: Registered Sync, WH (`mvc-dw-view-apply-cleanup-intent`), and ML (`mvc-ml-evict-candidates-for-intent`) adapters drain targets and acknowledge their bit via `privacy-ack-cleanup-sink-disk`. Durable WH aggregates fail closed with `"dw-drain-pending"` until `SINK-DW` completes.
3. **Per-Purpose Consent Withdrawal**: Revoking `PURP-ANALYTICS`, `PURP-ML-RANKING`, or `PURP-ML-TRAINING` records `revoked_purpose_bit`. Draining checks live `(fxand live_consent_mask revoked_purpose_bit) == 0`, so consecutive revokes of two different purposes both run, while a re-granted purpose cleanly skips deletion and acknowledges its bit.
4. **Integrity Receipt (`privacy-issue-receipt`)**: Fails closed until `(fxand acked required) == required`, then emits a deterministic 64-char hex SHA-256 integrity digest.

---

## 4. Generating & Verifying Your Free Per-App Lean 4 Certificate

```lisp
;; Emit an Init-only Lean 4 certificate directly from your app's runtime policies:
(pol/privacy-emit-lean-cert "MyAppPrivacyCert" (list (my-photo-policy) (my-user-policy)))
```

In [`examples/alienpic/mvc/alienpic_privacy.aln`](../examples/alienpic/mvc/alienpic_privacy.aln), this one call generates all 47 theorems in [`bench/verify/privacy/AlienPicPrivacyCert.lean`](../bench/verify/privacy/AlienPicPrivacyCert.lean), including:
- `alienpic_photo_private_notes_only_owner`
- `alienpic_photo_private_notes_blocks_non_owner`
- `alienpic_photo_private_notes_never_in_warehouse_or_ml_train`
- `alienpic_photo_private_notes_never_in_public_sync`
- `alienpic_photo_private_notes_never_in_ml_ranking`
- `alienpic_photo_private_notes_never_in_ai_prompt`
- `alienpic_user_email_only_owner` (and all five sink-exclusion theorems)

Run `make verify-mvc` to re-extract `PrivacyPolicyExtracted.lean` byte-for-byte, verify `PrivacySafety.lean` (27 public theorems) and `AlienPicPrivacyCert.lean` (47 public theorems) with `lean -DwarningAsError=true`, and audit every theorem's axioms alongside `AlienMvcSafety.lean` (143 public theorems). It also plants faults in the policy kernel and requires the proofs to reject them.

---

## 5. Honest Scope Boundaries (Non-Goals)

- **No differential privacy or statistical re-identification defense** on public aggregate sums or counts.
- **No hermetic OS / side-channel / timing / compromised-root defense**.
- **Logical deletion vs physical reclamation**: Tombstones and `ALNDVD1` delete vectors immediately exclude erased subjects from live queries, sync, and ML; physical reclamation of historical stripes, WAL segments, backups, already-downloaded client copies, and already-trained model weights is out of scope.
- **AI free-text inputs**: `mvc-ai-build-chat-prompt` certifies structured record-field projection only; arbitrary free-text `system-prompt` and `user-instruction` strings remain caller-controlled.
  - Record-field names and values are neutralized before templating (every `<|` special-token opener is broken and CR/LF fold to spaces), so stored record text cannot open or close a Llama-3/ChatML turn or forge another `field: value` context line.
- **Policy certificates prove the decision rules** over the extracted kernel; sink audits and integration tests verify controllers invoke the gates.
