#ifndef ALIEN_ML_RT_VULKAN_SPIRV_H
#define ALIEN_ML_RT_VULKAN_SPIRV_H

/* -------------------------------------------------------------------------
 * Zero-dependency SPIR-V 1.0 compute shader builder, kernel emitters and
 * structural verifier for the Alien-ML Vulkan backend (rt_vulkan_ops.c).
 *
 * Every kernel is generated programmatically as SPIR-V binary words in
 * memory (no glslang, no shaderc, no offline .spv blobs). Modules use:
 *   OpCapability Shader, OpExtension "SPV_KHR_storage_buffer_storage_class"
 *   (core in Vulkan 1.1), OpMemoryModel Logical GLSL450, one GLCompute
 *   entry point "main" with LocalSize, StorageBuffer SSBOs (set 0, binding i,
 *   Block + ArrayStride 4) and one PushConstant Block of 32-bit scalars.
 * Control flow is fully structured (OpLoopMerge / OpSelectionMerge) and uses
 * Function-storage variables instead of OpPhi. Every 32-bit index stays below
 * 2^31 because the host rejects any buffer extent above RT_SPV_MAX_ELEMS.
 *
 * Kernels (binding order / push constant words):
 *   0 add      : a, b, c          / {n}                c[i] = a[i] + b[i]
 *   1 swiglu   : gate, up, out    / {n}                out = silu(gate) * up
 *   2 rmsnorm  : x, w, y          / {rows, D, eps, has_w}
 *   3 softmax  : x, y             / {rows, D}
 *   4 rope     : x, cos, sin, y   / {rows, S, D, bwd}  NeoX half-split
 *   5 gemm     : A, B, C          / {M, N, K, trans_a, trans_b} 16x16 tiles
 *   6 gemv     : a, B, y          / {N, K, trans_b}
 *   7 q8_0_gemv: a, W(u32 words), scales, y / {N, K}  W int8 [N, K] packed LE
 *   8 embed    : table, ids(u32 words), out / {T, D, V, id_kind}
 *                out[t, d] = table[ids[t], d]; id_kind 0 u32, 1 i32, 2 i64 (lo, hi words); an id outside
 *                [0, V) never reads the table and yields a zero row (the host also rejects it first)
 *   9 q4_g32   : a, W(u32 words), scales, y / {N, K, group_size}
 *                y[n] = sum_g scales[n, g] * sum_{k in g} a[k] * (nib(W[n, k/2]) - 8), low nibble even k,
 *                W u8 [N, K/2] packed LE, scales f32 [N, K/group_size] (rt_neon_ops.h / Metal layout)
 *  10 sdpa     : Q, K, V, O / {rows, H, H_kv, gqa, Sq, Sk, Sk_cap, D, scale, causal}
 *                Q/O [B, H, Sq, D], K/V [B, H_kv, Sk_cap, D] (first Sk rows live), head h reads kv
 *                head h / gqa; bottom-right causal mask (query i sees keys [0, i + Sk - Sq + 1));
 *                no visible key -> 0, a NaN / +Inf score or only -Inf scores -> NaN (Metal parity)
 *  11 cast_f16 : x (f32), y (u32 packed 2xf16) / {n}   IEEE-754 binary16 RNE via PackHalf2x16
 *  12 cast_f32 : x (u32 packed 2xf16), y (f32) / {n}   exact IEEE-754 binary16 -> f32 via UnpackHalf2x16
 *  13 copy3d   : src, dst / {n0, n1, n2, src_off, src_s0, src_s1, dst_off, dst_s0, dst_s1}
 *                3D strided f32 copy (KV-cache append / head permute, exact rt_metal_copy_strided_f32 parity)
 *  14 q4_gemm  : A, W(u32 words), scales, C / {M, N, K, group_size}
 *                C[m, n] = sum_g scales[n, g] * sum_{k in g} A[m, k] * (nib(W[n, k/2]) - 8)
 * ------------------------------------------------------------------------- */

#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RT_SPV_MAGIC   0x07230203u
#define RT_SPV_VERSION 0x00010000u
#define RT_SPV_WG      64u
#define RT_SPV_TILE    16u
#define RT_SPV_MAX_ELEMS 0x7FFFFFFFu
#define RT_SPV_KERNEL_COUNT 15
#define RT_SPV_MAX_PC_WORDS 10u /* largest push constant block (sdpa) */

/* SPIR-V opcodes used by the emitter, verifier and reference interpreter. */
enum {
    SpvOpNop = 0, SpvOpName = 5, SpvOpMemberName = 6, SpvOpExtension = 10,
    SpvOpExtInstImport = 11, SpvOpExtInst = 12, SpvOpMemoryModel = 14,
    SpvOpEntryPoint = 15, SpvOpExecutionMode = 16, SpvOpCapability = 17,
    SpvOpTypeVoid = 19, SpvOpTypeBool = 20, SpvOpTypeInt = 21, SpvOpTypeFloat = 22,
    SpvOpTypeVector = 23, SpvOpTypeArray = 28, SpvOpTypeRuntimeArray = 29,
    SpvOpTypeStruct = 30, SpvOpTypePointer = 32, SpvOpTypeFunction = 33,
    SpvOpConstantTrue = 41, SpvOpConstantFalse = 42, SpvOpConstant = 43,
    SpvOpFunction = 54, SpvOpFunctionParameter = 55, SpvOpFunctionEnd = 56,
    SpvOpVariable = 59, SpvOpLoad = 61, SpvOpStore = 62, SpvOpAccessChain = 65,
    SpvOpDecorate = 71, SpvOpMemberDecorate = 72,
    SpvOpCompositeConstruct = 80, SpvOpCompositeExtract = 81,
    SpvOpConvertSToF = 111, SpvOpConvertUToF = 112,
    SpvOpFNegate = 127, SpvOpIAdd = 128, SpvOpFAdd = 129, SpvOpISub = 130,
    SpvOpFSub = 131, SpvOpIMul = 132, SpvOpFMul = 133, SpvOpUDiv = 134,
    SpvOpFDiv = 136, SpvOpUMod = 137, SpvOpIsNan = 156, SpvOpIsInf = 157,
    SpvOpLogicalOr = 166, SpvOpLogicalAnd = 167, SpvOpLogicalNot = 168,
    SpvOpSelect = 169, SpvOpIEqual = 170, SpvOpINotEqual = 171,
    SpvOpUGreaterThanEqual = 174, SpvOpULessThan = 176,
    SpvOpFOrdEqual = 180, SpvOpFOrdLessThan = 184, SpvOpFOrdGreaterThan = 186,
    SpvOpShiftRightLogical = 194, SpvOpShiftRightArithmetic = 195,
    SpvOpShiftLeftLogical = 196, SpvOpBitwiseOr = 197, SpvOpBitwiseAnd = 199,
    SpvOpControlBarrier = 224, SpvOpLoopMerge = 246, SpvOpSelectionMerge = 247,
    SpvOpLabel = 248, SpvOpBranch = 249, SpvOpBranchConditional = 250,
    SpvOpReturn = 253, SpvOpUnreachable = 255
};

/* SPIR-V enumerants (storage classes, decorations, builtins, GLSL.std.450). */
enum {
    SpvSCInput = 1, SpvSCWorkgroup = 4, SpvSCFunction = 7, SpvSCPushConstant = 9,
    SpvSCStorageBuffer = 12,
    SpvDecBlock = 2, SpvDecArrayStride = 6, SpvDecBuiltIn = 11, SpvDecBinding = 33,
    SpvDecDescriptorSet = 34, SpvDecOffset = 35,
    SpvBINumWorkgroups = 24, SpvBIWorkgroupId = 26, SpvBILocalInvocationId = 27,
    SpvBIGlobalInvocationId = 28,
    SpvExecModelGLCompute = 5, SpvExecModeLocalSize = 17,
    SpvScopeWorkgroup = 2, SpvSemAcqRelWorkgroup = 0x108,
    SpvGlslFAbs = 4, SpvGlslExp = 27, SpvGlslSqrt = 31, SpvGlslInverseSqrt = 32,
    SpvGlslFMax = 40, SpvGlslFma = 50,
    SpvGlslPackHalf2x16 = 58, SpvGlslUnpackHalf2x16 = 62
};

enum {
    RT_SPV_K_ADD = 0, RT_SPV_K_SWIGLU = 1, RT_SPV_K_RMSNORM = 2, RT_SPV_K_SOFTMAX = 3,
    RT_SPV_K_ROPE = 4, RT_SPV_K_GEMM = 5, RT_SPV_K_GEMV = 6, RT_SPV_K_Q8_0_GEMV = 7,
    RT_SPV_K_EMBED = 8, RT_SPV_K_Q4_G32_GEMV = 9, RT_SPV_K_SDPA = 10,
    RT_SPV_K_CAST_F32_F16 = 11, RT_SPV_K_CAST_F16_F32 = 12,
    RT_SPV_K_COPY_STRIDED = 13, RT_SPV_K_Q4_G32_GEMM = 14
};

typedef struct {
    const char *name;
    uint32_t nbind;       /* storage buffer bindings 0 .. nbind-1 */
    uint32_t u32_binding; /* binding holding packed u32 words, or UINT32_MAX */
    uint32_t pc_words;    /* push constant block size in 32-bit words */
    uint32_t float_pc;    /* bitmask of float push constant members */
    uint32_t lx, ly;      /* workgroup size */
} RtSpvKernelInfo;

static inline const RtSpvKernelInfo *rt_spv_kernel_info(int k) {
    static const RtSpvKernelInfo tab[RT_SPV_KERNEL_COUNT] = {
        { "alien_vk_add_f32",          3, UINT32_MAX, 1, 0u, RT_SPV_WG, 1 },
        { "alien_vk_swiglu_f32",       3, UINT32_MAX, 1, 0u, RT_SPV_WG, 1 },
        { "alien_vk_rmsnorm_f32",      3, UINT32_MAX, 4, 4u, RT_SPV_WG, 1 },
        { "alien_vk_softmax_f32",      2, UINT32_MAX, 2, 0u, RT_SPV_WG, 1 },
        { "alien_vk_rope_f32",         4, UINT32_MAX, 4, 0u, RT_SPV_WG, 1 },
        { "alien_vk_gemm_f32",         3, UINT32_MAX, 5, 0u, RT_SPV_TILE, RT_SPV_TILE },
        { "alien_vk_gemv_f32",         3, UINT32_MAX, 3, 0u, RT_SPV_WG, 1 },
        { "alien_vk_q8_0_gemv",        4, 1u,         2, 0u, RT_SPV_WG, 1 },
        { "alien_vk_embed_f32",        3, 1u,         4, 0u, RT_SPV_WG, 1 },
        { "alien_vk_q4_g32_gemv",      4, 1u,         3, 0u, RT_SPV_WG, 1 },
        { "alien_vk_sdpa_f32",         4, UINT32_MAX, 10, 0x100u, RT_SPV_WG, 1 },
        { "alien_vk_cast_f32_to_f16",  2, 1u,         1, 0u, RT_SPV_WG, 1 },
        { "alien_vk_cast_f16_to_f32",  2, 0u,         1, 0u, RT_SPV_WG, 1 },
        { "alien_vk_copy_strided_f32", 2, UINT32_MAX, 9, 0u, RT_SPV_WG, 1 },
        { "alien_vk_q4_g32_gemm",      4, 1u,         4, 0u, RT_SPV_WG, 1 }
    };
    if (k < 0 || k >= RT_SPV_KERNEL_COUNT) return NULL;
    return &tab[k];
}

/* ------------------------------------------------------------------------- */
/* Builder                                                                    */
/* ------------------------------------------------------------------------- */

enum {
    RT_SPV_SEC_CAP = 0, RT_SPV_SEC_EXT, RT_SPV_SEC_IMPORT, RT_SPV_SEC_MEM, RT_SPV_SEC_ENTRY,
    RT_SPV_SEC_EXEC, RT_SPV_SEC_ANNOT, RT_SPV_SEC_GLOBAL, RT_SPV_SEC_FHEAD, RT_SPV_SEC_FVARS,
    RT_SPV_SEC_FBODY, RT_SPV_SEC_COUNT
};

typedef struct {
    uint32_t *w;
    size_t n, cap;
} RtSpvSec;

typedef struct {
    RtSpvSec sec[RT_SPV_SEC_COUNT];
    uint32_t next_id;
    bool oom;
    uint32_t t_void, t_bool, t_u32, t_f32, t_v3u32, t_v2f32, t_fn;
    uint32_t glsl, fn_id;
    uint32_t ptr_key[32], ptr_id[32], n_ptr;
    uint32_t c_type[128], c_bits[128], c_id[128], n_const;
    uint32_t rta[2], sstruct[2], wg_arr, wg_len;
    uint32_t iface[4], n_iface;
    uint32_t bi_var[4];
    uint32_t pc_var, pc_float;
} RtSpvB;

typedef struct {
    uint32_t *words;
    size_t nwords;
} RtSpvModule;

static inline void rt_spv_module_free(RtSpvModule *m) {
    if (!m) return;
    free(m->words);
    m->words = NULL;
    m->nwords = 0;
}

static inline uint32_t rt_spv_id(RtSpvB *b) { return b->next_id++; }

static inline void rt_spv_put(RtSpvB *b, int s, uint32_t w) {
    RtSpvSec *sec = &b->sec[s];
    if (b->oom) return;
    if (sec->n == sec->cap) {
        size_t nc = sec->cap ? sec->cap * 2u : 256u;
        uint32_t *nw = (uint32_t *)realloc(sec->w, nc * sizeof(uint32_t));
        if (!nw) { b->oom = true; return; }
        sec->w = nw;
        sec->cap = nc;
    }
    sec->w[sec->n++] = w;
}

/* Emits one instruction with `n` operand words given as variadic uint32_t. */
static inline void rt_spv_ins(RtSpvB *b, int s, uint32_t op, int n, ...) {
    va_list ap;
    rt_spv_put(b, s, ((uint32_t)(n + 1) << 16) | op);
    va_start(ap, n);
    for (int i = 0; i < n; ++i) rt_spv_put(b, s, va_arg(ap, uint32_t));
    va_end(ap);
}

/* Emits an instruction whose trailing operand is a nul-terminated literal string. */
static inline void rt_spv_ins_str(RtSpvB *b, int s, uint32_t op, int npre, const uint32_t *pre,
                                  const char *str, int npost, const uint32_t *post) {
    size_t len = strlen(str);
    size_t sw = len / 4u + 1u;
    rt_spv_put(b, s, ((uint32_t)(1 + npre + (int)sw + npost) << 16) | op);
    for (int i = 0; i < npre; ++i) rt_spv_put(b, s, pre[i]);
    for (size_t i = 0; i < sw; ++i) {
        uint32_t w = 0;
        for (size_t j = 0; j < 4u; ++j) {
            size_t k = i * 4u + j;
            if (k < len) w |= (uint32_t)(unsigned char)str[k] << (8u * j);
        }
        rt_spv_put(b, s, w);
    }
    for (int i = 0; i < npost; ++i) rt_spv_put(b, s, post[i]);
}

static inline uint32_t rt_spv_ptr_t(RtSpvB *b, uint32_t sc, uint32_t type) {
    uint32_t key = (sc << 24) | type;
    for (uint32_t i = 0; i < b->n_ptr; ++i) {
        if (b->ptr_key[i] == key) return b->ptr_id[i];
    }
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypePointer, 3, id, sc, type);
    if (b->n_ptr < 32u) {
        b->ptr_key[b->n_ptr] = key;
        b->ptr_id[b->n_ptr++] = id;
    } else {
        b->oom = true;
    }
    return id;
}

static inline uint32_t rt_spv_const(RtSpvB *b, uint32_t type, uint32_t bits) {
    for (uint32_t i = 0; i < b->n_const; ++i) {
        if (b->c_type[i] == type && b->c_bits[i] == bits) return b->c_id[i];
    }
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpConstant, 3, type, id, bits);
    if (b->n_const < 128u) {
        b->c_type[b->n_const] = type;
        b->c_bits[b->n_const] = bits;
        b->c_id[b->n_const++] = id;
    } else {
        b->oom = true;
    }
    return id;
}

static inline uint32_t rt_spv_cu(RtSpvB *b, uint32_t v) { return rt_spv_const(b, b->t_u32, v); }

static inline uint32_t rt_spv_cf(RtSpvB *b, float f) {
    uint32_t bits;
    memcpy(&bits, &f, sizeof(bits));
    return rt_spv_const(b, b->t_f32, bits);
}

static inline uint32_t rt_spv_cf_bits(RtSpvB *b, uint32_t bits) { return rt_spv_const(b, b->t_f32, bits); }

/* Starts a module: header sections, scalar types and the GLSL.std.450 import. */
static inline void rt_spv_begin(RtSpvB *b) {
    memset(b, 0, sizeof(*b));
    b->next_id = 1;
    rt_spv_ins(b, RT_SPV_SEC_CAP, SpvOpCapability, 1, 1u);
    rt_spv_ins_str(b, RT_SPV_SEC_EXT, SpvOpExtension, 0, NULL, "SPV_KHR_storage_buffer_storage_class", 0, NULL);
    b->glsl = rt_spv_id(b);
    rt_spv_ins_str(b, RT_SPV_SEC_IMPORT, SpvOpExtInstImport, 1, &b->glsl, "GLSL.std.450", 0, NULL);
    rt_spv_ins(b, RT_SPV_SEC_MEM, SpvOpMemoryModel, 2, 0u, 1u);
    b->t_void = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeVoid, 1, b->t_void);
    b->t_bool = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeBool, 1, b->t_bool);
    b->t_u32 = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeInt, 3, b->t_u32, 32u, 0u);
    b->t_f32 = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeFloat, 2, b->t_f32, 32u);
    b->t_v3u32 = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeVector, 3, b->t_v3u32, b->t_u32, 3u);
    b->t_fn = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeFunction, 2, b->t_fn, b->t_void);
    b->fn_id = rt_spv_id(b);
}

/* Declares storage buffer `binding` as a Block struct wrapping a runtime array of f32 or u32. */
static inline uint32_t rt_spv_ssbo(RtSpvB *b, uint32_t binding, int is_u32) {
    int k = is_u32 ? 1 : 0;
    if (b->sstruct[k] == 0) {
        b->rta[k] = rt_spv_id(b);
        rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeRuntimeArray, 2, b->rta[k], is_u32 ? b->t_u32 : b->t_f32);
        rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 3, b->rta[k], (uint32_t)SpvDecArrayStride, 4u);
        b->sstruct[k] = rt_spv_id(b);
        rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeStruct, 2, b->sstruct[k], b->rta[k]);
        rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 2, b->sstruct[k], (uint32_t)SpvDecBlock);
        rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpMemberDecorate, 4, b->sstruct[k], 0u, (uint32_t)SpvDecOffset, 0u);
    }
    uint32_t pt = rt_spv_ptr_t(b, SpvSCStorageBuffer, b->sstruct[k]);
    uint32_t v = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpVariable, 3, pt, v, (uint32_t)SpvSCStorageBuffer);
    rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 3, v, (uint32_t)SpvDecDescriptorSet, 0u);
    rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 3, v, (uint32_t)SpvDecBinding, binding);
    return v;
}

/* Declares the PushConstant Block with `n` 32-bit members (bit i of float_mask marks f32). */
static inline void rt_spv_push_block(RtSpvB *b, uint32_t n, uint32_t float_mask) {
    uint32_t st = rt_spv_id(b);
    rt_spv_put(b, RT_SPV_SEC_GLOBAL, ((n + 2u) << 16) | SpvOpTypeStruct);
    rt_spv_put(b, RT_SPV_SEC_GLOBAL, st);
    for (uint32_t i = 0; i < n; ++i) {
        rt_spv_put(b, RT_SPV_SEC_GLOBAL, ((float_mask >> i) & 1u) ? b->t_f32 : b->t_u32);
        rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpMemberDecorate, 4, st, i, (uint32_t)SpvDecOffset, i * 4u);
    }
    rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 2, st, (uint32_t)SpvDecBlock);
    uint32_t pt = rt_spv_ptr_t(b, SpvSCPushConstant, st);
    b->pc_var = rt_spv_id(b);
    b->pc_float = float_mask;
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpVariable, 3, pt, b->pc_var, (uint32_t)SpvSCPushConstant);
}

/* Declares (once) an Input uvec3 builtin variable and adds it to the entry point interface. */
static inline uint32_t rt_spv_builtin_var(RtSpvB *b, int slot, uint32_t builtin) {
    if (b->bi_var[slot] != 0) return b->bi_var[slot];
    uint32_t pt = rt_spv_ptr_t(b, SpvSCInput, b->t_v3u32);
    uint32_t v = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpVariable, 3, pt, v, (uint32_t)SpvSCInput);
    rt_spv_ins(b, RT_SPV_SEC_ANNOT, SpvOpDecorate, 3, v, (uint32_t)SpvDecBuiltIn, builtin);
    b->bi_var[slot] = v;
    b->iface[b->n_iface++] = v;
    return v;
}

/* Declares a Workgroup float[len] shared array variable. */
static inline uint32_t rt_spv_wg_array(RtSpvB *b, uint32_t len) {
    if (b->wg_arr != 0 && b->wg_len != len) b->oom = true; /* one shared array shape per module */
    if (b->wg_arr == 0) {
        b->wg_len = len;
        b->wg_arr = rt_spv_id(b);
        uint32_t clen = rt_spv_cu(b, len);
        rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeArray, 3, b->wg_arr, b->t_f32, clen);
    }
    uint32_t pt = rt_spv_ptr_t(b, SpvSCWorkgroup, b->wg_arr);
    uint32_t v = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpVariable, 3, pt, v, (uint32_t)SpvSCWorkgroup);
    return v;
}

/* Opens the entry function and its first block. */
static inline void rt_spv_fn_begin(RtSpvB *b) {
    rt_spv_ins(b, RT_SPV_SEC_FHEAD, SpvOpFunction, 4, b->t_void, b->fn_id, 0u, b->t_fn);
    rt_spv_ins(b, RT_SPV_SEC_FHEAD, SpvOpLabel, 1, rt_spv_id(b));
}

/* Declares a Function-storage local variable of `type` (hoisted into the entry block). */
static inline uint32_t rt_spv_local(RtSpvB *b, uint32_t type) {
    uint32_t pt = rt_spv_ptr_t(b, SpvSCFunction, type);
    uint32_t v = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FVARS, SpvOpVariable, 3, pt, v, (uint32_t)SpvSCFunction);
    return v;
}

static inline uint32_t rt_spv_op1(RtSpvB *b, uint32_t op, uint32_t type, uint32_t x) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, op, 3, type, id, x);
    return id;
}

static inline uint32_t rt_spv_op2(RtSpvB *b, uint32_t op, uint32_t type, uint32_t x, uint32_t y) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, op, 4, type, id, x, y);
    return id;
}

static inline uint32_t rt_spv_sel(RtSpvB *b, uint32_t type, uint32_t c, uint32_t x, uint32_t y) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpSelect, 5, type, id, c, x, y);
    return id;
}

static inline uint32_t rt_spv_ext1(RtSpvB *b, uint32_t inst, uint32_t x) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpExtInst, 5, b->t_f32, id, b->glsl, inst, x);
    return id;
}

static inline uint32_t rt_spv_ext2(RtSpvB *b, uint32_t inst, uint32_t x, uint32_t y) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpExtInst, 6, b->t_f32, id, b->glsl, inst, x, y);
    return id;
}

static inline uint32_t rt_spv_fma(RtSpvB *b, uint32_t x, uint32_t y, uint32_t z) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpExtInst, 7, b->t_f32, id, b->glsl, (uint32_t)SpvGlslFma, x, y, z);
    return id;
}

static inline uint32_t rt_spv_ld(RtSpvB *b, uint32_t type, uint32_t ptr) {
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpLoad, 3, type, id, ptr);
    return id;
}

static inline void rt_spv_st(RtSpvB *b, uint32_t ptr, uint32_t val) {
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpStore, 2, ptr, val);
}

/* Loads component `comp` of a uvec3 builtin. */
static inline uint32_t rt_spv_bi(RtSpvB *b, int slot, uint32_t builtin, uint32_t comp) {
    uint32_t v = rt_spv_builtin_var(b, slot, builtin);
    uint32_t vec = rt_spv_ld(b, b->t_v3u32, v);
    uint32_t id = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpCompositeExtract, 4, b->t_u32, id, vec, comp);
    return id;
}

/* Loads push constant member `m`. */
static inline uint32_t rt_spv_pc(RtSpvB *b, uint32_t m) {
    uint32_t t = ((b->pc_float >> m) & 1u) ? b->t_f32 : b->t_u32;
    uint32_t pt = rt_spv_ptr_t(b, SpvSCPushConstant, t);
    uint32_t p = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpAccessChain, 4, pt, p, b->pc_var, rt_spv_cu(b, m));
    return rt_spv_ld(b, t, p);
}

/* Returns a pointer to element `idx` of storage buffer variable `var`. */
static inline uint32_t rt_spv_sb_ptr(RtSpvB *b, uint32_t var, uint32_t elem_t, uint32_t idx) {
    uint32_t pt = rt_spv_ptr_t(b, SpvSCStorageBuffer, elem_t);
    uint32_t p = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpAccessChain, 5, pt, p, var, rt_spv_cu(b, 0u), idx);
    return p;
}

static inline uint32_t rt_spv_ldf(RtSpvB *b, uint32_t var, uint32_t idx) {
    return rt_spv_ld(b, b->t_f32, rt_spv_sb_ptr(b, var, b->t_f32, idx));
}

static inline void rt_spv_stf(RtSpvB *b, uint32_t var, uint32_t idx, uint32_t val) {
    rt_spv_st(b, rt_spv_sb_ptr(b, var, b->t_f32, idx), val);
}

static inline uint32_t rt_spv_wg_ptr(RtSpvB *b, uint32_t arr, uint32_t idx) {
    uint32_t pt = rt_spv_ptr_t(b, SpvSCWorkgroup, b->t_f32);
    uint32_t p = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpAccessChain, 4, pt, p, arr, idx);
    return p;
}

static inline void rt_spv_barrier(RtSpvB *b) {
    uint32_t sc = rt_spv_cu(b, SpvScopeWorkgroup);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpControlBarrier, 3, sc, sc, rt_spv_cu(b, SpvSemAcqRelWorkgroup));
}

static inline void rt_spv_label(RtSpvB *b, uint32_t id) { rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpLabel, 1, id); }

static inline void rt_spv_br(RtSpvB *b, uint32_t target) { rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpBranch, 1, target); }

/* Structured counted loop `for (var = init; var < lim; var += step)`. */
typedef struct {
    uint32_t var, step, header, cont, merge;
} RtSpvFor;

static inline uint32_t rt_spv_for_begin(RtSpvB *b, RtSpvFor *L, uint32_t var, uint32_t init,
                                        uint32_t lim, uint32_t step) {
    uint32_t cond_l = rt_spv_id(b), body_l = rt_spv_id(b);
    L->var = var;
    L->step = step;
    L->header = rt_spv_id(b);
    L->cont = rt_spv_id(b);
    L->merge = rt_spv_id(b);
    rt_spv_st(b, var, init);
    rt_spv_br(b, L->header);
    rt_spv_label(b, L->header);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpLoopMerge, 3, L->merge, L->cont, 0u);
    rt_spv_br(b, cond_l);
    rt_spv_label(b, cond_l);
    uint32_t i = rt_spv_ld(b, b->t_u32, var);
    uint32_t c = rt_spv_op2(b, SpvOpULessThan, b->t_bool, i, lim);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpBranchConditional, 3, c, body_l, L->merge);
    rt_spv_label(b, body_l);
    return i;
}

static inline void rt_spv_for_end(RtSpvB *b, RtSpvFor *L) {
    rt_spv_br(b, L->cont);
    rt_spv_label(b, L->cont);
    uint32_t i = rt_spv_ld(b, b->t_u32, L->var);
    rt_spv_st(b, L->var, rt_spv_op2(b, SpvOpIAdd, b->t_u32, i, L->step));
    rt_spv_br(b, L->header);
    rt_spv_label(b, L->merge);
}

/* Structured selection: if (c) { ... } [else { ... }]. */
typedef struct {
    uint32_t else_l, merge;
} RtSpvIf;

static inline void rt_spv_if(RtSpvB *b, RtSpvIf *I, uint32_t c, bool has_else) {
    uint32_t then_l = rt_spv_id(b);
    I->merge = rt_spv_id(b);
    I->else_l = has_else ? rt_spv_id(b) : 0u;
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpSelectionMerge, 2, I->merge, 0u);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpBranchConditional, 3, c, then_l, has_else ? I->else_l : I->merge);
    rt_spv_label(b, then_l);
}

static inline void rt_spv_else(RtSpvB *b, RtSpvIf *I) {
    rt_spv_br(b, I->merge);
    rt_spv_label(b, I->else_l);
}

static inline void rt_spv_endif(RtSpvB *b, RtSpvIf *I) {
    rt_spv_br(b, I->merge);
    rt_spv_label(b, I->merge);
}

static inline void rt_spv_free_sections(RtSpvB *b) {
    for (int i = 0; i < RT_SPV_SEC_COUNT; ++i) {
        free(b->sec[i].w);
        b->sec[i].w = NULL;
        b->sec[i].n = b->sec[i].cap = 0;
    }
}

/* Closes the function, emits entry point + LocalSize and concatenates all sections. */
static inline bool rt_spv_finish(RtSpvB *b, uint32_t lx, uint32_t ly, RtSpvModule *out) {
    uint32_t pre[2] = { (uint32_t)SpvExecModelGLCompute, b->fn_id };
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpReturn, 0);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpFunctionEnd, 0);
    rt_spv_ins_str(b, RT_SPV_SEC_ENTRY, SpvOpEntryPoint, 2, pre, "main", (int)b->n_iface, b->iface);
    rt_spv_ins(b, RT_SPV_SEC_EXEC, SpvOpExecutionMode, 5, b->fn_id, (uint32_t)SpvExecModeLocalSize, lx, ly, 1u);
    out->words = NULL;
    out->nwords = 0;
    if (b->oom) {
        rt_spv_free_sections(b);
        return false;
    }
    size_t total = 5u;
    for (int i = 0; i < RT_SPV_SEC_COUNT; ++i) total += b->sec[i].n;
    uint32_t *w = (uint32_t *)malloc(total * sizeof(uint32_t));
    if (!w) {
        rt_spv_free_sections(b);
        return false;
    }
    w[0] = RT_SPV_MAGIC;
    w[1] = RT_SPV_VERSION;
    w[2] = 0u; /* generator: unregistered */
    w[3] = b->next_id;
    w[4] = 0u;
    size_t at = 5u;
    for (int i = 0; i < RT_SPV_SEC_COUNT; ++i) {
        if (b->sec[i].n) memcpy(w + at, b->sec[i].w, b->sec[i].n * sizeof(uint32_t));
        at += b->sec[i].n;
    }
    rt_spv_free_sections(b);
    out->words = w;
    out->nwords = total;
    return true;
}

/* ------------------------------------------------------------------------- */
/* Shared kernel fragments                                                    */
/* ------------------------------------------------------------------------- */

enum { RT_SPV_RED_SUM = 0, RT_SPV_RED_FMAX = 1, RT_SPV_RED_GT = 2 };

/* Unrolled shared-memory tree reduction over RT_SPV_WG lanes (arr[0] holds the result). */
static inline void rt_spv_tree_reduce(RtSpvB *b, uint32_t tid, uint32_t arr, int kind) {
    for (uint32_t s = RT_SPV_WG / 2u; s > 0u; s >>= 1) {
        RtSpvIf I;
        rt_spv_if(b, &I, rt_spv_op2(b, SpvOpULessThan, b->t_bool, tid, rt_spv_cu(b, s)), false);
        uint32_t pa = rt_spv_wg_ptr(b, arr, tid);
        uint32_t x = rt_spv_ld(b, b->t_f32, pa);
        uint32_t y = rt_spv_ld(b, b->t_f32, rt_spv_wg_ptr(b, arr, rt_spv_op2(b, SpvOpIAdd, b->t_u32, tid, rt_spv_cu(b, s))));
        uint32_t r;
        if (kind == RT_SPV_RED_SUM) {
            r = rt_spv_op2(b, SpvOpFAdd, b->t_f32, x, y);
        } else if (kind == RT_SPV_RED_FMAX) {
            r = rt_spv_ext2(b, SpvGlslFMax, x, y);
        } else {
            r = rt_spv_sel(b, b->t_f32, rt_spv_op2(b, SpvOpFOrdGreaterThan, b->t_bool, y, x), y, x);
        }
        rt_spv_st(b, pa, r);
        rt_spv_endif(b, &I);
        rt_spv_barrier(b);
    }
}

/* Publishes a per-lane partial, reduces it and returns arr[0] (followed by a reuse barrier). */
static inline uint32_t rt_spv_wg_reduce(RtSpvB *b, uint32_t tid, uint32_t arr, uint32_t val, int kind) {
    rt_spv_st(b, rt_spv_wg_ptr(b, arr, tid), val);
    rt_spv_barrier(b);
    rt_spv_tree_reduce(b, tid, arr, kind);
    uint32_t r = rt_spv_ld(b, b->t_f32, rt_spv_wg_ptr(b, arr, rt_spv_cu(b, 0u)));
    rt_spv_barrier(b);
    return r;
}

/* Grid-stride elementwise prologue: returns i for `for (i = gid; i < n; i += groups * WG)`. */
static inline uint32_t rt_spv_grid_loop(RtSpvB *b, RtSpvFor *L, uint32_t n) {
    uint32_t gid = rt_spv_bi(b, 0, SpvBIGlobalInvocationId, 0u);
    uint32_t nwg = rt_spv_bi(b, 1, SpvBINumWorkgroups, 0u);
    uint32_t stride = rt_spv_op2(b, SpvOpIMul, b->t_u32, nwg, rt_spv_cu(b, RT_SPV_WG));
    return rt_spv_for_begin(b, L, rt_spv_local(b, b->t_u32), gid, n, stride);
}

/* Lane-strided row loop `for (j = tid; j < D; j += WG)`. */
static inline uint32_t rt_spv_lane_loop(RtSpvB *b, RtSpvFor *L, uint32_t var, uint32_t tid, uint32_t lim) {
    return rt_spv_for_begin(b, L, var, tid, lim, rt_spv_cu(b, RT_SPV_WG));
}

/* Workgroup-strided outer loop `for (r = wg_id.x; r < lim; r += num_wg.x)`. */
static inline uint32_t rt_spv_group_loop(RtSpvB *b, RtSpvFor *L, uint32_t lim) {
    uint32_t wg = rt_spv_bi(b, 2, SpvBIWorkgroupId, 0u);
    uint32_t nwg = rt_spv_bi(b, 1, SpvBINumWorkgroups, 0u);
    return rt_spv_for_begin(b, L, rt_spv_local(b, b->t_u32), wg, lim, nwg);
}

/* Returns a Function f32 accumulator variable initialised to `init`. */
static inline uint32_t rt_spv_facc(RtSpvB *b, uint32_t init) {
    uint32_t v = rt_spv_local(b, b->t_f32);
    rt_spv_st(b, v, init);
    return v;
}

/* ------------------------------------------------------------------------- */
/* Kernel emitters                                                            */
/* ------------------------------------------------------------------------- */

/* add: c[i] = a[i] + b[i]; swiglu: out[i] = silu(gate[i]) * up[i] (overflow-safe sigmoid). */
static inline void rt_spv_body_elementwise(RtSpvB *b, bool swiglu) {
    uint32_t va = rt_spv_ssbo(b, 0, 0), vb = rt_spv_ssbo(b, 1, 0), vc = rt_spv_ssbo(b, 2, 0);
    rt_spv_push_block(b, 1, 0u);
    rt_spv_fn_begin(b);
    uint32_t n = rt_spv_pc(b, 0);
    RtSpvFor L;
    uint32_t i = rt_spv_grid_loop(b, &L, n);
    uint32_t x = rt_spv_ldf(b, va, i), y = rt_spv_ldf(b, vb, i);
    uint32_t r;
    if (!swiglu) {
        r = rt_spv_op2(b, SpvOpFAdd, b->t_f32, x, y);
    } else {
        uint32_t f = b->t_f32, one = rt_spv_cf(b, 1.0f);
        uint32_t t = rt_spv_ext1(b, SpvGlslExp, rt_spv_op1(b, SpvOpFNegate, f, rt_spv_ext1(b, SpvGlslFAbs, x)));
        uint32_t den = rt_spv_op2(b, SpvOpFAdd, f, one, t);
        uint32_t pos = rt_spv_op2(b, SpvOpFOrdGreaterThan, b->t_bool, x, rt_spv_cf(b, 0.0f));
        uint32_t num = rt_spv_sel(b, f, pos, one, t);
        uint32_t s = rt_spv_op2(b, SpvOpFMul, f, x, rt_spv_op2(b, SpvOpFDiv, f, num, den));
        uint32_t ninf = rt_spv_op2(b, SpvOpFOrdEqual, b->t_bool, x, rt_spv_cf_bits(b, 0xFF800000u));
        s = rt_spv_sel(b, f, ninf, rt_spv_cf(b, 0.0f), s);
        r = rt_spv_op2(b, SpvOpFMul, f, s, y);
    }
    rt_spv_stf(b, vc, i, r);
    rt_spv_for_end(b, &L);
}

/* Sum of squares of (x[base + j] * pre) * scale over the row (0 skips a factor), workgroup-reduced. */
static inline uint32_t rt_spv_row_sumsq(RtSpvB *b, uint32_t vx, uint32_t base, uint32_t tid, uint32_t D,
                                        uint32_t arr, uint32_t pre, uint32_t scale) {
    uint32_t acc = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    RtSpvFor L;
    uint32_t j = rt_spv_lane_loop(b, &L, rt_spv_local(b, b->t_u32), tid, D);
    uint32_t v = rt_spv_ldf(b, vx, rt_spv_op2(b, SpvOpIAdd, b->t_u32, base, j));
    if (pre) v = rt_spv_op2(b, SpvOpFMul, b->t_f32, v, pre);
    if (scale) v = rt_spv_op2(b, SpvOpFMul, b->t_f32, v, scale);
    rt_spv_st(b, acc, rt_spv_fma(b, v, v, rt_spv_ld(b, b->t_f32, acc)));
    rt_spv_for_end(b, &L);
    return rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, b->t_f32, acc), RT_SPV_RED_SUM);
}

/* Overflow fallback: when sum(x^2) is +Inf, rescale by max|x| and store 1/rms into inv_v, k_pre into pre_v.
 * A 2^-64 pre-scale keeps rs = 1 / (amax * 2^-64) in (2^-64, 2^16), strictly normal up to FLT_MAX, since
 * 1/amax alone is subnormal once amax > 2^126 and Adreno/Mali FP32 flushes subnormals (FTZ + DAZ). */
static inline void rt_spv_rms_rescale(RtSpvB *b, uint32_t vx, uint32_t base, uint32_t tid, uint32_t D,
                                      uint32_t arr, uint32_t fD, uint32_t eps, uint32_t inv_v, uint32_t pre_v) {
    uint32_t f = b->t_f32;
    uint32_t am = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    RtSpvFor L;
    uint32_t j = rt_spv_lane_loop(b, &L, rt_spv_local(b, b->t_u32), tid, D);
    uint32_t a = rt_spv_ext1(b, SpvGlslFAbs, rt_spv_ldf(b, vx, rt_spv_op2(b, SpvOpIAdd, b->t_u32, base, j)));
    rt_spv_st(b, am, rt_spv_ext2(b, SpvGlslFMax, rt_spv_ld(b, f, am), a));
    rt_spv_for_end(b, &L);
    uint32_t amax = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, am), RT_SPV_RED_FMAX);
    uint32_t ok = rt_spv_op2(b, SpvOpLogicalAnd, b->t_bool,
                             rt_spv_op1(b, SpvOpLogicalNot, b->t_bool, rt_spv_op1(b, SpvOpIsInf, b->t_bool, amax)),
                             rt_spv_op2(b, SpvOpFOrdGreaterThan, b->t_bool, amax, rt_spv_cf(b, 0.0f)));
    RtSpvIf I;
    rt_spv_if(b, &I, ok, false);
    uint32_t k_pre = rt_spv_cf(b, 5.42101086242752217e-20f); /* exactly 2^-64 */
    uint32_t rs = rt_spv_op2(b, SpvOpFDiv, f, rt_spv_cf(b, 1.0f), rt_spv_op2(b, SpvOpFMul, f, amax, k_pre));
    uint32_t sc = rt_spv_row_sumsq(b, vx, base, tid, D, arr, k_pre, rs);
    /* eps / amax^2 with ia = 1/amax: a flushed ia only drops a term negligible next to sc >= 1. */
    uint32_t ia = rt_spv_op2(b, SpvOpFMul, f, rs, k_pre);
    uint32_t ers = rt_spv_op2(b, SpvOpFMul, f, rt_spv_op2(b, SpvOpFMul, f, eps, ia), ia);
    uint32_t ms = rt_spv_op2(b, SpvOpFAdd, f, rt_spv_op2(b, SpvOpFDiv, f, sc, fD), ers);
    rt_spv_st(b, inv_v, rt_spv_op2(b, SpvOpFMul, f, rs, rt_spv_ext1(b, SpvGlslInverseSqrt, ms)));
    rt_spv_st(b, pre_v, k_pre);
    rt_spv_endif(b, &I);
}

/* rmsnorm: one workgroup per row, FP32 tree reduction plus max-rescaled overflow fallback. */
static inline void rt_spv_body_rmsnorm(RtSpvB *b) {
    uint32_t vx = rt_spv_ssbo(b, 0, 0), vw = rt_spv_ssbo(b, 1, 0), vy = rt_spv_ssbo(b, 2, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG);
    uint32_t f = b->t_f32, u = b->t_u32;
    rt_spv_push_block(b, 4, 4u);
    rt_spv_fn_begin(b);
    uint32_t rows = rt_spv_pc(b, 0), D = rt_spv_pc(b, 1), eps = rt_spv_pc(b, 2);
    uint32_t has_w = rt_spv_op2(b, SpvOpINotEqual, b->t_bool, rt_spv_pc(b, 3), rt_spv_cu(b, 0u));
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    uint32_t fD = rt_spv_op1(b, SpvOpConvertUToF, f, D);
    uint32_t inv_v = rt_spv_local(b, f), pre_v = rt_spv_local(b, f);
    RtSpvFor R;
    uint32_t r = rt_spv_group_loop(b, &R, rows);
    uint32_t base = rt_spv_op2(b, SpvOpIMul, u, r, D);
    uint32_t tot = rt_spv_row_sumsq(b, vx, base, tid, D, arr, 0u, 0u);
    uint32_t ms = rt_spv_op2(b, SpvOpFAdd, f, rt_spv_op2(b, SpvOpFDiv, f, tot, fD), eps);
    rt_spv_st(b, inv_v, rt_spv_ext1(b, SpvGlslInverseSqrt, ms));
    rt_spv_st(b, pre_v, rt_spv_cf(b, 1.0f));
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op1(b, SpvOpIsInf, b->t_bool, tot), false);
    rt_spv_rms_rescale(b, vx, base, tid, D, arr, fD, eps, inv_v, pre_v);
    rt_spv_endif(b, &I);
    uint32_t inv = rt_spv_ld(b, f, inv_v), pre = rt_spv_ld(b, f, pre_v);
    RtSpvFor L;
    uint32_t j = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, D);
    uint32_t idx = rt_spv_op2(b, SpvOpIAdd, u, base, j);
    uint32_t v = rt_spv_op2(b, SpvOpFMul, f, rt_spv_op2(b, SpvOpFMul, f, rt_spv_ldf(b, vx, idx), pre), inv);
    RtSpvIf W;
    rt_spv_if(b, &W, has_w, true);
    rt_spv_stf(b, vy, idx, rt_spv_op2(b, SpvOpFMul, f, v, rt_spv_ldf(b, vw, j)));
    rt_spv_else(b, &W);
    rt_spv_stf(b, vy, idx, v);
    rt_spv_endif(b, &W);
    rt_spv_for_end(b, &L);
    rt_spv_for_end(b, &R);
}

/* softmax: NaN-propagating max, shifted exp + FP32 sum, normalisation; bad rows become NaN. */
static inline void rt_spv_body_softmax(RtSpvB *b) {
    uint32_t vx = rt_spv_ssbo(b, 0, 0), vy = rt_spv_ssbo(b, 1, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG), narr = rt_spv_wg_array(b, RT_SPV_WG);
    uint32_t f = b->t_f32, u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, 2, 0u);
    rt_spv_fn_begin(b);
    uint32_t rows = rt_spv_pc(b, 0), D = rt_spv_pc(b, 1);
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    uint32_t zero = rt_spv_cf(b, 0.0f);
    RtSpvFor R, L;
    uint32_t r = rt_spv_group_loop(b, &R, rows);
    uint32_t base = rt_spv_op2(b, SpvOpIMul, u, r, D);
    uint32_t m_v = rt_spv_facc(b, rt_spv_cf_bits(b, 0xFF800000u)), nan_v = rt_spv_facc(b, zero);
    uint32_t j = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, D);
    uint32_t x = rt_spv_ldf(b, vx, rt_spv_op2(b, SpvOpIAdd, u, base, j));
    uint32_t m = rt_spv_ld(b, f, m_v);
    rt_spv_st(b, nan_v, rt_spv_sel(b, f, rt_spv_op1(b, SpvOpIsNan, bo, x), rt_spv_cf(b, 1.0f), rt_spv_ld(b, f, nan_v)));
    rt_spv_st(b, m_v, rt_spv_sel(b, f, rt_spv_op2(b, SpvOpFOrdGreaterThan, bo, x, m), x, m));
    rt_spv_for_end(b, &L);
    rt_spv_st(b, rt_spv_wg_ptr(b, narr, tid), rt_spv_ld(b, f, nan_v));
    uint32_t rmax = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, m_v), RT_SPV_RED_GT);
    rt_spv_tree_reduce(b, tid, narr, RT_SPV_RED_FMAX);
    uint32_t rnan = rt_spv_ld(b, f, rt_spv_wg_ptr(b, narr, rt_spv_cu(b, 0u)));
    rt_spv_barrier(b);
    uint32_t bad = rt_spv_op2(b, SpvOpLogicalOr, bo, rt_spv_op2(b, SpvOpFOrdGreaterThan, bo, rnan, zero),
                              rt_spv_op1(b, SpvOpIsInf, bo, rmax));
    RtSpvIf I;
    rt_spv_if(b, &I, bad, true);
    j = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, D);
    rt_spv_stf(b, vy, rt_spv_op2(b, SpvOpIAdd, u, base, j), rt_spv_cf_bits(b, 0x7FC00000u));
    rt_spv_for_end(b, &L);
    rt_spv_else(b, &I);
    uint32_t sum_v = rt_spv_facc(b, zero);
    j = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, D);
    uint32_t idx = rt_spv_op2(b, SpvOpIAdd, u, base, j);
    uint32_t e = rt_spv_ext1(b, SpvGlslExp, rt_spv_op2(b, SpvOpFSub, f, rt_spv_ldf(b, vx, idx), rmax));
    rt_spv_stf(b, vy, idx, e);
    rt_spv_st(b, sum_v, rt_spv_op2(b, SpvOpFAdd, f, rt_spv_ld(b, f, sum_v), e));
    rt_spv_for_end(b, &L);
    uint32_t tot = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, sum_v), RT_SPV_RED_SUM);
    uint32_t inv = rt_spv_op2(b, SpvOpFDiv, f, rt_spv_cf(b, 1.0f), tot);
    j = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, D);
    idx = rt_spv_op2(b, SpvOpIAdd, u, base, j);
    rt_spv_stf(b, vy, idx, rt_spv_op2(b, SpvOpFMul, f, rt_spv_ldf(b, vy, idx), inv));
    rt_spv_for_end(b, &L);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &R);
}

/* rope: NeoX half-split rotation, one invocation per (row, k), cos/sin [S, D/2], bwd = inverse. */
static inline void rt_spv_body_rope(RtSpvB *b) {
    uint32_t vx = rt_spv_ssbo(b, 0, 0), vc = rt_spv_ssbo(b, 1, 0), vs = rt_spv_ssbo(b, 2, 0);
    uint32_t vy = rt_spv_ssbo(b, 3, 0);
    uint32_t f = b->t_f32, u = b->t_u32;
    rt_spv_push_block(b, 4, 0u);
    rt_spv_fn_begin(b);
    uint32_t rows = rt_spv_pc(b, 0), S = rt_spv_pc(b, 1), D = rt_spv_pc(b, 2);
    uint32_t bwd = rt_spv_op2(b, SpvOpINotEqual, b->t_bool, rt_spv_pc(b, 3), rt_spv_cu(b, 0u));
    uint32_t half = rt_spv_op2(b, SpvOpShiftRightLogical, u, D, rt_spv_cu(b, 1u));
    uint32_t total = rt_spv_op2(b, SpvOpIMul, u, rows, half);
    RtSpvFor L;
    uint32_t i = rt_spv_grid_loop(b, &L, total);
    uint32_t r = rt_spv_op2(b, SpvOpUDiv, u, i, half);
    uint32_t k = rt_spv_op2(b, SpvOpISub, u, i, rt_spv_op2(b, SpvOpIMul, u, r, half));
    uint32_t s = rt_spv_op2(b, SpvOpUMod, u, r, S);
    uint32_t i1 = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, r, D), k);
    uint32_t i2 = rt_spv_op2(b, SpvOpIAdd, u, i1, half);
    uint32_t ic = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, s, half), k);
    uint32_t x1 = rt_spv_ldf(b, vx, i1), x2 = rt_spv_ldf(b, vx, i2);
    uint32_t c = rt_spv_ldf(b, vc, ic), sn = rt_spv_ldf(b, vs, ic);
    uint32_t x1c = rt_spv_op2(b, SpvOpFMul, f, x1, c), x2s = rt_spv_op2(b, SpvOpFMul, f, x2, sn);
    uint32_t x1s = rt_spv_op2(b, SpvOpFMul, f, x1, sn), x2c = rt_spv_op2(b, SpvOpFMul, f, x2, c);
    uint32_t y1 = rt_spv_sel(b, f, bwd, rt_spv_op2(b, SpvOpFAdd, f, x1c, x2s), rt_spv_op2(b, SpvOpFSub, f, x1c, x2s));
    uint32_t y2 = rt_spv_sel(b, f, bwd, rt_spv_op2(b, SpvOpFSub, f, x2c, x1s), rt_spv_op2(b, SpvOpFAdd, f, x1s, x2c));
    rt_spv_stf(b, vy, i1, y1);
    rt_spv_stf(b, vy, i2, y2);
    rt_spv_for_end(b, &L);
}

/* Bounds-guarded GEMM operand load into a shared tile slot (0 outside the matrix). */
static inline void rt_spv_gemm_stage(RtSpvB *b, uint32_t var, uint32_t tile, uint32_t slot, uint32_t inb,
                                     uint32_t idx_t, uint32_t idx_n, uint32_t trans) {
    uint32_t tmp = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    RtSpvIf I;
    rt_spv_if(b, &I, inb, false);
    rt_spv_st(b, tmp, rt_spv_ldf(b, var, rt_spv_sel(b, b->t_u32, trans, idx_t, idx_n)));
    rt_spv_endif(b, &I);
    rt_spv_st(b, rt_spv_wg_ptr(b, tile, slot), rt_spv_ld(b, b->t_f32, tmp));
}

/* Inner K-tile loop of the tiled GEMM: stage A/B tiles, barrier, 16 unrolled FMAs, barrier. */
static inline void rt_spv_gemm_ktiles(RtSpvB *b, const uint32_t *v, const uint32_t *p, uint32_t row,
                                      uint32_t col, uint32_t lx, uint32_t ly, uint32_t acc) {
    uint32_t u = b->t_u32, bo = b->t_bool, f = b->t_f32;
    uint32_t M = p[0], N = p[1], K = p[2];
    uint32_t c16 = rt_spv_cu(b, RT_SPV_TILE);
    uint32_t ly16 = rt_spv_op2(b, SpvOpIMul, u, ly, c16);
    uint32_t slot = rt_spv_op2(b, SpvOpIAdd, u, ly16, lx);
    RtSpvFor T;
    uint32_t t = rt_spv_for_begin(b, &T, rt_spv_local(b, u), rt_spv_cu(b, 0u), K, c16);
    uint32_t ak = rt_spv_op2(b, SpvOpIAdd, u, t, lx), bk = rt_spv_op2(b, SpvOpIAdd, u, t, ly);
    uint32_t ina = rt_spv_op2(b, SpvOpLogicalAnd, bo, rt_spv_op2(b, SpvOpULessThan, bo, row, M),
                              rt_spv_op2(b, SpvOpULessThan, bo, ak, K));
    uint32_t a_t = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, ak, M), row);
    uint32_t a_n = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, row, K), ak);
    rt_spv_gemm_stage(b, v[0], v[3], slot, ina, a_t, a_n, p[3]);
    uint32_t inb = rt_spv_op2(b, SpvOpLogicalAnd, bo, rt_spv_op2(b, SpvOpULessThan, bo, bk, K),
                              rt_spv_op2(b, SpvOpULessThan, bo, col, N));
    uint32_t b_t = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, col, K), bk);
    uint32_t b_n = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, bk, N), col);
    rt_spv_gemm_stage(b, v[1], v[4], slot, inb, b_t, b_n, p[4]);
    rt_spv_barrier(b);
    uint32_t a = rt_spv_ld(b, f, acc);
    for (uint32_t kk = 0; kk < RT_SPV_TILE; ++kk) {
        uint32_t as = rt_spv_ld(b, f, rt_spv_wg_ptr(b, v[3], rt_spv_op2(b, SpvOpIAdd, u, ly16, rt_spv_cu(b, kk))));
        uint32_t bs = rt_spv_ld(b, f, rt_spv_wg_ptr(b, v[4], rt_spv_op2(b, SpvOpIAdd, u, rt_spv_cu(b, kk * RT_SPV_TILE), lx)));
        a = rt_spv_fma(b, as, bs, a);
    }
    rt_spv_st(b, acc, a);
    rt_spv_barrier(b);
    rt_spv_for_end(b, &T);
}

/* gemm: C[M,N] = op(A) op(B) with 16x16 shared-memory tiles and workgroup-strided tile loops. */
static inline void rt_spv_body_gemm(RtSpvB *b) {
    uint32_t v[5];
    v[0] = rt_spv_ssbo(b, 0, 0);
    v[1] = rt_spv_ssbo(b, 1, 0);
    v[2] = rt_spv_ssbo(b, 2, 0);
    v[3] = rt_spv_wg_array(b, RT_SPV_TILE * RT_SPV_TILE);
    v[4] = rt_spv_wg_array(b, RT_SPV_TILE * RT_SPV_TILE);
    uint32_t u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, 5, 0u);
    rt_spv_fn_begin(b);
    uint32_t p[5];
    for (uint32_t i = 0; i < 5u; ++i) p[i] = rt_spv_pc(b, i);
    p[3] = rt_spv_op2(b, SpvOpINotEqual, bo, p[3], rt_spv_cu(b, 0u));
    p[4] = rt_spv_op2(b, SpvOpINotEqual, bo, p[4], rt_spv_cu(b, 0u));
    uint32_t c15 = rt_spv_cu(b, RT_SPV_TILE - 1u), c4 = rt_spv_cu(b, 4u);
    uint32_t tiles_m = rt_spv_op2(b, SpvOpShiftRightLogical, u, rt_spv_op2(b, SpvOpIAdd, u, p[0], c15), c4);
    uint32_t tiles_n = rt_spv_op2(b, SpvOpShiftRightLogical, u, rt_spv_op2(b, SpvOpIAdd, u, p[1], c15), c4);
    uint32_t lx = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u), ly = rt_spv_bi(b, 3, SpvBILocalInvocationId, 1u);
    uint32_t wgx = rt_spv_bi(b, 2, SpvBIWorkgroupId, 0u), wgy = rt_spv_bi(b, 2, SpvBIWorkgroupId, 1u);
    uint32_t nwx = rt_spv_bi(b, 1, SpvBINumWorkgroups, 0u), nwy = rt_spv_bi(b, 1, SpvBINumWorkgroups, 1u);
    uint32_t acc = rt_spv_local(b, b->t_f32);
    RtSpvFor TM, TN;
    uint32_t tm = rt_spv_for_begin(b, &TM, rt_spv_local(b, u), wgy, tiles_m, nwy);
    uint32_t tn = rt_spv_for_begin(b, &TN, rt_spv_local(b, u), wgx, tiles_n, nwx);
    uint32_t c16 = rt_spv_cu(b, RT_SPV_TILE);
    uint32_t row = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, tm, c16), ly);
    uint32_t col = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, tn, c16), lx);
    rt_spv_st(b, acc, rt_spv_cf(b, 0.0f));
    rt_spv_gemm_ktiles(b, v, p, row, col, lx, ly, acc);
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op2(b, SpvOpLogicalAnd, bo, rt_spv_op2(b, SpvOpULessThan, bo, row, p[0]),
                                rt_spv_op2(b, SpvOpULessThan, bo, col, p[1])), false);
    rt_spv_stf(b, v[2], rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, row, p[1]), col), rt_spv_ld(b, b->t_f32, acc));
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &TN);
    rt_spv_for_end(b, &TM);
}

/* Signed int8 element `bi` of a little-endian packed u32 word buffer, converted to f32. */
static inline uint32_t rt_spv_load_i8(RtSpvB *b, uint32_t var, uint32_t bi) {
    uint32_t u = b->t_u32;
    uint32_t word = rt_spv_ld(b, u, rt_spv_sb_ptr(b, var, u, rt_spv_op2(b, SpvOpShiftRightLogical, u, bi, rt_spv_cu(b, 2u))));
    uint32_t sh = rt_spv_op2(b, SpvOpShiftLeftLogical, u, rt_spv_op2(b, SpvOpBitwiseAnd, u, bi, rt_spv_cu(b, 3u)), rt_spv_cu(b, 3u));
    uint32_t up = rt_spv_op2(b, SpvOpShiftLeftLogical, u, word, rt_spv_op2(b, SpvOpISub, u, rt_spv_cu(b, 24u), sh));
    uint32_t q = rt_spv_op2(b, SpvOpShiftRightArithmetic, u, up, rt_spv_cu(b, 24u));
    return rt_spv_op1(b, SpvOpConvertSToF, b->t_f32, q);
}

/* gemv / q8_0_gemv: one workgroup per output n, lane-strided FMA over K and tree reduction. */
static inline void rt_spv_body_gemv(RtSpvB *b, bool q8) {
    uint32_t va = rt_spv_ssbo(b, 0, 0), vb = rt_spv_ssbo(b, 1, q8 ? 1 : 0);
    uint32_t vs = q8 ? rt_spv_ssbo(b, 2, 0) : 0u, vy = rt_spv_ssbo(b, q8 ? 3u : 2u, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG);
    uint32_t f = b->t_f32, u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, q8 ? 2u : 3u, 0u);
    rt_spv_fn_begin(b);
    uint32_t N = rt_spv_pc(b, 0), K = rt_spv_pc(b, 1);
    uint32_t tb = q8 ? 0u : rt_spv_op2(b, SpvOpINotEqual, bo, rt_spv_pc(b, 2), rt_spv_cu(b, 0u));
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    RtSpvFor R, L;
    uint32_t n = rt_spv_group_loop(b, &R, N);
    uint32_t base = rt_spv_op2(b, SpvOpIMul, u, n, K);
    uint32_t acc = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    uint32_t k = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, K);
    uint32_t wv;
    if (q8) {
        wv = rt_spv_load_i8(b, vb, rt_spv_op2(b, SpvOpIAdd, u, base, k));
    } else {
        uint32_t i_t = rt_spv_op2(b, SpvOpIAdd, u, base, k);
        uint32_t i_n = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, k, N), n);
        wv = rt_spv_ldf(b, vb, rt_spv_sel(b, u, tb, i_t, i_n));
    }
    rt_spv_st(b, acc, rt_spv_fma(b, rt_spv_ldf(b, va, k), wv, rt_spv_ld(b, f, acc)));
    rt_spv_for_end(b, &L);
    uint32_t tot = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, acc), RT_SPV_RED_SUM);
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op2(b, SpvOpIEqual, bo, tid, rt_spv_cu(b, 0u)), false);
    rt_spv_stf(b, vy, n, q8 ? rt_spv_op2(b, SpvOpFMul, f, tot, rt_spv_ldf(b, vs, n)) : tot);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &R);
}

/* Loads u32 word `idx` of storage buffer variable `var`. */
static inline uint32_t rt_spv_ldu(RtSpvB *b, uint32_t var, uint32_t idx) {
    return rt_spv_ld(b, b->t_u32, rt_spv_sb_ptr(b, var, b->t_u32, idx));
}

/* Stores u32 word `val` into storage buffer variable `var` at `idx`. */
static inline void rt_spv_stu(RtSpvB *b, uint32_t var, uint32_t idx, uint32_t val) {
    rt_spv_st(b, rt_spv_sb_ptr(b, var, b->t_u32, idx), val);
}

/* Lazily declares vec2<f32> (only emitted for FP16 pack/unpack kernels). */
static inline uint32_t rt_spv_v2f32(RtSpvB *b) {
    if (b->t_v2f32 == 0u) {
        b->t_v2f32 = rt_spv_id(b);
        rt_spv_ins(b, RT_SPV_SEC_GLOBAL, SpvOpTypeVector, 3, b->t_v2f32, b->t_f32, 2u);
    }
    return b->t_v2f32;
}

/* embed: grid-stride over T * D outputs; the id (lo word, plus hi word for i64) is range-checked
 * in the shader too, so an out-of-range id takes the zero-row branch and never indexes the table. */
static inline void rt_spv_body_embed(RtSpvB *b) {
    uint32_t vt = rt_spv_ssbo(b, 0, 0), vi = rt_spv_ssbo(b, 1, 1), vo = rt_spv_ssbo(b, 2, 0);
    uint32_t u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, 4, 0u);
    rt_spv_fn_begin(b);
    uint32_t T = rt_spv_pc(b, 0), D = rt_spv_pc(b, 1), V = rt_spv_pc(b, 2);
    uint32_t is64 = rt_spv_op2(b, SpvOpIEqual, bo, rt_spv_pc(b, 3), rt_spv_cu(b, 2u));
    uint32_t hi_v = rt_spv_local(b, u);
    RtSpvFor L;
    uint32_t i = rt_spv_grid_loop(b, &L, rt_spv_op2(b, SpvOpIMul, u, T, D));
    uint32_t t = rt_spv_op2(b, SpvOpUDiv, u, i, D);
    uint32_t d = rt_spv_op2(b, SpvOpISub, u, i, rt_spv_op2(b, SpvOpIMul, u, t, D));
    uint32_t lo_i = rt_spv_sel(b, u, is64, rt_spv_op2(b, SpvOpShiftLeftLogical, u, t, rt_spv_cu(b, 1u)), t);
    uint32_t lo = rt_spv_ldu(b, vi, lo_i);
    rt_spv_st(b, hi_v, rt_spv_cu(b, 0u));
    RtSpvIf H;
    rt_spv_if(b, &H, is64, false);
    rt_spv_st(b, hi_v, rt_spv_ldu(b, vi, rt_spv_op2(b, SpvOpIAdd, u, lo_i, rt_spv_cu(b, 1u))));
    rt_spv_endif(b, &H);
    /* i32 ids: a negative id reinterpreted as u32 is >= 2^31 > V, so one unsigned compare covers it. */
    uint32_t ok = rt_spv_op2(b, SpvOpLogicalAnd, bo, rt_spv_op2(b, SpvOpULessThan, bo, lo, V),
                             rt_spv_op2(b, SpvOpIEqual, bo, rt_spv_ld(b, u, hi_v), rt_spv_cu(b, 0u)));
    RtSpvIf I;
    rt_spv_if(b, &I, ok, true);
    rt_spv_stf(b, vo, i, rt_spv_ldf(b, vt, rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, lo, D), d)));
    rt_spv_else(b, &I);
    rt_spv_stf(b, vo, i, rt_spv_cf(b, 0.0f));
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &L);
}

/* Signed Q4 nibble (0..15 minus 8) of byte `byte` shifted right by `sh`, converted to f32. */
static inline uint32_t rt_spv_q4_nib(RtSpvB *b, uint32_t byte, uint32_t sh) {
    uint32_t u = b->t_u32;
    uint32_t q = rt_spv_op2(b, SpvOpBitwiseAnd, u, rt_spv_op2(b, SpvOpShiftRightLogical, u, byte, rt_spv_cu(b, sh)),
                            rt_spv_cu(b, 15u));
    return rt_spv_op2(b, SpvOpFSub, b->t_f32, rt_spv_op1(b, SpvOpConvertUToF, b->t_f32, q), rt_spv_cf(b, 8.0f));
}

/* One Q4 group dot: sum over the group's packed bytes of a[k] * lo + a[k + 1] * hi (CPU fmaf order). */
static inline uint32_t rt_spv_q4_group(RtSpvB *b, uint32_t va, uint32_t vw, uint32_t wbase, uint32_t abase,
                                       uint32_t half_g) {
    uint32_t u = b->t_u32, f = b->t_f32;
    uint32_t gd = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    RtSpvFor J;
    uint32_t j = rt_spv_for_begin(b, &J, rt_spv_local(b, u), rt_spv_cu(b, 0u), half_g, rt_spv_cu(b, 1u));
    uint32_t bi = rt_spv_op2(b, SpvOpIAdd, u, wbase, j);
    uint32_t word = rt_spv_ldu(b, vw, rt_spv_op2(b, SpvOpShiftRightLogical, u, bi, rt_spv_cu(b, 2u)));
    uint32_t sh = rt_spv_op2(b, SpvOpShiftLeftLogical, u, rt_spv_op2(b, SpvOpBitwiseAnd, u, bi, rt_spv_cu(b, 3u)), rt_spv_cu(b, 3u));
    uint32_t byte = rt_spv_op2(b, SpvOpBitwiseAnd, u, rt_spv_op2(b, SpvOpShiftRightLogical, u, word, sh), rt_spv_cu(b, 255u));
    uint32_t k0 = rt_spv_op2(b, SpvOpIAdd, u, abase, rt_spv_op2(b, SpvOpShiftLeftLogical, u, j, rt_spv_cu(b, 1u)));
    uint32_t acc = rt_spv_fma(b, rt_spv_ldf(b, va, k0), rt_spv_q4_nib(b, byte, 0u), rt_spv_ld(b, f, gd));
    uint32_t k1 = rt_spv_op2(b, SpvOpIAdd, u, k0, rt_spv_cu(b, 1u));
    rt_spv_st(b, gd, rt_spv_fma(b, rt_spv_ldf(b, va, k1), rt_spv_q4_nib(b, byte, 4u), acc));
    rt_spv_for_end(b, &J);
    return rt_spv_ld(b, f, gd);
}

/* q4_g32: one workgroup per output n, lane-strided over groups (scale applied per group), tree reduced. */
static inline void rt_spv_body_q4(RtSpvB *b) {
    uint32_t va = rt_spv_ssbo(b, 0, 0), vw = rt_spv_ssbo(b, 1, 1);
    uint32_t vs = rt_spv_ssbo(b, 2, 0), vy = rt_spv_ssbo(b, 3, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG);
    uint32_t f = b->t_f32, u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, 3u, 0u);
    rt_spv_fn_begin(b);
    uint32_t N = rt_spv_pc(b, 0), K = rt_spv_pc(b, 1), G = rt_spv_pc(b, 2);
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    uint32_t ng = rt_spv_op2(b, SpvOpUDiv, u, K, G);
    uint32_t half_k = rt_spv_op2(b, SpvOpShiftRightLogical, u, K, rt_spv_cu(b, 1u));
    uint32_t half_g = rt_spv_op2(b, SpvOpShiftRightLogical, u, G, rt_spv_cu(b, 1u));
    RtSpvFor R, L;
    uint32_t n = rt_spv_group_loop(b, &R, N);
    uint32_t acc = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    uint32_t g = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, ng);
    uint32_t wbase = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, n, half_k), rt_spv_op2(b, SpvOpIMul, u, g, half_g));
    uint32_t gd = rt_spv_q4_group(b, va, vw, wbase, rt_spv_op2(b, SpvOpIMul, u, g, G), half_g);
    uint32_t sc = rt_spv_ldf(b, vs, rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, n, ng), g));
    rt_spv_st(b, acc, rt_spv_fma(b, gd, sc, rt_spv_ld(b, f, acc)));
    rt_spv_for_end(b, &L);
    uint32_t tot = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, acc), RT_SPV_RED_SUM);
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op2(b, SpvOpIEqual, bo, tid, rt_spv_cu(b, 0u)), false);
    rt_spv_stf(b, vy, n, tot);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &R);
}

/* SDPA per-row state: v = {Q, K, V, O, shared scores}; m/l/acc/bad are Function f32 variables. */
typedef struct {
    uint32_t v[5];
    uint32_t tid, qoff, kvb, D, scale, klim, d, dok;
    uint32_t m_v, l_v, acc_v, bad_v;
} RtSpvSdpa;

/* Lane tid scores key key0 + tid (full-D FMA dot times scale, -Inf past klim) into shared memory. */
static inline void rt_spv_sdpa_scores(RtSpvB *b, const RtSpvSdpa *S, uint32_t key0) {
    uint32_t u = b->t_u32, f = b->t_f32;
    uint32_t key = rt_spv_op2(b, SpvOpIAdd, u, key0, S->tid);
    uint32_t s_v = rt_spv_facc(b, rt_spv_cf_bits(b, 0xFF800000u));
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op2(b, SpvOpULessThan, b->t_bool, key, S->klim), false);
    uint32_t koff = rt_spv_op2(b, SpvOpIMul, u, rt_spv_op2(b, SpvOpIAdd, u, S->kvb, key), S->D);
    uint32_t dot = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    RtSpvFor L;
    uint32_t dd = rt_spv_for_begin(b, &L, rt_spv_local(b, u), rt_spv_cu(b, 0u), S->D, rt_spv_cu(b, 1u));
    uint32_t q = rt_spv_ldf(b, S->v[0], rt_spv_op2(b, SpvOpIAdd, u, S->qoff, dd));
    uint32_t k = rt_spv_ldf(b, S->v[1], rt_spv_op2(b, SpvOpIAdd, u, koff, dd));
    rt_spv_st(b, dot, rt_spv_fma(b, q, k, rt_spv_ld(b, f, dot)));
    rt_spv_for_end(b, &L);
    rt_spv_st(b, s_v, rt_spv_op2(b, SpvOpFMul, f, rt_spv_ld(b, f, dot), S->scale));
    rt_spv_endif(b, &I);
    rt_spv_st(b, rt_spv_wg_ptr(b, S->v[4], S->tid), rt_spv_ld(b, f, s_v));
    rt_spv_barrier(b);
}

/* Online-softmax update over the 64 shared scores of one key tile (identical m / l in every lane;
 * lane tid owns head dim d). Only finite scores carry mass, so V is read only for keys < klim. */
static inline void rt_spv_sdpa_update(RtSpvB *b, const RtSpvSdpa *S, uint32_t key0) {
    uint32_t u = b->t_u32, f = b->t_f32, bo = b->t_bool;
    uint32_t ninf = rt_spv_cf_bits(b, 0xFF800000u), pinf = rt_spv_cf_bits(b, 0x7F800000u);
    RtSpvFor J;
    uint32_t j = rt_spv_for_begin(b, &J, rt_spv_local(b, u), rt_spv_cu(b, 0u), rt_spv_cu(b, RT_SPV_WG), rt_spv_cu(b, 1u));
    uint32_t s = rt_spv_ld(b, f, rt_spv_wg_ptr(b, S->v[4], j));
    uint32_t badp = rt_spv_op2(b, SpvOpLogicalOr, bo, rt_spv_op1(b, SpvOpIsNan, bo, s), rt_spv_op2(b, SpvOpFOrdEqual, bo, s, pinf));
    rt_spv_st(b, S->bad_v, rt_spv_sel(b, f, badp, rt_spv_cf(b, 1.0f), rt_spv_ld(b, f, S->bad_v)));
    uint32_t live = rt_spv_op2(b, SpvOpLogicalAnd, bo, rt_spv_op2(b, SpvOpFOrdGreaterThan, bo, s, ninf),
                               rt_spv_op2(b, SpvOpFOrdLessThan, bo, s, pinf));
    RtSpvIf I, W;
    rt_spv_if(b, &I, live, false);
    uint32_t m = rt_spv_ld(b, f, S->m_v);
    uint32_t mn = rt_spv_ext2(b, SpvGlslFMax, m, s);
    uint32_t c = rt_spv_sel(b, f, rt_spv_op2(b, SpvOpFOrdEqual, bo, m, ninf), rt_spv_cf(b, 0.0f),
                            rt_spv_ext1(b, SpvGlslExp, rt_spv_op2(b, SpvOpFSub, f, m, mn)));
    uint32_t p = rt_spv_ext1(b, SpvGlslExp, rt_spv_op2(b, SpvOpFSub, f, s, mn));
    rt_spv_st(b, S->l_v, rt_spv_fma(b, rt_spv_ld(b, f, S->l_v), c, p));
    rt_spv_if(b, &W, S->dok, false);
    uint32_t row = rt_spv_op2(b, SpvOpIAdd, u, S->kvb, rt_spv_op2(b, SpvOpIAdd, u, key0, j));
    uint32_t vv = rt_spv_ldf(b, S->v[2], rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, row, S->D), S->d));
    rt_spv_st(b, S->acc_v, rt_spv_fma(b, rt_spv_ld(b, f, S->acc_v), c, rt_spv_op2(b, SpvOpFMul, f, p, vv)));
    rt_spv_endif(b, &W);
    rt_spv_st(b, S->m_v, mn);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &J);
    rt_spv_barrier(b);
}

/* Visible key count of query qi: Sk, or with the bottom-right causal mask min(max(qi + Sk + 1 - Sq, 0), Sk). */
static inline uint32_t rt_spv_sdpa_klim(RtSpvB *b, uint32_t qi, uint32_t Sq, uint32_t Sk, uint32_t causal) {
    uint32_t u = b->t_u32, bo = b->t_bool;
    uint32_t lim = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIAdd, u, qi, Sk), rt_spv_cu(b, 1u));
    uint32_t vis = rt_spv_sel(b, u, rt_spv_op2(b, SpvOpULessThan, bo, Sq, lim), rt_spv_op2(b, SpvOpISub, u, lim, Sq),
                              rt_spv_cu(b, 0u));
    uint32_t cl = rt_spv_sel(b, u, rt_spv_op2(b, SpvOpULessThan, bo, vis, Sk), vis, Sk);
    return rt_spv_sel(b, u, causal, cl, Sk);
}

/* Head-dim chunk loop of one query row: reset state, walk key tiles, then write O[qoff + d]. */
static inline void rt_spv_sdpa_row(RtSpvB *b, RtSpvSdpa *S) {
    uint32_t u = b->t_u32, f = b->t_f32, bo = b->t_bool;
    RtSpvFor DL, KL;
    uint32_t dbase = rt_spv_for_begin(b, &DL, rt_spv_local(b, u), rt_spv_cu(b, 0u), S->D, rt_spv_cu(b, RT_SPV_WG));
    S->d = rt_spv_op2(b, SpvOpIAdd, u, dbase, S->tid);
    S->dok = rt_spv_op2(b, SpvOpULessThan, bo, S->d, S->D);
    rt_spv_st(b, S->m_v, rt_spv_cf_bits(b, 0xFF800000u));
    rt_spv_st(b, S->l_v, rt_spv_cf(b, 0.0f));
    rt_spv_st(b, S->acc_v, rt_spv_cf(b, 0.0f));
    rt_spv_st(b, S->bad_v, rt_spv_cf(b, 0.0f));
    uint32_t key0 = rt_spv_for_begin(b, &KL, rt_spv_local(b, u), rt_spv_cu(b, 0u), S->klim, rt_spv_cu(b, RT_SPV_WG));
    rt_spv_sdpa_scores(b, S, key0);
    rt_spv_sdpa_update(b, S, key0);
    rt_spv_for_end(b, &KL);
    RtSpvIf I;
    rt_spv_if(b, &I, S->dok, false);
    uint32_t l = rt_spv_ld(b, f, S->l_v);
    uint32_t nan_row = rt_spv_op2(b, SpvOpLogicalOr, bo, rt_spv_op2(b, SpvOpFOrdGreaterThan, bo, rt_spv_ld(b, f, S->bad_v), rt_spv_cf(b, 0.0f)),
                                  rt_spv_op1(b, SpvOpLogicalNot, bo, rt_spv_op2(b, SpvOpFOrdGreaterThan, bo, l, rt_spv_cf(b, 0.0f))));
    uint32_t o = rt_spv_sel(b, f, nan_row, rt_spv_cf_bits(b, 0x7FC00000u), rt_spv_op2(b, SpvOpFDiv, f, rt_spv_ld(b, f, S->acc_v), l));
    o = rt_spv_sel(b, f, rt_spv_op2(b, SpvOpIEqual, bo, S->klim, rt_spv_cu(b, 0u)), rt_spv_cf(b, 0.0f), o);
    rt_spv_stf(b, S->v[3], rt_spv_op2(b, SpvOpIAdd, u, S->qoff, S->d), o);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &DL);
}

/* sdpa: one workgroup per (b, h, qi) row (workgroup-strided), 64-key shared score tiles, online softmax. */
static inline void rt_spv_body_sdpa(RtSpvB *b) {
    RtSpvSdpa S;
    uint32_t u = b->t_u32, f = b->t_f32;
    for (uint32_t i = 0; i < 4u; ++i) S.v[i] = rt_spv_ssbo(b, i, 0);
    S.v[4] = rt_spv_wg_array(b, RT_SPV_WG);
    rt_spv_push_block(b, RT_SPV_MAX_PC_WORDS, 0x100u);
    rt_spv_fn_begin(b);
    uint32_t rows = rt_spv_pc(b, 0), H = rt_spv_pc(b, 1), Hkv = rt_spv_pc(b, 2), gqa = rt_spv_pc(b, 3);
    uint32_t Sq = rt_spv_pc(b, 4), Sk = rt_spv_pc(b, 5), cap = rt_spv_pc(b, 6);
    S.D = rt_spv_pc(b, 7);
    S.scale = rt_spv_pc(b, 8);
    uint32_t causal = rt_spv_op2(b, SpvOpINotEqual, b->t_bool, rt_spv_pc(b, 9), rt_spv_cu(b, 0u));
    S.tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    S.m_v = rt_spv_local(b, f);
    S.l_v = rt_spv_local(b, f);
    S.acc_v = rt_spv_local(b, f);
    S.bad_v = rt_spv_local(b, f);
    RtSpvFor R;
    uint32_t r = rt_spv_group_loop(b, &R, rows);
    uint32_t bh = rt_spv_op2(b, SpvOpUDiv, u, r, Sq);
    uint32_t qi = rt_spv_op2(b, SpvOpISub, u, r, rt_spv_op2(b, SpvOpIMul, u, bh, Sq));
    uint32_t bb = rt_spv_op2(b, SpvOpUDiv, u, bh, H);
    uint32_t h = rt_spv_op2(b, SpvOpISub, u, bh, rt_spv_op2(b, SpvOpIMul, u, bb, H));
    uint32_t bkv = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, bb, Hkv), rt_spv_op2(b, SpvOpUDiv, u, h, gqa));
    S.kvb = rt_spv_op2(b, SpvOpIMul, u, bkv, cap);
    S.qoff = rt_spv_op2(b, SpvOpIMul, u, r, S.D);
    S.klim = rt_spv_sdpa_klim(b, qi, Sq, Sk, causal);
    rt_spv_sdpa_row(b, &S);
    rt_spv_for_end(b, &R);
}

/* cast_f32_to_f16: pairs (2p, 2p+1) packed via GLSL.std.450 PackHalf2x16 into u32 words.
 * Odd n preserves the upper 16 bits of the final u32 word without racing any other invocation. */
static inline void rt_spv_body_cast_f32_f16(RtSpvB *b) {
    uint32_t vx = rt_spv_ssbo(b, 0, 0), vy = rt_spv_ssbo(b, 1, 1);
    uint32_t u = b->t_u32, f = b->t_f32, bo = b->t_bool;
    uint32_t v2f = rt_spv_v2f32(b);
    rt_spv_push_block(b, 1u, 0u);
    rt_spv_fn_begin(b);
    uint32_t n = rt_spv_pc(b, 0);
    uint32_t npairs = rt_spv_op2(b, SpvOpShiftRightLogical, u, rt_spv_op2(b, SpvOpIAdd, u, n, rt_spv_cu(b, 1u)),
                                 rt_spv_cu(b, 1u));
    uint32_t f1_v = rt_spv_local(b, f);
    RtSpvFor L;
    uint32_t p = rt_spv_grid_loop(b, &L, npairs);
    uint32_t i0 = rt_spv_op2(b, SpvOpShiftLeftLogical, u, p, rt_spv_cu(b, 1u));
    uint32_t i1 = rt_spv_op2(b, SpvOpIAdd, u, i0, rt_spv_cu(b, 1u));
    uint32_t has1 = rt_spv_op2(b, SpvOpULessThan, bo, i1, n);
    uint32_t f0 = rt_spv_ldf(b, vx, i0);
    rt_spv_st(b, f1_v, rt_spv_cf(b, 0.0f));
    RtSpvIf H;
    rt_spv_if(b, &H, has1, false);
    rt_spv_st(b, f1_v, rt_spv_ldf(b, vx, i1));
    rt_spv_endif(b, &H);
    uint32_t vec = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpCompositeConstruct, 4, v2f, vec, f0, rt_spv_ld(b, f, f1_v));
    uint32_t packed = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpExtInst, 5, u, packed, b->glsl, (uint32_t)SpvGlslPackHalf2x16, vec);
    RtSpvIf W;
    rt_spv_if(b, &W, has1, true);
    rt_spv_stu(b, vy, p, packed);
    rt_spv_else(b, &W);
    uint32_t old_w = rt_spv_ldu(b, vy, p);
    uint32_t hi = rt_spv_op2(b, SpvOpBitwiseAnd, u, old_w, rt_spv_cu(b, 0xFFFF0000u));
    uint32_t lo = rt_spv_op2(b, SpvOpBitwiseAnd, u, packed, rt_spv_cu(b, 0x0000FFFFu));
    rt_spv_stu(b, vy, p, rt_spv_op2(b, SpvOpBitwiseOr, u, hi, lo));
    rt_spv_endif(b, &W);
    rt_spv_for_end(b, &L);
}

/* cast_f16_to_f32: unpacks u32 words (2xf16) via GLSL.std.450 UnpackHalf2x16; guards odd trailing lane. */
static inline void rt_spv_body_cast_f16_f32(RtSpvB *b) {
    uint32_t vx = rt_spv_ssbo(b, 0, 1), vy = rt_spv_ssbo(b, 1, 0);
    uint32_t u = b->t_u32, f = b->t_f32, bo = b->t_bool;
    uint32_t v2f = rt_spv_v2f32(b);
    rt_spv_push_block(b, 1u, 0u);
    rt_spv_fn_begin(b);
    uint32_t n = rt_spv_pc(b, 0);
    uint32_t npairs = rt_spv_op2(b, SpvOpShiftRightLogical, u, rt_spv_op2(b, SpvOpIAdd, u, n, rt_spv_cu(b, 1u)),
                                 rt_spv_cu(b, 1u));
    RtSpvFor L;
    uint32_t p = rt_spv_grid_loop(b, &L, npairs);
    uint32_t w = rt_spv_ldu(b, vx, p);
    uint32_t vec = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpExtInst, 5, v2f, vec, b->glsl, (uint32_t)SpvGlslUnpackHalf2x16, w);
    uint32_t f0 = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpCompositeExtract, 4, f, f0, vec, 0u);
    uint32_t f1 = rt_spv_id(b);
    rt_spv_ins(b, RT_SPV_SEC_FBODY, SpvOpCompositeExtract, 4, f, f1, vec, 1u);
    uint32_t i0 = rt_spv_op2(b, SpvOpShiftLeftLogical, u, p, rt_spv_cu(b, 1u));
    uint32_t i1 = rt_spv_op2(b, SpvOpIAdd, u, i0, rt_spv_cu(b, 1u));
    rt_spv_stf(b, vy, i0, f0);
    RtSpvIf H;
    rt_spv_if(b, &H, rt_spv_op2(b, SpvOpULessThan, bo, i1, n), false);
    rt_spv_stf(b, vy, i1, f1);
    rt_spv_endif(b, &H);
    rt_spv_for_end(b, &L);
}

/* copy_strided_f32: 3D strided f32 copy matching rt_metal_copy_strided_f32 (KV-cache append / permute). */
static inline void rt_spv_body_copy_strided(RtSpvB *b) {
    uint32_t vsrc = rt_spv_ssbo(b, 0, 0), vdst = rt_spv_ssbo(b, 1, 0);
    uint32_t u = b->t_u32;
    rt_spv_push_block(b, 9u, 0u);
    rt_spv_fn_begin(b);
    uint32_t n0 = rt_spv_pc(b, 0), n1 = rt_spv_pc(b, 1), n2 = rt_spv_pc(b, 2);
    uint32_t soff = rt_spv_pc(b, 3), ss0 = rt_spv_pc(b, 4), ss1 = rt_spv_pc(b, 5);
    uint32_t doff = rt_spv_pc(b, 6), ds0 = rt_spv_pc(b, 7), ds1 = rt_spv_pc(b, 8);
    uint32_t n12 = rt_spv_op2(b, SpvOpIMul, u, n1, n2);
    uint32_t total = rt_spv_op2(b, SpvOpIMul, u, n0, n12);
    RtSpvFor L;
    uint32_t idx = rt_spv_grid_loop(b, &L, total);
    uint32_t i0 = rt_spv_op2(b, SpvOpUDiv, u, idx, n12);
    uint32_t rem = rt_spv_op2(b, SpvOpISub, u, idx, rt_spv_op2(b, SpvOpIMul, u, i0, n12));
    uint32_t i1 = rt_spv_op2(b, SpvOpUDiv, u, rem, n2);
    uint32_t i2 = rt_spv_op2(b, SpvOpISub, u, rem, rt_spv_op2(b, SpvOpIMul, u, i1, n2));
    uint32_t si = rt_spv_op2(b, SpvOpIAdd, u,
                             rt_spv_op2(b, SpvOpIAdd, u, soff, rt_spv_op2(b, SpvOpIMul, u, i0, ss0)),
                             rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, i1, ss1), i2));
    uint32_t di = rt_spv_op2(b, SpvOpIAdd, u,
                             rt_spv_op2(b, SpvOpIAdd, u, doff, rt_spv_op2(b, SpvOpIMul, u, i0, ds0)),
                             rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, i1, ds1), i2));
    rt_spv_stf(b, vdst, di, rt_spv_ldf(b, vsrc, si));
    rt_spv_for_end(b, &L);
}

/* q4_g32_gemm: batched M-row Q4_G32 GEMM; bit-for-bit identical to q4_g32_gemv at M == 1. */
static inline void rt_spv_body_q4_gemm(RtSpvB *b) {
    uint32_t va = rt_spv_ssbo(b, 0, 0), vw = rt_spv_ssbo(b, 1, 1);
    uint32_t vs = rt_spv_ssbo(b, 2, 0), vc = rt_spv_ssbo(b, 3, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG);
    uint32_t f = b->t_f32, u = b->t_u32, bo = b->t_bool;
    rt_spv_push_block(b, 4u, 0u);
    rt_spv_fn_begin(b);
    uint32_t M = rt_spv_pc(b, 0), N = rt_spv_pc(b, 1), K = rt_spv_pc(b, 2), G = rt_spv_pc(b, 3);
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    uint32_t ng = rt_spv_op2(b, SpvOpUDiv, u, K, G);
    uint32_t half_k = rt_spv_op2(b, SpvOpShiftRightLogical, u, K, rt_spv_cu(b, 1u));
    uint32_t half_g = rt_spv_op2(b, SpvOpShiftRightLogical, u, G, rt_spv_cu(b, 1u));
    uint32_t total = rt_spv_op2(b, SpvOpIMul, u, M, N);
    RtSpvFor R, L;
    uint32_t r = rt_spv_group_loop(b, &R, total);
    uint32_t m = rt_spv_op2(b, SpvOpUDiv, u, r, N);
    uint32_t n = rt_spv_op2(b, SpvOpISub, u, r, rt_spv_op2(b, SpvOpIMul, u, m, N));
    uint32_t a_row = rt_spv_op2(b, SpvOpIMul, u, m, K);
    uint32_t acc = rt_spv_facc(b, rt_spv_cf(b, 0.0f));
    uint32_t g = rt_spv_lane_loop(b, &L, rt_spv_local(b, u), tid, ng);
    uint32_t wbase = rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, n, half_k), rt_spv_op2(b, SpvOpIMul, u, g, half_g));
    uint32_t abase = rt_spv_op2(b, SpvOpIAdd, u, a_row, rt_spv_op2(b, SpvOpIMul, u, g, G));
    uint32_t gd = rt_spv_q4_group(b, va, vw, wbase, abase, half_g);
    uint32_t sc = rt_spv_ldf(b, vs, rt_spv_op2(b, SpvOpIAdd, u, rt_spv_op2(b, SpvOpIMul, u, n, ng), g));
    rt_spv_st(b, acc, rt_spv_fma(b, gd, sc, rt_spv_ld(b, f, acc)));
    rt_spv_for_end(b, &L);
    uint32_t tot = rt_spv_wg_reduce(b, tid, arr, rt_spv_ld(b, f, acc), RT_SPV_RED_SUM);
    RtSpvIf I;
    rt_spv_if(b, &I, rt_spv_op2(b, SpvOpIEqual, bo, tid, rt_spv_cu(b, 0u)), false);
    rt_spv_stf(b, vc, r, tot);
    rt_spv_endif(b, &I);
    rt_spv_for_end(b, &R);
}

/* Emits kernel `k` as a complete SPIR-V 1.0 module (caller frees with rt_spv_module_free). */
static inline bool rt_spv_emit_kernel(int k, RtSpvModule *out) {
    const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
    if (!out) return false;
    out->words = NULL;
    out->nwords = 0;
    if (!ki) return false;
    RtSpvB *b = (RtSpvB *)calloc(1, sizeof(RtSpvB));
    if (!b) return false;
    rt_spv_begin(b);
    switch (k) {
    case RT_SPV_K_ADD:          rt_spv_body_elementwise(b, false); break;
    case RT_SPV_K_SWIGLU:       rt_spv_body_elementwise(b, true); break;
    case RT_SPV_K_RMSNORM:      rt_spv_body_rmsnorm(b); break;
    case RT_SPV_K_SOFTMAX:      rt_spv_body_softmax(b); break;
    case RT_SPV_K_ROPE:         rt_spv_body_rope(b); break;
    case RT_SPV_K_GEMM:         rt_spv_body_gemm(b); break;
    case RT_SPV_K_GEMV:         rt_spv_body_gemv(b, false); break;
    case RT_SPV_K_Q8_0_GEMV:    rt_spv_body_gemv(b, true); break;
    case RT_SPV_K_EMBED:        rt_spv_body_embed(b); break;
    case RT_SPV_K_Q4_G32_GEMV:  rt_spv_body_q4(b); break;
    case RT_SPV_K_SDPA:         rt_spv_body_sdpa(b); break;
    case RT_SPV_K_CAST_F32_F16: rt_spv_body_cast_f32_f16(b); break;
    case RT_SPV_K_CAST_F16_F32: rt_spv_body_cast_f16_f32(b); break;
    case RT_SPV_K_COPY_STRIDED: rt_spv_body_copy_strided(b); break;
    default:                    rt_spv_body_q4_gemm(b); break;
    }
    bool ok = rt_spv_finish(b, ki->lx, ki->ly, out);
    free(b);
    return ok;
}

/* ------------------------------------------------------------------------- */
/* Structural & semantic verifier                                             */
/* ------------------------------------------------------------------------- */

/* Logical module layout section of an opcode (SPIR-V 1.0 spec 2.4), or -1 if unsupported. */
static inline int rt_spv_op_section(uint32_t op) {
    switch (op) {
    case SpvOpCapability: return 0;
    case SpvOpExtension: return 1;
    case SpvOpExtInstImport: return 2;
    case SpvOpMemoryModel: return 3;
    case SpvOpEntryPoint: return 4;
    case SpvOpExecutionMode: return 5;
    case SpvOpName: case SpvOpMemberName: return 6;
    case SpvOpDecorate: case SpvOpMemberDecorate: return 7;
    case SpvOpTypeVoid: case SpvOpTypeBool: case SpvOpTypeInt: case SpvOpTypeFloat:
    case SpvOpTypeVector: case SpvOpTypeArray: case SpvOpTypeRuntimeArray: case SpvOpTypeStruct:
    case SpvOpTypePointer: case SpvOpTypeFunction: case SpvOpConstantTrue: case SpvOpConstantFalse:
    case SpvOpConstant: return 8;
    case SpvOpVariable: return 8; /* global, or first block of a function */
    case SpvOpFunction: case SpvOpFunctionParameter: case SpvOpFunctionEnd: return 9;
    case SpvOpLoad: case SpvOpStore: case SpvOpAccessChain:
    case SpvOpCompositeConstruct: case SpvOpCompositeExtract:
    case SpvOpExtInst: case SpvOpConvertSToF: case SpvOpConvertUToF: case SpvOpFNegate:
    case SpvOpIAdd: case SpvOpFAdd: case SpvOpISub: case SpvOpFSub: case SpvOpIMul: case SpvOpFMul:
    case SpvOpUDiv: case SpvOpFDiv: case SpvOpUMod: case SpvOpIsNan: case SpvOpIsInf:
    case SpvOpLogicalOr: case SpvOpLogicalAnd: case SpvOpLogicalNot: case SpvOpSelect:
    case SpvOpIEqual: case SpvOpINotEqual: case SpvOpUGreaterThanEqual: case SpvOpULessThan:
    case SpvOpFOrdEqual: case SpvOpFOrdLessThan: case SpvOpFOrdGreaterThan:
    case SpvOpShiftRightLogical: case SpvOpShiftRightArithmetic: case SpvOpShiftLeftLogical:
    case SpvOpBitwiseOr: case SpvOpBitwiseAnd: case SpvOpControlBarrier: case SpvOpLoopMerge: case SpvOpSelectionMerge:
    case SpvOpLabel: case SpvOpBranch: case SpvOpBranchConditional: case SpvOpReturn:
    case SpvOpUnreachable: return 10;
    default: return -1;
    }
}

/* Operand shape: whether the opcode has a result type and/or result id. */
static inline void rt_spv_op_shape(uint32_t op, bool *has_type, bool *has_result) {
    int sec = rt_spv_op_section(op);
    *has_type = false;
    *has_result = false;
    switch (op) {
    case SpvOpExtInstImport: case SpvOpTypeVoid: case SpvOpTypeBool: case SpvOpTypeInt:
    case SpvOpTypeFloat: case SpvOpTypeVector: case SpvOpTypeArray: case SpvOpTypeRuntimeArray:
    case SpvOpTypeStruct: case SpvOpTypePointer: case SpvOpTypeFunction: case SpvOpLabel:
        *has_result = true;
        return;
    case SpvOpStore: case SpvOpControlBarrier: case SpvOpLoopMerge: case SpvOpSelectionMerge:
    case SpvOpBranch: case SpvOpBranchConditional: case SpvOpReturn: case SpvOpUnreachable:
    case SpvOpFunctionEnd:
        return;
    default:
        break;
    }
    if (op == SpvOpConstant || op == SpvOpConstantTrue || op == SpvOpConstantFalse ||
        op == SpvOpVariable || op == SpvOpFunction || op == SpvOpFunctionParameter || sec == 10) {
        *has_type = true;
        *has_result = true;
    }
}

/* Marks which operand words (index >= 1) of instruction `ins` are id references. */
static inline void rt_spv_id_operands(const uint32_t *ins, uint32_t wc, uint8_t *is_id) {
    uint32_t op = ins[0] & 0xFFFFu;
    bool ht, hr;
    rt_spv_op_shape(op, &ht, &hr);
    memset(is_id, 0, wc);
    uint32_t first = 1u + (ht ? 1u : 0u) + (hr ? 1u : 0u);
    if (ht) is_id[1] = 1;
    switch (op) {
    case SpvOpDecorate: case SpvOpMemberDecorate: case SpvOpExecutionMode: case SpvOpName:
    case SpvOpMemberName:
        if (wc > 1) is_id[1] = 1;
        return;
    case SpvOpEntryPoint: {
        if (wc > 2) is_id[2] = 1;
        uint32_t i = 3;
        while (i < wc && (ins[i] >> 24) != 0u) ++i; /* skip literal name */
        for (++i; i < wc; ++i) is_id[i] = 1;
        return;
    }
    case SpvOpTypeInt: case SpvOpTypeFloat: case SpvOpConstant: case SpvOpCapability:
    case SpvOpExtension: case SpvOpExtInstImport: case SpvOpMemoryModel: case SpvOpReturn:
        return;
    case SpvOpTypeVector:
        if (wc > 2) is_id[2] = 1;
        return;
    case SpvOpTypePointer:
        if (wc > 3) is_id[3] = 1;
        return;
    case SpvOpVariable:
        if (wc > 4) is_id[4] = 1;
        return;
    case SpvOpFunction:
        if (wc > 4) is_id[4] = 1;
        return;
    case SpvOpCompositeExtract:
        if (wc > 3) is_id[3] = 1;
        return;
    case SpvOpExtInst:
        if (wc > 3) is_id[3] = 1;
        for (uint32_t i = 5; i < wc; ++i) is_id[i] = 1;
        return;
    case SpvOpLoopMerge:
        if (wc > 2) { is_id[1] = 1; is_id[2] = 1; }
        return;
    case SpvOpSelectionMerge:
        if (wc > 1) is_id[1] = 1;
        return;
    case SpvOpLoad: case SpvOpStore:
        for (uint32_t i = first; i < wc && i < first + (op == SpvOpStore ? 2u : 1u); ++i) is_id[i] = 1;
        return;
    default:
        for (uint32_t i = first; i < wc; ++i) is_id[i] = 1;
        return;
    }
}

static inline int rt_spv_fail(char *err, size_t errsz, size_t at, const char *msg) {
    if (err && errsz) snprintf(err, errsz, "word %zu: %s", at, msg);
    return -1;
}

/* Per-id metadata gathered by the verifier. */
typedef struct {
    uint32_t op;     /* defining opcode (0 = undefined) */
    uint32_t sc;     /* storage class for variables / pointers */
    uint32_t pointee;
    uint32_t decor;  /* bit0 Block, bit1 DescriptorSet, bit2 Binding, bit3 BuiltIn, bit4 ArrayStride, bit5 Offset(m0) */
    uint32_t nmembers, offset_mask;
    bool fn_local;
} RtSpvIdInfo;

/* Pass 1: header, word counts, section ordering, unique definitions and decoration bookkeeping. */
static inline int rt_spv_verify_layout(const uint32_t *w, size_t n, RtSpvIdInfo *ids, uint32_t bound,
                                       char *err, size_t errsz) {
    int last_sec = 0, n_mem = 0, n_entry = 0, n_cap = 0;
    bool in_fn = false;
    for (size_t at = 5; at < n;) {
        uint32_t wc = w[at] >> 16, op = w[at] & 0xFFFFu;
        if (wc == 0 || wc > n - at) return rt_spv_fail(err, errsz, at, "bad instruction word count");
        int sec = rt_spv_op_section(op);
        if (sec < 0) return rt_spv_fail(err, errsz, at, "unsupported opcode");
        if (op == SpvOpVariable && in_fn) sec = 10;
        if (sec < last_sec && !(sec >= 9 && last_sec >= 9)) return rt_spv_fail(err, errsz, at, "section order violation (spec 2.4)");
        if (sec == 10 && !in_fn) return rt_spv_fail(err, errsz, at, "function-body instruction outside function");
        if (op == SpvOpFunction) { if (in_fn) return rt_spv_fail(err, errsz, at, "nested OpFunction"); in_fn = true; }
        if (op == SpvOpFunctionEnd) { if (!in_fn) return rt_spv_fail(err, errsz, at, "unbalanced OpFunctionEnd"); in_fn = false; }
        if (op == SpvOpMemoryModel) ++n_mem;
        if (op == SpvOpEntryPoint) ++n_entry;
        if (op == SpvOpCapability) ++n_cap;
        last_sec = sec > last_sec ? sec : last_sec;
        bool ht, hr;
        rt_spv_op_shape(op, &ht, &hr);
        uint32_t ri = ht ? 2u : 1u;
        if (hr) {
            if (wc <= ri) return rt_spv_fail(err, errsz, at, "missing result id");
            uint32_t id = w[at + ri];
            if (id == 0 || id >= bound) return rt_spv_fail(err, errsz, at, "result id out of bound");
            if (ids[id].op != 0) return rt_spv_fail(err, errsz, at, "result id defined twice (SSA)");
            ids[id].op = op;
            ids[id].fn_local = in_fn;
            if (op == SpvOpTypePointer) {
                if (wc != 4u) return rt_spv_fail(err, errsz, at, "OpTypePointer must have 4 words");
                ids[id].sc = w[at + 2];
                ids[id].pointee = w[at + 3];
            }
            if (op == SpvOpVariable) {
                if (wc < 4u) return rt_spv_fail(err, errsz, at, "OpVariable missing storage class");
                ids[id].sc = w[at + 3];
                ids[id].pointee = w[at + 1];
            }
            if (op == SpvOpTypeStruct) ids[id].nmembers = wc - 2u;
        }
        if (op == SpvOpDecorate || op == SpvOpMemberDecorate) {
            uint32_t min_wc = (op == SpvOpDecorate) ? 3u : 4u;
            if (wc < min_wc) return rt_spv_fail(err, errsz, at, "truncated decoration instruction");
            uint32_t t = w[at + 1];
            if (t == 0 || t >= bound) return rt_spv_fail(err, errsz, at, "decoration target out of bound");
            uint32_t d = (op == SpvOpDecorate) ? w[at + 2] : w[at + 3];
            if (op == SpvOpDecorate) {
                if (d == SpvDecBlock) ids[t].decor |= 1u;
                if (d == SpvDecDescriptorSet) ids[t].decor |= 2u;
                if (d == SpvDecBinding) ids[t].decor |= 4u;
                if (d == SpvDecBuiltIn) ids[t].decor |= 8u;
                if (d == SpvDecArrayStride) ids[t].decor |= 16u;
            } else if (d == SpvDecOffset && w[at + 2] < 32u) {
                ids[t].offset_mask |= 1u << w[at + 2];
            }
        }
        at += wc;
    }
    if (in_fn) return rt_spv_fail(err, errsz, n, "missing OpFunctionEnd");
    if (n_mem != 1) return rt_spv_fail(err, errsz, 5, "exactly one OpMemoryModel required");
    if (n_entry < 1 || n_cap < 1) return rt_spv_fail(err, errsz, 5, "missing OpEntryPoint / OpCapability");
    return 0;
}

/* Pass 2: id references in bound and defined (function-local defs before use), blocks balanced. */
static inline int rt_spv_verify_flow(const uint32_t *w, size_t n, RtSpvIdInfo *ids, uint32_t bound,
                                     char *err, size_t errsz) {
    uint8_t is_id[64];
    bool *seen = (bool *)calloc(bound, sizeof(bool));
    if (!seen) return rt_spv_fail(err, errsz, 0, "verifier OOM");
    bool in_block = false, in_fn = false, first_block = false, need_term = false;
    int rc = 0;
    for (size_t at = 5; at < n && rc == 0;) {
        uint32_t wc = w[at] >> 16, op = w[at] & 0xFFFFu;
        if (wc > 64u) { rc = rt_spv_fail(err, errsz, at, "instruction too long"); break; }
        rt_spv_id_operands(w + at, wc, is_id);
        bool fwd_ok = (op == SpvOpBranch || op == SpvOpBranchConditional || op == SpvOpLoopMerge ||
                       op == SpvOpSelectionMerge || op == SpvOpEntryPoint || op == SpvOpExecutionMode ||
                       op == SpvOpDecorate || op == SpvOpMemberDecorate || op == SpvOpName);
        for (uint32_t i = 1; i < wc; ++i) {
            if (!is_id[i]) continue;
            uint32_t id = w[at + i];
            if (id == 0 || id >= bound) { rc = rt_spv_fail(err, errsz, at, "operand id out of bound"); break; }
            if (ids[id].op == 0) { rc = rt_spv_fail(err, errsz, at, "operand id never defined"); break; }
            bool is_label = ids[id].op == SpvOpLabel;
            if (is_label && op != SpvOpBranch && op != SpvOpBranchConditional && op != SpvOpLoopMerge &&
                op != SpvOpSelectionMerge) { rc = rt_spv_fail(err, errsz, at, "label used as value"); break; }
            if (!seen[id] && !fwd_ok) { rc = rt_spv_fail(err, errsz, at, "use before definition (SSA)"); break; }
        }
        if (rc) break;
        bool ht, hr;
        rt_spv_op_shape(op, &ht, &hr);
        if (hr) seen[w[at + (ht ? 2u : 1u)]] = true;
        if (op == SpvOpFunction) { in_fn = true; first_block = true; }
        else if (op == SpvOpLabel) {
            if (!in_fn || in_block) { rc = rt_spv_fail(err, errsz, at, "OpLabel inside open block"); break; }
            in_block = true; need_term = false;
        } else if (op == SpvOpFunctionEnd) {
            if (in_block) { rc = rt_spv_fail(err, errsz, at, "block not terminated before OpFunctionEnd"); break; }
            in_fn = false;
        } else if (in_fn && rt_spv_op_section(op) == 10 && op != SpvOpVariable) {
            first_block = false;
            if (!in_block) { rc = rt_spv_fail(err, errsz, at, "instruction outside a block"); break; }
            if (need_term && op != SpvOpBranch && op != SpvOpBranchConditional) {
                rc = rt_spv_fail(err, errsz, at, "merge instruction not followed by branch"); break;
            }
            need_term = (op == SpvOpLoopMerge || op == SpvOpSelectionMerge);
            if (op == SpvOpBranch || op == SpvOpBranchConditional || op == SpvOpReturn || op == SpvOpUnreachable) {
                in_block = false;
            }
        } else if (op == SpvOpVariable && in_fn) {
            if (!in_block || !first_block) { rc = rt_spv_fail(err, errsz, at, "Function OpVariable outside first block"); break; }
            if (wc < 4u || w[at + 3] != SpvSCFunction) { rc = rt_spv_fail(err, errsz, at, "non-Function OpVariable in function"); break; }
        }
        at += wc;
    }
    free(seen);
    return rc;
}

/* Pass 3: resource interface rules (StorageBuffer / PushConstant / Input builtins). */
static inline int rt_spv_verify_interface(const RtSpvIdInfo *ids, uint32_t bound, char *err, size_t errsz) {
    int n_pc = 0;
    for (uint32_t id = 1; id < bound; ++id) {
        if (ids[id].op != SpvOpVariable || ids[id].fn_local) continue;
        uint32_t pt = ids[id].pointee;
        if (pt == 0 || pt >= bound || ids[pt].op != SpvOpTypePointer) return rt_spv_fail(err, errsz, id, "variable type is not a pointer");
        uint32_t st = ids[pt].pointee;
        if (st == 0 || st >= bound) return rt_spv_fail(err, errsz, id, "pointer pointee out of bound");
        switch (ids[id].sc) {
        case SpvSCStorageBuffer:
            if ((ids[id].decor & 6u) != 6u) return rt_spv_fail(err, errsz, id, "SSBO missing DescriptorSet/Binding");
            if (ids[st].op != SpvOpTypeStruct || !(ids[st].decor & 1u) || !(ids[st].offset_mask & 1u))
                return rt_spv_fail(err, errsz, id, "SSBO struct missing Block/Offset");
            break;
        case SpvSCPushConstant: {
            ++n_pc;
            uint32_t need = ids[st].nmembers >= 32u ? 0xFFFFFFFFu : ((1u << ids[st].nmembers) - 1u);
            if (ids[st].op != SpvOpTypeStruct || !(ids[st].decor & 1u) || (ids[st].offset_mask & need) != need)
                return rt_spv_fail(err, errsz, id, "PushConstant block missing Block/Offset");
            break;
        }
        case SpvSCInput:
            if (!(ids[id].decor & 8u)) return rt_spv_fail(err, errsz, id, "Input variable without BuiltIn");
            break;
        case SpvSCWorkgroup:
            break;
        default:
            return rt_spv_fail(err, errsz, id, "unsupported global storage class");
        }
    }
    for (uint32_t id = 1; id < bound; ++id) {
        if (ids[id].op == SpvOpTypeRuntimeArray && !(ids[id].decor & 16u))
            return rt_spv_fail(err, errsz, id, "runtime array missing ArrayStride");
    }
    if (n_pc > 1) return rt_spv_fail(err, errsz, 0, "more than one PushConstant block");
    return 0;
}

/* Verifies a SPIR-V 1.0 compute module; returns 0 on success, -1 with a message in err. */
static inline int rt_spv_verify(const uint32_t *w, size_t n, char *err, size_t errsz) {
    if (err && errsz) err[0] = '\0';
    if (!w || n < 5u) return rt_spv_fail(err, errsz, 0, "module shorter than header");
    if (w[0] != RT_SPV_MAGIC) return rt_spv_fail(err, errsz, 0, "bad magic");
    if (w[1] != RT_SPV_VERSION) return rt_spv_fail(err, errsz, 1, "not SPIR-V 1.0");
    if (w[4] != 0u) return rt_spv_fail(err, errsz, 4, "reserved schema word not 0");
    uint32_t bound = w[3];
    if (bound < 2u || bound > (1u << 20)) return rt_spv_fail(err, errsz, 3, "bad id bound");
    RtSpvIdInfo *ids = (RtSpvIdInfo *)calloc(bound, sizeof(RtSpvIdInfo));
    if (!ids) return rt_spv_fail(err, errsz, 0, "verifier OOM");
    int rc = rt_spv_verify_layout(w, n, ids, bound, err, errsz);
    if (rc == 0) rc = rt_spv_verify_flow(w, n, ids, bound, err, errsz);
    if (rc == 0) rc = rt_spv_verify_interface(ids, bound, err, errsz);
    free(ids);
    return rc;
}

#endif /* ALIEN_ML_RT_VULKAN_SPIRV_H */
