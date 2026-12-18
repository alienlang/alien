# AlienEmbed: Zero-KV Ragged-Packed Embedding and Multimodal CUDA Engine + Pure-Alien Front-End
CUDA_ROOT ?= /usr/local/cuda
NVCC := $(CUDA_ROOT)/bin/nvcc
PTXAS := $(CUDA_ROOT)/bin/ptxas
CUDA_INC ?= $(CUDA_ROOT)/include
CUDA_LIB ?= $(CUDA_ROOT)/lib64
CUDA_ARCH ?= sm_80

ALIEN ?= ../../../build/alien
ALIEN_LIB_DIR ?= ../../../lib

NVCC_FLAGS := -std=c++17 -O3 -arch=$(CUDA_ARCH) -I$(CUDA_INC) -I. -Xcompiler -fPIC,-Wall,-Wextra

.PHONY: all cuda ptx-check memcheck aln clean

all: cuda ptx-check

cuda: libalien_embed_cuda.so

ae_engine.o: ae_engine.cu ae_engine_loader.cuh ae_engine_state.cuh ae_engine_gemm.cuh ae_safetensors.cuh ae_flash_varlen.cuh ae_kernels.cuh ae_vit_kernels.cuh alien_embed_cuda.h
	$(NVCC) $(NVCC_FLAGS) -c ae_engine.cu -o $@

libalien_embed_cuda.so: ae_engine.o
	$(NVCC) -arch=$(CUDA_ARCH) -shared -o $@ ae_engine.o -L$(CUDA_LIB) -Xlinker -rpath=$(CUDA_LIB) -lcublasLt -lcudart -lpthread

ptx-check: ae_flash_wrappers.cu ae_flash_varlen.cuh ae_kernels.cuh ae_vit_kernels.cuh alien_embed_cuda.h
	$(NVCC) -std=c++17 -O3 -arch=sm_80 -ptx -I$(CUDA_INC) -I. ae_flash_wrappers.cu -o ae_all_kernels.ptx
	$(PTXAS) -O3 -arch=sm_80 -v ae_all_kernels.ptx -o ae_all_sm80.cubin 2>&1 | grep "stack frame" | sort | uniq -c
	$(PTXAS) -O3 -arch=sm_90a -v ae_all_kernels.ptx -o ae_all_sm90a.cubin 2>&1 | grep "stack frame" | sort | uniq -c

test_memcheck: test_memcheck.cu libalien_embed_cuda.so
	$(CXX) -std=c++17 -O2 -x c++ -I. test_memcheck.cu -L. -lalien_embed_cuda -Wl,-rpath,. -Wl,-rpath,$(CUDA_LIB) -o $@

memcheck: test_memcheck
	$(CUDA_ROOT)/compute-sanitizer/compute-sanitizer --tool memcheck ./test_memcheck

aln: libalien_embed_cuda.so
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file embed_serve.aln --link-exe alien-embed-serve --link-lib alien_embed_cuda --link-dir .
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file embed_vision.aln --link-exe alien-embed-vision --link-lib alien_embed_cuda --link-dir .
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file bench_text_stock.aln --link-exe alien-embed-text --link-lib alien_embed_cuda --link-dir .

clean:
	rm -f *.o *.so *.ptx *.cubin test_memcheck alien-embed-serve alien-embed-vision alien-embed-text
