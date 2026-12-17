#ifndef ALIEN_ML_RT_CUDA_KV_QUANT_H
#define ALIEN_ML_RT_CUDA_KV_QUANT_H

/* -------------------------------------------------------------------------
 * INT8 & OCP FP8-E4M3FN KV-Cache Compression for PagedAttention (PTX 7.1)
 *
 * Halves KV-cache VRAM & HBM decode bandwidth (~2x context length, 128K on 80GB):
 *   k_cache, v_cache : [num_blocks, H_kv, block_size, D]  (u8: signed int8 or OCP fp8_e4m3fn)
 *   k_scales, v_scales: [num_blocks, H_kv, block_size]    (f16 or f32 per-token per-head scale)
 *   block_tables     : [B, max_blocks_per_seq]            (i32 physical block ids)
 *   context_lens     : [B]                                (i32 cached token count)
 *
 * All kernels are stream-ordered, zero-host-sync, 0-spill on sm_80 & sm_90,
 * 64-bit byte-offset safe (for multi-GB 128K pools), and CUDA-Graph-capture-safe.
 *
 * Kernels:
 *   1. alien_paged_kv_write_{int8,fp8}_d{64,128} (static PTX):
 *      Fused dynamic per-token/per-head quantization of K_new/V_new [T, H_kv, D]
 *      (bf16 or f32) directly into paged u8 blocks + f16/f32 scales in ONE launch.
 *      FP8 uses bit-exact IEEE/OCP E4M3FN (round-to-nearest-even, subnormals, +-448 clamp)
 *      in software PTX on sm_80 and sm_90.
 *   2. Generated, lazily JIT'd FlashDecoding split-KV PagedAttention decode kernels:
 *      - bf16 Q/O: alien_kvq_decode_{int8,fp8}_bf16_{sf16,sf32}_mma_d{64,128}
 *        Tensor cores (mma.sync.m16n8k16, f32 accumulate) with fused on-the-fly
 *        INT8/FP8 -> BF16 dequantization, per-token k_scale factored after QK^T MMA,
 *        per-token v_scale factored into P (bf16 hi+lo) before P.V MMA, and
 *        causal / sliding-window block skipping.
 *      - f32 Q/O: alien_kvq_decode_{int8,fp8}_f32_{sf16,sf32}_d{64,128}_g<GC>
 *        CUDA-core exact f32 FMA with on-the-fly INT8/FP8 -> f32 dequantization.
 *   3. alien_kvq_reduce_{f32,bf16} (static PTX):
 *      Log-sum-exp merge of active split-KV partitions (sliding-window aware).
 *
 * RPC verbs (rt_cuda_kv_quant_try_dispatch):
 *   PAGED_KV_WRITE_INT8 k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size
 *   PAGED_KV_WRITE_FP8  k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size
 *   PAGED_ATTN_DECODE_INT8 out q k_cache v_cache k_scales v_scales block_tables context_lens
 *                          B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]
 *   PAGED_ATTN_DECODE_FP8  out q k_cache v_cache k_scales v_scales block_tables context_lens
 *                          B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]
 *   PAGED_KV_QUANT_PLAN int8|fp8 f32|bf16 B H_q H_kv D max_blocks [part_blocks]
 *                       -> "gc nc part_blocks num_parts ws_bytes ctas"
 * ------------------------------------------------------------------------- */

#include <stdarg.h>

#ifndef RT_KVQ_GEN_ONLY
#include "rt_common.h"
#endif

#define RT_KVQ_BLOCK 16
#define RT_KVQ_NW 4
#define RT_KVQ_THREADS (RT_KVQ_NW * 32)
#define RT_KVQ_NVAR 40
#define RT_KVQ_MAX_PARTS 1024

/* ---------------------------------------------------------------------------
 * Static PTX: fused quantized paged KV writes (INT8 & FP8-E4M3FN, D=64 & 128)
 * + sliding-window-aware split-KV partition reduce (f32 & bf16 out)
 * ------------------------------------------------------------------------- */

/* Quantize one f32 value X into low 8 bits of DST (u32) as signed INT8 in [-127, 127].
 * Uses direct div.rn.f32 (guarded by %pgt) so subnormal f32 scales (< 1e-37) never overflow rcp.
 * When any input element is NaN, %sc is NaN -> %pgt is false -> byte is 0 (never +127) and scale stays NaN. */
#define RT_KVQ_PACK_INT8_ONE(DST, X)                                                               \
    "  mov.f32 %vf, 0f00000000; @%pgt div.rn.f32 %vf, " X ", %sc;\n"                               \
    "  testp.notanumber.f32 %p0, %vf; @%p0 mov.f32 %vf, 0f00000000;\n"                             \
    "  max.f32 %vf, %vf, 0fC2FE0000; min.f32 %vf, %vf, 0f42FE0000;\n"                             \
    "  cvt.rni.s32.f32 " DST ", %vf; and.b32 " DST ", " DST ", 255;\n"

/* Quantize one f32 value X into low 8 bits of DST (u32) as OCP FP8-E4M3FN in [-448, 448].
 * Exact round-to-nearest-even across all normals, subnormals, subnormal->normal boundary,
 * signed zeros, +-448 saturation, and canonical OCP FP8 NaN (0x7F) on NaN inputs. */
#define RT_KVQ_PACK_FP8_ONE(DST, X)                                                                \
    "  mov.f32 %vf, 0f00000000; @%pgt div.rn.f32 %vf, " X ", %sc;\n"                               \
    "  testp.notanumber.f32 %p0, %vf; @%p0 mov.f32 %vf, 0f00000000;\n"                             \
    "  max.f32 %vf, %vf, 0fC3E00000; min.f32 %vf, %vf, 0f43E00000;\n"                             \
    "  mov.b32 %u0, %vf;\n"                                                                        \
    "  shr.u32 %sg, %u0, 24; and.b32 %sg, %sg, 128;\n"                                             \
    "  and.b32 %au, %u0, 0x7FFFFFFF;\n"                                                            \
    "  mov.b32 %af, %au; mul.rn.f32 %sf, %af, 0f44000000; cvt.rni.u32.f32 %subm, %sf;\n"           \
    "  bfe.u32 %lsb, %au, 20, 1; add.u32 %rb, %lsb, 0x0007FFFF; add.u32 %rn, %au, %rb;\n"          \
    "  sub.u32 %rn, %rn, 0x3C000000; shr.u32 %nrm, %rn, 20;\n"                                     \
    "  setp.lt.u32 %psub, %au, 0x3C800000;\n"                                                      \
    "  selp.u32 %mag, %subm, %nrm, %psub;\n"                                                       \
    "  or.b32 " DST ", %sg, %mag;\n"                                                               \
    "  testp.notanumber.f32 %p0, " X "; @%p0 mov.u32 " DST ", 127;\n"

/* Shared body to load 4 elements (D=128) for one warp, find amax, store scale, quantize & store u32. */
#define RT_KVQ_WRITE_BODY_D128(SRC_PTR, DST_PTR, SC_PTR, MAX_F32_HEX, PACK_ONE, TAG)               \
    "  @%pinbf bra L_LD_BF_" TAG ";\n"                                                             \
    "  mul.wide.u32 %rdt, %lane, 16; add.u64 %rdt, " SRC_PTR ", %rdt;\n"                           \
    "  ld.global.nc.v4.f32 {%x0, %x1, %x2, %x3}, [%rdt];\n"                                        \
    "  bra L_LD_DN_" TAG ";\n"                                                                     \
    "L_LD_BF_" TAG ":\n"                                                                           \
    "  mul.wide.u32 %rdt, %lane, 8; add.u64 %rdt, " SRC_PTR ", %rdt;\n"                            \
    "  ld.global.nc.v2.b32 {%b0, %b1}, [%rdt];\n"                                                  \
    "  shl.b32 %u0, %b0, 16; mov.b32 %x0, %u0; and.b32 %u0, %b0, 0xFFFF0000; mov.b32 %x1, %u0;\n"  \
    "  shl.b32 %u0, %b1, 16; mov.b32 %x2, %u0; and.b32 %u0, %b1, 0xFFFF0000; mov.b32 %x3, %u0;\n"  \
    "L_LD_DN_" TAG ":\n"                                                                           \
    "  abs.f32 %a0, %x0; abs.f32 %a1, %x1; max.NaN.f32 %am, %a0, %a1;\n"                           \
    "  abs.f32 %a0, %x2; abs.f32 %a1, %x3; max.NaN.f32 %a0, %a0, %a1; max.NaN.f32 %am, %am, %a0;\n" \
    "  shfl.sync.bfly.b32 %a0, %am, 16, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                      \
    "  shfl.sync.bfly.b32 %a0, %am, 8, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 4, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 2, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 1, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  div.rn.f32 %sc, %am, " MAX_F32_HEX ";\n"                                                    \
    "  @!%pscf16 bra L_SC_F32_" TAG ";\n"                                                          \
    "  testp.finite.f32 %p0, %sc; @%p0 min.NaN.f32 %sc, %sc, 0f477FE000;\n"                        \
    "  cvt.rn.f16.f32 %hsc, %sc; cvt.f32.f16 %sc, %hsc;\n"                                         \
    "  @%pl0 st.global.b16 [" SC_PTR "], %hsc;\n"                                                  \
    "  bra L_SC_DN_" TAG ";\n"                                                                     \
    "L_SC_F32_" TAG ":\n"                                                                          \
    "  @%pl0 st.global.f32 [" SC_PTR "], %sc;\n"                                                   \
    "L_SC_DN_" TAG ":\n"                                                                           \
    "  setp.gt.f32 %pgt, %sc, 0f00000000;\n"                                                       \
    PACK_ONE("%q0", "%x0")                                                                         \
    PACK_ONE("%q1", "%x1")                                                                         \
    PACK_ONE("%q2", "%x2")                                                                         \
    PACK_ONE("%q3", "%x3")                                                                         \
    "  shl.b32 %q1, %q1, 8; shl.b32 %q2, %q2, 16; shl.b32 %q3, %q3, 24;\n"                         \
    "  lop3.b32 %pk, %q0, %q1, %q2, 0xFE; or.b32 %pk, %pk, %q3;\n"                                 \
    "  mul.wide.u32 %rdt, %lane, 4; add.u64 %rdt, " DST_PTR ", %rdt;\n"                            \
    "  st.global.u32 [%rdt], %pk;\n"

/* Shared body to load 2 elements (D=64) for one warp, find amax, store scale, quantize & store u16. */
#define RT_KVQ_WRITE_BODY_D64(SRC_PTR, DST_PTR, SC_PTR, MAX_F32_HEX, PACK_ONE, TAG)                \
    "  @%pinbf bra L_LD_BF_" TAG ";\n"                                                             \
    "  mul.wide.u32 %rdt, %lane, 8; add.u64 %rdt, " SRC_PTR ", %rdt;\n"                            \
    "  ld.global.nc.v2.f32 {%x0, %x1}, [%rdt];\n"                                                  \
    "  bra L_LD_DN_" TAG ";\n"                                                                     \
    "L_LD_BF_" TAG ":\n"                                                                           \
    "  mul.wide.u32 %rdt, %lane, 4; add.u64 %rdt, " SRC_PTR ", %rdt;\n"                            \
    "  ld.global.nc.b32 %b0, [%rdt];\n"                                                            \
    "  shl.b32 %u0, %b0, 16; mov.b32 %x0, %u0; and.b32 %u0, %b0, 0xFFFF0000; mov.b32 %x1, %u0;\n"  \
    "L_LD_DN_" TAG ":\n"                                                                           \
    "  abs.f32 %a0, %x0; abs.f32 %a1, %x1; max.NaN.f32 %am, %a0, %a1;\n"                           \
    "  shfl.sync.bfly.b32 %a0, %am, 16, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                      \
    "  shfl.sync.bfly.b32 %a0, %am, 8, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 4, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 2, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  shfl.sync.bfly.b32 %a0, %am, 1, 31, -1; max.NaN.f32 %am, %am, %a0;\n"                       \
    "  div.rn.f32 %sc, %am, " MAX_F32_HEX ";\n"                                                    \
    "  @!%pscf16 bra L_SC_F32_" TAG ";\n"                                                          \
    "  testp.finite.f32 %p0, %sc; @%p0 min.NaN.f32 %sc, %sc, 0f477FE000;\n"                        \
    "  cvt.rn.f16.f32 %hsc, %sc; cvt.f32.f16 %sc, %hsc;\n"                                         \
    "  @%pl0 st.global.b16 [" SC_PTR "], %hsc;\n"                                                  \
    "  bra L_SC_DN_" TAG ";\n"                                                                     \
    "L_SC_F32_" TAG ":\n"                                                                          \
    "  @%pl0 st.global.f32 [" SC_PTR "], %sc;\n"                                                   \
    "L_SC_DN_" TAG ":\n"                                                                           \
    "  setp.gt.f32 %pgt, %sc, 0f00000000;\n"                                                       \
    PACK_ONE("%q0", "%x0")                                                                         \
    PACK_ONE("%q1", "%x1")                                                                         \
    "  shl.b32 %q1, %q1, 8; or.b32 %pk, %q0, %q1; cvt.u16.u32 %pk16, %pk;\n"                       \
    "  mul.wide.u32 %rdt, %lane, 2; add.u64 %rdt, " DST_PTR ", %rdt;\n"                            \
    "  st.global.u16 [%rdt], %pk16;\n"

#define RT_KVQ_WRITE_KERNEL(NAME, D_VAL, MAX_F32_HEX, BODY_MACRO, PACK_ONE, T1, T2)                \
    ".visible .entry " NAME "(\n"                                                                  \
    "  .param .u64 p_kn, .param .u64 p_vn, .param .u64 p_kc, .param .u64 p_vc,\n"                  \
    "  .param .u64 p_ks, .param .u64 p_vs, .param .u64 p_slot,\n"                                  \
    "  .param .u32 p_ntok, .param .u32 p_hkv, .param .u32 p_bs, .param .u32 p_nslots,\n"           \
    "  .param .u32 p_in_bf16, .param .u32 p_sc_f16\n"                                              \
    ")\n.maxntid 128, 1, 1\n{\n"                                                                   \
    "  .reg .pred %p0, %p1, %p2, %pinbf, %pscf16, %pl0, %pgt, %psub, %pbs16;\n"                    \
    "  .reg .b16 %hsc, %pk16;\n"                                                                   \
    "  .reg .u32 %ntok, %hkv, %bs, %nslots, %inbf, %scf16, %total, %tx, %w, %lane;\n"              \
    "  .reg .u32 %ridx, %stride, %tok, %head, %slot, %blk, %off, %t0, %srces, %sces;\n"            \
    "  .reg .u32 %u0, %sg, %au, %lsb, %rb, %rn, %subm, %nrm, %mag, %q0, %q1, %q2, %q3, %pk;\n"     \
    "  .reg .b32 %b0, %b1;\n"                                                                      \
    "  .reg .f32 %x0, %x1, %x2, %x3, %a0, %a1, %am, %sc, %vf, %af, %sf;\n"                         \
    "  .reg .u64 %rdkn, %rdkc, %rdks, %rdsl;\n"                                                    \
    "  .reg .u64 %rdt, %rdsi, %rdsrc, %rdsk, %rddk, %rdksd;\n"                                     \
    "  ld.param.u64 %rdsl, [p_slot];\n"                                                            \
    "  ld.param.u32 %ntok, [p_ntok]; ld.param.u32 %hkv, [p_hkv]; ld.param.u32 %bs, [p_bs];\n"      \
    "  ld.param.u32 %nslots, [p_nslots]; ld.param.u32 %inbf, [p_in_bf16]; ld.param.u32 %scf16, [p_sc_f16];\n" \
    "  setp.ne.u32 %pinbf, %inbf, 0; setp.ne.u32 %pscf16, %scf16, 0; setp.eq.u32 %pbs16, %bs, 16;\n" \
    "  selp.u32 %srces, " #D_VAL "*2, " #D_VAL "*4, %pinbf;\n"                                     \
    "  selp.u32 %sces, 2, 4, %pscf16;\n"                                                           \
    "  mul.lo.u32 %total, %ntok, %hkv;\n"                                                          \
    "  mov.u32 %tx, %tid.x; shr.u32 %w, %tx, 5; and.b32 %lane, %tx, 31;\n"                         \
    "  setp.eq.u32 %pl0, %lane, 0;\n"                                                              \
    "  mov.u32 %t0, %ctaid.x; mad.lo.u32 %ridx, %t0, 4, %w;\n"                                     \
    "  mov.u32 %t0, %nctaid.x; shl.b32 %stride, %t0, 2;\n"                                         \
    "L_WLOOP_" T1 ":\n"                                                                            \
    "  setp.ge.u32 %p0, %ridx, %total; @%p0 bra L_WEND_" T1 ";\n"                                  \
    "  div.u32 %tok, %ridx, %hkv; mul.lo.u32 %t0, %tok, %hkv; sub.u32 %head, %ridx, %t0;\n"        \
    "  mul.wide.u32 %rdt, %tok, 4; add.u64 %rdt, %rdsl, %rdt; ld.global.nc.s32 %slot, [%rdt];\n"   \
    "  setp.lt.s32 %p1, %slot, 0; setp.ge.s32 %p2, %slot, %nslots; or.pred %p1, %p1, %p2;\n"       \
    "  @%p1 bra L_WNEXT_" T1 ";\n"                                                                 \
    "  @%pbs16 bra L_WBS16_" T1 ";\n"                                                              \
    "  div.u32 %blk, %slot, %bs; mul.lo.u32 %t0, %blk, %bs; sub.u32 %off, %slot, %t0; bra L_WBS_DN_" T1 ";\n" \
    "L_WBS16_" T1 ":\n"                                                                            \
    "  shr.u32 %blk, %slot, 4; and.b32 %off, %slot, 15;\n"                                         \
    "L_WBS_DN_" T1 ":\n"                                                                           \
    "  mad.lo.u32 %t0, %blk, %hkv, %head;\n"                                                       \
    "  mul.wide.u32 %rdsi, %t0, %bs; cvt.u64.u32 %rdt, %off; add.u64 %rdsi, %rdsi, %rdt;\n"        \
    "  mul.wide.u32 %rdsrc, %ridx, %srces;\n"                                                      \
    "  ld.param.u64 %rdkn, [p_kn]; ld.param.u64 %rdkc, [p_kc]; ld.param.u64 %rdks, [p_ks];\n"      \
    "  cvt.u64.u32 %rdt, %sces; mul.lo.u64 %rdt, %rdsi, %rdt; add.u64 %rdksd, %rdks, %rdt;\n"      \
    "  mul.lo.u64 %rdt, %rdsi, " #D_VAL "; add.u64 %rddk, %rdkc, %rdt;\n"                          \
    "  add.u64 %rdsk, %rdkn, %rdsrc;\n"                                                            \
    BODY_MACRO("%rdsk", "%rddk", "%rdksd", MAX_F32_HEX, PACK_ONE, T1)                              \
    "  ld.param.u64 %rdkn, [p_vn]; ld.param.u64 %rdkc, [p_vc]; ld.param.u64 %rdks, [p_vs];\n"      \
    "  cvt.u64.u32 %rdt, %sces; mul.lo.u64 %rdt, %rdsi, %rdt; add.u64 %rdksd, %rdks, %rdt;\n"      \
    "  mul.lo.u64 %rdt, %rdsi, " #D_VAL "; add.u64 %rddk, %rdkc, %rdt;\n"                          \
    "  add.u64 %rdsk, %rdkn, %rdsrc;\n"                                                            \
    BODY_MACRO("%rdsk", "%rddk", "%rdksd", MAX_F32_HEX, PACK_ONE, T2)                              \
    "L_WNEXT_" T1 ":\n"                                                                            \
    "  add.u32 %ridx, %ridx, %stride; bra L_WLOOP_" T1 ";\n"                                       \
    "L_WEND_" T1 ": ret;\n"                                                                        \
    "}\n"

/* Sliding-window-aware split-KV partition merge: grid (H_q, B), 256 threads, 64-bit offsets.
 * Fast-path single-load (m, l) for vp <= 256 (with loop fallback up to NP <= 1024), weights staged
 * in sm_w, then S = 256/(D/4) thread groups (8 warps for D=128, 16 half-warps for D=64) sum
 * strided partitions via 128-bit ld.global.nc.L2::256B.v4.f32 before a 1-barrier combine. */
#define RT_KVQ_REDUCE_PTX(NAME, STORE4)                                                            \
    ".visible .entry " NAME "(\n"                                                                  \
    "  .param .u64 p_out, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp, .param .u64 p_cl,\n" \
    "  .param .u32 p_hq, .param .u32 p_d, .param .u32 p_np, .param .u32 p_pb, .param .u32 p_mbps,\n" \
    "  .param .u32 p_win\n"                                                                        \
    ")\n.maxntid 256, 1, 1\n{\n"                                                                   \
    "  .shared .align 16 .b8 sm_w[4096]; .shared .align 16 .b8 sm_red[64]; .shared .align 16 .b8 sm_part[4096];\n" \
    "  .reg .pred %p<5>; .reg .b16 %hs0, %hs1, %hs2, %hs3;\n"                                      \
    "  .reg .u32 %hqi, %bi, %t, %lane, %wid, %D, %Dq, %np, %pb, %mbps, %hqn, %win, %ctx, %vp, %row;\n" \
    "  .reg .u32 %tstart, %bstart, %nblk, %pstart, %pend;\n"                                       \
    "  .reg .u32 %p, %s, %S, %dq, %d, %sa, %t0, %t1, %ws;\n"                                       \
    "  .reg .u64 %rdo, %rdt, %rdm, %rdl, %rdc, %ra, %rb, %rstep, %rdbase;\n"                       \
    "  .reg .f32 %M, %x, %y, %xm, %xl, %w, %Ls, %L, %invL;\n"                                      \
    "  .reg .f32 %a0, %a1, %a2, %a3, %v0, %v1, %v2, %v3, %u0, %u1, %u2, %u3, %w0, %w1;\n"          \
    "  ld.param.u64 %rdo, [p_out]; ld.param.u64 %rdt, [p_tmp]; ld.param.u64 %rdm, [p_mp];\n"       \
    "  ld.param.u64 %rdl, [p_lp]; ld.param.u64 %rdc, [p_cl];\n"                                    \
    "  ld.param.u32 %hqn, [p_hq]; ld.param.u32 %D, [p_d]; ld.param.u32 %np, [p_np];\n"             \
    "  ld.param.u32 %pb, [p_pb]; ld.param.u32 %mbps, [p_mbps]; ld.param.u32 %win, [p_win];\n"      \
    "  mov.u32 %hqi, %ctaid.x; mov.u32 %bi, %ctaid.y; mov.u32 %t, %tid.x;\n"                       \
    "  and.b32 %lane, %t, 31; shr.u32 %wid, %t, 5;\n"                                              \
    "  mul.wide.u32 %ra, %bi, 4; add.u64 %ra, %rdc, %ra; ld.global.nc.s32 %ctx, [%ra];\n"          \
    "  max.s32 %ctx, %ctx, 0; shl.b32 %t0, %mbps, 4; min.s32 %ctx, %ctx, %t0;\n"                   \
    "  setp.gt.u32 %p0, %win, 0; setp.gt.s32 %p1, %ctx, %win; and.pred %p0, %p0, %p1;\n"           \
    "  sub.s32 %t0, %ctx, %win; selp.s32 %tstart, %t0, 0, %p0; shr.s32 %bstart, %tstart, 4;\n"     \
    "  add.s32 %nblk, %ctx, 15; shr.s32 %nblk, %nblk, 4;\n"                                        \
    "  setp.le.u32 %p0, %nblk, %bstart; @%p0 bra L_END;\n"                                         \
    "  div.u32 %pstart, %bstart, %pb;\n"                                                           \
    "  add.u32 %pend, %nblk, %pb; sub.u32 %pend, %pend, 1; div.u32 %pend, %pend, %pb;\n"           \
    "  sub.u32 %vp, %pend, %pstart;\n"                                                             \
    "  setp.le.u32 %p0, %vp, 1; @%p0 bra L_END;\n"                                                 \
    "  mad.lo.u32 %row, %bi, %hqn, %hqi; mul.wide.u32 %rdbase, %row, %np;\n"                       \
    "  shl.b64 %ra, %rdbase, 2; add.u64 %rdm, %rdm, %ra; add.u64 %rdl, %rdl, %ra;\n"               \
    "  setp.le.u32 %p3, %vp, 256; @!%p3 bra L_SLOW_M;\n"                                           \
    "  mov.f32 %xm, 0fFF800000; mov.f32 %xl, 0f00000000; setp.lt.u32 %p4, %t, %vp;\n"              \
    "  mul.wide.u32 %ra, %t, 4; add.u64 %rb, %rdm, %ra; @%p4 ld.global.nc.f32 %xm, [%rb];\n"       \
    "  add.u64 %rb, %rdl, %ra; @%p4 ld.global.nc.f32 %xl, [%rb];\n"                                \
    "  mov.f32 %M, %xm; bra L_P1E;\n"                                                              \
    "L_SLOW_M:\n"                                                                                  \
    "  mov.f32 %M, 0fFF800000; mov.u32 %p, %t;\n"                                                  \
    "L_P1:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P1E;\n"                                                \
    "  mul.wide.u32 %ra, %p, 4; add.u64 %rb, %rdm, %ra; ld.global.nc.f32 %x, [%rb]; max.NaN.f32 %M, %M, %x;\n" \
    "  add.u32 %p, %p, 256; bra L_P1;\n"                                                           \
    "L_P1E:\n"                                                                                     \
    "  shfl.sync.bfly.b32 %x, %M, 16, 31, -1; max.NaN.f32 %M, %M, %x;\n"                           \
    "  shfl.sync.bfly.b32 %x, %M, 8, 31, -1; max.NaN.f32 %M, %M, %x;\n"                            \
    "  shfl.sync.bfly.b32 %x, %M, 4, 31, -1; max.NaN.f32 %M, %M, %x;\n"                            \
    "  shfl.sync.bfly.b32 %x, %M, 2, 31, -1; max.NaN.f32 %M, %M, %x;\n"                            \
    "  shfl.sync.bfly.b32 %x, %M, 1, 31, -1; max.NaN.f32 %M, %M, %x;\n"                            \
    "  mov.u32 %sa, sm_red; setp.eq.u32 %p1, %lane, 0; shl.b32 %t0, %wid, 2; add.u32 %t1, %sa, %t0;\n" \
    "  @%p1 st.shared.f32 [%t1], %M;\n"                                                            \
    "  bar.sync 0;\n"                                                                              \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa]; max.NaN.f32 %M, %v0, %v1; max.NaN.f32 %M, %M, %v2; max.NaN.f32 %M, %M, %v3;\n" \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%sa+16]; max.NaN.f32 %M, %M, %v0; max.NaN.f32 %M, %M, %v1;\n" \
    "  max.NaN.f32 %M, %M, %v2; max.NaN.f32 %M, %M, %v3;\n"                                        \
    "  setp.eq.f32 %p2, %M, 0fFF800000;\n"                                                         \
    "  @!%p3 bra L_SLOW_L;\n"                                                                      \
    "  mov.f32 %Ls, 0f00000000;\n"                                                                 \
    "  @!%p4 bra L_P2E;\n"                                                                         \
    "  sub.f32 %x, %xm, %M; ex2.approx.ftz.f32 %w, %x; @%p2 mov.f32 %w, 0f00000000;\n"             \
    "  mov.u32 %t0, sm_w; shl.b32 %ws, %t, 2; add.u32 %t0, %t0, %ws; st.shared.f32 [%t0], %w;\n"   \
    "  mul.f32 %Ls, %xl, %w; bra L_P2E;\n"                                                         \
    "L_SLOW_L:\n"                                                                                  \
    "  mov.f32 %Ls, 0f00000000; mov.u32 %p, %t;\n"                                                 \
    "L_P2:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P2E;\n"                                                \
    "  mul.wide.u32 %ra, %p, 4; add.u64 %rb, %rdm, %ra; ld.global.nc.f32 %x, [%rb];\n"             \
    "  add.u64 %rb, %rdl, %ra; ld.global.nc.f32 %y, [%rb];\n"                                      \
    "  sub.f32 %x, %x, %M; ex2.approx.ftz.f32 %w, %x;\n"                                           \
    "  @%p2 mov.f32 %w, 0f00000000;\n"                                                             \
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
    "  shr.u32 %Dq, %D, 2; mov.u32 %t0, 256; div.u32 %S, %t0, %Dq;\n"                              \
    "  div.u32 %s, %t, %Dq; mul.lo.u32 %t0, %s, %Dq; sub.u32 %dq, %t, %t0; shl.b32 %d, %dq, 2;\n"  \
    "  cvt.u64.u32 %ra, %s; add.u64 %ra, %rdbase, %ra; cvt.u64.u32 %rb, %D; mul.lo.u64 %ra, %ra, %rb;\n" \
    "  cvt.u64.u32 %rb, %d; add.u64 %ra, %ra, %rb; shl.b64 %ra, %ra, 2; add.u64 %rb, %rdt, %ra;\n" \
    "  mul.lo.u32 %t0, %S, %D; mul.wide.u32 %rstep, %t0, 4;\n"                                     \
    "  mov.u32 %sa, sm_w; shl.b32 %t0, %s, 2; add.u32 %t1, %sa, %t0; shl.b32 %ws, %S, 2;\n"        \
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, 0f00000000; mov.f32 %a2, 0f00000000; mov.f32 %a3, 0f00000000;\n" \
    "  mov.u32 %p, %s;\n"                                                                          \
    "L_P3:\n"                                                                                      \
    "  add.u32 %t0, %p, %S; setp.ge.u32 %p0, %t0, %vp; @%p0 bra L_P3T;\n"                          \
    "  ld.global.nc.L2::256B.v4.f32 {%v0, %v1, %v2, %v3}, [%rb]; add.u64 %ra, %rb, %rstep;\n"      \
    "  ld.global.nc.L2::256B.v4.f32 {%u0, %u1, %u2, %u3}, [%ra];\n"                                \
    "  ld.shared.f32 %w0, [%t1]; add.u32 %t0, %t1, %ws; ld.shared.f32 %w1, [%t0];\n"               \
    "  fma.rn.f32 %a0, %v0, %w0, %a0; fma.rn.f32 %a1, %v1, %w0, %a1;\n"                            \
    "  fma.rn.f32 %a2, %v2, %w0, %a2; fma.rn.f32 %a3, %v3, %w0, %a3;\n"                            \
    "  fma.rn.f32 %a0, %u0, %w1, %a0; fma.rn.f32 %a1, %u1, %w1, %a1;\n"                            \
    "  fma.rn.f32 %a2, %u2, %w1, %a2; fma.rn.f32 %a3, %u3, %w1, %a3;\n"                            \
    "  add.u64 %rb, %ra, %rstep; add.u32 %t1, %t0, %ws; shl.b32 %t0, %S, 1; add.u32 %p, %p, %t0; bra L_P3;\n" \
    "L_P3T:\n"                                                                                     \
    "  setp.ge.u32 %p0, %p, %vp; @%p0 bra L_P3E;\n"                                                \
    "  ld.global.nc.L2::256B.v4.f32 {%v0, %v1, %v2, %v3}, [%rb]; ld.shared.f32 %w0, [%t1];\n"      \
    "  fma.rn.f32 %a0, %v0, %w0, %a0; fma.rn.f32 %a1, %v1, %w0, %a1;\n"                            \
    "  fma.rn.f32 %a2, %v2, %w0, %a2; fma.rn.f32 %a3, %v3, %w0, %a3;\n"                            \
    "  add.u64 %rb, %rb, %rstep; add.u32 %t1, %t1, %ws; add.u32 %p, %p, %S; bra L_P3T;\n"          \
    "L_P3E:\n"                                                                                     \
    "  mov.u32 %sa, sm_part; shl.b32 %t0, %t, 4; add.u32 %t0, %sa, %t0; st.shared.v4.f32 [%t0], {%a0, %a1, %a2, %a3};\n" \
    "  bar.sync 0;\n"                                                                              \
    "  setp.ne.u32 %p0, %s, 0; @%p0 bra L_END;\n"                                                  \
    "  shl.b32 %t0, %dq, 4; add.u32 %t1, %sa, %t0; shl.b32 %ws, %Dq, 4;\n"                         \
    "  mov.u32 %p, 1; add.u32 %t1, %t1, %ws;\n"                                                    \
    "L_P4:\n"                                                                                      \
    "  setp.ge.u32 %p0, %p, %S; @%p0 bra L_P4E;\n"                                                 \
    "  ld.shared.v4.f32 {%v0, %v1, %v2, %v3}, [%t1];\n"                                            \
    "  add.f32 %a0, %a0, %v0; add.f32 %a1, %a1, %v1; add.f32 %a2, %a2, %v2; add.f32 %a3, %a3, %v3;\n" \
    "  add.u32 %t1, %t1, %ws; add.u32 %p, %p, 1; bra L_P4;\n"                                      \
    "L_P4E:\n"                                                                                     \
    "  setp.eq.f32 %p0, %L, 0f00000000;\n"                                                         \
    "  @!%p0 div.rn.f32 %invL, 0f3F800000, %L;\n"                                                  \
    "  @%p0 mov.f32 %a0, 0f00000000; @!%p0 mul.f32 %a0, %a0, %invL;\n"                             \
    "  @%p0 mov.f32 %a1, 0f00000000; @!%p0 mul.f32 %a1, %a1, %invL;\n"                             \
    "  @%p0 mov.f32 %a2, 0f00000000; @!%p0 mul.f32 %a2, %a2, %invL;\n"                             \
    "  @%p0 mov.f32 %a3, 0f00000000; @!%p0 mul.f32 %a3, %a3, %invL;\n"                             \
    "  mul.wide.u32 %ra, %row, %D; cvt.u64.u32 %rb, %d; add.u64 %ra, %ra, %rb;\n"                  \
    STORE4                                                                                         \
    "L_END: ret;\n"                                                                                \
    "}\n"

static const char RT_CUDA_KV_QUANT_PTX[] =
    ".version 7.4\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    RT_KVQ_WRITE_KERNEL("alien_paged_kv_write_int8_d64", 64, "0f42FE0000",
                        RT_KVQ_WRITE_BODY_D64, RT_KVQ_PACK_INT8_ONE, "I64K", "I64V")
    RT_KVQ_WRITE_KERNEL("alien_paged_kv_write_int8_d128", 128, "0f42FE0000",
                        RT_KVQ_WRITE_BODY_D128, RT_KVQ_PACK_INT8_ONE, "I128K", "I128V")
    RT_KVQ_WRITE_KERNEL("alien_paged_kv_write_fp8_d64", 64, "0f43E00000",
                        RT_KVQ_WRITE_BODY_D64, RT_KVQ_PACK_FP8_ONE, "F64K", "F64V")
    RT_KVQ_WRITE_KERNEL("alien_paged_kv_write_fp8_d128", 128, "0f43E00000",
                        RT_KVQ_WRITE_BODY_D128, RT_KVQ_PACK_FP8_ONE, "F128K", "F128V")
    RT_KVQ_REDUCE_PTX("alien_kvq_reduce_f32",
        "  shl.b64 %ra, %ra, 2; add.u64 %ra, %rdo, %ra;\n"
        "  st.global.f32 [%ra], %a0; st.global.f32 [%ra+4], %a1; st.global.f32 [%ra+8], %a2; st.global.f32 [%ra+12], %a3;\n")
    RT_KVQ_REDUCE_PTX("alien_kvq_reduce_bf16",
        "  shl.b64 %ra, %ra, 1; add.u64 %ra, %rdo, %ra;\n"
        "  cvt.rn.bf16.f32 %hs0, %a0; cvt.rn.bf16.f32 %hs1, %a1; cvt.rn.bf16.f32 %hs2, %a2; cvt.rn.bf16.f32 %hs3, %a3;\n"
        "  st.global.b16 [%ra], %hs0; st.global.b16 [%ra+2], %hs1; st.global.b16 [%ra+4], %hs2; st.global.b16 [%ra+6], %hs3;\n")
    ;

#undef RT_KVQ_PACK_INT8_ONE
#undef RT_KVQ_PACK_FP8_ONE
#undef RT_KVQ_WRITE_BODY_D128
#undef RT_KVQ_WRITE_BODY_D64
#undef RT_KVQ_WRITE_KERNEL
#undef RT_KVQ_REDUCE_PTX

/* ---------------------------------------------------------------------------
 * PTX text builder for generated decode kernels
 * ------------------------------------------------------------------------- */
typedef struct {
    char *p;
    size_t n;
    size_t cap;
    bool oom;
} RtKvqBuf;

static void rt_kvq_emit(RtKvqBuf *b, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
static void rt_kvq_emit(RtKvqBuf *b, const char *fmt, ...) {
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

static void rt_kvq_emit_vec(RtKvqBuf *b, const char *pfx, int first, int n) {
    rt_kvq_emit(b, "{");
    for (int i = 0; i < n; ++i) rt_kvq_emit(b, "%s%%%s%d", i ? ", " : "", pfx, first + i);
    rt_kvq_emit(b, "}");
}

static int rt_kvq_log2i(int x) {
    if (x <= 1) return 0;
    int l = 0;
    while (l < 30 && (1u << l) < (unsigned)x) ++l;
    return l;
}

/* Variant index:
 *   bf16 MMA (0..7):  ((is_fp8 << 2) | (sc_f16 << 1) | (D == 128 ? 1 : 0))
 *   f32 CUDA (8..39): 8 + (((is_fp8 << 2) | (sc_f16 << 1) | (D == 128 ? 1 : 0)) * 4 + log2(GC)) */
static int rt_kvq_variant_idx(int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
    int base = ((is_fp8 ? 1 : 0) << 2) | ((sc_f16 ? 1 : 0) << 1) | (D == 128 ? 1 : 0);
    if (out_bf16) return base;
    return 8 + base * 4 + rt_kvq_log2i(GC);
}

static void rt_kvq_kernel_name(char *out, size_t sz, int is_fp8, int out_bf16, int sc_f16, int D, int GC) {
    const char *qm = is_fp8 ? "fp8" : "int8";
    const char *sm = sc_f16 ? "sf16" : "sf32";
    if (out_bf16) {
        snprintf(out, sz, "alien_kvq_decode_%s_bf16_%s_mma_d%d", qm, sm, D);
    } else {
        snprintf(out, sz, "alien_kvq_decode_%s_f32_%s_d%d_g%d", qm, sm, D, GC);
    }
}

/* Emit on-the-fly unpack of 4 packed bytes in SRC (.b32) -> 4 f32 registers (F0..F3).
 * Uses scratch regs: %ut0, %ut1, %ux (.b32), %uh0, %uh1 (.b16).
 * Note: PAGED_KV_WRITE_FP8 saturates finite inputs to [-448, 448] (never emitting 0x7F/0xFF).
 * The fast FP8 unpacker maps all 254 finite OCP FP8-E4M3FN codes bit-exact (including subnormals)
 * and maps 0x7F/0xFF to finite +-480.0 so uninitialized tail bytes can never inject NaN.
 * Relies on prologue constants:
 *   INT8: %c4b00 = 0x4B000000 (.b32), %cbias = 0f4B000080 (.f32)
 *   FP8 : %czero = 0 (.b32), %c256 = 0x5C005C00 (.b32) */
static void rt_kvq_emit_unpack4_f32(RtKvqBuf *b, int is_fp8, const char *src,
                                    const char *f0, const char *f1, const char *f2, const char *f3) {
    if (!is_fp8) {
        rt_kvq_emit(b,
            "  xor.b32 %%ux, %s, 0x80808080;\n"
            "  prmt.b32 %%ut0, %%ux, %%c4b00, 0x7650; mov.b32 %s, %%ut0; sub.f32 %s, %s, %%cbias;\n"
            "  prmt.b32 %%ut0, %%ux, %%c4b00, 0x7651; mov.b32 %s, %%ut0; sub.f32 %s, %s, %%cbias;\n"
            "  prmt.b32 %%ut0, %%ux, %%c4b00, 0x7652; mov.b32 %s, %%ut0; sub.f32 %s, %s, %%cbias;\n"
            "  prmt.b32 %%ut0, %%ux, %%c4b00, 0x7653; mov.b32 %s, %%ut0; sub.f32 %s, %s, %%cbias;\n",
            src, f0, f0, f0, f1, f1, f1, f2, f2, f2, f3, f3, f3);
    } else {
        rt_kvq_emit(b,
            "  prmt.b32 %%ut0, %s, %%czero, 0x1404;\n"
            "  and.b32 %%ut1, %%ut0, 0x7F007F00; shr.u32 %%ut1, %%ut1, 1;\n"
            "  lop3.b32 %%ux, %%ut0, %%ut1, 0x80008000, 0xEC;\n"
            "  mul.f16x2 %%ux, %%ux, %%c256;\n"
            "  mov.b32 {%%uh0, %%uh1}, %%ux; cvt.f32.f16 %s, %%uh0; cvt.f32.f16 %s, %%uh1;\n"
            "  prmt.b32 %%ut0, %s, %%czero, 0x3424;\n"
            "  and.b32 %%ut1, %%ut0, 0x7F007F00; shr.u32 %%ut1, %%ut1, 1;\n"
            "  lop3.b32 %%ux, %%ut0, %%ut1, 0x80008000, 0xEC;\n"
            "  mul.f16x2 %%ux, %%ux, %%c256;\n"
            "  mov.b32 {%%uh0, %%uh1}, %%ux; cvt.f32.f16 %s, %%uh0; cvt.f32.f16 %s, %%uh1;\n",
            src, f0, f1, src, f2, f3);
    }
}

/* Unpack 4 packed bytes in SRC (.b32) -> 2 bf16x2 registers: LO = (b0, b1), HI = (b2, b3).
 * INT8: 256/256 bit-exact sign-bias bf16x2 bit trick (q = (128 + (q & 0x7F)) + (-128 - (q & 0x80))):
 *   4 ops/pair (prmt + 2 lop3 + HFMA2.BF16_V2), zero f32 regs, zero XU/F2F instructions!
 * FP8-E4M3FN: shifts (sign<<15)|(mag<<4) directly into bf16x2 (= 2^-120 * val, exact for all
 * normals and subnormals!) then scales by 2^120 (0x7B807B80) via single-cycle HFMA2.BF16_V2
 * with c = -0.0 (0x80008000, shared with sign mask): 5 ops/pair, zero XU/F2F, 256/256 bit-exact! */
static void rt_kvq_emit_unpack4_bf16x2(RtKvqBuf *b, int is_fp8, const char *src,
                                       const char *lo_bf2, const char *hi_bf2) {
    if (!is_fp8) {
        rt_kvq_emit(b,
            "  prmt.b32 %%ut0, %s, %%czero, 0x4140;\n"
            "  lop3.b32 %%ut1, %%ut0, 0x007F007F, %%c4300, 0xEA;\n"
            "  lop3.b32 %%ux, %%ut0, 0x00800080, %%cc300, 0xEA;\n"
            "  fma.rn.bf16x2 %s, %%ut1, %%cone, %%ux;\n"
            "  prmt.b32 %%ut0, %s, %%czero, 0x4342;\n"
            "  lop3.b32 %%ut1, %%ut0, 0x007F007F, %%c4300, 0xEA;\n"
            "  lop3.b32 %%ux, %%ut0, 0x00800080, %%cc300, 0xEA;\n"
            "  fma.rn.bf16x2 %s, %%ut1, %%cone, %%ux;\n",
            src, lo_bf2, src, hi_bf2);
    } else {
        rt_kvq_emit(b,
            "  prmt.b32 %%ut0, %s, %%czero, 0x1404;\n"
            "  and.b32 %%ut1, %%ut0, 0x7F007F00; shr.b32 %%ut1, %%ut1, 4;\n"
            "  lop3.b32 %%ux, %%ut0, %%ut1, %%csign, 0xEC;\n"
            "  fma.rn.bf16x2 %s, %%ux, %%cscale, %%csign;\n"
            "  prmt.b32 %%ut0, %s, %%czero, 0x3424;\n"
            "  and.b32 %%ut1, %%ut0, 0x7F007F00; shr.b32 %%ut1, %%ut1, 4;\n"
            "  lop3.b32 %%ux, %%ut0, %%ut1, %%csign, 0xEC;\n"
            "  fma.rn.bf16x2 %s, %%ux, %%cscale, %%csign;\n",
            src, lo_bf2, src, hi_bf2);
    }
}

/* Load one per-token scale (f16 or f32) into FREG, predicated on PRED (0.0f when masked). */
static void rt_kvq_emit_load_scale(RtKvqBuf *b, int sc_f16, const char *freg, const char *pred,
                                   const char *base_reg, const char *idx_reg) {
    if (sc_f16) {
        rt_kvq_emit(b,
            "  mov.b16 %%uh0, 0;\n"
            "  mul.wide.u32 %%rdt, %s, 2; add.u64 %%rdt, %s, %%rdt;\n"
            "  @%s ld.global.nc.b16 %%uh0, [%%rdt];\n"
            "  cvt.f32.f16 %s, %%uh0;\n",
            idx_reg, base_reg, pred, freg);
    } else {
        rt_kvq_emit(b,
            "  mov.f32 %s, 0f00000000;\n"
            "  mul.wide.u32 %%rdt, %s, 4; add.u64 %%rdt, %s, %%rdt;\n"
            "  @%s ld.global.nc.f32 %s, [%%rdt];\n",
            freg, idx_reg, base_reg, pred, freg);
    }
}

/* Cross-warp merge of per-warp (m, l, acc[GC][D]) staged in sm_m/sm_l/sm_acc.
 * Writes normalized output directly when %vp == 1, else split-KV partial slot %pslot. */
static void rt_kvq_emit_merge(RtKvqBuf *b, int out_bf16, int D, int GC) {
    const int ES = out_bf16 ? 2 : 4;
    const int LD = rt_kvq_log2i(D);
    const int E = GC * D;
    const int NK = (E + RT_KVQ_THREADS - 1) / RT_KVQ_THREADS;
    rt_kvq_emit(b, "  setp.eq.u32 %%p3, %%vp, 1;\n");
    for (int k = 0; k < NK; ++k) {
        rt_kvq_emit(b,
            "  add.u32 %%e, %%tx, %d; shr.u32 %%g, %%e, %d; and.b32 %%d, %%e, %d;\n"
            "  setp.lt.u32 %%pg, %%g, %%ngv; setp.lt.u32 %%p2, %%e, %d; and.pred %%pg, %%pg, %%p2;\n"
            "  min.u32 %%g, %%g, %d; mad.lo.u32 %%e, %%g, %d, %%d;\n"
            "  mov.u32 %%sa, sm_m; mad.lo.u32 %%t0, %%g, 4, %%sa; mov.u32 %%sa, sm_l; mad.lo.u32 %%t1, %%g, 4, %%sa;\n"
            "  mov.u32 %%sa, sm_acc; mad.lo.u32 %%sa, %%e, 4, %%sa;\n"
            "  mov.f32 %%M, 0fFF800000; mov.f32 %%L, 0f00000000; mov.f32 %%A, 0f00000000;\n",
            k * RT_KVQ_THREADS, LD, D - 1, E, GC - 1, D);
        for (int ww = 0; ww < RT_KVQ_NW; ++ww) {
            rt_kvq_emit(b, "  ld.shared.f32 %%mw, [%%t0+%d]; max.NaN.f32 %%M, %%M, %%mw;\n", ww * GC * 4);
        }
        rt_kvq_emit(b, "  setp.eq.f32 %%p5, %%M, 0fFF800000;\n");
        for (int ww = 0; ww < RT_KVQ_NW; ++ww) {
            rt_kvq_emit(b,
                "  ld.shared.f32 %%mw, [%%t0+%d]; ld.shared.f32 %%lw, [%%t1+%d]; ld.shared.f32 %%aw, [%%sa+%d];\n"
                "  sub.f32 %%tf, %%mw, %%M; ex2.approx.ftz.f32 %%wg, %%tf;\n"
                "  @%%p5 mov.f32 %%wg, 0f00000000;\n"
                "  fma.rn.f32 %%L, %%lw, %%wg, %%L; fma.rn.f32 %%A, %%aw, %%wg, %%A;\n",
                ww * GC * 4, ww * GC * 4, ww * GC * D * 4);
        }
        rt_kvq_emit(b,
            "  and.pred %%p4, %%pg, %%p3; setp.eq.f32 %%p5, %%L, 0f00000000;\n"
            "  @%%p5 mov.f32 %%tf, 0f00000000; @!%%p5 div.rn.f32 %%tf, %%A, %%L;\n"
            "  add.u32 %%t0, %%row, %%g; mul.wide.u32 %%rdt, %%t0, %d; cvt.u64.u32 %%rdt2, %%d;\n"
            "  add.u64 %%rdt, %%rdt, %%rdt2; mul.lo.u64 %%rdt, %%rdt, %d; add.u64 %%rdt, %%rdout, %%rdt;\n",
            D, ES);
        if (out_bf16) rt_kvq_emit(b, "  cvt.rn.bf16.f32 %%hs, %%tf; @%%p4 st.global.b16 [%%rdt], %%hs;\n");
        else rt_kvq_emit(b, "  @%%p4 st.global.f32 [%%rdt], %%tf;\n");
        rt_kvq_emit(b,
            "  not.pred %%p5, %%p3; and.pred %%p4, %%pg, %%p5;\n"
            "  mul.wide.u32 %%rdt, %%t0, %%np; cvt.u64.u32 %%rdt2, %%pslot; add.u64 %%rdt, %%rdt, %%rdt2;\n"
            "  setp.eq.u32 %%p5, %%d, 0; and.pred %%p5, %%p5, %%p4;\n"
            "  shl.b64 %%rdt2, %%rdt, 2;\n"
            "  add.u64 %%rdt3, %%rdmp, %%rdt2; @%%p5 st.global.f32 [%%rdt3], %%M;\n"
            "  add.u64 %%rdt3, %%rdlp, %%rdt2; @%%p5 st.global.f32 [%%rdt3], %%L;\n"
            "  mul.lo.u64 %%rdt, %%rdt, %d; cvt.u64.u32 %%rdt2, %%d; add.u64 %%rdt, %%rdt, %%rdt2;\n"
            "  shl.b64 %%rdt, %%rdt, 2; add.u64 %%rdt, %%rdtmp, %%rdt;\n"
            "  @%%p4 st.global.f32 [%%rdt], %%A;\n", D);
    }
}

/* Dead-CTA zero-out for empty sequence (ctx == 0) on partition 0. */
static void rt_kvq_emit_zero_out(RtKvqBuf *b, int out_bf16, int D, int GC) {
    const int ES = out_bf16 ? 2 : 4;
    const int LD = rt_kvq_log2i(D);
    const int E = GC * D;
    const int NK = (E + RT_KVQ_THREADS - 1) / RT_KVQ_THREADS;
    for (int k = 0; k < NK; ++k) {
        rt_kvq_emit(b,
            "  add.u32 %%e, %%tx, %d; shr.u32 %%g, %%e, %d; and.b32 %%d, %%e, %d;\n"
            "  setp.lt.u32 %%pg, %%g, %%ngv; setp.lt.u32 %%p2, %%e, %d; and.pred %%pg, %%pg, %%p2;\n"
            "  add.u32 %%t0, %%row, %%g; mul.wide.u32 %%rdt, %%t0, %d; cvt.u64.u32 %%rdt2, %%d;\n"
            "  add.u64 %%rdt, %%rdt, %%rdt2; mul.lo.u64 %%rdt, %%rdt, %d; add.u64 %%rdt, %%rdout, %%rdt;\n",
            k * RT_KVQ_THREADS, LD, D - 1, E, D, ES);
        if (out_bf16) rt_kvq_emit(b, "  mov.b16 %%hs, 0; @%%pg st.global.b16 [%%rdt], %%hs;\n");
        else rt_kvq_emit(b, "  @%%pg st.global.f32 [%%rdt], 0f00000000;\n");
    }
}

/* ---------------------------------------------------------------------------
 * Generated BF16 Tensor-Core MMA Decode Kernel (INT8 & OCP FP8-E4M3FN)
 *
 * Reads 2x fewer HBM bytes than BF16 PagedAttention:
 *   - K: 16B loads (4 lanes x 16B = 64B per chunk), 16 regs total for D=128 (vs 32 in BF16).
 *   - V: 16B loads for D=128 (8B for D=64), 16 regs total for D=128 (vs 32 in BF16).
 *   - Per-token k_scale applied to QK^T scores AFTER MMA (2 scalar muls per lane!).
 *   - Per-token v_scale folded into P weights BEFORE bf16 hi+lo staging (4 scalar muls!).
 * ------------------------------------------------------------------------- */
/* ---------------------------------------------------------------------------
 * Generated 2-warp (64-thread) D-split INT8/FP8 tensor-core decode kernel for D=128.
 *
 * Warp 0 owns d = 0..63, warp 1 owns d = 64..127. Q is staged once in sm_q[2048 B]
 * (total SMEM 3.5 KB -> 16 CTAs/SM = 32 warps/SM on A100!). Concurrent K + V + scale
 * loads on unpredicated full blocks, warp-1 skips dead v_scale & P staging, full hi+lo
 * P precision (<=1 ULP), and direct global epilogue (ZERO sm_acc, ZERO merge!).
 * ------------------------------------------------------------------------- */
static bool rt_kvq_gen_decode_mma_d128_2w_ptx(RtKvqBuf *b, int is_fp8, int sc_f16, bool with_header) {
    const int D = 128, GC = 8;
    const int SC_ES = sc_f16 ? 2 : 4;
    const char *mma = "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32";
    const char *vn[4] = { "va", "vb", "vc", "vd" };
    const int vrow[4] = { 0, 1, 8, 9 };
    char name[96];
    rt_kvq_kernel_name(name, sizeof(name), is_fp8, 1, sc_f16, D, GC);

    if (with_header) rt_kvq_emit(b, ".version 7.4\n.target sm_80\n.address_size 64\n\n");
    rt_kvq_emit(b,
        ".visible .entry %s(\n"
        "  .param .u64 p_out, .param .u64 p_q, .param .u64 p_kc, .param .u64 p_vc,\n"
        "  .param .u64 p_ks, .param .u64 p_vs,\n"
        "  .param .u64 p_bt, .param .u64 p_cl, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp,\n"
        "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_g, .param .u32 p_nc,\n"
        "  .param .u32 p_mbps, .param .u32 p_nblocks, .param .u32 p_pb, .param .u32 p_np, .param .u32 p_win,\n"
        "  .param .f32 p_sl2\n"
        ")\n.maxntid 64, 1, 1\n.minnctapersm 16\n{\n"
        "  .shared .align 16 .b8 sm_q[2048];\n"
        "  .shared .align 16 .b8 sm_c[1024];\n"
        "  .shared .align 16 .b8 sm_p[512];\n"
        "  .reg .pred %%p<8>, %%pg, %%pw0, %%pfull, %%pk0, %%pk1, %%pv<4>;\n"
        "  .reg .u32 %%tx, %%lane, %%w, %%grp, %%tig, %%pidx, %%y, %%b, %%kvh, %%nc, %%ctx, %%nblk;\n"
        "  .reg .u32 %%tstart, %%bstart, %%pstart, %%pend, %%pslot, %%bb, %%be, %%vp, %%win;\n"
        "  .reg .u32 %%hq0, %%ngv, %%blk, %%phys, %%physn, %%rem, %%lorem, %%t0, %%t1, %%t2;\n"
        "  .reg .u32 %%hqn, %%hkv, %%G, %%ncr, %%mbps, %%bmb, %%nbm1, %%pb, %%np;\n"
        "  .reg .u32 %%e, %%g, %%d, %%row, %%scw, %%scr, %%psw, %%psr, %%lk, %%lv;\n"
        "  .reg .u64 %%rdout, %%rdq, %%rdkc, %%rdvc, %%rdks, %%rdvs, %%rdbt, %%rdcl, %%rdtmp, %%rdmp, %%rdlp;\n"
        "  .reg .u64 %%rdt, %%rdt2, %%rdt3, %%rdk, %%rdv, %%rdksb, %%rdvsb, %%rdqrow;\n"
        "  .reg .b32 %%qr<8>, %%ka<4>, %%kb<4>, %%va<2>, %%vb<2>, %%vc<2>, %%vd<2>;\n"
        "  .reg .b32 %%fa<4>, %%bh<2>, %%bl<2>, %%hf, %%pa, %%pc, %%ut0, %%ut1, %%ux;\n",
        name);
    if (!is_fp8) rt_kvq_emit(b, "  .reg .b32 %%czero, %%cone, %%c4300, %%cc300;\n");
    else rt_kvq_emit(b, "  .reg .b32 %%czero, %%cscale, %%csign;\n");
    rt_kvq_emit(b,
        "  .reg .b16 %%hs, %%hz, %%uh0;\n"
        "  .reg .f32 %%c<4>, %%ct<4>, %%o<16>;\n"
        "  .reg .f32 %%ks0, %%ks1, %%vs0, %%vs1, %%sk0, %%sk1;\n"
        "  .reg .f32 %%m0, %%m1, %%l0, %%l1, %%mx0, %%mx1, %%al0, %%al1, %%wp00, %%wp01, %%wp10, %%wp11, %%tf, %%lo, %%sl2;\n");

    /* ---- prologue ---- */
    rt_kvq_emit(b,
        "  ld.param.u64 %%rdq, [p_q]; ld.param.u64 %%rdcl, [p_cl];\n"
        "  ld.param.u32 %%hqn, [p_hq]; ld.param.u32 %%G, [p_g]; ld.param.u32 %%ncr, [p_nc];\n"
        "  ld.param.u32 %%mbps, [p_mbps]; ld.param.u32 %%win, [p_win];\n"
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  shr.u32 %%grp, %%lane, 2; and.b32 %%tig, %%lane, 3; setp.eq.u32 %%pw0, %%w, 0;\n"
        "  mov.u32 %%pidx, %%ctaid.x; mov.u32 %%y, %%ctaid.y; mov.u32 %%b, %%ctaid.z;\n"
        "  div.u32 %%kvh, %%y, %%ncr; mul.lo.u32 %%t0, %%kvh, %%ncr; sub.u32 %%nc, %%y, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%b, 4; add.u64 %%rdt, %%rdcl, %%rdt; ld.global.nc.s32 %%ctx, [%%rdt];\n"
        "  mul.lo.u32 %%hq0, %%kvh, %%G; mul.lo.u32 %%t0, %%nc, %d; add.u32 %%hq0, %%hq0, %%t0;\n"
        "  sub.u32 %%ngv, %%G, %%t0; min.u32 %%ngv, %%ngv, %d;\n"
        "  mad.lo.u32 %%row, %%b, %%hqn, %%hq0;\n"
        /* Stage Q into thread-private sm_q[2048] (32 B/thread x 64 threads; no barrier needed!). */
        "  add.u32 %%t0, %%row, %%grp; mul.wide.u32 %%rdqrow, %%t0, 256;\n"
        "  shl.b32 %%t1, %%w, 7; mad.lo.u32 %%t1, %%tig, 32, %%t1; cvt.u64.u32 %%rdt, %%t1;\n"
        "  add.u64 %%rdqrow, %%rdqrow, %%rdt; add.u64 %%rdqrow, %%rdq, %%rdqrow;\n"
        "  setp.lt.u32 %%pg, %%grp, %%ngv;\n"
        "  mov.b32 %%qr0, 0; mov.b32 %%qr1, 0; mov.b32 %%qr2, 0; mov.b32 %%qr3, 0;\n"
        "  mov.b32 %%qr4, 0; mov.b32 %%qr5, 0; mov.b32 %%qr6, 0; mov.b32 %%qr7, 0;\n"
        "  @%%pg ld.global.nc.v4.b32 {%%qr0, %%qr1, %%qr2, %%qr3}, [%%rdqrow];\n"
        "  @%%pg ld.global.nc.v4.b32 {%%qr4, %%qr5, %%qr6, %%qr7}, [%%rdqrow+16];\n"
        "  mov.u32 %%t0, sm_q; shl.b32 %%t1, %%tx, 5; add.u32 %%t0, %%t0, %%t1;\n"
        "  st.shared.v4.b32 [%%t0], {%%qr0, %%qr1, %%qr2, %%qr3};\n"
        "  st.shared.v4.b32 [%%t0+16], {%%qr4, %%qr5, %%qr6, %%qr7};\n"
        "  max.s32 %%ctx, %%ctx, 0; shl.b32 %%t0, %%mbps, 4; min.s32 %%ctx, %%ctx, %%t0;\n"
        "  setp.gt.u32 %%p0, %%win, 0; setp.gt.s32 %%p1, %%ctx, %%win; and.pred %%p0, %%p0, %%p1;\n"
        "  sub.s32 %%t0, %%ctx, %%win; selp.s32 %%tstart, %%t0, 0, %%p0; shr.s32 %%bstart, %%tstart, 4;\n"
        "  add.s32 %%nblk, %%ctx, 15; shr.s32 %%nblk, %%nblk, 4;\n"
        "  setp.gt.u32 %%p0, %%nblk, %%bstart; @%%p0 bra L_NONEMPTY;\n"
        "  setp.ne.u32 %%p1, %%pidx, 0; @%%p1 bra L_EXIT;\n"
        "  ld.param.u64 %%rdout, [p_out];\n", GC, GC);
    for (int k = 0; k < 16; ++k) {
        rt_kvq_emit(b,
            "  add.u32 %%e, %%tx, %d; shr.u32 %%g, %%e, 7; and.b32 %%d, %%e, 127; setp.lt.u32 %%pg, %%g, %%ngv;\n"
            "  add.u32 %%t0, %%row, %%g; mul.wide.u32 %%rdt, %%t0, 128; cvt.u64.u32 %%rdt2, %%d;\n"
            "  add.u64 %%rdt, %%rdt, %%rdt2; shl.b64 %%rdt, %%rdt, 1; add.u64 %%rdt, %%rdout, %%rdt;\n"
            "  mov.b16 %%hs, 0; @%%pg st.global.b16 [%%rdt], %%hs;\n", k * 64);
    }
    rt_kvq_emit(b,
        "  bra L_EXIT;\n"
        "L_NONEMPTY:\n"
        "  ld.param.u32 %%pb, [p_pb];\n"
        "  div.u32 %%pstart, %%bstart, %%pb;\n"
        "  add.u32 %%pend, %%nblk, %%pb; sub.u32 %%pend, %%pend, 1; div.u32 %%pend, %%pend, %%pb;\n"
        "  setp.lt.u32 %%p0, %%pidx, %%pstart; setp.ge.u32 %%p1, %%pidx, %%pend; or.pred %%p0, %%p0, %%p1;\n"
        "  @%%p0 bra L_EXIT;\n"
        "  sub.u32 %%vp, %%pend, %%pstart; sub.u32 %%pslot, %%pidx, %%pstart;\n"
        "  mul.lo.u32 %%t0, %%pidx, %%pb; max.u32 %%bb, %%t0, %%bstart;\n"
        "  add.u32 %%t1, %%t0, %%pb; min.u32 %%be, %%t1, %%nblk;\n"
        "  ld.param.u64 %%rdbt, [p_bt]; mul.lo.u32 %%bmb, %%b, %%mbps;\n"
        "  mov.u32 %%blk, %%bb; setp.lt.u32 %%p0, %%blk, %%be; add.u32 %%t0, %%bmb, %%blk;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n"
        "  mov.f32 %%m0, 0fFF800000; mov.f32 %%m1, 0fFF800000; mov.f32 %%l0, 0f00000000; mov.f32 %%l1, 0f00000000;\n");
    if (!is_fp8) rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cone, 0x3F803F80; mov.b32 %%c4300, 0x43004300; mov.b32 %%cc300, 0xC300C300;\n");
    else rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cscale, 0x7B807B80; mov.b32 %%csign, 0x80008000;\n");
    for (int i = 0; i < 16; ++i) rt_kvq_emit(b, "  mov.f32 %%o%d, 0f00000000;\n", i);

    /* ---- cooperative 2-warp block loop: <=64 regs -> 16 CTAs/SM (32 warps/SM!), concurrent K+V! ---- */
    rt_kvq_emit(b,
        "L_BLK:\n"
        "  setp.ge.u32 %%p0, %%blk, %%be; @%%p0 bra L_BLK_END;\n"
        "  ld.param.u32 %%hkv, [p_hkv]; ld.param.u32 %%nbm1, [p_nblocks]; sub.u32 %%nbm1, %%nbm1, 1;\n"
        "  max.s32 %%phys, %%physn, 0; min.s32 %%phys, %%phys, %%nbm1;\n"
        "  mad.lo.u32 %%t2, %%phys, %%hkv, %%kvh;\n"
        "  shl.b32 %%t0, %%blk, 4; sub.s32 %%rem, %%ctx, %%t0; sub.s32 %%lorem, %%tstart, %%t0;\n"
        "  setp.le.s32 %%p0, %%lorem, 0; setp.ge.s32 %%p1, %%rem, 16; and.pred %%pfull, %%p0, %%p1;\n"
        "  shl.b32 %%t0, %%grp, 7; shl.b32 %%t1, %%w, 6; add.u32 %%t0, %%t0, %%t1; mad.lo.u32 %%lk, %%tig, 16, %%t0;\n"
        "  ld.param.u64 %%rdkc, [p_kc]; mul.wide.u32 %%rdt, %%t2, %d; add.u64 %%rdk, %%rdkc, %%rdt;\n"
        "  cvt.u64.u32 %%rdt3, %%lk; add.u64 %%rdk, %%rdk, %%rdt3;\n"
        "  ld.param.u64 %%rdks, [p_ks]; mul.wide.u32 %%rdt2, %%t2, %d; add.u64 %%rdksb, %%rdks, %%rdt2;\n"
        "  mul.wide.u32 %%rdt3, %%grp, %d; add.u64 %%rdksb, %%rdksb, %%rdt3;\n"
        "  @!%%pfull bra L_KPART;\n"
        "  ld.global.nc.L2::256B.v4.b32 {%%ka0, %%ka1, %%ka2, %%ka3}, [%%rdk];\n"
        "  ld.global.nc.L2::256B.v4.b32 {%%kb0, %%kb1, %%kb2, %%kb3}, [%%rdk+1024];\n",
        RT_KVQ_BLOCK * D, RT_KVQ_BLOCK * SC_ES, SC_ES);
    if (sc_f16) {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb]; cvt.f32.f16 %%ks0, %%uh0;\n"
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb+16]; cvt.f32.f16 %%ks1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.f32 %%ks0, [%%rdksb]; ld.global.nc.L2::128B.f32 %%ks1, [%%rdksb+32];\n");
    }
    rt_kvq_emit(b,
        "  setp.eq.u32 %%pk0, %%tx, %%tx; setp.eq.u32 %%pk1, %%tx, %%tx;\n"
        "  bra L_KDONE;\n"
        "L_KPART:\n"
        "  setp.ge.s32 %%p0, %%grp, %%lorem; setp.lt.s32 %%p1, %%grp, %%rem; and.pred %%pk0, %%p0, %%p1;\n"
        "  add.u32 %%t0, %%grp, 8; setp.ge.s32 %%p0, %%t0, %%lorem; setp.lt.s32 %%p1, %%t0, %%rem; and.pred %%pk1, %%p0, %%p1;\n"
        "  mov.b32 %%ka0, 0; mov.b32 %%ka1, 0; mov.b32 %%ka2, 0; mov.b32 %%ka3, 0;\n"
        "  mov.b32 %%kb0, 0; mov.b32 %%kb1, 0; mov.b32 %%kb2, 0; mov.b32 %%kb3, 0;\n"
        "  @%%pk0 ld.global.nc.L2::256B.v4.b32 {%%ka0, %%ka1, %%ka2, %%ka3}, [%%rdk];\n"
        "  @%%pk1 ld.global.nc.L2::256B.v4.b32 {%%kb0, %%kb1, %%kb2, %%kb3}, [%%rdk+1024];\n");
    if (sc_f16) {
        rt_kvq_emit(b,
            "  mov.b16 %%uh0, 0; @%%pk0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb]; cvt.f32.f16 %%ks0, %%uh0;\n"
            "  mov.b16 %%uh0, 0; @%%pk1 ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb+16]; cvt.f32.f16 %%ks1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  mov.f32 %%ks0, 0f00000000; @%%pk0 ld.global.nc.L2::128B.f32 %%ks0, [%%rdksb];\n"
            "  mov.f32 %%ks1, 0f00000000; @%%pk1 ld.global.nc.L2::128B.f32 %%ks1, [%%rdksb+32];\n");
    }
    rt_kvq_emit(b,
        "L_KDONE:\n"
        "  mov.u32 %%t0, sm_q; shl.b32 %%t1, %%tx, 5; add.u32 %%t0, %%t0, %%t1;\n"
        "  ld.shared.v4.b32 {%%qr0, %%qr1, %%qr2, %%qr3}, [%%t0];\n"
        "  ld.shared.v4.b32 {%%qr4, %%qr5, %%qr6, %%qr7}, [%%t0+16];\n"
        "  mov.f32 %%c0, 0f00000000; mov.f32 %%c1, 0f00000000; mov.f32 %%c2, 0f00000000; mov.f32 %%c3, 0f00000000;\n");
    for (int j = 0; j < 4; ++j) {
        char ksrc_a[16], ksrc_b[16];
        snprintf(ksrc_a, sizeof(ksrc_a), "%%ka%d", j);
        snprintf(ksrc_b, sizeof(ksrc_b), "%%kb%d", j);
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, ksrc_a, "%fa0", "%fa2");
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, ksrc_b, "%fa1", "%fa3");
        rt_kvq_emit(b,
            "  %s {%%c0, %%c1, %%c2, %%c3}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%qr%d, %%qr%d}, {%%c0, %%c1, %%c2, %%c3};\n",
            mma, 2 * j, 2 * j + 1);
    }
    /* K & Q regs dead; issue V + warp-0 v_scale + next physn prefetch BEFORE sm_c & softmax! */
    rt_kvq_emit(b,
        "  shl.b32 %%t0, %%tig, 8; shl.b32 %%t1, %%w, 6; add.u32 %%t0, %%t0, %%t1; mad.lo.u32 %%lv, %%grp, 8, %%t0;\n"
        "  ld.param.u64 %%rdvc, [p_vc]; add.u64 %%rdv, %%rdvc, %%rdt; cvt.u64.u32 %%rdt3, %%lv; add.u64 %%rdv, %%rdv, %%rdt3;\n"
        "  ld.param.u64 %%rdvs, [p_vs]; add.u64 %%rdvsb, %%rdvs, %%rdt2; mul.wide.u32 %%rdt3, %%grp, %d; add.u64 %%rdvsb, %%rdvsb, %%rdt3;\n"
        "  @!%%pfull bra L_VPART;\n", SC_ES);
    for (int r = 0; r < 4; ++r) {
        rt_kvq_emit(b, "  ld.global.nc.L2::256B.v2.b32 {%%%s0, %%%s1}, [%%rdv+%d];\n", vn[r], vn[r], vrow[r] * D);
    }
    if (sc_f16) {
        rt_kvq_emit(b,
            "  @%%pw0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb]; @%%pw0 cvt.f32.f16 %%vs0, %%uh0;\n"
            "  @%%pw0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb+16]; @%%pw0 cvt.f32.f16 %%vs1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  @%%pw0 ld.global.nc.L2::128B.f32 %%vs0, [%%rdvsb]; @%%pw0 ld.global.nc.L2::128B.f32 %%vs1, [%%rdvsb+32];\n");
    }
    rt_kvq_emit(b, "  bra L_VDONE;\nL_VPART:\n  shl.b32 %%t1, %%tig, 1;\n");
    for (int r = 0; r < 4; ++r) {
        rt_kvq_emit(b,
            "  add.u32 %%t0, %%t1, %d; setp.ge.s32 %%p0, %%t0, %%lorem; setp.lt.s32 %%p1, %%t0, %%rem;\n"
            "  and.pred %%pv%d, %%p0, %%p1; mov.b32 %%%s0, 0; mov.b32 %%%s1, 0;\n"
            "  @%%pv%d ld.global.nc.L2::256B.v2.b32 {%%%s0, %%%s1}, [%%rdv+%d];\n",
            vrow[r], r, vn[r], vn[r], r, vn[r], vn[r], vrow[r] * D);
    }
    if (sc_f16) {
        rt_kvq_emit(b,
            "  mov.b16 %%uh0, 0; @%%pk0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb]; cvt.f32.f16 %%vs0, %%uh0;\n"
            "  mov.b16 %%uh0, 0; @%%pk1 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb+16]; cvt.f32.f16 %%vs1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  mov.f32 %%vs0, 0f00000000; @%%pk0 ld.global.nc.L2::128B.f32 %%vs0, [%%rdvsb];\n"
            "  mov.f32 %%vs1, 0f00000000; @%%pk1 ld.global.nc.L2::128B.f32 %%vs1, [%%rdvsb+32];\n");
    }
    rt_kvq_emit(b,
        "L_VDONE:\n"
        "  ld.param.u64 %%rdbt, [p_bt]; add.u32 %%t1, %%blk, 1; setp.lt.u32 %%p0, %%t1, %%be; add.u32 %%t0, %%bmb, %%t1;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n"
        /* Cross-warp 64+64 -> 128 partial QK^T sum via sm_c (bar #1) */
        "  mov.u32 %%t0, sm_c; shl.b32 %%t1, %%w, 9; add.u32 %%scw, %%t0, %%t1; shl.b32 %%t1, %%lane, 4; add.u32 %%scw, %%scw, %%t1;\n"
        "  st.shared.v4.f32 [%%scw], {%%c0, %%c1, %%c2, %%c3};\n"
        "  bar.sync 0;\n"
        "  xor.b32 %%t1, %%w, 1; shl.b32 %%t1, %%t1, 9; add.u32 %%scr, %%t0, %%t1; shl.b32 %%t1, %%lane, 4; add.u32 %%scr, %%scr, %%t1;\n"
        "  ld.shared.v4.f32 {%%ct0, %%ct1, %%ct2, %%ct3}, [%%scr];\n"
        "  add.f32 %%c0, %%c0, %%ct0; add.f32 %%c1, %%c1, %%ct1; add.f32 %%c2, %%c2, %%ct2; add.f32 %%c3, %%c3, %%ct3;\n"
        "  ld.param.f32 %%sl2, [p_sl2];\n"
        "  mul.f32 %%sk0, %%sl2, %%ks0; mul.f32 %%sk1, %%sl2, %%ks1;\n"
        "  mul.f32 %%c0, %%c0, %%sk0; mul.f32 %%c1, %%c1, %%sk0;\n"
        "  mul.f32 %%c2, %%c2, %%sk1; mul.f32 %%c3, %%c3, %%sk1;\n"
        "  selp.f32 %%c0, %%c0, 0fFF800000, %%pk0; selp.f32 %%c1, %%c1, 0fFF800000, %%pk0;\n"
        "  selp.f32 %%c2, %%c2, 0fFF800000, %%pk1; selp.f32 %%c3, %%c3, 0fFF800000, %%pk1;\n"
        "  max.NaN.f32 %%mx0, %%c0, %%c2; max.NaN.f32 %%mx1, %%c1, %%c3;\n");
    for (int m = 4; m <= 16; m <<= 1) {
        rt_kvq_emit(b,
            "  shfl.sync.bfly.b32 %%tf, %%mx0, %d, 31, -1; max.NaN.f32 %%mx0, %%mx0, %%tf;\n"
            "  shfl.sync.bfly.b32 %%tf, %%mx1, %d, 31, -1; max.NaN.f32 %%mx1, %%mx1, %%tf;\n", m, m);
    }
    rt_kvq_emit(b,
        "  max.NaN.f32 %%mx0, %%mx0, %%m0; max.NaN.f32 %%mx1, %%mx1, %%m1;\n"
        "  setp.eq.f32 %%p0, %%mx0, 0fFF800000; selp.f32 %%tf, 0f00000000, %%mx0, %%p0;\n"
        "  sub.f32 %%al0, %%m0, %%tf; ex2.approx.ftz.f32 %%al0, %%al0; mov.f32 %%m0, %%mx0;\n"
        "  sub.f32 %%wp00, %%c0, %%tf; ex2.approx.ftz.f32 %%wp00, %%wp00;\n"
        "  sub.f32 %%wp10, %%c2, %%tf; ex2.approx.ftz.f32 %%wp10, %%wp10;\n"
        "  setp.eq.f32 %%p1, %%mx1, 0fFF800000; selp.f32 %%tf, 0f00000000, %%mx1, %%p1;\n"
        "  sub.f32 %%al1, %%m1, %%tf; ex2.approx.ftz.f32 %%al1, %%al1; mov.f32 %%m1, %%mx1;\n"
        "  sub.f32 %%wp01, %%c1, %%tf; ex2.approx.ftz.f32 %%wp01, %%wp01;\n"
        "  sub.f32 %%wp11, %%c3, %%tf; ex2.approx.ftz.f32 %%wp11, %%wp11;\n"
        "  mul.f32 %%l0, %%l0, %%al0; add.f32 %%l0, %%l0, %%wp00; add.f32 %%l0, %%l0, %%wp10;\n"
        "  mul.f32 %%l1, %%l1, %%al1; add.f32 %%l1, %%l1, %%wp01; add.f32 %%l1, %%l1, %%wp11;\n"
        "  @!%%pw0 bra L_SKIP_P;\n"
        "  mul.f32 %%wp00, %%wp00, %%vs0; mul.f32 %%wp01, %%wp01, %%vs0;\n"
        "  mul.f32 %%wp10, %%wp10, %%vs1; mul.f32 %%wp11, %%wp11, %%vs1;\n"
        "  mov.u32 %%t0, sm_p; shl.b32 %%t1, %%tig, 6; add.u32 %%psw, %%t0, %%t1; shl.b32 %%t1, %%grp, 1; add.u32 %%psw, %%psw, %%t1;\n"
        "  mov.b16 %%hz, 0;\n");
    {
        const char *pn[4] = { "wp00", "wp10", "wp01", "wp11" };
        const int po[4] = { 0, 16, 32, 48 };
        for (int k = 0; k < 4; ++k) {
            rt_kvq_emit(b,
                "  cvt.rn.bf16.f32 %%hs, %%%s; st.shared.b16 [%%psw+%d], %%hs;\n"
                "  mov.b32 %%hf, {%%hz, %%hs}; sub.f32 %%lo, %%%s, %%hf; cvt.rn.bf16.f32 %%hs, %%lo; st.shared.b16 [%%psw+%d], %%hs;\n",
                pn[k], po[k], pn[k], po[k] + 256);
        }
    }
    rt_kvq_emit(b,
        "L_SKIP_P:\n"
        "  bar.sync 0;\n"
        "  mov.u32 %%t0, sm_p; shl.b32 %%t1, %%grp, 5; add.u32 %%psr, %%t0, %%t1; shl.b32 %%t1, %%tig, 2; add.u32 %%psr, %%psr, %%t1;\n"
        "  ld.shared.b32 %%bh0, [%%psr]; ld.shared.b32 %%bh1, [%%psr+16];\n"
        "  ld.shared.b32 %%bl0, [%%psr+256]; ld.shared.b32 %%bl1, [%%psr+272];\n");
    for (int j = 0; j < 4; ++j) {
        rt_kvq_emit(b, "  mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1; mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1;\n",
                   j * 4, j * 4, j * 4 + 1, j * 4 + 1, j * 4 + 2, j * 4 + 2, j * 4 + 3, j * 4 + 3);
    }
    for (int j = 0; j < 4; ++j) {
        int r = j >> 1;
        const char *sel = (j & 1) ? "0x7362" : "0x5140";
        rt_kvq_emit(b,
            "  prmt.b32 %%pa, %%va%d, %%vb%d, %s;\n"
            "  prmt.b32 %%pc, %%vc%d, %%vd%d, %s;\n", r, r, sel, r, r, sel);
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, "%pa", "%fa0", "%fa1");
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, "%pc", "%fa2", "%fa3");
        rt_kvq_emit(b,
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bh0, %%bh1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n"
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bl0, %%bl1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n",
            mma, j * 4, j * 4 + 1, j * 4 + 2, j * 4 + 3, j * 4, j * 4 + 1, j * 4 + 2, j * 4 + 3,
            mma, j * 4, j * 4 + 1, j * 4 + 2, j * 4 + 3, j * 4, j * 4 + 1, j * 4 + 2, j * 4 + 3);
    }
    rt_kvq_emit(b, "  add.u32 %%blk, %%blk, 1; bra L_BLK;\nL_BLK_END:\n");

    /* ---- direct global epilogue (ZERO sm_acc, ZERO cross-warp merge, ZERO epilogue barrier!) ---- */
    for (int m = 4; m <= 16; m <<= 1) {
        rt_kvq_emit(b,
            "  shfl.sync.bfly.b32 %%tf, %%l0, %d, 31, -1; add.f32 %%l0, %%l0, %%tf;\n"
            "  shfl.sync.bfly.b32 %%tf, %%l1, %d, 31, -1; add.f32 %%l1, %%l1, %%tf;\n", m, m);
    }
    rt_kvq_emit(b,
        "  shl.b32 %%g, %%tig, 1; shl.b32 %%t0, %%w, 6; mad.lo.u32 %%d, %%grp, 8, %%t0;\n"
        "  setp.eq.u32 %%p3, %%vp, 1; @!%%p3 bra L_EP_SPLIT;\n"
        "  ld.param.u64 %%rdout, [p_out];\n");
    for (int ho = 0; ho < 2; ++ho) {
        const char *lr = ho ? "%l1" : "%l0";
        rt_kvq_emit(b,
            "  add.u32 %%t0, %%g, %d; setp.lt.u32 %%pg, %%t0, %%ngv; @!%%pg bra L_EP_D%d;\n"
            "  setp.eq.f32 %%p0, %s, 0f00000000; @!%%p0 div.rn.f32 %%tf, 0f3F800000, %s;\n"
            "  add.u32 %%t1, %%row, %%t0; mul.wide.u32 %%rdt, %%t1, 128; cvt.u64.u32 %%rdt2, %%d;\n"
            "  add.u64 %%rdt, %%rdt, %%rdt2; shl.b64 %%rdt, %%rdt, 1; add.u64 %%rdt, %%rdout, %%rdt;\n",
            ho, ho, lr, lr);
        for (int j = 0; j < 4; ++j) {
            rt_kvq_emit(b,
                "  @%%p0 mov.f32 %%lo, 0f00000000; @!%%p0 mul.f32 %%lo, %%o%d, %%tf; cvt.rn.bf16.f32 %%hs, %%lo; st.global.b16 [%%rdt+%d], %%hs;\n"
                "  @%%p0 mov.f32 %%lo, 0f00000000; @!%%p0 mul.f32 %%lo, %%o%d, %%tf; cvt.rn.bf16.f32 %%hs, %%lo; st.global.b16 [%%rdt+%d], %%hs;\n",
                j * 4 + ho, j * 4, j * 4 + 2 + ho, j * 4 + 2);
        }
        rt_kvq_emit(b, "L_EP_D%d:\n", ho);
    }
    rt_kvq_emit(b,
        "  bra L_EXIT;\nL_EP_SPLIT:\n"
        "  ld.param.u64 %%rdtmp, [p_tmp]; ld.param.u64 %%rdmp, [p_mp]; ld.param.u64 %%rdlp, [p_lp];\n"
        "  ld.param.u32 %%np, [p_np]; setp.eq.u32 %%p0, %%grp, 0; and.pred %%p2, %%pw0, %%p0;\n");
    for (int ho = 0; ho < 2; ++ho) {
        const char *mr = ho ? "%m1" : "%m0";
        const char *lr = ho ? "%l1" : "%l0";
        rt_kvq_emit(b,
            "  add.u32 %%t0, %%g, %d; setp.lt.u32 %%pg, %%t0, %%ngv; @!%%pg bra L_EP_S%d;\n"
            "  add.u32 %%t1, %%row, %%t0; mul.wide.u32 %%rdt, %%t1, %%np; cvt.u64.u32 %%rdt2, %%pslot; add.u64 %%rdt, %%rdt, %%rdt2;\n"
            "  shl.b64 %%rdt2, %%rdt, 2; add.u64 %%rdk, %%rdmp, %%rdt2; @%%p2 st.global.f32 [%%rdk], %s;\n"
            "  add.u64 %%rdk, %%rdlp, %%rdt2; @%%p2 st.global.f32 [%%rdk], %s;\n"
            "  shl.b64 %%rdt, %%rdt, 7; cvt.u64.u32 %%rdt2, %%d; add.u64 %%rdt, %%rdt, %%rdt2;\n"
            "  shl.b64 %%rdt, %%rdt, 2; add.u64 %%rdt, %%rdtmp, %%rdt;\n", ho, ho, mr, lr);
        for (int j = 0; j < 4; ++j) {
            rt_kvq_emit(b, "  st.global.v2.f32 [%%rdt+%d], {%%o%d, %%o%d};\n", j * 8, j * 4 + ho, j * 4 + 2 + ho);
        }
        rt_kvq_emit(b, "L_EP_S%d:\n", ho);
    }
    rt_kvq_emit(b, "L_EXIT:\n  ret;\n}\n");
    return !b->oom;
}

static bool rt_kvq_gen_decode_mma_ptx(RtKvqBuf *b, int is_fp8, int sc_f16, int D, bool with_header) {
    if (D == 128) return rt_kvq_gen_decode_mma_d128_2w_ptx(b, is_fp8, sc_f16, with_header);
    if (D != 64) return false;
    const int GC = 8;
    const int NKV = D / 64;     /* 16B K chunks per row per lane: 1 (D=64) or 2 (D=128) */
    const int NMM = D / 16;     /* 4 (D=64) or 8 (D=128) */
    const int NVR = D / 32;     /* u32 V regs per row per lane: 2 (D=64) or 4 (D=128) */
    const int SC_ES = sc_f16 ? 2 : 4;
    const char *mma = "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32";
    const char *vn[4] = { "va", "vb", "vc", "vd" };
    const int vrow[4] = { 0, 1, 8, 9 };
    char name[96];
    rt_kvq_kernel_name(name, sizeof(name), is_fp8, 1, sc_f16, D, GC);

    if (with_header) rt_kvq_emit(b, ".version 7.4\n.target sm_80\n.address_size 64\n\n");
    rt_kvq_emit(b,
        ".visible .entry %s(\n"
        "  .param .u64 p_out, .param .u64 p_q, .param .u64 p_kc, .param .u64 p_vc,\n"
        "  .param .u64 p_ks, .param .u64 p_vs,\n"
        "  .param .u64 p_bt, .param .u64 p_cl, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp,\n"
        "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_g, .param .u32 p_nc,\n"
        "  .param .u32 p_mbps, .param .u32 p_nblocks, .param .u32 p_pb, .param .u32 p_np, .param .u32 p_win,\n"
        "  .param .f32 p_sl2\n"
        ")\n.maxntid %d, 1, 1\n.minnctapersm 5\n{\n", name, RT_KVQ_THREADS);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_p[%d];\n", 2 * RT_KVQ_NW * 8 * 16 * 2);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_acc[%d];\n", RT_KVQ_NW * GC * D * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_m[%d];\n", RT_KVQ_NW * GC * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_l[%d];\n", RT_KVQ_NW * GC * 4);
    rt_kvq_emit(b, "  .reg .pred %%p<8>, %%pg, %%plead, %%pfull, %%pk0, %%pk1, %%pv<4>;\n");
    rt_kvq_emit(b, "  .reg .u32 %%tx, %%lane, %%w, %%grp, %%tig, %%pidx, %%y, %%b, %%kvh, %%nc, %%ctx, %%nblk;\n"
                   "  .reg .u32 %%tstart, %%bstart, %%pstart, %%pend, %%pslot, %%bb, %%be, %%vp, %%win;\n"
                   "  .reg .u32 %%hq0, %%ngv, %%blk, %%phys, %%physn, %%rem, %%lorem, %%t0, %%t1, %%t2;\n"
                   "  .reg .u32 %%hqn, %%hkv, %%G, %%ncr, %%mbps, %%bmb, %%nbm1, %%mbm1, %%pb, %%np;\n"
                   "  .reg .u32 %%e, %%g, %%d, %%sa, %%row, %%psw, %%psr, %%accw, %%mwr, %%lk, %%lv, %%smqr;\n");
    rt_kvq_emit(b, "  .reg .u64 %%rdout, %%rdq, %%rdkc, %%rdvc, %%rdks, %%rdvs, %%rdbt, %%rdcl, %%rdtmp, %%rdmp, %%rdlp;\n"
                   "  .reg .u64 %%rdt, %%rdt2, %%rdt3, %%rdk, %%rdv, %%rdksb, %%rdvsb, %%rdqrow;\n");
    rt_kvq_emit(b, "  .reg .b32 %%qr<8>;\n");
    rt_kvq_emit(b, "  .reg .b32 %%ka<4>, %%kb<4>, %%va<%d>, %%vb<%d>, %%vc<%d>, %%vd<%d>;\n", NVR, NVR, NVR, NVR);
    rt_kvq_emit(b, "  .reg .b32 %%fa<4>, %%bh<2>, %%bl<2>, %%hf, %%pa, %%pc, %%ut0, %%ut1, %%ux;\n");
    if (!is_fp8) rt_kvq_emit(b, "  .reg .b32 %%czero, %%cone, %%c4300, %%cc300;\n");
    else rt_kvq_emit(b, "  .reg .b32 %%czero, %%cscale, %%csign;\n");
    rt_kvq_emit(b, "  .reg .b16 %%hs, %%hz, %%uh0, %%uh1;\n");
    rt_kvq_emit(b, "  .reg .f32 %%c<4>, %%o<%d>;\n", NMM * 4);
    rt_kvq_emit(b, "  .reg .f32 %%ks0, %%ks1, %%vs0, %%vs1, %%sk0, %%sk1;\n");
    rt_kvq_emit(b, "  .reg .f32 %%m0, %%m1, %%l0, %%l1, %%mx0, %%mx1, %%al0, %%al1, %%wp00, %%wp01, %%wp10, %%wp11;\n"
                   "  .reg .f32 %%tf, %%lo, %%sl2, %%M, %%L, %%A, %%wg, %%mw, %%lw, %%aw;\n");

    /* ---- prologue (epilogue-only params deferred past L_BLK_END to minimize live regs!) ---- */
    rt_kvq_emit(b,
        "  ld.param.u64 %%rdq, [p_q]; ld.param.u64 %%rdcl, [p_cl];\n"
        "  ld.param.u32 %%hqn, [p_hq]; ld.param.u32 %%G, [p_g];\n"
        "  ld.param.u32 %%ncr, [p_nc]; ld.param.u32 %%mbps, [p_mbps];\n"
        "  ld.param.u32 %%win, [p_win];\n"
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  shr.u32 %%grp, %%lane, 2; and.b32 %%tig, %%lane, 3;\n"
        "  mov.u32 %%pidx, %%ctaid.x; mov.u32 %%y, %%ctaid.y; mov.u32 %%b, %%ctaid.z;\n"
        "  div.u32 %%kvh, %%y, %%ncr; mul.lo.u32 %%t0, %%kvh, %%ncr; sub.u32 %%nc, %%y, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%b, 4; add.u64 %%rdt, %%rdcl, %%rdt; ld.global.nc.s32 %%ctx, [%%rdt];\n"
        "  mul.lo.u32 %%hq0, %%kvh, %%G; mul.lo.u32 %%t0, %%nc, %d; add.u32 %%hq0, %%hq0, %%t0;\n"
        "  sub.u32 %%ngv, %%G, %%t0; min.u32 %%ngv, %%ngv, %d;\n"
        "  mad.lo.u32 %%row, %%b, %%hqn, %%hq0;\n"
        /* Stage Q into sm_acc[0..NKV*1024-1] once via warp 0 (frees 16 live Q regs, 0 extra SMEM!) */
        "  add.u32 %%t0, %%row, %%grp; mul.wide.u32 %%rdqrow, %%t0, %d;\n"
        "  mul.wide.u32 %%rdt, %%tig, 32; add.u64 %%rdqrow, %%rdqrow, %%rdt; add.u64 %%rdqrow, %%rdq, %%rdqrow;\n"
        "  setp.lt.u32 %%pg, %%grp, %%ngv;\n"
        "  mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%lane, %d; add.u32 %%smqr, %%sa, %%t0;\n"
        "  setp.ne.u32 %%p0, %%w, 0; @%%p0 bra L_QSKIP;\n", GC, GC, D * 2, NKV * 32);
    for (int v = 0; v < NKV; ++v) {
        rt_kvq_emit(b,
            "  mov.b32 %%qr0, 0; mov.b32 %%qr1, 0; mov.b32 %%qr2, 0; mov.b32 %%qr3, 0;\n"
            "  mov.b32 %%qr4, 0; mov.b32 %%qr5, 0; mov.b32 %%qr6, 0; mov.b32 %%qr7, 0;\n"
            "  @%%pg ld.global.nc.v4.b32 {%%qr0, %%qr1, %%qr2, %%qr3}, [%%rdqrow+%d];\n"
            "  @%%pg ld.global.nc.v4.b32 {%%qr4, %%qr5, %%qr6, %%qr7}, [%%rdqrow+%d];\n"
            "  st.shared.v4.b32 [%%smqr+%d], {%%qr0, %%qr1, %%qr2, %%qr3};\n"
            "  st.shared.v4.b32 [%%smqr+%d], {%%qr4, %%qr5, %%qr6, %%qr7};\n",
            v * 128, v * 128 + 16, v * 32, v * 32 + 16);
    }
    /* Compute active block range [bstart, nblk) and active partition range [pstart, pend). */
    rt_kvq_emit(b,
        "L_QSKIP:\n"
        "  max.s32 %%ctx, %%ctx, 0; shl.b32 %%t0, %%mbps, 4; min.s32 %%ctx, %%ctx, %%t0;\n"
        "  setp.gt.u32 %%p0, %%win, 0; setp.gt.s32 %%p1, %%ctx, %%win; and.pred %%p0, %%p0, %%p1;\n"
        "  sub.s32 %%t0, %%ctx, %%win; selp.s32 %%tstart, %%t0, 0, %%p0; shr.s32 %%bstart, %%tstart, 4;\n"
        "  add.s32 %%nblk, %%ctx, 15; shr.s32 %%nblk, %%nblk, 4;\n"
        "  setp.gt.u32 %%p0, %%nblk, %%bstart; @%%p0 bra L_NONEMPTY;\n"
        "  setp.ne.u32 %%p1, %%pidx, 0; @%%p1 bra L_EXIT;\n"
        "  ld.param.u64 %%rdout, [p_out];\n");
    rt_kvq_emit_zero_out(b, 1, D, GC);
    rt_kvq_emit(b,
        "  bra L_EXIT;\n"
        "L_NONEMPTY:\n"
        "  ld.param.u32 %%pb, [p_pb];\n"
        "  div.u32 %%pstart, %%bstart, %%pb;\n"
        "  add.u32 %%pend, %%nblk, %%pb; sub.u32 %%pend, %%pend, 1; div.u32 %%pend, %%pend, %%pb;\n"
        "  setp.lt.u32 %%p0, %%pidx, %%pstart; setp.ge.u32 %%p1, %%pidx, %%pend; or.pred %%p0, %%p0, %%p1;\n"
        "  @%%p0 bra L_EXIT;\n"
        "  bar.sync 0;\n"
        "  sub.u32 %%vp, %%pend, %%pstart; sub.u32 %%pslot, %%pidx, %%pstart;\n"
        "  mul.lo.u32 %%t0, %%pidx, %%pb; max.u32 %%bb, %%t0, %%bstart;\n"
        "  add.u32 %%t1, %%t0, %%pb; min.u32 %%be, %%t1, %%nblk;\n"
        "  ld.param.u64 %%rdbt, [p_bt]; mul.lo.u32 %%bmb, %%b, %%mbps;\n"
        "  add.u32 %%blk, %%bb, %%w; setp.lt.u32 %%p0, %%blk, %%be; add.u32 %%t0, %%bmb, %%blk;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n");

    /* ---- per-lane init (recompute lk/lv/smqr on demand -> 0 spills across sm_80/86/89/90/100!) ---- */
    rt_kvq_emit(b,
        "  mov.f32 %%m0, 0fFF800000; mov.f32 %%m1, 0fFF800000; mov.f32 %%l0, 0f00000000; mov.f32 %%l1, 0f00000000;\n");
    for (int i = 0; i < NMM * 4; ++i) rt_kvq_emit(b, "  mov.f32 %%o%d, 0f00000000;\n", i);

    /* ---- main block loop: unpredicated full-block fast path + K/V reg reuse (<=96 regs -> 5 CTAs/SM) ---- */
    rt_kvq_emit(b,
        "L_BLK:\n"
        "  setp.ge.u32 %%p0, %%blk, %%be; @%%p0 bra L_BLK_END;\n"
        "  ld.param.u32 %%hkv, [p_hkv]; ld.param.u32 %%nbm1, [p_nblocks]; sub.u32 %%nbm1, %%nbm1, 1;\n"
        "  max.s32 %%phys, %%physn, 0; min.s32 %%phys, %%phys, %%nbm1;\n"
        "  mad.lo.u32 %%t2, %%phys, %%hkv, %%kvh;\n"
        "  shl.b32 %%t0, %%blk, 4; sub.s32 %%rem, %%ctx, %%t0; sub.s32 %%lorem, %%tstart, %%t0;\n"
        "  setp.le.s32 %%p0, %%lorem, 0; setp.ge.s32 %%p1, %%rem, 16; and.pred %%pfull, %%p0, %%p1;\n"
        "  mul.lo.u32 %%t0, %%grp, %d; mad.lo.u32 %%lk, %%tig, 16, %%t0;\n"
        "  ld.param.u64 %%rdkc, [p_kc]; mul.wide.u32 %%rdt, %%t2, %d; add.u64 %%rdk, %%rdkc, %%rdt;\n"
        "  cvt.u64.u32 %%rdt3, %%lk; add.u64 %%rdk, %%rdk, %%rdt3;\n"
        "  ld.param.u64 %%rdks, [p_ks]; mul.wide.u32 %%rdt2, %%t2, %d; add.u64 %%rdksb, %%rdks, %%rdt2;\n"
        "  mul.wide.u32 %%rdt3, %%grp, %d; add.u64 %%rdksb, %%rdksb, %%rdt3;\n",
        D, RT_KVQ_BLOCK * D, RT_KVQ_BLOCK * SC_ES, SC_ES);

    /* Load k_scale (unpredicated on full block, predicated on partial/window block) */
    rt_kvq_emit(b, "  @!%%pfull bra L_KSPART;\n");
    if (sc_f16) {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb]; cvt.f32.f16 %%ks0, %%uh0;\n"
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb+16]; cvt.f32.f16 %%ks1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.f32 %%ks0, [%%rdksb];\n"
            "  ld.global.nc.L2::128B.f32 %%ks1, [%%rdksb+32];\n");
    }
    rt_kvq_emit(b,
        "  setp.eq.u32 %%pk0, %%tx, %%tx; setp.eq.u32 %%pk1, %%tx, %%tx;\n"
        "  bra L_KSDONE;\n"
        "L_KSPART:\n"
        "  setp.ge.s32 %%p0, %%grp, %%lorem; setp.lt.s32 %%p1, %%grp, %%rem; and.pred %%pk0, %%p0, %%p1;\n"
        "  add.u32 %%t0, %%grp, 8;\n"
        "  setp.ge.s32 %%p0, %%t0, %%lorem; setp.lt.s32 %%p1, %%t0, %%rem; and.pred %%pk1, %%p0, %%p1;\n");
    if (sc_f16) {
        rt_kvq_emit(b,
            "  mov.b16 %%uh0, 0; @%%pk0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb]; cvt.f32.f16 %%ks0, %%uh0;\n"
            "  mov.b16 %%uh0, 0; @%%pk1 ld.global.nc.L2::128B.b16 %%uh0, [%%rdksb+16]; cvt.f32.f16 %%ks1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  mov.f32 %%ks0, 0f00000000; @%%pk0 ld.global.nc.L2::128B.f32 %%ks0, [%%rdksb];\n"
            "  mov.f32 %%ks1, 0f00000000; @%%pk1 ld.global.nc.L2::128B.f32 %%ks1, [%%rdksb+32];\n");
    }
    rt_kvq_emit(b, "L_KSDONE:\n");

    /* Stream K in 8-reg halves (ka<4>, kb<4>) -> QK^T MMA immediately (ka/kb die before V loads!) */
    if (!is_fp8) rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cone, 0x3F803F80; mov.b32 %%c4300, 0x43004300; mov.b32 %%cc300, 0xC300C300;\n");
    else rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cscale, 0x7B807B80; mov.b32 %%csign, 0x80008000;\n");
    for (int i = 0; i < 4; ++i) rt_kvq_emit(b, "  mov.f32 %%c%d, 0f00000000;\n", i);
    for (int v = 0; v < NKV; ++v) {
        rt_kvq_emit(b, "  @!%%pfull bra L_KLP%d;\n", v);
        rt_kvq_emit(b, "  ld.global.nc.L2::256B.v4.b32 {%%ka0, %%ka1, %%ka2, %%ka3}, [%%rdk+%d];\n", v * 64);
        rt_kvq_emit(b, "  ld.global.nc.L2::256B.v4.b32 {%%kb0, %%kb1, %%kb2, %%kb3}, [%%rdk+%d];\n", 8 * D + v * 64);
        rt_kvq_emit(b, "  bra L_KLD%d;\nL_KLP%d:\n", v, v);
        for (int i = 0; i < 4; ++i) {
            rt_kvq_emit(b, "  @!%%pk0 mov.b32 %%ka%d, 0; @!%%pk1 mov.b32 %%kb%d, 0;\n", i, i);
        }
        rt_kvq_emit(b, "  @%%pk0 ld.global.nc.L2::256B.v4.b32 {%%ka0, %%ka1, %%ka2, %%ka3}, [%%rdk+%d];\n", v * 64);
        rt_kvq_emit(b, "  @%%pk1 ld.global.nc.L2::256B.v4.b32 {%%kb0, %%kb1, %%kb2, %%kb3}, [%%rdk+%d];\n", 8 * D + v * 64);
        rt_kvq_emit(b, "L_KLD%d:\n", v);
        rt_kvq_emit(b,
            "  mov.u32 %%t1, %%tid.x; and.b32 %%t1, %%t1, 31; mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%t1, %d; add.u32 %%smqr, %%sa, %%t0;\n"
            "  ld.shared.v4.b32 {%%qr0, %%qr1, %%qr2, %%qr3}, [%%smqr+%d];\n"
            "  ld.shared.v4.b32 {%%qr4, %%qr5, %%qr6, %%qr7}, [%%smqr+%d];\n",
            NKV * 32, v * 32, v * 32 + 16);
        for (int jj = 0; jj < 4; ++jj) {
            char ksrc_a[16], ksrc_b[16];
            snprintf(ksrc_a, sizeof(ksrc_a), "%%ka%d", jj);
            snprintf(ksrc_b, sizeof(ksrc_b), "%%kb%d", jj);
            rt_kvq_emit_unpack4_bf16x2(b, is_fp8, ksrc_a, "%fa0", "%fa2");
            rt_kvq_emit_unpack4_bf16x2(b, is_fp8, ksrc_b, "%fa1", "%fa3");
            rt_kvq_emit(b,
                "  %s {%%c0, %%c1, %%c2, %%c3}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%qr%d, %%qr%d}, {%%c0, %%c1, %%c2, %%c3};\n",
                mma, 2 * jj, 2 * jj + 1);
        }
    }

    /* Issue FULL 128-bit v4.b32 V loads + v_scale + next block-table prefetch BEFORE softmax! */
    rt_kvq_emit(b,
        "  mul.lo.u32 %%t0, %%tig, %d; mad.lo.u32 %%lv, %%grp, %d, %%t0;\n"
        "  ld.param.u64 %%rdvc, [p_vc]; add.u64 %%rdv, %%rdvc, %%rdt; cvt.u64.u32 %%rdt3, %%lv; add.u64 %%rdv, %%rdv, %%rdt3;\n"
        "  ld.param.u64 %%rdvs, [p_vs]; add.u64 %%rdvsb, %%rdvs, %%rdt2; mul.wide.u32 %%rdt3, %%grp, %d; add.u64 %%rdvsb, %%rdvsb, %%rdt3;\n"
        "  @!%%pfull bra L_VPART0;\n", 2 * D, D / 8, SC_ES);
    for (int r = 0; r < 4; ++r) {
        if (D == 128) {
            rt_kvq_emit(b, "  ld.global.nc.L2::256B.v4.b32 ");
            rt_kvq_emit_vec(b, vn[r], 0, 4);
            rt_kvq_emit(b, ", [%%rdv+%d];\n", vrow[r] * D);
        } else {
            rt_kvq_emit(b, "  ld.global.nc.L2::256B.v2.b32 ");
            rt_kvq_emit_vec(b, vn[r], 0, 2);
            rt_kvq_emit(b, ", [%%rdv+%d];\n", vrow[r] * D);
        }
    }
    if (sc_f16) {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb]; cvt.f32.f16 %%vs0, %%uh0;\n"
            "  ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb+16]; cvt.f32.f16 %%vs1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  ld.global.nc.L2::128B.f32 %%vs0, [%%rdvsb];\n"
            "  ld.global.nc.L2::128B.f32 %%vs1, [%%rdvsb+32];\n");
    }
    rt_kvq_emit(b, "  bra L_VDONE0;\nL_VPART0:\n  shl.b32 %%t1, %%tig, 1;\n");
    for (int r = 0; r < 4; ++r) {
        rt_kvq_emit(b,
            "  add.u32 %%t0, %%t1, %d; setp.ge.s32 %%p0, %%t0, %%lorem; setp.lt.s32 %%p1, %%t0, %%rem;\n"
            "  and.pred %%pv%d, %%p0, %%p1;\n", vrow[r], r);
        for (int k = 0; k < NVR; ++k) rt_kvq_emit(b, "  mov.b32 %%%s%d, 0;\n", vn[r], k);
        if (D == 128) {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.v4.b32 ", r);
            rt_kvq_emit_vec(b, vn[r], 0, 4);
            rt_kvq_emit(b, ", [%%rdv+%d];\n", vrow[r] * D);
        } else {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.v2.b32 ", r);
            rt_kvq_emit_vec(b, vn[r], 0, 2);
            rt_kvq_emit(b, ", [%%rdv+%d];\n", vrow[r] * D);
        }
    }
    if (sc_f16) {
        rt_kvq_emit(b,
            "  mov.b16 %%uh0, 0; @%%pk0 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb]; cvt.f32.f16 %%vs0, %%uh0;\n"
            "  mov.b16 %%uh0, 0; @%%pk1 ld.global.nc.L2::128B.b16 %%uh0, [%%rdvsb+16]; cvt.f32.f16 %%vs1, %%uh0;\n");
    } else {
        rt_kvq_emit(b,
            "  mov.f32 %%vs0, 0f00000000; @%%pk0 ld.global.nc.L2::128B.f32 %%vs0, [%%rdvsb];\n"
            "  mov.f32 %%vs1, 0f00000000; @%%pk1 ld.global.nc.L2::128B.f32 %%vs1, [%%rdvsb+32];\n");
    }
    /* Prefetch next block-table entry */
    rt_kvq_emit(b,
        "L_VDONE0:\n"
        "  ld.param.u64 %%rdbt, [p_bt];\n"
        "  add.u32 %%t1, %%blk, %d; setp.lt.u32 %%p0, %%t1, %%be; add.u32 %%t0, %%bmb, %%t1;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n"
        "  ld.param.f32 %%sl2, [p_sl2];\n",
        RT_KVQ_NW);
    rt_kvq_emit(b,
        /* Factor per-token k_scale * scale * log2(e) into QK^T scores */
        "  mul.f32 %%sk0, %%sl2, %%ks0; mul.f32 %%sk1, %%sl2, %%ks1;\n"
        "  mul.f32 %%c0, %%c0, %%sk0; mul.f32 %%c1, %%c1, %%sk0;\n"
        "  mul.f32 %%c2, %%c2, %%sk1; mul.f32 %%c3, %%c3, %%sk1;\n"
        "  selp.f32 %%c0, %%c0, 0fFF800000, %%pk0; selp.f32 %%c1, %%c1, 0fFF800000, %%pk0;\n"
        "  selp.f32 %%c2, %%c2, 0fFF800000, %%pk1; selp.f32 %%c3, %%c3, 0fFF800000, %%pk1;\n"
        "  max.NaN.f32 %%mx0, %%c0, %%c2; max.NaN.f32 %%mx1, %%c1, %%c3;\n");
    for (int m = 4; m <= 16; m <<= 1) {
        rt_kvq_emit(b,
            "  shfl.sync.bfly.b32 %%tf, %%mx0, %d, 31, -1; max.NaN.f32 %%mx0, %%mx0, %%tf;\n"
            "  shfl.sync.bfly.b32 %%tf, %%mx1, %d, 31, -1; max.NaN.f32 %%mx1, %%mx1, %%tf;\n", m, m);
    }
    rt_kvq_emit(b,
        "  max.NaN.f32 %%mx0, %%mx0, %%m0; max.NaN.f32 %%mx1, %%mx1, %%m1;\n"
        "  setp.eq.f32 %%p0, %%mx0, 0fFF800000; selp.f32 %%tf, 0f00000000, %%mx0, %%p0;\n"
        "  sub.f32 %%al0, %%m0, %%tf; ex2.approx.ftz.f32 %%al0, %%al0; mov.f32 %%m0, %%mx0;\n"
        "  sub.f32 %%wp00, %%c0, %%tf; ex2.approx.ftz.f32 %%wp00, %%wp00;\n"
        "  sub.f32 %%wp10, %%c2, %%tf; ex2.approx.ftz.f32 %%wp10, %%wp10;\n"
        "  setp.eq.f32 %%p1, %%mx1, 0fFF800000; selp.f32 %%tf, 0f00000000, %%mx1, %%p1;\n"
        "  sub.f32 %%al1, %%m1, %%tf; ex2.approx.ftz.f32 %%al1, %%al1; mov.f32 %%m1, %%mx1;\n"
        "  sub.f32 %%wp01, %%c1, %%tf; ex2.approx.ftz.f32 %%wp01, %%wp01;\n"
        "  sub.f32 %%wp11, %%c3, %%tf; ex2.approx.ftz.f32 %%wp11, %%wp11;\n"
        "  mul.f32 %%l0, %%l0, %%al0; add.f32 %%l0, %%l0, %%wp00; add.f32 %%l0, %%l0, %%wp10;\n"
        "  mul.f32 %%l1, %%l1, %%al1; add.f32 %%l1, %%l1, %%wp01; add.f32 %%l1, %%l1, %%wp11;\n"
        /* Factor per-token v_scale into P weights BEFORE bf16 hi+lo staging */
        "  mul.f32 %%wp00, %%wp00, %%vs0; mul.f32 %%wp01, %%wp01, %%vs0;\n"
        "  mul.f32 %%wp10, %%wp10, %%vs1; mul.f32 %%wp11, %%wp11, %%vs1;\n"
        "  mov.u32 %%t0, %%tid.x; shr.u32 %%t0, %%t0, 5; shl.b32 %%t0, %%t0, 8; mov.u32 %%sa, sm_p; add.u32 %%sa, %%sa, %%t0;\n"
        "  shl.b32 %%t0, %%tig, 6; shl.b32 %%t1, %%grp, 1; add.u32 %%t0, %%t0, %%t1; add.u32 %%psw, %%sa, %%t0;\n"
        "  mov.b16 %%hz, 0;\n"
        "  bar.warp.sync -1;\n");
    {
        const char *pn[4] = { "wp00", "wp10", "wp01", "wp11" };
        const int po[4] = { 0, 16, 32, 48 };
        for (int k = 0; k < 4; ++k) {
            rt_kvq_emit(b,
                "  cvt.rn.bf16.f32 %%hs, %%%s; st.shared.b16 [%%psw+%d], %%hs;\n"
                "  mov.b32 %%hf, {%%hz, %%hs}; sub.f32 %%lo, %%%s, %%hf; cvt.rn.bf16.f32 %%hs, %%lo; st.shared.b16 [%%psw+%d], %%hs;\n",
                pn[k], po[k], pn[k], po[k] + RT_KVQ_NW * 256);
        }
    }
    rt_kvq_emit(b,
        "  bar.warp.sync -1;\n"
        "  shl.b32 %%t0, %%grp, 5; shl.b32 %%t1, %%tig, 2; add.u32 %%t0, %%t0, %%t1; add.u32 %%psr, %%sa, %%t0;\n"
        "  ld.shared.b32 %%bh0, [%%psr]; ld.shared.b32 %%bh1, [%%psr+16];\n"
        "  ld.shared.b32 %%bl0, [%%psr+%d]; ld.shared.b32 %%bl1, [%%psr+%d];\n",
        RT_KVQ_NW * 256, RT_KVQ_NW * 256 + 16);
    for (int mm = 0; mm < NMM; ++mm) {
        rt_kvq_emit(b,
            "  mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1; mul.f32 %%o%d, %%o%d, %%al0; mul.f32 %%o%d, %%o%d, %%al1;\n",
            mm * 4, mm * 4, mm * 4 + 1, mm * 4 + 1, mm * 4 + 2, mm * 4 + 2, mm * 4 + 3, mm * 4 + 3);
    }
    /* P @ V MMA: transpose 2x2 byte pairs via prmt from 128-bit v4.b32 V regs, unpack to bf16x2, hi+lo passes */
    if (!is_fp8) rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cone, 0x3F803F80; mov.b32 %%c4300, 0x43004300; mov.b32 %%cc300, 0xC300C300;\n");
    else rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%cscale, 0x7B807B80; mov.b32 %%csign, 0x80008000;\n");
    for (int mm = 0; mm < NMM; ++mm) {
        int r = mm >> 1;
        const char *sel = (mm & 1) ? "0x7362" : "0x5140";
        rt_kvq_emit(b,
            "  prmt.b32 %%pa, %%va%d, %%vb%d, %s;\n"
            "  prmt.b32 %%pc, %%vc%d, %%vd%d, %s;\n", r, r, sel, r, r, sel);
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, "%pa", "%fa0", "%fa1");
        rt_kvq_emit_unpack4_bf16x2(b, is_fp8, "%pc", "%fa2", "%fa3");
        rt_kvq_emit(b,
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bh0, %%bh1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n"
            "  %s {%%o%d, %%o%d, %%o%d, %%o%d}, {%%fa0, %%fa1, %%fa2, %%fa3}, {%%bl0, %%bl1}, {%%o%d, %%o%d, %%o%d, %%o%d};\n",
            mma, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3,
            mma, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3, mm * 4, mm * 4 + 1, mm * 4 + 2, mm * 4 + 3);
    }
    rt_kvq_emit(b, "  add.u32 %%blk, %%blk, %d; bra L_BLK;\nL_BLK_END:\n  bar.sync 0;\n", RT_KVQ_NW);

    /* ---- per-warp finalize ---- */
    for (int m = 4; m <= 16; m <<= 1) {
        rt_kvq_emit(b,
            "  shfl.sync.bfly.b32 %%tf, %%l0, %d, 31, -1; add.f32 %%l0, %%l0, %%tf;\n"
            "  shfl.sync.bfly.b32 %%tf, %%l1, %d, 31, -1; add.f32 %%l1, %%l1, %%tf;\n", m, m);
    }
    /* o[mm*4 + 0,2] = head 2tig at d = grp*(D/8) + 2*mm + {0,1}; o[mm*4 + 1,3] = head 2tig+1 */
    rt_kvq_emit(b,
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%w, %d; shl.b32 %%t1, %%tig, 1; mad.lo.u32 %%t0, %%t1, %d, %%t0;\n"
        "  mad.lo.u32 %%t0, %%grp, %d, %%t0; shl.b32 %%t0, %%t0, 2; add.u32 %%accw, %%sa, %%t0;\n",
        GC * D, D, D / 8);
    for (int mm = 0; mm < NMM; ++mm) {
        int off = (2 * mm) * 4;
        rt_kvq_emit(b,
            "  st.shared.v2.f32 [%%accw+%d], {%%o%d, %%o%d}; st.shared.v2.f32 [%%accw+%d], {%%o%d, %%o%d};\n",
            off, mm * 4, mm * 4 + 2, off + D * 4, mm * 4 + 1, mm * 4 + 3);
    }
    rt_kvq_emit(b,
        "  setp.eq.u32 %%plead, %%grp, 0;\n"
        "  mul.lo.u32 %%t0, %%w, %d; shl.b32 %%t1, %%tig, 1; add.u32 %%t0, %%t0, %%t1; shl.b32 %%t0, %%t0, 2;\n"
        "  mov.u32 %%sa, sm_m; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.v2.f32 [%%mwr], {%%m0, %%m1};\n"
        "  mov.u32 %%sa, sm_l; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.v2.f32 [%%mwr], {%%l0, %%l1};\n"
        "  bar.sync 0;\n"
        "  ld.param.u64 %%rdout, [p_out]; ld.param.u64 %%rdtmp, [p_tmp];\n"
        "  ld.param.u64 %%rdmp, [p_mp]; ld.param.u64 %%rdlp, [p_lp];\n"
        "  ld.param.u32 %%np, [p_np];\n", GC);

    rt_kvq_emit_merge(b, 1, D, GC);
    rt_kvq_emit(b, "L_EXIT:\n  ret;\n}\n");
    return !b->oom;
}

/* ---------------------------------------------------------------------------
 * Generated F32 CUDA-Core Decode Kernel (INT8 & OCP FP8-E4M3FN)
 *
 * Half-warp lane mapping (c = lane & 15, h = lane >> 4): each half owns 8 token rows
 * (2i + h). Lane c owns CH = D/16 contiguous elements (4 for D=64, 8 for D=128) = 1 or 2
 * u32 words per row. Exact f32 FMA with on-the-fly INT8/FP8 -> f32 dequantization.
 * ------------------------------------------------------------------------- */
static bool rt_kvq_gen_decode_f32_ptx(RtKvqBuf *b, int is_fp8, int sc_f16, int D, int GC, bool with_header) {
    if (!(D == 64 || D == 128) || !(GC == 1 || GC == 2 || GC == 4 || GC == 8) || (D == 128 && GC > 4)) return false;
    const int CH = D / 16;             /* 4 (D=64) or 8 (D=128) elements per lane per row */
    const int RW = CH / 4;             /* 1 (D=64) or 2 (D=128) u32 regs per row */
    const int NS = 8 * GC;
    const int F = (GC >= 2) ? GC / 2 : 1;
    const int GRP = 16 / GC;
    const int ALW = (GC < 4 ? 4 : GC);
    const int SC_ES = sc_f16 ? 2 : 4;
    char name[96];
    rt_kvq_kernel_name(name, sizeof(name), is_fp8, 0, sc_f16, D, GC);

    if (with_header) rt_kvq_emit(b, ".version 7.4\n.target sm_80\n.address_size 64\n\n");
    rt_kvq_emit(b,
        ".visible .entry %s(\n"
        "  .param .u64 p_out, .param .u64 p_q, .param .u64 p_kc, .param .u64 p_vc,\n"
        "  .param .u64 p_ks, .param .u64 p_vs,\n"
        "  .param .u64 p_bt, .param .u64 p_cl, .param .u64 p_tmp, .param .u64 p_mp, .param .u64 p_lp,\n"
        "  .param .u32 p_hq, .param .u32 p_hkv, .param .u32 p_g, .param .u32 p_nc,\n"
        "  .param .u32 p_mbps, .param .u32 p_nblocks, .param .u32 p_pb, .param .u32 p_np, .param .u32 p_win,\n"
        "  .param .f32 p_sl2\n"
        ")\n.maxntid %d, 1, 1\n.minnctapersm 2\n{\n", name, RT_KVQ_THREADS);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_ps[%d];\n", RT_KVQ_NW * 16 * GC * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_al[%d];\n", RT_KVQ_NW * ALW * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_acc[%d];\n", RT_KVQ_NW * GC * D * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_m[%d];\n", RT_KVQ_NW * GC * 4);
    rt_kvq_emit(b, "  .shared .align 16 .b8 sm_l[%d];\n", RT_KVQ_NW * GC * 4);
    rt_kvq_emit(b, "  .reg .pred %%p<8>, %%pb8, %%pb4, %%pb2, %%pb1, %%plead, %%pwr, %%ph0, %%pg, %%pv<8>;\n");
    rt_kvq_emit(b, "  .reg .u32 %%tx, %%lane, %%w, %%c, %%h, %%pidx, %%y, %%b, %%kvh, %%nc, %%ctx, %%nblk;\n"
                   "  .reg .u32 %%tstart, %%bstart, %%pstart, %%pend, %%pslot, %%bb, %%be, %%vp, %%win;\n"
                   "  .reg .u32 %%hq0, %%ngv, %%blk, %%blkn, %%phys, %%physn, %%rem, %%lorem, %%t0, %%t1, %%t2;\n"
                   "  .reg .u32 %%hqn, %%hkv, %%G, %%ncr, %%mbps, %%nbm1, %%mbm1, %%pb, %%np;\n"
                   "  .reg .u32 %%tk0, %%smps, %%smal, %%pswr, %%psrd, %%alwr, %%accwr, %%mwr;\n"
                   "  .reg .u32 %%e, %%g, %%d, %%sa, %%j0, %%gown, %%i0, %%row;\n");
    rt_kvq_emit(b, "  .reg .u64 %%rdout, %%rdq, %%rdkc, %%rdvc, %%rdks, %%rdvs, %%rdbt, %%rdcl, %%rdtmp, %%rdmp, %%rdlp;\n"
                   "  .reg .u64 %%rdt, %%rdt2, %%rdt3, %%rdkb, %%rdvb, %%rdksb, %%rdvsb, %%rdlane, %%rdqrow;\n");
    rt_kvq_emit(b, "  .reg .b32 %%kr<%d>, %%vr<%d>, %%ut0, %%ut1, %%ux;\n", 8 * RW, 8 * RW);
    if (!is_fp8) rt_kvq_emit(b, "  .reg .b32 %%c4b00;\n  .reg .f32 %%cbias;\n");
    else rt_kvq_emit(b, "  .reg .b32 %%czero, %%c256;\n");
    rt_kvq_emit(b, "  .reg .b16 %%uh0, %%uh1;\n");
    rt_kvq_emit(b, "  .reg .f32 %%q<%d>, %%a<%d>, %%s<%d>, %%pp<%d>, %%al<%d>, %%pf<%d>, %%df<%d>;\n",
                GC * CH, GC * CH, NS, GC, GC, F, CH);
    rt_kvq_emit(b, "  .reg .f32 %%ks<8>, %%vs<8>;\n");
    rt_kvq_emit(b, "  .reg .f32 %%mrun, %%lrun, %%mnew, %%mx, %%alpha, %%tf, %%snd, %%kp, %%rcv, %%sl2, %%M, %%L, %%A, %%wg, %%mw, %%lw, %%aw;\n");

    /* ---- prologue ---- */
    rt_kvq_emit(b,
        "  ld.param.u64 %%rdout, [p_out]; ld.param.u64 %%rdq, [p_q]; ld.param.u64 %%rdkc, [p_kc];\n"
        "  ld.param.u64 %%rdvc, [p_vc]; ld.param.u64 %%rdks, [p_ks]; ld.param.u64 %%rdvs, [p_vs];\n"
        "  ld.param.u64 %%rdbt, [p_bt]; ld.param.u64 %%rdcl, [p_cl];\n"
        "  ld.param.u64 %%rdtmp, [p_tmp]; ld.param.u64 %%rdmp, [p_mp]; ld.param.u64 %%rdlp, [p_lp];\n"
        "  ld.param.u32 %%hqn, [p_hq]; ld.param.u32 %%hkv, [p_hkv]; ld.param.u32 %%G, [p_g];\n"
        "  ld.param.u32 %%ncr, [p_nc]; ld.param.u32 %%mbps, [p_mbps]; ld.param.u32 %%nbm1, [p_nblocks];\n"
        "  ld.param.u32 %%pb, [p_pb]; ld.param.u32 %%np, [p_np]; ld.param.u32 %%win, [p_win];\n"
        "  ld.param.f32 %%sl2, [p_sl2];\n"
        "  sub.u32 %%nbm1, %%nbm1, 1; sub.u32 %%mbm1, %%mbps, 1;\n"
        "  mov.u32 %%tx, %%tid.x; and.b32 %%lane, %%tx, 31; shr.u32 %%w, %%tx, 5;\n"
        "  and.b32 %%c, %%lane, 15; shr.u32 %%h, %%lane, 4;\n"
        "  mov.u32 %%pidx, %%ctaid.x; mov.u32 %%y, %%ctaid.y; mov.u32 %%b, %%ctaid.z;\n"
        "  div.u32 %%kvh, %%y, %%ncr; mul.lo.u32 %%t0, %%kvh, %%ncr; sub.u32 %%nc, %%y, %%t0;\n"
        "  mul.wide.u32 %%rdt, %%b, 4; add.u64 %%rdt, %%rdcl, %%rdt; ld.global.nc.s32 %%ctx, [%%rdt];\n"
        "  mul.lo.u32 %%hq0, %%kvh, %%G; mul.lo.u32 %%t0, %%nc, %d; add.u32 %%hq0, %%hq0, %%t0;\n"
        "  sub.u32 %%ngv, %%G, %%t0; min.u32 %%ngv, %%ngv, %d;\n"
        "  mad.lo.u32 %%row, %%b, %%hqn, %%hq0;\n"
        /* Lane c owns contiguous CH elements: c*CH .. c*CH + CH - 1 */
        "  mul.wide.u32 %%rdqrow, %%row, %d; add.u64 %%rdqrow, %%rdq, %%rdqrow;\n"
        "  mul.wide.u32 %%rdt, %%c, %d; add.u64 %%rdqrow, %%rdqrow, %%rdt;\n",
        GC, GC, D * 4, CH * 4);
    for (int g = 0; g < GC; ++g) {
        rt_kvq_emit(b, "  setp.gt.u32 %%pg, %%ngv, %d;\n", g);
        for (int u = 0; u < CH; ++u) rt_kvq_emit(b, "  mov.f32 %%q%d, 0f00000000;\n", g * CH + u);
        for (int sub = 0; sub < CH / 4; ++sub) {
            rt_kvq_emit(b, "  @%%pg ld.global.nc.v4.f32 ");
            rt_kvq_emit_vec(b, "q", g * CH + sub * 4, 4);
            rt_kvq_emit(b, ", [%%rdqrow+%d];\n", (g * D + sub * 4) * 4);
        }
    }
    rt_kvq_emit(b,
        "  max.s32 %%ctx, %%ctx, 0; shl.b32 %%t0, %%mbps, 4; min.s32 %%ctx, %%ctx, %%t0;\n"
        "  setp.gt.u32 %%p0, %%win, 0; setp.gt.s32 %%p1, %%ctx, %%win; and.pred %%p0, %%p0, %%p1;\n"
        "  sub.s32 %%t0, %%ctx, %%win; selp.s32 %%tstart, %%t0, 0, %%p0; shr.s32 %%bstart, %%tstart, 4;\n"
        "  add.s32 %%nblk, %%ctx, 15; shr.s32 %%nblk, %%nblk, 4;\n"
        "  setp.gt.u32 %%p0, %%nblk, %%bstart; @%%p0 bra L_NONEMPTY;\n"
        "  setp.ne.u32 %%p1, %%pidx, 0; @%%p1 bra L_EXIT;\n");
    rt_kvq_emit_zero_out(b, 0, D, GC);
    rt_kvq_emit(b,
        "  bra L_EXIT;\n"
        "L_NONEMPTY:\n"
        "  div.u32 %%pstart, %%bstart, %%pb;\n"
        "  add.u32 %%pend, %%nblk, %%pb; sub.u32 %%pend, %%pend, 1; div.u32 %%pend, %%pend, %%pb;\n"
        "  setp.lt.u32 %%p0, %%pidx, %%pstart; setp.ge.u32 %%p1, %%pidx, %%pend; or.pred %%p0, %%p0, %%p1;\n"
        "  @%%p0 bra L_EXIT;\n"
        "  sub.u32 %%vp, %%pend, %%pstart; sub.u32 %%pslot, %%pidx, %%pstart;\n"
        "  mul.lo.u32 %%t0, %%pidx, %%pb; max.u32 %%bb, %%t0, %%bstart;\n"
        "  add.u32 %%t1, %%t0, %%pb; min.u32 %%be, %%t1, %%nblk;\n"
        "  add.u32 %%blk, %%bb, %%w; setp.lt.u32 %%p0, %%blk, %%be; mad.lo.u32 %%t0, %%b, %%mbps, %%blk;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n");

    /* ---- per-lane constants ---- */
    rt_kvq_emit(b,
        "  and.b32 %%t0, %%c, 8; setp.ne.u32 %%pb8, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 4; setp.ne.u32 %%pb4, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 2; setp.ne.u32 %%pb2, %%t0, 0;\n"
        "  and.b32 %%t0, %%c, 1; setp.ne.u32 %%pb1, %%t0, 0;\n");
    if (GC >= 2) rt_kvq_emit(b, "  mul.lo.u32 %%j0, %%c, %d;\n", F);
    else rt_kvq_emit(b, "  shr.u32 %%j0, %%c, 1;\n");
    rt_kvq_emit(b,
        "  shr.u32 %%gown, %%j0, 3; and.b32 %%i0, %%j0, 7;\n"
        "  shl.b32 %%tk0, %%i0, 1; add.u32 %%tk0, %%tk0, %%h;\n"
        "  mov.u32 %%sa, sm_ps; mad.lo.u32 %%smps, %%w, %d, %%sa;\n"
        "  mov.u32 %%sa, sm_al; mad.lo.u32 %%smal, %%w, %d, %%sa;\n"
        "  mad.lo.u32 %%t0, %%tk0, %d, %%gown; shl.b32 %%t0, %%t0, 2; add.u32 %%pswr, %%smps, %%t0;\n"
        "  mul.lo.u32 %%t0, %%h, %d; add.u32 %%psrd, %%smps, %%t0;\n"
        "  shl.b32 %%t0, %%gown, 2; add.u32 %%alwr, %%smal, %%t0;\n"
        "  and.b32 %%t0, %%c, %d; setp.eq.u32 %%plead, %%t0, 0; setp.eq.u32 %%ph0, %%h, 0; and.pred %%plead, %%plead, %%ph0;\n",
        16 * GC * 4, ALW * 4, GC, GC * 4, GRP - 1);
    if (GC >= 2) rt_kvq_emit(b, "  setp.eq.u32 %%pwr, %%h, %%h;\n");
    else rt_kvq_emit(b, "  not.pred %%pwr, %%pb1;\n");
    rt_kvq_emit(b,
        "  mul.wide.u32 %%rdlane, %%c, %d; mul.wide.u32 %%rdt, %%h, %d; add.u64 %%rdlane, %%rdlane, %%rdt;\n",
        CH, D);
    if (!is_fp8) rt_kvq_emit(b, "  mov.b32 %%c4b00, 0x4B000000; mov.f32 %%cbias, 0f4B000080;\n");
    else rt_kvq_emit(b, "  mov.b32 %%czero, 0; mov.b32 %%c256, 0x5C005C00;\n");
    for (int i = 0; i < GC * CH; ++i) rt_kvq_emit(b, "  mul.f32 %%q%d, %%q%d, %%sl2;\n", i, i);
    rt_kvq_emit(b, "  mov.f32 %%mrun, 0fFF800000; mov.f32 %%lrun, 0f00000000;\n");
    for (int i = 0; i < GC * CH; ++i) rt_kvq_emit(b, "  mov.f32 %%a%d, 0f00000000;\n", i);

    /* ---- block loop ---- */
    rt_kvq_emit(b,
        "L_BLK:\n"
        "  setp.ge.u32 %%p0, %%blk, %%be; @%%p0 bra L_BLK_END;\n"
        "  max.s32 %%phys, %%physn, 0; min.s32 %%phys, %%phys, %%nbm1;\n"
        "  mad.lo.u32 %%t0, %%phys, %%hkv, %%kvh;\n"
        "  mul.wide.u32 %%rdt, %%t0, %d;\n"
        "  add.u64 %%rdkb, %%rdkc, %%rdt; add.u64 %%rdkb, %%rdkb, %%rdlane;\n"
        "  add.u64 %%rdvb, %%rdvc, %%rdt; add.u64 %%rdvb, %%rdvb, %%rdlane;\n"
        "  mul.wide.u32 %%rdt2, %%t0, %d;\n"
        "  add.u64 %%rdksb, %%rdks, %%rdt2; add.u64 %%rdvsb, %%rdvs, %%rdt2;\n"
        "  shl.b32 %%t0, %%blk, 4; sub.s32 %%rem, %%ctx, %%t0; sub.s32 %%lorem, %%tstart, %%t0;\n",
        RT_KVQ_BLOCK * D, RT_KVQ_BLOCK * SC_ES);
    for (int i = 0; i < 8; ++i) {
        char ks_r[16], vs_r[16], pv_r[16];
        snprintf(ks_r, sizeof(ks_r), "%%ks%d", i);
        snprintf(vs_r, sizeof(vs_r), "%%vs%d", i);
        snprintf(pv_r, sizeof(pv_r), "%%pv%d", i);
        rt_kvq_emit(b,
            "  add.u32 %%t1, %%h, %d; setp.ge.s32 %%p0, %%t1, %%lorem; setp.lt.s32 %%p1, %%t1, %%rem;\n"
            "  and.pred %%pv%d, %%p0, %%p1;\n", 2 * i, i);
        rt_kvq_emit_load_scale(b, sc_f16, ks_r, pv_r, "%rdksb", "%t1");
        rt_kvq_emit_load_scale(b, sc_f16, vs_r, pv_r, "%rdvsb", "%t1");
    }
    /* Mask K as well as V: inactive tokens in a partially filled page need not be initialized. */
    for (int i = 0; i < 8; ++i) {
        for (int r = 0; r < RW; ++r) rt_kvq_emit(b, "  @!%%pv%d mov.b32 %%kr%d, 0;\n", i, i * RW + r);
        if (RW == 2) {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.v2.b32 {%%kr%d, %%kr%d}, [%%rdkb+%d];\n",
                        i, i * 2, i * 2 + 1, (2 * i) * D);
        } else {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.b32 %%kr%d, [%%rdkb+%d];\n", i, i, (2 * i) * D);
        }
    }
    /* V loads (predicated + zero-filled) */
    for (int i = 0; i < 8; ++i) {
        for (int r = 0; r < RW; ++r) rt_kvq_emit(b, "  mov.b32 %%vr%d, 0;\n", i * RW + r);
        if (RW == 2) {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.v2.b32 {%%vr%d, %%vr%d}, [%%rdvb+%d];\n",
                        i, i * 2, i * 2 + 1, (2 * i) * D);
        } else {
            rt_kvq_emit(b, "  @%%pv%d ld.global.nc.L2::256B.b32 %%vr%d, [%%rdvb+%d];\n", i, i, (2 * i) * D);
        }
    }
    /* Prefetch next block-table entry */
    rt_kvq_emit(b,
        "  add.u32 %%blkn, %%blk, %d; setp.lt.u32 %%p0, %%blkn, %%be; mad.lo.u32 %%t0, %%b, %%mbps, %%blkn;\n"
        "  mul.wide.u32 %%rdt, %%t0, 4; add.u64 %%rdt, %%rdbt, %%rdt; @%%p0 ld.global.nc.s32 %%physn, [%%rdt];\n",
        RT_KVQ_NW);
    /* QK^T partials + per-row k_scale */
    for (int i = 0; i < 8; ++i) {
        for (int r = 0; r < RW; ++r) {
            char src[16], f0[16], f1[16], f2[16], f3[16];
            snprintf(src, sizeof(src), "%%kr%d", i * RW + r);
            snprintf(f0, sizeof(f0), "%%df%d", r * 4);
            snprintf(f1, sizeof(f1), "%%df%d", r * 4 + 1);
            snprintf(f2, sizeof(f2), "%%df%d", r * 4 + 2);
            snprintf(f3, sizeof(f3), "%%df%d", r * 4 + 3);
            rt_kvq_emit_unpack4_f32(b, is_fp8, src, f0, f1, f2, f3);
        }
        for (int g = 0; g < GC; ++g) {
            for (int e = 0; e < CH; ++e) {
                if (e == 0) rt_kvq_emit(b, "  mul.f32 %%s%d, %%q%d, %%df%d;\n", g * 8 + i, g * CH + e, e);
                else rt_kvq_emit(b, "  fma.rn.f32 %%s%d, %%q%d, %%df%d, %%s%d;\n", g * 8 + i, g * CH + e, e, g * 8 + i);
            }
            rt_kvq_emit(b, "  mul.f32 %%s%d, %%s%d, %%ks%d;\n", g * 8 + i, g * 8 + i, i);
        }
    }
    /* Recursive-halving reduction over 16 lanes of each half-warp */
    {
        int cnt = NS;
        const int masks[4] = { 8, 4, 2, 1 };
        const char *bits[4] = { "%pb8", "%pb4", "%pb2", "%pb1" };
        for (int st = 0; st < 4 && cnt >= 2; ++st) {
            int half = cnt / 2;
            for (int idx = 0; idx < half; ++idx) {
                rt_kvq_emit(b,
                    "  selp.f32 %%snd, %%s%d, %%s%d, %s; selp.f32 %%kp, %%s%d, %%s%d, %s;\n"
                    "  shfl.sync.bfly.b32 %%rcv, %%snd, %d, 31, -1; add.f32 %%s%d, %%kp, %%rcv;\n",
                    idx, idx + half, bits[st], idx + half, idx, bits[st], masks[st], idx);
            }
            cnt = half;
            if (cnt == 1 && st < 3) {
                for (int s2 = st + 1; s2 < 4; ++s2) {
                    rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%rcv, %%s0, %d, 31, -1; add.f32 %%s0, %%s0, %%rcv;\n", masks[s2]);
                }
                break;
            }
        }
    }
    /* Mask (both sliding-window lo_rem and upper rem) + block max */
    for (int f = 0; f < F; ++f) {
        rt_kvq_emit(b,
            "  add.u32 %%t1, %%tk0, %d; setp.ge.s32 %%p0, %%t1, %%lorem; setp.lt.s32 %%p1, %%t1, %%rem;\n"
            "  and.pred %%p1, %%p0, %%p1; selp.f32 %%s%d, %%s%d, 0fFF800000, %%p1;\n",
            2 * f, f, f);
    }
    rt_kvq_emit(b, "  mov.f32 %%mx, %%s0;\n");
    for (int f = 1; f < F; ++f) rt_kvq_emit(b, "  max.NaN.f32 %%mx, %%mx, %%s%d;\n", f);
    for (int m = (GC == 1 ? 2 : 1); m < GRP; m <<= 1) {
        rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%tf, %%mx, %d, 31, -1; max.NaN.f32 %%mx, %%mx, %%tf;\n", m);
    }
    rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%tf, %%mx, 16, 31, -1; max.NaN.f32 %%mx, %%mx, %%tf;\n");
    rt_kvq_emit(b,
        "  max.NaN.f32 %%mnew, %%mrun, %%mx;\n"
        "  setp.eq.f32 %%p0, %%mnew, 0fFF800000; selp.f32 %%mx, 0f00000000, %%mnew, %%p0;\n"
        "  sub.f32 %%tf, %%mrun, %%mx; ex2.approx.ftz.f32 %%alpha, %%tf;\n"
        "  mul.f32 %%lrun, %%lrun, %%alpha; mov.f32 %%mrun, %%mnew;\n");
    for (int f = 0; f < F; ++f) {
        rt_kvq_emit(b, "  sub.f32 %%tf, %%s%d, %%mx; ex2.approx.ftz.f32 %%pf%d, %%tf; add.f32 %%lrun, %%lrun, %%pf%d;\n", f, f, f);
    }
    rt_kvq_emit(b, "  bar.warp.sync -1;\n");
    for (int f = 0; f < F; ++f) rt_kvq_emit(b, "  @%%pwr st.shared.f32 [%%pswr+%d], %%pf%d;\n", f * 8 * GC, f);
    rt_kvq_emit(b, "  @%%plead st.shared.f32 [%%alwr], %%alpha;\n  bar.warp.sync -1;\n");
    if (GC >= 4) {
        for (int k = 0; k < GC / 4; ++k) {
            rt_kvq_emit(b, "  ld.shared.v4.f32 ");
            rt_kvq_emit_vec(b, "al", 4 * k, 4);
            rt_kvq_emit(b, ", [%%smal+%d];\n", 16 * k);
        }
    } else if (GC == 2) {
        rt_kvq_emit(b, "  ld.shared.v2.f32 {%%al0, %%al1}, [%%smal];\n");
    } else {
        rt_kvq_emit(b, "  ld.shared.f32 %%al0, [%%smal];\n");
    }
    for (int g = 0; g < GC; ++g)
        for (int e = 0; e < CH; ++e) rt_kvq_emit(b, "  mul.f32 %%a%d, %%a%d, %%al%d;\n", g * CH + e, g * CH + e, g);
    /* P @ V with per-row v_scale folded into pp */
    for (int i = 0; i < 8; ++i) {
        int poff = i * 2 * GC * 4;
        if (GC >= 4) {
            for (int k = 0; k < GC / 4; ++k) {
                rt_kvq_emit(b, "  ld.shared.v4.f32 ");
                rt_kvq_emit_vec(b, "pp", 4 * k, 4);
                rt_kvq_emit(b, ", [%%psrd+%d];\n", poff + 16 * k);
            }
        } else if (GC == 2) {
            rt_kvq_emit(b, "  ld.shared.v2.f32 {%%pp0, %%pp1}, [%%psrd+%d];\n", poff);
        } else {
            rt_kvq_emit(b, "  ld.shared.f32 %%pp0, [%%psrd+%d];\n", poff);
        }
        for (int g = 0; g < GC; ++g) rt_kvq_emit(b, "  mul.f32 %%pp%d, %%pp%d, %%vs%d;\n", g, g, i);
        for (int r = 0; r < RW; ++r) {
            char src[16], f0[16], f1[16], f2[16], f3[16];
            snprintf(src, sizeof(src), "%%vr%d", i * RW + r);
            snprintf(f0, sizeof(f0), "%%df%d", r * 4);
            snprintf(f1, sizeof(f1), "%%df%d", r * 4 + 1);
            snprintf(f2, sizeof(f2), "%%df%d", r * 4 + 2);
            snprintf(f3, sizeof(f3), "%%df%d", r * 4 + 3);
            rt_kvq_emit_unpack4_f32(b, is_fp8, src, f0, f1, f2, f3);
        }
        for (int g = 0; g < GC; ++g) {
            for (int e = 0; e < CH; ++e) {
                rt_kvq_emit(b, "  fma.rn.f32 %%a%d, %%pp%d, %%df%d, %%a%d;\n", g * CH + e, g, e, g * CH + e);
            }
        }
    }
    rt_kvq_emit(b, "  mov.u32 %%blk, %%blkn; bra L_BLK;\nL_BLK_END:\n");

    /* ---- per-warp finalize ---- */
    for (int m = (GC == 1 ? 2 : 1); m < GRP; m <<= 1) {
        rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%tf, %%lrun, %d, 31, -1; add.f32 %%lrun, %%lrun, %%tf;\n", m);
    }
    rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%tf, %%lrun, 16, 31, -1; add.f32 %%lrun, %%lrun, %%tf;\n");
    for (int i = 0; i < GC * CH; ++i) {
        rt_kvq_emit(b, "  shfl.sync.bfly.b32 %%tf, %%a%d, 16, 31, -1; add.f32 %%a%d, %%a%d, %%tf;\n", i, i, i);
    }
    rt_kvq_emit(b,
        "  mov.u32 %%sa, sm_acc; mul.lo.u32 %%t0, %%w, %d; mad.lo.u32 %%t0, %%c, %d, %%t0; shl.b32 %%t0, %%t0, 2; add.u32 %%accwr, %%sa, %%t0;\n",
        GC * D, CH);
    for (int g = 0; g < GC; ++g) {
        for (int sub = 0; sub < CH / 4; ++sub) {
            rt_kvq_emit(b, "  @%%ph0 st.shared.v4.f32 [%%accwr+%d], ", (g * D + sub * 4) * 4);
            rt_kvq_emit_vec(b, "a", g * CH + sub * 4, 4);
            rt_kvq_emit(b, ";\n");
        }
    }
    rt_kvq_emit(b,
        "  mad.lo.u32 %%t0, %%w, %d, %%gown; shl.b32 %%t0, %%t0, 2;\n"
        "  mov.u32 %%sa, sm_m; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.f32 [%%mwr], %%mrun;\n"
        "  mov.u32 %%sa, sm_l; add.u32 %%mwr, %%sa, %%t0; @%%plead st.shared.f32 [%%mwr], %%lrun;\n"
        "  bar.sync 0;\n", GC);

    rt_kvq_emit_merge(b, 0, D, GC);
    rt_kvq_emit(b, "L_EXIT:\n  ret;\n}\n");
    return !b->oom;
}

#ifndef RT_KVQ_GEN_ONLY

/* ---------------------------------------------------------------------------
 * Runtime state (owned through st->cu.kv_quant, torn down by rt_cuda_shutdown)
 * ------------------------------------------------------------------------- */
/* An eager split-KV buffer belongs to one stream and is never captured. */
typedef struct {
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
} RtKvqStreamWs;

typedef struct {
    CUmodule base_mod;
    CUfunction fn_w_int8_d64;
    CUfunction fn_w_int8_d128;
    CUfunction fn_w_fp8_d64;
    CUfunction fn_w_fp8_d128;
    CUfunction fn_reduce_f32;
    CUfunction fn_reduce_bf16;
    CUmodule dec_mod[RT_KVQ_NVAR];
    CUfunction dec_fn[RT_KVQ_NVAR];
    RtKvqStreamWs sws[RT_MAX_STREAMS + 1];
    int n_sws;
    int num_sms;
} RtKvQuantState;

typedef struct {
    int G, GC, NC, PB, NP;
    size_t ws_bytes;
    uint64_t ctas;
} RtKvqPlan;

static void rt_cuda_kv_quant_teardown(RtState *st) {
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    if (!kv) return;
    if (st->cu.loaded) {
        for (int i = 0; i < RT_KVQ_NVAR; ++i) {
            if (kv->dec_mod[i]) st->cu.cuModuleUnload(kv->dec_mod[i]);
        }
        if (kv->base_mod) st->cu.cuModuleUnload(kv->base_mod);
        if (st->cu.cuMemFree_v2) {
            for (int s = 0; s < kv->n_sws; ++s) {
                if (kv->sws[s].ws) st->cu.cuMemFree_v2(kv->sws[s].ws);
            }
        }
    }
    free(kv);
    st->cu.kv_quant = NULL;
}

static void rt_kvq_set_err(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
}

static int rt_kvq_query_sms(RtState *st) {
    int sms = 0;
    if (st->is_cuda && st->cu.loaded && st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&sms, 16, st->cu.dev) == CUDA_SUCCESS &&
        sms > 0 && sms < 4096) {
        return sms;
    }
    return 108;
}

static RtKvQuantState *rt_kvq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_kvq_set_err(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
    if (kv && kv->base_mod) return kv;
    if (st->cu.is_capturing) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "kv_quant module must be loaded before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    if (!kv) {
        kv = (RtKvQuantState *)calloc(1, sizeof(*kv));
        if (!kv) { rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant state alloc failed"); return NULL; }
        st->cu.kv_quant = kv;
    }
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5, 6 };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_KV_QUANT_PTX, 2, opts, vals);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(kv_quant) failed: %d %.160s", r, jit_log);
        return NULL;
    }
    bool ok = true;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_int8_d64, mod, "alien_paged_kv_write_int8_d64") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_int8_d128, mod, "alien_paged_kv_write_int8_d128") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d64, mod, "alien_paged_kv_write_fp8_d64") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_w_fp8_d128, mod, "alien_paged_kv_write_fp8_d128") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_reduce_f32, mod, "alien_kvq_reduce_f32") == CUDA_SUCCESS;
    ok = ok && st->cu.cuModuleGetFunction(&kv->fn_reduce_bf16, mod, "alien_kvq_reduce_bf16") == CUDA_SUCCESS;
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(kv_quant) failed");
        return NULL;
    }
    kv->base_mod = mod;
    kv->num_sms = rt_kvq_query_sms(st);
    return kv;
}

static CUfunction rt_kvq_ensure_decode(RtState *st, RtKvQuantState *kv, int is_fp8, int out_bf16,
                                       int sc_f16, int D, int GC,
                                       char *errcode, char *errbuf, size_t errsz) {
    int vi = rt_kvq_variant_idx(is_fp8, out_bf16, sc_f16, D, GC);
    if (vi < 0 || vi >= RT_KVQ_NVAR) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "bad kv_quant decode variant");
        return NULL;
    }
    if (kv->dec_fn[vi]) return kv->dec_fn[vi];
    if (st->cu.is_capturing) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "kv_quant decode variant must be JIT-compiled before CGRAPH_BEGIN (run one eager step first)");
        return NULL;
    }
    RtKvqBuf buf = { NULL, 0, 0, false };
    bool gen_ok = out_bf16 ? rt_kvq_gen_decode_mma_ptx(&buf, is_fp8, sc_f16, D, true)
                           : rt_kvq_gen_decode_f32_ptx(&buf, is_fp8, sc_f16, D, GC, true);
    if (!gen_ok) {
        free(buf.p);
        rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant decode PTX generation failed");
        return NULL;
    }
    char jit_log[2048];
    jit_log[0] = '\0';
    CUjit_option opts[2] = { 5, 6 };
    void *vals[2] = { jit_log, (void *)(uintptr_t)sizeof(jit_log) };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, buf.p, 2, opts, vals);
    free(buf.p);
    if (r != CUDA_SUCCESS || !mod) {
        jit_log[sizeof(jit_log) - 1] = '\0';
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "kv_quant decode JIT failed: %d %.160s", r, jit_log);
        return NULL;
    }
    char name[96];
    rt_kvq_kernel_name(name, sizeof(name), is_fp8, out_bf16, sc_f16, D, GC);
    CUfunction fn = NULL;
    if (st->cu.cuModuleGetFunction(&fn, mod, name) != CUDA_SUCCESS || !fn) {
        st->cu.cuModuleUnload(mod);
        rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "cuModuleGetFunction(kv_quant decode) failed");
        return NULL;
    }
    kv->dec_mod[vi] = mod;
    kv->dec_fn[vi] = fn;
    return fn;
}

/* True while stream s can still receive work: the session stream, the S11 default/comm streams or
 * a live user stream. STREAM_FREE synchronizes a stream before destroying it. */
static bool rt_kvq_stream_live(const RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || (ss->has_comm_stream && s == ss->comm_stream)) return true;
    for (int i = 0; i < RT_MAX_STREAMS; ++i) {
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    }
    return false;
}

/* Size classes keep workspace growth logarithmic, including during a capture. */
static size_t rt_kvq_ws_capacity(size_t need) {
    size_t alloc = (size_t)1 << 20;
    while (alloc < need && alloc <= SIZE_MAX / 2u) alloc *= 2u;
    return alloc < need ? need : alloc;
}

/* KV quant and LoRA use distinct, graph-private allocations. Replays can overlap eager
 * work or another executable on any stream; old sizes stay pinned until CGRAPH_FREE. */
static CUdeviceptr rt_ml_capture_ws(RtState *st, int gid, CudaPoolEntry *ws, size_t need) {
    if (ws->dev_ptr && need <= ws->alloc_bytes) return ws->dev_ptr;
    RtCudaGraph *cg = &st->cgraphs[gid];
    size_t capacity = rt_kvq_ws_capacity(need);
    if (!st->cu.cuThreadExchangeStreamCaptureMode || !rt_cgraph_pin(st, gid, 0, capacity)) return 0;
    CUdeviceptr ptr = 0;
    if (rt_cuda_mem_alloc_cap_safe(st, &ptr, capacity) != CUDA_SUCCESS || !ptr) {
        size_t exact = rt_cuda_align_alloc(need);
        if (exact >= capacity || rt_cuda_mem_alloc_cap_safe(st, &ptr, exact) != CUDA_SUCCESS || !ptr) {
            cg->n_pinned_pool--;
            return 0;
        }
        capacity = exact;
    }
    *ws = (CudaPoolEntry){ .dev_ptr = ptr, .alloc_bytes = capacity };
    cg->pinned_pool[cg->n_pinned_pool - 1] = *ws;
    st->cuda_allocs++;
    return ptr;
}

/* STREAM_FREE drains its work before destroying the stream. Release its eager storage. */
static bool rt_kvq_reclaim_dead_streams(RtState *st, RtKvQuantState *kv) {
    for (int s = 0; s < kv->n_sws;) {
        RtKvqStreamWs *sw = &kv->sws[s];
        if (rt_kvq_stream_live(st, sw->stream)) {
            ++s;
            continue;
        }
        if (sw->ws && st->cu.cuMemFree_v2(sw->ws) != CUDA_SUCCESS) return false;
        *sw = kv->sws[--kv->n_sws];
    }
    return true;
}

/* Eager work shares scratch only with earlier work on the same stream. */
static CUdeviceptr rt_kvq_ensure_ws(RtState *st, RtKvQuantState *kv, size_t need,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid == 0) {
            for (int s = 0; s < kv->n_sws; ++s) {
                if (kv->sws[s].stream == st->cu.stream && kv->sws[s].ws && kv->sws[s].ws_bytes >= need)
                    return kv->sws[s].ws;
            }
        }
        CUdeviceptr ptr = (gid > 0 && gid < RT_MAX_CGRAPHS)
            ? rt_ml_capture_ws(st, gid, &st->cgraphs[gid].kv_quant_ws, need) : 0;
        if (!ptr) rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant graph workspace unavailable");
        return ptr;
    }
    RtKvqStreamWs *sw = NULL;
    for (int s = 0; s < kv->n_sws; ++s) {
        if (kv->sws[s].stream == st->cu.stream) { sw = &kv->sws[s]; break; }
    }
    if (!sw) {
        if (!rt_kvq_reclaim_dead_streams(st, kv)) {
            st->poisoned = true;
            rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "kv_quant workspace release failed");
            return 0;
        }
        if ((size_t)kv->n_sws >= sizeof(kv->sws) / sizeof(kv->sws[0])) {
            rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant per-stream workspace table full");
            return 0;
        }
        sw = &kv->sws[kv->n_sws++];
        *sw = (RtKvqStreamWs){ .stream = st->cu.stream };
    }
    if (sw->ws && need <= sw->ws_bytes) return sw->ws;
    if (sw->ws) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS || st->cu.cuMemFree_v2(sw->ws) != CUDA_SUCCESS) {
            st->poisoned = true;
            rt_kvq_set_err(errcode, "ERR_CUDA", errbuf, errsz, "kv_quant workspace release failed");
            return 0;
        }
        sw->ws = 0;
        sw->ws_bytes = 0;
    }
    size_t alloc = rt_kvq_ws_capacity(need);
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, alloc) != CUDA_SUCCESS || !ptr) {
        alloc = need;
        if (st->cu.cuMemAlloc_v2(&ptr, alloc) != CUDA_SUCCESS || !ptr) {
            rt_kvq_set_err(errcode, "ERR_OOM", errbuf, errsz, "kv_quant workspace cuMemAlloc failed");
            return 0;
        }
    }
    sw->ws = ptr;
    sw->ws_bytes = alloc;
    return ptr;
}

static int rt_kvq_next_pow2(int x) {
    int p = 1;
    while (p < x) p <<= 1;
    return p;
}

static bool rt_kvq_make_plan(int out_bf16, int B, int Hq, int Hkv, int D, int mbps, int num_sms, int pb_override,
                             RtKvqPlan *pl) {
    if (B <= 0 || B > 65535 || Hq <= 0 || Hkv <= 0 || Hkv > 65535 || mbps <= 0 || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128) || pb_override < 0 || num_sms <= 0) return false;
    if ((int64_t)B * Hq > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_KVQ_BLOCK > (int64_t)INT32_MAX) return false;
    int G = Hq / Hkv;
    int gcmax = out_bf16 ? 8 : ((D == 128) ? 4 : 8);
    int GC = out_bf16 ? 8 : rt_kvq_next_pow2(G < gcmax ? G : gcmax);
    int64_t nc64 = ((int64_t)G + (int64_t)GC - 1) / (int64_t)GC;
    if (nc64 <= 0 || (int64_t)Hkv * nc64 > 65535) return false;
    int NC = (int)nc64;
    int64_t units = (int64_t)B * (int64_t)Hkv * (int64_t)NC;
    int PB;
    if (pb_override > 0) {
        PB = pb_override;
    } else if (units >= (int64_t)(out_bf16 ? 4 : 3) * num_sms || mbps <= 8) {
        PB = mbps;
    } else if (out_bf16 && D == 128) {
        /* 2-warp D-split (64 threads, 3.5 KB SMEM, <=64 regs -> 16 CTAs/SM = 32 warps/SM on A100!):
         * 10*num_sms hits exact 1,024-CTA single-wave saturation with low Stage-2 reduce overhead. */
        int64_t wave = (int64_t)10 * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        int64_t min_pb = (units <= 16 && mbps <= 128) ? 4 : 8;
        if (pb < min_pb) pb = min_pb;
        PB = (int)pb;
    } else {
        int64_t wave = (int64_t)(out_bf16 ? 5 : 3) * num_sms;
        int64_t np_want = wave / units;
        if (np_want < 1 || (units * np_want * 10 < wave * 8 && mbps >= 64)) {
            np_want = (2 * wave) / units;
        }
        if (np_want < 1) np_want = 1;
        int64_t pb = (mbps + np_want - 1) / np_want;
        int64_t min_pb = 8;
        if (pb < min_pb) pb = min_pb;
        pb = (pb + RT_KVQ_NW - 1) / RT_KVQ_NW * RT_KVQ_NW;
        PB = (int)pb;
    }
    if (PB > mbps) PB = mbps;
    if (((int64_t)mbps + PB - 1) / PB > RT_KVQ_MAX_PARTS) {
        PB = (int)(((int64_t)mbps + RT_KVQ_MAX_PARTS - 1) / RT_KVQ_MAX_PARTS);
    }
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
static bool rt_paged_kv_write_quant(RtState *st, int is_fp8, RtSlot *kn, RtSlot *vn,
                                    RtSlot *kc, RtSlot *vc, RtSlot *ks, RtSlot *vs, RtSlot *slots,
                                    int Hkv, int D, int bs,
                                    char *errcode, char *errbuf, size_t errsz) {
    const char *vname = is_fp8 ? "PAGED_KV_WRITE_FP8" : "PAGED_KV_WRITE_INT8";
    RtKvQuantState *kv = rt_kvq_ensure(st, errcode, errbuf, errsz);
    if (!kv) return false;
    if (!kn || !vn || !kc || !vc || !ks || !vs || !slots ||
        !kn->is_cuda || !vn->is_cuda || !kc->is_cuda || !vc->is_cuda ||
        !ks->is_cuda || !vs->is_cuda || !slots->is_cuda) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: bad handle");
        return false;
    }
    if (kn->dtype != vn->dtype || (kn->dtype != DT_F32 && kn->dtype != DT_BF16) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32) ||
        slots->dtype != DT_I32) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "%s: k/v_new must be f32|bf16, k/v_cache u8, k/v_scales f16|f32, slot_mapping i32", vname);
        }
        return false;
    }
    if (Hkv <= 0 || !(D == 64 || D == 128) || bs <= 0 || Hkv > 65536 || bs > 65536) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: requires D in {64,128}, H_kv/bs > 0");
        return false;
    }
    int64_t row = (int64_t)Hkv * D;
    int64_t tile = row * bs;
    int64_t sc_tile = (int64_t)Hkv * bs;
    if (kn->numel % row != 0 || vn->numel != kn->numel || kc->numel % tile != 0 || vc->numel != kc->numel) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: KV shape mismatch");
        return false;
    }
    int64_t ntok = kn->numel / row;
    int64_t nblocks = kc->numel / tile;
    if (ks->numel != nblocks * sc_tile || vs->numel != nblocks * sc_tile) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: scale shape mismatch (need num_blocks*H_kv*block_size)");
        return false;
    }
    if (kn->dev_ptr == kc->dev_ptr || kn->dev_ptr == vc->dev_ptr ||
        kn->dev_ptr == ks->dev_ptr || kn->dev_ptr == vs->dev_ptr ||
        vn->dev_ptr == kc->dev_ptr || vn->dev_ptr == vc->dev_ptr ||
        vn->dev_ptr == ks->dev_ptr || vn->dev_ptr == vs->dev_ptr ||
        slots->dev_ptr == kc->dev_ptr || slots->dev_ptr == vc->dev_ptr ||
        slots->dev_ptr == ks->dev_ptr || slots->dev_ptr == vs->dev_ptr ||
        kc->dev_ptr == vc->dev_ptr || ks->dev_ptr == vs->dev_ptr ||
        ks->dev_ptr == kc->dev_ptr || ks->dev_ptr == vc->dev_ptr ||
        vs->dev_ptr == kc->dev_ptr || vs->dev_ptr == vc->dev_ptr) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: input/cache/scale/slot buffers must be distinct");
        return false;
    }
    if (slots->numel < ntok || ntok * Hkv > (int64_t)INT32_MAX ||
        nblocks * Hkv > (int64_t)INT32_MAX || nblocks * bs > (int64_t)INT32_MAX) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_WRITE_{INT8,FP8}: slot_mapping too short or sizes overflow");
        return false;
    }
    if (ntok == 0) return true;
    uint32_t u_ntok = (uint32_t)ntok, u_hkv = (uint32_t)Hkv, u_bs = (uint32_t)bs;
    uint32_t u_nslots = (uint32_t)(nblocks * bs);
    uint32_t u_in_bf16 = (kn->dtype == DT_BF16) ? 1u : 0u;
    uint32_t u_sc_f16 = (ks->dtype == DT_F16) ? 1u : 0u;
    CUdeviceptr p0 = kn->dev_ptr, p1 = vn->dev_ptr, p2 = kc->dev_ptr, p3 = vc->dev_ptr;
    CUdeviceptr p4 = ks->dev_ptr, p5 = vs->dev_ptr, p6 = slots->dev_ptr;
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &p5, &p6,
                         &u_ntok, &u_hkv, &u_bs, &u_nslots, &u_in_bf16, &u_sc_f16 };
    CUfunction fn = is_fp8 ? ((D == 128) ? kv->fn_w_fp8_d128 : kv->fn_w_fp8_d64)
                           : ((D == 128) ? kv->fn_w_int8_d128 : kv->fn_w_int8_d64);
    uint64_t total_warps = (uint64_t)ntok * (uint64_t)Hkv;
    uint64_t gx = (total_warps + 3u) / 4u;
    uint64_t gmax = (uint64_t)kv->num_sms * 32u;
    if (gx > gmax) gx = gmax;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)gx, 1u, 1u, 128u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", vname, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_paged_attn_decode_quant(RtState *st, int is_fp8, RtSlot *out, RtSlot *q,
                                       RtSlot *kc, RtSlot *vc, RtSlot *ks, RtSlot *vs,
                                       RtSlot *bt, RtSlot *cl, int B, int Hq, int Hkv, int D, int bs,
                                       int mbps, float scale, int pb_override, int window_size,
                                       char *errcode, char *errbuf, size_t errsz) {
    const char *vname = is_fp8 ? "PAGED_ATTN_DECODE_FP8" : "PAGED_ATTN_DECODE_INT8";
    RtKvQuantState *kv = rt_kvq_ensure(st, errcode, errbuf, errsz);
    if (!kv) return false;
    if (!out || !q || !kc || !vc || !ks || !vs || !bt || !cl ||
        !out->is_cuda || !q->is_cuda || !kc->is_cuda || !vc->is_cuda ||
        !ks->is_cuda || !vs->is_cuda || !bt->is_cuda || !cl->is_cuda) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad handle");
        return false;
    }
    if (q->dtype != out->dtype || (q->dtype != DT_F32 && q->dtype != DT_BF16) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32) ||
        bt->dtype != DT_I32 || cl->dtype != DT_I32) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "%s: out/q must share f32|bf16; k/v_cache u8; k/v_scales f16|f32; tables/lens i32", vname);
        }
        return false;
    }
    if (bs != RT_KVQ_BLOCK || !(D == 64 || D == 128) || B <= 0 || B > 65535 || Hkv <= 0 || Hq <= 0 ||
        (Hq % Hkv) != 0 || mbps <= 0 || pb_override < 0 || window_size < 0 || !isfinite(scale)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                       "PAGED_ATTN_DECODE_{INT8,FP8}: requires block_size=16, D in {64,128}, H_q%H_kv==0, window>=0");
        return false;
    }
    if (out->dev_ptr == q->dev_ptr || out->dev_ptr == kc->dev_ptr || out->dev_ptr == vc->dev_ptr ||
        out->dev_ptr == ks->dev_ptr || out->dev_ptr == vs->dev_ptr || out->dev_ptr == bt->dev_ptr ||
        out->dev_ptr == cl->dev_ptr) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: out must not alias an input");
        return false;
    }
    int64_t qn = (int64_t)B * Hq * D;
    int64_t tile = (int64_t)Hkv * RT_KVQ_BLOCK * D;
    int64_t sc_tile = (int64_t)Hkv * RT_KVQ_BLOCK;
    if (q->numel != qn || out->numel != qn || kc->numel % tile != 0 || kc->numel == 0 || vc->numel != kc->numel ||
        bt->numel < (int64_t)B * mbps || cl->numel < B) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: shape mismatch");
        return false;
    }
    int64_t nblocks = kc->numel / tile;
    if (ks->numel != nblocks * sc_tile || vs->numel != nblocks * sc_tile) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: scale shape mismatch");
        return false;
    }
    if (nblocks * Hkv > (int64_t)INT32_MAX || (int64_t)B * mbps > (int64_t)INT32_MAX ||
        (int64_t)mbps * RT_KVQ_BLOCK > (int64_t)INT32_MAX) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: sizes overflow 32-bit block/seq indexing");
        return false;
    }
    int out_bf16 = (q->dtype == DT_BF16) ? 1 : 0;
    int sc_f16 = (ks->dtype == DT_F16) ? 1 : 0;
    RtKvqPlan pl;
    if (!rt_kvq_make_plan(out_bf16, B, Hq, Hkv, D, mbps, kv->num_sms, pb_override, &pl)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad plan");
        return false;
    }
    if ((int64_t)Hkv * pl.NC > 65535) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: grid too large");
        return false;
    }
    CUfunction fn = rt_kvq_ensure_decode(st, kv, is_fp8, out_bf16, sc_f16, D, pl.GC, errcode, errbuf, errsz);
    if (!fn) return false;
    CUdeviceptr tmp = 0, mp = 0, lp = 0;
    if (pl.NP > 1) {
        tmp = rt_kvq_ensure_ws(st, kv, pl.ws_bytes, errcode, errbuf, errsz);
        if (!tmp) return false;
        size_t nml = (size_t)B * (size_t)Hq * (size_t)pl.NP;
        mp = tmp + (CUdeviceptr)(nml * (size_t)D * 4u);
        lp = mp + (CUdeviceptr)(nml * 4u);
    }
    uint32_t u_hq = (uint32_t)Hq, u_hkv = (uint32_t)Hkv, u_g = (uint32_t)pl.G, u_nc = (uint32_t)pl.NC;
    uint32_t u_mbps = (uint32_t)mbps, u_nb = (uint32_t)nblocks, u_pb = (uint32_t)pl.PB, u_np = (uint32_t)pl.NP;
    uint32_t u_win = (uint32_t)window_size;
    float sl2 = scale * 1.4426950408889634f;
    if (!isfinite(sl2)) {
        rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: scale out of range");
        return false;
    }
    CUdeviceptr p_out = out->dev_ptr, p_q = q->dev_ptr, p_kc = kc->dev_ptr, p_vc = vc->dev_ptr;
    CUdeviceptr p_ks = ks->dev_ptr, p_vs = vs->dev_ptr, p_bt = bt->dev_ptr, p_cl = cl->dev_ptr;
    void *params[21] = { &p_out, &p_q, &p_kc, &p_vc, &p_ks, &p_vs, &p_bt, &p_cl, &tmp, &mp, &lp,
                         &u_hq, &u_hkv, &u_g, &u_nc, &u_mbps, &u_nb, &u_pb, &u_np, &u_win, &sl2 };
    unsigned int dec_threads = (out_bf16 && D == 128) ? 64u : (unsigned int)RT_KVQ_THREADS;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)pl.NP, (unsigned int)(Hkv * pl.NC), (unsigned int)B,
                                       dec_threads, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", vname, r);
        return false;
    }
    st->cuda_launches++;
    if (pl.NP > 1) {
        uint32_t u_d = (uint32_t)D;
        void *rparams[11] = { &p_out, &tmp, &mp, &lp, &p_cl, &u_hq, &u_d, &u_np, &u_pb, &u_mbps, &u_win };
        r = st->cu.cuLaunchKernel(out_bf16 ? kv->fn_reduce_bf16 : kv->fn_reduce_f32, (unsigned int)Hq, (unsigned int)B, 1u,
                                  256u, 1u, 1u, 0, st->cu.stream, rparams, NULL);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s reduce launch failed: %d", vname, r);
            return false;
        }
        st->cuda_launches++;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * RPC dispatcher. Returns 1 = handled OK, -1 = handled ERROR, 0 = unknown verb.
 * ------------------------------------------------------------------------- */
static RtSlot *rt_kvq_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

static int rt_cuda_kv_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "PAGED_", 6) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "PAGED_KV_WRITE_INT8") == 0 || strcmp(verb, "PAGED_KV_WRITE_FP8") == 0) {
        int is_fp8 = (strcmp(verb, "PAGED_KV_WRITE_FP8") == 0) ? 1 : 0;
        int Hkv = 0, D = 0, bs = 0;
        if (ntoks != 13 || !rt_parse_int(toks[10], &Hkv) || !rt_parse_int(toks[11], &D) || !rt_parse_int(toks[12], &bs)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_KV_WRITE_{INT8,FP8} expects k_new v_new k_cache v_cache k_scales v_scales slot_mapping H_kv D block_size");
            return -1;
        }
        return rt_paged_kv_write_quant(st, is_fp8,
                                       rt_kvq_slot(st, toks[3]), rt_kvq_slot(st, toks[4]),
                                       rt_kvq_slot(st, toks[5]), rt_kvq_slot(st, toks[6]),
                                       rt_kvq_slot(st, toks[7]), rt_kvq_slot(st, toks[8]),
                                       rt_kvq_slot(st, toks[9]),
                                       Hkv, D, bs, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_ATTN_DECODE_INT8") == 0 || strcmp(verb, "PAGED_ATTN_DECODE_FP8") == 0) {
        int is_fp8 = (strcmp(verb, "PAGED_ATTN_DECODE_FP8") == 0) ? 1 : 0;
        int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0, pbo = 0, win = 0;
        float scale = 0.0f;
        if ((ntoks < 18 || ntoks > 20) ||
            !rt_parse_int(toks[11], &B) || !rt_parse_int(toks[12], &Hq) || !rt_parse_int(toks[13], &Hkv) ||
            !rt_parse_int(toks[14], &D) || !rt_parse_int(toks[15], &bs) || !rt_parse_int(toks[16], &mbps)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_ATTN_DECODE_{INT8,FP8} expects out q k_cache v_cache k_scales v_scales block_tables context_lens B H_q H_kv D block_size max_blocks scale [part_blocks] [window_size]");
            return -1;
        }
        char *end = NULL;
        double sv = strtod(toks[17], &end);
        if (!end || end == toks[17] || *end != '\0') {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad scale");
            return -1;
        }
        scale = (float)sv;
        if (ntoks >= 19 && !rt_parse_int(toks[18], &pbo)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad part_blocks");
            return -1;
        }
        if (ntoks >= 20 && !rt_parse_int(toks[19], &win)) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz, "PAGED_ATTN_DECODE_{INT8,FP8}: bad window_size");
            return -1;
        }
        return rt_paged_attn_decode_quant(st, is_fp8,
                                          rt_kvq_slot(st, toks[3]), rt_kvq_slot(st, toks[4]),
                                          rt_kvq_slot(st, toks[5]), rt_kvq_slot(st, toks[6]),
                                          rt_kvq_slot(st, toks[7]), rt_kvq_slot(st, toks[8]),
                                          rt_kvq_slot(st, toks[9]), rt_kvq_slot(st, toks[10]),
                                          B, Hq, Hkv, D, bs, mbps, scale, pbo, win,
                                          errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "PAGED_KV_QUANT_PLAN") == 0) {
        int B = 0, Hq = 0, Hkv = 0, D = 0, mbps = 0, pbo = 0;
        if ((ntoks != 10 && ntoks != 11) ||
            (strcmp(toks[3], "int8") != 0 && strcmp(toks[3], "fp8") != 0) ||
            (strcmp(toks[4], "f32") != 0 && strcmp(toks[4], "bf16") != 0) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &Hq) ||
            !rt_parse_int(toks[7], &Hkv) || !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &mbps) ||
            (ntoks == 11 && !rt_parse_int(toks[10], &pbo)) || pbo < 0) {
            rt_kvq_set_err(errcode, "ERR_PARSE", errbuf, errsz,
                           "PAGED_KV_QUANT_PLAN expects int8|fp8 f32|bf16 B H_q H_kv D max_blocks [part_blocks]");
            return -1;
        }
        int out_bf16 = (strcmp(toks[4], "bf16") == 0);
        RtKvQuantState *kv = (RtKvQuantState *)st->cu.kv_quant;
        int sms = (kv && kv->num_sms > 0) ? kv->num_sms : rt_kvq_query_sms(st);
        RtKvqPlan pl;
        if (!rt_kvq_make_plan(out_bf16, B, Hq, Hkv, D, mbps, sms, pbo, &pl)) {
            rt_kvq_set_err(errcode, "ERR_INVALID_ARG", errbuf, errsz, "PAGED_KV_QUANT_PLAN: bad shape");
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d %d %zu %" PRIu64, pl.GC, pl.NC, pl.PB, pl.NP, pl.ws_bytes, pl.ctas);
        return 1;
    }
    return 0;
}

#endif /* RT_KVQ_GEN_ONLY */

#endif /* ALIEN_ML_RT_CUDA_KV_QUANT_H */
