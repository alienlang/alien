# AlienTrain-GPU: Native Pure-Alien and Direct CUDA Transformer Training Engine
CUDA_ROOT ?= /usr/local/cuda
NVCC ?= $(CUDA_ROOT)/bin/nvcc
CUDA_INC ?= $(CUDA_ROOT)/include
CUDA_LIB ?= $(CUDA_ROOT)/lib64
CUDA_LIBS ?= -lcublasLt -lcudart
SANITIZER ?= $(CUDA_ROOT)/compute-sanitizer/compute-sanitizer

ALIEN ?= ../../../build/alien
ALIEN_LIB_DIR ?= ../../../lib
CC ?= gcc
CXX ?= g++
AR ?= ar

GENCODE_FLAGS := -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a
NVCC_FLAGS := -std=c++17 -O3 $(GENCODE_FLAGS) -I$(CUDA_INC) -I. -Xcompiler -fPIC,-Wall,-Wextra

HEADERS := alien_train_cuda.h at_arena_manifest.h at_train_guards.h at_flash_attn.cuh at_kernels.cuh \
           at_fp8.cuh at_engine_gemm.cuh at_engine_step.cuh at_engine_ffi.cuh

.PHONY: all c11-check host-whitebox test-pure-aln test-host spill-gate smoke sanitize aln clean

all: c11-check libalien_train_cuda.a libalien_train_cuda.so test_at_smoke

c11-check: alien_train_cuda.h at_arena_manifest.h at_train_guards.h
	@printf '#include "alien_train_cuda.h"\n#include "at_arena_manifest.h"\n#include "at_train_guards.h"\nint main(void){return 0;}\n' \
	  | $(CC) -std=c11 -Wall -Wextra -Werror -pedantic -I. -x c - -lm -o .c11_check_bin
	@rm -f .c11_check_bin
	@echo "[PASS] C11 -Wall -Wextra -Werror -pedantic header check"

host-whitebox: test_at_host_whitebox.c alien_train_cuda.h at_arena_manifest.h at_train_guards.h
	$(CC) $(CFLAGS) -std=c11 -O1 -g -Wall -Wextra -Werror -pedantic -I. test_at_host_whitebox.c -lm -o .host_whitebox_bin
	./.host_whitebox_bin
	@rm -f .host_whitebox_bin

ALIEN_RUN ?= ../../../build/alien-run
test-pure-aln:
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) test_pure_aln.aln

test-host: c11-check host-whitebox test-pure-aln

at_engine.o: at_engine.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) -Xptxas=-v -c at_engine.cu -o $@ 2> .ptxas.log
	@cat .ptxas.log
	@bad=$$(grep "bytes stack frame" .ptxas.log | grep -v "0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads" || true); \
	if [ -n "$$bad" ]; then \
	  echo "[FAIL] Non-zero stack/spill detected:"; echo "$$bad"; rm -f $@; exit 1; \
	fi; \
	cnt=$$(grep -c "0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads" .ptxas.log || true); \
	echo "[PASS] Spill gate: $$cnt kernel-arch builds verified (0 stack, 0 spill stores, 0 spill loads on sm_80 & sm_90a)"

spill-gate: at_engine.o

libalien_train_cuda.a: at_engine.o
	$(AR) rcs $@ $<

libalien_train_cuda.so: at_engine.o
	$(NVCC) $(GENCODE_FLAGS) -shared -o $@ at_engine.o -L$(CUDA_LIB) -Xlinker -rpath,$(CUDA_LIB) $(addprefix -Xlinker ,$(CUDA_LIBS)) -lpthread

test_at_smoke: test_at_smoke.c libalien_train_cuda.so $(HEADERS)
	$(CC) -std=c11 -O2 -Wall -Wextra -Werror -pedantic -I. test_at_smoke.c \
	  -L. -lalien_train_cuda -Wl,-rpath,. -Wl,-rpath,$(CUDA_LIB) -lm -lpthread -o $@

smoke: test_at_smoke
	./test_at_smoke

sanitize: test_at_smoke
	$(SANITIZER) --tool memcheck --error-exitcode=1 ./test_at_smoke
	$(SANITIZER) --tool racecheck --error-exitcode=1 ./test_at_smoke

aln: libalien_train_cuda.a
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file alien_train.aln --out-obj alien_train.o
	$(CXX) -O2 alien_train.o libalien_train_cuda.a \
	  -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) $(CUDA_LIBS) -lm -lpthread -o alien-train
	rm -f alien_train.o
	cp -f alien-train alien-train-stripped
	strip --strip-unneeded alien-train-stripped || true

clean:
	rm -f at_engine.o alien_train.o libalien_train_cuda.a libalien_train_cuda.so test_at_smoke \
	      alien-train alien-train-stripped .ptxas.log .c11_check_bin .host_whitebox_bin
