ALIEN      ?= ../../../build/alien
ALIEN_LIB  ?= ../../../lib
CUDA_HOME  ?= /usr/local/cuda
BUILD_DIR  ?= build

NVCC       := $(CUDA_HOME)/bin/nvcc
NVCC_FLAGS := -O3 -std=c++17 -Xcompiler -fPIC \
              -I$(CUDA_HOME)/include -I. \
              -gencode arch=compute_80,code=sm_80 \
              -gencode arch=compute_80,code=compute_80 \
              -gencode arch=compute_90a,code=sm_90a \
              -Xptxas=-v

.PHONY: all clean

all: $(BUILD_DIR)/alien-serve-stripped

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/alien_serve_cuda.o: alien_serve_cuda.cu alien_serve_cuda.h as_kernels.cuh | $(BUILD_DIR)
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

clean:
	rm -rf $(BUILD_DIR)
