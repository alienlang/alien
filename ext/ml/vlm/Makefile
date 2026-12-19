NVCC      ?= nvcc
CC        ?= gcc
CUDA_INC  ?=
CUDA_LIB  ?=
BENCH_DIR := ../../../bench/ml/vlm
NVCCFLAGS := -O3 -std=c++17 --shared -Xcompiler "-fPIC -ffp-contract=off -Wall -Wextra" \
             -gencode arch=compute_80,code=sm_80 \
             -gencode arch=compute_90a,code=sm_90a \
             --ptxas-options=-v $(CUDA_INC)
LIBS      := $(CUDA_LIB) -lcublasLt -lcuda -lcudart
TEST_INC  := -I. $(CUDA_INC)
TEST_LIBS := -L. -Xlinker -rpath,$(CURDIR) $(CUDA_LIB) -lalien_vlm_cuda -lcudart -lcublasLt -lcuda -ldl -lpthread -lm

.PHONY: all tests hopper-tests clean
all: libalien_vlm_cuda.so

libalien_vlm_cuda.so: vlm_engine.cu *.h *.cuh
	$(NVCC) $(NVCCFLAGS) vlm_engine.cu -o $@ $(LIBS)

tests: libalien_vlm_cuda.so
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_vlm_gates.cu -o $(BENCH_DIR)/test_vlm_gates $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_vlm_parity.cu -o $(BENCH_DIR)/test_vlm_parity $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_gate_z.cu -o $(BENCH_DIR)/test_gate_z $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/test_gate_m_race.cu -o $(BENCH_DIR)/test_gate_m_race $(TEST_LIBS)
	$(NVCC) -O3 -std=c++17 -arch=sm_80 $(TEST_INC) $(BENCH_DIR)/bench_alien_vlm.cu -o $(BENCH_DIR)/bench_alien_vlm $(TEST_LIBS)
	$(CC) -O2 -shared -fPIC $(BENCH_DIR)/gate_z_preload.c -o $(BENCH_DIR)/libgate_z_preload.so -ldl

hopper-tests: *.h *.cuh
	$(NVCC) -O3 -std=c++17 -gencode arch=compute_90a,code=sm_90a --ptxas-options=-v $(TEST_INC) $(BENCH_DIR)/test_h100_hopper.cu -o $(BENCH_DIR)/test_h100_hopper $(CUDA_LIB) -lcudart -lcuda

clean:
	rm -f libalien_vlm_cuda.so \
	      $(BENCH_DIR)/test_vlm_gates $(BENCH_DIR)/test_vlm_parity \
	      $(BENCH_DIR)/test_gate_z $(BENCH_DIR)/test_gate_m_race \
	      $(BENCH_DIR)/bench_alien_vlm $(BENCH_DIR)/test_h100_hopper \
	      $(BENCH_DIR)/libgate_z_preload.so
