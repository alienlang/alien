# AlienOS Embedded Modularity Targets (T0 and T1)

Standalone pure `--caps none` embedded targets and automated modularity verification for AlienFS and Proven Access, implementing Section 2, Section 6.2, and Section 7.1 item 4 of [`docs/designs/os/alien-fs-proven-access-design.md`](../../../docs/designs/os/alien-fs-proven-access-design.md).

## 6 Deployable Profiles and Strict Import Boundaries

Lower tiers never transitively import higher tiers. Every profile boundary is enforced by recursive `parse-lisp` import-closure checks and negative forbidden-import probes in [`tests/os/fs/run_os_fs_modularity_test.aln`](../../../tests/os/fs/run_os_fs_modularity_test.aln).

- **T0 (`embedded-min`)**: [`embedded_min.aln`](embedded_min.aln)
  - Direct imports: `os_sys` and `os_access` only (transitive closure: `os_access`, `os_sys`, `result`, `str`).
  - Excluded (0 B transitive): `os_access_cert`, `os_access_profiles`, `os_fs_*`, `os_net*`, `os_vfs*`, `os_ref*`, `os_ui*`, `browser*`, `touch*`, `raster*`, `db*`, `web*`, `crypto*`, `acr*`, and `!actors`.
  - Exercises static `CapRecord` literals against `os-acc-chain-alive`, `os-acc-hwm-next`, `os-acc-entry-visible-core`, and `os-acc-fs-allowed-core`, plus `os_sys` ABI helpers and a minimal pure `OsDriver` `os-trap` / `os-drain` dispatch, so `os_sys` and `os_access` are live and verified at runtime.
- **T1 (`embedded-io`)**: [`embedded_io.aln`](embedded_io.aln)
  - Direct imports: `result`, `os_sys`, `os_access`, `os_access_profiles`, `os_fs_wire`, `os_fs_log`, `os_fs_store`, `os_fs_core` (0 B of `os_access_cert`, `os_fs_query`, `os_fs_sync`, `os_fs_crypto`, `os_fs_service`, `os_fs_compat`, `os_net*`, `os_vfs*`, `os_ref*`, `os_ui*`, `browser*`, `touch*`, `raster*`, `db*`, `web*`, `crypto*`, `acr*`, or `!actors`).
  - Exercises boot policy validation via `os_access_profiles` (`os-prof-alienpic-spaces-t1`, `os-prof-validate-profile`, and `make-spacepolicy`), a 128 KiB simulated NOR flash/SRAM fixed-ring store with 4 KiB chunks end-to-end (format, Space creation, root cap minting, object create/read/update, O(1) snapshot, fast append-only log create/append/flush, block-disjoint compaction, and cold remount), and a pure `--caps none` `sys/OsDriver` `os-trap` read of `config.cfg` plus `os-drain`.
- **T1-Enc (`embedded-io-enc`)**: T1 plus opt-in `os_fs_crypto` (`crypto_safe` read-only); excludes `os_access_cert`, `os_fs_query`, `os_fs_sync`, UI, browser, touch, raster, db, and web.
- **T2 (`server-hw`)**: T1 (`os_sys`, `os_fs_core`, `os_access_profiles`) + `os_net_access` + `os_dev_access` + `os_fs_query` + `os_fs_sync` + `os_fs_crypto` (`server_fs.aln`); forbids `os_access_cert`, `os_fs_compat`, `os_shell`, `os_ui*`, `browser*`, `touch*`, and `raster*`.
- **T3-Wasm (`desktop-wasm`)**: T1 + `os_fs_query` + `os_fs_compat` + `os_access_profiles` + graphical shell (`os_shell` / `fs_wasm.aln`); forbids `os_access_cert`, `os_fs_crypto*`, `os_fs_sync`, and POSIX/libc shims.
- **T3-HW (`desktop-hw`)**: T2 (`os_fs_core`, `os_access_profiles`, `os_net_access`, `os_dev_access`, `os_fs_query`, `os_fs_sync`, `os_fs_crypto`) + `os_fs_compat` + `os_ui_access` + `os_dev` (`desktop_fs.aln`); forbids `os_access_cert` and POSIX/libc shims.

## Building and Measuring Artifact Deltas

Run [`build_embedded.aln`](build_embedded.aln) from the repository root to compile an empty `--caps none` baseline, `T0`, `T1`, and optional `T1-Enc` (when `examples/alien_os/embedded/embedded_io_enc.aln` is present):

- Native `x86-64` ELF (executed and verified for exit code `0`) plus a `-g` companion ELF verified `PT_LOAD`-identical to the delivered ELF for `nm -S` / `objdump -t` `.text` symbol measurement (`text_all_bytes`, `text_user_bytes`, `text_os_bytes`, `text_crypto_bytes`).
- `wasm32-web` (`--wasm-embedded` + `gzip -n -9`, build-and-measure).

```bash
./build/alien-run --lib-dir lib examples/alien_os/embedded/build_embedded.aln
./build/alien-run --lib-dir lib examples/alien_os/embedded/build_embedded.aln --json
```

Measured hosted deltas (`x86-64` `-O2 --caps none` and `wasm32-web --wasm-embedded -O2 --caps none` over the empty `--caps none` baseline of 153,832 B ELF / 96,472 B `text_all_bytes` / 30 B `text_user_bytes` / 0 B `text_os_bytes` / 31,100 B gzipped Wasm):

- **T0 (`embedded_min`)**: `+427,752 B` native ELF (`156,292 B` `text_os_bytes` across 280 `os_*` `.text` symbols; `256,768 B` `text_user_bytes` / `+256,738 B` across 507 user/module `.text` symbols; `464,628 B` `text_all_bytes`), `+388,486 B` raw Wasm (`+135,137 B` gzipped Wasm), exit code `0`.
- **T1 (`embedded_io`)**: `+2,077,944 B` native ELF (`1,468,015 B` `text_os_bytes` across 1,398 `os_*` fns; `1,578,115 B` `text_user_bytes`), `+503,540 B` gzipped Wasm (`run_rc=0`).
- **Freestanding bare-metal (`cortex_m33`, `aarch64_none`, `x86_64_none`)**: Reported explicitly as `[SKIP]` (and `"skipped"` in `--json`) when no bare-metal cross-target is built on the hosted runner.

## Running the Modularity Verification Suite

```bash
make test-alienfs-modularity
# Override comparison base on single-branch/fork checkouts using the target merge branch or exact
# pre-PR base commit (requires non-shallow history with a merge base; never use HEAD~1 on multi-commit branches):
make test-alienfs-modularity ALIENFS_MODULARITY_BASE_REF=upstream/main
./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/fs/run_os_fs_modularity_test.aln --require-git-base
```

The suite verifies:

- **Compiler-exact 6-profile transitive import closures** across distinct deployable roots (distinguishing `[PASS]`, `[PARTIAL-SKIP]`, and `[SKIP]`, with strict allowlist enforcement on T0, T1, and T1-Enc, `S_IFDIR` ancestor and symlink validation, and fail-closed `lstat` probing on optional roots).
- **67 profile, forbidden-import, and fail-closed checks** (direct/allowlist checks, 2-hop entry-dir sibling, entry-dir shadowing of `lib/result.aln`, multi-module inline forbidden declaration, dotted `db.backup_enc`, T1-Enc headless inheritance, `ERR_CYCLE`, `ERR_SELF_IMPORT`, `ERR_IMPORT_SYNTAX`, `ERR_IMPORT_NAME`, `ERR_NOT_DIR`, `ERR_SYMLINK`, `ERR_MOD_DECL`, T3-Wasm/T3-HW checks, unresolved-import fail-closed, and a mock `os_fs_crypto` root-module self-test).
- **Zero-crypto and zero-`!actors` audits** across all resolved T0/T1 transitive closure files plus a NUL-delimited `--no-renames` git diff/status zero-crypto-edit check (pass `--strict-zero-crypto-git` and optional `--base-ref <ref>` to enforce against an explicit base even when no AlienFS files are touched).
- **Linked artifact deltas** on native x86-64 ELF (built, measured, and executed) and `wasm32-web` (built and measured).
