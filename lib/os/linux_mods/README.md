# Static AArch64 Linux roles

At a Glance

- An ordinary GC-managed Alien program can become a static AArch64 Linux executable with no libc and no system linker.
- Its heap comes from real kernel mappings, so it isn't confined to a fixture pool. The live test keeps a 48 MiB buffer live while it churns lists and strings.
- The same objects can serve as a system service or PID 1. QEMU user mode proves the process boundary, while a kernel boot is still needed before anyone claims PID 1 in practice.

## The pieces

- `linux_pal_a64.als` implements the compiler's closed 13-symbol AlienOS platform layer with raw Linux syscalls in Typed Alien-S.
- `linux_start_a64.aln` emits `_start`, which saves the kernel stack, initializes the runtime, calls the role, cleans up, and leaves through `exit_group`.
- `elf_link_static.aln` links any list of ELF64 objects into a W^X `ET_EXEC` image. Its implementation lives in `elf_link_static_core.aln`, and the unikernel linker entry point shares it with different layout defaults.

## Writing a role

A role is ordinary Pure Alien apart from its entry point, which must use `:on-error 1`. Without that option, the export boundary would report an uncaught error as success.

```lisp
(def role-main () -> i64 !io
  (print "ready")
  0)

(export-c "alien_role_main" role-main () -> i64 :on-error 1)
```

Return a value from 0 through 255. `_start` preserves it exactly, and it turns anything outside that range into 1 rather than letting the kernel wrap it. Startup failures use 124 through 126, while a successful role can still return 123 or 122 when cleanup fails.

The PAL also exposes `alienos_linux_argc`, `alienos_linux_argv`, and `alienos_linux_envp` for code that needs the kernel vectors through `extern-c`. One process has one Alien thread. Fork and exec remain available through syscall leaves, but a role shouldn't clone another thread and then call GC-managed code from it.

## Building one

Compile the role and the PAL, generate the entry object, and then link everything, including any separate Typed Alien-S syscall objects.

```sh
build/alien --alien-s --target aarch64-linux --allow-syscall --allow-static-mut \
  -O2 --verify-ir --emit-leaf-sigs --file lib/os/linux_mods/linux_pal_a64.als --out-obj linux_pal_a64.o
build/alien --lib-dir lib --target aarch64-alienos --lib -O2 --verify-ir \
  --file role.aln --out-obj role.o
build/alien-run --lib-dir lib lib/os/linux_mods/linux_start_a64.aln linux_start_a64.o
build/alien-run --lib-dir lib lib/os/linux_mods/elf_link_static.aln \
  --entry _start --out role linux_start_a64.o linux_pal_a64.o role.o
```

The linker puts text at 4 MiB and places rodata and data directly after the preceding segment. It aligns segments to 64 KiB by default, because the same image then works on kernels with 4 KiB, 16 KiB, or 64 KiB pages. A fixed-memory guest can pass `--page-size`, `--text-va`, `--rodata-va`, `--data-va`, and `--no-gnu-stack` instead. Omit `--rodata-va` or `--data-va` to auto-place that segment; an explicit address (even 0) must be nonzero, page aligned, and below 2^64, exactly like `--text-va`.

## What the image contains

- Text is RX, rodata is R, and data plus bss is RW. Page zero stays unmapped.
- `PT_GNU_STACK` tells Linux that the stack isn't executable.
- There is no `PT_INTERP`, no `PT_DYNAMIC`, and no unresolved symbol. The PAL refuses to grant execute permission through `mprotect`, so the heap can't become code through that route either.
- Allocated `PROGBITS` and `NOBITS` sections link, including read-only `.eh_frame` and its relocations. The linker rejects allocated `NOTE` sections and initializer and finalizer sections such as `.init_array`, `.fini_array`, `.ctors`, and `.dtors`.
- There is no thread-local storage. The linker skips an empty `NOBITS` `.tbss` (an `abi_thunks` object that requests no thread-local storage emits one) while refusing any symbol defined in it except its own local section symbol, any `RELA` section targeting it, and any relocation using its section symbol when the relocated target section is allocated; every other allocated TLS or compressed section is rejected.
- A `getrandom` failure during runtime initialization exits 124.

The PAL tracks up to 4,096 simultaneous mapping intervals. It reports allocation failure before mapping if the table is full, so 5,000 live 4 KiB `ffi-alloc-buf` buffers hit OOM rather than mapping past the limit. Each `munmap` scans the dense table linearly for every overlapping interval, so holding 4,000 intervals makes each free cost about 15 us per pair versus about 2 us with the table empty. A sub-page tail or front trim retains any page that still holds live bytes, a whole-interval free releases that page along with any kernel padding, and a middle split frees the interior whole pages and keeps both survivors tracked. `alienos_pal_munmap` returns `-22` with no table or syscall mutation when the interior hole covers no whole kernel page, when the range starts inside one tracked mapping and extends into another, or when the range starts in an already-unmapped prefix. The caller can probe with an aligned interior page or a whole-range free to recover after such a rejection.

The end-to-end test is `tests/os/run_os_linux_a64_static_test.aln`. It audits the ELF bytes, checks them again with `readelf`, runs the success, uncaught-error, out-of-range-result, deep-recursion, PAL-probe, EINTR-retry, and huge-vector paths under `qemu-aarch64`, and checks host-side linker rejection cases. It also tests synthetic 4, 16, and 64 KiB pages, startup stacks without `AT_EXECFN`, and injected `getrandom` responses.
