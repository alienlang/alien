/* -------------------------------------------------------------------------
 * M13 Vulkan compute backend driver (tests/ml/m13_vulkan_ml_test.aln).
 *
 *  1. Emits all 8 SPIR-V kernels from ext/ml/rt_vulkan_spirv.h and checks
 *     them with the built-in structural verifier (plus mutation tests that
 *     the verifier must reject).
 *  2. Executes the ACTUAL emitted SPIR-V words with a reference CPU
 *     interpreter (cooperative workgroup scheduling with barrier uniformity,
 *     workgroup / storage-buffer race detection, bounds and uninitialised
 *     read checks) and compares every output against an FP64 reference.
 *  3. Checks the host API failure contract (no loader -> UNAVAILABLE, NULL /
 *     forged handles) and, when a Vulkan 1.1 device exists, runs the same
 *     cases live through rt_vulkan_ops.c (VULKAN_SKIP_NO_DEVICE otherwise).
 *
 * Usage: m13_vulkan_driver [--dump-spv DIR] [--loader PATH] [--require-live]
 * Build: cc -std=c11 -O2 -I. -Iext/ml tests/ml/fixtures/m13_vulkan_driver.c ext/ml/rt_vulkan_ops.c -ldl -lm
 * ------------------------------------------------------------------------- */

#include "rt_vulkan_ops.h"
#include "rt_vulkan_spirv.h"

#include <float.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_failures = 0;
static int g_checks = 0;

#define CHECK(cond, ...) do { \
    ++g_checks; \
    if (!(cond)) { ++g_failures; printf("[FAIL] "); printf(__VA_ARGS__); printf("\n"); } \
} while (0)

/* ========================================================================= */
/* Reference SPIR-V interpreter                                              */
/* ========================================================================= */

enum { IT_NONE = 0, IT_VOID, IT_BOOL, IT_INT, IT_FLOAT, IT_VEC, IT_ARR, IT_RTARR, IT_STRUCT, IT_PTR, IT_FN };
enum { REG_SB = 1, REG_PC, REG_WG, REG_FN, REG_IN };
#define IT_MAX_MEM 16
#define IT_MAX_BIND 8
#define IT_STEP_LIMIT 200000000ull

typedef struct {
    uint32_t w[3];
} IV;

typedef struct {
    uint8_t kind;
    uint32_t elem, count, sc, stride, size, nmem;
    uint32_t mem[IT_MAX_MEM], moff[IT_MAX_MEM];
} ITType;

typedef struct {
    const uint32_t *w;
    size_t n;
    uint32_t bound;
    ITType *ty;
    uint32_t *rtype;
    IV *init;
    uint32_t *label_off, *binding, *builtin, *fslot, *wg_off;
    uint32_t fn_start, n_fvar, wg_bytes, glsl, lsz[3];
} IMod;

typedef struct {
    uint8_t *data;
    size_t bytes;
    uint32_t *writer; /* last writing invocation + 1 per word */
    uint32_t *reader; /* first reading invocation + 1, UINT32_MAX when several */
} ISb;

typedef struct {
    uint32_t pc;
    int state; /* 0 run, 1 barrier, 2 done */
    IV *val;
    uint32_t *fmem;
    uint8_t *finit;
    uint32_t lid[3], gid[3], lin;
} IInv;

typedef struct {
    IMod *m;
    ISb sb[IT_MAX_BIND];
    uint32_t nsb;
    const uint8_t *pc;
    uint32_t pc_bytes;
    uint32_t ngroups[3], wgid[3];
    uint8_t *wg_mem;
    uint32_t *wg_wep, *wg_winv, *wg_rep, *wg_rinv;
    uint32_t epoch;
    uint64_t steps;
    char err[256];
    int fault;
} IDisp;

static void it_fault(IDisp *d, const char *msg, uint32_t at) {
    if (d->fault) return;
    d->fault = 1;
    snprintf(d->err, sizeof(d->err), "%s (word %u)", msg, at);
}

static void imod_free(IMod *m) {
    free(m->ty); free(m->rtype); free(m->init); free(m->label_off);
    free(m->binding); free(m->builtin); free(m->fslot); free(m->wg_off);
    memset(m, 0, sizeof(*m));
}

static uint32_t it_type_size(IMod *m, uint32_t t) {
    ITType *ty = &m->ty[t];
    switch (ty->kind) {
    case IT_BOOL: case IT_INT: case IT_FLOAT: return 4u;
    case IT_VEC: return 4u * ty->count;
    case IT_ARR: return ty->count * it_type_size(m, ty->elem);
    default: return 0u;
    }
}

/* Records one type-declaration instruction into the type table. */
static void imod_type(IMod *m, const uint32_t *ins, uint32_t wc) {
    uint32_t op = ins[0] & 0xFFFFu, id = ins[1];
    ITType *t = &m->ty[id];
    switch (op) {
    case SpvOpTypeVoid: t->kind = IT_VOID; break;
    case SpvOpTypeBool: t->kind = IT_BOOL; break;
    case SpvOpTypeInt: t->kind = IT_INT; break;
    case SpvOpTypeFloat: t->kind = IT_FLOAT; break;
    case SpvOpTypeVector: t->kind = IT_VEC; t->elem = ins[2]; t->count = ins[3]; break;
    case SpvOpTypeArray: t->kind = IT_ARR; t->elem = ins[2]; t->count = m->init[ins[3]].w[0]; break;
    case SpvOpTypeRuntimeArray: t->kind = IT_RTARR; t->elem = ins[2]; break;
    case SpvOpTypeStruct:
        t->kind = IT_STRUCT;
        t->nmem = wc - 2u > IT_MAX_MEM ? IT_MAX_MEM : wc - 2u;
        for (uint32_t i = 0; i < t->nmem; ++i) t->mem[i] = ins[2 + i];
        break;
    case SpvOpTypePointer: t->kind = IT_PTR; t->sc = ins[2]; t->elem = ins[3]; break;
    case SpvOpTypeFunction: t->kind = IT_FN; break;
    default: break;
    }
}

/* Records decorations the interpreter needs (strides, offsets, bindings, builtins). */
static void imod_decor(IMod *m, const uint32_t *ins, uint32_t wc) {
    uint32_t op = ins[0] & 0xFFFFu;
    if (op == SpvOpDecorate && wc >= 4) {
        if (ins[2] == SpvDecArrayStride) m->ty[ins[1]].stride = ins[3];
        if (ins[2] == SpvDecBinding) m->binding[ins[1]] = ins[3];
        if (ins[2] == SpvDecBuiltIn) m->builtin[ins[1]] = ins[3];
    } else if (op == SpvOpMemberDecorate && wc >= 5 && ins[3] == SpvDecOffset && ins[2] < IT_MAX_MEM) {
        m->ty[ins[1]].moff[ins[2]] = ins[4];
    }
}

/* Records a variable and seeds its pointer value in the per-invocation template. */
static void imod_var(IMod *m, const uint32_t *ins, bool in_fn) {
    uint32_t pt = ins[1], id = ins[2], sc = ins[3];
    m->rtype[id] = pt;
    IV *v = &m->init[id];
    if (in_fn) {
        m->fslot[id] = m->n_fvar++;
        v->w[0] = REG_FN; v->w[1] = m->fslot[id]; v->w[2] = 0;
    } else if (sc == SpvSCStorageBuffer) {
        v->w[0] = REG_SB; v->w[1] = UINT32_MAX; v->w[2] = 0; /* binding patched after parse */
    } else if (sc == SpvSCPushConstant) {
        v->w[0] = REG_PC; v->w[1] = 0; v->w[2] = 0;
    } else if (sc == SpvSCWorkgroup) {
        uint32_t sz = it_type_size(m, m->ty[pt].elem);
        v->w[0] = REG_WG; v->w[1] = 0; v->w[2] = m->wg_bytes;
        m->wg_off[id] = m->wg_bytes;
        m->wg_bytes += sz;
    } else if (sc == SpvSCInput) {
        v->w[0] = REG_IN; v->w[1] = UINT32_MAX; v->w[2] = 0;
    }
}

/* Parses a verified module into interpreter tables. Returns false on unsupported content. */
static bool imod_parse(IMod *m, const uint32_t *w, size_t n) {
    memset(m, 0, sizeof(*m));
    if (n < 5 || w[0] != RT_SPV_MAGIC) return false;
    m->w = w;
    m->n = n;
    m->bound = w[3];
    uint32_t B = m->bound;
    m->ty = (ITType *)calloc(B, sizeof(ITType));
    m->rtype = (uint32_t *)calloc(B, sizeof(uint32_t));
    m->init = (IV *)calloc(B, sizeof(IV));
    m->label_off = (uint32_t *)calloc(B, sizeof(uint32_t));
    m->binding = (uint32_t *)calloc(B, sizeof(uint32_t));
    m->builtin = (uint32_t *)calloc(B, sizeof(uint32_t));
    m->fslot = (uint32_t *)calloc(B, sizeof(uint32_t));
    m->wg_off = (uint32_t *)calloc(B, sizeof(uint32_t));
    if (!m->ty || !m->rtype || !m->init || !m->label_off || !m->binding || !m->builtin || !m->fslot || !m->wg_off)
        return false;
    bool in_fn = false;
    for (size_t at = 5; at < n;) {
        uint32_t wc = w[at] >> 16, op = w[at] & 0xFFFFu;
        const uint32_t *ins = w + at;
        if (wc == 0 || at + wc > n) return false;
        bool ht, hr;
        rt_spv_op_shape(op, &ht, &hr);
        if (ht && hr) m->rtype[ins[2]] = ins[1];
        if (op >= SpvOpTypeVoid && op <= SpvOpTypeFunction) imod_type(m, ins, wc);
        else if (op == SpvOpConstant) m->init[ins[2]].w[0] = ins[3];
        else if (op == SpvOpDecorate || op == SpvOpMemberDecorate) imod_decor(m, ins, wc);
        else if (op == SpvOpVariable) imod_var(m, ins, in_fn);
        else if (op == SpvOpExtInstImport) m->glsl = ins[1];
        else if (op == SpvOpExecutionMode && wc >= 6 && ins[2] == SpvExecModeLocalSize) {
            m->lsz[0] = ins[3]; m->lsz[1] = ins[4]; m->lsz[2] = ins[5];
        } else if (op == SpvOpFunction) { in_fn = true; m->fn_start = (uint32_t)(at + wc); }
        else if (op == SpvOpFunctionEnd) in_fn = false;
        else if (op == SpvOpLabel) m->label_off[ins[1]] = (uint32_t)at;
        at += wc;
    }
    for (uint32_t id = 1; id < B; ++id) {
        if (m->init[id].w[0] == REG_SB && m->rtype[id] != 0 && m->ty[m->rtype[id]].kind == IT_PTR) m->init[id].w[1] = m->binding[id];
        if (m->init[id].w[0] == REG_IN && m->rtype[id] != 0 && m->ty[m->rtype[id]].kind == IT_PTR) m->init[id].w[1] = m->builtin[id];
    }
    return m->fn_start != 0 && m->lsz[0] * m->lsz[1] * m->lsz[2] > 0 && m->lsz[0] * m->lsz[1] * m->lsz[2] <= 1024u;
}

/* Storage-buffer access with bounds, alignment and cross-invocation race checks. */
static bool it_sb_access(IDisp *d, IInv *inv, IV p, bool write, uint32_t *data, uint32_t at) {
    if (p.w[1] >= d->nsb || !d->sb[p.w[1]].data) { it_fault(d, "access to unbound storage buffer", at); return false; }
    ISb *s = &d->sb[p.w[1]];
    if ((p.w[2] & 3u) != 0 || (uint64_t)p.w[2] + 4u > s->bytes) { it_fault(d, "storage buffer access out of bounds", at); return false; }
    uint32_t wi = p.w[2] >> 2;
    uint32_t me = inv->lin + 1u;
    if (s->writer[wi] != 0 && s->writer[wi] != me) { it_fault(d, "storage buffer race between invocations", at); return false; }
    if (write) {
        if (s->reader[wi] != 0 && s->reader[wi] != me) { it_fault(d, "storage buffer write-after-read race", at); return false; }
        s->writer[wi] = me;
        memcpy(s->data + p.w[2], data, 4);
    } else {
        s->reader[wi] = (s->reader[wi] == 0 || s->reader[wi] == me) ? me : UINT32_MAX;
        memcpy(data, s->data + p.w[2], 4);
    }
    return true;
}

/* Workgroup-memory access with barrier-epoch race detection and uninitialised-read checks. */
static bool it_wg_access(IDisp *d, IInv *inv, IV p, bool write, uint32_t *data, uint32_t at) {
    if ((p.w[2] & 3u) != 0 || (uint64_t)p.w[2] + 4u > d->m->wg_bytes) { it_fault(d, "workgroup access out of bounds", at); return false; }
    uint32_t wi = p.w[2] >> 2, me = inv->lin + 1u;
    if (d->wg_wep[wi] == d->epoch && d->wg_winv[wi] != me) { it_fault(d, "workgroup memory race (missing barrier)", at); return false; }
    if (write) {
        if (d->wg_rep[wi] == d->epoch && d->wg_rinv[wi] != me) { it_fault(d, "workgroup write-after-read race", at); return false; }
        d->wg_wep[wi] = d->epoch;
        d->wg_winv[wi] = me;
        memcpy(d->wg_mem + p.w[2], data, 4);
    } else {
        if (d->wg_wep[wi] == 0) { it_fault(d, "read of uninitialised workgroup memory", at); return false; }
        if (d->wg_rep[wi] != d->epoch) { d->wg_rep[wi] = d->epoch; d->wg_rinv[wi] = me; }
        else if (d->wg_rinv[wi] != me) d->wg_rinv[wi] = UINT32_MAX;
        memcpy(data, d->wg_mem + p.w[2], 4);
    }
    return true;
}

/* Loads or stores through pointer `p` (scalar, or uvec3 for Input builtins). */
static bool it_mem(IDisp *d, IInv *inv, IV p, bool write, IV *v, uint32_t at) {
    switch (p.w[0]) {
    case REG_SB: return it_sb_access(d, inv, p, write, &v->w[0], at);
    case REG_WG: return it_wg_access(d, inv, p, write, &v->w[0], at);
    case REG_PC:
        if (write) { it_fault(d, "store to push constant", at); return false; }
        if ((uint64_t)p.w[2] + 4u > d->pc_bytes) { it_fault(d, "push constant read out of range", at); return false; }
        memcpy(&v->w[0], d->pc + p.w[2], 4);
        return true;
    case REG_FN:
        if (write) { inv->fmem[p.w[1]] = v->w[0]; inv->finit[p.w[1]] = 1; return true; }
        if (!inv->finit[p.w[1]]) { it_fault(d, "read of uninitialised Function variable", at); return false; }
        v->w[0] = inv->fmem[p.w[1]];
        return true;
    case REG_IN:
        if (write) { it_fault(d, "store to Input builtin", at); return false; }
        for (int c = 0; c < 3; ++c) {
            switch (p.w[1]) {
            case SpvBIGlobalInvocationId: v->w[c] = inv->gid[c]; break;
            case SpvBILocalInvocationId: v->w[c] = inv->lid[c]; break;
            case SpvBIWorkgroupId: v->w[c] = d->wgid[c]; break;
            case SpvBINumWorkgroups: v->w[c] = d->ngroups[c]; break;
            default: it_fault(d, "unsupported builtin", at); return false;
            }
        }
        return true;
    default:
        it_fault(d, "load/store through non-pointer", at);
        return false;
    }
}

/* OpAccessChain: walks struct members (Offset) and arrays (ArrayStride, default 4). */
static bool it_access_chain(IDisp *d, IInv *inv, const uint32_t *ins, uint32_t wc, uint32_t at) {
    IMod *m = d->m;
    IV p = inv->val[ins[3]];
    uint32_t pt = m->rtype[ins[3]];
    if (pt == 0 || m->ty[pt].kind != IT_PTR) { it_fault(d, "access chain base is not a pointer", at); return false; }
    uint32_t t = m->ty[pt].elem;
    uint64_t off = p.w[2];
    for (uint32_t i = 4; i < wc; ++i) {
        uint32_t idx = inv->val[ins[i]].w[0];
        ITType *ty = &m->ty[t];
        if (ty->kind == IT_STRUCT) {
            if (idx >= ty->nmem) { it_fault(d, "struct member index out of range", at); return false; }
            off += ty->moff[idx];
            t = ty->mem[idx];
        } else if (ty->kind == IT_ARR || ty->kind == IT_RTARR) {
            if (ty->kind == IT_ARR && idx >= ty->count) { it_fault(d, "array index out of range", at); return false; }
            off += (uint64_t)idx * (ty->stride ? ty->stride : 4u);
            t = ty->elem;
        } else {
            it_fault(d, "access chain into scalar", at);
            return false;
        }
    }
    uint32_t rt = ins[1];
    if (m->ty[rt].kind != IT_PTR || m->ty[rt].elem != t) { it_fault(d, "access chain result type mismatch", at); return false; }
    if (off > UINT32_MAX) { it_fault(d, "access chain offset overflow", at); return false; }
    p.w[2] = (uint32_t)off;
    inv->val[ins[2]] = p;
    return true;
}

/* When set, float ALU operands and results flush subnormals to signed zero (Adreno / Mali FTZ + DAZ). */
static bool g_ftz = false;

static float it_flush(float f) { return (g_ftz && fpclassify(f) == FP_SUBNORMAL) ? copysignf(0.0f, f) : f; }
static float it_f(IInv *inv, uint32_t id) { float f; memcpy(&f, &inv->val[id].w[0], 4); return it_flush(f); }
static void it_setf(IInv *inv, uint32_t id, float f) { f = it_flush(f); memcpy(&inv->val[id].w[0], &f, 4); }

/* IEEE division without relying on host float-divide-by-zero behaviour (UBSan trap safe). */
static float it_fdiv(float a, float b) {
    if (b == 0.0f) {
        if (isnan(a) || a == 0.0f) return NAN;
        return (signbit(a) != signbit(b)) ? -INFINITY : INFINITY;
    }
    return a / b;
}

/* IEEE-754 binary32 -> binary16 (round-to-nearest-even) for PackHalf2x16 reference. */
static uint16_t it_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, 4);
    uint32_t s = (u >> 16) & 0x8000u;
    uint32_t e = (u >> 23) & 0xFFu;
    uint32_t m = u & 0x7FFFFFu;
    if (e == 255u) return (uint16_t)(s | 0x7C00u | (m ? (0x0200u | (m >> 13)) : 0u));
    int32_t ue = (int32_t)e - 127 + 15;
    if (ue >= 31) return (uint16_t)(s | 0x7C00u);
    if (ue <= 0) {
        if (ue < -10) return (uint16_t)s;
        uint32_t sig = m | 0x800000u;
        uint32_t sh = (uint32_t)(14 - ue);
        uint32_t half = 1u << (sh - 1u);
        uint32_t q = sig >> sh;
        uint32_t rem = sig & ((1u << sh) - 1u);
        if (rem > half || (rem == half && (q & 1u))) q++;
        return (uint16_t)(s | q);
    }
    uint32_t q = m >> 13, rem = m & 0x1FFFu;
    if (rem > 0x1000u || (rem == 0x1000u && (q & 1u))) {
        q++;
        if (q == 0x400u) { q = 0; ue++; }
    }
    if (ue >= 31) return (uint16_t)(s | 0x7C00u);
    return (uint16_t)(s | ((uint32_t)ue << 10) | q);
}

/* IEEE-754 binary16 -> binary32 for UnpackHalf2x16 reference. */
static float it_f16_to_f32(uint16_t h) {
    uint32_t s = ((uint32_t)(h & 0x8000u)) << 16;
    uint32_t e = (h >> 10) & 0x1Fu, m = h & 0x3FFu, out;
    if (e == 0u) {
        if (m == 0u) out = s;
        else {
            int32_t exp = -14;
            while ((m & 0x400u) == 0u) { m <<= 1; exp--; }
            out = s | ((uint32_t)(exp + 127) << 23) | ((m & 0x3FFu) << 13);
        }
    } else if (e == 31u) {
        out = s | 0x7F800000u | (m ? (0x400000u | (m << 13)) : 0u);
    } else {
        out = s | ((e + 112u) << 23) | (m << 13);
    }
    float f;
    memcpy(&f, &out, 4);
    return f;
}

/* GLSL.std.450 extended instructions used by the emitter. */
static bool it_ext(IDisp *d, IInv *inv, const uint32_t *ins, uint32_t wc, uint32_t at) {
    if (ins[3] != d->m->glsl) { it_fault(d, "unknown extended instruction set", at); return false; }
    uint32_t r = ins[2];
    if (ins[4] == SpvGlslPackHalf2x16) {
        if (wc < 6) { it_fault(d, "truncated PackHalf2x16", at); return false; }
        float f0, f1;
        memcpy(&f0, &inv->val[ins[5]].w[0], 4);
        memcpy(&f1, &inv->val[ins[5]].w[1], 4);
        uint16_t h0 = it_f32_to_f16(it_flush(f0)), h1 = it_f32_to_f16(it_flush(f1));
        inv->val[r].w[0] = (uint32_t)h0 | ((uint32_t)h1 << 16);
        return true;
    }
    if (ins[4] == SpvGlslUnpackHalf2x16) {
        if (wc < 6) { it_fault(d, "truncated UnpackHalf2x16", at); return false; }
        uint32_t u = inv->val[ins[5]].w[0];
        float f0 = it_flush(it_f16_to_f32((uint16_t)(u & 0xFFFFu)));
        float f1 = it_flush(it_f16_to_f32((uint16_t)(u >> 16)));
        memcpy(&inv->val[r].w[0], &f0, 4);
        memcpy(&inv->val[r].w[1], &f1, 4);
        return true;
    }
    float x = it_f(inv, ins[5]);
    switch (ins[4]) {
    case SpvGlslFAbs: it_setf(inv, r, fabsf(x)); return true;
    case SpvGlslExp: it_setf(inv, r, expf(x)); return true;
    case SpvGlslSqrt: it_setf(inv, r, sqrtf(x)); return true;
    case SpvGlslInverseSqrt: it_setf(inv, r, it_fdiv(1.0f, sqrtf(x))); return true;
    case SpvGlslFMax: if (wc < 7) break; it_setf(inv, r, fmaxf(x, it_f(inv, ins[6]))); return true;
    case SpvGlslFma: if (wc < 8) break; it_setf(inv, r, fmaf(x, it_f(inv, ins[6]), it_f(inv, ins[7]))); return true;
    default: break;
    }
    it_fault(d, "unsupported GLSL.std.450 instruction", at);
    return false;
}

/* Integer and float arithmetic / comparison / logic instructions (result id = ins[2]). */
static bool it_alu(IDisp *d, IInv *inv, uint32_t op, const uint32_t *ins, uint32_t at) {
    uint32_t r = ins[2];
    uint32_t a = inv->val[ins[3]].w[0];
    uint32_t b = (ins[0] >> 16) > 4 ? inv->val[ins[4]].w[0] : 0u;
    float fa = it_f(inv, ins[3]);
    float fb = (ins[0] >> 16) > 4 ? it_f(inv, ins[4]) : 0.0f;
    uint32_t *o = &inv->val[r].w[0];
    switch (op) {
    case SpvOpIAdd: *o = a + b; return true;
    case SpvOpISub: *o = a - b; return true;
    case SpvOpIMul: *o = a * b; return true;
    case SpvOpUDiv: if (b == 0) break; *o = a / b; return true;
    case SpvOpUMod: if (b == 0) break; *o = a % b; return true;
    case SpvOpShiftRightLogical: if (b >= 32) break; *o = a >> b; return true;
    case SpvOpShiftLeftLogical: if (b >= 32) break; *o = a << b; return true;
    case SpvOpShiftRightArithmetic: if (b >= 32) break; *o = (uint32_t)((int32_t)a < 0 ? ~(~a >> b) : (a >> b)); return true;
    case SpvOpBitwiseOr: *o = a | b; return true;
    case SpvOpBitwiseAnd: *o = a & b; return true;
    case SpvOpFAdd: it_setf(inv, r, fa + fb); return true;
    case SpvOpFSub: it_setf(inv, r, fa - fb); return true;
    case SpvOpFMul: it_setf(inv, r, fa * fb); return true;
    case SpvOpFDiv: it_setf(inv, r, it_fdiv(fa, fb)); return true;
    case SpvOpFNegate: it_setf(inv, r, -fa); return true;
    case SpvOpConvertUToF: it_setf(inv, r, (float)a); return true;
    case SpvOpConvertSToF: it_setf(inv, r, (float)(int32_t)a); return true;
    case SpvOpIsNan: *o = isnan(fa) ? 1u : 0u; return true;
    case SpvOpIsInf: *o = isinf(fa) ? 1u : 0u; return true;
    case SpvOpLogicalOr: *o = (a | b) ? 1u : 0u; return true;
    case SpvOpLogicalAnd: *o = (a && b) ? 1u : 0u; return true;
    case SpvOpLogicalNot: *o = a ? 0u : 1u; return true;
    case SpvOpIEqual: *o = a == b; return true;
    case SpvOpINotEqual: *o = a != b; return true;
    case SpvOpULessThan: *o = a < b; return true;
    case SpvOpUGreaterThanEqual: *o = a >= b; return true;
    case SpvOpFOrdEqual: *o = fa == fb; return true;
    case SpvOpFOrdLessThan: *o = fa < fb; return true;
    case SpvOpFOrdGreaterThan: *o = fa > fb; return true;
    default: it_fault(d, "unsupported opcode", at); return false;
    }
    it_fault(d, "integer divide by zero / oversized shift", at);
    return false;
}

/* Executes one instruction of `inv`; returns false when the invocation must yield. */
static bool it_step(IDisp *d, IInv *inv) {
    const uint32_t *w = d->m->w;
    uint32_t at = inv->pc;
    if (at >= d->m->n) { it_fault(d, "pc out of module", at); return false; }
    const uint32_t *ins = w + at;
    uint32_t wc = ins[0] >> 16, op = ins[0] & 0xFFFFu;
    if (wc == 0) { it_fault(d, "zero word count", at); return false; }
    inv->pc += wc;
    switch (op) {
    case SpvOpLabel: case SpvOpLoopMerge: case SpvOpSelectionMerge: case SpvOpVariable: return true;
    case SpvOpBranch: inv->pc = d->m->label_off[ins[1]]; return true;
    case SpvOpBranchConditional: inv->pc = d->m->label_off[inv->val[ins[1]].w[0] ? ins[2] : ins[3]]; return true;
    case SpvOpReturn: inv->state = 2; return false;
    case SpvOpControlBarrier: inv->state = 1; return false;
    case SpvOpLoad: return it_mem(d, inv, inv->val[ins[3]], false, &inv->val[ins[2]], at);
    case SpvOpStore: return it_mem(d, inv, inv->val[ins[1]], true, &inv->val[ins[2]], at);
    case SpvOpAccessChain: return it_access_chain(d, inv, ins, wc, at);
    case SpvOpCompositeConstruct:
        if (wc < 4 || wc - 3u > 3u) { it_fault(d, "unsupported composite construct", at); return false; }
        for (uint32_t i = 3; i < wc; ++i) inv->val[ins[2]].w[i - 3u] = inv->val[ins[i]].w[0];
        return true;
    case SpvOpCompositeExtract:
        if (wc != 5 || ins[4] > 2) { it_fault(d, "unsupported composite extract", at); return false; }
        inv->val[ins[2]].w[0] = inv->val[ins[3]].w[ins[4]];
        return true;
    case SpvOpSelect:
        inv->val[ins[2]] = inv->val[inv->val[ins[3]].w[0] ? ins[4] : ins[5]];
        return true;
    case SpvOpExtInst: return it_ext(d, inv, ins, wc, at);
    case SpvOpFunctionEnd: it_fault(d, "fell off the end of the function", at); return false;
    default: return it_alu(d, inv, op, ins, at);
    }
}

/* Runs one workgroup with cooperative scheduling between barriers. */
static void it_run_group(IDisp *d, IInv *invs, uint32_t ninv) {
    IMod *m = d->m;
    for (uint32_t i = 0; i < ninv; ++i) {
        IInv *v = &invs[i];
        memcpy(v->val, m->init, m->bound * sizeof(IV));
        memset(v->finit, 0, m->n_fvar ? m->n_fvar : 1u);
        v->pc = m->fn_start;
        v->state = 0;
        v->lid[0] = i % m->lsz[0];
        v->lid[1] = (i / m->lsz[0]) % m->lsz[1];
        v->lid[2] = i / (m->lsz[0] * m->lsz[1]);
        for (int c = 0; c < 3; ++c) v->gid[c] = d->wgid[c] * m->lsz[c] + v->lid[c];
        v->lin = ((d->wgid[2] * d->ngroups[1] + d->wgid[1]) * d->ngroups[0] + d->wgid[0]) * ninv + i;
    }
    memset(d->wg_wep, 0, (m->wg_bytes / 4u + 1u) * sizeof(uint32_t));
    memset(d->wg_rep, 0, (m->wg_bytes / 4u + 1u) * sizeof(uint32_t));
    d->epoch = 1;
    for (;;) {
        uint32_t done = 0, waiting = 0, bar_pc = 0;
        for (uint32_t i = 0; i < ninv && !d->fault; ++i) {
            IInv *v = &invs[i];
            while (v->state == 0 && !d->fault) {
                if (++d->steps > IT_STEP_LIMIT) { it_fault(d, "step limit exceeded (non-terminating loop?)", v->pc); break; }
                if (!it_step(d, v)) break;
            }
        }
        if (d->fault) return;
        for (uint32_t i = 0; i < ninv; ++i) {
            if (invs[i].state == 2) ++done;
            if (invs[i].state == 1) {
                if (waiting == 0) bar_pc = invs[i].pc;
                else if (invs[i].pc != bar_pc) { it_fault(d, "invocations wait at different barriers (non-uniform)", invs[i].pc); return; }
                ++waiting;
            }
        }
        if (done == ninv) return;
        if (done != 0) { it_fault(d, "barrier reached by only part of the workgroup", bar_pc); return; }
        for (uint32_t i = 0; i < ninv; ++i) invs[i].state = 0;
        d->epoch++;
    }
}

typedef struct {
    void *data;
    size_t bytes;
} IBind;

/* Dispatches module `mod` over (gx, gy, 1) workgroups against host buffers; returns 0 or -1 (err). */
static int it_dispatch(const RtSpvModule *mod, const IBind *binds, uint32_t nbind, const uint32_t *pc,
                       uint32_t pc_words, uint32_t gx, uint32_t gy, char *err, size_t errsz) {
    IMod m;
    IDisp d;
    memset(&d, 0, sizeof(d));
    int rc = -1;
    if (!imod_parse(&m, mod->words, mod->nwords)) {
        snprintf(err, errsz, "interpreter could not parse module");
        imod_free(&m);
        return -1;
    }
    uint32_t ninv = m.lsz[0] * m.lsz[1] * m.lsz[2];
    IInv *invs = (IInv *)calloc(ninv, sizeof(IInv));
    uint32_t wgw = m.wg_bytes / 4u + 1u;
    d.m = &m;
    d.pc = (const uint8_t *)pc;
    d.pc_bytes = pc_words * 4u;
    d.ngroups[0] = gx; d.ngroups[1] = gy; d.ngroups[2] = 1;
    d.wg_mem = (uint8_t *)calloc(wgw, 4);
    d.wg_wep = (uint32_t *)calloc(wgw, 4); d.wg_winv = (uint32_t *)calloc(wgw, 4);
    d.wg_rep = (uint32_t *)calloc(wgw, 4); d.wg_rinv = (uint32_t *)calloc(wgw, 4);
    bool ok = invs && d.wg_mem && d.wg_wep && d.wg_winv && d.wg_rep && d.wg_rinv && nbind <= IT_MAX_BIND;
    for (uint32_t i = 0; ok && i < ninv; ++i) {
        invs[i].val = (IV *)calloc(m.bound, sizeof(IV));
        invs[i].fmem = (uint32_t *)calloc(m.n_fvar + 1u, sizeof(uint32_t));
        invs[i].finit = (uint8_t *)calloc(m.n_fvar + 1u, 1);
        ok = invs[i].val && invs[i].fmem && invs[i].finit;
    }
    d.nsb = nbind;
    for (uint32_t i = 0; ok && i < nbind; ++i) {
        d.sb[i].data = (uint8_t *)binds[i].data;
        d.sb[i].bytes = binds[i].bytes;
        for (uint32_t j = 0; j < i; ++j) { /* aliased bindings share one race shadow */
            if (binds[j].data == binds[i].data) { d.sb[i].writer = d.sb[j].writer; d.sb[i].reader = d.sb[j].reader; }
        }
        if (!d.sb[i].writer) {
            d.sb[i].writer = (uint32_t *)calloc(binds[i].bytes / 4u + 1u, sizeof(uint32_t));
            d.sb[i].reader = (uint32_t *)calloc(binds[i].bytes / 4u + 1u, sizeof(uint32_t));
        }
        ok = d.sb[i].writer != NULL && d.sb[i].reader != NULL;
    }
    if (ok) {
        for (uint32_t y = 0; y < gy && !d.fault; ++y) {
            for (uint32_t x = 0; x < gx && !d.fault; ++x) {
                d.wgid[0] = x; d.wgid[1] = y; d.wgid[2] = 0;
                it_run_group(&d, invs, ninv);
            }
        }
        rc = d.fault ? -1 : 0;
        if (d.fault) snprintf(err, errsz, "%s", d.err);
    } else {
        snprintf(err, errsz, "interpreter OOM");
    }
    for (uint32_t i = 0; invs && i < ninv; ++i) { free(invs[i].val); free(invs[i].fmem); free(invs[i].finit); }
    for (uint32_t i = 0; i < nbind && i < IT_MAX_BIND; ++i) {
        bool shared = false;
        for (uint32_t j = 0; j < i; ++j) shared |= (d.sb[j].writer == d.sb[i].writer);
        if (!shared) { free(d.sb[i].writer); free(d.sb[i].reader); }
    }
    free(invs); free(d.wg_mem); free(d.wg_wep); free(d.wg_winv); free(d.wg_rep); free(d.wg_rinv);
    imod_free(&m);
    return rc;
}

/* ========================================================================= */
/* Backends: interpreter (always) and live Vulkan (when a device exists)     */
/* ========================================================================= */

typedef enum { BK_INTERP = 0, BK_LIVE = 1 } Backend;

static RtSpvModule g_mod[RT_SPV_KERNEL_COUNT];
static RtVulkanCtx *g_ctx = NULL;
static uint32_t g_group_cap = 65535u;

static uint32_t groups_for(uint64_t need) {
    if (need == 0) return 1u;
    return need > g_group_cap ? g_group_cap : (uint32_t)need;
}

/* Runs kernel k on the interpreter with buffers bound in order. */
static int interp_kernel(int k, IBind *b, const uint32_t *pc, uint32_t gx, uint32_t gy) {
    char err[256];
    const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
    int rc = it_dispatch(&g_mod[k], b, ki->nbind, pc, ki->pc_words, gx, gy, err, sizeof(err));
    if (rc != 0) printf("[FAIL] interpreter %s: %s\n", ki->name, err);
    return rc;
}

typedef struct {
    uint64_t h[4];
    int n;
} LiveBufs;

/* Allocates + uploads host arrays into live device buffers (aliases reuse the earlier handle). */
static bool live_bufs(LiveBufs *lb, void *const *ptrs, const size_t *bytes, int n) {
    lb->n = 0;
    for (int i = 0; i < n; ++i) {
        lb->h[i] = 0;
        for (int j = 0; j < i; ++j) if (ptrs[j] == ptrs[i]) lb->h[i] = lb->h[j];
        if (lb->h[i]) continue;
        if (rt_vulkan_alloc(g_ctx, bytes[i], &lb->h[i]) != RT_VULKAN_OK) return false;
        lb->n = i + 1;
        if (rt_vulkan_upload(g_ctx, lb->h[i], ptrs[i], bytes[i]) != RT_VULKAN_OK) return false;
    }
    lb->n = n;
    return true;
}

static void live_release(LiveBufs *lb, void *const *ptrs, int n) {
    for (int i = 0; i < n && i < lb->n; ++i) {
        bool dup = false;
        for (int j = 0; j < i; ++j) dup |= (ptrs[j] == ptrs[i]);
        if (!dup && lb->h[i]) rt_vulkan_free(g_ctx, lb->h[i]);
    }
}

/* Shared runner: binds host arrays, dispatches kernel k on the chosen backend, downloads output `out_i`. */
static int run_op(Backend bk, int k, void *const *ptrs, const size_t *bytes, int n, int out_i,
                  const uint32_t *pc, uint32_t gx, uint32_t gy, uint32_t a0, uint32_t a1, uint32_t a2,
                  uint32_t a3, uint32_t a4, float fe) {
    if (bk == BK_INTERP) {
        IBind b[4];
        /* Devices bind whole (>= 16 B rounded) allocations; model the minimal 4-byte word rounding. */
        for (int i = 0; i < n; ++i) { b[i].data = ptrs[i]; b[i].bytes = (bytes[i] + 3u) & ~(size_t)3u; }
        return interp_kernel(k, b, pc, gx, gy);
    }
    LiveBufs lb;
    RtVulkanStatus st = RT_VULKAN_ERR_OOM;
    if (live_bufs(&lb, ptrs, bytes, n)) {
        switch (k) {
        case RT_SPV_K_ADD: st = rt_vulkan_add_f32(g_ctx, lb.h[0], lb.h[1], lb.h[2], a0); break;
        case RT_SPV_K_SWIGLU: st = rt_vulkan_swiglu_f32(g_ctx, lb.h[0], lb.h[1], lb.h[2], a0); break;
        case RT_SPV_K_RMSNORM: st = rt_vulkan_rmsnorm_f32(g_ctx, lb.h[0], a2 ? lb.h[1] : 0u, lb.h[2], a0, a1, fe); break;
        case RT_SPV_K_SOFTMAX: st = rt_vulkan_softmax_f32(g_ctx, lb.h[0], lb.h[1], a0, a1); break;
        case RT_SPV_K_ROPE: st = rt_vulkan_rope_f32(g_ctx, lb.h[0], lb.h[1], lb.h[2], lb.h[3], a0, a1, a2, a3 != 0); break;
        case RT_SPV_K_GEMM: st = rt_vulkan_gemm_f32(g_ctx, lb.h[0], lb.h[1], lb.h[2], a0, a1, a2, a3 != 0, a4 != 0); break;
        case RT_SPV_K_GEMV: st = rt_vulkan_gemv_f32(g_ctx, lb.h[0], lb.h[1], lb.h[2], a0, a1, a2 != 0); break;
        case RT_SPV_K_CAST_F32_F16: st = rt_vulkan_cast_f32_to_f16(g_ctx, lb.h[0], lb.h[1], a0); break;
        case RT_SPV_K_CAST_F16_F32: st = rt_vulkan_cast_f16_to_f32(g_ctx, lb.h[0], lb.h[1], a0); break;
        case RT_SPV_K_Q4_G32_GEMV: st = rt_vulkan_q4_g32_gemv(g_ctx, lb.h[0], lb.h[1], lb.h[2], lb.h[3], a0, a1, a2); break;
        case RT_SPV_K_Q4_G32_GEMM: st = rt_vulkan_q4_g32_gemm(g_ctx, lb.h[0], lb.h[1], lb.h[2], lb.h[3], a0, a1, a2, a3); break;
        default: st = rt_vulkan_q8_0_gemv(g_ctx, lb.h[0], lb.h[1], lb.h[2], lb.h[3], a0, a1); break;
        }
        if (st == RT_VULKAN_OK) st = rt_vulkan_download(g_ctx, lb.h[out_i], ptrs[out_i], bytes[out_i]);
    }
    if (st != RT_VULKAN_OK) printf("[FAIL] live %s: status %d (%s)\n", rt_vulkan_kernel_name(k), (int)st, rt_vulkan_last_error(g_ctx));
    live_release(&lb, ptrs, n);
    return st == RT_VULKAN_OK ? 0 : -1;
}

/* ========================================================================= */
/* Deterministic inputs and comparisons                                      */
/* ========================================================================= */

static uint64_t g_rng = 0x9E3779B97F4A7C15ull;

static float frand(float lo, float hi) {
    g_rng ^= g_rng << 13; g_rng ^= g_rng >> 7; g_rng ^= g_rng << 17;
    double u = (double)(g_rng >> 11) / 9007199254740992.0;
    return (float)(lo + (hi - lo) * u);
}

static float *falloc(size_t n) {
    float *p = (float *)calloc(n ? n : 1u, sizeof(float));
    if (!p) { printf("[FAIL] host OOM\n"); exit(2); }
    return p;
}

static void fill(float *p, size_t n, float lo, float hi) {
    for (size_t i = 0; i < n; ++i) p[i] = frand(lo, hi);
}

/* Compares got (f32) to ref (f64) with |err| <= atol + rtol*|ref|; NaN / Inf must match exactly. */
static int cmp_out(const char *what, const float *got, const double *ref, size_t n, double rtol, double atol) {
    int bad = 0;
    for (size_t i = 0; i < n; ++i) {
        double g = (double)got[i], r = ref[i];
        bool ok;
        if (isnan(r)) ok = isnan(g);
        else if (isinf(r)) ok = (g == r);
        else ok = !isnan(g) && !isinf(g) && fabs(g - r) <= atol + rtol * fabs(r);
        if (!ok) {
            if (bad < 4) printf("  %s[%zu]: got %.9g ref %.9g\n", what, i, g, r);
            ++bad;
        }
    }
    CHECK(bad == 0, "%s: %d / %zu elements outside tolerance", what, bad, n);
    return bad;
}

/* Dot-product style comparison: |err| <= tol * mag[i] + 1e-30 where mag = sum |a_k * b_k|. */
static int cmp_dot(const char *what, const float *got, const double *ref, const double *mag, size_t n, double tol) {
    int bad = 0;
    for (size_t i = 0; i < n; ++i) {
        double g = (double)got[i];
        bool ok = !isnan(g) && fabs(g - ref[i]) <= tol * mag[i] + 1e-30;
        if (!ok) {
            if (bad < 4) printf("  %s[%zu]: got %.9g ref %.9g mag %.3g\n", what, i, g, ref[i], mag[i]);
            ++bad;
        }
    }
    CHECK(bad == 0, "%s: %d / %zu elements outside tolerance", what, bad, n);
    return bad;
}

static const char *bk_name(Backend bk) { return bk == BK_LIVE ? "live" : "interp"; }

/* ========================================================================= */
/* Kernel test cases (shared by the interpreter and the live backend)        */
/* ========================================================================= */

static const float k_specials[] = { NAN, INFINITY, -INFINITY, 0.0f, -0.0f, 88.7f, -88.7f, 100.0f, -100.0f,
                                    1e-30f, 3.0e38f, -3.0e38f };
#define N_SPECIALS (sizeof(k_specials) / sizeof(k_specials[0]))

static void t_add(Backend bk, uint32_t n, bool alias) {
    float *a = falloc(n), *b = falloc(n), *c = falloc(n), *a0 = falloc(n);
    fill(a, n, -1e3f, 1e3f);
    fill(b, n, -1e3f, 1e3f);
    for (uint32_t i = 0; i < n && i < N_SPECIALS; ++i) a[i] = k_specials[i];
    if (n > 2) b[1] = -INFINITY; /* +Inf + -Inf = NaN */
    memcpy(a0, a, n * sizeof(float));
    float *out = alias ? a : c;
    void *ptrs[3] = { a, b, out };
    size_t bytes[3] = { n * 4u, n * 4u, n * 4u };
    uint32_t pc[1] = { n };
    int rc = run_op(bk, RT_SPV_K_ADD, ptrs, bytes, 3, 2, pc, groups_for((n + 63u) / 64u), 1, n, 0, 0, 0, 0, 0.0f);
    CHECK(rc == 0, "%s add n=%u alias=%d dispatch", bk_name(bk), n, (int)alias);
    int bad = 0;
    for (uint32_t i = 0; rc == 0 && i < n; ++i) {
        float r = a0[i] + b[i];
        bool same = (isnan(r) && isnan(out[i])) || memcmp(&r, &out[i], 4) == 0;
        if (bk == BK_LIVE && !same) same = fabsf(out[i] - r) <= 1e-37f; /* devices may flush denormals */
        if (!same && bad++ < 4) printf("  add[%u]: got %.9g ref %.9g\n", i, out[i], r);
    }
    CHECK(bad == 0, "%s add n=%u alias=%d: bit-exact IEEE sum (%d mismatches)", bk_name(bk), n, (int)alias, bad);
    free(a); free(b); free(c); free(a0);
}

static double ref_silu(double x) {
    if (isnan(x)) return x;
    if (isinf(x)) return x < 0 ? 0.0 : x;
    return x / (1.0 + exp(-x));
}

static void t_swiglu(Backend bk, uint32_t n) {
    float *g = falloc(n), *u = falloc(n), *o = falloc(n);
    double *ref = (double *)calloc(n ? n : 1u, sizeof(double));
    fill(g, n, -20.0f, 20.0f);
    fill(u, n, -3.0f, 3.0f);
    for (uint32_t i = 0; i < n && i < N_SPECIALS; ++i) g[i] = k_specials[i];
    for (uint32_t i = 0; i < n; ++i) {
        double r = ref_silu((double)g[i]) * (double)u[i];
        ref[i] = fabs(r) > FLT_MAX ? copysign(INFINITY, r) : r; /* FP32 result saturates to +-Inf */
    }
    void *ptrs[3] = { g, u, o };
    size_t bytes[3] = { n * 4u, n * 4u, n * 4u };
    uint32_t pc[1] = { n };
    int rc = run_op(bk, RT_SPV_K_SWIGLU, ptrs, bytes, 3, 2, pc, groups_for((n + 63u) / 64u), 1, n, 0, 0, 0, 0, 0.0f);
    CHECK(rc == 0, "%s swiglu n=%u dispatch", bk_name(bk), n);
    if (rc == 0) {
        char what[64];
        snprintf(what, sizeof(what), "%s swiglu n=%u", bk_name(bk), n);
        cmp_out(what, o, ref, n, 5e-5, 1e-30);
    }
    free(g); free(u); free(o); free(ref);
}

/* FP64 RMSNorm reference: y = x / sqrt(mean(x^2) + eps) [* w]. */
static void ref_rmsnorm(const float *x, const float *w, double *y, uint32_t rows, uint32_t D, float eps) {
    for (uint32_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (uint32_t j = 0; j < D; ++j) ss += (double)x[(size_t)r * D + j] * (double)x[(size_t)r * D + j];
        double inv = 1.0 / sqrt(ss / (double)D + (double)eps);
        for (uint32_t j = 0; j < D; ++j) {
            double v = (double)x[(size_t)r * D + j] * inv;
            y[(size_t)r * D + j] = w ? v * (double)w[j] : v;
        }
    }
}

/* mode 0: random; 1: huge rows (sum of squares overflows FP32); 2: NaN row + zero row;
 * 3 / 4: max|x| = 1e38 / 3e38 (> 2^126, so an unscaled 1/max|x| is subnormal and FTZ would flush it). */
static void t_rmsnorm(Backend bk, uint32_t rows, uint32_t D, bool has_w, int mode, bool alias) {
    size_t n = (size_t)rows * D;
    float *x = falloc(n), *w = falloc(D), *y = falloc(n), *x0 = falloc(n);
    double *ref = (double *)calloc(n ? n : 1u, sizeof(double));
    float eps = 1e-6f;
    fill(x, n, -2.0f, 2.0f);
    fill(w, D, 0.5f, 1.5f);
    if (mode == 1) for (size_t i = 0; i < n; ++i) x[i] *= 1e30f;
    if (mode == 3 || mode == 4) {
        float amax = mode == 3 ? 1.0e38f : 3.0e38f;
        for (size_t i = 0; i < n; ++i) x[i] *= amax * 0.5f;
        for (uint32_t r = 0; r < rows && D > 0; ++r) x[(size_t)r * D + (r % D)] = (r & 1u) ? -amax : amax;
    }
    if (mode == 2 && rows >= 2) {
        x[D / 2] = NAN;
        for (uint32_t j = 0; j < D; ++j) x[(size_t)D + j] = 0.0f;
    }
    memcpy(x0, x, n * sizeof(float));
    ref_rmsnorm(x0, has_w ? w : NULL, ref, rows, D, eps);
    float *out = alias ? x : y;
    void *ptrs[3] = { x, w, out };
    size_t bytes[3] = { n * 4u, (size_t)D * 4u, n * 4u };
    uint32_t pc[4] = { rows, D, 0u, has_w ? 1u : 0u };
    memcpy(&pc[2], &eps, 4);
    int rc = run_op(bk, RT_SPV_K_RMSNORM, ptrs, bytes, 3, 2, pc, groups_for(rows), 1, rows, D, has_w, 0, 0, eps);
    CHECK(rc == 0, "%s rmsnorm %ux%u dispatch", bk_name(bk), rows, D);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s%s rmsnorm %ux%u w=%d mode=%d alias=%d", bk_name(bk), g_ftz ? "-ftz" : "", rows, D,
                 (int)has_w, mode, (int)alias);
        cmp_out(what, out, ref, n, 3e-5, 1e-6);
    }
    free(x); free(w); free(y); free(x0); free(ref);
}

/* FP64 softmax reference with the NaN / +Inf / all -Inf -> NaN row contract. */
static void ref_softmax(const float *x, double *y, uint32_t rows, uint32_t D) {
    for (uint32_t r = 0; r < rows; ++r) {
        const float *xr = x + (size_t)r * D;
        double m = -INFINITY;
        bool bad = false;
        for (uint32_t j = 0; j < D; ++j) {
            if (isnan(xr[j])) bad = true;
            else if (xr[j] > m) m = xr[j];
        }
        if (bad || isinf(m)) {
            for (uint32_t j = 0; j < D; ++j) y[(size_t)r * D + j] = NAN;
            continue;
        }
        double s = 0.0;
        for (uint32_t j = 0; j < D; ++j) s += exp((double)xr[j] - m);
        for (uint32_t j = 0; j < D; ++j) y[(size_t)r * D + j] = exp((double)xr[j] - m) / s;
    }
}

static void t_softmax(Backend bk, uint32_t rows, uint32_t D, bool specials, bool alias) {
    size_t n = (size_t)rows * D;
    float *x = falloc(n), *y = falloc(n), *x0 = falloc(n);
    double *ref = (double *)calloc(n ? n : 1u, sizeof(double));
    fill(x, n, -10.0f, 10.0f);
    if (specials && rows >= 6 && D >= 3) {
        x[0] = NAN;                                               /* row 0: NaN -> NaN row */
        x[D] = INFINITY;                                          /* row 1: +Inf -> NaN row */
        for (uint32_t j = 0; j < D; ++j) x[2 * (size_t)D + j] = -INFINITY; /* row 2: all -Inf */
        x[3 * (size_t)D] = -INFINITY;                             /* row 3: one -Inf -> 0 */
        for (uint32_t j = 0; j < D; ++j) x[4 * (size_t)D + j] += 1000.0f; /* row 4: large shift */
        for (uint32_t j = 0; j < D; ++j) x[5 * (size_t)D + j] = 3.0e38f;  /* row 5: uniform huge */
    }
    memcpy(x0, x, n * sizeof(float));
    ref_softmax(x0, ref, rows, D);
    float *out = alias ? x : y;
    void *ptrs[2] = { x, out };
    size_t bytes[2] = { n * 4u, n * 4u };
    uint32_t pc[2] = { rows, D };
    int rc = run_op(bk, RT_SPV_K_SOFTMAX, ptrs, bytes, 2, 1, pc, groups_for(rows), 1, rows, D, 0, 0, 0, 0.0f);
    CHECK(rc == 0, "%s softmax %ux%u dispatch", bk_name(bk), rows, D);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s softmax %ux%u specials=%d alias=%d", bk_name(bk), rows, D, (int)specials, (int)alias);
        cmp_out(what, out, ref, n, 5e-5, 1e-12);
    }
    free(x); free(y); free(x0); free(ref);
}

/* FP64 NeoX half-split RoPE reference. */
static void ref_rope(const float *x, const float *c, const float *s, double *y, uint32_t rows, uint32_t S,
                     uint32_t D, bool bwd) {
    uint32_t h = D / 2u;
    for (uint32_t r = 0; r < rows; ++r) {
        for (uint32_t k = 0; k < h; ++k) {
            double x1 = x[(size_t)r * D + k], x2 = x[(size_t)r * D + h + k];
            double cs = c[(size_t)(r % S) * h + k], sn = s[(size_t)(r % S) * h + k];
            y[(size_t)r * D + k] = bwd ? x1 * cs + x2 * sn : x1 * cs - x2 * sn;
            y[(size_t)r * D + h + k] = bwd ? x2 * cs - x1 * sn : x1 * sn + x2 * cs;
        }
    }
}

static void t_rope(Backend bk, uint32_t rows, uint32_t S, uint32_t D, bool bwd, bool alias) {
    size_t n = (size_t)rows * D, nh = (size_t)S * (D / 2u);
    float *x = falloc(n), *y = falloc(n), *x0 = falloc(n), *cs = falloc(nh), *sn = falloc(nh);
    double *ref = (double *)calloc(n ? n : 1u, sizeof(double));
    fill(x, n, -3.0f, 3.0f);
    for (uint32_t p = 0; p < S; ++p) {
        for (uint32_t k = 0; k < D / 2u; ++k) {
            double th = (double)p * pow(10000.0, -2.0 * (double)k / (double)D);
            cs[(size_t)p * (D / 2u) + k] = (float)cos(th);
            sn[(size_t)p * (D / 2u) + k] = (float)sin(th);
        }
    }
    memcpy(x0, x, n * sizeof(float));
    ref_rope(x0, cs, sn, ref, rows, S, D, bwd);
    float *out = alias ? x : y;
    void *ptrs[4] = { x, cs, sn, out };
    size_t bytes[4] = { n * 4u, nh * 4u, nh * 4u, n * 4u };
    uint32_t pc[4] = { rows, S, D, bwd ? 1u : 0u };
    uint64_t pairs = (uint64_t)rows * (D / 2u);
    int rc = run_op(bk, RT_SPV_K_ROPE, ptrs, bytes, 4, 3, pc, groups_for((pairs + 63u) / 64u), 1, rows, S, D, bwd, 0, 0.0f);
    CHECK(rc == 0, "%s rope %ux%u S=%u dispatch", bk_name(bk), rows, D, S);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s rope %ux%u S=%u bwd=%d alias=%d", bk_name(bk), rows, D, S, (int)bwd, (int)alias);
        cmp_out(what, out, ref, n, 1e-5, 1e-6);
    }
    if (rc == 0 && !alias) { /* inverse rotation restores the input */
        float *z = falloc(n);
        void *p2[4] = { out, cs, sn, z };
        uint32_t pc2[4] = { rows, S, D, bwd ? 0u : 1u };
        rc = run_op(bk, RT_SPV_K_ROPE, p2, bytes, 4, 3, pc2, groups_for((pairs + 63u) / 64u), 1, rows, S, D, !bwd, 0, 0.0f);
        double *r0 = (double *)calloc(n ? n : 1u, sizeof(double));
        for (size_t i = 0; i < n; ++i) r0[i] = x0[i];
        if (rc == 0) cmp_out("rope roundtrip", z, r0, n, 1e-5, 2e-6);
        free(z); free(r0);
    }
    free(x); free(y); free(x0); free(cs); free(sn); free(ref);
}

static void t_gemm(Backend bk, uint32_t M, uint32_t N, uint32_t K, bool ta, bool tb) {
    size_t na = (size_t)M * K, nb = (size_t)K * N, nc = (size_t)M * N;
    float *A = falloc(na), *B = falloc(nb), *C = falloc(nc);
    double *ref = (double *)calloc(nc ? nc : 1u, sizeof(double)), *mag = (double *)calloc(nc ? nc : 1u, sizeof(double));
    fill(A, na, -1.0f, 1.0f);
    fill(B, nb, -1.0f, 1.0f);
    for (size_t i = 0; i < nc; ++i) C[i] = NAN; /* every element must be written */
    for (uint32_t m = 0; m < M; ++m) {
        for (uint32_t c = 0; c < N; ++c) {
            double s = 0.0, g = 0.0;
            for (uint32_t k = 0; k < K; ++k) {
                double av = ta ? A[(size_t)k * M + m] : A[(size_t)m * K + k];
                double bv = tb ? B[(size_t)c * K + k] : B[(size_t)k * N + c];
                s += av * bv;
                g += fabs(av * bv);
            }
            ref[(size_t)m * N + c] = s;
            mag[(size_t)m * N + c] = g;
        }
    }
    void *ptrs[3] = { A, B, C };
    size_t bytes[3] = { na * 4u, nb * 4u, nc * 4u };
    uint32_t pc[5] = { M, N, K, ta ? 1u : 0u, tb ? 1u : 0u };
    int rc = run_op(bk, RT_SPV_K_GEMM, ptrs, bytes, 3, 2, pc, groups_for((N + 15u) / 16u), groups_for((M + 15u) / 16u),
                    M, N, K, ta, tb, 0.0f);
    CHECK(rc == 0, "%s gemm %ux%ux%u dispatch", bk_name(bk), M, N, K);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s gemm %s%s %ux%ux%u", bk_name(bk), ta ? "T" : "N", tb ? "T" : "N", M, N, K);
        cmp_dot(what, C, ref, mag, nc, 2e-6 * (K + 4u));
    }
    free(A); free(B); free(C); free(ref); free(mag);
}

static void t_gemv(Backend bk, uint32_t N, uint32_t K, bool tb, bool q8) {
    size_t nw = (size_t)N * K;
    float *a = falloc(K), *B = falloc(nw), *s = falloc(N), *y = falloc(N);
    int8_t *W = (int8_t *)calloc(nw + 4u, 1);
    double *ref = (double *)calloc(N ? N : 1u, sizeof(double)), *mag = (double *)calloc(N ? N : 1u, sizeof(double));
    fill(a, K, -1.0f, 1.0f);
    fill(B, nw, -1.0f, 1.0f);
    fill(s, N, 0.001f, 0.1f);
    for (size_t i = 0; i < nw; ++i) W[i] = (int8_t)((int)floorf(frand(0.0f, 255.999f)) - 128);
    if (nw > 2) { W[0] = -128; W[1] = 127; }
    for (size_t i = 0; i < N; ++i) y[i] = NAN;
    for (uint32_t n = 0; n < N; ++n) {
        double acc = 0.0, g = 0.0;
        for (uint32_t k = 0; k < K; ++k) {
            double wv = q8 ? (double)W[(size_t)n * K + k] : (tb ? B[(size_t)n * K + k] : B[(size_t)k * N + n]);
            acc += (double)a[k] * wv;
            g += fabs((double)a[k] * wv);
        }
        ref[n] = q8 ? acc * (double)s[n] : acc;
        mag[n] = q8 ? g * (double)s[n] : g;
    }
    int rc;
    if (q8) {
        void *ptrs[4] = { a, W, s, y };
        size_t bytes[4] = { (size_t)K * 4u, nw, (size_t)N * 4u, (size_t)N * 4u };
        uint32_t pc[2] = { N, K };
        rc = run_op(bk, RT_SPV_K_Q8_0_GEMV, ptrs, bytes, 4, 3, pc, groups_for(N), 1, N, K, 0, 0, 0, 0.0f);
    } else {
        void *ptrs[3] = { a, B, y };
        size_t bytes[3] = { (size_t)K * 4u, nw * 4u, (size_t)N * 4u };
        uint32_t pc[3] = { N, K, tb ? 1u : 0u };
        rc = run_op(bk, RT_SPV_K_GEMV, ptrs, bytes, 3, 2, pc, groups_for(N), 1, N, K, tb, 0, 0, 0.0f);
    }
    CHECK(rc == 0, "%s %s N=%u K=%u dispatch", bk_name(bk), q8 ? "q8_0_gemv" : "gemv", N, K);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s %s%s N=%u K=%u", bk_name(bk), q8 ? "q8_0_gemv" : "gemv", (!q8 && tb) ? "(T)" : "", N, K);
        cmp_dot(what, y, ref, mag, N, 2e-6 * (K + 4u));
    }
    free(a); free(B); free(s); free(y); free(W); free(ref); free(mag);
}

static void t_cast(Backend bk, uint32_t n) {
    static const float edges[] = {
        0.0f, -0.0f, 1.0f, -1.0f, 65504.0f, 65520.0f, -1e20f, INFINITY, -INFINITY, NAN,
        6.103515625e-5f, 5.9604644775e-8f, 1.1920928955e-7f, 3.0517578125e-5f,
        1.00048828125f, 1.00146484375f, -3.5f, 0.33333334f, 42.25f
    };
    size_t ne = sizeof(edges) / sizeof(edges[0]);
    float *x = falloc(n), *z = falloc(n);
    uint16_t *y = (uint16_t *)calloc((size_t)n + 4u, sizeof(uint16_t));
    if (!y) { printf("[FAIL] host OOM\n"); exit(2); }
    for (uint32_t i = 0; i < n; ++i) x[i] = i < ne ? edges[i] : frand(-100.0f, 100.0f);
    y[n] = 0xBEEFu;
    uint32_t npairs = (n + 1u) >> 1;
    uint32_t pc[1] = { n };
    void *p1[2] = { x, y };
    size_t b1[2] = { (size_t)n * 4u, (size_t)(n + 1u) * 2u };
    int rc = run_op(bk, RT_SPV_K_CAST_F32_F16, p1, b1, 2, 1, pc, groups_for((npairs + 63u) / 64u), 1, n, 0, 0, 0, 0, 0.0f);
    CHECK(rc == 0, "%s cast_f32_to_f16 n=%u dispatch", bk_name(bk), n);
    CHECK(y[n] == 0xBEEFu, "%s cast_f32_to_f16 n=%u preserves odd-n upper half sentinel", bk_name(bk), n);
    int bad = 0;
    for (uint32_t i = 0; rc == 0 && i < n; ++i) {
        uint16_t ref = it_f32_to_f16(x[i]);
        bool ok = ((ref & 0x7FFFu) > 0x7C00u) ? ((y[i] & 0x7FFFu) > 0x7C00u) : (y[i] == ref);
        if (!ok && bk == BK_LIVE && (ref & 0x7C00u) == 0u && (y[i] & 0x7FFFu) == 0u) ok = true; /* mobile FTZ */
        if (!ok && bad++ < 4) printf("  cast_f32_f16[%u]: got 0x%04x ref 0x%04x\n", i, y[i], ref);
    }
    CHECK(bad == 0, "%s cast_f32_to_f16 n=%u (%d mismatches)", bk_name(bk), n, bad);
    void *p2[2] = { y, z };
    size_t b2[2] = { (size_t)(n + 1u) * 2u, (size_t)n * 4u };
    rc = run_op(bk, RT_SPV_K_CAST_F16_F32, p2, b2, 2, 1, pc, groups_for((npairs + 63u) / 64u), 1, n, 0, 0, 0, 0, 0.0f);
    CHECK(rc == 0, "%s cast_f16_to_f32 n=%u dispatch", bk_name(bk), n);
    bad = 0;
    for (uint32_t i = 0; rc == 0 && i < n; ++i) {
        float rf = it_f16_to_f32(y[i]);
        bool ok = isnan(rf) ? isnan(z[i]) : (memcmp(&rf, &z[i], 4) == 0);
        if (!ok && bad++ < 4) printf("  cast_f16_f32[%u]: got %.9g ref %.9g\n", i, z[i], rf);
    }
    CHECK(bad == 0, "%s cast_f16_to_f32 n=%u (%d mismatches)", bk_name(bk), n, bad);
    free(x); free(y); free(z);
}

static void t_copy_strided(Backend bk) {
    float src[48], dst[768], ref[768];
    for (int i = 0; i < 48; ++i) src[i] = (float)(i + 1) * 0.25f;
    for (int i = 0; i < 768; ++i) dst[i] = ref[i] = -7.0f;
    RtVulkanCopy3D c = { 2u, 3u, 8u, 0u, 24u, 8u, 40u, 384u, 128u };
    for (uint32_t i0 = 0; i0 < c.n0; ++i0) {
        for (uint32_t i1 = 0; i1 < c.n1; ++i1) {
            memcpy(ref + c.dst_off + i0 * c.dst_s0 + i1 * c.dst_s1,
                   src + c.src_off + i0 * c.src_s0 + i1 * c.src_s1, c.n2 * sizeof(float));
        }
    }
    int rc = 0;
    if (bk == BK_INTERP) {
        IBind bd[2] = { { src, sizeof(src) }, { dst, sizeof(dst) } };
        uint32_t pc[9] = {
            c.n0, c.n1, c.n2, (uint32_t)c.src_off, (uint32_t)c.src_s0, (uint32_t)c.src_s1,
            (uint32_t)c.dst_off, (uint32_t)c.dst_s0, (uint32_t)c.dst_s1
        };
        uint64_t total = (uint64_t)c.n0 * c.n1 * c.n2;
        rc = interp_kernel(RT_SPV_K_COPY_STRIDED, bd, pc, groups_for((total + 63u) / 64u), 1);
    } else {
        void *ptrs[2] = { src, dst };
        size_t bytes[2] = { sizeof(src), sizeof(dst) };
        LiveBufs lb;
        RtVulkanStatus st = RT_VULKAN_ERR_OOM;
        if (live_bufs(&lb, ptrs, bytes, 2)) {
            st = rt_vulkan_copy_strided_f32(g_ctx, lb.h[0], lb.h[1], &c);
            if (st == RT_VULKAN_OK) st = rt_vulkan_download(g_ctx, lb.h[1], dst, sizeof(dst));
        }
        live_release(&lb, ptrs, 2);
        rc = st == RT_VULKAN_OK ? 0 : -1;
    }
    CHECK(rc == 0, "%s copy_strided_f32 dispatch", bk_name(bk));
    CHECK(rc == 0 && memcmp(dst, ref, sizeof(dst)) == 0, "%s copy_strided_f32 exact parity", bk_name(bk));
}

static void t_q4_gemm(Backend bk, uint32_t M, uint32_t N, uint32_t K, uint32_t G) {
    size_t na = (size_t)M * K, nw = (size_t)N * (K / 2u), ns = (size_t)N * (K / G), nc = (size_t)M * N;
    float *A = falloc(na), *S = falloc(ns), *C = falloc(nc);
    uint8_t *W = (uint8_t *)calloc(nw + 4u, 1);
    double *ref = (double *)calloc(nc ? nc : 1u, sizeof(double));
    double *mag = (double *)calloc(nc ? nc : 1u, sizeof(double));
    if (!W || !ref || !mag) { printf("[FAIL] host OOM\n"); exit(2); }
    for (size_t i = 0; i < na; ++i) A[i] = (float)(sin((double)i * 0.137 + 0.25) * 0.35);
    for (size_t i = 0; i < nw; ++i) W[i] = (uint8_t)((i * 53u + 19u) & 0xFFu);
    for (size_t i = 0; i < ns; ++i) S[i] = (float)(cos((double)i * 0.271 + 0.1) * 0.11 + 0.023);
    for (size_t i = 0; i < nc; ++i) C[i] = NAN;
    uint32_t ng = K / G;
    for (uint32_t m = 0; m < M; ++m) {
        for (uint32_t n = 0; n < N; ++n) {
            double total = 0.0, gmag = 0.0;
            for (uint32_t g = 0; g < ng; ++g) {
                double gd = 0.0, gm = 0.0;
                for (uint32_t k = 0; k < G; k += 2u) {
                    uint8_t by = W[(size_t)n * (K / 2u) + (g * G + k) / 2u];
                    double a0 = (double)A[(size_t)m * K + g * G + k];
                    double a1 = (double)A[(size_t)m * K + g * G + k + 1u];
                    double q0 = (double)((int)(by & 0xFu) - 8);
                    double q1 = (double)((int)(by >> 4) - 8);
                    gd += a0 * q0 + a1 * q1;
                    gm += fabs(a0 * q0) + fabs(a1 * q1);
                }
                double sv = (double)S[(size_t)n * ng + g];
                total += gd * sv;
                gmag += gm * fabs(sv);
            }
            ref[(size_t)m * N + n] = total;
            mag[(size_t)m * N + n] = gmag;
        }
    }
    void *ptrs[4] = { A, W, S, C };
    size_t bytes[4] = { na * 4u, nw, ns * 4u, nc * 4u };
    uint32_t pc[4] = { M, N, K, G };
    int rc = run_op(bk, RT_SPV_K_Q4_G32_GEMM, ptrs, bytes, 4, 3, pc, groups_for((uint64_t)M * N), 1, M, N, K, G, 0, 0.0f);
    CHECK(rc == 0, "%s q4_g32_gemm %ux%ux%u G=%u dispatch", bk_name(bk), M, N, K, G);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s q4_g32_gemm %ux%ux%u G=%u", bk_name(bk), M, N, K, G);
        cmp_dot(what, C, ref, mag, nc, 2e-6 * (K + 4u));
    }
    if (rc == 0 && M == 1u) {
        float *Y = falloc(N);
        void *p2[4] = { A, W, S, Y };
        uint32_t pc2[3] = { N, K, G };
        int rc2 = run_op(bk, RT_SPV_K_Q4_G32_GEMV, p2, bytes, 4, 3, pc2, groups_for(N), 1, N, K, G, 0, 0, 0.0f);
        CHECK(rc2 == 0 && memcmp(C, Y, (size_t)N * 4u) == 0, "%s q4_g32_gemm M=1 bit-for-bit == gemv", bk_name(bk));
        free(Y);
    }
    free(A); free(S); free(C); free(W); free(ref); free(mag);
}

/* Runs the full kernel case matrix (odd shapes, NaN / Inf, aliasing) on one backend. */
static void run_kernel_suite(Backend bk) {
    int before = g_failures;
    static const uint32_t ns[] = { 1, 63, 64, 65, 1000, 4099 };
    for (size_t i = 0; i < sizeof(ns) / sizeof(ns[0]); ++i) {
        t_add(bk, ns[i], false);
        t_swiglu(bk, ns[i]);
    }
    t_add(bk, 257, true);
    t_rmsnorm(bk, 3, 1, true, 0, false);
    t_rmsnorm(bk, 5, 63, true, 0, false);
    t_rmsnorm(bk, 2, 257, false, 0, false);
    t_rmsnorm(bk, 4, 1000, true, 0, true);
    t_rmsnorm(bk, 3, 63, true, 1, false);
    t_rmsnorm(bk, 3, 130, false, 2, false);
    t_rmsnorm(bk, 3, 63, true, 3, false);
    t_rmsnorm(bk, 4, 130, false, 4, false);
    t_rmsnorm(bk, 2, 1, true, 4, false);
    if (bk == BK_INTERP) { /* Adreno / Mali FP32 FTZ + DAZ: the 2^-64 pre-scale must keep 1/rms normal. */
        int ftz_before = g_failures;
        g_ftz = true;
        t_rmsnorm(bk, 3, 63, true, 1, false);
        t_rmsnorm(bk, 3, 63, true, 3, false);
        t_rmsnorm(bk, 4, 130, false, 4, false);
        t_rmsnorm(bk, 2, 1, true, 4, false);
        t_rmsnorm(bk, 5, 63, true, 0, false);
        g_ftz = false;
        printf("[%s] interp FTZ+DAZ rmsnorm max|x| = 1e30 / 1e38 / 3e38 (2^-64 pre-scale keeps 1/rms normal)\n",
               g_failures == ftz_before ? "PASS" : "FAIL");
    }
    t_softmax(bk, 1, 1, false, false);
    t_softmax(bk, 3, 63, false, false);
    t_softmax(bk, 7, 65, true, false);
    t_softmax(bk, 6, 300, true, true);
    t_softmax(bk, 2, 1031, false, false);
    t_rope(bk, 6, 4, 2, false, false);
    t_rope(bk, 7, 3, 18, false, false);
    t_rope(bk, 5, 5, 64, true, false);
    t_rope(bk, 9, 4, 130, false, true);
    static const uint32_t gm[][3] = { { 1, 1, 1 }, { 17, 33, 9 }, { 31, 15, 47 }, { 16, 16, 16 }, { 5, 7, 0 }, { 40, 3, 70 } };
    for (size_t i = 0; i < sizeof(gm) / sizeof(gm[0]); ++i) {
        for (int t = 0; t < 4; ++t) t_gemm(bk, gm[i][0], gm[i][1], gm[i][2], (t & 1) != 0, (t & 2) != 0);
    }
    t_gemv(bk, 1, 1, false, false);
    t_gemv(bk, 13, 67, false, false);
    t_gemv(bk, 13, 67, true, false);
    t_gemv(bk, 70, 129, true, false);
    t_gemv(bk, 4, 0, true, false);
    t_gemv(bk, 1, 1, false, true);
    t_gemv(bk, 5, 37, false, true);
    t_gemv(bk, 66, 131, false, true);
    t_gemv(bk, 3, 0, false, true);
    t_cast(bk, 1);
    t_cast(bk, 3);
    t_cast(bk, 19);
    t_cast(bk, 137);
    t_copy_strided(bk);
    t_q4_gemm(bk, 1, 17, 64, 32);
    t_q4_gemm(bk, 7, 13, 64, 32);
    printf("[%s] %s kernel suite (add, swiglu, rmsnorm, softmax, rope, gemm NN/NT/TN/TT, gemv, q8_0_gemv, cast, copy_strided, q4_g32_gemm) cap=%u\n",
           g_failures == before ? "PASS" : "FAIL", bk_name(bk), bk == BK_LIVE ? 65535u : g_group_cap);
}

/* ========================================================================= */
/* SPIR-V emission, verifier mutations and spirv-val dumps                    */
/* ========================================================================= */

static bool emit_all(const char *dump_dir) {
    bool ok = true;
    for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) {
        const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
        char err[160];
        bool em = rt_spv_emit_kernel(k, &g_mod[k]);
        CHECK(em, "emit %s", ki->name);
        if (!em) { ok = false; continue; }
        int rc = rt_spv_verify(g_mod[k].words, g_mod[k].nwords, err, sizeof(err));
        CHECK(rc == 0, "verify %s: %s", ki->name, err);
        CHECK(g_mod[k].words[0] == RT_SPV_MAGIC && g_mod[k].words[1] == RT_SPV_VERSION, "%s header", ki->name);
        ok = ok && rc == 0;
        printf("[%s] SPIR-V %-22s %5zu words, bound %4u, verifier OK\n", rc == 0 ? "PASS" : "FAIL", ki->name,
               g_mod[k].nwords, g_mod[k].words[3]);
        if (dump_dir) {
            char path[512];
            snprintf(path, sizeof(path), "%s/%s.spv", dump_dir, ki->name);
            FILE *f = fopen(path, "wb");
            CHECK(f != NULL, "open %s", path);
            if (f) {
                CHECK(fwrite(g_mod[k].words, 4, g_mod[k].nwords, f) == g_mod[k].nwords, "write %s", path);
                fclose(f);
            }
        }
    }
    if (dump_dir) printf("SPV_DUMPED %d\n", RT_SPV_KERNEL_COUNT);
    return ok;
}

/* Returns the word offset of the `nth` instruction with opcode `op` (optionally filtered by word 1/2), or 0. */
static size_t find_ins(const uint32_t *w, size_t n, uint32_t op, int nth) {
    for (size_t at = 5; at < n; at += w[at] >> 16) {
        if ((w[at] >> 16) == 0) return 0;
        if ((w[at] & 0xFFFFu) == op && nth-- == 0) return at;
    }
    return 0;
}

/* Copies the module and swaps the first instructions with opcodes a and b (instruction granularity). */
static uint32_t *swap_ins(const RtSpvModule *m, uint32_t opa, uint32_t opb) {
    uint32_t *o = (uint32_t *)malloc(m->nwords * 4u);
    if (!o) return NULL;
    size_t pa = find_ins(m->words, m->nwords, opa, 0), pb = find_ins(m->words, m->nwords, opb, 0);
    if (pa == 0 || pb == 0 || pa == pb) { free(o); return NULL; }
    if (pa > pb) { size_t t = pa; pa = pb; pb = t; }
    size_t la = m->words[pa] >> 16, lb = m->words[pb] >> 16, at = 0;
    memcpy(o, m->words, pa * 4u); at = pa;
    memcpy(o + at, m->words + pb, lb * 4u); at += lb;
    memcpy(o + at, m->words + pa + la, (pb - pa - la) * 4u); at += pb - pa - la;
    memcpy(o + at, m->words + pa, la * 4u); at += la;
    memcpy(o + at, m->words + pb + lb, (m->nwords - pb - lb) * 4u);
    return o;
}

static void expect_reject(const char *what, const uint32_t *w, size_t n) {
    char err[160];
    int rc = w ? rt_spv_verify(w, n, err, sizeof(err)) : 0;
    CHECK(w != NULL && rc != 0, "verifier must reject %s", what);
    if (w && rc != 0) printf("  reject %-34s -> %s\n", what, err);
}

/* Applies 14 targeted corruptions to the add module; the verifier must reject each one. */
static void verifier_mutations(void) {
    const RtSpvModule *m = &g_mod[RT_SPV_K_ADD];
    size_t n = m->nwords;
    uint32_t *w = (uint32_t *)malloc(n * 4u);
    if (!w) return;
    int before = g_failures;
#define MUTATE(label, ...) do { memcpy(w, m->words, n * 4u); __VA_ARGS__; expect_reject(label, w, n); } while (0)
    MUTATE("bad magic", w[0] ^= 1u);
    MUTATE("SPIR-V 1.3 version word", w[1] = 0x00010300u);
    MUTATE("nonzero schema", w[4] = 1u);
    MUTATE("id bound too small", w[3] = 6u);
    expect_reject("truncated module (no OpFunctionEnd)", m->words, n - 1u);
    MUTATE("instruction word count overrun", w[find_ins(w, n, SpvOpFunctionEnd, 0)] = (9u << 16) | SpvOpFunctionEnd);
    MUTATE("missing SSBO Binding", { size_t at = find_ins(w, n, SpvOpDecorate, 0);
        for (int i = 0; i < 16 && at; ++i) { at = find_ins(w, n, SpvOpDecorate, i); if (at && w[at + 2] == SpvDecBinding) { w[at + 2] = SpvDecDescriptorSet; break; } } });
    MUTATE("missing ArrayStride", { size_t at = find_ins(w, n, SpvOpDecorate, 0); if (at) w[at + 2] = SpvDecBlock; });
    MUTATE("missing PushConstant Offset", { size_t at = find_ins(w, n, SpvOpMemberDecorate, 1); if (at) w[at + 3] = 0u; });
    MUTATE("duplicate result id (SSA)", { size_t a = find_ins(w, n, SpvOpConstant, 0), b2 = find_ins(w, n, SpvOpConstant, 1);
        if (a && b2) w[b2 + 2] = w[a + 2]; });
    MUTATE("operand id out of bound", { size_t at = find_ins(w, n, SpvOpIMul, 0); if (at) w[at + 3] = w[3] + 5u; });
    MUTATE("unterminated block", { size_t at = find_ins(w, n, SpvOpReturn, 0); if (at) w[at] = (1u << 16) | SpvOpFunctionEnd; });
    uint32_t *sw = swap_ins(m, SpvOpDecorate, SpvOpTypeVoid);
    expect_reject("section order (decoration after types)", sw, n);
    free(sw);
    sw = swap_ins(m, SpvOpAccessChain, SpvOpLoad);
    expect_reject("use before definition", sw, n);
    free(sw);
    {
        /* Truncated 3-word function-local OpVariable (missing storage class word) must fail in layout pass
         * without reading past instruction bounds in flow verification. */
        uint32_t trunc_var[] = {
            RT_SPV_MAGIC, RT_SPV_VERSION, 0u, 8u, 0u,
            (2u << 16) | SpvOpCapability, 1u,
            (3u << 16) | SpvOpMemoryModel, 0u, 1u,
            (4u << 16) | SpvOpEntryPoint, SpvExecModelGLCompute, 4u, 0x0000006Du,
            (2u << 16) | SpvOpTypeVoid, 1u,
            (3u << 16) | SpvOpTypeFunction, 2u, 1u,
            (4u << 16) | SpvOpTypePointer, 3u, SpvSCFunction, 1u,
            (5u << 16) | SpvOpFunction, 1u, 4u, 0u, 2u,
            (2u << 16) | SpvOpLabel, 5u,
            (3u << 16) | SpvOpVariable, 3u, 6u,
            (1u << 16) | SpvOpReturn,
            (1u << 16) | SpvOpFunctionEnd
        };
        expect_reject("truncated 3-word OpVariable", trunc_var, sizeof(trunc_var) / sizeof(trunc_var[0]));
        /* Truncated 3-word OpTypePointer (missing pointee type id) must fail even when unused. */
        uint32_t trunc_ptr[] = {
            RT_SPV_MAGIC, RT_SPV_VERSION, 0u, 7u, 0u,
            (2u << 16) | SpvOpCapability, 1u,
            (3u << 16) | SpvOpMemoryModel, 0u, 1u,
            (4u << 16) | SpvOpEntryPoint, SpvExecModelGLCompute, 4u, 0x0000006Du,
            (2u << 16) | SpvOpTypeVoid, 1u,
            (3u << 16) | SpvOpTypeFunction, 2u, 1u,
            (3u << 16) | SpvOpTypePointer, 3u, SpvSCFunction,
            (5u << 16) | SpvOpFunction, 1u, 4u, 0u, 2u,
            (2u << 16) | SpvOpLabel, 5u,
            (1u << 16) | SpvOpReturn,
            (1u << 16) | SpvOpFunctionEnd
        };
        expect_reject("truncated 3-word OpTypePointer", trunc_ptr, sizeof(trunc_ptr) / sizeof(trunc_ptr[0]));
        /* Truncated 3-word OpMemberDecorate (missing decoration enum word). */
        uint32_t trunc_mdec[] = {
            RT_SPV_MAGIC, RT_SPV_VERSION, 0u, 7u, 0u,
            (2u << 16) | SpvOpCapability, 1u,
            (3u << 16) | SpvOpMemoryModel, 0u, 1u,
            (4u << 16) | SpvOpEntryPoint, SpvExecModelGLCompute, 4u, 0x0000006Du,
            (3u << 16) | SpvOpMemberDecorate, 1u, 0u,
            (2u << 16) | SpvOpTypeVoid, 1u,
            (3u << 16) | SpvOpTypeFunction, 2u, 1u,
            (5u << 16) | SpvOpFunction, 1u, 4u, 0u, 2u,
            (2u << 16) | SpvOpLabel, 5u,
            (1u << 16) | SpvOpReturn,
            (1u << 16) | SpvOpFunctionEnd
        };
        expect_reject("truncated 3-word OpMemberDecorate", trunc_mdec, sizeof(trunc_mdec) / sizeof(trunc_mdec[0]));
    }
#undef MUTATE
    free(w);
    printf("[%s] SPIR-V verifier rejects 17 structural / semantic corruptions\n", g_failures == before ? "PASS" : "FAIL");
}

/* Builds a tiny 64-lane kernel through the public builder for interpreter self-checks.
 * kind 0: every lane stores out[0] (storage race); 1: barrier only for lanes < 5 (divergent barrier);
 * 2: lane rewrites shared[tid + 1] read by its neighbour with no barrier (workgroup race); 3: reads in[gid]. */
static bool build_probe(int kind, RtSpvModule *out) {
    RtSpvB *b = (RtSpvB *)calloc(1, sizeof(RtSpvB));
    if (!b) return false;
    rt_spv_begin(b);
    uint32_t vin = rt_spv_ssbo(b, 0, 0), vout = rt_spv_ssbo(b, 1, 0);
    uint32_t arr = rt_spv_wg_array(b, RT_SPV_WG);
    rt_spv_push_block(b, 1, 0u);
    rt_spv_fn_begin(b);
    uint32_t u = b->t_u32, f = b->t_f32;
    uint32_t tid = rt_spv_bi(b, 3, SpvBILocalInvocationId, 0u);
    uint32_t gid = rt_spv_bi(b, 0, SpvBIGlobalInvocationId, 0u);
    uint32_t x = rt_spv_ldf(b, vin, kind == 3 ? gid : rt_spv_cu(b, 0u));
    if (kind == 0) rt_spv_stf(b, vout, rt_spv_cu(b, 0u), x);
    if (kind == 1) {
        RtSpvIf I;
        rt_spv_if(b, &I, rt_spv_op2(b, SpvOpULessThan, b->t_bool, tid, rt_spv_cu(b, 5u)), false);
        rt_spv_barrier(b);
        rt_spv_endif(b, &I);
    }
    if (kind == 2) {
        rt_spv_st(b, rt_spv_wg_ptr(b, arr, tid), x);
        rt_spv_barrier(b);
        uint32_t y = rt_spv_ld(b, f, rt_spv_wg_ptr(b, arr, tid));
        uint32_t nb = rt_spv_op2(b, SpvOpBitwiseAnd, u, rt_spv_op2(b, SpvOpIAdd, u, tid, rt_spv_cu(b, 1u)), rt_spv_cu(b, 63u));
        rt_spv_st(b, rt_spv_wg_ptr(b, arr, nb), y); /* neighbour slot rewritten with no barrier */
        rt_spv_stf(b, vout, gid, y);
    }
    if (kind == 3) rt_spv_stf(b, vout, gid, x);
    bool ok = rt_spv_finish(b, RT_SPV_WG, 1, out);
    free(b);
    return ok;
}

/* The interpreter must flag storage races, divergent barriers, shared-memory races and OOB reads. */
static void interp_self_checks(void) {
    static const char *const want[4] = { "storage buffer race", "barrier", "workgroup memory race", "out of bounds" };
    int before = g_failures;
    float in[64], outb[64];
    for (int i = 0; i < 64; ++i) in[i] = (float)i;
    for (int kind = 0; kind < 4; ++kind) {
        RtSpvModule m;
        char err[256];
        CHECK(build_probe(kind, &m), "build probe %d", kind);
        CHECK(rt_spv_verify(m.words, m.nwords, err, sizeof(err)) == 0, "probe %d verifies: %s", kind, err);
        IBind bd[2] = { { in, kind == 3 ? 60u * 4u : sizeof(in) }, { outb, sizeof(outb) } };
        uint32_t pc[1] = { 64u };
        int rc = it_dispatch(&m, bd, 2, pc, 1, 1, 1, err, sizeof(err));
        CHECK(rc != 0 && strstr(err, want[kind]) != NULL, "interpreter must flag probe %d (%s), got rc=%d '%s'", kind, want[kind], rc, err);
        if (rc != 0) printf("  probe %d flagged: %s\n", kind, err);
        rt_spv_module_free(&m);
    }
    printf("[%s] interpreter flags storage races, divergent barriers, shared races and OOB reads\n",
           g_failures == before ? "PASS" : "FAIL");
}

/* ========================================================================= */
/* Host API contract                                                          */
/* ========================================================================= */

static void host_api_offline(void) {
    int before = g_failures;
    char err[256];
    RtVulkanCtx *c = (RtVulkanCtx *)(uintptr_t)1u;
    CHECK(rt_vulkan_init(NULL, err, sizeof(err)) == RT_VULKAN_ERR_INVALID_ARG, "init(NULL) -> INVALID_ARG");
    CHECK(rt_vulkan_init_ex(&c, "/nonexistent/m13/libvulkan.so.1", err, sizeof(err)) == RT_VULKAN_ERR_UNAVAILABLE && c == NULL,
          "missing loader -> UNAVAILABLE + NULL ctx");
    CHECK(strstr(err, "loader") != NULL, "missing loader error message: %s", err);
    c = (RtVulkanCtx *)(uintptr_t)1u;
    RtVulkanStatus st = rt_vulkan_init_ex(&c, "libm.so.6", err, sizeof(err));
    CHECK(st == RT_VULKAN_ERR_UNAVAILABLE && c == NULL, "non-Vulkan library -> UNAVAILABLE (%d: %s)", (int)st, err);
    uint64_t h = 7;
    float f = 0.0f;
    RtVulkanInfo info;
    CHECK(rt_vulkan_alloc(NULL, 16, &h) == RT_VULKAN_ERR_INVALID_ARG, "alloc(NULL ctx)");
    CHECK(rt_vulkan_free(NULL, 1) == RT_VULKAN_ERR_BAD_HANDLE, "free(NULL ctx)");
    CHECK(rt_vulkan_upload(NULL, 1, &f, 4) == RT_VULKAN_ERR_BAD_HANDLE, "upload(NULL ctx)");
    CHECK(rt_vulkan_download(NULL, 1, &f, 4) == RT_VULKAN_ERR_BAD_HANDLE, "download(NULL ctx)");
    CHECK(rt_vulkan_add_f32(NULL, 1, 2, 3, 4) == RT_VULKAN_ERR_BAD_HANDLE, "add(NULL ctx)");
    CHECK(rt_vulkan_gemm_f32(NULL, 1, 2, 3, 4, 4, 4, false, false) == RT_VULKAN_ERR_BAD_HANDLE, "gemm(NULL ctx)");
    CHECK(rt_vulkan_q8_0_gemv(NULL, 1, 2, 3, 4, 4, 4) == RT_VULKAN_ERR_BAD_HANDLE, "q8_0(NULL ctx)");
    CHECK(rt_vulkan_info(NULL, &info) == RT_VULKAN_ERR_INVALID_ARG, "info(NULL ctx)");
    CHECK(rt_vulkan_active_handles(NULL) == 0, "active_handles(NULL) == 0");
    CHECK(rt_vulkan_last_error(NULL) != NULL, "last_error(NULL) string");
    CHECK(rt_vulkan_kernel_name(-1) == NULL && rt_vulkan_kernel_name(RT_VULKAN_KERNEL_COUNT) == NULL, "kernel_name bounds");
    CHECK(rt_vulkan_kernel_name(0) && strcmp(rt_vulkan_kernel_name(0), "alien_vk_add_f32") == 0, "kernel_name(0)");
    rt_vulkan_destroy(NULL);
    printf("[%s] host API contract without a device (UNAVAILABLE, NULL ctx, bounds)\n", g_failures == before ? "PASS" : "FAIL");
}

/* Live-only handle, overflow, size and aliasing guards plus the active_handles leak counter. */
static void live_api_checks(void) {
    int before = g_failures;
    uint64_t a = 0, b = 0, c = 0, d = 0;
    float buf[64];
    memset(buf, 0, sizeof(buf));
    CHECK(rt_vulkan_alloc(g_ctx, 256, &a) == RT_VULKAN_OK && rt_vulkan_alloc(g_ctx, 256, &b) == RT_VULKAN_OK &&
          rt_vulkan_alloc(g_ctx, 256, &c) == RT_VULKAN_OK, "alloc 3 buffers");
    CHECK(rt_vulkan_active_handles(g_ctx) == 3, "active_handles == 3");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, (UINT64_C(1) << 63) | c, 4) == RT_VULKAN_ERR_BAD_HANDLE, "forged top-bit handle");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, c ^ (UINT64_C(1) << 20), 4) == RT_VULKAN_ERR_BAD_HANDLE, "forged generation");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, 0, 4) == RT_VULKAN_ERR_BAD_HANDLE, "zero handle");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, c, 65) == RT_VULKAN_ERR_INVALID_ARG, "undersized buffer");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, c, 0x80000000u) == RT_VULKAN_ERR_OVERFLOW, "n >= 2^31 -> OVERFLOW");
    CHECK(rt_vulkan_gemm_f32(g_ctx, a, b, c, 65536, 65536, 65536, false, false) == RT_VULKAN_ERR_OVERFLOW, "gemm 2^48 -> OVERFLOW");
    CHECK(rt_vulkan_gemm_f32(g_ctx, a, b, c, UINT32_MAX, UINT32_MAX, UINT32_MAX, true, true) == RT_VULKAN_ERR_OVERFLOW, "gemm u32 max");
    CHECK(rt_vulkan_softmax_f32(g_ctx, a, b, 1u << 16, 1u << 15) == RT_VULKAN_ERR_OVERFLOW, "softmax 2^31 -> OVERFLOW");
    CHECK(rt_vulkan_rmsnorm_f32(g_ctx, a, 0, b, 1u << 20, 1u << 12, 1e-6f) == RT_VULKAN_ERR_OVERFLOW, "rmsnorm overflow");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 1u << 31, 1, 2, false) == RT_VULKAN_ERR_OVERFLOW, "rope overflow");
    CHECK(rt_vulkan_q8_0_gemv(g_ctx, a, b, c, (uint64_t)0 + c, 4, 4) == RT_VULKAN_ERR_INVALID_ARG, "q8_0 output aliases scales");
    CHECK(rt_vulkan_gemm_f32(g_ctx, a, b, a, 2, 2, 2, false, false) == RT_VULKAN_ERR_INVALID_ARG, "gemm output aliases A");
    CHECK(rt_vulkan_gemv_f32(g_ctx, a, b, b, 2, 2, false) == RT_VULKAN_ERR_INVALID_ARG, "gemv output aliases B");
    CHECK(rt_vulkan_rmsnorm_f32(g_ctx, a, b, b, 1, 4, 1e-6f) == RT_VULKAN_ERR_INVALID_ARG, "rmsnorm weight aliases y");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 2, 0, 4, false) == RT_VULKAN_ERR_INVALID_ARG, "rope S == 0");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 2, 2, 5, false) == RT_VULKAN_ERR_INVALID_ARG, "rope odd D");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 2, 2, 1, false) == RT_VULKAN_ERR_INVALID_ARG, "rope D == 1");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 2, 0, 1, true) == RT_VULKAN_ERR_INVALID_ARG, "rope S == 0, D == 1");
    CHECK(rt_vulkan_rope_f32(g_ctx, a, b, c, a, 2, 0, 0, false) == RT_VULKAN_OK, "rope D == 0 is a no-op");
    CHECK(rt_vulkan_gemv_f32(g_ctx, a, b, c, 0x80000000u, 0, false) == RT_VULKAN_ERR_OVERFLOW, "gemv N >= 2^31, K == 0");
    CHECK(rt_vulkan_q8_0_gemv(g_ctx, a, b, a, c, 0x80000000u, 0) == RT_VULKAN_ERR_OVERFLOW, "q8_0 N >= 2^31, K == 0");
    CHECK(rt_vulkan_add_f32(g_ctx, a, b, c, 0) == RT_VULKAN_OK && rt_vulkan_gemm_f32(g_ctx, a, b, c, 0, 5, 5, 0, 0) == RT_VULKAN_OK &&
          rt_vulkan_softmax_f32(g_ctx, a, b, 0, 9) == RT_VULKAN_OK && rt_vulkan_gemv_f32(g_ctx, a, b, c, 0, 3, true) == RT_VULKAN_OK,
          "zero dims are no-ops");
    CHECK(rt_vulkan_upload(g_ctx, a, buf, 257) == RT_VULKAN_ERR_INVALID_ARG, "upload beyond logical size");
    CHECK(rt_vulkan_upload(g_ctx, a, NULL, 4) == RT_VULKAN_ERR_INVALID_ARG, "upload NULL src");
    CHECK(rt_vulkan_download(g_ctx, a, NULL, 4) == RT_VULKAN_ERR_INVALID_ARG, "download NULL dst");
    uint64_t stale = c;
    CHECK(rt_vulkan_free(g_ctx, c) == RT_VULKAN_OK, "free c");
    CHECK(rt_vulkan_free(g_ctx, stale) == RT_VULKAN_ERR_BAD_HANDLE, "double free -> BAD_HANDLE");
    CHECK(rt_vulkan_alloc(g_ctx, 64, &d) == RT_VULKAN_OK && d != stale, "slot reuse bumps generation");
    CHECK(rt_vulkan_upload(g_ctx, stale, buf, 4) == RT_VULKAN_ERR_BAD_HANDLE, "stale handle after slot reuse");
    uint64_t many[200];
    int nok = 0;
    for (int i = 0; i < 200; ++i) nok += rt_vulkan_alloc(g_ctx, (size_t)(i * 13), &many[i]) == RT_VULKAN_OK;
    CHECK(nok == 200, "200 allocations");
    for (int i = 0; i < nok; ++i) rt_vulkan_free(g_ctx, many[i]);
    rt_vulkan_free(g_ctx, a);
    rt_vulkan_free(g_ctx, b);
    rt_vulkan_free(g_ctx, d);
    CHECK(rt_vulkan_active_handles(g_ctx) == 0, "active_handles == 0 after full release");
    RtVulkanInfo info;
    CHECK(rt_vulkan_info(g_ctx, &info) == RT_VULKAN_OK && info.live_bytes == 0 && info.dispatches > 0, "info: live_bytes 0, dispatches > 0");
    printf("[%s] live handle / overflow / size / alias guards, active_handles == 0\n", g_failures == before ? "PASS" : "FAIL");
}

/* M13_VULKAN_DRIVER_NO_MAIN lets other drivers (tests/multi_target/fixtures/p10_vulkan_llm_driver.c)
 * reuse the interpreter, live-buffer and comparison helpers above without this entry point. */
#ifndef M13_VULKAN_DRIVER_NO_MAIN
int main(int argc, char **argv) {
    const char *dump_dir = NULL, *loader = NULL;
    bool require_live = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--dump-spv") == 0 && i + 1 < argc) dump_dir = argv[++i];
        else if (strcmp(argv[i], "--loader") == 0 && i + 1 < argc) loader = argv[++i];
        else if (strcmp(argv[i], "--require-live") == 0) require_live = true;
        else { fprintf(stderr, "usage: %s [--dump-spv DIR] [--loader PATH] [--require-live]\n", argv[0]); return 2; }
    }
    if (!emit_all(dump_dir)) { printf("failures=%d\n", g_failures); return 1; }
    verifier_mutations();
    interp_self_checks();
    g_group_cap = 65535u;
    run_kernel_suite(BK_INTERP);
    g_group_cap = 2u; /* forces every grid / workgroup-strided loop to iterate */
    run_kernel_suite(BK_INTERP);
    host_api_offline();
    char err[256];
    RtVulkanStatus st = rt_vulkan_init_ex(&g_ctx, loader, err, sizeof(err));
    if (st == RT_VULKAN_OK) {
        RtVulkanInfo info;
        rt_vulkan_info(g_ctx, &info);
        printf("[INFO] live Vulkan device: %s (api %u.%u, type %u, loader %s)\n", info.device_name, info.api_version >> 22,
               (info.api_version >> 12) & 0x3FFu, info.device_type, info.loader_path);
        run_kernel_suite(BK_LIVE);
        live_api_checks();
        rt_vulkan_destroy(g_ctx);
        g_ctx = NULL;
        printf("VULKAN_LIVE_PASSED_CANDIDATE\n");
    } else {
        CHECK(st == RT_VULKAN_ERR_UNAVAILABLE, "init failure must be UNAVAILABLE (got %d: %s)", (int)st, err);
        CHECK(g_ctx == NULL, "failed init leaves ctx NULL");
        printf("[SKIP] live Vulkan GPU: %s (VULKAN_SKIP_NO_DEVICE)\n", err);
        if (require_live) CHECK(false, "--require-live given but no Vulkan device");
    }
    for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) rt_spv_module_free(&g_mod[k]);
    printf("checks=%d failures=%d\n", g_checks, g_failures);
    if (g_failures == 0) printf("M13_VULKAN_DRIVER_PASSED\n");
    return g_failures == 0 ? 0 : 1;
}
#endif /* M13_VULKAN_DRIVER_NO_MAIN */
