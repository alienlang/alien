# Universal AlienPic (`examples/alienpic/mvc/`)

A multi-platform reference application demonstrating **Universal AlienMVC** sharing **one pure domain schema (`alienpic_schema.aln`)** and **one checked AlienDB store (`alienpic_store.aln`)** across four execution targets while leaving `examples/alienpic/alienpic.aln`, `examples/alienpic/assets/`, and `examples/alienpic/playground/` untouched.

## Architecture

- **`alienpic_schema.aln`** (`--caps none --strict-types`): shared `Photo` (tbl 10), `Comment` (tbl 11), `LikeRecord` (tbl 12), `FollowRecord` (tbl 13), and `IdemEntry` (tbl 14) schemas, `Changeset` validators, strong-parameter allowlists, `:expose` JSON codecs, canonical `UniversalRoute` table, authoritative set-state `SyncDelta` codecs, and shared `defui-view` screens over the 6 Alien Worlds and 12 Creators (referencing `examples/alienpic/assets/photo_0..23.jpg` and `avatar_0..11.jpg` read-only).
- **`alienpic_store.aln`** (`--caps none --strict-types`): single checked AlienDB (`exp.db.store`) mutation and query layer enforcing in-transaction authorization, `(actor-id, idem-key, body-hash)` deduplication, `Changeset` validation, FK existence, unique composite keys, `row-ver` CAS, authoritative `SyncDelta` apply, and compact versioned JSON snapshot/hydrate (`schema_ver = 1`, `< 8 KiB` for 24 photos).
- **`web_app.aln`** (`--acr --strict-types`): Web SSR (`SafeHtmlBuilder`, XSS-safe) + CSRF-bound forms + REST JSON + `SyncBroker` (`mvc-delta-v1` Bearer/session SSE).
- **`touch_app.aln`** (`--strict-types`): AlienTouch & Web PWA client driving `AM_PROFILE_UI_V1` layout, deep-link routing, read-only-safe capability translation, and `SyncCursor`.
- **`desktop_app.aln`** (`--strict-types`): Offline-first Native Desktop host over ONE authoritative `DiskDb` (tables `10..14` + Desktop reserved sync table `65500`) + `exp.mvc.display` RGBA/PNG rendering and click hit-testing.
- **`alienos_app.aln`**: Capability-isolated 2-domain AlienOS app (`app` with `rights = 3` R|W on `/app` + send-only `TxCap`; separate `compositor` `os-run` with recv-only `RxCap` and zero VFS caps) persisting AlienDB via `FileCap` CAS and submitting renderable `CompactDisplayFrame` frames via zero-copy `os-send-move`.
- **`test_universal_alienpic.aln`**: 4-platform end-to-end parity and sync suite proving Web, AlienTouch, Desktop, and AlienOS converge onto identical AlienDB rows via `mvc-delta-v1` SSE frames and versioned snapshots.

## Run All Four Targets

```sh
./build/alien --lib-dir lib --acr --strict-types --call main --file examples/alienpic/mvc/web_app.aln --out-elf /tmp/ap_web && /tmp/ap_web
./build/alien --lib-dir lib --strict-types --call main --file examples/alienpic/mvc/touch_app.aln --out-elf /tmp/ap_mob && /tmp/ap_mob
./build/alien --lib-dir lib --strict-types --call main --file examples/alienpic/mvc/desktop_app.aln --out-elf /tmp/ap_desk && /tmp/ap_desk
./build/alien --lib-dir lib --call main --file examples/alienpic/mvc/alienos_app.aln --out-elf /tmp/ap_os && /tmp/ap_os
./build/alien --lib-dir lib --call main --file examples/alienpic/mvc/test_universal_alienpic.aln --out-elf /tmp/ap_e2e && /tmp/ap_e2e
```

See also: [Alien App Builder Guide](../../../docs/ALIEN-APP-BUILDER-GUIDE.md) · [AlienMVC Guide](../../../docs/ALIEN-MVC-GUIDE.md) · [Universal AlienMVC Design](../../../docs/ALIEN-MVC-UNIVERSAL-DESIGN.md).
