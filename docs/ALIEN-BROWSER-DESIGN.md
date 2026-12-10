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

---

## 10. AlienBrowser V15 Architecture Addendum

*Status: approved (v15, Round 15 escalation closed with Opus 5.5 `APPROVE` 0C/0H/0M, Neon 4 `APPROVE` 0C/0H/0M, and all Sol R15/R16 clarifications folded into §10).*

This section specifies the core architecture, security invariants, per-profile ABI contracts, benchmark methodology, and Lean 4 formal proof plan for **AlienBrowser V15 (`?v=15.0`)**. Every pure browser module under `lib/browser/` MUST remain `--caps none --strict-types`, `<= 1,450 LOC` (Wave R0), zero `!dyn` (except `os_browser.aln` matching `os_ref`), and `0` Wasm imports across all six compiled Wasm32 profiles (`alien_browser_web.wasm`, `alien_browser_js.wasm`, `alien_browser_media.wasm`, `alien_browser.wasm`, `alien_browser_slim.wasm`, `alien_browser_core.wasm`).

### 10.1 Sub-750 KiB Cold Wasm32 Diet Wave 5, Per-Profile ABI & State Handoff

1. **Measured Cold Wasm32 Byte Budget (`alien_browser_web.wasm`):**
   - Current V14 baseline on `origin/main`: stripped release `2,350,221 B` (`2.24 MiB`) raw / `914,119 B` (`892.7 KiB`) gz9 (unstripped section attribution build has `2,172,328 B` code across `2,997` functions).
   - Planned relocations out of cold `examples/alien_browser/browser_wasm_web.aln` into lazy `examples/alien_browser/browser_wasm_media.aln` (preserving every existing export in Unified Full `examples/alien_browser/browser_wasm.aln`):
     - `browser.omnibox_search` + `db_mobile.search*` (`143+` fns): approx `-125 KiB` unstripped code.
     - `browser.reader` + `legacy_html` lowering path: approx `-75 KiB` unstripped code.
     - AML Studio exports (`browser_audit_aml_json`, `browser_find_in_page_json`, `browser_render_aml_hidpi_rgba`, `browser_aml_hidpi_click_json` pulling `aml_parse`, `aml_style`, `aml_vm`, `aml_bin_enc`, `sec_validate`, `session`, `layout`, `paint`): approx `-300 KiB` unstripped code.
     - `--wasm-compact` runtime stack/buffer sizing: `-11 KiB` raw (`-1 KiB` gz9).
     - Added CSS V15 (`lib/browser/web_v15.aln` + paint hooks): approx `+45 KiB` code.
   - Because shared reachable code and gzip compression are non-additive across modules, exact feasibility is verified by a combined stripped release build under the exact release command (`--target wasm32-web -O2 --wasm-strip --wasm-compact`) and `gzip -9`.
   - **Hard Gate 20 Ratchets (single binary-KiB definition):** Stripped `alien_browser_web.wasm` MUST satisfy **`<= 768,000 B` (`750.0 KiB`) gz9** AND **`<= 1,992,294 B` (`1.90 MiB`) raw**, and ALL 6 shipped Wasm32 profiles are individually gated on **`0` Wasm imports**.
2. **Per-Profile V14-to-V15 ABI Manifest & Zero-Collision Exports:**
   - **Unified Full (`alien_browser.wasm`, `examples/alien_browser/browser_wasm.aln`):** Preserves EVERY existing V14 export symbol and signature unchanged (`47` existing exports) plus additive V15 exports (`browser_media_reader_mode_json`, `browser_media_load_font`, `browser_audio_validate_pcm_json`, `browser_sync_admc_demo_json`, `browser_js_version == 15`, `browser_web_status_json` reporting `"version":"15.0"`). Full includes all JS-DOM V15 and Media/Sync/Audio features.
   - **Cold Lean Web (`alien_browser_web.wasm`, `examples/alien_browser/browser_wasm_web.aln`):** Retains cold HTML5+CSS5 rendering (`browser_render_web_rgba`, `browser_web_scroll_rgba`), HiDPI TTF fonts (`browser_load_font`), subresource registration (`browser_web_clear_subresources`, `browser_web_add_css`, `browser_web_add_image`, `browser_web_put_image_rgba`), forms, hit-testing, hover preview, text selection, `browser_audit_url_json`, and `browser_web_status_json` (`"version":"15.0"`). Documented V15 lean-split relocation: 6 non-cold exports (`browser_omnibox_search_json`, `browser_web_reader_mode_json`, `browser_audit_aml_json`, `browser_find_in_page_json`, `browser_render_aml_hidpi_rgba`, `browser_aml_hidpi_click_json`) move off cold `alien_browser_web.wasm`; direct single-module callers use `alien_browser.wasm` (Full), while split-mode callers feature-detect via `typeof wasm.exports[name] === "function"` and route lazily to `alien_browser_media.wasm`.
   - **Lazy Tools & Media (`alien_browser_media.wasm`, `examples/alien_browser/browser_wasm_media.aln`):** Keeps all V14 media/WAL/OS exports and adds:
     - `browser_media_load_font(slot, font_ptr, font_len) -> i64`: initializes the lazy Media instance's own `BwState` TTF font slots (`sans`/`bold`/`mono`) from the shell's already-fetched font bytes before invoking AML HiDPI render/click, guaranteeing identical glyph metrics and layout parity with Full without shared Wasm memory.
     - `browser_media_reader_mode_json(html_ptr, html_len, title_ptr, title_len, vw, dark, out_buf, out_cap) -> i64` (distinct symbol from stateful 2-arg `browser_web_reader_mode_json(out_buf, out_cap)` in Full, zero C-ABI collision).
     - `browser_omnibox_search_json`, `browser_audit_aml_json`, `browser_find_in_page_json`, `browser_render_aml_hidpi_rgba`, `browser_aml_hidpi_click_json`.
     - `browser_audio_validate_pcm_json(rate, channels, frames, block_pow2, ring_cap, out_buf, out_cap) -> i64` and `browser_sync_admc_demo_json(out_buf, out_cap) -> i64`.
   - **Lazy JS (`alien_browser_js.wasm`, `examples/alien_browser/browser_wasm_js.aln`):** Excludes cold Web and Media codecs; bumps `browser_js_version() -> 15`; preserves V14 exports and adds additive V15 `fetch`/RegExp/DOM JSON fields (§10.3.1).
   - **Slim (`alien_browser_slim.wasm`) & Core (`alien_browser_core.wasm`):** Unchanged standalone AML+Paint and Binary AML/Security Core profiles (`--wasm-compact` evaluated on Core).
3. **Split-Instance State Handoff & Generation-Gated Safe Reader Mode Ordering:**
   - The trusted host shell (`browser_demo.mjs`) owns active page state `(raw_html, title, vw, dark, aml_src, aml_state_n, aml_scroll_px, cached_font_bytes)` and initializes `alien_browser_media.wasm` via `browser_media_load_font` on first lazy instantiation; zero shared Wasm linear memory is assumed.
   - **Safe Reader Mode Publication Barrier (§7.3 preserved across split instances):** Entering Reader Mode executes a strictly ordered, generation-gated transition:
     1. Capture `reader_gen = ++nav_gen` and increment `realm_gen`; immediately close old JS dispatch and completion admission and cancel all pending timers, in-flight `fetch()` requests, AND pending CSS/image/media subresource loads (every page-scoped async callback AND every `browser_web_add_css` / `browser_web_add_image` / `browser_web_put_image_rgba` mutation checks `captured_gen === nav_gen`, discarding stale completions on both sides of the Reader commit).
     2. Discard active JS realm state, revoke page grants, and invoke `browser_web_clear_subresources()` on `alien_browser_web.wasm` (which atomically bumps the Wasm-internal `page_gen` epoch and drops all hostile external stylesheets, decoded images, and form state).
     3. Lazily load `alien_browser_media.wasm` (if not loaded) and call stateless `browser_media_reader_mode_json(raw_html, title, vw, dark)` to produce sanitized Tier-0 Reader HTML.
     4. **Indivisible Pre-Commit Generation Check & Publication:** Immediately after awaiting `alien_browser_media.wasm` (with zero further `await`s), synchronously verify `nav_gen === reader_gen`; if navigation occurred during the await, abort and discard the stale Reader result; otherwise synchronously re-admit and render the Tier-0 Reader HTML in `alien_browser_web.wasm` with JS execution AND ALL automatic subresource fetches disabled (`no_auto_fetch = true`), and publish the Tier-0 Reader badge in the same synchronous tick.
4. **Cold-Load Route & Zero-Cold-Fetch Fixtures:**
   - In `examples/alien_browser/web/browser_demo.mjs`, the default landing page `aml://home` is an HTML5/CSS5 document rendered directly through `alien_browser_web.wasm`'s `browser_render_web_rgba` (it does NOT invoke `browser_render_aml_hidpi_rgba`).
   - Cold-load trace fixtures (`aml://home` and the image-free, script-free HTML5/CSS5 fixture) MUST fetch ONLY `index.html`, `browser_demo.css`, `browser_demo.mjs`, `alien_browser_web.wasm`, and subsetted OFL TTF fonts (`0` cold fetches of `alien_browser_js.wasm`, `alien_browser_media.wasm`, `browser_persist_alienfs.mjs`, or `browser_reader_ai.mjs`).
   - Lazy activation & `frame_js_mode` classification (unified rule): `alien_browser_js.wasm` activates (and the frame commits as `LIVE_JS_REALM`) iff a loaded page contains **any admitted executable JS feature (`<script>` elements OR supported inline event handler attributes such as `onclick`/`onsubmit`/`onchange`/`oninput`)** OR the user explicitly invokes JS evaluation; pages with none of those features (including `aml://home` and the cold trace fixture) commit as `NO_JS_STATIC` with `0` Lazy JS fetches. `alien_browser_media.wasm` activates ONLY when a page requires image/SVG/PDF/audio decoding OR the user activates Reader Mode, Omnibox Search, AML Studio (raw `.aml` documents), Live OS Inspector, or V13 WAL migration (all stateless Media JSON exports use the existing stateless `-1 - needed_len` resize-and-retry contract). `browser_persist_alienfs.mjs` activates ONLY on explicit bookmark/history/state write or non-default profile restore; `browser_reader_ai.mjs` activates ONLY on explicit user click.
5. **Shared-Module Consolidation:**
   - Reuse `lib/deflate.aln`, `lib/png_geom.aln`, `lib/media_geom.aln`, `lib/db_mobile/`, and `lib/touch/web_bundle.aln` directly rather than duplicating compression, image geometry, Merkle sync, or minifier code in `lib/browser/`.

### 10.2 CSS V15 Deterministic Rendering, Selectors & Anti-Spoofing (`lib/browser/web_v15.aln`)

All CSS V15 features execute purely in `lib/browser/web_v15.aln` (and paint/layout hooks in `web_paint_v11.aln`, `web_style.aln`, `web_engine_core.aln`, `paint_fx.aln`) with deterministic failure fallback and aggregate work budgets:

1. **CSS Gradients (`linear-gradient`, `radial-gradient`):**
   - Parsed into fixed-cap `CssGradient`: `kind` (`1 = linear`, `2 = radial`), `angle-deg` normalized to `[0, 359]` (accepting finite integer `deg` and directional keywords `to top|right|bottom|left` plus diagonals `to top right` etc.; non-`deg` units `rad`/`turn`/`grad` and nested functions are rejected fail-closed as `nil`).
   - **Stops (single deterministic rule):** Requires **`2 <= n <= 8`** valid stops (`n < 2` or `n > 8` or any invalid stop color/syntax rejects the entire gradient to `nil`, preserving cascade fallback). Stop positions accept `%` in `[0, 100]` scaled to per-mille `[0, 1000]` (clamped); `px` stop positions are rejected fail-closed. Omitted first/last offsets default to `0` / `1000`; omitted interior offsets distribute linearly between nearest specified neighbors. Monotonicity is enforced by clamping `pos[i] = max(pos[i], pos[i-1])`.
   - **Zero-Width Hard Stops:** When `pos[i] == pos[i-1]`, interpolation selects stop `i` directly for `t >= pos[i]` and stop `i-1` for `t < pos[i]` with zero division.
   - **Radial Geometry:** Centered ellipse inscribed in the painted border box (`cx = x + w/2`, `cy = y + h/2`, `rx = max(1, w/2)`, `ry = max(1, h/2)`), normalized distance `t = clamp(0, 1000, isqrt_scaled(dx^2/rx^2 + dy^2/ry^2))` using checked 64-bit integer intermediates before clipping.
2. **CSS `box-shadow` & `opacity`:**
   - **`box-shadow`:** Capped at **`<= 4` comma-separated shadows** (`> 4` rejects the declaration fail-closed). Clamps apply in **CSS px before `dpr` scaling**: `offset-x/y` clamped to `[-128, 128]`, `blur-radius` in `[0, 16]` (`< 0` rejected fail-closed), `spread-radius` in `[-64, 64]`. First valid shadow is painted using bounded multi-ring alpha falloff (`<= 8` rings). Empty expanded rect after negative spread (`w <= 0 || h <= 0`) is a clean no-op. `inset` shadows clip strictly to the element's padding box; outset shadows clip strictly to the content viewport (never covering trusted chrome/HUD). Aggregate shadow paint cap: **`<= 64` shadowed boxes per frame** (further shadows skipped deterministically).
   - **`opacity` (Explicit Per-Operation Subset):** Parsed finite float in `[0.0, 1.0]` scaled to `[0, 255]`, multiplied into inherited element opacity (`eff_op = exact_div255(parent_op * elem_op)`) and applied to fill, border, text, and image alpha via `v15-blend-exact`. This is explicitly documented as a zero-offscreen-buffer per-operation opacity subset (not full CSS isolated group compositing for overlapping siblings).
   - **Aggregate V15 Effect, Unified Frame Raster & Stream Entry Budgets (Staged Marker Admission & Scroll Coherence):** Gradients and box-shadow rings share a per-frame clipped effect-pixel budget **`MAX-V15-FX-PIXELS = 4,194,304`** (`4M` effect pixel ops/frame), checked BEFORE rasterizing each effect primitive; if exceeded, gradients fall back to a solid stop-0 fill and shadows are skipped. Independently, **EVERY individual raster primitive** (`fill_rect`, `gradient_rect`, `fallback_solid_rect`, `border`, `image`, `outset_shadow`, `inset_shadow`, **each individual glyph bitmap blit**, `text_decoration`, `progress/meter`, whether opaque OR translucent) passes through ONE common admission check charging BOTH its exact clipped pixel area against **`MAX-FRAME-RASTER-PIXELS = 16,777,216`** (`16M` clipped pixel ops/frame) AND its stream slot against **`MAX-STREAM-OPS = 65,536`** total committed stream entries (bounding both memory and hit-test scan time to `O(65,536)`) BEFORE committing. **Staged Hit-Marker Admission:** An element's hit-candidate marker is staged and committed ONLY after its required visual primitives pass both `MAX-FRAME-RASTER-PIXELS` and `MAX-STREAM-OPS` admission (an intentionally transparent admitted element with zero visual primitives commits its marker iff remaining raster budget `> 0` and remaining stream slots `> 0`); if an element's first visual primitive fails admission, its staged marker is dropped along with all subsequent primitives, coverage records, and subsequent elements' markers. **Scroll-Strip Coherence Rule:** Whenever either the previous committed frame OR the current frame hit any budget (`fx_budget_hit || raster_budget_hit || stream_cap_hit`), `browser_web_scroll_rgba` disables incremental framebuffer strip-shift reuse and executes a full-viewport repaint from the current committed stream so scrolled pixels and hit coverage always agree identically with a fresh render.
   - **Authoritative Conservative Paint-Op Occlusion & Anti-Clickjacking (§8.2 preserved):** In `web_engine_core.aln` (trusted layout+paint builder inside `alien_browser_web.wasm` and `alien_browser.wasm`), rasterization and pointer hit-testing consume the **exact same committed paint-operation stream** tagged with a monotonic **`frame_id`** (incremented on every render, scroll, resize, or CSS/image commit):
     - **Three Distinct Roles (`dispatch_node_id`, `hit_owner_id`, `action_desc`) & Target Eligibility:**
       - An element is **hit-eligible** iff its own effective opacity `eff_op >= 51` (`>= 0.20`). Any interactive element with `eff_op < 51` is **ineligible**: it emits NO hit-candidate marker AND sets `hit_owner_id = 0` for itself and ALL its descendants (so neither the dim element nor any painted child can resolve a hit).
       - Every hit-eligible, budget-admitted interactive element (anchors, form controls, standalone elements with a registered JS event listener, AND clickable DOM children inside an anchor/control/listener ancestor) stages and commits a clipped **hit-candidate marker** `(clip_rect, hit_owner_id, dispatch_node_id, action_desc, realm_incarnation, dom_rev, frame_id, target_kind)` directly into the committed stream at its paint position:
         - **`dispatch_node_id`**: the clicked element's own stable `node_id` (where DOM event dispatch and upward bubbling begin).
         - **`hit_owner_id`**: the innermost hit-eligible (`eff_op >= 51`) interactive ancestor's paint-box ID, used strictly for non-self-occlusion.
         - **`action_desc = PresentedAction(action_owner_node_id, form_node_id, action_kind, dest_url, form_method, target_attr)`**: typed canonical descriptor of the nearest enclosing hit-eligible default-action DOM element (`<a>` or form control; `action_owner_node_id = 0` if none) captured **from the presented frame** (binding `form_node_id` and canonical `form_method` for submit controls in addition to `dest_url` and `target_attr`; kept strictly separate from listener registration so a no-op logging listener on a `<span>` inside `<a href>` still preserves `action_desc`, while binding the user gesture strictly to the presented destination, method, and owning form!).
       - Registering a JS event listener bumps `dom_rev` so the renderer refreshes markers.
       - **Generated Pseudo-Box Ownership:** Generated `::before`/`::after` pseudo-boxes NEVER emit hit-candidate markers (they cannot extend a link's hit area outside the host element's box), and inherit their host element's `hit_owner_id` strictly for non-self-occlusion ONLY inside their host element's clipped border box (`clip_rect <= host.border_box`, so `a::before` text inside an `<a>` does not block clicks on its own link, while any foreign element's `::before` STILL occludes underlying links!).
       - Independently, **EVERY individual committed raster primitive** (including each individual glyph bitmap blit so overlapping translucent glyphs under negative `letter-spacing` accumulate accurately!) emits a coverage record `(clip_rect, hit_owner_id, op_alpha_upper)` where `op_alpha_upper` is a conservative upper bound on source alpha painted in `clip_rect` (`exact_div255(color_a * eff_op)` for solid fills/borders/shadows/glyphs/decorations/progress/meter; `max_i(exact_div255(stop[i].a * eff_op))` for variable-alpha gradients; `eff_op` for images). Skipped primitives emit NO coverage record.
     - **Two-Phase Candidate-Relative Floor-Division Transmittance Walk (Marker-Only Resolution):**
       - **Phase 1 (Select Topmost Candidate Marker):** Scan committed stream entries in reverse order to find the **topmost** hit-candidate marker `M` (at stream index `k`) whose `clip_rect` contains `(x, y)` (paint coverage ops NEVER resolve a hit on their own). If none exists, return miss.
       - **Phase 2 (Candidate-Relative Occlusion Above `M`):** Initialize **`rem_trans = 255`** and scan ONLY committed coverage records strictly ABOVE `M` (stream indices `j > k`, never inspecting page backgrounds at `j < k`!). For each coverage op at `(x, y)` whose `op.hit_owner_id != M.hit_owner_id` (so `M`'s own descendants with `hit_owner_id == M.hit_owner_id` do not occlude `M`, while STILL occluding any OTHER target `M2` with `M2.hit_owner_id != M.hit_owner_id` painted below them!; transparent `op_alpha_upper == 0` leaves `rem_trans` unchanged), update using **floor division**:
         `rem_trans = (rem_trans * (255 - op_alpha_upper)) / 255`
         (proven lower bound on exact real transmittance `255 * prod(1 - a_i / 255)`, avoiding nearest-rounding drift such as `38, 4, 4, 4, 4`), early-exiting immediately as miss whenever `rem_trans <= 204` (`>= 20%` cumulative occlusion). If `rem_trans > 204` after index `N - 1`, `M` resolves cleanly to `(M.frame_id, M.frame_js_mode, M.realm_incarnation, M.dom_rev, M.dispatch_node_id, M.action_desc, M.hit_owner_id)`. Pointer hit-testing and event dispatch execute synchronously against the **currently presented `frame_id`** (input is closed during transitions until a new frame publishes, and any queued hit whose `frame_id` has been superseded by a scroll, resize, navigation, or CSS/image commit is discarded before dispatch!). **Admitted Frame Mode Branching:** Every committed frame carries a trusted `frame_js_mode in {NO_JS_STATIC, NO_JS_READER, LIVE_JS_REALM}`:
         - For `NO_JS_STATIC` (script-free web pages) and `NO_JS_READER` (Safe Reader Mode): the host validates `M.frame_id === current_frame_id` and `nav_gen`, verifies `M.action_desc` through `sec_url` and gesture policy, and executes passive link navigation / form controls directly WITHOUT activating `alien_browser_js.wasm`.
         - For `LIVE_JS_REALM`: default actions are strictly gated on `browser_js_realm_event_v15` (see §10.3.1); a click against a retired scripted frame whose realm was torn down is ALWAYS rejected fail-closed (never falling through to the no-JS branch!).
3. **Generated Pseudo-Elements (`::before`, `::after`):**
   - Strictly **depth `<= 1`**, **text-only** (`content: "..."` literal `<= 256` B; strips bidi override and invisible format code points `U+202A..202E`, `U+2066..2069`, `U+200B..200F`; `url(...)`, `attr(...)`, `counter(...)` fail closed to ignored).
   - **Allowed Property Allowlist:** Generated pseudo-boxes accept ONLY inline visual properties (`color`, `background-color`, `font-weight`, `font-size`, `padding`, `margin`, `border-radius`, `letter-spacing`, `opacity`). URL-bearing properties (`background-image`), `position: fixed|absolute`, negative margins extending outside parent, and interactive controls are forbidden.
   - **Structural Isolation:** Generated boxes are excluded from DOM queries, sibling indexing (`:nth-child`), recursive `::before`/`::after` generation, and interactive `HitRegion` emission (a pseudo-box inside `<a>` does not extend the hit box outside the parent or cover trusted chrome). Aggregate cap: **`<= 256` generated pseudo-boxes per document**.
4. **Selectors V15 & Aggregate Probe Budget:**
   - Supports `[attr]`, `[attr="val"]` (exact match, attr name `<= 64 B`, value `<= 128 B`), `:first-child`, `:last-child`, `:nth-child(An+B|odd|even)`, and `:not(simple)` (single simple selector only; nested `:not(...)` or combinators inside `:not(...)` rejected fail-closed).
   - **Sibling Metadata Lifetime & Unified Aggregate Probe Budget:**
     - During static CSS cascade layout, `(sibling_idx, sibling_cnt)` are computed once in the forward child pass (`O(1)` per child). During JS `querySelectorAll` over a mutable DOM (after `appendChild`/`insertBefore`/`removeChild`), sibling positions are computed live from the parent's authoritative child list (zero stale cache) with every visited sibling charged to the query probe budget.
     - `:nth-child(An+B)` enforces **`idx >= 1`** and `A, B in [-1024, 1024]`: `A == 0 -> idx == B`; `A > 0 -> idx >= B && (idx - B) % A == 0`; `A < 0 -> idx <= B && (B - idx) % (-A) == 0`.
     - Both CSS cascade matching and JS `querySelectorAll` charge every comma-separated selector alternative, attribute comparison, live sibling scan, and ancestor walk step (`depth <= 32`, `<= 8` compound segments) against a single aggregate budget (**`<= 65,536` probes/page** in CSS cascade; **`<= 4,096` probes/query** + JS VM fuel in `querySelectorAll`). On exhaustion, CSS commits declarations matched prior to exhaustion and falls back cleanly to inherited/UA style for remaining nodes; `querySelectorAll` returns `ERR_LIMIT` cleanly.
5. **Layout & Typography Polish:**
   - `aspect-ratio: W / H` (`W, H` finite positive, ratio clamped to `[0.0625, 16.0]`, resolved dimension clamped to `MAX-LAYOUT-DIM`).
   - `object-fit: fill | contain | cover` computing exact clipped source/destination rects (`vs/sec-img-dim-clamp` preserved).
   - `letter-spacing` clamped to `[-4, 32]` CSS px; `text-decoration: underline | line-through` painted as viewport-clipped 1 px lines.

### 10.3 Sandboxed JS-DOM V15 (`lib/browser/js_dom_v15.aln` & `lib/browser/js_regex.aln`)

All JS-DOM V15 additions live inside `alien_browser_js.wasm` and Full `alien_browser.wasm` (excluded from cold `alien_browser_web.wasm`, `0` Wasm imports across all profiles):

1. **Two-Phase Mediated Capability-Gated `fetch(url, init)` & Honest Transport Trust Model:**
   - **Zero-Import Confinement Boundary:** `0` Wasm imports guarantees the JS VM cannot open sockets directly; the host shell (`browser_demo.mjs`) and native ACR broker (`net.aln`) are explicit trusted components that MUST dispatch ONLY typed, validated `JsFetchReq` effects emitted by the VM.
   - **Pre-Send Authorization vs. Response Disclosure (Cleanly Separated):**
     - **Base URL, Method & Body Admission:** Resolves relative URLs against the document base URL (post `<base>` audit). Method allowlist: `GET`, `HEAD`, `POST` (all others throw `TypeError`). Unknown `init` keys are rejected fail-closed (`TypeError`) except `{ method, headers, body, mode, credentials }`. **Uniform `GET`/`HEAD` Body Rule:** Non-null/non-empty `body` on `GET` or `HEAD` is rejected fail-closed (`TypeError`) in shared admission BEFORE quota consumption or effect emission on ALL three transports (and any redirect changing `POST` to `GET` strips the body before hop re-validation).
     - **URL, Blanket Opaque-Origin Denial & CSP `connect-src`:** Parses via `u/sec-url-parse` (`url-default-policy`: blocks non-`http(s):` schemes, private/loopback/link-local/metadata/IPv6-mapped IP literals, userinfo smuggling, NUL/CRLF, `> 2048 B`). **Blanket Opaque-Origin Rule (Uniform Across All Transports & `#58`):** Whenever `realm-origin` is opaque (`"null"`), ALL `fetch()` calls (both `"same-origin"` AND `"cors"`, including public fixtures) are denied fail-closed (`TypeError`) before dispatch (`non-opaque == 1` everywhere). Enforces active CSP3 `connect-src` BEFORE dispatch.
     - **Uniform `mode` Contract & Per-Transport Method Matrix (No Unpreflighted Cross-Origin Writes):**
       - **Supported `init.mode` (uniform across all transports):** Default `"same-origin"` when omitted; accepted values are strictly `"same-origin"` and `"cors"`. ALL other modes (including `"no-cors"`, `"navigate"`, `"websocket"`, or unknown values) are rejected fail-closed (`TypeError`) BEFORE emitting any pending effect. Under `"same-origin"`, cross-origin requests are ALWAYS rejected before dispatch on every transport (even against allowlisted fixtures). Every transport-specific rule below is strictly an additional restriction on top of this base contract.
       - **Native ACR (`net.aln` + `cors.aln`):** Admits same-origin `GET`/`HEAD`/`POST` (subject to CSP `connect-src`); `"cors"` cross-origin `GET`/`HEAD` ONLY to origins in `FetchPolicy.allowed_cross_origins`; `"cors"` cross-origin `POST` DENIED by default unless `FetchPolicy.allow_cross_origin_post == true` AND an `OPTIONS` preflight passes a **V15 affirmative `POST` grant check** (requiring `Access-Control-Allow-Origin` matching guest `realm-origin` AND `Access-Control-Allow-Methods` explicitly listing `POST`, NOT merely `cors-check-preflight-response`'s safelisted-method pass-through) bound to that guest origin and destination BEFORE transmitting the `POST` body.
       - **Browser Web Shell (`browser_demo.mjs`):** Admits `"same-origin"` `GET`/`HEAD`/`POST` ONLY when `realm_origin == shell_origin` (demo self-origin) or served via an explicit fixture/proxy with CSP `connect-src` permission; `"cors"` cross-origin `GET`/`HEAD` ONLY to explicit public CORS fixtures (`ACAO: *`); cross-origin `POST` ALWAYS denied fail-closed before dispatch.
       - **Deterministic Capability-Injected Ledger:** Admits `"same-origin"` `GET`/`HEAD`/`POST` and `"cors"` policy-allowlisted cross-origin `GET`/`HEAD`; cross-origin `POST` denied unless explicitly preflighted with affirmative `ACAM: POST`.
     - **Strict Request Header Allowlist & Response Header Disclosure (Zero Denylist Gaps):** Canonicalizes header names to ASCII lowercase, enforces RFC 9110 token grammar, rejects CR/LF/NUL/obs-fold and duplicate header names. Permits ONLY strictly WHATWG CORS-safelisted request headers: `accept`, `accept-language`, `content-language` (cross-origin values restricted to `<= 128 B` and CORS-safelisted value byte set), and `content-type` (value strictly `text/plain`, `application/x-www-form-urlencoded`, or `multipart/form-data` for cross-origin; `application/json` additionally allowed on same-origin only). ALL other headers (`if-none-match`, `if-modified-since`, `cookie`, `authorization`, `host`, `origin`, `referer`, `content-length`, `transfer-encoding`, `connection`, `keep-alive`, `upgrade`, `te`, `trailer`, `x-http-method-override`, `forwarded`, `x-forwarded-for`, `sec-*`, `proxy-*`) are rejected fail-closed with `TypeError`. **Uniform Response Header Disclosure (All 3 Transports):** Guest-readable `Response` exposes ONLY `{ ok, status, statusText, url, contentType, text(), json() }` (`contentType` populated from `Content-Type` or `""`); arbitrary raw response headers are NOT exposed to guest JS in V15 on any transport (eliminating disclosure divergence between Native ACR, Web Shell, and Deterministic Ledger).
     - **Credentials, Private VM Quotas & Transport-Scoped Concurrency Reservation:** `credentials` MUST be `"omit"` (`"include"` / `"same-origin"` throws `TypeError`). Quota counters (`turn-fetches`, `tab-fetches`, `realm-gen`, `nav-token`, `turn-id`) live in private `JsRealm` struct fields (unreachable from script globals/maps): **`<= 4` fetches/turn**, **`<= 32` cumulative fetches per tab navigation** (navigation-scoped across same-token reinits), **`<= 4` concurrent in-flight** (enforced at the **trusted transport broker** per `nav_token` across realm reinits: active transport reservations are NOT released until each request either completes OR receives confirmed transport cancellation/abort!), **`<= 8` headers (`<= 256 B` each)**, **`<= 64 KiB` request body**, **`<= 256 KiB` decoded response body**.
     - **Oversize Response Rule (No Silent Truncation):** Responses whose decoded body exceeds `256 KiB` (`262,144 B`) MUST be **rejected** with `TypeError` (never truncated and delivered as partial JSON/text).
   - **Three Fulfillment Paths (Explicit Confinement & Guest-Origin Disclosure Per Path):**
     - **(a) Native ACR (`lib/browser/net.aln` + `cors.aln`):** Enforces post-DNS IP pinning (`sec-ip-public-ok` against DNS rebinding), hop-by-hop redirect re-validation (`<= 5` hops, no HTTPS->HTTP downgrade) that **re-runs the FULL V15 pre-send authorization (`sec_url` + DNS IP pin + CSP `connect-src` + `FetchPolicy` + `mode` + affirmative `POST` grant) against each hop's effective `(hop_method, hop_url)` BEFORE transmitting** -- rejecting any cross-origin redirect on a method-preserving `POST` fail-closed before sending the body -- plus `cors/cors-check-response` against the **guest `realm-origin`**, `credentials: "omit"` (no cookies/HTTP auth/client certs), and `<= 256 KiB` reject-on-overflow.
     - **(b) Browser Web Shell (`browser_demo.mjs`):** Executes validated `JsFetchReq` per the uniform `mode` and web-shell method matrix above with **`redirect: "error"` unconditionally** and **`credentials: "omit"`** (omits cookies and HTTP auth; TLS client-cert policy is owned by the host browser), aborting with `TypeError` if streamed bytes exceed `256 KiB`. **Trusted Proxy Upstream Invariant:** Any explicit proxy used by the web shell is a trusted V15 enforcement component that MUST enforce the exact Native ACR upstream invariants BEFORE transmitting upstream (`sec_url` + post-DNS IP pinning, guest-origin pre-send method/`mode`/affirmative-`POST` authorization, `credentials: "omit"` upstream, and `redirect: "error"` or full per-hop reauthorization upstream); unverified proxies are rejected fail-closed. **Independent Guest-Origin Disclosure Rule:** Because host browser CORS checks against the shell origin rather than the guest `realm-origin`, the web shell exposes a fetched response body to a guest realm ONLY when EITHER (1) the destination URL is served via an authenticated trusted V15 proxy/fixture carrying guest-readable CORS metadata validated by `cors/cors-check-response` against `realm-origin`, OR (2) `realm-origin` equals the shell origin (demo self-origin) and the request is same-origin, OR (3) `mode === "cors"` to an explicitly configured public `Access-Control-Allow-Origin: *` CORS fixture verified by the shell; whenever guest-origin disclosure cannot be established (including any opaque or shell-only CORS response), the shell delivers a `TypeError` rejection (never exposing the body). Explicitly notes that DNS-rebinding IP visibility for direct browser fetches is outside host browser JS.
     - **(c) Deterministic Capability-Injected Ledger (Tests / 10M Fuzz / Offline Corpus):** Runs the exact same pre-send + `cors/cors-check-response` validation path against pre-seeded fixture responses keyed by the exact **5-tuple ledger key `(realm_incarnation, nav_token, realm_gen, turn_id, req_id)` plus verified `req_sig`** (never re-stamping an older fixture response onto a new incarnation!).
   - **Live Authoritative Realm Handle, VM-Minted Incarnation & Monotonic IDs, Structured Node-ID DOM Commit & Transactional Result Sizing (`browser_wasm_js.aln`):**
     - To guarantee **100% lossless lexical capture identity**, **100% identity-preserving structural DOM commits** (including at `dom_rev == 0`), **non-reusable VM-minted IDs across turns AND reinitializations**, **`O(1)`-memory navigation-scoped fetch & fuel quotas that survive reinitialization without unbounded tombstones**, and **unambiguous return codes under undersized buffers**, `alien_browser_js.wasm` (and Full `alien_browser.wasm`) retain ONE live authoritative immutable-functional `JsRealm` inside a GC-rooted Wasm FFI slot alongside a **module-global strictly monotonic `realm_incarnation` counter** (starting at `1`, incremented on EVERY `init` and `reset`, NEVER reset to `0`) and a **constant-size `O(1)` navigation quota register `(active_nav_seq, active_nav_token, active_nav_fetches, active_nav_fuel_used)`**:
       - **O(1) Navigation Quota & Fuel Lifecycle:** `nav_seq` is a strictly monotonic host navigation ordinal paired with `nav_token`. On `init`: (1) if `nav_seq < active_nav_seq`, reject fail-closed (`-1`, retired navigation cannot be reactivated -- zero tombstone table needed!); (2) if `nav_seq == active_nav_seq && nav_token == active_nav_token` (same-navigation reinit), **preserve BOTH `active_nav_fetches` (`<= 32`) AND `active_nav_fuel_used` (`<= MAX-TAB-FUEL`)** (rejecting mismatch if `nav_token != active_nav_token`, so same-nav reinit can reset neither fetches nor cumulative tab fuel!); (3) if `nav_seq > active_nav_seq` (new navigation), irrevocably retire the prior navigation, advance `(active_nav_seq, active_nav_token) = (nav_seq, nav_token)`, and reset `active_nav_fetches = 0`, `active_nav_fuel_used = 0` (while the trusted transport broker keeps any still-open prior transport reservations until confirmed completion or abort!).
       - **Unambiguous Return-Code & Lossless 64-Bit Identity Encoding (Stateful Live-Realm JS Exports):** Scoped specifically to the stateful live-realm JS exports (`init`/`exec`/`event`/`settle`/`timer`; pure stateless Media/Tools exports retain the existing stateless `-1 - needed_len` resize-and-retry contract): `>= 0` = exact bytes written to `out_buf`; **`-1`** = invalid argument, `last_out_pending` rejection, or fatal call error (never a resize signal); **`<= -2`** (`-2 - needed_len`, so `needed_len = -2 - rc`) = committed result (`<= 2 MiB`) exceeded `out_cap` and is retained in `last_out` for idempotent retrieval via `browser_js_realm_read_last_out_v15` (zero collision between `-1` error and resize!). All 64-bit identity fields that can exceed JS `Number.MAX_SAFE_INTEGER` (`2^53 - 1`) -- specifically `nav_token` -- are encoded as **canonical unsigned base-10 ASCII strings** (e.g. `"9007199254740993"`) in ALL JSON payloads and parsed losslessly to `u64` at the Wasm boundary.
       - `browser_js_realm_init_v15(html_ptr, html_len, doc_url_ptr, doc_url_len, nav_seq, nav_token_ptr, nav_token_len, realm_gen, policy_json_ptr, policy_json_len, out_buf, out_cap) -> i64`: validates `nav_seq >= active_nav_seq` per the `O(1)` lifecycle rule above, increments module-global `realm_incarnation++` (preventing delayed settlement replay even on same-`(nav_token, realm_gen)` reinit), initializes the candidate live realm from authenticated final `doc_url` (deriving `realm_origin` AND path base URL), assigns every DOM node a stable monotonic non-attribute **`node_id`** (`1..N`), sets VM-internal **`next_turn_id = 1`** (`1..1,073,741,823`, NEVER capped at 32) and **`next_req_id = 1`** (bounded by `active_nav_fetches <= 32`, NEVER caller-supplied and NEVER reused), sets `dom_rev = 0`, builds the revision-0 snapshot `{ ok: true, realm_incarnation, nav_seq, nav_token, realm_gen, dom_rev: 0, dom_changed: true, dom_tree, tab_fetches }`, and checks `len(init_json) <= 2,097,152` BEFORE publishing the new realm. **Oversized `init` Fail-Closed Contract:** If `len(init_json) > 2 MiB`, `init` atomically destroys any previous live realm, clears `last_out`, cancels old pending callbacks (leaving `realm_incarnation` incremented so stale completions are rejected), leaves no active realm installed (never retaining the previous page's realm!), and returns compact `{"ok":false,"error":"ERR_RESULT_TOO_LARGE"}`. Otherwise it publishes the new realm and returns the revision-0 snapshot (using the same `out_buf` / `-2 - needed_len` / `last_out` contract) so the renderer binds `(realm_incarnation, dom_rev: 0, node_id)` BEFORE admitting any input!
       - `browser_js_realm_exec_v15(src_ptr, src_len, out_buf, out_cap) -> i64`: enforces the inductive settlement-headroom invariant **`in_flight_fetches <= rem_ids - 1`** (where `MAX_TURN_ID = 1,073,741,823` and `rem_ids = MAX_TURN_ID - next_turn_id + 1`, failing closed if exhausted) BEFORE minting `turn_id = next_turn_id++`, functionally evaluates script bytes against the current live realm, and on every `fetch()` admission checks post-transition headroom **`in_flight_fetches + 1 <= rem_ids`** (failing closed with `TypeError` if remaining turn IDs cannot cover the new in-flight fetch) alongside `req_id = next_req_id++` (max 4/turn, incrementing `active_nav_fetches <= 32`) with canonical length-delimited `req_sig = sha256(len(method)+":"+method+"|"+len(url)+":"+url+"|"+len(hdrs)+":"+hdrs+"|"+len(body)+":"+body+"|"+mode)`, recording pending `.then`/`.catch` closures directly inside `next_realm` under the **5-tuple ledger key `(realm_incarnation, nav_token, realm_gen, turn_id, req_id)` plus `req_sig`**, bumping `dom_rev` on any DOM or listener mutation, and emitting `{ ok, realm_incarnation, nav_token, realm_gen, turn_id, dom_rev, dom_changed, dom_tree (omitted when dom_changed==false), default_prevented: false, pending_fetches_v15, tab_fetches }`.
       - `browser_js_realm_event_v15(expected_incarnation, expected_dom_rev, node_id, ev_type_ptr, ev_type_len, edit_val_ptr, edit_val_len, out_buf, out_cap) -> i64`: verifies **BOTH `expected_incarnation == current_incarnation` AND `expected_dom_rev == current_dom_rev`** (invalidating old frames on reinit and rejecting stale clicks with `{"ok":false,"stale":true,"default_prevented":true}` WITHOUT minting a `turn_id`), enforces `in_flight_fetches <= rem_ids - 1` BEFORE minting `turn_id = next_turn_id++`, applies the optional bounded user form-edit payload (`edit_val_len <= 4096` B, e.g., typed value or checked state for `input`/`change` events) directly onto live `node_id` (making the live realm the single authoritative owner of control state across split and Full!), dispatches the typed DOM event directly on live `node_id` with bubbling (`e.target`, `e.currentTarget`, `e.preventDefault()`, `e.stopPropagation()`), enforces `in_flight_fetches + 1 <= rem_ids` on any fetch admitted inside listeners, and emits the JSON payload with `default_prevented`. **Fail-Closed Gesture-Bound Default-Action Authorization (`LIVE_JS_REALM` frames):** For checkbox/radio clicks on a `LIVE_JS_REALM` frame, an uncancelled click (`default_prevented === false`) commits the checked/radio-group toggle **atomically inside the live realm itself** (bumping `dom_rev` and emitting the updated `dom_tree` so rendered checked state and subsequent listeners/form submits always agree identically in both split and Full!). For host-executed navigation/form-submit default actions, the host executes **ONLY when `browser_js_realm_event_v15` returns `ok === true && stale !== true && default_prevented === false`** (any `-1`, error envelope, `ERR_RESULT_TOO_LARGE` rollback, or stale click NEVER authorizes a default action!), AND BEFORE executing the action the host recomputes `PresentedAction` from the post-dispatch DOM and authorizes ONLY when `action_desc.action_owner_node_id` is still connected AND EVERY field of the recomputed `PresentedAction` (`action_owner_node_id`, `form_node_id`, `action_kind`, `dest_url`, `form_method`, `target_attr`) **matches the presented frame's `M.action_desc` verbatim** (denying if a listener mutated `href`, changed `GET -> POST`, or reparented the submit control to another `<form>`!), plus re-validates through `sec_url` and gesture policy!
       - `browser_js_settle_fetch_v15_json(settle_json_ptr, settle_json_len, out_buf, out_cap) -> i64`: **validates the 5-tuple ledger key `(realm_incarnation, nav_token, realm_gen, orig_turn_id, req_id)` plus `req_sig` against the live realm's pending ledger FIRST (BEFORE minting a `turn_id`, so rejected/stale/duplicate settlements consume ZERO `turn_id`s and return `{"ok":false,"stale":true,"settled_consumed":false}`!)**, then **unconditionally consumes that pending entry one-shot** (`in_flight_fetches` decreases by 1 as `rem_ids` decreases by 1 upon minting `turn_id = next_turn_id++`, preserving `in_flight_fetches <= rem_ids` across ALL callback outcomes: success, JS exception, `ERR_RESULT_TOO_LARGE` rollback, AND `StepFatal` fuel exhaustion!), executes ONLY the bound `.then`/`.catch` closures against the live realm (observing all intervening lexical & structural DOM mutations; any chained `fetch()` inside `.then`/`.catch` checks post-transition **`in_flight_fetches + 1 <= rem_ids`** BEFORE minting `req_id = next_req_id++`!), and emits a JSON payload that **ALWAYS includes explicit `"settled_consumed": true`** on EVERY consumed outcome (success, JS throw, `StepFatal`, AND `ERR_RESULT_TOO_LARGE`, including after `last_out` drainage!).
       - **Lossless Host Completion Queue & Serialized `last_out` Drain (`browser_js_realm_read_last_out_v15`, `browser_js_realm_timer_v15`):** Because `JsRealm` is persistent immutable functional data, every `exec`/`event`/`settle`/`timer` validates `len(out_json) <= 2,097,152` (`2 MiB`; DOM mutations also cap serialized DOM tree at `<= 1.5 MiB`) **BEFORE** committing `next_realm`. **Nonrefundable Navigation-Scoped Fuel Accounting:** `active_nav_fuel_used` advances by every attempted turn's consumed fuel even when `ERR_RESULT_TOO_LARGE` or `StepFatal` rolls back guest DOM/JS mutations, and persists across same-navigation reinits. On `exec`/`event`, exceeding `2 MiB` rolls back guest mutations/staged fetches while advancing `active_nav_fuel_used`, returning compact `{"ok":false,"error":"ERR_RESULT_TOO_LARGE"}`. On `settle`, exceeding `2 MiB` (or `StepFatal`) rolls back ONLY the failed callback's guest mutations/staged fetches while **atomically consuming the completed ledger entry, releasing its in-flight slot, and advancing `active_nav_fuel_used`** (`{"ok":false,"error":"ERR_RESULT_TOO_LARGE","settled_consumed":true}`). On `timer`, exceeding `2 MiB` **OR `StepFatal` turn-fuel exhaustion** rolls back ONLY the failed timer's guest mutations/staged fetches while **atomically dequeuing (consuming) that started due timer and advancing `active_nav_fuel_used`** (`{"ok":false,"error":"ERR_RESULT_TOO_LARGE|ERR_FUEL","timer_consumed":true}` so a fuel-exhausting or oversized due timer can never loop or delay subsequent timers!). Valid `<= 2 MiB` results exceeding `out_cap` commit atomically, save `out_json` in `last_out` with `last_out_pending = true`, and return `-2 - len(out_json)`; **while `last_out_pending == true`, ANY subsequent `exec`/`event`/`settle`/`timer` call fails closed (`-1`) without consuming any ledger entry until the host synchronously drains `last_out` via `browser_js_realm_read_last_out_v15(out_buf, out_cap)`** (or resets via `init`/`reset`). **Lossless Completion Retention & Malformed-Payload Recovery:** The trusted host maintains a FIFO completion queue retaining every transport completion under its 5-tuple ledger key plus `req_sig` and serializes all `settle` calls strictly behind `last_out` drainage, popping the FIFO head iff the parsed settlement envelope (including after `last_out` drainage) reports `settled_consumed === true` OR `stale === true` (retaining ONLY when `rc === -1 && last_out_pending === true`; if `rc === -1 && last_out_pending === false`, e.g., malformed/non-UTF-8 server payload rejected at JSON parse, the host replaces the completion body with a sanitized synthetic `{ error: "TypeError: invalid response encoding" }` rejection envelope and retries once; if that retry ALSO returns `-1`, the host fails closed by retiring the live realm via `browser_js_realm_reset_v15()` and flushing the FIFO queue so the queue can NEVER stall or silently drop a live ledger entry!), or flushing the queue on realm retirement.
       - `browser_js_realm_timer_v15(now_ms, out_buf, out_cap) -> i64`: checks due timers (`setTimeout` queued inside the live realm, capped at `<= 32` pending timers). **Idle-Tick Zero-Mint & Inductive Settlement Headroom:** If no timer is due at `now_ms`, returns compact `{"ok":true,"fired":0,"dom_changed":false}` **WITHOUT minting a `turn_id`** (so idle timer polling can NEVER exhaust `next_turn_id`!). When a timer IS due, verifies **`in_flight_fetches <= rem_ids - 1`** BEFORE minting `turn_id = next_turn_id++`, enforces `in_flight_fetches + 1 <= rem_ids` on any fetch admitted inside the timer callback, and executes under the exact same fuel, `dom_rev`, `<= 2 MiB` transactional commit, unconditional started-timer dequeue on `ERR_RESULT_TOO_LARGE`/`StepFatal`, and `last_out` rules; all queued timers are atomically cleared on `init`, `reset`, or Reader Mode.
       - `browser_js_realm_reset_v15() -> i64`: increments `realm_incarnation++`, destroys the live realm, clears `last_out` (`last_out_pending = false`), cancels all pending fetch entries and queued timers, and revokes page grants on navigation, Reader Mode, or teardown.
     - **Identity-Preserving Split-Renderer DOM Commit Path (`browser_render_web_dom_v15`):** `dom_tree` is a bounded **sanitized render projection** serialized from the live realm's DOM that omits executable/non-visual tags (`<script>`, `<iframe>`, `<object>`, `<embed>`) while preserving exact **stable non-attribute VM-minted `node_id`**s, `tag`, `attrs`, `text`, `has_listener`, and ordered `children` for all retained renderable nodes (so pages with admitted `<script>` publish their revision-0 interactive frame cleanly!). `browser_render_web_dom_v15` enforces the **exact same security admission limits as parsed HTML** (`<= 1.5 MiB` JSON, `<= MAX_DOM_NODES`, nesting depth `<= 32`, URL/attribute sanitization through `sec_url`, rejection of any unexpected executable tags, valid `node_id` uniqueness; failing closed on violation without committing a partial frame). On initial `init` (`dom_rev == 0`) AND whenever `dom_changed == true` with `nav_gen === captured_gen`, the trusted host commits `(realm_incarnation, dom_rev, dom_tree)` directly into `alien_browser_web.wasm`'s additive `browser_render_web_dom_v15` (and Full `alien_browser.wasm`), which binds `(realm_incarnation, dom_rev, node_id)` into every hit-candidate marker and rejects input until a matching revision frame is committed.
2. **Single-Pass Priority-Preserving Pike VM `RegExp` (`lib/browser/js_regex.aln`):**
   - **Exact Accepted Grammar & UTF-8 Code-Point Boundary Integrity:** Operates over **valid UTF-8 code points** (ASCII character classes and ASCII case-folding `A-Z <-> a-z` for `i` flag; ill-formed UTF-8 bytes in pattern or input are rejected fail-closed with `SyntaxError`/`RangeError` before matching; every step of `.`, `AnyCp`, negated classes `[^...]`, and nonterminal zero-length `/g` advancement moves strictly by complete UTF-8 code-point width `1..4` bytes so captures, `.index`, and `str.replace` NEVER split a multi-byte UTF-8 sequence or emit malformed UTF-8 into guest strings or JSON!).
     - Accepted: literals (including UTF-8 code points), `.` (any non-`\n` UTF-8 code point), `^`/`$` (string or line anchors under `m`), character classes `[a-z0-9_]` / `[^...]`, shorthands `\d`/`\D`/`\w`/`\W`/`\s`/`\S`, escaped meta-chars, `*`/`+`/`?` (greedy), `*?`/`+?`/`??` (lazy), `{m}`/`{m,}`/`{m,n}` (`0 <= m <= n <= 64`), alternation `|`, capturing `(...)` (up to `8` capture groups) and non-capturing `(?:...)`.
     - Rejected fail-closed (`SyntaxError`): backreferences (`\1..\9`), lookarounds (`(?=`, `(?!`, `(?<=`, `(?<!`), `\b`/`\B`, invalid flags (only `i`, `g`, `m` allowed), patterns `> 256` bytes, group nesting `> 8`, or any pattern whose pre-checked compiled state budget would exceed **`128` NFA instructions** (budget checked BEFORE allocating each state, defeating nested quantifier blowup like `((a{64}){64})` in `O(1)` time).
     - Input length `> 65,536` bytes throws `RangeError` fail-closed.
   - **Single-Pass Priority-Preserving Pike VM & Shared `/g` Hard Step Budget:**
     - Unanchored search wraps the compiled NFA in an implicit non-greedy prefix using a dedicated internal `AnyCp` opcode (matching EVERY complete UTF-8 code point including `\n`, completely distinct from user-visible `.` which excludes `\n`, so `/b/` matches `"a\nb"` without ever splitting multi-byte UTF-8).
     - Deduplicates active thread admission on **insertion** via `seen[state] == step_gen` (`<= 1` active thread per NFA state, `<= 2` outgoing edges per state per code point, terminating epsilon cycles like `(a*)*` in `<= 2 * S` transitions). Preserves **Thompson/Pike leftmost-first** alternation/greediness priority (`a|aa` vs `aa|a`) and up to 8 capture slots `(s0..s8, e0..e8)` in one pass per search call (`<= 2 * S * (suffix_cps + 1)` transitions per search call). Explicitly documented subset difference vs full ECMAScript §22.2.2.5: nullable repeated groups (such as `/(a?)?/`) follow deterministic Pike leftmost-first capture semantics (recording the greedy empty capture rather than ECMAScript's Annex-B backtracking empty-iteration capture reset), preserving the exact `<= 2 * S` per-code-point deduplication bound without backtracking.
     - **Shared Global `/g` Work Budget, Terminal EOF Rule & Full Fuel Accounting:** Because leftmost-first global patterns like `/a.*b|a/g` can keep a higher-priority branch alive across a suffix before accepting a shorter fallback (making repeated `/g` resumes quadratic in the worst case), `match`/`replace` under `/g` enforce a **single shared hard transition budget `MAX-REGEX-OP-STEPS = 1,048,576` across the entire operation** (comfortably covering benign `/\s+/g` over 64 KiB `~393K` transitions while stopping adversarial `/a.*b|a/g` deterministically) AND bill JS VM fuel incrementally BEFORE every transition (including initial epsilon closure on 0-byte inputs and terminal EOF epsilon closure!). Exhausting `MAX-REGEX-OP-STEPS` raises a catchable `RangeError` (documented compatibility ceiling), whereas exhausting realm VM fuel raises uncatchable `StepFatal`. **Zero-Length `/g` Progress Rule:** When a zero-length match occurs at `pos < len(input)`, advance `pos` by one complete UTF-8 code point (`1..4` bytes); when a zero-length match occurs at terminal **`pos == len(input)` (EOF)** (e.g. `/$/g` on `"é"` or `""`), emit that terminal EOF match **at most ONCE** and terminate the `/g` loop immediately. `str.replace` enforces an incremental **`<= 64 KiB`** output cap (`RangeError` if exceeded).
3. **`URL`, `URLSearchParams`, Event Bubbling, `dataset`, Combinators & Bounded Builtins:**
   - **`new URL(input, base)`:** Parses WHATWG URL syntax independently of `fetch()` security policy (so `new URL("http://127.0.0.1/")` parses cleanly; SSRF/scheme/CORS policy applies strictly at `fetch()`/`navigate()`). `url.searchParams` (`get`/`has`/`set`/`append`/`delete`/`toString`, capped `<= 64` params, `<= 4096 B`) **live-syncs** mutations back to `url.search` and `url.href`.
   - **Event Bubbling:** Precomputes the propagation path `[target, ..., root]` ONCE before invoking listeners (visited-set guarded, max depth `<= 32`, max re-entrant dispatch depth `<= 4`), so mid-dispatch DOM detachment cannot loop or corrupt the path. Exposes `e.target`, `e.currentTarget`, `e.type`, `e.defaultPrevented`, `e.preventDefault()` (suppresses default link navigation, form submit, and checkbox/radio toggle), and `e.stopPropagation()`.
   - **`el.dataset.*`:** Live bidirectional reflection to `data-<kebab>` attributes; checks forbidden keys (`__proto__`, `constructor`, `prototype`, length `> 64`, invalid chars) **after** canonicalization on both reads and writes.
   - **Combinator `querySelectorAll`:** Right-to-left matching capped at **`<= 8` compound selector segments**, ancestor walk `<= 32`, unified aggregate probe cap **`<= 4,096` probes per query** (charging JS VM fuel per probe so 0-match queries are strictly bounded), and result cap `<= 256` nodes.
   - **Bounded `Array` & `String` Builtins:** `flat` (depth `<= 4`), `findIndex`, `some`, `every`, `includes`, `slice`, `splice`, `padStart`/`padEnd`/`repeat` (output `<= 64 KiB`, throws `RangeError` if exceeded), `startsWith`, `endsWith`, `trim`, all metering fuel and heap allocations.

### 10.4 Ecosystem Consolidation (`db_mobile` ADMC, `audio_rt` `<audio>`, Live Inspector)

1. **AlienDB Mobile Wave 2A (`lib/db_mobile/`) Sync Step Bridge (`lib/browser/storage_sync.aln`):**
   - Preserves the existing V14 2-table schema (`browser-sync-new`: `bookmarks` TID 1, `history` TID 2, `schema_fp_v1`) unchanged for V14 callers, and adds an explicitly versioned 3-table V15 schema (`browser-sync-new-v2`: `bookmarks` TID 1, `history` TID 2, `reading_list` TID 3 with `id i64`, `url <= 1024 B`, `title <= 256 B`, `excerpt <= 512 B`, `saved_ms i64` -> max encoded row `<= 1,920 B`, so worst-case `64 * 1,920 B = 122,880 B << 262,144 B` `BROWSER-SYNC-ADMC-MAX-BYTES`, distinct `schema_fp_v2`).
   - Adds single-step ADMC dispatcher (`browser-sync-step-admc-one`) and JSON snapshot export (`browser-sync-export-snapshot-json`).
   - **Schema-Compatibility, Join-Capacity, Atomic Rollback & Peer-Group Authorization Contract:**
     - Convergence holds explicitly for **compatible (`schema_fp` equal: `v1 <-> v1` or `v2 <-> v2`), group-authorized replicas** under ADMC progress assumptions whenever the joined union fits within `BROWSER-SYNC-MAX-ROWS` (`|A U B| <= 4,096` including tombstones). Pairing a 2-table `v1` replica with a 3-table `v2` replica fails closed immediately with `RespSchemaMismatch` (no implicit lossy coercion).
     - **Both** responder push-apply AND requester pull-apply enforce `4,096` rows atomically: if applying a batch would exceed `4,096` rows, the replica rejects the entire batch cleanly with zero partial mutation and enters terminal `SyncCapacityExceeded` state without advancing the rejected frontier or retrying indefinitely.
     - Valid states exceeding one `256 KiB` ADMC frame transfer deterministically across multiple bounded round-trips via `db_mobile.sync`'s idempotent HLC LWW join and deferred frontier cursor.
     - **Peer-Group Binding:** `browser-sync-step-admc-one` requires an explicit transport-attested `(peer_id, peer_group_authorized)` argument from the authenticated transport layer (TLS / Noise); an authenticated peer not authorized for the replica's bound `group_id` is rejected fail-closed with `RespNotMember` even when `schema_fp` matches.
2. **AlienAudio (`lib/audio_rt/`) Bounded PCM Contract (`lib/browser/web_audio_rt.aln`):**
   - **Separate Encoded-Input vs. Decoded-Output Media ABI Limits:**
     - **Encoded container input cap:** `raw_len <= 16,777,216 B` (`16 MiB`), enforced at `browser_media_decode_audio_pcm` BEFORE decoding (an in-range frame count wrapped in a `> 16 MiB` container with ancillary chunks is rejected fail-closed at the ABI boundary).
     - **Decoded packed `i16` PCM output cap:** WAV/FLAC header parsing MUST validate `sample-rate in [8000, 96000]` Hz, `channels in {1, 2}`, and `frames in [1, 3840000]` (`<= 40 s` at `96 kHz` / `<= 80 s` at `48 kHz`, `<= 15,360,000 B` = `15.36 MB` / `14.65 MiB` packed `i16` PCM, `<= 30.72 MB` / `29.30 MiB` when expanded to `f32` in Web Audio) **BEFORE** allocating output buffers. Streaming decode ALSO enforces a running cumulative frame cap (rejecting underdeclared streams whose actual decoded frames exceed declared `frames` or `3,840,000`) and packs into `i16` chunks (`<= 65,536` frames/chunk = `<= 1.0 MiB` intermediate scratch, never materializing `76.8 MB` of `i64` lanes).
   - **Exact Buffer & Ring-Wrap Contract:** Validates exact packed byte length `buf-bytes == frames * channels * 2` (`i16` interleaved, 2-byte aligned), `block-pow2 in {128, 256, 512, 1024, 2048}`, `ring-cap in {128..65536}` an exact power of two with `ring-cap >= block-pow2`, and `write-pos` aligned to `block-pow2` (so `(write-pos & (ring-cap - 1)) + block-pow2 <= ring-cap`, guaranteeing zero circular-wrap straddling per `docs/ALIEN-AUDIO-DSP-DESIGN.md §6.2`, or explicit two-part split transfer when unaligned). Applies deterministic finite peak clamping (zero NaN/Inf/denormals).
   - **Mediated `<audio>` Loading:** `<audio src>` URLs pass through `sec_url` + CSP `media-src` + `browser_subresource_audio_ok` before fetch; Web Audio `AudioContext` loads `alien_browser_media.wasm` strictly on user click (`0 B` cold cost).
3. **Live Capability & AlienFS Inspector Drawer (`?v=15.0`):**
   - Renders live `browser-os-boot-v2` kernel telemetry (`20` domains, `60 <= 64` objects, `218 <= 256` caps, `12` pool slots), active CSP3 directives, `AOSOPFS1` A/B persistence slot state + Castagnoli CRC-32C checksums, and a host-only (never guest-readable) `fetch()`/CORS audit log with URL query strings & auth tokens redacted.

### 10.5 Perf Wave 9 Optimization Strategy & Benchmark Methodology

1. **Target Hotspots (from V14 `bench/browser/results.json`):**
   - **Parsers (`legacy_html.aln`, `css_parse.aln`, `aml_parse.aln`):** Replace repeated substring slicing with index-cursor byte scanning (`byte-at`, slice only materialized attribute/text spans). Target: Legacy parse+audit `449 -> < 250 us`, AML parse+audit `414 -> < 220 us`, Cold Legacy E2E `577 -> < 380 us`.
   - **Tiled Rasterizer (`paint_band.aln`):** Pre-bucket display commands into 256px tile strips in one linear pass: complexity `O(cmds + tiles + command-tile incidences)` (handling full-span background/clip commands cleanly without redundant per-tile scans of disjoint boxes). Target: fresh 720p tiles `223 -> < 120 us`, single dirty tile `9 -> < 6 us`.
   - **Exact Straight-Alpha Blend for V15 (`web_v15.aln`, `web_paint_v11.aln`) vs. V14 Parity Path (`paint_fx.aln`):**
     - New V15 gradient, opacity, and box-shadow compositing uses exact straight-alpha over opaque destination division-by-255:
       `t = src * a + dst * (255 - a) + 128; out = (t + (t >> 8)) >> 8`
       proven bit-exact with `(src * a + dst * (255 - a) + 127) / 255` for all `src, dst, a in [0, 255]` (`a = 0 -> dst` and `a = 255 -> src` exact identities).
     - Existing V14 `paint_fx.aln` scanline blend stays untouched on the V14 corpus parity path so V14-vs-V15 performance benchmarks compare bit-identical RGBA outputs with zero pixel drift.
2. **Reproducible Benchmark & Acceptance Protocol:**
   - **Correctness Equivalence Gate First:** Before recording speedups, verify exact AST/RGBA pixel-hash parity and hit-test parity between V14 and V15 on the pinned V14 corpus.
   - **Statistical Protocol & Exact Pass/Fail Predicate:** Same fixed compiler binary for V14 vs V15, 1 warmup + 5 interleaved pinned-core rounds (`taskset -c <quiet-core>`) on quiet AMD EPYC Genoa producing paired samples `(t_v14[i], t_v15[i])` (`i = 1..5`), reporting **median + IQR `[Q1, Q3]`**. A performance target `T` counts as **met** iff strictly BOTH: (1) `median(t_v15) < T` (ties count as not met), AND (2) paired improvement `Q1(t_v14[i] - t_v15[i]) > 0` (at least 75% of interleaved pairs strictly faster than V14 baseline, ties do not pass). Report V14-baseline corpus and V15-extended corpus separately, and report first-use lazy Wasm load cost separately from cold boot.
   - **Device Labeling:** Label Apple Silicon iPhone Simulator and Android 15 Emulator telemetry explicitly as Simulator / Emulator runs (never hardware device claims).

### 10.6 Formal Verification Plan (611 Public / 632 Total Lean 4 `0 sorry` Proofs & Gate 20)

1. **Explicit Proof-to-Runtime Refinement Scope:**
   - **Layer A (Extracted Scalar Guards, `lib/browser/verify_sec.aln`, `57 -> 65` extracted contracts):** Verified by `--verify-native` and Lean 4 `--verify` (`0 sorry`) and called directly on the live Alien execution path.
   - **Layer B (Structural Lean 4.36.0 Theorems, `lib/browser/verify_sec_theorems.lean`, `486 -> 546` public / `567` total):** Prove arithmetic, state-machine, and complexity invariants of the scalar models (`Init`-only, `{propext, Classical.choice, Quot.sound}`).
   - **Layer C (Runtime Conformance & Host Boundary, Gates 1–20 + 10M Fuzz):** Tests exact Wasm32/native runtime behavior, refusal/failure paths, zero-import binaries, non-receipt of denied cross-origin `POST`s, and trusted host-shell dispatch contracts (explicitly noting that browser-host DNS/TLS behavior sits outside the Lean model).
   - **Combined Lean 4 Total (`[LEAN-INVENTORY]` reconciled):** **`65` extracted + `546` public = `611` public / `632` total `0 sorry` theorems** (`+68` public over V14's `543 / 564`).
2. **New Extracted Contracts (`lib/browser/verify_sec.aln`, `#58..#65`, zero symbol collisions):**
   - `#58 sec-js-fetch-v15-ok`: enforces method in `{GET=1, HEAD=2, POST=3}`, `url-len in [1, 2048]`, `req-headers <= 8`, `req-body <= 65536`, `resp-body <= 262144`, `turn-fetches in [1, 4]` (post-increment, composing with V13 `sec-js-async-fetch-ok`), `tab-fetches in [1, 32]`, `csp-ok == 1`, `non-opaque == 1`, `send-policy-ok == 1` (same-origin OR allowlisted cross-origin GET/HEAD OR explicitly preflighted POST), and `cred-omit == 1`.
   - `#59 sec-regex-compile-ok`: enforces `pat-len in [0, 256]`, `nfa-states in [1, 128]`, `nest-depth <= 8`, `quant-max <= 64`, `backref == 0`, `lookaround == 0`.
   - `#60 sec-regex-step-ok`: enforces `nfa-states in [1, 128]`, `input-len in [0, 65536]`, `steps <= 2 * nfa-states * (input-len + 1)`, and `global-steps <= 1048576`.
   - `#61 sec-css-gradient-ok`: enforces `kind in {1, 2}`, `stops in [2, 8]`, `monotone-stops == 1`, `non-deg-rejected == 1`.
   - `#62 sec-css-shadow-ok`: enforces `shadow-count in [0, 4]`, `blur in [0, 16]`, `spread in [-64, 64]`, `off-abs <= 128`, `box-count <= 64`.
   - `#63 sec-pseudo-content-ok`: enforces `pseudo-depth <= 1`, `text-len in [0, 256]`, `has-url == 0`, `interactive == 0`, `pseudo-count <= 256`.
   - `#64 sec-audio-rt-pcm-ok` (distinct from existing `sec-audio-pcm-ok`): enforces `sample-rate in [8000, 96000]`, `channels in [1, 2]`, `frames in [1, 3840000]`, exact membership `block-pow2 in {128, 256, 512, 1024, 2048}`, `ring-cap` exact power-of-two `in {128..65536}` with `ring-cap >= block-pow2`, `buf-bytes == frames * channels * 2`, and `finite == 1`.
   - `#65 sec-event-bubble-ok`: enforces `bubble-depth in [0, 32]`, `reentry-depth <= 4`, `visited-ok == 1`, `stopped in {0, 1}`.
3. **New Lean 4.36.0 Structural Theorems (`lib/browser/verify_sec_theorems.lean`, `#487..#546` = `+60` public):**
   - **Pike VM Linearity & Bounded `/g` Step Budget (`#487..#501`):** Deduplicated frontier admission (`<= S` states, `<= 2 * S` transitions per code point), epsilon-cycle termination via `seen[s] == gen`, single-pass per-search bound `<= 2 * S * (suffix_cps + 1)`, shared `/g` hard budget termination (`<= 1,048,576` transitions even on `/a.*b|a/g`), `/g` nonterminal UTF-8 code-point advance + terminal-EOF single-emit termination, and capture slot index bounds.
   - **Sandboxed `fetch()` Scalar Confinement & VM-Minted 5-Tuple Invocation Ledger (`#502..#516`):** Strict CORS-safelisted header allowlist soundness, `cred-omit == 1`, blanket opaque-origin rejection (`non-opaque == 1` across both `same-origin` and `cors`), cross-origin `POST` default-deny + affirmative `ACAM: POST` preflight grant, CSP `connect-src`, VM-minted strictly monotonic **`(realm_incarnation, nav_token, realm_gen, turn_id, req_id, req_sig)`** one-shot settlement & stale-navigation/reinitialization/ID-reuse rejection (including explicit inductive headroom proof preserving **`in_flight_fetches <= rem_ids`** across ALL transitions: validate-before-mint on `settle`, `in_flight_fetches <= rem_ids - 1` on `exec`/`event`/non-idle `timer`, zero-mint on idle/rejected calls, and post-transition `in_flight_fetches + 1 <= rem_ids` on every fetch admission including chained fetches, plus strictly increasing `realm_incarnation` preventing replay on same-key reinitialization), oversize response rejection (no silent truncation), and cumulative tab quota monotonicity.
   - **CSS V15 Rendering, Alpha Exactness & Two-Phase Candidate-Relative Occlusion Safety (`#517..#531`):** Exact straight-alpha division-by-255 proof (`(t + (t >> 8)) >> 8 == (x + 127) / 255`, `a = 0` & `a = 255` exact identities), zero-width hard-stop divide-by-zero freedom, `:nth-child(An+B)` totality with `idx >= 1`, `::before`/`::after` depth-1 & hit-exclusion, two-phase candidate-relative floor-division accumulated transmittance lower-bound & early-exit equivalence proof (`floor_trans <= exact_real_trans`, marker-only resolution where `eff_op < 51` suppresses both marker and descendant `hit_owner_id`, Phase 2 inspects ONLY `j > k` with `op.hit_owner_id != M.hit_owner_id`, blocking `rem_trans <= 204` while preserving transparent link padding, own-descendant clicks, and `op_alpha_upper == 0` pass-through), common raster primitive & marker truncation admission under `MAX-V15-FX-PIXELS` (`<= 4,194,304`), `MAX-FRAME-RASTER-PIXELS` (`<= 16,777,216`), and `MAX-STREAM-OPS` (`<= 65,536`), and aggregate selector probe-cap finiteness.
   - **Audio PCM Ring-Wrap Alignment & ADMC Sync Bounds (`#532..#546`):** Checked `frames * channels * 2 <= 15,360,000` (decoded `i16` cap separate from `16 MiB` encoded container input cap, zero 32/64-bit overflow), exact power-of-two aligned ring block non-straddling `(pos % cap) + blk <= cap` when `blk | cap` and `blk | pos`, `reading_list` 64-row ADMC page `<= 122,880 B <= 256 KiB`, atomic capacity-exceeded rollback on both push and pull, and authenticated non-member rejection.
4. **Gate 20 (`tests/browser/run_browser_tests.aln`):**
   - Enforces `alien_browser_web.wasm <= 768,000 B` gz9 AND `<= 1,992,294 B` raw (`0` imports across all 6 shipped profiles), zero-cold-fetch trace check on `aml://home`, split-vs-Full AML HiDPI render + hit parity with non-default TTF font, Reader Mode delayed CSS/image completion rejection on both sides of commit, deterministic **step/fuel-count AND capture assertions** on hostile ReDoS patterns (`(a+)+b`, `(a|aa)+b`, `(a*)*b`, `"a".repeat(65536).replace(/a*b/g, "")`, `"a".repeat(65536).replace(/a.*b|a/g, "")`, `/(a+)(b+)/`, `/a|aa/` vs `/aa|a/`, `/(a?)?/`, non-ASCII UTF-8 capture & replace, ill-formed UTF-8 rejection, `/$/g` on `"é"` & `""`, zero-byte & `\n` search -- reporting wall-clock ms as informational only), `fetch()` SSRF/CORS/CSP/blanket-opaque-origin-denial-even-on-public-cors/uniform-`mode` (`same-origin` vs `no-cors` vs `cors`)/`GET`-`HEAD`-body-rejection/relative-URL-resolution-across-two-same-origin-paths/header-allowlist/response-header-omission-parity/same-origin-POST-vs-denied-cross-origin-POST-non-receipt/trusted-proxy-upstream-non-receipt/OPTIONS-missing-ACAM-POST-denial-non-receipt/cross-origin-POST-redirect-non-receipt/two-adjacent-tokens-above-2^53/four-in-flight-held-open-across-reinit/two-consecutive-turns-same-request-plus-post-consumption-ID-reuse-denial/same-key-reinitialization-replay-denial-plus-distinct-6-tuple-fixtures-plus-preserved-32-quota/32nd-request-boundary-settlement/oversized-init-with-and-without-live-realm/live-realm-shared-lexical-capture-plus-anonymous-sibling-swap-node_id-click-parity-at-dom_rev-0-and-after-reinit/undersized-`out_buf`-(`-2-needed_len`)-serialized-`last_out_pending`-interleave-denial-plus-completion-queued-during-drain-plus-`>2MiB`-exec-rollback-and-settle-slot-release-and-timer-dequeue-nonrefundable-fuel/O1-nav-quota-and-fuel-exhaustion-across-same-nav-reinit-and-retired-nav-seq-denial/inline-onclick-only-page-activates-LIVE_JS_REALM-vs-script-free-cold-fixture/settled_consumed-flag-across-all-outcomes-and-split-Media-stateless-resize/static-and-Reader-no-JS-links-vs-retired-scripted-frame-click-denial/live-timer-fire-idle-zero-mint-and-post-reset-cancel/superseded-`frame_id`-click-denial/failed-dispatch-and-listener-`href`-or-`method`-or-owning-`form`-mutation-`PresentedAction`-mismatch-default-action-denial/near-ceiling-`turn_id`-headroom-reservation-and-chained-fetch-refusal/child-noop-listener-preserves-link-vs-cancelling-listener-suppresses-link/oversize-response-reject matrix, CSS V15 `a::before`-clickable-inside-link-vs-foreign-`::before`-occludes + dim-link-with-painted-child-blocked + nested-interactive-innermost-owner + control-whose-first-primitive-fails-budget-no-marker + `MAX-STREAM-OPS`-cap-enforcement + transparent-link-padding-over-background + same-op-own-for-M1-and-foreign-for-M2 + outset/inset `box-shadow` + per-glyph-overlapping-translucent-alpha-30 + decoration + variable-alpha gradient + stacked `38,4,4,4,4` floor-transmittance + multi-op single foreign box + transparent `alpha=0` overlay hit + text-heavy & 100-overlapping-gradient unified raster pixel-budget & scroll-crossing-budget parity + post-DOM-mutation `querySelectorAll(":nth-child(2)")` + 0-match probe exhaustion tests, `audio_rt` underdeclared-stream + oversized-container-with-valid-frames + max-size stereo WAV through shipped `browser_media_decode_audio_pcm` + ring-wrap tests, and `ADMC` 3-table `v2 <-> v2` convergence + `v1 <-> v2` `RespSchemaMismatch` + non-member rejection + capacity-exceeded rollback tests, alongside `1,020+` security assertions, `10.0M` fuzz trials, and `92` corpus pages.---

## 11. AlienBrowser V16 Design Addendum (`?v=16.0`)

V16 builds directly on V15 (`origin/main @ a668b364`) without regressing any V1..V15 security invariant, capability boundary, ABI compatibility, or Wave R0 module size cap (`<= 1,450 LOC` per `lib/browser/*.aln`, `--caps none --strict-types`, zero `!dyn` except `os_browser.aln`). All monotonic `i64` counters introduced or used in V16 (`pid`, `node_uid`, `canvas_uid`, `canvas_gen`, `realm_incarnation`, `turn_id`) fail closed with `ERR_LIMIT` if any counter reaches `MAX_MONO_ID = 4,503,599,627,370,496` (`2^52`), guaranteeing zero signed overflow and exact IEEE-754 integer representation.

V16 delivers six coordinated advances:

1. **Diet Wave 6 (Sub-512 KiB Cold Wasm32):** Severs over `1.0 MB` of dead transitive source (`png`/`deflate`/`image`/`raster_stroke`, unused Unicode norm/case/seg tables, and AML `paint`/`layout`/`aml_vm`) from cold `alien_browser_web.wasm`, driving cold gz9 strictly below `512 KiB` (`< 524,288 B`, `>= 23.4%` cut from V15's `684,894 B`; stretch `< 500 KiB` / `>= 25.2%`) with `0` Wasm imports across all 6 profiles.
2. **CSS V16 Layout & Visual Completeness (`lib/browser/web_v16.aln` + `lib/browser/web_v16_fx.aln`):** 2D CSS Grid (`repeat(auto-fit/auto-fill, minmax(...))`, `grid-template-rows`, `grid-column`/`grid-row` spans, `row-gap`/`column-gap`), bounded inner scroll containers (`overflow: auto|scroll`) + scrollport `position: sticky` with pre-commit overflow-free 2-limb Q16 Euclidean norm verification, full-subtree DPR-independent CSS-space checked-step Q16 2D affine transforms (`+/- 524,288` CSS px range, exact raw-determinant floor inverse), isolated offscreen CSS filters (`grayscale`/`brightness`/`contrast`/`blur`) with bottom-up post-filter device-pixel extent closure & `a_occ >= a_vis` nested occlusion channels, discrete rounded `border-radius` clipping across paint/hit/occlusion, complete `@media`/`@supports` queries, and nested `var(--x, fallback)` cascades -- all unified under one viewport-scaled reserve-before-emit presented-frame pipeline.
3. **Sandboxed Async JS-DOM V16 (`lib/browser/js_dom_v16.aln`) & Capability-Isolated `<canvas>` 2D (`lib/browser/web_canvas2d.aln`):** Opt-in live `fetch() -> Promise` settlement continuation (`browser_js_version == 16`, preserving 100% V15 behavior when opt-in is unset), `Promise.all`/`race`/`finally` + strict-whitelist `async`/`await` subset, ES6+ destructuring/spread/array helpers, VM-wide immutable-prototype data-map invariant + depth/size-hardened `JSON`, closed-surface 41-tag DOM mutation with positive per-tag attribute allowlist + single canonical `sec_url` sanitizer + universal activation eligibility (canonical 5-point occlusion check & fail-closed submitter-less form rule) + explicit fuel-capped `requestAnimationFrame`, and pure-Alien `CAP_CANVAS` 2D context with coupled-snapshot transitive taint isolation and complete-snapshot `(nav_seq, realm_incarnation, state_turn_id)` compositor handoff.
4. **Perf Wave 10 & Pre-Registered Side-by-Side Safari TTFR Benchmark:** Targets Legacy HTML5+CSS4 parse/style (`449 us -> < 270 us`) and fresh 720p tiled paint (`aml_fresh_tiles`, `223 us -> < 140 us`) under `n = 12` balanced ABBA paired A/B testing (`>= 10/12` positive pairs, one-sided `p = 0.0193`, two-sided `p = 0.0386`), PLUS a pre-registered, externally-observed (`CGDisplayStream` on unified `mach_absolute_time()` with per-trial visual nonce & verified blank inter-trial frames) side-by-side Time-To-First-Render (TTFR) benchmark against macOS `WKWebView` / Safari.
5. **Live Web Audio Playback (`?v=16.0`), Native Zero-WebView Mobile V16 & Proof Scale-Up:** User-gesture-gated Web Audio playback from lazy `alien_browser_media.wasm`'s validated `i16` PCM, upgraded iOS/Android native mobile AOT (`< 40 KiB` Mach-O / `<= 15 KiB` gz9), **683 public / 704 total** Lean 4.36.0 `0 sorry` theorems (`73` extracted + `610` structural), `1,160+` security assertions, `12.0M` fuzz trials, `100` corpus pages, and **Gate 21**.
6. **Zero-Regression & Isolation Rules:** Zero edits to `src/`, `lib/os_*`, `lib/touch/*`, `ext/*`, or `examples/alien_os/desktop/apps/alien_browser_app.aln`; zero edits to shared `lib/raster*` or `lib/unicode*` stdlib modules (all Diet Wave 6 cuts live purely inside `lib/browser/` and `examples/alien_browser/`).

### 11.1 Track 1: Diet Wave 6 (Sub-512 KiB Cold Wasm32) & Import Isolation

Inspection of V15's `examples/alien_browser/browser_wasm_web.aln` transitive closure (`65` modules, `2,881,103 B` source, `1,731,199 B` raw / `684,894 B` gz9 Wasm32) exposed three pure-import bloat chains carrying zero cold-browsing functionality:

1. **AML Paint/Layout/VM Chain (`~250 KB` source):**
   - `browser_wasm_web.aln`, `web_engine_core.aln`, `web_paint_v11.aln`, and `web_media_core.aln` imported `lib/browser/paint.aln` solely for the 3-field `BitmapAsset` struct (`w`, `h`, `rgba`), transitively dragging in `paint.aln`, `paint_fx.aln`, `layout.aln`, `aml_vm.aln`, and `aml_ast.aln`.
   - **Cut:** Extract `BitmapAsset` (plus 6-line `buf-make`/`buf-clear` RGBA `u8-vec` helpers and integer `rrect-inset` geometry) into `lib/browser/bitmap_types.aln` (`<= 90 LOC`, `--caps none --strict-types`, zero `!dyn`). `lib/browser/paint.aln` imports and re-exports `BitmapAsset` and its accessors for 100% source compatibility. Cold web modules switch from `browser.paint` to `browser.bitmap_types`.
2. **PNG/Deflate/Image/Stroke Codec Chain (`~450 KB` source):**
   - Cold web modules (`browser_wasm_web.aln`, `web_engine_core.aln`, `web_paint_v11.aln`, `web_media_core.aln`, `web_v12.aln`, `glyph_atlas.aln`) imported umbrella `lib/raster.aln`, which transitively imports `png.aln` (`png_enc`, `png_filter`, `png_unfilter`, `png_zlib`, `deflate`), `image.aln` (`image_ops`), and `raster_stroke.aln`, even though cold browsing uses ONLY `ClipRect`, `Color`/`rgba`, `paint-solid` (exported by `lib/raster_scan.aln`) and `RasterLimits`/`path-flatten-edges` (exported by `lib/raster_path.aln`).
   - **Cut:** Cold web modules import `raster_scan` and `raster_path` directly instead of umbrella `raster`. Heavy codecs remain exclusively in lazy `alien_browser_media.wasm` and Full `alien_browser.wasm`.
3. **Unused Unicode Norm/Case/Seg Tables (`~370 KB` source):**
   - `lib/browser/sec_url.aln` imported umbrella `lib/unicode.aln` solely for `uc/script` and `uc/script-name` (confirmed by symbol audit: zero calls to normalization, case-folding, or segmentation; `sec_url` performs ASCII Punycode decode + Unicode `Script` classification, preserving V15 semantics).
   - **Cut:** `lib/browser/sec_url.aln` imports `lib/unicode_data_prop.aln` directly (`udp/script-of`, `udp/script-long-name`), eliminating `unicode_norm`, `unicode_data_norm`, `unicode_case`, `unicode_data_case`, `unicode_seg`, and `unicode_data_seg` from the cold bundle.
   - **Exhaustive Code-Point Parity Verification (Gate 21):** Gate 21 runs an exhaustive differential check across ALL `1,114,112` Unicode code points (`0x0000..0x10FFFF`) -- including explicit surrogate range `0xD800..0xDFFF` (verifying both `udp/script-of` and `uc/script` return `Unknown`), `Common`, `Inherited`, and unassigned planes -- asserting bit-identical `(script_id, script_name)` outputs, PLUS end-to-end `sec-url-parse` differential equivalence on the full IDNA/UTS#39 homograph corpus.
4. **Cold Size Ratchet & Build-Artifact Isolation (Gate 21):**
   - Track 1 measures and records exact per-cut Wasm32 raw & gz9 deltas (`--wasm-strip --wasm-compact`) for Cuts 1, 2, and 3 individually.
   - **Cold Ratchet (strict inequality):** `alien_browser_web.wasm` `< 524,288 B` (strictly sub-512 KiB, `>= 23.4%` cut vs V15's `684,894 B`) gz9 (stretch `< 512,000 B` / `< 500 KiB`, `>= 25.2%` cut) AND `< 1,400,000 B` raw.
   - **Zero-Import Guarantee:** `WebAssembly.Module.imports(m).length == 0` across all 6 shipped profiles (`web`, `js`, `media`, `full`, `slim`, `core`).
   - **Canonical Cold Import Denylist (Gate 21 Artifact Check -- not claimed as a Lean proof):** Resolve the exact transitive module-ID closure of `examples/alien_browser/browser_wasm_web.aln` (from one shared constant list using exact module-ID equality, never substring matching) and fail if ANY of the following **24** banned modules appears:
     `png`, `png_enc`, `png_filter`, `png_unfilter`, `png_zlib`, `deflate`, `image`, `image_codec`, `image_ops`, `raster`, `raster_stroke`, `unicode`, `unicode_norm`, `unicode_data_norm`, `unicode_case`, `unicode_data_case`, `unicode_seg`, `unicode_data_seg`, `browser.paint`, `browser.paint_fx`, `browser.layout`, `browser.aml_vm`, `browser.aml_ast`, `browser.js_vm`.

### 11.2 Track 2: CSS V16 (`lib/browser/web_v16.aln` + `lib/browser/web_v16_fx.aln`)

CSS V16 splits cleanly across two dedicated pure modules (`<= 1,100 LOC` each, well below Wave R0 `1,450 LOC`):
- `lib/browser/web_v16.aln`: 2D CSS Grid solver, bounded inner scroll containers, scrollport sticky clamping, `@media`/`@supports` evaluation, and nested `var()` fallback cascade.
- `lib/browser/web_v16_fx.aln`: unified CSS-space Q16 affine transform pipeline with exact raw-determinant floor inverse, discrete rounded-rect clip predicate, and isolated offscreen CSS filter compositing with bottom-up post-filter extent closure and `a_occ >= a_vis` nested occlusion channels.

#### 11.2.1 Unified Presented-Frame Coverage Model (Paint, Hit-Test, Scroll & §10.2 Occlusion)

Paint, hit-testing, scroll-container routing, and §10.2 two-phase candidate-relative occlusion ALL consume **one canonical CSS-space coordinate pipeline** per box `B`:

1. **Viewport Preflight Cap & DPR-Independent CSS-Space Q16 Matrix:**
   - Render & scroll preflight enforces `w_css, h_css in [1, 4096]`, `dpr_q4 in [16, 48]`, AND **`dev_w * dev_h <= 8,847,360`** (`3840 x 2304`, so single-frame RGBA `<= 35.4 MB` = `33.75 MiB`, realistic for Wasm32!).
   - `M_node = (a, b, c, d, tx_q16, ty_q16)` maps box-local CSS pixels `(lx, ly)` to **viewport CSS-pixel Q16** (`1.0 CSS px == 65536`), keeping linear scale bounds **100% independent of device `dpr_q4`**.
   - Before invoking `mat_mul_checked`, parent scroll offset and box placement + sticky offset collapse into **one net integer CSS offset** `(net_dx, net_dy) = (box_x - parent_sx, box_y + sticky_dy - parent_sy)`.
   - Hierarchical composition is `M_node = mat_mul_checked(M_parent, mat_mul_checked(T(net_dx, net_dy), M_self))` where `M_self = T(cx, cy) * M_decl * T(-cx, -cy)` conjugates `B`'s own transform around box center `(cx, cy) = (w/2, h/2)`.
2. **Clip Chain & Fail-Closed Overflow (`<= 16`):** Every node carries `clip_chain` (active ancestor clips `(M_clip, clip_w, clip_h, clip_rad)` from root viewport, `overflow: hidden|auto|scroll`, and rounded-corner boxes). **If a node would exceed `16` active ancestor clips, the entire descendant subtree is suppressed fail-closed identically across paint, hit-testing, scroll routing, and §10.2 occlusion** (clips are NEVER silently dropped!).
3. **Single Device-Pixel-Center Sample, Exact Raw-Determinant Floor Inverse & Provably Conservative AABB:**
   - Pointer CSS coordinates `(x_css, y_css)` map to device pixel `(ix, iy) = (div_floor(x_css * dpr_q4, 16), div_floor(y_css * dpr_q4, 16))`.
   - Device pixel `(ix, iy)` maps to ONE canonical viewport CSS-pixel Q16 sample point (exact device-pixel center):
     `vx_q16 = div_floor((ix * 2 + 1) * 524288, dpr_q4)`, `vy_q16 = div_floor((iy * 2 + 1) * 524288, dpr_q4)`.
   - **Exact Single-Division Raw-Determinant Inverse (`M_inv_exact` -- ZERO Double-Rounding Drift):**
     Given `det_raw = a * d - b * c` (checked `|det_raw| >= 16,777,216` in `#68`) and `(dx, dy) = (vx_q16 - tx_q16, vy_q16 - ty_q16)`:
     `lx = div_floor(d * dx - b * dy, det_raw)` and `ly = div_floor(-c * dx + a * dy, det_raw)` (exact mathematical floor of real `M^{-1}`, zero intermediate rounding error!).
   - **Provably Conservative Raster AABB:** Transform all 4 real corners `(0,0),(w,0),(0,h),(w,h)` forward via `M_node` to get exact CSS Q16 bounds `[min_x_q16, max_x_q16] x [min_y_q16, max_y_q16]`, then convert to device pixels with a 1-px outward guard:
     `ax0 = clamp(div_floor(min_x_q16 * dpr_q4, 1048576) - 1, 0, dev_w)`, `ax1 = clamp(div_ceil(max_x_q16 * dpr_q4, 1048576) + 1, 0, dev_w)` (analogous for `ay0, ay1`). By convexity, EVERY device pixel `(ix, iy)` whose center maps via `M_inv_exact` into `[0, w) x [0, h)` satisfies `(ix, iy) in B.raster_aabb` (proved in Layer B `#561..#576`). On direct framebuffer painting, self-paint culling uses `self_aabb(B) intersect [0, dev_w) x [0, dev_h)` (and each individual primitive's viewport-clamped scan domain, so a wholly offscreen box whose overhanging outset `box-shadow` reaches onscreen still paints its shadow identically on both direct and filtered paths, while `B.raster_aabb` governs box hit coverage and in-viewport descendants are never suppressed); inside an active filter layer `L`, descendant culling and pixel reservation use each primitive's actual scanned domain `p.unclipped_dev_aabb intersect work_aabb(L)`!
   - **Discrete Rounded-Rect Mask:** `point_in_rrect(lx, ly, w, h, rad)` is an exact integer squared-distance predicate (`1` = full box alpha emitted, `0` = zero alpha emitted).
   - **Canonical Predicate `point_in_presented_box(ix, iy, B)`:** Holds iff:
     (a) `B` is admitted and `(ix, iy) in B.raster_aabb`;
     (b) For every clip `C` in `B.clip_chain`, `(cx, cy) = M_inv_exact(C.M_clip, vx_q16, vy_q16)` satisfies `0 <= cx < C.clip_w`, `0 <= cy < C.clip_h`, and `point_in_rrect(cx, cy, C.clip_w, C.clip_h, C.clip_rad)`; AND
     (c) `(lx, ly) = M_inv_exact(B.M_node, vx_q16, vy_q16)` satisfies `0 <= lx < B.w`, `0 <= ly < B.h`, and `point_in_rrect(lx, ly, B.w, B.h, B.rad)`.
   - **Viewport-Scaled Reserve-Before-Emit & Incomplete-Frame Ineligibility:**
     - **Raster Pixel Budget:** `frame_raster_budget = max(16,777,216, 16 * dev_w * dev_h)` (e.g., at `1280x720` DPR 3, `dev_w * dev_h = 8.29M` -> `frame_raster_budget = 132.7M` px, admitting `>= 16` full-viewport painted layers without false incomplete frames while remaining bounded against DoS!).
     - **Paint-Only Pixel Reservation:** ONLY boxes that actually emit raster pixels reserve work against `frame_raster_budget`, and the accounting unit is **each raster primitive scan** (background/gradient, border, shadow, image/canvas, glyph run): for a box `B` emitting `k` raster primitives, the engine computes and atomically reserves the **total scanned pixel sum `sum_{p=1..k} area(scan_domain(p))`** (using `area(p.unclipped_dev_aabb intersect [0, dev_w) x [0, dev_h))` on direct framebuffer painting, or `area(p.unclipped_dev_aabb intersect work_aabb(L))` inside active filter layer `L`) BEFORE the first primitive writes a single pixel or emits any hit marker; non-painting structural wrappers and hit-only markers reserve `0` raster pixels and account strictly under `MAX-STREAM-OPS` (`65,536`).
     - **Atomic Admission:** BEFORE writing the first pixel of any box `B` or emitting any op/marker for `B`, the engine precomputes and **atomically reserves BOTH** `B`'s full primitive pixel sum `sum_{p=1..k} area(scan_domain(p))` against `frame_raster_budget` **AND** `B`'s full stream-op + hit-marker count `(k_ops + k_markers)` against `MAX-STREAM-OPS` (`65,536`). If EITHER reservation fails, ZERO primitives or markers of `B` execute (strict zero-partial-box invariant!), `frame_incomplete := true`, and **any incomplete frame is completely ineligible for ALL interaction (hit-testing, event dispatch, scroll routing, keyboard activation, AND §10.2 `PresentedAction` default navigation/submit all fail closed!)**. Together with shared `point_in_presented_box`, this proves `hit(ix, iy, B) ==> (ix, iy) in admitted_raster_support(B) intersect clip_chain(B)` unconditionally!

#### 11.2.2 2D CSS Grid & Explicit Placement

- **Track Syntax:** `grid-template-columns` and `grid-template-rows` support `px`, `%`, `fr`, `auto`, `minmax(min_px, max)`, `repeat(N, track)`, `repeat(auto-fit, minmax(min_px, max))`, and `repeat(auto-fill, minmax(min_px, max))`. Nested `repeat()` is rejected fail-closed. Non-`px` `minmax` minimums inside `auto-fit`/`auto-fill` degrade fail-closed to a single `1fr` track.
- **Placement & Alignment:** `grid-column: start / end | start / span N | span N`; `grid-row: start / end | start / span N | span N`; `row-gap` / `column-gap` / `gap`; `align-items` / `justify-items` (`start`, `center`, `end`, `stretch`). Negative line numbers and `span N / end` degrade deterministically to auto-flow.
- **Exact `auto-fit` vs `auto-fill`:** Track count `k = clamp(floor((avail + gap) / (max(1, min_px) + gap)), 1, 64)`. After placement, `auto-fit` collapses **ALL** empty repeated tracks (both interior and trailing) to `0 px` and collapses their duplicate adjacent gutters (keeping at most one gutter between remaining non-empty tracks); `auto-fill` preserves empty tracks and gutters.
- **Hard Bounds (`#66 sec-css-grid-v16-ok`):** `cols in [1, 64]`, `rows in [1, 256]`, `cols * rows <= 2,048` (checked BEFORE allocating the occupancy bitmap of exact size `cols * rows`), `repeat_n in [1, 64]`, `col_start in [1, cols]`, `col_span in [1, 64]`, `col_start + col_span - 1 <= cols`, `row_start in [1, rows]`, `row_span in [1, 64]`, `row_start + row_span - 1 <= rows`, `gap in [0, 256]`, nested grid depth `<= 4`, and cumulative placement probes `<= 4,096` per grid.
- **Deterministic Exhaustion:** Any item that cannot fit within `cols * rows <= 2,048` or `4,096` probes is dropped identically from BOTH paint and hit-testing.

#### 11.2.3 Bounded Inner Scroll Containers (`overflow: auto | scroll`) & Scrollport `position: sticky`

- **State & Bounds (`#67 sec-scroll-container-ok`):** Page state tracks `scroll_map: Map<node_uid, (sx, sy)>` keyed by strictly monotonic never-reused `node_uid: i64` (evicted immediately on node removal, cleared on navigation). Admitted scroll containers are capped at `MAX-SCROLL-CONTAINERS = 64` per page (containers past 64 act as `overflow: hidden` at `(0, 0)`). After every layout or DOM mutation, every entry is re-clamped to `0 <= sx <= max(0, content_w - client_w)`, `0 <= sy <= max(0, content_h - client_h)` with `client_w, client_h in [0, 8192]`, `content_w, content_h in [0, 65536]`.
- **Canonical Scroll Routing ABI (`browser_web_scroll_at_rgba`):**
  - Signature: `browser_web_scroll_at_rgba(expected_frame_id i64, x_css i64, y_css i64, dx_css i64, dy_css i64, w_css i64, h_css i64, dpr_q4 i64, dark_flags i64, out_buf c-ptr, out_cap i64) -> i64` (where `expected_frame_id` is the monotonic presented `frame_id` published by `browser_web_meta_json` / the render envelope).
  - **Strict Preflight & Retry Idempotency (ZERO Double-Scroll):** BEFORE any arithmetic, DPR scaling, or state mutation, validate ALL inputs:
    `w_css in [1, 4096]`, `h_css in [1, 4096]`, `x_css in [0, w_css - 1]`, `y_css in [0, h_css - 1]`, `|dx_css| <= 65536`, `|dy_css| <= 65536`, `dpr_q4 in [16, 48]`, `dark_flags in [0, 3]`, `out_cap >= 0`. Compute `dev_w = (w_css * dpr_q4) / 16`, `dev_h = (h_css * dpr_q4) / 16`; reject with `-1` if `dev_w * dev_h > 8,847,360`. Compute `needed = dev_w * dev_h * 4`; if `ffi-ptr-null?(out_buf)` or `out_cap < needed`, return `-1 - needed` BEFORE modifying `scroll_map` or root scroll!
  - **Pre-Commit Overflow-Free 2-Limb Q16 Norm Check (ZERO `i64` Overflow & ZERO Overshoot Under Scale OR Rotation!):**
    - Inputs are in CSS pixels (positive `dy_css` scrolls down / increases `sy`; positive `dx_css` scrolls right / increases `sx`), routed strictly against the current complete presented frame keyed by `(frame_id, w_css, h_css, dpr_q4, dark_flags, content_gen)` honoring topmost painted boxes. **Mismatch Rule (ZERO Blind Delta Application):** if `expected_frame_id != current_presented_frame_id` OR ANY key field (`w_css`, `h_css`, `dpr_q4`, `dark_flags`, `content_gen`) differs from the last presented frame (or that frame is incomplete), `browser_web_scroll_at_rgba` **refuses the input delta (`dx_css`, `dy_css` are NOT applied!)** and instead renders and publishes the fresh replacement frame (re-clamping any existing `scroll_map` / root offsets strictly to `[0, max_s*]` ONLY if the new layout shrank a container's scroll range, without applying any refused input delta!) -- input scroll deltas ONLY apply when `expected_frame_id` and all key fields match an already-presented complete frame!
    - Maintain remaining viewport CSS delta `(rem_dx_q16, rem_dy_q16)` initialized to `(dx_css * 65536, dy_css * 65536)` (`N0 = norm2_128(dx_css * 65536, dy_css * 65536)`) AND cumulative aggregate viewport displacement `(agg_dx_q16, agg_dy_q16)` initialized to `(0, 0)`.
    - Define exact overflow-free 2-limb squared norm `norm2_128(x, y)` in pure `i64` by splitting each signed operand `u` (`|u| <= 2^37`) into `(hi = |u| >> 28, lo = |u| & (2^28 - 1))` so every partial product `hi*hi`, `2*hi*lo`, `lo*lo` stays strictly `< 2^57 << 2^62`, producing exact `(hi128, lo128)` with **ZERO signed `i64` overflow for all `|dx_css|, |dy_css| <= 65,536` including diagonal `(65536, 65536)`!**
    - At each scrollable ancestor `C` from innermost to outermost:
      1. Compute candidate local integer CSS delta via `div_trunc`:
         `ldx = div_trunc(d * rem_dx_q16 - b * rem_dy_q16, det_raw)`, `ldy = div_trunc(-c * rem_dx_q16 + a * rem_dy_q16, det_raw)` (documented invariant: under `scale(k > 1)`, sub-pixel deltas `< k` yield `0` local movement and chain to the outer scroller by design, preserving zero overshoot!).
      2. Compute candidate clamped local integer displacement `(used_x, used_y) = (clamp(sx + ldx, 0, max_sx) - sx, clamp(sy + ldy, 0, max_sy) - sy)` (WITHOUT mutating `scroll_map` yet!).
      3. Map `(used_x, used_y)` back to exact Q16 viewport CSS displacement:
         `fwd_dx_q16 = a * used_x + b * used_y`, `fwd_dy_q16 = c * used_x + d * used_y` (`|fwd| <= 2^36`), candidate remainder `rem_dx_q16' = rem_dx_q16 - fwd_dx_q16`, `rem_dy_q16' = rem_dy_q16 - fwd_dy_q16` (`|rem'| <= 2^37`), and candidate aggregate `agg_dx_q16' = agg_dx_q16 + fwd_dx_q16`, `agg_dy_q16' = agg_dy_q16 + fwd_dy_q16` (`|agg'| <= 2^37`).
      4. **Pre-Commit Validation (BEFORE Writing `scroll_map`):** Check ALL THREE exact 2-limb inequalities:
         (i) `norm2_128(rem_dx_q16', rem_dy_q16') <= norm2_128(rem_dx_q16, rem_dy_q16)`,
         (ii) `norm2_128(fwd_dx_q16, fwd_dy_q16) <= norm2_128(rem_dx_q16, rem_dy_q16)`, AND
         (iii) **`norm2_128(agg_dx_q16', agg_dy_q16') <= N0`** (strict aggregate displacement cap across multi-scroller chains!).
         - **If ALL THREE hold:** commit `(sx + used_x, sy + used_y)` to `scroll_map`, set `(agg_dx_q16, agg_dy_q16) := (agg_dx_q16', agg_dy_q16')`, and advance with `(rem_dx_q16', rem_dy_q16')`.
         - **If ANY fails:** **do NOT mutate `scroll_map` for `C`** (commit `(0, 0)` on `C`, keep `agg` and `rem` unchanged, and continue to parent!).
    - For the final root viewport step, compute the **actual bounded root displacement BEFORE mutating root scroll**:
      `(root_used_x, root_used_y) = (clamp(root_sx + div_trunc(rem_dx_q16, 65536), 0, root_max_sx) - root_sx, clamp(root_sy + div_trunc(rem_dy_q16, 65536), 0, root_max_sy) - root_sy)`,
      and commit `(root_used_x, root_used_y)` ONLY IF **`norm2_128(agg_dx_q16 + root_used_x * 65536, agg_dy_q16 + root_used_y * 65536) <= N0`** (otherwise commit `(0, 0)`). Fractional residuals are NOT retained across separate scroll events. By induction over committed offsets, EVERY individual committed step AND the **total committed aggregate displacement across all chained scrollers + root** strictly satisfies `||agg_total|| <= ||input_delta||` with zero overflow and zero overshoot!
  - **Scrollbars & Sticky:** Inner scrollbars paint strictly inside `container_client_rect` as non-interactive chrome. `position: sticky` inside an inner scroll container folds its clamped `sticky_dy` directly into `M_node` (§11.2.1).

#### 11.2.4 Checked-Step Q16 2D Affine Transforms & Isolated Offscreen CSS Filters

1. **Checked-Step Q16 2D Affine Transforms (`#68 sec-css-transform-ok`):**
   - Supported functions: `translate(tx, ty)`, `translateX(tx)`, `translateY(ty)`, `scale(sx[, sy])`, `scaleX(sx)`, `scaleY(sy)`, `rotate(deg)` (deterministic 360-entry Q16 `sin`/`cos` LUT with linear interpolation; unknown functions `skew`/`matrix`/`perspective`/3D fail closed by ignoring the declaration).
   - **Per-Step Checked Multiplication (`mat_mul_checked` -- Covers Full Layout Domain x `scale(8)` With ZERO `i64` Overflow!):**
     - Per-op inputs are validated before creating `M_op`: `op_count in [0, 8]`, `|tx_op|, |ty_op| <= 4096` px, `|scale_op| <= 8.0` (`|s_q16| <= 524,288`; `scale(0)` is parsed as `s_q16 = 0` and immediately caught by `|det_raw| >= 16,777,216` below so the subtree is suppressed fail-closed!).
     - Every single matrix product `mat_mul_checked(M1, M2)` -- across every per-op composition, transform-origin conjugation `T(cx,cy) * M_decl * T(-cx,-cy)`, hierarchical ancestor composition, and Canvas CTM -- checks BEFORE multiplying (via safe range comparisons, never `abs(INT64_MIN)`!) that BOTH operands satisfy:
       `|a|, |b|, |c|, |d| <= 524,288` (`2^19`, `<= 8.0x` CSS scale, independent of DPR) AND **`|tx_q16|, |ty_q16| <= 34,359,738,368` (`2^35` = `+/- 524,288` CSS px in Q16!)**.
       - **Full Layout-Domain Derivation:** Max layout/scroll extent is `65,536` CSS px; center-origin conjugation of a `65,536`-px box under max `scale(8)` yields `|(1 - 8) * 32,768| = 229,376` CSS px, plus scrolling up to `65,536` CSS px = `294,912 <= 524,288` CSS px (extreme compositions pushing origin beyond `+/- 524,288` CSS px fail closed deterministically as a documented fidelity ceiling!).
       - **Signed `i64` Overflow Headroom:** `2^19 * 2^35 = 2^54`, sum of 2 terms `<= 2^55 << 2^62`; in `M_inv_exact`, `|dx| = |vx_q16 - tx_q16| <= 2^36`, `|d * dx| <= 2^55`, sum `<= 2^56 << 2^62`; `|det_raw| = |a*d - b*c| <= 2^39 << 2^62` -- 100% overflow-free in signed `i64` on every step!
     - After every step, `mat_mul_checked` shifts via `div_floor(..., 65536)` and re-checks `|a..d| <= 524,288`, `|tx_q16|, |ty_q16| <= 34,359,738,368`!
     - Intermediate steps in `mat_mul_checked` check ONLY coefficient/translation overflow bounds (never `det_raw`); finally, `#68 sec-css-transform-ok` runs on the **final composed matrix** `(op-count, a, b, c, d, tx-q16, ty-q16)` and computes `det_raw = a * d - b * c` checking `|det_raw| >= 16,777,216` (`256 * 65536`), so `scale(0.0078125) scale(8)` (intermediate `det_raw = 262,144`, final `det_raw = 16,777,216`) is admitted uniformly!
   - **Single Deterministic Fail-Closed Rule:** Any step-bound violation or singular matrix (`|det_raw| < 16,777,216`, including `scale(0)`) suppresses the entire node subtree identically across paint, hit-testing, scroll routing, and §10.2 occlusion.
2. **Isolated Offscreen Layer CSS Filters, Bottom-Up Post-Filter Extent Closure & `a_occ >= a_vis` Nested Occlusion (`#69 sec-css-filter-ok`):**
   - Supported functions ONLY: `grayscale(p)` (`p in [0, 100]`), `brightness(p)` (`p in [0, 400]`), `contrast(p)` (`p in [0, 400]`), `blur(r)` (`r in [0, 8]` CSS px). Unknown functions (including `opacity()`, `drop-shadow()`, `url()`) are rejected fail-closed.
   - **Bottom-Up Subtree Extent Propagation & Working vs Clipped Filter Bounds (ZERO Wrapper or Edge-Halo Cropping!):**
     - Every node computes its `output_aabb` bottom-up in **device pixels** (propagating cleanly through BOTH filtered and unfiltered nodes!):
       1. For every node `B`, track **self-paint extent** `self_aabb(B) = union(p.unclipped_dev_aabb for all self-paint primitives p of B)` (encompassing box background/gradient, border, outset `box-shadow`, image/canvas, and glyph runs before viewport clamping, bounded to `[-32768, 32768]` device px) separately from **descendant extent** `desc_aabb(B) = union(inter_or_output_aabb(child) for all admitted children)`.
       2. Apply `B`'s own inner overflow clip (`overflow != visible`) **strictly to `desc_aabb(B)`** (yielding `clipped_desc(B)`, NEVER cropping `B`'s own border/background self-paint!), then form `combined_aabb(B) = union(self_aabb(B), clipped_desc(B))`. For an **unfiltered** node `B`, `output_aabb(B) = combined_aabb(B)` so nested filtered descendants' blur halos propagate cleanly through intervening unfiltered `overflow: visible` wrappers!
       3. Pass top-down ancestor blur reach `anc_blur_pad` (cumulative `dev_blur_pad` of all enclosing ancestor filtered layers) down the tree. For a **filtered** node `B` (carrying ANY non-`none` CSS `filter` chain `[f_1, ..., f_k]`, `k <= 4`), compute `own_blur_pad = sum(div_ceil(blur_r(f_i) * dpr_q4, 16))` device px (each `blur(r)` blurs by `dev_r = div_ceil(r * dpr_q4, 16)` device px) and `total_pad = anc_blur_pad + own_blur_pad`. Expand `combined_aabb(B)` outward by `own_blur_pad` and clamp to the **ancestor-padded required sampling region** `[-total_pad, dev_w + total_pad) x [-total_pad, dev_h + total_pad)` -> **`work_aabb(B)`** (preserving BOTH `B`'s own border/self-paint AND offscreen child filter output within `anc_blur_pad` of the viewport edge so an outer blur pulls it onscreen cleanly!).
       4. Reserve **`area(work_aabb(B))`** (the actual allocated offscreen working buffer!) against `MAX-V16-FILTER-LAYER-PX` (`524,288` px, documented fidelity ceiling: ~57% of a 1280x720 DPR 1 viewport) and cumulative `MAX-V16-FILTER-PIXELS` (`2,097,152` px) BEFORE rendering; if exceeded, skip `B`'s paint AND hit markers deterministically. Distinguish intermediate layer output (`inter_aabb(B) = work_aabb(B)` propagated up to an enclosing filtered ancestor without premature viewport clipping) from final framebuffer output (clipped against `B.clip_chain` and `[0, dev_w) x [0, dev_h)` only when compositing onto the framebuffer). **Layer-Local Source Rasterization:** While painting descendants `D` into an active filter working buffer `work_aabb(B)`, rasterize `D` over its layer-local domain `D.unclipped_dev_aabb intersect work_aabb(B)` applying ONLY clips owned inside `B` (deferring `B`'s enclosing ancestor clips and the root viewport clip `[0, dev_w) x [0, dev_h)` to final framebuffer composition!), so an offscreen source inside `work_aabb(B)` contributes pixels cleanly to `B`'s blur buffer while gaining ZERO offscreen hit/activation support (pointer and activation eligibility remain strictly viewport-clipped and filtered subtrees never emit hit markers)!
   - **Dual-Channel Isolated Offscreen Layer Execution (`a_occ >= a_vis` Invariant Guaranteed Everywhere!):**
     - Filtered elements NEVER read or modify previously painted framebuffer backdrop pixels.
     - `L` holds TWO aligned buffers of size `lw * lh`: (1) visual RGBA `(r, g, b, a_vis)` initialized to `(0, 0, 0, 0)`, and (2) conservative occlusion alpha map `a_occ: u8-vec(lw * lh)` initialized to `0`.
     - After EVERY normal descendant composites into `L.rgba` via straight-alpha source-over, update **`L.a_occ := max(L.a_occ, L.a_vis_new)`** (so two overlapping `alpha = 128` descendants yield `L.a_vis = 192` AND `L.a_occ >= 192`!).
     - After EVERY nested child filtered layer `C` composites into `L.rgba`, update **`L.a_occ := max(L.a_occ, max(L.a_vis_new, C.a_occ))`**!
     - Color ops (`grayscale`/`brightness`/`contrast`) preserve `L.a_vis` (and thus `L.a_occ >= L.a_vis`); each `blur(r)` runs the 2-pass O(lw * lh) running-sum separable box blur (`H-pass: L -> tmp`, `V-pass: tmp -> L`, dedicated `tmp <= 2 MiB`) at `dev_r` device px, then updates **`L.a_occ := max(L.a_occ, L.a_vis_post)`**!
     - Finally, define the destination clip subset `dest_clips`: when compositing child filter layer `B` into an enclosing parent filter layer `P`, `dest_clips` is the **exact ordered suffix of clip occurrences** `B.clip_chain[len(P.clip_chain)..]` (removing the inherited prefix of `len(P.clip_chain)` clip occurrences by position, NEVER by geometry-value set difference -- so `P`'s own inner clip and every intervening descendant clip are preserved even when an inner and outer clip share identical geometry, while deferring `P`'s enclosing clips and viewport `[0, dev_w) x [0, dev_h)` to `P`'s composition!); when compositing an outermost filter layer `B` onto the framebuffer, `dest_clips = B.clip_chain intersect [0, dev_w) x [0, dev_h)`. Apply the **exact same `dest_clips`** to BOTH `L.rgba` AND `L.a_occ` (`>= L.a_vis` everywhere!) when merging into `P` or emitting into §10.2 Phase 2!
   - **Composable Target Anti-Redressing & Provenance Rule:**
     - Any interactive target carrying ANY non-`none` CSS `filter` (including identity declarations like `brightness(100%)` or `grayscale(0%)`) OR having ANY ancestor with ANY non-`none` CSS `filter` (including identity declarations like `brightness(100%)` or `grayscale(0%)`) suppresses hit markers fail-closed.
     - Every non-`none` CSS `filter` declaration creates an isolated layer `L`, suppresses hit markers/activation for `B` and all descendants of `B`, and **deliberately emits `hit_owner_id = FILTER_LAYER_FOREIGN (-1)` unconditionally** -- conservatively treating `L` as a foreign occluder in Phase 2 against ALL candidates behind `L`, including any clickable ancestor `<a>` that contains a filtered child element!

#### 11.2.5 Complete `@media`, `@supports` & Nested `var()` Fallback Cascade

- `@media` evaluates `(prefers-color-scheme: dark|light)`, `(min-width: Npx)`, `(max-width: Npx)`, `(prefers-reduced-motion: reduce|no-preference)` with `and`, `not`, and comma-OR lists (`<= 8` clauses; unknown features evaluate fail-closed to `false`). `prefers-reduced-motion` is bit 1 of `dark_flags` (`bit0 = dark`, `bit1 = reduced_motion`, backward-compatible with `0`/`1`).
- `@supports (prop: val)` evaluates against the canonical supported property table (`and` / `or` / `not`, `<= 8` clauses, nesting depth `<= 4`; unknown properties evaluate to `false`).
- `var(--name, fallback)` resolves nested `var(--a, var(--b, literal))` under `depth <= 16`, `steps <= 256`, `out_bytes <= 16,384` (`sec-css-var-depth-ok`); cycles make that variable guaranteed-invalid and trigger its enclosing fallback (or reject the declaration if none).

### 11.3 Track 3: Sandboxed Async JS-DOM V16 (`lib/browser/js_dom_v16.aln`) & Capability-Isolated `<canvas>` 2D (`lib/browser/web_canvas2d.aln`)

#### 11.3.1 Opt-In Live `fetch()` -> `Promise` Continuation, Uniform Transactional Staging & Strict-Whitelist `async`/`await`

- **Backward-Compatible Host Opt-In:** `browser_js_version()` returns `16` (V15/V16 shells check `>= 15`). V15 `browser_js_realm_*_v15` and `browser_js_settle_fetch_v15_json` keep **100% unchanged V15 semantics** unless the host explicitly passes `"v16_promises": true` in `browser_js_realm_init_v15` JSON. Additive export `browser_js_raf_v16_json(ts_ms, out_buf, out_cap) -> i64` runs explicit host-scheduled animation frame ticks.
- **Live Promise Table, Transitive Tracing Reclamation & Pre-Admission (`#70 sec-js-promise-v16-ok`):**
  - Each live realm holds `promises: Map<pid, PromiseSlot>` with strictly monotonic never-reused `pid: i64` (`< MAX_MONO_ID`).
  - Hard bounds (`#70`): `live_promises <= 128`, `pending_promises <= 64`, `turn_created_promises <= 64`, `reactions_per_promise <= 16`, `microtask_waves_per_turn <= 16`, `microtask_queue_cap <= 64`, `combinator_arity <= 32`, `raf_queue_len <= 8`, with retained promise values/closures charged directly to the VM heap budget.
  - **Transitive Graph Tracing Reclamation:** At end of turn (after microtask drain), the realm runs a bounded reachability traversal starting from ALL roots: (1) realm globals & lexical frames, (2) all registered DOM event-listener closures, (3) all pending timer & `raf_queue` closures, (4) all `in_flight` fetch tickets' bound `pid`s, and (5) all pending promises, their reaction closures, combinator wait-sets, and adoption edges -- traversing recursively through every `JObj`, `JArr`, `JMap`, `JSet`, closure capture environment, AND explicitly through every reachable **`JPromise(pid) -> PromiseSlot(pid) -> stored fulfillment value / rejection reason`** (so an inner settled promise held solely inside a reachable outer settled promise's outcome survives sweep until the outer reference is dropped!). Only unreachable settled promises with empty reaction lists are reclaimed (keeping `next_pid` monotonic). As defense-in-depth, dereferencing any absent `pid` fails closed with deterministic `TypeError: expired promise`.
  - **Pre-Admission Check:** `fetch()` verifies `live_promises < 128`, `pending_promises < 64`, `turn_created_promises < 64`, `in_flight_fetches + 1 <= rem_ids`, and `#58 sec-js-fetch-v15-ok` BEFORE minting `req_id` or incrementing `in_flight_fetches`.
- **Uniform Transactional Commit / Rollback & Exactly-Once Output Protocol (Across `exec`, `event`, `timer`, `raf`, AND `settle`):**
  - **Staged Effect Set (`r_work`):** EVERY live-realm turn (`exec`, `event`, `timer`, `raf`, `settle`) stages ALL guest-visible mutations in an immutable/copy-on-write working realm `r_work`: DOM tree + attributes + `PresentedAction` invalidation flags, `promises` + `microtasks` + `timers` + `raf_queue`, `in_flight` fetch tickets, AND all canvas RGBA buffers + taint bits + canvas instances/generations.
  - **Busy-While-Pending Serialization:** Whenever `last_out_pending == true`, ALL mutating/turn ABI calls (`exec`, `event`, `timer`, `raf`, `settle`) immediately fail closed with `-3` (ZERO state change); ONLY `browser_js_realm_read_last_out_v15` (to drain the exact committed output once) or `browser_js_realm_reset_v15` (to tear down) may proceed!
  - **Settlement Commit vs Terminal Failure Cascade (`browser_js_settle_fetch_v15_json` with `v16_promises: true`):**
    1. **Preflight (zero mutation on refusal):** Reject immediately if `last_out_pending == true`, `nav_seq` stale, `realm_incarnation` mismatch, or 6-tuple `T` is not in `in_flight`.
    2. **Ticket Consumption & Staged Continuation:** On `r_work`, remove `T` from `in_flight` and decrement `in_flight_fetches` FIRST. If `resp_body > 262,144` or network/policy error, reject bound `pid` with `TypeError`; otherwise construct immutable `Response` (`ok`, `status`, `url`, CORS-safelisted/exposed `headers`, `.text()`, `.json()`) and fulfill `pid`. Drain up to `16` microtask waves (`<= 64` reactions) under the persistent navigation fuel latch.
    3. **Success (`ok` & serialized output `<= 2 MiB`):** Commit `r_work` atomically (including newly admitted chained fetches pre-checked against `in_flight_fetches + 1 <= rem_ids` & `tab_fetches <= 32`), and deliver the output via the unified `last_out_buf` / `-2 - needed_len` / `last_out_pending` exactly-once protocol.
    4. **Terminal Failure (microtask limit / wave cap / fuel exhaustion / output `> 2 MiB`):** Discard `r_work` completely (rolling back ALL DOM mutations, ALL canvas writes/taint edits, ALL callback registrations, and ALL uncommitted chained fetches!). On the committed realm apply ONLY: (a) remove `T` and decrement `in_flight_fetches`, (b) run a bounded non-guest BFS (`<= 128` promises, ZERO JS execution!) starting from `pid` across all outgoing reaction targets, adoption links, suspended `async` result promises, and unsettled `Promise.all`/`Promise.race` combinators waiting on `pid`, transitioning EVERY dependent promise in that subgraph to `Rejected(ERR_LIMIT)` with its reaction list cleared (zero orphaned pending dependents!), (c) charge non-refundable fuel spent, and (d) deliver the deterministic terminal-error JSON envelope through the **EXACT SAME `last_out_buf` / `-2 - needed_len` / `last_out_pending` exactly-once protocol**!
  - On non-settlement turn failures (`exec`, `event`, `timer`, `raf`), `r_work` is discarded identically, committing ONLY non-refundable fuel spent (and timer/rAF dequeue), delivering the error envelope via the same `last_out_buf` protocol!
- **Adoption, Combinators & Strict-Whitelist `async`/`await` Grammar:**
  - Returning a `JPromise(p2)` from `.then`/`.catch`/`.finally` adopts `p2` (self-resolution rejects with `TypeError: cycle`); arbitrary user objects with `.then` properties are NOT treated as thenables.
  - `Promise.all(iter)` (`<= 32`, `[] -> []`, non-promises wrapped, duplicate refs `[p, p]` write both indices, fail-fast on first rejection); `Promise.race(iter)` (`<= 32`, `[]` stays pending until reset, already-settled wins in index order); `p.finally(fn)` (0 args, waits if `fn()` returns a pending `JPromise`, forwards original outcome unless `fn()` throws/rejects).
  - **Strict Whitelist for `await`:** Inside `async function` / `async (...) =>`, `await` is accepted ONLY at top-level statement sequence position of the function body OR the `try` block of a `try { ... } catch (e) { ... }` (with NO `finally` clause) in exactly four syntactic forms: (1) `await <sync_expr>;`, (2) `const|let <id> = await <sync_expr>;`, (3) `<id> = await <sync_expr>;`, (4) `return await <sync_expr>;`. **EVERY other `await` occurrence** (inside `if`/`else`, `switch`, loops, nested blocks, `catch` bodies, nested `try`, any `try` with `finally`, or nested sub-expressions like `f(await x)` / `a && await b`) fails closed at parse time with **`SyntaxError: unsupported await position`**!

#### 11.3.2 Closed 41-Tag DOM Surface, Positive Per-Tag Attribute Allowlist, Universal Activation Eligibility & VM Prototype Invariant

- **VM-Wide Immutable-Prototype Data-Map Invariant (`#71 sec-js-json-ok`):**
  - Every `JObj (map str JsVal)` in `js_vm.aln` is a pure flat data map with NO mutable `[[Prototype]]` chain (method dispatch is strictly value-tag driven). Property writes (`o[k] = v`), spread (`{...o}`), destructuring, `Object.assign`, `Object.fromEntries`, `dataset`, and `JSON.parse` can NEVER mutate or traverse any shared prototype!
  - Belt-and-suspenders: `"__proto__"` (after string/JSON unescaping) is stripped uniformly across `JSON.parse`, `Object.fromEntries`, `Object.assign`, and `{...o}`, while ordinary keys `"constructor"` and `"prototype"` remain safe inert data entries. `JSON.parse` uses RFC 8259 last-key-wins on duplicate keys.
  - `#71 sec-js-json-ok`: enforces `depth in [0, 32]`, `in_bytes in [0, 262144]`, `out_bytes in [0, 262144]`, `nodes in [0, 8192]`. `JSON.stringify` tracks an ancestor visited set (`TypeError: circular` on cycles) and checks remaining output capacity BEFORE every append.
- **ES6+ Builtins:** Destructuring (`const {a, b = def} = o`, `const [x, y = def] = arr`, depth `<= 8`), spread (`[...a, x]`, `{...o, k: v}`), `Array.prototype.{find, findIndex, some, every, flat, reduce}` (fuel charged per element; `flat(d)` clamps `d in [0, 4]`, output `<= 4,096`), `Object.fromEntries` (`<= 256` pairs).
- **Canonical 41-Tag Allowlist & Positive Per-Tag Attribute Allowlist (`#72 sec-dom-mutate-v16-ok`):**
  - **Pinned 41-Tag Allowlist (`tag-id in [1, 41]`, generated from one canonical table shared by runtime, `#72`, and Gate 21):**
    `1:div, 2:span, 3:p, 4:section, 5:article, 6:header, 7:footer, 8:nav, 9:main, 10:aside, 11:ul, 12:ol, 13:li, 14:h1, 15:h2, 16:h3, 17:h4, 18:h5, 19:h6, 20:a, 21:button, 22:input, 23:label, 24:form, 25:table, 26:thead, 27:tbody, 28:tr, 29:td, 30:th, 31:code, 32:pre, 33:strong, 34:em, 35:small, 36:img, 37:canvas, 38:br, 39:hr, 40:progress, 41:meter`.
    All other tags (`script`, `iframe`, `frame`, `object`, `embed`, `applet`, `style`, `link`, `meta`, `base`, `svg`, `math`, `template`, `portal`, etc.) are rejected fail-closed!
  - **Allowed DOM APIs ONLY:** `document.createElement`, `appendChild`, `removeChild`, `replaceChildren`, `textContent` (text-only), `setAttribute`, `removeAttribute`, `classList.{add,remove,toggle,contains}`, `dataset` (keys `[a-zA-Z0-9_-]{1,64}` -> `data-<kebab>`), and checked property setters (`id`, `className`, `value`, `checked`, `disabled`, `href`, `src`, `action`). Markup sinks (`innerHTML`, `outerHTML`, `insertAdjacentHTML`, `document.write`, `document.writeln`, `insertBefore`, `replaceWith`, `before`, `after`, `cloneNode`) are NOT exposed.
  - **Positive Per-Tag Attribute Allowlist (NO Denylist Gaps):**
    - **Global attributes (all elements):** `id`, `class`, `title`, `role`, `aria-label`, `aria-hidden`, `aria-expanded`, `aria-selected`, `dir`, `lang`, `tabindex` (`-1` or `0`), `style` (routed through V16 CSS value sanitizer rejecting `url()`, `@import`, `expression()`), and `data-[a-z0-9-]+` (`<= 64` chars).
    - **Per-tag attributes:** `a`: `href`; `img`: `src`, `alt`, `width`, `height` (`[1, 4096]`); `canvas`: `width`, `height` (`[1, 1024]`, `w*h <= 262144`); `form`: `action`, `method` (`get`|`post`); `input`: `type` (safe allowlist), `name`, `value`, `placeholder`, `checked`, `disabled`, `readonly`, `min`, `max`, `step`, `maxlength`; `button`: `type` (`button`|`submit`|`reset`), `name`, `value`, `disabled`; `label`: `for`; `td`/`th`: `colspan`, `rowspan` (`[1, 64]`); `progress`/`meter`: `value`, `min`, `max`, `low`, `high`, `optimum`.
    - **ANY unlisted attribute** (`on*`, `background`, `poster`, `ping`, `cite`, `longdesc`, `srcset`, `srcdoc`, `formaction`, `formmethod`, `formtarget`, `formenctype`, `form`, `target`, `xlink:href`, etc.) is rejected fail-closed on BOTH `setAttribute` AND property setters, AND treated as completely inert by the legacy parser, renderer, and form machinery on existing parsed elements!
    - **Canonical Resolved URL Authorization & Conditional `scheme-id` Enum:** For URL attributes (`is-url-attr == 1`: `href`, `src`, `action`), strip leading/trailing C0/whitespace and tab/LF/CR, resolve against document base URL, and validate via canonical `sec_url` mapping to `#72`'s `scheme-id` enum: `1 = http`, `2 = https`, `3 = mailto` (`href` ONLY, rejected for `src`/`action`), `4 = safe-relative` (all other schemes including `javascript:`, `vbscript:`, `data:`, `blob:`, `file:`, `canvas:` map to `0` and fail closed!). For non-URL attributes (`is-url-attr == 0`), `scheme-id == 0`. Consumers use the exact canonicalized resolved URL string!
    - **Dynamic `img.src` Accounting:** Mutating `img.src` never performs an uncounted fetch; the host admits new loads strictly via `sec_url` + CSP `img-src` + the V9/V15 page image budget (`<= 24` images, `<= 4,194,304` px) and stores the post-redirect final origin.
    - **Exact Depth/Height Arithmetic (`#72`):** Root node has `depth = 0`; a leaf with zero children has `subtree_height = 0`. Attaching `child` under `parent` places `child` at `parent_depth + 1` and its deepest descendant at `parent_depth + 1 + subtree_height(child) <= 64`. `total_nodes <= 4,096` counts ALL allocated nodes (attached + detached). `appendChild`/`replaceChildren` checks non-stale handles, `is_anc == 0`, `parent_depth + 1 + subtree_height(child) <= 64`, and automatically detaches `child` from any prior parent (strict tree, never DAG).
- **Universal Default-Action Activation Eligibility (Pointer, `label for`, Keyboard Focus & Implicit Form Submit) & `rAF` Headroom:**
  - **Universal Activation Invariant & Canonical 5-Point Non-Pointer Occlusion Rule:** EVERY default navigation, form submission, or form reset -- whether triggered by pointer click, `<label for>` forwarding, keyboard `Enter`/`Space` on a focused control, or implicit `Enter` form submission -- MUST satisfy ALL of the following on the **ACTING element `A`** in the current **complete** presented frame (`frame_incomplete == false`):
    1. Triggered by a host-originated `isTrusted == true` input event bound strictly to the current `ev_turn_id` (script `dispatchEvent`/`click()`/`submit()` carry `isTrusted = false` and NEVER authorize default actions!);
    2. `A` is admitted (non-suppressed, within `clip_chain`, non-empty `raster_aabb`), enabled (`A.disabled == false`), and NOT filter-suppressed (neither `A` nor any ancestor carries any non-`none` CSS `filter`);
    3. **Deterministic Occlusion Check on `A`:**
       - For **pointer clicks**: `point_in_presented_box(ix, iy, A)` holds AND `rem_trans(ix, iy) > 204` at the exact clicked device pixel `(ix, iy)`.
       - For **non-pointer activations (`<label for>`, keyboard `Enter`/`Space`, implicit submit)**: evaluate `A`'s **canonical 5 local support points** -- box center `(w/2, h/2)` plus the 4 inset quadrant centers `(w/4, h/4)`, `(3w/4, h/4)`, `(w/4, 3h/4)`, `(3w/4, 3h/4)` mapped via `M_node` to device pixels `(ix_0..4, iy_0..4)` -- requiring `point_in_presented_box` AND `rem_trans > 204` at **the center point `(ix_0, iy_0)` AND at least 3 of the 4 inset quadrant points mapped to at least 4 pairwise-DISTINCT device pixels** (`|{ (ix_k, iy_k) : pass(k) }| >= 4`, failing closed on tiny or heavily downscaled controls whose sample points alias onto fewer than 4 distinct device pixels, so a single exposed pixel can NEVER be counted multiple times!);
    4. Matches the current non-stale `PresentedAction` snapshot (`frame_id`, acting `node_uid`, canonical `href`/`action`/`method`, owning `form` `node_uid`) -- invalidated immediately by any DOM reparenting, attribute/control-state mutation, or hit-geometry change!
  - **Fail-Closed Submitter-Less Form & `<label for>` Rules:**
    - Implicit `Enter` submission from a text input proceeds **ONLY IF** ALL THREE hold in the SAME complete presented frame and `ev_turn_id`: (a) the **initiating focused text input** itself is enabled (`disabled == false`) and passes the full 5-point unoccluded + non-filter-suppressed eligibility check, (b) the owning `<form>` contains an explicit enabled (`disabled == false`) default submit button (`<button type="submit">` or `<input type="submit">`) that ALSO passes the full 5-point eligibility + `PresentedAction` check, AND (c) both controls' owning `<form>` `node_uid` is re-verified identical at commit! A form with NO eligible default submit button OR an ineligible focused input denies implicit `Enter` submission fail-closed!
    - `<label for>` activation forwards ONLY to toggling `<input type="checkbox|radio">` or focusing a text input (and ONLY when that target input passes the 5-point eligibility check -- NEVER forwarding a click directly into a submit/reset button or link!).
  - **`browser_js_raf_v16_json(ts_ms, out_buf, out_cap)`:** Rejects if `last_out_pending == true`; returns idle envelope with zero `turn_id` mint when `raf_queue` is empty; when non-empty, enforces `in_flight_fetches + 1 <= rem_ids` BEFORE minting `turn_id` and swaps/clears `raf_queue` before running callbacks (so re-registered callbacks defer to the next host tick!).

#### 11.3.3 Capability-Isolated `<canvas>` 2D (`CAP_CANVAS`, `lib/browser/web_canvas2d.aln`)

- **Complete-Snapshot `(nav_seq, realm_incarnation, state_turn_id)` Compositor Slot & Scoped Trust Boundary:**
  - `canvas://` is NEVER a URL scheme and is hard-rejected everywhere in `sec_url`, DOM attributes, CSS `url()`, and `drawImage`.
  - Whenever `alien_browser_js.wasm` commits a turn (draw, resize, or canvas removal), its committed turn JSON carries `(nav_seq, realm_incarnation, state_turn_id, canvases_full_snapshot: [{uid, gen, content_turn_id, w, h}])` -- explicitly a **COMPLETE authoritative snapshot** of ALL currently live canvases in the realm (NOT a delta!).
  - **Per-Content `canvas_gen` Semantics:** `canvas_gen` starts at `1` on creation and **strictly increments (`gen += 1`, setting `content_turn_id := state_turn_id`) on EVERY committed JS turn that mutates that canvas's pixels OR dimensions**! Unchanged canvases retain their existing `(gen, content_turn_id)` and keep their previously accepted bitmap without re-upload.
  - **Explicit Renderer Reset Fence (`browser_web_fence_realm_incarnation`):** On navigation (`nav_seq` advance), the renderer resets `last_incarnation := 0`, `last_applied_turn_id := 0`, and purges `canvas_imgs` + `expected_canvases`. Whenever the host resets the live realm within the same `nav_seq` (`browser_js_realm_reset_v15` advancing `realm_incarnation` to `I + 1`), the host IMMEDIATELY calls **`browser_web_fence_realm_incarnation(nav_seq, I + 1)`** BEFORE resuming presentation or processing queued callbacks -- atomically setting `last_incarnation := I + 1`, `last_applied_turn_id := 0`, and purging ALL entries in `canvas_imgs` and `expected_canvases` so any delayed turn or bitmap from retired incarnation `I` arriving BEFORE any snapshot in `I + 1` is rejected fail-closed immediately!
  - **`browser_web_apply_js_state_json` Lexicographic Ordering & Atomic Watermark Advance (ZERO Rollback & ZERO Skipped-Turn Leaks!):**
    1. Enforce `nav_seq == current_nav_seq`.
    2. Order strictly by `(realm_incarnation, state_turn_id)` lexicographically:
       - If `realm_incarnation < last_incarnation` OR (`realm_incarnation == last_incarnation && state_turn_id <= last_applied_turn_id`): **reject fail-closed** (prevents both same-incarnation `10 -> 12 -> 11` rollback AND post-reset old-incarnation replay!).
       - If `realm_incarnation > last_incarnation`: **atomically purge ALL entries in `canvas_imgs` and `expected_canvases`**.
       - **On EVERY accepted snapshot (BOTH same-incarnation AND incarnation-bump!)**, atomically advance **`last_incarnation := realm_incarnation`** AND **`last_applied_turn_id := state_turn_id`** alongside reconciliation!
    3. Reconcile `expected_canvases` atomically against `canvases_full_snapshot`:
       - **ANY previously known `canvas_uid` omitted from `canvases_full_snapshot` is IMMEDIATELY RETIRED & PURGED** (even if intermediate turns were skipped!);
       - For every `uid` in `canvases_full_snapshot`, if `(gen, content_turn_id, w, h)` differs from the previously installed expectation, **immediately clear/invalidate its bitmap slot** and install `(realm_incarnation, content_turn_id, gen, w, h)` (while leaving unchanged canvases' valid bitmaps intact!).
  - After reconciliation, `browser_web_apply_js_state_json` returns `missing_canvases: [{uid, gen, content_turn_id, w, h}]` listing EVERY live entry in `expected_canvases` lacking a matching bitmap in `canvas_imgs` (recovering not only newly dirtied canvases but ALSO any live canvas whose earlier draw snapshot or upload was skipped or rejected out-of-order!). **Presentation Freshness & Host Fence:** Inside `alien_browser_web.wasm`, canvas freshness is scoped strictly to the **latest accepted snapshot `(last_incarnation, last_applied_turn_id)`** (once a newer snapshot is accepted, any invalidated slot stays blank until its matching bitmap arrives and NEVER displays an invalidated older bitmap). At the trusted host shell boundary, the host **fences new frame presentation** by applying the latest committed turn snapshot via `browser_web_apply_js_state_json` BEFORE calling ANY frame-producing renderer export (`browser_render_web_rgba`, `browser_web_scroll_rgba`, or `browser_web_scroll_at_rgba`) (so presentation never runs on an unreconciled JS commit; unchanged canvases keep their valid bitmaps while changed canvases without an upload stay blank). The trusted host shell reads each missing canvas's committed current-generation RGBA pixels from `alien_browser_js.wasm` and uploads them into cold `alien_browser_web.wasm` via:
    `browser_web_put_canvas_rgba(nav_seq i64, realm_incarnation i64, content_turn_id i64, canvas_uid i64, canvas_gen i64, w i64, h i64, rgba_ptr c-ptr, rgba_len i64) -> i64`
    which enforces **EXACT equality on ALL 6 fields**: `nav_seq == current_nav_seq`, `canvas_uid` is live in `expected_canvases`, `realm_incarnation == expected.incarnation`, `content_turn_id == expected.content_turn_id`, `canvas_gen == expected.gen`, `w == expected.w`, `h == expected.h`, `w * h <= 262,144`, `rgba_len == w * h * 4`. Bitmaps live in a separate table `canvas_imgs` inaccessible to `<img src>` and purged atomically on navigation or reset fence!
  - **Explicit Trust Boundary:** The host shell is trusted to transport composited RGBA frames to the renderer and NEVER returns raw RGBA buffers to untrusted guest JS. The non-exfiltration theorem proves that untrusted guest JS cannot read back pixels of any tainted canvas.
- **Coupled Immutable-Snapshot Provenance & Monotone Transitive Taint:**
  - Every admitted image or canvas source is stored as an immutable value `(px_bytes, w, h, final_origin, origin_opaque, tainted)` so `drawImage` always reads pixel bytes and provenance atomically from the exact same snapshot.
  - If an `<img>` is pending, broken, mid-reload, or lacks a finalized snapshot, `drawImage` is a strict no-op.
  - For every admitted snapshot, `drawImage(src, ...)` atomically updates (within staged `r_work`):
    `dst.tainted := dst.tainted || src.tainted || (src.final_origin != doc.origin) || src.origin_opaque`
    where `src.final_origin` is the post-redirect final response origin. No operation (`clearRect`, resize, `resetTransform`, `restore`) can ever clear `tainted`.
  - When `tainted == 1`, `getImageData` and `toDataURL` (and any future `toBlob`) fail closed with `ERR_SECURITY: tainted canvas`.
- **Execution, Checked Arithmetic, Stroking & DoS Bounds (`#73 sec-canvas2d-v16-ok`):**
  - **Immediate Staged Execution:** Draw ops execute immediately into `r_work`'s copy-on-write `w * h * 4` RGBA buffer (the transient per-turn draw command list is cleared at end of turn; the staged pixel and taint changes in `r_work` commit atomically on turn success and are discarded completely on rollback per §11.3.1).
  - **Pure Rasterizer (Zero Codec Imports):** Uses ONLY `raster_scan` + `raster_path` plus an in-module polyline miter/bevel stroker (`lineWidth in [0.5, 64.0]`), `createLinearGradient` (`<= 8` stops), `globalAlpha` clamped to `[0.0, 1.0]`, and bounded bitmap `fillText` (`<= 256` chars/call, zero TTF/PNG/Deflate imports!).
  - **Checked Numeric, CTM & Readback Bounds (`#73`):** `canvas_cnt in [0, 8]`, `w, h in [1, 1024]`, `w * h <= 262,144` px (`1 MiB`), `total_canvas_px <= 2,097,152` px (`8 MiB`), `ops_per_turn <= 1,024`, `canvas_raster_px <= 4,194,304` per turn, `path_segs <= 4,096` (including all segments emitted by `arc` / `quadraticCurveTo` flattening!), `save_depth in [0, 16]`, `line_w_q4 in [8, 1024]`, finite coords with `|v| <= 1,048,576`, CTM checked per step via `mat_mul_checked` (`#68`, singular CTM drops draw ops). Oversize canvas resize fails closed without reallocating and without clearing `tainted`.
  - **Checked Readback Arithmetic:** `getImageData(sx, sy, sw, sh)` validates `tainted == 0`, `sx, sy in [-1024, 1024]`, `sw, sh in [1, 1024]` BEFORE multiplying, THEN checks `sw * sh <= 65,536` (`256 KiB` RGBA). `toDataURL()` emits uncompressed 32-bit `data:image/bmp;base64,...` gated on `tainted == 0` AND `w * h <= 65,536` (`<= 360 KiB` output cap).

### 11.4 Track 4: Perf Wave 10 & Pre-Registered Side-by-Side Safari TTFR Benchmark

1. **Measured V15 Hotspots (`bench/browser/results.json`, pinned AMD EPYC Genoa):**
   - `legacy_html5_css4` parse + audit: `449 us` (vs `320 us` AML)
   - `aml_fresh_tiles` 720p tiled paint (15 tiles of 256x256): `223 us` (vs `98 us` single-buffer `aml_full`)
   - `cold_first_frame_us` Legacy: `577 us` (vs `191 us` AMLB)
2. **Planned Algorithmic Optimizations:**
   - **Legacy HTML/CSS Index-Cursor Fast Path (`legacy_html.aln`, `css_parse.aln`, `web_style.aln`):** Replace intermediate token substring slicing with direct `(src, pos, end)` index scans and fast ASCII tag/attr/decl dispatch.
   - **Single-Pass Tile-Strip Command Bucketing (`paint.aln` / `paint_band.aln`):** Pre-bin display items into the `5 x 3` (`15`) 256x256 tile buckets in one linear pass (`O(cmds + tiles + incidences)`) before tile rasterization so each tile processes only intersecting commands.
3. **Reproducible Perf Wave 10 Protocol (`n = 12` Balanced ABBA Interleaved Pairs):**
   - **Separated Parity vs Conformance Corpora:** `v15_parity` (V15-only HTML/CSS features requiring bit-exact RGBA SHA-256 + AST + hit parity BEFORE timing) vs `v16_extended` (validated separately against V16's conformance oracle).
   - **Balanced Counterbalanced Protocol:** Same fixed compiler binary for V15 baseline vs V16, pinned quiet AMD EPYC Genoa core (`taskset -c <core>`), **2 warmup rounds + `n = 12` balanced ABBA paired rounds** (`6` V15-first + `6` V16-first) on identical pinned inputs (cold first frame resets allocator/caches per trial; warmed throughput runs fixed iteration counts). Exact ties (`d_i == 0`) count as non-improvements.
   - **Exact Pass Predicate:** On sorted paired deltas `d_(1) <= ... <= d_(12)` (`d_i = t_v15[i] - t_v16[i]`), a target `T` is met iff BOTH `median(t_v16) < T` AND `d_(3) > 0` (`>= 10/12` strictly positive pairs; under independent symmetric sign null, exact one-sided binomial `p = 79/4096 = 0.0193`, two-sided `p = 0.0386`). Report median + IQR `[d_(3), d_(10)]`.
   - **Engineering Non-Regression Ratchet:** For unchanged benchmarks (`aml_parse`, `paint_full`, `dirty_tile`, `live_patch_e2e`), require `median(t_v16) <= 1.02 * median(t_v15)` (an engineering ratchet against matched V15 median, not a statistical equivalence proof).
   - **Targets:** `legacy_html5_css4 < 270 us` (`>= 1.65x`), `aml_fresh_tiles < 140 us` (`>= 1.60x`), `cold_first_frame_us` Legacy `< 400 us`. Diet Wave 6 Wasm compile/instantiate gains are reported separately from Perf Wave 10 native/Wasm parse+paint gains.
4. **Pre-Registered Side-by-Side Safari Time-To-First-Render (TTFR) Benchmark:**
   - **Separated Arms & Explicit Environment Pinning:**
     - **Arm A (Apple Silicon macOS Native vs Native):** **AlienBrowser Native ARM64 (`-O2` Cocoa/AppKit window)** vs **macOS `WKWebView` (WebKit)** on the exact same Apple Silicon macOS Enkaku RE worker (pinned macOS version, WebKit build, and DPR recorded in `bench/browser/results.json`).
     - **Arm B (iOS Simulator Mobile Safari `?v=16.0` Wasm32 vs Raw HTML in Mobile Safari -- Explicitly Labeled Simulator / Non-Device-Representative):** Excluded from any "beats Safari on iOS hardware" claim; measured strictly as Simulator telemetry for V15 vs V16 boot engineering.
   - **Unified `mach_absolute_time()` Clock Domain, Stale-Frame Immunity & Honest Observer Labeling:**
     - **Single Shared Clock Domain:** Both `t0` AND `t1` are recorded in **`mach_absolute_time()` ticks** converted to milliseconds via `mach_timebase_info()` (zero clock-domain mismatch!).
     - **Cold Launch `t0`:** `mach_absolute_time()` recorded **immediately BEFORE `posix_spawn` / process launch** (capturing fresh process startup + WebContent/XPC launch for `WKWebView` AND fresh binary exec + Cocoa window creation for AlienBrowser Native; cleared HTTP & Wasm caches).
     - **Warm Navigation `t0` + Stale-Frame Immunity:** Between consecutive warm trials, the harness navigates to `about:blank` and waits for `CGDisplayStream` to confirm a solid-white blank frame BEFORE recording `t0` (immediately before issuing navigation to the trial URL). Additionally, the local `127.0.0.1` server injects a unique per-trial solid color nonce badge (`trial_nonce_rgb` in a reserved `32x32` top-right corner box) into each trial's HTML!
     - **Single Shared External Observer (`t1`):** Both arms render into a dedicated `1280x720` macOS window observed by ONE external `CGDisplayStream` callback whose `displayTime` parameter is in `mach_absolute_time()` host ticks (labeled honestly as **"CGDisplayStream compositor frame-delivery timestamp (`mach_absolute_time`)"**). `t1` triggers ONLY on the first delivered frame displaying BOTH the exact current `trial_nonce_rgb` badge AND `>= 5%` non-background pixels + SSIM `>= 0.90` against the canonical reference capture (excluding the `32x32` nonce patch).
     - **Pre-Benchmark Harness Verification:** Before collecting confirmation runs, verify: (1) a deliberate stale-frame test (with old `trial_nonce_rgb`) is rejected, and (2) `t1 > t0` clock alignment holds with zero negative/wrapped intervals.
     - For Wasm32 critical-path single-font boot (`sans.ttf` first, `bold.ttf`/`mono.ttf` async post-first-paint), report **First Contentful Paint (single-font fallback)** AND **Fidelity-Complete Paint (all 3 fonts loaded)** separately.
   - **Pre-Registered Pairing Unit & Multi-Condition Decision Rule:**
     - Tuning uses a 2-page development set (`200-card` + article capture).
     - Final confirmation runs ONCE post-tuning on a **pre-registered 3-page held-out HTML5+CSS corpus** with **`n = 12` balanced ABBA pairs per (page x temperature condition)** (`3` held-out pages x `2` conditions = `6` independent cells of `12` pairs each).
     - **Pass Decision:** An arm meets its pre-registered win criterion for a temperature condition (Cold Launch OR Warm Navigation, evaluated separately!) iff **ALL 3 held-out pages** individually achieve `median(t_alien) < median(t_webkit)` AND `>= 10/12` paired runs strictly faster (`d_(3) > 0`; binomial tail reported under independent fair-sign symmetry assumption), publishing full medians, IQRs `[d_(3), d_(10)]`, and per-stage breakdowns regardless of outcome.

### 11.5 Track 5: Live Web Audio Playback (`?v=16.0`), Native Mobile V16 & Proof/Gate Plan

1. **Live Web Audio Playback (`?v=16.0` Shell -- Non-Core Host Integration, Closed by Stated Invariant + `test_browser_demo_race.mjs`):**
   - Requires `isTrusted` user click on shell Play button (rejects script-initiated `audio.play()`); caps concurrent active sources to `1`; lazily loads `alien_browser_media.wasm` (`0 B` cold fetch); decodes validated `i16` PCM via `browser_media_decode_audio_{json,pcm}` (`frames <= 3,840,000`, `rate in [8000, 96000]`, `channels in {1, 2}`); scales `clamp(sample / 32768.0, -1.0, 1.0)` (peak decoded `f32 <= 30.72 MB`).
   - Revalidates `(navSeq, playGen)` after EVERY async step (`mediaWasm` load, fetch, decode, `ctx.resume()`) and immediately before `source.start()`. Navigation stops any active source, disconnects nodes, and calls `ctx.close()`. Verified by a navigate-away-before-source-exists test in `test_browser_demo_race.mjs`.
2. **Native Zero-WebView Mobile V16 (`examples/alien_browser/mobile/` -- Non-Core Platform Integration, Closed by Enkaku iOS Simulator + Android 15 Smoke):**
   - Upgrade `examples/alien_browser/mobile/alien_browser_mobile.aln` + add `smoke_v16.c` (`build/alien-touch --release --aot-only --a11y-strict`, zero ambient caps, zero network requests). Size ratchets on direct AOT outputs: iOS `arm64` Mach-O `< 40,960 B` (`<= 15,360 B` gz9), Android `AArch64` ELF64 `< 46,080 B` (`<= 16,384 B` gz9), `lint-a11y = 0`.
3. **Formal Verification Plan (`683` Public / `704` Total Lean 4.36.0 `0 sorry` Proofs):**
   - **Layer A -- 8 New Extracted Scalar Contracts (`lib/browser/verify_sec.aln`, `#66..#73`, total `73` extracted, zero vacuous pass-through flags):**
     - `#66 sec-css-grid-v16-ok`: enforces `cols in [1, 64]`, `rows in [1, 256]`, `cols * rows <= 2048`, `repeat-n in [1, 64]`, `col-start in [1, cols]`, `col-span in [1, 64]`, `col-start + col-span - 1 <= cols`, `row-start in [1, rows]`, `row-span in [1, 64]`, `row-start + row-span - 1 <= rows`, `gap in [0, 256]`, `grid-depth in [0, 4]`.
     - `#67 sec-scroll-container-ok`: enforces `containers in [0, 64]`, `client-w, client-h in [0, 8192]`, `content-w, content-h in [0, 65536]`, `sx in [0, max(0, content-w - client-w)]`, `sy in [0, max(0, content-h - client-h)]`.
     - `#68 sec-css-transform-ok`: runs on the **final composed node-to-viewport CSS-space matrix** `(op-count, a, b, c, d, tx-q16, ty-q16)` enforcing `op-count in [0, 8]`, `|a|, |b|, |c|, |d| <= 524288`, `|tx-q16|, |ty-q16| <= 34359738368` (`2^35` = `+/- 524,288` CSS px, safe range checks, never `abs(INT64_MIN)`), and computing `det-raw = a * d - b * c` checking `|det-raw| >= 16777216` (`256 * 65536`). Intermediate composition steps in `mat_mul_checked` enforce ONLY the coefficient/translation overflow bounds (`|a..d| <= 524288`, `|tx_q16|, |ty_q16| <= 34359738368`), NOT the determinant floor (so `scale(0.0078125) scale(8)` with intermediate `det_raw = 262,144` and final `det_raw = 16,777,216` is admitted uniformly across runtime, `#68`, and Layer B!).
     - `#69 sec-css-filter-ok`: enforces `op-count in [0, 4]`, `blur-r in [0, 8]`, `gray-pct in [0, 100]`, `bright-pct in [0, 400]`, `contrast-pct in [0, 400]`, `layer-px in [0, 524288]`, `frame-filter-px in [0, 2097152]`.
     - `#70 sec-js-promise-v16-ok`: enforces `live-promises in [0, 128]`, `pending-promises in [0, 64]`, `turn-promises in [0, 64]`, `reactions in [0, 16]`, `waves in [0, 16]`, `queue-len in [0, 64]`, `combinator-arity in [0, 32]`, `raf-queue in [0, 8]`.
     - `#71 sec-js-json-ok`: enforces `depth in [0, 32]`, `in-bytes in [0, 262144]`, `out-bytes in [0, 262144]`, `nodes in [0, 8192]`.
     - `#72 sec-dom-mutate-v16-ok`: enforces `total-nodes in [0, 4096]`, `parent-depth in [0, 64]`, `subtree-height in [0, 64]`, `parent-depth + 1 + subtree-height <= 64`, `turn-muts in [0, 256]`, `tag-id in [1, 41]`, `attr-cnt in [0, 32]`, `is-url-attr in {0, 1}`, conditional scheme gate `(is-url-attr == 0 && scheme-id == 0) || (is-url-attr == 1 && scheme-id in [1, 4])` (`1=http, 2=https, 3=mailto, 4=safe-relative`), `is-anc == 0`.
     - `#73 sec-canvas2d-v16-ok`: enforces `canvas-cnt in [0, 8]`, `w in [1, 1024]`, `h in [1, 1024]`, `w * h <= 262144`, `total-px in [0, 2097152]`, `ops in [0, 1024]`, `raster-px in [0, 4194304]`, `path-segs in [0, 4096]`, `save-depth in [0, 16]`, `line-w-q4 in [8, 1024]`, AND readback gate `(is-read == 0) || (tainted == 0)`.
   - **Layer B -- 64 New Structural Lean 4.36.0 Theorems (`lib/browser/verify_sec_theorems.lean`, `#547..#610`, `Init`-only, `{propext, Classical.choice, Quot.sound}`):**
     - **CSS V16 Grid & Inner Scroll (`#547..#560`, 14 public):** `cols * rows <= 2048` occupancy allocation bound, `auto-fit`/`auto-fill` positive denominator & finiteness, inner scroll-container clamping, preflight retry idempotency, **overflow-free 2-limb `norm2_128` pre-commit per-step AND aggregate multi-scroller+root non-overshoot (`||agg_total|| <= ||input_delta||`) for all `|dx|, |dy| <= 65,536`**, monotonic `node_uid` eviction, scrolled-marker clip containment & §10.2 occlusion preservation.
     - **Unified CSS-Space Transform, Clip-Chain & Dual-Channel Nested Filter Safety (`#561..#576`, 16 public):** Per-step checked Q16 `mat_mul_checked` & exact raw-determinant `M_inv_exact` `i64` overflow freedom (`|a * tx_q16| <= 2^54`, `|d * dx| <= 2^55 < 2^62`), `|det_raw| >= 16,777,216` invertibility & singular-subtree suppression, exact corner-derived conservative AABB containment for `M_inv_exact`, `clip_chain > 16` fail-closed subtree suppression, viewport-scaled reserve-before-emit + incomplete-frame ineligibility proving `hit(ix, iy, B) ==> (ix, iy) in admitted_raster_support(B) intersect clip_chain(B)`, isolated offscreen filter backdrop non-mutation, bottom-up device-pixel extent propagation through unfiltered wrappers & padded working-buffer viewport-edge blur closure, `L.a_occ >= L.a_vis` maintained across overlapping translucent descendants & nested layers, and composable any-non-`none` filter suppression on interactive targets/ancestors.
     - **JS V16 Promise, Uniform Transactional Rollback, rAF Headroom, Prototype & DOM Safety (`#577..#596`, 20 public):** Microtask wave/queue termination & transitive-reachability reclamation (`reachable(pid) ==> pid in promises`, explicitly including `JPromise -> PromiseSlot -> stored outcome` edges), `Promise.all` exact-order & fail-fast monotonicity, uniform staged commit/rollback + terminal-failure BFS dependent rejection (DOM + promises + canvases/taint + fetches + exactly-once `last_out_pending` busy lock) + `in_flight_fetches <= rem_ids` headroom invariance across ALL transitions including `rAF` and terminal failure, VM flat-map prototype immutability across all object operations + hardened `JSON` depth/node/output bounds, 41-tag + positive-attribute-allowlist + `sec_url` sink coverage + `parent_depth + 1 + subtree_height <= 64` acyclic tree preservation, and **universal default-action eligibility (canonical 5-point non-pointer occlusion rule + fail-closed submitter-less form rule + restricted `<label for>` forwarding)**.
     - **`<canvas>` 2D Bounds & Complete-Snapshot Coupled-Provenance Taint Non-Exfiltration (`#597..#610`, 14 public):** `w * h * 4 <= 1,048,576`, `total_canvas_px * 4 <= 8,388,608`, and `getImageData` checked `sw * sh <= 65,536` overflow freedom, per-turn `canvas_raster_px <= 4,194,304` & `path_segs <= 4,096` termination, coupled-snapshot transitive taint monotonicity (`dst.tainted' = dst.tainted || src.tainted || src_origin != doc_origin || src_opaque`, invariant under `clearRect`/resize/`restore`), readback non-exfiltration (`tainted == 1 ==> readback == Err`) under the stated trusted-compositor boundary, and **explicit `browser_web_fence_realm_incarnation` reset fence + lexicographic `(nav_seq, realm_incarnation, state_turn_id)` atomic watermark advance & complete-snapshot retirement + per-content `canvas_gen` exact 6-field freshness acceptance**.
   - **Explicit Runtime-to-Model Refinement Scope:** Layer A contracts execute directly on the live Alien runtime paths and are verified via `--verify-native` and Lean 4 `--verify`; Layer B proves transition/arithmetic/isolation invariants over the exact scalar & state-machine models; Gate 21 tests runtime rejection paths, boundary inputs, and cross-profile handoffs against the shipped Wasm32 & native binaries.
   - **Combined Lean 4 Inventory (`[LEAN-INVENTORY]`):** `73` extracted + `610` public (`631` total in `verify_sec_theorems.lean`) = **`683` public / `704` total `0 sorry` theorems** (`+72` public over V15's `611 / 632`).
4. **Gate 21 (`tests/browser/run_browser_tests.aln`):**
   - Diet Wave 6 cold ratchet (`alien_browser_web.wasm < 524,288 B` gz9 AND `< 1,400,000 B` raw, `0` imports across all 6 profiles, exact-module-ID denylist over all 24 banned modules, exhaustive `0x0000..0x10FFFF` Unicode code-point script parity including surrogates `0xD800..0xDFFF` + IDNA/UTS#39 `sec-url-parse` differential parity).
   - Unified CSS V16 matrix (testing features individually AND in combination): 2D Grid `repeat(auto-fit/auto-fill, minmax(...))` (interior + trailing empty track collapse) + `cols * rows <= 2048` + exhausted items dropped from paint & hit; inner scroll (`browser_web_scroll_at_rgba` extreme `dx`/`dy` & `> 4K` viewport rejection, **max diagonal `dx = dy = 65,536` under `rotate(45deg) scale(8)` zero-overflow**, **partially clamped rotated non-uniform `scale(0.5, 2) rotate(30deg)` + two-scroller `(1, 1)` chained-displacement test + root-left-boundary `(3, 3)` clamped-root test asserting committed `norm2_128(agg_total) <= norm2_128(input)` + stale `expected_frame_id` against a same-key replacement frame refusing delta + same-size `dark_flags` media toggle mismatch refusing input delta (leaving offsets unchanged when range persists, and re-clamping cleanly when the replacement layout shrinks the scroll range)**, undersized `out_buf` zero-mutation retry idempotency, `scale(2)` `dy = -1` zero-overshoot & sub-pixel chaining, `scale(0.5)` clamp-boundary `dy = 1` aggregate displacement `<= 1.0`, foreign overlay blocks scroll, `node_uid` eviction, scrolled-out link non-clickable, foreign overlay over scrolled-in link blocked, 40k-CSS-px article scrolled to bottom at DPR 1, 2, 3 + 40k-CSS-px scrolled box with `scaleY(8)` staying visible & interactive + extreme `> 524,288` px deterministic suppression + inner scroller at `sy = 60,000` + `scale(3)` at DPR 3); sticky inside transformed/scrolled container; full-subtree checked-step 2D transform (`scale(8)` x 8 overflow suppression, `scale(0)` suppression, intermediate-below-threshold `scale(0.0078125) scale(8)` admitted with final `det_raw == 16,777,216`, exact `M_inv_exact` floor hit on `a=65537, d=-256`, `> 16` nested clips fail-closed suppression, rotated ancestor clip, transformed overlay exact occlusion); viewport-scaled raster budget (`>= 6` nested full-viewport backgrounds at `1280x720` DPR 3 remain interactive + zero incomplete frames across 100-page corpus at DPR 1/2/3) AND multi-primitive single-box exhaustion on BOTH pixel budget AND stream-op capacity (remaining raster budget with exhausted `MAX-STREAM-OPS` inside a multi-op box reserved atomically, leaving zero partial box pixels and zero hit marker, rendering incomplete frames non-interactive); isolated offscreen `filter: brightness(0)` transparent overlay preserves backdrop + two overlapping `alpha = 128` descendants inside a `brightness(100%)`-only layer verifying `a_occ >= 192` + **color-only (`brightness(110%)`) grandparent wrapping an intervening unfiltered `overflow: visible` wrapper around a `blur(6px)` grandchild + offscreen source element just outside viewport edge (asserting it contributes pixels to the intermediate filter buffer & onscreen blur halo while gaining ZERO offscreen hit support) + many overlapping offscreen sources sharing a small filter buffer charged per scanned domain against `frame_raster_budget` + nested two-layer blur where inner filtered layer has zero onscreen output alone but outer blur pulls it onscreen (checking both visual halo & `a_occ` occlusion)** + overflowing `overflow: visible` child and consecutive `blur(6px) blur(6px)` near viewport edge at DPR 2 + clickable candidate behind nested filtered layers + bordered `overflow: hidden` element with color filter & blur preserving own border visual+occlusion coverage + direct-vs-identity-filter extent parity for BOTH an onscreen element AND a wholly offscreen box whose overhanging outset `box-shadow` reaches onscreen (asserting nonempty visible shadow on both paths) + nested filter layers with equal inner and outer clip geometry verifying ordered suffix clip ownership on visual and occlusion alpha + identity filter `brightness(100%)` suppressing target clicks + clickable ancestor with filtered child conservatively occluded as foreign + chained `brightness(80%) brightness(80%)` and ancestor filters suppress target clicks + `> 2M px` filter budget skips deterministically; discrete `border-radius` clips both paint & hit corners; `@media`/`@supports` + nested `var()` fallback & cycle rejection.
   - JS V16 & Canvas 2D matrix: V15 host without `v16_promises` preserves V15 semantics; V16 host with `v16_promises: true` verifies live `fetch(url).then(r => r.json()).then(d => el.textContent = d.v)` continuation, uniform transactional rollback across `settle`/`event`/`raf` (rolling back DOM + canvas pixels/taint + uncommitted chained fetches while releasing `in_flight_fetches`, cancelling all dependent `.then`/combinator/`async` promises via non-guest BFS, and enforcing `last_out_pending` `-3` busy lock until `read_last_out`), undersized-output exactly-once `read_last_out` replay on BOTH success and terminal failure envelopes, PID retained solely by a suspended continuation AND an inner settled PID retained solely inside a reachable outer settled promise's stored outcome surviving sweep (then reclaimed once that last reference drops) + unreachable settled PID reclamation + expired-PID fail-closed `TypeError`, `Promise.all`/`race`/`.finally`, strict-whitelist `async`/`await` (accepted forms + `SyntaxError` in `if`, `catch`, loops, `try/finally`, and sub-expressions), destructuring/spread/array helpers, hardened `JSON` (`depth > 32`, circular `stringify`, `__proto__` stripped across all object ops while `"constructor"` stays inert data), 41-tag `createElement` + positive per-tag attribute allowlist + conditional `is-url-attr` scheme check + `parent_depth + 1 + subtree_height <= 64` + detached-node cap + `isTrusted == false` synthetic refusal + **indirect activation defense (`<label for>` targeting filtered submit button, partially occluded button with only 1 corner pixel exposed AND downscaled/transformed control aliasing 5 sample points onto 1 single visible device pixel both denied on keyboard `Enter`, submitter-less form with occluded input + script `focus()` + trusted `Enter` denied, and implicit `Enter` submit denied BOTH when submitter is occluded/filtered AND when focused input is occluded/filtered with an eligible submitter!)**, `browser_js_raf_v16_json` idle zero-mint + headroom refusal + snapshot-before-run, `<canvas>` 2D draw + `canvas_raster_px` cap + checked `getImageData` overflow rejection + same-origin readback success vs cross-origin & canvas-to-canvas transitive irreversible taint + pending-`<img>` no-op + `canvas://` rejection + **explicit `browser_web_fence_realm_incarnation` rejecting old-incarnation turns/bitmaps BEFORE any new-incarnation snapshot arrives + same-incarnation `10 -> 12 -> 11` rollback rejection + draw-only turn incrementing `canvas_gen` & accepted + delayed upload to unchanged-metadata canvas + skipped-turn removal/resize complete-snapshot retirement + skipped-draw-snapshot recovery via `missing_canvases` (testing BOTH: renderer-local render after turn 11 commits before snapshot 12 arrives reflects only accepted turn-10 state, AND host-fenced presentation reconciles snapshot 12 before rendering OR scrolling (`browser_render_web_rgba`, `browser_web_scroll_rgba`, and `browser_web_scroll_at_rgba`) so turn 10's invalidated bitmap is NEVER displayed post-reconciliation while `missing_canvases` recovers turn 11's bitmap) + old-generation bitmap rejection AFTER invalidation and BEFORE replacement arrives**.
   - Scale-up targets: **`1,160+`** security assertions (`-O2` and `-O1 --check-contracts`), **`12.0M`** fuzz trials, **`100`** real-world offline corpus pages, and **21/21** unified verification gates (`--require-lean`).
