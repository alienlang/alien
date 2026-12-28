# AlienTrain-GPU: 100% Pure-Alien PTX 7.8/8.5 + Pure-Alien Host Engine (CUDA Driver API only)
CUDA_ROOT ?= /usr/local/cuda
CUDA_LIB ?= $(CUDA_ROOT)/lib64
CUDA_STUBS ?= $(CUDA_LIB)/stubs
CUDA_RPATH_FLAGS ?=
PTXAS ?= $(CUDA_ROOT)/bin/ptxas
CUDA_LIBS ?= -lcuda -lcublasLt
SANITIZER ?= $(CUDA_ROOT)/compute-sanitizer/compute-sanitizer
EXTRA_LDFLAGS ?=

ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR ?= ../../../lib
LEAF_BUILDER ?= ../kernels/build_fs_leaf_obj.aln
CC ?= cc
AR ?= ar

AT_PTX_SRCS := $(ALIEN_LIB_DIR)/common_util.aln $(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_common.aln \
               $(ALIEN_LIB_DIR)/ml/cuda_ptx_util.aln \
               $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_core.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_norm.aln \
               $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_loss_opt.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa2_fwd.aln \
               $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa2_bwd.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fp8.aln \
               $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa3_sm90.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_all.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa2_sm80_opt.aln

AT_ENG_SRCS := at_cuda_ffi.aln at_state.aln at_gemm.aln at_step_setup.aln \
               at_step.aln train_planner_core.aln at_ops.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa2_sm80_opt.aln at_engine.aln

LEAF_LIB_DEPS := $(ALIEN_LIB_DIR)/sh.aln $(ALIEN_LIB_DIR)/str.aln $(ALIEN_LIB_DIR)/devtools/mod_path.aln

HEADERS := alien_train_cuda.h

ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
ALIEN_RUN_DEP := $(if $(findstring /,$(ALIEN_RUN)),$(ALIEN_RUN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_RUN)" ] && [ -x "$$d/$(ALIEN_RUN)" ]; then printf '%s' "$$d/$(ALIEN_RUN)"; break; fi; done),))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
LEAF_TOOL_KEY := $(ALIEN_DEP)|$(or $(ALIEN_RUN_DEP),$(ALIEN_RUN))|$(VERIFIER_DEP)
LEAF_TOOL_STAMP := .at_arena_leaves.tools

.PHONY: all c11-check host-whitebox smoke-compile test-pure-aln arena-layout test-host spill-gate smoke sanitize gate-a aln clean force-leaf-tools

all: c11-check spill-gate libalien_train_cuda.a libalien_train_cuda.so test_at_smoke

force-leaf-tools:

$(LEAF_TOOL_STAMP): force-leaf-tools
	@set -eu; cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(LEAF_TOOL_KEY)" ]; then printf '%s' "$(LEAF_TOOL_KEY)" > "$@"; fi

at_arena_leaves.o: at_arena_leaves.aln $(LEAF_BUILDER) $(LEAF_LIB_DEPS) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(LEAF_TOOL_STAMP)
	@set -eu; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src at_arena_leaves.aln --quoted-def xa-at-arena-leaves-src --out "$@" \
	  --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"

c11-check: alien_train_cuda.h
	@printf '#include "alien_train_cuda.h"\nint main(void){return 0;}\n' \
	  | $(CC) -std=c11 -Wall -Wextra -Werror -pedantic -I. -x c - -lm -o .c11_check_bin
	@rm -f .c11_check_bin
	@echo "[PASS] C11 -Wall -Wextra -Werror -pedantic header check"

host-whitebox: test_at_host_whitebox.aln at_arena_leaves.aln $(LEAF_BUILDER) $(LEAF_LIB_DEPS) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP)
	@set -eu; \
	trap 'rm -f .host_whitebox_bin .host_leaves.o .host_whitebox.o' EXIT; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src at_arena_leaves.aln --quoted-def xa-at-arena-leaves-src --out .host_leaves.o \
	  --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"; \
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --out-obj .host_whitebox.o --file test_at_host_whitebox.aln; \
	$(CC) $(CFLAGS) -O1 -g .host_whitebox.o .host_leaves.o -lm -o .host_whitebox_bin; \
	./.host_whitebox_bin

test-pure-aln:
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) test_pure_aln.aln

# GPU-independent compile gate: test_at_smoke.aln must always compile on CPU-only hosts (object discarded).
smoke-compile: test_at_smoke.aln $(ALIEN_DEP)
	@set -eu; t=$$(mktemp -d); trap 'rm -rf "$$t"' EXIT; \
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --out-obj "$$t/test_at_smoke.o" --file test_at_smoke.aln; \
	echo "[PASS] test_at_smoke.aln compiles (GPU-independent gate)"

# The layout test that replaced the deleted C wrapper witness runs from the repository
# root, with PATH tool names already resolved by the *_DEP lookups above.
arena-layout: $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP)
	@set -eu; cd ../../..; \
	ALIEN="$(abspath $(ALIEN_DEP))" ALIEN_RUN="$(abspath $(or $(ALIEN_RUN_DEP),$(ALIEN_RUN)))" \
	ALIEN_IR_VERIFY="$(abspath $(VERIFIER_DEP))" CC="$(CC)" \
	"$(abspath $(or $(ALIEN_RUN_DEP),$(ALIEN_RUN)))" --lib-dir lib tests/ml/llm/at_arena_layout_test.aln

test-host: c11-check host-whitebox arena-layout test-pure-aln smoke-compile

at_engine.o: $(AT_ENG_SRCS) $(AT_PTX_SRCS) $(ALIEN_DEP)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix at_ --lib-dir "$(ALIEN_LIB_DIR)" \
	  --out-obj "$@" --file at_engine.aln

at_cu_drv.o: ../hopper/h100_cu_driver.c
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o "$@"

spill-gate: emit_train_ptx.aln $(AT_PTX_SRCS) $(ALIEN_RUN_DEP)
	@set -eu; \
	if [ ! -x "$(PTXAS)" ] && ! command -v "$(PTXAS)" >/dev/null 2>&1; then \
	  echo "FAIL: ptxas not found at $(PTXAS); set PTXAS=/path/to/ptxas" >&2; exit 1; \
	fi; \
	trap 'rm -f .tr_m1.ptx .tr_m2.ptx .tr_m3.ptx .tr_m4.ptx .tr_*.cubin .tr_*.log' EXIT; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_train_ptx.aln core .tr_m1.ptx; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_train_ptx.aln fa2 .tr_m2.ptx; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_train_ptx.aln fp8 .tr_m3.ptx; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_train_ptx.aln fa3_sm90 .tr_m4.ptx; \
	check_one() { \
	  "$(PTXAS)" -O3 -arch="$$1" -v "$$2" -o "$$3" > "$$4" 2>&1; \
	  zs=$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' "$$4"); \
	  sf=$$(grep -Ec 'bytes stack frame' "$$4"); \
	  nw=$$(grep -Eci 'ptxas warning|warning :' "$$4" || true); \
	  if [ "$$zs" -ne "$$5" ] || [ "$$sf" -ne "$$5" ] || [ "$$nw" -ne 0 ]; then \
	    echo "FAIL: spill-gate $$1 $$2 got $$zs/$$sf warn=$$nw want $$5/$$5 warn=0" >&2; cat "$$4" >&2; exit 1; \
	  fi; \
	}; \
	check_one sm_80 .tr_m1.ptx .tr_m1_80.cubin .tr_m1_80.log 30; \
	check_one sm_90a .tr_m1.ptx .tr_m1_90a.cubin .tr_m1_90a.log 30; \
	check_one sm_80 .tr_m2.ptx .tr_m2_80.cubin .tr_m2_80.log 12; \
	check_one sm_90a .tr_m2.ptx .tr_m2_90a.cubin .tr_m2_90a.log 12; \
	check_one sm_90a .tr_m3.ptx .tr_m3_90a.cubin .tr_m3_90a.log 11; \
	check_one sm_90a .tr_m4.ptx .tr_m4_90a.cubin .tr_m4_90a.log 7; \
	echo "[PASS] Spill gate: 102/102 kernel-arch builds verified (0 stack, 0 spill stores, 0 spill loads across 60 Pure-Alien kernels on sm_80 & sm_90a)"

libalien_train_cuda.a: at_engine.o at_cu_drv.o at_arena_leaves.o
	$(AR) rcs $@ at_engine.o at_cu_drv.o at_arena_leaves.o

libalien_train_cuda.so: at_engine.o at_cu_drv.o at_arena_leaves.o at_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_train_cuda.so \
	  -Wl,--version-script=at_exports.map \
	  at_engine.o at_cu_drv.o at_arena_leaves.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -L$(CUDA_STUBS) $(CUDA_RPATH_FLAGS) $(CUDA_LIBS) -lpthread -ldl -lm -o $@

test_at_smoke.o: test_at_smoke.aln $(ALIEN_DEP)
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --out-obj "$@" --file test_at_smoke.aln

test_at_smoke: test_at_smoke.o libalien_train_cuda.so
	$(CC) -O2 test_at_smoke.o -L. -lalien_train_cuda $(EXTRA_LDFLAGS) -Wl,-rpath,'$$ORIGIN' \
	  -Wl,-rpath-link,$(CUDA_LIB) -Wl,--allow-shlib-undefined $(CUDA_RPATH_FLAGS) -lm -lpthread -ldl -o $@

smoke: test_at_smoke
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" ./test_at_smoke

GATE_A := ../../../bench/ml/train
GATE_A_CORE := ../../../bench/ml/diffusion/bench_h100_synthetic_core.aln
# The gate imports the synthetic core, sh, sjson and str; the core and sjson pull in the rest.
GATE_A_DEPS := $(GATE_A)/gate_a_parity.aln $(GATE_A_CORE) $(addprefix $(ALIEN_LIB_DIR)/,sh.aln sjson.aln str.aln result.aln json_scan.aln internal_util.aln)
gate_a_parity: $(GATE_A_DEPS) $(ALIEN_DEP)
	$(ALIEN) -O2 --lib-dir $(ALIEN_LIB_DIR) --lib-dir ../../../bench/ml/diffusion --out-obj gate_a_parity.o --file $(GATE_A)/gate_a_parity.aln
	$(CC) -O2 gate_a_parity.o -ldl -lpthread -lm -o $@

# Needs a CUDA device and a python3 with PyTorch, which holds the reference model.
gate-a: gate_a_parity libalien_train_cuda.so
	cd ../../.. && LD_LIBRARY_PATH="$(if $(filter /%,$(CUDA_LIB)),,$(CURDIR)/)$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" exec ./ext/ml/train/gate_a_parity --lib ext/ml/train/libalien_train_cuda.so

sanitize: test_at_smoke
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool memcheck --error-exitcode=1 ./test_at_smoke
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool racecheck --error-exitcode=1 ./test_at_smoke
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool synccheck --error-exitcode=1 ./test_at_smoke
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool initcheck --error-exitcode=1 ./test_at_smoke

aln: libalien_train_cuda.a
	"$(ALIEN)" --lib-dir "$(ALIEN_LIB_DIR)" --file alien_train.aln --out-obj alien_train.o
	$(CC) -O2 alien_train.o libalien_train_cuda.a \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -L$(CUDA_STUBS) $(CUDA_RPATH_FLAGS) $(CUDA_LIBS) -lm -lpthread -ldl -o alien-train
	rm -f alien_train.o
	cp -f alien-train alien-train-stripped
	strip --strip-unneeded alien-train-stripped || true

clean:
	rm -f at_engine.o at_cu_drv.o at_arena_leaves.o alien_train.o libalien_train_cuda.a libalien_train_cuda.so test_at_smoke test_at_smoke.o \
	      alien-train alien-train-stripped gate_a_parity gate_a_parity.o .ptxas.log .c11_check_bin .host_whitebox_bin .host_whitebox.o .at_arena_leaves.mir $(LEAF_TOOL_STAMP)
