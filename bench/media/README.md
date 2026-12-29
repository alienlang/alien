# Mobile Media Benchmark and Oracle Job

The Wave 1 harness of the [mobile media design](../../docs/designs/media/alien-mobile-media-design.md#102-waves):

- pinned C reference arms and the frozen W1 scored set;
- the differential oracle job with its divergence manifest;
- the fault tests of Section 9.1.

Results live in [`results.json`](results.json). The cards and the `BENCH:MEDIA` block of [`docs/benchmarks.md`](../../docs/benchmarks.md#mobile-media-codecs-png-webp_lossless-vs-libpng-1659-wuffs--libwebp-160) are generated from it.

## Scored set (W1, frozen)

- **PNG decode (Alien, libpng, Wuffs):** 8 rows.
  - `photo1080_rgb8`, `photo1080_rgb8_adam7`, `photo12mp_rgb8`, `gray1080_g8`.
  - `sticker1024_rgba8`, `ui840_rgba8`, `ui840_rgb8`, `ui840_pal8`.
- **PNG encode (Alien, libpng):** 4 rows from the raw photo, sticker, UI, and gray rasters, zlib level 6 with adaptive filters.
- **VP8L decode (Alien, libwebp):** 3 rows: `photo1080_ll`, `sticker1024_ll`, `ui840_ll`.
- **VP8L encode (Alien, libwebp presets 0 and 6, each with `exact = 1`):** 3 rows from the raw photo, sticker, and UI rasters.
- **VP8 lossy decode (Alien, libwebp):** 1 row (`photo1080_q75`), promoted into the 23-row scored set with 0-diff YUV + RGBA parity.
- **JPEG decode & encode (Alien, libjpeg-turbo 3.1.0 AVX2 & portable C):** 4 rows (`photo1080_q75`, `photo12mp_prog_q85`, `photo_1920x1080_q75`, `gray_1920x1080_q75`).
- **Latest 23-row headline (`results.json`, 5 rotated rounds):** `23/23` strict `#1` across every primary and secondary arm (**1.42x** matched-arm geomean vs the fastest rival: **1.88x** `libpng 1.6.59`, **1.45x** `libwebp 1.6.0`, **1.23x** `libjpeg-turbo 3.1.0` AVX2, and **1.43x** `Wuffs`).
- **Latest camera stages (`results.json`, 5 rotated rounds vs `libyuv` `71532fd`, `5/5` strict `#1`, `1.24x` geomean; combined `28/28` `#1`):** `nv21-rgba` **`0.376 ms`** reused vs `libyuv` `0.393 ms` (**1.05x**) and **`0.374 ms`** fresh vs `0.508 ms` (**1.36x**); `bilinear-720p` **`0.408 ms`** fresh vs `0.602 ms` (**1.47x**) / reused `0.533 ms` (**1.31x**); `box-480x270` **`0.204 ms`** fresh vs `0.237 ms` (**1.16x**) / reused `0.223 ms` (**1.09x**); `rgba-gray` **`0.166 ms`** fresh vs `0.200 ms` (**1.20x**, matching reused `0.166 ms`); end-to-end 1080p NV21 to 720p graded RGBA8 **`19.60 ms`** (1 core) / **`10.38 ms`** (4 cores).
- **Platforms:** the W1 rows are x86-64 only.
  - The AArch64 NEON baselines come in the second part of W1; Section 10.2 allows two parts without AArch64 hardware.
  - With runtime request R6 on main, all 16 wasm32 codec cells build; the media test runner records each as `[BUILT]`.
  - Before R6 they were recorded as blocked (`unsupported on wasm32: syscall prlimit64`).
  - W1 makes no wasm32 codec claim: the wave that claims wasm32 adds the modules to the allowlist with their parity checks.
- **Fixtures:** generated from repository files at the pinned commit `e3913f7c2`, into a fresh directory each run.
  - [`gen_fixtures.aln`](gen_fixtures.aln) and `media_arms.aln prep` write them.
  - They are checked against [`fixtures.manifest`](fixtures.manifest) before timing.

## Reference rows

- The design's reference-only rows are timed for the record in `reference_rows`, outside every gate and aggregate.
  - They stay reference-only until their Alien implementations and oracles exist.
  - VP8 lossy decode: `photo1080_q75.webp`, libwebp only, until W8.
  - The camera stages against libyuv, until W5: NV21 to RGBA, bilinear 1080p to 720p, box 1080p to 480x270, and RGBA to gray.
  - Each camera stage runs with a reused destination and with a fresh allocation.
- libyuv is pinned by git commit `71532fd` (`LIBYUV_VERSION` 1990), checked out and verified by commit id.
  - Its archive endpoint returned different bytes on different fetches, so no archive digest can pin it.
  - Its tracked source files are pinned by SHA-256 instead: the canonical digest of their sorted "path sha256" lines.
  - It is built as CMake Release under the same controlled environment, and its stamp records the whole configure line.
  - [`yuv_arm.aln`](yuv_arm.aln) is the arm, with the timed stages in [`c/yuv_arm.c`](c/yuv_arm.c).
- The same arm writes the libyuv C-path golden data of design Section 9.5, which the oracle job regenerates and compares.
  - The data: `tests/data/media/yuv_golden.manifest` and `nv21_64x48.yuv`.

## Reproduction

Run from the repository root. It needs curl, CMake, git, nm, objcopy, taskset, and a C compiler.

- `ALIEN_MEDIA_SAN_CC` names a sanitizer-capable compiler when the default one cannot link AddressSanitizer.
- `ALIEN_MEDIA_DEPS_DIR` reuses a dependency directory.
- `--oracles --prebuilt-only` exits 3 with `MEDIA_ORACLES_UNAVAILABLE <reason>` when a tool or prebuilt artifact is missing.
- The media test runner reports that outcome as a skip; any other failure, such as a corrupt artifact, fails.

```bash
bench/media/run.aln /tmp/media_bench 3 41                 # oracle job, then 3 rotated rounds pinned to CPU 41
bench/media/run.aln --oracles /tmp/media_bench            # the oracle evidence job only
bench/media/run.aln --oracles --prebuilt-only /tmp/x      # the same against ALIEN_MEDIA_DEPS_DIR, never fetching
bench/media/gen_charts.aln                                # cards and BENCH:MEDIA block from results.json
bench/media/run.aln --self-test                           # offline parser checks (run by the media test runner)
```

- **Sources:** zlib 1.3.1, libpng 1.6.59, libwebp 1.6.0, and Wuffs 0.4.0-alpha.12, downloaded once at pinned tags.
  - Each is verified by SHA-256 and never vendored.
  - libwebp's `src/utils/utils.c` gets the reviewed allocation-signal patch; its digest is in `results.json`.
  - An `nm` audit on every run checks that only the patched `utils.c.o` allocates (libsharpyuv is the documented exception).
- **libwebp builds:** plain, sanitized (ASan + UBSan), and fault-test.
  - Plain: `WEBP_MAX_ALLOCABLE_MEMORY` is 1,320,000,000, so no image within the raster limits is refused.
  - The largest single allocation of an in-limit image is its Huffman tables: 1,311,768,576 bytes for 65,536 groups with an 11-bit cache.
  - That is a 1024x1024 image with one group per 4x4 tile.
  - Sanitized: the same cap, below ASan's 1,400 MiB `max_allocation_size_mb`.
  - Fault-test: a 1 MiB cap.
- **Oracle first:** the timed run starts only after the oracle job passes in the same scratch directory.
- **Parity:** with both the plain and the sanitized C arms:
  - Every scored decode is compared byte for byte, with its geometry, across arms.
  - Every scored encode is decoded by the other library and compared with the original raster.
  - Each row runs in a fresh directory of its own.
  - Each arm's output file is deleted before the arm runs and must exist after it, so no earlier output can stand in for it.
- **Timing:** rounds rotate the arm order on a CPU whose pinning is verified.
  - Without `taskset` the run is unpinned and never publishable.
  - Each arm runs one untimed warm-up, then records raw samples at the decode boundary of design Section 9.3.
  - Encoders include their input adapters.
  - Each arm reports the median of its round medians, their range, the sample range and count, and the CV.
  - Each arm also records its sample count per round, and every round must have the row's configured count.
  - Each row records the 1-minute load of every round.
  - The C arms have a new timing baseline from the next regeneration on, because their drivers moved to Alien.
    - The timed loops and library calls stay in C, and the driver allocates no result record before the first clock call.
    - Their machine code is not identical: Clang changed the timed PNG and JPEG encode helpers' layout, and the libyuv arm gained one instruction between its clock calls under Clang 21.
    - Measured per-repetition instruction counts moved by at most 0.026% (codecs within 0.0043%, camera stages within 0.026%), and a process now takes about 14 more minor faults because the driver runtime is resident.
    - Old and new C samples therefore aren't interchangeable. The next regeneration is the first comparable set.
  - **Outputs:** an arm never unlinks a destination path on failure, because the path may be the caller's symlink or an earlier file.
    - A failed run exits nonzero and leaves whatever it wrote, so the runner's fresh-directory rule above is what keeps stale outputs out of a comparison.
- **Phase timing (PNG decode rows):** raw samples of the whole decode, the inflate and reconstruction stages, and the whole-file CRC.
  - The CRC is a diagnostic only.
  - The composition check runs first; the whole decode and the inflate are timed with no stage output retained.
  - The reconstruction reads one inflated stream prepared for it alone.
  - Each phase records its median, sample range, and 2% of its median.
  - Noise rule (nanoseconds): a later change counts only past max(2% of the reference median, the larger sample range).
- **Provenance:** every run rebuilds the Alien arm and the C arms from the current tree.
  - Each pinned archive is checked against its digest on every run.
  - Each extracted source tree is checked against the digest recorded at extraction, and the patch identity it carries.
  - Each built archive is checked against the digest recorded at build time.
  - Each stamp binds the compiler version and digest, the flavor's whole recipe (every CMake option and cap), and the `utils.c` digest.
  - Each stamp also binds the digest of the installed header tree.
  - Every CMake step runs under `env -i` with a fixed PATH, so no inherited CFLAGS or CMAKE_TOOLCHAIN_FILE reaches it.
  - The sanitized archives must carry AddressSanitizer instrumentation, and the plain and fault archives must not.
  - The libyuv checkout must be at its pinned commit with no local changes.
  - `--prebuilt-only` never fetches, clones, or builds.
- **Results binding:** `results.json` records the commit and the library and bench trees.
  - It records whether the source tree was dirty; a dirty tree is never publishable.
  - It records the SHA-256 of every arm, oracle, classifier, generator, and fault-test binary the job executed.
  - The one exception is the throwaway sanitizer probe that checks whether a compiler links AddressSanitizer.
  - `source` names the trees of the timed rows, and of every oracle group without a `lib_tree` of its own.
- **Refreshed groups:** a presubmit mutant group may be rerun apart from the timed rows, today `png-mutants`.
  - Only that group's records and tallies are replaced; the timed rows and their `source` stay as measured.
  - The `png-mutants` refresh replaced 15 of 2,000 inputs. Alien and libpng gave each replacement the same outcome as its predecessor.
  - Wuffs rejects 10 replacements whose predecessors it accepted. These are different streams, not a change in behavior on the same inputs.
    - Compared: 81, down from 86.
    - Split: 174, up from 164.
    - Excluded by layout: 189, down from 190.
    - Excluded by tRNS: 28, down from 32.
  - The group names the library tree it ran as its own `lib_tree`.
  - `gen_charts.aln` pins that tree beside the group's set and outcome digests; re-pin all three together.
  - The recorded binary digests, stamps, and telemetry describe the original job, not the refresh run.
- **Process caps:** every oracle, parity, fault, diagnostic, and fixture-generation subprocess runs under a timeout and a memory cap.
  - The diagnostics include the VP8L header inspection (only on a file libwebp decoded under the limits) and the libyuv golden run.
  - Plain processes get a virtual-memory cap; the run fails if it cannot be installed.
  - Sanitized processes get ASan's `hard_rss_limit_mb` (4096).
  - A cap kill or timeout fails the job.
- **Sanitized bound:** about 2.8 GiB, recorded component by component in `oracle.process_caps.sanitized_bound_mib`.
  - Two input copies, the zlib facts, decoder state, and ASan's shadow and quarantine.
  - The largest track: Wuffs, with a 1 GiB raster and its work buffer.
  - libpng keeps at most 64 cached chunks of at most 8 MiB (512 MiB) beside its raster.
  - libwebp's largest, about 1.3 GiB of Huffman tables with its ARGB cache and output, is smaller.
- **Publication:** publishable only with all of:
  - verified pinning and a clean source tree;
  - every round's load below 10% of the online CPUs, read from `/sys/devices/system/cpu/online` (unreadable means exploratory);
  - every CV below 3%.
  - Otherwise the cards say exploratory and list every failed condition.
- **Results validator:** `gen_charts.aln` derives the publication status from the recorded data and rejects contradicting evidence.
  - `--validate <file>` checks a results file alone; the media test runner rejects 33 tampered copies, each for its
    named reason.
  - A contradicting publishable flag, missing parity records, or short sample vectors fail.
  - Every group record must follow its kind's schema and carry only valid track outcomes (never a harness outcome).
  - Its class must be declared for its codec, and its Alien and reference outcomes must be the class's.
  - Its Wuffs comparison label must fit the libpng and Wuffs outcomes, and the Wuffs tally must count the labels.
  - Its warning counts must sum.
  - Each fixture record must equal its manifest row.
  - Scored and acceptance inputs must be both-accept, accepted by every libpng track, and compared by Wuffs.
  - Each group's input digests must be exactly its inputs: the manifests' fixture, scored, acceptance, and report-only digests, once each.
  - Each mutant group must hold the frozen mutant set, with Alien's frozen per-input outcomes and acceptance count.
  - A group `lib_tree` must be a nonzero 40-digit lowercase hex tree id, and `png-mutants` must name its pinned tree.
  - The media test runner checks those frozen mutant facts against the suites offline, through `gen_charts.aln --mutant-sets`.
  - The telemetry must name exactly the expected inputs, with real measurements.
  - The sources and artifact names must be exactly the pinned ones.
  - The toolchain, arm settings, and source binding must be complete, with one `source` for the oracle job and the timed
    rows (a refreshed group's `lib_tree` aside).
  - The recorded libwebp cap, patch digest, sanitizer compiler, and flags must agree with the stamps, and the process caps must add up.
  - The fault-test lines, VP8L fixture flags, and audit and golden-check results must be the job's outputs.
  - The phase statistics must recompute from their samples, and encoder sizes must equal the parity pass's.
  - Report-only and reference rows must carry their own group and input.
  - The oracle's manifest digests must match the checked-in manifests, and no scratch or home path may appear.
- **Report-only rows:** the Section 9.2 report-only set is timed in `report_rows`, outside every scored aggregate.
  - It covers icons, 16-bit, gray with alpha, tRNS, 1/2/4-bit, palette Adam7, forced filters, and small IDAT chunks.

## Oracle job

- **Inputs:** the 35 divergence fixtures (26 PNG, 9 WebP), the 11 scored decode fixtures, the acceptance and report-only sets, and the presubmit mutants.
  - One divergence fixture is a verbatim presubmit mutant, listed as a `verbatim` line in the manifest.
  - The manifest must list exactly the files of `divergences/`, once each, and every declared class needs a fixture of its codec.
  - The Section 9.2 acceptance set: one stored block per row, a sync flush per row, empty stored blocks, a 1x1 image with 1 MiB of IDAT.
  - The 18 report-only files. Both sets are pinned in `fixtures.manifest`.
  - The 2,000 + 2,000 presubmit mutants that `tests/media/{png,vp8l}_mutants_test.aln` check, dumped with `--run dump` into fresh directories.
- **Arms:** Alien, four libpng tracks, Wuffs on every input, and libwebp.
  - [`oracle_core.aln`](oracle_core.aln) owns the parsing, limits, classification, digests and records, and it never calls an Alien decoder.
  - [`native/oracle_png.als`](native/oracle_png.als) and [`native/oracle_jpeg.als`](native/oracle_jpeg.als) hold the libpng and libjpeg-turbo sequences. A fatal error of those libraries jumps to a `setjmp`, which must not cross a frame of hosted Alien.
  - [`golden_build.aln`](golden_build.aln) has the C compiler check every struct offset, constant and function type that the Alien side assumes against the pinned headers, so a library upgrade can't move a field quietly.
  - The libpng tracks: API default, strict CRC, unexpanded palette, and `png_read_end` with the info object.
  - Wuffs's limit check uses Alien's raster size, so an over-limit raster is a limit rejection even when Wuffs's RGBA8 copy would fit.
  - Each arm is built plainly and in a sanitized form. That form instruments only the pinned libraries (Wuffs included) and the C arms; the Alien objects are the plain strict builds.
  - AddressSanitizer therefore checks the libraries' own accesses, not the buffers the Alien side reaches through FFI.
  - The sanitized run must exit cleanly with outcomes identical to the plain run.
  - Every producer's output (an Alien transcript, a classifier summary, a mutant dump) is deleted first and must exist after it runs.
- **Precedence:** every reference outcome comes from one classifier in [`oracle_core.aln`](oracle_core.aln), in this order:
  1. an allocator NULL is a harness failure;
  2. success;
  3. a limit rejection;
  4. a positive cap signal (the libwebp refusal hook, or the harness's Wuffs work-buffer check);
  5. an unexplained out-of-memory, also a harness failure;
  6. an ordinary rejection.
  - Diagnostics are bounded and tagged: exact counts per tag, at most 16 kept warnings.
  - A failed libpng row-size prediction is a harness failure.
- **Record validation:** [`classify.aln`](classify.aln) validates every record and joins both transcripts against the input inventory.
  - It checks exact keys, enumerated outcomes, digest and geometry syntax and consistency, numeric counters, and warning tags.
  - A harness outcome on any track is never a valid record.
  - `classify.aln --call self-test` runs in the media test runner.
  - `results.json` keeps one compact record per input with every track's outcome.
- **Classes:** every input is both-accept, both-reject, both-limit, scratch-limit, or one class of [`divergences.manifest`](divergences.manifest).
  - both-accept: the bytes and the geometry must match.
  - both-limit: the reference's limit outcome and an Alien raster-limit message for a header over the limits.
  - scratch-limit: a deliberate libwebp cap refusal of an input Alien also rejects.
  - The normal cap admits every in-limit image, so scratch-limit has no normal-cap fixture; the fault build's cap tests exercise it.
  - Each manifest class is checked by a structural predicate, never by Alien's error text alone.
  - The predicates use file structure, zlib stream facts, libpng's reserved-bit rejection, and the tRNS-masked variant.
  - The WebP ones use the VP8L chunk found by walking the declared RIFF extent, and the file cut at and before its pad byte.
  - They also use Alien's decode of the pad-covered variant and libwebp's own count of used prefix groups.
  - So a file over Alien's group limit by its largest group index alone fails closed.
  - The Wuffs classes name predicate ids that are evaluated independently.
- **Oracle defects:** the Section 9.1 oracle-defect list is empty in W1 (no sanitizer report, crash, or timeout in a pinned library).
  - The first defect lands in a reviewed change that adds its manifest row and the harness support that skips that arm for it.
- **Failures:** the job fails on any of these:
  - a fixture that differs from its manifest row (every outcome, the full Wuffs digest of an accepted Wuffs decode, the file's SHA-256);
  - a scored or acceptance input that is not both-accept, or a scored decode whose Alien or C geometry is not its frozen row;
  - an unlisted split, a split where only one side rejects on the limits, or a cap refusal of an input Alien decodes.
- **Fault tests:** [`fault_tests.aln`](fault_tests.aln) and [`fault_asan.aln`](fault_asan.aln) assert the classified outcome of each precedence path.
  - A cap refusal of exactly the 1,083,392-byte ARGB cache.
  - An injected NULL through libwebp's malloc hook, and separately through its calloc hook, each naming the hook that failed.
  - An injected NULL at each allocation of the diagnostic group probe.
  - The probe runs only on the VP8L payload libwebp decoded under the limits, after an allocation-free check of its header dimensions.
  - A NULL, a cap refusal, or an out-of-memory status during the probe is a harness failure.
  - The probe skips a VP8L chunk after a lossy image chunk and an over-limit VP8L header.
  - An injected NULL on a warning-only libpng path, and a libpng chunk-cap skip (equal to Alien's decode).
  - A chunk-cap warning before a fatal data error, 4,096-warning inputs, and the tRNS limit boundary.
  - The AddressSanitizer allocation-size abort through the job's own sanitized-run handler, which fails the job.
  - End to end, the fault-cap oracle's refusal of a cut cap fixture must be `scratch-limit` and must fail the scored group.
  - Each fault test must print exactly its one `FAULT_OK` line.
- **Memory telemetry (Section 7.2, telemetry only):** one process per input at `--gc-size 65536 --gc-stats`.
  - The inputs: every scored and divergence fixture, every presubmit mutant of both codecs, and every golden vector.
  - Also the acceptance and report-only sets, a fragmented-IDAT stream, and a flat 9000x7500 RGBA image.
  - The flat image crosses the 256 MiB flat-to-strip threshold.
  - Each records the GC live bytes, allocated bytes, collections, and `VmHWM`, plus the `VmHWM` of a load-only control run.
- **VP8L fixture flags (Section 2.5):** libwebp's header decode of each scored VP8L fixture.
  - It gives the transforms, color-cache size, Huffman group count, and longest code.
  - It also says whether Alien's fast interior loop (no color cache, one group) applies.

## Files

- [`run.aln`](run.aln): dependencies, fixtures, parity, oracle job, telemetry, timed rounds, results, and golden regeneration (`--golden`).
- [`alien_arm.aln`](alien_arm.aln): the Alien timed arm.
- [`wuffs_arm.aln`](wuffs_arm.aln), built by [`arms_build.aln`](arms_build.aln) with [`c/wuffs_arm.c`](c/wuffs_arm.c): the Wuffs arm, whose header-only decoder and timed loop stay in C.
- [`media_arms.aln`](media_arms.aln), built by [`arms_build.aln`](arms_build.aln) with [`c/media_arms.c`](c/media_arms.c): the libpng, libwebp and libjpeg-turbo arms, and [`yuv_arm.aln`](yuv_arm.aln) does the same for libyuv. The drivers, the libyuv input frame, the fixtures and the JPEG evaluation run in Alien, while the C files keep the timed loops that are being measured. [`arm_args.aln`](arm_args.aln) reads their decimal arguments, and the build selects [`jpeg_simd/`](jpeg_simd/jpeg_simd_probe.aln) or [`jpeg_scalar/`](jpeg_scalar/jpeg_simd_probe.aln) for libjpeg-turbo's SIMD answer, so no other library in the process can supply it.
- [`oracle.aln`](oracle.aln), [`oracle_core.aln`](oracle_core.aln), [`vp8l_probe.aln`](vp8l_probe.aln), [`native/oracle_png.als`](native/oracle_png.als), [`native/oracle_jpeg.als`](native/oracle_jpeg.als), [`classify.aln`](classify.aln), [`divergences.manifest`](divergences.manifest), [`gen_divergences.aln`](gen_divergences.aln), [`divergences/`](divergences/): the oracle job.
- [`native/alloc_hooks.als`](native/alloc_hooks.als), [`c/alloc_hooks.h`](c/alloc_hooks.h): the allocation signals, and their declarations for the C arms.
- [`fault_tests.aln`](fault_tests.aln), [`fault_asan.aln`](fault_asan.aln), [`native/alloc_fault.als`](native/alloc_fault.als), [`native/png_fault.als`](native/png_fault.als): the fault tests, what injects an allocation failure behind the hooks, and what makes libpng warn in the suite's own copy of the arms.
- [`leaf_build.aln`](leaf_build.aln): compiles the Typed Alien-S files of `native/` and lists the C functions that each may call. `run.aln --self-test` compiles them all for x86-64 and AArch64.
- [`vp8_portable_oracle.aln`](vp8_portable_oracle.aln), [`vp8_abi.aln`](vp8_abi.aln): the SIMD-disabled VP8 oracle and the libwebp layouts its build checks against the pinned headers.
- [`golden_gen.aln`](golden_gen.aln), built by [`golden_build.aln`](golden_build.aln) with [`native/golden_png.als`](native/golden_png.als): the golden vectors of `tests/data/media/`, the acceptance set, and the prefix-group vectors.
- [`gen_fixtures.aln`](gen_fixtures.aln), [`fixtures.manifest`](fixtures.manifest): the scored fixtures.
- [`gen_charts.aln`](gen_charts.aln): the cards under `docs/assets/bench/media/` and the `BENCH:MEDIA` block; `--check` runs in the media test runner.
