# AlienEmbed: Zero-KV Ragged-Packed Embedding & Multimodal Engine (100% Pure-Alien .aln -> PTX 7.0 sm_80, zero nvcc)
CUDA_ROOT ?= /usr/local/cuda
PTXAS ?= $(CUDA_ROOT)/bin/ptxas
CUDA_LIB ?= $(CUDA_ROOT)/lib64

ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_LIB_DIR ?= ../../../lib
CC ?= cc
HOST_CC ?= cc
HOST_BUILD := build
EXTRA_LDFLAGS ?=
CUDA_LIB_FLAGS ?= -lcuda -lcublasLt

AE_PTX_SRCS := $(ALIEN_LIB_DIR)/common_util.aln $(ALIEN_LIB_DIR)/ml/cuda_ptx_util.aln \
	$(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_common.aln $(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_flash.aln \
	$(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_norms.aln $(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_ops.aln \
	$(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_pool.aln $(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_vit.aln \
	$(ALIEN_LIB_DIR)/ml/ptx_mods/ae_ptx_all.aln
AE_ENGINE_SRCS := ae_cuda_ffi.aln ae_safetensors.aln ae_gemm.aln ae_state.aln \
	ae_loader.aln ae_forward.aln ae_validate.aln ae_engine.aln

.PHONY: all cuda ptx-check memcheck gate-a aln test-host test-tok clean

all: cuda ptx-check

cuda: libalien_embed_cuda.so

ae_engine.o: $(AE_ENGINE_SRCS) $(AE_PTX_SRCS)
	$(ALIEN) --lib -O2 --strict-c-abi --lib-prefix ae_ --lib-dir . --lib-dir $(ALIEN_LIB_DIR) \
	  --out-obj $@ --file ae_engine.aln

ae_cu_drv.o: ../hopper/h100_cu_driver.c
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o $@

libalien_embed_cuda.so: ae_engine.o ae_cu_drv.o ae_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_embed_cuda.so \
	  -Wl,--version-script=ae_exports.map \
	  ae_engine.o ae_cu_drv.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -Wl,-rpath,$(CUDA_LIB) $(CUDA_LIB_FLAGS) -lpthread -ldl -lm -o $@

ptx-check: emit_embed_ptx.aln $(AE_PTX_SRCS)
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) emit_embed_ptx.aln --emit-ptx ae_all_kernels.ptx
	$(PTXAS) -O3 -arch=sm_80 -v ae_all_kernels.ptx -o ae_all_sm80.cubin > ae_sm80.ptxas.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' ae_sm80.ptxas.log)" -eq 32
	$(PTXAS) -O3 -arch=sm_90a -v ae_all_kernels.ptx -o ae_all_sm90a.cubin > ae_sm90a.ptxas.log 2>&1
	test "$$(grep -Ec '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' ae_sm90a.ptxas.log)" -eq 32
	rm -f ae_sm80.ptxas.log ae_sm90a.ptxas.log

test_memcheck: test_memcheck.aln libalien_embed_cuda.so
	$(ALIEN) -O2 --lib-dir $(ALIEN_LIB_DIR) --out-obj test_memcheck.o --file test_memcheck.aln
	$(CC) -O2 test_memcheck.o -L. -lalien_embed_cuda $(EXTRA_LDFLAGS) -Wl,--allow-shlib-undefined -Wl,-rpath,'$$ORIGIN' -Wl,-rpath,$(CUDA_LIB) -lpthread -ldl -lm -o $@

memcheck: test_memcheck
	$(CUDA_ROOT)/compute-sanitizer/compute-sanitizer --tool memcheck ./test_memcheck

GATE_A := ../../../bench/ml/embed
GATE_A_LIB := ../../../bench/ml/diffusion
gate_a_parity: $(GATE_A)/gate_a_parity.aln $(GATE_A)/gate_a_parity_core.aln $(GATE_A_LIB)/bench_h100_synthetic_core.aln \
	$(GATE_A_LIB)/bench_abba_core.aln $(addprefix $(ALIEN_LIB_DIR)/,internal_util.aln json_scan.aln result.aln \
	sh.aln sjson.aln str.aln) embed_ffi.aln embed_packer.aln libalien_embed_cuda.so
	$(ALIEN) -O2 --lib-dir $(ALIEN_LIB_DIR) --lib-dir . --lib-dir $(GATE_A) --lib-dir $(GATE_A_LIB) --out-obj gate_a_parity.o --file $(GATE_A)/gate_a_parity.aln
	$(CC) -O2 gate_a_parity.o -L. -lalien_embed_cuda $(EXTRA_LDFLAGS) -Wl,--allow-shlib-undefined -Wl,-rpath,'$$ORIGIN' -Wl,-rpath,$(CUDA_LIB) -lpthread -ldl -lm -o $@

# Needs a GPU, checkpoints in models/ of the checkout, and a python3 with PyTorch and Transformers.
gate-a: gate_a_parity
	cd ../../.. && exec ./ext/ml/embed/gate_a_parity

aln: libalien_embed_cuda.so
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file embed_serve.aln --link-exe alien-embed-serve --link-lib alien_embed_cuda --link-dir .
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file embed_vision.aln --link-exe alien-embed-vision --link-lib alien_embed_cuda --link-dir .
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file bench_text_stock.aln --link-exe alien-embed-text --link-lib alien_embed_cuda --link-dir .

# Functions that ae_cuda_host_stub.als may call: libc, then the freestanding core.
HOST_STUB_EXTERNS := getenv:1:gpr:0 calloc:2:gpr:0 free:1:void:0 fopen:2:gpr:0 fputc:2:gpr:0 fclose:1:gpr:0 \
	poll:3:gpr:0 ae_stub_fs_check_preset:7:gpr:0 ae_stub_fs_atoi:1:gpr:0 ae_stub_fs_has_text:1:gpr:0 \
	ae_stub_fs_init:10:gpr:0 ae_stub_fs_buf_bytes:3:gpr:0 ae_stub_fs_submit_begin:4:gpr:0 \
	ae_stub_fs_batch_delay:2:gpr:0 ae_stub_fs_submit_finish:3:gpr:0

define compile-host-stub-core
$(ALIEN) --lib --freestanding -O2 --caps ffi --verify-ir --lib-dir $(ALIEN_LIB_DIR) --out-obj $(HOST_BUILD)/ae_cuda_host_stub_fs.o --file tests/cuda_stubs/ae_cuda_host_stub_fs.aln
endef

# The libraries that define these functions carry no xa_leafsig symbols, so the link points each one at a no-op leaf.
define link-host-stub
$(ALIEN) -O2 --file tests/cuda_stubs/ae_cuda_host_stub.als --out-obj $(HOST_BUILD)/ae_cuda_host_stub_shim.o --verify-ir $(addprefix --allow-extern-leaf ,$(HOST_STUB_EXTERNS))
$(HOST_CC) -fPIC -shared -Wl,--version-script=ae_exports.map $(HOST_BUILD)/ae_cuda_host_stub_shim.o $(HOST_BUILD)/ae_cuda_host_stub_fs.o $$(nm -u $(HOST_BUILD)/ae_cuda_host_stub_shim.o | grep xa_leafsig | awk '{print "-Wl,--defsym="$$2"=leafsig_noop"}') -o $(HOST_BUILD)/libalien_embed_cuda_stub.so
endef

# The tokenizer, packer and image regressions alone, without the end-to-end test that
# launches its binaries from ./build. CI runs this in a temporary HOST_BUILD.
test-tok:
	mkdir -p $(HOST_BUILD)
	$(compile-host-stub-core)
	$(link-host-stub)
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file test_embed_aln.aln --link-exe $(HOST_BUILD)/test_embed_aln --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_embed_aln

test-host:
	mkdir -p $(HOST_BUILD)
	$(ALIEN) -O2 --lib-dir $(ALIEN_LIB_DIR) --out-obj $(HOST_BUILD)/test_safetensors.o --file test_safetensors.aln
	$(HOST_CC) -O2 $(HOST_BUILD)/test_safetensors.o -lpthread -ldl -lm -o $(HOST_BUILD)/test_safetensors
	./$(HOST_BUILD)/test_safetensors
	$(compile-host-stub-core)
	$(link-host-stub)
	$(ALIEN) -O2 --lib-dir $(ALIEN_LIB_DIR) --out-obj $(HOST_BUILD)/test_stub_fs_edges.o --file tests/cuda_stubs/test_stub_fs_edges.aln
	$(HOST_CC) -O2 $(HOST_BUILD)/test_stub_fs_edges.o $(HOST_BUILD)/ae_cuda_host_stub_fs.o -L$(HOST_BUILD) -lalien_embed_cuda_stub -lpthread -ldl -lm -o $(HOST_BUILD)/test_stub_fs_edges
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_stub_fs_edges
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file test_embed_aln.aln --link-exe $(HOST_BUILD)/test_embed_aln --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_embed_aln
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file embed_serve.aln --link-exe $(HOST_BUILD)/alien-embed-serve-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file embed_vision.aln --link-exe $(HOST_BUILD)/alien-embed-vision-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --lib-dir $(ALIEN_LIB_DIR) --file bench_text_stock.aln --link-exe $(HOST_BUILD)/alien-embed-text-host --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB_DIR) --file test_host_e2e.aln --link-exe $(HOST_BUILD)/test_host_e2e --link-lib alien_embed_cuda_stub --link-dir $(HOST_BUILD)
	LD_LIBRARY_PATH="$(HOST_BUILD):$$LD_LIBRARY_PATH" ./$(HOST_BUILD)/test_host_e2e

clean:
	rm -rf $(HOST_BUILD)
	rm -f *.o *.so *.ptx *.cubin test_memcheck gate_a_parity test_embed_aln \
		alien-embed-serve alien-embed-vision alien-embed-text \
		alien-embed-serve-host alien-embed-vision-host alien-embed-text-host
