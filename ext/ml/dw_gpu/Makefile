CC := clang
CXX := clang++
NVCC ?= nvcc
CUDA_ROOT ?= /usr/local/cuda
ALIEN ?= ../../../build/alien
ALIEN_RUN ?= ../../../build/alien-run
CFLAGS_C11 := -std=c11 -O2 -Wall -Wextra -Werror -pedantic -ffp-contract=off
NVCC_FLAGS := -O3 -std=c++17 -ftz=false -prec-div=true -prec-sqrt=true -Xptxas=-v
CUDA_SRCS := dw_engine_core.cu dw_engine_cols.cu dw_engine_ops_filter_sort.cu \
  dw_engine_ops_join.cu dw_engine_ops_agg.cu dw_engine_ops_vec.cu \
  dw_engine_ops_ivf.cu dw_engine_ops_graph.cu dw_engine_ffi.cu dw_engine_ffi_tx.cu
CUDA_HDRS := $(wildcard *.h *.cuh)
CUDA_OBJS := $(patsubst %.cu,build/%.o,$(CUDA_SRCS))

.PHONY: all line-gate c11-check host-test aln-test aln-ffi-check lean-gate lib-cuda aln-ffi-build run-aln-ffi fault-test gate-z clean FORCE

all: line-gate c11-check host-test aln-test aln-ffi-check lean-gate

line-gate:
	@python3 -c 'import glob, sys; paths = sorted(glob.glob("*.h") + glob.glob("*.c") + glob.glob("*.cuh") + glob.glob("*.cu") + glob.glob("../../../bench/dw/gpu/*.cu") + glob.glob("../../../bench/dw/gpu/*.cuh")); bad = [(f, sum(1 for _ in open(f))) for f in paths if sum(1 for _ in open(f)) > 350]; print("[PASS] line-gate: all C/CUDA files <= 350 lines") if not bad else (print("[FAIL] line-gate:", bad), sys.exit(1))'

c11-check:
	@printf '#include "dw_arena_manifest.h"\nint dw_c11_abi_ok(const DwConfig *c, DwArenaPlan *p){return dw_compute_plan_inline(c,p);}\n' | $(CC) $(CFLAGS_C11) -I. -fsyntax-only -x c -
	@echo "[PASS] c11-check: headers clean under -std=c11 -Wall -Wextra -Werror -pedantic"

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

FORCE:

build/.nvcc_flags: FORCE
	@mkdir -p build
	@printf '%s\n' '$(CUDA_ROOT) | $(NVCC) | $(NVCC_FLAGS) | $(NVCC_PREPEND_FLAGS) | $(NVCC_APPEND_FLAGS)' > build/.nvcc_flags.tmp
	@cmp -s build/.nvcc_flags.tmp build/.nvcc_flags || mv build/.nvcc_flags.tmp build/.nvcc_flags
	@rm -f build/.nvcc_flags.tmp

build/%.o: %.cu $(CUDA_HDRS) Makefile build/.nvcc_flags
	@mkdir -p build
	$(NVCC) $(NVCC_FLAGS) -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a -I. -c "$<" -o "$@"

build/libalien_dw_gpu_cuda.a: $(CUDA_OBJS)
	rm -f "$@"
	ar rcs "$@" $(CUDA_OBJS)

lib-cuda: build/libalien_dw_gpu_cuda.a
	@echo "[PASS] built build/libalien_dw_gpu_cuda.a"

fault-test: $(CUDA_SRCS) $(CUDA_HDRS) test_dw_fault_inject.cu
	@set -e; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	for f in $(CUDA_SRCS); do \
	  $(NVCC) $(NVCC_FLAGS) -DDW_GPU_TEST_FAULT_INJECT -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a -I. -c "$$f" -o "$$TD/$${f%.cu}.o"; \
	done; \
	$(NVCC) $(NVCC_FLAGS) -DDW_GPU_TEST_FAULT_INJECT -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a -I. test_dw_fault_inject.cu "$$TD"/*.o -L$(CUDA_ROOT)/lib64 -lcudart -lcuda -lpthread -o "$$TD/test_dw_fault_inject"; \
	"$$TD/test_dw_fault_inject"

aln-ffi-build: lib-cuda
	$(ALIEN) --lib-dir ../../../lib --lib-dir . --file alien_dw_gpu.aln --out-obj build/alien_dw_gpu.o
	$(CXX) -O2 build/alien_dw_gpu.o build/libalien_dw_gpu_cuda.a \
	  -L$(CUDA_ROOT)/lib64 -Wl,-rpath,$(CUDA_ROOT)/lib64 -lcudart -lcuda -lm -lpthread -o build/alien-dw-gpu
	@echo "[PASS] linked Pure-Alien binary build/alien-dw-gpu against libalien_dw_gpu_cuda.a"

run-aln-ffi: aln-ffi-build
	./build/alien-dw-gpu
	@echo "[PASS] executed Pure-Alien binary build/alien-dw-gpu against live CUDA engine"

gate-z: lib-cuda
	$(CC) -O2 -shared -fPIC dw_gate_z_preload.c -ldl -o build/libdw_gate_z_preload.so
	$(NVCC) $(NVCC_FLAGS) -gencode arch=compute_80,code=sm_80 -gencode arch=compute_90a,code=sm_90a \
	  -I. -I$(CUDA_ROOT)/include -I$(CUDA_ROOT)/extras/CUPTI/include test_dw_gate_z.cu build/libalien_dw_gpu_cuda.a \
	  -L$(CUDA_ROOT)/lib64 -L$(CUDA_ROOT)/extras/CUPTI/lib64 -lcudart -lcuda -lcupti -ldl -lpthread -o build/test_dw_gate_z
	LD_PRELOAD=$$(pwd)/build/libdw_gate_z_preload.so ./build/test_dw_gate_z

clean:
	rm -rf build
