# AlienOS x86-64 Bare-Metal KVM Boot Guide

This guide documents the freestanding x86-64 AlienOS kernel image (`alienos-x64.elf`), its standalone Linux `/dev/kvm` launcher (`kvm_boot`), its end-to-end verification script ([`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln)), and its cold (`--bench-boot`), warm-VM (`--bench-warm`), and Ring-3 workload (`--bench-user`) benchmarks.

For the overarching three-layer architecture see [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md). For the Typed Alien-S systems subset used by the kernel leaves see [`docs/ALIEN-S.md`](ALIEN-S.md). For the Ring-3 to Ring-0 syscall microbenchmark see [`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md).

---

## 1. Architecture and Component Split

The bootable x86-64 image separates verified Typed Alien-S Layer-0 leaves from minimal freestanding assembly and C platform glue, and runs inside a single-compilation-unit Linux `/dev/kvm` VMM.

| Path | Role |
|---|---|
| `examples/alien_os/boot_x64/kernel_emit.aln` | Expands and verifies the combined S1 Layer-0 and S2 VirtIO-MMIO Typed Alien-S module via the privileged AIR-L verifier and x86-64 backend, emitting `.alien.leaves` at the compiler's checked text VMA (`0x4000c0`, or `0x4000b0` before 32-byte alignment). |
| `examples/alien_os/boot_x64/boot_entry.S` | Multiboot2 header, Xen PVH `PT_NOTE` (`XEN_ELFNOTE_PHYS32_ENTRY`), boot-protocol check (Multiboot2 `EAX` magic or a PVH `hvm_start_info` in `EBX`), 32-bit to 64-bit long-mode transition, explicit page-table initialization (without touching idle domain frames or unused stack pages on boot), 4-level page tables, GDT/TSS descriptor slot, dedicated IST stacks for `#PF`, `#DF`, `#DB`, NMI, and `#MC` (IST1 through IST5), Ring-3 probe trampoline (`enter_probe`), hardware exception handlers, and position-independent Ring-3 fault probes. |
| `examples/alien_os/boot_x64/guest.c` | Freestanding C11 (`-ffreestanding -fno-stack-protector -mno-red-zone -mgeneral-regs-only`) platform glue: 16550A COM1 UART (`0x3f8`), PVH `start_info` validation, 64-bit TSS/IDT setup, fault handler (`kernel_fault`), 8-slot domain table, 8-frame pool, VirtIO-MMIO discovery, ACPI/ISA shutdown (`0x604` / `0xf4`), and the serial shell. |
| `examples/alien_os/boot_x64/user_domain.c`, `user_entry.S`, `user_abi.h` | Bounded ELF64 loader, per-process address spaces and kernel stacks, `SYSCALL`/`SYSRETQ` entry, capability tables and cooperative dispatch. |
| `examples/alien_os/boot_x64/user_program.c`, `user_start.S`, `user.ld` | Freestanding wrappers for three user ELFs. Each links a separate verified Typed Alien-S leaf module with key validation, word access, and whole-page payload generation/checking. |
| `examples/alien_os/boot_x64/alienfs.c` | Bounded CRC32-checked persistent key-value log, backed by the S2 block leaf. |
| `examples/alien_os/boot_x64/kernel.ld` | Identity-linked ELF64 linker script keeping `.multiboot2` and `.note.Xen` in the first 32 KiB, bootstrap sections below `0x400000`, and `.alien.leaves` at the address exported by the emitter within 8 MiB RAM. |
| `examples/alien_os/boot_x64/kvm_boot.c` | Standalone Linux `/dev/kvm` launcher (includes private headers `kvm_boot_virtio.h` and `kvm_boot_bench.h`): 8 MiB guest RAM, ELF64 `PT_LOAD` loader, Xen PVH boot ABI (entry from the ELF note, `hvm_start_info` in `EBX`), polled COM1 UART, ACPI PM1a poweroff (`0x604`), interactive/scripted execution, test-only device quirks, and cold and warm-VM boot benchmarking. |
| `examples/alien_os/boot_x64/boot_probe.S` | Static, libc-free x86-64 Linux binary that emits `"ready\n"` via raw `write`/`exit` syscalls, used as the readiness baseline for `--bench-boot`. |
| `examples/alien_os/boot_x64/build_boot.aln` | Pure-Alien build driver. Emits `kv-svc.elf`, `mover-worker.elf`, and `rogue-fault.elf`, embeds them verbatim in `alienos-x64.elf`, and builds `kvm_boot` and `boot_probe`. |
| [`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln) | Pure-Alien E2E harness validating the build, ELF64/PVH/Multiboot2 headers, `readelf`, golden VM transcripts, the exact backing-disk bytes, disk persistence across cold reboot, kernel-panic and device-quirk regression VMs, and cold and warm-VM benchmark JSON. |

### Verified Typed Alien-S Leaves

The original probe shell's capabilities, object epochs, frame bitmap, IPC ring, and PTE codec, as well as the shared VirtIO-MMIO transport, execute machine code emitted by `kernel_emit.aln` from the shared S1 primitives in [`tests/alien_s_os_selftest.aln`](../tests/alien_s_os_selftest.aln) and checked S2 MMIO primitives ([`tests/run_alien_s_s2_mmio_test.aln`](../tests/run_alien_s_s2_mmio_test.aln)):

- **Physical frame allocator**: `phys_alloc_frame`, `phys_free_frame` over an 8-frame bitmap pool.
- **Object table and capability slots**: `boot_mint`, `boot_revoke`, `cap_check` enforcing 64-bit monotonic object epochs across slot reuse and atomic invalidation of root and derived child capabilities on revocation.
- **Bounded IPC ring**: `boot_ipc` pushing and popping descriptors through `IpcRingHdr`.
- **Page-table entry codec**: `boot_pte_map` mapping or clearing the single Ring-3 read/execute probe alias.
- **Modern VirtIO-MMIO v2 block driver**: `boot_blk_init`, `boot_blk_request` using checked `mmio-load-u32`/`mmio-put-u32!` and `fence-acq`/`fence-rel`/`fence-seq`. `boot_blk_init` reads `MagicValue`, `Version` and `DeviceID == 2` before it writes any register of a probed window, and rejects a DMA buffer smaller than the 257-byte ring area plus the 4 KiB payload at offset 512 (`guest.c` also checks this layout with `_Static_assert`). The driver negotiates `VIRTIO_F_VERSION_1` only, verifies `QueueReady` and `DRIVER_OK`, submits 3-descriptor split-queue chains for 512-byte and 4096-byte transfers, and checks the completed descriptor head, the status byte (preset to `255`, so `0` proves the device wrote it), and the used byte length. It accepts `used.len` with or without the status byte, because legacy transports omit it. A timeout or malformed completion resets the device (`Status = 0`) before the shell abandons the queue, so a late DMA cannot reach a later request.

---

## 2. Boot Headers and Guest Memory Map

`alienos-x64.elf` is an identity-linked little-endian ELF64 `ET_EXEC` (`EM_X86_64`) image with two standard 32-bit flat protected-mode entry discovery headers inside the first 32 KiB:

- **Xen PVH ELF Note (`PT_NOTE` / `.note.Xen`)**: Owner `"Xen"`, type `18` (`XEN_ELFNOTE_PHYS32_ENTRY`), 4-byte little-endian descriptor equal to the ELF entry address (`boot32`).
- **Multiboot2 Header (`.multiboot2`)**: 8-byte aligned within the first 32 KiB, magic `0xE85250D6`, architecture `0` (i386 protected mode), 32-bit zero-sum checksum, entry address tag (`type = 3`, `size = 12`) equal to `boot32`, and 8-byte aligned terminating end tag (`type = 0`, `flags = 0`, `size = 8`).

The headers conform to the Xen PVH and Multiboot2 binary layouts and are validated directly by [`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln). External hypervisors or bootloaders (such as QEMU or Firecracker) are not invoked or tested by this suite; live boot verification runs on `kvm_boot`.

`kvm_boot` follows the PVH boot ABI: it takes the entry point from the `XEN_ELFNOTE_PHYS32_ENTRY` note (not `e_entry`), enters it in flat 32-bit protected mode (`CR0 = PE`, `CR4 = 0`, 32-bit TSS with limit `0x67`), and passes `EBX = 0x6000`, the physical address of an `hvm_start_info` version 1 structure (`magic = 0x336ec578`). Its memory map at `0x6040` has an 8 MiB RAM entry and a reserved entry for the VirtIO-MMIO aperture. Both tables share one page, so the boot takes one extra first-touch guest page fault. On entry the kernel accepts either the Multiboot2 `EAX` magic `0x36d76289` or a start_info pointer inside the 8 MiB identity map with the PVH magic. For any other state, it prints `AlienOS: bad boot info` on COM1 and halts. Under PVH, `kernel_main` also requires `version >= 1`, a bounded memory map inside RAM, and a RAM entry that covers the image from `0x100000` to the linker symbol `__image_end`. The `bootinfo` shell command reports the parsed values.

| Guest Address Range | Mapping / Use |
|---|---|
| `0x00000000 .. 0x007fffff` | 8 MiB identity-mapped supervisor RAM. The four bootstrap 2 MiB pages become 4 KiB mappings before userspace starts: RX kernel text and leaves, RO/NX constants and embedded images, RW/NX data, and RO/NX aliases for live user text. |
| `0x00006000 .. 0x00006fff` | PVH `hvm_start_info` (`0x6000`) and its two-entry memory map (`0x6040`), written by `kvm_boot`; no `PT_LOAD` segment may overlap this page. |
| `0x00100000 .. < 0x00400000` | `.multiboot2`, `.note.Xen`, `.text`, `.rodata`, `.data`, `.bss` (shell stack, TSS `rsp0`, exception IST stacks, page tables, IDT, TSS, 8-frame pool, DMA buffer). |
| Emitted text VMA (`0x004000c0` or `0x004000b0`) to `0x00800000` | Region for the `.alien.leaves` verified Typed Alien-S machine code blob (supervisor-only). |
| `0x40000000 .. 0x4000ffff` | Process-local static ELF `PT_LOAD` window. Under the shell's CR3 instead, the first page is the legacy temporary RX probe alias. |
| `0x40010000` | Process-local 4 KiB moved-page slot, either empty, RW/NX, or a non-present `MOVED` tombstone. |
| `0x4001f000 .. 0x4001ffff` | Process-local RW/NX user stack with unmapped space below it. |
| `0xc0000000 .. 0xffffffff` | 1 GiB uncached supervisor MMIO aperture; `kvm_boot` exposes the VirtIO-MMIO v2 block device in 512-byte slot 0 of `0xfeb00000` (the guest scans up to eight 512-byte slots from `0xfeb00000` and eight 4 KiB slots from `0xd0000000`). The other slots of the `0xfeb00000` page read as empty windows (even slots) or a virtio-net decoy (odd slots). |

---

## 3. Prerequisites and Build

Build prerequisites:

- Built Alien toolchain (`build/alien-compiler`, `build/alien-run`)
- Host C11 compiler (`cc`), GNU assembler (`as`), and GNU linker (`ld`)

Optional runtime and verification prerequisites:

- Linux `/dev/kvm` read/write access (required for live KVM execution and the benchmark modes). `kvm_boot` exits `77` when opening `/dev/kvm` fails with `ENOENT`, `ENODEV`, `EACCES` or `EPERM`, or when a benchmark cannot pin two CPUs. An unexpected KVM API version or a failed KVM ioctl exits `1`.
- GNU `readelf` (optional cross-check in the E2E script; pure-Alien ELF/PVH/Multiboot2 binary validation runs with zero external tools)

Build the kernel, the three user ELFs, `kvm_boot`, and `boot_probe` into a working directory:

```bash
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  examples/alien_os/boot_x64/build_boot.aln /tmp/alienos-boot
```

If `build/alien-compiler`, `cc`, `as`, or `ld` is missing, `build_boot.aln` prints `[SKIP] boot build: <tool> not found` and exits `77`.

---

## 4. Running `kvm_boot`

`kvm_boot` supports interactive, scripted, cold-boot, warm-VM, and user-ELF benchmark modes:

```bash
# Interactive serial shell (Ctrl-C or `halt` exits)
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/disk.img

# Scripted non-interactive execution
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/disk.img \
  --script commands.txt

# Cold-boot benchmark against the static Linux readiness probe
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --bench-boot \
  --baseline /tmp/alienos-boot/boot_probe \
  --json /tmp/alienos-boot/boot_bench.json

# Warm-VM reset only, with an existing sector-aligned disk image.
# Add --bench-boot and --baseline to collect all arms.
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --bench-warm \
  --json /tmp/alienos-boot/warm_bench.json

# User workload benchmark on an existing sector-aligned image
# Requires all four CPUs; it never silently falls back to a different set.
taskset -c 12-15 /tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --bench-user --json /tmp/alienos-boot/user_bench.json
```

Test-only quirks (interactive and `--script` modes only; benchmark modes reject them) let the E2E suite exercise driver paths that the default device never takes:

| Flag | Effect |
|---|---|
| `--blk-slot N` | Places the block device in 512-byte slot `N` (`0..7`) of `0xfeb00000`, behind empty and decoy windows that reject every write. |
| `--blk-legacy-used` | Reports `used.len` without the status byte, like legacy transports. |
| `--blk-stall` | Never completes a request. At shutdown, `kvm_boot` fails unless the guest reset the device after the stall, and otherwise prints how many stalled requests were reset. |
| `--no-start-info` | Enters the PVH entry point with `EBX = 0` to test the kernel's boot-protocol rejection. |

Backing disk behavior (`kvm_boot_virtio.h`):

- Interactive, scripted and cold-boot modes create or extend a missing or empty `--disk FILE` to 1 MiB (2048 512-byte sectors). Warm-only and user-workload modes require an existing, nonempty image and open it read-only. The combined benchmark can create the disk in the cold warmup before opening it read-only for the warm VM.
- Existing non-empty disk files must have a size that is a non-zero multiple of 512 bytes.
- Every VirtIO block write calls `fdatasync()` so committed sectors survive VM shutdown and subsequent boots.
- Ordinary out-of-range LBAs return VirtIO I/O error status (`error: block I/O failed` in the guest shell) while keeping the virtqueue operational for subsequent requests.
- Malformed DMA descriptors or out-of-bounds guest-RAM buffer ranges fail closed and stop the virtqueue rather than continuing.
- Any register write to the device before the driver has read `MagicValue`, `Version` and `DeviceID`, and any write to an empty or decoy slot, stops the VM with an error. Every boot therefore checks that the guest identifies a transport before it writes to it.

---

## 5. Serial Console Protocol and Shell Commands

On boot, the guest initializes COM1, installs the 64-bit TSS and IDT, verifies the boot IPC ring, probes VirtIO-MMIO, and emits:

- Banner: `AlienOS x86-64 blk=ok\n` (or `AlienOS x86-64 blk=none\n` when no VirtIO-MMIO block device is attached)
- Prompt: `os> ` before each command line
- Input handling: raw UART bytes are **not echoed** back to the host; lines terminate on `\n` or `\r` (255-byte cap; overlong lines print `error: line too long`)

| Command | Output / Behavior |
|---|---|
| `help` | Prints the supported command list. |
| `uname` | Prints `AlienOS x86-64`. |
| `bootinfo` | Prints `bootinfo proto=pvh memmap=<N> ram=<bytes>` from the validated PVH start_info (`bootinfo proto=multiboot2` under a Multiboot2 loader). |
| `spawn <name>` | Allocates the lowest free domain slot and physical frame, mints root + attenuated child capabilities preserving object epoch, prints `spawn slot=<S> frame=<F> name=<name>`. |
| `ps` | Prints `ps active=<N>` followed by `slot=<S> frame=<F> cap=1 name=<name>` for each active slot. |
| `send <src> <dst> <message>` | Checks capabilities on active slots `<src>` and `<dst>`, routes the frame through the Layer-0 IPC ring, prints `ipc <src> -> <dst>: <message>`. Inactive slots return `error: usage: send <active-src> <active-dst> <message>`. |
| `blk-write <sector> <text>` | Writes a 512-byte block via VirtIO-MMIO, prints `blk-write ok` (or `error: block I/O failed`). After a device timeout or malformed completion, the driver resets the device, and every later block command prints `error: virtio queue stopped` once, then `error: no virtio-mmio block device`. |
| `blk-read <sector>` | Reads a 512-byte block via VirtIO-MMIO, prints `blk-read: <text>` (or `error: block I/O failed`). |
| `blk-write4k <sector> <text>` | Writes a 4096-byte (8-sector) block starting at `<sector>`, prints `blk-write ok`. |
| `blk-read4k <sector>` | Reads a 4096-byte block starting at `<sector>`, prints `blk-read: <text>`. |
| `revoke <slot>` | Increments the object's authoritative epoch (`epoch=2` on first revoke, `epoch=3` on reuse revoke, etc.), frees the frame, then calls `cap_check` on the root slot and the derived child slot and prints the returned values: `revoke slot=<S> epoch=<E> root=<R> child=<C>`. The kernel panics if either value is nonzero, so a passing transcript always shows `root=0 child=0`. |
| `fault <slot> [pf\|gp\|ud]` | Maps a fixed position-independent probe (`pf` default: supervisor-page read at `0x100000`; `gp`: Ring-3 `cli`; `ud`: Ring-3 `ud2`) read/execute at `0x40000000`, enters Ring 3 via `iretq`, catches the real hardware exception (`#PF` on IST1, the others on the TSS `rsp0` stack), unmaps the user PTE with `invlpg`, revokes capabilities and panics unless both read back as `0`, zeroes and frees the frame, resumes the shell, and prints `fault #PF\|#GP\|#UD slot=<S> reclaimed frame=<F>`. |
| `kfault <pf\|df>` | Deliberately breaks the CPL0 stack to test the IST paths. `pf` pushes onto an unmapped kernel stack, so `#PF` must run on IST1, and prints `kernel panic: kernel trap vector=14 error=2 addr=<cr2>`. `df` pushes onto a non-canonical stack, so `#SS` cannot be delivered and escalates to `#DF` on IST2, and prints `kernel panic: double fault`. Both then halt the VM. Without the IST stacks, both cases triple-fault with no message. |
| `mem` | Prints `mem used=<U> free=<F>` for the 8-frame physical pool. |
| `halt` | Prints `halt` and triggers clean VM shutdown via port `0x604`. |

### Ring-3 programs and AlienFS

| Command | Behavior |
|---|---|
| `elf-start`, `elf-ps`, `elf-pcid` | Load `kv-svc` and report its waiting state or whether tagged CR3s are enabled. The service remains resident between requests. |
| `elf-wx`, `elf-invalid`, `elf-arch`, `elf-kv-bounds` | Check malformed ELF rejection, W^X, canonical syscall returns, kernel PTEs, entry state and IST assignments, cross-domain segment state, and bounded service replies and dispatch. |
| `elf-pointer-check` | Run a temporary ELF with console and FS rights that submits invalid buffer ranges and verifies syscall errors without a CPU fault. Requires a live `kv-svc` to supply a sibling-only address. |
| `elf-move`, `elf-move-write` | Run two `mover-worker` processes. The sender fills a 4 KiB page with Alien-S code, transfers it, and waits for the receiver to verify it. A subsequent ordinary sender read or write traps with `ERR_MOVED`; the receiver verifies the page again after sender retirement. |
| `elf-rogue <kernel\|sibling\|wx\|nx\|divide>` | Run `rogue-fault` with no console, FS, or peer capabilities. The selected action causes a hardware `#PF` (supervisor read, sibling read, RX write, RW/NX instruction fetch) or `#DE` (divide by zero). `sibling` requires a live `kv-svc`. |
| `fs-put <key> <text>`, `fs-get <key>`, `fs-ls`, `fs-del <key>` | Operate on the log directly from the kernel shell. `kv-put`, `kv-get`, `kv-ls`, and `kv-del` run the same operations through the live service's Ring-3 syscalls. |
| `fs-status` | Reports volume availability, torn-tail or first-format recovery, or a write failure that requires reboot before writes can resume. |

The loader accepts static little-endian x86-64 `ET_EXEC` images linked within the ELF window, checks all file and virtual ranges, rejects shared or overlapping load pages and W+X segments, and requires the entry point to be inside file-backed executable bytes. BSS and stack frames are zeroed. Each process owns a distinct four-level CR3. User CR3s share supervisor-only kernel and MMIO mappings; this is not KPTI and makes no claim about microarchitectural side channels. Page zero is unmapped, and the kernel maps text RX, read-only data RO/NX, and `.data` and `.bss` RW/NX. The kernel enables SMEP and SMAP when advertised, using only supervisor aliases to access validated user frames. It uses per-slot PCIDs when available, with flushing CR3 entry. The RX user pages have no writable supervisor alias while executable.

`user_abi.h` defines syscall numbers and rights. `RAX` is the syscall number and result, `RDI` is the local capability handle, `RSI`/`RDX`/`R10` carry operation-specific arguments, and `RCX`/`R11` are clobbered. A handle belongs to a single process. Peer handles refer to one target process generation; mint only attenuates, and revocation invalidates descendant handles. `SYS_CAP_SEND` and `SYS_CAP_RECV` use a bounded one-word mailbox. `SYS_MOVE_PAGE` only accepts the designated page slot; it writes a non-present tombstone and invalidates the sender translation before mapping the same physical frame into the peer. `SYS_CONSOLE_WRITE` and `SYS_FS_PUT/GET/LIST/DEL` check permissions and address ranges before touching user buffers; `SYS_YIELD` and `SYS_EXIT` require local run rights.

The guest configures `IA32_STAR`, `IA32_LSTAR`, `IA32_FMASK` and `IA32_EFER.SCE` at boot and disables inherited `SYSENTER` state. `SWAPGS` selects the running process's kernel stack on syscall entry. Dedicated `#DB`, NMI, and `#MC` ISTs protect the entry window before that stack switch. A `#DB` at the exact pre-`SWAPGS` instruction retires the running program; the handler does not access GS. Other CPL0 faults are fatal, as are NMI and `#MC` from either privilege level. Before any `SYSRETQ`, the saved return RIP must be within the mapped lower-half executable range and the saved RSP must be within the process stack; flags are reduced to arithmetic flags. This avoids the noncanonical `SYSRET` return hazard (CVE-2012-0217). Scheduling uses `IRETQ`; a user fault retires that process, not the shell or its peers. The legacy diagnostic shell's slots and frames remain separate from the ELF process pool.

AlienFS uses 512-byte sectors 128 through 255 (inclusive) on disks with at least 256 sectors. The shell rejects raw writes that overlap that range. The superblock at 128 and up to 127 append records each carry a little-endian IEEE CRC32 over the first 508 bytes. A new disk must be zero-filled in the reserved range; boot replay never formats it. The first put writes a versioned superblock, then a record. Keys are 1 to 32 bytes from `[A-Za-z0-9._-]`, and values are at most 256 bytes. Deletes append records rather than rewriting data. On KVM a write acknowledgement follows `fdatasync`; only then does the guest publish the new value. Replay accepts a valid contiguous prefix followed by at most one nonempty slot with an invalid checksum and a zero suffix. A nonzero superblock with a bad checksum is treated as an interrupted first format only if the entire record area is zero. Replay does not alter disk bytes; the next put repairs the incomplete format before appending, and an ordinary append replaces a torn tail. A bad superblock on a used volume, a checksum-valid record with malformed fields, or any nonempty sector beyond a hole fails closed. An uncertain write blocks later mutations until the next boot. Both list commands show all live keys; `SYS_FS_LIST` returns complete key lines in bounded pages, starting at cursor 0 and returning cursor 0 at the end. This cursor indexes the live view, not a snapshot. Callers needing a consistent listing must not interleave mutations. There is no compaction; full logs return an error.

---

## 6. Boot Benchmark Methodology

### Cold boot (`--bench-boot`)

`kvm_boot --bench-boot` measures cold VM startup latency against Linux process and namespace spawn baselines using `CLOCK_MONOTONIC_RAW` and writes a strict RFC 8259 JSON report (`schema: "alien-os-kvm-boot-bench/1"`):

- **Headline metric (`alienos_kvm_ps`)**: Full cold VM creation and boot from before `open("/dev/kvm")` through exact `AlienOS x86-64 blk=ok\nos> ` and the first real `ps\n` command through exact `ps active=0\nos> ` (with `halt\n` and VM teardown outside timing).
- **Companion VM metrics**: `alienos_kvm_banner` (cold boot to prompt) and `alienos_kvm_ps_delta` (`t_ps - t_banner`).
- **Linux baselines**: All Linux arms execute the same static, libc-free `boot_probe` binary and stop the clock once exact `"ready\n"` arrives on the pipe (reaping via `waitpid` stays outside timing):
  - `linux_posix_spawn`: `posix_spawn(boot_probe)`
  - `linux_fork_exec`: `fork()` + `execve(boot_probe)`
  - `linux_unshare_user_mnt_pid`: util-linux `unshare --user --map-root-user --mount --pid --fork boot_probe` (optional; marked `"skipped"` with `skip_reason` if unavailable)
  - `linux_clone_user_mnt_pid`: direct `clone(CLONE_NEWUSER|CLONE_NEWNS|CLONE_NEWPID)` + `execve(boot_probe)` (optional; marked `"skipped"` with `skip_reason` if unprivileged namespaces are unavailable)
- **Sampling and strict CPU pinning**: 1 untimed warmup pass followed by 31 rotated measurement rounds (`runs >= 25`) with nearest-rank `min_ns`, `median_ns`, `p95_ns`, `p99_ns`, `max_ns`, `mean_ns`, and raw `samples_ns`. The process pins itself to CPUs `28` and `29` whenever both are in its allowed affinity mask. Otherwise, it uses the two lowest allowed CPUs. Host metadata records the numeric kernel release (`meta.kernel`, stripped to `major.minor[.patch]`, for example `"Linux 6.16.1"`), CPU model (`meta.cpu_model`), pinned CPU set (`meta.pinned = true`, `meta.cpu_set`, `meta.cpu_set_fallback`, `meta.pin_skip_reason = null`), guest RAM size, and disk size with zero internal host paths. The E2E suite checks `meta.cpu_set` against the inherited `Cpus_allowed_list`: `[28, 29]` is required when both CPUs are allowed.
- **Skip semantics**: If `/dev/kvm` is unavailable (see section 3), or fewer than two CPUs can be pinned, `kvm_boot --bench-boot` prints `[SKIP] ...`, writes no JSON file, and exits `77`. An optional unprivileged namespace arm can be downgraded to `"status": "skipped"` with a `"skip_reason"` only during the untimed warmup. A namespace failure in a measured round is an error (exit `1`), so collected samples are never silently dropped. Latency depends on the host CPU, kernel, and KVM configuration. See the [recorded benchmark results](../examples/alien_os/boot_x64/boot_results.json) for raw samples and summary statistics. Cold means a new VM and vCPU for each sample, not a cold host filesystem cache. The recorded 64 KiB backing file is reused. The benchmark launch modes pass `alienfs.defer` at PVH entry so the measured startup performs no sector I/O even on a larger disk. The pre-W7 baseline also had no filesystem replay, because it had no AlienFS. Historical boot samples predate the new ELF isolation setup and are not measurements of this revision or of normal boot with filesystem replay. Normal boots replay AlienFS before the first prompt. The `--blk-stall` test mode also defers replay, so it exercises the first explicit block request. The Linux comparisons start processes under an already-running kernel, not a Linux VM.

### Warm-VM reset (`--bench-warm`)

This arm reuses a single VM and polling vCPU. Before each boot it completes pending KVM userspace I/O, zeros all 8 MiB of guest RAM, reloads ELF segments from memory, rewrites PVH start information, restores the guest's initial vCPU state, and resets COM1 and VirtIO-MMIO. The VM has no in-kernel IRQ chip, LAPIC or PIT to restore. The reset restores EFER and FS/GS base with the special registers and requires a successful snapshot and restore of STAR, LSTAR, FMASK and KERNEL_GS_BASE. The shipped guest does not use KVM paravirtual MSRs, TSC_AUX, or SPEC_CTRL. This is a reset benchmark for the shipped kernel, not a checkpoint facility for arbitrary guests.

The backing file stays open read-only; requests to write a sector fail and the JSON destination must be a different file. The warm timer includes the reset and ELF copy. It excludes `KVM_CREATE_VM`, `KVM_CREATE_VCPU`, initial memory registration and vCPU setup, opening the disk, and reading and validating the ELF image from the host filesystem. It does not resume a guest already at the prompt.

- `alienos_kvm_warm_banner` ends at the same exact boot banner and prompt as the cold arm.
- `alienos_kvm_warm_ps` ends at the same exact `ps active=0\nos> ` reply to a real `ps` command. `alienos_kvm_warm_ps_delta` measures the gap between those markers. After the timer stops, each warm sample must spawn a domain and complete a rejected disk write before `halt`. This leaves guest RAM and the VirtIO queue dirty for the next reset. The first `ps` of that reset must see an empty domain table. The VMM also dirties a reserved RAM word after halt and verifies its erasure on the next reset, independent of the guest's own initialization.
- Warm sampling uses the same clock, pinning rules, and statistics: one untimed warmup and 31 measured boots. `--bench-boot --bench-warm` rotates the warm reset alongside the cold and Linux arms without changing the cold timing boundaries. Warm guest RAM is excluded from readiness-process forks to avoid writing it through copy-on-write mappings. JSON `timing_scope` labels distinguish reset-to-marker, creation-to-marker and Linux readiness intervals.

On AMD EPYC Genoa with nested KVM, the combined capture on CPUs 28 and 29 measured **865.4 us** to the warm banner and **1,119.6 us** to the first `ps` reply (medians). Cold boot to `ps` took **1,765.7 us** in the same capture. Warm reset was 1.58x faster but did not meet the 600 us target. The cold arm creates a new VM and vCPU on every sample, but the warm VM remains alive elsewhere in the process. A separate cold-only check took 3,309.3 us to `ps`; it is not used for the speedup. The checked-in [raw results](../examples/alien_os/boot_x64/boot_results.json) include the new warm samples and preserve the earlier cold and Linux samples unchanged.

### Ring-3 syscall and moved-page workloads (`--bench-user`)

One already booted, single-vCPU VM runs an untimed warmup pair and 31 measured pairs, reversing arm order every other round. `taskset -c 12-15` restricts the host process to CPUs 12 through 15; `--bench-user` checks the exact inherited mask without repinning. Where those CPUs are unavailable, `--bench-user-fallback` can pin to the lowest four allowed CPUs and reports the actual set and `cpu_set_fallback` in JSON. It still prefers 12 through 15 when all four are available. The disk is opened read-only. `CLOCK_MONOTONIC_RAW` measures from queuing each serial command to receiving its complete, exact reply and next prompt. Both workloads load and retire two ELF processes per command. The syscall arm runs 512 `SYS_YIELD` calls; the move arm transfers one 4 KiB page back and forth 512 times, checks and updates its marker in Ring 3, and yields after every move. Both arms include COM1 and ELF setup/teardown but exclude VM startup and halt. This is a workload comparison, not a measurement of the standalone `SYSCALL` or `SYS_MOVE_PAGE` instruction path.

One pinned run on AMD EPYC Genoa with KVM measured the following whole-command latencies:

| Workload (512 operations) | Median | p95 | p99 |
|---|---:|---:|---:|
| `elf-bench-sys` | 902.9 µs | 937.1 µs | 942.6 µs |
| `elf-bench-move` | 1,028.3 µs | 1,141.1 µs | 1,276.5 µs |

See `user_elf` in the [raw benchmark results](../examples/alien_os/boot_x64/boot_results.json) for all 62 samples. This capture does not replace the historical cold and warm boot samples.

---

## 7. End-to-End Verification

Run the full pure-Alien E2E suite. It validates the ELF64/PVH/Multiboot2 kernel headers, legacy golden transcripts, real Ring-3 ELF execution and hardware fault isolation, exact AlienFS bytes across cold reboots, and the available benchmark reports.

```bash
# Default temporary workdir (full E2E and benchmarks; cleans up on exit)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln

# Explicit workdir and benchmark JSON output path
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln /tmp/alienos-boot /tmp/alienos-boot/boot_results.json

# Functional E2E only (skip benchmarks)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln --no-bench /tmp/alienos-boot
```

The CLI accepts optional positional arguments `WORKDIR` and `RESULTS_JSON` (plus an optional leading `--no-bench` flag):

- When `WORKDIR` is omitted, a temporary working directory is created and removed on exit.
- When `RESULTS_JSON` is omitted, the cold and warm benchmarks share `<WORKDIR>/boot_bench.json`. The suite first deletes any existing boot report, uses a fresh 65,536-byte `bench.img`, and checks the disk is byte-identical afterward. The separate user report is `<WORKDIR>/user-bench.json`; the suite reports a skip if `taskset` or any required CPU is unavailable.
- A KVM exit `77` counts as a skip only when `/dev/kvm` is absent or cannot be opened read-write by the suite itself. Otherwise, exit `77` fails the run.
- To skip only the benchmark stage during fast functional checks, pass `--no-bench` or set `ALIEN_OS_BOOT_NO_BENCH=1` (the suite prints an explicit `[SKIP]` line and reports `[PASS-WITH-SKIPS]`).

The scripted KVM verification covers:

1. **VM #1** (65,536-byte zeroed disk, 128 sectors): `uname`, `bootinfo` (`proto=pvh memmap=2 ram=8388608`), `spawn alpha`, `spawn beta`, `ps`, `send 0 1 ping`, `blk-write 3`, `blk-read 3`, oversized LBA `blk-read 999999` (`error: block I/O failed`) followed by recovery with `blk-write4k 8` and `blk-read4k 8`, capacity boundaries (`blk-read 127` succeeds, `blk-read 128` and `blk-write 128` fail, `blk-read4k 120` succeeds, `blk-read4k 121` and `blk-write4k 121` fail), `revoke 0` (`epoch=2`), inactive `send 0 1 stale` rejection, Ring-3 `#PF` fault isolation (`fault 1`), `mem` (`used=0 free=8`), slot reuse `spawn gamma` + `revoke 0` (`epoch=3`), Ring-3 `#GP` (`fault 0 gp`), Ring-3 `#UD` (`fault 0 ud`), final `mem`/`ps`, and `halt`.
2. **Disk bytes**: the suite then reads `disk.img` on the host and requires exactly 65,536 bytes, `hello-sector-3` at byte 1536, `hello-4k-block` at byte 4096, and zero everywhere else.
3. **VM #2** (cold reboot on the exact same disk file): empty `ps active=0`, clean `mem used=0 free=8`, persisted 512-byte sector 3 (`blk-read 3`), persisted 4096-byte block at sector 8 (`blk-read4k 8`), and `halt`.
4. **Regression VMs**, each with its exact stdout, exit status and `kvm_boot` diagnostic: `kfault pf` and `kfault df` (panic messages from IST1 and IST2, never a triple fault), `--no-start-info` (`AlienOS: bad boot info`), `--blk-slot 3 --blk-legacy-used` (512-byte and 4 KiB I/O behind empty and decoy windows, with legacy `used.len`), and `--blk-stall` (timeout, device reset, dead queue, clean shutdown).

5. **User ELF and AlienFS VMs**: start `kv-svc`, prove it remains responsive across supervisor, sibling, RX, NX and divide faults, check rejected W+X ELF flags, verify the full moved page before and after sender retirement, and distinguish hardware moved-page read and write faults. The test derives exact superblock and record bytes independently in Alien, then compares the entire disk after a clean cold reboot, a CRC-invalid tail, its replacement, and another cold reboot.

---

## 8. Scope and Non-Goals

This is a single-vCPU cooperative demonstration with four process slots and synchronous polled I/O. Only the three embedded programs may run; there is no API to install arbitrary ELFs. A process that never returns to the kernel can starve its peers. The scheduler is not a preemptive resource-isolation boundary. The integer-only user ABI does not expose FPU/SIMD context, dynamic linking, or a general-purpose allocator. AlienFS is a fixed-size key-value log, not a POSIX filesystem, and its durability claim applies to the write-through KVM launcher; no external-hypervisor crash behavior is asserted. SMP, APIC/IRQ-driven devices, PCI enumeration, networking, filesystem compaction, and automated runs under external hypervisors are out of scope.
