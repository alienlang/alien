# Alien Multi-Target & C-ABI Embedding Guide

[Docs Index](README.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [AIR Spec](AIR.md) · [Compiler Internals](internals.md) · [Multi-Target Design](MULTI-TARGET-DESIGN.md)

Alien emits standalone, static Linux ELF64 executables by default (on a [native macOS Apple Silicon host](#native-macos-apple-silicon-host-build), the default is an arm64 Mach-O executable linked by `clang`). It also emits relocatable ELF64, Mach-O, and COFF objects, or final WebAssembly modules, without an external assembler. Use the target's linker or archiver to embed a native object in C, C++, Rust, or Swift. WebAssembly modules load directly in a compatible host.

## 1. Supported Targets & Default Static Invariant

- **`x86-64-linux` *(default)*:**
  - **Accepted Aliases:** `x86_64-linux`, `x86-64`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Static zero-libc ELF64 (`--out-elf`) or relocatable `.o` (`--out-obj`)
- **`aarch64-linux`:**
  - **Accepted Aliases:** `arm64-linux`, `aarch64`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Static zero-libc ELF64 (`--out-elf`) or relocatable `.o` (`--out-obj`)
- **`aarch64-apple-darwin`:**
  - **Accepted Aliases:** `aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`
  - **Object Format:** `Mach-O 64`
  - **Symbol Prefix:** `_`
  - **Default Mode & Target Restrictions:** Relocatable `.o` or host linking, stock or kqueue `--acr`; on a macOS host `--bin` links via `clang`, elsewhere it rejects `--out-elf`; rejects `--safe-jit`
- **`aarch64-apple-ios`:**
  - **Accepted Aliases:** `arm64-ios`
  - **Object Format:** `Mach-O 64`
  - **Symbol Prefix:** `_`
  - **Default Mode & Target Restrictions:** Library `.o` (`--lib` implied), stock or kqueue `--acr`; rejects `--out-elf`, `!jit`, `!exec`
- **`aarch64-apple-ios-sim`:**
  - **Accepted Aliases:** `arm64-ios-sim`
  - **Object Format:** `Mach-O 64`
  - **Symbol Prefix:** `_`
  - **Default Mode & Target Restrictions:** Library `.o` (`--lib` implied), stock or kqueue `--acr`; rejects `--out-elf`, `!jit`, `!exec`
- **`aarch64-linux-android`:**
  - **Accepted Aliases:** `aarch64-android`, `arm64-android`, `android-arm64`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Object/NDK linking only (also `--acr --out-obj`); no `!exec` or `!jit`
- **`x86-64-linux-android`:**
  - **Accepted Aliases:** `x86_64-linux-android`, `android-x64`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Object/NDK linking only (also `--acr --out-obj`); no `!exec` or `!jit`
- **`x86-64-pc-windows-msvc`:**
  - **Accepted Aliases:** `x86_64-pc-windows-msvc`, `x86-64-windows`, `win64`
  - **Object Format:** `COFF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** `.obj` for host linking with the Win64 ABI; no `--out-elf`
- **`wasm32-unknown-unknown`:**
  - **Accepted Aliases:** `wasm32`, `wasm32-web`
  - **Object Format:** `WebAssembly`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Final `.wasm` via `--out-obj`; no native link step
- **`wasm32-wasi`:**
  - **Accepted Aliases:** `wasm32-wasip1`
  - **Object Format:** `WebAssembly`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Final `.wasm` via `--out-obj`; WASI Preview 1 for stdio and clocks

**What stays untouched by default:**
- `alien --file app.aln --out-elf app` on `x86-64-linux` and `aarch64-linux` remains 100% static, zero-libc, and zero-`as`/`ld`/`cc` with unchanged runtime speed (`src/xa_air_rt_x64_tmpl.aln` serves this fast path).
- Static `--out-elf` rejects `(extern-c ...)`, `!ffi`, and `--lib` fail-closed, directing you to `--out-obj <path.o>`.
- Emitted Linux `.o` files use pure PIC codegen (zero `TEXTREL`) and include a non-executable `.note.GNU-stack` section.

## 2. Object Emission, Library Mode & Host Link Flags

### Relocatable Objects & Library Flags

- `--out-obj <path>`: Emit a relocatable `.o` on Linux, Android, or Apple Silicon, a COFF `.obj` on Windows, or a final `.wasm` module on either wasm32 target.
- `--gc-size <bytes>`: Set the initial main-thread nursery at compile time for native C-linked executables (`--out-obj` without `--lib`, or `--link-exe`) and staged Linux ELF64 executables (`--out-elf`, both direct and XAO builds; standalone ELFs also accept runtime `--gc-size`). CLI overrides (`1..4294967296`; runtime accepts `0..4294967296`) are clamped to 64 KiB–1 GiB and rounded up to a 4 KiB boundary (64 KiB on AArch64), and small nurseries scale the old-gen VA ring reservation (`clamp(semi * 16, 4 MiB, 1 GiB)`, override via `ALIEN_OLD_VA_CAP=<bytes|0>`). This does not change library thread heap sizing; on `wasm32`, `--gc-size` overrides the default nursery (including under `--wasm-compact`).
- `--lib`: Library mode (valid with `--out-obj`; implied on `aarch64-apple-ios*`, `--link-shared`, and `--link-staticlib`). Omits `_start`/`_main`, keeps all internal symbols local, tree-shakes unused CLI/REPL code, forbids mutable `defvar` globals, and exports only user `(export-c ...)` symbols plus the 5 lifecycle functions.
- `--lib-prefix <ident>`: Optional ASCII C identifier matching `^[A-Za-z_][A-Za-z0-9_]*$` (default `""`). Applies **only** to the 5 lifecycle exports (`<pfx>alien_*`), letting multiple Alien static libraries link into one host binary without symbol collisions. User `(export-c "c_name" ...)` and `(extern-c ...)` names are never prefixed.
- `--emit-header <path>`: Emit a deterministic C99/C++-guarded header with lifecycle declarations, callback typedefs, and user exports.
- `--emit-modulemap <path>`: Emit a Clang/Swift modulemap for the generated header. Requires `--emit-header`.
- `--a64-lse` / `--no-a64-lse`: Force ARMv8.1-A LSE atomics or ARMv8.0 LL/SC atomics on any AArch64 target (auto-enabled on macOS, iOS Simulator, and iOS `>= 16`; overrides `ALIEN_A64_LSE`).
- `--minos <major.minor[.patch]>`: Override `LC_BUILD_VERSION.minos` on Apple targets (defaults: `14.0.0` macOS, `17.0.0` iOS and iOS Simulator).
- `--sdk-version <major.minor[.patch]>`: Optional `LC_BUILD_VERSION.sdk` on Apple targets (default `0` / `n/a`, matching `clang`).
- `--wasm-no-eh`, `--wasm-no-simd`, `--wasm-no-tail-call`, `--wasm-compact`, `--wasm-strip`, `--wasm-min-pages <N>`, `--wasm-max-pages <N>`, `--wasm-import-memory`, `--wasm-embedded`: Opt-in freestanding/embedded and imported-memory `wasm32` output flags (see [WebAssembly Freestanding & Embedded Output Flags](#webassembly-freestanding--embedded-output-flags)).

### Optional Host Link Convenience Flags (`alien` CLI)

The `alien` CLI can emit a temporary `.o` and invoke host `cc` or `ar` directly (failing cleanly if the host tool is absent):

- `--link-exe <path>`: Emit a temp `.o` and link a native executable via host `cc` (automatically passes `-pthread` on Linux).
- `--link-shared <path>`: Emit a temp `.o` in `--lib` mode and link a shared library (`.so` with `-shared -pthread` on Linux; `.dylib` with `-dynamiclib` on macOS).
- `--soname <name>`: ELF `DT_SONAME` for `--link-shared` on Linux and Android. Android links default it to the output file name and always pass `-Wl,-z,noexecstack` and `-Wl,-z,text`, so the `.so` has a non-executable `PT_GNU_STACK` and fails to link rather than carry `DF_TEXTREL`.
- `--link-staticlib <path>`: Emit a temp `.o` in `--lib` mode and archive a static library (`.a`) via `ar rcs`.
- `--link-lib <name>` / `--link-dir <dir>`: Repeatable `-l<name>` and `-L<dir>` flags forwarded to `--link-exe` and `--link-shared`.

For Android, use the NDK target linker or set `ANDROID_NDK_HOME` (or `ANDROID_NDK_ROOT`) for CLI linking. `--android-api` defaults to 26. For COFF objects, use a Win64-compatible toolchain and link the required Windows import libraries. Neither WebAssembly target takes `--link-*` flags.

**Linux host linking contract:** Linux `--out-obj` (`--lib` and C-main objects) and `.a` archives call standard POSIX `pthread_*`, `getauxval`, and `clock_gettime` symbols for thread-local GC contexts, stack-limit probing, and vDSO wall-clock reads. Always link Linux host binaries with `-pthread` (and standard `libc`). On macOS and iOS, all required symbols live in `libSystem` (`-lSystem`, linked automatically by `clang`/`ld64`).

**Android runtime contract:** Android objects make system calls directly through the Linux kernel ABI, but every runtime thread (the `par-let` / `pmap-vec` / `pfold` / `future` worker pool) is a joinable Bionic `pthread_create` thread with an 8 MiB stack, entered through a machine-level start trampoline. `alien_lib_shutdown()` stops and `pthread_join`s every pool worker before it returns `0`, so no worker is left running library code when the host calls `dlclose()`. The trampoline never writes `TPIDR_EL0` on AArch64 and never touches `%gs`, FSGSBASE or `arch_prctl` on x86-64 (`tc-r15`), so app seccomp policy and Bionic TLS stay intact. If `pthread_create` fails for the first worker, the pool falls back to running every task on the calling thread. All imports (`pthread_*`, `malloc`, `free`, `__errno`) resolve against Bionic `libc.so` at API 26, so no `-pthread` flag is needed. Link with NDK clang (for example `aarch64-linux-android26-clang -shared -fPIC ... -llog`). Pass `-Wl,-z,max-page-size=16384` for 16 KiB page-size devices. [`tests/multi_target/android_ndk_test.aln`](../tests/multi_target/android_ndk_test.aln) links and audits real NDK builds and runs static Bionic builds on the host.

**Android actors and `--acr`:** `!actors` is allowed on both Android triples (only `!exec` and `!jit` are denied). Stock actors and node threads are Bionic `pthread_create` threads on pthread-owned 8 MiB stacks; while a library is initialized they stay joinable, so `alien_lib_shutdown()` wakes parked actors, waits for them and joins them before it returns `0`. `--acr --out-obj` (exe or `--lib`) builds an ELF64 object with the ACR green-actor runtime on the Linux `epoll` reactor over raw syscalls (`epoll_create1`, `epoll_ctl`, `epoll_pwait`, `eventfd2`, `accept4`, `futex`, ...). Every scheduler worker, reactor, dirty-I/O, control and node thread starts through Bionic `pthread_create` and the same start trampoline; the AArch64 context switch only moves `x28` (it never writes `TPIDR_EL0` or touches `x18`) and the x86-64 one installs the incoming TC with `mov r15, rdx` (`tc-r15`, no `%gs`, FSGSBASE or `arch_prctl`). Android objects never issue `statx` (`newfstatat` only), `io_uring_*` or `epoll_pwait2` (the stubs return `-ENOSYS`), or a raw `clone`. In an `--acr --lib` build every ACR thread is a joinable pthread, so once the host detached its threads and the green actors finished, `alien_lib_shutdown()` stops and joins them, frees the ACR memory and fds and returns `0`, and the host may `dlclose()` the library (see [ACR: Embedding ACR in a host process](ACR.md#4-cli-flags-and-runtime-configuration-knobs)). Build with `build/alien --target aarch64-linux-android --acr --lib-dir lib --file app.aln --out-obj app.o` (plus `--lib`, `--lib-prefix`, `--emit-header` and `--emit-modulemap` for a library) and link with NDK clang as above (`--acr-coop`, `--acr-rt-qos` and `--acr-workers` stay unsupported for objects; set `ALIEN_ACR_WORKERS` in the process instead). [`tests/multi_target/android/AlienBridge.java`](../tests/multi_target/android/AlienBridge.java) is the Java side of the JNI fixture: the suite runs it on the host JVM and dexes it with `d8` for ART (`dalvikvm -Djava.library.path=. -cp AlienBridge.dex com.example.AlienBridge`).

## 3. C-ABI Language Surface: `export-c`, `extern-c`, and `!ffi`

### Top-Level Declarations

```lisp
;; Import a C function from libc / libm / host code (callers require !ffi)
(extern-c c-hypot "hypot" ((x f64) (y f64)) -> f64)
(extern-c c-strlen "strlen" ((s c-str)) -> i64)

;; Export a pure or effectful Alien function with a C-ABI trampoline
(def my-compute ((a i64) (b f64)) -> f64
  (+ (* (int->f64 a) 2.0) b))

(export-c "exact_compute" my-compute ((a i64) (b f64)) -> f64)
```

Static validation rules:
- All C symbol names and `--lib-prefix` must match `^[A-Za-z_][A-Za-z0-9_]*$`, with zero collisions across `export-c`, `extern-c`, lifecycle exports, and `main`/`_start` (`__start` on Darwin, which prepends `_` to every symbol).
- Reserved export names: an `export-c` name, and every lifecycle export a `--lib-prefix` generates (`<pfx>alien_*`), is rejected at compile time (`<name> is reserved: <why>`) when it
  - starts with an internal runtime namespace the object defines its own routines under: `rt_`, `xa_`, or `acr_`;
  - starts with `_` at all (`_foo`, `_`, `_9`, `__foo`, `_Foo`): C99 7.1.3 reserves leading-underscore file-scope identifiers, and Apple Mach-O prepends one more `_`, so `_foo` would be emitted as `__foo`;
  - is in the `pthread_` namespace, or is a libc/libSystem symbol the Alien runtime imports;
  - is a core libc/libm/loader name whose global definition would interpose it process-wide (`malloc`, `free`, `memcpy`, `strlen`, `exit`, `errno`, `getauxval`, `dlopen`, `printf`, `syscall`, `setjmp`, `_init`, `_fini`, and the rest of `xa-ffi-libc-reserved-p` in [`src/xa_ffi_abi.aln`](../src/xa_ffi_abi.aln)).
  - `_start` and `main` keep their collision diagnostic (`collides with reserved symbol _start`), and `extern-c` imports are not restricted: Alien code may still call `malloc` or `getauxval`.
- Duplicate `extern-c` declarations for the same C symbol must have identical C signatures.
- FFI v2 signatures accept **0 to 16 parameters total**. Native arguments that exceed the ABI's register budget are passed on the stack. SysV x86-64 uses 6 GPR and 8 FP registers, AArch64 uses 8 of each, and Win64 uses four positional register slots plus shadow space. Fixed stack arguments on Apple arm64 are packed at natural alignment.
- `export-c` targets must be monomorphic, non-variadic, single-return top-level `def`/`def-` functions with no affine `!T` parameters.

A native `extern-c` parameter can declare a callback pointer with `(c-fn ((arg i32)) -> i64)`. Pass it `(ffi-callback handler ((arg i32)) -> i64)`, where `handler` is a top-level Alien function of matching signature. This is a C-callable trampoline, not a capturing closure. `ffi-callback` is not supported on wasm32; the Wasm backend does not emit native callback trampolines.

**x86-64 host `gs:` around `extern-c` calls and standalone callbacks:** Alien code addresses its Thread Context through `gs:`, so on x86-64 a `--lib` object, and a standalone `--out-obj` program whose host set `gs:` before Alien `main` (for example in a C constructor), swap the host `gs:` base back in for the duration of every `extern-c` call (both register-only and >6-GPR / >8-FPR stack-arg calls, via `wrgsbase` or `arch_prctl(ARCH_SET_GS)` when FSGSBASE is unavailable), in the main thread and in every spawned actor thread. A standalone `--out-obj` program whose host never set `gs:` (the glibc default: x86-64 libc keeps its TLS in `fs:`) skips both swaps, so its `extern-c` calls cost the same as a plain C call, and C code called from Alien then sees the Alien Thread Context in `gs:`, which it must leave unchanged. Standalone `export-c` and `ffi-callback` entries recover the running Alien thread's TC via the stack-range-checked `rt_sa_main_tc` main-thread anchor (lock-free fast path) and the live spawned-thread registry (`rt_sa_thr_head` under `rt_sa_thr_lock`), read the caller's `gs:` as `old_gs`, install the Alien TC into `gs:` if needed (leaving `TC[70032]` untouched when `old_gs == TC` so nested `extern-c` calls and actors spawned inside callbacks keep the real host `gs:`), and restore `old_gs` on exit (failing closed with `0` on foreign threads). AArch64 keeps the Thread Context in `x28` and never touches `TPIDR_EL0` around C calls.

### `!ffi` Capability & Security Boundaries

`!ffi` is capability bit 9 (`512`) and represents an **unsafe foreign-memory capability** (analogous to Rust `unsafe`):
- Moving Alien heap pointers (`val`) never escape into C.
- Alien enforces null checks (`ptr != 0`), length bounds (`0 <= len <= 256 MiB`), 64-bit pointer arithmetic overflow checks, and interior-NUL checks on outbound `c-str`.
- Validity, mappedness, alignment, and lifetime of foreign C pointers are C-side preconditions. Passing a dangling or unmapped pointer from C can fault the host process outside `xa-try` containment.
- `--caps none` rejects `!ffi`. Sandboxes (`xa-jit-sandbox*`) unconditionally reject `"ffi"` (sandbox `"all"` stays `191`, never including `!ffi`).
- Pure `def` functions targeted by `export-c` keep full Lean 4 (`--verify`) and native (`--verify-native`) proof extraction because `export-c` wraps them separately without tainting the pure target. Functions calling `extern-c` or `ffi-*` are treated as opaque `!ffi` effects.

### FFI Scalar Types

Alien's source `i64` type is a **61-bit signed fixnum** (`[-2^60, 2^60 - 1]`), while `int` represents arbitrary-precision integers (61-bit fixnum fast path plus BigInt promotion). The scalar FFI types map them without silent truncation:

- **`i64`:**
  - **C99 Type (`--emit-header`):** `int64_t`
  - **Permitted Alien Type(s):** `int` *(full 64-bit)* or `i64` *(61-bit checked)*
  - **Positions:** param, return
  - **Marshaling Contract:** `int`: exact signed 64-bit (fixnum or 2-limb BigInt; outbound traps outside `[-2^63, 2^63-1]`). `i64`: 61-bit fixnum; inbound outside `[-2^60, 2^60-1]` traps cleanly.
- **`u64`:**
  - **C99 Type (`--emit-header`):** `uint64_t`
  - **Permitted Alien Type(s):** `int`
  - **Positions:** param, return
  - **Marshaling Contract:** Exact unsigned 64-bit (outbound traps if `< 0` or `>= 2^64`).
- **`i32`:**
  - **C99 Type (`--emit-header`):** `int32_t`
  - **Permitted Alien Type(s):** `i64` or `int`
  - **Positions:** param, return
  - **Marshaling Contract:** Inbound sign-extended; outbound checked in `[-2^31, 2^31-1]`.
- **`u32`:**
  - **C99 Type (`--emit-header`):** `uint32_t`
  - **Permitted Alien Type(s):** `i64` or `int`
  - **Positions:** param, return
  - **Marshaling Contract:** Inbound zero-extended; outbound checked in `[0, 2^32-1]`.
- **`f64`:**
  - **C99 Type (`--emit-header`):** `double`
  - **Permitted Alien Type(s):** `f64`
  - **Positions:** param, return
  - **Marshaling Contract:** Direct IEEE-754 double (`xmm0..7` / `d0..7`).
- **`f32`:**
  - **C99 Type (`--emit-header`):** `float`
  - **Permitted Alien Type(s):** `f64`
  - **Positions:** param, return
  - **Marshaling Contract:** Widened `f32 -> f64` on entry; narrowed `f64 -> f32` on exit.
- **`bool`:**
  - **C99 Type (`--emit-header`):** `bool`
  - **Permitted Alien Type(s):** `bool`
  - **Positions:** param, return
  - **Marshaling Contract:** On ingress, only the low byte is defined: `0` maps to `nil`, nonzero maps to `t`. Alien returns canonical `0` or `1`.
- **`c-ptr`:**
  - **C99 Type (`--emit-header`):** `void *`
  - **Permitted Alien Type(s):** `int` *(opaque 64-bit address)*
  - **Positions:** param, return
  - **Marshaling Contract:** Bit-preserving unsigned 64-bit address (preserves ARM64 TBI/PAC top bits; never traced by GC).
- **`c-str`:**
  - **C99 Type (`--emit-header`):** `const char *`
  - **Permitted Alien Type(s):** `str`
  - **Positions:** **param only**
  - **Marshaling Contract:** `export-c`: rejects `NULL`, bounded `strnlen` up to 16 MiB, copies into immutable Alien `str`. `extern-c`: rejects interior NUL bytes, copies to NUL-terminated temp buffer freed on return or unwind. Not supported as a return type.
- **`void`:**
  - **C99 Type (`--emit-header`):** `void`
  - **Permitted Alien Type(s):** any
  - **Positions:** **return only**
  - **Marshaling Contract:** Discards Alien return value.

### Foreign Memory Builtins (`ffi-*`)

All `ffi-*` builtins require `!ffi` except the pure null-pointer helpers:

- **`(ffi-null-ptr)`:**
  - **Signature:** `-> int`
  - **Cap:** *(pure)*
  - **Behavior:** Returns `0`.
- **`(ffi-ptr-null? p)`:**
  - **Signature:** `int -> bool`
  - **Cap:** *(pure)*
  - **Behavior:** Returns `(= p 0)`.
- **`(ffi-ptr-add p off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Rejects `p == 0` and 64-bit wraparound overflow; returns `p + off`.
- **`(ffi-read-bytes ptr len)`:**
  - **Signature:** `int i64 -> u8-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Checks `ptr != 0` and `0 <= len <= 256 MiB`; copies into immutable `u8-vec`.
- **`(ffi-write-bytes ptr cap bytes)`:**
  - **Signature:** `int i64 (or u8-vec str) -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Checks `ptr != 0` and `(len bytes) <= cap`; accepts `u8-vec` OR `str` (zero intermediate copy), returns bytes written.
- **`(ffi-read-str ptr len)`:**
  - **Signature:** `int i64 -> str`
  - **Cap:** `!ffi`
  - **Behavior:** Checks `ptr != 0` and `0 <= len <= 256 MiB`; copies into Alien `str`.
- **`(ffi-read-cstr ptr max-len)`:**
  - **Signature:** `int i64 -> (? str)`
  - **Cap:** `!ffi`
  - **Behavior:** Returns `nil` if `ptr == 0`; else scans up to `min(max-len, 16 MiB)` for NUL (traps if unterminated).
- **`(ffi-read-i64 ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked 64-bit signed load at `ptr + off` (traps `ptr + off == 0`).
- **`(ffi-write-i64 ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked 64-bit signed store at `ptr + off` (traps `ptr + off == 0`). Returns `nil`.
- **`(ffi-read-u32-be ptr off)`:**
  - **Signature:** `int int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked big-endian unsigned 32-bit load at `ptr + off` via native `bswap`/`rev32` (returns `0..2^32-1`; traps `ptr + off == 0`).
- **`(ffi-write-u32-be ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked big-endian unsigned 32-bit store at `ptr + off` (`val` in `0..2^32-1`; traps `ptr + off == 0`). Returns `nil`.
- **`(ffi-read-u64-be ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked big-endian unsigned 64-bit load at `ptr + off` via native `bswap`/`rev` (returns fixnum `< 2^60` or exact BigInt; traps `ptr + off == 0`).
- **`(ffi-write-u64-be ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked big-endian unsigned 64-bit store at `ptr + off` (`val` in `0..2^64-1`; traps `ptr + off == 0`). Returns `nil`.
- **`(ffi-read-f64 ptr off)`:**
  - **Signature:** `int int -> f64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked IEEE-754 `f64` load at `ptr + off` (traps `ptr + off == 0`); inline zero-alloc unboxed fast path for float consumers.
- **`(ffi-write-f64 ptr off val)`:**
  - **Signature:** `int int f64 -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked IEEE-754 `f64` store at `ptr + off` (accepts `f64` or integer; traps `ptr + off == 0`); inline unboxed fast path. Returns `nil`.
- **`(ffi-read-f32 ptr off)`:**
  - **Signature:** `int int -> f64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked IEEE-754 binary32 load at `ptr + off`, widened exactly via `cvtss2sd`/`fcvt` to `f64` (traps `ptr + off == 0`); inline zero-alloc unboxed fast path.
- **`(ffi-write-f32 ptr off val)`:**
  - **Signature:** `int int f64 -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked IEEE-754 binary32 store at `ptr + off` (`f64` narrowed via `cvtsd2ss`/`fcvt`; exact single-rounding for integers matching `f32-vec-set`; traps `ptr + off == 0`); inline unboxed fast path. Returns `nil`.
- **`(ffi-read-u8 ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked unsigned 8-bit load at `ptr + off` (returns `0..255`; traps `ptr + off == 0`).
- **`(ffi-write-u8 ptr off byte)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked unsigned 8-bit store at `ptr + off` (`byte` must be `0..255`; traps `ptr + off == 0`). Returns `nil`.
- **`(ffi-memcpy dst src n)`:**
  - **Signature:** `int int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Raw NON-OVERLAPPING `memcpy` of `n` bytes (`0 <= n <= 256 MiB`); null-checked. Overlapping `dst`/`src` is undefined (not `memmove`). Returns `n`.
- **`(ffi-copy-at dst dst-off src src-off n)`:**
  - **Signature:** `int i64 int i64 i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless non-overlapping copy of `n` bytes from `src + src-off` to `dst + dst-off` (`0 <= n <= 256 MiB`); null- and wrap-checked. Returns `n`.
- **`(ffi-memset dst byte n)`:**
  - **Signature:** `int int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Raw `memset` of `n` bytes to `byte` (`0..255`, `0 <= n <= 256 MiB`); null-checked. Returns `n`.
- **`(ffi-alloc-buf n)`:**
  - **Signature:** `i64 -> int`
  - **Cap:** `!ffi`
  - **Behavior:** PAL anonymous page-aligned raw buffer allocation outside the GC heap (`0 < n <= 256 MiB`); returns raw pointer `int`. Release with `ffi-free-buf`.
- **`(ffi-free-buf ptr n)`:**
  - **Signature:** `int i64 -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** PAL `munmap` of a page-aligned raw buffer allocated via `ffi-alloc-buf` or `ffi-secret-alloc`; returns `nil`.
- **`(ffi-secret-alloc n)`:**
  - **Signature:** `i64 -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Like `ffi-alloc-buf` (anonymous page-rounded mapping outside the GC heap, `0 < n <= 256 MiB`, free with `ffi-free-buf`), plus best-effort `MADV_DONTDUMP` and `MADV_WIPEONFORK` on Linux for key material. A negative `n` maps `-n` bytes and also tries `mlock(2)`, storing its result (`0`, or `-EPERM` / `-ENOMEM` under `RLIMIT_MEMLOCK`; `-ENOSYS` on Apple and Windows) in the first 8 bytes; `ffi-free-buf` drops the lock with the mapping. Backs `SecretBuf` in [`lib/crypto_secret.aln`](../lib/crypto_secret.aln).
- **`(ffi-zeroize! ptr n)`:**
  - **Signature:** `int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Wipe `n` bytes at `ptr` (`0 <= n <= 256 MiB`, null- and wrap-checked) with release-ordered stores and a trailing full fence, which no optimizer pass removes as dead stores. Returns `n`.
- **`(ffi-find-json-special ptr start end)`:**
  - **Signature:** `int i64 i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless zero-copy SIMD scan over foreign `ptr[start..end)` for the next control byte, `"`, `\`, or non-ASCII byte; returns its offset or `end`.
- **`(ffi-skip-json-ws ptr start end)`:**
  - **Signature:** `int i64 i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless zero-copy skip of ASCII JSON whitespace over foreign `ptr[start..end)`; returns offset of the first non-whitespace byte or `end`.
- **`(ffi-span-eq ptr off lit-str)`:**
  - **Signature:** `int i64 str -> bool`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless zero-copy byte comparison of foreign `ptr[off..off+len(lit-str))` against Alien string `lit-str`.
- **`(ffi-scan-copy-json-str dst dst-off dst-cap src src-off src-end)`:**
  - **Signature:** `int i64 i64 int i64 i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Validate and copy a plain ASCII JSON string from foreign `src[src-off..src-end)` into `dst[dst-off..dst-cap)`, returning the offset after the closing quote (or negative sentinel `-1` escape/control/non-ASCII, `-2` missing quote, `-4` insufficient capacity with zero writes).
- **`(ffi-parse-i64-to src pos end out out-off)`:**
  - **Signature:** `int i64 i64 int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless decimal `i64` parser reading foreign `src[pos..end)` and storing the parsed 64-bit integer at `out + out-off`; returns end offset or negative error sentinel.
- **`(ffi-write-i64-dec out pos cap val)`:**
  - **Signature:** `int i64 i64 int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless zero-division SWAR8 decimal `i64` formatter writing signed 64-bit `val` (fixnum or signed-64-bit BigInt) as ASCII digits into foreign `out[pos..cap)`; atomic on buffer full (returns `-1` with zero bytes written), else returns new offset `pos + len`. Traps on NULL `out`, `pos < 0`, `pos > cap`, `cap > 256 MiB`, non-integer `val`, or `val` outside `[-2^63, 2^63 - 1]`.
- **`(ffi-parse-f64-to src pos end out out-off)`:**
  - **Signature:** `int i64 i64 int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless decimal `f64` parser reading foreign `src[pos..end)` and storing the IEEE-754 double at `out + out-off`; returns end offset or negative error sentinel.
- **`(ffi-f64-dot-ptr a-ptr b-ptr n)`:**
  - **Signature:** `int int i64 -> f64`
  - **Cap:** `!ffi`
  - **Behavior:** Zero-copy 4-accumulator AVX2+FMA3 (SSE2 fallback) / NEON dot product of two raw `double*` buffers (`0 <= n <= 2^28`; `n == 0` returns `0.0` without dereferencing).
- **`(ffi-f64-dot-norm-ptr a-ptr b-ptr n)`:**
  - **Signature:** `int int i64 -> (values f64 f64)`
  - **Cap:** `!ffi`
  - **Behavior:** Single-pass 4-accumulator AVX2+FMA3 (SSE2 fallback) / NEON fused `dot(a, b)` and `norm2(b)` over two raw `double*` buffers returning `(values dot norm2)`.
- **`(ffi-read-f64-vec ptr n)`:**
  - **Signature:** `int i64 -> f64-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` `f64`s into a fresh immutable `f64-vec` (`0 <= n <= 32 Mi`); null-checked.
- **`(ffi-read-f64-vec-into! dst ptr n)`:**
  - **Signature:** `f64-vec int i64 -> f64-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` doubles (`n == (len dst)`). Zero-alloc in-place via FBIP when `dst` is statically proven unique (`!f64-vec`) and passes the runtime ownership guard (not sandboxed and inside owned nursery/arena/old-gen); for shared/aliased `f64-vec` or first-class calls, validates `dst` and `n == (len dst)` and returns a fresh immutable `f64-vec` copy via `ffi-read-f64-vec` without mutating `dst`.
- **`(ffi-write-f64-vec ptr cap v)`:**
  - **Signature:** `int i64 f64-vec -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` from `f64-vec` `v` into `ptr[0..cap*8)`; null-checked, `(len v) <= cap`. Returns `(len v)`.
- **`(ffi-read-i64-vec ptr n)`:**
  - **Signature:** `int i64 -> i64-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` `i64`s into a fresh immutable `i64-vec` (`0 <= n <= 32 Mi`); null-checked.
- **`(ffi-write-i64-vec ptr cap v)`:**
  - **Signature:** `int i64 i64-vec -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` from `i64-vec` `v` into `ptr[0..cap*8)`; null-checked, `(len v) <= cap`. Returns `(len v)`.

### C-ABI Lifecycle Functions & `dlclose` Quiescence Contract

Every `--lib` artifact exports 5 lifecycle functions (prefixed by `--lib-prefix` when set):

```c
uint32_t    <pfx>alien_abi_version(void);       /* Returns 1 */
int32_t     <pfx>alien_lib_init(void);          /* 0 = ok, -1 = failed (idempotent) */
int32_t     <pfx>alien_lib_thread_detach(void); /* 0 = ok, -1 = busy (reentrant) or TLS error */
int32_t     <pfx>alien_lib_shutdown(void);      /* 0 = ok, -1 = active attached threads remain */
const char *<pfx>alien_last_error(void);        /* Thread-local UTF-8 message or NULL */
```

The POSIX lifecycle details below apply to Linux and Apple. Win64 uses Windows TLS rather than `pthread_key_t`; explicitly detach calling threads before shutdown. WebAssembly uses per-instance state; its thread detach and shutdown exports do not perform native thread cleanup.

- **Thread safety & reentrancy**: Calling `<pfx>alien_lib_init()` explicitly is recommended, though the first `export-c` call also initializes lazily. Each calling OS thread lazily attaches a private Alien Thread Context (TC) stored in a `pthread_key_t` (zero locks on hot-path calls) and automatically cleans it up on thread exit. Reentrant `C -> Alien -> C -> Alien` call chains and GC across arbitrary C frames are fully supported.
- **Fault containment**: Alien runtime traps never unwind through foreign C/C++/Swift frames and never call `exit_group`/`_exit`. On trap, the trampoline cleans up arenas and temporary FFI buffers, records the UTF-8 message for `<pfx>alien_last_error()` (valid until the next Alien call or thread detach on that thread), and returns a zero sentinel (`0`, `0.0`, or `NULL`). Throwing C++ exceptions, calling `longjmp()`, or POSIX thread cancellation across active Alien frames is Undefined Behavior.
- **Host quiescence & `dlclose` contract**: Before calling `<pfx>alien_lib_shutdown()` or `dlclose()`, the host **must quiesce** all concurrent calls into the library (including unattached callers, `alien_lib_init()`, `alien_last_error()`, and `export-c` functions) and either join all worker threads or call `<pfx>alien_lib_thread_detach()` on every thread that invoked the library. `<pfx>alien_lib_shutdown()` fails closed with `-1` (`EBUSY`) if any attached thread remains, and otherwise deletes the `pthread_key_t`, unmaps all permanent allocator slabs, and destroys Darwin futex table mutexes/condvars with zero leaks across `dlopen`/`dlclose` cycles.

## 4. Apple Silicon Mach-O Embedding (macOS, iOS & Swift/Xcode)

Alien cross-compiles directly from Linux or macOS to Apple Silicon `Mach-O 64-bit` relocatable objects (`MH_OBJECT`) with zero Apple SDK or assembler required during `.o` emission:

```bash
# macOS Apple Silicon static library + C header
build/alien --target aarch64-apple-darwin --lib --lib-prefix exact_ \
  --minos 14.0 --file exact_core.aln \
  --out-obj build/exact_core_macos.o \
  --emit-header build/exact_core.h

# iOS device and iOS Simulator object files (--lib is implied on iOS)
build/alien --target aarch64-apple-ios --lib-prefix exact_ \
  --minos 17.0 --file exact_core.aln --out-obj build/exact_core_ios.o

build/alien --target aarch64-apple-ios-sim --lib-prefix exact_ \
  --minos 17.0 --file exact_core.aln --out-obj build/exact_core_iossim.o
```

On macOS/Xcode, archive and bundle into an XCFramework or Swift package (`ExactKit` / C target):

```bash
# Package each slice into a static archive
libtool -static -o build/libexact_macos.a build/exact_core_macos.o
libtool -static -o build/libexact_ios.a build/exact_core_ios.o
libtool -static -o build/libexact_iossim.a build/exact_core_iossim.o

# Or create an XCFramework with build/exact_core.h for Xcode / SwiftPM
xcodebuild -create-xcframework \
  -library build/libexact_ios.a -headers build/ \
  -library build/libexact_iossim.a -headers build/ \
  -library build/libexact_macos.a -headers build/ \
  -output build/ExactCore.xcframework
```

To automate the three slices, use [`tools/scripts/build-xcframework.aln`](../tools/scripts/build-xcframework.aln):

```bash
build/alien-run --lib-dir lib tools/scripts/build-xcframework.aln \
  --file exact_core.aln --name ExactCore --lib-prefix exact_ --out build/exact-kit
```

The script archives each slice and emits its header, modulemap, and a deterministic `xcframework-plan.json`. It runs `xcodebuild` when available. Use `--plan-only` to inspect the planned compiler argv without running the compiler, archiver, or Xcode. Use `--dry-run` to build the slices but skip `xcodebuild`.

Pass `--acr` to archive a green-actor `--lib` object instead of the stock runtime. The script emits matching headers and modulemaps in a separate stock pass, so ACR packaging uses the default deployment versions. Pass `--slices macos-arm64` for a macOS-only package, or omit `--slices` to select macOS, iOS, and iOS Simulator. `--gc-size` accepts decimal bytes or binary unit suffixes such as `16M` and `256M`; the script normalizes the value to decimal bytes and forwards it to `alien`. The Apple compiler currently uses this option for executable entry points, not to resize host-thread nurseries in `--lib` objects.

To generate a SwiftPM package for the ExactMarkdown demo, run the following on an Apple Silicon Mac with the Alien tools and Xcode installed:

```bash
build/alien-run --lib-dir lib tools/scripts/build-xcframework.aln \
  --file tests/multi_target/exact_markdown_poc/exact_md.aln \
  --name ExactMarkdown --lib-prefix exact_ --out build/exact-swift \
  --emit-swift-package build/exact-swift -O2
swift test --package-path build/exact-swift
```

`--name` sets the Clang module and XCFramework names. `--swift-module` optionally overrides the Swift naming stem (the default is `ExactMarkdown`, yielding `ExactMarkdownSwift` and `ExactMarkdownRuntime`). The generated wrapper exposes `initialize()`, `threadDetach()`, and `shutdown()` as status-returning methods and copies the calling thread's diagnostic with `lastError()`. The corresponding `*Checked()` methods throw on a nonzero status. The smoke test leaves the runtime initialized by default; to test process-final shutdown, run `ALIEN_XCTEST_SHUTDOWN=1 swift test --package-path build/exact-swift --filter testRuntimeLifecycle` in a dedicated test process. Use `--dry-run` on Linux to generate and print `Package.swift`, compile the three slice objects and headers, and write an `xcframework-preview/Info.plist`. Dry-run never invokes `xcodebuild` or creates a placeholder binary target. It also archives the slices if `llvm-ar` is available. Complete the binary target on macOS using the `xcodebuild` command from `xcframework-plan.json`, resolving its relative paths from `--out`.

**Apple platform invariants:**
- **100% public `libSystem` ABI**: Every OS operation lowers through `src/xa_air_rt_pal.aln` to public `libSystem` C symbols (`_mmap`, `_pthread_*`, `_clock_gettime`, `_arc4random_buf`, `___error`, etc.). Zero raw `svc #0x80` syscalls and zero private SPIs (futex parking uses a 64-bucket `pthread_mutex_t`/`pthread_cond_t` table).
- **Kqueue ACR on every Apple target**: `--acr` builds the green-actor runtime with the Darwin `kqueue` reactor for `aarch64-apple-darwin` executables and objects and for `aarch64-apple-ios` / `aarch64-apple-ios-sim` library objects (live-verified on macOS 26.6 and the iPhoneOS 27.3 SDK).
- **Strict iOS fail-closed rules**: `aarch64-apple-ios` and `aarch64-apple-ios-sim` reject `!jit`, `!exec`, `--out-elf`, and non-`--lib` builds at compile time (an iOS `--acr` build is always a library object). macOS-only symbols (`_posix_spawn`, `_NSGetExecutablePath`, `MAP_JIT`, `_pthread_jit_write_protect_np`) are never emitted in iOS objects.
- **ARM64 ABI discipline**: Register `x18` (Apple platform register) is strictly reserved and never allocated or clobbered.

### Native macOS Apple Silicon Host Build

On a Mac with Apple Silicon (`uname -sm` is `Darwin arm64`), the `Makefile` builds the whole toolchain as native arm64 Mach-O executables. Every stage compiles to a Mach-O object with `xa-compile-air-obj-cli --target aarch64-apple-darwin` and links it with Apple `clang -arch arm64 -mmacosx-version-min=$(MACOS_MINOS) ... -lpthread -lm`. Linux hosts keep the static ELF build unchanged.

```bash
# Cold bootstrap: Apple clang builds tools/bootstrap/stage0_vm.c, the C VM compiles the Stage-1 Mach-O object
# (or link one cross-built on Linux: make bootstrap BOOTSTRAP_OBJ=stage1_macos.o), then make compiler and make tools run
make bootstrap

# Reuse a SHA-256-verified build, or build through the Mach-O fixed point on a cache miss
make compiler
# Require exact stage2.o == stage3.o now, without using or populating the cache
make compiler NO_CACHE=1

# All native tools (build/alien, alien-fmt, alien-run, alien-test, alien-eval, alien-link, ...) as arm64 executables
make -j8 all

# Without --target, build/alien targets aarch64-apple-darwin: --bin emits a temporary .o and links it with clang
build/alien --file examples/hello_pure.aln --bin hello && ./hello
build/alien --acr --lib-dir lib --file examples/tcp_actors.aln --bin tcp_actors   # kqueue ACR executable
build/alien --target x86-64-linux --file app.aln --bin app_linux                    # explicit cross targets still work

# Native host checks, then the Apple Phase 2B suite with --no-skip against the real SDK (SDKROOT from xcrun)
make test-mt
```

- **`--call` on the Mach-O compiler**: the Linux `build/alien-compiler` dispatches `--call <fn>` in its ELF runtime. The macOS build appends [`tools/cli/xa_compiler_main.aln`](../tools/cli/xa_compiler_main.aln) to the compiler sources. It is the object's `xa-cli-main` entry and accepts the same `--call`, `--aln-file-arg`, `--aln-manifest`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--out`, `--out-elf` and `--raw` arguments for every compiler entry point the `Makefile`, `build/alien`, `alien-link`, and `alien-run` invoke.
- **Linking**: `build/alien` uses `$CC` (when it names a vetted executable) or `cc`, and `SDKROOT` reaches `clang` through the environment. `--minos` sets both `LC_BUILD_VERSION.minos` and `-mmacosx-version-min` (default `14.0`). A build with no output flag links a temporary executable, which is run under `--run` or `--acr` and then deleted.
- **Make variables**: `MACOS_MINOS` (default `14.0`), `DARWIN_CC` (default `$(CC)`), `DARWIN_LDFLAGS` (default `-lpthread -lm`), `DARWIN_COMPILER_OPT` (default `-O2`), and `DARWIN_TOOL_OPT` (default `-O1`). The compiler, native tools and Makefile-managed derived artifacts support `NO_CACHE=0` (the default) with BSD `stat`, `shasum -a 256` and a path check that does not need `realpath -m`. A compiler `[CACHE HIT]` reuses an artifact from an earlier fixed-point check; it does not rerun that check. Cold `make bootstrap` is uncached. `make all` still skips the rendered source views by default (`NO_RENDER=1`).
- **BSD userland**: without `/proc`, `build/alien` and `build/alien-run` locate their sibling tools from an absolute `argv[0]` or a relative one containing `/` (`build/alien`). The symlink guards for output and cache paths accept only the two root-owned Apple OS links `/tmp -> private/tmp` and `/var -> private/var` and keep refusing every other symlink. The `alien`, `alien-run` and `alien-fmt` shell helpers pick GNU `stat -c` / `mv -T` / `chmod --reference` on Linux and BSD `stat -f` / `mv -h` / `shasum -a 256` on macOS. On Linux, `tests/multi_target/macos_host_test.aln` checks these paths in a `bwrap` sandbox with a macOS layout and the BSD tool stubs in `tests/multi_target/bsd_userland/`. `alien-link` can incrementally cross-link Linux ELF natively on macOS without GNU `realpath` or `stat`. Use an explicit Linux target with `build/alien --xao-cache` or `--auto-xao`; neither flag produces Mach-O. Darwin linker cache ancestors use BSD metadata checks and Directory Services for group-writable paths. Use a non-group-writable parent (for example a mode-0700 directory) for CLI import bundles; their private-group check still requires Linux `getent`.
- **Render and test scope**: `make render-src` uses a physical, private stamp directory on Darwin. `sh/rand-hex` uses the OS CSPRNG without procfs or an external command. The BSD environment fallback preserves `OUT_DIR`, `STAMP_DIR`, and other renderer settings even without `env -0`. `sync-doc-links.aln` does not need GNU `sed` or `stat`.
- **Native verification**: `make test-darwin-full` runs a cold bootstrap and compares Stage-2 and Stage-3 Mach-O objects byte for byte, then runs Phase 0, `make render-src`, and `build/alien-test`. The native runner performs the full source audit in Phase 0 and portable subsets of Phases 1, 6–9, 17–19, and 21 (AIR verification, runtime and optimizer parity, kqueue actors, types, collections, stdlib, and macros). It reports Linux ELF, Linux kernel, and other unported fixtures as skips, not passes. `make test-mt` remains the Apple SDK and multi-target smoke gate.
- **Apple disassembly tools**: `phase2b_apple_test.aln` prefers Homebrew or distro `llvm-nm` / `llvm-objdump` / `llvm-readobj`. If they are missing on macOS, it uses the Xcode LLVM `nm` / `objdump` from `xcrun --find`, and counts `__data` relocations with `objdump -r` when `llvm-readobj` is absent.

## 5. Runnable Quickstart: Linux x86-64 C + Alien `.a` / `.so`

Save the Alien library as `calc.aln`:

```lisp
(def add-scaled ((a i64) (b f64)) -> f64
  (+ (* (int->f64 a) 10.0) b))

(def greet-len ((s str)) -> i64
  (len s))

(export-c "calc_add_scaled" add-scaled ((a i64) (b f64)) -> f64)
(export-c "calc_greet_len" greet-len ((s c-str)) -> i64)
```

Save the C host as `host.c`:

```c
#include <stdio.h>
#include <stdlib.h>
#include "calc.h"

int main(void) {
    if (calc_alien_abi_version() != 1 || calc_alien_lib_init() != 0) {
        fprintf(stderr, "init failed: %s\n", calc_alien_last_error());
        return 1;
    }

    double r = calc_add_scaled(4, 2.5);
    int64_t n = calc_greet_len("hello alien");
    printf("add_scaled=%.1f greet_len=%lld\n", r, (long long)n);

    /* Fault containment: NULL c-str traps cleanly instead of crashing */
    (void)calc_greet_len(NULL);
    const char *err = calc_alien_last_error();
    if (err != NULL) {
        printf("contained error: %s\n", err);
    }

    calc_alien_lib_thread_detach();
    if (calc_alien_lib_shutdown() != 0) {
        fprintf(stderr, "shutdown failed\n");
        return 1;
    }
    return 0;
}
```

### Option A: Static Library (`.a`)

```bash
# 1. Emit relocatable .o and C99 header with zero external tools
build/alien --file calc.aln --lib --lib-prefix calc_ \
  --out-obj calc.o --emit-header calc.h

# 2. Archive .a and link with the C host (-pthread required on Linux)
ar rcs libcalc.a calc.o
cc -O2 host.c libcalc.a -pthread -o host_static
./host_static
# => add_scaled=42.5 greet_len=11
# => contained error: FFI: null pointer
```

*(Or combine steps 1 and 2 with `build/alien --file calc.aln --lib-prefix calc_ --emit-header calc.h --link-staticlib libcalc.a`.)*

### Option B: Shared Library (`.so`)

```bash
build/alien --file calc.aln --lib-prefix calc_ \
  --emit-header calc.h --link-shared libcalc.so

cc -O2 host.c -L. -lcalc -Wl,-rpath,'$ORIGIN' -pthread -o host_shared
./host_shared
```

## 6. Exact Markdown and Multi-Target Checks

The [Exact Markdown PoC](../tests/multi_target/exact_markdown_poc/exact_md.aln) builds the same Alien module as a native static library and a WebAssembly module. Its [PoC runner](../tests/multi_target/exact_markdown_poc/run_poc.aln) and [WebAssembly parity harness](../tests/multi_target/exact_markdown_poc/wasm_parity.mjs) compare style JSON against the Rust Exact Markdown reference, including UTF-16 selection offsets and malformed input.

Run `make test-mt` for the opt-in smoke checks: the swarm selftest, the seeded multi-target differential oracle, and the C-linked nursery and inbound `bool` regressions. Optional host tools are reported as `[SKIP]` when absent. Set `AARCH64_CC` to a static AArch64 cross-C driver to run the live AArch64 regression under QEMU if `aarch64-linux-gnu-gcc` is not installed.

[`mt-swarm.aln`](../tools/scripts/mt-swarm.aln) orchestrates repeatable fuzz and performance runs. Use `selftest` to check its own lifecycle and isolation, `run-once` for a single cycle, or `start`, `status`, `report`, and `stop` to manage recurring runs.

[`tests/multi_target/mobile_ml_e2e_test.aln`](../tests/multi_target/mobile_ml_e2e_test.aln) verifies on-device mobile ML inference kernels (`ext/ml/rt_neon_ops.h` FP32, Q8_0 SDOT, Q4_G32 SDOT, and 2-layer Llama decode) alongside the Alien C-ABI token sampler (`mobile_ml_sampler.aln`) across host native execution, 16 KiB-aligned Android `.aar` / NDK builds (with `sdot` audit and `qemu-aarch64` execution when `ANDROID_NDK_HOME` is set), and Apple XCFramework + SwiftPM packaging.

[`tests/multi_target/mobile_ml_sampler_regress_test.aln`](../tests/multi_target/mobile_ml_sampler_regress_test.aln) links the sampler's `--lib` object into a C harness: `ml_sample_argmax` must return the true argmax at any temperature (logits are compared unscaled, so `1/temp` can neither overflow nor underflow them into ties), skip NaN logits and return -1 when all of them are NaN, and the exported `mobile_ml_run_parity()` must pass on every call and from any thread. Only the standalone `main()` calls `alien_lib_shutdown()`, once at exit, because a shut down library cannot be initialized again. When a compiler links `-fsanitize=address,undefined` (`$ALIEN_CLANG_BIN`, then `clang`, then `cc`) it runs again under ASan, UBSan and LSan.

### WebAssembly calls and function names

Wasm direct calls use typed scalar operands and native stack results for fixed multi-value functions with explicit returns, including eligible IPA return-SROA clones. Closure thunks and tail forwarding still support the existing multiple-value convention; `export-c` signatures do not change. The emitter drops unreferenced functions and their unused signatures. It emits a `name` custom section for function names in engine stack traces by default (omit with `--wasm-strip`); Wasm does not accept `-g` or emit DWARF.

### WebAssembly Freestanding & Embedded Output Flags

All nine flags are opt-in and off by default (default `.wasm` output is byte-identical):

- `--wasm-no-eh`: Emits no tag section (id 13) and no `try`/`catch`/`catch_all`/`rethrow`/`throw` instructions. Alien errors and exits trap with `unreachable` (leaving the message in `alien_last_error`, and the next host entry recovers); if a host `extern-c` import throws a host exception across the boundary, call `alien_wasm_reset()` from top level before reusing the instance.
- `--wasm-no-simd`: Emits zero `v128` types and zero `0xFD` SIMD opcodes (runtime 128-bit moves scalarize to `i64` pairs, loops stay scalar, and any remaining vector op or `v128` local/param/result fails the build).
- `--wasm-no-tail-call`: Emits `call` + `return` / `call_indirect` + `return` instead of `return_call` (`0x12`) / `return_call_indirect` (`0x13`). Self tail loops remain constant-stack loops; cross-function tail-call chains use the host stack.
- `--wasm-compact`: Shrinks the runtime footprint to a 192 KiB shadow stack, 4 KiB output buffer, 64 KiB FFI arena, and 64 KiB default nursery (explicit `--gc-size` still overrides).
- `--wasm-strip`: Omits the custom `name` section.
- `--wasm-min-pages <N>`: Sets the initial linear memory floor to `max(image pages, N)` in 64 KiB pages (`1..65536`, default `min(128, max-pages)`).
- `--wasm-max-pages <N>`: Sets the certified linear memory maximum in 64 KiB pages (`1..65536`, default `4096` = 256 MiB; e.g. `32768` = 2 GiB, `65536` = 4 GiB). Must hold the static image plus the runtime startup heap (the `--gc-size` nursery and the 132 KiB symbol table, rounded up to whole pages; a smaller value is rejected with the exact minimum, because such a module could never initialize) and satisfy `min-pages <= max-pages`. When `--wasm-max-pages > 32768`, exported Wasm `i32` linear-memory pointers (`alien_wasm_alloc`, `alien_last_error`, `export-c` `c-ptr` returns) at or above 2 GiB arrive in JavaScript as negative signed 32-bit integers: normalize every returned pointer with `const uptr = ptr >>> 0;` before indexing `memory.buffer` or testing for null (`uptr === 0`, never `ptr <= 0`).
- `--wasm-import-memory`: `wasm32-web` (`wasm32-unknown-unknown`) only; imports non-shared `env.memory` with certified `(init-pages, max-pages)` limits in section 2 and omits section 5 (no defined memory). Rejected on `wasm32-wasi` and native targets, and alongside an `extern-c` symbol named `memory` (its function import would share the reserved `env.memory` name, so the module could never link). Host precondition: the imported `WebAssembly.Memory` must be freshly allocated (zero-initialized) and owned exclusively by one module instance (never pre-filled with arbitrary bytes or shared across concurrent instances).
- `--wasm-embedded`: Enables the six embedded flags above with `--wasm-min-pages 1`, targeting baseline Wasm runtimes that do not implement the exception-handling, SIMD128, or tail-call proposals.

[`tests/multi_target/wasm32_embedded_test.aln`](../tests/multi_target/wasm32_embedded_test.aln) decodes emitted modules instruction by instruction and verifies every variant in Node and Bun.

### WebAssembly SIMD128 Auto-Vectorization

`-O2` auto-vectorizes on both wasm32 targets exactly as on x86-64 and AArch64: every AIR `v.*` op lowers to WebAssembly SIMD128 (`v128`, the `0xFD` opcode prefix), so the vectorized loops run unchanged on any engine with SIMD128 (Node/V8, Bun/JavaScriptCore, browsers). Results are bit-identical to `-O1` and to the native targets, including NaN payloads and signed zeros (float `v.min` / `v.max` use `pmin` / `pmax` with swapped operands, never the NaN-propagating `min` / `max`; see [AIR: Backend Kits](AIR.md#11-backend-kits)). SIMD loads and stores fold positive immediate offsets up to 4096 bytes into their memory operands without replacing recoverable Alien bounds errors with engine traps. Arithmetic horizontal reductions keep lane order and retain wide intermediates for `f32`.

- [`tests/compiler/p11_autovec_v4_wasm_simd_test.aln`](../tests/compiler/p11_autovec_v4_wasm_simd_test.aln) checks `-O1 == -O2` on `wasm32-wasi` and `wasm32-unknown-unknown` under Node and Bun (each reported as `[SKIP]` when absent), decodes the emitted code section to confirm the SIMD128 opcodes, runs an all-op SIMD128 fixture lane by lane, and prints `-O1` vs `-O2` wall times on x86-64, AArch64 (`qemu-aarch64`) and Node.

### Direct Native ARM64 AOT Mobile & `wasm32-web` Interactive Demos

- **Direct Native ARM64 AOT Mobile Mach-O / ELF64**: [`lib/touch/aot_arm64.aln`](../lib/touch/aot_arm64.aln) and the runnable driver [`examples/touch/emit_arm64.aln`](../examples/touch/emit_arm64.aln) emit standalone AArch64 Mach-O (iOS/macOS) and ELF64 (Android) relocatable objects directly from AlienTouch apps without going through a C compiler.
- **`wasm32-web` Interactive Demos**:
  - **AlienOS Microkernel Demo** ([`examples/alien_os/`](../examples/alien_os/README.md)): compiles the pure capability microkernel via `--target wasm32-web -O2 --out-obj` (`examples/alien_os/build_os_wasm.aln`) into a zero-server browser and Node.js interactive demo (including a self-contained single-file HTML bundle and automated E2E harness `examples/alien_os/test_os_wasm.aln`).
  - **AlienPic Cross-Platform UI & Web Playground** ([`examples/touch/alienpic.aln`](../examples/touch/alienpic.aln), [Alien-UI Design](ALIEN-UI-DESIGN.md)): runs the single-source AlienPic app natively on iOS UIKit, Android Views, and in the browser via `wasm32-web` (`AMBP v1` DOM host).
