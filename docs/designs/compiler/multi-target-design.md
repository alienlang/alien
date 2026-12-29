# Alien Multi-Target & C-ABI Design (Phases 1 & 2)

**Status**: Approved (unanimous, after 5 rounds)
**Date**: 2026-12-04
**Base Commit**: `0e5c10d3` (`origin/main`)
**Scope**:
- **Phase 1**: OS Platform Abstraction Layer (`PAL`), standard ELF64 relocatable object output (`.o`, enabling `.a` staticlibs and `.so` shared libraries on `x86-64-linux` and `aarch64-linux`), and C-ABI export/import (`export-c`, `extern-c`, `!ffi`, `--emit-header`).
- **Phase 2**: Apple Silicon targets (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`) via a native Mach-O 64-bit relocatable object emitter (`MH_OBJECT`) and a public-ABI `libSystem` PAL.

## 1. Goals, Non-Goals, and Hard Invariants

**Goals:**

1. Leave Linux-only standalone executables behind while keeping the static zero-libc Linux ELF64 default untouched.
2. Compile modules directly to relocatable `.o` with **zero external assembler** (`as`/`clang`/`gcc` never required), ready for `ar`/`libtool` (`.a`) or `ld`/`cc`/`ld64` (`.so`/`.dylib`/executables) for C, C++, Rust, Swift (`ExactKit`), Python (`ctypes`), and Android JNI hosts.
3. Opt-in in-process C interop (`extern-c` / `export-c` + `!ffi`) with sound GC rooting across reentrant C frames (even under `-O2 -fomit-frame-pointer`), sound multi-threaded library execution, explicit LIFO cleanup on unwind, and fault containment (Alien traps never unwind through foreign frames or exit the host).
4. Native macOS Apple Silicon (`aarch64-apple-darwin`) and iOS (`aarch64-apple-ios`, `aarch64-apple-ios-sim`) using only Apple's public `libSystem` ABI (zero raw `svc #0x80` syscalls, zero private SPIs such as `__ulock_wait`).
5. Freeze shared interfaces in a small **Wave 0** commit so a swarm can implement Phases 1 and 2 concurrently on disjoint files.

**Non-Goals (Deferred to Later Phases):** Windows (`x86_64-pc-windows-msvc` / COFF / Win32 PAL) and WebAssembly (`wasm32` / WasmGC); `x86_64-apple-darwin` (Apple Silicon is the sole macOS ISA in Phase 2); final Mach-O executable/dylib linking, chained fixups, or code-signing inside Alien (delegated to `ld64`/`clang`/`codesign`).

- Also deferred: passing moving heap objects (`val`) by raw pointer into C, and user-defined variadic `extern-c` calls (internal PAL uses `call.ext` variadics only for promoted 64-bit args on `_open`/`_fcntl`/`_ioctl`); the ACR (`--acr`) `kqueue` reactor on Darwin (Phase 2A covers core runtime and stock `pthread`-backed actors/fork-join; `--acr` fails closed on Darwin/iOS until Phase 2B).

**Hard Invariants (Must Never Regress):**

1. **Zero external dependencies for default Linux builds**: `alien --file app.aln --out-elf app` on `x86-64-linux` and `aarch64-linux` stays 100% static, zero-libc, zero-`as`/`ld`/`cc`, with unchanged performance and zero bloat (`xa_air_rt_x64_tmpl.aln` stays dedicated to this path).
2. **Stage-0 compliance & exact fixed point**: every new `src/xa_*.aln` module follows Stage-0 rules (`xa-` prefix, zero non-tail direct self-recursion, no sibling collisions, assembled into `src/xa_compiler_all.aln`), cold-bootstraps via `tools/bootstrap/stage0_vm.c`, and preserves byte-for-byte **Stage-2 == Stage-3** (as in `Makefile`).
3. **Differential & proof integrity**: `-O1 == -O2 == GC64K` on x86-64 and AArch64; `--caps none` cannot use `!ffi`; Lean 4 proofs (`make verify`, 0 `sorry`) stay sound, keep pure proofs on pure `def` targets of `export-c`, and treat `extern-c` / `ffi-*` as opaque `!ffi` effects.
4. **Zero `TEXTREL` & non-executable stack**: ELF `.o` uses pure PIC codegen (no absolute code relocations) and always includes `.note.GNU-stack` (`flags=0`).
5. **Host process hygiene in `--lib` mode**: init never installs process-global signal handlers (no `SIGPIPE` `SIG_IGN`) and user traps never call `exit_group`/`_exit`.

## 2. Target Triple Model & CLI Surface

### 2.1 Canonical Target Descriptors

The 2-way ISA string becomes an 8-slot target descriptor vector `xa-tgt` (frozen in Wave 0): `#(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)`. Per target: accepted aliases; `isa` / `os` / `obj-fmt` / `sym-pfx` / `macho-plat`; compile-time denied features; `impl-chain`.

- **`x86-64-linux` *(default)*** (`x86_64-linux`): `"x86-64"` / `"linux"` / `"elf64"` / `""` / `0`; denies none; `("x86-64-linux" "linux" "x86-64" "portable")`.
- **`aarch64-linux`** (`arm64-linux`): `"aarch64"` / `"linux"` / `"elf64"` / `""` / `0`; denies none; `("aarch64-linux" "linux" "aarch64" "portable")`.
- **`aarch64-apple-darwin`** (`aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`): `"aarch64"` / `"darwin"` / `"macho64"` / `"_"` / `1` (`PLATFORM_MACOS`); denies `--out-elf`, `--safe-jit` (`--acr` builds a Mach-O `--out-obj` with the kqueue reactor); `("aarch64-apple-darwin" "darwin" "apple" "aarch64" "portable")`.
- **`aarch64-apple-ios`** (`arm64-ios`): `"aarch64"` / `"ios"` / `"macho64"` / `"_"` / `2` (`PLATFORM_IOS`); denies `--out-elf`, `!jit`, `!exec`, non-`--lib`; `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`.
- **`aarch64-apple-ios-sim`** (`arm64-ios-sim`): `"aarch64"` / `"ios-sim"` / `"macho64"` / `"_"` / `7` (`PLATFORM_IOSSIMULATOR`); denies `--out-elf`, `!jit`, `!exec`, non-`--lib`; `("aarch64-apple-ios-sim" "ios-sim" "ios" "apple" "aarch64" "portable")`.

**Additional compile-time fail-closed gates:**

- `x86-64-linux` / `aarch64-linux` with `--out-elf` (static zero-libc) rejects `(extern-c ...)`, `!ffi`, and `--lib` (diagnostic instructs `--out-obj <path.o>`).
- `--lib` on any target rejects mutable `defvar` globals (zero mutable globals invariant; Section 5.4).
- `aarch64-apple-ios` / `aarch64-apple-ios-sim` keep `_posix_spawn`, `_NSGetExecutablePath`, `MAP_JIT`, `_pthread_jit_write_protect_np`, and `_sys_icache_invalidate` strictly in `"darwin"` arms (never shared `"apple"` arms), so they are **never emitted** on `ios` or `ios-sim`.

### 2.2 New CLI & Compiler Flags

Added to `tools/xa_cli.aln`, `src/xa_comp_mod.aln`, and `src/xa_air_rt_w1_sys.aln`:

- `--out-obj <path>`: emit a relocatable `.o` (ELF64 `ET_REL` on Linux, Mach-O `MH_OBJECT` on Apple) with zero external tools.
- `--lib`: library mode (valid only with `--out-obj`; implied on `aarch64-apple-ios*`). Omits `_start`/`_main`, keeps internal symbols local, tree-shakes unused CLI/REPL routines, and exports only user `(export-c ...)` symbols plus the 6 core lifecycle/ABI exports (and 13 R2 `ext-bytes` host-mapping exports on hosted POSIX native targets unless shaken under `-Os` when `ext-bytes` is unused):
  - `<pfx>alien_abi_version(void) -> uint32_t` (returns `1`); `<pfx>alien_lib_init(void) -> int32_t` (`0` = ok, `-1` = failed); `<pfx>alien_lib_thread_detach(void) -> int32_t` (`0` = ok, `-1` = busy or TLS error).
  - `<pfx>alien_lib_thread_trim(void) -> int64_t` (idle/memory-pressure hook): advised bytes `>= 0`, or `-1` if uninitialized, active, or OOM; on Win64 `-1` if uninitialized/active and `0` when idle.
    - POSIX/Apple: quiescent major GC when nursery or tenured growth exceeds `clamp(idle_live / 8, 64 KiB, 4 MiB)` or after tenured root drops, then advise unused pages past a 256 KiB warm floor.
    - Wrapping a value in a retaining cons is a 0-GC no-op; direct drops of LOS, `>= 64 KiB` old-gen, `>= 64 KiB` `sbin`, `>= 64 KiB`/LOS-backed `ext-bytes` (different backing), and `>= 64 KiB` map/vec shrinks probe immediately; opaque container updates back off exponentially up to every 32 trims until a profitable dirty probe, major GC, or allocation growth resets backoff.
  - `<pfx>alien_lib_shutdown(void) -> int32_t` (`0` = ok, `-1` = active attached threads remain); `<pfx>alien_last_error(void) -> const char *` (NUL-terminated message or `NULL`).
- `--lib-prefix <ident>`: ASCII identifier `^[A-Za-z_][A-Za-z0-9_]*$` (default `""`). **Frozen scope**: applies **ONLY** to emitted lifecycle exports (6 core on all targets plus 13 hosted POSIX native R2 `ext-bytes` exports when not shaken under `-Os`); user `(export-c "c_name" ...)` and `(extern-c ...)` names are **never** prefixed.
- `--emit-header <path>`: deterministic C99/C++-guarded `.h` declaring the prefixed lifecycle exports (6 core, plus the 13 hosted POSIX native R2 `ext-bytes` declarations) and every `(export-c ...)`. Under `--lib -Os` without `ext-bytes` use, the 13 definitions are shaken, so hosts link those symbols only when `ext-bytes` is enabled or at `-O1`/`-O2`.
- `--minos <major.minor[.patch]>`: overrides `LC_BUILD_VERSION.minos` (defaults `14.0.0` macOS, `16.0.0` iOS / iOS Simulator). `--sdk-version <major.minor[.patch]>`: optional `LC_BUILD_VERSION.sdk` (default **`0` = `n/a`**, as `clang --target=arm64-apple-macos14.0`; never guessed from `minos`).
- `--link-exe <path>` / `--link-shared <path>` / `--link-staticlib <path>` *(convenience in `alien` CLI only)* with repeatable `--link-lib <name>` (`-l<name>`) and `--link-dir <dir>` (`-L<dir>`): emits a temp `.o` via `--out-obj` and runs host `cc` / `ar` (Linux `--link-exe`/`--link-shared` pass `-pthread`); fails cleanly if `cc`/`ar` is absent; never invoked by `alien-compiler`.

**Linux host linking contract for `--out-obj --lib` artifacts:** Linux `--lib` `.o`/`.a` reference POSIX libc/pthread symbols (`pthread_key_create`, `pthread_key_delete`, `pthread_getspecific`, `pthread_setspecific`, `pthread_create`, `pthread_self`, `pthread_getattr_np`, `pthread_attr_getstack`, `pthread_attr_destroy`, `getauxval`, `clock_gettime`). The fork handler registration imports `__register_atfork`, `pthread_atfork`, `__dso_handle`, `malloc` and `free` (Android: only the first and third) as weak GOT symbols, so a host without a libc still links.
- Objects with a C `main` (no `--lib`) also import the libc environment pointer as a weak symbol loaded from the GOT (`__environ` on Linux glibc/musl, in the reserved namespace so a separate C object defining `environ` never collides; `environ` on Android Bionic). The runtime reads it on every use (`rt_pal_envp`), so runtime settings and, on Linux, children see `setenv`, `unsetenv` and `clearenv` calls (Android rejects `!exec`). Without a libc the symbol resolves to `0` and the kernel vector after `argv` is used. Inside the compiler the imports are named `__environ@GOT` and `environ@GOT`, so on Linux an `extern-c` function named `environ` stays an ordinary global import that can come from an archive, while a program declaring the exact GOT name of its target (`__environ` on Linux, `environ` on Android) fails closed at compile time rather than colliding with the libc environment pointer. `rt_cli_envp` stays `0` in every C-hosted build, so CPU feature probes use `getenv` and `getauxval`.
- Linux hosts must link with `-pthread` (and `libc`); on macOS/iOS all required symbols live in `libSystem` (`-lSystem`, linked automatically by `clang`/`ld64`).

## 3. Language Surface: `export-c`, `extern-c`, and `!ffi`

### 3.1 Capability Bit: `!ffi` (Complete Cross-Toolchain Checklist)

Capability `"ffi"` is **bit 9 (`512`)**; every parser, decoder, validator, and scanner updates in lockstep:

1. `src/comp/macro/xa_comp_mac.aln`: `xa-cap-name-valid-p` accepts `"ffi"`; `xa-cap-one-mask` `("ffi" 512)`; `xa-mask-to-caps` decodes `512` -> `"ffi"`; dedup before `fxor` accumulation so `(!ffi !ffi)` never cancels bit 9.
2. `src/air/xa_air.aln`: capability decoder and AIR cap parser (`xa-air-cap-*`) widen the valid mask from `0..511` to **`0..1023`** (bit 10+ `>= 1024` rejected fail-closed). `src/air/xa_air_lower.aln`: cap lowering & formatting support bit 9.
3. `src/xa_air_rt_w2_sb.aln`: `rt_sb_parse_cap_tok` / `rt_sb_parse_caps` **unconditionally reject `"ffi"` in sandboxes**; `rt_w2s_sb_is_all_str` keeps `"all"` / `"*"` at **`191` = `io|fs-ro|fs-rw|net|exec|actors|try`** (never `511`, which would leak `!jit` and `!dyn`, and never bit 9 `!ffi = 512`).
4. `tools/xa_xao_linker.aln`: `CAP_CHECKED` widens to `0..1023`; the independent capability scanner recognizes `"ffi"`, `extern-c`, and `ffi-*` builtins with dedup (or bitwise OR instead of unguarded `fxor`) so repeated `!ffi` never cancels; **bump the scanner version hash** so stale `XSG8`/`XIF1` caches invalidate.
5. `tools/bootstrap/stage0_vm.c`: add `"ffi"` to the reserved effect names.
6. `tools/xa_lean.aln` & `tools/xa_verify.aln`: `extern-c` declarations and functions calling `extern-c` / `ffi-*` are opaque `!ffi` effects; **pure `def` targets of `export-c` keep full Lean 4 and `alien-verify` extraction** (`export-c` emits a separate ABI wrapper and never taints or skips contracts of the pure function).
7. `tools/xa_eval_ext.aln`, `tools/xa_fmt.aln`, `tools/xa_render.aln`, `docs/air.md Section 5.6`: recognize `!ffi`, `export-c`, `extern-c`; `alien-eval` rejects live execution of `extern-c` / `ffi-*` with an explicit error.

### 3.2 Closed FFI Type Subset & Exact Alien Type Mapping (v1)

**Explicit Safety Contract (Honesty Rule):** `!ffi` is an **unsafe foreign-memory capability** (like Rust `unsafe`); Alien guarantees **Alien heap & GC integrity** across the boundary:

- Moving heap pointers (`val`) **never** escape into C (**Rule F1**). Alien enforces its own capacities, null checks (`ptr == 0`), length bounds (`0 <= len <= 256 MiB`), signed/unsigned pointer arithmetic overflow, and interior-NUL checks on outbound `c-str`.
- **Validity, mappedness, alignment, and lifetime of foreign C pointers are C-side preconditions**: an unmapped or dangling foreign pointer passed to `ffi-*` or `export-c (c-str)` can fault the host outside `xa-try` containment.

**61-bit `i64` vs full 64-bit `int`:** source `i64` enforces a **61-bit signed fixnum** guard (`[-2^60, 2^60 - 1]`); `int` admits arbitrary integers (fixnum fast path + BigInt). The boundary maps both explicitly, with zero silent truncation. Per FFI type: C99 type (`--emit-header`); permitted Alien type(s); positions; marshaling.

- **`i64`**: `int64_t`; `int` *(full 64-bit)* or `i64` *(61-bit checked)*; param, return. `int`: exact 64-bit via `rt_i64_to_val` (fixnum if in `[-2^60, 2^60-1]`, else 2-limb BigInt) / `rt_val_to_raw_i64` (traps outside `[-2^63, 2^63-1]`). `i64`: fast-path 61-bit shift; inbound values outside `[-2^60, 2^60-1]` trap cleanly into the FFI catch frame.
- **`u64`**: `uint64_t`; `int`; param, return; exact unsigned 64-bit via `rt_u64_to_val` / `rt_val_to_raw_u64` (traps if `< 0` or `>= 2^64`).
- **`i32`**: `int32_t`; `i64` or `int`; param, return; inbound sign-extended to fixnum, outbound checked in `[-2^31, 2^31-1]` (traps on overflow). **`u32`**: `uint32_t`; `i64` or `int`; param, return; inbound zero-extended, outbound checked in `[0, 2^32-1]`.
- **`f64`**: `double`; `f64`; param, return; direct IEEE-754 (`xmm0..7` / `d0..7`) <-> boxed/unboxed `f64`. **`f32`**: `float`; `f64`; param, return; widened `f32 -> f64` (`cvtss2sd`/`fcvt`) on entry, narrowed `f64 -> f32` on exit.
- **`bool`**: `bool`; `bool`; param, return; `0` <-> `nil`, non-zero <-> `t` (C ABI `uint8_t` 0/1 on return).
- **`c-ptr`**: `void *`; `int` *(opaque 64-bit address)*; param, return; bit-preserving unsigned 64-bit via `rt_u64_to_val` / `rt_val_to_raw_u64` (keeps ARM64 TBI/PAC top bits; never GC-traced).
- **`c-str`**: `const char *`; `str`; **param ONLY** (both `export-c` and `extern-c`; **not a return** in v1).
  - **`export-c` param**: `NULL` traps into the FFI catch frame (`alien_last_error`); non-null is scanned with bounded `strnlen(p, 16 MiB)` (traps if no NUL within 16 MiB) and copied into an immutable `str`.
  - **`extern-c` param**: the `str` is checked for interior NUL (traps if found) and copied to a NUL-terminated buffer (`<= 1 KiB` on stack, `> 1 KiB` via `rt_pal_mmap_anon` registered on `TC[70064]`), freed on return or trap.
- **`void`**: `void`; any; **return ONLY**; discards the Alien return value.

**Foreign memory builtins (all `!ffi` unless noted):**

- `(ffi-null-ptr)` (`-> int`, pure) returns `0`; `(ffi-ptr-null? p)` (`int -> bool`, pure) returns `(= p 0)`; `(ffi-ptr-add p off)` (`int int -> int`, `!ffi`) rejects `p == 0`, checks 64-bit wraparound, returns `p + off`.
- `(ffi-read-bytes ptr len)` (`int i64 -> u8-vec`) and `(ffi-read-str ptr len)` (`int i64 -> str`): check `ptr != 0`, `0 <= len <= 268435456` (256 MiB), copy into an immutable Alien `u8-vec` / `str`. `(ffi-write-bytes ptr cap bytes)` (`int i64 (or u8-vec str) -> i64`): checks `ptr != 0`, `(len bytes) <= cap`, copies (no intermediate copy for `str`), returns `(len bytes)`.
- `(ffi-read-cstr ptr max-len)` (`int i64 -> (? str)`): `nil` if `ptr == 0`, else scans up to `min(max-len, 16 MiB)` for NUL (traps if unterminated) and returns a copied `str`.
- `(ffi-read-i64 ptr off)` / `(ffi-write-i64 ptr off val)` / `(ffi-read-f64 ptr off)` / `(ffi-write-f64 ptr off val)`: null-checked (`ptr != 0`, `ptr + off != 0`) and wrap-checked scalar loads/stores; the inline fast path (fixnum pointer + fixnum offset AND resulting addr > 0) skips the helper call; `ffi-read-i64` boxes values outside `[-2^60, 2^60-1]` via `rt_i64_to_val`; both paths trap `FFI: null pointer` on `ptr + off == 0` (e.g. `(ffi-read-u8 8 -8)`).
- `(ffi-read-u8 ptr off) -> int` / `(ffi-write-u8 ptr off b) -> nil`: unsigned 1-byte load/store (`b` in `[0, 255]`), same fast path and `ptr + off != 0` guard.
- `(ffi-memcpy dst src n) -> int` / `(ffi-memset dst byte n) -> int`: raw `memcpy`/`memset` with null and `0 <= n <= 268435456` (256 MiB) checks, returning `n`; `ffi-memcpy` is strictly non-overlapping (callers MUST ensure `dst[0..n)` and `src[0..n)` do not overlap; NOT `memmove`, overlap is undefined behavior).
- `(ffi-read-f64-vec ptr n) -> f64-vec` / `(ffi-write-f64-vec ptr cap v) -> int`: bulk `memcpy` of `n` doubles (`0 <= n <= 33554432`). `(ffi-read-i64-vec ptr n) -> i64-vec` / `(ffi-write-i64-vec ptr cap v) -> int`: bulk `memcpy` of `n` i64s into / from an Alien `i64-vec`.
- `(ffi-read-f64-vec-into! dst ptr n) -> f64-vec`: bulk copy of `n` doubles when `n == (f64-vec-len dst)`. A statically proven unique `!f64-vec` `dst` routes direct calls to the zero-alloc in-place FBIP entry `rt_fbip_ffi_read_f64_vec_into`, whose ownership guard (as `rt_fbip_f64_vec_set`) still allocates a fresh `f64-vec` via `rt_ffi_read_f64_vec` when `dst` is sandboxed (`sandbox == 2`) or outside the owned nursery/arena/old-gen region.
  - Shared/aliased values and first-class calls use the non-mutating `rt_ffi_read_f64_vec_into`, which validates `dst` and `n == (f64-vec-len dst)` and returns a fresh immutable copy without mutating `dst`.

### 3.3 Top-Level Forms & Validation Rules

```lisp
(extern-c c-hypot "hypot" ((x f64) (y f64)) -> f64)
(extern-c c-strlen "strlen" ((s c-str)) -> i64)
(export-c "exact_compute" my-compute ((a i64) (b f64)) -> f64)
```

**Static validation (`src/comp/types/xa_comp_caps.aln`):**

1. `--lib-prefix` (if non-empty) and every `export-c` / `extern-c` C name match `^[A-Za-z_][A-Za-z0-9_]*$`.
2. Final linker names apply target `sym-pfx` (`""` on Linux, `"_"` on Darwin) to (a) user `export-c` names (not `--lib-prefix`ed), (b) emitted lifecycle exports (6 core `<pfx>alien_{abi_version,lib_init,lib_thread_detach,lib_thread_trim,lib_shutdown,last_error}` plus 13 `<pfx>alien_ext_bytes_*` on hosted POSIX native targets), (c) user `extern-c` names (not prefixed), and (d) reserved entries (`main`, `_start`); any collision across these sets is rejected.
3. Multiple distinct Alien names may declare different C signatures for the same C symbol (one UND symbol, each call site keeps its own width); reusing one Alien name twice is allowed only when the C symbol and the signature are identical, and is rejected as `duplicate extern-c binding` when the symbol or the signature differs. Wasm32 requires equal signatures for duplicate C symbols.
4. Register-only C ABI in v1: at most 6 GPR + 8 FPR params on x86-64, 8 GPR + 8 FPR on AArch64 (stack-spilled C params rejected at compile time).
5. An `export-c` target is a defined, monomorphic, non-variadic top-level `def`/`def-` with no affine `!T` params, matching arity, and types compatible per Section 3.2.
6. Macro expansion (`__xam_top_loop`) passes `extern-c`/`export-c` through at top level without evaluating them, and forbids macros emitting `extern-c` when `--caps` disallows `!ffi`.

## 4. Phase 1A: OS Platform Abstraction Layer (`PAL`)

<a id="41-hierarchical-impl--dispatch-srcxa_air_rtaln"></a>
### 4.1 Hierarchical `(impl ...)` Dispatch (`src/air/rt/xa_air_rt.aln`)

`xa-air-rt-pick-impl` takes the descriptor's `impl-chain` (e.g. `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`) and selects the first matching arm in chain order; existing `(x86-64 ...)`, `(aarch64 ...)`, and `(portable ...)` SIMD/numeric arms work unchanged.

<a id="42-new-module-srcxa_air_rt_palaln"></a>
### 4.2 New Module: `src/air/rt/xa_air_rt_pal.aln`

All OS interactions in `xa_air_rt.aln`, `w1_data`, `w1_sys`, `w2_par`, and `w2_sb` route through `rt_pal_*` routines:

- **Linux static (`--out-elf`)**: `rt_pal_*` lowers directly to the existing `(sys ...)` / `(sys-void ...)` `asm-generic` syscalls (zero libc, zero overhead, `xa_air_rt_x64_tmpl.aln` unchanged).
- **Linux `--out-obj --lib`**: same syscalls for memory/files/sockets, EXCEPT `rt_pal_thread_spawn` uses `pthread_create` via `call.ext` (valid glibc `struct pthread` TCBs); `rt_pal_stack_limit` uses `pthread_getattr_np(pthread_self(), &attr)` + `pthread_attr_getstack(&attr, &addr, &size)` -> `addr + 65536` (safe fallback if unavailable; no `sp - 6 MiB` underflow on small host stacks); process-global `SIGPIPE` installation is **disabled** (sockets use `MSG_NOSIGNAL`).
- **Darwin / iOS (`aarch64-apple-*`)**: every `rt_pal_*` lowers to `call.ext` (or `call.ext.raw` inside C-ABI lifecycle routines) against public `libSystem` symbols.

### 4.3 Verified Per-Target Flag & Errno Normalization Tables

Every `rt_pal_*` returns `>= 0` on success and a **canonical negative errno** (`-PAL_E*`) on error, by class:

- **Class 1 (`-1` / `MAP_FAILED` + `errno`)** (`_mmap`, `_open`, `_read`, `_write`, `_stat`, `_socket`, `_poll`, etc.): on error call `rt_pal_neg_errno()` (`___error()` on Darwin, load `i32`) and map OS errno to `PAL_E*`:
  - `PAL_EPERM=1, PAL_ENOENT=2, PAL_EINTR=4, PAL_EIO=5, PAL_EBADF=9, PAL_ECHILD=10, PAL_EAGAIN=11 (Darwin 35), PAL_ENOMEM=12, PAL_EACCES=13, PAL_EBUSY=16, PAL_EEXIST=17, PAL_ENOTDIR=20, PAL_EISDIR=21, PAL_EINVAL=22, PAL_EPIPE=32, PAL_ERANGE=34, PAL_ENAMETOOLONG=36 (Darwin 63), PAL_ENOSYS=38 (Darwin 78), PAL_ECONNRESET=104 (Darwin 54), PAL_ETIMEDOUT=110 (Darwin 60), PAL_ECONNREFUSED=111 (Darwin 61), PAL_EINPROGRESS=115 (Darwin 36)`; unmapped positive errnos pass through negated.
- **Class 2 (direct positive error-code return)** (`_pthread_create`, `_pthread_mutex_*`, `_pthread_cond_*`, `_pthread_key_create`, `_pthread_key_delete`, `_pthread_setspecific`, `_pthread_threadid_np`, `_posix_spawn`): **NEVER read `___error()`**; return `-rt_pal_map_os_errno(rc)`.
- **Class 3 (pointer / NULL return)** (`_opendir`, `_getcwd`, `_pthread_getspecific`): check `ptr == 0`, reading `___error()` where applicable. **Class 4 (infallible / void)** (`_arc4random_buf`, `_pthread_self`, `_pthread_get_stackaddr_np`, `_pthread_get_stacksize_np`, `_sched_yield`).

**Verified per-target `open` flags** (PAL bit: `x86-64-linux` / `aarch64-linux` / `aarch64-apple-*` (Darwin/iOS)):

- `PAL_O_RDONLY` bit `0`: `0x0` / `0x0` / `0x0`; `PAL_O_WRONLY` bit `1`: `0x1` / `0x1` / `0x1`; `PAL_O_RDWR` bit `2`: `0x2` / `0x2` / `0x2`.
- `PAL_O_CREAT` bit `4`: `0x40` / `0x40` / `0x200`; `PAL_O_TRUNC` bit `8`: `0x200` / `0x200` / `0x400`; `PAL_O_APPEND` bit `16`: `0x400` / `0x400` / `0x8`; `PAL_O_NONBLOCK` bit `32`: `0x800` / `0x800` / `0x4`.
- `PAL_O_CLOEXEC` bit `64`: `0x80000` / `0x80000` / `0x1000000`; `PAL_O_NOFOLLOW` bit `128`: `0x20000` / `0x8000` *(Linux arm64 uapi)* / `0x100`; `PAL_O_DIRECTORY` bit `256`: `0x10000` / `0x4000` *(Linux arm64 uapi)* / `0x100000`.

**Additional verified Darwin ARM64 constants & PAL details:**

- **Memory**: `MAP_PRIVATE = 0x0002`, `MAP_ANON = 0x1000`, `MAP_JIT = 0x0800` (strictly `"darwin"` arm; **never emitted on iOS**); `MAP_NORESERVE` omitted on Darwin. **Time**: `CLOCK_REALTIME = 0`, `CLOCK_MONOTONIC = 6` (Linux: `1`).
- **`struct stat` (arm64 Darwin, 144B, no `$INODE64` suffix on arm64)**: `st_mode` u16 `@4`, `st_mtimespec` `{i64 sec @48, i64 nsec @56}`, `st_size` i64 `@96`, unpacked into canonical 32B `PalStat { mode: u32 @0, size: i64 @8, mtime_sec: i64 @16, mtime_nsec: i64 @24 }`. **`struct dirent`**: `d_namlen` u16 `@18`, `d_type` u8 `@20`, `d_name` `@21`.
- **Stack limit (`rt_pal_stack_limit`)** on Darwin/iOS: `(_pthread_get_stackaddr_np(self) - _pthread_get_stacksize_np(self)) + 65536`.
- **Sockets**: `AF_UNIX=1`, `AF_INET=2`, `SOL_SOCKET=0xFFFF`, `SO_REUSEADDR=0x0004`, `SO_SNDTIMEO=0x1005`, `SO_RCVTIMEO=0x1006`, `SO_ERROR=0x1007`, `SO_NOSIGPIPE=0x1022` (set on every Darwin socket at creation; zero global `SIGPIPE` mutation); `sockaddr_in` (`u8 sin_len=16 @0, u8 sin_family=2 @1`), `sockaddr_un` (`u8 sun_len @0, u8 sun_family=1 @1`).
  - `_accept` sets cloexec/nonblock via `_fcntl(fd, F_SETFD=2, FD_CLOEXEC=1)` + `_fcntl(fd, F_SETFL=4, O_NONBLOCK=4)` (macOS `posix_spawn` sets `POSIX_SPAWN_CLOEXEC_DEFAULT`).
- **Darwin public `libSystem` futex parking table (App Store safe, zero private SPI)**: fixed 64-bucket `.bss` array (`64 * 128 B = 8 KiB`), 16B-aligned buckets `{ pthread_mutex_t (64B @0), pthread_cond_t (48B @64), i64 inited (@112) }`.
  - **Init**: in `_main` or `rt_lib_ensure_init_locked`, `_pthread_mutex_init` + `_pthread_cond_init` all 64 buckets; any `rc != 0` rolls back initialized buckets and returns `-rt_pal_map_os_errno(rc)` fail-closed.
  - **`rt_pal_futex_wait(addr, expected, timeout_ns)`**: (0) a bucket whose state word is not 1 or 2 is missing (a forked child could not build it again): return `-PAL_EAGAIN`, and a wake returns `0`; (1) lock `bucket[(addr >> 3) & 63].mtx` (`_pthread_mutex_lock` `rc != 0` -> return `-rt_pal_map_os_errno(rc)`); (2) re-check `load.acq(addr) == expected` under the mutex, else unlock and return `-PAL_EAGAIN`; (3) `timeout_ns < -1` (`-1` = infinite) -> unlock, return `-PAL_EINVAL`.
    - (4) Wait with `_pthread_cond_wait(&cnd, &mtx)` if `timeout_ns == -1`, else relative `struct timespec { timeout_ns / 1e9, timeout_ns % 1e9 }` via `_pthread_cond_timedwait_relative_np(&cnd, &mtx, &ts)`; (5) always `_pthread_mutex_unlock(&mtx)`; (6) return `0` on `0`, else `-rt_pal_map_os_errno(rc)` (Darwin `60` -> `-PAL_ETIMEDOUT`, other nonzero mapped fail-closed). Callers loop on their atomic predicate for spurious wakeups (as Linux `futex`).
  - **`rt_pal_futex_wake(addr, count)`**: lock the bucket mutex (nonzero -> mapped error), `_pthread_cond_signal` (`count == 1`) or `_pthread_cond_broadcast` (`count > 1`), unlock unconditionally, return `0` or mapped error.
- **CPU features**: Linux x86-64 keeps `CPUID + OSXSAVE + XGETBV` for AVX2/FMA and SHA-NI and detects `FSGSBASE` via **`getauxval(AT_HWCAP2) & 2`** (`HWCAP2_FSGSBASE`), never CPUID alone; Linux AArch64 keeps the `AT_HWCAP` LSE check (`getauxval(AT_HWCAP)` in `--lib` mode).
  - Apple Silicon: NEON + FMA baseline (`rt_has_avx2_fma = 1`); ARMv8.1 LSE auto-enabled on macOS, iOS Simulator, and iOS `--minos >= 26` (iOS `< 26` defaults to ARMv8.0 LL/SC for A9/A9X and A10/A10X iPadOS); `x18` strictly reserved (never allocated or touched by `xa_be_a64.aln`).

## 5. Phase 1B: AIR `call.ext` / `call.ext.raw`, Safe Reentrant GC, and C-ABI Trampolines

<a id="51-dedicated-collision-free-ffi-tc-slot-block-srcxa_airaln"></a>
### 5.1 Dedicated, Collision-Free FFI TC Slot Block (`src/air/xa_air.aln`)

Audited against every raw numeric TC offset in `src/xa_*.aln` (non-ACR ends at `TC+69960`, the pool output arena words `TC+69952..69967`; ACR starts at `TC+122880`). All FFI slots live in a new non-scanned 16-byte-aligned block **`TC+70016..70079` (inclusive, 8 qwords at offsets `70016..70072`)**, registered in `xa-air-tc-slot-info` and `docs/air.md` Appendix B (self-test asserts zero overlap). All are scanned = `nil`:

- `ffi-saved-hp` `70016`: persisted nursery bump pointer (`hp`) across C boundaries; `ffi-saved-hl` `70024`: persisted nursery limit (`hl`).
- `ffi-host-gs` `70032`: saved host `gs:` base on x86-64 in `--lib` mode and standalone `--out-obj` (inherited by spawned threads; `0` makes `--out-obj` skip the `extern-c` swap).
- `ffi-depth` `70040`: reentrancy depth (`0` = outside Alien, `>=1` = inside); `ffi-last-err` `70048`: `1` iff the just-completed export call trapped (`TC+65536` `errbuf` holds the NUL-terminated UTF-8 message).
- `ffi-saved-fp` `70056`: head of the explicit FFI Alien FP-segment chain (skips all C frames during reentrant GC); `ffi-cleanup-top` `70064`: head of the stack-allocated LIFO cleanup chain (temp `c-str` buffers, etc.); `ffi-tramp-prev` `70072`: reserved for outer trampoline frame link / diagnostics.

### 5.2 Privileged AIR-L Instructions: `call.ext` and `call.ext.raw`

```lisp
;; Standard Alien-context C call (flushes hp/hl, chains FP-segment, swaps gs: in --lib mode):
(= (res i64) (call.ext (sym "mmap") (i 0) a0 a1 a2 a3 a4 a5))
(= (fd i64)  (call.ext (sym "open") (i 2) path flags mode))   ;; nfixed=2 variadic

;; Host-ABI raw C call (NO TC / gs: / x28 / hp / hl / FP-segment access; used ONLY inside
;; C-ABI lifecycle routines executing on host gs:/x28 with no active Alien TC):
(= (rc i64)  (call.ext.raw (sym "pthread_getspecific") (i 0) key))
```

- **Why two ops:** C-ABI lifecycle routines (`rt_lib_ensure_init_locked`, `rt_lib_tc_destroy`, `alien_lib_init`, `alien_lib_thread_detach`, `alien_lib_shutdown`, `alien_last_error`) run on **host `gs:`** (x86-64) / **host `x28`** (AArch64) with no active Alien TC (in `rt_lib_tc_destroy`, *after* `tc` is unmapped); `call.ext.raw` emits a plain SysV / AAPCS64 / Darwin-ARM64 `call`/`bl` touching none of `gs:`, `x28`, `hp`, `hl`, `TC[70056]`.
- **Verifier rules (`src/air/xa_air.aln`):** (1) both ops are privileged; all operands and the optional return are raw (`i64`, `ptr`, `f64`, `f32`), **never `val`**.
  - (2) With `nfixed > 0` (variadic), every operand `idx >= nfixed` MUST be promoted (`i64`, `ptr`, or `f64`; `f32`/`i32` rejected fail-closed), and `argc == nfixed` (e.g. 2-arg `_open(path, O_RDONLY)`, `_fcntl(fd, F_GETFL)`) allocates 0 bytes of variadic stack; (3) `call.ext` is `may-safepoint`, `call.ext.raw` is `nogc` (only in `noguard`/no-`val` routines).
- **Shared RA update (`src/air/xa_air_ra.aln`, owned in Wave 0):** `xa-air-ra-bridge-inst` gives `call.ext` `clobbers = (append (xa-air-ra-tgt-all-caller target) (xa-air-ra-tgt-roots target))` (also `rbx/r14/r15` on x86-64, `x19..x22` on AArch64; SIMD already spills across calls), forcing `xa-air-ra` to spill every `val` live across `call.ext` into the caller's counted GC frame and reload it after.
  - `xa-air-ra-bridge-build-uses-raw` skips the **2 leading metadata operands** `(sym "...") (i nfixed)` of both ops.
- **Backend lowering of `call.ext`** (outbound FP chain & `hp`/`hl` flush when `lib-mode-p` or the module has `export-c`):
  1. Push 2-qword node `{ prev_seg = TC[70056], outer_fp = fp }` on the stack; store `&node` into `TC[70056]`. 2. Flush `hp -> TC[70016]`, `hl -> TC[70024]`.
  3. **x86-64 `--lib` and standalone `--out-obj`**: spill `my_tc` (`gs:[0]`), restore host `old_gs = gs:[70032]` into `gs:` *before* loading `rdi..r9` (`wrgsbase` if `rt_has_fsgsbase != 0`, else `arch_prctl(ARCH_SET_GS, old_gs)`, keeping `rax/rcx/r11` clobber-safe). Standalone `--out-obj` keeps `old_gs` in a second spill slot and skips this step and the post-call restore when it is `0` (host never set `gs:`), for register-only and >6-GPR / >8-FPR stack-arg calls.
     - Standalone SysV `rt_lib_enter` checks the main-thread anchor (`rt_sa_main_tc`/`rt_sa_main_sp_hi`, lock-free), else the live spawned-thread list (`rt_sa_thr_head` under `rt_sa_thr_lock`, linked/unlinked by `rt_thr_pthread_start`), testing `rsp` against bounds fixed at thread start (`TC[73808] - 64 KiB` up to the registered top) because `TC[504]` is `0` while an error unwinds and another stack's limit in a sandbox, swapping `gs:` back to the Alien TC on `export-c`/`ffi-callback` re-entry when a non-zero `host_gs` is active and refusing entry when no recorded stack range matches (returning `0` from `rt_lib_enter`, so an export returns its `:on-error` value); trampolines skip overwriting `TC[70032]` and exit `gs:` writes when `old_gs == TC`. The check compares `sp` with a stack range recorded when the thread starts, not the thread itself. The limit of `main`'s range can be an estimate (on x86-64 Linux and Android it is 6 MiB + 64 KiB below `main`'s saved startup stack pointer). A foreign thread whose stack lies in a recorded range is accepted; one outside every recorded range is refused (returning the export's `:on-error` value, or 0 for callbacks). An exact thread-owner check is a separate follow-up.
  4. Load fixed args (`rdi..r9`/`xmm0..7` on x64 with `al = num_fp_args` if `nfixed > 0`; `x0..x7`/`d0..d7` on AArch64; on Darwin/iOS with `nfixed > 0` and `argc > nfixed`, variadic args `nfixed..` go to `[sp + 0]`, `[sp + 8]`, ... in 16B-aligned stack space).
  5. Emit `call ext_sym` (`R_X86_64_PLT32`) or `bl ext_sym` (`R_AARCH64_CALL26` / `ARM64_RELOC_BRANCH26` with `_`).
  6. **Post-call restore**: on x86-64 `--lib` and `--out-obj` (unless step 3 was skipped) preserve `rax`/`xmm0` across `arch_prctl(ARCH_SET_GS, my_tc)` (or 1-instruction `wrgsbase`), then reload; reload `hp = TC[70016]`, `hl = TC[70024]`; pop the node (`TC[70056] = prev_seg`).

### 5.3 Reentrant GC Stack Walking Across Arbitrary C Frames (Soundness Proof)

Every `export-c` trampoline establishes:

1. A C-ABI outer frame saving C callee-saved regs (`rbx, rbp, r12..r15` on x64; `x19..x30, d8..d15` on AArch64); C's real `rbp`/`x29` sits in a C-only slot, **never** linked into the Alien FP chain.
2. In one non-allocating prologue block (before any `c-str`/`c-ptr` marshaling or allocation), an inner **counted Alien trampoline frame** (`tramp_fp`): `[tramp_fp] = 0` (**hard terminator**: GC NEVER dereferences a C frame, even under `-O2 -fomit-frame-pointer`), `[tramp_fp - 8] = M` (exact count of GC-rooted marshaled argument slots), all `M` slots set to `7` (`nil`) before any safepoint.

**GC walker** (`rt_gc_run`, `rt_w1s_gc_scan_all_roots_minor`, `rt_w1s_gc_scan_all_roots`, `rt_w1s_fwd_all_roots`): walk `cur_fp -> ... -> 0`, then for `seg = TC[70056]` (`while seg != 0`) walk `*(seg + 8) -> ... -> 0` and set `seg = *(seg + 0)`. The C calls that can reach a callback are exactly `call.ext` and `call.ext.ind` (`call.ext.raw` and a raw-direct `call.clo` are `nogc`, `extern-c` and `call-c-fn` have no struct-by-value or variadic form, and no tailcall targets C). Because they clobber all callee-saved root registers (`rbx/r14/r15`, or `rbx/r14` when `r15` holds the TC under `--lib-tc=r15`, Android and Win64; `x19..x22` on AArch64), no `val` of the calling function lives in one across the call, and the function saves all of them in its own counted slots even when it uses none. That second half is what covers older frames: a caller further up may still hold a `val` in a root register, and C and the callback trampoline would otherwise save it only in their own unscanned frames, so it would come back stale after a collection. C still restores those stale values into the registers when it returns, so the backends reload every saved root register from its counted slot right after the call, before the result moves; otherwise the next callee of the same frame would save a stale pointer where the next collection looks. With all three, every live outer `val` is in a counted slot and is scanned and updated across arbitrary `C1 -> Alien1 -> C2 -> Alien2 -> GC` nesting, and only current values reach a later collection.

### 5.4 Multi-Threaded `--lib` Concurrency, Linearizable Lifecycle, Unwind & Cleanup

1. **Serialized cold-path lifecycle (`rt_lib_lifecycle_lock`) + lock-free hot path:** mutable `defvar` globals are rejected in `--lib` mode (`xa_mut_globals_start == xa_mut_globals_end`). All lifecycle transitions (`init`, first-time thread `attach`, `detach`, thread-exit decrement, `shutdown`) are serialized by one CAS spinlock **`rt_lib_lifecycle_lock`** (`.bss`, initially `0`; no `PTHREAD_ONCE_INIT` reliance); already-attached hot-path calls take **zero locks**.
   - Global `.bss` words (initially `0`): `rt_lib_init_state` (`0 = uninit`, `1 = ready`, `-1 = init-failed`, `-2 = shut-down`); `rt_lib_tc_count` (attached host-thread TCs, `>= 0`, changed only under the lock); `rt_lib_tc_key` (`pthread_key_t`, valid **only** while `rt_lib_init_state == 1`); `rt_lib_init_errbuf` (256-byte NUL-terminated init/attach error buffer).
     - `rt_perm_chunk_head`: list head of `rt_perm_alloc` mmap slabs (first 16B of each slab `{ next_slab, slab_bytes }`, enabling zero-leak teardown).
   - **`rt_lib_ensure_init_locked`** (only under the lock): `rt_lib_init_state == 1` -> return `0`; `rt_lib_init_state != 0` (`-1` or `-2`) -> return `-1`; else under a non-unwinding catch boundary (traps never escape):
     1. Detect CPU features (`CPUID+OSXSAVE+XGETBV` + `getauxval(AT_HWCAP2) & 2` on Linux x64; `getauxval(AT_HWCAP)` on Linux AArch64; baseline NEON on Apple Silicon with the Section 4.3 LSE rule: macOS, iOS Simulator, iOS `--minos >= 26` LSE, iOS `< 26` ARMv8.0 LL/SC).
     2. Darwin/iOS: init all 64 futex buckets via `_pthread_mutex_init`/`_pthread_cond_init` (failure: destroy initialized buckets, write `rt_lib_init_errbuf`, `store.rel(rt_lib_init_state, -1)`, return `-1`).
     3. Allocate a temporary init TC (`non-main = 0`, nursery **without** `rt_nur_rsv_base`, so `rt_freeze_const_globals` ALWAYS bypasses zero-copy `rt_w1s_promote_init_prefix` and deep-copies into `rt_perm_alloc`).
     4. Install a catch frame on it and run `xa_init_program`; on trap copy the message to `rt_lib_init_errbuf`, free temp TC/nursery + perm slabs + Darwin buckets, `store.rel(rt_lib_init_state, -1)`, return `-1`.
     5. Extended `rt_freeze_const_globals` deep-copies into tracked `rt_perm_alloc` slabs: `xa_const_globals_start..xa_const_globals_end`, `rt_static_roots_start..rt_static_roots_end` (`rt_val_t`, `rt_val_empty_str`, etc.), and all nursery/old-gen symbols still in `rt_sym_buckets`.
     6. Set `rt_const_frozen = 1`, `rt_multicore_active = 1` (`store.rel`); unmap the temp TC + nursery/old-gen via `rt_lib_tc_free(init_tc)`.
     7. `call.ext.raw pthread_key_create(&rt_lib_tc_key, rt_lib_tc_destroy)` **BEFORE** publishing ready (failure: tear down perm slabs + Darwin buckets, write `rt_lib_init_errbuf`, `store.rel(rt_lib_init_state, -1)`, return `-1`).
     8. `rt_lib_init_errbuf[0] = 0`, commit **`store.rel(rt_lib_init_state, 1)`**, return `0`.
   - **`<pfx>alien_lib_init()`**: takes the lock, calls `rt_lib_ensure_init_locked()`, releases, returns `0` or `-1`.
   - **Fast path (zero locks):** if `load.acq(rt_lib_init_state) == 1`, `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`; `tc != NULL` proceeds. *(Attached threads keep `rt_lib_tc_count >= 1` until `rt_lib_tc_free(tc)` finishes, so `alien_lib_shutdown` fails closed with `-1` `EBUSY`; for unattached callers the host must quiesce all concurrent calls before `alien_lib_shutdown()` or `dlclose()`.)*
   - **Slow path** (first call on a thread, or pre-init/failed/shut-down), under the lock: (1) `rt_lib_init_state == 0` -> `rt_lib_ensure_init_locked()`; `rt_lib_init_state != 1` -> release and fail closed with the sentinel return; (2) re-check `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`; if `tc == NULL`:
     - Allocate a TC (`non-main = 1`, default 4 MiB nursery, `TC+504` from `rt_pal_stack_limit`); on failure write `rt_lib_init_errbuf`, release, return the contained error sentinel.
     - `rc = call.ext.raw pthread_setspecific(rt_lib_tc_key, tc)`; **`rc != 0`**: **`rt_lib_tc_free(tc)`** (does **NOT** decrement `rt_lib_tc_count`), write `rt_lib_init_errbuf`, release, return the sentinel; **`rc == 0`**: `rt_lib_tc_count += 1` under the lock, release, proceed.
   - **`<pfx>alien_last_error()`** with `s = load.acq(rt_lib_init_state)`: `s == 0` -> `NULL` (never touches `rt_lib_tc_key`); `s == -1` or `s == -2` -> `rt_lib_init_errbuf` if `rt_lib_init_errbuf[0] != 0`, else `NULL`.
     - `s == 1` -> `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`; `tc == NULL` -> `rt_lib_init_errbuf` if `rt_lib_init_errbuf[0] != 0` (failed first attach is observable) else `NULL`; `tc != NULL` -> `NULL` if `*(tc + 70048) == 0`, else `(const char *)(tc + 65536)` (valid until the next Alien call or detach on that thread).
   - **`fork()`:** `rt_lib_lock_acquire` registers `rt_lib_fork_prepare` / `_parent` / `_child` with `pthread_atfork` before it first takes the lock; all three run `rt_lib_fork_step`. Prepare takes every process-wide runtime lock in the fixed order listed above `xa-air-rt-pal-lib-fork-locks` ([`src/xa_air_rt_pal_lib.aln`](../../../src/xa_air_rt_pal_lib.aln)), and both sides release them. The child then repairs its copy: attach and error counts for the one surviving thread, no pool workers, actors, peers, handshakes or `io_uring` rings, and `rt_lib_init_state` back from an unfinished init (`2 -> 0`) or shutdown (`3 -> 1`). Since a fork can come at any point of an init or shutdown, those clear each pointer before they unmap its memory. The handlers never allocate. A child of `_Fork` or a raw system call runs no handlers and is unsupported ([contract](../../multi-target.md#c-abi-lifecycle-functions--dlclose-quiescence-contract)). Handlers registered later run their prepare step earlier, so on Linux the registration first warms up `malloc`: runtime locks are then taken before the allocator's.
2. **Reentrant TC save/restore, root scrub & fault containment (`export-c` trampoline):**
   - Saved on every entry: `TC+208` (`catch-top`, reset to `0`), `TC+63392` (actor catch hook, reset to `0`), `TC+320` (`sandbox`, set to `3`), `TC+504` (`stack-limit`), unwind slots `TC+344, 352, 360, 376, 384, 392` (**`TC+368` `orig_hl` left untouched**), `TC+65496` (`arena-depth`), `TC+200` (`extra-argc`, zeroed), `TC+216` (`mv-count`), `TC+224` (`mv-marker`), `TC+70064` (`ffi-cleanup-top`), and on x86-64 the caller's `old_gs` + previous `TC+70032`.
   - Clear `TC+70048` (`ffi-last-err = 0`) on entry; install the catch target (`TC+344=tramp_fp`, `TC+352=tramp_sp`, `TC+360=tramp_catch_lbl`).
   - **Normal return**: run LIFO cleanup back to the saved `TC+70064`, restore saved TC slots, `TC+70048 = 0`, flush `hp`/`hl`, decrement `ffi-depth`, restore `old_gs` (x64) and C callee-saved regs, return the marshaled value.
   - **Trap (`tramp_catch_lbl`, strictly `nogc`)**: (1) **scrub root registers** (`rbx/r14/r15` x64; `x19..x22` AArch64) to `7` (`nil`); (2) reload trampoline state only from `[tramp_fp + ...]` (never `TC+376..392`); (3) copy/NUL-terminate the error in place into `TC+65536` (`errbuf`) with **zero GC allocation** (safe on OOM).
     - (4) **`rt_arena_unwind_to_depth(saved_arena_depth, 1)`** (`nogc`; signature in `src/xa_air_rt_w1_sys.aln`); (5) LIFO cleanup back to the saved `TC+70064` with raw `munmap` (`nogc`); (6) restore saved TC slots, set **`TC+70048 = 1`**, flush `hp`/`hl`, decrement `ffi-depth`, restore `old_gs` (x64) and C callee-saved regs, return `0` / `0.0` / `NULL`.
   - **Foreign abnormal control flow**: C++ exceptions, `longjmp`, or POSIX thread cancellation across active Alien frames are Undefined Behavior (documented in `--emit-header`).
3. **Detach, `rt_lib_tc_free` vs `rt_lib_tc_destroy`, `alien_lib_shutdown()`, `dlclose` safety:**
   - **`rt_lib_tc_free(void *tc)`** (`noguard` + `no-tc`; does **NOT** touch `rt_lib_tc_count`): `tc == NULL` -> return; call `no-tc` helpers with explicit `tc` (`rt_w2p_sbin_release_all_tc(tc)`, `rt_w1s_fut_weak_release_all(tc)`; never reading `gs:`/`x28` or writing `TC[224]`); release remset, old-gen, alt-old, nursery, and finally `tc` via `call.ext.raw munmap` (zero `tc`/`gs:`/`x28` reads afterwards).
   - **`rt_lib_tc_destroy(void *tc)`** (`pthread_key` thread-exit destructor on host `gs:`/`x28`): `tc == NULL` -> return; `rt_lib_tc_free(tc)`; then under `rt_lib_lifecycle_lock` decrement `rt_lib_tc_count -= 1`.
   - **`<pfx>alien_lib_thread_detach()`** (`call.ext.raw`), under the lock: `rt_lib_init_state != 1` -> release, return `0`; `tc = call.ext.raw pthread_getspecific(rt_lib_tc_key)`, `NULL` -> release, return `0`; `*(tc + 70040)` (`ffi-depth`) `!= 0` -> release, return `-1` (`EBUSY`).
     - `rc = call.ext.raw pthread_setspecific(rt_lib_tc_key, NULL)`; **`rc != 0`: release and return `-1` WITHOUT freeing `tc` or decrementing `rt_lib_tc_count`** (no double-free).
     - Release the lock **without decrementing yet** (`rt_lib_tc_count >= 1` blocks concurrent `alien_lib_shutdown()` teardown during free), call `rt_lib_tc_free(tc)` outside the lock, re-acquire, `rt_lib_tc_count -= 1`, release, return `0`.
   - **`<pfx>alien_lib_shutdown()`** (fully serialized under `rt_lib_lifecycle_lock`). **Host Quiescence Precondition (in `--emit-header`)**: as POSIX requires before `dlclose()`, the host MUST quiesce all concurrent library calls (incl. unattached callers, `alien_lib_init()`, `alien_last_error()`, `export-c` calls) and detach or join all workers before `<pfx>alien_lib_shutdown()` or `dlclose()`.
     - `rt_lib_init_state == -2` -> release, return `0`; `rt_lib_init_state == 0` or `-1` -> `store.rel(rt_lib_init_state, -2)`, release, return `0`.
     - `rt_lib_init_state == 1`: `rt_lib_tc_count != 0` -> release, return `-1` (`EBUSY`: active or still-detaching threads); else commit `store.rel(rt_lib_init_state, -2)`, `call.ext.raw pthread_key_delete(rt_lib_tc_key)` (no leaked keys across `dlopen`/`dlclose`), walk `rt_perm_chunk_head` and `call.ext.raw munmap` every slab (reset `rt_perm_ptr/end/chunk_head = 0`), on Darwin/iOS `_pthread_cond_destroy` + `_pthread_mutex_destroy` all 64 buckets, release, return `0`.

<a id="6-phase-1c-elf64-relocatable-object-emitter-srcxa_obj_elfaln"></a>
## 6. Phase 1C: ELF64 Relocatable Object Emitter (`src/obj/xa_obj_elf.aln`)

### 6.1 Bypassing x86-64 Preassembled Templates in `--out-obj` Mode

`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln` stays strictly for the static zero-libc `--out-elf` path; `--out-obj` on `x86-64-linux` lowers reachable Alien-S runtime routines live through AIR-L (as on AArch64), giving full relocation provenance and `--lib` PAL/`gs:` support with zero template-table changes.

### 6.2 ELF64 `ET_REL` Section, Symbol, and Relocation Contract

New Stage-0 module **`src/obj/xa_obj_elf.aln`** (`EM_X86_64=62` and `EM_AARCH64=183`).

- **Exact section table (10 sections):** `[0] SHT_NULL`, `[1] .text` (`ALLOC|EXECINSTR`, align 16), `[2] .data` (`ALLOC|WRITE`, align 16), `[3] .bss` (`SHT_NOBITS`, `ALLOC|WRITE`, align 16, `sh_size = bss_size`), `[4] .rela.text` (`sh_link=6, sh_info=1`), `[5] .rela.data` (`sh_link=6, sh_info=2`), `[6] .symtab` (`sh_link=7, sh_info=first_global_idx`), `[7] .strtab`, `[8] .shstrtab`, `[9] .note.GNU-stack` (`SHT_PROGBITS, flags=0, size=0`).
- **Deterministic symbol table:** (1) index `0` `STN_UNDEF`; (2) `1..3` `STT_SECTION` (`STB_LOCAL`) for `.text`, `.data`, `.bss`; (3) `STB_LOCAL` symbols for every `ObjBundle.local-defs` entry, which MUST contain every internal label referenced by any `text-reloc` or `data-reloc` plus the root anchors and internal function debug symbols with accurate `st_size`.
  - Root anchors: `rt_static_roots_start`/`_end`, `xa_const_globals_start`/`_end`, `xa_mut_globals_start`/`_end`, `xa_bss_base`; zero `SHN_COMMON` symbols ever.
  - (4) Global defined symbols (`STB_GLOBAL`, `STV_DEFAULT`, from `sh_info`): in `--lib` mode ONLY user `(export-c ...)` (`STT_FUNC`) and the emitted lifecycle exports (6 core, plus 13 hosted POSIX native `ext-bytes`); in exe `.o` mode `main` (`STT_FUNC`). (5) Undefined externals (`STB_GLOBAL`, `SHN_UNDEF`, `STT_NOTYPE`): deduplicated sorted `call.ext` / `call.ext.raw` symbols.
- **x86-64 relocations:** external `call ext` -> `R_X86_64_PLT32` (4), `sym = ext_idx`, `addend = -4`; cross-section / internal RIP-relative (`lea-rip`, `mov-rrip`, `mov-ripr`) -> `R_X86_64_PC32` (2), `sym = sec_sym (.text/.data/.bss)` (`.text` covers `lea-rip` addresses of internal callbacks such as `rt_lib_tc_destroy`), **`addend = target_sec_off - (next_insn_off - reloc_off)`**; `.data` `.quad lbl` -> `R_X86_64_64` (1), `sym = sec_sym (.text/.data/.bss)`, `addend = target_sec_off`.
- **Fail-closed symbol resolution:** `xa_obj_elf` and `xa_obj_macho` verify every internal relocation target exists in `ObjBundle.local-defs`, else a compile error names the missing symbol.
- **AArch64 relocations:** `bl ext` / `b ext` -> `R_AARCH64_CALL26` (283) / `R_AARCH64_JUMP26` (282), `addend = 0`; `.data` `.quad lbl` -> `R_AARCH64_ABS64` (257), `sym = sec_sym`, `addend = target_sec_off`.
  - `adrp-lbl` / `adrp-add-lbl` / `adrp-ldr-lbl` / `adrp-str-lbl`: `adrp` -> `R_AARCH64_ADR_PREL_PG_HI21` (275) and `add` -> `R_AARCH64_ADD_ABS_LO12_NC` (277), both `sym = sec_sym`, `addend = target_sec_off + imm_addend`; `ldr`/`str` -> `R_AARCH64_LDST64_ABS_LO12_NC` (286, 8B align), `LDST32` (285, 4B), `LDST16` (284, 2B), `LDST8` (278, 1B: no alignment constraint) by instruction size field, fail-closed if misaligned or unknown.
- **Code model**: small PIC (`+/-2 GiB` `.text`/`.data`/`.bss`); the emitter fails closed if any section or relocation addend overflows.

<a id="7-phase-2-mach-o-64-bit-arm64-object-emitter-srcxa_obj_machoaln"></a>
## 7. Phase 2: Mach-O 64-bit ARM64 Object Emitter (`src/obj/xa_obj_macho.aln`)

Verified against `clang --target=arm64-apple-macos14.0 -O2 -c` output inspected via `/opt/llvm/bin/llvm-readobj` and `/opt/llvm/bin/llvm-objdump`.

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

`MH_SUBSECTIONS_VIA_SYMBOLS` (`0x2000`) enables `ld64 -dead_strip` atom splitting without breaking GC root ranges or intra-section branches:

- **Single-atom `__DATA,__data` and `__DATA,__bss`**: only offset 0 is a primary atom (`n_desc = 0`); every later data/bss symbol carries `N_ALT_ENTRY` (`0x0200`), keeping contiguous GC root ranges (`rt_static_roots_start..end`, `xa_const_globals_start..end`, `xa_mut_globals_start..end`) and jump tables intact.
- **Offset-0 anchors**: a non-empty section with symbols only at `off > 0` gets a synthesized local `l_xa_*` primary anchor at offset 0, so `ld64` never leaves leading bytes unowned.
- **`__TEXT,__text` atoms and `ARM64_RELOC_BRANCH26` synthesis**: `xa-macho-analyze-text` scans `__text` once, merging candidates across fall-throughs and non-relocatable PC-relative instructions (`B.cond`, `BC.cond`, `CBZ`/`CBNZ`, `TBZ`/`TBNZ`, `LDR` literal, `ADR`, and `B`/`BL` to non-symbol targets); every non-root or duplicate-offset text symbol is `N_ALT_ENTRY` (`0x0200`).
  - Cross-atom `B`/`BL` to known symbols get `imm26` zeroed and a synthesized `ARM64_RELOC_BRANCH26`. Cross-function 19-bit `B.cond` to shared runtime handlers (e.g. `rt_stack_overflow`) legitimately merge spans (Mach-O has no 19-bit conditional branch relocation); unreachable functions are already tree-shaken via `--shake`.
- **Unaligned text**: if `__text` length or any text symbol offset is not 4-byte aligned, the emitter fails closed to one primary atom at offset 0, marks every other text symbol `N_ALT_ENTRY`, and skips `BRANCH26` patching.

### 7.2 Exact Mach-O ARM64 Relocations (Verified Against Clang/LLVM Reference)

- **Symbol model**: one local `N_SECT` symbol (`n_type = 0x0E`, no `N_EXT`, `n_sect = 1|2|3`, `n_value = sec_addr + sec_off`, e.g. `l_xa_0`, `l_xa_1`, ...) per `ObjBundle.local-defs` entry referenced by a relocation (so `addend == 0` almost always, avoiding 24-bit `ARM64_RELOC_ADDEND` overflow); external defined (`n_type = 0x0F`, `N_SECT | N_EXT`) and undefined (`n_type = 0x01`, `N_UNDF | N_EXT`) symbols carry the Darwin `"_"` prefix.
- **Ordering (as `clang --target=arm64-apple-macos14.0`)**: relocations in every section in **strict descending `r_address` order**; a non-zero addend emits **`ARM64_RELOC_ADDEND` (`type=10, pcrel=0, len=2, extern=0, r_symbolnum=addend24`)** at the **lower array index** (immediately before `PAGE21` or `PAGEOFF12`) with the **identical `r_address`**.
- **Types** (`r_extern = 1` indexes `nlist_64` for both local `N_SECT` and external symbols, as `clang`):
  - `bl _ext` / `b _ext`: `ARM64_RELOC_BRANCH26` (`type=2, pcrel=1, len=2, extern=1, sym=ext_idx`), insn imm26 = `0`.
  - `adrp rd, lbl`: optional `ARM64_RELOC_ADDEND` + `ARM64_RELOC_PAGE21` (`type=3, pcrel=1, len=2, extern=1, sym=lbl_idx`), insn imm = `0`.
  - `add/ldr/str rd, [rn, lbl@PAGEOFF]`: optional `ARM64_RELOC_ADDEND` + `ARM64_RELOC_PAGEOFF12` (`type=4, pcrel=0, len=2, extern=1, sym=lbl_idx`), insn imm12 = `0` (8B aligned for 64-bit `ldr`/`str`).
  - `.quad lbl + addend` in `__DATA,__data`: `ARM64_RELOC_UNSIGNED` (`type=0, pcrel=0, len=3 (8B), extern=1, sym=lbl_idx`), with the **64-bit `addend` stored directly in the 8-byte data slot**.

### 7.3 Darwin Standalone Entrypoint (`_main`)

On `aarch64-apple-darwin` (non-`--lib`), `_main(int argc, char **argv)` (C ABI `x0=argc, x1=argv` from `dyld`) saves `x19..x30`, initializes the 64-bucket futex parking table, allocates the TC via `_mmap`, sets `x28=tc`, computes the stack limit via `_pthread_get_stackaddr_np`/`_pthread_get_stacksize_np`, runs `xa_init_program` and `xa-cli-main` / `--call`, restores `x19..x30`, and returns the exit code in `w0`.

## 8. Wave 0 Interface Freeze & Parallel Agent Swarm Plan

Execution proceeds in **3 structured waves** with **strictly disjoint file ownership**.

**Wave 0 (Coordinator, Sequential: Frozen Shared Interfaces on `feat/mt-wave0-base`)** lands compile-verified, Stage-0-compliant shared definitions so WS-1..WS-4 branch off **100% frozen contracts**:

1. **`src/air/xa_air.aln`**: `(xa-tgt-lookup name)` -> `#(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)` + accessors (`xa-tgt-name`, `xa-tgt-isa`, `xa-tgt-os`, `xa-tgt-obj-fmt`, `xa-tgt-sym-pfx`, `xa-tgt-macho-plat`, `xa-tgt-impl-chain`, `xa-tgt-darwin-p`, `xa-tgt-ios-p`); AIR ops `call.ext` (privileged, `may-safepoint`, raw args/ret, promoted-only variadic tail) and `call.ext.raw` (privileged, `nogc`, no TC access).
   - Capability mask widened to `0..1023` (`!ffi` = `512`); FFI TC slots `ffi-saved-hp` (`70016`) through `ffi-tramp-prev` (`70072`) in `xa-air-tc-slot-info` (+ overlap self-test).
2. **`src/air/xa_air_ra.aln` (owned in Wave 0)**: `xa-air-ra-bridge-inst`: `call.ext` clobbers `(append (xa-air-ra-tgt-all-caller target) (xa-air-ra-tgt-roots target))`, `call.ext.raw` clobbers `(xa-air-ra-tgt-all-caller target)`; `xa-air-ra-bridge-build-uses-raw` skips both leading metadata operands `(sym "...") (i nfixed)`.
3. **Frozen FFI descriptor tuples (`src/comp/xa_ffi_abi.aln` stub header)**: extern `(list 'extern-c alien-name c-sym params-typed ret-type)` with each param `(name . ffi-ty-str)`; export `(list 'export-c c-sym alien-fn params-typed ret-type)`.
4. **Frozen unified relocatable object bundle (`src/obj/xa_obj_elf.aln` & `src/obj/xa_obj_macho.aln` stubs)**, with `xa-obj-elf-emit (bundle) -> str` and `xa-obj-macho-emit (bundle) -> bytes-list`:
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
5. **Module options (`xa-cflags` / `xa-cmod`)**: shared query helpers (`xa-cmod-target-desc`, `xa-cmod-out-obj-p`, `xa-cmod-lib-mode-p`, `xa-cmod-lib-prefix`, `xa-cmod-minos`, `xa-cmod-sdk-ver`) so WS-1..WS-4 never conflict on `xa_comp_mod.aln`.

**Wave 1 (4 Parallel Neon Workers on Isolated Worktrees Branched Off Wave 0: Strictly Disjoint Files!)** (branch/worktree; owned files; deliverables & self-tests):

- **WS-1 Frontend, `!ffi`, AIR Lowering & Header Gen** (`feat/mt-ws1-frontend`): `src/comp/macro/xa_comp_mac.aln`, `src/comp/types/xa_comp_caps.aln`, `src/air/xa_air_lower.aln`, `src/comp/xa_ffi_abi.aln`, `tools/bootstrap/stage0_vm.c`; `!ffi` (bit 9) in analysis/typecheck/Stage-0, `(extern-c ...)` / `(export-c ...)` parsing/validation/typechecking, `ffi-*` builtins, lowering to `call.ext`, C99 `--emit-header`, pure unit tests.
- **WS-2 OS PAL (Linux + Darwin/iOS `libSystem`) & Reentrant GC Walk** (`feat/mt-ws2-pal`): `src/air/rt/xa_air_rt_pal.aln`, `src/air/rt/xa_air_rt.aln`, `src/air/rt/xa_air_rt_w1_data.aln`, `src/xa_air_rt_w1_sys.aln`, `src/air/rt/xa_air_rt_w2_par.aln`, `src/xa_air_rt_w2_sb.aln`.
  - Deliverables: `(impl ...)` chain dispatch; complete `rt_pal_*` (Linux static, Linux `--lib`, Darwin, iOS with verified flags/4-class errnos/144B `stat`/64-bucket `pthread_mutex+cond` parking); GC walker `TC[70056]` FP-segment hop; linearizable `rt_lib_lifecycle_lock` init/attach/detach/shutdown + tracked `rt_perm_chunk_head` teardown + full freeze of `xa_const_globals`/`rt_static_roots`/`rt_sym_buckets`; `rt_lib_tc_free`/`rt_lib_tc_destroy` (`no-tc`); sandbox `"all"=191` & `"ffi"` rejection.
- **WS-3 ELF64 `.o` Writer + x86-64 `call.ext` & C-Export Trampoline** (`feat/mt-ws3-x64-elf`): `src/obj/xa_obj_elf.aln`, `src/ir/xa_ir_asm.aln`, `src/be/x64/xa_be_x64.aln`.
  - Deliverables: full ELF64 `ET_REL` emitter (`EM_X86_64` & `EM_AARCH64` + `.note.GNU-stack`), x86-64 reloc-collecting stream emitter (bypassing templates for `--out-obj`), `call.ext` & `call.ext.raw` (`FSGSBASE`/`arch_prctl` `gs:` save/restore, FP-segment push/pop), x86-64 `export-c` trampoline (`[tramp_fp]=0`, root scrub, `rt_arena_unwind_to_depth`) + `readelf`/`gcc` unit tests.
- **WS-4 Mach-O 64-bit `.o` Writer + AArch64 `call.ext` / Darwin Trampolines** (`feat/mt-ws4-a64-macho`): `src/obj/xa_obj_macho.aln`, `src/be/a64/xa_be_a64.aln`; full `MH_OBJECT` emitter (verified against `clang`/`llvm-readobj`/`llvm-objdump`), AArch64 reloc-collecting emitter (ELF and Mach-O `.o`), AArch64 `call.ext` & `call.ext.raw` (Darwin promoted variadic stack args, FP-segment push/pop, `x18` preserved), AArch64 `export-c` trampoline (`[tramp_fp]=0`, root scrub) + Darwin `_main`.

**Wave 2 (Integration + WS-5 Parallel Tools/Tests/Docs + Independent Red-Team Reviews):**

1. **Integration merge** (coordinator): merge WS-1..WS-4 onto latest `origin/main`, wire `src/xa_comp_mod.aln` & `Makefile` (`COMPILER_MODULES`), assemble `src/xa_compiler_all.aln`, regenerate `src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln`, verify exact **Stage-2 == Stage-3**.
2. **WS-5A (CLI & tool parity)**: `tools/xa_cli.aln`, `tools/xa_xao_linker.aln` (dedup + scanner version bump), `tools/xa_fmt.aln`, `tools/xa_render.aln`, `tools/xa_lean.aln` (pure proofs on `export-c` targets kept), `tools/xa_verify.aln`, `tools/xa_eval_ext.aln`, `tools/xa_air_eval.aln`, `tools/xa_ir_verify.aln`.
   - **WS-5B (Phase 1 & 2 E2E suites + docs)**: live C/pthreads/`-O2 -fomit-frame-pointer`/`gs:`/reentrant-GC/fault-containment/dual-`.a`/`dlopen`-`dlclose` Linux `.o`/`.a`/`.so` harness, Mach-O `llvm-readobj`/`llvm-objdump`/`llvm-ar` + `clang` differential harness, Darwin PAL AIR-verifier gate, docs (`docs/multi-target.md`, `docs/air.md`, `docs/cli-and-tooling.md`, `docs/language-guide.md`, `docs/internals.md`).
3. **Mandatory adversarial red-team review gate**: independent read-only adversarial reviewers (cross-model) over the full merged diff before pushing to `origin/main`.
