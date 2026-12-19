ALIEN ?= ../../../build/alien
BUILD_DIR ?= build
CC ?= cc
CXX ?= c++
NVCC ?= nvcc

ALN_SRCS := fsm_layout.aln fsm_vocab.aln fsm_dpda.aln fsm_regex.aln fsm_json_schema.aln fsm_ebnf.aln fsm_matcher.aln

.PHONY: all lib clean test test-adversarial fuzz cuda

all: lib

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

lib: $(BUILD_DIR)/alien_fsm.o $(BUILD_DIR)/libalien_fsm.so

$(BUILD_DIR)/alien_fsm.o $(BUILD_DIR)/alien_fsm.h: $(ALN_SRCS) | $(BUILD_DIR)
	$(ALIEN) --lib-dir . --lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2 \
	  --file fsm_matcher.aln --out-obj $(BUILD_DIR)/alien_fsm.o --emit-header $(BUILD_DIR)/alien_fsm.h

$(BUILD_DIR)/libalien_fsm.so: $(ALN_SRCS) | $(BUILD_DIR)
	$(ALIEN) --lib-dir . --lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2 \
	  --file fsm_matcher.aln --link-shared $(BUILD_DIR)/libalien_fsm.so

test: lib
	ALIEN_FSM_LIB=$(CURDIR)/$(BUILD_DIR)/libalien_fsm.so python3 tests/test_smoke.py

test-adversarial: lib
	$(ALIEN) --lib-dir tests --file tests/test_adversarial.aln --link-exe $(BUILD_DIR)/test_adversarial --link-lib alien_fsm --link-dir $(BUILD_DIR)
	LD_LIBRARY_PATH="$(CURDIR)/$(BUILD_DIR):$$LD_LIBRARY_PATH" ./$(BUILD_DIR)/test_adversarial

fuzz: lib
	ALIEN_FSM_LIB=$(CURDIR)/$(BUILD_DIR)/libalien_fsm.so python3 tests/fuzz_100k.py

cuda: $(BUILD_DIR)/alien_fsm.o
	$(NVCC) -O3 -arch=sm_80 -std=c++17 \
	  cuda/alien_fsm_mask.cu cuda/bench_gpu_a100.cu $(BUILD_DIR)/alien_fsm.o \
	  -lcudart -lcublas -lpthread -ldl -lm -o $(BUILD_DIR)/bench_gpu_a100

clean:
	rm -rf $(BUILD_DIR)
