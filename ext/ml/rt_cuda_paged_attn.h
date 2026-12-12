#ifndef ALIEN_ML_RT_CUDA_PAGED_ATTN_H
#define ALIEN_ML_RT_CUDA_PAGED_ATTN_H

/* -------------------------------------------------------------------------
 * vLLM-class PagedAttention Decode + Fused Paged KV-Cache Write (PTX 7.0)
 *
 * Unified physical paged KV pool layout (per K and V):
 *     cache[num_blocks, H_kv, block_size, D]       (f32 or bf16)
 * Logical -> physical mapping per sequence via
 *     block_tables[B, max_blocks_per_seq]  (i32 physical block ids)
 *     context_lens[B]                      (i32 tokens already in the cache)
 *
 * Kernels (all stream-ordered, zero host sync, CUDA-Graph-capture-safe):
 *   1. alien_paged_kv_write  (static PTX): scatters K_new/V_new [T, H_kv, D]
 *      into the paged pool through slot_mapping[T] (slot = block*bs + offset,
 *      negative slot = padding token, skipped) in ONE launch, 16B per thread.
 *   2. Generated, lazily JIT'd FlashDecoding split-KV PagedAttention decode kernels. One CTA
 *      (4 warps) per (kv-partition, kv_head x q-head-chunk, sequence); all query heads of a GQA
 *      group share every K/V byte loaded from HBM; warps own 16-token blocks round-robin; online
 *      base-2 softmax (ex2.approx) with f32 state; branch-free cross-warp merge.
 *      - bf16: alien_paged_attn_decode_bf16_mma_d<D> -- tensor cores (mma.sync.m16n8k16, f32
 *        accumulate) for both QK^T and P.V, up to 8 query heads per CTA, P split into bf16 hi+lo
 *        so the P.V product keeps ~f32 precision; K/Q/V fragments come straight from coalesced
 *        16-byte loads via a permuted reduction index + prmt.
 *      - f32: alien_paged_attn_decode_f32_d<D>_g<GC> -- CUDA cores (exact f32 FMA), each half-warp
 *        owns one token row, QK^T reduced with a transposing recursive-halving butterfly.
 *   3. alien_paged_attn_reduce_<dt> (static PTX): log-sum-exp merge of the
 *      split-KV partitions (only launched when >1 partition is possible).
 *
 * CUDA Graph safety: grid dimensions depend only on static shapes
 * (B, H, max_blocks_per_seq); the real per-sequence context lengths are read
 * on-device, so a captured decode step can be replayed for growing
 * context_lens / slot_mapping (updated in place via COPY_INTO) without
 * re-capture. The split-KV workspace is grow-only and never freed while the
 * session lives (retired buffers are kept until teardown), so captured graphs
 * never reference freed memory.
 *
 * RPC verbs (rt_cuda_paged_attn_try_dispatch):
 *   PAGED_KV_WRITE k_new v_new k_cache v_cache slot_mapping H_kv D block_size
 *   ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T H_q H_kv D ld block_size interleaved
 *       Rotate Q/K from packed Q|K|V rows and scatter K/V using device positions and slots.
 *   PAGED_ATTN_DECODE out q k_cache v_cache block_tables context_lens
 *                     B H_q H_kv D block_size max_blocks_per_seq scale [part_blocks]
 *   PAGED_ATTN_PLAN f32|bf16 B H_q H_kv D max_blocks_per_seq [part_blocks]
 *                     -> "gc nc part_blocks num_parts ws_bytes ctas"
 * ------------------------------------------------------------------------- */

#include <stdarg.h>

#ifndef RT_PA_GEN_ONLY
#include "rt_common.h"
#endif

#define RT_PA_BLOCK 16
#define RT_PA_NW 4
#define RT_PA_THREADS (RT_PA_NW * 32)
#define RT_PA_NVAR 16
#define RT_PA_MAX_RETIRED 32
#define RT_PA_MAX_PARTS 1024   /* reduce kernel stages one weight per partition in 4 KiB smem */

/* ---------------------------------------------------------------------------
 * Static PTX: fused paged KV write + split-KV partition reduce (f32 / bf16 out)
 * ------------------------------------------------------------------------- */
static const char RT_CUDA_PAGED_ATTN_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    /* 1. Fused paged KV-cache write: one thread per 16-byte chunk, K and V together. */
    ".visible .entry alien_paged_kv_write(\n"
    "  .param .u64 p_kn, .param .u64 p_vn, .param .u64 p_kc, .param .u64 p_vc, .param .u64 p_slot,\n"
    "  .param .u32 p_ntok, .param .u32 p_hkv, .param .u32 p_cpr, .param .u32 p_bs, .param .u32 p_nslots\n"
    ") {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<20>; .reg .u64 %rd<12>; .reg .b32 %x<8>;\n"
    "  ld.param.u64 %rd0, [p_kn]; ld.param.u64 %rd1, [p_vn]; ld.param.u64 %rd2, [p_kc];\n"
    "  ld.param.u64 %rd3, [p_vc]; ld.param.u64 %rd4, [p_slot];\n"
    "  ld.param.u32 %r0, [p_ntok]; ld.param.u32 %r1, [p_hkv]; ld.param.u32 %r2, [p_cpr];\n"
    "  ld.param.u32 %r3, [p_bs]; ld.param.u32 %r4, [p_nslots];\n"
    "  mul.lo.u32 %r5, %r0, %r1; mul.lo.u32 %r5, %r5, %r2;\n"          /* total chunks */
    "  mov.u32 %r6, %ctaid.x; mov.u32 %r7, %ntid.x; mov.u32 %r8, %tid.x;\n"
    "  mad.lo.u32 %r9, %r6, %r7, %r8;\n"                                /* i */
    "  mov.u32 %r10, %nctaid.x; mul.lo.u32 %r10, %r10, %r7;\n"          /* stride */
    "L_KVW_LOOP:\n"
    "  setp.ge.u32 %p0, %r9, %r5; @%p0 bra L_KVW_END;\n"
    "  div.u32 %r11, %r9, %r2; mul.lo.u32 %r12, %r11, %r2; sub.u32 %r12, %r9, %r12;\n" /* row, chunk */
    "  div.u32 %r13, %r11, %r1; mul.lo.u32 %r14, %r13, %r1; sub.u32 %r14, %r11, %r14;\n" /* tok, head */
    "  mul.wide.u32 %rd5, %r13, 4; add.u64 %rd5, %rd4, %rd5; ld.global.nc.s32 %r15, [%rd5];\n"
    "  setp.lt.s32 %p1, %r15, 0; setp.ge.s32 %p2, %r15, %r4; or.pred %p1, %p1, %p2; @%p1 bra L_KVW_NEXT;\n"
    "  div.u32 %r16, %r15, %r3; mul.lo.u32 %r17, %r16, %r3; sub.u32 %r17, %r15, %r17;\n" /* blk, off */
    "  mad.lo.u32 %r18, %r16, %r1, %r14;\n"                              /* blk*hkv + head (host-checked < 2^31) */
    "  mul.wide.u32 %rd6, %r18, %r3; cvt.u64.u32 %rd7, %r17; add.u64 %rd6, %rd6, %rd7;\n" /* dst row */
    "  cvt.u64.u32 %rd7, %r2; mul.lo.u64 %rd6, %rd6, %rd7; cvt.u64.u32 %rd7, %r12; add.u64 %rd6, %rd6, %rd7;\n"
    "  shl.b64 %rd6, %rd6, 4;\n"                                         /* dst byte offset */
    "  mul.wide.u32 %rd8, %r9, 16;\n"                                    /* src byte offset */
    "  add.u64 %rd9, %rd0, %rd8; ld.global.nc.v4.b32 {%x0, %x1, %x2, %x3}, [%rd9];\n"
    "  add.u64 %rd10, %rd1, %rd8; ld.global.nc.v4.b32 {%x4, %x5, %x6, %x7}, [%rd10];\n"
    "  add.u64 %rd9, %rd2, %rd6; st.global.v4.b32 [%rd9], {%x0, %x1, %x2, %x3};\n"
    "  add.u64 %rd10, %rd3, %rd6; st.global.v4.b32 [%rd10], {%x4, %x5, %x6, %x7};\n"
    "L_KVW_NEXT:\n"
    "  add.u32 %r9, %r9, %r10; bra L_KVW_LOOP;\n"
    "L_KVW_END: ret;\n"
    "}\n"
    /* One CTA per (token, Q-or-KV head). One lane owns both elements of a
     * rotation pair, including the corresponding raw V bytes for KV heads. */
    ".visible .entry alien_rope_paged_kv_write(\n"
    "  .param .u64 p_qkv, .param .u64 p_qo, .param .u64 p_kc, .param .u64 p_vc,\n"
    "  .param .u64 p_cos, .param .u64 p_sin, .param .u64 p_pos, .param .u64 p_slot,\n"
    "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_d, .param .u32 p_ld,\n"
    "  .param .u32 p_bs, .param .u32 p_nslots, .param .u32 p_npos, .param .u32 p_flags\n"
    ") {\n"
    "  .reg .pred %p, %bf, %kv, %inter, %ok; .reg .b16 %h0, %h1; .reg .b32 %x0, %x1;\n"
    "  .reg .u32 %hq, %hkv, %d, %ld, %s, %half, %nt, %i, %row, %head, %tmp, %flags, %shift;\n"
    "  .reg .u32 %j0, %j1, %bs, %slot, %max, %blk; .reg .f32 %c, %sn, %tmpf;\n"
    "  .reg .u64 %in, %out, %qkv, %v, %so, %co, %idx, %ptr0, %ptr1, %ip0, %ip1, %delta, %off;\n"
    "  ld.param.u32 %d, [p_d]; shr.u32 %half, %d, 1; mov.u32 %i, %tid.x;\n"
    "  setp.ge.u32 %p, %i, %half; @%p ret;\n"
    "  ld.param.u32 %hq, [p_hq]; ld.param.u32 %hkv, [p_hkv]; ld.param.u32 %ld, [p_ld];\n"
    "  ld.param.u32 %flags, [p_flags]; and.b32 %shift, %flags, 1; setp.ne.u32 %bf, %shift, 0;\n"
    "  sub.u32 %shift, 2, %shift; and.b32 %tmp, %flags, 2; setp.ne.u32 %inter, %tmp, 0;\n"
    "  add.u32 %nt, %hq, %hkv; mov.u32 %s, %ctaid.x; div.u32 %row, %s, %nt;\n"
    "  mul.lo.u32 %tmp, %row, %nt; sub.u32 %head, %s, %tmp; setp.ge.u32 %kv, %head, %hq;\n"
    "  mul.wide.u32 %off, %row, %ld; mul.wide.u32 %idx, %head, %d; add.u64 %idx, %idx, %off;\n"
    "  shl.b64 %idx, %idx, %shift; ld.param.u64 %qkv, [p_qkv]; add.u64 %in, %qkv, %idx;\n"
    "  shl.b32 %j0, %i, 1; add.u32 %j1, %j0, 1; @!%inter mov.u32 %j0, %i; @!%inter add.u32 %j1, %i, %half;\n"
    "  mul.wide.u32 %ip0, %j0, 1; mul.wide.u32 %ip1, %j1, 1; shl.b64 %ip0, %ip0, %shift;\n"
    "  shl.b64 %ip1, %ip1, %shift; add.u64 %ptr0, %in, %ip0; add.u64 %ptr1, %in, %ip1;\n"
    "  @%kv bra.uni L_RPKV_CACHE;\n"
    "  ld.param.u64 %out, [p_qo];\n"
    "  mul.wide.u32 %off, %row, %hq; cvt.u64.u32 %idx, %head; add.u64 %off, %off, %idx;\n"
    "  cvt.u64.u32 %idx, %d; mul.lo.u64 %off, %off, %idx; shl.b64 %off, %off, %shift;\n"
    "  add.u64 %out, %out, %off; bra.uni L_RPKV_ROT;\n"
    "L_RPKV_CACHE:\n"
    "  ld.param.u64 %so, [p_slot]; mul.wide.u32 %off, %row, 4; add.u64 %so, %so, %off;\n"
    "  ld.global.u32 %slot, [%so]; ld.param.u32 %max, [p_nslots]; setp.ge.u32 %p, %slot, %max; @%p ret;\n"
    "  ld.param.u32 %bs, [p_bs]; div.u32 %blk, %slot, %bs; mul.lo.u32 %tmp, %blk, %bs;\n"
    "  sub.u32 %slot, %slot, %tmp; sub.u32 %head, %head, %hq; mul.wide.u32 %off, %blk, %hkv;\n"
    "  cvt.u64.u32 %idx, %head; add.u64 %off, %off, %idx; cvt.u64.u32 %idx, %bs; mul.lo.u64 %off, %off, %idx;\n"
    "  cvt.u64.u32 %idx, %slot; add.u64 %off, %off, %idx;\n"
    "  cvt.u64.u32 %idx, %d; mul.lo.u64 %off, %off, %idx; shl.b64 %off, %off, %shift;\n"
    "  ld.param.u64 %out, [p_kc]; ld.param.u64 %v, [p_vc]; add.u64 %out, %out, %off; add.u64 %v, %v, %off;\n"
    "  mul.wide.u32 %delta, %hkv, %d; shl.b64 %delta, %delta, %shift;\n"
    "  add.u64 %so, %ptr0, %delta; add.u64 %co, %ptr1, %delta;\n"
    "  add.u64 %off, %v, %ip0; add.u64 %idx, %v, %ip1;\n"
    "  @%bf ld.global.b16 %h0, [%so]; @%bf ld.global.b16 %h1, [%co];\n"
    "  @!%bf ld.global.b32 %x0, [%so]; @!%bf ld.global.b32 %x1, [%co];\n"
    "  @%bf st.global.b16 [%off], %h0; @%bf st.global.b16 [%idx], %h1;\n"
    "  @!%bf st.global.b32 [%off], %x0; @!%bf st.global.b32 [%idx], %x1;\n"
    "L_RPKV_ROT:\n"
    "  ld.param.u32 %max, [p_npos]; ld.param.u64 %so, [p_pos]; and.b32 %tmp, %flags, 4;\n"
    "  setp.eq.u32 %p, %tmp, 0; @%p mul.wide.u32 %off, %row, 4; @%p add.u64 %so, %so, %off;\n"
    "  ld.global.u32 %tmp, [%so]; setp.lt.u32 %ok, %tmp, %max;\n"
    "  mov.b32 %x0, 0x7fffffff; mov.b32 %x1, 0x7fffffff; @!%ok bra.uni L_RPKV_STORE;\n"
    "  @%bf ld.global.b16 %h0, [%ptr0]; @%bf ld.global.b16 %h1, [%ptr1];\n"
    "  @%bf mov.b32 %x0, {0,%h0}; @%bf mov.b32 %x1, {0,%h1};\n"
    "  @!%bf ld.global.b32 %x0, [%ptr0]; @!%bf ld.global.b32 %x1, [%ptr1];\n"
    "  mul.wide.u32 %off, %tmp, %half; cvt.u64.u32 %idx, %i; add.u64 %off, %off, %idx; shl.b64 %off, %off, 2;\n"
    "  ld.param.u64 %co, [p_cos]; ld.param.u64 %so, [p_sin]; add.u64 %co, %co, %off; add.u64 %so, %so, %off;\n"
    "  ld.global.f32 %c, [%co]; ld.global.f32 %sn, [%so];\n"
    "  mul.f32 %tmpf, %x0, %sn; mul.f32 %x0, %x0, %c; mul.f32 %sn, %x1, %sn;\n"
    "  sub.f32 %x0, %x0, %sn; fma.rn.f32 %x1, %x1, %c, %tmpf;\n"
    "L_RPKV_STORE:\n"
    "  add.u64 %ptr0, %out, %ip0; add.u64 %ptr1, %out, %ip1;\n"
    "  @%bf cvt.rn.bf16.f32 %h0, %x0; @%bf cvt.rn.bf16.f32 %h1, %x1;\n"
    "  @%bf st.global.b16 [%ptr0], %h0; @%bf st.global.b16 [%ptr1], %h1;\n"
    "  @!%bf st.global.b32 [%ptr0], %x0; @!%bf st.global.b32 [%ptr1], %x1; ret;\n"
    "}\n"
    /* Split-KV partition merge: grid (H_q, B), 256 threads. Partitions are processed in
     *    parallel: block-wide max / exp-sum over the per-partition (m, l), weights staged in
     *    shared memory, then S = 256/D thread groups each sum a strided subset of partitions
     *    (4-way unrolled, independent loads) before a final shared-memory combine. NP <= 1024. */
#define RT_PA_REDUCE_PTX(NAME, STORE)                                                              \
    ".visible .entry " NAME "(\n"                                                                  \
    "  .param .u64 p_out, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp, .param .u64 p_cl,\n" \
    "  .param .u32 p_hq, .param .u32 p_d, .param .u32 p_np, .param .u32 p_pb, .param .u32 p_mbps\n" \
    ")\n.maxntid 256, 1, 1\n{\n"                                                                   \
    "  .shared .align 16 .b8 sm_w[4096]; .shared .align 16 .b8 sm_red[64]; .shared .align 16 .b8 sm_part[1024];\n" \
    "  .reg .pred %p<3>; .reg .b16 %hs;\n"                                                         \
    "  .reg .u32 %hqi, %bi, %t, %lane, %wid, %D, %np, %pb, %mbps, %hqn, %ctx, %vp, %row, %base;\n"  \
    "  .reg .u32 %p, %s, %S, %d, %sa, %t0, %t1, %ws;\n"                                            \
    "  .reg .u64 %rdo, %rdt, %rdm, %rdl, %rdc, %ra, %rb, %rstep;\n"                                \
    "  .reg .f32 %M, %x, %y, %w, %Ls, %L, %acc, %v0, %v1, %v2, %v3, %w0, %w1, %w2, %w3;\n"         \
    "  ld.param.u64 %rdo, [p_out]; ld.param.u64 %rdt, [p_tmp]; ld.param.u64 %rdm, [p_mp];\n"       \
    "  ld.param.u64 %rdl, [p_lp]; ld.param.u64 %rdc, [p_cl];\n"                                    \
    "  ld.param.u32 %hqn, [p_hq]; ld.param.u32 %D, [p_d]; ld.param.u32 %np, [p_np];\n"             \
    "  ld.param.u32 %pb, [p_pb]; ld.param.u32 %mbps, [p_mbps];\n"                                  \
    "  mov.u32 %hqi, %ctaid.x; mov.u32 %bi, %ctaid.y; mov.u32 %t, %tid.x;\n"                       \
    "  and.b32 %lane, %t, 31; shr.u32 %wid, %t, 5;\n"                                              \
    "  mul.wide.u32 %ra, %bi, 4; add.u64 %ra, %rdc, %ra; ld.global.nc.s32 %ctx, [%ra];\n"          \
    "  max.s32 %ctx, %ctx, 0; shl.b32 %t0, %mbps, 4; min.s32 %ctx, %ctx, %t0;\n"                   \
    "  add.s32 %ctx, %ctx, 15; shr.s32 %ctx, %ctx, 4;\n"                                           \
    "  add.u32 %vp, %ctx, %pb; sub.u32 %vp, %vp, 1; div.u32 %vp, %vp, %pb;\n"                      \
    "  setp.le.u32 %p0, %vp, 1; @%p0 bra L_END;\n"                                                 \
    "  mad.lo.u32 %row, %bi, %hqn, %hqi; mul.lo.u32 %base, %row, %np;\n"                           \
    "  mul.wide.u32 %ra, %base, 4; add.u64 %rdm, %rdm, %ra; add.u64 %rdl, %rdl, %ra;\n"            \
    "  mov.f32 %M, 0fFF800000; mov.u32 %p, %t;\n"                                                  \
    "L_P1:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P1E;\n"                                                \
    "  mul.wide.u32 %ra, %p, 4; add.u64 %rb, %rdm, %ra; ld.global.f32 %x, [%rb]; max.f32 %M, %M, %x;\n" \
    "  add.u32 %p, %p, 256; bra L_P1;\n"                                                           \
    "L_P1E:\n"                                                                                     \
    "  shfl.sync.bfly.b32 %x, %M, 16, 31, -1; max.f32 %M, %M, %x;\n"                               \
    "  shfl.sync.bfly.b32 %x, %M, 8, 31, -1; max.f32 %M, %M, %x;\n"                                \
    "  shfl.sync.bfly.b32 %x, %M, 4, 31, -1; max.f32 %M, %M, %x;\n"                                \
    "  shfl.sync.bfly.b32 %x, %M, 2, 31, -1; max.f32 %M, %M, %x;\n"                                \
    "  shfl.sync.bfly.b32 %x, %M, 1, 31, -1; max.f32 %M, %M, %x;\n"                                \
    "  mov.u32 %sa, sm_red; setp.eq.u32 %p1, %lane, 0; shl.b32 %t0, %wid, 2; add.u32 %t1, %sa, %t0;\n" \
    "  @%p1 st.shared.f32 [%t1], %M;\n"                                                            \
    "  bar.sync 0;\n"                                                                              \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa]; max.f32 %M, %v0, %v1; max.f32 %M, %M, %v2; max.f32 %M, %M, %v3;\n" \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa+16]; max.f32 %M, %M, %v0; max.f32 %M, %M, %v1;\n" \
    "  max.f32 %M, %M, %v2; max.f32 %M, %M, %v3;\n"                                                \
    "  mov.f32 %Ls, 0f00000000; mov.u32 %p, %t;\n"                                                 \
    "L_P2:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P2E;\n"                                                \
    "  mul.wide.u32 %ra, %p, 4; add.u64 %rb, %rdm, %ra; ld.global.f32 %x, [%rb];\n"                \
    "  add.u64 %rb, %rdl, %ra; ld.global.f32 %y, [%rb];\n"                                         \
    "  sub.f32 %x, %x, %M; ex2.approx.ftz.f32 %w, %x;\n"                                           \
    "  mov.u32 %t0, sm_w; shl.b32 %ws, %p, 2; add.u32 %t0, %t0, %ws; st.shared.f32 [%t0], %w;\n"   \
    "  fma.rn.f32 %Ls, %y, %w, %Ls;\n"                                                             \
    "  add.u32 %p, %p, 256; bra L_P2;\n"                                                           \
    "L_P2E:\n"                                                                                     \
    "  shfl.sync.bfly.b32 %x, %Ls, 16, 31, -1; add.f32 %Ls, %Ls, %x;\n"                            \
    "  shfl.sync.bfly.b32 %x, %Ls, 8, 31, -1; add.f32 %Ls, %Ls, %x;\n"                             \
    "  shfl.sync.bfly.b32 %x, %Ls, 4, 31, -1; add.f32 %Ls, %Ls, %x;\n"                             \
    "  shfl.sync.bfly.b32 %x, %Ls, 2, 31, -1; add.f32 %Ls, %Ls, %x;\n"                             \
    "  shfl.sync.bfly.b32 %x, %Ls, 1, 31, -1; add.f32 %Ls, %Ls, %x;\n"                             \
    "  @%p1 st.shared.f32 [%t1+32], %Ls;\n"                                                        \
    "  bar.sync 0;\n"                                                                              \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa+32]; add.f32 %L, %v0, %v1; add.f32 %L, %L, %v2; add.f32 %L, %L, %v3;\n" \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa+48]; add.f32 %L, %L, %v0; add.f32 %L, %L, %v1;\n" \
    "  add.f32 %L, %L, %v2; add.f32 %L, %L, %v3;\n"                                                \
    "  mov.u32 %t0, 256; div.u32 %S, %t0, %D; div.u32 %s, %t, %D; mul.lo.u32 %t0, %s, %D; sub.u32 %d, %t, %t0;\n" \
    "  add.u32 %t0, %base, %s; mad.lo.u32 %t0, %t0, %D, %d; mul.wide.u32 %ra, %t0, 4; add.u64 %rb, %rdt, %ra;\n" \
    "  mul.lo.u32 %t0, %S, %D; mul.wide.u32 %rstep, %t0, 4;\n"                                     \
    "  mov.u32 %sa, sm_w; shl.b32 %t0, %s, 2; add.u32 %t1, %sa, %t0; shl.b32 %ws, %S, 2;\n"        \
    "  mov.f32 %acc, 0f00000000; mov.u32 %p, %s;\n"                                                \
    "L_P3:\n"                                                                                      \
    "  mad.lo.u32 %t0, %S, 3, %p; setp.ge.u32 %p0, %t0, %vp; @%p0 bra L_P3T;\n"                    \
    "  ld.global.f32 %v0, [%rb]; add.u64 %ra, %rb, %rstep; ld.global.f32 %v1, [%ra];\n"            \
    "  add.u64 %ra, %ra, %rstep; ld.global.f32 %v2, [%ra]; add.u64 %ra, %ra, %rstep; ld.global.f32 %v3, [%ra];\n" \
    "  ld.shared.f32 %w0, [%t1]; add.u32 %t0, %t1, %ws; ld.shared.f32 %w1, [%t0];\n"               \
    "  add.u32 %t0, %t0, %ws; ld.shared.f32 %w2, [%t0]; add.u32 %t0, %t0, %ws; ld.shared.f32 %w3, [%t0];\n" \
    "  fma.rn.f32 %acc, %v0, %w0, %acc; fma.rn.f32 %acc, %v1, %w1, %acc;\n"                        \
    "  fma.rn.f32 %acc, %v2, %w2, %acc; fma.rn.f32 %acc, %v3, %w3, %acc;\n"                        \
    "  add.u64 %rb, %ra, %rstep; add.u32 %t1, %t0, %ws; shl.b32 %t0, %S, 2; add.u32 %p, %p, %t0; bra L_P3;\n" \
    "L_P3T:\n"                                                                                     \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P3E;\n"                                                \
    "  ld.global.f32 %v0, [%rb]; ld.shared.f32 %w0, [%t1]; fma.rn.f32 %acc, %v0, %w0, %acc;\n"     \
    "  add.u64 %rb, %rb, %rstep; add.u32 %t1, %t1, %ws; add.u32 %p, %p, %S; bra L_P3T;\n"          \
    "L_P3E:\n"                                                                                     \
    "  mov.u32 %sa, sm_part; shl.b32 %t0, %t, 2; add.u32 %t0, %sa, %t0; st.shared.f32 [%t0], %acc;\n" \
    "  bar.sync 0;\n"                                                                              \
    "  setp.ne.u32 %p0, %s, 0; @%p0 bra L_END;\n"                                                  \
    "  mov.f32 %acc, 0f00000000; mov.u32 %p, 0; shl.b32 %t0, %d, 2; add.u32 %t1, %sa, %t0; shl.b32 %ws, %D, 2;\n" \
    "L_P4:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %S; @%p0 bra L_P4E;\n"                                                 \
    "  ld.shared.f32 %x, [%t1]; add.f32 %acc, %acc, %x; add.u32 %t1, %t1, %ws; add.u32 %p, %p, 1; bra L_P4;\n" \
    "L_P4E:\n"                                                                                     \
    "  div.rn.f32 %acc, %acc, %L;\n"                                                               \
    "  mad.lo.u32 %t0, %row, %D, %d;\n"                                                            \
    STORE                                                                                          \
    "L_END: ret;\n"                                                                                \
    "}\n"
    RT_PA_REDUCE_PTX("alien_paged_attn_reduce_f32",
        "  mul.wide.u32 %ra, %t0, 4; add.u64 %ra, %rdo, %ra; st.global.f32 [%ra], %acc;\n")
    RT_PA_REDUCE_PTX("alien_paged_attn_reduce_bf16",
        "  mul.wide.u32 %ra, %t0, 2; add.u64 %ra, %rdo, %ra; cvt.rn.bf16.f32 %hs, %acc; st.global.b16 [%ra], %hs;\n")
    ;
#undef RT_PA_REDUCE_PTX

/* ---------------------------------------------------------------------------
 * PTX text builder
 * ------------------------------------------------------------------------- */
typedef struct {
    char *p;
    size_t n;
    size_t cap;
    bool oom;
} RtPaBuf;

static void rt_pa_emit(RtPaBuf *b, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
static void rt_pa_emit(RtPaBuf *b, const char *fmt, ...) {
    if (b->oom) return;
    for (;;) {
        size_t avail = b->cap - b->n;
        va_list ap;
        va_start(ap, fmt);
        int k = vsnprintf(b->p ? b->p + b->n : NULL, b->p ? avail : 0, fmt, ap);
        va_end(ap);
        if (k < 0) { b->oom = true; return; }
        if (b->p && (size_t)k < avail) { b->n += (size_t)k; return; }
        size_t ncap = b->cap ? b->cap * 2u : (size_t)65536;
        while (ncap < b->n + (size_t)k + 1u) ncap *= 2u;
        char *np = (char *)realloc(b->p, ncap);
        if (!np) { b->oom = true; return; }
        b->p = np;
        b->cap = ncap;
    }
}

/* Emits a register list "{%pfx<a>, %pfx<a+1>, ...}" of n consecutive names. */
static void rt_pa_emit_vec(RtPaBuf *b, const char *pfx, int first, int n) {
    rt_pa_emit(b, "{");
    for (int i = 0; i < n; ++i) rt_pa_emit(b, "%s%%%s%d", i ? ", " : "", pfx, first + i);
    rt_pa_emit(b, "}");
}

static int rt_pa_log2i(int x) {
    if (x <= 1) return 0;
    int l = 0;
    while (l < 30 && (1u << l) < (unsigned)x) ++l;
    return l;
}

/* Variant index: dt (0=f32,1=bf16) x D (64,128) x GC (1,2,4,8). */
static int rt_pa_variant_idx(int bf16, int D, int GC) {
    return ((bf16 ? 2 : 0) + (D == 128 ? 1 : 0)) * 4 + rt_pa_log2i(GC);
}

static void rt_pa_kernel_name(char *out, size_t sz, int bf16, int D, int GC) {
    if (bf16 && GC == 8) snprintf(out, sz, "alien_paged_attn_decode_bf16_mma_d%d", D);
    else snprintf(out, sz, "alien_paged_attn_decode_%s_d%d_g%d", bf16 ? "bf16" : "f32", D, GC);
}

/* Cross-warp merge of per-warp (m, l, acc[GC][D]) staged in sm_m / sm_l / sm_acc, then either the
 * final normalized output (single valid partition) or the split-KV partial (acc, m, l) store.
 * Shared by both decode generators; relies on their common register names. */
static void rt_pa_emit_merge(RtPaBuf *b, int bf16, int D, int GC) {
    const int ES = bf16 ? 2 : 4;
    const int LD = rt_pa_log2i(D);
    const int E = GC * D;
    const int NK = (E + RT_PA_THREADS - 1) / RT_PA_THREADS;
    /* Branch-free: every output's merge lives in one basic block (smem reads use a clamped head,
     * only the global stores are predicated) so ptxas can overlap the NK latency chains. */
    rt_pa_emit(b, "  setp.eq.u32 %%p3, %%vp, 1;\n");
    for (int k = 0; k < NK; ++k) {
        rt_pa_emit(b,
            "  add.u32 %%e, %%tx, %d; shr.u32 %%g, %%e, %d; and.b32 %%d, %%e, %d;\n"
            "  setp.lt.u32 %%pg, %%g, %%ngv; setp.lt.u32 %%p2, %%e, %d; and.pred %%pg, %%pg, %%p2;\n"
            "  min.u32 %%g, %%g, %d; mad.lo.u32 %%e, %%g, %d, %%d;\n"
            "  mov.u32 %%sa, sm_m; mad.lo.u32 %%t0, %%g, 4, %%sa; mov.u32 %%sa, sm_l; mad.lo.u32 %%t1, %%g, 4, %%sa;\n"
            "  mov.u32 %%sa, sm_acc; mad.lo.u32 %%sa, %%e, 4, %%sa;\n"
            "  mov.f32 %%M, 0fFF800000; mov.f32 %%L, 0f00000000; mov.f32 %%A, 0f00000000;\n",
            k * RT_PA_THREADS, LD, D - 1, E, GC - 1, D);
        for (int ww = 0; ww < RT_PA_NW; ++ww) {
            rt_pa_emit(b, "  ld.shared.f32 %%mw, [%%t0+%d]; max.NaN.f32 %%M, %%M, %%mw;\n", ww * GC * 4);
        }
        rt_pa_emit(b, "  setp.eq.f32 %%p5, %%M, 0fFF800000;\n");
        for (int ww = 0; ww < RT_PA_NW; ++ww) {
            rt_pa_emit(b,
                "  ld.shared.f32 %%mw, [%%t0+%d]; ld.shared.f32 %%lw, [%%t1+%d]; ld.shared.f32 %%aw, [%%sa+%d];\n"
                "  sub.f32 %%tf, %%mw, %%M; ex2.approx.ftz.f32 %%wg, %%tf;\n"
                "  @%%p5 mov.f32 %%wg, 0f00000000;\n"
                "  fma.rn.f32 %%L, %%lw, %%wg, %%L; fma.rn.f32 %%A, %%aw, %%wg, %%A;\n",
                ww * GC * 4, ww * GC * 4, ww * GC * D * 4);
        }
        /* single valid partition: normalized output; otherwise split-KV partial (acc, m, l) */
        rt_pa_emit(b,
            "  and.pred %%p4, %%pg, %%p3; setp.eq.f32 %%p5, %%L, 0f00000000;\n"
            "  @%%p5 mov.f32 %%tf, 0f00000000; @!%%p5 div.rn.f32 %%tf, %%A, %%L;\n"
            "  add.u32 %%t0, %%row, %%g; mad.lo.u32 %%t1, %%t0, %d, %%d; mul.wide.u32 %%rdt, %%t1, %d; add.u64 %%rdt, %%rdout, %%rdt;\n",
            D, ES);
        if (bf16) rt_pa_emit(b, "  cvt.rn.bf16.f32 %%hs, %%tf; @%%p4 st.global.b16 [%%rdt], %%hs;\n");
        else rt_pa_emit(b, "  @%%p4 st.global.f32 [%%rdt], %%tf;\n");
        rt_pa_emit(b,
            "  not.pred %%p5, %%p3; and.pred %%p4, %%pg, %%p5;\n"
            "  mad.lo.u32 %%t0, %%t0, %%np, %%pidx; mul.wide.u32 %%rdt, %%t0, 4;\n"
            "  setp.eq.u32 %%p5, %%d, 0; and.pred %%p5, %%p5, %%p4;\n"
            "  add.u64 %%rdt2, %%rdmp, %%rdt; @%%p5 st.global.f32 [%%rdt2], %%M;\n"
            "  add.u64 %%rdt2, %%rdlp, %%rdt; @%%p5 st.global.f32 [%%rdt2], %%L;\n"
            "  mad.lo.u32 %%t0, %%t0, %d, %%d; mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdtmp, %%rdt;\n"
            "  @%%p4 st.global.f32 [%%rdt], %%A;\n", D);
    }
}

/* Dead-CTA path: partition 0 of an empty sequence (ctx == 0) writes zeros for its heads. */
static void rt_pa_emit_zero_out(RtPaBuf *b, int bf16, int D, int GC) {
    const int ES = bf16 ? 2 : 4;
    const int LD = rt_pa_log2i(D);
    const int E = GC * D;
    const int NK = (E + RT_PA_THREADS - 1) / RT_PA_THREADS;
    for (int k = 0; k < NK; ++k) {
        rt_pa_emit(b,
            "  add.u32 %%e, %%tx, %d; shr.u32 %%g, %%e, %d; and.b32 %%d, %%e, %d;\n"
            "  setp.lt.u32 %%pg, %%g, %%ngv; setp.lt.u32 %%p2, %%e, %d; and.pred %%pg, %%pg, %%p2;\n"
            "  add.u32 %%t0, %%row, %%g; mad.lo.u32 %%t0, %%t0, %d, %%d; mul.wide.u32 %%rdt, %%t0, %d; add.u64 %%rdt, %%rdout, %%rdt;\n",
            k * RT_PA_THREADS, LD, D - 1, E, D, ES);
        if (bf16) rt_pa_emit(b, "  mov.b16 %%hs, 0; @%%pg st.global.b16 [%%rdt], %%hs;\n");
        else rt_pa_emit(b, "  @%%pg st.global.f32 [%%rdt], 0f00000000;\n");
    }
}

/* ---------------------------------------------------------------------------
 * Generated decode kernel.
 *
 * Lane mapping inside a warp: c = lane & 15 (D-chunk owner), h = lane >> 4
 * (token parity). For token pair i (0..7) the half-warp h reads row 2i+h of
 * the 16-token block. Lane c owns elements d = v*16*VE + c*VE + u
 * (v < NV, u < VE), so every vector load instruction of a half-warp covers a
 * contiguous 16*VE*ES-byte span.
 *
 * Partial dots s[g*8+i] (g < GC heads, i < 8 token pairs) are reduced over
 * the 16 lanes of each half by recursive halving: after the steps
 * xor 8/4/2/1 lane c holds F = GC/2 complete scores with flat indices
 * j = F*c + f (GC=1: one score j = c>>1, duplicated on lanes c, c^1).
 * Score j belongs to head g = j>>3 and token 2*(j&7)+h.
 * ------------------------------------------------------------------------- */
/* The planner selects this generator for f32 only (bf16 uses rt_pa_gen_decode_mma_ptx); its bf16
 * mode is kept as a CUDA-core reference implementation for offline PTX inspection. */
static bool rt_pa_gen_decode_ptx(RtPaBuf *b, int bf16, int D, int GC, bool with_header) {
    if (!(D == 64 || D == 128) || !(GC == 1 || GC == 2 || GC == 4 || GC == 8) || (D == 128 && GC > 4)) return false;
    const int ES = bf16 ? 2 : 4;
    const int VE = bf16 ? (D == 128 ? 8 : 4) : 4;    /* elements per vector load */
    const int NV = D / (16 * VE);                      /* vector loads per row per lane */
    const int CH = NV * VE;                            /* elements per lane per row (= D/16) */
    const int RV = VE * ES / 4;                        /* b32 regs per vector load */
    const int RW = NV * RV;                            /* b32 regs per row per lane */
    const int NS = 8 * GC;                             /* partial scores per lane */
    const int F = (GC >= 2) ? GC / 2 : 1;              /* complete scores per lane */
    const int GRP = 16 / GC;                           /* lanes per head per half */
    const int ALW = (GC < 4 ? 4 : GC);                 /* alpha slots per warp (16B aligned) */
    /* f32 D=128 holds K and V (64 regs each) only one at a time; others prefetch V with K */
    const bool v_early = !(bf16 == 0 && D == 128);
    const char *vld = (RV == 4) ? "v4" : "v2";
    const char *rt = bf16 ? "b32" : "f32";
    char name[96];
    rt_pa_kernel_name(name, sizeof(name), bf16, D, GC);

    if (with_header) rt_pa_emit(b, ".version 7.0\n.target sm_80\n.address_size 64\n\n");
    rt_pa_emit(b,
        ".visible .entry %s(\n"
        "  .param .u64 p_out, .param .u64 p_q, .param .u64 p_kc, .param .u64 p_vc,\n"
        "  .param .u64 p_bt, .param .u64 p_cl, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp,\n"
        "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_g, .param .u32 p_nc,\n"
        "  .param .u32 p_mbps, .param .u32 p_nblocks, .param .u32 p_pb, .param .u32 p_np,\n"
        "  .param .f32 p_sl2\n"
        ")\n.maxntid %d, 1, 1\n.minnctapersm 2\n{\n", name, RT_PA_THREADS);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_ps[%d];\n", RT_PA_NW * 16 * GC * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_al[%d];\n", RT_PA_NW * ALW * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_acc[%d];\n", RT_PA_NW * GC * D * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_m[%d];\n", RT_PA_NW * GC * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_l[%d];\n", RT_PA_NW * GC * 4);
    rt_pa_emit(b, "  .reg .pred %%p<8>, %%pb8, %%pb4, %%pb2, %%pb1, %%plead, %%pwr, %%ph0, %%pg, %%pv<8>;\n");
    rt_pa_emit(b, "  .reg .u32 %%tx, %%lane, %%w, %%c, %%h, %%pidx, %%y, %%b, %%kvh, %%nc, %%ctx, %%nblk, %%bb, %%be, %%vp;\n"
                  "  .reg .u32 %%hq0, %%ngv, %%blk, %%phys, %%rem, %%t0, %%t1, %%t2, %%hqn, %%hkv, %%G, %%ncr, %%mbps;\n"
                  "  .reg .u32 %%nbm1, %%pb, %%np, %%tk0, %%smps, %%smal, %%pswr, %%psrd, %%alwr, %%accwr, %%mwr;\n"
                  "  .reg .u32 %%e, %%g, %%d, %%sa, %%j0, %%gown, %%i0, %%row;\n");
    rt_pa_emit(b, "  .reg .u64 %%rdout, %%rdq, %%rdkc, %%rdvc, %%rdbt, %%rdcl, %%rdtmp, %%rdmp, %%rdlp;\n"
                  "  .reg .u64 %%rdt, %%rdt2, %%rdkb, %%rdvb, %%rdlane, %%rdqrow;\n");
    rt_pa_emit(b, "  .reg .f32 %%q<%d>, %%a<%d>, %%s<%d>, %%pp<%d>, %%al<%d>, %%pf<%d>;\n", GC * CH, GC * CH, NS, GC, GC, F);
    rt_pa_emit(b, "  .reg .f32 %%mrun, %%lrun, %%mnew, %%mx, %%alpha, %%tf, %%snd, %%kp, %%rcv, %%sl2, %%M, %%L, %%A, %%wg, %%mw, %%lw, %%aw;\n");
    rt_pa_emit(b, "  .reg .%s %%kr<%d>, %%vr<%d>;\n", rt, 8 * RW, 8 * RW);
    if (bf16) rt_pa_emit(b, "  .reg .f32 %%kf<%d>, %%vf<%d>;\n  .reg .b32 %%qr<%d>;\n  .reg .b16 %%hs;\n", CH, CH, GC * RW);
    rt_pa_emit(b, "  .reg .u32 %%physn, %%blkn, %%mbm1;\n");

    /* ---- prologue ---- */
    rt_pa_emit(b,
        "  ld.param.u64 %%rdout, [p_out]; ld.param.u64 %%rdq, [p_q]; ld.param.u64 %%rdkc, [p_kc];\n"
        "  ld.param.u64 %%rdvc, [p_vc]; ld.param.u64 %%rdbt, [p_bt]; ld.param.u64 %%rdcl, [p_cl];\n"
        "  ld.param.u64 %%rdtmp, [p_tmp]; ld.param.u64 %%rdmp, [p_mp]; ld.param.u64 %%rdlp, [p_lp];\n"
        "  ld.param.u32 %%hqn, [p_hq]; ld.param.u32 %%hkv, [p_hkv]; ld.param.u32 %%G, [p_g];\n"
        "  ld.param.u32 %%ncr, [p_nc]; ld.param.u32 %%mbps, [p_mbps]; ld.param.u32 %%nbm1, [p_nblocks];\n"
        "  ld.param.u32 %%pb, [p_pb]; ld.param.u32 %%np, [p_np]; ld.param.f32 %%sl2, [p_sl2];\n"
        "  sub.u32 %%nbm1, %%nbm1, 1;\n"
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  and.b32 %%c, %%lane, 15; shr.u32 %%h, %%lane, 4;\n"
        "  mov.u32 %%pidx, %%ctaid.x; mov.u32 %%y, %%ctaid.y; mov.u32 %%b, %%ctaid.z;\n"
        "  div.u32 %%kvh, %%y, %%ncr; mul.lo.u32 %%t0, %%kvh, %%ncr; sub.u32 %%nc, %%y, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%b, 4; add.u64 %%rdt, %%rdcl, %%rdt; ld.global.nc.s32 %%ctx, [%%rdt];\n"
        "  mul.lo.u32 %%bb, %%pidx, %%pb; sub.u32 %%mbm1, %%mbps, 1;\n"
        /* speculative prefetch of this warp's first block-table entry (clamped in-bounds) */
        "  add.u32 %%blk, %%bb, %%w; min.u32 %%t0, %%blk, %%mbm1; mad.lo.u32 %%t0, %%b, %%mbps, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; ld.global.nc.s32 %%physn, [%%rdt];\n"
        "  mul.lo.u32 %%hq0, %%kvh, %%G; mul.lo.u32 %%t0, %%nc, %d; add.u32 %%hq0, %%hq0, %%t0;\n"
        "  sub.u32 %%ngv, %%G, %%t0; min.u32 %%ngv, %%ngv, %d;\n"
        "  mad.lo.u32 %%row, %%b, %%hqn, %%hq0;\n", GC, GC);
    /* ---- issue all q loads now (raw registers), convert + pre-scale after the liveness check ---- */
    rt_pa_emit(b,
        "  mul.wide.u32 %%rdqrow, %%row, %d; add.u64 %%rdqrow, %%rdq, %%rdqrow;\n"
        "  mul.wide.u32 %%rdt, %%c, %d; add.u64 %%rdqrow, %%rdqrow, %%rdt;\n", D * ES, VE * ES);
    for (int g = 0; g < GC; ++g) {
        rt_pa_emit(b, "  setp.gt.u32 %%pg, %%ngv, %d;\n", g);
        for (int v = 0; v < NV; ++v) {
            int off = g * D * ES + v * 16 * VE * ES;
            if (!bf16) {
                for (int u = 0; u < VE; ++u) rt_pa_emit(b, "  mov.f32 %%q%d, 0f00000000;\n", g * CH + v * VE + u);
                rt_pa_emit(b, "  @%%pg ld.global.nc.v4.f32 ");
                rt_pa_emit_vec(b, "q", g * CH + v * VE, 4);
                rt_pa_emit(b, ", [%%rdqrow+%d];\n", off);
            } else {
                int r0 = g * RW + v * RV;
                for (int r = 0; r < RV; ++r) rt_pa_emit(b, "  mov.b32 %%qr%d, 0;\n", r0 + r);
                rt_pa_emit(b, "  @%%pg ld.global.nc.%s.b32 ", vld);
                rt_pa_emit_vec(b, "qr", r0, RV);
                rt_pa_emit(b, ", [%%rdqrow+%d];\n", off);
            }
        }
    }
    rt_pa_emit(b,
        "  max.s32 %%ctx, %%ctx, 0; shl.b32 %%t0, %%mbps, 4; min.s32 %%ctx, %%ctx, %%t0;\n"
        "  add.s32 %%nblk, %%ctx, 15; shr.s32 %%nblk, %%nblk, 4;\n"
        "  setp.lt.u32 %%p0, %%bb, %%nblk; @%%p0 bra L_LIVE;\n"
        /* Dead CTA. Partition 0 of an empty sequence (ctx == 0) writes zeros. */
        "  setp.ne.u32 %%p1, %%pidx, 0; @%%p1 bra L_EXIT;\n");
    rt_pa_emit_zero_out(b, bf16, D, GC);
    rt_pa_emit(b, "  bra L_EXIT;\nL_LIVE:\n"
                  "  add.u32 %%be, %%bb, %%pb; min.u32 %%be, %%be, %%nblk;\n"
                  "  add.u32 %%vp, %%nblk, %%pb; sub.u32 %%vp, %%vp, 1; div.u32 %%vp, %%vp, %%pb;\n");

    /* ---- per-lane constants ---- */
    rt_pa_emit(b,
        "  and.b32 %%t0, %%c, 8; setp.ne.u32 %%pb8, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 4; setp.ne.u32 %%pb4, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 2; setp.ne.u32 %%pb2, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 1; setp.ne.u32 %%pb1, %%t0, 0;\n");
    if (GC >= 2) rt_pa_emit(b, "  mul.lo.u32 %%j0, %%c, %d;\n", F);
    else rt_pa_emit(b, "  shr.u32 %%j0, %%c, 1;\n");
    rt_pa_emit(b,
        "  shr.u32 %%gown, %%j0, 3; and.b32 %%i0, %%j0, 7;\n"
        "  shl.b32 %%tk0, %%i0, 1; add.u32 %%tk0, %%tk0, %%h;\n"
        "  mov.u32 %%sa, sm_ps; mad.lo.u32 %%smps, %%w, %d, %%sa;\n"
        "  mov.u32 %%sa, sm_al; mad.lo.u32 %%smal, %%w, %d, %%sa;\n"
        "  mad.lo.u32 %%t0, %%tk0, %d, %%gown; shl.b32 %%t0, %%t0, 2; add.u32 %%pswr, %%smps, %%t0;\n"
        "  mul.lo.u32 %%t0, %%h, %d; add.u32 %%psrd, %%smps, %%t0;\n"
        "  shl.b32 %%t0, %%gown, 2; add.u32 %%alwr, %%smal, %%t0;\n"
        "  and.b32 %%t0, %%c, %d; setp.eq.u32 %%plead, %%t0, 0; setp.eq.u32 %%ph0, %%h, 0; and.pred %%plead, %%plead, %%ph0;\n",
        16 * GC * 4, ALW * 4, GC, GC * 4, GRP - 1);
    if (GC >= 2) rt_pa_emit(b, "  setp.eq.u32 %%pwr, %%h, %%h;\n");
    else rt_pa_emit(b, "  not.pred %%pwr, %%pb1;\n");
    rt_pa_emit(b,
        "  mul.wide.u32 %%rdlane, %%c, %d; mul.wide.u32 %%rdt, %%h, %d; add.u64 %%rdlane, %%rdlane, %%rdt;\n",
        VE * ES, D * ES);

    /* ---- convert (bf16) + pre-scale q by scale * log2(e) ---- */
    if (bf16) {
        for (int g = 0; g < GC; ++g) {
            for (int r = 0; r < RW; ++r) {
                int e0 = g * CH + 2 * r;
                rt_pa_emit(b, "  shl.b32 %%q%d, %%qr%d, 16; and.b32 %%q%d, %%qr%d, 0xFFFF0000;\n",
                           e0, g * RW + r, e0 + 1, g * RW + r);
            }
        }
    }
    for (int i = 0; i < GC * CH; ++i) rt_pa_emit(b, "  mul.f32 %%q%d, %%q%d, %%sl2;\n", i, i);

    /* ---- init online-softmax state ---- */
    rt_pa_emit(b, "  mov.f32 %%mrun, 0fFF800000; mov.f32 %%lrun, 0f00000000;\n");
    for (int i = 0; i < GC * CH; ++i) rt_pa_emit(b, "  mov.f32 %%a%d, 0f00000000;\n", i);

    /* ---- block loop: warp w handles blocks bb+w, bb+w+NW, ... ---- */
    rt_pa_emit(b,
        "L_BLK:\n"
        "  setp.ge.u32 %%p0, %%blk, %%be; @%%p0 bra L_BLK_END;\n"
        "  max.s32 %%phys, %%physn, 0; min.s32 %%phys, %%phys, %%nbm1;\n"   /* memory-safe clamp */
        "  mad.lo.u32 %%t0, %%phys, %%hkv, %%kvh; mul.wide.u32 %%rdt, %%t0, %d;\n"
        "  add.u64 %%rdkb, %%rdkc, %%rdt; add.u64 %%rdkb, %%rdkb, %%rdlane;\n"
        "  add.u64 %%rdvb, %%rdvc, %%rdt; add.u64 %%rdvb, %%rdvb, %%rdlane;\n"
        "  shl.b32 %%t0, %%blk, 4; sub.s32 %%rem, %%ctx, %%t0;\n", RT_PA_BLOCK * D * ES);
    for (int i = 0; i < 8; ++i) {
        rt_pa_emit(b, "  add.u32 %%t1, %%h, %d; setp.lt.s32 %%pv%d, %%t1, %%rem;\n", 2 * i, i);
    }
    /* K loads (unpredicated: rows past ctx are inside the allocated block and masked later) */
    for (int i = 0; i < 8; ++i) {
        for (int v = 0; v < NV; ++v) {
            rt_pa_emit(b, "  ld.global.nc.%s.%s ", vld, rt);
            rt_pa_emit_vec(b, "kr", i * RW + v * RV, RV);
            rt_pa_emit(b, ", [%%rdkb+%d];\n", (2 * i) * D * ES + v * 16 * VE * ES);
        }
    }
    /* V loads: zero-filled and predicated so masked rows contribute exactly 0 (never NaN) */
#define RT_PA_EMIT_VLOADS()                                                                      \
    for (int i = 0; i < 8; ++i) {                                                                \
        for (int r = 0; r < RW; ++r) rt_pa_emit(b, "  mov.b32 %%vr%d, 0;\n", i * RW + r);       \
        for (int v = 0; v < NV; ++v) {                                                           \
            rt_pa_emit(b, "  @%%pv%d ld.global.nc.%s.%s ", i, vld, rt);                          \
            rt_pa_emit_vec(b, "vr", i * RW + v * RV, RV);                                        \
            rt_pa_emit(b, ", [%%rdvb+%d];\n", (2 * i) * D * ES + v * 16 * VE * ES);              \
        }                                                                                        \
    }
    if (v_early) { RT_PA_EMIT_VLOADS(); }
    /* one-ahead block-table prefetch for the next iteration */
    rt_pa_emit(b,
        "  add.u32 %%blkn, %%blk, %d; min.u32 %%t0, %%blkn, %%mbm1; mad.lo.u32 %%t0, %%b, %%mbps, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; ld.global.nc.s32 %%physn, [%%rdt];\n", RT_PA_NW);
    /* QK^T partials */
    for (int i = 0; i < 8; ++i) {
        char kname[16];
        if (bf16) {
            for (int r = 0; r < RW; ++r) {
                rt_pa_emit(b, "  shl.b32 %%kf%d, %%kr%d, 16; and.b32 %%kf%d, %%kr%d, 0xFFFF0000;\n",
                           2 * r, i * RW + r, 2 * r + 1, i * RW + r);
            }
        }
        for (int g = 0; g < GC; ++g) {
            for (int e = 0; e < CH; ++e) {
                if (bf16) snprintf(kname, sizeof(kname), "%%kf%d", e);
                else snprintf(kname, sizeof(kname), "%%kr%d", i * RW + e);
                if (e == 0) rt_pa_emit(b, "  mul.f32 %%s%d, %%q%d, %s;\n", g * 8 + i, g * CH + e, kname);
                else rt_pa_emit(b, "  fma.rn.f32 %%s%d, %%q%d, %s, %%s%d;\n", g * 8 + i, g * CH + e, kname, g * 8 + i);
            }
        }
    }
    if (!v_early) { RT_PA_EMIT_VLOADS(); }
#undef RT_PA_EMIT_VLOADS
    /* transposing recursive-halving reduction over the 16 lanes of each half-warp */
    {
        int cnt = NS;
        const int masks[4] = { 8, 4, 2, 1 };
        const char *bits[4] = { "%pb8", "%pb4", "%pb2", "%pb1" };
        for (int st = 0; st < 4 && cnt >= 2; ++st) {
            int half = cnt / 2;
            for (int idx = 0; idx < half; ++idx) {
                rt_pa_emit(b,
                    "  selp.f32 %%snd, %%s%d, %%s%d, %s; selp.f32 %%kp, %%s%d, %%s%d, %s;\n"
                    "  shfl.sync.bfly.b32 %%rcv, %%snd, %d, 31, -1; add.f32 %%s%d, %%kp, %%rcv;\n",
                    idx, idx + half, bits[st], idx + half, idx, bits[st], masks[st], idx);
            }
            cnt = half;
            if (cnt == 1 && st < 3) {
                /* GC=1: finish the remaining lane bits with a plain butterfly sum */
                for (int s2 = st + 1; s2 < 4; ++s2) {
                    rt_pa_emit(b, "  shfl.sync.bfly.b32 %%rcv, %%s0, %d, 31, -1; add.f32 %%s0, %%s0, %%rcv;\n", masks[s2]);
                }
                break;
            }
        }
    }
    /* mask + block max over the lanes owning the same head */
    for (int f = 0; f < F; ++f) {
        rt_pa_emit(b, "  add.u32 %%t1, %%tk0, %d; setp.lt.s32 %%p1, %%t1, %%rem; selp.f32 %%s%d, %%s%d, 0fFF800000, %%p1;\n",
                   2 * f, f, f);
    }
    rt_pa_emit(b, "  mov.f32 %%mx, %%s0;\n");
    for (int f = 1; f < F; ++f) rt_pa_emit(b, "  max.f32 %%mx, %%mx, %%s%d;\n", f);
    for (int m = (GC == 1 ? 2 : 1); m < GRP; m <<= 1) {
        rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%mx, %d, 31, -1; max.f32 %%mx, %%mx, %%tf;\n", m);
    }
    rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%mx, 16, 31, -1; max.f32 %%mx, %%mx, %%tf;\n");
    rt_pa_emit(b,
        "  max.f32 %%mnew, %%mrun, %%mx;\n"
        "  sub.f32 %%tf, %%mrun, %%mnew; ex2.approx.ftz.f32 %%alpha, %%tf;\n"
        "  mul.f32 %%lrun, %%lrun, %%alpha; mov.f32 %%mrun, %%mnew;\n");
    for (int f = 0; f < F; ++f) {
        rt_pa_emit(b, "  sub.f32 %%tf, %%s%d, %%mnew; ex2.approx.ftz.f32 %%pf%d, %%tf; add.f32 %%lrun, %%lrun, %%pf%d;\n", f, f, f);
    }
    /* publish p and alpha through warp-private shared memory */
    rt_pa_emit(b, "  bar.warp.sync -1;\n");
    for (int f = 0; f < F; ++f) rt_pa_emit(b, "  @%%pwr st.shared.f32 [%%pswr+%d], %%pf%d;\n", f * 8 * GC, f);
    rt_pa_emit(b, "  @%%plead st.shared.f32 [%%alwr], %%alpha;\n  bar.warp.sync -1;\n");
    if (GC >= 4) {
        for (int k = 0; k < GC / 4; ++k) {
            rt_pa_emit(b, "  ld.shared.v4.f32 ");
            rt_pa_emit_vec(b, "al", 4 * k, 4);
            rt_pa_emit(b, ", [%%smal+%d];\n", 16 * k);
        }
    } else if (GC == 2) {
        rt_pa_emit(b, "  ld.shared.v2.f32 {%%al0, %%al1}, [%%smal];\n");
    } else {
        rt_pa_emit(b, "  ld.shared.f32 %%al0, [%%smal];\n");
    }
    for (int g = 0; g < GC; ++g)
        for (int e = 0; e < CH; ++e) rt_pa_emit(b, "  mul.f32 %%a%d, %%a%d, %%al%d;\n", g * CH + e, g * CH + e, g);
    /* P @ V */
    for (int i = 0; i < 8; ++i) {
        int poff = i * 2 * GC * 4;
        if (GC >= 4) {
            for (int k = 0; k < GC / 4; ++k) {
                rt_pa_emit(b, "  ld.shared.v4.f32 ");
                rt_pa_emit_vec(b, "pp", 4 * k, 4);
                rt_pa_emit(b, ", [%%psrd+%d];\n", poff + 16 * k);
            }
        } else if (GC == 2) {
            rt_pa_emit(b, "  ld.shared.v2.f32 {%%pp0, %%pp1}, [%%psrd+%d];\n", poff);
        } else {
            rt_pa_emit(b, "  ld.shared.f32 %%pp0, [%%psrd+%d];\n", poff);
        }
        char vname[16];
        if (bf16) {
            for (int r = 0; r < RW; ++r) {
                rt_pa_emit(b, "  shl.b32 %%vf%d, %%vr%d, 16; and.b32 %%vf%d, %%vr%d, 0xFFFF0000;\n",
                           2 * r, i * RW + r, 2 * r + 1, i * RW + r);
            }
        }
        for (int g = 0; g < GC; ++g) {
            for (int e = 0; e < CH; ++e) {
                if (bf16) snprintf(vname, sizeof(vname), "%%vf%d", e);
                else snprintf(vname, sizeof(vname), "%%vr%d", i * RW + e);
                rt_pa_emit(b, "  fma.rn.f32 %%a%d, %%pp%d, %s, %%a%d;\n", g * CH + e, g, vname, g * CH + e);
            }
        }
    }
    rt_pa_emit(b, "  mov.u32 %%blk, %%blkn; bra L_BLK;\nL_BLK_END:\n");

    /* ---- per-warp finalize: l over head-group lanes, acc over the two halves ---- */
    for (int m = (GC == 1 ? 2 : 1); m < GRP; m <<= 1) {
        rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%lrun, %d, 31, -1; add.f32 %%lrun, %%lrun, %%tf;\n", m);
    }
    rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%lrun, 16, 31, -1; add.f32 %%lrun, %%lrun, %%tf;\n");
    for (int i = 0; i < GC * CH; ++i) {
        rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%a%d, 16, 31, -1; add.f32 %%a%d, %%a%d, %%tf;\n", i, i, i);
    }
    rt_pa_emit(b,
        "  mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%w, %d; mad.lo.u32 %%t0, %%c, %d, %%t0; shl.b32 %%t0, %%t0, 2; add.u32 %%accwr, %%sa, %%t0;\n",
        GC * D, VE);
    for (int g = 0; g < GC; ++g) {
        for (int v = 0; v < NV; ++v) {
            for (int sub = 0; sub < VE / 4; ++sub) {
                rt_pa_emit(b, "  @%%ph0 st.shared.v4.f32 [%%accwr+%d], ", (g * D + v * 16 * VE + sub * 4) * 4);
                rt_pa_emit_vec(b, "a", g * CH + v * VE + sub * 4, 4);
                rt_pa_emit(b, ";\n");
            }
        }
    }
    rt_pa_emit(b,
        "  mad.lo.u32 %%t0, %%w, %d, %%gown; shl.b32 %%t0, %%t0, 2;\n"
        "  mov.u32 %%sa, sm_m; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.f32 [%%mwr], %%mrun;\n"
        "  mov.u32 %%sa, sm_l; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.f32 [%%mwr], %%lrun;\n"
        "  bar.sync 0;\n", GC);

    rt_pa_emit_merge(b, bf16, D, GC);
    rt_pa_emit(b, "L_EXIT:\n  ret;\n}\n");
    return !b->oom;
}

/* Issues the K/V loads of block %<blkreg> into register set S for the tensor-core kernel, records
 * rem<S> = ctx - blk*16, and prefetches the next block-table entry into %physn.
 * Consumes %physn (= block_tables[b, blkreg], loaded one step ahead). */
static void rt_pa_mma_emit_load(RtPaBuf *b, int D, char S, const char *blkreg, int uid) {
    const int NQV = D / 32, NVV = D / 64;
    const char *vn[4] = { "va", "vb", "vc", "vd" };
    const int vrow[4] = { 0, 1, 8, 9 };
    rt_pa_emit(b,
        "  max.s32 %%phys, %%physn, 0; min.s32 %%phys, %%phys, %%nbm1;\n"   /* memory-safe clamp */
        "  mad.lo.u32 %%t0, %%phys, %%hkv, %%kvh; mul.wide.u32 %%rdt, %%t0, %d;\n"
        "  add.u64 %%rdk, %%rdkc, %%rdt; add.u64 %%rdk, %%rdk, %%rdlk;\n"
        "  add.u64 %%rdv, %%rdvc, %%rdt; add.u64 %%rdv, %%rdv, %%rdlv;\n"
        "  shl.b32 %%t0, %%%s, 4; sub.s32 %%rem%c, %%ctx, %%t0;\n", RT_PA_BLOCK * D * 2, blkreg, S);
    for (int v = 0; v < NQV; ++v) {
        rt_pa_emit(b, "  ld.global.nc.v4.b32 {%%ka%c%d, %%ka%c%d, %%ka%c%d, %%ka%c%d}, [%%rdk+%d];\n",
                   S, v * 4, S, v * 4 + 1, S, v * 4 + 2, S, v * 4 + 3, v * 64);
        rt_pa_emit(b, "  ld.global.nc.v4.b32 {%%kb%c%d, %%kb%c%d, %%kb%c%d, %%kb%c%d}, [%%rdk+%d];\n",
                   S, v * 4, S, v * 4 + 1, S, v * 4 + 2, S, v * 4 + 3, 8 * D * 2 + v * 64);
    }
    /* V rows 2tig, 2tig+1, 2tig+8, 2tig+9: unpredicated for full blocks; zero-filled + predicated for
     * the partial tail block so masked rows are exactly 0 (P = 0 must never meet NaN garbage). */
    rt_pa_emit(b, "  setp.ge.s32 %%p1, %%rem%c, 16; @!%%p1 bra L_VPART%d;\n", S, uid);
    for (int r = 0; r < 4; ++r) {
        for (int v = 0; v < NVV; ++v) {
            rt_pa_emit(b, "  ld.global.nc.v4.b32 {%%%s%c%d, %%%s%c%d, %%%s%c%d, %%%s%c%d}, [%%rdv+%d];\n",
                       vn[r], S, v * 4, vn[r], S, v * 4 + 1, vn[r], S, v * 4 + 2, vn[r], S, v * 4 + 3,
                       vrow[r] * D * 2 + v * 128);
        }
    }
    rt_pa_emit(b, "  bra L_VDONE%d;\nL_VPART%d:\n  shl.b32 %%t1, %%tig, 1;\n", uid, uid);
    for (int r = 0; r < 4; ++r) {
        rt_pa_emit(b, "  add.u32 %%t0, %%t1, %d; setp.lt.s32 %%pv%d, %%t0, %%rem%c;\n", vrow[r], r, S);
        for (int v = 0; v < NVV; ++v) {
            for (int k = 0; k < 4; ++k) rt_pa_emit(b, "  mov.b32 %%%s%c%d, 0;\n", vn[r], S, v * 4 + k);
            rt_pa_emit(b, "  @%%pv%d ld.global.nc.v4.b32 {%%%s%c%d, %%%s%c%d, %%%s%c%d, %%%s%c%d}, [%%rdv+%d];\n",
                       r, vn[r], S, v * 4, vn[r], S, v * 4 + 1, vn[r], S, v * 4 + 2, vn[r], S, v * 4 + 3,
                       vrow[r] * D * 2 + v * 128);
        }
    }
    rt_pa_emit(b,
        "L_VDONE%d:\n"
        "  add.u32 %%t1, %%%s, %d; min.u32 %%t0, %%t1, %%mbm1; mad.lo.u32 %%t0, %%b, %%mbps, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; ld.global.nc.s32 %%physn, [%%rdt];\n",
        uid, blkreg, RT_PA_NW);
}

/* QK^T MMA + online softmax + P staging + P.V MMAs for the block held in register set S. */
static void rt_pa_mma_emit_compute(RtPaBuf *b, int D, char S) {
    const int NMM = D / 16;
    const char *mma = "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32";
    /* two independent accumulator chains (even / odd k-chunks), summed afterwards */
    for (int i = 0; i < 8; ++i) rt_pa_emit(b, "  mov.f32 %%c%d, 0f00000000;\n", i);
    for (int j = 0; j < NMM; ++j) {
        int r = (j >> 1) * 4 + 2 * (j & 1);
        int c = (j & 1) * 4;
        rt_pa_emit(b, "  %s {%%c%d, %%c%d, %%c%d, %%c%d}, {%%ka%c%d, %%kb%c%d, %%ka%c%d, %%kb%c%d}, {%%qr%d, %%qr%d}, {%%c%d, %%c%d, %%c%d, %%c%d};\n",
                   mma, c, c + 1, c + 2, c + 3, S, r, S, r, S, r + 1, S, r + 1, r, r + 1, c, c + 1, c + 2, c + 3);
    }
    rt_pa_emit(b, "  add.f32 %%c0, %%c0, %%c4; add.f32 %%c1, %%c1, %%c5; add.f32 %%c2, %%c2, %%c6; add.f32 %%c3, %%c3, %%c7;\n");
    /* online softmax (base 2) for heads 2tig, 2tig+1 over tokens grp, grp+8 */
    rt_pa_emit(b,
        "  mul.f32 %%c0, %%c0, %%sl2; mul.f32 %%c1, %%c1, %%sl2; mul.f32 %%c2, %%c2, %%sl2; mul.f32 %%c3, %%c3, %%sl2;\n"
        "  setp.lt.s32 %%pk0, %%grp, %%rem%c; add.u32 %%t0, %%grp, 8; setp.lt.s32 %%pk1, %%t0, %%rem%c;\n"
        "  selp.f32 %%c0, %%c0, 0fFF800000, %%pk0; selp.f32 %%c1, %%c1, 0fFF800000, %%pk0;\n"
        "  selp.f32 %%c2, %%c2, 0fFF800000, %%pk1; selp.f32 %%c3, %%c3, 0fFF800000, %%pk1;\n"
        "  max.f32 %%mx0, %%c0, %%c2; max.f32 %%mx1, %%c1, %%c3;\n", S, S);
    for (int m = 4; m <= 16; m <<= 1) {
        rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%mx0, %d, 31, -1; max.f32 %%mx0, %%mx0, %%tf;\n"
                      "  shfl.sync.bfly.b32 %%tf, %%mx1, %d, 31, -1; max.f32 %%mx1, %%mx1, %%tf;\n", m, m);
    }
    rt_pa_emit(b,
        "  max.f32 %%mx0, %%mx0, %%m0; max.f32 %%mx1, %%mx1, %%m1;\n"
        "  sub.f32 %%tf, %%m0, %%mx0; ex2.approx.ftz.f32 %%al0, %%tf; mov.f32 %%m0, %%mx0;\n"
        "  sub.f32 %%tf, %%m1, %%mx1; ex2.approx.ftz.f32 %%al1, %%tf; mov.f32 %%m1, %%mx1;\n"
        "  sub.f32 %%tf, %%c0, %%m0; ex2.approx.ftz.f32 %%wp00, %%tf;\n"
        "  sub.f32 %%tf, %%c2, %%m0; ex2.approx.ftz.f32 %%wp10, %%tf;\n"
        "  sub.f32 %%tf, %%c1, %%m1; ex2.approx.ftz.f32 %%wp01, %%tf;\n"
        "  sub.f32 %%tf, %%c3, %%m1; ex2.approx.ftz.f32 %%wp11, %%tf;\n"
        "  mul.f32 %%l0, %%l0, %%al0; add.f32 %%l0, %%l0, %%wp00; add.f32 %%l0, %%l0, %%wp10;\n"
        "  mul.f32 %%l1, %%l1, %%al1; add.f32 %%l1, %%l1, %%wp01; add.f32 %%l1, %%l1, %%wp11;\n"
        "  bar.warp.sync -1;\n");
    /* P -> smem as bf16 hi + lo ([head][tok]); offsets: (grp,h0)=0, (grp+8,h0)=16, (grp,h1)=32, (grp+8,h1)=48 */
    {
        const char *pn[4] = { "wp00", "wp10", "wp01", "wp11" };
        const int po[4] = { 0, 16, 32, 48 };
        for (int k = 0; k < 4; ++k) {
            rt_pa_emit(b,
                "  cvt.rn.bf16.f32 %%hs, %%%s; st.shared.b16 [%%psw+%d], %%hs;\n"
                "  mov.b32 %%hf, {%%hz, %%hs}; sub.f32 %%lo, %%%s, %%hf; cvt.rn.bf16.f32 %%hs, %%lo; st.shared.b16 [%%psw+%d], %%hs;\n",
                pn[k], po[k], pn[k], po[k] + RT_PA_NW * 256);
        }
    }
    rt_pa_emit(b,
        "  bar.warp.sync -1;\n"
        "  ld.shared.b32 %%bh0, [%%psr]; ld.shared.b32 %%bh1, [%%psr+16];\n"
        "  ld.shared.b32 %%bl0, [%%psr+%d]; ld.shared.b32 %%bl1, [%%psr+%d];\n", RT_PA_NW * 256, RT_PA_NW * 256 + 16);
    for (int mm = 0; mm < NMM; ++mm) {
        rt_pa_emit(b, "  mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1; mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1;\n",
                   mm * 4, mm * 4, mm * 4 + 1, mm * 4 + 1, mm * 4 + 2, mm * 4 + 2, mm * 4 + 3, mm * 4 + 3);
    }
    /* P.V on tensor cores (hi + lo passes) */
    for (int mm = 0; mm < NMM; ++mm) {
        int r = (mm >> 2) * 4 + (mm & 3);
        rt_pa_emit(b,
            "  prmt.b32 %%fa0, %%va%c%d, %%vb%c%d, 0x5410; prmt.b32 %%fa1, %%va%c%d, %%vb%c%d, 0x7632;\n"
            "  prmt.b32 %%fa2, %%vc%c%d, %%vd%c%d, 0x5410; prmt.b32 %%fa3, %%vc%c%d, %%vd%c%d, 0x7632;\n",
            S, r, S, r, S, r, S, r, S, r, S, r, S, r, S, r);
        rt_pa_emit(b,
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bh0, %%bh1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n"
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bl0, %%bl1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n",
            mma, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3,
            mma, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3);
    }
}

/* ---------------------------------------------------------------------------
 * Generated bf16 tensor-core decode kernel (mma.sync.m16n8k16, f32 accumulate).
 *
 * Lane mapping: grp = lane >> 2 (0..7), tig = lane & 3. One CTA handles up to 8 query heads of a
 * GQA group (MMA N = 8); warps own 16-token blocks round-robin.
 *   QK^T : S[16 tok x 8 heads] = K_blk[16 x D] . Q^T[D x 8], D/16 MMAs. The reduction index is
 *          permuted (d = v*32 + tig*8 + 4*(j&1) + {0,1} | +2) so every K/Q fragment comes straight
 *          out of one 16-byte vector load (rows grp and grp+8, 4 lanes x 16B = 64B contiguous).
 *          C fragment: lane holds S[tok grp|grp+8][head 2tig|2tig+1].
 *   PV   : O^T[16 d x 8 heads] = V^T[16 d x 16 tok] . P^T[16 tok x 8 heads], D/16 MMAs, each run
 *          twice with P split into bf16 hi + lo parts (P ~ f32 precision). V^T fragments are built
 *          from 16-byte loads of rows 2tig, 2tig+1, 2tig+8, 2tig+9 with prmt; M row grp (grp+8)
 *          of MMA mm maps to d = (mm>>2)*64 + grp*8 + 2*(mm&3) (+1). P goes through warp-private
 *          shared memory as bf16 [head][tok].
 *   Each lane owns the softmax state (m, l) of heads 2tig and 2tig+1 in both MMAs, so the
 *   accumulator rescale needs no cross-lane traffic.
 * ------------------------------------------------------------------------- */
static bool rt_pa_gen_decode_mma_ptx(RtPaBuf *b, int D, bool with_header) {
    if (!(D == 64 || D == 128)) return false;
    const int GC = 8;
    const int NQV = D / 32;     /* 16B vectors per K/Q row per lane (QK A/B layout) */
    const int NVV = D / 64;     /* 16B vectors per V row per lane (PV A layout) */
    const int NMM = D / 16;     /* MMAs per block for QK and for each PV pass */
    char name[96];
    rt_pa_kernel_name(name, sizeof(name), 1, D, GC);

    if (with_header) rt_pa_emit(b, ".version 7.0\n.target sm_80\n.address_size 64\n\n");
    rt_pa_emit(b,
        ".visible .entry %s(\n"
        "  .param .u64 p_out, .param .u64 p_q, .param .u64 p_kc, .param .u64 p_vc,\n"
        "  .param .u64 p_bt, .param .u64 p_cl, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp,\n"
        "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_g, .param .u32 p_nc,\n"
        "  .param .u32 p_mbps, .param .u32 p_nblocks, .param .u32 p_pb, .param .u32 p_np,\n"
        "  .param .f32 p_sl2\n"
        ")\n.maxntid %d, 1, 1\n.minnctapersm 2\n{\n", name, RT_PA_THREADS);
    /* P staging: hi parts [warp][head][tok] bf16 in the first half, lo parts in the second half */
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_p[%d];\n", 2 * RT_PA_NW * 8 * 16 * 2);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_acc[%d];\n", RT_PA_NW * GC * D * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_m[%d];\n", RT_PA_NW * GC * 4);
    rt_pa_emit(b, "  .shared .align 16 .b8 sm_l[%d];\n", RT_PA_NW * GC * 4);
    rt_pa_emit(b, "  .reg .pred %%p<8>, %%pg, %%plead, %%pk0, %%pk1, %%pv<4>;\n");
    rt_pa_emit(b, "  .reg .u32 %%tx, %%lane, %%w, %%grp, %%tig, %%pidx, %%y, %%b, %%kvh, %%nc, %%ctx, %%nblk, %%bb, %%be, %%vp;\n"
                  "  .reg .u32 %%hq0, %%ngv, %%blk, %%blkn, %%phys, %%physn, %%remA, %%t0, %%t1, %%hqn, %%hkv, %%G, %%ncr, %%mbps;\n"
                  "  .reg .u32 %%nbm1, %%mbm1, %%pb, %%np, %%e, %%g, %%d, %%sa, %%row, %%psw, %%psr, %%accw, %%mwr;\n");
    rt_pa_emit(b, "  .reg .u64 %%rdout, %%rdq, %%rdkc, %%rdvc, %%rdbt, %%rdcl, %%rdtmp, %%rdmp, %%rdlp;\n"
                  "  .reg .u64 %%rdt, %%rdt2, %%rdk, %%rdv, %%rdlk, %%rdlv, %%rdqrow;\n");
    rt_pa_emit(b, "  .reg .b32 %%qr<%d>;\n", NQV * 4);
    rt_pa_emit(b, "  .reg .b32 %%kaA<%d>, %%kbA<%d>, %%vaA<%d>, %%vbA<%d>, %%vcA<%d>, %%vdA<%d>;\n",
               NQV * 4, NQV * 4, NVV * 4, NVV * 4, NVV * 4, NVV * 4);
    rt_pa_emit(b, "  .reg .b32 %%fa<4>, %%bh<2>, %%bl<2>, %%hf;\n  .reg .b16 %%hs, %%hz;\n");
    rt_pa_emit(b, "  .reg .f32 %%c<8>, %%o<%d>;\n", NMM * 4);
    rt_pa_emit(b, "  .reg .f32 %%m0, %%m1, %%l0, %%l1, %%mx0, %%mx1, %%al0, %%al1, %%wp00, %%wp01, %%wp10, %%wp11;\n"
                  "  .reg .f32 %%tf, %%lo, %%sl2, %%M, %%L, %%A, %%wg, %%mw, %%lw, %%aw;\n");

    /* ---- prologue: ctx, first block-table entry and q fragments are loaded concurrently ---- */
    rt_pa_emit(b,
        "  ld.param.u64 %%rdout, [p_out]; ld.param.u64 %%rdq, [p_q]; ld.param.u64 %%rdkc, [p_kc];\n"
        "  ld.param.u64 %%rdvc, [p_vc]; ld.param.u64 %%rdbt, [p_bt]; ld.param.u64 %%rdcl, [p_cl];\n"
        "  ld.param.u64 %%rdtmp, [p_tmp]; ld.param.u64 %%rdmp, [p_mp]; ld.param.u64 %%rdlp, [p_lp];\n"
        "  ld.param.u32 %%hqn, [p_hq]; ld.param.u32 %%hkv, [p_hkv]; ld.param.u32 %%G, [p_g];\n"
        "  ld.param.u32 %%ncr, [p_nc]; ld.param.u32 %%mbps, [p_mbps]; ld.param.u32 %%nbm1, [p_nblocks];\n"
        "  ld.param.u32 %%pb, [p_pb]; ld.param.u32 %%np, [p_np]; ld.param.f32 %%sl2, [p_sl2];\n"
        "  sub.u32 %%nbm1, %%nbm1, 1;\n"
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  shr.u32 %%grp, %%lane, 2; and.b32 %%tig, %%lane, 3;\n"
        "  mov.u32 %%pidx, %%ctaid.x; mov.u32 %%y, %%ctaid.y; mov.u32 %%b, %%ctaid.z;\n"
        "  div.u32 %%kvh, %%y, %%ncr; mul.lo.u32 %%t0, %%kvh, %%ncr; sub.u32 %%nc, %%y, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%b, 4; add.u64 %%rdt, %%rdcl, %%rdt; ld.global.nc.s32 %%ctx, [%%rdt];\n"
        "  mul.lo.u32 %%bb, %%pidx, %%pb; sub.u32 %%mbm1, %%mbps, 1;\n"
        "  add.u32 %%blk, %%bb, %%w; min.u32 %%t0, %%blk, %%mbm1; mad.lo.u32 %%t0, %%b, %%mbps, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; ld.global.nc.s32 %%physn, [%%rdt];\n"
        "  mul.lo.u32 %%hq0, %%kvh, %%G; mul.lo.u32 %%t0, %%nc, %d; add.u32 %%hq0, %%hq0, %%t0;\n"
        "  sub.u32 %%ngv, %%G, %%t0; min.u32 %%ngv, %%ngv, %d;\n"
        "  mad.lo.u32 %%row, %%b, %%hqn, %%hq0;\n"
        /* q fragment of head grp: d = v*32 + tig*8 .. +8 */
        "  add.u32 %%t0, %%row, %%grp; mul.lo.u32 %%t0, %%t0, %d; mad.lo.u32 %%t0, %%tig, 8, %%t0;\n"
        "  mul.wide.u32 %%rdqrow, %%t0, 2; add.u64 %%rdqrow, %%rdq, %%rdqrow;\n"
        "  setp.lt.u32 %%pg, %%grp, %%ngv;\n", GC, GC, D);
    for (int v = 0; v < NQV; ++v) {
        for (int r = 0; r < 4; ++r) rt_pa_emit(b, "  mov.b32 %%qr%d, 0;\n", v * 4 + r);
        rt_pa_emit(b, "  @%%pg ld.global.nc.v4.b32 ");
        rt_pa_emit_vec(b, "qr", v * 4, 4);
        rt_pa_emit(b, ", [%%rdqrow+%d];\n", v * 64);
    }
    rt_pa_emit(b,
        "  max.s32 %%ctx, %%ctx, 0; shl.b32 %%t0, %%mbps, 4; min.s32 %%ctx, %%ctx, %%t0;\n"
        "  add.s32 %%nblk, %%ctx, 15; shr.s32 %%nblk, %%nblk, 4;\n"
        "  setp.lt.u32 %%p0, %%bb, %%nblk; @%%p0 bra L_LIVE;\n"
        "  setp.ne.u32 %%p1, %%pidx, 0; @%%p1 bra L_EXIT;\n");
    rt_pa_emit_zero_out(b, 1, D, GC);
    rt_pa_emit(b, "  bra L_EXIT;\nL_LIVE:\n"
                  "  add.u32 %%be, %%bb, %%pb; min.u32 %%be, %%be, %%nblk;\n"
                  "  add.u32 %%vp, %%nblk, %%pb; sub.u32 %%vp, %%vp, 1; div.u32 %%vp, %%vp, %%pb;\n");
    /* ---- per-lane constants ---- */
    rt_pa_emit(b,
        "  mul.lo.u32 %%t0, %%grp, %d; mad.lo.u32 %%t0, %%tig, 8, %%t0; mul.wide.u32 %%rdlk, %%t0, 2;\n"     /* K: row grp */
        "  mul.lo.u32 %%t0, %%tig, %d; mad.lo.u32 %%t0, %%grp, 8, %%t0; mul.wide.u32 %%rdlv, %%t0, 2;\n"     /* V: row 2tig */
        "  setp.eq.u32 %%plead, %%grp, 0;\n"
        "  mov.u32 %%sa, sm_p; shl.b32 %%t0, %%w, 8; add.u32 %%sa, %%sa, %%t0;\n"
        "  shl.b32 %%t0, %%tig, 6; shl.b32 %%t1, %%grp, 1; add.u32 %%t0, %%t0, %%t1; add.u32 %%psw, %%sa, %%t0;\n" /* [2tig][grp] */
        "  shl.b32 %%t0, %%grp, 5; shl.b32 %%t1, %%tig, 2; add.u32 %%t0, %%t0, %%t1; add.u32 %%psr, %%sa, %%t0;\n" /* [grp][2tig] */
        "  mov.b16 %%hz, 0;\n"
        "  mov.f32 %%m0, 0fFF800000; mov.f32 %%m1, 0fFF800000; mov.f32 %%l0, 0f00000000; mov.f32 %%l1, 0f00000000;\n",
        D, 2 * D);
    for (int i = 0; i < NMM * 4; ++i) rt_pa_emit(b, "  mov.f32 %%o%d, 0f00000000;\n", i);

    /* ---- block loop: warp w handles blocks bb+w, bb+w+NW, ... ---- */
    rt_pa_emit(b, "L_BLK:\n  setp.ge.u32 %%p0, %%blk, %%be; @%%p0 bra L_BLK_END;\n");
    rt_pa_mma_emit_load(b, D, 'A', "blk", 0);
    rt_pa_mma_emit_compute(b, D, 'A');
    rt_pa_emit(b, "  add.u32 %%blk, %%blk, %d; bra L_BLK;\nL_BLK_END:\n", RT_PA_NW);

    /* ---- per-warp finalize ---- */
    for (int m = 4; m <= 16; m <<= 1) {
        rt_pa_emit(b, "  shfl.sync.bfly.b32 %%tf, %%l0, %d, 31, -1; add.f32 %%l0, %%l0, %%tf;\n"
                      "  shfl.sync.bfly.b32 %%tf, %%l1, %d, 31, -1; add.f32 %%l1, %%l1, %%tf;\n", m, m);
    }
    /* acc -> sm_acc[w][head][d]: lane writes (h0|h1, d0..d0+1), d0 = (mm>>2)*64 + grp*8 + 2(mm&3) */
    rt_pa_emit(b,
        "  mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%w, %d; shl.b32 %%t1, %%tig, 1; mad.lo.u32 %%t0, %%t1, %d, %%t0;\n"
        "  mad.lo.u32 %%t0, %%grp, 8, %%t0; shl.b32 %%t0, %%t0, 2; add.u32 %%accw, %%sa, %%t0;\n", GC * D, D);
    for (int mm = 0; mm < NMM; ++mm) {
        int off = ((mm >> 2) * 64 + 2 * (mm & 3)) * 4;
        rt_pa_emit(b, "  st.shared.v2.f32 [%%accw+%d], {%%o%d, %%o%d}; st.shared.v2.f32 [%%accw+%d], {%%o%d, %%o%d};\n",
                   off, mm * 4, mm * 4 + 2, off + D * 4, mm * 4 + 1, mm * 4 + 3);
    }
    rt_pa_emit(b,
        "  mul.lo.u32 %%t0, %%w, %d; shl.b32 %%t1, %%tig, 1; add.u32 %%t0, %%t0, %%t1; shl.b32 %%t0, %%t0, 2;\n"
        "  mov.u32 %%sa, sm_m; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.v2.f32 [%%mwr], {%%m0, %%m1};\n"
        "  mov.u32 %%sa, sm_l; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.v2.f32 [%%mwr], {%%l0, %%l1};\n"
        "  bar.sync 0;\n", GC);
    rt_pa_emit_merge(b, 1, D, GC);
    rt_pa_emit(b, "L_EXIT:\n  ret;\n}\n");
    return !b->oom;
}

#ifndef RT_PA_GEN_ONLY

/* ---------------------------------------------------------------------------
 * Runtime state (owned through st->cu.paged_attn, torn down by rt_cuda_shutdown)
 * ------------------------------------------------------------------------- */
typedef struct {
    CUmodule base_mod;
    CUfunction fn_kv_write;
    CUfunction fn_rope_write;
    CUfunction fn_reduce_f32;
    CUfunction fn_reduce_bf16;
    CUmodule dec_mod[RT_PA_NVAR];
    CUfunction dec_fn[RT_PA_NVAR];
    CUdeviceptr ws;
    size_t ws_bytes;
    CUdeviceptr retired[RT_PA_MAX_RETIRED];
    int n_retired;
    int num_sms;
} RtPagedAttnState;

typedef struct {
    int G, GC, NC, PB, NP;
    size_t ws_bytes;
    uint64_t ctas;
} RtPagedAttnPlan;

static void rt_cuda_paged_attn_teardown(RtState *st) {
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    if (!pa) return;
    if (st->cu.loaded) {
        for (int i = 0; i < RT_PA_NVAR; ++i) {
            if (pa->dec_mod[i]) st->cu.cuModuleUnload(pa->dec_mod[i]);
        }
        if (pa->base_mod) st->cu.cuModuleUnload(pa->base_mod);
        if (st->cu.cuMemFree_v2) {
            if (pa->ws) st->cu.cuMemFree_v2(pa->ws);
            for (int i = 0; i < pa->n_retired; ++i) {
                if (pa->retired[i]) st->cu.cuMemFree_v2(pa->retired[i]);
            }
        }
    }
    free(pa);
    st->cu.paged_attn = NULL;
}

static void rt_pa_set_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}

static int rt_pa_query_sms(RtState *st) {
    int sms = 0;
    if (st->is_cuda && st->cu.loaded && st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&sms, 16 /* CU_DEVICE_ATTRIBUTE_MULTIPROCESSOR_COUNT */, st->cu.dev) == CUDA_SUCCESS &&
        sms > 0 && sms < 4096) {
        return sms;
    }
    return 108;
}

static RtPagedAttnState *rt_pa_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_pa_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
    if (pa && pa->base_mod) return pa;
    if (st->cu.is_capturing) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "paged attention module must be loaded before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    if (!pa) {
        pa = (RtPagedAttnState *)calloc(1, sizeof(*pa));
        if (!pa) { rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention state alloc failed"); return NULL; }
        st->cu.paged_attn = pa;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_PAGED_ATTN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(paged_attn) failed: %d", r);
        return NULL;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_kv_write, mod, "alien_paged_kv_write") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_rope_write, mod, "alien_rope_paged_kv_write") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_reduce_f32, mod, "alien_paged_attn_reduce_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&pa->fn_reduce_bf16, mod, "alien_paged_attn_reduce_bf16") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(paged_attn) failed");
        return NULL;
    }
    pa->base_mod = mod;
    pa->num_sms = rt_pa_query_sms(st);
    return pa;
}

static CUfunction rt_pa_ensure_decode(RtState *st, RtPagedAttnState *pa, int bf16, int D, int GC,
                                      char *errcode, char *errbuf, size_t errsz) {
    int vi = rt_pa_variant_idx(bf16, D, GC);
    if (vi < 0 || vi >= RT_PA_NVAR) { rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad paged attn variant"); return NULL; }
    if (pa->dec_fn[vi]) return pa->dec_fn[vi];
    if (st->cu.is_capturing) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "paged attention decode variant must be JIT-compiled before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    RtPaBuf buf = { NULL, 0, 0, false };
    bool gen_ok = (bf16 && GC == 8) ? rt_pa_gen_decode_mma_ptx(&buf, D, true)
                                    : rt_pa_gen_decode_ptx(&buf, bf16, D, GC, true);
    if (!gen_ok) {
        free(buf.p);
        rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention PTX generation failed");
        return NULL;
    }
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5 /* CU_JIT_ERROR_LOG_BUFFER */, 6 /* CU_JIT_ERROR_LOG_BUFFER_SIZE_BYTES */ };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, buf.p, 2, opts, vals);
    free(buf.p);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "paged attn JIT failed: %d %.160s", r, jit_log);
        return NULL;
    }
    char name[96];
    rt_pa_kernel_name(name, sizeof(name), bf16, D, GC);
    CUfunction fn = NULL;
    if (st->cu.cuModuleGetFunction(&fn, mod, name) != CUDA_SUCCESS || !fn) {
        st->cu.cuModuleUnload(mod);
        rt_pa_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(paged attn decode) failed");
        return NULL;
    }
    pa->dec_mod[vi] = mod;
    pa->dec_fn[vi] = fn;
    return fn;
}

/* Grow-only split-KV workspace; old buffers are retired (kept alive until teardown)
 * because previously captured CUDA Graphs may still reference them. */
static bool rt_pa_ensure_ws(RtState *st, RtPagedAttnState *pa, size_t need,
                            char *errcode, char *errbuf, size_t errsz) {
    if (pa->ws && need <= pa->ws_bytes) return true;
    if (st->cu.is_capturing) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "paged attention split-KV workspace must be sized before CGRAPH_BEGIN (run one eager step first)");
        return false;
    }
    size_t old_bytes = pa->ws_bytes;
    bool graphs_live = false;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) graphs_live = graphs_live || st->cgraphs[g].in_use;
    if (!graphs_live && (pa->ws || pa->n_retired > 0)) {
        /* No captured graph can reference old buffers. An earlier decode may have used them on
         * any stream (STREAM_SET), so drain every stream before releasing them. A failed sync
         * poisons the session; a comm-stream timeout keeps every buffer for a later retry. */
        if (!rt_streams_drain_all(st, false)) {
            rt_pa_set_err(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", errbuf, errsz,
                          "paged attention workspace sync failed; old workspace retained");
            return false;
        }
        for (int i = 0; i < pa->n_retired; ++i) st->cu.cuMemFree_v2(pa->retired[i]);
        pa->n_retired = 0;
        if (pa->ws) st->cu.cuMemFree_v2(pa->ws);
        pa->ws = 0;
        pa->ws_bytes = 0;
    }
    if (pa->ws && pa->n_retired >= RT_PA_MAX_RETIRED) {
        rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention workspace retire list full");
        return false;
    }
    /* Doubling stops before it can wrap size_t (an overflow would loop forever at 0). */
    size_t alloc = (old_bytes && old_bytes <= SIZE_MAX / 2u) ? old_bytes * 2u : (size_t)1 << 20;
    while (alloc < need && alloc <= SIZE_MAX / 2u) alloc *= 2u;
    if (alloc < need) alloc = need;
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
        alloc = need;
        if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS || !p) {
            rt_pa_set_err(errcode, "ERR_OOM", errbuf, errsz, "paged attention workspace cuMemAlloc failed");
            return false;
        }
    }
    if (pa->ws) pa->retired[pa->n_retired++] = pa->ws;
    pa->ws = p;
    pa->ws_bytes = alloc;
    return true;
}

static int rt_pa_next_pow2(int x) {
    int p = 1;
    while (p < x) p <<= 1;
    return p;
}

/* Static-shape launch plan (independent of the runtime context_lens => graph-safe). */
static bool rt_pa_make_plan(int bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                            RtPagedAttnPlan *pl) {
    if (B <= 0 || B > 65535 || Hq <= 0 || Hkv <= 0 || Hkv > 65535 || mbps <= 0 || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128) || pb_override < 0 || num_sms <= 0) return false;
    /* same 32-bit indexing bounds the kernels rely on (q/out rows, block tables, context clamp) */
    if ((int64_t)B * Hq * D > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_PA_BLOCK > (int64_t)INT32_MAX) return false;
    int G = Hq / Hkv;
    /* bf16: tensor-core kernel, always 8 query heads per CTA (MMA N = 8);
     * f32: CUDA-core kernel, GC = next_pow2(G) capped by the register budget. */
    int gcmax = bf16 ? 8 : ((D == 128) ? 4 : 8);
    int GC = bf16 ? 8 : rt_pa_next_pow2(G < gcmax ? G : gcmax);
    int NC = (G + GC - 1) / GC;
    int64_t units = (int64_t)B * Hkv * NC;
    int PB;
    if (pb_override > 0) {
        PB = pb_override;
    } else if (units >= (int64_t)2 * num_sms || mbps <= 8) {
        PB = mbps;
    } else {
        int64_t target = (int64_t)4 * num_sms;
        int64_t np_want = (target + units - 1) / units;
        int64_t pb = (mbps + np_want - 1) / np_want;
        if (pb < 8) pb = 8;
        pb = (pb + RT_PA_NW - 1) / RT_PA_NW * RT_PA_NW;
        PB = (int)pb;
    }
    if (PB > mbps) PB = mbps;
    if (((int64_t)mbps + PB - 1) / PB > RT_PA_MAX_PARTS) PB = (int)(((int64_t)mbps + RT_PA_MAX_PARTS - 1) / RT_PA_MAX_PARTS);
    int NP = (int)(((int64_t)mbps + PB - 1) / PB);
    if (NP == 1) PB = mbps;
    pl->G = G;
    pl->GC = GC;
    pl->NC = NC;
    pl->PB = PB;
    pl->NP = NP;
    pl->ws_bytes = (NP > 1) ? (size_t)B * (size_t)Hq * (size_t)NP * ((size_t)D + 2u) * 4u : 0;
    pl->ctas = (uint64_t)units * (uint64_t)NP;
    return true;
}

/* ---------------------------------------------------------------------------
 * C wrappers
 * ------------------------------------------------------------------------- */
static bool rt_pa_overlap(const RtSlot *a, int64_t na, const RtSlot *b, int64_t nb) {
    if (!a || !b || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dtype);
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

static bool rt_paged_kv_write(RtState *st, RtSlot *kn, RtSlot *vn, RtSlot *kc, RtSlot *vc, RtSlot *slots,
                              int Hkv, int D, int bs, char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    if (!kn || !vn || !kc || !vc || !slots ||
        !kn->is_cuda || !vn->is_cuda || !kc->is_cuda || !vc->is_cuda || !slots->is_cuda) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad handle");
        return false;
    }
    if (kn->dtype != kc->dtype || vn->dtype != kc->dtype || vc->dtype != kc->dtype ||
        (kc->dtype != DT_F32 && kc->dtype != DT_BF16) || slots->dtype != DT_I32) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_KV_WRITE: k/v new + caches must share f32|bf16 dtype, slot_mapping must be i32");
        return false;
    }
    size_t es = rt_dtype_size(kc->dtype);
    if (Hkv <= 0 || D <= 0 || bs <= 0 || Hkv > 65536 || D > 65536 || bs > 65536 || ((size_t)D * es) % 16u != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: bad H_kv/D/block_size (D*elem must be 16B multiple)");
        return false;
    }
    int64_t row = (int64_t)Hkv * D;
    int64_t tile = row * bs;
    if (kn->numel % row != 0 || vn->numel != kn->numel || kc->numel % tile != 0 || vc->numel != kc->numel) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: shape mismatch");
        return false;
    }
    int64_t ntok = kn->numel / row;
    int64_t nblocks = kc->numel / tile;
    int64_t cpr = (int64_t)D * (int64_t)es / 16;
    if (kn->dev_ptr == kc->dev_ptr || kn->dev_ptr == vc->dev_ptr || vn->dev_ptr == kc->dev_ptr ||
        vn->dev_ptr == vc->dev_ptr || kc->dev_ptr == vc->dev_ptr ||
        rt_pa_overlap(kc, kc->numel, kn, kn->numel) || rt_pa_overlap(kc, kc->numel, vn, vn->numel) ||
        rt_pa_overlap(kc, kc->numel, slots, ntok) || rt_pa_overlap(vc, vc->numel, kn, kn->numel) ||
        rt_pa_overlap(vc, vc->numel, vn, vn->numel) || rt_pa_overlap(vc, vc->numel, slots, ntok) ||
        rt_pa_overlap(kc, kc->numel, vc, vc->numel)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: new K/V, slots, and K/V pools must not overlap");
        return false;
    }
    if (slots->numel < ntok || ntok * Hkv * cpr > (int64_t)INT32_MAX ||
        nblocks * Hkv > (int64_t)INT32_MAX || nblocks * bs > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: slot_mapping too short or sizes overflow");
        return false;
    }
    if (ntok == 0) return true;
    if ((((uint64_t)kn->dev_ptr | (uint64_t)vn->dev_ptr | (uint64_t)kc->dev_ptr | (uint64_t)vc->dev_ptr) & 15u) != 0 ||
        ((uint64_t)slots->dev_ptr & 3u) != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE: K/V buffers must be 16-byte aligned and slots 4-byte aligned");
        return false;
    }
    uint32_t u_ntok = (uint32_t)ntok, u_hkv = (uint32_t)Hkv, u_cpr = (uint32_t)cpr, u_bs = (uint32_t)bs;
    uint32_t u_nslots = (uint32_t)(nblocks * bs);
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr, p4 = slots->dev_ptr;
    void *params[10] = { &p0, &p1, &p2, &p3, &p4, &u_ntok, &u_hkv, &u_cpr, &u_bs, &u_nslots };
    uint64_t total = (uint64_t)ntok * (uint64_t)Hkv * (uint64_t)cpr;
    uint64_t gx = (total + 255u) / 256u;
    uint64_t gmax = (uint64_t)pa->num_sms * 32u;
    if (gx > gmax) gx = gmax;
    CUresult r = st->cu.cuLaunchKernel(pa->fn_kv_write, (unsigned int)gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_KV_WRITE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_paged_attn_decode(RtState *st, RtSlot *out, RtSlot *q, RtSlot *kc, RtSlot *vc,
                                 RtSlot *bt, RtSlot *cl, int B, int Hq, int Hkv, int D, int bs,
                                 int mbps, float scale, int pb_override,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    if (!out || !q || !kc || !vc || !bt || !cl ||
        !out->is_cuda || !q->is_cuda || !kc->is_cuda || !vc->is_cuda || !bt->is_cuda || !cl->is_cuda) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad handle");
        return false;
    }
    if (q->dtype != kc->dtype || vc->dtype != kc->dtype || out->dtype != kc->dtype ||
        (kc->dtype != DT_F32 && kc->dtype != DT_BF16) || bt->dtype != DT_I32 || cl->dtype != DT_I32) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_ATTN_DECODE: out/q/caches must share f32|bf16 dtype; block_tables/context_lens must be i32");
        return false;
    }
    if (bs != RT_PA_BLOCK || !(D == 64 || D == 128) || B <= 0 || B > 65535 || Hkv <= 0 || Hq <= 0 ||
        (Hq % Hkv) != 0 || mbps <= 0 || pb_override < 0 || !isfinite(scale)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                      "PAGED_ATTN_DECODE: requires block_size=16, D in {64,128}, H_q % H_kv == 0, B/mbps > 0");
        return false;
    }
    int64_t qn = (int64_t)B * Hq * D;
    int64_t tile = (int64_t)Hkv * RT_PA_BLOCK * D;
    if (q->numel != qn || out->numel != qn || kc->numel % tile != 0 || kc->numel == 0 || vc->numel != kc->numel ||
        bt->numel < (int64_t)B * mbps || cl->numel < B) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: shape mismatch");
        return false;
    }
    if (rt_pa_overlap(out, qn, q, qn) || rt_pa_overlap(out, qn, kc, kc->numel) ||
        rt_pa_overlap(out, qn, vc, vc->numel) || rt_pa_overlap(out, qn, bt, (int64_t)B * mbps) ||
        rt_pa_overlap(out, qn, cl, B)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: out must not overlap q or the KV pools / tables");
        return false;
    }
    if ((((uint64_t)q->dev_ptr | (uint64_t)kc->dev_ptr | (uint64_t)vc->dev_ptr) & 15u) != 0 ||
        ((uint64_t)out->dev_ptr & ((uint64_t)rt_dtype_size(out->dtype) - 1u)) != 0 ||
        (((uint64_t)bt->dev_ptr | (uint64_t)cl->dev_ptr) & 3u) != 0) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: q/k_cache/v_cache must be 16-byte aligned");
        return false;
    }
    int64_t nblocks = kc->numel / tile;
    if (nblocks * Hkv > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_PA_BLOCK > (int64_t)INT32_MAX || qn > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: sizes overflow 32-bit indexing");
        return false;
    }
    RtPagedAttnPlan pl;
    int bf16 = (kc->dtype == DT_BF16) ? 1 : 0;
    if (!rt_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, pa->num_sms, pb_override, &pl)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: bad plan");
        return false;
    }
    if ((int64_t)Hkv * pl.NC > 65535 || (int64_t)B * Hq * pl.NP * (D + 2) > (int64_t)INT32_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: grid too large");
        return false;
    }
    CUfunction fn = rt_pa_ensure_decode(st, pa, bf16, D, pl.GC, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (pl.NP > 1) {
        if (!rt_pa_ensure_ws(st, pa, pl.ws_bytes, errcode, errbuf, errsz)) return false;
        size_t nml = (size_t)B * (size_t)Hq * (size_t)pl.NP;
        tmp = pa->ws;
        mp = tmp + (CUdeviceptr)(nml * (size_t)D * 4u);
        lp = mp + (CUdeviceptr)(nml * 4u);
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)pl.G, u_nc = (uint32_t)pl.NC;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)nblocks, u_pb = (uint32_t)pl.PB, u_np = (uint32_t)pl.NP;
    float sl2 = scale * 1.4426950408889634f;
    if (!isfinite(sl2)) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE: scale out of range");
        return false;
    }
    CUdeviceptr p_out = out->dev_ptr, p_q = q->dev_ptr, p_kc = kc->dev_ptr, p_vc = vc->dev_ptr;
    CUdeviceptr p_bt = bt->dev_ptr, p_cl = cl->dev_ptr;
    void *params[18] = { &p_out, &p_q, &p_kc, &p_vc, &p_bt, &p_cl, &tmp, &mp, &lp,
                         &u_hq, &u_hkv, &u_g, &u_nc, &u_mbps, &u_nb, &u_pb, &u_np, &sl2 };
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)pl.NP, (unsigned int)(Hkv * pl.NC), (unsigned int)B,
                                       RT_PA_THREADS, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_ATTN_DECODE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    if (pl.NP > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[10] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps };
        r = st->cu.cuLaunchKernel(bf16 ? pa->fn_reduce_bf16 : pa->fn_reduce_f32, (unsigned int)Hq, (unsigned int)B, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, rparams, NULL);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PAGED_ATTN reduce launch failed: %d", r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static RtSlot *rt_pa_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

/* ROPE_PAGED_KV_WRITE qkv q_out k_cache v_cache cos sin pos slot_mapping T Hq Hkv D ld block_size interleaved
 * Row-major qkv packs [Q|K|V] per token with stride ld; paged pools are [page,Hkv,block_size,D].
 * pos is device i32, a singleton or one value per token. Invalid positions produce NaN in Q/K;
 * invalid slots skip K/V but still write Q. Valid destinations must be unique across tokens. */
static bool rt_pa_rope_write(RtState *st, char **toks, int ntoks,
                             char *errcode, char *errbuf, size_t errsz) {
    int t, hq, hkv, d, ld, bs, inter;
    if (ntoks != 18 || !rt_parse_int(toks[11], &t) || !rt_parse_int(toks[12], &hq) ||
        !rt_parse_int(toks[13], &hkv) || !rt_parse_int(toks[14], &d) || !rt_parse_int(toks[15], &ld) ||
        !rt_parse_int(toks[16], &bs) || !rt_parse_int(toks[17], &inter)) {
        rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "ROPE_PAGED_KV_WRITE expects eight tensors and T Hq Hkv D ld block_size interleaved");
        return false;
    }
    if (t < 1 || hq < 1 || hq > 65536 || hkv < 1 || hkv > 65536 || hq % hkv != 0 ||
        d < 2 || d > 512 || d % 2 != 0 || ld < (hq + 2 * hkv) * d || bs < 1 || bs > 65536 ||
        (inter != 0 && inter != 1) || (int64_t)t * (hq + hkv) > INT_MAX) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad shape/layout");
        return false;
    }
    RtSlot *a[8];
    for (int i = 0; i < 8; ++i) {
        a[i] = rt_pa_slot(st, toks[3 + i]);
        if (!a[i] || !a[i]->is_cuda || !a[i]->dev_ptr) {
            rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad CUDA handle");
            return false;
        }
    }
    RtDtype dt = a[0]->dtype;
    int64_t pool_row = (int64_t)hkv * d, page = pool_row * bs;
    int64_t nslots = a[2]->numel / pool_row, np = a[4]->numel / (d / 2);
    int64_t qkv_need = (int64_t)(t - 1) * ld + (hq + 2 * hkv) * d, qo_need = (int64_t)t * hq * d;
    if ((dt != DT_F32 && dt != DT_BF16) || a[1]->dtype != dt || a[2]->dtype != dt || a[3]->dtype != dt ||
        a[4]->dtype != DT_F32 || a[5]->dtype != DT_F32 || a[6]->dtype != DT_I32 || a[7]->dtype != DT_I32 ||
        a[0]->numel < qkv_need || a[1]->numel < qo_need ||
        a[2]->numel % page != 0 || a[3]->numel != a[2]->numel || nslots < 1 || nslots > INT_MAX ||
        np < 1 || np > INT_MAX || a[4]->numel % (d / 2) != 0 || a[5]->numel != a[4]->numel ||
        (a[6]->numel != 1 && a[6]->numel < t) || a[7]->numel < t) {
        rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: bad dtype or tensor size");
        return false;
    }
    {
        const int64_t ext[8] = {qkv_need, qo_need, a[2]->numel, a[3]->numel, a[4]->numel, a[5]->numel,
                                a[6]->numel == 1 ? 1 : t, t};
        for (int i = 1; i <= 3; ++i) {
            for (int j = 0; j < 8; ++j) {
                if (i != j && rt_pa_overlap(a[i], ext[i], a[j], ext[j])) {
                    rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "ROPE_PAGED_KV_WRITE: output overlaps another tensor");
                    return false;
                }
            }
        }
    }
    RtPagedAttnState *pa = rt_pa_ensure(st, errcode, errbuf, errsz);
    if (!pa) return false;
    unsigned flags = (dt == DT_BF16 ? 1u : 0u) | (inter ? 2u : 0u) | (a[6]->numel == 1 ? 4u : 0u);
    unsigned uslots = (unsigned)nslots, upos = (unsigned)np;
    void *params[] = {&a[0]->dev_ptr, &a[1]->dev_ptr, &a[2]->dev_ptr, &a[3]->dev_ptr,
                      &a[4]->dev_ptr, &a[5]->dev_ptr, &a[6]->dev_ptr, &a[7]->dev_ptr,
                      &hq, &hkv, &d, &ld, &bs, &uslots, &upos, &flags};
    unsigned threads = ((unsigned)(d / 2) + 31u) & ~31u;
    CUresult r = st->cu.cuLaunchKernel(pa->fn_rope_write, (unsigned)(t * (hq + hkv)), 1u, 1u,
                                       threads, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "ROPE_PAGED_KV_WRITE launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static int rt_cuda_paged_attn_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    bool rope_write = strcmp(verb, "ROPE_PAGED_KV_WRITE") == 0;
    if (!rope_write && strncmp(verb, "PAGED_", 6) != 0) return 0;
    payload[0] = '\0';
    if (rope_write) return rt_pa_rope_write(st, toks, ntoks, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "PAGED_KV_WRITE") == 0) {
        int Hkv = 0, D = 0, bs = 0;
        if (ntoks != 11 || !rt_parse_int(toks[8], &Hkv) || !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &bs)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                          "PAGED_KV_WRITE expects k_new v_new k_cache v_cache slot_mapping H_kv D block_size");
            return -1;
        }
        return rt_paged_kv_write(st, rt_pa_slot(st, toks[3]), rt_pa_slot(st, toks[4]), rt_pa_slot(st, toks[5]),
                                 rt_pa_slot(st, toks[6]), rt_pa_slot(st, toks[7]), Hkv, D, bs,
                                 errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_DECODE") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0, pbo = 0;
        float scale = 0.0f;
        if ((ntoks != 16 && ntoks != 17) ||
            !rt_parse_int(toks[9], &B) || !rt_parse_int(toks[10], &Hq) || !rt_parse_int(toks[11], &Hkv) ||
            !rt_parse_int(toks[12], &D) || !rt_parse_int(toks[13], &bs) || !rt_parse_int(toks[14], &mbps)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                          "PAGED_ATTN_DECODE expects out q k_cache v_cache block_tables context_lens B H_q H_kv D block_size max_blocks scale [part_blocks]");
            return -1;
        }
        char *end = NULL;
        double sv = strtod(toks[15], &end);
        if (!end || end == toks[15] || *end != '\0') {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad scale");
            return -1;
        }
        scale = (float)sv;
        if (ntoks == 17 && !rt_parse_int(toks[16], &pbo)) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE: bad part_blocks");
            return -1;
        }
        return rt_paged_attn_decode(st, rt_pa_slot(st, toks[3]), rt_pa_slot(st, toks[4]), rt_pa_slot(st, toks[5]),
                                    rt_pa_slot(st, toks[6]), rt_pa_slot(st, toks[7]), rt_pa_slot(st, toks[8]),
                                    B, Hq, Hkv, D, bs, mbps, scale, pbo, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_PLAN") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, mbps = 0, pbo = 0, bf16 = 0;
        if ((ntoks != 9 && ntoks != 10) ||
            (strcmp(toks[3], "f32") != 0 && strcmp(toks[3], "bf16") != 0) ||
            !rt_parse_int(toks[4], &B) || !rt_parse_int(toks[5], &Hq) ||
            !rt_parse_int(toks[6], &Hkv) || !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &mbps) ||
            (ntoks == 10 && !rt_parse_int(toks[9], &pbo)) || pbo < 0) {
            rt_pa_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_PLAN expects f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
            return -1;
        }
        bf16 = (strcmp(toks[3], "bf16") == 0);
        RtPagedAttnState *pa = (RtPagedAttnState *)st->cu.paged_attn;
        int sms = (pa && pa->num_sms > 0) ? pa->num_sms : rt_pa_query_sms(st);
        RtPagedAttnPlan pl;
        if (!rt_pa_make_plan(bf16, B, Hq, Hkv, D, mbps, sms, pbo, &pl)) {
            rt_pa_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_PLAN: bad shape");
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d %d %zu %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
        return 1;
    }
    return 0;
}

#endif /* RT_PA_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_PAGED_ATTN_H */
