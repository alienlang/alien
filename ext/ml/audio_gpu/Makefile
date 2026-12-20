# Pure-Alien (.aln -> PTX) AlienAudio-GPU Build Makefile (zero nvcc, zero .c/.h/.cu/.cuh)
REPO ?= ../../..
ALIEN ?= $(REPO)/build/alien
BUILD_DIR ?= $(REPO)/build/audio_gpu
CUDA_ROOT ?= /usr/local/cuda
CUDA_LIB_DIR := $(shell if test -f "$(CUDA_ROOT)/lib64/libcublasLt.so"; then printf '%s' "$(CUDA_ROOT)/lib64"; else printf '%s' "$(CUDA_ROOT)/lib"; fi)
CUDA_STUB_DIR := $(shell if test -f "$(CUDA_ROOT)/lib64/stubs/libcuda.so"; then printf '%s' "$(CUDA_ROOT)/lib64/stubs"; else printf '%s' "$(CUDA_ROOT)/lib/stubs"; fi)
CUDA_LIB_FLAGS = --link-lib cuda --link-lib cublasLt \
  --link-dir $(CUDA_LIB_DIR) --link-dir $(CUDA_STUB_DIR)

ALN_SRCS := $(wildcard *.aln) $(shell find $(REPO)/lib -name '*.aln')
BUILD_DEPS := $(ALIEN) $(ALN_SRCS)

.PHONY: all lib cli clean

all: $(BUILD_DIR)/libalien_audio_gpu.so $(BUILD_DIR)/alien_audio_gpu

lib: $(BUILD_DIR)/libalien_audio_gpu.so

cli: $(BUILD_DIR)/alien_audio_gpu

$(BUILD_DIR)/libalien_audio_gpu.so: $(BUILD_DEPS)
	@mkdir -p $(BUILD_DIR)
	$(ALIEN) --lib-dir $(REPO)/lib --file audio_c_abi.aln --link-shared $@ $(CUDA_LIB_FLAGS)

$(BUILD_DIR)/alien_audio_gpu: $(BUILD_DEPS)
	@mkdir -p $(BUILD_DIR)
	$(ALIEN) --lib-dir $(REPO)/lib --file alien_audio_gpu.aln --link-exe $@ $(CUDA_LIB_FLAGS)

clean:
	rm -f $(BUILD_DIR)/libalien_audio_gpu.so $(BUILD_DIR)/alien_audio_gpu
