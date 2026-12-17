#ifndef ALIEN_ML_RT_CUDA_LLAMA3_PP_H
#define ALIEN_ML_RT_CUDA_LLAMA3_PP_H

/* rt_cuda_llama3_pp.h -- W7 R2 pipeline-parallel (layer-split) prefill twin of the TP Llama-3 engine (INIT option pp,
 * with spec=R, graph mode 0; rt_cuda_llama3_tp4.h includes this header after the W5 / W7 helpers).
 *
 * Why. Every TP all-reduce on a PCIe-only box crosses host memory, and a TP prefill moves 2 x layers x R x dim bf16
 * through it per R-token chunk (70B: ~1 ms of host traffic per token at TP = 4 whatever the chunking). A layer split
 * moves only the hidden state at W - 1 stage boundaries. So on a group of W ranks, rank s also holds FULL-width weights
 * for layers [s L / W, (s + 1) L / W) and runs them on R-row chunks of one prompt; the stages form a pipeline
 * (stage s computes chunk c while stage s + 1 computes chunk c - 1) whose only traffic is one [R, dim] x 2 NCCL
 * send / recv per chunk and boundary. At the end every stage hands the KV heads of its layers to the TP decode ranks in
 * one grouped NCCL all-to-all, written straight into the parked TP engine's paged pools (LLAMA3_PP_FILL), and the TP
 * engine resumes decode (LLAMA3_RESUME) exactly like after the share twin's prefill.
 *
 * Bit-exact with the TP engine. The stage reproduces the TP twin's arithmetic element by element:
 *  - column-parallel GEMMs (fused q|k|v, fused gate|up, LM head) run full width with the split-K factor the TP twin
 *    plans for its shard shape (rt_l3pp_plan): each output element's K reduction depends only on K and the split;
 *  - row-parallel GEMMs (o_proj, down_proj) are loaded as the W TP shards (K / W columns each) and run as W GEMMs
 *    into bf16 partials, then l3pp_rank_sum adds them exactly like the host one- / two-shot all-reduce (f32 from rank
 *    0's value, add.rn.f32 in rank order, one bf16 rounding);
 *  - the paged attention takes the TP twin's split-KV partition size (the B = 1 plan at H / W heads) and works per head;
 *    RMSNorm, RoPE, SwiGLU and the embedding are per row or per element.
 * So PP prefill + RESUME emits the same tokens and logits as the TP twin and the token-by-token TP engine
 * (m11_llama3_pp_prefill_test). Knobs that would change the TP plan (ALIEN_ML_LLAMA3_L3_SPLITS, ALIEN_ML_LLAMA3_GEMM)
 * are refused.
 *
 * Memory: full-width weights of L / W layers (70B W4: ~8.8 GB per rank at W = 4, ~4.4 GB at W = 8) plus the full
 * embedding and head, full-head KV of its layers, and the all-to-all send staging. */

#if 0
---- l3pp_kernels.cu (CUDA C reference source of RT_L3PP_PTX) ----
// Alien-ML pipeline-prefill rank-order sum (CUDA C reference source for RT_L3PP_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 l3pp_kernels.cu, ".version" pinned to 7.0.

typedef unsigned int u32;
typedef unsigned long long u64;
struct __align__(16) u32x4 { u32 x, y, z, w; };

static __device__ __forceinline__ u32 pp_tid() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 pp_bx() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 pp_nb() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ float pp_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ float pp_add(float a, float b) {
    float r; asm("add.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r;
}
static __device__ __forceinline__ u32 pp_pack(float lo, float hi) {
    u32 r; asm("cvt.rn.bf16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo)); return r;
}

// out[u] = bf16(sum over q = 0 .. W - 1 of part[q][u]) per bf16 lane: f32 starting from rank 0's value, add.rn.f32 in
// rank order, one rounding (the host one- / two-shot all-reduce arithmetic). units = 16-byte units per partial.
extern "C" __global__ void __launch_bounds__(256)
l3pp_rank_sum(const u32x4 *__restrict__ part, u32x4 *__restrict__ out, u32 units, u32 W) {
    for (u32 u = pp_bx() * 256u + pp_tid(); u < units; u += pp_nb() * 256u) {
        const u32x4 v0 = part[u];
        u32 w0[4] = {v0.x, v0.y, v0.z, v0.w};
        float a[8];
#pragma unroll
        for (int i = 0; i < 4; ++i) { a[2 * i] = pp_f(w0[i] << 16); a[2 * i + 1] = pp_f(w0[i] & 0xffff0000u); }
        for (u32 q = 1u; q < W; ++q) {
            const u32x4 v = part[(u64)q * units + u];
            u32 w[4] = {v.x, v.y, v.z, v.w};
#pragma unroll
            for (int i = 0; i < 4; ++i) {
                a[2 * i] = pp_add(a[2 * i], pp_f(w[i] << 16));
                a[2 * i + 1] = pp_add(a[2 * i + 1], pp_f(w[i] & 0xffff0000u));
            }
        }
        u32x4 r;
        r.x = pp_pack(a[0], a[1]); r.y = pp_pack(a[2], a[3]); r.z = pp_pack(a[4], a[5]); r.w = pp_pack(a[6], a[7]);
        out[u] = r;
    }
}
#endif

/* BEGIN GENERATED RT_L3PP_PTX (from the l3pp_kernels.cu source above) */
static const char RT_L3PP_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry l3pp_rank_sum(\n"
    "  .param .u64 l3pp_rank_sum_param_0,\n"
    "  .param .u64 l3pp_rank_sum_param_1,\n"
    "  .param .u32 l3pp_rank_sum_param_2,\n"
    "  .param .u32 l3pp_rank_sum_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .f32   %f<345>;\n"
    "  .reg .b32   %r<192>;\n"
    "  .reg .b64   %rd<48>;\n"
    "  ld.param.u64   %rd7, [l3pp_rank_sum_param_0];\n"
    "  ld.param.u64   %rd8, [l3pp_rank_sum_param_1];\n"
    "  ld.param.u32   %r12, [l3pp_rank_sum_param_2];\n"
    "  ld.param.u32   %r13, [l3pp_rank_sum_param_3];\n"
    "  mov.u32 %r14, %ctaid.x;\n"
    "  shl.b32   %r16, %r14, 8;\n"
    "  mov.u32 %r15, %tid.x;\n"
    "  add.s32   %r187, %r16, %r15;\n"
    "  setp.ge.u32   %p1, %r187, %r12;\n"
    "  @%p1 bra   $L__BB0_13;\n"
    "  setp.gt.u32   %p2, %r13, 1;\n"
    "  @%p2 bra   $L__BB0_4;\n"
    "  bra.uni   $L__BB0_2;\n"
    "$L__BB0_4:\n"
    "  add.s32   %r48, %r13, -2;\n"
    "  cvta.to.global.u64   %rd12, %rd7;\n"
    "  cvt.u64.u32   %rd4, %r12;\n"
    "  mul.wide.u32   %rd5, %r12, 16;\n"
    "  cvta.to.global.u64   %rd45, %rd8;\n"
    "  mov.u32 %r185, %nctaid.x;\n"
    "  shl.b32   %r186, %r185, 8;\n"
    "$L__BB0_5:\n"
    "  setp.lt.u32   %p4, %r48, 3;\n"
    "  cvt.u64.u32   %rd3, %r187;\n"
    "  mul.wide.u32   %rd13, %r187, 16;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  ld.global.nc.v4.u32   {%r49, %r50, %r51, %r52}, [%rd14];\n"
    "  mov.u32   %r191, 1;\n"
    "  shl.b32   %r39, %r49, 16;\n"
    "  mov.b32 %f344, %r39;\n"
    "  and.b32    %r40, %r49, -65536;\n"
    "  mov.b32 %f343, %r40;\n"
    "  shl.b32   %r41, %r50, 16;\n"
    "  mov.b32 %f342, %r41;\n"
    "  and.b32    %r42, %r50, -65536;\n"
    "  mov.b32 %f341, %r42;\n"
    "  shl.b32   %r43, %r51, 16;\n"
    "  mov.b32 %f340, %r43;\n"
    "  and.b32    %r44, %r51, -65536;\n"
    "  mov.b32 %f339, %r44;\n"
    "  shl.b32   %r45, %r52, 16;\n"
    "  mov.b32 %f338, %r45;\n"
    "  and.b32    %r46, %r52, -65536;\n"
    "  mov.b32 %f337, %r46;\n"
    "  @%p4 bra   $L__BB0_8;\n"
    "  add.s32   %r58, %r13, -1;\n"
    "  and.b32    %r59, %r58, 3;\n"
    "  sub.s32   %r190, %r58, %r59;\n"
    "  shl.b64   %rd16, %rd3, 4;\n"
    "  add.s64   %rd6, %rd12, %rd16;\n"
    "  mov.u32   %r191, 1;\n"
    "$L__BB0_7:\n"
    "  cvt.u64.u32   %rd17, %r191;\n"
    "  mul.lo.s64   %rd18, %rd17, %rd4;\n"
    "  shl.b64   %rd19, %rd18, 4;\n"
    "  add.s64   %rd20, %rd6, %rd19;\n"
    "  ld.global.nc.v4.u32   {%r92, %r93, %r94, %r95}, [%rd20];\n"
    "  shl.b32   %r60, %r92, 16;\n"
    "  mov.b32 %f89, %r60;\n"
    "  add.rn.f32 %f90, %f344, %f89;\n"
    "  and.b32    %r61, %r92, -65536;\n"
    "  mov.b32 %f93, %r61;\n"
    "  add.rn.f32 %f94, %f343, %f93;\n"
    "  shl.b32   %r62, %r93, 16;\n"
    "  mov.b32 %f97, %r62;\n"
    "  add.rn.f32 %f98, %f342, %f97;\n"
    "  and.b32    %r63, %r93, -65536;\n"
    "  mov.b32 %f101, %r63;\n"
    "  add.rn.f32 %f102, %f341, %f101;\n"
    "  shl.b32   %r64, %r94, 16;\n"
    "  mov.b32 %f105, %r64;\n"
    "  add.rn.f32 %f106, %f340, %f105;\n"
    "  and.b32    %r65, %r94, -65536;\n"
    "  mov.b32 %f109, %r65;\n"
    "  add.rn.f32 %f110, %f339, %f109;\n"
    "  shl.b32   %r66, %r95, 16;\n"
    "  mov.b32 %f113, %r66;\n"
    "  add.rn.f32 %f114, %f338, %f113;\n"
    "  and.b32    %r67, %r95, -65536;\n"
    "  mov.b32 %f117, %r67;\n"
    "  add.rn.f32 %f118, %f337, %f117;\n"
    "  add.s64   %rd21, %rd20, %rd5;\n"
    "  ld.global.nc.v4.u32   {%r100, %r101, %r102, %r103}, [%rd21];\n"
    "  shl.b32   %r68, %r100, 16;\n"
    "  mov.b32 %f121, %r68;\n"
    "  add.rn.f32 %f122, %f90, %f121;\n"
    "  and.b32    %r69, %r100, -65536;\n"
    "  mov.b32 %f125, %r69;\n"
    "  add.rn.f32 %f126, %f94, %f125;\n"
    "  shl.b32   %r70, %r101, 16;\n"
    "  mov.b32 %f129, %r70;\n"
    "  add.rn.f32 %f130, %f98, %f129;\n"
    "  and.b32    %r71, %r101, -65536;\n"
    "  mov.b32 %f133, %r71;\n"
    "  add.rn.f32 %f134, %f102, %f133;\n"
    "  shl.b32   %r72, %r102, 16;\n"
    "  mov.b32 %f137, %r72;\n"
    "  add.rn.f32 %f138, %f106, %f137;\n"
    "  and.b32    %r73, %r102, -65536;\n"
    "  mov.b32 %f141, %r73;\n"
    "  add.rn.f32 %f142, %f110, %f141;\n"
    "  shl.b32   %r74, %r103, 16;\n"
    "  mov.b32 %f145, %r74;\n"
    "  add.rn.f32 %f146, %f114, %f145;\n"
    "  and.b32    %r75, %r103, -65536;\n"
    "  mov.b32 %f149, %r75;\n"
    "  add.rn.f32 %f150, %f118, %f149;\n"
    "  add.s64   %rd22, %rd21, %rd5;\n"
    "  ld.global.nc.v4.u32   {%r108, %r109, %r110, %r111}, [%rd22];\n"
    "  shl.b32   %r76, %r108, 16;\n"
    "  mov.b32 %f153, %r76;\n"
    "  add.rn.f32 %f154, %f122, %f153;\n"
    "  and.b32    %r77, %r108, -65536;\n"
    "  mov.b32 %f157, %r77;\n"
    "  add.rn.f32 %f158, %f126, %f157;\n"
    "  shl.b32   %r78, %r109, 16;\n"
    "  mov.b32 %f161, %r78;\n"
    "  add.rn.f32 %f162, %f130, %f161;\n"
    "  and.b32    %r79, %r109, -65536;\n"
    "  mov.b32 %f165, %r79;\n"
    "  add.rn.f32 %f166, %f134, %f165;\n"
    "  shl.b32   %r80, %r110, 16;\n"
    "  mov.b32 %f169, %r80;\n"
    "  add.rn.f32 %f170, %f138, %f169;\n"
    "  and.b32    %r81, %r110, -65536;\n"
    "  mov.b32 %f173, %r81;\n"
    "  add.rn.f32 %f174, %f142, %f173;\n"
    "  shl.b32   %r82, %r111, 16;\n"
    "  mov.b32 %f177, %r82;\n"
    "  add.rn.f32 %f178, %f146, %f177;\n"
    "  and.b32    %r83, %r111, -65536;\n"
    "  mov.b32 %f181, %r83;\n"
    "  add.rn.f32 %f182, %f150, %f181;\n"
    "  add.s32   %r116, %r191, 3;\n"
    "  cvt.u64.u32   %rd23, %r116;\n"
    "  mul.lo.s64   %rd24, %rd23, %rd4;\n"
    "  shl.b64   %rd25, %rd24, 4;\n"
    "  add.s64   %rd26, %rd6, %rd25;\n"
    "  ld.global.nc.v4.u32   {%r117, %r118, %r119, %r120}, [%rd26];\n"
    "  shl.b32   %r84, %r117, 16;\n"
    "  mov.b32 %f185, %r84;\n"
    "  add.rn.f32 %f344, %f154, %f185;\n"
    "  and.b32    %r85, %r117, -65536;\n"
    "  mov.b32 %f189, %r85;\n"
    "  add.rn.f32 %f343, %f158, %f189;\n"
    "  shl.b32   %r86, %r118, 16;\n"
    "  mov.b32 %f193, %r86;\n"
    "  add.rn.f32 %f342, %f162, %f193;\n"
    "  and.b32    %r87, %r118, -65536;\n"
    "  mov.b32 %f197, %r87;\n"
    "  add.rn.f32 %f341, %f166, %f197;\n"
    "  shl.b32   %r88, %r119, 16;\n"
    "  mov.b32 %f201, %r88;\n"
    "  add.rn.f32 %f340, %f170, %f201;\n"
    "  and.b32    %r89, %r119, -65536;\n"
    "  mov.b32 %f205, %r89;\n"
    "  add.rn.f32 %f339, %f174, %f205;\n"
    "  shl.b32   %r90, %r120, 16;\n"
    "  mov.b32 %f209, %r90;\n"
    "  add.rn.f32 %f338, %f178, %f209;\n"
    "  and.b32    %r91, %r120, -65536;\n"
    "  mov.b32 %f213, %r91;\n"
    "  add.rn.f32 %f337, %f182, %f213;\n"
    "  add.s32   %r191, %r191, 4;\n"
    "  add.s32   %r190, %r190, -4;\n"
    "  setp.ne.s32   %p5, %r190, 0;\n"
    "  @%p5 bra   $L__BB0_7;\n"
    "$L__BB0_8:\n"
    "  add.s32   %r125, %r13, -1;\n"
    "  and.b32    %r126, %r125, 3;\n"
    "  setp.eq.s32   %p6, %r126, 0;\n"
    "  @%p6 bra   $L__BB0_12;\n"
    "  setp.eq.s32   %p7, %r126, 1;\n"
    "  mul.wide.u32   %rd27, %r191, %r12;\n"
    "  shl.b64   %rd31, %rd27, 4;\n"
    "  add.s64   %rd32, %rd14, %rd31;\n"
    "  ld.global.nc.v4.u32   {%r137, %r138, %r139, %r140}, [%rd32];\n"
    "  shl.b32   %r127, %r137, 16;\n"
    "  mov.b32 %f217, %r127;\n"
    "  add.rn.f32 %f344, %f344, %f217;\n"
    "  and.b32    %r128, %r137, -65536;\n"
    "  mov.b32 %f221, %r128;\n"
    "  add.rn.f32 %f343, %f343, %f221;\n"
    "  shl.b32   %r129, %r138, 16;\n"
    "  mov.b32 %f225, %r129;\n"
    "  add.rn.f32 %f342, %f342, %f225;\n"
    "  and.b32    %r130, %r138, -65536;\n"
    "  mov.b32 %f229, %r130;\n"
    "  add.rn.f32 %f341, %f341, %f229;\n"
    "  shl.b32   %r131, %r139, 16;\n"
    "  mov.b32 %f233, %r131;\n"
    "  add.rn.f32 %f340, %f340, %f233;\n"
    "  and.b32    %r132, %r139, -65536;\n"
    "  mov.b32 %f237, %r132;\n"
    "  add.rn.f32 %f339, %f339, %f237;\n"
    "  shl.b32   %r133, %r140, 16;\n"
    "  mov.b32 %f241, %r133;\n"
    "  add.rn.f32 %f338, %f338, %f241;\n"
    "  and.b32    %r134, %r140, -65536;\n"
    "  mov.b32 %f245, %r134;\n"
    "  add.rn.f32 %f337, %f337, %f245;\n"
    "  @%p7 bra   $L__BB0_12;\n"
    "  setp.eq.s32   %p8, %r126, 2;\n"
    "  add.s32   %r155, %r191, 1;\n"
    "  mul.wide.u32   %rd33, %r155, %r12;\n"
    "  shl.b64   %rd37, %rd33, 4;\n"
    "  add.s64   %rd38, %rd14, %rd37;\n"
    "  ld.global.nc.v4.u32   {%r156, %r157, %r158, %r159}, [%rd38];\n"
    "  shl.b32   %r145, %r156, 16;\n"
    "  mov.b32 %f249, %r145;\n"
    "  add.rn.f32 %f344, %f344, %f249;\n"
    "  and.b32    %r146, %r156, -65536;\n"
    "  mov.b32 %f253, %r146;\n"
    "  add.rn.f32 %f343, %f343, %f253;\n"
    "  shl.b32   %r147, %r157, 16;\n"
    "  mov.b32 %f257, %r147;\n"
    "  add.rn.f32 %f342, %f342, %f257;\n"
    "  and.b32    %r148, %r157, -65536;\n"
    "  mov.b32 %f261, %r148;\n"
    "  add.rn.f32 %f341, %f341, %f261;\n"
    "  shl.b32   %r149, %r158, 16;\n"
    "  mov.b32 %f265, %r149;\n"
    "  add.rn.f32 %f340, %f340, %f265;\n"
    "  and.b32    %r150, %r158, -65536;\n"
    "  mov.b32 %f269, %r150;\n"
    "  add.rn.f32 %f339, %f339, %f269;\n"
    "  shl.b32   %r151, %r159, 16;\n"
    "  mov.b32 %f273, %r151;\n"
    "  add.rn.f32 %f338, %f338, %f273;\n"
    "  and.b32    %r152, %r159, -65536;\n"
    "  mov.b32 %f277, %r152;\n"
    "  add.rn.f32 %f337, %f337, %f277;\n"
    "  @%p8 bra   $L__BB0_12;\n"
    "  add.s32   %r172, %r191, 2;\n"
    "  mul.wide.u32   %rd39, %r172, %r12;\n"
    "  shl.b64   %rd43, %rd39, 4;\n"
    "  add.s64   %rd44, %rd14, %rd43;\n"
    "  ld.global.nc.v4.u32   {%r173, %r174, %r175, %r176}, [%rd44];\n"
    "  shl.b32   %r164, %r173, 16;\n"
    "  mov.b32 %f281, %r164;\n"
    "  add.rn.f32 %f344, %f344, %f281;\n"
    "  and.b32    %r165, %r173, -65536;\n"
    "  mov.b32 %f285, %r165;\n"
    "  add.rn.f32 %f343, %f343, %f285;\n"
    "  shl.b32   %r166, %r174, 16;\n"
    "  mov.b32 %f289, %r166;\n"
    "  add.rn.f32 %f342, %f342, %f289;\n"
    "  and.b32    %r167, %r174, -65536;\n"
    "  mov.b32 %f293, %r167;\n"
    "  add.rn.f32 %f341, %f341, %f293;\n"
    "  shl.b32   %r168, %r175, 16;\n"
    "  mov.b32 %f297, %r168;\n"
    "  add.rn.f32 %f340, %f340, %f297;\n"
    "  and.b32    %r169, %r175, -65536;\n"
    "  mov.b32 %f301, %r169;\n"
    "  add.rn.f32 %f339, %f339, %f301;\n"
    "  shl.b32   %r170, %r176, 16;\n"
    "  mov.b32 %f305, %r170;\n"
    "  add.rn.f32 %f338, %f338, %f305;\n"
    "  and.b32    %r171, %r176, -65536;\n"
    "  mov.b32 %f309, %r171;\n"
    "  add.rn.f32 %f337, %f337, %f309;\n"
    "$L__BB0_12:\n"
    "  add.s64   %rd47, %rd45, %rd13;\n"
    "  cvt.rn.bf16x2.f32 %r184, %f337, %f338;\n"
    "  cvt.rn.bf16x2.f32 %r183, %f339, %f340;\n"
    "  cvt.rn.bf16x2.f32 %r182, %f341, %f342;\n"
    "  cvt.rn.bf16x2.f32 %r181, %f343, %f344;\n"
    "  st.global.v4.u32   [%rd47], {%r181, %r182, %r183, %r184};\n"
    "  add.s32   %r187, %r186, %r187;\n"
    "  setp.lt.u32   %p9, %r187, %r12;\n"
    "  @%p9 bra   $L__BB0_5;\n"
    "  bra.uni   $L__BB0_13;\n"
    "$L__BB0_2:\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  cvta.to.global.u64   %rd2, %rd7;\n"
    "  mov.u32 %r29, %nctaid.x;\n"
    "  shl.b32   %r38, %r29, 8;\n"
    "$L__BB0_3:\n"
    "  mul.wide.u32   %rd9, %r187, 16;\n"
    "  add.s64   %rd10, %rd2, %rd9;\n"
    "  ld.global.nc.v4.u32   {%r30, %r31, %r32, %r33}, [%rd10];\n"
    "  shl.b32   %r17, %r30, 16;\n"
    "  mov.b32 %f65, %r17;\n"
    "  and.b32    %r18, %r30, -65536;\n"
    "  mov.b32 %f66, %r18;\n"
    "  shl.b32   %r19, %r31, 16;\n"
    "  mov.b32 %f67, %r19;\n"
    "  and.b32    %r20, %r31, -65536;\n"
    "  mov.b32 %f68, %r20;\n"
    "  shl.b32   %r21, %r32, 16;\n"
    "  mov.b32 %f69, %r21;\n"
    "  and.b32    %r22, %r32, -65536;\n"
    "  mov.b32 %f70, %r22;\n"
    "  shl.b32   %r23, %r33, 16;\n"
    "  mov.b32 %f71, %r23;\n"
    "  and.b32    %r24, %r33, -65536;\n"
    "  mov.b32 %f72, %r24;\n"
    "  add.s64   %rd11, %rd1, %rd9;\n"
    "  cvt.rn.bf16x2.f32 %r28, %f72, %f71;\n"
    "  cvt.rn.bf16x2.f32 %r27, %f70, %f69;\n"
    "  cvt.rn.bf16x2.f32 %r26, %f68, %f67;\n"
    "  cvt.rn.bf16x2.f32 %r25, %f66, %f65;\n"
    "  st.global.v4.u32   [%rd11], {%r25, %r26, %r27, %r28};\n"
    "  add.s32   %r187, %r38, %r187;\n"
    "  setp.lt.u32   %p3, %r187, %r12;\n"
    "  @%p3 bra   $L__BB0_3;\n"
    "$L__BB0_13:\n"
    "  ret;\n"
    "}\n";
/* END GENERATED RT_L3PP_PTX */

#define RT_L3PP_OP_FILL 74 /* LLAMA3_PP_FILL preflight record */

/* One stage layer's row-parallel matrices as the W TP shards. */
typedef struct {
    RtLlama3Matrix o[LLAMA3_MAX_WORLD], down[LLAMA3_MAX_WORLD];
} RtL3ppRowPar;

typedef struct RtL3pp {
    int W, stage, per;          /* TP group size = stage count, this rank's stage, layers per stage */
    RtL3ppRowPar *rp;           /* [per] */
    CUdeviceptr part, shard_in; /* [W][R][dim] bf16 partials; [R][max(dim, ffn) / W] compact shard input */
    CUdeviceptr recs;           /* f32 metadata records [capacity / R][R + 1] */
    CUdeviceptr staging;        /* hand-off send staging [W - 1][per][2][blocks][kv / W][16][dh] bf16 */
    CUdeviceptr rstaging;       /* hand-off receive staging, same layout per source rank */
    size_t staging_bytes;
    CUevent ev[3];              /* fill start, pipeline end, hand-off end */
    CUmodule mod;               /* RT_L3PP_PTX in this engine's context */
    CUfunction sum;             /* l3pp_rank_sum */
    double pipe_ms, handoff_ms;
} RtL3pp;

/* Loads the rank-sum kernel into the engine's own context (per engine, unloaded at close: no module or session
 * pointer is cached across sessions). */
static bool rt_l3pp_module(RtLlama3Call c, RtL3pp *p) {
    CudaApi *cu = &c.st->cu;
    if (!cu->cuModuleLoadDataEx || cu->cuModuleLoadDataEx(&p->mod, RT_L3PP_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !p->mod) {
        p->mod = NULL;
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 pp rank-sum module failed to load");
    }
    if (cu->cuModuleGetFunction(&p->sum, p->mod, "l3pp_rank_sum") != CUDA_SUCCESS)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 pp rank-sum kernel missing");
    return true;
}

/* The split-K factor rt_llama3_l3_plan picks for an (n, k) matrix of a spec (M = 1 factors, batch-invariant)
 * engine with no ALIEN_ML_LLAMA3_L3_SPLITS override; 0 = W4T GEMV (shape not L3-eligible). */
static uint32_t rt_l3pp_split(RtState *st, uint32_t n, uint32_t k) {
    if (n < 8u || n % 8u || k % 128u) return 0u;
    uint32_t sp = rt_l3_default_splits(st, 1u, n, k);
    if (sp == 1u) sp = n >= 16384u ? 8u : 2u; /* batch_inv: no M = 1 GEMV */
    if (sp > k / 128u) sp = k / 128u;
    return sp < 1u ? 1u : sp;
}

/* Re-plans every stage matrix with the TP twin's split for its shard shape (see the header comment), sizes the
 * split-K workspace / semaphores for the full-width shapes and allocates the PP buffers. */
static bool rt_l3pp_plan(RtLlama3Call c, RtLlama3Model *m) {
    RtL3pp *p = m->pp;
    const RtLlama3Shape *s = &m->shape;
    uint32_t W = (uint32_t)p->W, kvw = (uint32_t)(s->kv * s->dh) / W, qw = (uint32_t)s->dim / W, fw = (uint32_t)s->ffn / W;
    bool tp_fuse_qkv = qw % 16u == 0 && kvw % 16u == 0 && !rt_llama3_env_off("ALIEN_ML_LLAMA3_FUSE");
    bool tp_fuse_gu = fw % 16u == 0 && !rt_llama3_env_off("ALIEN_ML_LLAMA3_FUSE");
    if (!m->use_l3 || tp_fuse_qkv != m->fuse_qkv || tp_fuse_gu != m->fuse_gu)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 pp needs the L3 kernels and the TP engine's fusions");
    uint32_t sq = rt_l3pp_split(c.st, qw, (uint32_t)s->dim), skv = rt_l3pp_split(c.st, kvw, (uint32_t)s->dim);
    uint32_t sqkv = rt_l3pp_split(c.st, qw + 2u * kvw, (uint32_t)s->dim), sf = rt_l3pp_split(c.st, fw, (uint32_t)s->dim);
    uint32_t sgu = rt_l3pp_split(c.st, 2u * fw, (uint32_t)s->dim), so = rt_l3pp_split(c.st, (uint32_t)s->dim, qw);
    uint32_t sd = rt_l3pp_split(c.st, (uint32_t)s->dim, fw), sh = rt_l3pp_split(c.st, (uint32_t)s->vocab / W, (uint32_t)s->dim);
    size_t ws = 0, sem = 0, rows = (size_t)m->batch;
    const struct { RtLlama3Matrix *w; uint32_t sp; } all[] = {{&m->head, sh}};
    for (int i = -1; i < p->per; i++) {
        RtLlama3Matrix *list[5 + 2 * LLAMA3_MAX_WORLD];
        uint32_t sps[5 + 2 * LLAMA3_MAX_WORLD];
        int n = 0;
        if (i < 0) {
            list[n] = all[0].w, sps[n++] = all[0].sp;
        } else {
            RtLlama3Layer *l = &m->layer[i];
            if (m->fuse_qkv) list[n] = &l->qkv, sps[n++] = sqkv;
            else list[n] = &l->weight[L3_Q], sps[n++] = sq, list[n] = &l->weight[L3_K], sps[n++] = skv,
                 list[n] = &l->weight[L3_V], sps[n++] = skv;
            if (m->fuse_gu) list[n] = &l->gu, sps[n++] = sgu;
            else list[n] = &l->weight[L3_GATE], sps[n++] = sf, list[n] = &l->weight[L3_UP], sps[n++] = sf;
            for (int r = 0; r < p->W; r++)
                list[n] = &p->rp[i].o[r], sps[n++] = so, list[n] = &p->rp[i].down[r], sps[n++] = sd;
        }
        for (int j = 0; j < n; j++) {
            list[j]->l3_splits = sps[j];
            if (sps[j] > 1u) {
                size_t need = (size_t)sps[j] * rows * list[j]->n, cols = (list[j]->n + 127u) / 128u;
                if (need > ws) ws = need;
                if (cols > sem) sem = cols;
            }
        }
    }
    rt_llama3_free(c.st, m->l3_ws);
    rt_llama3_free(c.st, m->l3_sem);
    m->l3_ws = m->l3_sem = 0;
    snprintf(m->gemm_name, sizeof(m->gemm_name), "pp%d/%d:qkv%u,gu%u,o%u,d%u,h%u|bi", p->stage, p->W, sqkv, sgu, so, sd, sh);
    if (ws && (!rt_llama3_alloc(c, &m->l3_ws, ws * 4) || !rt_llama3_alloc(c, &m->l3_sem, sem * 4) ||
               !rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->l3_sem, 0, sem, c.st->cu.stream), "L3 semaphore reset")))
        return false;
    size_t kmax = (size_t)(s->dim > s->ffn ? s->dim : s->ffn) / (size_t)W;
    int chunks = m->capacity / m->spec;
    size_t slice = (size_t)kvw * RT_PA_BLOCK * 2u;
    p->staging_bytes = (size_t)(W - 1u) * (size_t)p->per * 2u * (size_t)m->blocks * slice;
    return rt_l3pp_module(c, p) && rt_llama3_alloc(c, &p->part, (size_t)W * rows * (size_t)s->dim * 2u) &&
           rt_llama3_alloc(c, &p->shard_in, rows * kmax * 2u) &&
           rt_llama3_alloc(c, &p->recs, (size_t)chunks * (size_t)(m->spec + 1) * 4u) &&
           rt_llama3_alloc(c, &p->staging, p->staging_bytes) && rt_llama3_alloc(c, &p->rstaging, p->staging_bytes) &&
           rt_llama3_cuda(c, c.st->cu.cuEventCreate(&p->ev[0], 0), "pp event") &&
           rt_llama3_cuda(c, c.st->cu.cuEventCreate(&p->ev[1], 0), "pp event") &&
           rt_llama3_cuda(c, c.st->cu.cuEventCreate(&p->ev[2], 0), "pp event");
}

/* INIT (option pp, right after the TP twin's pa_pb was planned at the group's TP width): validates, then turns m into
 * stage `rank` of a W-stage pipeline over layers [rank L / W, (rank + 1) L / W) at full width (world 1). */
static bool rt_l3pp_setup(RtLlama3Call c, RtLlama3Model *m, const RtDistGroup *pg, int graphs) {
    if (!m->pp_req) return true;
    const char *sp = getenv("ALIEN_ML_LLAMA3_L3_SPLITS"), *gm = getenv("ALIEN_ML_LLAMA3_GEMM");
    if (!m->spec || m->shared || graphs != 0 || m->micro || m->local_am || m->kv_dtype != L3T_KV_BF16 ||
        m->shape.layers % pg->world_size || (sp && *sp) || (gm && *gm))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 pp needs spec=R, graph mode 0, bf16 KV, layers % W == 0, "
                                                     "no share / mb / am and no L3_SPLITS / GEMM overrides");
    RtL3pp *p = calloc(1, sizeof(*p));
    if (p) p->rp = calloc((size_t)(m->shape.layers / pg->world_size), sizeof(*p->rp));
    if (!p || !p->rp) {
        if (p) free(p);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate the pipeline state");
    }
    p->W = pg->world_size;
    p->stage = pg->rank;
    p->per = m->shape.layers / p->W;
    m->pp = p;
    m->layer0 = p->stage * p->per;
    m->pp_world = p->W;
    m->shape.layers = p->per;
    m->world = 1;
    m->rank = 0;
    return true;
}

/* Loads matrix w (L3_O or L3_DOWN) of stage layer i as the W TP shards (HF checkpoint: same columns, same RTN groups
 * as the TP engine's shards). */
static bool rt_l3pp_hf_rowpar(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f, const char *name, int i,
                              int w, CUdeviceptr raw_dev, size_t raw_bytes, CUdeviceptr codes_dev, CUdeviceptr err_dev) {
    RtL3pp *p = m->pp;
    int k = (w == L3_O ? m->shape.dim : m->shape.ffn) / p->W;
    bool ok = true;
    for (int r = 0; r < p->W && ok; r++) {
        m->rank = r;
        m->world = p->W;
        ok = rt_llama3_hf_matrix(c, m, s, f, name, w == L3_O ? &p->rp[i].o[r] : &p->rp[i].down[r], m->shape.dim, k,
                                 false, false, 0, raw_dev, raw_bytes, codes_dev, err_dev);
        m->rank = 0;
        m->world = 1;
    }
    return ok;
}

/* Fixture form of rt_l3pp_hf_rowpar: the deterministic generator windows of the TP shards. */
static bool rt_l3pp_fixture_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, float scale, CUdeviceptr tmp, int fd,
                                   uint8_t *io) {
    RtL3pp *p = m->pp;
    int k = (w == L3_O ? m->shape.dim : m->shape.ffn) / p->W;
    bool ok = true;
    for (int r = 0; r < p->W && ok; r++)
        ok = rt_llama3_matrix(c, m, w == L3_O ? &p->rp[i].o[r] : &p->rp[i].down[r], m->shape.dim, k, 0,
                              (unsigned)(r * k), (uint32_t)(1000 + 7 * (m->layer0 + i) + w), scale, false, tmp, fd, io);
    return ok;
}

/* Row-parallel linear of stage layer i (o_proj from attention, down_proj from the SwiGLU output): W shard GEMMs into
 * bf16 partials, then the rank-order sum into out. */
static bool rt_l3pp_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, CUdeviceptr x, CUdeviceptr out) {
    RtL3pp *p = m->pp;
    RtState *st = c.st;
    size_t rows = (size_t)m->batch, kfull = (size_t)(w == L3_O ? m->shape.dim : m->shape.ffn), k = kfull / (size_t)p->W;
    size_t dim = (size_t)m->shape.dim;
    rt_fx_init_syms(st);
    if (!g_fx.cuMemcpy2DAsync || !p->sum)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 pp needs cuMemcpy2DAsync and the rank-sum kernel");
    for (int r = 0; r < p->W; r++) {
        RtFxMemcpy2D cp;
        memset(&cp, 0, sizeof(cp));
        cp.srcMemoryType = RT_FX_MEM_DEVICE;
        cp.srcDevice = x + (CUdeviceptr)((size_t)r * k * 2u);
        cp.srcPitch = kfull * 2u;
        cp.dstMemoryType = RT_FX_MEM_DEVICE;
        cp.dstDevice = p->shard_in;
        cp.dstPitch = k * 2u;
        cp.WidthInBytes = k * 2u;
        cp.Height = rows;
        const RtLlama3Matrix *mat = w == L3_O ? &p->rp[i].o[r] : &p->rp[i].down[r];
        if (!rt_llama3_cuda(c, g_fx.cuMemcpy2DAsync(&cp, st->cu.stream), "pp shard input") ||
            !rt_llama3_linear(c, m, mat, p->shard_in, p->part + (CUdeviceptr)((size_t)r * rows * dim * 2u)))
            return false;
    }
    CUdeviceptr part = p->part;
    uint32_t units = (uint32_t)(rows * dim / 8u), W = (uint32_t)p->W;
    unsigned grid = (units + 255u) / 256u;
    if (grid > 1024u) grid = 1024u;
    void *a[] = {&part, &out, &units, &W};
    return rt_llama3_cuda(c, st->cu.cuLaunchKernel(p->sum, grid, 1, 1, 256, 1, 1, 0, st->cu.stream, a, NULL),
                          "pp rank sum");
}

/* Frees the pipeline state (the stream is idle). */
static void rt_l3pp_close(RtState *st, RtLlama3Model *m) {
    RtL3pp *p = m->pp;
    if (!p) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; p->rp && i < p->per; i++)
        for (int r = 0; r < p->W; r++) {
            rt_llama3_free_matrix(st, &p->rp[i].o[r]);
            rt_llama3_free_matrix(st, &p->rp[i].down[r]);
        }
    CUdeviceptr bufs[] = {p->part, p->shard_in, p->recs, p->staging, p->rstaging};
    for (size_t b = 0; b < sizeof(bufs) / sizeof(bufs[0]); b++) rt_llama3_free(st, bufs[b]);
    for (int e = 0; e < 3; e++) {
        if (p->ev[e]) {
            if (cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(p->ev[e]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)p->ev[e]);
        }
    }
    if (p->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(p->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)p->mod);
    }
    free(p->rp);
    free(p);
    m->pp = NULL;
}

/* One stage's work on chunk ch (rows ch R .. ch R + R - 1): metadata, the input (embedding on stage 0, the previous
 * stage's residual pair otherwise), the stage's layers, then the residual pair to the next stage or, on the last stage
 * for the prompt's last chunk, the head and argmax into spec_out. */
static bool rt_l3pp_chunk(RtLlama3Call c, RtLlama3Model *m, RtDistGroup *pg, int ch, int last_ch) {
    RtL3pp *p = m->pp;
    RtState *st = c.st;
    size_t width = (size_t)m->batch * (size_t)m->shape.dim;
    CUdeviceptr rec = p->recs + (CUdeviceptr)((size_t)ch * (size_t)(m->spec + 1) * 4u);
    if (!rt_llama3_spec_unpack(st, &m->kernels, rec, m->tokens.dev_ptr, m->pos, m->lengths.dev_ptr, m->slots.dev_ptr,
                               (unsigned)m->spec, (unsigned)m->blocks * RT_PA_BLOCK, (unsigned)m->shape.vocab,
                               c.code, c.message, c.capacity))
        return false;
    bool ok = true;
    if (p->stage == 0) {
        ok = rt_llama3_embed(st, &m->kernels, m->x, m->embed.words, m->embed.scales, m->tokens.dev_ptr,
                             (unsigned)m->batch, (unsigned)m->shape.dim, (unsigned)m->shape.vocab, 0u,
                             c.code, c.message, c.capacity);
    } else {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)m->resid, width, ncclBfloat16, p->stage - 1, pg->nccl_comm,
                                 st->cu.stream) == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)m->down, width, ncclBfloat16, p->stage - 1, pg->nccl_comm,
                                 st->cu.stream) == ncclSuccess;
        ok = g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
        if (!ok) return rt_llama3_error(c, "ERR_DIST_NCCL", "Llama-3 pp stage receive failed");
    }
    for (int i = 0; ok && i < p->per; i++)
        ok = rt_llama3_compute(c, m, i, L3_ATTN) && rt_llama3_compute(c, m, i, L3_FFN);
    if (!ok) return false;
    if (p->stage < p->W - 1) {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
             g_nccl_p2p.ncclSend((const void *)(uintptr_t)m->resid, width, ncclBfloat16, p->stage + 1, pg->nccl_comm,
                                 st->cu.stream) == ncclSuccess &&
             g_nccl_p2p.ncclSend((const void *)(uintptr_t)m->down, width, ncclBfloat16, p->stage + 1, pg->nccl_comm,
                                 st->cu.stream) == ncclSuccess;
        ok = g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
        return ok || rt_llama3_error(c, "ERR_DIST_NCCL", "Llama-3 pp stage send failed");
    }
    if (ch != last_ch) return true;
    RtSlot *logits = rt_lookup_handle(st, m->logits_handle);
    if (!logits) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
    return rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
           rt_llama3_linear(c, m, &m->head, m->normed, logits->dev_ptr) &&
           rt_sampling_argmax(st, logits, &m->spec_out, m->batch, m->shape.vocab, c.code, c.message, c.capacity);
}

/* The parked TP decode engine whose pools receive the KV, or NULL with the error set. */
static const RtLlama3Model *rt_l3pp_lender(RtLlama3Call c, const RtLlama3Model *m, int n) {
    const RtLlama3Model *L = c.st->llama3_aux;
    const RtL3pp *p = m->pp;
    if (!L || L->pp || L->spec || L->shared || L->pg_id != m->pg_id || L->world != p->W || L->rank != p->stage ||
        L->shape.layers != p->W * p->per || L->shape.dim != m->shape.dim || L->shape.kv != m->shape.kv ||
        L->shape.dh != m->shape.dh || L->kv_dtype != L3T_KV_BF16 || L->capacity < n || L->fixture != m->fixture ||
        L->hf_ckpt != m->hf_ckpt) {
        rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 pp needs the parked TP decode engine of this group (bf16 KV, "
                                              "capacity >= the prompt)");
        return NULL;
    }
    return L;
}

/* One device-to-device pitched copy of `height` rows of `width` bytes. */
static bool rt_l3pp_copy2d(RtLlama3Call c, CUdeviceptr dst, size_t dpitch, CUdeviceptr src, size_t spitch, size_t width,
                           size_t height) {
    RtFxMemcpy2D cp;
    memset(&cp, 0, sizeof(cp));
    cp.srcMemoryType = RT_FX_MEM_DEVICE;
    cp.srcDevice = src;
    cp.srcPitch = spitch;
    cp.dstMemoryType = RT_FX_MEM_DEVICE;
    cp.dstDevice = dst;
    cp.dstPitch = dpitch;
    cp.WidthInBytes = width;
    cp.Height = height;
    return rt_llama3_cuda(c, g_fx.cuMemcpy2DAsync(&cp, c.st->cu.stream), "pp KV copy");
}

/* KV hand-off: every stage packs head shard r of each of its layers' K and V pages [0, nb) into one contiguous
 * message per destination rank r (layer-major, K then V; the stage's own shard is a local pitched copy straight into
 * its TP pools), one grouped NCCL exchange moves the W - 1 messages each way, and every rank unpacks what it received
 * into the first nb blocks of its TP pools ([block][H / W][16][dh]: contiguous). One message per pair keeps the NCCL
 * op count at 2 (W - 1) per rank. */
static bool rt_l3pp_handoff(RtLlama3Call c, RtLlama3Model *m, const RtLlama3Model *L, RtDistGroup *pg, int n) {
    RtL3pp *p = m->pp;
    CudaApi *cu = &c.st->cu;
    size_t nb = (size_t)(n + RT_PA_BLOCK - 1) / RT_PA_BLOCK, kvl = (size_t)m->shape.kv / (size_t)p->W;
    size_t slice = kvl * RT_PA_BLOCK * (size_t)m->shape.dh * 2u, pitch = slice * (size_t)p->W;
    size_t region = nb * slice, msg = region * 2u * (size_t)p->per;
    for (int r = 0, ri = 0; r < p->W; r++) {
        for (int i = 0; i < p->per; i++) {
            const RtLlama3Layer *src = &m->layer[i];
            const RtLlama3Layer *dst = &L->layer[m->layer0 + i];
            for (int kv = 0; kv < 2; kv++) {
                CUdeviceptr s = (kv ? src->values.dev_ptr : src->keys.dev_ptr) + (CUdeviceptr)((size_t)r * slice);
                CUdeviceptr d = r == p->stage ? (kv ? dst->values.dev_ptr : dst->keys.dev_ptr)
                                              : p->staging + (CUdeviceptr)((size_t)ri * msg + (size_t)(2 * i + kv) * region);
                if (!rt_l3pp_copy2d(c, d, slice, s, pitch, slice, nb)) return false;
            }
        }
        if (r != p->stage) ri++;
    }
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    for (int r = 0, ri = 0; r < p->W; r++) {
        if (r == p->stage) continue;
        CUdeviceptr out = p->staging + (CUdeviceptr)((size_t)ri * msg), in = p->rstaging + (CUdeviceptr)((size_t)ri * msg);
        ok = ok && g_nccl_p2p.ncclSend((const void *)(uintptr_t)out, msg / 2u, ncclBfloat16, r, pg->nccl_comm,
                                       cu->stream) == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)in, msg / 2u, ncclBfloat16, r, pg->nccl_comm, cu->stream) == ncclSuccess;
        ri++;
    }
    ok = g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
    if (!ok) return rt_llama3_error(c, "ERR_DIST_NCCL", "Llama-3 pp KV hand-off failed");
    for (int r = 0, ri = 0; ok && r < p->W; r++) {
        if (r == p->stage) continue;
        for (int j = 0; ok && j < p->per; j++) {
            const RtLlama3Layer *dst = &L->layer[r * p->per + j];
            CUdeviceptr in = p->rstaging + (CUdeviceptr)((size_t)ri * msg + (size_t)(2 * j) * region);
            ok = rt_llama3_cuda(c, cu->cuMemcpyDtoDAsync_v2(dst->keys.dev_ptr, in, region, cu->stream), "pp KV unpack") &&
                 rt_llama3_cuda(c, cu->cuMemcpyDtoDAsync_v2(dst->values.dev_ptr, in + (CUdeviceptr)region, region,
                                                            cu->stream), "pp KV unpack");
        }
        ri++;
    }
    return ok;
}

/* Builds and uploads the chunk records {p, t_0 .. t_{R-1}} of a prompt of n tokens (tokens only on stage 0). */
static bool rt_l3pp_records(RtLlama3Call c, RtLlama3Model *m, const RtSlot *toks, int n) {
    int R = m->spec, chunks = (n + R - 1) / R;
    float *rec = calloc((size_t)chunks * (size_t)(R + 1), sizeof(float));
    int32_t *ids = m->pp->stage == 0 ? malloc((size_t)n * sizeof(int32_t)) : NULL;
    bool ok = rec && (m->pp->stage != 0 || ids);
    if (!ok) rt_llama3_error(c, "ERR_OOM", "cannot allocate the pp records");
    if (ok && ids) ok = rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoH_v2(ids, toks->dev_ptr, (size_t)n * 4u), "pp token read");
    for (int ch = 0; ok && ch < chunks; ch++) {
        float *r = rec + (size_t)ch * (size_t)(R + 1);
        r[0] = (float)(ch * R);
        for (int j = 0; ids && j < R && ch * R + j < n; j++) {
            if (ids[ch * R + j] < 0 || ids[ch * R + j] >= m->shape.vocab) {
                ok = rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 pp prompt token outside the vocabulary");
                break;
            }
            r[1 + j] = (float)ids[ch * R + j];
        }
    }
    if (ok) ok = rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(m->pp->recs, rec, (size_t)chunks * (size_t)(R + 1) * 4u),
                                "pp record upload");
    free(rec);
    free(ids);
    return ok;
}

/* LLAMA3_PP_FILL h n (every rank of the group, the pp twin current, the TP decode engine parked): prefills the n prompt
 * tokens of i32 slot h (read on stage 0 only) through the pipeline, hands the KV to the parked engine and broadcasts
 * the first generated token from the last stage. Reply: wall us, first token, pipeline us, hand-off us (GPU spans,
 * rank-local). A local rejection joins the preflight poisoned; a failure after it aborts the communicator. */
static bool rt_l3pp_fill(RtLlama3Call c, RtLlama3Model *m, uint64_t handle, int n, char *reply, size_t size) {
    RtState *st = c.st;
    RtL3pp *p = m->pp;
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    if (!pg->is_nccl || pg->rank != p->stage || pg->world_size != p->W)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 process group changed");
    char lc[64] = {0}, lb[256] = {0};
    RtLlama3Call lcall = {st, lc, lb, sizeof(lb)};
    int R = m->spec, chunks = (n + R - 1) / R;
    const RtSlot *toks = rt_lookup_handle(st, handle);
    rt_nccl_p2p_resolve(st);
    const RtLlama3Model *L = rt_l3pp_lender(lcall, m, n);
    rt_fx_init_syms(st);
    if (L && (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv || !g_nccl.ncclBroadcast ||
              !g_fx.cuMemcpy2DAsync || !st->cu.cuMemcpyDtoDAsync_v2))
        rt_llama3_error(lcall, "ERR_UNSUPPORTED", "Llama-3 pp needs NCCL send / recv / broadcast and async copies");
    else if (L && (n < 1 || chunks * R > m->capacity || !toks || !toks->is_cuda || toks->dtype != DT_I32 ||
                   toks->numel < n))
        rt_llama3_error(lcall, "ERR_INVALID_ARG", "Llama-3 pp prompt: i32 CUDA tokens, 1 <= n, whole chunks <= capacity");
    else if (L)
        (void)rt_l3pp_records(lcall, m, toks, n);
    DistPreflight pf = {m->pg_id, lc[0] ? -1 : RT_L3PP_OP_FILL, (int64_t)m->next_run, n, 0, R};
    bool pre = (lc[0] && !rt_llama3_reject_together()) ||
               dist_nccl_preflight(st, pg, &pf, true, NULL, c.code, c.message, c.capacity);
    if (lc[0]) {
        strcpy(c.code, lc);
        snprintf(c.message, c.capacity, "%s", lb);
        return false;
    }
    if (!pre) return false;
    m->next_run++;
    uint64_t t0 = rt_llama3_time_us();
    int row = (n - 1) % R;
    CUdeviceptr first = m->spec_out.dev_ptr + (CUdeviceptr)((size_t)row * 4u);
    bool ok = rt_llama3_cuda(c, st->cu.cuEventRecord(p->ev[0], st->cu.stream), "pp event");
    for (int ch = 0; ok && ch < chunks; ch++) ok = rt_l3pp_chunk(c, m, pg, ch, chunks - 1);
    ok = ok && rt_llama3_cuda(c, st->cu.cuEventRecord(p->ev[1], st->cu.stream), "pp event") &&
         rt_l3pp_handoff(c, m, L, pg, n) &&
         (g_nccl.ncclBroadcast((const void *)(uintptr_t)first, (void *)(uintptr_t)first, 1, ncclInt32, p->W - 1,
                               pg->nccl_comm, st->cu.stream) == ncclSuccess ||
          rt_llama3_error(c, "ERR_DIST_NCCL", "Llama-3 pp first-token broadcast failed")) &&
         rt_llama3_cuda(c, st->cu.cuEventRecord(p->ev[2], st->cu.stream), "pp event") &&
         dist_nccl_wait(st, pg, "Llama-3 pp prefill", c.code, c.message, c.capacity);
    int32_t tok = -1;
    float pipe = 0.0f, hand = 0.0f;
    ok = ok && rt_llama3_cuda(c, st->cu.cuMemcpyDtoH_v2(&tok, first, 4u), "pp token download") &&
         rt_llama3_cuda(c, st->cu.cuEventElapsedTime(&pipe, p->ev[0], p->ev[1]), "pp interval") &&
         rt_llama3_cuda(c, st->cu.cuEventElapsedTime(&hand, p->ev[1], p->ev[2]), "pp interval") &&
         rt_llama3_peak(c, m);
    if (!ok) {
        rt_nccl_abort_comm(pg);
        return false;
    }
    if (tok < 0 || tok >= m->shape.vocab) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 pp first token out of range");
    p->pipe_ms = pipe;
    p->handoff_ms = hand;
    snprintf(reply, size, "%" PRIu64 " %d %.0f %.0f", rt_llama3_time_us() - t0, (int)tok, pipe * 1000.0, hand * 1000.0);
    return true;
}

/* INIT tail of a pp twin (every rank already committed): one grouped exchange with both pipeline neighbours and one
 * all-to-all of a few bytes, so the NCCL peer connections exist before the first timed fill. */
static bool rt_l3pp_warm(RtLlama3Call c, RtLlama3Model *m) {
    RtL3pp *p = m->pp;
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    rt_nccl_p2p_resolve(c.st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 pp needs NCCL send / recv");
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    for (int r = 0; r < p->W; r++) {
        if (r == p->stage) continue;
        ok = ok && g_nccl_p2p.ncclSend((const void *)(uintptr_t)p->part, 8, ncclBfloat16, r, pg->nccl_comm,
                                       c.st->cu.stream) == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)(p->part + 64u + (CUdeviceptr)r * 16u), 8, ncclBfloat16, r,
                                 pg->nccl_comm, c.st->cu.stream) == ncclSuccess;
    }
    ok = g_nccl_p2p.ncclGroupEnd() == ncclSuccess && ok;
    if (ok) ok = dist_nccl_wait(c.st, pg, "Llama-3 pp warm-up", c.code, c.message, c.capacity);
    else rt_llama3_error(c, "ERR_DIST_NCCL", "Llama-3 pp warm-up exchange failed");
    if (!ok) rt_nccl_abort_comm(pg);
    return ok;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_PP_H */
