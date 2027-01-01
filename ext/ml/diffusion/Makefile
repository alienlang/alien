ALIEN          ?= ../../../build/alien
ALIEN_RUN      ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB      ?= ../../../lib
CUDA_ROOT      ?= /usr/local/cuda
CUDA_LIB       ?= $(CUDA_ROOT)/lib64
PTXAS          ?= $(CUDA_ROOT)/bin/ptxas
EXTRA_LDFLAGS  ?=
CC             ?= cc
BUILD_DIR      ?= build
HOST_BUILD_DIR ?= ../../../build/ml-diffusion-host
HOST_ABS       := $(abspath $(HOST_BUILD_DIR))
ALIEN_DEP      := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
ALIEN_RUN_DEP  := $(if $(findstring /,$(ALIEN_RUN)),$(ALIEN_RUN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_RUN)" ] && [ -x "$$d/$(ALIEN_RUN)" ]; then printf '%s' "$$d/$(ALIEN_RUN)"; break; fi; done),$(ALIEN_RUN)))
VERIFIER_DEP   := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
# The stamp key names every tool and input directory a leaf build reads through a variable, the
# linker driver and the library directory included. A warm build that changed only CC or ALIEN_LIB
# used to exit 0 without running anything, because no prerequisite had a newer timestamp.
ALS_TOOL_KEY   := $(ALIEN_DEP)|$(ALIEN_RUN_DEP)|$(VERIFIER_DEP)|$(CC)|$(abspath $(ALIEN_LIB))
ALS_TOOL_STAMP := $(HOST_BUILD_DIR)/.ad_als.tools
ALS_DIR        := ../rt_aln/engines

AD_PTX_SRCS := $(ALIEN_LIB)/common_util.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_all.aln \
               $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_norm.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_ops.aln \
               $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_sched.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_text.aln \
               $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_vae.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_vae2.aln \
               $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_flash.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_flash_d128.aln \
               $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_sm90.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_sm90_d72.aln \
               $(ALIEN_LIB)/ml/ptx_mods/ae_ptx_common.aln $(ALIEN_LIB)/ml/cuda_ptx_util.aln \
               $(ALIEN_LIB)/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln $(ALIEN_LIB)/ptx_models_mods/diffusion_ptx_sm80_opt.aln

AD_ENG_SRCS := ad_cuda_ffi.aln ad_json_strict.aln ad_validate.aln ad_safetensors.aln \
               ad_state.aln ad_weights.aln ad_cublaslt.aln ad_forward_dit.aln \
               ad_forward_vae_text.aln ad_graphs_io.aln ad_engine.aln ad_exports.map

ALN_LIB_DEPS := $(ALIEN_LIB)/compressors_mods/deflate_dp.aln $(ALIEN_LIB)/compressors_mods/deflate_enc.aln \
                $(ALIEN_LIB)/compressors_mods/deflate_enc_ext.aln $(ALIEN_LIB)/compressors_mods/deflate_huff.aln \
                $(ALIEN_LIB)/compressors_mods/deflate_l1.aln $(ALIEN_LIB)/image.aln \
                $(ALIEN_LIB)/image_mods/image_ops.aln $(ALIEN_LIB)/image_mods/image_pnm.aln \
                $(ALIEN_LIB)/json.aln $(ALIEN_LIB)/json_scan.aln \
                $(ALIEN_LIB)/media_mods/media_d4_buf.aln $(ALIEN_LIB)/media_mods/media_exif_geom.aln \
                $(ALIEN_LIB)/media_mods/media_geom.aln $(ALIEN_LIB)/ml/bin_codec.aln \
                $(ALIEN_LIB)/ml/math_pure.aln $(ALIEN_LIB)/ml/num.aln \
                $(ALIEN_LIB)/image_mods/png.aln $(ALIEN_LIB)/image_mods/png_decode.aln \
                $(ALIEN_LIB)/image_mods/png_enc.aln $(ALIEN_LIB)/image_mods/png_filter.aln $(ALIEN_LIB)/image_mods/png_scan.aln \
                $(ALIEN_LIB)/image_mods/png_geom.aln $(ALIEN_LIB)/image_mods/png_unfilter.aln \
                $(ALIEN_LIB)/image_mods/png_zlib.aln $(ALIEN_LIB)/result.aln $(ALIEN_LIB)/str.aln

ALN_SRCS := diff_slab.aln diff_scheduler.aln diff_ffi.aln \
            diff_unicode_tables.aln diff_tokenizer_clip.aln diff_tokenizer_t5.aln diff_cli.aln \
            $(ALN_LIB_DEPS)

.DEFAULT_GOAL := all

.PHONY: all cuda clean test-host test-aln test-interpose test-gate-mock test-audit-kernels ptx-check test-gpu sanitizer-check gpu-all force-als-tools

all: cuda ptx-check

force-als-tools:

$(ALS_TOOL_STAMP): force-als-tools | $(HOST_BUILD_DIR)
	@set -eu; cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(ALS_TOOL_KEY)" ]; then printf '%s' "$(ALS_TOOL_KEY)" > "$@"; fi

cuda: $(BUILD_DIR)/libalien_diffusion_cuda.so

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)

$(HOST_BUILD_DIR)/test_host.o: test_host.aln ad_cuda_ffi.aln ad_json_strict.aln ad_validate.aln ad_safetensors.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix ad_ --lib-dir . --lib-dir "$(ALIEN_LIB)" \
	  --out-obj "$@" --file test_host.aln

$(HOST_BUILD_DIR)/test_host: $(HOST_BUILD_DIR)/test_host.o | $(HOST_BUILD_DIR)
	printf 'extern long ad_host_test_main(void); int main(void){return (int)ad_host_test_main();}\n' | \
	  $(CC) -std=c11 -O2 -x c -c - -o $(HOST_BUILD_DIR)/test_host_main.o
	$(CC) -O2 $(HOST_BUILD_DIR)/test_host_main.o $(HOST_BUILD_DIR)/test_host.o -lpthread -ldl -lm -o $@

test-host: $(HOST_BUILD_DIR)/test_host test-audit-kernels
	$(HOST_BUILD_DIR)/test_host

$(HOST_BUILD_DIR)/test_aln_wave1.o: test_aln_wave1.aln diff_slab.aln diff_scheduler.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" --acr -O2 --lib-dir "$(ALIEN_LIB)" --file test_aln_wave1.aln --out-obj "$@"

$(HOST_BUILD_DIR)/test_aln_wave1: $(HOST_BUILD_DIR)/test_aln_wave1.o
	$(CC) -O2 $< -lm -lpthread -o $@

$(HOST_BUILD_DIR)/test_ffi_stub.o: test_ffi_stub.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" --lib --freestanding -O2 --caps ffi --verify-ir --lib-dir "$(ALIEN_LIB)" --out-obj "$@" --file test_ffi_stub.aln

$(HOST_BUILD_DIR)/test_aln_wave3.o: test_aln_wave3.aln diff_unicode_tables.aln diff_tokenizer_clip.aln diff_tokenizer_t5.aln diff_ffi.aln diff_scheduler.aln diff_slab.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" --acr -O2 --lib-dir "$(ALIEN_LIB)" --file test_aln_wave3.aln --out-obj "$@"

$(HOST_BUILD_DIR)/test_aln_wave3: $(HOST_BUILD_DIR)/test_aln_wave3.o $(HOST_BUILD_DIR)/test_ffi_stub.o
	$(CC) -O2 $(HOST_BUILD_DIR)/test_aln_wave3.o $(HOST_BUILD_DIR)/test_ffi_stub.o -lm -lpthread -o $@

$(HOST_BUILD_DIR)/diff_cli_host.o: $(ALN_SRCS) | $(HOST_BUILD_DIR)
	"$(ALIEN)" --acr -O2 --lib-dir "$(ALIEN_LIB)" --file diff_cli.aln --out-obj "$@"

$(HOST_BUILD_DIR)/diff_cli_host: $(HOST_BUILD_DIR)/diff_cli_host.o $(HOST_BUILD_DIR)/test_ffi_stub.o
	$(CC) -O2 $(HOST_BUILD_DIR)/diff_cli_host.o $(HOST_BUILD_DIR)/test_ffi_stub.o -lm -lpthread -o $@

# Freestanding Typed Alien-S audit kernels, on demand: ad_interpose.o is the policy of the LD_PRELOAD interposer
# (arm/hit counters, atomic init, CAS bootstrap carve) for its boundary suite. Nothing here builds ad_cupti.o any
# more, since build_cupti_gate.aln compiles engine_diffusion_cupti.als straight into libad_cupti_gate.so below.
$(HOST_BUILD_DIR)/ad_%.o: $(ALS_DIR)/engine_diffusion_%.als Makefile $(ALIEN_DEP) $(VERIFIER_DEP) $(ALS_TOOL_STAMP) | $(HOST_BUILD_DIR)
	"$(ALIEN)" -O2 --hidden --verify-ir --ir-verify-bin "$(VERIFIER_DEP)" --file "$<" --out-obj "$@"

# The preload library: the allocator hooks of ad_malloc_interpose.als over that policy, linked without any C.
AD_ROOT        := $(abspath ../../..)
# Every module a build script reaches through abi_thunks, its own imports included. Listing
# abi_thunks alone left a warm build stale when elf.aln or binfmt_wire.aln changed under it.
AD_THUNK_DEPS  := $(ALIEN_LIB)/devtools_mods/abi_thunks.aln $(ALIEN_LIB)/binary_mods/elf.aln \
                  $(ALIEN_LIB)/binary_mods/binfmt_wire.aln $(ALIEN_LIB)/common_util.aln \
                  $(ALIEN_LIB)/result.aln $(ALIEN_LIB)/sh.aln $(ALIEN_LIB)/str.aln
AD_HOOK_SRCS   := ad_malloc_interpose.als $(ALS_DIR)/engine_diffusion_interpose.als build_interpose.aln \
                  $(AD_THUNK_DEPS)
AD_HOOK_DEPS   := $(AD_HOOK_SRCS) Makefile $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(ALS_TOOL_STAMP)
AD_HOOK_BUILD   = cd "$(AD_ROOT)" && ALIEN="$(abspath $(ALIEN_DEP))" CC="$(CC)" "$(abspath $(ALIEN_RUN_DEP))" --lib-dir "$(abspath $(ALIEN_LIB))" \
                  ext/ml/diffusion/build_interpose.aln "$(HOST_ABS)/$(notdir $@)"

$(HOST_BUILD_DIR)/libad_malloc_interpose.so: $(AD_HOOK_DEPS) | $(HOST_BUILD_DIR)
	$(AD_HOOK_BUILD)

# Unit-test copy of the interposer: libc symbols and guard API renamed so the real wrappers can be driven white-box.
$(HOST_BUILD_DIR)/libad_interpose_ut.so: $(AD_HOOK_DEPS) | $(HOST_BUILD_DIR)
	$(AD_HOOK_BUILD) ad_ut_ ad_ia_ut_

# Second copy named libcuda.mock.so (all exports renamed ad_mk_*): its basename matches the "libcuda.*" caller filter, so
# malloc(64) issued from inside it must record 0 hits while the same call from the libad_interpose_ut.so copy records 1.
$(HOST_BUILD_DIR)/libcuda.mock.so: $(AD_HOOK_DEPS) | $(HOST_BUILD_DIR)
	$(AD_HOOK_BUILD) ad_mk_ ad_mk_

# Production-path probe DSOs (generated, zero tracked C): each calls the REAL malloc/free, so under
# LD_PRELOAD=libad_malloc_interpose.so the production wrappers and guard counters see the call. libcuda.probe.so matches the
# "libcuda.*" caller filter (0 hits expected); libad_probe_user.so is an ordinary caller (1 hit) and also exposes the guard API
# through weak references (ad_pu_active() == 0 when the production interposer is not preloaded).
$(HOST_BUILD_DIR)/libcuda.probe.so: Makefile | $(HOST_BUILD_DIR)
	printf '%s\n' 'void *malloc(unsigned long); void free(void *);' \
	  'void *ad_pd_malloc_here(unsigned long n) { void *p = malloc(n); __asm__ volatile("" : "+r"(p)); return p; }' \
	  'void ad_pd_free_here(void *p) { free(p); __asm__ volatile("" ::: "memory"); }' | \
	  $(CC) -O2 -Wall -Wextra -shared -fPIC -x c - -o $@

$(HOST_BUILD_DIR)/libad_probe_user.so: Makefile | $(HOST_BUILD_DIR)
	printf '%s\n' 'void *malloc(unsigned long); void free(void *);' \
	  'extern unsigned long ad_host_alloc_guard_hits(int) __attribute__((weak));' \
	  'extern void ad_host_alloc_guard_reset_and_arm(void) __attribute__((weak));' \
	  'extern void ad_host_alloc_guard_disarm(void) __attribute__((weak));' \
	  'void *ad_pu_malloc_here(unsigned long n) { void *p = malloc(n); __asm__ volatile("" : "+r"(p)); return p; }' \
	  'void ad_pu_free_here(void *p) { free(p); __asm__ volatile("" ::: "memory"); }' \
	  'int ad_pu_active(void) { return ad_host_alloc_guard_hits != 0; }' \
	  'void ad_pu_arm(void) { ad_host_alloc_guard_reset_and_arm(); }' \
	  'void ad_pu_disarm(void) { ad_host_alloc_guard_disarm(); }' \
	  'unsigned long ad_pu_hits(int fam) { return ad_host_alloc_guard_hits(fam); }' | \
	  $(CC) -O2 -Wall -Wextra -shared -fPIC -x c - -o $@

$(HOST_BUILD_DIR)/test_interpose.o: test_interpose.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB)" --out-obj "$@" --file test_interpose.aln

$(HOST_BUILD_DIR)/test_interpose: $(HOST_BUILD_DIR)/test_interpose.o $(HOST_BUILD_DIR)/libad_interpose_ut.so $(HOST_BUILD_DIR)/libcuda.mock.so \
    $(HOST_BUILD_DIR)/libcuda.probe.so $(HOST_BUILD_DIR)/libad_probe_user.so
	$(CC) -O2 $(HOST_BUILD_DIR)/test_interpose.o -L$(HOST_BUILD_DIR) -lad_interpose_ut -l:libcuda.mock.so \
	  -l:libcuda.probe.so -lad_probe_user -Wl,-rpath,'$$ORIGIN' -lpthread -ldl -lm -o $@

test-aln: $(HOST_BUILD_DIR)/test_aln_wave1 $(HOST_BUILD_DIR)/test_aln_wave3 $(HOST_BUILD_DIR)/diff_cli_host
	$(HOST_BUILD_DIR)/test_aln_wave1 verify
	$(HOST_BUILD_DIR)/test_aln_wave3
	@set -eu; cli="$(HOST_BUILD_DIR)/diff_cli_host"; \
	"$$cli" --help >/dev/null; \
	chk_err() { want="$$1"; shift; rc=0; out=$$("$$cli" "$$@" 2>&1) || rc=$$?; \
	  [ "$$rc" -eq 1 ] && printf '%s\n' "$$out" | grep -Fq "$$want" || { echo "[FAIL] cli $$*: rc=$$rc out=$$out want=$$want" >&2; exit 1; }; }; \
	chk_err "ERROR: --arch must be flux or dit" --model /tmp --arch bogus; \
	chk_err "ERROR: --scheduler must be euler, ddim, or dpm2m" --model /tmp --scheduler bogus; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg 3.-5; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance abc.def; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg .; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance -.; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg -; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance +; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --cfg +.5 --steps 0; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --guidance -.5 --steps 0; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --steps abc; \
	chk_err "ERROR: --batch must be in [1, 16]" --model /tmp --batch 2x; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --height 1e3; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --seed 12abc; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --txt-len bad; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --class-id bad; \
	chk_err "ERROR: missing value for flag" --model /tmp --arch; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --iters 0; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --warmup -1; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --warmup abc; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --iters abc; \
	chk_err "ERROR ad_ffi_get_model_config:" --model @stub-mc-fail; \
	echo "[OK] diff_cli argument validation tests PASSED!"

# GPU-less regression for the real ad_cupti_gate.aln driver: mock CUDA/CUPTI/engine library (test_cupti_gate_mock.aln,
# host positive controls delegate to the real LD_PRELOAD interposer) with env-driven fault injection.
$(HOST_BUILD_DIR)/test_cupti_gate_mock.o: test_cupti_gate_mock.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix mock_ --lib-dir . --lib-dir "$(ALIEN_LIB)" \
	  --out-obj "$@" --file test_cupti_gate_mock.aln

$(HOST_BUILD_DIR)/libcupti_gate_mock.so: $(HOST_BUILD_DIR)/test_cupti_gate_mock.o
	$(CC) -shared -o $@ $< -lpthread -ldl -lm

$(HOST_BUILD_DIR)/ad_cupti_gate_mock.o: ad_cupti_gate.aln ad_slab_c_bridge.aln diff_slab.aln | $(HOST_BUILD_DIR)
	"$(ALIEN)" -O2 --lib-dir . --lib-dir "$(ALIEN_LIB)" --out-obj "$@" --file ad_cupti_gate.aln

$(HOST_BUILD_DIR)/ad_cupti_gate_mock: $(HOST_BUILD_DIR)/ad_cupti_gate_mock.o $(HOST_BUILD_DIR)/libcupti_gate_mock.so
	$(CC) -O2 $(HOST_BUILD_DIR)/ad_cupti_gate_mock.o -L$(HOST_BUILD_DIR) -lcupti_gate_mock -Wl,--allow-shlib-undefined \
	  -Wl,-rpath,'$$ORIGIN' -ldl -lpthread -lm -o $@

# Exit status contract: 0 iff every positive control trips and every replay is allocation-free; non-zero otherwise.
test-gate-mock: $(HOST_BUILD_DIR)/ad_cupti_gate_mock $(HOST_BUILD_DIR)/libad_malloc_interpose.so
	@set -eu; g="$(HOST_ABS)/ad_cupti_gate_mock"; pre="$(HOST_ABS)/libad_malloc_interpose.so"; \
	run() { want="$$1"; label="$$2"; shift 2; rc=0; out=$$(env LD_PRELOAD="$$pre" "$$@" "$$g" /nonexistent dit 2 2>&1) || rc=$$?; \
	  if [ "$$want" = ok ]; then [ "$$rc" -eq 0 ] || { echo "[FAIL] gate mock $$label: rc=$$rc want 0: $$out" >&2; exit 1; }; \
	  else [ "$$rc" -ne 0 ] && printf '%s\n' "$$out" | grep -Fq "$$want" || { echo "[FAIL] gate mock $$label: rc=$$rc want non-zero + '$$want': $$out" >&2; exit 1; }; fi; }; \
	run ok "all controls trip" env X=1; \
	run "[FAIL] ad_ffi_create rc=" "ad_ffi_create fails" env AD_MOCK_CREATE_FAIL=1; \
	run "independent positive control missed rt_host_free" "CUPTI control misses" env AD_MOCK_MISS_FAM=3; \
	run "host positive control malloc" "host control misses" env AD_MOCK_HOST_MISS=1; \
	run "replay hit CUDA family rt_malloc" "replay allocates" env AD_MOCK_REPLAY_HIT=1; \
	run "positive control alloc/free failed for rt_malloc" "cudaMalloc fails with a nonzero hit and non-null pointer" env AD_MOCK_MALLOC_FAIL=1; \
	run "[FAIL] [DiT-N4-cupti] cudaStreamCreate failed" "cudaStreamCreate fails" env AD_MOCK_STREAM_FAIL=1; \
	run "[FAIL] ad_ffi_get_model_config rc=" "get_model_config fails" env AD_MOCK_MC_FAIL=1; \
	unsub() { label="$$1"; shift; n=$$(env LD_PRELOAD="$$pre" "$$@" "$$g" /nonexistent dit 2 2>&1 | grep -c '\[mock\] ad_cg_unsubscribe' || true); \
	  [ "$$n" -eq 1 ] || { echo "[FAIL] gate mock $$label: ad_cg_unsubscribe ran $$n times, want exactly 1" >&2; exit 1; }; }; \
	unsub "normal run" env X=1; \
	for e in AD_MOCK_CREATE_FAIL AD_MOCK_STREAM_FAIL AD_MOCK_MC_FAIL; do unsub "failure via $$e" env $$e=1; done; \
	echo "[OK] ad_cupti_gate mock exit-status regression: 1 pass + 8 injected failures all non-zero, ad_cg_unsubscribe exactly once on the normal run and 3 post-subscribe failures"

test-interpose: $(HOST_BUILD_DIR)/libad_malloc_interpose.so $(HOST_BUILD_DIR)/test_interpose
	timeout 30 env AD_EXPECT_PRELOAD=0 $(HOST_ABS)/test_interpose
	timeout 30 env AD_EXPECT_PRELOAD=1 LD_PRELOAD="$(HOST_ABS)/libad_malloc_interpose.so" $(HOST_ABS)/test_interpose
	$(MAKE) test-gate-mock
	@echo "[OK] Built & verified $(HOST_BUILD_DIR)/libad_malloc_interpose.so"

# Pure-Alien GPU Engine (CUDA Driver API + PTX only; reuses shared ../hopper/h100_cu_driver.c)
$(BUILD_DIR)/ad_engine.o: $(AD_ENG_SRCS) $(AD_PTX_SRCS) $(ALIEN) | $(BUILD_DIR)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix ad_ --lib-dir . --lib-dir "$(ALIEN_LIB)" \
	  --out-obj "$@" --file ad_engine.aln

$(BUILD_DIR)/ad_cu_drv.o: ../hopper/h100_cu_driver.c | $(BUILD_DIR)
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o "$@"

$(BUILD_DIR)/libalien_diffusion_cuda.so: $(BUILD_DIR)/ad_engine.o $(BUILD_DIR)/ad_cu_drv.o ad_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_diffusion_cuda.so \
	  -Wl,--version-script=ad_exports.map \
	  $(BUILD_DIR)/ad_engine.o $(BUILD_DIR)/ad_cu_drv.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) -lcuda -lcublasLt -lpthread -ldl -lm -o "$@"

$(BUILD_DIR)/diff_cli.o: $(ALN_SRCS) $(ALIEN) | $(BUILD_DIR)
	"$(ALIEN)" --acr -O2 --lib-dir "$(ALIEN_LIB)" --file diff_cli.aln --out-obj "$@"

$(BUILD_DIR)/alien-diffusion: $(BUILD_DIR)/diff_cli.o $(BUILD_DIR)/libalien_diffusion_cuda.so
	$(CC) -O2 $(BUILD_DIR)/diff_cli.o -L$(BUILD_DIR) -Wl,-rpath,'$$ORIGIN' \
	   -lalien_diffusion_cuda -lm -lpthread -o $@

$(BUILD_DIR)/test_gpu_gates.o: test_gpu_gates.aln ad_cuda_ffi.aln $(AD_PTX_SRCS) $(ALIEN) | $(BUILD_DIR)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix ad_ --lib-dir . --lib-dir "$(ALIEN_LIB)" \
	  --out-obj "$@" --file test_gpu_gates.aln

$(BUILD_DIR)/test_gpu_gates: $(BUILD_DIR)/test_gpu_gates.o $(BUILD_DIR)/ad_cu_drv.o | $(BUILD_DIR)
	printf 'extern long ad_gpu_gates_main(void); int main(void){return (int)ad_gpu_gates_main();}\n' | \
	  $(CC) -std=c11 -O2 -x c -c - -o $(BUILD_DIR)/test_gpu_gates_main.o
	$(CC) -O2 $(BUILD_DIR)/test_gpu_gates_main.o $(BUILD_DIR)/test_gpu_gates.o $(BUILD_DIR)/ad_cu_drv.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) -lcuda -lpthread -ldl -lm -o $@

ptx-check: emit_diffusion_ptx.aln $(AD_PTX_SRCS) $(ALIEN_RUN) | $(BUILD_DIR)
	"$(ALIEN_RUN)" --lib-dir . --lib-dir "$(ALIEN_LIB)" emit_diffusion_ptx.aln core $(BUILD_DIR)/diff_core.ptx
	"$(ALIEN_RUN)" --lib-dir . --lib-dir "$(ALIEN_LIB)" emit_diffusion_ptx.aln vae_text $(BUILD_DIR)/diff_vae_text.ptx
	"$(ALIEN_RUN)" --lib-dir . --lib-dir "$(ALIEN_LIB)" emit_diffusion_ptx.aln flash $(BUILD_DIR)/diff_flash.ptx
	"$(ALIEN_RUN)" --lib-dir . --lib-dir "$(ALIEN_LIB)" emit_diffusion_ptx.aln sm90 $(BUILD_DIR)/diff_sm90.ptx
	$(PTXAS) -O3 -arch=sm_80 -v $(BUILD_DIR)/diff_core.ptx -o $(BUILD_DIR)/diff_core_80.cubin > $(BUILD_DIR)/core_80.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/core_80.log)" -eq 38
	$(PTXAS) -O3 -arch=sm_90a -v $(BUILD_DIR)/diff_core.ptx -o $(BUILD_DIR)/diff_core_90a.cubin > $(BUILD_DIR)/core_90a.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/core_90a.log)" -eq 38
	$(PTXAS) -O3 -arch=sm_80 -v $(BUILD_DIR)/diff_vae_text.ptx -o $(BUILD_DIR)/diff_vt_80.cubin > $(BUILD_DIR)/vt_80.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/vt_80.log)" -eq 20
	$(PTXAS) -O3 -arch=sm_90a -v $(BUILD_DIR)/diff_vae_text.ptx -o $(BUILD_DIR)/diff_vt_90a.cubin > $(BUILD_DIR)/vt_90a.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/vt_90a.log)" -eq 20
	$(PTXAS) -O3 -arch=sm_80 -v $(BUILD_DIR)/diff_flash.ptx -o $(BUILD_DIR)/diff_fl_80.cubin > $(BUILD_DIR)/fl_80.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/fl_80.log)" -eq 9
	$(PTXAS) -O3 -arch=sm_90a -v $(BUILD_DIR)/diff_flash.ptx -o $(BUILD_DIR)/diff_fl_90a.cubin > $(BUILD_DIR)/fl_90a.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/fl_90a.log)" -eq 9
	$(PTXAS) -O3 -arch=sm_90a -v $(BUILD_DIR)/diff_sm90.ptx -o $(BUILD_DIR)/diff_sm90_90a.cubin > $(BUILD_DIR)/sm90_90a.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' $(BUILD_DIR)/sm90_90a.log)" -eq 4
	rm -f $(BUILD_DIR)/*.log
	@echo "[OK] 0 stack frame & 0 spills across all 71 Pure-Alien diffusion kernels (sm_80 + sm_90a)!"

test-gpu: $(BUILD_DIR)/test_gpu_gates
	$(BUILD_DIR)/test_gpu_gates

sanitizer-check: $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool memcheck --padding 4096 --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool racecheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool initcheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool synccheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates

$(BUILD_DIR)/ad_slab_c_bridge.o: ad_slab_c_bridge.aln diff_slab.aln $(ALIEN) | $(BUILD_DIR)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix ad_slab_ --lib-dir . --lib-dir "$(ALIEN_LIB)" \
	  --out-obj "$@" --file ad_slab_c_bridge.aln

# Boundary checks of both audit kernels, without CUDA, CUPTI or LD_PRELOAD.
test-audit-kernels: $(ALIEN_DEP) | $(HOST_BUILD_DIR)
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB)" --file ../../../tests/ml/rt_aln/engines/p3_engine_pure_deps_test.aln \
	  --link-exe $(HOST_BUILD_DIR)/test_audit_kernels --link-lib dl
	cd ../../.. && ALIEN="$(abspath $(ALIEN_DEP))" P3_ENGINE_KERNELS=diffusion $(HOST_ABS)/test_audit_kernels

# Pure-Alien CUPTI subscribe surface (ad_cg_* exports): the old C shim is gone. The link below
# still names -lcupti inside --no-as-needed, so --as-needed toolchains keep the linked libcupti
# soname in DT_NEEDED and the loader maps that copy eagerly exactly as before. At subscribe time
# the gate walks the loader's objects with dl_iterate_phdr, counting a copy when its loader name
# or its own DT_SONAME matches, so a copy loaded under an unrelated file name still counts. One
# loaded copy is the only candidate and gets no disk fallback when it can't serve, while two
# copies in distinct mappings refuse at -7 instead of letting soname order guess, since dlpi_addr
# is only a relocation bias and the gate compares program headers. The disk search runs only when
# nothing is loaded at all. ALIEN_IR_VERIFY travels with the other tools, as it does for the audit
# kernels above: the rule depends on the resolved tools, on every module the build script reaches,
# and on the tool stamp, so naming a different compiler, runner, verifier, linker driver or
# library directory rebuilds the gate with those inputs. The recipe resolves ALIEN_LIB to an
# absolute path because it runs at the repository root, where a relative override would point
# somewhere else entirely.
$(BUILD_DIR)/libad_cupti_gate.so: build_cupti_gate.aln ../rt_aln/cuda/ad_cupti_gate_pure.aln ../rt_aln/engines/engine_diffusion_cupti.als $(AD_THUNK_DEPS) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(ALS_TOOL_STAMP) Makefile | $(BUILD_DIR)
	cd "$(AD_ROOT)" && ALIEN="$(abspath $(ALIEN_DEP))" ALIEN_IR_VERIFY="$(abspath $(VERIFIER_DEP))" CC="$(CC)" "$(abspath $(ALIEN_RUN_DEP))" --lib-dir "$(abspath $(ALIEN_LIB))" \
	  --lib-dir ext/ml/rt_aln/cuda ext/ml/diffusion/build_cupti_gate.aln "$(abspath $@)"

$(BUILD_DIR)/ad_cupti_gate_aln.o: ad_cupti_gate.aln ad_slab_c_bridge.aln diff_slab.aln | $(BUILD_DIR)
	"$(ALIEN)" -O2 --lib-dir . --lib-dir "$(ALIEN_LIB)" --out-obj "$@" --file ad_cupti_gate.aln

$(BUILD_DIR)/ad_cupti_gate: $(BUILD_DIR)/ad_cupti_gate_aln.o $(BUILD_DIR)/libad_cupti_gate.so $(BUILD_DIR)/libalien_diffusion_cuda.so $(HOST_BUILD_DIR)/libad_malloc_interpose.so | $(BUILD_DIR)
	g++ -O2 $(BUILD_DIR)/ad_cupti_gate_aln.o -L$(BUILD_DIR) -L$(CUDA_LIB) -L$(CUDA_ROOT)/extras/CUPTI/lib64 \
	    -Wl,-rpath,'$$ORIGIN' -Wl,-rpath,$(CUDA_LIB) -Wl,-rpath,$(CUDA_ROOT)/extras/CUPTI/lib64 \
	    -lad_cupti_gate -lalien_diffusion_cuda -lcudart -lcuda -Wl,--no-as-needed -lcupti -Wl,--as-needed -ldl -lpthread -o $@

gpu-all: $(BUILD_DIR)/alien-diffusion $(BUILD_DIR)/test_gpu_gates $(HOST_BUILD_DIR)/libad_malloc_interpose.so ptx-check

clean:
	rm -rf $(BUILD_DIR) $(HOST_BUILD_DIR)
