;; tools/ci/ci_test_allowlist.sexp -- Audited hardware-only & subset allowlist for Makefile `test-*` targets.
;; Enforced fail-closed by `tools/ci/check_ci_coverage.aln` (wired into `check_pre_push.aln` and CI `core-and-mt`).
;; Allowed tags ONLY:
;;   requires-gpu                 -- requires physical CUDA/Vulkan GPU hardware absent on hosted CPU runners
;;   requires-kvm                 -- requires /dev/kvm hardware virtualization absent on hosted Ubuntu runners
;;   requires-device              -- requires external browser/flash/hardware device binary absent on hosted runners
;;   subset-covered-by:<target>   -- strict subset/alias whose tests are covered by <target> directly invoked in multi-target.yml
;; Editing this file requires 3-LLM adversarial review (`three-llm-path-p` in tools/scripts/check_pre_push.aln).

(ci-test-allowlist
  (version 1)
  (targets
    ;; /dev/kvm hardware virtualization targets absent on hosted Ubuntu runners
    (target "test-alienfs-hw-storage-release" requires-kvm "Passes --require-flash --require-kvm --require-footprint requiring live 4-vCPU /dev/kvm Capstone VM")
    (target "test-os-capstone" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-v21" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-pq" requires-kvm "Passes --pq --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-aosw1" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-aosw3" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-aosw4" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-capstone-dyn-pkg" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")
    (target "test-os-uk-web" requires-kvm "Passes --require-kvm requiring live /dev/kvm hardware virtualization")

    ;; External browser / device targets absent on base hosted runners
    (target "test-os-desktop-browser" requires-device "Passes ALIEN_REQUIRE_BROWSER=1 --browser-only --require-browser requiring headless Chromium/Playwright")

    ;; Exact strict subsets / developer aliases of targets directly invoked in .github/workflows/multi-target.yml
    (target "test-browser-macos" subset-covered-by:test-browser "Suite of the V18 Mac benchmark runner, run by gate 23 of make test-browser in CI")
    (target "test-lib-fast" subset-covered-by:test-lib "Fast -O2/GC64K subset of full sharded make test-lib invoked in CI")
    (target "test-media" subset-covered-by:test-lib "Default fast tier partitioned exactly by the media_suites_a, media_wasm_a, media_suites_b, media_wasm_b and media_sdk sections of sharded make test-lib, each under ALIEN_STRICT_CI=1, which requires both pinned wasm runtimes; run_pkg_test.aln fails every dispatch if that mapping drops a part, and MEDIA_TIER=full stays a local target")
    (target "test-mvc-fast" subset-covered-by:test-mvc "Fast -O2 subset of full make test-mvc invoked in CI")
    (target "test-ml-w6" subset-covered-by:test-ml-cpu "Vision benchmark CLI suite run as a prerequisite of make test-ml-cpu in CI")
    (target "test-ml-rt-aln-pure" subset-covered-by:test-ml-cpu "One suite, tests/ml/rt_aln/builder/p3_runtime_build_hook_test.aln at -O2, which run_ml_tests.aln auto-discovers in the rt_aln section that the six cpu shards of make test-ml-cpu partition in CI; the runner also fails a [FAIL] line with rc=0")
    (target "test-touch-kit" subset-covered-by:test-touch "Directly invoked as a sub-step of make test-touch in CI")

    ;; No subset: CI runs this target in two parts, and the tag can name only one of them
    (target "test-quick" subset-covered-by:test-quick-without-db "The same recipe plus the AlienDB suites without their Lean mutants, which make test-db runs in another shard; ci_required.aln fails unless CI runs both targets once and whole")))
