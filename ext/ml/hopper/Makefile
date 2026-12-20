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

HOST_CXX_ORIGIN := $(origin HOST_CXX)
HOST_CXX ?= clang++
HOST_CXXFLAGS ?= -std=c++17 -O2 -Wall -Wextra -ftrivial-auto-var-init=pattern
HOST_SAN ?= auto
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
    HOST_SAN_MODE := OFF (plain -O2; set HOST_CXX=<clang++> HOST_SAN=1 to require sanitizers)
  endif
else ifeq ($(HOST_SAN),1)
  HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
  HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
else
  HOST_SAN_FLAGS :=
  HOST_SAN_MODE := OFF (HOST_SAN=$(HOST_SAN))
endif

HOST_BUILD_DIR ?= ../../../build/ml-hopper-host
MOCK_HDR_DIR := ../../../tests/ml/mock_cuda_hopper
MOCK_HDRS := $(MOCK_HDR_DIR)/cuda.h $(MOCK_HDR_DIR)/cuda_runtime.h \
             $(MOCK_HDR_DIR)/cuda_bf16.h $(MOCK_HDR_DIR)/cuda_fp16.h $(MOCK_HDR_DIR)/cuda_fp8.h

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

CC ?= cc
ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
PTXAS ?= ptxas

B2_ALN_SRCS := h100_b2_common.aln h100_b2_moe.aln h100_b2_moe_perm.aln \
               h100_b2_embed.aln h100_b2_embed_fa.aln h100_b2_embed_fa_f64.aln \
               h100_b2_embed_fa_ops.aln h100_b2_embed_rope.aln h100_b2_w4a16.aln \
               h100_b2_w8a16_rms.aln h100_b2_host_util.aln h100_b2_host.aln

B2_SO ?= libalien_h100_batch2.so

all: libalien_h100_batch1.so $(B2_SO)

libalien_h100_batch1.so: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) --shared -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

h100_batch1_sanity: h100_batch1_api.cu $(HEADERS)
	$(NVCC) $(NVCC_FLAGS) -DALIEN_H100_SANITY_MAIN -o $@ h100_batch1_api.cu $(LIB_FLAGS) $(EXTRA_LDFLAGS)

$(B2_SO): $(B2_ALN_SRCS) h100_cu_driver.c h100_b2_exports.map alien_h100_batch2.h \
    ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/ml/cuda_hopper_sm90a_isa.aln
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b2_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b2_host.o --file h100_b2_host.aln
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -include alien_h100_batch2.h -c h100_cu_driver.c -o $(HOST_BUILD_DIR)/h100_cu_driver.o
	$(CC) -shared -Wl,--no-undefined -Wl,-z,nodelete -Wl,--version-script=h100_b2_exports.map -o $@ \
	  $(HOST_BUILD_DIR)/h100_b2_host.o $(HOST_BUILD_DIR)/h100_cu_driver.o -ldl -lpthread -lm $(EXTRA_LDFLAGS)

h100_batch2_sanity: $(B2_SO) h100_b2_sanity.aln alien_h100_batch2.h
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b2san_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b2_sanity.o --file h100_b2_sanity.aln
	printf '#include "alien_h100_batch2.h"\nextern int h100_b2_sanity_main(void);\nint h100_san_call_fa(uint64_t q,uint64_t k,uint64_t v,uint64_t cu,uint64_t o,int b,int hq,int hkv,int d,int tt,int msl,const int64_t *s,float sc,int c,void *st){return alien_h100_embed_varlen_fa_bf16((const uint16_t*)(uintptr_t)q,(const uint16_t*)(uintptr_t)k,(const uint16_t*)(uintptr_t)v,(const int32_t*)(uintptr_t)cu,(uint16_t*)(uintptr_t)o,b,hq,hkv,d,tt,msl,s[0],s[1],s[2],sc,c,st);}\nint main(void){return h100_b2_sanity_main();}\n' \
	  | $(CC) -std=c11 -O2 -I. -x c - -c -o $(HOST_BUILD_DIR)/h100_b2_san_tramp.o
	$(CC) -O2 $(HOST_BUILD_DIR)/h100_b2_sanity.o $(HOST_BUILD_DIR)/h100_b2_san_tramp.o $(B2_SO) \
	  -Wl,-rpath,'$$ORIGIN' $(EXTRA_LDFLAGS) -lcuda -ldl -lpthread -lm -o $@

$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)

$(HOST_BUILD_DIR)/h100_batch1_host_test: h100_batch1_api.cu $(HEADERS) $(MOCK_HDRS) \
    ../../../tests/ml/h100_batch1_host_test.cpp \
    ../../../tests/ml/h100_batch1_cudart_mock.cpp \
    ../../../tests/ml/h100_batch1_kernel_emul.cpp | $(HOST_BUILD_DIR)
	$(HOST_CXX) -x cuda --cuda-host-only -nocudainc -nocudalib $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  -I$(MOCK_HDR_DIR) -I. -c ../../../tests/ml/h100_batch1_host_test.cpp -o $(HOST_BUILD_DIR)/host_test.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I$(MOCK_HDR_DIR) -I. \
	  -c ../../../tests/ml/h100_batch1_cudart_mock.cpp -o $(HOST_BUILD_DIR)/cudart_mock.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I$(MOCK_HDR_DIR) -I. \
	  -c ../../../tests/ml/h100_batch1_kernel_emul.cpp -o $(HOST_BUILD_DIR)/kernel_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  $(HOST_BUILD_DIR)/host_test.o $(HOST_BUILD_DIR)/cudart_mock.o $(HOST_BUILD_DIR)/kernel_emul.o \
	  -lstdc++ -lm -lpthread -o $@

test-host: $(HOST_BUILD_DIR)/h100_batch1_host_test
	@echo "[test-host] cxx=$(HOST_CXX) san=$(HOST_SAN_MODE) build_dir=$(HOST_BUILD_DIR)"
	ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 $(HOST_BUILD_DIR)/h100_batch1_host_test

check-lines:
	@for f in *.cuh; do \
	  n=$$(wc -l < "$$f"); \
	  echo "$$f: $$n lines"; \
	  test "$$n" -le 350 || { echo "ERROR: $$f exceeds 350 lines ($$n)"; exit 1; }; \
	done

clean:
	rm -f libalien_h100_batch1.so h100_batch1_sanity libalien_h100_batch2.so h100_batch2_sanity
	rm -rf $(HOST_BUILD_DIR)

ptx-gen: ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/sh.aln ../../../lib/ml/cuda_hopper_sm90a_isa.aln hopper_rmsnorm.aln hopper_ggemm.aln hopper_fa3_ops.aln hopper_fa3.aln hopper_soc.aln emit_hopper_soc_ptx.aln $(B2_ALN_SRCS) emit_h100_b2_ptx.aln
	@set -eu; d=$$(mktemp -d); trap "rm -rf -- \"$$d\"" EXIT; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_hopper_soc_ptx.aln --emit-ptx "$$d"; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_h100_b2_ptx.aln --emit-ptx "$$d"; \
	tot=0; \
	for pair in rms_sm90a:2 sm90a:4 h100_b2_moe:11 h100_b2_embed:7 h100_b2_w4a16:5 h100_b2_w8a16_rms:7; do \
		base=$${pair%:*}; want=$${pair#*:}; \
		$(PTXAS) -arch=sm_90a -v "$$d/$$base.ptx" -o "$$d/$$base.cubin" 2>"$$d/$$base.log"; \
		cat "$$d/$$base.log"; \
		got=$$(grep -c "Compiling entry function" "$$d/$$base.log"); \
		test "$$got" -eq "$$want"; \
		zcnt=$$(grep -Ec "^[[:space:]]*0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads$$" "$$d/$$base.log"); \
		scnt=$$(grep -Ec "bytes stack frame|spill stores|spill loads" "$$d/$$base.log"); \
		test "$$zcnt" -ge "$$want"; \
		test "$$zcnt" -eq "$$scnt"; \
		tot=$$((tot + got)); \
	done; \
	test "$$tot" -eq 36; \
	echo "[PASS] Pure-Alien Hopper sm_90a PTX audit: 36/36 entries, 0 spills, 0 stack"

.PHONY: all test-host check-lines ptx-gen clean
