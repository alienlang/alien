# Formal Verification, Provenance & Verified Wire Codecs Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, then follow this playbook for all Lean 4 proofs, `alien-lean` / `alien-verify` / `alien-tv` work, security-critical wire codecs, and hardware-leaf verification.

## 1. Zero-Unwired Init-Only Lean 4 Standard

- **Init-Only, Zero Escape Hatches:** Every `.lean` proof across `bench/verify/**/*.lean` and
  `lib/**/*.lean` MUST compile against its domain's pinned Lean 4 `Init` library only (zero Mathlib, zero
  external deps; Lean `4.36.0` for checked codecs, Translation Validation, and core proof suites, while
  OpenTelemetry proofs under `bench/verify/otel/` target Lean `4.37.1` with `verify-otel` resolving `lean`
  from `PATH`), with `0 sorry`, `0 admit`, `0 sorryAx`, `0` custom axioms, and zero warnings under
  `lean -DwarningAsError=true`.
- **100% `#print axioms` & Wiring Gate:** Every proof file MUST pass [`bench/verify/run_verify.aln`](../../bench/verify/run_verify.aln) `--verify-acr-file` (auditing `#print axioms` on every public theorem) and be wired into both a dedicated `Makefile` `verify-*` target and top-level `make verify`. Never double-list overlapping proof targets in `verify:` (for example, `verify-crypto` already executes all crypto Lean proofs).
- **Accurate Public vs Total Counts:** Always state whether a theorem count is **public (non-private)** or **total (incl. private helpers)** and explain `0 sorry` accurately as *zero skipped proof steps inside Lean* (never implying hand-written models verify emitted machine code). Sync [`docs/verification-and-security.md`](../verification-and-security.md) and run `./tools/scripts/sync-doc-links.aln --check` (`[LEAN-INVENTORY]`, `[VERIFY-TARGET-DOC]`).

## 2. Lean Proof Provenance & Extraction Ratchet

Apply the [proof authoring rules](proof-authoring.md) first. Only Tier A (fresh production extraction, including
inline blocks, with per-claim semantic kills), Tier B-TV (checked certificates bound to actual compiler artifacts)
and Tier B-DIFF (pins **and** live comparison of the proved evaluator with production) qualify. Only Tier A
can enter production theorem totals. Tier A-QUARANTINED awaits kills. Support must be reachable from a qualifying
claim. Debt includes uncoupled models and dead lemmas; allow no additions and drive it to zero. The
[provenance headers](../verification-and-security.md) below are metadata, not evidence grades.

- **`proof-of-extracted` (old name `extracted`):** Handwritten proofs over definitions extracted straight from the
  live `.aln` or Typed Alien-S source via `build/alien-lean` / `alien --lean`, guarded by `make check-lean-extraction`
  ([`bench/verify/check-lean-extraction.aln`](../../bench/verify/check-lean-extraction.aln)) and
  `make verify-provenance` alongside per-suite freshness checks (`check-lean-extraction.aln --suite <name>` over
  `bench/verify/extraction_manifest.txt`, the remaining custom `check-*-extraction.aln` scripts,
  `make verify-alien-s-extract`, `make verify-os-extract`, `make verify-os-unified-extract`,
  `make verify-codec`, `make verify-*-checked`) so any drift between production `.aln` code and checked
  `.lean` fails CI immediately.
- **`pinned-model`:** Check the live contract against its `.pins` manifest (for example,
  [AlienOS model pins](../../bench/verify/os/AlienOSModel.pins)). Require executable differential vectors and
  semantic mutants. Agreement on those vectors is not a proof of equivalence on other inputs.
- **`proof-of-unshipped`:** The same method over a benchmark, test, fixture, example, spec mirror or reference model,
  wherever it lives. The header names the source. Never count these files as proofs about shipped code.
- **`design-model-only` (old name `design-spec`):** Legacy inventory only. Do not add uncoupled files or claims.
  These files do not detect regressions in shipped `.aln` code, and the line below the tag must say so. No new
  file may join. Never count these models as production proofs.
- **Rule for authors and reviewers:** claim a code-bound tag only when `run_verify.aln --provenance-check` accepts
  it and `run_verify.aln --statement-links <file>` passes. The second asks Lean whether each public statement reaches
  extracted code. The first only reads text. If a file mixes bound and unbound claims, use `design-model-only` with the
  notice for mixed files, and say why in the header. When you quote a
  theorem count, say how many are bound to shipped code and how many are not.

## 3. Reusable Checked Wire Codecs & Checked-Emitter Proof-Split Pattern

- **Reuse All 54 Verified Checked Wire, Network Packet, Web, Auth, PKI, SSHv2, ELF64, PE32/PE32+, Mach-O,
  PCAP/PCAPNG, RTP/RTCP, Media, Archive, Compression, Audio, Font, Database, Columnar & Document Codecs First:** Before authoring
  any network, wire, web, binary, auth, PKI, SSHv2, ELF64, PE32/PE32+, Mach-O, PCAP/PCAPNG, RTP/RTCP, media,
  archive, compression, audio, font, database, columnar, or document parser/validator, reuse Alien's Lean-4.36.0-extracted checked
  codecs (and any newly landed `lib/**/*_checked.aln`), preferring allocation-free APIs such as `-into` where
  provided at untrusted boundaries:
  - `lib/checked_mods/wasm_checked.aln` & `lib/checked_net_mods/hpack_checked.aln` (`make verify-wire-checked`, [`bench/verify/wire_checked/`](../../bench/verify/wire_checked/))
  - `lib/checked_net_mods/dns_checked.aln` (`make verify-dns-checked`, [`bench/verify/dns_checked/`](../../bench/verify/dns_checked/))
  - `lib/checked_net_mods/ws_checked.aln` (`make verify-ws-checked`, [`bench/verify/ws_checked/`](../../bench/verify/ws_checked/))
  - `lib/asn1_checked.aln` (`make verify-asn1-checked`, [`bench/verify/asn1_checked/`](../../bench/verify/asn1_checked/))
  - `lib/checked_mods/quic_checked.aln` (`make verify-quic-checked`, [`bench/verify/quic_checked/`](../../bench/verify/quic_checked/))
  - `lib/checked_mods/tls13_checked.aln` (`make verify-tls13-checked`, [`bench/verify/tls13_checked/`](../../bench/verify/tls13_checked/))
  - `lib/checked_net_mods/http2_checked.aln` (`make verify-http2-checked`, [`bench/verify/http2_checked/`](../../bench/verify/http2_checked/))
  - `lib/checked_mods/cbor_checked.aln` (`make verify-cbor-checked`, [`bench/verify/cbor_checked/`](../../bench/verify/cbor_checked/))
  - `lib/checked_net_mods/proto_checked.aln` (`make verify-proto-checked`, [`bench/verify/proto_checked/`](../../bench/verify/proto_checked/))
  - `lib/checked_mods/msgpack_checked.aln` (`make verify-msgpack-checked`, [`bench/verify/msgpack_checked/`](../../bench/verify/msgpack_checked/))
  - `lib/checked_mods/jwt_checked.aln` (`make verify-jwt-checked`, [`bench/verify/jwt_checked/`](../../bench/verify/jwt_checked/))
  - `lib/checked_net_mods/http1_checked.aln` (`make verify-http1-checked`, [`bench/verify/http1_checked/`](../../bench/verify/http1_checked/))
  - `lib/checked_net_mods/uri_checked.aln` (`make verify-uri-checked`, [`bench/verify/uri_checked/`](../../bench/verify/uri_checked/))
  - `lib/pem_checked.aln` (`make verify-pem-checked`, [`bench/verify/pem_checked/`](../../bench/verify/pem_checked/))
  - `lib/checked_mods/x509_checked.aln` (`make verify-x509-checked`, [`bench/verify/x509_checked/`](../../bench/verify/x509_checked/))
  - `lib/checked_mods/cose_checked.aln` (`make verify-cose-checked`, [`bench/verify/cose_checked/`](../../bench/verify/cose_checked/))
  - `lib/checked_net_mods/multipart_checked.aln` (`make verify-multipart-checked`, [`bench/verify/multipart_checked/`](../../bench/verify/multipart_checked/))
  - `lib/checked_mods/ssh_checked.aln` (`make verify-ssh-checked`, [`bench/verify/ssh_checked/`](../../bench/verify/ssh_checked/))
  - `lib/checked_mods/elf_checked.aln` (`make verify-elf-checked`, [`bench/verify/elf_checked/`](../../bench/verify/elf_checked/))
  - `lib/checked_media_mods/png_checked.aln` (`make verify-png-checked`, [`bench/verify/png_checked/`](../../bench/verify/png_checked/))
  - `lib/checked_mods/tar_checked.aln` (`make verify-tar-checked`, [`bench/verify/tar_checked/`](../../bench/verify/tar_checked/))
  - `lib/checked_mods/zip_checked.aln` (`make verify-zip-checked`, [`bench/verify/zip_checked/`](../../bench/verify/zip_checked/))
  - `lib/checked_mods/gzip_checked.aln` (`make verify-gzip-checked`, [`bench/verify/gzip_checked/`](../../bench/verify/gzip_checked/))
  - `lib/checked_media_mods/gif_checked.aln` (`make verify-gif-checked`, [`bench/verify/gif_checked/`](../../bench/verify/gif_checked/))
  - `lib/checked_media_mods/wav_checked.aln` (`make verify-wav-checked`, [`bench/verify/wav_checked/`](../../bench/verify/wav_checked/))
  - `lib/checked_media_mods/bmp_checked.aln` (`make verify-bmp-checked`, [`bench/verify/bmp_checked/`](../../bench/verify/bmp_checked/))
  - `lib/checked_media_mods/webp_checked.aln` (`make verify-webp-checked`, [`bench/verify/webp_checked/`](../../bench/verify/webp_checked/))
  - `lib/checked_mods/zstd_checked.aln` (`make verify-zstd-checked`, [`bench/verify/zstd_checked/`](../../bench/verify/zstd_checked/))
  - `lib/checked_mods/lz4_checked.aln` (`make verify-lz4-checked`, [`bench/verify/lz4_checked/`](../../bench/verify/lz4_checked/))
  - `lib/checked_media_mods/flac_checked.aln` (`make verify-flac-checked`, [`bench/verify/flac_checked/`](../../bench/verify/flac_checked/))
  - `lib/checked_media_mods/jpeg_checked.aln` (`make verify-jpeg-checked`, [`bench/verify/jpeg_checked/`](../../bench/verify/jpeg_checked/))
  - `lib/checked_mods/bzip2_checked.aln` (`make verify-bzip2-checked`, [`bench/verify/bzip2_checked/`](../../bench/verify/bzip2_checked/))
  - `lib/checked_mods/xz_checked.aln` (`make verify-xz-checked`, [`bench/verify/xz_checked/`](../../bench/verify/xz_checked/))
  - `lib/checked_media_mods/ttf_checked.aln` (`make verify-ttf-checked`, [`bench/verify/ttf_checked/`](../../bench/verify/ttf_checked/))
  - `lib/checked_mods/pe_checked.aln` (`make verify-pe-checked`, [`bench/verify/pe_checked/`](../../bench/verify/pe_checked/))
  - `lib/checked_mods/snappy_checked.aln` (`make verify-snappy-checked`, [`bench/verify/snappy_checked/`](../../bench/verify/snappy_checked/))
  - `lib/checked_mods/macho_checked.aln` (`make verify-macho-checked`, [`bench/verify/macho_checked/`](../../bench/verify/macho_checked/))
  - `lib/checked_mods/sqlite_checked.aln` (`make verify-sqlite-checked`, [`bench/verify/sqlite_checked/`](../../bench/verify/sqlite_checked/))
  - `lib/checked_media_mods/ogg_checked.aln` (`make verify-ogg-checked`, [`bench/verify/ogg_checked/`](../../bench/verify/ogg_checked/))
  - `lib/checked_media_mods/mp4_checked.aln` (`make verify-mp4-checked`, [`bench/verify/mp4_checked/`](../../bench/verify/mp4_checked/))
  - `lib/checked_net_mods/pcap_checked.aln` (`make verify-pcap-checked`, [`bench/verify/pcap_checked/`](../../bench/verify/pcap_checked/))
  - `lib/checked_net_mods/net_pkt_checked.aln` (`make verify-net-pkt-checked`, [`bench/verify/net_pkt_checked/`](../../bench/verify/net_pkt_checked/))
  - `lib/checked_net_mods/rtp_rtcp_checked.aln` (`make verify-rtp-rtcp-checked`, [`bench/verify/rtp_rtcp_checked/`](../../bench/verify/rtp_rtcp_checked/))
  - `lib/checked_mods/brotli_checked.aln` (`make verify-brotli-checked`, [`bench/verify/brotli_checked/`](../../bench/verify/brotli_checked/))
  - `lib/checked_mods/tiff_checked.aln` (`make verify-tiff-checked`, [`bench/verify/tiff_checked/`](../../bench/verify/tiff_checked/))
  - `lib/checked_net_mods/mqtt_checked.aln` (`make verify-mqtt-checked`, [`bench/verify/mqtt_checked/`](../../bench/verify/mqtt_checked/))
  - `lib/checked_mods/parquet_checked.aln` (`make verify-parquet-checked`, [`bench/verify/parquet_checked/`](../../bench/verify/parquet_checked/))
  - `lib/checked_media_mods/ebml_checked.aln` (`make verify-ebml-checked`, [`bench/verify/ebml_checked/`](../../bench/verify/ebml_checked/))
  - `lib/checked_mods/pgwire_checked.aln` (`make verify-pgwire-checked`, [`bench/verify/pgwire_checked/`](../../bench/verify/pgwire_checked/)). Choose the PostgreSQL direction explicitly; only a zero status accepts the complete span.
  - `lib/checked_net_mods/resp_checked.aln` (`make verify-resp-checked`, [`bench/verify/resp_checked/`](../../bench/verify/resp_checked/)). A failed frame leaves the committed RESP2/RESP3 prefix intact; resume at `off + consumed`.
  - `lib/checked_mods/mysql_checked.aln` (`make verify-mysql-checked`, [`bench/verify/mysql_checked/`](../../bench/verify/mysql_checked/)). Pass the negotiated direction and capabilities as flags; resume at `off + consumed`.
  - `lib/checked_mods/pdf_checked.aln` (`make verify-pdf-checked`, [`bench/verify/pdf_checked/`](../../bench/verify/pdf_checked/))
  - `lib/checked_mods/arrow_ipc_checked.aln` (`make verify-arrow-ipc-checked`, [`bench/verify/arrow_ipc_checked/`](../../bench/verify/arrow_ipc_checked/))
- **Checked Codec Emitter & Proof-Split Pattern ([`lib/algorithms_mods/codec_emit.aln`](../../lib/algorithms_mods/codec_emit.aln),
  [`bench/verify/codec/`](../../bench/verify/codec/), `make verify-codec`):** Follow
  [`docs/designs/compiler/alien-vec-tails-alias-design.md`](../designs/compiler/alien-vec-tails-alias-design.md)
  when designing new verified wire or compression encoders. `bench/verify/codec/` proves the full LZ4 block
  round-trip and Zstd repeat-offset invariants over extracted `lib/algorithms_mods/codec_emit.aln`, while checked wire
  modules (`dns_checked`, `tls13_checked`, `ws_checked`) reuse its checked span helper
  (`codec_emit/check-lit-span`). Pair every new security-critical wire validator with mechanical
  `alien-lean` extraction (`@alien-proof: extracted`), exact error-code / round-trip theorems, and a
  real-production planted-fault mutant suite. Prefer a per-suite `mutants.sexp` registered in
  [`run-mutants.aln`](../../bench/verify/run-mutants.aln); check it with `--check-manifest`.

## 4. Hardware Leaves, Translation Validation, Crypto CT & Trust Oracles

- **Dual-Body Verified Hardware Leaves ([`docs/verified-hardware-leaves.md`](../verified-hardware-leaves.md)):** Pair every fast SIMD/hardware leaf across Crypto, Audio RT, Mobile Media, ML/ML Mobile, and Typed Alien-S with an extractable pure reference body under [`bench/verify/alien_s/DualBodyLeafContract.lean`](../../bench/verify/alien_s/DualBodyLeafContract.lean) and run `make verify-hw-leaves` ([`tools/scripts/verify_hw_leaves.aln`](../../tools/scripts/verify_hw_leaves.aln)).
- **Per-Compile Translation Validation (`--verify-compile`,
  [`docs/translation-validation.md`](../translation-validation.md)):** Backed by `build/alien-tv`,
  `make verify-tv`, `make test-tv`, `make verify-tv-x86`, `make test-tv-x86`, and
  `make verify-tv-validators` (Lean 4.36.0 x86-64 ELF64 Stage-3 binder + proved Rideau-Leroy `check_alloc`
  and origin-map `check_reshape` validators; see [`tv-for-optimizers.md`](tv-for-optimizers.md) for the
  optimizing-agent workflow and
  [`docs/designs/compiler/alien-tv-x86-validators-design.md`](../designs/compiler/alien-tv-x86-validators-design.md)
  for design details).
- **Constant-Time Crypto & Security Gates:** Validate constant-time invariants via
  `build/alien-ir-verify --ct-check` / `--ct-leaf` and `make verify-crypto` (34 crypto proof files under
  `bench/verify/crypto/` plus shared `AlienPrelude.lean` and `AlienTypedPrelude.lean` = 36 files, OpenSSL/Wycheproof-style differential
  checks, CT-taint audits, leaf audits), preserve external-audit honesty disclaimers
  ([`docs/designs/crypto/crypto-audit-scope.md`](../designs/crypto/crypto-audit-scope.md)), and coordinate
  edits to `docs/cryptography.md` with the crypto owner.
- **Trust Hardening & Fast Parallel Runs:** Follow [`docs/designs/compiler/alien-trust-oracle-design.md`](../designs/compiler/alien-trust-oracle-design.md) for incremental cache soundness, verdict sidecars, and planted-fault mutation gates across `tools/{verify,lean,ir_verify}/`. Run full proofs in parallel with `make verify VERIFY_JOBS=16` and confirm zero unwired proofs with `make check-test-hygiene`.
