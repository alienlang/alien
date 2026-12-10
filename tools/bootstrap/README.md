<p><img src="../../docs/assets/alien-logo.svg" alt="Alien logo" width="36"></p>

# Stage-0 Cold Bootstrap

**Alien** (Agent Language: Immutable, Effect-safe, Native) is 100% self-hosting (`Stage-2 == Stage-3` exact byte-for-byte fixed point) with zero `gcc`, zero `as`/`ld`, zero `libc`, and zero Python during normal compilation, linking, JIT execution, or testing. Compiled programs and the compiler need only the Linux kernel; the developer tooling (XAO cache, test runner) also assumes a POSIX shell with coreutils/findutils (`sh`, `find`, `stat`, `mkdir`, `touch`, `mktemp`, `timeout`, `sha256sum`, `realpath`, `id`, `getent`, plus the usual text utilities). Two stated exceptions: this one-time cold `make bootstrap` (it needs a C11 compiler + libm, see below) and `make verify` (`./bench/verify/run_verify.aln`), which needs only `lean` (zero `python3`) and fails closed without it.

This `tools/bootstrap/` directory exists **only** for cold first-time bootstrap on a brand-new Linux x86-64 machine where no native `build/alien-compiler` binary exists yet:

```bash
make bootstrap
```

`stage0_vm.c` (self-contained C11 bytecode VM + bootstrapper, libc-only) is compiled once into a temporary staging directory, runs `src/xa_compiler_all.aln` (100% vanilla Stage-0 Alien, including Wave 1 + Wave 2 typing syntax and `bytes-{byte,u32,u64,concat}` builtins) once to emit the native `Stage-1` ELF64 binary, then uses `Stage-1` natively to emit `Stage-2` and verify `Stage-2 == Stage-3` byte-for-byte. After Stage-1 is built, neither C nor Python is ever invoked again.

Additional `stage0_vm` CLI modes:
- `stage0_vm [--gc-stress] [--bootstrap-entry <fn>] --bootstrap <src/xa_compiler_all.aln> <out_bin>` (default Stage-1 entry `xa-compile-air-m4b-elf-packed`; also honors env `ALIEN_BOOTSTRAP_ENTRY=<fn>`).
- `stage0_vm [--gc-stress] --self-test` (runs the built-in VM core, macro, reader, and negative self-test suite).
