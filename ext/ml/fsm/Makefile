ALIEN ?= ../../../build/alien
ALIEN_LIB ?= ../../../lib
BUILD_DIR ?= build
BUILD_ABS := $(abspath $(BUILD_DIR))
CC ?= cc
CXX ?= c++
NVCC ?= nvcc

ALN_SRCS := fsm_layout.aln fsm_vocab.aln fsm_dpda.aln fsm_regex.aln fsm_json_schema.aln fsm_ebnf.aln fsm_matcher.aln

.PHONY: all lib clean test test-adversarial fuzz cuda

all: lib

$(BUILD_ABS):
	mkdir -p $(BUILD_ABS)

lib: $(BUILD_ABS)/alien_fsm.o $(BUILD_ABS)/libalien_fsm.so

$(BUILD_ABS)/alien_fsm.o $(BUILD_ABS)/alien_fsm.h: $(ALN_SRCS) | $(BUILD_ABS)
	$(ALIEN) --lib-dir . --lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2 \
	  --file fsm_matcher.aln --out-obj $(BUILD_ABS)/alien_fsm.o --emit-header $(BUILD_ABS)/alien_fsm.h

$(BUILD_ABS)/libalien_fsm.so: $(ALN_SRCS) | $(BUILD_ABS)
	$(ALIEN) --lib-dir . --lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2 \
	  --file fsm_matcher.aln --link-shared $(BUILD_ABS)/libalien_fsm.so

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

cuda: $(BUILD_ABS)/alien_fsm.o
	$(NVCC) -O3 -arch=sm_80 -std=c++17 \
	  cuda/alien_fsm_mask.cu cuda/bench_gpu_a100.cu $(BUILD_ABS)/alien_fsm.o \
	  -lcudart -lcublas -lpthread -ldl -lm -o $(BUILD_ABS)/bench_gpu_a100

clean:
	rm -rf $(BUILD_DIR)
