"""Hopper sm_90a WGMMA + TMA (with Ampere sm_80 & Ada/Blackwell sm_89 fallbacks) PTX kernel suite:

  1. P1 -- Fused Jagged Multi-Head Attention Forward (FlashAttention-3 WGMMA+3D-TMA & HSTU SiLU):
       - Head dimensions D in {64, 128, 192, 256}
       - Dtypes: BF16 -> BF16, FP8 E4M3 -> BF16, FP8 E4M3 -> E4M3
       - 4 runtime modes: Softmax Full (0), Softmax Bottom-Right Causal (1),
                          HSTU SiLU Full (2), HSTU SiLU Bottom-Right Causal (3)
       - Full GQA (H % H_kv == 0), cross-attention (cu_q != cu_k), optional NULL lse, clamped offsets
       - Hopper sm_90a (cc == 9.0 ONLY): 3D TMA (cp.async.bulk.tensor.3d + cvta.param.u64) into
         128B/64B swizzled smem, 2-stage overlapped mbarrier K-prefetch + V-overlap, warpgroup
         wgmma.mma_async.sync.aligned.m64n64k{16,32} (zero-transpose BF16 V via trans_b=1;
         bijection-swizzled FP8 V_T + P*256 scaling, zero warp shuffles).
       - Ada/Blackwell sm_89 (cc == 8.9 or cc >= 10.0): native FP8 m16n8k32 / BF16 m16n8k16 fallback.
       - Ampere sm_80 (cc == 8.0): BF16 m16n8k16 + bit-exact software OFP8 decode/encode fallback.

  2. P1.5 -- Persistent Grouped FP8/BF16 GEMM (MoE Routed Experts & Jagged-Dense BMM):
       - Computes O[m, n] = act(alpha_g * (X[m, :] @ W[g, n, :]^T) + bias[g, n]) * out_inv_scale
         for dynamic GPU offsets[0..G] (zero padding, zero host sync, 100% CUDA-Graph-capturable).
       - Persistent static grid (gx = num_sms) eliminating wave quantization across uneven groups.
       - Hopper sm_90a (cc == 9.0 ONLY): 2D TMA X + 3D TMA W (SWIZZLE_64B), 2-stage double-buffered
         mbarrier pipeline feeding wgmma.mma_async.sync.aligned.m64n128k{16,32} (BM=64, BN=128).
       - sm_80 & sm_89 persistent fallbacks (BM=64, BN=64, 128-bit ld.global.v4.b32 + warp MMA).

Generates self-contained zero-Python C11 header ext/ml/rt_cuda_sm90a_wgmma.h with strict cc == 9.0
gating for sm_90a (so Blackwell sm_100 never attempts Hopper-only wgmma instructions!).
"""

from __future__ import annotations

from typing import List, Tuple

PTX_HEADER_SM80 = """.version 7.8
.target sm_80
.address_size 64
"""

PTX_HEADER_SM89 = """.version 8.4
.target sm_89
.address_size 64
"""

PTX_HEADER_SM90A = """.version 8.7
.target sm_90a
.address_size 64
"""

ATTN_HEAD_DIMS = (64, 128, 192, 256)

# WGMMA shared-memory matrix descriptor upper constant bits (PTX ISA 8.7 sec 9.7.14.5.14):
#   SWIZZLE_128B: mode=1 (1<<62), SBO=1024B>>4=64 (64<<32), LBO=1 (1<<16) -> 0x4000004000010000
#   SWIZZLE_64B : mode=2 (2<<62), SBO=512B>>4=32  (32<<32), LBO=1 (1<<16) -> 0x8000002000010000
WGMMA_DESC_SWZ128 = "0x4000004000010000"
WGMMA_DESC_SWZ64 = "0x8000002000010000"


def _ld_nonneg_i64(dst_u64: str, param_name: str, tmp_s64: str = "%rds_t") -> str:
    return (
        f"  ld.param.s64 {tmp_s64}, [{param_name}];\n"
        f"  max.s64 {tmp_s64}, {tmp_s64}, 0;\n"
        f"  mov.b64 {dst_u64}, {tmp_s64};\n"
    )


def _emit_sw_ofp8_funcs() -> str:
    """Bit-exact sm_80 software OFP8 E4M3FN decode (u8 -> f32) and encode (f32 -> u8)."""
    return """
.func (.reg .f32 out_f) _sw_e4m3_to_f32(.reg .u32 b) {
  .reg .u32 s, e, m, bits, lz, shift;
  .reg .pred p0, p1;
  and.b32 s, b, 0x80; shl.b32 s, s, 24;
  and.b32 e, b, 0x78; shr.u32 e, e, 3;
  and.b32 m, b, 0x07;
  // NaN: e==15 && m==7 -> canonical qNaN
  setp.eq.u32 p0, e, 15; setp.eq.u32 p1, m, 7; and.pred p0, p0, p1;
  @p0 mov.u32 bits, 0x7fc00000;
  @p0 bra L_D4_OUT;
  // Normal: e > 0
  setp.ne.u32 p0, e, 0;
  @!p0 bra L_D4_SUB;
  add.u32 e, e, 120; shl.b32 e, e, 23; shl.b32 m, m, 20;
  or.b32 bits, s, e; or.b32 bits, bits, m;
  bra L_D4_OUT;
L_D4_SUB:
  setp.eq.u32 p0, m, 0;
  @p0 mov.u32 bits, s;
  @p0 bra L_D4_OUT;
  // Subnormal m in 1..7: value = m * 2^-9
  clz.b32 lz, m;             // 31 for m=1, 30 for m=2..3, 29 for m=4..7
  sub.u32 shift, lz, 28;     // 3, 2, 1
  sub.u32 e, 121, shift;     // 118, 119, 120
  shl.b32 m, m, shift;
  and.b32 m, m, 0x07;
  shl.b32 e, e, 23; shl.b32 m, m, 20;
  or.b32 bits, s, e; or.b32 bits, bits, m;
L_D4_OUT:
  mov.b32 out_f, bits;
  ret;
}

.func (.reg .u32 dst) _sw_f32_to_e4m3(.reg .f32 src) {
  .reg .u32 t0, t1, t2, t3, t4;
  .reg .pred p0, p1;
  mov.b32 t0, src;
  and.b32 t1, t0, 0x80000000; shr.u32 t1, t1, 24;
  and.b32 t2, t0, 0x7fffffff;
  shr.u32 t3, t2, 23; and.b32 t4, t2, 0x007fffff;
  sub.u32 dst, t3, 120; shl.b32 dst, dst, 3;
  shr.u32 t0, t4, 20; or.b32 dst, dst, t0;
  and.b32 t0, t4, 0x000fffff; and.b32 t3, dst, 1; add.u32 t0, t0, t3;
  setp.gt.u32 p0, t0, 0x00080000; @p0 add.u32 dst, dst, 1;
  setp.lt.u32 p0, t2, 0x3c800000; @!p0 bra L_E4_S;
  shr.u32 t3, t2, 23; setp.lt.u32 p0, t3, 117;
  @p0 mov.u32 dst, 0; @p0 bra L_E4_S;
  or.b32 t4, t4, 0x00800000; sub.u32 t3, 141, t3;
  shr.u32 dst, t4, t3; sub.u32 t0, 32, t3; shl.b32 t4, t4, t0;
  and.b32 t3, dst, 1;
  setp.gt.u32 p0, t4, 0x80000000; @p0 add.u32 dst, dst, 1;
  setp.eq.u32 p0, t4, 0x80000000; setp.ne.u32 p1, t3, 0; and.pred p0, p0, p1;
  @p0 add.u32 dst, dst, 1;
L_E4_S:
  min.u32 dst, dst, 0x7e;
  or.b32 dst, dst, t1;
  setp.gt.u32 p0, t2, 0x7f800000; @p0 mov.u32 dst, 0x7f;
  ret;
}
"""


def _emit_epilogue_act_f32(reg: str, mode_reg: str) -> str:
    """Applies runtime activation mode (0=none, 1=relu, 2=silu, 3=gelu) in-place on F32 reg.
    Uses scratch predicate %p0 (never %p_t0, which holds tid==0 across persistent tiles!)."""
    return (
        f"  setp.eq.s32 %p0, {mode_reg}, 0; @%p0 bra L_ACT_DONE_{reg[1:]};\n"
        f"  setp.eq.s32 %p0, {mode_reg}, 1;\n"
        f"  @%p0 max.NaN.f32 {reg}, {reg}, 0f00000000;\n"
        f"  @%p0 bra L_ACT_DONE_{reg[1:]};\n"
        f"  setp.eq.s32 %p0, {mode_reg}, 2;\n"
        f"  @!%p0 bra L_ACT_GELU_{reg[1:]};\n"
        # SiLU: x / (1 + exp(-x))
        f"  mul.f32 %ft0, {reg}, 0fBFB8AA3B; min.f32 %ft0, %ft0, 0f42FC0000; max.f32 %ft0, %ft0, 0fC2FC0000;\n"
        f"  ex2.approx.ftz.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.ftz.f32 %ft0, %ft0;\n"
        f"  setp.lt.f32 %p0, {reg}, 0fC2B00000; @%p0 mov.f32 %ft0, 0f00000000;\n"
        f"  mul.f32 {reg}, {reg}, %ft0;\n"
        f"  bra L_ACT_DONE_{reg[1:]};\n"
        f"L_ACT_GELU_{reg[1:]}:\n"
        # Tanh-approx GELU: x * sigmoid(2*sqrt(2/pi) * (x + 0.044715*x^3))
        f"  mul.f32 %ft0, {reg}, {reg}; mul.f32 %ft0, %ft0, {reg};\n"
        f"  fma.rn.f32 %ft0, %ft0, 0f3D372713, {reg};\n"
        f"  mul.f32 %ft0, %ft0, 0fC0135761; min.f32 %ft0, %ft0, 0f42FC0000; max.f32 %ft0, %ft0, 0fC2FC0000;\n"
        f"  ex2.approx.ftz.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.ftz.f32 %ft0, %ft0;\n"
        f"  setp.lt.f32 %p0, {reg}, 0fC1400000; @%p0 mov.f32 %ft0, 0f00000000;\n"
        f"  mul.f32 {reg}, {reg}, %ft0;\n"
        f"L_ACT_DONE_{reg[1:]}:\n"
    )


# ---------------------------------------------------------------------------
# P1: Hopper sm_90a WGMMA + 3D-TMA Fused Jagged Attention Forward (D in {64,128,192,256})
# ---------------------------------------------------------------------------


def sm90a_attn_smem_bytes(dt: str, head_dim: int) -> int:
    """Returns dynamic shared-memory size in bytes required for sm_90a jagged attention
    (includes 1024B alignment slack so swizzled slab bases are guaranteed 1024B-aligned!)."""
    if head_dim == 128:
        # 3-WG Warp-Specialized Ping-Pong FA3 (BM=128, BC=128):
        #   BF16: Q0(16K)+Q1(16K)+3*K(96K)+3*V(96K)+1K = 230,400 B (persistent 3-stage)
        #   FP8 : Q0(8K)+Q1(8K)+3*K(48K)+3*V_T(48K)+2*V_raw(32K)+1K = 148,480 B
        return 148480 if dt == "e4m3" else 230400
    eb = 2 if dt == "bf16" else 1
    n_slabs = head_dim // 64
    slab_bytes = 64 * 64 * eb
    if dt == "bf16":
        return 4 * n_slabs * slab_bytes + 1024
    return (4 * n_slabs + 1) * slab_bytes + 1024


def sm90a_ggemm_smem_bytes() -> int:
    """Returns dynamic shared-memory size for 3-WG Warp-Specialized Grouped GEMM (BM=128, BN=256, 3 stages)."""
    return 3 * (128 * 128 + 256 * 128) + 1024  # 148,480 B


def _emit_sm90a_ws_attn_d128_ptx(dt: str, out_dt: str) -> Tuple[str, str]:
    """Hopper sm_90a 3-WG Warp-Specialized Ping-Pong FlashAttention-3 (D=128, BM=128, BC=128).

    - bx=384 (.reqntid 384, 1, 1): WG0/WG1 Consumers (setmaxnreg.inc 232) + WG2 Producer (setmaxnreg.dec 40).
    - BF16 (2-stage K/V, 164 KB): m64n128k16 Q@K^T + single-instruction LBO-bridged m64n128k16 P@V (trans_b=1).
    - FP8 E4M3 (3-stage K/V_T + 2-stage V_raw, 148 KB): all 128 WG2 threads run zero-bank-conflict diagonal-XOR
      4x4 prmt.b32 async V-transpose into SWIZZLE_64B V_T while consumers blast 4x m64n128k32 Q@K^T & P@V_T.
    - Intra-WG P@V + Softmax + Dual-Issued pack overlap + unroll-by-2 (%a/%b) + L2-GQA grid (G*qt, B*H_kv).
    - Supports all 4 modes (Softmax Full/Causal, HSTU SiLU Full/Causal), clamped jagged offsets (p_cu_q != 0),
      and uniform dense BSHD mode (p_cu_q == 0, optional training norm[2*row] = [m_nat, inv_l] in p_cu_k).
    """
    is_fp8 = dt == "e4m3"
    n_stg = 3
    bc = 128
    q_slab_b = 4096 if is_fp8 else 8192
    q_wg_b = 2 * q_slab_b
    k_slab_b = 8192 if is_fp8 else 16384
    k_tile_b = 2 * k_slab_b
    v_tile_b = 16384 if is_fp8 else 32768

    q1_off = q_wg_b
    k_base_off = 2 * q_wg_b
    v_base_off = k_base_off + n_stg * k_tile_b
    vraw_base_off = v_base_off + n_stg * v_tile_b  # FP8 only (2 stages of 16KB)

    name = f"alien_sm90a_jag_attn_fwd_{dt}_{out_dt}_d128"
    desc_qk = WGMMA_DESC_SWZ64 if is_fp8 else WGMMA_DESC_SWZ128
    # BF16 MN-major V descriptor bridges two 128x64 slabs (+16384B) via LBO = 16384>>4 = 1024.
    v_desc_hi = WGMMA_DESC_SWZ64 if is_fp8 else hex((1 << 62) | (64 << 32) | ((k_slab_b >> 4) << 16))

    s_regs = [f"%s_{i}" for i in range(64)]
    o_regs = [f"%o_{i}" for i in range(64)]
    n_k_pv = 4 if is_fp8 else 8
    a_regs = [f"%a_{ks}_{ai}" for ks in range(n_k_pv) for ai in range(4)]
    b_regs = [f"%b_{ks}_{ai}" for ks in range(n_k_pv) for ai in range(4)]
    s_list = ",".join(s_regs)
    o_list = ",".join(o_regs)

    def _w(lbl: str, mb: str, ph: str) -> str:
        return (
            f"{lbl}:\n"
            f"  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [{mb}], {ph}, 10000000;\n"
            f"  @!%p_t1 bra {lbl};"
        )

    def _emit_qk() -> str:
        ls = ["  wgmma.fence.sync.aligned;"]
        k_steps = 2 if is_fp8 else 4
        for sl in range(2):
            q_sl_sh = (sl * q_slab_b) >> 4
            k_sl_sh = (sl * k_slab_b) >> 4
            for ks in range(k_steps):
                sc_d = 0 if (sl == 0 and ks == 0) else 1
                ls.append(f"  add.u64 %rd_da, %rd_dq_my, {q_sl_sh + ks * 2};")
                ls.append(f"  add.u64 %rd_db, %rd_dk_cur, {k_sl_sh + ks * 2};")
                if is_fp8:
                    ls.append(
                        f"  wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {{{s_list}}}, %rd_da, %rd_db, {sc_d}, 1, 1;"
                    )
                else:
                    ls.append(
                        f"  wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {{{s_list}}}, %rd_da, %rd_db, {sc_d}, 1, 1, 0, 0;"
                    )
        ls.append("  wgmma.commit_group.sync.aligned;")
        return "\n".join(ls)

    def _emit_pv(apfx: str) -> str:
        ls = ["  wgmma.fence.sync.aligned;"]
        if is_fp8:
            for kh in range(2):
                vt_h_sh = (kh * 8192) >> 4
                for sub in range(2):
                    ks = kh * 2 + sub
                    ls.append(f"  add.u64 %rd_db, %rd_dv_cur, {vt_h_sh + sub * 2};")
                    ls.append(
                        f"  wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 {{{o_list}}}, "
                        f"{{{apfx}_{ks}_0,{apfx}_{ks}_1,{apfx}_{ks}_2,{apfx}_{ks}_3}}, %rd_db, 1, 1, 1;"
                    )
        else:
            for ks in range(8):
                ls.append(f"  add.u64 %rd_db, %rd_dv_cur, {ks * 128};")
                ls.append(
                    f"  wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 {{{o_list}}}, "
                    f"{{{apfx}_{ks}_0,{apfx}_{ks}_1,{apfx}_{ks}_2,{apfx}_{ks}_3}}, %rd_db, 1, 1, 1, 1;"
                )
        ls.append("  wgmma.commit_group.sync.aligned;")
        return "\n".join(ls)

    def _emit_pack_only(dst_pfx: str) -> List[str]:
        out: List[str] = []
        if is_fp8:
            for ks in range(4):
                bnt = ks * 4
                for ai, (ta, tb, q0, q1) in enumerate([
                    (bnt + 0, bnt + 1, 0, 1),
                    (bnt + 0, bnt + 1, 2, 3),
                    (bnt + 2, bnt + 3, 0, 1),
                    (bnt + 2, bnt + 3, 2, 3),
                ]):
                    out.append(
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h0, %s_{4*ta+q1}, %s_{4*ta+q0};\n"
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h1, %s_{4*tb+q1}, %s_{4*tb+q0};\n"
                        f"  mov.b32 {dst_pfx}_{ks}_{ai}, {{%h0, %h1}};"
                    )
        else:
            for ks in range(8):
                ta = ks * 2
                tb = ks * 2 + 1
                out.append(
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_0, %s_{4*ta+1}, %s_{4*ta+0};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_1, %s_{4*ta+3}, %s_{4*ta+2};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_2, %s_{4*tb+1}, %s_{4*tb+0};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_3, %s_{4*tb+3}, %s_{4*tb+2};"
                )
        return out

    def _emit_sm1_and_pack(tag: str, k0_reg: str, dst_pfx: str) -> str:
        ls: List[str] = [
            f"  @%p_hstu bra L_HSTU_{tag};",
            f"  add.u64 %rd_t0, {k0_reg}, {bc};",
            f"  setp.le.u64 %p_fast, %rd_t0, %rd_fast_kend;",
            f"  and.pred %p_fast, %p_fast, %p_pos_sc;",
            f"  @%p_fast bra L_SM1_FAST_{tag};",
            f"  cvt.s32.u64 %r_k0, {k0_reg};",
        ]
        # Masked/general Softmax path (running max %f_m0/%f_m1 in log2e units)
        for nt in range(16):
            for ci in range(2):
                c_off = nt * 8 + ci
                sr0, sr1 = f"%s_{4*nt+ci}", f"%s_{4*nt+2+ci}"
                ls.append(
                    f"  add.s32 %r_kc, %r_k0, {c_off}; add.s32 %r_kc, %r_kc, %r_csub2;\n"
                    f"  mul.f32 {sr0}, {sr0}, %f_scl2e; mul.f32 {sr1}, {sr1}, %f_scl2e;\n"
                    f"  setp.ge.s32 %p_vis, %r_kc, %r_elim0; @%p_vis mov.f32 {sr0}, 0fFF800000;\n"
                    f"  setp.ge.s32 %p_vis, %r_kc, %r_elim1; @%p_vis mov.f32 {sr1}, 0fFF800000;"
                )
        ls.append("  mov.f32 %f_rm0, 0fFF800000; mov.f32 %f_rm0b, 0fFF800000; mov.f32 %f_rm1, 0fFF800000; mov.f32 %f_rm1b, 0fFF800000;")
        for nt in range(16):
            ls.append(
                f"  max.NaN.f32 %f_rm0, %f_rm0, %s_{4*nt+0}; max.NaN.f32 %f_rm0b, %f_rm0b, %s_{4*nt+1};\n"
                f"  max.NaN.f32 %f_rm1, %f_rm1, %s_{4*nt+2}; max.NaN.f32 %f_rm1b, %f_rm1b, %s_{4*nt+3};"
            )
        ls.append(
            "  max.NaN.f32 %f_rm0, %f_rm0, %f_rm0b; max.NaN.f32 %f_rm1, %f_rm1, %f_rm1b;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm0, 2, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm0, 1, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm1, 2, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm1, 1, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
            "  max.NaN.f32 %f_nm0, %f_m0, %f_rm0; max.NaN.f32 %f_nm1, %f_m1, %f_rm1;\n"
            "  setp.gtu.f32 %p_v0, %f_nm0, 0fFF000000; setp.gtu.f32 %p_v1, %f_nm1, 0fFF000000;\n"
            "  mov.f32 %f_al0, 0f3F800000; mov.f32 %f_al1, 0f3F800000;\n"
            "  sub.f32 %ft0, %f_m0, %f_nm0; @%p_v0 ex2.approx.ftz.f32 %f_al0, %ft0;\n"
            "  sub.f32 %ft0, %f_m1, %f_nm1; @%p_v1 ex2.approx.ftz.f32 %f_al1, %ft0;\n"
            "  mul.f32 %f_l0, %f_l0, %f_al0; mul.f32 %f_l1, %f_l1, %f_al1;\n"
            "  mov.f32 %f_m0, %f_nm0; mov.f32 %f_m1, %f_nm1;"
        )
        if is_fp8:
            # Bake +8.0 (= *256.0 for full E4M3 dynamic range) into shift; canceled automatically by O / (256*l)!
            ls.append(
                "  sub.f32 %f_nml0, 0f41000000, %f_m0; sub.f32 %f_nml1, 0f41000000, %f_m1;\n"
                "  @!%p_v0 mov.f32 %f_nml0, 0f00000000; @!%p_v1 mov.f32 %f_nml1, 0f00000000;"
            )
            for nt in range(16):
                ls.append(
                    f"  add.f32 %s_{4*nt+0}, %s_{4*nt+0}, %f_nml0; add.f32 %s_{4*nt+1}, %s_{4*nt+1}, %f_nml0;\n"
                    f"  add.f32 %s_{4*nt+2}, %s_{4*nt+2}, %f_nml1; add.f32 %s_{4*nt+3}, %s_{4*nt+3}, %f_nml1;"
                )
        else:
            ls.append(
                "  neg.f32 %f_nml0, %f_m0; neg.f32 %f_nml1, %f_m1;\n"
                "  @!%p_v0 mov.f32 %f_nml0, 0f00000000; @!%p_v1 mov.f32 %f_nml1, 0f00000000;"
            )
            for nt in range(16):
                ls.append(
                    f"  add.f32 %s_{4*nt+0}, %s_{4*nt+0}, %f_nml0; add.f32 %s_{4*nt+1}, %s_{4*nt+1}, %f_nml0;\n"
                    f"  add.f32 %s_{4*nt+2}, %s_{4*nt+2}, %f_nml1; add.f32 %s_{4*nt+3}, %s_{4*nt+3}, %f_nml1;"
                )
        for nt in range(16):
            ls.append(
                f"  ex2.approx.ftz.f32 %s_{4*nt+0}, %s_{4*nt+0}; ex2.approx.ftz.f32 %s_{4*nt+1}, %s_{4*nt+1};\n"
                f"  ex2.approx.ftz.f32 %s_{4*nt+2}, %s_{4*nt+2}; ex2.approx.ftz.f32 %s_{4*nt+3}, %s_{4*nt+3};"
            )
        for nt in range(16):
            ls.append(
                f"  @!%p_v0 mov.f32 %s_{4*nt+0}, 0f00000000; @!%p_v0 mov.f32 %s_{4*nt+1}, 0f00000000;\n"
                f"  @!%p_v1 mov.f32 %s_{4*nt+2}, 0f00000000; @!%p_v1 mov.f32 %s_{4*nt+3}, 0f00000000;"
            )
        ls.append(f"  bra L_SM1_SUM_{tag};")

        # Fast unmasked interior Softmax path (0 mask ops, FMA-softmax, IEEE -Inf safe!)
        ls.append(f"L_SM1_FAST_{tag}:")
        ls.append("  mov.f32 %f_rm0, 0fFF800000; mov.f32 %f_rm0b, 0fFF800000; mov.f32 %f_rm1, 0fFF800000; mov.f32 %f_rm1b, 0fFF800000;")
        for nt in range(16):
            ls.append(
                f"  max.NaN.f32 %f_rm0, %f_rm0, %s_{4*nt+0}; max.NaN.f32 %f_rm0b, %f_rm0b, %s_{4*nt+1};\n"
                f"  max.NaN.f32 %f_rm1, %f_rm1, %s_{4*nt+2}; max.NaN.f32 %f_rm1b, %f_rm1b, %s_{4*nt+3};"
            )
        ls.append(
            "  max.NaN.f32 %f_rm0, %f_rm0, %f_rm0b; max.NaN.f32 %f_rm1, %f_rm1, %f_rm1b;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm0, 2, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm0, 1, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm1, 2, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
            "  shfl.sync.bfly.b32 %ft0, %f_rm1, 1, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
            "  mul.f32 %ft0, %f_rm0, %f_scl2e; mov.f32 %f_rm0, %ft0;\n"
            "  mul.f32 %ft0, %f_rm1, %f_scl2e; mov.f32 %f_rm1, %ft0;\n"
            "  max.NaN.f32 %f_nm0, %f_m0, %f_rm0; max.NaN.f32 %f_nm1, %f_m1, %f_rm1;\n"
            "  setp.gtu.f32 %p_v0, %f_nm0, 0fFF000000; setp.gtu.f32 %p_v1, %f_nm1, 0fFF000000;\n"
            "  mov.f32 %f_al0, 0f3F800000; mov.f32 %f_al1, 0f3F800000;\n"
            "  sub.f32 %ft0, %f_m0, %f_nm0; @%p_v0 ex2.approx.ftz.f32 %f_al0, %ft0;\n"
            "  sub.f32 %ft0, %f_m1, %f_nm1; @%p_v1 ex2.approx.ftz.f32 %f_al1, %ft0;\n"
            "  mul.f32 %f_l0, %f_l0, %f_al0; mul.f32 %f_l1, %f_l1, %f_al1;\n"
            "  mov.f32 %f_m0, %f_nm0; mov.f32 %f_m1, %f_nm1;\n"
            + (
                "  sub.f32 %f_nml0, 0f41000000, %f_m0; sub.f32 %f_nml1, 0f41000000, %f_m1;\n"
                if is_fp8
                else "  neg.f32 %f_nml0, %f_m0; neg.f32 %f_nml1, %f_m1;\n"
            )
            + "  @!%p_v0 mov.f32 %f_nml0, 0f00000000; @!%p_v1 mov.f32 %f_nml1, 0f00000000;"
        )
        if not is_fp8:
            # Pipelined FMA + EX2 + SUM + BF16 pack: hides FMA/ADD/CVT behind SFU ex2 latency!
            ls.append("  mov.f32 %f_rs0, 0f00000000; mov.f32 %f_rs0b, 0f00000000; mov.f32 %f_rs1, 0f00000000; mov.f32 %f_rs1b, 0f00000000;")
            for nt in range(2):
                ls.append(
                    f"  fma.rn.f32 %s_{4*nt+0}, %s_{4*nt+0}, %f_scl2e, %f_nml0; fma.rn.f32 %s_{4*nt+1}, %s_{4*nt+1}, %f_scl2e, %f_nml0;\n"
                    f"  fma.rn.f32 %s_{4*nt+2}, %s_{4*nt+2}, %f_scl2e, %f_nml1; fma.rn.f32 %s_{4*nt+3}, %s_{4*nt+3}, %f_scl2e, %f_nml1;"
                )
            for ks in range(8):
                ta, tb = ks * 2, ks * 2 + 1
                if ks > 0:
                    pa, pb, pks = (ks - 1) * 2, (ks - 1) * 2 + 1, ks - 1
                    ls.append(
                        f"  ex2.approx.ftz.f32 %s_{4*ta+0}, %s_{4*ta+0}; add.f32 %f_rs0, %f_rs0, %s_{4*pa+0};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*ta+1}, %s_{4*ta+1}; add.f32 %f_rs0b, %f_rs0b, %s_{4*pa+1}; cvt.rn.bf16x2.f32 {dst_pfx}_{pks}_0, %s_{4*pa+1}, %s_{4*pa+0};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*ta+2}, %s_{4*ta+2}; add.f32 %f_rs1, %f_rs1, %s_{4*pa+2};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*ta+3}, %s_{4*ta+3}; add.f32 %f_rs1b, %f_rs1b, %s_{4*pa+3}; cvt.rn.bf16x2.f32 {dst_pfx}_{pks}_1, %s_{4*pa+3}, %s_{4*pa+2};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+0}, %s_{4*tb+0}; add.f32 %f_rs0, %f_rs0, %s_{4*pb+0};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+1}, %s_{4*tb+1}; add.f32 %f_rs0b, %f_rs0b, %s_{4*pb+1}; cvt.rn.bf16x2.f32 {dst_pfx}_{pks}_2, %s_{4*pb+1}, %s_{4*pb+0};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+2}, %s_{4*tb+2}; add.f32 %f_rs1, %f_rs1, %s_{4*pb+2};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+3}, %s_{4*tb+3}; add.f32 %f_rs1b, %f_rs1b, %s_{4*pb+3}; cvt.rn.bf16x2.f32 {dst_pfx}_{pks}_3, %s_{4*pb+3}, %s_{4*pb+2};"
                    )
                else:
                    ls.append(
                        f"  ex2.approx.ftz.f32 %s_{4*ta+0}, %s_{4*ta+0}; ex2.approx.ftz.f32 %s_{4*ta+1}, %s_{4*ta+1};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*ta+2}, %s_{4*ta+2}; ex2.approx.ftz.f32 %s_{4*ta+3}, %s_{4*ta+3};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+0}, %s_{4*tb+0}; ex2.approx.ftz.f32 %s_{4*tb+1}, %s_{4*tb+1};\n"
                        f"  ex2.approx.ftz.f32 %s_{4*tb+2}, %s_{4*tb+2}; ex2.approx.ftz.f32 %s_{4*tb+3}, %s_{4*tb+3};"
                    )
                if ks < 7:
                    na, nb = (ks + 1) * 2, (ks + 1) * 2 + 1
                    ls.append(
                        f"  fma.rn.f32 %s_{4*na+0}, %s_{4*na+0}, %f_scl2e, %f_nml0; fma.rn.f32 %s_{4*na+1}, %s_{4*na+1}, %f_scl2e, %f_nml0;\n"
                        f"  fma.rn.f32 %s_{4*na+2}, %s_{4*na+2}, %f_scl2e, %f_nml1; fma.rn.f32 %s_{4*na+3}, %s_{4*na+3}, %f_scl2e, %f_nml1;\n"
                        f"  fma.rn.f32 %s_{4*nb+0}, %s_{4*nb+0}, %f_scl2e, %f_nml0; fma.rn.f32 %s_{4*nb+1}, %s_{4*nb+1}, %f_scl2e, %f_nml0;\n"
                        f"  fma.rn.f32 %s_{4*nb+2}, %s_{4*nb+2}, %f_scl2e, %f_nml1; fma.rn.f32 %s_{4*nb+3}, %s_{4*nb+3}, %f_scl2e, %f_nml1;"
                    )
            ls.append(
                f"  add.f32 %f_rs0, %f_rs0, %s_56; add.f32 %f_rs0b, %f_rs0b, %s_57; cvt.rn.bf16x2.f32 {dst_pfx}_7_0, %s_57, %s_56;\n"
                f"  add.f32 %f_rs1, %f_rs1, %s_58; add.f32 %f_rs1b, %f_rs1b, %s_59; cvt.rn.bf16x2.f32 {dst_pfx}_7_1, %s_59, %s_58;\n"
                f"  add.f32 %f_rs0, %f_rs0, %s_60; add.f32 %f_rs0b, %f_rs0b, %s_61; cvt.rn.bf16x2.f32 {dst_pfx}_7_2, %s_61, %s_60;\n"
                f"  add.f32 %f_rs1, %f_rs1, %s_62; add.f32 %f_rs1b, %f_rs1b, %s_63; cvt.rn.bf16x2.f32 {dst_pfx}_7_3, %s_63, %s_62;\n"
                f"  add.f32 %f_rs0, %f_rs0, %f_rs0b; add.f32 %f_rs1, %f_rs1, %f_rs1b;\n"
                f"  add.f32 %f_l0, %f_l0, %f_rs0; add.f32 %f_l1, %f_l1, %f_rs1;\n"
                f"  bra L_SM_DONE_{tag};"
            )
        else:
            for nt in range(16):
                ls.append(
                    f"  fma.rn.f32 %s_{4*nt+0}, %s_{4*nt+0}, %f_scl2e, %f_nml0; fma.rn.f32 %s_{4*nt+1}, %s_{4*nt+1}, %f_scl2e, %f_nml0;\n"
                    f"  fma.rn.f32 %s_{4*nt+2}, %s_{4*nt+2}, %f_scl2e, %f_nml1; fma.rn.f32 %s_{4*nt+3}, %s_{4*nt+3}, %f_scl2e, %f_nml1;"
                )
            for nt in range(16):
                ls.append(
                    f"  ex2.approx.ftz.f32 %s_{4*nt+0}, %s_{4*nt+0}; ex2.approx.ftz.f32 %s_{4*nt+1}, %s_{4*nt+1};\n"
                    f"  ex2.approx.ftz.f32 %s_{4*nt+2}, %s_{4*nt+2}; ex2.approx.ftz.f32 %s_{4*nt+3}, %s_{4*nt+3};"
                )
        ls.append(
            f"L_SM1_SUM_{tag}:\n"
            "  mov.f32 %f_rs0, 0f00000000; mov.f32 %f_rs0b, 0f00000000; mov.f32 %f_rs1, 0f00000000; mov.f32 %f_rs1b, 0f00000000;"
        )
        if is_fp8:
            for ks in range(4):
                bnt = ks * 4
                for ai, (ta, tb, q0, q1, r0, r1) in enumerate([
                    (bnt + 0, bnt + 1, 0, 1, "%f_rs0", "%f_rs0b"),
                    (bnt + 0, bnt + 1, 2, 3, "%f_rs1", "%f_rs1b"),
                    (bnt + 2, bnt + 3, 0, 1, "%f_rs0", "%f_rs0b"),
                    (bnt + 2, bnt + 3, 2, 3, "%f_rs1", "%f_rs1b"),
                ]):
                    ls.append(
                        f"  add.f32 {r0}, {r0}, %s_{4*ta+q0}; add.f32 {r1}, {r1}, %s_{4*ta+q1};\n"
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h0, %s_{4*ta+q1}, %s_{4*ta+q0};\n"
                        f"  add.f32 {r0}, {r0}, %s_{4*tb+q0}; add.f32 {r1}, {r1}, %s_{4*tb+q1};\n"
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h1, %s_{4*tb+q1}, %s_{4*tb+q0};\n"
                        f"  mov.b32 {dst_pfx}_{ks}_{ai}, {{%h0, %h1}};"
                    )
        else:
            for ks in range(8):
                ta = ks * 2
                tb = ks * 2 + 1
                ls.append(
                    f"  add.f32 %f_rs0, %f_rs0, %s_{4*ta+0}; add.f32 %f_rs0b, %f_rs0b, %s_{4*ta+1};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_0, %s_{4*ta+1}, %s_{4*ta+0};\n"
                    f"  add.f32 %f_rs1, %f_rs1, %s_{4*ta+2}; add.f32 %f_rs1b, %f_rs1b, %s_{4*ta+3};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_1, %s_{4*ta+3}, %s_{4*ta+2};\n"
                    f"  add.f32 %f_rs0, %f_rs0, %s_{4*tb+0}; add.f32 %f_rs0b, %f_rs0b, %s_{4*tb+1};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_2, %s_{4*tb+1}, %s_{4*tb+0};\n"
                    f"  add.f32 %f_rs1, %f_rs1, %s_{4*tb+2}; add.f32 %f_rs1b, %f_rs1b, %s_{4*tb+3};\n"
                    f"  cvt.rn.bf16x2.f32 {dst_pfx}_{ks}_3, %s_{4*tb+3}, %s_{4*tb+2};"
                )
        ls.append(
            "  add.f32 %f_rs0, %f_rs0, %f_rs0b; add.f32 %f_rs1, %f_rs1, %f_rs1b;\n"
            "  add.f32 %f_l0, %f_l0, %f_rs0; add.f32 %f_l1, %f_l1, %f_rs1;\n"
            f"  bra L_SM_DONE_{tag};"
        )

        # HSTU SiLU path (modes 2 & 3): scale + mask to 0 + SiLU + pack (al=1.0 -> skips O rescale!)
        ls.append(f"L_HSTU_{tag}:\n  cvt.s32.u64 %r_k0, {k0_reg};\n  mov.f32 %f_al0, 0f3F800000; mov.f32 %f_al1, 0f3F800000;")
        for nt in range(16):
            for ci in range(2):
                c_off = nt * 8 + ci
                sr0, sr1 = f"%s_{4*nt+ci}", f"%s_{4*nt+2+ci}"
                ls.append(
                    f"  add.s32 %r_kc, %r_k0, {c_off}; add.s32 %r_kc, %r_kc, %r_csub2;\n"
                    f"  mul.f32 {sr0}, {sr0}, %f_scale; mul.f32 {sr1}, {sr1}, %f_scale;\n"
                    f"  setp.ge.s32 %p_vis, %r_kc, %r_elim0; @%p_vis mov.f32 {sr0}, 0f00000000;\n"
                    f"  setp.ge.s32 %p_vis, %r_kc, %r_elim1; @%p_vis mov.f32 {sr1}, 0f00000000;"
                )
        for i in range(64):
            sr = f"%s_{i}"
            ls.append(
                f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B; min.f32 %ft0, %ft0, 0f42FC0000; max.f32 %ft0, %ft0, 0fC2FC0000;\n"
                f"  ex2.approx.ftz.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.ftz.f32 %ft0, %ft0;\n"
                f"  setp.lt.f32 %p_t1, {sr}, 0fC2B00000; @%p_t1 mov.f32 %ft0, 0f00000000;\n"
                f"  mul.f32 {sr}, {sr}, %ft0;"
            )
        ls.extend(_emit_pack_only(dst_pfx))
        ls.append(f"L_SM_DONE_{tag}:")
        return "\n".join(ls)

    def _emit_rescale_only(tag: str) -> str:
        ls = [
            "  setp.eq.f32 %p_t0, %f_al0, 0f3F800000; setp.eq.f32 %p_t1, %f_al1, 0f3F800000;",
            "  and.pred %p_t0, %p_t0, %p_t1; vote.sync.all.pred %p_t0, %p_t0, 0xffffffff;",
            f"  @%p_t0 bra L_OSKIP_{tag};",
        ]
        for nt in range(16):
            ls.append(
                f"  mul.f32 %o_{4*nt+0}, %o_{4*nt+0}, %f_al0; mul.f32 %o_{4*nt+1}, %o_{4*nt+1}, %f_al0;\n"
                f"  mul.f32 %o_{4*nt+2}, %o_{4*nt+2}, %f_al1; mul.f32 %o_{4*nt+3}, %o_{4*nt+3}, %f_al1;"
            )
        ls.append(f"L_OSKIP_{tag}:")
        return "\n".join(ls)

    # Mbarrier offsets: BF16 persistent adds Q0_empty (16) and Q1_empty (24) for next-tile Q prefetch overlap!
    mb_qe0, mb_qe1 = 16, 24
    mb_kf = 16 if is_fp8 else 32
    mb_vf = mb_kf + n_stg * 8
    mb_ke = mb_vf + n_stg * 8
    mb_ve = mb_ke + n_stg * 8
    mb_vrf = mb_ve + n_stg * 8  # FP8 only (2 stages)
    mb_vre = mb_vrf + 16        # FP8 only (2 stages)
    n_mb = (2 + 4 * n_stg + 4) if is_fp8 else (4 + 4 * n_stg)

    init_mb = [
        "  @!%p_t0 bra L_MB_INIT_DONE;",
        "  mbarrier.init.shared::cta.b64 [%r_mb], 1;",
        "  mbarrier.init.shared::cta.b64 [%r_mb+8], 1;",
    ]
    if not is_fp8:
        init_mb += [
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_qe0}], 128;",
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_qe1}], 128;",
        ]
    vf_cnt = 128 if is_fp8 else 1
    for s in range(n_stg):
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_kf + s * 8}], 1;")
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_vf + s * 8}], {vf_cnt};")
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_ke + s * 8}], 256;")
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_ve + s * 8}], 256;")
    if is_fp8:
        init_mb += [
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_vrf}], 1;",
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_vrf + 8}], 1;",
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_vre}], 128;",
            f"  mbarrier.init.shared::cta.b64 [%r_mb+{mb_vre + 8}], 128;",
        ]
    init_mb.append("L_MB_INIT_DONE:")

    # Epilogue: handles both Jagged (lse[h, tok]) and Uniform Dense BSHD (p_cu_q == 0 -> lse[(b*H+h)*S+ql],
    # optional norm[2*row] = [m_nat, inv_l] in p_cu_k), plus aligned (.cs streaming to keep K/V in L2) & unaligned stores!
    lse_sub8 = " @%p_l0v sub.f32 %ft0, %ft0, 0f41000000;" if is_fp8 else ""
    lse_sub8_1 = " @%p_l1v sub.f32 %ft0, %ft0, 0f41000000;" if is_fp8 else ""
    o_al_mask = 3 if out_dt == "bf16" else 1
    ep_end_lbl = "L_DONE" if is_fp8 else "L_C_NEXT_W"
    ep_lines: List[str] = [
        "  ld.param.u64 %rd_out, [p_out]; ld.param.u64 %rd_lse, [p_lse];",
        "  ld.param.u64 %rd_cuk, [p_cu_k]; ld.param.f32 %f_osc, [p_out_scale];",
        "  ld.param.s64 %rds_t, [p_total_q]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rd_totQ, %rds_t;",
        "  ld.param.s64 %rds_t, [p_H]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rd_H, %rds_t;",
        "  cvt.u64.u32 %rd_ql0, %r_ql0; add.u64 %rd_ql1, %rd_ql0, 8;",
        "  cvt.u64.u32 %rd_qr0, %r_qr0; add.u64 %rd_qr1, %rd_qr0, 8;",
        "  cvt.u64.u32 %rd_b, %r_b32; cvt.u64.u32 %rd_h, %r_h32; cvt.u64.u32 %rd_qlen, %r_qlen32;",
        "  setp.lt.u64 %p_r0, %rd_ql0, %rd_qlen; setp.lt.u64 %p_r1, %rd_ql1, %rd_qlen;",
        "  shfl.sync.bfly.b32 %ft0, %f_l0, 2, 31, 0xffffffff; add.f32 %f_l0, %f_l0, %ft0;",
        "  shfl.sync.bfly.b32 %ft0, %f_l0, 1, 31, 0xffffffff; add.f32 %f_l0, %f_l0, %ft0;",
        "  shfl.sync.bfly.b32 %ft0, %f_l1, 2, 31, 0xffffffff; add.f32 %f_l1, %f_l1, %ft0;",
        "  shfl.sync.bfly.b32 %ft0, %f_l1, 1, 31, 0xffffffff; add.f32 %f_l1, %f_l1, %ft0;",
        "  setp.gtu.f32 %p_l0v, %f_l0, 0f00000000; setp.gtu.f32 %p_l1v, %f_l1, 0f00000000;",
        "  mov.f32 %f_inv0, 0f00000000; mov.f32 %f_inv1, 0f00000000;",
        "  @%p_l0v rcp.rn.f32 %f_inv0, %f_l0; @%p_l1v rcp.rn.f32 %f_inv1, %f_l1;",
        "  // Save raw inv_l before out_scale for optional training norm[2*row+1]",
        "  mov.f32 %f_rinv0, %f_inv0; mov.f32 %f_rinv1, %f_inv1;",
        "  selp.f32 %f_inv0, %f_osc, %f_inv0, %p_hstu; selp.f32 %f_inv1, %f_osc, %f_inv1, %p_hstu;",
        "  @!%p_hstu mul.f32 %f_inv0, %f_inv0, %f_osc; @!%p_hstu mul.f32 %f_inv1, %f_inv1, %f_osc;",
        "  mov.u32 %r_t0, %tid.x; and.b32 %r_csub, %r_t0, 3; shl.b32 %r_csub2, %r_csub, 1;",
        "  setp.eq.u32 %p_c0, %r_csub, 0; setp.ne.u64 %p_lse, %rd_lse, 0;",
        "  and.pred %p_lse, %p_lse, %p_c0; not.pred %p_t1, %p_hstu; and.pred %p_lse, %p_lse, %p_t1;",
        "  // Optional dense-BSHD training norm (p_cu_q == 0 && p_cu_k != 0)",
        "  setp.ne.u64 %p_norm, %rd_cuk, 0; and.pred %p_norm, %p_norm, %p_dense;",
        "  and.pred %p_norm, %p_norm, %p_c0; and.pred %p_norm, %p_norm, %p_t1;",
        "  // Row 0 LSE & optional norm",
        "  and.pred %p_t1, %p_lse, %p_r0; @!%p_t1 bra L_SNRM0;",
        "  mov.f32 %ft0, 0fFF800000;",
        f"  @%p_l0v lg2.approx.f32 %ft0, %f_l0;{lse_sub8} @%p_l0v add.f32 %ft0, %ft0, %f_m0; @%p_l0v mul.f32 %ft0, %ft0, 0f3F317218;",
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr0;",
        "  @%p_dense mad.lo.u64 %rd_idx, %rd_b, %rd_H, %rd_h; @%p_dense mad.lo.u64 %rd_t0, %rd_idx, %rd_qlen, %rd_ql0;",
        "  shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0; st.global.cs.f32 [%rd_t0], %ft0;",
        "L_SNRM0:",
        "  and.pred %p_t1, %p_norm, %p_r0; @!%p_t1 bra L_SLSE1;",
        "  mov.f32 %ft0, 0fFF800000; @%p_l0v mul.f32 %ft0, %f_m0, 0f3F317218;",
        "  mad.lo.u64 %rd_idx, %rd_b, %rd_H, %rd_h; mad.lo.u64 %rd_t0, %rd_idx, %rd_qlen, %rd_ql0;",
        "  shl.b64 %rd_t0, %rd_t0, 3; add.u64 %rd_t0, %rd_cuk, %rd_t0;",
        "  st.global.cs.v2.f32 [%rd_t0], {%ft0, %f_rinv0};",
        "L_SLSE1:",
        "  and.pred %p_t1, %p_lse, %p_r1; @!%p_t1 bra L_SNRM1;",
        "  mov.f32 %ft0, 0fFF800000;",
        f"  @%p_l1v lg2.approx.f32 %ft0, %f_l1;{lse_sub8_1} @%p_l1v add.f32 %ft0, %ft0, %f_m1; @%p_l1v mul.f32 %ft0, %ft0, 0f3F317218;",
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr1;",
        "  @%p_dense mad.lo.u64 %rd_idx, %rd_b, %rd_H, %rd_h; @%p_dense mad.lo.u64 %rd_t0, %rd_idx, %rd_qlen, %rd_ql1;",
        "  shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0; st.global.cs.f32 [%rd_t0], %ft0;",
        "L_SNRM1:",
        "  and.pred %p_t1, %p_norm, %p_r1; @!%p_t1 bra L_SO0;",
        "  mov.f32 %ft0, 0fFF800000; @%p_l1v mul.f32 %ft0, %f_m1, 0f3F317218;",
        "  mad.lo.u64 %rd_idx, %rd_b, %rd_H, %rd_h; mad.lo.u64 %rd_t0, %rd_idx, %rd_qlen, %rd_ql1;",
        "  shl.b64 %rd_t0, %rd_t0, 3; add.u64 %rd_t0, %rd_cuk, %rd_t0;",
        "  st.global.cs.v2.f32 [%rd_t0], {%ft0, %f_rinv1};",
        "L_SO0:",
        f"  and.b64 %rd_t0, %rd_out, {o_al_mask}; setp.eq.u64 %p_oaln, %rd_t0, 0;",
        "  @!%p_r0 bra L_SO1;",
        "  mad.lo.u64 %rd_ob0, %rd_qr0, %rd_H, %rd_h; shl.b64 %rd_ob0, %rd_ob0, 7; cvt.u64.u32 %rd_t0, %r_csub2;",
        f"  add.u64 %rd_ob0, %rd_ob0, %rd_t0; {'shl.b64 %rd_ob0, %rd_ob0, 1; ' if out_dt == 'bf16' else ''}add.u64 %rd_ob0, %rd_out, %rd_ob0;",
    ]
    for nt in range(16):
        o0, o1 = f"%o_{4*nt}", f"%o_{4*nt+1}"
        if out_dt == "bf16":
            ep_lines.append(
                f"  mul.f32 {o0}, {o0}, %f_inv0; mul.f32 {o1}, {o1}, %f_inv0; cvt.rn.bf16x2.f32 %r_v0, {o1}, {o0};\n"
                f"  @%p_oaln st.global.cs.b32 [%rd_ob0+{nt*16}], %r_v0;\n"
                f"  @!%p_oaln mov.b32 {{%h0, %h1}}, %r_v0; @!%p_oaln st.global.cs.b16 [%rd_ob0+{nt*16}], %h0; @!%p_oaln st.global.cs.b16 [%rd_ob0+{nt*16+2}], %h1;"
            )
        else:
            ep_lines.append(
                f"  mul.f32 {o0}, {o0}, %f_inv0; mul.f32 {o1}, {o1}, %f_inv0; cvt.rn.satfinite.e4m3x2.f32 %h0, {o1}, {o0};\n"
                f"  @%p_oaln st.global.cs.b16 [%rd_ob0+{nt*8}], %h0;\n"
                f"  @!%p_oaln cvt.u32.u16 %r_v0, %h0; @!%p_oaln st.global.cs.u8 [%rd_ob0+{nt*8}], %r_v0; @!%p_oaln shr.u32 %r_v0, %r_v0, 8; @!%p_oaln st.global.cs.u8 [%rd_ob0+{nt*8+1}], %r_v0;"
            )
    ep_lines += [
        "L_SO1:",
        f"  @!%p_r1 bra {ep_end_lbl};",
        "  mad.lo.u64 %rd_ob1, %rd_qr1, %rd_H, %rd_h; shl.b64 %rd_ob1, %rd_ob1, 7; cvt.u64.u32 %rd_t0, %r_csub2;",
        f"  add.u64 %rd_ob1, %rd_ob1, %rd_t0; {'shl.b64 %rd_ob1, %rd_ob1, 1; ' if out_dt == 'bf16' else ''}add.u64 %rd_ob1, %rd_out, %rd_ob1;",
    ]
    for nt in range(16):
        o0, o1 = f"%o_{4*nt+2}", f"%o_{4*nt+3}"
        if out_dt == "bf16":
            ep_lines.append(
                f"  mul.f32 {o0}, {o0}, %f_inv1; mul.f32 {o1}, {o1}, %f_inv1; cvt.rn.bf16x2.f32 %r_v0, {o1}, {o0};\n"
                f"  @%p_oaln st.global.cs.b32 [%rd_ob1+{nt*16}], %r_v0;\n"
                f"  @!%p_oaln mov.b32 {{%h0, %h1}}, %r_v0; @!%p_oaln st.global.cs.b16 [%rd_ob1+{nt*16}], %h0; @!%p_oaln st.global.cs.b16 [%rd_ob1+{nt*16+2}], %h1;"
            )
        else:
            ep_lines.append(
                f"  mul.f32 {o0}, {o0}, %f_inv1; mul.f32 {o1}, {o1}, %f_inv1; cvt.rn.satfinite.e4m3x2.f32 %h0, {o1}, {o0};\n"
                f"  @%p_oaln st.global.cs.b16 [%rd_ob1+{nt*8}], %h0;\n"
                f"  @!%p_oaln cvt.u32.u16 %r_v0, %h0; @!%p_oaln st.global.cs.u8 [%rd_ob1+{nt*8}], %r_v0; @!%p_oaln shr.u32 %r_v0, %r_v0, 8; @!%p_oaln st.global.cs.u8 [%rd_ob1+{nt*8+1}], %r_v0;"
            )

    def _adv_stg(s_in: str, p_in: str, s_out: str, p_out: str) -> str:
        return (
            f"  add.u32 {s_out}, {s_in}, 1; mov.u32 {p_out}, {p_in};\n"
            f"  setp.eq.u32 %p0, {s_out}, {n_stg}; @%p0 mov.u32 {s_out}, 0; @%p0 xor.b32 {p_out}, {p_out}, 1;"
        )

    pp_rel = "  @!%p_is_wg1 bar.arrive 2, 256;\n  @%p_is_wg1  bar.arrive 1, 256;"

    def _emit_step(tag: str, pv_src: str, pk_dst: str) -> str:
        osc_pre = _emit_rescale_only(tag) if (not is_fp8) else ""
        osc_post = _emit_rescale_only(tag) if is_fp8 else ""
        return f"""  @!%p_is_wg1 bar.sync 1, 256;
  @%p_is_wg1  bar.sync 2, 256;
  add.u64 %rd_tnxt, %rd_tile, 1;
{_adv_stg("%r_stg", "%r_ph", "%r_stg2", "%r_ph2")}
  shl.b32 %r_t1, %r_stg2, 3; add.u32 %r_mb_cur, %r_mb, {mb_kf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w(f"L_WKF_{tag}", "%r_mb_cur", "%r_ph2")}
  mul.lo.u32 %r_t1, %r_stg2, {k_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1;
  add.u64 %rd_dk_cur, %rd_dk0, %rd_t0;
{_emit_qk()}
{osc_pre}
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w(f"L_WVF_{tag}", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {v_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1;
  add.u64 %rd_dv_cur, %rd_dv0, %rd_t0;
{_emit_pv(pv_src)}
{pp_rel}
  wgmma.wait_group.sync.aligned 1;
  shl.b32 %r_t1, %r_stg2, 3; add.u32 %r_mb_cur, %r_mb, {mb_ke}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  mul.lo.u64 %rd_k1, %rd_tnxt, {bc};
{_emit_sm1_and_pack(tag, "%rd_k1", dst_pfx=pk_dst)}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{osc_post}
  mov.u64 %rd_tile, %rd_tnxt;
  mov.u32 %r_stg, %r_stg2; mov.u32 %r_ph, %r_ph2;"""

    if is_fp8:
        vtr_ls = [
            "  and.b32 %r_dglo, %r_ltid, 15; shr.u32 %r_t0, %r_ltid, 4; and.b32 %r_pair, %r_t0, 1;",
            "  shr.u32 %r_w, %r_ltid, 5;",
            "  shl.b32 %r_dg, %r_pair, 4; or.b32 %r_dg, %r_dg, %r_dglo; shl.b32 %r_d, %r_dg, 2;",
            "  mul.lo.u32 %r_vrbase, %r_pair, 8192; add.u32 %r_vrbase, %r_vrbase, %r_sm_vr;",
            "  shl.b32 %r_t0, %r_dglo, 2; add.u32 %r_vrbase, %r_vrbase, %r_t0;",
            "  shl.b32 %r_vtbase, %r_d, 6; add.u32 %r_vtbase, %r_vtbase, %r_sm_vt;",
            "  and.b32 %r_swe, %r_dglo, 1; shl.b32 %r_swe, %r_swe, 1; or.b32 %r_swo, %r_swe, 1;",
        ]
        for kh in range(2):
            vt_kh_off = kh * 8192
            for j in range(4):
                vtr_ls.append(
                    f"  shl.b32 %r_blk, %r_w, 2; add.u32 %r_blk, %r_blk, {j}; xor.b32 %r_blk, %r_blk, %r_dglo;\n"
                    f"  shr.u32 %r_c16, %r_blk, 2; and.b32 %r_sub, %r_blk, 3;\n"
                    f"  shl.b32 %r_t0, %r_c16, 10; shl.b32 %r_t1, %r_sub, 7; add.u32 %r_t0, %r_t0, %r_t1;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_vrbase;\n"
                    f"  ld.shared.b32 %r_v0, [%r_t0+{kh * 4096 + 0}];\n"
                    f"  ld.shared.b32 %r_v1, [%r_t0+{kh * 4096 + 64}];\n"
                    f"  ld.shared.b32 %r_v2, [%r_t0+{kh * 4096 + 512}];\n"
                    f"  ld.shared.b32 %r_v3, [%r_t0+{kh * 4096 + 576}];\n"
                    f"  prmt.b32 %r_p0, %r_v0, %r_v1, 0x5140; prmt.b32 %r_p1, %r_v2, %r_v3, 0x5140;\n"
                    f"  prmt.b32 %r_p2, %r_v0, %r_v1, 0x7362; prmt.b32 %r_p3, %r_v2, %r_v3, 0x7362;\n"
                    f"  prmt.b32 %r_o0, %r_p0, %r_p1, 0x5410; prmt.b32 %r_o1, %r_p0, %r_p1, 0x7632;\n"
                    f"  prmt.b32 %r_o2, %r_p2, %r_p3, 0x5410; prmt.b32 %r_o3, %r_p2, %r_p3, 0x7632;\n"
                    f"  shl.b32 %r_sub4, %r_sub, 2;\n"
                    f"  xor.b32 %r_t0, %r_swe, %r_c16; shl.b32 %r_t0, %r_t0, 4; add.u32 %r_t0, %r_t0, %r_sub4; add.u32 %r_t0, %r_t0, %r_vtbase;\n"
                    f"  st.shared.b32 [%r_t0+{vt_kh_off + 0}], %r_o0; st.shared.b32 [%r_t0+{vt_kh_off + 64}], %r_o1;\n"
                    f"  xor.b32 %r_t0, %r_swo, %r_c16; shl.b32 %r_t0, %r_t0, 4; add.u32 %r_t0, %r_t0, %r_sub4; add.u32 %r_t0, %r_t0, %r_vtbase;\n"
                    f"  st.shared.b32 [%r_t0+{vt_kh_off + 128}], %r_o2; st.shared.b32 [%r_t0+{vt_kh_off + 192}], %r_o3;"
                )
        producer_body = f"""L_PRODUCER:
  setmaxnreg.dec.sync.aligned.u32 40;
  setp.eq.u64 %p0, %rd_ntiles, 0; @%p0 bra L_DONE;
  cvt.u32.u64 %r_h32, %rd_h; cvt.u32.u64 %r_hkv32, %rd_hkv;

  @!%p_lt0 bra L_P_START;
  add.u64 %rd_t0, %rd_qs, %rd_qtile; cvt.u32.u64 %r_qrow0, %rd_t0;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb], {q_wg_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm], [%rd_tmq, {{0, %r_h32, %r_qrow0}}], [%r_mb];
  add.u32 %r_t0, %r_sm, {q_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{64, %r_h32, %r_qrow0}}], [%r_mb];
  add.u32 %r_qrow0, %r_qrow0, 64; add.u32 %r_mb_cur, %r_mb, 8;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {q_wg_b};
  add.u32 %r_t0, %r_sm, {q1_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{0, %r_h32, %r_qrow0}}], [%r_mb_cur];
  add.u32 %r_t0, %r_sm, {q1_off + q_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{64, %r_h32, %r_qrow0}}], [%r_mb_cur];

  cvt.u32.u64 %r_krow, %rd_ks;
  add.u32 %r_mb_cur, %r_mb, {mb_kf};
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {k_tile_b};
  add.u32 %r_sm_off, %r_sm, {k_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, {k_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_mb_cur, %r_mb, {mb_vrf};
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {v_tile_b};
  add.u32 %r_sm_off, %r_sm, {vraw_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, 8192;
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];

L_P_START:
  mov.u64 %rd_tile, 0;
L_PROD_LOOP:
  setp.ge.u64 %p0, %rd_tile, %rd_ntiles; @%p0 bra L_DONE;
  add.u64 %rd_tnxt, %rd_tile, 1;

  @!%p_lt0 bra L_P_TRANSPOSE;
  setp.ge.u64 %p0, %rd_tnxt, %rd_ntiles; @%p0 bra L_P_TRANSPOSE;
  cvt.u32.u64 %r_t0, %rd_tnxt; rem.u32 %r_stg2, %r_t0, {n_stg};
  mul.lo.u64 %rd_t0, %rd_tnxt, 128; add.u64 %rd_t0, %rd_ks, %rd_t0; cvt.u32.u64 %r_krow, %rd_t0;

  setp.lt.u64 %p0, %rd_tnxt, {n_stg}; @%p0 bra L_P_LDK;
  sub.u32 %r_t1, %r_t0, {n_stg}; div.u32 %r_ph, %r_t1, {n_stg}; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_stg2, 3; add.u32 %r_mb_cur, %r_mb, {mb_ke}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WKE", "%r_mb_cur", "%r_ph")}
L_P_LDK:
  shl.b32 %r_t1, %r_stg2, 3; add.u32 %r_mb_cur, %r_mb, {mb_kf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {k_tile_b};
  mul.lo.u32 %r_sm_off, %r_stg2, {k_tile_b}; add.u32 %r_sm_off, %r_sm_off, %r_sm; add.u32 %r_sm_off, %r_sm_off, {k_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, {k_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];

  and.b32 %r_vrs, %r_t0, 1;
  setp.lt.u64 %p0, %rd_tnxt, 2; @%p0 bra L_P_LDVR;
  sub.u32 %r_t1, %r_t0, 2; shr.u32 %r_ph, %r_t1, 1; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_vrs, 3; add.u32 %r_mb_cur, %r_mb, {mb_vre}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WVRE", "%r_mb_cur", "%r_ph")}
L_P_LDVR:
  shl.b32 %r_t1, %r_vrs, 3; add.u32 %r_mb_cur, %r_mb, {mb_vrf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {v_tile_b};
  mul.lo.u32 %r_sm_off, %r_vrs, {v_tile_b}; add.u32 %r_sm_off, %r_sm_off, %r_sm; add.u32 %r_sm_off, %r_sm_off, {vraw_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, 8192;
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];

L_P_TRANSPOSE:
  cvt.u32.u64 %r_t0, %rd_tile; rem.u32 %r_stg, %r_t0, {n_stg};
  and.b32 %r_vrs, %r_t0, 1; shr.u32 %r_ph2, %r_t0, 1; and.b32 %r_ph2, %r_ph2, 1;
  shl.b32 %r_t1, %r_vrs, 3; add.u32 %r_mb_cur, %r_mb, {mb_vrf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WVRF", "%r_mb_cur", "%r_ph2")}
  setp.lt.u64 %p0, %rd_tile, {n_stg}; @%p0 bra L_P_DO_VTR;
  sub.u32 %r_t1, %r_t0, {n_stg}; div.u32 %r_ph, %r_t1, {n_stg}; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WVE", "%r_mb_cur", "%r_ph")}
L_P_DO_VTR:
  mul.lo.u32 %r_sm_vr, %r_vrs, {v_tile_b}; add.u32 %r_sm_vr, %r_sm_vr, %r_sm; add.u32 %r_sm_vr, %r_sm_vr, {vraw_base_off};
  mul.lo.u32 %r_sm_vt, %r_stg, {v_tile_b}; add.u32 %r_sm_vt, %r_sm_vt, %r_sm; add.u32 %r_sm_vt, %r_sm_vt, {v_base_off};
{chr(10).join(vtr_ls)}
  shl.b32 %r_t1, %r_vrs, 3; add.u32 %r_mb_cur, %r_mb, {mb_vre}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  fence.proxy.async.shared::cta;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  mov.u64 %rd_tile, %rd_tnxt;
  bra L_PROD_LOOP;"""
    else:
        # Persistent-capable BF16 Producer (when %p_pers is true, loops over work tiles with causal snake ordering
        # and overlaps next work tile's Q0/Q1 TMA load with previous tile's final P@V + epilogue via Q_empty mbar!).
        decode_bf16 = """  @!%p_pers bra L_DEC_SINGLE_{who};
  // Recompute nqt & grid from %r_qlen32 and %nctaid.x to save live registers across L_LOOP!
  add.u32 %r_nqt, %r_qlen32, 127; shr.u32 %r_nqt, %r_nqt, 7;
  mov.u32 %r_grid, %nctaid.x;
  mov.u32 %r_ew, %r_widx;
  @!%p_causal bra L_SN_OK_{who};
  div.u32 %r_t0, %r_widx, %r_grid;
  and.b32 %r_t1, %r_t0, 1; setp.eq.u32 %p0, %r_t1, 0; @%p0 bra L_SN_OK_{who};
  mul.lo.u32 %r_t0, %r_t0, %r_grid; sub.u32 %r_t1, %r_nwork, %r_t0;
  min.u32 %r_t1, %r_t1, %r_grid;
  sub.u32 %r_ew, %r_widx, %r_t0; sub.u32 %r_t1, %r_t1, 1; sub.u32 %r_ew, %r_t1, %r_ew;
  add.u32 %r_ew, %r_t0, %r_ew;
L_SN_OK_{who}:
  ld.param.s64 %rds_t, [p_H]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rd_H, %rds_t;
  ld.param.s64 %rds_t, [p_H_kv]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rd_Hkv, %rds_t;
  div.u64 %rd_G, %rd_H, %rd_Hkv;
  cvt.u32.u64 %r_t0, %rd_G; cvt.u32.u64 %r_t1, %rd_H;
  @%p_causal bra L_DEC_CAUSAL_{who};
  mul.lo.u32 %r_t1, %r_t0, %r_nqt;
  div.u32 %r_t0, %r_ew, %r_t1; rem.u32 %r_t1, %r_ew, %r_t1;
  cvt.u32.u64 %r_h32, %rd_Hkv;
  div.u32 %r_hkv32, %r_t0, %r_h32; cvt.u64.u32 %rd_b, %r_hkv32;
  rem.u32 %r_hkv32, %r_t0, %r_h32; cvt.u64.u32 %rd_hkv, %r_hkv32;
  cvt.u32.u64 %r_t0, %rd_G;
  div.u32 %r_h32, %r_t1, %r_t0; cvt.u64.u32 %rd_qt_ord, %r_h32;
  rem.u32 %r_t1, %r_t1, %r_t0;
  mad.lo.u32 %r_h32, %r_hkv32, %r_t0, %r_t1; cvt.u64.u32 %rd_h, %r_h32;
  bra L_DEC_DENSE_{who};
L_DEC_CAUSAL_{who}:
  ld.param.s64 %rds_t, [p_B]; max.s64 %rds_t, %rds_t, 0; cvt.u32.s64 %r_h32, %rds_t;
  mul.lo.u32 %r_h32, %r_h32, %r_t1;
  div.u32 %r_hkv32, %r_ew, %r_h32; rem.u32 %r_t0, %r_ew, %r_h32;
  sub.u32 %r_hkv32, %r_nqt, %r_hkv32; sub.u32 %r_hkv32, %r_hkv32, 1; cvt.u64.u32 %rd_qt_ord, %r_hkv32;
  div.u32 %r_h32, %r_t0, %r_t1; cvt.u64.u32 %rd_b, %r_h32;
  rem.u32 %r_h32, %r_t0, %r_t1; cvt.u64.u32 %rd_h, %r_h32;
  cvt.u32.u64 %r_t0, %rd_G; div.u32 %r_hkv32, %r_h32, %r_t0; cvt.u64.u32 %rd_hkv, %r_hkv32;
L_DEC_DENSE_{who}:
  shl.b64 %rd_qtile, %rd_qt_ord, 7;
  cvt.u64.u32 %rd_qlen, %r_qlen32; cvt.u64.s32 %rd_klen, %r_klen32;
  mul.lo.u64 %rd_qs, %rd_b, %rd_qlen;
  mul.lo.u64 %rd_ks, %rd_b, %rd_klen;
  bra L_DEC_NT_{who};
L_DEC_SINGLE_{who}:
  setp.ge.u64 %p0, %rd_qtile, %rd_qlen; @%p0 bra L_DONE;
L_DEC_NT_{who}:
  mov.u64 %rd_kmax, %rd_klen;
  @!%p_causal bra L_NT_{who};
  add.u64 %rd_t0, %rd_qtile, 128; add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_kmax, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_kmax, %rd_klen, %rd_t0;
L_NT_{who}:
  add.u64 %rd_ntiles, %rd_kmax, 127; shr.u64 %rd_ntiles, %rd_ntiles, 7;"""

        producer_body = f"""L_PRODUCER:
  setmaxnreg.dec.sync.aligned.u32 40;
  setp.ne.u32 %p0, %r_ltid, 0; @%p0 bra L_DONE;
  mov.u32 %r_qph, 0; mov.u32 %r_qfirst, 1;
  mov.u32 %r_pstg, 0; mov.u32 %r_pph, 0; mov.u32 %r_gkv, 0;
L_P_WORK:
  setp.ge.u32 %p0, %r_widx, %r_nwork; @%p0 bra L_DONE;
{decode_bf16.format(who="P")}
  setp.eq.u64 %p0, %rd_ntiles, 0; @%p0 bra L_P_NEXT_W;
  cvt.u32.u64 %r_h32, %rd_h; cvt.u32.u64 %r_hkv32, %rd_hkv;
  setp.ne.u32 %p0, %r_qfirst, 0; @%p0 bra L_P_LDQ;
  add.u32 %r_mb_cur, %r_mb, {mb_qe0};
{_w("L_P_WQE0", "%r_mb_cur", "%r_qph")}
  add.u32 %r_mb_cur, %r_mb, {mb_qe1};
{_w("L_P_WQE1", "%r_mb_cur", "%r_qph")}
  xor.b32 %r_qph, %r_qph, 1;
L_P_LDQ:
  mov.u32 %r_qfirst, 0;
  add.u64 %rd_t0, %rd_qs, %rd_qtile; cvt.u32.u64 %r_qrow0, %rd_t0;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb], {q_wg_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm], [%rd_tmq, {{0, %r_h32, %r_qrow0}}], [%r_mb];
  add.u32 %r_t0, %r_sm, {q_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{64, %r_h32, %r_qrow0}}], [%r_mb];
  add.u32 %r_qrow0, %r_qrow0, 64; add.u32 %r_mb_cur, %r_mb, 8;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {q_wg_b};
  add.u32 %r_t0, %r_sm, {q1_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{0, %r_h32, %r_qrow0}}], [%r_mb_cur];
  add.u32 %r_t0, %r_sm, {q1_off + q_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmq, {{64, %r_h32, %r_qrow0}}], [%r_mb_cur];

  mov.u64 %rd_tile, 0;
L_PROD_LOOP:
  setp.ge.u64 %p0, %rd_tile, %rd_ntiles; @%p0 bra L_P_NEXT_W;
  mul.lo.u64 %rd_t0, %rd_tile, 128; add.u64 %rd_t0, %rd_ks, %rd_t0; cvt.u32.u64 %r_krow, %rd_t0;

  setp.lt.u32 %p0, %r_gkv, {n_stg}; @%p0 bra L_P_LDK;
  xor.b32 %r_t0, %r_pph, 1;
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ke}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WKE", "%r_mb_cur", "%r_t0")}
L_P_LDK:
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {mb_kf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {k_tile_b};
  mul.lo.u32 %r_sm_off, %r_pstg, {k_tile_b}; add.u32 %r_sm_off, %r_sm_off, %r_sm; add.u32 %r_sm_off, %r_sm_off, {k_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, {k_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmk, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];

  setp.lt.u32 %p0, %r_gkv, {n_stg}; @%p0 bra L_P_LDV;
  xor.b32 %r_t0, %r_pph, 1;
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WVE", "%r_mb_cur", "%r_t0")}
L_P_LDV:
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {v_tile_b};
  mul.lo.u32 %r_sm_off, %r_pstg, {v_tile_b}; add.u32 %r_sm_off, %r_sm_off, %r_sm; add.u32 %r_sm_off, %r_sm_off, {v_base_off};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{0, %r_hkv32, %r_krow}}], [%r_mb_cur];
  add.u32 %r_sm_off, %r_sm_off, {k_slab_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmv, {{64, %r_hkv32, %r_krow}}], [%r_mb_cur];

  add.u64 %rd_tile, %rd_tile, 1; add.u32 %r_gkv, %r_gkv, 1;
{_adv_stg("%r_pstg", "%r_pph", "%r_pstg", "%r_pph")}
  bra L_PROD_LOOP;
L_P_NEXT_W:
  mov.u32 %r_t0, %nctaid.x; @!%p_pers mov.u32 %r_t0, 1;
  add.u32 %r_widx, %r_widx, %r_t0;
  bra L_P_WORK;"""

    extra_fp8_b32 = ", %r_v1, %r_v2, %r_v3, %r_p0, %r_p1, %r_p2, %r_p3, %r_o0, %r_o1, %r_o2, %r_o3" if is_fp8 else ""
    extra_fp8_u32 = ", %r_sm_vt, %r_sm_vr, %r_dglo, %r_pair, %r_w, %r_dg, %r_d, %r_blk, %r_c16, %r_sub, %r_vrbase, %r_vtbase, %r_swe, %r_swo, %r_sub4, %r_vrs, %r_b32, %r_qlen32, %r_ql0, %r_qr0" if is_fp8 else ", %r_pstg, %r_pph, %r_gkv, %r_qph, %r_qfirst, %r_nqt, %r_nwork, %r_widx, %r_ew, %r_grid, %r_b32, %r_qlen32, %r_ql0, %r_qr0"
    extra_pers_pred = "" if is_fp8 else ", %p_pers, %p_has_run"
    extra_pers_u64 = ""
    v_desc_setup = (
        f"  add.u64 %rd_dv0, %rd_dq0, {v_base_off >> 4};"
        if is_fp8
        else f"  add.u32 %r_t0, %r_sm, {v_base_off}; shr.u32 %r_t0, %r_t0, 4; cvt.u64.u32 %rd_dv0, %r_t0; or.b64 %rd_dv0, %rd_dv0, {v_desc_hi};"
    )

    if is_fp8:
        grid_setup = """  // L2-GQA grid: gx = G * qt, gy = B * H_kv
  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_Hkv; rem.u64 %rd_hkv, %rd_t0, %rd_Hkv;
  setp.ge.u64 %p0, %rd_b, %rd_B; @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_qt_ord, %rd_t0, %rd_G; rem.u64 %rd_gh, %rd_t0, %rd_G;
  mad.lo.u64 %rd_h, %rd_hkv, %rd_G, %rd_gh;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;
  mov.u32 %r_t1, %nctaid.x; cvt.u64.u32 %rd_t0, %r_t1; div.u64 %rd_nqt, %rd_t0, %rd_G;
  @%p_causal sub.u64 %rd_t0, %rd_nqt, 1;
  @%p_causal sub.u64 %rd_qt_ord, %rd_t0, %rd_qt_ord;
  shl.b64 %rd_qtile, %rd_qt_ord, 7;

  setp.eq.u64 %p_dense, %rd_cuq, 0;
  @%p_dense bra L_DENSE_RANGE;
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_idx, %rd_cuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_qs, %rs_s; cvt.u64.s32 %rd_qe, %rs_e;
  min.u64 %rd_qs, %rd_qs, %rd_totQ; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  sub.u64 %rd_qlen, %rd_qe, %rd_qs;
  add.u64 %rd_idx, %rd_cuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_ks, %rs_s; cvt.u64.s32 %rd_ke, %rs_e;
  min.u64 %rd_ks, %rd_ks, %rd_totK; min.u64 %rd_ke, %rd_ke, %rd_totK;
  sub.u64 %rd_klen, %rd_ke, %rd_ks;
  bra L_RANGE_OK;
L_DENSE_RANGE:
  div.u64 %rd_qlen, %rd_totQ, %rd_B; mul.lo.u64 %rd_qs, %rd_b, %rd_qlen; add.u64 %rd_qe, %rd_qs, %rd_qlen;
  div.u64 %rd_klen, %rd_totK, %rd_B; mul.lo.u64 %rd_ks, %rd_b, %rd_klen; add.u64 %rd_ke, %rd_ks, %rd_klen;
L_RANGE_OK:
  setp.ge.u64 %p0, %rd_qtile, %rd_qlen; @%p0 bra L_DONE;
  cvt.s32.u64 %r_klen32, %rd_klen;"""

        consumer_body = f"""  mov.u64 %rd_kmax, %rd_klen;
  @!%p_causal bra L_NT;
  add.u64 %rd_t0, %rd_qtile, 128; add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_kmax, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_kmax, %rd_klen, %rd_t0;
L_NT:
  add.u64 %rd_ntiles, %rd_kmax, 127; shr.u64 %rd_ntiles, %rd_ntiles, 7;

  @%p_is_prod bra L_PRODUCER;

  setmaxnreg.inc.sync.aligned.u32 232;
  shr.u32 %r_wid, %r_ltid, 5; and.b32 %r_lane, %r_ltid, 31;
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  setp.gt.f32 %p_pos_sc, %f_scale, 0f00000000;
  mul.f32 %f_scl2e, %f_scale, 0f3FB8AA3B;

  mov.u64 %rd_qwg, %rd_qtile; @%p_is_wg1 add.u64 %rd_qwg, %rd_qwg, 64;
  mov.u64 %rd_fast_kend, %rd_klen;
  @!%p_causal bra L_FK_OK;
  add.u64 %rd_t0, %rd_qwg, %rd_klen; add.u64 %rd_t0, %rd_t0, 1;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_fast_kend, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_fast_kend, %rd_klen, %rd_t0;
L_FK_OK:
  shl.b32 %r_t0, %r_wid, 4; add.u32 %r_t0, %r_t0, %r_grp; cvt.u64.u32 %rd_t0, %r_t0;
  add.u64 %rd_ql0, %rd_qwg, %rd_t0; add.u64 %rd_qr0, %rd_qs, %rd_ql0;
  cvt.u32.u64 %r_ql0, %rd_ql0; cvt.u32.u64 %r_qr0, %rd_qr0;
  cvt.u32.u64 %r_b32, %rd_b; cvt.u32.u64 %r_h32, %rd_h; cvt.u32.u64 %r_qlen32, %rd_qlen;
  mov.s32 %r_elim0, %r_klen32; mov.s32 %r_elim1, %r_klen32;
  @!%p_causal bra L_ELIM_OK;
  cvt.s32.u64 %rs_s, %rd_ql0; add.s32 %rs_e, %rs_s, %r_klen32;
  cvt.s32.u64 %rs_s, %rd_qlen; sub.s32 %rs_e, %rs_e, %rs_s; add.s32 %rs_e, %rs_e, 1;
  min.s32 %r_elim0, %r_klen32, %rs_e; add.s32 %rs_e, %rs_e, 8; min.s32 %r_elim1, %r_klen32, %rs_e;
L_ELIM_OK:

  mov.f32 %f_m0, 0fFF800000; mov.f32 %f_m1, 0fFF800000;
  mov.f32 %f_l0, 0f00000000; mov.f32 %f_l1, 0f00000000;
{chr(10).join(f"  mov.f32 {r}, 0f00000000;" for r in o_regs)}
  setp.eq.u64 %p0, %rd_ntiles, 0; @%p0 bra L_EPILOGUE;

  shr.u32 %r_t0, %r_sm, 4; cvt.u64.u32 %rd_dq0, %r_t0; or.b64 %rd_dq0, %rd_dq0, {desc_qk};
  mov.u64 %rd_dq_my, %rd_dq0; @%p_is_wg1 add.u64 %rd_dq_my, %rd_dq_my, {q_wg_b >> 4};
  add.u64 %rd_dk0, %rd_dq0, {k_base_off >> 4};
{v_desc_setup}

  mov.u32 %r_mb_cur, %r_mb; @%p_is_wg1 add.u32 %r_mb_cur, %r_mb_cur, 8;
{_w("L_WQ", "%r_mb_cur", "0")}

  @%p_is_wg1 bar.sync 2, 256;
  add.u32 %r_mb_cur, %r_mb, {mb_kf};
{_w("L_WKF0", "%r_mb_cur", "0")}
  mov.u64 %rd_dk_cur, %rd_dk0;
{_emit_qk()}
  wgmma.wait_group.sync.aligned 0;
  add.u32 %r_mb_cur, %r_mb, {mb_ke}; mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{pp_rel}

  mov.u64 %rd_k0, 0;
{_emit_sm1_and_pack("PRO", "%rd_k0", dst_pfx="%a")}

  sub.u64 %rd_ntm1, %rd_ntiles, 1;
  mov.u64 %rd_tile, 0; mov.u32 %r_stg, 0; mov.u32 %r_ph, 0;
L_LOOP:
  setp.ge.u64 %p0, %rd_tile, %rd_ntm1; @%p0 bra L_END_A;
{_emit_step("EV", "%a", "%b")}
  setp.ge.u64 %p0, %rd_tile, %rd_ntm1; @%p0 bra L_END_B;
{_emit_step("OD", "%b", "%a")}
  bra L_LOOP;

L_END_A:
  @!%p_is_wg1 bar.sync 1, 256; @%p_is_wg1 bar.sync 2, 256;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_WVF_EA", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {v_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1; add.u64 %rd_dv_cur, %rd_dv0, %rd_t0;
{_emit_pv("%a")}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{pp_rel}
  bra L_EPILOGUE;

L_END_B:
  @!%p_is_wg1 bar.sync 1, 256; @%p_is_wg1 bar.sync 2, 256;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_WVF_EB", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {v_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1; add.u64 %rd_dv_cur, %rd_dv0, %rd_t0;
{_emit_pv("%b")}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{pp_rel}

L_EPILOGUE:
{chr(10).join(ep_lines)}
  bra L_DONE;"""
    else:
        grid_setup = """  div.u64 %rd_G, %rd_H, %rd_Hkv;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;
  setp.eq.u64 %p_dense, %rd_cuq, 0;
  mov.u32 %r_t0, %nctaid.y; setp.eq.u32 %p_pers, %r_t0, 1;
  and.pred %p_pers, %p_pers, %p_dense;
  @%p_pers bra L_PERS_SETUP;

  // Non-persistent jagged / 2D-grid path (gx = G * qt, gy = B * H_kv): 1 work tile per CTA.
  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_Hkv; rem.u64 %rd_hkv, %rd_t0, %rd_Hkv;
  setp.ge.u64 %p0, %rd_b, %rd_B; @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_qt_ord, %rd_t0, %rd_G; rem.u64 %rd_gh, %rd_t0, %rd_G;
  mad.lo.u64 %rd_h, %rd_hkv, %rd_G, %rd_gh;
  mov.u32 %r_t1, %nctaid.x; cvt.u64.u32 %rd_t0, %r_t1; div.u64 %rd_nqt, %rd_t0, %rd_G;
  @%p_causal sub.u64 %rd_t0, %rd_nqt, 1;
  @%p_causal sub.u64 %rd_qt_ord, %rd_t0, %rd_qt_ord;
  shl.b64 %rd_qtile, %rd_qt_ord, 7;
  @%p_dense bra L_DENSE_SINGLE;
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_idx, %rd_cuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_qs, %rs_s; cvt.u64.s32 %rd_qe, %rs_e;
  min.u64 %rd_qs, %rd_qs, %rd_totQ; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  sub.u64 %rd_qlen, %rd_qe, %rd_qs;
  add.u64 %rd_idx, %rd_cuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_ks, %rs_s; cvt.u64.s32 %rd_ke, %rs_e;
  min.u64 %rd_ks, %rd_ks, %rd_totK; min.u64 %rd_ke, %rd_ke, %rd_totK;
  sub.u64 %rd_klen, %rd_ke, %rd_ks;
  bra L_SINGLE_OK;
L_DENSE_SINGLE:
  div.u64 %rd_qlen, %rd_totQ, %rd_B; mul.lo.u64 %rd_qs, %rd_b, %rd_qlen; add.u64 %rd_qe, %rd_qs, %rd_qlen;
  div.u64 %rd_klen, %rd_totK, %rd_B; mul.lo.u64 %rd_ks, %rd_b, %rd_klen; add.u64 %rd_ke, %rd_ks, %rd_klen;
L_SINGLE_OK:
  setp.ge.u64 %p0, %rd_qtile, %rd_qlen; @%p0 bra L_DONE;
  mov.u32 %r_widx, 0; mov.u32 %r_nwork, 1;
  bra L_RANGE_OK;

L_PERS_SETUP:
  div.u64 %rd_qlen, %rd_totQ, %rd_B; div.u64 %rd_klen, %rd_totK, %rd_B;
  setp.eq.u64 %p0, %rd_qlen, 0; @%p0 bra L_DONE;
  add.u64 %rd_nqt, %rd_qlen, 127; shr.u64 %rd_nqt, %rd_nqt, 7;
  setp.gt.u64 %p0, %rd_B, 2147483647; @%p0 bra L_DONE;
  setp.gt.u64 %p0, %rd_H, 2147483647; @%p0 bra L_DONE;
  setp.gt.u64 %p0, %rd_nqt, 2147483647; @%p0 bra L_DONE;
  mul.lo.u64 %rd_t0, %rd_B, %rd_H; setp.gt.u64 %p0, %rd_t0, 2147483647; @%p0 bra L_DONE;
  mul.lo.u64 %rd_t0, %rd_t0, %rd_nqt; setp.gt.u64 %p0, %rd_t0, 2147483647; @%p0 bra L_DONE;
  cvt.u32.u64 %r_nwork, %rd_t0;
  mov.u32 %r_widx, %ctaid.x;
L_RANGE_OK:
  cvt.u32.u64 %r_qlen32, %rd_qlen; cvt.s32.u64 %r_klen32, %rd_klen;"""

        consumer_body = f"""  @%p_is_prod bra L_PRODUCER;

  setmaxnreg.inc.sync.aligned.u32 232;
  mov.u32 %r_t0, %tid.x; and.b32 %r_t0, %r_t0, 3; shl.b32 %r_csub2, %r_t0, 1;
  setp.gt.f32 %p_pos_sc, %f_scale, 0f00000000;
  mul.f32 %f_scl2e, %f_scale, 0f3FB8AA3B;
  shr.u32 %r_t0, %r_sm, 4; cvt.u64.u32 %rd_dq0, %r_t0; or.b64 %rd_dq0, %rd_dq0, {desc_qk};
  mov.u64 %rd_dq_my, %rd_dq0; @%p_is_wg1 add.u64 %rd_dq_my, %rd_dq_my, {q_wg_b >> 4};
  add.u64 %rd_dk0, %rd_dq0, {k_base_off >> 4};
{v_desc_setup}
  mov.u32 %r_qph, 0; mov.u32 %r_stg, 0; mov.u32 %r_ph, 0;
  setp.ne.u32 %p_has_run, 0, 0;

L_C_WORK:
  setp.ge.u32 %p0, %r_widx, %r_nwork; @%p0 bra L_DONE;
{decode_bf16.format(who="C")}
  mov.u64 %rd_qwg, %rd_qtile; @%p_is_wg1 add.u64 %rd_qwg, %rd_qwg, 64;
  mov.u64 %rd_fast_kend, %rd_klen;
  @!%p_causal bra L_FK_OK;
  add.u64 %rd_t0, %rd_qwg, %rd_klen; add.u64 %rd_t0, %rd_t0, 1;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_fast_kend, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_fast_kend, %rd_klen, %rd_t0;
L_FK_OK:
  mov.u32 %r_t1, %tid.x; and.b32 %r_t1, %r_t1, 127;
  shr.u32 %r_wid, %r_t1, 5; and.b32 %r_lane, %r_t1, 31; shr.u32 %r_grp, %r_lane, 2;
  shl.b32 %r_t0, %r_wid, 4; add.u32 %r_t0, %r_t0, %r_grp; cvt.u64.u32 %rd_t0, %r_t0;
  add.u64 %rd_ql0, %rd_qwg, %rd_t0; add.u64 %rd_qr0, %rd_qs, %rd_ql0;
  cvt.u32.u64 %r_ql0, %rd_ql0; cvt.u32.u64 %r_qr0, %rd_qr0;
  cvt.u32.u64 %r_b32, %rd_b; cvt.u32.u64 %r_h32, %rd_h; cvt.u32.u64 %r_qlen32, %rd_qlen;
  mov.s32 %r_elim0, %r_klen32; mov.s32 %r_elim1, %r_klen32;
  @!%p_causal bra L_ELIM_OK;
  cvt.s32.u64 %rs_s, %rd_ql0; add.s32 %rs_e, %rs_s, %r_klen32;
  cvt.s32.u64 %rs_s, %rd_qlen; sub.s32 %rs_e, %rs_e, %rs_s; add.s32 %rs_e, %rs_e, 1;
  min.s32 %r_elim0, %r_klen32, %rs_e; add.s32 %rs_e, %rs_e, 8; min.s32 %r_elim1, %r_klen32, %rs_e;
L_ELIM_OK:

  mov.f32 %f_m0, 0fFF800000; mov.f32 %f_m1, 0fFF800000;
  mov.f32 %f_l0, 0f00000000; mov.f32 %f_l1, 0f00000000;
{chr(10).join(f"  mov.f32 {r}, 0f00000000;" for r in o_regs)}
  setp.eq.u64 %p0, %rd_ntiles, 0; @%p0 bra L_EPILOGUE;

  // Lockstep entry across persistent work tiles (zero deadlock even when ntiles==0 tiles are interspersed!):
  // On tile>0 WG0 consumes WG1's prior L_END bar.arrive 1 before starting next Q@K; WG1 always waits on bar.sync 2.
  not.pred %p0, %p_is_wg1; and.pred %p0, %p0, %p_has_run;
  @%p0 bar.sync 1, 256;
  setp.eq.u32 %p_has_run, 0, 0;

  mov.u32 %r_mb_cur, %r_mb; @%p_is_wg1 add.u32 %r_mb_cur, %r_mb_cur, 8;
{_w("L_WQ", "%r_mb_cur", "%r_qph")}
  xor.b32 %r_qph, %r_qph, 1;

  @%p_is_wg1 bar.sync 2, 256;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_kf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_WKF0", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {k_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1; add.u64 %rd_dk_cur, %rd_dk0, %rd_t0;
{_emit_qk()}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ke}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{pp_rel}

  mov.u64 %rd_k0, 0;
{_emit_sm1_and_pack("PRO", "%rd_k0", dst_pfx="%a")}

  sub.u64 %rd_ntm1, %rd_ntiles, 1;
  mov.u64 %rd_tile, 0;
L_LOOP:
  setp.ge.u64 %p0, %rd_tile, %rd_ntm1; @%p0 bra L_END_A;
{_emit_step("EV", "%a", "%b")}
  setp.ge.u64 %p0, %rd_tile, %rd_ntm1; @%p0 bra L_END_B;
{_emit_step("OD", "%b", "%a")}
  bra L_LOOP;

L_END_A:
  add.u32 %r_mb_cur, %r_mb, {mb_qe0}; @%p_is_wg1 add.u32 %r_mb_cur, %r_mb_cur, 8;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  @!%p_is_wg1 bar.sync 1, 256; @%p_is_wg1 bar.sync 2, 256;
{_emit_rescale_only("EA")}
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_WVF_EA", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {v_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1; add.u64 %rd_dv_cur, %rd_dv0, %rd_t0;
{_emit_pv("%a")}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{_adv_stg("%r_stg", "%r_ph", "%r_stg", "%r_ph")}
{pp_rel}
  bra L_EPILOGUE;

L_END_B:
  add.u32 %r_mb_cur, %r_mb, {mb_qe0}; @%p_is_wg1 add.u32 %r_mb_cur, %r_mb_cur, 8;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  @!%p_is_wg1 bar.sync 1, 256; @%p_is_wg1 bar.sync 2, 256;
{_emit_rescale_only("EB")}
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_vf}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_WVF_EB", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {v_tile_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1; add.u64 %rd_dv_cur, %rd_dv0, %rd_t0;
{_emit_pv("%b")}
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {mb_ve}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
{_adv_stg("%r_stg", "%r_ph", "%r_stg", "%r_ph")}
{pp_rel}

L_EPILOGUE:
{chr(10).join(ep_lines)}
L_C_NEXT_W:
  mov.u32 %r_t0, %nctaid.x; @!%p_pers mov.u32 %r_t0, 1;
  add.u32 %r_widx, %r_widx, %r_t0;
  bra L_C_WORK;"""

    ptx = f"""{PTX_HEADER_SM90A}
.extern .shared .align 1024 .b8 dyn_smem[];

.visible .entry {name}(
  .param .align 64 .b8 p_tmap_q[128],
  .param .align 64 .b8 p_tmap_k[128],
  .param .align 64 .b8 p_tmap_v[128],
  .param .u64 p_cu_q,
  .param .u64 p_cu_k,
  .param .u64 p_out,
  .param .u64 p_lse,
  .param .s64 p_B,
  .param .s64 p_total_q,
  .param .s64 p_total_k,
  .param .s64 p_H,
  .param .s64 p_H_kv,
  .param .f32 p_eff_scale,
  .param .f32 p_out_scale,
  .param .s32 p_mode
)
.reqntid 384, 1, 1
{{
  .shared .align 8 .u64 mbar[{n_mb}];
  .reg .pred %p0, %p_t0, %p_t1, %p_lt0, %p_causal, %p_hstu, %p_dense, %p_norm, %p_pos_sc, %p_fast, %p_vis{extra_pers_pred};
  .reg .pred %p_r0, %p_r1, %p_v0, %p_v1, %p_l0v, %p_l1v, %p_c0, %p_lse, %p_oaln, %p_is_wg1, %p_is_prod;
  .reg .b16 %h0, %h1;
  .reg .b32 {", ".join(a_regs)}, {", ".join(b_regs)}, %r_v0{extra_fp8_b32};
  .reg .u32 %r_tid, %r_wg, %r_ltid, %r_wid, %r_lane, %r_grp, %r_csub, %r_csub2, %r_sm, %r_mb;
  .reg .u32 %r_h32, %r_hkv32, %r_qrow0, %r_krow, %r_stg, %r_stg2, %r_ph, %r_ph2, %r_mb_cur, %r_t0, %r_t1, %r_sm_off{extra_fp8_u32};
  .reg .s32 %rs_s, %rs_e, %rs_mode, %r_k0, %r_kc, %r_klen32, %r_elim0, %r_elim1;
  .reg .s64 %rds_t;
  .reg .u64 %rd_tmq, %rd_tmk, %rd_tmv, %rd_cuq, %rd_cuk, %rd_out, %rd_lse;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_b, %rd_h, %rd_G, %rd_hkv, %rd_qt_ord, %rd_gh, %rd_nqt{extra_pers_u64};
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_qtile, %rd_qwg;
  .reg .u64 %rd_qr0, %rd_qr1, %rd_ql0, %rd_ql1, %rd_kmax, %rd_fast_kend;
  .reg .u64 %rd_k0, %rd_k1, %rd_dq0, %rd_dq_my, %rd_dk0, %rd_dv0, %rd_dk_cur, %rd_dv_cur, %rd_da, %rd_db;
  .reg .u64 %rd_ob0, %rd_ob1, %rd_idx, %rd_t0, %rd_tile, %rd_ntiles, %rd_ntm1, %rd_tnxt;
  .reg .f32 %f_scale, %f_scl2e, %f_osc, %f_m0, %f_m1, %f_l0, %f_l1, %f_rm0, %f_rm0b, %f_rm1, %f_rm1b;
  .reg .f32 %f_nm0, %f_nm1, %f_nml0, %f_nml1, %f_al0, %f_al1, %f_rs0, %f_rs0b, %f_rs1, %f_rs1b, %f_inv0, %f_inv1, %f_rinv0, %f_rinv1, %ft0;
  .reg .f32 {", ".join(s_regs)};
  .reg .f32 {", ".join(o_regs)};

  mov.b64 %rd_t0, p_tmap_q; cvta.param.u64 %rd_tmq, %rd_t0;
  mov.b64 %rd_t0, p_tmap_k; cvta.param.u64 %rd_tmk, %rd_t0;
  mov.b64 %rd_t0, p_tmap_v; cvta.param.u64 %rd_tmv, %rd_t0;
  ld.param.u64 %rd_cuq, [p_cu_q]; ld.param.u64 %rd_cuk, [p_cu_k];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.f32 %f_scale, [p_eff_scale];
  ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_B, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_H, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0; @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv; setp.ne.u64 %p0, %rd_t0, 0; @%p0 bra L_DONE;

{grid_setup}

  mov.u32 %r_tid, %tid.x; shr.u32 %r_wg, %r_tid, 7; and.b32 %r_ltid, %r_tid, 127;
  setp.eq.u32 %p_t0, %r_tid, 0; setp.eq.u32 %p_lt0, %r_ltid, 0;
  setp.eq.u32 %p_is_prod, %r_wg, 2; setp.eq.u32 %p_is_wg1, %r_wg, 1;

  mov.u32 %r_sm, dyn_smem; add.u32 %r_sm, %r_sm, 1023; and.b32 %r_sm, %r_sm, 0xfffffc00;
  mov.u32 %r_mb, mbar;
{chr(10).join(init_mb)}
  fence.mbarrier_init.release.cluster;
  bar.sync 0;

{consumer_body}

{producer_body}

L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_sm90a_jagged_attn_fwd_ptx(
    dt: str = "bf16",
    head_dim: int = 128,
    out_dt: str | None = None,
) -> Tuple[str, str]:
    """Hopper sm_90a WGMMA + 3D-TMA Fused Jagged Attention Forward (D in {64, 128, 192, 256}).

    Architecture:
      - D=128: 3-WG Warp-Specialized Ping-Pong FA3 (bx=384, BM=128, BC=128, L2-GQA grid).
      - D in {64, 192, 256}: 1-WG (bx=128, BM=64, BC=64, grid (B*H, ceil(max_q/64))).
    """
    if dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported dt={dt!r}")
    if head_dim not in ATTN_HEAD_DIMS:
        raise ValueError(f"Unsupported head_dim={head_dim}; expected {ATTN_HEAD_DIMS}")
    if out_dt is None:
        out_dt = dt
    if out_dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported out_dt={out_dt!r}")
    if head_dim == 128:
        return _emit_sm90a_ws_attn_d128_ptx(dt, out_dt)

    is_fp8 = dt == "e4m3"
    eb = 1 if is_fp8 else 2
    n_slabs = head_dim // 64
    slab_bytes = 64 * 64 * eb
    desc_hi = WGMMA_DESC_SWZ64 if is_fp8 else WGMMA_DESC_SWZ128

    # Dynamic smem layout offsets
    q_off = 0
    k0_off = n_slabs * slab_bytes
    k1_off = k0_off + n_slabs * slab_bytes
    v_off = k1_off + n_slabs * slab_bytes
    v_raw_off = v_off + n_slabs * slab_bytes  # used only for FP8

    name = f"alien_sm90a_jag_attn_fwd_{dt}_{out_dt}_d{head_dim}"

    # Register declarations
    s_regs = [f"%s_{i}" for i in range(32)]
    o_regs = [f"%o_{sl}_{i}" for sl in range(n_slabs) for i in range(32)]
    s_list = ",".join(s_regs)

    # TMA load snippets for Q (all slabs), K (stage stg), V (all slabs)
    tma_q_lines: List[str] = []
    for sl in range(n_slabs):
        tma_q_lines.append(
            f"  @%p_t0 add.u32 %r_t0, %r_sm, {q_off + sl * slab_bytes};\n"
            f"  @%p_t0 cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
            f"[%r_t0], [%rd_tmq, {{{sl * 64}, %r_h32, %r_qrow0}}], [%r_mbq];"
        )

    def _tma_k_block(stg_off: int, mb_reg: str, krow_reg: str) -> str:
        out = [f"  @%p_t0 mbarrier.arrive.expect_tx.shared::cta.b64 _, [{mb_reg}], {n_slabs * slab_bytes};"]
        for sl in range(n_slabs):
            out.append(
                f"  @%p_t0 add.u32 %r_t0, %r_sm, {stg_off + sl * slab_bytes};\n"
                f"  @%p_t0 cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
                f"[%r_t0], [%rd_tmk, {{{sl * 64}, %r_hkv32, {krow_reg}}}], [{mb_reg}];"
            )
        return "\n".join(out)

    # WGMMA Q @ K^T across n_slabs (each slab has width 64 elems: 4 k-steps of 16 BF16, or 2 k-steps of 32 FP8)
    k_steps_per_slab = 2 if is_fp8 else 4
    qk_lines: List[str] = ["  wgmma.fence.sync.aligned;"]
    for sl in range(n_slabs):
        q_sl_sh = (q_off + sl * slab_bytes) >> 4
        k_sl_sh = (sl * slab_bytes) >> 4
        for ks in range(k_steps_per_slab):
            sc_d = 0 if (sl == 0 and ks == 0) else 1
            step_sh = ks * 2  # +32 bytes >> 4 = +2 for both 16 BF16 and 32 FP8!
            qk_lines.append(f"  add.u64 %rd_da, %rd_dq0, {q_sl_sh + step_sh};")
            qk_lines.append(f"  add.u64 %rd_db, %rd_dkbase, {k_sl_sh + step_sh};")
            if is_fp8:
                qk_lines.append(
                    f"  wgmma.mma_async.sync.aligned.m64n64k32.f32.e4m3.e4m3 {{{s_list}}}, %rd_da, %rd_db, {sc_d}, 1, 1;"
                )
            else:
                qk_lines.append(
                    f"  wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 {{{s_list}}}, %rd_da, %rd_db, {sc_d}, 1, 1, 0, 0;"
                )
    qk_lines.append("  wgmma.commit_group.sync.aligned;")
    qk_lines.append("  wgmma.wait_group.sync.aligned 0;")

    # Mask + scale S[0..31] (8 column tiles of 8 cols; each tile nt has 4 regs: (r0,c0), (r0,c1), (r1,c0), (r1,c1))
    # Remember WGMMA m64n64 fragment layout:
    #   warp w = tid >> 5 (0..3), lane = tid & 31, grp = lane >> 2 (0..7), csub = lane & 3 (0..3)
    #   row0 = w*16 + grp, row1 = row0 + 8
    #   s[4*nt + 0..3] = (row0, nt*8 + 2*csub), (row0, nt*8 + 2*csub+1), (row1, nt*8 + 2*csub), (row1, nt*8 + 2*csub+1)
    mask_lines: List[str] = []
    for nt in range(8):
        for ci in range(2):
            c_off = nt * 8 + ci
            sr0 = f"%s_{4 * nt + ci}"
            sr1 = f"%s_{4 * nt + 2 + ci}"
            mask_lines.append(
                f"  add.u64 %rd_kc, %rd_k0, {c_off}; add.u64 %rd_kc, %rd_kc, %rd_csub2;\n"
                f"  setp.lt.u64 %p_kb, %rd_kc, %rd_klen;\n"
                f"  add.u64 %rd_kcp, %rd_kc, %rd_qlen;\n"
                f"  mul.f32 {sr0}, {sr0}, %f_scale; mul.f32 {sr1}, {sr1}, %f_scale;\n"
                f"  setp.le.u64 %p_cm, %rd_kcp, %rd_qlk0; @!%p_causal setp.eq.u32 %p_cm, 0, 0;\n"
                f"  and.pred %p_vis, %p_kb, %p_cm;\n"
                f"  @!%p_vis selp.f32 {sr0}, 0f00000000, 0fFF800000, %p_hstu;\n"
                f"  setp.le.u64 %p_cm, %rd_kcp, %rd_qlk1; @!%p_causal setp.eq.u32 %p_cm, 0, 0;\n"
                f"  and.pred %p_vis, %p_kb, %p_cm;\n"
                f"  @!%p_vis selp.f32 {sr1}, 0f00000000, 0fFF800000, %p_hstu;"
            )

    # Online Softmax / HSTU SiLU over 64 KV columns (8 tiles = 16 values per row per thread!)
    sm_lines: List[str] = ["  @%p_hstu bra L_HSTU_ACT;"]
    sm_lines.append("  mov.f32 %f_rm0, 0fFF800000; mov.f32 %f_rm1, 0fFF800000;")
    for nt in range(8):
        sm_lines.append(
            f"  max.NaN.f32 %f_rm0, %f_rm0, %s_{4*nt+0}; max.NaN.f32 %f_rm0, %f_rm0, %s_{4*nt+1};\n"
            f"  max.NaN.f32 %f_rm1, %f_rm1, %s_{4*nt+2}; max.NaN.f32 %f_rm1, %f_rm1, %s_{4*nt+3};"
        )
    # 4-thread horizontal reduction (csub 0..3 -> xor 2, xor 1)
    sm_lines.append(
        "  shfl.sync.bfly.b32 %ft0, %f_rm0, 2, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm0, 1, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm1, 2, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm1, 1, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
        "  max.NaN.f32 %f_nm0, %f_m0, %f_rm0; max.NaN.f32 %f_nm1, %f_m1, %f_rm1;\n"
        "  setp.gtu.f32 %p_v0, %f_nm0, 0fFF000000; setp.gtu.f32 %p_v1, %f_nm1, 0fFF000000;\n"
        "  mov.f32 %f_al0, 0f3F800000; mov.f32 %f_al1, 0f3F800000;\n"
        "  sub.f32 %ft0, %f_m0, %f_nm0; mul.f32 %ft0, %ft0, 0f3FB8AA3B;\n"
        "  @%p_v0 ex2.approx.ftz.f32 %f_al0, %ft0;\n"
        "  sub.f32 %ft0, %f_m1, %f_nm1; mul.f32 %ft0, %ft0, 0f3FB8AA3B;\n"
        "  @%p_v1 ex2.approx.ftz.f32 %f_al1, %ft0;\n"
        "  mul.f32 %f_l0, %f_l0, %f_al0; mul.f32 %f_l1, %f_l1, %f_al1;\n"
        "  mov.f32 %f_m0, %f_nm0; mov.f32 %f_m1, %f_nm1;"
    )
    for sl in range(n_slabs):
        for nt in range(8):
            sm_lines.append(
                f"  mul.f32 %o_{sl}_{4*nt+0}, %o_{sl}_{4*nt+0}, %f_al0; mul.f32 %o_{sl}_{4*nt+1}, %o_{sl}_{4*nt+1}, %f_al0;\n"
                f"  mul.f32 %o_{sl}_{4*nt+2}, %o_{sl}_{4*nt+2}, %f_al1; mul.f32 %o_{sl}_{4*nt+3}, %o_{sl}_{4*nt+3}, %f_al1;"
            )
    sm_lines.append("  mov.f32 %f_rs0, 0f00000000; mov.f32 %f_rs1, 0f00000000;")
    for nt in range(8):
        for q, mr, vp, rsr in [(0, "%f_m0", "%p_v0", "%f_rs0"), (1, "%f_m0", "%p_v0", "%f_rs0"),
                               (2, "%f_m1", "%p_v1", "%f_rs1"), (3, "%f_m1", "%p_v1", "%f_rs1")]:
            sr = f"%s_{4*nt+q}"
            sm_lines.append(
                f"  sub.f32 %ft0, {sr}, {mr}; mul.f32 %ft0, %ft0, 0f3FB8AA3B;\n"
                f"  ex2.approx.ftz.f32 {sr}, %ft0; @!{vp} mov.f32 {sr}, 0f00000000;\n"
                f"  add.f32 {rsr}, {rsr}, {sr};"
            )
    sm_lines.append(
        "  shfl.sync.bfly.b32 %ft0, %f_rs0, 2, 31, 0xffffffff; add.f32 %f_rs0, %f_rs0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs0, 1, 31, 0xffffffff; add.f32 %f_rs0, %f_rs0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs1, 2, 31, 0xffffffff; add.f32 %f_rs1, %f_rs1, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs1, 1, 31, 0xffffffff; add.f32 %f_rs1, %f_rs1, %ft0;\n"
        "  add.f32 %f_l0, %f_l0, %f_rs0; add.f32 %f_l1, %f_l1, %f_rs1;\n"
        "  bra L_PV_PREP;\n"
        "L_HSTU_ACT:"
    )
    for i in range(32):
        sr = f"%s_{i}"
        sm_lines.append(
            f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B; min.f32 %ft0, %ft0, 0f42FC0000; max.f32 %ft0, %ft0, 0fC2FC0000;\n"
            f"  ex2.approx.ftz.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.ftz.f32 %ft0, %ft0;\n"
            f"  setp.lt.f32 %p_t1, {sr}, 0fC2B00000; @%p_t1 mov.f32 %ft0, 0f00000000;\n"
            f"  mul.f32 {sr}, {sr}, %ft0;"
        )
    sm_lines.append("L_PV_PREP:")

    # P @ V WGMMA RS-mode across n_slabs
    pv_lines: List[str] = []
    if is_fp8:
        # Scale softmax P by 256.0 before E4M3 pack (undone by 1/256.0 in epilogue; HSTU uses 1.0)
        pv_lines.append("  selp.f32 %f_psc, 0f3F800000, 0f43800000, %p_hstu;")
        for i in range(32):
            pv_lines.append(f"  mul.f32 %s_{i}, %s_{i}, %f_psc;")
        # Pack 64 KV columns into 2 k-steps of 32 FP8 cols: k0=(nt 0..3), k1=(nt 4..7)
        # With bijection perm(r) on V_T: a0=(nt0_0,nt0_1,nt1_0,nt1_1), a1=(nt0_2,nt0_3,nt1_2,nt1_3),
        #                                a2=(nt2_0,nt2_1,nt3_0,nt3_1), a3=(nt2_2,nt2_3,nt3_2,nt3_3)
        for ks, base_nt in enumerate((0, 4)):
            for ai, (ta, tb, q0, q1) in enumerate([
                (base_nt + 0, base_nt + 1, 0, 1),
                (base_nt + 0, base_nt + 1, 2, 3),
                (base_nt + 2, base_nt + 3, 0, 1),
                (base_nt + 2, base_nt + 3, 2, 3),
            ]):
                pv_lines.append(f"  cvt.rn.satfinite.e4m3x2.f32 %h0, %s_{4*ta+q1}, %s_{4*ta+q0};")
                pv_lines.append(f"  cvt.rn.satfinite.e4m3x2.f32 %h1, %s_{4*tb+q1}, %s_{4*tb+q0};")
                pv_lines.append(f"  mov.b32 %a{ks}_{ai}, {{%h0, %h1}};")

        # For each slab: TMA-load V_raw[64,64] -> transpose with bijection perm into V_T[64,64] SWIZZLE_64B -> WGMMA!
        for sl in range(n_slabs):
            o_sl_list = ",".join(f"%o_{sl}_{i}" for i in range(32))
            vt_sl_off = v_off + sl * slab_bytes
            pv_lines.append(
                f"  // Slab {sl}: TMA V_raw (SWIZZLE_NONE) -> transpose+perm into SWIZZLE_64B V_T\n"
                f"  @%p_t0 mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mbv], {slab_bytes};\n"
                f"  @%p_t0 add.u32 %r_t0, %r_sm, {v_raw_off};\n"
                f"  @%p_t0 cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
                f"[%r_t0], [%rd_tmv, {{{sl * 64}, %r_hkv32, %r_krow_cur}}], [%r_mbv];\n"
                f"L_WV_{sl}:\n"
                f"  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [%r_mbv], %r_phv;\n"
                f"  @!%p_t1 bra L_WV_{sl};\n"
                f"  xor.b32 %r_phv, %r_phv, 1;\n"
                f"  // Transpose V_raw[perm(r), d_col] -> V_T[d_col, swz64(r)] (8 x b32 stores/thread)\n"
                f"  and.b32 %r_dc, %r_tid, 63; shr.u32 %r_rh, %r_tid, 6; shl.b32 %r_rh, %r_rh, 5;\n"
                f"  shr.u32 %r_swm, %r_dc, 1; and.b32 %r_swm, %r_swm, 3;\n"
                f"  shl.b32 %r_vtd, %r_dc, 6; add.u32 %r_vtd, %r_vtd, %r_sm; add.u32 %r_vtd, %r_vtd, {vt_sl_off};\n"
                f"  add.u32 %r_vrbase, %r_sm, {v_raw_off}; add.u32 %r_vrbase, %r_vrbase, %r_dc;"
            )
            for g in range(8):
                pv_lines.append(f"  add.u32 %r_rb, %r_rh, {g * 4};")
                for bi in range(4):
                    # Exact gather bijection: V_T[d, s] = V_raw[real(s), d]
                    # real(s) = (s & ~15) | ((s & 2) << 2) | ((s & 12) >> 1) | (s & 1)
                    pv_lines.append(
                        f"  add.u32 %r_rr, %r_rb, {bi};\n"
                        f"  and.b32 %r_t0, %r_rr, 0xfffffff1;\n"
                        f"  and.b32 %r_t1, %r_rr, 2;  shl.b32 %r_t1, %r_t1, 2; or.b32 %r_t0, %r_t0, %r_t1;\n"
                        f"  and.b32 %r_t1, %r_rr, 12; shr.u32 %r_t1, %r_t1, 1; or.b32 %r_t0, %r_t0, %r_t1;\n"
                        f"  shl.b32 %r_t0, %r_t0, 6; add.u32 %r_t0, %r_vrbase, %r_t0;\n"
                        f"  ld.shared.u8 %r_b{bi}, [%r_t0];"
                    )
                pv_lines.append(
                    "  shl.b32 %r_b1, %r_b1, 8; or.b32 %r_b0, %r_b0, %r_b1;\n"
                    "  shl.b32 %r_b2, %r_b2, 16; or.b32 %r_b0, %r_b0, %r_b2;\n"
                    "  shl.b32 %r_b3, %r_b3, 24; or.b32 %r_b0, %r_b0, %r_b3;\n"
                    "  shr.u32 %r_t0, %r_rb, 4; xor.b32 %r_t0, %r_t0, %r_swm; shl.b32 %r_t0, %r_t0, 4;\n"
                    "  and.b32 %r_t1, %r_rb, 15; add.u32 %r_t0, %r_t0, %r_t1; add.u32 %r_t0, %r_vtd, %r_t0;\n"
                    "  st.shared.b32 [%r_t0], %r_b0;"
                )
            pv_lines.append(
                f"  bar.sync 0;\n"
                f"  fence.proxy.async.shared::cta;\n"
                f"  wgmma.fence.sync.aligned;\n"
                f"  add.u64 %rd_db, %rd_dq0, {vt_sl_off >> 4};\n"
                f"  wgmma.mma_async.sync.aligned.m64n64k32.f32.e4m3.e4m3 {{{o_sl_list}}}, {{%a0_0,%a0_1,%a0_2,%a0_3}}, %rd_db, 1, 1, 1;\n"
                f"  add.u64 %rd_db, %rd_db, 2;\n"
                f"  wgmma.mma_async.sync.aligned.m64n64k32.f32.e4m3.e4m3 {{{o_sl_list}}}, {{%a1_0,%a1_1,%a1_2,%a1_3}}, %rd_db, 1, 1, 1;\n"
                f"  wgmma.commit_group.sync.aligned;\n"
                f"  wgmma.wait_group.sync.aligned 0;\n"
                f"  bar.sync 0;\n"
                f"  fence.proxy.async.shared::cta;"
            )
    else:
        # BF16: V_t already loaded via 3D TMA (SWIZZLE_128B) in parallel with Q@K^T!
        # Pack ALL 16 P registers (%a{0..3}_{0..3}) BEFORE wgmma.fence.sync.aligned (zero in-flight A-reg race!)
        pv_lines.append(
            "L_WV_BF16:\n"
            "  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [%r_mbv], %r_phv;\n"
            "  @!%p_t1 bra L_WV_BF16;\n"
            "  xor.b32 %r_phv, %r_phv, 1;"
        )
        for ks in range(4):
            ta = ks * 2
            tb = ks * 2 + 1
            pv_lines.append(
                f"  cvt.rn.bf16x2.f32 %a{ks}_0, %s_{4*ta+1}, %s_{4*ta+0};\n"
                f"  cvt.rn.bf16x2.f32 %a{ks}_1, %s_{4*ta+3}, %s_{4*ta+2};\n"
                f"  cvt.rn.bf16x2.f32 %a{ks}_2, %s_{4*tb+1}, %s_{4*tb+0};\n"
                f"  cvt.rn.bf16x2.f32 %a{ks}_3, %s_{4*tb+3}, %s_{4*tb+2};"
            )
        pv_lines.append("  wgmma.fence.sync.aligned;")
        for ks in range(4):
            for sl in range(n_slabs):
                o_sl_list = ",".join(f"%o_{sl}_{i}" for i in range(32))
                v_sl_sh = ((v_off + sl * slab_bytes) >> 4) + ks * 128  # +16 rows * 128B / 16 = +128!
                pv_lines.append(f"  add.u64 %rd_db, %rd_dq0, {v_sl_sh};")
                pv_lines.append(
                    f"  wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 {{{o_sl_list}}}, "
                    f"{{%a{ks}_0,%a{ks}_1,%a{ks}_2,%a{ks}_3}}, %rd_db, 1, 1, 1, 1;"
                )
        pv_lines.append("  wgmma.commit_group.sync.aligned;")
        pv_lines.append("  wgmma.wait_group.sync.aligned 0;")

    # BF16 V TMA launch (overlapped with Q@K^T!)
    if not is_fp8:
        tma_v_launch = [f"  @%p_t0 mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mbv], {n_slabs * slab_bytes};"]
        for sl in range(n_slabs):
            tma_v_launch.append(
                f"  @%p_t0 add.u32 %r_t0, %r_sm, {v_off + sl * slab_bytes};\n"
                f"  @%p_t0 cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
                f"[%r_t0], [%rd_tmv, {{{sl * 64}, %r_hkv32, %r_krow_cur}}], [%r_mbv];"
            )
        tma_v_str = "\n".join(tma_v_launch)
    else:
        tma_v_str = ""

    # Epilogue: normalize O & write out[tok, h, d] + optional lse[h, tok]
    ep_lines: List[str] = []
    if is_fp8:
        ep_lines.append("  selp.f32 %ft0, 0f3F800000, 0f3B800000, %p_hstu;")  # 1.0 HSTU / 1/256 Softmax
        ep_lines.append("  mul.f32 %f_osc, %f_osc, %ft0;")
    ep_lines.append(
        "  setp.gtu.f32 %p_l0v, %f_l0, 0f00000000; setp.gtu.f32 %p_l1v, %f_l1, 0f00000000;\n"
        "  mov.f32 %f_inv0, 0f00000000; mov.f32 %f_inv1, 0f00000000;\n"
        "  @%p_l0v rcp.rn.f32 %f_inv0, %f_l0; @%p_l1v rcp.rn.f32 %f_inv1, %f_l1;\n"
        "  selp.f32 %f_inv0, %f_osc, %f_inv0, %p_hstu; selp.f32 %f_inv1, %f_osc, %f_inv1, %p_hstu;\n"
        "  @!%p_hstu mul.f32 %f_inv0, %f_inv0, %f_osc; @!%p_hstu mul.f32 %f_inv1, %f_inv1, %f_osc;\n"
        "  setp.eq.u32 %p_c0, %r_csub, 0; setp.ne.u64 %p_lse, %rd_lse, 0;\n"
        "  and.pred %p_lse, %p_lse, %p_c0; not.pred %p_t1, %p_hstu; and.pred %p_lse, %p_lse, %p_t1;\n"
        "  and.pred %p_t1, %p_lse, %p_r0;\n"
        "  @!%p_t1 bra L_SLSE1;\n"
        "  mov.f32 %ft0, 0fFF800000;\n"
        "  @%p_l0v lg2.approx.f32 %ft0, %f_l0; @%p_l0v fma.rn.f32 %ft0, %ft0, 0f3F317218, %f_m0;\n"
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr0; shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0;\n"
        "  st.global.f32 [%rd_t0], %ft0;\n"
        "L_SLSE1:\n"
        "  and.pred %p_t1, %p_lse, %p_r1;\n"
        "  @!%p_t1 bra L_SO;\n"
        "  mov.f32 %ft0, 0fFF800000;\n"
        "  @%p_l1v lg2.approx.f32 %ft0, %f_l1; @%p_l1v fma.rn.f32 %ft0, %ft0, 0f3F317218, %f_m1;\n"
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr1; shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0;\n"
        "  st.global.f32 [%rd_t0], %ft0;\n"
        "L_SO:\n"
        "  mad.lo.u64 %rd_ob0, %rd_qr0, %rd_H, %rd_h; mul.lo.u64 %rd_ob0, %rd_ob0, " + str(head_dim) + ";\n"
        "  mad.lo.u64 %rd_ob1, %rd_qr1, %rd_H, %rd_h; mul.lo.u64 %rd_ob1, %rd_ob1, " + str(head_dim) + ";"
    )
    o_al_mask = 3 if out_dt == "bf16" else 1
    ep_lines.append(f"  and.b64 %rd_t0, %rd_out, {o_al_mask}; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    for sl in range(n_slabs):
        for nt in range(8):
            d_off = sl * 64 + nt * 8
            for ri, (pr, ob, inv_r, q0, q1) in enumerate([
                ("%p_r0", "%rd_ob0", "%f_inv0", 0, 1),
                ("%p_r1", "%rd_ob1", "%f_inv1", 2, 3),
            ]):
                o0 = f"%o_{sl}_{4*nt+q0}"
                o1 = f"%o_{sl}_{4*nt+q1}"
                ep_lines.append(
                    f"  @!{pr} bra L_SO_{sl}_{nt}_{ri};\n"
                    f"  mul.f32 {o0}, {o0}, {inv_r}; mul.f32 {o1}, {o1}, {inv_r};\n"
                    f"  add.u32 %r_t0, %r_csub2, {d_off}; cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_idx, {ob}, %rd_t0;"
                )
                if out_dt == "bf16":
                    ep_lines.append(
                        f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  cvt.rn.bf16x2.f32 %r_v0, {o1}, {o0};\n"
                        f"  @%p_oaln st.global.b32 [%rd_idx], %r_v0;\n"
                        f"  @!%p_oaln mov.b32 {{%h0, %h1}}, %r_v0; @!%p_oaln st.global.b16 [%rd_idx], %h0; @!%p_oaln st.global.b16 [%rd_idx+2], %h1;"
                    )
                else:
                    ep_lines.append(
                        f"  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h0, {o1}, {o0};\n"
                        f"  @%p_oaln st.global.b16 [%rd_idx], %h0;\n"
                        f"  @!%p_oaln cvt.u32.u16 %r_v0, %h0; @!%p_oaln st.global.u8 [%rd_idx], %r_v0;\n"
                        f"  @!%p_oaln shr.u32 %r_v0, %r_v0, 8; @!%p_oaln st.global.u8 [%rd_idx+1], %r_v0;"
                    )
                ep_lines.append(f"L_SO_{sl}_{nt}_{ri}:")

    o_zero_init = "\n".join(f"  mov.f32 {r}, 0f00000000;" for r in o_regs)
    a_decl = (
        "%a0_0, %a0_1, %a0_2, %a0_3, %a1_0, %a1_1, %a1_2, %a1_3"
        if is_fp8
        else ", ".join(f"%a{ks}_{ai}" for ks in range(4) for ai in range(4))
    )

    ptx = f"""{PTX_HEADER_SM90A}
.extern .shared .align 1024 .b8 dyn_smem[];

.visible .entry {name}(
  .param .align 64 .b8 p_tmap_q[128],
  .param .align 64 .b8 p_tmap_k[128],
  .param .align 64 .b8 p_tmap_v[128],
  .param .u64 p_cu_q,
  .param .u64 p_cu_k,
  .param .u64 p_out,
  .param .u64 p_lse,
  .param .s64 p_B,
  .param .s64 p_total_q,
  .param .s64 p_total_k,
  .param .s64 p_H,
  .param .s64 p_H_kv,
  .param .f32 p_eff_scale,
  .param .f32 p_out_scale,
  .param .s32 p_mode
) {{
  .shared .align 8 .u64 mbar[4]; // [0]=Q, [1]=K0, [2]=K1, [3]=V
  .reg .pred %p0, %p_t0, %p_t1, %p_causal, %p_hstu, %p_kb, %p_cm, %p_vis;
  .reg .pred %p_r0, %p_r1, %p_v0, %p_v1, %p_l0v, %p_l1v, %p_c0, %p_lse, %p_oaln, %p_stg;
  .reg .b16 %h0, %h1;
  .reg .b32 {a_decl}, %r_v0;
  .reg .u32 %r_tid, %r_wid, %r_lane, %r_grp, %r_csub, %r_csub2, %r_sm;
  .reg .u32 %r_mbq, %r_mbk0, %r_mbk1, %r_mbv, %r_phk0, %r_phk1, %r_phv;
  .reg .u32 %r_h32, %r_hkv32, %r_qrow0, %r_krow_cur, %r_krow_nxt, %r_t0, %r_t1;
  .reg .u32 %r_dc, %r_rh, %r_swm, %r_vtd, %r_vrbase, %r_rb, %r_rr, %r_b0, %r_b1, %r_b2, %r_b3;
  .reg .s32 %rs_s, %rs_e, %rs_mode;
  .reg .s64 %rds_t;
  .reg .u64 %rd_tmq, %rd_tmk, %rd_tmv, %rd_cuq, %rd_cuk, %rd_out, %rd_lse;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_b, %rd_h, %rd_G, %rd_hkv;
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_qtile;
  .reg .u64 %rd_qr0, %rd_qr1, %rd_ql0, %rd_ql1, %rd_qlk0, %rd_qlk1, %rd_csub2;
  .reg .u64 %rd_k0, %rd_k1, %rd_kc, %rd_kcp, %rd_kmax;
  .reg .u64 %rd_dq0, %rd_dk0, %rd_dk1, %rd_dkbase, %rd_da, %rd_db, %rd_ob0, %rd_ob1, %rd_idx, %rd_t0;
  .reg .u64 %rd_tile, %rd_ntiles;
  .reg .f32 %f_scale, %f_osc, %f_psc, %f_m0, %f_m1, %f_l0, %f_l1, %f_rm0, %f_rm1;
  .reg .f32 %f_nm0, %f_nm1, %f_al0, %f_al1, %f_rs0, %f_rs1, %f_inv0, %f_inv1, %ft0;
  .reg .f32 {", ".join(s_regs)};
  .reg .f32 {", ".join(o_regs)};

  mov.b64 %rd_t0, p_tmap_q; cvta.param.u64 %rd_tmq, %rd_t0;
  mov.b64 %rd_t0, p_tmap_k; cvta.param.u64 %rd_tmk, %rd_t0;
  mov.b64 %rd_t0, p_tmap_v; cvta.param.u64 %rd_tmv, %rd_t0;
  ld.param.u64 %rd_cuq, [p_cu_q];
  ld.param.u64 %rd_cuk, [p_cu_k];
  ld.param.u64 %rd_out, [p_out];
  ld.param.u64 %rd_lse, [p_lse];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.f32 %f_scale, [p_eff_scale];
  ld.param.f32 %f_osc, [p_out_scale];
  ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_H, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0; @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv; setp.ne.u64 %p0, %rd_t0, 0; @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_H; rem.u64 %rd_h, %rd_t0, %rd_H;
  setp.ge.u64 %p0, %rd_b, %rd_B; @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv; div.u64 %rd_hkv, %rd_h, %rd_G;

  // Load & clamp cu_q[b..b+1] and cu_k[b..b+1]
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_idx, %rd_cuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_qs, %rs_s; cvt.u64.s32 %rd_qe, %rs_e;
  min.u64 %rd_qs, %rd_qs, %rd_totQ; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  sub.u64 %rd_qlen, %rd_qe, %rd_qs;

  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_qtile, %r_t0; shl.b64 %rd_qtile, %rd_qtile, 6;
  setp.ge.u64 %p0, %rd_qtile, %rd_qlen; @%p0 bra L_DONE;

  add.u64 %rd_idx, %rd_cuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_ks, %rs_s; cvt.u64.s32 %rd_ke, %rs_e;
  min.u64 %rd_ks, %rd_ks, %rd_totK; min.u64 %rd_ke, %rd_ke, %rd_totK;
  sub.u64 %rd_klen, %rd_ke, %rd_ks;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;

  mov.u32 %r_tid, %tid.x;
  shr.u32 %r_wid, %r_tid, 5;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_grp, %r_lane, 2;
  and.b32 %r_csub, %r_lane, 3;
  shl.b32 %r_csub2, %r_csub, 1;
  setp.eq.u32 %p_t0, %r_tid, 0;
  // Guarantee 1024B-aligned base for TMA SWIZZLE_128B / SWIZZLE_64B WGMMA atoms (base_offset == 0)!
  mov.u32 %r_sm, dyn_smem;
  add.u32 %r_sm, %r_sm, 1023;
  and.b32 %r_sm, %r_sm, 0xfffffc00;

  // Compute global query rows owned by this thread
  shl.b32 %r_t0, %r_wid, 4; add.u32 %r_t0, %r_t0, %r_grp; cvt.u64.u32 %rd_t0, %r_t0;
  add.u64 %rd_ql0, %rd_qtile, %rd_t0; add.u64 %rd_ql1, %rd_ql0, 8;
  setp.lt.u64 %p_r0, %rd_ql0, %rd_qlen; setp.lt.u64 %p_r1, %rd_ql1, %rd_qlen;
  add.u64 %rd_qr0, %rd_qs, %rd_ql0; add.u64 %rd_qr1, %rd_qs, %rd_ql1;
  add.u64 %rd_qlk0, %rd_ql0, %rd_klen; add.u64 %rd_qlk1, %rd_ql1, %rd_klen;
  cvt.u64.u32 %rd_csub2, %r_csub2;

  // Precompute WGMMA base descriptors
  shr.u32 %r_t0, %r_sm, 4; cvt.u64.u32 %rd_dq0, %r_t0; or.b64 %rd_dq0, %rd_dq0, {desc_hi};
  add.u64 %rd_dk0, %rd_dq0, {k0_off >> 4};
  add.u64 %rd_dk1, %rd_dq0, {k1_off >> 4};

  // Init mbarriers & issue Q 3D TMA load
  mov.u32 %r_mbq, mbar;
  add.u32 %r_mbk0, %r_mbq, 8;
  add.u32 %r_mbk1, %r_mbq, 16;
  add.u32 %r_mbv,  %r_mbq, 24;
  @%p_t0 mbarrier.init.shared::cta.b64 [%r_mbq],  1;
  @%p_t0 mbarrier.init.shared::cta.b64 [%r_mbk0], 1;
  @%p_t0 mbarrier.init.shared::cta.b64 [%r_mbk1], 1;
  @%p_t0 mbarrier.init.shared::cta.b64 [%r_mbv],  1;
  fence.mbarrier_init.release.cluster;
  bar.sync 0;

  cvt.u32.u64 %r_h32, %rd_h;
  cvt.u32.u64 %r_hkv32, %rd_hkv;
  add.u64 %rd_t0, %rd_qs, %rd_qtile; cvt.u32.u64 %r_qrow0, %rd_t0;

  // Compute causal KV tile bound: max visible k + 1 <= min(klen, qtile+63+klen-qlen+1)
  mov.u64 %rd_kmax, %rd_klen;
  @!%p_causal bra L_NT;
  add.u64 %rd_t0, %rd_qtile, 64; add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_kmax, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_kmax, %rd_klen, %rd_t0;
L_NT:
  add.u64 %rd_ntiles, %rd_kmax, 63; shr.u64 %rd_ntiles, %rd_ntiles, 6;

  mov.f32 %f_m0, 0fFF800000; mov.f32 %f_m1, 0fFF800000;
  mov.f32 %f_l0, 0f00000000; mov.f32 %f_l1, 0f00000000;
{o_zero_init}

  setp.eq.u64 %p0, %rd_ntiles, 0;
  @%p0 bra L_EPILOGUE;

  // Issue TMA load of Q + prefetch K tile 0 into stage 0
  @%p_t0 mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mbq], {n_slabs * slab_bytes};
{chr(10).join(tma_q_lines)}
  cvt.u32.u64 %r_krow_cur, %rd_ks;
{_tma_k_block(k0_off, "%r_mbk0", "%r_krow_cur")}

L_WQ:
  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [%r_mbq], 0;
  @!%p_t1 bra L_WQ;

  mov.u32 %r_phk0, 0; mov.u32 %r_phk1, 0; mov.u32 %r_phv, 0;
  mov.u64 %rd_tile, 0;

L_KV_LOOP:
  setp.ge.u64 %p0, %rd_tile, %rd_ntiles;
  @%p0 bra L_EPILOGUE;
  shl.b64 %rd_k0, %rd_tile, 6;
  add.u64 %rd_t0, %rd_ks, %rd_k0; cvt.u32.u64 %r_krow_cur, %rd_t0;
  and.b64 %rd_t0, %rd_tile, 1; setp.ne.u64 %p_stg, %rd_t0, 0;

  // Wait on K stage for current tile
  @%p_stg bra L_WK1;
L_WK0:
  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [%r_mbk0], %r_phk0;
  @!%p_t1 bra L_WK0;
  xor.b32 %r_phk0, %r_phk0, 1;
  mov.u64 %rd_dkbase, %rd_dk0;
  bra L_WK_DONE;
L_WK1:
  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [%r_mbk1], %r_phk1;
  @!%p_t1 bra L_WK1;
  xor.b32 %r_phk1, %r_phk1, 1;
  mov.u64 %rd_dkbase, %rd_dk1;
L_WK_DONE:

  // For BF16, overlap V_t TMA load directly with Q@K_t^T WGMMA!
{tma_v_str}

  // Q @ K_t^T via Hopper WGMMA
{chr(10).join(qk_lines)}

  // Stage stg K read finished; sync warpgroup & prefetch K_{{t+1}} into opposite stage!
  bar.sync 0;
  add.u64 %rd_k1, %rd_tile, 1;
  setp.ge.u64 %p0, %rd_k1, %rd_ntiles;
  @%p0 bra L_NO_PREFETCH;
  shl.b64 %rd_t0, %rd_k1, 6; add.u64 %rd_t0, %rd_ks, %rd_t0; cvt.u32.u64 %r_krow_nxt, %rd_t0;
  @%p_stg bra L_PF0;
{_tma_k_block(k1_off, "%r_mbk1", "%r_krow_nxt")}
  bra L_NO_PREFETCH;
L_PF0:
{_tma_k_block(k0_off, "%r_mbk0", "%r_krow_nxt")}
L_NO_PREFETCH:

  // Scale + causal/klen mask + Online Softmax / HSTU SiLU
{chr(10).join(mask_lines)}
{chr(10).join(sm_lines)}

  // P @ V_t via Hopper WGMMA RS mode
{chr(10).join(pv_lines)}
  bar.sync 0;

  add.u64 %rd_tile, %rd_tile, 1;
  bra L_KV_LOOP;

L_EPILOGUE:
{chr(10).join(ep_lines)}

L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# Section 2: Universal Fallback Jagged Attention (D in {64, 128, 192, 256}, sm_80 & sm_89)
# ---------------------------------------------------------------------------


def emit_fallback_jagged_attn_fwd_ptx(
    dt: str = "bf16",
    head_dim: int = 128,
    arch: str = "sm_80",
    out_dt: str | None = None,
) -> Tuple[str, str]:
    """0-spill warp-MMA fallback jagged attention fwd for D in {64, 128, 192, 256} (sm_80 & sm_89/sm_100).

    Uses BM=64 (4 warps x 16 rows), BC=32 (4 N-tiles -> only 16 S-regs/thread so even D=256 fits in
    <200 regs with 0 spills on both sm_80 and sm_89!), 128-bit ld.global.v4.b32 loads, and bit-exact
    OFP8 decode/encode on sm_80 or native m16n8k32 FP8 Tensor Cores on sm_89/sm_100.
    """
    if dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported dt={dt!r}")
    if head_dim not in ATTN_HEAD_DIMS:
        raise ValueError(f"Unsupported head_dim={head_dim}")
    if arch not in ("sm_80", "sm_89"):
        raise ValueError(f"Unsupported arch={arch!r}")
    if out_dt is None:
        out_dt = dt
    if out_dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported out_dt={out_dt!r}")

    hdr = PTX_HEADER_SM89 if arch == "sm_89" else PTX_HEADER_SM80
    native_fp8 = (arch == "sm_89" and dt == "e4m3")
    is_fp8_in = (dt == "e4m3")
    d_split = (head_dim == 256)
    bx_fb = 256 if d_split else 128
    n_dtiles = (head_dim // 16) if d_split else (head_dim // 8)  # 8, 16, 24, 16 (2 D-halves for D=256!)
    bc = 32
    # Smem strides (bank-conflict free):
    #   native_fp8: Q[64, D] (1B), K[32, D] (1B), V_T[D, 32] (1B, stride 40B -> 32B + 8B pad)
    #   bf16/sw_fp8: Q[64, D] (2B, stride (D+8)*2), K[32, D] (2B), V_T[D, 32] (2B, stride 40*2=80B)
    if native_fp8:
        q_str = head_dim + 16  # 16B-aligned padded stride
        k_str = head_dim + 16
        vt_str = 48            # 32B + 16B pad (16B-aligned, bank-conflict free)
        q_bytes = 64 * q_str
        k_bytes = bc * k_str
        vt_bytes = head_dim * vt_str
    else:
        q_str = (head_dim + 8) * 2
        k_str = (head_dim + 8) * 2
        vt_str = 40 * 2        # 80B
        q_bytes = 64 * q_str
        k_bytes = bc * k_str
        vt_bytes = head_dim * vt_str

    # Static smem fits <=48KB for D<=128, dynamic smem for D=192/256 (use dyn_smem uniformly for all!)
    smem_total = ((q_bytes + max(k_bytes, vt_bytes) + 127) // 128) * 128
    _ = smem_total

    name = f"alien_fb_jag_attn_fwd_{dt}_{out_dt}_d{head_dim}_{arch}"
    s_regs = [f"%s_{nt}_{q}" for nt in range(4) for q in range(4)]
    o_regs = [f"%o_{di}_{q}" for di in range(n_dtiles) for q in range(4)]

    # Helper to load tile X[rows, D] from global [tot, Hx, D] into smem[off]
    def _emit_load_tile(tag: str, base_ptr: str, start_tok: str, seq_len: str, head_reg: str, h_tot: str,
                        rows: int, sm_off: int, sm_stride: int, is_v_trans: bool) -> str:
        # Each of 128 threads loads elements strided by 128
        total_el = rows * head_dim
        lines: List[str] = [
            f"  mov.u32 %r_li, %r_tid;",
            f"L_LD_{tag}:",
            f"  setp.ge.u32 %p0, %r_li, {total_el}; @%p0 bra L_LDE_{tag};",
            f"  div.u32 %r_lr, %r_li, {head_dim}; rem.u32 %r_lc, %r_li, {head_dim};",
            f"  cvt.u64.u32 %rd_t0, %r_lr; add.u64 %rd_t0, %rd_t0, {start_tok};",
            f"  setp.lt.u64 %p_vb, %rd_t0, {seq_len};",
        ]
        # Compute global offset = (tok * h_tot + head_reg) * head_dim + lc
        if is_v_trans and native_fp8:
            # Exact gather bijection: V_T[lc, lr] = V_raw[real(lr), lc]
            # real(s) = (s & ~15) | ((s & 2) << 2) | ((s & 12) >> 1) | (s & 1)
            lines.append(
                "  and.b32 %r_pr, %r_lr, 0xfffffff1;\n"
                "  and.b32 %r_t1, %r_lr, 2;  shl.b32 %r_t1, %r_t1, 2; or.b32 %r_pr, %r_pr, %r_t1;\n"
                "  and.b32 %r_t1, %r_lr, 12; shr.u32 %r_t1, %r_t1, 1; or.b32 %r_pr, %r_pr, %r_t1;\n"
                f"  cvt.u64.u32 %rd_t0, %r_pr; add.u64 %rd_t0, %rd_t0, {start_tok};\n"
                f"  setp.lt.u64 %p_vb, %rd_t0, {seq_len};"
            )
        lines.append(
            f"  add.u64 %rd_t0, %rd_t0, { ' %rd_qs' if tag == 'Q' else '%rd_ks' };\n"
            f"  mad.lo.u64 %rd_idx, %rd_t0, {h_tot}, {head_reg};\n"
            f"  cvt.u64.u32 %rd_t0, %r_lc; mad.lo.u64 %rd_idx, %rd_idx, {head_dim}, %rd_t0;"
        )
        if native_fp8:
            lines.append(
                f"  add.u64 %rd_idx, {base_ptr}, %rd_idx;\n"
                f"  mov.u32 %r_val, 0;\n"
                f"  @%p_vb ld.global.u8 %r_val, [%rd_idx];"
            )
            if is_v_trans:
                lines.append(
                    f"  mad.lo.u32 %r_t0, %r_lc, {sm_stride}, %r_lr;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.u8 [%r_t0], %r_val;"
                )
            else:
                lines.append(
                    f"  mad.lo.u32 %r_t0, %r_lr, {sm_stride}, %r_lc;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.u8 [%r_t0], %r_val;"
                )
        elif is_fp8_in:
            # sm_80 SW OFP8 decode -> store BF16 in smem!
            lines.append(
                f"  add.u64 %rd_idx, {base_ptr}, %rd_idx;\n"
                f"  mov.u32 %r_val, 0;\n"
                f"  @%p_vb ld.global.u8 %r_val, [%rd_idx];\n"
                f"  call (%ft0), _sw_e4m3_to_f32, (%r_val);\n"
                f"  cvt.rn.bf16.f32 %h0, %ft0;"
            )
            if is_v_trans:
                lines.append(
                    f"  shl.b32 %r_t1, %r_lr, 1; mad.lo.u32 %r_t0, %r_lc, {sm_stride}, %r_t1;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.b16 [%r_t0], %h0;"
                )
            else:
                lines.append(
                    f"  shl.b32 %r_t1, %r_lc, 1; mad.lo.u32 %r_t0, %r_lr, {sm_stride}, %r_t1;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.b16 [%r_t0], %h0;"
                )
        else:
            # BF16 input -> BF16 smem
            lines.append(
                f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, {base_ptr}, %rd_idx;\n"
                f"  mov.b16 %h0, 0;\n"
                f"  @%p_vb ld.global.b16 %h0, [%rd_idx];"
            )
            if is_v_trans:
                lines.append(
                    f"  shl.b32 %r_t1, %r_lr, 1; mad.lo.u32 %r_t0, %r_lc, {sm_stride}, %r_t1;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.b16 [%r_t0], %h0;"
                )
            else:
                lines.append(
                    f"  shl.b32 %r_t1, %r_lc, 1; mad.lo.u32 %r_t0, %r_lr, {sm_stride}, %r_t1;\n"
                    f"  add.u32 %r_t0, %r_t0, %r_sm; add.u32 %r_t0, %r_t0, {sm_off};\n"
                    f"  st.shared.b16 [%r_t0], %h0;"
                )
        lines.append(f"  add.u32 %r_li, %r_li, {bx_fb}; bra L_LD_{tag};\nL_LDE_{tag}:")
        return "\n".join(lines)

    # Q @ K^T warp MMA (BM=64 = 4 warps x 16, BN=32 = 4 tiles of 8)
    qk_mma: List[str] = [f"  mov.f32 {r}, 0f00000000;" for r in s_regs]
    k_step = 32 if native_fp8 else 16
    mma_op = (
        "mma.sync.aligned.m16n8k32.row.col.f32.e4m3.e4m3.f32"
        if native_fp8
        else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    )
    for ks in range(head_dim // k_step):
        kb = ks * 32  # 32 bytes per k-step for both 16 BF16 & 32 FP8!
        qk_mma.append(
            f"  ld.shared.b32 %a0, [%r_sq+{kb}];\n"
            f"  ld.shared.b32 %a1, [%r_sq+{kb + 8 * q_str}];\n"
            f"  ld.shared.b32 %a2, [%r_sq+{kb + 16}];\n"
            f"  ld.shared.b32 %a3, [%r_sq+{kb + 8 * q_str + 16}];"
        )
        for nt in range(4):
            ko = nt * 8 * k_str + kb
            qk_mma.append(
                f"  ld.shared.b32 %b0, [%r_sk+{ko}];\n"
                f"  ld.shared.b32 %b1, [%r_sk+{ko + 16}];\n"
                f"  {mma_op} {{%s_{nt}_0,%s_{nt}_1,%s_{nt}_2,%s_{nt}_3}}, "
                f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, {{%s_{nt}_0,%s_{nt}_1,%s_{nt}_2,%s_{nt}_3}};"
            )

    # Mask + Online Softmax / HSTU over BC=32 (4 N-tiles)
    ms_lines: List[str] = []
    for nt in range(4):
        for ci in range(2):
            c_off = nt * 8 + ci
            ms_lines.append(
                f"  add.u64 %rd_kc, %rd_k0, {c_off}; add.u64 %rd_kc, %rd_kc, %rd_csub2;\n"
                f"  setp.lt.u64 %p_kb, %rd_kc, %rd_klen; add.u64 %rd_kcp, %rd_kc, %rd_qlen;\n"
                f"  mul.f32 %s_{nt}_{ci}, %s_{nt}_{ci}, %f_scale; mul.f32 %s_{nt}_{2+ci}, %s_{nt}_{2+ci}, %f_scale;\n"
                f"  setp.le.u64 %p_cm, %rd_kcp, %rd_qlk0; @!%p_causal setp.eq.u32 %p_cm, 0, 0;\n"
                f"  and.pred %p_vis, %p_kb, %p_cm; @!%p_vis selp.f32 %s_{nt}_{ci}, 0f00000000, 0fFF800000, %p_hstu;\n"
                f"  setp.le.u64 %p_cm, %rd_kcp, %rd_qlk1; @!%p_causal setp.eq.u32 %p_cm, 0, 0;\n"
                f"  and.pred %p_vis, %p_kb, %p_cm; @!%p_vis selp.f32 %s_{nt}_{2+ci}, 0f00000000, 0fFF800000, %p_hstu;"
            )
    ms_lines.append("  @%p_hstu bra L_FB_HSTU;\n  mov.f32 %f_rm0, 0fFF800000; mov.f32 %f_rm1, 0fFF800000;")
    for nt in range(4):
        ms_lines.append(
            f"  max.NaN.f32 %f_rm0, %f_rm0, %s_{nt}_0; max.NaN.f32 %f_rm0, %f_rm0, %s_{nt}_1;\n"
            f"  max.NaN.f32 %f_rm1, %f_rm1, %s_{nt}_2; max.NaN.f32 %f_rm1, %f_rm1, %s_{nt}_3;"
        )
    ms_lines.append(
        "  shfl.sync.bfly.b32 %ft0, %f_rm0, 2, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm0, 1, 31, 0xffffffff; max.NaN.f32 %f_rm0, %f_rm0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm1, 2, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rm1, 1, 31, 0xffffffff; max.NaN.f32 %f_rm1, %f_rm1, %ft0;\n"
        "  max.NaN.f32 %f_nm0, %f_m0, %f_rm0; max.NaN.f32 %f_nm1, %f_m1, %f_rm1;\n"
        "  setp.gtu.f32 %p_v0, %f_nm0, 0fFF000000; setp.gtu.f32 %p_v1, %f_nm1, 0fFF000000;\n"
        "  mov.f32 %f_al0, 0f3F800000; mov.f32 %f_al1, 0f3F800000;\n"
        "  sub.f32 %ft0, %f_m0, %f_nm0; mul.f32 %ft0, %ft0, 0f3FB8AA3B; @%p_v0 ex2.approx.ftz.f32 %f_al0, %ft0;\n"
        "  sub.f32 %ft0, %f_m1, %f_nm1; mul.f32 %ft0, %ft0, 0f3FB8AA3B; @%p_v1 ex2.approx.ftz.f32 %f_al1, %ft0;\n"
        "  mul.f32 %f_l0, %f_l0, %f_al0; mul.f32 %f_l1, %f_l1, %f_al1;\n"
        "  mov.f32 %f_m0, %f_nm0; mov.f32 %f_m1, %f_nm1;"
    )
    for di in range(n_dtiles):
        ms_lines.append(
            f"  mul.f32 %o_{di}_0, %o_{di}_0, %f_al0; mul.f32 %o_{di}_1, %o_{di}_1, %f_al0;\n"
            f"  mul.f32 %o_{di}_2, %o_{di}_2, %f_al1; mul.f32 %o_{di}_3, %o_{di}_3, %f_al1;"
        )
    ms_lines.append("  mov.f32 %f_rs0, 0f00000000; mov.f32 %f_rs1, 0f00000000;")
    for nt in range(4):
        for q, mr, vp, rsr in [(0, "%f_m0", "%p_v0", "%f_rs0"), (1, "%f_m0", "%p_v0", "%f_rs0"),
                               (2, "%f_m1", "%p_v1", "%f_rs1"), (3, "%f_m1", "%p_v1", "%f_rs1")]:
            sr = f"%s_{nt}_{q}"
            ms_lines.append(
                f"  sub.f32 %ft0, {sr}, {mr}; mul.f32 %ft0, %ft0, 0f3FB8AA3B;\n"
                f"  ex2.approx.ftz.f32 {sr}, %ft0; @!{vp} mov.f32 {sr}, 0f00000000;\n"
                f"  add.f32 {rsr}, {rsr}, {sr};"
            )
    ms_lines.append(
        "  shfl.sync.bfly.b32 %ft0, %f_rs0, 2, 31, 0xffffffff; add.f32 %f_rs0, %f_rs0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs0, 1, 31, 0xffffffff; add.f32 %f_rs0, %f_rs0, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs1, 2, 31, 0xffffffff; add.f32 %f_rs1, %f_rs1, %ft0;\n"
        "  shfl.sync.bfly.b32 %ft0, %f_rs1, 1, 31, 0xffffffff; add.f32 %f_rs1, %f_rs1, %ft0;\n"
        "  add.f32 %f_l0, %f_l0, %f_rs0; add.f32 %f_l1, %f_l1, %f_rs1;\n"
        "  bra L_FB_PV;\nL_FB_HSTU:"
    )
    for sr in s_regs:
        ms_lines.append(
            f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B; min.f32 %ft0, %ft0, 0f42FC0000; max.f32 %ft0, %ft0, 0fC2FC0000;\n"
            f"  ex2.approx.ftz.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.ftz.f32 %ft0, %ft0;\n"
            f"  setp.lt.f32 %p_t1, {sr}, 0fC2B00000; @%p_t1 mov.f32 %ft0, 0f00000000; mul.f32 {sr}, {sr}, %ft0;"
        )
    ms_lines.append("L_FB_PV:")

    # P @ V_T warp MMA
    pv_mma: List[str] = []
    if native_fp8:
        pv_mma.append("  selp.f32 %f_psc, 0f3F800000, 0f43800000, %p_hstu;")
        for sr in s_regs:
            pv_mma.append(f"  mul.f32 {sr}, {sr}, %f_psc;")
        for ai, (ta, tb, q0, q1) in enumerate([(0, 1, 0, 1), (0, 1, 2, 3), (2, 3, 0, 1), (2, 3, 2, 3)]):
            pv_mma.append(f"  cvt.rn.satfinite.e4m3x2.f32 %h0, %s_{ta}_{q1}, %s_{ta}_{q0};")
            pv_mma.append(f"  cvt.rn.satfinite.e4m3x2.f32 %h1, %s_{tb}_{q1}, %s_{tb}_{q0};")
            pv_mma.append(f"  mov.b32 %a{ai}, {{%h0, %h1}};")
        for di in range(n_dtiles):
            vo = di * 8 * vt_str
            pv_mma.append(
                f"  ld.shared.b32 %b0, [%r_svt+{vo}]; ld.shared.b32 %b1, [%r_svt+{vo + 16}];\n"
                f"  {mma_op} {{%o_{di}_0,%o_{di}_1,%o_{di}_2,%o_{di}_3}}, "
                f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, {{%o_{di}_0,%o_{di}_1,%o_{di}_2,%o_{di}_3}};"
            )
    else:
        for ks, (ta, tb) in enumerate([(0, 1), (2, 3)]):
            pv_mma.append(
                f"  cvt.rn.bf16x2.f32 %a0, %s_{ta}_1, %s_{ta}_0; cvt.rn.bf16x2.f32 %a1, %s_{ta}_3, %s_{ta}_2;\n"
                f"  cvt.rn.bf16x2.f32 %a2, %s_{tb}_1, %s_{tb}_0; cvt.rn.bf16x2.f32 %a3, %s_{tb}_3, %s_{tb}_2;"
            )
            kb = ks * 32
            for di in range(n_dtiles):
                vo = di * 8 * vt_str + kb
                pv_mma.append(
                    f"  ld.shared.b32 %b0, [%r_svt+{vo}]; ld.shared.b32 %b1, [%r_svt+{vo + 16}];\n"
                    f"  {mma_op} {{%o_{di}_0,%o_{di}_1,%o_{di}_2,%o_{di}_3}}, "
                    f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, {{%o_{di}_0,%o_{di}_1,%o_{di}_2,%o_{di}_3}};"
                )

    # Epilogue
    ep: List[str] = []
    if native_fp8:
        ep.append("  selp.f32 %ft0, 0f3F800000, 0f3B800000, %p_hstu; mul.f32 %f_osc, %f_osc, %ft0;")
    ep.append(
        "  setp.gtu.f32 %p_l0v, %f_l0, 0f00000000; setp.gtu.f32 %p_l1v, %f_l1, 0f00000000;\n"
        "  mov.f32 %f_inv0, 0f00000000; mov.f32 %f_inv1, 0f00000000;\n"
        "  @%p_l0v rcp.rn.f32 %f_inv0, %f_l0; @%p_l1v rcp.rn.f32 %f_inv1, %f_l1;\n"
        "  selp.f32 %f_inv0, %f_osc, %f_inv0, %p_hstu; selp.f32 %f_inv1, %f_osc, %f_inv1, %p_hstu;\n"
        "  @!%p_hstu mul.f32 %f_inv0, %f_inv0, %f_osc; @!%p_hstu mul.f32 %f_inv1, %f_inv1, %f_osc;\n"
        "  setp.eq.u32 %p_c0, %r_csub, 0; setp.ne.u64 %p_lse, %rd_lse, 0;\n"
        "  and.pred %p_lse, %p_lse, %p_c0; not.pred %p_t1, %p_hstu; and.pred %p_lse, %p_lse, %p_t1;\n"
        + ("  setp.eq.u32 %p_t1, %r_wd, 0; and.pred %p_lse, %p_lse, %p_t1;\n" if d_split else "")
        + "  and.pred %p_t1, %p_lse, %p_r0; @!%p_t1 bra L_FBL1;\n"
        "  mov.f32 %ft0, 0fFF800000; @%p_l0v lg2.approx.f32 %ft0, %f_l0; @%p_l0v fma.rn.f32 %ft0, %ft0, 0f3F317218, %f_m0;\n"
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr0; shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0;\n"
        "  st.global.f32 [%rd_t0], %ft0;\nL_FBL1:\n"
        "  and.pred %p_t1, %p_lse, %p_r1; @!%p_t1 bra L_FBSO;\n"
        "  mov.f32 %ft0, 0fFF800000; @%p_l1v lg2.approx.f32 %ft0, %f_l1; @%p_l1v fma.rn.f32 %ft0, %ft0, 0f3F317218, %f_m1;\n"
        "  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_qr1; shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rd_lse, %rd_t0;\n"
        "  st.global.f32 [%rd_t0], %ft0;\nL_FBSO:\n"
        f"  mad.lo.u64 %rd_ob0, %rd_qr0, %rd_H, %rd_h; mul.lo.u64 %rd_ob0, %rd_ob0, {head_dim};\n"
        f"  mad.lo.u64 %rd_ob1, %rd_qr1, %rd_H, %rd_h; mul.lo.u64 %rd_ob1, %rd_ob1, {head_dim};"
    )
    ep.append(f"  and.b64 %rd_t0, %rd_out, {3 if out_dt == 'bf16' else 1}; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    for di in range(n_dtiles):
        for ri, (pr, ob, inv_r, q0, q1) in enumerate([("%p_r0", "%rd_ob0", "%f_inv0", 0, 1), ("%p_r1", "%rd_ob1", "%f_inv1", 2, 3)]):
            o0, o1 = f"%o_{di}_{q0}", f"%o_{di}_{q1}"
            ep.append(
                f"  @!{pr} bra L_FO_{di}_{ri};\n"
                f"  mul.f32 {o0}, {o0}, {inv_r}; mul.f32 {o1}, {o1}, {inv_r};\n"
                f"  add.u32 %r_t0, %r_csub2, {di * 8};" + (" add.u32 %r_t0, %r_t0, %r_dbase;" if d_split else "") + f" cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_idx, {ob}, %rd_t0;"
            )
            if out_dt == "bf16":
                ep.append(
                    "  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  cvt.rn.bf16x2.f32 %r_v0, {o1}, {o0};\n"
                    "  @%p_oaln st.global.b32 [%rd_idx], %r_v0;\n"
                    "  @!%p_oaln mov.b32 {%h0, %h1}, %r_v0; @!%p_oaln st.global.b16 [%rd_idx], %h0; @!%p_oaln st.global.b16 [%rd_idx+2], %h1;"
                )
            elif arch == "sm_89":
                ep.append(
                    "  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  cvt.rn.satfinite.e4m3x2.f32 %h0, {o1}, {o0};\n"
                    "  @%p_oaln st.global.b16 [%rd_idx], %h0;\n"
                    "  @!%p_oaln cvt.u32.u16 %r_v0, %h0; @!%p_oaln st.global.u8 [%rd_idx], %r_v0;\n"
                    "  @!%p_oaln shr.u32 %r_v0, %r_v0, 8; @!%p_oaln st.global.u8 [%rd_idx+1], %r_v0;"
                )
            else:
                ep.append(
                    "  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  call (%r_val), _sw_f32_to_e4m3, ({o0}); st.global.u8 [%rd_idx], %r_val;\n"
                    f"  call (%r_val), _sw_f32_to_e4m3, ({o1}); st.global.u8 [%rd_idx+1], %r_val;"
                )
            ep.append(f"L_FO_{di}_{ri}:")

    sw_fn = _emit_sw_ofp8_funcs() if (arch == "sm_80" and (is_fp8_in or out_dt == "e4m3")) else ""
    ld_q = _emit_load_tile("Q", "%rd_q", "%rd_qtile", "%rd_qlen", "%rd_h", "%rd_H", 64, 0, q_str, False)
    ld_k = _emit_load_tile("K", "%rd_k", "%rd_k0", "%rd_klen", "%rd_hkv", "%rd_Hkv", bc, q_bytes, k_str, False)
    ld_v = _emit_load_tile("V", "%rd_v", "%rd_k0", "%rd_klen", "%rd_hkv", "%rd_Hkv", bc, q_bytes, vt_str, True)

    ptx = f"""{hdr}{sw_fn}
.extern .shared .align 128 .b8 dyn_smem[];

.visible .entry {name}(
  .param .u64 p_q, .param .u64 p_k, .param .u64 p_v,
  .param .u64 p_cu_q, .param .u64 p_cu_k, .param .u64 p_out, .param .u64 p_lse,
  .param .s64 p_B, .param .s64 p_total_q, .param .s64 p_total_k, .param .s64 p_H, .param .s64 p_H_kv,
  .param .f32 p_eff_scale, .param .f32 p_out_scale, .param .s32 p_mode
) {{
  .reg .pred %p0, %p_t1, %p_causal, %p_hstu, %p_vb, %p_kb, %p_cm, %p_vis;
  .reg .pred %p_r0, %p_r1, %p_v0, %p_v1, %p_l0v, %p_l1v, %p_c0, %p_lse, %p_oaln;
  .reg .b16 %h0, %h1;
  .reg .b32 %a0, %a1, %a2, %a3, %b0, %b1, %r_v0;
  .reg .u32 %r_tid, %r_wid, %r_wm, %r_wd, %r_dbase, %r_lane, %r_grp, %r_csub, %r_csub2, %r_sm, %r_sq, %r_sk, %r_svt;
  .reg .u32 %r_li, %r_lr, %r_lc, %r_pr, %r_val, %r_t0, %r_t1;
  .reg .s32 %rs_s, %rs_e, %rs_mode;
  .reg .s64 %rds_t;
  .reg .u64 %rd_q, %rd_k, %rd_v, %rd_cuq, %rd_cuk, %rd_out, %rd_lse;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_b, %rd_h, %rd_G, %rd_hkv;
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_qtile;
  .reg .u64 %rd_qr0, %rd_qr1, %rd_ql0, %rd_ql1, %rd_qlk0, %rd_qlk1, %rd_csub2;
  .reg .u64 %rd_k0, %rd_kc, %rd_kcp, %rd_kmax, %rd_ob0, %rd_ob1, %rd_idx, %rd_t0;
  .reg .f32 %f_scale, %f_osc, %f_psc, %f_m0, %f_m1, %f_l0, %f_l1, %f_rm0, %f_rm1;
  .reg .f32 %f_nm0, %f_nm1, %f_al0, %f_al1, %f_rs0, %f_rs1, %f_inv0, %f_inv1, %ft0;
  .reg .f32 {", ".join(s_regs)};
  .reg .f32 {", ".join(o_regs)};

  ld.param.u64 %rd_q, [p_q]; ld.param.u64 %rd_k, [p_k]; ld.param.u64 %rd_v, [p_v];
  ld.param.u64 %rd_cuq, [p_cu_q]; ld.param.u64 %rd_cuk, [p_cu_k];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.f32 %f_scale, [p_eff_scale]; ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_H, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0; @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv; setp.ne.u64 %p0, %rd_t0, 0; @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_H; rem.u64 %rd_h, %rd_t0, %rd_H;
  setp.ge.u64 %p0, %rd_b, %rd_B; @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv; div.u64 %rd_hkv, %rd_h, %rd_G;

  shl.b64 %rd_t0, %rd_b, 2; add.u64 %rd_idx, %rd_cuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_qs, %rs_s; cvt.u64.s32 %rd_qe, %rs_e;
  min.u64 %rd_qs, %rd_qs, %rd_totQ; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  sub.u64 %rd_qlen, %rd_qe, %rd_qs;
  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_qtile, %r_t0; shl.b64 %rd_qtile, %rd_qtile, 6;
  setp.ge.u64 %p0, %rd_qtile, %rd_qlen; @%p0 bra L_DONE;

  add.u64 %rd_idx, %rd_cuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_ks, %rs_s; cvt.u64.s32 %rd_ke, %rs_e;
  min.u64 %rd_ks, %rd_ks, %rd_totK; min.u64 %rd_ke, %rd_ke, %rd_totK;
  sub.u64 %rd_klen, %rd_ke, %rd_ks;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;

  mov.u32 %r_tid, %tid.x; shr.u32 %r_wid, %r_tid, 5; and.b32 %r_lane, %r_tid, 31;
  { 'shr.u32 %r_wm, %r_wid, 1; and.b32 %r_wd, %r_wid, 1; mul.lo.u32 %r_dbase, %r_wd, 128;' if d_split else 'mov.u32 %r_wm, %r_wid; mov.u32 %r_wd, 0; mov.u32 %r_dbase, 0;' }
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  mov.u32 %r_sm, dyn_smem;

  shl.b32 %r_t0, %r_wm, 4; add.u32 %r_t0, %r_t0, %r_grp; cvt.u64.u32 %rd_t0, %r_t0;
  add.u64 %rd_ql0, %rd_qtile, %rd_t0; add.u64 %rd_ql1, %rd_ql0, 8;
  add.u64 %rd_qlk0, %rd_ql0, %rd_klen; add.u64 %rd_qlk1, %rd_ql1, %rd_klen;
  cvt.u64.u32 %rd_csub2, %r_csub2;

  // Smem read base pointers for warp MMA
  shl.b32 %r_t0, %r_wm, 4; add.u32 %r_t0, %r_t0, %r_grp;
  shl.b32 %r_t1, %r_csub, 2;
  mad.lo.u32 %r_sq, %r_t0, {q_str}, %r_t1; add.u32 %r_sq, %r_sq, %r_sm;
  mad.lo.u32 %r_sk, %r_grp, {k_str}, %r_t1; add.u32 %r_sk, %r_sk, %r_sm; add.u32 %r_sk, %r_sk, {q_bytes};
  add.u32 %r_t0, %r_grp, %r_dbase;
  mad.lo.u32 %r_svt, %r_t0, {vt_str}, %r_t1; add.u32 %r_svt, %r_svt, %r_sm; add.u32 %r_svt, %r_svt, {q_bytes};

  // Load Q tile into smem
{ld_q}
  bar.sync 0;

  mov.u64 %rd_kmax, %rd_klen;
  @!%p_causal bra L_FBNT;
  add.u64 %rd_t0, %rd_qtile, 64; add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen; @%p0 mov.u64 %rd_kmax, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen; @!%p0 min.u64 %rd_kmax, %rd_klen, %rd_t0;
L_FBNT:
  mov.f32 %f_m0, 0fFF800000; mov.f32 %f_m1, 0fFF800000;
  mov.f32 %f_l0, 0f00000000; mov.f32 %f_l1, 0f00000000;
{chr(10).join(f"  mov.f32 {r}, 0f00000000;" for r in o_regs)}

  mov.u64 %rd_k0, 0;
L_FB_KV:
  setp.ge.u64 %p0, %rd_k0, %rd_kmax; @%p0 bra L_FB_EP;
{ld_k}
  bar.sync 0;
{chr(10).join(qk_mma)}
  bar.sync 0;
{ld_v}
  bar.sync 0;
{chr(10).join(ms_lines)}
{chr(10).join(pv_mma)}
  bar.sync 0;
  add.u64 %rd_k0, %rd_k0, {bc};
  bra L_FB_KV;

L_FB_EP:
  ld.param.u64 %rd_out, [p_out]; ld.param.u64 %rd_lse, [p_lse]; ld.param.f32 %f_osc, [p_out_scale];
  setp.lt.u64 %p_r0, %rd_ql0, %rd_qlen; setp.lt.u64 %p_r1, %rd_ql1, %rd_qlen;
  add.u64 %rd_qr0, %rd_qs, %rd_ql0; add.u64 %rd_qr1, %rd_qs, %rd_ql1;
{chr(10).join(ep)}
L_DONE:
  ret;
}}
"""
    return name, ptx


def fb_attn_smem_bytes(dt: str, head_dim: int, arch: str) -> int:
    native_fp8 = (arch == "sm_89" and dt == "e4m3")
    if native_fp8:
        q_bytes = 64 * (head_dim + 16)
        kv_bytes = max(32 * (head_dim + 16), head_dim * 48)
    else:
        q_bytes = 64 * (head_dim + 8) * 2
        kv_bytes = max(32 * (head_dim + 8) * 2, head_dim * 80)
    return ((q_bytes + kv_bytes + 127) // 128) * 128


# ---------------------------------------------------------------------------
# Section 3: P1.5 Persistent Grouped FP8/BF16 GEMM (MoE Experts & Jagged BMM)
# ---------------------------------------------------------------------------


def emit_sm90a_persistent_grouped_gemm_ptx(
    dt: str = "bf16",
    out_dt: str = "bf16",
) -> Tuple[str, str]:
    """Hopper sm_90a 3-WG Warp-Specialized Persistent Grouped GEMM (BM=128, BN=256, BK=64/128, SWIZZLE_128B).

    Computes for every group g in [0, G) and m in [offsets[g], offsets[g+1]):
      O[m, n] = act(alpha_g * (X[m, :] @ W[g, n, :]^T) + bias[g, n]) * out_inv_scale
    - bx=384 (.reqntid 384, 1, 1): WG2 TMA Producer (setmaxnreg.dec 40) + WG0/WG1 Consumers (setmaxnreg.inc 232).
    - 3-stage circular mbarrier ring buffer (148,480 B dynamic smem), wgmma.wait_group.sync.aligned 1 pipelined
      K-loop (4 x m64n256k{16,32} per 128B stage), GROUP_M=8 L2 super-tile swizzle, gx = num_sms.
    - Fast unbranched immediate-offset epilogue (ep==0, no bias, aligned full N-tile) + full slow epilogue
      for BF16/F32 bias, per-group alpha, relu/silu/gelu, odd N, unaligned out, empty groups, and K=0.
    """
    if dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported dt={dt!r}")
    if out_dt not in ("bf16", "f32", "e4m3"):
        raise ValueError(f"Unsupported out_dt={out_dt!r}")

    is_fp8 = dt == "e4m3"
    bk = 128 if is_fp8 else 64
    n_stg = 3
    bn = 256
    a_wg_b = 64 * 128       # 8,192 B
    a_tot_b = 128 * 128     # 16,384 B
    b_half_b = 128 * 128    # 16,384 B
    b_tot_b = 2 * b_half_b  # 32,768 B
    stg_b = a_tot_b + b_tot_b  # 49,152 B

    name = f"alien_sm90a_grouped_gemm_{dt}_{out_dt}"
    acc_regs = [f"%c_{i}" for i in range(128)]
    acc_list = ",".join(acc_regs)
    inst = "m64n256k32.f32.e4m3.e4m3" if is_fp8 else "m64n256k16.f32.bf16.bf16"
    inst_tail = ", 1, 1" if is_fp8 else ", 1, 1, 0, 0"

    def _w(lbl: str, mb: str, ph: str) -> str:
        return (
            f"{lbl}:\n"
            f"  mbarrier.try_wait.parity.shared::cta.b64 %p_t1, [{mb}], {ph}, 10000000;\n"
            f"  @!%p_t1 bra {lbl};"
        )

    def _emit_wgmma_stage(sc_d0: str) -> str:
        ls = ["  wgmma.fence.sync.aligned;"]
        for ks in range(4):
            sc = sc_d0 if ks == 0 else "1"
            ls.append(f"  add.u64 %rd_da, %rd_da_stg, {ks * 2};")
            ls.append(f"  add.u64 %rd_db, %rd_db_stg, {ks * 2};")
            ls.append(f"  wgmma.mma_async.sync.aligned.{inst} {{{acc_list}}}, %rd_da, %rd_db, {sc}{inst_tail};")
        ls.append("  wgmma.commit_group.sync.aligned;")
        return "\n".join(ls)

    n_mb = 2 * n_stg
    init_mb = ["  @!%p_t0 bra L_MB_INIT_DONE;"]
    for s in range(n_stg):
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{s * 8}], 1;")
        init_mb.append(f"  mbarrier.init.shared::cta.b64 [%r_mb+{(n_stg + s) * 8}], 256;")
    init_mb.append("L_MB_INIT_DONE:")

    o_eb = 4 if out_dt == "f32" else (2 if out_dt == "bf16" else 1)
    o_al = 7 if out_dt == "f32" else (3 if out_dt == "bf16" else 1)
    o_sh = 2 if out_dt == "f32" else (1 if out_dt == "bf16" else 0)
    nt_stride_b = 8 * o_eb

    # Fast unbranched epilogue (ep==0, !bias, aligned, n0+256<=N) + general slow epilogue
    ep_lines: List[str] = [
        "  mov.f32 %f_ag, %f_absc;",
        "  setp.ne.u64 %p0, %rd_alpha, 0; @!%p0 bra L_NAL;",
        "  shl.b64 %rd_t0, %rd_g, 2; add.u64 %rd_t0, %rd_alpha, %rd_t0; ld.global.f32 %f_ag, [%rd_t0];",
        "L_NAL:",
        f"  mul.lo.u64 %rd_t0, %rd_N, {o_eb}; or.b64 %rd_t0, %rd_t0, %rd_out; and.b64 %rd_t0, %rd_t0, {o_al}; setp.eq.u64 %p_oaln, %rd_t0, 0;",
        "  setp.eq.s32 %p_fast_ep, %rs_ep, 0; not.pred %p0, %p_bias; and.pred %p_fast_ep, %p_fast_ep, %p0;",
        "  and.pred %p_fast_ep, %p_fast_ep, %p_oaln;",
        f"  add.u64 %rd_t0, %rd_n0, {bn}; setp.le.u64 %p0, %rd_t0, %rd_N; and.pred %p_fast_ep, %p_fast_ep, %p0;",
        "  @!%p_fast_ep bra L_EP_SLOW;",
        "  mul.f32 %f_ag_tot, %f_ag, %f_oinv;",
        "  @!%p_r0 bra L_EPF_R1;",
        "  mad.lo.u64 %rd_ob0, %rd_mr0, %rd_N, %rd_n0; add.u64 %rd_ob0, %rd_ob0, %rd_csub2;",
        (f"  shl.b64 %rd_ob0, %rd_ob0, {o_sh}; " if o_sh > 0 else "  ") + "add.u64 %rd_ob0, %rd_out, %rd_ob0;",
    ]
    for nt in range(32):
        r0, r1 = f"%c_{4*nt}", f"%c_{4*nt+1}"
        off = nt * nt_stride_b
        if out_dt == "bf16":
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; cvt.rn.bf16x2.f32 %r_v0, {r1}, {r0}; st.global.b32 [%rd_ob0+{off}], %r_v0;")
        elif out_dt == "f32":
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; st.global.v2.f32 [%rd_ob0+{off}], {{{r0}, {r1}}};")
        else:
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; cvt.rn.satfinite.e4m3x2.f32 %h0, {r1}, {r0}; st.global.b16 [%rd_ob0+{off}], %h0;")
    ep_lines += [
        "L_EPF_R1:",
        "  @!%p_r1 bra L_TILE_NEXT;",
        "  mad.lo.u64 %rd_ob1, %rd_mr1, %rd_N, %rd_n0; add.u64 %rd_ob1, %rd_ob1, %rd_csub2;",
        (f"  shl.b64 %rd_ob1, %rd_ob1, {o_sh}; " if o_sh > 0 else "  ") + "add.u64 %rd_ob1, %rd_out, %rd_ob1;",
    ]
    for nt in range(32):
        r0, r1 = f"%c_{4*nt+2}", f"%c_{4*nt+3}"
        off = nt * nt_stride_b
        if out_dt == "bf16":
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; cvt.rn.bf16x2.f32 %r_v0, {r1}, {r0}; st.global.b32 [%rd_ob1+{off}], %r_v0;")
        elif out_dt == "f32":
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; st.global.v2.f32 [%rd_ob1+{off}], {{{r0}, {r1}}};")
        else:
            ep_lines.append(f"  mul.f32 {r0}, {r0}, %f_ag_tot; mul.f32 {r1}, {r1}, %f_ag_tot; cvt.rn.satfinite.e4m3x2.f32 %h0, {r1}, {r0}; st.global.b16 [%rd_ob1+{off}], %h0;")
    ep_lines.append("  bra L_TILE_NEXT;")

    ep_lines.append("L_EP_SLOW:")
    for nt in range(32):
        c_base = nt * 8
        ep_lines.append(
            f"  add.u64 %rd_col, %rd_n0, {c_base}; add.u64 %rd_col, %rd_col, %rd_csub2;\n"
            f"  setp.lt.u64 %p_c0, %rd_col, %rd_N;\n"
            f"  add.u64 %rd_col1, %rd_col, 1; setp.lt.u64 %p_c1, %rd_col1, %rd_N;\n"
            f"  @!%p_c0 bra L_EN_{nt};\n"
            f"  mov.f32 %fb0, 0f00000000; mov.f32 %fb1, 0f00000000;\n"
            f"  @!%p_bias bra L_NB_{nt};\n"
            f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_col;\n"
            f"  @%p_bf32 shl.b64 %rd_t0, %rd_idx, 2; @%p_bf32 add.u64 %rd_t0, %rd_bias, %rd_t0;\n"
            f"  @%p_bf32 ld.global.f32 %fb0, [%rd_t0];\n"
            f"  and.pred %p_t1, %p_bf32, %p_c1; @%p_t1 ld.global.f32 %fb1, [%rd_t0+4];\n"
            f"  @!%p_bf32 shl.b64 %rd_t0, %rd_idx, 1; @!%p_bf32 add.u64 %rd_t0, %rd_bias, %rd_t0;\n"
            f"  @!%p_bf32 ld.global.u16 %h0, [%rd_t0]; @!%p_bf32 cvt.u32.u16 %r_t0, %h0; @!%p_bf32 shl.b32 %r_t0, %r_t0, 16; @!%p_bf32 mov.b32 %fb0, %r_t0;\n"
            f"  not.pred %p_t1, %p_bf32; and.pred %p_t1, %p_t1, %p_c1;\n"
            f"  @%p_t1 ld.global.u16 %h0, [%rd_t0+2]; @%p_t1 cvt.u32.u16 %r_t0, %h0; @%p_t1 shl.b32 %r_t0, %r_t0, 16; @%p_t1 mov.b32 %fb1, %r_t0;\n"
            f"L_NB_{nt}:"
        )
        for ri, (pr, mr, q0, q1) in enumerate([("%p_r0", "%rd_mr0", 0, 1), ("%p_r1", "%rd_mr1", 2, 3)]):
            r0 = f"%c_{4 * nt + q0}"
            r1 = f"%c_{4 * nt + q1}"
            ep_lines.append(
                f"  @!{pr} bra L_ER_{nt}_{ri};\n"
                f"  fma.rn.f32 {r0}, {r0}, %f_ag, %fb0;\n"
                f"  fma.rn.f32 {r1}, {r1}, %f_ag, %fb1;\n"
                + _emit_epilogue_act_f32(r0, "%rs_ep").rstrip() + "\n"
                + _emit_epilogue_act_f32(r1, "%rs_ep").rstrip() + "\n"
                + f"  mul.f32 {r0}, {r0}, %f_oinv; mul.f32 {r1}, {r1}, %f_oinv;\n"
                + f"  mad.lo.u64 %rd_idx, {mr}, %rd_N, %rd_col;\n"
                + f"  and.pred %p_pair, %p_oaln, %p_c1;"
            )
            if out_dt == "bf16":
                ep_lines.append(
                    f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  cvt.rn.bf16x2.f32 %r_v0, {r1}, {r0};\n"
                    f"  @%p_pair st.global.b32 [%rd_idx], %r_v0;\n"
                    f"  @!%p_pair mov.b32 {{%h0, %h1}}, %r_v0; @!%p_pair st.global.b16 [%rd_idx], %h0;\n"
                    f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 st.global.b16 [%rd_idx+2], %h1;"
                )
            elif out_dt == "f32":
                ep_lines.append(
                    f"  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  @%p_pair st.global.v2.f32 [%rd_idx], {{{r0}, {r1}}};\n"
                    f"  @!%p_pair st.global.f32 [%rd_idx], {r0};\n"
                    f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 st.global.f32 [%rd_idx+4], {r1};"
                )
            else:
                ep_lines.append(
                    f"  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                    f"  cvt.rn.satfinite.e4m3x2.f32 %h0, {r1}, {r0};\n"
                    f"  cvt.u32.u16 %r_v0, %h0;\n"
                    f"  @%p_pair st.global.b16 [%rd_idx], %h0;\n"
                    f"  @!%p_pair st.global.u8 [%rd_idx], %r_v0;\n"
                    f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 shr.u32 %r_v0, %r_v0, 8; @%p_t1 st.global.u8 [%rd_idx+1], %r_v0;"
                )
            ep_lines.append(f"L_ER_{nt}_{ri}:")
        ep_lines.append(f"L_EN_{nt}:")

    tile_map = """  sub.u64 %rd_loc, %rd_myt, %rd_tcur;
  shl.b64 %rd_t0, %rd_ntiles, 3;
  div.u64 %rd_sup, %rd_loc, %rd_t0;
  rem.u64 %rd_rem, %rd_loc, %rd_t0;
  shl.b64 %rd_mbase, %rd_sup, 3;
  sub.u64 %rd_t0, %rd_gmt, %rd_mbase;
  min.u64 %rd_gmr, %rd_t0, 8;
  div.u64 %rd_nt, %rd_rem, %rd_gmr;
  rem.u64 %rd_t0, %rd_rem, %rd_gmr;
  add.u64 %rd_mt, %rd_mbase, %rd_t0;
  shl.b64 %rd_ms, %rd_mt, 7; add.u64 %rd_ms, %rd_m0, %rd_ms;
  shl.b64 %rd_n0, %rd_nt, 8;"""

    ptx = f"""{PTX_HEADER_SM90A}
.extern .shared .align 1024 .b8 dyn_smem[];

.visible .entry {name}(
  .param .align 64 .b8 p_tmap_x[128],
  .param .align 64 .b8 p_tmap_w[128],
  .param .u64 p_offsets,
  .param .u64 p_bias,
  .param .u64 p_alpha,
  .param .u64 p_out,
  .param .s64 p_G,
  .param .s64 p_total_M,
  .param .s64 p_K,
  .param .s64 p_N,
  .param .f32 p_ab_scale,
  .param .f32 p_out_inv_scale,
  .param .s32 p_epilogue,
  .param .s32 p_bias_f32
)
.reqntid 384, 1, 1
{{
  .shared .align 8 .u64 mbar[{n_mb}];
  .reg .pred %p0, %p_t0, %p_t1, %p_bias, %p_bf32, %p_oaln, %p_fast_ep, %p_r0, %p_r1, %p_c0, %p_c1, %p_pair, %p_is_wg1, %p_is_prod;
  .reg .b16 %h0, %h1;
  .reg .b32 %r_v0;
  .reg .u32 %r_tid, %r_wg, %r_ltid, %r_wid, %r_lane, %r_grp, %r_csub, %r_csub2, %r_sm, %r_mb;
  .reg .u32 %r_g32, %r_m032, %r_n032, %r_k32, %r_gk, %r_stg, %r_pstg, %r_ph, %r_mb_cur, %r_sm_off, %r_t0, %r_t1;
  .reg .s32 %rs_s, %rs_e, %rs_ep, %rs_bf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_tmx, %rd_tmw, %rd_off, %rd_bias, %rd_alpha, %rd_out;
  .reg .u64 %rd_G, %rd_totM, %rd_K, %rd_N, %rd_ntiles, %rd_ktiles, %rd_g, %rd_tcur, %rd_myt, %rd_step;
  .reg .u64 %rd_m0, %rd_m1, %rd_mlen, %rd_gmt, %rd_gt, %rd_loc, %rd_sup, %rd_rem, %rd_mbase, %rd_gmr, %rd_mt, %rd_nt, %rd_ms, %rd_n0;
  .reg .u64 %rd_mr0, %rd_mr1, %rd_col, %rd_col1, %rd_csub2, %rd_kt, %rd_idx, %rd_t0, %rd_ob0, %rd_ob1;
  .reg .u64 %rd_da0, %rd_db0, %rd_da_stg, %rd_db_stg, %rd_da, %rd_db;
  .reg .f32 %f_absc, %f_oinv, %f_ag, %f_ag_tot, %fb0, %fb1, %ft0;
  .reg .f32 {", ".join(acc_regs)};

  mov.b64 %rd_t0, p_tmap_x; cvta.param.u64 %rd_tmx, %rd_t0;
  mov.b64 %rd_t0, p_tmap_w; cvta.param.u64 %rd_tmw, %rd_t0;
  ld.param.u64 %rd_off, [p_offsets];
  ld.param.u64 %rd_bias, [p_bias];
  ld.param.u64 %rd_alpha, [p_alpha];
  ld.param.u64 %rd_out, [p_out];
{_ld_nonneg_i64("%rd_G", "p_G")}{_ld_nonneg_i64("%rd_totM", "p_total_M")}{_ld_nonneg_i64("%rd_K", "p_K")}{_ld_nonneg_i64("%rd_N", "p_N")}  ld.param.f32 %f_absc, [p_ab_scale];
  ld.param.f32 %f_oinv, [p_out_inv_scale];
  ld.param.s32 %rs_ep, [p_epilogue];
  ld.param.s32 %rs_bf32, [p_bias_f32];

  setp.eq.u64 %p0, %rd_G, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_totM, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_N, 0; @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x; shr.u32 %r_wg, %r_tid, 7; and.b32 %r_ltid, %r_tid, 127;
  setp.eq.u32 %p_t0, %r_tid, 0;
  setp.eq.u32 %p_is_prod, %r_wg, 2;
  setp.eq.u32 %p_is_wg1, %r_wg, 1;

  mov.u32 %r_sm, dyn_smem; add.u32 %r_sm, %r_sm, 1023; and.b32 %r_sm, %r_sm, 0xfffffc00;
  mov.u32 %r_mb, mbar;
{chr(10).join(init_mb)}
  fence.mbarrier_init.release.cluster;
  bar.sync 0;

  add.u64 %rd_ntiles, %rd_N, 255; shr.u64 %rd_ntiles, %rd_ntiles, 8;
  add.u64 %rd_ktiles, %rd_K, {bk - 1}; div.u64 %rd_ktiles, %rd_ktiles, {bk};

  mov.u32 %r_gk, 0;
  mov.u64 %rd_g, 0; mov.u64 %rd_tcur, 0;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_myt, %r_t0;
  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;

  @%p_is_prod bra L_PRODUCER;

  setmaxnreg.inc.sync.aligned.u32 232;
  shr.u32 %r_wid, %r_ltid, 5; and.b32 %r_lane, %r_ltid, 31;
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  cvt.u64.u32 %rd_csub2, %r_csub2;
  setp.ne.u64 %p_bias, %rd_bias, 0;
  setp.ne.u32 %p_bf32, %rs_bf32, 0;

  shr.u32 %r_t0, %r_sm, 4; cvt.u64.u32 %rd_da0, %r_t0; or.b64 %rd_da0, %rd_da0, {WGMMA_DESC_SWZ128};
  add.u64 %rd_db0, %rd_da0, {a_tot_b >> 4};
  @%p_is_wg1 add.u64 %rd_da0, %rd_da0, {a_wg_b >> 4};

L_C_GRP:
  setp.ge.u64 %p0, %rd_g, %rd_G; @%p0 bra L_DONE;
  shl.b64 %rd_t0, %rd_g, 2; add.u64 %rd_idx, %rd_off, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_m0, %rs_s; cvt.u64.s32 %rd_m1, %rs_e;
  min.u64 %rd_m0, %rd_m0, %rd_totM; min.u64 %rd_m1, %rd_m1, %rd_totM;
  sub.u64 %rd_mlen, %rd_m1, %rd_m0;
  add.u64 %rd_gmt, %rd_mlen, 127; shr.u64 %rd_gmt, %rd_gmt, 7;
  mul.lo.u64 %rd_gt, %rd_gmt, %rd_ntiles;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;

L_C_TILE:
  setp.ge.u64 %p0, %rd_myt, %rd_t0; @%p0 bra L_C_NEXT_GRP;
{tile_map}

  shl.b32 %r_t0, %r_wid, 4; add.u32 %r_t0, %r_t0, %r_grp; @%p_is_wg1 add.u32 %r_t0, %r_t0, 64;
  cvt.u64.u32 %rd_idx, %r_t0;
  add.u64 %rd_mr0, %rd_ms, %rd_idx; add.u64 %rd_mr1, %rd_mr0, 8;
  setp.lt.u64 %p_r0, %rd_mr0, %rd_m1; setp.lt.u64 %p_r1, %rd_mr1, %rd_m1;

  setp.eq.u64 %p0, %rd_ktiles, 0; @%p0 bra L_ZERO_C;

  rem.u32 %r_pstg, %r_gk, {n_stg};
  div.u32 %r_ph, %r_gk, {n_stg}; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, %r_t1;
{_w("L_WF0", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_pstg, {stg_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1;
  add.u64 %rd_da_stg, %rd_da0, %rd_t0; add.u64 %rd_db_stg, %rd_db0, %rd_t0;
{_emit_wgmma_stage("0")}
  add.u32 %r_gk, %r_gk, 1;

  mov.u64 %rd_kt, 1;
L_C_KLOOP:
  setp.ge.u64 %p0, %rd_kt, %rd_ktiles; @%p0 bra L_C_DRAIN;
  rem.u32 %r_stg, %r_gk, {n_stg};
  div.u32 %r_ph, %r_gk, {n_stg}; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, %r_t1;
{_w("L_WF", "%r_mb_cur", "%r_ph")}
  mul.lo.u32 %r_t1, %r_stg, {stg_b >> 4}; cvt.u64.u32 %rd_t0, %r_t1;
  add.u64 %rd_da_stg, %rd_da0, %rd_t0; add.u64 %rd_db_stg, %rd_db0, %rd_t0;
{_emit_wgmma_stage("1")}
  wgmma.wait_group.sync.aligned 1;
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {n_stg * 8}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  mov.u32 %r_pstg, %r_stg;
  add.u32 %r_gk, %r_gk, 1;
  add.u64 %rd_kt, %rd_kt, 1;
  bra L_C_KLOOP;

L_C_DRAIN:
  wgmma.wait_group.sync.aligned 0;
  shl.b32 %r_t1, %r_pstg, 3; add.u32 %r_mb_cur, %r_mb, {n_stg * 8}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
  mbarrier.arrive.shared::cta.b64 _, [%r_mb_cur];
  bra L_TILE_EP;

L_ZERO_C:
{chr(10).join(f"  mov.f32 {r}, 0f00000000;" for r in acc_regs)}

L_TILE_EP:
{chr(10).join(ep_lines)}

L_TILE_NEXT:
  add.u64 %rd_myt, %rd_myt, %rd_step;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;
  bra L_C_TILE;

L_C_NEXT_GRP:
  add.u64 %rd_tcur, %rd_tcur, %rd_gt;
  add.u64 %rd_g, %rd_g, 1;
  bra L_C_GRP;

L_PRODUCER:
  setmaxnreg.dec.sync.aligned.u32 40;
  setp.ne.u32 %p0, %r_ltid, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_ktiles, 0; @%p0 bra L_DONE;

L_P_GRP:
  setp.ge.u64 %p0, %rd_g, %rd_G; @%p0 bra L_DONE;
  shl.b64 %rd_t0, %rd_g, 2; add.u64 %rd_idx, %rd_off, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_m0, %rs_s; cvt.u64.s32 %rd_m1, %rs_e;
  min.u64 %rd_m0, %rd_m0, %rd_totM; min.u64 %rd_m1, %rd_m1, %rd_totM;
  sub.u64 %rd_mlen, %rd_m1, %rd_m0;
  add.u64 %rd_gmt, %rd_mlen, 127; shr.u64 %rd_gmt, %rd_gmt, 7;
  mul.lo.u64 %rd_gt, %rd_gmt, %rd_ntiles;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;

L_P_TILE:
  setp.ge.u64 %p0, %rd_myt, %rd_t0; @%p0 bra L_P_NEXT_GRP;
{tile_map}
  cvt.u32.u64 %r_g32, %rd_g; cvt.u32.u64 %r_m032, %rd_ms; cvt.u32.u64 %r_n032, %rd_n0;
  mov.u64 %rd_kt, 0;
L_P_KLOOP:
  setp.ge.u64 %p0, %rd_kt, %rd_ktiles; @%p0 bra L_P_TILE_NEXT;
  rem.u32 %r_stg, %r_gk, {n_stg};
  setp.lt.u32 %p0, %r_gk, {n_stg}; @%p0 bra L_P_ISSUE;
  sub.u32 %r_t1, %r_gk, {n_stg}; div.u32 %r_ph, %r_t1, {n_stg}; and.b32 %r_ph, %r_ph, 1;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, {n_stg * 8}; add.u32 %r_mb_cur, %r_mb_cur, %r_t1;
{_w("L_P_WE", "%r_mb_cur", "%r_ph")}
L_P_ISSUE:
  mul.lo.u64 %rd_idx, %rd_kt, {bk}; cvt.u32.u64 %r_k32, %rd_idx;
  shl.b32 %r_t1, %r_stg, 3; add.u32 %r_mb_cur, %r_mb, %r_t1;
  mbarrier.arrive.expect_tx.shared::cta.b64 _, [%r_mb_cur], {stg_b};
  mul.lo.u32 %r_sm_off, %r_stg, {stg_b}; add.u32 %r_sm_off, %r_sm_off, %r_sm;
  cp.async.bulk.tensor.2d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_sm_off], [%rd_tmx, {{%r_k32, %r_m032}}], [%r_mb_cur];
  add.u32 %r_t0, %r_sm_off, {a_tot_b};
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmw, {{%r_k32, %r_n032, %r_g32}}], [%r_mb_cur];
  add.u32 %r_t0, %r_sm_off, {a_tot_b + b_half_b};
  add.u32 %r_t1, %r_n032, 128;
  cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes [%r_t0], [%rd_tmw, {{%r_k32, %r_t1, %r_g32}}], [%r_mb_cur];
  add.u32 %r_gk, %r_gk, 1;
  add.u64 %rd_kt, %rd_kt, 1;
  bra L_P_KLOOP;

L_P_TILE_NEXT:
  add.u64 %rd_myt, %rd_myt, %rd_step;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;
  bra L_P_TILE;

L_P_NEXT_GRP:
  add.u64 %rd_tcur, %rd_tcur, %rd_gt;
  add.u64 %rd_g, %rd_g, 1;
  bra L_P_GRP;

L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_fb_persistent_grouped_gemm_ptx(
    dt: str = "bf16",
    arch: str = "sm_80",
    out_dt: str = "bf16",
) -> Tuple[str, str]:
    """High-throughput Persistent Grouped FP8/BF16 GEMM for Ampere sm_80 & Ada/Blackwell sm_89/sm_100.

    - BM=128, BN=128, BK=32 (BF16) / BK=64 (native FP8 sm_89), bx=256 (2x4 warp grid, 64 accum regs/thread!).
    - 2-stage cp.async.cg.shared.global software-pipelined double-buffering (2x16B for A + 2x16B for B
      per thread, 40 KB static smem) on 16B-aligned K-full tiles + safe scalar fallback for odd K / unaligned views.
    - Persistent scheduler (gx = num_sms * 2) with N-outer / M-inner L2-locality ordering.
    """
    if dt not in ("bf16", "e4m3"):
        raise ValueError(f"Unsupported dt={dt!r}")
    if arch not in ("sm_80", "sm_89"):
        raise ValueError(f"Unsupported arch={arch!r}")
    if out_dt not in ("bf16", "f32", "e4m3"):
        raise ValueError(f"Unsupported out_dt={out_dt!r}")

    hdr = PTX_HEADER_SM89 if arch == "sm_89" else PTX_HEADER_SM80
    native_fp8 = (arch == "sm_89" and dt == "e4m3")
    is_fp8_in = (dt == "e4m3")
    can_cp_async = native_fp8 or (not is_fp8_in)  # direct 16B DMA for BF16 & native sm_89 FP8
    bk = 64 if native_fp8 else 32
    sm_str = 80  # 64B + 16B pad (16B-aligned)
    a_sz = 128 * sm_str      # 10,240 B (BM=128!)
    b_sz = 128 * sm_str      # 10,240 B (BN=128!)
    stg_sz = a_sz + b_sz     # 20,480 B (2 stages = 40,960 B < 48 KB static smem -> 2-3 CTAs/SM!)
    n_stages = 2 if can_cp_async else 1

    name = f"alien_fb_grouped_gemm_{dt}_{out_dt}_{arch}"
    mma_op = (
        "mma.sync.aligned.m16n8k32.row.col.f32.e4m3.e4m3.f32"
        if native_fp8
        else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    )
    acc_regs = [f"%c_{m}_{n}_{q}" for m in range(4) for n in range(4) for q in range(4)]

    # Fast cp.async tile loader (256 threads: 2x16B for A [128x64B], 2x16B for B [128x64B])
    def _emit_cp_async_stage(stg_reg_off: str, k0_reg: str, tag: str) -> str:
        eb = 1 if native_fp8 else 2
        v_el = 16 if native_fp8 else 8
        lines: List[str] = [
            f"  add.u64 %rd_t0, {k0_reg}, {bk}; setp.le.u64 %p_kfull, %rd_t0, %rd_K;",
            f"  and.pred %p_fast, %p_kfull, %p_ab_aln;",
            f"  @!%p_fast bra L_SC_STG_{tag};",
            f"  add.u64 %rd_gk, {k0_reg}, %rd_acol;",
            # A half 0 (rows 0..63) & half 1 (rows 64..127)
            f"  add.u32 %r_dst, {stg_reg_off}, %r_da0_off;",
            f"  add.u64 %rd_gr, %rd_ms, %rd_arow; setp.lt.u64 %p_rb, %rd_gr, %rd_m1;",
            f"  mad.lo.u64 %rd_idx, %rd_gr, %rd_K, %rd_gk;",
            f"  {'shl.b64 %rd_idx, %rd_idx, 1; ' if eb == 2 else ''}add.u64 %rd_idx, %rd_x, %rd_idx;",
            f"  @%p_rb cp.async.cg.shared.global [%r_dst], [%rd_idx], 16;",
            f"  @!%p_rb st.shared.v4.b32 [%r_dst], {{%rz,%rz,%rz,%rz}};",
            f"  add.u32 %r_dst, {stg_reg_off}, %r_da1_off;",
            f"  add.u64 %rd_gr, %rd_gr, 64; setp.lt.u64 %p_rb, %rd_gr, %rd_m1;",
            f"  mad.lo.u64 %rd_idx, %rd_gr, %rd_K, %rd_gk;",
            f"  {'shl.b64 %rd_idx, %rd_idx, 1; ' if eb == 2 else ''}add.u64 %rd_idx, %rd_x, %rd_idx;",
            f"  @%p_rb cp.async.cg.shared.global [%r_dst], [%rd_idx], 16;",
            f"  @!%p_rb st.shared.v4.b32 [%r_dst], {{%rz,%rz,%rz,%rz}};",
            # B half 0 (cols 0..63) & half 1 (cols 64..127)
            f"  add.u32 %r_dst, {stg_reg_off}, %r_db0_off;",
            f"  add.u64 %rd_gr, %rd_n0, %rd_arow; setp.lt.u64 %p_rb, %rd_gr, %rd_N;",
            f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_gr; mad.lo.u64 %rd_idx, %rd_idx, %rd_K, %rd_gk;",
            f"  {'shl.b64 %rd_idx, %rd_idx, 1; ' if eb == 2 else ''}add.u64 %rd_idx, %rd_w, %rd_idx;",
            f"  @%p_rb cp.async.cg.shared.global [%r_dst], [%rd_idx], 16;",
            f"  @!%p_rb st.shared.v4.b32 [%r_dst], {{%rz,%rz,%rz,%rz}};",
            f"  add.u32 %r_dst, {stg_reg_off}, %r_db1_off;",
            f"  add.u64 %rd_gr, %rd_gr, 64; setp.lt.u64 %p_rb, %rd_gr, %rd_N;",
            f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_gr; mad.lo.u64 %rd_idx, %rd_idx, %rd_K, %rd_gk;",
            f"  {'shl.b64 %rd_idx, %rd_idx, 1; ' if eb == 2 else ''}add.u64 %rd_idx, %rd_w, %rd_idx;",
            f"  @%p_rb cp.async.cg.shared.global [%r_dst], [%rd_idx], 16;",
            f"  @!%p_rb st.shared.v4.b32 [%r_dst], {{%rz,%rz,%rz,%rz}};",
            f"  bra L_END_STG_{tag};",
            f"L_SC_STG_{tag}:",
            f"  add.u64 %rd_gk, {k0_reg}, %rd_acol;",
        ]
        for ah, aoff_reg in [(0, "%r_da0_off"), (64, "%r_da1_off")]:
            lines.append(
                f"  add.u32 %r_dst, {stg_reg_off}, {aoff_reg};\n"
                f"  add.u64 %rd_gr, %rd_ms, %rd_arow; {'add.u64 %rd_gr, %rd_gr, 64; ' if ah else ''}setp.lt.u64 %p_rb, %rd_gr, %rd_m1;\n"
                f"  mad.lo.u64 %rd_idx, %rd_gr, %rd_K, %rd_gk;"
            )
            for j in range(v_el):
                lines.append(f"  add.u64 %rd_t0, %rd_gk, {j}; setp.lt.u64 %p0, %rd_t0, %rd_K; and.pred %p0, %p0, %p_rb;")
                if native_fp8:
                    lines.append(
                        f"  mov.u32 %r_val, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 add.u64 %rd_t0, %rd_x, %rd_t0;\n"
                        f"  @%p0 ld.global.u8 %r_val, [%rd_t0]; st.shared.u8 [%r_dst+{j}], %r_val;"
                    )
                else:
                    lines.append(
                        f"  mov.b16 %h0, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 shl.b64 %rd_t0, %rd_t0, 1; @%p0 add.u64 %rd_t0, %rd_x, %rd_t0;\n"
                        f"  @%p0 ld.global.b16 %h0, [%rd_t0]; st.shared.b16 [%r_dst+{j * 2}], %h0;"
                    )
        for bh, boff_reg in [(0, "%r_db0_off"), (64, "%r_db1_off")]:
            lines.append(
                f"  add.u32 %r_dst, {stg_reg_off}, {boff_reg};\n"
                f"  add.u64 %rd_gr, %rd_n0, %rd_arow; {'add.u64 %rd_gr, %rd_gr, 64; ' if bh else ''}setp.lt.u64 %p_rb, %rd_gr, %rd_N;\n"
                f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_gr; mad.lo.u64 %rd_idx, %rd_idx, %rd_K, %rd_gk;"
            )
            for j in range(v_el):
                lines.append(f"  add.u64 %rd_t0, %rd_gk, {j}; setp.lt.u64 %p0, %rd_t0, %rd_K; and.pred %p0, %p0, %p_rb;")
                if native_fp8:
                    lines.append(
                        f"  mov.u32 %r_val, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 add.u64 %rd_t0, %rd_w, %rd_t0;\n"
                        f"  @%p0 ld.global.u8 %r_val, [%rd_t0]; st.shared.u8 [%r_dst+{j}], %r_val;"
                    )
                else:
                    lines.append(
                        f"  mov.b16 %h0, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 shl.b64 %rd_t0, %rd_t0, 1; @%p0 add.u64 %rd_t0, %rd_w, %rd_t0;\n"
                        f"  @%p0 ld.global.b16 %h0, [%rd_t0]; st.shared.b16 [%r_dst+{j * 2}], %h0;"
                    )
        lines.append(f"L_END_STG_{tag}:\n  cp.async.commit_group;")
        return "\n".join(lines)

    # Software OFP8 decode loader (sm_80 only when dt == e4m3)
    def _emit_sw_fp8_stage() -> str:
        lines: List[str] = ["  add.u64 %rd_gk, %rd_k0, %rd_acol;"]
        for ah, aoff_reg in [(0, "%r_da0_off"), (64, "%r_da1_off")]:
            lines.append(
                f"  add.u32 %r_dst, %r_sm, {aoff_reg};\n"
                f"  add.u64 %rd_gr, %rd_ms, %rd_arow; {'add.u64 %rd_gr, %rd_gr, 64; ' if ah else ''}setp.lt.u64 %p_rb, %rd_gr, %rd_m1;\n"
                f"  mad.lo.u64 %rd_idx, %rd_gr, %rd_K, %rd_gk;"
            )
            for j in range(8):
                lines.append(
                    f"  add.u64 %rd_t0, %rd_gk, {j}; setp.lt.u64 %p0, %rd_t0, %rd_K; and.pred %p0, %p0, %p_rb;\n"
                    f"  mov.u32 %r_val, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 add.u64 %rd_t0, %rd_x, %rd_t0;\n"
                    f"  @%p0 ld.global.u8 %r_val, [%rd_t0]; call (%ft0), _sw_e4m3_to_f32, (%r_val); cvt.rn.bf16.f32 %h0, %ft0;\n"
                    f"  st.shared.b16 [%r_dst+{j * 2}], %h0;"
                )
        for bh, boff_reg in [(0, "%r_db0_off"), (64, "%r_db1_off")]:
            lines.append(
                f"  add.u32 %r_dst, %r_sm, {boff_reg};\n"
                f"  add.u64 %rd_gr, %rd_n0, %rd_arow; {'add.u64 %rd_gr, %rd_gr, 64; ' if bh else ''}setp.lt.u64 %p_rb, %rd_gr, %rd_N;\n"
                f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_gr; mad.lo.u64 %rd_idx, %rd_idx, %rd_K, %rd_gk;"
            )
            for j in range(8):
                lines.append(
                    f"  add.u64 %rd_t0, %rd_gk, {j}; setp.lt.u64 %p0, %rd_t0, %rd_K; and.pred %p0, %p0, %p_rb;\n"
                    f"  mov.u32 %r_val, 0; @%p0 add.u64 %rd_t0, %rd_idx, {j}; @%p0 add.u64 %rd_t0, %rd_w, %rd_t0;\n"
                    f"  @%p0 ld.global.u8 %r_val, [%rd_t0]; call (%ft0), _sw_e4m3_to_f32, (%r_val); cvt.rn.bf16.f32 %h0, %ft0;\n"
                    f"  st.shared.b16 [%r_dst+{j * 2}], %h0;"
                )
        return "\n".join(lines)

    # Warp MMA body (2 k-steps, 4 m-tiles x 4 n-tiles = 64 rows x 32 cols per warp -> BM=128, BN=128!)
    mma_lines: List[str] = []
    for ks in range(2):
        kb = ks * 32
        for m in range(4):
            ao = m * 16 * sm_str + kb
            mma_lines.append(
                f"  ld.shared.b32 %a{m}_0, [%r_sa_cur+{ao}]; ld.shared.b32 %a{m}_1, [%r_sa_cur+{ao + 8 * sm_str}];\n"
                f"  ld.shared.b32 %a{m}_2, [%r_sa_cur+{ao + 16}]; ld.shared.b32 %a{m}_3, [%r_sa_cur+{ao + 8 * sm_str + 16}];"
            )
        for n in range(4):
            bo = n * 8 * sm_str + kb
            mma_lines.append(f"  ld.shared.b32 %b0, [%r_sb_cur+{bo}]; ld.shared.b32 %b1, [%r_sb_cur+{bo + 16}];")
            for m in range(4):
                mma_lines.append(
                    f"  {mma_op} {{%c_{m}_{n}_0,%c_{m}_{n}_1,%c_{m}_{n}_2,%c_{m}_{n}_3}}, "
                    f"{{%a{m}_0,%a{m}_1,%a{m}_2,%a{m}_3}}, {{%b0,%b1}}, "
                    f"{{%c_{m}_{n}_0,%c_{m}_{n}_1,%c_{m}_{n}_2,%c_{m}_{n}_3}};"
                )

    if can_cp_async:
        k_loop_str = (
            "  setp.eq.u64 %p0, %rd_K, 0; @%p0 bra L_TILE_EP;\n"
            "  mov.u64 %rd_k0, 0; mov.u32 %r_stg, 0;\n"
            "  mov.u32 %r_sbase, %r_sm;\n"
            + _emit_cp_async_stage("%r_sbase", "%rd_k0", "PRE") + "\n"
            "L_KLOOP:\n"
            f"  add.u64 %rd_knxt, %rd_k0, {bk};\n"
            "  setp.lt.u64 %p_has_nxt, %rd_knxt, %rd_K;\n"
            "  xor.b32 %r_nstg, %r_stg, 1;\n"
            f"  mul.lo.u32 %r_t0, %r_nstg, {stg_sz}; add.u32 %r_nsbase, %r_sm, %r_t0;\n"
            "  @!%p_has_nxt bra L_WAIT_LAST;\n"
            + _emit_cp_async_stage("%r_nsbase", "%rd_knxt", "NXT") + "\n"
            "  cp.async.wait_group 1;\n"
            "  bra L_RUN_MMA;\n"
            "L_WAIT_LAST:\n"
            "  cp.async.wait_group 0;\n"
            "L_RUN_MMA:\n"
            "  bar.sync 0;\n"
            f"  mul.lo.u32 %r_t0, %r_stg, {stg_sz};\n"
            "  add.u32 %r_sa_cur, %r_sa, %r_t0; add.u32 %r_sb_cur, %r_sb, %r_t0;\n"
            + "\n".join(mma_lines) + "\n"
            "  bar.sync 0;\n"
            "  mov.u64 %rd_k0, %rd_knxt; mov.u32 %r_stg, %r_nstg;\n"
            "  @%p_has_nxt bra L_KLOOP;"
        )
    else:
        k_loop_str = (
            "  mov.u64 %rd_k0, 0;\n"
            "  mov.u32 %r_sa_cur, %r_sa; mov.u32 %r_sb_cur, %r_sb;\n"
            "L_KLOOP:\n"
            "  setp.ge.u64 %p0, %rd_k0, %rd_K; @%p0 bra L_TILE_EP;\n"
            + _emit_sw_fp8_stage() + "\n"
            "  bar.sync 0;\n"
            + "\n".join(mma_lines) + "\n"
            "  bar.sync 0;\n"
            f"  add.u64 %rd_k0, %rd_k0, {bk};\n"
            "  bra L_KLOOP;"
        )

    o_eb = 4 if out_dt == "f32" else (2 if out_dt == "bf16" else 1)
    o_al = 7 if out_dt == "f32" else (3 if out_dt == "bf16" else 1)
    ep_lines: List[str] = [
        "  mov.f32 %f_ag, %f_absc;",
        "  setp.ne.u64 %p0, %rd_alpha, 0; @!%p0 bra L_FNAL;",
        "  shl.b64 %rd_t0, %rd_g, 2; add.u64 %rd_t0, %rd_alpha, %rd_t0; ld.global.f32 %f_ag, [%rd_t0];",
        "L_FNAL:",
        f"  mul.lo.u64 %rd_t0, %rd_N, {o_eb}; or.b64 %rd_t0, %rd_t0, %rd_out; and.b64 %rd_t0, %rd_t0, {o_al}; setp.eq.u64 %p_oaln, %rd_t0, 0;",
    ]
    for n in range(4):
        ep_lines.append(
            f"  add.u64 %rd_col, %rd_wn0, {n * 8}; add.u64 %rd_col, %rd_col, %rd_csub2;\n"
            f"  setp.lt.u64 %p_c0, %rd_col, %rd_N; add.u64 %rd_col1, %rd_col, 1; setp.lt.u64 %p_c1, %rd_col1, %rd_N;\n"
            f"  @!%p_c0 bra L_FEN_{n};\n"
            f"  mov.f32 %fb0, 0f00000000; mov.f32 %fb1, 0f00000000; @!%p_bias bra L_FNB_{n};\n"
            f"  mad.lo.u64 %rd_idx, %rd_g, %rd_N, %rd_col;\n"
            f"  @%p_bf32 shl.b64 %rd_t0, %rd_idx, 2; @%p_bf32 add.u64 %rd_t0, %rd_bias, %rd_t0;\n"
            f"  @%p_bf32 ld.global.f32 %fb0, [%rd_t0]; and.pred %p_t1, %p_bf32, %p_c1; @%p_t1 ld.global.f32 %fb1, [%rd_t0+4];\n"
            f"  @!%p_bf32 shl.b64 %rd_t0, %rd_idx, 1; @!%p_bf32 add.u64 %rd_t0, %rd_bias, %rd_t0;\n"
            f"  @!%p_bf32 ld.global.u16 %h0, [%rd_t0]; @!%p_bf32 cvt.u32.u16 %r_t0, %h0; @!%p_bf32 shl.b32 %r_t0, %r_t0, 16; @!%p_bf32 mov.b32 %fb0, %r_t0;\n"
            f"  not.pred %p_t1, %p_bf32; and.pred %p_t1, %p_t1, %p_c1;\n"
            f"  @%p_t1 ld.global.u16 %h0, [%rd_t0+2]; @%p_t1 cvt.u32.u16 %r_t0, %h0; @%p_t1 shl.b32 %r_t0, %r_t0, 16; @%p_t1 mov.b32 %fb1, %r_t0;\n"
            f"L_FNB_{n}:"
        )
        for m in range(4):
            for ri, (q0, q1, row_off) in enumerate([(0, 1, m * 16), (2, 3, m * 16 + 8)]):
                r0, r1 = f"%c_{m}_{n}_{q0}", f"%c_{m}_{n}_{q1}"
                ep_lines.append(
                    f"  add.u64 %rd_mr, %rd_wmr, {row_off}; setp.lt.u64 %p0, %rd_mr, %rd_m1; @!%p0 bra L_FER_{n}_{m}_{ri};\n"
                    f"  fma.rn.f32 {r0}, {r0}, %f_ag, %fb0; fma.rn.f32 {r1}, {r1}, %f_ag, %fb1;\n"
                    + _emit_epilogue_act_f32(r0, "%rs_ep").rstrip() + "\n"
                    + _emit_epilogue_act_f32(r1, "%rs_ep").rstrip() + "\n"
                    + f"  mul.f32 {r0}, {r0}, %f_oinv; mul.f32 {r1}, {r1}, %f_oinv;\n"
                    + f"  mad.lo.u64 %rd_idx, %rd_mr, %rd_N, %rd_col; and.pred %p_pair, %p_oaln, %p_c1;"
                )
                if out_dt == "bf16":
                    ep_lines.append(
                        f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  cvt.rn.bf16x2.f32 %r_v0, {r1}, {r0};\n"
                        f"  @%p_pair st.global.b32 [%rd_idx], %r_v0;\n"
                        f"  @!%p_pair mov.b32 {{%h0, %h1}}, %r_v0; @!%p_pair st.global.b16 [%rd_idx], %h0;\n"
                        f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 st.global.b16 [%rd_idx+2], %h1;"
                    )
                elif out_dt == "f32":
                    ep_lines.append(
                        f"  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  @%p_pair st.global.v2.f32 [%rd_idx], {{{r0}, {r1}}};\n"
                        f"  @!%p_pair st.global.f32 [%rd_idx], {r0};\n"
                        f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 st.global.f32 [%rd_idx+4], {r1};"
                    )
                elif arch == "sm_89":
                    ep_lines.append(
                        f"  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  cvt.rn.satfinite.e4m3x2.f32 %h0, {r1}, {r0};\n"
                        f"  cvt.u32.u16 %r_v0, %h0;\n"
                        f"  @%p_pair st.global.b16 [%rd_idx], %h0;\n"
                        f"  @!%p_pair st.global.u8 [%rd_idx], %r_v0;\n"
                        f"  not.pred %p_t1, %p_pair; and.pred %p_t1, %p_t1, %p_c1; @%p_t1 shr.u32 %r_v0, %r_v0, 8; @%p_t1 st.global.u8 [%rd_idx+1], %r_v0;"
                    )
                else:
                    ep_lines.append(
                        f"  add.u64 %rd_idx, %rd_out, %rd_idx;\n"
                        f"  call (%r_val), _sw_f32_to_e4m3, ({r0}); st.global.u8 [%rd_idx], %r_val;\n"
                        f"  @%p_c1 call (%r_val), _sw_f32_to_e4m3, ({r1}); @%p_c1 st.global.u8 [%rd_idx+1], %r_val;"
                    )
                ep_lines.append(f"L_FER_{n}_{m}_{ri}:")
        ep_lines.append(f"L_FEN_{n}:")

    sw_fn = _emit_sw_ofp8_funcs() if (arch == "sm_80" and (is_fp8_in or out_dt == "e4m3")) else ""
    v_el_col = 16 if native_fp8 else 8
    ptx = f"""{hdr}{sw_fn}
.visible .entry {name}(
  .param .u64 p_x, .param .u64 p_w, .param .u64 p_offsets,
  .param .u64 p_bias, .param .u64 p_alpha, .param .u64 p_out,
  .param .s64 p_G, .param .s64 p_total_M, .param .s64 p_K, .param .s64 p_N,
  .param .f32 p_ab_scale, .param .f32 p_out_inv_scale,
  .param .s32 p_epilogue, .param .s32 p_bias_f32
) {{
  .shared .align 16 .b8 smem[{n_stages * stg_sz}];
  .reg .pred %p0, %p_t0, %p_t1, %p_bias, %p_bf32, %p_ab_aln, %p_oaln;
  .reg .pred %p_rb, %p_kfull, %p_fast, %p_has_nxt, %p_c0, %p_c1, %p_pair;
  .reg .b16 %h0, %h1;
  .reg .b32 %rz, %a0_0, %a0_1, %a0_2, %a0_3, %a1_0, %a1_1, %a1_2, %a1_3, %a2_0, %a2_1, %a2_2, %a2_3, %a3_0, %a3_1, %a3_2, %a3_3, %b0, %b1, %r_v0;
  .reg .u32 %r_tid, %r_wid, %r_wm, %r_wn, %r_lane, %r_grp, %r_csub, %r_csub2, %r_sm, %r_sa, %r_sb;
  .reg .u32 %r_sa_cur, %r_sb_cur, %r_sbase, %r_nsbase, %r_stg, %r_nstg, %r_da0_off, %r_da1_off, %r_db0_off, %r_db1_off;
  .reg .u32 %r_lr, %r_lc, %r_dst, %r_val, %r_t0, %r_t1;
  .reg .s32 %rs_s, %rs_e, %rs_ep, %rs_bf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_x, %rd_w, %rd_off, %rd_bias, %rd_alpha, %rd_out;
  .reg .u64 %rd_G, %rd_totM, %rd_K, %rd_N, %rd_ntiles, %rd_g, %rd_tcur, %rd_myt, %rd_step;
  .reg .u64 %rd_m0, %rd_m1, %rd_mlen, %rd_gmt, %rd_gt, %rd_loc, %rd_mt, %rd_nt, %rd_ms, %rd_n0;
  .reg .u64 %rd_wmr, %rd_wn0, %rd_mr, %rd_col, %rd_col1, %rd_csub2, %rd_k0, %rd_knxt;
  .reg .u64 %rd_arow, %rd_acol, %rd_gr, %rd_gk, %rd_idx, %rd_t0;
  .reg .f32 %f_absc, %f_oinv, %f_ag, %fb0, %fb1, %ft0;
  .reg .f32 {", ".join(acc_regs)};

  ld.param.u64 %rd_x, [p_x]; ld.param.u64 %rd_w, [p_w]; ld.param.u64 %rd_off, [p_offsets];
  ld.param.u64 %rd_bias, [p_bias]; ld.param.u64 %rd_alpha, [p_alpha]; ld.param.u64 %rd_out, [p_out];
{_ld_nonneg_i64("%rd_G", "p_G")}{_ld_nonneg_i64("%rd_totM", "p_total_M")}{_ld_nonneg_i64("%rd_K", "p_K")}{_ld_nonneg_i64("%rd_N", "p_N")}  ld.param.f32 %f_absc, [p_ab_scale]; ld.param.f32 %f_oinv, [p_out_inv_scale];
  ld.param.s32 %rs_ep, [p_epilogue]; ld.param.s32 %rs_bf32, [p_bias_f32];

  setp.eq.u64 %p0, %rd_G, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_totM, 0; @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_N, 0; @%p0 bra L_DONE;

  mov.b32 %rz, 0;
  mov.u32 %r_tid, %tid.x; shr.u32 %r_wid, %r_tid, 5; and.b32 %r_lane, %r_tid, 31;
  // 2x4 warp grid (8 warps = 256 threads): wm in 0..1 (32 rows each), wn in 0..3 (32 cols each -> BN=128!)
  shr.u32 %r_wm, %r_wid, 2; and.b32 %r_wn, %r_wid, 3;
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  cvt.u64.u32 %rd_csub2, %r_csub2;
  setp.ne.u64 %p_bias, %rd_bias, 0; setp.ne.u32 %p_bf32, %rs_bf32, 0;

  // 16B alignment check for cp.async.cg.shared.global (both X and W base & row stride K*eb)
  mul.lo.u64 %rd_t0, %rd_K, {1 if native_fp8 else 2};
  or.b64 %rd_idx, %rd_x, %rd_w; or.b64 %rd_idx, %rd_idx, %rd_t0;
  and.b64 %rd_idx, %rd_idx, 15; setp.eq.u64 %p_ab_aln, %rd_idx, 0;

  // Precompute per-thread smem load offsets (256 threads = 64 rows x 4 chunks of 16B; 2 halves for BM=128 & BN=128)
  shr.u32 %r_lr, %r_tid, 2; cvt.u64.u32 %rd_arow, %r_lr;
  and.b32 %r_lc, %r_tid, 3; mul.lo.u32 %r_t0, %r_lc, {v_el_col}; cvt.u64.u32 %rd_acol, %r_t0;
  shl.b32 %r_t1, %r_lc, 4; // byte col offset = col16 * 16
  mad.lo.u32 %r_da0_off, %r_lr, {sm_str}, %r_t1;
  add.u32 %r_da1_off, %r_da0_off, {64 * sm_str};
  add.u32 %r_db0_off, %r_da0_off, {a_sz};
  add.u32 %r_db1_off, %r_db0_off, {64 * sm_str};

  mov.u32 %r_sm, smem;
  mul.lo.u32 %r_t0, %r_wm, 64; add.u32 %r_t0, %r_t0, %r_grp; shl.b32 %r_t1, %r_csub, 2;
  mad.lo.u32 %r_sa, %r_t0, {sm_str}, %r_t1; add.u32 %r_sa, %r_sa, %r_sm;
  mul.lo.u32 %r_t0, %r_wn, 32; add.u32 %r_t0, %r_t0, %r_grp;
  mad.lo.u32 %r_sb, %r_t0, {sm_str}, %r_t1; add.u32 %r_sb, %r_sb, %r_sm; add.u32 %r_sb, %r_sb, {a_sz};

  add.u64 %rd_ntiles, %rd_N, 127; shr.u64 %rd_ntiles, %rd_ntiles, 7;
  mov.u64 %rd_g, 0; mov.u64 %rd_tcur, 0;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_myt, %r_t0;
  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;

L_GRP:
  setp.ge.u64 %p0, %rd_g, %rd_G; @%p0 bra L_DONE;
  shl.b64 %rd_t0, %rd_g, 2; add.u64 %rd_idx, %rd_off, %rd_t0;
  ld.global.s32 %rs_s, [%rd_idx]; ld.global.s32 %rs_e, [%rd_idx+4];
  max.s32 %rs_s, %rs_s, 0; max.s32 %rs_e, %rs_e, %rs_s;
  cvt.u64.s32 %rd_m0, %rs_s; cvt.u64.s32 %rd_m1, %rs_e;
  min.u64 %rd_m0, %rd_m0, %rd_totM; min.u64 %rd_m1, %rd_m1, %rd_totM;
  sub.u64 %rd_mlen, %rd_m1, %rd_m0;
  add.u64 %rd_gmt, %rd_mlen, 127; shr.u64 %rd_gmt, %rd_gmt, 7;
  mul.lo.u64 %rd_gt, %rd_gmt, %rd_ntiles;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;

L_TILE:
  setp.ge.u64 %p0, %rd_myt, %rd_t0; @%p0 bra L_NEXT_GRP;
  // L2-locality-preserving N-outer / M-inner tile mapping: concurrent SMs share W[g, nt] in L2!
  sub.u64 %rd_loc, %rd_myt, %rd_tcur;
  div.u64 %rd_nt, %rd_loc, %rd_gmt; rem.u64 %rd_mt, %rd_loc, %rd_gmt;
  shl.b64 %rd_ms, %rd_mt, 7; add.u64 %rd_ms, %rd_m0, %rd_ms;
  shl.b64 %rd_n0, %rd_nt, 7;

  mul.lo.u32 %r_t0, %r_wm, 64; add.u32 %r_t0, %r_t0, %r_grp; cvt.u64.u32 %rd_idx, %r_t0;
  add.u64 %rd_wmr, %rd_ms, %rd_idx;
  mul.lo.u32 %r_t0, %r_wn, 32; cvt.u64.u32 %rd_idx, %r_t0;
  add.u64 %rd_wn0, %rd_n0, %rd_idx;

{chr(10).join(f"  mov.f32 {r}, 0f00000000;" for r in acc_regs)}

{k_loop_str}

L_TILE_EP:
{chr(10).join(ep_lines)}
  add.u64 %rd_myt, %rd_myt, %rd_step;
  add.u64 %rd_t0, %rd_tcur, %rd_gt;
  bra L_TILE;

L_NEXT_GRP:
  add.u64 %rd_tcur, %rd_tcur, %rd_gt;
  add.u64 %rd_g, %rd_g, 1;
  bra L_GRP;

L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# Section 4: Zero-Python C11 Driver Runtime Generator (ext/ml/rt_cuda_sm90a_wgmma.h)
# ---------------------------------------------------------------------------


def _strip_ptx_bundle(ptx: str) -> str:
    out = []
    skip_fn = False
    for ln in ptx.splitlines():
        s = ln.strip()
        if (s.startswith(".version ") or s.startswith(".target ") or
                s.startswith(".address_size ") or s.startswith(".extern .shared ")):
            continue
        if s.startswith(".func (") and ("_sw_e4m3_to_f32" in s or "_sw_f32_to_e4m3" in s):
            skip_fn = True
            continue
        if skip_fn:
            if s == "}":
                skip_fn = False
            continue
        out.append(ln)
    return "\n".join(out)


def _c_str_arr(sym: str, text: str) -> str:
    lines = [f"static const char {sym}[] ="]
    for ln in text.splitlines():
        esc = ln.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'    "{esc}\\n"')
    lines[-1] += ";"
    return "\n".join(lines)


def generate_rt_cuda_sm90a_wgmma_h() -> str:
    """Generates self-contained zero-Python C11 header ext/ml/rt_cuda_sm90a_wgmma.h.

    - Strictly gates sm_90a WGMMA+TMA to cc == 9.0 (Hopper H100/H200).
    - Automatically routes Ada (8.9) and Blackwell (10.0) to sm_89 native FP8 kernels.
    - Automatically routes Ampere (8.0) to sm_80 BF16 / bit-exact SW FP8 kernels.
    - Dynamically resolves cuTensorMapEncodeTiled & cuFuncSetAttribute via dlopen/dlsym
      so the header compiles cleanly under plain gcc/clang -std=c11 with zero <cuda.h> dependency.
    """
    sm90a_parts: List[str] = []
    sm89_parts: List[str] = []
    sm80_parts: List[str] = []

    # P1: Jagged Attention (D in {64, 128, 192, 256} x {bf16->bf16, e4m3->bf16, e4m3->e4m3})
    for dt, odt in [("bf16", "bf16"), ("e4m3", "bf16"), ("e4m3", "e4m3")]:
        for d in ATTN_HEAD_DIMS:
            _, p90 = emit_sm90a_jagged_attn_fwd_ptx(dt, d, odt)
            sm90a_parts.append(_strip_ptx_bundle(p90))
            _, p89 = emit_fallback_jagged_attn_fwd_ptx(dt, d, "sm_89", odt)
            sm89_parts.append(_strip_ptx_bundle(p89))
            _, p80 = emit_fallback_jagged_attn_fwd_ptx(dt, d, "sm_80", odt)
            sm80_parts.append(_strip_ptx_bundle(p80))

    # P1.5: Persistent Grouped GEMM ({bf16->bf16, bf16->f32, e4m3->bf16, e4m3->f32, e4m3->e4m3})
    for dt, odt in [("bf16", "bf16"), ("bf16", "f32"), ("e4m3", "bf16"), ("e4m3", "f32"), ("e4m3", "e4m3")]:
        _, g90 = emit_sm90a_persistent_grouped_gemm_ptx(dt, odt)
        sm90a_parts.append(_strip_ptx_bundle(g90))
        _, g89 = emit_fb_persistent_grouped_gemm_ptx(dt, "sm_89", odt)
        sm89_parts.append(_strip_ptx_bundle(g89))
        _, g80 = emit_fb_persistent_grouped_gemm_ptx(dt, "sm_80", odt)
        sm80_parts.append(_strip_ptx_bundle(g80))

    dyn_decl = ".extern .shared .align 1024 .b8 dyn_smem[];\n"
    ptx_sm90a = PTX_HEADER_SM90A + dyn_decl + "\n".join(sm90a_parts) + "\n"
    ptx_sm89 = PTX_HEADER_SM89 + dyn_decl + "\n".join(sm89_parts) + "\n"
    ptx_sm80 = PTX_HEADER_SM80 + _emit_sw_ofp8_funcs() + dyn_decl + "\n".join(sm80_parts) + "\n"

    arr90 = _c_str_arr("RT_CUDA_SM90A_WGMMA_PTX", ptx_sm90a)
    arr89 = _c_str_arr("RT_CUDA_SM89_WGMMA_FB_PTX", ptx_sm89)
    arr80 = _c_str_arr("RT_CUDA_SM80_WGMMA_FB_PTX", ptx_sm80)

    return f"""/* AUTO-GENERATED by tools/py/alien_torch_backend/ptx_sm90a_wgmma.py -- DO NOT EDIT BY HAND.
 *
 * Self-contained zero-Python C11 CUDA Driver runtime for:
 *   - P1: Hopper sm_90a WGMMA + 3D-TMA Fused Jagged Attention (D in {{64, 128, 192, 256}},
 *         BF16 & FP8 E4M3, Softmax & HSTU SiLU, GQA, Cross-Attn)
 *   - P1.5: Hopper sm_90a Persistent Grouped FP8/BF16 WGMMA + 2D/3D-TMA GEMM
 *           (MoE Routed Experts & Jagged-Dense BMM, dynamic offsets, fused bias & relu/silu/gelu)
 *   - Strict architecture gating:
 *       * cc == 9.0 (Hopper): loads sm_90a WGMMA+TMA (falls back cleanly if pointer misaligned)
 *       * cc == 8.9 or cc >= 10.0 (Ada / Blackwell): loads sm_89 native FP8 m16n8k32 fallback
 *       * cc == 8.0 (Ampere): loads sm_80 BF16 / bit-exact SW OFP8 fallback
 *   - 0 spills / 0 stack across sm_80, sm_89, and sm_90a; 100% CUDA-Graph-capturable.
 */
#ifndef ALIEN_ML_RT_CUDA_SM90A_WGMMA_H
#define ALIEN_ML_RT_CUDA_SM90A_WGMMA_H

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#include <dlfcn.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef RT_SM90_CUDA_EINVAL
#define RT_SM90_CUDA_EINVAL ((CUresult)1)
#endif

/* Exact CUDA 12.x CUtensorMap ABI (128 bytes, 64B-aligned) verified against cuda.h. */
typedef struct __attribute__((aligned(64))) {{
    uint64_t opaque[16];
}} RtCuTensorMap;

enum {{
    RT_TMAP_DT_UINT8    = 0,
    RT_TMAP_DT_BFLOAT16 = 9,
    RT_TMAP_INTERLEAVE_NONE = 0,
    RT_TMAP_SWIZZLE_NONE = 0,
    RT_TMAP_SWIZZLE_64B  = 2,
    RT_TMAP_SWIZZLE_128B = 3,
    RT_TMAP_L2_128B      = 2,
    RT_TMAP_OOB_NONE     = 0,
    RT_CU_FUNC_ATTR_MAX_DYN_SMEM = 8,
    RT_CU_DEV_ATTR_MULTIPROC_COUNT = 16
}};

typedef CUresult (*RtCuTensorMapEncodeTiledFn)(
    void *tensorMap, int tensorDataType, uint32_t tensorRank, void *globalAddress,
    const uint64_t *globalDim, const uint64_t *globalStrides, const uint32_t *boxDim,
    const uint32_t *elementStrides, int interleave, int swizzle, int l2Promotion, int oobFill
);
typedef CUresult (*RtCuFuncSetAttributeFn)(CUfunction hfunc, int attrib, int value);

typedef enum {{
    RT_SM90_DT_BF16 = 0,
    RT_SM90_DT_E4M3 = 1,
    RT_SM90_DT_F32  = 2
}} RtSm90Dtype;

typedef enum {{
    RT_SM90_ATTN_SOFTMAX_FULL   = 0,
    RT_SM90_ATTN_SOFTMAX_CAUSAL = 1,
    RT_SM90_ATTN_HSTU_FULL      = 2,
    RT_SM90_ATTN_HSTU_CAUSAL    = 3
}} RtSm90AttnMode;

typedef enum {{
    RT_SM90_EP_NONE = 0,
    RT_SM90_EP_RELU = 1,
    RT_SM90_EP_SILU = 2,
    RT_SM90_EP_GELU = 3
}} RtSm90Epilogue;

typedef struct {{
    CUmodule mod_sm90a;
    CUmodule mod_fb; /* sm_89 on cc>=8.9, sm_80 on cc==8.0 */
    void *cu_lib;    /* owned dlopen handle released on free */
    RtCuTensorMapEncodeTiledFn fn_tmap_encode;
    RtCuFuncSetAttributeFn fn_set_attr;
    int cc_major;
    int cc_minor;
    int num_sms;
    bool has_sm90a;
    bool has_sm89;
    bool initialized;
    /* Attn fwd: [0=bf16->bf16, 1=e4m3->bf16, 2=e4m3->e4m3][0=64, 1=128, 2=192, 3=256] */
    CUfunction fn_attn_90a[3][4];
    CUfunction fn_attn_fb[3][4];
    /* Grouped GEMM: [0=bf16->bf16, 1=bf16->f32, 2=e4m3->bf16, 3=e4m3->f32, 4=e4m3->e4m3] */
    CUfunction fn_ggemm_90a[5];
    CUfunction fn_ggemm_fb[5];
}} RtSm90WgmmaState;

{arr90}

{arr89}

{arr80}

static inline int rt_sm90_dim_idx(int head_dim) {{
    switch (head_dim) {{
        case 64:  return 0;
        case 128: return 1;
        case 192: return 2;
        case 256: return 3;
        default:  return -1;
    }}
}}

static inline int rt_sm90_attn_smem(bool is_fp8, int head_dim) {{
    if (head_dim == 128) return is_fp8 ? 148480 : 230400;
    int n_slabs = head_dim / 64;
    int slab_b = is_fp8 ? 4096 : 8192;
    return (is_fp8 ? (4 * n_slabs + 1) * slab_b : 4 * n_slabs * slab_b) + 1024;
}}

static inline int rt_sm90_ggemm_smem(void) {{
    return 148480;
}}

static inline int rt_fb_attn_smem(bool native_fp8, int head_dim) {{
    int q_b = native_fp8 ? 64 * (head_dim + 16) : 64 * (head_dim + 8) * 2;
    int k_b = native_fp8 ? 32 * (head_dim + 16) : 32 * (head_dim + 8) * 2;
    int v_b = native_fp8 ? head_dim * 48 : head_dim * 80;
    int kv = (k_b > v_b) ? k_b : v_b;
    return ((q_b + kv + 127) / 128) * 128;
}}

static inline void rt_cuda_sm90a_wgmma_free(RtState *st, RtSm90WgmmaState *ws) {{
    if (!ws) return;
    if (st && st->cu.cuModuleUnload) {{
        if (ws->mod_sm90a) st->cu.cuModuleUnload(ws->mod_sm90a);
        if (ws->mod_fb) st->cu.cuModuleUnload(ws->mod_fb);
    }}
    if (ws->cu_lib) dlclose(ws->cu_lib);
    memset(ws, 0, sizeof(*ws));
}}

/* Initialize once BEFORE CGRAPH_BEGIN. */
static inline bool rt_cuda_sm90a_wgmma_init(RtState *st, RtSm90WgmmaState *ws, char *errbuf, size_t errsz) {{
    if (!st || !ws || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: CUDA driver not initialized");
        return false;
    }}
    if (st->cu.is_capturing) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: call init before CGRAPH_BEGIN");
        return false;
    }}
    memset(ws, 0, sizeof(*ws));
    int maj = 8, min_cc = 0, sms = 108;
    if (st->cu.cuDeviceGetAttribute) {{
        (void)st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&sms, RT_CU_DEV_ATTR_MULTIPROC_COUNT, st->cu.dev);
    }}
    ws->cc_major = maj;
    ws->cc_minor = min_cc;
    ws->num_sms = (sms > 0) ? sms : 108;
    ws->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);
    /* Strictly gate Hopper sm_90a WGMMA+TMA to cc == 9.0 (NOT Blackwell sm_100!).
     * Enabled by default on certified cc == 9.0 Hopper silicon; set ALIEN_ML_ENABLE_SM90A_WGMMA=0
     * to force the verified sm_89 fallback. */
    const char *en90 = getenv("ALIEN_ML_ENABLE_SM90A_WGMMA");
    bool dis90 = (en90 && en90[0] == '0' && en90[1] == '\\0');
    ws->has_sm90a = (maj == 9 && min_cc == 0 && !dis90);

    void *dl_h = st->cu.dl_handle;
    if (!dl_h) {{
        ws->cu_lib = dlopen("libcuda.so.1", RTLD_LAZY);
        dl_h = ws->cu_lib;
    }}
    if (dl_h) {{
        void *s_tmap = dlsym(dl_h, "cuTensorMapEncodeTiled");
        if (s_tmap) memcpy(&ws->fn_tmap_encode, &s_tmap, sizeof(ws->fn_tmap_encode));
        void *s_attr = dlsym(dl_h, "cuFuncSetAttribute");
        if (s_attr) memcpy(&ws->fn_set_attr, &s_attr, sizeof(ws->fn_set_attr));
    }}
    if (!ws->fn_set_attr && st->cu.cuFuncSetAttribute) {{
        ws->fn_set_attr = st->cu.cuFuncSetAttribute;
    }}
    if (!ws->fn_tmap_encode) ws->has_sm90a = false;

    const char *fb_ptx = ws->has_sm89 ? RT_CUDA_SM89_WGMMA_FB_PTX : RT_CUDA_SM80_WGMMA_FB_PTX;
    const char *fb_s = ws->has_sm89 ? "sm_89" : "sm_80";
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod_fb, fb_ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: fallback module load failed (%d)", (int)r);
        rt_cuda_sm90a_wgmma_free(st, ws);
        return false;
    }}
    if (ws->has_sm90a) {{
        r = st->cu.cuModuleLoadDataEx(&ws->mod_sm90a, RT_CUDA_SM90A_WGMMA_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {{
            ws->mod_sm90a = NULL;
            ws->has_sm90a = false;
        }}
    }}

    static const char *adts[3] = {{"bf16_bf16", "e4m3_bf16", "e4m3_e4m3"}};
    static const int dims[4] = {{64, 128, 192, 256}};
    static const char *gdts[5] = {{"bf16_bf16", "bf16_f32", "e4m3_bf16", "e4m3_f32", "e4m3_e4m3"}};
    bool ok = true;
    char kname[128];

    for (int t = 0; t < 3; ++t) {{
        for (int di = 0; di < 4; ++di) {{
            snprintf(kname, sizeof(kname), "alien_fb_jag_attn_fwd_%s_d%d_%s", adts[t], dims[di], fb_s);
            ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_attn_fb[t][di], ws->mod_fb, kname) == CUDA_SUCCESS);
            int fb_sm = rt_fb_attn_smem(ws->has_sm89 && t > 0, dims[di]);
            if (ok && fb_sm > 49152) {{
                ok = (ws->fn_set_attr != NULL) &&
                     (ws->fn_set_attr(ws->fn_attn_fb[t][di], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, fb_sm) == CUDA_SUCCESS);
            }}
            if (ws->has_sm90a) {{
                snprintf(kname, sizeof(kname), "alien_sm90a_jag_attn_fwd_%s_d%d", adts[t], dims[di]);
                ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_attn_90a[t][di], ws->mod_sm90a, kname) == CUDA_SUCCESS);
                int s90 = rt_sm90_attn_smem(t > 0, dims[di]);
                if (ok && s90 > 49152) {{
                    ok = (ws->fn_set_attr != NULL) &&
                         (ws->fn_set_attr(ws->fn_attn_90a[t][di], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, s90) == CUDA_SUCCESS);
                }}
            }}
        }}
    }}
    for (int t = 0; t < 5; ++t) {{
        snprintf(kname, sizeof(kname), "alien_fb_grouped_gemm_%s_%s", gdts[t], fb_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_ggemm_fb[t], ws->mod_fb, kname) == CUDA_SUCCESS);
        if (ws->has_sm90a) {{
            snprintf(kname, sizeof(kname), "alien_sm90a_grouped_gemm_%s", gdts[t]);
            ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_ggemm_90a[t], ws->mod_sm90a, kname) == CUDA_SUCCESS);
            int g90_sm = rt_sm90_ggemm_smem();
            if (ok && g90_sm > 49152) {{
                ok = (ws->fn_set_attr != NULL) &&
                     (ws->fn_set_attr(ws->fn_ggemm_90a[t], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, g90_sm) == CUDA_SUCCESS);
            }}
        }}
    }}
    if (!ok) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: missing kernel symbol");
        rt_cuda_sm90a_wgmma_free(st, ws);
        return false;
    }}
    ws->initialized = true;
    return true;
}}

/* P1: Fused Jagged Attention Forward (D in {{64, 128, 192, 256}}).
 * Automatically runs Hopper sm_90a WGMMA+3D-TMA on cc==9.0 (when 16B-aligned),
 * sm_89 native FP8 on Ada/Blackwell, and sm_80 fallback on Ampere. */
static inline CUresult rt_cuda_sm90a_jagged_attn_fwd(
    RtState *st, const RtSm90WgmmaState *ws, RtSm90Dtype in_dt, RtSm90Dtype out_dt, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr out, CUdeviceptr lse_f32_or_zero,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, RtSm90AttnMode mode
) {{
    int di = rt_sm90_dim_idx(head_dim);
    if (!st || !ws || !ws->initialized || di < 0 || !q || !k || !v || !cu_q || !cu_k || !out ||
        H <= 0 || H_kv <= 0 || (H % H_kv) != 0 || B < 0 || total_q < 0 || total_k < 0 || max_q < 0 ||
        !isfinite(eff_scale) || !isfinite(out_scale) || (unsigned)mode > 3u)
        return RT_SM90_CUDA_EINVAL;
    if ((((uint64_t)cu_q | (uint64_t)cu_k | (uint64_t)lse_f32_or_zero) & 3ULL) != 0ULL)
        return RT_SM90_CUDA_EINVAL;
    if (in_dt == RT_SM90_DT_BF16 && ((((uint64_t)q | (uint64_t)k | (uint64_t)v) & 1ULL) != 0ULL))
        return RT_SM90_CUDA_EINVAL;
    if (out_dt == RT_SM90_DT_BF16 && (((uint64_t)out) & 1ULL) != 0ULL)
        return RT_SM90_CUDA_EINVAL;
    int ti = -1;
    if (in_dt == RT_SM90_DT_BF16 && out_dt == RT_SM90_DT_BF16) ti = 0;
    else if (in_dt == RT_SM90_DT_E4M3 && out_dt == RT_SM90_DT_BF16) ti = 1;
    else if (in_dt == RT_SM90_DT_E4M3 && out_dt == RT_SM90_DT_E4M3) ti = 2;
    if (ti < 0) return RT_SM90_CUDA_EINVAL;
    if (B == 0 || total_q == 0 || max_q == 0) return CUDA_SUCCESS;

    int64_t qt = (max_q / 64) + ((max_q % 64) != 0);
    if (H > 0x7FFFFFFFLL / B || qt > 65535LL) return RT_SM90_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;

    /* Try Hopper sm_90a WGMMA + 3D-TMA fast path when cc==9.0 and Q/K/V are 16B-aligned. */
    bool is_fp8 = (in_dt == RT_SM90_DT_E4M3);
    bool d128_ws = (head_dim == 128);
    int64_t qt128 = (max_q / 128) + ((max_q % 128) != 0);
    int64_t g_gqa = H / H_kv;
    bool d128_grid_ok = (!d128_ws) ||
                        (B <= 65535LL / H_kv && qt128 <= 0x7FFFFFFFLL / g_gqa);
    if (ws->has_sm90a && d128_grid_ok && total_k > 0 && (((uint64_t)q | (uint64_t)k | (uint64_t)v) & 15ULL) == 0ULL &&
        total_q <= 0x7FFFFFFFLL && total_k <= 0x7FFFFFFFLL) {{
        int tdt = is_fp8 ? RT_TMAP_DT_UINT8 : RT_TMAP_DT_BFLOAT16;
        uint64_t eb = is_fp8 ? 1ULL : 2ULL;
        int swz_qk = is_fp8 ? RT_TMAP_SWIZZLE_64B : RT_TMAP_SWIZZLE_128B;
        int swz_v = is_fp8 ? RT_TMAP_SWIZZLE_NONE : RT_TMAP_SWIZZLE_128B;
        uint64_t gdim_q[3] = {{ (uint64_t)head_dim, (uint64_t)H, (uint64_t)total_q }};
        uint64_t gstr_q[2] = {{ (uint64_t)head_dim * eb, (uint64_t)head_dim * (uint64_t)H * eb }};
        uint64_t gdim_k[3] = {{ (uint64_t)head_dim, (uint64_t)H_kv, (uint64_t)total_k }};
        uint64_t gstr_k[2] = {{ (uint64_t)head_dim * eb, (uint64_t)head_dim * (uint64_t)H_kv * eb }};
        uint32_t box_q[3] = {{ 64u, 1u, 64u }};
        uint32_t box_kv[3] = {{ 64u, 1u, d128_ws ? 128u : 64u }};
        uint32_t estr[3] = {{ 1u, 1u, 1u }};
        RtCuTensorMap tmq, tmk, tmv;
        if (ws->fn_tmap_encode(&tmq, tdt, 3u, (void *)(uintptr_t)q, gdim_q, gstr_q, box_q, estr,
                               RT_TMAP_INTERLEAVE_NONE, swz_qk, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
            ws->fn_tmap_encode(&tmk, tdt, 3u, (void *)(uintptr_t)k, gdim_k, gstr_k, box_kv, estr,
                               RT_TMAP_INTERLEAVE_NONE, swz_qk, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
            ws->fn_tmap_encode(&tmv, tdt, 3u, (void *)(uintptr_t)v, gdim_k, gstr_k, box_kv, estr,
                               RT_TMAP_INTERLEAVE_NONE, swz_v, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS) {{
            unsigned int smem = (unsigned int)rt_sm90_attn_smem(is_fp8, head_dim);
            unsigned int gx = d128_ws ? (unsigned int)(g_gqa * qt128) : (unsigned int)(B * H);
            unsigned int gy = d128_ws ? (unsigned int)(B * H_kv) : (unsigned int)qt;
            unsigned int bx = d128_ws ? 384u : 128u;
            void *args[] = {{
                &tmq, &tmk, &tmv, &cu_q, &cu_k, &out, &lse_f32_or_zero,
                &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
            }};
            return st->cu.cuLaunchKernel(ws->fn_attn_90a[ti][di], gx, gy, 1u,
                                         bx, 1u, 1u, smem, st->cu.stream, args, NULL);
        }}
    }}

    /* Fallback: sm_89 (Ada/Blackwell) or sm_80 (Ampere). */
    unsigned int fb_sm = (unsigned int)rt_fb_attn_smem(ws->has_sm89 && is_fp8, head_dim);
    unsigned int fb_bx = (head_dim == 256) ? 256u : 128u;
    void *args[] = {{
        &q, &k, &v, &cu_q, &cu_k, &out, &lse_f32_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    }};
    return st->cu.cuLaunchKernel(ws->fn_attn_fb[ti][di], (unsigned int)(B * H), (unsigned int)qt, 1u,
                                 fb_bx, 1u, 1u, fb_sm, st->cu.stream, args, NULL);
}}

/* Uniform dense BSHD Hopper sm_90a FA3 fast path (D=128 BF16, zero cu_q/cu_k buffer needed;
 * writes lse[(b*H+h)*Sq+ql] and optional training norm[2*row] = [m_natural, inv_l]). */
static inline CUresult rt_cuda_sm90a_dense_bshd_attn_fwd(
    RtState *st, const RtSm90WgmmaState *ws,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, int causal
) {{
    if (!st || !ws || !ws->initialized || !ws->has_sm90a || !q || !k || !v || !out ||
        B <= 0 || Sq <= 0 || Sk <= 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 ||
        !isfinite(eff_scale) ||
        (((uint64_t)q | (uint64_t)k | (uint64_t)v) & 15ULL) != 0ULL ||
        (((uint64_t)out) & 1ULL) != 0ULL ||
        (((uint64_t)lse_or_zero) & 3ULL) != 0ULL ||
        (((uint64_t)norm_or_zero) & 7ULL) != 0ULL)
        return RT_SM90_CUDA_EINVAL;
    if (Sq > 0x7FFFFFFFLL / B || Sk > 0x7FFFFFFFLL / B ||
        B > 65535LL / H_kv || H > 0x7FFFFFFFLL / B)
        return RT_SM90_CUDA_EINVAL;
    int64_t total_q = B * Sq, total_k = B * Sk;
    int64_t qt128 = (Sq + 127) / 128;
    int64_t g_gqa = H / H_kv;
    int64_t bh = B * H;
    if (qt128 > 0x7FFFFFFFLL / g_gqa || qt128 > 0x7FFFFFFFLL / bh)
        return RT_SM90_CUDA_EINVAL;
    uint64_t gdim_q[3] = {{ 128ULL, (uint64_t)H, (uint64_t)total_q }};
    uint64_t gstr_q[2] = {{ 256ULL, 256ULL * (uint64_t)H }};
    uint64_t gdim_k[3] = {{ 128ULL, (uint64_t)H_kv, (uint64_t)total_k }};
    uint64_t gstr_k[2] = {{ 256ULL, 256ULL * (uint64_t)H_kv }};
    uint32_t box_q[3] = {{ 64u, 1u, 64u }};
    uint32_t box_kv[3] = {{ 64u, 1u, 128u }};
    uint32_t estr[3] = {{ 1u, 1u, 1u }};
    RtCuTensorMap tmq, tmk, tmv;
    if (ws->fn_tmap_encode(&tmq, RT_TMAP_DT_BFLOAT16, 3u, (void *)(uintptr_t)q, gdim_q, gstr_q, box_q, estr,
                           RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) != CUDA_SUCCESS ||
        ws->fn_tmap_encode(&tmk, RT_TMAP_DT_BFLOAT16, 3u, (void *)(uintptr_t)k, gdim_k, gstr_k, box_kv, estr,
                           RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) != CUDA_SUCCESS ||
        ws->fn_tmap_encode(&tmv, RT_TMAP_DT_BFLOAT16, 3u, (void *)(uintptr_t)v, gdim_k, gstr_k, box_kv, estr,
                           RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) != CUDA_SUCCESS)
        return RT_SM90_CUDA_EINVAL;
    CUdeviceptr zero_cuq = 0;
    float out_scale = 1.0f;
    int32_t m_i32 = causal ? 1 : 0;
    unsigned int smem = (unsigned int)rt_sm90_attn_smem(false, 128);
    int64_t nwork = bh * qt128;
    int64_t sms = (ws->num_sms > 0) ? (int64_t)ws->num_sms : 132LL;
    unsigned int gx_pers = (unsigned int)((nwork < sms) ? nwork : sms);
    void *args[] = {{
        &tmq, &tmk, &tmv, &zero_cuq, &norm_or_zero, &out, &lse_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    }};
    return st->cu.cuLaunchKernel(ws->fn_attn_90a[0][1], gx_pers, 1u, 1u,
                                 384u, 1u, 1u, smem, st->cu.stream, args, NULL);
}}

/* P1.5: Persistent Grouped FP8/BF16 GEMM (MoE Routed Experts & Jagged-Dense BMM).
 *   X[total_M, K] @ W[G, N, K]^T -> O[total_M, N] grouped by dynamic GPU offsets[0..G]. */
static inline CUresult rt_cuda_sm90a_grouped_gemm(
    RtState *st, const RtSm90WgmmaState *ws, RtSm90Dtype in_dt, RtSm90Dtype out_dt, bool bias_is_f32,
    CUdeviceptr x, CUdeviceptr w_gnk, CUdeviceptr offsets_i32,
    CUdeviceptr bias_or_zero, CUdeviceptr alpha_f32_or_zero, CUdeviceptr out,
    int64_t G, int64_t total_M, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale, RtSm90Epilogue epilogue
) {{
    if (!st || !ws || !ws->initialized || !x || !w_gnk || !offsets_i32 || !out ||
        G < 0 || total_M < 0 || K < 0 || N < 0 || !isfinite(ab_scale) || !isfinite(out_inv_scale) ||
        (unsigned)epilogue > 3u)
        return RT_SM90_CUDA_EINVAL;
    if (in_dt == RT_SM90_DT_BF16 && ((((uint64_t)x | (uint64_t)w_gnk) & 1ULL) != 0ULL))
        return RT_SM90_CUDA_EINVAL;
    if ((((uint64_t)offsets_i32 | (uint64_t)alpha_f32_or_zero) & 3ULL) != 0ULL)
        return RT_SM90_CUDA_EINVAL;
    if (bias_is_f32 && (((uint64_t)bias_or_zero) & 3ULL) != 0ULL) return RT_SM90_CUDA_EINVAL;
    if (!bias_is_f32 && (((uint64_t)bias_or_zero) & 1ULL) != 0ULL) return RT_SM90_CUDA_EINVAL;
    if (out_dt == RT_SM90_DT_F32 && (((uint64_t)out) & 3ULL) != 0ULL) return RT_SM90_CUDA_EINVAL;
    if (out_dt == RT_SM90_DT_BF16 && (((uint64_t)out) & 1ULL) != 0ULL) return RT_SM90_CUDA_EINVAL;

    int ti = -1;
    if (in_dt == RT_SM90_DT_BF16 && out_dt == RT_SM90_DT_BF16) ti = 0;
    else if (in_dt == RT_SM90_DT_BF16 && out_dt == RT_SM90_DT_F32) ti = 1;
    else if (in_dt == RT_SM90_DT_E4M3 && out_dt == RT_SM90_DT_BF16) ti = 2;
    else if (in_dt == RT_SM90_DT_E4M3 && out_dt == RT_SM90_DT_F32) ti = 3;
    else if (in_dt == RT_SM90_DT_E4M3 && out_dt == RT_SM90_DT_E4M3) ti = 4;
    if (ti < 0) return RT_SM90_CUDA_EINVAL;
    if (G == 0 || total_M == 0 || N == 0) return CUDA_SUCCESS;

    int32_t ep_i32 = (int32_t)epilogue;
    int32_t bf_i32 = bias_is_f32 ? 1 : 0;
    unsigned int sms = (unsigned int)((ws->num_sms > 0) ? ws->num_sms : 108);
    bool is_fp8 = (in_dt == RT_SM90_DT_E4M3);
    uint64_t eb = is_fp8 ? 1ULL : 2ULL;

    /* Try Hopper sm_90a 3-WG Warp-Specialized WGMMA m64n256 + 2D/3D-TMA fast path when cc==9.0 and 16B-aligned. */
    if (ws->has_sm90a && K > 0 && K <= 0x7FFFFFFFLL && (((uint64_t)x | (uint64_t)w_gnk) & 15ULL) == 0ULL &&
        (((uint64_t)K * eb) & 15ULL) == 0ULL && total_M <= 0x7FFFFFFFLL && N <= 0x7FFFFFFFLL && G <= 0x7FFFFFFFLL &&
        ((uint64_t)K <= ((1ULL << 40) - 1ULL) / ((uint64_t)N * eb))) {{
        int tdt = is_fp8 ? RT_TMAP_DT_UINT8 : RT_TMAP_DT_BFLOAT16;
        uint32_t bk = is_fp8 ? 128u : 64u;
        uint64_t gdim_x[2] = {{ (uint64_t)K, (uint64_t)total_M }};
        uint64_t gstr_x[1] = {{ (uint64_t)K * eb }};
        uint32_t box_x[2]  = {{ bk, 128u }};
        uint32_t est_x[2]  = {{ 1u, 1u }};
        uint64_t gdim_w[3] = {{ (uint64_t)K, (uint64_t)N, (uint64_t)G }};
        uint64_t gstr_w[2] = {{ (uint64_t)K * eb, (uint64_t)K * (uint64_t)N * eb }};
        uint32_t box_w[3]  = {{ bk, 128u, 1u }};
        uint32_t est_w[3]  = {{ 1u, 1u, 1u }};
        RtCuTensorMap tmx, tmw;
        if (ws->fn_tmap_encode(&tmx, tdt, 2u, (void *)(uintptr_t)x, gdim_x, gstr_x, box_x, est_x,
                               RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
            ws->fn_tmap_encode(&tmw, tdt, 3u, (void *)(uintptr_t)w_gnk, gdim_w, gstr_w, box_w, est_w,
                               RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS) {{
            unsigned int smem = (unsigned int)rt_sm90_ggemm_smem();
            void *args[] = {{
                &tmx, &tmw, &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
                &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32
            }};
            return st->cu.cuLaunchKernel(ws->fn_ggemm_90a[ti], sms, 1u, 1u, 384u, 1u, 1u, smem, st->cu.stream, args, NULL);
        }}
    }}

    void *args[] = {{
        &x, &w_gnk, &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
        &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32
    }};
    return st->cu.cuLaunchKernel(ws->fn_ggemm_fb[ti], sms * 2u, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

#endif /* ALIEN_ML_RT_CUDA_SM90A_WGMMA_H */
"""
