#ifndef ALIEN_ML_RT_VULKAN_SPIRV_H
#define ALIEN_ML_RT_VULKAN_SPIRV_H

/* Zero-dependency SPIR-V 1.0 compute shader registry and structural verifier for rt_vulkan_ops.c.
 * All 15 compute shaders (add, swiglu, rmsnorm, softmax, rope, gemm, gemv, q8_0_gemv, embed,
 * q4_g32, sdpa, cast_f16, cast_f32, copy3d, q4_gemm) are emitted in Pure Alien
 * (ext/ml/kernels/emit_vulkan_spirv.aln; zero glslang/shaderc/offline .spv blobs). */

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
/* Pure-Alien SPIR-V 1.0 kernel overlay (ext/ml/kernels/emit_vulkan_spirv.aln)*/
/* ------------------------------------------------------------------------- */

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

#if defined(ALIEN_ML_HAVE_GENERATED_SPIRV)
#define RT_SPV_HAVE_GENERATED 1
#include "rt_vulkan_spirv_gen.h"

static inline bool rt_spv_copy_words(const uint32_t *src, size_t nwords, RtSpvModule *out) {
    if (!out || !src || nwords == 0u) return false;
    uint32_t *w = (uint32_t *)malloc(nwords * sizeof(uint32_t));
    if (!w) return false;
    memcpy(w, src, nwords * sizeof(uint32_t));
    out->words = w;
    out->nwords = nwords;
    return true;
}

/* Emits kernel `k` from Pure-Alien-generated SPIR-V 1.0 words (caller frees with rt_spv_module_free). */
static inline bool rt_spv_emit_kernel(int k, RtSpvModule *out) {
    if (!out) return false;
    out->words = NULL;
    out->nwords = 0;
    if (k < 0 || k >= RT_SPV_KERNEL_COUNT) return false;
    return rt_spv_copy_words(rt_spv_gen_words[k], rt_spv_gen_nwords[k], out);
}

#ifdef RT_SPV_EMIT_TEST_PROBES
static inline bool rt_spv_emit_probe(int kind, RtSpvModule *out) {
    if (!out) return false;
    out->words = NULL;
    out->nwords = 0;
    if (kind < 0 || kind >= 4) return false;
    return rt_spv_copy_words(rt_spv_gen_probe_words[kind], rt_spv_gen_probe_nwords[kind], out);
}
#endif
#else
static inline bool rt_spv_emit_kernel(int k, RtSpvModule *out) {
    (void)k;
    if (out) { out->words = NULL; out->nwords = 0; }
    return false;
}
#endif

/* ------------------------------------------------------------------------- */
/* Structural & semantic verifier                                             */
/* ------------------------------------------------------------------------- */

/* O(1) SPIR-V 1.0 spec 2.4 section and operand-shape lookup via Pure-Alien LUT. */
static inline int rt_spv_op_section(uint32_t op) {
#ifdef RT_SPV_HAVE_GENERATED
    uint8_t m = (op < 256u) ? rt_spv_gen_op_meta[op] : 15u;
    return (m & 15u) == 15u ? -1 : (int)(m & 15u);
#else
    (void)op; return -1;
#endif
}

static inline void rt_spv_op_shape(uint32_t op, bool *has_type, bool *has_result) {
#ifdef RT_SPV_HAVE_GENERATED
    uint8_t m = (op < 256u) ? rt_spv_gen_op_meta[op] : 0u;
    *has_type = (m & 16u) != 0u;
    *has_result = (m & 32u) != 0u;
#else
    (void)op; *has_type = false; *has_result = false;
#endif
}

/* Marks which operand words (index >= 1) of instruction `ins` are id references via Pure-Alien LUT. */
static inline void rt_spv_id_operands(const uint32_t *ins, uint32_t wc, uint8_t *is_id) {
    uint32_t op = ins[0] & 0xFFFFu;
    bool ht, hr;
    rt_spv_op_shape(op, &ht, &hr);
    memset(is_id, 0, wc);
    uint32_t first = 1u + (ht ? 1u : 0u) + (hr ? 1u : 0u);
    if (ht) is_id[1] = 1;
#ifdef RT_SPV_HAVE_GENERATED
    uint8_t mode = (op < 256u) ? rt_spv_gen_op_idmode[op] : 0u;
    if (mode == 1u) return;
    if (mode >= 2u && mode <= 5u) { if (wc > (uint32_t)(mode - 1u)) is_id[mode - 1u] = 1; return; }
    if (mode == 6u) { if (wc > 2u) { is_id[1] = 1; is_id[2] = 1; } return; }
    if (mode == 7u) { if (wc > 2u) is_id[2] = 1; uint32_t i = 3u; while (i < wc && (ins[i] >> 24) != 0u) ++i; for (++i; i < wc; ++i) is_id[i] = 1; return; }
    if (mode == 8u) { if (wc > 3u) is_id[3] = 1; for (uint32_t i = 5u; i < wc; ++i) is_id[i] = 1; return; }
    if (mode == 9u || mode == 10u) { for (uint32_t i = first; i < wc && i < first + (mode == 10u ? 2u : 1u); ++i) is_id[i] = 1; return; }
    for (uint32_t i = first; i < wc; ++i) is_id[i] = 1;
#else
    (void)first;
#endif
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
