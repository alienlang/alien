# Pure-Alien AMD ROCm 7.0 / HIP Backend Build Makefile (zero .c/.h/.cu/.cuh)
REPO ?= ../../..
CC ?= cc
ALIEN ?= $(REPO)/build/alien
ALIEN_FMT ?= $(REPO)/build/alien-fmt
ALIEN_RUN ?= $(REPO)/build/alien-run
ALIEN_VERIFIER ?= $(REPO)/build/alien-ir-verify
BUILD_DIR ?= $(REPO)/build/rocm
ROCM_ROOT ?= /opt/rocm

# Exact needed libraries only (verified via nm -u; --as-needed prevents unused DT_NEEDED)
ROCM_SO_LIBS = -L$(ROCM_ROOT)/lib -Wl,-rpath,$(ROCM_ROOT)/lib -Wl,--as-needed \
  -lamdhip64 -lhiprtc -lpthread
ROCM_CLI_LIBS = -L$(ROCM_ROOT)/lib -Wl,-rpath,$(ROCM_ROOT)/lib -Wl,--as-needed \
  -lamdhip64 -lhiprtc -lhipblaslt -lpthread -lm

PURE_ALN_SRCS := rocm_abi.aln rocm_fp8.aln rocm_loans.aln rocm_lt_cache.aln rocm_kernels.aln
FFI_ALN_SRCS := rocm_drv.aln rocm_c_abi.aln rocm_bench_cli.aln
ALL_ALN_SRCS := $(PURE_ALN_SRCS) rocm_leaves.aln $(FFI_ALN_SRCS)
BUILD_DEPS := $(ALIEN) $(ALL_ALN_SRCS) $(shell find $(REPO)/lib -name '*.aln')

.PHONY: all lib cli leaves check clean

all: lib cli

lib: $(BUILD_DIR)/libalien_rocm_rt.so

cli: $(BUILD_DIR)/alien_rocm_bench

leaves: $(BUILD_DIR)/rocm_leaves.o

EXPORTED_C_SYMS := \
  alien_rocm_backend_id alien_rocm_device_type alien_rocm_init_device alien_rocm_thread_is_capturing \
  alien_fsm_gpu_backend_id alien_fsm_gpu_apply_mask_fp32 alien_fsm_gpu_apply_mask_fp16 \
  alien_fsm_gpu_apply_mask_bf16 alien_fsm_gpu_argmax_fp16 \
  alien_embed_hip_rmsnorm_bf16 alien_embed_hip_flash_varlen_bf16 alien_embed_hip_pool_bf16 \
  alien_serve_hip_embed_lookup alien_serve_hip_rmsnorm alien_serve_hip_gemv_bf16 \
  alien_serve_hip_decode_attn_bf16

$(BUILD_DIR)/rocm_leaves.o: $(ALIEN) $(ALIEN_RUN) $(ALIEN_VERIFIER) $(REPO)/ext/ml/kernels/build_fs_leaf_obj.aln rocm_leaves.aln
	@mkdir -p $(BUILD_DIR)
	$(ALIEN_RUN) --lib-dir $(REPO)/lib $(REPO)/ext/ml/kernels/build_fs_leaf_obj.aln \
	  --src $(REPO)/ext/ml/rocm/rocm_leaves.aln --quoted-def xa-rocm-leaves-src --out $@ \
	  --alien $(ALIEN) --verifier $(ALIEN_VERIFIER)

$(BUILD_DIR)/librocm_leaves.a: $(BUILD_DIR)/rocm_leaves.o
	@mkdir -p $(BUILD_DIR)
	rm -f $@
	ar rcs $@ $<

$(BUILD_DIR)/rocm_c_abi.o: $(BUILD_DEPS)
	@mkdir -p $(BUILD_DIR)
	$(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --lib --out-obj $@ --file rocm_c_abi.aln

$(BUILD_DIR)/rocm_bench_cli.o: $(BUILD_DEPS)
	@mkdir -p $(BUILD_DIR)
	$(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --out-obj $@ --file rocm_bench_cli.aln

$(BUILD_DIR)/rocm_rt.ver: Makefile
	@mkdir -p $(BUILD_DIR)
	@printf '{\n  global:\n' > $@
	@for s in $(EXPORTED_C_SYMS); do printf '    %s;\n' "$$s" >> $@; done
	@printf '  local: *;\n};\n' >> $@

$(BUILD_DIR)/libalien_rocm_rt.so: $(BUILD_DIR)/rocm_c_abi.o $(BUILD_DIR)/librocm_leaves.a $(BUILD_DIR)/rocm_rt.ver
	@mkdir -p $(BUILD_DIR)
	rm -f $@.tmp
	$(CC) -shared -Wl,-soname,libalien_rocm_rt.so -Wl,-z,noexecstack -Wl,-z,defs \
	  -Wl,--version-script,$(BUILD_DIR)/rocm_rt.ver \
	  -Wl,--exclude-libs,librocm_leaves.a \
	  -o $@.tmp $(BUILD_DIR)/rocm_c_abi.o $(BUILD_DIR)/librocm_leaves.a $(ROCM_SO_LIBS)
	@exp=$$(mktemp); got=$$(mktemp); \
	  trap 'rm -f "$$exp" "$$got"' EXIT; \
	  printf '%s\n' $(EXPORTED_C_SYMS) | LC_ALL=C sort > "$$exp"; \
	  nm -D --defined-only $@.tmp | awk '{print $$3}' | LC_ALL=C sort > "$$got"; \
	  if ! diff -u "$$exp" "$$got"; then \
	    echo "ERROR: $@ dynamic symbol table does not match exact 16-symbol C-ABI allowlist"; \
	    rm -f $@.tmp; \
	    exit 1; \
	  fi; \
	  mv -f $@.tmp $@

$(BUILD_DIR)/alien_rocm_bench: $(BUILD_DIR)/rocm_bench_cli.o $(BUILD_DIR)/librocm_leaves.a
	@mkdir -p $(BUILD_DIR)
	$(CC) -Wl,-z,noexecstack \
	  -o $@ $(BUILD_DIR)/rocm_bench_cli.o $(BUILD_DIR)/librocm_leaves.a $(ROCM_CLI_LIBS)

check:
	$(ALIEN_FMT) --check $(ALL_ALN_SRCS)
	@for f in $(PURE_ALN_SRCS); do \
	  $(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --caps none --check-only --file "$$f" || exit 1; \
	done
	@mkdir -p $(BUILD_DIR)
	$(ALIEN_RUN) --lib-dir $(REPO)/lib $(REPO)/ext/ml/kernels/build_fs_leaf_obj.aln \
	  --src $(REPO)/ext/ml/rocm/rocm_leaves.aln --quoted-def xa-rocm-leaves-src \
	  --out $(BUILD_DIR)/.check_leaves.o --alien $(ALIEN) --verifier $(ALIEN_VERIFIER)
	$(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --out-obj $(BUILD_DIR)/.check_drv.o --file rocm_drv.aln
	$(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --lib --out-obj $(BUILD_DIR)/.check_c_abi.o --file rocm_c_abi.aln
	$(ALIEN) --lib-dir $(REPO)/lib --lib-dir . --out-obj $(BUILD_DIR)/.check_cli.o --file rocm_bench_cli.aln
	@rm -f $(BUILD_DIR)/.check_leaves.o $(BUILD_DIR)/.check_drv.o $(BUILD_DIR)/.check_c_abi.o $(BUILD_DIR)/.check_cli.o

clean:
	rm -f $(BUILD_DIR)/libalien_rocm_rt.so $(BUILD_DIR)/libalien_rocm_rt.so.tmp \
	      $(BUILD_DIR)/rocm_rt.ver $(BUILD_DIR)/alien_rocm_bench \
	      $(BUILD_DIR)/rocm_leaves.o $(BUILD_DIR)/librocm_leaves.a \
	      $(BUILD_DIR)/rocm_c_abi.o $(BUILD_DIR)/rocm_bench_cli.o \
	      $(BUILD_DIR)/.check_leaves.o $(BUILD_DIR)/.check_drv.o $(BUILD_DIR)/.check_c_abi.o $(BUILD_DIR)/.check_cli.o
