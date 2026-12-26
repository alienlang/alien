# AlienVLM: 100% Pure-Alien .aln -> PTX 7.0 (sm_80) + PTX 8.5 (sm_90a) Engine (zero nvcc, zero libcudart)
CUDA_ROOT ?= /usr/local/cuda
PTXAS ?= $(CUDA_ROOT)/bin/ptxas
CUDA_LIB ?= $(CUDA_ROOT)/lib64

ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR ?= ../../../lib
LEAF_BUILDER ?= ../kernels/build_fs_leaf_obj.aln
CC ?= cc
EXTRA_LDFLAGS ?=
CUDA_LIB_FLAGS ?= -lcuda -lcublasLt

VLM_PTX_SRCS := $(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_preproc.aln $(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_ops.aln \
	$(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_rope.aln $(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_flash.aln \
	$(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_siglip_flash.aln $(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_decode.aln \
	$(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_sampler.aln $(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_sm90.aln \
	$(ALIEN_LIB_DIR)/ptx_models_mods/vlm_ptx_all.aln
VLM_ENGINE_SRCS := vlm_cuda_ffi.aln vlm_state.aln vlm_mrope.aln vlm_gemm.aln \
	vlm_json_strict.aln vlm_safetensors.aln vlm_vit.aln vlm_decode.aln \
	vlm_llm.aln vlm_engine.aln

ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
LEAF_TOOL_KEY := $(ALIEN_DEP)|$(VERIFIER_DEP)
LEAF_TOOL_STAMP := .vlm_arena_leaves.tools

.PHONY: all cuda ptx-check hopper-test clean force-leaf-tools

all: cuda ptx-check

cuda: libalien_vlm_cuda.so

hopper-test: test_vlm_sm90_ptx.o vlm_cu_drv.o
	printf 'extern long vlm_sm90_verify_main(void); int main(void){return (int)vlm_sm90_verify_main();}\n' | $(CC) -std=c11 -O2 -x c -c - -o test_vlm_sm90_main.o
	$(CC) -O2 test_vlm_sm90_main.o test_vlm_sm90_ptx.o vlm_cu_drv.o $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) -lcuda -lpthread -ldl -lm -o test_vlm_sm90_ptx

test_vlm_sm90_ptx.o: test_vlm_sm90_ptx.aln vlm_cuda_ffi.aln $(VLM_PTX_SRCS)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix vlm_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" \
	  --out-obj "$@" --file test_vlm_sm90_ptx.aln

force-leaf-tools:

$(LEAF_TOOL_STAMP): force-leaf-tools
	@set -eu; cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(LEAF_TOOL_KEY)" ]; then printf '%s' "$(LEAF_TOOL_KEY)" > "$@"; fi

vlm_arena_leaves.o: vlm_arena_leaves.aln $(LEAF_BUILDER) $(ALIEN_DEP) $(VERIFIER_DEP) $(LEAF_TOOL_STAMP)
	@set -eu; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src vlm_arena_leaves.aln --quoted-def xa-vlm-arena-leaves-src --out "$@" \
	  --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"

vlm_engine.o: $(VLM_ENGINE_SRCS) $(VLM_PTX_SRCS)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix vlm_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" \
	  --out-obj "$@" --file vlm_engine.aln

vlm_cu_drv.o: ../hopper/h100_cu_driver.c
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o "$@"

libalien_vlm_cuda.so: vlm_engine.o vlm_arena_leaves.o vlm_cu_drv.o vlm_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_vlm_cuda.so \
	  -Wl,--version-script=vlm_exports.map \
	  vlm_engine.o vlm_arena_leaves.o vlm_cu_drv.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) $(CUDA_LIB_FLAGS) -lpthread -ldl -lm -o "$@"

ptx-check: emit_vlm_ptx.aln $(VLM_PTX_SRCS)
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_vlm_ptx.aln sm80 vlm_all_sm80.ptx
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_vlm_ptx.aln sm90 vlm_all_sm90.ptx
	$(PTXAS) -O3 -arch=sm_80 -v vlm_all_sm80.ptx -o vlm_all_sm80.cubin > vlm_sm80.ptxas.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' vlm_sm80.ptxas.log)" -eq 38
	$(PTXAS) -O3 -arch=sm_90a -v vlm_all_sm80.ptx -o vlm_all_sm80_90a.cubin > vlm_sm80_90a.ptxas.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' vlm_sm80_90a.ptxas.log)" -eq 38
	$(PTXAS) -O3 -arch=sm_90a -v vlm_all_sm90.ptx -o vlm_all_sm90a.cubin > vlm_sm90a.ptxas.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' vlm_sm90a.ptxas.log)" -eq 3
	rm -f vlm_sm80.ptxas.log vlm_sm80_90a.ptxas.log vlm_sm90a.ptxas.log

clean:
	rm -f libalien_vlm_cuda.so vlm_engine.o vlm_arena_leaves.o vlm_cu_drv.o \
	      test_vlm_sm90_ptx.o test_vlm_sm90_main.o test_vlm_sm90_ptx \
	      .vlm_arena_leaves.mir $(LEAF_TOOL_STAMP) \
	      vlm_all_sm80.ptx vlm_all_sm90.ptx vlm_all_sm80.cubin vlm_all_sm80_90a.cubin vlm_all_sm90a.cubin \
	      vlm_sm80.ptxas.log vlm_sm80_90a.ptxas.log vlm_sm90a.ptxas.log
