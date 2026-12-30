# Freestanding Windows x64 Typed Alien-S (`.als`) to COFF Object Emission

Status: Phase W1 is implemented. Phases W2 and W3 and the native Windows CI gate (Section 9.3) are not.

## 1. At a Glance

- **Goal:** extend Alien's freestanding Typed Alien-S (`--alien-s` / `.als`) compiler, x86-64 backend, PE/COFF object
  emitter, and independent verifier (`alien-ir-verify`) to emit verified, zero-GC Windows x64 COFF relocatable objects
  (`--target x86-64-pc-windows-msvc --out-obj <path.obj>`).
- **Direct unlock:** retires the Windows-only C code across the 10 Windows-gated files (`2,698` physical lines) in
  `ext/audio_rt/` listed in
  [`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md#123-audio) Section 12.3
  (`adsp_fifo`, `adsp_gate`, `adsp_swap_rack`, `adsp_clap_adapter`, and `adsp_wasapi`) once native `windows-latest` CI parity passes, while retaining shared cross-platform headers until
  Phase W3 and Android/Apple consumers migrate, and gives every future Windows C-ABI / plugin / native-driver leaf a
  pure `.als` path.
- **Architecture:** compile `.als` leaves directly to native **Win64 MS-ABI** machine code (positional
  `RCX/RDX/R8/R9` + `XMM0..XMM3` slots, 32-byte caller home space, pre-allocated outgoing stack-argument area,
  constant-`RSP` frames including `:align 32|64` locals, callee-saved `RBX/RBP/RDI/RSI/R12..R15` + `XMM6..XMM15`,
  single-pass pre-MIR 4 KiB stack probes with required private `xa_fs_chkstk` fallback, canonical Win64 v1
  `.pdata`/`.xdata` SEH unwind metadata, and `/CETCOMPAT`-safe call/return discipline) inside a new Stage-0
  freestanding COFF writer (`src/obj/xa_obj_fs_coff.aln`, proposed) reusing
  [`src/obj/xa_obj_coff.aln`](../../../src/obj/xa_obj_coff.aln).
- **Zero-regression isolation:** `+0 B` on [`examples/hello_pure.aln`](../../../examples/hello_pure.aln), zero emitted
  object-byte drift on stock Windows COFF (`win64_coff_test.aln`), zero emitted object-byte drift on Win64 ACR
  (`win64_acr_coff_test.aln`), zero byte drift on all ELF64/Mach-O64/Wasm32 freestanding outputs, and zero `_WIN32` C
  fallback deletions until native `windows-latest` CI passes under both `link.exe` (MSVC) and `lld-link`.

## 2. Problem Statement, Scope, and Non-Goals

### 2.1 Why This Design Exists

Typed Alien-S ([`docs/alien-s.md`](../../alien-s.md)) currently compiles `.als` / `--alien-s` modules to relocatable
object files on Linux x86-64/AArch64 ELF64, Android ELF64, Apple AArch64 Mach-O64, and `wasm32-none`, but rejects
`x86-64-pc-windows-msvc` fail-closed at both the CLI driver
([`tools/alien_cli/xa_cli_freestanding.aln`](../../../tools/alien_cli/xa_cli_freestanding.aln#L270), line 270) and the
compiler entrypoint
([`src/comp/xa_comp_mod_freestanding.aln`](../../../src/comp/xa_comp_mod_freestanding.aln#L1985), line 1985).

Because Windows cannot consume Typed Alien-S `.obj` files today:

- The public shim headers carry inline C copies of the 39 leaves from
  [`lib/audio_rt/adsp_native_leaf_s.aln`](../../../lib/audio_rt/adsp_native_leaf_s.aln), split by the shim that calls
  them, the 11 core leaves, plus the 17 WASAPI leaves from
  [`ext/audio_rt/windows/adsp_wasapi_leaf_s.als`](../../../ext/audio_rt/windows/adsp_wasapi_leaf_s.als). The CLAP header still carries leaf copies as test fixtures; the adapter links objects on every target. The copies sit
  behind `#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)`, and only each shim's own C file defines that
  macro, so a plain include of a public header stays clean C++17. Other targets link the Typed Alien-S objects and
  include the headers the compiler generates for them with `--emit-header`, so no checked-in header repeats a leaf
  prototype.
- Those ten Windows-supported native, CLAP, and WASAPI files (`2,698` lines) remain in C/H even after `S3-1` and
  `S3-8a` unlock their POSIX and Apple conversions.
- Every other cross-platform zero-GC leaf module targeting Windows must either stay in C or maintain a separate
  Windows inline fallback.

### 2.2 Explicit Boundary Against Existing Win64 Routes and Reuse Precedents

Three Windows COFF paths and two narrow Win64 leaf helpers already exist in the repository. This design is strictly
distinct from the hosted paths while reusing proven low-level primitives:

- **Stock hosted Win64 objects (`src/xa_comp_mod_obj.aln`, `alien --target x86-64-pc-windows-msvc --out-obj`):**
  - Compiles ordinary GC-managed Alien with tagged values, Thread Context (`TC`) pinned in `r15`, heap pointers pinned
    in `r12`/`r13`, `xa_init_program`, lazy `xa_qs_*` static-quote unpacking, and `export-c` GC-marshaling trampolines.
  - Freestanding `.als` COFF objects have **zero** GC, **zero** `TC`, **zero** `r12`/`r13`/`r15` pinning, **zero**
    runtime initialization, and **zero** marshaling trampolines: every compiled `.als` function speaks Win64 MS-ABI
    directly.
- **Win64 volatile-only C-ABI leaf precedents (reuse reference, not general `.als`):**
  - `xa-be-x64-leaf-ra-tgt-win64` ([`src/obj/xa_obj_coff.aln`](../../../src/obj/xa_obj_coff.aln#L785-L794), lines
    785-794) provides a volatile-only RA target (`rax, rcx, rdx, r8, r9, r10` and `xmm0..xmm5`), and
    `xa-be-x64-emit-entry-params-leaf-c-abi`
    ([`src/be/xa_be_leaf_frame.aln`](../../../src/be/xa_be_leaf_frame.aln#L1614-L1627), lines 1614-1627) lowers
    `<= 4`-argument register-only Win64 `export-c` clones.
  - Those helpers serve only volatile-only `<= 4`-arg hosted clones; freestanding `.als` extends the pattern to full
    framed Win64 MS-ABI (`0..16` / `0..64` positional arguments, callee-saved GPRs and `XMM6..15`, fixed outgoing call
    areas, stack probes, and `.pdata`/`.xdata` verification).
- **Win64 ACR green-actor executables ([`alien-acr-win64-design.md`](alien-acr-win64-design.md)):**
  - Builds standalone console executables with Windows fibers, `WaitOnAddress` schedulers, dirty I/O pools, and a
    Winsock readiness reactor.
  - Freestanding `.als` COFF objects emit linkable `.obj` files with zero threads, zero fibers, zero ambient runtime,
    and zero mandatory Windows SDK imports.
- **Domain-local Audio IR COFF emitter (`lib/audio_rt/x64_mods/x64_obj_coff.aln`):**
  - Emits Audio DSP graph IR kernels only and does not compile general Typed Alien-S `.als` source, module statics,
    `struct-layout`, `extern-c`, or `alien-ir-verify` pipelines.
  - Unifying general `.als` COFF emission under `src/obj/` serves every subsystem in the compiler.

### 2.3 Non-Goals

- Defining C-variadic functions (`...`) or consuming `va_list` inside `.als`.
- C++ exception handling (`__C_specific_handler`, `.xdata` language-specific exception handlers, or `UNW_FLAG_EHANDLER`
  / `UNW_FLAG_UHANDLER`).
- Direct PE `.exe` or `.dll` linking inside `alien` (linking remains the responsibility of `link.exe` or `lld-link`,
  matching stock Win64 and Win64 ACR).
- Flat binary (`--out-bin`) or ELF executable (`--out-elf`) output on `x86-64-pc-windows-msvc`.
- Windows ARM64 (`aarch64-pc-windows-msvc`), 32-bit x86 (`i686-pc-windows-msvc`), or Windows kernel-mode drivers
  (`--allow-priv-isa`, `(attrs hw-isr)`).
- Linux/POSIX raw syscalls (`--allow-syscall`), ELF Local-Exec TLS (`--allow-tls`), ThreadSanitizer C11 atomic
  instrumentation (`--tsan-atomics`), custom `--section` overrides, and PDB / CodeView debug info (DWARF `-g` on `.als`
  COFF stays closed in W1-W3).
- Cross-DLL imported data globals (`__imp_<data>` indirect data loads). External data via `extern-object` targets
  same-image static linkage only; cross-DLL data access goes through an imported getter function.
- Sibling tail-jump emission on Win64 freestanding (deferred until exact Win64 v1 tail-`jmp` epilogue forms, forwarded
  32-byte home space, and stack-argument lifetime rules are separately specified and verified).

## 3. Target Workload ABI Audit (All 10 Windows-Gated `ext/audio_rt/` Files)

Every ABI and COFF requirement in this specification is grounded in the exact 10 Windows-gated files (`2,709` physical
lines, verified by `wc -l`) from
[`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md#123-audio). In this section, line numbers
given without a file name refer to the `.c` file of the pair:

- **Native core (6 files, `1,113` lines):**
  - `ext/audio_rt/native/adsp_fifo.c` (`50` lines, since replaced on every target by
    [`adsp_fifo_leaf_s.als`](../../../ext/audio_rt/native/adsp_fifo_leaf_s.als)) and
    `ext/audio_rt/native/adsp_fifo.h` (`66` lines when it was deleted, now generated by
    [`emit_adsp_fifo_h.aln`](../../../ext/audio_rt/native/emit_adsp_fifo_h.aln)): lock-free SPSC float32
    ring FIFO (`struct adsp_spsc_fifo`, `384` bytes, **128-byte aligned** via `_Alignas(128)` / `alignas(128)` with
    `wr_idx @ 128` and `rd_idx @ 256`) and 32-bit acquire/release atomics.
    Note: The generated `adsp_fifo.h` is also included by Android's [generated duplex header](../../../ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln),
    Apple (`adsp_coreaudio_duplex.h`), and Windows (`adsp_wasapi.h`).
  - [`ext/audio_rt/native/adsp_gate.c`](../../../ext/audio_rt/native/adsp_gate.c) (`98` lines) and
    [`ext/audio_rt/native/adsp_gate.h`](../../../ext/audio_rt/native/adsp_gate.h) (`331` lines): single-use atomic
    callback gate (`struct adsp_gate`, 32-bit CAS and old-value-returning `fetch_or` / `fetch_and`),
    `struct adsp_producer_gate`, 18-slot `struct adsp_kernel_vtable` (`144` bytes), and `_WIN32` calls to
    `QueryPerformanceFrequency` / `QueryPerformanceCounter` (returning 32-bit Win32 `BOOL`),
    `SwitchToThread`, `Sleep`, `_aligned_malloc`, and `_aligned_free`. Note: `adsp_gate.h` uses GCC `__atomic_*`
    builtins in inline helpers and is shared by Android, Apple, CLAP, swap-rack, and WASAPI.
  - [`ext/audio_rt/native/adsp_swap_rack.c`](../../../ext/audio_rt/native/adsp_swap_rack.c) (`185` lines, used only on
    Windows) and
    [`ext/audio_rt/native/adsp_swap_rack.h`](../../../ext/audio_rt/native/adsp_swap_rack.h) (`348` lines): dual-slot
    hot-swap rack (`struct adsp_swap_rack`, `496` bytes), `f32` smoothstep crossfade loop, 32-bit CAS state machine,
    64-bit relaxed atomic telemetry, indirect calls through `vt.process` / `vt.param_set` / `vt.ring_push_n`, and
    a dependency on the core leaves in
    [`ext/audio_rt/native/adsp_native_core_leaf_s.als`](../../../ext/audio_rt/native/adsp_native_core_leaf_s.als),
    which own the crossfade blend and the real-time entry state machine. The rack no longer has an optional
    shim-leaf configuration or a GNU inline assembly fallback, because those leaves aren't optional anymore.
  - Each of those headers ends with the `ADSP_WIN32_INLINE_LEAVES` inline C copies of the leaves its C file calls, and the
    WASAPI header does the same for its 17 leaves from `adsp_wasapi_leaf_s.als`. Together they duplicate all 39 leaves from
    `lib/audio_rt/adsp_native_leaf_s.aln`, the 11 core leaves, (up to 6 integer/pointer arguments, `ctz64`, 64-bit
    acquire/release/fetch-add atomics, and volatile page-prefault stores) and the 17 leaves from
    `ext/audio_rt/windows/adsp_wasapi_leaf_s.als`. The CLAP header still carries leaf copies as test fixtures; the adapter links objects on every target. Note:
    `ext/audio_rt/apple/adsp_auv3_render_c.c` needs the plugin leaves, so it always includes the
    generated `adsp_plugin_leaf_s.h` and links the object.
- **CLAP v1.2 plugin adapter (2 files, `1,100` lines):**
  - [`ext/audio_rt/clap/adsp_clap_adapter.c`](../../../ext/audio_rt/clap/adsp_clap_adapter.c) (`503` lines) and
    [`ext/audio_rt/clap/adsp_clap_adapter.h`](../../../ext/audio_rt/clap/adsp_clap_adapter.h) (`597` lines):
    - Four static `const` function-pointer extension tables (`adsp_clap_ext_audio_ports`, `adsp_clap_ext_note_ports`,
      `adsp_clap_ext_params`, `adsp_clap_ext_state`, lines 427, 436, 500-502, and 537). Every slot has its own C
      signature, so each table needs a typed `c-fn` initializer, not raw words (Section 5.5).
    - Heap-stored typed callbacks: `adsp_clap_plugin_create` (lines 560-572) allocates `struct adsp_clap_adapter` via `calloc`
      and writes 10 callback pointers into `ad->plugin` (`clap_plugin_t`); `adsp_clap_set_load_hook` (lines 598-601)
      stores a **nullable** host callback `ad->load_hook` that `adsp_clap_process` checks before invoking (line 336).
    - Separate plugin-fixture entry (`tests/audio_rt/plugin_shim_test.aln` lines 103-111): `clap_entry` of type
      `clap_plugin_entry_t` (`adsp_clap_adapter.h` lines 37-56) is a **mixed-layout 40-byte struct** containing a
      12-byte `clap_version_t`, 4 bytes of padding, and three function-pointer fields (`init`, `deinit`,
      `get_factory`) exported as a DLL data symbol (`/EXPORT:clap_entry,DATA`). It is NOT a raw-word `const-ptr-table`.
    - Callback entry points with mixed integer, pointer, 1-byte C99 `bool` (`adsp_clap_adapter.h` lines 212-228), and
      `double` arguments across positional slots `0..4`, including
      `adsp_clap_activate(plugin, double sample_rate, min_f, max_f)` (`RCX, XMM1, R8D, R9D`) and
      `adsp_pm_value_to_text(p, id, double v, buf, cap)` (`RCX, EDX, XMM2, R9, [rsp+40]`).
    - Indirect calls through host vtables (`in_evs->size`, `in_evs->get`, `stream->read`, `stream->write`,
      `vt.process`, `vt.param_set`, `vt.ring_push_n`) and nullable `load_hook`.
    - Lock-free 64-bit integer atomics (`param_dirty_mask`, `pt.bits[64]`, `voices.active_mask`,
      `voices.pending_off_mask`), including **64-bit atomic OR** on `param_dirty_mask` (lines 371, 487, 534, and 582),
      and **typed pointer atomics** (`_Atomic(struct adsp_active_ctx *) active_ctx`, lines 58, 258, 335, 489, 564, 588,
      and 594).
    - C library calls (`calloc`, `free`, `strtod` at line 461, and `snprintf` at line 457; Section 5.2 covers how the
      Windows CRT resolves them).
- **Windows WASAPI shim (2 files, `496` lines):**
  - [`ext/audio_rt/windows/adsp_wasapi.c`](../../../ext/audio_rt/windows/adsp_wasapi.c) (`289` lines) and
    [`ext/audio_rt/windows/adsp_wasapi.h`](../../../ext/audio_rt/windows/adsp_wasapi.h) (`207` lines):
    - **Compact portable mock facade vs real Windows SDK COM interfaces (strictly distinct):**
      - `adsp_wasapi.h` lines 42-75 define a compact **no-`IUnknown`** portable facade: `adsp_wasapi_audio_client_vtbl`
        (slots `0..4`), `adsp_wasapi_render_client_vtbl` (slots `0..1`), and `adsp_wasapi_capture_client_vtbl` (slot `0`
        = `get_next_packet_size`, slot `1` = `get_buffer`, slot `2` = `release_buffer`).
      - Real Windows SDK COM interfaces (`audioclient.h`) prefix every vtable with `IUnknown` (`QueryInterface = 0`,
        `AddRef = 1`, `Release = 2`), placing `IAudioRenderClient::{GetBuffer, ReleaseBuffer}` at slots `3, 4` and
        **`IAudioCaptureClient::{GetBuffer, ReleaseBuffer, GetNextPacketSize}` at slots `3, 4, 5`** (both a `+3` offset
        AND a different method order than the compact facade). Section 5.5 separates these two surfaces explicitly.
    - `STDMETHODCALLTYPE` on Windows x64 is identical to standard Win64 MS-ABI (AMD64 has no callee-pop `__stdcall`).
    - Writable `uint8_t **` out-pointer slots (`&raw` / `&render_raw` in `adsp_wasapi.c` lines 172-177, 254-256),
      bounded foreign buffer lifetime through `ReleaseBuffer`, nullable `raw == NULL` silence/discontinuity capture
      paths (lines 179-181), and nullable `capture_client_ctl` / optional vtable slots (lines 102, 141-143).
    - Typed pointer atomics on `sh->active_ctx` (`lines 94, 100, 140, 221`).
    - Signed 32-bit `HRESULT` return values (`ADSP_WASAPI_S_OK = 0`, `ADSP_WASAPI_S_EMPTY = 1`,
      `ADSP_WASAPI_E_INVALIDARG = 0x80070057`, `ADSP_WASAPI_E_FAIL = 0x80004005`) returned in `EAX` and requiring
      explicit sign-extension when widened to `i64`.
    - 9-argument entry point `adsp_wasapi_init` (4 register + 5 stack arguments), 6-argument
      `adsp_s_plg_wasapi_pack_cap`, and 5-argument `adsp_s_plg_wasapi_chunk_fixup`.
    - 128-byte aligned `struct adsp_wasapi_active_ctx` (inherits `_Alignof == 128` from embedded `struct adsp_spsc_fifo`),
      allocated via `_aligned_malloc` / `_aligned_free`.
    - COM `GUID`/`IID` activation (`CoCreateInstance` / `IMMDevice::Activate`) is separate host setup outside
      `adsp_wasapi.{c,h}` (which receives already-activated client pointers).
- **Cross-cutting x86-64 FP control pattern ([`oracle_x64_fp.aln`](../../../tests/audio_rt/bridges/oracle_x64_fp.aln)):**
  - Saves/sets/restores `MXCSR` (`0x1F80`, DAZ=0, FTZ=0, RN-even, all exceptions masked) around external DSP kernel
    calls using `stmxcsr`/`ldmxcsr` (covered by `S3-8d` `fp-env-enter!`/`fp-env-leave!`).
- **LLP64 data-model check:**
  - On Windows x64 (`LLP64`), `sizeof(void *) == sizeof(size_t) == sizeof(uintptr_t) == 8` and `sizeof(long long) == 8`,
    while `sizeof(long) == 4`. Typed Alien-S already uses fixed-width `int64_t`/`uint64_t`/`int32_t`/`uint32_t`
    exclusively and never emits `long` in generated C headers.

## 4. COFF Emitter Reuse and Gap Analysis (`src/obj/xa_obj_coff.aln`)

### 4.1 What Already Works and Is Reused Directly

Inspecting [`src/obj/xa_obj_coff.aln`](../../../src/obj/xa_obj_coff.aln) (`2,495` lines) and
[`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln) (`2,893` lines) establishes a strong existing base:

- **COFF container primitives (`xa_obj_coff.aln` lines 32-140, 407-429):**
  - 20-byte COFF file header (`xa-obj-coff-fhdr-str`: `IMAGE_FILE_MACHINE_AMD64 = 0x8664`, deterministic
    `TimeDateStamp = 0`, `SizeOfOptionalHeader = 0`).
  - 40-byte section headers (`xa-obj-coff-shdr-str`) with automatic `IMAGE_SCN_LNK_NRELOC_OVFL` (`0x01000000`) and
    sentinel relocation record when `nrelocs >= 65535`.
  - 18-byte symbol entries (`xa-obj-coff-sym-str`), `IMAGE_AUX_SYMBOL_SECTION` (`xa-obj-coff-aux-sec-str`), string
    table for names `> 8` bytes, and `/<offset>` section names.
  - Flat string patching (`xa-obj-coff-patch-flat`, lines 32-104: `O(P)` fast path when patches are already in
    ascending disjoint offset order, falling back to `O(P log P)` merge sort or byte-map patching otherwise) and
    512-entry chunked relocation encoding (`xa-obj-coff-reloc-tbl-str`, line 419).
- **Existing relocation types:**
  - `IMAGE_REL_AMD64_ADDR64` (`1`) in `.data` (`xa-obj-coff-proc-drelocs`, lines 378-406).
  - `IMAGE_REL_AMD64_ADDR32NB` (`3`) in `.pdata` (`xa-obj-coff-build-unwind-loop`, lines 211-248).
  - `IMAGE_REL_AMD64_REL32`..`REL32_5` (`4..9`) in `.text` with signed 32-bit addend overflow checking
    (`xa-obj-coff-proc-trelocs`, lines 341-377).
- **Existing SEH unwind helpers:**
  - `xa-obj-coff-encode-uop` (lines 161-193) encodes `UWOP_PUSH_NONVOL` (`0`), `UWOP_ALLOC_LARGE` (`1`),
    `UWOP_ALLOC_SMALL` (`2`), `UWOP_SAVE_XMM128` (`8`), and `UWOP_SAVE_XMM128_FAR` (`9`).
  - `xa-obj-coff-build-unwind-loop` (lines 211-248) validates sorted non-overlapping `[fn_start, fn_end)` ranges,
    `SizeOfProlog <= 255`, `CountOfCodes <= 255`, and emits 4-byte-aligned `.xdata` + 12-byte `.pdata` entries.
  - `xa-obj-x64-win64-probe-expand` (`src/ir/xa_ir_asm_enc.aln` lines 2743-2761) shows the existing op-`182`
    (`test [rsp - k], rsp`, 8-byte encoding `48 85 A4 24 <disp32>`) probe format; Section 5.3 moves freestanding probe
    expansion strictly **before** MIR verification with no second assembly-time pass.

### 4.2 Exact Gaps That Must Be Closed

Six concrete gaps prevent `xa_obj_coff.aln` and `xa_obj_fs_static.aln` from emitting freestanding `.als` COFF objects
today:

- **Gap 1: Hardcoded section alignments (maximum 64 bytes; blocks `:align 128`..`4096`) and canonical section policy.**
  - `xa-obj-coff-emit-with-dsecs` (`src/obj/xa_obj_coff.aln` lines 533-538) hardcodes fixed section characteristics
    (`.text` `0x60700020`, `.rdata` `0x40500040`, `.data` `0xC0500040`, `.bss` `0xC0700080`, `.xdata`/`.pdata`
    `0x40300040`).
  - **Fix:** compute `IMAGE_SCN_ALIGN_NBYTES = (log2(align) + 1) << 20` dynamically for every section from `1`
    (`0x00100000`) through `4096` (`0x00D00000`, covering `:align 128` = `IMAGE_SCN_ALIGN_128BYTES` = `0x00800000`
    required by `SpscFifo` and `adsp_wasapi_active_ctx`, well within the PE/COFF ceiling of `8192` = `0x00E00000`).
    Custom `--section` overrides stay rejected fail-closed in W1-W3. Canonical permitted COFF sections and exact flags:
    - `.text`: `IMAGE_SCN_CNT_CODE | IMAGE_SCN_MEM_EXECUTE | IMAGE_SCN_MEM_READ | align_bits` (`0x60000020 | align_bits`).
    - `.rdata` and `.rdata$ptrs` (`$`-suffix grouping merges lexically into PE `.rdata`):
      `IMAGE_SCN_CNT_INITIALIZED_DATA | IMAGE_SCN_MEM_READ | align_bits` (`0x40000040 | align_bits`).
    - `.data`: `IMAGE_SCN_CNT_INITIALIZED_DATA | IMAGE_SCN_MEM_READ | IMAGE_SCN_MEM_WRITE | align_bits`
      (`0xC0000040 | align_bits`).
    - `.bss`: `IMAGE_SCN_CNT_UNINITIALIZED_DATA | IMAGE_SCN_MEM_READ | IMAGE_SCN_MEM_WRITE | align_bits`
      (`0xC0000080 | align_bits`), `PointerToRawData = 0`, `SizeOfRawData = bss_sz`, and zero raw file bytes.
    - `.xdata` and `.pdata`: `IMAGE_SCN_CNT_INITIALIZED_DATA | IMAGE_SCN_MEM_READ | IMAGE_SCN_ALIGN_4BYTES`
      (`0x40300040`).
    - `.drectve`: `IMAGE_SCN_ALIGN_1BYTES (0x00100000) | IMAGE_SCN_LNK_REMOVE (0x00000800) | IMAGE_SCN_LNK_INFO (0x00000200)`
      = **`0x00100A00`**.
    - `.rdata$xadsig_<sym>` (COMDAT layout companion sections):
      `IMAGE_SCN_CNT_INITIALIZED_DATA | IMAGE_SCN_LNK_COMDAT | IMAGE_SCN_ALIGN_1BYTES | IMAGE_SCN_MEM_READ`
      (`0x40101040`), 1 zero byte, `IMAGE_AUX_SYMBOL_SECTION.Selection = 2` (`IMAGE_COMDAT_SELECT_ANY`).
    - **Overflow-sentinel accounting:** whenever a section has `nrelocs >= 65535`, set `NumberOfRelocations = 0xFFFF`,
      set `IMAGE_SCN_LNK_NRELOC_OVFL` (`0x01000000`), and prepend a 10-byte sentinel relocation with
      `VirtualAddress = nrelocs + 1`, `SymbolTableIndex = 0`, `Type = 0`.
- **Gap 2: Zero `.rdata` relocation support (blocks `const-ptr-table`, CLAP vtables, and mixed `.rdata` structs).**
  - `xa-obj-coff-emit-with-dsecs` line 534 emits `.rdata` with `PointerToRelocations = 0` and
    `NumberOfRelocations = 0`; only `.data` passes through `xa-obj-coff-proc-drelocs`.
  - **Fix:** emit `IMAGE_REL_AMD64_ADDR64` (`1`) relocations on `.rdata` and `.rdata$ptrs` targeting local `.text`
    leaves, local `.rdata`/`.data`/`.bss` statics, and authorized external symbols, patching the 64-bit inline addend
    into `.rdata` bytes in strictly ascending offset order (guaranteeing the `O(P)` fast path in
    `xa-obj-coff-patch-flat`). On PE/COFF, the Windows linker converts `.rdata` `ADDR64` relocations into PE `.reloc`
    (`IMAGE_REL_BASED_DIR64`) entries cleanly while keeping `.rdata` read-only and W^X intact.
- **Gap 3: No freestanding COFF writer in `src/obj/xa_obj_fs_static.aln`.**
  - `xa-fs-s3-static-obj` (`src/comp/xa_fs_s3_static.aln` lines 1062-1081) dispatches only to `xa-fs-s3-build-macho`
    and `xa-fs-s3-build-elf`; stateless `xa-fs-build-obj` (`src/comp/xa_comp_mod_freestanding.aln` lines 1611-1629)
    emits ELF64 only.
  - **Fix:** add a new Stage-0 module `src/obj/xa_obj_fs_coff.aln` (proposed, keeping `xa_obj_coff.aln` under 2,600
    lines and `xa_obj_fs_static.aln` under 600 lines) exposing `xa-fs-coff-build-obj` for both stateless and
    static-bearing `.als` modules. It builds dynamic canonical section tables, emits ascending relocations for `O(bytes +
    S + R + U)` emission (`O(bytes + S + R log R + U)` worst-case if unsorted), and runs a fail-closed read-back check
    before returning bytes.
- **Gap 4: Symbol visibility, DLL exports (`.drectve` / `.def`), and owner vs importer ABI companions (`xa_leafsig_*`, `xa_dsig_*`).**
  - PE/COFF has no `STV_HIDDEN` or `N_PEXT` flag. Symbols with `IMAGE_SYM_CLASS_STATIC` (`3`) are object-private
    (`def-` leaves and non-`:export` statics); symbols with `IMAGE_SYM_CLASS_EXTERNAL` (`2`) are linkable across
    `.obj`/`.lib` files within one PE image and remain **unexported** from a DLL by default.
  - **DLL exports (`clap_entry` and `--export-dll`):** support both external `.def` files (requiring zero `.drectve`)
    AND an opt-in `--export-dll <sym[:data],...>` CLI flag (and matching `:dllexport` annotation authorized by
    `--export-dll`) emitting strictly validated ASCII tokens into `.drectve` (`0x00100A00`):
    - ` /EXPORT:<sym>` strictly for a defined external symbol in `.text` (code section),
    - ` /EXPORT:<sym>,DATA` strictly for a defined external symbol in `.rdata`, `.data`, or `.bss` (data section --
      section-kind mismatch is rejected fail-closed).
    - Symbol names are restricted to `[A-Za-z][A-Za-z0-9_]*` with zero whitespace, quotes, colons, slashes, or control
      bytes.
  - **Owner vs importer ABI companion symbols (`--emit-leaf-sigs` and `S3-8a` `xa_dsig_*`):**
    - ELF already enforces cross-object ABI mismatch via explicit undefined references (`R_X86_64_NONE` + `UND` in
      [`src/obj/xa_obj_coff.aln`](../../../src/obj/xa_obj_coff.aln#L2216-L2242), lines 2216-2242), and S3-8a requires
      wrong-layout link rejection
      ([`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md#35-externally-defined-objects), lines 191-204). Simply
      defining a companion symbol on the owner without a live importer reference would silently allow mismatched
      objects to link.
    - **Owner (definer) role:**
      - For each exported `def` leaf under `--emit-leaf-sigs`, the owning `.obj` defines
        `xa_leafsig_<sym>_<h16>` as `IMAGE_SYM_ABSOLUTE` (`SectionNumber = -1`, `Value = 0`,
        `StorageClass = IMAGE_SYM_CLASS_EXTERNAL`, zero section bytes).
      - For each exported static layout under `S3-8a`, the owning `.obj` defines `xa_dsig_<sym>_<h16>` inside a 1-byte
        read-only `.rdata$xadsig_<sym>` COMDAT section (`0x40101040`, `IMAGE_COMDAT_SELECT_ANY = 2`).
    - **Importer (consumer) role (MUST NEVER define its own `SELECT_ANY` witness):**
      - For every referenced `extern-leaf` with a declared signature (the same condition as the ELF path
        `xa-fs-append-elf-sigs`) and every referenced `extern-object` (under `S3-8a`), the importing `.obj` emits BOTH:
        1. An `IMAGE_SYM_UNDEFINED` (`SectionNumber = 0`, `Value = 0`, `StorageClass = IMAGE_SYM_CLASS_EXTERNAL`)
           symbol entry for the expected `xa_leafsig_<sym>_<h16>` / `xa_dsig_<sym>_<h16>`, AND
        2. A live `.drectve` linker directive ` /INCLUDE:xa_leafsig_<sym>_<h16>` or
           ` /INCLUDE:xa_dsig_<sym>_<h16>` that **survives `/OPT:REF`** under both `link.exe` and `lld-link`, forcing
           a hard unresolved-external link error whenever the definer is missing or carries a different ABI/layout
           digest.
      - The set of `/INCLUDE:` directives must **equal** the set of expected companions: one per referenced import, with
        none missing, duplicated, or extra. The verifier derives the expected set from its own command line
        (Section 7.2), so an importer that omits a directive is rejected before linking.
  - **Symbol prefix:** empty (`""`), matching Win64 AMD64 conventions and `xa-tgt-lookup`
    ([`src/air/xa_air.aln`](../../../src/air/xa_air.aln#L452-L453), lines 452-453).
- **Gap 5: Win64 SEH unwind collector mismatch on `no-tc` raw frames and over-aligned frames.**
  - Inspecting `xa-be-x64-emit-prologue-opts` (`src/be/x64/xa_be_x64_isel_a.aln` lines 191-198) and
    `xa-obj-x64-collect-unwind` (`src/ir/xa_ir_asm_enc.aln` lines 2652-2735) reveals a latent defect if freestanding
    `.als` reused the existing `no-tc` prologue:
    - Uncounted `no-tc` prologues emit `push rbp; mov rbp, rsp; push <hdr>; sub rsp, raw_sub; mov [rbp+off], reg`.
    - `xa-obj-x64-collect-unwind` closes `fppush` mode at `sub rsp, raw_sub`, leaving every post-`sub` GPR save and
      `xmm6..15` save invisible to `.xdata`.
  - **Fix:** emit a dedicated **canonical constant-`RSP` Win64 freestanding prologue/epilogue** (Section 5.3) using
    strictly `UWOP_PUSH_NONVOL` (`0`), `UWOP_ALLOC_SMALL`/`LARGE` (`2`/`1`), and `UWOP_SAVE_XMM128`/`FAR` (`8`/`9`)
    with `Version == 1`, `Flags == 0`, and `FrameRegister == 0`. Even over-aligned `:align 32|64` frames keep `RSP`
    constant, so `.pdata`/`.xdata` and epilogue recognition stay canonical with no `UWOP_SET_FPREG` overlap hazard.
  - `xa_obj_fs_coff.aln` builds the unwind operations **directly from the canonical prologue** and does not call
    `xa-obj-x64-collect-unwind`. In `'nofp` mode that collector ends the prologue at the first `mov` or `call`
    (lines 2734-2735), so it would drop the `sub rsp` and XMM saves that follow `mov eax, frame_sub; call xa_fs_chkstk`.
    The new builder steps over those two instructions, counts their bytes in every later `CodeOffset`, and emits no
    unwind operation for them.
- **Gap 6: CET shadow-stack compatibility (`/CETCOMPAT`) and `@feat.00`.**
  - On x64 PE/COFF, `/CETCOMPAT` is set by `link.exe /cetcompat` or `lld-link /cetcompat` in the PE extended DLL
    characteristics directory (`IMAGE_DEBUG_TYPE_EX_DLLCHARACTERISTICS`), not via a SafeSEH `@feat.00` bit; `@feat.00`
    stays `0` (never advertising Control Flow Guard `0x800` without `.gfids`).
  - Freestanding `.als` COFF code is **CET shadow-stack compatible by construction**: every `call` matches a `ret`
    (zero `longjmp`, zero synthetic return addresses, zero `rsp` unwind hacks, and no tail jumps in W1-W3).

## 5. Win64 MS-ABI Freestanding Contract

### 5.1 Register Model and Allocator Target (`xa-air-ra-target-win64-fs`)

Existing `xa-air-ra-target-win64` (`src/air/xa_air_ra.aln` line 632) pins `r12`/`r13`/`r15` for GC heap pointers and
the Thread Context and keeps `rdi`/`rsi` in the volatile list because stock Alien functions run inside a SysV-like
internal calling convention behind Win64 trampolines. Freestanding `.als` functions have **no** trampolines and speak
Win64 MS-ABI natively, so Phase W1 introduces a dedicated precomputed RA target descriptor `xa-air-ra-target-win64-fs`:

- **Volatile (caller-saved):**
  - GPRs (`0x0F07` including `rax`, `0x0F06` = `3846` excluding `rax`): `rax`, `rcx`, `rdx`, `r8`, `r9`, `r10` (plus
    `r11` reserved backend scratch).
  - **Vector registers. This one rule is used by the allocator, the backend, and the verifier:**
    - every lane of registers `0..5` and `16..31` is volatile, at `xmm`, `ymm`, and `zmm` width;
    - for registers `6..15`, only the low 128 bits survive a call, and all higher lanes are volatile;
    - `k0..k7` are volatile.
    - A `ymm` or `zmm` value that is live across a call must therefore be spilled, whichever register holds it. The XMM
      volatile mask for low lanes is `0x003F` (`63`).
  - Flags: `RFLAGS` arithmetic/status flags; **`DF = 0`** is invariant on entry, before every call, and on every return.
- **Non-volatile (callee-saved):**
  - GPRs (`0xF0C8` = `61640` excluding `rbp`/`rsp`): `rbx` (3), `rsi` (6), `rdi` (7), `r12` (12), `r13` (13),
    `r14` (14), `r15` (15), plus `rbp` (5) and `rsp` (4).
  - FP/SIMD (`0xFFC0`): low 128 bits of `xmm6..xmm15`.
  - Control words: `MXCSR` control bits (`bits 6..15`: DAZ, exception masks, rounding mode, FTZ) and x87 control word.
- **XMM temporary candidate list and frameless vs framed pools:**
  - Every freestanding Win64 frame sets frame slot 30 (`xa-be-x64-fr-xmm-cands`,
    [`src/be/x64/xa_be_x64.aln`](../../../src/be/x64/xa_be_x64.aln#L1157-L1164), lines 1157-1164) to the volatile-only
    list **`'(5 4 3 2 1 0)`** and frame slot 28 (`xa-be-x64-xmm-free-p`, line 1208) to `5`, the free scratch `xmm5`, so
    lowering temporaries never silently pick non-volatile `xmm14`/`xmm15`. Slot 29 holds the FP argument register count.
  - Frameless true leaves (zero calls, zero spills, zero `alloca-fixed`/`local-buf`) allocate strictly from volatile
    GPRs (`rax, rcx, rdx, r8, r9, r10`) and volatile FP/SIMD (`xmm0..xmm5`), preserving all non-volatiles with zero
    prologue/epilogue instructions and zero `.pdata`/`.xdata` entries.
  - Framed functions may allocate all 7 non-volatile GPRs (`rbx, rsi, rdi, r12..r15`) and all 10 non-volatile FP/SIMD
    registers (`xmm6..xmm15`), saving and restoring strictly the used subset in the canonical Win64 prologue/epilogue.
  - `rbp` is **reserved and never allocated**. Instruction selection uses it only as a virtual frame base, and the
    mandatory rewrite in Section 5.8 removes every use. Final MIR therefore never names `rbp`, and any that remains is
    an error.
  - **IPRA discipline:** disable SysV-only IPRA clobber shrinking across `leaf-addr`, `const-ptr-table`, `extern-c`,
    `extern-leaf`, and `call-fn-ptr` boundaries; every external or indirect call destroys `rax, rcx, rdx, r8..r11` and
    every volatile vector lane listed above.

### 5.2 Positional Slot Pairing, Home Space, Narrow Inputs, Stack Arguments, and Varargs

Win64 MS-ABI assigns ONE positional slot index `pos = 0, 1, 2, ...` across both integer/pointer and floating-point
arguments (unlike SysV's separate integer and FP counters):

- **Slots `0..3` (register-paired):**
  - `pos = 0`: `RCX` (integer/pointer) OR `XMM0` (`f32`/`f64`).
  - `pos = 1`: `RDX` (integer/pointer) OR `XMM1` (`f32`/`f64`).
  - `pos = 2`: `R8` (integer/pointer) OR `XMM2` (`f32`/`f64`).
  - `pos = 3`: `R9` (integer/pointer) OR `XMM3` (`f32`/`f64`).
- **Borrowed slice flattening:**
  - `(slice T [mut])` flattens into two consecutive positional slots: `(base_ptr at pos, len_i64 at pos + 1)`.
  - A slice starting at `pos = 3` straddles register slot 3 (`R9`) for `base_ptr` and stack slot 4 for `len_i64`.
- **Slots `pos >= 4` (stack-passed, both integer/pointer and `f32`/`f64`):**
  - Every argument at `pos >= 4` occupies an 8-byte stack slot (`f32`/32-bit ints in the low 4 bytes, `bool` in the low
    1 byte, `f64`/`i64`/`ptr` in 8 bytes).
  - At the caller immediately before `call`: slot `pos` sits at **`[rsp + 32 + 8 * (pos - 4)]`** (above the mandatory
    32-byte home space `[rsp + 0 .. rsp + 31]`).
  - At the callee immediately upon entry (after `call` pushes the 8-byte return address): slot `pos` sits at
    **`[entry_rsp + 40 + 8 * (pos - 4)]`**.
- **Target-specific 16-total slot cap:**
  - Existing `xa-air-rt-s-param-kinds`
    ([`src/air/rt/xa_air_rt_expand.aln`](../../../src/air/rt/xa_air_rt_expand.aln#L2463-L2468), lines 2463-2468)
    enforces separate SysV/AAPCS64 caps of `<= 16` GPR words and `<= 8` FP registers.
  - Because Win64 uses unified positional slots, Win64 introduces a **target-specific** limit of **`<= 16` total
    flattened positional slots** for internal `call-leaf` and public `def` (leaving SysV/AAPCS64 unchanged) and up to
    `64` total positional slots for `extern-c` (matching `xa-be-x64-emit-call-ext-raw-td` in
    [`src/be/x64/xa_be_x64_isel_a2.aln`](../../../src/be/x64/xa_be_x64_isel_a2.aln#L1777), line 1777).
- **Incoming narrow C-ABI parameter normalization & outgoing `bool` canonicalization (Phase W2):**
  - `origin/main` admits only `i64`, `u64`, `usize`, `isize`, `c-ptr`, `f32`, and `f64` as scalar leaf types
    (`xa-air-rt-s-int-ty-p` and `xa-air-rt-s-scalar-ty-p` in
    [`src/obj/xa_obj_macho.aln`](../../../src/obj/xa_obj_macho.aln#L2505-L2509), lines 2505-2509). Phase W1 therefore has
    no narrow parameters or public narrow returns. (Lanes of a private `(values ...)` may already be `i32` or `u32`.) The
    `i32`, `u32`, and `bool` boundary types and the rules below arrive together in Phase W2.
  - Under Win64 MS-ABI, callers are NOT required to zero- or sign-extend upper bits of 64-bit registers or 8-byte stack
    slots when passing `i32`, `u32`, Win32 `BOOL`, or 1-byte C99 `bool` arguments.
  - **Callee entry normalization (both register slots `0..3` and stack slots `pos >= 4`):**
    - `i32` (and Win32 `BOOL`): sign-extend via `movsxd r, r32` (reg) or `movsxd r, dword [entry_rsp + off]` (stack).
    - `u32`: zero-extend via `mov r32, r32` (reg) or `mov r32, dword [entry_rsp + off]` (stack).
    - C99 `bool` (1-byte, e.g., CLAP `bool is_input` in `adsp_clap_adapter.h` lines 212-228): load/zero-extend low byte
      via `movzx r32, r8b` / `movzx r32, byte [entry_rsp + off]` (and normalize `!= 0` to `0`/`1` when consumed as a
      canonical boolean).
  - **CLAP `bool` vs Win32 `BOOL`:** C99/CLAP `bool` is strictly 1-byte (`u8` `0`/`1`), whereas Win32 `BOOL` (e.g.,
    `QueryPerformanceFrequency`/`QueryPerformanceCounter` in `adsp_gate.c`) is strictly signed 32-bit
    `int32_t` (`0` = FALSE, any non-zero 32-bit integer = TRUE). Win32 `BOOL` MUST be typed as `i32` and tested via
    `(!= x 0)`, never typed as 1-byte `bool`.
  - **Outgoing `bool` canonicalization:** every outgoing C-ABI `bool` argument (in `CL/DL/R8B/R9B` or stack byte) and
    every `bool` return value (`AL`) MUST be canonicalized to exact `0` or `1` (`test r, r; setne r8; movzx r32, r8`).
    Ellipsis arguments of variadic calls follow the promotion rule below instead.
- **Concrete verified mappings from `ext/audio_rt/`:**
  - `adsp_s_plg_midi_pitch(double hz, int64_t sample_rate, int64_t dt_norm)`:
    - `hz` -> `XMM0` (slot 0), `sample_rate` -> `RDX` (slot 1, NOT `RCX`), `dt_norm` -> `R8` (slot 2).
  - `adsp_clap_activate(const clap_plugin_t *plugin, double sr, uint32_t min_f, uint32_t max_f)`:
    - `plugin` -> `RCX` (slot 0), `sr` -> `XMM1` (slot 1, NOT `XMM0`), `min_f` -> `R8D` (slot 2, zero-extended on
      entry), `max_f` -> `R9D` (slot 3, zero-extended on entry).
  - `adsp_s_plg_fill_param_ev(uint8_t *ev_base, int64_t ev_len, int64_t target, int64_t when, double val)`:
    - `ev_base` -> `RCX` (slot 0), `ev_len` -> `RDX` (slot 1), `target` -> `R8` (slot 2), `when` -> `R9` (slot 3),
      `val` -> **`[entry_rsp + 40]`** (slot 4 on stack, NOT `XMM0`).
  - `IAudioCaptureClient::GetBuffer(self, &raw, &got_frames, &flags, &dev_pos, &qpc_pos)`:
    - `self` -> `RCX`, `&raw` -> `RDX`, `&got_frames` -> `R8`, `&flags` -> `R9`, `&dev_pos` -> `[rsp + 32]`,
      `&qpc_pos` -> `[rsp + 40]`.
- **Variadic `extern-c` calls (Phase W2, freestanding Win64 only):**
  - The hosted helper `xa-be-x64-win64-dup-var-floats`
    ([`src/be/x64/xa_be_x64_isel_a2.aln`](../../../src/be/x64/xa_be_x64_isel_a2.aln#L1753-L1774), lines 1753-1774) copies
    only operands with `idx >= nfixed`. Win64 also requires the copy for **named** `double` arguments of a variadic call.
  - The new classifier in `xa_be_x64_fs_win64.aln` owns its own duplication step. It copies **every** register-passed FP
    argument (slots `0..3`, named and ellipsis) into the paired GPR with `movq`. Unpromoted variadic `f32` stays
    rejected.
  - **An ellipsis `bool` is promoted to `int`, as C requires.** It is canonicalized to `0` or `1` and passed as a
    zero-extended 32-bit value, with a 32-bit write even in a stack slot. A 1-byte store would leave three stale bytes
    for the callee's `va_arg(ap, int)` to read. A named `bool` parameter keeps the 1-byte rule above.
  - **The hosted helper is not edited here, so hosted and SysV output cannot drift.** Its caller
    `xa-be-x64-emit-c-reg-args` has no `win64-p` guard and is also reached by SysV calls with stack arguments
    (lines 1796-1802). Adding a guard would change those SysV bytes. By inspection, that SysV path copies an ellipsis
    `double` over an already loaded argument GPR such as `rcx`, which looks like an existing hosted bug. It needs its own
    test and fix, separate from this design.
  - The byte-drift corpus pins hosted Win64 and SysV variadic calls, both with and without stack arguments.
- **CLAP number formatting (`adsp_clap_adapter.c` lines 456-464):**
  - Phase W2 keeps `snprintf` and `strtod` behind a thin CRT wrapper, `ext/audio_rt/clap/adsp_clap_fmt.c` (proposed),
    with two fixed-signature functions. This preserves UCRT behavior exactly, and Alien-S makes no variadic call.
  - Since Visual Studio 2015, `snprintf` is an inline function in `<stdio.h>`, not an import-library symbol. Compiling
    the wrapper with the Windows SDK headers resolves it. An object that references `snprintf` directly would instead
    need `legacy_stdio_definitions.lib`.
  - Contract the tests pin for `value_to_text` (`"%.6g"`):
    - six significant digits, rounded from the exact binary value the way the live UCRT does it, which includes honoring
      the caller's active rounding mode; under the default `FE_TONEAREST` mode this is round-to-nearest-even;
    - the caller's FP control settings are the same before and after the call;
    - `%g` style rules, including exponent form, removal of trailing zeros, and UCRT spelling of infinities and NaNs;
    - the decimal separator of the process `LC_NUMERIC` locale, as today; the tests set the `"C"` locale explicitly;
    - at most `cap - 1` characters plus a NUL for every `cap >= 1`, returning `true` even when truncated (line 457);
    - `false` with nothing written when `buf` is null or `cap == 0`.
  - A pure `.als` formatter may replace the wrapper later only if it matches this contract on the same corpus.

### 5.3 Canonical Constant-`RSP` Frame Layout, Epilogues, `SizeOfProlog` Budget, and `xa_fs_chkstk`

Every non-leaf Win64 freestanding `.als` function uses a **strictly constant-`RSP` frame** -- including functions with
`alloca-fixed :align 32|64` or `fxsave64` slots -- eliminating `and rsp, -A` and `UWOP_SET_FPREG` completely so
`XMM6..15` save offsets never shift, total stack depth equals exact `frame_sub`, and every epilogue satisfies Win64 v1
canonical epilogue recognition:

- **Fixed outgoing call area (zero mid-body `sub rsp`/`add rsp`):**
  - If the function makes any call (`call-leaf`, `extern-c`, `call-fn-ptr`, or external `--trap-mode`), compute
    `out_area = align16(32 + 8 * max_callee_stack_args)` (minimum `32` bytes even for 0-arg callees, guaranteeing
    caller home space for every call).
  - If the function makes zero calls (framed only for spills, `local-buf`, `alloca-fixed`, or non-volatile saves),
    `out_area = 0`.
- **Over-aligned locals without `and rsp, -A`:**
  - For any local buffer or `alloca-fixed` requiring alignment `A in {32, 64}` (`A > 16`), allocate
    **`aligned_sz + (A - 16)`** bytes inside the static local region of `frame_sub`.
  - Materialize its aligned base pointer inside the body via `lea reg, [rsp + slot_base + (A - 16)]; and reg, -A`.
  - **`slot_base % 16 == 0` is required**, for these slots and for the `fxsave64` slot. A 16-byte-aligned `RSP` alone is
    not enough.
    - Let `S = rsp + slot_base`. When `S % 16 == 0`, rounding `S + (A - 16)` down to a multiple of `A` removes at most
      `A - 16` bytes, so the result lies in `[S, S + (A - 16)]` and the object fits in its slot.
    - When `S % 16 == 8`, rounding can remove `A - 8` bytes, and the object starts 8 bytes inside the slot below.
  - `RSP` stays constant across the body, so the slot adds no stack depth beyond `frame_sub` and needs no
    `UWOP_SET_FPREG` metadata. Verifier W4 checks the slot alignment and bounds.
- **Exact canonical frame layout (from low `RSP` to high `entry_rsp`):**
  - `[rsp + 0 .. rsp + out_area - 1]`: outgoing home space (`0..31`) + outgoing stack args (`32..out_area-1`).
  - `[rsp + out_area .. rsp + out_area + xmm_save_bytes - 1]`: 16-byte-aligned save slots for each used `xmm6..xmm15`
    (`16 * n_saved_xmm` bytes). Because `out_area` is a multiple of 16 and `RSP % 16 == 0` after `sub rsp, frame_sub`,
    every `xmm6..15` slot offset is a fixed 16-byte multiple directly described by `UWOP_SAVE_XMM128` (`disp <=
    1,048,560`) or `UWOP_SAVE_XMM128_FAR`.
  - `[rsp + out_area + xmm_save_bytes .. rsp + frame_sub - 1]`: local spills, `local-buf`, `fxsave64` 512B slot, and
    padded `alloca-fixed` (`aligned_sz + (A - 16)`) slots, padded so `(8 + 8 * n_pushed_gprs + frame_sub) % 16 == 0`,
    guaranteeing `RSP % 16 == 0` at every call site.
  - **`frame_sub == 0` is legal.** It happens when the pushes alone satisfy the padding rule (an odd number of pushes) and
    the function has no calls, locals, spills, or XMM saves. The prologue is then only pushes and the epilogue only pops
    and `ret`. No `sub rsp, 0` or `add rsp, 0` is emitted, and the unwind record has no allocation code.
  - `[rsp + frame_sub .. entry_rsp - 1]`: pushed non-volatile GPRs (`8 * n_pushed_gprs` bytes), with caller return
    address at `[entry_rsp + 0]`, caller home space at `[entry_rsp + 8 .. +39]`, and incoming stack arguments at
    `[entry_rsp + 40 + 8*(pos - 4)]`.
- **Exact `SizeOfProlog` byte arithmetic:**
  - The compiler sums `xa-inst-size-opts`
    ([`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln#L2480-L2484), lines 2480-2484) over the emitted
    prologue. It must not use `xa-inst-size`, which returns `3` for op `182` (line 128). The encoded probe is `8` bytes.
  - `rsp`-based operands need a SIB byte (lines 9-14 and 92-97). Exact sizes of the canonical prologue instructions:
    - `push`: `1` B for `rbx`, `rsi`, and `rdi`; `2` B for `r12..r15`.
    - Op-`182` probe: `8` B.
    - `mov eax, imm32`: `5` B. `call rel32`: `5` B.
    - `sub rsp, imm8`: `4` B. `sub rsp, imm32`: `7` B.
    - Op-`151` XMM save, legacy encoding only: `5` B with no displacement, `6` B with `disp8`, and `9` B with `disp32`.
      Add `1` B for `xmm8..xmm15`.
  - The largest set of saves is 7 pushes (`11` B), `sub rsp, imm32` (`7` B), and 10 `disp32` XMM saves (`98` B). With
    those saves, 16 inline probes give `244` B, 17 give `252` B, and 18 give `260` B.
  - The fallback condition is therefore exactly **`L_inline > 255`**. Frame size alone does not decide it: a frame just
    over `65,536` B needs 17 probes and still fits inline.
- **Three separate stack limits:**
  - `local-buf` storage is capped at `65,536` B per function
    ([`src/air/rt/xa_air_rt.aln`](../../../src/air/rt/xa_air_rt.aln#L2860-L2867), lines 2860-2867), and so is total
    `l.alloca` storage (`src/comp/xa_comp_mod_freestanding.aln`, lines 541-542). This design does not raise either cap.
  - `frame_sub` also includes `out_area`, XMM saves, spills, and padding, so it can exceed `65,536` B.
  - `--max-stack-bytes` (`16..16,777,216` B,
    [`src/comp/xa_fs_s3_p3.aln`](../../../src/comp/xa_fs_s3_p3.aln#L1697-L1704), lines 1697-1704) bounds the whole call
    graph.
  - Each activation is charged `8` B for its return address, `8 * n_pushed_gprs`, and `frame_sub`. A frameless leaf is
    charged `8` B, so it fits the smallest legal budget of `16` B.
  - Only a prologue that calls `xa_fs_chkstk` has the extra `24` B transient (an 8-byte return address and a 16-byte save
    area). It lies inside the `frame_sub` bytes that the same prologue is about to allocate, and `frame_sub >= 4096`
    there, so it never raises the peak.
  - **What the budget certifies:** the deepest stack used by one segment of verified `.als` code, from entry until it
    returns. It excludes stack used by foreign callees and by callbacks they make back into `.als`, unless the policy
    declares a bound for that callee (Section 7.2). A declared bound covers everything below the call, including any
    re-entry. Without one, the verifier reports a per-segment budget and makes no claim about the whole thread.
- **One probe expansion, before MIR verification:**
  - Expansion runs once, inside `xa_be_x64_fs_win64.aln`, before the final MIR audit and before `--emit-mir`.
  - The assembly-time pass `xa-obj-x64-win64-probe-expand`
    ([`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln#L2741-L2761), lines 2741-2761) is disabled for
    freestanding Win64, so verified MIR and encoded `.text` describe the same instructions.
- **Canonical prologue, in this exact order:**
  1. `push` each used non-volatile GPR, in the order `rbx, rsi, rdi, r12..r15` -> `UWOP_PUSH_NONVOL`.
  2. If `frame_sub >= 4096`, one of:
     - when `L_inline <= 255`, `ceil(frame_sub / 4096)` op-`182` probes at `-4096`, `-8192`, and so on, with the last at
       exactly `-frame_sub`;
     - when `L_inline > 255`, `mov eax, frame_sub; call xa_fs_chkstk`.
  3. One `sub rsp, frame_sub` -> `UWOP_ALLOC_SMALL` (`8..128` B) or `UWOP_ALLOC_LARGE`. Omitted when `frame_sub == 0`.
  4. One op-`151` save per used `xmm6..xmm15`, in ascending order -> `UWOP_SAVE_XMM128` or `UWOP_SAVE_XMM128_FAR`.
  - With the helper, the longest possible prologue is `11 + 10 + 7 + 98 = 126` B. Anything over `255` B fails closed in
    the compiler and in W4.
- **Private helper `xa_fs_chkstk` (required in Phase W1):**
  - **Contract:** `rax` holds `frame_sub`, with `4096 <= frame_sub <= 16,777,216`. The helper probes every page in
    `[target, caller_rsp)`, where `target = caller_rsp - frame_sub`, and never reads below `target`.
  - **Preserved:** every GPR including `rax`, `r10`, and `r11`; `xmm0..xmm15`; `MXCSR`; and `DF = 0`. **Clobbered:** the
    arithmetic flags in `RFLAGS`.
  - **No alignment requirement:** push parity can leave `caller_rsp % 16` at `0` or `8`. The helper uses only 8-byte
    accesses, so either value is valid, and it needs no home space.
  - **Canonical body.** It uses existing opcodes only. The probe is op `388` with destination equal to base,
    `cmp r, [r]`, a read-only 8-byte access. No existing opcode encodes `test [r10], r10`.

    ```text
          sub  rsp, 16            ; (12 4 16)      UWOP_ALLOC_SMALL 16
          mov  [rsp], r10         ; (3 4 0 10)
          mov  [rsp + 8], r11     ; (3 4 8 11)
          lea  r10, [rsp + 24]    ; (14 10 4 24)   caller_rsp
          mov  r11, r10           ; (1 11 10)
          sub  r11, rax           ; (24 11 0)      target
    loop: sub  r10, 4096          ; (12 10 4096)
          cmp  r10, r11           ; (22 10 11)
          jbe  done               ; (5 "be" done)
          cmp  r10, [r10]         ; (388 10 10 0)  full-page probe
          jmp  loop               ; (7 loop)
    done: cmp  r11, [r11]         ; (388 11 11 0)  final probe, clamped to target
          mov  r10, [rsp]         ; (2 10 4 0)
          mov  r11, [rsp + 8]     ; (2 11 4 8)
          add  rsp, 16            ; (11 4 16)
          ret                     ; (21)
    ```

  - Consecutive probes are at most `4096` B apart, and the last is exactly at `target`, so no page is skipped. The
    existing encoder emits `65` bytes for this body, with `SizeOfProlog = 4` and one `UWOP_ALLOC_SMALL 16`.
  - It is one `IMAGE_SYM_CLASS_STATIC` symbol per object, emitted only when used. It is never exported, address-taken, or
    callable from source, and user code cannot define the name.
- **Canonical Win64 v1 epilogue, in this exact order, at every return:**
  1. Reload each saved `xmm6..xmm15` from its fixed `[rsp + disp]` slot. This is still function body to the unwinder.
  2. `add rsp, frame_sub`. Omitted when `frame_sub == 0`.
  3. `pop` the non-volatile GPRs in reverse push order.
  4. `ret`.
  - **Nothing may appear between steps 2 and 4 except the pops.** `RtlVirtualUnwind` recognizes an epilogue by decoding
    forward from the current instruction. A stray instruction there makes it treat a partly dismantled frame as intact.
  - The static scrub breaks this rule today, because it inserts its register clears directly before `ret`
    (`src/comp/xa_fs_s3_static.aln`, lines 1256-1257). Section 5.8 moves it ahead of step 1.
- **Traps stay inside the function that raises them:**
  - Today inline traps branch to one shared `rt_prim_oob` stub (`ud2`) at the end of `.text`. On Win64 that is wrong for
    a framed function. The faulting PC lies outside the function's `.pdata` range, so the unwinder treats it as a leaf and
    reads the return address from the wrong place.
  - This is not a corner case. At `-O2`, 9 framed leaves in the two audio modules (7 native and 2 plugin) branch there.
  - **Freestanding Win64 has no shared stub.** Each function that can trap has its own cold `ud2` before its end, inside
    its own `.pdata` range, and all of its trap branches target it. Frameless leaves follow the same rule. No Win64
    object **defines** `rt_prim_oob`, and in `inline` mode none refers to it either.
  - In MIR the inline trap block is exactly `(48 "\x0f\x0b")`, the raw bytes of `ud2`. **Op `75` is not `ud2`.** On its own
    it encodes as `F3 90`, which is `pause` (`src/ir/xa_ir_asm_enc.aln`, line 242), and execution continues past it.
  - With `--trap-mode extern` or `sym:NAME`, the cold block is `call <trap symbol>` followed by `ud2`, also inside the
    function. The call makes the function non-leaf, so it gets `out_area` and a normal frame. The trap symbol is an
    undefined import: `rt_prim_oob` for `extern`, and `NAME` for `sym:NAME`.
  - In MIR the external form is the pair `(9 "rt_prim_oob") (75)`. The relocation encoder treats the two as one unit and
    emits `call` followed by `0F 0B` ([`src/obj/xa_obj_macho.aln`](../../../src/obj/xa_obj_macho.aln#L1495-L1503), lines
    1495-1503). Op `75` stands for `ud2` only inside this pair.
- **Return-address slot:** `[entry_rsp .. entry_rsp + 7]` is immutable for the whole function. No store may overlap it,
  directly, through an alias, or through a pointer passed to a callee.
- **The outgoing area belongs to the callee.** Win64 lets a callee overwrite its home space and its stack arguments, so
  everything in `[rsp .. rsp + out_area - 1]` is undefined after a call. No live value may be kept there.
- **No red zone:** Windows may overwrite memory below `RSP` at any time. Any access below the current `RSP`, through any
  register, is rejected except for the probes above.

### 5.4 Return Values, Narrow Widths, and Aggregate / `(values ...)` Rules

- **Scalar returns:**
  - `i64` / `u64` / `ptr` / `c-ptr`: returned in `RAX`.
  - `f32` / `f64`: returned in `XMM0`.
  - Narrow C-ABI returns (Phase W2: `i32` / `HRESULT` / Win32 `BOOL`, `u32`, C99 `bool`) from `extern-c` or
    `call-fn-ptr`: Win64
    leaves upper 32 bits of `RAX` undefined after a 32-bit return (`EAX`) and upper 56 bits undefined after a `bool`
    return (`AL`). Lowering MUST sign-extend `i32`/`HRESULT`/`BOOL` (`movsxd r, eax`), zero-extend `u32`
    (`mov r32, eax`), and mask C99 `bool` (`movzx r32, al`, normalizing `!= 0` to `0`/`1`) immediately on return before
    any 64-bit comparison or arithmetic.
  - Outgoing narrow returns from `.als` to C callers canonicalize `bool` to exact `0` or `1` in `EAX`/`AL`.
- **`void` returns (Phase W2):**
  - Freestanding return types do not include `void` today (`xa-fs-p3-check-ret-policy`,
    [`src/comp/xa_fs_s3_p3.aln`](../../../src/comp/xa_fs_s3_p3.aln#L91-L97), lines 91-97). CLAP needs it for `deinit`,
    `destroy`, `deactivate`, `stop_processing`, `reset`, `on_main_thread`, `params.flush`, and the load hook
    (`adsp_clap_adapter.h` lines 54, 179-188, 253, and 275).
  - Phase W2 adds a `void` return class to source types, MIR headers, signature digests, `c-fn` types, and generated C
    prototypes. A `void` function returns no value, and `rax` and `xmm0` are undefined after a call to it.
  - `void` matches only `void`. A function that returns `i64` is not accepted in a `void` callback field, or the reverse.
- **Aggregate / struct passing:**
  - Under Win64 MS-ABI, aggregates of size `1, 2, 4, 8` bytes pass in a GPR; all other sizes (`3, 5, 6, 7`, or `> 8`
    bytes, such as 12-byte `clap_version_t` or 16-byte `GUID`) pass by hidden caller-allocated pointer.
  - Typed Alien-S passes all structs explicitly by `(ptr S [mut])` or `(slice u8 [mut])` across C boundaries, mapping
    1-to-1 to an 8-byte pointer register/slot on every target (zero hidden-copy ABI surprises).
- **Multi-word `(values T0 T1)` returns (`raw-mv`):**
  - Internal `raw-mv` (`RAX/RDX` / `XMM0..XMM5`) is strictly an internal Alien-S multi-value convention and is NOT
    equivalent to arbitrary SysV aggregate returns (and on Win64 MS-ABI, any C aggregate `> 8` bytes returns via a
    hidden caller-allocated `sret` pointer in `RCX`, shifting all user parameters right by 1 slot).
  - **Contract:**
    - Module-private `def-` leaves on Win64 may continue to use fast internal `raw-mv` ONLY when never address-taken
      and never exposed across any external boundary.
    - Every declared return lane, including `RDX` for a second GPR word, holds its value from its last definition to `ret`.
      The static scrub must not touch any of them (Section 5.8).
    - Reject `raw-mv` fail-closed at **EVERY** external, indirect, or link boundary: public exported `def`,
      `(leaf-addr f)`, `(const-ptr-table ...)`, `(extern-leaf ...)`, `--export-dll`, and `call-fn-ptr` targets,
      directing callers to an explicit out-pointer `(ptr ... mut)` parameter (none of the 12 audio files export
      `(values ...)`). An optional Win64 hidden-`RCX`-`sret` lowering can be added later without changing W1-W3 ABI.

### 5.5 `leaf-addr`, Stored Callbacks, Mixed `.rdata` Exports, and COM/WASAPI Vtable `call-fn-ptr`

- **Reuse S3-1 `leaf-addr` + `call-fn-ptr` (zero invented `def-callback` syntax):**
  - Because every freestanding Win64 `.als` function natively speaks Win64 MS-ABI with zero GC/TC setup, this design
    introduces **no** new `def-callback` surface syntax and directly reuses S3-1 `(leaf-addr f) -> (c-fn ...)` and
    `(call-fn-ptr ...)` ([`alien-s-phase3-zero-c.md`](alien-s-phase3-zero-c.md), lines 256-273).
  - Whenever any `def` or `def-` leaf `f` has its address taken via `(leaf-addr f)` or is referenced in a
    `(const-ptr-table ...)` or static struct initializer, the compiler and `alien-ir-verify` automatically enforce four
    address-taken ABI invariants:
    1. Non-dead-strippable, forbidden from private `raw-mv`, and forbidden from shrunk IPRA clobber assumptions.
    2. Accepts only C-ABI scalar and pointer types (no unimplemented `(values ...)` returns; slice params flattened
       explicitly if permitted by S3-1).
    3. Emits canonical constant-`RSP` `.pdata`/`.xdata` (when non-leaf), normalizes narrow incoming parameters,
       preserves all Win64 non-volatile GPRs and `XMM6..15`, and preserves `DF = 0` and `MXCSR` control bits on every
       normal exit.
    4. Lowered via `lea reg, [rip + f]` (`IMAGE_REL_AMD64_REL32`) in `.text` or `IMAGE_REL_AMD64_ADDR64` in `.rdata`.
- **CLAP heap-stored callbacks, nullable host hooks, and mixed-layout `clap_entry` (Phase W2):**
  - **Stored callbacks & nullable hooks (`adsp_clap_adapter.c` lines 336, 560-572, 598-601):** `struct-layout` gains
    typed `(c-fn (params...) -> ret)` and nullable `(? (c-fn (params...) -> ret))` fields. `adsp_clap_plugin_create`
    stores its ten callbacks into the heap object, and `adsp_clap_process` null-checks `ad->load_hook` before calling it.
  - **Callback lifetimes are bounded by their owner and by the loaded DLL, not by the process:**
    - A `(leaf-addr f)` value points into the DLL image. It is dead after `FreeLibrary`.
    - Callbacks reached through a plugin object are valid from `adsp_clap_plugin_create` until `destroy` returns.
    - The host pointer and `load_hook` belong to the host. They may be used only until `destroy`, and `load_hook` only
      until it is replaced. `ad->load_hook` is a plain field, so it may change only while no `process` call can run.
    - The host must destroy every plugin and call `deinit` before unloading the DLL. The native test checks this order.
  - **Typed `.rdata` struct initializer for all five exported tables:** plain S3-8a `(const-ptr-table ...)` emits raw
    64-bit words
    ([`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md#34-relocated-pointer-tables), lines
    176-189), so it cannot catch a callback with the wrong signature. Phase W2 adds a checked initializer for
    `def-static :const` that mixes scalars and relocations:
    - It covers **all four** extension tables (`audio_ports`, `note_ports`, `params`, `state`) and the 40-byte
      `clap_entry` (`12` B version, `4` B zero padding, and three pointers at offsets `16`, `24`, and `32`).
    - Each `c-fn` field accepts only `(leaf-addr f)` whose ordered parameter and return types match the field. A
      mismatch is a compile error.
    - Each such field produces one `IMAGE_REL_AMD64_ADDR64` relocation. The verifier checks its target and signature.
    - `void` fields such as `params.flush` and `clap_entry.deinit` accept only functions declared `void` (Section 5.4).
    - `clap_entry` is exported with `--export-dll clap_entry:data`. If the initializer is not ready, `clap_entry` and its
      factory may stay in the thin C plugin file (`tests/audio_rt/plugin_shim_test.aln`, lines 103-111). The four
      extension tables have no such fallback.
- **WASAPI / COM indirect vtable calls (`call-fn-ptr`) and facade vs SDK separation (Phase W3):**
  - `call-fn-ptr` lowers through the unified Win64 MS-ABI call classifier: evaluates arguments `pos = 0..3` into
    `RCX/RDX/R8/R9` or `XMM0..XMM3` via cycle-free parallel copies, stores `pos >= 4` into `[rsp + 32 + 8*(pos - 4)]`
    inside `out_area`, loads the typed `(c-fn ...)` pointer into volatile scratch `RAX`/`R10`, requires a dominating
    non-null guard (or explicit null-skip on optional slots), and emits `call rax`/`call r10`.
  - **Portable facade vs real Windows SDK COM vtables:**
    - `ext/audio_rt/windows/adsp_wasapi.als` preserves the compact portable `adsp_wasapi_*_vtbl` facade (zero
      `IUnknown` prefix, capture slots `0 = get_next_packet_size`, `1 = get_buffer`, `2 = release_buffer`, tested
      unconditionally on Linux and `windows-latest` with mock COM).
    - Real Windows SDK COM interop (`audioclient.h`) uses an explicit `IUnknown`-prefixed SDK adapter layer with exact
      SDK slot indices (`IAudioRenderClient`: `GetBuffer = 3`, `ReleaseBuffer = 4`; `IAudioCaptureClient`:
      **`GetBuffer = 3`, `ReleaseBuffer = 4`, `GetNextPacketSize = 5`**; `IAudioClient`: `GetBufferSize = 4`,
      `GetCurrentPadding = 6`, `Start = 10`, `Stop = 11`, `Reset = 12`), verified against real `audioclient.h`
      `offsetof` / vtable slot assertions on `windows-latest` so compact mock slots can never silently alias SDK slots.
  - **SDK adapter stream contract, checked before `Start` and before any borrowed slice exists:**
    - **Capture is shared-mode only.** `IAudioCaptureClient::GetNextPacketSize` is valid only for shared-mode streams,
      and the shim calls it for every packet (`adsp_wasapi.c` line 174). The adapter rejects exclusive mode with capture
      channels. Exclusive render-only streams stay supported. Exclusive capture would need its own path without that call.
    - **Format is negotiated, not assumed.** The adapter accepts only 32-bit IEEE float: `WAVE_FORMAT_IEEE_FLOAT`, or
      `WAVE_FORMAT_EXTENSIBLE` with the IEEE-float subformat and 32 valid bits. The channel count must match, and
      `nBlockAlign` must equal `channels * 4`. Any other format is refused.
    - Slice lengths use the checked product `frames * nBlockAlign`.
    - **Capture and render endpoints have separate capacities.** Each limit comes from `GetBufferSize` on that endpoint's
      own `IAudioClient`. A capture packet may not exceed the capture capacity, and render padding and requests may not
      exceed the render capacity. The current C code reads only the render size (`adsp_wasapi.c` line 116).
    - `AUDCLNT_BUFFERFLAGS_SILENT` means the data is ignored even when `raw` is non-null.
  - **Every acquired buffer is released exactly once:**
    - A `GetBuffer` that returns `S_OK` is followed by exactly one `ReleaseBuffer` on every path.
    - Capture releases `got_frames`, even when the packet is silent, has a null pointer, or fails the capacity check.
      Releasing `0` would return the same packet again.
    - Render releases the acquired frame count after a normal pass, or after a kernel error once the rest of the buffer is
      zeroed.
    - If render `GetBuffer` returns `S_OK` with a null pointer, the adapter releases the **full acquired count** with
      `AUDCLNT_BUFFERFLAGS_SILENT` and never touches the pointer. This applies in every mode. The flag tells the engine to
      play silence without reading the buffer. An exclusive event-driven stream expects the whole buffer each period, so
      a zero-frame release is not safe there.
    - A failed `GetBuffer`, or the success code `AUDCLNT_S_BUFFER_EMPTY`, acquires nothing and is followed by no release.
    - The current C code misses one case: for `S_OK` with a null render pointer it returns without releasing
      (`adsp_wasapi.c` lines 254-261). The `.als` version must not copy that.
  - **Writable `uint8_t **` out-slots, bounded foreign buffer lifetime, and nullable paths (`adsp_wasapi.c` lines
    170-211, 254-284):**
    - `GetBuffer` passes a stack-allocated `(ptr c-ptr mut)` (`&raw` / `&render_raw`) as an out-slot; on `hr == S_OK`,
      when `raw != NULL`, the foreign pointer is wrapped into a bounded borrowed slice of `got_frames * audio_ci * 4`
      (capture) or `avail * co * 4` (render) bytes whose lifetime terminates strictly before `ReleaseBuffer` (never
      stored into `ctx` or returned).
    - `raw == NULL` on silent/discontinuity capture packets and nullable `capture_client_ctl` / optional vtable method
      pointers take explicit null-checked branches without trapping.

### 5.6 `fp-env-enter!` / `fp-env-leave!` and Win64 Non-Volatile `MXCSR`

Under Win64 MS-ABI, the `MXCSR` control bits (`bits 6..15`: DAZ, masks, rounding, FTZ, mask `0xFFC0`) are
**non-volatile**, while the sticky exception status flags (`bits 0..5`, mask `0x003F`) are volatile. Real-time Windows
DAW hosts routinely invoke audio callbacks with FTZ (`bit 15`) and/or DAZ (`bit 6`) set in `MXCSR`.

- Every `(fp-env-enter! save)` (from `S3-8d`,
  [`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md), lines 714-726) saves caller
  `MXCSR` via `stmxcsr` into a non-escaped local frame slot and loads canonical IEEE-754 `0x1F80` via `ldmxcsr` only
  when `(saved & 0xFFC0) != 0x1F80`.
- Every `(fp-env-leave! save)` validates `saved` against conservative mask `0x0000FFBF` on the fast path; whenever bit
  6 (DAZ) is set in `saved`, it executes user-mode `fxsave64` into a 512-byte 16-byte-aligned slot inside the
  function's fixed constant-`RSP` prologue frame (covered by `.pdata`/`.xdata` and 4 KiB probes, zero red-zone use) to
  authenticate hardware `MXCSR_MASK` (falling back to `0x0000FFBF` if `MXCSR_MASK == 0`) and traps before `ldmxcsr` if
  any reserved bit is set, preventing `#GP`.
- **Scopes do not nest.** Phases W2 and W3 reject an `fp-env-enter!` while another scope is open in the same function.
  Each function therefore has at most one saved-`MXCSR` value live at a time, and pairing needs no stack discipline.
- **No other control-word writes.** `ldmxcsr`, `fldcw`, `fxrstor`, and `xrstor` are accepted only inside the exact
  verified enter and leave sequences.
- **Calls inside a scope:** `0x1F80` holds the standard Win64 `MXCSR` control values, so ordinary callees may be called.
  A scope that installs any other value (for example flush-to-zero through a later `with-fp-ctrl`) may call only targets
  that the independent policy lists as accepting modified FP controls.
- **Mandatory normal-exit pairing invariant (post-dominance, not dominance):** on `x86-64-pc-windows-msvc`, every
  `fp-env-enter!` MUST be **post-dominated** by a matching `fp-env-leave!` consuming the exact same live, non-escaped,
  non-overwritten saved-`MXCSR` slot on every normal return path, forbidding any normal `ret` with modified `MXCSR`
  control bits.
- **Explicit foreign-unwind limitation:** Win64 v1 `Flags == 0` `.xdata` unwind records restore GPRs and `XMM6..15`
  only; they do **not** run language-specific FP cleanup handlers. If a foreign C/C++ callee invoked between
  `fp-env-enter!` and `fp-env-leave!` raises a Win32 SEH or C++ exception that unwinds through the `.als` frame without
  returning normally, `MXCSR` is not restored by `.xdata`. Code inside `fp-env-enter!`/`fp-env-leave!` must therefore
  call only non-throwing C/DSP kernels (matching the Section 2.3 non-goal on C++ EH).

### 5.7 Atomic Operations, Pointer Atomics, and Old-Value-Preserving RMW

- **Integer atomics (`u8`/`u16`/`u32`/`u64`):** Typed Alien-S atomics in
  [`src/comp/xa_fs_s3_atomics.aln`](../../../src/comp/xa_fs_s3_atomics.aln#L54-L137) (lines 54-137) lower directly to
  native x86-64 TSO instructions with zero CRT/compiler-rt libcalls (`__atomic_*` libcall count == `0`):
  - loads/stores -> `mov` (`mfence` or `xchg` for `:seq-cst` stores),
  - CAS -> `lock cmpxchg`, XCHG -> `xchg`, XADD -> `lock xadd`, fence -> `mfence`.
  - **`fetch_or` / `fetch_and` old-value preservation:** bare `lock or` / `lock and` **cannot** return the previous
    memory value, and [`ext/audio_rt/native/adsp_gate.c`](../../../ext/audio_rt/native/adsp_gate.c) requires the returned old value (`(__atomic_fetch_or(word, set_bit, __ATOMIC_ACQ_REL) & wait_bit) == 0u`).
    Win64 freestanding MUST preserve the existing CAS-loop lowering `xa-be-x64-emit-bitwise-atomic` in
    [`src/be/x64/xa_be_x64_media_leaf.aln`](../../../src/be/x64/xa_be_x64_media_leaf.aln#L2913-L2932) (lines
    2913-2932), which emits a `lock cmpxchg` loop returning the exact old value in `rax`.
  - **64-bit atomic OR is missing and required for CLAP (Phase W2):** the operator table registers bitwise RMW for `u32`
    only ([`src/comp/xa_fs_s3_atomics.aln`](../../../src/comp/xa_fs_s3_atomics.aln#L74-L83), lines 74-83). The CLAP dirty
    mask is `u64` (`adsp_clap_adapter.c` lines 371, 487, 534, and 582). Phase W2 adds `atomic-fetch-or-u64!` and, for
    symmetry, `atomic-fetch-and-u64!`.
    - The x86-64 lowering above already has a 64-bit arm (`i32-p` nil), so only the frontend and audit entries are new.
    - Every other target must either pass 64-bit tests for `l.xbor` and `l.xband` or reject the new operators.
- **Typed pointer atomics (required for Phase W2 CLAP and Phase W3 WASAPI):**
  - Current `src/comp/xa_fs_s3_atomics.aln` (lines 102-137) constrains atomic pointer operands to unsigned integer
    element types (`u8`/`u16`/`u32`/`u64`), whereas CLAP (`adsp_clap_adapter.c` lines 58, 335, 564, 588, 594) and
    WASAPI (`adsp_wasapi.c` lines 94, 100, 140, 221) perform acquire/release/acq-rel atomic load, store, and exchange on
    `_Atomic(struct adsp_*_active_ctx *) active_ctx`.
  - Phase W2 extends `xa_fs_s3_atomics.aln` with pointer-aware ops (`atomic-load-ptr`, `atomic-store-ptr!`,
    `atomic-xchg-ptr!`, `atomic-cas-ptr!`) carrying nullable typed pointer provenance `(? (ptr S mut))` and C11 memory
    orderings (`:relaxed`..`:seq-cst`), lowering to 64-bit `mov` / `xchg` / `lock cmpxchg` with zero libcalls.
    - The slot must be naturally aligned (8 bytes). A layout that cannot prove this is rejected.
    - A `:seq-cst` store lowers to `xchg`, or to `mov` followed by `mfence`. A plain `mov` is not enough.
    - A non-null check is required before use, but **non-null does not mean alive**.
  - **Lifetime protocol for `active_ctx` (gate and retire), as the C code does today:**
    - The context header may be read after an acquire load, because stopping only moves it to `retired_list`. Headers are
      freed only at teardown (`adsp_clap_adapter.c` lines 256-276, `adsp_wasapi.c` lines 98-111).
    - The slab and buffers may be used only between a successful gate entry and the matching gate exit. They are freed
      only after the gate is closed and drained.
    - A pointer from an atomic load cannot satisfy a buffer access by itself. The access must also be dominated by gate
      admission. Teardown must run with no concurrent callback; that is a host obligation, listed in Section 7.3.

### 5.8 Backend Pipeline and Parameterization of Existing SysV-Hardcoded Passes

Existing x86-64 passes assume SysV registers and `rbp`-based frames. Phase W1 must parameterize or disable every site
below before it emits any Win64 `.obj`.

- **The target must reach the backend and lowering:**
  - `src/comp/xa_comp_mod_freestanding.aln` (lines 2107-2111) builds the backend's module context. For ordinary x86-64
    code it attaches no target, because until now every freestanding x86-64 target used the same ABI. Attach it for Win64.
  - `xa-be-x64-compile-mod-full-opts-fs` in
    [`src/be/x64/xa_be_x64_api_b.aln`](../../../src/be/x64/xa_be_x64_api_b.aln#L1956-L1971) hardcodes
    `(xa-air-ra-target-x64)` at line 1964. It must select `xa-air-ra-target-win64-fs` from the target. The same applies to
    the module loop at line 1953.
  - `xa-air-int-win64-p` in
    [`src/air/xa_air_lower_dual.aln`](../../../src/air/xa_air_lower_dual.aln#L1100-L1104) (lines 1100-1104) decides
    "is hosted Win64" by at most 6 FP argument registers. Slot 28 of the register allocator's target descriptor gives that
    number, as the hosted Win64 target allocates 15 registers too. The freestanding target has its own positional layout,
    so the test excludes it by identity (`xa-air-ra-tgt-win64-fs-p`). The users of the test are in the same file (lines
    1123, 1217, and 1220) and in `src/be/x64/xa_be_x64_leaf.aln` (lines 1421 and 1449).
  - `xa-air-ra-target-x64-for-nhr` ([`src/air/xa_air_ra.aln`](../../../src/air/xa_air_ra.aln#L662-L669), line 667) uses
    the same number.
  - Line 1802 of `xa_be_x64_api_b.aln` installs the volatile XMM candidate list only for hosted leaf clones. Extend it to
    every freestanding Win64 function.

- **One mechanism for frame addressing: a total `rbp`-to-`rsp` rewrite.**
  - Instruction selection writes spills, locals, and incoming stack arguments as `[rbp + disp]`. This happens in:
    - `xa-be-x64-load-gpr`, `xa-be-x64-store-gpr`, and `xa-be-x64-load-xmm` in
      [`src/be/x64/xa_be_x64.aln`](../../../src/be/x64/xa_be_x64.aln#L1167-L1204) (lines 1167-1204);
    - `src/be/x64/xa_be_x64_isel_{a,a2,b,c}.aln`, `src/be/x64/xa_be_x64_term.aln`, and `src/be/x64/xa_be_x64_leaf.aln`;
    - `xa-be-x64-emit-bitwise-atomic` in `src/be/x64/xa_be_x64_media_leaf.aln` (lines 2913-2932).
  - Those files keep emitting that **virtual** form. On freestanding Win64 no `push rbp; mov rbp, rsp` is emitted.
  - `xa_be_x64_fs_win64.aln` runs one mandatory pass that rewrites every `rbp` memory operand and `lea`, for every opcode,
    operand width, and indexed form. With `L` the local-area size rounded up to 16 and `P = 8 * n_pushed_gprs`:
    - `[rbp + d]` with `d < 0` becomes `[rsp + out_area + xmm_save_bytes + L + d]`. Slot alignment modulo 16 is unchanged.
    - `[rbp + d]` with `d >= 16` becomes `[rsp + frame_sub + P + d - 8]`. Stack argument slot 4, at `[rbp + 48]`, becomes
      `[rsp + frame_sub + P + 40]`.
    - `d` in `0..15` (saved `rbp` and the return address), a bare `rbp` register operand, and any opcode the pass does not
      know are errors.
  - The existing `xa-be-x64-rbp-to-rsp-disp8`
    ([`src/be/x64/xa_be_x64_opts_b.aln`](../../../src/be/x64/xa_be_x64_opts_b.aln#L398-L425), lines 398-425) cannot serve
    here. It is an optional size optimization that handles five opcodes, and it leaves other operands on `rbp`.
  - Mid-body `sub rsp` / `add rsp` around external calls and `push` / `pop` temporaries are replaced by `out_area` stores
    and frame slots.
- **Fixed pass order for freestanding Win64:**
  1. Instruction selection in virtual-`rbp` form.
  2. Post-RA passes and `-O2` cleanups that are parameterized for Win64; all others are off. Trap blocks stay local.
  3. Frame layout, canonical prologue and epilogue, and the total `rbp` rewrite.
  4. Static scrub, if the module has statics.
  5. Probe expansion or the `xa_fs_chkstk` call.
  6. Branch relaxation of each function (`xa-relax-code-chunk`) with Win64-aware sizes.
  7. The fixed `xa_fs_chkstk` body is appended if any prologue calls it. It is **not** relaxed: its branches keep their
     `rel32` forms, so its MIR and its `65` bytes match Section 5.3 exactly.
  8. Final MIR audit, `--emit-mir`, independent verification, and encoding. Nothing changes the instructions after step 7.
- **One size function everywhere.** `xa-inst-size-opts` must give the size for relaxation, label placement, relocation
  offsets, function extents, alignment padding, and unwind records. Two shared paths use `xa-inst-size` today, which
  counts op `182` as `3` B instead of `8` B:
  - branch relaxation in [`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln#L1251-L1294) (lines 1257 and 1293);
  - the relocation encoder `xa-fs-x64-enc-reloc-loop-ext` in
    [`src/obj/xa_obj_macho.aln`](../../../src/obj/xa_obj_macho.aln#L1529-L1532) (line 1530), which also calls an encoder
    that rejects op `182`. Win64 must use `xa-enc-inst-raw-opts`.
  - That change must keep the paired trap case at lines 1495-1503. Encoding `(9 "rt_prim_oob")` and `(75)` separately would
    turn the trailing `ud2` into `pause`.
  - With the wrong size, every label and relocation after a probed prologue is off by `5` B per probe.
- **Leaf preparation, `xa-fs-x64-prep-leaves`
  ([`src/comp/xa_comp_mod_freestanding.aln`](../../../src/comp/xa_comp_mod_freestanding.aln#L1367-L1390), lines
  1367-1390).** On Win64:
  - skip `xa-fs-x64-fold-inline-oob` (lines 1190-1201), called at line 1350 and lines 1383-1385. Also skip the
    line 1386 call to `xa-fs-s3-inline-trap-jumps`, which is defined in `src/comp/xa_fs_s3_priv.aln` (lines 761-775). Both redirect traps to
    the shared `rt_prim_oob` stub. Emit the per-function trap block of Section 5.3 instead;
  - skip `xa-fs-x64-insert-clash-probe` (called at line 1387; its code is in `src/obj/xa_obj_macho.aln`, lines 1582-1607). This is the
    probe pass that runs for freestanding x86-64 today. It expects a `push rbp; mov rbp, rsp` frame and writes zeros
    **after** the allocation, which is too late for a Windows guard page;
  - move the relaxation call at line 1389 of `src/comp/xa_comp_mod_freestanding.aln` to step 6 above.
- **Shared helper pools:** two scratch-register helpers used across the backend hand out `rsi` and `rdi` even when the
  allocator reserves them. Individual passes also have their own lists, inventoried under the post-RA passes below.
  - `xa-be-x64-pick-gpr-temp` (`src/be/x64/xa_be_x64.aln`, lines 875-876) uses `'(0 1 2 6 7 8 9 10)`;
  - `xa-be-x64-pick-gpr-temp-fr` ([`src/be/xa_be_leaf_iv.aln`](../../../src/be/xa_be_leaf_iv.aln#L2838-L2845), lines
    2838-2845) uses `'(0 1 2 8 9 6 7)`.
  - **Win64 removes `6` and `7` from both.** Saving and restoring them inside the body is not enough. The unwind record
    would not describe that save, so an exception in between would hand the caller wrong values.
  - Fixed XMM pools have the same problem and must be limited to `0..5`: `src/be/x64/xa_be_x64_leaf.aln` (lines 2762 and
    2878) and `src/be/x64/xa_be_x64_isel_b.aln` (lines 1641-1642).
- **Module statics and return scrubbing
  ([`src/comp/xa_fs_s3_static.aln`](../../../src/comp/xa_fs_s3_static.aln#L1109-L1269)):**
  - `xa-fs-s3-prepare` (line 399) picks the object kind at line 401, where every target that is not Wasm or Apple becomes
    `'elf`. Add `((xa-tgt-coff-p td) 'coff)`.
  - `xa-fs-s3-sc-argregs` (line 1109): Win64 uses `'(1 2 8 9)` (`rcx, rdx, r8, r9`).
  - `xa-fs-s3-sc-seeds` (line 1114): the FP branch at line 1123 leaves `regs` unchanged, which is right for SysV. Win64
    slots are positional, so an FP parameter must also consume one entry of `regs`. Otherwise the scrub tracks the wrong
    registers.
  - `xa-fs-s3-sc-x64` (line 1135): line 1147 recognizes incoming stack pointers only as `[rbp + disp]` with `disp >= 16`.
    After the rewrite they are `[rsp + disp]` with `disp >= frame_sub + 8 * n_pushed_gprs + 40`.
  - `xa-fs-s3-sc-mask` (lines 1266-1269): the caller-saved mask `4038` (`0x0FC6`) includes `rsi` and `rdi`. Win64 uses
    **`3846`** (`0x0F06`: `rcx, rdx, r8..r11`).
  - **The scrub must skip every declared return lane.** The mask excludes only `rax`. A private leaf that returns two GPR
    words has its second word in `rdx`, and the scrub can clear it. This already happens on Linux x86-64: at `-O2`, a
    static-bearing module can produce `lea rdx, ...; xor edx, edx; ret`. Win64 needs the return lanes removed from the
    mask, and the shared code needs its own fix and test.
  - `xa-fs-s3-sc-rewrite` (lines 1251-1263): for `ret` it inserts the scrub directly before the return (lines 1256-1257),
    which would split the canonical epilogue. On Win64 the scrub goes before the first XMM reload, or before `add rsp`
    when there is none. In a push-only frame it goes before the first pop, and in a frameless leaf directly before `ret`.
    Its tail-jump expansion (lines 1258-1260) is unreachable, because Win64 has no tail jumps.
- **Compiler MIR audit
  ([`src/comp/xa_comp_mod_freestanding.aln`](../../../src/comp/xa_comp_mod_freestanding.aln#L663-L716)):**
  `xa-fs-audit-x64-fn-loop` (lines 663-716) takes the target and, on Win64 only:
  - accepts op `182` in a canonical prologue (today it is outside the allowed opcode list);
  - accepts `call xa_fs_chkstk` in a canonical prologue (today line 706 rejects any unknown call target);
  - rejects every branch (ops `5`, `6`, `7`, and `8`) whose target is not a label in the same function. Lines 692 and 697
    accept `rt_prim_oob` today, and lines 698-700 accept sibling tail calls;
  - accepts op `48` only with the exact two bytes `"\x0f\x0b"`. `xa-fs-x64-op-base-p` (lines 564-569) does not list op `48`
    today, so the inline trap block would be rejected. Raw bytes in general stay forbidden.
- **XMM temporaries (`src/be/x64/xa_be_x64.aln`, lines 1157-1164 and 1208):** set frame slot 30 to `'(5 4 3 2 1 0)` and
  slot 28 to `5` on every freestanding Win64 frame, so `xa-be-x64-pick-xmm-temp` never picks `xmm6..xmm15`.
- **Post-RA passes: parameterize or turn off.** Each needs non-volatile GPR mask `61640`, volatile GPR mask `3846`,
  volatile XMM mask `63`, and the virtual frame form. **Any pass not listed here stays disabled on freestanding Win64**
  until it is reviewed and added, so a gap in this list costs speed, not correctness.
  - Passes with their own candidate lists that contain `rsi` and `rdi`:
    - `src/be/x64/xa_be_x64_api.aln` (lines 2376, 2713, and 2779);
    - `src/be/x64/xa_be_x64_opts_a.aln` (lines 738, 1814, 2496, 2567, 2649, 2663, 2726, 2887, and 2888). Line 2496 is in
      `xa-be-x64-avx-try-hyb-pp`. This loop vectorizer already skips Win64 through `xa-be-x64-avx-fn-ok-p`
      (`src/be/x64/xa_be_x64_peep_b.aln`, line 1764). Keep that guard. It reads the module's target, so it works for
      freestanding code only once the target is attached as described above;
    - `src/be/x64/xa_be_x64_opts_a2.aln` (lines 2345 and 2550);
    - `src/be/x64/xa_be_x64_opts_b.aln` (lines 647, 1961, and 1972).
  - `xa-w4rb-try-loop` in `src/be/x64/xa_be_x64_priv.aln` (lines 1116 and 1130-1133) picks from volatile registers only
    when frame slot 28 does not name `xmm15`, so it depends on the XMM temporaries rule above.
  - [`src/be/x64/xa_be_x64_api_b.aln`](../../../src/be/x64/xa_be_x64_api_b.aln#L1598-L1610) (lines 1598-1610 and 1820):
    the raw `rbp` frame matcher and the frameless retry.
  - [`src/be/x64/xa_be_x64_opts_b.aln`](../../../src/be/x64/xa_be_x64_opts_b.aln#L2438-L2444) (lines 342-425, 506-587,
    711-782, and the SysV mask `61448` at line 2444).
  - [`src/be/x64/xa_be_x64_opts_a2.aln`](../../../src/be/x64/xa_be_x64_opts_a2.aln#L1228-L1253) (lines 380-463,
    1228-1253, 1324-1366, and `61448` at line 1696).
  - [`src/be/x64/xa_be_x64_peep_b.aln`](../../../src/be/x64/xa_be_x64_peep_b.aln#L600-L656) (lines 151-154, 600-656,
    811-1011, with `61448` at lines 656 and 988).
  - [`src/be/x64/xa_be_x64_p3.aln`](../../../src/be/x64/xa_be_x64_p3.aln#L79-L84) (lines 79-84, 602-645, 923-1033, 1527,
    and 2009-2112): frame elision and `[rbp + off]` FP forwarding.
- **Independent verifier files:**
  - [`tools/xa_ir_verify.aln`](../../../tools/xa_ir_verify.aln#L2584-L2595):
    - target allowlist (lines 221-239) and dump modes (lines 983-990);
    - external argument masks (lines 1859-1863) and FP inputs, `xmm0..xmm3` on Win64 (lines 2486-2490);
    - call clobbers at lines 2585-2595, which hardcode SysV `4034`, `4038`, and `4039` with all XMM registers.
  - [`tools/ir_verify/xa_irv_mir.aln`](../../../tools/ir_verify/xa_irv_mir.aln#L1503-L1580): dump header (lines 57-69), op
    `182` (lines 474-482 and 1275), and saved registers (lines 1503-1580), which must cover `rbx, rsi, rdi, r12..r15`.
  - [`tools/ir_verify/xa_irv_fs_p3.aln`](../../../tools/ir_verify/xa_irv_fs_p3.aln#L1985-L1995): return classes (line 44),
    opcode effects (lines 409-420), and the stack budget (lines 1911-1996).
  - [`tools/ir_verify/xa_irv_fs_priv.aln`](../../../tools/ir_verify/xa_irv_fs_priv.aln#L384) (lines 384, 1427, 1475, and
    1731) and [`tools/ir_verify/xa_irv_fs_priv_b.aln`](../../../tools/ir_verify/xa_irv_fs_priv_b.aln#L1068) (lines 912,
    1068, and 1135): op `182`, SysV mask `61448`, and dump-mode checks.
  - [`tools/ir_verify/xa_irv_ct_leaf_a64.aln`](../../../tools/ir_verify/xa_irv_ct_leaf_a64.aln#L1756) (lines 1756, 1764,
    1801, 1821, 1853, 2241, 2308-2315, and 2530): summaries that assume `61448` and six GPR arguments.
  - [`tools/ir_verify/xa_irv_fs_static_obj.aln`](../../../tools/ir_verify/xa_irv_fs_static_obj.aln#L618-L624) (lines
    618-624): dispatch COFF to `xa_irv_fs_coff_obj.aln`, only when the command line names a Win64 target.

## 6. CLI Gate, Flag Policy, and Header Surface

### 6.1 Invocations and Complete Gate Changes

Canonical invocations (matching all existing `--alien-s` / `.als` targets):

```sh
alien --target x86-64-pc-windows-msvc --file leaf.als --out-obj leaf.obj --verify-ir
alien --target x86-64-pc-windows-msvc --alien-s --file leaf.aln --out-obj leaf.obj --verify-ir
```

Canonical aliases accepted via `xa-tgt-lookup` (`src/air/xa_air.aln` line 452): `x86-64-pc-windows-msvc`,
`x86_64-pc-windows-msvc`, `x86-64-windows`, `win64`.

Exact gate lift AND missing-guard sites (strictly gated on `--out-obj`, keeping `--out-elf` and `--out-bin` closed):

- [`tools/alien_cli/xa_cli_freestanding.aln`](../../../tools/alien_cli/xa_cli_freestanding.aln#L270):
  - Lines 270-271: replace the blanket Windows rejection with the Win64 policy below.
  - Line 298 (`--section`): add the Windows target to the rejected set.
  - Lines 310-311 (`--tsan-atomics`): reject Windows. The guard checks only outputs and Wasm today.
  - Lines 313-314 (`--allow-tls`): reject Windows.
  - Lines 308-309 (`--allow-wasm-grow` and `--allow-wasm-atomics`) already reject every non-Wasm target.
  - `xac-fs-check-ext-allow` (lines 810-826) compares the caller's import policy with the source using counts only, and it
    passes the **source's** counts to the verifier. On Win64 it must compare ordered slots, return class, and digest, and
    `xac-fs-run-ir-verify` (lines 890-904, with the argument at line 903) must pass the **caller's** policy unchanged. The
    same rule applies to `--allow-extern-c`, `--allow-extern-object`, and `--export-dll`.
  - `xac-fs-ir-verify-argv0` (lines 868-886) does not pass `--trap-mode` to the native verifier today. On Win64 it must
    pass the caller's normalized value, `inline` when the flag is absent.
- [`src/comp/xa_comp_mod_freestanding.aln`](../../../src/comp/xa_comp_mod_freestanding.aln#L1985):
  - Line 1985: admit COFF targets when `--out-obj` is given.
  - Line 2018 (`--section`): add `(xa-tgt-coff-p td)` to the rejected set.
  - Line 2041 calls `xa-fs-at-validate-cli`
    ([`src/comp/xa_fs_s3_atomics.aln`](../../../src/comp/xa_fs_s3_atomics.aln#L581-L587), lines 581-587), which has no
    target argument. Add one so that it rejects `--tsan-atomics` on COFF. Reject `--allow-tls` on COFF here as well.
- [`tools/xa_cli.aln`](../../../tools/xa_cli.aln#L241): **no change.** Lines 241, 262, and 1113 already send `.als` and
  `--alien-s` to the freestanding driver before any hosted check. The hosted conflict checks at lines 874-877 stay as is.
- [`tools/xa_ir_verify.aln`](../../../tools/xa_ir_verify.aln#L338-L341) (lines 221-239 and 338-341): accept
  `--target x86-64-pc-windows-msvc` with `--strict-unpriv --air-file <mir> --obj-file <staged.obj>`.

### 6.2 Positive Allowlist vs Fail-Closed Rejections

- **Allowed flags on `x86-64-pc-windows-msvc --alien-s`:**
  - `--file`, `--quoted-def`, `--out-obj`, `-O1`, `-O2`, `-Os`, `--caps none`, `--json`.
  - `--emit-header`, `--emit-struct-defs`, `--header-size-t`, `--emit-symmap`, `--emit-mir`, `--verify-ir`,
    `--ir-verify-bin`.
  - `--leaf-align <1|4|16|32|64>`, `--sym-prefix`, `--trap-mode <inline|extern|sym:NAME>`,
    `--export-dll <sym[:data],...>` (opt-in `.drectve` DLL exports).
  - `--allow-fp-simd`, `--allow-crc32`, `--allow-isa <list>` (`S3-3`), `--allow-static-mut`, `--allow-extern-leaf`,
    `--allow-extern-c` (`P5`/`S3-1`), `--allow-extern-object` (`S3-8a`), `--emit-leaf-sigs`,
    `--allow-bounded-recursion`, `--max-stack-bytes`.
- **Fail-closed rejections (explicit diagnostics, non-zero exit):**
  - **ELF/flat output flags:** `--out-elf`, `--out-bin`, `--base-addr`, `--phys-addr`, `--rodata-addr`,
    `--rodata-phys-addr`, `--entry`, and `--section` (ELF64-only; rejected on COFF just as on Mach-O64 and Wasm32).
  - **Linux/ELF syscall & kernel flags:** `--allow-syscall` (and `x64-syscall0`, `linux-syscall`, `x64-int-syscall`),
    `--allow-priv-isa`, `--smap`, `--allow-boot-stubs` (and `(attrs hw-isr)`, `(attrs hw-isr-err)`, `x64-iretq-enter!`,
    `x64-sysretq-enter!`, `syscall-entry`, `def-x86-boot32`).
  - **ELF-only TLS / TSan:** `--allow-tls`, `--tls-model`, `--tsan-atomics`.
  - **ELF and Mach-O symbol visibility:** `--hidden`, as in stock and `--lib` builds. PE/COFF has no hidden symbols, and
    globals stay private to the DLL unless `--export-dll` names them.
  - **Non-Windows target or hosted-runtime flags:** `--allow-wasm-grow`, `--allow-wasm-atomics`, `--minos`,
    `--sdk-version`, `--android-api`, `--a64-lse`, `--no-a64-lse`, `--lib`, `--freestanding`, `--acr`, `--otel`, `-g`.

### 6.3 `--emit-struct-defs` MSVC and `clang-cl` Header Compatibility

Updating `xa-fs-p3-hdr-sa-prelude` / `xa-fs-p3-hdr-struct-defs`
([`src/comp/xa_fs_s3_p3.aln`](../../../src/comp/xa_fs_s3_p3.aln#L721-L775), lines 721-775) and `xa-fs-p3-build-header`
([`src/comp/xa_fs_s3_p3.aln`](../../../src/comp/xa_fs_s3_p3.aln#L1733-L1764), lines 1733-1764) ensures every generated
header compiles cleanly with zero warnings under MSVC `cl.exe /W4 /WX` (`/std:c11` and `/std:c++20` with and without
`/Zc:__cplusplus`), `clang-cl /W4 /WX`, `clang`, and `gcc`:

- **Portable alignment macro (`:align A` from `S3-8a`, e.g., `SpscFifo` `:align 128`) and `_MSVC_LANG`:**
  - Emit a guarded `ALIEN_S_ALIGN(n)` prelude choosing:
    - `alignas(n)` under C++11+ (`defined(__cplusplus) && (__cplusplus >= 201103L || (defined(_MSVC_LANG) && _MSVC_LANG >= 201103L))` -- note MSVC leaves `__cplusplus` at `199711L` unless `/Zc:__cplusplus` is passed),
    - `_Alignas(n)` under C11+ (`defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L`, including MSVC `/std:c11`
      and `clang-cl`),
    - `__declspec(align(n))` under MSVC pre-C11 (`defined(_MSC_VER)`),
    - `__attribute__((aligned(n)))` under GNU/Clang C99 (`defined(__GNUC__) || defined(__clang__)`),
    - `#error` otherwise (fail closed).
- **Alignment assertions and MSVC `C4324` padding warning:**
  - Emit `ALIEN_S_ALIGNOF(T)` (`alignof(T)` in C++11+, `_Alignof(T)` in C11+, `__alignof(T)` on pre-C11 MSVC/GNU) and
    assert **`ALIEN_S_ALIGNOF(S) == A`** alongside `sizeof(S)` and every `offsetof(S, field)` under both `cl.exe` and
    `clang-cl` (`sizeof(SpscFifo) == 384`, `offsetof(wr_idx) == 128`, `offsetof(rd_idx) == 256`,
    `ALIEN_S_ALIGNOF(SpscFifo) == 128`).
  - Over-aligned structs trigger MSVC warning **`C4324`** (`structure was padded due to alignment specifier`), which
    fails `/W4 /WX`! Wrap every over-aligned struct definition in `#ifdef _MSC_VER` / `#pragma warning(push)` /
    `#pragma warning(disable: 4324)` ... `#pragma warning(pop)`.
- **Visibility pragma guard (BOTH push AND pop):**
  - `xa-fs-p3-build-header` emits `vis-push` (line 1749) and `vis-pop` (line 1752) independently. Guard **both** with
    `#if (defined(__GNUC__) || defined(__clang__)) && !defined(_WIN32)` so `clang-cl /W4 /WX` on Windows emits zero
    unmatched or ignored visibility-pragma warnings.
- **Packed structs and declarations:**
  - `#pragma pack(push, 1)` / `#pragma pack(pop)` and `ALIEN_S_STATIC_ASSERT` are natively supported by `cl.exe` and
    `clang-cl`.
  - Headers default to plain `extern "C"` declarations (compatible with static `.obj`/`.lib` linking and DLL function
    import thunks; cross-DLL imported data globals remain an explicit non-goal per Section 2.3).

## 7. Verifier and Independent Safety Invariants (`tools/ir_verify/`)

The independent verifier [`tools/xa_ir_verify.aln`](../../../tools/xa_ir_verify.aln) takes its policy strictly from
CLI flags (`--target x86-64-pc-windows-msvc --strict-unpriv [--allow-...] --air-file <mir> --obj-file <staged.obj>`),
never trusting self-attested tags inside the MIR dump or COFF object.

### 7.1 Win64 MIR Policy Invariants (`tools/ir_verify/xa_irv_fs_win64.aln`, proposed)

Building on the existing abstract stack tracking in
[`tools/ir_verify/xa_irv_mir.aln`](../../../tools/ir_verify/xa_irv_mir.aln#L1503-L1580) (lines 1503-1580) and the
`S3-1` verifier rules in [`alien-s-phase3-zero-c.md`](alien-s-phase3-zero-c.md) (lines 256-283):

- **MIR dump authentication:**
  - Emit `(xa-air-mir-dump-v2 "x64-win64-alien-s" ...)` from `xa-fs-build-mir` when targeting Win64 COFF.
  - Verifier requires exact agreement between CLI `--target x86-64-pc-windows-msvc` and dump mode `"x64-win64-alien-s"`
    (rejecting SysV `"x64-alien-s"` dumps under Win64 and rejecting `"x64-win64-alien-s"` under ELF/Mach-O targets).
- **Opcode policy (`tools/ir_verify/xa_irv_mir.aln` lines 474-482 and 1275):**
  - Accept op `182` only for a Win64 target, and only as part of a canonical prologue. Every other use stays rejected,
    which preserves `air-mir-neg-r16-win64-probe-op182`
    ([`tools/ir_verify/xa_irv_selftest.aln`](../../../tools/ir_verify/xa_irv_selftest.aln#L1623), line 1623).
  - Always reject `syscall` (op `53`), `rdgsbase` / `wrgsbase` (ops `177` and `178`), Ring-0 opcodes, `gs:` and `fs:`
    accesses, and any operand that names `rbp`.
  - **Reject every cross-function branch.** The target of ops `5`, `6`, `7`, and `8` must be a label in the same function.
    `rt_prim_oob` may appear in a Win64 dump only as the target of an external trap `call` (op `9`) that is directly
    followed by op `75`, and only when the trap policy in Section 7.2 allows it.
  - **The two trap forms:**
    - inline: `(48 "\x0f\x0b")`, the form `xav-fs-p3-x64-ud2-p` already recognizes
      ([`tools/ir_verify/xa_irv_fs_p3.aln`](../../../tools/ir_verify/xa_irv_fs_p3.aln#L97-L100), lines 97-100). Op `48` with
      any other bytes is rejected.
    - external: the pair `(9 "rt_prim_oob") (75)`, encoded together as `call` and `0F 0B`.
    - Op `75` anywhere else is `pause`. It does **not** end a path, so the code after it is reachable and is checked.
- **Canonical shape (checked first; W1-W5 build on it):**
  - Each function is either a frameless leaf or starts with the exact prologue of Section 5.3, in that order, with
    nothing between its instructions.
  - `RSP` is constant from the end of the prologue to each epilogue. No body instruction writes it.
  - **Every** reachable `ret` ends the exact canonical epilogue. Only the pops may appear between `add rsp, frame_sub`
    and `ret`, and no branch may enter the epilogue after its `add rsp`.
  - `add rsp` and the pops must undo exactly what the prologue did, on every path.
  - A push-only frame (`frame_sub == 0`) has no `sub rsp` and no `add rsp`. An explicit adjustment by `0` is rejected.
  - Either trap form ends a path without an epilogue. It must lie inside the function's own range, with `RSP` at its body value.
- **Private helper `xa_fs_chkstk`:**
  - **The body is checked, not just the name.** At most one function may have this name, and its MIR must equal the
    Section 5.3 body instruction for instruction, apart from local label names. That covers the loop, the final clamp,
    and the `r10` / `r11` save and restore.
  - Its symbol must be `IMAGE_SYM_CLASS_STATIC`. It may not be exported, imported, address-taken, or stored in a table.
  - Its object record must have `SizeOfProlog = 4` and exactly one `UWOP_ALLOC_SMALL 16`.
  - **The only legal call** is `mov eax, frame_sub; call xa_fs_chkstk` directly before `sub rsp, frame_sub`, with the
    same constant in both places. A call anywhere else is rejected.
  - At that call, W2 uses a preserve-all rule in which only arithmetic flags are lost, and W3 requires neither home
    space nor 16-byte alignment. These exceptions apply only because the body has been checked.
- **Invariant W1 (non-volatile GPR identity, return address, and `DF`):**
  - Track `rsp` as an offset from `entry_rsp`, with equal offsets at every CFG join.
  - Track the entry value of `rbx, rsi, rdi, r12..r15`. Matching `push` and `pop` instructions alone prove nothing: a
    store through any alias that overlaps a saved slot destroys that slot's recorded value.
  - **`[entry_rsp .. entry_rsp + 7]` is immutable.** Any store that overlaps it is rejected, including stores through
    copied or derived pointers. A stack pointer whose offset is unknown may not be used for a store.
  - **Pointers passed to callees are bounded borrows:**
    - A stack-derived pointer may be passed only if it was derived from one named local object, and the whole range passed
      lies inside that object. The verifier treats every such pointer as writable unless the checked callee proves it
      read-only.
    - No borrow may overlap the return address, saved GPRs or XMM registers, spills, `out_area`, or a saved `MXCSR`.
    - For calls inside the module, the callee's checked effects must stay inside the ranges it receives. For foreign
      calls, staying inside the object is a trusted obligation (Section 7.3).
    - After any call, the contents of each writable borrow and of `out_area` are unknown.
  - **Every non-volatile GPR written anywhere in a function must have a canonical prologue save** (`push`, with
    `UWOP_PUSH_NONVOL`), and its slot must stay intact until the canonical epilogue pops it.
    - Checking the value at `ret` is not enough. A body that changes `rdi` and puts it back before returning passes that
      check, but an exception in between unwinds with the wrong `rdi`, because no unwind record describes it.
    - A save elsewhere, such as in a spill slot or another register, does not count.
  - Every `ret` requires all entry values restored, an `rsp` offset of `0`, the original return address in place, and
    `DF = 0`. `DF = 0` is also required at every call.
  - A frameless leaf writes no non-volatile register and does not change `rsp`.
- **Invariant W2 (`xmm6..xmm15` identity and call clobbers):**
  - Track the low 128 bits of each register across scalar, SSE, VEX, and EVEX writes.
  - Each written register is saved in the prologue, its slot is never overwritten, and it is reloaded before every
    `add rsp`.
  - A call destroys `rax, rcx, rdx, r8..r11` and every volatile vector lane in Section 5.1: all lanes of registers `0..5`
    and `16..31`, everything above the low 128 bits of `6..15`, and `k0..k7`. The checked `xa_fs_chkstk` prologue call is
    the only exception.
  - Each declared return lane must hold the value the function computed for it. A scrub or any other write between the last
    definition of a lane and `ret` is rejected, so checking that the register is initialized is not enough.
- **Invariant W3 (call sites):** at every direct or indirect call, on every path:
  - `RSP % 16 == 0`, and the 32-byte home space lies inside `out_area` and overlaps nothing else;
  - every register and stack argument the callee expects is initialized with the right class and width, including the GPR
    copies of register FP arguments on variadic calls and, from Phase W2, `0` / `1` for `bool`. An ellipsis `bool` must
    initialize all 32 bits of its slot;
  - an indirect target has verified `(c-fn ...)` provenance with a matching ordered signature, plus a dominating non-null
    test. A non-null test alone is not enough.
- **Invariant W4 (frame size, slots, probes, and prologue length):**
  - All frame slots are disjoint and lie inside `frame_sub`.
  - **`slot_base % 16 == 0`** for every over-aligned and `fxsave64` slot. The size must include the `A - 16` bytes of
    padding, and the base must come from the exact `lea` / `and` pair in Section 5.3.
  - When `frame_sub >= 4096`, the prologue contains exactly the required op-`182` probes or the `xa_fs_chkstk` call.
  - The charged stack is `8 + 8 * n_pushed_gprs + frame_sub` per activation, with the `xa_fs_chkstk` transient handled as
    in Section 5.3. The call-graph total fits `--max-stack-bytes`.
  - The call graph includes indirect calls whose possible targets are known functions in the module. A foreign or
    unresolved call adds its declared bound, or limits the claim to this segment if there is none.
  - Certified recursion still rejects opaque call edges
    ([`tools/ir_verify/xa_irv_fs_p3.aln`](../../../tools/ir_verify/xa_irv_fs_p3.aln#L1964-L1996), lines 1985-1986), and a
    declared bound does not change that.
  - The encoded prologue is at most `255` B. The standalone verifier does not link `src/ir/xa_ir_asm_enc.aln` (it is
    absent from `IR_VERIFY_MODULES`, `Makefile` line 101), so `xa_irv_fs_win64.aln` has **its own size table** with the
    Section 5.3 values: `push`, op `182` (`8` B), `mov eax, imm32`, `call`, `sub rsp`, and op `151`. A test compares the
    table with `xa-inst-size-opts` so the two cannot drift apart.
- **Invariant W5 (incoming slots, no red zone, and FP control):**
  - Each incoming stack argument is read at its exact declared offset and width.
  - No access falls below the current `rsp` through any register. There are two exceptions: op `182` in a canonical
    prologue, and op `388` with destination equal to base (`cmp r, [r]`) inside the checked `xa_fs_chkstk` body.
  - At most one `fp-env` scope is open at a time. Its saved value is never overwritten or leaked, and every normal
    return passes through the matching leave. Control-word writes outside the verified sequences are rejected, and calls
    made with non-standard control values need a policy entry (Section 5.6).

### 7.2 Independent Staged-COFF Object Verifier (`tools/ir_verify/xa_irv_fs_coff_obj.aln`, proposed)

Invoked via `alien-ir-verify --target x86-64-pc-windows-msvc --strict-unpriv --air-file <mir> --obj-file <staged.obj>`,
reusing checked bounds/table parsing from [`lib/binary_mods/pe.aln`](../../../lib/binary_mods/pe.aln#L257-L322) (lines 257-322, 665-735)
without depending on the COFF writer (`src/obj/xa_obj_coff.aln`), and running in strictly
`O(file_bytes + mir_insts + layout_entries + sections + symbols + relocations + unwind_entries)` time using vector and
hash-map indexing:

- **Policy comes only from the command line:**
  - Every invocation passes the exact permissions its input needs: `--allow-fp-simd`, `--allow-static-mut`,
    `--allow-extern-leaf`, `--max-stack-bytes`, and the new `--trap-mode`, `--export-dll`, `--allow-extern-c`, and
    `--allow-extern-object`. The verifier never infers a permission from MIR or object bytes.
  - **Ordered Win64 import signatures.** Today's `--allow-extern-leaf <sym[:ngpr[:gpr|fp[:nfp]]]>` form
    ([`tools/xa_ir_verify.aln`](../../../tools/xa_ir_verify.aln#L1937-L1967), lines 1937-1967) carries only counts. Under
    Win64, `(i64, f64)` and `(f64, i64)` have equal counts but use different registers.
  - Win64 therefore requires `<sym>:win64:<slots>:<ret>:<h16>`. `<slots>` has one letter per positional slot, in order:
    `i` for 64-bit integers and pointers, `s` for `f32`, and `d` for `f64`. Phase W2 adds `w` (`i32`), `u` (`u32`), and
    `b` (`bool`). A slice is `ii`, and an empty list is `-`. `<ret>` uses the same letters, plus `v` for `void` in Phase W2.
    `<h16>` is the expected companion digest, 16 hexadecimal digits. Count-only entries are rejected on Win64.
  - **Phase W2 formats:**
    - `--extern-c-win64 SYM:SLOTS:RET`, beside the plain `--allow-extern-c` flag, is the form that shipped. `SLOTS` codes
      at most 16 positional arguments (`i`, `I`/`U`, `s`/`d`, `h` for `c-ptr`, `pW` for a read-only pointer to `W` bytes,
      and `mW` for an output, or `-` for none), and `RET` is `v` or one of those codes. Variadics and callbacks have no
      Win64 lowering, so there's no trailing `+` and no trusted `stack=` bound. C functions have no companion, so
      there's no digest either.
    - `--allow-extern-object <sym>:win64:<size>:<align>:<ro|mut>:<h16>`. The digest covers the full field layout, so two
      layouts with equal size and alignment are still told apart.
  - **Trap policy: `--trap-mode <inline|extern|sym:NAME>`** is a new verifier flag with the compiler's meaning and the
    default `inline`. MIR always names the trap target `rt_prim_oob`. The policy decides which object symbol that means:
    - `inline`: no external trap symbol and no trap `call` are permitted.
    - `extern`: the only permitted trap import is an undefined `rt_prim_oob`.
    - `sym:NAME`: the only permitted trap import is an undefined `NAME`, and each MIR trap call must have a relocation to
      `NAME`. `NAME` may not also be listed as an ordinary import.
    - In both external modes the trap takes no arguments, does not return, and needs no companion symbol. Every call to it
      must be directly followed by `ud2`.
  - The compiler driver and the standalone verifier use the same parser rules and must reject the same inputs.
- **COFF header, bounds, and overflow-sentinel validation:**
  - `Machine == 0x8664`, `TimeDateStamp == 0`, `SizeOfOptionalHeader == 0`, overflow-checked file offsets for all
    section payloads, relocation tables (validating `IMAGE_SCN_LNK_NRELOC_OVFL` sentinel slot 0 count and excluding
    slot 0 from real relocations), symbol table, and string table.
  - The file header, section table, raw data, relocation tables, symbol table, and string table must **not overlap**, and
    together they must account for every byte of the file. The names over 8 bytes, each with its NUL, must fill the
    string table in symbol order.
- **Exact storage extents:**
  - `.text` consists only of the module's functions, their padding, and `xa_fs_chkstk` when used. There is no shared trap
    stub and no `rt_prim_oob` definition.
  - The verifier re-encodes every MIR instruction from its own table and compares bytes. It does not decode the object, so
    there is no opcode list to keep complete. The verifier self-test checks that table against the compiler's encoder.
  - The size of `.text`, `.rdata`, `.data`, and `.bss` must equal the size computed from the verified layout, not merely
    contain the symbols. For `.bss` this is `SizeOfRawData`, because the section has no file bytes to check.
  - For every symbol, `offset + size` must lie inside its section. The full spans of two symbols may not overlap, and
    bytes between spans must be the declared padding.
  - Offsets alone are not enough: a shortened `.bss` keeps every symbol offset valid while the last object runs past the
    end of the section.
- **Canonical section allowlist, per-symbol alignment, and W^X:**
  - Allow ONLY the canonical sections and exact flags listed in Section 4.2 (`.text`, `.rdata`, `.rdata$ptrs`,
    `.data`, `.bss`, `.xdata`, `.pdata`, optional `.drectve`, and optional `.rdata$xadsig_*` COMDAT companions).
  - Reject any section combining `IMAGE_SCN_MEM_WRITE` (`0x80000000`) and `IMAGE_SCN_MEM_EXECUTE` (`0x20000000`).
  - Verify BOTH section-level `IMAGE_SCN_ALIGN_* >= max_sym_align` AND **per-symbol alignment**
    (`sym_offset % sym_align == 0`) for every static and leaf (explicitly confirming `:align 128` -> `0x00800000`,
    `offset % 128 == 0`, and `.bss` `PointerToRawData == 0`).
- **Exact bijection for symbols, relocations, framed coverage, and `.pdata`/`.xdata` instruction-end `CodeOffset`s:**
  - **Symbol bijection:** exact 1-to-1 match against the verified MIR + static-layout manifest for every defined local
    and global symbol's section, exact byte offset, storage class, and COMDAT/absolute companion attributes; reject
    unauthorized undefined externals and non-zero-`Value` tentative `IMAGE_SYM_UNDEFINED` common symbols.
  - **One meaning per name:** every leaf, static, and table symbol in the MIR must match `[A-Za-z0-9_.-]+` and be unique. It
    must not be the name of a section, an import, the trap target, or `xa_fs_chkstk`, and must not start with
    `xa_leafsig_`. Relocation targets are compared by section number or by ordinary symbol, so a symbol named `.bss` can
    never stand in for the `.bss` section.
  - **Relocation bijection:** exact 1-to-1 match against the verified layout manifest for EVERY relocation's
    `(section, exact_offset, type, exact_target_symbol, exact_inline_addend)` tuple (note
    [`src/obj/xa_obj_coff.aln`](../../../src/obj/xa_obj_coff.aln#L341-L406), lines 341-406, already supplies target,
    addend, and next-instruction details). Allow ONLY:
    - `.text`: `IMAGE_REL_AMD64_REL32`..`REL32_5` (`4..9`),
    - `.rdata` / `.rdata$ptrs` / `.data`: `IMAGE_REL_AMD64_ADDR64` (`1`),
    - `.pdata`: `IMAGE_REL_AMD64_ADDR32NB` (`3`).
  - **`.pdata` / `.xdata` exact instruction-end parity:**
    - Decode every 12-byte `RUNTIME_FUNCTION` in `.pdata` and its `ADDR32NB` relocations to `.text` and `.xdata`,
      enforcing strictly ascending non-overlapping `[BeginAddress, EndAddress)` matching exact MIR function boundaries.
    - Verify exact 1-to-1 bijection between non-leaf functions in MIR (including private `xa_fs_chkstk` when emitted)
      and `.pdata` records, and prove every omitted function is a MIR-verified frameless leaf (`0` RSP delta, `0`
      calls, `0` non-volatile saves).
    - Decode every `UNWIND_INFO` in `.xdata` (`Version == 1`, `Flags == 0`, `FrameRegister == 0`, `FrameOffset == 0`)
      and verify `SizeOfProlog` equals the **exact encoded MIR prologue byte length** (NOT merely a tautological
      `<= 255` check on a decoded byte) and that **every `UNWIND_CODE`'s exact instruction-end `CodeOffset`**,
      `UnwindOp`, `OpInfo`, and slot value matches the encoded instruction boundaries of the verified MIR prologue.
- **`.drectve` strict allowlist & companion-reference check:**
  - Require `.drectve` exactly when the policy has a `--export-dll` entry or the object references an import with a
    companion. Reject it otherwise.
  - Require exact characteristics `0x00100A00`, printable ASCII only, and every whitespace-delimited token matching
    strictly:
    - `/EXPORT:<sym>` targeting a defined external symbol in `.text`,
    - `/EXPORT:<sym>,DATA` targeting a defined external symbol in `.rdata`, `.data`, or `.bss`,
    - `/INCLUDE:xa_leafsig_<sym>_<16hex>` or `/INCLUDE:xa_dsig_<sym>_<16hex>` matching an emitted `IMAGE_SYM_UNDEFINED`
      companion symbol for an authorized imported `extern-leaf` / `extern-object`.
  - **Set equality:** collect the imports that the relocations actually reference, look each one up in the command-line
    policy, and build the expected companion names from the policy digests. That set must equal both the `/INCLUDE:` set
    and the undefined companion symbols. A missing directive is an error, just like an extra one.
  - **Exports get the same check.** The decoded `(symbol, code or data)` pairs from `/EXPORT:` must equal the set in
    `--export-dll`. This holds even when `.drectve` exists only for companions: the export set must then be empty.
  - **Duplicates are rejected first.** A repeated `/INCLUDE:` or `/EXPORT:` token is an error before any set is compared.
  - Reject any `/DEFAULTLIB:`, `/MERGE:`, `/FORCE:`, `/SUBSYSTEM:`, quotes, newlines, or unknown directives.

### 7.3 Trust Boundary

Mirroring [`alien-s-phase3-zero-c.md`](alien-s-phase3-zero-c.md) (lines 157-162):

- `--verify-ir` certifies MIR safety invariants (W1-W5) and exact structural, symbol, relocation, alignment, `.drectve`,
  and `.pdata`/`.xdata` instruction-end `CodeOffset` bijection of the staged COFF `.obj` against the verified MIR +
  layout manifest.
- Every `.text` byte is bound to the verified MIR, because the object verifier encodes each instruction again and compares
  bytes. This trusts that verifier's own encoding table, which `alien-ir-verify --self-test` compares with the compiler's
  encoder.
- The initial contents of `.rdata` and `.data` are **outside** the guarantee. The MIR dump lists the offset, size, and
  alignment of each table and static, but not its bytes, so there is no manifest to compare them with. A changed byte there
  can change a leaf's result, but not which memory it may access: the checks never assume a value for loaded data.
- Foreign C/Win32/COM callees authorized via `--allow-extern-c` or `call-fn-ptr` are trusted to obey Win64 MS-ABI,
  non-retention of `:borrowed` stack pointers, and non-throwing execution inside `fp-env-enter!`/`fp-env-leave!`.
- Foreign callees are trusted to write only inside the objects whose pointers they receive, their own home space, and
  their own stack arguments. In particular, they must not write the caller's return address or saved registers. They are
  also trusted to respect any `stack=` bound in the policy.
- Without a `stack=` bound, the stack budget covers one segment of `.als` code only. Unbounded re-entry through a foreign
  callback can still exhaust the thread's stack.
- Hosts are trusted to destroy plugins and streams only when no callback is running, and before unloading the DLL.

## 8. Dependencies, Phased Implementation, and Disjoint Ownership

### 8.1 Prerequisites

This design uses language forms specified in [`alien-s-phase3-zero-c.md`](alien-s-phase3-zero-c.md) and
[`alien-s-phase3-s3-8-os-unlockers.md`](alien-s-phase3-s3-8-os-unlockers.md) and does not redefine them. The second
document leaves Windows objects to this design (lines 94-96 and 1088-1104), and its `S3-8e` step deletes none of the 12
audio files.

- **On `origin/main` today, and all that Phase W1 uses:**
  - scalar types `i64`, `u64`, `usize`, `isize`, `c-ptr`, `f32`, and `f64`, plus typed pointers and slices;
  - `S3-2` module statics, `S3-5` size and header options, and `S3-7` integer atomics;
  - `call-leaf`, `extern-leaf`, `local-buf`, and `--emit-leaf-sigs`.
- **Not yet on `origin/main` for Windows, needed by Phase W2:**
  - `S3-1`: `extern-c`, `call-fn-ptr`, `alloca-fixed`, `:borrowed`, and `leaf-addr`;
  - the Windows side of `S3-8a`, which has landed for the other targets. Windows objects accept its struct layouts (array
    fields and `:align`) and constant queries, because they need no code or relocation. Until Phase W2, the compiler, the
    verifier, and the CLI reject `const-ptr-table`, `extern-object`, `link-addr`, `link-range`, `(ptr S)`, `:borrowed`,
    `field-at`, `field-at-put!`, `field-slice`, `--allow-extern-object`, over-aligned `--emit-struct-defs` output, and an
    `extern-leaf` in a module with static storage;
  - from this design: `i32`, `u32`, `bool`, and `void` boundary types, typed `c-fn` fields and initializers, 64-bit atomic OR, and
    pointer atomics.
- **Optional, and gating nothing:**
  - `S3-8d` (`fp-env-enter!` / `fp-env-leave!`). Neither the CLAP nor the WASAPI source changes `MXCSR`, so retiring
    them does not depend on it. The Section 5.6 rules apply whenever it is wired in.
  - `S3-3` (wide SIMD and `isa-dispatch`) and `S3-8e` (vector PCM conversions).

### 8.2 Phased Rollout and Module Map

New modules stay Stage-0 compliant and at most `2,900` lines each. Existing files stay within `3,000` lines. Every new
module is added to all `COMPILER_MODULES` / `IR_VERIFY_MODULES` mirrors.

- **Phase W1 -- COFF emitter, Win64 ABI core, verifier, and leaf parity (landed forms only):**
  - *New modules (proposed):*
    - `src/obj/xa_obj_fs_coff.aln`: the COFF writer, including unwind records built from the canonical prologue,
      `.drectve`, companions, and a read-back check.
    - `src/be/x64/xa_be_x64_fs_win64.aln`: positional slot classifier (at most 16 slots), frame layout, the total
      `rbp`-to-`rsp` rewrite, canonical prologue and epilogue, probe expansion, and `xa_fs_chkstk`.
    - `tools/ir_verify/xa_irv_fs_win64.aln`: canonical-shape and helper checks, W1-W5, and the prologue size table.
    - `tools/ir_verify/xa_irv_fs_coff_obj.aln`: the staged-object verifier of Section 7.2.
  - *Edited compiler and verifier files:*
    - CLI and driver: `tools/alien_cli/xa_cli_freestanding.aln` (lines 270-271, 298, 310-311, 313-314, 810-826,
      868-886, and 890-904). `tools/xa_cli.aln` is unchanged.
    - Compiler entry: `src/comp/xa_comp_mod_freestanding.aln` (audit at lines 663-716, `xa-fs-x64-prep-leaves` at lines
      1367-1390, options at lines 1985, 2018, and 2041, and backend target at lines 2107-2111).
    - Target identity in lowering: `src/air/xa_air_lower_dual.aln` (lines 1100-1103).
    - Relocation encoder: `src/obj/xa_obj_macho.aln` (lines 1529-1532).
    - Statics and scrub: `src/comp/xa_fs_s3_static.aln` (lines 401, 1062-1081, 1109, 1123, 1147, 1251-1263, and 1269).
    - Atomics CLI check: `src/comp/xa_fs_s3_atomics.aln` (lines 581-587).
    - Headers: `src/comp/xa_fs_s3_p3.aln` (Section 6.3).
    - Register allocation and backend: `src/air/xa_air_ra.aln` (new target and line 655), `src/be/x64/xa_be_x64.aln`
      (lines 875-876 and 1154-1161), `src/be/xa_be_leaf_iv.aln` (lines 2838-2845),
      `src/be/x64/xa_be_x64_api_b.aln` (lines 1802, 1953, and 1964), and
      `src/be/x64/xa_be_x64_{api,api_b,opts_a,opts_a2,opts_b,peep_b,p3}.aln`. The fixed XMM pools in `xa_be_x64_leaf.aln` and
      `xa_be_x64_isel_b.aln` also change. The files that emit `[rbp + disp]` operands
      (`xa_be_x64_isel_{a,a2,b,c}.aln`, `xa_be_x64_term.aln`, `xa_be_x64_leaf.aln`, and `xa_be_x64_media_leaf.aln`) keep
      doing so. They change only where they adjust `rsp` in the body.
    - Assembly: `src/ir/xa_ir_asm_enc.aln` (Win64-aware sizes in relaxation, lines 1251-1294, and no second probe
      expansion on freestanding Win64).
    - Verifier: `tools/xa_ir_verify.aln` and
      `tools/ir_verify/xa_irv_{mir,fs_p3,fs_priv,fs_priv_b,ct_leaf_a64,fs_static_obj}.aln`.
  - *Audio includes:* no edit is left here, because the five C files already carry the default-off
    `ADSP_USE_WIN64_COFF_OBJ` switch:
    - Each file defines `ADSP_WIN32_INLINE_LEAVES` before its first include only under
      `#if defined(_WIN32) && !defined(ADSP_USE_WIN64_COFF_OBJ)`. Defining `ADSP_USE_WIN64_COFF_OBJ` therefore
      disables the inline copies in the public headers as well as in the C file, and the
      `#if !defined(_WIN32) || defined(ADSP_USE_WIN64_COFF_OBJ)` branch includes the header `--emit-header`
      generated beside the COFF object. Switching the C file alone would not be enough, since C accepts the
      generated prototypes after the inline definitions and the object would never be exercised.
    - The COFF test asserts that every shim object built with the define carries undefined `adsp_s_*` references
      (Section 9), which is what proves the inline copies are really off.
    - The generated header declares plain prototypes with no visibility pragma, because COFF rejects `--hidden`.
    - Without the define, Windows builds compile the same inline C as today.
  - *Existing tests that change because Win64 becomes a valid target:*
    - [`tests/multi_target/freestanding/alien_s_gt6_param_words_test.aln`](../../../tests/multi_target/freestanding/alien_s_gt6_param_words_test.aln#L724-L725)
      (lines 724-725): expect success with `--out-obj`, and add `--out-elf` / `--out-bin` rejections.
    - [`tests/multi_target/freestanding/alien_s_xmod_call_leaf_test.aln`](../../../tests/multi_target/freestanding/alien_s_xmod_call_leaf_test.aln#L844-L848)
      (lines 844-848): expect a valid object with importer companions.
    - [`tests/multi_target/freestanding/alien_s_s3_syscall_test.aln`](../../../tests/multi_target/freestanding/alien_s_s3_syscall_test.aln#L124):
      `linux-syscall` stays rejected, but the messages change. Line 124 expects `invalid --target` from the verifier and
      must expect a dump-mode mismatch. Line 187 expects `--alien-s is not supported` for the Windows entry in line 200
      and must expect the `--allow-syscall` rejection.
    - `freestanding_batch1_test.aln` (line 117) and `freestanding_batch2_test.aln` (line 1095) use hosted
      `--lib --freestanding`, which stays rejected. They must pass unchanged.
  - *Real consumer:* build `lib/audio_rt/adsp_native_leaf_s.aln` (39 leaves) and
    `ext/audio_rt/native/adsp_plugin_leaf_s.aln` (21 leaves), verify the objects, and run them natively with both linkers.
- **Phase W2 -- CLAP and native parity (after `S3-1` and `S3-8a`):**
  - Add `i32`, `u32`, and `bool` boundary types with normalization, `void` returns, the `extern-c` and `extern-object`
    policy formats of Section 7.2, `extern-c`, Win64 variadic duplication,
    `call-fn-ptr`, `leaf-addr`, over-aligned slots, typed `c-fn` fields and initializers, `atomic-fetch-or-u64!`, and
    pointer atomics.
  - Build `adsp_shim_leaf_s.aln` and `adsp_native_core_leaf_s.als` for Windows. The rack takes its blend and state machine from the core leaves, and the shims beside it use the shim leaves.
  - Convert the Windows builds of `adsp_fifo`, `adsp_gate`, `adsp_swap_rack`, and `adsp_clap_adapter`. The CRT formatting
    wrapper `adsp_clap_fmt.c` stays in C (Section 5.2).
  - After the native gate passes with both linkers, delete the inline `_WIN32` leaf copies from the shim headers and stop
    building the four converted C files on Windows. Shared headers stay (Section 8.3).
- **Phase W3 -- WASAPI parity (after Phase W2):**
  - Convert `adsp_wasapi.{c,h}` to `.als`, with the portable facade and the SDK adapter kept separate (Section 5.5).
  - Delete the two C files after the native gate passes with both linkers.

### 8.3 C-Fallback and Shared-Header Retention

- The default Windows build must keep compiling the existing C code until the matching phase passes the native gate under
  **both** `link.exe` and `lld-link`. No `_WIN32` fallback is deleted earlier.
- **Exception: the FIFO.** At the maintainer's request, `adsp_fifo.c` and its inline leaf copies were deleted before that
  gate. Every Windows build now links the COFF object of `adsp_fifo_leaf_s.als`. MinGW and `lld-link` link it, but
  `link.exe` hasn't, and it hasn't run on Windows. `adsp_gate.c` stays, since it calls Win32 and the CRT, and Windows
  leaves have neither `extern-c` nor `call-fn-ptr` yet.
- The default-off `ADSP_USE_WIN64_COFF_OBJ` switch from Phase W1 is already in the C files, and it is the only
  change allowed before that point. A test builds without the define and checks that the preprocessed headers match
  the previous version.
- `adsp_gate.h` stays until every Windows, Android, and Apple user has moved. The FIFO header and the leaf headers are
  generated per build, so they need no retention rule of their own.
- Linux verification and Wine runs never authorize a deletion.

## 9. Verification Matrix

### 9.1 Tier 1 -- Linux Static COFF/PE and Independent Verifier Gate (Every Commit)

New suite `tests/multi_target/freestanding/alien_s_win64_coff_test.aln` (proposed), wired into
[`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln), `make test-mt`, and
[`.github/workflows/multi-target.yml`](../../../.github/workflows/multi-target.yml):

- **Pure-Alien independent verification (no external tools):**
  - *Phase W1 fixtures (landed forms only), at `-O1`, `-O2`, and `-Os`:*
    - `adsp_native_leaf_s.aln`, `adsp_plugin_leaf_s.aln`, and modules with `.data` and `.bss` statics;
    - 0 to 16 mixed `i64` / `f32` / `f64` arguments, and slices that straddle slots 3 and 4;
    - `local-buf` frames from `4,096` to `65,536` B with inline probes;
    - integer atomics, including the old value returned by `u32` atomic OR;
    - owner and importer companions, and code and data exports;
    - **traps:** a framed function with a bounds check, in all three trap modes. No object defines
      `rt_prim_oob`. `inline` objects do not refer to it, `extern` objects import it, and `sym:NAME` objects import only
      `NAME`. In each mode the test reads the object bytes and finds `0F 0B` at the trap, directly after the `call` in the
      two external modes;
    - **sizes:** a probed function followed by an aligned function that has a relocation, with every offset checked;
    - **return lanes:** a private two-GPR return in a module with statics, where word 2 in `rdx` came from a pointer
      register, at every optimization level;
    - **small frames:** a frameless leaf that passes with `--max-stack-bytes 16`, and an odd-push frame with
      `frame_sub == 0`;
    - **many arguments:** 16 arguments under register pressure, which forces scratch registers.
  - *`xa_fs_chkstk` fixture:* the `65,536` B `local-buf` cap keeps ordinary source from reaching the fallback reliably.
    A hand-written MIR fixture with `frame_sub = 131,072` goes through the real probe expansion, encoder, COFF writer, and
    verifier. The same object is used in the native test.
  - *Prologue length boundary:* 18 probes, `sub rsp, imm32`, and 10 `disp32` XMM saves take `249` B. Pushing `r12`,
    `r13`, and `r14` gives exactly **`255` B**, which must stay inline and pass. Adding `rbx` gives **`256` B**, which
    must use `xa_fs_chkstk`. A forged inline `256` B prologue must fail W4.
  - *Phase W2 and W3 fixtures:* narrow types with dirty upper bits, over-aligned statics and slots, typed callback tables,
    indirect calls, variadic calls, 64-bit atomic OR, pointer atomics, `extern-object` companions, and `fp-env` scopes if
    `S3-8d` has landed.
  - *Explicit policy per fixture:* each fixture lists its own verifier flags. For example, a leaf that uses `f64` and one
    import is checked with:

    ```sh
    digest=0123456789abcdef   # expected xa_leafsig digest of mix_leaf
    alien-ir-verify --target x86-64-pc-windows-msvc --strict-unpriv --allow-fp-simd \
      --allow-extern-leaf "mix_leaf:win64:id:d:${digest}" --max-stack-bytes 65536 \
      --air-file leaf.mir --obj-file leaf.obj
    ```

    Each fixture also runs once with each needed permission removed, and that run must fail.
- **Optional LLVM binutils cross-check:**
  - When `llvm-readobj` and `llvm-objdump` are present on `PATH`, cross-checks COFF headers, `IMAGE_SCN_ALIGN_*`,
    `.pdata`/`.xdata` unwind decoding, relocation types/targets/addends, and `.drectve` directives (prints `[SKIP]` if
    tools are absent, never `PASS`).
- **Forged-MIR and forged-COFF negative suite (at least one mutant per rule):**
  - *Canonical shape:* an instruction between `add rsp` and `ret` (including a scrub), a missing pop on one path, a branch
    into the middle of an epilogue, an XMM reload after `add rsp`, a body write to `rsp`, a leftover `rbp` operand, an
    explicit `sub rsp, 0`, and **a framed function that branches to a `ud2` in another function**.
  - *Borrows:* a pointer to the return address, a saved register, or `out_area` passed to a writable parameter; a borrow
    that runs past the end of its local object; and a value kept in `out_area` across a call.
  - *Return lanes:* a scrub that clears `rdx` in a two-GPR return.
  - *W1:* clobbered `rdi` or `rsi`, a saved slot overwritten through a copied pointer, `[entry_rsp]` overwritten directly
    and through an alias, and `std` without `cld`. Also **a framed function that changes `rdi`, restores it before `ret`,
    and has no prologue save for it**, with the old value kept once in a spill slot and once in a volatile register.
  - *W2:* clobbered `xmm6..xmm15`, including through `ymm` and `zmm`, and a volatile register read after a call. When wide
    SIMD is enabled, also the upper lanes of `ymm6` and all of `ymm0` and `zmm16` read after a call.
  - *W3:* missing home space, home space overlapping a spill, misaligned `RSP`, a stack argument missing on one path, and
    an indirect call without typed provenance.
  - *W4:* a missing or misplaced probe, **an over-aligned slot with `slot_base % 16 == 8`**, an over-aligned slot without
    its padding, overlapping slots, and the forged `256` B prologue.
  - *Helper:* `xa_fs_chkstk` called from a body, a constant that differs from `sub rsp`, a changed loop bound, a missing
    final probe, a probe below the target, an unrestored `r10`, and an exported or address-taken helper.
  - *W5:* an aliased red-zone access, a wrong incoming width, nested `fp-env` scopes, a missing leave on one branch, and a
    stray `ldmxcsr`.
  - *COFF storage:* **a shortened `.bss`**, a shortened `.data`, overlapping symbol spans, overlapping file regions, and
    unaccounted bytes at the end of the file.
  - *COFF metadata:* wrong `SizeOfProlog` or `CodeOffset`, missing `.pdata`, wrong symbol alignment, a wrong relocation
    target or addend, writable and executable flags together, and `/EXPORT:fn,DATA` for code.
  - *Imports:* **a missing `/INCLUDE:`**, an extra one, a wrong digest, an undeclared external, and **an import whose
    integer and FP slots are swapped while the counts stay equal**. The last two run through both `alien --verify-ir` and
    the standalone verifier.
  - *Traps:* an import of the wrong trap symbol, an external trap call under an `inline` policy, a trap `call` that is
    not followed by op `75`, an inline trap whose `ud2` is replaced by op `75`, and op `48` with other bytes.
  - *Exports:* a missing, extra, substituted, or duplicated `/EXPORT:`, a duplicated `/INCLUDE:`, and an unauthorized
    export in an object that has `.drectve` only for companions.
  - *Stack budget:* a cycle through a known indirect target, and an opaque call inside certified recursion.
  - *Directives:* `/DEFAULTLIB:`, quotes, and newlines in `.drectve`.
  - *CLI:* each rejected flag in Section 6.2, and `raw-mv` at each public or address-taken boundary.
- **Zero-drift regressions (comparing emitted `.obj` bytes, not test sources):**
  - `+0 B` on `examples/hello_pure.aln`, `Stage-2 == Stage-3`, `make templates-check`, and byte-identical emitted
    `.obj` output on [`win64_coff_test.aln`](../../../tests/multi_target/platforms/win64_coff_test.aln) and
    [`win64_acr_coff_test.aln`](../../../tests/multi_target/platforms/win64_acr_coff_test.aln).
  - Pin hosted Win64 and SysV variadic calls with `double` arguments, both with and without stack arguments, because they
    share code next to the new freestanding path (Section 5.2).

### 9.2 Tier 2 -- Linux Wine 11.22 Debugging Smoke (Optional Fast Iteration Only)

When `clang` (`--target=x86_64-pc-windows-msvc`), `lld-link`, and Wine 11.22 are installed locally on Linux, developers
may cross-link a minimal C ABI harness with the emitted `.obj` and run under Wine for rapid iteration on register
pairing, stack-argument offsets, and `XMM6..15` sentinel checks. Wine results are **informational debugging smoke
only**: Wine never substitutes for MSVC `link.exe`, real Windows `RtlVirtualUnwind`, or native Win32/COM execution,
and never unlocks `_WIN32` C deletion.

### 9.3 Tier 3 -- Mandatory Native `windows-latest` CI Gate

New GitHub Actions workflow `.github/workflows/windows-als-coff.yml` (proposed, modeled on the two-stage Linux
cross-build -> Windows native artifact handoff in
[`.github/workflows/windows-acr.yml`](../../../.github/workflows/windows-acr.yml), jobs `cross-build` (`ubuntu-24.04`, `upload-artifact`) and `native` (`download-artifact`, `path: obj`)):

- **Stage 1 (`cross-build` on `ubuntu-24.04`):** bootstraps the tools, builds every `.als` fixture to `.obj`, `.mir`, and
  `.h`, verifies each object with that fixture's explicit policy flags (Section 9.1), and uploads the results.
- **Stage 2 (`native` on `windows-latest`), two required cells:**
  - **MSVC:** headers and harnesses built with `cl.exe` (`/std:c11` and `/std:c++20`, with and without
    `/Zc:__cplusplus`, `/W4 /WX`), linked with `link.exe /opt:ref /cetcompat`.
  - **LLVM:** the same sources built with `clang-cl` (C11 and C++20, `/W4 /WX`), linked with
    `lld-link /opt:ref /cetcompat`.
  - **C oracles are built with `clang-cl` for both cells.** The existing audio C uses `__atomic_*` builtins
    (`adsp_gate.h`), which `cl.exe` rejects.
- **Phase W1 native tests:**
  - **Linkage proof:** audio tests are built with `ADSP_USE_WIN64_COFF_OBJ`, which disables `ADSP_WIN32_INLINE_LEAVES`.
    The test asserts that `dumpbin /symbols` or `llvm-nm` shows undefined `adsp_s_*` references in every shim object
    and the matching definitions in the `.als` object, so a build that quietly kept the inline copies fails. The
    inline `_WIN32` copies are built in
    a separate, renamed file, as in
    [`tests/audio_rt/plugin_shim/native_checks.aln`](../../../tests/audio_rt/plugin_shim/native_checks.aln#L345-L356).
  - **Audio oracles:**
    - all 39 native leaves are compared bit for bit with their Windows inline C versions;
    - only **7** of the 21 plugin leaves have a Windows inline version, and those are compared with it;
    - the other **14** plugin leaves are compared with outputs recorded from the POSIX build for the same inputs.
  - **Register preservation:** an assembly caller fills every non-volatile GPR and `xmm6..xmm15` with known values and
    checks them after each call. It sets a non-default `MXCSR` (`0x9FC0` if `MXCSR_MASK` from `fxsave64` shows DAZ
    support, otherwise `0x9F80`) and compares control bits only (`0xFFC0`).
  - **Arguments:** 0 to 16 mixed `i64` / `f32` / `f64` slots, slices across slots 3 and 4, and `f64` in slot 4.
  - **Large frames:** a fresh thread with a small initial stack commit runs `4,096`, `16,384`, and `65,536` B frames with
    inline probes, and the `131,072` B `xa_fs_chkstk` fixture object.
  - **Unwinding at every instruction:** single-step each function and call `RtlLookupFunctionEntry` and
    `RtlVirtualUnwind` at every PC, as in
    [`bench/leaf_cabi/win64_unwind_live.py`](../../../bench/leaf_cabi/win64_unwind_live.py) (lines 5-7 and 856-880).
    Check `RIP`, `RSP`, all non-volatile GPRs, and `xmm6..xmm15`. Cover prologue, body, epilogue, statics with a scrub,
    and `xa_fs_chkstk` with both odd and even push counts.
  - **Trap unwinding:** a framed leaf with saved registers fails a bounds check and raises an illegal-instruction exception
    at its own `ud2`. A structured exception handler in the C caller catches it and checks that `RIP`, `RSP`, and every
    non-volatile register were recovered. The unwinder is also checked at the `ud2` itself.
  - **Companions:** links with a missing owner companion or a mismatched `xa_leafsig_*` digest must fail with both
    linkers.
  - **CET:** `dumpbin /headers` must show the CET-compatible flag. This checks the header only, not a hardware shadow
    stack.
- **Phase W2 native tests:**
  - Narrow arguments and returns with dirty upper bits, in registers and on the stack, for `i32`, `u32`, `bool`, and Win32
    `BOOL`.
  - A variadic call whose first stack argument is an ellipsis `bool`, with the upper three bytes of that slot filled with
    `0xFF` beforehand. The C callee reads it with `va_arg(ap, int)` and must see `0` or `1`. Repeat it in a register slot.
  - Variadic calls with named and ellipsis `double` arguments, indirect calls, nested callbacks, and `:align 64` slots
    (including unwinding at every PC).
  - `xa_dsig_*` mismatches must fail to link with both linkers.
  - 64-bit atomic OR and pointer atomics under contention.
  - `value_to_text` and `text_to_value` compared with UCRT on a fixed corpus: rounding ties, exponent switches,
    infinities, NaNs, every `cap` from `0` to the full length plus one, and the `"C"` locale. Repeat the corpus with
    upward and downward rounding, and check that the caller's FP controls are unchanged afterwards.
  - A typed `params.flush` initializer with a `void` function runs, and one with an `i64` function fails to compile.
  - Re-entry: `.als` calls C, which calls back into `.als`. One case has a fixed depth and a declared `stack=` bound. One
    has no bound, and the verifier must report a per-segment budget only.
  - A real `.clap` DLL through a full host round trip: load, `init`, factory, create, activate, process, parameters,
    state, deactivate, destroy, `deinit`, and unload, in that order.
- **Phase W3 native tests:**
  - The portable facade with its mock, on every run.
  - **SDK-shaped dispatch, on every run and without audio hardware:** a fake object built from the vtable structs in the
    real `audioclient.h` records which slot is called. The SDK adapter must reach `GetBuffer`, `ReleaseBuffer`, and
    `GetNextPacketSize` at capture slots `3`, `4`, and `5`, and the correct render and client slots.
  - **Release sequences:** the same fake object records every call. Each acquired buffer must have exactly one release with
    the required frame count, for normal, silent, oversized, and null-pointer packets and for a kernel error. An empty or
    failed `GetBuffer` must have none. Capture and render use different capacities.
  - **Mode-aware mock:** the fake object knows its share mode. In exclusive event-driven mode it rejects a render release of
    any count other than the full buffer, including zero. The null-pointer case must release the full count with the
    silent flag in both shared and exclusive mode.
  - Refused inputs: exclusive mode with capture, 16-bit or non-float formats, a wrong channel count, and a wrong
    `nBlockAlign`. Also cover silent packets, null buffers, and `AUDCLNT_S_BUFFER_EMPTY`.
  - A live endpoint smoke test, with an explicit `[SKIP]` when the runner has no audio device.
- **If `S3-8d` lands,** `fp-env` tests join the matrix of the current phase. They do not gate any deletion.

## 10. Alternatives Considered

- **Alternative 1: Extend `lib/audio_rt/x64_mods/x64_obj_coff.aln` instead of `src/obj/xa_obj_coff.aln`.**
  - *Rejected:* `lib/audio_rt/x64_mods/x64_obj_coff.aln` is a domain-local Audio IR kernel emitter that does not speak
    AIR-L, Typed Alien-S source forms, module statics, `extern-c`, or `alien-ir-verify`. Building freestanding COFF in
    `src/obj/` serves every Windows `.als` consumer across the repo.
- **Alternative 2: Keep SysV x86-64 codegen internally and wrap every `.als` export in a Win64 trampoline.**
  - *Rejected:* adds 30-50 cycles of register shuffling and `XMM6..15` save/restore to every real-time audio callback,
    breaks direct `leaf-addr` / `const-ptr-table` CLAP and COM callbacks, and complicates SEH unwinding across nested
    `.als` -> COM -> `.als` calls. Native Win64 MS-ABI codegen is simpler, faster, and cleaner to verify.
- **Alternative 3: Use dynamic `and rsp, -A` with `UWOP_SET_FPREG` for `:align 32|64` frames.**
  - *Rejected (Round 1 convergence):* dynamic `and rsp, -A` shifts `RSP` below fixed `XMM6..15` saves, adds up to
    `A - 16` bytes of unprobed stack depth if `sub rsp` was gated only on the immediate, and requires non-canonical
    `mov rsp, rbp` epilogues that violate Win64 v1 epilogue recognition. Constant-`RSP` padding (`aligned_sz + (A - 16)`
    + `lea`/`and reg, -A`) keeps every frame 100% canonical and unwindable with zero `SET_FPREG` complexity.
- **Alternative 4: Emit dynamic `sub rsp` / `add rsp` around each outbound call site.**
  - *Rejected:* Windows x64 SEH requires `RSP` to remain constant after the prologue unless a frame pointer is
    established. Pre-allocating the fixed `out_area` in the single prologue `sub rsp` eliminates per-call stack
    adjustments and keeps unwinding exact at every PC.
- **Alternative 5: Rely solely on external `.def` files (no `.drectve`) or omit importer `/INCLUDE:` witnesses.**
  - *Rejected:* external `.def` files drift across plugin builds, and owner-only companion definitions without live
    importer `/INCLUDE:` references are silently ignored by `/OPT:REF` on layout/ABI mismatch. Strict allowlisted
    `.drectve` (`/EXPORT:` + `/INCLUDE:xa_(leafsig|dsig)_*`) solves both cleanly and fail-closed.
- **Alternative 6: Emit full PE `.exe`/`.dll` images directly without `link.exe`/`lld-link`.**
  - *Rejected:* freestanding `.als` objects are designed to link into host C/C++/Rust applications, plugins, and Win32
    import libraries (`kernel32.lib`, `ole32.lib`, `avrt.lib`). Delegating final linking to `link.exe`/`lld-link`
    matches stock Win64 and Win64 ACR and guarantees full ecosystem compatibility.

## 11. Risk Register

- **R1: Prologue size exceeding the 255-byte `UNWIND_INFO.SizeOfProlog` ceiling or probe/verifier divergence.**
  - *Impact:* invalid `.xdata` causes Windows SEH unwind failure, or double expansion breaks MIR-to-object parity.
  - *Mitigation:* exact byte counts from `xa-inst-size-opts`, an independent size table in the verifier, one probe
    expansion before MIR verification, the `xa_fs_chkstk` fallback when `L_inline > 255`, and tests at `255` and `256` B.
- **R2: Silent `XMM6..15` or `RDI`/`RSI` corruption via SysV-hardcoded passes or wide SIMD.**
  - *Impact:* corrupts host DAW/Win32 state intermittently under real Windows workloads.
  - *Mitigation:* `xa-air-ra-target-win64-fs`, frame slot 30 `'(5 4 3 2 1 0)`, complete parameterization / fail-closed
    gating of `xa-fs-s3-scrub-rets` (`3846`) and all `xa_be_x64_{api_b,opts_b,opts_a2,peep_b,p3}` passes (Section 5.8),
    value-identity verifier invariants W1-W2, and native `windows-latest` sentinel + per-PC unwind tests.
- **R3: MSVC `cl.exe` vs `clang-cl` divergence on generated `--emit-struct-defs` headers.**
  - *Impact:* silent struct layout mismatch on `:align 128` (`SpscFifo`, `adsp_wasapi_active_ctx`), `C4324` failure
    under `/W4 /WX`, or unmatched visibility pragmas.
  - *Mitigation:* `ALIEN_S_ALIGN(n)` with `_MSVC_LANG`, `ALIEN_S_ALIGNOF(T)` static assertions, `C4324` pragma guards,
    `!defined(_WIN32)` on BOTH `vis-push` and `vis-pop`, tested under `cl.exe` and `clang-cl` `/W4 /WX` in C11 and
    C++20 modes.
- **R4: Upper-bit garbage in narrow C-ABI inputs/returns (`HRESULT`, `u32`, C99 `bool`, Win32 `BOOL`).**
  - *Impact:* comparing raw 64-bit registers against `0` or negative `HRESULT` codes fails intermittently.
  - *Mitigation:* unconditional entry normalization on incoming register + stack narrow params, return narrowing on
    `extern-c`/`call-fn-ptr`, outgoing `bool` `0`/`1` canonicalization, explicit C99 `bool` vs Win32 `BOOL` typing,
    and dirty-upper-bit tests on `windows-latest`.
- **R5: WASAPI mock-facade vs Windows SDK COM vtable slot mismatch (`IAudioCaptureClient` `0/1/2` vs `3/4/5`).**
  - *Impact:* mock tests pass while real Windows COM dispatch jumps to the wrong method (`IUnknown::QueryInterface`).
  - *Mitigation:* strict separation between the portable mock facade and the `IUnknown`-prefixed SDK COM adapter layer
    (Section 5.5), verified with an SDK-shaped dispatch test that needs no audio device (Section 9.3).
- **R6: `RtlVirtualUnwind` failure across prologue/epilogue PCs or foreign exception unwinding through `fp-env-enter!`.**
  - *Impact:* crash or broken stack trace under Windows exception dispatch, or unrestored host `MXCSR`.
  - *Mitigation:* constant-`RSP` frames + canonical Win64 v1 epilogues + deferred tail jumps + per-PC single-step
    `RtlVirtualUnwind` testing (`bench/leaf_cabi/win64_unwind_live.py` methodology), and explicit non-throwing kernel
    contract for `fp-env-enter!`/`fp-env-leave!`.
  - *Also:* traps never leave the faulting function (Section 5.3), so a failed bounds check unwinds like any other fault.
- **R7: Premature deletion of `_WIN32` C fallbacks or shared cross-platform audio headers.**
  - *Impact:* breaks Windows, Android, or Apple audio builds.
  - *Mitigation:* hard retention guardrail (Section 8.3) requires passing native `windows-latest` CI under BOTH
    `link.exe` and `lld-link` (with proven `.obj` linkage via `-DADSP_USE_WIN64_COFF_OBJ=1`) before removing `_WIN32`
    fallbacks, and keeps shared headers until W3 + Android/Apple migrate.
