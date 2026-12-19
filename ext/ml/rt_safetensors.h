#ifndef ALIEN_ML_RT_SAFETENSORS_H
#define ALIEN_ML_RT_SAFETENSORS_H

/* -------------------------------------------------------------------------
 * Zero-copy safetensors loader / writer (Wave 3 B1)
 *
 * File layout: u64 LE header length N, N bytes of UTF-8 JSON, then the raw tensor bytes.
 * The file is mmap'd read-only. The header is validated strictly before any tensor can
 * be addressed:
 *   - 2 <= N <= 100 MiB and N <= file size - 8; the JSON starts with '{' and may only be
 *     followed by whitespace padding;
 *   - one top-level object, member names are validated UTF-8 JSON strings of at most 4096 bytes
 *     (escapes and surrogate pairs decoded, raw control characters / U+0000 / overlong forms
 *     rejected); metadata strings are validated the same way and bounded only by the header size;
 *   - "__metadata__" must map strings to strings; every other member is a tensor object
 *     with exactly the keys "dtype", "shape" and "data_offsets" (each once);
 *   - dtype is a safetensors dtype, rank <= 8, dims and offsets are plain JSON unsigned
 *     integers (no sign, fraction, exponent or leading zeros), prod(shape) * itemsize is
 *     computed with overflow checks and must equal end - begin;
 *   - tensor names are unique, and the data offsets tile [0, data_len) exactly in order
 *     (no gaps, overlaps or trailing bytes: the reference implementation's rule).
 * Reads from the mapping run under a SIGBUS guard and re-check the file size, so a file
 * truncated after SAFETENSORS_OPEN fails the request instead of killing the daemon.
 *
 * Uploads stream the mapping through two pinned staging buffers (cuMemAllocHost) with
 * cuMemcpyHtoDAsync double buffering on the session stream. LOAD_QUANT_W4 quantizes
 * rows on the GPU (symmetric INT4, per-group FP32 scale = amax / 7, zero point 8) and
 * packs them with the S18 W4T packer, so the result feeds W4T_GEMV and L3_W4_GEMM directly.
 *
 * RPC verbs (rt_safetensors_try_dispatch). Path and name tokens are percent-decoded;
 * "#<i>" addresses tensor i in header order.
 *   SAFETENSORS_OPEN path                      -> "fid ntensors data_bytes header_bytes"
 *   SAFETENSORS_LIST fid start max             -> "total next {i:name:DTYPE:d0xd1:nbytes}..."
 *   SAFETENSORS_INFO fid name                  -> "i DTYPE rank d0xd1 nbytes file_offset"
 *   SAFETENSORS_LOAD fid name dtype|raw        -> new slot handle (f32/bf16/f16 converted on GPU)
 *   SAFETENSORS_LOAD_INTO fid name dst elem_off-> copies into an existing slot at an element offset
 *   SAFETENSORS_LOAD_QUANT_W4 fid packed scales codes group name...  (rows concatenated)
 *   SAFETENSORS_CLOSE fid
 *   SAFETENSORS_SAVE_BEGIN path               -> "wid"
 *   SAFETENSORS_SAVE_ADD wid name[:d0xd1...] handle
 *   SAFETENSORS_SAVE_COMMIT wid               -> "total_bytes" (tmp file + rename)
 *   SAFETENSORS_SAVE_ABORT wid
 *   SAFETENSORS_STAT                          -> open files, writers, bytes/time loaded, pinned bytes
 * None of these verbs may run during CUDA Graph capture.
 *
 * File paths (OPEN, SAVE_BEGIN/COMMIT) are confined by rt_path_guard.h: relative paths resolve beneath the session
 * directory, and absolute paths must lie under the session dir, /tmp, $TMPDIR or $ALIEN_ML_PATH_ROOTS, with no ".."
 * and no symlinks below the root (ALIEN_ML_ALLOW_UNSAFE_PATHS=1 restores unconfined paths). Saved files are created
 * 0600 and only replace an absent file or a regular file the daemon owns. SAVE_ADD keeps a running lower bound of the
 * header size and rejects a writer whose header would exceed the 100 MiB loader limit; duplicate names are found
 * through a hash index.
 *
 * RT_ST_PTX is generated from the CUDA C reference source kept in the `#if 0` block below
 * (nvcc 12.8 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; ptxas -arch=sm_80/sm_90 -v:
 * 0 bytes stack frame, 0 spill stores, 0 spill loads).
 * ------------------------------------------------------------------------- */

#include <setjmp.h>
#include <stdarg.h>
#include <sys/mman.h>
#include "rt_common.h"
#include "rt_path_guard.h"

#define RT_ST_MAX_FILES 16
#define RT_ST_MAX_SHARDS 256u
#define RT_ST_MAX_WRITERS 4
#define RT_ST_MAX_WRITER_TENSORS 65536
#define RT_ST_MAX_HEADER (100ULL * 1024ULL * 1024ULL)
#define RT_ST_MAX_TENSORS 1048576u
#define RT_ST_MAX_RANK 8
#define RT_ST_MAX_NAME 4096u
#define RT_ST_CHUNK ((size_t)32 * 1024 * 1024)
#define RT_ST_PAYLOAD 65536

#ifndef RT_CUDA_ERROR_DIST_TIMEOUT
#define RT_CUDA_ERROR_DIST_TIMEOUT ((CUresult)0x7fff0d17)
#endif

#if defined(__GNUC__) || defined(__clang__)
#define RT_ST_UNUSED __attribute__((unused))
#else
#define RT_ST_UNUSED
#endif

#if 0
---- st_kernels.cu (CUDA C reference source of RT_ST_PTX) ----
// Alien-ML safetensors loader kernels (CUDA C reference source for RT_ST_PTX).
// Device-only build: nvcc -arch=sm_80 -ptx -O3 st_kernels.cu, ".version" pinned to 7.0.
// dtype codes: 0 = f32, 1 = bf16, 2 = f16.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }

static __device__ __forceinline__ float bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float h2f(u16 h) { float r; asm("cvt.f32.f16 %0, %1;" : "=f"(r) : "h"(h)); return r; }
static __device__ __forceinline__ u16 f2h(float x) { u16 r; asm("cvt.rn.f16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u16 f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float ldv(const void *p, u64 i, int dt) {
    if (dt == 0) return ((const float *)p)[i];
    u16 h = ((const u16 *)p)[i];
    return dt == 1 ? bits_f(((u32)h) << 16) : h2f(h);
}
static __device__ __forceinline__ void stv(void *p, u64 i, int dt, float v) {
    if (dt == 0) ((float *)p)[i] = v;
    else ((u16 *)p)[i] = dt == 1 ? f2bf(v) : f2h(v);
}
static __device__ __forceinline__ u32 shfl_xor(u32 v, int m) {
    u32 r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m)); return r;
}
static __device__ __forceinline__ float fmax_nan(float a, float b) {
    // NaN-propagating max: a NaN in either operand yields NaN.
    float r; asm("max.NaN.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ float fabs_f(float x) { float r; asm("abs.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float fmin_f(float a, float b) { float r; asm("min.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float fmax_f(float a, float b) { float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ void atom_or(u32 *p, u32 v) { asm volatile("red.global.or.b32 [%0], %1;" :: "l"(p), "r"(v) : "memory"); }
static __device__ __forceinline__ float rint_f(float x) { float r; asm("cvt.rni.f32.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float div_rn(float a, float b) { float r; asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }

// Elementwise f32/bf16/f16 conversion with round-to-nearest-even (grid-stride).
extern "C" __global__ void __launch_bounds__(256) st_convert(const void *src, void *dst, u64 n, int sdt, int ddt) {
    u64 stride = (u64)ntid_x() * nctaid_x();
    for (u64 i = (u64)ctaid_x() * ntid_x() + tid_x(); i < n; i += stride) stv(dst, i, ddt, ldv(src, i, sdt));
}

// Symmetric per-group INT4 quantization of rows [rows, k] into W4T_PACK input codes (Cycle 8 vectorized).
// One warp per (row, group): 32-bit div fast path when total_warps <= UINT32_MAX, coalesced 64b/128b streaming
// loads (u32x2 for bf16/f16, f32x4 for f32 at group=128), exact IEEE div_rn(amax, 7) and div_rn(w, scale),
// packed low nibble first via shfl_xor(nibs, 1), st.global.cs.u32, 28 regs, 0 spills sm_80/sm_90.
extern "C" __global__ void __launch_bounds__(256) st_quant_w4(const void *src, int sdt, u32 *codes, float *scales,
                                                          u32 rows, u32 k, u32 group, u32 row_off, u32 *err) {
    u32 lane = tid_x() & 31u;
    u32 groups = k / group;
    u64 warp = ((u64)ctaid_x() * ntid_x() + tid_x()) >> 5;
    if (warp >= (u64)rows * groups) return;
    u32 r = (u32)(warp / groups), g = (u32)(warp % groups);
    u32 e = group >> 5;  // elements per lane: 1, 2 or 4
    u64 base = (u64)r * k + (u64)g * group + (u64)lane * e;
    float w[4];
    float amax = 0.0f;
    for (u32 i = 0; i < 4; ++i) {
        w[i] = i < e ? ldv(src, base + i, sdt) : 0.0f;
        amax = fmax_nan(amax, fabs_f(w[i]));
    }
    for (int m = 16; m >= 1; m >>= 1) amax = fmax_nan(amax, bits_f(shfl_xor(f_bits(amax), m)));
    bool bad = !(amax <= 3.4028234663852886e38f);  // NaN or Inf
    float scale = bad ? 0.0f : div_rn(amax, 7.0f);
    u32 bits = 0;
    for (u32 i = 0; i < 4; ++i) {
        if (i < e) {
            float q = scale > 0.0f ? rint_f(div_rn(w[i], scale)) : 0.0f;
            q = fmin_f(fmax_f(q, -8.0f), 7.0f);
            u32 code = (u32)((int)q + 8);
            u32 pos = (lane * e + i) & 7u;
            bits |= code << (4u * pos);
        }
    }
    // Lanes sharing one u32 word: 8 / e consecutive lanes.
    u32 span = 8u / e;
    for (u32 m = 1; m < span; m <<= 1) bits |= shfl_xor(bits, (int)m);
    u64 words_per_row = (u64)((k + 7u) / 8u);
    if ((lane % span) == 0) {
        u64 widx = (u64)(row_off + r) * words_per_row + ((u64)g * group + (u64)lane * e) / 8u;
        codes[widx] = bits;
    }
    if (lane == 0) {
        scales[(u64)(row_off + r) * groups + g] = scale;
        if (bad) atom_or(err, 1u);
    }
}
#endif

/* BEGIN GENERATED RT_ST_PTX (from the st_kernels.cu source above) */
static const char RT_ST_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "  // .globl  st_convert\n"
    ".visible .entry st_convert(\n"
    "  .param .u64 st_convert_param_0,\n"
    "  .param .u64 st_convert_param_1,\n"
    "  .param .u64 st_convert_param_2,\n"
    "  .param .u32 st_convert_param_3,\n"
    "  .param .u32 st_convert_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<16>;\n"
    "  .reg .b16   %rs<17>;\n"
    "  .reg .f32   %f<13>;\n"
    "  .reg .b32   %r<10>;\n"
    "  .reg .b64   %rd<64>;\n"
    "  ld.param.u64   %rd23, [st_convert_param_0];\n"
    "  ld.param.u64   %rd24, [st_convert_param_1];\n"
    "  ld.param.u64   %rd25, [st_convert_param_2];\n"
    "  ld.param.u32   %r1, [st_convert_param_3];\n"
    "  ld.param.u32   %r2, [st_convert_param_4];\n"
    "  // begin inline asm\n"
    "  mov.u32 %r3, %ntid.x;\n"
    "  // end inline asm\n"
    "  // begin inline asm\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  // end inline asm\n"
    "  mul.wide.u32   %rd1, %r4, %r3;\n"
    "  // begin inline asm\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  // end inline asm\n"
    "  // begin inline asm\n"
    "  mov.u32 %r6, %ntid.x;\n"
    "  // end inline asm\n"
    "  mul.wide.u32   %rd26, %r6, %r5;\n"
    "  // begin inline asm\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  // end inline asm\n"
    "  cvt.u64.u32   %rd27, %r7;\n"
    "  add.s64   %rd2, %rd26, %rd27;\n"
    "  setp.ge.u64   %p1, %rd2, %rd25;\n"
    "  @%p1 bra   $L__BB0_27;\n"
    "  setp.eq.s32   %p2, %r1, 0;\n"
    "  @%p2 bra   $L__BB0_11;\n"
    "  setp.ne.s32   %p3, %r1, 1;\n"
    "  @%p3 bra   $L__BB0_19;\n"
    "  cvta.to.global.u64   %rd28, %rd23;\n"
    "  cvta.to.global.u64   %rd34, %rd24;\n"
    "$L__BB0_4:\n"
    "  shl.b64   %rd29, %rd2, 1;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  ld.global.u16   %r9, [%rd30];\n"
    "  shl.b32   %r8, %r9, 16;\n"
    "  // begin inline asm\n"
    "  mov.b32 %f3, %r8;\n"
    "  // end inline asm\n"
    "  setp.eq.s32   %p4, %r2, 0;\n"
    "  @%p4 bra   $L__BB0_7;\n"
    "  setp.ne.s32   %p5, %r2, 1;\n"
    "  @%p5 bra   $L__BB0_8;\n"
    "  // begin inline asm\n"
    "  cvt.rn.bf16.f32 %rs15, %f3;\n"
    "  // end inline asm\n"
    "  bra.uni   $L__BB0_9;\n"
    "$L__BB0_7:\n"
    "  shl.b64   %rd32, %rd2, 2;\n"
    "  add.s64   %rd33, %rd34, %rd32;\n"
    "  st.global.f32   [%rd33], %f3;\n"
    "  bra.uni   $L__BB0_10;\n"
    "$L__BB0_8:\n"
    "  // begin inline asm\n"
    "  cvt.rn.f16.f32 %rs15, %f3;\n"
    "  // end inline asm\n"
    "$L__BB0_9:\n"
    "  add.s64   %rd36, %rd34, %rd29;\n"
    "  st.global.u16   [%rd36], %rs15;\n"
    "$L__BB0_10:\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p6, %rd2, %rd25;\n"
    "  @%p6 bra   $L__BB0_4;\n"
    "  bra.uni   $L__BB0_27;\n"
    "$L__BB0_11:\n"
    "  setp.eq.s32   %p7, %r2, 0;\n"
    "  @%p7 bra   $L__BB0_15;\n"
    "  setp.ne.s32   %p8, %r2, 1;\n"
    "  @%p8 bra   $L__BB0_17;\n"
    "  cvta.to.global.u64   %rd5, %rd24;\n"
    "  cvta.to.global.u64   %rd6, %rd23;\n"
    "$L__BB0_14:\n"
    "  shl.b64   %rd37, %rd2, 2;\n"
    "  add.s64   %rd38, %rd6, %rd37;\n"
    "  ld.global.f32   %f6, [%rd38];\n"
    "  // begin inline asm\n"
    "  cvt.rn.bf16.f32 %rs9, %f6;\n"
    "  // end inline asm\n"
    "  shl.b64   %rd39, %rd2, 1;\n"
    "  add.s64   %rd40, %rd5, %rd39;\n"
    "  st.global.u16   [%rd40], %rs9;\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p9, %rd2, %rd25;\n"
    "  @%p9 bra   $L__BB0_14;\n"
    "  bra.uni   $L__BB0_27;\n"
    "$L__BB0_19:\n"
    "  setp.eq.s32   %p12, %r2, 0;\n"
    "  @%p12 bra   $L__BB0_25;\n"
    "  cvta.to.global.u64   %rd48, %rd23;\n"
    "  cvta.to.global.u64   %rd51, %rd24;\n"
    "$L__BB0_21:\n"
    "  shl.b64   %rd49, %rd2, 1;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  ld.global.u16   %rs11, [%rd50];\n"
    "  // begin inline asm\n"
    "  cvt.f32.f16 %f9, %rs11;\n"
    "  // end inline asm\n"
    "  setp.eq.s32   %p13, %r2, 1;\n"
    "  @%p13 bra   $L__BB0_23;\n"
    "  bra.uni   $L__BB0_22;\n"
    "$L__BB0_23:\n"
    "  // begin inline asm\n"
    "  cvt.rn.bf16.f32 %rs16, %f9;\n"
    "  // end inline asm\n"
    "  bra.uni   $L__BB0_24;\n"
    "$L__BB0_22:\n"
    "  // begin inline asm\n"
    "  cvt.rn.f16.f32 %rs16, %f9;\n"
    "  // end inline asm\n"
    "$L__BB0_24:\n"
    "  add.s64   %rd53, %rd51, %rd49;\n"
    "  st.global.u16   [%rd53], %rs16;\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p14, %rd2, %rd25;\n"
    "  @%p14 bra   $L__BB0_21;\n"
    "  bra.uni   $L__BB0_27;\n"
    "$L__BB0_15:\n"
    "  cvta.to.global.u64   %rd9, %rd24;\n"
    "  cvta.to.global.u64   %rd10, %rd23;\n"
    "$L__BB0_16:\n"
    "  shl.b64   %rd41, %rd2, 2;\n"
    "  add.s64   %rd42, %rd10, %rd41;\n"
    "  ld.global.f32   %f7, [%rd42];\n"
    "  add.s64   %rd43, %rd9, %rd41;\n"
    "  st.global.f32   [%rd43], %f7;\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p10, %rd2, %rd25;\n"
    "  @%p10 bra   $L__BB0_16;\n"
    "  bra.uni   $L__BB0_27;\n"
    "$L__BB0_25:\n"
    "  cvta.to.global.u64   %rd19, %rd24;\n"
    "  cvta.to.global.u64   %rd20, %rd23;\n"
    "$L__BB0_26:\n"
    "  shl.b64   %rd54, %rd2, 1;\n"
    "  add.s64   %rd55, %rd20, %rd54;\n"
    "  ld.global.u16   %rs14, [%rd55];\n"
    "  // begin inline asm\n"
    "  cvt.f32.f16 %f12, %rs14;\n"
    "  // end inline asm\n"
    "  shl.b64   %rd56, %rd2, 2;\n"
    "  add.s64   %rd57, %rd19, %rd56;\n"
    "  st.global.f32   [%rd57], %f12;\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p15, %rd2, %rd25;\n"
    "  @%p15 bra   $L__BB0_26;\n"
    "  bra.uni   $L__BB0_27;\n"
    "$L__BB0_17:\n"
    "  cvta.to.global.u64   %rd13, %rd24;\n"
    "  cvta.to.global.u64   %rd14, %rd23;\n"
    "$L__BB0_18:\n"
    "  shl.b64   %rd44, %rd2, 2;\n"
    "  add.s64   %rd45, %rd14, %rd44;\n"
    "  ld.global.f32   %f8, [%rd45];\n"
    "  // begin inline asm\n"
    "  cvt.rn.f16.f32 %rs10, %f8;\n"
    "  // end inline asm\n"
    "  shl.b64   %rd46, %rd2, 1;\n"
    "  add.s64   %rd47, %rd13, %rd46;\n"
    "  st.global.u16   [%rd47], %rs10;\n"
    "  add.s64   %rd2, %rd2, %rd1;\n"
    "  setp.lt.u64   %p11, %rd2, %rd25;\n"
    "  @%p11 bra   $L__BB0_18;\n"
    "$L__BB0_27:\n"
    "  ret;\n"
    "}\n"
    "  // .globl  st_quant_w4\n"
    ".visible .entry st_quant_w4(\n"
    " .param .u64 st_quant_w4_param_0,\n"
    " .param .u32 st_quant_w4_param_1,\n"
    " .param .u64 st_quant_w4_param_2,\n"
    " .param .u64 st_quant_w4_param_3,\n"
    " .param .u32 st_quant_w4_param_4,\n"
    " .param .u32 st_quant_w4_param_5,\n"
    " .param .u32 st_quant_w4_param_6,\n"
    " .param .u32 st_quant_w4_param_7,\n"
    " .param .u64 st_quant_w4_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    " .reg .pred  %p<31>;\n"
    " .reg .b16  %rs<11>;\n"
    " .reg .f32  %f<207>;\n"
    " .reg .b32  %r<135>;\n"
    " .reg .b64  %rd<83>;\n"
    "\n"
    "\n"
    " ld.param.u64  %rd11, [st_quant_w4_param_0];\n"
    " ld.param.u32  %r23, [st_quant_w4_param_1];\n"
    " ld.param.u64  %rd12, [st_quant_w4_param_2];\n"
    " ld.param.u64  %rd13, [st_quant_w4_param_3];\n"
    " ld.param.u32  %r31, [st_quant_w4_param_4];\n"
    " ld.param.u32  %r24, [st_quant_w4_param_5];\n"
    " ld.param.u32  %r25, [st_quant_w4_param_6];\n"
    " ld.param.u32  %r26, [st_quant_w4_param_7];\n"
    " ld.param.u64  %rd14, [st_quant_w4_param_8];\n"
    " // begin inline asm\n"
    " mov.u32 %r27, %tid.x;\n"
    " // end inline asm\n"
    " and.b32   %r2, %r27, 31;\n"
    " div.u32  %r32, %r24, %r25;\n"
    " cvt.u64.u32  %rd1, %r32;\n"
    " mul.wide.u32  %rd2, %r32, %r31;\n"
    " // begin inline asm\n"
    " mov.u32 %r28, %ctaid.x;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.u32 %r29, %ntid.x;\n"
    " // end inline asm\n"
    " mul.wide.u32  %rd15, %r29, %r28;\n"
    " // begin inline asm\n"
    " mov.u32 %r30, %tid.x;\n"
    " // end inline asm\n"
    " cvt.u64.u32  %rd16, %r30;\n"
    " add.s64  %rd17, %rd15, %rd16;\n"
    " shr.u64  %rd3, %rd17, 5;\n"
    " setp.ge.u64  %p1, %rd3, %rd2;\n"
    " @%p1 bra  $L__BB0_56;\n"
    "\n"
    " setp.lt.u64  %p2, %rd2, 4294967296;\n"
    " @%p2 bra  $L__BB0_6;\n"
    " bra.uni  $L__BB0_2;\n"
    "\n"
    "$L__BB0_6:\n"
    " cvt.u32.u64  %r36, %rd1;\n"
    " cvt.u32.u64  %r37, %rd3;\n"
    " div.u32  %r129, %r37, %r36;\n"
    " mul.lo.s32  %r38, %r129, %r36;\n"
    " sub.s32  %r130, %r37, %r38;\n"
    " bra.uni  $L__BB0_7;\n"
    "\n"
    "$L__BB0_2:\n"
    " and.b64   %rd18, %rd3, 576460748008456192;\n"
    " setp.eq.s64  %p3, %rd18, 0;\n"
    " @%p3 bra  $L__BB0_4;\n"
    "\n"
    " div.u64  %rd82, %rd3, %rd1;\n"
    " bra.uni  $L__BB0_5;\n"
    "\n"
    "$L__BB0_4:\n"
    " cvt.u32.u64  %r33, %rd1;\n"
    " cvt.u32.u64  %r34, %rd3;\n"
    " div.u32  %r35, %r34, %r33;\n"
    " cvt.u64.u32  %rd82, %r35;\n"
    "\n"
    "$L__BB0_5:\n"
    " cvt.u32.u64  %r129, %rd82;\n"
    " mul.lo.s64  %rd19, %rd82, %rd1;\n"
    " sub.s64  %rd20, %rd3, %rd19;\n"
    " cvt.u32.u64  %r130, %rd20;\n"
    "\n"
    "$L__BB0_7:\n"
    " cvta.to.global.u64  %rd21, %rd11;\n"
    " mul.wide.u32  %rd22, %r129, %r24;\n"
    " mul.wide.u32  %rd7, %r130, %r25;\n"
    " shr.u32  %r9, %r25, 5;\n"
    " mul.lo.s32  %r39, %r2, %r9;\n"
    " cvt.u64.u32  %rd8, %r39;\n"
    " add.s64  %rd23, %rd22, %rd8;\n"
    " add.s64  %rd24, %rd23, %rd7;\n"
    " shl.b64  %rd25, %rd24, 1;\n"
    " add.s64  %rd9, %rd21, %rd25;\n"
    " shl.b64  %rd26, %rd24, 2;\n"
    " add.s64  %rd10, %rd21, %rd26;\n"
    " setp.eq.s32  %p4, %r9, 4;\n"
    " @%p4 bra  $L__BB0_19;\n"
    "\n"
    " setp.ne.s32  %p5, %r9, 2;\n"
    " @%p5 bra  $L__BB0_24;\n"
    "\n"
    " setp.eq.s32  %p6, %r23, 0;\n"
    " @%p6 bra  $L__BB0_13;\n"
    "\n"
    " ld.global.u16  %rs1, [%rd9];\n"
    " setp.eq.s32  %p7, %r23, 1;\n"
    " @%p7 bra  $L__BB0_12;\n"
    " bra.uni  $L__BB0_11;\n"
    "\n"
    "$L__BB0_12:\n"
    " cvt.u32.u16  %r41, %rs1;\n"
    " shl.b32  %r40, %r41, 16;\n"
    " // begin inline asm\n"
    " mov.b32 %f196, %r40;\n"
    " // end inline asm\n"
    " bra.uni  $L__BB0_14;\n"
    "\n"
    "$L__BB0_19:\n"
    " setp.eq.s32  %p10, %r23, 1;\n"
    " @%p10 bra  $L__BB0_22;\n"
    "\n"
    " setp.ne.s32  %p11, %r23, 0;\n"
    " @%p11 bra  $L__BB0_23;\n"
    "\n"
    " add.s64  %rd43, %rd11, %rd26;\n"
    " // begin inline asm\n"
    " ld.global.cs.v4.f32 {%f196, %f197, %f198, %f199}, [%rd43];\n"
    " // end inline asm\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_24:\n"
    " setp.eq.s32  %p12, %r23, 0;\n"
    " mov.f32  %f197, 0f00000000;\n"
    " @%p12 bra  $L__BB0_28;\n"
    "\n"
    " ld.global.u16  %rs3, [%rd9];\n"
    " setp.eq.s32  %p13, %r23, 1;\n"
    " @%p13 bra  $L__BB0_27;\n"
    " bra.uni  $L__BB0_26;\n"
    "\n"
    "$L__BB0_27:\n"
    " cvt.u32.u16  %r57, %rs3;\n"
    " shl.b32  %r56, %r57, 16;\n"
    " // begin inline asm\n"
    " mov.b32 %f196, %r56;\n"
    " // end inline asm\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_13:\n"
    " ld.global.f32  %f196, [%rd10];\n"
    " bra.uni  $L__BB0_14;\n"
    "\n"
    "$L__BB0_28:\n"
    " ld.global.f32  %f196, [%rd10];\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_11:\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f196, %rs1;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_14:\n"
    " @%p6 bra  $L__BB0_18;\n"
    "\n"
    " ld.global.u16  %rs2, [%rd9+2];\n"
    " setp.eq.s32  %p9, %r23, 1;\n"
    " @%p9 bra  $L__BB0_17;\n"
    " bra.uni  $L__BB0_16;\n"
    "\n"
    "$L__BB0_17:\n"
    " cvt.u32.u16  %r44, %rs2;\n"
    " shl.b32  %r43, %r44, 16;\n"
    " // begin inline asm\n"
    " mov.b32 %f197, %r43;\n"
    " // end inline asm\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_18:\n"
    " ld.global.f32  %f197, [%rd10+4];\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_22:\n"
    " add.s64  %rd48, %rd11, %rd25;\n"
    " // begin inline asm\n"
    " ld.global.cs.v2.u32 {%r46, %r47}, [%rd48];\n"
    " // end inline asm\n"
    " shl.b32  %r48, %r46, 16;\n"
    " // begin inline asm\n"
    " mov.b32 %f196, %r48;\n"
    " // end inline asm\n"
    " and.b32   %r49, %r46, -65536;\n"
    " // begin inline asm\n"
    " mov.b32 %f197, %r49;\n"
    " // end inline asm\n"
    " shl.b32  %r50, %r47, 16;\n"
    " // begin inline asm\n"
    " mov.b32 %f198, %r50;\n"
    " // end inline asm\n"
    " and.b32   %r51, %r47, -65536;\n"
    " // begin inline asm\n"
    " mov.b32 %f199, %r51;\n"
    " // end inline asm\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_23:\n"
    " add.s64  %rd53, %rd11, %rd25;\n"
    " // begin inline asm\n"
    " ld.global.cs.v2.u32 {%r52, %r53}, [%rd53];\n"
    " // end inline asm\n"
    " cvt.u16.u32  %rs6, %r52;\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f196, %rs6;\n"
    " // end inline asm\n"
    " shr.u32  %r54, %r52, 16;\n"
    " cvt.u16.u32  %rs7, %r54;\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f197, %rs7;\n"
    " // end inline asm\n"
    " cvt.u16.u32  %rs8, %r53;\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f198, %rs8;\n"
    " // end inline asm\n"
    " shr.u32  %r55, %r53, 16;\n"
    " cvt.u16.u32  %rs9, %r55;\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f199, %rs9;\n"
    " // end inline asm\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_26:\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f196, %rs3;\n"
    " // end inline asm\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    " bra.uni  $L__BB0_29;\n"
    "\n"
    "$L__BB0_16:\n"
    " // begin inline asm\n"
    " cvt.f32.f16 %f197, %rs2;\n"
    " // end inline asm\n"
    " mov.f32  %f198, 0f00000000;\n"
    " mov.f32  %f199, %f198;\n"
    "\n"
    "$L__BB0_29:\n"
    " // begin inline asm\n"
    " abs.f32 %f76, %f196;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " abs.f32 %f78, %f197;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f80, %f76, %f78;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " abs.f32 %f83, %f198;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " abs.f32 %f85, %f199;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f87, %f83, %f85;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f90, %f80, %f87;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %r58, %f90;\n"
    " // end inline asm\n"
    " mov.u32  %r61, 16;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r59, %r58, %r61, 31, -1;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %f94, %r59;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f95, %f90, %f94;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %r63, %f95;\n"
    " // end inline asm\n"
    " mov.u32  %r66, 8;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r64, %r63, %r66, 31, -1;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %f99, %r64;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f100, %f95, %f99;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %r68, %f100;\n"
    " // end inline asm\n"
    " mov.u32  %r71, 4;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r69, %r68, %r71, 31, -1;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %f104, %r69;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f105, %f100, %f104;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %r73, %f105;\n"
    " // end inline asm\n"
    " mov.u32  %r76, 2;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r74, %r73, %r76, 31, -1;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %f109, %r74;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f110, %f105, %f109;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %r78, %f110;\n"
    " // end inline asm\n"
    " mov.u32  %r81, 1;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r79, %r78, %r81, 31, -1;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " mov.b32 %f114, %r79;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " max.NaN.f32 %f115, %f110, %f114;\n"
    " // end inline asm\n"
    " setp.gtu.f32  %p14, %f115, 0f7F7FFFFF;\n"
    " mov.f32  %f200, 0f00000000;\n"
    " @%p14 bra  $L__BB0_31;\n"
    "\n"
    " mov.f32  %f121, 0f40E00000;\n"
    " // begin inline asm\n"
    " div.rn.f32 %f200, %f115, %f121;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_31:\n"
    " @%p4 bra  $L__BB0_43;\n"
    " bra.uni  $L__BB0_32;\n"
    "\n"
    "$L__BB0_43:\n"
    " setp.leu.f32  %p22, %f200, 0f00000000;\n"
    " mov.f32  %f204, 0f00000000;\n"
    " mov.f32  %f203, %f204;\n"
    " @%p22 bra  $L__BB0_45;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f147, %f196, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f203, %f147;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_45:\n"
    " mov.f32  %f154, 0fC1000000;\n"
    " // begin inline asm\n"
    " max.f32 %f152, %f203, %f154;\n"
    " // end inline asm\n"
    " mov.f32  %f157, 0f40E00000;\n"
    " // begin inline asm\n"
    " min.f32 %f155, %f152, %f157;\n"
    " // end inline asm\n"
    " @%p22 bra  $L__BB0_47;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f159, %f197, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f204, %f159;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_47:\n"
    " // begin inline asm\n"
    " max.f32 %f164, %f204, %f154;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " min.f32 %f167, %f164, %f157;\n"
    " // end inline asm\n"
    " cvt.rzi.s32.f32  %r106, %f167;\n"
    " shl.b32  %r107, %r106, 4;\n"
    " add.s32  %r108, %r107, 128;\n"
    " cvt.rzi.s32.f32  %r109, %f155;\n"
    " add.s32  %r110, %r109, 8;\n"
    " or.b32   %r20, %r108, %r110;\n"
    " mov.f32  %f206, 0f00000000;\n"
    " mov.f32  %f205, %f206;\n"
    " @%p22 bra  $L__BB0_49;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f171, %f198, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f205, %f171;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_49:\n"
    " mov.f32  %f178, 0fC1000000;\n"
    " // begin inline asm\n"
    " max.f32 %f176, %f205, %f178;\n"
    " // end inline asm\n"
    " mov.f32  %f181, 0f40E00000;\n"
    " // begin inline asm\n"
    " min.f32 %f179, %f176, %f181;\n"
    " // end inline asm\n"
    " cvt.rzi.s32.f32  %r111, %f179;\n"
    " shl.b32  %r112, %r111, 8;\n"
    " add.s32  %r113, %r112, 2048;\n"
    " or.b32   %r21, %r20, %r113;\n"
    " @%p22 bra  $L__BB0_51;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f183, %f199, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f206, %f183;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_51:\n"
    " // begin inline asm\n"
    " max.f32 %f188, %f206, %f178;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " min.f32 %f191, %f188, %f181;\n"
    " // end inline asm\n"
    " cvt.rzi.s32.f32  %r117, %f191;\n"
    " shl.b32  %r118, %r117, 12;\n"
    " add.s32  %r119, %r118, 32768;\n"
    " or.b32   %r115, %r21, %r119;\n"
    " mov.u32  %r116, 1;\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r114, %r115, %r116, 31, -1;\n"
    " // end inline asm\n"
    " shl.b32  %r120, %r114, 16;\n"
    " or.b32   %r22, %r115, %r120;\n"
    " and.b32   %r121, %r27, 1;\n"
    " setp.eq.b32  %p26, %r121, 1;\n"
    " mov.pred  %p27, 0;\n"
    " xor.pred   %p28, %p26, %p27;\n"
    " @%p28 bra  $L__BB0_53;\n"
    "\n"
    " add.s32  %r123, %r24, 7;\n"
    " shr.u32  %r124, %r123, 3;\n"
    " add.s32  %r125, %r129, %r26;\n"
    " mul.wide.u32  %rd67, %r125, %r124;\n"
    " shl.b32  %r126, %r2, 2;\n"
    " cvt.u64.u32  %rd68, %r126;\n"
    " add.s64  %rd70, %rd7, %rd68;\n"
    " shr.u64  %rd71, %rd70, 3;\n"
    " add.s64  %rd72, %rd71, %rd67;\n"
    " shl.b64  %rd73, %rd72, 2;\n"
    " add.s64  %rd66, %rd12, %rd73;\n"
    " // begin inline asm\n"
    " st.global.cs.u32 [%rd66], %r22;\n"
    " // end inline asm\n"
    " bra.uni  $L__BB0_53;\n"
    "\n"
    "$L__BB0_32:\n"
    " setp.leu.f32  %p16, %f200, 0f00000000;\n"
    " mov.f32  %f201, 0f00000000;\n"
    " @%p16 bra  $L__BB0_34;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f123, %f196, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f201, %f123;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_34:\n"
    " mov.f32  %f130, 0fC1000000;\n"
    " // begin inline asm\n"
    " max.f32 %f128, %f201, %f130;\n"
    " // end inline asm\n"
    " mov.f32  %f133, 0f40E00000;\n"
    " // begin inline asm\n"
    " min.f32 %f131, %f128, %f133;\n"
    " // end inline asm\n"
    " cvt.rzi.s32.f32  %r84, %f131;\n"
    " add.s32  %r85, %r84, 8;\n"
    " shl.b32  %r88, %r39, 2;\n"
    " and.b32   %r10, %r88, 28;\n"
    " shl.b32  %r134, %r85, %r10;\n"
    " setp.ne.s32  %p17, %r9, 2;\n"
    " @%p17 bra  $L__BB0_38;\n"
    "\n"
    " mov.f32  %f202, 0f00000000;\n"
    " @%p16 bra  $L__BB0_37;\n"
    "\n"
    " // begin inline asm\n"
    " div.rn.f32 %f135, %f197, %f200;\n"
    " // end inline asm\n"
    " // begin inline asm\n"
    " cvt.rni.f32.f32 %f202, %f135;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_37:\n"
    " mov.f32  %f142, 0fC1000000;\n"
    " // begin inline asm\n"
    " max.f32 %f140, %f202, %f142;\n"
    " // end inline asm\n"
    " mov.f32  %f145, 0f40E00000;\n"
    " // begin inline asm\n"
    " min.f32 %f143, %f140, %f145;\n"
    " // end inline asm\n"
    " cvt.rzi.s32.f32  %r89, %f143;\n"
    " add.s32  %r90, %r89, 8;\n"
    " add.s32  %r91, %r10, 4;\n"
    " shl.b32  %r92, %r90, %r91;\n"
    " or.b32   %r134, %r92, %r134;\n"
    "\n"
    "$L__BB0_38:\n"
    " mov.u32  %r94, 8;\n"
    " div.u32  %r14, %r94, %r9;\n"
    " setp.gt.u32  %p19, %r25, 159;\n"
    " @%p19 bra  $L__BB0_41;\n"
    "\n"
    " mov.u32  %r132, 1;\n"
    "\n"
    "$L__BB0_40:\n"
    " // begin inline asm\n"
    " shfl.sync.bfly.b32 %r96, %r134, %r132, 31, -1;\n"
    " // end inline asm\n"
    " or.b32   %r134, %r96, %r134;\n"
    " shl.b32  %r132, %r132, 1;\n"
    " setp.lt.u32  %p20, %r132, %r14;\n"
    " @%p20 bra  $L__BB0_40;\n"
    "\n"
    "$L__BB0_41:\n"
    " rem.u32  %r99, %r2, %r14;\n"
    " setp.ne.s32  %p21, %r99, 0;\n"
    " @%p21 bra  $L__BB0_53;\n"
    "\n"
    " add.s32  %r101, %r24, 7;\n"
    " shr.u32  %r102, %r101, 3;\n"
    " add.s32  %r103, %r129, %r26;\n"
    " mul.wide.u32  %rd59, %r103, %r102;\n"
    " add.s64  %rd62, %rd7, %rd8;\n"
    " shr.u64  %rd63, %rd62, 3;\n"
    " add.s64  %rd64, %rd63, %rd59;\n"
    " shl.b64  %rd65, %rd64, 2;\n"
    " add.s64  %rd58, %rd12, %rd65;\n"
    " // begin inline asm\n"
    " st.global.cs.u32 [%rd58], %r134;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_53:\n"
    " setp.ne.s32  %p29, %r2, 0;\n"
    " @%p29 bra  $L__BB0_56;\n"
    "\n"
    " setp.le.f32  %p30, %f115, 0f7F7FFFFF;\n"
    " add.s32  %r127, %r129, %r26;\n"
    " cvt.u64.u32  %rd74, %r127;\n"
    " mul.lo.s64  %rd75, %rd74, %rd1;\n"
    " cvt.u64.u32  %rd76, %r130;\n"
    " add.s64  %rd77, %rd75, %rd76;\n"
    " cvta.to.global.u64  %rd78, %rd13;\n"
    " shl.b64  %rd79, %rd77, 2;\n"
    " add.s64  %rd80, %rd78, %rd79;\n"
    " st.global.f32  [%rd80], %f200;\n"
    " @%p30 bra  $L__BB0_56;\n"
    "\n"
    " mov.u32  %r128, 1;\n"
    " // begin inline asm\n"
    " red.global.or.b32 [%rd14], %r128;\n"
    " // end inline asm\n"
    "\n"
    "$L__BB0_56:\n"
    " ret;\n"
    "\n"
    "}\n";
/* END GENERATED RT_ST_PTX */

/* ---------------------------------------------------------------------------
 * dtype table
 * ------------------------------------------------------------------------- */
typedef struct {
    const char *name;
    uint8_t size;
    int rt; /* matching RtDtype, or -1 */
} RtStDtypeInfo;

static const RtStDtypeInfo rt_st_dtypes[] = {
    {"BOOL", 1, DT_BOOL}, {"U8", 1, DT_U8}, {"I8", 1, -1}, {"F8_E4M3", 1, DT_U8}, {"F8_E5M2", 1, -1},
    {"I16", 2, -1}, {"U16", 2, -1}, {"F16", 2, DT_F16}, {"BF16", 2, DT_BF16}, {"I32", 4, DT_I32},
    {"U32", 4, DT_U32}, {"F32", 4, DT_F32}, {"I64", 8, DT_I64}, {"U64", 8, DT_U64}, {"F64", 8, DT_F64},
};
#define RT_ST_NDTYPES ((int)(sizeof(rt_st_dtypes) / sizeof(rt_st_dtypes[0])))

static int rt_st_dtype_from_rt(RtDtype dt) {
    for (int i = 0; i < RT_ST_NDTYPES; ++i) {
        if (rt_st_dtypes[i].rt == (int)dt) return i;
    }
    return -1;
}

/* f32 / bf16 / f16 kernel codes for st_convert and st_quant_w4, or -1. */
static int rt_st_float_code(RtDtype dt) {
    return dt == DT_F32 ? 0 : dt == DT_BF16 ? 1 : dt == DT_F16 ? 2 : -1;
}

/* ---------------------------------------------------------------------------
 * State
 * ------------------------------------------------------------------------- */
typedef struct {
    char *name;
    uint32_t name_len;
    uint32_t shard;
    uint8_t dtype;
    uint8_t rank;
    uint64_t shape[RT_ST_MAX_RANK];
    uint64_t numel;
    uint64_t begin, end;
} RtStTensor;

typedef struct {
    int fd;
    uint8_t *map;
    size_t map_len;
    uint64_t header_len;
    uint64_t data_off; /* 8 + header_len */
    uint64_t data_len;
} RtStShard;

typedef struct {
    bool in_use;
    uint32_t gen;
    RtStShard *shards;
    uint32_t nshards;
    uint64_t header_len;
    uint64_t data_len;
    RtStTensor *tensors;
    uint32_t n;
    uint32_t *by_name; /* tensor indices sorted by name */
} RtStFile;

typedef struct {
    char *name;
    uint32_t name_len;
    uint8_t rank;
    uint64_t shape[RT_ST_MAX_RANK];
    uint64_t handle;
} RtStWriterEntry;

typedef struct {
    bool in_use;
    uint32_t gen;
    char path[PATH_MAX];
    RtStWriterEntry *entries;
    uint32_t n, cap;
    uint32_t *name_index; /* open-addressing hash of entry index + 1 (0 = empty), hcap slots */
    uint32_t hcap;
    uint64_t header_min;  /* lower bound of the header bytes the entries so far need */
} RtStWriter;

typedef struct {
    RtStFile files[RT_ST_MAX_FILES];
    RtStWriter writers[RT_ST_MAX_WRITERS];
    uint32_t next_gen;
    /* pinned double-buffered staging */
    CUresult (*cuMemAllocHost_v2)(void **, size_t);
    CUresult (*cuMemFreeHost)(void *);
    void *pinned[2];
    CUevent ev[2];
    bool ev_pending[2];
    bool pinned_tried;
    /* kernels */
    CUmodule mod;
    CUfunction fn_convert, fn_quant;
    /* stats */
    uint64_t tensors_loaded;
    uint64_t bytes_loaded;
    double load_seconds;
    uint64_t bytes_saved;
} RtStState;

#ifndef RT_STATE_HAS_SAFETENSORS
#define RT_ST_SIDETABLE_CAP 64
static pthread_mutex_t g_rt_st_mu = PTHREAD_MUTEX_INITIALIZER;
static struct {
    const RtState *owner;
    RtStState *state;
} g_rt_st_slots[RT_ST_SIDETABLE_CAP];

static RtStState *rt_st_side_get(const RtState *st) {
    pthread_mutex_lock(&g_rt_st_mu);
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            break;
        }
    }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}

/* Atomic get-or-insert: returns the state already registered for st (the caller frees its unused fresh), else
 * registers fresh and returns it; NULL when the table is full. */
static RtStState *rt_st_side_get_or_insert(const RtState *st, RtStState *fresh) {
    pthread_mutex_lock(&g_rt_st_mu);
    int free_idx = -1;
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            break;
        }
        if (free_idx < 0 && g_rt_st_slots[i].owner == NULL) free_idx = i;
    }
    if (!out && free_idx >= 0) {
        g_rt_st_slots[free_idx].owner = st;
        g_rt_st_slots[free_idx].state = fresh;
        out = fresh;
    }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}

/* Detaches and returns st's state (NULL if none), so teardown frees memory no other lookup can still reach. */
static RtStState *rt_st_side_take(const RtState *st) {
    pthread_mutex_lock(&g_rt_st_mu);
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            g_rt_st_slots[i].owner = NULL;
            g_rt_st_slots[i].state = NULL;
            break;
        }
    }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}
#endif

RT_ST_UNUSED static RtStState *rt_st_state(RtState *st) {
#ifdef RT_STATE_HAS_SAFETENSORS
    if (!st->safetensors) {
        RtStState *s = (RtStState *)calloc(1, sizeof(RtStState));
        if (!s) return NULL;
        s->next_gen = 1;
        st->safetensors = s;
    }
    return (RtStState *)st->safetensors;
#else
    RtStState *s = rt_st_side_get(st);
    if (!s) {
        RtStState *fresh = (RtStState *)calloc(1, sizeof(RtStState));
        if (!fresh) return NULL;
        fresh->next_gen = 1;
        s = rt_st_side_get_or_insert(st, fresh);
        if (s != fresh) free(fresh); /* lost the race (s is the winner's state) or the table is full (s == NULL) */
    }
    return s;
#endif
}

static double rt_st_now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

#define RT_ST_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

/* ---------------------------------------------------------------------------
 * SIGBUS guard around reads of the mapping (uses rt_common.h's chaining guard)
 * ------------------------------------------------------------------------- */

/* Copies n bytes out of a mapping; returns false if the pages vanished (SIGBUS). */
static bool rt_st_guarded_copy(void *dst, const void *src, size_t n) {
    return rt_memcpy_sigbus_guarded(dst, src, n);
}

/* Copies `rows` rows of n bytes (source stride src_stride, destination stride dst_stride) out of a mapping under ONE
 * SIGBUS guard. Returns false if the pages vanished. */
static bool rt_st_guarded_copy_rows(uint8_t *dst, size_t dst_stride, const uint8_t *src, size_t src_stride, size_t n,
                                    uint64_t rows) {
    if (rows == 0 || n == 0) return true;
    if (!rt_sigbus_init()) return false;
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        for (uint64_t i = 0; i < rows; ++i) memcpy(dst + i * dst_stride, src + i * src_stride, n);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

/* ---------------------------------------------------------------------------
 * Percent decoding / encoding of protocol tokens
 * ------------------------------------------------------------------------- */
static int rt_st_hexval(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* Decodes %XX escapes into out (NUL-terminated); rejects %00, bad escapes and overflow. */
static bool rt_st_pct_decode(const char *in, char *out, size_t outsz, size_t *out_len) {
    size_t o = 0;
    for (size_t i = 0; in[i]; ++i) {
        unsigned char c = (unsigned char)in[i];
        if (c == '%') {
            int h = rt_st_hexval(in[i + 1]);
            int l = h < 0 ? -1 : rt_st_hexval(in[i + 2]);
            if (h < 0 || l < 0) return false;
            c = (unsigned char)(h * 16 + l);
            if (c == 0) return false;
            i += 2;
        }
        if (o + 1 >= outsz) return false;
        out[o++] = (char)c;
    }
    out[o] = '\0';
    if (out_len) *out_len = o;
    return true;
}

/* Appends name to buf with every byte outside [A-Za-z0-9._/-] percent-encoded. */
static bool rt_st_pct_encode(char *buf, size_t bufsz, size_t *pos, const char *name, size_t len) {
    static const char hex[] = "0123456789ABCDEF";
    size_t p = *pos;
    for (size_t i = 0; i < len; ++i) {
        unsigned char c = (unsigned char)name[i];
        bool plain = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
                     c == '.' || c == '_' || c == '/' || c == '-';
        if (plain) {
            if (p + 1 >= bufsz) return false;
            buf[p++] = (char)c;
        } else {
            if (p + 3 >= bufsz) return false;
            buf[p++] = '%';
            buf[p++] = hex[c >> 4];
            buf[p++] = hex[c & 15];
        }
    }
    buf[p] = '\0';
    *pos = p;
    return true;
}

/* ---------------------------------------------------------------------------
 * Strict JSON header parser (safetensors schema only)
 * ------------------------------------------------------------------------- */
typedef struct {
    const uint8_t *p, *end;
    char err[160];
} RtStLex;

static bool rt_st_fail(RtStLex *lx, const char *msg) {
    if (!lx->err[0]) snprintf(lx->err, sizeof(lx->err), "%s", msg);
    return false;
}

static void rt_st_ws(RtStLex *lx) {
    while (lx->p < lx->end && (*lx->p == ' ' || *lx->p == '\t' || *lx->p == '\n' || *lx->p == '\r')) lx->p++;
}

static bool rt_st_expect(RtStLex *lx, char c, const char *msg) {
    rt_st_ws(lx);
    if (lx->p >= lx->end || *lx->p != (uint8_t)c) return rt_st_fail(lx, msg);
    lx->p++;
    return true;
}

static bool rt_st_peek(RtStLex *lx, char c) {
    rt_st_ws(lx);
    return lx->p < lx->end && *lx->p == (uint8_t)c;
}

static int rt_st_hex4(const uint8_t *p, const uint8_t *end) {
    if (end - p < 4) return -1;
    int v = 0;
    for (int i = 0; i < 4; ++i) {
        int h = rt_st_hexval((char)p[i]);
        if (h < 0) return -1;
        v = v * 16 + h;
    }
    return v;
}

static size_t rt_st_utf8_put(uint8_t *o, uint32_t cp) {
    if (cp < 0x80) { o[0] = (uint8_t)cp; return 1; }
    if (cp < 0x800) { o[0] = (uint8_t)(0xC0 | (cp >> 6)); o[1] = (uint8_t)(0x80 | (cp & 0x3F)); return 2; }
    if (cp < 0x10000) {
        o[0] = (uint8_t)(0xE0 | (cp >> 12)); o[1] = (uint8_t)(0x80 | ((cp >> 6) & 0x3F));
        o[2] = (uint8_t)(0x80 | (cp & 0x3F));
        return 3;
    }
    o[0] = (uint8_t)(0xF0 | (cp >> 18)); o[1] = (uint8_t)(0x80 | ((cp >> 12) & 0x3F));
    o[2] = (uint8_t)(0x80 | ((cp >> 6) & 0x3F)); o[3] = (uint8_t)(0x80 | (cp & 0x3F));
    return 4;
}

/* Length of a well-formed UTF-8 sequence starting at p (RFC 3629), or 0. */
static size_t rt_st_utf8_len(const uint8_t *p, const uint8_t *end) {
    uint8_t c = p[0];
    size_t avail = (size_t)(end - p);
    if (c < 0x80) return 1;
    if (c >= 0xC2 && c <= 0xDF) return (avail >= 2 && (p[1] & 0xC0) == 0x80) ? 2 : 0;
    if (c >= 0xE0 && c <= 0xEF) {
        if (avail < 3 || (p[1] & 0xC0) != 0x80 || (p[2] & 0xC0) != 0x80) return 0;
        if (c == 0xE0 && p[1] < 0xA0) return 0;   /* overlong */
        if (c == 0xED && p[1] > 0x9F) return 0;   /* UTF-16 surrogate */
        return 3;
    }
    if (c >= 0xF0 && c <= 0xF4) {
        if (avail < 4 || (p[1] & 0xC0) != 0x80 || (p[2] & 0xC0) != 0x80 || (p[3] & 0xC0) != 0x80) return 0;
        if (c == 0xF0 && p[1] < 0x90) return 0;   /* overlong */
        if (c == 0xF4 && p[1] > 0x8F) return 0;   /* > U+10FFFF */
        return 4;
    }
    return 0;
}

/* Parses one JSON string. When out is non-NULL it receives a malloc'd NUL-terminated copy. */
static bool rt_st_string(RtStLex *lx, char **out, uint32_t *out_len) {
    rt_st_ws(lx);
    if (lx->p >= lx->end || *lx->p != '"') return rt_st_fail(lx, "expected string");
    lx->p++;
    uint8_t *buf = NULL;
    size_t cap = 0, n = 0;
    if (out) {
        cap = 64;
        buf = (uint8_t *)malloc(cap);
        if (!buf) return rt_st_fail(lx, "out of memory");
    }
    bool ok = false;
    while (lx->p < lx->end) {
        uint8_t c = *lx->p;
        uint8_t tmp[4];
        size_t tl = 0;
        if (c == '"') {
            lx->p++;
            ok = true;
            break;
        }
        if (c < 0x20) {
            rt_st_fail(lx, "raw control character in string");
            break;
        }
        if (c == '\\') {
            if (lx->end - lx->p < 2) { rt_st_fail(lx, "truncated escape"); break; }
            uint8_t e = lx->p[1];
            lx->p += 2;
            uint32_t cp = 0;
            switch (e) {
                case '"': cp = '"'; break;
                case '\\': cp = '\\'; break;
                case '/': cp = '/'; break;
                case 'b': cp = 8; break;
                case 'f': cp = 12; break;
                case 'n': cp = 10; break;
                case 'r': cp = 13; break;
                case 't': cp = 9; break;
                case 'u': {
                    int h = rt_st_hex4(lx->p, lx->end);
                    if (h < 0) { rt_st_fail(lx, "bad \\u escape"); goto done; }
                    lx->p += 4;
                    cp = (uint32_t)h;
                    if (cp >= 0xD800 && cp <= 0xDBFF) {
                        if (lx->end - lx->p < 6 || lx->p[0] != '\\' || lx->p[1] != 'u') {
                            rt_st_fail(lx, "unpaired high surrogate");
                            goto done;
                        }
                        int lo = rt_st_hex4(lx->p + 2, lx->end);
                        if (lo < 0xDC00 || lo > 0xDFFF) { rt_st_fail(lx, "unpaired high surrogate"); goto done; }
                        lx->p += 6;
                        cp = 0x10000u + ((cp - 0xD800u) << 10) + ((uint32_t)lo - 0xDC00u);
                    } else if (cp >= 0xDC00 && cp <= 0xDFFF) {
                        rt_st_fail(lx, "unpaired low surrogate");
                        goto done;
                    }
                    if (cp == 0) { rt_st_fail(lx, "U+0000 in string"); goto done; }
                    break;
                }
                default:
                    rt_st_fail(lx, "invalid escape");
                    goto done;
            }
            tl = rt_st_utf8_put(tmp, cp);
        } else {
            tl = rt_st_utf8_len(lx->p, lx->end);
            if (tl == 0) { rt_st_fail(lx, "invalid UTF-8 in string"); break; }
            memcpy(tmp, lx->p, tl);
            lx->p += tl;
        }
        if (out && n + tl > RT_ST_MAX_NAME) { rt_st_fail(lx, "string too long"); break; }
        if (buf) {
            size_t need = 0;
            if (__builtin_add_overflow(n, tl, &need) || __builtin_add_overflow(need, (size_t)1u, &need) ||
                need > (size_t)PTRDIFF_MAX) {
                rt_st_fail(lx, "string size overflow");
                break;
            }
            if (need > cap) {
                size_t ncap = cap ? cap : 64u;
                while (ncap < need) ncap = (ncap > (size_t)PTRDIFF_MAX / 2u) ? need : ncap * 2u;
                uint8_t *nb = (uint8_t *)realloc(buf, ncap);
                if (!nb) { rt_st_fail(lx, "out of memory"); break; }
                buf = nb;
                cap = ncap;
            }
            memcpy(buf + n, tmp, tl);
        }
        n += tl;
    }
done:
    if (!ok) {
        if (!lx->err[0]) rt_st_fail(lx, "unterminated string");
        free(buf);
        return false;
    }
    if (buf) {
        buf[n] = '\0';
        *out = (char *)buf;
    }
    if (out_len) *out_len = (uint32_t)n;
    return true;
}

/* Plain JSON unsigned integer: [0-9]+ without leading zeros, no sign/fraction/exponent. */
static bool rt_st_uint(RtStLex *lx, uint64_t *out) {
    rt_st_ws(lx);
    if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "expected unsigned integer");
    if (*lx->p == '0' && lx->p + 1 < lx->end && lx->p[1] >= '0' && lx->p[1] <= '9')
        return rt_st_fail(lx, "leading zero in integer");
    uint64_t v = 0;
    while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') {
        uint64_t d = (uint64_t)(*lx->p - '0');
        if (v > (UINT64_MAX - d) / 10u) return rt_st_fail(lx, "integer overflow");
        v = v * 10u + d;
        lx->p++;
    }
    if (lx->p < lx->end && (*lx->p == '.' || *lx->p == 'e' || *lx->p == 'E'))
        return rt_st_fail(lx, "non-integer number");
    *out = v;
    return true;
}

static bool rt_st_metadata(RtStLex *lx) {
    if (!rt_st_expect(lx, '{', "__metadata__ must be an object")) return false;
    if (rt_st_peek(lx, '}')) { lx->p++; return true; }
    for (;;) {
        if (!rt_st_string(lx, NULL, NULL)) return false;
        if (!rt_st_expect(lx, ':', "expected ':' in __metadata__")) return false;
        if (!rt_st_peek(lx, '"')) return rt_st_fail(lx, "__metadata__ values must be strings");
        if (!rt_st_string(lx, NULL, NULL)) return false;
        if (rt_st_peek(lx, ',')) { lx->p++; continue; }
        return rt_st_expect(lx, '}', "expected '}' after __metadata__");
    }
}

static bool rt_st_tensor_obj(RtStLex *lx, RtStTensor *t) {
    bool have_dtype = false, have_shape = false, have_off = false;
    if (!rt_st_expect(lx, '{', "tensor entry must be an object")) return false;
    if (rt_st_peek(lx, '}')) return rt_st_fail(lx, "empty tensor entry");
    for (;;) {
        char *key = NULL;
        uint32_t klen = 0;
        if (!rt_st_string(lx, &key, &klen)) return false;
        if (!rt_st_expect(lx, ':', "expected ':' in tensor entry")) { free(key); return false; }
        bool ok = true;
        if (strcmp(key, "dtype") == 0 && klen == 5) {
            if (have_dtype) ok = rt_st_fail(lx, "duplicate dtype");
            char *dn = NULL;
            uint32_t dl = 0;
            if (ok && !rt_st_string(lx, &dn, &dl)) ok = false;
            if (ok) {
                int found = -1;
                for (int i = 0; i < RT_ST_NDTYPES; ++i) {
                    if (strlen(rt_st_dtypes[i].name) == dl && strcmp(rt_st_dtypes[i].name, dn) == 0) found = i;
                }
                if (found < 0) ok = rt_st_fail(lx, "unknown dtype");
                else t->dtype = (uint8_t)found;
            }
            free(dn);
            have_dtype = true;
        } else if (strcmp(key, "shape") == 0 && klen == 5) {
            if (have_shape) ok = rt_st_fail(lx, "duplicate shape");
            if (ok) ok = rt_st_expect(lx, '[', "shape must be an array");
            t->rank = 0;
            if (ok && rt_st_peek(lx, ']')) {
                lx->p++;
            } else if (ok) {
                for (;;) {
                    uint64_t d = 0;
                    if (t->rank >= RT_ST_MAX_RANK) { ok = rt_st_fail(lx, "rank exceeds 8"); break; }
                    if (!rt_st_uint(lx, &d)) { ok = false; break; }
                    t->shape[t->rank++] = d;
                    if (rt_st_peek(lx, ',')) { lx->p++; continue; }
                    ok = rt_st_expect(lx, ']', "expected ']' after shape");
                    break;
                }
            }
            have_shape = true;
        } else if (strcmp(key, "data_offsets") == 0 && klen == 12) {
            if (have_off) ok = rt_st_fail(lx, "duplicate data_offsets");
            ok = ok && rt_st_expect(lx, '[', "data_offsets must be an array") && rt_st_uint(lx, &t->begin) &&
                 rt_st_expect(lx, ',', "data_offsets needs two integers") && rt_st_uint(lx, &t->end) &&
                 rt_st_expect(lx, ']', "data_offsets needs exactly two integers");
            have_off = true;
        } else {
            ok = rt_st_fail(lx, "unknown key in tensor entry");
        }
        free(key);
        if (!ok) return false;
        if (rt_st_peek(lx, ',')) { lx->p++; continue; }
        if (!rt_st_expect(lx, '}', "expected '}' after tensor entry")) return false;
        break;
    }
    if (!have_dtype || !have_shape || !have_off) return rt_st_fail(lx, "tensor entry needs dtype, shape and data_offsets");
    return true;
}

static int rt_st_cmp_name(const RtStTensor *a, const RtStTensor *b) {
    uint32_t m = a->name_len < b->name_len ? a->name_len : b->name_len;
    int c = memcmp(a->name, b->name, m);
    if (c) return c;
    return a->name_len < b->name_len ? -1 : a->name_len > b->name_len ? 1 : 0;
}

static _Thread_local RtStTensor *g_rt_st_sort_base; /* qsort comparator context (per thread) */

static int rt_st_qsort_name(const void *x, const void *y) {
    return rt_st_cmp_name(&g_rt_st_sort_base[*(const uint32_t *)x], &g_rt_st_sort_base[*(const uint32_t *)y]);
}

static int rt_st_qsort_off(const void *x, const void *y) {
    const RtStTensor *a = &g_rt_st_sort_base[*(const uint32_t *)x];
    const RtStTensor *b = &g_rt_st_sort_base[*(const uint32_t *)y];
    if (a->begin != b->begin) return a->begin < b->begin ? -1 : 1;
    if (a->end != b->end) return a->end < b->end ? -1 : 1;
    return 0;
}

static void rt_st_free_tensors(RtStTensor *ts, uint32_t n) {
    if (!ts) return;
    for (uint32_t i = 0; i < n; ++i) free(ts[i].name);
    free(ts);
}

/* Parses and validates a header (h, hlen) against data_len bytes of tensor data. */
static bool rt_st_parse_header(const uint8_t *h, size_t hlen, uint64_t data_len, RtStTensor **out_t,
                               uint32_t *out_n, uint32_t **out_by_name, char *err, size_t errsz) {
    RtStLex lx;
    memset(&lx, 0, sizeof(lx));
    lx.p = h;
    lx.end = h + hlen;
    RtStTensor *ts = NULL;
    uint32_t n = 0, cap = 0;
    uint32_t *order = NULL;
    bool have_meta = false;
    bool ok = false;
    if (hlen == 0 || h[0] != '{') {
        rt_st_fail(&lx, "header must start with '{'");
        goto out;
    }
    lx.p++;
    if (rt_st_peek(&lx, '}')) {
        lx.p++;
    } else {
        for (;;) {
            char *key = NULL;
            uint32_t klen = 0;
            if (!rt_st_string(&lx, &key, &klen)) goto out;
            if (!rt_st_expect(&lx, ':', "expected ':' after member name")) { free(key); goto out; }
            if (klen == 12 && strcmp(key, "__metadata__") == 0) {
                free(key);
                if (have_meta) { rt_st_fail(&lx, "duplicate __metadata__"); goto out; }
                have_meta = true;
                if (!rt_st_metadata(&lx)) goto out;
            } else {
                if (n >= RT_ST_MAX_TENSORS) { free(key); rt_st_fail(&lx, "too many tensors"); goto out; }
                if (n == cap) {
                    uint32_t ncap = cap ? cap * 2 : 64;
                    RtStTensor *nt = (RtStTensor *)realloc(ts, (size_t)ncap * sizeof(RtStTensor));
                    if (!nt) { free(key); rt_st_fail(&lx, "out of memory"); goto out; }
                    ts = nt;
                    cap = ncap;
                }
                RtStTensor *t = &ts[n];
                memset(t, 0, sizeof(*t));
                t->name = key;
                t->name_len = klen;
                n++;
                if (!rt_st_tensor_obj(&lx, t)) goto out;
            }
            if (rt_st_peek(&lx, ',')) { lx.p++; continue; }
            if (!rt_st_expect(&lx, '}', "expected '}' or ',' in header")) goto out;
            break;
        }
    }
    rt_st_ws(&lx);
    if (lx.p != lx.end) {
        rt_st_fail(&lx, "trailing bytes after header object");
        goto out;
    }
    /* Per-tensor sizes. */
    for (uint32_t i = 0; i < n; ++i) {
        RtStTensor *t = &ts[i];
        uint64_t numel = 1;
        for (uint8_t d = 0; d < t->rank; ++d) {
            if (__builtin_mul_overflow(numel, t->shape[d], &numel)) {
                rt_st_fail(&lx, "shape product overflows");
                goto out;
            }
        }
        uint64_t nbytes = 0;
        if (__builtin_mul_overflow(numel, (uint64_t)rt_st_dtypes[t->dtype].size, &nbytes)) {
            rt_st_fail(&lx, "tensor byte size overflows");
            goto out;
        }
        if (t->end < t->begin || t->end > data_len) {
            snprintf(lx.err, sizeof(lx.err), "tensor %u data_offsets outside the data section", i);
            goto out;
        }
        if (t->end - t->begin != nbytes) {
            snprintf(lx.err, sizeof(lx.err), "tensor %u data_offsets span %" PRIu64 " bytes, shape needs %" PRIu64,
                     i, t->end - t->begin, nbytes);
            goto out;
        }
        t->numel = numel;
    }
    order = (uint32_t *)malloc((size_t)(n ? n : 1) * sizeof(uint32_t));
    if (!order) { rt_st_fail(&lx, "out of memory"); goto out; }
    /* Offsets must tile the data section exactly. */
    for (uint32_t i = 0; i < n; ++i) order[i] = i;
    g_rt_st_sort_base = ts;
    qsort(order, n, sizeof(uint32_t), rt_st_qsort_off);
    {
        uint64_t expect = 0;
        for (uint32_t i = 0; i < n; ++i) {
            const RtStTensor *t = &ts[order[i]];
            if (t->begin != expect) {
                snprintf(lx.err, sizeof(lx.err), "data_offsets leave a gap or overlap at byte %" PRIu64, expect);
                goto out;
            }
            expect = t->end;
        }
        if (expect != data_len) {
            snprintf(lx.err, sizeof(lx.err), "data section has %" PRIu64 " unreferenced trailing bytes", data_len - expect);
            goto out;
        }
    }
    /* Unique names; keep the name order for lookups. */
    for (uint32_t i = 0; i < n; ++i) order[i] = i;
    g_rt_st_sort_base = ts;
    qsort(order, n, sizeof(uint32_t), rt_st_qsort_name);
    for (uint32_t i = 1; i < n; ++i) {
        if (rt_st_cmp_name(&ts[order[i - 1]], &ts[order[i]]) == 0) {
            rt_st_fail(&lx, "duplicate tensor name");
            goto out;
        }
    }
    ok = true;
out:
    g_rt_st_sort_base = NULL;
    if (!ok) {
        snprintf(err, errsz, "invalid safetensors header: %s", lx.err[0] ? lx.err : "parse error");
        rt_st_free_tensors(ts, n);
        free(order);
        return false;
    }
    *out_t = ts;
    *out_n = n;
    *out_by_name = order;
    return true;
}

/* ---------------------------------------------------------------------------
 * File table (single file or multi-shard HF model.safetensors.index.json)
 * ------------------------------------------------------------------------- */
static void rt_st_close_shard(RtStShard *sh) {
    if (!sh) return;
    if (sh->map && sh->map != MAP_FAILED) munmap(sh->map, sh->map_len);
    if (sh->fd >= 0) close(sh->fd);
    sh->map = NULL;
    sh->map_len = 0;
    sh->fd = -1;
}

static void rt_st_close_file(RtStFile *f) {
    if (!f->in_use) return;
    if (f->shards) {
        for (uint32_t i = 0; i < f->nshards; ++i) rt_st_close_shard(&f->shards[i]);
        free(f->shards);
    }
    rt_st_free_tensors(f->tensors, f->n);
    free(f->by_name);
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->gen = gen;
}

static RtStFile *rt_st_file(RtStState *s, const char *tok) {
    uint64_t fid = 0;
    if (!rt_parse_u64(tok, &fid) || fid == 0) return NULL;
    uint64_t idx = (fid - 1) % RT_ST_MAX_FILES, gen = (fid - 1) / RT_ST_MAX_FILES;
    RtStFile *f = &s->files[idx];
    return (f->in_use && f->gen == gen) ? f : NULL;
}

static int rt_st_bsearch_name(const RtStTensor *ts, const uint32_t *by_name, uint32_t n,
                              const char *name, size_t len) {
    RtStTensor key;
    memset(&key, 0, sizeof(key));
    key.name = (char *)name;
    key.name_len = (uint32_t)len;
    uint32_t lo = 0, hi = n;
    while (lo < hi) {
        uint32_t mid = lo + (hi - lo) / 2;
        int c = rt_st_cmp_name(&ts[by_name[mid]], &key);
        if (c == 0) return (int)by_name[mid];
        if (c < 0) lo = mid + 1;
        else hi = mid;
    }
    return -1;
}

static int rt_st_lookup(const RtStFile *f, const char *tok) {
    if (tok[0] == '#') {
        uint64_t i = 0;
        if (!rt_parse_u64(tok + 1, &i) || i >= f->n) return -1;
        return (int)i;
    }
    char name[RT_ST_MAX_NAME + 1];
    size_t len = 0;
    if (!rt_st_pct_decode(tok, name, sizeof(name), &len)) return -1;
    return rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, len);
}

/* Opens, mmaps, and strictly validates a single .safetensors file into out_sh / out_ts / out_n / out_by. The path is
 * resolved with the rt_path_guard.h confinement (persist-asan): every open failure uses a fixed message, so the reply
 * is not an existence oracle; O_NONBLOCK keeps a FIFO from wedging the single-threaded daemon and S_ISREG rejects it. */
static bool rt_st_open_shard_file(RtState *st, const char *path, const char *verb, RtStShard *out_sh,
                                  RtStTensor **out_ts, uint32_t *out_n, uint32_t **out_by,
                                  char *errcode, char *errbuf, size_t errsz) {
    memset(out_sh, 0, sizeof(*out_sh));
    out_sh->fd = -1;
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        RT_ST_ERR(pcode, "%s: %s", verb, pmsg);
        return false;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) {
        RT_ST_ERR("ERR_IO", "%s: %s", verb, RT_PG_MSG_OPEN);
        return false;
    }
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 8) {
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "%s: not a regular file of at least 8 bytes", verb);
        return false;
    }
    size_t fsize = (size_t)sb.st_size;
    uint8_t *map = (uint8_t *)mmap(NULL, fsize, PROT_READ, MAP_SHARED, fd, 0);
    if (map == MAP_FAILED) {
        close(fd);
        RT_ST_ERR("ERR_IO", "%s: mmap failed: %s", verb, strerror(errno));
        return false;
    }
    uint8_t lenb[8];
    uint64_t hlen = 0;
    bool ok = rt_st_guarded_copy(lenb, map, 8);
    for (int i = 7; ok && i >= 0; --i) hlen = (hlen << 8) | lenb[i];
    char perr[256] = {0};
    uint8_t *hcopy = NULL;
    RtStTensor *ts = NULL;
    uint32_t n = 0;
    uint32_t *by_name = NULL;
    if (!ok) {
        snprintf(perr, sizeof(perr), "file truncated while reading the header length");
    } else if (hlen < 2 || hlen > RT_ST_MAX_HEADER || hlen > (uint64_t)fsize - 8u) {
        snprintf(perr, sizeof(perr), "header length %" PRIu64 " invalid for a %zu-byte file", hlen, fsize);
        ok = false;
    } else {
        hcopy = (uint8_t *)malloc((size_t)hlen);
        if (!hcopy) {
            snprintf(perr, sizeof(perr), "out of memory");
            ok = false;
        } else if (!rt_st_guarded_copy(hcopy, map + 8, (size_t)hlen)) {
            snprintf(perr, sizeof(perr), "file truncated while reading the header");
            ok = false;
        } else {
            ok = rt_st_parse_header(hcopy, (size_t)hlen, (uint64_t)fsize - 8u - hlen, &ts, &n, &by_name,
                                    perr, sizeof(perr));
        }
    }
    free(hcopy);
    if (!ok) {
        munmap(map, fsize);
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "%s: %.200s", verb, perr);
        return false;
    }
    (void)madvise(map, fsize, MADV_SEQUENTIAL);
    out_sh->fd = fd;
    out_sh->map = map;
    out_sh->map_len = fsize;
    out_sh->header_len = hlen;
    out_sh->data_off = 8u + hlen;
    out_sh->data_len = (uint64_t)fsize - 8u - hlen;
    *out_ts = ts;
    *out_n = n;
    *out_by = by_name;
    return true;
}

/* Opens a single .safetensors file into a standalone RtStFile (caller closes with rt_st_close_file). */
static bool rt_st_open_single_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf, size_t errsz) {
    RtStShard *shards = (RtStShard *)calloc(1, sizeof(RtStShard));
    if (!shards) {
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN: out of memory");
        return false;
    }
    RtStTensor *ts = NULL;
    uint32_t n = 0;
    uint32_t *by_name = NULL;
    if (!rt_st_open_shard_file(st, path, "SAFETENSORS_OPEN", &shards[0], &ts, &n, &by_name, errcode, errbuf, errsz)) {
        free(shards);
        return false;
    }
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->in_use = true;
    f->gen = gen;
    f->shards = shards;
    f->nshards = 1;
    f->header_len = shards[0].header_len;
    f->data_len = shards[0].data_len;
    f->tensors = ts;
    f->n = n;
    f->by_name = by_name;
    return true;
}

static bool rt_st_open(RtState *st, RtStState *s, const char *path_tok, char *payload, size_t psz,
                       char *errcode, char *errbuf, size_t errsz) {
    char path[PATH_MAX];
    if (!rt_st_pct_decode(path_tok, path, sizeof(path), NULL) || !path[0]) {
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN: bad path token");
        return false;
    }
    int slot = -1;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i) {
        if (!s->files[i].in_use) { slot = i; break; }
    }
    if (slot < 0) {
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN: too many open files (max %d)", RT_ST_MAX_FILES);
        return false;
    }
    RtStFile *f = &s->files[slot];
    if (!rt_st_open_single_into(st, path, f, errcode, errbuf, errsz)) return false;
    f->gen++;
    uint64_t fid = (uint64_t)f->gen * RT_ST_MAX_FILES + (uint64_t)slot + 1u;
    snprintf(payload, psz, "%" PRIu64 " %u %" PRIu64 " %" PRIu64, fid, f->n, f->data_len, f->header_len);
    return true;
}

/* Skips any valid RFC 8259 JSON value (bounded recursion depth) for the index "metadata" block. */
static bool rt_st_skip_json_val(RtStLex *lx, int depth) {
    if (depth > 16) return rt_st_fail(lx, "metadata nesting too deep");
    rt_st_ws(lx);
    if (lx->p >= lx->end) return rt_st_fail(lx, "unexpected end of JSON value");
    uint8_t c = *lx->p;
    if (c == '"') return rt_st_string(lx, NULL, NULL);
    if (c == '{') {
        lx->p++;
        if (rt_st_peek(lx, '}')) { lx->p++; return true; }
        for (;;) {
            if (!rt_st_string(lx, NULL, NULL)) return false;
            if (!rt_st_expect(lx, ':', "expected ':' in metadata object")) return false;
            if (!rt_st_skip_json_val(lx, depth + 1)) return false;
            if (rt_st_peek(lx, ',')) { lx->p++; continue; }
            return rt_st_expect(lx, '}', "expected '}' in metadata object");
        }
    }
    if (c == '[') {
        lx->p++;
        if (rt_st_peek(lx, ']')) { lx->p++; return true; }
        for (;;) {
            if (!rt_st_skip_json_val(lx, depth + 1)) return false;
            if (rt_st_peek(lx, ',')) { lx->p++; continue; }
            return rt_st_expect(lx, ']', "expected ']' in metadata array");
        }
    }
    if (c == 't' && lx->end - lx->p >= 4 && memcmp(lx->p, "true", 4) == 0) { lx->p += 4; return true; }
    if (c == 'f' && lx->end - lx->p >= 5 && memcmp(lx->p, "false", 5) == 0) { lx->p += 5; return true; }
    if (c == 'n' && lx->end - lx->p >= 4 && memcmp(lx->p, "null", 4) == 0) { lx->p += 4; return true; }
    if (c == '-' || (c >= '0' && c <= '9')) {
        if (*lx->p == '-') lx->p++;
        if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "bad JSON number");
        if (*lx->p == '0') { lx->p++; }
        else { while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++; }
        if (lx->p < lx->end && *lx->p == '.') {
            lx->p++;
            if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "bad JSON fraction");
            while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++;
        }
        if (lx->p < lx->end && (*lx->p == 'e' || *lx->p == 'E')) {
            lx->p++;
            if (lx->p < lx->end && (*lx->p == '+' || *lx->p == '-')) lx->p++;
            if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "bad JSON exponent");
            while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++;
        }
        return true;
    }
    return rt_st_fail(lx, "invalid JSON value");
}

typedef struct {
    char *name;
    uint32_t name_len;
    uint32_t shard;
} RtStIndexEntry;

/* Rejects unsafe shard basenames (no slashes, backslashes, empty, "." or ".."). */
static bool rt_st_safe_shard_name(const char *s, uint32_t len) {
    if (len == 0 || len > 512u) return false;
    if ((len == 1 && s[0] == '.') || (len == 2 && s[0] == '.' && s[1] == '.')) return false;
    for (uint32_t i = 0; i < len; ++i) {
        if (s[i] == '/' || s[i] == '\\' || s[i] == '\0') return false;
    }
    return true;
}

/* Opens a HuggingFace model.safetensors.index.json and all referenced shards into a standalone RtStFile. */
static bool rt_st_open_index_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf,
                                  size_t errsz) {
    /* Confined resolution (rt_path_guard.h, persist-asan): the index file and every shard it names (resolved next to
     * it, rt_st_open_shard_file) stay under the allowed roots, symlinks are refused, and open failures use a fixed
     * message (no existence oracle). */
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        RT_ST_ERR(pcode, "SAFETENSORS_OPEN_INDEX: %s", pmsg);
        return false;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_OPEN_INDEX: %s", RT_PG_MSG_OPEN);
        return false;
    }
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 2 || (uint64_t)sb.st_size > RT_ST_MAX_HEADER) {
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: not a valid index JSON file");
        return false;
    }
    size_t fsize = (size_t)sb.st_size;
    uint8_t *jbuf = (uint8_t *)malloc(fsize);
    if (!jbuf) {
        close(fd);
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
        return false;
    }
    size_t got = 0;
    while (got < fsize) {
        ssize_t r = read(fd, jbuf + got, fsize - got);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) break;
        got += (size_t)r;
    }
    close(fd);
    if (got != fsize) {
        free(jbuf);
        RT_ST_ERR("ERR_IO", "SAFETENSORS_OPEN_INDEX: short read on the index file");
        return false;
    }

    /* Base directory prefix of path (including trailing '/'). */
    const char *slash = strrchr(path, '/');
    size_t dir_len = slash ? (size_t)(slash - path + 1) : 0;

    RtStLex lx;
    memset(&lx, 0, sizeof(lx));
    lx.p = jbuf;
    lx.end = jbuf + fsize;

    char *shard_names[RT_ST_MAX_SHARDS];
    uint32_t nshards = 0;
    RtStIndexEntry *entries = NULL;
    uint32_t nentries = 0, cap_entries = 0;
    bool have_wmap = false, have_meta = false, parse_ok = false;

    if (!rt_st_expect(&lx, '{', "index JSON must start with '{'")) goto parse_done;
    if (rt_st_peek(&lx, '}')) {
        lx.p++;
    } else {
        for (;;) {
            char *key = NULL;
            uint32_t klen = 0;
            if (!rt_st_string(&lx, &key, &klen)) goto parse_done;
            if (!rt_st_expect(&lx, ':', "expected ':' in index JSON")) { free(key); goto parse_done; }
            if (klen == 8 && strcmp(key, "metadata") == 0) {
                free(key);
                if (have_meta) { rt_st_fail(&lx, "duplicate metadata key"); goto parse_done; }
                have_meta = true;
                if (!rt_st_skip_json_val(&lx, 0)) goto parse_done;
            } else if (klen == 10 && strcmp(key, "weight_map") == 0) {
                free(key);
                if (have_wmap) { rt_st_fail(&lx, "duplicate weight_map key"); goto parse_done; }
                have_wmap = true;
                if (!rt_st_expect(&lx, '{', "weight_map must be an object")) goto parse_done;
                if (rt_st_peek(&lx, '}')) {
                    lx.p++;
                } else {
                    for (;;) {
                        char *tname = NULL, *sname = NULL;
                        uint32_t tlen = 0, slen = 0;
                        if (!rt_st_string(&lx, &tname, &tlen)) goto parse_done;
                        if (!rt_st_expect(&lx, ':', "expected ':' in weight_map")) { free(tname); goto parse_done; }
                        if (!rt_st_string(&lx, &sname, &slen)) { free(tname); goto parse_done; }
                        if (!rt_st_safe_shard_name(sname, slen)) {
                            free(tname); free(sname);
                            rt_st_fail(&lx, "unsafe or invalid shard filename in weight_map");
                            goto parse_done;
                        }
                        uint32_t si = nshards;
                        for (uint32_t i = 0; i < nshards; ++i) {
                            if (strcmp(shard_names[i], sname) == 0) { si = i; break; }
                        }
                        if (si == nshards) {
                            if (nshards >= RT_ST_MAX_SHARDS) {
                                free(tname); free(sname);
                                rt_st_fail(&lx, "too many shards in weight_map");
                                goto parse_done;
                            }
                            shard_names[nshards++] = sname;
                        } else {
                            free(sname);
                        }
                        if (nentries >= RT_ST_MAX_TENSORS) {
                            free(tname);
                            rt_st_fail(&lx, "too many tensors in weight_map");
                            goto parse_done;
                        }
                        if (nentries == cap_entries) {
                            uint32_t nc = cap_entries ? cap_entries * 2 : 256;
                            RtStIndexEntry *ne = (RtStIndexEntry *)realloc(entries, (size_t)nc * sizeof(*ne));
                            if (!ne) { free(tname); rt_st_fail(&lx, "out of memory"); goto parse_done; }
                            entries = ne;
                            cap_entries = nc;
                        }
                        entries[nentries].name = tname;
                        entries[nentries].name_len = tlen;
                        entries[nentries].shard = si;
                        nentries++;
                        if (rt_st_peek(&lx, ',')) { lx.p++; continue; }
                        if (!rt_st_expect(&lx, '}', "expected '}' or ',' in weight_map")) goto parse_done;
                        break;
                    }
                }
            } else {
                free(key);
                rt_st_fail(&lx, "unknown top-level key in index JSON");
                goto parse_done;
            }
            if (rt_st_peek(&lx, ',')) { lx.p++; continue; }
            if (!rt_st_expect(&lx, '}', "expected '}' or ',' in index JSON")) goto parse_done;
            break;
        }
    }
    rt_st_ws(&lx);
    if (lx.p != lx.end) {
        rt_st_fail(&lx, "trailing bytes after index JSON object");
        goto parse_done;
    }
    if (!have_wmap || nentries == 0 || nshards == 0) {
        rt_st_fail(&lx, "index JSON must contain a non-empty weight_map");
        goto parse_done;
    }
    parse_ok = true;

parse_done:
    free(jbuf);
    if (!parse_ok) {
        for (uint32_t i = 0; i < nshards; ++i) free(shard_names[i]);
        for (uint32_t i = 0; i < nentries; ++i) free(entries[i].name);
        free(entries);
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: %.200s", lx.err[0] ? lx.err : "parse error");
        return false;
    }

    /* Open and validate every referenced shard file. */
    RtStShard *shards = (RtStShard *)calloc(nshards, sizeof(RtStShard));
    RtStTensor **sh_ts = (RtStTensor **)calloc(nshards, sizeof(RtStTensor *));
    uint32_t *sh_n = (uint32_t *)calloc(nshards, sizeof(uint32_t));
    uint32_t **sh_by = (uint32_t **)calloc(nshards, sizeof(uint32_t *));
    RtStTensor *ts = NULL;
    uint32_t ts_n = 0;
    uint32_t *by_name = NULL;
    uint32_t opened = 0;
    uint64_t total_data = 0, total_hdr = 0;
    bool ok = (shards && sh_ts && sh_n && sh_by);
    if (!ok) RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");

    for (uint32_t i = 0; ok && i < nshards; ++i) {
        shards[i].fd = -1;
        char spath[PATH_MAX];
        if (dir_len + strlen(shard_names[i]) + 1 > sizeof(spath)) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: shard path too long");
            ok = false;
            break;
        }
        memcpy(spath, path, dir_len);
        strcpy(spath + dir_len, shard_names[i]);
        if (!rt_st_open_shard_file(st, spath, "SAFETENSORS_OPEN_INDEX", &shards[i], &sh_ts[i], &sh_n[i], &sh_by[i],
                                   errcode, errbuf, errsz)) {
            ok = false;
            break;
        }
        opened = i + 1;
        total_data += shards[i].data_len;
        total_hdr += shards[i].header_len;
    }

    if (ok) {
        ts = (RtStTensor *)calloc(nentries, sizeof(RtStTensor));
        by_name = (uint32_t *)malloc((size_t)nentries * sizeof(uint32_t));
        if (!ts || !by_name) {
            RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
            ok = false;
        }
    }

    /* Resolve every weight_map tensor inside its assigned shard. */
    for (uint32_t i = 0; ok && i < nentries; ++i) {
        uint32_t si = entries[i].shard;
        int ti = rt_st_bsearch_name(sh_ts[si], sh_by[si], sh_n[si], entries[i].name, entries[i].name_len);
        if (ti < 0) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: tensor %.120s not found in shard %.80s",
                      entries[i].name, shard_names[si]);
            ok = false;
            break;
        }
        ts[ts_n] = sh_ts[si][ti];
        ts[ts_n].name = entries[i].name;
        entries[i].name = NULL;
        ts[ts_n].shard = si;
        by_name[ts_n] = ts_n;
        ts_n++;
    }

    if (ok) {
        g_rt_st_sort_base = ts;
        qsort(by_name, ts_n, sizeof(uint32_t), rt_st_qsort_name);
        g_rt_st_sort_base = NULL;
        for (uint32_t i = 1; i < ts_n; ++i) {
            if (rt_st_cmp_name(&ts[by_name[i - 1]], &ts[by_name[i]]) == 0) {
                RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: duplicate tensor %.160s in weight_map",
                          ts[by_name[i]].name);
                ok = false;
                break;
            }
        }
    }

    for (uint32_t i = 0; i < nshards; ++i) {
        free(shard_names[i]);
        if (sh_ts) rt_st_free_tensors(sh_ts[i], sh_n ? sh_n[i] : 0);
        if (sh_by) free(sh_by[i]);
    }
    free(sh_ts); free(sh_n); free(sh_by);
    for (uint32_t i = 0; i < nentries; ++i) free(entries[i].name);
    free(entries);

    if (!ok) {
        if (shards) {
            for (uint32_t i = 0; i < opened; ++i) rt_st_close_shard(&shards[i]);
            free(shards);
        }
        rt_st_free_tensors(ts, ts_n);
        free(by_name);
        return false;
    }

    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->in_use = true;
    f->gen = gen;
    f->shards = shards;
    f->nshards = nshards;
    f->header_len = total_hdr;
    f->data_len = total_data;
    f->tensors = ts;
    f->n = ts_n;
    f->by_name = by_name;
    return true;
}

/* SAFETENSORS_OPEN_INDEX path: opens a HuggingFace model.safetensors.index.json and all referenced shards. */
static bool rt_st_open_index(RtState *st, RtStState *s, const char *path_tok, char *payload, size_t psz,
                             char *errcode, char *errbuf, size_t errsz) {
    char path[PATH_MAX];
    if (!rt_st_pct_decode(path_tok, path, sizeof(path), NULL) || !path[0]) {
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: bad path token");
        return false;
    }
    int slot = -1;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i) {
        if (!s->files[i].in_use) { slot = i; break; }
    }
    if (slot < 0) {
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: too many open files (max %d)", RT_ST_MAX_FILES);
        return false;
    }
    RtStFile *f = &s->files[slot];
    if (!rt_st_open_index_into(st, path, f, errcode, errbuf, errsz)) return false;
    f->gen++;
    uint64_t fid = (uint64_t)f->gen * RT_ST_MAX_FILES + (uint64_t)slot + 1u;
    snprintf(payload, psz, "%" PRIu64 " %u %" PRIu64 " %" PRIu64, fid, f->n, f->data_len, f->header_len);
    return true;
}

/* Fails when the shard file shrank below the mapped size since open. */
static bool rt_st_check_size(const RtStShard *sh, char *errcode, char *errbuf, size_t errsz) {
    struct stat sb;
    if (fstat(sh->fd, &sb) != 0 || sb.st_size < 0 || (uint64_t)sb.st_size < (uint64_t)sh->map_len) {
        RT_ST_ERR("ERR_IO", "safetensors file was truncated after it was opened");
        return false;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * CUDA helpers: module, pinned staging, chunked upload
 * ------------------------------------------------------------------------- */
static bool rt_st_cuda_ok(const RtState *st) {
    return rt_w4t_supported(st); /* real CUDA device, sm_80+ (RT_ST_PTX targets sm_80) */
}

static bool rt_st_ensure_module(RtState *st, RtStState *s, char *errcode, char *errbuf, size_t errsz) {
    if (s->mod) return true;
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ST_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuModuleLoadDataEx(safetensors) failed: %d", r);
        return false;
    }
    if (st->cu.cuModuleGetFunction(&s->fn_convert, mod, "st_convert") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&s->fn_quant, mod, "st_quant_w4") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        RT_ST_ERR("ERR_CUDA", "cuModuleGetFunction(safetensors) failed");
        return false;
    }
    s->mod = mod;
    return true;
}

static void rt_st_pinned_init(RtState *st, RtStState *s) {
    if (s->pinned_tried) return;
    s->pinned_tried = true;
    if (!st->cu.dl_handle || !st->cu.cuEventCreate) return;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemAllocHost_v2", &s->cuMemAllocHost_v2);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &s->cuMemFreeHost);
    if (!s->cuMemAllocHost_v2 || !s->cuMemFreeHost || !st->cu.cuMemcpyHtoDAsync_v2) return;
    for (int i = 0; i < 2; ++i) {
        if (s->cuMemAllocHost_v2(&s->pinned[i], RT_ST_CHUNK) != CUDA_SUCCESS) s->pinned[i] = NULL;
        if (st->cu.cuEventCreate(&s->ev[i], 0x2 /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) s->ev[i] = NULL;
    }
    if (!s->pinned[0] || !s->pinned[1] || !s->ev[0] || !s->ev[1]) {
        for (int i = 0; i < 2; ++i) {
            if (s->pinned[i]) s->cuMemFreeHost(s->pinned[i]);
            if (s->ev[i]) st->cu.cuEventDestroy_v2(s->ev[i]);
            s->pinned[i] = NULL;
            s->ev[i] = NULL;
        }
    }
}

static bool rt_st_wait_buf(RtState *st, RtStState *s, int b) {
    if (!s->ev_pending[b]) return true;
    s->ev_pending[b] = false;
    if (st->cu.cuEventSynchronize(s->ev[b]) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    return true;
}

/* Streams nbytes at shard offset off into device memory dst (or host memory hdst on CPU sessions). */
typedef struct {
    int fd;
    uint8_t *dst;
    uint64_t file_off;
    size_t nbytes;
    int bad[64];
} RtStParPreadArgs;

#ifdef ALIEN_ML_RT_TEST_HOOKS
/* Test-only deterministic mid-transfer short-read fault injector (zero cost in production builds). */
__attribute__((visibility("default"))) size_t g_rt_st_test_fail_after_bytes = 0;
#endif

/* Reads exact len bytes at file offset off via pread(2), retrying EINTR; returns false on EOF/truncation/error. */
static bool rt_st_pread_exact(int fd, uint8_t *dst, uint64_t off, size_t len) {
    size_t done = 0;
#ifdef ALIEN_ML_RT_TEST_HOOKS
    size_t inject_lim = g_rt_st_test_fail_after_bytes;
#endif
    while (done < len) {
        size_t chunk = len - done;
        if (chunk > (size_t)0x40000000u) chunk = (size_t)0x40000000u;
#ifdef ALIEN_ML_RT_TEST_HOOKS
        if (inject_lim > 0u && done + chunk > inject_lim) {
            if (done >= inject_lim) return false;
            chunk = inject_lim - done;
        }
#endif
        ssize_t r = pread(fd, dst + done, chunk, (off_t)(off + (uint64_t)done));
        if (r > 0) {
            done += (size_t)r;
#ifdef ALIEN_ML_RT_TEST_HOOKS
            if (inject_lim > 0u && done >= inject_lim) return false;
#endif
        } else if (r < 0 && errno == EINTR) {
            continue;
        } else {
            return false; /* 0 = EOF (same-page or mid-read truncation!), or read error */
        }
    }
    return true;
}

static void rt_st_par_pread_worker(void *arg, int tid, int nt) {
    RtStParPreadArgs *a = (RtStParPreadArgs *)arg;
    size_t off0 = ((a->nbytes * (size_t)tid) / (size_t)nt) & ~(size_t)4095u;
    size_t off1 = (tid + 1 == nt) ? a->nbytes : (((a->nbytes * (size_t)(tid + 1)) / (size_t)nt) & ~(size_t)4095u);
    if (off1 > off0) {
        if (!rt_st_pread_exact(a->fd, a->dst + off0, a->file_off + (uint64_t)off0, off1 - off0)) a->bad[tid] = 1;
    }
}

static bool rt_st_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                         CUdeviceptr dst, void *hdst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (off > sh->map_len || nbytes > sh->map_len - off) {
        RT_ST_ERR("ERR_INVALID_ARG", "tensor range outside the mapping");
        return false;
    }
    const uint8_t *src = sh->map + off;
    double t0 = rt_st_now();
    if (hdst) {
        /* Owned host snapshot via pread(2) (parallelized on st->pool for >= 1 MiB, capped at 8 streams,
         * with THP hint for >= 2 MiB fresh buffers): catches any truncation including same-4KiB-page
         * truncation with zero SIGBUS/signal races. Atomic staging applies to CPU SAFETENSORS_LOAD_INTO
         * (copying into an existing destination slot only after all streams succeed), while fresh
         * SAFETENSORS_LOAD slots use direct pread into the newly allocated buffer without an extra staging copy. */
#ifdef MADV_HUGEPAGE
        if (nbytes >= (2u << 20)) {
            uintptr_t a0 = (uintptr_t)hdst & ~(uintptr_t)4095u;
            (void)madvise((void *)a0, (size_t)nbytes + ((uintptr_t)hdst - a0), MADV_HUGEPAGE);
        }
#endif
        bool ok = true;
        if (nbytes >= (1u << 20)) {
            rt_pool_init(&st->pool);
            int nt = st->pool.nthreads;
            if (nt > 8) nt = 8;
            if (nt > 1) {
                RtStParPreadArgs pa;
                memset(&pa, 0, sizeof(pa));
                pa.fd = sh->fd;
                pa.dst = (uint8_t *)hdst;
                pa.file_off = off;
                pa.nbytes = (size_t)nbytes;
                rt_pool_run(&st->pool, nt, rt_st_par_pread_worker, &pa);
                for (int i = 0; i < nt; ++i) if (pa.bad[i]) ok = false;
            } else {
                ok = rt_st_pread_exact(sh->fd, (uint8_t *)hdst, off, (size_t)nbytes);
            }
        } else {
            ok = rt_st_pread_exact(sh->fd, (uint8_t *)hdst, off, (size_t)nbytes);
        }
        if (!ok) {
            RT_ST_ERR("ERR_IO", "safetensors file was truncated or unreadable during load");
            return false;
        }
    } else {
        (void)madvise((void *)((uintptr_t)src & ~(uintptr_t)4095), (size_t)nbytes + ((uintptr_t)src & 4095), MADV_WILLNEED);
        rt_st_pinned_init(st, s);
        if (s->pinned[0]) {
            uint64_t done = 0;
            int b = 0;
            while (done < nbytes) {
                size_t len = (size_t)((nbytes - done) < RT_ST_CHUNK ? (nbytes - done) : RT_ST_CHUNK);
                if (!rt_st_wait_buf(st, s, b)) {
                    RT_ST_ERR("ERR_SESSION_POISONED", "staging event sync failed");
                    return false;
                }
                if (!rt_st_guarded_copy(s->pinned[b], src + done, len)) {
                    RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
                    return false;
                }
                CUresult r = st->cu.cuMemcpyHtoDAsync_v2(dst + done, s->pinned[b], len, st->cu.stream);
                if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
                if (r != CUDA_SUCCESS) {
                    st->poisoned = true;
                    RT_ST_ERR("ERR_CUDA", "staged upload failed: %d", r);
                    return false;
                }
                s->ev_pending[b] = true;
                done += len;
                b ^= 1;
            }
        } else {
            uint8_t *tmp = (uint8_t *)malloc(RT_ST_CHUNK);
            if (!tmp) {
                RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
                return false;
            }
            uint64_t done = 0;
            bool ok = true;
            while (ok && done < nbytes) {
                size_t len = (size_t)((nbytes - done) < RT_ST_CHUNK ? (nbytes - done) : RT_ST_CHUNK);
                if (!rt_st_guarded_copy(tmp, src + done, len)) {
                    RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
                    ok = false;
                } else if ((st->cu.cuMemcpyHtoDAsync_v2
                                ? st->cu.cuMemcpyHtoDAsync_v2(dst + done, tmp, len, st->cu.stream)
                                : st->cu.cuMemcpyHtoD_v2(dst + done, tmp, len)) != CUDA_SUCCESS ||
                           rt_cuda_sync(st) != CUDA_SUCCESS) {
                    RT_ST_ERR("ERR_CUDA", "staged upload failed");
                    ok = false;
                }
                done += len;
            }
            free(tmp);
            if (!ok) return false;
        }
    }
    s->bytes_loaded += nbytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

/* Streams rows of a 2-D shard slice [rows, copy_bytes] with row stride src_row_bytes starting at
 * (off + col_byte_off) into device memory dst with row stride dst_row_bytes (>= copy_bytes, zero-padded). */
RT_ST_UNUSED static bool rt_st_upload_strided_rows(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off,
                                      uint64_t rows, uint64_t src_row_bytes, uint64_t col_byte_off,
                                      uint64_t copy_bytes, uint64_t dst_row_bytes, CUdeviceptr dst,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (rows == 0) return true;
    if (copy_bytes > dst_row_bytes || col_byte_off > src_row_bytes || copy_bytes > src_row_bytes - col_byte_off) {
        RT_ST_ERR("ERR_INVALID_ARG", "invalid strided slice geometry");
        return false;
    }
    uint64_t span = 0;
    if (__builtin_mul_overflow(rows - 1u, src_row_bytes, &span) || __builtin_add_overflow(span, col_byte_off, &span) ||
        __builtin_add_overflow(span, copy_bytes, &span) || off > sh->map_len || span > sh->map_len - off) {
        RT_ST_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
        return false;
    }
    const uint8_t *src = sh->map + off;
    double t0 = rt_st_now();
    rt_st_pinned_init(st, s);
    uint64_t max_rows = dst_row_bytes > 0 ? RT_ST_CHUNK / dst_row_bytes : 0;
    if (max_rows == 0) {
        RT_ST_ERR("ERR_INVALID_ARG", "strided row exceeds staging chunk");
        return false;
    }
    uint8_t *heap_tmp = s->pinned[0] ? NULL : (uint8_t *)malloc(RT_ST_CHUNK);
    if (!s->pinned[0] && !heap_tmp) {
        RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
        return false;
    }
    int b = 0;
    uint64_t r = 0;
    bool ok = true;
    while (ok && r < rows) {
        uint64_t take = rows - r;
        if (take > max_rows) take = max_rows;
        uint8_t *buf = s->pinned[0] ? s->pinned[b] : heap_tmp;
        if (s->pinned[0] && !rt_st_wait_buf(st, s, b)) {
            RT_ST_ERR("ERR_SESSION_POISONED", "staging event sync failed");
            ok = false;
            break;
        }
        if (!rt_st_guarded_copy_rows(buf, (size_t)dst_row_bytes, src + r * src_row_bytes + col_byte_off,
                                     (size_t)src_row_bytes, (size_t)copy_bytes, take)) {
            RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            ok = false;
            break;
        }
        for (uint64_t i = 0; dst_row_bytes > copy_bytes && i < take; ++i)
            memset(buf + i * dst_row_bytes + copy_bytes, 0, (size_t)(dst_row_bytes - copy_bytes));
        size_t len = (size_t)(take * dst_row_bytes);
        CUdeviceptr dp = dst + (CUdeviceptr)(r * dst_row_bytes);
        if (s->pinned[0]) {
            CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream);
            if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
            if (cr != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_CUDA", "staged strided upload failed: %d", cr);
                ok = false;
                break;
            }
            s->ev_pending[b] = true;
            b ^= 1;
        } else {
            if ((st->cu.cuMemcpyHtoDAsync_v2
                     ? st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream)
                     : st->cu.cuMemcpyHtoD_v2(dp, buf, len)) != CUDA_SUCCESS ||
                rt_cuda_sync(st) != CUDA_SUCCESS) {
                RT_ST_ERR("ERR_CUDA", "staged strided upload failed");
                ok = false;
                break;
            }
        }
        r += take;
    }
    free(heap_tmp);
    if (ok) {
        s->bytes_loaded += rows * copy_bytes;
        s->load_seconds += rt_st_now() - t0;
    }
    return ok;
}

static int rt_st_launch(RtState *st, CUfunction fn, uint64_t threads, void **params, char *errcode, char *errbuf,
                        size_t errsz) {
    uint64_t gx = (threads + 255u) / 256u;
    if (gx == 0) return 1;
    if (gx > 0x7fffffffULL) gx = 0x7fffffffULL;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "safetensors kernel launch failed: %d", r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* ---------------------------------------------------------------------------
 * LOAD / LOAD_INTO / LOAD_QUANT_W4
 * ------------------------------------------------------------------------- */
static bool rt_st_load_tensor(RtState *st, RtStState *s, RtStFile *f, const RtStTensor *t, RtSlot *dst,
                              uint64_t elem_off, bool atomic_stage, char *errcode, char *errbuf, size_t errsz) {
    if (dst->is_mmap || rt_slot_is_readonly(dst) || dst->is_kv_pool) {
        RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        return false;
    }
    const RtStDtypeInfo *fd = &rt_st_dtypes[t->dtype];
    bool raw_fp8_u8 = (dst->dtype == DT_U8 && fd->size == 1 &&
                       (strcmp(fd->name, "F8_E4M3") == 0 || strcmp(fd->name, "F8_E5M2") == 0));
    bool same = (fd->rt >= 0 && (RtDtype)fd->rt == dst->dtype) || raw_fp8_u8;
    int sc = fd->rt >= 0 ? rt_st_float_code((RtDtype)fd->rt) : -1;
    int dc = rt_st_float_code(dst->dtype);
    if (!same && (sc < 0 || dc < 0)) {
        RT_ST_ERR("ERR_DTYPE", "cannot load %s tensor into a slot of dtype %d", fd->name, (int)dst->dtype);
        return false;
    }
    if (elem_off > (uint64_t)dst->numel || t->numel > (uint64_t)dst->numel - elem_off) {
        RT_ST_ERR("ERR_INVALID_ARG", "tensor (%" PRIu64 " elements) does not fit the slot at offset %" PRIu64,
                  t->numel, elem_off);
        return false;
    }
    if (t->numel == 0) return true;
    size_t es = rt_dtype_size(dst->dtype);
    uint64_t nbytes = t->end - t->begin;
    const RtStShard *sh = &f->shards[t->shard];
    if (!dst->is_cuda) {
        uint8_t *h = (uint8_t *)dst->host_ptr + elem_off * es;
        if (!same) {
            RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a CUDA session");
            return false;
        }
        if (atomic_stage) {
            /* Atomic staging for SAFETENSORS_LOAD_INTO: commit into caller's existing slot ONLY after
             * all pread streams complete so any mid-transfer EOF/truncation leaves dst 100% untouched. */
            uint8_t *stg = (uint8_t *)malloc((size_t)nbytes);
            if (!stg) {
                RT_ST_ERR("ERR_OOM", "SAFETENSORS_LOAD_INTO staging buffer OOM");
                return false;
            }
            bool ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, 0, stg, errcode, errbuf, errsz);
            if (ok) memcpy(h, stg, (size_t)nbytes);
            free(stg);
            return ok;
        }
        return rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, 0, h, errcode, errbuf, errsz);
    }
    CUdeviceptr d = dst->dev_ptr + (CUdeviceptr)(elem_off * es);
    if (same) return rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, d, NULL, errcode, errbuf, errsz);
    if (!rt_st_cuda_ok(st) || !rt_st_ensure_module(st, s, errcode, errbuf, errsz)) {
        if (errcode && !errcode[0]) RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a real CUDA device");
        return false;
    }
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)nbytes, &tmp, &talloc)) {
        RT_ST_ERR("ERR_OOM", "temporary device buffer allocation failed");
        return false;
    }
    bool ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, tmp, NULL, errcode, errbuf, errsz);
    if (ok) {
        uint64_t n = t->numel;
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        uint64_t threads = n < (uint64_t)1 << 26 ? n : (uint64_t)1 << 26;
        ok = rt_st_launch(st, s->fn_convert, threads, params, errcode, errbuf, errsz) > 0;
    }
    rt_cuda_free_dev(st, tmp, talloc);
    return ok;
}

/* One SAFETENSORS_LOAD_QUANT_W4 source, a whole 2-D tensor or its [r0, r0 + nr) x [c0, c0 + nc) window. */
typedef struct {
    int idx;
    uint64_t r0, nr, c0, nc;
} RtStQuantSrc;

/* Resolves a name token, splitting an optional "@r0:nr:c0:nc" window (decimal, all four fields) off the end. */
static int rt_st_quant_src(const RtStFile *f, const char *tok, RtStQuantSrc *src) {
    memset(src, 0, sizeof(*src));
    src->idx = -1;
    const char *at = strrchr(tok, '@');
    uint64_t v[4] = {0, 0, 0, 0};
    bool sliced = false;
    if (at && at != tok && at[1]) {
        int colons = 0, digits = 0;
        bool good = true;
        for (const char *q = at + 1; *q && good; ++q) {
            if (*q == ':') {
                good = digits > 0;
                colons++;
                digits = 0;
            } else {
                good = *q >= '0' && *q <= '9' && ++digits <= 19;
            }
        }
        if (good && colons == 3 && digits > 0) {
            unsigned long long a0 = 0, a1 = 0, a2 = 0, a3 = 0;
            sliced = sscanf(at + 1, "%llu:%llu:%llu:%llu", &a0, &a1, &a2, &a3) == 4;
            v[0] = a0, v[1] = a1, v[2] = a2, v[3] = a3;
        }
    }
    if (sliced) {
        size_t blen = (size_t)(at - tok);
        char base[RT_ST_MAX_NAME * 3 + 1];
        if (blen >= sizeof(base)) return -1;
        memcpy(base, tok, blen);
        base[blen] = '\0';
        src->idx = rt_st_lookup(f, base);
    } else {
        src->idx = rt_st_lookup(f, tok);
    }
    if (src->idx < 0) return -1;
    const RtStTensor *t = &f->tensors[src->idx];
    if (t->rank != 2) return src->idx;
    if (!sliced) {
        src->nr = t->shape[0];
        src->nc = t->shape[1];
        return src->idx;
    }
    if (v[1] == 0 || v[3] == 0 || v[0] > t->shape[0] || v[1] > t->shape[0] - v[0] || v[2] > t->shape[1] ||
        v[3] > t->shape[1] - v[2])
        return -2;
    src->r0 = v[0];
    src->nr = v[1];
    src->c0 = v[2];
    src->nc = v[3];
    return src->idx;
}

static bool rt_st_quant_upload(RtState *st, RtStState *s, const RtStFile *f, const RtStQuantSrc *q, CUdeviceptr raw,
                               char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *t = &f->tensors[q->idx];
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = (uint64_t)rt_st_dtypes[t->dtype].size, row_bytes = t->shape[1] * es;
    uint64_t off = sh->data_off + t->begin + q->r0 * row_bytes;
    if (q->c0 == 0 && q->nc == t->shape[1])
        return rt_st_upload(st, s, sh, off, q->nr * row_bytes, raw, NULL, errcode, errbuf, errsz);
    return rt_st_upload_strided_rows(st, s, sh, off, q->nr, row_bytes, q->c0 * es, q->nc * es, q->nc * es, raw,
                                     errcode, errbuf, errsz);
}

/* True iff two live CUDA slots refer to the same slot or overlapping byte ranges (incl. distinct DLPack views). */
static bool rt_st_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    uint64_t ab = (uint64_t)a->nbytes, bb = (uint64_t)b->nbytes;
    if (!a0 || !b0 || ab == 0 || bb == 0) return false;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

static bool rt_st_quant_w4(RtState *st, RtStState *s, RtStFile *f, char **names, int nnames, RtSlot *packed,
                           RtSlot *scales, RtSlot *codes, int group, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_ST_ERR("ERR_UNSUPPORTED", "SAFETENSORS_LOAD_QUANT_W4 requires an sm_80+ CUDA device");
        return false;
    }
    if (group != 32 && group != 64 && group != 128) {
        RT_ST_ERR("ERR_INVALID_ARG", "group must be 32, 64 or 128");
        return false;
    }
    RtStQuantSrc src[64];
    if (nnames < 1 || nnames > 64) {
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_LOAD_QUANT_W4 takes 1 to 64 tensor names");
        return false;
    }
    uint64_t K = 0, N = 0, max_bytes = 0;
    for (int i = 0; i < nnames; ++i) {
        int ti = rt_st_quant_src(f, names[i], &src[i]);
        if (ti == -2) {
            RT_ST_ERR("ERR_INVALID_ARG", "slice of %.200s outside the tensor (or empty)", names[i]);
            return false;
        }
        if (ti < 0) {
            RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", names[i]);
            return false;
        }
        const RtStTensor *t = &f->tensors[ti];
        int rt = rt_st_dtypes[t->dtype].rt;
        if (t->rank != 2 || rt < 0 || rt_st_float_code((RtDtype)rt) < 0) {
            RT_ST_ERR("ERR_INVALID_ARG", "tensor %.200s must be a 2-D f32/bf16/f16 matrix", names[i]);
            return false;
        }
        if (i == 0) K = src[i].nc;
        if (src[i].nc != K || src[i].nr == 0) {
            RT_ST_ERR("ERR_INVALID_ARG", "tensors must share K and have rows");
            return false;
        }
        if (src[i].nr > 0x7fffffffULL || N + src[i].nr > 0x7fffffffULL) {
            RT_ST_ERR("ERR_INVALID_ARG", "total rows N must stay below 2^31");
            return false;
        }
        N += src[i].nr;
        uint64_t bytes = src[i].nr * src[i].nc * (uint64_t)rt_st_dtypes[t->dtype].size;
        if (bytes > max_bytes) max_bytes = bytes;
    }
    if (K == 0 || K % (uint64_t)group != 0 || N > 0x7fffffffULL || K > 0x7fffffffULL) {
        RT_ST_ERR("ERR_INVALID_ARG", "K must be a positive multiple of the group size");
        return false;
    }
    uint32_t n32 = (uint32_t)N, k32 = (uint32_t)K, g32 = (uint32_t)group;
    uint32_t padded_k = rt_w4t_ceil_div(k32, 128u) * 128u;
    uint64_t words = rt_w4t_packed_words(n32, padded_k);
    uint64_t code_words = N * ((K + 7u) / 8u);
    uint64_t nscales = N * (K / (uint64_t)group);
    if (packed->is_mmap || rt_slot_is_readonly(packed) || packed->is_kv_pool ||
        scales->is_mmap || rt_slot_is_readonly(scales) || scales->is_kv_pool ||
        (codes && (codes->is_mmap || rt_slot_is_readonly(codes) || codes->is_kv_pool))) {
        RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        return false;
    }
    if (words > UINT32_MAX || !packed->is_cuda || packed->dtype != DT_U32 || (uint64_t)packed->numel != words ||
        !scales->is_cuda || scales->dtype != DT_F32 || (uint64_t)scales->numel != nscales ||
        (codes && (!codes->is_cuda || codes->dtype != DT_U32 || (uint64_t)codes->numel != code_words)) ||
        rt_st_slots_overlap(packed, scales) ||
        (codes && (rt_st_slots_overlap(codes, packed) || rt_st_slots_overlap(codes, scales)))) {
        RT_ST_ERR("ERR_INVALID_ARG", "packed must be u32[%" PRIu64 "], scales f32[%" PRIu64 "], codes 0 or u32[%" PRIu64 "]",
                  words, nscales, code_words);
        return false;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return false;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (ok && !codes) ok = rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &cbuf, &cbuf_alloc);
    if (!ok) {
        RT_ST_ERR("ERR_OOM", "temporary device buffers for quantization could not be allocated");
    }
    CUdeviceptr pc = codes ? codes->dev_ptr : cbuf;
    CUdeviceptr ps = scales->dev_ptr, pp = packed->dev_ptr;
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
        ok = false;
    }
    uint32_t row_off = 0;
    for (int i = 0; ok && i < nnames; ++i) {
        const RtStTensor *t = &f->tensors[src[i].idx];
        ok = rt_st_quant_upload(st, s, f, &src[i], raw, errcode, errbuf, errsz);
        if (!ok) break;
        int sdt = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt);
        uint32_t rows = (uint32_t)src[i].nr;
        void *params[] = {&raw, &sdt, &pc, &ps, &rows, &k32, &g32, &row_off, &err};
        uint64_t threads = (uint64_t)rows * (k32 / g32) * 32u;
        ok = rt_st_launch(st, s->fn_quant, threads, params, errcode, errbuf, errsz) > 0;
        row_off += rows;
    }
    if (ok) {
        void *params[] = {&pc, &pp, &n32, &k32, &padded_k};
        ok = rt_st_launch(st, st->cu.fn_w4t_pack, words, params, errcode, errbuf, errsz) > 0;
    }
    uint32_t flag = 0;
    if (ok) {
        /* Read the flag on the session stream (it may be a non-blocking side stream). */
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (cp && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
            /* A bounded comm-join wait expired (groups aborted, streams drained): not a fault (C5 review R-5). */
            RT_ST_ERR("ERR_DIST_TIMEOUT", "quantization error-flag readback timed out behind a comm join");
            ok = false;
        } else if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_ST_ERR("ERR_SESSION_POISONED", "quantization error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_ST_ERR("ERR_INVALID_ARG", "non-finite weights found while quantizing");
            ok = false;
        }
    }
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)nnames;
    return ok;
}

static bool rt_st_quant_w4_slice(RtState *st, RtStState *s, RtStFile *f, const char *name, RtSlot *codes,
                                 RtSlot *scales, int group, uint64_t row_off, uint64_t nrows, uint64_t col_off,
                                 uint64_t ncols, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_ST_ERR("ERR_UNSUPPORTED", "SAFETENSORS_LOAD_QUANT_W4_SLICE requires an sm_80+ CUDA device");
        return false;
    }
    if (group != 32 && group != 64 && group != 128) {
        RT_ST_ERR("ERR_INVALID_ARG", "group must be 32, 64 or 128");
        return false;
    }
    int ti = rt_st_lookup(f, name);
    if (ti < 0) {
        RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    int rt_dt = rt_st_dtypes[t->dtype].rt;
    int sdt = rt_dt >= 0 ? rt_st_float_code((RtDtype)rt_dt) : -1;
    if (t->rank != 2 || sdt < 0) {
        RT_ST_ERR("ERR_INVALID_ARG", "tensor %.200s must be a 2-D f32/bf16/f16 matrix", name);
        return false;
    }
    if (nrows == 0 || ncols == 0 || row_off > t->shape[0] || nrows > t->shape[0] - row_off ||
        col_off > t->shape[1] || ncols > t->shape[1] - col_off ||
        ncols % (uint64_t)group != 0 || nrows > 0x7fffffffULL || ncols > 0x7fffffffULL) {
        RT_ST_ERR("ERR_INVALID_ARG", "invalid W4 slice geometry for %.200s", name);
        return false;
    }
    uint64_t code_words = nrows * ((ncols + 7u) / 8u);
    uint64_t nscales = nrows * (ncols / (uint64_t)group);
    if (codes->is_mmap || rt_slot_is_readonly(codes) || codes->is_kv_pool ||
        scales->is_mmap || rt_slot_is_readonly(scales) || scales->is_kv_pool) {
        RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        return false;
    }
    if (!codes->is_cuda || (codes->dtype != DT_U32 && codes->dtype != DT_I32) || (uint64_t)codes->numel != code_words ||
        !scales->is_cuda || scales->dtype != DT_F32 || (uint64_t)scales->numel != nscales ||
        rt_st_slots_overlap(codes, scales)) {
        RT_ST_ERR("ERR_INVALID_ARG", "codes must be u32/i32[%" PRIu64 "], scales f32[%" PRIu64 "]",
                  code_words, nscales);
        return false;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz)) return false;

    uint64_t es = (uint64_t)rt_st_dtypes[t->dtype].size;
    uint64_t dst_row_bytes = ncols * es;
    uint64_t src_row_bytes = t->shape[1] * es;
    uint64_t total_slice_bytes = nrows * dst_row_bytes;
    uint64_t raw_cap = 16ULL * 1024ULL * 1024ULL;
    if (raw_cap < dst_row_bytes) raw_cap = dst_row_bytes;
    if (raw_cap > total_slice_bytes) raw_cap = total_slice_bytes;
    uint32_t chunk_rows = (uint32_t)(raw_cap / dst_row_bytes);
    if (chunk_rows < 1u) chunk_rows = 1u;
    if ((uint64_t)chunk_rows > nrows) chunk_rows = (uint32_t)nrows;

    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)((uint64_t)chunk_rows * dst_row_bytes), &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) {
        RT_ST_ERR("ERR_OOM", "temporary device buffers for slice quantization could not be allocated");
    }
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
        ok = false;
    }
    const RtStShard *sh = &f->shards[t->shard];
    CUdeviceptr pc = codes->dev_ptr, ps = scales->dev_ptr;
    uint32_t k32 = (uint32_t)ncols, g32 = (uint32_t)group;
    bool full_cols = (col_off == 0 && ncols == t->shape[1]);
    for (uint32_t r0 = 0; ok && r0 < (uint32_t)nrows; r0 += chunk_rows) {
        uint32_t take = (uint32_t)nrows - r0;
        if (take > chunk_rows) take = chunk_rows;
        uint64_t off = sh->data_off + t->begin + (row_off + (uint64_t)r0) * src_row_bytes;
        if (full_cols) {
            ok = rt_st_upload(st, s, sh, off, (uint64_t)take * dst_row_bytes, raw, NULL, errcode, errbuf, errsz);
        } else {
            ok = rt_st_upload_strided_rows(st, s, sh, off, take, src_row_bytes, col_off * es, dst_row_bytes,
                                           dst_row_bytes, raw, errcode, errbuf, errsz);
        }
        if (!ok) break;
        void *params[] = {&raw, &sdt, &pc, &ps, &take, &k32, &g32, &r0, &err};
        uint64_t threads = (uint64_t)take * (uint64_t)(k32 / g32) * 32u;
        ok = rt_st_launch(st, s->fn_quant, threads, params, errcode, errbuf, errsz) > 0;
    }
    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (cp && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
            RT_ST_ERR("ERR_DIST_TIMEOUT", "quantization error-flag readback timed out behind a comm join");
            ok = false;
        } else if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_ST_ERR("ERR_SESSION_POISONED", "quantization error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_ST_ERR("ERR_INVALID_ARG", "non-finite weights found while quantizing slice");
            ok = false;
        }
    }
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded++;
    return ok;
}

static bool rt_st_load_slice_into(RtState *st, RtStState *s, RtStFile *f, const char *name, RtSlot *dst,
                                  uint64_t row_off, uint64_t nrows, uint64_t col_off, uint64_t ncols,
                                  char *errcode, char *errbuf, size_t errsz) {
    int ti = rt_st_lookup(f, name);
    if (ti < 0) {
        RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
        return false;
    }
    if (dst->is_mmap || rt_slot_is_readonly(dst) || dst->is_kv_pool) {
        RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    const RtStDtypeInfo *fd = &rt_st_dtypes[t->dtype];
    if (t->rank != 2 || fd->rt < 0 || (RtDtype)fd->rt != dst->dtype || !dst->is_cuda) {
        RT_ST_ERR("ERR_DTYPE", "SAFETENSORS_LOAD_SLICE_INTO requires a 2-D tensor matching the CUDA slot dtype");
        return false;
    }
    if (nrows == 0 || ncols == 0 || row_off > t->shape[0] || nrows > t->shape[0] - row_off ||
        col_off > t->shape[1] || ncols > t->shape[1] - col_off || nrows > (uint64_t)dst->numel / ncols) {
        RT_ST_ERR("ERR_INVALID_ARG", "slice [%" PRIu64 "+%" PRIu64 ", %" PRIu64 "+%" PRIu64 "] invalid for %.200s",
                  row_off, nrows, col_off, ncols, name);
        return false;
    }
    uint64_t es = (uint64_t)fd->size;
    uint64_t src_row_bytes = t->shape[1] * es;
    uint64_t copy_bytes = ncols * es;
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t off = sh->data_off + t->begin + row_off * src_row_bytes;
    bool ok;
    if (col_off == 0 && ncols == t->shape[1]) {
        ok = rt_st_upload(st, s, sh, off, nrows * copy_bytes, dst->dev_ptr, NULL, errcode, errbuf, errsz);
    } else {
        ok = rt_st_upload_strided_rows(st, s, sh, off, nrows, src_row_bytes, col_off * es, copy_bytes, copy_bytes,
                                       dst->dev_ptr, errcode, errbuf, errsz);
    }
    if (ok) s->tensors_loaded++;
    return ok;
}

/* ---------------------------------------------------------------------------
 * Writer
 * ------------------------------------------------------------------------- */
static void rt_st_writer_reset(RtStWriter *w) {
    for (uint32_t i = 0; i < w->n; ++i) free(w->entries[i].name);
    free(w->entries);
    free(w->name_index);
    uint32_t gen = w->gen;
    memset(w, 0, sizeof(*w));
    w->gen = gen;
}

static RtStWriter *rt_st_writer(RtStState *s, const char *tok) {
    uint64_t wid = 0;
    if (!rt_parse_u64(tok, &wid) || wid == 0) return NULL;
    uint64_t idx = (wid - 1) % RT_ST_MAX_WRITERS, gen = (wid - 1) / RT_ST_MAX_WRITERS;
    RtStWriter *w = &s->writers[idx];
    return (w->in_use && w->gen == gen) ? w : NULL;
}

/* Minimum JSON bytes of one header entry besides its escaped name body:
 * ',' (1) + 2 quotes + ':{"dtype":"' (11) + 2-char dtype + '","shape":[' (11) + '],"data_offsets":[' (18) + "0,0" (3)
 * + ']}' (2) = 50. */
#define RT_ST_ENTRY_MIN_JSON 50u

/* Exact length of the JSON string body rt_st_json_str emits for (s, n), without the quotes. */
static uint64_t rt_st_json_len(const char *s, size_t n) {
    uint64_t len = 0;
    for (size_t i = 0; i < n; ++i) {
        unsigned char c = (unsigned char)s[i];
        len += (c == '"' || c == '\\') ? 2u : (c < 0x20 ? 6u : 1u);
    }
    return len;
}

static uint32_t rt_st_name_hash(const char *s, size_t n) {
    uint32_t h = 2166136261u; /* FNV-1a */
    for (size_t i = 0; i < n; ++i) h = (h ^ (uint8_t)s[i]) * 16777619u;
    return h;
}

/* Inserts entry idx (already stored in w->entries) into the name index; capacity is reserved beforehand. */
static void rt_st_writer_index_put(RtStWriter *w, uint32_t idx) {
    const RtStWriterEntry *e = &w->entries[idx];
    uint32_t mask = w->hcap - 1u;
    for (uint32_t p = rt_st_name_hash(e->name, e->name_len) & mask;; p = (p + 1u) & mask) {
        if (w->name_index[p] == 0) {
            w->name_index[p] = idx + 1u;
            return;
        }
    }
}

/* Keeps the index at most half full for n entries, rehashing on growth. */
static bool rt_st_writer_index_reserve(RtStWriter *w, uint32_t n) {
    if (w->hcap >= 2u * n && w->hcap) return true;
    uint32_t nc = w->hcap ? w->hcap : 128u;
    while (nc < 2u * n) nc *= 2u;
    uint32_t *ni = (uint32_t *)calloc(nc, sizeof(*ni));
    if (!ni) return false;
    free(w->name_index);
    w->name_index = ni;
    w->hcap = nc;
    for (uint32_t i = 0; i < w->n; ++i) rt_st_writer_index_put(w, i);
    return true;
}

/* True when the writer already holds a tensor named (name, n). */
static bool rt_st_writer_find(const RtStWriter *w, const char *name, uint32_t n) {
    if (!w->hcap) return false;
    uint32_t mask = w->hcap - 1u;
    for (uint32_t p = rt_st_name_hash(name, n) & mask;; p = (p + 1u) & mask) {
        uint32_t v = w->name_index[p];
        if (v == 0) return false;
        const RtStWriterEntry *e = &w->entries[v - 1u];
        if (e->name_len == n && memcmp(e->name, name, n) == 0) return true;
    }
}

/* Appends a JSON string literal for (s, n) to buf. */
static bool rt_st_json_str(char **buf, size_t *len, size_t *cap, const char *s, size_t n) {
    if (!buf || !len || !cap || (n > 0u && !s)) return false;
    size_t esc = 0, need = 0;
    if (__builtin_mul_overflow(n, (size_t)6u, &esc) ||
        __builtin_add_overflow(esc, (size_t)3u, &esc) ||
        __builtin_add_overflow(*len, esc, &need) ||
        need > (size_t)PTRDIFF_MAX) return false;
    if (need > *cap) {
        size_t nc = *cap ? *cap : 4096u;
        while (nc < need) nc = (nc > (size_t)PTRDIFF_MAX / 2u) ? need : nc * 2u;
        char *nb = (char *)realloc(*buf, nc);
        if (!nb) return false;
        *buf = nb;
        *cap = nc;
    }
    char *o = *buf + *len;
    *o++ = '"';
    for (size_t i = 0; i < n; ++i) {
        unsigned char c = (unsigned char)s[i];
        if (c == '"' || c == '\\') { *o++ = '\\'; *o++ = (char)c; }
        else if (c < 0x20) { o += snprintf(o, 7u, "\\u%04x", c); }
        else *o++ = (char)c;
    }
    *o++ = '"';
    *len = (size_t)(o - *buf);
    return true;
}

static bool rt_st_appendf(char **buf, size_t *len, size_t *cap, const char *fmt, ...) __attribute__((format(printf, 4, 5)));
static bool rt_st_appendf(char **buf, size_t *len, size_t *cap, const char *fmt, ...) {
    if (!buf || !len || !cap || !fmt) return false;
    char tmp[512];
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(tmp, sizeof(tmp), fmt, ap);
    va_end(ap);
    if (n < 0 || (size_t)n >= sizeof(tmp)) return false;
    size_t need = 0;
    if (__builtin_add_overflow(*len, (size_t)n, &need) ||
        __builtin_add_overflow(need, (size_t)1u, &need) ||
        need > (size_t)PTRDIFF_MAX) return false;
    if (need > *cap) {
        size_t nc = *cap ? *cap : 4096u;
        while (nc < need) nc = (nc > (size_t)PTRDIFF_MAX / 2u) ? need : nc * 2u;
        char *nb = (char *)realloc(*buf, nc);
        if (!nb) return false;
        *buf = nb;
        *cap = nc;
    }
    memcpy(*buf + *len, tmp, (size_t)n);
    *len += (size_t)n;
    return true;
}

static bool rt_st_write_all(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    while (len > 0) {
        ssize_t n = write(fd, p, len);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        p += n;
        len -= (size_t)n;
    }
    return true;
}

static bool rt_st_commit(RtState *st, RtStState *s, RtStWriter *w, char *payload, size_t psz,
                         char *errcode, char *errbuf, size_t errsz) {
    /* Resolve and validate every entry first. */
    for (uint32_t i = 0; i < w->n; ++i) {
        RtSlot *sl = rt_lookup_handle(st, w->entries[i].handle);
        if (!sl) {
            RT_ST_ERR("ERR_STALE_HANDLE", "tensor %u of the writer references a freed slot", i);
            return false;
        }
        if (rt_st_dtype_from_rt(sl->dtype) < 0) {
            RT_ST_ERR("ERR_DTYPE", "slot dtype %d has no safetensors dtype", (int)sl->dtype);
            return false;
        }
        RtStWriterEntry *e = &w->entries[i];
        if (e->rank == 0xff) { /* 1-D default shape */
            e->rank = 1;
            e->shape[0] = (uint64_t)sl->numel;
        }
        /* Any overflowing partial product fails here: the loader rejects it too, even when a later 0 dim would
         * make the saturated product 0 and match an empty slot. */
        uint64_t numel = 1;
        for (uint8_t d = 0; d < e->rank; ++d) {
            if (__builtin_mul_overflow(numel, e->shape[d], &numel)) {
                RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %u overflows 64-bit element counts", i);
                return false;
            }
        }
        if (numel != (uint64_t)sl->numel) {
            RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %u has %" PRIu64 " elements, slot has %" PRId64,
                      i, numel, sl->numel);
            return false;
        }
    }
    char *hdr = NULL;
    size_t hlen = 0, hcap = 0;
    bool ok = rt_st_appendf(&hdr, &hlen, &hcap, "{\"__metadata__\":{\"format\":\"pt\",\"writer\":\"alien-ml\"}");
    uint64_t off = 0;
    for (uint32_t i = 0; ok && i < w->n; ++i) {
        RtStWriterEntry *e = &w->entries[i];
        RtSlot *sl = rt_lookup_handle(st, e->handle);
        int di = rt_st_dtype_from_rt(sl->dtype);
        ok = rt_st_appendf(&hdr, &hlen, &hcap, ",") && rt_st_json_str(&hdr, &hlen, &hcap, e->name, e->name_len) &&
             rt_st_appendf(&hdr, &hlen, &hcap, ":{\"dtype\":\"%s\",\"shape\":[", rt_st_dtypes[di].name);
        for (uint8_t d = 0; ok && d < e->rank; ++d)
            ok = rt_st_appendf(&hdr, &hlen, &hcap, "%s%" PRIu64, d ? "," : "", e->shape[d]);
        ok = ok && rt_st_appendf(&hdr, &hlen, &hcap, "],\"data_offsets\":[%" PRIu64 ",%" PRIu64 "]}", off, off + sl->nbytes);
        off += sl->nbytes;
    }
    ok = ok && rt_st_appendf(&hdr, &hlen, &hcap, "}");
    while (ok && (8 + hlen) % 8 != 0) ok = rt_st_appendf(&hdr, &hlen, &hcap, " ");
    if (ok && (uint64_t)hlen > RT_ST_MAX_HEADER) {
        free(hdr);
        RT_ST_ERR("ERR_INVALID_ARG", "header of %zu bytes exceeds the 100 MiB loader limit", hlen);
        return false;
    }
    if (!ok) {
        free(hdr);
        RT_ST_ERR("ERR_OOM", "header construction failed");
        return false;
    }
    /* Re-resolve at commit time: the confined walk yields the destination directory fd, and the data goes to an
     * exclusive 0600 temp file in it that is renamed over the leaf only if the leaf may be replaced. */
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
        free(hdr);
        RT_ST_ERR(pcode, "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        return false;
    }
    char tmp_path[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(&ref, (unsigned long long)w->gen * RT_ST_MAX_WRITERS + (unsigned long long)(w - s->writers),
                              tmp_path, sizeof(tmp_path));
    if (fd < 0) {
        free(hdr);
        rt_pg_release(&ref);
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: cannot create the output file in its directory");
        return false;
    }
    uint8_t lenb[8];
    for (int i = 0; i < 8; ++i) lenb[i] = (uint8_t)((uint64_t)hlen >> (8 * i));
    ok = rt_st_write_all(fd, lenb, 8) && rt_st_write_all(fd, hdr, hlen);
    free(hdr);
    if (!ok) RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
    bool need_sync = false;
    for (uint32_t i = 0; ok && i < w->n; ++i) {
        RtSlot *sl = rt_lookup_handle(st, w->entries[i].handle);
        if (!sl->is_cuda) {
            ok = rt_st_write_all(fd, sl->host_ptr, sl->nbytes);
            if (!ok) RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
            continue;
        }
        if (!need_sync) {
            if (rt_cuda_sync(st) != CUDA_SUCCESS) {
                RT_ST_ERR("ERR_SESSION_POISONED", "stream sync before save failed");
                ok = false;
                break;
            }
            need_sync = true;
        }
        rt_st_pinned_init(st, s);
        uint8_t *heap = NULL;
        void *buf = s->pinned[0];
        if (!buf) {
            heap = (uint8_t *)malloc(RT_ST_CHUNK);
            buf = heap;
        }
        if (!buf) {
            RT_ST_ERR("ERR_OOM", "download buffer allocation failed");
            ok = false;
            break;
        }
        /* The pinned buffers may still be the source of an in-flight upload: reusing one after a failed wait
         * would download over a buffer the device may still read. */
        for (int b = 0; ok && b < 2; ++b) {
            if (!rt_st_wait_buf(st, s, b)) {
                RT_ST_ERR("ERR_SESSION_POISONED", "staging buffer event wait failed during save");
                ok = false;
            }
        }
        for (size_t done = 0; ok && done < sl->nbytes;) {
            size_t len = sl->nbytes - done < RT_ST_CHUNK ? sl->nbytes - done : RT_ST_CHUNK;
            if (st->cu.cuMemcpyDtoH_v2(buf, sl->dev_ptr + done, len) != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_SESSION_POISONED", "cuMemcpyDtoH failed during save");
                ok = false;
            } else if (!rt_st_write_all(fd, buf, len)) {
                RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
                ok = false;
            }
            done += len;
        }
        free(heap);
    }
    if (close(fd) != 0 && ok) {
        RT_ST_ERR("ERR_IO", "close failed: %s", strerror(errno));
        ok = false;
    }
    if (ok && !rt_pg_commit_tmp(&ref, tmp_path, &pmsg)) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        rt_pg_release(&ref);
        return false;
    }
    if (!ok) {
        unlinkat(ref.dirfd, tmp_path, 0);
        rt_pg_release(&ref);
        return false;
    }
    rt_pg_release(&ref);
    uint64_t total = 8u + (uint64_t)hlen + off;
    s->bytes_saved += total;
    snprintf(payload, psz, "%" PRIu64, total);
    return true;
}

/* Parses "name[:d0xd1x...]" (name percent-decoded) into a writer entry. */
static bool rt_st_parse_spec(const char *tok, RtStWriterEntry *e) {
    char buf[RT_ST_MAX_NAME * 3 + 512];
    size_t tl = strlen(tok);
    if (tl >= sizeof(buf)) return false;
    memcpy(buf, tok, tl + 1);
    char *colon = strchr(buf, ':');
    e->rank = 0xff;
    if (colon) {
        *colon = '\0';
        char *p = colon + 1;
        e->rank = 0;
        if (strcmp(p, "s") != 0) { /* "s" = scalar */
            for (;;) {
                if (e->rank >= RT_ST_MAX_RANK || *p < '0' || *p > '9') return false;
                char *end = NULL;
                errno = 0;
                unsigned long long v = strtoull(p, &end, 10);
                if (errno || end == p) return false;
                e->shape[e->rank++] = (uint64_t)v;
                if (*end == '\0') break;
                if (*end != 'x') return false;
                p = end + 1;
            }
        }
    }
    char name[RT_ST_MAX_NAME + 1];
    size_t nl = 0;
    if (!rt_st_pct_decode(buf, name, sizeof(name), &nl) || nl == 0 || strcmp(name, "__metadata__") == 0) return false;
    for (size_t i = 0; i < nl;) { /* names must stay valid UTF-8 so the loader can read the file back */
        size_t ul = rt_st_utf8_len((const uint8_t *)name + i, (const uint8_t *)name + nl);
        if (ul == 0) return false;
        i += ul;
    }
    e->name = strdup(name);
    e->name_len = (uint32_t)nl;
    return e->name != NULL;
}

/* ---------------------------------------------------------------------------
 * Teardown
 * ------------------------------------------------------------------------- */
RT_ST_UNUSED static void rt_safetensors_teardown(RtState *st) {
    rt_pg_cleanup_session(st); /* session-scoped SAVE / PROF_EXPORT_CHROME outputs (rt_path_guard.h) */
#ifdef RT_STATE_HAS_SAFETENSORS
    RtStState *s = (RtStState *)st->safetensors;
    st->safetensors = NULL;
#else
    RtStState *s = rt_st_side_take(st);
#endif
    if (!s) return;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i) rt_st_close_file(&s->files[i]);
    for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) rt_st_writer_reset(&s->writers[i]);
    if (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        /* Pending convert / quantize kernels may still reference the module. */
        if (st->cu.stream) (void)rt_cuda_sync(st);
        for (int b = 0; b < 2; ++b) {
            if (s->ev_pending[b] && s->ev[b] && st->cu.cuEventSynchronize)
                (void)st->cu.cuEventSynchronize(s->ev[b]);
            if (s->ev[b] && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(s->ev[b]);
            if (s->pinned[b] && s->cuMemFreeHost) (void)s->cuMemFreeHost(s->pinned[b]);
        }
        if (s->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(s->mod);
    } else if (st->cu.is_capturing || st->cu.capture_stuck) {
        for (int b = 0; b < 2; ++b) {
            if (s->pinned[b]) (void)rt_cublas_defer_stuck_handle(s->pinned[b]);
        }
        if (s->mod) (void)rt_cublas_defer_stuck_handle((void *)s->mod);
    }
    free(s);
}

/* Drops every inherited safetensors side-table entry in a fork() child: unmaps and closes child
 * file descriptors and frees child heap state without calling CUDA or unlinking parent files. */
RT_ST_UNUSED static void rt_safetensors_fork_drop_all(void) {
#ifndef RT_STATE_HAS_SAFETENSORS
    pthread_mutex_lock(&g_rt_st_mu);
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        RtStState *s = g_rt_st_slots[i].state;
        g_rt_st_slots[i].owner = NULL;
        g_rt_st_slots[i].state = NULL;
        if (!s) continue;
        for (int f = 0; f < RT_ST_MAX_FILES; ++f) rt_st_close_file(&s->files[f]);
        for (int w = 0; w < RT_ST_MAX_WRITERS; ++w) rt_st_writer_reset(&s->writers[w]);
        free(s);
    }
    pthread_mutex_unlock(&g_rt_st_mu);
#endif
}

/* ---------------------------------------------------------------------------
 * Dispatcher: 1 = handled OK, -1 = handled error, 0 = not a SAFETENSORS_ verb
 * ------------------------------------------------------------------------- */
RT_NOINLINE RT_ST_UNUSED static int rt_safetensors_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SAFETENSORS_", 12) != 0) return 0;
    payload[0] = '\0';
    const char *op = verb + 12;
    if (st->is_cuda && st->cu.is_capturing) {
        RT_ST_ERR("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
        return -1;
    }
    RtStState *s = rt_st_state(st);
    if (!s) {
        RT_ST_ERR("ERR_OOM", "safetensors state allocation failed");
        return -1;
    }
    if (strcmp(op, "OPEN") == 0) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_OPEN expects path"); return -1; }
        return rt_st_open(st, s, toks[3], payload, psz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(op, "OPEN_INDEX") == 0) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_OPEN_INDEX expects path"); return -1; }
        return rt_st_open_index(st, s, toks[3], payload, psz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(op, "STAT") == 0) {
        int nf = 0, nw = 0;
        for (int i = 0; i < RT_ST_MAX_FILES; ++i) nf += s->files[i].in_use;
        for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) nw += s->writers[i].in_use;
        snprintf(payload, psz, "open_files=%d open_writers=%d tensors_loaded=%" PRIu64 " bytes_loaded=%" PRIu64
                 " load_ms=%.3f load_gbps=%.3f bytes_saved=%" PRIu64 " pinned_bytes=%zu",
                 nf, nw, s->tensors_loaded, s->bytes_loaded, s->load_seconds * 1e3,
                 s->load_seconds > 0 ? (double)s->bytes_loaded / s->load_seconds / 1e9 : 0.0, s->bytes_saved,
                 s->pinned[0] ? 2 * RT_ST_CHUNK : (size_t)0);
        return 1;
    }
    if (strcmp(op, "SAVE_BEGIN") == 0) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_SAVE_BEGIN expects path"); return -1; }
        int slot = -1;
        for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) {
            if (!s->writers[i].in_use) { slot = i; break; }
        }
        if (slot < 0) { RT_ST_ERR("ERR_OOM", "too many open writers"); return -1; }
        RtStWriter *w = &s->writers[slot];
        if (!rt_st_pct_decode(toks[3], w->path, sizeof(w->path) - 64, NULL) || !w->path[0]) {
            w->path[0] = '\0';
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_BEGIN: bad path token");
            return -1;
        }
        /* Early policy check (repeated at COMMIT, where the file is actually written). */
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
            w->path[0] = '\0';
            RT_ST_ERR(pcode, "SAFETENSORS_SAVE_BEGIN: %s", pmsg);
            return -1;
        }
        rt_pg_release(&ref);
        w->in_use = true;
        w->gen++;
        snprintf(payload, psz, "%" PRIu64, (uint64_t)w->gen * RT_ST_MAX_WRITERS + (uint64_t)slot + 1u);
        return 1;
    }
    if (strcmp(op, "SAVE_ADD") == 0 || strcmp(op, "SAVE_COMMIT") == 0 || strcmp(op, "SAVE_ABORT") == 0) {
        bool add = op[5] == 'A' && op[6] == 'D';
        if (ntoks != (add ? 6 : 4)) {
            RT_ST_ERR("ERR_PARSE", "%s", add ? "SAFETENSORS_SAVE_ADD expects wid name[:shape] handle" : "expects wid");
            return -1;
        }
        RtStWriter *w = rt_st_writer(s, toks[3]);
        if (!w) { RT_ST_ERR("ERR_INVALID_ARG", "stale or unknown writer id"); return -1; }
        if (strcmp(op, "SAVE_ABORT") == 0) {
            rt_st_writer_reset(w);
            return 1;
        }
        if (!add) {
            bool ok = rt_st_commit(st, s, w, payload, psz, errcode, errbuf, errsz);
            rt_st_writer_reset(w);
            return ok ? 1 : -1;
        }
        uint64_t h = 0;
        RtStWriterEntry e;
        memset(&e, 0, sizeof(e));
        if (!rt_parse_u64(toks[5], &h) || !rt_lookup_handle(st, h)) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_SAVE_ADD: invalid handle");
            return -1;
        }
        if (!rt_st_parse_spec(toks[4], &e)) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: bad name[:d0xd1...] spec");
            return -1;
        }
        if (rt_st_writer_find(w, e.name, e.name_len)) {
            free(e.name);
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: duplicate tensor name");
            return -1;
        }
        if (w->n >= RT_ST_MAX_WRITER_TENSORS) {
            free(e.name);
            RT_ST_ERR("ERR_OOM", "writer holds too many tensors");
            return -1;
        }
        /* Header budget: the entry needs at least its escaped JSON name plus RT_ST_ENTRY_MIN_JSON bytes, so the
         * writer is refused here, long before COMMIT would build a header the loader rejects. */
        uint64_t need = w->header_min + rt_st_json_len(e.name, e.name_len) + RT_ST_ENTRY_MIN_JSON;
        if (need > RT_ST_MAX_HEADER) {
            free(e.name);
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: header would exceed the 100 MiB loader limit");
            return -1;
        }
        if (!rt_st_writer_index_reserve(w, w->n + 1)) {
            free(e.name);
            RT_ST_ERR("ERR_OOM", "writer index growth failed");
            return -1;
        }
        if (w->n == w->cap) {
            uint32_t nc = w->cap ? w->cap * 2 : 64;
            RtStWriterEntry *ne = (RtStWriterEntry *)realloc(w->entries, (size_t)nc * sizeof(*ne));
            if (!ne) { free(e.name); RT_ST_ERR("ERR_OOM", "writer growth failed"); return -1; }
            w->entries = ne;
            w->cap = nc;
        }
        e.handle = h;
        w->entries[w->n] = e;
        rt_st_writer_index_put(w, w->n);
        w->n++;
        w->header_min = need;
        return 1;
    }
    /* Remaining verbs address an open file. */
    if (ntoks < 4) { RT_ST_ERR("ERR_PARSE", "%s expects a file id", verb); return -1; }
    RtStFile *f = rt_st_file(s, toks[3]);
    if (!f) { RT_ST_ERR("ERR_INVALID_ARG", "stale or unknown safetensors file id"); return -1; }
    if (strcmp(op, "CLOSE") == 0) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_CLOSE expects fid"); return -1; }
        rt_st_close_file(f);
        return 1;
    }
    if (strcmp(op, "LIST") == 0) {
        uint64_t start = 0, max = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[4], &start) || !rt_parse_u64(toks[5], &max)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LIST expects fid start max");
            return -1;
        }
        int p0 = snprintf(payload, psz, "%u ", f->n);
        if (p0 < 0 || (size_t)p0 >= psz || psz - (size_t)p0 <= 24u) {
            RT_ST_ERR("ERR_INTERNAL", "payload too small");
            return -1;
        }
        size_t pos = (size_t)p0;
        size_t next_pos = pos + 24u; /* reserve room for the "next" field */
        char *body = payload + next_pos;
        size_t bsz = psz - next_pos, bp = 0;
        body[0] = '\0';
        uint64_t i = start;
        for (; i < f->n && i - start < max; ++i) {
            const RtStTensor *t = &f->tensors[i];
            size_t save = bp;
            char tmp[256];
            int nlen = snprintf(tmp, sizeof(tmp), "%s%" PRIu64 ":", bp ? " " : "", i);
            bool ok = nlen > 0 && (size_t)nlen < sizeof(tmp) && bp + (size_t)nlen + 1u < bsz;
            if (ok) { memcpy(body + bp, tmp, (size_t)nlen); bp += (size_t)nlen; body[bp] = '\0'; }
            ok = ok && rt_st_pct_encode(body, bsz, &bp, t->name, t->name_len);
            if (ok) {
                int w = snprintf(tmp, sizeof(tmp), ":%s:", rt_st_dtypes[t->dtype].name);
                size_t m = 0;
                ok = w > 0 && (size_t)w < sizeof(tmp);
                if (ok) m = (size_t)w;
                for (uint8_t d = 0; ok && d < t->rank; ++d) {
                    w = snprintf(tmp + m, sizeof(tmp) - m, "%s%" PRIu64, d ? "x" : "", t->shape[d]);
                    if (w < 0 || (size_t)w >= sizeof(tmp) - m) { ok = false; break; }
                    m += (size_t)w;
                }
                if (ok && t->rank == 0) {
                    w = snprintf(tmp + m, sizeof(tmp) - m, "s");
                    if (w < 0 || (size_t)w >= sizeof(tmp) - m) ok = false;
                    else m += (size_t)w;
                }
                if (ok) {
                    w = snprintf(tmp + m, sizeof(tmp) - m, ":%" PRIu64, t->end - t->begin);
                    if (w < 0 || (size_t)w >= sizeof(tmp) - m) ok = false;
                    else m += (size_t)w;
                }
                ok = ok && m > 0u && m < sizeof(tmp) && bp + m + 1u < bsz;
                if (ok) { memcpy(body + bp, tmp, m); bp += m; body[bp] = '\0'; }
            }
            if (!ok) {
                bp = save;
                body[bp] = '\0';
                break;
            }
        }
        if (i == start && start < f->n && max > 0) {
            RT_ST_ERR("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " does not fit the reply", start);
            return -1;
        }
        char nexts[24];
        int nl = snprintf(nexts, sizeof(nexts), "%" PRIu64, i);
        if (nl <= 0 || (size_t)nl >= sizeof(nexts)) {
            RT_ST_ERR("ERR_INTERNAL", "SAFETENSORS_LIST: next index formatting failed");
            return -1;
        }
        memmove(payload + pos + (size_t)nl + (bp ? 1u : 0u), body, bp + 1u);
        memcpy(payload + pos, nexts, (size_t)nl);
        if (bp) payload[pos + (size_t)nl] = ' ';
        return 1;
    }
    if (strcmp(op, "INFO") == 0) {
        if (ntoks != 5) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_INFO expects fid name"); return -1; }
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) { RT_ST_ERR("ERR_NOT_FOUND", "tensor not found"); return -1; }
        const RtStTensor *t = &f->tensors[i];
        int m = snprintf(payload, psz, "%d %s %u ", i, rt_st_dtypes[t->dtype].name, t->rank);
        size_t pos = (m > 0 && psz > 0) ? ((size_t)m < psz ? (size_t)m : psz - 1) : 0;
        for (uint8_t d = 0; d < t->rank && pos + 1 < psz; ++d) {
            int w = snprintf(payload + pos, psz - pos, "%s%" PRIu64, d ? "x" : "", t->shape[d]);
            if (w <= 0) break;
            pos = ((size_t)w < psz - pos) ? (pos + (size_t)w) : (psz - 1);
        }
        if (t->rank == 0 && pos + 1 < psz) {
            int w = snprintf(payload + pos, psz - pos, "s");
            if (w > 0) pos = ((size_t)w < psz - pos) ? (pos + (size_t)w) : (psz - 1);
        }
        if (pos + 1 < psz) {
            (void)snprintf(payload + pos, psz - pos, " %" PRIu64 " %" PRIu64, t->end - t->begin,
                           f->shards[t->shard].data_off + t->begin);
        }
        return 1;
    }
    if (strcmp(op, "LOAD") == 0 || strcmp(op, "LOAD_INTO") == 0) {
        bool into = op[4] == '_';
        if (ntoks != (into ? 7 : 6)) {
            RT_ST_ERR("ERR_PARSE", "%s", into ? "SAFETENSORS_LOAD_INTO expects fid name dst elem_off"
                                             : "SAFETENSORS_LOAD expects fid name dtype|raw");
            return -1;
        }
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) { RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", toks[4]); return -1; }
        const RtStTensor *t = &f->tensors[i];
        if (into) {
            uint64_t h = 0, eo = 0;
            RtSlot *dst = NULL;
            if (!rt_parse_u64(toks[5], &h) || !(dst = rt_lookup_handle(st, h)) || !rt_parse_u64(toks[6], &eo)) {
                RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset");
                return -1;
            }
            if (!rt_st_load_tensor(st, s, f, t, dst, eo, true, errcode, errbuf, errsz)) return -1;
            if (!dst->is_cuda) rt_wpack_invalidate_slot(st, h, dst->host_ptr);
            s->tensors_loaded++;
            return 1;
        }
        RtDtype dt;
        if (strcmp(toks[5], "raw") == 0) {
            if (rt_st_dtypes[t->dtype].rt >= 0) {
                dt = (RtDtype)rt_st_dtypes[t->dtype].rt;
            } else if (rt_st_dtypes[t->dtype].size == 1 &&
                       (strcmp(rt_st_dtypes[t->dtype].name, "F8_E4M3") == 0 ||
                        strcmp(rt_st_dtypes[t->dtype].name, "F8_E5M2") == 0)) {
                dt = DT_U8;
            } else {
                RT_ST_ERR("ERR_DTYPE", "%s tensors have no runtime dtype", rt_st_dtypes[t->dtype].name);
                return -1;
            }
        } else if (!rt_parse_dtype(toks[5], &dt)) {
            RT_ST_ERR("ERR_PARSE", "bad dtype");
            return -1;
        }
        if (t->numel > (uint64_t)INT64_MAX) { RT_ST_ERR("ERR_INVALID_ARG", "tensor too large"); return -1; }
        uint64_t h = 0;
        char aerr[128];
        int slot = rt_alloc_slot_ex(st, dt, (int64_t)t->numel, false, &h, aerr, sizeof(aerr));
        if (slot < 0) { RT_ST_ERR("ERR_OOM", "%s", aerr); return -1; }
        if (!rt_st_load_tensor(st, s, f, t, &st->slots[slot], 0, false, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        s->tensors_loaded++;
        snprintf(payload, psz, "%" PRIu64, h);
        return 1;
    }
    if (strcmp(op, "LOAD_QUANT_W4") == 0) {
        uint64_t hp = 0, hs = 0, hc = 0;
        int group = 0;
        if (ntoks < 9 || !rt_parse_u64(toks[4], &hp) || !rt_parse_u64(toks[5], &hs) || !rt_parse_u64(toks[6], &hc) ||
            !rt_parse_int(toks[7], &group)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_QUANT_W4 expects fid packed scales codes|0 group name...");
            return -1;
        }
        RtSlot *packed = rt_lookup_handle(st, hp), *scales = rt_lookup_handle(st, hs);
        RtSlot *codes = hc ? rt_lookup_handle(st, hc) : NULL;
        if (!packed || !scales || (hc && !codes)) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_QUANT_W4: invalid handle");
            return -1;
        }
        return rt_st_quant_w4(st, s, f, toks + 8, ntoks - 8, packed, scales, codes, group, errcode, errbuf, errsz)
                   ? 1 : -1;
    }
    if (strcmp(op, "LOAD_QUANT_W4_SLICE") == 0) {
        uint64_t hc = 0, hs = 0, row_off = 0, nrows = 0, col_off = 0, ncols = 0;
        int group = 0;
        if (ntoks != 12 || !rt_parse_u64(toks[4], &hc) || !rt_parse_u64(toks[5], &hs) ||
            !rt_parse_int(toks[6], &group) || !rt_parse_u64(toks[7], &row_off) ||
            !rt_parse_u64(toks[8], &nrows) || !rt_parse_u64(toks[9], &col_off) || !rt_parse_u64(toks[10], &ncols)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_QUANT_W4_SLICE expects fid codes scales group r0 nr c0 nc name");
            return -1;
        }
        RtSlot *codes = rt_lookup_handle(st, hc), *scales = rt_lookup_handle(st, hs);
        if (!codes || !scales) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_QUANT_W4_SLICE: invalid handle");
            return -1;
        }
        return rt_st_quant_w4_slice(st, s, f, toks[11], codes, scales, group, row_off, nrows, col_off, ncols,
                                    errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(op, "LOAD_SLICE_INTO") == 0) {
        uint64_t hd = 0, row_off = 0, nrows = 0, col_off = 0, ncols = 0;
        if (ntoks != 10 || !rt_parse_u64(toks[5], &hd) || !rt_parse_u64(toks[6], &row_off) ||
            !rt_parse_u64(toks[7], &nrows) || !rt_parse_u64(toks[8], &col_off) || !rt_parse_u64(toks[9], &ncols)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_SLICE_INTO expects fid name dst r0 nr c0 nc");
            return -1;
        }
        RtSlot *dst = rt_lookup_handle(st, hd);
        if (!dst) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_SLICE_INTO: invalid destination");
            return -1;
        }
        return rt_st_load_slice_into(st, s, f, toks[4], dst, row_off, nrows, col_off, ncols,
                                     errcode, errbuf, errsz) ? 1 : -1;
    }
    RT_ST_ERR("ERR_PARSE", "unknown SAFETENSORS verb");
    return -1;
}

#endif /* ALIEN_ML_RT_SAFETENSORS_H */
