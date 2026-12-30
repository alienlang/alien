# Touch test ABI

`tests/touch/abi_objs.aln` builds all native test adapters. Call
`objects(modes, target, directory)` from a runner; the parent directory must
exist. Each call creates a private child. A failed build removes that child;
the caller owns parent cleanup and separately links the engine and driver.
The builder finds the repository root at or above the current folder and uses
absolute paths, so a suite may start in any folder of the repository.
`objects-opt` selects `-O2` or `-Os`. `sha256-objects` serves tagged drivers that
already link the codec and provide their own slots. `cli-main` returns the
object paths as JSON.

Modes are `release`, `aot-only`, `wasm-aot-only`, `ios`, `pthread`, `posix`,
`anim`, `only-anim`, `phase0`, `counter-aot`, `oracle-aot`, `oracle-ambc` and
`vtables`. Indexed profiles require ordered `vtable:MODULE` operands;
`counter-vtable:SYMBOL` overrides the counter symbol, not its index.
Empty modes select hosted development. `only-anim` requires `anim` and admits
no other modes. Phase 0 admits only its build flags, `posix` and `anim`.
Duplicates and ignored options are errors. Hosted profiles support Linux and
Apple LP64. `wasm-aot-only` selects native exclusions, not a hosted Wasm link.

Phase 0 selects current shipped leaves by their parsed `call-leaf` dependencies,
uses the normative property ranges and returns its codec dependencies.
Records come from `ext/touch/core/am_layouts.als`; profile tables come from
`touch.proto_ids`. The development HMAC adapter uses the shipped SHA-256 leaf
with test-only scratch. Release omits HMAC. Address lookups and vtable order
retain the callers' ABI.

`test_ports.aln SCRATCH CLANG` checks independent Phase 0 contracts, Memcheck,
floating-point ASan/UBSan controls, AArch64 QEMU and isolated faults.
On a host that is not x86-64 Linux, or without one of its tools, it builds
nothing, prints `[SKIP]` with the reason and ends with 77.
`test_modes.aln` checks refusals, exclusions and failed-build cleanup.
The core and iOS suites also run direct helper tables. Live header facts check
types, constants, layouts and build exclusions. These checks replace the old-C
comparison without requiring Git history; existing historical VM checks skip
when their pinned revision is unavailable. Sizes, offsets, types and enumerators
come from `llvm-dwarfdump`. Without it they print `[SKIP]`, and macros, declared
names and the compile of every header are still checked; with
`ALIEN_REQUIRE_HOST_COMPILERS=1`, as in CI, its absence is a failure.

Alien-S objects are not ASan/UBSan-instrumented. Memcheck checks their accesses;
Phase 0's intentional fork traps prevent its full leak-check leg. Animation
retains full leak checking. Apple checks on Linux compile objects, not devices.
