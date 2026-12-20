# AlienMoE (Pure-OSS) Makefile -- A100 (sm_80) and H100 (sm_90a)
SHELL := /bin/bash
ifeq ($(filter grouped-target,$(.FEATURES)),)
  $(error AlienMoE Makefile requires GNU Make >= 4.3 (grouped targets))
endif
CUDA_HOME   ?= /usr/local/cuda
CUDA_INC    ?= $(CUDA_HOME)/include
CUDA_LIBDIR ?= $(CUDA_HOME)/lib64
NVCC        ?= $(CUDA_HOME)/bin/nvcc
CS          ?= $(CUDA_HOME)/bin/compute-sanitizer
CC          ?= cc
ALIEN_BIN   ?= ../../../build/alien
ARCH        ?= dual

ifeq ($(ARCH),dual)
  GENCODE_FLAGS := -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a
else ifeq ($(ARCH),sm_90a)
  GENCODE_FLAGS := -gencode arch=compute_90a,code=sm_90a
else
  GENCODE_FLAGS := -gencode arch=compute_80,code=sm_80
endif

NVCC_FLAGS := -O3 -std=c++17 -I$(CUDA_INC) $(GENCODE_FLAGS) \
              --expt-relaxed-constexpr -ftz=false \
              -Xcompiler -fPIC -Xptxas -v,-O3

LDFLAGS      := -L$(CUDA_LIBDIR) -Wl,-rpath,$(CUDA_LIBDIR) -lcudart -lcuda
NVCC_LDFLAGS := -L$(CUDA_LIBDIR) -Xlinker -rpath,$(CUDA_LIBDIR) -lcudart -lcuda
OBJ           := amoe_engine_$(ARCH).o
SO_ARCH       := libalien_moe_$(ARCH).so
MANIFEST_ARCH := libalien_moe_$(ARCH).manifest.json
AR_ARCH       := libalien_moe_$(ARCH).a

CUH_FILES := $(wildcard *.cuh)

.PHONY: all check-loc check-headers check-build-freshness test-moe sanitize-moe bench-moe clean FORCE

all: check-loc check-headers $(SO_ARCH) $(MANIFEST_ARCH) $(AR_ARCH) libalien_moe.so amoe_source_manifest.json libalien_moe.a

check-loc:
	@for f in $(CUH_FILES); do \
	  n=$$(wc -l < "$$f"); \
	  if [ "$$n" -gt 350 ]; then \
	    echo "FAIL: $$f has $$n lines (> 350 LOC cap)"; exit 1; \
	  fi; \
	  echo "OK LOC: $$f ($$n <= 350)"; \
	done

check-headers:
	@set -euo pipefail; td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-hdr.XXXXXX"); \
	trap 'rm -rf "$$td"' EXIT; \
	$(CC) -std=c11 -Wall -Wextra -Werror -fsyntax-only alien_moe_cuda.h; \
	printf '#include <cuda_runtime.h>\n#include "alien_moe_cuda.h"\n' > "$$td/a.cu"; \
	printf '#include "alien_moe_cuda.h"\n#include <cuda_runtime.h>\n' > "$$td/b.cu"; \
	$(NVCC) -std=c++17 -I. -I$(CUDA_INC) -c "$$td/a.cu" -o /dev/null; \
	$(NVCC) -std=c++17 -I. -I$(CUDA_INC) -c "$$td/b.cu" -o /dev/null; \
	echo "OK HEADERS: C11 + dual-order NVCC passed"

SNAPSHOT_STALE := $(shell \
  if [ ! -f "$(MANIFEST_ARCH)" ] || [ ! -f "$(SO_ARCH)" ]; then echo FORCE; exit 0; fi; \
  m_src=$$(sed -n 's/^[[:space:]]*"source_manifest_sha256":[[:space:]]*"\([0-9a-f]\{64\}\)".*/\1/p' "$(MANIFEST_ARCH)" | head -n1); \
  m_lib=$$(sed -n 's/^[[:space:]]*"library_sha256":[[:space:]]*"\([0-9a-f]\{64\}\)".*/\1/p' "$(MANIFEST_ARCH)" | head -n1); \
  l_lib=$$(sha256sum "$(SO_ARCH)" | awk '{print $$1}'); \
  l_src=$$(for f in $$(printf '%s\n' alien_moe_cuda.h amoe_engine.cu amoe_*.cuh | LC_ALL=C sort -u); do \
    [ -f "$$f" ] || continue; \
    h=$$(sha256sum "$$f" | awk '{print $$1}'); \
    printf '%s:%s\n' "$$f" "$$h"; \
  done | sha256sum | awk '{print $$1}'); \
  if [ -z "$$m_src" ] || [ -z "$$m_lib" ] || [ "$$l_src" != "$$m_src" ] || [ "$$l_lib" != "$$m_lib" ]; then echo FORCE; fi)

$(OBJ) $(SO_ARCH) $(MANIFEST_ARCH) $(AR_ARCH) &: amoe_engine.cu alien_moe_cuda.h $(CUH_FILES) $(SNAPSHOT_STALE)
	@set -euo pipefail; \
	snap=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-snap.XXXXXX"); \
	trap 'chmod -R u+w "$$snap" 2>/dev/null || true; rm -rf "$$snap"' EXIT; \
	chmod 0700 "$$snap"; \
	files=$$(printf '%s\n' alien_moe_cuda.h amoe_engine.cu amoe_*.cuh | LC_ALL=C sort -u); \
	while IFS= read -r f; do \
	  [ -n "$$f" ] || continue; \
	  cp -f "$$f" "$$snap/$$f"; \
	  chmod 0444 "$$snap/$$f"; \
	done <<< "$$files"; \
	$(NVCC) $(NVCC_FLAGS) -I"$$snap" -c "$$snap/amoe_engine.cu" -o "$$snap/$(OBJ)" 2>&1 | tee ptxas_$(ARCH).log; \
	if grep -E '([1-9][0-9]* bytes stack frame|[1-9][0-9]* bytes spill)' ptxas_$(ARCH).log; then \
	  echo "FAIL: PTXAS register spill or stack frame detected on $(ARCH)!"; exit 1; \
	fi; \
	echo "OK PTXAS: 0 bytes stack frame, 0 bytes spill stores/loads on $(ARCH)"; \
	$(CC) -shared -o "$$snap/$(SO_ARCH)" "$$snap/$(OBJ)" $(LDFLAGS); \
	ar rcs "$$snap/$(AR_ARCH)" "$$snap/$(OBJ)"; \
	lib_sha=$$(sha256sum "$$snap/$(SO_ARCH)" | awk '{print $$1}'); \
	ledger=""; count=0; \
	while IFS= read -r f; do \
	  [ -n "$$f" ] || continue; \
	  h=$$(sha256sum "$$snap/$$f" | awk '{print $$1}'); \
	  ledger="$${ledger}$${f}:$${h}"$$'\n'; \
	  count=$$((count + 1)); \
	done <<< "$$files"; \
	src_sha=$$(printf '%s' "$$ledger" | sha256sum | awk '{print $$1}'); \
	{ \
	  printf '{\n'; \
	  printf '  "arch": "%s",\n' "$(ARCH)"; \
	  printf '  "library_name": "%s",\n' "$(SO_ARCH)"; \
	  printf '  "library_sha256": "%s",\n' "$$lib_sha"; \
	  printf '  "source_manifest_sha256": "%s",\n' "$$src_sha"; \
	  printf '  "file_count": %d,\n' "$$count"; \
	  printf '  "files": {\n'; \
	  idx=0; \
	  while IFS= read -r f; do \
	    [ -n "$$f" ] || continue; \
	    idx=$$((idx + 1)); \
	    h=$$(sha256sum "$$snap/$$f" | awk '{print $$1}'); \
	    if [ "$$idx" -lt "$$count" ]; then \
	      printf '    "%s": "%s",\n' "$$f" "$$h"; \
	    else \
	      printf '    "%s": "%s"\n' "$$f" "$$h"; \
	    fi; \
	  done <<< "$$files"; \
	  printf '  }\n'; \
	  printf '}\n'; \
	} > "$$snap/$(MANIFEST_ARCH)"; \
	mv -f "$$snap/$(OBJ)" "$(OBJ)"; \
	mv -f "$$snap/$(SO_ARCH)" "$(SO_ARCH)"; \
	mv -f "$$snap/$(AR_ARCH)" "$(AR_ARCH)"; \
	mv -f "$$snap/$(MANIFEST_ARCH)" "$(MANIFEST_ARCH)"

libalien_moe.so: $(SO_ARCH) $(MANIFEST_ARCH) FORCE
	cp -f $(SO_ARCH) $@

amoe_source_manifest.json: $(MANIFEST_ARCH) FORCE
	cp -f $(MANIFEST_ARCH) $@

libalien_moe.a: $(AR_ARCH) FORCE
	cp -f $(AR_ARCH) $@

check-build-freshness:
	@set -euo pipefail; \
	if ! command -v "$(firstword $(CC))" >/dev/null 2>&1; then \
	  echo "[SKIP] check-build-freshness: host C compiler ($(CC)) not found"; exit 0; \
	fi; \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-fresh.XXXXXX"); \
	trap 'rm -rf "$$td"' EXIT; \
	cp Makefile "$$td/Makefile"; \
	printf 'int amoe_probe(void);\n' > "$$td/alien_moe_cuda.h"; \
	printf '#include "amoe_common.cuh"\nint amoe_probe(void) { return AMOE_VAL + AMOE_ARCH_ID; }\n' > "$$td/amoe_engine.cu"; \
	for f in amoe_*.cuh; do \
	  if [ "$$f" = "amoe_common.cuh" ]; then printf '#define AMOE_VAL 110\n' > "$$td/$$f"; \
	  else printf '/* %s */\n' "$$f" > "$$td/$$f"; fi; \
	done; \
	printf '#!/usr/bin/env bash\nset -euo pipefail\nsrc=""; out=""; inc=""; aid=1\nwhile [ $$# -gt 0 ]; do case "$$1" in -c) src="$$2"; shift 2;; -o) out="$$2"; shift 2;; -I*) inc="$$inc $$1"; shift;; *compute_90a*) aid=2; shift;; *) shift;; esac; done\n[ "$$out" = "/dev/null" ] && exit 0\ncf="$$(dirname "$$0")/cnt"\nn=$$(cat "$$cf" 2>/dev/null || echo 0); n=$$((n+1)); echo "$$n" > "$$cf"\nif [ "$$n" -eq 1 ]; then printf "#define AMOE_VAL 220\\n" > "$$(dirname "$$0")/amoe_common.cuh"; fi\n$(CC) -O2 -fPIC -DAMOE_ARCH_ID=$$aid -x c $$inc -c "$$src" -o "$$out"\n' > "$$td/fake_nvcc"; \
	chmod +x "$$td/fake_nvcc"; \
	mkdir -p "$$td/inc"; touch "$$td/inc/cuda_runtime.h"; \
	printf '#include <stdio.h>\n#include <dlfcn.h>\nint main(int c,char**v){void*h=dlopen(v[1],RTLD_NOW);int(*fn)(void)=(int(*)(void))dlsym(h,"amoe_probe");printf("%%d\\n",fn());dlclose(h);return 0;}\n' > "$$td/run.c"; \
	$(CC) -O2 "$$td/run.c" -o "$$td/run" -ldl; \
	$(MAKE) -s -C "$$td" all ARCH=dual NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	test "$$("$$td/run" "$$td/libalien_moe_dual.so")" = "112"; \
	$(MAKE) -s -C "$$td" all ARCH=dual NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	test "$$("$$td/run" "$$td/libalien_moe_dual.so")" = "222"; \
	c2=$$(cat "$$td/cnt"); \
	$(MAKE) -s -C "$$td" all ARCH=dual NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	c3=$$(cat "$$td/cnt"); test "$$((c3 - c2))" -eq 0; \
	$(MAKE) -s -C "$$td" all ARCH=sm_80 NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	test "$$("$$td/run" "$$td/libalien_moe.so")" = "221"; \
	$(MAKE) -s -C "$$td" all ARCH=dual NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	test "$$("$$td/run" "$$td/libalien_moe.so")" = "222"; \
	cmp -s "$$td/amoe_source_manifest.json" "$$td/libalien_moe_dual.manifest.json"; \
	rm -f "$$td/libalien_moe_dual.manifest.json"; \
	c4=$$(cat "$$td/cnt"); \
	$(MAKE) -s -C "$$td" all ARCH=dual NVCC="$$td/fake_nvcc" CUDA_INC="$$td/inc" LDFLAGS=""; \
	c5=$$(cat "$$td/cnt"); test "$$((c5 - c4))" -eq 1; \
	echo "OK BUILD-FRESHNESS: mid-compile edit rebuild + no-op + dual->sm_80->dual switch-back + missing-manifest rebuild passed"

test-moe:
	@set -euo pipefail; \
	$(MAKE) check-build-freshness; \
	if [ ! -x "$(NVCC)" ] || [ ! -f "$(CUDA_INC)/cuda_runtime.h" ]; then \
	  echo "[SKIP] test-moe: nvcc or cuda_runtime.h not found (set CUDA_HOME)"; exit 0; \
	fi; \
	$(MAKE) all ARCH=$(ARCH) CUDA_HOME=$(CUDA_HOME) CUDA_INC=$(CUDA_INC) CUDA_LIBDIR=$(CUDA_LIBDIR) NVCC=$(NVCC); \
	if ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi -L >/dev/null 2>&1; then \
	  echo "[SKIP] test-moe: CUDA GPU not available on host (build + headers + 0-spill ptxas verified)"; exit 0; \
	fi; \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-test.XXXXXX"); \
	trap 'rm -rf "$$td"' EXIT; \
	$(NVCC) -O3 -std=c++17 -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -ffp-contract=off,-fno-fast-math \
	  ../../../bench/ml/moe/test_alien_moe_cert.cu $(OBJ) \
	  -o "$$td/test_alien_moe_cert_prod" $(NVCC_LDFLAGS); \
	$(NVCC) -O3 -std=c++17 -DAMOE_TEST_FAULT_INJECT -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -fPIC,-ffp-contract=off,-fno-fast-math \
	  -c amoe_engine.cu -o "$$td/amoe_engine_fi.o"; \
	$(NVCC) -O3 -std=c++17 -DAMOE_TEST_FAULT_INJECT -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -ffp-contract=off,-fno-fast-math \
	  ../../../bench/ml/moe/test_alien_moe_cert.cu "$$td/amoe_engine_fi.o" \
	  -o "$$td/test_alien_moe_cert_fi" $(NVCC_LDFLAGS); \
	$(CC) -std=c11 -O2 -Wall -Wextra -I. -I$(CUDA_INC) ../../../bench/ml/moe/test_primary_ctx_interop.c \
	  $(AR_ARCH) -o "$$td/test_primary_ctx_interop" $(LDFLAGS) -lstdc++ -lm; \
	$(CC) -std=c11 -O2 -shared -fPIC -pthread -I$(CUDA_INC) ../../../bench/ml/moe/test_zero_alloc_pos_ctrl.c \
	  -o "$$td/libamoe_pos_ctrl.so" $(LDFLAGS) -lpthread; \
	$(CC) -std=c11 -O2 -Wall -Wextra -pthread -rdynamic -I. -I$(CUDA_INC) ../../../bench/ml/moe/test_zero_alloc.c \
	  -L. -Wl,-rpath,"$$(pwd)" -lalien_moe_$(ARCH) -o "$$td/test_zero_alloc" $(LDFLAGS) -ldl -lm -lpthread; \
	"$$td/test_alien_moe_cert_prod"; \
	"$$td/test_alien_moe_cert_fi" --only-fi; \
	"$$td/test_primary_ctx_interop"; \
	"$$td/test_zero_alloc" "$$td/libamoe_pos_ctrl.so"; \
	printf '#include <stdio.h>\n#include <cuda_runtime.h>\nint main(void){int n=0;struct cudaDeviceProp p;if(cudaGetDeviceCount(&n)!=cudaSuccess||n<=0||cudaGetDeviceProperties(&p,0)!=cudaSuccess)return 1;printf("%%d\\n",p.major);return 0;}\n' > "$$td/dev0_cc.c"; \
	$(CC) -std=c11 -O2 -I$(CUDA_INC) "$$td/dev0_cc.c" -o "$$td/dev0_cc" $(LDFLAGS); \
	cc_maj=$$("$$td/dev0_cc"); \
	if [ "$$cc_maj" -ge 9 ]; then \
	  if [ "$(ARCH)" = "sm_80" ]; then \
	    echo "FAIL: test-moe on Hopper logical device 0 (sm_$${cc_maj}x) requires ARCH=dual or ARCH=sm_90a so test_h100_longk_fp8 is not omitted"; exit 1; \
	  fi; \
	  $(NVCC) -O3 -std=c++17 -I. -I$(CUDA_INC) -gencode arch=compute_90a,code=sm_90a \
	    --expt-relaxed-constexpr -ftz=false ../../../bench/ml/moe/test_h100_longk_fp8.cu \
	    -L. -Xlinker -rpath,"$$(pwd)" -lalien_moe_$(ARCH) -o "$$td/test_h100_longk_fp8" $(NVCC_LDFLAGS); \
	  "$$td/test_h100_longk_fp8"; \
	else \
	  echo "[SKIP] test_h100_longk_fp8: CUDA logical device 0 is sm_$${cc_maj}x (< sm_90a)"; \
	fi; \
	if [ -x "$(ALIEN_BIN)" ]; then \
	  $(ALIEN_BIN) --lib-dir ../../../lib --file moe_bench.aln \
	    --link-exe "$$td/moe_bench_aln" --link-lib alien_moe_$(ARCH) --link-lib cudart \
	    --link-dir . --link-dir "$(CUDA_LIBDIR)"; \
	  LD_LIBRARY_PATH="$$(pwd):$(CUDA_LIBDIR):$${LD_LIBRARY_PATH:-}" "$$td/moe_bench_aln"; \
	else \
	  echo "[SKIP] test-moe (alien FFI): alien binary not found at $(ALIEN_BIN)"; \
	fi

sanitize-moe:
	@set -euo pipefail; \
	if [ ! -x "$(NVCC)" ] || [ ! -f "$(CUDA_INC)/cuda_runtime.h" ] || [ ! -x "$(CS)" ] || ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi -L >/dev/null 2>&1; then \
	  echo "[SKIP] sanitize-moe: nvcc, cuda_runtime.h, compute-sanitizer, or CUDA GPU not available"; exit 0; \
	fi; \
	$(MAKE) all ARCH=$(ARCH) CUDA_HOME=$(CUDA_HOME) CUDA_INC=$(CUDA_INC) CUDA_LIBDIR=$(CUDA_LIBDIR) NVCC=$(NVCC); \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-cs.XXXXXX"); \
	trap 'rm -rf "$$td"' EXIT; \
	$(NVCC) -O3 -std=c++17 -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -ffp-contract=off,-fno-fast-math \
	  ../../../bench/ml/moe/test_alien_moe_cert.cu $(OBJ) \
	  -o "$$td/test_alien_moe_cert_prod" $(NVCC_LDFLAGS); \
	$(NVCC) -O3 -std=c++17 -DAMOE_TEST_FAULT_INJECT -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -fPIC,-ffp-contract=off,-fno-fast-math \
	  -c amoe_engine.cu -o "$$td/amoe_engine_fi.o"; \
	$(NVCC) -O3 -std=c++17 -DAMOE_TEST_FAULT_INJECT -I. -I$(CUDA_INC) $(GENCODE_FLAGS) \
	  --expt-relaxed-constexpr -ftz=false -Xcompiler -ffp-contract=off,-fno-fast-math \
	  ../../../bench/ml/moe/test_alien_moe_cert.cu "$$td/amoe_engine_fi.o" \
	  -o "$$td/test_alien_moe_cert_fi" $(NVCC_LDFLAGS); \
	printf '#include <stdio.h>\n#include <cuda_runtime.h>\nint main(void){int n=0;struct cudaDeviceProp p;if(cudaGetDeviceCount(&n)!=cudaSuccess||n<=0||cudaGetDeviceProperties(&p,0)!=cudaSuccess)return 1;printf("%%d\\n",p.major);return 0;}\n' > "$$td/dev0_cc.c"; \
	$(CC) -std=c11 -O2 -I$(CUDA_INC) "$$td/dev0_cc.c" -o "$$td/dev0_cc" $(LDFLAGS); \
	cc_maj=$$("$$td/dev0_cc"); \
	if [ "$$cc_maj" -ge 9 ]; then \
	  if [ "$(ARCH)" = "sm_80" ]; then \
	    echo "FAIL: sanitize-moe on Hopper logical device 0 (sm_$${cc_maj}x) requires ARCH=dual or ARCH=sm_90a so test_h100_longk_fp8 is not omitted"; exit 1; \
	  fi; \
	  $(NVCC) -O3 -std=c++17 -I. -I$(CUDA_INC) -gencode arch=compute_90a,code=sm_90a \
	    --expt-relaxed-constexpr -ftz=false ../../../bench/ml/moe/test_h100_longk_fp8.cu \
	    -L. -Xlinker -rpath,"$$(pwd)" -lalien_moe_$(ARCH) -o "$$td/test_h100_longk_fp8" $(NVCC_LDFLAGS); \
	fi; \
	for tool in memcheck racecheck initcheck synccheck; do \
	  echo "=== compute-sanitizer --tool $$tool (production libalien_moe_$(ARCH).so) ==="; \
	  if [ "$$tool" = "racecheck" ] && [ "$$cc_maj" -lt 9 ]; then \
	    "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_prod" --only-core; \
	    "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_prod" --prod-model -1 --prod-batch decode; \
	    for pm in 0 1 2; do \
	      "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_prod" --prod-model "$$pm" --prod-batch prefill; \
	    done; \
	    for pmode in 0 1 2 3 4; do \
	      "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_prod" --prod-model 3 --prod-batch prefill --prod-mode "$$pmode"; \
	    done; \
	  else \
	    "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_prod"; \
	  fi; \
	  echo "=== compute-sanitizer --tool $$tool (fault-inject + barrier-skew) ==="; \
	  "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert_fi" --only-fi; \
	  if [ "$$cc_maj" -ge 9 ]; then \
	    echo "=== compute-sanitizer --tool $$tool (H100 Long-K production oracle) ==="; \
	    "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_h100_longk_fp8"; \
	  fi; \
	done

bench-moe:
	@set -euo pipefail; \
	if [ ! -x "$(NVCC)" ] || [ ! -f "$(CUDA_INC)/cuda_runtime.h" ] || ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi -L >/dev/null 2>&1; then \
	  echo "[SKIP] bench-moe: nvcc, cuda_runtime.h, or CUDA GPU not available"; exit 0; \
	fi; \
	$(MAKE) all ARCH=$(ARCH) CUDA_HOME=$(CUDA_HOME) CUDA_INC=$(CUDA_INC) CUDA_LIBDIR=$(CUDA_LIBDIR) NVCC=$(NVCC); \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-bench.XXXXXX"); \
	trap 'rm -rf "$$td"' EXIT; \
	$(NVCC) -O3 -std=c++17 -I. -I$(CUDA_INC) $(GENCODE_FLAGS) --expt-relaxed-constexpr -ftz=false \
	  ../../../bench/ml/moe/bench_alien_moe.cu $(OBJ) -o "$$td/bench_alien_moe" $(NVCC_LDFLAGS); \
	"$$td/bench_alien_moe"

clean:
	rm -f *.o *.so *.a ptxas_*.log *.manifest.json amoe_source_manifest.json
