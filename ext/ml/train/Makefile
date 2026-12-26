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
               $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_fa3_sm90.aln $(ALIEN_LIB_DIR)/ptx_models_mods/train_ptx_all.aln

AT_ENG_SRCS := at_cuda_ffi.aln at_state.aln at_gemm.aln at_step_setup.aln \
               at_step.aln at_ops.aln at_engine.aln

LEAF_LIB_DEPS := $(ALIEN_LIB_DIR)/sh.aln $(ALIEN_LIB_DIR)/str.aln

HEADERS := alien_train_cuda.h at_arena_manifest.h

ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
ALIEN_RUN_DEP := $(if $(findstring /,$(ALIEN_RUN)),$(ALIEN_RUN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_RUN)" ] && [ -x "$$d/$(ALIEN_RUN)" ]; then printf '%s' "$$d/$(ALIEN_RUN)"; break; fi; done),))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
LEAF_TOOL_KEY := $(ALIEN_DEP)|$(or $(ALIEN_RUN_DEP),$(ALIEN_RUN))|$(VERIFIER_DEP)
LEAF_TOOL_STAMP := .at_arena_leaves.tools

.PHONY: all c11-check host-whitebox c-wrapper-witness smoke-compile test-pure-aln test-host spill-gate smoke sanitize aln clean force-leaf-tools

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

c11-check: alien_train_cuda.h at_arena_manifest.h
	@printf '#include "alien_train_cuda.h"\n#include "at_arena_manifest.h"\nint main(void){return 0;}\n' \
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

# Zero-tracked-C witness: an inline probe compiles the real at_arena_manifest.h C-ABI wrappers (at_carve_u64,
# at_compute_plan_impl) against freshly built freestanding leaves (temp dir, no artifacts left in the tree).
c-wrapper-witness: at_arena_leaves.aln $(LEAF_BUILDER) $(LEAF_LIB_DEPS) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) alien_train_cuda.h at_arena_manifest.h
	@set -eu; t=$$(mktemp -d); trap 'rm -rf "$$t"' EXIT; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src at_arena_leaves.aln --quoted-def xa-at-arena-leaves-src --out "$$t/leaves.o" \
	  --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"; \
	printf '%s\n' '#include <string.h>' '#include "alien_train_cuda.h"' '#include "at_arena_manifest.h"' \
	  '_Static_assert(sizeof(AtConfig) == 176 && sizeof(AtArenaPlan) == 1136, "abi");' \
	  'int main(void) {' '  AtConfig c; AtArenaPlan p; uint64_t cur = 0, off = 0, sz = 0;' \
	  '  if (!at_carve_u64(&cur, 100, &off, &sz) || off != 0 || sz != 256 || cur != 256) return 1;' \
	  '  cur = UINT64_MAX - 128; off = 7; sz = 9;' \
	  '  if (at_carve_u64(&cur, 256, &off, &sz) || cur != UINT64_MAX - 128 || off != 7 || sz != 9) return 2;' \
	  '  memset(&c, 0, sizeof c); memset(&p, 0, sizeof p);' \
	  '  if (at_compute_plan_impl(0, &p) != AT_ERR_INVALID_ARG || at_compute_plan_impl(&c, 0) != AT_ERR_INVALID_ARG) return 3;' \
	  '  if (at_compute_plan_impl(&c, &p) == AT_OK) return 4;' \
	  '  c.abi_version = AT_ABI_VERSION; c.struct_size = sizeof c; c.num_layers = 1; c.hidden_size = 64;' \
	  '  c.intermediate_size = 128; c.num_heads = 1; c.num_kv_heads = 1; c.head_dim = 128; c.vocab_size = 128;' \
	  '  c.has_qk_norm = 1; c.ignore_index = -100; c.batch_size = 1; c.seq_len = 1; c.grad_accum_steps = 1;' \
	  '  c.chunk_rows = 1; c.deterministic = 1; c.rope_orig_max_pos = 8192; c.rms_eps = 1e-5f; c.rope_theta = 500000.0f;' \
	  '  c.rope_factor = 8.0f; c.rope_low_freq_fac = 1.0f; c.rope_high_freq_fac = 4.0f; c.grpo_clip_eps = 0.2f;' \
	  '  c.grpo_beta_kl = 0.04f; c.weight_decay = 0.1f; c.adam_beta1 = 0.9f; c.adam_beta2 = 0.95f;' \
	  '  c.adam_eps = 1e-8f; c.max_grad_norm = 1.0f;' \
	  '  if (at_compute_plan_impl(&c, &p) != AT_OK || p.total_slab_bytes != 1415680 || p.struct_size != sizeof p) return 5;' \
	  '  return 0;' '}' | $(CC) -std=c11 -Wall -Wextra -Werror -I. -x c - -x none "$$t/leaves.o" -lm -o "$$t/probe"; \
	"$$t/probe"; echo "[PASS] at_arena_manifest.h C-ABI wrapper witness (at_carve_u64, at_compute_plan_impl)"

# GPU-independent compile gate: test_at_smoke.aln must always compile on CPU-only hosts (object discarded).
smoke-compile: test_at_smoke.aln $(ALIEN_DEP)
	@set -eu; t=$$(mktemp -d); trap 'rm -rf "$$t"' EXIT; \
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --out-obj "$$t/test_at_smoke.o" --file test_at_smoke.aln; \
	echo "[PASS] test_at_smoke.aln compiles (GPU-independent gate)"

test-host: c11-check host-whitebox c-wrapper-witness test-pure-aln smoke-compile

at_engine.o: $(AT_ENG_SRCS) $(AT_PTX_SRCS) $(ALIEN_DEP)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix at_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" \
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
	check_one sm_80 .tr_m2.ptx .tr_m2_80.cubin .tr_m2_80.log 9; \
	check_one sm_90a .tr_m2.ptx .tr_m2_90a.cubin .tr_m2_90a.log 9; \
	check_one sm_90a .tr_m3.ptx .tr_m3_90a.cubin .tr_m3_90a.log 11; \
	check_one sm_90a .tr_m4.ptx .tr_m4_90a.cubin .tr_m4_90a.log 7; \
	echo "[PASS] Spill gate: 96/96 kernel-arch builds verified (0 stack, 0 spill stores, 0 spill loads across 57 Pure-Alien kernels on sm_80 & sm_90a)"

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
	      alien-train alien-train-stripped .ptxas.log .c11_check_bin .host_whitebox_bin .host_whitebox.o .at_arena_leaves.mir $(LEAF_TOOL_STAMP)
