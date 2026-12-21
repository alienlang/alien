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
/* Structural & semantic verifier (Typed Alien-S: vulkan_spirv_leaves.aln)   */
/* ------------------------------------------------------------------------- */

static inline int rt_spv_fail(char *err, size_t errsz, size_t at, const char *msg) {
    if (err && errsz) snprintf(err, errsz, "word %zu: %s", at, msg);
    return -1;
}

/* O(1) SPIR-V 1.0 operand-shape lookup via Pure-Alien LUT (also used by SPIR-V interpreter tests). */
static inline void rt_spv_op_shape(uint32_t op, bool *has_type, bool *has_result) {
#ifdef RT_SPV_HAVE_GENERATED
    uint8_t m = (op < 256u) ? rt_spv_gen_op_meta[op] : 0u;
    *has_type = (m & 16u) != 0u; *has_result = (m & 32u) != 0u;
#else
    (void)op; *has_type = false; *has_result = false;
#endif
}

#ifdef RT_SPV_HAVE_GENERATED
/* Freestanding Typed Alien-S SPIR-V 1.0 verifier leaves (ext/ml/kernels/vulkan_spirv_leaves.aln). */
extern int64_t spv_as_verify_layout(const uint8_t *words, int64_t wbytes, uint8_t *ids, int64_t ibytes,
                                    const uint8_t *lut, int64_t lbytes);
extern int64_t spv_as_verify_flow(const uint8_t *words, int64_t wbytes, uint8_t *ids, int64_t ibytes,
                                  const uint8_t *lut, int64_t lbytes);
extern int64_t spv_as_verify_interface(const uint8_t *ids, int64_t ibytes);
extern int64_t spv_as_vk_type_rank(int64_t t);
extern int64_t spv_as_vk_embed_ids_ok(const uint8_t *ids, int64_t ibytes, int64_t t_cnt, int64_t vocab, int64_t kind);
extern int64_t spv_as_vk_sdpa_shape(const uint8_t *args, int64_t abytes, uint8_t *out, int64_t obytes);
extern int64_t spv_as_vk_copy3d_check(const uint8_t *params, int64_t pbytes, uint8_t *out, int64_t obytes);

static inline int rt_spv_map_err(int64_t rc, char *err, size_t errsz) {
    if (rc == 0) return 0;
    static const char *const msgs[37] = {
        "ok",
        "bad instruction word count", "unsupported opcode", "section order violation (spec 2.4)",
        "function-body instruction outside function", "nested OpFunction", "unbalanced OpFunctionEnd",
        "missing result id", "result id out of bound", "result id defined twice (SSA)",
        "OpTypePointer must have 4 words", "OpVariable missing storage class",
        "truncated decoration instruction", "decoration target out of bound",
        "missing OpFunctionEnd", "exactly one OpMemoryModel required", "missing OpEntryPoint / OpCapability",
        "instruction too long", "operand id out of bound", "operand id never defined",
        "label used as value", "use before definition (SSA)", "OpLabel inside open block",
        "block not terminated before OpFunctionEnd", "instruction outside a block",
        "merge instruction not followed by branch", "Function OpVariable outside first block",
        "non-Function OpVariable in function", "variable type is not a pointer",
        "pointer pointee out of bound", "SSBO missing DescriptorSet/Binding",
        "SSBO struct missing Block/Offset", "PushConstant block missing Block/Offset",
        "Input variable without BuiltIn", "unsupported global storage class",
        "runtime array missing ArrayStride", "more than one PushConstant block"
    };
    uint32_t code = (uint32_t)((uint64_t)rc >> 32), at = (uint32_t)(rc & 0xFFFFFFFFu);
    return rt_spv_fail(err, errsz, (size_t)at, (code > 0u && code < 37u) ? msgs[code] : "verifier error");
}

static inline int rt_spv_verify_layout(const uint32_t *w, size_t n, uint8_t *ids, uint32_t bound,
                                       const uint8_t lut[512], char *err, size_t errsz) {
    return rt_spv_map_err(spv_as_verify_layout((const uint8_t *)w, (int64_t)(n * 4u),
                                               ids, (int64_t)((size_t)bound * 32u), lut, 512), err, errsz);
}

static inline int rt_spv_verify_flow(const uint32_t *w, size_t n, uint8_t *ids, uint32_t bound,
                                     const uint8_t lut[512], char *err, size_t errsz) {
    return rt_spv_map_err(spv_as_verify_flow((const uint8_t *)w, (int64_t)(n * 4u),
                                             ids, (int64_t)((size_t)bound * 32u), lut, 512), err, errsz);
}

static inline int rt_spv_verify_interface(const uint8_t *ids, uint32_t bound, char *err, size_t errsz) {
    return rt_spv_map_err(spv_as_verify_interface(ids, (int64_t)((size_t)bound * 32u)), err, errsz);
}
#endif

/* Verifies a SPIR-V 1.0 compute module; returns 0 on success, -1 with a message in err. */
static inline int rt_spv_verify(const uint32_t *w, size_t n, char *err, size_t errsz) {
    if (err && errsz) err[0] = '\0';
    if (!w || n < 5u) return rt_spv_fail(err, errsz, 0, "module shorter than header");
    if (n > (1u << 26)) return rt_spv_fail(err, errsz, 0, "module exceeds verifier word limit");
    if (w[0] != RT_SPV_MAGIC) return rt_spv_fail(err, errsz, 0, "bad magic");
    if (w[1] != RT_SPV_VERSION) return rt_spv_fail(err, errsz, 1, "not SPIR-V 1.0");
    if (w[4] != 0u) return rt_spv_fail(err, errsz, 4, "reserved schema word not 0");
    uint32_t bound = w[3];
    if (bound < 2u || bound > (1u << 20)) return rt_spv_fail(err, errsz, 3, "bad id bound");
#ifdef RT_SPV_HAVE_GENERATED
    uint8_t *ids = (uint8_t *)calloc((size_t)bound, 32u);
    if (!ids) return rt_spv_fail(err, errsz, 0, "verifier OOM");
    uint8_t lut[512];
    memcpy(lut, rt_spv_gen_op_meta, 256u);
    memcpy(lut + 256u, rt_spv_gen_op_idmode, 256u);
    int rc = rt_spv_verify_layout(w, n, ids, bound, lut, err, errsz);
    if (rc == 0) rc = rt_spv_verify_flow(w, n, ids, bound, lut, err, errsz);
    if (rc == 0) rc = rt_spv_verify_interface(ids, bound, err, errsz);
    free(ids);
    return rc;
#else
    return rt_spv_fail(err, errsz, 0, "SPIR-V verifier requires ALIEN_ML_HAVE_GENERATED_SPIRV");
#endif
}

#endif /* ALIEN_ML_RT_VULKAN_SPIRV_H */
