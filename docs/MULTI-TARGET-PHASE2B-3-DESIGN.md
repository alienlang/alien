# Alien Multi-Target Phase 2B & Phase 3 Design: Apple Parity, Android NDK, WebAssembly, Windows x64, FFI v2, Exact PoC & Persistent Perf/Debug Swarm

- **Status**: Approved (Unanimous Opus + Codex + Neon, Round 4)
- **Baseline**: `origin/main` (`c723e602`, containing Phase 1 ELF64 `.o` + C-ABI `!ffi` + Phase 2A Apple Silicon Mach-O `.o` + `libSystem` PAL from `c6bc1b11`)
- **Non-Negotiable Invariants**:
  1. Default static zero-libc Linux ELF64 executables (`--out-elf`) remain bit-for-bit unaffected (zero libc, zero new syscalls, exact Stage-2 == Stage-3 fixed point).
  2. All compiler modules in `src/` strictly obey Stage-0 rules: `xa-` namespace prefix, zero non-tail direct self-recursion, zero src/tools name collisions, pure Alien-S v2 / Lisp, `make templates-check`, `make render-src`, and `./tools/scripts/sync-doc-links.aln --check`.
  3. **Alien-First Scripting Rule (`AGENTS.md`)**: Every new repo-tracked orchestration script (`tools/scripts/mt-swarm.aln`, `tools/scripts/build-xcframework.aln`) is an executable Alien script (`#!/usr/bin/env alien-run`), NOT a `.sh` script.
  4. **Optional-Tool Policy**: Every external tool check (`node`, `bun`, `clang`, `llvm-readobj`, `llvm-objdump`, `cargo`) preflights tool availability and prints `[SKIP] <check>: <tool> not found` when absent; never silently omits or misreports a check as passing.
  5. Zero Apple private SPIs and zero raw `svc` instructions in any Apple Mach-O object; strict iOS compile-time rejection of `!jit`, `!exec`, `--out-elf`, and non-`--lib`, verified at emission level via `llvm-nm -u` and `llvm-objdump -d`.
  6. All parallel workers respect the **16-worker budget (12 core + 4 reviews)**, use session-unique scratch dirs (`/tmp/alien-mt2-<session>/`, `/tmp/alien-mt-swarm-<session>/`), and push topic branches ONLY via explicit `refs/heads/<topic>:refs/heads/<topic>` refspecs.

---

## 1. Unified Target Descriptor Table & Exact 44-Module List (`src/xa_air.aln`, `Makefile`)

### 1.1 Named Capability Constants (Eliminating Magic Masks)
In `src/xa_air.aln`, define named capability mask helpers derived directly from the canonical bits (`io=1`, `fs-ro=2`, `fs-rw=4`, `net=8`, `exec=16`, `actors=32`, `jit=64`, `try=128`, `dyn=256`, `ffi=512`), plus a self-test asserting `xa-air-cap-bit` consistency:
- `CAP-DENY-IOS` = `16 | 64` = **`80`** (`!exec | !jit`)
- `CAP-DENY-WIN64` = `64` = **`64`** (`!jit`, until Win64 JIT W^X is added)
- `CAP-DENY-ANDROID` = `16 | 32 | 64` = **`112`** (`!exec | !actors | !jit`, fail-closed until Android runtime tests prove those subsystems)
- `CAP-DENY-WASM-UNKNOWN` = `2 | 4 | 8 | 16 | 32 | 64` = **`126`** (`!fs-ro | !fs-rw | !net | !exec | !actors | !jit`)
- `CAP-DENY-WASM-WASI` = `8 | 16 | 32 | 64` = **`120`** (`!net | !exec | !actors | !jit`; permits `!io`, `!fs-ro`, `!fs-rw`, `!try`, `!dyn`, `!ffi`)

### 1.2 Ten Canonical Target Descriptors (`xa-tgt-lookup`)
8-tuple `(name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain)`. Note that kernel-common (`"linux-kernel"`) and glibc-userland (`"linux-glibc"`) tags are **explicitly split** so Android NEVER silently inherits glibc-specific routines:

- **`x86-64-linux`:**
  - **Aliases:** `x86_64-linux`, `x86-64`
  - **`isa`:** `"x86-64"`
  - **`os`:** `"linux"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `0`
  - **`impl-chain`:** `("x86-64-linux" "linux-glibc" "linux" "linux-kernel" "x86-64" "portable")`
- **`aarch64-linux`:**
  - **Aliases:** `arm64-linux`, `aarch64`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"linux"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `0`
  - **`impl-chain`:** `("aarch64-linux" "linux-glibc" "linux" "linux-kernel" "aarch64" "portable")`
- **`aarch64-apple-darwin`:**
  - **Aliases:** `aarch64-darwin`, `arm64-apple-darwin`, `arm64-macos`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"darwin"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `1`
  - **`caps-deny`:** `0`
  - **`impl-chain`:** `("aarch64-apple-darwin" "darwin" "apple" "aarch64" "portable")`
- **`aarch64-apple-ios`:**
  - **Aliases:** `arm64-ios`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"ios"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `2`
  - **`caps-deny`:** `80`
  - **`impl-chain`:** `("aarch64-apple-ios" "ios" "apple" "aarch64" "portable")`
- **`aarch64-apple-ios-sim`:**
  - **Aliases:** `arm64-ios-sim`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"ios-sim"`
  - **`obj-fmt`:** `"macho64"`
  - **`sym-pfx`:** `"_"`
  - **`macho-plat`:** `7`
  - **`caps-deny`:** `80`
  - **`impl-chain`:** `("aarch64-apple-ios-sim" "ios-sim" "ios" "apple" "aarch64" "portable")`
- **`aarch64-linux-android`:**
  - **Aliases:** `aarch64-android`, `arm64-android`, `android-arm64`
  - **`isa`:** `"aarch64"`
  - **`os`:** `"android"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `112`
  - **`impl-chain`:** `("aarch64-linux-android" "android" "linux-kernel" "aarch64" "portable")`
- **`x86-64-linux-android`:**
  - **Aliases:** `x86_64-linux-android`, `android-x64`
  - **`isa`:** `"x86-64"`
  - **`os`:** `"android"`
  - **`obj-fmt`:** `"elf64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `112`
  - **`impl-chain`:** `("x86-64-linux-android" "android" "linux-kernel" "x86-64" "portable")`
- **`x86-64-pc-windows-msvc`:**
  - **Aliases:** `x86_64-pc-windows-msvc`, `x86-64-windows`, `win64`
  - **`isa`:** `"x86-64"`
  - **`os`:** `"windows"`
  - **`obj-fmt`:** `"coff64"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `64`
  - **`impl-chain`:** `("x86-64-pc-windows-msvc" "windows" "x86-64" "portable")`
- **`wasm32-unknown-unknown`:**
  - **Aliases:** `wasm32`, `wasm32-web`
  - **`isa`:** `"wasm32"`
  - **`os`:** `"wasm"`
  - **`obj-fmt`:** `"wasm32"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `126`
  - **`impl-chain`:** `("wasm32-unknown-unknown" "wasm32" "portable")`
- **`wasm32-wasi`:**
  - **Aliases:** `wasm32-wasip1`
  - **`isa`:** `"wasm32"`
  - **`os`:** `"wasi"`
  - **`obj-fmt`:** `"wasm32"`
  - **`sym-pfx`:** `""`
  - **`macho-plat`:** `0`
  - **`caps-deny`:** `120`
  - **`impl-chain`:** `("wasm32-wasi" "wasi" "wasm32" "portable")`

Target predicates in `src/xa_air.aln`:
- Existing `xa-tgt-linux-p` stays `(equal (nth 2 td) "linux")` (pure GNU/static Linux).
- New `xa-tgt-android-p`: `(equal (nth 2 td) "android")`.
- New `xa-tgt-linux-kernel-p`: `(or (xa-tgt-linux-p td) (xa-tgt-android-p td))`, used everywhere Linux syscall numbers / ELF64 `ET_REL` apply (all existing `xa-tgt-linux-p` call sites are audited in Wave 0!).
- New `xa-tgt-windows-p`: `(equal (nth 2 td) "windows")`.
- New `xa-tgt-win64-abi-p`: `(and (xa-tgt-x64-p td) (xa-tgt-windows-p td))`.
- New `xa-tgt-tc-r15-p`: `(or (xa-tgt-win64-abi-p td) (and (xa-tgt-x64-p td) (xa-tgt-android-p td)))`, which pins `r15` as `TC` base on BOTH Windows x64 (TEB-safe!) AND `x86-64-linux-android` (avoids `arch_prctl` `SIGSYS` under Android seccomp when `FSGSBASE` is disabled!).
- New `xa-tgt-wasm-p`: `(equal (nth 1 td) "wasm32")`; `xa-tgt-wasi-p`: `(equal (nth 2 td) "wasi")`.
- New `xa-tgt-elf-p`: `(equal (nth 3 td) "elf64")`; `xa-tgt-coff-p`: `(equal (nth 3 td) "coff64")`.

### 1.3 Exact `COMPILER_MODULES` List (40 Existing + 4 New = **44 Stage-0 Modules**)
> Rebase note (2026-12-04): Wave 0 was written against 33 modules (37 with the 4 new ones). origin/main `56e8a05` then split `xa_air_rt_x64_tmpl.aln` into a reader plus 7 generated shards (`xa_air_rt_x64_tmpl_{core,num,data,sys,sb,par,pal}.aln`), so main has 40 modules and the rebased Wave 0 base has **44**. The 4 new modules keep the positions below.
At the time of writing, `Makefile:19` had **33** modules (`ir_asm`, `obj_elf`, `obj_macho`, `stdlib`, `stdlib_embed`, `air`, `air_lower`, `ffi_abi`, `air_rt`, `air_rt_pal`, `air_rt_w1_num`, `air_rt_w1_data`, `air_rt_w1_sys`, `air_rt_w2_sb`, `air_rt_w2_par`, `air_rt_x64_tmpl`, `air_opt`, `air_ra`, `be_x64`, `be_a64`, `comp_analysis`, `comp_mod`, `acr_driver`, `acr_x64_switch`, `acr_a64_switch`, `acr_links`, `acr_runtime`, `acr_dirty_io`, `acr_reactor`, `acr_par`, `acr_pass`, `acr_compile`, `acr_compile_a64`).

We add **4** new Stage-0 modules (total **44** after the rebase onto the 40-module main), placed in exact dependency order:
1. `src/xa_obj_coff.aln` (immediately after `obj_macho.aln`): PE/COFF x86-64 `.obj` + `.pdata`/`.xdata` SEH unwind writer.
2. `src/xa_obj_wasm.aln` (immediately after `obj_coff.aln`): WebAssembly binary (`.wasm`) module encoder.
3. `src/xa_air_rt_pal_win.aln` (immediately after `air_rt_pal.aln`): Win32 PAL routines (`(windows ...)` impls, zero POSIX/syscall refs).
4. `src/xa_be_wasm.aln` (immediately after `be_a64.aln`): Verified AIR-L → Wasm32 compiler + shadow-stack Cheney copying GC + WASI/host FFI bridge.

In Wave 0, all 4 start as pure no-op Stage-0 stubs (`xa-*-stub` returning `nil`), registered across `Makefile`, `tools/xa_cli.aln`, `tools/xa_self_test.aln`, and `tools/xa_run_tests.aln`, and verified to pass exact **Stage-2 == Stage-3** fixed point + Phase 0 BEFORE Wave 1 starts.

---

## 2. Track A: Phase 2B: macOS & iOS Runtime Parity + CI Workflow

### 2.1 Complete Apple PAL Audit & Replacements (`src/xa_air_rt_pal.aln`, `src/xa_air_rt.aln`, `src/xa_air_rt_w1_sys.aln`, `src/xa_air_rt_w2_par.aln`)
Audit every `-PAL_ENOSYS` / Apple branch in `src/xa_air_rt*.aln` and replace with public `libSystem` implementations (zero private SPIs, zero raw `svc`):

1. **`newfstatat` & `statx` (`rt_pal_sys_fstatat`, `rt_pal_sys_statx`)**:
   - Calls `_fstatat(darwin_dirfd, path, darwin_stat_144, darwin_flags)` where `AT_FDCWD (-100 -> -2)` and `AT_SYMLINK_NOFOLLOW (0x100 -> 0x20)`.
   - Reads arm64 Darwin 144-byte `struct stat` (`st_mode@4:u16`, `st_nlink@6:u16`, `st_ino@8:u64`, `st_uid@16:u32`, `st_gid@20:u32`, `st_atimespec@32:i64/i64`, `st_mtimespec@48:i64/i64`, `st_ctimespec@64:i64/i64`, `st_size@96:i64`; verified by `static_assert`/`offsetof` in Apple CI!).
   - Translates directly into **AArch64 Linux** layout expected by `xa_air_rt_w1_sys.aln`:
     - `struct stat` (AArch64 Linux): `st_ino@8:u64`, `st_mode@16:u32`, `st_nlink@20:u32`, `st_uid@24:u32`, `st_gid@28:u32`, `st_size@48:i64`, `st_atime@72:i64`, `st_mtime@88:i64`, `st_ctime@104:i64`.
     - `struct statx` (Linux): `stx_mask@0:u32`, `stx_nlink@16:u32`, `stx_uid@20:u32`, `stx_gid@24:u32`, `stx_mode@28:u16`, `stx_ino@32:u64`, `stx_size@40:u64`, `stx_mtime_sec@80:i64`, `stx_mtime_nsec@88:u32`.
2. **Stream-Correct Directory Enumeration (`rt_pal_dir_list` under `(impl (apple ...))` in `xa_air_rt_w1_sys.aln` / `xa_air_rt_pal.aln`)**:
   - **Never** re-open `_fdopendir(_dup(fd))` per `getdents64` chunk (which drops buffered entries!).
   - Instead, `list-dir` calls a single PAL routine `rt_pal_dir_list(path_cstr)` on Apple targets that opens **one** `DIR*` via `_opendir(path)`, loops `_readdir(dirp)` reading arm64 64-bit-inode Darwin `struct dirent` (`d_ino@0:u64`, `d_seekoff@8:u64`, `d_reclen@16:u16`, `d_namlen@18:u16`, `d_type@20:u8`, `d_name@21`) directly into an Alien cons list (skipping `.` and `..`), and closes with `_closedir(dirp)` exactly once! Zero dropped entries, zero seek/buffer drift, tested with >500-entry directories!
3. **Signal Handling (`rt_pal_sys_sigaction`)**:
   - Translates signal numbers (`SIGINT=2`, `SIGQUIT=3`, `SIGKILL=9`, `SIGPIPE=13`, `SIGALRM=14`, `SIGTERM=15`, `SIGCHLD: 17->20`, `SIGUSR1: 10->30`, `SIGUSR2: 12->31`) AND Darwin `sa_flags` (`SA_NOCLDSTOP: 1->8`, `SA_NOCLDWAIT: 2->0x20`, `SA_SIGINFO: 4->0x40`, `SA_ONSTACK: 0x08000000->1`, `SA_RESTART: 0x10000000->2`, `SA_RESETHAND: 0x80000000->4`) into 16-byte Darwin `struct sigaction` (`__sigaction_u@0:u64`, `sa_mask@8:u32`, `sa_flags@12:i32`) and calls `_sigaction`.
4. **Resource Limits (`rt_pal_sys_getrlimit`, `rt_pal_sys_prlimit64`)**:
   - Maps ALL runtime/sandbox Linux resource IDs to Darwin constants:
     `RLIMIT_CPU (0->0)`, `RLIMIT_FSIZE (1->1)`, `RLIMIT_DATA (2->2)`, `RLIMIT_STACK (3->3)`, `RLIMIT_CORE (4->4)`, `RLIMIT_RSS (5->5)`, `RLIMIT_NPROC (6->7)`, `RLIMIT_NOFILE (7->8)`, `RLIMIT_MEMLOCK (8->6)`, `RLIMIT_AS (9->5)`.
   - Translates `RLIM_INFINITY` (`0x7fffffffffffffff` Darwin ↔ `-1` Linux) bidirectionally via `_getrlimit` / `_setrlimit`.
5. **GC-Safe Worker Thread Spawning (`rt_pal_thread_spawn_tc`)**:
   - **Signature**: `rt_pal_thread_spawn_tc(entry_fn_ptr, arg, tc_ptr, out_tid_ptr) -> i64` (0 on success, `-PAL_errno` on error).
   - **Target-Conditioned Stack Allocation (Zero Leaked `mmap`s)**: On Linux (`rt_clone_thread`), callers allocate a raw stack mapping via `mmap` and pass `stack_top`. On Apple (`(impl (apple ...))`), callers **skip** that manual `mmap` stack allocation completely and pass `(entry_fn, arg, tc, out_tid)` directly to `rt_pal_thread_spawn_tc`, letting `_pthread_attr_setstacksize(&attr, 8388608)` allocate and automatically reclaim the **8 MiB** pthread stack on thread exit!
   - `rt_pal_thread_spawn_tc` allocates a tiny 32-byte start-packet `{entry_fn, arg, tc, flags}`, configures `pthread_attr_t` with 8 MiB stack (`_pthread_attr_init` + `_pthread_attr_setstacksize`), calls `_pthread_create(out_tid_ptr, &attr, rt_pal_pthread_trampoline, pkt)`, and destroys `attr`.
   - `rt_pal_pthread_trampoline(pkt)` (C-ABI `no-tc` routine): saves callee-saved `x19..x28`, extracts `{entry_fn, arg, tc, flags}`, frees `pkt`, sets `x28 = tc`, initializes **`x27 = [tc+16]` (`hp`)** and **`x26 = [tc+24]` (`hl`)** (matching `src/xa_air_rt_w2_par.aln:638-643`, where `[tc+0]` is TC base and `[tc+8]` is thread ID!), `[tc+504] = rt_pal_stack_limit_raw()`, establishes a hard-terminated `[x29]=0, [x29-8]=0` frame, binds `pthread_setspecific(rt_lib_tls_key, tc)` when in `--lib` mode (matching Alien's actual per-thread isolated TC model: `rt_w2p_alloc_thread_tc`/`rt_w2p_dead_push` and `rt_lib_attach_tc`), calls `entry_fn(arg)`, clears TLS binding on exit if set, restores `x19..x28`, and returns `NULL`!
   - Migrates **100% of thread launches** across the runtime: `src/xa_air_rt_w2_par.aln` AND **all 7 ACR `rt_clone_thread` call sites**:
     - `src/xa_acr_reactor_core.aln`: `rt_acr_reactor_ensure` (fallback reactor threads); `src/xa_acr_reactor_node.aln`: `rt_acr_ctrl_ensure` (control worker), `rt_acr_node_accept_loop` (node connection loop), `rt_acr_node_listen` (node accept loop), `rt_acr_node_connect` (`rt_acr_peer_watch_loop`).
     - `src/xa_acr_runtime.aln`: line **1278** (`rt_acr_worker_entry` scheduler workers).
     - `src/xa_acr_dirty_io_pool.aln`: `rt_acr_dio_spawn_worker` (dirty I/O worker creation).
6. **macOS-Only Subprocess (`rt_pal_spawn_exec`) & JIT (`rt_pal_jit_alloc`, `rt_pal_jit_write_protect`)**:
   - **Emission-level iOS isolation**: placed strictly inside `(impl (darwin ...) (ios (ret -38)) (ios-sim (ret -38)))`; target impl pruning runs BEFORE reachability/object emission, guaranteeing `_posix_spawn`, `_posix_spawnattr_*`, `_posix_spawn_file_actions_*`, `MAP_JIT`, `_pthread_jit_write_protect_np`, and `_sys_icache_invalidate` **never appear in iOS / iOS-sim `.o` files** (enforced by `llvm-nm -u` test gate!).
   - `rt_pal_spawn_exec` configures `posix_spawnattr_t` with `POSIX_SPAWN_SETSIGDEF` (resetting `SIGPIPE` to `SIG_DFL` so spawned children do not inherit Alien's ignored `SIGPIPE`!) + `POSIX_SPAWN_CLOEXEC_DEFAULT` (preventing fd leaks), wires stdin/stdout/stderr via `posix_spawn_file_actions_adddup2`, passes explicit `argv`/`envp`, calls `_posix_spawn`, destroys attr/actions, and returns child PID or `-PAL_errno`.

### 2.2 Target-Aware Darwin `kqueue` + `EVFILT_USER` ACR Reactor (`src/xa_acr_reactor.aln`, `src/xa_acr_compile_a64.aln`)
1. **Zero `svc` Guarantee**: Make `xa-acr-reactor-manifest-for` and `src/xa_acr_compile_a64.aln` accept the full target descriptor `td`. Emit `xa-acr-reactor-a64-asm-ir` (the 6 raw Linux `svc 0` stubs) **ONLY** when `(xa-tgt-linux-kernel-p td)`. On Apple targets, ZERO raw `svc` stubs exist in the manifest or object!
2. **Exact ABA-Safe `kqueue` Protocol**:
   - Creation: `_kqueue()` → `kqfd`, register persistent wake event `{ident=1, filter=EVFILT_USER(-10), flags=EV_ADD|EV_CLEAR(0x0021), fflags=0, data=0, udata=0}`.
   - Wake: `_kevent(kqfd, &{ident=1, filter=-10, flags=0, fflags=NOTE_TRIGGER(0x01000000), data=0, udata=0}, 1, 0, 0, 0)`.
   - Arm fd (`rt_acr_reactor_arm_fd`):
     - Persistent owned handle (`persist != 0`): `flags = EV_ADD | EV_CLEAR (0x0021)`, **`udata = (gen << 32) | (fd + 1)`** (identical ABA/UAF-proof generation token as Linux `epoll`!).
     - Non-persistent fd (`persist == 0`): `flags = EV_ADD | EV_ONESHOT (0x0011)`, `udata = fd + 1`.
     - `EVFILT_READ (-1)` for read interest, `EVFILT_WRITE (-2)` for write interest.
   - Poll loop: `_kevent(kqfd, 0, 0, ev_buf, 64, &ts)` decoding 32-byte Darwin `struct kevent` (`ident@0:u64`, `filter@8:i16`, `flags@10:u16`, `fflags@12:u32`, `data@16:i64`, `udata@24:u64`).
   - All **7** ACR `rt_clone_thread` calls (`src/xa_acr_reactor_core.aln` and `src/xa_acr_reactor_node.aln` (5 sites), `src/xa_acr_runtime.aln:1278`, `src/xa_acr_dirty_io_pool.aln:1989`) dispatch through `rt_pal_thread_spawn_tc` on Apple targets (skipping Linux manual `mmap` stack allocation so pthreads owns and reclaims the 8 MiB stack cleanly).
   - Socket constants (`F_SETFL`, `O_NONBLOCK=0x0004`, `SOL_SOCKET=0xffff`, `SO_REUSEADDR=0x0004`, `SO_ERROR=0x1007`) and Darwin `sockaddr_in`/`sockaddr_un` (`sin_len`/`sun_len` byte 0, family byte 1) dispatched via `(impl (apple ...) (linux-kernel ...))`.

### 2.3 GitHub Actions Multi-Target CI Workflow (`.github/workflows/multi-target.yml`)
Defines 3 clean jobs: `linux-x64` (full suite + Wasm32 Node/Bun + Win64 COFF + Android ELF + Exact PoC), `linux-aarch64` (`ubuntu-24.04-arm` live native C99/C++ E2E), and `macos-arm64` (`macos-14` live native `clang`/`ld64` execution + `offsetof(struct stat)`/`offsetof(struct dirent)`/`offsetof(struct kevent)` C compile-time assertions + `kqueue` ACR test + iOS Simulator staticlib check).

---

## 3. Track B: Android NDK (`aarch64-linux-android`, `x86-64-linux-android`)

1. **Clean Kernel vs Glibc Separation**:
   - `impl-chain` uses `"linux-kernel"` (NOT `"linux"` or `"linux-glibc"`), so Android inherits kernel-common Linux syscalls (`mmap`, `futex`, `read`, `write`, `openat`, `clock_gettime`, `socket`) while NEVER silently inheriting glibc-specific userland wrappers.
   - `caps-deny = 112` (`!exec | !actors | !jit`) fails closed on unverified subsystems while allowing pure compute, `!io`, `!fs-ro`, `!fs-rw`, `!net`, `!try`, `!dyn`, and `!ffi` JNI libraries.
2. **Seccomp-Safe TC on `x86-64-linux-android`**:
   - Android's app seccomp filter kills `arch_prctl(ARCH_SET_GS)` with `SIGSYS` on emulators/devices lacking `FSGSBASE`.
   - `x86-64-linux-android` uses **`xa-tgt-tc-r15-p = t`** (pinning `r15` as `TC` with SysV x86-64 ABI, fetching `TC` via Bionic `pthread_getspecific` on trampoline entry: ZERO `gs:`, ZERO `arch_prctl`, ZERO `FSGSBASE` dependency, zero interference with Bionic's `fs:` TLS!).
   - `aarch64-linux-android` pins `x28` as `TC` and uses Bionic `pthread_getspecific` (unchanged from `aarch64-linux --lib`, zero `x18` touch).
3. **Zero Glibc Symbols & NDK CLI Integration**:
   - No glibc symbols (`__errno_location`, `__libc_start_main`, `@GLIBC_*`) are referenced anywhere (enforced by `llvm-nm -u` test gate; any Bionic errno access uses `__errno`).
   - `--android-api <N>` (default `26`, Android 8.0+) selects `<arch>-linux-android<N>-clang -shared -llog` when `--link-shared` is used with Android NDK (no `-lpthread` since Bionic includes pthreads in `libc.so`).
   - `tests/multi_target/android_ndk_test.aln` verifies both `aarch64-linux-android` and `x86-64-linux-android` ELF64 `.o` outputs (`llvm-readobj`, `llvm-objdump`, `llvm-nm -u`: zero `TEXTREL`, `.note.GNU-stack`, zero `gs:`/`arch_prctl` on x86-64 Android, zero glibc symbols) and validates a generated C99 JNI bridge with `clang -fsyntax-only`.

---

## 4. Track C: Phase 3A WebAssembly (`wasm32-unknown-unknown` & `wasm32-wasi`)

### 4.1 Explicit Input Boundary: Verified Post-H2L AIR-L
`src/xa_be_wasm.aln` takes **ONLY verified, post-H2L AIR-L** (after `xa-air-lower-mod` + `xa-air-opt-mod`, the exact same target-independent AIR-L consumed by `xa_be_x64.aln` and `xa_be_a64.aln`!).
- Every AIR-L opcode and terminator (`l.const`, `l.add/sub/mul/div/mod/and/or/xor/shl/shr/sar`, `l.cmp.*`, `l.fadd/fsub/fmul/fdiv/fcmp/itof/ftoi`, `l.tag/untag/tag.check`, `l.load/store`, `l.alloc`, `l.tc.load/tc.store`, `l.call`, `l.call.ind`, `l.call.rt`, `call.ext`, `call.ext.raw`, `br`, `br.cond`, `ret`, `trap`) has an explicit lowering entry.
- **Fail-closed compilation**: any unsupported AIR opcode or unimplemented `rt_*` helper causes a clear compile-time error (never silently emitting invalid Wasm indices!).

### 4.2 Wasm32 Value Representation & Checked Linear Memory Layout
- **Tagged `val` (`i64`)**:
  - Fixnums, booleans (`nil`/`t`), characters, and boxed `f64` IEEE-754 bits preserve Alien's exact 64-bit value semantics (`fixnum = (n << 3) | 0`, 61-bit signed integer range identical to native!).
  - Heap-pointer tagged values store a **32-bit 8-byte-aligned linear-memory offset** zero-extended into `i64` with the low 3 tag bits: `val = (i64.extend_i32_u(ptr_i32 & ~7)) | tag3` (upper 32 bits are always `0`).
  - Dereferencing a heap pointer verifies `ptr_i32 >= 0x1000` and `< $mem_bytes` before `i64.load`/`i64.store`, trapping on null/OOB/wraparound.
- **Linear Memory Map** (initial **128 pages = 8 MiB**, max 4096 pages = 256 MiB):
  - `0x0000_0000 .. 0x0000_0FFF` (4 KiB): Guard / null page.
  - `0x0000_1000 .. 0x0001_0FFF` (64 KiB): Static `.rodata` (string/symbol/const literals; **excluded from GC relocation** because `< $from_base`) + fixed `TC` struct (`hp`, `hl`, `from_base`, `to_base`, `semi_size`, `shadow_sp`, `last_err_buf`, `extra_args[64]`, `mv_slots`).
  - `0x0001_1000 .. 0x0005_0FFF` (256 KiB): **Shadow Root Stack** (up to 32,768 simultaneous live `val` roots; checked for overflow against `0x0005_1000` on every frame push!).
  - `0x0005_1000 .. 0x0045_0FFF` (**4 MiB**): **Non-Moving Host FFI Exchange Arena** (`alien_wasm_alloc(n) -> i32`, `alien_wasm_free(ptr, n)` free-list allocator; holds large benchmark documents + expanded JSON outputs with ample headroom; never relocated by Cheney GC, though JS/Bun callers MUST still re-create `Uint8Array`/`DataView` wrappers if `memory.grow` runs!).
  - `0x0045_1000 ..`: **Semi-Space Managed Heap** (From-Space / To-Space, ~3.6 MiB initial, dynamically expanded via `memory.grow` up to the 256 MiB ceiling check).

### 4.3 Sound Copying GC & Shadow-Stack Reload Protocol
To guarantee **100% soundness under moving Cheney copying GC** (zero dangling from-space pointers!):
1. Every Wasm function that contains at least one safepoint (`l.alloc`, `l.call`, `l.call.ind`, `l.call.rt` that may allocate, or `call.ext` that may reenter; a direct call to a function of the no-collection set of section 4.5 is not one) reserves `K` shadow-stack slots on entry (checking `$shadow_sp + K*8 <= SHADOW_LIMIT`, trapping cleanly on overflow) and **zero-initializes** all `K` slots (`0` = fixnum 0 / non-pointer).
2. **Spill-before & Reload-after every safepoint**:
   - Every SSA `val` value live across a safepoint is assigned a shadow-stack slot `s_i`.
   - Immediately **before** the safepoint, live `val` locals are stored into `[frame_shadow_base + s_i*8]`, unless the slot already holds the local's current value on every path (section 4.5); a slot keeps its value after a reload, which is safe because every collection forwards each slot of a live frame and the arena-exit scrub clears the dead ones. Constants that are never heap pointers (fixnums, `nil`, static pointer-free literals) get no slot.
   - Immediately **after** the safepoint, EVERY live `val` local is **reloaded** from `[frame_shadow_base + s_i*8]`! (Thus if Cheney GC moved the object and updated the shadow slot, the Wasm local immediately receives the new To-Space address!)
   - **Rule P1 preserved**: raw untagged interior `ptr` values are forbidden across safepoints (already verified by `alien-ir-verify`).
3. **GC Root Scanning (`rt_wasm_gc`)**:
   - Scans the entire active shadow stack `[0x11000 .. $shadow_sp)` PLUS static roots and `TC` extra-arg/MV slots, forwarding every tagged heap pointer with `addr >= $from_base && addr < $from_base + $semi_size` to To-Space and rewriting each slot in place.
   - On function return (and before tail-call jump), pops `$shadow_sp -= K*8`.

### 4.4 Uniform Closure `call_indirect` ABI, WASI Layout & Binary Encoder (`src/xa_obj_wasm.aln`)
- **Uniform Closure Signature**:
  - Direct known `def` calls use direct Wasm `call $fn` with exact parameter counts (zero overhead!).
  - ALL indirect/closure entries in the `funcref` Table (Section 4) share **ONE uniform Wasm signature**:
    `(type $clo_sig (func (param $env i64) (param $argv_ptr i32) (param $argc i32) (result i64)))`
    where arguments are placed in the non-moving `TC` arg-staging buffer (scanned as GC roots!) and checked for arity in the closure wrapper thunk! Zero `call_indirect` type-index traps across arbitrary arities and `&rest`!
- **WASI Preview 1 (`wasm32-wasi`)**:
  - Imports `wasi_snapshot_preview1`: `fd_write(fd:i32, iovs:i32, iovs_len:i32, nwritten:i32) -> i32`, `fd_read(fd:i32, iovs:i32, iovs_len:i32, nread:i32) -> i32`, `clock_time_get(id:i32, precision:i64, time:i32) -> i32`, `proc_exit(code:i32)`.
  - Exact 8-byte Wasm32 `ciovec` layout in linear memory: `buf_ptr@0:u32`, `buf_len@4:u32`; `nwritten` is a 4-byte `u32` pointer.
- **Host FFI (`export-c` / `extern-c`)**:
  - `i64`/`u64`/`int` ↔ `i64` (JS `BigInt`); `i32`/`u32`/`bool`/`c-ptr`/`c-str` ↔ `i32`; `f64` ↔ `f64`; `void` ↔ `()`.
  - `c-str` parameters are copied from the host's linear-memory pointer into a managed Alien string; raw moving-heap pointers are NEVER returned across Wasm exports.
  - Exported helpers: `"memory"`, `"alien_wasm_alloc"`, `"alien_wasm_free"`, `"alien_abi_version"`, `"alien_last_error"`, every `(export-c ...)`, plus `"_start"` (`wasm32-wasi`) or `"main"` (standalone `wasm32-unknown-unknown`).
- **CFG Structuring**: Forward branches use nested Wasm blocks only at targets that need a label. Ordinary fallthroughs still assign block parameters in parallel, without branching. Backward edges go to a Wasm `loop`; if a loop can re-enter at a non-entry block, a compact `br_table $pc` dispatches only to the entry and actual backward targets.
- **Live Verification**: Executed LIVE in **Node v24 (V8)** AND **Bun 1.4.2 (JSC)** (with `[SKIP]` preflight if absent), validating `WebAssembly.validate`, forced GC-after-every-alloc stress, nested closures, WASI stdout, host imports/exports, and differential parity against native x86-64 `-O1`/`-O2`!


### 4.5 Code Size and Speed Passes (`src/xa_be_wasm.aln`, `src/xa_be_wasm_isel.aln`, `src/xa_obj_wasm.aln`)
- **Body post-pass** (`xa-obj-wasm-pp-body`): every function body is decoded instruction by instruction (an unknown opcode is a compile error, so immediates are never mistaken for opcodes). `local.set x; local.get x` becomes `local.tee x`, or nothing when that get is the only read of `x`; an integer compare followed by `i32.eqz` becomes the inverse compare; locals that are never touched are dropped and the most used ones take the indices below 128 (one-byte LEB).
- **Single-use local copies**: Within a straight-line region, a copy to a local with one write and one read can be replaced by a read of its source. The pass keeps the copy if the source was reassigned (including a GC reload), if control flow crosses a join or loop boundary, or if the local has further uses.
- **Static data**: Wasm keeps the public export lookup table but omits the extension for native backtraces. Active segments skip zero runs of 16 or more bytes without changing the static image layout. Memory starts zeroed, and the emit pass caps splitting at 100,000 segments for engine compatibility.
- **Shared trap block**: a failed bounds check is a `br_if` into one block per function that calls `rt_wasm_oob_trap` (branch labels that leave the body are shifted past the wrapper), and the check compares `addr - 4096` against per-width limit globals (`$memlim4k - nb`, resynced on every memory growth). A load or store with a nonzero constant offset `k` adds `k - 4096` and puts the 4096 back in its memarg offset.
- **Dead-function shaking** (`xa-obj-wasm-pp-shake`): functions that no export, closure table slot or start function reaches are dropped after code generation, renumbering calls, exports, table elements and the name section.
- **No-collection calls** (`xa-be-wasm-nogc-set`): a function collects when it has a safepoint other than a direct call to a known function, or calls or tail-calls one that collects (closure, host and unknown callees always collect). Direct calls to the other functions are not safepoints, so live `val`s are neither spilled nor reloaded around them.
- **Branches**: a forward, argument-free conditional edge is a single `br_if`; when the true side falls through, the false side gets an inverted `br_if`.
- **Shadow slots keep their value**: a reload after a safepoint no longer zeroes the slot. Every collection forwards each slot of a live frame, and the arena-exit scrub clears the slots not live across `h.arena.exit` before `rt_arena_exit` rewinds, so a stale slot is always a valid root.
- **Synced spills** (`xa-be-wasm-ssync-*`): a forward must-analysis skips the spill store of a val whose slot already holds its current local value on every path (after an earlier spill or reload, until a redefinition, block parameter or arena-exit scrub). Every live val is still reloaded after each safepoint.
- **Constants**: an `h.const` of `nil` or a fixnum is rematerialized as an `i64.const` at its uses when that word is one LEB byte or has at most one use, as on native. Such constants, and static pointer-free literals (non-empty strings, boxed `f64`), get no shadow slot: they are never heap pointers, and static data never moves.
- **Wasm runtime override**: `rt_fatal_str` keeps only the report and exit; wasm denies `!jit` and `!actors` (while supporting catchable `!try` via Wasm EH or zero-EH-opcode `--wasm-no-eh` error-flag unwinding), so the sandbox, JIT-unwind, and lock-release paths are dead.
- **Name section**: closure-entry thunks (`__thunk_<f>`) are left unnamed; the next frame already names the callee.
- On `examples/alien_os` (`--target wasm32-web -O2`) these passes cut the module from 894,005 B to 629,460 B (code section 771,720 B to 509,218 B, gzip -9 281,518 B to 200,856 B). On the stateful `examples/alien_os/os_wasm_live.aln` kernel, the slot, constant, override and name changes cut the module from 882,254 B to 743,826 B (-15.7%).
---

## 5. Track D: Phase 3B Windows x86-64 (`x86-64-pc-windows-msvc`)

### 5.1 Complete Win64 RA, GC-Root & `r15` Pinned-TC Contract
Windows x64 NEVER touches `gs:` (which points to the Windows TEB) and NEVER uses the SysV precompiled template table (`src/xa_air_rt_x64_tmpl.aln`):

1. **Dedicated Win64 Target Descriptor in `src/xa_air_ra.aln` (`xa-air-ra-target-win64`)**:
   - **Pinned (non-allocatable)**: `r12` (`HP`), `r13` (`HL`), **`r15` (`TC`)**, `rbp` (`FP`), `rsp` (`SP`).
   - **GC Root Registers (2 instead of 3)**: `("rbx" "r14")` (mask **`16392`** = `(1<<3) | (1<<14)`, vs SysV `49160` = `rbx|r14|r15`).
   - **Allocatable Scratch/General GPRs**: `rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11` (plus `rbx, r14` as callee-saved/root GPRs; `r15` is **completely excluded** from allocatable, root, and scratch sets!).
   - **Win64 Nonvolatile XMMs**: `xa-air-ra-target-win64` models `xmm6..xmm15` as callee-saved (`fpsave = ("xmm6".."xmm15")`) or restricts internal FP allocation to `xmm0..xmm5` (scratch on Win64) when `win64-abi`, PLUS every C-callable entry trampoline saves/restores `xmm6..xmm15` as defense-in-depth! (Restricting internal Alien FP regalloc on Win64 to `xmm0..xmm5` + saving `xmm6..xmm15` on C entrypoints guarantees zero accidental clobber even in hand-written runtime routines!)
2. **Audit of ALL `r15` & `gs:` Sites Across `xa_comp_mod.aln`, `xa_be_x64.aln`, `xa_air_rt.aln`, `xa_ir_asm.aln`**:
   - **`src/xa_comp_mod.aln` (Frozen in Wave 0 so W4 & W5 stay 100% disjoint!)**:
     - `rt_gc_entry` (`src/xa_comp_mod.aln:10486`) and `rt_sb_longjmp` (`src/xa_comp_mod.aln:11006`): under `tc-r15`, save/scan/reload **2** GC roots (`rbx`, `r14`) instead of 3 (NEVER push/reload/scan `r15` as a heap root!).
     - x64 `rt_clone_thread` (`src/xa_comp_mod.aln:10951`, which emits Linux `syscall` + `arch_prctl`): gated out under Windows and `x86-64-linux-android` (`tc-r15`), returning `-38` (`-ENOSYS`) or dispatching through `rt_pal_thread_spawn_tc` so neither `syscall` nor `arch_prctl` ever enters a Win64/Android-x64 object!
   - **`src/xa_be_x64.aln`**:
     - `xa-be-x64-lv-step` (`line 11322`): root mask = `16392` (`rbx|r14`) when `(xa-tgt-tc-r15-p td)`, `49160` otherwise.
     - `xa-be-x64-remap-callee-saved` & `xa-be-x64-sw-cs-reg-p` (`lines 13570, 13656`): NEVER remap/sink `r15` (`15`) when `(xa-tgt-tc-r15-p td)`.
     - Bypass `xa-be-x64-tramp-emit-gs-restore` (`line 17859`) and `call.ext` `gs:` swap (`line 4659`) completely under `tc-r15`!
     - Always bypass `xa_air_rt_x64_tmpl.aln` when `(xa-tgt-tc-r15-p td)` (compiling all runtime routines on-the-fly with `xa-air-ra-target-win64` or `xa-air-ra-target-x64-r15`).
   - **`src/xa_air_rt.aln`** (`rt_tail_guard`, `rt_tail_guard_chk` at `line 6988`):
     - All `gs:` opcodes (`70`, `71`, `150`) remain the single uniform IR representation for TC access, automatically lowered at instruction-sizing & encoding time in `xa_ir_asm.aln`!
   - **`src/xa_ir_asm.aln` (`tc-r15` Encoder + Sizer Mode)**:
     - Because ALL 55+ `gs:` emissions in `xa_be_x64.aln` and `xa_air_rt.aln` go through opcodes **`70`** (`mov reg, gs:[disp32]`), **`71`** (`mov gs:[disp32], reg`), and **`150`** (`mov qword gs:[disp32], imm32`), adding a `tc-r15` boolean flag to BOTH **`xa-inst-size`** AND **`xa-encode-inst`** cleanly converts **100% of TC accesses** into `[r15 + disp32]` in one authoritative place:
       - Op `70` (`mov r64, [r15 + disp32]`): `REX.W | (r>=8 ? 4 : 0) | 1 (B=1 for r15)` + `8B` + `ModRM(10, r&7, 7)` + `disp32` = **7 bytes** (vs 9 bytes for `gs:`).
       - Op `71` (`mov [r15 + disp32], r64`): `REX.W | (r>=8 ? 4 : 0) | 1` + `89` + `ModRM(10, r&7, 7)` + `disp32` = **7 bytes**.
       - Op `150` (`mov qword [r15 + disp32], imm32`): `49 C7 87 <disp32> <imm32>` = **11 bytes** (vs 13 bytes for `gs:`).
     - **Fail-closed encoder assertions**: when `tc-r15` is active, `xa-encode-inst` rejects opcodes `177` (`rdgsbase`), `178` (`wrgsbase`), and (on Windows) opcode `20` (`syscall`) at compile time!
     - **2-Root Parity Test**: Verify `-O1 == -O2 == GC64K` parity on x86-64 Linux with `tc-r15` (2 GC roots) enabled in a unit test so Win64/Android-x64 2-root RA/GC is proven live on real hardware!

### 5.2 Win64 C-ABI Trampolines, TLS Safety & `LastError` Preservation
- **ALL C-Callable Entrypoints** (`export-c`, all 5 `<pfx>alien_*` lifecycle exports, `ffi-callback` thunks, and `CreateThread` worker entrypoints):
  1. Immediately establish frame + save ALL Win64 nonvolatile GPRs (`rbx, rbp, rdi, rsi, r12, r13, r14, r15`) AND `xmm6..xmm15` (`160` bytes at 16-byte-aligned slots) AND **spill all 4 volatile inbound argument slots (`rcx/xmm0`, `rdx/xmm1`, `r8/xmm2`, `r9/xmm3`)** BEFORE calling any Win32 API!
  2. Save caller's `GetLastError()` into a stack slot, call `TlsGetValue(rt_win_tc_tls_idx)` (with 32-byte shadow space and 16-byte stack alignment), if `NULL` auto-attach via `rt_lib_enter`, load `r15 = tc`, and restore caller's `SetLastError(saved_err)` before entering Alien!
  3. On exit, restore `xmm6..xmm15`, all nonvolatile GPRs, and return result in `rax`/`xmm0`.
- **Outbound Win64 `call.ext` / `call.ext.raw`**:
  - Positional arg slots `0..3` (`rcx/xmm0`, `rdx/xmm1`, `r8/xmm2`, `r9/xmm3`; variadic float args duplicated into matching GPR!), stack args `4..15` at `[rsp + 32 + (slot - 4)*8]`, mandatory 32-byte shadow space `[rsp + 0..32]`, 16-byte `rsp` alignment right before `call`.

### 5.3 PE/COFF x86-64 `.obj` Writer & Real `.pdata`/`.xdata` Unwind Records (`src/xa_obj_coff.aln`)
- **Sections**: `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, `.pdata` (`IMAGE_FILE_MACHINE_AMD64 = 0x8664`, `TimeDateStamp = 0`).
- **COFF Relocation Semantics Table** (REL inline addends, NOT ELF RELA!):
  - **`x64-plt32` / `call rel32`:**
    - **COFF Type:** `IMAGE_REL_AMD64_REL32 (4)`
    - **Inline Section Bytes Written:** `addend + 4` (`0` for standard `call rel32`)
    - **Use Case:** Direct calls & RIP-rel with 0 trailing bytes
  - **`x64-pc32` (0 trailing imm):**
    - **COFF Type:** `IMAGE_REL_AMD64_REL32 (4)`
    - **Inline Section Bytes Written:** `addend + 4`
    - **Use Case:** `lea reg, [rip+disp32]`, `mov reg, [rip+disp32]`
  - **`x64-pc32` (`K=1..5` trailing bytes):**
    - **COFF Type:** `IMAGE_REL_AMD64_REL32_1..5 (5..9)`
    - **Inline Section Bytes Written:** `addend + 4 + K`
    - **Use Case:** RIP-rel instructions with `K`-byte immediate
  - **`x64-abs64`:**
    - **COFF Type:** `IMAGE_REL_AMD64_ADDR64 (1)`
    - **Inline Section Bytes Written:** `addend` (8 bytes LE)
    - **Use Case:** `.data`/`.rdata` 64-bit symbol pointers
  - **`.pdata` RVA:**
    - **COFF Type:** `IMAGE_REL_AMD64_ADDR32NB (3)`
    - **Inline Section Bytes Written:** `offset` (4 bytes LE)
    - **Use Case:** `BeginAddress`, `EndAddress`, `UnwindInfoAddress`
- **Prologue-Derived `.xdata` / `.pdata` Unwind Records**:
  - Emit a 12-byte `RUNTIME_FUNCTION` entry in `.pdata` (3 `IMAGE_REL_AMD64_ADDR32NB` relocs) for **every non-leaf function** (user `def`, runtime routines, `export-c` trampolines, lifecycle exports, `ffi-callback` thunks).
  - Derive `.xdata` `UNWIND_INFO` (`Version=1, Flags=0`) directly from the function's actual prologue metadata: `UWOP_PUSH_NONVOL (0)`, `UWOP_SET_FPREG (3)`, `UWOP_ALLOC_SMALL (2)` when frame `<= 128B`, **`UWOP_ALLOC_LARGE (1)`** when frame `> 128B`, and **`UWOP_SAVE_XMM128 (8)`** for saved `xmm6..xmm15`, emitted in descending `CodeOffset` order with even-slot padding!
  - Track exact COFF symbol table indices accounting for 18-byte auxiliary records after every section symbol (`NumberOfAuxSymbols = 1`) and `@feat.00` absolute symbol; handle `> 65,535` relocations via `IMAGE_SCN_LNK_NRELOC_OVFL`.

### 5.4 Win32 PAL (`src/xa_air_rt_pal_win.aln`)
Pure Win32 public APIs (linkable with standard `kernel32.lib` + `ws2_32.lib` + `bcrypt.lib`, with **ZERO extra `Synchronization.lib` dependency!**):
- Memory: `VirtualAlloc`, `VirtualFree`, `VirtualProtect`.
- Futex/Parking: **64-bucket `SRWLOCK` + `CONDITION_VARIABLE` table** using `InitializeSRWLock`, `AcquireSRWLockExclusive`, `ReleaseSRWLockExclusive`, `InitializeConditionVariable`, `SleepConditionVariableSRW`, `WakeConditionVariable`, `WakeAllConditionVariable` (all exported natively by `kernel32.lib` since Windows Vista/7!).
- Threads & TLS: `TlsAlloc`, `TlsGetValue`, `TlsSetValue`, `TlsFree`, `CreateThread`, `WaitForSingleObject`, `CloseHandle`, `ExitProcess`.
- File/Console I/O: `GetStdHandle`, `CreateFileA`, `ReadFile`, `WriteFile`, `CloseHandle`, `DeleteFileA`, `MoveFileExA`, `CreateDirectoryA`, `GetFileAttributesExA`.
- Clocks/Random/Errors: `QueryPerformanceCounter`, `QueryPerformanceFrequency`, `GetSystemTimePreciseAsFileTime`, `BCryptGenRandom`, `GetLastError` (captured immediately after failing Win32 call before any TLS/helper call!) normalized into `PAL_E*`.

---

## 6. Track E: FFI v2 Ergonomics

### 6.1 Unified Stack-Passed C Arguments (Up to 16 Parameters on All Native Targets)
Both `(extern-c ...)` and `(export-c ...)` support **0..16 parameters** via an exact per-ABI argument classifier (`xa-ffi-classify-args`):

1. **Combined Single 16-Byte-Aligned `call.ext` Frame (Eliminating FP-Segment Collision!)**:
   - Compute `spill_bytes` (16B-aligned), `shadow_bytes` (`32` on Win64, `0` on SysV/AArch64), and `fp_seg_bytes` (`32` on x64, `16` on AArch64).
   - Allocate ONE combined frame `total = align16(shadow_bytes + spill_bytes + fp_seg_bytes)`.
   - Layout from lowest address (`sp`):
     - `[sp + 0 .. sp + shadow_bytes)`: Win64 shadow space (`0` bytes on SysV/AArch64).
     - `[sp + shadow_bytes .. sp + shadow_bytes + spill_bytes)`: stack-spilled C arguments at exact ABI byte offsets!
     - `[sp + shadow_bytes + spill_bytes .. sp + total)`: FP-segment node linked into `TC[70056]` (`ffi-saved-fp`).
   - Reclaim `add sp, total` right after `call`/`bl`.
2. **Exact Per-Target Classifier**:
   - **SysV x86-64**: independent counters `gpr (0..5 -> rdi,rsi,rdx,rcx,r8,r9)` and `fpr (0..7 -> xmm0..xmm7)`; overflow args pushed in order at `[rsp + spill_idx*8]`; inbound `export-c` reads from `[saved_rbp + 16 + spill_idx*8]` and spills Alien args `>= 6` into `TC[512 + (idx-6)*8]` + `TC[200] = n - 6`!
   - **Win64 x86-64**: single positional slot `slot = 0..15`; `0..3` in `rcx/rdx/r8/r9` or `xmm0..xmm3`; `4..15` at `[rsp + 32 + (slot - 4)*8]`; inbound reads from `[saved_rbp + 48 + (slot - 4)*8]`.
   - **Linux AAPCS64**: independent `gpr (x0..x7)` and `fpr (d0..d7)`; overflow args in **8-byte slots** at `[sp + spill_idx*8]`; inbound reads from `[saved_x29 + 16 + spill_idx*8]`.
   - **Apple arm64 (AAPCS64-Darwin)**: independent `gpr (x0..x7)` and `fpr (d0..d7)`; **fixed** overflow args are naturally aligned and packed (`bool`: size 1 align 1, `strb`/`ldrb`; `i32`/`u32`: size 4 align 4, `str w`/`ldr w`; `i64`/`u64`/`f64`/`c-ptr`/`c-str`: size 8 align 8, `str x`/`ldr x`), whereas **variadic** overflow args (`idx >= nfixed`) always use 8-byte slots (`align 8`, `str x`)!

### 6.2 Recursive `c-fn` Type AST & Static C Callbacks (`ffi-callback`)
- **Recursive FFI Type AST** (`src/xa_ffi_abi.aln` + One-Reader parity across `fmt`, `render`, `eval`, `verify`, `lean`, `analysis`, `lower`):
  - Atomic FFI types: `i64`, `u64`, `i32`, `u32`, `f64`, `bool`, `c-ptr`, `c-str`, `int`, `void`.
  - Structured callback type (valid in `extern-c` parameter position only in v2.0; rejected in `export-c` params and variadic callbacks): `(c-fn ((p1 ty1) ...) -> ret-ty)` where `ty_i` are atomic scalar/pointer FFI types (non-nested in v2.0, validated structurally!).
- **Compile-Time Form `(ffi-callback alien-fn ((p1 ty1) ...) -> ret-ty)`**:
  - Requires `!ffi` capability; `alien-fn` MUST be a top-level `def` function (rejecting closures/lambdas cleanly at compile time, for zero heap-closure dangling lifetime leaks!).
  - Verified at compile time against the `c-fn` parameter signature when passed to an `extern-c` call.
  - Emits a static internal-linkage C-ABI trampoline `__alien_cb_<N>_<alien_fn>` using the exact same C-ABI entry/exit protocol as `export-c` (including full Win64 `xmm6..15` + `LastError` preservation, Darwin/Linux/Win64 stack-arg unmarshaling, reentrant `TC[70056]` FP-segment chaining, exception containment, and `--lib` automatic foreign-thread attach/TLS registration/shutdown exclusion!). In non-`--lib` standalone executables, callbacks are supported on the main/Alien-attached thread (cross-thread foreign callbacks require `--lib`, documented clearly).
  - Returns the static symbol address (`lea reg, [rip + sym]` / `adrp+add`) as a `c-ptr`.
- **Declarator-Safe C99 Header Generation (`--emit-header`)**:
  - Emits structurally deduplicated C99 `typedef`s before declarations, using `(void)` for 0-arg signatures (`-Wstrict-prototypes -Werror` clean!):
    ```c
    typedef int64_t (*exact_cb_0_t)(int64_t a, int64_t b);
    typedef void (*exact_cb_1_t)(void);
    ```
  - Never interpolates raw function-pointer declarators inside nested parameter lists!

### 6.3 Apple Modulemap & Alien-Native XCFramework Packager
- `--emit-modulemap <path>` (used with `--emit-header <hdr>`): writes a valid Clang/Swift `module.modulemap`.
- `tools/scripts/build-xcframework.aln` (executable Alien script, NOT `.sh`!): invokes `alien-cli` for `aarch64-apple-darwin`, `aarch64-apple-ios`, and `aarch64-apple-ios-sim`, emits `.a` + `.h` + `module.modulemap`, and either runs `xcodebuild -create-xcframework` (on macOS) or writes a verified reproducible build manifest/plan on Linux.

---

## 7. Track F: Live `expo/exact` Embedding PoC (`exact-markdown`)

- **Pinned Read-Only Semantic Oracle (Optional-Tool Compliant)**:
  - Parameterized via env var `EXACT_DIR` (defaulting to `../exact` relative to `alien/`, i.e., workspace `exact/` pinned at commit **`3efd4d8345a4047724372575238f54b4a1822c86`**, Apache-2.0 / MIT workspace leaf `exact/markdown`, zero external crates).
  - If `EXACT_DIR` is not present (e.g., on standalone CI clones without an `exact` checkout), the harness follows Optional-Tool Policy and prints `[SKIP] exact-markdown oracle: EXACT_DIR not found` instead of hard-failing (still running self-contained Alien corpus tests!).
  - When `EXACT_DIR` is present, the harness asserts `git -C "$EXACT_DIR" rev-parse HEAD == 3efd4d8345a4047724372575238f54b4a1822c86` and `git -C "$EXACT_DIR" status --porcelain == ""` BEFORE and AFTER every run (never mutating `EXACT_DIR`!).
- **Alien Implementation (`tests/multi_target/exact_markdown_poc/exact_md.aln`)**:
  - Mirrors `exact/markdown/src/{offsets,block,inline,style,wire}.rs` verbatim for the LLP 1045 D2 dialect: UTF-16 code-unit offsets (including surrogate pairs for astral emoji), ATX headings, fenced code, blockquotes by depth, rules, unordered/ordered/task lists, GFM pipe tables, footnotes, code spans, `*`/`_` emphasis flanking rules, `~~` strikethrough, inline links, images, autolinks, bare `http(s)` URLs, backslash escapes, selection reveal (`MARKER`), hidden ranges, replacements, and canonical `wire::style` JSON (`{"p":[...],"s":[...],"h":[...],"r":[...]}`).
  - Exported C-ABI signature: `exact_md_style_wire(src_ptr: c-ptr, src_len: i64, has_reveal: bool, rev_start: i64, rev_end: i64, out_buf: c-ptr, out_cap: i64) -> i64` (returns written bytes, or `-needed_bytes` if `out_cap` insufficient, for zero FFI heap ownership leaks!).
  - Compiles cleanly to BOTH `libexact_md_alien.a` + `exact_md_alien.h` (native x86-64 `--out-obj --lib -O2`) AND `exact_md_alien.wasm` (`--target wasm32-unknown-unknown --lib -O2`).
- **Target-Conditioned Rust FFI Bridge & Benchmark Harness** (built in session-unique `/tmp/alien-mt2-<session>/exact-poc-bridge/`):
  - `build.rs` emits target-conditioned link directives (`#[cfg(target_os = "linux")]` → `pthread`; `#[cfg(target_os = "macos")]` → none needed beyond `libSystem`; `#[cfg(target_os = "windows")]` → `kernel32`/`ws2_32`/`bcrypt`).
  - Differential test matrix: 100% byte-for-byte JSON equality between Rust `exact_markdown::wire::style`, Alien native `libexact_md_alien.a` via Rust `extern "C"`, and Alien `exact_md_alien.wasm` via Node V8 + Bun JSC across dialect edge cases, malformed markdown, astral UTF-16 surrogates, selection reveals, AND real benchmark documents extracted from `exact/bench/markdown/docs.mjs`.
  - Emits full comparison table: cold/warm compile time, artifact size (`.a` & `.wasm`), and runtime µs/doc.

---

## 8. Track G: Dedicated Persistent Perf & Debugging Swarm (`tools/scripts/mt-swarm.aln`)

Implemented as an **Alien script** (`tools/scripts/mt-swarm.aln`, run via `alien-run`). Commands: `start [--interval <sec>] [--analyst]`, `status`, `report`, `stop`, `run-once [--analyst]`, and `selftest` (regression checks for the lock, root, cap, race and alert logic; it runs in a private temp dir and leaves nothing running).

- **State root and lock**:
  - Root: `$MT_SWARM_STATE` if set, else `$XDG_RUNTIME_DIR/alien-mt-swarm`, else `${TMPDIR:-/tmp}/alien-mt-swarm-<uid>`. Every command first checks the root with `lstat` (`stat` without `-L`): it must be a real directory, not a symlink, owned by the caller, with mode `0700`, or the command aborts. An own directory with a looser mode is tightened to `0700`. Note that `$XDG_RUNTIME_DIR` is a tmpfs cleared at reboot or logout, so perf history and repros there do not survive; set `MT_SWARM_STATE` for a persistent root.
  - The daemon takes the lock itself: it writes `swarm.lock` with `(pid, pgid, start_ticks, boot_id)` for its own session leader through `ln` of a private temp file, which fails if a lock exists. A stale lock (one that does not name a live daemon) is replaced once. A daemon whose lock entry disappears or changes exits at the next cycle boundary, so concurrent `start`s leave exactly one daemon. `start` waits for the lock and reports its owner.
  - A lock counts as live only if all of these hold: `boot_id` equals `/proc/sys/kernel/random/boot_id`, `pid == pgid == /proc/<pid>/stat` pgrp, the start ticks match, and `/proc/<pid>/cmdline` is `... mt-swarm.aln _daemon ...`. `stop` signals nothing otherwise and only discards the stale lock. For a live daemon it sends `kill -TERM -<pgid>`, then `-KILL` after 5 s, and removes the lock only when the group is gone. If the group survives, `stop` exits 1 and keeps the lock.
- **Resource caps**:
  - Two core lanes (`perf`, `debug`) run sequentially in one daemon, plus at most one analyst per lane when the analyst is enabled.
  - Each child job runs in a transient `systemd-run --user --scope -p MemoryMax=16G -p MemorySwapMax=0 -p RuntimeMaxSec=300` when that works on the host. At the deadline, systemd kills the whole cgroup, grandchildren included. Otherwise the job runs under `timeout -k 10 300` (no `--foreground`, so the job gets its own process group and the whole group is signalled) plus `prlimit --as=16 GiB`, and `stop` also kills that group (recorded in `job.pid` and re-verified before signalling).
  - Disk: each oracle/bench run uses a private `mktemp -d` scratch dir under the swarm root (`scratch/{fuzz,perf}`), deleted on success and kept only on failure. The swarm keeps at most 5 failed-run scratch dirs per lane, 50 repro bundles in `repros/` (the oracle prunes its own repro dir to 50 as well), the last 2000 lines of `perf_history.jsonl`, and a `daemon.log` of at most 8 MiB (truncated beyond that). The analyst clone is deleted after each analyst run.
- **Alerting and dedup**:
  - Every perf record holds per-metric medians of 3 runs. A metric alerts when the median of the last 3 good records exceeds the median of up to 10 earlier records (at least 5) by more than 10% **and** by more than a per-metric absolute noise floor (20 to 30 ns for FFI metrics, 5 us for exact-markdown). A failing bench is its own alert (`perf:bench_fail`).
  - Signatures are stable: `perf:<metric>` and `fuzz:<failure tag>`, with no measured numbers or seeds. A signature triggers at most one analyst per 24 h, a lane at most one per 10 minutes, and `cooldown.json` drops entries older than 24 h and is capped at 200 entries.
- **Optional LLM analyst (off by default; enabled only by `--analyst`)**:
  - It runs `pi --tools read,grep,find` (no `bash`, `write` or `edit` tool) in a fresh remote-less clone (`git clone --local --no-hardlinks`, `git remote remove origin`), under the same job cap, started from `env -i` with only `PATH`, `HOME=<root>/empty-home`, `LANG`, `TERM`, `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, `GIT_TERMINAL_PROMPT=0` and any already-set `HTTPS_PROXY`/`HTTP_PROXY`/`NO_PROXY`. The prompt includes the failure signature and the tail of the oracle output. The coordinator writes the analyst's stdout to `{perf_findings,debug_reports}/<id>.md`.
  - **Isolation limits:** reads are not sandboxed. pi's `read`/`grep`/`find` accept absolute paths, so the analyst can read any file the user can read (for example `~/.ssh`, tokens under `~/.config`, other checkouts), and whatever it reads is sent to the model provider. The analyst has no tool that writes files or runs commands, and its environment holds no GitHub or SSH-agent credentials. pi still authenticates to its provider. `bwrap` and unprivileged user namespaces exist on the development host, but a sandboxed pi run has not been validated, so none is claimed. Enable `--analyst` only on hosts where that read exposure is acceptable.
- **Lane 1: Perf watcher (`tests/multi_target/mt_perf_bench.aln`)**:
  - Measures compile latency and object size for all 10 targets. Also measures FFI ns/call: 0-arg, 6-GPR, 8-FPR, `c-str` 64 B / 4 KiB, reentrant `C -> Alien -> C -> Alien`, and 8-thread `--lib`; plus 12-arg stack spill and 1-, 2- and 16-arg `ffi-callback` once FFI v2 is detected. Also measures exact-markdown PoC us/doc. Each value is the median of `--reps` runs (default 3).
  - Exits 1 (after appending the record with `"status":"fail"`) when a required FFI benchmark fails to compile, link, run, or match its checksum. The core set is always required, and the spill and callback sets are required once FFI v2 is detected. Wasm32 runtime timing under Node/Bun is not measured yet.
- **Lane 2: Debug and differential fuzz watcher (`tests/multi_target/mt_fuzz_oracle.aln`)**:
  1. Seeded FFI signatures: 0..16 args of `i64`/`i32`/`u32`/`bool`/`f64`, with every third case FP-heavy (more than 8 `f64`, which exercises the FP stack spill). Each case is exported with `export-c` and also called back through `ffi-callback` from C, at `-O1` and `-O2` (there is no `-O0`), linked by `gcc -O2 -fomit-frame-pointer` (plus `-fsanitize=undefined` when libubsan exists).
  2. The same generated function as a standalone program: `-O1 == -O2 == GC64K` (`--gc-size 65536`) against the expected checksum, `alien-ir-verify`, and `--emit-air` + `alien-air-eval`.
  3. Cross-target structural validation of all 10 targets (`llvm-readobj` for ELF/Mach-O/COFF, `WebAssembly.validate` for wasm32). Every target must compile. A target outside the required list may SKIP only on the CLI's exact `invalid --target value: <triple>` diagnostic. Outputs are deleted before each compile.
  4. Native x86-64 vs wasm32 differential under Node V8, run only on a wasm32 object built and validated in this run. If no such object exists, the check fails.
  - On failure it freezes a fresh bundle in `<repro-dir>/seed_<N>_<tag>/` (input, driver, quoted command line, stdout, stderr) and prints the stable `FAILURE_SIG=<tag>` and `REPRO_DIR=`. The default repro dir is `${TMPDIR:-/tmp}/alien-mt-<uid>/fuzz-repros` (a `0700` directory owned by the user).

---

## 9. Strictly Disjoint Wave & File Ownership Matrix (Zero Concurrent Collisions)

### Wave 0: Coordinator Interface Freeze (Sequential, Verified Stage-2 == Stage-3 + Phase 0)
- `src/xa_air.aln` (10 targets, named capability constants, `xa-tgt-linux-kernel-p`, `xa-tgt-tc-r15-p`, `xa-tgt-win64-abi-p`, `xa-tgt-wasm-p`, `xa-tgt-coff-p`, `xa-tgt-elf-p`).
- `src/xa_air_ra.aln` (`xa-air-ra-target-win64` / `xa-air-ra-target-x64-r15` removing `r15` from roots/allocatable, Win64 XMM policy).
- `src/xa_air_rt.aln` (wire `xa-air-rt-pal-win-routines` hook, updated Apple syscall dispatch table hooks).
- `src/xa_comp_mod.aln` (**Wave 0 trampoline freeze**: `tc-r15` 2-root `rt_gc_entry` at line 10486 & `rt_sb_longjmp` at line 11006, and gating Linux x64 `rt_clone_thread` at line 10951 out of Win64 / `x86-64-linux-android`, keeping W4 & W5 100% disjoint!).
- 4 Stage-0 skeleton modules: `src/xa_obj_coff.aln`, `src/xa_obj_wasm.aln`, `src/xa_air_rt_pal_win.aln`, `src/xa_be_wasm.aln`.
- `Makefile` (exact 44 `COMPILER_MODULES`), `tools/xa_self_test.aln`, `tools/xa_run_tests.aln`.

### Wave 1: 6 Strictly Disjoint Parallel Neon Workers (ZERO Overlapping Files!)
- **W1: Apple 2B + Android PAL + CI:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w1-apple-android`
  - **Exclusive Owned Files (100% Disjoint):** `src/xa_air_rt_pal.aln`, `src/xa_air_rt_w1_sys.aln`, `src/xa_air_rt_w2_par.aln`, `src/xa_acr_reactor.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_compile_a64.aln`, `.github/workflows/multi-target.yml`, `tests/multi_target/phase2b_apple_test.aln`, `tests/multi_target/android_ndk_test.aln`
- **W2: FFI v2 Frontend, Lowering & 5 Tools:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w2-ffiv2-front`
  - **Exclusive Owned Files (100% Disjoint):** `src/xa_ffi_abi.aln`, `src/xa_comp_mac.aln`, `src/xa_air_lower.aln`, `tools/xa_fmt.aln`, `tools/xa_render.aln`, `tools/xa_eval_ext.aln`, `tools/xa_verify.aln`, `tools/xa_lean.aln`, `tests/multi_target/ffi_v2_test.aln`
- **W3: Wasm32 Encoder & AIR-L Backend:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w3-wasm32`
  - **Exclusive Owned Files (100% Disjoint):** `src/xa_obj_wasm.aln`, `src/xa_be_wasm.aln`, `tests/multi_target/wasm32_e2e_test.aln`
- **W4: Win64 COFF, Win32 PAL, `tc-r15` & x64 FFI v2:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w4-win64-x64`
  - **Exclusive Owned Files (100% Disjoint):** `src/xa_obj_coff.aln`, `src/xa_air_rt_pal_win.aln`, `src/xa_ir_asm.aln`, `src/xa_be_x64.aln`, `tests/multi_target/win64_coff_test.aln`
- **W5: AArch64 FFI v2, Driver, CLI & XCFramework:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w5-a64-cli`
  - **Exclusive Owned Files (100% Disjoint):** `src/xa_be_a64.aln`, `src/xa_comp_mod.aln`, `tools/xa_cli.aln`, `tools/scripts/build-xcframework.aln`, `tests/multi_target/a64_ffi2_cli_test.aln`
- **W6: `exact-markdown` PoC & Persistent Alien Swarm:**
  - **Branch (`refs/heads/...`):** `feat/mt2-w6-exact-swarm`
  - **Exclusive Owned Files (100% Disjoint):** `tests/multi_target/exact_markdown_poc/*`, `tests/multi_target/mt_perf_bench.aln`, `tests/multi_target/mt_fuzz_oracle.aln`, `tools/scripts/mt-swarm.aln`

### Wave 2: Coordinator Integration, Derived Regeneration & Adversarial Reviews
- Single coordinator owns merging W1..W6, regenerating `src/xa_compiler_all.aln`, the `src/xa_air_rt_x64_tmpl_*.aln` template shards, `docs/rendered/`, and docs (`docs/MULTI-TARGET.md`, `sync-doc-links --check`), running ALL 8 verification gates, running independent read-only Red-Team reviews (Neon + Opus) + final post-rebase Merge Adversarial Review, fast-forward pushing to `origin/main`, deleting merged remote topic branches, and verifying the persistent swarm is live and healthy!
