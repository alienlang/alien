# Lean 4 Proof Provenance Audit & 3-Tier Ratchet

This document defines Alien's canonical 3-tier Lean 4 proof provenance policy, toolchain pin, reusable `.pins` compatibility checker, and audit across all 318 `.lean` files in [`bench/verify/`](../../../bench/verify/) and [`lib/`](../../../lib/) (enumerating all 210 audited proof files individually and summarizing the 108 exempt generated/negative-fixture files by category and explicit manifest).

## Toolchain Pin & Enforcement Tooling

- **Repo-wide Lean 4 toolchain pin**: [`lean-toolchain`](../../../lean-toolchain) pins the default Elan toolchain to `leanprover/lean4:v4.36.0` (exact commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`), unifying default `make verify-*` runs under Lean 4.36.0 while keeping `LEAN=` overrides optional in `Makefile`.
- **Reusable `.pins` verifier**: [`bench/verify/check-lean-pins.aln`](../../../bench/verify/check-lean-pins.aln) verifies Wave 7/8 prefix-SHA-256 manifests (`AlienWebWave7Safety.pins`, `AlienWebWave8Safety.pins`), `(ml-mobile-pin ...)` manifests (`MlMobile{Layout,Plan,Quant}Proofs.pins`), `(db-mobile-pin ...)` manifests (`DbMobileProofs.pins`), and structured `(lean-pins ...)` (`AlienOSModel.pins`) or `key = value` manifests pinning live constants, struct offsets, enum tags, whole-prefix SHA-256 digests, and wired differential harnesses across `.aln`, `.h`, `.c`, `.cu`, `.cuh`, and `.lean` files (enforcing repo containment, C whole-file `#ifndef` include guards, lexical comment/string/char/guillemet/raw-string masking, C octal/unsigned/width rules, Lean balanced expressions and inner/declared integer width bounds, `O(N+K)` cached per-file symbol indexing, strict clause kinds, proof-binding `--expect-lean-file`, and failing closed on any 1-value mismatch or missing symbol).
  - Run all repo `.pins` checks (`DbMobileProofs.pins` + `MlMobile{Layout,Plan,Quant}Proofs.pins` + `AlienOSModel.pins` + `verify_touch_theorems.pins` + `AlienWebWave{7,8}Safety.pins`, 8/8 verified): `build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --all --require-lean`
  - Run built-in 137-case positive and negative tamper tests: `build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --self-test`
  - Fail closed when no `lean` binary is installed: pass `--require-lean` (default emits an explicit `[SKIP]` line when `lean` is absent while still verifying `lean-toolchain`)
- **3-tier provenance checker, auditor, and ratchet**: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (implemented in [`bench/verify/rv_provenance.aln`](../../../bench/verify/rv_provenance.aln)) provides:
  - Single-file fail-closed check: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-check <file.lean>`
  - Full repo human + JSON audit: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit`
  - Git-diff ratchet with raw-blob `GIT_DIR/info/attributes` + `git read-tree` / `checkout-index` `--head` snapshot, global wiring invalidation (including deleted extraction scripts), and complete `O(P + F)` reverse dependency index: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-ratchet origin/main [--head HEAD]`
  - Built-in 213-case positive and negative unit test suite: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-selftest`
  - Dedicated Make gate: `make verify-provenance` (runs `check-lean-pins --all --require-lean`, `--provenance-audit`, and [`tests/tooling/lean_provenance_test.aln`](../../../tests/tooling/lean_provenance_test.aln))

## 3-Tier Proof Provenance Specification

Every non-generated, non-negative-fixture `.lean` proof file under `bench/verify/` or `lib/` must carry exactly one `-- @alien-proof:` header in lines 1..30 (outside block comments, guillemets, and string/raw-string/char literals, with zero duplicate or late tags anywhere in the file). Once wired into `check_pre_push.aln` via `--provenance-ratchet`, all newly added `.lean` files (including renames/copies/type-changes), modified tagged proofs, and modified/deleted evidence or pinned source files (`.pins`, diff harnesses, extraction checks, pinned `.h`/`.aln` sources, and imported `*Extracted*.lean` modules) are gated fail-closed while domains burn down legacy untagged files:

- **`-- @alien-proof: extracted` (Tier 1: Mechanically Extracted Code Proofs)**
  - Must import at least one existing `*Extracted*.lean` module in Lean's top import section (resolved strictly within the proof's subsystem root) OR carry balanced top-level `-- BEGIN EXTRACTED` / `-- END EXTRACTED` markers outside strings and block comments.
  - Must be covered by a live extraction freshness check (`check-*-extraction.aln`, `os_spec_extract.aln`, `run_verify.aln`, or an explicit repo-contained wired `-- @alien-extraction-check: <path>` `.aln` script referencing the module by exact repo-relative path).
- **`-- @alien-proof: pinned-model` (Tier 2: Live-Pinned & Differentially Checked Model Proofs)**
  - Used for runtime, hardware, C11, or GPU models where pure `.aln` extraction is not applicable.
  - Must pass live execution of trusted [`check-lean-pins.aln`](../../../bench/verify/check-lean-pins.aln) on every referenced (`-- @alien-pins: <path>`) or sibling `<stem>.pins` manifest (verifying `--expect-lean-file <this-proof>` with `>= 1` non-tautological proof-binding clause beyond `lean-version`), and/or reference a dedicated repo-contained `.aln`/`.lean` differential harness (`-- @alien-diff-harness: <path>`, never self, `Makefile`, or `run_verify.aln`) wired in `Makefile` / `run_verify.aln` / `verif_targets.aln` that references this proof by exact repo-relative path (for `.aln` harnesses) or resides in the same directory and executes `import <Stem>` (for `.lean` harnesses).
- **`-- @alien-proof: design-spec` (Tier 3: Abstract Protocol, Math, or Architecture Specifications)**
  - Used for abstract protocol theorems, mathematical reference specs imported by extracted proofs, or machine-model comparison benchmarks.
  - Must never contain `-- BEGIN EXTRACTED` blocks or mechanical extraction generator headers (negated prose explaining a model is not extracted is allowed).
- **Strict exemption rules (zero basename wildcards)**:
  - Generated files (`94` files): either in the explicit static prelude/contract manifest (`AlienPrelude.lean`, `AlienSModel.lean`, `alien_extracted.lean`, `contracts_demo.lean`, `AdspCertificates.lean`, `MlMobile*Contracts.lean`) OR carrying a verified mechanical generator header in lines 1..10 (never hybrid files with inline `-- BEGIN EXTRACTED`) AND wired in live extraction runners.
  - Negative fixtures (`14` files): strictly enumerated by exact repo-relative path in the 14-file negative-fixture manifest inside [`bench/verify/rv_provenance.aln`](../../../bench/verify/rv_provenance.aln) (new files named `*Neg.lean` or `*_neg_*.lean` cannot bypass provenance checks).
  - Invalid, duplicate, or misplaced (`> line 30`) `-- @alien-proof:` headers fail closed even on exempt files.

## Snapshot Inventory Summary

- **Current repo-wide `--provenance-audit` snapshot** (`build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit`): `364` total `.lean` files (`114` generated/preludes, `2` support libs/tactics, `14` negative fixtures, `234` proof files audited: `83` tagged `extracted`, `7` tagged `pinned-model`, `16` tagged `design-spec`, `128` untagged-legacy, `0` invalid tags).
- **AlienOS `--typed` Extracted Proof Migration (Wave 1)**: added 3 new `--typed` generated modules (`OsRefKernelTypedExtracted.lean`, `OsSpecTypedExtracted.lean`, `OsFsFlashJournalTypedExtracted.lean`, 14 auto `*_aval_bridge` + 22 auto `*_spec` = 36 generated public theorems) and 3 new `-- @alien-proof: extracted` proof suites under [`bench/verify/os/typed_extract/`](../../../bench/verify/os/typed_extract/) (`OsRefKernelTypedProofs.lean` [13 public theorems over live runtime `lib/os_sys.aln` + `lib/os_vfs.aln`], `OsSpecTypedProofs.lean` [15 public theorems over the Layer-0 executable spec-mirror fixture `bench/verify/os/os_spec_extract.aln`], `OsFsFlashJournalTypedProofs.lean` [15 public theorems over live runtime `lib/os_hal_flash_ej.aln`], 43 handwritten + 36 generated = 79 new public theorems total, 0 `sorry`, 100% `#print axioms` audited), fixed `OsAccessSafety.lean`'s `[AValModel]` synthesis for `aCar_pair`/`aCdr_pair`/`filter_row_pred_eq`, and audited the 9 targeted Layer-0, SMP, Flash-Journal, and Vault `pinned-model`/`design-spec` modules honestly (`AlienOSModel.lean` stays `pinned-model`; `CapProofs`/`FrameProofs`/`IpcProofs`/`MovePageProofs`/`KernelInvariants`/`OsFsFlashJournalSafety`/`ConcurrentSmpProofs`/`OsVaultLockDag` stay `design-spec` as abstract state-machine/weak-memory/DAG specs, with `ConcurrentSmpProofs.lean` blocked on `alien-lean --alien-s` `fence-rw` lowering).
- **Original 318-file baseline breakdown** (preserved below for per-domain burn-down tracking):
  - **Total `.lean` files scanned in baseline**: `318` (`94` exempt generated outputs/preludes, `14` negative fixtures, `210` audited proof files)
  - **OS/XR domain totals after Wave 1**: `60` extracted (`59` tagged `-- @alien-proof: extracted`, including all 3 `bench/verify/os/typed_extract/*TypedProofs.lean` suites, + `1` untagged `EmbeddedKitProofs.lean`), `1` tagged `pinned-model` (`AlienOSModel.lean`), `14` tagged `design-spec`, `1` untagged (`InterlockFsm.lean`); **0 untagged** in `os/`, `os/typed_extract/`, `os_net_extract/`, `vault/`, `whole_v2..4/`, and `audio_rt/`.

## Currently Extracted Proof Files (99 in Baseline Breakdown)

These 99 files represent the original 318-file baseline's extracted proofs plus the 3 Wave 1 AlienOS `--typed` suites (`65` tagged `-- @alien-proof: extracted` in this baseline breakdown + `34` untagged legacy; the live repo-wide `--provenance-audit` snapshot above includes additional newer checked-codec and typed-pilot suites for `83` tagged + `34` untagged-legacy = `117` total extracted proof files). During legacy header burn-down, each domain adds `-- @alien-proof: extracted` to the remaining untagged files.

- **Core/ACR & Compiler** (10 files)
  - [`bench/verify/alien_proofs.lean`](../../../bench/verify/alien_proofs.lean): imports `alien_extracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (live `alien-lean` Workload 5 extraction)
  - [`bench/verify/alien_s/A64HalRefinementProofs.lean`](../../../bench/verify/alien_s/A64HalRefinementProofs.lean): imports `ExtractedA64Hal`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--alien-s-extract`)
  - [`bench/verify/alien_s/AlienFsS2Proofs.lean`](../../../bench/verify/alien_s/AlienFsS2Proofs.lean): imports `ExtractedAlienFsS2`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--alien-s-extract`)
  - [`bench/verify/alien_s/IsrAtomicsProofs.lean`](../../../bench/verify/alien_s/IsrAtomicsProofs.lean): imports `ExtractedIsrAtomics`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--alien-s-extract`)
  - [`bench/verify/alien_s/RuntimeLeavesProofs.lean`](../../../bench/verify/alien_s/RuntimeLeavesProofs.lean): imports `ExtractedRuntimeLeaves`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--alien-s-extract`)
  - [`bench/verify/codec/CodecEmitProof.lean`](../../../bench/verify/codec/CodecEmitProof.lean): imports `CodecEmitExtracted`; extraction check: [`bench/verify/codec/check-codec-extraction.aln`](../../../bench/verify/codec/check-codec-extraction.aln)
  - [`bench/verify/f32_math/F32MathProof.lean`](../../../bench/verify/f32_math/F32MathProof.lean): imports `F32MathExtracted`; extraction check: [`bench/verify/f32_math/check-f32-math-extraction.aln`](../../../bench/verify/f32_math/check-f32-math-extraction.aln)
  - [`bench/verify/swiss_map/SwissMapProof.lean`](../../../bench/verify/swiss_map/SwissMapProof.lean): imports `SwissMapExtracted`; extraction check: [`bench/verify/swiss_map/check-swiss-extraction.aln`](../../../bench/verify/swiss_map/check-swiss-extraction.aln)
  - [`bench/verify/zstd/ZstdFseHuffProof.lean`](../../../bench/verify/zstd/ZstdFseHuffProof.lean): imports `ZstdFseExtracted`; extraction check: [`bench/verify/zstd/check-zstd-extraction.aln`](../../../bench/verify/zstd/check-zstd-extraction.aln)
  - [`bench/verify/zstd/ZstdSeqFrameProof.lean`](../../../bench/verify/zstd/ZstdSeqFrameProof.lean): imports `ZstdFrameExtracted`; extraction check: [`bench/verify/zstd/check-zstd-extraction.aln`](../../../bench/verify/zstd/check-zstd-extraction.aln)
- **Quality/Crypto** (22 files)
  - [`bench/verify/asn1_checked/Asn1CheckedProof.lean`](../../../bench/verify/asn1_checked/Asn1CheckedProof.lean): imports `Asn1CheckedExtracted`; extraction check: [`bench/verify/asn1_checked/check-asn1-extraction.aln`](../../../bench/verify/asn1_checked/check-asn1-extraction.aln)
  - [`bench/verify/cbor_checked/CborCheckedProof.lean`](../../../bench/verify/cbor_checked/CborCheckedProof.lean): imports `CborCheckedExtracted`; extraction check: [`bench/verify/cbor_checked/check-cbor-extraction.aln`](../../../bench/verify/cbor_checked/check-cbor-extraction.aln)
  - [`bench/verify/crypto/AesCtExtractedProof.lean`](../../../bench/verify/crypto/AesCtExtractedProof.lean): imports `AesCtExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/ChaChaGhashExtractedProof.lean`](../../../bench/verify/crypto/ChaChaGhashExtractedProof.lean): imports `ChaChaGhashExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/Field25519ExtractedProof.lean`](../../../bench/verify/crypto/Field25519ExtractedProof.lean): imports `Field25519Extracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/MlDsaNttExtractedProof.lean`](../../../bench/verify/crypto/MlDsaNttExtractedProof.lean): imports `MlDsaNttExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/MlKemNttExtractedProof.lean`](../../../bench/verify/crypto/MlKemNttExtractedProof.lean): imports `MlKemNttExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/NoiseExtractedProof.lean`](../../../bench/verify/crypto/NoiseExtractedProof.lean): imports `NoiseExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/P256ExtractedProof.lean`](../../../bench/verify/crypto/P256ExtractedProof.lean): imports `P256Extracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/Poly1305ExtractedProof.lean`](../../../bench/verify/crypto/Poly1305ExtractedProof.lean): imports `Poly1305Extracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/Scalar25519ExtractedProof.lean`](../../../bench/verify/crypto/Scalar25519ExtractedProof.lean): imports `Scalar25519Extracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean`](../../../bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean): imports `TlsQuicKeyScheduleExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/crypto/TlsSansIoExtractedProof.lean`](../../../bench/verify/crypto/TlsSansIoExtractedProof.lean): imports `TlsSansIoExtracted`; extraction check: `bench/verify/crypto/check-*-extraction.aln` (8 scripts)
  - [`bench/verify/dns_checked/DnsCheckedProof.lean`](../../../bench/verify/dns_checked/DnsCheckedProof.lean): imports `DnsCheckedExtracted`; extraction check: [`bench/verify/dns_checked/check-dns-extraction.aln`](../../../bench/verify/dns_checked/check-dns-extraction.aln)
  - [`bench/verify/http2_checked/Http2CheckedProof.lean`](../../../bench/verify/http2_checked/Http2CheckedProof.lean): imports `Http2CheckedExtracted`; extraction check: [`bench/verify/http2_checked/check-http2-extraction.aln`](../../../bench/verify/http2_checked/check-http2-extraction.aln)
  - [`bench/verify/jwt_checked/JwtCheckedProof.lean`](../../../bench/verify/jwt_checked/JwtCheckedProof.lean): tagged `-- @alien-proof: extracted`, imports `JwtCheckedExtracted`; extraction check: [`bench/verify/jwt_checked/check-jwt-extraction.aln`](../../../bench/verify/jwt_checked/check-jwt-extraction.aln)
  - [`bench/verify/msgpack_checked/MsgpackCheckedProof.lean`](../../../bench/verify/msgpack_checked/MsgpackCheckedProof.lean): tagged `-- @alien-proof: extracted`, imports `MsgpackCheckedExtracted`; extraction check: [`bench/verify/msgpack_checked/check-msgpack-extraction.aln`](../../../bench/verify/msgpack_checked/check-msgpack-extraction.aln)
  - [`bench/verify/proto_checked/ProtoCheckedProof.lean`](../../../bench/verify/proto_checked/ProtoCheckedProof.lean): imports `ProtoCheckedExtracted`; extraction check: [`bench/verify/proto_checked/check-proto-extraction.aln`](../../../bench/verify/proto_checked/check-proto-extraction.aln)
  - [`bench/verify/quic_checked/QuicCheckedProof.lean`](../../../bench/verify/quic_checked/QuicCheckedProof.lean): imports `QuicCheckedExtracted`; extraction check: [`bench/verify/quic_checked/check-quic-extraction.aln`](../../../bench/verify/quic_checked/check-quic-extraction.aln)
  - [`bench/verify/tls13_checked/Tls13CheckedProof.lean`](../../../bench/verify/tls13_checked/Tls13CheckedProof.lean): imports `Tls13CheckedExtracted`; extraction check: [`bench/verify/tls13_checked/check-tls13-extraction.aln`](../../../bench/verify/tls13_checked/check-tls13-extraction.aln)
  - [`bench/verify/wire_checked/WireCheckedProof.lean`](../../../bench/verify/wire_checked/WireCheckedProof.lean): imports `WireCheckedExtracted`; extraction check: [`bench/verify/wire_checked/check-wire-extraction.aln`](../../../bench/verify/wire_checked/check-wire-extraction.aln)
  - [`bench/verify/ws_checked/WsCheckedProof.lean`](../../../bench/verify/ws_checked/WsCheckedProof.lean): imports `WsCheckedExtracted`; extraction check: [`bench/verify/ws_checked/check-ws-extraction.aln`](../../../bench/verify/ws_checked/check-ws-extraction.aln)
- **OS/XR** (60 files: 59 tagged `-- @alien-proof: extracted`, 1 untagged in `interlock`)
  - [`bench/verify/audio_rt/AdspHelpers.lean`](../../../bench/verify/audio_rt/AdspHelpers.lean): tagged `-- @alien-proof: extracted`, inline `-- BEGIN EXTRACTED` / `-- END EXTRACTED` block; extraction check: `Makefile` `verify-audio-rt` (`alien-lean --roots` byte-check)
  - [`bench/verify/interlock/EmbeddedKitProofs.lean`](../../../bench/verify/interlock/EmbeddedKitProofs.lean): imports `DspSignalExtracted`, `InterlockExtracted`, `Crc8FrameExtracted`, `PowerBudgetExtracted`; extraction check: `Makefile` `verify-interlock` (`tests/os/run_interlock_verify_test.aln`)
  - [`bench/verify/os/AlienOsDesktopEndToEnd.lean`](../../../bench/verify/os/AlienOsDesktopEndToEnd.lean): imports `OsUiAccessExtracted`, `OsUiHwSmExtracted`, `OsUiProtoSmExtracted`, `OsUiMediaSmExtracted`, `OsUiCompositorExtracted`, `OsUiSessionSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/AlienOsWlCert.lean`](../../../bench/verify/os/AlienOsWlCert.lean): imports `OsNetWlExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsAccessObligations.lean`](../../../bench/verify/os/OsAccessObligations.lean): imports `OsAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsAccessSafety.lean`](../../../bench/verify/os/OsAccessSafety.lean): imports `OsAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsBootAccessObligations.lean`](../../../bench/verify/os/OsBootAccessObligations.lean): imports `OsBootAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsBootAccessSafety.lean`](../../../bench/verify/os/OsBootAccessSafety.lean): imports `OsBootAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsBootCommitSafety.lean`](../../../bench/verify/os/OsBootCommitSafety.lean): imports `OsBootSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsBootCtlSafety.lean`](../../../bench/verify/os/OsBootCtlSafety.lean): imports `OsBootSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsBootM5Safety.lean`](../../../bench/verify/os/OsBootM5Safety.lean): imports `OsBootM5SmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsCapstoneBridge.lean`](../../../bench/verify/os/OsCapstoneBridge.lean): imports `ExtractedUnified`; extraction check: [`tests/os/run_os_capstone_verify_test.aln`](../../../tests/os/run_os_capstone_verify_test.aln) (`tools/os_unified_extract.aln --check`)
  - [`bench/verify/os/OsDevAccessObligations.lean`](../../../bench/verify/os/OsDevAccessObligations.lean): imports `OsDevAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsDevAccessSafety.lean`](../../../bench/verify/os/OsDevAccessSafety.lean): imports `OsDevAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsInitSafety.lean`](../../../bench/verify/os/OsInitSafety.lean): imports `OsBootSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsKeystoreSafety.lean`](../../../bench/verify/os/OsKeystoreSafety.lean): imports `OsBootSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetAccessBridge.lean`](../../../bench/verify/os/OsNetAccessBridge.lean): imports `OsAccessExtracted`, `OsNetAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetAccessObligations.lean`](../../../bench/verify/os/OsNetAccessObligations.lean): imports `OsNetAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetAccessSafety.lean`](../../../bench/verify/os/OsNetAccessSafety.lean): imports `OsNetAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetBrowserTabSafety.lean`](../../../bench/verify/os/OsNetBrowserTabSafety.lean): imports `OsNetBrowserTabExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetFreestandingBridge.lean`](../../../bench/verify/os/OsNetFreestandingBridge.lean): imports `OsNetAccessExtracted`, `ExtractedOsNetFreestanding`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetH3Safety.lean`](../../../bench/verify/os/OsNetH3Safety.lean): tagged `-- @alien-proof: extracted`, imports `OsNetH3Extracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os_net_extract/OsNetHardeningExtractionProofs.lean`](../../../bench/verify/os_net_extract/OsNetHardeningExtractionProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsNetHardeningExtracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) + [`bench/verify/check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln) (`NHE1..NHE4`)
  - [`bench/verify/os/OsNetIpv6Safety.lean`](../../../bench/verify/os/OsNetIpv6Safety.lean): imports `OsNetIpv6Extracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetQuicSafety.lean`](../../../bench/verify/os/OsNetQuicSafety.lean): imports `OsNetQuicExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetTcpSafety.lean`](../../../bench/verify/os/OsNetTcpSafety.lean): imports `OsNetTcpExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetTcpSrvSafety.lean`](../../../bench/verify/os/OsNetTcpSrvSafety.lean): imports `OsNetTcpSrvExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetTlsNativeSafety.lean`](../../../bench/verify/os/OsNetTlsNativeSafety.lean): imports `OsNetTlsNativeExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetWlObligations.lean`](../../../bench/verify/os/OsNetWlObligations.lean): imports `OsNetWlExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetWlSafety.lean`](../../../bench/verify/os/OsNetWlSafety.lean): tagged `-- @alien-proof: extracted`, imports `OsNetWlExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os_net_extract/OsNetWlSmExtractionProofs.lean`](../../../bench/verify/os_net_extract/OsNetWlSmExtractionProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsNetWlSmExtracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) + [`bench/verify/check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln) (`WSME1..WSME4`)
  - [`bench/verify/os/OsNetWlV4CompSafety.lean`](../../../bench/verify/os/OsNetWlV4CompSafety.lean): tagged `-- @alien-proof: extracted`, imports `OsNetWlV4CompExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsNetWlV4Safety.lean`](../../../bench/verify/os/OsNetWlV4Safety.lean): tagged `-- @alien-proof: extracted`, imports `OsNetWlExtracted`, `OsNetWlV4Extracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os_net_extract/OsNetWlV4SmExtractionProofs.lean`](../../../bench/verify/os_net_extract/OsNetWlV4SmExtractionProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsNetWlV4SmExtracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) + [`bench/verify/check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln) (`WSM4E1..WSM4E4`)
  - [`bench/verify/os/OsUiAccessObligations.lean`](../../../bench/verify/os/OsUiAccessObligations.lean): imports `OsUiAccessExtracted`, `OsAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiAccessSafety.lean`](../../../bench/verify/os/OsUiAccessSafety.lean): imports `OsUiAccessExtracted`, `OsAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiCompositorSafety.lean`](../../../bench/verify/os/OsUiCompositorSafety.lean): imports `OsUiCompositorExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiHwSmSafety.lean`](../../../bench/verify/os/OsUiHwSmSafety.lean): imports `OsUiHwSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiMediaSmSafety.lean`](../../../bench/verify/os/OsUiMediaSmSafety.lean): imports `OsUiMediaSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiProtoSmSafety.lean`](../../../bench/verify/os/OsUiProtoSmSafety.lean): imports `OsUiProtoSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiSessionSmSafety.lean`](../../../bench/verify/os/OsUiSessionSmSafety.lean): imports `OsUiSessionSmExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsUiV2SmSafety.lean`](../../../bench/verify/os/OsUiV2SmSafety.lean): imports `OsUiV2SmExtracted`, `OsBootAccessExtracted`, `OsUiAccessExtracted`, `OsAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsWholeSystemObligations.lean`](../../../bench/verify/os/OsWholeSystemObligations.lean): imports `OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetAccessExtracted`, `OsUiAccessExtracted`, `OsDevAccessExtracted`, `OsBootAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/OsWholeSystemSafety.lean`](../../../bench/verify/os/OsWholeSystemSafety.lean): imports `OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetAccessExtracted`, `OsUiAccessExtracted`, `OsDevAccessExtracted`, `OsBootAccessExtracted`; extraction check: [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln)
  - [`bench/verify/os/extract/S1RefinementProofs.lean`](../../../bench/verify/os/extract/S1RefinementProofs.lean): imports `ExtractedS1`; extraction check: [`tests/run_os_extract_lean_test.aln`](../../../tests/run_os_extract_lean_test.aln) (`Makefile` `verify-os-extract`)
  - [`bench/verify/os/extract/UnifiedRefinementProofs.lean`](../../../bench/verify/os/extract/UnifiedRefinementProofs.lean): imports `ExtractedUnified`; extraction check: [`tests/os/run_os_unified_extract_test.aln`](../../../tests/os/run_os_unified_extract_test.aln) (`Makefile` `verify-os-unified-extract`)
  - [`bench/verify/os/typed_extract/OsFsFlashJournalTypedProofs.lean`](../../../bench/verify/os/typed_extract/OsFsFlashJournalTypedProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsFsFlashJournalTypedExtracted` (`--typed` from `lib/os_hal_flash_ej.aln`) + `OsFsFlashJournalSafety`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`Makefile` `verify-os-typed-extract` / `verify-alienfs`, `FJE1..FJE15`)
  - [`bench/verify/os/typed_extract/OsRefKernelTypedProofs.lean`](../../../bench/verify/os/typed_extract/OsRefKernelTypedProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsRefKernelTypedExtracted` (`--typed` from `lib/os_sys.aln` + `lib/os_vfs.aln`) + `AlienOSModel`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`Makefile` `verify-os-typed-extract` / `verify-os`, `RK1..RK13`)
  - [`bench/verify/os/typed_extract/OsSpecTypedProofs.lean`](../../../bench/verify/os/typed_extract/OsSpecTypedProofs.lean): tagged `-- @alien-proof: extracted`, imports `OsSpecTypedExtracted` (`--typed` from `bench/verify/os/os_spec_extract.aln`) + `AlienOSModel`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`Makefile` `verify-os-typed-extract` / `verify-os`, `OSP1..OSP15`)
  - [`bench/verify/vault/AlienOsVaultCert.lean`](../../../bench/verify/vault/AlienOsVaultCert.lean): imports `OsVaultExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultExtSafety.lean`](../../../bench/verify/vault/OsVaultExtSafety.lean): imports `OsVaultExtExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultObligations.lean`](../../../bench/verify/vault/OsVaultObligations.lean): imports `OsVaultExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultPqSafety.lean`](../../../bench/verify/vault/OsVaultPqSafety.lean): imports `OsVaultPqExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultSafety.lean`](../../../bench/verify/vault/OsVaultSafety.lean): imports `OsVaultExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultStateSafety.lean`](../../../bench/verify/vault/OsVaultStateSafety.lean): imports `OsVaultSmExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultV2Safety.lean`](../../../bench/verify/vault/OsVaultV2Safety.lean): imports `OsVaultV2Extracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/vault/OsVaultV2StateSafety.lean`](../../../bench/verify/vault/OsVaultV2StateSafety.lean): imports `OsVaultV2SmExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/whole_v2/OsWholeSystemSafetyV2.lean`](../../../bench/verify/whole_v2/OsWholeSystemSafetyV2.lean): imports `OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetWlExtracted`, `OsVaultExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/whole_v3/OsWholeSystemSafetyV3.lean`](../../../bench/verify/whole_v3/OsWholeSystemSafetyV3.lean): imports `OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetIpv6Extracted`, `OsNetTcpSrvExtracted`, `OsVaultV2Extracted`, `OsUiV2SmExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
  - [`bench/verify/whole_v4/OsWholeSystemSafetyV4.lean`](../../../bench/verify/whole_v4/OsWholeSystemSafetyV4.lean): imports `OsWholeSystemV4Extracted`, `OsNetAccessExtracted`, `OsDevAccessExtracted`, `OsVaultPqExtracted`, `OsNetWlV4Extracted`, `OsNetTcpExtracted`, `OsNetTlsNativeExtracted`, `OsNetQuicExtracted`, `OsNetH3Extracted`, `OsBootM5SmExtracted`, `OsUiMediaSmExtracted`, `OsUiSessionSmExtracted`; extraction check: `Makefile` `verify-os-extract` / `verify-os-whole`
- **Mobile/Web/DB** (7 files)
  - [`bench/verify/db/AlienDbExtractedProof.lean`](../../../bench/verify/db/AlienDbExtractedProof.lean): imports `AlienDbExtracted`; extraction check: [`bench/verify/db/check-db-extraction.aln`](../../../bench/verify/db/check-db-extraction.aln)
  - [`bench/verify/db_mobile/DbMobileExtractedProof.lean`](../../../bench/verify/db_mobile/DbMobileExtractedProof.lean): tagged `-- @alien-proof: extracted`, imports `DbMobileExtracted`; extraction check: [`bench/verify/db_mobile/check-db-mobile-extraction.aln`](../../../bench/verify/db_mobile/check-db-mobile-extraction.aln)
  - [`bench/verify/game/GameProofs.lean`](../../../bench/verify/game/GameProofs.lean): imports `GameExtracted`; extraction check: [`bench/verify/game/check-game-extraction.aln`](../../../bench/verify/game/check-game-extraction.aln)
  - [`bench/verify/media/MediaProofs.lean`](../../../bench/verify/media/MediaProofs.lean): tagged `-- @alien-proof: extracted`, imports `MediaExtracted`; extraction check: [`bench/verify/media/check-media-extraction.aln`](../../../bench/verify/media/check-media-extraction.aln)
  - [`bench/verify/privacy/PrivacySafety.lean`](../../../bench/verify/privacy/PrivacySafety.lean): imports `PrivacyPolicyExtracted`; extraction check: `Makefile` `verify-mvc` (live privacy cert re-emission)
  - [`bench/verify/touch/TouchExtractedProof.lean`](../../../bench/verify/touch/TouchExtractedProof.lean): tagged `-- @alien-proof: extracted`, imports `TouchExtracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--touch-extract`)
  - [`bench/verify/touch_kit/TouchKitExtractedProof.lean`](../../../bench/verify/touch_kit/TouchKitExtractedProof.lean): tagged `-- @alien-proof: extracted`, imports `TouchKitExtracted`; extraction check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (`--touch-kit-extract`)

## Currently Pinned-Model Proof Files (16)

These proof files already pair hand-written models with a live `.pins` file, elaborated obligation manifest, or differential planner/conformance harness (6 tagged `-- @alien-proof: pinned-model`, 10 untagged legacy). During legacy header burn-down, each domain adds `-- @alien-proof: pinned-model` plus explicit `-- @alien-pins:` / `-- @alien-diff-harness:` tags.

- **ML/GPU** (11 files)
  - [`bench/verify/dw_gpu/DwArenaProofs.lean`](../../../bench/verify/dw_gpu/DwArenaProofs.lean): covered by [`bench/verify/dw_gpu/diff_planner_check.lean`](../../../bench/verify/dw_gpu/diff_planner_check.lean)
  - [`bench/verify/dw_gpu/diff_planner_check.lean`](../../../bench/verify/dw_gpu/diff_planner_check.lean): live differential planner check (`rfl`)
  - [`bench/verify/ml_mobile/MlMobileLayoutProofs.lean`](../../../bench/verify/ml_mobile/MlMobileLayoutProofs.lean): elaborated obligation SHA-256 manifest via [`bench/verify/ml_mobile/check_manifest.aln`](../../../bench/verify/ml_mobile/check_manifest.aln)
  - [`bench/verify/ml_mobile/MlMobilePlanProofs.lean`](../../../bench/verify/ml_mobile/MlMobilePlanProofs.lean): elaborated obligation SHA-256 manifest via [`bench/verify/ml_mobile/check_manifest.aln`](../../../bench/verify/ml_mobile/check_manifest.aln)
  - [`bench/verify/ml_mobile/MlMobileQuantProofs.lean`](../../../bench/verify/ml_mobile/MlMobileQuantProofs.lean): elaborated obligation SHA-256 manifest via [`bench/verify/ml_mobile/check_manifest.aln`](../../../bench/verify/ml_mobile/check_manifest.aln)
  - [`bench/verify/train/TrainArenaProofs.lean`](../../../bench/verify/train/TrainArenaProofs.lean): covered by [`bench/verify/train/diff_planner_check.lean`](../../../bench/verify/train/diff_planner_check.lean)
  - [`bench/verify/train/TrainLoraGrpoProofs.lean`](../../../bench/verify/train/TrainLoraGrpoProofs.lean): covered by [`bench/verify/train/diff_planner_check.lean`](../../../bench/verify/train/diff_planner_check.lean)
  - [`bench/verify/train/diff_planner_check.lean`](../../../bench/verify/train/diff_planner_check.lean): live differential planner check (`rfl`)
  - [`bench/verify/vlm/VlmArenaProofs.lean`](../../../bench/verify/vlm/VlmArenaProofs.lean): 3-way live conformance via [`bench/verify/vlm/check_vlm_conformance.aln`](../../../bench/verify/vlm/check_vlm_conformance.aln) + [`bench/verify/vlm/diff_planner_check.lean`](../../../bench/verify/vlm/diff_planner_check.lean)
  - [`bench/verify/vlm/VlmGeometryProofs.lean`](../../../bench/verify/vlm/VlmGeometryProofs.lean): 3-way live conformance via [`bench/verify/vlm/check_vlm_conformance.aln`](../../../bench/verify/vlm/check_vlm_conformance.aln) + [`bench/verify/vlm/diff_planner_check.lean`](../../../bench/verify/vlm/diff_planner_check.lean)
  - [`bench/verify/vlm/diff_planner_check.lean`](../../../bench/verify/vlm/diff_planner_check.lean): live differential planner check (`rfl`) + [`bench/verify/vlm/check_vlm_conformance.aln`](../../../bench/verify/vlm/check_vlm_conformance.aln)
- **OS/XR** (1 file: tagged `-- @alien-proof: pinned-model`)
  - [`bench/verify/os/AlienOSModel.lean`](../../../bench/verify/os/AlienOSModel.lean): tagged `-- @alien-proof: pinned-model`, [`bench/verify/os/AlienOSModel.pins`](../../../bench/verify/os/AlienOSModel.pins) (8 live `lib/os_sys.aln` `os-right-*` constants + whole-prefix SHA-256) + [`tests/run_os_formal_test.aln`](../../../tests/run_os_formal_test.aln) (40-case live `lib/os_ref.aln` `ref-cap-derive`/`ref-cap-revoke` <-> Lean 4 `AlienOSModel.lean` `#eval` differential parity + real `cap_derive` escalation source-mutant kill)
- **Mobile/Web/DB** (4 files)
  - [`bench/verify/db_mobile/DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean): tagged `-- @alien-proof: pinned-model`, [`bench/verify/db_mobile/DbMobileProofs.pins`](../../../bench/verify/db_mobile/DbMobileProofs.pins) + [`bench/verify/db_mobile/check-db-mobile-vectors.aln`](../../../bench/verify/db_mobile/check-db-mobile-vectors.aln)
  - [`lib/touch/verify_touch_theorems.lean`](../../../lib/touch/verify_touch_theorems.lean): tagged `-- @alien-proof: pinned-model`, [`lib/touch/verify_touch_theorems.pins`](../../../lib/touch/verify_touch_theorems.pins) + [`tests/touch/test_wave1c_verify.aln`](../../../tests/touch/test_wave1c_verify.aln)
  - [`bench/verify/web/AlienWebWave7Safety.lean`](../../../bench/verify/web/AlienWebWave7Safety.lean): [`bench/verify/web/AlienWebWave7Safety.pins`](../../../bench/verify/web/AlienWebWave7Safety.pins) + generated differential vectors
  - [`bench/verify/web/AlienWebWave8Safety.lean`](../../../bench/verify/web/AlienWebWave8Safety.lean): [`bench/verify/web/AlienWebWave8Safety.pins`](../../../bench/verify/web/AlienWebWave8Safety.pins) + generated differential vectors

## Tagged Design-Spec Proof Files (16)

These proof files are explicitly tagged `-- @alien-proof: design-spec` because they formalize abstract protocol, architecture, or model-level security specifications rather than extracted `.aln` implementations or runtime-pinned hardware models:

- **OS/XR** (14 files)
  - [`bench/verify/os/CapProofs.lean`](../../../bench/verify/os/CapProofs.lean): abstract capability attenuation, revocation, and confinement proofs (T1/T2) over pinned `AlienOSModel` (live `lib/os_sys.aln` rights/counter guards extracted in `OsRefKernelTypedProofs.lean`; Layer-0 spec-mirror epoch/clamping guards extracted from `bench/verify/os/os_spec_extract.aln` in `OsSpecTypedProofs.lean`)
  - [`bench/verify/os/FrameProofs.lean`](../../../bench/verify/os/FrameProofs.lean): abstract physical-frame ownership and W^X exclusivity proofs (T4/T5) over pinned `AlienOSModel` (Layer-0 spec-mirror bitmap/conservation/W^X guards extracted from `bench/verify/os/os_spec_extract.aln` in `OsSpecTypedProofs.lean`)
  - [`bench/verify/os/IpcProofs.lean`](../../../bench/verify/os/IpcProofs.lean): abstract IPC channel capability and message-delivery proofs (T6/T7) over pinned `AlienOSModel` (Layer-0 spec-mirror SPSC ring/slot guards extracted from `bench/verify/os/os_spec_extract.aln` in `OsSpecTypedProofs.lean`)
  - [`bench/verify/os/MovePageProofs.lean`](../../../bench/verify/os/MovePageProofs.lean): abstract zero-copy move-page atomic transfer and detachment proofs (T8..T14) over pinned `AlienOSModel` (Layer-0 spec-mirror `access_page` 5-way dispatch extracted from `bench/verify/os/os_spec_extract.aln` in `OsSpecTypedProofs.lean`)
  - [`bench/verify/os/KernelInvariants.lean`](../../../bench/verify/os/KernelInvariants.lean): abstract whole-kernel inductive safety, partition isolation, and runtime invariant specs (T3, T15..T38) over pinned `AlienOSModel` (live `lib/os_sys.aln` + `lib/os_vfs.aln` rights/path guards extracted in `OsRefKernelTypedProofs.lean`; Layer-0 spec-mirror generation/reclaim guards extracted from `bench/verify/os/os_spec_extract.aln` in `OsSpecTypedProofs.lean`)
  - [`bench/verify/os/extract/ConcurrentSmpProofs.lean`](../../../bench/verify/os/extract/ConcurrentSmpProofs.lean): abstract concurrent SMP spinlock, IPI TLB shootdown, and page-table invariants (`examples/alien_os/smp_net_x64/net_emit.aln` uses `fence-rw`, pending `alien-lean --alien-s` fence lowering)
  - [`bench/verify/os/OsFsFlashJournalSafety.lean`](../../../bench/verify/os/OsFsFlashJournalSafety.lean): abstract AOSEJ2 v2.6 restart-closure, torn-write budget, and commit-order protocol proofs (EJ1..EJ8; companion BFS model check in `run_flash_journal_model_check.aln`; live `lib/os_hal_flash_ej.aln` geometry/record/fence/error-selector guards extracted and bridged to `PoolInv`/`keyBlockWriteAdmit`/terminal-RO selector in `OsFsFlashJournalTypedProofs.lean`)
  - [`bench/verify/os/OsNetHardeningSafety.lean`](../../../bench/verify/os/OsNetHardeningSafety.lean): protocol-level QUIC OOO reassembly, HPACK Huffman/header/dynamic-table, and SYN-cookie state-machine specs (NH1..NH18; extracted runtime constant/helper correspondence is proved separately in `OsNetHardeningExtractionProofs.lean`)
  - [`bench/verify/os/OsNetWlSmSafety.lean`](../../../bench/verify/os/OsNetWlSmSafety.lean): protocol-level wireless v3 RadioGate, BLE handle/TX-gate, WPAN counter, and WWAN sequence state-machine specs (WSM1..WSM20; extracted runtime constant/helper correspondence is proved separately in `OsNetWlSmExtractionProofs.lean`)
  - [`bench/verify/os/OsNetWlV4SmSafety.lean`](../../../bench/verify/os/OsNetWlV4SmSafety.lean): protocol-level wireless v4 multi-peripheral BLE, vault bond, and failover state-machine specs (WSM4_1..WSM4_10; extracted runtime constant/helper correspondence is proved separately in `OsNetWlV4SmExtractionProofs.lean`)
  - [`bench/verify/vault/OsVaultLockDag.lean`](../../../bench/verify/vault/OsVaultLockDag.lean): abstract Vault 5-lock DAG acyclicity and deadlock-freedom theorem
  - [`bench/verify/audio_rt/AdspPhase2.lean`](../../../bench/verify/audio_rt/AdspPhase2.lean): standalone parametric RT audio ring and DSP scheduler contract proofs
  - [`bench/verify/audio_rt/AdspPhase3.lean`](../../../bench/verify/audio_rt/AdspPhase3.lean): standalone parametric RNNoise, Opus, Win64, CLAP, MPE, and GEMV ABI contract proofs
  - [`bench/verify/audio_rt/AdspWave345.lean`](../../../bench/verify/audio_rt/AdspWave345.lean): standalone parametric RT audio Wave 3-5 scheduler and lock-free contract proofs
- **Mobile/Web/DB** (1 file)
  - [`lib/browser/verify_sec_theorems.lean`](../../../lib/browser/verify_sec_theorems.lean): companion model-level security proofs for AlienBrowser capability lattice, pixel budget, BIPC stream bounds, and V12 admission invariants
- **Core/ACR** (1 file)
  - [`bench/verify/acr/LifecycleWave2Safety.lean`](../../../bench/verify/acr/LifecycleWave2Safety.lean): Issue #7 Wave 2 ACR lifecycle design models (atomic spawn-link no-orphan and exit-reason propagation, amortized dead-watcher monitor sweep bound with descriptor-keyed registration identity, node creation epoch non-aliasing, packed (epoch, id) allocation with check-and-insert publication, per-actor node overflow isolation without byte-budget reservation) with negative controls

## Currently Unpinned Legacy Hand-Written Models & Design-Specs (83)

Grouped by owning Domain Sub-Orchestrator with each file's target burn-down tier (`extracted` for pure `.aln` logic, `pinned-model` for runtime/C11/hardware/GPU models, or `design-spec` for abstract protocol/math/architecture theorems):

### Core/ACR & Compiler (45 files: 7 `extracted`, 28 `pinned-model`, 10 `design-spec`)

- [`bench/verify/acr/A64PreemptSafe.lean`](../../../bench/verify/acr/A64PreemptSafe.lean)
  - Target tier: `pinned-model`
  - Rationale: AArch64 preemption safepoint ABI and register-frame constants
- [`bench/verify/acr/AcrProtocols.lean`](../../../bench/verify/acr/AcrProtocols.lean)
  - Target tier: `design-spec`
  - Rationale: abstract ACR actor protocol safety theorems
- [`bench/verify/acr/AdaptiveNurseryEpollH3Safety.lean`](../../../bench/verify/acr/AdaptiveNurseryEpollH3Safety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime nursery, epoll, and H3 pool constants
- [`bench/verify/acr/ChaseLevDequeSafety.lean`](../../../bench/verify/acr/ChaseLevDequeSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime work-stealing deque layout and capacity constants
- [`bench/verify/acr/CrdtSec.lean`](../../../bench/verify/acr/CrdtSec.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` CRDT strong eventual consistency logic in `lib/crdt.aln`
- [`bench/verify/acr/DirectHandoff.lean`](../../../bench/verify/acr/DirectHandoff.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime ACR direct handoff scheduler invariants
- [`bench/verify/acr/DirtyIoOffloadSafety.lean`](../../../bench/verify/acr/DirtyIoOffloadSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime dirty I/O pool queue and state-tag constants
- [`bench/verify/acr/GcSemiSpaceSafety.lean`](../../../bench/verify/acr/GcSemiSpaceSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime two-generation semi-space GC layout constants
- [`bench/verify/acr/PreemptSafe.lean`](../../../bench/verify/acr/PreemptSafe.lean)
  - Target tier: `pinned-model`
  - Rationale: x86-64 preemption safepoint ABI and stack constants
- [`bench/verify/acr/QuicH2Safety.lean`](../../../bench/verify/acr/QuicH2Safety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` QUIC/HTTP2 state logic (wire codecs already extracted)
- [`bench/verify/acr/RaftSafety.lean`](../../../bench/verify/acr/RaftSafety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` Raft election and log-matching logic in `lib/raft.aln`
- [`bench/verify/acr/RaftWalMembershipSafety.lean`](../../../bench/verify/acr/RaftWalMembershipSafety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` Raft WAL and joint-membership logic
- [`bench/verify/acr/SessionSafety.lean`](../../../bench/verify/acr/SessionSafety.lean)
  - Target tier: `design-spec`
  - Rationale: abstract session-type protocol safety theorems
- [`bench/verify/acr/SlabDetachment.lean`](../../../bench/verify/acr/SlabDetachment.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime slab allocator detachment constants
- [`bench/verify/acr/TemplateDeltaLaneSafety.lean`](../../../bench/verify/acr/TemplateDeltaLaneSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime template/delta lane framing constants
- [`bench/verify/acr/TreeShakePoolSafety.lean`](../../../bench/verify/acr/TreeShakePoolSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime pool tree-shaking layout constants
- [`bench/verify/acr/UringPbufSafety.lean`](../../../bench/verify/acr/UringPbufSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: Linux `io_uring` provided-buffer ring layout constants
- [`bench/verify/acr/UringSendZcSafety.lean`](../../../bench/verify/acr/UringSendZcSafety.lean)
  - Target tier: `pinned-model`
  - Rationale: Linux `io_uring` zero-copy send ring lifecycle constants
- [`bench/verify/alien_actor_sandbox_proofs.lean`](../../../bench/verify/alien_actor_sandbox_proofs.lean)
  - Target tier: `pinned-model`
  - Rationale: Linux seccomp-bpf and FD-table isolation constants
- [`bench/verify/alien_compiler_proofs.lean`](../../../bench/verify/alien_compiler_proofs.lean)
  - Target tier: `design-spec`
  - Rationale: abstract compiler pass translation-validation theorems
- [`bench/verify/alien_gc_hamt_proofs.lean`](../../../bench/verify/alien_gc_hamt_proofs.lean)
  - Target tier: `pinned-model`
  - Rationale: runtime GC and HAMT bitmask/layout constants
- [`bench/verify/alien_macro_proofs.lean`](../../../bench/verify/alien_macro_proofs.lean)
  - Target tier: `design-spec`
  - Rationale: abstract hygienic `defmacro` staging soundness theorems
- [`bench/verify/alien_opt_rules.lean`](../../../bench/verify/alien_opt_rules.lean)
  - Target tier: `pinned-model`
  - Rationale: E-graph algebraic rewrite laws cross-checked via `opt_law_obligations.aln`
- [`bench/verify/alien_s/DualBodyLeafContract.lean`](../../../bench/verify/alien_s/DualBodyLeafContract.lean)
  - Target tier: `design-spec`
  - Rationale: abstract dual-body verified hardware leaf refinement contract
- [`bench/verify/alien_security_invariants.lean`](../../../bench/verify/alien_security_invariants.lean)
  - Target tier: `pinned-model`
  - Rationale: W^X, capability bitmasks, and runtime security constants
- [`bench/verify/c_model_proofs.lean`](../../../bench/verify/c_model_proofs.lean)
  - Target tier: `design-spec`
  - Rationale: apples-to-apples C11 machine-model Workload 5 benchmark spec
- [`bench/verify/otel/OtelContextProofs.lean`](../../../bench/verify/otel/OtelContextProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` W3C Trace Context and Baggage in `lib/otel/core.aln`
- [`bench/verify/otel/OtelProtoProofs.lean`](../../../bench/verify/otel/OtelProtoProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` OTLP v1.3.2 wire encoding in `lib/otel/`
- [`bench/verify/otel/OtelRingModel.lean`](../../../bench/verify/otel/OtelRingModel.lean)
  - Target tier: `pinned-model`
  - Rationale: wait-free SPSC span ring ABI and capacity constants
- [`bench/verify/otel/OtelSamplerProofs.lean`](../../../bench/verify/otel/OtelSamplerProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` OTel sampler decision logic in `lib/otel/`
- [`bench/verify/tv/TvCheckAlloc.lean`](../../../bench/verify/tv/TvCheckAlloc.lean)
  - Target tier: `pinned-model`
  - Rationale: Rideau-Leroy register-allocation validator constants + TV differential suite
- [`bench/verify/tv/TvCheckReshape.lean`](../../../bench/verify/tv/TvCheckReshape.lean)
  - Target tier: `pinned-model`
  - Rationale: origin-map CFG-reshaping validator constants + TV differential suite
- [`bench/verify/tv/TvCompose.lean`](../../../bench/verify/tv/TvCompose.lean)
  - Target tier: `design-spec`
  - Rationale: abstract end-to-end translation-validation stage composition
- [`bench/verify/tv/TvSemantics.lean`](../../../bench/verify/tv/TvSemantics.lean)
  - Target tier: `design-spec`
  - Rationale: abstract AIR/MIR/Wasm operational semantics specification
- [`bench/verify/tv/TvStage1.lean`](../../../bench/verify/tv/TvStage1.lean)
  - Target tier: `pinned-model`
  - Rationale: Stage-1 AIR-H to AIR-L validator pinned to `tests/tv/tv_diff_fidelity_test.aln`
- [`bench/verify/tv/TvStage2.lean`](../../../bench/verify/tv/TvStage2.lean)
  - Target tier: `pinned-model`
  - Rationale: Stage-2 AIR-L to MIR validator pinned to `tests/tv/tv_diff_fidelity_test.aln`
- [`bench/verify/tv/TvStage3Wasm.lean`](../../../bench/verify/tv/TvStage3Wasm.lean)
  - Target tier: `pinned-model`
  - Rationale: Stage-3 Wasm32 validator pinned to `tests/tv/tv_diff_fidelity_test.aln`
- [`bench/verify/tv/TvWasmDecode.lean`](../../../bench/verify/tv/TvWasmDecode.lean)
  - Target tier: `pinned-model`
  - Rationale: Wasm32 opcode and LEB128 decoder constants
- [`bench/verify/tv/x86/X64Bridge.lean`](../../../bench/verify/tv/x86/X64Bridge.lean)
  - Target tier: `pinned-model`
  - Rationale: MIR-to-x86-64 bridge pinned to live TV encoder differential vectors
- [`bench/verify/tv/x86/X64Decode.lean`](../../../bench/verify/tv/x86/X64Decode.lean)
  - Target tier: `pinned-model`
  - Rationale: x86-64 instruction decoder opcode constants
- [`bench/verify/tv/x86/X64Elf.lean`](../../../bench/verify/tv/x86/X64Elf.lean)
  - Target tier: `pinned-model`
  - Rationale: packed ELF64 header and program-header layout constants
- [`bench/verify/tv/x86/X64Encode.lean`](../../../bench/verify/tv/x86/X64Encode.lean)
  - Target tier: `pinned-model`
  - Rationale: x86-64 instruction encoder constants
- [`bench/verify/tv/x86/X64Mir.lean`](../../../bench/verify/tv/x86/X64Mir.lean)
  - Target tier: `pinned-model`
  - Rationale: concrete x86-64 MIR lowering constants
- [`bench/verify/tv/x86/X64Sem.lean`](../../../bench/verify/tv/x86/X64Sem.lean)
  - Target tier: `design-spec`
  - Rationale: abstract x86-64 ISA subset operational semantics
- [`bench/verify/tv/x86/X64Syntax.lean`](../../../bench/verify/tv/x86/X64Syntax.lean)
  - Target tier: `design-spec`
  - Rationale: abstract x86-64 instruction AST definition

### Quality/Crypto (10 files: 5 `extracted`, 0 `pinned-model`, 5 `design-spec`)

- [`bench/verify/crypto/ChaChaGhashAesProofs.lean`](../../../bench/verify/crypto/ChaChaGhashAesProofs.lean)
  - Target tier: `design-spec`
  - Rationale: mathematical reference spec imported by `AesCtExtractedProof.lean` and `ChaChaGhashExtractedProof.lean`
- [`bench/verify/crypto/Ed25519Proofs.lean`](../../../bench/verify/crypto/Ed25519Proofs.lean)
  - Target tier: `design-spec`
  - Rationale: mathematical reference spec imported by `Scalar25519ExtractedProof.lean`
- [`bench/verify/crypto/Field25519Proofs.lean`](../../../bench/verify/crypto/Field25519Proofs.lean)
  - Target tier: `design-spec`
  - Rationale: mathematical reference spec imported by `Field25519ExtractedProof.lean`
- [`bench/verify/crypto/MlDsaProofs.lean`](../../../bench/verify/crypto/MlDsaProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` ML-DSA signing/verification logic beyond `MlDsaNttExtracted`
- [`bench/verify/crypto/MlKemProofs.lean`](../../../bench/verify/crypto/MlKemProofs.lean)
  - Target tier: `design-spec`
  - Rationale: mathematical reference spec imported by `MlKemNttExtractedProof.lean`
- [`bench/verify/crypto/Poly1305Proofs.lean`](../../../bench/verify/crypto/Poly1305Proofs.lean)
  - Target tier: `design-spec`
  - Rationale: mathematical reference spec imported by `Poly1305ExtractedProof.lean`
- [`bench/verify/crypto/QuicTlsStateProofs.lean`](../../../bench/verify/crypto/QuicTlsStateProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` QUIC/TLS handshake state machine (key schedule already extracted)
- [`bench/verify/crypto/SlhDsaProofs.lean`](../../../bench/verify/crypto/SlhDsaProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` SLH-DSA stateless hash-based signature logic
- [`bench/verify/crypto/TlsAndAsn1Proofs.lean`](../../../bench/verify/crypto/TlsAndAsn1Proofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` TLS/ASN.1 logic (wire parsers already extracted in `tls13_checked`/`asn1_checked`)
- [`bench/verify/playground/PlaygroundGuardProofs.lean`](../../../bench/verify/playground/PlaygroundGuardProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` playground guard and resource-cap policy

### ML/GPU (21 files: 2 `extracted`, 14 `pinned-model`, 5 `design-spec`)

- [`bench/verify/diffusion/DiffusionProofs.lean`](../../../bench/verify/diffusion/DiffusionProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: CUDA DiT/FLUX schedule and static VRAM slab constants
- [`bench/verify/dw_gpu/DwHashJoinProofs.lean`](../../../bench/verify/dw_gpu/DwHashJoinProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU partitioned hash-join bucket and layout constants
- [`bench/verify/dw_gpu/DwPqQuantProofs.lean`](../../../bench/verify/dw_gpu/DwPqQuantProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU IVF-PQ quantization codebook and LUT constants
- [`bench/verify/dw_gpu/DwRadixBoundsProofs.lean`](../../../bench/verify/dw_gpu/DwRadixBoundsProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU 8-bit/11-bit onesweep radix sort histogram bounds
- [`bench/verify/dw_gpu/DwRelSemanticsProofs.lean`](../../../bench/verify/dw_gpu/DwRelSemanticsProofs.lean)
  - Target tier: `design-spec`
  - Rationale: abstract relational operator equivalence specification
- [`bench/verify/fsm/AlienFSM/Audit.lean`](../../../bench/verify/fsm/AlienFSM/Audit.lean)
  - Target tier: `design-spec`
  - Rationale: axiom-audit aggregator over `AlienFSM.{Spec,Bitmask,RollbackSpeculative}`
- [`bench/verify/fsm/AlienFSM/Bitmask.lean`](../../../bench/verify/fsm/AlienFSM/Bitmask.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` hybrid sparse/dense bitmask engine in `ext/ml/fsm/`
- [`bench/verify/fsm/AlienFSM/RollbackSpeculative.lean`](../../../bench/verify/fsm/AlienFSM/RollbackSpeculative.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` UndoJournal and speculative tree verifier in `ext/ml/fsm/`
- [`bench/verify/fsm/AlienFSM/Spec.lean`](../../../bench/verify/fsm/AlienFSM/Spec.lean)
  - Target tier: `design-spec`
  - Rationale: abstract DPDA and VocabTrie formal specification
- [`bench/verify/ml/ArenaPlanProofs.lean`](../../../bench/verify/ml/ArenaPlanProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: ML static VRAM arena planner alignment and offset constants
- [`bench/verify/ml/PureAlnGpuProofs.lean`](../../../bench/verify/ml/PureAlnGpuProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: Pure-Alien GPU P2-W1 GIR v2 ISA matrix, SMEM swizzle, and ptxas route constants
- [`bench/verify/ml/QuantBoundProofs.lean`](../../../bench/verify/ml/QuantBoundProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: INT4/INT8/FP8 quantization scale and range constants
- [`bench/verify/ml/RecSysProofs.lean`](../../../bench/verify/ml/RecSysProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: RecSys/HSTU/DLRM GPU kernel tiling and batching constants
- [`bench/verify/ml/ServingSafetyProofs.lean`](../../../bench/verify/ml/ServingSafetyProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: AlienServe radix cache, KV page-table, and admission constants
- [`bench/verify/ml/SpecDecodeProofs.lean`](../../../bench/verify/ml/SpecDecodeProofs.lean)
  - Target tier: `design-spec`
  - Rationale: abstract speculative decoding acceptance distribution theorem
- [`bench/verify/moe/MoeDispatchProofs.lean`](../../../bench/verify/moe/MoeDispatchProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU MoE zero-atomic dispatch buffer bounds and offsets
- [`bench/verify/moe/MoeRouterProofs.lean`](../../../bench/verify/moe/MoeRouterProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU MoE top-K router and expert-capacity constants
- [`bench/verify/moe/MoeTileProofs.lean`](../../../bench/verify/moe/MoeTileProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: Ampere/Hopper GEMM/WGMMA tile and SMEM layout constants
- [`bench/verify/moe/MoeWorkspaceProofs.lean`](../../../bench/verify/moe/MoeWorkspaceProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: GPU MoE static workspace slab layout constants
- [`bench/verify/serve_scale/TpCollectiveProtocolProofs.lean`](../../../bench/verify/serve_scale/TpCollectiveProtocolProofs.lean)
  - Target tier: `design-spec`
  - Rationale: abstract multi-GPU TP collective protocol safety
- [`bench/verify/serve_scale/TpShardArenaProofs.lean`](../../../bench/verify/serve_scale/TpShardArenaProofs.lean)
  - Target tier: `pinned-model`
  - Rationale: multi-GPU TP shard VRAM arena partitioning constants

### OS/XR Remaining Legacy Backlog (1 file in `interlock`; 0 untagged in `os/`, `os_net_extract/`, `vault/`, `whole_v2..4/`, `audio_rt/`)

All 67 proof files across `bench/verify/os/` (52), `bench/verify/os_net_extract/` (3), `bench/verify/vault/` (9), and `bench/verify/whole_v2..4/` (3) are now explicitly tagged with `-- @alien-proof:` (55 `extracted` incl. dedicated `bench/verify/os_net_extract/OsNet{Hardening,WlSm,WlV4Sm}ExtractionProofs.lean`; 1 `pinned-model`: `AlienOSModel.lean` + `AlienOSModel.pins`; 11 `design-spec`: `CapProofs.lean`, `FrameProofs.lean`, `IpcProofs.lean`, `MovePageProofs.lean`, `KernelInvariants.lean`, `ConcurrentSmpProofs.lean`, `OsFsFlashJournalSafety.lean`, `OsNetHardeningSafety.lean`, `OsNetWlSmSafety.lean`, `OsNetWlV4SmSafety.lean`, and `OsVaultLockDag.lean`; note `OsAccessSafety.lean` has a pre-existing `AValModel` synthesis error on `main` tracked separately). The 4 `audio_rt` files are also explicitly tagged (`AdspHelpers.lean` `extracted`; `Adsp{Phase2,Phase3,Wave345}.lean` `design-spec`). Only 1 `interlock` file remains in the OS/XR untagged unpinned backlog:

- [`bench/verify/interlock/InterlockFsm.lean`](../../../bench/verify/interlock/InterlockFsm.lean)
  - Target tier: `design-spec`
  - Rationale: abstract sensor-interlock FSM reference spec refined by `EmbeddedKitProofs.lean`

### Mobile/Web/DB Remaining Legacy Backlog (6 files: 5 `extracted`, 1 `pinned-model`, 0 `design-spec`)

Note: [`lib/browser/verify_sec_theorems.lean`](../../../lib/browser/verify_sec_theorems.lean) is explicitly tagged `-- @alien-proof: design-spec`, and [`lib/touch/verify_touch_theorems.lean`](../../../lib/touch/verify_touch_theorems.lean) is explicitly tagged `-- @alien-proof: pinned-model` (both listed above).

- [`bench/verify/db/AlienDbSafety.lean`](../../../bench/verify/db/AlienDbSafety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` AlienDB MVCC/WAL/AQL logic (partial extraction in `AlienDbExtractedProof.lean`)
- [`bench/verify/dw/DwOptProofs.lean`](../../../bench/verify/dw/DwOptProofs.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` AlienDW query optimizer and pushdown rules
- [`bench/verify/mvc/AlienMvcSafety.lean`](../../../bench/verify/mvc/AlienMvcSafety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` AlienMVC routing, auth, and sync invariants
- [`bench/verify/web/AlienWebSafety.lean`](../../../bench/verify/web/AlienWebSafety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` AlienWeb HTTP, SafeHtml, and RPC invariants
- [`bench/verify/web/AlienWebWave6Safety.lean`](../../../bench/verify/web/AlienWebWave6Safety.lean)
  - Target tier: `extracted`
  - Rationale: pure `.aln` AlienWeb Wave 6 session, CSRF, and stream guards
- [`bench/verify/web/AlienWebWave75Safety.lean`](../../../bench/verify/web/AlienWebWave75Safety.lean)
  - Target tier: `pinned-model`
  - Rationale: AlienWeb Wave 7.5 protocol guards (align with Wave 7/8 `.pins` + vector harness)
