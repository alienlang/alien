# Alien-ML Hopper sm_90a Batch 1 Makefile (Pure OSS, requires ARCH=sm_90a).
NVCC ?= nvcc
ARCH ?= sm_90a
ifneq ($(ARCH),sm_90a)
$(error ARCH must be sm_90a for Hopper WGMMA/TMA kernels (got $(ARCH)))
endif

CCBIN ?=
CUDA_INC ?=
CUDA_LIB ?=
EXTRA_LDFLAGS ?=

HOST_CXX_ORIGIN := $(origin HOST_CXX)
HOST_CXX ?= clang++
HOST_CXXFLAGS ?= -std=c++17 -O2 -Wall -Wextra -ftrivial-auto-var-init=pattern
HOST_SAN ?= auto
HOST_SAN_PROBE := -fsanitize=address,undefined,float-cast-overflow -fno-sanitize-recover=all
ifeq ($(HOST_SAN),auto)
  ifeq ($(HOST_CXX_ORIGIN),undefined)
    HOST_SAN_CANDS := $(HOST_CXX) clang++-22 clang++-21 clang++-20 clang++-19 clang++-18 clang++-17
  else
    HOST_SAN_CANDS := $(HOST_CXX)
  endif
  HOST_SAN_CXX := $(shell for c in $(HOST_SAN_CANDS); do \
    command -v "$$c" >/dev/null 2>&1 || continue; \
    if printf 'int main(){return 0;}\n' | "$$c" -x cuda --cuda-host-only -nocudainc -nocudalib $(HOST_SAN_PROBE) - -o /dev/null 2>/dev/null; then \
      printf '%s' "$$c"; break; \
    fi; \
  done)
  ifneq ($(HOST_SAN_CXX),)
    HOST_CXX := $(HOST_SAN_CXX)
    HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
    HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
  else
    HOST_SAN_FLAGS :=
    HOST_SAN_MODE := OFF (plain -O2; set HOST_CXX=<clang++> HOST_SAN=1 to require sanitizers)
  endif
else ifeq ($(HOST_SAN),1)
  HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
  HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
else
  HOST_SAN_FLAGS :=
  HOST_SAN_MODE := OFF (HOST_SAN=$(HOST_SAN))
endif

HOST_BUILD_DIR ?= ../../../build/ml-hopper-host
MOCK_HDR_DIR := ../../../tests/ml/mock_cuda_hopper
MOCK_HDRS := $(MOCK_HDR_DIR)/cuda.h $(MOCK_HDR_DIR)/cuda_runtime.h \
             $(MOCK_HDR_DIR)/cuda_bf16.h $(MOCK_HDR_DIR)/cuda_fp16.h $(MOCK_HDR_DIR)/cuda_fp8.h

NVCC_FLAGS := -O3 -std=c++17 -arch=$(ARCH) -lineinfo \
              -Xptxas -v -Xcompiler -fPIC,-Wall,-Wextra
ifneq ($(CCBIN),)
NVCC_FLAGS += -ccbin $(CCBIN)
endif
ifneq ($(CUDA_INC),)
NVCC_FLAGS += -I$(CUDA_INC)
endif
LIB_FLAGS := -lcuda -lcudart
ifneq ($(CUDA_LIB),)
LIB_FLAGS := -L$(CUDA_LIB) $(LIB_FLAGS)
endif

HEADERS := h100_tma_common.cuh h100_flash_decode_reduce.cuh h100_flash_decode.cuh \
           h100_fp8_quant_wgmma.cuh h100_fp8_transpose_dequant.cuh h100_fp8_wgmma.cuh \
           h100_fused_qkv_rope.cuh h100_fused_qkv_rope_bwd.cuh \
           h100_fused_swiglu.cuh h100_kv_quant_write.cuh h100_kv_quant_decode.cuh \
           alien_h100_batch1.h

HEADERS_B2 := h100_tma_common.cuh h100_flash_decode_reduce.cuh \
              h100_moe_gate_dispatch.cuh h100_moe_permute.cuh \
              h100_embed_varlen.cuh h100_embed_pool_rope.cuh \
              h100_w4a16_gemv.cuh h100_w8a16_rmsnorm.cuh \
              alien_h100_batch2.h

all: libalien_h100_batch1.so libalien_h100_batch2.so

libalien_h100_batch1.so: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) --shared -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

h100_batch1_sanity: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) -DALIEN_H100_SANITY_MAIN -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

libalien_h100_batch2.so: h100_batch2_api.cu $(HEADERS_B2)
	$(NVCC) $(NVCC_FLAGS) --shared -o $@ h100_batch2_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

h100_batch2_sanity: h100_batch2_api.cu $(HEADERS_B2)
	$(NVCC) $(NVCC_FLAGS) -DALIEN_H100_BATCH2_SANITY_MAIN -o $@ h100_batch2_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)

$(HOST_BUILD_DIR)/h100_batch1_host_test: h100_batch1_api.cu $(HEADERS) $(MOCK_HDRS) \
    ../../../tests/ml/h100_batch1_host_test.cpp \
    ../../../tests/ml/h100_batch1_cudart_mock.cpp \
    ../../../tests/ml/h100_batch1_kernel_emul.cpp | $(HOST_BUILD_DIR)
	$(HOST_CXX) -x cuda --cuda-host-only -nocudainc -nocudalib $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  -I$(MOCK_HDR_DIR) -I. -c ../../../tests/ml/h100_batch1_host_test.cpp -o $(HOST_BUILD_DIR)/host_test.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I$(MOCK_HDR_DIR) -I. \
	  -c ../../../tests/ml/h100_batch1_cudart_mock.cpp -o $(HOST_BUILD_DIR)/cudart_mock.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I$(MOCK_HDR_DIR) -I. \
	  -c ../../../tests/ml/h100_batch1_kernel_emul.cpp -o $(HOST_BUILD_DIR)/kernel_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  $(HOST_BUILD_DIR)/host_test.o $(HOST_BUILD_DIR)/cudart_mock.o $(HOST_BUILD_DIR)/kernel_emul.o \
	  -lstdc++ -lm -lpthread -o $@

test-host: $(HOST_BUILD_DIR)/h100_batch1_host_test
	@echo "[test-host] cxx=$(HOST_CXX) san=$(HOST_SAN_MODE) build_dir=$(HOST_BUILD_DIR)"
	ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 $(HOST_BUILD_DIR)/h100_batch1_host_test

check-lines:
	@for f in *.cuh; do \
	  n=$$(wc -l < "$$f"); \
	  echo "$$f: $$n lines"; \
	  test "$$n" -le 350 || { echo "ERROR: $$f exceeds 350 lines ($$n)"; exit 1; }; \
	done

clean:
	rm -f libalien_h100_batch1.so h100_batch1_sanity libalien_h100_batch2.so h100_batch2_sanity
	rm -rf $(HOST_BUILD_DIR)

PTXAS ?= ptxas
ALIEN_RUN ?= ../../../build/alien-run

ptx-gen: ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/sh.aln ../../../lib/ml/cuda_hopper_sm90a_isa.aln hopper_rmsnorm.aln hopper_ggemm.aln hopper_fa3_ops.aln hopper_fa3.aln hopper_soc.aln emit_hopper_soc_ptx.aln
	@set -eu; d=$$(mktemp -d); trap "rm -rf -- \"$$d\"" EXIT; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_hopper_soc_ptx.aln --emit-ptx "$$d"; \
	$(PTXAS) -arch=sm_90a -v "$$d/rms_sm90a.ptx" -o "$$d/rms_sm90a.cubin" 2>"$$d/rms_sm90a.log"; \
	cat "$$d/rms_sm90a.log"; \
	test "$$(grep -c "Compiling entry function" "$$d/rms_sm90a.log")" -eq 2; \
	$(PTXAS) -arch=sm_90a -v "$$d/sm90a.ptx" -o "$$d/sm90a.cubin" 2>"$$d/sm90a.log"; \
	cat "$$d/sm90a.log"; \
	test "$$(grep -c "Compiling entry function" "$$d/sm90a.log")" -eq 4; \
	if grep -hE "bytes stack frame|spill stores|spill loads" "$$d/rms_sm90a.log" "$$d/sm90a.log" | grep -Ev "^[[:space:]]*0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads$$"; then \
		echo "FATAL: PTX register spill or stack frame detected!" >&2; exit 1; \
	fi; \
	test "$$(grep -Ec "^[[:space:]]*0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads$$" "$$d/rms_sm90a.log")" -eq 2; \
	test "$$(grep -Ec "^[[:space:]]*0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads$$" "$$d/sm90a.log")" -eq 4; \
	echo "[PASS] Pure-Alien Hopper sm_90a PTX audit: 6/6 entries, 0 spills, 0 stack"

.PHONY: all test-host check-lines ptx-gen clean
