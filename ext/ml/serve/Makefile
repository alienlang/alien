SHELL      := /bin/bash
ALIEN      ?= ../../../build/alien
ALIEN_RUN  ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB  ?= ../../../lib
AS_LEAF_BUILDER := ../kernels/build_fs_leaf_obj.aln
AS_FSM_LEAF_SRC := as_fsm_leaves.aln
AS_PATH_FIND_SH = case "$$1" in */*) printf '%s' "$$1";; *) _o=$$IFS; IFS=:; for _d in $$PATH; do [ -z "$$_d" ] && _d=.; if [ -f "$$_d/$$1" ] && [ -x "$$_d/$$1" ]; then printf '%s' "$$_d/$$1"; break; fi; done; IFS=$$_o;; esac
ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell sh -c '$(AS_PATH_FIND_SH)' _ '$(ALIEN)'),$(ALIEN)))
ALIEN_RUN_DEP := $(if $(findstring /,$(ALIEN_RUN)),$(ALIEN_RUN),$(or $(shell sh -c '$(AS_PATH_FIND_SH)' _ '$(ALIEN_RUN)'),$(ALIEN_RUN)))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell sh -c '$(AS_PATH_FIND_SH)' _ '$(ALIEN_IR_VERIFY)'),$(ALIEN_IR_VERIFY)))
AS_LEAF_TOOL_KEY := $(ALIEN_DEP)|$(VERIFIER_DEP)
CUDA_HOME  ?= /usr/local/cuda
ifeq ($(origin BUILD_DIR),undefined)
HOST_BUILD_DIR := ../../../build/ml-serve-host
else
HOST_BUILD_DIR := $(BUILD_DIR)
endif
BUILD_DIR  ?= build

NVCC       := $(CUDA_HOME)/bin/nvcc
HOST_CXX_ORIGIN := $(origin HOST_CXX)
HOST_CXX   ?= clang++
HOST_CXXFLAGS ?= -std=c++17 -O2 -ftrivial-auto-var-init=pattern
HOST_SAN   ?= auto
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
    HOST_SAN_MODE := OFF (plain -O2; no sanitizer runtime found for $(HOST_CXX); set HOST_CXX=<clang++> HOST_SAN=1 to require sanitizers)
  endif
else ifeq ($(HOST_SAN),1)
  HOST_SAN_FLAGS := $(HOST_SAN_PROBE)
  HOST_SAN_MODE := ON (ASan+UBSan+float-cast-overflow+LSan)
else
  HOST_SAN_FLAGS :=
  HOST_SAN_MODE := OFF (HOST_SAN=$(HOST_SAN))
endif
MOCK_CUDA_HDRS := ../../../tests/ml/mock_cuda/cuda_runtime.h \
                  ../../../tests/ml/mock_cuda/cuda_fp16.h \
                  ../../../tests/ml/mock_cuda/cuda_bf16.h \
                  ../../../tests/ml/mock_cuda/cublasLt.h
NVCC_FLAGS := -O3 -std=c++17 -Xcompiler -fPIC \
              -I$(CUDA_HOME)/include -I. \
              -gencode arch=compute_80,code=sm_80 \
              -gencode arch=compute_80,code=compute_80 \
              -gencode arch=compute_90a,code=sm_90a \
              -Xptxas=-v

.PHONY: all lib pure-lib ptx-check test-pure clean test test-host test-e2e ptx-setup

AS_PTX_SRCS := as_ptx_common.aln as_ptx_setup.aln as_ptx_signals.aln as_ptx_norms.aln \
               as_ptx_gemv.aln as_ptx_awq.aln as_ptx_attn.aln as_ptx_sample_fsm.aln \
               as_ptx_tp.aln as_ptx_hopper.aln as_ptx_fq4.aln as_ptx_nvfp4.aln \
               as_ptx_hybrid_gqa.aln as_ptx_all.aln
AS_ENG_SRCS := as_cuda_ffi.aln as_quar.aln as_st.aln as_ckpt.aln as_fsm_json.aln as_fsm_nfa.aln as_fsm_dfa.aln as_fsm_host.aln \
               as_launch.aln as_launch_diag.aln as_engine_mem.aln as_engine_step.aln as_host_engine.aln
AS_LIB_DEPS := $(ALIEN_LIB)/sjson.aln $(ALIEN_LIB)/json_scan.aln \
               $(ALIEN_LIB)/ptx_emit_cabi.aln $(ALIEN_LIB)/ptx_emit_cabi_verify.aln \
               $(ALIEN_LIB)/ptx_emit_sm90a.aln $(ALIEN_LIB)/gpu_verify_sm90a.aln \
               $(ALIEN_LIB)/ml/gpu_ir.aln $(ALIEN_LIB)/ml/math_pure.aln \
               $(ALIEN_LIB)/ml/ptx_verify_o2.aln $(ALIEN_LIB)/ml/ptx_verify_isa.aln \
               $(ALIEN_LIB)/ml/ptx_parse.aln
PURE_OBJS   := $(BUILD_DIR)/as_host_engine.o $(BUILD_DIR)/as_plan_leaves.o \
               $(BUILD_DIR)/as_fsm_leaves.o $(BUILD_DIR)/as_cu_drv.o
CC          ?= cc
CUDA_LIBS   ?= -lcuda
CUDA_STUBS  ?= $(CUDA_HOME)/lib64/stubs

all: $(BUILD_DIR)/alien-serve-stripped

lib: $(BUILD_DIR)/libalien_serve_cuda.a $(BUILD_DIR)/libalien_serve_cuda.so

pure-lib: $(BUILD_DIR)/libalien_serve_pure.a $(BUILD_DIR)/libalien_serve_pure.so

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# Statically verifies all 92 Pure-Alien PTX kernels (sm_80 + sm_90a + Hopper WGMMA/TMA)
# and runs ptxas -O3 --verbose zero-spill/zero-warning gate when ptxas is present.
ptx-check: $(ALIEN_RUN_DEP) $(AS_PTX_SRCS) $(AS_LIB_DEPS) emit_serve_ptx.aln
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) emit_serve_ptx.aln --verify-all

# Statically checked setup and signaling PTX.
ptx-setup: $(ALIEN_RUN_DEP) $(AS_LIB_DEPS) | $(BUILD_DIR)
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) emit_serve_ptx.aln sm_80 $(BUILD_DIR)/serve_setup_sm_80.ptx
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) emit_serve_ptx.aln sm_90a $(BUILD_DIR)/serve_setup_sm_90a.ptx

$(BUILD_DIR)/as_plan_leaves.o: as_plan_leaves.aln $(AS_LEAF_BUILDER) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) | $(BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) $(AS_LEAF_BUILDER) \
	  --src as_plan_leaves.aln --quoted-def xa-as-plan-leaves-src \
	  --visibility hidden --out $@ --alien $(ALIEN_DEP) --verifier $(VERIFIER_DEP)

$(BUILD_DIR)/as_host_engine.o: $(AS_ENG_SRCS) $(AS_PTX_SRCS) $(AS_LIB_DEPS) $(ALIEN_DEP) | $(BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi; \
	tmp=$$(mktemp "$(BUILD_DIR)/.as_host_engine.o.XXXXXX"); \
	if $(ALIEN) --lib -O2 --strict-c-abi --lib-prefix as_pure_ --lib-dir . --lib-dir $(ALIEN_LIB) \
	  --out-obj "$$tmp" --file as_host_engine.aln; then mv -f "$$tmp" "$@"; else rm -f "$$tmp"; exit 1; fi

$(BUILD_DIR)/as_cu_drv.o: ../hopper/h100_cu_driver.c | $(BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi; \
	tmp=$$(mktemp "$(BUILD_DIR)/.as_cu_drv.o.XXXXXX"); \
	if $(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o "$$tmp"; then mv -f "$$tmp" "$@"; else rm -f "$$tmp"; exit 1; fi

$(BUILD_DIR)/libalien_serve_pure.a: $(PURE_OBJS)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi; \
	tmp=$$(mktemp "$(BUILD_DIR)/.libalien_serve_pure.a.XXXXXX"); rm -f "$$tmp"; \
	if ar rcs "$$tmp" $(PURE_OBJS); then mv -f "$$tmp" "$@"; else rm -f "$$tmp"; exit 1; fi

# The linker version script is generated by Pure-Alien from the export-c forms of as_host_engine.aln (no checked-in map).
$(BUILD_DIR)/as_exports.map: emit_serve_ptx.aln as_host_engine.aln $(ALIEN_RUN_DEP) | $(BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) emit_serve_ptx.aln --emit-exports-map $@ as_host_engine.aln

# The link inputs that are not files: a build with CUDA_LIBS= (host-only gate DSO, no libcuda) and the default -lcuda build
# write the SAME libalien_serve_pure.so, so the output also depends on this stamp, rewritten ONLY when the link key
# (compiler, driver search paths, CUDA_LIBS) changes: switching CUDA_LIBS always relinks, an unchanged key never does.
export AS_PURE_LINK_KEY := $(CC)|$(CUDA_HOME)|$(CUDA_STUBS)|$(CUDA_LIBS)

.PHONY: force-pure-link-stamp
force-pure-link-stamp:

$(BUILD_DIR)/.pure_cuda_libs.stamp: force-pure-link-stamp | $(BUILD_DIR)
	@set -eu; \
	if [ -L "$@" ]; then echo "ERROR: symlinked link stamp refused: $@" >&2; exit 1; fi; \
	cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$$AS_PURE_LINK_KEY" ]; then \
		tmp=$$(mktemp "$(BUILD_DIR)/.pure_cuda_libs.stamp.XXXXXX"); \
		printf '%s' "$$AS_PURE_LINK_KEY" > "$$tmp" && mv -f "$$tmp" "$@"; \
	fi

$(BUILD_DIR)/libalien_serve_pure.so: $(PURE_OBJS) $(BUILD_DIR)/as_exports.map $(BUILD_DIR)/.pure_cuda_libs.stamp
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi; \
	tmp=$$(mktemp "$(BUILD_DIR)/.libalien_serve_pure.so.XXXXXX"); \
	if $(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_serve_cuda.so \
	  -Wl,--version-script=$(BUILD_DIR)/as_exports.map $(PURE_OBJS) \
	  -L$(CUDA_HOME)/lib64 -L$(CUDA_STUBS) $(CUDA_LIBS) -lpthread -ldl -lm -o "$$tmp"; then mv -f "$$tmp" "$@"; else rm -f "$$tmp"; exit 1; fi

test-pure: ptx-check
	cd ../../.. && $(CURDIR)/$(ALIEN_RUN) --lib-dir lib tests/ml/llm/m40_serve_cuda_pure_aln_test.aln

define ZERO_SPILL_CHECK_PY
import re, sys

log = open(sys.argv[1]).read()
archs = {"sm_80": {}, "sm_90a": {}}
cur_arch = None
cur_entry = None
in_entry_section = False

for line in log.splitlines():
    m = re.search(r"Compiling entry function '([^']+)' for '(sm_\w+)'", line)
    if m:
        cur_entry, cur_arch = m.group(1), m.group(2)
        in_entry_section = True
        if cur_arch in archs:
            archs[cur_arch][cur_entry] = {
                "stack": None,
                "spill_st": None,
                "spill_ld": None,
                "regs": None,
            }
        continue
    mp = re.search(r"Function properties for\s+'?([^'\s:]+)'?", line)
    if mp:
        prop_fn = mp.group(1)
        if cur_entry is not None and prop_fn == cur_entry:
            in_entry_section = True
        else:
            in_entry_section = False
        continue
    if cur_arch in archs and cur_entry in archs[cur_arch] and in_entry_section:
        ms = re.search(r"(\d+) bytes stack frame, (\d+) bytes spill stores, (\d+) bytes spill loads", line)
        if ms:
            st = archs[cur_arch][cur_entry]
            s_val, st_val, ld_val = int(ms.group(1)), int(ms.group(2)), int(ms.group(3))
            st["stack"] = s_val if st["stack"] is None else max(st["stack"], s_val)
            st["spill_st"] = st_val if st["spill_st"] is None else max(st["spill_st"], st_val)
            st["spill_ld"] = ld_val if st["spill_ld"] is None else max(st["spill_ld"], ld_val)
        mr = re.search(r"Used (\d+) registers", line)
        if mr:
            archs[cur_arch][cur_entry]["regs"] = int(mr.group(1))

def matches_exact_kernel(fn, exp):
    if fn == exp:
        return True
    # Exact Itanium C++ ABI top-level symbol match: _Z<len><name>...
    m = re.match(r"^_Z(\d+)([A-Za-z_][A-Za-z0-9_]*)", fn)
    if m:
        n = int(m.group(1))
        rest = fn[m.start(2):]
        return len(rest) >= n and rest[:n] == exp
    return bool(re.search(rf"(?<![A-Za-z0-9_]){re.escape(exp)}(?![A-Za-z0-9_])", fn))

expected = [
    "k_apply_block_deltas", "k_embed_tokens", "k_rmsnorm", "k_add_rmsnorm",
    "k_qknorm_rope_kv_scatter", "k_gqa_flash_decode_cascade",
    "k_gqa_flash_decode_splitk", "k_gqa_flash_decode_reduce",
    "k_gqa_flash_decode_fused4w",
    "k_paged_flash_prefill_gqa4", "k_paged_flash_prefill_mma",
    "k_paged_flash_prefill_gqa8", "k_silu_mul", "k_gather_final_rmsnorm",
    "k_sample_rows", "k_sample_rows_tp_finite",
    "k_apply_fsm_binds", "k_fsm_apply_mask_bf16", "k_fsm_advance_state",
    "k_spec_verify_accept",
    "k_awq_repack", "k_awq_build_marlin", "k_awq_marlin_v4",
    "k_awq_marlin_v7_bn64", "k_awq_gemv_m1_hfma2",
    "k_marlin_splitk_reduce", "k_awq_gemv_m1_lop3", "k_awq_dequant_to_bf16",
    "k_awq_dequant_to_fp32", "k_bf16_gemv_m1_2row", "k_bf16_gemv_direct",
    "k_bf16_gemv_m1_splitk", "k_splitk_reduce_m1", "k_bf16_gemv_tc", "k_bf16_gemv_m1_fp32",
    "k_splitk_reduce_add_rmsnorm", "k_splitk_reduce_silu_f16", "k_splitk_reduce_rope_kv_scatter",
    "k_tp_ar_add_rmsnorm", "k_inc_u32", "k_wait_dma_flag",
    "k_add_multi_rmsnorm", "k_add_multi_only", "k_gather_final_rmsnorm_ro",
    "k_zero_bf16_rows", "k_local_argmax_row", "k_reduce_global_argmax",
    "k_publish_u64_flag", "k_tp_embed_tokens", "k_selftest_u64_writer",
    "k_selftest_u64_reader", "k_selftest_dma_gen", "k_spin_delay_ns",
]

errors = []
for a in ("sm_80", "sm_90a"):
    entries = archs[a]
    if not entries:
        errors.append(f"{a}: no compiled kernel entries found in ptxas output")
        continue
    for exp in expected:
        if not any(matches_exact_kernel(fn, exp) for fn in entries):
            errors.append(f"{a}: missing expected kernel entry matching exact symbol {exp}")
    for fn, st in entries.items():
        if st["stack"] is None or st["spill_st"] is None or st["spill_ld"] is None:
            errors.append(f"{a}: {fn} missing ptxas stack/spill metrics line")
        elif st["stack"] != 0 or st["spill_st"] != 0 or st["spill_ld"] != 0:
            errors.append(
                f"{a}: {fn} has non-zero spills "
                f"(stack={st['stack']}, spill_st={st['spill_st']}, spill_ld={st['spill_ld']})"
            )

if errors:
    sys.stderr.write("[ZERO-SPILL GATE FAILED]\n" + "\n".join(errors) + "\n")
    sys.exit(1)

print(
    f"[ZERO-SPILL GATE PASS] sm_80={len(archs['sm_80'])} entries, "
    f"sm_90a={len(archs['sm_90a'])} entries, exact symbol + mandatory metrics, 0 bytes stack/spill across all kernels"
)
endef
export ZERO_SPILL_CHECK_PY

$(BUILD_DIR)/alien_serve_cuda.o: alien_serve_cuda.cu alien_serve_cuda.h as_kernels.cuh as_awq_decode.cuh \
                                 as_awq_prefill.cuh as_awq_hopper.cuh as_decode_attn.cuh as_fused_epilogue.cuh \
                                 as_fsm.h as_tp_kernels.cuh as_tp_helpers.cuh as_tp_engine.cuh | $(BUILD_DIR)
	@set -o pipefail; \
	$(NVCC) $(NVCC_FLAGS) -c alien_serve_cuda.cu -o $@ 2>&1 | tee $(BUILD_DIR)/alien_serve_cuda.ptxas.log; \
	rc=$$?; \
	if [ $$rc -ne 0 ]; then rm -f $@; exit $$rc; fi; \
	python3 -c "$$ZERO_SPILL_CHECK_PY" $(BUILD_DIR)/alien_serve_cuda.ptxas.log || { rm -f $@; exit 1; }

.PHONY: force-as-leaf-tools
force-as-leaf-tools:

$(BUILD_DIR)/.as_fsm_leaves.tools: force-as-leaf-tools | $(BUILD_DIR)
	@set -eu; \
	if [ -L "$@" ]; then echo "ERROR: symlinked tool stamp refused: $@" >&2; exit 1; fi; \
	cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(AS_LEAF_TOOL_KEY)" ]; then \
		tmp=$$(mktemp "$(BUILD_DIR)/.as_fsm_leaves.tools.XXXXXX"); \
		printf '%s' "$(AS_LEAF_TOOL_KEY)" > "$$tmp" && mv -f "$$tmp" "$@"; \
	fi

$(BUILD_DIR)/as_fsm_leaves.o: $(AS_FSM_LEAF_SRC) $(AS_LEAF_BUILDER) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(BUILD_DIR)/.as_fsm_leaves.tools | $(BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) $(AS_LEAF_BUILDER) \
	  --src $(AS_FSM_LEAF_SRC) --quoted-def xa-as-fsm-leaves-src \
	  --visibility hidden --out $@ --alien $(ALIEN_DEP) --verifier $(VERIFIER_DEP)

$(BUILD_DIR)/libalien_serve_cuda.a: $(BUILD_DIR)/alien_serve_cuda.o $(BUILD_DIR)/as_fsm_leaves.o
	@set -eu; if [ -L "$(BUILD_DIR)/as_fsm_leaves.o" ] || [ ! -f "$(BUILD_DIR)/as_fsm_leaves.o" ]; then echo "ERROR: symlinked or missing leaf object refused: $(BUILD_DIR)/as_fsm_leaves.o" >&2; exit 1; fi
	ar rcs $@ $(BUILD_DIR)/alien_serve_cuda.o $(BUILD_DIR)/as_fsm_leaves.o

$(BUILD_DIR)/libalien_serve_cuda.so: $(BUILD_DIR)/alien_serve_cuda.o $(BUILD_DIR)/as_fsm_leaves.o
	@set -eu; if [ -L "$(BUILD_DIR)/as_fsm_leaves.o" ] || [ ! -f "$(BUILD_DIR)/as_fsm_leaves.o" ]; then echo "ERROR: symlinked or missing leaf object refused: $(BUILD_DIR)/as_fsm_leaves.o" >&2; exit 1; fi; \
	if [ -L "$(BUILD_DIR)/libas_fsm_leaves.a" ]; then echo "ERROR: symlinked leaf archive refused: $(BUILD_DIR)/libas_fsm_leaves.a" >&2; exit 1; fi; \
	rm -f "$(BUILD_DIR)/libas_fsm_leaves.a"; ar rcs "$(BUILD_DIR)/libas_fsm_leaves.a" $(BUILD_DIR)/as_fsm_leaves.o
	g++ -shared -O3 $(BUILD_DIR)/alien_serve_cuda.o $(BUILD_DIR)/libas_fsm_leaves.a -Wl,--exclude-libs,libas_fsm_leaves.a -L$(CUDA_HOME)/lib64 -L$(CUDA_HOME)/lib -Wl,-rpath,$(CUDA_HOME)/lib64 -Wl,-rpath,$(CUDA_HOME)/lib -lcudart -lcublasLt -lm -o $@

$(BUILD_DIR)/alien_serve.o: alien_serve.aln | $(BUILD_DIR)
	$(ALIEN) --acr --lib-dir $(ALIEN_LIB) --file alien_serve.aln -O2 --out-obj $@

$(BUILD_DIR)/alien-serve: $(BUILD_DIR)/alien_serve.o $(BUILD_DIR)/libalien_serve_cuda.a
	cc -O2 $< $(BUILD_DIR)/libalien_serve_cuda.a \
	  -L$(CUDA_HOME)/lib64 -L$(CUDA_HOME)/lib -Wl,-rpath,$(CUDA_HOME)/lib64 -Wl,-rpath,$(CUDA_HOME)/lib \
	  -lcudart -lcublasLt -lstdc++ -lm -lpthread -o $@

$(BUILD_DIR)/alien-serve-stripped: $(BUILD_DIR)/alien-serve
	strip -o $@ $<

ifneq ($(HOST_BUILD_DIR),$(BUILD_DIR))
$(HOST_BUILD_DIR):
	mkdir -p $(HOST_BUILD_DIR)

$(HOST_BUILD_DIR)/.as_fsm_leaves.tools: force-as-leaf-tools | $(HOST_BUILD_DIR)
	@set -eu; \
	if [ -L "$@" ]; then echo "ERROR: symlinked tool stamp refused: $@" >&2; exit 1; fi; \
	cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(AS_LEAF_TOOL_KEY)" ]; then \
		tmp=$$(mktemp "$(HOST_BUILD_DIR)/.as_fsm_leaves.tools.XXXXXX"); \
		printf '%s' "$(AS_LEAF_TOOL_KEY)" > "$$tmp" && mv -f "$$tmp" "$@"; \
	fi

$(HOST_BUILD_DIR)/as_fsm_leaves.o: $(AS_FSM_LEAF_SRC) $(AS_LEAF_BUILDER) $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(HOST_BUILD_DIR)/.as_fsm_leaves.tools | $(HOST_BUILD_DIR)
	@set -eu; if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB) $(AS_LEAF_BUILDER) \
	  --src $(AS_FSM_LEAF_SRC) --quoted-def xa-as-fsm-leaves-src \
	  --visibility hidden --out $@ --alien $(ALIEN_DEP) --verifier $(VERIFIER_DEP)
endif

$(HOST_BUILD_DIR)/alien_serve_host_test: alien_serve_cuda.cu alien_serve_cuda.h as_kernels.cuh as_awq_decode.cuh as_awq_prefill.cuh as_awq_hopper.cuh as_decode_attn.cuh as_fused_epilogue.cuh as_fsm.h as_tp_kernels.cuh as_tp_helpers.cuh as_tp_engine.cuh \
    $(HOST_BUILD_DIR)/as_fsm_leaves.o $(MOCK_CUDA_HDRS) \
    ../../../tests/ml/alien_serve_host_test.cpp ../../../tests/ml/alien_serve_cudart_mock.cpp \
    ../../../tests/ml/alien_serve_sample_emul.cpp ../../../tests/ml/alien_serve_awq_emul.cpp | $(HOST_BUILD_DIR)
	@set -eu; if [ -L "$(HOST_BUILD_DIR)/as_fsm_leaves.o" ] || [ ! -f "$(HOST_BUILD_DIR)/as_fsm_leaves.o" ]; then echo "ERROR: symlinked or missing leaf object refused: $(HOST_BUILD_DIR)/as_fsm_leaves.o" >&2; exit 1; fi
	$(HOST_CXX) -x cuda --cuda-host-only -nocudainc -nocudalib $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) \
	  -I../../../tests/ml/mock_cuda -I. -c ../../../tests/ml/alien_serve_host_test.cpp -o $(HOST_BUILD_DIR)/host_test.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I../../../tests/ml/mock_cuda -I. \
	  -c ../../../tests/ml/alien_serve_cudart_mock.cpp -o $(HOST_BUILD_DIR)/cudart_mock.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I. \
	  -c ../../../tests/ml/alien_serve_sample_emul.cpp -o $(HOST_BUILD_DIR)/sample_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) -I../../../tests/ml/mock_cuda -I. \
	  -c ../../../tests/ml/alien_serve_awq_emul.cpp -o $(HOST_BUILD_DIR)/awq_emul.o
	$(HOST_CXX) $(HOST_CXXFLAGS) $(HOST_SAN_FLAGS) $(HOST_BUILD_DIR)/host_test.o $(HOST_BUILD_DIR)/cudart_mock.o \
	  $(HOST_BUILD_DIR)/sample_emul.o $(HOST_BUILD_DIR)/awq_emul.o $(HOST_BUILD_DIR)/as_fsm_leaves.o -lstdc++ -lm -lpthread -o $@

test-host: $(HOST_BUILD_DIR)/alien_serve_host_test
	@echo "[test-host] cxx=$(HOST_CXX) san=$(HOST_SAN_MODE) build_dir=$(HOST_BUILD_DIR)"
	ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 $(HOST_BUILD_DIR)/alien_serve_host_test

test-e2e:
	cd ../../.. && $(CURDIR)/$(ALIEN) --acr -O2 --lib-dir lib --file tests/ml/alien_serve_e2e_test.aln --run main

test: test-host test-e2e

clean:
	rm -rf $(BUILD_DIR)
