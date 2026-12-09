<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-browser-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-browser-icon.svg">
    <img src="assets/alien-browser-icon.svg" alt="AlienBrowser icon" width="44">
  </picture>
</p>

# AlienBrowser: Capability-Isolated, Formally-Validated Browser for AlienOS

- **Status**: Approved v3.2 (Unanimous APPROVE across three independent adversarial reviewers after five review rounds)
- **Scope**:
  - Multi-domain capability-isolated browser architecture on top of **AlienOS** ([`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md), [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md), `lib/os*.aln`).
  - **Tier 1 (Flagship): Alien Markup Language (AML)**: pure S-expression document + reactive app format (`.aml`, `application/vnd.alien.aml+sexp`) and byte-exact canonical binary slab wire format (`.amlb`, `application/vnd.alien.aml+bin`), with zero-interning parsing, O(1) lexical styling, deterministic Q4 Flow/Flex/Grid/LazyList layout, and pure typed stack-bytecode reactivity aligned with Alien-UI ([`docs/ALIEN-UI-DESIGN.md`](ALIEN-UI-DESIGN.md)).
  - **Layered Security Validation & Runtime Enforcement**: fail-closed 4-gate pipeline (transport/URL/SSRF/Origin/TLS, overflow-safe hierarchical resource budgets, zero-cap `validator` static security auditor `aml-sec-audit` + authoritative runtime policy checks in `net`/`storage`/`compositor`, and build-time `--verify-native` + Lean 4.36.0 `0 sorry` proofs of core decision kernels).
  - **Phase 2: AlienWeb Dual-Serve Integration**: additive RFC 9110 `Accept` negotiation (`application/vnd.alien.aml+bin` / `+sexp`) with `Vary: Accept` in `lib/web/aml.aln` and `SafeHtml` fallback.
  - **Phase 3 (Tier 2 Bounded Compatibility): Legacy Web Subset**: pure `--caps none` WHATWG HTML5 + CSS Cascade/Layout subset consuming `html5` and `css_selector` directly once available on `main`, plus a fuel/heap-bounded ES subset bytecode VM, mediated core DOM, and Safe Reader Mode.
- **Hard Invariants**:
  - Zero edits to core compiler (`src/`), frozen AlienOS API (`lib/os*.aln`), frozen `AM_PROFILE_LEGACY_V1` / `AM_PROFILE_WAVE3_V1` / `AM_PROFILE_UI_V1` wire contracts, or cryptography/TLS modules (`acr_tls`, `acr_quic`, `crypto`, `x509` are consumed strictly read-only).
  - All pure browser core modules (`lib/browser/*.aln`, excluding boundary transport/host adapters) compile under `--caps none --strict-types` (zero `!dyn`, zero uncaught exceptions on hostile input).
  - Strict Wave R0 caps (`lib/**/*.aln <= 2,000 LOC`, every function `<= 150 LOC`, `max-waivers 0`, `alien-fmt --check`, `sync-doc-links.aln --check`).
  - General-purpose open-source content only, zero external runtime dependencies.

---

## 1. Motivation, Architectural Thesis, Isolation Reality & Non-Goals

### 1.1 Architectural Thesis

Conventional web browsers layer three historical formats together: forgiving HTML tag soup with quirks mode, global mutable CSS cascading requiring selector matching and multi-pass reflows, and ambient-authority imperative JavaScript mutating a shared DOM. Security is retrofitted via CSP headers, iframe sandbox flags, CORS preflights, sanitizers, and large JIT sandboxes.

Alien already provides pure, zero-dependency implementations of almost the entire lower half of a browser:
- **Microkernel & Capabilities**: `os`, `os_sys`, `os_vfs`, `os_ref*`, `os_service`.
- **Networking & TLS**: `acr_net`, `acr_tls` (TLS 1.3), `x509`, `acr_quic`, `acr_http` (public API), `acr_h2`, `acr_h3`, `acr_ws`, `dns`, `uri`, `deflate` (`crc32`, `gzip-decompress-limit`, `zlib-decompress-limit`, `deflate-decompress-limit`), `zstd` (`decompress-limits`).
- **Media, Vector, Fonts & Text**: `png`, `jpeg`, `gif`, `webp_lossless`, `bmp`, `svg`, `ttf` (SFNT/glyf/`kern`), `raster` (AA scanline rasterizer), `unicode` (UTF-8, normalization, grapheme/word segmentation, `script`/`script-name`), `wav`, `flac`.
- **UI & Storage**: `touch` (Q4 Flexbox/LazyList layout, reconciler), `lib/db/store.aln` / `storage.aln` / `sqlite`.

**AlienBrowser** builds on this stack with three principles:
1. **Pure S-expressions everywhere (Tier-1 AML)**: One unambiguous S-expression syntax (`.aml`) and a canonical, O(N)-validated flat binary slab (`.amlb`) replace HTML + CSS + inline JS with zero global symbol interning, O(1) lexical style resolution, typed reactive bytecode, and mandatory upfront `(caps ...)` declarations.
2. **Defense-in-depth validation + authoritative runtime enforcement**: Hostile parsing and static auditing run inside a dedicated zero-capability, crashable `validator` domain. `net` (not `validator`) supplies the authenticated final URL/origin to `chrome`; `chrome` verifies only the fixed-schema `CapRequest` against `net`'s navigation record and registers immutable `TabPolicy` state enforced on **every** runtime operation by `net`, `storage`, `decode`, and `compositor`.
3. **Bounded Tier-2 Legacy Compatibility**: Real static, SSR, documentation, AlienWeb, and light interactive HTML/CSS/JS pages run inside untrusted tab domains using `html5` + `css_selector` + shared layout/paint + a fuel-bounded ES bytecode VM, without chasing Chromium's 1,000+ Web APIs.

### 1.2 Honest Isolation Model Across Execution Hosts & TCB

AlienBrowser states explicitly what isolation holds on each execution host:

- **Single-Process Pure Model (`os_ref`):**
  - **Domain Isolation Mechanism:** Deterministic kernel authorization, dedicated per-slot channels, trusted boundary ledger & per-principal frame quotas, isolated handle bags (`os-run` never mixes trusted & untrusted roles in one bag, blocking `os-switch-role` escalation)
  - **TCB Includes:** Alien compiler/runtime, `os_ref`, trusted boundary adapter, `chrome`, `net`, `compositor`, `storage`
  - **What Is Contained:** Authorization, capability attenuation, zero ambient I/O (`--caps none`), synchronous drain & state scrubbing across tab recycling. Does **not** provide hardware memory isolation or preempt an infinite native loop/OOM without process separation.
- **Wasm32 Browser Playground:**
  - **Domain Isolation Mechanism:** `alien_os.wasm` stateful kernel + main-thread `chrome`/`compositor` + dedicated Web Workers (`validator`, `decode`, `tab-*`) with `worker.terminate()` preemption and staged Transferable `ArrayBuffer` detachment (`byteLength == 0`), per [`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`](ALIEN-OS-PLAYGROUND-DESIGN.md) §1.2
  - **TCB Includes:** Host browser JS engine, `alien_os.wasm`, `chrome` broker, static Worker bootstrap scripts, optional host HTTP bridge (browser Wasm has no raw TCP/CA store)
  - **What Is Contained:** Preemptive Worker CPU/heap isolation, zero-copy staged transfer detachment, full kernel-mediated authorization.
- **Native Multi-Process / Future Layer-0 AlienOS:**
  - **Domain Isolation Mechanism:** Separate OS processes (Linux/macOS host) or Layer-0 hardware MMU+IOMMU domains ([`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md))
  - **TCB Includes:** Host OS or Layer-0 microkernel, Alien compiler/runtime, `chrome`, `net`, `compositor`, `storage`
  - **What Is Contained:** Hardware memory isolation, process-level OOM containment, true preemptive tab crash survival.

**Untrusted Components**: All remote `.aml`, `.amlb`, HTML, CSS, SVG, font, image, and JS payloads; `validator` and `decode` sandbox domains; every `tab-*` and `embed-*` domain; all reactive bytecode and legacy JS scripts.

**In-Scope Attacks**:
1. XSS & code injection (script smuggling, URL scheme injection, raw HTML sinks, dynamic code eval).
2. Capability forgery, escalation, delegation of one-shot grants, replay, and child-embed privilege widening.
3. Unwanted automatic outbound requests from `(caps none)` documents (images, fonts, embeds, tracking pixels, prefetch, redirects).
4. Origin & transport attacks: cross-origin storage/cookie/DOM leaks, stale-IPC cross-origin replay across tab recycling, HTTPS-to-HTTP mixed content, redirect downgrades, redirect origin escapes, SSRF/private-network/DNS-rebinding access, remote-to-`aml:` access, URL backslash/control/userinfo `@` spoofing, IDN/Punycode homographs.
5. Compositor & UI redress attacks: malformed display lists, unbalanced clip stacks, forged decoded assets, chrome overlay/imitation, clickjacking via occluded/transparent embeds, post-send frame TOCTOU (`ERR_MOVED`).
6. Denial of Service: decompression bombs, pixel floods, cumulative image/glyph memory exhaustion, billion-laughs DAG `.amlb` graphs or property-slice overlaps, frame-table exhaustion (`256` frames), symbol-interning floods, cyclic styles, exponential CSS selectors, infinite bytecode/JS/timer loops.

**Out of Scope**:
- Physical/microarchitectural side channels (Spectre, power/EM) and covert timing channels (frame cadence, crash timing, shared host CPU/network contention).
- Compromised host OS, host browser JS engine (in Wasm playground mode), or Alien compiler/runtime bugs outside verified kernels.

### 1.3 Explicit Non-Goals

- Full Chromium/WebKit/Gecko parity: Shadow DOM, `contenteditable`, WebRTC, WebGL/WebGPU, Service Workers, complex CSS2.1 float/table quirks, or running arbitrary SPA frameworks (Gmail, Figma, Google Docs).
- Video codecs (H.264/VP9/AV1) or lossy WebP/AVIF in v1.
- Complex script OpenType shaping (`GSUB`/`GPOS` ligature positioning) and full UAX #9 BiDi in v1; Phase 1 uses `ttf` (`cmap` Format 4/12 + `kern` Format 0) and `unicode` (`graphemes`, `words`, `script`), with explicit hooks for v2.
- Optional Wasm module attachment inside `.aml`/`.amlb` is explicitly deferred to v2 so v1 has no unverified Wasm host-import ABI surface.
- Modifying `acr_tls`, `acr_quic`, `crypto`, or `x509`.
- Bare-metal Layer-0 display/NIC drivers as a v1 blocker.

---

## 2. Multi-Domain AlienOS Browser Architecture

AlienBrowser runs strictly within the delivered **unmodified** `os` / `os_ref` / `os_service` kernel limits ([`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md), `lib/os_ref.aln`, `lib/os_ref_ipc.aln`):
- Domain names strictly match `[A-Za-z0-9._-]{1,64}` (no colons).
- Domain count `<= 64`, manifest objects `<= 64`, cap table `<= 512`, live frames `<= 256`, channel queue `<= 64`, frame payload `<= 4,096` bytes.
- `os_vfs` global ceilings (`quota_file <= 65,536 B`, `quota_total <= 4,194,304 B`, `max_files <= 256`).
- **Explicit Kernel Behavior Accounted For**:
  1. `ipc_recv` returns only a frame handle (`"fN@k"`), NOT a sender `Principal`.
  2. `ipc-crash-cleanup` reclaims frames owned by or queued *to* a crashing domain, NOT outbound frames already queued *toward* `net`/`storage`/`compositor`.
  3. `os-alloc-frame` enforces only the global 256-frame ceiling and does NOT enforce per-domain quotas inside `os_ref_ipc`.

AlienBrowser addresses all three explicitly in §2.1, §2.2, and §2.3 without modifying frozen `os_ref*`.

### 2.1 Pre-Provisioned Domain Pool & Manifest Topology (20 Domains, 47 Objects)

Because AlienOS manifest objects are fixed at boot (`<= 64`) and domain names are never reused within a boot, AlienBrowser uses a **pre-provisioned fixed pool** of untrusted domains recycled via `init`-brokered `domain_begin_crash -> DRAIN_SLOT -> domain_begin_recovery -> domain_finish_respawn` (setting manifest override `restart_budget = 1000000`, above the default of `8`). If any pool slot enters terminal `FAILED` for any reason (`restart_budget` exhausted, generation counter saturated, or crash during recovery per [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) §8), `chrome` still runs the `DRAIN_SLOT(u)` drain/eviction barrier, permanently retires that slot from the pool, and allocates only from remaining healthy slots (never retrying respawn on a `FAILED` slot).

```text
+------------------------------------------------------------------------------+
| init (role: supervisor, sup: kernel) -- lifecycle broker for pool recycle    |
| chrome (role: supervisor, sup: init, trusted Tier-2 broker)                  |
|   - Owns raw input, URL bar, Security HUD, permission prompts (trusted path) |
|   - Owns NavigationPolicy + authenticated net nav records (nav_id, origin)   |
|   - NEVER parses untrusted .aml/.amlb/HTML/CSS/images/fonts                  |
|   - Runs DRAIN_SLOT barrier; registers TabPolicy(boot,dom,gen,nav_token)     |
+----+--------------------+----------------------+----------------------+------+
     |                    |                      |                      |
     v                    v                      v                      v
+----------+       +-------------+        +--------------+       +-------------+
| validator|       | net         |        | compositor   |       | storage     |
| (crash,  |       | (crash,     |        | (crash,      |       | (crash,     |
|  0 caps) |       |  !io/TLS)   |        |  no parsers) |       |  per-origin)|
| Parses + |       | Navigation  |        | Validates    |       | Enforces    |
| audits ->|       | Policy +    |        | DisplayList +|       | isolated    |
| CapReq + |       | TabPolicy + |        | outer clip + |       | origin      |
| canonical|       | SSRF/HTTPS/ |        | HitIndex +   |       | quotas      |
| .amlb    |       | redirects   |        | 256x256 tiles|       |             |
+----------+       +-------------+        +--------------+       +-------------+
                          ^                      ^                      ^
                          | dedicated per-slot   | dedicated per-slot   |
                          | BIPC channels        | BIPC channels        |
                          +----------+-----------+----------------------+
                                     |
             +-----------------------+-----------------------+
             |                                               |
    +-------------------+                           +-------------------+
    | tab-0 .. tab-7    |  (role: untrusted,        | embed-0 .. embed-3|
    | (8 reusable slots)|   sup: chrome)            | (4 reusable slots)|
    +-------------------+                           +-------------------+
```

**Complete Domain Table (20 domains <= 64)**:

- **`kernel`:**
  - **Role:** `microkernel`
  - **Supervisor:** `none`
  - **Crashable?:** No
  - **Notes:** Authoritative kernel state
- **`init`:**
  - **Role:** `supervisor`
  - **Supervisor:** `kernel`
  - **Crashable?:** No
  - **Notes:** Boot manifest operator & respawn broker (`domain_begin_recovery` / `domain_finish_respawn`)
- **`chrome`:**
  - **Role:** `supervisor`
  - **Supervisor:** `init`
  - **Crashable?:** No
  - **Notes:** Trusted Tier-2 browser UI, policy broker, gesture token minter; zero untrusted parsing
- **`validator`:**
  - **Role:** `service`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes
  - **Notes:** Zero-cap parser & `aml-sec-audit` sandbox; emits fixed-schema `CapRequest` + canonical `.amlb`
- **`decode`:**
  - **Role:** `service`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes
  - **Notes:** Zero-cap sandbox running `png`/`jpeg`/`gif`/`webp_lossless`/`bmp`/`svg`/`ttf` -> raw RGBA/alpha glyph bitmaps
- **`net`:**
  - **Role:** `service`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes
  - **Notes:** Network transport (`acr_http`/`acr_h2`/`acr_h3`/`acr_tls`); enforces `NavigationPolicy`, `TabPolicy`, SSRF, HTTPS, redirects
- **`compositor`:**
  - **Role:** `service`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes
  - **Notes:** Validates `DisplayList` + outer clip + `HitIndex`; blits pre-decoded bitmaps/glyphs only (zero codec parsers); `DisplaySink` output
- **`storage`:**
  - **Role:** `service`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes
  - **Notes:** Per-origin quota & prefix isolation (`/origins/<sha256>/`) over `os_vfs` (small) or `lib/db/store.aln` (native host)
- **`tab-0`..`tab-7`:**
  - **Role:** `untrusted`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes (recycled)
  - **Notes:** 8 origin-locked tab slots; zero ambient caps; never launched in a shared `os-run` bag with trusted roles
- **`embed-0`..`embed-3`:**
  - **Role:** `untrusted`
  - **Supervisor:** `chrome`
  - **Crashable?:** Yes (recycled)
  - **Notes:** 4 child-embed slots directly supervised by `chrome` (tabs never get `supervisor` role)

**Complete Manifest Object Table (47 objects <= 64, ZERO Cross-Tab IPC, Complete Reverse ACK Paths)**:
- **Infrastructure (11 objects)**:
  1. `vfs-root` (`vfs`),
  2. `clk-0` (`clock`),
  3. `sysinfo-0` (`sysinfo`),
  4. `ch-chrome-init` (`allowed_dst=["init","chrome"]`),
  5. `ch-chrome-net` (`["net","chrome"]`),
  6. `ch-chrome-val` (`["validator","chrome"]`),
  7. `ch-chrome-dec` (`["decode","chrome"]`),
  8. `ch-chrome-comp` (`["compositor","chrome"]`),
  9. `ch-chrome-stor` (`["storage","chrome"]`),
  10. `ch-net-val` (`["validator","net"]`, bidirectional so `validator` returns `BIPC` `CREDIT_ACK` directly to `net`),
  11. `ch-dec-comp` (`["compositor","decode"]`, bidirectional so `compositor` returns `BIPC` `CREDIT_ACK` directly to `decode`).
- **Per-Slot Dedicated Channels (12 untrusted slots `u` in `{tab-0..tab-7, embed-0..embed-3}` × 3 = 36 objects)**:
  1. `ch-u-in`: `allowed_dst = [u]` (`u` holds `V` only; ONLY trusted services `chrome`, `validator`, `net`, `storage`, `decode`, and `compositor` hold `S` with `G=0`, giving every service including `compositor` an authenticated direct path to return `CREDIT_ACK` and responses to `u`).
  2. `ch-u-comp`: `allowed_dst = ["compositor"]` (`u` holds `S` only; ONLY `compositor` holds `V`). Dedicated queue (`<= 64`) prevents one flooding tab from starving sibling tabs' compositor channels.
  3. `ch-u-svc`: `allowed_dst = ["chrome", "net", "storage", "decode"]` (`u` holds `S` only; ONLY those 4 services hold `V`).
- **Total**: `11 + 36 = 47 objects <= 64`, `20 domains <= 64`.
- **Structural Tab Isolation Property**: Because no untrusted slot `u2` is in `allowed_dst` or holds `V` on any channel where `u1` holds `S`, **direct tab-to-tab or tab-to-embed IPC is impossible at the kernel manifest level**.

### 2.2 Flow-Controlled Chunked IPC (`BIPC v1`), Per-Principal Quotas & Staged Worker Transfers

To respect AlienOS's `4,096 B` frame limit and `256`-frame global table cap without modifying `os_ref*`, all multi-KiB transfers use **`BIPC v1`**:

```text
Offset  Size  Field (40-byte little-endian header inside <= 4,096 B FrameCap payload)
0       4     magic = "BIPC"
4       4     stream_id (u32, monotonic per sender)
8       8     nav_token (u64, unpredictable CSPRNG token minted by chrome per navigation)
16      4     seq (u32, 0..total_chunks-1)
20      4     total_chunks (u32, 1..4137; cumulative data bytes <= caller stream ceiling <= 16 MiB)
24      2     chunk_len (u16, 0..4056; exact frame size == 40 + chunk_len <= 4,096 B; when END set, chunk_len >= 32)
26      2     flags (u16: MUST be in {0=DATA, 1=END, 2=ABORT, 4=CREDIT_ACK} -- pairwise mutually exclusive;
              ABORT and CREDIT_ACK MUST set chunk_len == 0, seq == 0, total_chunks == 1, sha256_prefix == 0)
28      4     credit_delta (u32, nonzero ONLY on CREDIT_ACK; 0 otherwise)
32      8     sha256_prefix (u64 LE: first 8 bytes of full 32-byte stream_sha256 interpreted as little-endian u64;
              0 on ABORT/CREDIT_ACK)
40      N     payload bytes (0..4056; on the END chunk, the final 32 bytes are the mandatory full 32-byte
              stream_sha256 trailer excluded from application data byte accounting; 16 MiB + 32 B = 16,777,248 B
              <= 4137 * 4056 = 16,779,672 B)
```

- **Full SHA-256 Stream Verification (Before Publication)**: Every non-`END` chunk carries `0..4,056` application data bytes. The final `END` chunk (`seq == total_chunks - 1`, `flags == 1`) MUST have `chunk_len >= 32`, carrying `chunk_len - 32` data bytes followed by the **32-byte full `stream_sha256` trailer** computed over all concatenated application data bytes (a 0-byte payload sends 1 `END` chunk with `chunk_len == 32` carrying `sha256("")`). Before publishing the reassembled payload, the receiver verifies `sha256(reassembled_data) == trailer_sha256` AND `u64_le(trailer_sha256[0..8]) == sha256_prefix`; on admission streams (`net -> validator`, `validator -> tab`), the receiver ALSO verifies `trailer_sha256 == expected_out_of_band_sha256` (`NavResult.raw_sha256` / `CapRequest.canonical_sha256`). Any mismatch discards the buffer fail-closed.
- **Trusted Adapter Per-Principal Frame Quota (Enforced BEFORE `os-alloc-frame`)**:
  - Because `os_ref_ipc` checks only the global 256-frame table limit, the trusted host/domain boundary adapter tracks `inflight_frames[principal]` across ALL owned, queued, and staged frames across all streams for each untrusted principal and rejects allocation with `ERR_QUOTA` **before** invoking `os-alloc-frame` whenever `inflight_frames[principal] >= 8`.
  - This guarantees at most `12 * 8 = 96` frames can ever be held by all 12 untrusted slots combined, reserving `>= 160` frames for trusted services and `CREDIT_ACK` traffic even under a malicious tab ignoring `BIPC` backpressure.
  - Counters reconcile atomically on `os-release-frame`, staged abort/commit/quarantine cleanup, and `DRAIN_SLOT(u)`.
- **Authenticated Boundary Ledger & `DRAIN_SLOT(u)` Retirement Barrier (Closes Stale-IPC Cross-Origin Replay)**:
  - `dom` is structurally authenticated by the dedicated per-slot channel (`ch-u-svc` / `ch-u-comp`). In addition, the trusted boundary adapter records `(actual_principal, frame_handle, channel, seq)` in a trusted dispatch ledger so services verify both channel identity and exact sender `(boot_id, dom, gen)` plus `nav_token`.
  - On EVERY tab/embed recycle (cross-origin navigation or crash), `chrome` executes a mandatory synchronous barrier:
    1. `domain_begin_crash(u)` transitions `u` to `QUIESCING` (blocking all new sends from `u`), **bumps `gen` (`gen + 1` per [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) §8)**, and atomically reclaims all frames owned by `u` or queued *to* `u` on `ch-u-in` (per [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) §6.4).
    2. **`DRAIN_SLOT(u)`**: **`chrome` itself** AND `net`, `storage`, `decode`, and `compositor` ALL drain and `os-release-frame` EVERY pending outbound frame addressed to them on `ch-u-svc` and `ch-u-comp` until `ipc_recv == nil`, cancel all pending effects and decode jobs for `u`, purge all in-flight reassembly buffers, and evict `u`'s cached bitmaps, glyph cache entries, and `HitIndex`.
    3. `init` runs `domain_begin_recovery(u) -> domain_finish_respawn(u)` (or if `u` enters `FAILED`, `chrome` permanently retires `u` after step 2).
    4. `chrome` mints a fresh CSPRNG `nav_token: u64`, registers the new `TabPolicy(boot_id, u, new_gen, nav_token)`, and delivers `nav_token` to `u` ONLY after step 3 completes.
- **Direct Move vs. Staged External Worker Transfers**:
  - In the single-process pure reference model (`os_ref`), `BIPC v1` chunks transfer via direct `os-send-move` (`ERR_MOVED` on reuse).
  - In the Wasm32 Browser Playground across Web Workers, `BIPC v1` uses the frozen AlienOS **staged transfer contract** ([`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) §6.2 & §6.4, `lib/os_ref_ipc.aln`):
    1. Sender calls `ipc_reserve_move` to reserve transfer handle `xfer`.
    2. The broker invokes `postMessage(..., [buf])`. Handling every possible runtime outcome fail-closed:
       - If `postMessage` throws before detachment (`buf.byteLength > 0`), the broker calls `ipc_abort_move(xfer)` cleanly to restore sender ownership (matching [`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`](ALIEN-OS-PLAYGROUND-DESIGN.md) §1.2).
       - If `postMessage` returns without throwing while `buf.byteLength > 0` (or detachment is otherwise unconfirmed after external transfer begins), the broker **MUST NOT** call `ipc_abort_move(xfer)` AND **MUST NOT** call `ipc_commit_detach(xfer)` (which takes only `xfer` with no detachment parameter); instead it withholds receiver publication and fails closed by crashing/recycling the sender domain via `domain_begin_crash` (reclaiming all staged frames per [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) §6.4).
    3. **ONLY** upon confirmed detachment (`buf.byteLength == 0`) does the broker invoke `ipc_commit_detach(xfer)`:
       - Pre-ownership trap failures (`ERR_PRINCIPAL`, `ERR_PERM`, `ERR_STATE`, `ERR_LIMIT` leaving the frame staged): retry boundedly or fail closed by crashing/recovering the sender domain; **never** publish on an ambiguous or failed call.
       - Trap success returning `{outcome: "quarantined", error}` (kernel re-validation failed; frame moved to `reclaimed` with `ipc_quarantine` effect): **terminal**; **never** publish to the receiver.
       - Receiver publication occurs **ONLY** on trap success returning **`{outcome: "committed", seq}`**.
- **Compact DisplayList & Brokered Asset Transfers**:
  - `tab-k` sends compact binary `DisplayList` chunks (`1..8` frames = `4..32 KiB`) over `ch-tab-k-comp`, never raw 256 KiB RGBA pixel tiles.
  - All image/SVG/font decoding runs inside zero-cap `decode` under a **`chrome`-brokered `DecodeJob(job_id, owner_dom, owner_gen, nav_token, src_sha256, max_w, max_h, max_bytes)`**. `compositor` accepts decoded buffers on `ch-dec-comp` ONLY when `(job_id, owner_dom, owner_gen, nav_token)` matches an active `chrome`-registered job AND independently verifies `w > 0 && h > 0 && w * h <= max_image_pixels && stride == w * 4 && buf_len == stride * h && owner_total_image_bytes + buf_len <= max_total_decoded_image_bytes` before registering `(owner_dom, owner_gen, asset_id)`.

### 2.3 Navigation Policy, Authenticated Admission, Capability Mapping & Trusted Path

1. **Top-Level `NavigationPolicy` vs. Document `TabPolicy` (Fixes Bootstrap & Untrusted-Origin Holes)**:
   - User-initiated top-level navigation in `chrome` uses a dedicated chrome-owned **`NavigationPolicy`** (independent of any tab's `TabPolicy`): allows `https:` (and operator-enabled `http:` or user-typed `aml:`), enforces SSRF/private-IP blocking, blocks remote->`aml:`, blocks HTTPS->HTTP downgrades, caps redirects at `5` hops, and caps response size/decompression.
   - `chrome` mints a unique `nav_id`, sends `NavFetch(nav_id, url, NavigationPolicy)` to `net`.
   - `net` follows top-level redirects under `NavigationPolicy`, computes `raw_sha256 = sha256(raw_body)`, sends the **authenticated `NavResult(nav_id, final_url, final_origin, content_type, raw_sha256)` directly to `chrome`**, and streams the exact `raw_body` over `ch-net-val` to `validator`.
   - `validator` parses & audits `raw_body`, produces canonical `.amlb` (for AML) with `canonical_sha256`, and sends ONLY a fixed-size **`CapRequest` (`<= 4 KiB` single frame)** to `chrome` containing:
     `{ nav_id, raw_sha256, canonical_sha256, policy_ver, format_kind, risk_tier, cap_mask, storage_quota, net_origins[<=16], img_origins[<=16], embed_origins[<=16], findings_summary[] }`.
   - **`chrome` NEVER accepts `final_origin` from `validator`**: `chrome` verifies `CapRequest.nav_id == NavResult.nav_id && CapRequest.raw_sha256 == NavResult.raw_sha256`, binds the new `TabPolicy` strictly to **`NavResult.final_origin`** (authenticated by `net`), resolves `:same-origin` into the concrete set `{ NavResult.final_origin }` separately for `net_origins`, `img_origins`, and `embed_origins`, runs the `DRAIN_SLOT` recycle barrier on a clean `tab-k` slot, registers `TabPolicy`, and instructs `validator` to stream the `canonical_sha256`-verified bytes to `tab-k`.
   - **Honest Failure Boundary**: Under a compromised `validator`, static audit warnings/UX badges are advisory, while `TabPolicy` (bound to `net`'s authenticated `final_origin` and verified by `chrome`'s scalar kernel) remains authoritatively enforced at runtime by `net`, `storage`, `decode`, and `compositor`.
2. **Browser Capability to AlienOS Rights & Brokered Grant Mapping**:

- **`0x0001`:**
  - **Name:** `CAP_NET_SAME_ORIGIN`
  - **OS / Broker Mechanism:** `ch-u-svc` (`S`)
  - **Scope & Attenuation:** Resolved `{ final_origin }` in `TabPolicy.net_origins`
  - **Enforcing Service:** `net` (every hop)
- **`0x0002`:**
  - **Name:** `CAP_NET_ALLOWLIST`
  - **OS / Broker Mechanism:** `ch-u-svc` (`S`)
  - **Scope & Attenuation:** `TabPolicy.net_origins` (`<= 16` HTTPS origins)
  - **Enforcing Service:** `net` (every hop)
- **`0x0004`:**
  - **Name:** `CAP_IMG_ALLOWLIST`
  - **OS / Broker Mechanism:** `ch-u-svc` (`S`)
  - **Scope & Attenuation:** `TabPolicy.img_origins` (`<= 16` HTTPS origins)
  - **Enforcing Service:** `net` + `decode`
- **`0x0008`:**
  - **Name:** `CAP_STORAGE`
  - **OS / Broker Mechanism:** `ch-u-svc` (`S`)
  - **Scope & Attenuation:** `/origins/<sha256(origin)>/`, `quota_bytes`
  - **Enforcing Service:** `storage` (collapses all quota errors to `ERR_QUOTA`)
- **`0x0010`:**
  - **Name:** `CAP_EMBED`
  - **OS / Broker Mechanism:** `ch-u-svc` (`S`)
  - **Scope & Attenuation:** `TabPolicy.embed_origins`, depth `< 4`
  - **Enforcing Service:** Brokered by `chrome` into `embed-*`
- **`0x0020`:**
  - **Name:** `CAP_CLIPBOARD_W`
  - **OS / Broker Mechanism:** `chrome`-brokered one-shot grant over `ch-u-svc`
  - **Scope & Attenuation:** Single write `<= 64 KiB` bound to `(boot_id,dom,gen,origin,op,arg_hash,gesture_id)`
  - **Enforcing Service:** `chrome` (consumed on first use)
- **`0x0040`:**
  - **Name:** `CAP_CLIPBOARD_R`
  - **OS / Broker Mechanism:** `chrome`-brokered one-shot grant over `ch-u-svc`
  - **Scope & Attenuation:** Single read bound to `(boot_id,dom,gen,origin,op,gesture_id)`
  - **Enforcing Service:** `chrome` (consumed on first use)
- **`0x0080`:**
  - **Name:** `CAP_FILE_OPEN`
  - **OS / Broker Mechanism:** Kernel `CAP_FLAG_ONESHOT` (`rights & ~96`, strips `G` & `K`) on `vfs-root`
  - **Scope & Attenuation:** Single user-chosen canonical path argument
  - **Enforcing Service:** Kernel `os_ref` + `chrome` picker
- **`0x0100`:**
  - **Name:** `CAP_EXTERNAL_NAV`
  - **OS / Broker Mechanism:** `chrome`-brokered gesture-verified navigation
  - **Scope & Attenuation:** Top-level navigation only after user click
  - **Enforcing Service:** `chrome` (never auto-triggered)

3. **Trusted Path & Anti-Clickjacking Invariants (`chrome` + `compositor`)**:
   - `chrome` exclusively receives raw host pointer/keyboard input and exclusively paints chrome-owned screen rectangles (URL bar, Security HUD, permission prompts).
   - `compositor` wraps every `tab-k` / `embed-m` display list in an unpoppable root clip assigned by `chrome` (`depth >= 1`; `PopClip` at depth 1 rejects the entire frame).
   - `chrome` mints monotonic `gesture_id` tokens on real user input; Tier-3 prompts render exclusively in chrome-owned regions and enforce a **`400 ms` anti-clickjacking input-enable delay**.
   - Any `embed-*` surface with effective `opacity < 0.9` or any pixel occluded by a sibling/parent layer receives **zero pointer events**.
   - `compositor` derives hit-testing strictly from the validated committed frame's `HitRegion` entries (never trusting unvalidated tab coordinates or stale generations).

---

## 3. Tier 1: Alien Markup Language (AML): Pure S-Expressions Everywhere

### 3.1 Pure Zero-Interning `.aml` Surface Reader & Grammar (v1)

Alien's `try-parse-lisp` permanently interns every unique symbol into the global symbol table and lowercases identifiers. To eliminate unbounded symbol-table memory growth on hostile documents, `lib/browser/aml_parse.aln` implements a **dedicated, pure `--caps none` zero-interning S-expression lexer/parser** over UTF-8 byte slices with explicit pre-allocation budgets (`AmlLimits`):
- **Case sensitivity**: Tag/style/token/field names are case-sensitive ASCII `[a-z][a-z0-9_-]{0,63}`; action constructors allow `[A-Za-z][A-Za-z0-9_-]{0,63}`.
- **Typed literals**: UTF-8 `"..."` strings (zero NULs, standard escapes), signed decimal integers (59-bit safe), `#RGB`/`#RRGGBB`/`#RRGGBBAA` colors (parsed directly to packed `u32` RGBA), units (`16px`, `50%`, `1fr`, `2rem`, `1MiB`, `64KiB`), `@token` lexical refs, and closed `:keyword` enums (unknown keywords fail closed `ERR_UNKNOWN_KEY`).

**Top-Level Schema (`(aml 1 ...)`):**

```lisp
(aml 1
  (head
    (title "AlienOS Status")
    (meta (lang "en") (desc "Live overview"))
    (caps none) ;; Mandatory: (caps none) OR (caps (net :same-origin) (img "https://cdn.example.com") (storage 256KiB))
    (theme
      (token bg #0e1116)
      (token fg #e6edf3)
      (token accent #58a6ff)
      (token rad 8)
      (style surface (bg @bg) (fg @fg) (pad 16px))
      (style card (:extends surface) (radius @rad) (border 1px #30363d) (gap 8px))))
  (state
    (count i64 0)
    (query str ""))
  (update
    (on (Inc) (set count (+ count 1)))
    (on (SetQuery q) (set query q)))
  (view
    (page :style surface
      (flow :max-w 960px :pad 24px :gap 16px
        (header
          (hstack :justify between :align center
            (h1 "AlienOS Status")
            (link :to "https://alien.dev/docs" "Docs")))
        (p "Pure " (strong "S-expression") " markup with zero HTML/CSS/JS baggage.")
        (grid :cols (auto-fit 240px) :gap 12px
          (box :style card
            (h2 "Counter")
            (p (bind-text (cat "Clicks: " (int->str count))))
            (btn :on-tap (Inc) "Increment")))))))
```

- **Closed Node Vocabulary (51 kinds, IDs `0..50`)**:
  - Document flow (`0..34`, 35 kinds): `0=page`, `1=section`, `2=header`, `3=footer`, `4=nav`, `5=article`, `6=aside`, `7=h1`, `8=h2`, `9=h3`, `10=h4`, `11=h5`, `12=h6`, `13=p`, `14=span`, `15=strong`, `16=em`, `17=code`, `18=pre`, `19=blockquote`, `20=ul`, `21=ol`, `22=li`, `23=table`, `24=thead`, `25=tbody`, `26=tr`, `27=th`, `28=td`, `29=hr`, `30=br`, `31=link`, `32=img`, `33=svg`, `34=text`.
  - Layout & App (`35..50`, 16 kinds): `35=flow`, `36=vstack`, `37=hstack`, `38=zstack`, `39=grid`, `40=box`, `41=scroll`, `42=lazy-list`, `43=btn`, `44=input`, `45=toggle`, `46=select`, `47=embed`, `48=bind-text`, `49=if-view`, `50=for-each`.
- **Inline SVG Rule**: `(svg :w <px> :h <px> "<svg ...>")` is decoded inside `decode` using `svg` with `SvgLimits` clamped to `BrowserLimits`. **Normative Security Rule**: external `href`/`xlink:href`/`@import`/`url(...)` references inside SVG are unconditionally rejected (only internal `#id` references permitted).
- **URL Slot Literal Discipline**: In Tier 0 (`PURE_STATIC`) and Tier 1 (`PURE_INTERACTIVE`), ALL URL slots (`link :to`, `img :src`, `embed :src`) MUST be static compile-time string literals. In Tier 2, dynamic URLs are allowed only on declared `net` effects and `img`/`link` nodes and re-validated via `sec-url-parse` + `TabPolicy`.

### 3.2 O(1) Lexical Styling (Zero CSS Cascade)

- `(token <name> <val>)`: immutable lexical scalar; forward/cyclic references fail closed (`ERR_STYLE_CYCLE`).
- `(style <name> [(:extends <parent>)] <prop>...)`: single inheritance up to depth `8`; flattened at parse time into a fixed 64-byte `ComputedStyle` record (§3.4).
- Inline node overrides merge in O(1) directly into the node's `ComputedStyle`. Deterministic `(media (:min-w <px>) ...)`, `(media (:max-w <px>) ...)`, `(media (:prefers-dark) ...)` predicates evaluate once from `(viewport_w_q4, viewport_h_q4, dark_mode)`.

### 3.3 Typed Reactive Bytecode VM (`AMLV1`, `lib/browser/aml_vm.aln`)

- **State Schema**: Fixed table of `<= 64` typed fields: `type_tag` in `{0=i64 (59-bit safe), 1=bool, 2=str (<=64 KiB each, <=512 KiB total state), 3=list<i64> (<=1024), 4=list<str> (<=1024)}`.
- **Typed Event Payloads**: `:on-tap (Act)` -> 0 args; `:on-input (Act $val)` -> `str` (`<= 4,096 B`); `:on-toggle (Act $b)` -> `bool`; `:on-select (Act $i)` -> `i64`; `:on-submit (Act)` -> 0 args.
- **Bytecode ISA (`AMLV1`: 25 Fixed Opcodes `0x01..0x19`)**:
  - `0x01 CONST_I64 (imm: i64)`, `0x02 CONST_BOOL (imm: u8)`, `0x03 CONST_STR (str_id: u32)`, `0x04 LOAD_FIELD (fid: u16)`, `0x05 STORE_FIELD (fid: u16)`, `0x06 LOAD_ARG (idx: u8)`, `0x07 ADD`, `0x08 SUB`, `0x09 MUL`, `0x0A DIV`, `0x0B MOD`, `0x0C EQ`, `0x0D LT`, `0x0E LE`, `0x0F AND`, `0x10 OR`, `0x11 NOT`, `0x12 STR_CAT`, `0x13 INT_TO_STR`, `0x14 LIST_LEN`, `0x15 LIST_GET`, `0x16 JMP (pc: u32)`, `0x17 JMP_IF_FALSE (pc: u32)`, `0x18 EMIT_EFFECT (eff_kind: u8, argc: u8)`, `0x19 HALT`.
- **Static Bytecode Verifier (Mandatory Before Execution)**:
  - Verifies exact instruction decoding (zero trailing bytes), all jump targets land on instruction boundaries inside `[0..code_len)`, exact abstract stack height (`<= 64`) and static type agreement at every merge point, valid `fid`/`str_id` indices, `EMIT_EFFECT` forbidden in Tier 1 (`(caps none)`), AND pure expression entrypoints (`expr_table`) contain ZERO `STORE_FIELD` and ZERO `EMIT_EFFECT` instructions.
- **Clamped Budgets & Atomic State + Effect Transactions**:
  - Document-declared `max_fuel` and `max_work` are strictly clamped to `min(doc_val, BrowserLimits.max_vm_fuel / max_vm_work)`.
  - Every opcode charges `1` fuel; `STR_CAT`/`INT_TO_STR` additionally charge `1 + out_len / 16` work units.
  - **Full Transactional Staging**: Both updated `State` AND emitted `AmlEffect`s are staged in a transaction buffer and published ONLY after handler completion AND re-evaluated view admission (`AmlLimits` + URL/cap checks) succeed. On division/modulo by zero, 59-bit overflow, cap overflow, or fuel/work exhaustion, **both staged state and staged effects are rolled back completely** with zero side effects.

### 3.4 Byte-Exact Canonical Binary Wire Format: `.amlb` (`AMLB` v1)

```text
Header (24 bytes, all little-endian):
  0..4    magic = "AMLB" (0x41 0x4D 0x4C 0x42)
  4..6    version = 1 (u16)
  6..8    flags (u16: bit0 = has_reactive; bits1..15 MUST be 0)
  8..12   total_bytes (u32; MUST equal exact input length, zero trailing bytes)
  12..14  section_count (u16; MUST be 5 if has_reactive==0, 6 if has_reactive==1)
  14      declared_risk_tier (u8: 0..3; MUST be >=1 if has_reactive==1; MUST match recomputed audit tier)
  15      reserved (u8; MUST be 0)
  16..20  crc32 (u32: IEEE CRC-32 via deflate/crc32 over bytes [0..16) || [20..total_bytes))
  20..24  reserved2 (u32; MUST be 0)

Section Directory (12 * section_count bytes at offset 24):
  Each entry: { tag: u32, off: u32, len: u32 }
  MUST appear in exact canonical order, 4-byte aligned, contiguous, non-overlapping,
  with ONLY 0..3 zero pad bytes to next 4-byte boundary between sections:
    0: "CAPS" (0x53504143)   3: "STYL" (0x4C595453)
    1: "META" (0x4154454D)   4: "NODE" (0x45444F4E)
    2: "STRS" (0x53525453)   5: "ACTN" (0x4E544341) [iff flags.bit0 == 1]
```

**Integrity Disclosure & Validation Order**: IEEE CRC-32 detects accidental corruption only and provides **zero adversarial authenticity** (authenticity comes from TLS 1.3 + SHA-256 `NavResult`/`CapRequest` binding). The decoder ALWAYS verifies total length, header invariants, exact directory layout, zero pad bytes, and full-file CRC-32 **before** interpreting any section.

**Exact Canonical Section Layouts (Ensuring `aml-encode-bin(aml-decode-bin(b)) == b` Everywhere)**:
1. **`CAPS`**: `{ cap_mask: u32, storage_quota: u32, net_origin_count: u16, img_origin_count: u16, embed_origin_count: u16, embed_policy_count: u16 (0..4) }`, followed by three inline lists (`net`, `img`, `embed`), each containing `{ byte_len: u16, utf8_bytes[byte_len] }` canonical origin strings in **strictly increasing byte-lexicographic order** (unique, self-contained, zero dependency on `STRS`), followed by `embed_policy_count` child policy records `{ cap_mask: u32, storage_quota: u32, net_origin_count: u16, img_origin_count: u16, embed_origin_count: u16, reserved: u16 (0) }` each followed by its own three sorted unique inline origin lists (exact byte consumption verified).
2. **`META`**: `{ title_str_id: u32, lang_str_id: u32, desc_str_id: u32 }` (exact 12 bytes, all valid `STRS` indices).
3. **`STRS`**: `{ count: u32 }` followed by `count` entries `{ byte_len: u32, utf8_bytes[byte_len] }` (valid UTF-8, zero NULs, cumulative bytes `<= max_string_bytes`, deduplicated in strictly increasing byte-lexicographic order). Exact byte consumption verified.
4. **`STYL`**: `{ count: u32 }` followed by `count` fixed **64-byte** little-endian `ComputedStyle` records, **deduplicated and sorted in strictly increasing raw 64-byte unsigned lexicographic order**, with every `STYL` record referenced by at least one `NODE` (no dead/duplicate styles; `-1` sentinel = `auto`/unset applies ONLY to the six signed `i32` dimensions below, whereas `i16` padding (`>= 0`) and margin (`[-32768, 32767]`) are exact Q4 values defaulting to `0`):
   - `0..4`: `w_q4: i32`, `4..8`: `h_q4: i32`, `8..12`: `min_w_q4: i32`, `12..16`: `min_h_q4: i32`, `16..20`: `max_w_q4: i32`, `20..24`: `max_h_q4: i32`,
   - `24..28`: `pad_t_q4: i16`, `pad_r_q4: i16`; `28..32`: `pad_b_q4: i16`, `pad_l_q4: i16`,
   - `32..36`: `margin_t_q4: i16`, `margin_r_q4: i16`; `36..40`: `margin_b_q4: i16`, `margin_l_q4: i16`,
   - `40..44`: `bg_rgba: u32`, `44..48`: `fg_rgba: u32`, `48..52`: `border_rgba: u32`,
   - `52..56`: `gap_q4: u16`, `border_w_q4: u16`; `56..60`: `radius_q4: u16`, `font_size_q4: u16`,
   - `60`: `opacity_q8: u8` (`0..255`),
   - `61`: `align_justify: u8` (`bits 0..3 = align` in `0..4`, `bits 4..7 = justify` in `0..5`; higher enum values fail closed),
   - `62`: `text_weight_flags: u8` (`bits 0..1 = text_align` in `{0=left, 1=center, 2=right}`, `3` forbidden; `bit 2 = bold`; `bit 3 = italic`; `bit 4 = clip`; `bit 5 = overflow_scroll`; `bits 6..7 MUST be 0`),
   - `63`: `grid_cols: u8` (`0..64`; `0` = auto-fit using `min_w_q4`; `> 64` fails closed). Exact byte consumption verified.
5. **`NODE`**: `{ node_count: u32, prop_count: u32 }`, followed by `node_count` fixed 32-byte records in **strict level-order (BFS) canonical order**:
   `{ kind: u8 (0..50), flags: u8, style_id: u16, first_child: u32, child_count: u32, prop_off: u32, prop_count: u16, action_id: u16, str_id: u32, aux_a: u32, aux_b: u32 }`,
   followed by `prop_count` 12-byte `{ key_id: u16, val_kind: u16, val_a: u32, val_b: u32 }` entries (exact byte consumption verified).
   - **Per-Kind Canonical Field, Bitfield & Sentinel Rules**:
     - `style_id: u16`: MUST satisfy `style_id < STYL.count` on every node.
     - `flags: u8`: `bit 0 = has_media_cond` (MUST equal `1` iff the node's `PROPS` slice contains at least one media key in `{2, 3, 4}`), `bit 1 = disabled`, `bit 2 = checked`, `bits 3..7 MUST be 0`; `bits 1..2` MUST be `0` unless `kind` in `{43=btn, 44=input, 45=toggle, 46=select}`.
     - `action_id: u16`: valid `handler_table` index when bound on interactive kinds `{43..46}`; MUST be sentinel `0xFFFF` when unbound or on any other kind.
     - `str_id: u32`: single canonical string slot: valid `STRS` index on `{31=link (:to), 32=img (:src), 33=svg (inline SVG), 34=text (body), 43=btn (label), 44=input (placeholder, or 0xFFFFFFFF if none), 47=embed (:src)}`; MUST be sentinel `0xFFFFFFFF` on all other kinds.
     - `aux_a: u32`, `aux_b: u32`: on `{32=img, 33=svg}`: `aux_a = w_q4, aux_b = h_q4`; on `{42=lazy-list}`: `aux_a = item_h_q4, aux_b = total_items`; on `{48=bind-text, 49=if-view, 50=for-each}`: `aux_a = expr_id, aux_b = 0`; on `{47=embed}`: `aux_a = embed_policy_idx` (`0 .. CAPS.embed_policy_count - 1`), `aux_b = 0`; on ALL other kinds: MUST be `aux_a = 0, aux_b = 0`.
   - **Closed `PROPS` Schema (`val_kind` in `0..2`, `key_id` in `0..13`, zero duplication with `NODE.str_id`/`CAPS.embed_policies`)**:
     - `val_kind`: `0=I64_Q4` (`val_a = i32_bits`, `val_b = 0`), `1=STR_ID` (`val_a = str_id`, `val_b = 0`), `2=BOOL` (`val_a in {0,1}`, `val_b = 0`).
     - `key_id` exact table: `0=alt (STR_ID)`, `1=field_bind (I64_Q4 field_id)`, `2=media_min_w (I64_Q4)`, `3=media_max_w (I64_Q4)`, `4=media_dark (BOOL)`, `5=cols_spec (I64_Q4)`, `6=rows_spec (I64_Q4)`, `7=colspan (I64_Q4)`, `8=rowspan (I64_Q4)`, `9=a11y_label (STR_ID)`, `10=test_id (STR_ID)`, `11=nav_target (STR_ID)`, `12=select_opts (STR_ID)`, `13=scroll_axis (I64_Q4: 0=y,1=x)`. Any unknown `key_id > 13`, unknown `val_kind > 2`, mismatched `val_kind`, nonzero `val_b`, or out-of-range index fails closed.
   - **Dual O(N) Partition Verification (Eliminates Both Tree-DAG & Property-Overlap DoS)**:
     1. *Tree partition*: `node_count >= 1`, root = `0`, `child_cursor = 1`. For `i = 0 .. node_count - 1`: if `child_count == 0` require `first_child == 0`; else require `first_child == child_cursor && first_child > i && child_count <= node_count - child_cursor`, then `child_cursor += child_count`. After loop require `child_cursor == node_count` AND max depth `<= max_depth`.
     2. *Property-slice partition*: `prop_cursor = 0`. For `i = 0 .. node_count - 1`: if `node.prop_count == 0` require `prop_off == 0`; else require `prop_off == prop_cursor && node.prop_count <= NODE.hdr.prop_count - prop_cursor` AND strictly increasing `key_id` within `[prop_off .. prop_off + node.prop_count)`, then `prop_cursor += node.prop_count`. After loop require `prop_cursor == NODE.hdr.prop_count`.
6. **`ACTN`** (when `flags.bit0 == 1`):
   - Header: `{ field_count: u16, handler_count: u16, expr_count: u16, reserved: u16 (0), code_bytes: u32, max_fuel: u32, max_work: u32 }`.
   - `field_table[field_count]`: `{ name_str_id: u32, type_tag: u8 (0..4), pad: u8[3] (0), init_val: i64 }` where `init_val` encodes: signed 59-bit int for `i64`; `0/1` for `bool`; valid `STRS` index for `str`; `0` (empty list) for `list<i64>`/`list<str>`.
   - `handler_table[handler_count]`: `{ action_id: u16, arg_type: u8, pad: u8 (0), entry_pc: u32 }` (strictly increasing `action_id`).
   - `expr_table[expr_count]`: `{ expr_id: u16, ret_type: u8, pad: u8 (0), entry_pc: u32 }` (strictly increasing `expr_id`; referenced by `NODE.aux_a` on `bind-text`/`if-view`/`for-each` nodes; statically verified zero `STORE_FIELD`/`EMIT_EFFECT`).
   - `code[code_bytes]`: verified by `aml-vm-verify`. Exact byte consumption verified.

---

## 4. Security Validation, Network Policy & Formal Verification

### 4.1 Gate 1: Canonical URL, IDNA, Origin, SSRF, TLS & Network Policy (`sec_url.aln`, `net.aln`)

- **Canonical URL Algorithm (`sec-url-parse`)**:
  - Shared across navigation, `fetch`, `img`, `embed`, redirects, and storage keying.
  - Rejects ASCII control bytes (`0x00..0x1F`, `0x7F`), backslashes `\`, spaces in scheme/authority, userinfo (`@`), empty hierarchical hosts, ports outside `1..65535`, percent-encoded authority delimiters (`%2f`, `%5c`, `%40` in host), and root-escaping `..` segments.
  - **Explicit Host & IDNA/Punycode Policy**: ASCII DNS labels obey RFC 1123 (`1..63` bytes/label, `<= 253` bytes total, lowercase, trailing root dot stripped for origin comparison). `xn--` A-labels are decoded with RFC 3492 Punycode validation (malformed `xn--` labels fail closed `ERR_INVALID_HOST`), checked via `unicode/script` for mixed-script confusables (emitting `WarnHomograph` and always displaying ASCII A-label in `chrome`). Raw non-ASCII hostnames containing disallowed, control, BiDi-override, or unassigned codepoints fail closed `ERR_INVALID_HOST` (and until full UTS #46 IDNA mapping lands in v2, unsupported raw Unicode hosts fail closed rather than passing through unnormalized).
- **Closed Scheme Allowlist**:
  - `https:` (default), `aml:` (internal AlienOS/AlienBrowser pages; remote `https:`/`http:` origins are unconditionally forbidden from navigating to, redirecting to, fetching, or embedding `aml:` -> `ERR_SCHEME_DENIED`), `http:` (ONLY via `chrome`/operator `allow_insecure_http` flag, NEVER from `https:` top-level -> `ERR_MIXED_CONTENT`), bounded passive `data:image/{png,jpeg,gif,webp};base64,...` (`<= max_data_image_bytes`, opaque unique origin, decoded inside `decode` only when `allow_data_images` enabled). Unconditionally rejected: `javascript:`, `vbscript:`, `file:`, `blob:`, unknown schemes.
- **SSRF, Private-Network & DNS-Rebinding Protection (`net.aln`)**:
  - Rejects obfuscated IPv4 literals (`2130706433`, octal `0177.0.0.1`, hex `0x7f.1`, shorthand `127.1`).
  - Blocks remote origins from connecting to private/loopback/link-local/unspecified ranges both as IP literals AND after DNS resolution (pinning the validated IP to `acr-tls-connect-opts` / `acr-tls-connect-ca` while verifying RFC 6125 hostname against `sni` to defeat DNS rebinding): `0.0.0.0/8`, `10.0.0.0/8`, `100.64.0.0/10`, `127.0.0.0/8`, `169.254.0.0/16`, `172.16.0.0/12`, `192.168.0.0/16`, `::/128`, `::1/128`, `fc00::/7`, `fe80::/10`, and IPv4-mapped `::ffff:0:0/96` matching blocked IPv4 ranges (overridable for loopback tests only via operator `allow_loopback_net`).
- **TLS, Redirects, Decompression & Credentials (`net.aln`, effects `!io !fs-ro`)**:
  - Uses public `lib/acr_http.aln`, `lib/acr_h2.aln`, `lib/acr_h3.aln`, and `lib/acr_tls.aln` with system/configured CA bundle and strict hostname verification (**never** `-insecure`, fail-closed on cert errors with zero click-through).
  - Supports at most `5` redirect hops (`hops` in `0..4`, `hops >= 5` fails with `ERR_TOO_MANY_REDIRECTS`). Every hop re-runs `sec-url-parse`, SSRF/IP check, HTTPS->HTTP downgrade block (`ERR_TLS_DOWNGRADE`), AND active policy check (`NavigationPolicy` for top-level nav; `TabPolicy` for subresources/effects) BEFORE connecting.
  - **Bounded Whole-Buffer Decompression**: Caps compressed wire size BEFORE invoking `deflate/gzip-decompress-limit`, `zlib-decompress-limit` (RFC 9110 `Content-Encoding: deflate`), `deflate-decompress-limit`, or `zstd/decompress-limits` with `effective_max_out = min(max_response_bytes, max(65536, compressed_len * max_decompress_ratio))`.
  - Default `Referrer-Policy: no-referrer`; origin-partitioned `SameSite=Lax` cookies stored in `storage` (stripped on cross-origin subresources & redirects); cross-origin `fetch` enforces CORS preflight & `Access-Control-Allow-Origin` response headers independently of request permission.

### 4.2 Gate 2: Hierarchical Overflow-Safe Resource Budgets (`lib/browser/limits.aln`)

All checks verify nonnegative bounds (`0 <= used <= limit`, `need <= limit - used`) within 61-bit fixnum and runtime ceilings (`< 64 MiB` strings, `< 33,554,432` typed vec elements):

- **`max_doc_bytes`:**
  - **Default:** 4 MiB
  - **Hard Ceiling:** 16 MiB
  - **Scope / Protects Against:** Document payload OOM
- **`max_response_bytes` / `max_decompress_ratio`:**
  - **Default:** 16 MiB / 50x
  - **Hard Ceiling:** 16 MiB / 100x
  - **Scope / Protects Against:** Network & zip/zstd bombs
- **`max_redirects`:**
  - **Default:** 5
  - **Hard Ceiling:** 5
  - **Scope / Protects Against:** Redirect loop
- **`max_depth` / `max_nodes`:**
  - **Default:** 64 / 50,000
  - **Hard Ceiling:** 128 / 100,000
  - **Scope / Protects Against:** Stack overflow & node flood
- **`max_styles` / `max_style_depth`:**
  - **Default:** 2,048 / 8
  - **Hard Ceiling:** 4,096 / 8
  - **Scope / Protects Against:** Style table & cycle DoS
- **`max_strings` / `max_string_bytes`:**
  - **Default:** 32,768 / 4 MiB
  - **Hard Ceiling:** 65,536 / 16 MiB
  - **Scope / Protects Against:** String pool flood
- **`max_viewport_pixels`:**
  - **Default:** 3,686,400 (2560×1440)
  - **Hard Ceiling:** 8,294,400 (3840×2160)
  - **Scope / Protects Against:** RGBA `<= 33,177,600 B < 33.5M` `u8-vec` cap & `< 64 MiB` str cap
- **`max_image_bytes` (compressed encoded input):**
  - **Default:** 8 MiB
  - **Hard Ceiling:** 16 MiB
  - **Scope / Protects Against:** Compressed image wire DoS
- **`max_image_pixels` (single decoded image):**
  - **Default:** 4,194,304 (16 MiB RGBA)
  - **Hard Ceiling:** 8,294,400 (31.6 MiB RGBA)
  - **Scope / Protects Against:** Single decoded bitmap flood
- **`max_total_decoded_image_bytes` (per tab):**
  - **Default:** 32 MiB
  - **Hard Ceiling:** 64 MiB
  - **Scope / Protects Against:** Cumulative multi-image OOM
- **`max_data_image_bytes`:**
  - **Default:** 512 KiB
  - **Hard Ceiling:** 1 MiB
  - **Scope / Protects Against:** Inline `data:image/*` abuse
- **`max_font_bytes` / `max_subresources`:**
  - **Default:** 4 MiB / 64
  - **Hard Ceiling:** 8 MiB / 128
  - **Scope / Protects Against:** Hostile `.ttf` & subresource fan-out
- **`max_glyph_cache_entries` / `_bytes`:**
  - **Default:** 4,096 / 8 MiB
  - **Hard Ceiling:** 8,192 / 16 MiB
  - **Scope / Protects Against:** Glyph cache OOM (FIFO eviction)
- **`max_display_cmds`:**
  - **Default:** 100,000
  - **Hard Ceiling:** 250,000
  - **Scope / Protects Against:** Paint list DoS
- **`max_inflight_frames_per_tab`:**
  - **Default:** 8
  - **Hard Ceiling:** 8
  - **Scope / Protects Against:** Enforced by trusted adapter before `os-alloc-frame`
- **`max_vm_fuel` (turn) / `max_tab_cumulative_fuel`:**
  - **Default:** 500,000 / 20,000,000
  - **Hard Ceiling:** 2,000,000 / 50,000,000
  - **Scope / Protects Against:** Infinite loops & timer-loop starvation
- **`max_vm_heap_objs` / `max_vm_heap_bytes`:**
  - **Default:** 16,384 / 8 MiB
  - **Hard Ceiling:** 65,536 / 16 MiB
  - **Scope / Protects Against:** Script object & string/array byte OOM
- **`max_dom_mutations` / `max_pending_timers` / `max_microtasks_per_turn`:**
  - **Default:** 10,000 / 32 / 256
  - **Hard Ceiling:** 20,000 / 64 / 512
  - **Scope / Protects Against:** Event-loop & DOM thrash
- **`max_selector_work`:**
  - **Default:** 200,000
  - **Hard Ceiling:** 1,000,000
  - **Scope / Protects Against:** Exponential CSS selector DoS
- **`max_embeds` / `max_embed_depth`:**
  - **Default:** 4 / 4
  - **Hard Ceiling:** 4 / 4
  - **Scope / Protects Against:** Matches `embed-0..embed-3` pool
- **`max_browser_total_reassembly_bytes`:**
  - **Default:** 64 MiB
  - **Hard Ceiling:** 128 MiB
  - **Scope / Protects Against:** Global concurrent BIPC reassembly ceiling

`svg` (`SvgLimits`) and `ttf` (`TtfLimits`) are always clamped to `BrowserLimits` before invocation.

### 4.3 Gate 3: Static Security Auditor (`lib/browser/sec_validate.aln`)

`aml-sec-audit(doc, final_origin, policy)` runs inside `validator`, producing `SecReport`:
- **Tier 0 (`PURE_STATIC`, `no_auto_fetch = t`)**: `(caps none)`, zero reactive state/bytecode, **zero automatic subresource fetches of ANY kind** (forbids both cross-origin AND same-origin `img`/`font`/`embed` URL fetches; only inline safe SVG without external refs or bounded inline data images if policy allows), zero effects. Static `link :to` hyperlinks are passive user-clicked navigation only.
- **Tier 1 (`PURE_INTERACTIVE`, `no_auto_fetch = t`)**: `(caps none)`, verified `AMLV1` bytecode with zero `EMIT_EFFECT` ops, zero automatic subresource fetches (same-origin or cross-origin), static-literal-only `link :to` targets.
- **Tier 2 (`SCOPED_ORIGIN`, `no_auto_fetch = nil`)**: Declares typed `(net ...)`, `(img ...)`, `(embed ...)`, and/or `(storage <quota>)`. All static URLs MUST be covered by their matching typed origin list; runtime requests are enforced by `net`/`storage` via `TabPolicy`.
- **Tier 3 (`PRIVILEGED`, `no_auto_fetch = nil`)**: Requests user-gesture one-shot grants (`clipboard-*`, `file-open`, `external-nav`), never auto-granted on load.
- **Structured Embed Attenuation**: After resolving `:same-origin` into concrete `{ final_origin }`, every `(embed :src url (caps ...))` MUST satisfy:
  1. `child.cap_mask & ~parent.cap_mask == 0` AND `(child.cap_mask & CAP_GRANT_AND_REVOKE) == 0`,
  2. **Per-class concrete origin subset**: `child.net_origins ⊆ parent.net_origins`, `child.img_origins ⊆ parent.img_origins`, `child.embed_origins ⊆ parent.embed_origins` (preventing `:same-origin` from widening a cross-origin embed!),
  3. `child.storage_quota <= parent.remaining_storage_quota` (atomically reserved across siblings),
  4. `embed_depth < max_embed_depth` (`4`), AND runtime embed navigation intersects child policy with parent effective policy on every hop.

### 4.4 Gate 4: Build-Time Formal Verification Kernel (`verify_sec.aln` & `verify_sec_theorems.lean`)

Gate 4 is a **build/CI merge acceptance gate** with explicit separation between linear scalar contracts and bitwise/nonlinear/relational Lean 4 theorems:

1. **`lib/browser/verify_sec.aln` (checked by BOTH `build/alien --verify-native` AND `build/alien --verify` Lean 4 extraction, `0 sorry`)**:
   - Every function carries explicit nonnegative & 61-bit range preconditions (`0 <= x <= 2^50`):
     - `sec-tier-classify(cap_mask, has_code, has_any_subres, has_priv)`: proves tier in `0..3`, monotonicity, and **Tier-0 Classification Soundness** (`tier == 0 => cap_mask == 0 && has_code == 0 && has_any_subres == 0 && has_priv == 0`).
     - `sec-mixed-content-ok?(top_scheme, sub_scheme, allow_http)`: HTTPS top-level never admits HTTP; remote origins never admit `aml:`; non-allowlisted schemes return `0`.
     - `sec-redirect-ok?(hops, from_scheme, to_scheme, dest_in_allowlist)`: `hops >= 5 => 0`, HTTPS->HTTP downgrade `=> 0`, `dest_in_allowlist == 0 => 0`.
     - `sec-budget-check-add(used, need, limit)`: `0 <= used <= limit && need >= 0 => (ok == 1 <-> used + need <= limit)`.
     - `sec-frame-step(state, owner_gen, caller_gen, op)`: **7-state** scalar transition model covering both direct moves AND Wasm staged transfers (`0=FREE, 1=TAB_OWNED, 2=QUEUED, 3=COMP_OWNED, 4=RECLAIMED, 5=STAGED, 6=QUARANTINED` -- where state `6` models the frozen API's `reclaimed` + `ipc_quarantine` outcome on failed `ipc_commit_detach` re-validation), proving stale generation rejection, tab write/send legal ONLY in state `1`, pre-detach abort (`5 -> 1`) forbidden once external transfer begins, post-move/post-stage tab access returns `ERR_MOVED`, quarantine (`5 -> 6`) is terminal/unpublishable, and `COMP_RECV` transitions `2 -> 3`.
     - `sec-clip-depth-step(depth, op, max_depth)`: `PopClip` never drops `depth` below `1` (root compositor viewport clip unpoppable); `PushClip` never exceeds `max_depth`.
     - `sec-embed-quota-split(parent_rem, child_req, depth, max_depth)`: sibling quota deduction preserves `0 <= new_rem <= parent_rem` and `child_depth = depth + 1 <= max_depth`.
2. **`lib/browser/verify_sec_theorems.lean` (checked by `bench/verify/run_verify.aln --verify-acr-file` + `lean -DwarningAsError=true` + `#print axioms` restricted to `{propext, Classical.choice, Quot.sound}`)**:
   - Bitwise capability attenuation & lattice laws: `sec_cap_attenuate_subset` (`(child &&& ~~~parent) = 0`), idempotency, monotonicity, one-shot stripping of **both `G` (32) and `K` (64)** (`rights &&& ~~~96`), and `sec_cap_allows_zero_mask` (`doc_mask = 0 -> allows = 0` for all active capability bits).
   - Nonlinear pixel-budget safety (`w > 0 -> h > 0 -> w <= max_px / h -> w * h <= max_px`) and `BIPC` cumulative checked-addition stream bound (`0 <= acc <= max_stream_bytes -> 0 <= chunk_data_len <= 4056 -> chunk_data_len <= max_stream_bytes - acc -> acc + chunk_data_len <= max_stream_bytes`, covering partial final chunks and exact 32-byte `END` trailer subtraction).

**Refinement & Merge-Gate Discipline**: Runtime enforcement in `sec_url.aln`, `sec_validate.aln`, `net.aln`, `compositor`, and `os_browser.aln` invokes `verify_sec.aln` directly. Local developer machines without `lean` on PATH may emit `[SKIP]` for Lean checks, **but Phase 1–3 merge acceptance REQUIRES a Lean-equipped host where all three verification commands pass with `0 sorry` (skipped proofs are incomplete acceptance)**.

---

## 5. Unified Layout, Text, Paint & Compositor Pipeline

### 5.1 Deterministic Q4 Geometry & Layout (`lib/browser/layout*.aln`)

- **Q4 Coordinate Envelope**: All coordinates use Q4 fixed-point units (`1 px = 16 Q4`) clamped to `[-536870912, 536870911]` (`[-2^29, 2^29 - 1]`, matching `lib/touch/verify_touch.aln`) with saturating arithmetic.
- **Deterministic `f64 -> Q4` Text Measurement**: `q4-from-f64(x)` maps nonfinite or `<= 0.0` to `0`, else `floor(x * 16.0 + 0.5)` clamped to `[0, 536870911]`. Kerning uses `ttf` (`kern` Format 0 only in v1); wrapping uses `unicode/words` + `graphemes` with deterministic character fallback.
- **Layout Modes**:
  1. **Block & Inline Flow (`layout_flow.aln`)**: block stacking (explicit `gap` in AML; margin collapsing in Legacy mode), inline span wrapping, tables (capped at `64` cols).
  2. **Flexbox (`layout.aln`)**: row/column, grow/shrink, wrap, alignment, gap, deterministic integer remainder distribution.
  3. **Grid (`layout_grid.aln`)**: fixed px, `fr` tracks (deterministic remainder allocation), `auto`, `(auto-fit <min-px>)`, row/col gaps.
  4. **Scroll & Virtualized `lazy-list`**: O(visible rows + overscan) windowing with scroll offsets clamped to `[0, max_scroll_q4]`.

### 5.2 Validated DisplayList, Committed HitIndex & Tiled Paint (`lib/browser/paint.aln`)

- **DisplayList Command Set**: `FillRect`, `FillRoundedRect`, `StrokeRect`, `BlitGlyphRun`, `BlitBitmap`, `PushClip`, `PopClip`, and **`HitRegion(rect_q4, node_id, hit_kind, target_idx)`** (`hit_kind`: `0=Action(action_id)`, `1=Link(literal_url_idx)`, `2=Input(field_id)`, `3=Scroll(box_id)`).
- **Compositor Validation Before Commit**:
  - Verifies `(sender_dom, sender_gen, nav_token, frame_seq)`, wraps the list in an unpoppable root clip (`depth >= 1` via `sec-clip-depth-step`), verifies `depth == 1` at end, verifies every `bitmap_id` belongs to `(sender_dom, sender_gen)` (registered via brokered `decode` job), verifies every `HitRegion` `target_idx` against the tab's admitted action/literal-URL table, intersects every `HitRegion` with the active clip stack (dropping empty intersections), and enforces `max_display_cmds`.
  - Hit queries run strictly inside `compositor` over the committed frame's `HitIndex` in **reverse paint order** (topmost `z` wins).
- **Glyph Cache & `256×256` Tiled Rasterizer**:
  - Bounded FIFO glyph cache (`4,096` entries / `8 MiB`) keyed by **`(owner_dom, owner_gen, full_font_sha256, codepoint, size_q4)`** (full 32-byte SHA-256 + owner namespace prevents cross-origin cache collisions and probes).
  - Viewport divided into `256×256` RGBA tiles with per-tile command hashes for dirty-tile incremental repaints.
  - **Pluggable `DisplaySink`s**: (1) Headless RGBA/PNG (`png`), (2) `wasm32-web` `<canvas>` + Security HUD + AlienOS Inspector, (3) native host window / future Layer-0 framebuffer.

---

## 6. Phase 2: AlienWeb Dual-Serve Integration (`lib/web/aml.aln`)

Additive module over `web.types` and `web.html` (acyclic import `web.aml -> browser.{aml_ast,aml_bin,sec_validate}, web.{types,html}`):

- **Opaque `SafeAml`**: Private constructor minted ONLY after `aml-sec-audit` passes; seals immutable canonical `.aml` text, `.amlb` binary, `risk_tier`, and `doc_sha256`. Server-side `SafeAml` is advisory serialization safety; receiving browsers ALWAYS re-audit independently.
- **Response Helpers (Matching `web.types` Convention)**:
  - `resp-aml-text(status, headers, safe-aml)`: sets `Content-Type: application/vnd.alien.aml+sexp; charset=utf-8` and `X-Content-Type-Options: nosniff`.
  - `resp-aml-bin(status, headers, safe-aml)`: sets `Content-Type: application/vnd.alien.aml+bin` and `X-Content-Type-Options: nosniff`.
- **RFC 9110 §12.5.1 Content Negotiation (`web-negotiate-aml`)**:
  - Handles multiple/malformed `Accept` headers, parameters, and `q=0.000..1.000` weights.
  - Selects `.amlb` or `.aml` ONLY on exact media-type match with `q > 0` (`q=0` rejects; `*/*` and `application/*` NEVER select AML and always fall back to `SafeHtml`).
  - Unconditionally attaches **`Vary: Accept`** on every negotiated response.

---

## 7. Phase 3: Tier-2 Bounded Legacy Web Engine

### 7.1 Zero-Duplication Reuse of `html5` & `css_selector`

- Directly imports `html5`, `html5_sanitize`, and `css_selector` once available on `origin/main`. Phase 1 and Phase 2 have zero dependency on them.

### 7.2 CSS Stylesheet Parser & Cascade (`css_parse.aln`, `css_cascade.aln`)

- Pure `--caps none --strict-types` parser supporting rulesets, comma-separated selectors (`css-parse-selector`), declarations, `!important`, inline `style="..."`, `@media` (`min-width`, `max-width`, `prefers-color-scheme`), custom properties (`--var`, `var(--var, fallback)` with depth/cycle guard `<= 8`), shorthands (`margin`, `padding`, `border`, `border-radius`, `background`, `flex`, `gap`, `font`), **`display` (`block`, `inline`, `flex`, `grid`, `table`, `none`)**, **`box-sizing` (`content-box`, `border-box`)**, units (`px`, `em`, `rem`, `%`, `vw`, `vh`, `fr`, `auto`), colors, UA default stylesheet, and `max_selector_work` budget.

### 7.3 Legacy Security Boundary, ES Subset VM & Mediated DOM (`js_parse.aln`, `js_vm.aln`, `js_dom.aln`)

- **Classification**: Every legacy HTML page is admitted as **Tier 2 (`SCOPED_ORIGIN`, same-origin default)**, or **Tier 0 (`PURE_STATIC`)** ONLY in **Safe Reader Mode**, which cancels pending timers/fetches, revokes grants, runs `html5_sanitize` fixpoint sanitization, disables JS completely, blocks ALL automatic subresource fetches, and re-admits before displaying the Tier-0 badge.
- **Complete URL & Active-Sink Mediation Table**:

- **`<script src>`:** Same-origin HTTPS only; routed through `net` + `TabPolicy`; inline `<script>` runs inside per-tab fuel-bounded VM
- **`<form action>`:** User-submit gesture only; `sec-url-parse` + mixed-content + origin check
- **`<meta http-equiv="refresh">`:** Unconditionally blocked in v1
- **`<base href>`:** Same-origin only after `sec-url-parse`; cross-origin `<base>` rejected
- **`<a ping>`:** Stripped / unconditionally ignored
- **`img src` / `srcset` / CSS `url()` / `@import` / `@font-face`:** Every URL passes `sec-url-parse` + mixed-content + `TabPolicy` before any fetch
- **`eval` / `new Function` / `innerHTML` / `outerHTML` / `insertAdjacentHTML` / `document.write`:** **Unconditionally forbidden in v1** (fail-closed `SecurityError`)

- **ES Subset VM & Mediated DOM**:
  - Pure `--caps none --strict-types` lexer, depth-capped parser, stack bytecode compiler, and fuel/heap-metered VM supporting `let`/`const`/`var`, `f64`, UTF-8 strings, booleans, `null`/`undefined`, arrays, objects, closures, control flow, `try`/`catch`/`finally`, `Array`/`String`/`Object`/`Math`/`JSON`, bounded `Promise` microtasks (`<= 256`/turn), and bounded `setTimeout` (`<= 32` pending timers driven by virtual/chrome clock ticks, capped by `max_tab_cumulative_fuel`).
  - **Uncatchable Resource Exhaustion & Builtin Work Charging**: Fuel exhaustion, `max_vm_heap_objs`, and `max_vm_heap_bytes` (`8 MiB` aggregate string/array/object bytes) terminate execution immediately and **bypass script `catch` and `finally` blocks**. Expensive builtins charge proportional work (`JSON.parse`/`stringify`: `1 + bytes / 8`; string/array ops: `1 + len / 16`; `querySelector*`: `selector_work`).
  - Per-tab isolated intrinsics (zero cross-tab prototype sharing).
  - Mediated DOM (`getElementById`, `querySelector`/`All`, `createElement`, `createTextNode`, `appendChild`, `removeChild`, `textContent`, `getAttribute`/`setAttribute`/`removeAttribute`, `classList`, `style`, `addEventListener`, `console.log`) routes EVERY mutation through closed element/attribute/style allowlists (structural `createElement`/`appendChild`/`removeChild` live in the active `JsRealm` execution only; later page rebuilds restore saved text, attribute, and style diffs onto parsed HTML nodes).
  - `fetch(url, opts)` returns an async `JsEffect` mediated by `net` (never synchronous I/O), enforcing `TabPolicy`, SSRF blocking, per-hop redirect validation, and CORS response headers.

---

## 8. Module Plan, Acceptance Criteria & Benchmarks

### 8.1 Planned Module Layout (Wave R0: every `lib/**/*.aln <= 2,000 LOC`, every fn `<= 150 LOC`, `max-waivers 0`)

- **Phase 1 (Pure Core, `--caps none --strict-types`)**:
  - `lib/browser/{limits,sec_url,verify_sec,aml_ast,aml_parse,aml_bin,sec_validate,aml_vm,layout,layout_flow,layout_grid,paint,os_browser,browser}.aln`
  - `lib/browser/verify_sec_theorems.lean`
- **Phase 1 (Adapters & Demos)**:
  - `lib/browser/net.aln` (`!io !fs-ro` native HTTP/1.1/2/3 + TLS 1.3 transport via `acr_http`/`acr_h2`/`acr_h3`/`acr_tls`)
  - `examples/alien_browser/{browser_cli,browser_wasm,build_browser_wasm}.aln` + `examples/alien_browser/web/` (zero-server interactive `wasm32-web` browser + Security HUD + AlienOS Inspector; uses bundled fixtures or an explicitly TCB-scoped host bridge)
- **Phase 2 (AlienWeb Dual-Serve)**:
  - `lib/web/aml.aln` (`--caps none --strict-types`) + `examples/alien_browser/dual_serve.aln`
- **Phase 3 (Tier-2 Legacy Engine)**:
  - `lib/browser/{css_parse,css_cascade,legacy_bridge,js_parse,js_vm,js_dom}.aln` (`--caps none --strict-types`)
- **Tests & Benchmarks**:
  - `tests/browser/{run_browser_tests,test_browser_core,test_browser_security,test_browser_fuzz,test_browser_layout_paint,test_browser_os,test_browser_legacy,test_browser_wasm}.aln`
  - `bench/browser/{run_browser_bench,aml_vs_html_bench,layout_bench,paint_bench,js_vm_bench}.aln`

### 8.2 Executable Acceptance Criteria & Security Test Gates

Every phase MUST pass all repository hygiene and verification gates before merge:
1. **Static, Format & Doc Gates**: `./build/alien-test --only 0` (Wave R0 zero new waivers), `build/alien-fmt --check`, `build/alien-run tools/scripts/sync-doc-links.aln --check`, `--caps none --strict-types` check on all pure modules, and `0` private/internal references.
2. **Formal Verification Gate (Merge-Mandatory on Lean-Equipped Host)**:
   - `build/alien --verify-native --lib-dir lib lib/browser/verify_sec.aln` (100% pass).
   - `build/alien --verify --lib-dir lib lib/browser/verify_sec.aln` (Lean 4 extraction + kernel check of the scalar implementation, `0 sorry`).
   - `build/alien-run bench/verify/run_verify.aln --verify-acr-file lib/browser/verify_sec_theorems.lean` (`lean -DwarningAsError=true`, `0 sorry`, `#print axioms` restricted to `{propext, Classical.choice, Quot.sound}`).
   - Local hosts without `lean` on PATH may emit `[SKIP]` for Lean checks, but skipped runs are incomplete and do NOT satisfy merge acceptance.
3. **Adversarial Security Suite (`test_browser_security.aln`)**:
   - URL/scheme/IDNA smuggling (`javascript:`, `JaVaScRiPt:`, `java\tscript:`, `\\evil.com`, `https://good.com@evil.com`, `file:///etc/passwd`, `data:text/html,...`, NULs, encoded authority delimiters, malformed `xn--`, mixed-script IDN homographs, remote->`aml:` block).
   - SSRF & redirect tests (obfuscated IPv4 `2130706433`/`0x7f.1`/`127.1`, `[::1]`, RFC1918, `169.254.169.254`, DNS-rebinding post-resolution block, 5-hop cap, HTTPS->HTTP downgrade, cross-origin redirect allowlist escape, `NavigationPolicy` vs `TabPolicy` separation).
   - Tier-0/1 `no_auto_fetch` enforcement (both cross-origin AND same-origin `img`/`font`/`embed` rejected under `(caps none)`, dynamic URL in Tier-0/1 `link :to` rejected, external SVG refs rejected).
   - AlienOS domain/IPC/capability tests: forged handle (`ERR_PERM`), one-shot double-spend (`ERR_REVOKED`), kernel `CAP_FILE_OPEN` `G`+`K` strip (`rights & ~96`), `chrome`-brokered clipboard one-shot consumption, cross-tab IPC structural impossibility, **stale-IPC pre-stuffed frame defeated by `DRAIN_SLOT(u)` + CSPRNG `nav_token`**, **direct `os-alloc-frame` 256-frame exhaustion defeated by adapter per-principal 8-frame quota**, multi-chunk (`>8` frames) `BIPC` transfers exercising `CREDIT_ACK` over `ch-u-in`, untrusted `validator` attempting to spoof `final_origin` rejected against `net`'s `NavResult`, `:same-origin` concrete resolution preventing cross-origin embed widening (`ERR_CAP_ESCALATION`), storage `ERR_QUOTA` indistinguishability, `BIPC` `ERR_MOVED` post-send trap, revocation during pending effects, pool recycling across >70 cross-origin navigations, and live sibling-tab survival on crash.
   - Compositor & trusted-path tests: unbalanced `PopClip` attempting to pop root clip rejected, cross-owner `decode` asset injection rejected, forged `HitRegion` action/URL targets rejected, occluded/low-opacity embed receives zero pointer events, prompt `400 ms` clickjacking guard verified.
   - VM & Legacy Tier-2 security tests: `AMLV1` transactional rollback of BOTH state and staged effects on fault; uncatchable JS fuel/heap exhaustion bypassing `catch`/`finally`; `eval`/`new Function`/`innerHTML`/`document.write`/`<meta refresh>`/`<a ping>` rejected; Safe Reader Mode cancels pending effects, revokes caps, sanitizes fixpoint, and blocks all auto-fetches.
4. **Deterministic 50,000-Trial Fuzz Gate (`test_browser_fuzz.aln`)**:
   - Fixed PRNG seed (`--seed <u64>`, default printed in output) running 50,000 hostile mutations across `.aml`, `.amlb` (including shared-child DAGs, property-slice overlaps, trailing bytes, section overlaps, CRC mismatches, declared-tier spoofing, canonical round-trip `encode(decode(b)) == b`, alternative-encoding rejection, and text/binary rejection equivalence), URL parser, CSS, and JS VM under explicit memory/fuel caps (`--gc-size` bounded, zero uncaught raises, zero OOM).
   - Wired into `tests/browser/run_browser_tests.aln` and registered in `tests/run_pkg_test.aln` (plus live Wasm Node.js E2E test in `test_browser_wasm.aln`).

### 8.3 Competitive Benchmarks & Optional Comparators (`bench/browser/`)

Reproducible quiet-window benchmarks comparing:
- **W1 (Parse + Validate + Style)**: `.aml` & `.amlb` vs HTML5 + CSS (`html5` + `css_selector` required in-repo baseline; optional external comparators C `lexbor`, Rust `html5ever`, Node/V8 emit `[SKIP]` if absent). Target: `.amlb` cold parse+style **>= 20x faster** and **>= 3x smaller** on the wire than equivalent HTML5+CSS on the pinned corpus.
- **W2 (Layout)**: 1,000-node flow, 200-card responsive Grid, 10,000-row virtualized `lazy-list` (vs optional Rust `taffy` / Go / Node).
- **W3 (Tiled RGBA Paint)**: 1280×720 full paint `<= 16 ms`; incremental single-tile dirty repaint `<= 2 ms`.
- **W4 (AlienOS Multi-Domain Browser)**: Recycled tab admission, `BIPC v1` `DisplayList` handoff, and crash recovery latency.
- **W5 (Tier-2 ES VM)**: Compute + mediated DOM query/update loop (vs optional QuickJS / Boa / Node).

---

## 9. Phased Execution Roadmap

1. **Phase 0 (This Doc)**: Unanimous `APPROVE` across three independent reviews; indexed in [`docs/README.md`](README.md); `sync-doc-links.aln --check` clean.
2. **Phase 1 (Security Core + AML + Layout/Paint + AlienOS Browser + Wasm Demo)**:
   - Implement pure core modules, `verify_sec` + Lean 4 (`0 sorry`), `net.aln`, headless PNG CLI, and zero-server `wasm32-web` interactive demo; pass all Phase 1 acceptance gates (§8.2) and land on `origin/main`.
3. **Phase 2 (AlienWeb Dual-Serve)**:
   - Coordinate with `web` owners, implement `lib/web/aml.aln` (`SafeAml`, RFC 9110 `Accept` negotiation, `Vary: Accept`) and live dual-serve demo; pass gates and land.
4. **Phase 3 (Tier-2 Legacy Engine & Competitive Benchmarks)**:
   - Implement CSS parser/cascade, `legacy_bridge` over `html5` + `css_selector`, fuel-bounded ES VM + mediated DOM, Safe Reader Mode, and `bench/browser/`; profile and optimize until #1 or measured architectural ceiling; pass all gates and land.

## Runnable Implementation & Verification

- Examples & WebAssembly quickstart: [`examples/alien_browser/README.md`](../examples/alien_browser/README.md) (6 stripped zero-import Wasm32 profiles: Lean Web `2.61 MiB` / `1.03 MiB` gz9, Lazy JS `1.47 MiB` / `584 KiB` gz9, Lazy Media `2.18 MiB` / `887 KiB` gz9, Full 46-export `5.51 MiB` / `2.17 MiB` gz9, Slim `1.03 MiB` / `419 KiB` gz9, Core `525 KiB` / `219 KiB` gz9; Wave 19E native mobile `--release --aot-only --a11y-strict` with `ios-arm64.o` `34,514 B` / `13,587 B` gz9, `-24.2%` vs Apple Clang `-O2`, and `lint-a11y = 0`).
- Unified test & Lean 4 proof runner (V14, **19/19** gates, **543** public / **564** total Lean 4.36.0 `0 sorry` proofs, **934/934** security assertions, **8.0M** fuzz trials, **82** offline corpus pages covering authored V14 fixtures and real-world captures): `./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln`

---

## Using Universal AlienMVC with AlienBrowser & the Compositor

**[Universal AlienMVC](ALIEN-MVC-GUIDE.md)** integrates with AlienBrowser at two clean boundaries without modifying `lib/browser/*`:

1. **Web dual-serve**: AlienMVC web controllers can pair `defview` `SafeHtml` responses with explicit `web.aml/safe-aml-seal` + `web-negotiate-aml` for native `.aml`/`.amlb` clients.
2. **Compositor `DisplayList` presentation**: [`lib/mvc/display.aln`](../lib/mvc/display.aln) lowers `defui-view` `VNode` trees into `browser.paint/DisplayCmd` frames validated through `compositor-validate-display-list` (`HIT-ACTION` bounds-checked for every hit region), powering both Native Desktop apps ([`mvc.desktop`](../lib/mvc/desktop.aln)) and 2-domain AlienOS GUI apps ([`mvc.os`](../lib/mvc/os.aln)).

See the **[Alien App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**, and **[Universal AlienMVC Design](ALIEN-MVC-UNIVERSAL-DESIGN.md)**.
