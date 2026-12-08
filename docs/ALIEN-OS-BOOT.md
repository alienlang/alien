# AlienOS x86-64 Bare-Metal KVM Boot Guide

This guide documents the freestanding x86-64 AlienOS kernel image (`alienos-x64.elf`), its standalone Linux `/dev/kvm` launcher (`kvm_boot`), its end-to-end verification script ([`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln)), and its combined (`--bench`), cold (`--bench-boot`), warm-VM (`--bench-warm`), and Ring-3 workload (`--bench-user`) benchmarks.

For the overarching three-layer architecture see [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md). For the Typed Alien-S systems subset used by the kernel leaves see [`docs/ALIEN-S.md`](ALIEN-S.md). For the Ring-3 to Ring-0 syscall microbenchmark see [`bench/alien_os/kvm/README.md`](../bench/alien_os/kvm/README.md).

---

## 1. Architecture and Component Split

The bootable x86-64 image separates verified Typed Alien-S Layer-0 leaves from minimal freestanding assembly and C platform glue, and runs inside a single-compilation-unit Linux `/dev/kvm` VMM.

| Path | Role |
|---|---|
| `examples/alien_os/boot_x64/kernel_emit.aln` | Expands and verifies the combined S1 Layer-0 and S2 VirtIO-MMIO Typed Alien-S module via the privileged AIR-L verifier and x86-64/AArch64 backends, inlining scalar `obj_get_epoch` into `cap_check` (`xa-boot-inline-cap`), emitting `.alien.leaves` at the compiler's checked text VMA (`0x4000c0`, or `0x4000b0` before 32-byte alignment), and dumping `--strict-unpriv` MIR for all 33 kernel and 3 user leaves on both x86-64 and AArch64. |
| `examples/alien_os/boot_x64/boot_entry.S` | Multiboot2 header, Xen PVH `PT_NOTE` (`XEN_ELFNOTE_PHYS32_ENTRY`), boot-protocol check (Multiboot2 `EAX` magic or a PVH `hvm_start_info` in `EBX`), 32-bit to 64-bit long-mode transition, explicit page-table initialization (without touching idle domain frames or unused stack pages on boot), 4-level page tables, GDT/TSS descriptor slot, dedicated IST stacks for `#PF`, `#DF`, `#DB`, NMI, and `#MC` (IST1 through IST5, placed in `.bss.cold`), Ring-3 probe trampoline (`enter_probe`), a separate stub for each of the 32 exception vectors, and position-independent Ring-3 fault probes. |
| `examples/alien_os/boot_x64/guest.c` | Freestanding C11 (`-ffreestanding -fno-stack-protector -mno-red-zone -mgeneral-regs-only`) platform glue: 16550A COM1 UART (`0x3f8`), PVH `start_info` validation (including `memmap_paddr != 0`), 64-bit TSS/IDT setup, fault handler (`kernel_fault`), 8-slot domain table, 8-frame pool (`.bss.cold`), 8,704-byte pipelined VirtIO-MMIO DMA buffer, boot self-tests (`boot_pte_map` >52-bit PA rejection and `alienfs_crc_selftest` KAT `0xCBF43926`), clean ACPI shutdown (`0x604`, accepted by `kvm_boot`) plus QEMU-only `isa-debug-exit` panic fallback (`0xf4`, rejected by `kvm_boot`), and the serial shell. |
| `examples/alien_os/boot_x64/user_domain.c`, `user_entry.S`, `user_abi.h` | Bounded ELF64 loader, per-process address spaces and kernel stacks (`.bss.cold`), `SYSCALL`/`SYSRETQ` entry, capability tables and cooperative dispatch. |
| `examples/alien_os/boot_x64/user_program.c`, `user_start.S`, `user.ld` | Freestanding wrappers for three user ELFs. Each links a separate verified Typed Alien-S leaf module with key validation, word access, and whole-page payload generation/checking (`3/3` `--strict-unpriv` MIR leaves on x86-64 and AArch64). |
| `examples/alien_os/boot_x64/alienfs.c` | Bounded CRC32-checked persistent key-value log using pipelined 8 KiB VirtIO-Blk journal replay (`os_block_read8k`, 8 batches x 1 `QueueNotify` + 1 post-replay `os_block_ack_isr` wrapping `boot_blk_ack_isr` for 1 `InterruptStatus` read and 1 `InterruptAck` write = 10 MMIO exits, down from 16 x 3 = 48), a 256-entry IEEE CRC-32 table (+ KAT `0xCBF43926`), 64-bit `zero_bytes`, lazy `high_slot` `reset_volume` / scans, and a 1-byte `khash` key tag, backed by the S2 block leaf (with the `entries` table in `.bss.cold`). |
| `examples/alien_os/boot_x64/kernel.ld` | Identity-linked ELF64 linker script keeping `.multiboot2` and `.note.Xen` in the first 32 KiB, splitting hot `.data` + `.bss` into a 92 KiB `:data` `PT_LOAD` (`ASSERT <= 96 KiB`) and cold `SHT_NOBITS` `.bss.cold` into a separate 488 KiB `:cold` `PT_LOAD` (dirty-logged in Slot 2), and placing `.alien.leaves` at the address exported by the emitter within 8 MiB RAM. |
| `examples/alien_os/boot_x64/kvm_boot.c` | Standalone Linux `/dev/kvm` launcher (includes shared headers `kvm_boot_elf.h`, `kvm_boot_policy.h`, `kvm_boot_warm_cpu.h`, `kvm_boot_virtio.h`, and `boot_bench_protocol.h`, plus `kvm_boot_warm.h`, `kvm_boot_bench.h`, and `kvm_boot_user_bench.h`): 8 MiB guest RAM, ELF64/PVH staging before KVM with strict 4 KiB page-level W^X, fail-closed COM1/ACPI port policy, polled COM1 UART with stage-boundary validation and bounded `poll()` EOF drain, interactive and scripted execution, test-only device quirks, and cold, warm-VM, and user-ELF benchmarking. |
| `examples/alien_os/boot_x64/vmm_policy_test.c` | Standalone host-side unit test exercising `kvm_boot_policy.h` port I/O allowlist boundaries, `kvm_run` payload overflow checks, dirty-bitmap bounds, hybrid span bounds, and CLI path guards with non-elidable `CHECK()` assertions (`#ifdef NDEBUG` rejected). |
| `examples/alien_os/boot_x64/boot_probe.S` | Static, libc-free x86-64 Linux binary that emits `"ready\n"` via raw `write`/`exit` syscalls, used as the readiness baseline for `--bench-boot`. |
| `examples/alien_os/boot_x64/build_boot.aln` | Pure-Alien build driver. Unlinks prior assembly, MIR, ELF, object, emitter and executable outputs before building. Requires `--strict-unpriv` MIR verification on both targets and wrapper export parity before guest linking. |
| [`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln) | Pure-Alien E2E harness validating host-only build/MIR guards (including independent `alien-ir-verify --strict-unpriv` checks and kernel/user tamper controls), 21 malformed-ELF rejections, strict CLI and port-policy checks, live KVM boot/fault transcripts (including Ring-3 `AC`/`DF` flag-leak and UMIP witnesses), AlienFS persistence and malformed-volume tests, and cold, warm-VM, and user-ELF benchmark reports. |

### Verified Typed Alien-S Leaves

The original probe shell's capabilities, object epochs, frame bitmap, IPC ring, and PTE codec, as well as the shared VirtIO-MMIO transport, execute machine code emitted by `kernel_emit.aln` from the shared S1 primitives in [`tests/alien_s_os_selftest.aln`](../tests/alien_s_os_selftest.aln) and checked S2 MMIO primitives ([`tests/run_alien_s_s2_mmio_test.aln`](../tests/run_alien_s_s2_mmio_test.aln)). All **33/33** kernel leaves (the 12 exported S1/S2 entrypoints below plus their 21 internal helper/primitive leaves) and **3/3** user leaves (`user_word`, `user_pattern`, `user_key`) pass `alien-ir-verify --strict-unpriv` on **both x86-64 and AArch64** with zero exclusions: `kernel_emit.aln` inlines scalar `obj_get_epoch` into `cap_check` (`xa-boot-inline-cap`) so `cap_check` remains frameless. `build_boot.aln` checks exact function counts and name parity across both targets, the canonical `.globl` exports, and alias bounds within each embedded blob. The build fails if `build/alien-ir-verify` is absent. The E2E suite checks rejection of altered MIR and wrapper directives as well as a missing verifier.

- **Physical frame allocator**: `phys_alloc_frame`, `phys_free_frame` over an 8-frame bitmap pool.
- **Object table and capability slots**: `boot_mint`, `boot_revoke`, `cap_check` enforcing 64-bit monotonic object epochs across slot reuse and atomic invalidation of root and derived child capabilities on revocation.
- **Bounded IPC ring**: `boot_ipc` pushing and popping descriptors through `IpcRingHdr`, rejecting non-empty rings up front (`head != tail`) and verifying exact popped frame identity and u32-wrapped head/tail cursor advancement.
- **Page-table entry codec**: `boot_pte_map` mapping or clearing the single Ring-3 read/execute probe alias, rejecting negative, misaligned, or `>52`-bit physical addresses (`> 0x000ffffffffff000`) so high bits can never truncate to physical address 0 (checked in `os_debug_gate_ok`).
- **Modern VirtIO-MMIO v2 block driver**: `boot_blk_init`, `boot_blk_request`, `boot_blk_read8k`, `boot_blk_ack_isr`, `boot_blk_capacity` using checked `mmio-load-u32`/`mmio-put-u32!` and `fence-acq`/`fence-rel`/`fence-seq`. `boot_blk_init` reads `MagicValue`, `Version` and `DeviceID == 2` before it writes any register of a probed window, and rejects a DMA buffer smaller than 8,704 bytes (the 289-byte dual-chain ring/header area plus two 4 KiB payload windows starting at offset 512; `guest.c` checks this layout with `_Static_assert`). The driver negotiates `VIRTIO_F_VERSION_1` only, verifies `QueueReady` and `DRIVER_OK`, submits 3-descriptor split-queue chains for 512-byte and 4096-byte transfers (`boot_blk_request`) or back-to-back pipelined dual 4 KiB read chains (`boot_blk_read8k`, descriptors `0..2` and `3..5` in one `QueueNotify`, deferring ISR acknowledgment until a single post-replay `os_block_ack_isr` call wrapping `boot_blk_ack_isr`), and checks the completed descriptor heads, status bytes (preset to `255`, so `0` proves the device wrote them), and used byte lengths (accepting `used.len` with or without the status byte for legacy transports). A timeout or malformed completion resets the device (`Status = 0`) before the shell abandons the queue, so a late DMA cannot reach a later request.

---

## 2. Boot Headers and Guest Memory Map

`alienos-x64.elf` is an identity-linked little-endian ELF64 `ET_EXEC` (`EM_X86_64`) image with two standard 32-bit flat protected-mode entry discovery headers inside the first 32 KiB:

- **Xen PVH ELF Note (`PT_NOTE` / `.note.Xen`)**: Owner `"Xen"`, type `18` (`XEN_ELFNOTE_PHYS32_ENTRY`), 4-byte little-endian descriptor equal to the ELF entry address (`boot32`).
- **Multiboot2 Header (`.multiboot2`)**: 8-byte aligned within the first 32 KiB, magic `0xE85250D6`, architecture `0` (i386 protected mode), 32-bit zero-sum checksum, entry address tag (`type = 3`, `size = 12`) equal to `boot32`, and 8-byte aligned terminating end tag (`type = 0`, `flags = 0`, `size = 8`).

The headers conform to the Xen PVH and Multiboot2 binary layouts and are validated directly by [`tests/run_os_boot_test.aln`](../tests/run_os_boot_test.aln). External hypervisors or bootloaders (such as QEMU or Firecracker) are not invoked or tested by this suite; live boot verification runs on `kvm_boot`.

`kvm_boot` validates the static ELF and stages the checked bytes before opening `/dev/kvm`. Each `PT_LOAD` must be identity-linked and readable, have a power-of-two alignment of at least 4 KiB, and have congruent file and load offsets. A segment or page cannot combine write and execute permissions. Page zero, the PVH page, and the low and high warm-witness pages are reserved from ELF loads. It takes the entry point from the `XEN_ELFNOTE_PHYS32_ENTRY` note and requires it to match `e_entry` and cover a file-backed executable byte. It enters in flat 32-bit protected mode (`CR0 = PE`, `CR4 = 0`, `RFLAGS = 2`, 32-bit TSS with limit `0x67`), and passes `EBX = 0x6000`, the physical address of an `hvm_start_info` version 1 structure (`magic = 0x336ec578`). Its memory map at `0x6040` has an 8 MiB RAM entry and a reserved entry for the VirtIO-MMIO aperture. Both tables share one page, so the boot takes one extra first-touch guest page fault. On entry the kernel accepts either the Multiboot2 `EAX` magic `0x36d76289` or a start_info pointer inside the 8 MiB identity map with the PVH magic. For any other state, it prints `AlienOS: bad boot info` on COM1 and halts. Under PVH, `kernel_main` also requires `version >= 1`, a non-null (`memmap_paddr != 0`) bounded memory map inside RAM, and a RAM entry that covers the image from `0x100000` to the linker symbol `__image_end`. The `bootinfo` shell command reports the parsed values.

| Guest Address Range | Mapping / Use |
|---|---|
| `0x00000000 .. 0x007fffff` | 8 MiB identity-mapped supervisor RAM. The four bootstrap 2 MiB pages become 4 KiB mappings before userspace starts: RX kernel text and leaves, RO/NX constants and embedded images, RW/NX data, and RO/NX aliases for live user text. |
| `0x00006000 .. 0x00006fff` | PVH `hvm_start_info` (`0x6000`), its two-entry memory map (`0x6040`), optional PVH command line (`0x6080`), and low host warm-reset canary (`0x6ff8`), written by `kvm_boot`; no `PT_LOAD` segment may overlap this page. |
| `0x00007000 .. 0x00007fff` | Low guest warm-witness page (`WARM_GUEST_LOW_GPA`), written by `warm-dirty-probe` in Slot 1; reserved from ELF `PT_LOAD` segments. |
| `0x00100000 .. < 0x00400000` | `.multiboot2`, `.note.Xen`, `.text`, `.rodata`, hot file-backed `:data` (`92 KiB`, link-time `ASSERT <= 96 KiB`: `.data`, shell stack, page tables, IDT, TSS, 8,704-byte DMA buffer), and cold `SHT_NOBITS` `:cold` (`488 KiB`, `.bss.cold`: exception/IST stacks, 8-frame pool, user page tables/frames/stacks, `elf_test_copy`, AlienFS `entries`). |
| Emitted text VMA (`0x004000c0` or `0x004000b0`) to `0x007fdfff` | Region for the `.alien.leaves` verified Typed Alien-S machine code blob (supervisor-only). |
| `0x007fe000 .. 0x007fffff` | High warm-witness pages: guest Slot 2 witness (`WARM_GUEST_HIGH_GPA = 0x7fe000`) and top host warm-reset canary (`0x7ff000 .. 0x7fffff`); reserved from ELF `PT_LOAD` segments and kept in dirty-logged Slot 2. |
| `0x40000000 .. 0x4000ffff` | Process-local static ELF `PT_LOAD` window. Under the shell's CR3 instead, the first page is the legacy temporary RX probe alias. |
| `0x40010000` | Process-local 4 KiB moved-page slot, either empty, RW/NX, or a non-present `MOVED` tombstone. |
| `0x4001f000 .. 0x4001ffff` | Process-local RW/NX user stack with unmapped space below it. |
| `0xc0000000 .. 0xffffffff` | 1 GiB uncached supervisor MMIO aperture; `kvm_boot` exposes the VirtIO-MMIO v2 block device in 512-byte slot 0 of `0xfeb00000` (the guest scans up to eight 512-byte slots from `0xfeb00000` and eight 4 KiB slots from `0xd0000000`). The other slots of the `0xfeb00000` page read as empty windows (even slots) or a virtio-net decoy (odd slots). |

---

## 3. Prerequisites and Build

Build prerequisites:

- Built Alien toolchain (`build/alien-compiler`, `build/alien-run`, `build/alien-ir-verify`)
- Host C11 compiler (`cc`), GNU assembler (`as`), and GNU linker (`ld`)

Optional runtime and verification prerequisites:

- Linux `/dev/kvm` read/write access (required for live KVM execution and the benchmark modes). `kvm_boot` exits `77` when opening `/dev/kvm` fails with `ENOENT`, `ENODEV`, `EACCES` or `EPERM`, or when a benchmark cannot pin its required CPUs. An unexpected KVM API version or a failed KVM ioctl exits `1`.
- Warm audits use the Linux `AF_ALG` SHA-256 interface, or `sha256sum` when the kernel interface is unavailable. Neither runs inside a measured interval.
- GNU `readelf` (optional cross-check in the E2E script; pure-Alien ELF/PVH/Multiboot2 binary validation runs with zero external tools)

Build the kernel, the three user ELFs, `kvm_boot`, and `boot_probe` into a working directory:

```bash
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  examples/alien_os/boot_x64/build_boot.aln /tmp/alienos-boot
```

If `build/alien-compiler`, `cc`, `as`, or `ld` is missing, `build_boot.aln` prints `[SKIP] boot build: <tool> not found` and exits `77` (checking `build/alien-compiler` before the verifier so an unbuilt tree skips cleanly). Once `build/alien-compiler` is present, a missing MIR verifier fails closed with exit `1`. To re-check artifacts without rebuilding (resolving `build/alien-ir-verify` relative to the repo root; no `PATH` override required), run `build/alien-run --lib-dir lib examples/alien_os/boot_x64/build_boot.aln --check-mir /tmp/alienos-boot`.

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

# Seed a 131,072-byte (256-sector) clean AlienFS disk for cold+warm benchmarking
truncate -s 131072 /tmp/alienos-boot/bench.img
printf 'fs-put warm-reference initialized\nhalt\n' > /tmp/alienos-boot/seed.txt
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --script /tmp/alienos-boot/seed.txt

# Combined cold + warm-VM benchmark (--bench is shorthand for --bench-boot --bench-warm)
taskset -c 12-15 /tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --bench \
  --baseline /tmp/alienos-boot/boot_probe \
  --json /tmp/alienos-boot/boot_bench.json

# Cold-boot benchmark only (--bench-boot retains its existing spelling; combine with
# --bench-warm to match --bench)
/tmp/alienos-boot/kvm_boot \
  --kernel /tmp/alienos-boot/alienos-x64.elf \
  --disk /tmp/alienos-boot/bench.img \
  --bench-boot \
  --baseline /tmp/alienos-boot/boot_probe \
  --json /tmp/alienos-boot/cold_bench.json

# Warm-VM reset only (--bench-warm retains its existing spelling).
# Requires an existing clean mountable AlienFS disk with key `warm-reset-probe` absent.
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

- Interactive, scripted, and standalone cold-boot (`--bench-boot`) modes create or extend a missing or empty `--disk FILE` to 1 MiB (2048 512-byte sectors).
- Combined cold+warm (`--bench` or `--bench-boot --bench-warm`) and warm-only (`--bench-warm`) modes open an existing image `O_RDONLY` and reject report paths that alias it. The report must also be distinct from the kernel ELF. Use a clean AlienFS volume of at least 256 sectors with space for another log record and no `warm-reset-probe` key. The test seeds a 128 KiB image with a normal scripted VM before measuring. The benchmark VirtIO device rejects guest writes.
- User-workload mode (`--bench-user` / `--bench-user-fallback`) requires an existing, non-empty sector-aligned image and opens it `O_RDONLY`.
- Existing non-empty disk files must have a size that is a non-zero multiple of 512 bytes.
- Every VirtIO block write calls `fdatasync()` so committed sectors survive VM shutdown and subsequent boots.
- Ordinary out-of-range LBAs return VirtIO I/O error status (`error: block I/O failed` in the guest shell) while keeping the virtqueue operational for subsequent requests.
- Malformed DMA descriptors or out-of-bounds guest-RAM buffer ranges fail closed and stop the virtqueue rather than continuing.
- Write-site DMA dirty tracking (`vblk_mark_dirty` / `mark_host_dirty`) marks every guest page modified by userspace VirtIO I/O (used-ring slot and index, status byte, and read-transfer data descriptors) into the VMM's host dirty bitmap as the write happens.
- Any register write to the device before the driver has read `MagicValue`, `Version` and `DeviceID`, and any write to an empty or decoy slot, stops the VM with an error. Every boot therefore checks that the guest identifies a transport before it writes to it. Under `-DALIENOS_TEST_WARM_FAULTS`, `--test-stall-after-fs-replay` uses a counted `stall` threshold (`8 + 1`, stalling on the first request after the 8 batched 8 KiB replay reads) so the E2E suite can inject a stall immediately after AlienFS replay.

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
| `kfault <pf\|df>` | Deliberately breaks the CPL0 stack to test the IST paths. `pf` pushes onto an unmapped kernel stack, so `#PF` must run on IST1, and prints `kernel panic: kernel trap vector=14 error=2 addr=<cr2>`. `df` pushes onto a non-canonical stack, so `#SS` cannot be delivered and escalates to `#DF` on IST2, and prints `kernel panic: double fault`. Both panics then write to the QEMU-only `isa-debug-exit` port (`0xf4`), which `kvm_boot` rejects by design as an unmodeled port (exiting nonzero `1` with `unmodeled port I/O 0xf4`, never a triple fault). Without the IST stacks, both cases triple-fault with no message. |
| `mem` | Prints `mem used=<U> free=<F>` for the 8-frame physical pool. |
| `halt` | Prints `halt` and triggers clean VM shutdown via ACPI port `0x604` (exit `0` under `kvm_boot`). |

### Ring-3 programs and AlienFS

| Command | Behavior |
|---|---|
| `elf-start`, `elf-ps`, `elf-pcid` | Load `kv-svc` and report its waiting state or whether tagged CR3s are enabled. The service remains resident between requests. |
| `elf-wx`, `elf-invalid`, `elf-arch`, `elf-kv-bounds` | Check malformed ELF rejection, W^X, canonical syscall returns, kernel PTEs, all 32 IDT exception gates and IST assignments, CPUID-advertised CR4 protections (`SMEP`, `SMAP`, `UMIP`, `PCIDE`), cross-domain segment state, and bounded service replies and dispatch. `elf-arch` also runs a live Ring-3 `AC`/`DF` flag-leak witness across fast-path `SYSRETQ`, yielding `IRETQ`, and `#UD` trap entries (printing `elf-arch ok dirty_traps=3 flag_leaks=0`) and, when UMIP is advertised, verifies Ring-3 `sgdt` raises `#GP`. |
| `elf-pointer-check` | Run a temporary ELF with console and FS rights that submits invalid buffer ranges and verifies syscall errors without a CPU fault. Requires a live `kv-svc` to supply a sibling-only address. |
| `elf-move`, `elf-move-write` | Run two `mover-worker` processes. The sender fills a 4 KiB page with Alien-S code, transfers it, and waits for the receiver to verify it. A subsequent ordinary sender read or write traps with `ERR_MOVED`; the receiver verifies the page again after sender retirement. |
| `elf-rogue <kernel\|sibling\|wx\|nx\|divide\|flags\|umip>` | Run `rogue-fault` with no console, FS, or peer capabilities. The selected action causes a hardware `#PF` (supervisor read, sibling read, RX write, RW/NX instruction fetch), `#DE` (divide by zero), `#UD` after Ring-3 `AC`/`DF` dirty-flag syscalls (`flags`), or `#GP` on Ring-3 `sgdt` when UMIP is active (`umip`, or `umip=off` on CPUs without UMIP). `sibling` requires a live `kv-svc`. |
| `fs-put <key> <text>`, `fs-get <key>`, `fs-ls`, `fs-del <key>` | Operate on the log directly from the kernel shell. `kv-put`, `kv-get`, `kv-ls`, and `kv-del` run the same operations through the live service's Ring-3 syscalls. |
| `fs-status` | Reports volume availability (`fs ready`, `fs ready: recovered torn superblock`, `fs ready: recovered torn tail`), `fs write-failed` after an uncertain append, `fs cached: device unavailable` when the block device stops after replay while cached reads remain valid, or `fs unavailable`. |

The loader accepts static little-endian x86-64 `ET_EXEC` images linked within the ELF window, checks all file and virtual ranges, rejects shared or overlapping load pages and W+X segments, and requires the entry point to be inside file-backed executable bytes. BSS and stack frames are zeroed. Each process owns a distinct four-level CR3. User CR3s share supervisor-only kernel and MMIO mappings; this is not KPTI and makes no claim about microarchitectural side channels. Page zero is unmapped, and the kernel maps text RX, read-only data RO/NX, and `.data` and `.bss` RW/NX. The kernel enables SMEP and SMAP when advertised, using only supervisor aliases to access validated user frames. It uses per-slot PCIDs when available, with flushing CR3 entry. The RX user pages have no writable supervisor alias while executable.

`user_abi.h` defines syscall numbers and rights. `RAX` is the syscall number and result, `RDI` is the local capability handle, `RSI`/`RDX`/`R10` carry operation-specific arguments, and `RCX`/`R11` are clobbered. A handle belongs to a single process. Peer handles refer to one target process generation; mint only attenuates, and revocation invalidates descendant handles. `SYS_CAP_SEND` and `SYS_CAP_RECV` use a bounded one-word mailbox. `SYS_MOVE_PAGE` only accepts the designated page slot; it writes a non-present tombstone and invalidates the sender translation before mapping the same physical frame into the peer. `SYS_CONSOLE_WRITE` and `SYS_FS_PUT/GET/LIST/DEL` check permissions and address ranges before touching user buffers; `SYS_YIELD` and `SYS_EXIT` require local run rights.

The guest configures `IA32_STAR`, `IA32_LSTAR`, `IA32_FMASK` and `IA32_EFER.SCE` at boot and disables inherited `SYSENTER` state. `os_user_init` enables every CPUID-advertised CR4 protection (`SMEP`, `SMAP`, `UMIP`, and `PCIDE`), and `elf-arch` reads CR4 back and exercises live Ring-3 `sgdt` `#GP` enforcement when UMIP is advertised. `SWAPGS` selects the running process's kernel stack on syscall entry. Dedicated `#DB`, NMI, and `#MC` ISTs protect the entry window before that stack switch. A `#DB` at the exact pre-`SWAPGS` instruction retires the running program; the handler does not access GS. Both `boot32_flat` and `boot64` normalize `RFLAGS = 2` (checked in `kernel_main` against `DF`, `AC`, `TF`, `IF`, `IOPL`, and `NT`); trap and syscall entry stubs clear `DF` and `AC` before running C, clearing `AC` via `pushfq; andq; popfq` on all CPUs and additionally issuing `CLAC` when SMAP is active. `elf-arch` drives a live Ring-3 witness that sets both `DF` and `AC` before `SYSRETQ`, `IRETQ`, and `#UD` transitions and reports `dirty_traps=3 flag_leaks=0`. Other CPL0 faults are fatal, as are NMI, `#DF`, `#MC`, and reserved or unhandled exception vectors from either privilege level. Before any `SYSRETQ`, the saved return RIP must be within the mapped lower-half executable range and the saved RSP must be within the process stack; flags are reduced to arithmetic flags. This avoids the noncanonical `SYSRET` return hazard (CVE-2012-0217). Scheduling uses `IRETQ`; a user fault retires that process, not the shell or its peers. The legacy diagnostic shell's slots and frames remain separate from the ELF process pool.

AlienFS uses 512-byte sectors 128 through 255 (inclusive) on disks with at least 256 sectors. The shell rejects raw writes that overlap that range. The superblock at 128 and up to 127 append records each carry a little-endian IEEE CRC32 over the first 508 bytes, verified with a 256-entry byte-lookup table (`crc32_bytes`, checked at boot by `alienfs_crc_selftest` against the IEEE 802.3 known-answer test `0xCBF43926` over `"123456789"`). Replay reads the 128-sector (64 KiB) volume in 8 pipelined 8 KiB VirtIO-Blk batches (`os_block_read8k` / `boot_blk_read8k`, two 4 KiB chains per `QueueNotify` = 8 MMIO exits) followed by one single post-replay `os_block_ack_isr` (C wrapper over `boot_blk_ack_isr`: 1 `InterruptStatus` read + 1 `InterruptAck` write = 2 MMIO exits), reducing replay MMIO exits from `16 x 3 = 48` to `8 + 2 = 10` (while append commits remain single-sector writes), paired with 64-bit `zero_bytes`, lazy `high_slot` `reset_volume`/scans, and a 1-byte FNV-1a `khash` key tag. In pre-hardening uncommitted local CPU-16 runs (measured before the W16-1 hardening pass, not re-run after hardening, and not written to `boot_results.json`), this cut eager-mount launch-to-halt time from `2,429.2 us` to **1,881.1 us** (**-22.6%**) on blank 128 KiB disks and from `2,789.9 us` to **2,278.4 us** (**-18.3%**) on full 127-record volumes (on top of the prior `9.35 ms` to `6.03 ms` / `35.5%` 4 KiB batching win) with zero on-disk format changes. Alongside the guest log, the pure capability-free VFS ([`lib/os_vfs.aln`](../lib/os_vfs.aln), `--caps none`) adds an overflow-safe quota guard and shared `y/os-ctr-next` / `os-vfs-immutable-p` helpers, with single-pass `segs-scan`, exact order-independent `max-dir < min-len` ancestor-skip, affine FBIP map builds, and `map-fold` improving the pre-hardening local CPU-16 `bench/alien_os/vfs.aln` benchmark (digests `38400 2269`, not re-run after hardening) from `1.388 ms` to **1.138 ms** Native `-O2` (1.22x) and from `38.288 ms` to **23.573 ms** Node WASI (1.62x). A new disk must be zero-filled in the reserved range; boot replay never formats it. The first put writes a versioned superblock, then a record. Keys are 1 to 32 bytes from `[A-Za-z0-9._-]`, excluding `.` and `..`. Values are at most 256 bytes. Replay checks both lengths before computing the payload and padding ranges. Deletes append records rather than rewriting data. On KVM a write acknowledgement follows `fdatasync`; only then does the guest publish the new value. Replay accepts a valid contiguous prefix followed by at most one nonempty slot with an invalid checksum and a zero suffix. A nonzero superblock with a bad checksum is treated as an interrupted first format only if the entire record area is zero. Replay does not alter disk bytes; the next put repairs the incomplete format before appending, and an ordinary append replaces a torn tail. A bad superblock on a used volume, a checksum-valid record with malformed fields, or any nonempty sector beyond a hole (including across 4 KiB and 8 KiB read-window boundaries) fails closed. An uncertain write blocks later mutations until the next boot (`fs write-failed`), while a raw device loss after replay reports `fs cached: device unavailable` and keeps earlier mounted values readable. Both list commands show all live keys; `SYS_FS_LIST` returns complete key lines in bounded pages, starting at cursor 0 and returning cursor 0 at the end. This cursor indexes the live view, not a snapshot. Callers needing a consistent listing must not interleave mutations. There is no compaction; full logs return an error.

---

## 6. Boot Benchmark Methodology

### Cold boot (`--bench` and `--bench-boot`)

`kvm_boot --bench` (shorthand for `--bench-boot --bench-warm`; both `--bench-boot` and `--bench-warm` retain their existing spellings) measures cold and warm VM startup latency against Linux process and namespace spawn baselines using `CLOCK_MONOTONIC_RAW` and writes a strict RFC 8259 JSON report (`schema: "alien-os-kvm-boot-bench/1"`):

- **Headline metric (`alienos_kvm_ps`)**: Full cold VM creation and boot from before `open("/dev/kvm")` through exact `AlienOS x86-64 blk=ok\nos> ` and the first real `ps\n` command through exact `ps active=0\nos> ` (with `halt\n` and VM teardown outside timing).
- **Companion VM metrics**: `alienos_kvm_banner` (cold boot to prompt) and `alienos_kvm_ps_delta` (`t_ps - t_banner`). In combined mode the cold arm runs in the same VMM process while the warm checkpoint VMs remain allocated; cold-only mode does not have those live VMs.
- **Linux baselines**: All Linux arms execute the same static, libc-free `boot_probe` binary and stop the clock once exact `"ready\n"` arrives on the pipe (reaping via `waitpid` stays outside timing):
  - `linux_posix_spawn`: `posix_spawn(boot_probe)`
  - `linux_fork_exec`: `fork()` + `execve(boot_probe)`
  - `linux_unshare_user_mnt_pid`: util-linux `unshare --user --map-root-user --mount --pid --fork boot_probe` (optional; marked `"skipped"` with `skip_reason` if unavailable)
  - `linux_clone_user_mnt_pid`: direct `clone(CLONE_NEWUSER|CLONE_NEWNS|CLONE_NEWPID)` + `execve(boot_probe)` (optional; marked `"skipped"` with `skip_reason` if unprivileged namespaces are unavailable)
- **Packed COM1 and host I/O guards**: Nested KVM can turn `rep outsb` into one exit per byte. The cold, full-wipe and selective boot arms opt in through PVH to transmitting up to four guest bytes per I/O exit (`meta.serial_transport = "pvh-packed-com1"`). The VMM accepts only modeled COM1 register accesses and a scalar ACPI shutdown word (`0x604`). The packed extension permits 2- and 4-byte writes only to COM1's transmit register with the divisor latch off; unsupported ports, directions, widths or counts are errors. It rejects any packed write that crosses a benchmark stage boundary with trailing bytes, checks every banner, prompt and reply byte, resets `idle_lsr_polls` / `eof_lsr_polls` on restore and stage transitions, guards `STDOUT_FILENO` against accidental pipe closure, and uses a bounded 5 s `poll()` EOF drain with `SIGKILL` cleanup on Linux spawn baselines so a hung child cannot block the harness. Normal boots and `--bench-user` retain the standard UART path. Boot measurements defer AlienFS replay, but the untimed witness mounts and exercises the filesystem.
- **Sampling and strict CPU pinning**: 1 untimed warmup pass followed by 31 rotated measurement rounds (`runs = 31`, `warmup = 1`) with nearest-rank `min_ns`, `median_ns`, `p95_ns`, `p99_ns`, `max_ns`, `mean_ns`, and raw `samples_ns`. The boot benchmark pins itself to CPUs `12` and `13` (`meta.cpu_set = [12, 13]`, `meta.cpu_set_fallback = false`) whenever both are in its allowed affinity mask. Otherwise, it pins to the two lowest allowed CPUs (`meta.cpu_set_fallback = true`, for example `[16, 17]` under `taskset -c 16-19`). The strict E2E suite runs under `taskset -c 12-15` (and fallback verification under `taskset -c 16-19`). Host metadata records the numeric kernel release (`meta.kernel`, stripped to `major.minor[.patch]`, for example `"Linux 6.16.1"`), CPU model (`meta.cpu_model`), pinned CPU set (`meta.pinned = true`, `meta.cpu_set`, `meta.cpu_set_fallback`, `meta.pin_skip_reason = null`), guest RAM size (`8388608`), and backing disk size (`131072` for combined cold+warm runs) with zero internal host paths.
- **Skip semantics**: If `/dev/kvm` is unavailable (see section 3), or fewer than two CPUs can be pinned, `kvm_boot` prints `[SKIP] ...`, writes no JSON file, and exits `77`. An optional unprivileged namespace arm can be downgraded to `"status": "skipped"` with a `"skip_reason"` only during the untimed warmup. A namespace failure in a measured round is a hard error (exit `1`), so collected samples are never silently dropped. Cold means a new VM and vCPU for each sample, not a cold host filesystem cache; the preformatted 131,072-byte backing file is reused. Normal boots replay AlienFS before the first prompt; `--blk-stall` also defers replay so it exercises the first explicit block request. The Linux comparisons start processes under an already-running kernel, not a Linux VM.

### Warm-VM reset (`--bench` and `--bench-warm`)

The warm benchmark keeps a separate single-vCPU VM for each checkpoint: PVH entry, immediately before the banner, and shell-ready. There is no in-kernel IRQ chip, LAPIC, or PIT. Timing excludes VM creation, memory registration, disk open, ELF validation, and checkpoint capture. The PVH baseline wipes all 8 MiB, reloads ELF and PVH data, and restores the initial device and CPU state. Both benchmarks validate the private RAM checkpoint and page-aligned hot RW slot, and reject short, out-of-range or nonzero-padding dirty bitmaps before a selective copy. There is no external snapshot file format. The standalone benchmark accepts two distinct unsigned decimal CPU indices with `--cpus A,B`; invalid or duplicate options return `2`.
- **Existing PVH baseline arms (retained fields and scopes)**:
  - `alienos_kvm_warm_banner` (`timing_scope: "reset-to-banner"`): warm PVH reset through exact `AlienOS x86-64 blk=ok\nos> `.
  - `alienos_kvm_warm_ps` (`timing_scope: "reset-to-ps"`): warm PVH reset through exact `ps active=0\nos> ` reply to a real `ps` command.
  - `alienos_kvm_warm_ps_delta` (`timing_scope: "banner-to-ps"`): `t_ps - t_banner` per sample.
- **Selective dirty-page warm-reset arms (schema `/1` extension)**:
  - `kernel.ld` splits hot file-backed `.data` + `.bss` into a 92 KiB `:data` `PT_LOAD` (link-time `ASSERT <= 96 KiB`) and cold `SHT_NOBITS` (`p_filesz == 0`) `.bss.cold` into a separate 488 KiB `:cold` `PT_LOAD`. Slot 0 covers only the 92 KiB hot file-backed RW segment and copies it in bulk without KVM dirty logging. Slots 1 and 2 span the lower and upper RAM ranges outside Slot 0 (including the 488 KiB `.bss.cold` segment in Slot 2), restoring only pages marked by `KVM_MEM_LOG_DIRTY_PAGES` or by userspace writes (tracked directly at VirtIO write sites in `kvm_boot_virtio.h` via `vblk_mark_dirty`, covering DMA read buffers, status bytes, and used-ring updates).
  - `alienos_kvm_warm_dirty_banner` (`timing_scope: "pre-banner-reset-to-banner"`): 31 positive samples measuring selective dirty-page restore to the pre-banner checkpoint followed by live execution through exact banner and prompt.
  - `alienos_kvm_warm_dirty_reset` (`timing_scope: "ready-reset"`): 31 positive samples measuring selective dirty-page restore to the shell-ready checkpoint (RAM, vCPU, MSRs, and devices).
  - `alienos_kvm_warm_dirty_ps` (`timing_scope: "ready-reset-to-ps"`): 31 positive samples measuring selective dirty-page restore to the shell-ready checkpoint plus live execution of a real `ps\n` command through exact `ps active=0\nos> `; every `alienos_kvm_warm_dirty_ps` sample strictly exceeds its corresponding `alienos_kvm_warm_dirty_reset` sample.
- **Out-of-band isolation witness (`meta.warm_witness = "ring0-ring3-alienfs-read-only"`)**:
  - Every measured round and warmup has a paired, untimed dirty/restore audit: 32 per checkpoint, 96 total. The timed restore checks four canary words before replay. The paired audit checks the full snapshot before the guest runs again, so auditing does not add I/O or hashing time to the latency samples.
  - The witness spawns a Ring-0 domain, sends a secret through IPC, starts the Ring-3 `kv-svc` ELF and runs the `mover-worker` ELF. It mounts AlienFS, confirms `warm-reset-probe` is absent, requires a real `kv-put` to fail on the read-only device, then checks the key is still absent. After restore, `ps`, `mem` and `elf-ps` must be clean, and both ELFs must run again.
  - Each logged slot gets a guest-only canary page and a different host-only canary page. Before restore, the VMM checks for all four words, the IPC secret and changed RAM. The paired audit requires an exact SHA-256 and byte-for-byte match of all 8 MiB against the immutable snapshot and checks the IPC secret is absent.
  - Each restore drains pending userspace I/O, restores CPU and device state through the shared [`kvm_boot_warm_cpu.h`](../examples/alien_os/boot_x64/kvm_boot_warm_cpu.h) replay module (shared by both `kvm_boot.c` and the standalone [`bench/alien_os/warm_kvm/warm_kvm_bench.c`](../bench/alien_os/warm_kvm/warm_kvm_bench.c) harness alongside the shared [`kvm_boot_elf.h`](../examples/alien_os/boot_x64/kvm_boot_elf.h) ELF64/PVH loader), and invalidates the old MMU context (with conditional `flat_sregs` flush skipped on flat32 PVH checkpoints where `CR0.PG == 0`). When strict pinning is active and the host advertises Invariant TSC (`CPUID 0x80000007:EDX[8]`) with a verified host/guest TSC match at capture, `warm_rewind_tsc` rewinds the vCPU TSC in a single `KVM_SET_DEVICE_ATTR` ioctl instead of three. Warm VMs enforce the KVM paravirtual CPUID mask and hide nested virtualization and the architectural PMU. A disposable vCPU probes candidate MSRs from `KVM_GET_MSR_INDEX_LIST`; checkpoint capture itself uses GET only. Hosts missing required syscall (including CSTAR), SYSENTER, EFER, PAT, APICBASE, TSC_AUX or MISC_ENABLE MSRs fail closed. Warm mode also requires KVM events, debug registers, XCRs, MP state, XSAVE (plus `KVM_GET_FPU`/`KVM_SET_FPU` for XMM0 verification) and direct vCPU TSC offset control; it does not silently discard those state groups. The audit deliberately changes and reads back `TSC_AUX`, `DR0`, `XMM0` (dirtied via the legacy FPU ABI independently of `KVM_SET_XSAVE`), and a two-second TSC offset before rewind, and poisons the MSR readback buffer (`~expected`) before `KVM_GET_MSRS` verification. The replay uses the offset attribute rather than a TSC MSR write, which KVM can coalesce; readback checks exact `XSAVE` state equality and allows only elapsed replay time plus a clock-skew allowance.
  - The VMM checks disk length and SHA-256 against the pre-run baseline after tenant writes are rejected. The E2E runner additionally compares the backing file byte for byte after the benchmark.
- **Schema `/1` warm metadata summary**:
  - `meta.warm_witness`: `"ring0-ring3-alienfs-read-only"`
  - `meta.warm_verified_rounds`: `96`
  - `meta.warm_dirty_slots`: `3`
  - `meta.warm_msr_count`: integer `>= 14`
  - `meta.warm_restored_pages_max`: integer strictly in `(0, 2048)`
- **Sampling and fork isolation**: Warm guest RAM and its snapshot are marked `MADV_DONTFORK` to keep them out of Linux readiness and hash fallback subprocesses. The selective arms resume after PVH and kernel initialization; the full wipe starts at PVH entry and reruns initialization. This is an end-to-end latency comparison between checkpoint points, not a matched measurement of page copying or a checkpoint facility for arbitrary guests.
- **Recorded numbers and uncommitted post-split / post-hardening local verification**: In the committed [`boot_results.json`](../examples/alien_os/boot_x64/boot_results.json) historical baseline capture (prior to the `.bss`/`.bss.cold` split and 1-ioctl `warm_rewind_tsc`, AMD EPYC Genoa nested KVM, boot pair `[12, 13]`, 31 runs per arm, 96 verified witness rounds across 3 checkpoints), `kvm_boot` selective restore took **203.5 µs** to the banner, **221.2 µs** to the first `ps` at shell-ready, and **78.3 µs** for ready reset alone (medians); the full-wipe PVH baseline took **761.5 µs** to the banner and **869.4 µs** to `ps`. An earlier pre-split uncommitted local check of the standalone [`bench/alien_os/warm_kvm/warm_kvm_bench.c`](../bench/alien_os/warm_kvm/warm_kvm_bench.c) harness on a different CPU pin/build measured `29.1-33.1 µs` for full-state reset-only (while [`bench/alien_os/warm_kvm/results.json`](../bench/alien_os/warm_kvm/results.json) retains an earlier pre-unification snapshot).
  - **Pre-hardening post-split local runs** (pinned to CPUs `16`/`16-17`, AMD EPYC Genoa nested KVM, 31 runs, 37/37 standalone and 96/96 integrated SHA-256 witnesses PASS, 0 leaks, before pre-copy bitmap/span validation and W16-1 hardening): standalone `warm_kvm_bench` full-state reset dropped from `34.6 µs` to **13.1-14.5 µs** (~2.5x faster, `-58%..-62%`), `warm_dirty_pre_banner_banner` measured **98.7 µs**, `warm_dirty_ready_ps` measured **132.9-144.0 µs** (vs `linux_posix_spawn` `178-192 µs`), and integrated `kvm_boot` ready reset dropped from `76.3 µs` to **53.6-56.1 µs** (`-26%..-30%`).
  - **Post-hardening local verification** (CPUs `16,17` after pre-copy bitmap/span validation, fail-closed port policy, and negotiated `packed_tx`; 31 runs, 37/37 standalone and 96/96 integrated witnesses PASS, 0 leaks): standalone `warm_kvm_bench` measured **13.5-14.3 µs** ready reset, **102.0-103.3 µs** pre-banner to banner, and **134.1-136.1 µs** ready reset to `ps` (vs `linux_posix_spawn` `190.3 µs`); integrated `kvm_boot` measured **52.6-53.1 µs** ready reset, **170.4-174.8 µs** pre-banner to banner, and **189.0 µs** ready reset to `ps`.
  - Neither `boot_results.json` nor `bench/alien_os/warm_kvm/results.json` was overwritten by those uncommitted local verification runs. The E2E suite validates the samples, metadata and witness, not a host-independent latency threshold.

### Ring-3 syscall and moved-page workloads (`--bench-user`)

One already booted, single-vCPU VM runs an untimed warmup pair and 31 measured pairs, reversing arm order every other round. `taskset -c 12-15` restricts the host process to CPUs 12 through 15; `--bench-user` checks the exact inherited mask without repinning. Where those CPUs are unavailable, `--bench-user-fallback` can pin to the lowest four allowed CPUs and reports the actual set and `cpu_set_fallback` in JSON. It still prefers 12 through 15 when all four are available. The disk is opened read-only. `CLOCK_MONOTONIC_RAW` measures from queuing each serial command to receiving its complete, exact reply and next prompt. Both workloads load and retire two ELF processes per command. The syscall arm runs 512 `SYS_YIELD` calls; the move arm transfers one 4 KiB page back and forth 512 times, checks and updates its marker in Ring 3, and yields after every move. Both arms include COM1 and ELF setup/teardown but exclude VM startup and halt. This is a workload comparison, not a measurement of the standalone `SYSCALL` or `SYS_MOVE_PAGE` instruction path.

The separate `--bench-user` invocation in the same strict E2E capture used the same kernel and launcher build as the boot arms, on CPUs 12 through 15 and with standard COM1. It measured these whole-command latencies:

| Workload (512 operations) | Median | p95 | p99 |
|---|---:|---:|---:|
| `elf-bench-sys` | 915.6 µs | 977.1 µs | 981.7 µs |
| `elf-bench-move` | 1,042.4 µs | 1,066.0 µs | 1,083.3 µs |

See `user_elf` in the [raw benchmark results](../examples/alien_os/boot_x64/boot_results.json) for those separate 62 samples.

---

## 7. End-to-End Verification

Run the full pure-Alien E2E suite. It validates the ELF64/PVH/Multiboot2 kernel headers, legacy golden transcripts, real Ring-3 ELF execution and hardware fault isolation, exact AlienFS bytes across cold reboots, and the available benchmark reports.

```bash
# Strict pinned E2E + benchmarks on CPUs 12-15 (preferred [12, 13] boot pair, [12..15] user set)
taskset -c 12-15 env PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln

# Portable fallback E2E + benchmarks on CPUs 16-19 ([16, 17] boot pair, [16..19] user set)
taskset -c 16-19 env PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln

# Explicit workdir and benchmark JSON output path
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln /tmp/alienos-boot /tmp/alienos-boot/boot_results.json

# Functional E2E only (skip benchmarks)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln --no-bench /tmp/alienos-boot

# Fail-closed CI gate (fails on any skip, including missing /dev/kvm or disabled benchmarks)
PATH="$PWD/build:$PATH" build/alien-run --lib-dir lib \
  tests/run_os_boot_test.aln --require-kvm /tmp/alienos-boot
```

The CLI accepts optional leading `--require-kvm` and `--no-bench` flags plus optional positional `WORKDIR` and `RESULTS_JSON`:

- When `WORKDIR` is omitted, a temporary working directory is created and removed on exit.
- When `RESULTS_JSON` is omitted, the combined cold and warm benchmark (`--bench`) writes `<WORKDIR>/boot_bench.json`. The suite first deletes any pre-existing boot report, preformats a fresh 131,072-byte `bench.img` using a normal scripted VM (`fs-put warm-reference initialized`, then `halt`), records the exact post-seed byte baseline, verifies report-alias rejection, validates reports from `--bench`, `--bench-boot --bench-warm`, and standalone `--bench-warm`, checks reason-specific disk guards (missing, 65,536-byte non-AlienFS, corrupt-superblock, and `warm-reset-probe`-populated disks), and requires the test-only launcher to reject six deliberate restore omissions (`slot1`, `slot2`, `host-bitmap`, `dr0`, `tsc`, `xsave`) plus unknown/repeated fault names with the expected diagnostics and no JSON output. It verifies `bench.img` is byte-identical afterward, and validates all `alien-os-kvm-boot-bench/1` fields, witness metadata, and sample ordering without hard-failing on host-dependent timing targets. The separate user report is `<WORKDIR>/user-bench.json`; strict affinity rejection is exercised in both reference and fallback runs, and the suite reports a skip if `taskset` or required CPUs are unavailable.
- A KVM exit `77` counts as a skip only when `/dev/kvm` is absent or cannot be opened read-write by the suite itself (and `--require-kvm` is not set). Under `--require-kvm`, every skip fails closed (only pre-UMIP host CPUs use `skip-host` on the UMIP-specific check).
- To skip only the benchmark stage during fast functional checks, pass `--no-bench` or set `ALIEN_OS_BOOT_NO_BENCH=1` (the suite prints an explicit `[SKIP]` line and reports `[PASS-WITH-SKIPS]`; incompatible with `--require-kvm`).

The scripted KVM verification covers:

1. **VM #1** (65,536-byte zeroed disk, 128 sectors): `uname`, `bootinfo` (`proto=pvh memmap=2 ram=8388608`), `spawn alpha`, `spawn beta`, `ps`, `send 0 1 ping`, `blk-write 3`, `blk-read 3`, oversized LBA `blk-read 999999` (`error: block I/O failed`) followed by recovery with `blk-write4k 8` and `blk-read4k 8`, capacity boundaries (`blk-read 127` succeeds, `blk-read 128` and `blk-write 128` fail, `blk-read4k 120` succeeds, `blk-read4k 121` and `blk-write4k 121` fail), `revoke 0` (`epoch=2`), inactive `send 0 1 stale` rejection, Ring-3 `#PF` fault isolation (`fault 1`), `mem` (`used=0 free=8`), slot reuse `spawn gamma` + `revoke 0` (`epoch=3`), Ring-3 `#GP` (`fault 0 gp`), Ring-3 `#UD` (`fault 0 ud`), final `mem`/`ps`, and `halt`.
2. **Disk bytes**: the suite then reads `disk.img` on the host and requires exactly 65,536 bytes, `hello-sector-3` at byte 1536, `hello-4k-block` at byte 4096, and zero everywhere else.
3. **VM #2** (cold reboot on the exact same disk file): empty `ps active=0`, clean `mem used=0 free=8`, persisted 512-byte sector 3 (`blk-read 3`), persisted 4096-byte block at sector 8 (`blk-read4k 8`), and `halt`.
4. **Regression VMs**, each with its exact stdout, exit status and `kvm_boot` diagnostic: `kfault pf` and `kfault df` (panic messages from IST1 and IST2, never a triple fault, exiting nonzero `1` by design when `kvm_boot` rejects the QEMU-only debug port `0xf4`), `--no-start-info` (`AlienOS: bad boot info`), `--blk-slot 3 --blk-legacy-used` (512-byte and 4 KiB I/O behind empty and decoy windows, with legacy `used.len`), `--blk-stall` (timeout, device reset, dead queue, clean shutdown), live fail-closed port probes (`0x80` OUT, `0x21` IN, read-only COM1 LSR `0x3fd` OUT, and unnegotiated 4-byte packed COM1 TX `0x3f8`), and interactive piped-stdin `COM1_MODE_INTERACTIVE` execution.

5. **Host-only guards**: verify order-independent stale-output and dangling-symlink removal (including `kernel-leaves.elf.map` and `user-leaves.elf.map`), independent `alien-ir-verify --strict-unpriv` checks on all four emitted `work/*.mir` dumps (`33/33` kernel + `3/3` user on x86-64 and AArch64) requiring the offset-0 raw-stdout `IR-VERIFY PASS (` format plus structural MIR parsing and canonical `.elf.map`/export wrapper parity, pristine `--check-mir` positive control plus missing-verifier (explicit and default empty-cwd), malformed fake-verifier, and kernel/user tampered MIR/map/export rejection, the hot/cold `PT_LOAD` split (`<= 96 KiB` file-backed `:data` + `SHT_NOBITS` `:cold`), **27 malformed-ELF rejections** in `kvm_boot` verified before `/dev/kvm` is opened (`--kvm-dev /nonexistent/...` exits `1`, never `77`, covering `W+X PT_LOAD`, executable `PT_GNU_STACK`, PA 0 alias, `filesz > memsz`, overlapping `PT_LOAD`, wide PVH entry `descsz != 4`, missing `PT_NOTE` padding, byte-disjoint same-page RX/RW W^X for both NOBITS and file-backed RW segments, missing `PF_R`, unsupported `p_flags`, non-power-of-two `p_align`, `p_offset`/`p_vaddr` `p_align` mismatch, subpage `p_align < 4 KiB`, non-identity `p_paddr != p_vaddr`, isolated PVH page and low/high/top witness-page overlaps, file/RAM range overflows, and `e_entry` vs PVH entry mismatch), pre-KVM `O_NONBLOCK` FIFO/regular-file guards on kernel/disk/script paths, `--kvm-dev` `EXIT_NO_KVM = 77` reporting, `--timeout` watchdog and strict CLI exit-2 parsing (including rejecting `--nosmap`/`--noumip` combined with benchmark flags), and `vmm_policy_test.c` shared I/O and warm-restore policy bounds. Both `kvm_boot.c` and standalone `bench/alien_os/warm_kvm/warm_kvm_bench.c` exercise ELF page W^X and shared I/O/restore policies, and the standalone benchmark also verifies report-alias rejection and the packed COM1 checkpoint boundary.
6. **User ELF and AlienFS**: verify all 32 exception descriptors, advertised CR4 protections (`SMEP`, `SMAP`, `UMIP`, `PCIDE`), live `--nosmap` and `--noumip` CPUID-masked negative controls, the live Ring-3 `AC`/`DF` flag-leak witness (`dirty_traps=3 flag_leaks=0`), and live Ring-3 UMIP `sgdt` -> `#GP` (`umip_vec=13`, when advertised) via `elf-arch` and `elf-rogue umip`; verify service availability across user faults (`kernel`, `sibling`, `wx`, `nx`, `divide`, `flags`) and moved-page ownership transitions. Compare exact disk bytes across clean replay, torn-write recovery and post-replay stalls. Reject bad magic, version, region start/count, invalid and boundary record lengths (`klen=33/255`, `vlen=257/65535`), noncanonical keys (`.`, `..`, `../outside`), corrupt committed data and holes without changing disk bytes.

---

## 8. Scope and Non-Goals

This is a single-vCPU cooperative demonstration with four process slots and synchronous polled I/O. Only the three embedded programs may run; there is no API to install arbitrary ELFs. A process that never returns to the kernel can starve its peers. The scheduler is not a preemptive resource-isolation boundary. The integer-only user ABI does not expose FPU/SIMD context, dynamic linking, or a general-purpose allocator. AlienFS is a fixed-size key-value log, not a POSIX filesystem, and its durability claim applies to the write-through KVM launcher; no external-hypervisor crash behavior is asserted. SMP, APIC/IRQ-driven devices, PCI enumeration, networking, filesystem compaction, and automated runs under external hypervisors are out of scope.
