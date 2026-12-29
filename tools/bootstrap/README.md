<p><img src="../../docs/assets/alien-logo.svg" alt="Alien logo" width="36"></p>

# Stage-0 Cold Bootstrap

**Alien** (Agent Language: Immutable, Effect-safe, Native) is 100% self-hosting (`Stage-2 == Stage-3` exact byte-for-byte fixed point) with zero `gcc`, zero `as`/`ld`, zero `libc`, and zero Python during normal compilation, linking, JIT execution, or testing. Compiled programs and the compiler need only the Linux kernel; the developer tooling (XAO cache, test runner) also assumes a POSIX shell with coreutils/findutils (`sh`, `find`, `stat`, `mkdir`, `touch`, `mktemp`, `timeout`, `sha256sum`, `realpath`, `id`, `getent`, plus the usual text utilities). Two stated exceptions: this one-time cold `make bootstrap` (it needs a C11 compiler + libm, see below) and `make verify` (`./bench/verify/run_verify.aln`), which needs only `lean` (zero `python3`) and fails closed without it.

This `tools/bootstrap/` directory exists **only** for cold first-time bootstrap on a brand-new Linux x86-64 machine where no native `build/alien-compiler` binary exists yet:

```bash
make bootstrap
```

`stage0_vm.c` (self-contained C11 bytecode VM + bootstrapper, libc-only) is compiled once into a temporary staging directory, runs `build/xa_compiler_all.aln` (100% vanilla Stage-0 Alien, including Wave 1 + Wave 2 typing syntax and `bytes-{byte,u32,u64,concat}` builtins) once to emit a fast native `Stage-1` ELF64 seed (`--no-typecheck` on Stage-1 only, with copy-on-write `fork()` parallel `pmap`/`pmap-vec` workers), then uses native `Stage-1` to compile the full typechecked `Stage-2` and verify `Stage-2 == Stage-3` byte-for-byte. Passing `--verify-stage1` (or `ALIEN_VERIFY_STAGE1=1`, or `make stage0-verify`) also runs full typechecking during Stage-1 and verifies `Stage-1 == Stage-2 == Stage-3` byte-for-byte. On macOS arm64 (`Darwin`), `make bootstrap` uses standalone runner mode to emit a Mach-O object (`xa-compile-air-obj-opts`) linked with Apple `clang` rather than the Linux ELF `--bootstrap`/`--verify-stage1` path. After Stage-1 is built, neither C nor Python is ever invoked again.

Additional `stage0_vm` CLI modes and precedence:
- `stage0_vm [--gc-stress] [--verify-stage1] [--jobs N|auto] [--bootstrap-entry <fn>] --bootstrap <build/xa_compiler_all.aln> <out_bin>` (default Stage-1 entry `xa-compile-air-m4b-elf-packed`, default jobs `auto` bounded by CPU affinity, a host-RAM heuristic of ~512 MiB per worker, and 64; automatic sizing is a host-RAM heuristic rather than an enforced memory limit, so set `ALIEN_STAGE0_JOBS` explicitly on memory-constrained runners; CLI flags override env vars `ALIEN_BOOTSTRAP_ENTRY=<fn>`, `ALIEN_VERIFY_STAGE1=1`, and `ALIEN_STAGE0_JOBS=N|auto`; in Stage-0 `i64-vec-make` caps vector length at 67,108,864 elements).
- `stage0_vm [--gc-stress] --self-test` (runs the VM core and macro programs `tests/stage0/stage0_selftest_{core,macros}.aln`, so start it from the repo root, then the built-in reader, codec, parallel `pmap`, and negative self-test suite).
- `stage0_vm [--gc-stress] [--jobs N|auto] <file.aln> [expr] [-- args...]` (standalone runner mode; defaults to serial `1` job unless `--jobs` or `ALIEN_STAGE0_JOBS` is set, with `--jobs` taking precedence).
