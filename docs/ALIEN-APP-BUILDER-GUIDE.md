# Alien App Builder Guide

> **Start here if you want to build real applications in Alien** across Web, Mobile (`AlienTouch` iOS/Android), Web PWA, Native Desktop, and AlienOS.
> **Core Framework:** [AlienMVC User Guide](ALIEN-MVC-GUIDE.md) · [Universal AlienMVC Design](ALIEN-MVC-UNIVERSAL-DESIGN.md) · [Flagship 4-Platform Sample (`examples/alienpic/mvc/`)](../examples/alienpic/mvc/README.md)

---

## 1. The Mental Model: One App Architecture, Target-Native Engines

Alien lets you write an entire application stack in one language with zero external runtime dependencies, compiling straight to native x86-64, AArch64, Apple/Android libraries, WebAssembly, and AlienOS microkernel domains.

Rather than forcing every platform through a lowest-common-denominator runtime abstraction, Alien separates **application architecture** from **target-native rendering and transport**:

- **Application layer (recommended default):** **[Universal AlienMVC (`exp.mvc`)](ALIEN-MVC-GUIDE.md)** + **[AlienDB (`exp.db`, AQL/MVCC)](ALIEN-DB-GUIDE.md)**. You define your schemas, validation `Changeset`s, strong-parameter allowlists, canonical routes, capability-explicit effects, and live sync deltas **once** in pure `--caps none --strict-types` Alien.
- **Target-native engines (compiled cleanly at macro/build time with zero abstraction tax):**
  - **Web servers & document sites:** [AlienWeb (`exp.web`)](ALIEN-WEB-GUIDE.md) (`SafeHtmlBuilder` SSR, CSRF/AEAD sessions, HTTP/1.1/2/3, SSE live views, optional [AlienBrowser AML](ALIEN-BROWSER-DESIGN.md) dual-serve).
  - **iOS, Android & Web PWAs:** [AlienTouch (`exp.touch`)](EXP-TOUCH.md) and [Alien-UI](ALIEN-UI-DESIGN.md) (`AM_PROFILE_UI_V1` native UIKit/SwiftUI, Android Views/Compose, and freestanding `<= 48 KiB` gzip Wasm).
  - **Native Desktop:** [`exp.mvc.desktop`](../lib/exp/mvc/desktop.aln) (single authoritative local `DiskDb` + [`exp.mvc.display`](../lib/exp/mvc/display.aln) RGBA/PNG rasterizer) and freestanding C11 [`ext/touch/desktop/`](../ext/touch/desktop/am_desktop_host.h).
  - **Capability-isolated OS apps:** [AlienOS (`exp.os`)](ALIEN-OS-API.md) via [`exp.mvc.os`](../lib/exp/mvc/os.aln) (disjoint untrusted `app` + `compositor` domains, `FileCap` CAS persistence, zero-copy `os-send-move` frames).
  - **Optional analytics & AI:** [AlienDW (`exp.dw`, AQL columnar lakehouse)](ALIEN-DW-GUIDE.md) and [Alien-ML (`exp.ml`)](ML-GUIDE.md).

---

## 2. Target Selection Matrix: What Should I Use?

| What You Are Building | Recommended Stack | View Layer | Storage / Sync | Start Reading |
|---|---|---|---|---|
| **Web app, dashboard, SaaS, REST API** | **AlienMVC** (`exp.mvc`) on AlienWeb + ACR | `exp.mvc.view/defview` (`SafeHtmlBuilder` SSR + CSRF forms + SSE `StreamBroker`) | Embedded/distributed **AlienDB** (`MvcRepo`, AQL / `DiskDb`) | [AlienMVC Guide](ALIEN-MVC-GUIDE.md) · [AlienWeb Guide](ALIEN-WEB-GUIDE.md) |
| **Native iOS / Android app or offline Web PWA** | **AlienMVC** (`exp.mvc.{core,changeset,schema,universal,sync}`) + **AlienTouch** (`exp.touch`) | `exp.mvc.universal/defui-view` -> `VNode` (`AM_PROFILE_UI_V1` UIKit / Android Views / `am_vm.wasm`) | Local AlienDB (AOT/Wasm) or `alien-mvc gen touch-schema` projection (`.ambc`) + `mvc-delta-v1` SSE sync | [AlienMVC Guide §9](ALIEN-MVC-GUIDE.md#9-universal-alienmvc-alientouch-web-pwa-native-desktop--alienos) · [AlienTouch Guide](EXP-TOUCH.md) · [Alien-UI Design](ALIEN-UI-DESIGN.md) |
| **Offline-first Native Desktop app (Linux/macOS)** | **AlienMVC** (`exp.mvc.desktop` + `exp.mvc.display`) or C11 `ext/touch/desktop/` | `defui-view` -> validated `DisplayList` RGBA/PNG (or C11 `AMBP v1` host) | Single authoritative local `DiskDb` (`DurableTier2Sync`, reserved sync table `65500`) + `SyncOutbox` | [AlienMVC Guide §9.4](ALIEN-MVC-GUIDE.md#94-native-desktop-expmvcdesktop--exttouchdesktop) |
| **Capability-isolated AlienOS GUI or CLI app** | **AlienMVC** (`exp.mvc.os`) on **AlienOS** (`exp.os`) | `defui-view` -> compact `CompactDisplayFrame` (`<= 3,900 B`) -> separate `compositor` domain | Scoped `/app` `FileCap` CAS persistence (`<= 65,536 B`) + `SyncDelta` | [AlienMVC Guide §9.5](ALIEN-MVC-GUIDE.md#95-alienos-capability-isolated-domains-expmvcos) · [AlienOS App API](ALIEN-OS-API.md) |
| **Multi-platform app sharing one DB & sync protocol** | **Universal AlienMVC** across all 4 targets above | `defview` for Web SSR + `defui-view` for AlienTouch, Desktop, AlienOS | Shared `schema.aln` + `store.aln` (AlienDB) + `SyncBroker` (`mvc-delta-v1`) | [Universal AlienPic Sample](../examples/alienpic/mvc/README.md) · [Universal Design](ALIEN-MVC-UNIVERSAL-DESIGN.md) |
| **Custom low-level HTTP/RPC server or protocol** | **AlienWeb** (`exp.web`) directly without MVC macros | `exp.web.html` / `ALNR v1` RPC / `exp.web.aml` | Direct `exp.db.store` / `exp.db.storage` (AQL) | [AlienWeb Guide](ALIEN-WEB-GUIDE.md) · [AlienDB Guide](ALIEN-DB-GUIDE.md) |

---

## 3. Build Your First App in 5 Minutes

### Step 1: Scaffold with `alien-mvc`

```bash
# Build the toolchain once:
make compiler tools

# Create a full-stack AlienMVC project (or --template web-api for JSON APIs):
./build/alien-mvc new my_app
cd my_app

# Generate models, migrations, scaffolds, or standalone .ambc AlienTouch projections:
../build/alien-mvc gen model Photo title:str caption:str likes:i64 --table-id 10 > photo_model.aln
../build/alien-mvc gen migration create_photos --version 1 > m001_photos.aln
../build/alien-mvc gen touch-schema Photo title:str caption:str likes:i64 --table-id 10 > photo_touch.aln
```

### Step 2: Structure a Multi-Platform App Around One Shared Core

Follow the exact four-layer layout proven in [`examples/alienpic/mvc/`](../examples/alienpic/mvc/README.md):

1. **Shared pure domain core (`--caps none --strict-types`, zero `exp.web.*` / `acr_*` imports):**
   - Schemas & `TableSchema`s (`exp.db.types`), strong-parameter allowlists (`exp.mvc.schema/mvc__permit`), `Changeset` validators (`exp.mvc.changeset`), and `:expose`-only JSON serializers.
   - Canonical cross-platform routes (`exp.mvc.universal/UniversalRoute` using `LitSeg` / `ParamStr` / `ParamI64` bounded to `[0, 2^52 - 1]`).
   - Authoritative set-state sync deltas (`exp.mvc.sync/SyncDelta` using `'put | 'delete | 'set-state`; never `'toggle`).
   - Shared interactive views (`exp.mvc.universal/defui-view` lowering to `exp.touch.ui/VNode`).
2. **Shared AlienDB store (`--caps none --strict-types` over `exp.db.store`):**
   - One checked mutation path enforcing in-transaction authorization (`can-mutate?`), `(actor-id, idem-key, body-hash)` deduplication, `Changeset` validation, FK existence, unique keys, and `row-ver` CAS.
   - Idempotent `apply-sync-delta` and compact versioned JSON snapshot/hydrate (`schema_ver = 1`).
3. **Target shells (thin, zero duplicated domain rules):**
   - **Web (`--acr --strict-types`)**: `exp.mvc.view/defview` HTML SSR + CSRF forms + `exp.mvc.app` + `exp.mvc.sync_broker` (`mvc-delta-v1` SSE with session `sid` or Bearer `"jwt:" + jti` grants).
   - **AlienTouch (iOS/Android/Web PWA)**: direct AOT/Wasm import of the pure core (or `gen touch-schema` for `.ambc`), `AM_PROFILE_UI_V1` layout, deep-link routing, and `SyncCursor`.
   - **Native Desktop**: `exp.mvc.desktop` over one authoritative `DiskDb` (`disk-db-open-mode` + atomic multi-table `disk-db-exec-txn-checked` with reserved sync table `65500`) + `exp.mvc.display` RGBA/PNG rendering (or freestanding C11 `ext/touch/desktop/`).
   - **AlienOS**: `exp.mvc.os` running untrusted `app` (`rights = 3` R|W on `/app`, send-only `TxCap`) and `compositor` (recv-only `RxCap`, zero VFS) in **disjoint `os-run` invocations** with `FileCap` CAS persistence and zero-copy `os-send-move` frames.

---

## 4. Flagship Multi-Platform Reference: Universal AlienPic

[`examples/alienpic/mvc/`](../examples/alienpic/mvc/README.md) runs **AlienPic** across **Web, AlienTouch, Native Desktop, and AlienOS** using the exact same [`alienpic_schema.aln`](../examples/alienpic/mvc/alienpic_schema.aln) and [`alienpic_store.aln`](../examples/alienpic/mvc/alienpic_store.aln) (AlienDB):

```bash
# 1. Web SSR (SafeHtml XSS-safe) + AlienDB + SyncBroker (mvc-delta-v1 Bearer Case-C replay):
./build/alien --lib-dir lib --acr --strict-types --call main --file examples/alienpic/mvc/web_app.aln --out-elf /tmp/ap_web && /tmp/ap_web

# 2. AlienTouch (AM_PROFILE_UI_V1 layout + deep-link route + SyncCursor + read-only cap mask):
./build/alien --lib-dir lib --strict-types --call main --file examples/alienpic/mvc/touch_app.aln --out-elf /tmp/ap_touch && /tmp/ap_touch

# 3. Native Desktop (single authoritative DiskDb tbl 10..14+65500 + DisplayList click/pixel-diff + PNG):
./build/alien --lib-dir lib --strict-types --call main --file examples/alienpic/mvc/desktop_app.aln --out-elf /tmp/ap_desk && /tmp/ap_desk

# 4. AlienOS (2-domain isolation proof + FileCap CAS AlienDB + IPC compositor paint + click round-trip):
./build/alien --lib-dir lib --call main --file examples/alienpic/mvc/alienos_app.aln --out-elf /tmp/ap_os && /tmp/ap_os

# 5. Full 4-Platform Sync & Parity E2E (Web -> mvc-delta-v1 SSE & snapshot -> Touch, Desktop, AlienOS):
./build/alien --lib-dir lib --call main --file examples/alienpic/mvc/test_universal_alienpic.aln --out-elf /tmp/ap_e2e && /tmp/ap_e2e
```

For the pure `.ambc` 10,000-photo interactive iOS/Android/PWA reference and zero-server Wasm IDE, see [`examples/alienpic/README.md`](../examples/alienpic/README.md) and [`examples/alienpic/playground/README.md`](../examples/alienpic/playground/README.md).

---

## 5. Adding Analytics (AlienDW) and ML (Alien-ML)

Because every Alien subsystem compiles in the same binary and speaks typed Alien structs:

- **OLAP / Product Analytics:** Stream domain events from AlienDB into **[AlienDW (`exp.dw`)](ALIEN-DW-GUIDE.md)** columnar `ALNDW1` packs queried via typed **AQL (AlienQL)** plans.
- **Ranking, Embeddings & Local Models:** Combine AlienDB's native HNSW vector index (`exp.db.vector`) with **[Alien-ML (`exp.ml`)](ML-GUIDE.md)** for inference, training, and real-time feed re-ranking (demonstrated end-to-end in the [AlienPic Wasm Playground](ALIENPIC-PLAYGROUND-DESIGN.md)).

---

## 6. Testing, Security & Formal Verification Gates

Every AlienMVC application inherits the same fast, deterministic verification ladder:

```bash
# Run the full 34-check AlienMVC + Universal + 4-Platform AlienPic test suite:
make test-mvc

# Kernel-check all 143 Lean 4.36.0 safety theorems (M1-M8, 0 sorry, Init-only):
make verify-mvc

# Verify formatting, Wave R0 size caps, and documentation links:
./build/alien-test --only 0
./build/alien-fmt --check lib/exp/mvc/*.aln examples/alienpic/mvc/*.aln
./build/alien-run --lib-dir lib tools/scripts/sync-doc-links.aln --check
```

---

## 7. Where to Go Next

- **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**: full API walkthrough for schemas, models, views, routing, security, live streams, jobs, universal sync, Desktop, and AlienOS.
- **[Universal AlienMVC Design Spec](ALIEN-MVC-UNIVERSAL-DESIGN.md)**: normative wire contracts, capability translation, 3-state `SyncCursor`, C11 4-phase commit protocol, and threat model.
- **[AlienWeb User Guide](ALIEN-WEB-GUIDE.md)**: underlying HTTP/1.1/2/3, TLS 1.3, `SafeHtml`, and `ALNR` RPC primitives.
- **[AlienDB User Guide](ALIEN-DB-GUIDE.md)**: embedded MVCC, `DiskDb` durability, AQL queries, HNSW vectors, BM25 FTS, and Raft replication.
- **[AlienTouch UI Engine](EXP-TOUCH.md)** & **[Alien-UI Design](ALIEN-UI-DESIGN.md)**: iOS UIKit/SwiftUI, Android Views/Compose, Web Wasm, and `.ambc` hot reload.
- **[AlienOS App API](ALIEN-OS-API.md)** & **[AlienOS Design](ALIEN-OS-DESIGN.md)**: capability-injected `OsProg` apps, microkernel manifests, and hardware isolation.
- **[AlienBrowser Design](ALIEN-BROWSER-DESIGN.md)**: multi-domain browser, AML dual-serve, and validated `DisplayList` compositor.
