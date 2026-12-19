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

.PHONY: all cuda ptx-check memcheck aln test-host clean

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

HOST_CXX ?= $(if $(wildcard /usr/local/bin/clang++.par),/usr/local/bin/clang++.par,c++)
HOST_CC ?= cc
HOST_BUILD := build
HOST_ASAN_FLAGS := -std=c++17 -Wall -Wextra -fsanitize=address,undefined -fno-omit-frame-pointer -Itests/cuda_stubs -I.

test-host:
	mkdir -p $(HOST_BUILD)
	$(HOST_CXX) $(HOST_ASAN_FLAGS) -g -O1 tests/test_safetensors.cpp -o $(HOST_BUILD)/test_safetensors_dbg
	./$(HOST_BUILD)/test_safetensors_dbg
	$(HOST_CXX) $(HOST_ASAN_FLAGS) -O2 -DNDEBUG tests/test_safetensors.cpp -o $(HOST_BUILD)/test_safetensors_rel
	./$(HOST_BUILD)/test_safetensors_rel
	$(HOST_CC) -std=c11 -O2 -Wall -Wextra -fPIC -shared tests/cuda_stubs/ae_cuda_host_stub.c -o $(HOST_BUILD)/libalien_embed_cuda_stub.so
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file test_embed_aln.aln --link-exe $(HOST_BUILD)/test_embed_aln --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_embed_aln
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file embed_serve.aln --link-exe $(HOST_BUILD)/alien-embed-serve-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file embed_vision.aln --link-exe $(HOST_BUILD)/alien-embed-vision-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file bench_text_stock.aln --link-exe $(HOST_BUILD)/alien-embed-text-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file test_host_e2e.aln --link-exe $(HOST_BUILD)/test_host_e2e --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_host_e2e

clean:
	rm -rf $(HOST_BUILD)
	rm -f *.o *.so *.ptx *.cubin test_memcheck test_safetensors_dbg test_safetensors_rel test_embed_aln \
		alien-embed-serve alien-embed-vision alien-embed-text \
		alien-embed-serve-host alien-embed-vision-host alien-embed-text-host
