CC ?= cc
CUDA_ROOT ?= /usr/local/cuda
CUDA_LIB ?= $(CUDA_ROOT)/lib64
CUDA_STUBS ?= $(CUDA_LIB)/stubs
CUDA_RPATH_FLAGS ?=
PTXAS ?= $(CUDA_ROOT)/bin/ptxas
SANITIZER ?= $(CUDA_ROOT)/bin/compute-sanitizer
ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR ?= ../../../lib
EXTRA_LDFLAGS ?=
CFLAGS_C11 := -std=c11 -O2 -Wall -Wextra -Werror -pedantic -ffp-contract=off

# Bare tool names (ALIEN=alien) resolve on PATH before any recipe changes directory,
# the same lookup ext/ml/train/Makefile uses; abspath alone would pin them under dw_gpu.
ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
ALIEN_RUN_DEP := $(if $(findstring /,$(ALIEN_RUN)),$(ALIEN_RUN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_RUN)" ] && [ -x "$$d/$(ALIEN_RUN)" ]; then printf '%s' "$$d/$(ALIEN_RUN)"; break; fi; done),$(ALIEN_RUN)))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))
LEAF_TOOL_KEY := $(ALIEN_DEP)|$(ALIEN_RUN_DEP)|$(VERIFIER_DEP)
LEAF_TOOL_STAMP := build/.dw_gate_z_leaves.tools

.DEFAULT_GOAL := all

.PHONY: force-leaf-tools
force-leaf-tools:

$(LEAF_TOOL_STAMP): force-leaf-tools
	@mkdir -p build
	@set -eu; cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(LEAF_TOOL_KEY)" ]; then printf '%s' "$(LEAF_TOOL_KEY)" > "$@"; fi

# Freestanding Typed Alien-S leaf object that every includer of dw_guards.h links.
LEAF_SRC := ../kernels/rt_core_mods/rt_c9d_dw_arena_guards_leaves.aln
LEAF_DEFS := -DALIEN_ML_HAVE_C9D_DW_ARENA_LEAVES
LEAF_TARGET ?= $(if $(filter Darwin,$(shell uname -s)),aarch64-apple-darwin,$(if $(filter aarch64 arm64,$(shell uname -m)),aarch64-linux,x86-64-linux))
LEAF_BUILD = "$(ALIEN)" --alien-s --hidden --allow-fp-simd -O2 --verify-ir --target "$(LEAF_TARGET)" --file $(LEAF_SRC) --out-obj

ENGINE_ALN := dw_cuda_ffi.aln dw_state.aln dw_ops_rel.aln dw_ops_vec.aln dw_ffi_reg.aln dw_engine.aln
PTX_ALN := $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_core.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_filter.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_filter_lb.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_sort_prep.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_sort_radix.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_join.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_join_b.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_agg_a.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_agg_q6.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_q6.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_vec_score.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_vec_merge.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_ivf.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_graph.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_graph_b.aln \
           $(ALIEN_LIB_DIR)/ptx_dw_mods/dw_gpu_engine_ptx_all.aln
HEADERS := alien_dw_gpu_cuda.h dw_abi_types.h dw_guards.h

.PHONY: all line-gate c11-check host-test aln-test aln-ffi-check spill-gate lean-gate lib-cuda aln-ffi-build run-aln-ffi live-test gate-z gate-z-leaves-test sanitize clean

all: line-gate c11-check host-test gate-z-leaves-test aln-test aln-ffi-check spill-gate lean-gate

line-gate:
	@set -e; \
	if find . -maxdepth 1 \( -name '*.cu' -o -name '*.cuh' \) | grep -q .; then \
	  echo "[FAIL] line-gate: unexpected CUDA files in ext/ml/dw_gpu"; exit 1; \
	fi; \
	for f in *.h *.c; do \
	  [ -f "$$f" ] || continue; \
	  n=$$(wc -l < "$$f"); \
	  if [ "$$n" -gt 350 ]; then echo "[FAIL] line-gate: $$f has $$n > 350 lines"; exit 1; fi; \
	done; \
	echo "[PASS] line-gate: 0 .cu/.cuh and all C/H files <= 350 lines"

c11-check:
	@printf '#include "dw_guards.h"\nint dw_c11_abi_ok(const DwConfig *c, DwArenaPlan *p){return dw_compute_plan_inline(c,p);}\n' | $(CC) $(CFLAGS_C11) $(LEAF_DEFS) -I. -fsyntax-only -x c -
	@echo "[PASS] c11-check: headers clean under -std=c11 -Wall -Wextra -Werror -pedantic"

host-test: gate-z-leaves-test
	@set -e; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	$(LEAF_BUILD) "$$TD/leaves.o"; \
	cd ../../..; ALIEN="$(abspath $(ALIEN_DEP))" CC="$(CC)" "$(abspath $(ALIEN_RUN_DEP))" --lib-dir lib tests/ml/ffi/cuda_leaves/dw_host_whitebox_test.aln "$$TD/leaves.o"

aln-test:
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" --lib-dir . test_dw_gpu_aln.aln

aln-ffi-check:
	@set -e; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	"$(ALIEN)" --lib-dir "$(ALIEN_LIB_DIR)" --lib-dir . --file alien_dw_gpu.aln --out-obj "$$TD/alien_dw_gpu.o"; \
	printf '#include <stdint.h>\nstatic int32_t g_v=0;\nint64_t dw_ffi_engine_create_rel_aln(int64_t d,int64_t c,int64_t r,int64_t e){return (d==0&&c==8&&r==256&&e==8)?1:-1;}\nint64_t dw_ffi_engine_destroy_aln(int64_t h){return h==1?0:-1;}\nint64_t dw_ffi_stage_acquire_lease_aln(int64_t h){return h==1?7:-1;}\nint64_t dw_ffi_stage_abort_lease_aln(int64_t h,int64_t t){return (h==1&&t==7)?0:-1;}\nint64_t dw_ffi_stage_write_i32_aln(int64_t h,int64_t t,int64_t o,int64_t v){if(h!=1||t!=7||o!=0)return -1;g_v=(int32_t)v;return 0;}\nint64_t dw_ffi_stage_read_i32_aln(int64_t h,int64_t t,int64_t o){return (h==1&&t==7&&o==0)?(int64_t)g_v:((int64_t)INT32_MIN-1);}\nint64_t dw_ffi_stage_begin_col_aln(int64_t h,int64_t t,int64_t c,int64_t r,int64_t d,int64_t v){return (h==1&&t==7&&c==0&&r==1&&d==1&&v==0)?0:-1;}\nint64_t dw_ffi_stage_commit_chunk_aln(int64_t h,int64_t t,int64_t c,int64_t o,int64_t r,int64_t v){return (h==1&&t==7&&c==0&&o==0&&r==1&&v==0)?0:-1;}\nint64_t dw_ffi_stage_finalize_col_aln(int64_t h,int64_t t,int64_t c){return (h==1&&t==7&&c==0)?0:-1;}\n' > "$$TD/stub.c"; \
	$(CC) -O2 "$$TD/alien_dw_gpu.o" "$$TD/stub.c" -lm -lpthread -o "$$TD/alien_dw_gpu_ffi_test"; \
	"$$TD/alien_dw_gpu_ffi_test"; \
	echo "[PASS] aln-ffi-check: alien_dw_gpu.aln + dw_gpu_ffi.aln compiled to native ELF, linked & executed all 9 _aln FFI symbols"

spill-gate: $(PTX_ALN) emit_dw_gpu_ptx.aln
	@set -e; \
	if ! command -v "$(PTXAS)" >/dev/null 2>&1 && [ ! -x "$(PTXAS)" ]; then \
	  echo "[SKIP] spill-gate: ptxas not found at $(PTXAS)"; exit 0; \
	fi; \
	TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	TOT=0; \
	for arch in sm_80 sm_90a; do \
	  for mod in mod1 mod2 mod3; do \
	    "$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_dw_gpu_ptx.aln "$$mod" "$$arch" "$$TD/$${mod}_$${arch}.ptx"; \
	    "$(PTXAS)" -O3 --verbose -arch="$$arch" "$$TD/$${mod}_$${arch}.ptx" -o "$$TD/$${mod}_$${arch}.cubin" >"$$TD/ptx.log" 2>&1 || { cat "$$TD/ptx.log"; exit 1; }; \
	    N=$$(grep -c "Compiling entry function" "$$TD/ptx.log"); \
	    TOT=$$((TOT + N)); \
	    if grep -E "(^|[^0-9])[1-9][0-9]* bytes (stack frame|spill stores|spill loads)" "$$TD/ptx.log"; then \
	      echo "[FAIL] spill-gate: non-zero stack/spill in $$mod ($$arch)"; exit 1; \
	    fi; \
	    if grep -Eci "ptxas warning|warning :" "$$TD/ptx.log" >/dev/null; then \
	      echo "[FAIL] spill-gate: ptxas warning in $$mod ($$arch)"; cat "$$TD/ptx.log"; exit 1; \
	    fi; \
	  done; \
	done; \
	test "$$TOT" -eq 76 || { echo "[FAIL] spill-gate: expected 76 kernel-arch builds, got $$TOT"; exit 1; }; \
	echo "[PASS] Spill gate: 76/76 kernel-arch builds verified (0 stack, 0 spill stores, 0 spill loads, 0 warnings across 38 Pure-Alien kernels on sm_80 & sm_90a)"

lean-gate:
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" --lib-dir ../../../bench/verify ../../../bench/verify/dw_gpu/verify_lean.aln

build/dw_engine.o: $(ENGINE_ALN) $(PTX_ALN) $(ALIEN) Makefile
	@mkdir -p build
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix dw_ \
	  --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" \
	  --out-obj "$@" --file dw_engine.aln

build/dw_cu_drv.o: ../hopper/h100_cu_driver.c Makefile
	@mkdir -p build
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c ../hopper/h100_cu_driver.c -o "$@"

build/dw_abi18_shim.o: dw_gate_z_preload.c $(HEADERS) Makefile
	@mkdir -p build
	$(CC) $(CFLAGS_C11) -fPIC -DDW_ABI18_SHIM_ONLY -I. -c dw_gate_z_preload.c -o "$@"

build/libalien_dw_gpu_cuda.a: build/dw_engine.o build/dw_cu_drv.o build/dw_abi18_shim.o
	rm -f "$@"
	ar rcs "$@" build/dw_engine.o build/dw_cu_drv.o build/dw_abi18_shim.o

build/libalien_dw_gpu_cuda.so: build/dw_engine.o build/dw_cu_drv.o build/dw_abi18_shim.o dw_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,--no-undefined -Wl,-soname,libalien_dw_gpu_cuda.so \
	  -Wl,--version-script=dw_exports.map \
	  build/dw_engine.o build/dw_cu_drv.o build/dw_abi18_shim.o \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -L$(CUDA_STUBS) $(CUDA_RPATH_FLAGS) -lcuda -lpthread -ldl -lm -o "$@"

lib-cuda: build/libalien_dw_gpu_cuda.a build/libalien_dw_gpu_cuda.so
	@echo "[PASS] built Pure-Alien build/libalien_dw_gpu_cuda.{a,so} (pure PTX 7.8/8.5, driver API only)"

aln-ffi-build: lib-cuda
	"$(ALIEN)" --lib-dir "$(ALIEN_LIB_DIR)" --lib-dir . --file alien_dw_gpu.aln --out-obj build/alien_dw_gpu.o
	$(CC) -O2 build/alien_dw_gpu.o build/libalien_dw_gpu_cuda.a \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -L$(CUDA_STUBS) $(CUDA_RPATH_FLAGS) -lcuda -lm -lpthread -ldl -o build/alien-dw-gpu
	@echo "[PASS] linked Pure-Alien binary build/alien-dw-gpu against libalien_dw_gpu_cuda.a"

run-aln-ffi: aln-ffi-build
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" ./build/alien-dw-gpu
	@echo "[PASS] executed Pure-Alien binary build/alien-dw-gpu against live Pure-Alien GPU engine"

build/dw_test_abi18.o: alien_dw_gpu_cuda.h
	@mkdir -p build
	@printf '%s\n' \
	  '#include "alien_dw_gpu_cuda.h"' \
	  'int32_t dw_test_ivf_load_packed(const uint64_t *a) {' \
	  '  return dw_vec_ivfpq_load_prebuilt((DwEngine*)(uintptr_t)a[0], (uint32_t)a[1], (uint32_t)a[2], (uint32_t)a[3], (uint32_t)a[4], (uint32_t)a[5], (const float*)(uintptr_t)a[6], a[7], (const float*)(uintptr_t)a[8], a[9], (const uint32_t*)(uintptr_t)a[10], a[11], (const uint32_t*)(uintptr_t)a[12], a[13], (const uint8_t*)(uintptr_t)a[14], a[15], (const uint32_t*)(uintptr_t)a[16], a[17]);' \
	  '}' \
	  'int32_t dw_test_graph_load_packed(const uint64_t *a) {' \
	  '  return dw_vec_graph_load((DwEngine*)(uintptr_t)a[0], (uint32_t)a[1], (uint32_t)a[2], (uint32_t)a[3], (uint32_t)a[4], (uint32_t)a[5], (const uint32_t*)(uintptr_t)a[6], a[7], (const uint32_t*)(uintptr_t)a[8], a[9], (const uint32_t*)(uintptr_t)a[10], a[11], (const uint32_t*)(uintptr_t)a[12], a[13], (const uint32_t*)(uintptr_t)a[14], a[15], (const uint32_t*)(uintptr_t)a[16], a[17]);' \
	  '}' | $(CC) $(CFLAGS_C11) -I. -x c -c - -o "$@"

build/test_dw_gpu_live: test_dw_gpu_live.aln build/libalien_dw_gpu_cuda.so build/dw_test_abi18.o
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --lib-dir . --file test_dw_gpu_live.aln --out-obj build/test_dw_gpu_live.o
	$(CC) -O2 build/test_dw_gpu_live.o build/dw_test_abi18.o -Lbuild -lalien_dw_gpu_cuda $(EXTRA_LDFLAGS) \
	  -Wl,-rpath,'$$ORIGIN' -Wl,-rpath-link,$(CUDA_LIB) -Wl,--allow-shlib-undefined $(CUDA_RPATH_FLAGS) \
	  -ldl -lm -lpthread -o "$@"

live-test: build/test_dw_gpu_live
	LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" ./build/test_dw_gpu_live

build/dw_gate_z_leaves.o: dw_gate_z_leaves.aln ../kernels/build_fs_leaf_obj.aln Makefile $(ALIEN_DEP) $(ALIEN_RUN_DEP) $(VERIFIER_DEP) $(LEAF_TOOL_STAMP)
	@mkdir -p build
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" ../kernels/build_fs_leaf_obj.aln \
	  --src dw_gate_z_leaves.aln --quoted-def xa-dw-gate-z-leaves-src --out "$@" \
	  --alien "$(abspath $(ALIEN_DEP))" --verifier "$(abspath $(VERIFIER_DEP))" --visibility hidden

build/libdw_gate_z_preload.so: dw_gate_z_preload.c build/dw_gate_z_leaves.o
	@mkdir -p build
	$(CC) -O2 -shared -fPIC dw_gate_z_preload.c build/dw_gate_z_leaves.o -ldl -o "$@"

gate-z-leaves-test: build/dw_gate_z_leaves.o test_gate_z_leaves.aln build/libdw_gate_z_preload.so
	"$(ALIEN)" -O2 --lib-dir "$(ALIEN_LIB_DIR)" --file test_gate_z_leaves.aln --out-obj build/test_gate_z_leaves.o
	$(CC) -O2 build/test_gate_z_leaves.o build/dw_gate_z_leaves.o -lpthread -ldl -lm -o build/test_gate_z_leaves
	./build/test_gate_z_leaves

build/test_dw_gpu_gate_z: test_dw_gpu_gate_z.aln build/libalien_dw_gpu_cuda.so build/libdw_gate_z_preload.so build/dw_test_abi18.o
	"$(ALIEN)" -O2 --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" --file test_dw_gpu_gate_z.aln --out-obj build/test_dw_gpu_gate_z.o
	$(CC) -O2 build/test_dw_gpu_gate_z.o build/dw_test_abi18.o -Lbuild -lalien_dw_gpu_cuda -ldw_gate_z_preload $(EXTRA_LDFLAGS) \
	  -L$(CUDA_LIB) -L$(CUDA_STUBS) -lcuda -Wl,-rpath,'$$ORIGIN' -Wl,-rpath-link,$(CUDA_LIB) \
	  -Wl,--allow-shlib-undefined $(CUDA_RPATH_FLAGS) -ldl -lm -lpthread -o "$@"

DW_GATE_Z_REQUIRE_CUPTI ?= 1

gate-z: build/test_dw_gpu_gate_z
	DW_GATE_Z_REQUIRE_CUPTI="$(DW_GATE_Z_REQUIRE_CUPTI)" \
	  LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" \
	  LD_PRELOAD=$$(pwd)/build/libdw_gate_z_preload.so ./build/test_dw_gpu_gate_z

sanitize: build/test_dw_gpu_live
	DW_SPLIT_ALLOC_MODE=1 LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool memcheck --error-exitcode=1 ./build/test_dw_gpu_live
	DW_SPLIT_ALLOC_MODE=1 LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool racecheck --error-exitcode=1 ./build/test_dw_gpu_live
	DW_SPLIT_ALLOC_MODE=1 LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool synccheck --error-exitcode=1 ./build/test_dw_gpu_live
	DW_SPLIT_ALLOC_MODE=1 LD_LIBRARY_PATH="$(CUDA_LIB)$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" $(SANITIZER) --tool initcheck --error-exitcode=1 ./build/test_dw_gpu_live

clean:
	rm -rf build
