# Alien Multi-Target & C-ABI Embedding Guide

For supported compiler hosts and prebuilt tools, see [Install Alien](install.md).

[Docs Index](README.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [AIR Spec](air.md) · [Compiler Internals](internals.md) · [Multi-Target Design](designs/compiler/multi-target-design.md)

Alien emits standalone, static Linux ELF64 executables by default (on a [native macOS Apple Silicon host](#native-macos-apple-silicon-host-build), the default is an arm64 Mach-O executable linked by `clang`).

It also emits relocatable ELF64, Mach-O, and COFF objects, or final WebAssembly modules, without an external assembler. Use the target's linker or archiver to embed a native object in C, C++, Rust, or Swift; WebAssembly modules load directly in a compatible host. Automatic sound runtime dead-stripping and closed-world capability shaking trim unused runtime helpers across every native target:

- **Static Linux ELF64 (`x86-64` / `aarch64`):** bare zero-libc `xa-cli-main` executables down to `13.8 KB` / `9.2 KB`; generic CLI `hello` executables down to `19.8 KB` / `17.1 KB`.
- **Relocatable native objects (`hello`):** `12.2 KB` Apple Mach-O `.o` (`--lib` `21.5 KB`), `13.5 KB` Linux x86-64 `.o`, and `16.1 KB` Win64 COFF `.obj` (`--lib` `27.7 KB`).

## 1. Supported Targets & Default Static Invariant

Alien supports **16 canonical targets**: 12 hosted native/WebAssembly/AlienOS targets for full GC-managed Alien programs (which also support native zero-GC `--alien-s --out-obj` emission on Linux, Android, and Apple Silicon) and 4 freestanding targets (`x86-64-none`, `aarch64-none`, `aarch64-apple-none`, and `wasm32-none`) for no-GC [Typed Alien-S](alien-s.md) kernel, HAL, mobile, Wasm32 C/Rust object, and runtime leaves.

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
  - **Default Mode & Target Restrictions:** `.obj` for host linking with the Win64 ABI (supports `-g` DWARF 4 debug sections and compact 8B/cell lazy static-quote DAG unpacking into zero-on-disk `.bss`). Stock executables support native actor threads. Use `--acr` for actor links and `acr_net` sockets. `--out-elf` is unavailable. See the [Windows guide](windows.md).
  - **Concurrency:** Stock executables run actors on native Windows threads. Stock DLLs reject actor spawn. `pmap`, `pmap-vec`, `pfold`, `par-let` and `future` give the usual values and errors, but the caller runs every branch itself, and a `future` runs when it is first forced. Nested forces therefore use the caller's stack: a chain of 1,000 futures that each force the next is fine, one of 100,000 raises `Stack overflow`.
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
  - **Node 22:** Run your own `node:wasi` loader with `node --no-turbo-fast-api-calls`, or call
    `v8.setFlagsFromString('--no-turbo-fast-api-calls')` before creating the `WASI` object. Otherwise Node's fast
    `fd_write` can collect the V8 heap inside the call and crash Node itself (exit 139) once a program has printed and
    grown its memory by tens of megabytes. The Wasm suite runner sets the flag.
- **`x86-64-alienos` *(hosted AlienOS guest)*:**
  - **Accepted Aliases:** `x86_64-alienos`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Hosted GC-managed `--lib --out-obj` (or `--check-only`) targeting the 13-function C-ABI AlienOS PAL ([design spec](designs/os/alien-os-target.md)); zero `syscall`/`%gs:`/`pthread_*`/`getenv`/`getauxval`; rejects `--out-elf`, `--acr`, `--safe-jit`, `!fs`, `!net`, `!exec`, `!jit`
- **`aarch64-alienos` *(hosted AlienOS guest)*:**
  - **Accepted Aliases:** `arm64-alienos`
  - **Object Format:** `ELF64`
  - **Symbol Prefix:** *(none)*
  - **Default Mode & Target Restrictions:** Hosted GC-managed `--lib --out-obj` (or `--check-only`) targeting the 13-function C-ABI AlienOS PAL ([design spec](designs/os/alien-os-target.md)); zero `svc`/`tpidr_el0`/`pthread_*`/`getenv`/`getauxval`; rejects `--out-elf`, `--acr`, `--safe-jit`, `!fs`, `!net`, `!exec`, `!jit`
  - **Static Linux roles:** [`lib/os/linux_mods/`](../lib/os/linux_mods/README.md) pairs this object with a real-syscall Typed Alien-S PAL, a Pure Alien `_start` generator, and the shared Pure Alien static linker, so a GC-managed role needs no libc or system linker.
- **`x86-64-none` *(freestanding bare-metal)*:**
  - **Accepted Aliases:** `x86_64-none`, `x86_64-unknown-none`, `x86-64-unknown-none`, `x86_64-none-elf`
  - **Object Format:** `ELF64` (`ET_REL` / `ET_EXEC`) or flat binary (`--out-bin`)
  - **Symbol Prefix:** *(none; optional `--sym-prefix`)*
  - **Default Mode & Target Restrictions:** Typed Alien-S only; zero hosted runtime, zero libc, zero GC, zero TLS (`gs:`); emits `--out-obj`, `--out-elf`, `--out-bin`, `--emit-header`, `--emit-symmap`, `--emit-mir`; supports `--verify-ir` (`--strict-unpriv`), opt-in `--allow-priv-isa`, opt-in `--allow-fp-simd`
- **`aarch64-none` *(freestanding bare-metal)*:**
  - **Accepted Aliases:** `arm64-none`, `aarch64-unknown-none`, `aarch64-none-elf`
  - **Object Format:** `ELF64` (`ET_REL` / `ET_EXEC`) or flat binary (`--out-bin`)
  - **Symbol Prefix:** *(none; optional `--sym-prefix`)*
  - **Default Mode & Target Restrictions:** Typed Alien-S only; zero hosted runtime, zero libc, zero GC, zero TLS (`x28`); emits `--out-obj`, `--out-elf`, `--out-bin`, `--emit-header`, `--emit-symmap`, `--emit-mir`; supports `--verify-ir` (`--strict-unpriv`), opt-in `--allow-priv-isa`, opt-in `--allow-fp-simd`
- **`aarch64-apple-none` *(freestanding Apple ARM64 Mach-O64)*:**
  - **Accepted Aliases:** `arm64-apple-none`, `aarch64-apple-none-macho`
  - **Object Format:** `Mach-O 64` (`MH_OBJECT` with `LC_SEGMENT_64`, `LC_BUILD_VERSION`, `LC_SYMTAB`) or flat binary (`--out-bin`)
  - **Symbol Prefix:** `_` *(automatic Mach-O C prefix, plus optional `--sym-prefix`)*
  - **Default Mode & Target Restrictions:** Typed Alien-S only; zero hosted runtime, zero libc, zero GC, zero `x18` (Apple platform register reserved), zero `x28` TC; emits `--out-obj`, `--out-bin`, `--emit-header`, `--emit-symmap`, `--emit-mir`, `--minos`, `--sdk-version`; supports `--verify-ir` (`--strict-unpriv`), opt-in `--allow-priv-isa`, opt-in `--allow-fp-simd`
- **`wasm32-none` *(freestanding LLVM WebAssembly relocatable `.o`)*:**
  - **Accepted Aliases:** `wasm32-unknown-none`
  - **Object Format:** `WebAssembly` relocatable `.o` (`linking` v2 `WASM_SYMBOL_TABLE` + `WASM_SEGMENT_INFO` + `reloc.CODE` + `target_features`)
  - **Symbol Prefix:** *(none; optional `--sym-prefix`)*
  - **Default Mode & Target Restrictions:** Typed Alien-S only (`--target wasm32-none` or `--alien-s --target
    wasm32-none [--lib --freestanding] --out-obj <path.o>`); zero Wasm host/WASI imports, zero GC, zero
    `memory.grow` (unless `--allow-wasm-grow` admits `(wasm-memory-grow pages)`), zero TC overhead; module-level
    static storage (`--allow-static-mut`, at most 16777216 bytes of `static-buf` per module) emits per-symbol
    `.bss.<sym>` / `.data.<sym>` data segments addressed by `R_WASM_MEMORY_ADDR_SLEB`, and `(wasm-heap-base)` /
    `(wasm-memory-size)` read the linker `__heap_base` and `memory.size`; exact Clang Wasm32 C-ABI parity for
    scalar and memory signatures (pointers = `i32`, slices = `(i32, i64)`, `i64`/`u64` = `i64`, opt-in scalar
    `f32` = `0x7D` and `f64` = `0x7C` with up to 8 FP parameters; `v128` = `0x7B` values are SIMD128
    locals/computations only and cross the C/Wasm boundary via memory rather than ABI parameters or returns;
    `env.__stack_pointer` imported only for `local-buf` frames, leaf `local-buf` frames do not mutate
    `__stack_pointer` and non-leaf `local-buf` frames restore it before direct explicit traps, per-constant
    `.rodata.<sym>` segments); hosts catching traps from any callee (even one call level deep) inside a non-leaf
    `local-buf` frame or from engine-level memory faults must follow standard Wasm C ABI `__stack_pointer` reset
    semantics (and use `slice-null?` for NULL-base slices since linear address `0` is mapped); compiler-checked
    bounds, NULL-ptr, arithmetic, and 32-bit address-wraparound traps (literal and dynamic offsets) route
    through `--trap-mode`, `(/ INT64_MIN -1)` wraps to `INT64_MIN` and `(mod INT64_MIN -1)` returns `0`,
    `f64->i64` / `f32->i64` return `INT64_MIN` on NaN/Inf/overflow without engine traps, sign and payload bits
    of NaN arithmetic results are engine- and host-defined per the WebAssembly spec (so TurboFan NaN bit
    patterns may differ from Liftoff or x86-64 while non-NaN IEEE-754 results, Liftoff on x86-64 hosts,
    conversions, compares, min/max, neg/abs, and loads/stores match bit-for-bit), and functions exceeding 50,000
    Wasm locals fail closed at compile time; linkable directly with `wasm-ld --gc-sections` alongside Clang/Rust
    `.o` files (including `-msimd128` objects via `+simd128` in `target_features` when `v128` is used); supports
    `--hidden`, `--emit-header`, `--emit-symmap`, `--trap-mode`, `--quoted-def`, `--allow-fp-simd` (`popcnt`,
    unboxed `f32`/`f64` scalars, and portable `v128` SIMD128 locals; fails closed without `--allow-fp-simd`),
    `-O1`/`-O2`/`-Os`, and `--verify-ir` (independent
    [`--verify-wasm-fs`](cli-and-tooling.md#freestanding-wasm32-verification) audit of the staged `.o`: imports,
    tables, frames, call graph, and relocations under CLI policy); fails closed on `--out-elf`, `--out-bin`,
    `--section`, `--leaf-align`, `--header-size-t`, `--allow-priv-isa`, `--allow-crc32`, `--emit-mir`, MMIO,
    atomics, hardware I/O fences, and `(attrs isr)`

**Freestanding & native Typed Alien-S targets (`x86-64-none`, `aarch64-none`, `aarch64-apple-none`, `wasm32-none`, and `--alien-s --out-obj`):**
- Compile [Typed Alien-S](alien-s.md) leaf modules (`(slice u8 [mut])` and `(ptr u8|u16|u32|u64|i64 [mut])`) directly (`--file` or `--quoted-def <d1,d2,...>`) with zero hosted runtime, zero libc, zero GC, zero TLS (`gs:` / `x28`), zero Apple `x18`, and zero external assembler or linker.
- Combine `--alien-s --out-obj` with hosted Apple (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim` with `--minos`/`--sdk-version`), Android (`aarch64-linux-android` with `--android-api`), or Linux (`aarch64-linux`, `x86-64-linux`) targets to emit linkable zero-UND Mach-O64 or ELF64 `.o` objects plus C99/C++20 headers (`--emit-header`).
- Combine supported outputs in one invocation: relocatable ELF64 or Mach-O64 `.o` (`--out-obj`; optional
  `--section` on ELF64 only; immutable `const-table`/`const-bytes`/`(bytes ...)`/`--embed-blob` payloads placed
  in `.rodata` or `__TEXT,__const` with PC-relative / `ADRP+ADD` relocations and zero writable `.data` by
  default; opt-in `--allow-static-mut` module statics add `.bss`/`.data` (Mach-O64 `__DATA,__bss` S_ZEROFILL /
  `__DATA,__data`, alignment up to 4096) and hosted ELF64 Linux/Android `--allow-tls` adds Local-Exec
  `.tbss`/`.tdata`, see
  [Typed Alien-S static storage](alien-s.md#module-level-static-storage-tls-and-wasm32-linear-memory)),
  standalone strict-W^X 1/2-`PT_LOAD` ELF64 leaf/kernel container (`--out-elf` with `--base-addr`,
  `--phys-addr`, `--rodata-addr`, `--rodata-phys-addr`, `--embed-blob`, `--entry` on ELF64 `*-none` targets
  only; default `.rodata` PA tracks `phys-addr + (rodata-addr - base-addr)`), position-independent flat
  machine code (`--out-bin` on `*-none` targets only), freestanding C99/C11/C++20 header (`--emit-header`,
  `#include <stdint.h>` and `#include <stddef.h>`, emitting `const uint8_t *<name>_base, int64_t <name>_len`
  for `(slice u8)` and `uint8_t *<name>_base, int64_t <name>_len` for `(slice u8 mut)`, plus opt-in
  `--header-size-t` to emit `size_t <name>_len` with `+0 B` object-file parity for
  `-Wconversion`/`-Wsign-conversion` C11/C++20 callers passing lengths in `0..INT64_MAX`, where values
  `> INT64_MAX` are reinterpreted as negative `int64_t` so checked accesses trap fail-closed with zero OOB
  reads/writes while `(len s)` is negative and `(< i (len s))` loops run 0 times;
  `(attrs hw-isr)`/`(attrs hw-isr-err)` stubs emit non-callable `extern const uint8_t <name>[];`),
  deterministic JSON/S-exp symbol/relocation/SHA-256 manifest (`--emit-symmap`), and post-RA MIR dump
  (`--emit-mir`, carrying an authenticated `(fs-elf-manifest-v1 ...)` trailer when `--out-elf` is emitted for
  `--verify-elf-mir`), supporting `-O1`, `-O2`, and `-Os`.
  Mach-O targets (`aarch64-apple-none` and hosted `--alien-s --target aarch64-apple-{darwin,ios,ios-sim}`)
  emit Mach-O64 `.o` via `--out-obj` (rejecting `--out-elf`, and rejecting `--out-bin` on hosted `--alien-s`
  targets).
- Raw syscalls are off by default. With `--allow-syscall`, `(linux-syscall ...)` is available only on
  explicit `x86-64-linux`, `aarch64-linux`, `x86-64-linux-android`, and `aarch64-linux-android` targets.
  Use `(x64-syscall0 ...)` for `x86-64-none` and `(a64-svc0 ...)` for `aarch64-none`. Apple, WebAssembly,
  and Win64 reject the flag, and ISR leaves cannot issue these calls. See [Typed Alien-S](alien-s.md) for
  register assignments and clobbers.
- Enforce fail-closed safety by default: GPR-only integer baseline (`--allow-fp-simd` opts into non-ISR
  unboxed `f32`/`f64` scalars with up to 8 FP parameters uniformly across x86-64, AArch64, and
  `wasm32-none`, portable baseline SSE2/NEON/Wasm SIMD128 `v128` SIMD locals/computations only, and hardware
  `popcnt`; `--allow-crc32` opts into SSE4.2 / ARMv8.1 HW CRC32C on generic `x86-64-none` and
  `aarch64-none`, while Apple ARM64 targets enable ARMv8.1 CRC32 architecturally), unprivileged AIR/MIR
  (`--allow-priv-isa` opts into target-matching `l.isa` intrinsics, verified `(attrs hw-isr)`/`(attrs hw-isr-err)`
  interrupt entries with read-only hardware `IRETQ` frames, bounded `hw-isr-set-gpr!`, optional `--smap` `clac`,
  call-free `(attrs fpu-state-transfer)` FXSAVE/XSAVE leaves, Ring-3 `x64-iretq-enter!`/`x64-sysretq-enter!` with
  canonical low-half + `RFLAGS` + GPR scrubbing, and AArch64 EL1 sysregs/SMP TLBIs on `aarch64-none`),
  configurable `--leaf-align` and `--trap-mode inline|extern|sym:NAME`, and full Tier-B MIR + `--verify-elf-mir`
  verification via `--verify-ir`
  (`build/alien-ir-verify --target *-none --strict-unpriv [--allow-priv-isa] [--smap] [--allow-fp-simd] [--allow-crc32] [--allow-syscall] [--allow-static-mut] [--allow-tls] [--verify-elf-mir <elf> --air-file <mir>]`;
  `wasm32-none` audits the staged object with `--verify-wasm-fs`; see
  [CLI & Tooling](cli-and-tooling.md#freestanding-typed-alien-s----lean---alien-s-flags)).

**What stays untouched by default:**
- `alien --file app.aln --out-elf app` on `x86-64-linux` and `aarch64-linux` remains 100% static, zero-libc, and zero-`as`/`ld`/`cc` with unchanged runtime speed ([`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln`](../src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln) serves this fast path).
- Static `--out-elf` rejects `(extern-c ...)`, `!ffi`, and `--lib` fail-closed, directing you to `--out-obj <path.o>`.
- Emitted Linux `.o` files use pure PIC codegen (zero `TEXTREL`) and include a non-executable `.note.GNU-stack` section.

---

## Headline Embedded & Multi-Target Benchmarks

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-native-light.svg"><img src="assets/bench/embedded/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang and Rust" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-wasm-light.svg"><img src="assets/bench/embedded/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

- **Zero-libc native & 1-page MCU Wasm32:** Emits freestanding `ELF64`, Apple `Mach-O 64`, Windows `COFF64`, and zero-import `.wasm` binaries directly with no external assembler, matching or beating Clang `-O3` and Rust `#![no_std]` across native and embedded Wasm32 benchmarks (full methodology in [§6 below](#6-exact-markdown-and-multi-target-checks)).

---

## 2. Object Emission, Library Mode & Host Link Flags

### Relocatable Objects & Library Flags

- `--out-obj <path>`: Emit a relocatable `.o` on Linux, Android, or Apple Silicon, a COFF `.obj` on Windows, or a final `.wasm` module on either wasm32 target.
- `--gc-size <bytes>`: Set the initial main-thread nursery at compile time for C-linked executables (`--out-obj` without `--lib`, or `--link-exe`) and Linux ELF64 executables (`--out-elf`, direct or XAO; standalone ELFs also accept runtime `--gc-size`).
  - Values (`1..4294967296`; runtime `0..4294967296`) clamp to 64 KiB to 1 GiB (4 KiB aligned; 64 KiB on AArch64) and scale old-gen VA reservations (`clamp(semi * 16, 4 MiB, 1 GiB)`, override via `ALIEN_OLD_VA_CAP=<bytes|0>`).
  - Does not resize library-thread heaps; on `wasm32`, overrides the default nursery (including under `--wasm-compact`).
- `-O0`, `-O1` *(default)*, `-O2`, `-Os`: Optimization level for native ELF64, `--out-obj`, `--lib`, and WebAssembly targets (`-O0` skips AIR-H/AIR-L optimization passes and `--lib` leaf C-ABI clone search for fastest dev builds; `-O2` enables full loop/IPA passes; `-Os` minimizes code size while preserving `--lib` leaf C-ABI fast paths).
- `--lib`: Library mode (valid with `--out-obj`; implied on `aarch64-apple-ios*`, `--link-shared`, and
  `--link-staticlib`). Omits `_start`/`_main`, keeps all internal symbols local, tree-shakes unused CLI/REPL
  code, forbids mutable `defvar` globals, and exports only user `(export-c ...)` symbols plus the 6 core
  lifecycle functions (plus 13 R2 `ext-bytes` host-mapping exports on hosted POSIX native targets,
  tree-shaken at `-Os` when `ext-bytes` is unused; `--emit-header` always declares all 13 on hosted POSIX
  native targets, and `<pfx>alien_otel_after_fork` when built with `--otel`).
- `--lib-prefix <ident>`: Optional ASCII C identifier matching `^[A-Za-z_][A-Za-z0-9_]*$` (default `""`).
  Applies **only** to the emitted lifecycle exports (the 6 core `<pfx>alien_*` functions on all targets, the
  13 hosted POSIX native R2 `<pfx>alien_ext_bytes_*` functions, and `<pfx>alien_otel_after_fork` when built
  with `--otel`), letting multiple Alien static libraries link into one host binary without symbol
  collisions. User `(export-c "c_name" ...)` and `(extern-c ...)` names are never prefixed.
- `--lib-tc=gs|r15`: Optional Thread Context base-register mode for `x86-64-linux --lib` objects (default: `gs`).
  - `gs` keeps `%gs:` as the TC base (freeing `r15` as an extra GPR for register-heavy loops; uses `wrgsbase` or `arch_prctl(ARCH_SET_GS)` on entry/exit, skipping both when `old_gs == tc`).
  - `r15` emits a closed-bundle object pinning `r15` as the TC base with zero `%gs:` operands, zero `rdgsbase`/`wrgsbase`, and zero `arch_prctl(ARCH_GET_GS/ARCH_SET_GS)` syscalls (matching Android x86-64 TLS hygiene and lowering non-leaf call overhead, at the cost of one fewer GPR on long loops).
  - `--lib-tc=r15` rejects `!jit` at compile time, and `--acr --lib` rejects any explicit `--lib-tc` value (`gs` or `r15`). Separate `--lib-tc=gs` and `--lib-tc=r15` libraries coexist cleanly in the same host process when built with distinct `--lib-prefix` values.
- `--lib-shared-rt` / `--emit-lib-rt` / `--rt-from <m1.o,m2.o,...>`: Shared-runtime multi-module `--lib` linking on Linux/Android ELF64 and Apple Mach-O64.
  - Compile each module with `--lib --lib-prefix=<pfx> --lib-shared-rt --out-obj <m.o>` (emitting zero `rt_*` bodies and a local `xa_lib_mod_desc` descriptor) and emit one shared runtime object via `--lib --emit-lib-rt [--rt-from m1.o,m2.o,...] --out-obj alien_rt.o` (shaken to the exact transitive closure of undefined `rt_*` symbols with `STV_HIDDEN` / `N_PEXT` linkage and multi-module GC root registration).
- `--hidden`: Two-tier object symbol visibility for ELF64 and Mach-O64 `--out-obj` builds (`--lib`,
  `--lib --freestanding`, `*-none`, and `--alien-s`). Every defined global symbol emits `STV_HIDDEN` (ELF64)
  or `N_SECT | N_EXT | N_PEXT` private external (Mach-O64), keeping undefined imports `STV_DEFAULT` /
  `N_UNDF | N_EXT` and local/helper symbols `STB_LOCAL` / non-external `N_SECT` so linking into a shared
  library (`.so` / app binary) exports zero Alien symbols into `.dynsym` or the Mach-O export trie;
  `--emit-header` wraps declared prototypes in collision-free GCC/Clang
  `#pragma GCC visibility push(hidden)` / `pop` pragmas automatically. Rejected without `--out-obj`, on
  Windows COFF or Wasm32, and with `--emit-lib-rt`.
  - Non-allocating pure-leaf `--lib` modules automatically shake all dead GC/TC/PAL runtime code without extra flags (at `-O2`, they still export the 13 `<pfx>alien_ext_bytes_*` symbols for link-time header parity with no-op `registry_init`/`bind_registry`/`disable_host_reg`/`set_va_cap`/`force_revoke_*` and fail-closed `-1` on allocation/token ops, because the shaken unit owns no ext-bytes runtime; any module using `ext-bytes`/`c-bytes` retains the full runtime).
  - `--emit-lib-rt --out-obj` requires a trusted, stable output directory: pre- and post-scan alias and symlink checks reject accidental input/output aliasing, but Stage-0 lacks directory-FD `openat`/`O_DIRECTORY`/`renameat` syscalls and does not guard against concurrent external path mutations during publication.
  - When unloading a shared library (`dlclose` / `FreeLibrary`), hosts must join/quiesce all worker threads/fibers that called into the library before invoking `alien_lib_shutdown()` and unloading.
- `--strict-c-abi`: Reject narrow 61-bit `i64`/`fixnum` Alien target parameters when a C `i64` (`int64_t`)
  parameter is declared on `(export-c ...)` or `(ffi-callback ...)`, requiring full 64-bit `int` (or
  narrowing the C ABI parameter to `i32`/`u32`). Still permits `i64`/`fixnum` return values and C
  `i32`/`u32` parameters. Also sets fail-closed default `:on-error` sentinels when `:on-error` is omitted on
  `(export-c ...)`: `-1` for `i32`/`i64`, `UINT32_MAX` (`4294967295`) for `u32`, `UINT64_MAX`
  (`18446744073709551615`) for `u64`, and `0` (`NULL`/zero/`false`) for `c-ptr`/fp/`bool`/void (an explicit
  `:on-error <const-int>` on integer/pointer returns, including `:on-error 0`, or
  `:on-error t|true|nil|false` on `bool` returns always overrides).
- `--emit-header <path>`: Emit a deterministic C99/C11/C++20-guarded header with lifecycle declarations,
  callback typedefs, and user exports (guarding `<stdbool.h>` to C only and checking export/parameter
  identifiers against a built-in C99/C11/C23/C++20/GNU denylist covering keywords, `std`, `linux`/`unix`,
  C23 `unreachable`, standard-library functions including `<math.h>`/`<complex.h>` `f`/`l` variants, common
  standard-header macros/types such as `assert`/`EOF`/`FILE`/`INT_MAX`, and `__` -- portable consumers
  should use a module prefix or `--sym-prefix` against platform/third-party headers; `--header-size-t` opts
  Typed Alien-S slice length parameters into `size_t` with `+0 B` object parity).
- `--emit-modulemap <path>`: Emit a Clang/Swift modulemap for the generated header. Requires `--emit-header`.
- `--a64-lse` / `--no-a64-lse`: Force ARMv8.1-A LSE atomics or ARMv8.0 LL/SC atomics on any AArch64 target (overrides `ALIEN_A64_LSE`).
  - LSE auto-enables on macOS, iOS Simulator, and iOS `>= 26` (A12+ floor matching Apple Clang); iOS `< 26` (including default `16.0` and `17.x`/`18.x`) uses LL/SC for A9/A10 iPadOS compatibility.
  - Static ARMv8.0 CRC32 auto-enables on macOS, iOS Simulator, and iOS `>= 17` (A10+ floor); iOS `< 17` uses software CRC32C (`rt_has_sse42=2`) for A9/A9X safety.
- `--a64-dotprod` / `--no-a64-dotprod`: Emit ARMv8.2-A `+dotprod` `sdot` or baseline ARMv8.0-A NEON for signed-byte `v.sdot` on any AArch64 target (OFF by default on every AArch64 target; explicit opt-in via `--a64-dotprod`).
- `--minos <major>[.<minor>[.<patch>]]`: Override `LC_BUILD_VERSION.minos` on Apple targets (`major` `1..999`, `minor`/`patch` `0..255`; defaults: `14.0.0` macOS, `16.0.0` iOS and iOS Simulator).
- `--sdk-version <major>[.<minor>[.<patch>]]`: Optional `LC_BUILD_VERSION.sdk` on Apple targets (`major` `1..999`, `minor`/`patch` `0..255`; default `0` / `n/a`, matching `clang`).
- `--wasm-no-eh`, `--wasm-no-simd`, `--wasm-no-tail-call`, `--wasm-compact`, `--wasm-strip`, `--wasm-min-pages <N>`, `--wasm-max-pages <N>`, `--wasm-stack-size <KiB>`, `--wasm-import-memory`, `--wasm-minimal-abi`, `--wasm-reloc`, `--wasm-embedded`: Opt-in `wasm32` flags (see [WebAssembly Freestanding & Embedded Output Flags](#webassembly-freestanding--embedded-output-flags)).

### Optional Host Link Convenience Flags (`alien` CLI)

The `alien` CLI can emit a temporary `.o` and invoke host `cc` or `ar` directly (failing cleanly if the host tool is absent):

- `--link-exe <path>`: Emit a temp `.o` and link a native executable via host `cc` (automatically passes `-pthread` on Linux).
- `--link-shared <path>`: Emit a temp `.o` in `--lib` mode and link a shared library (`.so` with `-shared -pthread` on Linux; `.dylib` with `-dynamiclib` on macOS).
- `--soname <name>`: ELF `DT_SONAME` for `--link-shared` on Linux and Android. Android links default it to the output file name and always pass `-Wl,-z,noexecstack` and `-Wl,-z,text`, so the `.so` has a non-executable `PT_GNU_STACK` and fails to link rather than carry `DF_TEXTREL`.
- `--link-staticlib <path>`: Emit a temp `.o` in `--lib` mode and archive a static library (`.a`) via `ar rcs`.
- `--link-lib <name>` / `--link-dir <dir>`: Repeatable `-l<name>` and `-L<dir>` flags forwarded to `--link-exe` and `--link-shared`.

For Android, use the NDK target linker or set `ANDROID_NDK_HOME` (or `ANDROID_NDK_ROOT`) for CLI linking. `--android-api` defaults to 26. For COFF objects, use a Win64-compatible toolchain and link the required Windows import libraries. Neither WebAssembly target takes `--link-*` flags.

**Windows x64 linking:** see the [Windows guide](windows.md). It carries the `link.exe` and `lld-link` recipes for stock and actor programs, which differ in stack size, shadow-stack marking and system libraries, plus what each runtime supports. Stock recipes don't cover actors, and a DLL needs explicit `/export:` flags that `--link-shared` doesn't add yet.

A `--lib` object carries a `.drectve` section with `-export:` directives for its prefixed lifecycle entries (plus `alien_otel_after_fork` under `--otel`) and every `export-c` symbol, since neither `link.exe` nor `lld-link` has a default export rule for PE/COFF, and an object without the directives would become a DLL that exports nothing under either of them. GNU ld does auto-export in that situation, which is why this went unnoticed for so long. You therefore need no `/export:` flags and no `.def` file, and nothing else leaks, because the runtime routines are all local symbols. The library has no `DllMain`, so link it with `/noentry` and let the host drive `alien_lib_init()` and `alien_lib_shutdown()` itself, exactly as it would with a shared library on any other target. The dash spelling is deliberate, because GNU ld reads `.drectve` as a `.def` file and rejects `/EXPORT:`, whereas all three linkers accept `-export:`. The names are quoted too, because GNU ld would otherwise read a valid C identifier like `data` as one of its own `.def` keywords and drop that export without a word. CI links DLLs with `link.exe` and `lld-link` at `-O1` and `-O2`, checks the export count, and runs a C host against each generated import library.

```bat
link.exe /dll /noentry /out:alien_fib.dll lib.obj kernel32.lib ws2_32.lib bcrypt.lib
lld-link.exe /dll /noentry /out:alien_fib.dll lib.obj kernel32.lib ws2_32.lib bcrypt.lib
```

Each command also writes `alien_fib.lib`, which is all a host program has to link. Linking the same `--lib` object straight into `app.exe` still works, although the linker then records those symbols as exports of the program and writes `app.lib` beside it, which you can ignore. You can also drop any `/export:` flags an older build script passed by hand. Repeating a symbol the object already exports only earns Microsoft's LNK4197 warning for an export specified more than once. Program objects get no `.drectve` at all, including one that defines an `export-c` symbol next to `main`.

**Linux host linking contract:**

- Linux `--out-obj` (`--lib` and C-main objects) and `.a` archives call standard POSIX `pthread_*`, `getauxval`, and `clock_gettime` for thread-local GC contexts, stack-limit probing, and vDSO wall-clock reads.
- Always link Linux host binaries with `-pthread` (and standard `libc`). On macOS and iOS, all required symbols live in `libSystem` (`-lSystem`, linked automatically by `clang`/`ld64`).

**Android runtime contract:**

- Android objects invoke Linux syscalls directly, while runtime worker threads (`par-let`/`pmap-vec`/`pfold`/`future`) are joinable Bionic `pthread_create` threads (8 MiB stacks) started through a machine trampoline and joined by `alien_lib_shutdown()` before `dlclose()`.
- The trampoline never writes `TPIDR_EL0` (AArch64) or touches `%gs`/FSGSBASE/`arch_prctl` (x86-64 `tc-r15`), preserving app seccomp policy and Bionic TLS. If `pthread_create` fails for the first worker, tasks fall back to the calling thread.
- All imports (`pthread_*`, `malloc`, `free`, `__errno`) resolve against Bionic `libc.so` at API 26 (no `-pthread` needed). Link with NDK clang (e.g. `aarch64-linux-android26-clang -shared -fPIC ... -llog`) and pass `-Wl,-z,max-page-size=16384` for 16 KiB page devices; see [`tests/multi_target/platforms/android/android_ndk_test.aln`](../tests/multi_target/platforms/android/android_ndk_test.aln).

**Android actors and `--acr`:**

- `!actors` is supported on both Android triples (`!exec` and `!jit` remain denied). Stock actors and node threads run as joinable Bionic pthreads (8 MiB stacks) drained and joined by `alien_lib_shutdown()`.
- `--acr --out-obj` (exe or `--lib`) builds the ACR green-actor runtime over raw Linux `epoll` syscalls (`epoll_create1`, `epoll_ctl`, `epoll_pwait`, `eventfd2`, `accept4`, `futex`) with Bionic pthreads. Context switches move only `x28` (AArch64, leaving `TPIDR_EL0` and `x18` untouched) or `r15` (x86-64 `tc-r15`).
- Android objects never emit `statx` (`newfstatat` only), `io_uring_*`, `epoll_pwait2` (stubs return `-ENOSYS`), or raw `clone`. In `--acr --lib`, `alien_lib_shutdown()` joins all ACR threads, frees memory/fds, and returns `0` for clean `dlclose()` (see [ACR CLI flags](acr.md#4-cli-flags-and-runtime-configuration-knobs)).
- Build with `build/alien --target aarch64-linux-android --acr --lib-dir lib --file app.aln --out-obj app.o` (plus `--lib`, `--lib-prefix`, `--emit-header`, `--emit-modulemap` for libraries; configure workers via `ALIEN_ACR_WORKERS`).
- [`tests/multi_target/android/AlienBridge.java`](../tests/multi_target/android/AlienBridge.java) is the JNI fixture tested on the host JVM and dexed with `d8` for ART (`dalvikvm -Djava.library.path=. -cp AlienBridge.dex com.example.AlienBridge`).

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

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
/// Import a C function from libc / libm / host code (callers require !ffi)
extern "C" "hypot" fn c_hypot(x: f64, y: f64) -> f64;

extern "C" "strlen" fn c_strlen(s: c_str) -> i64;

/// Export a pure or effectful Alien function with a C-ABI trampoline
pub fn my_compute(a: i64, b: f64) -> f64 { `int->f64`(a) * 2.0 + b }

export "C" "exact_compute" my_compute(a: i64, b: f64) -> f64;
```

</details>

Static validation rules:
- All C symbol names and `--lib-prefix` must match `^[A-Za-z_][A-Za-z0-9_]*$`, with zero collisions across `export-c`, `extern-c`, lifecycle exports, and `main`/`_start` (`__start` on Darwin, which prepends `_` to every symbol).
- Reserved export names: an `export-c` name, and every lifecycle export a `--lib-prefix` generates (`<pfx>alien_*`), is rejected at compile time (`<name> is reserved: <why>`) when it
  - starts with an internal runtime namespace the object defines its own routines under: `rt_`, `xa_`, or `acr_`;
  - starts with `_` at all (`_foo`, `_`, `_9`, `__foo`, `_Foo`): C99 7.1.3 reserves leading-underscore file-scope identifiers, and Apple Mach-O prepends one more `_`, so `_foo` would be emitted as `__foo`;
  - is in the `pthread_` namespace, or is a libc/libSystem symbol the Alien runtime imports;
  - is a core libc/libm/loader name whose global definition would interpose it process-wide (`malloc`, `free`, `memcpy`, `strlen`, `exit`, `errno`, `getauxval`, `dlopen`, `printf`, `syscall`, `setjmp`, `_init`, `_fini`, and the rest of `xa-ffi-libc-reserved-p` in [`src/comp/xa_ffi_abi.aln`](../src/comp/xa_ffi_abi.aln)).
  - `_start` and `main` keep their collision diagnostic (`collides with reserved symbol _start`), and `extern-c` imports are not restricted: Alien code may still call `malloc` or `getauxval`.
- Multiple distinct Alien names may declare different C signatures for the same C symbol (one UND symbol, each call site keeps its own width; a struct-by-value binding and a scalar binding of one C symbol coexist via their own `c-sig`/`ffi-ext` call-site attributes); reusing one Alien name twice is allowed only when the C symbol and the signature are identical, and is rejected as `duplicate extern-c binding` when the symbol or the signature differs. Wasm32 requires equal signatures for duplicate C symbols.
- FFI v2 parameter limits: **scalar `extern-c` declarations accept 0 to 64 parameters total, while a struct call accepts 0 to 16** (with linear O(arity) FFI lowering and validation, and linear emitted call-site code size across x86-64, Wasm32 straight-line and loops, and AArch64 `-O1`/`-Os`), while **`export-c`, `ffi-callback`, and `(c-fn ...)` signatures accept 0 to 16 parameters total**, passing arguments beyond the ABI register budget on the stack:
  - SysV x86-64 (Linux and Android): 6 GPR and 8 FP registers, then 8-byte stack slots in a single 16-byte-aligned call frame.
  - AArch64 (Linux, Android, and Apple): 8 GPR and 8 FP registers, then 8-byte stack slots on Linux/Android or naturally aligned packed fixed stack args on Apple arm64 in a single 16-byte-aligned call frame.
  - Win64: 4 positional register slots plus 32-byte shadow space and 8-byte stack slots (`[rsp+32]`, `[rsp+40]`, ...) in a single 16-byte-aligned call frame.
  - Wasm32: 0 to 64 typed `env` import parameters passed directly on the Wasm operand stack.
- `export-c` targets must be monomorphic, non-variadic, single-return top-level `def`/`def-` functions with no affine `!T` parameters.
- By-value `c-struct` parameters work in hosted native `--lib` exports, so a function can take a large
  struct between scalar arguments and still allocate, call `extern-c`, or reenter Alien. The Alien target
  receives each struct as a `c-ptr` to its by-value copy, valid only for that call, and `--emit-header`
  emits the typedef beside the ordinary lifecycle declarations. SysV AMD64 uses eightbyte classification
  at `<=16B` and the caller's stack copy above that; AAPCS64 uses HFAs, GPR composites, stack composites,
  and indirect pointers for larger non-HFAs, including Apple's packed stack slots. Hosted export
  returns, Win64 or Wasm32 export parameters, and hosted exports without `--lib` still fail closed,
  while `--freestanding` keeps the full parameter-and-return support described below.
- Outbound `extern-c` and `call-c-fn` calls accept by-value `c-struct` parameters and results on
  SysV x86-64, Win64, AArch64 Linux and Apple, and Wasm32. A struct parameter is a pointer to a
  caller-owned, naturally aligned buffer. The backend makes its own copy, so C cannot mutate the
  source. A struct result takes a caller-owned buffer first (after the function pointer for
  `call-c-fn`) and returns that buffer; a null buffer traps. Struct calls allow at most 16 visible
  C parameters. Callbacks and `extern-leaf` aren't C calls here and stay scalar-only.
  SysV uses eightbyte registers, atomic stack spill, stack structs and `rdi` sret. AAPCS64 uses
  HFAs, small composites, Apple's packed stack slots, indirect composites and `x8` sret. Win64
  uses registers only for 1, 2, 4 or 8-byte structs, with hidden copies and `rcx` sret otherwise.
  Wasm32 scalarizes a one-field struct and otherwise points to a shadow-stack copy, with hidden
  sret for wider results. Both AIR verifiers recompute the signature from the field layout and reject mismatched
  destinations (IR result types), arity (operand count) or attributes (c-sig discipline). Buffer
  pointee sizes are not checked by AIR. Raw pointer or integer arguments (for example `(c-big 1 12345 2)`)
  are not size-checked by the frontend either; the caller must pass a buffer of at least the struct's layout size.
- Optional fail-closed error sentinel:
  `(export-c "c_sym" fn ((p ty) ...) -> ret-ty :on-error <const-int|bool>)` overrides the default error
  return sentinel (`0`/`false` normally; under `--strict-c-abi`, `-1` for `i32`/`i64`, `UINT32_MAX` for
  `u32`, `UINT64_MAX` for `u64`, `0`/`NULL` for `c-ptr`, and `false` for `bool`) on caught Alien errors and
  library attach/init failures for integer, pointer, and `bool` return types (`i64`, `int`, `u64`, `i32`,
  `u32`, `c-ptr`, `bool`). Integer and pointer sentinels require a compile-time integer literal
  range-checked against the C return width (`u32` range for `wasm32` `c-ptr`); `bool` sentinels require a
  compile-time boolean literal (`nil`/`false` -> C `false` `0`, `t`/`true` -> C `true` `1`, rejecting
  non-boolean values). Non-zero/`true` sentinels are documented in `--emit-header` output on
  lifecycle-bearing paths that can return sentinels (omitted on zero-lifecycle `--freestanding`,
  `--wasm-no-eh`, and `--wasm-minimal-abi` headers, where uncaught Wasm errors trap and `--wasm-minimal-abi`
  omits `alien_*` lifecycle helpers), and explicit `:on-error 0` (or `:on-error nil`/`false`) overrides any
  default.
- Zero-copy borrowed byte slices on `export-c` parameters: `c-mut-bytes` (`uint8_t *p, size_t p_len`) and read-only `c-bytes-view` (`const uint8_t *p, size_t p_len`) pass bounded borrowed views (`mut-bytes`) with zero GC heap copy and automatic LIFO revocation on `export-c` return or caught trap (under `--wasm-no-eh`, post-trap cleanup runs on the next managed entry or `alien_wasm_reset()`; mutating a `c-bytes-view` traps fail-closed).

**TC-free leaf entry equivalence scope (`--lib`):** an eligible export may enter a verified TC-free leaf clone instead of the general trampoline ([design](designs/compiler/alien-leaf-cabi-design.md#2-design-principles-and-architectural-scope)).

- A fast call is observationally equivalent to the forced slow path `xa_lf_slow_<c-sym>` in its return value, every semantic trap kind and message, `alien_last_error()`, and its foreign memory effects, under the ordinary foreign-memory caller contract: live, sufficiently sized, ordinary host memory disjoint from the Alien heap, and race-free stable storage for the 8 bytes of every collapsed wide read for the whole call.
- This holds assuming the reference would attach successfully and has the allocator resources for the boxing the fast path eliminates. Reference-only resource failures (attach failure, `rt_gc_oom`, for example while boxing a `-> u64` result `>= 2^60`) are outside the contract; every semantic trap (`FFI: ...`, division by zero, narrow `i64` overflow, type) stays inside it.
- Any verification failure declines cleanly and emits the unchanged general trampoline, as does an export whose clone exceeds `96` blocks or `640` AIR-L instructions, or `2048` MIR instructions after frame expansion.
- Layout: every leaf export emits three contiguous symbols ([design](designs/compiler/alien-leaf-cabi-design.md#36-canonical-framed-leaf-layout-win64-seh-dwarf-cfi-mach-o-and-tier-2-save-plan)): the global frameless `c-sym` guard, then the local `xa_lf_fast_<c-sym>` fast body and `xa_lf_slow_<c-sym>` general trampoline.
  - Tier 1 (no surviving bailout) runs frameless when register allocation fits the volatile registers, and otherwise inside the canonical frame-pointer-first frame (callee-saved registers and private spill slots).
  - Tier 2 (a pre-effect guard that cannot be folded, such as the `l.add.ovf` of `(+ x 1)` or a `write_i32`
    range check) saves the raw C arguments in the frame, and its bailout restores them and jumps to
    `xa_lf_slow_<c-sym>` before any foreign memory or floating-point effect. Win64 uses Tier 2 only with
    `--win64-leaf-tier2` (frames up to `1024 B`). Its bailout is then an SEH epilogue form that the Windows
    unwinder recognizes: the jump leaves the fast body's `.pdata` range, so the Windows unwinder recovers
    the caller at every PC. Without the flag, Win64 Tier 2 declines to the general trampoline.
  - `--lib` objects carry the leaf metadata (tier, frame size, callee-saved and raw-argument slots, epilogue PCs) in a non-allocated section (ELF `.note.alien.leaf`, COFF `.alienlf`); `-g` emits each framed fast body's CFI (and `same_value` rows for the frameless guard) from that record, and Win64 framed leaves get `PUSH_NONVOL` + `ALLOC` unwind records.
  - Win64 leaf frames take XMM lowering temporaries only from `xmm0..xmm5`, so no Win64 leaf touches the nonvolatile `xmm6..xmm15`; every other frame keeps its existing XMM temporary list.

A native `extern-c` parameter can declare a callback pointer with `(c-fn ((arg i32)) -> i64)` and pass `(ffi-callback handler ((arg i32)) -> i64)` for a matching top-level Alien function. This emits a C-callable trampoline (not a capturing closure) and is unsupported on `wasm32`.

### Direct Indirect C Function Pointer Calls (`call-c-fn`)

Under `--out-obj` (including `--lib --caps ffi` and `--strict-c-abi`), Alien code can call a C function pointer passed dynamically from C (as a `c-ptr` parameter, read from a C struct with `ffi-read-ptr`, or returned from `extern-c`) directly without an external C wrapper trampoline per signature:

```lisp
;; Accepts bare type tokens `(ty ...)` or named pairs `((p ty) ...)`, 0..16 parameters
(def invoke-op ((cb int) (a i64) (b f64)) -> f64 !ffi
  (call-c-fn (c-fn (i32 f64) -> f64) cb a b))

(export-c "invoke_op" invoke-op ((cb c-ptr) (a i32) (b f64)) -> f64)
```

Safety, capability, and cross-target ABI contract:
- Requires `!ffi` and `--out-obj` (rejected fail-closed under `--caps none`, static `--out-elf`, `--freestanding`, and `--wasm-minimal-abi`, as well as inside Tier-1 sandboxes via the runtime sandbox gate).
- Null function-pointer check: `ptr == 0` traps cleanly with the structured Alien runtime error `"FFI: null function pointer"` before allocating any `c-str` temporary buffers. In-module `xa-try` catches it on all targets (including `--wasm-no-eh`). Across an `--lib` `export-c` boundary:
  - **Native targets and Wasm32 with Wasm EH (default):** uncaught null-pointer traps return the `export-c :on-error` (or `--strict-c-abi` default) sentinel directly and record the error in `alien_last_error()`.
  - **Wasm32 with `--wasm-no-eh` (including `--wasm-embedded`):** uncaught null-pointer traps record `"FFI: null function pointer"` in `alien_last_error()` and throw a Wasm trap (`unreachable`) to the host rather than returning an `:on-error` sentinel; the host must catch the exception, optionally inspect `alien_last_error()`, and call `alien_wasm_reset()` before reusing the instance.
- Supported parameter types (`0..16` arguments): `i8`, `u8`, `i16`, `u16`, `i32`, `u32`, `i64` (alias `int`), `u64`, `f32`, `f64`, `bool`, `c-ptr` (alias `ptr`), `c-str` (param-only; NUL-checked with automatic LIFO cleanup on return or unwind), and by-value `c-struct`. Supported return types: all scalar/pointer types above plus `void` and `c-struct`, whose caller-owned result buffer follows the function pointer. Nested `c-fn` types are rejected fail-closed.
- Cross-target lowering via AIR `call.ext.ind`:
  - **x86-64 SysV & Win64:** full 0..16-arg register + 16B-aligned stack/shadow frame, host `gs:` swap on default Linux `--lib` (`--lib-tc=r15`, Android x86-64, and Win64 emit zero `%gs:`), FP-segment chaining and `hp`/`hl` flush/reload for GC-safe reentrant C-to-Alien callbacks, invoked via `call *%r11`.
  - **AArch64 Linux & Apple Darwin/iOS:** full 0..16-arg register + 16B-aligned stack frame (naturally aligned packed `sturb`/`sturh`/`stur w` fixed stack args on Apple arm64; zero `x18` touches), FP-segment chaining and `x27`/`x26` flush/reload, invoked via `blr x16`.
  - **Wasm32:** exports a growable funcref table 0 as `__indirect_function_table` when `call-c-fn` is
    present (shared with internal closure slots; hosts must `table.grow` and populate their own slots rather
    than overwriting reserved entries), checks `ptr != 0` (`"FFI: null function pointer"`) and
    `ptr <= 0xFFFFFFFF` (trapping with `"Memory access out of bounds"` on `> 0xFFFFFFFF`), spills/reloads
    shadow-stack GC roots, wraps host re-entry state (`$g_act` / `$g_pages`), and invokes
    `call_indirect <sig> 0` (leaving non-`call-c-fn` modules byte-for-byte unchanged). Supplying a valid
    nonzero table index matching the declared Wasm signature is a host precondition; an engine
    signature-mismatch or uninitialized-slot trap throws a host `WebAssembly.RuntimeError` (distinct from
    Alien's null-pointer error).

**x86-64 host `gs:` around `extern-c` / `call-c-fn` calls and standalone callbacks:**

- Because default `gs`-mode x86-64 Alien addresses its Thread Context through `gs:`, default `gs`-mode `--lib` objects and standalone `--out-obj` programs whose host initialized `gs:` swap the host `gs:` base back in across every `extern-c` call (register or stack args, via `wrgsbase` or `arch_prctl(ARCH_SET_GS)`) on main and spawned threads.
- Opt-in Linux `--lib-tc=r15` `--lib` objects (like Android x86-64 and Win64) pin `r15` as the TC base instead, compiling runtime helpers live (bypassing the precompiled `gs:` runtime templates) and emitting zero `%gs:`, `rdgsbase`/`wrgsbase`, or `arch_prctl` GS syscalls across exports, `extern-c` calls, and spawned threads.
- Standalone `--out-obj` programs whose host left `gs:` unset (glibc default, which keeps TLS in `fs:`) skip both swaps so `extern-c` matches a plain C call; called C code must leave `gs:` unchanged.
- Standalone `export-c` and `ffi-callback` entries recover the Alien TC via stack-range-checked `rt_sa_main_tc` (lock-free) or, on x86-64 Linux, the spawned-thread registry (`rt_sa_thr_head` under `rt_sa_thr_lock`), comparing `sp` with bounds fixed at thread start (`TC[73808] - 64 KiB` up to the registered top) and never with the mutable `TC[504]` guard, save `old_gs`, install the TC without clobbering `TC[70032]` on nested calls, and restore `old_gs` on exit (when no recorded stack range matches, refusing entry and returning the export's `:on-error` value, or `0` for callbacks). The check compares `sp` with a stack range recorded when the thread starts, not the thread itself. The limit of `main`'s range can be an estimate (on x86-64 Linux and Android it is 6 MiB + 64 KiB below `main`'s saved startup stack pointer). A foreign thread whose stack lies in a recorded range is accepted; one outside every recorded range is refused (returning the export's `:on-error` value, or 0 for callbacks). An exact thread-owner check is a separate follow-up.
- AArch64 keeps the TC in `x28` and never touches `TPIDR_EL0` around C calls.

### `!ffi` Capability & Security Boundaries

`!ffi` is capability bit 9 (`512`) and represents an **unsafe foreign-memory capability** (analogous to Rust `unsafe`):
- Moving Alien heap pointers (`val`) never escape into C.
- Alien enforces null checks (`ptr != 0`), length bounds (`0 <= len <= 256 MiB`), 64-bit pointer arithmetic overflow checks, and interior-NUL checks on outbound `c-str`.
- Validity, mappedness, alignment, and lifetime of foreign C pointers are C-side preconditions. Passing a dangling or unmapped pointer from C can fault the host process outside `xa-try` containment.
- `--caps none` rejects `!ffi`. Sandboxes (`xa-jit-sandbox*`) unconditionally reject `"ffi"` (sandbox `"all"` stays `191`, never including `!ffi`).
- Pure `def` functions targeted by `export-c` keep full Lean 4 (`--verify`) and native (`--verify-native`) proof extraction because `export-c` wraps them separately without tainting the pure target. Functions calling `extern-c`, `call-c-fn`, or `ffi-*` are treated as opaque `!ffi` effects.

### FFI Scalar Types

Alien's source `i64` type is a **61-bit signed fixnum** (`[-2^60, 2^60 - 1]`), while `int` represents arbitrary-precision integers (61-bit fixnum fast path plus BigInt promotion). The scalar FFI types map them without silent truncation:

- **`i64`:**
  - **C99 Type (`--emit-header`):** `int64_t`
  - **Permitted Alien Type(s):** `int` *(full 64-bit)* or `i64` *(61-bit checked; rejected for `export-c`/`ffi-callback` parameters under `--strict-c-abi`)*
  - **Positions:** param, return
  - **Marshaling Contract:** `int`: exact signed 64-bit (fixnum or 2-limb BigInt; outbound traps outside
    `[-2^63, 2^63-1]`). Under `--lib --freestanding`, `int`-typed `i64` and `u64` parameters, returns, and
    64-bit wrapping word operations (`u64+`, `u64-`, `u64*`,
    `u64-and`/`or`/`xor`/`shl`/`shr`/`sar`/`rotl`/`rotr`/`bswap`, `u64->i64`,
    `u64=`/`u64<`/`u64<=`/`u64>`/`u64>=`) unbox directly to raw 64-bit registers with zero GC/BigInt scratch
    while preserving signed/unsigned boundary traps (e.g. negative `i64` returning `-> u64`, or
    `u64 >= 2^63` returning `-> i64`). `i64`: 61-bit fixnum; inbound outside `[-2^60, 2^60-1]` traps
    cleanly.
- **`u64`:**
  - **C99 Type (`--emit-header`):** `uint64_t`
  - **Permitted Alien Type(s):** `int`
  - **Positions:** param, return
  - **Marshaling Contract:** Exact unsigned 64-bit (outbound traps if `< 0` or `>= 2^64`). Under `--lib --freestanding`, unboxes directly to raw 64-bit registers alongside `c-ptr` (`ffi-read-ptr` / `ffi-write-ptr` preserve full 64-bit ARM64 TBI/PAC provenance across x86-64, AArch64, and Wasm32).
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
- **`(ffi-atomic-load-acq-u32 ptr off)`:**
  - **Signature:** `int int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 4-byte-aligned acquire 32-bit unsigned atomic load at `ptr + off` (aligned `mov` on x86-64 TSO, `ldar w` on AArch64, checked linear-memory load on Wasm32). Returns `0..2^32-1` (zero-GC fixnum); traps on `NULL`, pointer overflow, or `(addr & 3) != 0` (caught cleanly by `export-c :on-error` and `xa-try`).
- **`(ffi-atomic-store-rel-u32! ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 4-byte-aligned release 32-bit unsigned atomic store at `ptr + off` (aligned `mov` on x86-64 TSO, `stlr w` on AArch64, checked linear-memory store on Wasm32). Traps on `NULL`, `(addr & 3) != 0`, or `val` outside `0..2^32-1`. Returns `nil`.
- **`(ffi-atomic-cas-u32! ptr off expected desired)`:**
  - **Signature:** `int int int int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 4-byte-aligned seq-cst 32-bit compare-and-swap at `ptr + off` (`lock cmpxchg` dword on x86-64, LSE `casal w` + `dmb ish` or LL/SC `ldaxr w`/`stlxr w` + `dmb ish` on AArch64, single-threaded checked RMW on Wasm32). Stores `desired` iff `*addr == expected` and returns the previous `0..2^32-1` value; traps on `NULL`, `(addr & 3) != 0`, or `expected`/`desired` outside `0..2^32-1`.
- **`(ffi-atomic-xadd-u32! ptr off delta)`:**
  - **Signature:** `int int int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 4-byte-aligned seq-cst 32-bit atomic fetch-and-add at
    `ptr + off` (`lock xadd` dword on x86-64, LSE `ldaddal w` + `dmb ish` or LL/SC
    `ldaxr w`/`add`/`stlxr w` + `dmb ish` on AArch64, single-threaded checked RMW on Wasm32).
    Adds signed 64-bit `delta` (`[-2^63, 2^63-1]`) modulo `2^32` (signed negative deltas such as `-1`
    decrement cleanly) and returns the previous `0..2^32-1` value; traps on `NULL`, `(addr & 3) != 0`, or
    `delta` outside `[-2^63, 2^63-1]`.
- **`(ffi-atomic-load-acq-i64 ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 8-byte-aligned acquire 64-bit signed atomic load at `ptr + off` (aligned `mov` on x86-64 TSO, `ldar x` on AArch64, checked linear-memory load on Wasm32). Returns fixnum for `[-2^60, 2^60-1]` or exact `BigInt`; traps on `NULL` or `(addr & 7) != 0`.
- **`(ffi-atomic-store-rel-i64! ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 8-byte-aligned release 64-bit signed atomic store at `ptr + off` (aligned `mov` on x86-64 TSO, `stlr x` on AArch64, checked linear-memory store on Wasm32). Traps on `NULL`, `(addr & 7) != 0`, or `val` outside `[-2^63, 2^63-1]`. Returns `nil`.
- **`(ffi-atomic-cas-i64! ptr off expected desired)`:**
  - **Signature:** `int int int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 8-byte-aligned seq-cst 64-bit compare-and-swap at `ptr + off` (`lock cmpxchg` qword on x86-64, LSE `casal x` + `dmb ish` or LL/SC `ldaxr x`/`stlxr x` + `dmb ish` on AArch64, single-threaded checked RMW on Wasm32). Stores `desired` iff `*addr == expected` and returns the previous signed 64-bit value (fixnum or `BigInt`); traps on `NULL`, `(addr & 7) != 0`, or out-of-range inputs.
- **`(ffi-atomic-xadd-i64! ptr off delta)`:**
  - **Signature:** `int int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked, wrap-checked, 8-byte-aligned seq-cst 64-bit atomic fetch-and-add at `ptr + off` (`lock xadd` qword on x86-64, LSE `ldaddal x` + `dmb ish` or LL/SC `ldaxr x`/`add`/`stlxr x` + `dmb ish` on AArch64, single-threaded checked RMW on Wasm32). Adds `delta` with wrapping two's-complement 64-bit arithmetic and returns the previous signed 64-bit value; traps on `NULL`, `(addr & 7) != 0`, or out-of-range `delta`.
- **`(ffi-atomic-fence!)`:**
  - **Signature:** `-> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Full sequentially consistent memory barrier (locked `xchg` fence on x86-64, `dmb ish` on AArch64, no-op on single-threaded Wasm32). Returns `nil`.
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
- **`(ffi-read-u16 ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked little-endian unsigned 16-bit load at `ptr + off` (returns `0..65535`; traps `ptr + off == 0`); inline AIR-L fast path.
- **`(ffi-write-u16 ptr off val)`:**
  - **Signature:** `int int int -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked little-endian unsigned 16-bit store at `ptr + off` (`val` must be `0..65535`; traps `ptr + off == 0`); inline AIR-L fast path. Returns `nil`.
- **`(ffi-read-u64 ptr off)`:**
  - **Signature:** `int int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Null-checked and wrap-checked little-endian unsigned 64-bit load at `ptr + off` (returns fixnum for `< 2^60` or exact `BigInt` for `2^60..2^64-1`; traps `ptr + off == 0`); inline AIR-L fast path.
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
  - **Behavior:** Raw NON-OVERLAPPING `memcpy` of `n` bytes (`0 <= n <= 256 MiB`); null-checked. Overlapping `dst`/`src` is undefined (use `ffi-memmove` for overlapping ranges). Returns `n`.
- **`(ffi-memmove dst src n)`:**
  - **Signature:** `int int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Overlap-safe `memmove` of `n` bytes (`0 <= n <= 256 MiB`); null- and wrap-checked across x86-64, AArch64, Wasm32, and zero-`UND` `--lib --freestanding` (recognized in `alien-eval` with fail-closed FFI diagnostic). Copies backward when `dst > src` and `dst - src < n`, forward otherwise. Returns `n`.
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
  - **Behavior:** Zero-initialized raw buffer allocation outside the GC heap (`0 < n <= 1 GiB`); sizes `<= 1024 B` use a thread-safe 4 KiB sub-page slab allocator (`>= 16 B`-aligned power-of-2 classes `16..1024 B`, O(1) double-free bitmap for still-mapped live/cached slabs, `<= 1` cached empty slab per class), and sizes `> 1024 B` use page-aligned PAL anonymous `mmap`. Freeing an already-unmapped pointer is caller UB (matching `munmap(2)`). Release with `ffi-free-buf`.
- **`(ffi-free-buf ptr n)`:**
  - **Signature:** `int i64 -> nil`
  - **Cap:** `!ffi`
  - **Behavior:** Releases a raw buffer allocated via `ffi-alloc-buf` (sub-page slab slot or page-aligned mapping) or `ffi-secret-alloc` (page-aligned mapping); returns `nil`.
- **`(ffi-secret-alloc n)`:**
  - **Signature:** `i64 -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Page-aligned anonymous mapping outside the GC heap (`0 < n <= 256 MiB`, freed via `ffi-free-buf`), with best-effort Linux `MADV_DONTDUMP`/`MADV_WIPEONFORK`. Negative `n` maps `-n` bytes and tries `mlock(2)` (status stored in the first 8 bytes). Backs `SecretBuf` in [`lib/secret_mods/crypto_secret.aln`](../lib/secret_mods/crypto_secret.aln).
- **`(ffi-zeroize! ptr n)`:**
  - **Signature:** `int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Wipe `n` bytes at `ptr` (`0 <= n <= 256 MiB`, null- and wrap-checked) with release-ordered stores and a trailing full fence, which no optimizer pass removes as dead stores. Returns `n`.
- **`(ffi-aes128-gcm-seal ...)` / `(ffi-aes128-gcm-open ...)` / `(ffi-aes256-gcm-seal ...)` / `(ffi-aes256-gcm-open ...)` / `(ffi-chacha20-poly1305-seal ...)` / `(ffi-chacha20-poly1305-open ...)` / `(ffi-sha256 ...)` / `(ffi-hmac-sha256 ...)` / `(ffi-chacha20-block ...)` / `(ffi-chacha20-hp-mask ...)` / `(ffi-chacha20-xor ...)`:**
  - **Signature:** 12 `int` arguments (AEAD), 4/6 `int` arguments (SHA-256 / HMAC-SHA256 / ChaCha20 QUIC HP mask), 7 `int` arguments (`ffi-chacha20-block`), or 9 `int` arguments (`ffi-chacha20-xor`) `-> i64` (tagged fixnum subtype of `int`, exported in C as `int64_t`)
  - **Cap:** `!ffi`
  - **Behavior:** Zero-copy borrowed-buffer cryptographic operations packaged for C callers in
    [`lib/secret_mods/crypto_cabi.aln`](../lib/secret_mods/crypto_cabi.aln) with companion header
    [`lib/crypto_cabi.h`](../lib/crypto_cabi.h). Direct `(c-ptr, i64)` forwarder `export-c` wrappers compile
    to TC-free leaf fast paths (`alien_*` -> `xa_lf_fast_alien_*` -> `rt_zc_*`, with `.note.alien.leaf`
    metadata and `-g` DWARF CFI) on x86-64 SysV (`--lib-tc=gs` and `--lib-tc=r15`, Linux/Android) and
    AArch64 (Linux, Android, Apple Darwin/iOS); Windows x64 (`x86-64-pc-windows-msvc`) and `wasm32` fall
    back cleanly through their general export trampolines (with live linear-memory span bounds checks on
    `wasm32`). Full contract:
    [`docs/cryptography.md#8-zero-copy-c-abi-static-library-libsecret_modscrypto_cabialn`](cryptography.md#8-zero-copy-c-abi-static-library-libsecret_modscrypto_cabialn).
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
  - **Behavior:** Frameless SWAR8 decimal `i64` formatter writing signed 64-bit `val` into `out[pos..cap)`. Returns `-1` with zero writes if full, else `pos + len`; traps on NULL `out`, out-of-range bounds (`cap > 256 MiB`), or non-64-bit `val`.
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
  - **Behavior:** Bulk `memcpy` of `n` doubles (`n == (len dst)`). Zero-alloc in-place via FBIP for statically unique `!f64-vec` passing the ownership guard; shared/aliased or first-class calls return a fresh immutable copy via `ffi-read-f64-vec` without mutating `dst`.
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
- **`(ffi-crc32 ptr n seed)`:**
  - **Signature:** `int i64 int -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Zero-copy hardware-accelerated IEEE 802.3 CRC32 (PCLMULQDQ/VPCLMULQDQ on x86-64, PMULL/PMULL2 on AArch64, slice-by-8 scalar fallback on Wasm32/Windows/short buffers) over foreign `ptr[0..n)` (`0 <= n <= 256 MiB`, caller must provide readable native memory for the span) with low-32-bit `seed`; returns unsigned 32-bit CRC32 matching `(crc32-ieee-str seed (ffi-read-str ptr n) 0 n)`.
- **`(ffi-crc32c ptr n)`:**
  - **Signature:** `int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Zero-copy Castagnoli CRC32C over foreign `ptr[0..n)` (`0 <= n <= 256 MiB`), hardware-accelerated on CPUs with detected or statically enabled CRC32 (inline SSE4.2 `crc32q/l/w/b` on x86-64 and ARMv8 `crc32cx/w/h/b` on AArch64 for `<= 64 B`, and software slice-by-4 CRC32C on Wasm32 and whenever hardware CRC32 is absent or disabled, including `aarch64-apple-ios` with `--minos < 17`); returns unsigned 32-bit CRC32C matching `(bytes-crc32c (ffi-read-str ptr n) 0 n)`.
- **`(ffi-crc32c-update seed ptr n)`:**
  - **Signature:** `int int i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Seeded streaming zero-copy Castagnoli CRC32C over foreign `ptr[0..n)`
    (`0 <= n <= 256 MiB`, `ptr == 0` traps, `n == 0` returns `seed & 0xffffffff`), taking low-32-bit `seed`
    (`0` matches `ffi-crc32c`, and chaining
    `(ffi-crc32c-update (ffi-crc32c-update s ptr k) (ffi-ptr-add ptr k) (- n k))` equals
    `(ffi-crc32c-update s ptr n)` for all `0 <= k <= n`); uses inline hardware `<= 64 B` and bulk hardware
    paths on x86-64 and AArch64, and a software slice-by-4 linear-memory loop on Wasm32, with zero-GC
    TC-free `--lib` leaf support across all three targets.
- **`(ffi-xxh64 ptr n seed)`:**
  - **Signature:** `int i64 int -> int`
  - **Cap:** `!ffi`
  - **Behavior:** Zero-copy upstream XXH64 over foreign `ptr[0..n)` (`0 <= n <= 256 MiB`) with 64-bit `seed`; returns exact unsigned 64-bit `int` matching `(bytes-xxh64 (ffi-read-str ptr n) 0 n seed)`.
- **`(ffi-find-byte ptr start end byte)`:**
  - **Signature:** `int i64 i64 i64 -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Frameless zero-copy SIMD byte scan over foreign `ptr[start..end)` (`0 <= start <= end <= 256 MiB`, `0 <= byte <= 255`); returns absolute offset in `[start, end)` or `-1`.
- **`(ffi-read-bytes-into! dst ptr n)`:**
  - **Signature:** `u8-vec int i64 -> u8-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` bytes (`0 <= n <= (u8-vec-len dst)`, `n <= 256 MiB`) into `dst[0..n)`. Zero-alloc in-place via FBIP for statically unique `!u8-vec` passing the ownership guard; shared/aliased or first-class calls return a fresh immutable `u8-vec` without mutating `dst`.
- **`(ffi-read-i32-vec ptr n)`:**
  - **Signature:** `int i64 -> i32-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` little-endian `i32`s into a fresh immutable `i32-vec` (`0 <= n <= 64 Mi`); null- and wrap-checked.
- **`(ffi-read-i32-vec-into! dst ptr n)`:**
  - **Signature:** `i32-vec int i64 -> i32-vec`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` of `n` `i32`s (`0 <= n <= (i32-vec-len dst)`, `n <= 64 Mi`) into `dst[0..n)`. Zero-alloc in-place via FBIP for statically unique `!i32-vec` passing the ownership guard; shared/aliased or first-class calls return a fresh immutable `i32-vec` without mutating `dst`.
- **`(ffi-write-i32-vec ptr cap v)`:**
  - **Signature:** `int i64 i32-vec -> i64`
  - **Cap:** `!ffi`
  - **Behavior:** Bulk `memcpy` from `i32-vec` `v` into `ptr[0..cap*4)`; null- and wrap-checked, `(len v) <= cap`. Returns `(len v)`.

### C-ABI Lifecycle Functions & `dlclose` Quiescence Contract

Every `--lib` artifact exports 6 core lifecycle functions on all targets, plus 13 native R2 `ext-bytes` host-mapping exports on hosted POSIX native targets, and `<pfx>alien_otel_after_fork` when built with `--otel`:

- `ext-bytes` exports are omitted on Win64, Wasm32, and freestanding Linux, and tree-shaken at `-Os` when unused (`--emit-header` still declares all 13 on hosted POSIX native targets).
- `--lib-prefix` prefixes all emitted lifecycle exports; `--emit-header` emits a case-preserving hex include guard (`ALIEN_FFI_HDR_<hex>_H`) and wraps the 128-byte `ExtBytesRegistry` v1 typedef in `#ifndef ALIEN_EXT_BYTES_REGISTRY_V1_DEFINED`.

```c
uint32_t    <pfx>alien_abi_version(void);       /* Returns 1 */
int32_t     <pfx>alien_lib_init(void);          /* 0 = ok, -1 = failed (transient OOM/stack-overflow retries; permanent errors latch) */
int32_t     <pfx>alien_lib_thread_detach(void); /* 0 = ok, -1 = busy (reentrant/handles/ext-bytes) or TLS error */
int64_t     <pfx>alien_lib_thread_trim(void);   /* Idle/memory-pressure trim: >= 0 advised bytes, -1 uninit/active/taken FFI handle/OOM (0 idle no-op on Win64) */
int32_t     <pfx>alien_lib_shutdown(void);      /* 0 = ok, -1 = active attached threads remain */
const char *<pfx>alien_last_error(void);        /* Thread-local UTF-8 message or NULL */

/* Native R2 ext-bytes host-mapping lifecycle (hosted POSIX native targets; omitted on Win64, wasm32, and freestanding) */
int32_t     <pfx>alien_ext_bytes_registry_init(ExtBytesRegistry *reg, size_t reg_size, uint32_t abi_version);
int32_t     <pfx>alien_ext_bytes_bind_registry(ExtBytesRegistry *reg);
int32_t     <pfx>alien_ext_bytes_disable_host_reg(void);
int32_t     <pfx>alien_ext_bytes_set_va_cap(uint64_t cap_bytes);
int32_t     <pfx>alien_ext_bytes_va_reserve(uint64_t byte_len, uint64_t *out_res_id);
int32_t     <pfx>alien_ext_bytes_va_release(uint64_t res_id);
int32_t     <pfx>alien_ext_bytes_va_quarantine_raw(uint64_t res_id, uint64_t foot_lo, uint64_t foot_hi);
int64_t     <pfx>alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);
int32_t     <pfx>alien_ext_bytes_pin(int64_t slot_tok);
int32_t     <pfx>alien_ext_bytes_unpin(int64_t slot_tok);
int32_t     <pfx>alien_ext_bytes_revoke(int64_t slot_tok);
int32_t     <pfx>alien_ext_bytes_force_revoke_tag(uint64_t owner_tag, uint32_t flags);
int32_t     <pfx>alien_ext_bytes_force_revoke_thread(uint32_t flags);

/* Native OTel post-fork recovery (emitted only under --otel; omitted under --no-otel) */
int64_t     <pfx>alien_otel_after_fork(void);   /* 0 = ok, -1 = not quiescent/unattached, -2 = unmap/PRNG error, -3 = unsupported target */
```

The POSIX lifecycle details below apply to Linux and Apple. Win64 uses Windows TLS rather than `pthread_key_t`; explicitly detach calling threads before shutdown. WebAssembly uses per-instance state; its thread detach and shutdown exports do not perform native thread cleanup.

- **Thread safety & reentrancy:**
  - Calling `<pfx>alien_lib_init()` explicitly is recommended, though the first `export-c` call initializes lazily.
  - **Transient OOM / stack-overflow init retry:** if `<pfx>alien_lib_init()` (or lazy init on first export)
    fails with a runtime-internal transient allocation/OOM or stack-overflow error (futex-table init, TC
    allocation, or runtime `rt_gc_oom` / stack overflow flagged in `TC+73984` during top-level init), the
    runtime rolls back partial mappings, perm slabs, FFI slabs, `rt_ffi_state_root`, `rt_multicore_active`,
    `xa_const_globals`/`xa_mut_globals` slots (resetting `xa_qs_state = 0` on Win64/AArch64 static-quote
    entry), and resets init state to `0` (in `--lib-shared-rt`, atomically rolling back partial permanent-heap
    bumps, newly mapped perm slabs, `xf_leaf` memo writes, and LOS refcounts under `rt_perm_lock` inside
    `rt_lib_freeze_mod_range`, unlinking the module descriptor, and waking waiters with
    abort status) while keeping `<pfx>alien_last_error()` populated until a subsequent retry succeeds
    (`rc == 0`). On a claiming success (`st == 0 -> 1` in standalone `--lib`), the runtime clears
    `rt_lib_init_errbuf` (updating `rt_lib_leaf_gate` bit 1). In `--lib-shared-rt`, every module init
    error (including pre-claim failures such as re-entrant/cyclic init, `pthread_key_create` failure, and
    waiter-park OOM) records its owning module descriptor pointer alongside `rt_lib_init_errbuf`
    (`rt_lib_leaf_gate+8`, reset to `0` by non-module errors and shared shutdown). A module init success
    (`irc == 0` or `mst == 2`) clears `rt_lib_init_errbuf` and `rt_lib_leaf_gate` bit 1 only when the
    recorded error owner equals that module's `desc`, and always clears the caller's thread-local error
    state (`TC+70048`, decrementing `rt_lib_err_active` when active), so initializing or retrying module A
    never erases another concurrently failed module B's process-wide init error, while recovering fast
    leaf exports (`rt_lib_leaf_gate == 1`) as soon as the owning module succeeds. In
    standalone `--lib`, an already-initialized `st == 1` call returns `0` immediately without altering an
    attached thread's existing `TC+70048` error. Retrying re-runs top-level init forms. Classification uses
    the runtime-internal `TC+73984` flag (cleared on every init attempt and every user `(error ...)` /
    non-transient trap, never text matching), so user init errors such as `(error "Out of memory: ...")` or
    `(error "Stack overflow...")`, thread-spawn/pool initialization failures during top-level init (`Thread
    spawn/pool error`, including `mmap` `-ENOMEM` when spawning actors or fork-join pools inside top-level
    init -- initialize actors/pools lazily from an `export-c` entrypoint after init succeeds if
    transient-OOM retry is required), and stuck-thread `-3` rollback failures stay permanently latched at
    `-1`. Note also that `ALIEN_NO_PREFAULT=1` is a static-CLI flag (`rt_cli_env_telemetry`) and is not read
    by `--lib` objects.
  - Each calling OS thread lazily attaches a private TC in `pthread_key_t` (lock-free on hot paths, cleaned up on thread exit), supporting synchronous reentrant `C -> Alien -> C -> Alien` calls and GC across C frames.
  - **Async-signal reentry is excluded:** invoking any Alien `export-c` symbol, callback trampoline, or lifecycle function from an asynchronous signal handler (especially on a thread already inside the library) is unsupported and Undefined Behavior.
- **Fault containment:**
  - Alien traps never unwind across C/C++/Swift frames or call `_exit`. Instead, the trampoline cleans up arenas and temp buffers, saves the UTF-8 error for `<pfx>alien_last_error()`, and returns the export's `:on-error` sentinel (default `0`, `false`, `0.0`, or `NULL`).
  - Nested lexical `(defer cleanup...)` and `(unwind-protect body cleanup...)` handlers lower linearly
    (`O(N)`) and run deterministically in LIFO order before the `export-c :on-error` boundary returns its
    sentinel (across x86-64 Linux/Win64/Android, AArch64 Linux/Darwin, and Wasm32 EH / `--wasm-no-eh`,
    preserving multi-value results and GC roots without requiring `!try` or an external C trampoline, with
    `+0 B` overhead when unused; note `catch-return`/`return-val` is native, `alien-air-eval`, and
    `alien-eval` only; see
    [`tests/multi_target/lib_objects/lib_defer_cleanup_test.aln`](../tests/multi_target/lib_objects/lib_defer_cleanup_test.aln)).
  - Throwing C++ exceptions, calling `longjmp()`, or POSIX thread cancellation across active Alien frames is Undefined Behavior, with one exception: a host can catch what its callback throws through exports of `--lib-shared-rt` objects and of AArch64 `--acr --lib` objects ([ACR guide](acr.md#embedding-acr-in-a-host-process---acr---lib)). Other objects have no unwind tables without `-g`, so the throw ends in `std::terminate`. On x86-64 `--lib-shared-rt`, a handle taken with `ffi-handle-take` in a discarded frame stays busy, and thread detach and shutdown then return `-1`; AArch64 poisons it.
- **Idle memory trimming (`<pfx>alien_lib_thread_trim()`):**
  - Intended as an idle-boundary or memory-pressure hook (e.g. between requests, on app backgrounding, or OS trim callbacks), not inside tight per-microsecond loops.
  - On Linux/Android/Apple, collects quiescent dead heap when nursery or tenured growth exceeds `clamp(idle_live / 8, 64 KiB, 4 MiB)` or after tenured root drops, then advises unused nursery and old-gen pages past a 256 KiB warm floor.
  - Preserves `alien_last_error()` on successful calls; if an internal GC allocation fails, returns `-1` and records an OOM message.
  - Immediate next-trim probes fire on direct drops of LOS, `>= 64 KiB` old-gen, `>= 64 KiB` actor `sbin`, or `ext-bytes` roots backed by `>= 64 KiB`/LOS strings (with a different backing), and on `>= 64 KiB` map/vec shrinks (`>= 2048` map entries or `>= 8192` vec elements).
  - Wrapping a dropped value in a retaining cons is a 0-GC no-op; other pointer-bearing container drops and `< 64 KiB` old-gen leaf drops mark the thread dirty without resetting backoff (up to every 32 trims until a profitable probe, major GC, or threshold allocation resets it).
  - Returns advised bytes `>= 0`, or `-1` if uninitialized, active/reentrant, holding a taken FFI handle, or OOM. On Win64, returns `-1` if uninitialized or active and `0` when idle.
- **`fork()` on Linux, Android and macOS:**
  - Supported is the standard `fork()`, which runs `pthread_atfork` handlers. The first call into a library registers one
    bracket: a `fork()` waits until no other thread holds a runtime lock, so the child can attach threads, call exports,
    run `pmap`, futures and actors, and shut the library down.
    [`lib_cold_attach_syscall_test.aln`](../tests/multi_target/lib_objects/lib_cold_attach_syscall_test.aln) forks against
    8 threads that attach and detach, during library init and during shutdown.
  - Not supported, because no handler runs: `_Fork()`, `vfork()`, a raw `fork` or `clone` system call, a shared object
    linked with `-nostartfiles` (it has no `__dso_handle`), a static musl link without `-u pthread_atfork`, and Android
    below API level 23. A child made that way must not call the library; `exec` and `_exit` are fine.
  - Let the first call into the library return before another thread forks, for example by calling `<pfx>alien_lib_init()`
    at startup. A `fork()` that is already running its handlers does not see one registered meanwhile.
  - `pthread_atfork` handlers that the application registered before its first call into the library must not call into it.
    They run while the library's locks are held (child and parent handlers run before the library's own).
  - The child keeps the calling thread and its state. Actors, pool workers, node connections and listeners of the parent
    are gone there, and memory owned by the missing threads stays mapped. An init that another thread was running starts
    over on the next call. An `io_uring` handle opened before the fork is closed in the child.
  - A future that another thread was computing never completes in the child. A `fork()` made inside `pmap` or another
    parallel form is not supported.
  - An `--acr --lib` child can call exports, but not ones that need the scheduler: its threads exist only in the parent.
  - Call `<pfx>alien_otel_after_fork()` in the child of an `--otel` library, as before.
  - On Linux the first call also allocates and frees one byte, so that a `malloc` with its own fork handlers (such as
    jemalloc) registers them first and is locked last. The library itself may serve that `malloc` (for example with
    `-Wl,--wrap=malloc`), also when several threads make the first call at once. One gap remains there: musl, Bionic and
    glibc before 2.28 can allocate inside `pthread_atfork` without a lock that stops `fork()`. If that allocation starts
    the library init, a `fork()` by another thread at that moment leaves a child in which library calls hang.
  - A macOS dynamic library stays loaded after its first call, because macOS never removes fork handlers. `dlclose()` then
    has no effect, and a call after `<pfx>alien_lib_shutdown()` starts the library again.
- **Host quiescence & `dlclose` contract:**
  - Before `<pfx>alien_lib_shutdown()` or `dlclose()`, the host **must quiesce** all concurrent calls into the library and join worker threads or call `<pfx>alien_lib_thread_detach()` on every calling thread.
  - `<pfx>alien_lib_shutdown()` returns `-1` (`EBUSY`) if any attached thread remains; otherwise it deletes `pthread_key_t`, unmaps permanent slabs, and destroys Darwin futex mutexes/condvars with zero leaks across `dlopen`/`dlclose` cycles.
  - A successful `<pfx>alien_lib_shutdown()` also unbinds the registry passed to `<pfx>alien_ext_bytes_bind_registry()`. The host may free that registry afterwards, and has to bind one again if it restarts the library.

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
  --minos 16.0 --file exact_core.aln --out-obj build/exact_core_ios.o

build/alien --target aarch64-apple-ios-sim --lib-prefix exact_ \
  --minos 16.0 --file exact_core.aln --out-obj build/exact_core_iossim.o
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

- **`--acr` and `--slices`:** Pass `--acr` to archive a green-actor `--lib` object (headers and modulemaps emit in a companion stock pass with default deployment versions). Pass `--slices macos-arm64` for macOS only, or omit it for all three Apple slices.
- **`--gc-size`:** Accepts decimal bytes or binary suffixes (`16M`, `256M`), normalized and forwarded to `alien` (used for Apple executables; does not resize `--lib` host-thread nurseries).

To generate a SwiftPM package for the ExactMarkdown demo, run the following on an Apple Silicon Mac with the Alien tools and Xcode installed:

```bash
build/alien-run --lib-dir lib tools/scripts/build-xcframework.aln \
  --file tests/multi_target/exact_markdown_poc/exact_md.aln \
  --name ExactMarkdown --lib-prefix exact_ --out build/exact-swift \
  --emit-swift-package build/exact-swift -O2
swift test --package-path build/exact-swift
```

- **Module naming & Swift wrapper:** `--name` sets the Clang module and XCFramework names; `--swift-module` overrides the Swift stem (default `ExactMarkdown` -> `ExactMarkdownSwift` / `ExactMarkdownRuntime`). The wrapper exposes `initialize()`, `threadDetach()`, `shutdown()`, `lastError()`, and throwing `*Checked()` variants.
- **Shutdown testing:** Run `ALIEN_XCTEST_SHUTDOWN=1 swift test --package-path build/exact-swift --filter testRuntimeLifecycle` in a dedicated process to test process-final shutdown.
- **Linux dry-run:** On Linux, `--dry-run` emits `Package.swift`, slice objects, headers, and `xcframework-preview/Info.plist` (archiving via `llvm-ar` if present) without calling `xcodebuild`; finish on macOS using `xcframework-plan.json`.

**Apple platform invariants:**
- **100% public `libSystem` ABI**: Every OS operation lowers through [`src/air/rt/xa_air_rt_pal.aln`](../src/air/rt/xa_air_rt_pal.aln) to public `libSystem` C symbols (`_mmap`, `_pthread_*`, `_clock_gettime`, `_arc4random_buf`, `___error`, etc.). Zero raw `svc #0x80` syscalls and zero private SPIs (futex parking uses a 64-bucket `pthread_mutex_t`/`pthread_cond_t` table).
- **Kqueue ACR on every Apple target**: `--acr` builds the green-actor runtime with the Darwin `kqueue` reactor for `aarch64-apple-darwin` executables and objects and for `aarch64-apple-ios` / `aarch64-apple-ios-sim` library objects (live-verified on macOS 26.6 and the iPhoneOS 27.3 SDK).
- **Strict iOS fail-closed rules**: `aarch64-apple-ios` and `aarch64-apple-ios-sim` reject `!jit`, `!exec`, `--out-elf`, and non-`--lib` builds at compile time (an iOS `--acr` build is always a library object). macOS-only symbols (`_posix_spawn`, `_NSGetExecutablePath`, `MAP_JIT`, `_pthread_jit_write_protect_np`) are never emitted in iOS objects.
- **ARM64 ABI discipline**: Register `x18` (Apple platform register) is strictly reserved and never allocated or clobbered.

### Native macOS Apple Silicon Host Build

On an Apple Silicon Mac (`uname -sm` is `Darwin arm64`), [`Makefile`](../Makefile) builds the entire toolchain as native arm64 Mach-O executables via `xa-compile-air-obj-cli --target aarch64-apple-darwin` and Apple `clang -arch arm64 -mmacosx-version-min=$(MACOS_MINOS) ... -lpthread -lm`. Linux hosts keep the static ELF build unchanged.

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

# Native host checks and the Apple SDK suite with --no-skip (SDKROOT from xcrun)
make test-mt
```

- **`--call` on the Mach-O compiler:**
  - While Linux `build/alien-compiler` dispatches `--call <fn>` in its ELF runtime, macOS appends [`tools/cli/xa_compiler_main.aln`](../tools/cli/xa_compiler_main.aln) as `xa-cli-main`.
  - It accepts `--call`, `--aln-file-arg`, `--aln-manifest`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--out`, `--out-elf`, and `--raw` for every compiler entry point invoked by `Makefile`, `build/alien`, `alien-link`, and `alien-run`.
- **Linking:** `build/alien` uses `$CC` (when vetted) or `cc` with `SDKROOT` from the environment; `--minos` sets `LC_BUILD_VERSION.minos` and `-mmacosx-version-min` (default `14.0`). Builds with no output flag link and run a temporary executable under `--run` or `--acr`.
- **Make variables & caching:**
  - `MACOS_MINOS` (`14.0`), `DARWIN_CC` (`$(CC)`), `DARWIN_LDFLAGS` (`-lpthread -lm`), `DARWIN_COMPILER_OPT` (`-O2`), and `DARWIN_TOOL_OPT` (`-O1`).
  - `DARWIN_ONE_COMPILE=1` with `BOOTSTRAP_OBJ` accepts the compiler after one compile when it turns the source into
    `BOOTSTRAP_OBJ` byte for byte and that object links to the compiler that ran, byte for byte. Otherwise all three
    stages run. The log names the path. The cache keeps such a compiler apart, and only a build with the option uses it.
    CI sets it on branches and pull requests, never on tags; releases do not set it.
  - Default `NO_CACHE=0` uses BSD `stat`, `shasum -a 256`, and a `realpath -m`-free path check (a `[CACHE HIT]` reuses a prior fixed-point build; cold `make bootstrap` never reads the cache, but on macOS it stores its verified compiler so the next `make compiler` hits; `make all` defaults `NO_RENDER=1`).
- **BSD userland & cross-linking:**
  - Without `/proc`, `build/alien` and `build/alien-run` resolve sibling tools from `argv[0]`. Symlink guards allow only root-owned `/tmp -> private/tmp` and `/var -> private/var`; shell helpers auto-select GNU vs BSD flags ([`tests/multi_target/platforms/apple/macos_host_test.aln`](../tests/multi_target/platforms/apple/macos_host_test.aln) verifies them under `bwrap` with [`tests/multi_target/bsd_userland/`](../tests/multi_target/bsd_userland/)).
  - `alien-link` cross-links Linux ELF natively on macOS without GNU coreutils (`--xao-cache`/`--auto-xao` require an explicit Linux target), and also supports `--target aarch64-apple-darwin` (aliases `arm64-darwin`, `macos-arm64`), `--target aarch64-apple-ios` (aliases `arm64-ios`, `arm64-apple-ios`), `--target aarch64-apple-ios-sim` (aliases `arm64-ios-sim`, `arm64-apple-ios-sim`), and `--target x86_64-pc-windows-msvc` (aliases `x86-64-windows`, `x86_64-windows`, `win64`).
    - Under `aarch64-apple-darwin`, `alien-link` caches per-module import metadata plus the topologically
      ordered whole-program `MH_SUBSECTIONS_VIA_SYMBOLS` ARM64 Mach-O `.o` object keyed by compiler snapshot
      SHA-256, target, optimization/typecheck/LSE/fp-contract flags, `-g` / ordered `--debug-prefix-map`
      flags (plus working directory and source paths when `-g` is active), and source hashes
      (`--acr`/`--acr-coop` are rejected); on macOS it links directly with
      `clang -arch arm64 -Wl,-dead_strip` (staging the `.o`, executable, and `dsymutil` `<out>.dSYM` bundle
      inside a private `mkdtemp` directory before publishing under `-g`), while on Linux (or `.a` outputs)
      it writes a deterministic 8-byte aligned Apple/BSD `ar` archive with a `__.SYMDEF SORTED` table of
      contents (preserving all `__DWARF` sections under `-g`) alongside a `<out>.darwin-link.json` link plan
      (`"debug": true|false`).
    - Under `aarch64-apple-ios` and `aarch64-apple-ios-sim`, `alien-link` caches per-module import metadata plus the whole-program `--lib` ARM64 Mach-O `.o` object (supporting `-g` and `--debug-prefix-map` with isolated cache keys and intact `__DWARF` + `LC_BUILD_VERSION`) and writes an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` archive alongside `<out>.ios-link.json` (`"debug": true|false`).
    - Under `x86_64-pc-windows-msvc`, `alien-link` caches per-module import metadata plus the whole-program Win64 COFF `.obj` object (supporting `-g` and `--debug-prefix-map` with all eight discardable `.debug_*` sections intact) and writes a standard COFF `.lib` archive (with `/` linker member TOC) alongside `<out>.win64-link.json` (`"debug": true|false`, including `/debug:dwarf` in `link_cmd` under `-g`).
    - Under Linux ELF64 (`x86_64-linux`, `aarch64-linux`), `alien-link -g` / `--debug-prefix-map` caches whole-program DWARF ELF64 binaries (including `--acr` and `--acr-coop`) and keeps both RW `PT_LOAD` `p_memsz` and the `.bss` `Elf64_Shdr` `sh_size` synchronized whenever `--bss-size >= 180224` extends `.bss` (Apple Silicon and Win64 reject `--acr`/`--acr-coop` with or without `-g`).
    - Use a non-group-writable parent (e.g. mode `0700`) for CLI import bundles on macOS.
  - **All-target `--mod-cache [dir]`:** Passing `--mod-cache [dir]` (or setting `ALIEN_MOD_CACHE=<dir>`)
    enables a private mode-`0700` content-addressed module frontend (per-module import metadata and parsed
    compiler input forms on `--out-obj` builds) and single-output build cache (verified on Linux ELF, Apple
    Silicon Mach-O `.o`, and Wasm32 targets). It keys entries on verified CLI and compiler fingerprints, which are the canonical path with the full kernel stamp by default and SHA-256 digests only under `ALIEN_CACHE_PORTABLE=1`, plus
    exact source byte hashes, and a deny-by-default allowlist of output-affecting flags (including `--opt`
    binary and `--opt-laws` content digests), with key-bound SHA-256 integrity checks, atomic staged writes,
    and bounded pruning.
- **Render & test scope:** `make render-src` uses a private stamp directory, `sh/rand-hex` uses the OS CSPRNG, the BSD env fallback preserves renderer vars without `env -0`, and [`sync-doc-links.aln`](../tools/scripts/sync-doc-links.aln) needs no GNU `sed`/`stat`.
- **Native verification:**
  - `make test-darwin-full` runs a cold bootstrap, checks the byte-for-byte Mach-O fixed point, runs `make render-src` and `make templates-check`, then runs every `build/alien-test` phase, P10-MT1 and P11-MT1. Four checks run at once with separate logs; the timer phases 6 and 17 run alone at the end.
  - The native runner executes the full source audit and portable subsets of the test stages (AIR verification, runtime/optimizer parity, kqueue actors, types, collections, stdlib, macros), reporting Linux-only fixtures as skips. `make test-mt` is the Apple SDK and multi-target smoke gate.
- **Apple disassembly tools:** [`phase2b_apple_test.aln`](../tests/multi_target/platforms/apple/phase2b_apple_test.aln) prefers `llvm-nm`/`llvm-objdump`/`llvm-readobj`, falling back to `xcrun --find` Xcode `nm`/`objdump` (using `objdump -r` when `llvm-readobj` is absent).

### Native Windows x64 Host Build

`alien.exe`, `alien-run.exe`, `alien-fmt.exe` and `alien-compiler.exe` are cross-built on x86-64 Linux.

**Status:** these tools have run only under Wine 11.22, never on Windows. No package is published ([Install Alien](install.md)).

```bash
# COFF objects of the four tools in build/windows-host/obj (about five minutes and 10 GiB of memory)
make windows-host

# Also link them and lay out the installed tree in build/windows-host/alien
make windows-host WINDOWS_HOST_FLAGS="--linker lld-link --lib-path <dir with kernel32.lib> --tag v0.1.0"
```

A complete result is exchanged for an earlier one in a single step, so a failed build keeps the last good one. The earlier one is then deleted. The build does this only if that directory holds exactly the files listed in its `.alien-windows-host` manifest, unchanged; otherwise it stops before compiling anything. Interrupting the build with a signal leaves its private directory `build/.alien-windows.*` behind. Delete it when no build is running; `make clean` also does.

On Windows, link each object with `link.exe /subsystem:console /entry:main /nodefaultlib <tool>.obj kernel32.lib ws2_32.lib bcrypt.lib`. Add `/stack:268435456` for `alien-compiler.obj` and `/stack:16777216` for the others.

```bat
alien.exe --file app.aln --out-obj app.obj
alien.exe --file app.aln --link-exe app.exe -O2
alien.exe --acr --file actors.aln --link-exe actors.exe
alien-run.exe script.aln arg1 arg2
alien-fmt.exe -i script.aln
```

- **Driver:** [`xa_windows_driver.aln`](../tools/cli/xa_windows_driver.aln) resolves imports by the rules of the Linux runner, runs the `alien-compiler.exe` beside it and links if asked. It turns the source, every library directory and the output into full Windows paths first, so `T:app.aln`, `T:\` and paths with `..` mean the same to the module lookup as to Windows. It accepts only `--file`, `--lib-dir`, `-O1`, `-O2`, `--out-obj`, `--link-exe`, `--bin` (stock programs only) and `--acr` or `--runtime acr`. The target is fixed. Usage errors exit with status 2; a failing compiler or linker keeps its own status. Like the Linux runner, `alien-run.exe` refuses a script without `xa-cli-main`.
- **Files:** Sources and objects go to a private temporary directory. The result is built next to its destination and renamed over it at the end, so a failed build leaves the old file alone. Interrupting the driver can leave a `.alien-*` directory behind. The driver refuses to replace a source, an imported module, one of its tools, a directory, a link (even a dangling one) or a device, and to write anywhere inside its own installation.
- **Formatting in place:** `alien-fmt.exe -i` keeps the original as a backup until the new text has its name. If Windows fails half-way, it puts the original back. If that fails too, the error names the `.alien-*` directory with the copies.
- **Linker:** `ALIEN_LINKER` (an absolute path) wins. Otherwise the driver uses `link.exe` from a `PATH` directory that also holds `cl.exe`, then `lld-link.exe`. Relative `PATH` entries are ignored. The linker finds its import libraries through `LIB`, as in an x64 Native Tools prompt.
- **Linking contract:** Programs start at `main` without a C runtime and get an 8 MiB main stack. `--acr` adds `/cetcompat` and `synchronization.lib`; stock programs are never marked CET-compatible.

**What works under Wine:**

- Compiling to a COFF object at `-O1` and `-O2`, linking a console program with `lld-link.exe`, and running a script with its arguments, standard input and exit status.
- Actor programs with `--acr`. The objects of ten actor test programs matched those of the cross compiler at both levels, and three of them were linked with the Windows tools and ran.
- `alien-fmt.exe` with `--check` and `-i`.
- The same output as the cross compiler. The native compiler wrote the same object, byte for byte, as `build/alien --target win64 --no-macro-cache` for every example and tutorial program that both accept, for 1,713 of 2,050 library modules, and for its own driver, runner and formatter.

**What is refused:**

- **Some macros.** The compiler evaluates macros in a bounded interpreter of its own and hands the rest to an in-process sandbox, which Windows does not have. The native compiler stops with `this program uses a macro that the native Windows compiler cannot evaluate`. This affects 336 of the 2,050 library modules. The largest groups import [`crypto_p256`](../lib/secret_mods/crypto_p256.aln) (144), [`html5_ent`](../lib/document_mods/html5_ent.aln) (54) or [`zstd_fse`](../lib/compressors_mods/zstd_fse.aln) (43), directly or not. Cross-compile those programs.
- **Everything else outside the option list above:** libraries, other targets, `-O0`, `-Os`, debug information, `--caps`, the compile cache and daemon, and the formatter self-test.

**How the build stays in step:** [`prepare_windows_host.aln`](../tools/scripts/prepare_windows_host.aln) adapts copies of the shared sources. The Windows files name each shared definition that they replace or rely on, with a digest of its text unless the replacement only raises an error. When such a definition is renamed, edited or defined a second time, in any spelling that the compiler accepts, the build stops and names it. Compare the two versions, then copy the new digest. `--check-sources` runs that same adaptation for the temporary compiler and every tool without compiling or writing anything, and CI runs it as a core gate on every code change, so a stale digest fails there instead of in a Win64 suite much later. Edits tagged `TEMPORARY(win64-readdir)` and `TEMPORARY(win64-pool)` stand in for runtime features and go away with them.

The compiler object is built by a temporary compiler that optimizes 2,048 functions at a time ([`xa_windows_builder.aln`](../tools/cli/xa_windows_builder.aln)), because the whole-module passes exceed the 8 GiB heap limit. The shipped compilers do not contain that code.

[`win64_native_host_test.aln`](../tests/multi_target/platforms/win64_native_host_test.aln) checks the adaptation and, with Wine, the tools. [`win64_host_builder_test.aln`](../tests/multi_target/platforms/win64_host_builder_test.aln) compares programs built in parts with the same programs built whole. [`win64_console_argv_test.aln`](../tests/multi_target/platforms/win64_console_argv_test.aln) runs one console, argument and environment child on Linux and Windows, in both runtimes and at both optimization levels. A Windows launcher gives it raw command lines and exact environment blocks, so the checks cover quoting, UTF-8 input and output, exit codes and a real console. That suite also pins the runtime gaps it found, the largest being that a console is never told its bytes are UTF-8. [`win64_acr_sh_getenv_test.aln`](../tests/multi_target/platforms/win64/win64_acr_sh_getenv_test.aln) covers the environment on its own: `sys-getenv` and `lib/sh` in both runtimes at both optimization levels, with empty, missing, invalid and long values, case folding, and spawned ACR actors. Without Wine or a linker the Windows half is skipped. `--no-skip` and `ALIEN_REQUIRE_WINE=1` always fail the run for it, and `ALIEN_NO_SKIP=1` does too, except that with `CI=true` and no Wine installed, as on hosted Linux runners, the suite can skip even when a linker is there. [`win64_stdlib_parity_test.aln`](../tests/multi_target/platforms/win64_stdlib_parity_test.aln) builds 41 library workloads for Linux and Windows and compares their exit status and output.

**Checking it on Windows:** [`.github/workflows/windows-host.yml`](../.github/workflows/windows-host.yml) runs only when someone starts it or pushes a `win-host-live-*` branch. A Linux job runs `make windows-host`, checks the staged copy against `.alien-windows-host`, and ships the objects with the library and the runner. A Windows job then links the four tools with each of `link.exe` and `lld-link.exe` in turn, and [`win64_host_live.aln`](../tests/multi_target/platforms/win64_host_live.aln) drives them there. It compiles computation, file and environment, and multi-module programs to objects, links each object with both linkers, runs stock and actor programs that the driver linked itself, runs scripts with their arguments and input, and formats line-feed, CRLF and mixed files in directories whose names hold spaces. The suite first checks its own verdicts on children that are known to fail, and it requires an exact pass count. There is no `alien-run.exe --self-test` in it, because the closed driver option set refuses one with status 2; the runner pins that refusal instead.

The [host tools parity suite](../tests/multi_target/toolchain/win64_host_tools_parity_test.aln) runs the four
Windows tools under Wine 11.22 and compares them with the Linux tools. It covers CRLF and LF formatting,
in-place rewrite guards, Unicode paths and arguments, COFF byte parity, diagnostics, script I/O, and native linking.
Run it from the repository root after building the Linux tools.

```bash
make tools
build/alien-run --lib-dir lib --lib-dir tests/multi_target \
  tests/multi_target/toolchain/win64_host_tools_parity_test.aln --no-skip
```

- `ALIEN_WINE` selects Wine (default `wine` on `PATH`). For a wrapper script without `wineserver` beside it,
  the suite uses `WINESERVER` or `wineserver` on `PATH`. It starts and stops its own private Wine prefix.
- `ALIEN_REPO` selects the checkout (default the working directory). `ALIEN_WINDOWS_HOST_DIR` selects the
  installed tree of a local Windows host build (default `build/windows-host/alien` beneath that checkout).
  Before reuse, the suite checks the package manifest, sources, library, compiler, linker, and import libraries.
  If the package is missing or stale, it cross-builds in a temporary directory.
- `ALIEN_LLD_LINK` selects the Linux cross-linker (default `lld-link` on `PATH`). The suite exits 1 if it is set to a
  bare name that is not on `PATH`. `ALIEN_WIN_LIBS` points to
  `kernel32.lib`, `ws2_32.lib` and `bcrypt.lib`. The actor link case also requires `synchronization.lib`.
- `ALIEN_WIN_LLD_LINK` points to the Windows `lld-link.exe` for the run and link cases.
  `ALIEN_WIN_LLD_PATH` supplies any additional `WINEPATH` entries.
- `ALIEN_NO_SKIP=1` has the same effect as `--no-skip`, except that a missing Wine stays a skip with `CI=true`,
  because hosted CI sets both variables and has no Wine. Without strict mode, skipped cases are listed and the
  summary reads `PASSED-WITH-SKIPS` if every executed case passes. The `Z:\var\tmp` cases require a writable
  `/var/tmp` on the root filesystem.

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

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
pub fn add_scaled(a: i64, b: f64) -> f64 { `int->f64`(a) * 10.0 + b }

pub fn greet_len(s: str) -> i64 { len(s) }

export "C" "calc_add_scaled" add_scaled(a: i64, b: f64) -> f64;

export "C" "calc_greet_len" greet_len(s: c_str) -> i64;
```

</details>

Save the C host as [`host.c`](../bench/audio_rt/probe/host.c):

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

- **Exact Markdown PoC ([`exact_md.aln`](../tests/multi_target/exact_markdown_poc/exact_md.aln)):** Compiles one module as a native static/shared C-ABI library and WebAssembly. Its [PoC runner](../tests/multi_target/exact_markdown_poc/run_poc.aln), [differential harness](../tests/multi_target/exact_markdown_poc/diff_harness.aln), [differential fuzzer](../tests/multi_target/exact_markdown_poc/diff_fuzz.aln), [Unicode table generator](../tests/multi_target/exact_markdown_poc/gen_unicode_tables.aln), and [Wasm harness](../tests/multi_target/exact_markdown_poc/wasm_parity.aln) check style JSON, UTF-16 offsets, C-ABI contracts, scaling, and Wasm32 parity in Pure Alien.
- **Multi-target smoke checks (`make test-mt`):** Runs the swarm selftest, seeded multi-target differential oracle, and C-linked nursery and inbound `bool` regressions (reporting missing optional host tools as `[SKIP]`). Set `AARCH64_CC` to a static AArch64 cross-C driver if `aarch64-linux-gnu-gcc` is absent.
- **Test layout:** Suites live in one topic folder each under `tests/multi_target/` (`aarch64`, `codegen`, `ffi`, `freestanding`, `leaf_cabi`, `lib_objects`, `optimizer`, `platforms`, `runtime`, `toolchain`, `wasm32`), and `tests/compiler/` is split the same way. Helpers shared by several folders stay in the parent.
  - A suite that imports a shared helper starts with `#!/usr/bin/env -S alien-run --lib-dir lib --lib-dir tests/multi_target` (or `tests/compiler`), so run it from the repository root. The test runners and Makefile recipes pass the same two `--lib-dir` flags.
  - `tools/scripts/run-mt-ci.aln` runs every executable `*_test.aln` at any depth and fails when it finds none.
  - `--shard I/N` runs one part of them. Linux CI runs four parts in the job `linux-mt-suites`, each exactly once.
  - The leaf C-ABI matrix is split into three suites in `tests/multi_target/leaf_cabi/`. `run-mt-ci.aln` and `alien-runner`, also with `--only`,
    pass each of them only with its own final summary line on stdout, `=== NAME: PASS=n FAIL=0 SKIP=k ===` with n above 0. No line that
    starts, indented or not, with `[PASS`, `[FAIL` or `[SKIP` may follow it, so a note such as `[SKIP-NOTE]` may not either.
    A search with `run-mt-ci.aln` also fails when one of the three files is missing. That applies when the folder that is really searched,
    with symlinks resolved, is that folder, `tests/multi_target`, `tests` or the top of any checkout that has a `leaf_cabi` folder there. A tree
    without that folder is not checked.
  - After its options and a `--` it takes a list of suites and runs only those: `[SECONDSs] SUITE [--ARG ...] ...`. macOS `make test-mt`
    runs its independent suites this way, one per processor (`MT_JOBS=N` changes that), and the rest one after another.
    Listed suite paths must not pass through symlinks, except verified macOS `/tmp` and `/var` OS links. Device and inode
    checks reject two paths to the same file, including hard links and case aliases, before any child starts. They rely on the
    filesystem to report correct numbers, and a number 0 is an error of its own. The list form requires GNU `timeout` or
    `gtimeout` in `/usr/bin`, `/bin`, `/usr/local/bin`, `~/.local/bin` or an absolute PATH folder; on a Mac, run
    `brew install coreutils`. A tool that other users or a shared group can replace is not used (the macOS admin group is
    allowed), which also rules out a Nix store that its build group can write to. Without a usable tool the runner says so and
    refuses to start a suite, rather than running without its time limit.
- **Swarm runner ([`mt-swarm.aln`](../tools/scripts/mt-swarm.aln)):** Runs repeatable fuzz and performance checks via `selftest`, `run-once`, or `start`/`status`/`report`/`stop`.
- **Mobile ML E2E ([`tests/multi_target/platforms/android/mobile_ml_e2e_test.aln`](../tests/multi_target/platforms/android/mobile_ml_e2e_test.aln)):** Verifies [`ext/ml/rt_neon_ops.h`](../ext/ml/rt_neon_ops.h) (FP32, Q8_0/Q4_G32 SDOT, 2-layer Llama decode) and [`mobile_ml_sampler.aln`](../tests/multi_target/fixtures/mobile_ml_sampler.aln) across host native, 16 KiB-aligned Android `.aar`/NDK (`sdot` audit + `qemu-aarch64` when `ANDROID_NDK_HOME` is set), and Apple XCFramework + SwiftPM.
- **Sampler regression ([`tests/multi_target/platforms/android/mobile_ml_sampler_regress_test.aln`](../tests/multi_target/platforms/android/mobile_ml_sampler_regress_test.aln)):**
  - Links the sampler `--lib` object into a C harness verifying `ml_sample_argmax` compares logits unscaled (no `1/temp` overflow/underflow ties), skips NaNs (returning `-1` if all NaN), and passes `mobile_ml_run_parity()` from any thread.
  - Calls `alien_lib_shutdown()` once at exit and re-runs under ASan, UBSan, and LSan when `$ALIEN_CLANG_BIN`/`clang`/`cc` supports `-fsanitize=address,undefined`.

### WebAssembly calls and function names

Wasm direct calls pass typed scalar operands and native stack results for fixed multi-value functions with explicit returns (including IPA return-SROA clones), while closure thunks and tail forwarding keep the multi-value convention and `export-c` signatures stay unchanged.

The emitter ([`src/be/wasm/xa_be_wasm_diet.aln`](../src/be/wasm/xa_be_wasm_diet.aln),
[`src/be/wasm/xa_be_wasm_vec.aln`](../src/be/wasm/xa_be_wasm_vec.aln),
[`src/be/wasm/xa_be_wasm_media_leaf.aln`](../src/be/wasm/xa_be_wasm_media_leaf.aln),
[`src/be/wasm/xa_be_wasm_cfg.aln`](../src/be/wasm/xa_be_wasm_cfg.aln)) performs automatic AIR-level user
shaking (disable with `--no-shake` for unshaken closure audits), deferred thunk slot pruning, flow-sensitive
string-print and `str` specialization (rewriting all-string `print`/`print-err` calls to non-allocating
helpers, string `str` calls to identity moves, and fixnum/guarded-fixnum `str` calls to
`rt_b_number_to_string`, shrinking `hello.wasm` to `3,568 B` raw / `1,962 B` gzipped under
`--wasm-compact --wasm-strip --wasm-no-eh`), compact zero-formatter `rt_err_vsz` and subtype-pruned
`rt_err_i64_msg` error reporting, and single-pass pre-lowering closed-world runtime shaking (deriving BigInt
and `f64` needs from shaken constructors and recursive quote scans, omitting unreferenced runtime/user
functions, unused signatures, and dead `xa_exports_table` entries, and using a compact single-threaded
interner/HAMT and lazy BSS CRC32C). Eligible quoted cons-cell DAGs (`>= 16` cons cells) pack into an
8-byte/cell hash-consed table (`xqp_all`) unpacked at startup into zero-file-byte GC-scanned static cells
(`xa_qs_cells`) with zero nursery allocations, while eager quotes (large quoted vectors and deeply nested
literals) size the startup shadow frame dynamically with no 256-slot cap. The emitter outputs a `name`
custom section by default (omit with `--wasm-strip`) and accepts `-g` / `--debug-info` (including with
`--wasm-compact`) to emit DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`,
`.debug_str`) with 32-bit `Code`-section-relative PCs, statement-level lines, and zero `Code`-section byte
drift (see [docs/debug-info.md](debug-info.md)).

### WebAssembly Structured Control Flow & Loop Tightening

The Wasm32 backend lowers reducible CFGs (`src/be/wasm/xa_be_wasm_cfg.aln`) directly to native structured WebAssembly control flow without a `$pc` local or `br_table` loop dispatcher:

- **Loop-Contiguous RPO & Nested Loops:** Computes exact dominators and natural loop bodies, orders every natural loop contiguously in reverse post-order, and wraps arbitrarily nested single-header loops in native Wasm `loop` / `block` / `br` / `br_if` scopes. Single-predecessor 1-block acyclic diamonds inline directly into Wasm `if` / `end` with zero taken branches on the fallthrough path. Irreducible CFGs and catch-handler functions fail closed to the `$pc` `br_table` dispatcher.
- **Loop Bounds-Check & Spill Tightening:** Forward-meet redundant bounds-check elimination (covering both
  fixed-offset `l.load`/`l.store` and indexed `l.loadx`/`l.storex` read-modify-write accesses) and pure
  intra-block same-base load-span coalescing preserve full recoverable `rt_wasm_oob_trap` memory safety
  while dropping duplicate checks, folding `0..4096` offsets directly into Wasm `i32` memargs, and
  cancelling redundant `i64.extend_i32_{s,u}` + `i32.wrap_i64` round-trips. Inside non-compact hot loops,
  linear-memory bounds checks inline biased checks using a hoisted `$lim8` local (refreshed after any
  memory-growing call), `rt_w1d_vec_writable` / `rt_w1d_in_nursery` probes inline directly against fixed
  thread-context slots, proven fixnums (`(fix)` / `l.fix.word`) skip GC shadow slots, and cold-block
  safepoints no longer evict hot loop pointers to shadow-stack memory.
- [`tests/multi_target/wasm32/p3_wasm_cfg_loop_test.aln`](../tests/multi_target/wasm32/p3_wasm_cfg_loop_test.aln) and
  [`tests/multi_target/wasm32/p4_wasm_quotes_dwarf_test.aln`](../tests/multi_target/wasm32/p4_wasm_quotes_dwarf_test.aln)
  verify structured CFG emission (zero `br_table` on reducible loops and `bench_kernels.wasm`), irreducible
  CFG fallback, GC/OOB/arena/shared-vector safety across target flag combinations, closed-world formatter
  diet, 8B/cell static-quote DAGs, dynamic startup shadow slots, and `-g` DWARF v4 custom sections in Node,
  Bun, and `llvm-dwarfdump --verify`.

### WebAssembly Freestanding & Embedded Output Flags

All eleven `--wasm-*` flags (along with `--freestanding` and `--gc-max-heap`) are opt-in and off by default (default `.wasm` output is byte-identical):

- `--wasm-no-eh`: Omits tag section 13 and Wasm EH ops, using error-flag unwinding for catchable `xa-try` while trapping with `unreachable` on uncaught errors (recording `alien_last_error`).
  - If a host `extern-c` import throws across the boundary under `--wasm-no-eh`, call `alien_wasm_reset()` at top level before reusing the instance.
- `--wasm-no-simd`: Emits zero `v128` types and zero `0xFD` SIMD opcodes (runtime 128-bit moves scalarize to `i64` pairs, loops stay scalar, and any remaining vector op or `v128` local/param/result fails the build).
- `--wasm-no-tail-call`: Emits `call` + `return` / `call_indirect` + `return` instead of `return_call` (`0x12`) / `return_call_indirect` (`0x13`). Self tail loops remain constant-stack loops; cross-function tail-call chains use the host stack.
- `--wasm-compact`: Shrinks the runtime footprint to a 192 KiB shadow stack, 4 KiB output buffer, 64 KiB FFI arena, and 64 KiB default nursery (explicit `--gc-size` still overrides).
- `--wasm-strip`: Omits the custom `name` section.
- `--wasm-min-pages <N>`: Sets the initial linear memory floor to `max(image pages, N)` in 64 KiB pages (`1..65536`, default `min(128, max-pages)`).
- `--wasm-max-pages <N>`:
  - Sets the certified linear memory maximum in 64 KiB pages (`1..65536`, default `4096` = 256 MiB; e.g. `32768` = 2 GiB, `65536` = 4 GiB), requiring `min-pages <= max-pages` and room for the static image, `--gc-size` nursery, and 132 KiB symbol table.
  - Above `32768` pages, exported `i32` pointers (`alien_wasm_alloc`, `alien_last_error`, `export-c` `c-ptr`) `>= 2 GiB` arrive as signed negative ints in JS: normalize with `const uptr = ptr >>> 0;` and test `uptr === 0`.
- `--wasm-import-memory`:
  - `wasm32-web` only; imports non-shared `env.memory` with certified `(init-pages, max-pages)` limits and omits section 5. Rejected on `wasm32-wasi`, native targets, or alongside an `extern-c` named `memory`.
  - Host precondition: imported `WebAssembly.Memory` must be freshly zero-initialized and owned exclusively by one instance.
  - Memory ownership: linear memory (including pre-sized imported memory and pages added via host `memory.grow(...)`) is managed by Alien's heap and FFI allocators. Hosts that need persistent buffers alongside running Alien code must allocate them with `alien_wasm_alloc` / `alien_wasm_free` (the non-moving FFI arena).
- `--wasm-minimal-abi`:
  - `wasm32 --lib` only; requires `--wasm-no-eh` (or `--wasm-embedded`). Exports strictly `memory` plus user `(export-c ...)` functions, omitting the 15 `alien_*` ABI-v1 host helper exports, `$g_leaf_err`, and the static overflow diagnostic string (`0` globals, `0` data segments on pure-scalar 1-page MCU modules: `166-366 B` per-kernel / `282-789 B` full-kit raw at `-Os`).
  - Preserves 100% 61-bit signed and 60-bit unsigned overflow trap safety (`unreachable`) and automatic lazy runtime initialization on allocating modules.
  - Fails closed if `--lib` or `--wasm-no-eh` is omitted, if the module declares `extern-c` host imports (requiring `alien_wasm_reset()`), or if a non-WASI module writes to stdout/stderr (`print`/`write-stdout`, requiring `alien_out_ptr`/`alien_out_len`/`alien_out_reset`).
- `--wasm-reloc`:
  - `wasm32-unknown-unknown --lib --wasm-embedded --out-obj <path.o>` only; emits a standard LLVM WebAssembly Object File Linking v2 relocatable `.o` directly linkable with C11 `.o` files via `wasm-ld`.
  - Imports `env.__linear_memory` (and `env.__indirect_function_table` when needed), omits Memory/Export
    sections, emits a custom `linking` v2 section (`WASM_SYMBOL_TABLE` marking `export-c` functions
    `WASM_SYM_EXPORTED`, internal helpers `WASM_SYM_BINDING_LOCAL`, and `extern-c` imports
    `WASM_SYM_UNDEFINED`, plus 16-byte-aligned `WASM_SEGMENT_INFO` when static data is present), a custom
    `reloc.CODE` section with 5-byte padded LEB128 relocations (`R_WASM_FUNCTION_INDEX_LEB`,
    `R_WASM_MEMORY_ADDR_SLEB`, `R_WASM_TYPE_INDEX_LEB`, `R_WASM_TABLE_INDEX_SLEB`,
    `R_WASM_TABLE_NUMBER_LEB`), and a custom `reloc.DATA` section (`R_WASM_MEMORY_ADDR_I32`,
    `R_WASM_TABLE_INDEX_I32`) when static data contains pointer or table-slot cells.
  - Supports strictly zero-global, zero-GC leaf modules with bidirectional C11 <-> Alien calls (`export-c` +
    `extern-c` with `i32`/`u32`/`i64`/`u64`/`f32`/`f64`/`c-ptr`/`void` returns, unboxed `f64`/`f32`;
    note `extern-c` `i64`/`u64` returns use 61-bit signed fixnums and trap on overflow) and shared
    linear-memory `c-ptr` FFI loads/stores; fails closed without `--lib`/`--wasm-embedded`, on
    `wasm32-wasi`, with `--wasm-import-memory`/`--wasm-minimal-abi`/`-g`, on stdout/stderr print I/O, on
    GC-allocating modules, or on unrelocated constant linear-memory addresses (the 4-bit provenance lattice
    models all single-operation integer/float constant annihilators and open-world `call_indirect` targets
    while preserving dynamic addresses with small non-negative bitmasks `< 4096`, whereas relational
    self-cancellation such as `x - x` and multi-step value-range collapse remain out of scope by design).
- `--wasm-embedded`: Enables the six embedded flags above with `--wasm-min-pages 1`, targeting baseline Wasm
  runtimes that do not implement the exception-handling, SIMD128, or tail-call proposals. On proven
  zero-allocation, zero-GC, zero-memory pure-scalar `--lib` modules, the Wasm32 dead-runtime shaker drops
  the GC/symtab/BigInt/float stack, `__wasm_rt_init`, `rt_wasm_reset_state`, and 8 dead globals while
  preserving all 15 ABI-v1 runtime exports (`alien_abi_version() == 1`), inline 61-bit fixnum scalar
  marshaling, and a **1-page (`64 KiB` RAM)** MCU layout (`840-1,347 B` raw at `-Os` / `1,003-2,277 B` raw
  at `-O2`, `1` global, `--wasm-max-pages 1`, zero nursery growth on `alien_lib_init()`; add
  `--wasm-minimal-abi` at `-Os` for `282-789 B` full-kit / `166-366 B` per-kernel with `0` globals and `0`
  data segments).
  - Passing the exact unstripped 5-flag preset (`--wasm-min-pages 1 --wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-compact`) activates the same embedded runtime profile (16 KiB default nursery, compact TC/stack, lazy FFI arena) while retaining the custom `name` section.
  - To keep standard stack or GC sizing with those flags, pass explicit `--wasm-stack-size <KiB>` or `--gc-size <bytes>` (or set `--wasm-min-pages 2`).
- `--freestanding`: Opt-in zero-GC, zero-libc, `0`-undefined-symbol dead-GC shaking for native ELF64 and
  Mach-O64 `--lib --out-obj` (`x86-64-linux`, `x86-64-linux-android`, `aarch64-linux`,
  `aarch64-linux-android`, `aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`).
  Proves fail-closed that all `export-c` roots and transitive callees are zero-GC and zero-TC (rejecting
  heap allocation, `c-str`/`c-bytes` FFI, `extern-c` imports, `xa-try`, IO, mutable globals, and non-trivial
  top-level init). Pure-scalar modules emit a single-load linearizable atomic `rt_lib_fs_guard` fast path
  plus freestanding lifecycle exports (`966 to 2,782 B` x86-64 `.text`, `916 to 2,164 B` AArch64 `.text`,
  `nm -u == 0`, directly linkable with `clang -nostdlib -static`). Modules exporting `c-ptr`, `u64`,
  full-64-bit `int`-typed `i64`, `f32`, `f64`, C struct-by-value `(c-struct [Name] (field type) ...)`, or
  stack-passed (`>6` GPR / `>8` FP) signatures (without non-zero `:on-error` lifecycle sentinels), or
  calling zero-GC `ffi-*` / FP16 / IEEE-754 bit-cast helpers emit zero-lifecycle directly callable leaf
  trampolines (with `--emit-header` omitting the absent lifecycle declarations and `alien_last_error()`
  notes and emitting deduplicated C11 `typedef struct` declarations), strict tag/range return checks
  (`ud2`/`brk #0` trap sinks), 16-byte `-O2` alignment, and mandatory post-codegen MIR audits (zero
  `%gs:`/syscall/TC/`x28` instructions). Freestanding exports accept `0..16` total parameters (`>6` SysV
  GPR, `>8` AAPCS64 GPR, `>8` FP on both targets, including internal and self-recursive callers via a
  zero-TC `fs-stack` Tier-2 ABI with `O(1)` self-recursion; mutual tailcall cycles involving a stack-arg
  function are rejected fail-closed identically across `-O1`/`-O2`/`-Os`). C struct-by-value parameters and
  returns (`(c-struct ["Name"] (field ty) ...)` with
  `i8`/`u8`/`bool`/`i16`/`u16`/`i32`/`u32`/`i64`/`u64`/`f32`/`f64`/`c-ptr` fields, exact C11 natural
  alignment and tail padding; Alien targets receive each struct param as a `c-ptr` and, for struct returns,
  a leading zeroed `out` `c-ptr`) implement exact SysV AMD64 eightbyte classification (`<=16B` GPR/XMM/mixed
  with atomic stack spill, `>16B` hidden `sret` in `rdi`/`rax` and stack params) and AAPCS64 HFA (`1..4`
  homogeneous `f32`/`f64` fields in `s0..s3`/`d0..d3`), `<=16B` GPR composite (`x0..x1`), and `>16B` `x8`
  `sret` + indirect pointer params. Freestanding IEEE-754 helpers lower `f64->bits` and `bits->f64` directly
  to unboxed `l.bitcast` (`movq`/`fmov`) preserving all 64-bit patterns (`-0.0`, subnormals, `+/-Inf`,
  sNaN/qNaN) with zero allocation, `f64->int` to exact range-checked `cvttsd2si`/`fcvtzs` (returning full
  64-bit `i64` including `INT64_MIN` and trapping on NaN/`+/-Inf`/out-of-range), and x86-64
  `f64-floor`/`f64-ceil`/`f64-trunc` to zero-TC SSE2-portable bit-exact `rt_fs_f64_round` (matching AArch64
  hardware `frint{m,p,z}` bit for bit with `0` `UND`; `f64-fma` remains AArch64 hardware-only in
  freestanding). Supported freestanding FFI operations are `ffi-read-u8`, `ffi-read-u16`, `ffi-read-i32`,
  `ffi-read-u32`, `ffi-read-u32-be`, `ffi-read-i64-fx`, `ffi-read-i64`, `ffi-read-u64`, `ffi-read-u64-be`,
  `ffi-read-ptr`, `ffi-read-f32`, `ffi-read-f64`, `ffi-write-u8`, `ffi-write-u16`, `ffi-write-i32`,
  `ffi-write-u32-be`, `ffi-write-i64`, `ffi-write-u64`, `ffi-write-u64-be`, `ffi-write-ptr`,
  `ffi-write-f32`, `ffi-write-f64`, `ffi-ptr-null?`, `ffi-null-ptr`, `ffi-ptr-add`, `ffi-memcpy`,
  `ffi-memmove`, `ffi-memset`, `ffi-memeq`, `ffi-copy-at`, `ffi-find-byte`, `ffi-f64-dot-ptr`, `ffi-crc32`,
  and `ffi-crc32c`. Closed-world raw 64-bit `c-ptr`/`u64` unboxing runs unbounded `ffi-ptr-add` loops on
  full 64-bit / Android TBI `>= 2^60` pointers with zero scratch when the pointer flow has non-conflicting
  `c-ptr`/`u64` export signatures and only supported pointer/FFI operations; conflicting duplicate
  `export-c` signatures, boxed-tag predicates (`fixnump`), or passing a non-`c-ptr` value into a shared
  pointer helper keeps that helper's parameter boxed for all callers and falls back safely to boxed `val`
  using a 32-slot (1,024-byte) per-call stack scratch area that fails closed with a trap if more than 32
  distinct `>= 2^60` boxed pointers are allocated in one call.
- `--gc-max-heap <bytes>` / `ALIEN_MAX_HEAP=<bytes>`: Opt-in hard old-gen heap ceiling (`1..4294967296` bytes) for standalone native x86-64 and AArch64 ELF executables (not `--lib` shared libraries), baked in at compile time (`--gc-max-heap`) or overridden at runtime via `ALIEN_MAX_HEAP` (`ALIEN_MAX_HEAP=0` explicitly unlocks uncapped mode). Win64 programs honor `ALIEN_MAX_HEAP` too. Exceeding the cap raises a recoverable `Out of memory` error.

### WebAssembly Diagnostics, `xa-try`, and GC Telemetry Exports

- **Catchable `xa-try` (`!try`):** Supported on Wasm32 in both default Wasm EH mode (`try`/`catch`/`catch_all`) and `--wasm-no-eh` / `--wasm-embedded` mode (error-flag unwinding, zero Wasm EH opcodes). Non-`!try` modules shake `rt_b_xa_try`, `rt_wasm_try_msg`, and `xa-try` strings completely (`0 B`).
- **`<pfx>alien_gc_stats(out_ptr: i32) -> i32`:** Exported on heap-using `--lib` Wasm32 modules (omitted on standalone non-`--lib` and zero-GC MCU modules). Bounds-checks `[out_ptr, out_ptr + 40)` against `[4096, memory.size * 65536)`, returning `-1` on out-of-range pointers and `0` on success.
  - Writes five little-endian `i64` fields (40 bytes total): `bytes_alloc` (`+0`), `bytes_live` (`+8`), `bytes_peak` (`+16`, monotonic `>= bytes_live`), `minor_cnt` (`+24`), and `major_cnt` (`+32`).
  - Inside `with-arena`, in-arena nursery allocations count toward `bytes_alloc` and `bytes_live` (clamped at `0` only if `$hp` is outside nursery bounds); clean arena-exit rewinds free them without GC, so `bytes_peak` tracks GC-cycle peaks and live `alien_gc_stats` samples (not unsampled arena peaks).
- **`<pfx>alien_last_error() -> i32`:** Returns a linear-memory pointer to the NUL-terminated UTF-8 diagnostic string (or `0` when clear). Fatal user `(error ...)` messages omit the trailing newline (e.g. `"LispError: x"`), built-in runtime traps retain theirs, and `print-err` routes separately from `alien_last_error()`.

[`tests/multi_target/wasm32/wasm32_embedded_test.aln`](../tests/multi_target/wasm32/wasm32_embedded_test.aln) decodes
emitted modules instruction by instruction and verifies every variant in Node and Bun;
[`tests/multi_target/wasm32/wasm_embedded_example_test.aln`](../tests/multi_target/wasm32/wasm_embedded_example_test.aln),
[`tests/multi_target/wasm32/embedded_maturity_security_test.aln`](../tests/multi_target/wasm32/embedded_maturity_security_test.aln),
[`tests/multi_target/embedded_bench_wasm_test.aln`](../tests/multi_target/embedded_bench_wasm_test.aln) (the Wasm32
benchmark's own checks), and
[`tests/multi_target/freestanding/freestanding_lib_and_air_opt_test.aln`](../tests/multi_target/freestanding/freestanding_lib_and_air_opt_test.aln)
verify the 4-module zero-drift embedded safety-critical kit
([`examples/wasm_embedded/`](../examples/wasm_embedded/README.md)), 1-page (`64 KiB`) Wasm32 execution,
bare-metal `-nostdlib -static` freestanding x86-64 and AArch64 (`qemu-aarch64`) execution with `0` undefined
symbols, hostile 64-bit boundary fuzzing, and hard heap-cap OOM enforcement.

### Embedded Safety-Critical Reference Kit, Benchmarks & Zero-Drift Lean 4 Proofs (`make verify-interlock`)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-native-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-native-light.svg"><img src="assets/bench/embedded/embedded-native-light.svg" alt="Alien Freestanding Native x86-64 Throughput vs Clang and Rust" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/embedded/embedded-wasm-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/embedded/embedded-wasm-light.svg"><img src="assets/bench/embedded/embedded-wasm-light.svg" alt="Alien Wasm32 Embedded 1-Page MCU and V8 Throughput vs Clang" width="390"></picture>
</p>

- **4-module single-source reference kit**
  ([`examples/wasm_embedded/`](../examples/wasm_embedded/README.md)):
  [`dsp_signal.aln`](../examples/wasm_embedded/dsp_signal.aln), `interlock_fsm.aln`,
  [`crc8_frame.aln`](../examples/wasm_embedded/crc8_frame.aln), and
  [`power_budget.aln`](../examples/wasm_embedded/power_budget.aln) compile cleanly to 1-page (`64 KiB` RAM)
  freestanding zero-GC Wasm32 (`--wasm-embedded --wasm-max-pages 1 --verify-ir`: `840-1,347 B` raw at `-Os`
  / `1,003-2,277 B` at `-O2` with full 15-export ABI v1; or `282-789 B` full-kit / `166-366 B` per-kernel
  with `-Os --wasm-minimal-abi`, `0` globals, `0` data, `0` imports, no EH tag) as well as zero-libc
  freestanding native x86-64 (`966 to 2,766 B` `.text`, `0` undefs) and AArch64 (`916 to 2,164 B` `.text`,
  `0` undefs) C-ABI `--lib --freestanding` objects.
- **Native & Wasm32 benchmarks** ([`bench/embedded/README.md`](../bench/embedded/README.md), [`bench/embedded/results.json`](../bench/embedded/results.json)):
  - **x86-64 `--lib --freestanding -O2` (`4/4 #1`, 7 rotated rounds):** Alien leads both `clang 23.1.3 -O3` and `rustc 1.99.1 no_std -O3` on all 4 kernels (`dsp_ring_fold` `1.08x`/`1.08x`, `interlock_step` `1.15x`/`1.16x`, `crc8_pack_verify` `1.14x`/`1.13x`, `power_duty_admit` `1.04x`/`1.36x`).
  - **Wasm32 V8 (`Node.js v24.19.0`, 7 rotated rounds, `3/4 #1` + `1` measured 61-bit/ABI guard ceiling):**
    Both `-O2` and 1-page `--wasm-embedded` beat `clang 23.1.3 wasm32 -O3`/`-Oz` on `wasm_dsp_ring_fold`
    (`1.30x`/`1.53x`), `wasm_crc8_pack_verify` (`1.26x`/`1.32x`), and `wasm_interlock_step` (`-O2`
    `1.08x`/`1.09x`; 1-page `1.08x`/`1.10x`). On `wasm_power_duty_admit` (`-O2` `10.5 ms`, `0.97x` `-O3`
    `10.2 ms`, `0.96x` `-Oz` `10.1 ms`, `+0.33/+0.44 ns/pair`; 1-page `10.5 ms`, `+0.27/+0.38 ns/pair`), V8
    TurboFan compiles Alien's pair to `47 + 50 = 97` x86-64 instructions (5x 61-bit fixnum range checks +
    `$g_leaf_err` ABI guard + cold trap blocks) vs Clang `-O3`'s `30 + 25 = 55` unchecked instructions.
    On matched 1-page MCU footprints (`-Os --wasm-embedded --wasm-minimal-abi --wasm-max-pages 1`, `0`
    globals, `0` data, 100% 61-bit overflow traps), Alien beats Clang `-O3` on 3/4 per-kernel and 3/4
    full-kit modules and beats Clang `-Oz` on `interlock_fsm` (`310 B` / `228 B` gz9 vs `391 B` / `241 B`
    gz9; `dsp_signal` `166 B` vs `-O3` `273 B` / `-Oz` `134 B`, `power_budget` `225 B` vs `204 B`,
    `crc8_frame` `366 B` vs `-O3` `1,286 B` / `-Oz` `284 B`; full-kit `282-789 B` vs `-O3` `284-1,584 B` /
    `-Oz` `209-726 B`; ABI-v1 `-Os` `840-1,347 B`); remaining `-Oz` gap on `crc8_frame` and full-kit modules
    remains **Active WIP**.
- **Zero-drift Lean 4 proofs across all 4 modules** (`make verify-interlock`):
  `build/alien-lean --typed --import-prelude` extracts 3 of the 4 modules directly from
  `examples/wasm_embedded/*.aln` --
  [`DspSignalExtracted.lean`](../bench/verify/interlock/DspSignalExtracted.lean) (`dsp-ema-step`,
  `dsp-clamp`), [`InterlockExtracted.lean`](../bench/verify/interlock/InterlockExtracted.lean)
  (`interlock-pack`, `interlock-step`, `interlock-is-safe`), and
  [`Crc8FrameExtracted.lean`](../bench/verify/interlock/Crc8FrameExtracted.lean) (`crc8-byte`, `crc8-hdr24`,
  `frame-pack-hdr`, `frame-verify-hdr`, `replay-window-accept`) -- with 6 generated `AlienNative` AVal bridges
  and 11 kernel-checked native `Int64`-to-`Int` bridge theorems in
  [`bench/verify/interlock/EmbeddedKitNativeBridges.lean`](../bench/verify/interlock/EmbeddedKitNativeBridges.lean).
  [`PowerBudgetExtracted.lean`](../bench/verify/interlock/PowerBudgetExtracted.lean) (`power-clamp`,
  `power-ewma-step`, `power-duty-limit`, `power-budget-admit`) remains on legacy `build/alien-lean --import-prelude --untyped`
  extraction pending an emitter fix for the generated `power_duty_limit` bridge.
  Together with [`bench/verify/interlock/EmbeddedKitProofs.lean`](../bench/verify/interlock/EmbeddedKitProofs.lean)
  and [`bench/verify/interlock/InterlockFsm.lean`](../bench/verify/interlock/InterlockFsm.lean), the interlock
  suite proves 41 public safety and bridge theorems (including universal 32-bit frame single-bit flip detection and
  in-window anti-replay iff soundness/completeness for 32-bit masks; `-DwarningAsError=true` on every module,
  audited via `bench/verify/run_verify.aln --verify-acr-file`, `0 sorry`, strict standard kernel axioms only)
  alongside a SHA-256 fail-closed ELF tamper check and 54/54 killed source-mutation tests.

### WebAssembly SIMD128 Auto-Vectorization

`-O2` auto-vectorizes on both `wasm32` targets identically to x86-64 and AArch64: every AIR `v.*` op lowers to WebAssembly SIMD128 (`v128`, `0xFD` prefix) with 2x128-bit legalization, paired `offset=16` bounds-check fusion, and native 2-block loops running on Node/V8, Bun/JSC, and browsers.

- Results are bit-identical to `-O1` and native targets including NaN payloads and signed zeros (`v.min`/`v.max` use `pmin`/`pmax` with swapped operands; see [AIR: Backend Kits](air.md#11-backend-kits)).
- SIMD loads/stores fold positive offsets up to 4,096 bytes while keeping Alien bounds errors recoverable; horizontal reductions preserve lane order and wide `f32` intermediates.
- [`tests/compiler/simd/p11_autovec_v4_wasm_simd_test.aln`](../tests/compiler/simd/p11_autovec_v4_wasm_simd_test.aln) checks `-O1 == -O2` on `wasm32-wasi` and `wasm32-unknown-unknown` under Node and Bun, verifies emitted SIMD128 opcodes lane by lane, and prints `-O1` vs `-O2` wall times.

### Direct Native ARM64 AOT Mobile & `wasm32-web` Interactive Demos

- **Direct Native ARM64 AOT Mobile Mach-O / ELF64:** [`lib/touch/aot_arm64.aln`](../lib/touch/aot_arm64.aln)
  and [`examples/touch/touch_cli.aln`](../examples/touch/touch_cli.aln)
  (`build --target ios-arm64|ios-sim|android-arm64 --profile legacy|wave3|ui-v1 --direct-arm64`) emit
  standalone AArch64 Mach-O (`arm64-apple-ios17.0` `PLATFORM_IOS=2` and `arm64-apple-ios17.0-simulator`
  `PLATFORM_IOSSIMULATOR=7`) and ELF64 (`aarch64-linux-android29`) objects directly from AlienTouch apps
  without a C compiler.
- **`wasm32-web` Interactive Demos:**
  - **AlienOS Microkernel Demo** ([`examples/alien_os/`](../examples/alien_os/README.md)): compiles the capability microkernel via `--target wasm32-web -O2 --out-obj` ([`examples/alien_os/build_os_wasm.aln`](../examples/alien_os/build_os_wasm.aln)) into a browser/Node demo ([`examples/alien_os/test_os_wasm.aln`](../examples/alien_os/test_os_wasm.aln)).
  - **AlienPic Cross-Platform UI & Web Playground** ([`examples/touch/alienpic.aln`](../examples/touch/alienpic.aln), [Alien-UI Design](designs/touch/alien-ui-design.md)): runs the single-source AlienPic app natively on iOS UIKit, Android Views, and in the browser via `wasm32-web` (`AMBP v1` DOM host).
