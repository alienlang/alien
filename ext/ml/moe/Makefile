# AlienMoE -- 100% Pure-Alien PTX 7.4/8.5 + Pure-Alien Host Engine + Typed Alien-S Leaves
# Zero .cu/.cuh, zero CUDA SDK headers, zero C++ runtime, CUDA Driver API only (sm_80 & sm_90a).
SHELL := /bin/bash
CUDA_ROOT   ?= /usr/local/cuda
CUDA_INC    ?= $(CUDA_ROOT)/include
CUDA_LIB    ?= $(CUDA_ROOT)/lib64
CUDA_STUBS  ?= $(CUDA_LIB)/stubs
PTXAS       ?= $(CUDA_ROOT)/bin/ptxas
NVCC        ?= $(CUDA_ROOT)/bin/nvcc
CC          ?= cc
LD          ?= ld
OBJCOPY     ?= objcopy
AR          ?= ar
ARCH        ?= dual
EXTRA_LDFLAGS ?=
CUDA_LIBS   ?= -lcuda

ALIEN           ?= ../../../build/alien
ALIEN_RUN       ?= ../../../build/alien-run
ALIEN_IR_VERIFY ?= ../../../build/alien-ir-verify
ALIEN_LIB_DIR   ?= ../../../lib
LEAF_BUILDER    ?= ../kernels/build_fs_leaf_obj.aln
HOPPER_DRV      ?= ../hopper/h100_cu_driver.c

MOE_PTX_SRCS := moe_ptx_common.aln moe_ptx_router.aln moe_ptx_dispatch.aln \
                moe_ptx_perm_comb.aln moe_ptx_sm80_bf16.aln \
                moe_ptx_sm80_gemv_shared.aln moe_ptx_sm80_quant.aln \
                moe_ptx_sm90.aln moe_ptx_all.aln
MOE_ENG_SRCS := amoe_cuda_ffi.aln amoe_launch.aln amoe_host_engine.aln amoe_exports.map

# Parser-aware transitive (import ...) closures, computed in O(V + E) by the Pure-Alien walker moe_deps.aln (the compiler's own
# reader, so multiline imports are seen and comments, strings, quoted and nested forms are ignored; local modules first, then
# $(ALIEN_LIB_DIR), probed segment by segment with lstat like the loader: only an ABSENT local candidate falls through to lib,
# while a symlinked or non-regular one, or any failed lstat (EACCES, ELOOP), is a hard error that never does. That last rule is
# deliberately stricter than `alien --check-only`, which reads a failed lstat as absent and falls back to lib; a build rule must
# never record a dependency list for a module it could not examine). Under `make -n` / `make -q` the walker runs with
# `alien-run --no-cache` (no script-cache entry is read or written, so a cold read-only cache is harmless; nothing is created in
# the tree, and its compile scratch is a private dir under TMPDIR or /tmp, removed at once). `--no-cache` only bypasses the
# runner's own binary cache: the child `alien` compiler it spawns would still publish its content-addressed module cache
# (ALIEN_MOD_CACHE). So the walker also gets ALIEN_SCRIPT_NO_CACHE=1, honored by the runner AND that compiler: a dry run writes
# not a single cache file anywhere. The roots are split per consumer:
#   MOE_ENG_CLOSURE: walked from amoe_host_engine.aln (the engine object); lib/sh.aln or lib/str.aln, which only the PTX gate
#                    and the walker itself import, never rebuild amoe_host_engine.o.
#   MOE_PTX_CLOSURE: walked from emit_moe_ptx.aln and ptxas_check.aln (ptx-check).
# Editing ANY file in a closure rebuilds its consumer. A file that LEAVES a closure (a local module override deleted so
# resolution falls back to an older lib file) leaves no newer prerequisite behind, so .moe_eng_deps.stamp records the resolved
# engine path list and is rewritten (cmp -s + atomic mv, never touched when unchanged) only when that list changes; it is a
# prerequisite of amoe_host_engine.o with its own recipe, so `make clean all` in ONE invocation recreates it. `make -n` and
# `make -q` never write it (nor any file in the tree): they only compare it read-only and report a rebuild when it is stale.
# Goals that never read a closure (clean, check-headers, print-var-*) skip the walks so `make clean` works before alien-run
# is built; every other goal fails LOUDLY unless the walker output starts with the exact MOE_DEPS_OK marker followed by at
# least one path (a missing alien-run, a shell failure, an unreadable file, or an unresolvable import is a hard error, never
# a silently dropped dependency).
# True (non-empty) under `make -n` / `make -q` (selects `--no-cache` plus ALIEN_SCRIPT_NO_CACHE=1 for the walks and skips the
# stamp publish): the leading single-letter flag word of MAKEFLAGS carries n or q; the leading "-" keeps a long-option-only
# MAKEFLAGS (for example --no-print-directory) from matching.
MOE_NO_WRITE := $(or $(findstring n,$(firstword -$(MAKEFLAGS))),$(findstring q,$(firstword -$(MAKEFLAGS))))
MOE_ENG_ROOTS := amoe_host_engine.aln
MOE_PTX_ROOTS := emit_moe_ptx.aln ptxas_check.aln
MOE_ENG_STAMP := .moe_eng_deps.stamp
MOE_ENG_GOALS := $(filter-out clean check-headers ptx-check test-moe print-var-%,$(or $(MAKECMDGOALS),all))
MOE_PTX_GOALS := $(filter ptx-check test-moe,$(MAKECMDGOALS))
# Shell fragment: walks the roots in $(1); prints MOE_DEPS_OK plus the paths, or MOE_DEPS_FAILED when moe_deps.aln fails.
define MOE_CLOSURE_SH
if r=$$($(if $(MOE_NO_WRITE),ALIEN_SCRIPT_NO_CACHE=1 )"$(ALIEN_RUN)" $(if $(MOE_NO_WRITE),--no-cache )--lib-dir "$(ALIEN_LIB_DIR)" moe_deps.aln "$(ALIEN_LIB_DIR)" $(1)); \
then printf 'MOE_DEPS_OK %s' "$$r"; else printf 'MOE_DEPS_FAILED'; fi
endef
MOE_DEPS_ERR = cannot compute the AlienMoE .aln import closure: moe_deps.aln failed under "$(ALIEN_RUN)" or printed no paths (diagnostic above); build alien-run first or fix the reported import
MOE_ENG_RAW := $(if $(MOE_ENG_GOALS),$(shell $(call MOE_CLOSURE_SH,$(MOE_ENG_ROOTS))))
MOE_PTX_RAW := $(if $(MOE_PTX_GOALS),$(shell $(call MOE_CLOSURE_SH,$(MOE_PTX_ROOTS))))
ifneq ($(MOE_ENG_GOALS),)
ifneq ($(firstword $(MOE_ENG_RAW)),MOE_DEPS_OK)
$(error $(MOE_DEPS_ERR))
endif
ifeq ($(word 2,$(MOE_ENG_RAW)),)
$(error $(MOE_DEPS_ERR))
endif
endif
ifneq ($(MOE_PTX_GOALS),)
ifneq ($(firstword $(MOE_PTX_RAW)),MOE_DEPS_OK)
$(error $(MOE_DEPS_ERR))
endif
ifeq ($(word 2,$(MOE_PTX_RAW)),)
$(error $(MOE_DEPS_ERR))
endif
endif
MOE_ENG_CLOSURE := $(if $(MOE_ENG_GOALS),$(wordlist 2,$(words $(MOE_ENG_RAW)),$(MOE_ENG_RAW)))
MOE_PTX_CLOSURE := $(if $(MOE_PTX_GOALS),$(wordlist 2,$(words $(MOE_PTX_RAW)),$(MOE_PTX_RAW)))
# Shell fragment: publishes the engine path list to the stamp only when it differs (cmp -s from a pipe first, so an unchanged
# list creates no temp file and touches nothing; otherwise same-directory temp + atomic mv), refusing a directory at the stamp
# path. It is both the parse-time publisher below and the recipe of $(MOE_ENG_STAMP).
# moe_deps.aln only prints Make-safe bytes, so the unquoted paths below cannot be split or expanded by the shell.
define MOE_STAMP_SH
set -eu; if [ -d "$(MOE_ENG_STAMP)" ]; then echo "$(MOE_ENG_STAMP) is a directory" >&2; exit 1; fi; \
if [ -f "$(MOE_ENG_STAMP)" ] && printf '%s\n' $(MOE_ENG_CLOSURE) | cmp -s - "$(MOE_ENG_STAMP)"; then :; else \
tmp=$$(mktemp "./$(MOE_ENG_STAMP).XXXXXX"); trap 'rm -f "$$tmp"' EXIT; printf '%s\n' $(MOE_ENG_CLOSURE) > "$$tmp"; chmod 644 "$$tmp"; \
mv -f -- "$$tmp" "$(MOE_ENG_STAMP)"; trap - EXIT; fi
endef
# Publishes at parse time (so a changed list is newer than the object before Make compares mtimes) unless -n/-q was given.
MOE_STAMP_WRITE := $(if $(MOE_NO_WRITE),,$(MOE_ENG_GOALS))
MOE_ENG_STAMP_RES := $(if $(MOE_STAMP_WRITE),$(shell $(MOE_STAMP_SH); printf 'MOE_STAMP_OK'))
ifneq ($(MOE_STAMP_WRITE),)
ifneq ($(MOE_ENG_STAMP_RES),MOE_STAMP_OK)
$(error cannot update $(MOE_ENG_STAMP) (diagnostic above); the engine import closure could not be recorded)
endif
endif
# Read-only staleness probe for -n/-q: non-empty when the recorded list differs from the walked one (or the stamp is missing).
MOE_STAMP_STALE := $(if $(and $(MOE_NO_WRITE),$(MOE_ENG_GOALS)),$(shell printf '%s\n' $(MOE_ENG_CLOSURE) | cmp -s - "$(MOE_ENG_STAMP)" || printf stale))

SO_ARCH := libalien_moe_$(ARCH).so
AR_ARCH := libalien_moe_$(ARCH).a
OBJS    := amoe_host_engine.o amoe_cu_drv.o moe_plan_leaves.o amoe_gate_abi.o

ALIEN_DEP := $(if $(findstring /,$(ALIEN)),$(ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN)" ] && [ -x "$$d/$(ALIEN)" ]; then printf '%s' "$$d/$(ALIEN)"; break; fi; done),$(ALIEN)))
ALIEN_RUN_ABS := $(if $(findstring /,$(ALIEN_RUN)),$(abspath $(ALIEN_RUN)),$(ALIEN_RUN))
VERIFIER_DEP := $(if $(findstring /,$(ALIEN_IR_VERIFY)),$(ALIEN_IR_VERIFY),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ALIEN_IR_VERIFY)" ] && [ -x "$$d/$(ALIEN_IR_VERIFY)" ]; then printf '%s' "$$d/$(ALIEN_IR_VERIFY)"; break; fi; done),$(ALIEN_IR_VERIFY)))

.PHONY: all check-headers ptx-check test-moe test-moe-gpu cert-moe sanitize-moe bench-moe clean FORCE

all: check-headers $(SO_ARCH) $(AR_ARCH) libalien_moe.so libalien_moe.a

check-headers: alien_moe_cuda.h
	@printf '#include "alien_moe_cuda.h"\nint main(void){return 0;}\n' \
	  | $(CC) -std=c11 -Wall -Wextra -Werror -pedantic -I. -fsyntax-only -x c -
	@echo "[PASS] C11 -Wall -Wextra -Werror -pedantic header check (alien_moe_cuda.h)"

moe_plan_leaves.o: moe_plan_leaves.aln $(LEAF_BUILDER) $(ALIEN_DEP) $(VERIFIER_DEP)
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" "$(LEAF_BUILDER)" \
	  --src moe_plan_leaves.aln --quoted-def xa-amoe-plan-leaves-src --visibility hidden \
	  --out "$@" --alien "$(ALIEN_DEP)" --verifier "$(VERIFIER_DEP)"

amoe_host_engine.o: $(MOE_ENG_SRCS) $(MOE_PTX_SRCS) $(MOE_ENG_CLOSURE) $(MOE_ENG_STAMP) $(ALIEN_DEP)
	"$(ALIEN)" --lib -O2 --strict-c-abi --lib-prefix amoe_ --lib-dir . --lib-dir "$(ALIEN_LIB_DIR)" \
	  --out-obj "$@" --file amoe_host_engine.aln

# Recreates the stamp when it is missing (`make clean all` deletes the file the parse-time publish just wrote); an existing stamp
# is never rebuilt here, so its mtime moves only when the path list changes. FORCE appears only for a stale -n/-q comparison.
$(MOE_ENG_STAMP): $(if $(MOE_STAMP_STALE),FORCE)
	@$(MOE_STAMP_SH)

amoe_cu_drv.o: $(HOPPER_DRV)
	$(CC) -std=c11 -O2 -pthread -fPIC -fvisibility=hidden -Wall -Wextra -Werror \
	  -DALIEN_H100_DRV_ONLY -c "$(HOPPER_DRV)" -o "$@"

amoe_gate_abi.o: alien_moe_cuda.h
	@printf '#include "alien_moe_cuda.h"\n__attribute__((visibility("default"))) int32_t alien_moe_gate_dispatch(AlienMoeEngine *e,const void *x,size_t xb,const void *l,size_t lb,int32_t bf,int32_t nt,float aa,int32_t *ti,size_t tib,float *tw,size_t twb,int32_t *c,size_t cb,int32_t *o,size_t ob,int32_t *sm,size_t smb,float *wp,size_t wpb,void *xp,size_t xpb,float *ax,size_t axb,amoe_stream_t st){AlienMoeGateDispatchArgs a={x,xb,l,lb,bf,nt,aa,0,ti,tib,tw,twb,c,cb,o,ob,sm,smb,wp,wpb,xp,xpb,ax,axb};return alien_moe_gate_dispatch_args(e,&a,st);}\n' \
	  | $(CC) -std=c11 -O2 -fPIC -Wall -Wextra -Werror -pedantic -I. -x c - -c -o "$@"

$(AR_ARCH): $(OBJS) amoe_exports.map
	@set -eu; td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-ar.XXXXXX"); trap 'rm -rf "$$td"' EXIT; \
	sed -n 's/^[[:space:]]*\(alien_moe_[a-z0-9_]*\);/\1/p' amoe_exports.map > "$$td/keep.syms"; \
	$(LD) -r $(OBJS) -o "$$td/alien_moe_all.o"; \
	$(OBJCOPY) --keep-global-symbols="$$td/keep.syms" "$$td/alien_moe_all.o" "$$td/alien_moe_pub.o"; \
	rm -f "$@"; $(AR) rcs "$@" "$$td/alien_moe_pub.o"

$(SO_ARCH): $(OBJS) amoe_exports.map
	$(CC) -shared -Wl,-z,nodelete -Wl,-soname,libalien_moe.so \
	  -Wl,--version-script=amoe_exports.map $(OBJS) \
	  $(EXTRA_LDFLAGS) -L$(CUDA_LIB) -L$(CUDA_STUBS) $(CUDA_LIBS) -lpthread -ldl -lm -o $@

# Publishes a build product under its unversioned alias via a same-directory temp file + atomic rename(2), never
# `cp -f` (which would write THROUGH a pre-existing destination symlink to an unrelated target). An already-identical
# regular-file alias is left strictly alone (no temp file, no write; only a differing mode is repaired with chmod) so FORCE
# (needed to follow ARCH switches) never churns its mtime or ctime. Args: src dst mode.
define publish-alias
set -eu; src="$(1)"; dst="$(2)"; \
if [ -d "$$dst" ]; then echo "FAIL: refusing to publish over directory (or symlink to one): $$dst" >&2; exit 1; fi; \
if [ -f "$$dst" ] && [ ! -L "$$dst" ] && cmp -s -- "$$src" "$$dst"; then \
  if [ -z "$$(find "$$dst" -perm $(3))" ]; then chmod $(3) "$$dst"; fi; exit 0; fi; \
tmp=$$(mktemp "./.$$dst.XXXXXX"); trap 'rm -f "$$tmp"' EXIT; \
cp "$$src" "$$tmp"; chmod $(3) "$$tmp"; mv -f -- "$$tmp" "$$dst"; trap - EXIT
endef

libalien_moe.so: $(SO_ARCH) FORCE
	@$(call publish-alias,$(SO_ARCH),$@,755)

libalien_moe.a: $(AR_ARCH) FORCE
	@$(call publish-alias,$(AR_ARCH),$@,644)

ptx-check: emit_moe_ptx.aln ptxas_check.aln moe_deps.aln $(MOE_PTX_SRCS) $(MOE_PTX_CLOSURE)
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_moe_ptx.aln --verify-all
	@set -eu; \
	if [ ! -x "$(PTXAS)" ] && ! command -v "$(PTXAS)" >/dev/null 2>&1; then \
	  echo "[SKIP] ptxas spill-gate: ptxas not found (static ISA + Oracle 2 + CABI verified)"; exit 0; \
	fi; \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-ptx.XXXXXX"); trap 'rm -rf "$$td"' EXIT; \
	i=1; for spec in core:sm_80 sm80_bf16:sm_80 sm80_quant:sm_80 sm90_hopper:sm_90a; do \
	  mode=$${spec%%:*}; arch=$${spec##*:}; \
	  "$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" emit_moe_ptx.aln "$$mode" "$$td/m$$i.ptx"; \
	  "$(PTXAS)" -O3 -arch=$$arch -v "$$td/m$$i.ptx" -o "$$td/m$$i.cubin" > "$$td/m$$i.log" 2>&1; \
	  i=$$((i + 1)); \
	done; \
	cat "$$td/m1.log" "$$td/m2.log" "$$td/m3.log" "$$td/m4.log" > "$$td/all.log"; \
	if grep -iE 'ptxas warning|warning[[:space:]]*:' "$$td/all.log" >/dev/null; then \
	  echo "FAIL: ptxas emitted warnings:"; grep -iE 'ptxas warning|warning[[:space:]]*:' "$$td/all.log"; exit 1; \
	fi; \
	"$(ALIEN_RUN)" --lib-dir "$(ALIEN_LIB_DIR)" ptxas_check.aln 62 \
	  "$$td/m1.ptx" "$$td/m1.log" "$$td/m2.ptx" "$$td/m2.log" "$$td/m3.ptx" "$$td/m3.log" "$$td/m4.ptx" "$$td/m4.log"; \
	echo "[PASS] ptxas verified all 62 Pure-Alien MoE kernels, each with its own resource line (0 warnings, 0 stack, 0 spills, sm_80 + sm_90a)"

test-moe: check-headers ptx-check
	@set -eu; arun="$(ALIEN_RUN_ABS)"; cd ../../.. && "$$arun" --lib-dir lib tests/ml/llm/m39_moe_cuda_pure_aln_test.aln

GENCODE_dual  := -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a
GENCODE_sm_80 := -gencode arch=compute_80,code=sm_80
GENCODE_sm_90a := -gencode arch=compute_90a,code=sm_90a
GENCODE_FLAGS ?= $(GENCODE_$(ARCH))
BENCH_DIR     := ../../../bench/ml/moe
CS            ?= $(CUDA_ROOT)/bin/compute-sanitizer
NVCC_FLAGS    := -O3 -std=c++17 -I. -I"$(CUDA_INC)" $(GENCODE_FLAGS) --expt-relaxed-constexpr -ftz=false \
                 -Xcompiler -ffp-contract=off,-fno-fast-math
GPU_LDLIBS    := -L"$(CUDA_LIB)" -L"$(CUDA_STUBS)" $(CUDA_LIBS) -lpthread -ldl -lm
# The CUDA runtime is linked ONLY into test/bench harnesses that call cuda* runtime APIs, never into libalien_moe.so/.a.
CUDART_LIBS   ?= -lcudart
CUDART_LDLIBS := -L"$(CUDA_LIB)" $(CUDART_LIBS)
ZERO_ALLOC_LDLIBS := $(GPU_LDLIBS) $(CUDART_LDLIBS)

# Prints the value of one Makefile variable (used by tests/ml/m39 to inspect harness link flags without running any recipe).
print-var-%:
	@printf '%s\n' '$($*)'

# Shell fragment: cleanly [SKIP] (exit 0, never PASS) when nvcc, cuda_runtime.h, or a CUDA GPU is missing. Arg: target name.
define gpu-skip-check
if [ ! -x "$(NVCC)" ] && ! command -v "$(NVCC)" >/dev/null 2>&1; then echo "[SKIP] $(1): nvcc not found"; exit 0; fi; \
if [ ! -f "$(CUDA_INC)/cuda_runtime.h" ]; then echo "[SKIP] $(1): cuda_runtime.h not found"; exit 0; fi; \
if ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi -L >/dev/null 2>&1; then echo "[SKIP] $(1): CUDA GPU not available"; exit 0; fi;
endef

# Shell fragment: builds the live-GPU certification binaries in $$td against the SHIPPED libalien_moe.a and sets cc_maj
# to logical device 0's compute major. The Alien primary-context driver and zero-alloc positive controls cross only the
# public C11 ABI and the CUDA symbols, while test_zero_alloc.c stays C because it defines the ELF interposers itself.
define gpu-build-bins
td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-gpu.XXXXXX"); trap 'rm -rf "$$td"' EXIT; \
"$(NVCC)" $(NVCC_FLAGS) $(BENCH_DIR)/test_alien_moe_cert.cu libalien_moe.a -o "$$td/test_alien_moe_cert" $(GPU_LDLIBS); \
"$(ALIEN)" --no-macro-cache -O2 --strict-types --verify-ir --caps ffi,io \
  --file $(BENCH_DIR)/test_primary_ctx_interop.aln --out-obj "$$td/test_primary_ctx_interop.o"; \
$(CC) "$$td/test_primary_ctx_interop.o" libalien_moe.a \
  -o "$$td/test_primary_ctx_interop" $(GPU_LDLIBS) $(CUDART_LDLIBS); \
"$(ALIEN)" --no-macro-cache -O2 --lib --lib-prefix amoepos_ --strict-types --verify-ir --caps ffi \
  --file $(BENCH_DIR)/test_zero_alloc_pos_ctrl.aln --out-obj "$$td/test_zero_alloc_pos_ctrl.o"; \
$(CC) -shared -Wl,-z,nodelete "$$td/test_zero_alloc_pos_ctrl.o" \
  -o "$$td/libamoe_pos_ctrl.so" -L"$(CUDA_LIB)" -L"$(CUDA_STUBS)" $(CUDA_LIBS) $(CUDART_LDLIBS) -lpthread -lm; \
$(CC) -std=c11 -O2 -Wall -Wextra -pthread -rdynamic -I. -I"$(CUDA_INC)" $(BENCH_DIR)/test_zero_alloc.c \
  -L. -Wl,-rpath,"$$(pwd)" -lalien_moe_$(ARCH) -o "$$td/test_zero_alloc" $(ZERO_ALLOC_LDLIBS); \
printf '#include <stdio.h>\n#include <cuda_runtime.h>\nint main(void){int n=0;struct cudaDeviceProp p;if(cudaGetDeviceCount(&n)!=cudaSuccess||n<=0||cudaGetDeviceProperties(&p,0)!=cudaSuccess)return 1;printf("%%d\\n",p.major);return 0;}\n' > "$$td/dev0_cc.c"; \
$(CC) -std=c11 -O2 -I"$(CUDA_INC)" "$$td/dev0_cc.c" -o "$$td/dev0_cc" $(CUDART_LDLIBS); \
cc_maj=$$("$$td/dev0_cc"); \
if [ "$$cc_maj" -ge 9 ]; then \
  if [ "$(ARCH)" = "sm_80" ]; then echo "FAIL: logical device 0 is Hopper (sm_$${cc_maj}x); use ARCH=dual or ARCH=sm_90a so test_h100_longk_fp8 is not omitted"; exit 1; fi; \
  "$(NVCC)" -O3 -std=c++17 -I. -I"$(CUDA_INC)" -gencode arch=compute_90a,code=sm_90a --expt-relaxed-constexpr -ftz=false \
    $(BENCH_DIR)/test_h100_longk_fp8.cu libalien_moe.a -o "$$td/test_h100_longk_fp8" $(GPU_LDLIBS); \
fi;
endef

# Live-GPU functional gate: production cert core, primary-context interop, zero-alloc (+ positive control), and on Hopper
# the H100 Long-K FP8 oracle (K=4096/7168/14336 + within-group cancellation), all against the shipped libalien_moe.
test-moe-gpu: check-headers
	@set -euo pipefail; $(call gpu-skip-check,test-moe-gpu) \
	$(MAKE) all ARCH="$(ARCH)"; \
	$(call gpu-build-bins) \
	"$$td/test_alien_moe_cert" --only-core; \
	"$$td/test_primary_ctx_interop"; \
	"$$td/test_zero_alloc" "$$td/libamoe_pos_ctrl.so"; \
	if [ "$$cc_maj" -ge 9 ]; then "$$td/test_h100_longk_fp8"; \
	else echo "[SKIP] test_h100_longk_fp8: CUDA logical device 0 is sm_$${cc_maj}x (< sm_90a)"; fi; \
	echo "[PASS] test-moe-gpu (live GPU, shipped libalien_moe.a)"

# Full live-GPU certification: test-moe-gpu plus the whole production-geometry x dtype x batch cert matrix.
cert-moe: check-headers
	@set -euo pipefail; $(call gpu-skip-check,cert-moe) \
	$(MAKE) all ARCH="$(ARCH)"; \
	$(call gpu-build-bins) \
	"$$td/test_alien_moe_cert"; \
	"$$td/test_primary_ctx_interop"; \
	"$$td/test_zero_alloc" "$$td/libamoe_pos_ctrl.so"; \
	if [ "$$cc_maj" -ge 9 ]; then "$$td/test_h100_longk_fp8"; \
	else echo "[SKIP] test_h100_longk_fp8: CUDA logical device 0 is sm_$${cc_maj}x (< sm_90a)"; fi; \
	echo "[PASS] cert-moe (live GPU full certification matrix)"

# 4-tool compute-sanitizer sweep (memcheck/racecheck/initcheck/synccheck) over the shipped library; [SKIP] without a sanitizer.
sanitize-moe: check-headers
	@set -euo pipefail; $(call gpu-skip-check,sanitize-moe) \
	if [ ! -x "$(CS)" ] && ! command -v "$(CS)" >/dev/null 2>&1; then echo "[SKIP] sanitize-moe: compute-sanitizer not found"; exit 0; fi; \
	$(MAKE) all ARCH="$(ARCH)"; \
	$(call gpu-build-bins) \
	for tool in memcheck racecheck initcheck synccheck; do \
	  echo "=== compute-sanitizer --tool $$tool (production libalien_moe) ==="; \
	  "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_alien_moe_cert"; \
	  if [ "$$cc_maj" -ge 9 ]; then "$(CS)" --tool "$$tool" --error-exitcode 1 "$$td/test_h100_longk_fp8"; fi; \
	done; \
	echo "[PASS] sanitize-moe (4 tools, 0 errors)"

bench-moe: check-headers
	@set -eu; $(call gpu-skip-check,bench-moe) \
	$(MAKE) all ARCH="$(ARCH)"; \
	td=$$(mktemp -d "$${TMPDIR:-/tmp}/amoe-bench.XXXXXX"); trap 'rm -rf "$$td"' EXIT; \
	"$(NVCC)" $(NVCC_FLAGS) $(BENCH_DIR)/bench_alien_moe.cu libalien_moe.a -o "$$td/bench_alien_moe" $(GPU_LDLIBS); \
	"$$td/bench_alien_moe"

clean:
	rm -f *.o *.o.sha256 *.so *.a .moe_plan_leaves.mir .libalien_moe.* $(MOE_ENG_STAMP) $(MOE_ENG_STAMP).*
