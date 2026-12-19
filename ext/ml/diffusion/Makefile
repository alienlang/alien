ALIEN      ?= ../../../build/alien
ALIEN_LIB  ?= ../../../lib
CUDA_HOME  ?= /usr/local/cuda
BUILD_DIR  ?= build
HOST_BUILD_DIR ?= ../../../build/ml-diffusion-host

NVCC       := $(CUDA_HOME)/bin/nvcc
HOST_CXX   ?= clang++
HOST_CXXFLAGS ?= -std=c++17 -O2 -Wall -Wextra -ftrivial-auto-var-init=pattern
HOST_SAN   ?= auto
HOST_SAN_PROBE := -fsanitize=address,undefined,float-cast-overflow -fno-sanitize-recover=all
ifeq ($(HOST_SAN),auto)
  HOST_HAS_ASAN := $(shell printf 'int main(){return 0;}\n' | $(HOST_CXX) -x c++ $(HOST_SAN_PROBE) - -o /dev/null 2>/dev/null && echo 1 || echo 0)
  ifeq ($(HOST_HAS_ASAN),1)
    HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
    HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
    HOST_VALGRIND :=
  else
    HOST_SAN_FLAGS := -fsanitize=undefined,float-cast-overflow -fsanitize-trap=all -g
    HOST_SAN_MODE := ON (UBSan-trap+float-cast-overflow + Valgrind memcheck/leakcheck)
    HOST_VALGRIND := $(shell command -v valgrind >/dev/null 2>&1 && echo "valgrind --leak-check=full --show-leak-kinds=all --errors-for-leak-kinds=all --error-exitcode=1 -q" || echo "")
  endif
else ifeq ($(HOST_SAN),1)
  HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
  HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
  HOST_VALGRIND :=
else
  HOST_SAN_FLAGS :=
  HOST_SAN_MODE := OFF
  HOST_VALGRIND :=
endif

NVCC_INC ?= -I$(CUDA_HOME)/include -I.
CUDA_LIB_DIR ?= $(CUDA_HOME)/lib64
CUBLAS_LIB_DIR ?= $(CUDA_HOME)/lib64
NVCC_FLAGS := -O3 -std=c++17 -Xcompiler -fPIC $(NVCC_INC) \
              -gencode arch=compute_80,code=sm_80 \
              -gencode arch=compute_80,code=compute_80 \
              -gencode arch=compute_90a,code=sm_90a \
              -Xptxas=-v

CUDA_HEADERS := alien_diffusion_cuda.h ad_safetensors.cuh ad_kernels.cuh \
                ad_dit_kernels.cuh ad_flash_attn.cuh ad_flash_attn_sm90.cuh \
                ad_vae_kernels.cuh ad_text_kernels.cuh \
                ad_cublaslt.cuh ad_weights.cuh ad_engine_state.cuh \
                ad_forward_dit.cuh ad_forward_vae_text.cuh ad_graphs_io.cuh \
                ad_c_api_core.cuh ad_c_api_exec.cuh

ALN_SRCS := diff_slab.aln diff_scheduler.aln diff_ffi.aln \
            diff_unicode_tables.aln diff_tokenizer_clip.aln diff_tokenizer_t5.aln diff_cli.aln

.PHONY: all clean test-host test-aln test-aln-wave3 test-interpose ptx-check gpu-all

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)

$(HOST_BUILD_DIR)/test_host: test_host.cpp alien_diffusion_cuda.h ad_safetensors.cuh | $(HOST_BUILD_DIR)
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I. test_host.cpp -lstdc++ -lm -lpthread -o $@

test-host: $(HOST_BUILD_DIR)/test_host
	@echo "[test-host] cxx=$(HOST_CXX) san=$(HOST_SAN_MODE)"
	ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 $(HOST_VALGRIND) $(HOST_BUILD_DIR)/test_host

$(HOST_BUILD_DIR)/test_aln_wave1.o: test_aln_wave1.aln diff_slab.aln diff_scheduler.aln | $(HOST_BUILD_DIR)
	$(ALIEN) --acr -O2 --lib-dir $(ALIEN_LIB) --file test_aln_wave1.aln --out-obj $@

$(HOST_BUILD_DIR)/test_aln_wave1: $(HOST_BUILD_DIR)/test_aln_wave1.o
	cc -O2 $< -lm -lpthread -o $@

$(HOST_BUILD_DIR)/test_ffi_stub.o: test_ffi_stub.c alien_diffusion_cuda.h | $(HOST_BUILD_DIR)
	cc -O2 -Wall -Wextra -I. -c test_ffi_stub.c -o $@

$(HOST_BUILD_DIR)/test_aln_wave3.o: test_aln_wave3.aln diff_unicode_tables.aln diff_tokenizer_clip.aln diff_tokenizer_t5.aln diff_ffi.aln diff_scheduler.aln diff_slab.aln | $(HOST_BUILD_DIR)
	$(ALIEN) --acr -O2 --lib-dir $(ALIEN_LIB) --file test_aln_wave3.aln --out-obj $@

$(HOST_BUILD_DIR)/test_aln_wave3: $(HOST_BUILD_DIR)/test_aln_wave3.o $(HOST_BUILD_DIR)/test_ffi_stub.o
	cc -O2 $(HOST_BUILD_DIR)/test_aln_wave3.o $(HOST_BUILD_DIR)/test_ffi_stub.o -lm -lpthread -o $@

$(HOST_BUILD_DIR)/diff_cli_host.o: $(ALN_SRCS) | $(HOST_BUILD_DIR)
	$(ALIEN) --acr -O2 --lib-dir $(ALIEN_LIB) --file diff_cli.aln --out-obj $@

$(HOST_BUILD_DIR)/diff_cli_host: $(HOST_BUILD_DIR)/diff_cli_host.o $(HOST_BUILD_DIR)/test_ffi_stub.o
	cc -O2 $(HOST_BUILD_DIR)/diff_cli_host.o $(HOST_BUILD_DIR)/test_ffi_stub.o -lm -lpthread -o $@

$(HOST_BUILD_DIR)/libad_malloc_interpose.so: ad_malloc_interpose.c | $(HOST_BUILD_DIR)
	cc -O2 -shared -fPIC $< -ldl -o $@

$(HOST_BUILD_DIR)/test_interpose: test_interpose.c ad_malloc_interpose.c | $(HOST_BUILD_DIR)
	cc -O2 -Wall -Wextra -I. test_interpose.c -ldl -o $@

test-aln: $(HOST_BUILD_DIR)/test_aln_wave1 $(HOST_BUILD_DIR)/test_aln_wave3 $(HOST_BUILD_DIR)/diff_cli_host
	$(HOST_BUILD_DIR)/test_aln_wave1 verify
	$(HOST_BUILD_DIR)/test_aln_wave3
	@set -eu; cli="$(HOST_BUILD_DIR)/diff_cli_host"; \
	"$$cli" --help >/dev/null; \
	chk_err() { want="$$1"; shift; rc=0; out=$$("$$cli" "$$@" 2>&1) || rc=$$?; \
	  [ "$$rc" -eq 1 ] && printf '%s\n' "$$out" | grep -Fq "$$want" || { echo "[FAIL] cli $$*: rc=$$rc out=$$out want=$$want" >&2; exit 1; }; }; \
	chk_err "ERROR: --arch must be flux or dit" --model /tmp --arch bogus; \
	chk_err "ERROR: --scheduler must be euler, ddim, or dpm2m" --model /tmp --scheduler bogus; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg 3.-5; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance abc.def; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg .; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance -.; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg -; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance +; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --cfg; \
	chk_err "ERROR: --cfg and --guidance must be valid numbers" --model /tmp --guidance; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --cfg +.5 --steps 0; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --guidance -.5 --steps 0; \
	chk_err "ERROR: --steps must be in [1, 256]" --model /tmp --steps abc; \
	chk_err "ERROR: --batch must be in [1, 16]" --model /tmp --batch 2x; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --height 1e3; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --seed 12abc; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --txt-len bad; \
	chk_err "ERROR: integer flags must be valid integers" --model /tmp --class-id bad; \
	chk_err "ERROR: missing value for flag" --model /tmp --arch; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --iters 0; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --warmup -1; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --warmup abc; \
	chk_err "ERROR: --warmup must be >= 0 and --iters must be >= 1" --model /tmp --bench --iters abc; \
	chk_err "ERROR ad_ffi_get_model_config:" --model @stub-mc-fail; \
	echo "[OK] diff_cli argument validation tests PASSED!"

test-interpose: $(HOST_BUILD_DIR)/libad_malloc_interpose.so $(HOST_BUILD_DIR)/test_interpose
	timeout 30 $(HOST_BUILD_DIR)/test_interpose
	timeout 30 env LD_PRELOAD="$(CURDIR)/$(HOST_BUILD_DIR)/libad_malloc_interpose.so" $(HOST_BUILD_DIR)/test_interpose
	@echo "[OK] Built & verified $(HOST_BUILD_DIR)/libad_malloc_interpose.so"

# GPU targets (invoked on NVIDIA A100/H100 host)
$(BUILD_DIR)/alien_diffusion_cuda.o: alien_diffusion_cuda.cu $(CUDA_HEADERS) | $(BUILD_DIR)
	@$(NVCC) $(NVCC_FLAGS) -c alien_diffusion_cuda.cu -o $@ > $(BUILD_DIR)/ptx.log 2>&1 || { cat $(BUILD_DIR)/ptx.log >&2; exit 1; }
	@cat $(BUILD_DIR)/ptx.log

$(BUILD_DIR)/libalien_diffusion_cuda.so: $(BUILD_DIR)/alien_diffusion_cuda.o
	g++ -shared -O3 $< -L$(CUBLAS_LIB_DIR) -L$(CUDA_LIB_DIR) \
	    -Wl,-rpath,$(CUBLAS_LIB_DIR) -Wl,-rpath,$(CUDA_LIB_DIR) \
	    -lcublasLt -lcudart -lpthread -ldl -lm -o $@

$(BUILD_DIR)/diff_cli.o: $(ALN_SRCS) | $(BUILD_DIR)
	$(ALIEN) --acr -O2 --lib-dir $(ALIEN_LIB) --file diff_cli.aln --out-obj $@

$(BUILD_DIR)/alien-diffusion: $(BUILD_DIR)/diff_cli.o $(BUILD_DIR)/libalien_diffusion_cuda.so
	cc -O2 $(BUILD_DIR)/diff_cli.o -L$(BUILD_DIR) -Wl,-rpath,'$$ORIGIN' \
	   -lalien_diffusion_cuda -lm -lpthread -o $@

$(BUILD_DIR)/test_gpu_gates: test_gpu_gates.cu $(CUDA_HEADERS) | $(BUILD_DIR)
	$(NVCC) -O3 -std=c++17 -gencode arch=compute_80,code=sm_80 -gencode arch=compute_80,code=compute_80 -gencode arch=compute_90a,code=sm_90a $(NVCC_INC) -c test_gpu_gates.cu -o $(BUILD_DIR)/test_gpu_gates.o
	g++ -O3 $(BUILD_DIR)/test_gpu_gates.o -L$(CUBLAS_LIB_DIR) -L$(CUDA_LIB_DIR) \
	    -Wl,-rpath,$(CUBLAS_LIB_DIR) -Wl,-rpath,$(CUDA_LIB_DIR) \
	    -lcublasLt -lcudart -lpthread -ldl -lm -o $@

ptx-check: $(BUILD_DIR)/alien_diffusion_cuda.o
	@awk '/bytes (stack frame|spill stores|spill loads)/ { \
	   for (i=1; i<=NF; i++) { \
	     if ($$i=="bytes" && ($$(i+1)=="stack" || $$(i+1)=="spill")) { \
	       v=$$(i-1)+0; recs++; if (v!=0) { bad++; print "SPILL:", $$0 > "/dev/stderr"; } \
	     } \
	   } \
	 } END { \
	   if (recs < 3) { print "ERROR: PTX log missing resource records (found " recs ")" > "/dev/stderr"; exit 1; } \
	   if (bad > 0) { print "ERROR: non-zero stack/spill records: " bad > "/dev/stderr"; exit 1; } \
	   printf "[OK] 0 stack frame & 0 spills across %d compiled kernel instances!\n", int(recs/3); \
	 }' $(BUILD_DIR)/ptx.log

test-gpu: $(BUILD_DIR)/test_gpu_gates
	$(BUILD_DIR)/test_gpu_gates

sanitizer-check: $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool memcheck --padding 4096 --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool racecheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool initcheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates
	compute-sanitizer --tool synccheck --error-exitcode 1 $(BUILD_DIR)/test_gpu_gates

$(BUILD_DIR)/ad_cupti_gate: ad_cupti_gate.cpp $(BUILD_DIR)/libalien_diffusion_cuda.so $(HOST_BUILD_DIR)/libad_malloc_interpose.so | $(BUILD_DIR)
	g++ -O2 -fno-builtin -std=c++17 $(NVCC_INC) -I$(CUDA_HOME)/extras/CUPTI/include \
	    ad_cupti_gate.cpp -L$(BUILD_DIR) -L$(CUDA_LIB_DIR) -L$(CUDA_HOME)/extras/CUPTI/lib64 \
	    -Wl,-rpath,'$$ORIGIN' -Wl,-rpath,$(CUDA_LIB_DIR) -Wl,-rpath,$(CUDA_HOME)/extras/CUPTI/lib64 \
	    -lalien_diffusion_cuda -lcudart -lcuda -lcupti -ldl -lpthread -o $@

gpu-all: $(BUILD_DIR)/alien-diffusion $(BUILD_DIR)/test_gpu_gates $(HOST_BUILD_DIR)/libad_malloc_interpose.so ptx-check

clean:
	rm -rf $(BUILD_DIR) $(HOST_BUILD_DIR)
