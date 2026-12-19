ALIEN      ?= ../../../build/alien
ALIEN_LIB  ?= ../../../lib
CUDA_HOME  ?= /usr/local/cuda
ifeq ($(origin BUILD_DIR),undefined)
HOST_BUILD_DIR := ../../../build/ml-serve-host
else
HOST_BUILD_DIR := $(BUILD_DIR)
endif
BUILD_DIR  ?= build

NVCC       := $(CUDA_HOME)/bin/nvcc
HOST_CXX_ORIGIN := $(origin HOST_CXX)
HOST_CXX   ?= clang++
HOST_CXXFLAGS ?= -std=c++17 -O2 -ftrivial-auto-var-init=pattern
HOST_SAN   ?= auto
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
    HOST_SAN_MODE := OFF (plain -O2; no sanitizer runtime found for $(HOST_CXX); set HOST_CXX=<clang++> HOST_SAN=1 to require sanitizers)
  endif
else ifeq ($(HOST_SAN),1)
  HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
  HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
else
  HOST_SAN_FLAGS :=
  HOST_SAN_MODE := OFF (HOST_SAN=$(HOST_SAN))
endif
MOCK_CUDA_HDRS := ../../../tests/ml/mock_cuda/cuda_runtime.h \
                  ../../../tests/ml/mock_cuda/cuda_fp16.h \
                  ../../../tests/ml/mock_cuda/cuda_bf16.h \
                  ../../../tests/ml/mock_cuda/cublasLt.h
NVCC_FLAGS := -O3 -std=c++17 -Xcompiler -fPIC \
              -I$(CUDA_HOME)/include -I. \
              -gencode arch=compute_80,code=sm_80 \
              -gencode arch=compute_80,code=compute_80 \
              -gencode arch=compute_90a,code=sm_90a \
              -Xptxas=-v

.PHONY: all clean test test-host test-e2e

all: $(BUILD_DIR)/alien-serve-stripped

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/alien_serve_cuda.o: alien_serve_cuda.cu alien_serve_cuda.h as_kernels.cuh as_awq_decode.cuh as_awq_prefill.cuh as_awq_hopper.cuh as_decode_attn.cuh as_fused_epilogue.cuh as_fsm.h | $(BUILD_DIR)
	$(NVCC) $(NVCC_FLAGS) -c alien_serve_cuda.cu -o $@

$(BUILD_DIR)/libalien_serve_cuda.a: $(BUILD_DIR)/alien_serve_cuda.o
	ar rcs $@ $<

$(BUILD_DIR)/libalien_serve_cuda.so: $(BUILD_DIR)/alien_serve_cuda.o
	g++ -shared -O3 $< -L$(CUDA_HOME)/lib64 -L$(CUDA_HOME)/lib -Wl,-rpath,$(CUDA_HOME)/lib64 -Wl,-rpath,$(CUDA_HOME)/lib -lcudart -lcublasLt -lm -o $@

$(BUILD_DIR)/alien_serve.o: alien_serve.aln | $(BUILD_DIR)
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB) --file alien_serve.aln -O2 --out-obj $@

$(BUILD_DIR)/alien-serve: $(BUILD_DIR)/alien_serve.o $(BUILD_DIR)/libalien_serve_cuda.a
	cc -O2 $< $(BUILD_DIR)/libalien_serve_cuda.a \
	  -L$(CUDA_HOME)/lib64 -L$(CUDA_HOME)/lib -Wl,-rpath,$(CUDA_HOME)/lib64 -Wl,-rpath,$(CUDA_HOME)/lib \
	  -lcudart -lcublasLt -lstdc++ -lm -lpthread -o $@

$(BUILD_DIR)/alien-serve-stripped: $(BUILD_DIR)/alien-serve
	strip -o $@ $<

ifneq ($(HOST_BUILD_DIR),$(BUILD_DIR))
$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)
endif

$(HOST_BUILD_DIR)/alien_serve_host_test: alien_serve_cuda.cu alien_serve_cuda.h as_kernels.cuh as_awq_decode.cuh as_awq_prefill.cuh as_awq_hopper.cuh as_decode_attn.cuh as_fused_epilogue.cuh as_fsm.h \
    $(MOCK_CUDA_HDRS) \
    ../../../tests/ml/alien_serve_host_test.cpp ../../../tests/ml/alien_serve_cudart_mock.cpp \
    ../../../tests/ml/alien_serve_sample_emul.cpp ../../../tests/ml/alien_serve_awq_emul.cpp | $(HOST_BUILD_DIR)
	$(HOST_CXX) -x cuda --cuda-host-only -nocudainc -nocudalib $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  -I../../../tests/ml/mock_cuda -I. -c ../../../tests/ml/alien_serve_host_test.cpp -o $(HOST_BUILD_DIR)/host_test.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I../../../tests/ml/mock_cuda -I. \
	  -c ../../../tests/ml/alien_serve_cudart_mock.cpp -o $(HOST_BUILD_DIR)/cudart_mock.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I. \
	  -c ../../../tests/ml/alien_serve_sample_emul.cpp -o $(HOST_BUILD_DIR)/sample_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I../../../tests/ml/mock_cuda -I. \
	  -c ../../../tests/ml/alien_serve_awq_emul.cpp -o $(HOST_BUILD_DIR)/awq_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) $(HOST_BUILD_DIR)/host_test.o $(HOST_BUILD_DIR)/cudart_mock.o \
	  $(HOST_BUILD_DIR)/sample_emul.o $(HOST_BUILD_DIR)/awq_emul.o -lstdc++ -lm -lpthread -o $@

test-host: $(HOST_BUILD_DIR)/alien_serve_host_test
	@echo "[test-host] cxx=$(HOST_CXX) san=$(HOST_SAN_MODE) build_dir=$(HOST_BUILD_DIR)"
	ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 $(HOST_BUILD_DIR)/alien_serve_host_test

test-e2e:
	cd ../../.. && $(CURDIR)/$(ALIEN) --acr -O2 --lib-dir lib --file tests/ml/alien_serve_e2e_test.aln --run main

test: test-host test-e2e

clean:
	rm -rf $(BUILD_DIR)
