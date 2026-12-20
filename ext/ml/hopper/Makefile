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

all: libalien_h100_batch1.so

libalien_h100_batch1.so: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) --shared -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

h100_batch1_sanity: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) -DALIEN_H100_SANITY_MAIN -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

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
	rm -f libalien_h100_batch1.so h100_batch1_sanity
	rm -rf $(HOST_BUILD_DIR)

.PHONY: all test-host check-lines clean
