#ifndef ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H
#define ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H

/* -------------------------------------------------------------------------
 * Wave 7: vocabulary-sharded greedy argmax for the TP Llama-3 whole-step graph (INIT option am=local).
 *
 * The default step gathers every rank's [B, V / W] logits shard ([W][B][V / W] bf16: 16 MiB at B = 64, V = 128256;
 * an NCCL all-gather over sockets on PCIe-only hosts) and transposes it before the argmax. A greedy engine needs only
 * the winner: each rank reduces its shard to one (key, global index) per row, the W x B records ride one tiny
 * all-reduce of a zeroed buffer (every rank fills only its own slice, so the sum equals an all-gather bit for bit and
 * takes the host one-shot path), and a merge kernel picks the winner. Same tie rule as SAMPLE_ARGMAX: the order-
 * preserving key of the bf16 value (NaN counts as the max) and, on equal keys, the lowest global index (shards are
 * contiguous and ascending in rank order), so the tokens equal the full-logits argmax.
 *   l3am_shard  grid B x 256 threads: rec[(rank * B + row) * 4 + {0, 1, 2}] = {key >> 16, key & 0xffff, index} as
 *               exact f32 integers (index < 2^24), element 3 = 0
 *   l3am_merge  one thread per row: tokens[row] = the best record over the W slices
 * RT_L3AM_PTX is generated from the CUDA C reference source below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces it).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- l3am_kernels.cu (CUDA C reference source of RT_L3AM_PTX) ----
// Alien-ML vocabulary-sharded argmax kernels (CUDA C reference source for RT_L3AM_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 l3am_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef int i32;

static __device__ __forceinline__ u32 am_tid() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 am_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ void am_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ u64 am_shfl_xor(u64 v, int m) {
    u32 lo = (u32)v, hi = (u32)(v >> 32), a, b;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(a) : "r"(lo), "r"(m));
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(b) : "r"(hi), "r"(m));
    return ((u64)b << 32) | (u64)a;
}

// Order-preserving key of a bf16 value; every NaN maps to the maximum key (torch.argmax / SAMPLE_ARGMAX rule).
static __device__ __forceinline__ u32 am_key(u16 x) {
    const u32 u = (u32)x << 16;
    if ((u & 0x7fffffffu) > 0x7f800000u) return 0xffffffffu;
    return (u & 0x80000000u) ? ~u : (u | 0x80000000u);
}

extern "C" __global__ void __launch_bounds__(256)
l3am_shard(const u16 *__restrict__ logits, float *__restrict__ rec, u32 B, u32 V, u32 rank, u32 off) {
    __shared__ u64 warp_best[8];
    const u32 row = am_bx(), tid = am_tid();
    const u16 *x = logits + (u64)row * (u64)V;
    u64 m = 0ull;
    for (u32 i = tid; i < V; i += 256u) {
        const u64 c = ((u64)am_key(x[i]) << 32) | (u64)(~(off + i)); // max composite = max key, then lowest index
        m = c > m ? c : m;
    }
    for (int o = 16; o > 0; o >>= 1) {
        const u64 v = am_shfl_xor(m, o);
        m = v > m ? v : m;
    }
    if ((tid & 31u) == 0u) warp_best[tid >> 5] = m;
    am_bar();
    if (tid == 0u) {
        u64 best = warp_best[0];
        for (u32 w = 1u; w < 8u; ++w) best = warp_best[w] > best ? warp_best[w] : best;
        const u32 key = (u32)(best >> 32), idx = ~(u32)best;
        float *r = rec + ((u64)rank * (u64)B + (u64)row) * 4ull;
        r[0] = (float)(key >> 16);
        r[1] = (float)(key & 0xffffu);
        r[2] = (float)idx;
        r[3] = 0.0f;
    }
}

extern "C" __global__ void __launch_bounds__(256)
l3am_merge(const float *__restrict__ rec, i32 *__restrict__ tokens, u32 B, u32 W) {
    const u32 row = am_bx() * 256u + am_tid();
    if (row >= B) return;
    u64 m = 0ull;
    for (u32 r = 0u; r < W; ++r) {
        const float *p = rec + ((u64)r * (u64)B + (u64)row) * 4ull;
        const u32 key = ((u32)p[0] << 16) | (u32)p[1], idx = (u32)p[2];
        const u64 c = ((u64)key << 32) | (u64)(~idx);
        m = c > m ? c : m;
    }
    tokens[row] = (i32)(~(u32)m);
}
#endif

/* BEGIN GENERATED RT_L3AM_PTX (from the l3am_kernels.cu source above) */
static const char RT_L3AM_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry l3am_shard(\n"
    "  .param .u64 l3am_shard_param_0,\n"
    "  .param .u64 l3am_shard_param_1,\n"
    "  .param .u32 l3am_shard_param_2,\n"
    "  .param .u32 l3am_shard_param_3,\n"
    "  .param .u32 l3am_shard_param_4,\n"
    "  .param .u32 l3am_shard_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<61>;\n"
    "  .reg .b64   %rd<68>;\n"
    "  .shared .align 8 .b8 _ZZ10l3am_shardE9warp_best[64];\n"
    "  ld.param.u64   %rd8, [l3am_shard_param_0];\n"
    "  ld.param.u64   %rd9, [l3am_shard_param_1];\n"
    "  ld.param.u32   %r4, [l3am_shard_param_2];\n"
    "  ld.param.u32   %r5, [l3am_shard_param_3];\n"
    "  ld.param.u32   %r6, [l3am_shard_param_4];\n"
    "  ld.param.u32   %r7, [l3am_shard_param_5];\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  mov.u32 %r9, %tid.x;\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  setp.ge.u32   %p1, %r9, %r5;\n"
    "  mov.u64   %rd67, 0;\n"
    "  @%p1 bra   $L__BB0_3;\n"
    "  cvt.u64.u32   %rd12, %r5;\n"
    "  mul.lo.s64   %rd2, %rd1, %rd12;\n"
    "  cvta.to.global.u64   %rd3, %rd8;\n"
    "  mov.u64   %rd67, 0;\n"
    "  mov.u32   %r60, %r9;\n"
    "$L__BB0_2:\n"
    "  cvt.u64.u32   %rd13, %r60;\n"
    "  add.s64   %rd14, %rd2, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 1;\n"
    "  add.s64   %rd16, %rd3, %rd15;\n"
    "  ld.global.nc.u16   %rs1, [%rd16];\n"
    "  cvt.u32.u16   %r10, %rs1;\n"
    "  shl.b32   %r11, %r10, 16;\n"
    "  and.b32    %r12, %r10, 32767;\n"
    "  setp.gt.u32   %p2, %r12, 32640;\n"
    "  setp.lt.s16   %p3, %rs1, 0;\n"
    "  not.b32   %r13, %r11;\n"
    "  or.b32    %r14, %r11, -2147483648;\n"
    "  selp.b32   %r15, %r13, %r14, %p3;\n"
    "  selp.b32   %r16, -1, %r15, %p2;\n"
    "  cvt.u64.u32   %rd17, %r16;\n"
    "  add.s32   %r17, %r60, %r7;\n"
    "  not.b32   %r18, %r17;\n"
    "  cvt.u64.u32   %rd18, %r18;\n"
    "  bfi.b64   %rd19, %rd17, %rd18, 32, 32;\n"
    "  max.u64   %rd67, %rd19, %rd67;\n"
    "  add.s32   %r60, %r60, 256;\n"
    "  setp.lt.u32   %p4, %r60, %r5;\n"
    "  @%p4 bra   $L__BB0_2;\n"
    "$L__BB0_3:\n"
    "  shr.u64   %rd20, %rd67, 32;\n"
    "  cvt.u32.u64   %r23, %rd20;\n"
    "  cvt.u32.u64   %r20, %rd67;\n"
    "  mov.u32   %r24, 16;\n"
    "  shfl.sync.bfly.b32 %r19, %r20, %r24, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r22, %r23, %r24, 31, -1;\n"
    "  cvt.u64.u32   %rd21, %r22;\n"
    "  cvt.u64.u32   %rd22, %r19;\n"
    "  bfi.b64   %rd23, %rd21, %rd22, 32, 32;\n"
    "  max.u64   %rd24, %rd23, %rd67;\n"
    "  cvt.u32.u64   %r26, %rd24;\n"
    "  shr.u64   %rd25, %rd24, 32;\n"
    "  cvt.u32.u64   %r29, %rd25;\n"
    "  mov.u32   %r30, 8;\n"
    "  shfl.sync.bfly.b32 %r25, %r26, %r30, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r28, %r29, %r30, 31, -1;\n"
    "  cvt.u64.u32   %rd26, %r28;\n"
    "  cvt.u64.u32   %rd27, %r25;\n"
    "  bfi.b64   %rd28, %rd26, %rd27, 32, 32;\n"
    "  max.u64   %rd29, %rd28, %rd24;\n"
    "  cvt.u32.u64   %r32, %rd29;\n"
    "  shr.u64   %rd30, %rd29, 32;\n"
    "  cvt.u32.u64   %r35, %rd30;\n"
    "  mov.u32   %r36, 4;\n"
    "  shfl.sync.bfly.b32 %r31, %r32, %r36, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r34, %r35, %r36, 31, -1;\n"
    "  cvt.u64.u32   %rd31, %r34;\n"
    "  cvt.u64.u32   %rd32, %r31;\n"
    "  bfi.b64   %rd33, %rd31, %rd32, 32, 32;\n"
    "  max.u64   %rd34, %rd33, %rd29;\n"
    "  cvt.u32.u64   %r38, %rd34;\n"
    "  shr.u64   %rd35, %rd34, 32;\n"
    "  cvt.u32.u64   %r41, %rd35;\n"
    "  mov.u32   %r42, 2;\n"
    "  shfl.sync.bfly.b32 %r37, %r38, %r42, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r40, %r41, %r42, 31, -1;\n"
    "  cvt.u64.u32   %rd36, %r40;\n"
    "  cvt.u64.u32   %rd37, %r37;\n"
    "  bfi.b64   %rd38, %rd36, %rd37, 32, 32;\n"
    "  max.u64   %rd39, %rd38, %rd34;\n"
    "  cvt.u32.u64   %r44, %rd39;\n"
    "  shr.u64   %rd40, %rd39, 32;\n"
    "  cvt.u32.u64   %r47, %rd40;\n"
    "  mov.u32   %r48, 1;\n"
    "  shfl.sync.bfly.b32 %r43, %r44, %r48, 31, -1;\n"
    "  shfl.sync.bfly.b32 %r46, %r47, %r48, 31, -1;\n"
    "  cvt.u64.u32   %rd41, %r46;\n"
    "  cvt.u64.u32   %rd42, %r43;\n"
    "  bfi.b64   %rd43, %rd41, %rd42, 32, 32;\n"
    "  max.u64   %rd7, %rd43, %rd39;\n"
    "  and.b32    %r49, %r9, 31;\n"
    "  setp.ne.s32   %p5, %r49, 0;\n"
    "  @%p5 bra   $L__BB0_5;\n"
    "  shr.u32   %r50, %r9, 2;\n"
    "  and.b32    %r51, %r50, 1073741816;\n"
    "  mov.u32   %r52, _ZZ10l3am_shardE9warp_best;\n"
    "  add.s32   %r53, %r52, %r51;\n"
    "  st.shared.u64   [%r53], %rd7;\n"
    "$L__BB0_5:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p6, %r9, 0;\n"
    "  @%p6 bra   $L__BB0_7;\n"
    "  ld.shared.u64   %rd44, [_ZZ10l3am_shardE9warp_best];\n"
    "  ld.shared.u64   %rd45, [_ZZ10l3am_shardE9warp_best+8];\n"
    "  max.u64   %rd46, %rd45, %rd44;\n"
    "  ld.shared.u64   %rd47, [_ZZ10l3am_shardE9warp_best+16];\n"
    "  max.u64   %rd48, %rd47, %rd46;\n"
    "  ld.shared.u64   %rd49, [_ZZ10l3am_shardE9warp_best+24];\n"
    "  max.u64   %rd50, %rd49, %rd48;\n"
    "  ld.shared.u64   %rd51, [_ZZ10l3am_shardE9warp_best+32];\n"
    "  max.u64   %rd52, %rd51, %rd50;\n"
    "  ld.shared.u64   %rd53, [_ZZ10l3am_shardE9warp_best+40];\n"
    "  max.u64   %rd54, %rd53, %rd52;\n"
    "  ld.shared.u64   %rd55, [_ZZ10l3am_shardE9warp_best+48];\n"
    "  max.u64   %rd56, %rd55, %rd54;\n"
    "  ld.shared.u64   %rd57, [_ZZ10l3am_shardE9warp_best+56];\n"
    "  max.u64   %rd58, %rd57, %rd56;\n"
    "  shr.u64   %rd59, %rd58, 32;\n"
    "  cvt.u32.u64   %r54, %rd59;\n"
    "  cvt.u32.u64   %r55, %rd58;\n"
    "  not.b32   %r56, %r55;\n"
    "  mul.wide.u32   %rd60, %r6, %r4;\n"
    "  add.s64   %rd61, %rd60, %rd1;\n"
    "  cvta.to.global.u64   %rd62, %rd9;\n"
    "  shl.b64   %rd63, %rd61, 4;\n"
    "  add.s64   %rd64, %rd62, %rd63;\n"
    "  shr.u64   %rd65, %rd58, 48;\n"
    "  cvt.u32.u64   %r57, %rd65;\n"
    "  cvt.rn.f32.u32   %f1, %r57;\n"
    "  st.global.f32   [%rd64], %f1;\n"
    "  and.b32    %r58, %r54, 65535;\n"
    "  cvt.rn.f32.u32   %f2, %r58;\n"
    "  st.global.f32   [%rd64+4], %f2;\n"
    "  cvt.rn.f32.u32   %f3, %r56;\n"
    "  st.global.f32   [%rd64+8], %f3;\n"
    "  mov.u32   %r59, 0;\n"
    "  st.global.u32   [%rd64+12], %r59;\n"
    "$L__BB0_7:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry l3am_merge(\n"
    "  .param .u64 l3am_merge_param_0,\n"
    "  .param .u64 l3am_merge_param_1,\n"
    "  .param .u32 l3am_merge_param_2,\n"
    "  .param .u32 l3am_merge_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .f32   %f<16>;\n"
    "  .reg .b32   %r<62>;\n"
    "  .reg .b64   %rd<66>;\n"
    "  ld.param.u64   %rd15, [l3am_merge_param_0];\n"
    "  ld.param.u64   %rd14, [l3am_merge_param_1];\n"
    "  ld.param.u32   %r14, [l3am_merge_param_2];\n"
    "  ld.param.u32   %r15, [l3am_merge_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd15;\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  shl.b32   %r18, %r16, 8;\n"
    "  mov.u32 %r17, %tid.x;\n"
    "  add.s32   %r1, %r18, %r17;\n"
    "  setp.ge.u32   %p1, %r1, %r14;\n"
    "  @%p1 bra   $L__BB1_11;\n"
    "  setp.eq.s32   %p2, %r15, 0;\n"
    "  @%p2 bra   $L__BB1_9;\n"
    "  cvt.u64.u32   %rd2, %r1;\n"
    "  and.b32    %r60, %r15, 3;\n"
    "  add.s32   %r20, %r15, -1;\n"
    "  setp.lt.u32   %p3, %r20, 3;\n"
    "  mov.u64   %rd65, 0;\n"
    "  mov.u32   %r59, 0;\n"
    "  @%p3 bra   $L__BB1_5;\n"
    "  sub.s32   %r58, %r15, %r60;\n"
    "  mov.u64   %rd65, 0;\n"
    "  mov.u32   %r59, 0;\n"
    "$L__BB1_4:\n"
    "  mul.wide.u32   %rd19, %r59, %r14;\n"
    "  add.s64   %rd20, %rd19, %rd2;\n"
    "  shl.b64   %rd21, %rd20, 4;\n"
    "  add.s64   %rd22, %rd1, %rd21;\n"
    "  ld.global.nc.f32   %f1, [%rd22];\n"
    "  cvt.rzi.u32.f32   %r22, %f1;\n"
    "  shl.b32   %r23, %r22, 16;\n"
    "  ld.global.nc.f32   %f2, [%rd22+4];\n"
    "  cvt.rzi.u32.f32   %r24, %f2;\n"
    "  or.b32    %r25, %r24, %r23;\n"
    "  ld.global.nc.f32   %f3, [%rd22+8];\n"
    "  cvt.rzi.u32.f32   %r26, %f3;\n"
    "  cvt.u64.u32   %rd23, %r25;\n"
    "  not.b32   %r27, %r26;\n"
    "  cvt.u64.u32   %rd24, %r27;\n"
    "  bfi.b64   %rd25, %rd23, %rd24, 32, 32;\n"
    "  max.u64   %rd26, %rd25, %rd65;\n"
    "  add.s32   %r28, %r59, 1;\n"
    "  mul.wide.u32   %rd27, %r28, %r14;\n"
    "  add.s64   %rd28, %rd27, %rd2;\n"
    "  shl.b64   %rd29, %rd28, 4;\n"
    "  add.s64   %rd30, %rd1, %rd29;\n"
    "  ld.global.nc.f32   %f4, [%rd30];\n"
    "  cvt.rzi.u32.f32   %r29, %f4;\n"
    "  shl.b32   %r30, %r29, 16;\n"
    "  ld.global.nc.f32   %f5, [%rd30+4];\n"
    "  cvt.rzi.u32.f32   %r31, %f5;\n"
    "  or.b32    %r32, %r31, %r30;\n"
    "  ld.global.nc.f32   %f6, [%rd30+8];\n"
    "  cvt.rzi.u32.f32   %r33, %f6;\n"
    "  cvt.u64.u32   %rd31, %r32;\n"
    "  not.b32   %r34, %r33;\n"
    "  cvt.u64.u32   %rd32, %r34;\n"
    "  bfi.b64   %rd33, %rd31, %rd32, 32, 32;\n"
    "  max.u64   %rd34, %rd33, %rd26;\n"
    "  add.s32   %r35, %r59, 2;\n"
    "  mul.wide.u32   %rd35, %r35, %r14;\n"
    "  add.s64   %rd36, %rd35, %rd2;\n"
    "  shl.b64   %rd37, %rd36, 4;\n"
    "  add.s64   %rd38, %rd1, %rd37;\n"
    "  ld.global.nc.f32   %f7, [%rd38];\n"
    "  cvt.rzi.u32.f32   %r36, %f7;\n"
    "  shl.b32   %r37, %r36, 16;\n"
    "  ld.global.nc.f32   %f8, [%rd38+4];\n"
    "  cvt.rzi.u32.f32   %r38, %f8;\n"
    "  or.b32    %r39, %r38, %r37;\n"
    "  ld.global.nc.f32   %f9, [%rd38+8];\n"
    "  cvt.rzi.u32.f32   %r40, %f9;\n"
    "  cvt.u64.u32   %rd39, %r39;\n"
    "  not.b32   %r41, %r40;\n"
    "  cvt.u64.u32   %rd40, %r41;\n"
    "  bfi.b64   %rd41, %rd39, %rd40, 32, 32;\n"
    "  max.u64   %rd42, %rd41, %rd34;\n"
    "  add.s32   %r42, %r59, 3;\n"
    "  mul.wide.u32   %rd43, %r42, %r14;\n"
    "  add.s64   %rd44, %rd43, %rd2;\n"
    "  shl.b64   %rd45, %rd44, 4;\n"
    "  add.s64   %rd46, %rd1, %rd45;\n"
    "  ld.global.nc.f32   %f10, [%rd46];\n"
    "  cvt.rzi.u32.f32   %r43, %f10;\n"
    "  shl.b32   %r44, %r43, 16;\n"
    "  ld.global.nc.f32   %f11, [%rd46+4];\n"
    "  cvt.rzi.u32.f32   %r45, %f11;\n"
    "  or.b32    %r46, %r45, %r44;\n"
    "  ld.global.nc.f32   %f12, [%rd46+8];\n"
    "  cvt.rzi.u32.f32   %r47, %f12;\n"
    "  cvt.u64.u32   %rd47, %r46;\n"
    "  not.b32   %r48, %r47;\n"
    "  cvt.u64.u32   %rd48, %r48;\n"
    "  bfi.b64   %rd49, %rd47, %rd48, 32, 32;\n"
    "  max.u64   %rd65, %rd49, %rd42;\n"
    "  add.s32   %r59, %r59, 4;\n"
    "  add.s32   %r58, %r58, -4;\n"
    "  setp.ne.s32   %p4, %r58, 0;\n"
    "  @%p4 bra   $L__BB1_4;\n"
    "$L__BB1_5:\n"
    "  setp.eq.s32   %p5, %r60, 0;\n"
    "  @%p5 bra   $L__BB1_8;\n"
    "  mul.wide.u32   %rd50, %r59, %r14;\n"
    "  add.s64   %rd51, %rd50, %rd2;\n"
    "  shl.b64   %rd52, %rd51, 4;\n"
    "  add.s64   %rd53, %rd1, %rd52;\n"
    "  add.s64   %rd63, %rd53, 8;\n"
    "  mul.wide.u32   %rd8, %r14, 16;\n"
    "$L__BB1_7:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.f32   %f13, [%rd63+-8];\n"
    "  cvt.rzi.u32.f32   %r49, %f13;\n"
    "  shl.b32   %r50, %r49, 16;\n"
    "  ld.global.nc.f32   %f14, [%rd63+-4];\n"
    "  cvt.rzi.u32.f32   %r51, %f14;\n"
    "  or.b32    %r52, %r51, %r50;\n"
    "  ld.global.nc.f32   %f15, [%rd63];\n"
    "  cvt.rzi.u32.f32   %r53, %f15;\n"
    "  cvt.u64.u32   %rd54, %r52;\n"
    "  not.b32   %r54, %r53;\n"
    "  cvt.u64.u32   %rd55, %r54;\n"
    "  bfi.b64   %rd56, %rd54, %rd55, 32, 32;\n"
    "  max.u64   %rd65, %rd56, %rd65;\n"
    "  add.s64   %rd63, %rd63, %rd8;\n"
    "  add.s32   %r60, %r60, -1;\n"
    "  setp.ne.s32   %p6, %r60, 0;\n"
    "  @%p6 bra   $L__BB1_7;\n"
    "$L__BB1_8:\n"
    "  cvt.u32.u64   %r55, %rd65;\n"
    "  not.b32   %r61, %r55;\n"
    "  bra.uni   $L__BB1_10;\n"
    "$L__BB1_9:\n"
    "  mov.u32   %r61, -1;\n"
    "$L__BB1_10:\n"
    "  cvta.to.global.u64   %rd57, %rd14;\n"
    "  mul.wide.u32   %rd58, %r1, 4;\n"
    "  add.s64   %rd59, %rd57, %rd58;\n"
    "  st.global.u32   [%rd59], %r61;\n"
    "$L__BB1_11:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_L3AM_PTX */

/* Loads the two kernels once per session (false: the engine keeps the full-logits gather). */
static bool rt_l3am_ensure(RtState *st) {
    if (st->cu.l3am_mod) return true;
    if (st->cu.l3am_tried) return false;
    st->cu.l3am_tried = true;
    CUmodule mod = NULL;
    if (!st->cu.cuModuleLoadDataEx || st->cu.cuModuleLoadDataEx(&mod, RT_L3AM_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return false;
    if (st->cu.cuModuleGetFunction(&st->cu.l3am_shard, mod, "l3am_shard") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&st->cu.l3am_merge, mod, "l3am_merge") != CUDA_SUCCESS) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    st->cu.l3am_mod = mod;
    return true;
}

/* Rank `rank`'s shard records of logits [B, V] (global indices off + i) into rec [W][B][4] f32 (only this rank's slice). */
static CUresult rt_l3am_shard(RtState *st, CUdeviceptr logits, CUdeviceptr rec, unsigned B, unsigned V, unsigned rank,
                              unsigned off) {
    void *a[] = {&logits, &rec, &B, &V, &rank, &off};
    return st->cu.cuLaunchKernel(st->cu.l3am_shard, B, 1, 1, 256, 1, 1, 0, st->cu.stream, a, NULL);
}

/* tokens [B] i32 = the winning global index of every row over the W gathered slices of rec. */
static CUresult rt_l3am_merge(RtState *st, CUdeviceptr rec, CUdeviceptr tokens, unsigned B, unsigned W) {
    void *a[] = {&rec, &tokens, &B, &W};
    return st->cu.cuLaunchKernel(st->cu.l3am_merge, (B + 255u) / 256u, 1, 1, 256, 1, 1, 0, st->cu.stream, a, NULL);
}

/* Exposes sharded greedy argmax verbs (L3_ARGMAX_PREPARE, L3_ARGMAX_SHARD, L3_ARGMAX_MERGE) to
 * Alien-composed TP serving graphs without allocating a full-vocabulary logits all-gather. */
static int rt_l3am_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "L3_ARGMAX_", 10) != 0) return 0;
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "%s requires a CUDA session", verb);
        return -1;
    }
    if (strcmp(verb, "L3_ARGMAX_PREPARE") == 0) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_PREPARE takes no args");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        return 1;
    }
    if (strcmp(verb, "L3_ARGMAX_SHARD") == 0) {
        /* L3_ARGMAX_SHARD logits_h rec_h B V rank vocab_off */
        uint64_t lh = 0, rh = 0;
        int B = 0, V = 0, rank = 0, off = 0;
        if (ntoks != 9 || !rt_parse_u64(toks[3], &lh) || !rt_parse_u64(toks[4], &rh) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V) ||
            !rt_parse_int(toks[7], &rank) || !rt_parse_int(toks[8], &off) ||
            B < 1 || V < 1 || rank < 0 || off < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD expects logits rec B V rank vocab_off");
            return -1;
        }
        if ((uint64_t)(uint32_t)off + (uint64_t)(uint32_t)V > (1ULL << 24)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD requires vocab_off + V <= 16777216");
            return -1;
        }
        RtSlot *ls = rt_lookup_handle(st, lh), *rs = rt_lookup_handle(st, rh);
        if (!ls || !rs || !ls->is_cuda || !rs->is_cuda || !ls->dev_ptr || !rs->dev_ptr ||
            ls->dtype != DT_BF16 || rs->dtype != DT_F32 ||
            (((uint64_t)ls->dev_ptr & 1ULL) != 0ULL) || (((uint64_t)rs->dev_ptr & 3ULL) != 0ULL)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD requires aligned CUDA bf16 logits and f32 rec slots");
            return -1;
        }
        uint64_t need_l = 0, rb_rows = 0, need_r = 0;
        if (__builtin_mul_overflow((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)V, &need_l) ||
            __builtin_mul_overflow((uint64_t)(uint32_t)rank + 1u, (uint64_t)(uint32_t)B, &rb_rows) ||
            __builtin_mul_overflow(rb_rows, 4ULL, &need_r) ||
            (uint64_t)ls->numel < need_l || (uint64_t)rs->numel < need_r) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD slot size too small");
            return -1;
        }
        if ((ls->dev_ptr <= rs->dev_ptr) ? ((uint64_t)(rs->dev_ptr - ls->dev_ptr) < ls->nbytes)
                                         : ((uint64_t)(ls->dev_ptr - rs->dev_ptr) < rs->nbytes)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD logits and rec slots must not overlap");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        CUresult cr = rt_l3am_shard(st, ls->dev_ptr, rs->dev_ptr, (unsigned)B, (unsigned)V,
                                    (unsigned)rank, (unsigned)off);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD launch failed: %d", cr);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "L3_ARGMAX_MERGE") == 0) {
        /* L3_ARGMAX_MERGE rec_h tokens_h B W */
        uint64_t rh = 0, th = 0;
        int B = 0, W = 0;
        if (ntoks != 7 || !rt_parse_u64(toks[3], &rh) || !rt_parse_u64(toks[4], &th) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &W) || B < 1 || W < 1 || W > 8) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE expects rec tokens B W");
            return -1;
        }
        RtSlot *rs = rt_lookup_handle(st, rh), *ts = rt_lookup_handle(st, th);
        if (!rs || !ts || !rs->is_cuda || !ts->is_cuda || !rs->dev_ptr || !ts->dev_ptr ||
            rs->dtype != DT_F32 || ts->dtype != DT_I32 ||
            (((uint64_t)rs->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)ts->dev_ptr & 3ULL) != 0ULL)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE requires aligned CUDA f32 rec and i32 tokens slots");
            return -1;
        }
        uint64_t wb_rows = 0, need_r = 0;
        if (__builtin_mul_overflow((uint64_t)(uint32_t)W, (uint64_t)(uint32_t)B, &wb_rows) ||
            __builtin_mul_overflow(wb_rows, 4ULL, &need_r) ||
            (uint64_t)rs->numel < need_r || (uint64_t)ts->numel < (uint64_t)(uint32_t)B) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE slot size too small");
            return -1;
        }
        if ((rs->dev_ptr <= ts->dev_ptr) ? ((uint64_t)(ts->dev_ptr - rs->dev_ptr) < rs->nbytes)
                                         : ((uint64_t)(rs->dev_ptr - ts->dev_ptr) < ts->nbytes)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE rec and tokens slots must not overlap");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        CUresult cr = rt_l3am_merge(st, rs->dev_ptr, ts->dev_ptr, (unsigned)B, (unsigned)W);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE launch failed: %d", cr);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    strcpy(errcode, "ERR_PARSE");
    snprintf(errbuf, errsz, "unknown L3_ARGMAX verb: %s", verb);
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H */
