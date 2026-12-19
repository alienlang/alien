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

check-lines:
	@for f in *.cuh; do \
	  n=$$(wc -l < "$$f"); \
	  echo "$$f: $$n lines"; \
	  test "$$n" -le 350 || { echo "ERROR: $$f exceeds 350 lines ($$n)"; exit 1; }; \
	done

clean:
	rm -f libalien_h100_batch1.so h100_batch1_sanity

.PHONY: all check-lines clean
