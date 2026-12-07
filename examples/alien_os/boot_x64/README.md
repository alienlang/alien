# AlienOS Bare-Metal x86-64 KVM Boot Image (`boot_x64`)

A freestanding, identity-linked x86-64 AlienOS kernel image (`alienos-x64.elf`), its standalone rootless Linux `/dev/kvm` launcher (`kvm_boot`), three embedded Ring-3 ELF64 programs (`kv-svc.elf`, `mover-worker.elf`, `rogue-fault.elf`), and the crash-safe persistent AlienFS key-value log. The full architecture, boot headers, shell protocol, benchmark methodology, and verification details are in [`docs/ALIEN-OS-BOOT.md`](../../../docs/ALIEN-OS-BOOT.md).

| File | Role |
|---|---|
| [`kernel_emit.aln`](kernel_emit.aln) | Expands and AIR-verifies the combined S1 Layer-0 (`phys_alloc_frame`, `phys_free_frame`, `boot_mint`, `boot_revoke`, `cap_check`, `boot_ipc`, `boot_pte_map`) and S2 VirtIO-MMIO block (`boot_blk_init`, `boot_blk_request`) Typed Alien-S leaves into `.alien.leaves` |
| [`boot_entry.S`](boot_entry.S), [`guest.c`](guest.c), [`kernel.ld`](kernel.ld) | Multiboot2 + Xen PVH (`XEN_ELFNOTE_PHYS32_ENTRY`) bootstrap, 4-level W^X page tables, IST1..IST5 exception stacks, COM1 serial shell, and 8-frame / 8-slot Layer-0 host glue |
| [`user_domain.c`](user_domain.c), [`user_entry.S`](user_entry.S), [`user_abi.h`](user_abi.h), [`user_program.c`](user_program.c), [`user_start.S`](user_start.S), [`user_images.S`](user_images.S), [`user.ld`](user.ld) | Bounded Ring-3 ELF64 loader, per-process CR3 address spaces, `SYSCALL`/`SYSRETQ` entry with CVE-2012-0217 return validation, `SYS_MOVE_PAGE` zero-copy transfer with `ERR_MOVED` tombstones, and the three embedded Ring-3 ELFs |
| [`alienfs.c`](alienfs.c), [`alienfs.h`](alienfs.h) | Crash-safe v1 persistent KV log (sectors 128..255) with 16 x 4 KiB batched journal replay (`os_block_read4k`) and a 16-entry IEEE CRC-32 nibble table (-35.5% eager-mount latency, 9.35 ms to 6.03 ms) |
| [`kvm_boot.c`](kvm_boot.c), [`kvm_boot_elf.h`](kvm_boot_elf.h), [`kvm_boot_warm_cpu.h`](kvm_boot_warm_cpu.h), [`kvm_boot_virtio.h`](kvm_boot_virtio.h), [`kvm_boot_warm.h`](kvm_boot_warm.h), [`kvm_boot_bench.h`](kvm_boot_bench.h), [`kvm_boot_user_bench.h`](kvm_boot_user_bench.h), [`boot_bench_protocol.h`](boot_bench_protocol.h), [`boot_probe.S`](boot_probe.S) | Rootless `/dev/kvm` VMM sharing the validated ELF64/PVH loader (`kvm_boot_elf.h`), full warm CPU/MSR/XSAVE/XCR/SREGS/DR0/TSC/XMM0 replay (`kvm_boot_warm_cpu.h`), and write-site VirtIO DMA dirty tracking (`kvm_boot_virtio.h`) with [`bench/alien_os/warm_kvm/warm_kvm_bench.c`](../../../bench/alien_os/warm_kvm/warm_kvm_bench.c) (96 verified warm witness rounds in committed `boot_results.json`; in an uncommitted 31-run, 37-round local verification run on AMD EPYC Genoa nested KVM, standalone full-state reset-only measured 29.1-33.1 us vs `kvm_boot` 78.3 us) |
| [`build_boot.aln`](build_boot.aln) | Pure-Alien build driver emitting `kv-svc.elf`, `mover-worker.elf`, `rogue-fault.elf`, `alienos-x64.elf`, `kvm_boot`, and `boot_probe` |
| [`boot_results.json`](boot_results.json) | Recorded pinned cold, warm-VM (203.5 us banner, 221.2 us `ps`, 78.3 us reset-only), and Ring-3 user-ELF benchmark samples |

```sh
# Build into a scratch directory and run the full pure-Alien E2E + benchmark suite
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
build/alien-run --lib-dir lib examples/alien_os/boot_x64/build_boot.aln "$WORK"
taskset -c 12-15 build/alien-run --lib-dir lib tests/run_os_boot_test.aln "$WORK"
```
