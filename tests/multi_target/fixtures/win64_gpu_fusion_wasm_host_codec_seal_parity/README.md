Win64 vs Linux parity fixtures for ml.gpu_mods.verify_fusion_laws,
surface.alien_h_wasm, db_mobile.host_codec_native and db_mobile.profile_seal.

The four files are standalone verification/FFI entrypoints with no
(module ...) wrapper, so they cannot be imported. The suite regenerates
combined programs at run time from the current lib sources plus the
driver tails beside this file (fusion_tail.aln, wasm_tail.aln,
host_tail.aln, seal_tail.aln), so a mutated lib source always changes the
compiled program. The (law ...) forms in verify_fusion_laws are verifier
only and are stripped from the generated program; the (export-c ...)
forms in the three FFI entrypoints require --out-obj and are also
stripped, since the harness builds executables with --bin; every
(def ...) is kept byte identical.

Each driver tail calls the same shared strict row checker module
(tests/multi_target/row_check.aln): every row prints "label = got", a
wrong value, a duplicate label, a missing label, an unknown label and
a reordered label each print to stderr and fail the program. The rows
count line always prints; only a fully correct run prints "complete".
