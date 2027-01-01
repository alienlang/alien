# On Linux a bare make builds the standalone Pure Alien pair, which needs no legacy C source,
# leaf object, CUDA SDK or GPU and refuses a GPU it can't dispatch yet. The root default adds
# a legacy companion for those backends. test-host remains the named legacy route below, and Darwin keeps it as the
# default until the Pure Alien builder has a route there.
ML_HOST_OS := $(shell uname -s 2>/dev/null || echo unknown)
.DEFAULT_GOAL := $(if $(filter Linux,$(ML_HOST_OS)),runtime-pure,test-host)
.DELETE_ON_ERROR:
.PHONY: test-jagged-bmm-attn test-bmm-ex test-pinned-async-lt test-sm90a-wgmma test-hopper-soc test-legacy-c-companions test-host cpu-leaves sdk-adapters sdk-config-changed rt-pure lib-pure runtime-pure test-rt-aln-pure rt-pure-tools

ALIEN ?= ../../build/alien
ALIEN_RUN ?= ../../build/alien-run
ALIEN_IR_VERIFY ?= ../../build/alien-ir-verify
W4_FLAGS := -DALIEN_ML_HAVE_W4A_LEAVES -DALIEN_ML_HAVE_W4B_LEAVES -DALIEN_ML_HAVE_W4C_LEAVES
W4_BUILD_SH = TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_fs_leaf_obj.aln --batch w4-batch1 --repo ../.. --out-dir "$$d" --archive "$$d/libml_w4.a" --alien "$(ALIEN)" --verifier "$(ALIEN_IR_VERIFY)" >/dev/null

# The freestanding W1C CPU leaf object (built by the top-level Makefile) that every directly compiled alien_ml_rt_lib.c needs.
CPU_LEAF_DEFS := -DALIEN_ML_HAVE_RT_OPS_LEAVES
CPU_LEAF_OBJS := build/rt_ops_plan_leaves.o

cpu-leaves:
	@$(MAKE) --no-print-directory -C ../.. ML_RT_CUTOVER=0 ml-cpu-leaves

# The Pure Alien runtime of rt_aln/, through the one set of rules in the top-level Makefile, so the
# builder invocation and its output names exist in exactly one place. These build beside the default
# artifacts and never overwrite them, and runtime-pure publishes the daemon and the shared library as
# one verified generation. They need none of the legacy C sources, the leaf objects below, or the SDK
# adapters, and the SDK adapters in turn need nothing from them: each side stays buildable on its own
# once the legacy runtime is deleted. ML_PURE_RT_DAEMON, ML_PURE_RT_LIB and ML_PURE_RT_DIR on the
# command line reach the top level as they would there, and their paths count from the repository root.
# The bridge defines the full 93-symbol contract, so all three targets build for real.
#
# rt-pure-tools comes first for all four wrappers, as an order-only prerequisite they share. Each
# wrapper is its own recursive make, and a recursive make can't see what a sibling has already built,
# so make -j rt-pure lib-pure runtime-pure would otherwise start three compiler builds into one
# build/ folder. Building the three tools once, here, leaves the wrappers with nothing to race over:
# they find the tools current and go straight to the builder, whose outputs don't overlap.
rt-pure-tools:
	@$(MAKE) --no-print-directory -C ../.. build/alien-compiler build/alien build/alien-run

rt-pure: | rt-pure-tools
	@$(MAKE) --no-print-directory -C ../.. ml-rt-pure

lib-pure: | rt-pure-tools
	@$(MAKE) --no-print-directory -C ../.. ml-lib-pure

runtime-pure: | rt-pure-tools
	@$(MAKE) --no-print-directory -C ../.. ml-runtime-pure

# The build hook alone, on isolated fixtures. The library switch suite isn't duplicated here, because
# test-ml-cpu already discovers it. The three targets above are what answer for today's runtime;
# see the top-level Makefile for why this suite is not a build of it.
test-rt-aln-pure: | rt-pure-tools
	@$(MAKE) --no-print-directory -C ../.. test-ml-rt-aln-pure

# The legacy host suites, named on purpose. Their recipes compile the C library, leaf builders and
# CUDA/cuBLAS mocks directly, so deleting those files has to delete or convert this route in the
# same wave. Nothing here is a prerequisite of runtime-pure, sdk-adapters or the root default.
test-host: test-jagged-bmm-attn test-bmm-ex test-pinned-async-lt test-sm90a-wgmma test-hopper-soc test-legacy-c-companions

# Use a private build directory so sanitizer and ordinary builds never share objects.
# The mock CUDA and cuBLAS libraries below are Pure Alien DSOs from their shared builders, so
# CPPFLAGS/CFLAGS/LDFLAGS sanitizer flags instrument the legacy C runtime and the tests, not the mocks.
# The pinned target passes --with-host-alloc because the runtime resolves cuMemHostAlloc from its mock.
test-bmm-ex: cpu-leaves
	@set -eu; \
	if ! command -v "$(firstword $(CC))" >/dev/null 2>&1; then \
		printf '[SKIP] BMM_EX: %s not found\n' '$(firstword $(CC))'; exit 0; \
	fi; \
	if [ "$$(uname -s)" != Linux ]; then printf '[SKIP] BMM_EX mock CUDA requires Linux\n'; exit 0; fi; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] BMM_EX: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	d=$$(cd -P -- "$$(mktemp -d)" && pwd -P); trap 'rm -rf -- "$$d"' EXIT; \
	TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib --lib-dir kernels kernels/emit_ml_ptx.aln --out-dir "$$d"; \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --with-hsoc; \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --leaf mock_libcublas_fs; \
	w2f=$$(TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_fs_leaf_obj.aln --batch-w2 w2 --repo-root ../.. --out-dir "$$d" --alien "$(ALIEN)" --verifier "$(ALIEN_IR_VERIFY)"); \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --leaf mock_libcuda_fs; \
	$(W4_BUILD_SH); \
	flags='-std=c11 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror'; \
	$(CC) $(CPPFLAGS) $(CFLAGS) $$flags $(CPU_LEAF_DEFS) -DALIEN_ML_WITH_HOPPER_SOC -DALIEN_ML_HAVE_GENERATED_PTX $(W4_FLAGS) -I"$$d" -fPIC -shared -fvisibility=hidden $(LDFLAGS) \
		alien_ml_rt_lib.c rt_cuda_hopper_soc.c "$$d/rt_dlpack_leaves.o" "$$d/rt_dw_stream_leaves.o" "$$d/rt_hopper_soc_leaves.o" $$w2f $(CPU_LEAF_OBJS) "$$d/libml_w4.a" -Wl,--exclude-libs,libml_w4.a -o "$$d/libalien_ml_rt.so" -pthread -ldl -lm $(LDLIBS); \
	"$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_mock_libcuda.aln --repo ../.. --alien "$(ALIEN)" --alien-run "$(ALIEN_RUN)" --out "$$d/mock_libcuda.so"; \
	"$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_mock_libcublas.aln --repo ../.. --alien "$(ALIEN)" --alien-run "$(ALIEN_RUN)" --out "$$d/libmock_cublas.so"; \
	"$(ALIEN)" -O2 --lib-dir ../../lib --file ../../tests/ml/ffi/m15_bmm_ex_ffi_test.aln \
		--out-obj "$$d/test_rt_bmm_ex.o"; \
	$(CC) $(CFLAGS) $(LDFLAGS) "$$d/test_rt_bmm_ex.o" -L"$$d" -Wl,-rpath,"$$d" \
		-lalien_ml_rt -lmock_cublas -pthread -ldl -lm $(LDLIBS) -o "$$d/test_rt_bmm_ex"; \
	LD_LIBRARY_PATH="$$d$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" \
		"$$d/test_rt_bmm_ex" "$$d/mock_libcuda.so" "$$d/libmock_cublas.so" "$$d/cublas.log"

test-jagged-bmm-attn:
	@set -eu; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] jagged-bmm-attn: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	JBA_CC='$(subst ','\'',$(CC))' \
		JBA_CPPFLAGS='$(subst ','\'',$(CPPFLAGS))' \
		JBA_CFLAGS='$(subst ','\'',$(CFLAGS))' \
		JBA_LDFLAGS='$(subst ','\'',$(LDFLAGS))' \
		JBA_LDLIBS='$(subst ','\'',$(LDLIBS))' \
		ALIEN_BIN="$(ALIEN)" ALIEN_RUN_BIN="$(ALIEN_RUN)" \
		"$(ALIEN_RUN)" --lib-dir ../../lib ../../tests/ml/ffi/m17_jagged_bmm_attn_ffi_test.aln

test-pinned-async-lt: cpu-leaves
	@set -eu; \
	if ! command -v "$(firstword $(CC))" >/dev/null 2>&1; then \
		printf '[SKIP] pinned-async-lt: %s not found\n' '$(firstword $(CC))'; exit 0; \
	fi; \
	if [ "$$(uname -s)" != Linux ]; then printf '[SKIP] pinned-async-lt mock CUDA requires Linux\n'; exit 0; fi; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] pinned-async-lt: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	d=$$(cd -P -- "$$(mktemp -d)" && pwd -P); trap 'rm -rf -- "$$d"' EXIT; \
	TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib --lib-dir kernels kernels/emit_ml_ptx.aln --out-dir "$$d"; \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --with-hsoc; \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --leaf mock_libcublas_fs; \
	w2f=$$(TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_fs_leaf_obj.aln --batch-w2 w2 --repo-root ../.. --out-dir "$$d" --alien "$(ALIEN)" --verifier "$(ALIEN_IR_VERIFY)"); \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --leaf mock_libcuda_fs; \
	$(W4_BUILD_SH); \
	flags='-std=c11 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror'; \
	$(CC) $(CPPFLAGS) $(CFLAGS) $$flags $(CPU_LEAF_DEFS) -DALIEN_ML_WITH_HOPPER_SOC -DALIEN_ML_HAVE_GENERATED_PTX $(W4_FLAGS) -I"$$d" -fPIC -shared -fvisibility=hidden $(LDFLAGS) \
		alien_ml_rt_lib.c rt_cuda_hopper_soc.c "$$d/rt_dlpack_leaves.o" "$$d/rt_dw_stream_leaves.o" "$$d/rt_hopper_soc_leaves.o" $$w2f $(CPU_LEAF_OBJS) "$$d/libml_w4.a" -Wl,--exclude-libs,libml_w4.a -o "$$d/libalien_ml_rt.so" -pthread -ldl -lm $(LDLIBS); \
	"$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_mock_libcuda.aln --repo ../.. --alien "$(ALIEN)" --alien-run "$(ALIEN_RUN)" --with-host-alloc --out "$$d/libmock_cuda.so"; \
	"$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_mock_libcublas.aln --repo ../.. --alien "$(ALIEN)" --alien-run "$(ALIEN_RUN)" --out "$$d/mock_libcublas.so"; \
	"$(ALIEN)" -O2 --lib-dir ../../lib --file ../../tests/ml/ffi/m15_pinned_async_lt_ffi_test.aln \
		--out-obj "$$d/test_rt_pinned_async_lt.o"; \
	$(CC) $(CFLAGS) $(LDFLAGS) "$$d/test_rt_pinned_async_lt.o" -L"$$d" -Wl,-rpath,"$$d" \
		-lalien_ml_rt -lmock_cuda -pthread -ldl -lm $(LDLIBS) -o "$$d/test_rt_pinned_async_lt"; \
	LD_LIBRARY_PATH="$$d$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" \
		"$$d/test_rt_pinned_async_lt" "$$d/libmock_cuda.so" "$$d/mock_libcublas.so" "$$d/cuda.log"

test-sm90a-wgmma: cpu-leaves
	@set -eu; \
	if ! command -v "$(firstword $(CC))" >/dev/null 2>&1; then \
		printf '[SKIP] sm90a-wgmma: %s not found\n' '$(firstword $(CC))'; exit 0; \
	fi; \
	if [ "$$(uname -s)" != Linux ]; then printf '[SKIP] sm90a-wgmma mock CUDA requires Linux\n'; exit 0; fi; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] sm90a-wgmma: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	d=$$(cd -P -- "$$(mktemp -d)" && pwd -P); trap 'rm -rf -- "$$d"' EXIT; \
	TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib hopper/emit_hopper_soc_ptx.aln --emit-c "$$d/rt_cuda_hopper_soc_ptx.c"; \
	TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib --lib-dir kernels kernels/emit_ml_ptx.aln --out-dir "$$d"; \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --with-hsoc; \
	w2f=$$(TMPDIR="$$d" "$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_fs_leaf_obj.aln --batch-w2 w2 --repo-root ../.. --out-dir "$$d" --alien "$(ALIEN)" --verifier "$(ALIEN_IR_VERIFY)"); \
	"$(ALIEN_RUN)" --lib-dir ../../lib build_rt_lib_leaves.aln --repo ../.. --alien "$(ALIEN)" --out-dir "$$d" --leaf mock_libcuda_fs; \
	$(W4_BUILD_SH); \
	flags='-std=c11 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror'; \
	$(CC) $(CPPFLAGS) $(CFLAGS) $$flags $(CPU_LEAF_DEFS) -DALIEN_ML_WITH_HOPPER_SOC -DRT_HSOC_HAVE_GENERATED_PTX -DALIEN_ML_HAVE_GENERATED_PTX $(W4_FLAGS) -I"$$d" -fPIC -shared -fvisibility=hidden $(LDFLAGS) \
		alien_ml_rt_lib.c rt_cuda_hopper_soc.c "$$d/rt_dlpack_leaves.o" "$$d/rt_dw_stream_leaves.o" "$$d/rt_hopper_soc_leaves.o" $$w2f $(CPU_LEAF_OBJS) "$$d/libml_w4.a" -Wl,--exclude-libs,libml_w4.a -o "$$d/libalien_ml_rt.so" -pthread -ldl -lm $(LDLIBS); \
	"$(ALIEN_RUN)" --lib-dir ../../lib kernels/build_mock_libcuda.aln --repo ../.. --alien "$(ALIEN)" --alien-run "$(ALIEN_RUN)" --out "$$d/mock_libcuda.so"; \
	"$(ALIEN)" -O2 --lib-dir ../../lib --file ../../tests/ml/ffi/m17_sm90a_wgmma_cabi_test.aln \
		--out-obj "$$d/test_rt_sm90a_wgmma.o"; \
	$(CC) $(CFLAGS) $(LDFLAGS) "$$d/test_rt_sm90a_wgmma.o" \
		-L"$$d" -lalien_ml_rt -Wl,-rpath,"$$d" -o "$$d/test_rt_sm90a_wgmma" -pthread -ldl -lm $(LDLIBS); \
	WGMMA_TEST_TMPDIR="$$d" LD_LIBRARY_PATH="$$d$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" \
		"$$d/test_rt_sm90a_wgmma" "$$d/mock_libcuda.so"; \
	ALIEN_RUN_BIN="$(ALIEN_RUN)" "$(ALIEN_RUN)" --lib-dir ../../lib ../../tests/ml/ffi/m17_sm90a_wgmma_ffi_test.aln; \
	WGMMA_CC='$(subst ','\'',$(CC))' \
		WGMMA_CPPFLAGS='$(subst ','\'',$(CPPFLAGS))' \
		WGMMA_CFLAGS='$(subst ','\'',$(CFLAGS))' \
		WGMMA_LDFLAGS='$(subst ','\'',$(LDFLAGS))' \
		WGMMA_LDLIBS='$(subst ','\'',$(LDLIBS))' \
		WGMMA_DENSE_PROBE_DIR="$$d" \
		"$(ALIEN_RUN)" --lib-dir ../../lib ../../tests/ml/ffi/m17_sm90a_wgmma_ffi_legacy_c_test.aln

test-hopper-soc:
	@set -eu; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] hopper-soc: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	HSOC_CC='$(subst ','\'',$(CC))' \
		HSOC_CPPFLAGS='$(subst ','\'',$(CPPFLAGS))' \
		HSOC_CFLAGS='$(subst ','\'',$(CFLAGS))' \
		HSOC_LDFLAGS='$(subst ','\'',$(LDFLAGS))' \
		HSOC_LDLIBS='$(subst ','\'',$(LDLIBS))' \
		ALIEN_BIN="$(ALIEN)" ALIEN_RUN_BIN="$(ALIEN_RUN)" \
		"$(ALIEN_RUN)" --lib-dir ../../lib ../../tests/ml/ffi/m30_hopper_soc_ffi_test.aln; \
	HSOC_CC='$(subst ','\'',$(CC))' \
		HSOC_CPPFLAGS='$(subst ','\'',$(CPPFLAGS))' \
		HSOC_CFLAGS='$(subst ','\'',$(CFLAGS))' \
		HSOC_LDFLAGS='$(subst ','\'',$(LDFLAGS))' \
		HSOC_LDLIBS='$(subst ','\'',$(LDLIBS))' \
		ALIEN_BIN="$(ALIEN)" ALIEN_RUN_BIN="$(ALIEN_RUN)" \
		"$(ALIEN_RUN)" --lib-dir ../../lib ../../tests/ml/ffi/m30_hopper_soc_ffi_legacy_c_test.aln

# The legacy C halves of the seven companion suites the Phase 3 split divided, apart from the Hopper SoC
# half that test-hopper-soc runs beside its retained PTX packs. test-host runs all of them, so no C-ABI,
# C-trace or leaf check stops executing before the cutover deletes its subject. The suites expect the
# repository root, so the recipe resolves both tools before it goes there. Four of them start a daemon or
# link mock CUDA, which needs Linux, as the mock targets above already say; the other two decide for
# themselves which hosts they support.
test-legacy-c-companions:
	@set -eu; \
	if [ ! -x "$(ALIEN)" ] || [ ! -x "$(ALIEN_RUN)" ]; then printf '[SKIP] legacy-c-companions: %s/%s not found (build alien first)\n' '$(ALIEN)' '$(ALIEN_RUN)'; exit 0; fi; \
	alien="$(ALIEN)"; case "$$alien" in /*) ;; *) alien="$$PWD/$$alien" ;; esac; \
	arun="$(ALIEN_RUN)"; case "$$arun" in /*) ;; *) arun="$$PWD/$$arun" ;; esac; \
	cd ../..; export ALIEN_BIN="$$alien" ALIEN_RUN_BIN="$$arun"; \
	"$$arun" --lib-dir lib tests/ml/core/m15_wave3_fs_leaves_legacy_c_test.aln; \
	"$$arun" --lib-dir lib --lib-dir tests/ml/ffi tests/ml/ffi/cuda_leaves/m18_c7d_dw_stream_hsoc_legacy_c_test.aln; \
	if [ "$$(uname -s)" != Linux ]; then \
		printf '[SKIP] m10, flash trace, m16 and m17 legacy C suites: their daemon and mock CUDA need Linux\n'; exit 0; \
	fi; \
	"$$alien" -O1 --lib-dir lib --lib-dir tests/ml/core --file tests/ml/core/regressions/m10_bug_swarm_opus4_r20_legacy_c_test.aln --run main; \
	"$$arun" --lib-dir lib --lib-dir tests/ml/ffi tests/ml/ffi/cuda_leaves/m18_flash_xform_trace_legacy_c_test.aln; \
	"$$arun" --lib-dir lib tests/ml/ffi/m16_swish_ln_ffi_legacy_c_test.aln; \
	"$$arun" --lib-dir lib tests/ml/ffi/m17_sm90a_wgmma_ffi_legacy_c_test.aln

# The SDK adapters that stay in C and Objective-C (rt_vulkan_ops.{c,h}, rt_vulkan_spirv.h, rt_metal_ops.{m,h}), each
# linked with its freestanding Alien helpers from rt_aln/core and the shader overlay the Alien emitters write. No
# other file in ext/ml is used, and an unresolved helper fails the link. The helpers stay hidden in both libraries.
# Off macOS the Metal library holds the stubs that report an unavailable backend.
SDK_OUT ?= build/sdk-adapters
SDK_CFLAGS ?= -O2
SDK_MINOS ?= 14.0
SDK_OS := $(shell uname -s)
SDK_ARCH := $(patsubst arm64,aarch64,$(shell uname -m))
SDK_TARGET_ARCH := $(patsubst arm64,aarch64,$(SDK_ARCH))
SDK_EMPTY :=
SDK_SPACE := $(SDK_EMPTY) $(SDK_EMPTY)
SDK_NON_SDK_GOALS := test-host test-jagged-bmm-attn test-bmm-ex test-pinned-async-lt test-sm90a-wgmma test-hopper-soc test-legacy-c-companions cpu-leaves rt-pure lib-pure runtime-pure test-rt-aln-pure rt-pure-tools
sdk_q = $(subst ','\'',$(1))
# A bare tool name is looked up on PATH, because a prerequisite has to be a file.
sdk_find = $(if $(findstring /,$(1)),$(1),$(shell command -v '$(call sdk_q,$(1))' 2>/dev/null))
ALIEN_RESOLVED := $(call sdk_find,$(ALIEN))
ALIEN_RUN_RESOLVED := $(call sdk_find,$(ALIEN_RUN))
SDK_CONFIG_STAMP := $(SDK_OUT)/.sdk_config.stamp
SDK_OUT_Q := $(call sdk_q,$(SDK_OUT))
SDK_STAMP_Q := $(call sdk_q,$(SDK_CONFIG_STAMP))
# Checksums of both tools and of the ones they run, which sit next to their real path. That path may hold spaces.
SDK_TOOL_SUM = a='$(call sdk_q,$(realpath $(ALIEN_RESOLVED)))'; r='$(call sdk_q,$(realpath $(ALIEN_RUN_RESOLVED)))'; \
	for d in "$${a%/*}" "$${r%/*}"; do cksum "$$d/alien" "$$d/alien-compiler" "$$d/alien-ir-verify"; done 2>/dev/null; cksum "$$a" "$$r" 2>/dev/null
SDK_CFG_WRITE = mkdir -p -- '$(SDK_OUT_Q)' && tmp=$$(mktemp '$(SDK_STAMP_Q).tmp.XXXXXX') && trap 'rm -f -- "$$tmp"' EXIT && printf '%s\n' '$(SDK_CFG_Q)' > "$$tmp" && if ! cmp -s -- "$$tmp" '$(SDK_STAMP_Q)' 2>/dev/null; then mv -f -- "$$tmp" '$(SDK_STAMP_Q)'; fi
ifneq ($(filter-out $(SDK_NON_SDK_GOALS),$(MAKECMDGOALS)),)
$(if $(strip $(SDK_OUT)),,$(error SDK_OUT must not be empty))
$(if $(or $(findstring $(SDK_SPACE),$(SDK_OUT)),$(word 2,$(SDK_OUT))),$(error SDK_OUT must not contain whitespace: '$(SDK_OUT)'))
$(if $(or $(findstring $(SDK_SPACE),$(ALIEN)),$(word 2,$(ALIEN))),$(error ALIEN must not contain whitespace: '$(ALIEN)'))
$(if $(or $(findstring $(SDK_SPACE),$(ALIEN_RUN)),$(word 2,$(ALIEN_RUN))),$(error ALIEN_RUN must not contain whitespace: '$(ALIEN_RUN)'))
$(if $(findstring /,$(ALIEN_RESOLVED)),,$(error ALIEN not found on PATH: '$(ALIEN)'))
$(if $(findstring /,$(ALIEN_RUN_RESOLVED)),,$(error ALIEN_RUN not found on PATH: '$(ALIEN_RUN)'))
$(if $(word 2,$(ALIEN_RESOLVED)),$(error ALIEN must not contain whitespace: '$(ALIEN_RESOLVED)'))
$(if $(word 2,$(ALIEN_RUN_RESOLVED)),$(error ALIEN_RUN must not contain whitespace: '$(ALIEN_RUN_RESOLVED)'))
ifeq ($(SDK_OS),Darwin)
ifeq ($(filter aarch64 arm64,$(SDK_ARCH)),)
$(error Metal SDK adapter requires Apple Silicon (arm64/aarch64) on Darwin, got SDK_ARCH=$(SDK_ARCH))
endif
endif
SDK_CONFIG_STR := CC=$(CC)|CPPFLAGS=$(CPPFLAGS)|CFLAGS=$(SDK_CFLAGS)|USER_CFLAGS=$(CFLAGS)|LDFLAGS=$(LDFLAGS)|OS=$(SDK_OS)|ARCH=$(SDK_TARGET_ARCH)|MINOS=$(SDK_MINOS)|TOOLS=$(shell $(SDK_TOOL_SUM))
SDK_CFG_Q := $(call sdk_q,$(SDK_CONFIG_STR))
# Only compare here. The stamp's own rule writes it, so make -n sees a changed config too.
SDK_CFG_STALE := $(shell printf '%s\n' '$(SDK_CFG_Q)' | cmp -s - '$(SDK_STAMP_Q)' 2>/dev/null || echo sdk-config-changed)
endif
SDK_DEFS := -DALIEN_ML_HAVE_VULKAN_OPS_LEAVES -DALIEN_ML_HAVE_W5A_LEAVES -DALIEN_ML_HAVE_C1_METAL_LEAVES -DALIEN_ML_HAVE_GENERATED_SPIRV -DALIEN_ML_HAVE_GENERATED_MSL
SDK_CC = $(CC) $(CPPFLAGS) $(SDK_CFLAGS) $(CFLAGS) $(SDK_MIN) -std=c11 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror -fPIC $(SDK_DEFS) -I"$(SDK_OUT)" -I.
SDK_LD = $(CC) $(SDK_CFLAGS) $(CFLAGS) $(LDFLAGS)
SDK_EMIT = "$(ALIEN_RUN_RESOLVED)" --lib-dir ../../lib --lib-dir kernels kernels/emit_shaders_cli.aln --out-dir
# The tools run others that sit next to their real path, so replacing one of those rebuilds too. Make splits words at
# spaces, so a space in that path becomes the wildcard ?, which make expands to the file.
SDK_TOOL_DIRS := $(sort $(foreach t,$(ALIEN_RESOLVED) $(ALIEN_RUN_RESOLVED),$(dir $(t) $(subst $(SDK_SPACE),?,$(realpath $(t))))))
ALIEN_COMPILER_DEP := $(foreach d,$(SDK_TOOL_DIRS),$(foreach f,alien alien-compiler alien-ir-verify,$(if $(wildcard $(d)$(f)),$(d)$(f))))
SDK_SHADER_DEPS := kernels/TOPIC-FOLDERS kernels/emit_shaders_cli.aln \
	kernels/emit_llm_mods/emit_ml_ptx_path.aln kernels/emit_llm_mods/emit_metal_msl.aln \
	kernels/emit_vision_mods/emit_vulkan_spirv.aln kernels/emit_vision_mods/emit_vulkan_spirv_core.aln \
	../../lib/sh.aln ../../lib/str.aln $(ALIEN_RUN_RESOLVED) $(ALIEN_RESOLVED) $(ALIEN_COMPILER_DEP) Makefile
ifeq ($(SDK_OS),Darwin)
SDK_TARGET := $(SDK_TARGET_ARCH)-apple-darwin --minos $(SDK_MINOS)
SDK_SO := dylib
SDK_MIN := -mmacosx-version-min=$(SDK_MINOS)
SDK_VULKAN_LINK := -dynamiclib $(SDK_MIN)
SDK_METAL_LINK := $(SDK_VULKAN_LINK) -framework Metal -framework Foundation
SDK_METAL_CC := -fobjc-arc
else
SDK_TARGET := $(SDK_TARGET_ARCH)-linux
SDK_SO := so
SDK_MIN :=
SDK_VULKAN_LINK := -shared -Wl,--no-undefined -ldl
SDK_METAL_LINK := -shared -Wl,--no-undefined
SDK_METAL_CC := -x c
endif
SDK_LIBS := $(SDK_OUT)/libalien_ml_vulkan.$(SDK_SO) $(SDK_OUT)/libalien_ml_metal.$(SDK_SO)

sdk-adapters: $(SDK_LIBS)

$(SDK_CONFIG_STAMP): $(SDK_CFG_STALE)
	@$(SDK_CFG_WRITE)

$(SDK_OUT)/%_as_helpers.o: rt_aln/core/%_as_helpers.als $(ALIEN_RESOLVED) $(ALIEN_COMPILER_DEP) Makefile $(SDK_CONFIG_STAMP)
	@mkdir -p "$(SDK_OUT)"
	"$(ALIEN_RESOLVED)" --alien-s --hidden --target $(SDK_TARGET) --verify-ir --file $< --out-obj $@

$(SDK_OUT)/rt_vulkan_spirv_gen.h: $(SDK_SHADER_DEPS) $(SDK_CONFIG_STAMP)
	@set -eu; mkdir -p -- "$(SDK_OUT)"; \
	tmp=$$(mktemp -d "$(SDK_OUT)/.gen.XXXXXX"); \
	tmph="$@.tmp.$$$$"; \
	trap 'rm -rf -- "$$tmp" "$$tmph"' EXIT; \
	$(SDK_EMIT) "$$tmp" --only vulkan-spirv; \
	mv -f -- "$$tmp/$(@F)" "$$tmph"; \
	mv -f -- "$$tmph" "$@"

$(SDK_OUT)/rt_metal_msl_gen.h: $(SDK_SHADER_DEPS) $(SDK_CONFIG_STAMP)
	@set -eu; mkdir -p -- "$(SDK_OUT)"; \
	tmp=$$(mktemp -d "$(SDK_OUT)/.gen.XXXXXX"); \
	tmph="$@.tmp.$$$$"; \
	trap 'rm -rf -- "$$tmp" "$$tmph"' EXIT; \
	$(SDK_EMIT) "$$tmp" --only metal-msl; \
	mv -f -- "$$tmp/$(@F)" "$$tmph"; \
	mv -f -- "$$tmph" "$@"

$(SDK_OUT)/rt_vulkan_ops.o: rt_vulkan_ops.c rt_vulkan_ops.h rt_vulkan_spirv.h $(SDK_OUT)/rt_vulkan_spirv_gen.h $(SDK_CONFIG_STAMP)
	$(SDK_CC) -c $< -o $@

$(SDK_OUT)/rt_metal_ops.o: rt_metal_ops.m rt_metal_ops.h $(SDK_OUT)/rt_metal_msl_gen.h $(SDK_CONFIG_STAMP)
	$(SDK_CC) $(SDK_METAL_CC) -c $< -o $@

$(SDK_OUT)/libalien_ml_vulkan.$(SDK_SO): $(SDK_OUT)/rt_vulkan_ops.o $(SDK_OUT)/vulkan_as_helpers.o $(SDK_CONFIG_STAMP)
	$(SDK_LD) $(filter %.o,$^) $(SDK_VULKAN_LINK) -o $@

$(SDK_OUT)/libalien_ml_metal.$(SDK_SO): $(SDK_OUT)/rt_metal_ops.o $(SDK_OUT)/metal_as_helpers.o $(SDK_CONFIG_STAMP)
	$(SDK_LD) $(filter %.o,$^) $(SDK_METAL_LINK) -o $@
