NVCC      ?= nvcc
CC        ?= gcc
ALIEN     ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR ?= ../../../lib
LEAF_BUILDER ?= ../kernels/build_fs_leaf_obj.aln
CUDA_INC  ?=
CUDA_LIB  ?=
BENCH_DIR := ../../../bench/ml/vlm
NVCCFLAGS := -O3 -std=c++17 --shared -Xcompiler "-fPIC -ffp-contract=off -Wall -Wextra" \
             -gencode arch=compute_80,code=sm_80 \
             -gencode arch=compute_90a,code=sm_90a \
             --ptxas-options=-v $(CUDA_INC)
LIBS      := $(CUDA_LIB) -lcublasLt -lcuda -lcudart
TEST_INC  := -I. $(CUDA_INC)
TEST_LIBS := -L. -Xlinker -rpath,$(CURDIR) $(CUDA_LIB) -lalien_vlm_cuda -lcudart -lcublasLt -lcuda -ldl -lpthread -lm

ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
LEAF_TOOL_KEY := $(ALIEN_DEP)|$(VERIFIER_DEP)
LEAF_TOOL_STAMP := .vlm_arena_leaves.tools

.PHONY: all tests hopper-tests clean force-leaf-tools
all: libalien_vlm_cuda.so

force-leaf-tools:

$(LEAF_TOOL_STAMP): force-leaf-tools
	@set -eu; cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(LEAF_TOOL_KEY)" ]; then printf '%s' "$(LEAF_TOOL_KEY)" > "$@"; fi

vlm_arena_leaves.o: vlm_arena_leaves.aln $(LEAF_BUILDER) $(ALIEN_DEP) $(VERIFIER_DEP) $(LEAF_TOOL_STAMP)
	@set -eu; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src vlm_arena_leaves.aln --quoted-def xa-vlm-arena-leaves-src --out "$@" \
	  --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"

libalien_vlm_cuda.so: vlm_engine.cu vlm_arena_leaves.o *.h *.cuh
	$(NVCC) $(NVCCFLAGS) vlm_engine.cu vlm_arena_leaves.o -o $@ $(LIBS)

tests: libalien_vlm_cuda.so
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_vlm_gates.cu -o $(BENCH_DIR)/test_vlm_gates $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_vlm_parity.cu -o $(BENCH_DIR)/test_vlm_parity $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_gate_z.cu -o $(BENCH_DIR)/test_gate_z $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_gate_m_race.cu -o $(BENCH_DIR)/test_gate_m_race $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/bench_alien_vlm.cu -o $(BENCH_DIR)/bench_alien_vlm $(TEST_LIBS)
	$(CC) -O2 -shared -fPIC $(BENCH_DIR)/gate_z_preload.c -o $(BENCH_DIR)/libgate_z_preload.so -ldl

hopper-tests: *.h *.cuh
	$(NVCC) -O3 -std=c++17 -gencode arch=compute_90a,code=sm_90a --ptxas-options=-v $(TEST_INC) $(BENCH_DIR)/test_h100_hopper.cu -o $(BENCH_DIR)/test_h100_hopper $(CUDA_LIB) -lcudart -lcuda

clean:
	rm -f libalien_vlm_cuda.so vlm_arena_leaves.o .vlm_arena_leaves.mir $(LEAF_TOOL_STAMP) \
	      $(BENCH_DIR)/test_vlm_gates $(BENCH_DIR)/test_vlm_parity \
	      $(BENCH_DIR)/test_gate_z $(BENCH_DIR)/test_gate_m_race \
	      $(BENCH_DIR)/bench_alien_vlm $(BENCH_DIR)/test_h100_hopper \
	      $(BENCH_DIR)/libgate_z_preload.so
