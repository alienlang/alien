# Alien-ML Hopper sm_90a Pure-Alien Makefile (Batch 1 + Batch 2 + Hopper PTX 8.5).
# Zero nvcc dependency: all 82 Hopper sm_90a kernels (6 Wave 1 + 44 Batch 1 + 32 Batch 2)
# are emitted from Pure .aln -> PTX 8.5 and linked with the shared CUDA 12+ CUlibrary driver shim.

CC ?= cc
ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
PTXAS ?= ptxas
EXTRA_LDFLAGS ?=
HOST_BUILD_DIR ?= ../../../build/ml-hopper-host

B1_ALN_SRCS := ../../../lib/ml/ptx_mods/h100_b1_common.aln ../../../lib/ml/ptx_mods/h100_b1_banded_f64.aln ../../../lib/ml/ptx_mods/h100_b1_flash_decode.aln \
               ../../../lib/ml/ptx_mods/h100_b1_fp8_wgmma.aln ../../../lib/ml/ptx_mods/h100_b1_fp8.aln ../../../lib/ml/ptx_mods/h100_b1_qkv_rope.aln \
               ../../../lib/ml/ptx_mods/h100_b1_swiglu.aln h100_b1_swiglu_fast.aln h100_b2_embed_fa_f64.aln \
               ../../../lib/ml/ptx_mods/h100_b1_kvq.aln h100_b1_host_util.aln \
               h100_b1_host_launch.aln h100_b1_host.aln h100_b2_host_util.aln

B2_ALN_SRCS := ../../../lib/ml/ptx_mods/h100_b1_common.aln h100_b2_common.aln h100_b2_moe.aln h100_b2_moe_perm.aln \
               h100_b2_embed.aln h100_b2_embed_fa.aln h100_b2_embed_fa_f64.aln \
               h100_b2_embed_fa_ops.aln h100_b2_embed_rope.aln h100_b2_w4a16.aln \
               h100_b2_w8a16_rms.aln h100_b2_host_util.aln h100_b2_host.aln

B1_SO ?= libalien_h100_batch1.so
B1_SAN ?= h100_batch1_sanity
B2_SO ?= libalien_h100_batch2.so
B2_SAN ?= h100_batch2_sanity

all: $(B1_SO) $(B2_SO)

$(B1_SO): $(B1_ALN_SRCS) h100_cu_driver.c h100_b1_exports.map alien_h100_batch1.h \
    ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b1_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b1_host.o --file h100_b1_host.aln
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_BATCH1 -include alien_h100_batch1.h -c h100_cu_driver.c \
	  -o $(HOST_BUILD_DIR)/h100_b1_cu_driver.o
	$(CC) -shared -Wl,--no-undefined -Wl,-z,nodelete -Wl,--version-script=h100_b1_exports.map -o $@ \
	  $(HOST_BUILD_DIR)/h100_b1_host.o $(HOST_BUILD_DIR)/h100_b1_cu_driver.o -ldl -lpthread -lm $(EXTRA_LDFLAGS)

$(B1_SAN): $(B1_SO) h100_b1_sanity.aln alien_h100_batch1.h
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b1san_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b1_sanity.o --file h100_b1_sanity.aln
	printf '#include "alien_h100_batch1.h"\nextern int h100_b1_sanity_main(void);\nint h100_b1_san_fd(uint64_t q,uint64_t k,uint64_t v,uint64_t bt,uint64_t o,uint64_t po,uint64_t pl,const int32_t *d,float sc,void *st){return alien_h100_flash_decode((const void*)(uintptr_t)q,(const void*)(uintptr_t)k,(const void*)(uintptr_t)v,(const int32_t*)(uintptr_t)bt,(void*)(uintptr_t)o,(float*)(uintptr_t)po,(float*)(uintptr_t)pl,d[0],d[1],d[2],d[3],d[4],d[5],d[6],d[7],sc,d[8],d[9],st);}\nint h100_b1_san_qkv_f(uint64_t qkv,uint64_t cs,uint64_t sn,uint64_t wq,uint64_t wk,uint64_t qo,uint64_t ko,uint64_t vo,uint64_t qr,uint64_t kr,const int32_t *d,void *st){return alien_h100_qkv_rope_fwd((const void*)(uintptr_t)qkv,(const float*)(uintptr_t)cs,(const float*)(uintptr_t)sn,(const void*)(uintptr_t)wq,(const void*)(uintptr_t)wk,(void*)(uintptr_t)qo,(void*)(uintptr_t)ko,(void*)(uintptr_t)vo,(float*)(uintptr_t)qr,(float*)(uintptr_t)kr,d[0],d[1],d[2],d[3],d[4],d[5],st);}\nint h100_b1_san_qkv_b(const uint64_t *p,int64_t dwpe,const int32_t *d,void *st){return alien_h100_qkv_rope_bwd((const void*)(uintptr_t)p[0],(const float*)(uintptr_t)p[1],(const float*)(uintptr_t)p[2],(const void*)(uintptr_t)p[3],(const void*)(uintptr_t)p[4],(const float*)(uintptr_t)p[5],(const float*)(uintptr_t)p[6],(const void*)(uintptr_t)p[7],(const void*)(uintptr_t)p[8],(const void*)(uintptr_t)p[9],(void*)(uintptr_t)p[10],(void*)(uintptr_t)p[11],(void*)(uintptr_t)p[12],(float*)(uintptr_t)p[13],dwpe,d[0],d[1],d[2],d[3],d[4],st);}\nint h100_b1_san_kvq_d(const uint64_t *p,const int32_t *d,float sc,void *st){return alien_h100_kvq_decode((const void*)(uintptr_t)p[0],(const void*)(uintptr_t)p[1],(const void*)(uintptr_t)p[2],(const float*)(uintptr_t)p[3],(const float*)(uintptr_t)p[4],(const int32_t*)(uintptr_t)p[5],(const int32_t*)(uintptr_t)p[6],(void*)(uintptr_t)p[7],(float*)(uintptr_t)p[8],(float*)(uintptr_t)p[9],d[0],d[1],d[2],d[3],d[4],d[5],sc,d[6],st);}\nint main(void){return h100_b1_sanity_main();}\n' \
	  | $(CC) -std=c11 -O2 -I. -x c - -c -o $(HOST_BUILD_DIR)/h100_b1_san_tramp.o
	$(CC) -O2 $(HOST_BUILD_DIR)/h100_b1_sanity.o $(HOST_BUILD_DIR)/h100_b1_san_tramp.o $(B1_SO) \
	  -Wl,-rpath,'$$ORIGIN' $(EXTRA_LDFLAGS) -lcuda -ldl -lpthread -lm -o $@

$(B2_SO): $(B2_ALN_SRCS) h100_cu_driver.c h100_b2_exports.map alien_h100_batch2.h \
    ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b2_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b2_host.o --file h100_b2_host.aln
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -include alien_h100_batch2.h -c h100_cu_driver.c -o $(HOST_BUILD_DIR)/h100_cu_driver.o
	$(CC) -shared -Wl,--no-undefined -Wl,-z,nodelete -Wl,--version-script=h100_b2_exports.map -o $@ \
	  $(HOST_BUILD_DIR)/h100_b2_host.o $(HOST_BUILD_DIR)/h100_cu_driver.o -ldl -lpthread -lm $(EXTRA_LDFLAGS)

$(B2_SAN): $(B2_SO) h100_b2_sanity.aln alien_h100_batch2.h
	@mkdir -p $(HOST_BUILD_DIR)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix h100b2san_ --lib-dir ../../../lib \
	  --out-obj $(HOST_BUILD_DIR)/h100_b2_sanity.o --file h100_b2_sanity.aln
	printf '#include "alien_h100_batch2.h"\nextern int h100_b2_sanity_main(void);\nint h100_san_call_fa(uint64_t q,uint64_t k,uint64_t v,uint64_t cu,uint64_t o,int b,int hq,int hkv,int d,int tt,int msl,const int64_t *s,float sc,int c,void *st){return alien_h100_embed_varlen_fa_bf16((const uint16_t*)(uintptr_t)q,(const uint16_t*)(uintptr_t)k,(const uint16_t*)(uintptr_t)v,(const int32_t*)(uintptr_t)cu,(uint16_t*)(uintptr_t)o,b,hq,hkv,d,tt,msl,s[0],s[1],s[2],sc,c,st);}\nint main(void){return h100_b2_sanity_main();}\n' \
	  | $(CC) -std=c11 -O2 -I. -x c - -c -o $(HOST_BUILD_DIR)/h100_b2_san_tramp.o
	$(CC) -O2 $(HOST_BUILD_DIR)/h100_b2_sanity.o $(HOST_BUILD_DIR)/h100_b2_san_tramp.o $(B2_SO) \
	  -Wl,-rpath,'$$ORIGIN' $(EXTRA_LDFLAGS) -lcuda -ldl -lpthread -lm -o $@

clean:
	rm -f $(B1_SO) $(B1_SAN) $(B2_SO) $(B2_SAN)
	rm -rf $(HOST_BUILD_DIR)

ptx-gen: ../../../lib/common_util.aln ../../../lib/ml/cuda_ptx_util.aln ../../../lib/sh.aln ../../../lib/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln hopper_rmsnorm.aln hopper_ggemm.aln hopper_fa3_ops.aln hopper_fa3.aln hopper_soc.aln emit_hopper_soc_ptx.aln $(B1_ALN_SRCS) emit_h100_b1_ptx.aln $(B2_ALN_SRCS) emit_h100_b2_ptx.aln
	@set -eu; d=$$(mktemp -d); trap "rm -rf -- \"$$d\"" EXIT; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_hopper_soc_ptx.aln --emit-ptx "$$d"; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_h100_b1_ptx.aln --emit-ptx "$$d"; \
	$(ALIEN_RUN) --lib-dir ../../../lib emit_h100_b2_ptx.aln --emit-ptx "$$d"; \
	tot=0; \
	for pair in rms_sm90a:2 sm90a:4 h100_b1_flash_decode:6 h100_b1_fp8:9 h100_b1_qkv_rope:11 h100_b1_swiglu:13 h100_b1_swiglu_fast:1 h100_b1_kvq:4 h100_b2_moe:11 h100_b2_embed:7 h100_b2_w4a16:5 h100_b2_w8a16_rms:9; do \
		base=$${pair%:*}; want=$${pair#*:}; \
		$(PTXAS) -arch=sm_90a -v "$$d/$$base.ptx" -o "$$d/$$base.cubin" 2>"$$d/$$base.log"; \
		cat "$$d/$$base.log"; \
		got=$$(grep -c "Compiling entry function" "$$d/$$base.log"); \
		test "$$got" -eq "$$want" || { echo "ERROR: $$base expected $$want entries, got $$got"; exit 1; }; \
		awk -v w="$$want" '/stack frame|spill stores|spill loads/{tot++; if ($$0 !~ /(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads/) bad++} END{if (tot < w || bad > 0) exit 1}' "$$d/$$base.log" || { echo "ERROR: non-zero spill/stack or missing stats in $$base"; exit 1; }; \
		tot=$$((tot + got)); \
	done; \
	echo "[PASS] Pure-Alien Hopper PTX 8.5 ($$tot/82 sm_90a entries, 0 spills, 0 stack)"

.PHONY: all clean ptx-gen
