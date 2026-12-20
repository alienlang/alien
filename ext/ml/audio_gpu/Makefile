NVCC      ?= nvcc
CC        ?= gcc
CUDA_INC  ?=
CUDA_LIB  ?=
BENCH_DIR := ../../../bench/ml/audio_gpu
EXTRA_NVCCFLAGS ?=
NVCCFLAGS := -O3 -std=c++17 --shared -Xcompiler "-fPIC -ffp-contract=off -Wall -Wextra" \
             -gencode arch=compute_80,code=sm_80 \
             -gencode arch=compute_90a,code=sm_90a \
             --ptxas-options=-v $(CUDA_INC) $(EXTRA_NVCCFLAGS)
LIBS      := $(CUDA_LIB) -lcublasLt -lcuda -lcudart

.PHONY: all clean check-lines FORCE

all: libalien_audio_gpu_cuda.so

.nvccflags.stamp: FORCE
	@printf '%s\n' '$(NVCC) $(NVCCFLAGS) $(LIBS)' > $@.tmp
	@cmp -s $@.tmp $@ 2>/dev/null && rm -f $@.tmp || mv $@.tmp $@

libalien_audio_gpu_cuda.so: ag_engine.cu *.h *.cuh .nvccflags.stamp
	$(NVCC) $(NVCCFLAGS) ag_engine.cu -o $@ $(LIBS)

check-lines:
	@for f in *.cuh; do \
		n=$$(wc -l < "$$f"); \
		if [ "$$n" -gt 350 ]; then echo "FAIL: $$f has $$n > 350 lines"; exit 1; fi; \
	done
	@echo "ALL .cuh FILES <= 350 LINES"

clean:
	rm -f libalien_audio_gpu_cuda.so .nvccflags.stamp .nvccflags.stamp.tmp
