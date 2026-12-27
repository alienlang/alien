;; bench/perf_guard/coverage_manifest.sexp -- Regression coverage of every bench/<dir>/ directory.
;; Checked fail-closed by tools/scripts/check_perf_guard_coverage.aln. Entries are sorted by name.
;;   ("<suite>" catalog "<budget-key>" "<source>")      budgeted Perf-Guard workload built from <source>, a file under
;;                                                      bench/<suite>/; <id>_ matches an id prefix. No two suites may
;;                                                      share a workload or a source
;;   ("<suite>" history "<suite>")                      measured rows in bench/history/suites_summary.jsonl
;;   ("<suite>" stdlib-rollup)                          measured under per_suite in bench/stdlib_summary.json
;;   ("<suite>" hw-profile <tag> "<reason>" ["<xref>"]) needs hardware that hosted CPU runners lack
;;   ("<suite>" tracked-standalone reviewed-defer "<reason>")
;;                                                      no live binding yet
;; The last two kinds are closed to new suites. So are catalog sources outside bench/<suite>/: the engine,
;; tools/scripts/perf_guard/coverage.aln, holds the exact suite, budget key and source of each one.
;; A compile or size key guards compile cost and binary size only, not run time.

(perf-guard-coverage
  (version 1)
  (infra "history" "perf_guard" "verify")
  (suites
    ;; Compile cost and size only. Run times on Arm hardware are recorded by hand as aarch64_multicore history rows.
    ("aarch64" catalog "size.bench_a64_mc_acr_linux" "bench/aarch64/bench_mc_acr.aln")
    ("acr" catalog "runtime.acr_" "bench/perf_guard/actors.aln")
    ("alien_os" catalog "compile.app_os_fs_x64" "bench/alien_os/alienfs_bench.aln")
    ("alien_s" tracked-standalone reviewed-defer
      "Freestanding Alien-S leaves need a matched GCC, Clang and Rust harness; no catalog workload yet")
    ("ann" stdlib-rollup)
    ("arrow_ipc" stdlib-rollup)
    ("audio" tracked-standalone reviewed-defer
      "FLAC encode and decode; the rollup skips this result schema and no catalog workload runs it")
    ("audio_rt" catalog "compile.app_audio_opus_wasm32" "examples/audio_rt/studio/opus_audition_wasm.aln")
    ("autodiff" stdlib-rollup)
    ("automata" stdlib-rollup)
    ("awfy" catalog "runtime.awfy_" "bench/perf_guard/awfy/Queens.aln")
    ("bpe" stdlib-rollup)
    ("browser" catalog "runtime.dom_browser" "bench/perf_guard/browser_rt.aln")
    ("bzip2_xz" stdlib-rollup)
    ("crypto" catalog "runtime.hot_sha256" "bench/perf_guard/hot.aln")
    ("crypto_proto" tracked-standalone reviewed-defer
      "Argon2id, Noise XX and age; no results.json for the rollup and no catalog workload")
    ("datalog" stdlib-rollup)
    ("db" catalog "compile.app_aliendb_" "bench/db/bench_aliendb.aln")
    ("db_mobile" catalog "compile.app_dbm_" "lib/db_mobile/profile_core_native.aln")
    ("dsp" stdlib-rollup)
    ("dw" catalog "compile.app_dw_x64" "bench/dw/bench_dw.aln")
    ("ecc_qr" stdlib-rollup)
    ("embedded" tracked-standalone reviewed-defer
      "Freestanding kernels against Clang and Rust; no rollup entry and no catalog workload")
    ("games" catalog "compile.app_games_hyperion_wasm32" "examples/games/hyperion_3d/hyperion_3d_wasm.aln")
    ("gif_webp" catalog "compile.codec_gif_only_a64" "bench/perf_guard/codecs/gif_only.aln")
    ("graph_analytics" stdlib-rollup)
    ("graphnet" stdlib-rollup)
    ("h2_ws" stdlib-rollup)
    ("hash_sketch" stdlib-rollup)
    ("html5" stdlib-rollup)
    ("json_web" stdlib-rollup)
    ("jsonschema" stdlib-rollup)
    ("leaf_cabi" catalog "compile.leaf_cabi_" "bench/leaf_cabi/kernels.aln")
    ("linalg_fft" stdlib-rollup)
    ("media" catalog "runtime.dom_jpeg" "bench/perf_guard/domain.aln")
    ("ml" hw-profile requires-gpu
      "Most suites need CUDA GPUs; the CPU retrieval demo is guarded in the catalog" "catalog:compile.app_ml_retrieval_")
    ("ml_mobile" catalog "compile.app_ml_mobile_x64" "lib/ml_mobile/kernels_q8.aln")
    ("multicore" history "multicore")
    ("netarch" stdlib-rollup)
    ("os_net" catalog "compile.app_os_net_" "bench/os_net/baselines/alien_os_net_bench_bin.aln")
    ("otel" tracked-standalone reviewed-defer
      "OpenTelemetry suite; the rollup skips this result schema and no catalog workload runs it")
    ("parquet" stdlib-rollup)
    ("pathfind" stdlib-rollup)
    ("pdf" tracked-standalone reviewed-defer
      "PDF writer and reader; the rollup skips this result schema and no catalog workload runs it")
    ("peg" stdlib-rollup)
    ("pgo" tracked-standalone reviewed-defer
      "Profile-guided build probe run by bench/pgo_bench_runner.aln; the rollup skips this schema")
    ("playground" catalog "size.app_alienpic_backend_wasm32" "examples/alienpic/playground/backend_wasm.aln")
    ("query" stdlib-rollup)
    ("raft" stdlib-rollup)
    ("raster" stdlib-rollup)
    ("rattle" history "rattle")
    ("regcsv" stdlib-rollup)
    ("rope_crdt" stdlib-rollup)
    ("scicomp" catalog "runtime.dom_scicomp" "bench/perf_guard/scicomp.aln")
    ("search" tracked-standalone reviewed-defer
      "BM25 and HNSW search; the rollup skips this result schema and no catalog workload runs it")
    ("stats_ml" stdlib-rollup)
    ("symbolic_lisp" catalog "compile.symbolic_lisp_" "bench/symbolic_lisp/symbolic_lisp.aln")
    ("textfmt" stdlib-rollup)
    ("textidx" stdlib-rollup)
    ("touch" catalog "compile.app_alienpic_touch_" "examples/alienpic/mvc/touch_app.aln")
    ("tsdb" stdlib-rollup)
    ("u64" stdlib-rollup)
    ("vision" stdlib-rollup)
    ("wasm" stdlib-rollup)
    ("web" catalog "compile.app_web_starter_" "examples/web/starter_api.aln")
    ("win64" history "win64")
    ("wire" stdlib-rollup)
    ("x509" tracked-standalone reviewed-defer
      "CA bundle parse and chain verification; no results.json for the rollup and no catalog workload")
    ("xlang" stdlib-rollup)
    ("xlsx" stdlib-rollup)
    ("zstd" stdlib-rollup)))
