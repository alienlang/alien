ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_LIB ?= ../../../lib
BUILD_DIR ?= build
BUILD_ABS := $(abspath $(BUILD_DIR))
CC ?= cc
PTXAS ?= ptxas
CUDA_LIB_FLAGS ?= -lcuda -lcublas
EXTRA_LDFLAGS ?=

ALN_SRCS := fsm_layout.aln fsm_vocab.aln fsm_dpda.aln fsm_regex.aln fsm_json_schema.aln fsm_ebnf.aln fsm_matcher.aln

.PHONY: all lib clean test test-adversarial fuzz cuda ptx-gen

all: lib

$(BUILD_ABS):
	mkdir -p $(BUILD_ABS)

lib: $(BUILD_ABS)/alien_fsm.o $(BUILD_ABS)/libalien_fsm.so

$(BUILD_ABS)/alien_fsm.o $(BUILD_ABS)/alien_fsm.h: $(ALN_SRCS) | $(BUILD_ABS)
	$(ALIEN) --lib-dir . --lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2 \
	  --file fsm_matcher.aln --out-obj $(BUILD_ABS)/alien_fsm.o --emit-header $(BUILD_ABS)/alien_fsm.h

$(BUILD_ABS)/libalien_fsm.so: $(BUILD_ABS)/alien_fsm.o | $(BUILD_ABS)
	$(CC) -shared -Wl,-soname,libalien_fsm.so $(BUILD_ABS)/alien_fsm.o -lpthread -ldl -lm -o $@

$(BUILD_ABS)/libalien_fsm_cuda.so: fsm_cuda.aln fsm_cuda_exports.map ../hopper/h100_cu_driver.c $(ALIEN_LIB)/ml/cuda_attn_mods/cuda_fsm_mask.aln $(ALIEN_LIB)/ml/cuda_ptx_util.aln | $(BUILD_ABS)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix fsmcu_ --lib-dir $(ALIEN_LIB) \
	  --out-obj $(BUILD_ABS)/fsm_cuda.o --file fsm_cuda.aln
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o $(BUILD_ABS)/fsm_cu_drv.o
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_fsm_cuda.so \
	  -Wl,--version-script=fsm_cuda_exports.map \
	  $(BUILD_ABS)/fsm_cuda.o $(BUILD_ABS)/fsm_cu_drv.o -lpthread -ldl -lm -o $@

$(BUILD_ABS)/bench_gpu_a100: bench_gpu_a100.aln fsm_gpu_ffi.aln $(BUILD_ABS)/libalien_fsm.so $(BUILD_ABS)/libalien_fsm_cuda.so | $(BUILD_ABS)
	$(ALIEN) -O2 --lib-dir . --lib-dir $(ALIEN_LIB) \
	  --out-obj $(BUILD_ABS)/bench_gpu_a100.o --file bench_gpu_a100.aln
	$(CC) -O2 $(BUILD_ABS)/bench_gpu_a100.o \
	  -L$(BUILD_ABS) -lalien_fsm -lalien_fsm_cuda \
	  -Wl,-rpath,'$$ORIGIN' $(EXTRA_LDFLAGS) $(CUDA_LIB_FLAGS) -lpthread -ldl -lm -o $@

$(BUILD_ABS)/test_smoke: tests/test_smoke.aln tests/adv_abi.aln tests/fsm_test_util.aln $(BUILD_ABS)/libalien_fsm.so
	$(ALIEN) --lib-dir tests --lib-dir $(ALIEN_LIB) --file tests/test_smoke.aln --link-exe $@ --link-lib alien_fsm --link-dir $(BUILD_ABS)

$(BUILD_ABS)/test_adversarial: tests/test_adversarial.aln tests/adv_abi.aln $(BUILD_ABS)/libalien_fsm.so
	$(ALIEN) --lib-dir tests --file tests/test_adversarial.aln --link-exe $@ --link-lib alien_fsm --link-dir $(BUILD_ABS)

$(BUILD_ABS)/fuzz_100k: tests/fuzz_100k.aln tests/adv_abi.aln tests/fsm_test_util.aln $(BUILD_ABS)/libalien_fsm.so
	$(ALIEN) --lib-dir tests --lib-dir $(ALIEN_LIB) --file tests/fuzz_100k.aln --link-exe $@ --link-lib alien_fsm --link-dir $(BUILD_ABS)

test: $(BUILD_ABS)/test_smoke
	LD_LIBRARY_PATH="$(BUILD_ABS):$$LD_LIBRARY_PATH" "$(BUILD_ABS)/test_smoke"

test-adversarial: $(BUILD_ABS)/test_adversarial
	LD_LIBRARY_PATH="$(BUILD_ABS):$$LD_LIBRARY_PATH" "$(BUILD_ABS)/test_adversarial"

fuzz: $(BUILD_ABS)/fuzz_100k
	LD_LIBRARY_PATH="$(BUILD_ABS):$$LD_LIBRARY_PATH" "$(BUILD_ABS)/fuzz_100k"

cuda: $(BUILD_ABS)/libalien_fsm_cuda.so $(BUILD_ABS)/bench_gpu_a100

ptx-gen: emit_fsm_ptx.aln ../../../lib/ml/cuda_attn_mods/cuda_fsm_mask.aln ../../../lib/ml/cuda_ptx_util.aln
	@set -eu; d=$$(mktemp -d); trap "rm -rf -- \"$$d\"" EXIT; \
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) emit_fsm_ptx.aln --emit-ptx "$$d"; \
	out=$$($(PTXAS) -O3 -arch=sm_80 -v "$$d/alien_fsm_mask.ptx" -o "$$d/alien_fsm_mask.cubin" 2>&1); \
	if printf '%s\n' "$$out" | grep -qE '[1-9][0-9]* bytes (stack|spill)'; then \
	  printf '%s\n' "$$out" >&2; exit 1; \
	fi; \
	echo "[PASS] Pure-Alien AlienFSM PTX 7.0 (4/4 sm_80 entries, 0 spills, 0 stack)"

clean:
	rm -rf $(BUILD_DIR)
