# Alien Multi-Target & C-ABI Design (Phases 1 & 2)

**Status**: Approved (Unanimous: Opus, Codex, Neon after 5 rounds)
**Date**: 2026-12-04
**Base Commit**: `e9c71b64` (`origin/main`)
**Scope**:
- **Phase 1**: OS Platform Abstraction Layer (`PAL`), standard ELF64 relocatable object output (`.o`, enabling `.a` staticlibs and `.so` shared libraries on `x86-64-linux` and `aarch64-linux`), and C-ABI export/import (`export-c`, `extern-c`, `!ffi`, `--emit-header`).
- **Phase 2**: Apple Silicon targets (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`) via a native Mach-O 64-bit relocatable object emitter (`MH_OBJECT`) and a public-ABI `libSystem` PAL.

---

## 1. Goals, Non-Goals, and Hard Invariants

### Goals

1. Break Alien out of Linux-only standalone executables while leaving Alien's static zero-libc Linux ELF64 default untouched.
2. Compile Alien modules directly to standard relocatable object files (`.o`) with **zero external assembler** (`as`/`clang`/`gcc` are never required to emit `.o`), ready for `ar`/`libtool` (`.a` staticlibs) or `ld`/`cc`/`ld64` (`.so`/`.dylib`/executables) for C, C++, Rust, Swift (`ExactKit`), Python (`ctypes`), and Android JNI hosts.
3. Provide opt-in in-process C interop (`extern-c` / `export-c` + `!ffi`) with sound GC rooting across reentrant C frames (even under `-O2 -fomit-frame-pointer`), sound multi-threaded library execution, explicit LIFO cleanup on unwind, and Alien fault containment (Alien traps never unwind through foreign stack frames or exit the host process).
4. Support native compilation to macOS Apple Silicon (`aarch64-apple-darwin`) and iOS (`aarch64-apple-ios`, `aarch64-apple-ios-sim`) using strictly Apple's public `libSystem` ABI (zero raw `svc #0x80` syscalls, zero private SPIs such as `__ulock_wait`).
5. Freeze shared interfaces in a small **Wave 0** commit so an agent swarm can implement Phase 1 and Phase 2 concurrently across strictly disjoint files.

### Non-Goals (Deferred to Later Phases)

- Windows (`x86_64-pc-windows-msvc` / COFF / Win32 PAL) and WebAssembly (`wasm32` / WasmGC).
- `x86_64-apple-darwin` (Intel Macs; Apple Silicon `aarch64-apple-darwin` is the sole macOS ISA in Phase 2).
- Final Mach-O executable/dylib linking, chained fixups, or Apple code-signing inside Alien (delegated to `ld64`/`clang`/`codesign`).
- Passing moving Alien heap objects (`val`) by raw pointer into C, or user-defined variadic `extern-c` calls (internal PAL uses `call.ext` variadic support strictly for promoted 64-bit args on `_open`/`_fcntl`/`_ioctl`).
- ACR (`--acr`) `kqueue` reactor on Darwin (Phase 2A covers core runtime and stock `pthread`-backed actors/fork-join on Darwin; `--acr` fails closed on Darwin/iOS until Phase 2B).

### Hard Invariants (Must Never Regress)

1. **Zero external dependencies for default Linux builds**: `alien --file app.aln --out-elf app` on `x86-64-linux` and `aarch64-linux` stays 100% static, zero-libc, zero-`as`/`ld`/`cc`, with unchanged runtime performance and zero binary bloat (`xa_air_rt_x64_tmpl.aln` stays dedicated to this static Linux fast path).
2. **Stage-0 compliance & exact fixed point**: Every new compiler module under `src/xa_*.aln` follows Stage-0 rules (`xa-` prefix, zero non-tail direct self-recursion, no sibling collisions, assembled into `src/xa_compiler_all.aln`), cold-bootstraps via `tools/bootstrap/stage0_vm.c`, and preserves exact byte-for-byte **Stage-2 == Stage-3** fixed point (matching `Makefile`).
3. **Differential & proof integrity**: `-O1 == -O2 == GC64K` parity holds on x86-64 and AArch64; `--caps none` cannot use `!ffi`; Lean 4 proofs (`make verify`, 0 `sorry`) stay sound and preserve pure proofs on pure `def` targets of `export-c` while treating `extern-c` / `ffi-*` as opaque `!ffi` effects.
4. **Zero `TEXTREL` & non-executable stack**: Emitted ELF `.o` objects use pure PIC codegen (no absolute code relocations) and always include `.note.GNU-stack` (`flags=0`).
5. **Host process hygiene in `--lib` mode**: Library initialization never installs process-global signal handlers (no `SIGPIPE` `SIG_IGN`) and user traps never call `exit_group`/`_exit`.

---

## 2. Target Triple Model & CLI Surface

### 2.1 Canonical Target Descriptors

Replace the 2-way ISA string with an explicit 8-slot target descriptor vector `xa-tgt` (frozen in Wave 0):
`#(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)`

- **`x86-64-linux` *(default)*:**
  - **Accepted Aliases:** `x86_64-linux`
  - **`isa`:** `"x86-64"`
  - **`os`:** `"linux"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **Compile-Time Denied Features:** none
  - **`impl-chain`:** `("x86-64-linux" "linux" "x86-64" "portable")`
- **`aarch64-linux`:**
  - **Accepted Aliases:** `arm64-linux`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"linux"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **Compile-Time Denied Features:** none
  - **`impl-chain`:** `("aarch64-linux" "linux" "aarch64" "portable")`
- **`aarch64-apple-darwin`:**
  - **Accepted Aliases:** `aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"darwin"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `1` (`PLATFORM_MACOS`)
  - **Compile-Time Denied Features:** `--out-elf`, `--safe-jit` (`--acr` builds a Mach-O `--out-obj` with the kqueue reactor)
  - **`impl-chain`:** `("aarch64-apple-darwin" "darwin" "apple" "aarch64" "portable")`
- **`aarch64-apple-ios`:**
  - **Accepted Aliases:** `arm64-ios`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"ios"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `2` (`PLATFORM_IOS`)
  - **Compile-Time Denied Features:** `--out-elf`, `!jit`, `!exec`, non-`--lib`
  - **`impl-chain`:** `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`
- **`aarch64-apple-ios-sim`:**
  - **Accepted Aliases:** `arm64-ios-sim`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"ios-sim"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `7` (`PLATFORM_IOSSIMULATOR`)
  - **Compile-Time Denied Features:** `--out-elf`, `!jit`, `!exec`, non-`--lib`
  - **`impl-chain`:** `("aarch64-apple-ios-sim" "ios-sim" "ios" "apple" "aarch64" "portable")`

**Additional compile-time fail-closed gates:**
- `x86-64-linux` / `aarch64-linux` with `--out-elf` (static zero-libc): rejects `(extern-c ...)`, `!ffi`, and `--lib` (diagnostic instructs `--out-obj <path.o>`).
- `--lib` mode on any target: rejects mutable `defvar` globals (zero mutable globals invariant; §5.4).
- `aarch64-apple-ios` and `aarch64-apple-ios-sim` enforce explicit iOS availability separation: `_posix_spawn`, `_NSGetExecutablePath`, `MAP_JIT`, `_pthread_jit_write_protect_np`, and `_sys_icache_invalidate` live strictly in `"darwin"` arms (never in shared `"apple"` arms) and are **never emitted** on `ios` or `ios-sim`.

### 2.2 New CLI & Compiler Flags

Added to `tools/xa_cli.aln`, `src/xa_comp_mod.aln`, and `src/xa_air_rt_w1_sys.aln`:

- `--out-obj <path>`: Emit a standard relocatable `.o` file (ELF64 `ET_REL` on Linux, Mach-O `MH_OBJECT` on Apple) with zero external tools.
- `--lib`: Library mode (valid only with `--out-obj`; implied on `aarch64-apple-ios*`). Omits `_start`/`_main`, keeps all internal symbols local, tree-shakes unused CLI/REPL routines, and exports only user `(export-c ...)` symbols plus the 6 core lifecycle/ABI exports (and 13 R2 `ext-bytes` host-mapping exports on hosted POSIX native targets unless shaken under `-Os` when `ext-bytes` is unused):
  - `<pfx>alien_abi_version(void) -> uint32_t` (returns `1`)
  - `<pfx>alien_lib_init(void) -> int32_t` (`0` = ok, `-1` = failed)
  - `<pfx>alien_lib_thread_detach(void) -> int32_t` (`0` = ok, `-1` = busy or TLS error)
  - `<pfx>alien_lib_thread_trim(void) -> int64_t` (idle/memory-pressure hook: returns advised bytes `>= 0`, or `-1` if uninitialized, active, or OOM; on Win64 returns `-1` if uninitialized/active and `0` when idle):
    - On POSIX/Apple, runs quiescent major GC when nursery or tenured growth exceeds `clamp(idle_live / 8, 64 KiB, 4 MiB)` or after tenured root drops, then advises unused pages past a 256 KiB warm floor.
    - Wrapping a value in a retaining cons is a 0-GC no-op; direct drops of LOS, `>= 64 KiB` old-gen, `>= 64 KiB` `sbin`, `>= 64 KiB`/LOS-backed `ext-bytes` (different backing), and `>= 64 KiB` map/vec shrinks probe immediately.
    - Opaque container updates back off exponentially up to every 32 trims until a profitable dirty probe, major GC, or allocation growth resets backoff.
  - `<pfx>alien_lib_shutdown(void) -> int32_t` (`0` = ok, `-1` = active attached threads remain)
  - `<pfx>alien_last_error(void) -> const char *` (NUL-terminated message or `NULL`)
- `--lib-prefix <ident>`: Optional ASCII identifier matching `^[A-Za-z_][A-Za-z0-9_]*$` (default `""`). **Frozen scope**: applies **ONLY** to the emitted lifecycle exports (the 6 core exports on all targets plus the 13 hosted POSIX native R2 `ext-bytes` exports when not shaken under `-Os`). User `(export-c "c_name" ...)` names and `(extern-c ...)` import names are **never** prefixed by `--lib-prefix` (users control their own C export symbol names explicitly).
- `--emit-header <path>`: Emit a deterministic C99/C++-guarded `.h` file declaring the prefixed lifecycle exports (6 core on all targets, plus the 13 hosted POSIX native R2 `ext-bytes` declarations) and every `(export-c ...)`. Note: under `--lib -Os` without `ext-bytes` usage, the object shakes the 13 `ext-bytes` definitions so host callers should only link those symbols when `ext-bytes` is enabled or compiled at `-O1`/`-O2`.
- `--minos <major.minor[.patch]>`: Override `LC_BUILD_VERSION.minos` on Apple targets (defaults: `14.0.0` macOS, `16.0.0` iOS / iOS Simulator).
- `--sdk-version <major.minor[.patch]>`: Optional `LC_BUILD_VERSION.sdk` on Apple targets (default **`0` = `n/a`**, matching `clang --target=arm64-apple-macos14.0`; never guessed from `minos`).
- `--link-exe <path>` / `--link-shared <path>` / `--link-staticlib <path>` *(optional convenience in `alien` CLI only)*, with repeatable `--link-lib <name>` (`-l<name>`) and `--link-dir <dir>` (`-L<dir>`): emits a temp `.o` via `--out-obj` and runs host `cc` / `ar`. On Linux, `--link-exe` and `--link-shared` automatically pass `-pthread`. Fails cleanly if `cc`/`ar` is absent. Never invoked by `alien-compiler`.

**Linux host linking contract for `--out-obj --lib` artifacts:**
A Linux `.o` or `.a` compiled in `--lib` mode references standard POSIX libc/pthread symbols (`pthread_key_create`, `pthread_key_delete`, `pthread_getspecific`, `pthread_setspecific`, `pthread_create`, `pthread_self`, `pthread_getattr_np`, `pthread_attr_getstack`, `pthread_attr_destroy`, `getauxval`, `clock_gettime`). Host link commands on Linux must link with `-pthread` (and `libc`). On macOS/iOS, all required symbols live in `libSystem` (`-lSystem`, linked automatically by `clang`/`ld64`).

---

## 3. Language Surface: `export-c`, `extern-c`, and `!ffi`

### 3.1 Capability Bit: `!ffi` (Complete Cross-Toolchain Checklist)

Add capability `"ffi"` as **bit 9 (`512`)**. Every independent parser, decoder, validator, and scanner in the repository must be updated in lockstep:

1. `src/xa_comp_mac.aln`:
   - `xa-cap-name-valid-p`: accept `"ffi"`.
   - `xa-cap-one-mask`: `("ffi" 512)`.
   - `xa-mask-to-caps`: decode bit `512` -> `"ffi"`.
   - Preserve deduplication before `fxor` accumulation so `(!ffi !ffi)` never cancels bit 9.
2. `src/xa_air.aln`:
   - Capability decoder and AIR cap parser (`xa-air-cap-*`): widen valid mask range from `0..511` to **`0..1023`** (reject bit 10+ `>= 1024` fail-closed!).
3. `src/xa_air_lower.aln`: cap lowering & formatting support bit 9 (`!ffi`).
4. `src/xa_air_rt_w2_sb.aln`:
   - `rt_sb_parse_cap_tok` / `rt_sb_parse_caps`: **unconditionally reject `"ffi"` inside sandboxes**.
   - `rt_w2s_sb_is_all_str`: **keep `"all"` / `"*"` strictly at its current sandbox-safe value (`191` = `io|fs-ro|fs-rw|net|exec|actors|try`)**! Never widen `"all"` to `511` (which would leak `!jit` and `!dyn` into sandboxes) and never include bit 9 (`!ffi = 512`).
5. `tools/xa_xao_linker.aln`:
   - `CAP_CHECKED`: widen valid mask to `0..1023`.
   - Independent capability scanner: recognize `"ffi"`, `extern-c`, and `ffi-*` builtins, and ensure deduplication (or bitwise OR instead of unguarded `fxor`) so repeated `!ffi` never cancels out.
   - **Bump the scanner version hash** so stale `XSG8`/`XIF1` caches invalidate automatically.
6. `tools/bootstrap/stage0_vm.c`: add `"ffi"` to the reserved effect-name list.
7. `tools/xa_lean.aln` & `tools/xa_verify.aln`:
   - `extern-c` declarations and functions calling `extern-c` / `ffi-*` are opaque `!ffi` effects (cannot be proven pure).
   - **Pure `def` functions targeted by `export-c` retain full Lean 4 and `alien-verify` proof extraction**: `export-c` emits a separate ABI wrapper and never taints or skips contracts on the underlying pure Alien function.
8. `tools/xa_eval_ext.aln`, `tools/xa_fmt.aln`, `tools/xa_render.aln`, `docs/AIR.md §5.6`: recognize `!ffi`, `export-c`, `extern-c`. `alien-eval` rejects live execution of `extern-c` / `ffi-*` with an explicit error.

### 3.2 Closed FFI Type Subset & Exact Alien Type Mapping (v1)

**Explicit Safety Contract (Honesty Rule):**
`!ffi` is an **unsafe foreign-memory capability** (analogous to Rust `unsafe`). Across the FFI boundary, Alien strictly guarantees **Alien heap & GC integrity**:
- Moving Alien heap pointers (`val`) **never** escape into C (**Rule F1**).
- Alien-side capacities, null checks (`ptr == 0`), length bounds (`0 <= len <= 256 MiB`), signed/unsigned pointer arithmetic overflow, and interior-NUL checks on outbound `c-str` are enforced by Alien.
- **Validity, mappedness, alignment, and lifetime of foreign C pointers are C-side preconditions**: passing an unmapped or dangling foreign pointer to `ffi-*` or `export-c (c-str)` can fault the host process outside `xa-try` containment.

**61-bit Alien `i64` vs. Full 64-bit `int` Distinction:**
Alien's source `i64` type enforces a **61-bit signed fixnum** guard (`[-2^60, 2^60 - 1]`), whereas Alien's `int` type admits arbitrary integers (61-bit fixnum fast path + BigInt promotion). The FFI boundary maps them explicitly with zero silent truncation and zero guard mismatch:

- **`i64`:**
  - **C99 Type (`--emit-header`):** `int64_t`
  - **Permitted Alien Target Type(s):** `int` *(full 64-bit)* or `i64` *(61-bit checked)*
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** `int`: exact 64-bit via `rt_i64_to_val` (fixnum if in `[-2^60, 2^60-1]`, else 2-limb BigInt) / `rt_val_to_raw_i64` (traps if outside `[-2^63, 2^63-1]`). `i64`: fast-path 61-bit shift; inbound C values outside `[-2^60, 2^60-1]` trap cleanly into FFI catch frame.
- **`u64`:**
  - **C99 Type (`--emit-header`):** `uint64_t`
  - **Permitted Alien Target Type(s):** `int`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Exact unsigned 64-bit via `rt_u64_to_val` / `rt_val_to_raw_u64` (traps if `< 0` or `>= 2^64`).
- **`i32`:**
  - **C99 Type (`--emit-header`):** `int32_t`
  - **Permitted Alien Target Type(s):** `i64` or `int`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Inbound sign-extended to fixnum; outbound checked in `[-2^31, 2^31-1]` (traps on overflow).
- **`u32`:**
  - **C99 Type (`--emit-header`):** `uint32_t`
  - **Permitted Alien Target Type(s):** `i64` or `int`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Inbound zero-extended to fixnum; outbound checked in `[0, 2^32-1]` (traps on overflow).
- **`f64`:**
  - **C99 Type (`--emit-header`):** `double`
  - **Permitted Alien Target Type(s):** `f64`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Direct IEEE-754 double (`xmm0..7` / `d0..7`) <-> boxed/unboxed Alien `f64`.
- **`f32`:**
  - **C99 Type (`--emit-header`):** `float`
  - **Permitted Alien Target Type(s):** `f64`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Widened `f32 -> f64` (`cvtss2sd`/`fcvt`) on entry; narrowed `f64 -> f32` on exit.
- **`bool`:**
  - **C99 Type (`--emit-header`):** `bool`
  - **Permitted Alien Target Type(s):** `bool`
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** `0` <-> `nil`, non-zero <-> `t` (C ABI `uint8_t` 0/1 on return).
- **`c-ptr`:**
  - **C99 Type (`--emit-header`):** `void *`
  - **Permitted Alien Target Type(s):** `int` *(opaque 64-bit address)*
  - **Allowed Positions:** param, return
  - **Marshaling Contract:** Bit-preserving 64-bit unsigned address via `rt_u64_to_val` / `rt_val_to_raw_u64` (preserves ARM64 TBI/PAC top bits; never traced by GC).
- **`c-str`:**
  - **C99 Type (`--emit-header`):** `const char *`
  - **Permitted Alien Target Type(s):** `str`
  - **Allowed Positions:** **param ONLY** (both `export-c` and `extern-c`; **disallowed as return** in v1)
  - **Marshaling Contract:** **`export-c` param**: `NULL` traps cleanly into FFI catch frame (`alien_last_error`); non-null scanned via bounded `strnlen(p, 16 MiB)` (traps if no NUL within 16 MiB) and copied into immutable Alien `str`. **`extern-c` param**: Alien `str` checked for zero interior NUL bytes (traps if NUL found), copied to a NUL-terminated buffer (`<= 1 KiB` on stack, `> 1 KiB` via `rt_pal_mmap_anon` registered on `TC[70064]`), freed immediately on return or trap.
- **`void`:**
  - **C99 Type (`--emit-header`):** `void`
  - **Permitted Alien Target Type(s):** any
  - **Allowed Positions:** **return ONLY**
  - **Marshaling Contract:** Discards Alien return value.

**Foreign Memory Builtins (all require `!ffi` unless noted):**
- `(ffi-null-ptr)` (`-> int`, pure): returns `0`.
- `(ffi-ptr-null? p)` (`int -> bool`, pure): returns `(= p 0)`.
- `(ffi-ptr-add p off)` (`int int -> int`, `!ffi`): rejects `p == 0`, checks 64-bit wraparound overflow, returns `p + off`.
- `(ffi-read-bytes ptr len)` (`int i64 -> u8-vec`, `!ffi`): checks `ptr != 0`, `0 <= len <= 268435456` (256 MiB), copies into immutable Alien `u8-vec`.
- `(ffi-write-bytes ptr cap bytes)` (`int i64 (or u8-vec str) -> i64`, `!ffi`): checks `ptr != 0`, `(len bytes) <= cap`, copies into `ptr`, returns `(len bytes)`. Accepts both `u8-vec` and `str` (zero intermediate copy for Alien strings).
- `(ffi-read-str ptr len)` (`int i64 -> str`, `!ffi`): checks `ptr != 0`, `0 <= len <= 268435456`, copies into Alien `str`.
- `(ffi-read-cstr ptr max-len)` (`int i64 -> (? str)`, `!ffi`): returns `nil` if `ptr == 0`; else scans up to `min(max-len, 16 MiB)` for NUL (traps if unterminated) and returns copied Alien `str`.
- `(ffi-read-i64 ptr off)` / `(ffi-write-i64 ptr off val)` / `(ffi-read-f64 ptr off)` / `(ffi-write-f64 ptr off val)` (`!ffi`): null-checked (`ptr != 0`, resulting `ptr + off != 0`) and wrap-checked scalar foreign loads/stores. Inline fast path (fixnum pointer + fixnum offset AND resulting addr > 0) eliminates helper call overhead; `ffi-read-i64` boxes full 64-bit signed values outside `[-2^60, 2^60-1]` cleanly via `rt_i64_to_val`. Both fast and slow paths trap `FFI: null pointer` on `ptr + off == 0` (e.g. `(ffi-read-u8 8 -8)`).
- `(ffi-read-u8 ptr off) -> int` / `(ffi-write-u8 ptr off b) -> nil` (`!ffi`): unsigned 1-byte foreign load/store (`b` in `[0, 255]`). Same inline fast path and `ptr + off != 0` guard.
- `(ffi-memcpy dst src n) -> int` / `(ffi-memset dst byte n) -> int` (`!ffi`): raw foreign `memcpy`/`memset` with null and `0 <= n <= 268435456` (256 MiB) checks; returns `n`. `ffi-memcpy` is strictly non-overlapping: callers MUST ensure `dst[0..n)` and `src[0..n)` do not overlap (this is NOT `memmove`; overlapping ranges are undefined behavior).
- `(ffi-read-f64-vec ptr n) -> f64-vec` / `(ffi-write-f64-vec ptr cap v) -> int` (`!ffi`): bulk `memcpy` of `n` doubles into / from an Alien `f64-vec` (`0 <= n <= 33554432`).
- `(ffi-read-f64-vec-into! dst ptr n) -> f64-vec` (`!ffi`): bulk `memcpy` of `n` doubles when `n == (f64-vec-len dst)`. When `dst` is a statically proven unique `!f64-vec`, AIR lowering routes direct calls to the zero-alloc in-place FBIP entry (`rt_fbip_ffi_read_f64_vec_into`), whose runtime ownership guard (mirroring `rt_fbip_f64_vec_set`) still falls back to allocating a fresh `f64-vec` via `rt_ffi_read_f64_vec` whenever `dst` is sandboxed (`sandbox == 2`) or lives outside the owned nursery/arena/old-gen region. Shared/aliased `f64-vec` values and first-class calls route to the safe non-mutating entry (`rt_ffi_read_f64_vec_into`), which validates `dst` and `n == (f64-vec-len dst)` and returns a fresh immutable `f64-vec` copy without mutating `dst`.
- `(ffi-read-i64-vec ptr n) -> i64-vec` / `(ffi-write-i64-vec ptr cap v) -> int` (`!ffi`): bulk `memcpy` of `n` i64s into / from an Alien `i64-vec`.

### 3.3 Top-Level Forms & Validation Rules

```lisp
(extern-c c-hypot "hypot" ((x f64) (y f64)) -> f64)
(extern-c c-strlen "strlen" ((s c-str)) -> i64)
(export-c "exact_compute" my-compute ((a i64) (b f64)) -> f64)
```

**Static validation (`src/xa_comp_caps.aln`):**
1. Validate `--lib-prefix` (if non-empty) and every `export-c` / `extern-c` C name against `^[A-Za-z_][A-Za-z0-9_]*$`.
2. Normalize final linker symbol names by applying target `sym-pfx` (`""` on Linux, `"_"` on Darwin) to: (a) user `export-c` names (unprefixed by `--lib-prefix`), (b) the emitted lifecycle exports (the 6 core `<pfx>alien_{abi_version,lib_init,lib_thread_detach,lib_thread_trim,lib_shutdown,last_error}` on all targets plus the 13 `<pfx>alien_ext_bytes_*` exports on hosted POSIX native targets), (c) user `extern-c` names (unprefixed by `--lib-prefix`), and (d) reserved entry names (`main`, `_start`). Reject any collision across these sets.
3. If two `extern-c` declarations reference the same C linker symbol name, their C signatures must match identically (else compile error).
4. Register-only C ABI limit in v1: at most 6 GPR + 8 FPR params on x86-64, 8 GPR + 8 FPR params on AArch64 (reject stack-spilled C params cleanly at compile time).
5. `export-c` target must be a defined, monomorphic, non-variadic top-level `def`/`def-` with no affine `!T` params, matching arity, and compatible types per §3.2.
6. Macro expansion (`__xam_top_loop`): passes `extern-c`/`export-c` through top-level without evaluating them as expressions; forbids macros from emitting `extern-c` when `!ffi` is disallowed by `--caps`.

---

## 4. Phase 1A: OS Platform Abstraction Layer (`PAL`)

### 4.1 Hierarchical `(impl ...)` Dispatch (`src/xa_air_rt.aln`)

Extend `xa-air-rt-pick-impl` to accept a target descriptor's `impl-chain` (e.g., `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`), selecting the first matching arm in chain order. All existing `(x86-64 ...)`, `(aarch64 ...)`, and `(portable ...)` SIMD/numeric arms keep working unchanged.

### 4.2 New Module: `src/xa_air_rt_pal.aln`

All OS interactions in `xa_air_rt.aln`, `w1_data`, `w1_sys`, `w2_par`, and `w2_sb` route through `rt_pal_*` routines in `src/xa_air_rt_pal.aln`:
- **Linux static (`--out-elf`)**: `rt_pal_*` lowers directly to the existing `(sys ...)` / `(sys-void ...)` Linux `asm-generic` syscalls. Zero libc, zero overhead, `xa_air_rt_x64_tmpl.aln` unchanged.
- **Linux `--out-obj --lib`**: Same Linux syscalls for memory/files/sockets, EXCEPT:
  - Thread creation (`rt_pal_thread_spawn`) uses `pthread_create` via `call.ext` so spawned threads have valid glibc `struct pthread` TCBs.
  - Thread stack bounds (`rt_pal_stack_limit`) uses `pthread_getattr_np(pthread_self(), &attr)` + `pthread_attr_getstack(&attr, &addr, &size)` -> `addr + 65536` (with safe fallback if unavailable), avoiding `sp - 6 MiB` underflow on small host pthread stacks.
  - Process-global `SIGPIPE` handler installation is **disabled** (sockets use `MSG_NOSIGNAL`).
- **Darwin / iOS (`aarch64-apple-*`)**: Every `rt_pal_*` routine lowers to `call.ext` (or `call.ext.raw` inside C-ABI lifecycle routines) against public `libSystem` C symbols.

### 4.3 Verified Per-Target Flag & Errno Normalization Tables

**Explicit 4-Class Error Normalization:**
Every `rt_pal_*` routine returns `>= 0` on success and a **canonical negative errno** (`-PAL_E*`) on error:
- **Class 1 (`-1` / `MAP_FAILED` + `errno`)** (`_mmap`, `_open`, `_read`, `_write`, `_stat`, `_socket`, `_poll`, etc.): on error return, call `rt_pal_neg_errno()` which calls `___error()` on Darwin, loads `i32`, and maps OS errno -> canonical `PAL_E*` table:
  - `PAL_EPERM=1, PAL_ENOENT=2, PAL_EINTR=4, PAL_EIO=5, PAL_EBADF=9, PAL_ECHILD=10, PAL_EAGAIN=11 (Darwin 35), PAL_ENOMEM=12, PAL_EACCES=13, PAL_EBUSY=16, PAL_EEXIST=17, PAL_ENOTDIR=20, PAL_EISDIR=21, PAL_EINVAL=22, PAL_EPIPE=32, PAL_ERANGE=34, PAL_ENAMETOOLONG=36 (Darwin 63), PAL_ENOSYS=38 (Darwin 78), PAL_ECONNRESET=104 (Darwin 54), PAL_ETIMEDOUT=110 (Darwin 60), PAL_ECONNREFUSED=111 (Darwin 61), PAL_EINPROGRESS=115 (Darwin 36)` (all unmapped positive errnos pass through negated).
- **Class 2 (Direct positive error-code return)** (`_pthread_create`, `_pthread_mutex_*`, `_pthread_cond_*`, `_pthread_key_create`, `_pthread_key_delete`, `_pthread_setspecific`, `_pthread_threadid_np`, `_posix_spawn`): **NEVER read `___error()`**; map positive `rc` directly via `-rt_pal_map_os_errno(rc)`.
- **Class 3 (Pointer / NULL return)** (`_opendir`, `_getcwd`, `_pthread_getspecific`): check `ptr == 0` and read `___error()` where applicable.
- **Class 4 (Infallible / void)** (`_arc4random_buf`, `_pthread_self`, `_pthread_get_stackaddr_np`, `_pthread_get_stacksize_np`, `_sched_yield`).

**Verified Per-Target `open` Flag Translation Table:**

- **`PAL_O_RDONLY`:**
  - **Bit:** `0`
  - **`x86-64-linux`:** `0x0`
  - **`aarch64-linux`:** `0x0`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x0`
- **`PAL_O_WRONLY`:**
  - **Bit:** `1`
  - **`x86-64-linux`:** `0x1`
  - **`aarch64-linux`:** `0x1`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x1`
- **`PAL_O_RDWR`:**
  - **Bit:** `2`
  - **`x86-64-linux`:** `0x2`
  - **`aarch64-linux`:** `0x2`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x2`
- **`PAL_O_CREAT`:**
  - **Bit:** `4`
  - **`x86-64-linux`:** `0x40`
  - **`aarch64-linux`:** `0x40`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x200`
- **`PAL_O_TRUNC`:**
  - **Bit:** `8`
  - **`x86-64-linux`:** `0x200`
  - **`aarch64-linux`:** `0x200`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x400`
- **`PAL_O_APPEND`:**
  - **Bit:** `16`
  - **`x86-64-linux`:** `0x400`
  - **`aarch64-linux`:** `0x400`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x8`
- **`PAL_O_NONBLOCK`:**
  - **Bit:** `32`
  - **`x86-64-linux`:** `0x800`
  - **`aarch64-linux`:** `0x800`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x4`
- **`PAL_O_CLOEXEC`:**
  - **Bit:** `64`
  - **`x86-64-linux`:** `0x80000`
  - **`aarch64-linux`:** `0x80000`
  - **`aarch64-apple-*` (Darwin/iOS):** `0x1000000`
- **`PAL_O_NOFOLLOW`:**
  - **Bit:** `128`
  - **`x86-64-linux`:** `0x20000`
  - **`aarch64-linux`:** `0x8000` *(Linux arm64 uapi)*
  - **`aarch64-apple-*` (Darwin/iOS):** `0x100`
- **`PAL_O_DIRECTORY`:**
  - **Bit:** `256`
  - **`x86-64-linux`:** `0x10000`
  - **`aarch64-linux`:** `0x4000` *(Linux arm64 uapi)*
  - **`aarch64-apple-*` (Darwin/iOS):** `0x100000`

**Additional Verified Darwin ARM64 Constants & PAL Details:**
- **Memory**: `MAP_PRIVATE = 0x0002`, `MAP_ANON = 0x1000`, `MAP_JIT = 0x0800` (strictly `"darwin"` arm; **never emitted on iOS**). `MAP_NORESERVE` is omitted on Darwin.
- **`struct stat` (arm64 Darwin, 144B, no `$INODE64` suffix on arm64)**: `st_mode` u16 `@4`, `st_mtimespec` `{i64 sec @48, i64 nsec @56}`, `st_size` i64 `@96`. Unpacked into canonical 32B `PalStat { mode: u32 @0, size: i64 @8, mtime_sec: i64 @16, mtime_nsec: i64 @24 }`.
- **`struct dirent` (arm64 Darwin)**: `d_namlen` u16 `@18`, `d_type` u8 `@20`, `d_name` `@21`.
- **Time**: `CLOCK_REALTIME = 0`, `CLOCK_MONOTONIC = 6` (Linux: `1`).
- **Stack limit (`rt_pal_stack_limit`)**: On Darwin/iOS, `(_pthread_get_stackaddr_np(self) - _pthread_get_stacksize_np(self)) + 65536`.
- **Sockets**: `AF_UNIX=1`, `AF_INET=2`, `SOL_SOCKET=0xFFFF`, `SO_REUSEADDR=0x0004`, `SO_SNDTIMEO=0x1005`, `SO_RCVTIMEO=0x1006`, `SO_ERROR=0x1007`, `SO_NOSIGPIPE=0x1022` (set on every Darwin socket at creation; zero global `SIGPIPE` mutation). `sockaddr_in` (`u8 sin_len=16 @0, u8 sin_family=2 @1`), `sockaddr_un` (`u8 sun_len @0, u8 sun_family=1 @1`). `_accept` sets cloexec/nonblock via `_fcntl(fd, F_SETFD=2, FD_CLOEXEC=1)` + `_fcntl(fd, F_SETFL=4, O_NONBLOCK=4)` (macOS `posix_spawn` sets `POSIX_SPAWN_CLOEXEC_DEFAULT`).
- **Darwin Public `libSystem` Futex Parking Table (100% App Store Safe, Zero Private SPI)**:
  - Fixed 64-bucket static array in `.bss` (`64 * 128 B = 8 KiB`), each bucket 16B aligned: `{ pthread_mutex_t (64B @0), pthread_cond_t (48B @64), i64 inited (@112) }`.
  - **Explicit initialization**: During `_main` or `rt_lib_ensure_init_locked`, initialize all 64 buckets via `_pthread_mutex_init` and `_pthread_cond_init`; if any call returns `rc != 0`, roll back already-initialized buckets and return `-rt_pal_map_os_errno(rc)` fail-closed.
  - **`rt_pal_futex_wait(addr, expected, timeout_ns)`**:
    1. Lock `bucket[(addr >> 3) & 63].mtx`. If `_pthread_mutex_lock` returns `rc != 0`, return `-rt_pal_map_os_errno(rc)` immediately.
    2. Re-check `load.acq(addr) == expected` under mutex; if unequal, unlock and return `-PAL_EAGAIN`.
    3. If `timeout_ns < -1` (malformed negative timeout; `-1` = infinite): unlock and return `-PAL_EINVAL`.
    4. Wait: if `timeout_ns == -1`, call `_pthread_cond_wait(&cnd, &mtx)`; else fill relative `struct timespec { timeout_ns / 1e9, timeout_ns % 1e9 }` and call `_pthread_cond_timedwait_relative_np(&cnd, &mtx, &ts)`.
    5. Always unlock `mtx` unconditionally (`_pthread_mutex_unlock(&mtx)`).
    6. Return `0` if wait returned `0`, else `-rt_pal_map_os_errno(rc)` (maps Darwin `60` -> `-PAL_ETIMEDOUT`, all other nonzero codes mapped fail-closed). Callers loop on their atomic predicate for spurious wakeups (matching Linux `futex`).
  - **`rt_pal_futex_wake(addr, count)`**: Lock bucket mutex (if nonzero, return mapped error), call `_pthread_cond_signal` (`count == 1`) or `_pthread_cond_broadcast` (`count > 1`), unlock mutex unconditionally, return `0` or mapped error.
- **CPU feature detection**:
  - Linux x86-64: keeps `CPUID + OSXSAVE + XGETBV` for AVX2/FMA and SHA-NI; detects `FSGSBASE` via **`getauxval(AT_HWCAP2) & 2`** (`HWCAP2_FSGSBASE`), never CPUID alone.
  - Linux AArch64: keeps `AT_HWCAP` LSE check (`getauxval(AT_HWCAP)` in `--lib` mode).
  - Apple Silicon (`aarch64-apple-*`): NEON + FMA are baseline (`rt_has_avx2_fma = 1`), ARMv8.1 LSE is auto-enabled on macOS, iOS Simulator, and iOS `--minos >= 26` (iOS `< 26` defaults to ARMv8.0 LL/SC for A9/A9X and A10/A10X iPadOS compatibility), and `x18` is strictly reserved (never allocated or touched by `xa_be_a64.aln`).

---

## 5. Phase 1B: AIR `call.ext` / `call.ext.raw`, Safe Reentrant GC, and C-ABI Trampolines

### 5.1 Dedicated, Collision-Free FFI TC Slot Block (`src/xa_air.aln`)

Audited against every raw numeric TC offset across all `src/xa_*.aln` modules (non-ACR ends at `TC+69960`, the pool output arena words `TC+69952..69967`; ACR starts at `TC+122880`). All FFI slots live in a newly reserved, non-scanned, 16-byte-aligned block **`TC+70016..70079` (inclusive, 8 qwords at offsets `70016..70072`)**, registered in `xa-air-tc-slot-info` and `docs/AIR.md` Appendix B (with a self-test asserting zero overlap with every other TC slot):

- **`ffi-saved-hp`:**
  - **Offset:** `70016`
  - **Scanned?:** `nil`
  - **Purpose:** Persisted nursery bump pointer (`hp`) across C boundaries
- **`ffi-saved-hl`:**
  - **Offset:** `70024`
  - **Scanned?:** `nil`
  - **Purpose:** Persisted nursery limit (`hl`) across C boundaries
- **`ffi-host-gs`:**
  - **Offset:** `70032`
  - **Scanned?:** `nil`
  - **Purpose:** Saved host `gs:` base on x86-64 in `--lib` mode and standalone `--out-obj` (inherited by spawned threads; `0` makes `--out-obj` skip the `extern-c` swap)
- **`ffi-depth`:**
  - **Offset:** `70040`
  - **Scanned?:** `nil`
  - **Purpose:** Reentrancy nesting depth (`0` = outside Alien, `>=1` = inside)
- **`ffi-last-err`:**
  - **Offset:** `70048`
  - **Scanned?:** `nil`
  - **Purpose:** `1` iff the immediately completed export call trapped (`TC+65536` `errbuf` holds NUL-terminated UTF-8 message)
- **`ffi-saved-fp`:**
  - **Offset:** `70056`
  - **Scanned?:** `nil`
  - **Purpose:** Head of explicit FFI Alien FP-segment chain (skips all C frames during reentrant GC)
- **`ffi-cleanup-top`:**
  - **Offset:** `70064`
  - **Scanned?:** `nil`
  - **Purpose:** Head of stack-allocated LIFO cleanup chain (temp `c-str` buffers, etc.)
- **`ffi-tramp-prev`:**
  - **Offset:** `70072`
  - **Scanned?:** `nil`
  - **Purpose:** Reserved for outer trampoline frame link / diagnostics

### 5.2 Privileged AIR-L Instructions: `call.ext` and `call.ext.raw`

```lisp
;; Standard Alien-context C call (flushes hp/hl, chains FP-segment, swaps gs: in --lib mode):
(= (res i64) (call.ext (sym "mmap") (i 0) a0 a1 a2 a3 a4 a5))
(= (fd i64)  (call.ext (sym "open") (i 2) path flags mode))   ;; nfixed=2 variadic

;; Host-ABI raw C call (NO TC / gs: / x28 / hp / hl / FP-segment access; used ONLY inside
;; C-ABI lifecycle routines executing on host gs:/x28 with no active Alien TC):
(= (rc i64)  (call.ext.raw (sym "pthread_getspecific") (i 0) key))
```

**Why two ops (`call.ext` vs `call.ext.raw`)**:
C-ABI lifecycle routines (`rt_lib_ensure_init_locked`, `rt_lib_tc_destroy`, `alien_lib_init`, `alien_lib_thread_detach`, `alien_lib_shutdown`, `alien_last_error`) execute on **host `gs:`** (x86-64) and **host `x28`** (AArch64) with no active Alien TC (and inside `rt_lib_tc_destroy`, *after* `tc` itself is unmapped!). Using `call.ext.raw` emits a plain SysV / AAPCS64 / Darwin-ARM64 `call`/`bl` without touching `gs:`, `x28`, `hp`, `hl`, or `TC[70056]`.

**Verifier rules (`src/xa_air.aln`):**
1. Both ops are privileged; all operands and optional return must be raw types (`i64`, `ptr`, `f64`, `f32`): **never `val`**.
2. If `nfixed > 0` (variadic), every variadic operand (`idx >= nfixed`) MUST already be promoted (`i64`, `ptr`, or `f64`; `f32`/`i32` rejected fail-closed). When `nfixed > 0` and `argc == nfixed` (e.g., 2-arg `_open(path, O_RDONLY)` or `_fcntl(fd, F_GETFL)`), 0 bytes of variadic stack space are allocated.
3. `call.ext` is marked `may-safepoint`; `call.ext.raw` is `nogc` (only legal inside `noguard`/no-`val` routines).

**Shared Register Allocator Update (`src/xa_air_ra.aln`: explicitly owned in Wave 0!):**
1. In `xa-air-ra-bridge-inst`, add a dedicated `call.ext` branch setting:
   `clobbers = (append (xa-air-ra-tgt-all-caller target) (xa-air-ra-tgt-roots target))`
   (clobbers `rbx/r14/r15` on x86-64 and `x19..x22` on AArch64 in addition to all caller-saved GPRs/FPRs; SIMD values already spill across all calls). This forces `xa-air-ra` to spill EVERY `val` live across `call.ext` into the calling Alien function's counted GC stack frame before the call and reload it after!
2. In `xa-air-ra-bridge-build-uses-raw`, handle the **2 leading metadata operands** `(sym "...") (i nfixed)` for both `call.ext` and `call.ext.raw` so argument vreg indices map accurately.

**Backend lowering of `call.ext`:**
- **Outbound FP-chain & `hp`/`hl` flush** (when `lib-mode-p` is true or module has `export-c`):
  1. Push 2-qword segment node on stack: `{ prev_seg = TC[70056], outer_fp = fp }`; store `&node` into `TC[70056]`.
  2. Flush `hp -> TC[70016]`, `hl -> TC[70024]`.
  3. **On x86-64 `--lib` and standalone `--out-obj`**: save `my_tc` (`gs:[0]`) into a stack spill slot, restore host `old_gs = gs:[70032]` into `gs:` *before* loading `rdi..r9` (`wrgsbase` if `rt_has_fsgsbase != 0`, else `arch_prctl(ARCH_SET_GS, old_gs)`, keeping `rax/rcx/r11` clobber-safe). A standalone `--out-obj` keeps `old_gs` in a second spill slot and skips this step and the post-call restore when it is `0` (the host never set `gs:`), across both register-only and >6-GPR / >8-FPR stack-arg calls. Standalone SysV `rt_lib_enter` checks the main-thread stack anchor (`rt_sa_main_tc`/`rt_sa_main_sp_hi`, lock-free) and falls back to the registered live spawned-thread list (`rt_sa_thr_head` guarded by `rt_sa_thr_lock`, linked/unlinked by `rt_thr_pthread_start`), swapping `gs:` back to the Alien TC on `export-c`/`ffi-callback` re-entry when a non-zero `host_gs` is active while failing closed with `0` on foreign pthreads; trampolines skip overwriting `TC[70032]` and exit `gs:` writes whenever `old_gs == TC`.
  4. Load fixed args (`rdi..r9`/`xmm0..7` on x64 with `al = num_fp_args` if `nfixed > 0`; `x0..x7`/`d0..d7` on AArch64, and on Darwin/iOS with `nfixed > 0` and `argc > nfixed`, store variadic args `nfixed..` at `[sp + 0]`, `[sp + 8]`, ... in 16B-aligned stack space).
  5. Emit `call ext_sym` (`R_X86_64_PLT32`) or `bl ext_sym` (`R_AARCH64_CALL26` / `ARM64_RELOC_BRANCH26` with `_`).
  6. **Post-call restore**:
     - On x86-64 `--lib` and `--out-obj` (unless step 3 was skipped): preserve return `rax`/`xmm0` across `arch_prctl(ARCH_SET_GS, my_tc)` (or 1-instruction `wrgsbase` without clobbering `rax`/`xmm0`), then reload return reg.
     - Reload `hp = TC[70016]`, `hl = TC[70024]`.
     - Pop segment node: restore `TC[70056] = prev_seg`.

### 5.3 Reentrant GC Stack Walking Across Arbitrary C Frames (Soundness Proof)

Every `export-c` trampoline establishes:
1. A C-ABI outer frame saving C callee-saved regs (`rbx, rbp, r12..r15` on x64; `x19..x30, d8..d15` on AArch64): C's real `rbp`/`x29` is saved in a C-only slot, **never** linked into the Alien FP chain.
2. In a single non-allocating prologue block (before any `c-str`/`c-ptr` marshaling or allocation!), an inner **counted Alien trampoline frame** (`tramp_fp`) with:
   - `[tramp_fp] = 0` (**hard terminator**: GC NEVER dereferences any C frame, even under `-O2 -fomit-frame-pointer`!)
   - `[tramp_fp - 8] = M` (exact count of GC-rooted marshaled argument slots)
   - All `M` slots initialized to `7` (`nil`) before any safepoint!

**GC Walker Update** (`rt_gc_run`, `rt_w1s_gc_scan_all_roots_minor`, `rt_w1s_gc_scan_all_roots`, `rt_w1s_fwd_all_roots`):
Walk `cur_fp -> ... -> 0`, then iterate `seg = TC[70056]` (`while seg != 0`: walk `*(seg + 8) -> ... -> 0`; `seg = *(seg + 0)`). Because `call.ext` clobbers all callee-saved root registers (`rbx/r14/r15`, `x19..x22`), every live `val` in outer Alien frames sits in a counted GC slot and is guaranteed to be scanned and updated across arbitrary `C1 -> Alien1 -> C2 -> Alien2 -> GC` nesting!

### 5.4 Multi-Threaded `--lib` Concurrency, Linearizable Lifecycle, Unwind & Cleanup

1. **Serialized Cold-Path Lifecycle (`rt_lib_lifecycle_lock`) + Lock-Free Hot Path**:
   - Mutable `defvar` globals are compile-time rejected in `--lib` mode (`xa_mut_globals_start == xa_mut_globals_end`).
   - All library lifecycle state transitions (`init`, first-time thread `attach`, `detach`, thread-exit count decrement, and `shutdown`) are serialized by a single CAS spinlock **`rt_lib_lifecycle_lock`** (`.bss`, initially `0`, eliminating any reliance on OS-specific `PTHREAD_ONCE_INIT` magic constants!). Hot-path calls on already-attached threads take **zero locks**.
   - Global state words (all `.bss`, initially `0`):
     - `rt_lib_init_state`: `0 = uninit`, `1 = ready`, `-1 = init-failed`, `-2 = shut-down`
     - `rt_lib_tc_count`: exact count of currently attached host-thread TCs (`>= 0`, modified only under `rt_lib_lifecycle_lock`)
     - `rt_lib_tc_key`: `pthread_key_t` (valid **only** while `rt_lib_init_state == 1`)
     - `rt_lib_init_errbuf`: 256-byte static NUL-terminated error buffer (for init/attach failures)
     - `rt_perm_chunk_head`: singly-linked list head of `rt_perm_alloc` mmap slabs (first 16B of each slab stores `{ next_slab, slab_bytes }`, enabling complete zero-leak teardown on shutdown!)
   - **Initialization (`rt_lib_ensure_init_locked`, called only while holding `rt_lib_lifecycle_lock`)**:
     - If `rt_lib_init_state == 1`, return `0`. If `rt_lib_init_state != 0` (`-1` or `-2`), return `-1`.
     - Runs under a non-unwinding catch boundary (Alien traps never escape!):
       1. Detect CPU features (`CPUID+OSXSAVE+XGETBV` + `getauxval(AT_HWCAP2) & 2` on Linux x64; `getauxval(AT_HWCAP)` on Linux AArch64; baseline NEON on Apple Silicon, with compile-time LSE auto-enabled on macOS, iOS Simulator, and iOS `--minos >= 26` and ARMv8.0 LL/SC on iOS `< 26`).
       2. On Darwin/iOS: initialize all 64 futex parking buckets via `_pthread_mutex_init`/`_pthread_cond_init` (on failure: destroy initialized buckets, write `rt_lib_init_errbuf`, `store.rel(rt_lib_init_state, -1)`, return `-1`).
       3. Allocate a temporary init TC (`non-main = 0`, nursery allocated **without** `rt_nur_rsv_base` so `rt_freeze_const_globals` ALWAYS bypasses zero-copy `rt_w1s_promote_init_prefix` and deep-copies into `rt_perm_alloc`).
       4. Install catch frame on temp init TC and run `xa_init_program`. If it traps: copy message to `rt_lib_init_errbuf`, free temp init TC/nursery + any perm slabs + Darwin buckets, `store.rel(rt_lib_init_state, -1)`, return `-1`.
       5. Run extended `rt_freeze_const_globals` deep-copying into tracked `rt_perm_alloc` slabs:
          - `xa_const_globals_start..xa_const_globals_end`
          - `rt_static_roots_start..rt_static_roots_end` (`rt_val_t`, `rt_val_empty_str`, etc.)
          - All nursery/old-gen symbols still present in `rt_sym_buckets`
       6. Set `rt_const_frozen = 1`, `rt_multicore_active = 1` (`store.rel`), and unmap the temp init TC + nursery/old-gen via `rt_lib_tc_free(init_tc)`.
       7. Call `call.ext.raw pthread_key_create(&rt_lib_tc_key, rt_lib_tc_destroy)` **BEFORE** publishing ready state! On failure: tear down perm slabs + Darwin buckets, write `rt_lib_init_errbuf`, `store.rel(rt_lib_init_state, -1)`, return `-1`.
       8. Clear `rt_lib_init_errbuf[0] = 0`, commit **`store.rel(rt_lib_init_state, 1)`**, and return `0`.
   - **`<pfx>alien_lib_init()`**: acquires `rt_lib_lifecycle_lock`, calls `rt_lib_ensure_init_locked()`, releases lock, returns `0` or `-1`.
   - **Hot-Path vs. Cold-Path Thread-TC Acquisition & Quiescence Contract**:
     - **Fast path (zero locks)**: if `load.acq(rt_lib_init_state) == 1`, call `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`. If `tc != NULL`, proceed directly.
       *(Safety: for attached threads, `rt_lib_tc_count >= 1` stays positive until `rt_lib_tc_free(tc)` finishes, so `alien_lib_shutdown` fails closed with `-1` `EBUSY`. For unattached callers racing shutdown, the host quiescence precondition below applies: the host must quiesce all concurrent calls into the library before invoking `alien_lib_shutdown()` or `dlclose()`.)*
     - **Slow path (first call on thread, or pre-init/failed/shut-down)**: acquire `rt_lib_lifecycle_lock`:
       1. If `rt_lib_init_state == 0`, call `rt_lib_ensure_init_locked()`. If `rt_lib_init_state != 1`, release lock and fail closed with sentinel return.
       2. Re-check `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`; if `tc == NULL`:
          - Allocate fresh TC (`non-main = 1`, default 4 MiB nursery, `TC+504` from `rt_pal_stack_limit`). If allocation fails: write message to `rt_lib_init_errbuf`, release lock, return contained error sentinel.
          - Call `rc = call.ext.raw pthread_setspecific(rt_lib_tc_key, tc)`.
          - **If `rc != 0`**: call **`rt_lib_tc_free(tc)`** (does **NOT** decrement `rt_lib_tc_count`!), write message to `rt_lib_init_errbuf`, release lock, return contained error sentinel.
          - **If `rc == 0`**: increment `rt_lib_tc_count += 1` (still under `rt_lib_lifecycle_lock`), release lock, proceed with `tc`.
   - **Pre-init, attach-failure, & post-shutdown `alien_last_error()`**: `<pfx>alien_last_error()` checks `s = load.acq(rt_lib_init_state)`:
     - `s == 0` -> returns `NULL` (never touches `rt_lib_tc_key`).
     - `s == -1` or `s == -2` -> returns `rt_lib_init_errbuf` if `rt_lib_init_errbuf[0] != 0`, else `NULL`.
     - `s == 1` -> calls `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`; if `tc == NULL`, returns `rt_lib_init_errbuf` if `rt_lib_init_errbuf[0] != 0` (making failed first-thread attach errors observable!) else `NULL`; if `tc != NULL`, returns `NULL` if `*(tc + 70048) == 0`, else returns `(const char *)(tc + 65536)` (valid until next Alien call or detach on that thread).
2. **Complete Reentrant TC Save/Restore, Root Scrub & Fault Containment (`export-c` trampoline)**:
   - On every `export-c` entry, save on the trampoline stack:
     - `TC+208` (`catch-top`, reset to `0`), `TC+63392` (actor catch hook, reset to `0`), `TC+320` (`sandbox`, set to `3`), `TC+504` (`stack-limit`), unwind slots `TC+344, 352, 360, 376, 384, 392` (**explicitly preserving `TC+368` `orig_hl` untouched**), `TC+65496` (`arena-depth`), `TC+200` (`extra-argc`, zeroed), `TC+216` (`mv-count`), `TC+224` (`mv-marker`), `TC+70064` (`ffi-cleanup-top`), and on x86-64 caller's `old_gs` + previous `TC+70032`.
   - Clear `TC+70048` (`ffi-last-err = 0`) on entry.
   - Install catch target (`TC+344=tramp_fp`, `TC+352=tramp_sp`, `TC+360=tramp_catch_lbl`).
   - On **normal return**: run LIFO cleanup nodes back to saved `TC+70064`, restore all saved TC slots, set `TC+70048 = 0` (`ffi-last-err = 0`), flush `hp`/`hl`, decrement `ffi-depth`, restore `old_gs` (x64) and C callee-saved regs, return marshaled value.
   - On **trapped error (`tramp_catch_lbl`: strictly `nogc`!)**:
     1. Immediately **scrub root registers** (`rbx/r14/r15` on x64; `x19..x22` on AArch64) to `7` (`nil`) so no unwound garbage remains in root regs.
     2. Reload trampoline state strictly from `[tramp_fp + ...]` (never from `TC+376..392`).
     3. Copy/NUL-terminate error string in-place into `TC+65536` (`errbuf`) with **zero GC allocation** (safe even on OOM traps).
     4. Unwind arenas via **`rt_arena_unwind_to_depth(saved_arena_depth, 1)`** (`nogc`; exact signature in `src/xa_air_rt_w1_sys.aln`).
     5. Run LIFO cleanup chain back to saved `TC+70064` using raw `munmap` (`nogc`).
     6. Restore all saved TC slots, set **`TC+70048 = 1`**, flush `hp`/`hl`, decrement `ffi-depth`, restore `old_gs` (x64) and C callee-saved regs, return `0` / `0.0` / `NULL` sentinel.
   - **Foreign abnormal control flow**: Throwing C++ exceptions, `longjmp`, or POSIX thread cancellation across active Alien frames is explicitly Undefined Behavior (documented in `--emit-header`).
3. **Thread Detach, `rt_lib_tc_free` vs. `rt_lib_tc_destroy`, `alien_lib_shutdown()`, and `dlclose` Safety**:
   - **`rt_lib_tc_free(void *tc)`** (internal `noguard` + `no-tc` helper; does **NOT** modify `rt_lib_tc_count`!):
     - If `tc == NULL`, return.
     - Call `no-tc` helpers taking explicit `tc` (`rt_w2p_sbin_release_all_tc(tc)`, `rt_w1s_fut_weak_release_all(tc)`: never reading `gs:`/`x28` or writing `TC[224]`).
     - Release remset, old-gen, alt-old, nursery, and finally `tc` itself via `call.ext.raw munmap` (zero `tc`/`gs:`/`x28` reads after unmapping).
   - **`rt_lib_tc_destroy(void *tc)`** (`pthread_key` C-ABI thread-exit destructor, runs on host `gs:`/`x28`!):
     - If `tc == NULL`, return.
     - Call `rt_lib_tc_free(tc)`.
     - Acquire `rt_lib_lifecycle_lock`, decrement `rt_lib_tc_count -= 1`, release `rt_lib_lifecycle_lock`.
   - **`<pfx>alien_lib_thread_detach()`** (C-ABI, uses `call.ext.raw`):
     - Acquire `rt_lib_lifecycle_lock`.
     - If `rt_lib_init_state != 1`: release lock, return `0`.
     - `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`. If `tc == NULL`: release lock, return `0`.
     - If `*(tc + 70040)` (`ffi-depth`) `!= 0`: release lock, return `-1` (`EBUSY`).
     - Call `rc = call.ext.raw pthread_setspecific(rt_lib_tc_key, NULL)`. **If `rc != 0`: release lock and return `-1` WITHOUT freeing `tc` or decrementing `rt_lib_tc_count`** (prevents double-free).
     - Release `rt_lib_lifecycle_lock` **without decrementing `rt_lib_tc_count` yet** (keeping `rt_lib_tc_count >= 1` so concurrent `alien_lib_shutdown()` cannot tear down global resources while `rt_lib_tc_free` runs!).
     - Call `rt_lib_tc_free(tc)` outside the lock.
     - Re-acquire `rt_lib_lifecycle_lock`, decrement `rt_lib_tc_count -= 1`, release lock, return `0`.
   - **`<pfx>alien_lib_shutdown()`** (C-ABI, completely serialized under `rt_lib_lifecycle_lock`):
     - **Host Quiescence Precondition (documented in `--emit-header`)**: Just as POSIX requires before `dlclose()`, the host MUST quiesce all concurrent calls into the library (including unattached callers, `alien_lib_init()`, `alien_last_error()`, and `export-c` calls) and detach or join all worker threads before calling `<pfx>alien_lib_shutdown()` or `dlclose()`.
     - Acquire `rt_lib_lifecycle_lock`:
       - If `rt_lib_init_state == -2` (already shut down): release lock, return `0`.
       - If `rt_lib_init_state == 0` (never initialized) or `-1` (init failed): `store.rel(rt_lib_init_state, -2)`, release lock, return `0`.
       - If `rt_lib_init_state == 1`:
         - If `rt_lib_tc_count != 0`: release lock, return `-1` (`EBUSY`: active or still-detaching threads remain).
         - Commit `store.rel(rt_lib_init_state, -2)`.
         - Call `call.ext.raw pthread_key_delete(rt_lib_tc_key)` (zero leaked `pthread_key_t` across `dlopen`/`dlclose` cycles).
         - Walk `rt_perm_chunk_head` and `call.ext.raw munmap` every permanent allocator slab (resetting `rt_perm_ptr/end/chunk_head = 0`, zero leaked permanent mappings).
         - On Darwin/iOS: call `_pthread_cond_destroy` and `_pthread_mutex_destroy` on all 64 futex parking buckets.
         - Release `rt_lib_lifecycle_lock`, return `0`.

---

## 6. Phase 1C: ELF64 Relocatable Object Emitter (`src/xa_obj_elf.aln`)

### 6.1 Bypassing x86-64 Preassembled Templates in `--out-obj` Mode

`src/xa_air_rt_x64_tmpl.aln` stays strictly for the static zero-libc `--out-elf` fast path. When compiling `--out-obj` on `x86-64-linux`, the compiler lowers reachable Alien-S runtime routines live through AIR-L (identical to AArch64), guaranteeing full relocation provenance and `--lib` PAL/`gs:` support with zero template-table changes.

### 6.2 ELF64 `ET_REL` Section, Symbol, and Relocation Contract

New Stage-0 module **`src/xa_obj_elf.aln`** (`EM_X86_64=62` and `EM_AARCH64=183`):

**Exact Section Table (10 sections):**
`[0] SHT_NULL`, `[1] .text` (`ALLOC|EXECINSTR`, align 16), `[2] .data` (`ALLOC|WRITE`, align 16), `[3] .bss` (`SHT_NOBITS`, `ALLOC|WRITE`, align 16, `sh_size = bss_size`), `[4] .rela.text` (`sh_link=6, sh_info=1`), `[5] .rela.data` (`sh_link=6, sh_info=2`), `[6] .symtab` (`sh_link=7, sh_info=first_global_idx`), `[7] .strtab`, `[8] .shstrtab`, `[9] .note.GNU-stack` (`SHT_PROGBITS, flags=0, size=0`).

**Deterministic Symbol Table Contract:**
1. Index `0`: `STN_UNDEF`.
2. Indices `1..3`: `STT_SECTION` (`STB_LOCAL`) for `.text`, `.data`, `.bss`.
3. Local symbols (`STB_LOCAL`): emitted deterministically for every entry in `ObjBundle.local-defs` (which MUST contain every internal label referenced by any `text-reloc` or `data-reloc`, plus the root-range anchors `rt_static_roots_start`/`_end`, `xa_const_globals_start`/`_end`, `xa_mut_globals_start`/`_end`, `xa_bss_base`, and internal function debug symbols with accurate `st_size`). Zero `SHN_COMMON` symbols ever emitted.
4. Global defined symbols (`STB_GLOBAL`, `STV_DEFAULT`, starting at `sh_info`): in `--lib` mode, ONLY user `(export-c ...)` symbols (`STT_FUNC`) and the emitted lifecycle exports (6 core on all targets, plus 13 hosted POSIX native `ext-bytes` exports); in exe `.o` mode, `main` (`STT_FUNC`).
5. Undefined external symbols (`STB_GLOBAL`, `SHN_UNDEF`, `STT_NOTYPE`): deduplicated sorted list of every `call.ext` / `call.ext.raw` symbol referenced.

**Exact Relocation Rules (Fail-Closed Overflow & Bounds Checks):**
- **x86-64**:
  - External `call ext`: `R_X86_64_PLT32` (4), `sym = ext_idx`, `addend = -4`.
  - Cross-section / internal RIP-relative (`lea-rip`, `mov-rrip`, `mov-ripr`): `R_X86_64_PC32` (2), `sym = sec_sym (.text/.data/.bss)` (`.text` covers `lea-rip` taking addresses of internal callbacks such as `rt_lib_tc_destroy`), **`addend = target_sec_off - (next_insn_off - reloc_off)`**.
  - `.data` `.quad lbl`: `R_X86_64_64` (1), `sym = sec_sym (.text/.data/.bss)`, `addend = target_sec_off`.
- **Fail-closed symbol resolution**: both `xa_obj_elf` and `xa_obj_macho` verify that every internal relocation target exists in `ObjBundle.local-defs`, raising an explicit compile error naming the missing symbol if absent.
- **AArch64**:
  - External `bl ext` / `b ext`: `R_AARCH64_CALL26` (283) / `R_AARCH64_JUMP26` (282), `addend = 0`.
  - `adrp-lbl` / `adrp-add-lbl` / `adrp-ldr-lbl` / `adrp-str-lbl`:
    - `adrp` -> `R_AARCH64_ADR_PREL_PG_HI21` (275), `sym = sec_sym`, `addend = target_sec_off + imm_addend`.
    - `add` -> `R_AARCH64_ADD_ABS_LO12_NC` (277), `sym = sec_sym`, `addend = target_sec_off + imm_addend`.
    - `ldr`/`str` -> `R_AARCH64_LDST64_ABS_LO12_NC` (286, 8B align), `LDST32` (285, 4B align), `LDST16` (284, 2B align), `LDST8` (278, 1B align: no alignment constraint), selected by instruction size field; fail-closed if misaligned or unknown form.
  - `.data` `.quad lbl`: `R_AARCH64_ABS64` (257), `sym = sec_sym`, `addend = target_sec_off`.
- **Code model**: small PIC (`±2 GiB` `.text`/`.data`/`.bss`); emitter checks bounds and fails closed if any section or relocation addend overflows.

---

## 7. Phase 2: Mach-O 64-bit ARM64 Object Emitter (`src/xa_obj_macho.aln`)

Verified directly against reference output from `clang --target=arm64-apple-macos14.0 -O2 -c` inspected via `/opt/llvm/bin/llvm-readobj` and `/opt/llvm/bin/llvm-objdump`.

### 7.1 Exact File & Segment Layout (`MH_OBJECT`)

```text
[0x000] mach_header_64 (32 B):
          magic=0xFEEDFACF, cputype=0x0100000C (ARM64), cpusubtype=0,
          filetype=1 (MH_OBJECT), ncmds=4, sizeofcmds=440, flags=0x2000 (MH_SUBSECTIONS_VIA_SYMBOLS)
[0x020] LC_SEGMENT_64 (cmd=0x19, cmdsize=312 = 72 + 3*80):
          segname="", vmaddr=0, vmsize=bss_addr + bss_size,
          fileoff=480 (align16(32+440)), filesize=(data_off + data_sz) - 480,
          maxprot=7, initprot=7, nsects=3, flags=0
        Section 1: __TEXT,__text  addr=0,          size=text_sz, offset=480,      align=4 (16B),
                   reloff=trel_off, nreloc=N_trel, flags=0x80000400 (PURE|SOME_INSTRUCTIONS)
        Section 2: __DATA,__data  addr=data_addr,  size=data_sz, offset=data_off, align=4 (16B),
                   reloff=drel_off, nreloc=N_drel, flags=0x0 (S_REGULAR)
        Section 3: __DATA,__bss   addr=bss_addr,   size=bss_sz,  offset=0,        align=4 (16B),
                   reloff=0,        nreloc=0,      flags=0x1 (S_ZEROFILL)
        where: data_addr = align16(text_sz), data_off = 480 + data_addr,
               bss_addr  = align16(data_addr + data_sz).
        (Note: even when data_sz == 0, the align16(text_sz)-text_sz padding bytes are emitted
         before relocations so filesize = (data_off + data_sz) - 480 stays exact.)
[0x158] LC_BUILD_VERSION (cmd=0x32, cmdsize=24):
          platform = 1 (macOS) | 2 (iOS) | 7 (iOS-sim), minos = packed, sdk = 0 (or --sdk-version), ntools = 0
[0x170] LC_SYMTAB (cmd=0x02, cmdsize=24):
          symoff=sym_off, nsyms=N_loc+N_extdef+N_undef, stroff=str_off, strsize=str_sz
[0x188] LC_DYSYMTAB (cmd=0x0B, cmdsize=80):
          ilocalsym=0, nlocalsym=N_loc,
          iextdefsym=N_loc, nextdefsym=N_extdef,
          iundefsym=N_loc+N_extdef, nundefsym=N_undef
[0x1D8] 8-byte pad -> [0x1E0 = 480] __TEXT,__text bytes
        -> pad to align16 -> __DATA,__data bytes
        -> align8 -> __text relocations (8B each)
        -> __data relocations (8B each)
        -> align8 -> nlist_64 symbol table (16B each)
        -> strtab (starts with "\0", NUL-terminated, padded to align8)
```

*(Note on `MH_SUBSECTIONS_VIA_SYMBOLS` (`0x2000`): the emitter enables Apple `ld64 -dead_strip` atom splitting safely without breaking GC root ranges or intra-section branches:
- **Single-atom `__DATA,__data` and `__DATA,__bss`**: only offset 0 is a primary atom (`n_desc = 0`); every subsequent data/bss symbol carries `N_ALT_ENTRY` (`0x0200`), keeping contiguous GC root ranges (`rt_static_roots_start..end`, `xa_const_globals_start..end`, `xa_mut_globals_start..end`) and jump tables intact.
- **Automatic offset-0 section anchors**: any non-empty section that has symbols only at `off > 0` receives a synthesized local `l_xa_*` primary anchor at offset 0 so `ld64` never leaves leading bytes unowned.
- **`__TEXT,__text` atom analysis and `ARM64_RELOC_BRANCH26` synthesis**: `xa-macho-analyze-text` scans `__text` once to merge candidates across fall-throughs and non-relocatable PC-relative instructions (`B.cond`, `BC.cond`, `CBZ`/`CBNZ`, `TBZ`/`TBNZ`, `LDR` literal, `ADR`, and `B`/`BL` to non-symbol targets). Every non-root or duplicate-offset text symbol is marked `N_ALT_ENTRY` (`0x0200`). Cross-atom `B`/`BL` instructions to known symbols have their `imm26` zeroed and receive synthesized `ARM64_RELOC_BRANCH26` relocations. Cross-function 19-bit `B.cond` branches to shared runtime handlers (such as `rt_stack_overflow`) legitimately merge spans because Mach-O has no 19-bit conditional branch relocation; Alien already tree-shakes unreachable functions at compile time via `--shake`.
- **Fail-closed unaligned-text handling**: if `__text` length or any text symbol offset is not 4-byte aligned, the emitter fails closed to a single primary atom at offset 0, marks every other text symbol `N_ALT_ENTRY`, and skips `BRANCH26` patching.)*

### 7.2 Exact Mach-O ARM64 Relocations (Verified Against Clang/LLVM Reference)

- **Symbol model**: Emit one local `N_SECT` symbol (`n_type = 0x0E`, no `N_EXT`, `n_sect = 1|2|3`, `n_value = sec_addr + sec_off`, e.g., `l_xa_0`, `l_xa_1`, ...) for every entry in `ObjBundle.local-defs` referenced by any relocation (so `addend == 0` in nearly all cases, eliminating 24-bit `ARM64_RELOC_ADDEND` overflow). External defined symbols (`n_type = 0x0F`, `N_SECT | N_EXT`) and undefined symbols (`n_type = 0x01`, `N_UNDF | N_EXT`) carry the Darwin leading `"_"` prefix.
- **Ordering (verified from `clang --target=arm64-apple-macos14.0`)**:
  - Relocations in every section MUST be emitted in **strict descending `r_address` order**.
  - Whenever an instruction carries a non-zero addend, emit **`ARM64_RELOC_ADDEND` (`type=10, pcrel=0, len=2, extern=0, r_symbolnum=addend24`)** at the **lower array index** (immediately preceding `PAGE21` or `PAGEOFF12`) with the **identical `r_address`**.
- **Exact Relocation Types (`r_extern = 1` indexes `nlist_64` for both local `N_SECT` and external symbols, matching `clang`):**
  - `bl _ext` / `b _ext`: `ARM64_RELOC_BRANCH26` (`type=2, pcrel=1, len=2, extern=1, sym=ext_idx`), insn imm26 = `0`.
  - `adrp rd, lbl`: optional `ARM64_RELOC_ADDEND` + `ARM64_RELOC_PAGE21` (`type=3, pcrel=1, len=2, extern=1, sym=lbl_idx`), insn imm = `0`.
  - `add/ldr/str rd, [rn, lbl@PAGEOFF]`: optional `ARM64_RELOC_ADDEND` + `ARM64_RELOC_PAGEOFF12` (`type=4, pcrel=0, len=2, extern=1, sym=lbl_idx`), insn imm12 = `0` (8B aligned for 64-bit `ldr`/`str`).
  - `.quad lbl + addend` in `__DATA,__data`: `ARM64_RELOC_UNSIGNED` (`type=0, pcrel=0, len=3 (8B), extern=1, sym=lbl_idx`), with **64-bit `addend` stored directly in the 8-byte data slot**.

### 7.3 Darwin Standalone Entrypoint (`_main`)

On `aarch64-apple-darwin` (non-`--lib`), emit `_main(int argc, char **argv)` (C ABI: `x0=argc, x1=argv` from `dyld`), saving `x19..x30`, initializing the 64-bucket futex parking table, allocating TC via `_mmap`, setting `x28=tc`, computing stack limit via `_pthread_get_stackaddr_np`/`_pthread_get_stacksize_np`, running `xa_init_program` and `xa-cli-main` / `--call`, restoring `x19..x30`, and returning exit code in `w0`.

---

## 8. Wave 0 Interface Freeze & Parallel Agent Swarm Plan

Execution proceeds in **3 structured waves** with **strictly disjoint file ownership**:

### Wave 0 (Coordinator, Sequential: Frozen Shared Interfaces on `feat/mt-wave0-base`)
Lands compile-verified, Stage-0-compliant shared definitions so WS-1..WS-4 branch off Wave 0 with **100% frozen contracts**:
1. **`src/xa_air.aln`**:
   - Target descriptors: `(xa-tgt-lookup name)` -> `#(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)` + accessors (`xa-tgt-name`, `xa-tgt-isa`, `xa-tgt-os`, `xa-tgt-obj-fmt`, `xa-tgt-sym-pfx`, `xa-tgt-macho-plat`, `xa-tgt-impl-chain`, `xa-tgt-darwin-p`, `xa-tgt-ios-p`).
   - AIR ops `call.ext` (privileged, `may-safepoint`, raw args/ret, promoted-only variadic tail) and `call.ext.raw` (privileged, `nogc`, no TC access).
   - Capability mask widened to `0..1023` (`!ffi` = `512`).
   - FFI TC slots `ffi-saved-hp` (`70016`) through `ffi-tramp-prev` (`70072`) registered in `xa-air-tc-slot-info` (+ overlap self-test).
2. **`src/xa_air_ra.aln` (explicitly owned in Wave 0!)**:
   - `xa-air-ra-bridge-inst`: `call.ext` clobbers `(append (xa-air-ra-tgt-all-caller target) (xa-air-ra-tgt-roots target))`; `call.ext.raw` clobbers `(xa-air-ra-tgt-all-caller target)`.
   - `xa-air-ra-bridge-build-uses-raw`: skip both leading metadata operands `(sym "...") (i nfixed)` for `call.ext` and `call.ext.raw`.
3. **Frozen FFI Descriptor Tuples (`src/xa_ffi_abi.aln` stub header)**:
   - Extern decl: `(list 'extern-c alien-name c-sym params-typed ret-type)` where each param is `(name . ffi-ty-str)`.
   - Export decl: `(list 'export-c c-sym alien-fn params-typed ret-type)`.
4. **Frozen Unified Relocatable Object Bundle (`src/xa_obj_elf.aln` & `src/xa_obj_macho.aln` stubs)**:
   ```lisp
   ;; ObjBundle = #(arch os obj-fmt lib-p lib-pfx minos sdk text-bytes data-bytes bss-size
   ;;               text-relocs data-relocs local-defs global-defs ext-syms)
   ;; text-reloc = #(off kind sym-kind sym-name addend next-off)
   ;;   kind in '(x64-plt32 x64-pc32 a64-call26 a64-jump26 a64-adrp a64-add-lo12
   ;;             a64-ldst64-lo12 a64-ldst32-lo12 a64-ldst16-lo12 a64-ldst8-lo12)
   ;;   sym-kind in '(ext text data bss)
   ;; data-reloc = #(off sym-kind sym-name addend)   ;; always 64-bit pointer reloc
   ;; local-def  = #(name sec off size kind)         ;; REQUIRED for every internal label in text/data relocs
   ;; global-def = #(c-name sec off size kind)       ;; unprefixed logical C name (Mach-O adds '_')
   ;; ext-sym    = logical-c-name-str                ;; unprefixed logical C name (Mach-O adds '_')
   ```
   - `xa-obj-elf-emit (bundle) -> str`
   - `xa-obj-macho-emit (bundle) -> bytes-list`
5. **Module Options (`xa-cflags` / `xa-cmod`)**: shared query helpers (`xa-cmod-target-desc`, `xa-cmod-out-obj-p`, `xa-cmod-lib-mode-p`, `xa-cmod-lib-prefix`, `xa-cmod-minos`, `xa-cmod-sdk-ver`) so WS-1..WS-4 never conflict on `xa_comp_mod.aln`.

### Wave 1 (4 Parallel Neon Workers on Isolated Worktrees Branched Off Wave 0: Strictly Disjoint Files!)

- **WS-1: Frontend, `!ffi`, AIR Lowering & Header Gen:**
  - **Branch / Worktree:** `feat/mt-ws1-frontend`
  - **Strictly Disjoint Owned Files:** `src/xa_comp_mac.aln`, `src/xa_comp_caps.aln`, `src/xa_air_lower.aln`, `src/xa_ffi_abi.aln`, `tools/bootstrap/stage0_vm.c`
  - **Concrete Deliverables & Self-Tests:** `!ffi` (bit 9) in analysis/typecheck/Stage-0, `(extern-c ...)` / `(export-c ...)` parsing/validation/typechecking, `ffi-*` builtins, lowering to `call.ext`, C99 `--emit-header` generator, pure unit tests
- **WS-2: OS PAL (Linux + Darwin/iOS `libSystem`) & Reentrant GC Walk:**
  - **Branch / Worktree:** `feat/mt-ws2-pal`
  - **Strictly Disjoint Owned Files:** `src/xa_air_rt_pal.aln`, `src/xa_air_rt.aln`, `src/xa_air_rt_w1_data.aln`, `src/xa_air_rt_w1_sys.aln`, `src/xa_air_rt_w2_par.aln`, `src/xa_air_rt_w2_sb.aln`
  - **Concrete Deliverables & Self-Tests:** Hierarchical `(impl ...)` chain dispatch, complete `rt_pal_*` (Linux static, Linux `--lib`, Darwin, iOS with verified flags/4-class errnos/144B `stat`/64-bucket `pthread_mutex+cond` parking table), GC walker `TC[70056]` FP-segment hop, linearizable `rt_lib_lifecycle_lock` init/attach/detach/shutdown + tracked `rt_perm_chunk_head` teardown + full freeze of `xa_const_globals`/`rt_static_roots`/`rt_sym_buckets`, `rt_lib_tc_free`/`rt_lib_tc_destroy` (`no-tc`), sandbox `"all"=191` & `"ffi"` rejection
- **WS-3: ELF64 `.o` Writer + x86-64 `call.ext` & C-Export Trampoline:**
  - **Branch / Worktree:** `feat/mt-ws3-x64-elf`
  - **Strictly Disjoint Owned Files:** `src/xa_obj_elf.aln`, `src/xa_ir_asm.aln`, `src/xa_be_x64.aln`
  - **Concrete Deliverables & Self-Tests:** Full ELF64 `ET_REL` emitter (`EM_X86_64` & `EM_AARCH64` + `.note.GNU-stack`), x86-64 reloc-collecting stream emitter (bypassing templates for `--out-obj`), `call.ext` & `call.ext.raw` (`FSGSBASE`/`arch_prctl` `gs:` save/restore, FP-segment push/pop), x86-64 `export-c` trampoline (`[tramp_fp]=0`, root scrub, `rt_arena_unwind_to_depth`) + `readelf`/`gcc` unit tests
- **WS-4: Mach-O 64-bit `.o` Writer + AArch64 `call.ext` / Darwin Trampolines:**
  - **Branch / Worktree:** `feat/mt-ws4-a64-macho`
  - **Strictly Disjoint Owned Files:** `src/xa_obj_macho.aln`, `src/xa_be_a64.aln`
  - **Concrete Deliverables & Self-Tests:** Full Mach-O `MH_OBJECT` emitter (verified against `clang`/`llvm-readobj`/`llvm-objdump`), AArch64 reloc-collecting emitter (for both ELF `.o` and Mach-O `.o`), AArch64 `call.ext` & `call.ext.raw` (Darwin promoted variadic stack args, FP-segment push/pop, `x18` preserved), AArch64 `export-c` trampoline (`[tramp_fp]=0`, root scrub) + Darwin `_main`

### Wave 2 (Integration + WS-5 Parallel Tools/Tests/Docs + Independent Red-Team Reviews)

1. **Integration merge** (Coordinator): Merge WS-1..WS-4 onto latest `origin/main`, wire `src/xa_comp_mod.aln` & `Makefile` (`COMPILER_MODULES`), assemble `src/xa_compiler_all.aln`, regenerate `src/xa_air_rt_x64_tmpl.aln`, verify exact **Stage-2 == Stage-3** fixed point!
2. **Parallel WS-5A (CLI & Tool Parity)** + **WS-5B (Phase 1 & Phase 2 E2E Test Suites + Docs)**:
   - **WS-5A**: `tools/xa_cli.aln`, `tools/xa_xao_linker.aln` (incl. dedup + scanner version bump), `tools/xa_fmt.aln`, `tools/xa_render.aln`, `tools/xa_lean.aln` (preserving pure proofs on `export-c` targets), `tools/xa_verify.aln`, `tools/xa_eval_ext.aln`, `tools/xa_air_eval.aln`, `tools/xa_ir_verify.aln`.
   - **WS-5B**: Live C/pthreads/`-O2 -fomit-frame-pointer`/`gs:`/reentrant-GC/fault-containment/dual-`.a`/`dlopen`-`dlclose` Linux `.o`/`.a`/`.so` test harness, Mach-O `llvm-readobj`/`llvm-objdump`/`llvm-ar` + `clang` differential test harness, Darwin PAL AIR-verifier gate, and docs (`docs/MULTI-TARGET.md`, `docs/AIR.md`, `docs/cli-and-tooling.md`, `docs/language-guide.md`, `docs/internals.md`).
3. **Mandatory Adversarial Red-Team Review Gate**: Spin up independent read-only adversarial reviewers (Neon + cross-model) over the full merged diff before pushing to `origin/main`.
