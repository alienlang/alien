# AlienOS x86-64 Bare-Metal KVM Boot Guide

This guide documents the freestanding x86-64 AlienOS kernel image (`alienos-x64.elf`), its standalone Linux `/dev/kvm` launcher (`kvm_boot`), its end-to-end verification script ([`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln)), and its cold-boot benchmark harness (`--bench-boot`).

For the overarching three-layer architecture see [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md). For the Typed Alien-S systems subset used by the kernel leaves see [`docs/ALIEN-S.md`](ALIEN-S.md). For the Ring-3 to Ring-0 syscall microbenchmark see [`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md).

---

## 1. Architecture and Component Split

The bootable x86-64 image separates verified Typed Alien-S Layer-0 leaves from minimal freestanding assembly and C platform glue, and runs inside a single-compilation-unit Linux `/dev/kvm` VMM.

| Path | Role |
|---|---|
| `examples/alien_os/boot_x64/kernel_emit.aln` | Expands and verifies the combined S1 Layer-0 and S2 VirtIO-MMIO Typed Alien-S module via the privileged AIR-L verifier and x86-64 backend, emitting `.alien.leaves` at fixed VMA `0x4000b0`. |
| `examples/alien_os/boot_x64/boot_entry.S` | Multiboot2 header, Xen PVH `PT_NOTE` (`XEN_ELFNOTE_PHYS32_ENTRY`), boot-protocol check (Multiboot2 `EAX` magic or a PVH `hvm_start_info` in `EBX`), 32-bit to 64-bit long-mode transition, explicit page-table initialization (without touching idle domain frames or unused stack pages on boot), 4-level page tables, GDT/TSS descriptor slot, dedicated IST stacks for `#PF` (IST1) and `#DF` (IST2), Ring-3 probe trampoline (`enter_probe`), hardware exception ISRs (`#UD`, `#GP`, `#PF`, `#DF`), and position-independent Ring-3 fault probes. |
| `examples/alien_os/boot_x64/guest.c` | Freestanding C11 (`-ffreestanding -fno-stack-protector -mno-red-zone -mgeneral-regs-only`) platform glue: 16550A COM1 UART (`0x3f8`), PVH `start_info` validation, 64-bit TSS/IDT setup, fault handler (`kernel_fault`), 8-slot domain table, 8-frame pool, VirtIO-MMIO discovery, ACPI/ISA shutdown (`0x604` / `0xf4`), and the serial shell. |
| `examples/alien_os/boot_x64/kernel.ld` | Identity-linked ELF64 linker script keeping `.multiboot2` and `.note.Xen` in the first 32 KiB, bootstrap sections below `0x400000`, and `.alien.leaves` at `0x4000b0` within 8 MiB RAM. |
| `examples/alien_os/boot_x64/kvm_boot.c` | Standalone Linux `/dev/kvm` launcher (includes private headers `kvm_boot_virtio.h` and `kvm_boot_bench.h`): 8 MiB guest RAM, ELF64 `PT_LOAD` loader, Xen PVH boot ABI (entry from the ELF note, `hvm_start_info` in `EBX`), polled COM1 UART, ACPI PM1a poweroff (`0x604`), interactive/scripted execution, test-only device quirks, and cold-boot benchmarking. |
| `examples/alien_os/boot_x64/boot_probe.S` | Static, libc-free x86-64 Linux binary that emits `"ready\n"` via raw `write`/`exit` syscalls, used as the readiness baseline for `--bench-boot`. |
| `examples/alien_os/boot_x64/build_boot.aln` | Pure-Alien build driver emitting `alienos-x64.elf`, `kvm_boot`, and `boot_probe` into `WORKDIR`. |
| [`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln) | Pure-Alien E2E harness validating the build, ELF64/PVH/Multiboot2 headers, `readelf`, golden VM transcripts, the exact backing-disk bytes, disk persistence across cold reboot, kernel-panic and device-quirk regression VMs, and `--bench-boot` JSON schema. |

### Verified Typed Alien-S Leaves

All capability, object-epoch, frame-bitmap, IPC-ring, PTE-encoding, and VirtIO-MMIO block operations inside the guest execute machine code emitted by `kernel_emit.aln` from the shared S1 primitives in [`tests/alien_s_os_selftest.aln`](../tests/alien_s_os_selftest.aln) and checked S2 MMIO primitives ([`tests/run_alien_s_s2_mmio_test.aln`](../tests/run_alien_s_s2_mmio_test.aln)):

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
| `0x00000000 .. 0x007fffff` | 8 MiB identity-mapped supervisor RAM (four 2 MiB pages, `U/S = 0`). |
| `0x00006000 .. 0x00006fff` | PVH `hvm_start_info` (`0x6000`) and its two-entry memory map (`0x6040`), written by `kvm_boot`; no `PT_LOAD` segment may overlap this page. |
| `0x00100000 .. < 0x00400000` | `.multiboot2`, `.note.Xen`, `.text`, `.rodata`, `.data`, `.bss` (shell stack, TSS `rsp0` stack, `#PF` and `#DF` IST stacks, page tables, IDT, TSS, 8-frame pool, DMA buffer). |
| `0x004000b0 .. <= 0x00800000` | `.alien.leaves` verified Typed Alien-S machine code blob (supervisor-only). |
| `0x40000000 .. 0x40000fff` | Single 4 KiB Ring-3 probe alias (`U/S = 1`, read/execute only), mapped solely during `enter_probe` and unmapped with `invlpg` on trap. |
| `0xc0000000 .. 0xffffffff` | 1 GiB uncached supervisor MMIO aperture; `kvm_boot` exposes the VirtIO-MMIO v2 block device in 512-byte slot 0 of `0xfeb00000` (the guest scans up to eight 512-byte slots from `0xfeb00000` and eight 4 KiB slots from `0xd0000000`). The other slots of the `0xfeb00000` page read as empty windows (even slots) or a virtio-net decoy (odd slots). |

---

## 3. Prerequisites and Build

Build prerequisites:

- Built Alien toolchain (`build/alien-compiler`, `build/alien-run`)
- Host C11 compiler (`cc`), GNU assembler (`as`), and GNU linker (`ld`)

Optional runtime and verification prerequisites:

- Linux `/dev/kvm` read/write access (required for live KVM execution and `--bench-boot`). `kvm_boot` exits `77` only when opening `/dev/kvm` fails with `ENOENT`, `ENODEV`, `EACCES` or `EPERM`. An unexpected KVM API version or a failed KVM ioctl exits `1`.
- GNU `readelf` (optional cross-check in the E2E script; pure-Alien ELF/PVH/Multiboot2 binary validation runs with zero external tools)

Build all three artifacts (`alienos-x64.elf`, `kvm_boot`, `boot_probe`) into a working directory:

```bash
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  examples/alien_os/boot_x64/build_boot.aln /tmp/alienos-boot
```

If `build/alien-compiler`, `cc`, `as`, or `ld` is missing, `build_boot.aln` prints `[SKIP] boot build: <tool> not found` and exits `77`.

---

## 4. Running `kvm_boot`

`kvm_boot` supports interactive, scripted, and cold-boot benchmark modes:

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
```

Test-only quirks (interactive and `--script` modes only; `--bench-boot` rejects them) let the E2E suite exercise driver paths that the default device never takes:

| Flag | Effect |
|---|---|
| `--blk-slot N` | Places the block device in 512-byte slot `N` (`0..7`) of `0xfeb00000`, behind empty and decoy windows that reject every write. |
| `--blk-legacy-used` | Reports `used.len` without the status byte, like legacy transports. |
| `--blk-stall` | Never completes a request. At shutdown, `kvm_boot` fails unless the guest reset the device after the stall, and otherwise prints how many stalled requests were reset. |
| `--no-start-info` | Enters the PVH entry point with `EBX = 0` to test the kernel's boot-protocol rejection. |

Backing disk behavior (`kvm_boot_virtio.h`):

- If `--disk FILE` does not exist or is empty (0 bytes), `kvm_boot` creates and sizes it to 1 MiB (2048 512-byte sectors).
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

---

## 6. Cold-Boot Benchmark Methodology (`--bench-boot`)

`kvm_boot --bench-boot` measures cold VM startup latency against Linux process and namespace spawn baselines using `CLOCK_MONOTONIC_RAW` and writes a strict RFC 8259 JSON report (`schema: "alien-os-kvm-boot-bench/1"`):

- **Headline metric (`alienos_kvm_ps`)**: Full cold VM creation and boot from before `open("/dev/kvm")` through exact `AlienOS x86-64 blk=ok\nos> ` and the first real `ps\n` command through exact `ps active=0\nos> ` (with `halt\n` and VM teardown outside timing).
- **Companion VM metrics**: `alienos_kvm_banner` (cold boot to prompt) and `alienos_kvm_ps_delta` (`t_ps - t_banner`).
- **Linux baselines**: All Linux arms execute the same static, libc-free `boot_probe` binary and stop the clock once exact `"ready\n"` arrives on the pipe (reaping via `waitpid` stays outside timing):
  - `linux_posix_spawn`: `posix_spawn(boot_probe)`
  - `linux_fork_exec`: `fork()` + `execve(boot_probe)`
  - `linux_unshare_user_mnt_pid`: util-linux `unshare --user --map-root-user --mount --pid --fork boot_probe` (optional; marked `"skipped"` with `skip_reason` if unavailable)
  - `linux_clone_user_mnt_pid`: direct `clone(CLONE_NEWUSER|CLONE_NEWNS|CLONE_NEWPID)` + `execve(boot_probe)` (optional; marked `"skipped"` with `skip_reason` if unprivileged namespaces are unavailable)
- **Sampling and strict CPU pinning**: 1 untimed warmup pass followed by 31 rotated measurement rounds (`runs >= 25`) with nearest-rank `min_ns`, `median_ns`, `p95_ns`, `p99_ns`, `max_ns`, `mean_ns`, and raw `samples_ns`. The process pins itself to CPUs `28` and `29` whenever both are in its allowed affinity mask. Otherwise, it uses the two lowest allowed CPUs. Host metadata records the numeric kernel release (`meta.kernel`, stripped to `major.minor[.patch]`, for example `"Linux 6.16.1"`), CPU model (`meta.cpu_model`), pinned CPU set (`meta.pinned = true`, `meta.cpu_set`, `meta.cpu_set_fallback`, `meta.pin_skip_reason = null`), guest RAM size, and disk size with zero internal host paths. The E2E suite checks `meta.cpu_set` against the inherited `Cpus_allowed_list`: `[28, 29]` is required when both CPUs are allowed.
- **Skip semantics**: If `/dev/kvm` is unavailable (see section 3), or fewer than two CPUs can be pinned, `kvm_boot --bench-boot` prints `[SKIP] ...`, writes no JSON file, and exits `77`. An optional unprivileged namespace arm can be downgraded to `"status": "skipped"` with a `"skip_reason"` only during the untimed warmup. A namespace failure in a measured round is an error (exit `1`), so collected samples are never silently dropped. Latency depends on the host CPU, kernel, and KVM configuration. See the [recorded benchmark results](../examples/alien_os/boot_x64/boot_results.json) for raw samples and summary statistics. Cold means a new VM and vCPU for each sample, not a cold host filesystem cache. The 64 KiB backing file is reused and boot performs no disk reads or writes. The Linux comparisons start processes under an already-running kernel, not a Linux VM.

---

## 7. End-to-End Verification

Run the full pure-Alien E2E suite (builds all artifacts, validates ELF64/PVH/Multiboot2 headers and `readelf`, checks `boot_probe`, runs VM #1 and VM #2 golden transcripts on a shared backing disk, runs the regression VMs, and runs `--bench-boot` with strict JSON schema validation):

```bash
# Default temporary workdir (runs full E2E + --bench-boot and cleans up on exit)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln

# Explicit workdir and benchmark JSON output path
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln /tmp/alienos-boot /tmp/alienos-boot/boot_results.json

# Functional E2E only (skip --bench-boot)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln --no-bench /tmp/alienos-boot
```

The CLI accepts optional positional arguments `WORKDIR` and `RESULTS_JSON` (plus an optional leading `--no-bench` flag):

- When `WORKDIR` is omitted, a temporary working directory is created and removed on exit.
- When `RESULTS_JSON` is omitted, `--bench-boot` writes its JSON report to `<WORKDIR>/boot_bench.json`. The suite deletes any existing file at that path first and runs the benchmark on a fresh 65,536-byte zeroed `bench.img`, so a stale report can never pass.
- A KVM exit `77` counts as a skip only when `/dev/kvm` is absent or cannot be opened read-write by the suite itself. Otherwise, exit `77` fails the run.
- To skip only the `--bench-boot` stage during fast functional checks, pass `--no-bench` or set `ALIEN_OS_BOOT_NO_BENCH=1` (the suite prints an explicit `[SKIP]` line and reports `[PASS-WITH-SKIPS]`).

The scripted KVM verification covers:

1. **VM #1** (65,536-byte zeroed disk, 128 sectors): `uname`, `bootinfo` (`proto=pvh memmap=2 ram=8388608`), `spawn alpha`, `spawn beta`, `ps`, `send 0 1 ping`, `blk-write 3`, `blk-read 3`, oversized LBA `blk-read 999999` (`error: block I/O failed`) followed by recovery with `blk-write4k 8` and `blk-read4k 8`, capacity boundaries (`blk-read 127` succeeds, `blk-read 128` and `blk-write 128` fail, `blk-read4k 120` succeeds, `blk-read4k 121` and `blk-write4k 121` fail), `revoke 0` (`epoch=2`), inactive `send 0 1 stale` rejection, Ring-3 `#PF` fault isolation (`fault 1`), `mem` (`used=0 free=8`), slot reuse `spawn gamma` + `revoke 0` (`epoch=3`), Ring-3 `#GP` (`fault 0 gp`), Ring-3 `#UD` (`fault 0 ud`), final `mem`/`ps`, and `halt`.
2. **Disk bytes**: the suite then reads `disk.img` on the host and requires exactly 65,536 bytes, `hello-sector-3` at byte 1536, `hello-4k-block` at byte 4096, and zero everywhere else.
3. **VM #2** (cold reboot on the exact same disk file): empty `ps active=0`, clean `mem used=0 free=8`, persisted 512-byte sector 3 (`blk-read 3`), persisted 4096-byte block at sector 8 (`blk-read4k 8`), and `halt`.
4. **Regression VMs**, each with its exact stdout, exit status and `kvm_boot` diagnostic: `kfault pf` and `kfault df` (panic messages from IST1 and IST2, never a triple fault), `--no-start-info` (`AlienOS: bad boot info`), `--blk-slot 3 --blk-legacy-used` (512-byte and 4 KiB I/O behind empty and decoy windows, with legacy `used.len`), and `--blk-stall` (timeout, device reset, dead queue, clean shutdown).

---

## 8. Scope and Non-Goals

This deliverable is a focused bare-metal Layer-0 boot and isolation milestone. It deliberately does **not** include:

- SMP / multi-vCPU scheduling or APIC/IRQ-driven device drivers (single vCPU with synchronous polled COM1 and VirtIO-MMIO)
- Dynamic physical memory discovery or arbitrary user-space ELF loading (fixed 8-slot / 8-frame pool and fixed Ring-3 fault probes)
- PCI enumeration, ACPI table parsing, networking, or a persistent filesystem on top of VirtIO-blk
- Live QEMU, Cloud Hypervisor, or Firecracker execution inside the automated test suite
