# AlienDW-GPU: 100% Pure-Alien structured-GIR PTX + Pure-Alien host engine (CUDA Driver API via dlopen only).
# No CUDA compiler, no CUDA runtime library, no CUDA SDK headers, no CUDA source files.
CC := clang
ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR ?= ../../../lib
CUDA_ROOT ?= /usr/local/cuda
PTXAS ?= $(or $(wildcard $(CUDA_ROOT)/bin/ptxas),$(shell command -v ptxas 2>/dev/null))
CFLAGS_C11 := -std=c11 -O2 -Wall -Wextra -Werror -pedantic -ffp-contract=off
CFLAGS_SO := -std=c11 -O2 -pthread -fPIC -Wall -Wextra -Werror

DW_PTX_SRCS := dw_ptx_common.aln dw_ptx_scan_sort.aln dw_ptx_join_agg.aln dw_ptx_vec_exact.aln \
  dw_ptx_vec_ivf_graph.aln dw_ptx_vec_fast.aln dw_ptx_all.aln
DW_ENG_SRCS := dw_cuda_ffi.aln dw_state.aln dw_gpu_planner.aln dw_engine_leaves.aln dw_ops_core.aln \
  dw_ops_rel.aln dw_ops_vec.aln dw_ops_ffi.aln dw_engine.aln
DRV_C := ../hopper/h100_cu_driver.c
# gate-z host allocation metering reuses the landed LD_PRELOAD interposer (zero new C): its Typed Alien-S policy leaves + glue.
INTERPOSE_DIR := ../diffusion
LEAF_BUILDER := ../kernels/build_fs_leaf_obj.aln
BUILD ?= build

.PHONY: all line-gate c11-check check-headers host-test aln-test aln-ffi-check lean-gate ptx-check topk-test spill-gate lib aln-ffi-build test-gpu-live gate-z fault-test bind-now-test clean

PTX_LIBS := $(wildcard $(ALIEN_LIB_DIR)/ptx_*.aln)

all: line-gate c11-check check-headers host-test aln-test aln-ffi-check lean-gate ptx-check topk-test spill-gate lib test-gpu-live gate-z fault-test bind-now-test

# 350-line modularity gate over every C / CUDA file here (awk only, no scripting runtime).
line-gate:
	@bad=$$(for f in *.h *.c *.cuh *.cu; do [ -f "$$f" ] || continue; awk -v f="$$f" 'END { if (NR > 350) printf "%s:%d ", f, NR }' "$$f"; done); \
	if [ -n "$$bad" ]; then echo "[FAIL] line-gate: files over 350 lines: $$bad"; exit 1; fi; \
	echo "[PASS] line-gate: all C/CUDA files in this directory <= 350 lines"

c11-check:
	@printf '#include "dw_arena_manifest.h"\nint dw_c11_abi_ok(const DwConfig *c, DwArenaPlan *p){return dw_compute_plan_inline(c,p);}\n' | $(CC) $(CFLAGS_C11) -I. -fsyntax-only -x c -
	@echo "[PASS] c11-check: headers clean under -std=c11 -Wall -Wextra -Werror -pedantic"

check-headers:
	@printf '#include "alien_dw_gpu_cuda.h"\nint main(void){return 0;}\n' | $(CC) $(CFLAGS_C11) -I. -fsyntax-only -x c -
	@printf '#include "alien_dw_gpu_cuda.h"\nint main(){return 0;}\n' | $(CC) -std=c++17 -Wall -Wextra -Werror -I. -fsyntax-only -x c++ -
	@echo "[PASS] check-headers: alien_dw_gpu_cuda.h compiles standalone as C11 -pedantic and C++17 (-Wall -Wextra -Werror)"

host-test:
	@set -e; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	$(CC) $(CFLAGS_C11) -I. test_dw_host_whitebox.c -lm -lpthread -o "$$TD/test_dw_host_c11"; \
	"$$TD/test_dw_host_c11"; \
	if printf 'int main(void){return 0;}\n' | $(CC) -fsanitize=address,undefined -x c - -o "$$TD/probe_asan" 2>/dev/null; then \
	  $(CC) $(CFLAGS_C11) -fsanitize=address,undefined -fno-omit-frame-pointer -I. test_dw_host_whitebox.c -lm -lpthread -o "$$TD/test_dw_host_asan"; \
	  "$$TD/test_dw_host_asan"; \
	  echo "[PASS] host-test ASan+UBSan clean"; \
	else \
	  echo "[INFO] local libasan not installed; run on a host with libasan for ASan+UBSan+LSan"; \
	fi; \
	if printf 'int main(void){return 0;}\n' | $(CC) -fsanitize=thread -x c - -o "$$TD/probe_tsan" 2>/dev/null; then \
	  $(CC) $(CFLAGS_C11) -fsanitize=thread -I. test_dw_host_whitebox.c -lm -lpthread -o "$$TD/test_dw_host_tsan"; \
	  "$$TD/test_dw_host_tsan"; \
	  echo "[PASS] host-test TSan clean"; \
	else \
	  echo "[INFO] local libtsan not installed; run on a host with libtsan for TSan"; \
	fi

aln-test:
	$(ALIEN_RUN) --lib-dir ../../../lib --lib-dir . test_dw_gpu_aln.aln

aln-ffi-check:
	@set -e; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	$(ALIEN) --lib-dir ../../../lib --lib-dir . --file alien_dw_gpu.aln --out-obj "$$TD/alien_dw_gpu.o"; \
	printf '#include <stdint.h>\nstatic int32_t g_v=0;\nint64_t dw_ffi_engine_create_rel_aln(int64_t d,int64_t c,int64_t r,int64_t e){return (d==0&&c==8&&r==256&&e==8)?1:-1;}\nint64_t dw_ffi_engine_destroy_aln(int64_t h){return h==1?0:-1;}\nint64_t dw_ffi_stage_acquire_lease_aln(int64_t h){return h==1?7:-1;}\nint64_t dw_ffi_stage_abort_lease_aln(int64_t h,int64_t t){return (h==1&&t==7)?0:-1;}\nint64_t dw_ffi_stage_write_i32_aln(int64_t h,int64_t t,int64_t o,int64_t v){if(h!=1||t!=7||o!=0)return -1;g_v=(int32_t)v;return 0;}\nint64_t dw_ffi_stage_read_i32_aln(int64_t h,int64_t t,int64_t o){return (h==1&&t==7&&o==0)?(int64_t)g_v:((int64_t)INT32_MIN-1);}\nint64_t dw_ffi_stage_begin_col_aln(int64_t h,int64_t t,int64_t c,int64_t r,int64_t d,int64_t v){return (h==1&&t==7&&c==0&&r==1&&d==1&&v==0)?0:-1;}\nint64_t dw_ffi_stage_commit_chunk_aln(int64_t h,int64_t t,int64_t c,int64_t o,int64_t r,int64_t v){return (h==1&&t==7&&c==0&&o==0&&r==1&&v==0)?0:-1;}\nint64_t dw_ffi_stage_finalize_col_aln(int64_t h,int64_t t,int64_t c){return (h==1&&t==7&&c==0)?0:-1;}\n' > "$$TD/stub.c"; \
	$(CC) -O2 "$$TD/alien_dw_gpu.o" "$$TD/stub.c" -lm -lpthread -o "$$TD/alien_dw_gpu_ffi_test"; \
	"$$TD/alien_dw_gpu_ffi_test"; \
	echo "[PASS] aln-ffi-check: alien_dw_gpu.aln + dw_gpu_ffi.aln compiled to native ELF, linked & executed all 9 _aln FFI symbols"

lean-gate:
	../../../bench/verify/dw_gpu/verify_lean.sh

ptx-check: emit_dw_gpu_ptx.aln $(DW_PTX_SRCS) $(PTX_LIBS)
	@$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) emit_dw_gpu_ptx.aln all
	@$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) emit_dw_gpu_ptx.aln --verify-all
	@echo "[PASS] ptx-check: all 47 structured-GIR kernels emitted and verified (C-ABI structure, ISA, O2, 0 .local)"

# Functional PTX gate (ml.ptx_interp): the O(log K) worst-first top-K heap shared by the exact / rerank / IVF-PQ kernels against the CPU
# dw_cand_better model (ties on row id, NaN / Inf / signed zero, both metrics), and the CPU 64-bit mixer model against the emitted PTX.
topk-test: test_dw_ptx_oracles.aln dw_cpu_model.aln $(DW_PTX_SRCS) $(PTX_LIBS)
	@$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) test_dw_ptx_oracles.aln | grep -q DW_PTX_ORACLES_OK
	@echo "[PASS] topk-test: heap top-K == CPU sorted reference (K 1..64, ties, NaN/Inf, both metrics); CPU mixer model == emitted PTX; work-efficient block scan == CPU prefix sums"

# ptxas -O3 gate over ALL 5 modules (mod1-4 on sm_80 + sm_90a, mod5 Hopper on sm_90a, plus sm_103 when ptxas knows it): any warning or
# error, any non-zero stack frame / spill store / spill load, or a missing "Compiling entry function" / zero-spill row fails.
spill-gate: emit_dw_gpu_ptx.aln $(DW_PTX_SRCS) $(PTX_LIBS)
	@set -e; if [ -z "$(PTXAS)" ] || [ ! -x "$(PTXAS)" ]; then echo "[SKIP] spill-gate: ptxas not found (set PTXAS=/path/to/ptxas)"; exit 0; fi; \
	TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	$(ALIEN_RUN) --lib-dir $(ALIEN_LIB_DIR) emit_dw_gpu_ptx.aln all "$$TD" >/dev/null; \
	gate() { \
	  "$(PTXAS)" -O3 -arch=$$2 -v "$$TD/$$1.ptx" -o "$$TD/x.cubin" > "$$TD/x.log" 2>&1 || { cat "$$TD/x.log"; echo "FAIL: ptxas $$2 $$1"; exit 1; }; \
	  if grep -Eiq 'warning|error' "$$TD/x.log"; then cat "$$TD/x.log"; echo "FAIL: ptxas warning/error $$2 $$1"; exit 1; fi; \
	  n=$$(grep -c 'Compiling entry function' "$$TD/x.log" || true); \
	  z=$$(grep -cE '(^|[^0-9])0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads' "$$TD/x.log" || true); \
	  if [ "$$n" != "$$3" ] || [ "$$z" != "$$3" ]; then cat "$$TD/x.log"; echo "FAIL: $$1 $$2 entries=$$n zero-spill=$$z want $$3"; exit 1; fi; \
	}; \
	archs="sm_80 sm_90a"; if "$(PTXAS)" --help 2>/dev/null | grep -q sm_103; then archs="$$archs sm_103"; fi; \
	for a in $$archs; do gate mod1_scan_sort $$a 18; gate mod2_join_agg $$a 16; gate mod3_vec $$a 9; gate mod4_vec_fast $$a 3; done; \
	gate mod5_hopper sm_90a 1; \
	echo "[PASS] spill-gate: all 5 modules ptxas -O3 clean on $$archs (0 stack, 0 spills, 0 warnings, all 47 entries seen)"

$(BUILD)/drv.o: $(DRV_C)
	@mkdir -p $(BUILD)
	$(CC) $(CFLAGS_SO) -fvisibility=hidden -DALIEN_H100_DRV_ONLY -DALIEN_DW_GPU_SHIM -c $(DRV_C) -o "$@"

$(BUILD)/dw_engine.o: $(DW_ENG_SRCS) $(DW_PTX_SRCS) $(PTX_LIBS) $(ALIEN)
	@mkdir -p $(BUILD)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix dwa_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" --out-obj "$@" --file dw_engine.aln

$(BUILD)/libalien_dw_gpu.so: $(BUILD)/dw_engine.o $(BUILD)/drv.o dw_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_dw_gpu.so -Wl,--version-script=dw_exports.map \
	  $(BUILD)/dw_engine.o $(BUILD)/drv.o -ldl -lpthread -lm -o "$@.tmp"
	mv -f "$@.tmp" "$@"

lib: $(BUILD)/libalien_dw_gpu.so
	@echo "[PASS] built $(BUILD)/libalien_dw_gpu.so (Pure-Alien engine; libcuda.so.1 via dlopen only)"

aln-ffi-build: $(BUILD)/libalien_dw_gpu.so
	$(ALIEN) --lib-dir ../../../lib --lib-dir . --file alien_dw_gpu.aln --out-obj $(BUILD)/alien_dw_gpu.o
	$(CC) -O2 $(BUILD)/alien_dw_gpu.o -L$(BUILD) -lalien_dw_gpu -Wl,-rpath,'$$ORIGIN' -lm -lpthread -ldl -o $(BUILD)/alien-dw-gpu
	@echo "[PASS] linked Pure-Alien binary $(BUILD)/alien-dw-gpu against libalien_dw_gpu.so"

# ----- Pure-Alien live-GPU certification (test_dw_gpu_live.aln) -----
# The live binary links the same dw_engine.o + drv.o objects as libalien_dw_gpu.so, through a wider export map that adds the two
# packed 18-argument trampolines ((extern-c ...) is capped at 16 parameters). libcuda.so.1 is only dlopen'ed, so on a CPU-only
# host the suite builds, probes dw_engine_create, prints "[SKIP] no live CUDA GPU available" and exits 0.
$(BUILD)/dw_exports_live.map: dw_exports.map
	@mkdir -p $(BUILD)
	sed 's/^  local:/    dwa_ivf_load_packed; dwa_graph_load_packed;\n  local:/' dw_exports.map > "$@"

$(BUILD)/libalien_dw_gpu_live.so: $(BUILD)/dw_engine.o $(BUILD)/drv.o $(BUILD)/dw_exports_live.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_dw_gpu_live.so -Wl,--version-script=$(BUILD)/dw_exports_live.map \
	  $(BUILD)/dw_engine.o $(BUILD)/drv.o -ldl -lpthread -lm -o "$@.tmp"
	mv -f "$@.tmp" "$@"

$(BUILD)/test_dw_gpu_live.o: test_dw_gpu_live.aln dw_cpu_model.aln $(ALIEN)
	@mkdir -p $(BUILD)
	"$(ALIEN)" --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" --file test_dw_gpu_live.aln --out-obj "$@"

# gate-z host allocation metering: the diffusion LD_PRELOAD interposer (ad_malloc_interpose.c over the zero-UND Typed Alien-S policy
# leaves ad_interpose_leaves.aln, gated by alien-ir-verify --strict-unpriv) rebuilt unchanged as build/libdw_gate_z_interpose.so, plus a
# Pure-Alien bridge library (dw_gate_z_guard.aln) whose three guard references are WEAK undefined symbols (objcopy -W): the live binary
# runs without the interposer even under eager binding (LD_BIND_NOW=1), and dwg_active() only lets the guard be called when it is present.
$(BUILD)/ad_interpose_leaves.o: $(INTERPOSE_DIR)/ad_interpose_leaves.aln $(LEAF_BUILDER) $(ALIEN)
	@mkdir -p $(BUILD)
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" $(LEAF_BUILDER) --src $(INTERPOSE_DIR)/ad_interpose_leaves.aln \
	  --quoted-def xa-ad-interpose-leaves-src --out "$@" --alien "$(ALIEN)" --verifier "$(ALIEN_IR_VERIFY)" --visibility hidden

$(BUILD)/libdw_gate_z_interpose.so: $(INTERPOSE_DIR)/ad_malloc_interpose.c $(BUILD)/ad_interpose_leaves.o
	$(CC) -O2 -Wall -Wextra -shared -fPIC $(INTERPOSE_DIR)/ad_malloc_interpose.c $(BUILD)/ad_interpose_leaves.o -ldl -o "$@"

$(BUILD)/dw_gate_z_guard.o: dw_gate_z_guard.aln $(ALIEN)
	@mkdir -p $(BUILD)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix dwg_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" --out-obj "$@" --file dw_gate_z_guard.aln
	objcopy -W ad_host_alloc_guard_reset_and_arm -W ad_host_alloc_guard_disarm -W ad_host_alloc_guard_hits "$@"

$(BUILD)/libdw_gate_z_guard.so: $(BUILD)/dw_gate_z_guard.o
	$(CC) -shared -Wl,-z,lazy -Wl,-soname,libdw_gate_z_guard.so "$<" -ldl -lpthread -lm -o "$@"

$(BUILD)/test-dw-gpu-live: $(BUILD)/test_dw_gpu_live.o $(BUILD)/libalien_dw_gpu_live.so $(BUILD)/libdw_gate_z_guard.so
	$(CC) -O2 $(BUILD)/test_dw_gpu_live.o -L$(BUILD) -lalien_dw_gpu_live -ldw_gate_z_guard \
	  -Wl,-rpath,'$$ORIGIN' -lm -lpthread -ldl -o "$@"

# DW_REQUIRE_GPU=1 (GPU CI) turns the clean [SKIP] (rc 5, no driver / device / unsupported arch) into a failure; rc 11 is never a skip.
test-gpu-live: $(BUILD)/test-dw-gpu-live
	"$(BUILD)/test-dw-gpu-live" all

gate-z: $(BUILD)/test-dw-gpu-live $(BUILD)/libdw_gate_z_interpose.so
	LD_PRELOAD="$(abspath $(BUILD)/libdw_gate_z_interpose.so)" DW_EXPECT_PRELOAD=1 "$(BUILD)/test-dw-gpu-live" gate-z

fault-test: $(BUILD)/test-dw-gpu-live
	"$(BUILD)/test-dw-gpu-live" fault

# Eager-binding smoke WITHOUT the interposer preloaded: every symbol of the live binary and its libraries must resolve at load time
# (the optional guard references are weak), so the suite is entered (or cleanly skipped) instead of the loader failing with exit 127.
bind-now-test: $(BUILD)/test-dw-gpu-live
	LD_BIND_NOW=1 "$(BUILD)/test-dw-gpu-live" fault

clean:
	rm -rf $(BUILD)
