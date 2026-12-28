Win64 vs Linux parity fixtures for ml.gpu_mods.verify_infer,
ml.gpu_mods.verify_paged_kv, touch.am_jni_leaf_s and db_mobile.adm_jni_leaf_s.

The two ml.gpu_mods files are standalone verification modules with no
(module ...) wrapper, so they cannot be imported. The suite regenerates
combined programs at run time from the current lib sources plus the
driver tails beside this file (v_infer_tail.aln, v_paged_tail.aln), so a
mutated lib source always changes the compiled program. The single
(law ...) form in verify_infer is verifier only and is stripped from
the generated program; every (def ...) is kept byte identical.

The two *_leaf_s files are Typed Alien-S zero-GC leaves. The suite
compiles each directly from lib/ with --alien-s --verify-ir and links
the object against the extern-c drivers am.aln and adm.aln beside this
file, on Linux with cc and on Win64 with lld-link, then compares the
full transcripts byte for byte.

All four drivers share the strict row checker module jni_rows.aln in this
directory (imported as jni_rows) instead of each inlining its own copy:
every row prints "label = got", a wrong value, a duplicate label, a
missing label, an unknown label and a label order mismatch each print
to stderr and fail the program, and only a fully correct run prints the
rows count line and "complete".
