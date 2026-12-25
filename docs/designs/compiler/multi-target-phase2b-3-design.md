# Alien Multi-Target Phase 2B & Phase 3 Design: Apple Parity, Android NDK, WebAssembly, Windows x64, FFI v2, Exact PoC & Persistent Perf/Debug Swarm

- **Status**: Approved (unanimous, Round 4).
- **Baseline**: `origin/main` (`fb91f59c`, containing Phase 1 ELF64 `.o` + C-ABI `!ffi` + Phase 2A Apple Silicon Mach-O `.o` + `libSystem` PAL from `8e694588`).
- **Non-Negotiable Invariants**:
  1. Default static zero-libc Linux ELF64 executables (`--out-elf`) stay bit-for-bit unaffected (zero libc, zero new syscalls, exact Stage-2 == Stage-3 fixed point).
  2. All `src/` compiler modules obey Stage-0 rules: `xa-` prefix, zero non-tail direct self-recursion, zero src/tools name collisions, pure Alien-S v2 / Lisp, `make templates-check`, `make render-src`, `./tools/scripts/sync-doc-links.aln --check`.
  3. **Alien-First Scripting Rule (`AGENTS.md`)**: new orchestration scripts (`tools/scripts/mt-swarm.aln`, `tools/scripts/build-xcframework.aln`) are executable Alien scripts (`#!/usr/bin/env alien-run`), NOT `.sh`.
  4. **Optional-Tool Policy**: every external tool check (`node`, `bun`, `clang`, `llvm-readobj`, `llvm-objdump`, `cargo`) preflights availability and prints `[SKIP] <check>: <tool> not found` when absent; never silently omits or misreports a check as passing.
  5. Zero Apple private SPIs and zero raw `svc` in any Apple Mach-O object; strict iOS compile-time rejection of `!jit`, `!exec`, `--out-elf`, and non-`--lib`, verified at emission level via `llvm-nm -u` and `llvm-objdump -d`.
  6. Parallel workers respect the **16-worker budget (12 core + 4 reviews)**, use session-unique scratch dirs (`/tmp/alien-mt2-<session>/`, `/tmp/alien-mt-swarm-<session>/`), and push topic branches ONLY via explicit `refs/heads/<topic>:refs/heads/<topic>` refspecs.

<a id="1-unified-target-descriptor-table--exact-44-module-list-srcxa_airaln-makefile"></a>
## 1. Unified Target Descriptor Table & Exact 44-Module List (`src/air/xa_air.aln`, `Makefile`)

### 1.1 Named Capability Constants (Eliminating Magic Masks)

`src/air/xa_air.aln` defines named capability masks from the canonical bits (`io=1`, `fs-ro=2`, `fs-rw=4`, `net=8`, `exec=16`, `actors=32`, `jit=64`, `try=128`, `dyn=256`, `ffi=512`), with a self-test asserting `xa-air-cap-bit` consistency:

- `CAP-DENY-IOS` = `16 | 64` = **`80`** (`!exec | !jit`); `CAP-DENY-WIN64` = `64` = **`64`** (`!jit`, until Win64 JIT W^X is added).
- `CAP-DENY-ANDROID` = `16 | 32 | 64` = **`112`** (`!exec | !actors | !jit`, fail-closed until Android runtime tests prove those subsystems).
- `CAP-DENY-WASM-UNKNOWN` = `2 | 4 | 8 | 16 | 32 | 64` = **`126`** (`!fs-ro | !fs-rw | !net | !exec | !actors | !jit`).
- `CAP-DENY-WASM-WASI` = `8 | 16 | 32 | 64` = **`120`** (`!net | !exec | !actors | !jit`; permits `!io`, `!fs-ro`, `!fs-rw`, `!try`, `!dyn`, `!ffi`).

### 1.2 Ten Canonical Target Descriptors (`xa-tgt-lookup`)

8-tuple `(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)`. Kernel-common (`"linux-kernel"`) and glibc-userland (`"linux-glibc"`) tags are **explicitly split** so Android NEVER silently inherits glibc-specific routines. Per target: aliases; `isa` / `os` / `obj-fmt` / `sym-pfx` / `macho-plat` / `caps-deny`; `impl-chain`.

- **`x86-64-linux`** (`x86_64-linux`, `x86-64`): `"x86-64"` / `"linux"` / `"elf64"` / `""` / `0` / `0`; `("x86-64-linux" "linux-glibc" "linux" "linux-kernel" "x86-64" "portable")`.
- **`aarch64-linux`** (`arm64-linux`, `aarch64`): `"aarch64"` / `"linux"` / `"elf64"` / `""` / `0` / `0`; `("aarch64-linux" "linux-glibc" "linux" "linux-kernel" "aarch64" "portable")`.
- **`aarch64-apple-darwin`** (`aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`): `"aarch64"` / `"darwin"` / `"macho64"` / `"_"` / `1` / `0`; `("aarch64-apple-darwin" "darwin" "apple" "aarch64" "portable")`.
- **`aarch64-apple-ios`** (`arm64-ios`): `"aarch64"` / `"ios"` / `"macho64"` / `"_"` / `2` / `80`; `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`.
- **`aarch64-apple-ios-sim`** (`arm64-ios-sim`): `"aarch64"` / `"ios-sim"` / `"macho64"` / `"_"` / `7` / `80`; `("aarch64-apple-ios-sim" "ios-sim" "ios" "apple" "aarch64" "portable")`.
- **`aarch64-linux-android`** (`aarch64-android`, `arm64-android`, `android-arm64`): `"aarch64"` / `"android"` / `"elf64"` / `""` / `0` / `112`; `("aarch64-linux-android" "android" "linux-kernel" "aarch64" "portable")`.
- **`x86-64-linux-android`** (`x86_64-linux-android`, `android-x64`): `"x86-64"` / `"android"` / `"elf64"` / `""` / `0` / `112`; `("x86-64-linux-android" "android" "linux-kernel" "x86-64" "portable")`.
- **`x86-64-pc-windows-msvc`** (`x86_64-pc-windows-msvc`, `x86-64-windows`, `win64`): `"x86-64"` / `"windows"` / `"coff64"` / `""` / `0` / `64`; `("x86-64-pc-windows-msvc" "windows" "x86-64" "portable")`.
- **`wasm32-unknown-unknown`** (`wasm32`, `wasm32-web`): `"wasm32"` / `"wasm"` / `"wasm32"` / `""` / `0` / `126`; `("wasm32-unknown-unknown" "wasm32" "portable")`.
- **`wasm32-wasi`** (`wasm32-wasip1`): `"wasm32"` / `"wasi"` / `"wasm32"` / `""` / `0` / `120`; `("wasm32-wasi" "wasi" "wasm32" "portable")`.

Target predicates in `src/air/xa_air.aln`:

- Existing `xa-tgt-linux-p` stays `(equal (nth 2 td) "linux")` (pure GNU/static Linux). New `xa-tgt-android-p`: `(equal (nth 2 td) "android")`.
- New `xa-tgt-linux-kernel-p`: `(or (xa-tgt-linux-p td) (xa-tgt-android-p td))`, used wherever Linux syscall numbers / ELF64 `ET_REL` apply (all existing `xa-tgt-linux-p` call sites audited in Wave 0).
- New `xa-tgt-windows-p`: `(equal (nth 2 td) "windows")`; `xa-tgt-win64-abi-p`: `(and (xa-tgt-x64-p td) (xa-tgt-windows-p td))`.
- New `xa-tgt-tc-r15-p`: `(or (xa-tgt-win64-abi-p td) (and (xa-tgt-x64-p td) (xa-tgt-android-p td)))`, pinning `r15` as `TC` base on BOTH Windows x64 (TEB-safe) AND `x86-64-linux-android` (avoids `arch_prctl` `SIGSYS` under Android seccomp when `FSGSBASE` is disabled).
- New `xa-tgt-wasm-p`: `(equal (nth 1 td) "wasm32")`; `xa-tgt-wasi-p`: `(equal (nth 2 td) "wasi")`; `xa-tgt-elf-p`: `(equal (nth 3 td) "elf64")`; `xa-tgt-coff-p`: `(equal (nth 3 td) "coff64")`.

### 1.3 Exact `COMPILER_MODULES` List (40 Existing + 4 New = **44 Stage-0 Modules**)

- Rebase note (2026-12-04): Wave 0 was written against 33 modules (37 with the 4 new ones).
  - `Makefile:19` then listed `ir_asm`, `obj_elf`, `obj_macho`, `stdlib`, `stdlib_embed`, `air`, `air_lower`, `ffi_abi`, `air_rt`, `air_rt_pal`, `air_rt_w1_num`, `air_rt_w1_data`, `air_rt_w1_sys`, `air_rt_w2_sb`, `air_rt_w2_par`, `air_rt_x64_tmpl`, `air_opt`, `air_ra`, `be_x64`, `be_a64`, `comp_analysis`, `comp_mod`, `acr_driver`, `acr_x64_switch`, `acr_a64_switch`, `acr_links`, `acr_runtime`, `acr_dirty_io`, `acr_reactor`, `acr_par`, `acr_pass`, `acr_compile`, `acr_compile_a64`.
  - origin/main `e027ceb` then split `xa_air_rt_x64_tmpl.aln` into a reader plus 7 generated shards (`xa_air_rt_x64_tmpl_{core,num,data,sys,sb,par,pal}.aln`), so main has 40 modules and the rebased Wave 0 base **44**; the 4 new modules keep the positions below.
- **4 new Stage-0 modules** in exact dependency order:
  1. `src/obj/xa_obj_coff.aln` (immediately after `obj_macho.aln`): PE/COFF x86-64 `.obj` + `.pdata`/`.xdata` SEH unwind writer.
  2. `src/obj/xa_obj_wasm.aln` (immediately after `obj_coff.aln`): WebAssembly binary (`.wasm`) module encoder.
  3. `src/xa_air_rt_pal_win.aln` (immediately after `air_rt_pal.aln`): Win32 PAL routines (`(windows ...)` impls, zero POSIX/syscall refs).
  4. `src/be/wasm/xa_be_wasm.aln` (immediately after `be_a64.aln`): verified AIR-L -> Wasm32 compiler + shadow-stack Cheney copying GC + WASI/host FFI bridge.
- In Wave 0 all 4 start as no-op Stage-0 stubs (`xa-*-stub` returning `nil`), registered in `Makefile`, `tools/xa_cli.aln`, `tools/xa_self_test.aln`, `tools/xa_run_tests.aln`, and verified to pass exact **Stage-2 == Stage-3** + Phase 0 BEFORE Wave 1 starts.

## 2. Track A: Phase 2B: macOS & iOS Runtime Parity + CI Workflow

<a id="21-complete-apple-pal-audit--replacements-srcxa_air_rt_palaln-srcxa_air_rtaln-srcxa_air_rt_w1_sysaln-srcxa_air_rt_w2_paraln"></a>
### 2.1 Complete Apple PAL Audit & Replacements (`src/air/rt/xa_air_rt_pal.aln`, `src/air/rt/xa_air_rt.aln`, `src/xa_air_rt_w1_sys.aln`, `src/air/rt/xa_air_rt_w2_par.aln`)

Every `-PAL_ENOSYS` / Apple branch in `src/xa_air_rt*.aln` is replaced with public `libSystem` implementations (zero private SPIs, zero raw `svc`):

1. **`newfstatat` & `statx` (`rt_pal_sys_fstatat`, `rt_pal_sys_statx`)**: call `_fstatat(darwin_dirfd, path, darwin_stat_144, darwin_flags)` with `AT_FDCWD (-100 -> -2)` and `AT_SYMLINK_NOFOLLOW (0x100 -> 0x20)`.
   - Reads arm64 Darwin 144-byte `struct stat` (`st_mode@4:u16`, `st_nlink@6:u16`, `st_ino@8:u64`, `st_uid@16:u32`, `st_gid@20:u32`, `st_atimespec@32:i64/i64`, `st_mtimespec@48:i64/i64`, `st_ctimespec@64:i64/i64`, `st_size@96:i64`; verified by `static_assert`/`offsetof` in Apple CI).
   - Translates into the **AArch64 Linux** layouts `xa_air_rt_w1_sys.aln` expects: `struct stat` (`st_ino@8:u64`, `st_mode@16:u32`, `st_nlink@20:u32`, `st_uid@24:u32`, `st_gid@28:u32`, `st_size@48:i64`, `st_atime@72:i64`, `st_mtime@88:i64`, `st_ctime@104:i64`).
   - `struct statx` (Linux): `stx_mask@0:u32`, `stx_nlink@16:u32`, `stx_uid@20:u32`, `stx_gid@24:u32`, `stx_mode@28:u16`, `stx_ino@32:u64`, `stx_size@40:u64`, `stx_mtime_sec@80:i64`, `stx_mtime_nsec@88:u32`.
2. **Stream-Correct Directory Enumeration (`rt_pal_dir_list` under `(impl (apple ...))` in `xa_air_rt_w1_sys.aln` / `xa_air_rt_pal.aln`)**: **never** re-open `_fdopendir(_dup(fd))` per `getdents64` chunk (drops buffered entries).
   - On Apple, `list-dir` calls one PAL routine `rt_pal_dir_list(path_cstr)` that opens **one** `DIR*` via `_opendir(path)`, loops `_readdir(dirp)` over arm64 64-bit-inode Darwin `struct dirent` (`d_ino@0:u64`, `d_seekoff@8:u64`, `d_reclen@16:u16`, `d_namlen@18:u16`, `d_type@20:u8`, `d_name@21`) into an Alien cons list (skipping `.` and `..`), and calls `_closedir(dirp)` exactly once; tested with >500-entry directories.
3. **Signal Handling (`rt_pal_sys_sigaction`)**: translates signal numbers (`SIGINT=2`, `SIGQUIT=3`, `SIGKILL=9`, `SIGPIPE=13`, `SIGALRM=14`, `SIGTERM=15`, `SIGCHLD: 17->20`, `SIGUSR1: 10->30`, `SIGUSR2: 12->31`) and Darwin `sa_flags` (`SA_NOCLDSTOP: 1->8`, `SA_NOCLDWAIT: 2->0x20`, `SA_SIGINFO: 4->0x40`, `SA_ONSTACK: 0x08000000->1`, `SA_RESTART: 0x10000000->2`, `SA_RESETHAND: 0x80000000->4`).
   - Writes 16-byte Darwin `struct sigaction` (`__sigaction_u@0:u64`, `sa_mask@8:u32`, `sa_flags@12:i32`) and calls `_sigaction`.
4. **Resource Limits (`rt_pal_sys_getrlimit`, `rt_pal_sys_prlimit64`)**: maps all runtime/sandbox Linux resource IDs to Darwin: `RLIMIT_CPU (0->0)`, `RLIMIT_FSIZE (1->1)`, `RLIMIT_DATA (2->2)`, `RLIMIT_STACK (3->3)`, `RLIMIT_CORE (4->4)`, `RLIMIT_RSS (5->5)`, `RLIMIT_NPROC (6->7)`, `RLIMIT_NOFILE (7->8)`, `RLIMIT_MEMLOCK (8->6)`, `RLIMIT_AS (9->5)`; translates `RLIM_INFINITY` (`0x7fffffffffffffff` Darwin <-> `-1` Linux) both ways via `_getrlimit` / `_setrlimit`.
5. **GC-Safe Worker Thread Spawning (`rt_pal_thread_spawn_tc`)**: `rt_pal_thread_spawn_tc(entry_fn_ptr, arg, tc_ptr, out_tid_ptr) -> i64` (0 on success, `-PAL_errno` on error).
   - **Target-Conditioned Stack Allocation (Zero Leaked `mmap`s)**: on Linux (`rt_clone_thread`) callers `mmap` a raw stack and pass `stack_top`; on Apple (`(impl (apple ...))`) callers **skip** that `mmap` and pass `(entry_fn, arg, tc, out_tid)` directly, letting `_pthread_attr_setstacksize(&attr, 8388608)` allocate and reclaim the **8 MiB** stack on thread exit.
   - Allocates a 32-byte start-packet `{entry_fn, arg, tc, flags}`, configures `pthread_attr_t` (`_pthread_attr_init` + `_pthread_attr_setstacksize`), calls `_pthread_create(out_tid_ptr, &attr, rt_pal_pthread_trampoline, pkt)`, and destroys `attr`.
   - `rt_pal_pthread_trampoline(pkt)` (C-ABI `no-tc`): saves `x19..x28`, extracts the packet, frees `pkt`, sets `x28 = tc`, **`x27 = [tc+16]` (`hp`)**, **`x26 = [tc+24]` (`hl`)** (matching `src/air/rt/xa_air_rt_w2_par.aln:638-643`; `[tc+0]` is TC base, `[tc+8]` thread ID), and `[tc+504] = rt_pal_stack_limit_raw()`.
   - It then establishes a hard-terminated `[x29]=0, [x29-8]=0` frame, binds `pthread_setspecific(rt_lib_tls_key, tc)` in `--lib` mode (per-thread isolated TC model: `rt_w2p_alloc_thread_tc`/`rt_w2p_dead_push`, `rt_lib_attach_tc`), calls `entry_fn(arg)`, clears the TLS binding if set, restores `x19..x28`, and returns `NULL`.
   - Migrates **100% of thread launches**: `src/air/rt/xa_air_rt_w2_par.aln` and **all 7 ACR `rt_clone_thread` sites**: `src/acr/xa_acr_reactor_core.aln` `rt_acr_reactor_ensure`; `src/acr/xa_acr_reactor_node.aln` `rt_acr_ctrl_ensure`, `rt_acr_node_accept_loop`, `rt_acr_node_listen`, `rt_acr_node_connect` (`rt_acr_peer_watch_loop`); `src/acr/xa_acr_runtime.aln` line **1278** (`rt_acr_worker_entry`); `src/acr/xa_acr_dirty_io_pool.aln` `rt_acr_dio_spawn_worker`.
6. **macOS-Only Subprocess (`rt_pal_spawn_exec`) & JIT (`rt_pal_jit_alloc`, `rt_pal_jit_write_protect`)**: placed strictly inside `(impl (darwin ...) (ios (ret -38)) (ios-sim (ret -38)))`; target impl pruning runs BEFORE reachability/object emission, so `_posix_spawn`, `_posix_spawnattr_*`, `_posix_spawn_file_actions_*`, `MAP_JIT`, `_pthread_jit_write_protect_np`, and `_sys_icache_invalidate` **never appear in iOS / iOS-sim `.o` files** (`llvm-nm -u` gate).
   - `rt_pal_spawn_exec` configures `posix_spawnattr_t` with `POSIX_SPAWN_SETSIGDEF` (reset `SIGPIPE` to `SIG_DFL` so children do not inherit Alien's ignored `SIGPIPE`) + `POSIX_SPAWN_CLOEXEC_DEFAULT` (no fd leaks), wires stdin/stdout/stderr via `posix_spawn_file_actions_adddup2`, passes explicit `argv`/`envp`, calls `_posix_spawn`, destroys attr/actions, and returns the child PID or `-PAL_errno`.

<a id="22-target-aware-darwin-kqueue--evfilt_user-acr-reactor-srcxa_acr_reactoraln-srcxa_acr_compile_a64aln"></a>
### 2.2 Target-Aware Darwin `kqueue` + `EVFILT_USER` ACR Reactor (`src/acr/xa_acr_reactor.aln`, `src/acr/xa_acr_compile_a64.aln`)

1. **Zero `svc` Guarantee**: `xa-acr-reactor-manifest-for` and `src/acr/xa_acr_compile_a64.aln` take the full target descriptor `td` and emit `xa-acr-reactor-a64-asm-ir` (the 6 raw Linux `svc 0` stubs) **ONLY** when `(xa-tgt-linux-kernel-p td)`; Apple manifests and objects contain zero raw `svc` stubs.
2. **Exact ABA-Safe `kqueue` Protocol**:
   - Creation: `_kqueue()` -> `kqfd`, registering persistent wake event `{ident=1, filter=EVFILT_USER(-10), flags=EV_ADD|EV_CLEAR(0x0021), fflags=0, data=0, udata=0}`. Wake: `_kevent(kqfd, &{ident=1, filter=-10, flags=0, fflags=NOTE_TRIGGER(0x01000000), data=0, udata=0}, 1, 0, 0, 0)`.
   - Arm fd (`rt_acr_reactor_arm_fd`): persistent owned handle (`persist != 0`) uses `flags = EV_ADD | EV_CLEAR (0x0021)`, **`udata = (gen << 32) | (fd + 1)`** (same ABA/UAF-proof generation token as Linux `epoll`); non-persistent (`persist == 0`) uses `flags = EV_ADD | EV_ONESHOT (0x0011)`, `udata = fd + 1`; `EVFILT_READ (-1)` / `EVFILT_WRITE (-2)` for read / write interest.
   - Poll loop: `_kevent(kqfd, 0, 0, ev_buf, 64, &ts)` decoding 32-byte Darwin `struct kevent` (`ident@0:u64`, `filter@8:i16`, `flags@10:u16`, `fflags@12:u32`, `data@16:i64`, `udata@24:u64`).
   - All **7** ACR `rt_clone_thread` calls (`src/acr/xa_acr_reactor_core.aln` and `src/acr/xa_acr_reactor_node.aln` (5 sites), `src/acr/xa_acr_runtime.aln:1278`, `src/acr/xa_acr_dirty_io_pool.aln:1989`) dispatch through `rt_pal_thread_spawn_tc` on Apple (no Linux manual `mmap` stack).
   - Socket constants (`F_SETFL`, `O_NONBLOCK=0x0004`, `SOL_SOCKET=0xffff`, `SO_REUSEADDR=0x0004`, `SO_ERROR=0x1007`) and Darwin `sockaddr_in`/`sockaddr_un` (`sin_len`/`sun_len` byte 0, family byte 1) dispatch via `(impl (apple ...) (linux-kernel ...))`.

### 2.3 GitHub Actions Multi-Target CI Workflow (`.github/workflows/multi-target.yml`)

Three jobs: `linux-x64` (full suite + Wasm32 Node/Bun + Win64 COFF + Android ELF + Exact PoC), `linux-aarch64` (`ubuntu-24.04-arm` live native C99/C++ E2E), and `macos-arm64` (`macos-14` live native `clang`/`ld64` execution + `offsetof(struct stat)`/`offsetof(struct dirent)`/`offsetof(struct kevent)` C compile-time assertions + `kqueue` ACR test + iOS Simulator staticlib check).

## 3. Track B: Android NDK (`aarch64-linux-android`, `x86-64-linux-android`)

1. **Clean Kernel vs Glibc Separation**: `impl-chain` uses `"linux-kernel"` (NOT `"linux"` or `"linux-glibc"`), so Android inherits kernel-common syscalls (`mmap`, `futex`, `read`, `write`, `openat`, `clock_gettime`, `socket`) but never glibc userland wrappers. `caps-deny = 112` (`!exec | !actors | !jit`) fails closed on unverified subsystems while allowing pure compute, `!io`, `!fs-ro`, `!fs-rw`, `!net`, `!try`, `!dyn`, and `!ffi` JNI libraries.
2. **Seccomp-Safe TC on `x86-64-linux-android`**: Android's app seccomp filter kills `arch_prctl(ARCH_SET_GS)` with `SIGSYS` on emulators/devices lacking `FSGSBASE`, so `x86-64-linux-android` uses **`xa-tgt-tc-r15-p = t`** (`r15` pinned as `TC` with SysV x86-64 ABI, `TC` fetched via Bionic `pthread_getspecific` on trampoline entry: zero `gs:`, `arch_prctl`, or `FSGSBASE` dependency, no interference with Bionic's `fs:` TLS).
   - `aarch64-linux-android` pins `x28` as `TC` and uses Bionic `pthread_getspecific` (unchanged from `aarch64-linux --lib`, zero `x18` touch).
3. **Zero Glibc Symbols & NDK CLI Integration**: no glibc symbols (`__errno_location`, `__libc_start_main`, `@GLIBC_*`) anywhere (`llvm-nm -u` gate; Bionic errno uses `__errno`).
   - `--android-api <N>` (default `26`, Android 8.0+) selects `<arch>-linux-android<N>-clang -shared -llog` when `--link-shared` is used with the Android NDK (no `-lpthread`; Bionic includes pthreads in `libc.so`).
   - `tests/multi_target/platforms/android_ndk_test.aln` verifies both targets' ELF64 `.o` (`llvm-readobj`, `llvm-objdump`, `llvm-nm -u`: zero `TEXTREL`, `.note.GNU-stack`, zero `gs:`/`arch_prctl` on x86-64 Android, zero glibc symbols) and checks a generated C99 JNI bridge with `clang -fsyntax-only`.

## 4. Track C: Phase 3A WebAssembly (`wasm32-unknown-unknown` & `wasm32-wasi`)

### 4.1 Explicit Input Boundary: Verified Post-H2L AIR-L

- `src/be/wasm/xa_be_wasm.aln` takes **ONLY verified, post-H2L AIR-L** (after `xa-air-lower-mod` + `xa-air-opt-mod`, the same target-independent AIR-L consumed by `xa_be_x64.aln` and `xa_be_a64.aln`).
- Every AIR-L opcode and terminator (`l.const`, `l.add/sub/mul/div/mod/and/or/xor/shl/shr/sar`, `l.cmp.*`, `l.fadd/fsub/fmul/fdiv/fcmp/itof/ftoi`, `l.tag/untag/tag.check`, `l.load/store`, `l.alloc`, `l.tc.load/tc.store`, `l.call`, `l.call.ind`, `l.call.rt`, `call.ext`, `call.ext.raw`, `br`, `br.cond`, `ret`, `trap`) has an explicit lowering entry.
- **Fail-closed compilation**: any unsupported AIR opcode or unimplemented `rt_*` helper is a clear compile-time error (never invalid Wasm indices).

### 4.2 Wasm32 Value Representation & Checked Linear Memory Layout

- **Tagged `val` (`i64`)**: fixnums, booleans (`nil`/`t`), characters, and boxed `f64` bits keep Alien's exact 64-bit semantics (`fixnum = (n << 3) | 0`, 61-bit signed range identical to native).
  - Heap pointers store a **32-bit 8-byte-aligned linear-memory offset** zero-extended into `i64` with the low 3 tag bits: `val = (i64.extend_i32_u(ptr_i32 & ~7)) | tag3` (upper 32 bits always `0`).
  - Dereferences verify `ptr_i32 >= 0x1000` and `< $mem_bytes` before `i64.load`/`i64.store`, trapping on null/OOB/wraparound.
- **Linear Memory Map** (initial **128 pages = 8 MiB**, max 4096 pages = 256 MiB):
  - `0x0000_0000 .. 0x0000_0FFF` (4 KiB): guard / null page.
  - `0x0000_1000 .. 0x0001_0FFF` (64 KiB): static `.rodata` (string/symbol/const literals; **excluded from GC relocation** because `< $from_base`) + fixed `TC` struct (`hp`, `hl`, `from_base`, `to_base`, `semi_size`, `shadow_sp`, `last_err_buf`, `extra_args[64]`, `mv_slots`).
  - `0x0001_1000 .. 0x0005_0FFF` (256 KiB): **Shadow Root Stack** (up to 32,768 live `val` roots; overflow checked against `0x0005_1000` on every frame push).
  - `0x0005_1000 .. 0x0045_0FFF` (**4 MiB**): **Non-Moving Host FFI Exchange Arena** (`alien_wasm_alloc(n) -> i32`, `alien_wasm_free(ptr, n)` free-list allocator; never relocated by Cheney GC, but JS/Bun callers MUST re-create `Uint8Array`/`DataView` wrappers if `memory.grow` runs).
  - `0x0045_1000 ..`: **Semi-Space Managed Heap** (From-Space / To-Space, ~3.6 MiB initial, grown via `memory.grow` up to the 256 MiB ceiling check).

### 4.3 Sound Copying GC & Shadow-Stack Reload Protocol

1. Every Wasm function with at least one safepoint (`l.alloc`, `l.call`, `l.call.ind`, an allocating `l.call.rt`, or a reentrant `call.ext`; a direct call to a no-collection function of Section 4.5 is not one) reserves `K` shadow-stack slots on entry (checking `$shadow_sp + K*8 <= SHADOW_LIMIT`, trapping cleanly on overflow) and **zero-initializes** them (`0` = fixnum 0 / non-pointer).
2. **Spill-before & Reload-after every safepoint**: every SSA `val` live across a safepoint gets a shadow slot `s_i`.
   - **Before** the safepoint, live `val` locals are stored to `[frame_shadow_base + s_i*8]`, unless the slot already holds the local's current value on every path (Section 4.5). Never-heap-pointer constants (fixnums, `nil`, static pointer-free literals) get no slot.
   - **After** the safepoint, EVERY live `val` local is **reloaded** from `[frame_shadow_base + s_i*8]`, so a Cheney-moved object's new To-Space address reaches the local. A slot keeps its value after a reload; this is safe because every collection forwards each slot of a live frame and the arena-exit scrub clears dead ones.
   - **Rule P1 preserved**: raw untagged interior `ptr` values are forbidden across safepoints (verified by `alien-ir-verify`).
3. **GC Root Scanning (`rt_wasm_gc`)**: scans the active shadow stack `[0x11000 .. $shadow_sp)` plus static roots and `TC` extra-arg/MV slots, forwarding every tagged heap pointer with `addr >= $from_base && addr < $from_base + $semi_size` to To-Space and rewriting each slot in place. Function return (and tail-call jump) pops `$shadow_sp -= K*8`.

<a id="44-uniform-closure-call_indirect-abi-wasi-layout--binary-encoder-srcxa_obj_wasmaln"></a>
### 4.4 Uniform Closure `call_indirect` ABI, WASI Layout & Binary Encoder (`src/obj/xa_obj_wasm.aln`)

- **Uniform Closure Signature**: direct known `def` calls use `call $fn` with exact parameter counts; ALL indirect/closure entries in the `funcref` Table share ONE signature `(type $clo_sig (func (param $env i64) (param $argv_ptr i32) (param $argc i32) (result i64)))`, with arguments in the non-moving `TC` arg-staging buffer (scanned as GC roots) and arity checked in the closure wrapper thunk (zero `call_indirect` type-index traps across arities and `&rest`).
- **WASI Preview 1 (`wasm32-wasi`)**: imports `wasi_snapshot_preview1` `fd_write(fd:i32, iovs:i32, iovs_len:i32, nwritten:i32) -> i32`, `fd_read(fd:i32, iovs:i32, iovs_len:i32, nread:i32) -> i32`, `clock_time_get(id:i32, precision:i64, time:i32) -> i32`, `proc_exit(code:i32)`. 8-byte `ciovec`: `buf_ptr@0:u32`, `buf_len@4:u32`; `nwritten` is a 4-byte `u32` pointer.
- **Host FFI (`export-c` / `extern-c`)**: `i64`/`u64`/`int` <-> `i64` (JS `BigInt`); `i32`/`u32`/`bool`/`c-ptr`/`c-str` <-> `i32`; `f64` <-> `f64`; `void` <-> `()`. `c-str` parameters are copied from host linear memory into a managed Alien string; raw moving-heap pointers are NEVER returned across exports.
  - Exports: `"memory"`, `"alien_wasm_alloc"`, `"alien_wasm_free"`, `"alien_abi_version"`, `"alien_last_error"`, every `(export-c ...)`, plus `"_start"` (`wasm32-wasi`) or `"main"` (standalone `wasm32-unknown-unknown`).
- **CFG Structuring**: forward branches use nested Wasm blocks only at targets needing a label; fallthroughs assign block parameters in parallel without branching; backward edges go to a Wasm `loop`, and a loop re-enterable at a non-entry block uses a compact `br_table $pc` over only the entry and actual backward targets.
- **Live Verification**: run in **Node v24 (V8)** and **Bun 1.4.2 (JSC)** (`[SKIP]` preflight if absent): `WebAssembly.validate`, forced GC-after-every-alloc stress, nested closures, WASI stdout, host imports/exports, differential parity vs native x86-64 `-O1`/`-O2`.

<a id="45-code-size-and-speed-passes-srcxa_be_wasmaln-srcxa_be_wasm_iselaln-srcxa_obj_wasmaln"></a>
### 4.5 Code Size and Speed Passes (`src/be/wasm/xa_be_wasm.aln`, `src/be/wasm/xa_be_wasm_isel.aln`, `src/obj/xa_obj_wasm.aln`)

- **Body post-pass** (`xa-obj-wasm-pp-body`): decodes every body instruction by instruction (unknown opcode = compile error, so immediates are never mistaken for opcodes); `local.set x; local.get x` -> `local.tee x`, or nothing when that get is the only read of `x`; integer compare + `i32.eqz` -> inverse compare; untouched locals are dropped and the most used take indices below 128 (one-byte LEB).
- **Single-use local copies**: in a straight-line region, a copy to a local with one write and one read is replaced by a read of its source, unless the source was reassigned (incl. a GC reload), control crosses a join or loop boundary, or the local has further uses.
- **Static data**: keeps the public export lookup table but omits the native-backtrace extension; active segments skip zero runs of 16+ bytes without changing the static image layout (memory starts zeroed); splitting is capped at 100,000 segments for engine compatibility.
- **Shared trap block**: a failed bounds check is a `br_if` into one per-function block calling `rt_wasm_oob_trap` (labels leaving the body shift past the wrapper); the check compares `addr - 4096` against per-width limit globals (`$memlim4k - nb`, resynced on every memory growth); a load/store with nonzero constant offset `k` adds `k - 4096` and puts 4096 back in its memarg offset.
- **Dead-function shaking** (`xa-obj-wasm-pp-shake`): functions unreachable from exports, closure table slots, or the start function are dropped after codegen, renumbering calls, exports, table elements, and the name section.
- **No-collection calls** (`xa-be-wasm-nogc-set`): a function collects when it has a safepoint other than a direct call to a known function, or calls or tail-calls one that collects (closure, host, and unknown callees always collect); direct calls to the others are not safepoints (no spill/reload).
- **Branches**: a forward, argument-free conditional edge is one `br_if`; when the true side falls through, the false side gets an inverted `br_if`.
- **Shadow slots keep their value**: a reload no longer zeroes the slot; every collection forwards each slot of a live frame, and the arena-exit scrub clears slots not live across `h.arena.exit` before `rt_arena_exit` rewinds, so a stale slot is always a valid root.
- **Synced spills** (`xa-be-wasm-ssync-*`): a forward must-analysis skips the spill of a val whose slot already holds its current value on every path (after an earlier spill or reload, until a redefinition, block parameter, or arena-exit scrub); every live val is still reloaded after each safepoint.
- **Constants**: an `h.const` of `nil` or a fixnum is rematerialized as `i64.const` at its uses when the word is one LEB byte or has at most one use; such constants and static pointer-free literals (non-empty strings, boxed `f64`) get no shadow slot.
- **Wasm runtime override**: `rt_fatal_str` keeps only report and exit; wasm denies `!jit` and `!actors` (while supporting catchable `!try` via Wasm EH or zero-EH-opcode `--wasm-no-eh` error-flag unwinding), so sandbox, JIT-unwind, and lock-release paths are dead. **Name section**: closure-entry thunks (`__thunk_<f>`) stay unnamed.
- Results: `examples/alien_os` (`--target wasm32-web -O2`) 894,005 B -> 629,460 B (code 771,720 B -> 509,218 B, gzip -9 281,518 B -> 200,856 B); `examples/alien_os/os_wasm_live.aln` 882,254 B -> 743,826 B (-15.7%) from the slot, constant, override, and name changes.

## 5. Track D: Phase 3B Windows x86-64 (`x86-64-pc-windows-msvc`)

### 5.1 Complete Win64 RA, GC-Root & `r15` Pinned-TC Contract

Windows x64 NEVER touches `gs:` (the Windows TEB) and NEVER uses the SysV precompiled template table (`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln`).

1. **Win64 target descriptor in `src/air/xa_air_ra.aln` (`xa-air-ra-target-win64`)**: pinned (non-allocatable) `r12` (`HP`), `r13` (`HL`), **`r15` (`TC`)**, `rbp` (`FP`), `rsp` (`SP`); GC root registers `("rbx" "r14")` (mask **`16392`** = `(1<<3) | (1<<14)`, vs SysV `49160` = `rbx|r14|r15`); allocatable `rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11` plus `rbx, r14` as callee-saved/root GPRs; `r15` is **excluded** from allocatable, root, and scratch sets.
   - **Win64 nonvolatile XMMs**: `xa-air-ra-target-win64` models `xmm6..xmm15` as callee-saved (`fpsave = ("xmm6".."xmm15")`) or restricts internal FP allocation to `xmm0..xmm5` (scratch on Win64) when `win64-abi`, and every C-callable entry trampoline also saves/restores `xmm6..xmm15` (defense-in-depth, zero clobber even in hand-written runtime routines).
2. **Audit of all `r15` & `gs:` sites in `xa_comp_mod.aln`, `xa_be_x64.aln`, `xa_air_rt.aln`, `xa_ir_asm.aln`**:
   - **`src/xa_comp_mod.aln` (frozen in Wave 0 so W4 & W5 stay disjoint)**: `rt_gc_entry` (`src/xa_comp_mod.aln:10486`) and `rt_sb_longjmp` (`src/xa_comp_mod.aln:11006`) under `tc-r15` save/scan/reload **2** GC roots (`rbx`, `r14`), never `r15`.
     - x64 `rt_clone_thread` (`src/xa_comp_mod.aln:10951`, Linux `syscall` + `arch_prctl`) is gated out under Windows and `x86-64-linux-android` (`tc-r15`), returning `-38` (`-ENOSYS`) or dispatching through `rt_pal_thread_spawn_tc`, so neither `syscall` nor `arch_prctl` enters a Win64/Android-x64 object.
   - **`src/be/x64/xa_be_x64.aln`**: `xa-be-x64-lv-step` (`line 11322`) root mask `16392` (`rbx|r14`) when `(xa-tgt-tc-r15-p td)`, else `49160`; `xa-be-x64-remap-callee-saved` & `xa-be-x64-sw-cs-reg-p` (`lines 13570, 13656`) never remap/sink `r15` (`15`) under `tc-r15`.
     - Under `tc-r15`, bypass `xa-be-x64-tramp-emit-gs-restore` (`line 17859`), the `call.ext` `gs:` swap (`line 4659`), and `xa_air_rt_x64_tmpl.aln` (runtime routines compile on the fly with `xa-air-ra-target-win64` or `xa-air-ra-target-x64-r15`).
   - **`src/air/rt/xa_air_rt.aln`** (`rt_tail_guard`, `rt_tail_guard_chk` at `line 6988`): `gs:` opcodes (`70`, `71`, `150`) remain the single uniform IR form for TC access, lowered at sizing & encoding time in `xa_ir_asm.aln`.
   - **`src/ir/xa_ir_asm.aln` (`tc-r15` encoder + sizer mode)**: all 55+ `gs:` emissions in `xa_be_x64.aln` and `xa_air_rt.aln` use opcodes **`70`** (`mov reg, gs:[disp32]`), **`71`** (`mov gs:[disp32], reg`), **`150`** (`mov qword gs:[disp32], imm32`), so a `tc-r15` flag in BOTH **`xa-inst-size`** AND **`xa-encode-inst`** converts **100% of TC accesses** to `[r15 + disp32]`:
     - Op `70` (`mov r64, [r15 + disp32]`): `REX.W | (r>=8 ? 4 : 0) | 1 (B=1 for r15)` + `8B` + `ModRM(10, r&7, 7)` + `disp32` = **7 bytes** (vs 9 for `gs:`). Op `71` (`mov [r15 + disp32], r64`): `REX.W | (r>=8 ? 4 : 0) | 1` + `89` + `ModRM(10, r&7, 7)` + `disp32` = **7 bytes**.
     - Op `150` (`mov qword [r15 + disp32], imm32`): `49 C7 87 <disp32> <imm32>` = **11 bytes** (vs 13 for `gs:`).
     - **Fail-closed encoder assertions**: with `tc-r15`, `xa-encode-inst` rejects opcodes `177` (`rdgsbase`), `178` (`wrgsbase`), and (on Windows) `20` (`syscall`) at compile time.
     - **2-Root Parity Test**: `-O1 == -O2 == GC64K` on x86-64 Linux with `tc-r15` (2 GC roots) enabled in a unit test, proving the Win64/Android-x64 2-root RA/GC live.

### 5.2 Win64 C-ABI Trampolines, TLS Safety & `LastError` Preservation

- **All C-callable entrypoints** (`export-c`, all 5 `<pfx>alien_*` lifecycle exports, `ffi-callback` thunks, `CreateThread` worker entrypoints):
  1. Immediately establish a frame and save ALL Win64 nonvolatile GPRs (`rbx, rbp, rdi, rsi, r12, r13, r14, r15`), `xmm6..xmm15` (`160` bytes, 16-byte-aligned slots), and **spill all 4 volatile inbound argument slots (`rcx/xmm0`, `rdx/xmm1`, `r8/xmm2`, `r9/xmm3`)** BEFORE any Win32 API call.
  2. Save caller's `GetLastError()` in a stack slot, call `TlsGetValue(rt_win_tc_tls_idx)` (32-byte shadow space, 16-byte stack alignment), auto-attach via `rt_lib_enter` if `NULL`, load `r15 = tc`, and restore `SetLastError(saved_err)` before entering Alien.
  3. On exit, restore `xmm6..xmm15` and nonvolatile GPRs; return in `rax`/`xmm0`.
- **Outbound Win64 `call.ext` / `call.ext.raw`**: positional slots `0..3` (`rcx/xmm0`, `rdx/xmm1`, `r8/xmm2`, `r9/xmm3`; variadic float args duplicated into the matching GPR), stack args `4..15` at `[rsp + 32 + (slot - 4)*8]`, mandatory 32-byte shadow space `[rsp + 0..32]`, 16-byte `rsp` alignment right before `call`.

<a id="53-pecoff-x86-64-obj-writer--real-pdataxdata-unwind-records-srcxa_obj_coffaln"></a>
### 5.3 PE/COFF x86-64 `.obj` Writer & Real `.pdata`/`.xdata` Unwind Records (`src/obj/xa_obj_coff.aln`)

- **Sections**: `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, `.pdata` (`IMAGE_FILE_MACHINE_AMD64 = 0x8664`, `TimeDateStamp = 0`).
- **COFF relocation semantics** (REL inline addends, NOT ELF RELA): kind -> COFF type; inline section bytes written; use.
  - **`x64-plt32` / `call rel32`** -> `IMAGE_REL_AMD64_REL32 (4)`; `addend + 4` (`0` for standard `call rel32`); direct calls & RIP-rel with 0 trailing bytes.
  - **`x64-pc32` (0 trailing imm)** -> `IMAGE_REL_AMD64_REL32 (4)`; `addend + 4`; `lea reg, [rip+disp32]`, `mov reg, [rip+disp32]`.
  - **`x64-pc32` (`K=1..5` trailing bytes)** -> `IMAGE_REL_AMD64_REL32_1..5 (5..9)`; `addend + 4 + K`; RIP-rel instructions with `K`-byte immediate.
  - **`x64-abs64`** -> `IMAGE_REL_AMD64_ADDR64 (1)`; `addend` (8 bytes LE); `.data`/`.rdata` 64-bit symbol pointers.
  - **`.pdata` RVA** -> `IMAGE_REL_AMD64_ADDR32NB (3)`; `offset` (4 bytes LE); `BeginAddress`, `EndAddress`, `UnwindInfoAddress`.
- **Prologue-derived `.xdata` / `.pdata`**: a 12-byte `RUNTIME_FUNCTION` in `.pdata` (3 `IMAGE_REL_AMD64_ADDR32NB` relocs) for **every non-leaf function** (user `def`, runtime routines, `export-c` trampolines, lifecycle exports, `ffi-callback` thunks).
  - `.xdata` `UNWIND_INFO` (`Version=1, Flags=0`) derives from actual prologue metadata: `UWOP_PUSH_NONVOL (0)`, `UWOP_SET_FPREG (3)`, `UWOP_ALLOC_SMALL (2)` when frame `<= 128B`, **`UWOP_ALLOC_LARGE (1)`** when frame `> 128B`, **`UWOP_SAVE_XMM128 (8)`** for saved `xmm6..xmm15`, in descending `CodeOffset` order with even-slot padding.
  - Symbol table indices account for 18-byte auxiliary records after every section symbol (`NumberOfAuxSymbols = 1`) and the `@feat.00` absolute symbol; `> 65,535` relocations use `IMAGE_SCN_LNK_NRELOC_OVFL`.

### 5.4 Win32 PAL (`src/xa_air_rt_pal_win.aln`)

Pure public Win32 APIs, linkable with standard `kernel32.lib` + `ws2_32.lib` + `bcrypt.lib` (**zero `Synchronization.lib` dependency**):

- Memory: `VirtualAlloc`, `VirtualFree`, `VirtualProtect`. Futex/parking: **64-bucket `SRWLOCK` + `CONDITION_VARIABLE` table** (`InitializeSRWLock`, `AcquireSRWLockExclusive`, `ReleaseSRWLockExclusive`, `InitializeConditionVariable`, `SleepConditionVariableSRW`, `WakeConditionVariable`, `WakeAllConditionVariable`; all in `kernel32.lib` since Windows Vista/7).
- Threads & TLS: `TlsAlloc`, `TlsGetValue`, `TlsSetValue`, `TlsFree`, `CreateThread`, `WaitForSingleObject`, `CloseHandle`, `ExitProcess`. File/console: `GetStdHandle`, `CreateFileW`, `ReadFile`, `WriteFile`, `CloseHandle`, `DeleteFileW`, `MoveFileExW`, `CreateDirectoryW`, `FindFirstFileW`, `FindClose`, `GetFileInformationByHandle`, `GetFileInformationByHandleEx`, `GetCommandLineW` (paths and arguments are UTF-8 in the runtime and UTF-16 at the Win32 boundary).
- Clocks/random/errors: `QueryPerformanceCounter`, `QueryPerformanceFrequency`, `GetSystemTimePreciseAsFileTime`, `BCryptGenRandom`, `GetLastError` (captured immediately after the failing Win32 call, before any TLS/helper call) normalized into `PAL_E*`.

## 6. Track E: FFI v2 Ergonomics

### 6.1 Unified Stack-Passed C Arguments (Up to 16 Parameters on All Native Targets)

`(extern-c ...)` and `(export-c ...)` support **0..16 parameters** via an exact per-ABI classifier (`xa-ffi-classify-args`):

1. **One combined 16-byte-aligned `call.ext` frame (no FP-segment collision)**: compute `spill_bytes` (16B-aligned), `shadow_bytes` (`32` on Win64, `0` on SysV/AArch64), `fp_seg_bytes` (`32` on x64, `16` on AArch64); allocate `total = align16(shadow_bytes + spill_bytes + fp_seg_bytes)`; reclaim `add sp, total` right after `call`/`bl`.
   - Layout from `sp`: `[sp + 0 .. sp + shadow_bytes)` Win64 shadow space; `[sp + shadow_bytes .. sp + shadow_bytes + spill_bytes)` stack-spilled C arguments at exact ABI offsets; `[sp + shadow_bytes + spill_bytes .. sp + total)` FP-segment node linked into `TC[70056]` (`ffi-saved-fp`).
2. **Exact per-target classifier**:
   - **SysV x86-64**: independent `gpr (0..5 -> rdi,rsi,rdx,rcx,r8,r9)` and `fpr (0..7 -> xmm0..xmm7)`; overflow at `[rsp + spill_idx*8]`; inbound `export-c` reads `[saved_rbp + 16 + spill_idx*8]` and spills Alien args `>= 6` into `TC[512 + (idx-6)*8]` + `TC[200] = n - 6`.
   - **Win64 x86-64**: single positional `slot = 0..15`; `0..3` in `rcx/rdx/r8/r9` or `xmm0..xmm3`; `4..15` at `[rsp + 32 + (slot - 4)*8]`; inbound reads `[saved_rbp + 48 + (slot - 4)*8]`.
   - **Linux AAPCS64**: independent `gpr (x0..x7)` and `fpr (d0..d7)`; overflow in **8-byte slots** at `[sp + spill_idx*8]`; inbound reads `[saved_x29 + 16 + spill_idx*8]`.
   - **Apple arm64 (AAPCS64-Darwin)**: independent `gpr (x0..x7)` and `fpr (d0..d7)`; **fixed** overflow args are naturally aligned and packed (`bool`: size 1 align 1, `strb`/`ldrb`; `i32`/`u32`: size 4 align 4, `str w`/`ldr w`; `i64`/`u64`/`f64`/`c-ptr`/`c-str`: size 8 align 8, `str x`/`ldr x`); **variadic** overflow args (`idx >= nfixed`) always use 8-byte slots (`align 8`, `str x`).

### 6.2 Recursive `c-fn` Type AST & Static C Callbacks (`ffi-callback`)

- **Recursive FFI type AST** (`src/comp/xa_ffi_abi.aln` + One-Reader parity across `fmt`, `render`, `eval`, `verify`, `lean`, `analysis`, `lower`): atomic `i64`, `u64`, `i32`, `u32`, `f64`, `bool`, `c-ptr`, `c-str`, `int`, `void`; structured `(c-fn ((p1 ty1) ...) -> ret-ty)` with atomic scalar/pointer `ty_i` (non-nested in v2.0, validated structurally), valid only in `extern-c` parameter position in v2.0 (rejected in `export-c` params and variadic callbacks).
- **`(ffi-callback alien-fn ((p1 ty1) ...) -> ret-ty)`**: requires `!ffi`; `alien-fn` MUST be a top-level `def` (closures/lambdas rejected at compile time, no heap-closure lifetime leaks); checked at compile time against the `c-fn` signature when passed to an `extern-c` call; returns the static symbol address (`lea reg, [rip + sym]` / `adrp+add`) as a `c-ptr`.
  - Emits a static internal-linkage trampoline `__alien_cb_<N>_<alien_fn>` with the same C-ABI entry/exit protocol as `export-c` (full Win64 `xmm6..15` + `LastError` preservation, Darwin/Linux/Win64 stack-arg unmarshaling, reentrant `TC[70056]` FP-segment chaining, exception containment, `--lib` foreign-thread attach/TLS registration/shutdown exclusion).
  - In non-`--lib` executables, callbacks work on the main/Alien-attached thread; cross-thread foreign callbacks require `--lib` (documented).
- **Declarator-safe C99 headers (`--emit-header`)**: structurally deduplicated C99 `typedef`s before declarations, `(void)` for 0-arg signatures (`-Wstrict-prototypes -Werror` clean); raw function-pointer declarators are never interpolated inside nested parameter lists:
  ```c
  typedef int64_t (*exact_cb_0_t)(int64_t a, int64_t b);
  typedef void (*exact_cb_1_t)(void);
  ```

### 6.3 Apple Modulemap & Alien-Native XCFramework Packager

- `--emit-modulemap <path>` (with `--emit-header <hdr>`) writes a valid Clang/Swift `module.modulemap`.
- `tools/scripts/build-xcframework.aln` (executable Alien script, NOT `.sh`) invokes `alien-cli` for `aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim`, emits `.a` + `.h` + `module.modulemap`, and runs `xcodebuild -create-xcframework` on macOS or writes a verified reproducible build manifest/plan on Linux.

## 7. Track F: Live `expo/exact` Embedding PoC (`exact-markdown`)

- **Pinned read-only semantic oracle (Optional-Tool compliant)**: env var `EXACT_DIR` (default `../exact` relative to `alien/`: workspace `exact/` pinned at **`3efd4d8345a4047724372575238f54b4a1822c86`**, Apache-2.0 / MIT leaf `exact/markdown`, zero external crates).
  - Absent `EXACT_DIR`: print `[SKIP] exact-markdown oracle: EXACT_DIR not found` (self-contained Alien corpus tests still run). Present: assert `git -C "$EXACT_DIR" rev-parse HEAD == 3efd4d8345a4047724372575238f54b4a1822c86` and `git -C "$EXACT_DIR" status --porcelain == ""` BEFORE and AFTER every run (never mutating `EXACT_DIR`).
- **Alien implementation (`tests/multi_target/exact_markdown_poc/exact_md.aln`)**: mirrors `exact/markdown/src/{offsets,block,inline,style,wire}.rs` for the LLP 1045 D2 dialect: UTF-16 code-unit offsets (surrogate pairs for astral emoji), ATX headings, fenced code, blockquotes by depth, rules, unordered/ordered/task lists, GFM pipe tables, footnotes, code spans, `*`/`_` flanking rules, `~~` strikethrough, inline links, images, autolinks, bare `http(s)` URLs, backslash escapes.
  - Also selection reveal (`MARKER`), hidden ranges, replacements, and canonical `wire::style` JSON (`{"p":[...],"s":[...],"h":[...],"r":[...]}`).
  - C-ABI export: `exact_md_style_wire(src_ptr: c-ptr, src_len: i64, has_reveal: bool, rev_start: i64, rev_end: i64, out_buf: c-ptr, out_cap: i64) -> i64` (bytes written, or `-needed_bytes` if `out_cap` is insufficient; no FFI heap ownership).
  - Builds BOTH `libexact_md_alien.a` + `exact_md_alien.h` (native x86-64 `--out-obj --lib -O2`) AND `exact_md_alien.wasm` (`--target wasm32-unknown-unknown --lib -O2`).
- **Rust FFI bridge & benchmark harness** (session-unique `/tmp/alien-mt2-<session>/exact-poc-bridge/`): `build.rs` emits target-conditioned link directives (`#[cfg(target_os = "linux")]` -> `pthread`; `#[cfg(target_os = "macos")]` -> nothing beyond `libSystem`; `#[cfg(target_os = "windows")]` -> `kernel32`/`ws2_32`/`bcrypt`).
  - Differential matrix: byte-for-byte JSON equality between Rust `exact_markdown::wire::style`, native `libexact_md_alien.a` via Rust `extern "C"`, and `exact_md_alien.wasm` via Node V8 + Bun JSC, over dialect edge cases, malformed markdown, astral UTF-16 surrogates, selection reveals, and real documents from `exact/bench/markdown/docs.mjs`.
  - Reports cold/warm compile time, artifact size (`.a` & `.wasm`), and runtime us/doc.

## 8. Track G: Dedicated Persistent Perf & Debugging Swarm (`tools/scripts/mt-swarm.aln`)

An **Alien script** (`tools/scripts/mt-swarm.aln`, run via `alien-run`) with commands `start [--interval <sec>] [--analyst]`, `status`, `report`, `stop`, `run-once [--analyst]`, and `selftest` (lock, root, cap, race, and alert regression checks in a private temp dir, leaving nothing running).

- **State root and lock**:
  - Root: `$MT_SWARM_STATE` if set, else `$XDG_RUNTIME_DIR/alien-mt-swarm`, else `${TMPDIR:-/tmp}/alien-mt-swarm-<uid>`. Every command first checks it with `lstat` (`stat` without `-L`): a real directory, not a symlink, owned by the caller, mode `0700`, or abort; an own directory with a looser mode is tightened to `0700`. `$XDG_RUNTIME_DIR` is tmpfs cleared at reboot/logout; set `MT_SWARM_STATE` for persistent history and repros.
  - The daemon writes `swarm.lock` with `(pid, pgid, start_ticks, boot_id)` for its own session leader via `ln` of a private temp file (fails if a lock exists); a stale lock (not naming a live daemon) is replaced once; a daemon whose lock entry disappears or changes exits at the next cycle boundary, so concurrent `start`s leave exactly one daemon. `start` waits for the lock and reports its owner.
  - A lock is live only if `boot_id` equals `/proc/sys/kernel/random/boot_id`, `pid == pgid == /proc/<pid>/stat` pgrp, start ticks match, and `/proc/<pid>/cmdline` is `... mt-swarm.aln _daemon ...`; otherwise `stop` signals nothing and only discards the stale lock.
  - For a live daemon `stop` sends `kill -TERM -<pgid>`, then `-KILL` after 5 s, and removes the lock only once the group is gone; if the group survives, `stop` exits 1 and keeps the lock.
- **Resource caps**: two core lanes (`perf`, `debug`) run sequentially in one daemon, plus at most one analyst per lane when enabled.
  - Each child job runs in a transient `systemd-run --user --scope -p MemoryMax=16G -p MemorySwapMax=0 -p RuntimeMaxSec=300` when that works (systemd kills the whole cgroup at the deadline); otherwise under `timeout -k 10 300` (no `--foreground`, so the job's own process group is signalled) plus `prlimit --as=16 GiB`, and `stop` also kills that group (recorded in `job.pid`, re-verified before signalling).
  - Disk: each oracle/bench run uses a private `mktemp -d` scratch dir under the root (`scratch/{fuzz,perf}`), deleted on success; at most 5 failed-run scratch dirs per lane, 50 repro bundles in `repros/` (the oracle also prunes its own repro dir to 50), the last 2000 lines of `perf_history.jsonl`, and a `daemon.log` of at most 8 MiB (truncated beyond). The analyst clone is deleted after each run.
- **Alerting and dedup**: each perf record holds per-metric medians of 3 runs; a metric alerts when the median of the last 3 good records exceeds the median of up to 10 earlier records (at least 5) by more than 10% **and** by more than a per-metric absolute noise floor (20 to 30 ns for FFI metrics, 5 us for exact-markdown). A failing bench is its own alert (`perf:bench_fail`).
  - Stable signatures `perf:<metric>` and `fuzz:<failure tag>` (no measured numbers or seeds); at most one analyst per signature per 24 h and per lane per 10 minutes; `cooldown.json` drops entries older than 24 h and caps at 200.
- **Optional LLM analyst (off by default; only with `--analyst`)**: runs `pi --tools read,grep,find` (no `bash`, `write`, or `edit`) in a fresh remote-less clone (`git clone --local --no-hardlinks`, `git remote remove origin`) under the same job cap, from `env -i` with only `PATH`, `HOME=<root>/empty-home`, `LANG`, `TERM`, `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_TERMINAL_PROMPT=0`, and any set `HTTPS_PROXY`/`HTTP_PROXY`/`NO_PROXY`.
  - The prompt carries the failure signature and oracle output tail; the coordinator writes the analyst's stdout to `{perf_findings,debug_reports}/<id>.md`.
  - **Isolation limits:** reads are not sandboxed: `read`/`grep`/`find` accept absolute paths, so the analyst can read any user-readable file (e.g. `~/.ssh`, tokens under `~/.config`, other checkouts), and what it reads goes to the model provider. It has no file-writing or command tool and no GitHub or SSH-agent credentials (pi still authenticates to its provider). `bwrap` sandboxing is not validated, so none is claimed; enable `--analyst` only where that read exposure is acceptable.
- **Lane 1: Perf watcher (`tests/multi_target/mt_perf_bench.aln`)**: compile latency and object size for all 10 targets; FFI ns/call (0-arg, 6-GPR, 8-FPR, `c-str` 64 B / 4 KiB, reentrant `C -> Alien -> C -> Alien`, 8-thread `--lib`; 12-arg stack spill and 1-, 2-, 16-arg `ffi-callback` once FFI v2 is detected); exact-markdown PoC us/doc. Each value is the median of `--reps` runs (default 3).
  - Exits 1 (after appending the record with `"status":"fail"`) when a required FFI benchmark fails to compile, link, run, or match its checksum (core set always required; spill and callback sets once FFI v2 is detected). Wasm32 runtime timing under Node/Bun is not measured yet.
- **Lane 2: Debug and differential fuzz watcher (`tests/multi_target/mt_fuzz_oracle.aln`)**:
  1. Seeded FFI signatures of 0..16 `i64`/`i32`/`u32`/`bool`/`f64` args, every third case FP-heavy (more than 8 `f64`, exercising the FP stack spill), each exported with `export-c` and called back through `ffi-callback` from C, at `-O1` and `-O2` (no `-O0`), linked by `gcc -O2 -fomit-frame-pointer` (plus `-fsanitize=undefined` when libubsan exists).
  2. The same function as a standalone program: `-O1 == -O2 == GC64K` (`--gc-size 65536`) against the expected checksum, `alien-ir-verify`, and `--emit-air` + `alien-air-eval`.
  3. Structural validation of all 10 targets (`llvm-readobj` for ELF/Mach-O/COFF, `WebAssembly.validate` for wasm32); every target must compile, and one outside the required list may SKIP only on the CLI's exact `invalid --target value: <triple>` diagnostic; outputs are deleted before each compile.
  4. Native x86-64 vs wasm32 differential under Node V8, only on a wasm32 object built and validated in this run (failing if none exists).
  - On failure it freezes a bundle in `<repro-dir>/seed_<N>_<tag>/` (input, driver, quoted command line, stdout, stderr) and prints stable `FAILURE_SIG=<tag>` and `REPRO_DIR=`; default repro dir `${TMPDIR:-/tmp}/alien-mt-<uid>/fuzz-repros` (user-owned `0700`).

## 9. Strictly Disjoint Wave & File Ownership Matrix (Zero Concurrent Collisions)

- **Wave 0: Coordinator Interface Freeze (Sequential, Verified Stage-2 == Stage-3 + Phase 0)**:
  - `src/air/xa_air.aln` (10 targets, named capability constants, `xa-tgt-linux-kernel-p`, `xa-tgt-tc-r15-p`, `xa-tgt-win64-abi-p`, `xa-tgt-wasm-p`, `xa-tgt-coff-p`, `xa-tgt-elf-p`); `src/air/xa_air_ra.aln` (`xa-air-ra-target-win64` / `xa-air-ra-target-x64-r15` removing `r15` from roots/allocatable, Win64 XMM policy); `src/air/rt/xa_air_rt.aln` (`xa-air-rt-pal-win-routines` hook, Apple syscall dispatch table hooks).
  - `src/xa_comp_mod.aln` (**trampoline freeze**: `tc-r15` 2-root `rt_gc_entry` at line 10486 & `rt_sb_longjmp` at line 11006, Linux x64 `rt_clone_thread` at line 10951 gated out of Win64 / `x86-64-linux-android`, keeping W4 & W5 disjoint).
  - 4 Stage-0 skeletons `src/obj/xa_obj_coff.aln`, `src/obj/xa_obj_wasm.aln`, `src/xa_air_rt_pal_win.aln`, `src/be/wasm/xa_be_wasm.aln`; `Makefile` (exact 44 `COMPILER_MODULES`), `tools/xa_self_test.aln`, `tools/xa_run_tests.aln`.
- **Wave 1: 6 Strictly Disjoint Parallel Neon Workers (ZERO Overlapping Files!)**, each on branch `refs/heads/<branch>` with exclusively owned files:
  - **W1 Apple 2B + Android PAL + CI** (`feat/mt2-w1-apple-android`): `src/air/rt/xa_air_rt_pal.aln`, `src/xa_air_rt_w1_sys.aln`, `src/air/rt/xa_air_rt_w2_par.aln`, `src/acr/xa_acr_reactor.aln`, `src/acr/xa_acr_runtime.aln`, `src/acr/xa_acr_dirty_io.aln`, `src/acr/xa_acr_compile_a64.aln`, `.github/workflows/multi-target.yml`, `tests/multi_target/platforms/phase2b_apple_test.aln`, `tests/multi_target/platforms/android_ndk_test.aln`.
  - **W2 FFI v2 Frontend, Lowering & 5 Tools** (`feat/mt2-w2-ffiv2-front`): `src/comp/xa_ffi_abi.aln`, `src/comp/macro/xa_comp_mac.aln`, `src/air/xa_air_lower.aln`, `tools/xa_fmt.aln`, `tools/xa_render.aln`, `tools/xa_eval_ext.aln`, `tools/xa_verify.aln`, `tools/xa_lean.aln`, `tests/multi_target/ffi/ffi_v2_test.aln`.
  - **W3 Wasm32 Encoder & AIR-L Backend** (`feat/mt2-w3-wasm32`): `src/obj/xa_obj_wasm.aln`, `src/be/wasm/xa_be_wasm.aln`, `tests/multi_target/wasm32_e2e_test.aln`.
  - **W4 Win64 COFF, Win32 PAL, `tc-r15` & x64 FFI v2** (`feat/mt2-w4-win64-x64`): `src/obj/xa_obj_coff.aln`, `src/xa_air_rt_pal_win.aln`, `src/ir/xa_ir_asm.aln`, `src/be/x64/xa_be_x64.aln`, `tests/multi_target/platforms/win64_coff_test.aln`.
  - **W5 AArch64 FFI v2, Driver, CLI & XCFramework** (`feat/mt2-w5-a64-cli`): `src/be/a64/xa_be_a64.aln`, `src/xa_comp_mod.aln`, `tools/xa_cli.aln`, `tools/scripts/build-xcframework.aln`, `tests/multi_target/ffi/a64_ffi2_cli_test.aln`.
  - **W6 `exact-markdown` PoC & Persistent Alien Swarm** (`feat/mt2-w6-exact-swarm`): `tests/multi_target/exact_markdown_poc/*`, `tests/multi_target/mt_perf_bench.aln`, `tests/multi_target/mt_fuzz_oracle.aln`, `tools/scripts/mt-swarm.aln`.
- **Wave 2: Coordinator Integration, Derived Regeneration & Adversarial Reviews**: one coordinator merges W1..W6; regenerates `src/xa_compiler_all.aln`, the `src/xa_air_rt_x64_tmpl_*.aln` shards, `docs/rendered/`, and docs (`docs/multi-target.md`, `sync-doc-links --check`); runs ALL 8 verification gates, read-only red-team reviews, and a final post-rebase merge adversarial review; fast-forward pushes to `origin/main`, deletes merged topic branches, and verifies the swarm is live.
