/*
 * tools/bootstrap/stage0_vm.c -- Fast, self-contained C11 Stage-0 Lisp bytecode VM
 * and cold bootstrapper for Alien (Linux x86-64, and macOS Apple Silicon).
 *
 * Used ONLY once on a fresh machine when no native `build/alien-compiler`
 * exists yet (`make bootstrap`). Compiles build/xa_compiler_all.aln -> Stage-1
 * standalone zero-libc ELF64, then runs Stage-1 -> Stage-2 == Stage-3 natively.
 * After Stage-1 is built, neither C nor Python is ever invoked again. On a macOS
 * arm64 host the Makefile instead evaluates xa-compile-air-obj-opts in runner mode
 * to emit the Stage-1 Mach-O compiler object, which Apple clang links.
 *
 * Build: cc -O3 -std=c11 -Wall -Wextra -o stage0_vm tools/bootstrap/stage0_vm.c -lm
 * Usage:
 *   stage0_vm [--gc-stress] [--verify-stage1] [--jobs N|auto] --bootstrap <build/xa_compiler_all.aln> <out_bin>
 *   stage0_vm [--gc-stress] --self-test
 *   stage0_vm [--gc-stress] [--jobs N|auto] <file.aln> [expr] [-- args...]
 */

#define _POSIX_C_SOURCE 200809L
#if defined(__linux__) && !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
/* Apple's headers hide C11/BSD declarations (aligned_alloc, MAP_ANON) under a strict _POSIX_C_SOURCE. */
#define _DARWIN_C_SOURCE 1
#endif

#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <math.h>
#include <poll.h>
#ifdef __linux__
#include <sched.h>
#endif
#include <setjmp.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

/* Slab slots are allocations from ASan's perspective too. Keep free payloads
   and padding poisoned while leaving the intrusive free-list link readable. */
#ifndef __has_feature
#define __has_feature(x) 0
#endif
#ifndef __has_include
#define __has_include(x) 0
#endif
#if (defined(__SANITIZE_ADDRESS__) || __has_feature(address_sanitizer)) && \
    __has_include(<sanitizer/asan_interface.h>)
#include <sanitizer/asan_interface.h>
#define S0_POISON(p, n) ASAN_POISON_MEMORY_REGION((p), (n))
#define S0_UNPOISON(p, n) ASAN_UNPOISON_MEMORY_REGION((p), (n))
#else
#define S0_POISON(p, n) ((void)0)
#define S0_UNPOISON(p, n) ((void)0)
#endif

/* =========================================================================
 * 1. Minimal SHA-256 (FIPS 180-4) for Stage-2 == Stage-3 digest reporting
 * ========================================================================= */

typedef struct { uint32_t h[8]; uint64_t total_len; uint8_t buf[64]; size_t buf_len; } Sha256Ctx;

static const uint32_t SHA256_K[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

static inline uint32_t rotr32(uint32_t x, uint32_t n) { return (x >> n) | (x << (32u - n)); }

static void sha256_block(Sha256Ctx *ctx, const uint8_t blk[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; i++)
        w[i] = ((uint32_t)blk[i * 4] << 24) | ((uint32_t)blk[i * 4 + 1] << 16) | ((uint32_t)blk[i * 4 + 2] << 8) | blk[i * 4 + 3];
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = ctx->h[0], b = ctx->h[1], c = ctx->h[2], d = ctx->h[3], e = ctx->h[4], f = ctx->h[5], g = ctx->h[6], h = ctx->h[7];
    for (int i = 0; i < 64; i++) {
        uint32_t t1 = h + (rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)) + ((e & f) ^ ((~e) & g)) + SHA256_K[i] + w[i];
        uint32_t t2 = (rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
        h = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
    }
    ctx->h[0] += a; ctx->h[1] += b; ctx->h[2] += c; ctx->h[3] += d;
    ctx->h[4] += e; ctx->h[5] += f; ctx->h[6] += g; ctx->h[7] += h;
}

static void sha256_init(Sha256Ctx *ctx) {
    static const uint32_t iv[8] = { 0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au, 0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u };
    memcpy(ctx->h, iv, sizeof(iv)); ctx->total_len = 0; ctx->buf_len = 0;
}

static void sha256_update(Sha256Ctx *ctx, const uint8_t *data, size_t len) {
    ctx->total_len += len;
    while (len > 0) {
        size_t take = 64 - ctx->buf_len;
        if (take > len) take = len;
        memcpy(ctx->buf + ctx->buf_len, data, take);
        ctx->buf_len += take; data += take; len -= take;
        if (ctx->buf_len == 64) { sha256_block(ctx, ctx->buf); ctx->buf_len = 0; }
    }
}

static void sha256_final_hex(Sha256Ctx *ctx, char out_hex[65]) {
    uint64_t bits = ctx->total_len * 8u;
    uint8_t pad = 0x80, zero = 0, len_be[8];
    sha256_update(ctx, &pad, 1);
    while (ctx->buf_len != 56) sha256_update(ctx, &zero, 1);
    for (int i = 0; i < 8; i++) len_be[i] = (uint8_t)(bits >> (56 - i * 8));
    sha256_update(ctx, len_be, 8);
    static const char hex[] = "0123456789abcdef";
    for (int i = 0; i < 8; i++)
        for (int j = 0; j < 8; j++) out_hex[i * 8 + j] = hex[(ctx->h[i] >> (28 - j * 4)) & 0xFu];
    out_hex[64] = '\0';
}

/* =========================================================================
 * 2. Tagged Values, Heap Objects, Slabs, and VM State
 * ========================================================================= */

typedef uint64_t Val;

#define TAG_MASK    7ULL
#define TAG_FIX     0ULL
#define TAG_PAIR    1ULL
#define TAG_SYM     2ULL
#define TAG_IMM     3ULL
#define TAG_OBJ     4ULL
#define TAG_BUILTIN 5ULL

#define VAL_NIL     ((0ULL << 3) | TAG_IMM)
#define VAL_UNDEF   ((1ULL << 3) | TAG_IMM)

#define FX_BITS     61
#define FX_MIN      (-(1LL << 60))
#define FX_MAX      ((1LL << 60) - 1LL)
#define FX_MASK     ((1ULL << 61) - 1ULL)

static inline bool is_fix(Val v)     { return (v & TAG_MASK) == TAG_FIX; }
static inline bool is_pair(Val v)    { return (v & TAG_MASK) == TAG_PAIR; }
static inline bool is_sym(Val v)     { return (v & TAG_MASK) == TAG_SYM; }
static inline bool is_obj(Val v)     { return (v & TAG_MASK) == TAG_OBJ; }
static inline bool is_builtin(Val v) { return (v & TAG_MASK) == TAG_BUILTIN; }
static inline bool is_nil(Val v)     { return v == VAL_NIL; }

static inline Val make_fix(int64_t n) { return ((uint64_t)n << 3) | TAG_FIX; }
static inline int64_t unbox_fix(Val v) {
    /* Portable arithmetic right shift by 3 */
    uint64_t u = v;
    if (u & (1ULL << 63)) return (int64_t)(~((~u) >> 3));
    return (int64_t)(u >> 3);
}
static inline Val make_sym(uint32_t id)     { return ((uint64_t)id << 3) | TAG_SYM; }
static inline uint32_t sym_id(Val v)        { return (uint32_t)(v >> 3); }
static inline Val make_builtin(uint16_t id) { return ((uint64_t)id << 3) | TAG_BUILTIN; }
static inline uint16_t builtin_id(Val v)    { return (uint16_t)(v >> 3); }

typedef struct Pair {
    Val car;
    Val cdr;
} Pair;

static inline Val make_pair_val(Pair *p) { return ((Val)(uintptr_t)p) | TAG_PAIR; }
static inline Pair *as_pair(Val v)       { return (Pair *)(uintptr_t)(v - TAG_PAIR); }

/* Every pair slab fits in one aligned address window, so a tagged pair can
   recover its mark/age bitmaps without searching the VM's slab array. */
#define PAIR_SLAB_BYTES (1u << 20)
#define PAIR_SLAB_WORDS 992u
#define PAIR_SLAB_CAP (64u * PAIR_SLAB_WORDS)

typedef struct {
    uint32_t used;
    uint8_t has_young;
    uint8_t in_worker;
    uint64_t allocated[PAIR_SLAB_WORDS];
    uint64_t old[PAIR_SLAB_WORDS];
    uint64_t marked[PAIR_SLAB_WORDS];
    Pair pairs[PAIR_SLAB_CAP];
} PairSlab;

_Static_assert(sizeof(PairSlab) <= PAIR_SLAB_BYTES, "pair slab must fit its address window");

static inline PairSlab *pair_slab(Pair *p) {
    return (PairSlab *)((uintptr_t)p & ~(uintptr_t)(PAIR_SLAB_BYTES - 1u));
}

typedef enum {
    OBJ_STR = 1,
    OBJ_BIGINT,
    OBJ_F64,
    OBJ_VEC,
    OBJ_I64VEC,
    OBJ_VTREE,
    OBJ_HLEAF,
    OBJ_HBRANCH,
    OBJ_MAP,
    OBJ_CLO,
    OBJ_FUTURE,
    OBJ_MV
} ObjKind;

typedef struct ObjHdr {
    struct ObjHdr *next;
    uint8_t kind;
    uint8_t marked;
    uint8_t old;
    uint8_t remembered;
    uint32_t aux;
    size_t alloc_bytes;
} ObjHdr;

#define OBJ_POOL_STEP 16u
#define OBJ_POOL_MAX 320u
#define OBJ_POOL_PAGE (32u * 1024u)

typedef struct ObjPage {
    _Alignas(max_align_t) struct ObjPage *next;
} ObjPage;

_Static_assert(OBJ_POOL_STEP % _Alignof(ObjHdr) == 0, "object pool slots must be aligned");

static inline Val make_obj_val(void *p) { return ((Val)(uintptr_t)p) | TAG_OBJ; }
static inline ObjHdr *as_obj(Val v)     { return (ObjHdr *)(uintptr_t)(v - TAG_OBJ); }
static inline bool is_obj_kind(Val v, ObjKind k) { return is_obj(v) && as_obj(v)->kind == (uint8_t)k; }
static inline bool is_int_val(Val v) { return is_fix(v) || is_obj_kind(v, OBJ_BIGINT); }
/* `fixnump`: true only for a 61-bit tagged fixnum (tag 0). A heap BigInt, an f64 and every
   non-numeric value answer nil, which is exactly what narrows `int` down to `i64`. */
static inline bool is_fixnum_val(Val v) { return is_fix(v); }
static inline bool is_num_val(Val v) { return is_fix(v) || is_obj_kind(v, OBJ_BIGINT) || is_obj_kind(v, OBJ_F64); }

typedef struct {
    ObjHdr h;
    size_t len;
    uint64_t hash;
    uint8_t has_hash;
    char data[];
} ObjStr;

typedef struct {
    ObjHdr h;
    int8_t sign; /* +1 or -1; 0 never stored as BigInt */
    uint32_t nlimbs;
    uint32_t limbs[]; /* little-endian base 2^32 */
} ObjBigInt;

typedef struct {
    ObjHdr h;
    double d;
} ObjF64;

typedef struct {
    ObjHdr h;
    size_t len;
    Val elems[];
} ObjVec;

typedef struct {
    ObjHdr h;
    uint32_t count;
    Val slots[];
} ObjVTree;
_Static_assert(sizeof(ObjVTree) + 32u * sizeof(Val) <= OBJ_POOL_MAX, "ObjVTree(32) must fit object pool");

typedef struct {
    ObjHdr h;
    size_t len;
    Val root;
    uint8_t shift;
    Val elems[]; /* flat when len <= 32 (root == VAL_NIL); 32-way OBJ_VTREE when len > 32 */
} ObjI64Vec;

static inline Val i64v_get(const ObjI64Vec *iv, size_t idx) {
    if (is_nil(iv->root)) return iv->elems[idx];
    Val cur = iv->root;
    for (uint32_t sh = iv->shift; sh > 0; sh -= 5u) cur = ((ObjVTree *)as_obj(cur))->slots[(idx >> sh) & 31u];
    return ((ObjVTree *)as_obj(cur))->slots[idx & 31u];
}

typedef struct { const ObjVTree *stk[13]; uint8_t idx[13]; int top; const Val *flat; size_t flat_len; } I64VCur;

static inline void i64v_cur_init(I64VCur *c, const ObjI64Vec *iv) {
    c->top = 0; c->flat = NULL; c->flat_len = 0;
    if (iv->len == 0) return;
    if (is_nil(iv->root)) { c->flat = iv->elems; c->flat_len = iv->len; return; }
    Val node = iv->root;
    for (int d = (int)(iv->shift / 5u); d >= 0; d--) {
        const ObjVTree *t = (const ObjVTree *)as_obj(node);
        c->stk[c->top] = t; c->idx[c->top++] = 0;
        if (d > 0) node = t->slots[0];
    }
}

static inline const Val *i64v_cur_next(I64VCur *c, size_t *out_cnt) {
    if (c->flat) { const Val *p = c->flat; *out_cnt = c->flat_len; c->flat = NULL; return p; }
    if (c->top <= 0) return NULL;
    int lv = c->top - 1, d = lv - 1;
    const ObjVTree *lf = c->stk[lv]; *out_cnt = lf->count;
    while (d >= 0 && (uint32_t)(c->idx[d] + 1u) >= c->stk[d]->count) d--;
    if (d < 0) { c->top = 0; } else {
        c->idx[d]++; Val node = c->stk[d]->slots[c->idx[d]];
        for (int k = d + 1; k <= lv; k++) {
            const ObjVTree *t = (const ObjVTree *)as_obj(node);
            c->stk[k] = t; c->idx[k] = 0;
            if (k < lv) node = t->slots[0];
        }
    }
    return lf->slots;
}

static int int_cmp(Val av, Val bv);
static int i64v_cmp(const ObjI64Vec *vx, const ObjI64Vec *vy) {
    if (vx->len != vy->len) return (vx->len < vy->len) ? -1 : 1;
    if (vx->len == 0) return 0;
    if (is_nil(vx->root)) {
        for (size_t i = 0; i < vx->len; i++) {
            Val a = vx->elems[i], b = vy->elems[i];
            if (a != b) { int c = int_cmp(a, b); if (c != 0) return c; }
        }
        return 0;
    }
    if (vx->root == vy->root) return 0;
    const ObjVTree *sx[13], *sy[13]; uint8_t si[13];
    int lv = (int)(vx->shift / 5u), sp = 0;
    sx[0] = (const ObjVTree *)as_obj(vx->root); sy[0] = (const ObjVTree *)as_obj(vy->root); si[0] = 0;
    while (sp >= 0) {
        const ObjVTree *tx = sx[sp], *ty = sy[sp]; uint8_t k = si[sp];
        if (k >= tx->count) { sp--; continue; }
        si[sp] = (uint8_t)(k + 1u);
        Val a = tx->slots[k], b = ty->slots[k];
        if (a == b) continue;
        if (sp == lv) { int c = int_cmp(a, b); if (c != 0) return c; }
        else { sp++; sx[sp] = (const ObjVTree *)as_obj(a); sy[sp] = (const ObjVTree *)as_obj(b); si[sp] = 0; }
    }
    return 0;
}

typedef struct {
    ObjHdr h;
    uint64_t hash;
    uint32_t count;
    Val kv[]; /* 2 * count: key, val */
} ObjHLeaf;

typedef struct {
    ObjHdr h;
    uint32_t bitmap;
    Val children[]; /* popcount(bitmap) */
} ObjHBranch;

typedef struct {
    ObjHdr h;
    Val root; /* VAL_NIL or OBJ_HLEAF / OBJ_HBRANCH */
    size_t len;
    uint64_t hash;
    uint8_t has_hash;
} ObjMap;

typedef struct Proto Proto;

typedef struct {
    ObjHdr h;
    Proto *proto;
    uint32_t nupvals;
    Val upvals[];
} ObjClo;

typedef struct {
    ObjHdr h;
    uint8_t state; /* 0=pending, 1=done, 2=err */
    Val clo;
    Val val;
    Val err_str;
} ObjFuture;

typedef struct {
    ObjHdr h;
    uint32_t count;
    Val vals[];
} ObjMV;

typedef struct {
    uint8_t is_local;
    uint32_t index; /* local slot (< 65536) or enclosing upvalue index (can exceed 65535) */
} UpvalDesc;

typedef struct {
    int64_t min_key;
    uint32_t span;
    uint32_t default_pc;
    uint32_t *targets;
} JumpTable;

struct Proto {
    char *name;
    size_t name_len; /* byte length of name (symbol names may contain NUL bytes) */
    uint16_t arity, max_stack; /* arity includes packed rest list if present */
    bool has_rest;
    uint32_t *code;    uint32_t code_len, code_cap;
    Val *consts;       uint32_t nconsts, const_cap;
    UpvalDesc *upvals; uint32_t nupvals, upval_cap;
    Proto **subprotos; uint32_t nsubprotos, subproto_cap;
    JumpTable *jtables; uint32_t njtables, jtable_cap;
};

typedef struct {
    char *name;
    size_t len;
    uint64_t hash;
    Val name_str; /* lazily cached immutable ObjStr for (str sym) / (symbol-to-string sym) */
} SymEntry;

typedef struct {
    ObjClo *clo; /* NULL for top-level script frame */
    Proto *proto;
    uint32_t pc;
    uint8_t unwrap_ret;
    size_t fp;
    size_t fn_slot;
} Frame;

typedef struct {
    size_t frame_top;
    size_t sp;
    size_t root_top;
    uint32_t end_pc;
    size_t c_depth;
} CatchEntry;

#define JMP_ERROR  1
#define JMP_RETURN 2
#define JMP_IMPURE 3
#define S0_MAX_DEPTH 1024u
#define S0_MAX_C_DEPTH 256u
/* Max nesting of C-recursive structural helpers (map keys that are maps in equal / map-keys ordering).
   Matches the native 512-level equal depth; deeper inputs raise "Maximum recursion depth exceeded". */
#define S0_MAX_REC_DEPTH 512u
/* Max live (non-tail) call frames in plain evaluation; native raises "Stack overflow". */
#define S0_MAX_EVAL_DEPTH 100000u

typedef struct CompCleanup {
    struct CompCleanup *prev;
    void *ptr;
} CompCleanup;

struct S0ParentCtx;
typedef struct TrapFrame {
    struct TrapFrame *prev;
    jmp_buf env;
    size_t frame_top, sp, root_top, catch_top, c_depth;
    size_t expand_lex_top, compile_depth, expand_depth, rec_depth;
    CompCleanup *cleanup_head;
    struct S0ParentCtx *active_pctx;
} TrapFrame;

/* Pre-interned special symbol IDs */
typedef struct {
    uint32_t t, quote, sym_quasiquote, sym_unquote, sym_unquote_splicing, sym_defmacro;
    uint32_t sym_if, sym_cond, sym_case, sym_else, sym_otherwise;
    uint32_t sym_and, sym_or, sym_let, sym_par_let, sym_let_star, sym_thread_last;
    uint32_t sym_future, sym_values, sym_mv_let, sym_bind, sym_lambda;
    uint32_t sym_defun, sym_def, sym_defun_local, sym_def_local, sym_type;
    uint32_t sym_arrow, sym_requires, sym_ensures, sym_decreases;
    uint32_t sym_progn, sym_catch_return, sym_return_val, sym_xa_vec_lit;
    uint32_t sym_dot, sym_list, sym_ok, sym_err;
    uint32_t sym_rest, sym_xam_mid, sym_s0_mg;
    uint32_t sym_match, sym_recv_match, sym_when_kw, sym_after_kw, sym_underscore;
    uint32_t sym_if_some, sym_when_some, sym_if_match, sym_when_match;
    uint32_t sym_record, sym_colon;
    uint32_t sym_trait, sym_impl, sym_super_kw, sym_pack_dyn;
    uint32_t sym_pairp, sym_null, sym_eq, sym_equal, sym_fx_eq, sym_vec_ref, sym_car, sym_cdr;
} SpecialSyms;

/* One Wave-T9C `(impl (Trait Type) (def method ...))` method lowered to its global
   `__xat_impl_<trait>_<type>_<method>` function, kept so the bare method name can be given a type-dispatching
   forwarder covering every impl seen so far. `dispatched` marks the entries that forwarder already serves. */
typedef struct {
    uint32_t trait_sym;
    uint32_t type_sym;
    uint32_t method_sym;
    uint32_t fn_sym;
    uint16_t nparams;
    uint8_t dispatched;
    /* Wave-T15: number of target positions (1 for a Wave-T9C impl) and the type name of each position, up to
       S0_MAX_TUPLE; `type_sym` holds the interned tuple key of a multi-position impl (its owner identity). */
    uint8_t ntys;
    uint32_t tys[8];
} S0Impl;

#define S0_MAX_TUPLE 8

/* Wave-T15: one declared trait, recorded when its declaration is validated, so a multi-parameter impl's
   forwarder knows which argument positions determine which trait parameter. `pos_tp[k]` is the index of the
   trait parameter method parameter k is declared with (bare), or -1. */
typedef struct {
    uint32_t method_sym;
    uint8_t nparams;
    int8_t pos_tp[64];
} S0TraitMethod;

typedef struct {
    uint32_t trait_sym;
    uint8_t ntps;
    uint32_t tps[8];
    S0TraitMethod *methods;
    size_t nmethods;
} S0Trait;

typedef struct {
    uint32_t sym_id;
    Val clo;
    uint16_t nfix;
    bool has_rest;
} MacroEntry;

typedef struct VM {
    /* Symbol table & globals */
    SymEntry *syms;
    uint32_t nsyms, sym_cap, sym_ht_cap;
    int32_t *sym_ht;
    Val *globals;
    SpecialSyms sp_syms;
    /* Builtin metadata */
    const char **builtin_names;
    uint16_t nbuiltins;
    bool builtins_pristine;
    /* Pure defmacro registry & hygienic expander state (GC-rooted) */
    MacroEntry *macros;
    size_t nmacros, macro_cap;
    Val macro_mid;
    uint32_t *expand_lex;
    size_t expand_lex_top, expand_lex_cap;
    /* Wave-T9C/T15 lowered trait `impl` methods (dispatcher synthesis only; holds no Val) */
    S0Impl *impls;   size_t nimpls, impl_cap;
    S0Trait *traits; size_t ntraits, trait_cap;
    /* Heap & GC */
    PairSlab **pair_slabs; /* allocation order; only the last slab can have unused slots */
    size_t npair_slabs, pair_slab_cap;
    Pair *pair_free;
    ObjHdr *young_objs, *old_objs, *pf_old_objs;
    struct S0ParentCtx *active_pctx;
    ObjPage *obj_pages;
    ObjHdr *obj_free[OBJ_POOL_MAX / OBJ_POOL_STEP];
    ObjHdr **remembered;
    size_t remembered_len, remembered_cap;
    Val *dirty_roots;     size_t dirty_roots_len, dirty_roots_cap;
    PairSlab **dirty_slabs; size_t dirty_slabs_len, dirty_slabs_cap;
    Val *deser_objs;      size_t deser_objs_len, deser_objs_cap;
    size_t young_bytes, old_bytes, nursery_limit, major_limit;
    size_t peak_bytes; /* largest young_bytes + old_bytes any collection has found */
    unsigned minor_count, max_minor;
    bool gc_stress;
    size_t gc_count, major_gc_count;
    uint32_t next_obj_id;
    Val *mark_stack;
    size_t mark_top, mark_cap;
    /* Compiled prototypes (constant pools rooted by GC) */
    Proto **protos;
    size_t nprotos, proto_cap;
    /* Cached singletons (rooted) */
    Val empty_map, empty_str, empty_vec, empty_i64vec;
    Val byte_strs[256]; /* lazily built 1-byte strings shared by bytes-byte (native returns one object per byte) */
    /* Execution stacks */
    Val *vstack;       size_t sp, vstack_cap;
    Frame *frames;     size_t frame_top, frame_cap;
    Val *lit_tab;      size_t lit_cap, lit_n; /* program-wide pool of string / bigint literals */
    size_t eval_limit, frame_hwm;
    Val *roots;        size_t root_top, root_cap;
    CatchEntry *catches; size_t catch_top, catch_cap, c_depth;
    /* Error / non-local return traps (intrusive C-stack linked list; jmp_buf never moves) */
    TrapFrame *trap_head;
    CompCleanup *cleanup_head;
    size_t compile_depth, expand_depth, rec_depth;
    char err_msg[2048];
    Val return_signal_val;
    int xa_try_depth;
    bool in_sandbox, in_pmap_worker;
    int pmap_jobs; /* 0 = auto, 1 = serial, >1 = max fork() workers */
    struct S0PmapReport *pmap_report; /* self-test only: filled by every parallel pmap that succeeds */
    bool has_fuel;
    uint64_t fuel_left;
    size_t mem_limit;         /* 0 = unlimited; sandbox cumulative allocation limit */
    size_t total_alloc_bytes; /* cumulative bytes allocated in sandbox */
    /* CLI args */
    int cli_argc;
    char **cli_argv;
} VM;

/* =========================================================================
 * 3. Utility & Error / Trap Helpers
 * ========================================================================= */

static void *xmalloc(size_t n) {
    void *p = malloc(n ? n : 1);
    if (!p) {
        fprintf(stderr, "stage0_vm: out of memory (%zu bytes)\n", n);
        exit(1);
    }
    return p;
}

static void *xcalloc(size_t nmemb, size_t size) {
    void *p = calloc(nmemb ? nmemb : 1, size ? size : 1);
    if (!p) {
        fprintf(stderr, "stage0_vm: out of memory (%zu * %zu bytes)\n", nmemb, size);
        exit(1);
    }
    return p;
}

static void *xrealloc(void *ptr, size_t n) {
    void *p = realloc(ptr, n ? n : 1);
    if (!p) {
        fprintf(stderr, "stage0_vm: out of memory (realloc %zu bytes)\n", n);
        exit(1);
    }
    return p;
}

static inline void vm_cleanup_push(VM *vm, CompCleanup *cc, void *ptr) {
    cc->prev = vm->cleanup_head;
    cc->ptr = ptr;
    vm->cleanup_head = cc;
}

static inline void vm_cleanup_pop(VM *vm, CompCleanup *cc) { vm->cleanup_head = cc->prev; }

static inline void vm_cleanup_unwind(VM *vm, CompCleanup *target) {
    while (vm->cleanup_head && vm->cleanup_head != target) {
        CompCleanup *cc = vm->cleanup_head;
        vm->cleanup_head = cc->prev;
        if (cc->ptr) { free(cc->ptr); cc->ptr = NULL; }
    }
}

static void vm_errorf(VM *vm, const char *fmt, ...) __attribute__((noreturn, format(printf, 2, 3)));
static void vm_errorf(VM *vm, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(vm->err_msg, sizeof(vm->err_msg), fmt, ap);
    va_end(ap);
    if (vm->trap_head) {
        vm_cleanup_unwind(vm, vm->trap_head->cleanup_head);
        vm->compile_depth = vm->trap_head->compile_depth;
        vm->expand_depth = vm->trap_head->expand_depth;
        vm->rec_depth = vm->trap_head->rec_depth;
        vm->active_pctx = vm->trap_head->active_pctx;
        longjmp(vm->trap_head->env, JMP_ERROR);
    }
    fprintf(stderr, "LispError: %s\n", vm->err_msg);
    exit(1);
}

static inline void vm_trap_push(VM *vm, TrapFrame *tf) {
    tf->prev = vm->trap_head;
    tf->frame_top = vm->frame_top;
    tf->sp = vm->sp;
    tf->root_top = vm->root_top;
    tf->catch_top = vm->catch_top;
    tf->c_depth = vm->c_depth;
    tf->expand_lex_top = vm->expand_lex_top;
    tf->compile_depth = vm->compile_depth;
    tf->expand_depth = vm->expand_depth;
    tf->rec_depth = vm->rec_depth;
    tf->cleanup_head = vm->cleanup_head;
    tf->active_pctx = vm->active_pctx;
    vm->trap_head = tf;
}

static inline void vm_trap_pop(VM *vm, TrapFrame *tf) { vm->trap_head = tf->prev; }

static inline void vm_trap_restore(VM *vm, const TrapFrame *tf) {
    vm_cleanup_unwind(vm, tf->cleanup_head);
    vm->frame_top = tf->frame_top;
    vm->sp = tf->sp;
    vm->root_top = tf->root_top;
    vm->catch_top = tf->catch_top;
    vm->c_depth = tf->c_depth;
    vm->expand_lex_top = tf->expand_lex_top;
    vm->compile_depth = tf->compile_depth;
    vm->expand_depth = tf->expand_depth;
    vm->rec_depth = tf->rec_depth;
    vm->active_pctx = tf->active_pctx;
    vm->trap_head = tf->prev;
}

static inline void root_push(VM *vm, Val v) {
    if (vm->root_top == vm->root_cap) {
        vm->root_cap = vm->root_cap ? vm->root_cap * 2 : 1024;
        vm->roots = xrealloc(vm->roots, vm->root_cap * sizeof(Val));
    }
    vm->roots[vm->root_top++] = v;
}

static inline void vstack_ensure(VM *vm, size_t extra) {
    if (vm->sp + extra > vm->vstack_cap) {
        size_t nc = vm->vstack_cap ? vm->vstack_cap * 2 : 4096;
        while (nc < vm->sp + extra) nc *= 2;
        vm->vstack = xrealloc(vm->vstack, nc * sizeof(Val));
        vm->vstack_cap = nc;
    }
}

static inline void frames_ensure(VM *vm, size_t extra) {
    if (vm->frame_top + extra > vm->frame_cap) {
        size_t nc = vm->frame_cap ? vm->frame_cap * 2 : 1024;
        while (nc < vm->frame_top + extra) nc *= 2;
        vm->frames = xrealloc(vm->frames, nc * sizeof(Frame));
        vm->frame_cap = nc;
    }
}

/* =========================================================================
 * 4. Heap Allocation & Exact Safe-Point Generational Mark-Sweep GC
 * ========================================================================= */

/* Bound floating garbage in the old generation by both size and age. */
#define S0_NURSERY_LIMIT ((size_t)64u << 20)
#define S0_MAJOR_MIN_LIMIT ((size_t)128u << 20)
#define S0_MAX_MINOR_COUNT 16u
/* Pmap workers run side by side, each with its own heap, so they keep a nursery that fits a CPU cache and
   start a major collection from the bytes they hold instead of from a count of minor collections. */
#define S0_WORKER_NURSERY ((size_t)1u << 20)
#define S0_WORKER_MAJOR_MIN ((size_t)64u << 20)

static PairSlab *new_pair_slab(VM *vm) {
    PairSlab *s = aligned_alloc(PAIR_SLAB_BYTES, PAIR_SLAB_BYTES);
    if (!s) {
        fprintf(stderr, "stage0_vm: out of memory (pair slab)\n");
        exit(1);
    }
    s->used = 0;
    s->has_young = 0;
    s->in_worker = vm->in_pmap_worker ? 1u : 0u;
    memset(s->allocated, 0, sizeof(s->allocated));
    memset(s->old, 0, sizeof(s->old));
    memset(s->marked, 0, sizeof(s->marked));
    if (vm->npair_slabs == vm->pair_slab_cap) {
        vm->pair_slab_cap = vm->pair_slab_cap ? vm->pair_slab_cap * 2 : 16;
        vm->pair_slabs = xrealloc(vm->pair_slabs, vm->pair_slab_cap * sizeof(PairSlab *));
    }
    vm->pair_slabs[vm->npair_slabs++] = s;
    return s;
}

static inline void vm_charge_alloc(VM *vm, size_t sz) {
    if (vm->mem_limit > 0) {
        if (sz > vm->mem_limit || vm->total_alloc_bytes > vm->mem_limit - sz) {
            vm_errorf(vm, "Sandbox memory limit exceeded");
        }
        vm->total_alloc_bytes += sz;
    }
}

static inline Val alloc_pair(VM *vm, Val car, Val cdr) {
    vm_charge_alloc(vm, sizeof(Pair));
    PairSlab *s;
    Pair *p = vm->pair_free;
    size_t i;
    if (p) {
        vm->pair_free = (Pair *)(uintptr_t)p->car;
        s = pair_slab(p);
        i = (size_t)(p - s->pairs);
    } else {
        s = vm->npair_slabs ? vm->pair_slabs[vm->npair_slabs - 1] : NULL;
        if (!s || s->used == PAIR_SLAB_CAP) s = new_pair_slab(vm);
        i = s->used++;
        p = &s->pairs[i];
    }
    s->allocated[i >> 6] |= UINT64_C(1) << (i & 63u);
    if (!s->has_young) {
        s->has_young = 1;
        if (vm->dirty_slabs_len == vm->dirty_slabs_cap) {
            vm->dirty_slabs_cap = vm->dirty_slabs_cap ? vm->dirty_slabs_cap * 2u : 16u;
            vm->dirty_slabs = xrealloc(vm->dirty_slabs, vm->dirty_slabs_cap * sizeof(*vm->dirty_slabs));
        }
        vm->dirty_slabs[vm->dirty_slabs_len++] = s;
    }
    S0_UNPOISON(p, sizeof(*p));
    p->car = car;
    p->cdr = cdr;
    vm->young_bytes += sizeof(Pair);
    return make_pair_val(p);
}

/* Fixed-size pages amortize malloc/free for small immutable nodes. Larger
   objects still go directly to libc and can be returned on every collection. */
static inline size_t obj_pool_class(size_t bytes) { return (bytes - 1u) / OBJ_POOL_STEP; }

static ObjHdr *obj_pool_refill(VM *vm, size_t stride) {
    ObjPage *page = xmalloc(OBJ_POOL_PAGE);
    page->next = vm->obj_pages;
    vm->obj_pages = page;
    char *base = (char *)(page + 1);
    size_t count = (OBJ_POOL_PAGE - sizeof(*page)) / stride;
    ObjHdr *head = NULL;
    for (size_t i = count; i > 0; i--) {
        ObjHdr *o = (ObjHdr *)(base + (i - 1u) * stride);
        o->next = head;
        S0_POISON((char *)o + sizeof(o->next), stride - sizeof(o->next));
        head = o;
    }
    return head;
}

static void *alloc_obj(VM *vm, ObjKind kind, size_t total_bytes) {
    vm_charge_alloc(vm, total_bytes);
    ObjHdr *o;
    if (total_bytes <= OBJ_POOL_MAX) {
        size_t c = obj_pool_class(total_bytes);
        o = vm->obj_free[c];
        if (!o) o = obj_pool_refill(vm, (c + 1u) * OBJ_POOL_STEP);
        vm->obj_free[c] = o->next;
        S0_UNPOISON(o, total_bytes);
    } else {
        o = xmalloc(total_bytes);
    }
    o->next = vm->young_objs;
    o->kind = (uint8_t)kind;
    o->marked = 0;
    o->old = 0;
    o->remembered = 0;
    o->aux = 0;
    o->alloc_bytes = total_bytes;
    vm->young_objs = o;
    vm->young_bytes += total_bytes;
    return o;
}

/* Only delayed future and pmap result stores can mutate an object after it
   has crossed a safepoint. Record the old owner, not the young target. */
static inline void gc_store(VM *vm, ObjHdr *owner, Val *slot, Val value) {
    *slot = value;
    if (!owner->old || owner->remembered || (!is_pair(value) && !is_obj(value))) return;
    if (vm->remembered_len == vm->remembered_cap) {
        vm->remembered_cap = vm->remembered_cap ? vm->remembered_cap * 2 : 64;
        vm->remembered = xrealloc(vm->remembered, vm->remembered_cap * sizeof(*vm->remembered));
    }
    vm->remembered[vm->remembered_len++] = owner;
    owner->remembered = 1;
}

static inline void gc_dirty_root(VM *vm, Val v) {
    if (!is_pair(v) && (!is_obj(v) || as_obj(v)->old)) return;
    if (vm->dirty_roots_len == vm->dirty_roots_cap) {
        vm->dirty_roots_cap = vm->dirty_roots_cap ? vm->dirty_roots_cap * 2u : 64u;
        vm->dirty_roots = xrealloc(vm->dirty_roots, vm->dirty_roots_cap * sizeof(Val));
    }
    vm->dirty_roots[vm->dirty_roots_len++] = v;
}

static inline void mark_push_gen(VM *vm, Val v, bool major) {
    if (!is_pair(v) && !is_obj(v)) return;
    if (is_obj(v)) {
        uint8_t age = as_obj(v)->old;
        if (!major ? (age != 0) : (vm->in_pmap_worker && age == 1)) return;
    }
    if (vm->mark_top == vm->mark_cap) {
        vm->mark_cap = vm->mark_cap ? vm->mark_cap * 2 : 4096;
        vm->mark_stack = xrealloc(vm->mark_stack, vm->mark_cap * sizeof(Val));
    }
    vm->mark_stack[vm->mark_top++] = v;
}

static inline bool mark_pair_bit(const VM *vm, Pair *p, bool major) {
    PairSlab *s = pair_slab(p);
    if (vm->in_pmap_worker && !s->in_worker) return false;
    size_t i = (size_t)(p - s->pairs);
    uint64_t bit = UINT64_C(1) << (i & 63u);
    size_t w = i >> 6;
    if ((s->marked[w] & bit) || (!major && (s->old[w] & bit))) return false;
    s->marked[w] |= bit;
    return true;
}

static void gc_scan_obj(VM *vm, ObjHdr *o, bool major) {
    switch ((ObjKind)o->kind) {
    case OBJ_STR:
    case OBJ_BIGINT:
    case OBJ_F64:
        break;
    case OBJ_VEC: {
        ObjVec *vec = (ObjVec *)o;
        for (size_t i = 0; i < vec->len; i++) mark_push_gen(vm, vec->elems[i], major);
        break;
    }
    case OBJ_I64VEC: {
        ObjI64Vec *iv = (ObjI64Vec *)o;
        if (is_nil(iv->root)) { for (size_t i = 0; i < iv->len; i++) mark_push_gen(vm, iv->elems[i], major); }
        else mark_push_gen(vm, iv->root, major);
        break;
    }
    case OBJ_VTREE: {
        ObjVTree *vt = (ObjVTree *)o;
        for (uint32_t i = 0; i < vt->count; i++) mark_push_gen(vm, vt->slots[i], major);
        break;
    }
    case OBJ_HLEAF: {
        ObjHLeaf *lf = (ObjHLeaf *)o;
        for (size_t i = 0; i < (size_t)lf->count * 2u; i++) mark_push_gen(vm, lf->kv[i], major);
        break;
    }
    case OBJ_HBRANCH: {
        ObjHBranch *br = (ObjHBranch *)o;
        int n = __builtin_popcount(br->bitmap);
        for (int i = 0; i < n; i++) mark_push_gen(vm, br->children[i], major);
        break;
    }
    case OBJ_MAP:
        mark_push_gen(vm, ((ObjMap *)o)->root, major);
        break;
    case OBJ_CLO: {
        ObjClo *c = (ObjClo *)o;
        for (uint32_t i = 0; i < c->nupvals; i++) mark_push_gen(vm, c->upvals[i], major);
        break;
    }
    case OBJ_FUTURE: {
        ObjFuture *f = (ObjFuture *)o;
        mark_push_gen(vm, f->clo, major);
        mark_push_gen(vm, f->val, major);
        mark_push_gen(vm, f->err_str, major);
        break;
    }
    case OBJ_MV: {
        ObjMV *mv = (ObjMV *)o;
        for (uint32_t i = 0; i < mv->count; i++) mark_push_gen(vm, mv->vals[i], major);
        break;
    }
    }
}

static void gc_drain_mark_stack(VM *vm, bool major) {
    while (vm->mark_top > 0) {
        Val v = vm->mark_stack[--vm->mark_top];
        if (is_pair(v)) {
            Pair *p = as_pair(v);
            if (!mark_pair_bit(vm, p, major)) continue;
            mark_push_gen(vm, p->cdr, major);
            mark_push_gen(vm, p->car, major);
        } else {
            ObjHdr *o = as_obj(v);
            if (o->marked || (!major && o->old) || (vm->in_pmap_worker && o->old == 1)) continue;
            o->marked = 1;
            gc_scan_obj(vm, o, major);
        }
    }
}

static size_t gc_sweep_objects(VM *vm, ObjHdr *o, ObjHdr *stop) {
    size_t live_bytes = 0;
    while (o != stop) {
        ObjHdr *next = o->next;
        if (o->marked) {
            o->marked = 0;
            if (!o->old) o->old = vm->in_pmap_worker ? 2 : 1;
            live_bytes += o->alloc_bytes;
            o->next = vm->old_objs;
            vm->old_objs = o;
        } else if (o->alloc_bytes <= OBJ_POOL_MAX) {
            size_t c = obj_pool_class(o->alloc_bytes);
            o->next = vm->obj_free[c];
            vm->obj_free[c] = o;
            S0_POISON((char *)o + sizeof(o->next), (c + 1u) * OBJ_POOL_STEP - sizeof(o->next));
        } else {
            free(o);
        }
        o = next;
    }
    return live_bytes;
}

/* Minor collections trace only the nursery and promote its survivors in place.
   No pair/object moves, so identity, symbol/global lookups and HAMT roots are
   unchanged. A major collection traces both generations and reclaims old garbage. */
static void s0_pctx_prune_all(VM *vm);
static void gc_collect(VM *vm, bool major) {
    if (vm->young_bytes + vm->old_bytes > vm->peak_bytes) vm->peak_bytes = vm->young_bytes + vm->old_bytes;
    /* 1. Mark roots: major scans full registries; minor scans only O(dirty) newly-rooted values. */
    if (major) {
        for (uint32_t i = 0; i < vm->nsyms; i++) {
            mark_push_gen(vm, vm->globals[i], true);
            if (vm->syms[i].name_str != VAL_NIL) mark_push_gen(vm, vm->syms[i].name_str, true);
        }
        for (size_t i = 0; i < vm->nprotos; i++) {
            Proto *pr = vm->protos[i];
            for (uint32_t j = 0; j < pr->nconsts; j++) mark_push_gen(vm, pr->consts[j], true);
        }
        for (size_t i = 0; i < vm->lit_cap; i++) if (vm->lit_tab[i] != VAL_UNDEF) mark_push_gen(vm, vm->lit_tab[i], true);
        for (size_t i = 0; i < 256u; i++) mark_push_gen(vm, vm->byte_strs[i], true);
        for (size_t i = 0; i < vm->nmacros; i++) mark_push_gen(vm, vm->macros[i].clo, true);
    } else {
        for (size_t i = 0; i < vm->dirty_roots_len; i++) mark_push_gen(vm, vm->dirty_roots[i], false);
    }
    vm->dirty_roots_len = 0;
    for (size_t i = 0; i < vm->sp; i++) mark_push_gen(vm, vm->vstack[i], major);
    for (size_t i = 0; i < vm->frame_top; i++) {
        if (vm->frames[i].clo) mark_push_gen(vm, make_obj_val(vm->frames[i].clo), major);
    }
    for (size_t i = 0; i < vm->root_top; i++) mark_push_gen(vm, vm->roots[i], major);
    for (size_t i = 0; i < vm->deser_objs_len; i++) mark_push_gen(vm, vm->deser_objs[i], major);
    mark_push_gen(vm, vm->empty_map, major);
    mark_push_gen(vm, vm->empty_str, major);
    mark_push_gen(vm, vm->empty_vec, major);
    mark_push_gen(vm, vm->empty_i64vec, major);
    mark_push_gen(vm, vm->return_signal_val, major);
    mark_push_gen(vm, vm->macro_mid, major);
    /* An old container may have acquired young children since promotion. */
    for (size_t i = 0; i < vm->remembered_len; i++) {
        ObjHdr *o = vm->remembered[i];
        if (!major) gc_scan_obj(vm, o, false);
        o->remembered = 0;
    }
    vm->remembered_len = 0;
    gc_drain_mark_stack(vm, major);
    if (major && vm->active_pctx) s0_pctx_prune_all(vm);
    /* Sweep pairs: major scans all slabs; minor visits only dirty slabs in O(dirty_slabs). */
    size_t live_bytes = 0;
    Pair *free_pairs = vm->pair_free;
    PairSlab **slabs = major ? vm->pair_slabs : vm->dirty_slabs;
    size_t nslabs = major ? vm->npair_slabs : vm->dirty_slabs_len;
    for (size_t s = 0; s < nslabs; s++) {
        PairSlab *sl = slabs[s];
        if (vm->in_pmap_worker && !sl->in_worker) continue;
        size_t words = (sl->used + 63u) >> 6;
        for (size_t w = 0; w < words; w++) {
            uint64_t marked = sl->marked[w];
            uint64_t surviving = marked | (major ? 0 : sl->old[w]);
            uint64_t dead = sl->allocated[w] & ~surviving;
            if (marked) live_bytes += (size_t)__builtin_popcountll(marked) * sizeof(Pair);
            sl->allocated[w] = sl->old[w] = surviving;
            sl->marked[w] = 0;
            while (dead) {
                size_t i = w * 64u + (size_t)__builtin_ctzll(dead);
                Pair *p = &sl->pairs[i];
                p->car = (Val)(uintptr_t)free_pairs;
                S0_POISON(&p->cdr, sizeof(p->cdr));
                free_pairs = p;
                dead &= dead - 1u;
            }
        }
        sl->has_young = 0;
    }
    vm->dirty_slabs_len = 0;
    vm->pair_free = free_pairs;
    if (major) {
        ObjHdr *old = vm->old_objs, *stop = vm->in_pmap_worker ? vm->pf_old_objs : NULL;
        vm->old_objs = stop;
        live_bytes += gc_sweep_objects(vm, old, stop);
    }
    live_bytes += gc_sweep_objects(vm, vm->young_objs, NULL);
    vm->young_objs = NULL;
    vm->young_bytes = 0;
    if (major) {
        vm->old_bytes = live_bytes;
        vm->major_limit = live_bytes > SIZE_MAX / 2 ? SIZE_MAX : live_bytes * 2u;
        size_t min_lim = vm->nursery_limit > S0_MAJOR_MIN_LIMIT ? vm->nursery_limit * 2u : S0_MAJOR_MIN_LIMIT;
        if (vm->in_pmap_worker) min_lim = S0_WORKER_MAJOR_MIN;
        if (vm->major_limit < min_lim) vm->major_limit = min_lim;
        vm->minor_count = 0;
        vm->major_gc_count++;
    } else {
        vm->old_bytes += live_bytes;
        vm->minor_count++;
    }
    vm->gc_count++;
}

/* A worker counts young and old bytes together. One vector can be many times its nursery, so neither the
   number of minor collections nor the promoted bytes alone say how much memory the worker holds. */
static inline bool gc_major_due(const VM *vm) {
    if (vm->gc_stress) return true;
    if (vm->in_pmap_worker) return vm->young_bytes + vm->old_bytes >= vm->major_limit;
    return vm->minor_count >= vm->max_minor || vm->old_bytes >= vm->major_limit;
}

static inline void gc_safepoint(VM *vm) {
    if (__builtin_expect(vm->young_bytes >= vm->nursery_limit, 0)) gc_collect(vm, gc_major_due(vm));
}

/* Turns a VM whose heap has just had a major collection into a pmap worker. What it holds now belongs to
   the parent: the worker neither counts, marks nor frees it. New pairs and objects get slabs and pages of
   their own, so the parent's copy-on-write pages stay shared. */
static void gc_enter_worker(VM *vm) {
    vm->in_pmap_worker = true;
    vm->pf_old_objs = vm->old_objs;
    vm->old_bytes = vm->peak_bytes = 0;
    vm->pair_free = NULL;
    (void)new_pair_slab(vm);
    memset(vm->obj_free, 0, sizeof(vm->obj_free));
    vm->nursery_limit = S0_WORKER_NURSERY;
    vm->major_limit = S0_WORKER_MAJOR_MIN;
}

/* =========================================================================
 * 5. Hashing & Symbol Interning
 * ========================================================================= */

static inline uint64_t mix64(uint64_t x) {
    x ^= x >> 30;
    x *= 0xbf58476d1ce4e5b9ULL;
    x ^= x >> 27;
    x *= 0x94d049bb133111ebULL;
    x ^= x >> 31;
    return x;
}

static uint64_t hash_bytes(const char *s, size_t len) {
    uint64_t h = 0xcbf29ce484222325ULL;
    for (size_t i = 0; i < len; i++) { h ^= (uint8_t)s[i]; h *= 0x100000001b3ULL; }
    return mix64(h ^ (uint64_t)len);
}

static void sym_ht_grow(VM *vm) {
    uint32_t nc = vm->sym_ht_cap ? vm->sym_ht_cap * 2u : 4096u;
    int32_t *nht = xmalloc(nc * sizeof(int32_t));
    for (uint32_t i = 0; i < nc; i++) nht[i] = -1;
    uint32_t mask = nc - 1u;
    for (uint32_t id = 0; id < vm->nsyms; id++) {
        uint32_t slot = (uint32_t)(vm->syms[id].hash & mask);
        while (nht[slot] != -1) slot = (slot + 1u) & mask;
        nht[slot] = (int32_t)id;
    }
    free(vm->sym_ht);
    vm->sym_ht = nht;
    vm->sym_ht_cap = nc;
}

static uint32_t intern_sym_n(VM *vm, const char *raw, size_t len) {
    /* Lowercase ASCII copy (matches the reference Sym interning) */
    char stack_buf[256];
    char *low = (len < sizeof(stack_buf)) ? stack_buf : xmalloc(len + 1);
    for (size_t i = 0; i < len; i++) {
        unsigned char c = (unsigned char)raw[i];
        low[i] = (c >= 'A' && c <= 'Z') ? (char)(c + ('a' - 'A')) : (char)c;
    }
    low[len] = '\0';
    uint64_t h = hash_bytes(low, len);
    if (vm->nsyms * 2u >= vm->sym_ht_cap) sym_ht_grow(vm);
    uint32_t mask = vm->sym_ht_cap - 1u;
    uint32_t slot = (uint32_t)(h & mask);
    while (vm->sym_ht[slot] != -1) {
        uint32_t id = (uint32_t)vm->sym_ht[slot];
        if (vm->syms[id].hash == h && vm->syms[id].len == len &&
            memcmp(vm->syms[id].name, low, len) == 0) {
            if (low != stack_buf) free(low);
            return id;
        }
        slot = (slot + 1u) & mask;
    }
    if (vm->nsyms == vm->sym_cap) {
        uint32_t nc = vm->sym_cap ? vm->sym_cap * 2u : 2048u;
        vm->syms = xrealloc(vm->syms, nc * sizeof(SymEntry));
        vm->globals = xrealloc(vm->globals, nc * sizeof(Val));
        for (uint32_t i = vm->sym_cap; i < nc; i++) vm->globals[i] = VAL_UNDEF;
        vm->sym_cap = nc;
    }
    if (vm->mem_limit > 0) {
        CompCleanup cc_low;
        vm_cleanup_push(vm, &cc_low, (low != stack_buf) ? low : NULL);
        vm_charge_alloc(vm, len + 1u + sizeof(SymEntry) + sizeof(Val));
        vm_cleanup_pop(vm, &cc_low);
    }
    uint32_t id = vm->nsyms++;
    char *stored = (low != stack_buf) ? low : xmalloc(len + 1);
    if (low == stack_buf) memcpy(stored, low, len + 1);
    vm->syms[id].name = stored;
    vm->syms[id].len = len;
    vm->syms[id].hash = h;
    vm->syms[id].name_str = VAL_NIL;
    vm->globals[id] = VAL_UNDEF;
    vm->sym_ht[slot] = (int32_t)id;
    return id;
}

static uint32_t intern_sym(VM *vm, const char *s) {
    return intern_sym_n(vm, s, strlen(s));
}

/* =========================================================================
 * 6. Constructors: Strings, Vectors, I64Vec, F64
 * ========================================================================= */

static Val make_str_n(VM *vm, const char *data, size_t len) {
    if (len == 0 && vm->empty_str != VAL_UNDEF) return vm->empty_str;
    if (len > SIZE_MAX - sizeof(ObjStr) - 1u) vm_errorf(vm, "string length overflow");
    ObjStr *s = alloc_obj(vm, OBJ_STR, sizeof(ObjStr) + len + 1);
    s->len = len;
    s->hash = 0;
    s->has_hash = 0;
    if (len > 0) memcpy(s->data, data, len);
    s->data[len] = '\0';
    return make_obj_val(s);
}

static Val make_str(VM *vm, const char *cstr) {
    return make_str_n(vm, cstr, strlen(cstr));
}

static inline Val sym_str_val(VM *vm, uint32_t sid) {
    SymEntry *se = &vm->syms[sid];
    if (se->name_str == VAL_NIL) {
        Val sv = make_str_n(vm, se->name, se->len);
        if (se->len > 0) {
            ObjStr *os = (ObjStr *)as_obj(sv);
            os->hash = se->hash;
            os->has_hash = 7u; /* bit 0: hash valid, bit 1: sym->str singleton, bit 2: already lowercase */
            gc_dirty_root(vm, sv);
        }
        se->name_str = sv;
    }
    return se->name_str;
}

static inline uint64_t str_hash(ObjStr *s) {
    if (!(s->has_hash & 1u)) { s->hash = hash_bytes(s->data, s->len); s->has_hash |= 1u; }
    return s->hash;
}

static Val make_f64(VM *vm, double d) {
    ObjF64 *f = alloc_obj(vm, OBJ_F64, sizeof(ObjF64));
    f->d = d;
    return make_obj_val(f);
}

static Val make_vec_raw(VM *vm, size_t len) {
    if (len == 0 && vm->empty_vec != VAL_UNDEF) return vm->empty_vec;
    if (len > (SIZE_MAX - sizeof(ObjVec)) / sizeof(Val)) vm_errorf(vm, "vec length overflow");
    ObjVec *v = alloc_obj(vm, OBJ_VEC, sizeof(ObjVec) + len * sizeof(Val));
    v->len = len;
    for (size_t i = 0; i < len; i++) v->elems[i] = VAL_NIL;
    return make_obj_val(v);
}

static Val vtree_fill(VM *vm, uint32_t cnt, Val v) {
    ObjVTree *t = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)cnt * sizeof(Val));
    t->count = cnt; for (uint32_t i = 0; i < cnt; i++) t->slots[i] = v;
    return make_obj_val(t);
}
static Val i64v_finish_leaves(VM *vm, size_t rs, size_t nn, size_t len) {
    size_t src_base = rs, n = nn; uint8_t sh = 0;
    while (n > 1u) {
        sh += 5u; size_t nxt = (n + 31u) >> 5, nbase = vm->root_top;
        for (size_t b = 0; b < nxt; b++) {
            size_t off = b << 5; uint32_t cnt = (uint32_t)((n - off < 32u) ? (n - off) : 32u);
            ObjVTree *t = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)cnt * sizeof(Val));
            t->count = cnt; memcpy(t->slots, vm->roots + src_base + off, (size_t)cnt * sizeof(Val));
            root_push(vm, make_obj_val(t));
        }
        src_base = nbase; n = nxt;
    }
    ObjI64Vec *v = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec));
    v->len = len; v->root = vm->roots[src_base]; v->shift = sh; vm->root_top = rs; return make_obj_val(v);
}
static Val make_i64vec_fill(VM *vm, size_t len, Val fill) {
    if (len == 0 && vm->empty_i64vec != VAL_UNDEF) return vm->empty_i64vec;
    if (len > (SIZE_MAX - sizeof(ObjI64Vec)) / sizeof(Val)) vm_errorf(vm, "i64-vec length overflow");
    size_t logical = sizeof(ObjI64Vec) + len * sizeof(Val);
    if (len <= 32u) {
        size_t rs = vm->root_top; root_push(vm, fill);
        ObjI64Vec *v = alloc_obj(vm, OBJ_I64VEC, logical);
        v->len = len; v->root = VAL_NIL; v->shift = 0;
        for (size_t i = 0; i < len; i++) v->elems[i] = fill;
        vm->root_top = rs; return make_obj_val(v);
    }
    if (vm->mem_limit > 0 && (logical > vm->mem_limit || vm->total_alloc_bytes > vm->mem_limit - logical)) vm_errorf(vm, "Sandbox memory limit exceeded");
    size_t before = vm->total_alloc_bytes, rs = vm->root_top;
    root_push(vm, fill); root_push(vm, VAL_NIL); root_push(vm, VAL_NIL);
    size_t rem = ((len - 1u) & 31u) + 1u, cnt = (len + 31u) >> 5; uint8_t sh = 0;
    Val full = vtree_fill(vm, 32u, fill); vm->roots[rs + 1u] = full;
    Val last = (rem == 32u) ? full : vtree_fill(vm, (uint32_t)rem, fill); vm->roots[rs + 2u] = last;
    while (cnt > 1u) {
        sh += 5u; size_t lrem = ((cnt - 1u) & 31u) + 1u;
        Val nlast = vtree_fill(vm, (uint32_t)lrem, full); ((ObjVTree *)as_obj(nlast))->slots[lrem - 1u] = last;
        vm->roots[rs + 2u] = last = nlast; cnt = (cnt + 31u) >> 5;
        if (cnt > 1u) { full = vtree_fill(vm, 32u, full); vm->roots[rs + 1u] = full; }
    }
    ObjI64Vec *v = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec));
    v->len = len; v->root = last; v->shift = sh; vm->root_top = rs;
    size_t phys = vm->total_alloc_bytes - before;
    if (phys < logical) vm_charge_alloc(vm, logical - phys);
    return make_obj_val(v);
}
static Val make_i64vec_raw(VM *vm, size_t len) { return make_i64vec_fill(vm, len, make_fix(0)); }
static Val make_i64vec_from_roots(VM *vm, size_t rbase, size_t len) {
    if (len == 0 && vm->empty_i64vec != VAL_UNDEF) return vm->empty_i64vec;
    if (len > (SIZE_MAX - sizeof(ObjI64Vec)) / sizeof(Val)) vm_errorf(vm, "i64-vec length overflow");
    if (len <= 32u) {
        ObjI64Vec *v = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec) + len * sizeof(Val));
        v->len = len; v->root = VAL_NIL; v->shift = 0; memcpy(v->elems, vm->roots + rbase, len * sizeof(Val));
        return make_obj_val(v);
    }
    size_t rs = vm->root_top, nn = (len + 31u) >> 5;
    for (size_t b = 0; b < nn; b++) {
        size_t off = b << 5; uint32_t cnt = (uint32_t)((len - off < 32u) ? (len - off) : 32u);
        ObjVTree *t = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)cnt * sizeof(Val));
        t->count = cnt; memcpy(t->slots, vm->roots + rbase + off, (size_t)cnt * sizeof(Val));
        root_push(vm, make_obj_val(t));
    }
    return i64v_finish_leaves(vm, rs, nn, len);
}
static Val i64v_set_val(VM *vm, Val iv_val, size_t idx, Val val) {
    size_t rs = vm->root_top; root_push(vm, iv_val); root_push(vm, val);
    ObjI64Vec *iv = (ObjI64Vec *)as_obj(iv_val);
    if (is_nil(iv->root)) {
        ObjI64Vec *niv = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec) + iv->len * sizeof(Val));
        niv->len = iv->len; niv->root = VAL_NIL; niv->shift = 0;
        memcpy(niv->elems, iv->elems, iv->len * sizeof(Val)); niv->elems[idx] = val;
        vm->root_top = rs; return make_obj_val(niv);
    }
    Val path[13], cur = iv->root; uint32_t pslot[13]; int d = 0;
    for (uint32_t sh = iv->shift; sh > 0; sh -= 5u) {
        uint32_t s = (uint32_t)((idx >> sh) & 31u); path[d] = cur; pslot[d++] = s; cur = ((ObjVTree *)as_obj(cur))->slots[s];
    }
    ObjVTree *lf = (ObjVTree *)as_obj(cur);
    ObjVTree *nlf = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)lf->count * sizeof(Val));
    nlf->count = lf->count; memcpy(nlf->slots, lf->slots, (size_t)lf->count * sizeof(Val)); nlf->slots[idx & 31u] = val;
    Val child = make_obj_val(nlf); root_push(vm, child);
    for (int k = d - 1; k >= 0; k--) {
        ObjVTree *br = (ObjVTree *)as_obj(path[k]);
        ObjVTree *nbr = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)br->count * sizeof(Val));
        nbr->count = br->count; memcpy(nbr->slots, br->slots, (size_t)br->count * sizeof(Val));
        nbr->slots[pslot[k]] = child; child = make_obj_val(nbr); vm->roots[rs + 2u] = child;
    }
    ObjI64Vec *niv = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec));
    niv->len = iv->len; niv->root = child; niv->shift = iv->shift; vm->root_top = rs; return make_obj_val(niv);
}

/* =========================================================================
 * 7. Arbitrary-Precision Integers (Canonical Fixnum + Base-2^32 BigInt)
 *    & 61-bit Wrapping Fixnum Ops
 * ========================================================================= */

static inline int64_t to_fx61_i64(int64_t n) {
    uint64_t m = ((uint64_t)n) & FX_MASK;
    if (m >= (1ULL << 60)) return (int64_t)(m | (~FX_MASK));
    return (int64_t)m;
}

static int64_t val_to_fx61(VM *vm, Val v, const char *who) {
    (void)who;
    /* Native raises "Expected integer" for non-fixnums (bigints included); fx ops never see them. */
    if (is_fix(v)) return unbox_fix(v);
    vm_errorf(vm, "Expected integer");
}

static Val bigint_normalize(VM *vm, int8_t sign, const uint32_t *limbs, uint32_t n) {
    while (n > 0 && limbs[n - 1] == 0) n--;
    if (n == 0) return make_fix(0);
    if (n <= 2) {
        uint64_t mag = limbs[0];
        if (n == 2) mag |= ((uint64_t)limbs[1] << 32);
        if (sign > 0 && mag <= (uint64_t)FX_MAX) return make_fix((int64_t)mag);
        if (sign < 0 && mag <= (1ULL << 60)) {
            if (mag == (1ULL << 60)) return make_fix(FX_MIN);
            return make_fix(-(int64_t)mag);
        }
    }
    ObjBigInt *b = alloc_obj(vm, OBJ_BIGINT, sizeof(ObjBigInt) + (size_t)n * sizeof(uint32_t));
    b->sign = sign;
    b->nlimbs = n;
    memcpy(b->limbs, limbs, (size_t)n * sizeof(uint32_t));
    return make_obj_val(b);
}

static Val int_from_i64(VM *vm, int64_t n) {
    if (n >= FX_MIN && n <= FX_MAX) return make_fix(n);
    int8_t sign = (n < 0) ? -1 : 1;
    uint64_t mag = (n < 0) ? ((uint64_t)(-(n + 1)) + 1ULL) : (uint64_t)n;
    uint32_t limbs[2] = { (uint32_t)(mag & 0xFFFFFFFFu), (uint32_t)(mag >> 32) };
    return bigint_normalize(vm, sign, limbs, limbs[1] ? 2u : 1u);
}

static Val int_from_u64(VM *vm, uint64_t mag) {
    if (mag <= (uint64_t)FX_MAX) return make_fix((int64_t)mag);
    uint32_t limbs[2] = { (uint32_t)(mag & 0xFFFFFFFFu), (uint32_t)(mag >> 32) };
    return bigint_normalize(vm, 1, limbs, limbs[1] ? 2u : 1u);
}

static bool val_to_i64_exact(Val v, int64_t *out) {
    if (is_fix(v)) { *out = unbox_fix(v); return true; }
    if (!is_obj_kind(v, OBJ_BIGINT)) return false;
    ObjBigInt *b = (ObjBigInt *)as_obj(v);
    if (b->nlimbs > 2) return false;
    uint64_t mag = b->limbs[0] | (b->nlimbs == 2 ? ((uint64_t)b->limbs[1] << 32) : 0ULL);
    if (b->sign > 0) {
        if (mag > (uint64_t)INT64_MAX) return false;
        *out = (int64_t)mag;
        return true;
    } else {
        if (mag > (1ULL << 63)) return false;
        if (mag == (1ULL << 63)) { *out = INT64_MIN; return true; }
        *out = -(int64_t)mag;
        return true;
    }
}

static double int_to_double(Val v) {
    if (is_fix(v)) return (double)unbox_fix(v);
    ObjBigInt *b = (ObjBigInt *)as_obj(v);
    double acc = 0.0;
    for (uint32_t i = b->nlimbs; i > 0; i--) acc = acc * 4294967296.0 + (double)b->limbs[i - 1];
    return b->sign < 0 ? -acc : acc;
}

typedef struct {
    int8_t sign; /* -1, 0, +1 */
    uint32_t n;
    const uint32_t *limbs;
    uint32_t tmp[2];
} IntView;

static void int_view(Val v, IntView *iv) {
    if (is_fix(v)) {
        int64_t x = unbox_fix(v);
        if (x == 0) { iv->sign = 0; iv->n = 0; iv->limbs = iv->tmp; return; }
        iv->sign = (x < 0) ? -1 : 1;
        uint64_t mag = (x < 0) ? ((uint64_t)(-(x + 1)) + 1ULL) : (uint64_t)x;
        iv->tmp[0] = (uint32_t)(mag & 0xFFFFFFFFu);
        iv->tmp[1] = (uint32_t)(mag >> 32);
        iv->n = iv->tmp[1] ? 2u : 1u;
        iv->limbs = iv->tmp;
    } else {
        ObjBigInt *b = (ObjBigInt *)as_obj(v);
        iv->sign = b->sign;
        iv->n = b->nlimbs;
        iv->limbs = b->limbs;
    }
}

static int ucmp_limbs(const uint32_t *a, uint32_t na, const uint32_t *b, uint32_t nb) {
    if (na != nb) return (na < nb) ? -1 : 1;
    for (uint32_t i = na; i > 0; i--) {
        if (a[i - 1] != b[i - 1]) return (a[i - 1] < b[i - 1]) ? -1 : 1;
    }
    return 0;
}

static int int_cmp(Val av, Val bv) {
    if (is_fix(av) && is_fix(bv)) {
        int64_t a = unbox_fix(av), b = unbox_fix(bv);
        return (a < b) ? -1 : (a > b ? 1 : 0);
    }
    IntView a, b;
    int_view(av, &a);
    int_view(bv, &b);
    if (a.sign != b.sign) return (a.sign < b.sign) ? -1 : 1;
    if (a.sign == 0) return 0;
    int c = ucmp_limbs(a.limbs, a.n, b.limbs, b.n);
    return (a.sign > 0) ? c : -c;
}

static uint32_t uadd_limbs(uint32_t *dst, const uint32_t *a, uint32_t na,
                           const uint32_t *b, uint32_t nb) {
    uint32_t n = (na > nb) ? na : nb;
    uint64_t carry = 0;
    for (uint32_t i = 0; i < n; i++) {
        uint64_t sum = carry + (i < na ? a[i] : 0ULL) + (i < nb ? b[i] : 0ULL);
        dst[i] = (uint32_t)sum;
        carry = sum >> 32;
    }
    if (carry) dst[n++] = (uint32_t)carry;
    return n;
}

/* Assumes a >= b */
static uint32_t usub_limbs(uint32_t *dst, const uint32_t *a, uint32_t na,
                           const uint32_t *b, uint32_t nb) {
    int64_t borrow = 0;
    for (uint32_t i = 0; i < na; i++) {
        int64_t diff = (int64_t)a[i] - (i < nb ? (int64_t)b[i] : 0LL) - borrow;
        if (diff < 0) { diff += (1LL << 32); borrow = 1; }
        else borrow = 0;
        dst[i] = (uint32_t)diff;
    }
    while (na > 0 && dst[na - 1] == 0) na--;
    return na;
}

static Val int_neg(VM *vm, Val av) {
    if (is_fix(av)) {
        int64_t a = unbox_fix(av);
        if (a != FX_MIN) return make_fix(-a);
        return int_from_u64(vm, 1ULL << 60);
    }
    ObjBigInt *b = (ObjBigInt *)as_obj(av);
    return bigint_normalize(vm, (int8_t)(-b->sign), b->limbs, b->nlimbs);
}

static Val int_add(VM *vm, Val av, Val bv) {
    if (is_fix(av) && is_fix(bv)) {
        int64_t s = unbox_fix(av) + unbox_fix(bv); /* 61-bit + 61-bit fits in int64_t! */
        return int_from_i64(vm, s);
    }
    IntView a, b;
    int_view(av, &a);
    int_view(bv, &b);
    if (a.sign == 0) return bv;
    if (b.sign == 0) return av;
    uint32_t maxn = (a.n > b.n ? a.n : b.n) + 1u;
    uint32_t sbuf[32];
    uint32_t *dst = (maxn <= 32) ? sbuf : xmalloc(maxn * sizeof(uint32_t));
    CompCleanup cc_dst;
    vm_cleanup_push(vm, &cc_dst, (dst != sbuf) ? dst : NULL);
    Val res;
    if (a.sign == b.sign) {
        uint32_t rn = uadd_limbs(dst, a.limbs, a.n, b.limbs, b.n);
        res = bigint_normalize(vm, a.sign, dst, rn);
    } else {
        int c = ucmp_limbs(a.limbs, a.n, b.limbs, b.n);
        if (c == 0) res = make_fix(0);
        else if (c > 0) {
            uint32_t rn = usub_limbs(dst, a.limbs, a.n, b.limbs, b.n);
            res = bigint_normalize(vm, a.sign, dst, rn);
        } else {
            uint32_t rn = usub_limbs(dst, b.limbs, b.n, a.limbs, a.n);
            res = bigint_normalize(vm, b.sign, dst, rn);
        }
    }
    vm_cleanup_pop(vm, &cc_dst);
    if (dst != sbuf) free(dst);
    return res;
}

static Val int_sub(VM *vm, Val av, Val bv) {
    if (is_fix(av) && is_fix(bv)) {
        int64_t d = unbox_fix(av) - unbox_fix(bv); /* fits in int64_t */
        return int_from_i64(vm, d);
    }
    return int_add(vm, av, int_neg(vm, bv));
}

static Val int_mul(VM *vm, Val av, Val bv) {
    if (is_fix(av) && is_fix(bv)) {
        int64_t a = unbox_fix(av), b = unbox_fix(bv);
        if (a == 0 || b == 0) return make_fix(0);
        if (a >= -(1LL << 30) && a <= (1LL << 30) && b >= -(1LL << 29) && b <= (1LL << 29)) return make_fix(a * b);
    }
    IntView a, b;
    int_view(av, &a);
    int_view(bv, &b);
    if (a.sign == 0 || b.sign == 0) return make_fix(0);
    uint32_t rn = a.n + b.n;
    uint32_t sbuf[64];
    uint32_t *dst = (rn <= 64) ? sbuf : xmalloc(rn * sizeof(uint32_t));
    CompCleanup cc_dst;
    vm_cleanup_push(vm, &cc_dst, (dst != sbuf) ? dst : NULL);
    memset(dst, 0, rn * sizeof(uint32_t));
    for (uint32_t i = 0; i < a.n; i++) {
        uint64_t carry = 0;
        uint64_t ai = a.limbs[i];
        for (uint32_t j = 0; j < b.n; j++) {
            uint64_t cur = (uint64_t)dst[i + j] + ai * (uint64_t)b.limbs[j] + carry;
            dst[i + j] = (uint32_t)cur;
            carry = cur >> 32;
        }
        if (carry) dst[i + b.n] += (uint32_t)carry;
    }
    Val res = bigint_normalize(vm, (int8_t)(a.sign * b.sign), dst, rn);
    vm_cleanup_pop(vm, &cc_dst);
    if (dst != sbuf) free(dst);
    return res;
}

/* Unsigned exact bit-by-bit division: a = q * b + r (0 <= r < b, b > 0) */
static void udivmod_limbs(const uint32_t *a, uint32_t na,
                          const uint32_t *b, uint32_t nb,
                          uint32_t *q, uint32_t *nq_out,
                          uint32_t *r, uint32_t *nr_out) {
    memset(q, 0, (na ? na : 1u) * sizeof(uint32_t));
    memset(r, 0, (nb + 1u) * sizeof(uint32_t));
    uint32_t nr = 0;
    if (ucmp_limbs(a, na, b, nb) < 0) {
        memcpy(r, a, na * sizeof(uint32_t));
        *nq_out = 0;
        *nr_out = na;
        return;
    }
    for (uint32_t wi = na; wi > 0; wi--) {
        uint32_t w = a[wi - 1];
        for (int bit = 31; bit >= 0; bit--) {
            /* r = (r << 1) | ((w >> bit) & 1) */
            uint32_t carry = (w >> bit) & 1u;
            for (uint32_t k = 0; k < nr; k++) {
                uint32_t next_c = r[k] >> 31;
                r[k] = (r[k] << 1) | carry;
                carry = next_c;
            }
            if (carry) r[nr++] = carry;
            if (ucmp_limbs(r, nr, b, nb) >= 0) { nr = usub_limbs(r, r, nr, b, nb); q[wi - 1] |= (1u << bit); }
        }
    }
    uint32_t nq = na;
    while (nq > 0 && q[nq - 1] == 0) nq--;
    *nq_out = nq;
    *nr_out = nr;
}

/* Exact Python floored div/mod: a = q*b + r with r having same sign as b (or 0) */
static void int_divmod_floor(VM *vm, Val av, Val bv, Val *q_out, Val *r_out) {
    if (is_fix(av) && is_fix(bv)) {
        int64_t a = unbox_fix(av), b = unbox_fix(bv);
        if (b == 0) vm_errorf(vm, "Division by zero");
        int64_t q = a / b;
        int64_t r = a % b;
        if (r != 0 && ((r < 0) != (b < 0))) { q -= 1; r += b; }
        if (q_out) *q_out = int_from_i64(vm, q);
        if (r_out) *r_out = int_from_i64(vm, r);
        return;
    }
    IntView a, b;
    int_view(av, &a);
    int_view(bv, &b);
    if (b.sign == 0) vm_errorf(vm, "Division by zero");
    if (a.sign == 0) {
        if (q_out) *q_out = make_fix(0);
        if (r_out) *r_out = make_fix(0);
        return;
    }
    uint32_t qbuf[64], rbuf[64];
    uint32_t *q = (a.n <= 64) ? qbuf : xmalloc(a.n * sizeof(uint32_t));
    uint32_t *r = (b.n + 1u <= 64) ? rbuf : xmalloc((b.n + 1u) * sizeof(uint32_t));
    CompCleanup cc_q, cc_r;
    vm_cleanup_push(vm, &cc_q, (q != qbuf) ? q : NULL);
    vm_cleanup_push(vm, &cc_r, (r != rbuf) ? r : NULL);
    uint32_t nq = 0, nr = 0;
    udivmod_limbs(a.limbs, a.n, b.limbs, b.n, q, &nq, r, &nr);
    int8_t qsign = (int8_t)(a.sign * b.sign);
    int8_t rsign = a.sign;
    Val qv = nq ? bigint_normalize(vm, qsign, q, nq) : make_fix(0);
    Val rv = nr ? bigint_normalize(vm, rsign, r, nr) : make_fix(0);
    vm_cleanup_pop(vm, &cc_r);
    vm_cleanup_pop(vm, &cc_q);
    if (q != qbuf) free(q);
    if (r != rbuf) free(r);
    if (nr != 0 && (rsign != b.sign)) {
        if (q_out) qv = int_sub(vm, qv, make_fix(1));
        if (r_out) rv = int_add(vm, rv, bv);
    }
    if (q_out) *q_out = qv;
    if (r_out) *r_out = rv;
}

static Val parse_int_str(VM *vm, const char *s, size_t len, bool allow_ws_plus) {
    size_t i = 0, end = len;
    if (allow_ws_plus) {
        while (i < end && isspace((unsigned char)s[i])) i++;
        while (end > i && isspace((unsigned char)s[end - 1])) end--;
    }
    if (i >= end) return VAL_UNDEF;
    int8_t sign = 1;
    if (s[i] == '-') { sign = -1; i++; }
    else if (allow_ws_plus && s[i] == '+') { i++; }
    if (i >= end) return VAL_UNDEF;
    for (size_t k = i; k < end; k++) {
        if (s[k] < '0' || s[k] > '9') return VAL_UNDEF;
    }
    while (i < end && s[i] == '0') i++;
    if (i == end) return make_fix(0);
    size_t ndig = end - i;
    /* Fast path: <= 18 digits always fits in int64_t / fixnum */
    if (ndig <= 18) {
        uint64_t acc = 0;
        for (size_t k = i; k < end; k++) acc = acc * 10ULL + (uint64_t)(s[k] - '0');
        if (sign > 0) return int_from_u64(vm, acc);
        return int_from_i64(vm, -(int64_t)acc);
    }
    /* General arbitrary-precision base-10^9 parse */
    uint32_t cap = (uint32_t)(ndig / 9u) + 3u;
    uint32_t *limbs = xcalloc(cap, sizeof(uint32_t));
    uint32_t n = 0;
    size_t pos = i;
    while (pos < end) {
        size_t chunk_len = end - pos;
        if (chunk_len > 9) chunk_len = 9;
        uint32_t mult = 1, chunk = 0;
        for (size_t c = 0; c < chunk_len; c++) { mult *= 10u; chunk = chunk * 10u + (uint32_t)(s[pos + c] - '0'); }
        pos += chunk_len;
        uint64_t carry = chunk;
        for (uint32_t k = 0; k < n; k++) {
            uint64_t prod = (uint64_t)limbs[k] * (uint64_t)mult + carry;
            limbs[k] = (uint32_t)prod;
            carry = prod >> 32;
        }
        if (carry) limbs[n++] = (uint32_t)carry;
    }
    CompCleanup cc_limbs;
    vm_cleanup_push(vm, &cc_limbs, limbs);
    Val res = bigint_normalize(vm, sign, limbs, n);
    vm_cleanup_pop(vm, &cc_limbs);
    free(limbs);
    return res;
}

static char *bigint_to_cstr(const ObjBigInt *b, size_t *out_len) {
    uint32_t n = b->nlimbs;
    uint32_t *tmp = xmalloc(n * sizeof(uint32_t));
    memcpy(tmp, b->limbs, n * sizeof(uint32_t));
    size_t gcap = (size_t)n * 2u + 4u;
    uint32_t *groups = xmalloc(gcap * sizeof(uint32_t));
    size_t ng = 0;
    while (n > 0) {
        uint64_t rem = 0;
        for (uint32_t i = n; i > 0; i--) {
            uint64_t cur = (rem << 32) | tmp[i - 1];
            tmp[i - 1] = (uint32_t)(cur / 1000000000ULL);
            rem = cur % 1000000000ULL;
        }
        if (ng == gcap) { gcap *= 2u; groups = xrealloc(groups, gcap * sizeof(uint32_t)); }
        groups[ng++] = (uint32_t)rem;
        while (n > 0 && tmp[n - 1] == 0) n--;
    }
    free(tmp);
    size_t slen_cap = ng * 9u + 3u;
    char *buf = xmalloc(slen_cap);
    size_t p = 0;
    if (b->sign < 0) buf[p++] = '-';
    p += (size_t)snprintf(buf + p, slen_cap - p, "%u", groups[ng - 1]);
    for (size_t i = ng - 1; i > 0; i--) p += (size_t)snprintf(buf + p, slen_cap - p, "%09u", groups[i - 1]);
    free(groups);
    *out_len = p;
    return buf;
}

static Val int_to_str_val(VM *vm, Val v) {
    if (is_fix(v)) {
        char buf[32];
        int n = snprintf(buf, sizeof(buf), "%" PRId64, unbox_fix(v));
        return make_str_n(vm, buf, (size_t)n);
    }
    size_t p = 0;
    char *buf = bigint_to_cstr((const ObjBigInt *)as_obj(v), &p);
    CompCleanup cc_buf;
    vm_cleanup_push(vm, &cc_buf, buf);
    Val s = make_str_n(vm, buf, p);
    vm_cleanup_pop(vm, &cc_buf);
    free(buf);
    return s;
}

/* =========================================================================
 * 8. Structural Equality, Structural Hash & Persistent 32-way HAMT
 * ========================================================================= */

static bool lisp_equal(VM *vm, Val a, Val b);
static uint64_t lisp_hash(VM *vm, Val v);
static bool hamt_get(VM *vm, Val root, uint64_t h, Val key, Val *out_val);

/* Growable Val work stack with an inline first block (always used in place; release with vstk_free).
   An optional CompCleanup tracks the heap block so an error raised mid-walk frees it. */
typedef struct {
    Val *v;
    size_t n, cap;
    CompCleanup *cc;
    Val inl[64];
} VStk;

static void vstk_init(VStk *s) {
    s->v = s->inl;
    s->n = 0;
    s->cap = 64;
    s->cc = NULL;
}

static void vstk_push(VStk *s, Val x) {
    if (s->n == s->cap) {
        size_t nc = s->cap * 2u;
        Val *nv = xmalloc(nc * sizeof(Val));
        memcpy(nv, s->v, s->n * sizeof(Val));
        if (s->v != s->inl) free(s->v);
        s->v = nv;
        s->cap = nc;
        if (s->cc) s->cc->ptr = nv;
    }
    s->v[s->n++] = x;
}

static void vstk_free(VStk *s) {
    if (s->cc) s->cc->ptr = NULL;
    if (s->v != s->inl) free(s->v);
    s->v = s->inl;
    s->n = 0;
    s->cap = 64;
}

/* Size cap for code handed to the sandbox compiler or produced by a macro: a shared (DAG) form would
   otherwise make the compile-time walkers (defmacro scan, quasiquote analysis, the macro expander,
   compile itself) do exponential work. 4M nodes is about the native 64 MiB macro / sandbox budget at
   16 bytes per pair. */
#define S0_MAX_CODE_NODES (1u << 22)

/* True when v, counted as a tree (a shared subform once per path), has at most cap pair and vector
   nodes. Stops as soon as the count passes cap, so the walk is O(min(tree size, cap)). */
static bool s0_tree_within(Val v, size_t cap) {
    VStk wl;
    vstk_init(&wl);
    size_t n = 0;
    bool ok = true;
    vstk_push(&wl, v);
    while (ok && wl.n > 0) {
        Val x = wl.v[--wl.n];
        while (is_pair(x)) {
            if (++n > cap) { ok = false; break; }
            Val a = as_pair(x)->car;
            if (is_pair(a) || is_obj_kind(a, OBJ_VEC)) vstk_push(&wl, a);
            x = as_pair(x)->cdr;
        }
        if (ok && is_obj_kind(x, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(x);
            if (ov->len >= cap || (n += 1u + ov->len) > cap) { ok = false; break; }
            for (size_t i = 0; i < ov->len; i++) {
                Val e = ov->elems[i];
                if (is_pair(e) || is_obj_kind(e, OBJ_VEC)) vstk_push(&wl, e);
            }
        }
    }
    vstk_free(&wl);
    return ok;
}

/* Sandbox fuel for C-level structure walks (equal, hash, map-keys ordering): one unit per node, as
   native charges, so a shared (DAG) value cannot make a walk loop exponentially without consuming
   fuel. Only active while the sandbox's trap is installed (never during argument cloning). */
static inline void s0_walk_tick(VM *vm) {
    if (vm->has_fuel && vm->trap_head) {
        if (vm->fuel_left == 0) vm_errorf(vm, "Sandbox fuel limit exceeded");
        vm->fuel_left--;
    }
}

/* Open-addressing set of heap Vals (a heap Val is never 0, which marks an empty slot). */
typedef struct {
    Val *slots;
    size_t cap, n;
    CompCleanup *cc;
    Val inl[64];
} ValSet;

/* The inline table is cleared on first insert, so an unused set costs nothing. An optional
   CompCleanup tracks the heap table so an error raised mid-walk frees it. */
static void vset_init(ValSet *s) {
    s->slots = NULL;
    s->cap = 0;
    s->n = 0;
    s->cc = NULL;
}

/* Insert x; returns true when x was not already present. */
static bool vset_add(ValSet *s, Val x) {
    if (s->cap == 0) {
        memset(s->inl, 0, sizeof(s->inl));
        s->slots = s->inl;
        s->cap = 64;
    }
    if ((s->n + 1u) * 2u > s->cap) {
        size_t nc = s->cap * 2u;
        Val *ns = xcalloc(nc, sizeof(Val));
        for (size_t i = 0; i < s->cap; i++) {
            Val k = s->slots[i];
            if (k == 0) continue;
            size_t j = (size_t)mix64(k) & (nc - 1u);
            while (ns[j] != 0) j = (j + 1u) & (nc - 1u);
            ns[j] = k;
        }
        if (s->slots != s->inl) free(s->slots);
        s->slots = ns;
        s->cap = nc;
        if (s->cc) s->cc->ptr = ns;
    }
    size_t mask = s->cap - 1u;
    size_t i = (size_t)mix64(x) & mask;
    while (s->slots[i] != 0) {
        if (s->slots[i] == x) return false;
        i = (i + 1u) & mask;
    }
    s->slots[i] = x;
    s->n++;
    return true;
}

static void vset_free(ValSet *s) {
    if (s->cc) s->cc->ptr = NULL;
    if (s->cap != 0 && s->slots != s->inl) free(s->slots);
    vset_init(s);
}

/* True when v holds an f64 NaN anywhere (pairs, vectors, map keys and values). Native equal treats
   such a value as unequal even to itself. After the first 64 container visits a visited set dedupes
   nodes, so shared (DAG) structure stays linear while small values never touch the set. Inside the
   sandbox each visited node costs one fuel unit (native rt_w1d_has_nan charges per node too). */
static bool s0_has_nan(VM *vm, Val v) {
    VStk wl;
    vstk_init(&wl);
    ValSet seen;
    vset_init(&seen);
    CompCleanup cc_wl, cc_seen;
    vm_cleanup_push(vm, &cc_wl, NULL);
    vm_cleanup_push(vm, &cc_seen, NULL);
    wl.cc = &cc_wl;
    seen.cc = &cc_seen;
    size_t visits = 0;
    bool found = false;
    #define NAN_REVISIT(node) (++visits > 64u && !vset_add(&seen, (node)))
    vstk_push(&wl, v);
    while (wl.n > 0 && !found) {
        Val x = wl.v[--wl.n];
        while (is_pair(x)) {
            s0_walk_tick(vm);
            if (NAN_REVISIT(x)) { x = VAL_NIL; break; }
            Val car = as_pair(x)->car;
            if (is_pair(car) || is_obj(car)) vstk_push(&wl, car);
            x = as_pair(x)->cdr;
        }
        if (!is_obj(x)) continue;
        ObjHdr *o = as_obj(x);
        s0_walk_tick(vm);
        switch ((ObjKind)o->kind) {
        case OBJ_F64:
            if (isnan(((ObjF64 *)o)->d)) found = true;
            break;
        case OBJ_VEC: {
            ObjVec *vec = (ObjVec *)o;
            if (NAN_REVISIT(x)) break;
            for (size_t i = 0; i < vec->len; i++) {
                if (is_pair(vec->elems[i]) || is_obj(vec->elems[i])) vstk_push(&wl, vec->elems[i]);
            }
            break;
        }
        case OBJ_MAP:
            if (!is_nil(((ObjMap *)o)->root)) vstk_push(&wl, ((ObjMap *)o)->root);
            break;
        case OBJ_HLEAF: {
            ObjHLeaf *lf = (ObjHLeaf *)o;
            if (NAN_REVISIT(x)) break;
            for (uint32_t i = 0; i < lf->count * 2u; i++) {
                if (is_pair(lf->kv[i]) || is_obj(lf->kv[i])) vstk_push(&wl, lf->kv[i]);
            }
            break;
        }
        case OBJ_HBRANCH: {
            ObjHBranch *br = (ObjHBranch *)o;
            if (NAN_REVISIT(x)) break;
            int n = __builtin_popcount(br->bitmap);
            for (int i = 0; i < n; i++) vstk_push(&wl, br->children[i]);
            break;
        }
        default:
            break;
        }
    }
    #undef NAN_REVISIT
    vstk_free(&wl);
    vset_free(&seen);
    vm_cleanup_pop(vm, &cc_seen);
    vm_cleanup_pop(vm, &cc_wl);
    return found;
}

/* Whether an operand equals itself under native IEEE-aware equal: false only for NaN content. */
static inline bool s0_self_equal(VM *vm, Val v) {
    if (is_pair(v)) return !s0_has_nan(vm, v);
    if (!is_obj(v)) return true;
    switch ((ObjKind)as_obj(v)->kind) {
    case OBJ_F64:
        return !isnan(((ObjF64 *)as_obj(v))->d);
    case OBJ_VEC:
    case OBJ_MAP:
        return !s0_has_nan(vm, v);
    default:
        return true;
    }
}

/* Map / case / equal key comparison: NaN-free identity matches without a call, else lisp_equal. */
static inline bool key_equal(VM *vm, Val a, Val b) {
    if (a == b) {
        if (!is_pair(a) && !is_obj(a)) return true;
        if (is_obj(a) && (as_obj(a)->kind == OBJ_STR || as_obj(a)->kind == OBJ_BIGINT)) return true;
        return s0_self_equal(vm, a);
    }
    return lisp_equal(vm, a, b);
}

/* Hash one map from its entries. Every map nested in a key or value must already carry a cached hash,
   so the lisp_hash calls below never recurse back into map hashing. */
static uint64_t map_hash_entries(VM *vm, ObjMap *m) {
    uint64_t acc = 0;
    if (!is_nil(m->root)) {
        VStk nodes;
        vstk_init(&nodes);
        CompCleanup cc_nodes;
        vm_cleanup_push(vm, &cc_nodes, NULL);
        nodes.cc = &cc_nodes;
        vstk_push(&nodes, m->root);
        while (nodes.n > 0) {
            Val node = nodes.v[--nodes.n];
            ObjHdr *o = as_obj(node);
            if (o->kind == OBJ_HLEAF) {
                ObjHLeaf *lf = (ObjHLeaf *)o;
                for (uint32_t i = 0; i < lf->count; i++) {
                    s0_walk_tick(vm);
                    uint64_t kh = lisp_hash(vm, lf->kv[i * 2u]);
                    uint64_t vh = lisp_hash(vm, lf->kv[i * 2u + 1u]);
                    acc ^= mix64(kh ^ mix64(vh + 0x9e3779b97f4a7c15ULL));
                }
            } else {
                ObjHBranch *br = (ObjHBranch *)o;
                int n = __builtin_popcount(br->bitmap);
                for (int i = n - 1; i >= 0; i--) vstk_push(&nodes, br->children[i]);
            }
        }
        vstk_free(&nodes);
        vm_cleanup_pop(vm, &cc_nodes);
    }
    m->hash = mix64(0x7777777777777777ULL ^ ((uint64_t)m->len * 0x9e3779b97f4a7c15ULL) ^ acc);
    m->has_hash = 1;
    return m->hash;
}

/* Structural (cached) map hash. Maps nested in keys or values, through pairs and vectors, are hashed
   bottom-up with an explicit stack, so arbitrarily deep map nesting never recurses on the C stack. */
static uint64_t map_get_hash(VM *vm, ObjMap *m) {
    if (m->has_hash) return m->hash;
    typedef struct { ObjMap *m; uint8_t scanned; } MFrame;
    MFrame mbuf[32];
    MFrame *ms = mbuf;
    size_t mtop = 0, mcap = 32;
    VStk nodes, vals;
    vstk_init(&nodes);
    vstk_init(&vals);
    CompCleanup cc_ms, cc_nodes, cc_vals;
    vm_cleanup_push(vm, &cc_ms, NULL);
    vm_cleanup_push(vm, &cc_nodes, NULL);
    vm_cleanup_push(vm, &cc_vals, NULL);
    nodes.cc = &cc_nodes;
    vals.cc = &cc_vals;
    ms[mtop++] = (MFrame){ m, 0 };
    while (mtop > 0) {
        ObjMap *cm = ms[mtop - 1].m;
        if (cm->has_hash) { mtop--; continue; }
        if (ms[mtop - 1].scanned) {
            map_hash_entries(vm, cm);
            mtop--;
            continue;
        }
        ms[mtop - 1].scanned = 1;
        /* Queue every key and value, then find the not-yet-hashed maps they contain (not inside them). */
        if (!is_nil(cm->root)) vstk_push(&nodes, cm->root);
        while (nodes.n > 0) {
            ObjHdr *o = as_obj(nodes.v[--nodes.n]);
            if (o->kind == OBJ_HLEAF) {
                ObjHLeaf *lf = (ObjHLeaf *)o;
                for (uint32_t i = 0; i < lf->count * 2u; i++) vstk_push(&vals, lf->kv[i]);
            } else {
                ObjHBranch *br = (ObjHBranch *)o;
                int n = __builtin_popcount(br->bitmap);
                for (int i = 0; i < n; i++) vstk_push(&nodes, br->children[i]);
            }
        }
        while (vals.n > 0) {
            Val x = vals.v[--vals.n];
            s0_walk_tick(vm);
            while (is_pair(x)) {
                s0_walk_tick(vm);
                vstk_push(&vals, as_pair(x)->car);
                x = as_pair(x)->cdr;
            }
            if (is_obj_kind(x, OBJ_VEC)) {
                ObjVec *vec = (ObjVec *)as_obj(x);
                for (size_t i = 0; i < vec->len; i++) vstk_push(&vals, vec->elems[i]);
            } else if (is_obj_kind(x, OBJ_MAP) && !((ObjMap *)as_obj(x))->has_hash) {
                if (mtop == mcap) {
                    size_t nc = mcap * 2u;
                    MFrame *nm = xmalloc(nc * sizeof(MFrame));
                    memcpy(nm, ms, mtop * sizeof(MFrame));
                    if (ms != mbuf) free(ms);
                    ms = nm;
                    mcap = nc;
                    cc_ms.ptr = ms;
                }
                ms[mtop++] = (MFrame){ (ObjMap *)as_obj(x), 0 };
            }
        }
    }
    vstk_free(&vals);
    vstk_free(&nodes);
    vm_cleanup_pop(vm, &cc_vals);
    vm_cleanup_pop(vm, &cc_nodes);
    vm_cleanup_pop(vm, &cc_ms);
    if (ms != mbuf) free(ms);
    return m->hash;
}

static inline uint32_t obj_stable_id(VM *vm, ObjHdr *o) {
    if (o->aux == 0) {
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        uint32_t id = ++vm->next_obj_id;
        if (id == 0) id = ++vm->next_obj_id;
        o->aux = id;
    }
    return o->aux;
}

/* Iterative structural hash */
static uint64_t lisp_hash(VM *vm, Val v) {
    if (is_fix(v)) return mix64(0x1111111111111111ULL ^ v);
    if (is_sym(v)) return mix64(0x3333333333333333ULL ^ vm->syms[sym_id(v)].hash);
    if (is_nil(v)) return 0x517cc1b727220a95ULL;
    if (is_builtin(v)) return mix64(0x6666666666666666ULL ^ v);
    if (is_obj(v)) {
        ObjHdr *o = as_obj(v);
        if (o->kind == OBJ_STR) return mix64(0x2222222222222222ULL ^ str_hash((ObjStr *)o));
        if (o->kind == OBJ_BIGINT) {
            ObjBigInt *b = (ObjBigInt *)o;
            uint64_t h = (b->sign < 0) ? 0xdeadbeef12345678ULL : 0x12345678deadbeefULL;
            for (uint32_t i = 0; i < b->nlimbs; i++) h = mix64(h ^ b->limbs[i]);
            return h;
        }
        if (o->kind == OBJ_F64) {
            double d = ((ObjF64 *)o)->d;
            uint64_t bits = 0;
            if (d == 0.0) d = 0.0;
            memcpy(&bits, &d, 8);
            return mix64(0x9999999999999999ULL ^ bits);
        }
        if (o->kind == OBJ_MAP) return map_get_hash(vm, (ObjMap *)o);
        if (o->kind == OBJ_I64VEC) {
            ObjI64Vec *iv = (ObjI64Vec *)o; uint64_t h = 0x8888888888888888ULL ^ iv->len;
            I64VCur c; i64v_cur_init(&c, iv); const Val *p; size_t cnt;
            while ((p = i64v_cur_next(&c, &cnt)) != NULL) { for (size_t k = 0; k < cnt; k++) h = (h * 1000003ULL) ^ lisp_hash(vm, p[k]); }
            return mix64(h);
        }
        if (o->kind != OBJ_VEC) return mix64(0xaaaaaaaa00000000ULL ^ (uint64_t)obj_stable_id(vm, o));
    }
    /* Iterative worklist for potentially deep Pair / Vec (heap block tracked for errors raised by fuel) */
    typedef struct { Val item; uint8_t op; } HFrame; /* op=0: hash item, 1: mix marker */
    HFrame sbuf[64];
    HFrame *stk = sbuf;
    size_t top = 0, cap = 64;
    CompCleanup cc_stk;
    vm_cleanup_push(vm, &cc_stk, NULL);
    uint64_t acc = 0xcbf29ce484222325ULL;
    stk[top++] = (HFrame){ v, 0 };
    while (top > 0) {
        HFrame f = stk[--top];
        if (f.op == 1) { acc = (acc * 1000003ULL) ^ f.item; continue; }
        s0_walk_tick(vm);
        Val cur = f.item;
        if (is_pair(cur)) {
            uint64_t n = 0;
            while (is_pair(cur)) {
                Pair *p = as_pair(cur);
                s0_walk_tick(vm);
                if (top + 2 > cap) {
                    size_t nc = cap * 2u;
                    HFrame *ns = xmalloc(nc * sizeof(HFrame));
                    memcpy(ns, stk, top * sizeof(HFrame));
                    if (stk != sbuf) free(stk);
                    stk = ns; cap = nc;
                    cc_stk.ptr = stk;
                }
                stk[top++] = (HFrame){ p->car, 0 };
                cur = p->cdr;
                n++;
            }
            acc = (acc * 1000003ULL) ^ mix64(0x5555555555555555ULL ^ n);
            if (!is_nil(cur)) {
                if (top + 2 > cap) {
                    size_t nc = cap * 2u;
                    HFrame *ns = xmalloc(nc * sizeof(HFrame));
                    memcpy(ns, stk, top * sizeof(HFrame));
                    if (stk != sbuf) free(stk);
                    stk = ns; cap = nc;
                    cc_stk.ptr = stk;
                }
                stk[top++] = (HFrame){ 0x9e3779b97f4a7c15ULL, 1 };
                stk[top++] = (HFrame){ cur, 0 };
            }
        } else if (is_obj_kind(cur, OBJ_VEC)) {
            ObjVec *vec = (ObjVec *)as_obj(cur);
            acc = (acc * 1000003ULL) ^ mix64(0x4444444444444444ULL ^ vec->len);
            if (top + vec->len > cap) {
                size_t nc = cap * 2u;
                while (nc < top + vec->len) nc *= 2u;
                HFrame *ns = xmalloc(nc * sizeof(HFrame));
                memcpy(ns, stk, top * sizeof(HFrame));
                if (stk != sbuf) free(stk);
                stk = ns; cap = nc;
                cc_stk.ptr = stk;
            }
            for (size_t i = vec->len; i > 0; i--) {
                stk[top++] = (HFrame){ vec->elems[i - 1], 0 };
            }
        } else {
            acc = (acc * 1000003ULL) ^ lisp_hash(vm, cur);
        }
    }
    vm_cleanup_pop(vm, &cc_stk);
    if (stk != sbuf) free(stk);
    return mix64(acc);
}

static inline bool val_equal_fast(VM *vm, Val a, Val b) {
    if (is_fix(a) || is_sym(a) || is_nil(a)) return a == b;
    if (is_obj_kind(a, OBJ_STR)) {
        if (!is_obj_kind(b, OBJ_STR)) return false;
        if (a == b) return true;
        ObjStr *sa = (ObjStr *)as_obj(a), *sb = (ObjStr *)as_obj(b);
        return sa->len == sb->len && memcmp(sa->data, sb->data, sa->len) == 0;
    }
    return key_equal(vm, a, b);
}

static bool hamt_get(VM *vm, Val root, uint64_t h, Val key, Val *out_val) {
    uint32_t shift = 0;
    Val cur = root;
    while (!is_nil(cur)) {
        ObjHdr *o = as_obj(cur);
        if (o->kind == OBJ_HLEAF) {
            ObjHLeaf *lf = (ObjHLeaf *)o;
            if (lf->hash != h) return false;
            for (uint32_t i = 0; i < lf->count; i++) {
                Val ek = lf->kv[i * 2u];
                if (val_equal_fast(vm, ek, key)) {
                    if (out_val) *out_val = lf->kv[i * 2u + 1u];
                    return true;
                }
            }
            return false;
        }
        ObjHBranch *br = (ObjHBranch *)o;
        uint32_t bit = 1u << ((h >> shift) & 31u);
        if (!(br->bitmap & bit)) return false;
        int pos = __builtin_popcount(br->bitmap & (bit - 1u));
        cur = br->children[pos];
        shift += 5u;
    }
    return false;
}

/* Structural equality with native IEEE semantics: NaN never equals anything, not even itself (so an
   identical operand is equal only when NaN-free). Nested map-key lookups recurse through hamt_get and
   are capped at S0_MAX_REC_DEPTH ("Maximum recursion depth exceeded", as native). */
static bool lisp_equal(VM *vm, Val a, Val b) {
    if (a == b) return s0_self_equal(vm, a);
    /* Fast path for atoms */
    if ((a & TAG_MASK) != (b & TAG_MASK)) return false;
    if (!is_pair(a) && !is_obj(a)) return false;
    if (is_obj(a)) {
        ObjHdr *oa = as_obj(a), *ob = as_obj(b);
        if (oa->kind != ob->kind) return false;
        if (oa->kind == OBJ_STR) {
            ObjStr *sa = (ObjStr *)oa, *sb = (ObjStr *)ob;
            if (sa->len != sb->len) return false;
            if ((sa->has_hash & 1u) && (sb->has_hash & 1u) && sa->hash != sb->hash) return false;
            return memcmp(sa->data, sb->data, sa->len) == 0;
        }
        if (oa->kind == OBJ_BIGINT) {
            ObjBigInt *ba = (ObjBigInt *)oa, *bb = (ObjBigInt *)ob;
            return ba->sign == bb->sign && ba->nlimbs == bb->nlimbs &&
                   memcmp(ba->limbs, bb->limbs, (size_t)ba->nlimbs * sizeof(uint32_t)) == 0;
        }
        if (oa->kind == OBJ_F64) return ((ObjF64 *)oa)->d == ((ObjF64 *)ob)->d;
        if (oa->kind == OBJ_FUTURE || oa->kind == OBJ_CLO) return false;
    }
    typedef struct { Val x, y; } EqPair;
    EqPair sbuf[64];
    EqPair *stk = sbuf;
    size_t top = 0, cap = 64;
    Val msbuf[64];
    Val *mstk = msbuf;
    size_t mcap = 64;
    /* Heap stacks are registered so a depth error raised by a nested comparison frees them. */
    CompCleanup cc_stk, cc_mstk;
    vm_cleanup_push(vm, &cc_stk, NULL);
    vm_cleanup_push(vm, &cc_mstk, NULL);
    stk[top++] = (EqPair){ a, b };
    bool eq = true;
    while (top > 0) {
        EqPair ep = stk[--top];
        Val x = ep.x, y = ep.y;
        s0_walk_tick(vm);
        if (x == y) {
            if (!s0_self_equal(vm, x)) { eq = false; break; }
            continue;
        }
        if ((x & TAG_MASK) != (y & TAG_MASK)) { eq = false; break; }
        if (is_pair(x)) {
            Pair *px = as_pair(x), *py = as_pair(y);
            if (top + 2 > cap) {
                size_t nc = cap * 2u;
                EqPair *ns = xmalloc(nc * sizeof(EqPair));
                memcpy(ns, stk, top * sizeof(EqPair));
                if (stk != sbuf) free(stk);
                stk = ns; cap = nc;
                cc_stk.ptr = stk;
            }
            stk[top++] = (EqPair){ px->cdr, py->cdr };
            stk[top++] = (EqPair){ px->car, py->car };
            continue;
        }
        if (!is_obj(x)) { eq = false; break; }
        ObjHdr *ox = as_obj(x), *oy = as_obj(y);
        if (ox->kind != oy->kind) { eq = false; break; }
        switch ((ObjKind)ox->kind) {
        case OBJ_STR: {
            ObjStr *sx = (ObjStr *)ox, *sy = (ObjStr *)oy;
            if (sx->len != sy->len || memcmp(sx->data, sy->data, sx->len) != 0) { eq = false; goto done; }
            break;
        }
        case OBJ_BIGINT: {
            ObjBigInt *bx = (ObjBigInt *)ox, *by = (ObjBigInt *)oy;
            if (bx->sign != by->sign || bx->nlimbs != by->nlimbs ||
                memcmp(bx->limbs, by->limbs, (size_t)bx->nlimbs * sizeof(uint32_t)) != 0) {
                eq = false; goto done;
            }
            break;
        }
        case OBJ_F64:
            if (((ObjF64 *)ox)->d != ((ObjF64 *)oy)->d) { eq = false; goto done; }
            break;
        case OBJ_VEC: {
            ObjVec *vx = (ObjVec *)ox, *vy = (ObjVec *)oy;
            if (vx->len != vy->len) { eq = false; goto done; }
            if (top + vx->len > cap) {
                size_t nc = cap * 2u;
                while (nc < top + vx->len) nc *= 2u;
                EqPair *ns = xmalloc(nc * sizeof(EqPair));
                memcpy(ns, stk, top * sizeof(EqPair));
                if (stk != sbuf) free(stk);
                stk = ns; cap = nc;
                cc_stk.ptr = stk;
            }
            for (size_t i = vx->len; i > 0; i--) {
                stk[top++] = (EqPair){ vx->elems[i - 1], vy->elems[i - 1] };
            }
            break;
        }
        case OBJ_I64VEC: {
            if (i64v_cmp((ObjI64Vec *)ox, (ObjI64Vec *)oy) != 0) { eq = false; goto done; }
            break;
        }
        case OBJ_MAP: {
            ObjMap *mx = (ObjMap *)ox, *my = (ObjMap *)oy;
            if (mx->len != my->len) { eq = false; goto done; }
            if (mx->len == 0) break;
            if (map_get_hash(vm, mx) != map_get_hash(vm, my)) { eq = false; goto done; }
            /* Iterate mx entries and lookup in my */
            size_t mtop = 0;
            mstk[mtop++] = mx->root;
            while (mtop > 0) {
                Val node = mstk[--mtop];
                ObjHdr *no = as_obj(node);
                if (no->kind == OBJ_HLEAF) {
                    ObjHLeaf *lf = (ObjHLeaf *)no;
                    for (uint32_t i = 0; i < lf->count; i++) {
                        Val k = lf->kv[i * 2u], v1 = lf->kv[i * 2u + 1u], v2 = VAL_NIL;
                        if (++vm->rec_depth > S0_MAX_REC_DEPTH) vm_errorf(vm, "Maximum recursion depth exceeded");
                        bool found = hamt_get(vm, my->root, lf->hash, k, &v2);
                        vm->rec_depth--;
                        if (!found) { eq = false; goto done; }
                        if (top + 1 > cap) {
                            size_t nc = cap * 2u;
                            EqPair *ns = xmalloc(nc * sizeof(EqPair));
                            memcpy(ns, stk, top * sizeof(EqPair));
                            if (stk != sbuf) free(stk);
                            stk = ns; cap = nc;
                            cc_stk.ptr = stk;
                        }
                        stk[top++] = (EqPair){ v1, v2 };
                    }
                } else {
                    ObjHBranch *br = (ObjHBranch *)no;
                    int n = __builtin_popcount(br->bitmap);
                    if (mtop + (size_t)n > mcap) {
                        size_t nc = mcap * 2u;
                        while (nc < mtop + (size_t)n) nc *= 2u;
                        Val *ns = xmalloc(nc * sizeof(Val));
                        memcpy(ns, mstk, mtop * sizeof(Val));
                        if (mstk != msbuf) free(mstk);
                        mstk = ns; mcap = nc;
                        cc_mstk.ptr = mstk;
                    }
                    for (int i = n - 1; i >= 0; i--) mstk[mtop++] = br->children[i];
                }
            }
            break;
        }
        default:
            eq = false;
            goto done;
        }
    }
done:
    vm_cleanup_pop(vm, &cc_mstk);
    vm_cleanup_pop(vm, &cc_stk);
    if (mstk != msbuf) free(mstk);
    if (stk != sbuf) free(stk);
    return eq;
}

static Val make_hleaf1(VM *vm, uint64_t h, Val k, Val v) {
    ObjHLeaf *lf = alloc_obj(vm, OBJ_HLEAF, sizeof(ObjHLeaf) + 2u * sizeof(Val));
    lf->hash = h;
    lf->count = 1;
    lf->kv[0] = k;
    lf->kv[1] = v;
    return make_obj_val(lf);
}

static Val make_hbranch(VM *vm, uint32_t bitmap, const Val *children, int n) {
    ObjHBranch *br = alloc_obj(vm, OBJ_HBRANCH, sizeof(ObjHBranch) + (size_t)n * sizeof(Val));
    br->bitmap = bitmap;
    memcpy(br->children, children, (size_t)n * sizeof(Val));
    return make_obj_val(br);
}

static Val hamt_merge_leaves(VM *vm, Val l1, Val l2, uint32_t shift) {
    uint64_t h1 = ((ObjHLeaf *)as_obj(l1))->hash;
    uint64_t h2 = ((ObjHLeaf *)as_obj(l2))->hash;
    uint32_t idx1 = (uint32_t)((h1 >> shift) & 31u);
    uint32_t idx2 = (uint32_t)((h2 >> shift) & 31u);
    if (idx1 == idx2) {
        Val child = hamt_merge_leaves(vm, l1, l2, shift + 5u);
        return make_hbranch(vm, 1u << idx1, &child, 1);
    }
    Val ch[2];
    if (idx1 < idx2) { ch[0] = l1; ch[1] = l2; }
    else { ch[0] = l2; ch[1] = l1; }
    return make_hbranch(vm, (1u << idx1) | (1u << idx2), ch, 2);
}

static Val hamt_put_rec(VM *vm, Val node, uint64_t h, Val key, Val val, uint32_t shift, int *added) {
    if (is_nil(node)) { *added = 1; return make_hleaf1(vm, h, key, val); }
    ObjHdr *o = as_obj(node);
    if (o->kind == OBJ_HLEAF) {
        ObjHLeaf *lf = (ObjHLeaf *)o;
        if (lf->hash == h) {
            for (uint32_t i = 0; i < lf->count; i++) {
                Val ek = lf->kv[i * 2u];
                if (key_equal(vm, ek, key)) {
                    *added = 0;
                    ObjHLeaf *nlf = alloc_obj(vm, OBJ_HLEAF,
                                              sizeof(ObjHLeaf) + (size_t)lf->count * 2u * sizeof(Val));
                    nlf->hash = h;
                    nlf->count = lf->count;
                    memcpy(nlf->kv, lf->kv, (size_t)lf->count * 2u * sizeof(Val));
                    nlf->kv[i * 2u] = key;
                    nlf->kv[i * 2u + 1u] = val;
                    return make_obj_val(nlf);
                }
            }
            *added = 1;
            uint32_t nc = lf->count + 1u;
            ObjHLeaf *nlf = alloc_obj(vm, OBJ_HLEAF, sizeof(ObjHLeaf) + (size_t)nc * 2u * sizeof(Val));
            nlf->hash = h;
            nlf->count = nc;
            memcpy(nlf->kv, lf->kv, (size_t)lf->count * 2u * sizeof(Val));
            nlf->kv[lf->count * 2u] = key;
            nlf->kv[lf->count * 2u + 1u] = val;
            return make_obj_val(nlf);
        }
        *added = 1;
        Val l2 = make_hleaf1(vm, h, key, val);
        return hamt_merge_leaves(vm, node, l2, shift);
    }
    ObjHBranch *br = (ObjHBranch *)o;
    uint32_t bit = 1u << ((h >> shift) & 31u);
    int n = __builtin_popcount(br->bitmap);
    int pos = __builtin_popcount(br->bitmap & (bit - 1u));
    Val nch[32];
    if (br->bitmap & bit) {
        Val nc = hamt_put_rec(vm, br->children[pos], h, key, val, shift + 5u, added);
        memcpy(nch, br->children, (size_t)n * sizeof(Val));
        nch[pos] = nc;
        return make_hbranch(vm, br->bitmap, nch, n);
    }
    *added = 1;
    Val l2 = make_hleaf1(vm, h, key, val);
    memcpy(nch, br->children, (size_t)pos * sizeof(Val));
    nch[pos] = l2;
    memcpy(nch + pos + 1, br->children + pos, (size_t)(n - pos) * sizeof(Val));
    return make_hbranch(vm, br->bitmap | bit, nch, n + 1);
}

static Val hamt_del_rec(VM *vm, Val node, uint64_t h, Val key, uint32_t shift, int *removed) {
    if (is_nil(node)) { *removed = 0; return VAL_NIL; }
    ObjHdr *o = as_obj(node);
    if (o->kind == OBJ_HLEAF) {
        ObjHLeaf *lf = (ObjHLeaf *)o;
        if (lf->hash != h) { *removed = 0; return node; }
        for (uint32_t i = 0; i < lf->count; i++) {
            Val ek = lf->kv[i * 2u];
            if (key_equal(vm, ek, key)) {
                *removed = 1;
                if (lf->count == 1) return VAL_NIL;
                uint32_t nc = lf->count - 1u;
                ObjHLeaf *nlf = alloc_obj(vm, OBJ_HLEAF, sizeof(ObjHLeaf) + (size_t)nc * 2u * sizeof(Val));
                nlf->hash = h;
                nlf->count = nc;
                memcpy(nlf->kv, lf->kv, (size_t)i * 2u * sizeof(Val));
                memcpy(nlf->kv + i * 2u, lf->kv + (i + 1u) * 2u, (size_t)(nc - i) * 2u * sizeof(Val));
                return make_obj_val(nlf);
            }
        }
        *removed = 0;
        return node;
    }
    ObjHBranch *br = (ObjHBranch *)o;
    uint32_t bit = 1u << ((h >> shift) & 31u);
    if (!(br->bitmap & bit)) { *removed = 0; return node; }
    int n = __builtin_popcount(br->bitmap);
    int pos = __builtin_popcount(br->bitmap & (bit - 1u));
    Val nc = hamt_del_rec(vm, br->children[pos], h, key, shift + 5u, removed);
    if (!*removed) return node;
    Val nch[32];
    if (is_nil(nc)) {
        uint32_t nbm = br->bitmap ^ bit;
        if (nbm == 0) return VAL_NIL;
        int nn = n - 1;
        memcpy(nch, br->children, (size_t)pos * sizeof(Val));
        memcpy(nch + pos, br->children + pos + 1, (size_t)(nn - pos) * sizeof(Val));
        if (nn == 1 && is_obj_kind(nch[0], OBJ_HLEAF)) return nch[0];
        return make_hbranch(vm, nbm, nch, nn);
    }
    memcpy(nch, br->children, (size_t)n * sizeof(Val));
    nch[pos] = nc;
    if (n == 1 && is_obj_kind(nch[0], OBJ_HLEAF)) return nch[0];
    return make_hbranch(vm, br->bitmap, nch, n);
}

static Val map_put_val(VM *vm, ObjMap *m, Val key, Val val) {
    int added = 0;
    uint64_t h = lisp_hash(vm, key);
    Val nroot = hamt_put_rec(vm, m->root, h, key, val, 0, &added);
    ObjMap *nm = alloc_obj(vm, OBJ_MAP, sizeof(ObjMap));
    nm->root = nroot;
    nm->len = m->len + (size_t)added;
    nm->hash = 0;
    nm->has_hash = 0;
    return make_obj_val(nm);
}

static Val map_del_val(VM *vm, Val mval, ObjMap *m, Val key) {
    int removed = 0;
    uint64_t h = lisp_hash(vm, key);
    Val nroot = hamt_del_rec(vm, m->root, h, key, 0, &removed);
    if (!removed) return mval;
    if (m->len == 1) return vm->empty_map;
    ObjMap *nm = alloc_obj(vm, OBJ_MAP, sizeof(ObjMap));
    nm->root = nroot;
    nm->len = m->len - 1u;
    nm->hash = 0;
    nm->has_hash = 0;
    return make_obj_val(nm);
}

static Val map_keys_list(VM *vm, ObjMap *m);

/* =========================================================================
 * 9. String Builder & Deterministic Iterative S-Expression Formatter
 * ========================================================================= */

typedef struct {
    char *data;
    size_t len;
    size_t cap;
} StrBuf;

static void sb_init(StrBuf *sb) {
    sb->cap = 256;
    sb->len = 0;
    sb->data = xmalloc(sb->cap);
    sb->data[0] = '\0';
}

static void sb_reserve(StrBuf *sb, size_t extra) {
    if (sb->len + extra + 1 > sb->cap) {
        size_t nc = sb->cap * 2u;
        while (nc < sb->len + extra + 1) nc *= 2u;
        sb->data = xrealloc(sb->data, nc);
        sb->cap = nc;
    }
}

static void sb_append_n(StrBuf *sb, const char *s, size_t n) {
    sb_reserve(sb, n);
    memcpy(sb->data + sb->len, s, n);
    sb->len += n;
    sb->data[sb->len] = '\0';
}

static void sb_append(StrBuf *sb, const char *s) { sb_append_n(sb, s, strlen(s)); }
static void sb_putc(StrBuf *sb, char c) { sb_reserve(sb, 1); sb->data[sb->len++] = c; sb->data[sb->len] = '\0'; }

static void sb_append_escaped_str(StrBuf *sb, const char *s, size_t n) {
    sb_putc(sb, '"');
    for (size_t i = 0; i < n; i++) {
        char c = s[i];
        if (c == '\\') sb_append_n(sb, "\\\\", 2);
        else if (c == '"') sb_append_n(sb, "\\\"", 2);
        else if (c == '\n') sb_append_n(sb, "\\n", 2);
        else if (c == '\t') sb_append_n(sb, "\\t", 2);
        else if (c == '\r') sb_append_n(sb, "\\r", 2);
        else sb_putc(sb, c);
    }
    sb_putc(sb, '"');
}

static void format_f64_into(double d, StrBuf *out) {
    if (isnan(d)) { sb_append_n(out, "nan", 3); return; }
    if (isinf(d)) {
        if (d < 0) sb_append_n(out, "-inf", 4);
        else sb_append_n(out, "inf", 3);
        return;
    }
    bool neg = signbit(d) != 0;
    if (d == 0.0) {
        if (neg) sb_append_n(out, "-0.0", 4);
        else sb_append_n(out, "0.0", 3);
        return;
    }
    double ad = fabs(d);
    char ebuf[64];
    int prec;
    for (prec = 0; prec < 16; prec++) {
        snprintf(ebuf, sizeof(ebuf), "%.*e", prec, ad);
        if (strtod(ebuf, NULL) == ad) break;
        /* Asymmetric Voronoi intervals at exact powers of 2 can cause round-to-even
         * snprintf to step just below the lower boundary; try bumping 1 ulp up. */
        char cand_up[64];
        memcpy(cand_up, ebuf, sizeof(cand_up));
        char *ep = strchr(cand_up, 'e');
        if (!ep) ep = strchr(cand_up, 'E');
        if (ep) {
            bool carry = true;
            for (char *q = ep - 1; q >= cand_up; q--) {
                if (*q == '.') continue;
                if (*q < '9') {
                    (*q)++;
                    carry = false;
                    break;
                }
                *q = '0';
            }
            if (carry) {
                long exp_val = strtol(ep + 1, NULL, 10) + 1;
                if (prec == 0) {
                    snprintf(cand_up, sizeof(cand_up), "1e%+03ld", exp_val);
                } else {
                    size_t pos = 0;
                    cand_up[pos++] = '1';
                    cand_up[pos++] = '.';
                    for (int k = 0; k < prec && pos + 16 < sizeof(cand_up); k++) cand_up[pos++] = '0';
                    snprintf(cand_up + pos, sizeof(cand_up) - pos, "e%+03ld", exp_val);
                }
            }
            if (strtod(cand_up, NULL) == ad) { memcpy(ebuf, cand_up, sizeof(ebuf)); break; }
        }
    }
    if (prec == 16) snprintf(ebuf, sizeof(ebuf), "%.16e", ad);
    char digs[32];
    size_t nd = 0;
    const char *p = ebuf;
    while (*p && *p != 'e' && *p != 'E') {
        if (*p >= '0' && *p <= '9' && nd < sizeof(digs) - 1) digs[nd++] = *p;
        p++;
    }
    while (nd > 1 && digs[nd - 1] == '0') nd--;
    digs[nd] = '\0';
    long e10 = 0;
    if (*p == 'e' || *p == 'E') e10 = strtol(p + 1, NULL, 10);
    if (neg) sb_putc(out, '-');
    if (e10 >= -4 && e10 < 15) {
        if (e10 >= 0) {
            size_t ip_len = (size_t)e10 + 1u;
            for (size_t k = 0; k < ip_len; k++) sb_putc(out, (k < nd) ? digs[k] : '0');
            sb_putc(out, '.');
            if (nd > ip_len) {
                sb_append_n(out, digs + ip_len, nd - ip_len);
            } else {
                sb_putc(out, '0');
            }
        } else {
            sb_append_n(out, "0.", 2);
            for (long z = 0; z < -e10 - 1; z++) sb_putc(out, '0');
            sb_append_n(out, digs, nd);
        }
    } else {
        sb_putc(out, digs[0]);
        sb_putc(out, '.');
        if (nd > 1) sb_append_n(out, digs + 1, nd - 1);
        else sb_putc(out, '0');
        char exp_buf[24];
        int en = snprintf(exp_buf, sizeof(exp_buf), "e%c%ld", (e10 >= 0) ? '+' : '-', labs(e10));
        sb_append_n(out, exp_buf, (size_t)en);
    }
}

static bool is_f64_literal_atom(const char *s, size_t len);

/* True when a symbol name would not read back as the same symbol (see README "Symbols round-trip"). */
static bool sym_needs_bars(const char *n, size_t len) {
    if (len == 0) return true;
    if (len == 3 && n[0] == 'n' && n[1] == 'i' && n[2] == 'l') return true;
    if (len == 1 && n[0] == '.') return true;
    if (n[0] == '#') return true;
    for (size_t k = 0; k < len; k++) {
        char c = n[k];
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '(' || c == ')' || c == ';' ||
            c == '\'' || c == '"' || c == '`' || c == ',' || c == '|' || c == '\\')
            return true;
    }
    bool is_int = false;
    if (n[0] >= '0' && n[0] <= '9') {
        is_int = true;
        for (size_t k = 1; k < len; k++) if (n[k] < '0' || n[k] > '9') { is_int = false; break; }
    } else if (len > 1 && n[0] == '-') {
        is_int = true;
        for (size_t k = 1; k < len; k++) if (n[k] < '0' || n[k] > '9') { is_int = false; break; }
    }
    if (is_int) return true;
    return is_f64_literal_atom(n, len);
}

static void format_sexp_into(VM *vm, Val val, StrBuf *out) {
    typedef struct { uint8_t kind; const char *lit; Val val; } FItem;
    FItem sbuf[64];
    FItem *stk = sbuf;
    size_t top = 0, cap = 64;
    stk[top++] = (FItem){ 0, NULL, val };
    /* Inside a memory-limited sandbox the uncharged C output buffer may not outgrow the remaining
       budget, so printing shared (DAG) structure cannot expand exponentially past mem_limit. On
       overflow the buffer is freed here (callers register its cleanup only after this returns). */
    size_t budget = SIZE_MAX;
    if (vm->mem_limit > 0) {
        budget = (vm->total_alloc_bytes < vm->mem_limit) ? vm->mem_limit - vm->total_alloc_bytes : 0u;
    }
    #define FPUSH(item) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            FItem *ns = xmalloc(nc * sizeof(FItem)); \
            memcpy(ns, stk, top * sizeof(FItem)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (item); \
    } while (0)
    while (top > 0) {
        if (out->len > budget) {
            if (stk != sbuf) free(stk);
            free(out->data);
            out->data = NULL;
            out->len = 0;
            out->cap = 0;
            vm_errorf(vm, "Sandbox memory limit exceeded");
        }
        FItem it = stk[--top];
        if (it.kind == 1) { sb_append(out, it.lit); continue; }
        Val v = it.val;
        if (is_nil(v)) {
            sb_append_n(out, "nil", 3);
        } else if (is_sym(v)) {
            SymEntry *se = &vm->syms[sym_id(v)];
            if (sym_needs_bars(se->name, se->len)) {
                sb_putc(out, '|');
                for (size_t k = 0; k < se->len; k++) {
                    if (se->name[k] == '|' || se->name[k] == '\\') sb_putc(out, '\\');
                    sb_putc(out, se->name[k]);
                }
                sb_putc(out, '|');
            } else {
                sb_append_n(out, se->name, se->len);
            }
        } else if (is_fix(v)) {
            char nb[32];
            int n = snprintf(nb, sizeof(nb), "%" PRId64, unbox_fix(v));
            sb_append_n(out, nb, (size_t)n);
        } else if (is_builtin(v)) {
            sb_append(out, "#<builtin ");
            sb_append(out, vm->builtin_names[builtin_id(v)]);
            sb_putc(out, '>');
        } else if (is_pair(v)) {
            Pair *p = as_pair(v);
            if (is_sym(p->car) && sym_id(p->car) == vm->sp_syms.quote &&
                is_pair(p->cdr) && is_nil(as_pair(p->cdr)->cdr)) {
                sb_putc(out, '\'');
                FPUSH(((FItem){ 0, NULL, as_pair(p->cdr)->car }));
            } else {
                sb_putc(out, '(');
                Val ebuf[32];
                Val *elems = ebuf;
                size_t ne = 0, ecap = 32;
                Val cur = v;
                while (is_pair(cur)) {
                    if (ne == ecap) {
                        size_t nc = ecap * 2u;
                        Val *ne2 = xmalloc(nc * sizeof(Val));
                        memcpy(ne2, elems, ne * sizeof(Val));
                        if (elems != ebuf) free(elems);
                        elems = ne2; ecap = nc;
                    }
                    elems[ne++] = as_pair(cur)->car;
                    cur = as_pair(cur)->cdr;
                }
                FPUSH(((FItem){ 1, ")", VAL_NIL }));
                if (!is_nil(cur)) {
                    FPUSH(((FItem){ 0, NULL, cur }));
                    FPUSH(((FItem){ 1, " . ", VAL_NIL }));
                }
                for (size_t i = ne; i > 0; i--) {
                    FPUSH(((FItem){ 0, NULL, elems[i - 1] }));
                    if (i > 1) FPUSH(((FItem){ 1, " ", VAL_NIL }));
                }
                if (elems != ebuf) free(elems);
            }
        } else if (is_obj(v)) {
            ObjHdr *o = as_obj(v);
            char nb[64];
            switch ((ObjKind)o->kind) {
            case OBJ_STR: {
                ObjStr *s = (ObjStr *)o;
                sb_append_escaped_str(out, s->data, s->len);
                break;
            }
            case OBJ_BIGINT: {
                size_t blen = 0;
                char *bstr = bigint_to_cstr((const ObjBigInt *)o, &blen);
                sb_append_n(out, bstr, blen);
                free(bstr);
                break;
            }
            case OBJ_F64:
                format_f64_into(((ObjF64 *)o)->d, out);
                break;
            case OBJ_I64VEC: {
                int n = snprintf(nb, sizeof(nb), "#<i64-vec:%zu>", ((ObjI64Vec *)o)->len);
                sb_append_n(out, nb, (size_t)n);
                break;
            }
            case OBJ_FUTURE:
                sb_append(out, "#<future>");
                break;
            case OBJ_VEC: {
                ObjVec *vec = (ObjVec *)o;
                sb_append_n(out, "#(", 2);
                FPUSH(((FItem){ 1, ")", VAL_NIL }));
                for (size_t i = vec->len; i > 0; i--) {
                    FPUSH(((FItem){ 0, NULL, vec->elems[i - 1] }));
                    if (i > 1) FPUSH(((FItem){ 1, " ", VAL_NIL }));
                }
                break;
            }
            case OBJ_MAP: {
                int n = snprintf(nb, sizeof(nb), "#<map:%zu>", ((ObjMap *)o)->len);
                sb_append_n(out, nb, (size_t)n);
                break;
            }
            case OBJ_CLO: {
                ObjClo *c = (ObjClo *)o;
                sb_append(out, "#<function ");
                if (c->proto->name) sb_append_n(out, c->proto->name, c->proto->name_len);
                else sb_append(out, "<lambda>");
                sb_putc(out, '>');
                break;
            }
            default:
                sb_append(out, "#<object>");
                break;
            }
        }
    }
    #undef FPUSH
    if (stk != sbuf) free(stk);
    if (out->len > budget) {
        free(out->data);
        out->data = NULL;
        out->len = 0;
        out->cap = 0;
        vm_errorf(vm, "Sandbox memory limit exceeded");
    }
}

static Val format_sexp_val(VM *vm, Val v) {
    StrBuf sb;
    sb_init(&sb);
    format_sexp_into(vm, v, &sb);
    CompCleanup cc_sb;
    vm_cleanup_push(vm, &cc_sb, sb.data);
    Val res = make_str_n(vm, sb.data, sb.len);
    vm_cleanup_pop(vm, &cc_sb);
    free(sb.data);
    return res;
}

static int cmp_bytes_lex(const char *a, size_t la, const char *b, size_t lb) {
    size_t lim = la < lb ? la : lb;
    if (lim > 0) {
        int c = memcmp(a, b, lim);
        if (c != 0) return (c < 0) ? -1 : 1;
    }
    return (la < lb) ? -1 : ((la > lb) ? 1 : 0);
}

static int cmp_f64_total(double a, double b) {
    if (a < b) return -1;
    if (a > b) return 1;
    uint64_t ba = 0, bb = 0;
    memcpy(&ba, &a, 8);
    memcpy(&bb, &b, 8);
    if (a == b) {
        if (a == 0.0 && ba != bb) return (ba > bb) ? -1 : 1;
        return 0;
    }
    int ao = (a == a);
    int bo = (b == b);
    if (ao != bo) return ao ? -1 : 1;
    return (ba < bb) ? -1 : ((ba > bb) ? 1 : 0);
}

static int key_rank(Val v) {
    if (is_int_val(v)) return 0;
    if (is_obj_kind(v, OBJ_F64)) return 1;
    if (is_obj_kind(v, OBJ_STR)) return 2;
    if (is_sym(v)) return 3;
    if (is_nil(v)) return 4;
    if (is_pair(v)) return 5;
    if (is_obj_kind(v, OBJ_VEC)) return 6;
    if (is_obj_kind(v, OBJ_MAP)) return 7;
    if (is_obj_kind(v, OBJ_I64VEC)) return 9;
    return 10;
}

static Val map_vals_for_keys(VM *vm, ObjMap *m, Val keys) {
    Val rvals = VAL_NIL;
    Val cur = keys;
    while (is_pair(cur)) {
        Val k = as_pair(cur)->car;
        Val v = VAL_NIL;
        hamt_get(vm, m->root, lisp_hash(vm, k), k, &v);
        rvals = alloc_pair(vm, v, rvals);
        cur = as_pair(cur)->cdr;
    }
    Val vals = VAL_NIL;
    while (is_pair(rvals)) { vals = alloc_pair(vm, as_pair(rvals)->car, vals); rvals = as_pair(rvals)->cdr; }
    return vals;
}

static int key_cmp(VM *vm, Val a, Val b) {
    typedef struct { Val x, y; } KPair;
    KPair sbuf[64];
    KPair *stk = sbuf;
    size_t top = 0, cap = 64;
    CompCleanup cc_stk;
    vm_cleanup_push(vm, &cc_stk, NULL);
    #define KPUSH(vx, vy) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            KPair *ns = xmalloc(nc * sizeof(KPair)); \
            memcpy(ns, stk, top * sizeof(KPair)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
            cc_stk.ptr = stk; \
        } \
        stk[top++] = (KPair){ (vx), (vy) }; \
    } while (0)
    KPUSH(a, b);
    int cmp_res = 0;
    while (top > 0) {
        KPair kp = stk[--top];
        Val x = kp.x, y = kp.y;
        s0_walk_tick(vm);
        if (x == y) continue;
        int rx = key_rank(x);
        int ry = key_rank(y);
        if (rx != ry) { cmp_res = (rx < ry) ? -1 : 1; break; }
        if (rx == 0) {
            cmp_res = int_cmp(x, y);
            if (cmp_res != 0) break;
        } else if (rx == 1) {
            cmp_res = cmp_f64_total(((ObjF64 *)as_obj(x))->d, ((ObjF64 *)as_obj(y))->d);
            if (cmp_res != 0) break;
        } else if (rx == 2) {
            ObjStr *sx = (ObjStr *)as_obj(x), *sy = (ObjStr *)as_obj(y);
            cmp_res = cmp_bytes_lex(sx->data, sx->len, sy->data, sy->len);
            if (cmp_res != 0) break;
        } else if (rx == 3) {
            SymEntry *sx = &vm->syms[sym_id(x)], *sy = &vm->syms[sym_id(y)];
            cmp_res = cmp_bytes_lex(sx->name, sx->len, sy->name, sy->len);
            if (cmp_res != 0) break;
        } else if (rx == 4) {
            continue;
        } else if (rx == 5) {
            Pair *px = as_pair(x), *py = as_pair(y);
            KPUSH(px->cdr, py->cdr);
            KPUSH(px->car, py->car);
        } else if (rx == 6) {
            ObjVec *vx = (ObjVec *)as_obj(x), *vy = (ObjVec *)as_obj(y);
            if (vx->len != vy->len) { cmp_res = (vx->len < vy->len) ? -1 : 1; break; }
            for (size_t i = vx->len; i > 0; i--) KPUSH(vx->elems[i - 1], vy->elems[i - 1]);
        } else if (rx == 7) {
            ObjMap *mx = (ObjMap *)as_obj(x), *my = (ObjMap *)as_obj(y);
            if (mx->len != my->len) { cmp_res = (mx->len < my->len) ? -1 : 1; break; }
            if (mx->len == 0) continue;
            /* map_keys_list sorts with key_cmp again: cap the nesting of map-valued keys */
            if (++vm->rec_depth > S0_MAX_REC_DEPTH) vm_errorf(vm, "Maximum recursion depth exceeded");
            Val kx = map_keys_list(vm, mx);
            Val ky = map_keys_list(vm, my);
            Val vx_vals = map_vals_for_keys(vm, mx, kx);
            Val vy_vals = map_vals_for_keys(vm, my, ky);
            vm->rec_depth--;
            KPUSH(vx_vals, vy_vals);
            KPUSH(kx, ky);
        } else if (rx == 9) {
            cmp_res = i64v_cmp((ObjI64Vec *)as_obj(x), (ObjI64Vec *)as_obj(y));
            if (cmp_res != 0) break;
        } else {
            /* format_sexp_into frees its own buffer if it raises, so each cleanup is registered only
               after its buffer is complete (a stale pointer would otherwise be freed twice). */
            StrBuf sbx, sby;
            sb_init(&sbx);
            format_sexp_into(vm, x, &sbx);
            CompCleanup cc_sx;
            vm_cleanup_push(vm, &cc_sx, sbx.data);
            sb_init(&sby);
            format_sexp_into(vm, y, &sby);
            CompCleanup cc_sy;
            vm_cleanup_push(vm, &cc_sy, sby.data);
            cmp_res = cmp_bytes_lex(sbx.data, sbx.len, sby.data, sby.len);
            vm_cleanup_pop(vm, &cc_sy);
            free(sby.data);
            vm_cleanup_pop(vm, &cc_sx);
            free(sbx.data);
            if (cmp_res == 0) {
                if (is_obj(x) && is_obj(y)) {
                    uint32_t ix = obj_stable_id(vm, as_obj(x));
                    uint32_t iy = obj_stable_id(vm, as_obj(y));
                    cmp_res = (ix < iy) ? -1 : ((ix > iy) ? 1 : 0);
                } else {
                    cmp_res = (x < y) ? -1 : ((x > y) ? 1 : 0);
                }
            }
            if (cmp_res != 0) break;
        }
    }
    #undef KPUSH
    vm_cleanup_pop(vm, &cc_stk);
    if (stk != sbuf) free(stk);
    return cmp_res;
}

static void sort_keys_array(VM *vm, Val *arr, size_t n) {
    if (n <= 1) return;
    Val tbuf[64];
    Val *tmp = (n <= 64) ? tbuf : xmalloc(n * sizeof(Val));
    CompCleanup cc_tmp;
    vm_cleanup_push(vm, &cc_tmp, (tmp != tbuf) ? tmp : NULL);
    for (size_t width = 1; width < n; width *= 2u) {
        for (size_t i = 0; i < n; i += 2u * width) {
            size_t mid = i + width;
            if (mid > n) mid = n;
            size_t end = i + 2u * width;
            if (end > n) end = n;
            size_t p = i, q = mid, k = i;
            while (p < mid && q < end) {
                if (key_cmp(vm, arr[p], arr[q]) <= 0) {
                    tmp[k++] = arr[p++];
                } else {
                    tmp[k++] = arr[q++];
                }
            }
            while (p < mid) tmp[k++] = arr[p++];
            while (q < end) tmp[k++] = arr[q++];
        }
        memcpy(arr, tmp, n * sizeof(Val));
    }
    vm_cleanup_pop(vm, &cc_tmp);
    if (tmp != tbuf) free(tmp);
}

static Val map_keys_list(VM *vm, ObjMap *m) {
    if (is_nil(m->root) || m->len == 0) return VAL_NIL;
    size_t cap_arr = m->len;
    Val abuf[64];
    Val *arr = (cap_arr <= 64) ? abuf : xmalloc(cap_arr * sizeof(Val));
    CompCleanup cc_arr;
    vm_cleanup_push(vm, &cc_arr, (arr != abuf) ? arr : NULL);
    Val sbuf[64];
    Val *stk = sbuf;
    size_t top = 0, cap = 64, count = 0;
    CompCleanup cc_stk;
    vm_cleanup_push(vm, &cc_stk, NULL);
    stk[top++] = m->root;
    while (top > 0) {
        Val node = stk[--top];
        ObjHdr *o = as_obj(node);
        if (o->kind == OBJ_HLEAF) {
            ObjHLeaf *lf = (ObjHLeaf *)o;
            for (uint32_t i = 0; i < lf->count; i++) {
                if (count == cap_arr) {
                    size_t nc = cap_arr * 2u;
                    Val *na = xmalloc(nc * sizeof(Val));
                    memcpy(na, arr, count * sizeof(Val));
                    if (arr != abuf) free(arr);
                    arr = na; cap_arr = nc;
                    cc_arr.ptr = arr;
                }
                arr[count++] = lf->kv[i * 2u];
            }
        } else {
            ObjHBranch *br = (ObjHBranch *)o;
            int n = __builtin_popcount(br->bitmap);
            if (top + (size_t)n > cap) {
                size_t nc = cap * 2u;
                while (nc < top + (size_t)n) nc *= 2u;
                Val *ns = xmalloc(nc * sizeof(Val));
                memcpy(ns, stk, top * sizeof(Val));
                if (stk != sbuf) free(stk);
                stk = ns; cap = nc;
                cc_stk.ptr = stk;
            }
            for (int i = n - 1; i >= 0; i--) stk[top++] = br->children[i];
        }
    }
    vm_cleanup_pop(vm, &cc_stk);
    if (stk != sbuf) free(stk);
    sort_keys_array(vm, arr, count);
    Val res = VAL_NIL;
    for (size_t i = count; i > 0; i--) res = alloc_pair(vm, arr[i - 1], res);
    vm_cleanup_pop(vm, &cc_arr);
    if (arr != abuf) free(arr);
    return res;
}

/* (map-merge m1 m2): m1 with every entry of m2 put over it (m2 wins), read straight from m2's HAMT leaves like the
   native rt_b_map_merge. Builtins run between GC safepoints, so the maps built here need no rooting. */
static Val map_merge_val(VM *vm, Val acc, ObjMap *m2) {
    Val sbuf[64];
    Val *stk = sbuf;
    size_t top = 0, cap = 64;
    CompCleanup cc_stk;
    vm_cleanup_push(vm, &cc_stk, NULL);
    stk[top++] = m2->root;
    while (top > 0) {
        Val node = stk[--top];
        ObjHdr *o = as_obj(node);
        if (o->kind == OBJ_HLEAF) {
            ObjHLeaf *lf = (ObjHLeaf *)o;
            for (uint32_t i = 0; i < lf->count; i++) {
                acc = map_put_val(vm, (ObjMap *)as_obj(acc), lf->kv[i * 2u], lf->kv[i * 2u + 1u]);
            }
        } else {
            ObjHBranch *br = (ObjHBranch *)o;
            int n = __builtin_popcount(br->bitmap);
            if (top + (size_t)n > cap) {
                size_t nc = cap * 2u;
                while (nc < top + (size_t)n) nc *= 2u;
                Val *ns = xmalloc(nc * sizeof(Val));
                memcpy(ns, stk, top * sizeof(Val));
                if (stk != sbuf) free(stk);
                stk = ns; cap = nc;
                cc_stk.ptr = stk;
            }
            for (int i = n - 1; i >= 0; i--) stk[top++] = br->children[i];
        }
    }
    vm_cleanup_pop(vm, &cc_stk);
    if (stk != sbuf) free(stk);
    return acc;
}

static Val format_program_val(VM *vm, Val forms) {
    StrBuf sb;
    sb_init(&sb);
    Val cur = forms;
    bool first = true;
    while (is_pair(cur)) {
        if (!first) sb_append_n(&sb, "\n\n", 2);
        format_sexp_into(vm, as_pair(cur)->car, &sb);
        first = false;
        cur = as_pair(cur)->cdr;
    }
    if (!is_nil(cur)) { free(sb.data); vm_errorf(vm, "format-program expects proper list"); }
    if (!first) sb_putc(&sb, '\n');
    CompCleanup cc_sb;
    vm_cleanup_push(vm, &cc_sb, sb.data);
    Val res = make_str_n(vm, sb.data, sb.len);
    vm_cleanup_pop(vm, &cc_sb);
    free(sb.data);
    return res;
}

/* =========================================================================
 * 10. Fast Single-Pass Iterative S-Expression Reader
 * ========================================================================= */

static bool is_f64_literal_atom(const char *s, size_t len) {
    if (len == 0) return false;
    size_t i = 0;
    if (s[i] == '+' || s[i] == '-') i++;
    size_t d1 = i;
    while (i < len && s[i] >= '0' && s[i] <= '9') i++;
    if (i == d1) return false;
    bool has_frac_or_exp = false;
    if (i < len && s[i] == '.') {
        i++;
        size_t d2 = i;
        while (i < len && s[i] >= '0' && s[i] <= '9') i++;
        if (i == d2) return false;
        has_frac_or_exp = true;
    }
    if (i < len && (s[i] == 'e' || s[i] == 'E')) {
        i++;
        if (i < len && (s[i] == '+' || s[i] == '-')) i++;
        size_t d3 = i;
        while (i < len && s[i] >= '0' && s[i] <= '9') i++;
        if (i == d3) return false;
        has_frac_or_exp = true;
    }
    return i == len && has_frac_or_exp;
}

static Val parse_f64_literal_val(VM *vm, const char *s, size_t len) {
    char sbuf[128];
    char *buf = (len < sizeof(sbuf)) ? sbuf : xmalloc(len + 1);
    memcpy(buf, s, len);
    buf[len] = '\0';
    errno = 0;
    double d = strtod(buf, NULL);
    if (buf != sbuf) free(buf);
    return make_f64(vm, d);
}

static bool lit_equal(Val a, Val b) {
    ObjHdr *x = as_obj(a), *y = as_obj(b);
    if (x->kind != y->kind) return false;
    if (x->kind == OBJ_STR) {
        ObjStr *p = (ObjStr *)x, *q = (ObjStr *)y;
        return p->len == q->len && memcmp(p->data, q->data, p->len) == 0;
    }
    ObjBigInt *p = (ObjBigInt *)x, *q = (ObjBigInt *)y;
    return p->sign == q->sign && p->nlimbs == q->nlimbs &&
           memcmp(p->limbs, q->limbs, p->nlimbs * sizeof(uint32_t)) == 0;
}

/* Share equal string / bigint literals program-wide, as the native compiler's constant pool does
   (observable through `eq`). */
static Val intern_literal(VM *vm, Val v) {
    if (!(is_obj_kind(v, OBJ_STR) || is_obj_kind(v, OBJ_BIGINT))) return v;
    uint64_t h;
    if (is_obj_kind(v, OBJ_STR)) h = hash_bytes(((ObjStr *)as_obj(v))->data, ((ObjStr *)as_obj(v))->len);
    else h = hash_bytes((const char *)((ObjBigInt *)as_obj(v))->limbs,
                        ((ObjBigInt *)as_obj(v))->nlimbs * sizeof(uint32_t)) ^ 0x9e3779b97f4a7c15ULL;
    if ((vm->lit_n + 1) * 2 > vm->lit_cap) {
        size_t nc = vm->lit_cap ? vm->lit_cap * 2 : 256;
        Val *nt = xmalloc(nc * sizeof(Val));
        for (size_t i = 0; i < nc; i++) nt[i] = VAL_UNDEF;
        for (size_t i = 0; i < vm->lit_cap; i++) {
            Val e = vm->lit_tab[i];
            if (e == VAL_UNDEF) continue;
            uint64_t he;
            if (is_obj_kind(e, OBJ_STR)) he = hash_bytes(((ObjStr *)as_obj(e))->data, ((ObjStr *)as_obj(e))->len);
            else he = hash_bytes((const char *)((ObjBigInt *)as_obj(e))->limbs,
                                 ((ObjBigInt *)as_obj(e))->nlimbs * sizeof(uint32_t)) ^ 0x9e3779b97f4a7c15ULL;
            size_t sl = (size_t)(he & (nc - 1));
            while (nt[sl] != VAL_UNDEF) sl = (sl + 1) & (nc - 1);
            nt[sl] = e;
        }
        free(vm->lit_tab);
        vm->lit_tab = nt;
        vm->lit_cap = nc;
    }
    size_t sl = (size_t)(h & (vm->lit_cap - 1));
    while (vm->lit_tab[sl] != VAL_UNDEF) {
        if (lit_equal(vm->lit_tab[sl], v)) return vm->lit_tab[sl];
        sl = (sl + 1) & (vm->lit_cap - 1);
    }
    vm->lit_tab[sl] = v;
    vm->lit_n++;
    gc_dirty_root(vm, v);
    return v;
}

static Val parse_lisp(VM *vm, const char *src, size_t len) {
    typedef struct {
        uint8_t is_vec;
        size_t start;
        size_t pfx_start;
    } PFrame;
    PFrame *fstack = xmalloc(64 * sizeof(PFrame));
    size_t ftop = 1, fcap = 64;
    fstack[0] = (PFrame){ 0, 0, 0 };
    Val *items = xmalloc(4096 * sizeof(Val));
    size_t nitems = 0, icap = 4096;
    uint32_t *pfxs = xmalloc(64 * sizeof(uint32_t));
    size_t npfxs = 0, pfx_cap = 64;
    /* Item indices of BARE '.' tokens (a |.| symbol is an ordinary symbol, not the dotted-pair marker). */
    size_t *dots = xmalloc(16 * sizeof(size_t));
    size_t ndots = 0, dots_cap = 16;
    #define PUSH_PFX(sym_u32) do { \
        if (npfxs == pfx_cap) { \
            pfx_cap *= 2u; \
            pfxs = xrealloc(pfxs, pfx_cap * sizeof(uint32_t)); \
        } \
        pfxs[npfxs++] = (sym_u32); \
    } while (0)
    #define ATTACH(v_in) do { \
        Val _v = (v_in); \
        while (npfxs > fstack[ftop - 1].pfx_start) { \
            uint32_t _tag = pfxs[--npfxs]; \
            Val _tail = alloc_pair(vm, _v, VAL_NIL); \
            _v = alloc_pair(vm, make_sym(_tag), _tail); \
        } \
        if (nitems == icap) { \
            icap *= 2u; \
            items = xrealloc(items, icap * sizeof(Val)); \
        } \
        items[nitems++] = _v; \
    } while (0)
    size_t i = 0;
    /* Unix #! shebang line at byte offset 0 only: skip up to and including first '\n' (or EOF). */
    if (len >= 2u && src[0] == '#' && src[1] == '!') {
        i = 2u;
        while (i < len && src[i] != '\n') i++;
        if (i < len) i++;
    }
    while (i < len) {
        char c = src[i];
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
            i++;
        } else if (c == ';') {
            while (i < len && src[i] != '\n') i++;
        } else if (c == '\'') {
            PUSH_PFX(vm->sp_syms.quote);
            i++;
        } else if (c == '`') {
            PUSH_PFX(vm->sp_syms.sym_quasiquote);
            i++;
        } else if (c == ',') {
            if (i + 1 < len && src[i + 1] == '@') {
                PUSH_PFX(vm->sp_syms.sym_unquote_splicing);
                i += 2u;
            } else {
                PUSH_PFX(vm->sp_syms.sym_unquote);
                i++;
            }
        } else if (c == '(' || (c == '#' && i + 1 < len && src[i + 1] == '(')) {
            uint8_t isv = (c == '#') ? 1 : 0;
            i += isv ? 2u : 1u;
            if (ftop == fcap) { fcap *= 2u; fstack = xrealloc(fstack, fcap * sizeof(PFrame)); }
            fstack[ftop++] = (PFrame){ isv, nitems, npfxs };
        } else if (c == ')') {
            i++;
            if (ftop == 1) { free(fstack); free(items); free(pfxs); free(dots); vm_errorf(vm, "Unexpected ')'"); }
            PFrame fr = fstack[--ftop];
            if (npfxs > fr.pfx_start) {
                free(fstack); free(items); free(pfxs); free(dots);
                vm_errorf(vm, "Dangling quote before ')'");
            }
            size_t cnt = nitems - fr.start;
            Val *base = items + fr.start;
            Val res;
            /* Dotted pair iff the penultimate item is a bare, unprefixed '.' that is not the first item
               (native parse-lisp rule). It is one of this frame's last two recorded dots: the last item
               may itself be a bare dot, as in (a . .) -> (a . |.|). Any other bare '.' stays |.|. */
            bool has_dot = false;
            if (cnt >= 3 && is_sym(base[cnt - 2]) && sym_id(base[cnt - 2]) == vm->sp_syms.sym_dot) {
                size_t pen = fr.start + cnt - 2;
                has_dot = (ndots > 0 && dots[ndots - 1] == pen) ||
                          (ndots > 1 && dots[ndots - 1] == pen + 1u && dots[ndots - 2] == pen);
            }
            while (ndots > 0 && dots[ndots - 1] >= fr.start) ndots--;
            if (fr.is_vec) {
                if (has_dot) {
                    free(fstack); free(items); free(pfxs); free(dots);
                    vm_errorf(vm, "Dotted pair syntax not allowed inside vector literal");
                }
                res = make_vec_raw(vm, cnt);
                if (cnt > 0) memcpy(((ObjVec *)as_obj(res))->elems, base, cnt * sizeof(Val));
            } else if (has_dot) {
                res = base[cnt - 1];
                for (size_t k = cnt - 2; k > 0; k--) res = alloc_pair(vm, base[k - 1], res);
            } else {
                res = VAL_NIL;
                for (size_t k = cnt; k > 0; k--) res = alloc_pair(vm, base[k - 1], res);
            }
            nitems = fr.start;
            ATTACH(res);
        } else if (c == '"') {
            i++;
            size_t bcap = 64, blen = 0;
            char sbuf[256];
            char *buf = sbuf;
            bcap = sizeof(sbuf);
            while (i < len && src[i] != '"') {
                char outc;
                if (src[i] == '\\' && i + 1 < len) {
                    char nxt = src[i + 1];
                    if (nxt == 'n') outc = '\n';
                    else if (nxt == 't') outc = '\t';
                    else if (nxt == 'r') outc = '\r';
                    else if (nxt == '"') outc = '"';
                    else if (nxt == '\\') outc = '\\';
                    else outc = nxt;
                    i += 2;
                } else {
                    outc = src[i++];
                }
                if (blen == bcap) {
                    size_t nc = bcap * 2u;
                    char *nb = xmalloc(nc);
                    memcpy(nb, buf, blen);
                    if (buf != sbuf) free(buf);
                    buf = nb; bcap = nc;
                }
                buf[blen++] = outc;
            }
            if (i >= len) {
                if (buf != sbuf) free(buf);
                free(fstack); free(items); free(pfxs); free(dots);
                vm_errorf(vm, "Unterminated string literal");
            }
            i++; /* closing '"' */
            Val sv = make_str_n(vm, buf, blen);
            if (buf != sbuf) free(buf);
            ATTACH(intern_literal(vm, sv));
        } else if (c == '|') {
            /* |...| symbol: string-literal escapes plus \|; everything else raw; case-folded by interning */
            i++;
            size_t blen = 0;
            char sbuf[256];
            char *buf = sbuf;
            size_t bcap = sizeof(sbuf);
            bool closed = false;
            while (i < len) {
                char outc;
                if (src[i] == '|') { closed = true; i++; break; }
                if (src[i] == '\\') {
                    if (i + 1 >= len) { i = len; break; }
                    char nxt = src[i + 1];
                    if (nxt == 'n') outc = '\n';
                    else if (nxt == 't') outc = '\t';
                    else if (nxt == 'r') outc = '\r';
                    else outc = nxt;
                    i += 2;
                } else {
                    outc = src[i++];
                }
                if (blen == bcap) {
                    size_t nc = bcap * 2u;
                    char *nb = xmalloc(nc);
                    memcpy(nb, buf, blen);
                    if (buf != sbuf) free(buf);
                    buf = nb; bcap = nc;
                }
                buf[blen++] = outc;
            }
            if (!closed) {
                if (buf != sbuf) free(buf);
                free(fstack); free(items); free(pfxs); free(dots);
                vm_errorf(vm, "Unterminated |symbol|");
            }
            Val bv = make_sym(intern_sym_n(vm, buf, blen));
            if (buf != sbuf) free(buf);
            ATTACH(bv);
        } else {
            size_t start = i;
            while (i < len) {
                char ch = src[i];
                if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' ||
                    ch == '(' || ch == ')' || ch == ';' || ch == '"' ||
                    ch == '\'' || ch == ',' || ch == '`') break;
                i++;
            }
            size_t alen = i - start;
            const char *atom = src + start;
            Val av;
            if (alen == 3 &&
                (atom[0] == 'n' || atom[0] == 'N') &&
                (atom[1] == 'i' || atom[1] == 'I') &&
                (atom[2] == 'l' || atom[2] == 'L')) {
                av = VAL_NIL;
            } else if (alen == 1 && (atom[0] == 't' || atom[0] == 'T')) {
                av = make_sym(vm->sp_syms.t);
            } else {
                bool is_int = false;
                if (atom[0] >= '0' && atom[0] <= '9') {
                    is_int = true;
                    for (size_t k = 1; k < alen; k++) {
                        if (atom[k] < '0' || atom[k] > '9') { is_int = false; break; }
                    }
                } else if (alen > 1 && atom[0] == '-') {
                    is_int = true;
                    for (size_t k = 1; k < alen; k++) {
                        if (atom[k] < '0' || atom[k] > '9') { is_int = false; break; }
                    }
                }
                if (is_int) {
                    av = intern_literal(vm, parse_int_str(vm, atom, alen, false));
                } else if (is_f64_literal_atom(atom, alen)) {
                    av = parse_f64_literal_val(vm, atom, alen);
                } else {
                    av = make_sym(intern_sym_n(vm, atom, alen));
                    /* only an unprefixed '.' can be the dotted-pair marker ('. ,. `. are quoted symbols) */
                    if (alen == 1 && atom[0] == '.' && npfxs == fstack[ftop - 1].pfx_start) {
                        if (ndots == dots_cap) {
                            dots_cap *= 2u;
                            dots = xrealloc(dots, dots_cap * sizeof(size_t));
                        }
                        dots[ndots++] = nitems;
                    }
                }
            }
            ATTACH(av);
        }
    }
    #undef PUSH_PFX
    #undef ATTACH
    if (ftop != 1 || npfxs != 0) {
        free(fstack); free(items); free(pfxs); free(dots);
        vm_errorf(vm, "Unclosed '(' or '#(' or dangling quote");
    }
    Val forms = VAL_NIL;
    for (size_t k = nitems; k > 0; k--) {
        forms = alloc_pair(vm, items[k - 1], forms);
    }
    free(fstack);
    free(items);
    free(pfxs); free(dots);
    return forms;
}

/* =========================================================================
 * 11. Builtin IDs, Bytecode Definitions & AST -> Bytecode Compiler
 * ========================================================================= */

typedef enum {
    B_CONS = 0, B_CAR, B_CDR, B_CADR, B_CDDR, B_CAAR, B_CDAR, B_LIST,
    B_NULL, B_NOT, B_PAIRP, B_SYMBOLP, B_STRINGP, B_NUMBERP, B_FIXNUMP, B_FUNCTIONP,
    B_EQ, B_EQUAL, B_APPEND, B_REVERSE, B_LENGTH, B_NTH, B_ELT, B_ASSOC, B_MEMBER,
    B_ADD, B_SUB, B_MUL, B_DIV, B_MOD, B_LT, B_GT, B_LE, B_GE, B_NUMEQ,
    B_STR_LEN, B_STR_REF, B_SUBSTRING, B_STR_APPEND, B_STR_DOWNCASE,
    B_CHAR_CODE, B_CHAR_CODE_AT, B_STR_EQ_AT, B_STR_FIND, B_STR_JOIN,
    B_BYTES_BYTE, B_BYTES_U32, B_BYTES_U64, B_BYTES_CONCAT,
    B_STR_TO_SYM, B_SYM_TO_STR, B_STR_TO_NUM, B_NUM_TO_STR,
    B_VEC, B_VEC_REF, B_VEC_SET, B_VEC_LEN, B_VECP, B_VEC_MAKE, B_F64V_MAKE,
    B_I64V_MAKE, B_I64V_FROM_LIST, B_I64V_LEN, B_I64V_REF, B_I64V_SET, B_I64V_SUM, B_I64VP,
    B_F64, B_F64P, B_F64_TO_INT, B_F64_TO_STR,
    B_F64_ADD, B_F64_SUB, B_F64_MUL, B_F64_DIV, B_F64_SQRT, B_F64_LT, B_F64_GT, B_F64_EQ,
    B_F64V_ADD, B_F64V_MUL, B_F64V_SCALE, B_F64V_SUM, B_F64V_AXPY, B_F64V_SET,
    B_F64V_LEN, B_F64V_REF,
    B_MAKE_MAP, B_MAP_GET, B_MAP_PUT, B_MAP_HAS, B_MAP_DEL, B_MAP_LEN, B_MAP_KEYS, B_MAPP, B_MAP,
    B_FX_ADD, B_FX_SUB, B_FX_MUL, B_FX_DIV, B_FX_MOD,
    B_FX_LT, B_FX_GT, B_FX_LE, B_FX_GE, B_FX_EQ,
    B_FXAND, B_FXOR, B_FXXOR, B_FXSHL, B_FXSHR,
    B_FUNCALL, B_APPLY, B_FORCE, B_FUTUREP, B_PMAP, B_PMAP_VEC, B_PFOLD,
    B_READ_FILE, B_MMAP_FILE, B_WRITE_FILE, B_READ_LINE, B_CLI_ARGS,
    B_FORMAT_SEXP, B_FORMAT_PROGRAM, B_PRINT, B_PRINT_ERR, B_XA_TRY, B_XA_JIT_SANDBOX, B_ERROR,
    B_LEN, B_AT, B_PUT, B_STR, B_SYM, B_INT, B_MAP_MERGE, B_MAP_FOLD, B_STAGE0_P,
    B_COUNT
} BuiltinId;

typedef enum {
    OP_NIL = 0,
    OP_T,
    OP_INT,            /* sarg24 -> push fixnum */
    OP_CONST,          /* uarg24 -> push consts[idx] */
    OP_GET_LOCAL,      /* uarg24 -> push vstack[fp + slot] */
    OP_GET_UPVAL,      /* uarg24 -> push clo->upvals[idx] */
    OP_GET_GLOBAL,     /* uarg24 -> push globals[sym_id] (error if undef) */
    OP_HAS_GLOBAL,     /* uarg24 -> push (globals[sym_id] != UNDEF ? T : NIL) */
    OP_DEF_GLOBAL,     /* uarg24 -> pop v, globals[sym_id] = v, push sym */
    OP_POP,            /* pop 1 */
    OP_SLIDE,          /* uarg24 n -> keep top, drop n slots below it */
    OP_DUP,            /* dup top */
    OP_UNWRAP_MV,      /* unwrap OBJ_MV on top of stack */
    OP_VALUES,         /* uarg24 n -> pop n, push MV / val / NIL */
    OP_MV_UNPACK,      /* uarg24 n -> pop producer, push n slots */
    OP_JMP,            /* uarg24 target_pc */
    OP_JMP_FALSE,      /* uarg24 target_pc (pops + unwraps MV) */
    OP_JMP_TRUE_KEEP,  /* uarg24 target_pc (peeks + unwraps MV; pops if false) */
    OP_JMP_FALSE_KEEP, /* uarg24 target_pc (peeks + unwraps MV; pops if true) */
    OP_JMP_TABLE,      /* uarg24 jt_idx (pops key + unwraps MV) */
    OP_CASE_MATCH,     /* uarg24 const_idx -> peek key; push T if matches else NIL */
    OP_CLOSURE,        /* uarg24 subproto_idx -> push ObjClo */
    OP_FUTURE,         /* uarg24 subproto_idx -> push ObjFuture wrapping 0-arg clo */
    OP_CALL,           /* uarg24 argc -> call fn at sp-argc-1 (single-value return) */
    OP_CALL_MV,        /* uarg24 argc -> call fn at sp-argc-1 (preserve multi-values) */
    OP_TAILCALL,       /* uarg24 argc -> tail-call fn at sp-argc-1 */
    OP_RET,            /* return top of stack */
    OP_CATCH_PUSH,     /* uarg24 end_pc */
    OP_CATCH_POP,      /* pop catch frame */
    OP_RETURN_VAL,     /* pop val and unwind to catch */
    OP_RAISE_ERR,      /* uarg24 const_str_idx -> raise LispError at runtime */
    OP_QQ_CONS,        /* pop cdr, pop car -> push Pair(car, cdr) */
    OP_QQ_REV_CONS,    /* pop elem, pop acc -> push Pair(elem, acc) */
    OP_QQ_REV_SPLICE,  /* pop proper-list, pop acc -> push elems onto acc in reverse */
    OP_QQ_REV_APPEND,  /* pop tail, pop rev-acc -> reverse rev-acc onto tail */
    OP_QQ_REV_TO_VEC,  /* pop rev-acc -> push ObjVec in original order */
    OP_MAKE_MG_SYM,    /* uarg24 pfx_const_idx -> pop mid, push sym("__mg_" mid "_" pfx) */
    /* Fast super-instructions (uarg24 = sym_id for fallback if builtin redefined) */
    OP_FAST_CAR, OP_FAST_CDR, OP_FAST_CADR, OP_FAST_NULL, OP_FAST_PAIRP,
    OP_FAST_SYMBOLP, OP_FAST_STRINGP, OP_FAST_VECP, OP_FAST_NUMBERP, OP_FAST_F64P,
    OP_FAST_LEN, OP_FAST_STR, OP_FAST_VEC_LEN,
    OP_FAST_CONS, OP_FAST_EQ, OP_FAST_EQUAL, OP_FAST_NTH,
    OP_FAST_FX_ADD, OP_FAST_FX_SUB, OP_FAST_FX_EQ, OP_FAST_FX_LT, OP_FAST_FX_GT,
    OP_FAST_FX_LE, OP_FAST_FX_GE, OP_FAST_FXAND, OP_FAST_FXOR, OP_FAST_FXSHL,
    OP_FAST_ADD2, OP_FAST_SUB2, OP_FAST_AT, OP_FAST_VEC_REF, OP_FAST_I64V_REF,
    OP_FAST_CHAR_CODE_AT, OP_FAST_MAP_GET, OP_FAST_MAP_HAS,
    OP_SHIFT_BIGLIT,   /* uarg24 sym_id: (fxshl|fxshr x <bigint literal>); masks the literal while the global is the builtin */
    /* Peephole-fused super-instructions */
    OP_GLOBAL_LOCAL, OP_GLOBAL_LOCAL_CAR, OP_GLOBAL_LOCAL_CDR,
    OP_GET_LOCAL2, OP_LOCAL_INT, OP_LOCAL_CONST, OP_LOCAL_JF,
    OP_LOCAL_CAR, OP_LOCAL_CDR, OP_LOCAL_PAIRP, OP_LOCAL_NULL,
    OP_LOCAL_VEC_REF, OP_LOCAL_CONST_EQ, OP_LOCAL_CONST_EQUAL, OP_LOCAL_INT_FX_EQ,
    OP_CONST_EQ, OP_INT_FX_EQ
} OpCode;

static inline uint32_t enc_u(OpCode op, uint32_t arg) {
    if (arg > 0xFFFFFFu) {
        fprintf(stderr, "stage0_vm: bytecode operand overflow (%u)\n", arg);
        exit(1);
    }
    return ((uint32_t)op) | (arg << 8);
}
static inline uint32_t enc_s(OpCode op, int32_t arg) { return ((uint32_t)op) | (((uint32_t)arg) << 8); }
static inline OpCode dec_op(uint32_t ins)   { return (OpCode)(ins & 0xFFu); }
static inline uint32_t dec_u(uint32_t ins)  { return ins >> 8; }
static inline int32_t dec_s(uint32_t ins)   {
    uint32_t u = ins;
    if (u & 0x80000000u) return (int32_t)(~((~u) >> 8));
    return (int32_t)(u >> 8);
}

/* name/name_len may contain NUL bytes (|a\x00b| symbols): the bytes are copied by length. */
static Proto *new_proto(VM *vm, const char *name, size_t name_len, uint16_t arity) {
    Proto *pr = xcalloc(1, sizeof(Proto));
    if (name) {
        pr->name = xmalloc(name_len + 1u);
        memcpy(pr->name, name, name_len);
        pr->name[name_len] = '\0';
        pr->name_len = name_len;
    }
    pr->arity = arity;
    if (vm->nprotos == vm->proto_cap) {
        vm->proto_cap = vm->proto_cap ? vm->proto_cap * 2u : 256u;
        vm->protos = xrealloc(vm->protos, vm->proto_cap * sizeof(Proto *));
    }
    vm->protos[vm->nprotos++] = pr;
    return pr;
}

static uint32_t proto_emit(Proto *pr, uint32_t ins) {
    if (pr->code_len == pr->code_cap) {
        pr->code_cap = pr->code_cap ? pr->code_cap * 2u : 64u;
        pr->code = xrealloc(pr->code, pr->code_cap * sizeof(uint32_t));
    }
    uint32_t pc = pr->code_len++;
    pr->code[pc] = ins;
    return pc;
}

static uint32_t proto_add_const(VM *vm, Proto *pr, Val v) {
    if (pr->nconsts == pr->const_cap) {
        pr->const_cap = pr->const_cap ? pr->const_cap * 2u : 16u;
        pr->consts = xrealloc(pr->consts, pr->const_cap * sizeof(Val));
    }
    uint32_t idx = pr->nconsts++;
    pr->consts[idx] = v;
    gc_dirty_root(vm, v);
    return idx;
}

static uint32_t proto_add_subproto(Proto *pr, Proto *sub) {
    if (pr->nsubprotos == pr->subproto_cap) {
        pr->subproto_cap = pr->subproto_cap ? pr->subproto_cap * 2u : 8u;
        pr->subprotos = xrealloc(pr->subprotos, pr->subproto_cap * sizeof(Proto *));
    }
    uint32_t idx = pr->nsubprotos++;
    pr->subprotos[idx] = sub;
    return idx;
}

static uint32_t proto_add_jtable(Proto *pr, JumpTable jt) {
    if (pr->njtables == pr->jtable_cap) {
        pr->jtable_cap = pr->jtable_cap ? pr->jtable_cap * 2u : 4u;
        pr->jtables = xrealloc(pr->jtables, pr->jtable_cap * sizeof(JumpTable));
    }
    uint32_t idx = pr->njtables++;
    pr->jtables[idx] = jt;
    return idx;
}

typedef struct {
    uint32_t sym;
    uint16_t slot;
} LocalBind;

typedef struct Compiler {
    VM *vm;
    struct Compiler *parent;
    Proto *proto;
    LocalBind *locals;
    uint32_t nlocals;
    uint32_t local_cap;
    uint32_t stack_depth;
    CompCleanup locals_cc;
} Compiler;

static void comp_init(Compiler *c, VM *vm, Compiler *parent, Proto *pr) {
    c->vm = vm;
    c->parent = parent;
    c->proto = pr;
    c->locals = NULL;
    c->nlocals = 0;
    c->local_cap = 0;
    c->stack_depth = 0;
    vm_cleanup_push(vm, &c->locals_cc, NULL);
}

static void s0_peephole(const VM *vm, Proto *pr) {
    uint32_t n = pr->code_len;
    if (n < 2u) return;
    const SpecialSyms *ss = &vm->sp_syms;
    uint8_t *is_tgt = xcalloc((size_t)n + 1u, 1);
    uint32_t *o2n = xmalloc(((size_t)n + 1u) * sizeof(uint32_t));
    uint32_t *nc = xmalloc((size_t)n * sizeof(uint32_t));
    for (uint32_t i = 0; i < n; i++) {
        OpCode op = dec_op(pr->code[i]);
        if (op == OP_JMP || op == OP_JMP_FALSE || op == OP_JMP_TRUE_KEEP || op == OP_JMP_FALSE_KEEP || op == OP_CATCH_PUSH) {
            uint32_t t = dec_u(pr->code[i]); if (t <= n) is_tgt[t] = 1;
        }
    }
    for (uint32_t j = 0; j < pr->njtables; j++) {
        JumpTable *jt = &pr->jtables[j];
        if (jt->default_pc <= n) is_tgt[jt->default_pc] = 1;
        for (uint32_t k = 0; k < jt->span; k++) if (jt->targets[k] <= n) is_tgt[jt->targets[k]] = 1;
    }
    uint32_t out = 0;
    for (uint32_t i = 0; i < n; ) {
        o2n[i] = out;
        uint32_t ins0 = pr->code[i]; OpCode op0 = dec_op(ins0);
        if (i + 1u < n && !is_tgt[i + 1u]) {
            uint32_t ins1 = pr->code[i + 1u]; OpCode op1 = dec_op(ins1);
            if (op0 == OP_GET_LOCAL) {
                uint32_t loc = dec_u(ins0);
                if (i + 2u < n && !is_tgt[i + 2u]) {
                    uint32_t ins2 = pr->code[i + 2u]; OpCode op2 = dec_op(ins2);
                    if (op1 == OP_INT && op2 == OP_FAST_VEC_REF) {
                        int32_t idx = dec_s(ins1); uint32_t raw2 = dec_u(ins2);
                        if (loc <= 0xfffu && idx >= 0 && idx <= 0xfff && (raw2 & 0x800000u) == 0 && raw2 == ss->sym_vec_ref) {
                            o2n[i + 1u] = o2n[i + 2u] = out; nc[out++] = enc_u(OP_LOCAL_VEC_REF, loc | ((uint32_t)idx << 12)); i += 3u; continue;
                        }
                    } else if (op1 == OP_CONST && (op2 == OP_FAST_EQ || op2 == OP_FAST_EQUAL) && loc <= 0xffu && dec_u(ins1) <= 0xffffu) {
                        uint32_t raw2 = dec_u(ins2), want = (op2 == OP_FAST_EQ) ? ss->sym_eq : ss->sym_equal;
                        if ((raw2 & 0x800000u) == 0 && raw2 == want) {
                            o2n[i + 1u] = o2n[i + 2u] = out;
                            nc[out++] = enc_u(op2 == OP_FAST_EQ ? OP_LOCAL_CONST_EQ : OP_LOCAL_CONST_EQUAL, loc | (dec_u(ins1) << 8));
                            i += 3u; continue;
                        }
                    } else if (op1 == OP_INT && op2 == OP_FAST_FX_EQ && loc <= 0xffu && dec_s(ins1) >= -32768 && dec_s(ins1) <= 32767) {
                        uint32_t raw2 = dec_u(ins2);
                        if ((raw2 & 0x800000u) == 0 && raw2 == ss->sym_fx_eq) {
                            o2n[i + 1u] = o2n[i + 2u] = out;
                            nc[out++] = enc_u(OP_LOCAL_INT_FX_EQ, loc | ((uint32_t)(uint16_t)(int16_t)dec_s(ins1) << 8));
                            i += 3u; continue;
                        }
                    }
                }
                if (op1 == OP_JMP_FALSE && loc <= 0xffu && dec_u(ins1) <= 0xffffu) {
                    o2n[i + 1u] = out; nc[out++] = enc_u(OP_LOCAL_JF, loc | (dec_u(ins1) << 8)); i += 2u; continue;
                }
                if ((op1 == OP_FAST_CAR || op1 == OP_FAST_CDR || op1 == OP_FAST_PAIRP || op1 == OP_FAST_NULL) &&
                    loc <= 0xffu && (dec_u(ins1) & 0x800000u) == 0 && dec_u(ins1) <= 0xffffu) {
                    OpCode fop = (op1 == OP_FAST_CAR) ? OP_LOCAL_CAR : (op1 == OP_FAST_CDR) ? OP_LOCAL_CDR :
                                 (op1 == OP_FAST_PAIRP) ? OP_LOCAL_PAIRP : OP_LOCAL_NULL;
                    o2n[i + 1u] = out; nc[out++] = enc_u(fop, loc | (dec_u(ins1) << 8)); i += 2u; continue;
                }
                if (op1 == OP_GET_LOCAL && loc <= 0xfffu && dec_u(ins1) <= 0xfffu) {
                    o2n[i + 1u] = out; nc[out++] = enc_u(OP_GET_LOCAL2, loc | (dec_u(ins1) << 12)); i += 2u; continue;
                }
                if (op1 == OP_INT && loc <= 0xffu && dec_s(ins1) >= -32768 && dec_s(ins1) <= 32767) {
                    o2n[i + 1u] = out; nc[out++] = enc_u(OP_LOCAL_INT, loc | ((uint32_t)(uint16_t)(int16_t)dec_s(ins1) << 8)); i += 2u; continue;
                }
                if (op1 == OP_CONST && loc <= 0xffu && dec_u(ins1) <= 0xffffu) {
                    o2n[i + 1u] = out; nc[out++] = enc_u(OP_LOCAL_CONST, loc | (dec_u(ins1) << 8)); i += 2u; continue;
                }
            } else if (op0 == OP_GET_GLOBAL && op1 == OP_GET_LOCAL && dec_u(ins0) <= 0xffffu && dec_u(ins1) <= 0xffu) {
                if (i + 2u < n && !is_tgt[i + 2u]) {
                    uint32_t ins2 = pr->code[i + 2u]; OpCode op2 = dec_op(ins2); uint32_t raw2 = dec_u(ins2);
                    if ((op2 == OP_FAST_CAR || op2 == OP_FAST_CDR) && (raw2 & 0x800000u) == 0 &&
                        raw2 == (op2 == OP_FAST_CAR ? ss->sym_car : ss->sym_cdr)) {
                        o2n[i + 1u] = o2n[i + 2u] = out;
                        nc[out++] = enc_u(op2 == OP_FAST_CAR ? OP_GLOBAL_LOCAL_CAR : OP_GLOBAL_LOCAL_CDR, dec_u(ins0) | (dec_u(ins1) << 16));
                        i += 3u; continue;
                    }
                }
                o2n[i + 1u] = out; nc[out++] = enc_u(OP_GLOBAL_LOCAL, dec_u(ins0) | (dec_u(ins1) << 16)); i += 2u; continue;
            } else if (op0 == OP_CONST && op1 == OP_FAST_EQ && (dec_u(ins1) & 0x800000u) == 0 && dec_u(ins1) == ss->sym_eq) {
                o2n[i + 1u] = out; nc[out++] = enc_u(OP_CONST_EQ, dec_u(ins0)); i += 2u; continue;
            } else if (op0 == OP_INT && op1 == OP_FAST_FX_EQ && (dec_u(ins1) & 0x800000u) == 0 && dec_u(ins1) == ss->sym_fx_eq) {
                o2n[i + 1u] = out; nc[out++] = enc_s(OP_INT_FX_EQ, dec_s(ins0)); i += 2u; continue;
            }
        }
        nc[out++] = ins0; i++;
    }
    o2n[n] = out;
    for (uint32_t i = 0; i < out; i++) {
        OpCode op = dec_op(nc[i]);
        if (op == OP_JMP || op == OP_JMP_FALSE || op == OP_JMP_TRUE_KEEP || op == OP_JMP_FALSE_KEEP || op == OP_CATCH_PUSH) {
            nc[i] = enc_u(op, o2n[dec_u(nc[i])]);
        } else if (op == OP_LOCAL_JF) {
            uint32_t u = dec_u(nc[i]); nc[i] = enc_u(op, (u & 0xffu) | (o2n[u >> 8] << 8));
        }
    }
    for (uint32_t j = 0; j < pr->njtables; j++) {
        JumpTable *jt = &pr->jtables[j];
        jt->default_pc = o2n[jt->default_pc];
        for (uint32_t k = 0; k < jt->span; k++) jt->targets[k] = o2n[jt->targets[k]];
    }
    free(pr->code); pr->code = nc; pr->code_len = out; pr->code_cap = n;
    free(is_tgt); free(o2n);
}

static void comp_free(Compiler *c) {
    s0_peephole(c->vm, c->proto);
    vm_cleanup_pop(c->vm, &c->locals_cc);
    free(c->locals);
    c->locals = NULL;
}

static void comp_push_local(Compiler *c, uint32_t sym, uint16_t slot) {
    if (c->nlocals == c->local_cap) {
        c->local_cap = c->local_cap ? c->local_cap * 2u : 32u;
        c->locals = xrealloc(c->locals, c->local_cap * sizeof(LocalBind));
        c->locals_cc.ptr = c->locals;
    }
    c->locals[c->nlocals++] = (LocalBind){ sym, slot };
}

static inline void comp_bump_depth(Compiler *c, uint32_t d) {
    c->stack_depth = d;
    if (d > c->proto->max_stack) {
        if (d > 65535u) vm_errorf(c->vm, "Function stack frame too deep (>65535 slots)");
        c->proto->max_stack = (uint16_t)d;
    }
}

static int comp_resolve_local(Compiler *c, uint32_t sym) {
    for (uint32_t i = c->nlocals; i > 0; i--) {
        if (c->locals[i - 1].sym == sym) return (int)c->locals[i - 1].slot;
    }
    return -1;
}

static uint32_t proto_add_upval(VM *vm, Proto *pr, uint8_t is_local, uint32_t index) {
    for (uint32_t i = 0; i < pr->nupvals; i++) {
        if (pr->upvals[i].is_local == is_local && pr->upvals[i].index == index) return i;
    }
    /* OP_GET_UPVAL carries a 24-bit operand */
    if (pr->nupvals >= 0xFFFFFFu) vm_errorf(vm, "Too many captured variables in one function");
    if (pr->nupvals == pr->upval_cap) {
        pr->upval_cap = pr->upval_cap ? pr->upval_cap * 2u : 8u;
        pr->upvals = xrealloc(pr->upvals, pr->upval_cap * sizeof(UpvalDesc));
    }
    uint32_t idx = pr->nupvals++;
    pr->upvals[idx] = (UpvalDesc){ is_local, index };
    return idx;
}

static int comp_resolve_upval(Compiler *c, uint32_t sym) {
    if (!c->parent) return -1;
    int loc = comp_resolve_local(c->parent, sym);
    if (loc >= 0) return (int)proto_add_upval(c->vm, c->proto, 1, (uint32_t)loc);
    int up = comp_resolve_upval(c->parent, sym);
    if (up >= 0) return (int)proto_add_upval(c->vm, c->proto, 0, (uint32_t)up);
    return -1;
}

/* Read-only lexical lookup (local or enclosing closure) without mutating upvalue tables. */
static bool comp_has_lex_binding(const Compiler *c, uint32_t sym) {
    for (const Compiler *cur = c; cur != NULL; cur = cur->parent) {
        for (uint32_t i = cur->nlocals; i > 0; i--) {
            if (cur->locals[i - 1].sym == sym) return true;
        }
    }
    return false;
}

static void compile_emit_errf(Compiler *c, bool tail, const char *fmt, ...) __attribute__((format(printf, 3, 4)));
static void compile_emit_errf(Compiler *c, bool tail, const char *fmt, ...) {
    char msg[512];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(msg, sizeof(msg), fmt, ap);
    va_end(ap);
    uint32_t idx = proto_add_const(c->vm, c->proto, make_str(c->vm, msg));
    proto_emit(c->proto, enc_u(OP_RAISE_ERR, idx));
    if (!tail) comp_bump_depth(c, c->stack_depth + 1);
}

static bool extract_bind_sym_opt(VM *vm, Val lhs, uint32_t *out_sym) {
    uint32_t rest_id = vm->sp_syms.sym_rest;
    if (is_sym(lhs)) {
        uint32_t sid = sym_id(lhs);
        if (sid == rest_id) return false;
        *out_sym = sid;
        return true;
    }
    if (is_pair(lhs)) {
        Pair *p = as_pair(lhs);
        if (is_sym(p->car) && is_pair(p->cdr) && is_nil(as_pair(p->cdr)->cdr)) {
            uint32_t sid = sym_id(p->car);
            if (sid == rest_id) return false;
            *out_sym = sid;
            return true;
        }
    }
    return false;
}

static uint32_t extract_bind_sym(VM *vm, Val lhs, const char *form_name) {
    uint32_t sid = 0;
    if (extract_bind_sym_opt(vm, lhs, &sid)) return sid;
    Val s = format_sexp_val(vm, lhs);
    vm_errorf(vm, "Invalid %s binding: %s", form_name, ((ObjStr *)as_obj(s))->data);
}

static uint32_t extract_param_sym(VM *vm, Val p, const char *form_name) {
    if (is_sym(p)) {
        uint32_t sid = sym_id(p);
        if (sid == vm->sp_syms.sym_rest) vm_errorf(vm, "Invalid parameter name &rest in %s", form_name);
        return sid;
    }
    if (is_pair(p) && is_sym(as_pair(p)->car) && is_pair(as_pair(p)->cdr)) {
        Val tl2 = as_pair(as_pair(p)->cdr)->cdr;
        if (is_nil(tl2) || (is_pair(tl2) && is_nil(as_pair(tl2)->cdr))) {
            uint32_t sid = sym_id(as_pair(p)->car);
            if (sid == vm->sp_syms.sym_rest) vm_errorf(vm, "Invalid parameter name &rest in %s", form_name);
            return sid;
        }
    }
    vm_errorf(vm, "%s parameter must be symbol or (name Type [pred])", form_name);
}

static bool s0_type_is_unique(VM *vm, Val typ) {
    if (is_sym(typ)) return vm->syms[sym_id(typ)].name[0] == '!';
    if (is_obj_kind(typ, OBJ_STR)) { ObjStr *s = (ObjStr *)as_obj(typ); return s->len > 0 && s->data[0] == '!'; }
    if (is_pair(typ)) {
        Val hd = as_pair(typ)->car;
        if (is_sym(hd)) return vm->syms[sym_id(hd)].name[0] == '!';
        if (is_obj_kind(hd, OBJ_STR)) { ObjStr *s = (ObjStr *)as_obj(hd); return s->len > 0 && s->data[0] == '!'; }
    }
    return false;
}

static uint32_t s0_extract_lambda_or_bind_sym(VM *vm, Val spec, const char *err_msg) {
    if (is_sym(spec)) {
        uint32_t sid = sym_id(spec);
        if (sid == vm->sp_syms.sym_rest) vm_errorf(vm, "Invalid parameter name &rest");
        return sid;
    }
    if (is_pair(spec) && is_sym(as_pair(spec)->car) &&
        is_pair(as_pair(spec)->cdr) && is_nil(as_pair(as_pair(spec)->cdr)->cdr)) {
        uint32_t sid = sym_id(as_pair(spec)->car);
        if (sid == vm->sp_syms.sym_rest) vm_errorf(vm, "Invalid parameter name &rest");
        Val typ = as_pair(as_pair(spec)->cdr)->car;
        if (s0_type_is_unique(vm, typ)) {
            vm_errorf(vm, "Type error: uniqueness annotation ! is not supported in lambda/bind");
        }
        return sid;
    }
    vm_errorf(vm, "%s", err_msg);
}

static int compare_param_ids(const void *pa, const void *pb) {
    uint32_t a = *(const uint32_t *)pa, b = *(const uint32_t *)pb;
    return (a > b) - (a < b);
}

/* Small signatures stay on the stack; sort a copy of wide signatures so
   duplicate validation is bounded without changing the argument order. */
static void s0_check_param_duplicates(VM *vm, const uint32_t *params, uint32_t np,
                                      const char *form_name) {
    if (np <= 64u) {
        for (uint32_t i = 1; i < np; i++) {
            for (uint32_t j = 0; j < i; j++) {
                if (params[i] == params[j]) {
                    vm_errorf(vm, "Duplicate parameter %s in %s", vm->syms[params[i]].name, form_name);
                }
            }
        }
        return;
    }
    size_t bytes = (size_t)np * sizeof(*params);
    uint32_t *sorted = xmalloc(bytes);
    memcpy(sorted, params, bytes);
    qsort(sorted, np, sizeof(*sorted), compare_param_ids);
    for (uint32_t i = 1; i < np; i++) {
        if (sorted[i] == sorted[i - 1]) {
            uint32_t sid = sorted[i];
            free(sorted);
            vm_errorf(vm, "Duplicate parameter %s in %s", vm->syms[sid].name, form_name);
        }
    }
    free(sorted);
}

/* The marker is never bound. The final parameter owns a single frame slot,
   populated with the list of trailing arguments by both VM call paths. */
static uint32_t *s0_parse_fn_params(VM *vm, Val plist, const char *form_name, bool is_lambda,
                                    uint32_t *pbuf, uint32_t pbuf_cap, CompCleanup *cc_par,
                                    uint32_t *out_np, bool *out_rest) {
    SpecialSyms *ss = &vm->sp_syms;
    uint32_t *params = pbuf;
    uint32_t np = 0, pcap = pbuf_cap;
    Val pc = plist;
    bool has_rest = false;
    while (is_pair(pc)) {
        /* Reject before growing the parameter buffer or running duplicate checks. */
        if (np == UINT16_MAX) vm_errorf(vm, "Too many parameters in %s (>65535)", form_name);
        Val pe = as_pair(pc)->car;
        uint32_t psid;
        if (is_sym(pe) && sym_id(pe) == ss->sym_rest) {
            Val rrem = as_pair(pc)->cdr;
            if (is_nil(rrem)) vm_errorf(vm, "Malformed &rest in %s: missing rest parameter", form_name);
            if (!is_pair(rrem)) vm_errorf(vm, "Malformed %s params", form_name);
            Val rspec = as_pair(rrem)->car;
            if (is_sym(rspec) && sym_id(rspec) == ss->sym_rest) vm_errorf(vm, "Duplicate &rest in %s", form_name);
            if (is_lambda) {
                psid = s0_extract_lambda_or_bind_sym(vm, rspec, "Malformed lambda params");
            } else {
                psid = extract_param_sym(vm, rspec, form_name);
            }
            Val after = as_pair(rrem)->cdr;
            if (!is_nil(after)) {
                Val ac = after;
                while (is_pair(ac)) {
                    Val ae = as_pair(ac)->car;
                    if (is_sym(ae) && sym_id(ae) == ss->sym_rest) vm_errorf(vm, "Duplicate &rest in %s", form_name);
                    ac = as_pair(ac)->cdr;
                }
                if (is_pair(after)) vm_errorf(vm, "Parameters are not allowed after &rest in %s", form_name);
                vm_errorf(vm, "Malformed %s params", form_name);
            }
            if (is_pair(rspec)) {
                Val annotation = as_pair(rspec)->cdr;
                if (!is_nil(as_pair(annotation)->cdr)) {
                    vm_errorf(vm, "Invalid &rest parameter specification in %s", form_name);
                }
                if (s0_type_is_unique(vm, as_pair(annotation)->car)) {
                    vm_errorf(vm, "Type error: &rest parameter cannot be unique");
                }
            }
            has_rest = true;
            pc = VAL_NIL;
        } else {
            if (is_lambda) {
                psid = s0_extract_lambda_or_bind_sym(vm, pe, "Malformed lambda params");
            } else {
                psid = extract_param_sym(vm, pe, form_name);
            }
            pc = as_pair(pc)->cdr;
        }
        if (np == pcap) {
            size_t nc = (size_t)pcap * 2u;
            uint32_t *np2 = xmalloc(nc * sizeof(uint32_t));
            memcpy(np2, params, np * sizeof(uint32_t));
            if (params != pbuf) free(params);
            params = np2;
            pcap = (uint32_t)nc;
            cc_par->ptr = params;
        }
        params[np++] = psid;
    }
    if (!is_nil(pc)) vm_errorf(vm, "Malformed %s params", form_name);
    s0_check_param_duplicates(vm, params, np, form_name);
    *out_np = np;
    *out_rest = has_rest;
    return params;
}

static bool s0_is_cap_name(const char *s, size_t n) {
    static const char *const caps[] = {
        "io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi", "trace"
    };
    for (size_t i = 0; i < sizeof(caps) / sizeof(caps[0]); i++) {
        if (n == strlen(caps[i]) && memcmp(s, caps[i], n) == 0) return true;
    }
    return false;
}

static bool s0_is_fbip_base(const char *s, size_t n) {
    static const char *const bases[] = {
        "strbuf", "vec", "map", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec"
    };
    for (size_t i = 0; i < sizeof(bases) / sizeof(bases[0]); i++) {
        if (n == strlen(bases[i]) && memcmp(s, bases[i], n) == 0) return true;
    }
    return false;
}

static bool s0_is_valid_eff_param_name(const SymEntry *se) {
    if (se->len < 2 || se->name[0] != '!') return false;
    if (memchr(se->name, '/', se->len) != NULL) return false;
    const char *suf = se->name + 1;
    size_t suf_len = se->len - 1;
    if ((suf_len == 4 && memcmp(suf, "pure", 4) == 0) ||
        (suf_len == 6 && memcmp(suf, "unique", 6) == 0) ||
        s0_is_cap_name(suf, suf_len) ||
        s0_is_fbip_base(suf, suf_len)) {
        return false;
    }
    return true;
}

/* True for a `!`-prefixed effect token symbol (capability, `!pure`, or effect variable), excluding FBIP bases and
   the `!unique` annotation. */
static bool s0_is_eff_tok_sym(VM *vm, Val x) {
    if (!is_sym(x) || is_nil(x)) return false;
    const SymEntry *se = &vm->syms[sym_id(x)];
    return se->len >= 2 && se->name[0] == '!' && !s0_is_fbip_base(se->name + 1, se->len - 1) &&
           !(se->len == 7 && memcmp(se->name, "!unique", 7) == 0);
}

static bool s0_proper_list_p(Val xs);

/* True when an impl header item is a trailing effect argument (`!cap`, `!pure`, `!e`, or a list headed by one). */
static bool s0_is_impl_eff_arg(VM *vm, Val x) {
    if (s0_is_eff_tok_sym(vm, x)) return true;
    if (is_pair(x) && s0_is_eff_tok_sym(vm, as_pair(x)->car)) {
        if (!s0_proper_list_p(x)) vm_errorf(vm, "Malformed impl effect argument");
        for (Val cur = as_pair(x)->cdr; is_pair(cur); cur = as_pair(cur)->cdr) {
            if (!s0_is_eff_tok_sym(vm, as_pair(cur)->car)) vm_errorf(vm, "Malformed impl effect argument");
        }
        return true;
    }
    return false;
}

static bool s0_is_eff_clause(VM *vm, Val c0) {
    if (is_sym(c0)) { const SymEntry *se = &vm->syms[sym_id(c0)]; return se->len > 0 && se->name[0] == '!'; }
    if (!is_pair(c0)) return false;
    Val cur = c0;
    while (is_pair(cur)) {
        Val el = as_pair(cur)->car;
        if (!is_sym(el)) return false;
        const SymEntry *se = &vm->syms[sym_id(el)];
        if (se->len == 0 || se->name[0] != '!') return false;
        cur = as_pair(cur)->cdr;
    }
    return is_nil(cur);
}

/* Extract the bare type-parameter symbol of a header entry: the entry itself for a plain parameter, and `a` for a
   Wave-T9C constrained pair `(a Ord ...)`, whose tail names the traits the parameter has to implement. */
static Val s0_hdr_tp_bare(Val elem) {
    return (is_pair(elem) && is_sym(as_pair(elem)->car)) ? as_pair(elem)->car : elem;
}

/* Validate the trait-constraint tail of a constrained generic parameter `(a Ord Show)`: at least one constraint,
   each a plain non-reserved, non-effect, unqualified symbol naming a trait. */
static bool s0_proper_list_p(Val xs);

static void s0_validate_tp_constraints(VM *vm, Val cs, const char *ctx, const char *pname) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(cs)) vm_errorf(vm, "Type parameter %s in %s requires at least one trait constraint", pname, ctx);
    while (is_pair(cs)) {
        Val cn = as_pair(cs)->car;
        if (!is_sym(cn) || is_nil(cn) || sym_id(cn) == ss->t) {
            vm_errorf(vm, "Invalid trait constraint on %s in %s", pname, ctx);
        }
        const SymEntry *cse = &vm->syms[sym_id(cn)];
        if (cse->len == 0 || cse->name[0] == '!' || memchr(cse->name, '/', cse->len) != NULL) {
            vm_errorf(vm, "Invalid trait constraint %s in %s", cse->name, ctx);
        }
        cs = as_pair(cs)->cdr;
    }
    if (!is_nil(cs)) vm_errorf(vm, "Malformed trait constraint list in %s", ctx);
}

/* True for a keyword symbol `:name` (at least one byte after the colon). */
static bool s0_kw_sym_p(VM *vm, Val x) {
    if (!is_sym(x) || is_nil(x)) return false;
    const SymEntry *se = &vm->syms[sym_id(x)];
    return se->len > 1 && se->name[0] == ':';
}

/* True for the Wave-T15 `:where` keyword that starts a generic header's constraint tail. */
static bool s0_where_sym_p(VM *vm, Val x) {
    if (!is_sym(x) || is_nil(x)) return false;
    const SymEntry *se = &vm->syms[sym_id(x)];
    return se->len == 6 && memcmp(se->name, ":where", 6) == 0;
}

/* Validate the Wave-T15 `:where` constraint tail of a generic header: at least one constraint, each a proper
   list `(Trait T ...)` headed by a plain symbol or an equality constraint `(= (Assoc T ...) T)`. Stage-0 checks
   the shape only; the trait passes of the compiler resolve the constraints. */
static void s0_validate_where_tail(VM *vm, Val cs, const char *ctx) {
    if (!is_pair(cs)) vm_errorf(vm, "Type error: :where needs at least one constraint");
    while (is_pair(cs)) {
        Val c = as_pair(cs)->car;
        if (!is_pair(c) || !s0_proper_list_p(c) || !is_sym(as_pair(c)->car) || is_nil(as_pair(c)->car) ||
            !is_pair(as_pair(c)->cdr) || s0_kw_sym_p(vm, as_pair(c)->car)) {
            vm_errorf(vm, "Malformed :where constraint in %s", ctx);
        }
        cs = as_pair(cs)->cdr;
    }
    if (!is_nil(cs)) vm_errorf(vm, "Malformed :where constraint list in %s", ctx);
}

/* A trait header or supertrait application takes plain parameters only: `:where` and other keywords belong to
   definition headers (Wave-T15). */
static void s0_reject_kw_tparams(VM *vm, Val tps, const char *ctx) {
    for (Val t = tps; is_pair(t); t = as_pair(t)->cdr) {
        if (s0_kw_sym_p(vm, as_pair(t)->car)) {
            vm_errorf(vm, "Type error: keyword %s is not a type parameter of a %s", vm->syms[sym_id(as_pair(t)->car)].name, ctx);
        }
    }
}

static void s0_validate_tparams(VM *vm, Val tp_start, const char *ctx, bool allow_eff) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(tp_start)) vm_errorf(vm, "%s generic header requires at least one type parameter", ctx);
    Val tp = tp_start;
    while (is_pair(tp)) {
        Val raw = as_pair(tp)->car;
        if (s0_where_sym_p(vm, raw)) {
            /* Wave-T15: `:where` ends the parameter list; every element after it is a constraint. */
            s0_validate_where_tail(vm, as_pair(tp)->cdr, ctx);
            return;
        }
        if (s0_kw_sym_p(vm, raw)) {
            vm_errorf(vm, "Type error: keyword %s is not a type parameter", vm->syms[sym_id(raw)].name);
        }
        Val elem = s0_hdr_tp_bare(raw);
        if (!is_sym(elem) || sym_id(elem) == ss->t) {
            vm_errorf(vm, "%s type parameter must be non-reserved symbol", ctx);
        }
        uint32_t tid = sym_id(elem);
        const SymEntry *tse = &vm->syms[tid];
        const char *tname = tse->name;
        if (is_pair(raw)) {
            /* Wave-T9C `(a Ord ...)`: a constrained generic parameter. Effect parameters take no constraints. */
            if (tse->len > 0 && tname[0] == '!') {
                vm_errorf(vm, "Effect parameter %s in %s cannot carry trait constraints", tname, ctx);
            }
            if (tse->len == 0 || memchr(tname, '/', tse->len) != NULL) {
                vm_errorf(vm, "Invalid type parameter %s in %s", tname, ctx);
            }
            s0_validate_tp_constraints(vm, as_pair(raw)->cdr, ctx, tname);
        } else if (tse->len > 0 && tname[0] == '!') {
            if (!allow_eff) vm_errorf(vm, "%s type parameter %s cannot start with !", ctx, tname);
            if (!s0_is_valid_eff_param_name(tse)) vm_errorf(vm, "Invalid effect parameter %s in %s", tname, ctx);
        } else if (tse->len == 0 || memchr(tname, '/', tse->len) != NULL) {
            vm_errorf(vm, "Invalid type parameter %s in %s", tname, ctx);
        }
        Val prev = tp_start;
        while (prev != tp) {
            Val pb = s0_hdr_tp_bare(as_pair(prev)->car);
            if (is_sym(pb) && sym_id(pb) == tid) vm_errorf(vm, "Duplicate type parameter %s in %s", tname, ctx);
            prev = as_pair(prev)->cdr;
        }
        tp = as_pair(tp)->cdr;
    }
    if (!is_nil(tp)) vm_errorf(vm, "Malformed %s generic header", ctx);
}

static void s0_validate_type_decl(VM *vm, Val args) {
    if (!is_pair(args) || !is_pair(as_pair(args)->cdr) ||
        !is_nil(as_pair(as_pair(args)->cdr)->cdr)) {
        vm_errorf(vm, "Malformed type declaration: expects name and target");
    }
    Val thdr = as_pair(args)->car;
    if (is_sym(thdr)) {
        if (sym_id(thdr) == vm->sp_syms.t) vm_errorf(vm, "Malformed type declaration header");
        return;
    }
    if (!is_pair(thdr) || !is_sym(as_pair(thdr)->car) ||
        sym_id(as_pair(thdr)->car) == vm->sp_syms.t) {
        vm_errorf(vm, "Malformed type declaration header");
    }
    /* Effect parameters are allowed in a type alias header ((type (Name !e) (fn () i64 !e))), exactly as in a
       def/struct/data header: the shared validator still rejects reserved and malformed effect names. */
    s0_validate_tparams(vm, as_pair(thdr)->cdr, "type", true);
}

/* Special-form heads that cannot be ->> steps. Compared by length + bytes so a symbol with an embedded
   NUL such as |if\x00x| is not mistaken for if. */
static bool is_thread_bad_head(const SymEntry *se) {
    static const char *const bad[] = {
        "quote", "__xa_vec_lit", "if", "cond", "case", "match", "recv-match",
        "if-some", "when-some", "if-match", "when-match",
        "let", "let*", "par-let", "mv-let", "bind", "lambda", "progn", "and", "or",
        "def", "defun", "def-", "defun-local", "struct", "defstruct", "data",
        "module", "import", "export", "setq", "defvar", "while", "with-arena",
        "catch-return", "return-val", "values", "future", "map", "->>", "pack-dyn", "newtype"
    };
    for (size_t i = 0; i < sizeof(bad) / sizeof(bad[0]); i++) {
        if (se->len == strlen(bad[i]) && memcmp(se->name, bad[i], se->len) == 0) return true;
    }
    return false;
}

static inline bool s0_is_t18a_reserved_form(const VM *vm, uint32_t sid) {
    const SpecialSyms *ss = &vm->sp_syms;
    return sid == ss->sym_if_some || sid == ss->sym_when_some ||
           sid == ss->sym_if_match || sid == ss->sym_when_match;
}

/* Return "record pattern" or "type pattern" when `pat` reaches a Wave-T18A `(record ...)` or `(: ...)` pattern
   anywhere in pattern position (skipping `quote` and `__xa_vec_lit` literal patterns), or NULL otherwise. */
static const char *s0_pat_find_t18a(VM *vm, Val pat) {
    SpecialSyms *ss = &vm->sp_syms;
    Val sbuf[64];
    Val *stk = sbuf;
    size_t top = 0, cap = 64;
    const char *found = NULL;
    #define T18P_PUSH(v_in) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            Val *ns = xmalloc(nc * sizeof(Val)); \
            memcpy(ns, stk, top * sizeof(Val)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (v_in); \
    } while (0)
    T18P_PUSH(pat);
    while (top > 0) {
        Val p = stk[--top];
        if (!is_pair(p)) continue;
        Val hd = as_pair(p)->car;
        if (!is_sym(hd)) continue;
        uint32_t hid = sym_id(hd);
        if (hid == ss->quote || hid == ss->sym_xa_vec_lit) continue;
        if (hid == ss->sym_record) { found = "record pattern"; break; }
        if (hid == ss->sym_colon) { found = "type pattern"; break; }
        size_t mark = top;
        Val cur = as_pair(p)->cdr;
        while (is_pair(cur)) { T18P_PUSH(as_pair(cur)->car); cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) T18P_PUSH(cur);
        for (size_t lo = mark, hi = top; lo + 1u < hi; lo++, hi--) {
            Val tmp = stk[lo];
            stk[lo] = stk[hi - 1u];
            stk[hi - 1u] = tmp;
        }
    }
    #undef T18P_PUSH
    if (stk != sbuf) free(stk);
    return found;
}

/* Scan all clauses of a `match` (`args = (scrutinee clause...)`) or `recv-match` (`args = (clause...)`) for a
   Wave-T18A record or type pattern in pattern position, skipping `recv-match` `(:after ...)` timeout arms. */
static const char *s0_match_find_t18a(VM *vm, Val args, bool is_recv) {
    SpecialSyms *ss = &vm->sp_syms;
    Val cls = is_recv ? args : (is_pair(args) ? as_pair(args)->cdr : VAL_NIL);
    for (Val cur = cls; is_pair(cur); cur = as_pair(cur)->cdr) {
        Val cl = as_pair(cur)->car;
        if (!is_pair(cl)) continue;
        Val pat = as_pair(cl)->car;
        if (is_recv && is_pair(pat) && is_sym(as_pair(pat)->car) &&
            sym_id(as_pair(pat)->car) == ss->sym_after_kw) {
            continue;
        }
        const char *hit = s0_pat_find_t18a(vm, pat);
        if (hit) return hit;
    }
    return NULL;
}

static void validate_thread_step(VM *vm, Val step) {
    if (is_sym(step)) {
        if (is_thread_bad_head(&vm->syms[sym_id(step)])) {
            Val s = format_sexp_val(vm, step);
            vm_errorf(vm, "Invalid ->> step: %s", ((ObjStr *)as_obj(s))->data);
        }
        return;
    }
    if (is_pair(step)) {
        Val cur = step;
        while (is_pair(cur)) cur = as_pair(cur)->cdr;
        if (is_nil(cur)) {
            Val shd = as_pair(step)->car;
            if (is_pair(shd) || (is_sym(shd) && !is_thread_bad_head(&vm->syms[sym_id(shd)]))) return;
        }
    }
    Val s = format_sexp_val(vm, step);
    vm_errorf(vm, "Invalid ->> step: %s", ((ObjStr *)as_obj(s))->data);
}

/* Copies a literal with every (__xa_vec_lit ...) form turned into a vector (vectors are copied too).
   An explicit work list of (source, destination slot) replaces C recursion, so long or deeply nested
   literal data (e.g. a 250k-element list built for xa-jit-sandbox) cannot exhaust the C stack. No GC
   runs while it allocates, so the slot pointers into fresh pairs and vectors stay valid. */
static Val materialize_vec_lit(VM *vm, Val v) {
    typedef struct { Val src; Val *dst; } MWork;
    MWork wbuf[64];
    MWork *ws = wbuf;
    size_t wtop = 0, wcap = 64;
    CompCleanup cc_ws;
    vm_cleanup_push(vm, &cc_ws, NULL);
    Val result = VAL_NIL;
    #define MW_PUSH(src_in, dst_in) do { \
        if (wtop == wcap) { \
            size_t nc = wcap * 2u; \
            MWork *nw = xmalloc(nc * sizeof(MWork)); \
            memcpy(nw, ws, wtop * sizeof(MWork)); \
            if (ws != wbuf) free(ws); \
            ws = nw; wcap = nc; \
            cc_ws.ptr = ws; \
        } \
        ws[wtop++] = (MWork){ (src_in), (dst_in) }; \
    } while (0)
    MW_PUSH(v, &result);
    while (wtop > 0) {
        MWork w = ws[--wtop];
        Val x = w.src;
        if (is_pair(x)) {
            Pair *p = as_pair(x);
            if (is_sym(p->car) && sym_id(p->car) == vm->sp_syms.sym_xa_vec_lit) {
                size_t cnt = 0;
                Val cur = p->cdr;
                while (is_pair(cur)) { cnt++; cur = as_pair(cur)->cdr; }
                if (!is_nil(cur)) vm_errorf(vm, "Malformed __xa_vec_lit");
                Val vec = make_vec_raw(vm, cnt);
                *w.dst = vec;
                ObjVec *ov = (ObjVec *)as_obj(vec);
                cur = p->cdr;
                for (size_t i = 0; i < cnt; i++, cur = as_pair(cur)->cdr) MW_PUSH(as_pair(cur)->car, &ov->elems[i]);
                continue;
            }
            Val np = alloc_pair(vm, VAL_NIL, VAL_NIL);
            *w.dst = np;
            Pair *q = as_pair(np);
            MW_PUSH(p->cdr, &q->cdr);
            MW_PUSH(p->car, &q->car);
            continue;
        }
        if (is_obj_kind(x, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(x);
            Val nv = make_vec_raw(vm, ov->len);
            *w.dst = nv;
            ObjVec *nov = (ObjVec *)as_obj(nv);
            for (size_t i = 0; i < ov->len; i++) MW_PUSH(ov->elems[i], &nov->elems[i]);
            continue;
        }
        *w.dst = x;
    }
    #undef MW_PUSH
    vm_cleanup_pop(vm, &cc_ws);
    if (ws != wbuf) free(ws);
    return result;
}

#define C_VAL  0u /* non-tail, single-value guaranteed (no OP_UNWRAP_MV needed) */
#define C_MV   1u /* non-tail, multi-value preserved (mv-let producer, return-val) */
#define C_TAIL 2u /* tail position, multi-value preserved */

static void compile_expr(Compiler *c, Val expr, uint8_t ctx);

static inline void compile_expr_val(Compiler *c, Val expr) { compile_expr(c, expr, C_VAL); }

/* Length of a proper list, or -1 when the spine ends in a non-nil atom (special-form shape checks). */
static int64_t s0_list_len(Val v) {
    int64_t n = 0;
    while (is_pair(v)) { n++; v = as_pair(v)->cdr; }
    return is_nil(v) ? n : -1;
}

static void compile_body(Compiler *c, Val body, uint8_t ctx) {
    bool tail = (ctx == C_TAIL);
    if (is_nil(body)) {
        proto_emit(c->proto, enc_u(OP_NIL, 0));
        comp_bump_depth(c, c->stack_depth + 1);
        if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
        return;
    }
    Val cur = body;
    while (is_pair(cur) && is_pair(as_pair(cur)->cdr)) {
        compile_expr(c, as_pair(cur)->car, C_VAL);
        proto_emit(c->proto, enc_u(OP_POP, 0));
        c->stack_depth--;
        cur = as_pair(cur)->cdr;
    }
    if (!is_pair(cur) || !is_nil(as_pair(cur)->cdr)) vm_errorf(c->vm, "Malformed body list");
    compile_expr(c, as_pair(cur)->car, ctx);
}

static void compile_const(Compiler *c, Val v) {
    if (is_nil(v)) {
        proto_emit(c->proto, enc_u(OP_NIL, 0));
    } else if (is_sym(v) && sym_id(v) == c->vm->sp_syms.t) {
        proto_emit(c->proto, enc_u(OP_T, 0));
    } else if (is_fix(v)) {
        int64_t n = unbox_fix(v);
        if (n >= -(1 << 23) && n < (1 << 23)) {
            proto_emit(c->proto, enc_s(OP_INT, (int32_t)n));
        } else {
            uint32_t idx = proto_add_const(c->vm, c->proto, v);
            proto_emit(c->proto, enc_u(OP_CONST, idx));
        }
    } else {
        uint32_t idx = proto_add_const(c->vm, c->proto, v);
        proto_emit(c->proto, enc_u(OP_CONST, idx));
    }
    comp_bump_depth(c, c->stack_depth + 1);
}

static Proto *compile_top_fn_proto(VM *vm, const char *name, size_t name_len,
                                   const uint32_t *params, uint16_t arity, Val body) {
    Proto *sub = new_proto(vm, name, name_len, arity);
    Compiler sc;
    comp_init(&sc, vm, NULL, sub);
    for (uint16_t i = 0; i < arity; i++) comp_push_local(&sc, params[i], i);
    comp_bump_depth(&sc, arity);
    compile_body(&sc, body, C_TAIL);
    comp_free(&sc);
    return sub;
}

static Proto *compile_fn_proto(Compiler *parent, const char *name, size_t name_len,
                               const uint32_t *params, uint16_t arity, Val body) {
    Proto *sub = new_proto(parent->vm, name, name_len, arity);
    Compiler sc;
    comp_init(&sc, parent->vm, parent, sub);
    for (uint16_t i = 0; i < arity; i++) comp_push_local(&sc, params[i], i);
    comp_bump_depth(&sc, arity);
    compile_body(&sc, body, C_TAIL);
    comp_free(&sc);
    return sub;
}

static bool qq_is_const(VM *vm, Val form, int depth) {
    typedef struct { Val v; int d; } QQItem;
    QQItem sbuf[64];
    QQItem *stk = sbuf;
    size_t top = 0, cap = 64;
    SpecialSyms *ss = &vm->sp_syms;
    #define QPUSH(val_in, d_in) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            QQItem *ns = xmalloc(nc * sizeof(QQItem)); \
            memcpy(ns, stk, top * sizeof(QQItem)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (QQItem){ (val_in), (d_in) }; \
    } while (0)
    QPUSH(form, depth);
    bool is_c = true;
    while (top > 0) {
        QQItem it = stk[--top];
        Val cur = it.v;
        int d = it.d;
        if (is_obj_kind(cur, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(cur);
            for (size_t i = 0; i < ov->len; i++) QPUSH(ov->elems[i], d);
        } else if (is_pair(cur)) {
            Val hd = as_pair(cur)->car;
            Val tl = as_pair(cur)->cdr;
            if (is_sym(hd)) {
                uint32_t hid = sym_id(hd);
                if (d == 0 && hid == ss->sym_xa_vec_lit) { is_c = false; break; }
                if (hid == ss->sym_unquote || hid == ss->sym_unquote_splicing) {
                    if (d == 0 || !is_pair(tl) || !is_nil(as_pair(tl)->cdr)) { is_c = false; break; }
                    QPUSH(as_pair(tl)->car, d - 1);
                    continue;
                }
                if (hid == ss->sym_quasiquote) {
                    if (!is_pair(tl) || !is_nil(as_pair(tl)->cdr)) { is_c = false; break; }
                    QPUSH(as_pair(tl)->car, d + 1);
                    continue;
                }
            }
            if (d == 0 && is_pair(hd) && is_sym(as_pair(hd)->car) &&
                sym_id(as_pair(hd)->car) == ss->sym_unquote_splicing) {
                is_c = false; break;
            }
            QPUSH(tl, d);
            QPUSH(hd, d);
        }
    }
    #undef QPUSH
    if (stk != sbuf) free(stk);
    return is_c;
}

static bool qq_is_special_pair(VM *vm, Val cur, int depth) {
    if (!is_pair(cur)) return false;
    Val hd = as_pair(cur)->car;
    if (!is_sym(hd)) return false;
    uint32_t hid = sym_id(hd);
    SpecialSyms *ss = &vm->sp_syms;
    return hid == ss->sym_unquote || hid == ss->sym_unquote_splicing ||
           hid == ss->sym_quasiquote || (depth == 0 && hid == ss->sym_xa_vec_lit);
}

static void compile_quasiquote_inner(Compiler *c, Val form, int depth);

static void compile_quasiquote(Compiler *c, Val form, int depth) {
    VM *vm = c->vm;
    if (++vm->compile_depth > S0_MAX_DEPTH) vm_errorf(vm, "Quasiquote nesting depth limit exceeded");
    compile_quasiquote_inner(c, form, depth);
    vm->compile_depth--;
}

static void compile_qq_emit_elem(Compiler *c, Val elem, int depth) {
    SpecialSyms *ss = &c->vm->sp_syms;
    if (depth == 0 && is_pair(elem) && is_sym(as_pair(elem)->car) &&
        sym_id(as_pair(elem)->car) == ss->sym_unquote_splicing) {
        Val etl = as_pair(elem)->cdr;
        if (!is_pair(etl) || !is_nil(as_pair(etl)->cdr)) {
            compile_emit_errf(c, false, "Malformed unquote-splicing: expects 1 argument");
            proto_emit(c->proto, enc_u(OP_QQ_REV_CONS, 0));
            c->stack_depth--;
        } else {
            compile_expr_val(c, as_pair(etl)->car);
            proto_emit(c->proto, enc_u(OP_QQ_REV_SPLICE, 0));
            c->stack_depth--;
        }
    } else {
        compile_quasiquote(c, elem, depth);
        proto_emit(c->proto, enc_u(OP_QQ_REV_CONS, 0));
        c->stack_depth--;
    }
}

static void compile_quasiquote_inner(Compiler *c, Val form, int depth) {
    VM *vm = c->vm;
    SpecialSyms *ss = &vm->sp_syms;
    if (is_obj_kind(form, OBJ_VEC)) {
        ObjVec *ov = (ObjVec *)as_obj(form);
        proto_emit(c->proto, enc_u(OP_NIL, 0));
        comp_bump_depth(c, c->stack_depth + 1);
        for (size_t i = 0; i < ov->len; i++) compile_qq_emit_elem(c, ov->elems[i], depth);
        proto_emit(c->proto, enc_u(OP_QQ_REV_TO_VEC, 0));
        return;
    }
    if (!is_pair(form)) { compile_const(c, form); return; }
    Val hd = as_pair(form)->car;
    Val tl = as_pair(form)->cdr;
    if (is_sym(hd)) {
        uint32_t hid = sym_id(hd);
        if (depth == 0 && hid == ss->sym_xa_vec_lit) {
            Val chk = tl;
            while (is_pair(chk)) chk = as_pair(chk)->cdr;
            if (!is_nil(chk)) { compile_emit_errf(c, false, "Malformed __xa_vec_lit"); return; }
            proto_emit(c->proto, enc_u(OP_NIL, 0));
            comp_bump_depth(c, c->stack_depth + 1);
            Val cur = tl;
            while (is_pair(cur)) { compile_qq_emit_elem(c, as_pair(cur)->car, 0); cur = as_pair(cur)->cdr; }
            proto_emit(c->proto, enc_u(OP_QQ_REV_TO_VEC, 0));
            return;
        }
        if (hid == ss->sym_unquote) {
            if (!is_pair(tl) || !is_nil(as_pair(tl)->cdr)) {
                compile_emit_errf(c, false, "Malformed unquote: expects 1 argument");
                return;
            }
            if (depth == 0) { compile_expr_val(c, as_pair(tl)->car); return; }
            compile_const(c, make_sym(ss->sym_unquote));
            compile_quasiquote(c, as_pair(tl)->car, depth - 1);
            proto_emit(c->proto, enc_u(OP_NIL, 0));
            comp_bump_depth(c, c->stack_depth + 1);
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            return;
        }
        if (hid == ss->sym_unquote_splicing) {
            if (!is_pair(tl) || !is_nil(as_pair(tl)->cdr)) {
                compile_emit_errf(c, false, "Malformed unquote-splicing: expects 1 argument");
                return;
            }
            if (depth == 0) {
                compile_emit_errf(c, false, "unquote-splicing (,@) only valid inside list quasiquote");
                return;
            }
            compile_const(c, make_sym(ss->sym_unquote_splicing));
            compile_quasiquote(c, as_pair(tl)->car, depth - 1);
            proto_emit(c->proto, enc_u(OP_NIL, 0));
            comp_bump_depth(c, c->stack_depth + 1);
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            return;
        }
        if (hid == ss->sym_quasiquote) {
            if (!is_pair(tl) || !is_nil(as_pair(tl)->cdr)) {
                compile_emit_errf(c, false, "Malformed quasiquote: expects 1 argument");
                return;
            }
            compile_const(c, make_sym(ss->sym_quasiquote));
            compile_quasiquote(c, as_pair(tl)->car, depth + 1);
            proto_emit(c->proto, enc_u(OP_NIL, 0));
            comp_bump_depth(c, c->stack_depth + 1);
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            proto_emit(c->proto, enc_u(OP_QQ_CONS, 0));
            c->stack_depth--;
            return;
        }
    }
    /* O(1) VM-stack, O(N) time spine compilation (preserves left-to-right eval) */
    proto_emit(c->proto, enc_u(OP_NIL, 0));
    comp_bump_depth(c, c->stack_depth + 1);
    Val cur = form;
    while (is_pair(cur) && !qq_is_special_pair(vm, cur, depth)) {
        compile_qq_emit_elem(c, as_pair(cur)->car, depth);
        cur = as_pair(cur)->cdr;
    }
    if (is_nil(cur)) {
        proto_emit(c->proto, enc_u(OP_NIL, 0));
        comp_bump_depth(c, c->stack_depth + 1);
    } else {
        compile_quasiquote(c, cur, depth);
    }
    proto_emit(c->proto, enc_u(OP_QQ_REV_APPEND, 0));
    c->stack_depth--;
}

static void compile_expr_inner(Compiler *c, Val expr, uint8_t ctx);

/* Compiles the bodies of the case clauses after the default arm as unreachable code (jumped over), so
   their errors still surface at compile time as natively, e.g. (case 1 (else 2) (1 (if))). */
static void compile_case_dead_clauses(Compiler *c, Val rest, uint32_t base_depth) {
    if (!is_pair(rest)) return;
    uint32_t saved = c->stack_depth;
    uint32_t j_over = proto_emit(c->proto, enc_u(OP_JMP, 0));
    for (Val r = rest; is_pair(r); r = as_pair(r)->cdr) {
        c->stack_depth = base_depth;
        compile_body(c, as_pair(as_pair(r)->car)->cdr, C_VAL);
    }
    c->stack_depth = saved;
    c->proto->code[j_over] = enc_u(OP_JMP, c->proto->code_len);
}

static bool s0_expr_no_call(const SpecialSyms *ss, Val e, int depth) {
    if (!is_pair(e)) return true;
    if (depth > 32) return false;
    Val h = as_pair(e)->car;
    if (!is_sym(h)) return false;
    uint32_t hid = sym_id(h);
    if (hid == ss->quote || hid == ss->sym_lambda || hid == ss->sym_xa_vec_lit) return true;
    if (hid == ss->sym_if || hid == ss->sym_and || hid == ss->sym_or || hid == ss->sym_progn) {
        Val cur = as_pair(e)->cdr;
        while (is_pair(cur)) {
            if (!s0_expr_no_call(ss, as_pair(cur)->car, depth + 1)) return false;
            cur = as_pair(cur)->cdr;
        }
        return is_nil(cur);
    }
    return false;
}

static void compile_expr(Compiler *c, Val expr, uint8_t ctx) {
    VM *vm = c->vm;
    if (++vm->compile_depth > S0_MAX_DEPTH) vm_errorf(vm, "AST nesting depth limit exceeded");
    compile_expr_inner(c, expr, ctx);
    vm->compile_depth--;
}

static void compile_expr_inner(Compiler *c, Val expr, uint8_t ctx) {
    bool tail = (ctx == C_TAIL);
    VM *vm = c->vm;
    SpecialSyms *ss = &vm->sp_syms;
    if (is_sym(expr)) {
        uint32_t sid = sym_id(expr);
        int loc = comp_resolve_local(c, sid);
        if (loc >= 0) {
            proto_emit(c->proto, enc_u(OP_GET_LOCAL, (uint32_t)loc));
        } else {
            int up = comp_resolve_upval(c, sid);
            if (up >= 0) proto_emit(c->proto, enc_u(OP_GET_UPVAL, (uint32_t)up));
            else proto_emit(c->proto, enc_u(OP_GET_GLOBAL, sid));
        }
        comp_bump_depth(c, c->stack_depth + 1);
        if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
        return;
    }
    if (!is_pair(expr)) {
        compile_const(c, expr);
        if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
        return;
    }
    Val head = as_pair(expr)->car;
    Val args = as_pair(expr)->cdr;
    if (is_sym(head)) {
        uint32_t hid = sym_id(head);
        /* (quote x) */
        if (hid == ss->quote) {
            if (!is_pair(args) || !is_nil(as_pair(args)->cdr)) {
                compile_emit_errf(c, tail, "Malformed quote: expects 1 argument");
                return;
            }
            compile_const(c, as_pair(args)->car);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (quasiquote x) */
        if (hid == ss->sym_quasiquote) {
            if (!is_pair(args) || !is_nil(as_pair(args)->cdr)) {
                compile_emit_errf(c, tail, "Malformed quasiquote: expects 1 argument");
                return;
            }
            Val qarg = as_pair(args)->car;
            if (qq_is_const(vm, qarg, 0)) compile_const(c, qarg);
            else compile_quasiquote(c, qarg, 0);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* Bare unquote / unquote-splicing outside quasiquote */
        if (hid == ss->sym_unquote || hid == ss->sym_unquote_splicing) {
            compile_emit_errf(c, tail, "%s outside quasiquote", vm->syms[hid].name);
            return;
        }
        /* Internal (__s0_mg mid_expr "pfx") generated by defmacro var# rewrite */
        if (hid == ss->sym_s0_mg) {
            if (!is_pair(args) || !is_pair(as_pair(args)->cdr) ||
                !is_nil(as_pair(as_pair(args)->cdr)->cdr) ||
                !is_obj_kind(as_pair(as_pair(args)->cdr)->car, OBJ_STR)) {
                compile_emit_errf(c, tail, "Malformed internal gensym form");
                return;
            }
            compile_expr_val(c, as_pair(args)->car);
            uint32_t cidx = proto_add_const(vm, c->proto, as_pair(as_pair(args)->cdr)->car);
            proto_emit(c->proto, enc_u(OP_MAKE_MG_SYM, cidx));
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (defmacro ...) is only valid at top level */
        if (hid == ss->sym_defmacro) { compile_emit_errf(c, tail, "defmacro is only allowed at top level"); return; }
        /* Wave-T18A optional binding forms: not evaluated by Stage-0 */
        if (s0_is_t18a_reserved_form(vm, hid)) {
            compile_emit_errf(c, tail,
                              "Stage-0: %s is not supported (compiler modules may not use Wave-T18 forms)",
                              vm->syms[hid].name);
            return;
        }
        /* Wave-T18A record/type patterns in match/recv-match pattern position: not evaluated by Stage-0.
           Preserve ordinary call precedence when `match`/`recv-match` is bound locally or globally. */
        if ((hid == ss->sym_match || hid == ss->sym_recv_match) &&
            !comp_has_lex_binding(c, hid) && vm->globals[hid] == VAL_UNDEF) {
            const char *t18_pat = s0_match_find_t18a(vm, args, hid == ss->sym_recv_match);
            if (t18_pat) {
                compile_emit_errf(c, tail,
                                  "Stage-0: %s is not supported (compiler modules may not use Wave-T18 forms)",
                                  t18_pat);
                return;
            }
        }
        /* Wave-T18: pack-dyn is never evaluated by Stage-0 */
        if (hid == ss->sym_pack_dyn) {
            compile_emit_errf(c, tail, "Stage-0: pack-dyn is not supported (compiler modules may not use Wave-T18 forms)");
            return;
        }
        /* (__xa_vec_lit ...) */
        if (hid == ss->sym_xa_vec_lit) {
            Val v = materialize_vec_lit(vm, expr);
            compile_const(c, v);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (if cond then [else]) */
        if (hid == ss->sym_if) {
            int64_t nargs = s0_list_len(args);
            if (nargs < 0) vm_errorf(vm, "Malformed if: improper argument list");
            if (nargs < 2 || nargs > 3) vm_errorf(vm, "Malformed if");
            Val cond_e = as_pair(args)->car;
            Val rest1 = as_pair(args)->cdr;
            Val then_e = as_pair(rest1)->car;
            Val rest2 = as_pair(rest1)->cdr;
            Val else_e = is_pair(rest2) ? as_pair(rest2)->car : VAL_NIL;
            uint32_t saved_d = c->stack_depth;
            compile_expr(c, cond_e, C_VAL);
            uint32_t j_else = proto_emit(c->proto, enc_u(OP_JMP_FALSE, 0));
            c->stack_depth = saved_d;
            compile_expr(c, then_e, ctx);
            uint32_t j_end = 0;
            if (!tail) j_end = proto_emit(c->proto, enc_u(OP_JMP, 0));
            c->proto->code[j_else] = enc_u(OP_JMP_FALSE, c->proto->code_len);
            c->stack_depth = saved_d;
            compile_expr(c, else_e, ctx);
            if (!tail) { c->proto->code[j_end] = enc_u(OP_JMP, c->proto->code_len); c->stack_depth = saved_d + 1; }
            return;
        }
        /* (and ...) */
        if (hid == ss->sym_and) {
            /* An improper tail such as (and . 1) must never reach as_pair() below */
            if (s0_list_len(args) < 0) vm_errorf(vm, "Malformed and: improper argument list");
            if (is_nil(args)) {
                proto_emit(c->proto, enc_u(OP_T, 0));
                comp_bump_depth(c, c->stack_depth + 1);
                if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
                return;
            }
            uint32_t saved_d = c->stack_depth;
            uint32_t *patches = NULL;
            uint32_t np = 0, pcap = 0;
            CompCleanup cc_p;
            vm_cleanup_push(vm, &cc_p, NULL);
            Val cur = args;
            while (is_pair(cur) && is_pair(as_pair(cur)->cdr)) {
                compile_expr(c, as_pair(cur)->car, C_VAL);
                uint32_t jp = proto_emit(c->proto, enc_u(OP_JMP_FALSE_KEEP, 0));
                if (np == pcap) {
                    pcap = pcap ? pcap * 2u : 8u;
                    patches = xrealloc(patches, pcap * sizeof(uint32_t));
                    cc_p.ptr = patches;
                }
                patches[np++] = jp;
                c->stack_depth = saved_d;
                cur = as_pair(cur)->cdr;
            }
            compile_expr(c, as_pair(cur)->car, ctx);
            uint32_t end_pc = c->proto->code_len;
            if (tail && np > 0) {
                /* Short-circuit jumps land on OP_RET (top is already NIL) */
                for (uint32_t i = 0; i < np; i++) c->proto->code[patches[i]] = enc_u(OP_JMP_FALSE_KEEP, end_pc);
                proto_emit(c->proto, enc_u(OP_RET, 0));
            } else {
                for (uint32_t i = 0; i < np; i++) c->proto->code[patches[i]] = enc_u(OP_JMP_FALSE_KEEP, end_pc);
                c->stack_depth = saved_d + 1;
            }
            vm_cleanup_pop(vm, &cc_p);
            free(patches);
            return;
        }
        /* (or ...) */
        if (hid == ss->sym_or) {
            /* An improper tail such as (or . 1) must never reach as_pair() below */
            if (s0_list_len(args) < 0) vm_errorf(vm, "Malformed or: improper argument list");
            if (is_nil(args)) {
                proto_emit(c->proto, enc_u(OP_NIL, 0));
                comp_bump_depth(c, c->stack_depth + 1);
                if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
                return;
            }
            uint32_t saved_d = c->stack_depth;
            uint32_t *patches = NULL;
            uint32_t np = 0, pcap = 0;
            CompCleanup cc_p;
            vm_cleanup_push(vm, &cc_p, NULL);
            Val cur = args;
            while (is_pair(cur) && is_pair(as_pair(cur)->cdr)) {
                compile_expr(c, as_pair(cur)->car, C_VAL);
                uint32_t jp = proto_emit(c->proto, enc_u(OP_JMP_TRUE_KEEP, 0));
                if (np == pcap) {
                    pcap = pcap ? pcap * 2u : 8u;
                    patches = xrealloc(patches, pcap * sizeof(uint32_t));
                    cc_p.ptr = patches;
                }
                patches[np++] = jp;
                c->stack_depth = saved_d;
                cur = as_pair(cur)->cdr;
            }
            compile_expr(c, as_pair(cur)->car, ctx);
            uint32_t end_pc = c->proto->code_len;
            if (tail && np > 0) {
                for (uint32_t i = 0; i < np; i++) c->proto->code[patches[i]] = enc_u(OP_JMP_TRUE_KEEP, end_pc);
                proto_emit(c->proto, enc_u(OP_RET, 0));
            } else {
                for (uint32_t i = 0; i < np; i++) c->proto->code[patches[i]] = enc_u(OP_JMP_TRUE_KEEP, end_pc);
                c->stack_depth = saved_d + 1;
            }
            vm_cleanup_pop(vm, &cc_p);
            free(patches);
            return;
        }
        /* (let ((x e)...) body...) / (par-let ...) */
        if (hid == ss->sym_let || hid == ss->sym_par_let) {
            const char *fname = (hid == ss->sym_let) ? "let" : "par-let";
            if (!is_pair(args) || !is_pair(as_pair(args)->cdr)) vm_errorf(vm, "Malformed %s", fname);
            uint32_t saved_nloc = c->nlocals;
            uint32_t saved_d = c->stack_depth;
            uint32_t *bsym_buf = NULL;
            uint16_t *bslot_buf = NULL;
            uint32_t nb = 0, bcap = 0;
            CompCleanup cc_sym, cc_slot;
            vm_cleanup_push(vm, &cc_sym, NULL);
            vm_cleanup_push(vm, &cc_slot, NULL);
            /* Pass 1: validate every binding (shape, binder, duplicates) before any RHS is compiled, so a
               malformed later binding raises before earlier RHS side effects or return-val escapes run.
               A bad or duplicate binder stays a deferred (catchable) raise, but the rest of the list, its
               tail and the body are still checked at compile time. */
            Val bcur = as_pair(args)->car;
            int defer = 0; /* 1: invalid binder, 2: duplicate binder */
            uint32_t defer_sym = 0;
            while (is_pair(bcur)) {
                Val b = as_pair(bcur)->car;
                if (!is_pair(b) || !is_pair(as_pair(b)->cdr) || !is_nil(as_pair(as_pair(b)->cdr)->cdr)) {
                    vm_errorf(vm, "Invalid %s binding", fname);
                }
                uint32_t bsym = 0;
                bool bad = !extract_bind_sym_opt(vm, as_pair(b)->car, &bsym);
                bool dup = false;
                for (uint32_t i = 0; !bad && i < nb; i++) {
                    if (bsym_buf[i] == bsym) dup = true;
                }
                if ((bad || dup) && defer == 0) { defer = bad ? 1 : 2; defer_sym = bsym; }
                if (bad) { bcur = as_pair(bcur)->cdr; continue; }
                if (nb == bcap) {
                    bcap = bcap ? bcap * 2u : 8u;
                    bsym_buf = xrealloc(bsym_buf, bcap * sizeof(uint32_t));
                    cc_sym.ptr = bsym_buf;
                    bslot_buf = xrealloc(bslot_buf, bcap * sizeof(uint16_t));
                    cc_slot.ptr = bslot_buf;
                }
                bsym_buf[nb] = bsym;
                nb++;
                bcur = as_pair(bcur)->cdr;
            }
            if (!is_nil(bcur)) vm_errorf(vm, "Malformed %s bindings list", fname);
            if (defer != 0) {
                c->stack_depth = saved_d;
                if (defer == 1) compile_emit_errf(c, tail, "Invalid %s binding", fname);
                else compile_emit_errf(c, tail, "Duplicate binding %s in %s", vm->syms[defer_sym].name, fname);
                /* unreachable after the raise: compiled only so body errors surface at compile time */
                comp_bump_depth(c, saved_d + nb);
                for (uint32_t i = 0; i < nb; i++) comp_push_local(c, bsym_buf[i], (uint16_t)(saved_d + i));
                compile_body(c, as_pair(args)->cdr, ctx);
                vm_cleanup_pop(vm, &cc_slot); vm_cleanup_pop(vm, &cc_sym);
                free(bsym_buf); free(bslot_buf);
                c->nlocals = saved_nloc;
                c->stack_depth = saved_d;
                if (!tail) comp_bump_depth(c, saved_d + 1);
                return;
            }
            /* Pass 2: compile the RHS values left to right into consecutive slots */
            bcur = as_pair(args)->car;
            for (uint32_t i = 0; i < nb; i++, bcur = as_pair(bcur)->cdr) {
                bslot_buf[i] = (uint16_t)c->stack_depth;
                compile_expr_val(c, as_pair(as_pair(as_pair(bcur)->car)->cdr)->car);
            }
            for (uint32_t i = 0; i < nb; i++) comp_push_local(c, bsym_buf[i], bslot_buf[i]);
            vm_cleanup_pop(vm, &cc_slot); vm_cleanup_pop(vm, &cc_sym);
            free(bsym_buf); free(bslot_buf);
            compile_body(c, as_pair(args)->cdr, ctx);
            c->nlocals = saved_nloc;
            if (!tail) {
                if (nb > 0) proto_emit(c->proto, enc_u(OP_SLIDE, nb));
                c->stack_depth = saved_d + 1;
            }
            return;
        }
        /* (let* ((x e)...) body...) */
        if (hid == ss->sym_let_star) {
            if (!is_pair(args) || !is_pair(as_pair(args)->cdr)) vm_errorf(vm, "let* requires bindings and body");
            uint32_t saved_nloc = c->nlocals;
            uint32_t saved_d = c->stack_depth;
            uint32_t nb = 0;
            Val bcur = as_pair(args)->car;
            while (is_pair(bcur)) {
                Val b = as_pair(bcur)->car;
                if (!is_pair(b) || !is_pair(as_pair(b)->cdr) || !is_nil(as_pair(as_pair(b)->cdr)->cdr)) {
                    vm_errorf(vm, "Invalid let* binding");
                }
                uint32_t bsym = extract_bind_sym(vm, as_pair(b)->car, "let*");
                uint16_t slot = (uint16_t)c->stack_depth;
                compile_expr_val(c, as_pair(as_pair(b)->cdr)->car);
                comp_push_local(c, bsym, slot);
                nb++;
                bcur = as_pair(bcur)->cdr;
            }
            if (!is_nil(bcur)) vm_errorf(vm, "Malformed let* bindings list");
            compile_body(c, as_pair(args)->cdr, ctx);
            c->nlocals = saved_nloc;
            if (!tail) {
                if (nb > 0) proto_emit(c->proto, enc_u(OP_SLIDE, nb));
                c->stack_depth = saved_d + 1;
            }
            return;
        }
        /* (->> init step1 step2 ...) */
        if (hid == ss->sym_thread_last) {
            if (!is_pair(args)) vm_errorf(vm, "Syntax error: ->> requires at least 1 argument");
            Val init_e = as_pair(args)->car;
            Val steps = as_pair(args)->cdr;
            /* Validate all steps upfront (even if never reached at runtime) */
            Val scur = steps;
            size_t nsteps = 0;
            while (is_pair(scur)) {
                validate_thread_step(vm, as_pair(scur)->car);
                nsteps++;
                scur = as_pair(scur)->cdr;
            }
            if (!is_nil(scur)) vm_errorf(vm, "Malformed ->> steps");
            if (nsteps == 0) { compile_expr(c, init_e, ctx); return; }
            uint32_t saved_d = c->stack_depth;
            uint16_t tmp_slot = (uint16_t)saved_d;
            compile_expr_val(c, init_e);
            /* tmp_slot now holds current threaded value; stack_depth == saved_d + 1 */
            scur = steps;
            for (size_t si = 0; si < nsteps; si++) {
                Val step = as_pair(scur)->car;
                bool last = (si + 1 == nsteps);
                bool call_tail = last && tail;
                uint32_t argc = 0;
                if (is_sym(step)) {
                    compile_expr_val(c, step);
                    proto_emit(c->proto, enc_u(OP_GET_LOCAL, tmp_slot));
                    comp_bump_depth(c, c->stack_depth + 1);
                    argc = 1;
                } else {
                    Val fn_e = as_pair(step)->car;
                    compile_expr_val(c, fn_e);
                    Val acur = as_pair(step)->cdr;
                    while (is_pair(acur)) {
                        compile_expr_val(c, as_pair(acur)->car);
                        argc++;
                        acur = as_pair(acur)->cdr;
                    }
                    proto_emit(c->proto, enc_u(OP_GET_LOCAL, tmp_slot));
                    comp_bump_depth(c, c->stack_depth + 1);
                    argc++;
                }
                if (call_tail) { proto_emit(c->proto, enc_u(OP_TAILCALL, argc)); return; }
                proto_emit(c->proto, enc_u((last && ctx == C_MV) ? OP_CALL_MV : OP_CALL, argc));
                c->stack_depth -= argc;
                /* Slide new value over tmp_slot */
                proto_emit(c->proto, enc_u(OP_SLIDE, 1));
                c->stack_depth = saved_d + 1;
                scur = as_pair(scur)->cdr;
            }
            return;
        }
        /* (cond (test body...) ...) */
        if (hid == ss->sym_cond) {
            uint32_t saved_d = c->stack_depth;
            uint32_t *end_jumps = NULL;
            uint32_t nej = 0, ejcap = 0;
            CompCleanup cc_ej;
            vm_cleanup_push(vm, &cc_ej, NULL);
            Val clcur = args;
            while (is_pair(clcur)) {
                Val cl = as_pair(clcur)->car;
                if (!is_pair(cl)) vm_errorf(vm, "Empty cond clause");
                Val tst = as_pair(cl)->car;
                Val body = as_pair(cl)->cdr;
                bool is_def_kw = is_sym(tst) &&
                                 (sym_id(tst) == ss->sym_else || sym_id(tst) == ss->sym_otherwise);
                bool lex_bound = is_def_kw &&
                                 (comp_resolve_local(c, sym_id(tst)) >= 0 ||
                                  comp_resolve_upval(c, sym_id(tst)) >= 0);
                if (is_def_kw && !lex_bound) {
                    /* Match Python: if not globally bound -> unconditional default; else test global */
                    uint32_t sid = sym_id(tst);
                    proto_emit(c->proto, enc_u(OP_HAS_GLOBAL, sid));
                    comp_bump_depth(c, saved_d + 1);
                    uint32_t j_default = proto_emit(c->proto, enc_u(OP_JMP_FALSE, 0));
                    c->stack_depth = saved_d;
                    /* Globally shadowed case: evaluate global and test */
                    proto_emit(c->proto, enc_u(OP_GET_GLOBAL, sid));
                    comp_bump_depth(c, saved_d + 1);
                    uint32_t j_miss = 0, j_hit = 0;
                    if (is_nil(body)) {
                        j_hit = proto_emit(c->proto, enc_u(OP_JMP_TRUE_KEEP, 0));
                        j_miss = proto_emit(c->proto, enc_u(OP_JMP, 0));
                    } else {
                        j_miss = proto_emit(c->proto, enc_u(OP_JMP_FALSE, 0));
                        j_hit = proto_emit(c->proto, enc_u(OP_JMP, 0));
                    }
                    /* Default (not bound) case */
                    c->proto->code[j_default] = enc_u(OP_JMP_FALSE, c->proto->code_len);
                    c->stack_depth = saved_d;
                    if (is_nil(body)) {
                        proto_emit(c->proto, enc_u(OP_T, 0));
                        comp_bump_depth(c, saved_d + 1);
                        c->proto->code[j_hit] = enc_u(OP_JMP_TRUE_KEEP, c->proto->code_len);
                        if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
                        else {
                            uint32_t je = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            if (nej == ejcap) {
                                ejcap = ejcap ? ejcap * 2u : 8u;
                                end_jumps = xrealloc(end_jumps, ejcap * sizeof(uint32_t));
                                cc_ej.ptr = end_jumps;
                            }
                            end_jumps[nej++] = je;
                        }
                        c->proto->code[j_miss] = enc_u(OP_JMP, c->proto->code_len);
                    } else {
                        c->proto->code[j_hit] = enc_u(OP_JMP, c->proto->code_len);
                        compile_body(c, body, ctx);
                        if (!tail) {
                            uint32_t je = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            if (nej == ejcap) {
                                ejcap = ejcap ? ejcap * 2u : 8u;
                                end_jumps = xrealloc(end_jumps, ejcap * sizeof(uint32_t));
                                cc_ej.ptr = end_jumps;
                            }
                            end_jumps[nej++] = je;
                        }
                        c->proto->code[j_miss] = enc_u(OP_JMP_FALSE, c->proto->code_len);
                    }
                    c->stack_depth = saved_d;
                } else {
                    compile_expr(c, tst, C_VAL);
                    if (is_nil(body)) {
                        /* (cond (test)) returns test value if truthy */
                        uint32_t j_hit = proto_emit(c->proto, enc_u(OP_JMP_TRUE_KEEP, 0));
                        c->stack_depth = saved_d;
                        /* If hit, jump to end (or OP_RET if tail) */
                        if (tail) {
                            uint32_t j_skip = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            c->proto->code[j_hit] = enc_u(OP_JMP_TRUE_KEEP, c->proto->code_len);
                            proto_emit(c->proto, enc_u(OP_RET, 0));
                            c->proto->code[j_skip] = enc_u(OP_JMP, c->proto->code_len);
                        } else {
                            if (nej == ejcap) {
                                ejcap = ejcap ? ejcap * 2u : 8u;
                                end_jumps = xrealloc(end_jumps, ejcap * sizeof(uint32_t));
                                cc_ej.ptr = end_jumps;
                            }
                            /* Encode a tagged entry or use a tiny trampoline? Use a tiny jump! */
                            uint32_t j_skip = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            c->proto->code[j_hit] = enc_u(OP_JMP_TRUE_KEEP, c->proto->code_len);
                            end_jumps[nej++] = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            c->proto->code[j_skip] = enc_u(OP_JMP, c->proto->code_len);
                        }
                    } else {
                        uint32_t j_miss = proto_emit(c->proto, enc_u(OP_JMP_FALSE, 0));
                        c->stack_depth = saved_d;
                        compile_body(c, body, ctx);
                        if (!tail) {
                            uint32_t je = proto_emit(c->proto, enc_u(OP_JMP, 0));
                            if (nej == ejcap) {
                                ejcap = ejcap ? ejcap * 2u : 8u;
                                end_jumps = xrealloc(end_jumps, ejcap * sizeof(uint32_t));
                                cc_ej.ptr = end_jumps;
                            }
                            end_jumps[nej++] = je;
                        }
                        c->proto->code[j_miss] = enc_u(OP_JMP_FALSE, c->proto->code_len);
                        c->stack_depth = saved_d;
                    }
                }
                clcur = as_pair(clcur)->cdr;
            }
            if (!is_nil(clcur)) vm_errorf(vm, "Malformed cond clauses");
            proto_emit(c->proto, enc_u(OP_NIL, 0));
            comp_bump_depth(c, saved_d + 1);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            uint32_t end_pc = c->proto->code_len;
            for (uint32_t i = 0; i < nej; i++) c->proto->code[end_jumps[i]] = enc_u(OP_JMP, end_pc);
            vm_cleanup_pop(vm, &cc_ej);
            free(end_jumps);
            if (!tail) c->stack_depth = saved_d + 1;
            return;
        }
        /* (case key (datum body...) ...) with O(1) dense integer jump table! */
        if (hid == ss->sym_case) {
            int64_t nargs = s0_list_len(args);
            if (nargs < 0) vm_errorf(vm, "Malformed case: improper argument list");
            if (nargs < 1) vm_errorf(vm, "case requires a key expression");
            /* Validate every clause up front, including those after the default arm (native shape
               rules): each is a non-empty proper list with a proper datum list, and one default at most. */
            bool seen_def = false;
            for (Val vc = as_pair(args)->cdr; is_pair(vc); vc = as_pair(vc)->cdr) {
                Val vcl = as_pair(vc)->car;
                if (!is_pair(vcl) || s0_list_len(vcl) < 1) vm_errorf(vm, "Malformed case clauses");
                Val vhd = as_pair(vcl)->car;
                if (is_pair(vhd) && s0_list_len(vhd) < 0) vm_errorf(vm, "Malformed case datum list");
                if (is_sym(vhd) && (sym_id(vhd) == ss->sym_else || sym_id(vhd) == ss->t)) {
                    if (seen_def) vm_errorf(vm, "Duplicate else clause in case");
                    seen_def = true;
                }
            }
            uint32_t saved_d = c->stack_depth;
            Val key_e = as_pair(args)->car;
            Val cl_list = as_pair(args)->cdr;
            /* Analyze clauses for O(1) dense integer jump table eligibility */
            bool can_jtable = true;
            bool has_default = false;
            int64_t min_k = INT64_MAX, max_k = INT64_MIN;
            size_t nclauses = 0;
            Val clcur = cl_list;
            while (is_pair(clcur)) {
                Val cl = as_pair(clcur)->car;
                if (!is_pair(cl)) vm_errorf(vm, "Empty or malformed case clause");
                Val chd = as_pair(cl)->car;
                if (is_sym(chd) && (sym_id(chd) == ss->sym_else || sym_id(chd) == ss->t)) {
                    has_default = true;
                    nclauses++;
                    break; /* nothing after default can match */
                } else if (is_pair(chd)) {
                    Val dc = chd;
                    while (is_pair(dc)) {
                        Val d = as_pair(dc)->car;
                        if (is_fix(d)) {
                            int64_t kv = unbox_fix(d);
                            if (kv < min_k) min_k = kv;
                            if (kv > max_k) max_k = kv;
                        } else {
                            can_jtable = false;
                        }
                        dc = as_pair(dc)->cdr;
                    }
                    if (!is_nil(dc)) vm_errorf(vm, "Malformed case datum list");
                } else if (is_fix(chd)) {
                    int64_t kv = unbox_fix(chd);
                    if (kv < min_k) min_k = kv;
                    if (kv > max_k) max_k = kv;
                } else if (!is_nil(chd)) {
                    can_jtable = false;
                }
                nclauses++;
                clcur = as_pair(clcur)->cdr;
            }
            if (!has_default && !is_nil(clcur)) vm_errorf(vm, "Malformed case clauses");
            if (can_jtable && nclauses >= 3 && min_k <= max_k &&
                (uint64_t)(max_k - min_k) <= 512ULL) {
                uint32_t span = (uint32_t)(max_k - min_k) + 1u;
                uint32_t *targets = xmalloc(span * sizeof(uint32_t));
                for (uint32_t i = 0; i < span; i++) targets[i] = UINT32_MAX;
                CompCleanup cc_tgt;
                vm_cleanup_push(vm, &cc_tgt, targets);
                compile_expr(c, key_e, C_VAL);
                JumpTable jt = { min_k, span, 0, targets };
                uint32_t jt_idx = proto_add_jtable(c->proto, jt);
                vm_cleanup_pop(vm, &cc_tgt); /* owned by c->proto->jtables now */
                proto_emit(c->proto, enc_u(OP_JMP_TABLE, jt_idx));
                c->stack_depth = saved_d;
                uint32_t *end_jumps = xmalloc((nclauses + 1u) * sizeof(uint32_t));
                CompCleanup cc_ej;
                vm_cleanup_push(vm, &cc_ej, end_jumps);
                uint32_t nej = 0;
                uint32_t def_pc = 0;
                bool set_def = false;
                clcur = cl_list;
                for (size_t ci = 0; ci < nclauses; ci++, clcur = as_pair(clcur)->cdr) {
                    Val cl = as_pair(clcur)->car;
                    Val chd = as_pair(cl)->car;
                    Val body = as_pair(cl)->cdr;
                    uint32_t body_pc = c->proto->code_len;
                    if (is_sym(chd) && (sym_id(chd) == ss->sym_else || sym_id(chd) == ss->t)) {
                        def_pc = body_pc;
                        set_def = true;
                    } else if (is_pair(chd)) {
                        Val dc = chd;
                        while (is_pair(dc)) {
                            uint32_t off = (uint32_t)(unbox_fix(as_pair(dc)->car) - min_k);
                            if (targets[off] == UINT32_MAX) targets[off] = body_pc;
                            dc = as_pair(dc)->cdr;
                        }
                    } else if (is_fix(chd)) {
                        uint32_t off = (uint32_t)(unbox_fix(chd) - min_k);
                        if (targets[off] == UINT32_MAX) targets[off] = body_pc;
                    }
                    c->stack_depth = saved_d;
                    compile_body(c, body, ctx);
                    if (!tail) end_jumps[nej++] = proto_emit(c->proto, enc_u(OP_JMP, 0));
                }
                if (set_def) compile_case_dead_clauses(c, clcur, saved_d);
                if (!set_def) {
                    def_pc = c->proto->code_len;
                    proto_emit(c->proto, enc_u(OP_NIL, 0));
                    comp_bump_depth(c, saved_d + 1);
                    if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
                }
                c->proto->jtables[jt_idx].default_pc = def_pc;
                for (uint32_t i = 0; i < span; i++) {
                    if (targets[i] == UINT32_MAX) targets[i] = def_pc;
                }
                uint32_t end_pc = c->proto->code_len;
                for (uint32_t i = 0; i < nej; i++) c->proto->code[end_jumps[i]] = enc_u(OP_JMP, end_pc);
                vm_cleanup_pop(vm, &cc_ej);
                free(end_jumps);
                if (!tail) c->stack_depth = saved_d + 1;
                return;
            }
            /* General case (symbols, strings, lists, arbitrary values) */
            compile_expr(c, key_e, C_VAL);
            /* Key sits on stack at saved_d during matching */
            uint32_t *end_jumps = NULL;
            uint32_t nej = 0, ejcap = 0;
            CompCleanup cc_ej;
            vm_cleanup_push(vm, &cc_ej, NULL);
            bool closed = false;
            clcur = cl_list;
            while (is_pair(clcur)) {
                Val cl = as_pair(clcur)->car;
                Val chd = as_pair(cl)->car;
                Val body = as_pair(cl)->cdr;
                if (is_sym(chd) && (sym_id(chd) == ss->sym_else || sym_id(chd) == ss->t)) {
                    proto_emit(c->proto, enc_u(OP_POP, 0));
                    c->stack_depth = saved_d;
                    compile_body(c, body, ctx);
                    compile_case_dead_clauses(c, as_pair(clcur)->cdr, saved_d);
                    closed = true;
                    break;
                }
                if (!is_nil(chd)) {
                    uint32_t cidx = proto_add_const(vm, c->proto, chd);
                    proto_emit(c->proto, enc_u(OP_CASE_MATCH, cidx));
                    comp_bump_depth(c, saved_d + 2);
                    uint32_t j_miss = proto_emit(c->proto, enc_u(OP_JMP_FALSE, 0));
                    proto_emit(c->proto, enc_u(OP_POP, 0)); /* pop key */
                    c->stack_depth = saved_d;
                    compile_body(c, body, ctx);
                    if (!tail) {
                        if (nej == ejcap) {
                            ejcap = ejcap ? ejcap * 2u : 8u;
                            end_jumps = xrealloc(end_jumps, ejcap * sizeof(uint32_t));
                            cc_ej.ptr = end_jumps;
                        }
                        end_jumps[nej++] = proto_emit(c->proto, enc_u(OP_JMP, 0));
                    }
                    c->proto->code[j_miss] = enc_u(OP_JMP_FALSE, c->proto->code_len);
                    c->stack_depth = saved_d + 1;
                }
                clcur = as_pair(clcur)->cdr;
            }
            if (!closed) {
                proto_emit(c->proto, enc_u(OP_POP, 0));
                c->stack_depth = saved_d;
                proto_emit(c->proto, enc_u(OP_NIL, 0));
                comp_bump_depth(c, saved_d + 1);
                if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            }
            uint32_t end_pc = c->proto->code_len;
            for (uint32_t i = 0; i < nej; i++) c->proto->code[end_jumps[i]] = enc_u(OP_JMP, end_pc);
            vm_cleanup_pop(vm, &cc_ej);
            free(end_jumps);
            if (!tail) c->stack_depth = saved_d + 1;
            return;
        }
        /* (progn ...) */
        if (hid == ss->sym_progn) { compile_body(c, args, ctx); return; }
        /* (values ...) */
        if (hid == ss->sym_values) {
            uint32_t n = 0;
            Val cur = args;
            while (is_pair(cur)) {
                compile_expr(c, as_pair(cur)->car, C_VAL);
                n++;
                cur = as_pair(cur)->cdr;
            }
            if (!is_nil(cur)) vm_errorf(vm, "Malformed values argument list");
            if (n == 0) {
                proto_emit(c->proto, enc_u(OP_NIL, 0));
                comp_bump_depth(c, c->stack_depth + 1);
            } else if (n > 1) {
                if (ctx == C_VAL) {
                    for (uint32_t i = 1; i < n; i++) proto_emit(c->proto, enc_u(OP_POP, 0));
                } else {
                    proto_emit(c->proto, enc_u(OP_VALUES, n));
                }
                c->stack_depth -= (n - 1);
            }
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (mv-let (vars...) producer body...) / (bind ...) */
        if (hid == ss->sym_mv_let || hid == ss->sym_bind) {
            if (!is_pair(args) || !is_pair(as_pair(args)->cdr) ||
                !is_pair(as_pair(as_pair(args)->cdr)->cdr)) {
                vm_errorf(vm, "%s requires vars, producer, and body", vm->syms[hid].name);
            }
            uint32_t saved_nloc = c->nlocals;
            uint32_t saved_d = c->stack_depth;
            Val vars = as_pair(args)->car;
            Val prod = as_pair(as_pair(args)->cdr)->car;
            Val body = as_pair(as_pair(args)->cdr)->cdr;
            uint32_t *vbuf = NULL;
            uint32_t nv = 0, vcap = 0;
            CompCleanup cc_v;
            vm_cleanup_push(vm, &cc_v, NULL);
            Val vc = vars;
            while (is_pair(vc)) {
                Val vs = as_pair(vc)->car;
                uint32_t vsid = s0_extract_lambda_or_bind_sym(
                    vm, vs, "Malformed bind/mv-let variable spec");
                for (uint32_t i = 0; i < nv; i++) {
                    if (vbuf[i] == vsid) {
                        vm_errorf(vm, "Duplicate variable %s in %s",
                                  vm->syms[vsid].name, vm->syms[hid].name);
                    }
                }
                if (nv == vcap) {
                    vcap = vcap ? vcap * 2u : 8u;
                    vbuf = xrealloc(vbuf, vcap * sizeof(uint32_t));
                    cc_v.ptr = vbuf;
                }
                vbuf[nv++] = vsid;
                vc = as_pair(vc)->cdr;
            }
            if (!is_nil(vc)) vm_errorf(vm, "Malformed %s vars", vm->syms[hid].name);
            compile_expr(c, prod, C_MV);
            proto_emit(c->proto, enc_u(OP_MV_UNPACK, nv));
            comp_bump_depth(c, saved_d + nv);
            for (uint32_t i = 0; i < nv; i++) comp_push_local(c, vbuf[i], (uint16_t)(saved_d + i));
            vm_cleanup_pop(vm, &cc_v);
            free(vbuf);
            compile_body(c, body, ctx);
            c->nlocals = saved_nloc;
            if (!tail) {
                if (nv > 0) proto_emit(c->proto, enc_u(OP_SLIDE, nv));
                c->stack_depth = saved_d + 1;
            }
            return;
        }
        /* (catch-return body...) */
        if (hid == ss->sym_catch_return) {
            uint32_t saved_d = c->stack_depth;
            uint32_t cp = proto_emit(c->proto, enc_u(OP_CATCH_PUSH, 0));
            compile_body(c, args, (ctx != C_VAL) ? C_MV : C_VAL); /* MUST be non-tail so catch frame stays active! */
            proto_emit(c->proto, enc_u(OP_CATCH_POP, 0));
            c->proto->code[cp] = enc_u(OP_CATCH_PUSH, c->proto->code_len);
            if (ctx == C_VAL) proto_emit(c->proto, enc_u(OP_UNWRAP_MV, 0));
            c->stack_depth = saved_d + 1;
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (return-val [expr]) */
        if (hid == ss->sym_return_val) {
            int64_t nargs = s0_list_len(args);
            if (nargs < 0) vm_errorf(vm, "Malformed return-val: improper argument list");
            if (nargs > 1) vm_errorf(vm, "return-val expects at most 1 arg");
            if (is_pair(args)) compile_expr(c, as_pair(args)->car, C_MV);
            else { proto_emit(c->proto, enc_u(OP_NIL, 0)); comp_bump_depth(c, c->stack_depth + 1); }
            proto_emit(c->proto, enc_u(OP_RETURN_VAL, 0));
            return;
        }
        /* (future expr) */
        if (hid == ss->sym_future) {
            if (!is_pair(args) || !is_nil(as_pair(args)->cdr)) vm_errorf(vm, "future expects 1 arg");
            Val body = alloc_pair(vm, as_pair(args)->car, VAL_NIL);
            Proto *sub = compile_fn_proto(c, "<future>", 8u, NULL, 0, body);
            uint32_t sidx = proto_add_subproto(c->proto, sub);
            proto_emit(c->proto, enc_u(OP_FUTURE, sidx));
            comp_bump_depth(c, c->stack_depth + 1);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (lambda (params...) [-> RetType] body...) */
        if (hid == ss->sym_lambda) {
            if (!is_pair(args) || !is_pair(as_pair(args)->cdr)) vm_errorf(vm, "lambda requires params and body");
            Val plist = as_pair(args)->car;
            Val body = as_pair(args)->cdr;
            uint32_t pbuf[64];
            uint32_t np = 0;
            bool has_rest;
            CompCleanup cc_par;
            vm_cleanup_push(vm, &cc_par, NULL);
            uint32_t *params = s0_parse_fn_params(vm, plist, "lambda", true, pbuf, 64, &cc_par, &np, &has_rest);
            if (is_pair(body) && is_sym(as_pair(body)->car) &&
                sym_id(as_pair(body)->car) == ss->sym_arrow) {
                if (!is_pair(as_pair(body)->cdr)) vm_errorf(vm, "lambda requires body after -> return type");
                Val ret_type = as_pair(as_pair(body)->cdr)->car;
                if (s0_type_is_unique(vm, ret_type)) {
                    vm_errorf(vm, "Type error: uniqueness annotation ! is not supported in lambda/bind");
                }
                if (!is_pair(as_pair(as_pair(body)->cdr)->cdr)) {
                    vm_errorf(vm, "lambda requires body after -> return type");
                }
                body = as_pair(as_pair(body)->cdr)->cdr;
            }
            Proto *sub = compile_fn_proto(c, "<lambda>", 8u, np ? params : NULL, (uint16_t)np, body);
            sub->has_rest = has_rest;
            vm_cleanup_pop(vm, &cc_par);
            if (params != pbuf) free(params);
            uint32_t sidx = proto_add_subproto(c->proto, sub);
            proto_emit(c->proto, enc_u(OP_CLOSURE, sidx));
            comp_bump_depth(c, c->stack_depth + 1);
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
        /* (def / defun / def- / defun-local name|(name tp1 ...) (params...) [-> T] [!eff] [(requires...)] body...) */
        if (hid == ss->sym_def || hid == ss->sym_defun ||
            hid == ss->sym_def_local || hid == ss->sym_defun_local) {
            if (!is_pair(args) ||
                !is_pair(as_pair(args)->cdr) || !is_pair(as_pair(as_pair(args)->cdr)->cdr)) {
                vm_errorf(vm, "%s requires name, params, and body", vm->syms[hid].name);
            }
            Val fn_hdr = as_pair(args)->car;
            uint32_t fn_sym;
            if (is_sym(fn_hdr)) {
                fn_sym = sym_id(fn_hdr);
            } else if (is_pair(fn_hdr) && is_sym(as_pair(fn_hdr)->car)) {
                s0_validate_tparams(vm, as_pair(fn_hdr)->cdr, vm->syms[hid].name, true);
                fn_sym = sym_id(as_pair(fn_hdr)->car);
            } else {
                vm_errorf(vm, "%s requires name, params, and body", vm->syms[hid].name);
            }
            if (s0_is_t18a_reserved_form(vm, fn_sym)) {
                vm_errorf(vm, "Cannot define function with reserved name %s", vm->syms[fn_sym].name);
            }
            Val plist = as_pair(as_pair(args)->cdr)->car;
            Val body = as_pair(as_pair(args)->cdr)->cdr;
            uint32_t pbuf[64];
            uint32_t np = 0;
            bool has_rest;
            CompCleanup cc_par;
            vm_cleanup_push(vm, &cc_par, NULL);
            uint32_t *params = s0_parse_fn_params(vm, plist, vm->syms[hid].name, false, pbuf, 64, &cc_par, &np, &has_rest);
            /* Strip optional return type (-> T), effect (!eff), and contracts */
            if (is_pair(body) && is_sym(as_pair(body)->car) &&
                sym_id(as_pair(body)->car) == ss->sym_arrow &&
                is_pair(as_pair(body)->cdr) && is_pair(as_pair(as_pair(body)->cdr)->cdr)) {
                body = as_pair(as_pair(body)->cdr)->cdr;
            }
            if (is_pair(body) && is_pair(as_pair(body)->cdr)) {
                if (s0_is_eff_clause(vm, as_pair(body)->car)) body = as_pair(body)->cdr;
            }
            while (is_pair(body) && is_pair(as_pair(body)->cdr) && is_pair(as_pair(body)->car)) {
                Val ch = as_pair(as_pair(body)->car)->car;
                if (is_sym(ch) &&
                    (sym_id(ch) == ss->sym_requires || sym_id(ch) == ss->sym_ensures ||
                     sym_id(ch) == ss->sym_decreases)) {
                    body = as_pair(body)->cdr;
                } else break;
            }
            Proto *sub = compile_fn_proto(c, vm->syms[fn_sym].name, vm->syms[fn_sym].len,
                                          np ? params : NULL, (uint16_t)np, body);
            sub->has_rest = has_rest;
            vm_cleanup_pop(vm, &cc_par);
            if (params != pbuf) free(params);
            uint32_t sidx = proto_add_subproto(c->proto, sub);
            proto_emit(c->proto, enc_u(OP_CLOSURE, sidx));
            comp_bump_depth(c, c->stack_depth + 1);
            proto_emit(c->proto, enc_u(OP_DEF_GLOBAL, fn_sym));
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
    }
    /* Normal function call (with guarded super-op fast path for unshadowed builtins) */
    uint32_t argc = 0;
    Val ac = args;
    while (is_pair(ac)) { argc++; ac = as_pair(ac)->cdr; }
    if (!is_nil(ac)) vm_errorf(vm, "Malformed call argument list");
    /* Native masks a bigint LITERAL shift count to its low 6 bits (two's complement); a dynamic bigint count raises.
       Capture head before evaluating arg0 so arg0 rebinding fxshl/fxshr does not alter the callee, and carry ctx
       explicitly (0=C_VAL, 1=C_MV, 2=C_TAIL) so fallback preserves exact single/multi-value and tail semantics. */
    if (is_sym(head) && argc == 2 && is_obj_kind(as_pair(as_pair(args)->cdr)->car, OBJ_BIGINT)) {
        uint32_t hid = sym_id(head);
        if (comp_resolve_local(c, hid) < 0 && comp_resolve_upval(c, hid) < 0 && is_builtin(vm->globals[hid]) &&
            (builtin_id(vm->globals[hid]) == B_FXSHL || builtin_id(vm->globals[hid]) == B_FXSHR)) {
            compile_expr_val(c, head);
            compile_expr_val(c, as_pair(args)->car);
            compile_const(c, as_pair(as_pair(args)->cdr)->car);
            uint32_t mode = tail ? 2u : (ctx == C_MV ? 1u : 0u);
            proto_emit(c->proto, enc_u(OP_SHIFT_BIGLIT, mode));
            c->stack_depth -= 2;
            if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
            return;
        }
    }
    if (ctx != C_MV && is_sym(head) && vm->builtins_pristine && (argc == 1 || argc == 2)) {
        uint32_t hid = sym_id(head);
        if (hid < 0x800000u && comp_resolve_local(c, hid) < 0 && comp_resolve_upval(c, hid) < 0 &&
            is_builtin(vm->globals[hid])) {
            static const uint8_t k_fast1[B_COUNT] = {
                [B_CAR]=OP_FAST_CAR, [B_CDR]=OP_FAST_CDR, [B_CADR]=OP_FAST_CADR, [B_NULL]=OP_FAST_NULL,
                [B_NOT]=OP_FAST_NULL, [B_PAIRP]=OP_FAST_PAIRP, [B_SYMBOLP]=OP_FAST_SYMBOLP,
                [B_STRINGP]=OP_FAST_STRINGP, [B_VECP]=OP_FAST_VECP, [B_NUMBERP]=OP_FAST_NUMBERP,
                [B_F64P]=OP_FAST_F64P, [B_LEN]=OP_FAST_LEN, [B_STR]=OP_FAST_STR, [B_VEC_LEN]=OP_FAST_VEC_LEN
            };
            static const uint8_t k_fast2[B_COUNT] = {
                [B_CONS]=OP_FAST_CONS, [B_EQ]=OP_FAST_EQ, [B_EQUAL]=OP_FAST_EQUAL, [B_NTH]=OP_FAST_NTH,
                [B_FX_ADD]=OP_FAST_FX_ADD, [B_FX_SUB]=OP_FAST_FX_SUB, [B_FX_EQ]=OP_FAST_FX_EQ,
                [B_FX_LT]=OP_FAST_FX_LT, [B_FX_GT]=OP_FAST_FX_GT, [B_FX_LE]=OP_FAST_FX_LE,
                [B_FX_GE]=OP_FAST_FX_GE, [B_FXAND]=OP_FAST_FXAND, [B_FXOR]=OP_FAST_FXOR,
                [B_FXSHL]=OP_FAST_FXSHL, [B_ADD]=OP_FAST_ADD2, [B_SUB]=OP_FAST_SUB2, [B_AT]=OP_FAST_AT,
                [B_VEC_REF]=OP_FAST_VEC_REF, [B_I64V_REF]=OP_FAST_I64V_REF,
                [B_CHAR_CODE_AT]=OP_FAST_CHAR_CODE_AT, [B_MAP_GET]=OP_FAST_MAP_GET, [B_MAP_HAS]=OP_FAST_MAP_HAS
            };
            OpCode fast_op = (OpCode)((argc == 1 ? k_fast1 : k_fast2)[builtin_id(vm->globals[hid])]);
            if (fast_op != OP_NIL) {
                bool args_safe = true;
                for (ac = args; is_pair(ac); ac = as_pair(ac)->cdr) {
                    if (!s0_expr_no_call(ss, as_pair(ac)->car, 0)) { args_safe = false; break; }
                }
                if (args_safe) {
                    for (ac = args; is_pair(ac); ac = as_pair(ac)->cdr) compile_expr_val(c, as_pair(ac)->car);
                    proto_emit(c->proto, enc_u(fast_op, hid | (tail ? 0x800000u : 0u)));
                    if (argc == 2) c->stack_depth--;
                    if (tail) proto_emit(c->proto, enc_u(OP_RET, 0));
                    return;
                }
            }
        }
    }
    compile_expr_val(c, head);
    ac = args;
    while (is_pair(ac)) { compile_expr_val(c, as_pair(ac)->car); ac = as_pair(ac)->cdr; }
    if (tail) {
        proto_emit(c->proto, enc_u(OP_TAILCALL, argc));
    } else {
        proto_emit(c->proto, enc_u((ctx == C_MV) ? OP_CALL_MV : OP_CALL, argc));
        c->stack_depth -= argc;
    }
}

/* =========================================================================
 * 12. Builtin Implementations
 * ========================================================================= */

static Val vm_call(VM *vm, Val fn, const Val *args, uint32_t argc);
static Val vm_eval_top(VM *vm, Val form);
static void vm_init(VM *vm, bool gc_stress);
static void vm_destroy(VM *vm);

static inline Val unwrap_mv(Val v) {
    if (is_obj_kind(v, OBJ_MV)) { ObjMV *mv = (ObjMV *)as_obj(v); return mv->count > 0 ? mv->vals[0] : VAL_NIL; }
    return v;
}

/* (map-fold fn init m): unordered HAMT traversal invoking (fn acc k v) on every leaf entry.
   The caller roots fn, m (keeping all HAMT nodes alive in mark-and-sweep GC), and acc at acc_slot. */
static void map_fold_node(VM *vm, Val node, Val fn, size_t acc_slot) {
    ObjHdr *o = as_obj(node);
    if (o->kind == OBJ_HLEAF) {
        ObjHLeaf *lf = (ObjHLeaf *)o;
        for (uint32_t i = 0; i < lf->count; i++) {
            Val call_a[3] = { vm->roots[acc_slot], lf->kv[i * 2u], lf->kv[i * 2u + 1u] };
            vm->roots[acc_slot] = unwrap_mv(vm_call(vm, fn, call_a, 3));
        }
    } else {
        ObjHBranch *br = (ObjHBranch *)o;
        int n = __builtin_popcount(br->bitmap);
        for (int i = 0; i < n; i++) map_fold_node(vm, br->children[i], fn, acc_slot);
    }
}

/* src heap Val -> clone map for vm_clone_val (open addressing; a heap Val is never 0, the empty marker). */
typedef struct {
    Val *keys;
    Val *vals;
    size_t cap, n;
} ValMemo;

static bool vmemo_get(const ValMemo *m, Val k, Val *out) {
    if (m->cap == 0) return false;
    size_t mask = m->cap - 1u;
    size_t i = (size_t)mix64(k) & mask;
    while (m->keys[i] != 0) {
        if (m->keys[i] == k) { *out = m->vals[i]; return true; }
        i = (i + 1u) & mask;
    }
    return false;
}

static void vmemo_put(ValMemo *m, Val k, Val v) {
    if ((m->n + 1u) * 2u > m->cap) {
        size_t nc = m->cap ? m->cap * 2u : 256u;
        Val *nk = xcalloc(nc, sizeof(Val));
        Val *nv = xmalloc(nc * sizeof(Val));
        for (size_t i = 0; i < m->cap; i++) {
            if (m->keys[i] == 0) continue;
            size_t j = (size_t)mix64(m->keys[i]) & (nc - 1u);
            while (nk[j] != 0) j = (j + 1u) & (nc - 1u);
            nk[j] = m->keys[i];
            nv[j] = m->vals[i];
        }
        free(m->keys);
        free(m->vals);
        m->keys = nk;
        m->vals = nv;
        m->cap = nc;
    }
    size_t mask = m->cap - 1u;
    size_t i = (size_t)mix64(k) & mask;
    while (m->keys[i] != 0) {
        if (m->keys[i] == k) { m->vals[i] = v; return; }
        i = (i + 1u) & mask;
    }
    m->keys[i] = k;
    m->vals[i] = v;
    m->n++;
}

/* Deep-copies a data value between VMs (sandbox arguments in, results out). Each distinct src object is
   cloned once and shared (memoized), preserving eq-identity like native and keeping a small DAG (e.g.
   2^26 paths over 26 pairs) linear instead of exploding into the unbounded destination VM. */
static bool vm_clone_val(VM *dst, VM *src, Val root_v, Val *out, char *err, size_t err_cap) {
    if (is_obj_kind(root_v, OBJ_VTREE)) { snprintf(err, err_cap, "Unsupported value across xa-jit-sandbox boundary"); return false; }
    enum { CF_EVAL = 0, CF_CONS = 1, CF_VEC = 2, CF_MAP = 3, CF_I64VEC = 4, CF_VTREE = 5 };
    typedef struct { uint8_t kind; size_t aux; Val v; } CFrame;
    CFrame cf_sbuf[64];
    CFrame *cf = cf_sbuf;
    size_t ctop = 0, ccap = 64;
    Val v_sbuf[64];
    Val *vs = v_sbuf;
    size_t vtop = 0, vcap = 64;
    ValMemo memo = { NULL, NULL, 0, 0 };
    #define CF_PUSH(k_in, aux_in, val_in) do { \
        if (ctop == ccap) { \
            size_t nc = ccap * 2u; \
            CFrame *nf = xmalloc(nc * sizeof(CFrame)); \
            memcpy(nf, cf, ctop * sizeof(CFrame)); \
            if (cf != cf_sbuf) free(cf); \
            cf = nf; ccap = nc; \
        } \
        cf[ctop++] = (CFrame){ (uint8_t)(k_in), (aux_in), (val_in) }; \
    } while (0)
    #define VS_PUSH(val_in) do { \
        if (vtop == vcap) { \
            size_t nc = vcap * 2u; \
            Val *nv = xmalloc(nc * sizeof(Val)); \
            memcpy(nv, vs, vtop * sizeof(Val)); \
            if (vs != v_sbuf) free(vs); \
            vs = nv; vcap = nc; \
        } \
        vs[vtop++] = (val_in); \
    } while (0)
    CF_PUSH(CF_EVAL, 0, root_v);
    bool ok = true;
    while (ctop > 0) {
        CFrame fr = cf[--ctop];
        if (fr.kind == CF_CONS) {
            Val d = vs[--vtop];
            Val a = vs[--vtop];
            Val np = alloc_pair(dst, a, d);
            vmemo_put(&memo, fr.v, np);
            VS_PUSH(np);
            continue;
        }
        if (fr.kind == CF_VEC) {
            size_t n = fr.aux;
            vtop -= n;
            Val vec = make_vec_raw(dst, n);
            if (n > 0) memcpy(((ObjVec *)as_obj(vec))->elems, vs + vtop, n * sizeof(Val));
            vmemo_put(&memo, fr.v, vec);
            VS_PUSH(vec);
            continue;
        }
        if (fr.kind == CF_MAP) {
            size_t cnt = fr.aux;
            size_t base = vtop - cnt * 2u;
            Val m = dst->empty_map;
            for (size_t i = 0; i < cnt; i++) {
                m = map_put_val(dst, (ObjMap *)as_obj(m), vs[base + i * 2u], vs[base + i * 2u + 1u]);
            }
            vtop = base;
            vmemo_put(&memo, fr.v, m);
            VS_PUSH(m);
            continue;
        }
        if (fr.kind == CF_VTREE) {
            size_t n = fr.aux; vtop -= n;
            ObjVTree *nt = alloc_obj(dst, OBJ_VTREE, sizeof(ObjVTree) + n * sizeof(Val));
            nt->count = (uint32_t)n; memcpy(nt->slots, vs + vtop, n * sizeof(Val));
            Val vt = make_obj_val(nt); vmemo_put(&memo, fr.v, vt); VS_PUSH(vt); continue;
        }
        if (fr.kind == CF_I64VEC) {
            ObjI64Vec *siv = (ObjI64Vec *)as_obj(fr.v), *niv;
            if (fr.aux == 0) {
                vtop -= siv->len; niv = alloc_obj(dst, OBJ_I64VEC, sizeof(ObjI64Vec) + siv->len * sizeof(Val));
                niv->len = siv->len; niv->root = VAL_NIL; niv->shift = 0; memcpy(niv->elems, vs + vtop, siv->len * sizeof(Val));
            } else {
                Val crt = vs[--vtop]; niv = alloc_obj(dst, OBJ_I64VEC, sizeof(ObjI64Vec));
                niv->len = siv->len; niv->root = crt; niv->shift = siv->shift;
            }
            Val ivv = make_obj_val(niv); vmemo_put(&memo, fr.v, ivv); VS_PUSH(ivv); continue;
        }
        Val v = fr.v;
        Val hit = VAL_NIL;
        if ((is_pair(v) || is_obj(v)) && vmemo_get(&memo, v, &hit)) {
            /* DFS order finishes a shared node before its next visit (data is acyclic) */
            VS_PUSH(hit);
            continue;
        }
        if (is_nil(v) || is_fix(v)) {
            VS_PUSH(v);
        } else if (is_sym(v)) {
            SymEntry *se = &src->syms[sym_id(v)];
            VS_PUSH(make_sym(intern_sym_n(dst, se->name, se->len)));
        } else if (is_pair(v)) {
            Pair *p = as_pair(v);
            CF_PUSH(CF_CONS, 0, v);
            CF_PUSH(CF_EVAL, 0, p->cdr);
            CF_PUSH(CF_EVAL, 0, p->car);
        } else if (is_obj(v)) {
            ObjHdr *o = as_obj(v);
            Val leaf = VAL_UNDEF;
            switch ((ObjKind)o->kind) {
            case OBJ_STR: {
                ObjStr *s = (ObjStr *)o;
                leaf = make_str_n(dst, s->data, s->len);
                break;
            }
            case OBJ_BIGINT: {
                ObjBigInt *bi = (ObjBigInt *)o;
                leaf = bigint_normalize(dst, bi->sign, bi->limbs, bi->nlimbs);
                break;
            }
            case OBJ_F64:
                leaf = make_f64(dst, ((ObjF64 *)o)->d);
                break;
            case OBJ_I64VEC: {
                ObjI64Vec *iv = (ObjI64Vec *)o;
                if (iv->len == 0) { leaf = dst->empty_i64vec; }
                else if (is_nil(iv->root)) { CF_PUSH(CF_I64VEC, 0, v); for (size_t i = iv->len; i > 0; i--) CF_PUSH(CF_EVAL, 0, iv->elems[i - 1u]); }
                else { CF_PUSH(CF_I64VEC, 1, v); CF_PUSH(CF_EVAL, 0, iv->root); }
                break;
            }
            case OBJ_VTREE: {
                ObjVTree *vt = (ObjVTree *)o;
                CF_PUSH(CF_VTREE, vt->count, v);
                for (uint32_t i = vt->count; i > 0; i--) CF_PUSH(CF_EVAL, 0, vt->slots[i - 1u]);
                break;
            }
            case OBJ_VEC: {
                ObjVec *ov = (ObjVec *)o;
                if (ov->len == 0) {
                    leaf = dst->empty_vec;
                } else {
                    CF_PUSH(CF_VEC, ov->len, v);
                    for (size_t i = ov->len; i > 0; i--) CF_PUSH(CF_EVAL, 0, ov->elems[i - 1]);
                }
                break;
            }
            case OBJ_MAP: {
                ObjMap *m = (ObjMap *)o;
                if (is_nil(m->root) || m->len == 0) {
                    leaf = dst->empty_map;
                } else {
                    size_t map_slot = ctop;
                    CF_PUSH(CF_MAP, 0, v);
                    Val hbuf[64];
                    Val *hstk = hbuf;
                    size_t htop = 0, hcap = 64;
                    hstk[htop++] = m->root;
                    size_t kv_cnt = 0;
                    while (htop > 0) {
                        Val node = hstk[--htop];
                        ObjHdr *no = as_obj(node);
                        if (no->kind == OBJ_HLEAF) {
                            ObjHLeaf *lf = (ObjHLeaf *)no;
                            for (uint32_t i = 0; i < lf->count; i++) {
                                CF_PUSH(CF_EVAL, 0, lf->kv[i * 2u + 1u]);
                                CF_PUSH(CF_EVAL, 0, lf->kv[i * 2u]);
                                kv_cnt++;
                            }
                        } else {
                            ObjHBranch *br = (ObjHBranch *)no;
                            int nc = __builtin_popcount(br->bitmap);
                            for (int i = 0; i < nc; i++) {
                                if (htop == hcap) {
                                    size_t ncap = hcap * 2u;
                                    Val *nh = xmalloc(ncap * sizeof(Val));
                                    memcpy(nh, hstk, htop * sizeof(Val));
                                    if (hstk != hbuf) free(hstk);
                                    hstk = nh; hcap = ncap;
                                }
                                hstk[htop++] = br->children[i];
                            }
                        }
                    }
                    if (hstk != hbuf) free(hstk);
                    cf[map_slot].aux = kv_cnt;
                }
                break;
            }
            default:
                snprintf(err, err_cap, "Unsupported value across xa-jit-sandbox boundary");
                ok = false;
                break;
            }
            if (!ok) break;
            if (leaf != VAL_UNDEF) { vmemo_put(&memo, v, leaf); VS_PUSH(leaf); }
        } else {
            snprintf(err, err_cap, "Unsupported non-data value across xa-jit-sandbox boundary");
            ok = false;
            break;
        }
    }
    #undef CF_PUSH
    #undef VS_PUSH
    if (ok) *out = (vtop > 0) ? vs[vtop - 1] : VAL_NIL;
    if (cf != cf_sbuf) free(cf);
    if (vs != v_sbuf) free(vs);
    free(memo.keys);
    free(memo.vals);
    return ok;
}

static bool s0_has_defmacro_p(VM *vm, Val forms) {
    typedef struct { Val v; int qd; uint8_t top; } DItem;
    DItem sbuf[64];
    DItem *stk = sbuf;
    size_t top = 0, cap = 64;
    Val tdbuf[16];
    Val *tdecls = tdbuf;
    size_t ntdecls = 0, tdcap = 16;
    bool defines_type = false;
    SpecialSyms *ss = &vm->sp_syms;
    #define DPUSH_T(val_in, qd_in, top_in) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            DItem *ns = xmalloc(nc * sizeof(DItem)); \
            memcpy(ns, stk, top * sizeof(DItem)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (DItem){ (val_in), (qd_in), (uint8_t)(top_in) }; \
    } while (0)
    #define DPUSH(val_in, qd_in) DPUSH_T((val_in), (qd_in), 0)
    #define DPUSH_ELEMS_T(list_in, qd_in, top_in) do { \
        Val _c = (list_in); \
        while (is_pair(_c)) { \
            DPUSH_T(as_pair(_c)->car, (qd_in), (top_in)); \
            _c = as_pair(_c)->cdr; \
        } \
    } while (0)
    #define DPUSH_ELEMS(list_in, qd_in) DPUSH_ELEMS_T((list_in), (qd_in), 0)
    DPUSH_ELEMS_T(forms, 0, 1);
    bool found = false;
    while (top > 0) {
        DItem it = stk[--top];
        Val x = it.v;
        int qd = it.qd;
        if (qd == 0) {
            if (!is_pair(x)) continue; /* atoms & literal #(...) vectors are data */
            Val hd = as_pair(x)->car;
            Val tl = as_pair(x)->cdr;
            if (is_sym(hd)) {
                uint32_t hid = sym_id(hd);
                if (hid == ss->sym_defmacro) { found = true; break; }
                if (hid == ss->quote || hid == ss->sym_xa_vec_lit) continue;
                if (it.top && hid == ss->sym_progn) { DPUSH_ELEMS_T(tl, 0, 1); continue; }
                if (it.top && hid == ss->sym_type && !defines_type) {
                    if (ntdecls == tdcap) {
                        size_t nc = tdcap * 2u;
                        Val *nt = xmalloc(nc * sizeof(Val));
                        memcpy(nt, tdecls, ntdecls * sizeof(Val));
                        if (tdecls != tdbuf) free(tdecls);
                        tdecls = nt; tdcap = nc;
                    }
                    tdecls[ntdecls++] = tl;
                    continue;
                }
                if (hid == ss->sym_quasiquote && is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                    DPUSH(as_pair(tl)->car, 1);
                    continue;
                }
                if (hid == ss->sym_def || hid == ss->sym_defun ||
                    hid == ss->sym_def_local || hid == ss->sym_defun_local) {
                    if (is_pair(tl)) {
                        Val fhdr = as_pair(tl)->car;
                        Val fsym = is_pair(fhdr) ? as_pair(fhdr)->car : fhdr;
                        if (is_sym(fsym) && sym_id(fsym) == ss->sym_type && !defines_type) {
                            defines_type = true;
                            for (size_t di = 0; di < ntdecls; di++) DPUSH_ELEMS(tdecls[di], 0);
                            ntdecls = 0;
                        }
                    }
                    if (is_pair(tl) && is_pair(as_pair(tl)->cdr)) {
                        Val rest = as_pair(as_pair(tl)->cdr)->cdr;
                        if (is_pair(rest) && is_sym(as_pair(rest)->car) &&
                            sym_id(as_pair(rest)->car) == ss->sym_arrow &&
                            is_pair(as_pair(rest)->cdr) && is_pair(as_pair(as_pair(rest)->cdr)->cdr)) {
                            rest = as_pair(as_pair(rest)->cdr)->cdr;
                        }
                        if (is_pair(rest) && is_pair(as_pair(rest)->cdr)) {
                            if (s0_is_eff_clause(vm, as_pair(rest)->car)) rest = as_pair(rest)->cdr;
                        }
                        DPUSH_ELEMS(rest, 0);
                    }
                    continue;
                }
                if (hid == ss->sym_lambda) {
                    if (is_pair(tl)) {
                        Val rest = as_pair(tl)->cdr;
                        if (is_pair(rest) && is_sym(as_pair(rest)->car) &&
                            sym_id(as_pair(rest)->car) == ss->sym_arrow &&
                            is_pair(as_pair(rest)->cdr) && is_pair(as_pair(as_pair(rest)->cdr)->cdr)) {
                            rest = as_pair(as_pair(rest)->cdr)->cdr;
                        }
                        DPUSH_ELEMS(rest, 0);
                    }
                    continue;
                }
                if (hid == ss->sym_bind || hid == ss->sym_mv_let) {
                    if (is_pair(tl)) DPUSH_ELEMS(as_pair(tl)->cdr, 0);
                    continue;
                }
                if (hid == ss->sym_let || hid == ss->sym_let_star || hid == ss->sym_par_let) {
                    if (is_pair(tl)) {
                        Val bc = as_pair(tl)->car;
                        while (is_pair(bc)) {
                            Val b = as_pair(bc)->car;
                            if (is_pair(b) && is_pair(as_pair(b)->cdr)) DPUSH(as_pair(as_pair(b)->cdr)->car, 0);
                            bc = as_pair(bc)->cdr;
                        }
                        DPUSH_ELEMS(as_pair(tl)->cdr, 0);
                    }
                    continue;
                }
                if (hid == ss->sym_case) {
                    if (is_pair(tl)) {
                        DPUSH(as_pair(tl)->car, 0);
                        Val clc = as_pair(tl)->cdr;
                        while (is_pair(clc)) {
                            Val cl = as_pair(clc)->car;
                            if (is_pair(cl)) DPUSH_ELEMS(as_pair(cl)->cdr, 0);
                            clc = as_pair(clc)->cdr;
                        }
                    }
                    continue;
                }
                if (hid == ss->sym_cond) {
                    Val clc = tl;
                    while (is_pair(clc)) {
                        Val cl = as_pair(clc)->car;
                        if (is_pair(cl)) DPUSH_ELEMS(cl, 0);
                        clc = as_pair(clc)->cdr;
                    }
                    continue;
                }
                if (hid == ss->sym_thread_last) {
                    if (is_pair(tl)) {
                        DPUSH(as_pair(tl)->car, 0);
                        Val sc = as_pair(tl)->cdr;
                        while (is_pair(sc)) {
                            Val st = as_pair(sc)->car;
                            if (is_pair(st)) {
                                if (is_sym(as_pair(st)->car)) DPUSH_ELEMS(as_pair(st)->cdr, 0);
                                else DPUSH_ELEMS(st, 0);
                            }
                            sc = as_pair(sc)->cdr;
                        }
                    }
                    continue;
                }
                DPUSH_ELEMS(tl, 0);
            } else {
                DPUSH(hd, 0);
                DPUSH_ELEMS(tl, 0);
            }
        } else {
            /* Inside quasiquote template (qd > 0) */
            if (is_obj_kind(x, OBJ_VEC)) {
                ObjVec *ov = (ObjVec *)as_obj(x);
                for (size_t i = 0; i < ov->len; i++) DPUSH(ov->elems[i], qd);
            } else if (is_pair(x)) {
                Val hd = as_pair(x)->car;
                Val tl = as_pair(x)->cdr;
                if (is_sym(hd)) {
                    uint32_t hid = sym_id(hd);
                    if (qd == 1 && hid == ss->sym_xa_vec_lit) { DPUSH_ELEMS(tl, 1); continue; }
                    if ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing) &&
                        is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                        DPUSH(as_pair(tl)->car, qd - 1);
                        continue;
                    }
                    if (hid == ss->sym_quasiquote && is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                        DPUSH(as_pair(tl)->car, qd + 1);
                        continue;
                    }
                }
                Val cur = x;
                while (is_pair(cur)) {
                    if (cur != x && is_sym(as_pair(cur)->car)) {
                        uint32_t hid = sym_id(as_pair(cur)->car);
                        Val ctl = as_pair(cur)->cdr;
                        if ((qd == 1 && hid == ss->sym_xa_vec_lit) ||
                            ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing ||
                              hid == ss->sym_quasiquote) &&
                             is_pair(ctl) && is_nil(as_pair(ctl)->cdr))) {
                            DPUSH(cur, qd);
                            cur = VAL_NIL;
                            break;
                        }
                    }
                    DPUSH(as_pair(cur)->car, qd);
                    cur = as_pair(cur)->cdr;
                }
                if (!is_nil(cur)) DPUSH(cur, qd);
            }
        }
    }
    #undef DPUSH_ELEMS
    #undef DPUSH_ELEMS_T
    #undef DPUSH
    #undef DPUSH_T
    if (tdecls != tdbuf) free(tdecls);
    if (stk != sbuf) free(stk);
    return found;
}

static bool s0_apply_sandbox_caps(VM *sb, const char *caps, size_t len, char *err, size_t err_cap) {
    /* Default-deny: strip ALL impure/sandbox-escape builtins first */
    static const char *const imp_names[] = {
        "read-file", "mmap-file", "write-file", "read-line",
        "cli-args", "print", "print-err", "xa-try", "xa-jit-sandbox", "xa-jit-sandbox-stats"
    };
    for (size_t i = 0; i < sizeof(imp_names) / sizeof(imp_names[0]); i++) {
        sb->globals[intern_sym(sb, imp_names[i])] = VAL_UNDEF;
    }
    if (len == 0) {
        snprintf(err, err_cap, "Invalid empty sandbox capabilities (use \"none\" for pure sandbox)");
        return false;
    }
    bool allow_stdio = false, allow_fs_ro = false, allow_fs_rw = false;
    bool saw_none = false, saw_other = false;
    size_t i = 0, ntok = 0;
    while (i < len) {
        while (i < len && (caps[i] == ',' || caps[i] == ' ' || caps[i] == '\t')) i++;
        if (i >= len) break;
        size_t st = i;
        while (i < len && caps[i] != ',' && caps[i] != ' ' && caps[i] != '\t') i++;
        size_t tlen = i - st;
        const char *tok = caps + st;
        ntok++;
        if (tlen == 4 && memcmp(tok, "none", 4) == 0) {
            saw_none = true;
        } else if (tlen == 5 && memcmp(tok, "stdio", 5) == 0) {
            allow_stdio = true; saw_other = true;
        } else if (tlen == 5 && memcmp(tok, "fs-ro", 5) == 0) {
            allow_fs_ro = true; saw_other = true;
        } else if (tlen == 5 && memcmp(tok, "fs-rw", 5) == 0) {
            allow_fs_ro = true; allow_fs_rw = true; saw_other = true;
        } else if (tlen == 3 && memcmp(tok, "all", 3) == 0) {
            allow_stdio = true; allow_fs_ro = true; allow_fs_rw = true; saw_other = true;
        } else {
            int tl = (tlen > 64u) ? 64 : (int)tlen;
            snprintf(err, err_cap, "Unknown or disallowed sandbox capability: %.*s", tl, tok);
            return false;
        }
    }
    if (ntok == 0 || (saw_none && saw_other)) {
        snprintf(err, err_cap, "Invalid sandbox capability specification");
        return false;
    }
    if (allow_stdio) {
        sb->globals[intern_sym(sb, "print")] = make_builtin(B_PRINT);
        sb->globals[intern_sym(sb, "print-err")] = make_builtin(B_PRINT_ERR);
        sb->globals[intern_sym(sb, "read-line")] = make_builtin(B_READ_LINE);
        sb->globals[intern_sym(sb, "cli-args")] = make_builtin(B_CLI_ARGS);
    }
    if (allow_fs_ro) {
        sb->globals[intern_sym(sb, "read-file")] = make_builtin(B_READ_FILE);
        sb->globals[intern_sym(sb, "mmap-file")] = make_builtin(B_MMAP_FILE);
    }
    if (allow_fs_rw) sb->globals[intern_sym(sb, "write-file")] = make_builtin(B_WRITE_FILE);
    return true;
}

static Val exec_sandbox_vm(VM *parent, VM *sb, Val sb_forms,
                           const char *fn_name, size_t fn_len,
                           const Val *sb_call_args, uint32_t sb_argc,
                           size_t sb_mem_limit) {
    TrapFrame sb_tf;
    vm_trap_push(sb, &sb_tf);
    int code = setjmp(sb_tf.env);
    if (code == 0) {
        sb->mem_limit = sb_mem_limit;
        sb->total_alloc_bytes = 0;
        /* memoized cloning keeps shared forms shared: bound the code as a tree before any walker sees it */
        if (!s0_tree_within(sb_forms, S0_MAX_CODE_NODES)) vm_errorf(sb, "Sandbox memory limit exceeded");
        if (s0_has_defmacro_p(sb, sb_forms)) vm_errorf(sb, "defmacro is not allowed inside xa-jit-sandbox");
        size_t sb_rsave = sb->root_top;
        size_t sb_todo_slot = sb->root_top;
        Val todo = sb_forms;
        root_push(sb, todo);
        while (is_pair(todo)) {
            Val form = as_pair(todo)->car;
            todo = as_pair(todo)->cdr;
            sb->roots[sb_todo_slot] = todo;
            if (is_pair(form) && is_sym(as_pair(form)->car) &&
                sym_id(as_pair(form)->car) == sb->sp_syms.sym_progn) {
                Val sc = as_pair(form)->cdr;
                size_t sub_start = sb->root_top;
                while (is_pair(sc)) { root_push(sb, as_pair(sc)->car); sc = as_pair(sc)->cdr; }
                if (!is_nil(sc)) { sb->root_top = sub_start; vm_errorf(sb, "Malformed top-level progn"); }
                for (size_t k = sb->root_top; k > sub_start; k--) todo = alloc_pair(sb, sb->roots[k - 1], todo);
                sb->root_top = sub_start;
                sb->roots[sb_todo_slot] = todo;
                continue;
            }
            vm_eval_top(sb, form);
        }
        sb->root_top = sb_rsave;
        uint32_t fn_sid = intern_sym_n(sb, fn_name, fn_len);
        Val fn_obj = sb->globals[fn_sid];
        if (fn_obj == VAL_UNDEF || (!is_obj_kind(fn_obj, OBJ_CLO) && !is_builtin(fn_obj))) {
            int fl = (fn_len > 256u) ? 256 : (int)fn_len;
            vm_errorf(sb, "Unknown sandbox function: %.*s", fl, fn_name);
        }
        Val sb_res = unwrap_mv(vm_call(sb, fn_obj, sb_call_args, sb_argc));
        vm_trap_pop(sb, &sb_tf);
        char cerr[256];
        Val parent_res = VAL_NIL;
        bool cloned = vm_clone_val(parent, sb, sb_res, &parent_res, cerr, sizeof(cerr));
        Val vec = make_vec_raw(parent, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        if (!cloned) {
            ov->elems[0] = make_sym(parent->sp_syms.sym_err);
            ov->elems[1] = make_str(parent, cerr);
        } else {
            ov->elems[0] = make_sym(parent->sp_syms.sym_ok);
            ov->elems[1] = parent_res;
        }
        return vec;
    } else {
        char emsg[2048];
        if (code == JMP_RETURN) {
            snprintf(emsg, sizeof(emsg), "return-val outside catch-return");
        } else {
            snprintf(emsg, sizeof(emsg), "%s", sb->err_msg);
        }
        vm_trap_pop(sb, &sb_tf);
        Val vec = make_vec_raw(parent, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        ov->elems[0] = make_sym(parent->sp_syms.sym_err);
        ov->elems[1] = make_str(parent, emsg);
        return vec;
    }
}

static Val builtin_xa_jit_sandbox(VM *vm, const Val *a, uint32_t argc) __attribute__((noinline));
static Val builtin_xa_jit_sandbox(VM *vm, const Val *a, uint32_t argc) {
    if (argc != 6) vm_errorf(vm, "xa-jit-sandbox expects 6 args");
    if (vm->in_sandbox || vm->xa_try_depth > 0) vm_errorf(vm, "Nested sandbox calls are not allowed");
    if (!is_obj_kind(a[1], OBJ_STR)) vm_errorf(vm, "xa-jit-sandbox expects string function name");
    /* Caps are a string spec or a vector. The compiler's defmacro expander passes `(xa-macro-scratch-caps)`, the
       1-slot vector #(xa-macro-scratch) (src/xa_comp_traits.aln), and the native runtime (rt_sb_parse_caps) and
       xa-parse-caps-spec read any vector as "none". Stage-0 maps a vector to the pure "none" sandbox the same way:
       it only ever drops capabilities, never grants them. */
    const char *caps_data = "none";
    size_t caps_len = 4;
    if (is_obj_kind(a[3], OBJ_STR)) {
        caps_data = ((ObjStr *)as_obj(a[3]))->data;
        caps_len = ((ObjStr *)as_obj(a[3]))->len;
    } else if (!is_obj_kind(a[3], OBJ_VEC)) {
        vm_errorf(vm, "xa-jit-sandbox expects string or vector capabilities");
    }
    if (!is_int_val(a[4]) || int_cmp(a[4], make_fix(0)) <= 0) {
        vm_errorf(vm, "xa-jit-sandbox expects positive integer memory limit");
    }
    if (!is_int_val(a[5]) || int_cmp(a[5], make_fix(0)) <= 0) {
        vm_errorf(vm, "xa-jit-sandbox expects positive integer fuel limit");
    }
    ObjStr *fn_str = (ObjStr *)as_obj(a[1]);
    vm->in_sandbox = true;
    VM sb;
    vm_init(&sb, vm->gc_stress);
    sb.in_sandbox = true;
    int64_t mem_i64 = 0;
    size_t sb_mem_limit = (val_to_i64_exact(a[4], &mem_i64) && mem_i64 > 0)
                              ? (size_t)mem_i64
                              : SIZE_MAX;
    int64_t fuel_i64 = 0;
    sb.has_fuel = true;
    sb.fuel_left = (val_to_i64_exact(a[5], &fuel_i64) && fuel_i64 > 0)
                       ? (uint64_t)fuel_i64
                       : UINT64_MAX;
    char cerr[256];
    if (!s0_apply_sandbox_caps(&sb, caps_data, caps_len, cerr, sizeof(cerr))) {
        vm_destroy(&sb);
        vm->in_sandbox = false;
        Val vec = make_vec_raw(vm, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        ov->elems[0] = make_sym(vm->sp_syms.sym_err);
        ov->elems[1] = make_str(vm, cerr);
        return vec;
    }
    Val sb_forms = VAL_NIL;
    Val sb_args = VAL_NIL;
    if (!vm_clone_val(&sb, vm, a[0], &sb_forms, cerr, sizeof(cerr)) ||
        !vm_clone_val(&sb, vm, a[2], &sb_args, cerr, sizeof(cerr))) {
        vm_destroy(&sb);
        vm->in_sandbox = false;
        Val vec = make_vec_raw(vm, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        ov->elems[0] = make_sym(vm->sp_syms.sym_err);
        ov->elems[1] = make_str(vm, cerr);
        return vec;
    }
    Val chk = sb_forms;
    while (is_pair(chk)) chk = as_pair(chk)->cdr;
    if (!is_nil(chk)) {
        vm_destroy(&sb);
        vm->in_sandbox = false;
        Val vec = make_vec_raw(vm, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        ov->elems[0] = make_sym(vm->sp_syms.sym_err);
        ov->elems[1] = make_str(vm, "xa-jit-sandbox expects proper list of forms");
        return vec;
    }
    uint32_t sb_argc = 0;
    chk = sb_args;
    while (is_pair(chk)) {
        if (sb_argc >= 65535u) {
            vm_destroy(&sb);
            vm->in_sandbox = false;
            Val vec = make_vec_raw(vm, 2);
            ObjVec *ov = (ObjVec *)as_obj(vec);
            ov->elems[0] = make_sym(vm->sp_syms.sym_err);
            ov->elems[1] = make_str(vm, "Too many arguments to xa-jit-sandbox");
            return vec;
        }
        sb_argc++;
        chk = as_pair(chk)->cdr;
    }
    if (!is_nil(chk)) {
        vm_destroy(&sb);
        vm->in_sandbox = false;
        Val vec = make_vec_raw(vm, 2);
        ObjVec *ov = (ObjVec *)as_obj(vec);
        ov->elems[0] = make_sym(vm->sp_syms.sym_err);
        ov->elems[1] = make_str(vm, "xa-jit-sandbox expects proper args list");
        return vec;
    }
    Val *sb_call_args = sb_argc ? xmalloc((size_t)sb_argc * sizeof(Val)) : NULL;
    chk = sb_args;
    for (uint32_t i = 0; i < sb_argc; i++, chk = as_pair(chk)->cdr) sb_call_args[i] = as_pair(chk)->car;
    root_push(&sb, sb_forms);
    root_push(&sb, sb_args);
    Val out_vec = exec_sandbox_vm(vm, &sb, sb_forms, fn_str->data, fn_str->len, sb_call_args, sb_argc, sb_mem_limit);
    free(sb_call_args);
    vm_destroy(&sb);
    vm->in_sandbox = false;
    return out_vec;
}

static inline ObjStr *expect_str(VM *vm, Val v, const char *who) {
    if (!is_obj_kind(v, OBJ_STR)) vm_errorf(vm, "%s expects string", who);
    return (ObjStr *)as_obj(v);
}
static inline ObjVec *expect_vec(VM *vm, Val v, const char *who) {
    if (!is_obj_kind(v, OBJ_VEC)) vm_errorf(vm, "%s expects Vec", who);
    return (ObjVec *)as_obj(v);
}
static inline ObjI64Vec *expect_i64vec(VM *vm, Val v, const char *who) {
    if (!is_obj_kind(v, OBJ_I64VEC)) vm_errorf(vm, "%s expects i64-vec", who);
    return (ObjI64Vec *)as_obj(v);
}
static inline ObjMap *expect_map(VM *vm, Val v, const char *who) {
    if (!is_obj_kind(v, OBJ_MAP)) vm_errorf(vm, "%s expects LispMap", who);
    return (ObjMap *)as_obj(v);
}
static inline int64_t expect_i64(VM *vm, Val v, const char *who) {
    int64_t x;
    if (!val_to_i64_exact(v, &x)) vm_errorf(vm, "%s expects integer", who);
    return x;
}
static inline double expect_double(VM *vm, Val v, const char *who) {
    if (is_obj_kind(v, OBJ_F64)) return ((ObjF64 *)as_obj(v))->d;
    if (is_int_val(v)) return int_to_double(v);
    vm_errorf(vm, "%s expects number", who);
}

static double parse_f64_ctor_str(VM *vm, ObjStr *os) {
    const char *s = os->data;
    size_t i = 0, end = os->len;
    while (i < end && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) i++;
    while (end > i && (s[end - 1] == ' ' || s[end - 1] == '\t' || s[end - 1] == '\n' || s[end - 1] == '\r')) end--;
    if (i >= end) goto bad;
    size_t tok_start = i;
    bool neg = false;
    if (s[i] == '+' || s[i] == '-') { neg = (s[i] == '-'); i++; }
    if (i >= end) goto bad;
    size_t rem = end - i;
    if (rem == 3 &&
        (((unsigned char)s[i]) | 32u) == 'n' &&
        (((unsigned char)s[i + 1]) | 32u) == 'a' &&
        (((unsigned char)s[i + 2]) | 32u) == 'n') {
        return (double)NAN;
    }
    if ((rem == 3 || rem == 8) &&
        (((unsigned char)s[i]) | 32u) == 'i' &&
        (((unsigned char)s[i + 1]) | 32u) == 'n' &&
        (((unsigned char)s[i + 2]) | 32u) == 'f') {
        if (rem == 3 ||
            ((((unsigned char)s[i + 3]) | 32u) == 'i' &&
             (((unsigned char)s[i + 4]) | 32u) == 'n' &&
             (((unsigned char)s[i + 5]) | 32u) == 'i' &&
             (((unsigned char)s[i + 6]) | 32u) == 't' &&
             (((unsigned char)s[i + 7]) | 32u) == 'y')) {
            return neg ? -(double)INFINITY : (double)INFINITY;
        }
    }
    size_t d1 = i;
    while (i < end && s[i] >= '0' && s[i] <= '9') i++;
    bool has_lead_digits = (i > d1);
    bool has_frac_digits = false;
    if (i < end && s[i] == '.') {
        i++;
        size_t d2 = i;
        while (i < end && s[i] >= '0' && s[i] <= '9') i++;
        has_frac_digits = (i > d2);
    }
    if (!has_lead_digits && !has_frac_digits) goto bad;
    if (i < end && (s[i] == 'e' || s[i] == 'E')) {
        i++;
        if (i < end && (s[i] == '+' || s[i] == '-')) i++;
        size_t d3 = i;
        while (i < end && s[i] >= '0' && s[i] <= '9') i++;
        if (i == d3) goto bad;
    }
    if (i != end) goto bad;
    size_t tlen = end - tok_start;
    char sbuf[128];
    char *buf = (tlen < sizeof(sbuf)) ? sbuf : xmalloc(tlen + 1);
    memcpy(buf, s + tok_start, tlen);
    buf[tlen] = '\0';
    errno = 0;
    double d = strtod(buf, NULL);
    if (buf != sbuf) free(buf);
    return d;
bad:
    vm_errorf(vm, "f64: invalid float string");
}

static size_t resolve_index(VM *vm, int64_t idx, size_t n, const char *who) {
    int64_t r = idx < 0 ? idx + (int64_t)n : idx;
    if (r < 0 || (uint64_t)r >= (uint64_t)n) vm_errorf(vm, "%s index out of bounds", who);
    return (size_t)r;
}

/* f64-vec validate/unpack/pack without leaking on vm_errorf (longjmp) */
static void validate_f64_vec(VM *vm, Val v, const char *who, size_t *out_n, bool *out_is_str) {
    if (is_obj_kind(v, OBJ_STR)) {
        ObjStr *s = (ObjStr *)as_obj(v);
        if (s->len % 8u != 0) vm_errorf(vm, "%s: byte length must be multiple of 8", who);
        *out_n = s->len / 8u;
        *out_is_str = true;
        return;
    }
    if (is_obj_kind(v, OBJ_VEC)) {
        ObjVec *ov = (ObjVec *)as_obj(v);
        for (size_t i = 0; i < ov->len; i++) {
            if (!is_num_val(ov->elems[i])) vm_errorf(vm, "%s expects numeric f64-vec elements", who);
        }
        *out_n = ov->len;
        *out_is_str = false;
        return;
    }
    vm_errorf(vm, "%s expects f64-vec", who);
}

static double f64_vec_elem_unchecked(Val v, size_t idx, bool is_str) {
    if (is_str) {
        ObjStr *s = (ObjStr *)as_obj(v);
        double d;
        memcpy(&d, s->data + idx * 8u, 8);
        return d;
    }
    Val e = ((ObjVec *)as_obj(v))->elems[idx];
    return is_obj_kind(e, OBJ_F64) ? ((ObjF64 *)as_obj(e))->d : int_to_double(e);
}

static double *alloc_f64_vec_buf(Val v, size_t n, bool is_str) {
    double *arr = xmalloc(n ? n * sizeof(double) : 1);
    if (is_str) {
        if (n > 0) memcpy(arr, ((ObjStr *)as_obj(v))->data, n * 8u);
    } else {
        ObjVec *ov = (ObjVec *)as_obj(v);
        for (size_t i = 0; i < n; i++) {
            Val e = ov->elems[i];
            arr[i] = is_obj_kind(e, OBJ_F64) ? ((ObjF64 *)as_obj(e))->d : int_to_double(e);
        }
    }
    return arr;
}

static Val pack_f64_vec(VM *vm, const double *arr, size_t n, bool as_str) {
    if (as_str) return make_str_n(vm, (const char *)arr, n * 8u);
    Val v = make_vec_raw(vm, n);
    ObjVec *ov = (ObjVec *)as_obj(v);
    for (size_t i = 0; i < n; i++) ov->elems[i] = make_f64(vm, arr[i]);
    return v;
}

static int num_cmp(VM *vm, Val a, Val b, const char *who) {
    if (is_int_val(a) && is_int_val(b)) return int_cmp(a, b);
    double da = expect_double(vm, a, who);
    double db = expect_double(vm, b, who);
    if (da < db) return -1;
    if (da > db) return 1;
    if (da == db) return 0;
    return 2; /* NaN */
}

static char *read_whole_file(VM *vm, const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) vm_errorf(vm, "Cannot open file '%s': %s", path, strerror(errno));
    size_t cap = 4096, len = 0;
    char *buf = xmalloc(cap);
    for (;;) {
        if (len + 4096 > cap) { cap *= 2u; buf = xrealloc(buf, cap); }
        size_t got = fread(buf + len, 1, cap - len - 1, f);
        len += got;
        if (got == 0) {
            if (ferror(f)) {
                int e = errno;
                fclose(f);
                free(buf);
                vm_errorf(vm, "Read error on '%s': %s", path, strerror(e));
            }
            break;
        }
    }
    fclose(f);
    buf[len] = '\0';
    *out_len = len;
    return buf;
}

/* Native rt_w1d_val_to_u64 for bytes-byte / bytes-u32 / bytes-u64: a fixnum keeps its two's-complement
   bits, a BigInt must lie in [0, 2^64) or raises "Index out of bounds", anything else is "Expected integer". */
/* One shared 1-byte string per byte value, as natively: bytes-byte, string-ref, elt and 1-byte substring
   results are eq for the same byte. */
static Val s0_byte_str(VM *vm, unsigned b) {
    if (!is_obj_kind(vm->byte_strs[b], OBJ_STR)) {
        char buf[1] = { (char)b };
        vm->byte_strs[b] = make_str_n(vm, buf, 1);
        gc_dirty_root(vm, vm->byte_strs[b]);
    }
    return vm->byte_strs[b];
}

static uint64_t s0_bytes_u64_arg(VM *vm, Val v) {
    if (is_fix(v)) return (uint64_t)unbox_fix(v);
    if (is_obj_kind(v, OBJ_BIGINT)) {
        ObjBigInt *b = (ObjBigInt *)as_obj(v);
        if (b->sign < 0 || b->nlimbs > 2u) vm_errorf(vm, "Index out of bounds");
        return (b->nlimbs >= 1u ? (uint64_t)b->limbs[0] : 0ULL) |
               (b->nlimbs >= 2u ? ((uint64_t)b->limbs[1] << 32) : 0ULL);
    }
    vm_errorf(vm, "Expected integer");
}

/* Copies bytes for an error message, spelling NUL as \0 so an embedded NUL cannot truncate it. */
static void s0_msg_bytes(char *dst, size_t cap, const char *src, size_t n) {
    size_t o = 0;
    for (size_t i = 0; i < n && o + 1u < cap; i++) {
        if (src[i] == '\0') {
            if (o + 3u > cap) break;
            dst[o++] = '\\';
            dst[o++] = '0';
        } else {
            dst[o++] = src[i];
        }
    }
    dst[o] = '\0';
}

/* =========================================================================
 * 12b. COW fork()-Parallel pmap / pmap-vec & Iterative Binary Val Codec
 * ========================================================================= */

static volatile sig_atomic_t g_stage_active = 0;
static volatile pid_t g_child_pid = 0;
static volatile pid_t g_pmap_pids[64];
static volatile sig_atomic_t g_pmap_npids = 0;
static void bootstrap_signal_handler(int sig);

enum {
    S0V_NIL = 0, S0V_FIX, S0V_SYM_ID, S0V_SYM_NEW, S0V_BUILTIN,
    S0V_EMPTY, S0V_BSTR, S0V_SYM_STR, S0V_PARENT, S0V_PARENT_HAMT, S0V_PARENT_VTREE, S0V_REF,
    S0V_STR, S0V_BIGINT, S0V_F64, S0V_PAIR, S0V_VEC, S0V_I64VEC,
    S0V_HLEAF, S0V_HBRANCH, S0V_MAP, S0V_VTREE, S0V_I64VEC_TRIE
};
enum {
    S0_SER_MAX_BYTES = (128u << 20), S0_PMAP_WIRE_CAP = (512u << 20),
    S0_SER_MAX_STK = (1u << 22), S0_MAX_JOBS = 64, S0_AUTO_MAX_JOBS = 64
};

typedef struct { uint8_t *data; size_t len, cap; } S0SerBuf;
typedef struct { Val v; uint32_t n; uint8_t op, shift; } S0SerItem;
typedef struct { uint8_t tag, pad[3]; uint32_t idx, len; } S0PmapHdr;
typedef struct { uint64_t peak_bytes, nursery; int64_t pid; uint32_t items; bool finished; } S0WorkerStat; /* written once, as the worker ends */
typedef struct { uint64_t next_idx; uint32_t err_idx, met; uint32_t active[S0_MAX_JOBS]; S0WorkerStat stat[S0_MAX_JOBS]; } S0PmapShared;
typedef struct S0PmapReport { uint32_t sym_pid, sym_nth; int workers; S0WorkerStat stat[S0_MAX_JOBS]; } S0PmapReport;
typedef struct { uint64_t hash; uint32_t entries; uint8_t shift; } S0HMeta;
typedef struct { uint32_t entries; uint8_t shift; } S0VMeta;
typedef struct { PairSlab *slab; uint64_t live[PAIR_SLAB_WORDS]; } S0PfSlab;
typedef struct S0ParentCtx {
    VM *vm;
    struct S0ParentCtx *next_active;
    S0PfSlab *pf_slabs;
    size_t n_pf_slabs, nan_major_gc, pf_bm_len, pf_bm_cap;
    ValMemo obj_set, pf_bm_idx, pf_nan_memo;
    S0HMeta *pf_bmeta;
    bool obj_set_built;
} S0ParentCtx;
typedef struct { S0PmapHdr hdr; uint8_t hbuf[sizeof(S0PmapHdr)]; uint8_t *pay; uint32_t hgot, pgot, skip_rem; bool has_hdr; } S0PipeRx;

static void s0_pctx_free(S0ParentCtx *pctx) {
    if (pctx->vm) {
        S0ParentCtx **pp = &pctx->vm->active_pctx;
        while (*pp && *pp != pctx) pp = &(*pp)->next_active;
        if (*pp == pctx) *pp = pctx->next_active;
        pctx->vm = NULL; pctx->next_active = NULL;
    }
    free(pctx->pf_slabs); free(pctx->obj_set.keys); free(pctx->obj_set.vals);
    free(pctx->pf_bm_idx.keys); free(pctx->pf_bm_idx.vals); free(pctx->pf_bmeta);
    free(pctx->pf_nan_memo.keys); free(pctx->pf_nan_memo.vals);
}
static void s0_pctx_prune_all(VM *vm) {
    for (S0ParentCtx *pc = vm->active_pctx; pc; pc = pc->next_active) {
        for (size_t s = 0; s < pc->n_pf_slabs; s++) {
            const uint64_t *mk = pc->pf_slabs[s].slab->marked;
            for (size_t w = 0; w < PAIR_SLAB_WORDS; w++) pc->pf_slabs[s].live[w] &= mk[w];
        }
        ValMemo next = { NULL, NULL, 0, 0 };
        for (size_t i = 0; i < pc->obj_set.cap; i++) {
            Val k = pc->obj_set.keys[i];
            if (k != 0 && as_obj(k)->marked) vmemo_put(&next, k, pc->obj_set.vals[i]);
        }
        free(pc->obj_set.keys); free(pc->obj_set.vals); pc->obj_set = next;
        free(pc->pf_bm_idx.keys); free(pc->pf_bm_idx.vals); pc->pf_bm_idx = (ValMemo){ NULL, NULL, 0, 0 };
        pc->pf_bm_len = 0;
    }
}

static inline bool s0_is_hamt_val(Val v) { return is_obj(v) && (as_obj(v)->kind == OBJ_HLEAF || as_obj(v)->kind == OBJ_HBRANCH); }
static inline bool s0_is_internal_val(Val v) { return s0_is_hamt_val(v) || is_obj_kind(v, OBJ_VTREE); }
static inline bool s0_is_pf_obj_kind(uint8_t k) {
    return k != OBJ_CLO && k != OBJ_FUTURE && k != OBJ_MV && k != OBJ_HLEAF && k != OBJ_HBRANCH && k != OBJ_VTREE;
}

static int s0_cmp_pf_slab(const void *a, const void *b) {
    uintptr_t pa = (uintptr_t)((const S0PfSlab *)a)->slab;
    uintptr_t pb = (uintptr_t)((const S0PfSlab *)b)->slab;
    return (pa > pb) - (pa < pb);
}

static const S0PfSlab *s0_find_pf_slab(const S0PfSlab *slabs, size_t n, PairSlab *target) {
    size_t lo = 0, hi = n;
    uintptr_t t = (uintptr_t)target;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2u;
        uintptr_t m = (uintptr_t)slabs[mid].slab;
        if (m == t) return &slabs[mid];
        if (m < t) lo = mid + 1u; else hi = mid;
    }
    return NULL;
}

static void s0_pctx_init_slabs(VM *vm, S0ParentCtx *pctx) {
    if (pctx->pf_slabs || vm->npair_slabs == 0) return;
    pctx->n_pf_slabs = vm->npair_slabs;
    pctx->pf_slabs = xmalloc(pctx->n_pf_slabs * sizeof(S0PfSlab));
    for (size_t i = 0; i < pctx->n_pf_slabs; i++) {
        pctx->pf_slabs[i].slab = vm->pair_slabs[i];
        memcpy(pctx->pf_slabs[i].live, vm->pair_slabs[i]->old, sizeof(pctx->pf_slabs[i].live));
    }
    qsort(pctx->pf_slabs, pctx->n_pf_slabs, sizeof(S0PfSlab), s0_cmp_pf_slab);
}

static bool s0_is_pf_val(const S0ParentCtx *pctx, Val v) {
    if (!pctx) return false;
    if (is_pair(v)) {
        Pair *p = as_pair(v);
        const S0PfSlab *ps = s0_find_pf_slab(pctx->pf_slabs, pctx->n_pf_slabs, pair_slab(p));
        if (!ps) return false;
        size_t idx = (size_t)(p - ps->slab->pairs);
        return idx < PAIR_SLAB_CAP && ((ps->live[idx >> 6] >> (idx & 63u)) & 1u) != 0;
    }
    if (is_obj(v)) { ObjHdr *o = as_obj(v); return o->old == 1 && s0_is_pf_obj_kind(o->kind); }
    return false;
}

static void s0_pctx_ensure_objs(VM *vm, S0ParentCtx *pctx) {
    if (pctx->obj_set_built) return;
    s0_pctx_init_slabs(vm, pctx);
    for (ObjHdr *o = vm->old_objs; o; o = o->next) {
        if (o->old != 1) continue;
        if (s0_is_pf_obj_kind(o->kind)) vmemo_put(&pctx->obj_set, make_obj_val(o), 1);
        else if (o->kind == OBJ_HLEAF || o->kind == OBJ_HBRANCH) vmemo_put(&pctx->obj_set, make_obj_val(o), 2);
        else if (o->kind == OBJ_VTREE) vmemo_put(&pctx->obj_set, make_obj_val(o), 3);
    }
    pctx->vm = vm; pctx->next_active = vm->active_pctx; vm->active_pctx = pctx;
    pctx->obj_set_built = true;
}

static bool s0_validate_pf_val(VM *vm, S0ParentCtx *pctx, Val v) {
    if (!pctx) return false;
    s0_pctx_ensure_objs(vm, pctx);
    if (is_pair(v)) {
        Pair *p = as_pair(v);
        const S0PfSlab *ps = s0_find_pf_slab(pctx->pf_slabs, pctx->n_pf_slabs, pair_slab(p));
        if (!ps) return false;
        uintptr_t base = (uintptr_t)ps->slab->pairs, addr = (uintptr_t)p;
        if (addr < base || addr >= (uintptr_t)(ps->slab->pairs + PAIR_SLAB_CAP) || (addr - base) % sizeof(Pair) != 0) return false;
        size_t idx = (size_t)(p - ps->slab->pairs);
        return ((ps->live[idx >> 6] >> (idx & 63u)) & 1u) != 0;
    }
    if (is_obj(v)) {
        Val kind = 0; return vmemo_get(&pctx->obj_set, v, &kind) && kind == 1;
    }
    return false;
}

static bool s0_validate_pf_hamt(VM *vm, S0ParentCtx *pctx, Val v) {
    if (!pctx || !is_obj(v)) return false;
    s0_pctx_ensure_objs(vm, pctx);
    Val kind = 0; return vmemo_get(&pctx->obj_set, v, &kind) && kind == 2;
}
static bool s0_validate_pf_vtree(VM *vm, S0ParentCtx *pctx, Val v) {
    if (!pctx || !is_obj(v)) return false;
    s0_pctx_ensure_objs(vm, pctx);
    Val kind = 0; return vmemo_get(&pctx->obj_set, v, &kind) && kind == 3;
}
static bool s0_pf_vtree_meta(Val v, S0VMeta *out) {
    if (!is_obj_kind(v, OBJ_VTREE)) return false;
    uint32_t counts[8]; int d = 0;
    const ObjVTree *cur = (const ObjVTree *)as_obj(v);
    while (true) {
        if (cur->count == 0 || cur->count > 32u) return false;
        if (is_int_val(cur->slots[0])) break;
        if (d >= 7 || !is_obj_kind(cur->slots[cur->count - 1u], OBJ_VTREE)) return false;
        counts[d++] = cur->count; cur = (const ObjVTree *)as_obj(cur->slots[cur->count - 1u]);
    }
    uint64_t e = cur->count;
    for (int k = d - 1; k >= 0; k--) {
        uint64_t add = (uint64_t)(counts[k] - 1u) * (UINT64_C(1) << ((d - k) * 5u));
        if (add > UINT32_MAX - e) return false;
        e += add;
    }
    out->entries = (uint32_t)e; out->shift = (uint8_t)(d * 5u); return true;
}

typedef struct { Val v; size_t idx; uint8_t pass; } S0WalkIt;
static S0WalkIt *s0_walk_grow(S0WalkIt *stk, S0WalkIt *sbuf, size_t top, size_t need, size_t *cap) {
    if (top + need <= *cap) return stk;
    size_t nc = *cap * 2u; while (nc < top + need) nc *= 2u;
    S0WalkIt *ns = xmalloc(nc * sizeof(*ns)); memcpy(ns, stk, top * sizeof(*ns));
    if (stk != sbuf) free(stk);
    *cap = nc; return ns;
}

/* Compute and memoize (rep_hash, entries, shift) for a trusted pre-fork ObjHBranch across the whole pmap. */
static bool s0_pf_hamt_meta(S0ParentCtx *pctx, Val root, S0HMeta *out) {
    if (!pctx || !is_obj_kind(root, OBJ_HBRANCH)) return false;
    Val midx = 0;
    if (vmemo_get(&pctx->pf_bm_idx, root, &midx)) { *out = pctx->pf_bmeta[(size_t)(midx - 1u)]; return true; }
    S0WalkIt sbuf[64], *stk = sbuf; size_t top = 0, cap = 64; bool ok = true;
    stk[top++] = (S0WalkIt){ root, 0, 0 };
    while (top > 0) {
        S0WalkIt it = stk[--top];
        if (vmemo_get(&pctx->pf_bm_idx, it.v, &midx)) continue;
        ObjHBranch *br = (ObjHBranch *)as_obj(it.v); int nc = __builtin_popcount(br->bitmap);
        if (nc <= 0) { ok = false; break; }
        if (!it.pass) {
            stk = s0_walk_grow(stk, sbuf, top, (size_t)nc + 1u, &cap);
            stk[top++] = (S0WalkIt){ it.v, 0, 1 };
            for (int i = 0; i < nc; i++) {
                Val ch = br->children[i];
                if (is_obj_kind(ch, OBJ_HBRANCH) && !vmemo_get(&pctx->pf_bm_idx, ch, &midx)) stk[top++] = (S0WalkIt){ ch, 0, 0 };
            }
        } else {
            uint64_t h0 = 0, h1 = 0; uint32_t tot = 0; uint8_t sh = 0;
            for (int i = 0; i < nc; i++) {
                Val ch = br->children[i]; uint64_t ch_h; uint32_t ch_n;
                if (is_obj_kind(ch, OBJ_HLEAF)) { ch_h = ((ObjHLeaf *)as_obj(ch))->hash; ch_n = ((ObjHLeaf *)as_obj(ch))->count; }
                else if (is_obj_kind(ch, OBJ_HBRANCH) && vmemo_get(&pctx->pf_bm_idx, ch, &midx)) {
                    S0HMeta *hm = &pctx->pf_bmeta[(size_t)(midx - 1u)]; ch_h = hm->hash; ch_n = hm->entries;
                    if (nc == 1) { if (hm->shift < 5u) { ok = false; break; } sh = (uint8_t)(hm->shift - 5u); }
                } else { ok = false; break; }
                if (i == 0) h0 = ch_h; else if (i == 1) h1 = ch_h;
                if (tot > UINT32_MAX - ch_n) { ok = false; break; }
                tot += ch_n;
            }
            if (!ok || (nc == 1 && !is_obj_kind(br->children[0], OBJ_HBRANCH))) { ok = false; break; }
            if (nc >= 2) { uint64_t diff = h0 ^ h1; if (diff == 0) { ok = false; break; } sh = (uint8_t)((__builtin_ctzll(diff) / 5u) * 5u); }
            if (pctx->pf_bm_len == pctx->pf_bm_cap) {
                pctx->pf_bm_cap = pctx->pf_bm_cap ? pctx->pf_bm_cap * 2u : 64u;
                pctx->pf_bmeta = xrealloc(pctx->pf_bmeta, pctx->pf_bm_cap * sizeof(*pctx->pf_bmeta));
            }
            pctx->pf_bmeta[pctx->pf_bm_len++] = (S0HMeta){ h0, tot, sh };
            vmemo_put(&pctx->pf_bm_idx, it.v, (Val)pctx->pf_bm_len);
        }
    }
    if (stk != sbuf) free(stk);
    if (!ok || !vmemo_get(&pctx->pf_bm_idx, root, &midx)) return false;
    *out = pctx->pf_bmeta[(size_t)(midx - 1u)]; return true;
}

static inline bool s0_nan_compound(Val x) {
    return is_pair(x) || (is_obj(x) && (as_obj(x)->kind == OBJ_VEC || as_obj(x)->kind == OBJ_MAP ||
                                        as_obj(x)->kind == OBJ_HLEAF || as_obj(x)->kind == OBJ_HBRANCH));
}
static inline bool s0_nan_defer(Val x) {
    return is_obj(x) && ((as_obj(x)->kind == OBJ_MAP && ((ObjMap *)as_obj(x))->len > 16u) ||
                         (as_obj(x)->kind == OBJ_VEC && ((ObjVec *)as_obj(x))->len > 16u));
}
static inline size_t s0_nan_children(Val v, Val pair_ch[2], Val *map_ch, const Val **out) {
    if (is_pair(v)) { pair_ch[0] = as_pair(v)->car; pair_ch[1] = as_pair(v)->cdr; *out = pair_ch; return 2u; }
    ObjHdr *o = as_obj(v);
    if (o->kind == OBJ_VEC) { *out = ((ObjVec *)o)->elems; return ((ObjVec *)o)->len; }
    if (o->kind == OBJ_MAP) { *map_ch = ((ObjMap *)o)->root; *out = map_ch; return is_nil(*map_ch) ? 0u : 1u; }
    if (o->kind == OBJ_HLEAF) { *out = ((ObjHLeaf *)o)->kv; return (size_t)((ObjHLeaf *)o)->count * 2u; }
    if (o->kind == OBJ_HBRANCH) { *out = ((ObjHBranch *)o)->children; return (size_t)__builtin_popcount(((ObjHBranch *)o)->bitmap); }
    *out = NULL; return 0u;
}
static inline bool s0_nan_is_old(Val x) {
    if (is_obj(x)) return as_obj(x)->old == 1;
    if (is_pair(x)) { Pair *p = as_pair(x); PairSlab *sl = pair_slab(p); size_t i = (size_t)(p - sl->pairs); return ((sl->old[i >> 6] >> (i & 63u)) & 1u) != 0; }
    return false;
}
static inline bool s0_nan_memo_get(Val x, const ValMemo *m, const S0ParentCtx *p, Val *o) { return vmemo_get(m, x, o) || (p && vmemo_get(&p->pf_nan_memo, x, o)); }
static inline void s0_nan_memo_put(Val x, Val r, ValMemo *m, S0ParentCtx *p) { vmemo_put(m, x, r); if (p && s0_nan_is_old(x)) vmemo_put(&p->pf_nan_memo, x, r); }
/* Bounded 64-node stack BFS lookahead + two-phase memoized cursor DFS (1u=NaN-free, 2u=has NaN, 3u=deferred hull). */
static bool s0_val_has_nan_memo(VM *vm, Val root, ValMemo *memo, S0ParentCtx *pctx) {
    if (is_obj_kind(root, OBJ_F64)) return isnan(((ObjF64 *)as_obj(root))->d);
    if (!s0_nan_compound(root)) return false;
    if (pctx && pctx->nan_major_gc != vm->major_gc_count) {
        free(pctx->pf_nan_memo.keys); free(pctx->pf_nan_memo.vals);
        pctx->pf_nan_memo = (ValMemo){ NULL, NULL, 0, 0 }; pctx->nan_major_gc = vm->major_gc_count;
    }
    Val mv = 0;
    bool rm = s0_nan_memo_get(root, memo, pctx, &mv);
    if (rm && mv != 3u) return mv == 2u;
    if (!rm) {
        Val q[64]; size_t qp[64], qh = 0, qt = 1; bool bmiss = false;
        q[0] = root; qp[0] = 0;
        while (qh < qt) {
            Val pch[2], mch; const Val *chs = NULL;
            size_t nch = s0_nan_children(q[qh], pch, &mch, &chs);
            for (size_t i = 0; i < nch; i++) {
                Val ch = chs[i];
                if ((is_obj_kind(ch, OBJ_F64) && isnan(((ObjF64 *)as_obj(ch))->d)) ||
                    (s0_nan_compound(ch) && s0_nan_memo_get(ch, memo, pctx, &mv) && mv == 2u)) {
                    for (size_t a = qh; ; a = qp[a]) { s0_nan_memo_put(q[a], 2u, memo, pctx); if (a == 0) break; }
                    return true;
                }
            }
            if (qt < 64u || !bmiss) {
                for (size_t i = 0; i < nch; i++) {
                    Val ch = chs[i];
                    if (!s0_nan_compound(ch)) continue;
                    if (s0_nan_memo_get(ch, memo, pctx, &mv) && (mv == 1u || mv == 3u)) { if (mv == 3u) bmiss = true; continue; }
                    if (s0_nan_defer(ch)) { bmiss = true; continue; }
                    bool dup = false; for (size_t j = 0; j < qt; j++) if (q[j] == ch) { dup = true; break; }
                    if (dup) continue;
                    if (qt < 64u) { q[qt] = ch; qp[qt] = qh; qt++; } else { bmiss = true; break; }
                }
            }
            qh++;
        }
        if (!bmiss) { for (size_t i = 0; i < qt; i++) s0_nan_memo_put(q[i], 1u, memo, pctx); return false; }
    }
    int start_phase = (rm && mv == 3u) ? 1 : 0;
    S0WalkIt sbuf[64], *stk = sbuf; size_t cap = 64; bool found = false;
    for (int phase = start_phase; phase < 2 && !found; phase++) {
        size_t top = 0; bool root_defer = false;
        stk[top++] = (S0WalkIt){ root, 0, 0 };
        while (top > 0) {
            size_t ci = top - 1u; Val pair_ch[2], map_ch; const Val *chs = NULL;
            size_t nch = s0_nan_children(stk[ci].v, pair_ch, &map_ch, &chs);
            if (!(stk[ci].pass & 2u)) {
                for (size_t i = 0; i < nch; i++) {
                    Val ch = chs[i];
                    if ((is_obj_kind(ch, OBJ_F64) && isnan(((ObjF64 *)as_obj(ch))->d)) ||
                        (s0_nan_compound(ch) && s0_nan_memo_get(ch, memo, pctx, &mv) && mv == 2u)) { found = true; break; }
                }
                if (found) { while (top > 0) s0_nan_memo_put(stk[--top].v, 2u, memo, pctx); break; }
                stk[ci].pass |= 2u; stk[ci].idx = 0;
            }
            bool descended = false;
            while (stk[ci].idx < nch) {
                Val ch = chs[stk[ci].idx++];
                if (!s0_nan_compound(ch)) continue;
                bool has_m = s0_nan_memo_get(ch, memo, pctx, &mv);
                if (has_m && (mv == 1u || (phase == 0 && mv == 3u))) {
                    if (mv == 3u) stk[ci].pass |= 1u;
                    continue;
                }
                if (phase == 0 && s0_nan_defer(ch)) { stk[ci].pass |= 1u; continue; }
                stk = s0_walk_grow(stk, sbuf, top, 1u, &cap);
                stk[top++] = (S0WalkIt){ ch, 0, 0 }; descended = true; break;
            }
            if (!descended) {
                bool hd = (stk[ci].pass & 1u) != 0;
                s0_nan_memo_put(stk[ci].v, hd ? 3u : 1u, memo, pctx);
                top--;
                if (top > 0 && hd) stk[top - 1u].pass |= 1u;
                else if (top == 0) root_defer = hd;
            }
        }
        if (found || !root_defer) break;
    }
    if (stk != sbuf) free(stk);
    return found;
}

static bool s0_is_impure_builtin(BuiltinId b) {
    return b == B_READ_FILE || b == B_MMAP_FILE || b == B_WRITE_FILE ||
           b == B_READ_LINE || b == B_PRINT || b == B_PRINT_ERR || b == B_XA_JIT_SANDBOX;
}
static bool s0_fn_quick_pure(const VM *vm, Val fn) {
    if (is_builtin(fn)) return !s0_is_impure_builtin((BuiltinId)builtin_id(fn));
    if (!is_obj_kind(fn, OBJ_CLO)) return false;
    Proto *pr = ((ObjClo *)as_obj(fn))->proto;
    for (uint32_t i = 0; i < pr->code_len; i++) {
        OpCode op = dec_op(pr->code[i]);
        if (op == OP_DEF_GLOBAL) return false;
        if (op == OP_GET_GLOBAL || op == OP_GLOBAL_LOCAL || op == OP_GLOBAL_LOCAL_CAR || op == OP_GLOBAL_LOCAL_CDR) {
            uint32_t sid = (op == OP_GET_GLOBAL) ? dec_u(pr->code[i]) : (dec_u(pr->code[i]) & 0xffffu);
            if (is_builtin(vm->globals[sid]) && s0_is_impure_builtin((BuiltinId)builtin_id(vm->globals[sid]))) return false;
        }
    }
    return true;
}
static int s0_effective_jobs(const VM *vm) {
    int j = vm->pmap_jobs;
    if (j > 0) return j > S0_MAX_JOBS ? S0_MAX_JOBS : j;
    if (j < 0) {
        const char *env = getenv("ALIEN_STAGE0_JOBS");
        if (env && env[0]) {
            if (strcmp(env, "auto") == 0) j = 0;
            else { char *end = NULL; long v = strtol(env, &end, 10); if (end && *end == '\0' && v >= 1) return (v > S0_MAX_JOBS) ? S0_MAX_JOBS : (int)v; }
        }
        if (j == -1) return 1;
    }
    long nc = 1;
#ifdef __linux__
    cpu_set_t mask;
    CPU_ZERO(&mask);
    if (sched_getaffinity(0, sizeof(mask), &mask) == 0) nc = (long)CPU_COUNT(&mask);
    else nc = sysconf(_SC_NPROCESSORS_ONLN);
#else
    nc = sysconf(_SC_NPROCESSORS_ONLN);
#endif
    j = (nc > 1) ? (int)nc : 1;
    if (j > S0_AUTO_MAX_JOBS) j = S0_AUTO_MAX_JOBS;
#ifdef _SC_PHYS_PAGES
    long pages = sysconf(_SC_PHYS_PAGES), psz = sysconf(_SC_PAGESIZE);
    if (pages > 0 && psz > 0) {
        uint64_t max_ram_j = ((uint64_t)pages * (uint64_t)psz) / ((uint64_t)512u << 20);
        if (max_ram_j < 1u) max_ram_j = 1u;
        if ((uint64_t)j > max_ram_j) j = (int)max_ram_j;
    }
#endif
    return j < 1 ? 1 : j;
}

static bool s0_can_pmap_parallel(const VM *vm, Val fn, size_t n) {
    return n >= 4 && n <= (size_t)(UINT32_MAX - S0_MAX_JOBS) && s0_effective_jobs(vm) > 1 &&
           !vm->gc_stress && !vm->in_sandbox && !vm->in_pmap_worker &&
           !vm->has_fuel && vm->mem_limit == 0 && vm->catch_top == 0 &&
           s0_fn_quick_pure(vm, fn);
}

static inline bool s0_sb_put(S0SerBuf *sb, const void *src, size_t n) {
    if (n > S0_SER_MAX_BYTES || sb->len > S0_SER_MAX_BYTES - n) return false;
    if (sb->len + n > sb->cap) {
        size_t nc = sb->cap ? sb->cap * 2u : 4096u;
        while (nc < sb->len + n) nc *= 2u;
        sb->data = xrealloc(sb->data, nc);
        sb->cap = nc;
    }
    if (n > 0) memcpy(sb->data + sb->len, src, n);
    sb->len += n;
    return true;
}

static inline bool s0_sb_u8(S0SerBuf *sb, uint8_t x) { return s0_sb_put(sb, &x, 1); }
static inline bool s0_sb_u16(S0SerBuf *sb, uint16_t x) { return s0_sb_put(sb, &x, 2); }
static inline bool s0_sb_u32(S0SerBuf *sb, uint32_t x) { return s0_sb_put(sb, &x, 4); }
static inline bool s0_sb_u64(S0SerBuf *sb, uint64_t x) { return s0_sb_put(sb, &x, 8); }

/* Iterative post-order DAG-preserving binary serializer (O(unique nodes) via ValMemo + S0V_REF,
   plus O(1) S0V_PARENT references for unmodified pre-fork parent objects). */
static bool s0_ser_val(const VM *vm, Val root, uint32_t parent_nsyms, const S0ParentCtx *pctx, S0SerBuf *sb) {
    S0SerItem sbuf[64];
    S0SerItem *stk = sbuf;
    size_t top = 0, cap = 64;
    ValMemo seen = { NULL, NULL, 0, 0 };
    uint32_t next_id = 0;
    bool ok = true;
    #define SER_ENSURE(NEED) do { \
        if ((NEED) > S0_SER_MAX_STK || top > S0_SER_MAX_STK - (NEED)) { ok = false; goto done; } \
        if (top + (NEED) > cap) { \
            size_t _nc = cap * 2u; \
            while (_nc < top + (NEED)) _nc *= 2u; \
            S0SerItem *_ns = xmalloc(_nc * sizeof(S0SerItem)); \
            memcpy(_ns, stk, top * sizeof(S0SerItem)); \
            if (stk != sbuf) free(stk); \
            stk = _ns; cap = _nc; \
        } \
    } while (0)
    stk[top++] = (S0SerItem){ root, 0, 0, 0 };
    while (top > 0) {
        S0SerItem it = stk[--top];
        if (it.op != 0) {
            if (!s0_sb_u8(sb, it.op)) { ok = false; goto done; }
            if (it.op == S0V_HBRANCH) {
                if (!s0_sb_u8(sb, it.shift) || !s0_sb_u32(sb, it.n)) { ok = false; goto done; }
            } else if (it.op == S0V_VTREE) {
                if (!s0_sb_u8(sb, it.shift) || !s0_sb_u8(sb, (uint8_t)it.n)) { ok = false; goto done; }
            } else if (it.op == S0V_I64VEC_TRIE) {
                if (!s0_sb_u32(sb, it.n) || !s0_sb_u8(sb, it.shift)) { ok = false; goto done; }
            } else if (it.op == S0V_VEC || it.op == S0V_I64VEC || it.op == S0V_HLEAF || it.op == S0V_MAP) {
                if (!s0_sb_u32(sb, it.n)) { ok = false; goto done; }
            }
            if (next_id == UINT32_MAX) { ok = false; goto done; }
            vmemo_put(&seen, it.v, (Val)(next_id++) + 1u);
            continue;
        }
        Val v = it.v;
        if (is_nil(v)) {
            if (!s0_sb_u8(sb, S0V_NIL)) { ok = false; goto done; }
        } else if (is_fix(v)) {
            int64_t n = unbox_fix(v);
            if (!s0_sb_u8(sb, S0V_FIX) || !s0_sb_put(sb, &n, 8)) { ok = false; goto done; }
        } else if (is_sym(v)) {
            uint32_t sid = sym_id(v);
            if (sid < parent_nsyms) {
                if (!s0_sb_u8(sb, S0V_SYM_ID) || !s0_sb_u32(sb, sid)) { ok = false; goto done; }
            } else {
                const SymEntry *se = &vm->syms[sid];
                if (se->len > UINT32_MAX || !s0_sb_u8(sb, S0V_SYM_NEW) ||
                    !s0_sb_u32(sb, (uint32_t)se->len) || !s0_sb_put(sb, se->name, se->len)) {
                    ok = false; goto done;
                }
            }
        } else if (is_builtin(v)) {
            if (!s0_sb_u8(sb, S0V_BUILTIN) || !s0_sb_u16(sb, builtin_id(v))) { ok = false; goto done; }
        } else if (v == vm->empty_str || v == vm->empty_vec || v == vm->empty_i64vec || v == vm->empty_map) {
            uint8_t ek = (v == vm->empty_str) ? 0u : (v == vm->empty_vec) ? 1u : (v == vm->empty_i64vec) ? 2u : 3u;
            if (!s0_sb_u8(sb, S0V_EMPTY) || !s0_sb_u8(sb, ek)) { ok = false; goto done; }
        } else if (is_obj_kind(v, OBJ_STR) && ((ObjStr *)as_obj(v))->len == 1u &&
                   v == vm->byte_strs[(unsigned char)((ObjStr *)as_obj(v))->data[0]]) {
            uint8_t b = (uint8_t)((ObjStr *)as_obj(v))->data[0];
            if (!s0_sb_u8(sb, S0V_BSTR) || !s0_sb_u8(sb, b)) { ok = false; goto done; }
        } else if (s0_is_pf_val(pctx, v)) {
            if (!s0_sb_u8(sb, S0V_PARENT) || !s0_sb_u64(sb, (uint64_t)v)) { ok = false; goto done; }
        } else if (pctx && s0_is_hamt_val(v) && as_obj(v)->old == 1) {
            if (!s0_sb_u8(sb, S0V_PARENT_HAMT) || !s0_sb_u64(sb, (uint64_t)v)) { ok = false; goto done; }
        } else if (pctx && is_obj_kind(v, OBJ_VTREE) && as_obj(v)->old == 1) {
            if (!s0_sb_u8(sb, S0V_PARENT_VTREE) || !s0_sb_u64(sb, (uint64_t)v)) { ok = false; goto done; }
        } else if (is_pair(v) || is_obj(v)) {
            Val idv = 0;
            if (vmemo_get(&seen, v, &idv)) {
                if (idv == UINT64_MAX || !s0_sb_u8(sb, S0V_REF) || !s0_sb_u32(sb, (uint32_t)(idv - 1u))) { ok = false; goto done; }
                continue;
            }
            if (is_pair(v)) {
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE(3u);
                stk[top++] = (S0SerItem){ v, 0, S0V_PAIR, 0 };
                stk[top++] = (S0SerItem){ as_pair(v)->cdr, 0, 0, 0 };
                stk[top++] = (S0SerItem){ as_pair(v)->car, 0, 0, 0 };
                continue;
            }
            ObjHdr *o = as_obj(v);
            switch ((ObjKind)o->kind) {
            case OBJ_STR: {
                ObjStr *s = (ObjStr *)o;
                if (s->len == 0) { if (!s0_sb_u8(sb, S0V_EMPTY) || !s0_sb_u8(sb, 0)) { ok = false; goto done; } break; }
                uint8_t stag = (s->has_hash & 2u) ? S0V_SYM_STR : S0V_STR;
                if (s->len > UINT32_MAX || next_id == UINT32_MAX || !s0_sb_u8(sb, stag) ||
                    !s0_sb_u32(sb, (uint32_t)s->len) || !s0_sb_put(sb, s->data, s->len)) { ok = false; goto done; }
                vmemo_put(&seen, v, (Val)(next_id++) + 1u);
                break;
            }
            case OBJ_BIGINT: {
                ObjBigInt *b = (ObjBigInt *)o;
                if (next_id == UINT32_MAX || !s0_sb_u8(sb, S0V_BIGINT) || !s0_sb_put(sb, &b->sign, 1) ||
                    !s0_sb_u32(sb, b->nlimbs) || !s0_sb_put(sb, b->limbs, (size_t)b->nlimbs * sizeof(uint32_t))) {
                    ok = false; goto done;
                }
                vmemo_put(&seen, v, (Val)(next_id++) + 1u);
                break;
            }
            case OBJ_F64: {
                uint64_t bits = 0; memcpy(&bits, &((ObjF64 *)o)->d, 8);
                if (next_id == UINT32_MAX || !s0_sb_u8(sb, S0V_F64) || !s0_sb_u64(sb, bits)) { ok = false; goto done; }
                vmemo_put(&seen, v, (Val)(next_id++) + 1u);
                break;
            }
            case OBJ_VEC: {
                ObjVec *ov = (ObjVec *)o;
                if (ov->len == 0) { if (!s0_sb_u8(sb, S0V_EMPTY) || !s0_sb_u8(sb, 1u)) { ok = false; goto done; } break; }
                if (ov->len > UINT32_MAX) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE(ov->len + 1u);
                stk[top++] = (S0SerItem){ v, (uint32_t)ov->len, S0V_VEC, 0 };
                for (size_t i = ov->len; i > 0; i--) stk[top++] = (S0SerItem){ ov->elems[i - 1u], 0, 0, 0 };
                break;
            }
            case OBJ_I64VEC: {
                ObjI64Vec *iv = (ObjI64Vec *)o;
                if (iv->len == 0) { if (!s0_sb_u8(sb, S0V_EMPTY) || !s0_sb_u8(sb, 2u)) { ok = false; goto done; } break; }
                if (iv->len > UINT32_MAX) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                if (is_nil(iv->root)) {
                    SER_ENSURE(iv->len + 1u);
                    stk[top++] = (S0SerItem){ v, (uint32_t)iv->len, S0V_I64VEC, 0 };
                    for (size_t i = iv->len; i > 0; i--) stk[top++] = (S0SerItem){ iv->elems[i - 1u], 0, 0, 0 };
                } else {
                    if (iv->shift < 5u || iv->shift > 30u || (iv->shift % 5u) != 0) { ok = false; goto done; }
                    SER_ENSURE(2u);
                    stk[top++] = (S0SerItem){ v, (uint32_t)iv->len, S0V_I64VEC_TRIE, iv->shift };
                    stk[top++] = (S0SerItem){ iv->root, 0, 0, iv->shift };
                }
                break;
            }
            case OBJ_VTREE: {
                ObjVTree *vt = (ObjVTree *)o;
                if (vt->count == 0 || vt->count > 32u || it.shift > 30u || (it.shift % 5u) != 0) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE((size_t)vt->count + 1u);
                stk[top++] = (S0SerItem){ v, vt->count, S0V_VTREE, it.shift };
                uint8_t csh = (it.shift > 0) ? (uint8_t)(it.shift - 5u) : 0;
                for (uint32_t i = vt->count; i > 0; i--) stk[top++] = (S0SerItem){ vt->slots[i - 1u], 0, 0, csh };
                break;
            }
            case OBJ_MAP: {
                ObjMap *m = (ObjMap *)o;
                if (m->len == 0) { if (!s0_sb_u8(sb, S0V_EMPTY) || !s0_sb_u8(sb, 3)) { ok = false; goto done; } break; }
                if (m->len > UINT32_MAX || is_nil(m->root)) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE(2u);
                stk[top++] = (S0SerItem){ v, (uint32_t)m->len, S0V_MAP, 0 };
                stk[top++] = (S0SerItem){ m->root, 0, 0, 0 };
                break;
            }
            case OBJ_HLEAF: {
                ObjHLeaf *lf = (ObjHLeaf *)o;
                if (lf->count == 0 || lf->count > UINT32_MAX / 2u) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE((size_t)lf->count * 2u + 1u);
                stk[top++] = (S0SerItem){ v, lf->count, S0V_HLEAF, 0 };
                for (uint32_t i = lf->count; i > 0; i--) {
                    stk[top++] = (S0SerItem){ lf->kv[(i - 1u) * 2u + 1u], 0, 0, 0 };
                    stk[top++] = (S0SerItem){ lf->kv[(i - 1u) * 2u], 0, 0, 0 };
                }
                break;
            }
            case OBJ_HBRANCH: {
                ObjHBranch *br = (ObjHBranch *)o;
                int nc = __builtin_popcount(br->bitmap);
                if (nc <= 0 || it.shift > 60u) { ok = false; goto done; }
                vmemo_put(&seen, v, UINT64_MAX);
                SER_ENSURE((size_t)nc + 1u);
                stk[top++] = (S0SerItem){ v, br->bitmap, S0V_HBRANCH, it.shift };
                for (int i = nc; i > 0; i--) stk[top++] = (S0SerItem){ br->children[i - 1], 0, 0, (uint8_t)(it.shift + 5u) };
                break;
            }
            default: ok = false; goto done;
            }
        } else {
            ok = false; goto done;
        }
    }
done:
    #undef SER_ENSURE
    free(seen.keys); free(seen.vals);
    if (stk != sbuf) free(stk);
    return ok;
}

static inline void s0_deser_obj_push(VM *vm, Val v) {
    if (vm->deser_objs_len == vm->deser_objs_cap) {
        vm->deser_objs_cap = vm->deser_objs_cap ? vm->deser_objs_cap * 2u : 256u;
        vm->deser_objs = xrealloc(vm->deser_objs, vm->deser_objs_cap * sizeof(Val));
    }
    vm->deser_objs[vm->deser_objs_len++] = v;
}

/* Iterative GC-safe binary deserializer: operand stack lives on vm->roots, backrefs on vm->deser_objs. */
static bool s0_deser_val(VM *vm, const uint8_t *buf, size_t len, S0ParentCtx *pctx, Val *out) {
    if (!buf || len == 0) return false;
    size_t rbase = vm->root_top, dbase = vm->deser_objs_len, pos = 0, ops = 0, bm_len = 0, bm_cap = 0, vm_len = 0, vm_cap = 0;
    S0HMeta *bmeta = NULL; S0VMeta *vmeta = NULL;
    ValMemo bm_idx = { NULL, NULL, 0, 0 }, vm_idx = { NULL, NULL, 0, 0 }, nan_memo = { NULL, NULL, 0, 0 };
    #define RD_BYTES(DST, N) do { \
        if (len - pos < (N)) goto fail; \
        memcpy((DST), buf + pos, (N)); \
        pos += (N); \
    } while (0)
    while (pos < len) {
        if ((++ops & 255u) == 0u || vm->nursery_limit == 0) gc_safepoint(vm);
        uint8_t tag = buf[pos++];
        switch (tag) {
        case S0V_NIL: root_push(vm, VAL_NIL); break;
        case S0V_FIX: { int64_t n = 0; RD_BYTES(&n, 8); if (n < FX_MIN || n > FX_MAX) goto fail; root_push(vm, make_fix(n)); break; }
        case S0V_SYM_ID: { uint32_t sid = 0; RD_BYTES(&sid, 4); if (sid >= vm->nsyms) goto fail; root_push(vm, make_sym(sid)); break; }
        case S0V_SYM_NEW: {
            uint32_t sl = 0; RD_BYTES(&sl, 4); if (len - pos < sl) goto fail;
            uint32_t sid = intern_sym_n(vm, (const char *)(buf + pos), sl); pos += sl; root_push(vm, make_sym(sid)); break;
        }
        case S0V_BUILTIN: { uint16_t bid = 0; RD_BYTES(&bid, 2); if (bid >= (uint16_t)B_COUNT) goto fail; root_push(vm, make_builtin(bid)); break; }
        case S0V_EMPTY: {
            uint8_t ek = 0; RD_BYTES(&ek, 1); if (ek > 3u) goto fail;
            root_push(vm, (ek == 0u) ? vm->empty_str : (ek == 1u) ? vm->empty_vec : (ek == 2u) ? vm->empty_i64vec : vm->empty_map); break;
        }
        case S0V_BSTR: { uint8_t b = 0; RD_BYTES(&b, 1); root_push(vm, s0_byte_str(vm, b)); break; }
        case S0V_PARENT: { uint64_t raw = 0; RD_BYTES(&raw, 8); Val pv = (Val)raw; if (!s0_validate_pf_val(vm, pctx, pv)) goto fail; root_push(vm, pv); break; }
        case S0V_PARENT_HAMT: { uint64_t raw = 0; RD_BYTES(&raw, 8); Val pv = (Val)raw; if (!s0_validate_pf_hamt(vm, pctx, pv)) goto fail; root_push(vm, pv); break; }
        case S0V_PARENT_VTREE: { uint64_t raw = 0; RD_BYTES(&raw, 8); Val pv = (Val)raw; if (!s0_validate_pf_vtree(vm, pctx, pv)) goto fail; root_push(vm, pv); break; }
        case S0V_REF: { uint32_t id = 0; RD_BYTES(&id, 4); if ((size_t)id >= vm->deser_objs_len - dbase) goto fail; root_push(vm, vm->deser_objs[dbase + id]); break; }
        case S0V_STR:
        case S0V_SYM_STR: {
            uint32_t sl = 0; RD_BYTES(&sl, 4); if (sl == 0 || len - pos < sl) goto fail;
            Val sv = (tag == S0V_SYM_STR) ? sym_str_val(vm, intern_sym_n(vm, (const char *)(buf + pos), sl)) : make_str_n(vm, (const char *)(buf + pos), sl);
            pos += sl; root_push(vm, sv); s0_deser_obj_push(vm, sv); break;
        }
        case S0V_BIGINT: {
            int8_t sgn = 0; uint32_t nl = 0; RD_BYTES(&sgn, 1); RD_BYTES(&nl, 4);
            if ((sgn != 1 && sgn != -1) || nl < 2u ||
                nl > (UINT32_MAX - sizeof(ObjBigInt)) / sizeof(uint32_t)) goto fail;
            size_t nb = (size_t)nl * sizeof(uint32_t);
            if (len - pos < nb) goto fail;
            ObjBigInt *b = alloc_obj(vm, OBJ_BIGINT, sizeof(ObjBigInt) + nb);
            b->sign = sgn; b->nlimbs = nl; memcpy(b->limbs, buf + pos, nb); pos += nb;
            if (b->limbs[nl - 1u] == 0) goto fail;
            if (nl == 2u) {
                uint64_t mag = (uint64_t)b->limbs[0] | ((uint64_t)b->limbs[1] << 32);
                if (sgn > 0 ? (mag <= (uint64_t)FX_MAX) : (mag <= (uint64_t)FX_MAX + 1ULL)) goto fail;
            }
            Val bv = make_obj_val(b); root_push(vm, bv); s0_deser_obj_push(vm, bv); break;
        }
        case S0V_F64: { uint64_t bits = 0; double d = 0.0; RD_BYTES(&bits, 8); memcpy(&d, &bits, 8); Val fv = make_f64(vm, d); root_push(vm, fv); s0_deser_obj_push(vm, fv); break; }
        case S0V_PAIR: {
            if (vm->root_top - rbase < 2u) goto fail;
            Val d = vm->roots[vm->root_top - 1u], a = vm->roots[vm->root_top - 2u];
            if (s0_is_internal_val(a) || s0_is_internal_val(d)) goto fail;
            Val p = alloc_pair(vm, a, d); vm->root_top -= 2u; root_push(vm, p); s0_deser_obj_push(vm, p); break;
        }
        case S0V_VEC: {
            uint32_t n = 0; RD_BYTES(&n, 4); if (n == 0 || vm->root_top - rbase < (size_t)n) goto fail;
            size_t base = vm->root_top - (size_t)n;
            for (uint32_t i = 0; i < n; i++) if (s0_is_internal_val(vm->roots[base + i])) goto fail;
            Val v = make_vec_raw(vm, n); memcpy(((ObjVec *)as_obj(v))->elems, vm->roots + base, (size_t)n * sizeof(Val));
            vm->root_top = base; root_push(vm, v); s0_deser_obj_push(vm, v); break;
        }
        case S0V_I64VEC: {
            uint32_t n = 0; RD_BYTES(&n, 4);
            if (n == 0 || vm->root_top - rbase < (size_t)n) goto fail;
            size_t base = vm->root_top - (size_t)n;
            for (uint32_t i = 0; i < n; i++) if (!is_int_val(vm->roots[base + i])) goto fail;
            Val v = make_i64vec_from_roots(vm, base, n);
            vm->root_top = base; root_push(vm, v); s0_deser_obj_push(vm, v); break;
        }
        case S0V_HLEAF: {
            uint32_t c = 0; RD_BYTES(&c, 4);
            if (c == 0 || c > UINT32_MAX / 2u || vm->root_top - rbase < (size_t)c * 2u) goto fail;
            size_t base = vm->root_top - (size_t)c * 2u;
            for (size_t i = 0; i < (size_t)c * 2u; i++) if (s0_is_internal_val(vm->roots[base + i])) goto fail;
            uint64_t h = lisp_hash(vm, vm->roots[base]);
            uint32_t refl[64], nrefl = 0;
            if (c > 1u && !s0_val_has_nan_memo(vm, vm->roots[base], &nan_memo, pctx)) refl[nrefl++] = 0;
            for (uint32_t i = 1; i < c; i++) {
                Val ki = vm->roots[base + (size_t)i * 2u];
                if (lisp_hash(vm, ki) != h) goto fail;
                if (s0_val_has_nan_memo(vm, ki, &nan_memo, pctx)) continue;
                if (nrefl >= 64u) goto fail;
                for (uint32_t j = 0; j < nrefl; j++) {
                    if (key_equal(vm, vm->roots[base + (size_t)refl[j] * 2u], ki)) goto fail;
                }
                refl[nrefl++] = i;
            }
            ObjHLeaf *lf = alloc_obj(vm, OBJ_HLEAF, sizeof(ObjHLeaf) + (size_t)c * 2u * sizeof(Val));
            lf->hash = h; lf->count = c;
            memcpy(lf->kv, vm->roots + base, (size_t)c * 2u * sizeof(Val));
            Val lv = make_obj_val(lf);
            vm->root_top = base; root_push(vm, lv); s0_deser_obj_push(vm, lv); break;
        }
        case S0V_HBRANCH: {
            uint8_t sh = 0; uint32_t bm = 0; RD_BYTES(&sh, 1); RD_BYTES(&bm, 4);
            if (bm == 0 || sh > 60u || (sh % 5u) != 0) goto fail;
            int nc = __builtin_popcount(bm);
            if (vm->root_top - rbase < (size_t)nc) goto fail;
            size_t base = vm->root_top - (size_t)nc;
            if (nc == 1 && is_obj_kind(vm->roots[base], OBJ_HLEAF)) goto fail;
            uint64_t pmask = (sh == 0) ? 0ULL : ((1ULL << sh) - 1ULL), ref_h = 0;
            uint32_t tot = 0, rem = bm;
            for (int i = 0; i < nc; i++) {
                uint32_t bidx = (uint32_t)__builtin_ctz(rem); rem &= rem - 1u;
                Val ch = vm->roots[base + (size_t)i];
                uint64_t ch_h; uint32_t ch_n;
                if (is_obj_kind(ch, OBJ_HLEAF)) {
                    ch_h = ((ObjHLeaf *)as_obj(ch))->hash; ch_n = ((ObjHLeaf *)as_obj(ch))->count;
                } else if (is_obj_kind(ch, OBJ_HBRANCH)) {
                    S0HMeta hm; Val midx = 0;
                    if (vmemo_get(&bm_idx, ch, &midx)) hm = bmeta[(size_t)(midx - 1u)];
                    else if (!s0_validate_pf_hamt(vm, pctx, ch) || !s0_pf_hamt_meta(pctx, ch, &hm)) goto fail;
                    if (hm.shift != (uint8_t)(sh + 5u)) goto fail;
                    ch_h = hm.hash; ch_n = hm.entries;
                } else { goto fail; }
                if (((ch_h >> sh) & 31u) != bidx) goto fail;
                if (i == 0) ref_h = ch_h; else if ((ch_h & pmask) != (ref_h & pmask)) goto fail;
                if (tot > UINT32_MAX - ch_n) goto fail;
                tot += ch_n;
            }
            Val bv = make_hbranch(vm, bm, vm->roots + base, nc);
            if (bm_len == bm_cap) { bm_cap = bm_cap ? bm_cap * 2u : 64u; bmeta = xrealloc(bmeta, bm_cap * sizeof(*bmeta)); }
            bmeta[bm_len++] = (S0HMeta){ ref_h, tot, sh };
            vmemo_put(&bm_idx, bv, (Val)bm_len);
            vm->root_top = base; root_push(vm, bv); s0_deser_obj_push(vm, bv); break;
        }
        case S0V_MAP: {
            uint32_t n = 0; RD_BYTES(&n, 4);
            if (n == 0 || vm->root_top - rbase < 1u) goto fail;
            Val rt = vm->roots[vm->root_top - 1u];
            if (is_obj_kind(rt, OBJ_HLEAF)) { if (((ObjHLeaf *)as_obj(rt))->count != n) goto fail; }
            else if (is_obj_kind(rt, OBJ_HBRANCH)) {
                S0HMeta hm; Val midx = 0;
                if (vmemo_get(&bm_idx, rt, &midx)) hm = bmeta[(size_t)(midx - 1u)];
                else if (!s0_validate_pf_hamt(vm, pctx, rt) || !s0_pf_hamt_meta(pctx, rt, &hm)) goto fail;
                if (hm.shift != 0 || hm.entries != n) goto fail;
            } else { goto fail; }
            ObjMap *m = alloc_obj(vm, OBJ_MAP, sizeof(ObjMap));
            m->root = rt; m->len = n; m->hash = 0; m->has_hash = 0;
            Val mv = make_obj_val(m);
            vm->root_top--; root_push(vm, mv); s0_deser_obj_push(vm, mv); break;
        }
        case S0V_VTREE: {
            uint8_t sh = 0, c = 0; RD_BYTES(&sh, 1); RD_BYTES(&c, 1);
            if (c == 0 || c > 32u || sh > 30u || (sh % 5u) != 0 || vm->root_top - rbase < (size_t)c) goto fail;
            size_t base = vm->root_top - (size_t)c; uint64_t tot = 0;
            if (sh == 0) {
                for (uint32_t i = 0; i < c; i++) if (!is_int_val(vm->roots[base + i])) goto fail;
                tot = c;
            } else {
                uint64_t fsz = UINT64_C(1) << sh;
                for (uint32_t i = 0; i < c; i++) {
                    Val ch = vm->roots[base + i]; if (!is_obj_kind(ch, OBJ_VTREE)) goto fail;
                    S0VMeta cm; Val midx = 0;
                    if (vmemo_get(&vm_idx, ch, &midx)) cm = vmeta[(size_t)(midx - 1u)];
                    else if (!s0_validate_pf_vtree(vm, pctx, ch) || !s0_pf_vtree_meta(ch, &cm)) goto fail;
                    if (cm.shift != (uint8_t)(sh - 5u) || cm.entries == 0 || cm.entries > fsz) goto fail;
                    if (i + 1u < c && cm.entries != fsz) goto fail;
                    if (cm.entries > UINT32_MAX - tot) goto fail;
                    tot += cm.entries;
                }
            }
            ObjVTree *vt = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)c * sizeof(Val));
            vt->count = c; memcpy(vt->slots, vm->roots + base, (size_t)c * sizeof(Val));
            Val vv = make_obj_val(vt);
            if (vm_len == vm_cap) { vm_cap = vm_cap ? vm_cap * 2u : 64u; vmeta = xrealloc(vmeta, vm_cap * sizeof(*vmeta)); }
            vmeta[vm_len++] = (S0VMeta){ (uint32_t)tot, sh }; vmemo_put(&vm_idx, vv, (Val)vm_len);
            vm->root_top = base; root_push(vm, vv); s0_deser_obj_push(vm, vv); break;
        }
        case S0V_I64VEC_TRIE: {
            uint32_t n = 0; uint8_t sh = 0; RD_BYTES(&n, 4); RD_BYTES(&sh, 1);
            if (n <= 32u || sh < 5u || sh > 30u || (sh % 5u) != 0 || vm->root_top - rbase < 1u) goto fail;
            if ((uint64_t)n <= (UINT64_C(1) << sh) || (uint64_t)n > (UINT64_C(1) << (sh + 5u))) goto fail;
            Val rt = vm->roots[vm->root_top - 1u]; if (!is_obj_kind(rt, OBJ_VTREE)) goto fail;
            S0VMeta vm_m; Val midx = 0;
            if (vmemo_get(&vm_idx, rt, &midx)) vm_m = vmeta[(size_t)(midx - 1u)];
            else if (!s0_validate_pf_vtree(vm, pctx, rt) || !s0_pf_vtree_meta(rt, &vm_m)) goto fail;
            if (vm_m.shift != sh || vm_m.entries != n) goto fail;
            ObjI64Vec *iv = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec));
            iv->len = n; iv->root = rt; iv->shift = sh;
            Val ivv = make_obj_val(iv);
            vm->root_top--; root_push(vm, ivv); s0_deser_obj_push(vm, ivv); break;
        }
        default: goto fail;
        }
    }
    #undef RD_BYTES
    if (vm->root_top != rbase + 1u || s0_is_internal_val(vm->roots[rbase])) goto fail;
    *out = vm->roots[rbase];
    vm->root_top = rbase; vm->deser_objs_len = dbase;
    free(bmeta); free(bm_idx.keys); free(bm_idx.vals); free(vmeta); free(vm_idx.keys); free(vm_idx.vals); free(nan_memo.keys); free(nan_memo.vals);
    return true;
fail:
    vm->root_top = rbase; vm->deser_objs_len = dbase;
    free(bmeta); free(bm_idx.keys); free(bm_idx.vals); free(vmeta); free(vm_idx.keys); free(vm_idx.vals); free(nan_memo.keys); free(nan_memo.vals);
    return false;
}

static bool s0_write_all_fd(int fd, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    while (n > 0) {
        ssize_t w = write(fd, p, n);
        if (w < 0) { if (errno == EINTR) continue; return false; }
        p += (size_t)w; n -= (size_t)w;
    }
    return true;
}

static void s0_atomic_min_u32(uint32_t *dst, uint32_t val) {
    uint32_t cur = __atomic_load_n(dst, __ATOMIC_RELAXED);
    while (val < cur && !__atomic_compare_exchange_n(dst, &cur, val, true, __ATOMIC_RELEASE, __ATOMIC_RELAXED)) {}
}
static void s0_sigmask_ctl(int how, sigset_t *old_set) {
    sigset_t ss; sigemptyset(&ss); sigaddset(&ss, SIGINT); sigaddset(&ss, SIGTERM); sigprocmask(how, &ss, old_set);
}
static bool s0_reap_worker(int w, pid_t *pids) {
    pid_t pid = pids[w];
    if (pid <= 0) return true;
    siginfo_t si; memset(&si, 0, sizeof(si)); int wr, st = 0;
    while ((wr = waitid(P_PID, (id_t)pid, &si, WEXITED | WNOWAIT)) < 0 && errno == EINTR) {}
    sigset_t oset; s0_sigmask_ctl(SIG_BLOCK, &oset);
    __atomic_store_n(&g_pmap_pids[w], 0, __ATOMIC_RELAXED); pids[w] = 0;
    pid_t wp; while ((wp = waitpid(pid, &st, 0)) < 0 && errno == EINTR) {}
    sigprocmask(SIG_SETMASK, &oset, NULL);
    return wr == 0 && wp == pid && WIFEXITED(st) && WEXITSTATUS(st) == 0;
}

/* Self-test only, in a worker that has just taken its nth item (from 1). The Lisp code under test finds the
   worker's process id and n in two globals, so a result shows who computed it. The first item waits until
   every worker has one or has ended: on a busy machine the first worker could otherwise do all the work. */
static void s0_pmap_report_item(VM *vm, S0PmapShared *sh, int nw, uint32_t nth) {
    vm->globals[vm->pmap_report->sym_pid] = make_fix((int64_t)getpid());
    vm->globals[vm->pmap_report->sym_nth] = make_fix((int64_t)nth);
    if (nth > 1) return;
    __atomic_fetch_add(&sh->met, 1u, __ATOMIC_ACQ_REL);
    const struct timespec ms = { 0, 1000000 };
    while (__atomic_load_n(&sh->met, __ATOMIC_ACQUIRE) < (uint32_t)nw) nanosleep(&ms, NULL);
}

/* Executes fn over elems[0..n-1] into ov->elems[0..n-1] across COW fork() workers with
   dynamic work-stealing, incremental decode, early cancellation, and impure-effect fallback. */
static bool s0_pmap_parallel(VM *vm, Val fn, const Val *elems, size_t n, ObjVec *ov) {
    if (!s0_can_pmap_parallel(vm, fn, n)) return false;
    int jobs = s0_effective_jobs(vm), nw = (n < (size_t)jobs) ? (int)n : jobs;
    if (nw > S0_MAX_JOBS) nw = S0_MAX_JOBS;
    gc_collect(vm, true);
    S0ParentCtx pctx; memset(&pctx, 0, sizeof(pctx));
    s0_pctx_init_slabs(vm, &pctx);
    S0PmapShared *sh = mmap(NULL, sizeof(*sh), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    if (sh == MAP_FAILED) { s0_pctx_free(&pctx); return false; }
    sh->next_idx = 0; sh->err_idx = UINT32_MAX;
    for (int i = 0; i < S0_MAX_JOBS; i++) sh->active[i] = UINT32_MAX;
    fflush(stdout); fflush(stderr);
    int rfds[S0_MAX_JOBS], spawned = 0; pid_t pids[S0_MAX_JOBS];
    uint32_t parent_nsyms = vm->nsyms;
    bool fork_ok = true, inst_int = false, inst_term = false;
    struct sigaction old_int, old_term;
    if (!g_stage_active) {
        struct sigaction sa; memset(&sa, 0, sizeof(sa)); sa.sa_handler = bootstrap_signal_handler; sigemptyset(&sa.sa_mask);
        if (sigaction(SIGINT, NULL, &old_int) == 0 && old_int.sa_handler != SIG_IGN) { sigaction(SIGINT, &sa, NULL); inst_int = true; }
        if (sigaction(SIGTERM, NULL, &old_term) == 0 && old_term.sa_handler != SIG_IGN) { sigaction(SIGTERM, &sa, NULL); inst_term = true; }
    }
    for (int w = 0; w < nw; w++) {
        int pfd[2];
        if (pipe(pfd) != 0) { fork_ok = false; break; }
        sigset_t oset;
        s0_sigmask_ctl(SIG_BLOCK, &oset);
        pid_t pid = fork();
        if (pid < 0) { sigprocmask(SIG_SETMASK, &oset, NULL); close(pfd[0]); close(pfd[1]); fork_ok = false; break; }
        if (pid == 0) {
            for (int k = 0; k < spawned; k++) close(rfds[k]);
            close(pfd[0]);
            bool was_stage = (g_stage_active != 0);
            g_stage_active = 0; g_child_pid = 0;
            __atomic_store_n(&g_pmap_npids, 0, __ATOMIC_RELEASE);
            if (was_stage || inst_int) signal(SIGINT, SIG_DFL);
            if (was_stage || inst_term) signal(SIGTERM, SIG_DFL);
            signal(SIGPIPE, SIG_IGN);
            sigprocmask(SIG_SETMASK, &oset, NULL);
            gc_enter_worker(vm);
            S0SerBuf sb = { NULL, 0, 0 };
            volatile uint32_t items = 0;
            for (;;) {
                if (__atomic_load_n(&sh->next_idx, __ATOMIC_RELAXED) >=
                    (uint64_t)__atomic_load_n(&sh->err_idx, __ATOMIC_ACQUIRE)) break;
                uint64_t raw_idx = __atomic_fetch_add(&sh->next_idx, 1u, __ATOMIC_RELAXED);
                if (raw_idx >= (uint64_t)n ||
                    raw_idx >= (uint64_t)__atomic_load_n(&sh->err_idx, __ATOMIC_ACQUIRE)) break;
                volatile uint32_t v_idx = (uint32_t)raw_idx;
                __atomic_store_n(&sh->active[w], (uint32_t)raw_idx, __ATOMIC_RELEASE);
                items++;
                if (vm->pmap_report) s0_pmap_report_item(vm, sh, nw, items);
                TrapFrame tf;
                vm_trap_push(vm, &tf);
                switch (setjmp(tf.env)) {
                case 0: {
                    Val el = elems[v_idx];
                    Val res = unwrap_mv(vm_call(vm, fn, &el, 1));
                    vm_trap_pop(vm, &tf);
                    sb.len = 0;
                    S0PmapHdr hdr = { 0, {0, 0, 0}, v_idx, 0 };
                    if (s0_ser_val(vm, res, parent_nsyms, &pctx, &sb)) {
                        hdr.tag = 1; hdr.len = (uint32_t)sb.len;
                        if (!s0_write_all_fd(pfd[1], &hdr, sizeof(hdr)) ||
                            (hdr.len > 0 && !s0_write_all_fd(pfd[1], sb.data, hdr.len))) _exit(2);
                    } else {
                        hdr.tag = 3;
                        if (!s0_write_all_fd(pfd[1], &hdr, sizeof(hdr))) _exit(2);
                    }
                    gc_safepoint(vm);
                    break;
                }
                case JMP_RETURN: {
                    vm_trap_restore(vm, &tf);
                    S0PmapHdr hdr = { 3, {0, 0, 0}, v_idx, 0 };
                    if (!s0_write_all_fd(pfd[1], &hdr, sizeof(hdr))) _exit(2);
                    break;
                }
                case JMP_IMPURE: {
                    vm_trap_restore(vm, &tf);
                    s0_atomic_min_u32(&sh->err_idx, 0u);
                    S0PmapHdr hdr = { 4, {0, 0, 0}, v_idx, 0 };
                    (void)s0_write_all_fd(pfd[1], &hdr, sizeof(hdr));
                    __atomic_store_n(&sh->active[w], UINT32_MAX, __ATOMIC_RELEASE);
                    free(sb.data); free(pctx.pf_slabs); close(pfd[1]); _exit(0);
                }
                default: {
                    vm_trap_restore(vm, &tf);
                    s0_atomic_min_u32(&sh->err_idx, v_idx);
                    uint32_t mlen = (uint32_t)strlen(vm->err_msg);
                    if (mlen > 2047u) mlen = 2047u;
                    S0PmapHdr hdr = { 2, {0, 0, 0}, v_idx, mlen };
                    if (!s0_write_all_fd(pfd[1], &hdr, sizeof(hdr)) ||
                        (mlen > 0 && !s0_write_all_fd(pfd[1], vm->err_msg, mlen))) _exit(2);
                    __atomic_store_n(&sh->active[w], UINT32_MAX, __ATOMIC_RELEASE);
                    free(sb.data); free(pctx.pf_slabs); close(pfd[1]); _exit(0);
                }
                }
                __atomic_store_n(&sh->active[w], UINT32_MAX, __ATOMIC_RELEASE);
            }
            size_t held = vm->young_bytes + vm->old_bytes;
            sh->stat[w] = (S0WorkerStat){ held > vm->peak_bytes ? held : vm->peak_bytes, vm->nursery_limit, (int64_t)getpid(), items, true };
            if (items == 0) __atomic_fetch_add(&sh->met, 1u, __ATOMIC_ACQ_REL);
            free(sb.data); free(pctx.pf_slabs); close(pfd[1]); _exit(0);
        }
        close(pfd[1]); rfds[spawned] = pfd[0]; pids[spawned] = pid;
        __atomic_store_n(&g_pmap_pids[spawned], pid, __ATOMIC_RELAXED);
        spawned++; __atomic_store_n(&g_pmap_npids, spawned, __ATOMIC_RELEASE);
        sigprocmask(SIG_SETMASK, &oset, NULL);
    }
    if (!fork_ok) {
        __atomic_store_n(&sh->err_idx, 0u, __ATOMIC_RELEASE);
        for (int w = 0; w < spawned; w++) { kill(pids[w], SIGKILL); close(rfds[w]); }
        for (int w = 0; w < spawned; w++) (void)s0_reap_worker(w, pids);
        __atomic_store_n(&g_pmap_npids, 0, __ATOMIC_RELEASE);
        if (inst_int) sigaction(SIGINT, &old_int, NULL);
        if (inst_term) sigaction(SIGTERM, &old_term, NULL);
        munmap(sh, sizeof(*sh)); s0_pctx_free(&pctx); return false;
    }
    /* Freeze the fork-time old-gen allowlist BEFORE decoding any post-fork worker results. */
    s0_pctx_ensure_objs(vm, &pctx);
    /* Stream worker pipes via poll() with strict global in-flight cap, early error cancel, and EOF reaping. */
    uint8_t *slot_state = xcalloc(n, 1); char err_buf[2048]; err_buf[0] = '\0';
    uint32_t earliest_err = UINT32_MAX; size_t prefix_done = 0, total_wire = 0, inflight_bytes = 0;
    S0PipeRx rxs[S0_MAX_JOBS]; struct pollfd pfds[S0_MAX_JOBS];
    int open_cnt = spawned; bool proto_err = false, saw_impure = false;
    for (int w = 0; w < spawned; w++) { memset(&rxs[w], 0, sizeof(rxs[w])); pfds[w].fd = rfds[w]; pfds[w].events = POLLIN; pfds[w].revents = 0; }
    while (open_cnt > 0 && !proto_err && !saw_impure) {
        int pr = poll(pfds, (nfds_t)spawned, (earliest_err < UINT32_MAX) ? 10 : -1);
        if (pr < 0) { if (errno == EINTR) continue; proto_err = true; break; }
        for (int w = 0; w < spawned && !proto_err && !saw_impure; w++) {
            if (pfds[w].fd < 0 || pfds[w].revents == 0) continue;
            if (pfds[w].revents & POLLNVAL) { proto_err = true; break; }
            if (!(pfds[w].revents & (POLLIN | POLLHUP | POLLERR))) continue;
            S0PipeRx *rx = &rxs[w];
            if (rx->skip_rem > 0) {
                uint8_t trash[16384]; size_t want = rx->skip_rem < sizeof(trash) ? rx->skip_rem : sizeof(trash);
                ssize_t got = read(pfds[w].fd, trash, want);
                if (got < 0) { if (errno == EINTR) continue; proto_err = true; break; }
                if (got == 0) { proto_err = true; break; }
                rx->skip_rem -= (uint32_t)got; if (rx->skip_rem == 0) { rx->has_hdr = false; rx->hgot = 0; }
            } else if (!rx->has_hdr) {
                ssize_t got = read(pfds[w].fd, rx->hbuf + rx->hgot, sizeof(S0PmapHdr) - rx->hgot);
                if (got < 0) { if (errno == EINTR) continue; proto_err = true; break; }
                if (got == 0) {
                    close(pfds[w].fd); pfds[w].fd = -1; open_cnt--;
                    if (rx->hgot != 0 || !s0_reap_worker(w, pids) || __atomic_load_n(&sh->active[w], __ATOMIC_ACQUIRE) != UINT32_MAX) { proto_err = true; break; }
                    continue;
                }
                rx->hgot += (uint32_t)got;
                if (rx->hgot < sizeof(S0PmapHdr)) continue;
                memcpy(&rx->hdr, rx->hbuf, sizeof(S0PmapHdr));
                if (rx->hdr.tag < 1 || rx->hdr.tag > 4 || rx->hdr.idx >= n || rx->hdr.len > S0_SER_MAX_BYTES) { proto_err = true; break; }
                if (rx->hdr.tag == 4) { if (rx->hdr.len != 0) proto_err = true; else saw_impure = true; break; }
                if (slot_state[rx->hdr.idx] != 0) { proto_err = true; break; }
                if ((rx->hdr.tag == 1 && rx->hdr.len == 0) || (rx->hdr.tag == 2 && rx->hdr.len > 2047u) ||
                    (rx->hdr.tag == 3 && rx->hdr.len != 0)) { proto_err = true; break; }
                if (rx->hdr.tag == 3) {
                    slot_state[rx->hdr.idx] = 3; rx->hgot = 0;
                    while (prefix_done < n && slot_state[prefix_done] != 0) prefix_done++;
                } else if (rx->hdr.tag == 2 && rx->hdr.len == 0) {
                    slot_state[rx->hdr.idx] = 2;
                    if (rx->hdr.idx < earliest_err) { earliest_err = rx->hdr.idx; err_buf[0] = '\0'; }
                    rx->hgot = 0;
                    while (prefix_done < n && slot_state[prefix_done] != 0) prefix_done++;
                } else if ((rx->hdr.tag == 1 && (total_wire >= S0_PMAP_WIRE_CAP || rx->hdr.len > S0_PMAP_WIRE_CAP - total_wire)) ||
                           inflight_bytes >= S0_PMAP_WIRE_CAP || rx->hdr.len > S0_PMAP_WIRE_CAP - inflight_bytes) {
                    slot_state[rx->hdr.idx] = 3; rx->skip_rem = rx->hdr.len; rx->has_hdr = true;
                    if (rx->hdr.tag == 2 && rx->hdr.idx < earliest_err) earliest_err = rx->hdr.idx;
                    while (prefix_done < n && slot_state[prefix_done] != 0) prefix_done++;
                } else {
                    if (rx->hdr.tag == 1) total_wire += rx->hdr.len;
                    inflight_bytes += rx->hdr.len;
                    rx->pay = xmalloc(rx->hdr.len); rx->pgot = 0; rx->has_hdr = true;
                }
            } else {
                ssize_t got = read(pfds[w].fd, rx->pay + rx->pgot, rx->hdr.len - rx->pgot);
                if (got < 0) { if (errno == EINTR) continue; proto_err = true; break; }
                if (got == 0) { proto_err = true; break; }
                rx->pgot += (uint32_t)got;
                if (rx->pgot < rx->hdr.len) continue;
                if (rx->hdr.tag == 1) {
                    Val dv = VAL_NIL;
                    bool dok = s0_deser_val(vm, rx->pay, rx->hdr.len, &pctx, &dv);
                    free(rx->pay); rx->pay = NULL; inflight_bytes -= rx->hdr.len; rx->has_hdr = false; rx->hgot = rx->pgot = 0;
                    if (!dok) { proto_err = true; break; }
                    gc_store(vm, &ov->h, &ov->elems[rx->hdr.idx], dv);
                    slot_state[rx->hdr.idx] = 1;
                } else {
                    slot_state[rx->hdr.idx] = 2;
                    if (rx->hdr.idx < earliest_err) {
                        earliest_err = rx->hdr.idx;
                        memcpy(err_buf, rx->pay, rx->hdr.len); err_buf[rx->hdr.len] = '\0';
                    }
                    free(rx->pay); rx->pay = NULL; inflight_bytes -= rx->hdr.len; rx->has_hdr = false; rx->hgot = rx->pgot = 0;
                }
                while (prefix_done < n && slot_state[prefix_done] != 0) prefix_done++;
            }
        }
        /* Cancel and reap workers running past an already-received error (or all once prefix is ready). */
        if (!proto_err && !saw_impure && earliest_err < UINT32_MAX) {
            bool all_cancel = (prefix_done >= (size_t)earliest_err);
            for (int k = 0; k < spawned; k++) {
                if (pfds[k].fd < 0) continue;
                uint32_t cur = __atomic_load_n(&sh->active[k], __ATOMIC_ACQUIRE);
                if (all_cancel || (cur > earliest_err && cur != UINT32_MAX)) {
                    kill(pids[k], SIGKILL);
                    close(pfds[k].fd); pfds[k].fd = -1; open_cnt--;
                    if (rxs[k].pay) { inflight_bytes -= rxs[k].hdr.len; free(rxs[k].pay); rxs[k].pay = NULL; }
                    (void)s0_reap_worker(k, pids);
                }
            }
        }
    }
    if (proto_err || saw_impure) {
        __atomic_store_n(&sh->err_idx, 0u, __ATOMIC_RELEASE);
        for (int w = 0; w < spawned; w++) if (pids[w] > 0) kill(pids[w], SIGKILL);
    }
    for (int w = 0; w < spawned; w++) {
        if (pfds[w].fd >= 0) close(pfds[w].fd);
        free(rxs[w].pay);
    }
    for (int w = 0; w < spawned; w++) (void)s0_reap_worker(w, pids);
    __atomic_store_n(&g_pmap_npids, 0, __ATOMIC_RELEASE);
    if (inst_int) sigaction(SIGINT, &old_int, NULL);
    if (inst_term) sigaction(SIGTERM, &old_term, NULL);
    if (vm->pmap_report && !saw_impure && !proto_err) {
        vm->pmap_report->workers = spawned;
        memcpy(vm->pmap_report->stat, sh->stat, sizeof(sh->stat));
    }
    munmap(sh, sizeof(*sh));
    s0_pctx_free(&pctx);
    if (saw_impure || proto_err) { free(slot_state); return false; }
    CompCleanup cc_slots;
    vm_cleanup_push(vm, &cc_slots, slot_state);
    for (size_t i = 0; i < n; i++) {
        uint8_t st = slot_state[i];
        if (st == 1) continue;
        if (st == 2 && i == earliest_err) vm_errorf(vm, "%s", err_buf);
        /* st == 3 (non-serializable/return-val/wire-cap) or st == 0 (canceled/uncached): recompute serially. */
        Val el = elems[i];
        Val v = unwrap_mv(vm_call(vm, fn, &el, 1));
        gc_store(vm, &ov->h, &ov->elems[i], v);
    }
    vm_cleanup_pop(vm, &cc_slots);
    free(slot_state);
    return true;
}

static Val s0_pack_free_f64v(VM *vm, double *va, size_t n, bool is_s) {
    CompCleanup cc; vm_cleanup_push(vm, &cc, va);
    Val res = pack_f64_vec(vm, va, n, is_s);
    vm_cleanup_pop(vm, &cc); free(va); return res;
}

static Val s0_cxr(VM *vm, Val v, bool c1, bool c2, const char *nm) {
    Val d = is_nil(v) ? VAL_NIL : (is_pair(v) ? (c1 ? as_pair(v)->car : as_pair(v)->cdr) : (vm_errorf(vm, "%s on non-pair", nm), VAL_NIL));
    if (is_nil(d)) return VAL_NIL;
    if (!is_pair(d)) vm_errorf(vm, "%s on non-pair", nm);
    return c2 ? as_pair(d)->car : as_pair(d)->cdr;
}

static Val call_builtin(VM *vm, BuiltinId bid, const Val *a, uint32_t argc) {
    Val T = make_sym(vm->sp_syms.t);
    #define B_PRED1(BID, NM, EXPR) case BID: if (argc != 1) vm_errorf(vm, NM " expects 1 arg"); return (EXPR) ? T : VAL_NIL
    #define B_FX_CMP(BID, NM, OP) case BID: if (argc != 2) vm_errorf(vm, NM " expects 2 args"); \
        { int64_t _x = val_to_fx61(vm, a[0], NM), _y = val_to_fx61(vm, a[1], NM); return (_x OP _y) ? T : VAL_NIL; }
    #define B_FX_BIT(BID, NM, OP) case BID: if (argc != 2) vm_errorf(vm, NM " expects 2 args"); \
        { uint64_t _x = (uint64_t)val_to_fx61(vm, a[0], NM), _y = (uint64_t)val_to_fx61(vm, a[1], NM); return make_fix(to_fx61_i64((int64_t)(_x OP _y))); }
    #define B_F64_BIN(BID, NM, OP) case BID: if (argc != 2) vm_errorf(vm, NM " expects 2 args"); \
        { double _x = expect_double(vm, a[0], NM), _y = expect_double(vm, a[1], NM); return make_f64(vm, _x OP _y); }
    switch (bid) {
    case B_CONS: if (argc != 2) vm_errorf(vm, "cons expects 2 args"); return alloc_pair(vm, a[0], a[1]);
    case B_CAR: if (argc != 1) vm_errorf(vm, "car expects 1 arg"); return is_nil(a[0]) ? VAL_NIL : (is_pair(a[0]) ? as_pair(a[0])->car : (vm_errorf(vm, "car on non-pair"), VAL_NIL));
    case B_CDR: if (argc != 1) vm_errorf(vm, "cdr expects 1 arg"); return is_nil(a[0]) ? VAL_NIL : (is_pair(a[0]) ? as_pair(a[0])->cdr : (vm_errorf(vm, "cdr on non-pair"), VAL_NIL));
    case B_CADR: if (argc != 1) vm_errorf(vm, "cadr expects 1 arg"); return s0_cxr(vm, a[0], false, true, "cadr");
    case B_CDDR: if (argc != 1) vm_errorf(vm, "cddr expects 1 arg"); return s0_cxr(vm, a[0], false, false, "cddr");
    case B_CAAR: if (argc != 1) vm_errorf(vm, "caar expects 1 arg"); return s0_cxr(vm, a[0], true, true, "caar");
    case B_CDAR: if (argc != 1) vm_errorf(vm, "cdar expects 1 arg"); return s0_cxr(vm, a[0], true, false, "cdar");
    case B_LIST: { Val res = VAL_NIL; for (uint32_t i = argc; i > 0; i--) res = alloc_pair(vm, a[i - 1], res); return res; }
    B_PRED1(B_NULL, "null", is_nil(a[0])); B_PRED1(B_NOT, "not", is_nil(a[0]));
    B_PRED1(B_PAIRP, "pairp", is_pair(a[0])); B_PRED1(B_SYMBOLP, "symbolp", is_sym(a[0]));
    B_PRED1(B_STRINGP, "stringp", is_obj_kind(a[0], OBJ_STR)); B_PRED1(B_NUMBERP, "numberp", is_int_val(a[0]));
    B_PRED1(B_FIXNUMP, "fixnump", is_fixnum_val(a[0])); B_PRED1(B_FUNCTIONP, "functionp", is_builtin(a[0]) || is_obj_kind(a[0], OBJ_CLO));
    case B_EQ: if (argc != 2) vm_errorf(vm, "eq expects 2 args"); return (a[0] == a[1]) ? T : VAL_NIL;
    case B_EQUAL: if (argc != 2) vm_errorf(vm, "equal expects 2 args"); return lisp_equal(vm, a[0], a[1]) ? T : VAL_NIL;
    case B_APPEND: {
        if (argc == 0) return VAL_NIL;
        Val *buf = NULL;
        size_t n = 0, cap = 0;
        for (uint32_t i = 0; i + 1 < argc; i++) {
            Val cur = a[i];
            while (is_pair(cur)) {
                if (n == cap) { cap = cap ? cap * 2u : 64u; buf = xrealloc(buf, cap * sizeof(Val)); }
                buf[n++] = as_pair(cur)->car;
                cur = as_pair(cur)->cdr;
            }
            if (!is_nil(cur)) { free(buf); vm_errorf(vm, "append expects proper list"); }
        }
        Val res = a[argc - 1];
        CompCleanup cc_app;
        vm_cleanup_push(vm, &cc_app, buf);
        for (size_t i = n; i > 0; i--) res = alloc_pair(vm, buf[i - 1], res);
        vm_cleanup_pop(vm, &cc_app);
        free(buf);
        return res;
    }
    case B_REVERSE: {
        if (argc != 1) vm_errorf(vm, "reverse expects 1 arg");
        Val cur = a[0], res = VAL_NIL;
        while (is_pair(cur)) { res = alloc_pair(vm, as_pair(cur)->car, res); cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) vm_errorf(vm, "reverse expects proper list");
        return res;
    }
    case B_LENGTH: {
        if (argc != 1) vm_errorf(vm, "length expects 1 arg");
        if (is_obj_kind(a[0], OBJ_STR)) return int_from_u64(vm, ((ObjStr *)as_obj(a[0]))->len);
        if (is_obj_kind(a[0], OBJ_VEC)) return int_from_u64(vm, ((ObjVec *)as_obj(a[0]))->len);
        uint64_t n = 0; Val cur = a[0];
        while (is_pair(cur)) { n++; cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) vm_errorf(vm, "length expects proper list");
        return int_from_u64(vm, n);
    }
    case B_NTH: {
        if (argc != 2) vm_errorf(vm, "nth expects 2 args");
        int64_t idx = expect_i64(vm, a[0], "nth");
        if (idx < 0) return VAL_NIL;
        Val cur = a[1];
        while (idx > 0 && is_pair(cur)) { cur = as_pair(cur)->cdr; idx--; }
        return is_pair(cur) ? as_pair(cur)->car : VAL_NIL;
    }
    case B_ELT: {
        if (argc != 2) vm_errorf(vm, "elt expects 2 args");
        Val seq = a[0]; int64_t idx = expect_i64(vm, a[1], "elt");
        if (is_obj_kind(seq, OBJ_VEC)) { ObjVec *ov = (ObjVec *)as_obj(seq); return ov->elems[resolve_index(vm, idx, ov->len, "vec-ref")]; }
        if (is_obj_kind(seq, OBJ_STR)) { ObjStr *s = (ObjStr *)as_obj(seq); return s0_byte_str(vm, (unsigned char)s->data[resolve_index(vm, idx, s->len, "elt string")]); }
        if (idx < 0) return VAL_NIL;
        Val cur = seq;
        while (idx > 0 && is_pair(cur)) { cur = as_pair(cur)->cdr; idx--; }
        return is_pair(cur) ? as_pair(cur)->car : VAL_NIL;
    }
    case B_ASSOC: {
        if (argc != 2) vm_errorf(vm, "assoc expects 2 args");
        for (Val cur = a[1]; is_pair(cur); cur = as_pair(cur)->cdr) {
            Val ent = as_pair(cur)->car;
            if (is_pair(ent) && lisp_equal(vm, as_pair(ent)->car, a[0])) return ent;
        }
        return VAL_NIL;
    }
    case B_MEMBER: {
        if (argc != 2) vm_errorf(vm, "member expects 2 args");
        for (Val cur = a[1]; is_pair(cur); cur = as_pair(cur)->cdr) {
            if (lisp_equal(vm, as_pair(cur)->car, a[0])) return cur;
        }
        return VAL_NIL;
    }
    case B_ADD: {
        if (argc == 2 && is_fix(a[0]) && is_fix(a[1])) return int_from_i64(vm, unbox_fix(a[0]) + unbox_fix(a[1]));
        Val acc = make_fix(0);
        for (uint32_t i = 0; i < argc; i++) { if (!is_int_val(a[i])) vm_errorf(vm, "+ expects integers"); acc = int_add(vm, acc, a[i]); }
        return acc;
    }
    case B_SUB: {
        if (argc == 0) vm_errorf(vm, "- expects at least 1 arg");
        if (argc == 1) { if (!is_int_val(a[0])) vm_errorf(vm, "- expects integer"); return int_neg(vm, a[0]); }
        if (argc == 2 && is_fix(a[0]) && is_fix(a[1])) return int_from_i64(vm, unbox_fix(a[0]) - unbox_fix(a[1]));
        if (!is_int_val(a[0])) vm_errorf(vm, "- expects integers");
        Val acc = a[0];
        for (uint32_t i = 1; i < argc; i++) { if (!is_int_val(a[i])) vm_errorf(vm, "- expects integers"); acc = int_sub(vm, acc, a[i]); }
        return acc;
    }
    case B_MUL: {
        if (argc == 2 && is_fix(a[0]) && is_fix(a[1])) return int_mul(vm, a[0], a[1]);
        Val acc = make_fix(1);
        for (uint32_t i = 0; i < argc; i++) { if (!is_int_val(a[i])) vm_errorf(vm, "* expects integers"); acc = int_mul(vm, acc, a[i]); }
        return acc;
    }
    case B_DIV:
    case B_MOD: {
        const char *nm = (bid == B_DIV) ? "/" : "mod";
        if (argc != 2) vm_errorf(vm, "%s expects 2 args", nm);
        if (!is_int_val(a[0]) || !is_int_val(a[1])) vm_errorf(vm, "%s expects integers", nm);
        Val out = make_fix(0);
        int_divmod_floor(vm, a[0], a[1], bid == B_DIV ? &out : NULL, bid == B_MOD ? &out : NULL);
        return out;
    }
    case B_LT: if (argc != 2) vm_errorf(vm, "< expects 2 args"); return (num_cmp(vm, a[0], a[1], "<") == -1) ? T : VAL_NIL;
    case B_GT: if (argc != 2) vm_errorf(vm, "> expects 2 args"); return (num_cmp(vm, a[0], a[1], ">") == 1) ? T : VAL_NIL;
    case B_LE: if (argc != 2) vm_errorf(vm, "<= expects 2 args"); return (num_cmp(vm, a[0], a[1], "<=") <= 0) ? T : VAL_NIL;
    case B_GE: if (argc != 2) vm_errorf(vm, ">= expects 2 args"); { int c = num_cmp(vm, a[0], a[1], ">="); return (c == 0 || c == 1) ? T : VAL_NIL; }
    case B_NUMEQ: if (argc != 2) vm_errorf(vm, "= expects 2 args"); return (num_cmp(vm, a[0], a[1], "=") == 0) ? T : VAL_NIL;
    /* 61-bit wrapping fixnum & bitwise */
    B_FX_BIT(B_FX_ADD, "fx+", +);
    case B_FX_SUB:
        if (argc == 1) return make_fix(to_fx61_i64((int64_t)(0ULL - (uint64_t)val_to_fx61(vm, a[0], "fx-"))));
        if (argc == 2) { uint64_t x = (uint64_t)val_to_fx61(vm, a[0], "fx-"), y = (uint64_t)val_to_fx61(vm, a[1], "fx-"); return make_fix(to_fx61_i64((int64_t)(x - y))); }
        vm_errorf(vm, "fx- expects 1 or 2 args");
    B_FX_BIT(B_FX_MUL, "fx*", *);
    case B_FX_DIV: if (argc != 2) vm_errorf(vm, "fx/ expects 2 args"); { int64_t x = val_to_fx61(vm, a[0], "fx/"), y = val_to_fx61(vm, a[1], "fx/"); if (y == 0) vm_errorf(vm, "Division by zero in fx/"); int64_t q = x / y, r = x % y; if (r != 0 && ((r < 0) != (y < 0))) q -= 1; return make_fix(to_fx61_i64(q)); }
    case B_FX_MOD: if (argc != 2) vm_errorf(vm, "fxmod expects 2 args"); { int64_t x = val_to_fx61(vm, a[0], "fxmod"), y = val_to_fx61(vm, a[1], "fxmod"); if (y == 0) vm_errorf(vm, "Modulo by zero in fxmod"); int64_t r = x % y; if (r != 0 && ((r < 0) != (y < 0))) r += y; return make_fix(to_fx61_i64(r)); }
    B_FX_CMP(B_FX_LT, "fx<", <); B_FX_CMP(B_FX_GT, "fx>", >);
    B_FX_CMP(B_FX_LE, "fx<=", <=); B_FX_CMP(B_FX_GE, "fx>=", >=); B_FX_CMP(B_FX_EQ, "fx=", ==);
    B_FX_BIT(B_FXAND, "fxand", &); B_FX_BIT(B_FXOR, "fxor", |); B_FX_BIT(B_FXXOR, "fxxor", ^);
    case B_FXSHL: if (argc != 2) vm_errorf(vm, "fxshl expects 2 args"); { uint64_t x = (uint64_t)val_to_fx61(vm, a[0], "fxshl"); unsigned s = (unsigned)(val_to_fx61(vm, a[1], "fxshl") & 63); return make_fix(s >= 61u ? 0 : to_fx61_i64((int64_t)(x << s))); }
    case B_FXSHR: if (argc != 2) vm_errorf(vm, "fxshr expects 2 args"); { int64_t x = val_to_fx61(vm, a[0], "fxshr"); unsigned s = (unsigned)(val_to_fx61(vm, a[1], "fxshr") & 63); if (s >= 61u) return make_fix(x < 0 ? -1 : 0); return make_fix(to_fx61_i64((x < 0) ? (int64_t)(~((~(uint64_t)x) >> s)) : (int64_t)((uint64_t)x >> s))); }
    /* Strings */
    case B_STR_LEN: if (argc != 1) vm_errorf(vm, "string-length expects 1 arg"); return int_from_u64(vm, expect_str(vm, a[0], "string-length")->len);
    case B_STR_REF: {
        if (argc != 2) vm_errorf(vm, "string-ref expects 2 args");
        ObjStr *s = expect_str(vm, a[0], "string-ref");
        return s0_byte_str(vm, (unsigned char)s->data[resolve_index(vm, expect_i64(vm, a[1], "string-ref"), s->len, "string-ref")]);
    }
    case B_SUBSTRING: {
        if (argc != 3) vm_errorf(vm, "substring expects 3 args");
        ObjStr *s = expect_str(vm, a[0], "substring");
        int64_t st = expect_i64(vm, a[1], "substring"), en = expect_i64(vm, a[2], "substring"), n = (int64_t)s->len;
        if (st < 0) { st += n; if (st < 0) st = 0; } if (st > n) st = n;
        if (en < 0) { en += n; if (en < 0) en = 0; } if (en > n) en = n;
        if (en <= st) return vm->empty_str;
        if (st == 0 && en == n) return a[0];
        if (en - st == 1) return s0_byte_str(vm, (unsigned char)s->data[st]);
        return make_str_n(vm, s->data + st, (size_t)(en - st));
    }
    case B_STR_APPEND: {
        size_t tot = 0; uint32_t nonempty = 0, last_ne = 0;
        for (uint32_t i = 0; i < argc; i++) {
            size_t sl = expect_str(vm, a[i], "string-append")->len;
            if (sl > SIZE_MAX - sizeof(ObjStr) - 1u - tot) vm_errorf(vm, "string-append length overflow");
            tot += sl; if (sl > 0) { nonempty++; last_ne = i; }
        }
        if (tot == 0) return vm->empty_str;
        if (nonempty == 1) return a[last_ne];
        ObjStr *out = alloc_obj(vm, OBJ_STR, sizeof(ObjStr) + tot + 1);
        out->len = tot; out->hash = 0; out->has_hash = 0;
        size_t pos = 0;
        for (uint32_t i = 0; i < argc; i++) {
            ObjStr *si = (ObjStr *)as_obj(a[i]);
            if (si->len > 0) { memcpy(out->data + pos, si->data, si->len); pos += si->len; }
        }
        out->data[tot] = '\0'; return make_obj_val(out);
    }
    case B_STR_DOWNCASE: {
        if (argc != 1) vm_errorf(vm, "string-downcase expects 1 arg");
        ObjStr *s = expect_str(vm, a[0], "string-downcase");
        if (s->len == 0) return vm->empty_str;
        if (s->has_hash & 4u) return a[0];
        bool has_upper = false;
        for (size_t i = 0; i < s->len; i++) { unsigned char c = (unsigned char)s->data[i]; if (c >= 'A' && c <= 'Z') { has_upper = true; break; } }
        if (!has_upper) { if (!(vm->in_pmap_worker && s->h.old == 1)) s->has_hash |= 4u; return a[0]; }
        ObjStr *out = alloc_obj(vm, OBJ_STR, sizeof(ObjStr) + s->len + 1);
        out->len = s->len; out->hash = 0; out->has_hash = 4u;
        for (size_t i = 0; i < s->len; i++) { unsigned char c = (unsigned char)s->data[i]; out->data[i] = (c >= 'A' && c <= 'Z') ? (char)(c + ('a' - 'A')) : (char)c; }
        out->data[s->len] = '\0'; return make_obj_val(out);
    }
    case B_CHAR_CODE: {
        if (argc != 1) vm_errorf(vm, "char-code expects 1 arg");
        ObjStr *s = expect_str(vm, a[0], "char-code");
        return make_fix(s->len > 0 ? (unsigned char)s->data[0] : 0);
    }
    case B_CHAR_CODE_AT: {
        if (argc != 2) vm_errorf(vm, "char-code-at expects 2 args");
        ObjStr *s = expect_str(vm, a[0], "char-code-at");
        return make_fix((unsigned char)s->data[resolve_index(vm, expect_i64(vm, a[1], "char-code-at"), s->len, "char-code-at")]);
    }
    case B_STR_EQ_AT: {
        if (argc != 3) vm_errorf(vm, "string-eq-at expects 3 args");
        ObjStr *s = expect_str(vm, a[0], "string-eq-at");
        int64_t off = expect_i64(vm, a[1], "string-eq-at");
        ObjStr *pat = expect_str(vm, a[2], "string-eq-at");
        if (off < 0 || (uint64_t)off > s->len || pat->len > s->len - (size_t)off) return VAL_NIL;
        return (memcmp(s->data + off, pat->data, pat->len) == 0) ? T : VAL_NIL;
    }
    case B_STR_FIND: {
        if (argc != 3) vm_errorf(vm, "string-find expects 3 args");
        ObjStr *hay = expect_str(vm, a[0], "string-find"), *ndl = expect_str(vm, a[1], "string-find");
        int64_t st = expect_i64(vm, a[2], "string-find");
        if (st < 0) st = 0;
        if ((uint64_t)st > hay->len) return make_fix(-1);
        size_t pos = (size_t)st;
        if (ndl->len == 0) return int_from_u64(vm, pos);
        if (ndl->len > hay->len - pos) return make_fix(-1);
        size_t limit = hay->len - ndl->len; char first = ndl->data[0];
        for (size_t i = pos; i <= limit; i++)
            if (hay->data[i] == first && memcmp(hay->data + i, ndl->data, ndl->len) == 0) return int_from_u64(vm, i);
        return make_fix(-1);
    }
    case B_BYTES_BYTE:
        if (argc != 1) vm_errorf(vm, "bytes-byte expects 1 arg");
        return s0_byte_str(vm, (unsigned)(s0_bytes_u64_arg(vm, a[0]) & 0xFFu));
    case B_BYTES_U32:
    case B_BYTES_U64: {
        size_t nb = (bid == B_BYTES_U32) ? 4u : 8u;
        if (argc != 1) vm_errorf(vm, "%s expects 1 arg", nb == 4u ? "bytes-u32" : "bytes-u64");
        uint64_t u = s0_bytes_u64_arg(vm, a[0]);
        char buf[8];
        for (size_t i = 0; i < nb; i++) buf[i] = (char)((u >> (i * 8u)) & 0xFFu);
        return make_str_n(vm, buf, nb);
    }
    case B_BYTES_CONCAT:
    case B_STR_JOIN: {
        bool is_join = (bid == B_STR_JOIN);
        const char *nm = is_join ? "string-join" : "bytes-concat";
        if (argc != (is_join ? 2u : 1u)) vm_errorf(vm, "%s expects %u arg%s", nm, is_join ? 2u : 1u, is_join ? "s" : "");
        ObjStr *sep = is_join ? expect_str(vm, a[1], nm) : NULL;
        size_t tot = 0, count = 0;
        Val cur = a[0];
        while (is_pair(cur)) {
            ObjStr *it = expect_str(vm, as_pair(cur)->car, nm);
            if (it->len > SIZE_MAX - sizeof(ObjStr) - 1u - tot) vm_errorf(vm, "%s length overflow", nm);
            tot += it->len; count++; cur = as_pair(cur)->cdr;
        }
        if (!is_nil(cur)) vm_errorf(vm, "%s expects proper list", nm);
        if (count == 0) return vm->empty_str;
        if (count == 1) return as_pair(a[0])->car; /* native eq-identity for sole element */
        if (sep && sep->len > 0) {
            if ((count - 1u) > (SIZE_MAX - sizeof(ObjStr) - 1u - tot) / sep->len) vm_errorf(vm, "%s length overflow", nm);
            tot += (count - 1u) * sep->len;
        }
        if (tot == 0) return vm->empty_str;
        ObjStr *out = alloc_obj(vm, OBJ_STR, sizeof(ObjStr) + tot + 1);
        out->len = tot; out->hash = 0; out->has_hash = 0;
        size_t pos = 0; cur = a[0];
        for (size_t i = 0; i < count; i++, cur = as_pair(cur)->cdr) {
            if (sep && i > 0 && sep->len > 0) { memcpy(out->data + pos, sep->data, sep->len); pos += sep->len; }
            ObjStr *it = (ObjStr *)as_obj(as_pair(cur)->car);
            if (it->len > 0) { memcpy(out->data + pos, it->data, it->len); pos += it->len; }
        }
        out->data[tot] = '\0';
        return make_obj_val(out);
    }
    case B_STR_TO_SYM: if (argc != 1) vm_errorf(vm, "string-to-symbol expects 1 arg"); { ObjStr *s = expect_str(vm, a[0], "string-to-symbol"); return make_sym(intern_sym_n(vm, s->data, s->len)); }
    case B_SYM_TO_STR:
        if (argc != 1) vm_errorf(vm, "symbol-to-string expects 1 arg");
        return is_sym(a[0]) ? sym_str_val(vm, sym_id(a[0])) :
               is_nil(a[0]) ? make_str_n(vm, "nil", 3) : (vm_errorf(vm, "symbol-to-string expects symbol"), VAL_NIL);
    case B_STR_TO_NUM: {
        if (argc != 1) vm_errorf(vm, "string-to-number expects 1 arg");
        ObjStr *s = expect_str(vm, a[0], "string-to-number");
        Val v = parse_int_str(vm, s->data, s->len, true);
        if (v == VAL_UNDEF) { char shown[1024]; s0_msg_bytes(shown, sizeof(shown), s->data, s->len); vm_errorf(vm, "Invalid integer literal: %s", shown); }
        return v;
    }
    case B_NUM_TO_STR:
        if (argc != 1) vm_errorf(vm, "number-to-string expects 1 arg");
        if (is_int_val(a[0])) return int_to_str_val(vm, a[0]);
        if (is_obj_kind(a[0], OBJ_F64)) return format_sexp_val(vm, a[0]);
        vm_errorf(vm, "number-to-string expects number");
    /* Vectors */
    case B_VEC: { Val v = make_vec_raw(vm, argc); if (argc > 0) memcpy(((ObjVec *)as_obj(v))->elems, a, argc * sizeof(Val)); return v; }
    case B_VEC_REF: if (argc != 2) vm_errorf(vm, "vec-ref expects 2 args"); { ObjVec *ov = expect_vec(vm, a[0], "vec-ref"); return ov->elems[resolve_index(vm, expect_i64(vm, a[1], "vec-ref"), ov->len, "vec-ref")]; }
    case B_VEC_SET: {
        if (argc != 3) vm_errorf(vm, "vec-set expects 3 args");
        ObjVec *ov = expect_vec(vm, a[0], "vec-set"); size_t idx = resolve_index(vm, expect_i64(vm, a[1], "vec-set"), ov->len, "vec-set");
        Val nv = make_vec_raw(vm, ov->len); ObjVec *nov = (ObjVec *)as_obj(nv);
        memcpy(nov->elems, ov->elems, ov->len * sizeof(Val)); nov->elems[idx] = a[2]; return nv;
    }
    case B_VEC_LEN: if (argc != 1) vm_errorf(vm, "vec-len expects 1 arg"); return int_from_u64(vm, expect_vec(vm, a[0], "vec-len")->len);
    B_PRED1(B_VECP, "vecp", is_obj_kind(a[0], OBJ_VEC));
    case B_VEC_MAKE:
    case B_F64V_MAKE: {
        const char *nm = (bid == B_VEC_MAKE) ? "vec-make" : "f64-vec-make";
        if (argc != 2) vm_errorf(vm, "%s expects 2 args", nm);
        if (!is_fixnum_val(a[0])) vm_errorf(vm, "Expected integer");
        int64_t n = expect_i64(vm, a[0], nm);
        if (n < 0 || n > 33554432) vm_errorf(vm, "Vector size out of range (valid sizes are 0 to 33554432 elements)");
        Val fill = a[1];
        if (bid == B_F64V_MAKE) { if (!is_num_val(a[1])) vm_errorf(vm, "expected an f64 value"); fill = make_f64(vm, expect_double(vm, a[1], nm)); }
        Val v = make_vec_raw(vm, (size_t)n); ObjVec *ov = (ObjVec *)as_obj(v);
        for (size_t i = 0; i < (size_t)n; i++) ov->elems[i] = fill;
        return v;
    }
    /* i64-vec */
    case B_I64V_MAKE: {
        if (argc != 2) vm_errorf(vm, "i64-vec-make expects 2 args");
        int64_t n = expect_i64(vm, a[0], "i64-vec-make");
        if (n < 0) vm_errorf(vm, "i64-vec-make length must be non-negative");
        if (n > 67108864) vm_errorf(vm, "i64-vec-make length out of range");
        if (!is_int_val(a[1])) vm_errorf(vm, "i64-vec-make expects integer fill");
        return make_i64vec_fill(vm, (size_t)n, a[1]);
    }
    case B_I64V_FROM_LIST: {
        if (argc != 1) vm_errorf(vm, "i64-vec-from-list expects 1 arg");
        size_t n = 0; Val cur = a[0];
        while (is_pair(cur)) { if (!is_int_val(as_pair(cur)->car)) vm_errorf(vm, "i64-vec-from-list expects integer"); n++; cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) vm_errorf(vm, "i64-vec-from-list expects proper list");
        if (n == 0) return vm->empty_i64vec;
        if (n > (SIZE_MAX - sizeof(ObjI64Vec)) / sizeof(Val)) vm_errorf(vm, "i64-vec length overflow");
        if (n <= 32u) {
            ObjI64Vec *v = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec) + n * sizeof(Val));
            v->len = n; v->root = VAL_NIL; v->shift = 0; cur = a[0];
            for (size_t i = 0; i < n; i++, cur = as_pair(cur)->cdr) v->elems[i] = as_pair(cur)->car;
            return make_obj_val(v);
        }
        if (vm->mem_limit > 0) {
            size_t phys = sizeof(ObjI64Vec), lv = n;
            while (lv > 1u) {
                size_t nxt = (lv + 31u) >> 5;
                if (nxt > (SIZE_MAX - phys) / sizeof(ObjVTree)) vm_errorf(vm, "Sandbox memory limit exceeded");
                phys += nxt * sizeof(ObjVTree);
                if (lv > (SIZE_MAX - phys) / sizeof(Val)) vm_errorf(vm, "Sandbox memory limit exceeded");
                phys += lv * sizeof(Val); lv = nxt;
            }
            if (phys > vm->mem_limit || vm->total_alloc_bytes > vm->mem_limit - phys) vm_errorf(vm, "Sandbox memory limit exceeded");
        }
        size_t rs = vm->root_top, nn = (n + 31u) >> 5; cur = a[0];
        for (size_t b = 0; b < nn; b++) {
            uint32_t cnt = (uint32_t)((n - (b << 5) < 32u) ? (n - (b << 5)) : 32u);
            ObjVTree *t = alloc_obj(vm, OBJ_VTREE, sizeof(ObjVTree) + (size_t)cnt * sizeof(Val));
            t->count = cnt; for (uint32_t k = 0; k < cnt; k++, cur = as_pair(cur)->cdr) t->slots[k] = as_pair(cur)->car;
            root_push(vm, make_obj_val(t));
        }
        return i64v_finish_leaves(vm, rs, nn, n);
    }
    case B_I64V_LEN: if (argc != 1) vm_errorf(vm, "i64-vec-len expects 1 arg"); return int_from_u64(vm, expect_i64vec(vm, a[0], "i64-vec-len")->len);
    case B_I64V_REF: if (argc != 2) vm_errorf(vm, "i64-vec-ref expects 2 args"); { ObjI64Vec *iv = expect_i64vec(vm, a[0], "i64-vec-ref"); return i64v_get(iv, resolve_index(vm, expect_i64(vm, a[1], "i64-vec-ref"), iv->len, "i64-vec-ref")); }
    case B_I64V_SET: {
        if (argc != 3) vm_errorf(vm, "i64-vec-set expects 3 args");
        ObjI64Vec *iv = expect_i64vec(vm, a[0], "i64-vec-set"); size_t idx = resolve_index(vm, expect_i64(vm, a[1], "i64-vec-set"), iv->len, "i64-vec-set");
        if (!is_int_val(a[2])) vm_errorf(vm, "i64-vec-set expects integer value");
        return i64v_set_val(vm, a[0], idx, a[2]);
    }
    case B_I64V_SUM: if (argc != 1) vm_errorf(vm, "i64-vec-sum expects 1 arg"); {
        ObjI64Vec *iv = expect_i64vec(vm, a[0], "i64-vec-sum"); Val acc = make_fix(0);
        I64VCur c; i64v_cur_init(&c, iv); const Val *p; size_t cnt;
        while ((p = i64v_cur_next(&c, &cnt)) != NULL) { for (size_t k = 0; k < cnt; k++) acc = int_add(vm, acc, p[k]); }
        return acc;
    }
    B_PRED1(B_I64VP, "i64-vecp", is_obj_kind(a[0], OBJ_I64VEC));
    /* scalar f64 */
    case B_F64:
        if (argc != 1) vm_errorf(vm, "f64 expects 1 arg");
        if (is_obj_kind(a[0], OBJ_F64)) return a[0];
        if (is_obj_kind(a[0], OBJ_STR)) return make_f64(vm, parse_f64_ctor_str(vm, (ObjStr *)as_obj(a[0])));
        if (is_int_val(a[0])) return make_f64(vm, int_to_double(a[0]));
        vm_errorf(vm, "f64 expects f64, integer, or string");
    B_PRED1(B_F64P, "f64p", is_obj_kind(a[0], OBJ_F64));
    case B_F64_TO_INT: if (argc != 1) vm_errorf(vm, "f64->int expects 1 arg"); { double x = expect_double(vm, a[0], "f64->int"); if (!isfinite(x) || x < -0x1p63 || x >= 0x1p63) vm_errorf(vm, "f64->int: value is NaN, infinite, or outside the 64-bit integer range"); return int_from_i64(vm, (int64_t)x); }
    case B_F64_TO_STR: {
        if (argc != 1) vm_errorf(vm, "f64->str expects 1 arg");
        double x = expect_double(vm, a[0], "f64->str");
        StrBuf sb; sb_init(&sb); format_f64_into(x, &sb);
        CompCleanup cc_sb; vm_cleanup_push(vm, &cc_sb, sb.data);
        Val res = make_str_n(vm, sb.data, sb.len); vm_cleanup_pop(vm, &cc_sb); free(sb.data); return res;
    }
    B_F64_BIN(B_F64_ADD, "f64+", +); B_F64_BIN(B_F64_SUB, "f64-", -);
    B_F64_BIN(B_F64_MUL, "f64*", *); B_F64_BIN(B_F64_DIV, "f64/", /);
    case B_F64_SQRT: if (argc != 1) vm_errorf(vm, "f64sqrt expects 1 arg"); { double x = expect_double(vm, a[0], "f64sqrt"); return make_f64(vm, (x < 0.0) ? (double)NAN : sqrt(x)); }
    case B_F64_LT: if (argc != 2) vm_errorf(vm, "f64< expects 2 args"); { double x = expect_double(vm, a[0], "f64<"), y = expect_double(vm, a[1], "f64<"); return isless(x, y) ? T : VAL_NIL; }
    case B_F64_GT: if (argc != 2) vm_errorf(vm, "f64> expects 2 args"); { double x = expect_double(vm, a[0], "f64>"), y = expect_double(vm, a[1], "f64>"); return isgreater(x, y) ? T : VAL_NIL; }
    case B_F64_EQ: if (argc != 2) vm_errorf(vm, "f64= expects 2 args"); { double x = expect_double(vm, a[0], "f64="), y = expect_double(vm, a[1], "f64="); return (x == y) ? T : VAL_NIL; }
    /* f64-vec (all inputs validated before any heap buffer allocation -> zero leaks on longjmp) */
    case B_F64V_LEN: if (argc != 1) vm_errorf(vm, "f64-vec-len expects 1 arg"); { size_t n; bool is_s; validate_f64_vec(vm, a[0], "f64-vec-len", &n, &is_s); return int_from_u64(vm, n); }
    case B_F64V_REF: if (argc != 2) vm_errorf(vm, "f64-vec-ref expects 2 args"); { size_t n; bool is_s; validate_f64_vec(vm, a[0], "f64-vec-ref", &n, &is_s); return make_f64(vm, f64_vec_elem_unchecked(a[0], resolve_index(vm, expect_i64(vm, a[1], "f64-vec-ref"), n, "f64-vec-ref"), is_s)); }
    case B_F64V_ADD:
    case B_F64V_MUL: {
        const char *nm = (bid == B_F64V_ADD) ? "f64-vec-add" : "f64-vec-mul";
        if (argc != 2) vm_errorf(vm, "%s expects 2 args", nm);
        size_t na, nb; bool sa, sb; validate_f64_vec(vm, a[0], nm, &na, &sa); validate_f64_vec(vm, a[1], nm, &nb, &sb);
        if (na != nb) vm_errorf(vm, "%s length mismatch", nm);
        double *va = alloc_f64_vec_buf(a[0], na, sa), *vb = alloc_f64_vec_buf(a[1], nb, sb);
        for (size_t i = 0; i < na; i++) va[i] = (bid == B_F64V_ADD) ? (va[i] + vb[i]) : (va[i] * vb[i]);
        free(vb); return s0_pack_free_f64v(vm, va, na, sa);
    }
    case B_F64V_SCALE: if (argc != 2) vm_errorf(vm, "f64-vec-scale expects 2 args"); { size_t n; bool is_s; validate_f64_vec(vm, a[0], "f64-vec-scale", &n, &is_s); double sf = expect_double(vm, a[1], "f64-vec-scale"), *va = alloc_f64_vec_buf(a[0], n, is_s); for (size_t i = 0; i < n; i++) va[i] *= sf; return s0_pack_free_f64v(vm, va, n, is_s); }
    case B_F64V_SUM: if (argc != 1) vm_errorf(vm, "f64-vec-sum expects 1 arg"); { size_t n; bool is_s; validate_f64_vec(vm, a[0], "f64-vec-sum", &n, &is_s); double acc = 0.0; for (size_t i = 0; i < n; i++) acc += f64_vec_elem_unchecked(a[0], i, is_s); return make_f64(vm, acc); }
    case B_F64V_AXPY: {
        if (argc != 3) vm_errorf(vm, "f64-vec-axpy expects 3 args");
        double af = expect_double(vm, a[0], "f64-vec-axpy"); size_t nx, ny; bool sx, sy;
        validate_f64_vec(vm, a[1], "f64-vec-axpy", &nx, &sx); validate_f64_vec(vm, a[2], "f64-vec-axpy", &ny, &sy);
        if (nx != ny) vm_errorf(vm, "f64-vec-axpy length mismatch");
        double *vx = alloc_f64_vec_buf(a[1], nx, sx), *vy = alloc_f64_vec_buf(a[2], ny, sy);
        for (size_t i = 0; i < nx; i++) vx[i] = af * vx[i] + vy[i];
        free(vy); return s0_pack_free_f64v(vm, vx, nx, sx);
    }
    case B_F64V_SET: if (argc != 3) vm_errorf(vm, "f64-vec-set expects 3 args"); { size_t n; bool is_s; validate_f64_vec(vm, a[0], "f64-vec-set", &n, &is_s); size_t idx = resolve_index(vm, expect_i64(vm, a[1], "f64-vec-set"), n, "f64-vec-set"); double val = expect_double(vm, a[2], "f64-vec-set"), *va = alloc_f64_vec_buf(a[0], n, is_s); va[idx] = val; return s0_pack_free_f64v(vm, va, n, is_s); }
    /* HAMT maps */
    case B_MAKE_MAP: if (argc != 0) vm_errorf(vm, "make-map expects 0 args"); return vm->empty_map;
    case B_MAP: if (argc % 2u != 0) vm_errorf(vm, "map expects an even number of key/value args"); { Val m = vm->empty_map; for (uint32_t i = 0; i < argc; i += 2u) m = map_put_val(vm, (ObjMap *)as_obj(m), a[i], a[i + 1]); return m; }
    case B_MAP_GET: if (argc != 2) vm_errorf(vm, "map-get expects 2 args"); { ObjMap *m = expect_map(vm, a[0], "map-get"); Val out = VAL_NIL; if (!is_nil(m->root)) hamt_get(vm, m->root, lisp_hash(vm, a[1]), a[1], &out); return out; }
    case B_MAP_HAS: if (argc != 2) vm_errorf(vm, "map-has expects 2 args"); { ObjMap *m = expect_map(vm, a[0], "map-has"); return (!is_nil(m->root) && hamt_get(vm, m->root, lisp_hash(vm, a[1]), a[1], NULL)) ? T : VAL_NIL; }
    case B_MAP_PUT: if (argc != 3) vm_errorf(vm, "map-put expects 3 args"); return map_put_val(vm, expect_map(vm, a[0], "map-put"), a[1], a[2]);
    case B_MAP_DEL: if (argc != 2) vm_errorf(vm, "map-del expects 2 args"); return map_del_val(vm, a[0], expect_map(vm, a[0], "map-del"), a[1]);
    case B_MAP_LEN: if (argc != 1) vm_errorf(vm, "map-len expects 1 arg"); return int_from_u64(vm, expect_map(vm, a[0], "map-len")->len);
    case B_MAP_KEYS: if (argc != 1) vm_errorf(vm, "map-keys expects 1 arg"); return map_keys_list(vm, expect_map(vm, a[0], "map-keys"));
    case B_MAP_MERGE: if (argc != 2) vm_errorf(vm, "map-merge expects 2 args"); { ObjMap *m1 = expect_map(vm, a[0], "map-merge"), *m2 = expect_map(vm, a[1], "map-merge"); return (is_nil(m1->root) || m1->len == 0) ? a[1] : (is_nil(m2->root) || m2->len == 0) ? a[0] : map_merge_val(vm, a[0], m2); }
    case B_MAP_FOLD: {
        if (argc != 3) vm_errorf(vm, "map-fold expects 3 args");
        Val fn = a[0], acc = a[1];
        if (!is_builtin(fn) && !is_obj_kind(fn, OBJ_CLO)) vm_errorf(vm, "Expected function");
        ObjMap *m = expect_map(vm, a[2], "map-fold");
        if (is_nil(m->root) || m->len == 0) return acc;
        size_t rsave = vm->root_top; root_push(vm, fn); root_push(vm, a[2]);
        size_t acc_slot = vm->root_top; root_push(vm, acc);
        map_fold_node(vm, m->root, fn, acc_slot);
        Val res = vm->roots[acc_slot]; vm->root_top = rsave; return res;
    }
    B_PRED1(B_MAPP, "mapp", is_obj_kind(a[0], OBJ_MAP));
    case B_LEN: {
        if (argc != 1) vm_errorf(vm, "len expects 1 arg");
        Val x = a[0];
        if (is_nil(x)) return make_fix(0);
        if (is_pair(x)) { uint64_t n = 0; Val cur = x; while (is_pair(cur)) { n++; cur = as_pair(cur)->cdr; } if (!is_nil(cur)) vm_errorf(vm, "len expects proper list"); return int_from_u64(vm, n); }
        if (is_obj(x)) {
            ObjHdr *o = as_obj(x);
            if (o->kind == OBJ_STR) return int_from_u64(vm, ((ObjStr *)o)->len);
            if (o->kind == OBJ_VEC) return int_from_u64(vm, ((ObjVec *)o)->len);
            if (o->kind == OBJ_I64VEC) return int_from_u64(vm, ((ObjI64Vec *)o)->len);
            if (o->kind == OBJ_MAP) return int_from_u64(vm, ((ObjMap *)o)->len);
        }
        vm_errorf(vm, "len unsupported type");
    }
    case B_AT: if (argc != 2) vm_errorf(vm, "at expects 2 args"); { Val x = a[0]; if (is_obj_kind(x, OBJ_STR)) return call_builtin(vm, B_CHAR_CODE_AT, a, 2); if (is_obj_kind(x, OBJ_VEC)) return call_builtin(vm, B_VEC_REF, a, 2); if (is_obj_kind(x, OBJ_I64VEC)) return call_builtin(vm, B_I64V_REF, a, 2); if (is_nil(x) || is_pair(x)) { Val na[2] = { a[1], x }; return call_builtin(vm, B_NTH, na, 2); } vm_errorf(vm, "at unsupported type"); }
    case B_PUT: if (argc != 3) vm_errorf(vm, "put expects 3 args"); { Val x = a[0]; if (is_obj_kind(x, OBJ_MAP)) return call_builtin(vm, B_MAP_PUT, a, 3); if (is_obj_kind(x, OBJ_VEC)) return call_builtin(vm, B_VEC_SET, a, 3); if (is_obj_kind(x, OBJ_I64VEC)) return call_builtin(vm, B_I64V_SET, a, 3); if (is_obj_kind(x, OBJ_STR)) return call_builtin(vm, B_F64V_SET, a, 3); vm_errorf(vm, "put unsupported type"); }
    case B_STR: if (argc != 1) vm_errorf(vm, "str expects 1 arg"); return is_obj_kind(a[0], OBJ_STR) ? a[0] : is_sym(a[0]) ? sym_str_val(vm, sym_id(a[0])) : is_int_val(a[0]) ? int_to_str_val(vm, a[0]) : format_sexp_val(vm, a[0]);
    case B_SYM: if (argc != 1) vm_errorf(vm, "sym expects 1 arg"); if (is_sym(a[0])) return a[0]; if (is_obj_kind(a[0], OBJ_STR)) return call_builtin(vm, B_STR_TO_SYM, a, 1); vm_errorf(vm, "sym unsupported type");
    case B_INT: if (argc != 1) vm_errorf(vm, "int expects 1 arg"); if (is_int_val(a[0])) return a[0]; if (is_obj_kind(a[0], OBJ_STR)) return call_builtin(vm, B_STR_TO_NUM, a, 1); vm_errorf(vm, "int unsupported type");
    case B_FUNCALL: if (argc < 1) vm_errorf(vm, "funcall requires at least 1 argument"); return vm_call(vm, a[0], a + 1, argc - 1);
    case B_APPLY: {
        if (argc < 2) vm_errorf(vm, "apply requires at least 2 arguments");
        Val fn = a[0];
        Val tail = a[argc - 1];
        size_t tlen = 0;
        Val cur = tail;
        while (is_pair(cur)) { tlen++; cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) vm_errorf(vm, "apply last arg must be proper list");
        if (tlen > UINT32_MAX - (argc - 2u)) vm_errorf(vm, "apply argument list too long");
        size_t total = (size_t)(argc - 2u) + tlen;
        /* Use GC-managed ObjVec so longjmp never leaks C heap memory */
        Val argvec = make_vec_raw(vm, total);
        ObjVec *ov = (ObjVec *)as_obj(argvec);
        for (uint32_t i = 0; i < argc - 2u; i++) ov->elems[i] = a[i + 1];
        cur = tail;
        for (size_t i = 0; i < tlen; i++, cur = as_pair(cur)->cdr) ov->elems[argc - 2u + i] = as_pair(cur)->car;
        size_t rsave = vm->root_top;
        root_push(vm, fn);
        root_push(vm, argvec);
        Val res = vm_call(vm, fn, total ? ov->elems : NULL, (uint32_t)total);
        vm->root_top = rsave;
        return res;
    }
    case B_FUTUREP:
        if (argc != 1) vm_errorf(vm, "futurep expects 1 arg");
        return is_obj_kind(a[0], OBJ_FUTURE) ? T : VAL_NIL;
    case B_FORCE: {
        if (argc != 1) vm_errorf(vm, "force expects 1 arg");
        if (!is_obj_kind(a[0], OBJ_FUTURE)) vm_errorf(vm, "force expects a future");
        Val fut_val = a[0];
        ObjFuture *fut = (ObjFuture *)as_obj(fut_val);
        if (fut->state == 1) return fut->val;
        if (fut->state == 2) vm_errorf(vm, "%s", ((ObjStr *)as_obj(fut->err_str))->data);
        if (vm->in_pmap_worker && fut->h.old == 1) longjmp(vm->trap_head->env, JMP_IMPURE);
        size_t rsave = vm->root_top;
        root_push(vm, fut_val);
        TrapFrame tf;
        vm_trap_push(vm, &tf);
        int code = setjmp(tf.env);
        if (code == 0) {
            Val v = unwrap_mv(vm_call(vm, fut->clo, NULL, 0));
            vm_trap_pop(vm, &tf);
            gc_store(vm, &fut->h, &fut->val, v);
            fut->state = 1;
            vm->root_top = rsave;
            return v;
        } else if (code == JMP_RETURN || code == JMP_IMPURE) {
            /* Do NOT cache return-val or impure abort; re-propagate to outer handler */
            vm_trap_restore(vm, &tf);
            vm->root_top = rsave;
            if (vm->trap_head) longjmp(vm->trap_head->env, code);
            vm_errorf(vm, "return-val outside catch-return");
        } else {
            vm_trap_restore(vm, &tf); /* keeps fut_val rooted at tf.root_top during make_str */
            gc_store(vm, &fut->h, &fut->err_str, make_str(vm, vm->err_msg));
            fut->state = 2;
            vm->root_top = rsave;
            vm_errorf(vm, "%s", ((ObjStr *)as_obj(fut->err_str))->data);
        }
    }
    case B_PMAP: {
        if (argc != 2) vm_errorf(vm, "pmap expects 2 args");
        Val fn = a[0], xs = a[1];
        if (!is_builtin(fn) && !is_obj_kind(fn, OBJ_CLO)) vm_errorf(vm, "pmap expects callable fn");
        size_t n = 0;
        Val cur = xs;
        while (is_pair(cur)) { n++; cur = as_pair(cur)->cdr; }
        if (!is_nil(cur)) vm_errorf(vm, "pmap expects proper list");
        Val outv = make_vec_raw(vm, n);
        size_t rsave = vm->root_top;
        root_push(vm, fn); root_push(vm, xs); root_push(vm, outv);
        ObjVec *ov = (ObjVec *)as_obj(outv);
        bool did_par = false;
        if (s0_can_pmap_parallel(vm, fn, n)) {
            Val inv_val = make_vec_raw(vm, n);
            root_push(vm, inv_val);
            ObjVec *iv = (ObjVec *)as_obj(inv_val);
            cur = xs;
            for (size_t i = 0; i < n; i++, cur = as_pair(cur)->cdr) iv->elems[i] = as_pair(cur)->car;
            did_par = s0_pmap_parallel(vm, fn, iv->elems, n, ov);
        }
        if (!did_par) {
            cur = xs;
            for (size_t i = 0; i < n; i++, cur = as_pair(cur)->cdr) {
                Val el = as_pair(cur)->car;
                Val result = unwrap_mv(vm_call(vm, fn, &el, 1));
                gc_store(vm, &ov->h, &ov->elems[i], result);
            }
        }
        Val res = VAL_NIL;
        for (size_t i = n; i > 0; i--) res = alloc_pair(vm, ov->elems[i - 1], res);
        vm->root_top = rsave;
        return res;
    }
    case B_PMAP_VEC: {
        if (argc != 2) vm_errorf(vm, "pmap-vec expects 2 args");
        Val fn = a[0];
        if (!is_builtin(fn) && !is_obj_kind(fn, OBJ_CLO)) vm_errorf(vm, "pmap-vec expects callable fn");
        ObjVec *inv = expect_vec(vm, a[1], "pmap-vec");
        size_t n = inv->len;
        Val outv = make_vec_raw(vm, n);
        size_t rsave = vm->root_top;
        root_push(vm, fn);
        root_push(vm, a[1]);
        root_push(vm, outv);
        ObjVec *ov = (ObjVec *)as_obj(outv);
        if (!s0_pmap_parallel(vm, fn, inv->elems, n, ov)) {
            for (size_t i = 0; i < n; i++) {
                Val el = inv->elems[i];
                Val result = unwrap_mv(vm_call(vm, fn, &el, 1));
                gc_store(vm, &ov->h, &ov->elems[i], result);
            }
        }
        vm->root_top = rsave;
        return outv;
    }
    case B_PFOLD: {
        if (argc != 4) vm_errorf(vm, "pfold expects 4 args");
        Val fn = a[0], comb = a[1], acc = a[2], coll = a[3];
        if (!is_builtin(fn) && !is_obj_kind(fn, OBJ_CLO)) vm_errorf(vm, "pfold expects callable fn");
        if (!is_builtin(comb) && !is_obj_kind(comb, OBJ_CLO)) vm_errorf(vm, "pfold expects callable combine");
        size_t rsave = vm->root_top;
        root_push(vm, fn);
        root_push(vm, comb);
        root_push(vm, coll);
        size_t acc_slot = vm->root_top;
        root_push(vm, acc);
        if (is_obj_kind(coll, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(coll);
            for (size_t i = 0; i < ov->len; i++) {
                Val el = ov->elems[i];
                Val m = unwrap_mv(vm_call(vm, fn, &el, 1));
                Val pair_a[2] = { vm->roots[acc_slot], m };
                vm->roots[acc_slot] = unwrap_mv(vm_call(vm, comb, pair_a, 2));
            }
        } else if (is_obj_kind(coll, OBJ_I64VEC)) {
            ObjI64Vec *iv = (ObjI64Vec *)as_obj(coll); I64VCur c; i64v_cur_init(&c, iv); const Val *p; size_t cnt;
            while ((p = i64v_cur_next(&c, &cnt)) != NULL) {
                for (size_t k = 0; k < cnt; k++) {
                    Val el = p[k], m = unwrap_mv(vm_call(vm, fn, &el, 1));
                    Val pair_a[2] = { vm->roots[acc_slot], m };
                    vm->roots[acc_slot] = unwrap_mv(vm_call(vm, comb, pair_a, 2));
                }
            }
        } else if (is_nil(coll) || is_pair(coll)) {
            Val cur = coll;
            /* Verify proper list upfront */
            while (is_pair(cur)) cur = as_pair(cur)->cdr;
            if (!is_nil(cur)) { vm->root_top = rsave; vm_errorf(vm, "pfold expects proper list"); }
            cur = coll;
            while (is_pair(cur)) {
                Val el = as_pair(cur)->car;
                Val m = unwrap_mv(vm_call(vm, fn, &el, 1));
                Val pair_a[2] = { vm->roots[acc_slot], m };
                vm->roots[acc_slot] = unwrap_mv(vm_call(vm, comb, pair_a, 2));
                cur = as_pair(cur)->cdr;
            }
        } else if (is_obj_kind(coll, OBJ_STR)) {
            ObjStr *s = (ObjStr *)as_obj(coll);
            if (s->len % 8u != 0) { vm->root_top = rsave; vm_errorf(vm, "pfold: byte length must be multiple of 8"); }
            size_t n = s->len / 8u;
            for (size_t i = 0; i < n; i++) {
                double d;
                memcpy(&d, s->data + i * 8u, 8);
                Val el = make_f64(vm, d);
                Val m = unwrap_mv(vm_call(vm, fn, &el, 1));
                Val pair_a[2] = { vm->roots[acc_slot], m };
                vm->roots[acc_slot] = unwrap_mv(vm_call(vm, comb, pair_a, 2));
            }
        } else {
            vm->root_top = rsave;
            vm_errorf(vm, "pfold expects vec, i64-vec, f64-vec, or proper list");
        }
        Val res = vm->roots[acc_slot];
        vm->root_top = rsave;
        return res;
    }
    /* I/O, formatting, xa-try, error */
    case B_READ_FILE:
    case B_MMAP_FILE: {
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        const char *nm = (bid == B_READ_FILE) ? "read-file" : "mmap-file";
        if (argc != 1) vm_errorf(vm, "%s expects 1 arg", nm);
        ObjStr *ps = expect_str(vm, a[0], nm);
        if (memchr(ps->data, '\0', ps->len) != NULL) vm_errorf(vm, "%s: NUL byte in path", nm);
        size_t flen = 0;
        char *buf = read_whole_file(vm, ps->data, &flen);
        CompCleanup cc_buf;
        vm_cleanup_push(vm, &cc_buf, buf);
        Val res = make_str_n(vm, buf, flen);
        vm_cleanup_pop(vm, &cc_buf);
        free(buf);
        return res;
    }
    case B_WRITE_FILE: {
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        if (argc != 2) vm_errorf(vm, "write-file expects 2 args");
        ObjStr *ps = expect_str(vm, a[0], "write-file");
        ObjStr *cs = expect_str(vm, a[1], "write-file");
        if (memchr(ps->data, '\0', ps->len) != NULL) vm_errorf(vm, "write-file: NUL byte in path");
        FILE *f = fopen(ps->data, "wb");
        if (!f) vm_errorf(vm, "write-file cannot open '%s': %s", ps->data, strerror(errno));
        if (cs->len > 0 && fwrite(cs->data, 1, cs->len, f) != cs->len) {
            int e = errno;
            fclose(f);
            vm_errorf(vm, "write-file failed on '%s': %s", ps->data, strerror(e));
        }
        if (fclose(f) != 0) vm_errorf(vm, "write-file close failed on '%s': %s", ps->data, strerror(errno));
        return T;
    }
    case B_READ_LINE: {
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        if (argc != 0) vm_errorf(vm, "read-line expects 0 args");
        fflush(stdout);
        size_t cap = 256, len = 0;
        char *buf = xmalloc(cap);
        int ch;
        while ((ch = fgetc(stdin)) != EOF) {
            if (len + 1 >= cap) { cap *= 2u; buf = xrealloc(buf, cap); }
            buf[len++] = (char)ch;
            if (ch == '\n') break;
        }
        if (len == 0 && ch == EOF) { free(buf); return VAL_NIL; }
        while (len > 0 && (buf[len - 1] == '\n' || buf[len - 1] == '\r')) len--;
        CompCleanup cc_buf;
        vm_cleanup_push(vm, &cc_buf, buf);
        Val res = make_str_n(vm, buf, len);
        vm_cleanup_pop(vm, &cc_buf);
        free(buf);
        return res;
    }
    case B_CLI_ARGS: {
        if (argc != 0) vm_errorf(vm, "cli-args expects 0 args");
        size_t rsave = vm->root_top;
        root_push(vm, VAL_NIL);
        for (int i = vm->cli_argc; i > 0; i--) {
            Val s = make_str(vm, vm->cli_argv[i - 1]); root_push(vm, s);
            vm->roots[rsave] = alloc_pair(vm, s, vm->roots[rsave]); vm->root_top = rsave + 1;
        }
        Val res = vm->roots[rsave]; vm->root_top = rsave; return res;
    }
    case B_STAGE0_P:
        if (argc != 0) vm_errorf(vm, "xa-stage0-p expects 0 args");
        return T;
    case B_FORMAT_SEXP:
        if (argc != 1) vm_errorf(vm, "format-sexp expects 1 arg");
        return format_sexp_val(vm, a[0]);
    case B_FORMAT_PROGRAM:
        if (argc != 1) vm_errorf(vm, "format-program expects 1 arg");
        return format_program_val(vm, a[0]);
    case B_PRINT:
    case B_PRINT_ERR: {
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        FILE *out = (bid == B_PRINT) ? stdout : stderr;
        for (uint32_t i = 0; i < argc; i++) {
            if (i > 0) fputc(' ', out);
            if (is_obj_kind(a[i], OBJ_STR)) {
                ObjStr *s = (ObjStr *)as_obj(a[i]);
                fwrite(s->data, 1, s->len, out);
            } else {
                Val sv = format_sexp_val(vm, a[i]);
                ObjStr *s = (ObjStr *)as_obj(sv);
                fwrite(s->data, 1, s->len, out);
            }
        }
        fputc('\n', out);
        fflush(out);
        return argc > 0 ? a[argc - 1] : VAL_NIL;
    }
    case B_XA_TRY: {
        if (argc != 1) vm_errorf(vm, "xa-try expects 1 arg");
        if (vm->in_sandbox) vm_errorf(vm, "Nested sandbox calls are not allowed");
        Val fn = a[0];
        if (!is_builtin(fn) && !is_obj_kind(fn, OBJ_CLO)) vm_errorf(vm, "xa-try expects a 0-arg function");
        vm->xa_try_depth++;
        TrapFrame tf;
        vm_trap_push(vm, &tf);
        int code = setjmp(tf.env);
        if (code == 0) {
            Val r = unwrap_mv(vm_call(vm, fn, NULL, 0));
            vm_trap_pop(vm, &tf);
            vm->xa_try_depth--;
            Val vec = make_vec_raw(vm, 2);
            ObjVec *ov = (ObjVec *)as_obj(vec);
            ov->elems[0] = make_sym(vm->sp_syms.sym_ok);
            ov->elems[1] = r;
            return vec;
        } else if (code == JMP_RETURN || code == JMP_IMPURE) {
            vm_trap_restore(vm, &tf);
            vm->xa_try_depth--;
            if (vm->trap_head) longjmp(vm->trap_head->env, code);
            vm_errorf(vm, "return-val outside catch-return");
        } else {
            vm_trap_restore(vm, &tf);
            vm->xa_try_depth--;
            Val vec = make_vec_raw(vm, 2);
            ObjVec *ov = (ObjVec *)as_obj(vec);
            ov->elems[0] = make_sym(vm->sp_syms.sym_err);
            ov->elems[1] = make_str(vm, vm->err_msg);
            return vec;
        }
    }
    case B_XA_JIT_SANDBOX:
        if (vm->in_pmap_worker) longjmp(vm->trap_head->env, JMP_IMPURE);
        return builtin_xa_jit_sandbox(vm, a, argc);
    case B_ERROR: {
        /* Only the first sizeof(msg) - 1 bytes reach the message, so stop building there: long or
           repeated string arguments (e.g. (apply error <16k copies of a 32 KiB string>)) must not grow
           an uncharged C buffer far past the sandbox mem_limit. */
        char msg[2048];
        const size_t cap = sizeof(msg) - 1u;
        StrBuf sb;
        sb_init(&sb);
        for (uint32_t i = 0; i < argc && sb.len < cap; i++) {
            if (i > 0) sb_putc(&sb, ' ');
            if (is_obj_kind(a[i], OBJ_STR)) {
                ObjStr *s = (ObjStr *)as_obj(a[i]);
                size_t room = sb.len < cap ? cap - sb.len : 0u;
                sb_append_n(&sb, s->data, s->len < room ? s->len : room);
            } else {
                format_sexp_into(vm, a[i], &sb);
            }
        }
        snprintf(msg, sizeof(msg), "%s", sb.data);
        free(sb.data);
        vm_errorf(vm, "%s", msg);
    }
    case B_COUNT:
        break;
    }
    #undef B_PRED1
    #undef B_FX_CMP
    #undef B_FX_BIT
    #undef B_F64_BIN
    vm_errorf(vm, "Unknown builtin %u", (unsigned)bid);
}

/* =========================================================================
 * 13. Bytecode Execution Engine (Flat Stack, Fast Inline Builtins, TCO)
 * ========================================================================= */

static Val pack_rest_args(VM *vm, const Proto *pr, const Val *args, uint32_t argc) {
    uint32_t fixed = (uint32_t)pr->arity - 1u;
    if (argc < fixed) {
        vm_errorf(vm, "Function %s expects at least %u args, got %u",
                  pr->name ? pr->name : "<lambda>", fixed, argc);
    }
    Val rest = VAL_NIL;
    /* Pair allocation does not collect here. The caller publishes this list
       on the rooted value stack before entering the callee's safepoint. */
    for (uint32_t i = argc; i > fixed; i--) rest = alloc_pair(vm, args[i - 1u], rest);
    return rest;
}

/* The interpreter proper: runs the top frame until the frame stack drops below target_frame_top. It must
   not call setjmp itself. A compiler keeps every variable that is live across setjmp in memory, and here
   that would be pc, sp, code and vstack, which each instruction reads and writes. */
static __attribute__((noinline)) Val vm_loop(VM *vm, size_t target_frame_top) {
    Val T = make_sym(vm->sp_syms.t);
    Frame *fr;
    Proto *proto;
    ObjClo *clo;
    uint32_t *code;
    Val *consts;
    uint32_t pc;
    size_t fp;
    Val *vstack;
    size_t sp;
    bool call_is_tail = false;
    bool call_unwrap = false;
    uint32_t call_argc = 0;
    #define SYNC_ALL() do { fr->pc = pc; vm->sp = sp; } while (0)
    #define LOAD_ALL() do { \
        fr = &vm->frames[vm->frame_top - 1]; \
        proto = fr->proto; clo = fr->clo; \
        code = proto->code; consts = proto->consts; \
        pc = fr->pc; fp = fr->fp; \
        vstack = vm->vstack; sp = vm->sp; \
    } while (0)
    LOAD_ALL();

#if defined(__GNUC__) || defined(__clang__)
    __extension__ static const void *const dispatch_tbl[] = {
        [OP_NIL] = &&L_OP_NIL, [OP_T] = &&L_OP_T, [OP_INT] = &&L_OP_INT, [OP_CONST] = &&L_OP_CONST,
        [OP_GET_LOCAL] = &&L_OP_GET_LOCAL, [OP_GET_UPVAL] = &&L_OP_GET_UPVAL,
        [OP_GET_GLOBAL] = &&L_OP_GET_GLOBAL, [OP_HAS_GLOBAL] = &&L_OP_HAS_GLOBAL, [OP_DEF_GLOBAL] = &&L_OP_DEF_GLOBAL,
        [OP_POP] = &&L_OP_POP, [OP_SLIDE] = &&L_OP_SLIDE, [OP_DUP] = &&L_OP_DUP,
        [OP_UNWRAP_MV] = &&L_OP_UNWRAP_MV, [OP_VALUES] = &&L_OP_VALUES, [OP_MV_UNPACK] = &&L_OP_MV_UNPACK,
        [OP_JMP] = &&L_OP_JMP, [OP_JMP_FALSE] = &&L_OP_JMP_FALSE,
        [OP_JMP_TRUE_KEEP] = &&L_OP_JMP_TRUE_KEEP, [OP_JMP_FALSE_KEEP] = &&L_OP_JMP_FALSE_KEEP,
        [OP_JMP_TABLE] = &&L_OP_JMP_TABLE, [OP_CASE_MATCH] = &&L_OP_CASE_MATCH,
        [OP_CLOSURE] = &&L_OP_CLOSURE, [OP_FUTURE] = &&L_OP_FUTURE,
        [OP_CALL] = &&L_OP_CALL, [OP_CALL_MV] = &&L_OP_CALL_MV, [OP_TAILCALL] = &&L_OP_TAILCALL, [OP_RET] = &&L_OP_RET,
        [OP_CATCH_PUSH] = &&L_OP_CATCH_PUSH, [OP_CATCH_POP] = &&L_OP_CATCH_POP, [OP_RETURN_VAL] = &&L_OP_RETURN_VAL,
        [OP_RAISE_ERR] = &&L_OP_RAISE_ERR, [OP_QQ_CONS] = &&L_OP_QQ_CONS, [OP_QQ_REV_CONS] = &&L_OP_QQ_REV_CONS,
        [OP_QQ_REV_SPLICE] = &&L_OP_QQ_REV_SPLICE, [OP_QQ_REV_APPEND] = &&L_OP_QQ_REV_APPEND,
        [OP_QQ_REV_TO_VEC] = &&L_OP_QQ_REV_TO_VEC, [OP_MAKE_MG_SYM] = &&L_OP_MAKE_MG_SYM,
        [OP_FAST_CAR] = &&L_OP_FAST_CAR, [OP_FAST_CDR] = &&L_OP_FAST_CDR, [OP_FAST_CADR] = &&L_OP_FAST_CADR,
        [OP_FAST_NULL] = &&L_OP_FAST_NULL, [OP_FAST_PAIRP] = &&L_OP_FAST_PAIRP,
        [OP_FAST_SYMBOLP] = &&L_OP_FAST_SYMBOLP, [OP_FAST_STRINGP] = &&L_OP_FAST_STRINGP,
        [OP_FAST_VECP] = &&L_OP_FAST_VECP, [OP_FAST_NUMBERP] = &&L_OP_FAST_NUMBERP, [OP_FAST_F64P] = &&L_OP_FAST_F64P,
        [OP_FAST_LEN] = &&L_OP_FAST_LEN, [OP_FAST_STR] = &&L_OP_FAST_STR, [OP_FAST_VEC_LEN] = &&L_OP_FAST_VEC_LEN,
        [OP_FAST_CONS] = &&L_OP_FAST_CONS, [OP_FAST_EQ] = &&L_OP_FAST_EQ, [OP_FAST_EQUAL] = &&L_OP_FAST_EQUAL,
        [OP_FAST_NTH] = &&L_OP_FAST_NTH, [OP_FAST_FX_ADD] = &&L_OP_FAST_FX_ADD, [OP_FAST_FX_SUB] = &&L_OP_FAST_FX_SUB,
        [OP_FAST_FX_EQ] = &&L_OP_FAST_FX_EQ, [OP_FAST_FX_LT] = &&L_OP_FAST_FX_LT, [OP_FAST_FX_GT] = &&L_OP_FAST_FX_GT,
        [OP_FAST_FX_LE] = &&L_OP_FAST_FX_LE, [OP_FAST_FX_GE] = &&L_OP_FAST_FX_GE, [OP_FAST_FXAND] = &&L_OP_FAST_FXAND,
        [OP_FAST_FXOR] = &&L_OP_FAST_FXOR, [OP_FAST_FXSHL] = &&L_OP_FAST_FXSHL,
        [OP_FAST_ADD2] = &&L_OP_FAST_ADD2, [OP_FAST_SUB2] = &&L_OP_FAST_SUB2, [OP_FAST_AT] = &&L_OP_FAST_AT,
        [OP_FAST_VEC_REF] = &&L_OP_FAST_VEC_REF, [OP_FAST_I64V_REF] = &&L_OP_FAST_I64V_REF,
        [OP_FAST_CHAR_CODE_AT] = &&L_OP_FAST_CHAR_CODE_AT, [OP_FAST_MAP_GET] = &&L_OP_FAST_MAP_GET,
        [OP_FAST_MAP_HAS] = &&L_OP_FAST_MAP_HAS, [OP_SHIFT_BIGLIT] = &&L_OP_SHIFT_BIGLIT,
        [OP_GLOBAL_LOCAL] = &&L_OP_GLOBAL_LOCAL, [OP_GLOBAL_LOCAL_CAR] = &&L_OP_GLOBAL_LOCAL_CAR,
        [OP_GLOBAL_LOCAL_CDR] = &&L_OP_GLOBAL_LOCAL_CDR, [OP_GET_LOCAL2] = &&L_OP_GET_LOCAL2,
        [OP_LOCAL_INT] = &&L_OP_LOCAL_INT, [OP_LOCAL_CONST] = &&L_OP_LOCAL_CONST,
        [OP_LOCAL_JF] = &&L_OP_LOCAL_JF, [OP_LOCAL_CAR] = &&L_OP_LOCAL_CAR,
        [OP_LOCAL_CDR] = &&L_OP_LOCAL_CDR, [OP_LOCAL_PAIRP] = &&L_OP_LOCAL_PAIRP,
        [OP_LOCAL_NULL] = &&L_OP_LOCAL_NULL, [OP_LOCAL_VEC_REF] = &&L_OP_LOCAL_VEC_REF,
        [OP_LOCAL_CONST_EQ] = &&L_OP_LOCAL_CONST_EQ, [OP_LOCAL_CONST_EQUAL] = &&L_OP_LOCAL_CONST_EQUAL,
        [OP_LOCAL_INT_FX_EQ] = &&L_OP_LOCAL_INT_FX_EQ, [OP_CONST_EQ] = &&L_OP_CONST_EQ,
        [OP_INT_FX_EQ] = &&L_OP_INT_FX_EQ,
    };
    uint32_t ins;
    #define DISPATCH() do { ins = code[pc++]; goto *dispatch_tbl[dec_op(ins)]; } while (0)
    #define CASE_OP(name) L_##name:
    DISPATCH();
#else
    for (;;) {
        uint32_t ins = code[pc++];
        switch (dec_op(ins)) {
    #define DISPATCH() break
    #define CASE_OP(name) case name:
#endif

        /* Ends a predicate whose operands lie above stack height BASE. Most predicates feed an OP_JMP_FALSE:
           take that branch here instead of pushing t or nil for the jump to pop. The bytecode is unchanged,
           so a jump that lands on the OP_JMP_FALSE itself still finds its value on the stack. Plain braces,
           not do/while: DISPATCH may be a `break` out of the switch. */
        #define FINISH_PRED(BASE, COND) { \
            bool _hit = (COND); uint32_t _next = code[pc]; sp = (BASE); \
            if (dec_op(_next) == OP_JMP_FALSE) pc = _hit ? pc + 1u : dec_u(_next); \
            else vstack[sp++] = _hit ? T : VAL_NIL; \
            DISPATCH(); }
        CASE_OP(OP_NIL)       { vstack[sp++] = VAL_NIL; DISPATCH(); }
        CASE_OP(OP_T)         { vstack[sp++] = T; DISPATCH(); }
        CASE_OP(OP_INT)       { vstack[sp++] = make_fix((int64_t)dec_s(ins)); DISPATCH(); }
        CASE_OP(OP_CONST)     { vstack[sp++] = consts[dec_u(ins)]; DISPATCH(); }
        CASE_OP(OP_GET_LOCAL) { vstack[sp++] = vstack[fp + dec_u(ins)]; DISPATCH(); }
        CASE_OP(OP_GET_UPVAL) { vstack[sp++] = clo->upvals[dec_u(ins)]; DISPATCH(); }
        CASE_OP(OP_GET_GLOBAL) {
            uint32_t sid = dec_u(ins);
            Val v = vm->globals[sid];
            if (v == VAL_UNDEF) { SYNC_ALL(); vm_errorf(vm, "Unbound symbol: %s", vm->syms[sid].name); }
            vstack[sp++] = v;
            DISPATCH();
        }
        CASE_OP(OP_HAS_GLOBAL) { vstack[sp++] = (vm->globals[dec_u(ins)] != VAL_UNDEF) ? T : VAL_NIL; DISPATCH(); }
        CASE_OP(OP_DEF_GLOBAL) {
            if (vm->in_pmap_worker) { SYNC_ALL(); longjmp(vm->trap_head->env, JMP_IMPURE); }
            uint32_t sid = dec_u(ins);
            Val v = vstack[sp - 1];
            if (is_builtin(vm->globals[sid])) vm->builtins_pristine = false;
            vm->globals[sid] = v;
            gc_dirty_root(vm, v);
            vstack[sp - 1] = make_sym(sid);
            DISPATCH();
        }
        CASE_OP(OP_POP)       { sp--; DISPATCH(); }
        CASE_OP(OP_SLIDE)     { Val top = vstack[sp - 1]; sp -= dec_u(ins); vstack[sp - 1] = top; DISPATCH(); }
        CASE_OP(OP_DUP)       { vstack[sp] = vstack[sp - 1]; sp++; DISPATCH(); }
        CASE_OP(OP_UNWRAP_MV) { vstack[sp - 1] = unwrap_mv(vstack[sp - 1]); DISPATCH(); }
        CASE_OP(OP_VALUES) {
            uint32_t n = dec_u(ins);
            if (n == 0) vstack[sp++] = VAL_NIL;
            else if (n > 1) {
                ObjMV *mv = alloc_obj(vm, OBJ_MV, sizeof(ObjMV) + (size_t)n * sizeof(Val));
                mv->count = n;
                size_t base = sp - n;
                memcpy(mv->vals, vstack + base, (size_t)n * sizeof(Val));
                sp = base + 1;
                vstack[base] = make_obj_val(mv);
            }
            DISPATCH();
        }
        CASE_OP(OP_MV_UNPACK) {
            uint32_t n = dec_u(ins);
            Val prod = vstack[--sp];
            vm->sp = sp; vstack_ensure(vm, n + 16u); vstack = vm->vstack;
            if (is_obj_kind(prod, OBJ_MV)) {
                ObjMV *mv = (ObjMV *)as_obj(prod);
                for (uint32_t i = 0; i < n; i++) vstack[sp++] = (i < mv->count) ? mv->vals[i] : VAL_NIL;
            } else {
                for (uint32_t i = 0; i < n; i++) vstack[sp++] = (i == 0) ? prod : VAL_NIL;
            }
            DISPATCH();
        }
        CASE_OP(OP_JMP)            { pc = dec_u(ins); DISPATCH(); }
        CASE_OP(OP_JMP_FALSE)      { if (is_nil(vstack[--sp])) pc = dec_u(ins); DISPATCH(); }
        CASE_OP(OP_JMP_TRUE_KEEP)  { if (!is_nil(vstack[sp - 1])) pc = dec_u(ins); else sp--; DISPATCH(); }
        CASE_OP(OP_JMP_FALSE_KEEP) { if (is_nil(vstack[sp - 1])) pc = dec_u(ins); else sp--; DISPATCH(); }
        CASE_OP(OP_JMP_TABLE) {
            Val v = vstack[--sp];
            JumpTable *jt = &proto->jtables[dec_u(ins)];
            if (is_fix(v)) {
                int64_t k = unbox_fix(v);
                if (k >= jt->min_key && (uint64_t)(k - jt->min_key) < (uint64_t)jt->span) {
                    pc = jt->targets[k - jt->min_key];
                    DISPATCH();
                }
            }
            pc = jt->default_pc;
            DISPATCH();
        }
        CASE_OP(OP_CASE_MATCH) {
            Val key = vstack[sp - 1];
            Val datum = consts[dec_u(ins)];
            bool hit = false;
            if (is_pair(datum)) {
                Val dc = datum;
                while (is_pair(dc)) {
                    if (key_equal(vm, key, as_pair(dc)->car)) { hit = true; break; }
                    dc = as_pair(dc)->cdr;
                }
            } else {
                hit = key_equal(vm, key, datum);
            }
            FINISH_PRED(sp, hit)
        }
        CASE_OP(OP_CLOSURE) {
            Proto *sub = proto->subprotos[dec_u(ins)];
            ObjClo *nc = alloc_obj(vm, OBJ_CLO, sizeof(ObjClo) + (size_t)sub->nupvals * sizeof(Val));
            nc->proto = sub;
            nc->nupvals = sub->nupvals;
            for (uint32_t i = 0; i < sub->nupvals; i++) {
                UpvalDesc ud = sub->upvals[i];
                nc->upvals[i] = ud.is_local ? vstack[fp + ud.index] : clo->upvals[ud.index];
            }
            vstack[sp++] = make_obj_val(nc);
            DISPATCH();
        }
        CASE_OP(OP_FUTURE) {
            Proto *sub = proto->subprotos[dec_u(ins)];
            ObjClo *nc = alloc_obj(vm, OBJ_CLO, sizeof(ObjClo) + (size_t)sub->nupvals * sizeof(Val));
            nc->proto = sub;
            nc->nupvals = sub->nupvals;
            for (uint32_t i = 0; i < sub->nupvals; i++) {
                UpvalDesc ud = sub->upvals[i];
                nc->upvals[i] = ud.is_local ? vstack[fp + ud.index] : clo->upvals[ud.index];
            }
            ObjFuture *fut = alloc_obj(vm, OBJ_FUTURE, sizeof(ObjFuture));
            fut->state = 0;
            fut->clo = make_obj_val(nc);
            fut->val = VAL_NIL;
            fut->err_str = VAL_NIL;
            vstack[sp++] = make_obj_val(fut);
            DISPATCH();
        }
        /* Fast super-instructions (guarded by vm->builtins_pristine) */
        #define FAST_FALLBACK(NARGS) do { \
            uint32_t _raw = dec_u(ins), _sid = _raw & 0x7fffffu; \
            bool _fbtail = (_raw & 0x800000u) != 0; \
            SYNC_ALL(); vstack_ensure(vm, 2u); vstack = vm->vstack; \
            Val _gfn = vm->globals[_sid]; \
            if (_gfn == VAL_UNDEF) vm_errorf(vm, "Unbound symbol: %s", vm->syms[_sid].name); \
            memmove(vstack + sp - (NARGS) + 1, vstack + sp - (NARGS), (NARGS) * sizeof(Val)); \
            vstack[sp - (NARGS)] = _gfn; sp++; \
            if (_fbtail) pc++; \
            call_is_tail = _fbtail; call_unwrap = !_fbtail; call_argc = (NARGS); \
            goto do_call_common; \
        } while (0)
        #define FAST_PRED1(OPN, EXPR) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(1); \
            Val _x = vstack[sp - 1]; FINISH_PRED(sp - 1, EXPR) }
        #define FAST_FX_BIN(OPN, BID, EXPR) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val b = vstack[--sp], a = vstack[sp - 1]; \
            if (((a | b) & TAG_MASK) == 0) vstack[sp - 1] = (EXPR); \
            else { Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, BID, tmp, 2); } \
            DISPATCH(); }
        #define FAST_FX_CMP(OPN, BID, OP) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val b = vstack[--sp], a = vstack[sp - 1]; \
            if (((a | b) & TAG_MASK) == 0) FINISH_PRED(sp - 1, (int64_t)a OP (int64_t)b) \
            Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, BID, tmp, 2); \
            DISPATCH(); }
        #define GLOCAL_PAIR(OPN, FOP, SIDF, FLD, WHO) CASE_OP(OPN) { \
            uint32_t u = dec_u(ins), sid = u & 0xffffu; Val v = vm->globals[sid], a0 = vstack[fp + (u >> 16)]; \
            if (__builtin_expect(v == VAL_UNDEF, 0)) { SYNC_ALL(); vm_errorf(vm, "Unbound symbol: %s", vm->syms[sid].name); } \
            vstack[sp++] = v; \
            if (!vm->builtins_pristine) { vstack[sp++] = a0; ins = enc_u(FOP, vm->sp_syms.SIDF); FAST_FALLBACK(1); } \
            if (is_pair(a0)) vstack[sp++] = as_pair(a0)->FLD; else if (is_nil(a0)) vstack[sp++] = VAL_NIL; \
            else { SYNC_ALL(); vm_errorf(vm, WHO " on non-pair"); } DISPATCH(); }
        #define LOCAL_PAIR(OPN, FOP, FLD, WHO) CASE_OP(OPN) { \
            uint32_t u = dec_u(ins); Val a0 = vstack[fp + (u & 0xffu)]; \
            if (!vm->builtins_pristine) { vstack[sp++] = a0; ins = enc_u(FOP, u >> 8); FAST_FALLBACK(1); } \
            if (is_pair(a0)) vstack[sp++] = as_pair(a0)->FLD; else if (is_nil(a0)) vstack[sp++] = VAL_NIL; \
            else { SYNC_ALL(); vm_errorf(vm, WHO " on non-pair"); } DISPATCH(); }
        #define LOCAL_PRED(OPN, FOP, EXPR) CASE_OP(OPN) { \
            uint32_t u = dec_u(ins); Val a0 = vstack[fp + (u & 0xffu)]; \
            if (!vm->builtins_pristine) { vstack[sp++] = a0; ins = enc_u(FOP, u >> 8); FAST_FALLBACK(1); } \
            FINISH_PRED(sp, EXPR) }
        CASE_OP(OP_GLOBAL_LOCAL) {
            uint32_t u = dec_u(ins), sid = u & 0xffffu; Val v = vm->globals[sid];
            if (__builtin_expect(v == VAL_UNDEF, 0)) { SYNC_ALL(); vm_errorf(vm, "Unbound symbol: %s", vm->syms[sid].name); }
            vstack[sp] = v; vstack[sp + 1] = vstack[fp + (u >> 16)]; sp += 2; DISPATCH();
        }
        GLOCAL_PAIR(OP_GLOBAL_LOCAL_CAR, OP_FAST_CAR, sym_car, car, "car")
        GLOCAL_PAIR(OP_GLOBAL_LOCAL_CDR, OP_FAST_CDR, sym_cdr, cdr, "cdr")
        CASE_OP(OP_GET_LOCAL2)  { uint32_t u = dec_u(ins); vstack[sp] = vstack[fp + (u & 0xfffu)]; vstack[sp + 1] = vstack[fp + (u >> 12)]; sp += 2; DISPATCH(); }
        CASE_OP(OP_LOCAL_INT)   { uint32_t u = dec_u(ins); vstack[sp] = vstack[fp + (u & 0xffu)]; vstack[sp + 1] = make_fix((int64_t)(int16_t)(uint16_t)(u >> 8)); sp += 2; DISPATCH(); }
        CASE_OP(OP_LOCAL_CONST) { uint32_t u = dec_u(ins); vstack[sp] = vstack[fp + (u & 0xffu)]; vstack[sp + 1] = consts[u >> 8]; sp += 2; DISPATCH(); }
        CASE_OP(OP_LOCAL_JF)    { uint32_t u = dec_u(ins); if (is_nil(vstack[fp + (u & 0xffu)])) pc = u >> 8; DISPATCH(); }
        LOCAL_PAIR(OP_LOCAL_CAR, OP_FAST_CAR, car, "car")
        LOCAL_PAIR(OP_LOCAL_CDR, OP_FAST_CDR, cdr, "cdr")
        LOCAL_PRED(OP_LOCAL_PAIRP, OP_FAST_PAIRP, is_pair(a0))
        LOCAL_PRED(OP_LOCAL_NULL, OP_FAST_NULL, is_nil(a0))
        #undef GLOCAL_PAIR
        #undef LOCAL_PAIR
        #undef LOCAL_PRED
        CASE_OP(OP_LOCAL_VEC_REF) {
            uint32_t u = dec_u(ins); Val v = vstack[fp + (u & 0xfffu)]; uint32_t ix = u >> 12;
            if (!vm->builtins_pristine) { vstack[sp++] = v; vstack[sp++] = make_fix((int64_t)ix); ins = enc_u(OP_FAST_VEC_REF, vm->sp_syms.sym_vec_ref); FAST_FALLBACK(2); }
            if (is_obj_kind(v, OBJ_VEC) && ix < ((ObjVec *)as_obj(v))->len) { vstack[sp++] = ((ObjVec *)as_obj(v))->elems[ix]; DISPATCH(); }
            Val tmp[2] = { v, make_fix((int64_t)ix) }; SYNC_ALL(); vstack[sp++] = call_builtin(vm, B_VEC_REF, tmp, 2); DISPATCH();
        }
        CASE_OP(OP_LOCAL_CONST_EQ) {
            uint32_t u = dec_u(ins); Val a = vstack[fp + (u & 0xffu)], b = consts[u >> 8];
            if (!vm->builtins_pristine) { vstack[sp++] = a; vstack[sp++] = b; ins = enc_u(OP_FAST_EQ, vm->sp_syms.sym_eq); FAST_FALLBACK(2); }
            FINISH_PRED(sp, a == b)
        }
        CASE_OP(OP_LOCAL_CONST_EQUAL) {
            uint32_t u = dec_u(ins); Val a = vstack[fp + (u & 0xffu)], b = consts[u >> 8];
            if (!vm->builtins_pristine) { vstack[sp++] = a; vstack[sp++] = b; ins = enc_u(OP_FAST_EQUAL, vm->sp_syms.sym_equal); FAST_FALLBACK(2); }
            FINISH_PRED(sp, val_equal_fast(vm, a, b))
        }
        CASE_OP(OP_LOCAL_INT_FX_EQ) {
            uint32_t u = dec_u(ins); Val a = vstack[fp + (u & 0xffu)], b = make_fix((int64_t)(int16_t)(uint16_t)(u >> 8));
            if (!vm->builtins_pristine) { vstack[sp++] = a; vstack[sp++] = b; ins = enc_u(OP_FAST_FX_EQ, vm->sp_syms.sym_fx_eq); FAST_FALLBACK(2); }
            if (is_fix(a)) FINISH_PRED(sp, a == b)
            Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp++] = call_builtin(vm, B_FX_EQ, tmp, 2);
            DISPATCH();
        }
        CASE_OP(OP_CONST_EQ) {
            Val b = consts[dec_u(ins)];
            if (!vm->builtins_pristine) { vstack[sp++] = b; ins = enc_u(OP_FAST_EQ, vm->sp_syms.sym_eq); FAST_FALLBACK(2); }
            FINISH_PRED(sp - 1, vstack[sp - 1] == b)
        }
        CASE_OP(OP_INT_FX_EQ) {
            Val b = make_fix((int64_t)dec_s(ins));
            if (!vm->builtins_pristine) { vstack[sp++] = b; ins = enc_u(OP_FAST_FX_EQ, vm->sp_syms.sym_fx_eq); FAST_FALLBACK(2); }
            Val a = vstack[sp - 1];
            if (is_fix(a)) FINISH_PRED(sp - 1, a == b)
            Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_FX_EQ, tmp, 2);
            DISPATCH();
        }
        CASE_OP(OP_FAST_CAR) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val a0 = vstack[sp - 1];
            if (is_pair(a0)) vstack[sp - 1] = as_pair(a0)->car;
            else if (!is_nil(a0)) { SYNC_ALL(); vm_errorf(vm, "car on non-pair"); }
            DISPATCH();
        }
        CASE_OP(OP_FAST_CDR) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val a0 = vstack[sp - 1];
            if (is_pair(a0)) vstack[sp - 1] = as_pair(a0)->cdr;
            else if (!is_nil(a0)) { SYNC_ALL(); vm_errorf(vm, "cdr on non-pair"); }
            DISPATCH();
        }
        CASE_OP(OP_FAST_CADR) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val a0 = vstack[sp - 1];
            if (is_pair(a0)) {
                Val d = as_pair(a0)->cdr;
                if (is_pair(d)) vstack[sp - 1] = as_pair(d)->car;
                else if (is_nil(d)) vstack[sp - 1] = VAL_NIL;
                else { SYNC_ALL(); vm_errorf(vm, "cadr on non-pair"); }
            } else if (!is_nil(a0)) { SYNC_ALL(); vm_errorf(vm, "cadr on non-pair"); }
            DISPATCH();
        }
        FAST_PRED1(OP_FAST_NULL, is_nil(_x))
        FAST_PRED1(OP_FAST_PAIRP, is_pair(_x))
        FAST_PRED1(OP_FAST_SYMBOLP, is_sym(_x))
        FAST_PRED1(OP_FAST_STRINGP, is_obj_kind(_x, OBJ_STR))
        FAST_PRED1(OP_FAST_VECP, is_obj_kind(_x, OBJ_VEC))
        FAST_PRED1(OP_FAST_NUMBERP, is_int_val(_x))
        FAST_PRED1(OP_FAST_F64P, is_obj_kind(_x, OBJ_F64))
        #define FAST_BIN2(OPN, EXPR) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val b = vstack[--sp], a = vstack[sp - 1]; vstack[sp - 1] = (EXPR); DISPATCH(); }
        #define FAST_PRED2(OPN, COND) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val b = vstack[--sp], a = vstack[sp - 1]; FINISH_PRED(sp - 1, COND) }
        #define FAST_ARITH2(OPN, BID, OP) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val b = vstack[--sp], a = vstack[sp - 1]; \
            if (((a | b) & TAG_MASK) == 0) { int64_t r = unbox_fix(a) OP unbox_fix(b); \
                vstack[sp - 1] = (r >= FX_MIN && r <= FX_MAX) ? make_fix(r) : int_from_i64(vm, r); \
            } else { Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, BID, tmp, 2); } \
            DISPATCH(); }
        #define FAST_IDX(OPN, BID, KIND, TYPE, GET) CASE_OP(OPN) { \
            if (!vm->builtins_pristine) FAST_FALLBACK(2); \
            Val idxv = vstack[--sp], seq = vstack[sp - 1]; \
            if (is_fix(idxv) && is_obj_kind(seq, KIND)) { \
                int64_t idx = unbox_fix(idxv); TYPE *obj = (TYPE *)as_obj(seq); \
                if (idx >= 0 && (uint64_t)idx < obj->len) { vstack[sp - 1] = (GET); DISPATCH(); } \
            } \
            Val tmp[2] = { seq, idxv }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, BID, tmp, 2); DISPATCH(); }
        FAST_BIN2(OP_FAST_CONS, alloc_pair(vm, a, b))
        FAST_PRED2(OP_FAST_EQ, a == b)
        FAST_PRED2(OP_FAST_EQUAL, val_equal_fast(vm, a, b))
        CASE_OP(OP_FAST_NTH) {
            if (!vm->builtins_pristine) FAST_FALLBACK(2);
            Val lst = vstack[--sp], idxv = vstack[sp - 1];
            if (is_fix(idxv)) {
                int64_t idx = unbox_fix(idxv);
                if (idx < 0) { vstack[sp - 1] = VAL_NIL; DISPATCH(); }
                Val cur = lst;
                while (idx > 0 && is_pair(cur)) { cur = as_pair(cur)->cdr; idx--; }
                vstack[sp - 1] = is_pair(cur) ? as_pair(cur)->car : VAL_NIL; DISPATCH();
            }
            Val tmp[2] = { idxv, lst }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_NTH, tmp, 2); DISPATCH();
        }
        FAST_FX_BIN(OP_FAST_FX_ADD, B_FX_ADD, a + b)
        FAST_FX_BIN(OP_FAST_FX_SUB, B_FX_SUB, a - b)
        FAST_FX_CMP(OP_FAST_FX_EQ, B_FX_EQ, ==)
        FAST_FX_CMP(OP_FAST_FX_LT, B_FX_LT, <)
        FAST_FX_CMP(OP_FAST_FX_GT, B_FX_GT, >)
        FAST_FX_CMP(OP_FAST_FX_LE, B_FX_LE, <=)
        FAST_FX_CMP(OP_FAST_FX_GE, B_FX_GE, >=)
        FAST_FX_BIN(OP_FAST_FXAND,  B_FXAND,  a & b)
        FAST_FX_BIN(OP_FAST_FXOR,   B_FXOR,   a | b)
        CASE_OP(OP_FAST_FXSHL) {
            if (!vm->builtins_pristine) FAST_FALLBACK(2);
            Val b = vstack[--sp], a = vstack[sp - 1];
            if (((a | b) & TAG_MASK) == 0) {
                unsigned s = (unsigned)(unbox_fix(b) & 63);
                vstack[sp - 1] = (s >= 61u) ? 0 : (a << s);
            } else { Val tmp[2] = { a, b }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_FXSHL, tmp, 2); }
            DISPATCH();
        }
        FAST_ARITH2(OP_FAST_ADD2, B_ADD, +)
        FAST_ARITH2(OP_FAST_SUB2, B_SUB, -)
        CASE_OP(OP_FAST_AT) {
            if (!vm->builtins_pristine) FAST_FALLBACK(2);
            Val idxv = vstack[--sp], seq = vstack[sp - 1];
            if (is_fix(idxv)) {
                int64_t idx = unbox_fix(idxv);
                if (is_obj_kind(seq, OBJ_VEC)) {
                    ObjVec *ov = (ObjVec *)as_obj(seq);
                    if (idx >= 0 && (uint64_t)idx < ov->len) { vstack[sp - 1] = ov->elems[idx]; DISPATCH(); }
                } else if (is_obj_kind(seq, OBJ_STR)) {
                    ObjStr *s = (ObjStr *)as_obj(seq);
                    if (idx >= 0 && (uint64_t)idx < s->len) { vstack[sp - 1] = make_fix((unsigned char)s->data[idx]); DISPATCH(); }
                } else if (is_obj_kind(seq, OBJ_I64VEC)) {
                    ObjI64Vec *iv = (ObjI64Vec *)as_obj(seq);
                    if (idx >= 0 && (uint64_t)idx < iv->len) { vstack[sp - 1] = i64v_get(iv, (size_t)idx); DISPATCH(); }
                }
            }
            Val tmp[2] = { seq, idxv }; SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_AT, tmp, 2); DISPATCH();
        }
        CASE_OP(OP_FAST_LEN) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val x = vstack[sp - 1];
            if (is_nil(x)) { vstack[sp - 1] = 0; DISPATCH(); }
            if (is_obj(x)) {
                ObjHdr *o = as_obj(x);
                if (o->kind == OBJ_STR)    { vstack[sp - 1] = make_fix((int64_t)((ObjStr *)o)->len); DISPATCH(); }
                if (o->kind == OBJ_VEC)    { vstack[sp - 1] = make_fix((int64_t)((ObjVec *)o)->len); DISPATCH(); }
                if (o->kind == OBJ_I64VEC) { vstack[sp - 1] = make_fix((int64_t)((ObjI64Vec *)o)->len); DISPATCH(); }
                if (o->kind == OBJ_MAP)    { vstack[sp - 1] = make_fix((int64_t)((ObjMap *)o)->len); DISPATCH(); }
            }
            SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_LEN, &x, 1); DISPATCH();
        }
        CASE_OP(OP_FAST_STR) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val x = vstack[sp - 1];
            if (is_obj_kind(x, OBJ_STR)) DISPATCH();
            if (is_sym(x)) { vstack[sp - 1] = sym_str_val(vm, sym_id(x)); DISPATCH(); }
            SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_STR, &x, 1); DISPATCH();
        }
        FAST_IDX(OP_FAST_VEC_REF, B_VEC_REF, OBJ_VEC, ObjVec, obj->elems[idx])
        FAST_IDX(OP_FAST_I64V_REF, B_I64V_REF, OBJ_I64VEC, ObjI64Vec, i64v_get(obj, (size_t)idx))
        CASE_OP(OP_FAST_VEC_LEN) {
            if (!vm->builtins_pristine) FAST_FALLBACK(1);
            Val x = vstack[sp - 1];
            if (is_obj_kind(x, OBJ_VEC)) { vstack[sp - 1] = make_fix((int64_t)((ObjVec *)as_obj(x))->len); DISPATCH(); }
            SYNC_ALL(); vstack[sp - 1] = call_builtin(vm, B_VEC_LEN, &x, 1); DISPATCH();
        }
        FAST_IDX(OP_FAST_CHAR_CODE_AT, B_CHAR_CODE_AT, OBJ_STR, ObjStr, make_fix((unsigned char)obj->data[idx]))
        #undef FAST_BIN2
        #undef FAST_PRED2
        #undef FAST_ARITH2
        #undef FAST_IDX
        CASE_OP(OP_FAST_MAP_GET) {
            if (!vm->builtins_pristine) FAST_FALLBACK(2);
            Val k = vstack[--sp], mv = vstack[sp - 1];
            if (is_obj_kind(mv, OBJ_MAP)) {
                ObjMap *m = (ObjMap *)as_obj(mv);
                Val out = VAL_NIL;
                if (!is_nil(m->root)) hamt_get(vm, m->root, lisp_hash(vm, k), k, &out);
                vstack[sp - 1] = out;
                DISPATCH();
            }
            Val tmp[2] = { mv, k }; SYNC_ALL();
            vstack[sp - 1] = call_builtin(vm, B_MAP_GET, tmp, 2);
            DISPATCH();
        }
        CASE_OP(OP_FAST_MAP_HAS) {
            if (!vm->builtins_pristine) FAST_FALLBACK(2);
            Val k = vstack[--sp], mv = vstack[sp - 1];
            if (is_obj_kind(mv, OBJ_MAP)) {
                ObjMap *m = (ObjMap *)as_obj(mv);
                FINISH_PRED(sp - 1, !is_nil(m->root) && hamt_get(vm, m->root, lisp_hash(vm, k), k, NULL))
            }
            Val tmp[2] = { mv, k }; SYNC_ALL();
            vstack[sp - 1] = call_builtin(vm, B_MAP_HAS, tmp, 2);
            DISPATCH();
        }
        #undef FAST_PRED1
        #undef FAST_FX_BIN
        #undef FAST_FX_CMP
        #undef FINISH_PRED
        CASE_OP(OP_SHIFT_BIGLIT) {
            /* Stack: fn, x, bigint literal. Native masks a literal count to its low 6 bits only
               when the captured callee is fxshl/fxshr; any other callee receives the literal unchanged. */
            uint32_t mode = dec_u(ins);
            Val g = vstack[sp - 3];
            if (is_builtin(g) && (builtin_id(g) == B_FXSHL || builtin_id(g) == B_FXSHR)) {
                ObjBigInt *bc = (ObjBigInt *)as_obj(vstack[sp - 1]);
                int64_t lo = (bc->nlimbs > 0) ? (int64_t)(bc->limbs[0] & 63u) : 0;
                if (bc->sign < 0) lo = (64 - lo) & 63;
                Val tmp[2] = { vstack[sp - 2], make_fix(lo) };
                SYNC_ALL();
                Val r = call_builtin(vm, (BuiltinId)builtin_id(g), tmp, 2);
                sp -= 2;
                vstack[sp - 1] = r;
                DISPATCH();
            }
            if (mode == 2u) pc++;
            call_is_tail = (mode == 2u);
            call_unwrap = (mode == 0u);
            call_argc = 2;
            goto do_call_common;
        }
        #undef FAST_FALLBACK
        #define TAIL_COPY_ARGS(ARGC, ARGS) do { \
            switch (ARGC) { \
            case 5: vstack[fp + 0] = (ARGS)[0]; vstack[fp + 1] = (ARGS)[1]; vstack[fp + 2] = (ARGS)[2]; vstack[fp + 3] = (ARGS)[3]; vstack[fp + 4] = (ARGS)[4]; break; \
            case 4: vstack[fp + 0] = (ARGS)[0]; vstack[fp + 1] = (ARGS)[1]; vstack[fp + 2] = (ARGS)[2]; vstack[fp + 3] = (ARGS)[3]; break; \
            case 3: vstack[fp + 0] = (ARGS)[0]; vstack[fp + 1] = (ARGS)[1]; vstack[fp + 2] = (ARGS)[2]; break; \
            case 2: vstack[fp + 0] = (ARGS)[0]; vstack[fp + 1] = (ARGS)[1]; break; \
            case 1: vstack[fp + 0] = (ARGS)[0]; break; \
            case 0: break; \
            default: for (uint32_t _i = 0; _i < (ARGC); _i++) vstack[fp + _i] = (ARGS)[_i]; break; \
            } } while (0)
        CASE_OP(OP_CALL) {
            uint32_t argc = dec_u(ins); size_t fn_pos = sp - argc - 1; Val fn = vstack[fn_pos];
            if (__builtin_expect(is_obj_kind(fn, OBJ_CLO), 1)) {
                ObjClo *tc = (ObjClo *)as_obj(fn); Proto *tp = tc->proto;
                if (__builtin_expect(!tp->has_rest && argc == tp->arity && !vm->has_fuel &&
                                     vm->frame_top < vm->eval_limit && vm->frame_top + 1 <= vm->frame_cap &&
                                     sp + (size_t)tp->max_stack + 16u <= vm->vstack_cap, 1)) {
                    fr->pc = pc; if (vm->frame_hwm < vm->frame_top) vm->frame_hwm = vm->frame_top;
                    Frame *nf = &vm->frames[vm->frame_top++];
                    nf->clo = tc; nf->proto = tp; nf->pc = 0; nf->unwrap_ret = 1u; nf->fp = fn_pos + 1; nf->fn_slot = fn_pos;
                    fr = nf; clo = tc; proto = tp; code = tp->code; consts = tp->consts; pc = 0; fp = nf->fp;
                    if (__builtin_expect(vm->young_bytes >= vm->nursery_limit, 0)) { vm->sp = sp; gc_safepoint(vm); }
                    DISPATCH();
                }
            }
            call_is_tail = false; call_unwrap = true; call_argc = argc; goto do_call_common;
        }
        CASE_OP(OP_TAILCALL) {
            uint32_t argc = dec_u(ins); size_t fn_pos = sp - argc - 1; Val fn = vstack[fn_pos];
            if (__builtin_expect(is_obj_kind(fn, OBJ_CLO), 1)) {
                ObjClo *tc = (ObjClo *)as_obj(fn); Proto *tp = tc->proto;
                if (__builtin_expect(!tp->has_rest && argc == tp->arity && !vm->has_fuel, 1)) {
                    TAIL_COPY_ARGS(argc, vstack + fn_pos + 1); sp = fp + argc;
                    if (tc == clo) {
                        pc = 0; if (__builtin_expect(vm->young_bytes >= vm->nursery_limit, 0)) { fr->pc = 0; vm->sp = sp; gc_safepoint(vm); }
                        DISPATCH();
                    }
                    if (__builtin_expect(sp + (size_t)tp->max_stack + 16u > vm->vstack_cap, 0)) { vm->sp = sp; vstack_ensure(vm, (size_t)tp->max_stack + 16u); vstack = vm->vstack; }
                    fr->clo = tc; fr->proto = tp; fr->pc = 0; clo = tc; proto = tp; code = tp->code; consts = tp->consts; pc = 0;
                    if (__builtin_expect(vm->young_bytes >= vm->nursery_limit, 0)) { vm->sp = sp; gc_safepoint(vm); }
                    DISPATCH();
                }
            }
            call_is_tail = true; call_unwrap = false; call_argc = argc; goto do_call_common;
        }
        CASE_OP(OP_CALL_MV) {
            call_is_tail = false; call_unwrap = false; call_argc = dec_u(ins);
        do_call_common:;
            bool is_tail = call_is_tail;
            uint32_t argc = call_argc;
            size_t fn_pos = sp - argc - 1;
            Val fn = vstack[fn_pos];
            Val *args = vstack + fn_pos + 1;
            /* Unwind funcall / apply in a loop for true TCO! */
            while (is_builtin(fn)) {
                BuiltinId bid = (BuiltinId)builtin_id(fn);
                if (bid == B_FUNCALL) {
                    /* Collapse a run of funcall heads into one shift, so a data-built chain of N funcalls
                       costs O(N) instead of O(N^2) memmoves; each unwrap is one sandbox fuel unit. */
                    uint32_t k = 0;
                    do {
                        if (argc - k < 1u) { SYNC_ALL(); vm_errorf(vm, "funcall requires at least 1 argument"); }
                        if (vm->has_fuel) {
                            if (vm->fuel_left == 0) { SYNC_ALL(); vm_errorf(vm, "Sandbox fuel limit exceeded"); }
                            vm->fuel_left--;
                        }
                        fn = args[k++];
                    } while (is_builtin(fn) && builtin_id(fn) == B_FUNCALL);
                    memmove(vstack + fn_pos, args + k - 1u, (argc - k + 1u) * sizeof(Val));
                    argc -= k;
                    sp = fn_pos + 1 + argc;
                    args = vstack + fn_pos + 1;
                    continue;
                }
                if (bid == B_APPLY) {
                    if (argc < 2) { SYNC_ALL(); vm_errorf(vm, "apply requires at least 2 arguments"); }
                    if (vm->has_fuel) {
                        if (vm->fuel_left == 0) { SYNC_ALL(); vm_errorf(vm, "Sandbox fuel limit exceeded"); }
                        vm->fuel_left--;
                    }
                    Val nfn = args[0];
                    Val tail = args[argc - 1];
                    size_t tlen = 0;
                    Val cur = tail;
                    while (is_pair(cur)) { tlen++; cur = as_pair(cur)->cdr; }
                    if (!is_nil(cur)) { SYNC_ALL(); vm_errorf(vm, "apply expects proper list"); }
                    uint32_t prefix = argc - 2u;
                    if (tlen > UINT32_MAX - prefix) { SYNC_ALL(); vm_errorf(vm, "apply argument list too long"); }
                    uint32_t new_argc = prefix + (uint32_t)tlen;
                    vm->sp = sp;
                    vstack_ensure(vm, (size_t)new_argc + 32u);
                    vstack = vm->vstack;
                    args = vstack + fn_pos + 1;
                    vstack[fn_pos] = nfn;
                    if (prefix > 0) memmove(vstack + fn_pos + 1, args + 1, prefix * sizeof(Val));
                    cur = tail;
                    for (size_t i = 0; i < tlen; i++, cur = as_pair(cur)->cdr) {
                        vstack[fn_pos + 1 + prefix + i] = as_pair(cur)->car;
                    }
                    fn = nfn;
                    argc = new_argc;
                    sp = fn_pos + 1 + argc;
                    args = vstack + fn_pos + 1;
                    continue;
                }
                /* Hot inline fast-paths (also keeps nested builtin calls fast when s0_expr_no_call skips OP_FAST_*) */
                Val res;
                switch (bid) {
                case B_LIST: res = VAL_NIL; for (uint32_t i = argc; i > 0; i--) res = alloc_pair(vm, args[i - 1], res); break;
                case B_CONS: if (argc != 2) goto slow_bi; res = alloc_pair(vm, args[0], args[1]); break;
                case B_CAR: if (argc != 1 || (!is_pair(args[0]) && !is_nil(args[0]))) goto slow_bi; res = is_pair(args[0]) ? as_pair(args[0])->car : VAL_NIL; break;
                case B_CDR: if (argc != 1 || (!is_pair(args[0]) && !is_nil(args[0]))) goto slow_bi; res = is_pair(args[0]) ? as_pair(args[0])->cdr : VAL_NIL; break;
                case B_CADR: if (argc != 1) goto slow_bi; { Val _x = args[0]; if (is_nil(_x)) res = VAL_NIL; else if (is_pair(_x)) { Val _d = as_pair(_x)->cdr; if (is_pair(_d)) res = as_pair(_d)->car; else if (is_nil(_d)) res = VAL_NIL; else goto slow_bi; } else goto slow_bi; } break;
                case B_CDDR: if (argc != 1) goto slow_bi; { Val _x = args[0]; if (is_nil(_x)) res = VAL_NIL; else if (is_pair(_x)) { Val _d = as_pair(_x)->cdr; if (is_pair(_d)) res = as_pair(_d)->cdr; else if (is_nil(_d)) res = VAL_NIL; else goto slow_bi; } else goto slow_bi; } break;
                case B_NULL: case B_NOT: if (argc != 1) goto slow_bi; res = is_nil(args[0]) ? T : VAL_NIL; break;
                case B_PAIRP: if (argc != 1) goto slow_bi; res = is_pair(args[0]) ? T : VAL_NIL; break;
                case B_SYMBOLP: if (argc != 1) goto slow_bi; res = is_sym(args[0]) ? T : VAL_NIL; break;
                case B_VECP: if (argc != 1) goto slow_bi; res = is_obj_kind(args[0], OBJ_VEC) ? T : VAL_NIL; break;
                case B_I64VP: if (argc != 1) goto slow_bi; res = is_obj_kind(args[0], OBJ_I64VEC) ? T : VAL_NIL; break;
                case B_EQ: if (argc != 2) goto slow_bi; res = (args[0] == args[1]) ? T : VAL_NIL; break;
                case B_EQUAL:
                    if (argc != 2) goto slow_bi;
                    res = val_equal_fast(vm, args[0], args[1]) ? T : VAL_NIL; break;
                case B_STR:
                    if (argc != 1) goto slow_bi;
                    if (is_obj_kind(args[0], OBJ_STR)) { res = args[0]; break; }
                    if (is_sym(args[0])) { res = sym_str_val(vm, sym_id(args[0])); break; }
                    goto slow_bi;
                case B_STR_DOWNCASE:
                    if (argc == 1 && is_obj_kind(args[0], OBJ_STR) && (((ObjStr *)as_obj(args[0]))->has_hash & 4u)) { res = args[0]; break; }
                    goto slow_bi;
                case B_FX_ADD: if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = args[0] + args[1]; break;
                case B_FX_SUB: if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = args[0] - args[1]; break;
                case B_FX_MUL: if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = make_fix(to_fx61_i64((int64_t)((uint64_t)unbox_fix(args[0]) * (uint64_t)unbox_fix(args[1])))); break;
                case B_FXAND:  if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = args[0] & args[1]; break;
                case B_FXOR:   if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = args[0] | args[1]; break;
                case B_FXXOR:  if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = args[0] ^ args[1]; break;
                case B_FXSHL:  if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; { uint64_t _sh = (uint64_t)unbox_fix(args[1]) & 63u; res = (_sh >= 61u) ? 0 : make_fix(to_fx61_i64((int64_t)((uint64_t)unbox_fix(args[0]) << _sh))); } break;
                case B_FXSHR:  if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; { int64_t _x = unbox_fix(args[0]); unsigned _sh = (unsigned)(unbox_fix(args[1]) & 63); res = (_sh >= 61u) ? make_fix(_x < 0 ? -1 : 0) : make_fix(to_fx61_i64((_x < 0) ? (int64_t)(~((~(uint64_t)_x) >> _sh)) : (int64_t)((uint64_t)_x >> _sh))); } break;
                case B_FX_EQ:  case B_NUMEQ: if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = (args[0] == args[1]) ? T : VAL_NIL; break;
                case B_FX_LT:  case B_LT:    if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = ((int64_t)args[0] < (int64_t)args[1]) ? T : VAL_NIL; break;
                case B_FX_LE:  case B_LE:    if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = ((int64_t)args[0] <= (int64_t)args[1]) ? T : VAL_NIL; break;
                case B_FX_GT:  case B_GT:    if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = ((int64_t)args[0] > (int64_t)args[1]) ? T : VAL_NIL; break;
                case B_FX_GE:  case B_GE:    if (argc != 2 || ((args[0] | args[1]) & TAG_MASK) != 0) goto slow_bi; res = ((int64_t)args[0] >= (int64_t)args[1]) ? T : VAL_NIL; break;
                case B_VEC_REF:
                    if (argc != 2 || !is_obj_kind(args[0], OBJ_VEC) || !is_fix(args[1])) goto slow_bi;
                    { ObjVec *ov = (ObjVec *)as_obj(args[0]); int64_t ix = unbox_fix(args[1]); if (ix < 0 || (uint64_t)ix >= ov->len) goto slow_bi; res = ov->elems[ix]; } break;
                case B_I64V_REF:
                    if (argc != 2 || !is_obj_kind(args[0], OBJ_I64VEC) || !is_fix(args[1])) goto slow_bi;
                    { ObjI64Vec *iv = (ObjI64Vec *)as_obj(args[0]); int64_t ix = unbox_fix(args[1]); if (ix < 0 || (uint64_t)ix >= iv->len) goto slow_bi; res = i64v_get(iv, (size_t)ix); } break;
                case B_AT:
                    if (argc != 2 || !is_fix(args[1]) || !is_obj(args[0])) goto slow_bi;
                    { int64_t ix = unbox_fix(args[1]); ObjHdr *oh = as_obj(args[0]);
                      if (ix < 0) goto slow_bi;
                      if (oh->kind == OBJ_VEC && (uint64_t)ix < ((ObjVec *)oh)->len) { res = ((ObjVec *)oh)->elems[ix]; break; }
                      if (oh->kind == OBJ_I64VEC && (uint64_t)ix < ((ObjI64Vec *)oh)->len) { res = i64v_get((ObjI64Vec *)oh, (size_t)ix); break; }
                      if (oh->kind == OBJ_STR && (uint64_t)ix < ((ObjStr *)oh)->len) { res = make_fix((unsigned char)((ObjStr *)oh)->data[ix]); break; }
                      goto slow_bi; }
                case B_CHAR_CODE_AT:
                    if (argc != 2 || !is_obj_kind(args[0], OBJ_STR) || !is_fix(args[1])) goto slow_bi;
                    { ObjStr *os = (ObjStr *)as_obj(args[0]); int64_t ix = unbox_fix(args[1]); if (ix < 0 || (uint64_t)ix >= os->len) goto slow_bi; res = make_fix((unsigned char)os->data[ix]); } break;
                case B_I64V_LEN: if (argc != 1 || !is_obj_kind(args[0], OBJ_I64VEC)) goto slow_bi; res = make_fix((int64_t)((ObjI64Vec *)as_obj(args[0]))->len); break;
                case B_MAP_LEN:  if (argc != 1 || !is_obj_kind(args[0], OBJ_MAP)) goto slow_bi; res = make_fix((int64_t)((ObjMap *)as_obj(args[0]))->len); break;
                case B_LEN:
                    if (argc != 1 || !is_obj(args[0])) goto slow_bi;
                    { ObjHdr *oh = as_obj(args[0]);
                      if (oh->kind == OBJ_STR) res = make_fix((int64_t)((ObjStr *)oh)->len);
                      else if (oh->kind == OBJ_VEC) res = make_fix((int64_t)((ObjVec *)oh)->len);
                      else if (oh->kind == OBJ_I64VEC) res = make_fix((int64_t)((ObjI64Vec *)oh)->len);
                      else if (oh->kind == OBJ_MAP) res = make_fix((int64_t)((ObjMap *)oh)->len);
                      else goto slow_bi; } break;
                case B_FORCE: case B_PMAP: case B_PMAP_VEC: case B_PFOLD:
                case B_XA_TRY: case B_XA_JIT_SANDBOX:
                    SYNC_ALL(); res = call_builtin(vm, bid, args, argc); LOAD_ALL(); break;
                default: slow_bi:
                    SYNC_ALL(); res = call_builtin(vm, bid, args, argc); break;
                }
                if (call_unwrap && is_obj_kind(res, OBJ_MV)) res = unwrap_mv(res);
                vstack[fn_pos] = res;
                sp = fn_pos + 1;
                if (is_tail) goto do_ret;
                DISPATCH();
            }
            if (!is_obj_kind(fn, OBJ_CLO)) {
                SYNC_ALL();
                Val fs = format_sexp_val(vm, fn);
                vm_errorf(vm, "Not callable: %s", ((ObjStr *)as_obj(fs))->data);
            }
            ObjClo *target_clo = (ObjClo *)as_obj(fn);
            Proto *target_proto = target_clo->proto;
            if (!target_proto->has_rest) {
                if (argc != target_proto->arity) {
                    SYNC_ALL();
                    vm_errorf(vm, "Function %s expects %u args, got %u",
                              target_proto->name ? target_proto->name : "<lambda>",
                              target_proto->arity, argc);
                }
            } else if (argc < (uint32_t)target_proto->arity - 1u) {
                SYNC_ALL();
                vm_errorf(vm, "Function %s expects at least %u args, got %u",
                          target_proto->name ? target_proto->name : "<lambda>",
                          (uint32_t)target_proto->arity - 1u, argc);
            }
            if (__builtin_expect(vm->has_fuel, 0)) {
                if (vm->fuel_left == 0) { SYNC_ALL(); vm_errorf(vm, "Sandbox fuel limit exceeded"); }
                vm->fuel_left--;
            }
            if (target_proto->has_rest) {
                SYNC_ALL();
                Val rest = pack_rest_args(vm, target_proto, args, argc);
                /* With no trailing args the rest slot is one past the old top. */
                if (sp == vm->vstack_cap && argc == (uint32_t)target_proto->arity - 1u) {
                    vstack_ensure(vm, 1u);
                    vstack = vm->vstack;
                    args = vstack + fn_pos + 1;
                }
                argc = target_proto->arity;
                args[argc - 1u] = rest;
                sp = fn_pos + 1u + argc;
            }
            if (is_tail) {
                TAIL_COPY_ARGS(argc, args); sp = fp + argc; vm->sp = sp;
                if (target_clo == clo) { pc = 0; gc_safepoint(vm); DISPATCH(); }
                if (sp + (size_t)target_proto->max_stack + 16u > vm->vstack_cap) { vstack_ensure(vm, (size_t)target_proto->max_stack + 16u); vstack = vm->vstack; }
                fr->clo = target_clo; fr->proto = target_proto; fr->pc = 0;
                clo = target_clo; proto = target_proto; code = proto->code; consts = proto->consts;
                pc = 0; gc_safepoint(vm); DISPATCH();
            }
            #undef TAIL_COPY_ARGS
            SYNC_ALL();
            if (__builtin_expect(vm->frame_top >= vm->eval_limit, 0)) vm_errorf(vm, "Stack overflow");
            if (vm->frame_hwm < vm->frame_top) vm->frame_hwm = vm->frame_top;
            if (__builtin_expect(vm->frame_top + 1 > vm->frame_cap, 0)) frames_ensure(vm, 1);
            if (__builtin_expect(sp + (size_t)target_proto->max_stack + 16u > vm->vstack_cap, 0)) {
                vstack_ensure(vm, (size_t)target_proto->max_stack + 16u);
                vstack = vm->vstack;
            }
            Frame *nf = &vm->frames[vm->frame_top++];
            nf->clo = target_clo;
            nf->proto = target_proto;
            nf->pc = 0;
            nf->unwrap_ret = call_unwrap ? 1u : 0u;
            nf->fp = fn_pos + 1;
            nf->fn_slot = fn_pos;
            fr = nf;
            clo = target_clo;
            proto = target_proto;
            code = proto->code;
            consts = proto->consts;
            pc = 0;
            fp = nf->fp;
            gc_safepoint(vm);
            DISPATCH();
        }
        CASE_OP(OP_RET)
        do_ret: {
            Val rv = vstack[--sp];
            if (fr->unwrap_ret && is_obj_kind(rv, OBJ_MV)) {
                ObjMV *mv = (ObjMV *)as_obj(rv);
                rv = mv->count > 0 ? mv->vals[0] : VAL_NIL;
            }
            size_t ret_slot = fr->fn_slot;
            vm->frame_top--;
            if (vm->frame_top < target_frame_top) {
                vm->sp = ret_slot;
                return rv;
            }
            sp = ret_slot;
            vstack[sp++] = rv;
            fr = &vm->frames[vm->frame_top - 1];
            proto = fr->proto;
            clo = fr->clo;
            code = proto->code;
            consts = proto->consts;
            pc = fr->pc;
            fp = fr->fp;
            DISPATCH();
        }
        CASE_OP(OP_CATCH_PUSH) {
            if (vm->catch_top == vm->catch_cap) {
                vm->catch_cap = vm->catch_cap ? vm->catch_cap * 2u : 32u;
                vm->catches = xrealloc(vm->catches, vm->catch_cap * sizeof(CatchEntry));
            }
            vm->catches[vm->catch_top++] = (CatchEntry){
                vm->frame_top, sp, vm->root_top, dec_u(ins), vm->c_depth
            };
            DISPATCH();
        }
        CASE_OP(OP_CATCH_POP) {
            if (vm->catch_top > 0) vm->catch_top--;
            DISPATCH();
        }
        CASE_OP(OP_RETURN_VAL) {
            Val rv = vstack[--sp];
            if (vm->catch_top == 0) { SYNC_ALL(); vm_errorf(vm, "return-val outside catch-return"); }
            CatchEntry ce = vm->catches[--vm->catch_top];
            if (ce.c_depth < vm->c_depth) {
                vm->return_signal_val = rv;
                vm->catches[vm->catch_top++] = ce;
                SYNC_ALL();
                vm_trap_pop(vm, vm->trap_head); /* the trap vm_run pushed for this loop */
                vm->c_depth--;
                if (vm->trap_head) longjmp(vm->trap_head->env, JMP_RETURN);
                vm_errorf(vm, "return-val outside catch-return");
            }
            vm->frame_top = ce.frame_top;
            sp = ce.sp;
            vm->root_top = ce.root_top;
            vstack[sp++] = rv;
            vm->sp = sp;
            LOAD_ALL();
            pc = ce.end_pc;
            DISPATCH();
        }
        CASE_OP(OP_RAISE_ERR)    { Val sv = consts[dec_u(ins)]; SYNC_ALL(); vm_errorf(vm, "%s", ((ObjStr *)as_obj(sv))->data); }
        CASE_OP(OP_QQ_CONS)      { Val d = vstack[--sp], a = vstack[--sp]; vstack[sp++] = alloc_pair(vm, a, d); DISPATCH(); }
        CASE_OP(OP_QQ_REV_CONS)  { Val el = vstack[--sp], ac = vstack[--sp]; vstack[sp++] = alloc_pair(vm, el, ac); DISPATCH(); }
        CASE_OP(OP_QQ_REV_SPLICE) {
            Val lst = vstack[--sp];
            Val acc = vstack[--sp];
            Val cur = lst;
            while (is_pair(cur)) { acc = alloc_pair(vm, as_pair(cur)->car, acc); cur = as_pair(cur)->cdr; }
            if (!is_nil(cur)) {
                StrBuf spb;
                char smsg[2048];
                sb_init(&spb);
                SYNC_ALL();
                format_sexp_into(vm, lst, &spb);
                snprintf(smsg, sizeof(smsg), "%s", spb.data);
                free(spb.data);
                vm_errorf(vm, "unquote-splicing: expected proper list, got %s", smsg);
            }
            vstack[sp++] = acc;
            DISPATCH();
        }
        CASE_OP(OP_QQ_REV_APPEND) {
            Val tail = vstack[--sp];
            Val rev = vstack[--sp];
            Val res = tail;
            while (is_pair(rev)) { res = alloc_pair(vm, as_pair(rev)->car, res); rev = as_pair(rev)->cdr; }
            vstack[sp++] = res;
            DISPATCH();
        }
        CASE_OP(OP_QQ_REV_TO_VEC) {
            Val rev = vstack[--sp];
            size_t cnt = 0;
            Val cur = rev;
            while (is_pair(cur)) { cnt++; cur = as_pair(cur)->cdr; }
            if (cnt == 0) {
                vstack[sp++] = vm->empty_vec;
            } else {
                Val vec = make_vec_raw(vm, cnt);
                ObjVec *ov = (ObjVec *)as_obj(vec);
                cur = rev;
                for (size_t i = cnt; i > 0; i--, cur = as_pair(cur)->cdr) ov->elems[i - 1] = as_pair(cur)->car;
                vstack[sp++] = vec;
            }
            DISPATCH();
        }
        CASE_OP(OP_MAKE_MG_SYM) {
            Val mid = vstack[--sp];
            if (!is_int_val(mid)) { SYNC_ALL(); vm_errorf(vm, "Invalid macro gensym id"); }
            ObjStr *pfx = (ObjStr *)as_obj(consts[dec_u(ins)]);
            Val msv = int_to_str_val(vm, mid);
            ObjStr *ms = (ObjStr *)as_obj(msv);
            size_t tot = 5u + ms->len + 1u + pfx->len;
            char sbuf[256];
            char *buf = (tot <= sizeof(sbuf)) ? sbuf : xmalloc(tot);
            memcpy(buf, "__mg_", 5u);
            memcpy(buf + 5u, ms->data, ms->len);
            buf[5u + ms->len] = '_';
            memcpy(buf + 5u + ms->len + 1u, pfx->data, pfx->len);
            CompCleanup cc_buf;
            vm_cleanup_push(vm, &cc_buf, (buf != sbuf) ? buf : NULL);
            uint32_t sid = intern_sym_n(vm, buf, tot);
            vm_cleanup_pop(vm, &cc_buf);
            if (buf != sbuf) free(buf);
            vstack[sp++] = make_sym(sid);
            DISPATCH();
        }
#if !defined(__GNUC__) && !defined(__clang__)
        }
    }
#endif
    #undef DISPATCH
    #undef CASE_OP
    #undef SYNC_ALL
    #undef LOAD_ALL
}

/* Runs vm_loop under its own trap. A return-val that arrives by longjmp for a catch-return of this level
   restarts the loop behind that catch-return; every other jump goes on to the next outer trap. */
static Val vm_run(VM *vm, size_t target_frame_top) {
    if (vm->c_depth >= S0_MAX_C_DEPTH) vm_errorf(vm, "Call nesting depth limit exceeded");
    vm->c_depth++;
    TrapFrame run_tf;
    vm_trap_push(vm, &run_tf);
    int jcode = setjmp(run_tf.env);
    if (jcode != 0) {
        if (jcode == JMP_RETURN && vm->catch_top > 0 &&
            vm->catches[vm->catch_top - 1].c_depth == run_tf.c_depth) {
            CatchEntry ce = vm->catches[--vm->catch_top];
            vm->frame_top = ce.frame_top;
            vm->sp = ce.sp;
            vm->root_top = ce.root_top;
            vm->c_depth = run_tf.c_depth;
            vm->vstack[vm->sp++] = vm->return_signal_val;
            vm->return_signal_val = VAL_NIL;
            vm->frames[vm->frame_top - 1].pc = ce.end_pc;
        } else {
            vm_trap_pop(vm, &run_tf);
            vm->c_depth = run_tf.c_depth - 1;
            vm->expand_lex_top = run_tf.expand_lex_top;
            if (vm->trap_head) {
                vm_cleanup_unwind(vm, vm->trap_head->cleanup_head);
                vm->compile_depth = vm->trap_head->compile_depth;
                vm->expand_depth = vm->trap_head->expand_depth;
                vm->rec_depth = vm->trap_head->rec_depth;
                longjmp(vm->trap_head->env, jcode);
            }
            if (jcode == JMP_RETURN) fprintf(stderr, "LispError: return-val outside catch-return\n");
            else fprintf(stderr, "LispError: %s\n", vm->err_msg);
            exit(1);
        }
    }
    Val rv = vm_loop(vm, target_frame_top);
    vm_trap_pop(vm, &run_tf);
    vm->c_depth--;
    return rv;
}

/* Calls a Lisp function from C. funcall/apply wrappers are unwrapped in a loop (a C call per wrapper
   let data-built chains such as (apply funcall (list funcall funcall ... f)) exhaust the C stack), and
   other builtins run under the S0_MAX_C_DEPTH nesting cap, which also bounds builtin-only recursion
   such as pfold -> apply -> pfold that never enters vm_run. */
static Val vm_call(VM *vm, Val fn, const Val *args, uint32_t argc) {
    size_t rsave = vm->root_top;
    size_t fn_root = SIZE_MAX;
    while (is_builtin(fn)) {
        BuiltinId bid = (BuiltinId)builtin_id(fn);
        if (bid == B_FUNCALL) {
            if (argc < 1) vm_errorf(vm, "funcall requires at least 1 argument");
            s0_walk_tick(vm);
            fn = args[0];
            args++;
            argc--;
            continue;
        }
        if (bid == B_APPLY) {
            if (argc < 2) vm_errorf(vm, "apply requires at least 2 arguments");
            s0_walk_tick(vm);
            Val nfn = args[0];
            Val tail = args[argc - 1];
            size_t tlen = 0;
            Val cur = tail;
            while (is_pair(cur)) { tlen++; cur = as_pair(cur)->cdr; }
            if (!is_nil(cur)) vm_errorf(vm, "apply last arg must be proper list");
            if (tlen > UINT32_MAX - (argc - 2u)) vm_errorf(vm, "apply argument list too long");
            size_t total = (size_t)(argc - 2u) + tlen;
            /* GC-managed ObjVec (rooted below) so a longjmp never leaks C heap memory */
            Val argvec = make_vec_raw(vm, total);
            ObjVec *ov = (ObjVec *)as_obj(argvec);
            for (uint32_t i = 0; i < argc - 2u; i++) ov->elems[i] = args[i + 1];
            cur = tail;
            for (size_t i = 0; i < tlen; i++, cur = as_pair(cur)->cdr) ov->elems[argc - 2u + i] = as_pair(cur)->car;
            /* args may point into vm->roots: it is fully consumed before root_push can move that array */
            if (fn_root == SIZE_MAX) {
                fn_root = vm->root_top;
                root_push(vm, nfn);
                root_push(vm, argvec);
            } else {
                vm->roots[fn_root] = nfn;
                vm->roots[fn_root + 1u] = argvec;
            }
            fn = nfn;
            args = total ? ov->elems : NULL;
            argc = (uint32_t)total;
            continue;
        }
        if (vm->c_depth >= S0_MAX_C_DEPTH) vm_errorf(vm, "Call nesting depth limit exceeded");
        vm->c_depth++;
        Val res = call_builtin(vm, bid, args, argc);
        vm->c_depth--;
        vm->root_top = rsave;
        return res;
    }
    if (!is_obj_kind(fn, OBJ_CLO)) {
        Val fs = format_sexp_val(vm, fn);
        vm_errorf(vm, "Not callable: %s", ((ObjStr *)as_obj(fs))->data);
    }
    ObjClo *clo = (ObjClo *)as_obj(fn);
    Proto *pr = clo->proto;
    if (!pr->has_rest) {
        if (argc != pr->arity) {
            vm_errorf(vm, "Function %s expects %u args, got %u",
                      pr->name ? pr->name : "<lambda>", pr->arity, argc);
        }
    } else if (argc < (uint32_t)pr->arity - 1u) {
        vm_errorf(vm, "Function %s expects at least %u args, got %u",
                  pr->name ? pr->name : "<lambda>", (uint32_t)pr->arity - 1u, argc);
    }
    if (vm->has_fuel) {
        if (vm->fuel_left == 0) vm_errorf(vm, "Sandbox fuel limit exceeded");
        vm->fuel_left--;
    }
    Val rest = pr->has_rest ? pack_rest_args(vm, pr, args, argc) : VAL_NIL;
    vstack_ensure(vm, (size_t)pr->arity + (size_t)pr->max_stack + 32u);
    frames_ensure(vm, 1);
    size_t fn_slot = vm->sp;
    vm->vstack[vm->sp++] = fn;
    uint32_t fixed = pr->arity - (pr->has_rest ? 1u : 0u);
    for (uint32_t i = 0; i < fixed; i++) vm->vstack[vm->sp++] = args[i];
    if (pr->has_rest) vm->vstack[vm->sp++] = rest;
    /* fn and its arguments now live on the (rooted) value stack */
    vm->root_top = rsave;
    size_t target = vm->frame_top + 1;
    Frame *nf = &vm->frames[vm->frame_top++];
    nf->clo = clo;
    nf->proto = pr;
    nf->pc = 0;
    nf->unwrap_ret = 0;
    nf->fp = fn_slot + 1;
    nf->fn_slot = fn_slot;
    return vm_run(vm, target);
}

/* =========================================================================
 * 13b. Wave-T9C traits, impls & constrained generic headers
 * ========================================================================= */

static Val vm_run_source(VM *vm, const char *src, size_t len, Val *out_forms);

/* Tail-walk a list checking that it is nil-terminated (a dotted trait or impl body is malformed source). */
static bool s0_proper_list_p(Val xs) {
    while (is_pair(xs)) xs = as_pair(xs)->cdr;
    return is_nil(xs);
}

/* Append one name component of a lowered impl function name: lowercased, with every byte outside [a-z0-9_]
   folded to `_`, exactly as the Wave-T9C `__xat_impl_<trait>_<type>_<method>` contract spells it. */
static size_t s0_impl_name_part(char *buf, size_t pos, const char *name, size_t len) {
    for (size_t i = 0; i < len; i++) {
        unsigned char ch = (unsigned char)name[i];
        char out;
        if (ch >= 'A' && ch <= 'Z') out = (char)(ch - 'A' + 'a');
        else if ((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || ch == '_') out = (char)ch;
        else out = '_';
        buf[pos++] = out;
    }
    return pos;
}

/* Intern the lowered global name `__xat_impl_<trait>_<type>_<method>` for one impl method. */
static uint32_t s0_impl_fn_sym(VM *vm, uint32_t trait_sym, uint32_t type_sym, uint32_t method_sym) {
    const SymEntry *tr = &vm->syms[trait_sym];
    const SymEntry *ty = &vm->syms[type_sym];
    const SymEntry *me = &vm->syms[method_sym];
    static const char pfx[] = "__xat_impl_";
    size_t need = (sizeof(pfx) - 1u) + tr->len + 1u + ty->len + 1u + me->len;
    char buf[512];
    if (need >= sizeof(buf)) vm_errorf(vm, "impl method name too long for %s", me->name);
    size_t pos = sizeof(pfx) - 1u;
    memcpy(buf, pfx, pos);
    pos = s0_impl_name_part(buf, pos, tr->name, tr->len);
    buf[pos++] = '_';
    pos = s0_impl_name_part(buf, pos, ty->name, ty->len);
    buf[pos++] = '_';
    pos = s0_impl_name_part(buf, pos, me->name, me->len);
    return intern_sym_n(vm, buf, pos);
}

/* True for a `def`-family head symbol, the shape an impl method and a Wave-T11 trait default method share. */
static bool s0_def_head_sym_p(const SpecialSyms *ss, Val h) {
    if (!is_sym(h) || is_nil(h)) return false;
    uint32_t id = sym_id(h);
    return id == ss->sym_def || id == ss->sym_defun ||
           id == ss->sym_def_local || id == ss->sym_defun_local;
}

/* True for the two definition heads a `(trait ...)` body may use for a Wave-T11 default method. A trait
   method is always a member of the trait, so the private `def-` and `defun-local` heads are not among them:
   this mirrors `xa-tr-trait-def-head-p` in src/xa_comp_traits.aln, so a trait entry Stage-0 reads as a
   default method is exactly one the compiler also reads as one. */
static bool s0_trait_def_head_sym_p(const SpecialSyms *ss, Val h) {
    if (!is_sym(h) || is_nil(h)) return false;
    uint32_t id = sym_id(h);
    return id == ss->sym_def || id == ss->sym_defun;
}

/* Check one trait method effect symbol against capabilities, `!pure`, and the trait's declared effect parameters. */
static void s0_check_one_trait_eff(VM *vm, Val ef, const char *mname, const char *tname,
                                   const uint32_t *eparams, size_t neparams) {
    uint32_t eid = sym_id(ef);
    const SymEntry *ese = &vm->syms[eid];
    if (ese->len >= 2 && ese->name[0] == '!') {
        const char *suf = ese->name + 1;
        size_t suf_len = ese->len - 1;
        if ((suf_len == 4 && memcmp(suf, "pure", 4) == 0) || s0_is_cap_name(suf, suf_len)) return;
        for (size_t i = 0; i < neparams; i++) {
            if (eparams[i] == eid) return;
        }
    }
    vm_errorf(vm, "Trait error: undeclared effect variable %s in method %s of trait %s",
              ese->name, mname, tname);
}

/* Validate a trait method's effect clause (`!e`, `!cap`, `!pure`, or a list of them) against `eparams`. */
static void s0_validate_trait_method_effs(VM *vm, Val eff_clause, const char *mname, const char *tname,
                                          const uint32_t *eparams, size_t neparams) {
    if (is_sym(eff_clause)) { s0_check_one_trait_eff(vm, eff_clause, mname, tname, eparams, neparams); return; }
    for (Val cur = eff_clause; is_pair(cur); cur = as_pair(cur)->cdr) {
        s0_check_one_trait_eff(vm, as_pair(cur)->car, mname, tname, eparams, neparams);
    }
}

/* Validate one Wave-T11 `(def lt ((x a) ...) -> R [!eff] body ...)` default method inside a `(trait ...)` body: the
   trait itself declares no value in Stage-0, so only the definition header, parameter list, and effects are checked. */
static void s0_validate_trait_default(VM *vm, Val m, const char *tname, const uint32_t *eparams, size_t neparams) {
    SpecialSyms *ss = &vm->sp_syms;
    Val mrest = as_pair(m)->cdr;
    if (!is_pair(mrest) || !is_pair(as_pair(mrest)->cdr)) {
        vm_errorf(vm, "Malformed trait default method: expects (def name (params) body...)");
    }
    Val mhdr = as_pair(mrest)->car;
    Val mname = is_pair(mhdr) ? as_pair(mhdr)->car : mhdr;
    if (!is_sym(mname) || is_nil(mname) || sym_id(mname) == ss->t) {
        vm_errorf(vm, "Malformed trait default method name");
    }
    if (is_pair(mhdr)) s0_validate_tparams(vm, as_pair(mhdr)->cdr, "trait default method", true);
    Val params_cell = as_pair(mrest)->cdr;
    if (!s0_proper_list_p(as_pair(params_cell)->car)) {
        vm_errorf(vm, "Malformed trait default method parameter list in %s", vm->syms[sym_id(mname)].name);
    }
    Val dtail = as_pair(params_cell)->cdr;
    if (is_pair(dtail) && is_sym(as_pair(dtail)->car) && sym_id(as_pair(dtail)->car) == ss->sym_arrow &&
        is_pair(as_pair(dtail)->cdr)) {
        Val after_ret = as_pair(as_pair(dtail)->cdr)->cdr;
        if (is_pair(after_ret) && is_pair(as_pair(after_ret)->cdr) && s0_is_eff_clause(vm, as_pair(after_ret)->car)) {
            s0_validate_trait_method_effs(vm, as_pair(after_ret)->car, vm->syms[sym_id(mname)].name,
                                          tname, eparams, neparams);
        }
    }
}

/* True for the Wave-T15 `:type` keyword heading an associated type entry of a trait or impl body. */
static bool s0_type_kw_sym_p(VM *vm, Val x) {
    if (!is_sym(x) || is_nil(x)) return false;
    const SymEntry *se = &vm->syms[sym_id(x)];
    return se->len == 5 && memcmp(se->name, ":type", 5) == 0;
}

/* True for a plain declared-name symbol: non-nil, not `t`, not a keyword, not space-led. */
static bool s0_plain_name_sym_p(VM *vm, Val x) {
    if (!is_sym(x) || is_nil(x) || sym_id(x) == vm->sp_syms.t) return false;
    const SymEntry *se = &vm->syms[sym_id(x)];
    return se->len > 0 && se->name[0] != ':' && se->name[0] != ' ';
}

/* Validate one supertrait specification entry: a bare name or an applied `(Super a ...)` header of any arity. */
static void s0_validate_super_entry(VM *vm, Val sp) {
    Val sn = is_pair(sp) ? as_pair(sp)->car : sp;
    if (!s0_plain_name_sym_p(vm, sn)) vm_errorf(vm, "Malformed trait supertrait specification");
    if (is_pair(sp)) {
        if (!s0_proper_list_p(sp)) vm_errorf(vm, "Malformed trait supertrait specification");
        s0_reject_kw_tparams(vm, as_pair(sp)->cdr, "trait supertrait");
        s0_validate_tparams(vm, as_pair(sp)->cdr, "trait supertrait", true);
    }
}

/* Validate a Wave-T15 trait entry `(:type Name Bound ...)`: a plain name and plain bound names. Associated types
   declare no value, so Stage-0 only checks the shape. */
static void s0_validate_assoc_decl(VM *vm, Val m) {
    if (!s0_proper_list_p(m) || !is_pair(as_pair(m)->cdr) || !s0_plain_name_sym_p(vm, as_pair(as_pair(m)->cdr)->car)) {
        vm_errorf(vm, "Malformed associated type declaration: expects (:type Name Bound ...)");
    }
    for (Val b = as_pair(as_pair(m)->cdr)->cdr; is_pair(b); b = as_pair(b)->cdr) {
        if (!s0_plain_name_sym_p(vm, as_pair(b)->car)) {
            vm_errorf(vm, "Malformed associated type bound in (:type ...)");
        }
    }
}

/* Validate a Wave-T15 impl entry `(:type Name T)`: a plain name and exactly one type. */
static void s0_validate_assoc_bind(VM *vm, Val m) {
    if (!s0_proper_list_p(m) || !is_pair(as_pair(m)->cdr) || !s0_plain_name_sym_p(vm, as_pair(as_pair(m)->cdr)->car) ||
        !is_pair(as_pair(as_pair(m)->cdr)->cdr) || !is_nil(as_pair(as_pair(as_pair(m)->cdr)->cdr)->cdr) ||
        is_nil(as_pair(as_pair(as_pair(m)->cdr)->cdr)->car)) {
        vm_errorf(vm, "Malformed associated type binding: expects (:type Name T)");
    }
}

/* Index of `sym` among the first `n` trait parameters, or -1. */
static int s0_tp_index(const uint32_t *tps, uint8_t n, Val ty) {
    if (!is_sym(ty) || is_nil(ty)) return -1;
    for (uint8_t i = 0; i < n; i++) {
        if (tps[i] == sym_id(ty)) return (int)i;
    }
    return -1;
}

/* Record the parameter positions of one method signature `(m ((x a) (y b)) -> R ...)` against the trait's
   parameters (a default method `(def m ((x a)) ...)` is read through its definition header). */
static void s0_record_trait_method(VM *vm, S0Trait *tr, Val m) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(m) || !is_pair(as_pair(m)->cdr)) return;
    Val nm = as_pair(m)->car;
    Val plist = as_pair(as_pair(m)->cdr)->car;
    if (s0_trait_def_head_sym_p(ss, nm)) {
        Val mrest = as_pair(m)->cdr;
        if (!is_pair(as_pair(mrest)->cdr)) return;
        nm = as_pair(mrest)->car;
        nm = is_pair(nm) ? as_pair(nm)->car : nm;
        plist = as_pair(as_pair(mrest)->cdr)->car;
    }
    if (!is_sym(nm) || is_nil(nm)) return;
    tr->methods = xrealloc(tr->methods, (tr->nmethods + 1u) * sizeof(S0TraitMethod));
    S0TraitMethod *tm = &tr->methods[tr->nmethods++];
    memset(tm, 0, sizeof(*tm));
    tm->method_sym = sym_id(nm);
    uint8_t k = 0;
    for (Val p = plist; is_pair(p) && k < 64; p = as_pair(p)->cdr, k++) {
        Val e = as_pair(p)->car;
        Val ty = (is_pair(e) && is_pair(as_pair(e)->cdr)) ? as_pair(as_pair(e)->cdr)->car : VAL_NIL;
        tm->pos_tp[k] = (int8_t)s0_tp_index(tr->tps, tr->ntps, ty);
    }
    tm->nparams = k;
}

/* Record a validated trait declaration (Wave-T15 forwarder synthesis); a header with more than S0_MAX_TUPLE
   parameters is not recorded, so its impls get no forwarder. */
static void s0_record_trait(VM *vm, Val args) {
    Val hdr = as_pair(args)->car;
    if (!is_pair(hdr) || !is_sym(as_pair(hdr)->car)) return;
    S0Trait tr;
    memset(&tr, 0, sizeof(tr));
    tr.trait_sym = sym_id(as_pair(hdr)->car);
    for (Val p = as_pair(hdr)->cdr; is_pair(p); p = as_pair(p)->cdr) {
        Val tp = as_pair(p)->car;
        if (!is_sym(tp)) return;
        if (s0_is_eff_tok_sym(vm, tp)) continue;
        if (tr.ntps >= S0_MAX_TUPLE) return;
        tr.tps[tr.ntps++] = sym_id(tp);
    }
    for (Val ms = as_pair(args)->cdr; is_pair(ms); ms = as_pair(ms)->cdr) {
        Val m = as_pair(ms)->car;
        if (is_sym(m) && !is_nil(m) && sym_id(m) == vm->sp_syms.sym_super_kw) {
            if (is_pair(as_pair(ms)->cdr)) ms = as_pair(ms)->cdr;
            continue;
        }
        if (is_pair(m) && !s0_type_kw_sym_p(vm, as_pair(m)->car)) s0_record_trait_method(vm, &tr, m);
    }
    if (vm->ntraits == vm->trait_cap) {
        vm->trait_cap = vm->trait_cap ? vm->trait_cap * 2u : 8u;
        vm->traits = xrealloc(vm->traits, vm->trait_cap * sizeof(S0Trait));
    }
    vm->traits[vm->ntraits++] = tr;
}

/* The recorded declaration of a trait, or NULL. */
static S0Trait *s0_find_trait(VM *vm, uint32_t trait_sym) {
    for (size_t i = vm->ntraits; i > 0; i--) {
        if (vm->traits[i - 1].trait_sym == trait_sym) return &vm->traits[i - 1];
    }
    return NULL;
}

/* Validate `(trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64) (def lt ((x a) (y a)) -> bool ...) ...)`.
   A trait declares no value in Stage-0: the VM only checks the header, the supertrait specifications and the
   method signatures (plus any Wave-T11 default method's own header) so a compiler module that declares a trait
   stays cold-bootstrappable (impls supply the code, and `(def (f (a Ord)) ...)` headers carry the constraint). */
static void s0_validate_trait_decl(VM *vm, Val args) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(args)) vm_errorf(vm, "Malformed trait declaration: expects a trait header");
    Val hdr = as_pair(args)->car;
    uint32_t eparams[64];
    size_t neparams = 0;
    const char *tdisp = "";
    if (is_pair(hdr)) {
        Val tn = as_pair(hdr)->car;
        if (!is_sym(tn) || is_nil(tn) || sym_id(tn) == ss->t) vm_errorf(vm, "Malformed trait header");
        tdisp = vm->syms[sym_id(tn)].name;
        s0_reject_kw_tparams(vm, as_pair(hdr)->cdr, "trait");
        s0_validate_tparams(vm, as_pair(hdr)->cdr, "trait", true);
        for (Val p = as_pair(hdr)->cdr; is_pair(p); p = as_pair(p)->cdr) {
            Val ep = as_pair(p)->car;
            if (is_sym(ep) && !is_nil(ep) && vm->syms[sym_id(ep)].len >= 2 &&
                vm->syms[sym_id(ep)].name[0] == '!' && neparams < 64) {
                eparams[neparams++] = sym_id(ep);
            }
        }
    } else if (!is_sym(hdr) || is_nil(hdr) || sym_id(hdr) == ss->t) {
        vm_errorf(vm, "Malformed trait header");
    } else {
        tdisp = vm->syms[sym_id(hdr)].name;
    }
    Val ms = as_pair(args)->cdr;
    while (is_pair(ms)) {
        Val m = as_pair(ms)->car;
        if (is_sym(m) && !is_nil(m) && sym_id(m) == ss->sym_super_kw) {
            /* `:super <spec>`: a bare supertrait name, an applied `(Eq a)` header, or (Wave-T11/T15) a list of
               applied headers `((Convert a b) (Convert b a))`, each of any arity. */
            Val rest = as_pair(ms)->cdr;
            if (!is_pair(rest)) vm_errorf(vm, "Malformed trait supertrait specification");
            Val sp = as_pair(rest)->car;
            if (is_pair(sp) && is_pair(as_pair(sp)->car)) {
                if (!s0_proper_list_p(sp)) vm_errorf(vm, "Malformed trait supertrait specification");
                for (Val e = sp; is_pair(e); e = as_pair(e)->cdr) s0_validate_super_entry(vm, as_pair(e)->car);
            } else {
                s0_validate_super_entry(vm, sp);
            }
            ms = as_pair(rest)->cdr;
            continue;
        }
        if (is_pair(m) && s0_type_kw_sym_p(vm, as_pair(m)->car)) {
            s0_validate_assoc_decl(vm, m);
            ms = as_pair(ms)->cdr;
            continue;
        }
        if (!is_pair(m) || !s0_proper_list_p(m)) vm_errorf(vm, "Malformed trait method signature");
        if (s0_trait_def_head_sym_p(ss, as_pair(m)->car)) {
            s0_validate_trait_default(vm, m, tdisp, eparams, neparams);
            ms = as_pair(ms)->cdr;
            continue;
        }
        if (s0_def_head_sym_p(ss, as_pair(m)->car)) {
            vm_errorf(vm, "Trait error: a trait method may not be declared private; write (def ...)");
        }
        Val mh = as_pair(m)->car;
        Val mname = is_pair(mh) ? as_pair(mh)->car : mh;
        if (!is_sym(mname) || is_nil(mname) || sym_id(mname) == ss->t) vm_errorf(vm, "Malformed trait method name");
        if (is_pair(mh)) s0_validate_tparams(vm, as_pair(mh)->cdr, "trait method", true);
        Val mrest = as_pair(m)->cdr;
        if (!is_pair(mrest) || !s0_proper_list_p(as_pair(mrest)->car)) {
            vm_errorf(vm, "Malformed trait method parameter list in %s", vm->syms[sym_id(mname)].name);
        }
        Val mtail = as_pair(mrest)->cdr;
        if (is_pair(mtail) && is_sym(as_pair(mtail)->car) && sym_id(as_pair(mtail)->car) == ss->sym_arrow &&
            is_pair(as_pair(mtail)->cdr)) {
            Val after_ret = as_pair(as_pair(mtail)->cdr)->cdr;
            if (is_pair(after_ret) && s0_is_eff_clause(vm, as_pair(after_ret)->car)) {
                s0_validate_trait_method_effs(vm, as_pair(after_ret)->car, vm->syms[sym_id(mname)].name,
                                              tdisp, eparams, neparams);
            }
        }
        ms = as_pair(ms)->cdr;
    }
    if (!is_nil(ms)) vm_errorf(vm, "Malformed trait declaration");
    s0_record_trait(vm, args);
}

/* Count the parameters of an impl method, returning -1 for a `&rest` tail or a malformed entry: a dispatching
   forwarder is only synthesized for fixed-arity methods. */
static int s0_impl_param_count(VM *vm, Val plist) {
    SpecialSyms *ss = &vm->sp_syms;
    int n = 0;
    Val p = plist;
    while (is_pair(p)) {
        Val e = as_pair(p)->car;
        Val nm = is_pair(e) ? as_pair(e)->car : e;
        if (!is_sym(nm) || is_nil(nm)) return -1;
        if (sym_id(nm) == ss->sym_rest) return -1;
        if (n >= 64) return -1;
        n++;
        p = as_pair(p)->cdr;
    }
    return is_nil(p) ? n : -1;
}

/* Map an impl type name to the Stage-0 expression testing an argument for it, or NULL when the VM has no runtime
   test for that type (such an impl is reachable only through its lowered `__xat_impl_*` name). */
static const char *s0_impl_type_test(const char *ty, size_t len) {
    #define S0_TY_IS(lit) (len == (sizeof(lit) - 1u) && memcmp(ty, (lit), len) == 0)
    if (S0_TY_IS("i64") || S0_TY_IS("int") || S0_TY_IS("bigint")) {
        return "(and (numberp __xat_a0) (null (f64p __xat_a0)))";
    }
    if (S0_TY_IS("num") || S0_TY_IS("number")) return "(or (numberp __xat_a0) (f64p __xat_a0))";
    if (S0_TY_IS("f64") || S0_TY_IS("float")) return "(f64p __xat_a0)";
    if (S0_TY_IS("str") || S0_TY_IS("string")) return "(stringp __xat_a0)";
    if (S0_TY_IS("sym") || S0_TY_IS("symbol")) return "(and (symbolp __xat_a0) (not (null __xat_a0)))";
    if (S0_TY_IS("pair") || S0_TY_IS("list") || S0_TY_IS("cons")) return "(pairp __xat_a0)";
    if (S0_TY_IS("vec") || S0_TY_IS("vector")) return "(vecp __xat_a0)";
    if (S0_TY_IS("i64-vec")) return "(i64-vecp __xat_a0)";
    if (S0_TY_IS("map")) return "(mapp __xat_a0)";
    if (S0_TY_IS("fn") || S0_TY_IS("function")) return "(functionp __xat_a0)";
    if (S0_TY_IS("nil")) return "(null __xat_a0)";
    if (S0_TY_IS("any")) return "t";
    #undef S0_TY_IS
    return NULL;
}

/* True when a symbol can be written literally in synthesized Stage-0 source (no `|...|` quoting needed). */
static bool s0_impl_plain_name_p(const SymEntry *se) {
    if (se->len == 0 || se->len > 96) return false;
    for (size_t i = 0; i < se->len; i++) {
        unsigned char c = (unsigned char)se->name[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) continue;
        if (c == '-' || c == '_' || c == '+' || c == '*' || c == '/' || c == '<' || c == '>' ||
            c == '=' || c == '?' || c == '!') continue;
        return false;
    }
    return !(se->name[0] >= '0' && se->name[0] <= '9');
}

/* (Re)synthesize the bare method name as a forwarder dispatching on the runtime type of its first argument to the
   lowered `__xat_impl_*` function of every impl registered for that method, so trait calls resolve in Stage-0 as
   they do after the compiler's own lowering. Nothing is emitted when the name is already bound to something this
   VM did not synthesize (a builtin or a user def keeps its meaning), when the impls disagree on arity, or when no
   impl type has a runtime test. */
static void s0_impl_emit_dispatcher(VM *vm, uint32_t method_sym) {
    const SymEntry *mse = &vm->syms[method_sym];
    if (!s0_impl_plain_name_p(mse)) return;
    bool owned = false;
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym == method_sym && vm->impls[i].dispatched) owned = true;
    }
    if (!owned && vm->globals[method_sym] != VAL_UNDEF) return;
    uint16_t arity = 0;
    bool have_arity = false;
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym != method_sym) continue;
        if (!have_arity) { arity = vm->impls[i].nparams; have_arity = true; }
        else if (vm->impls[i].nparams != arity) return;
    }
    if (!have_arity || arity == 0) return;
    char src[8192];
    size_t pos = 0;
    int w = snprintf(src, sizeof(src), "(def %s (", mse->name);
    if (w < 0 || (size_t)w >= sizeof(src)) return;
    pos = (size_t)w;
    for (uint16_t a = 0; a < arity; a++) {
        w = snprintf(src + pos, sizeof(src) - pos, "%s__xat_a%u", a ? " " : "", (unsigned)a);
        if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
        pos += (size_t)w;
    }
    w = snprintf(src + pos, sizeof(src) - pos, ") (cond");
    if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
    pos += (size_t)w;
    unsigned arms = 0;
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym != method_sym) continue;
        const SymEntry *tse = &vm->syms[vm->impls[i].type_sym];
        const char *test = s0_impl_type_test(tse->name, tse->len);
        if (!test) continue;
        w = snprintf(src + pos, sizeof(src) - pos, " (%s (%s", test, vm->syms[vm->impls[i].fn_sym].name);
        if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
        pos += (size_t)w;
        for (uint16_t a = 0; a < arity; a++) {
            w = snprintf(src + pos, sizeof(src) - pos, " __xat_a%u", (unsigned)a);
            if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
            pos += (size_t)w;
        }
        w = snprintf(src + pos, sizeof(src) - pos, "))");
        if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
        pos += (size_t)w;
        arms++;
    }
    if (arms == 0) return;
    w = snprintf(src + pos, sizeof(src) - pos, " (t (error \"No trait impl of %s for this argument type\"))))\n",
                 mse->name);
    if (w < 0 || (size_t)w >= sizeof(src) - pos) return;
    pos += (size_t)w;
    vm_run_source(vm, src, pos, NULL);
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym == method_sym) vm->impls[i].dispatched = 1;
    }
}

/* Record one lowered impl method for later dispatcher synthesis. */
static void s0_impl_record(VM *vm, uint32_t trait_sym, uint32_t type_sym, uint32_t method_sym,
                           uint32_t fn_sym, int nparams, const uint32_t *tys, uint8_t ntys) {
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].fn_sym == fn_sym) { vm->impls[i].nparams = (uint16_t)(nparams < 0 ? 0 : nparams); return; }
    }
    if (vm->nimpls == vm->impl_cap) {
        vm->impl_cap = vm->impl_cap ? vm->impl_cap * 2u : 8u;
        vm->impls = xrealloc(vm->impls, vm->impl_cap * sizeof(S0Impl));
    }
    vm->impls[vm->nimpls].trait_sym = trait_sym;
    vm->impls[vm->nimpls].type_sym = type_sym;
    vm->impls[vm->nimpls].method_sym = method_sym;
    vm->impls[vm->nimpls].fn_sym = fn_sym;
    vm->impls[vm->nimpls].nparams = (uint16_t)(nparams < 0 ? 0 : nparams);
    vm->impls[vm->nimpls].dispatched = 0;
    vm->impls[vm->nimpls].ntys = ntys;
    memcpy(vm->impls[vm->nimpls].tys, tys, (size_t)ntys * sizeof(uint32_t));
    vm->nimpls++;
}

/* Wave-T15: append one injectively encoded component of a multi-parameter impl helper name: the bytes
   lowercased, `[a-z0-9]` kept, every other byte written `_` plus two lowercase hex digits, the whole escaped text
   prefixed by its decimal length and `x` (`m-fast` is `8xm_2dfast`, `m_fast` is `8xm_5ffast`). Returns the new
   position, or 0 when `cap` would overflow. */
static size_t s0_impl_enc_part(char *buf, size_t pos, size_t cap, const char *name, size_t len) {
    char esc[400];
    size_t e = 0;
    static const char hex[] = "0123456789abcdef";
    for (size_t i = 0; i < len; i++) {
        unsigned char ch = (unsigned char)name[i];
        if (ch >= 'A' && ch <= 'Z') ch = (unsigned char)(ch - 'A' + 'a');
        if (e + 3 >= sizeof(esc)) return 0;
        if ((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9')) {
            esc[e++] = (char)ch;
        } else {
            esc[e++] = '_';
            esc[e++] = hex[ch >> 4];
            esc[e++] = hex[ch & 15];
        }
    }
    int w = snprintf(buf + pos, cap - pos, "%zux", e);
    if (w < 0 || (size_t)w + e >= cap - pos) return 0;
    pos += (size_t)w;
    memcpy(buf + pos, esc, e);
    return pos + e;
}

/* Wave-T15: intern the helper name of one method of a multi-parameter impl,
   `__xat_impl_<trait>__<t1>__<t2>...__<method>` with every component encoded by `s0_impl_enc_part`, and the
   tuple key symbol (the encoded types alone) that identifies the impl's owner. */
static uint32_t s0_impl_fn_sym_n(VM *vm, uint32_t trait_sym, const uint32_t *tys, uint8_t n, uint32_t method_sym,
                                 uint32_t *tuple_key) {
    char buf[1024];
    size_t pos = 11u;
    memcpy(buf, "__xat_impl_", pos);
    pos = s0_impl_enc_part(buf, pos, sizeof(buf), vm->syms[trait_sym].name, vm->syms[trait_sym].len);
    size_t kstart = 0;
    for (uint8_t i = 0; i < n && pos; i++) {
        if (pos + 2 >= sizeof(buf)) { pos = 0; break; }
        buf[pos++] = '_';
        buf[pos++] = '_';
        if (i == 0) kstart = pos;
        pos = s0_impl_enc_part(buf, pos, sizeof(buf), vm->syms[tys[i]].name, vm->syms[tys[i]].len);
    }
    size_t kend = pos;
    if (pos && pos + 2 < sizeof(buf)) {
        buf[pos++] = '_';
        buf[pos++] = '_';
        pos = s0_impl_enc_part(buf, pos, sizeof(buf), vm->syms[method_sym].name, vm->syms[method_sym].len);
    } else {
        pos = 0;
    }
    if (pos == 0) vm_errorf(vm, "impl method name too long for %s", vm->syms[method_sym].name);
    *tuple_key = intern_sym_n(vm, buf + kstart, kend - kstart);
    return intern_sym_n(vm, buf, pos);
}

/* Fails before a helper is installed when its name is already owned by a different `(trait, tuple, method)`, so
   two methods of one impl (or two impls) can never overwrite each other's lowered function. */
static void s0_impl_chk_owner(VM *vm, uint32_t fn_sym, uint32_t trait_sym, uint32_t type_sym, uint32_t method_sym) {
    for (size_t i = 0; i < vm->nimpls; i++) {
        const S0Impl *im = &vm->impls[i];
        if (im->fn_sym == fn_sym &&
            (im->trait_sym != trait_sym || im->type_sym != type_sym || im->method_sym != method_sym)) {
            vm_errorf(vm, "Impl error: Stage-0 helper %s is already owned by another impl method",
                      vm->syms[fn_sym].name);
        }
    }
}

/* True when `(impl X Y ...)` is parameterized (the Wave-T15 shared rule): `Y` is a proper list headed by a symbol
   that is none of `def`, `defun`, `def-`, `defun-local` and not a keyword, so `(impl (T i64) (def- m ...))` is a
   concrete impl. */
static bool s0_pimpl_form_p(VM *vm, Val args) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(args) || !is_pair(as_pair(args)->car) || !is_pair(as_pair(args)->cdr)) return false;
    Val y = as_pair(as_pair(args)->cdr)->car;
    if (!is_pair(y) || !s0_proper_list_p(y)) return false;
    Val h = as_pair(y)->car;
    if (!is_sym(h) || is_nil(h) || s0_kw_sym_p(vm, h)) return false;
    return !s0_def_head_sym_p(ss, h);
}

/* Wave-T15: runtime test expression of one impl target position for argument `k`, written into `out` (the
   `s0_impl_type_test` template with its `__xat_a0` argument renamed), or false when the type has no test. */
static bool s0_impl_pos_test(const SymEntry *tse, unsigned k, char *out, size_t cap) {
    const char *t = s0_impl_type_test(tse->name, tse->len);
    if (!t) return false;
    size_t o = 0;
    for (const char *c = t; *c; ) {
        if (strncmp(c, "__xat_a0", 8) == 0) {
            int w = snprintf(out + o, cap - o, "__xat_a%u", k);
            if (w < 0 || (size_t)w >= cap - o) return false;
            o += (size_t)w;
            c += 8;
        } else {
            if (o + 1 >= cap) return false;
            out[o++] = *c++;
        }
    }
    out[o] = '\0';
    return true;
}

/* True when the runtime tests of two types are known to be disjoint: both have one, they differ, neither is the
   catch-all `t`, and neither is the `num` test beside an integer or float test (which it covers). */
static bool s0_tests_disjoint(const SymEntry *a, const SymEntry *b) {
    const char *ta = s0_impl_type_test(a->name, a->len);
    const char *tb = s0_impl_type_test(b->name, b->len);
    if (!ta || !tb || strcmp(ta, tb) == 0 || strcmp(ta, "t") == 0 || strcmp(tb, "t") == 0) return false;
    bool na = strstr(ta, "(or (numberp") != NULL;
    bool nb = strstr(tb, "(or (numberp") != NULL;
    bool numa = strstr(ta, "numberp") != NULL || strstr(ta, "f64p") != NULL;
    bool numb = strstr(tb, "numberp") != NULL || strstr(tb, "f64p") != NULL;
    return !((na && numb) || (nb && numa));
}

/* Unbind a forwarder this VM synthesized for `method_sym` (Wave-T15 incremental withdrawal). */
static void s0_impl_withdraw(VM *vm, uint32_t method_sym) {
    bool owned = false;
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym == method_sym && vm->impls[i].dispatched) {
            owned = true;
            vm->impls[i].dispatched = 0;
        }
    }
    if (owned) vm->globals[method_sym] = VAL_UNDEF;
}

/* Wave-T15: (re)synthesize the forwarder of a method of a multi-parameter trait, dispatching on every argument
   position whose declared type is a trait parameter. No forwarder exists when a trait parameter is return-only
   for the method, when the trait was not recorded, or when two impls' tests are not disjoint on some dispatched
   position (an earlier forwarder is then withdrawn): calls go through the lowered `__xat_impl_*` names. */
static void s0_impl_emit_dispatcher_n(VM *vm, uint32_t trait_sym, uint32_t method_sym) {
    const SymEntry *mse = &vm->syms[method_sym];
    S0Trait *tr = s0_find_trait(vm, trait_sym);
    S0TraitMethod *tm = NULL;
    for (size_t i = 0; tr && i < tr->nmethods; i++) {
        if (tr->methods[i].method_sym == method_sym) tm = &tr->methods[i];
    }
    bool seen[S0_MAX_TUPLE] = { false };
    for (uint8_t k = 0; tm && k < tm->nparams; k++) {
        if (tm->pos_tp[k] >= 0) seen[tm->pos_tp[k]] = true;
    }
    bool ok = tm != NULL && s0_impl_plain_name_p(mse);
    for (uint8_t i = 0; ok && i < tr->ntps; i++) ok = seen[i];
    bool owned = false;
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym == method_sym && vm->impls[i].dispatched) owned = true;
    }
    if (ok && !owned && vm->globals[method_sym] != VAL_UNDEF) return;
    /* Every pair of impls of this method must be told apart on some dispatched position. */
    for (size_t i = 0; ok && i < vm->nimpls; i++) {
        const S0Impl *a = &vm->impls[i];
        if (a->method_sym != method_sym || a->trait_sym != trait_sym) continue;
        for (size_t j = i + 1; ok && j < vm->nimpls; j++) {
            const S0Impl *b = &vm->impls[j];
            if (b->method_sym != method_sym || b->trait_sym != trait_sym) continue;
            bool dis = false;
            for (uint8_t k = 0; !dis && k < tm->nparams; k++) {
                int p = tm->pos_tp[k];
                if (p >= 0 && p < a->ntys && p < b->ntys) dis = s0_tests_disjoint(&vm->syms[a->tys[p]], &vm->syms[b->tys[p]]);
            }
            ok = dis;
        }
    }
    if (!ok) { s0_impl_withdraw(vm, method_sym); return; }
    char src[16384];
    size_t pos = 0;
    int w = snprintf(src, sizeof(src), "(def %s (", mse->name);
    if (w < 0 || (size_t)w >= sizeof(src)) { s0_impl_withdraw(vm, method_sym); return; }
    pos = (size_t)w;
    for (uint8_t a = 0; a < tm->nparams; a++) {
        w = snprintf(src + pos, sizeof(src) - pos, "%s__xat_a%u", a ? " " : "", (unsigned)a);
        if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
        pos += (size_t)w;
    }
    w = snprintf(src + pos, sizeof(src) - pos, ") (cond");
    if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
    pos += (size_t)w;
    unsigned arms = 0;
    for (size_t i = 0; i < vm->nimpls; i++) {
        const S0Impl *im = &vm->impls[i];
        if (im->method_sym != method_sym || im->trait_sym != trait_sym) continue;
        w = snprintf(src + pos, sizeof(src) - pos, " ((and");
        if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
        pos += (size_t)w;
        bool tested = true;
        for (uint8_t k = 0; k < tm->nparams && tested; k++) {
            int p = tm->pos_tp[k];
            if (p < 0 || p >= im->ntys) continue;
            char tbuf[256];
            tested = s0_impl_pos_test(&vm->syms[im->tys[p]], k, tbuf, sizeof(tbuf));
            if (!tested) break;
            w = snprintf(src + pos, sizeof(src) - pos, " %s", tbuf);
            if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
            pos += (size_t)w;
        }
        if (!tested) { s0_impl_withdraw(vm, method_sym); return; }
        w = snprintf(src + pos, sizeof(src) - pos, ") (%s", vm->syms[im->fn_sym].name);
        if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
        pos += (size_t)w;
        for (uint8_t a = 0; a < tm->nparams; a++) {
            w = snprintf(src + pos, sizeof(src) - pos, " __xat_a%u", (unsigned)a);
            if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
            pos += (size_t)w;
        }
        w = snprintf(src + pos, sizeof(src) - pos, "))");
        if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
        pos += (size_t)w;
        arms++;
    }
    if (arms == 0) return;
    w = snprintf(src + pos, sizeof(src) - pos, " (t (error \"No trait impl of %s for these argument types\"))))\n",
                 mse->name);
    if (w < 0 || (size_t)w >= sizeof(src) - pos) { s0_impl_withdraw(vm, method_sym); return; }
    pos += (size_t)w;
    vm_run_source(vm, src, pos, NULL);
    for (size_t i = 0; i < vm->nimpls; i++) {
        if (vm->impls[i].method_sym == method_sym) vm->impls[i].dispatched = 1;
    }
}

/* Evaluate `(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 ...) ...)`, the Wave-T11 parameterized
   `(impl ((a Ord)) (Ord (list a)) (def cmp ...) ...)` and the Wave-T15 multi-parameter forms
   `(impl (Convert i64 str) ...)` / `(impl (a) (Convert (pair a b) str) ...)`: every method becomes a global
   lowered helper (the Wave-T9C `__xat_impl_<trait>_<type>_<method>` contract for one target position, the
   injective `s0_impl_fn_sym_n` encoding for several), `(:type Name T)` entries are validated and skipped, and the
   bare method name gets a type-dispatching forwarder when the VM can test the impl types at runtime. */
static void s0_eval_impl_decl(VM *vm, Val args) {
    SpecialSyms *ss = &vm->sp_syms;
    if (!is_pair(args) || !s0_proper_list_p(args)) {
        vm_errorf(vm, "Malformed impl declaration: expects (impl (Trait Type) method...)");
    }
    Val hdr = as_pair(args)->car;
    Val body = as_pair(args)->cdr;
    /* A leading impl variable list `((a Ord) b ...)` precedes the trait application (Wave-T15 shared rule). */
    if (s0_pimpl_form_p(vm, args)) {
        s0_validate_tparams(vm, hdr, "impl", true);
        hdr = as_pair(body)->car;
        body = as_pair(body)->cdr;
    }
    if (!is_pair(hdr) || !s0_proper_list_p(hdr) || !is_pair(as_pair(hdr)->cdr)) {
        vm_errorf(vm, "Malformed impl header: expects (Trait Type)");
    }
    Val trait = as_pair(hdr)->car;
    if (!is_sym(trait) || is_nil(trait) || sym_id(trait) == ss->t) {
        vm_errorf(vm, "Malformed impl header: expects (Trait Type)");
    }
    uint32_t tys[S0_MAX_TUPLE];
    uint8_t ntys = 0;
    size_t ntargets = 0;
    bool seen_eff = false;
    for (Val tl = as_pair(hdr)->cdr; is_pair(tl); tl = as_pair(tl)->cdr) {
        Val t0 = as_pair(tl)->car;
        if (s0_is_impl_eff_arg(vm, t0)) { seen_eff = true; continue; }
        if (seen_eff) vm_errorf(vm, "Malformed impl header: type target cannot follow effect argument");
        Val t1 = is_pair(t0) ? as_pair(t0)->car : t0;
        if (!is_sym(t1) || is_nil(t1) || sym_id(t1) == ss->t || s0_kw_sym_p(vm, t1)) {
            vm_errorf(vm, "Malformed impl header: expects (Trait Type)");
        }
        if (ntys < S0_MAX_TUPLE) tys[ntys++] = sym_id(t1);
        ntargets++;
    }
    if (ntargets == 0) vm_errorf(vm, "Malformed impl header: expects (Trait Type)");
    if (ntargets > S0_MAX_TUPLE) vm_errorf(vm, "Malformed impl header: more than %d target types", S0_MAX_TUPLE);
    bool multi = ntys > 1;
    size_t rsave = vm->root_top;
    root_push(vm, args);
    Val ms = body;
    while (is_pair(ms)) {
        Val m = as_pair(ms)->car;
        if (is_pair(m) && s0_type_kw_sym_p(vm, as_pair(m)->car)) {
            s0_validate_assoc_bind(vm, m);
            ms = as_pair(ms)->cdr;
            continue;
        }
        if (!is_pair(m) || !is_sym(as_pair(m)->car) || !s0_proper_list_p(m)) {
            vm->root_top = rsave;
            vm_errorf(vm, "Malformed impl method: expects (def name (params) body...)");
        }
        uint32_t mh = sym_id(as_pair(m)->car);
        if (mh != ss->sym_def && mh != ss->sym_defun && mh != ss->sym_def_local && mh != ss->sym_defun_local) {
            vm->root_top = rsave;
            vm_errorf(vm, "Malformed impl method: expects (def name (params) body...)");
        }
        Val mrest = as_pair(m)->cdr;
        if (!is_pair(mrest) || !is_pair(as_pair(mrest)->cdr)) {
            vm->root_top = rsave;
            vm_errorf(vm, "Malformed impl method: expects (def name (params) body...)");
        }
        Val mhdr = as_pair(mrest)->car;
        Val mname = is_pair(mhdr) ? as_pair(mhdr)->car : mhdr;
        if (!is_sym(mname) || is_nil(mname) || sym_id(mname) == ss->t) {
            vm->root_top = rsave;
            vm_errorf(vm, "Malformed impl method name");
        }
        uint32_t type_sym = tys[0];
        uint32_t fn_sym = multi ? s0_impl_fn_sym_n(vm, sym_id(trait), tys, ntys, sym_id(mname), &type_sym)
                                : s0_impl_fn_sym(vm, sym_id(trait), tys[0], sym_id(mname));
        s0_impl_chk_owner(vm, fn_sym, sym_id(trait), type_sym, sym_id(mname));
        int nparams = s0_impl_param_count(vm, as_pair(as_pair(mrest)->cdr)->car);
        /* Rebuild the method as a top-level def of its lowered name, keeping any generic header tail,
           the parameter list, the return type, the effects and the body exactly as written. */
        size_t msave = vm->root_top;
        Val tail = as_pair(mrest)->cdr;
        Val new_hdr = is_pair(mhdr) ? alloc_pair(vm, make_sym(fn_sym), as_pair(mhdr)->cdr) : make_sym(fn_sym);
        root_push(vm, new_hdr);
        Val lowered = alloc_pair(vm, new_hdr, tail);
        root_push(vm, lowered);
        lowered = alloc_pair(vm, make_sym(ss->sym_def), lowered);
        root_push(vm, lowered);
        vm_eval_top(vm, lowered);
        vm->root_top = msave;
        s0_impl_record(vm, sym_id(trait), type_sym, sym_id(mname), fn_sym, nparams, tys, ntys);
        if (multi) {
            s0_impl_emit_dispatcher_n(vm, sym_id(trait), sym_id(mname));
        } else if (nparams > 0) {
            s0_impl_emit_dispatcher(vm, sym_id(mname));
        }
        ms = as_pair(ms)->cdr;
    }
    vm->root_top = rsave;
}

static Val vm_eval_top(VM *vm, Val form) {
    SpecialSyms *ss = &vm->sp_syms;
    if (is_pair(form) && is_sym(as_pair(form)->car) &&
        sym_id(as_pair(form)->car) == ss->sym_trait &&
        vm->globals[ss->sym_trait] == VAL_UNDEF) {
        s0_validate_trait_decl(vm, as_pair(form)->cdr);
        return VAL_NIL;
    }
    if (is_pair(form) && is_sym(as_pair(form)->car) &&
        sym_id(as_pair(form)->car) == ss->sym_impl &&
        vm->globals[ss->sym_impl] == VAL_UNDEF) {
        s0_eval_impl_decl(vm, as_pair(form)->cdr);
        return VAL_NIL;
    }
    if (is_pair(form) && is_sym(as_pair(form)->car) &&
        sym_id(as_pair(form)->car) == ss->sym_type &&
        vm->globals[ss->sym_type] == VAL_UNDEF) {
        s0_validate_type_decl(vm, as_pair(form)->cdr);
        return VAL_NIL;
    }
    size_t rsave = vm->root_top;
    root_push(vm, form);
    Proto *pr = new_proto(vm, "<top>", 5u, 0);
    Compiler c;
    comp_init(&c, vm, NULL, pr);
    compile_expr(&c, form, C_TAIL);
    comp_free(&c);
    vstack_ensure(vm, (size_t)pr->max_stack + 32u);
    frames_ensure(vm, 1);
    size_t fn_slot = vm->sp;
    vm->vstack[vm->sp++] = VAL_NIL;
    size_t target = vm->frame_top + 1;
    Frame *nf = &vm->frames[vm->frame_top++];
    nf->clo = NULL;
    nf->proto = pr;
    nf->pc = 0;
    nf->unwrap_ret = 0;
    nf->fp = fn_slot + 1;
    nf->fn_slot = fn_slot;
    Val res = unwrap_mv(vm_run(vm, target));
    vm->root_top = rsave;
    root_push(vm, res);
    gc_safepoint(vm);
    vm->root_top = rsave;
    return res;
}

/* =========================================================================
 * 14. VM Initialization & Builtin Registration
 * ========================================================================= */

static void reg_builtin(VM *vm, const char *name, BuiltinId bid) {
    uint32_t sid = intern_sym(vm, name);
    vm->globals[sid] = make_builtin((uint16_t)bid);
    if (!vm->builtin_names[bid]) vm->builtin_names[bid] = name;
}

static void vm_init(VM *vm, bool gc_stress) {
    memset(vm, 0, sizeof(*vm));
    vm->eval_limit = S0_MAX_EVAL_DEPTH;
    vm->gc_stress = gc_stress;
    vm->nursery_limit = gc_stress ? 0 : S0_NURSERY_LIMIT;
    vm->major_limit = S0_MAJOR_MIN_LIMIT;
    vm->max_minor = S0_MAX_MINOR_COUNT;
    vm->builtins_pristine = true;
    vm->empty_map = VAL_UNDEF;
    vm->empty_str = VAL_UNDEF;
    vm->empty_vec = VAL_UNDEF;
    vm->empty_i64vec = VAL_UNDEF;
    vm->return_signal_val = VAL_NIL;
    vm->macro_mid = make_fix(1);
    vm->vstack_cap = 8192;
    vm->vstack = xmalloc(vm->vstack_cap * sizeof(Val));
    vm->frame_cap = 2048;
    vm->frames = xmalloc(vm->frame_cap * sizeof(Frame));
    vm->root_cap = 1024;
    vm->roots = xmalloc(vm->root_cap * sizeof(Val));
    /* Pre-allocate empty singletons */
    ObjMap *em = alloc_obj(vm, OBJ_MAP, sizeof(ObjMap));
    em->root = VAL_NIL; em->len = 0; em->hash = 0; em->has_hash = 0;
    vm->empty_map = make_obj_val(em);
    ObjStr *es = alloc_obj(vm, OBJ_STR, sizeof(ObjStr) + 1);
    es->len = 0; es->hash = 0; es->has_hash = 0; es->data[0] = '\0';
    vm->empty_str = make_obj_val(es);
    ObjVec *ev = alloc_obj(vm, OBJ_VEC, sizeof(ObjVec));
    ev->len = 0;
    vm->empty_vec = make_obj_val(ev);
    ObjI64Vec *eiv = alloc_obj(vm, OBJ_I64VEC, sizeof(ObjI64Vec));
    eiv->len = 0; eiv->root = VAL_NIL; eiv->shift = 0;
    vm->empty_i64vec = make_obj_val(eiv);
    /* Special symbols */
    SpecialSyms *ss = &vm->sp_syms;
    static const struct { size_t off; const char *name; } k_sp_syms[] = {
        {offsetof(SpecialSyms, t), "t"}, {offsetof(SpecialSyms, quote), "quote"},
        {offsetof(SpecialSyms, sym_quasiquote), "quasiquote"}, {offsetof(SpecialSyms, sym_unquote), "unquote"},
        {offsetof(SpecialSyms, sym_unquote_splicing), "unquote-splicing"}, {offsetof(SpecialSyms, sym_defmacro), "defmacro"},
        {offsetof(SpecialSyms, sym_if), "if"}, {offsetof(SpecialSyms, sym_cond), "cond"},
        {offsetof(SpecialSyms, sym_case), "case"}, {offsetof(SpecialSyms, sym_else), "else"},
        {offsetof(SpecialSyms, sym_otherwise), "otherwise"}, {offsetof(SpecialSyms, sym_and), "and"},
        {offsetof(SpecialSyms, sym_or), "or"}, {offsetof(SpecialSyms, sym_let), "let"},
        {offsetof(SpecialSyms, sym_par_let), "par-let"}, {offsetof(SpecialSyms, sym_let_star), "let*"},
        {offsetof(SpecialSyms, sym_thread_last), "->>"}, {offsetof(SpecialSyms, sym_future), "future"},
        {offsetof(SpecialSyms, sym_values), "values"}, {offsetof(SpecialSyms, sym_mv_let), "mv-let"},
        {offsetof(SpecialSyms, sym_bind), "bind"}, {offsetof(SpecialSyms, sym_lambda), "lambda"},
        {offsetof(SpecialSyms, sym_defun), "defun"}, {offsetof(SpecialSyms, sym_def), "def"},
        {offsetof(SpecialSyms, sym_defun_local), "defun-local"}, {offsetof(SpecialSyms, sym_def_local), "def-"},
        {offsetof(SpecialSyms, sym_type), "type"}, {offsetof(SpecialSyms, sym_arrow), "->"},
        {offsetof(SpecialSyms, sym_requires), "requires"}, {offsetof(SpecialSyms, sym_ensures), "ensures"},
        {offsetof(SpecialSyms, sym_decreases), "decreases"}, {offsetof(SpecialSyms, sym_progn), "progn"},
        {offsetof(SpecialSyms, sym_catch_return), "catch-return"}, {offsetof(SpecialSyms, sym_return_val), "return-val"},
        {offsetof(SpecialSyms, sym_xa_vec_lit), "__xa_vec_lit"}, {offsetof(SpecialSyms, sym_dot), "."},
        {offsetof(SpecialSyms, sym_list), "list"}, {offsetof(SpecialSyms, sym_ok), "ok"},
        {offsetof(SpecialSyms, sym_err), "err"}, {offsetof(SpecialSyms, sym_rest), "&rest"},
        {offsetof(SpecialSyms, sym_xam_mid), "\x01__xam_mid"}, {offsetof(SpecialSyms, sym_s0_mg), "\x01__s0_mg"},
        {offsetof(SpecialSyms, sym_match), "match"}, {offsetof(SpecialSyms, sym_recv_match), "recv-match"},
        {offsetof(SpecialSyms, sym_when_kw), ":when"}, {offsetof(SpecialSyms, sym_after_kw), ":after"},
        {offsetof(SpecialSyms, sym_underscore), "_"}, {offsetof(SpecialSyms, sym_if_some), "if-some"},
        {offsetof(SpecialSyms, sym_when_some), "when-some"}, {offsetof(SpecialSyms, sym_if_match), "if-match"},
        {offsetof(SpecialSyms, sym_when_match), "when-match"}, {offsetof(SpecialSyms, sym_record), "record"},
        {offsetof(SpecialSyms, sym_colon), ":"}, {offsetof(SpecialSyms, sym_trait), "trait"},
        {offsetof(SpecialSyms, sym_impl), "impl"}, {offsetof(SpecialSyms, sym_super_kw), ":super"},
        {offsetof(SpecialSyms, sym_pack_dyn), "pack-dyn"},
        {offsetof(SpecialSyms, sym_pairp), "pairp"}, {offsetof(SpecialSyms, sym_null), "null"},
        {offsetof(SpecialSyms, sym_eq), "eq"}, {offsetof(SpecialSyms, sym_equal), "equal"},
        {offsetof(SpecialSyms, sym_fx_eq), "fx="}, {offsetof(SpecialSyms, sym_vec_ref), "vec-ref"},
        {offsetof(SpecialSyms, sym_car), "car"}, {offsetof(SpecialSyms, sym_cdr), "cdr"}
    };
    for (size_t i = 0; i < sizeof(k_sp_syms) / sizeof(k_sp_syms[0]); i++) {
        *(uint32_t *)((char *)ss + k_sp_syms[i].off) = intern_sym(vm, k_sp_syms[i].name);
    }
    vm->globals[ss->t] = make_sym(ss->t);
    /* Register all builtins (parity with the native builtins).
     * Note: xa-jit-sandbox-stats shares B_XA_JIT_SANDBOX (alias only; the VM sandbox meters its own
     * bytecode-step fuel so it returns a 2-element result; only native enforces the macro CPU pool). */
    vm->nbuiltins = (uint16_t)B_COUNT;
    vm->builtin_names = xcalloc(B_COUNT, sizeof(const char *));
    vm->builtin_names[B_STAGE0_P] = "xa-stage0-p";
    static const struct { const char *name; BuiltinId bid; } k_builtins[] = {
        {"cons", B_CONS}, {"car", B_CAR}, {"cdr", B_CDR}, {"cadr", B_CADR}, {"cddr", B_CDDR},
        {"caar", B_CAAR}, {"cdar", B_CDAR}, {"list", B_LIST}, {"null", B_NULL}, {"not", B_NOT},
        {"pairp", B_PAIRP}, {"symbolp", B_SYMBOLP}, {"stringp", B_STRINGP}, {"numberp", B_NUMBERP},
        {"fixnump", B_FIXNUMP}, {"functionp", B_FUNCTIONP}, {"eq", B_EQ}, {"equal", B_EQUAL},
        {"append", B_APPEND}, {"reverse", B_REVERSE}, {"length", B_LENGTH}, {"nth", B_NTH},
        {"elt", B_ELT}, {"assoc", B_ASSOC}, {"member", B_MEMBER}, {"+", B_ADD}, {"-", B_SUB},
        {"*", B_MUL}, {"/", B_DIV}, {"mod", B_MOD}, {"<", B_LT}, {">", B_GT}, {"<=", B_LE},
        {">=", B_GE}, {"=", B_NUMEQ}, {"string-length", B_STR_LEN}, {"string-ref", B_STR_REF},
        {"substring", B_SUBSTRING}, {"string-append", B_STR_APPEND}, {"string-downcase", B_STR_DOWNCASE},
        {"char-code", B_CHAR_CODE}, {"char-code-at", B_CHAR_CODE_AT}, {"string-eq-at", B_STR_EQ_AT},
        {"string-find", B_STR_FIND}, {"string-join", B_STR_JOIN}, {"bytes-byte", B_BYTES_BYTE},
        {"bytes-u32", B_BYTES_U32}, {"bytes-u64", B_BYTES_U64}, {"bytes-concat", B_BYTES_CONCAT},
        {"string-to-symbol", B_STR_TO_SYM}, {"symbol-to-string", B_SYM_TO_STR},
        {"string-to-number", B_STR_TO_NUM}, {"number-to-string", B_NUM_TO_STR},
        {"vec", B_VEC}, {"vec-ref", B_VEC_REF}, {"vec-set", B_VEC_SET}, {"vec-len", B_VEC_LEN},
        {"vecp", B_VECP}, {"vec-make", B_VEC_MAKE}, {"f64-vec-make", B_F64V_MAKE},
        {"i64-vec-make", B_I64V_MAKE}, {"i64-vec-from-list", B_I64V_FROM_LIST},
        {"i64-vec-len", B_I64V_LEN}, {"i64-vec-ref", B_I64V_REF}, {"i64-vec-set", B_I64V_SET},
        {"i64-vec-sum", B_I64V_SUM}, {"i64-vecp", B_I64VP}, {"f64", B_F64}, {"f64p", B_F64P},
        {"f64->int", B_F64_TO_INT}, {"f64->str", B_F64_TO_STR}, {"f64+", B_F64_ADD},
        {"f64-", B_F64_SUB}, {"f64*", B_F64_MUL}, {"f64/", B_F64_DIV}, {"f64sqrt", B_F64_SQRT},
        {"f64<", B_F64_LT}, {"f64>", B_F64_GT}, {"f64=", B_F64_EQ},
        {"f64-vec-len", B_F64V_LEN}, {"f64-vec-ref", B_F64V_REF}, {"f64-vec-add", B_F64V_ADD},
        {"f64-vec-mul", B_F64V_MUL}, {"f64-vec-scale", B_F64V_SCALE}, {"f64-vec-sum", B_F64V_SUM},
        {"f64-vec-axpy", B_F64V_AXPY}, {"f64-vec-set", B_F64V_SET},
        {"make-map", B_MAKE_MAP}, {"map-get", B_MAP_GET}, {"map-put", B_MAP_PUT},
        {"map-has", B_MAP_HAS}, {"map-del", B_MAP_DEL}, {"map-len", B_MAP_LEN},
        {"map-keys", B_MAP_KEYS}, {"map-merge", B_MAP_MERGE}, {"map-fold", B_MAP_FOLD},
        {"mapp", B_MAPP}, {"map", B_MAP}, {"fx+", B_FX_ADD}, {"fx-", B_FX_SUB},
        {"fx*", B_FX_MUL}, {"fx/", B_FX_DIV}, {"fxmod", B_FX_MOD}, {"fx<", B_FX_LT},
        {"fx>", B_FX_GT}, {"fx<=", B_FX_LE}, {"fx>=", B_FX_GE}, {"fx=", B_FX_EQ},
        {"fxand", B_FXAND}, {"fxor", B_FXOR}, {"fxxor", B_FXXOR}, {"fxshl", B_FXSHL},
        {"fxshr", B_FXSHR}, {"funcall", B_FUNCALL}, {"apply", B_APPLY}, {"force", B_FORCE},
        {"futurep", B_FUTUREP}, {"pmap", B_PMAP}, {"pmap-vec", B_PMAP_VEC}, {"pfold", B_PFOLD},
        {"read-file", B_READ_FILE}, {"mmap-file", B_MMAP_FILE}, {"write-file", B_WRITE_FILE},
        {"read-line", B_READ_LINE}, {"cli-args", B_CLI_ARGS}, {"format-sexp", B_FORMAT_SEXP},
        {"format-program", B_FORMAT_PROGRAM}, {"print", B_PRINT}, {"print-err", B_PRINT_ERR},
        {"xa-try", B_XA_TRY}, {"xa-jit-sandbox", B_XA_JIT_SANDBOX},
        {"xa-jit-sandbox-stats", B_XA_JIT_SANDBOX}, {"error", B_ERROR},
        {"cat", B_STR_APPEND}, {"sub", B_SUBSTRING}, {"byte", B_CHAR_CODE_AT},
        {"get", B_MAP_GET}, {"has", B_MAP_HAS}, {"del", B_MAP_DEL}, {"len", B_LEN},
        {"at", B_AT}, {"put", B_PUT}, {"str", B_STR}, {"sym", B_SYM}, {"int", B_INT}
    };
    for (size_t i = 0; i < sizeof(k_builtins) / sizeof(k_builtins[0]); i++) {
        reg_builtin(vm, k_builtins[i].name, k_builtins[i].bid);
    }
}

static void vm_destroy(VM *vm) {
    for (uint32_t i = 0; i < vm->nsyms; i++) free(vm->syms[i].name);
    free(vm->syms); free(vm->sym_ht); free(vm->lit_tab); free(vm->globals);
    free(vm->builtin_names); free(vm->macros); free(vm->impls);
    for (size_t i = 0; i < vm->ntraits; i++) free(vm->traits[i].methods);
    free(vm->traits); free(vm->expand_lex);
    for (size_t i = 0; i < vm->npair_slabs; i++) free(vm->pair_slabs[i]);
    free(vm->pair_slabs); free(vm->remembered);
    free(vm->dirty_roots); free(vm->dirty_slabs); free(vm->deser_objs);
    ObjHdr *lists[] = { vm->young_objs, vm->old_objs };
    for (size_t i = 0; i < sizeof(lists) / sizeof(*lists); i++) {
        for (ObjHdr *o = lists[i], *next; o; o = next) {
            next = o->next;
            if (o->alloc_bytes > OBJ_POOL_MAX) free(o);
        }
    }
    for (ObjPage *page = vm->obj_pages, *next; page; page = next) { next = page->next; free(page); }
    for (size_t i = 0; i < vm->nprotos; i++) {
        Proto *pr = vm->protos[i];
        free(pr->name); free(pr->code); free(pr->consts); free(pr->upvals); free(pr->subprotos);
        for (uint32_t j = 0; j < pr->njtables; j++) free(pr->jtables[j].targets);
        free(pr->jtables); free(pr);
    }
    free(vm->protos); free(vm->mark_stack); free(vm->vstack); free(vm->frames); free(vm->roots);
    free(vm->catches);
}

/* =========================================================================
 * 14b. Pure defmacro Registry & Hygienic Lexical Expander
 * ========================================================================= */

static inline void s0_lex_push(VM *vm, uint32_t sym) {
    if (vm->expand_lex_top == vm->expand_lex_cap) {
        vm->expand_lex_cap = vm->expand_lex_cap ? vm->expand_lex_cap * 2u : 64u;
        vm->expand_lex = xrealloc(vm->expand_lex, vm->expand_lex_cap * sizeof(uint32_t));
    }
    vm->expand_lex[vm->expand_lex_top++] = sym;
}

static inline bool s0_lex_has(VM *vm, uint32_t sym) {
    for (size_t i = vm->expand_lex_top; i > 0; i--) {
        if (vm->expand_lex[i - 1] == sym) return true;
    }
    return false;
}

static inline MacroEntry *s0_find_macro(VM *vm, uint32_t sym) {
    for (size_t i = 0; i < vm->nmacros; i++) {
        if (vm->macros[i].sym_id == sym) return &vm->macros[i];
    }
    return NULL;
}

static void s0_max_mg(VM *vm, Val form) {
    Val sbuf[64];
    Val *stk = sbuf;
    size_t top = 0, cap = 64;
    #define MPUSH(v_in) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            Val *ns = xmalloc(nc * sizeof(Val)); \
            memcpy(ns, stk, top * sizeof(Val)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (v_in); \
    } while (0)
    MPUSH(form);
    while (top > 0) {
        Val x = stk[--top];
        if (is_sym(x)) {
            SymEntry *se = &vm->syms[sym_id(x)];
            if (se->len >= 7u && memcmp(se->name, "__mg_", 5u) == 0) {
                size_t us = 5u;
                while (us < se->len && se->name[us] != '_') us++;
                if (us > 5u && us < se->len) {
                    bool all_dig = true;
                    for (size_t k = 5u; k < us; k++) {
                        if (se->name[k] < '0' || se->name[k] > '9') { all_dig = false; break; }
                    }
                    if (all_dig) {
                        Val n = parse_int_str(vm, se->name + 5u, us - 5u, false);
                        if (int_cmp(n, vm->macro_mid) >= 0) vm->macro_mid = int_add(vm, n, make_fix(1));
                    }
                }
            }
        } else if (is_pair(x)) {
            MPUSH(as_pair(x)->cdr);
            MPUSH(as_pair(x)->car);
        } else if (is_obj_kind(x, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(x);
            for (size_t i = 0; i < ov->len; i++) MPUSH(ov->elems[i]);
        }
    }
    #undef MPUSH
    if (stk != sbuf) free(stk);
}

static Val s0_rw_gs_inner(VM *vm, Val form, bool in_qq, int depth);

static Val s0_rw_gs(VM *vm, Val form, bool in_qq, int depth) {
    if (++vm->expand_depth > S0_MAX_DEPTH) vm_errorf(vm, "AST nesting depth limit exceeded");
    Val r = s0_rw_gs_inner(vm, form, in_qq, depth);
    vm->expand_depth--;
    return r;
}

static Val s0_rw_gs_inner(VM *vm, Val form, bool in_qq, int depth) {
    SpecialSyms *ss = &vm->sp_syms;
    if (is_sym(form)) {
        if (in_qq && depth == 0) {
            SymEntry *se = &vm->syms[sym_id(form)];
            if (se->len >= 2u && se->name[se->len - 1u] == '#') {
                Val pfx = make_str_n(vm, se->name, se->len - 1u);
                Val mg = alloc_pair(vm, make_sym(ss->sym_s0_mg),
                                    alloc_pair(vm, make_sym(ss->sym_xam_mid),
                                               alloc_pair(vm, pfx, VAL_NIL)));
                return alloc_pair(vm, make_sym(ss->sym_unquote), alloc_pair(vm, mg, VAL_NIL));
            }
        }
        return form;
    }
    if (is_obj_kind(form, OBJ_VEC)) {
        if (!in_qq) return form;
        ObjVec *ov = (ObjVec *)as_obj(form);
        if (ov->len == 0) return form;
        Val nv = make_vec_raw(vm, ov->len);
        ObjVec *nov = (ObjVec *)as_obj(nv);
        for (size_t i = 0; i < ov->len; i++) nov->elems[i] = s0_rw_gs(vm, ov->elems[i], true, depth);
        return nv;
    }
    if (!is_pair(form)) return form;
    Val hd = as_pair(form)->car;
    Val tl = as_pair(form)->cdr;
    if (!in_qq) {
        if (is_sym(hd)) {
            uint32_t hid = sym_id(hd);
            if (hid == ss->quote || hid == ss->sym_xa_vec_lit) return form;
            if (hid == ss->sym_quasiquote && is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                Val inner = s0_rw_gs(vm, as_pair(tl)->car, true, 0);
                return alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
            }
        }
    } else {
        if (is_sym(hd)) {
            uint32_t hid = sym_id(hd);
            if (depth == 0 && hid == ss->sym_xa_vec_lit) {
                /* Rewrite every element of __xa_vec_lit individually (never reinterpret as special form) */
                size_t rsave = vm->root_top;
                Val cur = tl;
                while (is_pair(cur)) {
                    root_push(vm, s0_rw_gs(vm, as_pair(cur)->car, true, 0));
                    cur = as_pair(cur)->cdr;
                }
                Val res = is_nil(cur) ? VAL_NIL : s0_rw_gs(vm, cur, true, 0);
                for (size_t k = vm->root_top; k > rsave; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
                vm->root_top = rsave;
                return alloc_pair(vm, hd, res);
            }
            if ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing) &&
                is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                Val inner = (depth == 0) ? s0_rw_gs(vm, as_pair(tl)->car, false, 0)
                                         : s0_rw_gs(vm, as_pair(tl)->car, true, depth - 1);
                return alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
            }
            if (hid == ss->sym_quasiquote && is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
                Val inner = s0_rw_gs(vm, as_pair(tl)->car, true, depth + 1);
                return alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
            }
        }
    }
    /* Iterative spine rewrite (zero GC inside s0_rw_gs; only break on dotted special tails inside qq) */
    size_t rsave = vm->root_top;
    Val cur = form;
    while (is_pair(cur)) {
        Val chd = as_pair(cur)->car;
        Val ctl = as_pair(cur)->cdr;
        if (in_qq && cur != form && is_sym(chd)) {
            uint32_t hid = sym_id(chd);
            if ((depth == 0 && hid == ss->sym_xa_vec_lit) ||
                ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing ||
                  hid == ss->sym_quasiquote) && is_pair(ctl) && is_nil(as_pair(ctl)->cdr))) {
                break;
            }
        }
        root_push(vm, s0_rw_gs(vm, chd, in_qq, depth));
        cur = ctl;
    }
    Val tail = is_nil(cur) ? VAL_NIL : s0_rw_gs(vm, cur, in_qq, depth);
    Val res = tail;
    for (size_t k = vm->root_top; k > rsave; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
    vm->root_top = rsave;
    return res;
}

static Val s0_expand_expr(VM *vm, Val expr, int step);
static Val s0_expand_qq(VM *vm, Val form, int depth);

static Val s0_apply_macro(VM *vm, MacroEntry *m, Val args, Val mid) {
    Val clo = m->clo;
    uint32_t m_sym = m->sym_id;
    uint16_t nfix = m->nfix;
    bool has_rest = m->has_rest;
    size_t rsave = vm->root_top;
    root_push(vm, args);
    root_push(vm, mid);
    uint32_t nargs = 0;
    Val cur = args;
    while (is_pair(cur)) { nargs++; cur = as_pair(cur)->cdr; }
    if (!is_nil(cur)) vm_errorf(vm, "Malformed call to macro %s", vm->syms[m_sym].name);
    if (!has_rest) {
        if (nargs != nfix) vm_errorf(vm, "Macro %s expects %u arg(s), got %u", vm->syms[m_sym].name, nfix, nargs);
    } else if (nargs < nfix) {
        vm_errorf(vm, "Macro %s expects at least %u arg(s), got %u", vm->syms[m_sym].name, nfix, nargs);
    }
    uint32_t arity = (uint32_t)nfix + (has_rest ? 1u : 0u) + 1u;
    size_t arg_base = vm->root_top;
    cur = args;
    for (uint16_t i = 0; i < nfix; i++, cur = as_pair(cur)->cdr) root_push(vm, as_pair(cur)->car);
    if (has_rest) root_push(vm, cur);
    root_push(vm, mid);
    Val res = unwrap_mv(vm_call(vm, clo, vm->roots + arg_base, arity));
    vm->root_top = rsave;
    /* An expansion is code: a shared (DAG) result would blow up every later walker exponentially.
       Native expands macros in a 64 MiB sandbox, which rejects such results the same way. */
    if ((is_pair(res) || is_obj_kind(res, OBJ_VEC)) && !s0_tree_within(res, S0_MAX_CODE_NODES)) {
        vm_errorf(vm, "Macro expansion error: Sandbox memory limit exceeded");
    }
    return res;
}

static void s0_pat_lex(VM *vm, Val pat) {
    SpecialSyms *ss = &vm->sp_syms;
    Val sbuf[64];
    Val *stk = sbuf;
    size_t top = 0, cap = 64;
    #define PPUSH(v_in) do { \
        if (top == cap) { \
            size_t nc = cap * 2u; \
            Val *ns = xmalloc(nc * sizeof(Val)); \
            memcpy(ns, stk, top * sizeof(Val)); \
            if (stk != sbuf) free(stk); \
            stk = ns; cap = nc; \
        } \
        stk[top++] = (v_in); \
    } while (0)
    PPUSH(pat);
    while (top > 0) {
        Val p = stk[--top];
        if (is_sym(p)) {
            uint32_t sid = sym_id(p);
            if (sid != ss->sym_underscore && sid != ss->sym_else && sid != ss->t) s0_lex_push(vm, sid);
        } else if (is_pair(p)) {
            Val hd = as_pair(p)->car;
            if (is_sym(hd) && (sym_id(hd) == ss->quote || sym_id(hd) == ss->sym_xa_vec_lit)) continue;
            Val cur = as_pair(p)->cdr;
            while (is_pair(cur)) { PPUSH(as_pair(cur)->car); cur = as_pair(cur)->cdr; }
            if (!is_nil(cur)) PPUSH(cur);
        } else if (is_obj_kind(p, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(p);
            for (size_t i = 0; i < ov->len; i++) PPUSH(ov->elems[i]);
        }
    }
    #undef PPUSH
    if (stk != sbuf) free(stk);
}

static Val s0_expand_list_items(VM *vm, Val list, bool is_qq, int qq_depth) {
    size_t rsave = vm->root_top;
    root_push(vm, list); /* slot rsave tracks remaining tail */
    size_t start = vm->root_top;
    Val cur = list;
    while (is_pair(cur)) {
        Val elem = as_pair(cur)->car;
        cur = as_pair(cur)->cdr;
        vm->roots[rsave] = cur;
        Val ne = is_qq ? s0_expand_qq(vm, elem, qq_depth) : s0_expand_expr(vm, elem, 0);
        root_push(vm, ne);
    }
    Val tail = VAL_NIL;
    if (!is_nil(cur)) tail = is_qq ? s0_expand_qq(vm, cur, qq_depth) : cur;
    Val res = tail;
    for (size_t k = vm->root_top; k > start; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
    vm->root_top = rsave;
    return res;
}

static Val s0_expand_match_cls(VM *vm, Val cls, bool is_recv) {
    SpecialSyms *ss = &vm->sp_syms;
    size_t rsave = vm->root_top;
    root_push(vm, cls);
    size_t out_start = vm->root_top;
    Val cur = cls;
    while (is_pair(cur)) {
        Val cl = as_pair(cur)->car;
        cur = as_pair(cur)->cdr;
        vm->roots[rsave] = cur;
        if (!is_pair(cl) || !is_pair(as_pair(cl)->cdr)) { root_push(vm, cl); continue; }
        size_t cl_rsave = vm->root_top;
        root_push(vm, cl);
        Val pat = as_pair(cl)->car;
        Val crem = as_pair(cl)->cdr;
        Val ncl;
        if (is_recv && is_pair(pat) && is_sym(as_pair(pat)->car) &&
            sym_id(as_pair(pat)->car) == ss->sym_after_kw && is_pair(as_pair(pat)->cdr)) {
            Val nt = s0_expand_expr(vm, as_pair(as_pair(pat)->cdr)->car, 0);
            root_push(vm, nt);
            Val nb = s0_expand_list_items(vm, crem, false, 0);
            ncl = alloc_pair(vm, alloc_pair(vm, as_pair(pat)->car, alloc_pair(vm, nt, VAL_NIL)), nb);
        } else {
            size_t lex_save = vm->expand_lex_top;
            s0_pat_lex(vm, pat);
            if (is_sym(as_pair(crem)->car) && sym_id(as_pair(crem)->car) == ss->sym_when_kw &&
                is_pair(as_pair(crem)->cdr) && is_pair(as_pair(as_pair(crem)->cdr)->cdr)) {
                Val ng = s0_expand_expr(vm, as_pair(as_pair(crem)->cdr)->car, 0);
                root_push(vm, ng);
                Val nb = s0_expand_list_items(vm, as_pair(as_pair(crem)->cdr)->cdr, false, 0);
                ncl = alloc_pair(vm, pat, alloc_pair(vm, as_pair(crem)->car, alloc_pair(vm, ng, nb)));
            } else {
                Val nb = s0_expand_list_items(vm, crem, false, 0);
                ncl = alloc_pair(vm, pat, nb);
            }
            vm->expand_lex_top = lex_save;
        }
        vm->root_top = cl_rsave;
        root_push(vm, ncl);
    }
    Val res = cur;
    for (size_t k = vm->root_top; k > out_start; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
    vm->root_top = rsave;
    return res;
}

static Val s0_expand_qq_inner(VM *vm, Val form, int depth);

static Val s0_expand_qq(VM *vm, Val form, int depth) {
    if (++vm->expand_depth > S0_MAX_DEPTH) vm_errorf(vm, "AST nesting depth limit exceeded");
    Val r = s0_expand_qq_inner(vm, form, depth);
    vm->expand_depth--;
    return r;
}

static Val s0_expand_qq_inner(VM *vm, Val form, int depth) {
    SpecialSyms *ss = &vm->sp_syms;
    size_t rsave = vm->root_top;
    root_push(vm, form);
    if (is_obj_kind(form, OBJ_VEC)) {
        ObjVec *ov = (ObjVec *)as_obj(form);
        size_t len = ov->len;
        if (len == 0) { vm->root_top = rsave; return form; }
        size_t start = vm->root_top;
        for (size_t i = 0; i < len; i++) {
            Val elem = ((ObjVec *)as_obj(vm->roots[rsave]))->elems[i];
            Val ne = s0_expand_qq(vm, elem, depth);
            root_push(vm, ne);
        }
        Val nv = make_vec_raw(vm, len);
        memcpy(((ObjVec *)as_obj(nv))->elems, vm->roots + start, len * sizeof(Val));
        vm->root_top = rsave;
        return nv;
    }
    if (!is_pair(form)) { vm->root_top = rsave; return form; }
    Val hd = as_pair(form)->car;
    Val tl = as_pair(form)->cdr;
    if (is_sym(hd)) {
        uint32_t hid = sym_id(hd);
        if (depth == 0 && hid == ss->sym_xa_vec_lit) {
            Val ntl = s0_expand_list_items(vm, tl, true, 0);
            Val res = alloc_pair(vm, hd, ntl);
            vm->root_top = rsave;
            return res;
        }
        if ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing) &&
            is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
            Val inner = (depth == 0) ? s0_expand_expr(vm, as_pair(tl)->car, 0)
                                     : s0_expand_qq(vm, as_pair(tl)->car, depth - 1);
            Val res = alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
            vm->root_top = rsave;
            return res;
        }
        if (hid == ss->sym_quasiquote && is_pair(tl) && is_nil(as_pair(tl)->cdr)) {
            Val inner = s0_expand_qq(vm, as_pair(tl)->car, depth + 1);
            Val res = alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
            vm->root_top = rsave;
            return res;
        }
    }
    /* Iterative spine expansion (handles dotted tails & special tails cleanly) */
    size_t start = vm->root_top;
    Val cur = form;
    while (is_pair(cur)) {
        if (cur != form) {
            Val chd = as_pair(cur)->car;
            Val ctl = as_pair(cur)->cdr;
            if (is_sym(chd)) {
                uint32_t hid = sym_id(chd);
                if ((depth == 0 && hid == ss->sym_xa_vec_lit) ||
                    ((hid == ss->sym_unquote || hid == ss->sym_unquote_splicing ||
                      hid == ss->sym_quasiquote) &&
                     is_pair(ctl) && is_nil(as_pair(ctl)->cdr))) {
                    break;
                }
            }
        }
        Val elem = as_pair(cur)->car;
        cur = as_pair(cur)->cdr;
        vm->roots[rsave] = cur;
        Val ne = s0_expand_qq(vm, elem, depth);
        root_push(vm, ne);
    }
    Val tail = is_nil(cur) ? VAL_NIL : s0_expand_qq(vm, cur, depth);
    Val res = tail;
    for (size_t k = vm->root_top; k > start; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
    vm->root_top = rsave;
    return res;
}

static Val s0_expand_expr_inner(VM *vm, Val expr, int step);

static Val s0_expand_expr(VM *vm, Val expr, int step) {
    if (++vm->expand_depth > S0_MAX_DEPTH) vm_errorf(vm, "AST nesting depth limit exceeded");
    Val r = s0_expand_expr_inner(vm, expr, step);
    vm->expand_depth--;
    return r;
}

static Val s0_expand_expr_inner(VM *vm, Val expr, int step) {
    SpecialSyms *ss = &vm->sp_syms;
    size_t rsave = vm->root_top;
    root_push(vm, expr);
    for (;;) {
        if (!is_pair(expr)) { vm->root_top = rsave; return expr; }
        Val hd = as_pair(expr)->car;
        Val args = as_pair(expr)->cdr;
        if (is_sym(hd)) {
            uint32_t hid = sym_id(hd);
            if (hid == ss->quote || hid == ss->sym_xa_vec_lit) { vm->root_top = rsave; return expr; }
            if (hid == ss->sym_quasiquote && is_pair(args) && is_nil(as_pair(args)->cdr)) {
                Val inner = s0_expand_qq(vm, as_pair(args)->car, 0);
                Val res = alloc_pair(vm, hd, alloc_pair(vm, inner, VAL_NIL));
                vm->root_top = rsave;
                return res;
            }
            if (!s0_lex_has(vm, hid)) {
                MacroEntry *m = s0_find_macro(vm, hid);
                if (m) {
                    if (step >= 256) vm_errorf(vm, "Macro expansion depth limit exceeded in %s", vm->syms[hid].name);
                    Val mid = vm->macro_mid;
                    vm->macro_mid = int_add(vm, mid, make_fix(1));
                    expr = s0_apply_macro(vm, m, args, mid);
                    vm->roots[rsave] = expr;
                    step++;
                    continue;
                }
            }
            if ((hid == ss->sym_let || hid == ss->sym_let_star || hid == ss->sym_par_let) && is_pair(args)) {
                bool is_star = (hid == ss->sym_let_star);
                Val bnds = as_pair(args)->car;
                Val body = as_pair(args)->cdr;
                size_t lex_save = vm->expand_lex_top;
                size_t bnds_start = vm->root_top;
                Val cur = bnds;
                while (is_pair(cur)) {
                    Val b = as_pair(cur)->car;
                    if (is_pair(b) && is_pair(as_pair(b)->cdr) && is_nil(as_pair(as_pair(b)->cdr)->cdr)) {
                        Val lhs = as_pair(b)->car;
                        Val rhs = s0_expand_expr(vm, as_pair(as_pair(b)->cdr)->car, 0);
                        Val nb = alloc_pair(vm, lhs, alloc_pair(vm, rhs, VAL_NIL));
                        root_push(vm, nb);
                        if (is_star) {
                            Val ls = is_pair(lhs) ? as_pair(lhs)->car : lhs;
                            if (is_sym(ls) && sym_id(ls) != ss->sym_rest) s0_lex_push(vm, sym_id(ls));
                        }
                    } else if (is_pair(b) && is_nil(as_pair(b)->cdr)) {
                        root_push(vm, b);
                        if (is_star) {
                            Val lhs = as_pair(b)->car;
                            Val ls = is_pair(lhs) ? as_pair(lhs)->car : lhs;
                            if (is_sym(ls) && sym_id(ls) != ss->sym_rest) s0_lex_push(vm, sym_id(ls));
                        }
                    } else if (is_sym(b)) {
                        root_push(vm, b);
                        if (is_star && sym_id(b) != ss->sym_rest) s0_lex_push(vm, sym_id(b));
                    } else {
                        root_push(vm, b);
                    }
                    cur = as_pair(cur)->cdr;
                }
                Val nbnds = cur;
                for (size_t k = vm->root_top; k > bnds_start; k--) nbnds = alloc_pair(vm, vm->roots[k - 1], nbnds);
                vm->root_top = bnds_start;
                root_push(vm, nbnds);
                if (!is_star) {
                    cur = bnds;
                    while (is_pair(cur)) {
                        Val b = as_pair(cur)->car;
                        Val ls = VAL_NIL;
                        if (is_pair(b)) {
                            Val lhs = as_pair(b)->car;
                            ls = is_pair(lhs) ? as_pair(lhs)->car : lhs;
                        } else if (is_sym(b)) {
                            ls = b;
                        }
                        if (is_sym(ls) && sym_id(ls) != ss->sym_rest) s0_lex_push(vm, sym_id(ls));
                        cur = as_pair(cur)->cdr;
                    }
                }
                Val nbody = s0_expand_list_items(vm, body, false, 0);
                vm->expand_lex_top = lex_save;
                Val res = alloc_pair(vm, hd, alloc_pair(vm, nbnds, nbody));
                vm->root_top = rsave;
                return res;
            }
            if ((hid == ss->sym_bind || hid == ss->sym_mv_let) &&
                is_pair(args) && is_pair(as_pair(args)->cdr)) {
                Val vars = as_pair(args)->car;
                Val rhs = s0_expand_expr(vm, as_pair(as_pair(args)->cdr)->car, 0);
                root_push(vm, rhs);
                size_t lex_save = vm->expand_lex_top;
                Val vc = vars;
                while (is_pair(vc)) {
                    uint32_t vsid = 0;
                    if (extract_bind_sym_opt(vm, as_pair(vc)->car, &vsid)) s0_lex_push(vm, vsid);
                    vc = as_pair(vc)->cdr;
                }
                Val nbody = s0_expand_list_items(vm, as_pair(as_pair(args)->cdr)->cdr, false, 0);
                vm->expand_lex_top = lex_save;
                Val res = alloc_pair(vm, hd, alloc_pair(vm, vars, alloc_pair(vm, rhs, nbody)));
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_lambda && is_pair(args)) {
                Val plist = as_pair(args)->car;
                Val rest = as_pair(args)->cdr;
                size_t lex_save = vm->expand_lex_top;
                Val pc = plist;
                while (is_pair(pc)) {
                    uint32_t psid = 0;
                    if (extract_bind_sym_opt(vm, as_pair(pc)->car, &psid)) s0_lex_push(vm, psid);
                    pc = as_pair(pc)->cdr;
                }
                size_t hdr_start = vm->root_top;
                root_push(vm, hd);
                root_push(vm, plist);
                if (is_pair(rest) && is_sym(as_pair(rest)->car) &&
                    sym_id(as_pair(rest)->car) == ss->sym_arrow &&
                    is_pair(as_pair(rest)->cdr)) {
                    root_push(vm, as_pair(rest)->car);
                    root_push(vm, as_pair(as_pair(rest)->cdr)->car);
                    rest = as_pair(as_pair(rest)->cdr)->cdr;
                }
                size_t hdr_end = vm->root_top;
                Val nbody = s0_expand_list_items(vm, rest, false, 0);
                vm->expand_lex_top = lex_save;
                Val res = nbody;
                root_push(vm, res);
                for (size_t k = hdr_end; k > hdr_start; k--) {
                    res = alloc_pair(vm, vm->roots[k - 1], res);
                    vm->roots[hdr_end] = res;
                }
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_cond) {
                size_t start = vm->root_top;
                Val cur = args;
                while (is_pair(cur)) {
                    Val cl = as_pair(cur)->car;
                    Val ncl = is_pair(cl) ? s0_expand_list_items(vm, cl, false, 0) : cl;
                    root_push(vm, ncl);
                    cur = as_pair(cur)->cdr;
                }
                Val ncls = cur;
                for (size_t k = vm->root_top; k > start; k--) ncls = alloc_pair(vm, vm->roots[k - 1], ncls);
                Val res = alloc_pair(vm, hd, ncls);
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_case && is_pair(args)) {
                Val scr = s0_expand_expr(vm, as_pair(args)->car, 0);
                root_push(vm, scr);
                size_t start = vm->root_top;
                Val cur = as_pair(args)->cdr;
                while (is_pair(cur)) {
                    Val cl = as_pair(cur)->car;
                    Val ncl;
                    if (is_pair(cl)) {
                        Val nb = s0_expand_list_items(vm, as_pair(cl)->cdr, false, 0);
                        ncl = alloc_pair(vm, as_pair(cl)->car, nb);
                    } else {
                        ncl = cl;
                    }
                    root_push(vm, ncl);
                    cur = as_pair(cur)->cdr;
                }
                Val ncls = cur;
                for (size_t k = vm->root_top; k > start; k--) ncls = alloc_pair(vm, vm->roots[k - 1], ncls);
                Val res = alloc_pair(vm, hd, alloc_pair(vm, scr, ncls));
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_match && is_pair(args) &&
                !s0_lex_has(vm, hid) && vm->globals[hid] == VAL_UNDEF) {
                if (s0_match_find_t18a(vm, args, false)) { vm->root_top = rsave; return expr; }
                Val scr = s0_expand_expr(vm, as_pair(args)->car, 0);
                root_push(vm, scr);
                Val ncls = s0_expand_match_cls(vm, as_pair(args)->cdr, false);
                Val res = alloc_pair(vm, hd, alloc_pair(vm, scr, ncls));
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_recv_match &&
                !s0_lex_has(vm, hid) && vm->globals[hid] == VAL_UNDEF) {
                if (s0_match_find_t18a(vm, args, true)) { vm->root_top = rsave; return expr; }
                Val ncls = s0_expand_match_cls(vm, args, true);
                Val res = alloc_pair(vm, hd, ncls);
                vm->root_top = rsave;
                return res;
            }
            if (s0_is_t18a_reserved_form(vm, hid)) { vm->root_top = rsave; return expr; }
            if (hid == ss->sym_thread_last && is_pair(args)) {
                Val first = s0_expand_expr(vm, as_pair(args)->car, 0);
                root_push(vm, first);
                size_t start = vm->root_top;
                Val cur = as_pair(args)->cdr;
                while (is_pair(cur)) {
                    Val st = as_pair(cur)->car;
                    Val nst;
                    if (is_pair(st) && is_sym(as_pair(st)->car)) {
                        Val nsargs = s0_expand_list_items(vm, as_pair(st)->cdr, false, 0);
                        nst = alloc_pair(vm, as_pair(st)->car, nsargs);
                    } else if (is_pair(st)) {
                        nst = s0_expand_list_items(vm, st, false, 0);
                    } else {
                        nst = st;
                    }
                    root_push(vm, nst);
                    cur = as_pair(cur)->cdr;
                }
                Val nsteps = cur;
                for (size_t k = vm->root_top; k > start; k--) nsteps = alloc_pair(vm, vm->roots[k - 1], nsteps);
                Val res = alloc_pair(vm, hd, alloc_pair(vm, first, nsteps));
                vm->root_top = rsave;
                return res;
            }
            if (hid == ss->sym_def || hid == ss->sym_defun ||
                hid == ss->sym_def_local || hid == ss->sym_defun_local) {
                if (is_pair(args) && is_pair(as_pair(args)->cdr) &&
                    is_pair(as_pair(as_pair(args)->cdr)->cdr)) {
                    Val fn_name = as_pair(args)->car;
                    Val ps = as_pair(as_pair(args)->cdr)->car;
                    Val rest = as_pair(as_pair(args)->cdr)->cdr;
                    size_t lex_save = vm->expand_lex_top;
                    Val pc = ps;
                    while (is_pair(pc)) {
                        Val p = as_pair(pc)->car;
                        Val s = is_pair(p) ? as_pair(p)->car : p;
                        if (is_sym(s) && sym_id(s) != ss->sym_rest) s0_lex_push(vm, sym_id(s));
                        pc = as_pair(pc)->cdr;
                    }
                    /* Preserve optional (-> T) and (!eff) header items unexpanded */
                    size_t hdr_start = vm->root_top;
                    root_push(vm, hd);
                    root_push(vm, fn_name);
                    root_push(vm, ps);
                    if (is_pair(rest) && is_sym(as_pair(rest)->car) &&
                        sym_id(as_pair(rest)->car) == ss->sym_arrow &&
                        is_pair(as_pair(rest)->cdr) && is_pair(as_pair(as_pair(rest)->cdr)->cdr)) {
                        root_push(vm, as_pair(rest)->car);
                        root_push(vm, as_pair(as_pair(rest)->cdr)->car);
                        rest = as_pair(as_pair(rest)->cdr)->cdr;
                    }
                    if (is_pair(rest) && is_pair(as_pair(rest)->cdr)) {
                        Val c0 = as_pair(rest)->car;
                        if (s0_is_eff_clause(vm, c0)) { root_push(vm, c0); rest = as_pair(rest)->cdr; }
                    }
                    size_t hdr_end = vm->root_top;
                    Val nbody = s0_expand_list_items(vm, rest, false, 0);
                    vm->expand_lex_top = lex_save;
                    Val res = nbody;
                    for (size_t k = hdr_end; k > hdr_start; k--) res = alloc_pair(vm, vm->roots[k - 1], res);
                    vm->root_top = rsave;
                    return res;
                }
            }
        }
        Val res = s0_expand_list_items(vm, expr, false, 0);
        vm->root_top = rsave;
        return res;
    }
}

/* Wave-T21 Pillar A: `newtype` is a compiler declaration that compiler modules may not use; Stage-0 only reserves
   the name (defmacro and `->>` mirrors) and rejects a reached declaration. */
static bool s0_sym_is_newtype(const VM *vm, uint32_t sid) {
    const SymEntry *se = &vm->syms[sid];
    return se->len == 7 && memcmp(se->name, "newtype", 7) == 0;
}

static bool s0_is_reserved_macro_name(VM *vm, uint32_t sid) {
    SpecialSyms *ss = &vm->sp_syms;
    return sid == ss->t || sid == ss->quote || sid == ss->sym_quasiquote ||
           sid == ss->sym_unquote || sid == ss->sym_unquote_splicing ||
           sid == ss->sym_defmacro || sid == ss->sym_if || sid == ss->sym_cond ||
           sid == ss->sym_case || sid == ss->sym_and || sid == ss->sym_or ||
           sid == ss->sym_let || sid == ss->sym_par_let || sid == ss->sym_let_star ||
           sid == ss->sym_thread_last || sid == ss->sym_future ||
           sid == ss->sym_values || sid == ss->sym_mv_let || sid == ss->sym_bind ||
           sid == ss->sym_lambda || sid == ss->sym_def || sid == ss->sym_defun ||
           sid == ss->sym_def_local || sid == ss->sym_defun_local ||
           sid == ss->sym_progn || sid == ss->sym_catch_return ||
           sid == ss->sym_return_val || sid == ss->sym_xa_vec_lit ||
           sid == ss->sym_rest || sid == ss->sym_match || sid == ss->sym_recv_match ||
           s0_is_t18a_reserved_form(vm, sid) ||
           sid == ss->sym_xam_mid || sid == ss->sym_s0_mg || sid == ss->sym_pack_dyn ||
           s0_sym_is_newtype(vm, sid);
}

static inline bool s0_is_bad_macro_param(VM *vm, uint32_t sid) {
    SpecialSyms *ss = &vm->sp_syms;
    return sid == ss->t || sid == ss->sym_rest ||
           sid == ss->sym_xam_mid || sid == ss->sym_s0_mg;
}

static Val s0_register_defmacro(VM *vm, Val form) {
    SpecialSyms *ss = &vm->sp_syms;
    size_t rsave = vm->root_top;
    root_push(vm, form);
    Val r1 = is_pair(form) ? as_pair(form)->cdr : VAL_NIL;
    Val r2 = is_pair(r1) ? as_pair(r1)->cdr : VAL_NIL;
    Val raw_body = is_pair(r2) ? as_pair(r2)->cdr : VAL_NIL;
    if (!is_pair(r1) || !is_sym(as_pair(r1)->car) || !is_pair(r2) || !is_pair(raw_body)) {
        vm_errorf(vm, "Malformed defmacro");
    }
    uint32_t m_sym = sym_id(as_pair(r1)->car);
    const char *mname = vm->syms[m_sym].name;
    if (s0_is_reserved_macro_name(vm, m_sym)) vm_errorf(vm, "Cannot define macro with reserved name %s", mname);
    Val ps = as_pair(r2)->car;
    /* Validate proper raw_body list */
    Val bc = raw_body;
    uint32_t nbody = 0;
    while (is_pair(bc)) { nbody++; bc = as_pair(bc)->cdr; }
    if (!is_nil(bc)) vm_errorf(vm, "Malformed defmacro body in %s", mname);
    uint32_t params[256];
    uint16_t nfix = 0;
    bool has_rest = false;
    uint32_t rest_sym = 0;
    Val cur = ps;
    while (!is_nil(cur)) {
        if (is_sym(cur)) {
            uint32_t rid = sym_id(cur);
            if (s0_is_bad_macro_param(vm, rid)) {
                vm_errorf(vm, "Invalid defmacro rest parameter %s in %s", vm->syms[rid].name, mname);
            }
            for (uint16_t i = 0; i < nfix; i++) {
                if (params[i] == rid) {
                    vm_errorf(vm, "Duplicate defmacro parameter %s in %s", vm->syms[rid].name, mname);
                }
            }
            has_rest = true;
            rest_sym = rid;
            break;
        }
        if (!is_pair(cur) || !is_sym(as_pair(cur)->car)) vm_errorf(vm, "Invalid defmacro parameter in %s", mname);
        uint32_t pid = sym_id(as_pair(cur)->car);
        if (pid == ss->sym_rest) {
            Val rrem = as_pair(cur)->cdr;
            if (!is_pair(rrem) || !is_nil(as_pair(rrem)->cdr) || !is_sym(as_pair(rrem)->car)) {
                vm_errorf(vm, "Malformed &rest in defmacro %s", mname);
            }
            uint32_t rid = sym_id(as_pair(rrem)->car);
            if (s0_is_bad_macro_param(vm, rid)) {
                vm_errorf(vm, "Invalid defmacro rest parameter %s in %s", vm->syms[rid].name, mname);
            }
            for (uint16_t i = 0; i < nfix; i++) {
                if (params[i] == rid) {
                    vm_errorf(vm, "Duplicate defmacro parameter %s in %s", vm->syms[rid].name, mname);
                }
            }
            has_rest = true;
            rest_sym = rid;
            break;
        }
        if (s0_is_bad_macro_param(vm, pid)) {
            vm_errorf(vm, "Invalid defmacro parameter %s in %s", vm->syms[pid].name, mname);
        }
        for (uint16_t i = 0; i < nfix; i++) {
            if (params[i] == pid) vm_errorf(vm, "Duplicate defmacro parameter %s in %s", vm->syms[pid].name, mname);
        }
        if (nfix >= 254u) vm_errorf(vm, "Too many parameters in defmacro %s", mname);
        params[nfix++] = pid;
        cur = as_pair(cur)->cdr;
    }
    Val body0 = (nbody == 1u) ? as_pair(raw_body)->car : alloc_pair(vm, make_sym(ss->sym_progn), raw_body);
    if (vm->nmacros > 0) {
        size_t lex_save = vm->expand_lex_top;
        for (uint16_t i = 0; i < nfix; i++) s0_lex_push(vm, params[i]);
        if (has_rest) s0_lex_push(vm, rest_sym);
        body0 = s0_expand_expr(vm, body0, 0);
        vm->expand_lex_top = lex_save;
    }
    Val body1 = s0_rw_gs(vm, body0, false, 0);
    root_push(vm, body1);
    uint16_t arity = nfix;
    if (has_rest) params[arity++] = rest_sym;
    params[arity++] = ss->sym_xam_mid;
    Val body_list = alloc_pair(vm, body1, VAL_NIL);
    root_push(vm, body_list);
    Proto *sub = compile_top_fn_proto(vm, vm->syms[m_sym].name, vm->syms[m_sym].len, params, arity, body_list);
    ObjClo *clo = alloc_obj(vm, OBJ_CLO, sizeof(ObjClo));
    clo->proto = sub;
    clo->nupvals = 0;
    Val clo_v = make_obj_val(clo);
    MacroEntry *existing = s0_find_macro(vm, m_sym);
    if (existing) {
        existing->clo = clo_v;
        existing->nfix = nfix;
        existing->has_rest = has_rest;
    } else {
        if (vm->nmacros == vm->macro_cap) {
            vm->macro_cap = vm->macro_cap ? vm->macro_cap * 2u : 16u;
            vm->macros = xrealloc(vm->macros, vm->macro_cap * sizeof(MacroEntry));
        }
        vm->macros[vm->nmacros++] = (MacroEntry){ m_sym, clo_v, nfix, has_rest };
    }
    gc_dirty_root(vm, clo_v);
    vm->root_top = rsave;
    return make_sym(m_sym);
}

/* Reserved hook form: true iff top-level `f` is exactly the 4-element `(def xa-stage0-p () nil)` (any program; other defs keep theirs). */
static bool s0_stage0_stub_p(VM *vm, Val f) {
    Val p[4]; for (int i = 0; i < 4; i++) { if (!is_pair(f)) return false; p[i] = as_pair(f)->car; f = as_pair(f)->cdr; }
    return is_nil(f) && is_nil(p[2]) && is_nil(p[3]) && p[0] == make_sym(vm->sp_syms.sym_def) && p[1] == make_sym(intern_sym(vm, "xa-stage0-p"));
}
static Val vm_run_source(VM *vm, const char *src, size_t len, Val *out_forms) {
    SpecialSyms *ss = &vm->sp_syms;
    Val forms = parse_lisp(vm, src, len);
    size_t rsave = vm->root_top;
    root_push(vm, forms);
    if (!is_nil(forms)) s0_max_mg(vm, forms);
    size_t todo_slot = vm->root_top; root_push(vm, forms);
    size_t last_slot = vm->root_top; root_push(vm, VAL_NIL);
    Val todo = forms, last = VAL_NIL;
    uint64_t top_expansions = 0;
    while (is_pair(todo)) {
        Val form = as_pair(todo)->car;
        todo = as_pair(todo)->cdr;
        vm->roots[todo_slot] = todo;
        if (is_pair(form) && is_sym(as_pair(form)->car)) {
            uint32_t fhid = sym_id(as_pair(form)->car);
            if (s0_sym_is_newtype(vm, fhid)) {
                vm_errorf(vm, "Stage-0: newtype is not supported (compiler modules may not use Wave-T21 forms)");
            }
            if (fhid == ss->sym_defmacro) {
                last = s0_register_defmacro(vm, form);
                vm->roots[last_slot] = last;
                continue;
            }
            if (fhid == ss->sym_type && vm->globals[fhid] == VAL_UNDEF &&
                !(vm->nmacros > 0 && s0_find_macro(vm, fhid))) {
                s0_validate_type_decl(vm, as_pair(form)->cdr);
                last = VAL_NIL; vm->roots[last_slot] = last; continue;
            }
            /* A Wave-T9C trait declares only signatures: like `type`, it never reaches macro expansion, so a user
               macro named after one of its methods cannot run inside the declaration. `impl` method bodies are
               real code and do go through expansion before vm_eval_top lowers them. */
            if (fhid == ss->sym_trait && vm->globals[fhid] == VAL_UNDEF &&
                !(vm->nmacros > 0 && s0_find_macro(vm, fhid))) {
                s0_validate_trait_decl(vm, as_pair(form)->cdr);
                last = VAL_NIL; vm->roots[last_slot] = last; continue;
            }
            if (fhid == ss->sym_progn) {
                Val sc = as_pair(form)->cdr;
                if (is_nil(sc)) { last = VAL_NIL; vm->roots[last_slot] = last; continue; }
                size_t sub_start = vm->root_top;
                while (is_pair(sc)) { root_push(vm, as_pair(sc)->car); sc = as_pair(sc)->cdr; }
                if (!is_nil(sc)) { vm->root_top = sub_start; vm_errorf(vm, "Malformed top-level progn"); }
                for (size_t k = vm->root_top; k > sub_start; k--) todo = alloc_pair(vm, vm->roots[k - 1], todo);
                vm->root_top = sub_start;
                vm->roots[todo_slot] = todo;
                continue;
            }
            if (vm->nmacros > 0 && s0_find_macro(vm, fhid)) {
                size_t cur_slot = vm->root_top;
                root_push(vm, form);
                Val cur = form;
                int step = 0;
                while (is_pair(cur) && is_sym(as_pair(cur)->car)) {
                    MacroEntry *m = s0_find_macro(vm, sym_id(as_pair(cur)->car));
                    if (!m) break;
                    if (step >= 256) {
                        vm_errorf(vm, "Macro expansion depth limit exceeded in %s",
                                  vm->syms[m->sym_id].name);
                    }
                    if (++top_expansions > 200000ULL) {
                        vm_errorf(vm, "Total macro expansion limit exceeded in %s",
                                  vm->syms[m->sym_id].name);
                    }
                    Val mid = vm->macro_mid;
                    vm->macro_mid = int_add(vm, mid, make_fix(1));
                    cur = s0_apply_macro(vm, m, as_pair(cur)->cdr, mid);
                    vm->roots[cur_slot] = cur;
                    step++;
                }
                todo = alloc_pair(vm, cur, todo);
                vm->root_top = cur_slot;
                vm->roots[todo_slot] = todo;
                continue;
            }
        }
        bool s0stub = s0_stage0_stub_p(vm, form); /* decided before expansion/eval: a macro-made `form` is unrooted there */
        Val exp = (vm->nmacros > 0) ? s0_expand_expr(vm, form, 0) : form;
        last = vm_eval_top(vm, exp);
        if (s0stub) vm->globals[intern_sym(vm, "xa-stage0-p")] = make_builtin(B_STAGE0_P);
        vm->roots[last_slot] = last;
    }
    if (out_forms) *out_forms = forms;
    vm->root_top = rsave;
    return last;
}

/* =========================================================================
 * 15. Cold Stage-0 -> Stage-1 -> Stage-2 == Stage-3 Bootstrapper
 * ========================================================================= */

static double now_sec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static uint8_t *unpack_elf_packed(VM *vm, Val packed, size_t *out_len) {
    if (!is_pair(packed)) vm_errorf(vm, "Packed ELF must be a pair (tot_b . chunks)");
    int64_t tot_i64 = expect_i64(vm, as_pair(packed)->car, "unpack_elf_packed");
    if (tot_i64 < 0 || (uint64_t)tot_i64 > (512ULL * 1024ULL * 1024ULL)) {
        vm_errorf(vm, "Packed ELF invalid size: %" PRId64, tot_i64);
    }
    size_t tot_b = (size_t)tot_i64;
    uint8_t *buf = xcalloc(1, tot_b ? tot_b : 1);
    size_t pos = 0;
    Val cur = as_pair(packed)->cdr;
    while (is_pair(cur)) {
        Val ch = as_pair(cur)->car;
        if (is_obj_kind(ch, OBJ_STR)) {
            ObjStr *s = (ObjStr *)as_obj(ch);
            if (s->len > tot_b - pos) {
                free(buf);
                vm_errorf(vm, "Packed ELF string chunk overflows declared size");
            }
            if (s->len > 0) memcpy(buf + pos, s->data, s->len);
            pos += s->len;
        } else if (is_int_val(ch)) {
            int64_t iv;
            if (!val_to_i64_exact(ch, &iv)) {
                free(buf);
                vm_errorf(vm, "Packed ELF integer chunk out of int64 range");
            }
            if (iv < 0) {
                uint64_t z = (uint64_t)(-(iv + 1)) + 1ULL;
                if (z > tot_b - pos) { free(buf); vm_errorf(vm, "Packed ELF zero run overflows declared size"); }
                pos += (size_t)z; /* buf is already zero-initialized */
            } else {
                uint64_t u = (uint64_t)iv;
                uint64_t cnt = u >> 56;
                if (cnt < 1 || cnt > 7 || cnt > tot_b - pos) {
                    free(buf);
                    vm_errorf(vm, "Packed ELF invalid packed-byte count %" PRIu64, cnt);
                }
                for (uint64_t b = 0; b < cnt; b++) buf[pos++] = (uint8_t)((u >> (b * 8u)) & 0xFFu);
            }
        } else if (is_obj_kind(ch, OBJ_VEC)) {
            ObjVec *ov = (ObjVec *)as_obj(ch);
            if (ov->len != 2 || !is_obj_kind(ov->elems[0], OBJ_I64VEC) ||
                !is_obj_kind(ov->elems[1], OBJ_I64VEC)) {
                free(buf);
                vm_errorf(vm, "Packed ELF invalid vector chunk");
            }
            ObjI64Vec *pv = (ObjI64Vec *)as_obj(ov->elems[0]);
            ObjI64Vec *rv = (ObjI64Vec *)as_obj(ov->elems[1]);
            if ((rv->len & 1u) != 0 || pv->len > 67108864u || rv->len > 67108864u) {
                free(buf);
                vm_errorf(vm, "Packed ELF invalid i64-vec chunk length");
            }
            I64VCur cp, cr; i64v_cur_init(&cp, pv); i64v_cur_init(&cr, rv);
            const Val *pp = NULL, *rp = NULL; size_t pn = 0, rn = 0, rk = 0, pi = 0, ri = 0;
            while ((pp = i64v_cur_next(&cp, &pn)) != NULL) {
                for (size_t pk = 0; pk < pn; pk++, pi++) {
                    int64_t iv; Val ev = pp[pk];
                    if (ri < rv->len) {
                        if (rk == rn) { rp = i64v_cur_next(&cr, &rn); rk = 0; }
                        int64_t ridx;
                        if (!val_to_i64_exact(rp[rk], &ridx)) { free(buf); vm_errorf(vm, "Packed ELF reloc index out of range"); }
                        if (ridx == (int64_t)pi) {
                            rk++; if (rk == rn) { rp = i64v_cur_next(&cr, &rn); rk = 0; }
                            ev = rp[rk++]; ri += 2;
                        }
                    }
                    if (!val_to_i64_exact(ev, &iv)) { free(buf); vm_errorf(vm, "Packed ELF vector integer out of int64 range"); }
                    if (iv < 0) {
                        uint64_t z = (uint64_t)(-(iv + 1)) + 1ULL;
                        if (z > tot_b - pos) { free(buf); vm_errorf(vm, "Packed ELF zero run overflows declared size"); }
                        pos += (size_t)z;
                    } else {
                        uint64_t u = (uint64_t)iv, cnt = u >> 56;
                        if (cnt > 7 || cnt > tot_b - pos) { free(buf); vm_errorf(vm, "Packed ELF invalid vector packed-byte count %" PRIu64, cnt); }
                        for (uint64_t b = 0; b < cnt; b++) buf[pos++] = (uint8_t)((u >> (b * 8u)) & 0xFFu);
                    }
                }
            }
            if (ri != rv->len) { free(buf); vm_errorf(vm, "Packed ELF unconsumed chunk relocations"); }
        } else {
            free(buf);
            vm_errorf(vm, "Packed ELF unexpected chunk type");
        }
        cur = as_pair(cur)->cdr;
    }
    if (!is_nil(cur)) { free(buf); vm_errorf(vm, "Packed ELF chunks list is improper"); }
    if (pos != tot_b) {
        free(buf);
        vm_errorf(vm, "Packed ELF length mismatch: produced %zu, expected %zu", pos, tot_b);
    }
    *out_len = tot_b;
    return buf;
}

static bool write_all_file(const char *path, const uint8_t *data, size_t len, mode_t mode) {
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, mode);
    if (fd < 0) { fprintf(stderr, "Failed to create %s: %s\n", path, strerror(errno)); return false; }
    for (size_t off = 0; off < len; ) {
        ssize_t w = write(fd, data + off, len - off);
        if (w < 0) { if (errno == EINTR) continue; fprintf(stderr, "Write failed on %s: %s\n", path, strerror(errno)); close(fd); return false; }
        off += (size_t)w;
    }
    if (fchmod(fd, mode) != 0) { fprintf(stderr, "chmod failed on %s: %s\n", path, strerror(errno)); close(fd); return false; }
    if (close(fd) != 0) { fprintf(stderr, "close failed on %s: %s\n", path, strerror(errno)); return false; }
    return true;
}

static int run_child_exec(char *const argv[]) {
    pid_t pid = fork();
    if (pid < 0) { fprintf(stderr, "fork failed: %s\n", strerror(errno)); return -1; }
    if (pid == 0) { execv(argv[0], argv); fprintf(stderr, "execv(%s) failed: %s\n", argv[0], strerror(errno)); _exit(127); }
    int status = 0; g_child_pid = pid;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno == EINTR) continue;
        fprintf(stderr, "waitpid failed: %s\n", strerror(errno)); g_child_pid = 0; return -1;
    }
    g_child_pid = 0;
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    if (WIFSIGNALED(status)) { fprintf(stderr, "%s terminated by signal %d\n", argv[0], WTERMSIG(status)); return 128 + WTERMSIG(status); }
    return 1;
}

static bool compare_and_hash_files(const char *p2, const char *p3, size_t *out_size, char out_sha[65]) {
    FILE *f2 = fopen(p2, "rb"), *f3 = fopen(p3, "rb");
    if (!f2 || !f3) { fprintf(stderr, "Failed to open Stage-2/Stage-3 binaries for comparison\n"); if (f2) fclose(f2); if (f3) fclose(f3); return false; }
    Sha256Ctx sha; sha256_init(&sha);
    uint8_t b2[16384], b3[16384]; size_t total = 0; bool ok = true;
    for (;;) {
        size_t n2 = fread(b2, 1, sizeof(b2), f2), n3 = fread(b3, 1, sizeof(b3), f3);
        if (n2 != n3 || (n2 > 0 && memcmp(b2, b3, n2) != 0)) { ok = false; break; }
        if (n2 == 0) { if (ferror(f2) || ferror(f3)) ok = false; break; }
        sha256_update(&sha, b2, n2); total += n2;
    }
    fclose(f2); fclose(f3);
    if (!ok) return false;
    sha256_final_hex(&sha, out_sha); *out_size = total; return true;
}

static int ensure_parent_dir(const char *out_bin, char *dir_out, size_t dir_cap) {
    const char *slash = strrchr(out_bin, '/');
    if (!slash) { snprintf(dir_out, dir_cap, "."); return 0; }
    size_t dlen = (size_t)(slash - out_bin);
    if (dlen == 0) { snprintf(dir_out, dir_cap, "/"); return 0; }
    if (dlen >= dir_cap) return -1;
    memcpy(dir_out, out_bin, dlen); dir_out[dlen] = '\0';
    struct stat st;
    if (stat(dir_out, &st) == 0 && S_ISDIR(st.st_mode)) return 0;
    if (mkdir(dir_out, 0755) != 0 && errno != EEXIST) { fprintf(stderr, "Failed to create directory %s: %s\n", dir_out, strerror(errno)); return -1; }
    return 0;
}

/* Staging cleanup on SIGINT/SIGTERM: only async-signal-safe calls on precomputed paths. */
static char g_stage_dir[PATH_MAX], g_stage_p1[PATH_MAX], g_stage_p2[PATH_MAX], g_stage_p3[PATH_MAX];

static void bootstrap_signal_handler(int sig) {
    if (g_child_pid > 0) kill(g_child_pid, SIGKILL);
    sig_atomic_t np = __atomic_load_n(&g_pmap_npids, __ATOMIC_ACQUIRE);
    for (sig_atomic_t i = 0; i < np && i < S0_MAX_JOBS; i++) {
        pid_t p = __atomic_load_n(&g_pmap_pids[i], __ATOMIC_RELAXED);
        if (p > 0) kill(p, SIGKILL);
    }
    if (g_stage_active) {
        unlink(g_stage_p1);
        unlink(g_stage_p2);
        unlink(g_stage_p3);
        rmdir(g_stage_dir);
        _exit(128 + sig);
    }
    signal(sig, SIG_DFL);
    sigset_t m; sigemptyset(&m); sigaddset(&m, sig); sigprocmask(SIG_UNBLOCK, &m, NULL);
    raise(sig);
    _exit(128 + sig);
}

static void bootstrap_atexit_cleanup(void) {
    if (g_stage_active) {
        unlink(g_stage_p1);
        unlink(g_stage_p2);
        unlink(g_stage_p3);
        rmdir(g_stage_dir);
        g_stage_active = 0;
    }
}

static int do_bootstrap(const char *src_path, const char *out_bin, bool gc_stress,
                        const char *entry_name, bool verify_stage1, int pmap_jobs) {
    if (!entry_name || entry_name[0] == '\0') {
        entry_name = "xa-compile-air-m4b-elf-packed";
    }
    double t0 = now_sec();
    /* Validate the output location and create the staging dir BEFORE the heavy work. */
    char parent_dir[PATH_MAX];
    if (ensure_parent_dir(out_bin, parent_dir, sizeof(parent_dir)) != 0) return 1;
    struct stat ost;
    if (stat(out_bin, &ost) == 0 && S_ISDIR(ost.st_mode)) {
        fprintf(stderr, "Output path %s is a directory\n", out_bin);
        return 1;
    }
    if ((size_t)snprintf(g_stage_dir, sizeof(g_stage_dir), "%s/.bootstrap.XXXXXX", parent_dir) >= sizeof(g_stage_dir)) {
        fprintf(stderr, "Output path too long\n");
        return 1;
    }
    if (!mkdtemp(g_stage_dir)) {
        fprintf(stderr, "mkdtemp(%s) failed: %s\n", g_stage_dir, strerror(errno));
        return 1;
    }
    if ((size_t)snprintf(g_stage_p1, sizeof(g_stage_p1), "%s/stage1", g_stage_dir) >= sizeof(g_stage_p1) ||
        (size_t)snprintf(g_stage_p2, sizeof(g_stage_p2), "%s/stage2", g_stage_dir) >= sizeof(g_stage_p2) ||
        (size_t)snprintf(g_stage_p3, sizeof(g_stage_p3), "%s/stage3", g_stage_dir) >= sizeof(g_stage_p3)) {
        fprintf(stderr, "Staging path too long\n");
        rmdir(g_stage_dir);
        return 1;
    }
    g_stage_active = 1;
    atexit(bootstrap_atexit_cleanup);
    {
        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_handler = bootstrap_signal_handler;
        sigemptyset(&sa.sa_mask);
        sigaction(SIGINT, &sa, NULL);
        sigaction(SIGTERM, &sa, NULL);
    }
    const char *stage_dir = g_stage_dir;
    const char *stage1 = g_stage_p1, *stage2 = g_stage_p2, *stage3 = g_stage_p3;
    int rc = 1;
    uint8_t *s1_bytes = NULL;
    VM vm;
    vm_init(&vm, gc_stress);
    vm.pmap_jobs = pmap_jobs;
    if (!gc_stress) {
        vm.nursery_limit = (size_t)512u << 20;
        vm.major_limit = (size_t)1024u << 20;
        vm.max_minor = 64u;
    }
    char *bs_argv_fast[] = { (char *)"stage0_vm", (char *)"--no-typecheck", (char *)"--", (char *)"--compiler-host" };
    char *bs_argv_full[] = { (char *)"stage0_vm", (char *)"--", (char *)"--compiler-host" };
    if (verify_stage1) { vm.cli_argc = 3; vm.cli_argv = bs_argv_full; }
    else { vm.cli_argc = 4; vm.cli_argv = bs_argv_fast; }
    reg_builtin(&vm, "sys-argv", B_CLI_ARGS);
    printf("[Stage-0] Loading %s in C Stage-0 VM...\n", src_path);
    fflush(stdout);
    size_t src_len = 0;
    char *prog = read_whole_file(&vm, src_path, &src_len);
    Val forms = VAL_NIL;
    vm_run_source(&vm, prog, src_len, &forms);
    free(prog);
    root_push(&vm, forms);
    /* Promote loaded compiler AST/bytecode once so forked pmap workers share 100% old COW pages. */
    if (!gc_stress) gc_collect(&vm, true);
    double t_load = now_sec();
    int eff_jobs = s0_effective_jobs(&vm);
    printf("[Stage-0] Loaded in %.2fs; compiling Stage-1 (%s, jobs=%d) via %s (0 gcc/as/ld/libc after Stage-1)...\n",
           t_load - t0, verify_stage1 ? "full verify-stage1" : "fast seed", eff_jobs, entry_name);
    fflush(stdout);

    uint32_t entry_sym = intern_sym(&vm, entry_name);
    Val entry_fn = vm.globals[entry_sym];
    if (entry_fn == VAL_UNDEF) {
        fprintf(stderr, "Missing %s in %s\n", entry_name, src_path);
        vm_destroy(&vm);
        goto cleanup;
    }
    Val packed = vm_call(&vm, entry_fn, &forms, 1);
    root_push(&vm, packed);
    size_t s1_len = 0;
    s1_bytes = unpack_elf_packed(&vm, packed, &s1_len);
    double t_s1 = now_sec();
    size_t gc_cnt = vm.gc_count;
    size_t hwm = vm.frame_hwm;
    vm_destroy(&vm);

    bool wrote = write_all_file(stage1, s1_bytes, s1_len, 0755);
    free(s1_bytes);
    s1_bytes = NULL;
    if (!wrote) goto cleanup;
    printf("[Stage-1] Built %zu B in %.2fs (GCs=%zu, max call depth=%zu of %u)\n",
           s1_len, t_s1 - t0, gc_cnt, hwm, S0_MAX_EVAL_DEPTH);
    fflush(stdout);

    double t1 = now_sec();
    char *argv2[] = { (char *)stage1, "--call", (char *)entry_name, "--aln-file-arg", (char *)src_path,
                      "--out-elf", (char *)stage2, "--", "--compiler-host", NULL };
    if (run_child_exec(argv2) != 0) {
        fprintf(stderr, "Stage-1 -> Stage-2 native compile failed!\n");
        goto cleanup;
    }
    double t2 = now_sec();
    struct stat st2;
    size_t s2_sz = (stat(stage2, &st2) == 0) ? (size_t)st2.st_size : 0;
    printf("[Stage-2] Built %zu B in %.1f ms (native, 0 C / 0 Python!)\n",
           s2_sz, (t2 - t1) * 1000.0);
    fflush(stdout);

    if (verify_stage1) {
        size_t s12_sz = 0;
        char sha12[65];
        if (!compare_and_hash_files(stage1, stage2, &s12_sz, sha12)) {
            fprintf(stderr, "Stage-1 != Stage-2 mismatch: the VM-built compiler differs from the compiler it compiles (Stage-0 VM bug)!\n");
            goto cleanup;
        }
    }

    double t3a = now_sec();
    char *argv3[] = { (char *)stage2, "--call", (char *)entry_name, "--aln-file-arg", (char *)src_path,
                      "--out-elf", (char *)stage3, "--", "--compiler-host", NULL };
    if (run_child_exec(argv3) != 0) {
        fprintf(stderr, "Stage-2 -> Stage-3 native compile failed!\n");
        goto cleanup;
    }
    double t3b = now_sec();
    printf("[Stage-3] Built in %.1f ms (native, fixed-point check)\n", (t3b - t3a) * 1000.0);
    fflush(stdout);

    size_t final_sz = 0;
    char sha[65];
    if (!compare_and_hash_files(stage2, stage3, &final_sz, sha)) {
        fprintf(stderr, "Stage-2 != Stage-3 fixed-point mismatch!\n");
        goto cleanup;
    }

    if (rename(stage2, out_bin) != 0) {
        fprintf(stderr, "rename(%s -> %s) failed: %s\n", stage2, out_bin, strerror(errno));
        goto cleanup;
    }
    printf("[PASS] Exact %s fixed point: %s (%zu B, sha256=%s, total=%.2fs)\n",
           verify_stage1 ? "Stage-1 == Stage-2 == Stage-3" : "Stage-2 == Stage-3",
           out_bin, final_sz, sha, now_sec() - t0);
    rc = 0;

cleanup:
    unlink(stage1);
    unlink(stage2);
    unlink(stage3);
    rmdir(stage_dir);
    g_stage_active = 0;
    return rc;
}

/* =========================================================================
 * 16. Built-in Self-Test Suite (--self-test)
 * ========================================================================= */

/* Keep the mutated VM in the caller's scope, outside the C11 setjmp frame. */
static __attribute__((noinline)) bool s0_selftest_source_raises(VM *vm, const char *src) {
    TrapFrame tf;
    vm_trap_push(vm, &tf);
    if (setjmp(tf.env) == 0) {
        vm_run_source(vm, src, strlen(src), NULL);
        vm_trap_pop(vm, &tf);
        return false;
    }
    vm_trap_pop(vm, &tf);
    return true;
}

typedef struct { const char *src; const char *want; } S0RejCase;

static bool s0_st_rej(bool gc_stress, const char *tag, const S0RejCase *cs, size_t n, bool exact) {
    bool ok = true;
    for (size_t i = 0; i < n; i++) {
        VM v;
        vm_init(&v, gc_stress);
        if (!s0_selftest_source_raises(&v, cs[i].src)) {
            fprintf(stderr, "[stage0_vm --self-test] %s expected error for: %s\n", tag, cs[i].src);
            ok = false;
        } else if (cs[i].want && (exact ? strcmp(v.err_msg, cs[i].want) != 0 : !strstr(v.err_msg, cs[i].want))) {
            fprintf(stderr, "[stage0_vm --self-test] %s msg mismatch for %s: got '%s', want '%s'\n",
                    tag, cs[i].src, v.err_msg, cs[i].want);
            ok = false;
        }
        vm_destroy(&v);
    }
    return ok;
}

static bool s0_st_sexp(bool gc_stress, const char *tag, const char *src, size_t len, const char *want) {
    VM v;
    vm_init(&v, gc_stress);
    Val r = vm_run_source(&v, src, len, NULL);
    Val f = format_sexp_val(&v, r);
    bool ok = strcmp(((ObjStr *)as_obj(f))->data, want) == 0;
    if (!ok) fprintf(stderr, "[stage0_vm --self-test] %s FAILED: %s\n", tag, ((ObjStr *)as_obj(f))->data);
    vm_destroy(&v);
    return ok;
}

/* Exercise binary Val codec (all 14 wire tags, GC during deser, corrupt/non-serializable inputs),
   fork()-parallel pmap/pmap-vec (parity vs jobs=1, error ordering, serial fallback, nested pmap),
   nested xa-try, and OP_CALL vs OP_CALL_MV multi-value unwrapping. */
static __attribute__((noinline)) bool s0_selftest_pmap_and_codec(bool gc_stress) {
    volatile bool ok = true;
    /* 1. Direct C codec round-trip across every Val wire tag + DAG S0V_REF + GC inside s0_deser_val. */
    {
        VM a, b;
        vm_init(&a, false); vm_init(&b, false);
        uint32_t parent_nsyms = a.nsyms;
        static const char nul_sym[] = "nsym\0z";
        static const char nul_str[] = "ab\0cd";
        uint32_t sid_new = intern_sym_n(&a, nul_sym, sizeof(nul_sym) - 1u);
        Val m = a.empty_map;
        for (int i = 0; i < 70; i++) m = map_put_val(&a, (ObjMap *)as_obj(m), make_fix(i * 17 - 500), make_str_n(&a, nul_str, sizeof(nul_str) - 1u));
        Val nan0 = make_f64(&a, (double)NAN), nan1 = make_f64(&a, (double)NAN);
        m = map_put_val(&a, (ObjMap *)as_obj(m), nan0, make_fix(1));
        m = map_put_val(&a, (ObjMap *)as_obj(m), nan1, make_fix(2));
        Val m2 = map_put_val(&a, (ObjMap *)as_obj(m), make_fix(9999), make_fix(7));
        Val dag = alloc_pair(&a, make_fix(1), make_fix(2));
        for (int i = 0; i < 23; i++) dag = alloc_pair(&a, dag, dag);
        Val refs = make_vec_raw(&a, 16), i64v = make_i64vec_raw(&a, 3);
        for (int i = 0; i < 15; i++) ((ObjVec *)as_obj(refs))->elems[i] = alloc_pair(&a, make_fix(i), make_fix(i + 1));
        ((ObjVec *)as_obj(refs))->elems[15] = ((ObjVec *)as_obj(refs))->elems[11];
        ((ObjI64Vec *)as_obj(i64v))->elems[0] = make_fix(FX_MIN);
        ((ObjI64Vec *)as_obj(i64v))->elems[1] = make_fix(FX_MAX);
        ((ObjI64Vec *)as_obj(i64v))->elems[2] = int_from_u64(&a, 18446744073709551615ULL);
        Val big_neg = int_neg(&a, int_from_u64(&a, 18446744073709551615ULL));
        Val root = make_vec_raw(&a, 18); ObjVec *rv = (ObjVec *)as_obj(root);
        rv->elems[0] = VAL_NIL; rv->elems[1] = make_fix(0); rv->elems[2] = make_fix(FX_MIN); rv->elems[3] = make_fix(FX_MAX);
        rv->elems[4] = make_sym(a.sp_syms.t); rv->elems[5] = make_sym(sid_new); rv->elems[6] = make_builtin(B_ADD);
        rv->elems[7] = a.empty_str; rv->elems[8] = s0_byte_str(&a, 'Q');
        rv->elems[9] = make_str_n(&a, nul_str, sizeof(nul_str) - 1u);
        rv->elems[10] = big_neg; rv->elems[11] = make_f64(&a, -0.0); rv->elems[12] = make_f64(&a, (double)NAN);
        rv->elems[13] = alloc_pair(&a, make_fix(7), make_fix(9)); rv->elems[14] = i64v;
        rv->elems[15] = alloc_pair(&a, alloc_pair(&a, m, m2), alloc_pair(&a, dag, nan0));
        rv->elems[16] = alloc_pair(&a, make_str_n(&a, "Q", 1), make_str_n(&a, "Q", 1)); rv->elems[17] = refs;
        S0SerBuf sb = { NULL, 0, 0 };
        if (!s0_ser_val(&a, root, parent_nsyms, NULL, &sb) || sb.len > 4096u) ok = false;
        b.nursery_limit = 0;
        size_t gcs_before = b.gc_count;
        Val out = VAL_NIL;
        if (!ok || !s0_deser_val(&b, sb.data, sb.len, NULL, &out) || !is_obj_kind(out, OBJ_VEC) ||
            b.gc_count <= gcs_before) ok = false;
        if (ok) {
            ObjVec *ov = (ObjVec *)as_obj(out), *orefs = (ObjVec *)as_obj(ov->elems[17]);
            uint64_t nz = 0; memcpy(&nz, &((ObjF64 *)as_obj(ov->elems[11]))->d, 8);
            Val om = as_pair(as_pair(ov->elems[15])->car)->car, om2 = as_pair(as_pair(ov->elems[15])->car)->cdr;
            Val odag = as_pair(as_pair(ov->elems[15])->cdr)->car, onan0 = as_pair(as_pair(ov->elems[15])->cdr)->cdr;
            Val op1 = ov->elems[16], nleaf = VAL_NIL;
            /* Verify collision-leaf key identity order: nan0 stays first in its leaf. */
            Val cur = ((ObjMap *)as_obj(om))->root;
            uint64_t nh = lisp_hash(&b, onan0);
            for (uint32_t sh = 0; is_obj_kind(cur, OBJ_HBRANCH); sh += 5u) {
                ObjHBranch *br = (ObjHBranch *)as_obj(cur); uint32_t bit = 1u << ((nh >> sh) & 31u);
                cur = (br->bitmap & bit) ? br->children[__builtin_popcount(br->bitmap & (bit - 1u))] : VAL_NIL;
            }
            if (is_obj_kind(cur, OBJ_HLEAF)) nleaf = ((ObjHLeaf *)as_obj(cur))->kv[0];
            if (!is_nil(ov->elems[0]) || unbox_fix(ov->elems[2]) != FX_MIN || unbox_fix(ov->elems[3]) != FX_MAX ||
                !is_sym(ov->elems[5]) || b.syms[sym_id(ov->elems[5])].len != sizeof(nul_sym) - 1u ||
                memcmp(b.syms[sym_id(ov->elems[5])].name, nul_sym, sizeof(nul_sym) - 1u) != 0 ||
                !is_builtin(ov->elems[6]) || builtin_id(ov->elems[6]) != B_ADD ||
                ov->elems[7] != b.empty_str || ov->elems[8] != s0_byte_str(&b, 'Q') ||
                as_pair(op1)->car == as_pair(op1)->cdr || as_pair(op1)->car == ov->elems[8] ||
                as_pair(odag)->car != as_pair(odag)->cdr || orefs->elems[11] != orefs->elems[15] ||
                ((ObjStr *)as_obj(ov->elems[9]))->len != sizeof(nul_str) - 1u ||
                nz != (1ULL << 63) || !isnan(((ObjF64 *)as_obj(ov->elems[12]))->d) ||
                !is_pair(ov->elems[13]) || as_pair(ov->elems[13])->cdr != make_fix(9) ||
                ((ObjMap *)as_obj(om))->len != 72u || ((ObjMap *)as_obj(om2))->len != 73u || nleaf != onan0) ok = false;
        }
        S0SerBuf sb2 = { NULL, 0, 0 };
        if (s0_ser_val(&a, vm_run_source(&a, "(lambda (x) x)", 14, NULL), parent_nsyms, NULL, &sb2) ||
            s0_ser_val(&a, vm_run_source(&a, "(future 1)", 10, NULL), parent_nsyms, NULL, &sb2)) ok = false;
        Val pfm = a.empty_map;
        for (int i = 0; i < 128; i++) pfm = map_put_val(&a, (ObjMap *)as_obj(pfm), make_fix(i * 31), make_fix(i));
        size_t ar = a.root_top; root_push(&a, pfm); gc_collect(&a, true);
        S0ParentCtx lp; memset(&lp, 0, sizeof(lp));
        Val pfm2 = map_put_val(&a, (ObjMap *)as_obj(pfm), make_fix(999999), make_fix(42)); root_push(&a, pfm2);
        S0SerBuf sb3 = { NULL, 0, 0 }; Val pfout = VAL_NIL, pf_rt = ((ObjMap *)as_obj(pfm))->root, dummy = VAL_NIL;
        a.nursery_limit = 0;
        if (!s0_ser_val(&a, pfm2, a.nsyms, &lp, &sb3) || sb3.len > 600u ||
            !s0_deser_val(&a, sb3.data, sb3.len, &lp, &pfout) || !key_equal(&a, pfm2, pfout)) ok = false;
        if (ok && is_obj_kind(pf_rt, OBJ_HBRANCH) && is_obj_kind(((ObjMap *)as_obj(pfout))->root, OBJ_HBRANCH)) {
            ObjHBranch *b1 = (ObjHBranch *)as_obj(pf_rt), *b2 = (ObjHBranch *)as_obj(((ObjMap *)as_obj(pfout))->root);
            if (b1->children[0] != b2->children[0] && b1->children[1] != b2->children[1]) ok = false;
        }
        uint8_t bad_ph[9] = { S0V_PARENT_HAMT }, bad_p2[9] = { S0V_PARENT };
        memcpy(bad_ph + 1, &pf_rt, 8); memcpy(bad_p2 + 1, &pf_rt, 8);
        if (s0_deser_val(&a, bad_ph, 9, &lp, &dummy) || s0_deser_val(&a, bad_p2, 9, &lp, &dummy)) ok = false;
        a.root_top = ar; s0_pctx_free(&lp); free(sb3.data);
        static const uint8_t bad1[] = { 0xFF }, bad2[] = { S0V_FIX, 1, 2 };
        static const uint8_t bad3[] = { S0V_BIGINT, 1, 1, 0, 0, 0, 1, 0, 0, 0 };
        static const uint8_t bad4[] = { S0V_BIGINT, 1, 2, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0 };
        static const uint8_t bad5[] = { S0V_PARENT, 1, 0, 0, 0, 0, 0, 0, 0 }, bad6[] = { S0V_REF, 0, 0, 0, 0 };
        static const uint8_t bad7[] = { S0V_NIL, S0V_NIL }, bad8[] = { S0V_NIL, S0V_NIL, S0V_HLEAF, 1, 0, 0, 0 };
        static const uint8_t bad9[] = { S0V_NIL, S0V_NIL, S0V_NIL, S0V_NIL, S0V_HLEAF, 2, 0, 0, 0, S0V_MAP, 2, 0, 0, 0 };
        static const uint8_t bad10[] = { S0V_NIL, S0V_NIL, S0V_HLEAF, 1, 0, 0, 0, S0V_HBRANCH, 65, 1, 0, 0, 0, S0V_MAP, 1, 0, 0, 0 };
        static const uint8_t bad11[] = { S0V_NIL, S0V_NIL, S0V_HLEAF, 1, 0, 0, 0, S0V_MAP, 2, 0, 0, 0 };
        static const struct { const uint8_t *p; size_t n; } bads[] = {
            {NULL,0}, {bad1,sizeof(bad1)}, {bad2,sizeof(bad2)}, {bad3,sizeof(bad3)}, {bad4,sizeof(bad4)},
            {bad5,sizeof(bad5)}, {bad6,sizeof(bad6)}, {bad7,sizeof(bad7)}, {bad8,sizeof(bad8)},
            {bad9,sizeof(bad9)}, {bad10,sizeof(bad10)}, {bad11,sizeof(bad11)}
        };
        for (size_t bi = 0; bi < sizeof(bads) / sizeof(bads[0]); bi++)
            if (s0_deser_val(&b, bads[bi].p, bads[bi].n, NULL, &dummy)) ok = false;
        /* NaN memo regression: shallow BFS lookahead, wrapped 3u->1u upgrade, O(1) shared map/Pair retention. */
        size_t rs = b.root_top; Val tr = VAL_NIL;
        for (int i = 0; i < 256; i++) { root_push(&b, tr); tr = alloc_pair(&b, make_fix(i), tr); b.root_top--; }
        root_push(&b, tr);
        Val sm = map_put_val(&b, (ObjMap *)as_obj(b.empty_map), make_fix(1), tr); root_push(&b, sm);
        Val dm = b.empty_map; root_push(&b, dm);
        for (int i = 0; i < 32; i++) { dm = map_put_val(&b, (ObjMap *)as_obj(dm), make_fix(i), make_fix(i)); b.roots[b.root_top - 1u] = dm; }
        gc_collect(&b, true);
        Val wb = alloc_pair(&b, make_fix(1), dm); root_push(&b, wb);
        Val fn = make_f64(&b, (double)NAN); root_push(&b, fn);
        Val nv = make_vec_raw(&b, 1); ((ObjVec *)as_obj(nv))->elems[0] = fn; root_push(&b, nv);
        Val dnv = nv, dnv2 = nv;
        for (int i = 0; i < 70; i++) { root_push(&b, dnv); dnv = alloc_pair(&b, make_fix(i), dnv); b.root_top--; }
        root_push(&b, dnv);
        for (int i = 0; i < 70; i++) { root_push(&b, dnv2); dnv2 = alloc_pair(&b, make_fix(i + 100), dnv2); b.root_top--; }
        root_push(&b, dnv2);
        Val sh1 = alloc_pair(&b, sm, nv); root_push(&b, sh1); Val sh2 = alloc_pair(&b, nv, sm); root_push(&b, sh2);
        Val w1 = alloc_pair(&b, wb, dnv); root_push(&b, w1); Val w2 = alloc_pair(&b, nv, wb); root_push(&b, w2);
        Val ks[64];
        for (int k = 0; k < 64; k++) { Val ip = alloc_pair(&b, make_fix(k), dnv2); root_push(&b, ip); ks[k] = alloc_pair(&b, sm, ip); b.roots[b.root_top - 1u] = ks[k]; }
        Val dm2 = map_put_val(&b, (ObjMap *)as_obj(dm), make_fix(31), nv); root_push(&b, dm2);
        Val dnv3 = nv;
        for (int i = 0; i < 70; i++) { root_push(&b, dnv3); dnv3 = alloc_pair(&b, make_fix(i + 200), dnv3); b.root_top--; }
        root_push(&b, dnv3);
        Val wb2 = alloc_pair(&b, make_fix(1), dm2); root_push(&b, wb2);
        Val w2d = alloc_pair(&b, wb2, dnv3); root_push(&b, w2d);
        Val w2q = alloc_pair(&b, make_fix(0), wb2); root_push(&b, w2q);
        S0ParentCtx pc; memset(&pc, 0, sizeof(pc)); pc.nan_major_gc = b.major_gc_count;
        ValMemo nm = { NULL, NULL, 0, 0 }, nm2 = { NULL, NULL, 0, 0 }; Val mv = 0;
        if (!s0_val_has_nan_memo(&b, sh1, &nm, &pc) || !s0_val_has_nan_memo(&b, sh2, &nm, &pc) || vmemo_get(&pc.pf_nan_memo, sm, &mv)) ok = false;
        if (!s0_val_has_nan_memo(&b, w1, &nm, &pc) || !s0_val_has_nan_memo(&b, w2, &nm, &pc) ||
            !vmemo_get(&nm, wb, &mv) || mv != 3u || vmemo_get(&pc.pf_nan_memo, dm, &mv)) ok = false;
        if (s0_val_has_nan_memo(&b, wb, &nm, &pc) || !vmemo_get(&nm, wb, &mv) || mv != 1u ||
            !vmemo_get(&pc.pf_nan_memo, dm, &mv) || mv != 1u) ok = false;
        if (!s0_val_has_nan_memo(&b, w2d, &nm, &pc) || !vmemo_get(&nm, wb2, &mv) || mv != 3u ||
            !s0_val_has_nan_memo(&b, w2q, &nm, &pc)) ok = false;
        if (!s0_val_has_nan_memo(&b, ks[0], &nm, &pc) || !vmemo_get(&pc.pf_nan_memo, sm, &mv) || mv != 1u ||
            !vmemo_get(&pc.pf_nan_memo, tr, &mv) || mv != 1u) ok = false;
        size_t pf0 = pc.pf_nan_memo.n, nm0 = nm.n;
        for (int k = 1; k < 64; k++) if (!s0_val_has_nan_memo(&b, ks[k], &nm, &pc)) ok = false;
        if (pc.pf_nan_memo.n != pf0 || nm.n != nm0 + 63u * 2u || s0_val_has_nan_memo(&b, tr, &nm2, &pc) || pc.pf_nan_memo.n != pf0) ok = false;
        free(nm.keys); free(nm.vals); free(nm2.keys); free(nm2.vals); s0_pctx_free(&pc); b.root_top = rs;
        free(sb.data); free(sb2.data);
        /* Verify vm_clone_val & binary codec preserve OBJ_VTREE sharing, lockstep i64v_cmp works on late edits,
           make_i64vec_fill charges max(logical, phys), and i64-vec-from-list checks budget before growing roots. */
        {
            Val bi = int_from_u64(&a, UINT64_C(1) << 62); bi = int_add(&a, bi, bi);
            Val v1 = make_i64vec_fill(&a, 65536u, bi); root_push(&a, v1);
            Val v2 = i64v_set_val(&a, v1, 32768u, make_fix(99)); root_push(&a, v2);
            Val v3 = i64v_set_val(&a, v1, 65535u, make_fix(7)); root_push(&a, v3);
            if (i64v_cmp((ObjI64Vec *)as_obj(v1), (ObjI64Vec *)as_obj(v1)) != 0 ||
                i64v_cmp((ObjI64Vec *)as_obj(v1), (ObjI64Vec *)as_obj(v3)) <= 0 ||
                i64v_cmp((ObjI64Vec *)as_obj(v3), (ObjI64Vec *)as_obj(v1)) >= 0) ok = false;
            Val pr = alloc_pair(&a, v1, v2); root_push(&a, pr);
            b.mem_limit = (1u << 30); size_t yb0 = b.total_alloc_bytes; Val cloned = VAL_NIL; char cerr[64];
            if (!vm_clone_val(&b, &a, pr, &cloned, cerr, sizeof(cerr)) || b.total_alloc_bytes == yb0 || b.total_alloc_bytes - yb0 >= 16384u ||
                !is_pair(cloned) || !is_obj_kind(as_pair(cloned)->car, OBJ_I64VEC) ||
                !is_obj_kind(as_pair(cloned)->cdr, OBJ_I64VEC) ||
                i64v_get((ObjI64Vec *)as_obj(as_pair(cloned)->cdr), 32768u) != make_fix(99)) ok = false;
            root_push(&b, cloned);
            S0SerBuf sbv = { NULL, 0, 0 }; Val dpr = VAL_NIL; size_t yb1 = b.total_alloc_bytes;
            if (!s0_ser_val(&a, pr, a.nsyms, NULL, &sbv) || sbv.len >= 4096u ||
                !s0_deser_val(&b, sbv.data, sbv.len, NULL, &dpr) || b.total_alloc_bytes == yb1 || b.total_alloc_bytes - yb1 >= 16384u ||
                !is_pair(dpr) || i64v_cmp((ObjI64Vec *)as_obj(as_pair(dpr)->car), (ObjI64Vec *)as_obj(as_pair(cloned)->car)) != 0 ||
                i64v_cmp((ObjI64Vec *)as_obj(as_pair(dpr)->cdr), (ObjI64Vec *)as_obj(as_pair(cloned)->cdr)) != 0) ok = false;
            root_push(&b, dpr);
            /* Reject bare S0V_VTREE and malformed S0V_I64VEC_TRIE frames. */
            uint8_t bad_vt[] = { S0V_FIX, 1, 0, 0, 0, 0, 0, 0, 0, S0V_VTREE, 0, 1 };
            uint8_t bad_tr[] = { S0V_FIX, 1, 0, 0, 0, 0, 0, 0, 0, S0V_VTREE, 0, 1, S0V_I64VEC_TRIE, 33, 0, 0, 0, 5 };
            Val ign = VAL_NIL;
            if (s0_deser_val(&b, bad_vt, sizeof(bad_vt), NULL, &ign) || s0_deser_val(&b, bad_tr, sizeof(bad_tr), NULL, &ign)) ok = false;
            /* Also verify S0V_PARENT_VTREE & S0V_PARENT (object + pair slot) reject post-fork & reused slots. */
            Val pre_p = alloc_pair(&b, make_fix(11), make_fix(22)); root_push(&b, pre_p);
            Val dead_p = alloc_pair(&b, make_fix(33), make_fix(44)); size_t dead_slot = b.root_top; root_push(&b, dead_p);
            Val dead_vt = vtree_fill(&b, 32u, make_fix(8)); size_t dead_vslot = b.root_top; root_push(&b, dead_vt);
            gc_collect(&b, true);
            S0ParentCtx pcv; memset(&pcv, 0, sizeof(pcv));
            s0_pctx_ensure_objs(&b, &pcv);
            Val post_vt = vtree_fill(&b, 32u, make_fix(6)); root_push(&b, post_vt);
            Val post_st = make_str(&b, "post-fork"); root_push(&b, post_st);
            Val post_p = alloc_pair(&b, make_fix(55), make_fix(66)); root_push(&b, post_p);
            Val pre_lf = ((ObjVTree *)as_obj(((ObjVTree *)as_obj(((ObjVTree *)as_obj(((ObjI64Vec *)as_obj(as_pair(dpr)->car))->root))->slots[0]))->slots[0]))->slots[0];
            uint8_t pf_tr[30] = { S0V_PARENT_VTREE, 0,0,0,0,0,0,0,0, S0V_FIX, 7,0,0,0,0,0,0,0, S0V_VTREE, 0, 1, S0V_VTREE, 5, 2, S0V_I64VEC_TRIE, 33,0,0,0, 5 };
            uint8_t pf_st[9], pf_pr[9]; pf_st[0] = S0V_PARENT; memcpy(pf_st + 1, &post_st, 8);
            pf_pr[0] = S0V_PARENT; memcpy(pf_pr + 1, &pre_p, 8);
            memcpy(pf_tr + 1, &pre_lf, 8);
            if (!s0_deser_val(&b, pf_tr, sizeof(pf_tr), &pcv, &ign) || !is_obj_kind(ign, OBJ_I64VEC) ||
                !s0_deser_val(&b, pf_pr, sizeof(pf_pr), &pcv, &ign) || ign != pre_p) ok = false;
            memcpy(pf_tr + 1, &post_vt, 8); memcpy(pf_pr + 1, &post_p, 8);
            if (s0_deser_val(&b, pf_tr, sizeof(pf_tr), &pcv, &ign) || s0_deser_val(&b, pf_st, sizeof(pf_st), &pcv, &ign) ||
                s0_deser_val(&b, pf_pr, sizeof(pf_pr), &pcv, &ign)) ok = false;
            gc_collect(&b, false);
            if (s0_deser_val(&b, pf_pr, sizeof(pf_pr), &pcv, &ign)) ok = false;
            b.roots[dead_slot] = VAL_NIL; b.roots[dead_vslot] = VAL_NIL;
            gc_collect(&b, true);
            Val reuse_p = alloc_pair(&b, make_fix(77), make_fix(88)); b.roots[dead_slot] = reuse_p;
            Val reuse_vt = vtree_fill(&b, 32u, make_fix(9)); b.roots[dead_vslot] = reuse_vt;
            gc_collect(&b, true);
            uint8_t pf_rp[9]; pf_rp[0] = S0V_PARENT; memcpy(pf_rp + 1, &reuse_p, 8);
            if (reuse_p != dead_p || reuse_vt != dead_vt || as_obj(post_vt)->old != 1 || as_obj(post_st)->old != 1 ||
                s0_deser_val(&b, pf_tr, sizeof(pf_tr), &pcv, &ign) || s0_deser_val(&b, pf_st, sizeof(pf_st), &pcv, &ign) ||
                s0_deser_val(&b, pf_pr, sizeof(pf_pr), &pcv, &ign) || s0_deser_val(&b, pf_rp, sizeof(pf_rp), &pcv, &ign)) ok = false;
            memcpy(pf_tr + 1, &reuse_vt, 8);
            if (s0_deser_val(&b, pf_tr, sizeof(pf_tr), &pcv, &ign)) ok = false;
            memcpy(pf_tr + 1, &pre_lf, 8); memcpy(pf_pr + 1, &pre_p, 8);
            if (!s0_deser_val(&b, pf_tr, sizeof(pf_tr), &pcv, &ign) || !is_obj_kind(ign, OBJ_I64VEC) ||
                !s0_deser_val(&b, pf_pr, sizeof(pf_pr), &pcv, &ign) || ign != pre_p) ok = false;
            Val v2p = i64v_set_val(&b, as_pair(dpr)->car, 32768u, make_fix(123)); root_push(&b, v2p);
            S0SerBuf sbv2 = { NULL, 0, 0 }; Val dv2p = VAL_NIL; size_t yb2 = b.total_alloc_bytes;
            if (!s0_ser_val(&b, v2p, b.nsyms, &pcv, &sbv2) || sbv2.len >= 2048u ||
                !s0_deser_val(&b, sbv2.data, sbv2.len, &pcv, &dv2p) || b.total_alloc_bytes == yb2 || b.total_alloc_bytes - yb2 >= 4096u ||
                !is_obj_kind(dv2p, OBJ_I64VEC) || i64v_cmp((ObjI64Vec *)as_obj(v2p), (ObjI64Vec *)as_obj(dv2p)) != 0) ok = false;
            b.mem_limit = 0; free(sbv2.data); s0_pctx_free(&pcv); b.root_top -= 9u;
            free(sbv.data);
            Val bigl = VAL_NIL; for (int i = 0; i < 4096; i++) bigl = alloc_pair(&a, make_fix(i), bigl);
            size_t rcap0 = a.root_cap, ab0 = a.total_alloc_bytes;
            a.mem_limit = a.total_alloc_bytes + 4096u;
            TrapFrame tf; vm_trap_push(&a, &tf);
            if (setjmp(tf.env) == 0) { call_builtin(&a, B_I64V_FROM_LIST, &bigl, 1); vm_trap_pop(&a, &tf); ok = false; }
            else { vm_trap_pop(&a, &tf); if (a.root_cap != rcap0) ok = false; }
            a.mem_limit = a.total_alloc_bytes + 600u;
            vm_trap_push(&a, &tf);
            if (setjmp(tf.env) == 0) {
                Val mv = make_i64vec_fill(&a, 64u, make_fix(7));
                vm_trap_pop(&a, &tf);
                if (a.total_alloc_bytes - ab0 > 600u || i64v_get((ObjI64Vec *)as_obj(mv), 63u) != make_fix(7)) ok = false;
            } else { vm_trap_pop(&a, &tf); ok = false; }
            a.mem_limit = 0;
        }
        vm_destroy(&a); vm_destroy(&b);
    }
    /* 2. Parallel pmap/pmap-vec parity (jobs=8 vs jobs=1), identity, DAG, error cancel, impure fallback, VM audits. */
    {
        static const char par_src[] =
            "(def mk-range (n acc) (if (<= n 0) acc (mk-range (- n 1) (cons (- n 1) acc))))\n"
            "(def mk-dag (n d) (if (<= n 0) d (mk-dag (- n 1) (cons d d))))\n"
            "(def spin () (spin))\n"
            "(def mk-item (i)\n"
            "  (list i (sym (cat \"psym-\" (str i))) (+ 1152921504606846976 i)\n"
            "        (i64-vec-from-list (list i (- 0 i))) (if (= (mod i 3) 0) \"\" (bytes-byte (+ 65 (mod i 26))))\n"
            "        (put (put (map) 'k i) \"s\" (list i (f64 (if (= i 0) \"-0.0\" \"1.5\"))))\n"
            "        (pmap-vec (lambda (j) (+ (* i 10) j)) #(0 1 2 3))))\n"
            "(def mv2 (x) (values x (if x (+ x 10) 99)))\n"
            "(def vec->list (v i acc) (if (< i 0) acc (vec->list v (- i 1) (cons (at v i) acc))))\n"
            "(def imp-x () 0)\n"
            "(def imp-step (i) (let ((n (+ (imp-x) 1))) (def imp-x () n) n))\n"
            "(let* ((xs (mk-range 32 nil))\n"
            "       (v (apply vec xs))\n"
            "       (r-vec (pmap-vec mk-item v))\n"
            "       (r-lst (pmap mk-item xs))\n"
            "       (k-par (cons 'p 'q))\n"
            "       (r-id (pmap-vec (lambda (i) (let ((d (mk-dag 22 i))) (list k-par d (eq (car d) (cdr d)) (str 'psym-eq)))) #(0 1 2 3)))\n"
            "       (r-nan (pmap-vec (lambda (i) (let* ((a (f64 \"nan\")) (b (f64 \"nan\")) (va (apply vec (mk-range 19 (list a)))) (vb (apply vec (mk-range 19 (list b)))))\n"
            "                                       (vec (map a 1 b 2 (cons (cons 1 v) (vec a)) 3 (cons (cons 1 v) (vec b)) 4 (mk-range 180 va) 5 (mk-range 180 vb) 6) a))) #(0 1 2 3)))\n"
            "       (e-f64s (xa-try (lambda () (f64->str 'bad))))\n"
            "       (e-seqa (xa-try (lambda () (string-eq-at \"ab\" 'bad 'bad2))))\n"
            "       (pf-f (future (+ 40 2)))\n"
            "       (pf-fr (pmap-vec (lambda (i) (+ i (force pf-f))) #(0 1 2 3)))\n"
            "       (c1 (lambda () 1)) (c2 (lambda () 2))\n"
            "       (c-hash (pmap-vec (lambda (i) (if (= i 0) (len (map c2 1 c1 2)) i)) #(0 1 2 3)))\n"
            "       (c-fresh (pmap-vec (lambda (i) (let ((fa (lambda () 1)) (fb (lambda () 2))) (map-fold (lambda (acc k v) (cons (funcall k) acc)) nil (map fa 1 fb 2)))) #(0 1 2 3)))\n"
            "       (c-first (funcall (car (map-keys (map c1 1 c2 2)))))\n"
            "       (e-ord (xa-try (lambda () (pmap-vec (lambda (i) (if (or (= i 2) (= i 5) (= i 11)) (error (cat \"boom-\" (str i))) i)) v))))\n"
            "       (e-can (xa-try (lambda () (pmap-vec (lambda (i) (if (= i 0) (error \"zero\") (spin))) #(0 1 2 3)))))\n"
            "       (imp-r (pmap-vec (lambda (i) (imp-step i)) #(0 1 2 3)))\n"
            "       (clov (pmap-vec (lambda (i) (if (= i 3) (lambda (z) (+ z 100)) i)) v))\n"
            "       (cr (catch-return (pmap-vec (lambda (i) (if (= i 4) (return-val 'escaped) i)) v)))\n"
            "       (nt1 (xa-try (lambda () (xa-try (lambda () 42)))))\n"
            "       (nt2 (xa-try (lambda () (xa-try (lambda () (error \"inner-e\"))))))\n"
            "       (nt3 (xa-try (lambda () (xa-jit-sandbox '((def f () 1)) \"f\" '() \"none\" 65536 100))))\n"
            "       (nan-v (f64 \"nan\"))\n"
            "       (nan-cmp (list (>= nan-v 1) (>= 1 nan-v) (<= nan-v 1) (< nan-v 1) (> nan-v 1) (= nan-v nan-v)))\n"
            "       (sh-mv (mv-let (a b) (fxshl 1 1152921504606846977) (list a b)))\n"
            "       (sb-mg (xa-jit-sandbox '((def f () (list (funcall map-get (map) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20))\n"
            "                                                (apply map-has (list (map) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20))))))\n"
            "                              \"f\" '() \"none\" 1000000 18))\n"
            "       (iv0 (i64-vec-make 1057 3))\n"
            "       (iv1 (i64-vec-set (i64-vec-set (i64-vec-set iv0 0 1152921504606846977) 32 77) 1024 88))\n"
            "       (iv-fl (i64-vec-from-list (mk-range 65 nil)))\n"
            "       (iv-par (pmap-vec (lambda (i) (let ((u (i64-vec-set iv1 (+ 1020 i) (+ 500 i)))) (list (i64-vec-ref u 0) (i64-vec-ref u -1) (i64-vec-ref iv1 (+ 1020 i)) (i64-vec-sum u) (i64-vec-ref iv-fl 64)))) #(0 1 2 3)))\n"
            "       (iv-ord (list (equal iv0 (i64-vec-make 1057 3)) (equal iv0 iv1) (len (map iv0 1 iv1 2)) (pfold (lambda (x) x) (lambda (a b) (+ a b)) 0 iv-fl)\n"
            "                     (eq (string-downcase (str 'abc)) (str 'abc)) (equal (string-downcase \"AbC\") \"abc\")))\n"
            "       (mv-ok (list (let ((a (mv2 7))) a) (funcall mv2 8) (apply mv2 '(9))\n"
            "                    (bind (p q) (funcall mv2 3) (list p q)) (mv-let (p q) (apply mv2 '(4)) (list p q))\n"
            "                    (if (mv2 nil) 'bad 'ok))))\n"
            "  (list (equal (vec->list r-vec (- (len r-vec) 1) nil) r-lst) (len r-vec) (at r-vec 7)\n"
            "        (eq (car (at r-id 0)) k-par) (eq (car (cadr (at r-id 1))) (cdr (cadr (at r-id 1))))\n"
            "        (eq (nth 3 (at r-id 0)) (nth 3 (at r-id 1))) (eq (nth 3 (at r-id 0)) (str 'psym-eq))\n"
            "        (eq (car (map-keys (at (at r-nan 0) 0))) (at (at r-nan 0) 1)) e-f64s e-seqa pf-fr c-hash c-fresh c-first\n"
            "        e-ord e-can imp-r (imp-x) (funcall (at clov 3) 23) (at clov 4) cr nt1 nt2 nt3 nan-cmp sh-mv sb-mg iv-par iv-ord mv-ok))\n";
        VM v1, v8;
        vm_init(&v1, gc_stress); vm_init(&v8, gc_stress);
        v1.pmap_jobs = 1; v8.pmap_jobs = 8;
        Val r1 = vm_run_source(&v1, par_src, sizeof(par_src) - 1u, NULL);
        Val r8 = vm_run_source(&v8, par_src, sizeof(par_src) - 1u, NULL);
        const char *s1 = ((ObjStr *)as_obj(format_sexp_val(&v1, r1)))->data;
        const char *s8 = ((ObjStr *)as_obj(format_sexp_val(&v8, r8)))->data;
        if (strcmp(s1, s8) != 0 || !strstr(s8, "#(err \"boom-2\")") || !strstr(s8, "#(err \"zero\")") ||
            !strstr(s8, "#(err \"string-eq-at expects integer\")") || !strstr(s8, "#(err \"f64->str expects number\")") ||
            !strstr(s8, "#(1 2 3 4) 4") || !strstr(s8, "(nil nil nil nil nil nil) (2 nil) #(ok (nil nil))") ||
            !strstr(s8, "#(ok #(ok 42))") || !strstr(s8, "#(ok #(err \"inner-e\"))") ||
            !strstr(s8, "#(err \"Nested sandbox calls are not allowed\")") ||
            !strstr(s8, "(t nil 2 2080 t t)") ||
            !strstr(s8, "(7 8 9 (3 13) (4 14) ok)")) {
            fprintf(stderr, "[stage0_vm --self-test] pmap/codec parity FAILED\n  j1=%s\n  j8=%s\n", s1, s8);
            ok = false;
        }
        vm_destroy(&v1); vm_destroy(&v8);
        /* 3. Redefined-builtin FAST_FALLBACK single-value unwrap & head-before-args order (H4/H7). */
        static const char redef_src[] =
            "(def f-val (x) (values (car x)))\n"
            "(def f-qq (x) `,(car x))\n"
            "(def f-if (x) (values (if nil 0 (car x))))\n"
            "(def f-peep (x y) (list (car x) (cdr x) (pairp x) (null x) (eq x 'k) (equal x \"s\") (fx= y 7) (vec-ref x 0) (list (car x) (cdr x))))\n"
            "(def r-ord () (len (progn (def len (x) (values 42 99)) (list 1))))\n"
            "(let ((r-ord-v (r-ord)))\n"
            "  (def car (x) (values x 99)) (def cdr (x) (+ x 1)) (def pairp (x) 'pp) (def null (x) 'nn)\n"
            "  (def eq (a b) 'eqr) (def equal (a b) 'eqlr) (def fx= (a b) 'fxeqr) (def vec-ref (v i) (+ v i))\n"
            "  (list r-ord-v (mv-let (a b) (f-val 1) (list a b)) (mv-let (a b) (f-qq 2) (list a b))\n"
            "        (mv-let (a b) (f-if 3) (list a b)) (f-peep 10 7)))\n";
        if (!s0_st_sexp(gc_stress, "redef-mv-ord", redef_src, sizeof(redef_src) - 1u,
                        "(1 (1 nil) (2 nil) (3 nil) (10 11 pp nn eqr eqlr fxeqr 10 (10 11)))")) ok = false;
    }
    return ok;
}

/* Exercise minor collections at every safepoint (unlike --gc-stress, which
   always performs a full trace). Future and pmap owners can be promoted
   while their callbacks run and must remember the new heap references. */
static __attribute__((noinline)) bool s0_selftest_generations(void) {
    static const char src[] =
        "(def gen-id (x) x)\n"
        "(def gen-box (x) (gen-id x) (list (cat \"n\" (str x))))\n"
        "(def gen-fail () (gen-id 0) (error \"cached-error\"))\n"
        "(def gen-f () (future (gen-box 42)))\n"
        "(def gen-e () (future (gen-fail)))\n"
        "(def gen-force (x) (force x))\n"
        "(let* ((f (gen-f)) (e (gen-e)))\n"
        "  (gen-force f)\n"
        "  (xa-try (lambda () (gen-force e)))\n"
        "  (gen-id 0)\n"
        "  (list (gen-force f) (xa-try (lambda () (gen-force e)))\n"
        "        (pmap gen-box '(1 2 3)) (pmap-vec gen-box #(4 5 6))))";
    static const char want[] = "((\"n42\") #(err \"cached-error\") ((\"n1\") (\"n2\") (\"n3\")) #((\"n4\") (\"n5\") (\"n6\")))";
    VM vm;
    vm_init(&vm, false);
    vm.nursery_limit = 0;
    Val result = vm_run_source(&vm, src, sizeof(src) - 1u, NULL);
    Val printed = format_sexp_val(&vm, result);
    bool ok = vm.gc_count > S0_MAX_MINOR_COUNT && strcmp(((ObjStr *)as_obj(printed))->data, want) == 0;

    /* Reach a second pair slab, traverse old-to-old links through both
       generations, then prove a major reclaims them for repeated reuse. */
    uint32_t n = PAIR_SLAB_CAP + 64u;
    Val list = VAL_NIL;
    for (uint32_t i = 0; i < n; i++) list = alloc_pair(&vm, make_fix(i), list);
    size_t slab_count = vm.npair_slabs;
    size_t saved = vm.root_top;
    root_push(&vm, list);
    gc_collect(&vm, false);
    gc_collect(&vm, true);
    for (uint32_t i = n; i > 0; i--) {
        if (!is_pair(list) || as_pair(list)->car != make_fix(i - 1u)) { ok = false; break; }
        list = as_pair(list)->cdr;
    }
    ok = ok && is_nil(list) && slab_count >= 2;
    vm.root_top = saved;
    gc_collect(&vm, false); /* old reachable set is intentionally not traced/swept */
    gc_collect(&vm, true);
    for (uint32_t i = 0; i < n; i++) list = alloc_pair(&vm, make_fix(i), list);
    ok = ok && vm.npair_slabs == slab_count;
    vm_destroy(&vm);
    return ok;
}

/* What the two worker-heap tests demand, in their own numbers: a changed S0_WORKER_* must not move the goal. */
#define S0_ST_MIB ((size_t)1u << 20)
#define S0_ST_LIMIT (64u * S0_ST_MIB)
#define S0_ST_WORKER "[stage0_vm --self-test] worker heap: "

/* Allocates a small string that the collector counts as `bytes`, so the limit rule can be tested on
   gigabytes of heap that take almost no memory. The real block is above the pool size and thus malloc'd. */
static Val s0_st_counted_obj(VM *vm, size_t bytes) {
    size_t real = OBJ_POOL_MAX + 1u;
    ObjStr *s = alloc_obj(vm, OBJ_STR, real);
    s->len = 0; s->hash = 0; s->has_hash = 0; s->data[0] = '\0';
    s->h.alloc_bytes = bytes;
    vm->young_bytes += bytes - real;
    return make_obj_val(s);
}

/* The rule by which a pmap worker collects, checked in this process on a VM put into worker state. Nothing but
   the counted objects is allocated, so every number below is exact. */
static __attribute__((noinline)) bool s0_selftest_worker_limit(void) {
    const size_t big = 4u * S0_ST_MIB;
    VM vm;
    vm_init(&vm, false);
    gc_collect(&vm, true);
    gc_enter_worker(&vm);
    bool ok = true;
    /* The nursery is 1 MiB: of objects of 64 KiB the 16th starts a collection, and none before it. */
    size_t gcs = vm.gc_count;
    for (int i = 1; i <= 16; i++) {
        (void)s0_st_counted_obj(&vm, S0_ST_MIB / 16u); gc_safepoint(&vm);
        if (vm.gc_count - gcs != (i == 16 ? 1u : 0u)) { fprintf(stderr, S0_ST_WORKER "the nursery is not 1 MiB: %zu collections after %d * 64 KiB\n", vm.gc_count - gcs, i); ok = false; break; }
    }
    /* 1 GiB of live data in steps of one nursery: a major when young and old bytes together reach 64 MiB, and
       again at 128, 256, 512 and 1024 MiB, because the limit doubles with what survives. Bytes in the nursery
       count, or each major would come one step late. */
    size_t base = vm.root_top, majors = vm.major_gc_count, want = 0;
    for (size_t i = 1; i <= 1024u; i++) {
        root_push(&vm, s0_st_counted_obj(&vm, S0_ST_MIB)); gc_safepoint(&vm);
        if (i >= 64u && (i & (i - 1u)) == 0) want++;
        if (vm.major_gc_count - majors != want) {
            fprintf(stderr, S0_ST_WORKER "the limit does not follow a live heap: %zu majors at %zu MiB, want %zu\n", vm.major_gc_count - majors, i, want);
            ok = false; break;
        }
    }
    /* That heap dies. Each object is dropped for the next one, but it was live at one safepoint and so got
       old. The next major brings the limit back down to 64 MiB. */
    vm.root_top = base;
    root_push(&vm, VAL_NIL);
    for (size_t i = 0, n = vm.major_limit / big + 1u; i < n; i++) { vm.roots[base] = s0_st_counted_obj(&vm, big); gc_safepoint(&vm); }
    if (vm.major_limit != S0_ST_LIMIT) { fprintf(stderr, S0_ST_WORKER "the limit does not come back down: %zu\n", vm.major_limit); ok = false; }
    /* From then on 2 GiB of such garbage pass through a heap that never holds more than those 64 MiB. */
    vm.roots[base] = VAL_NIL;
    gc_collect(&vm, true);
    vm.peak_bytes = 0;
    for (int i = 0; i < 512; i++) { vm.roots[base] = s0_st_counted_obj(&vm, big); gc_safepoint(&vm); }
    if (vm.peak_bytes != S0_ST_LIMIT) { fprintf(stderr, S0_ST_WORKER "garbage is not bounded: peak %zu, want %zu\n", vm.peak_bytes, S0_ST_LIMIT); ok = false; }
    vm_destroy(&vm);
    return ok;
}

/* The four-worker test below. A worker may hold its 64 MiB limit, one vector, one nursery and a little. */
enum { S0_ST_WORKERS = 4, S0_ST_ITEMS = 8, S0_ST_SECONDS = 60, S0_ST_PASS = 0, S0_ST_FAIL = 1, S0_ST_SKIP = 77 };
#define S0_ST_VEC_BYTES ((size_t)900000u * sizeof(Val))
#define S0_ST_PEAK_MAX (S0_ST_LIMIT + S0_ST_VEC_BYTES + 2u * S0_ST_MIB)
#define S0_ST_WORKER_NEED (S0_ST_PEAK_MAX + 16u * S0_ST_MIB)

static void s0_st_time_limit(int sig) {
    static const char msg[] = S0_ST_WORKER "time limit reached, killing the test and its workers\n";
    (void)sig;
    ssize_t w = write(STDERR_FILENO, msg, sizeof(msg) - 1u); (void)w;
    kill(0, SIGKILL); /* the process group that s0_st_isolated_child leads: only itself and its workers */
}

/* Only a lack of memory or processes is a reason to skip: for the first fork of the test or for its probes. */
static int s0_st_no_resource(const char *call, int err) {
    bool skip = err == ENOMEM || err == EAGAIN;
    if (skip) printf("[SKIP] stage0_vm four-worker heap test: %s: %s\n", call, strerror(err));
    else fprintf(stderr, S0_ST_WORKER "%s: %s\n", call, strerror(err));
    fflush(stdout);
    return skip ? S0_ST_SKIP : S0_ST_FAIL;
}

/* Asks the machine for what the test needs before any code under test runs: four processes at one time, each
   with the memory of one worker, written to. After this has passed, nothing is skipped any more. */
static int s0_st_probe_resources(void) {
    int go[2], ready[2], n = 0, rc = S0_ST_PASS, st = 0, err = 0;
    pid_t pids[S0_ST_WORKERS];
    if (pipe(go) != 0 || pipe(ready) != 0) { fprintf(stderr, S0_ST_WORKER "pipe: %s\n", strerror(errno)); return S0_ST_FAIL; }
    for (; n < S0_ST_WORKERS && rc == S0_ST_PASS; n++) {
        pids[n] = fork();
        if (pids[n] < 0) { rc = s0_st_no_resource("fork", errno); break; }
        if (pids[n] == 0) {
            char c;
            close(go[1]); close(ready[0]);
            volatile char *m = mmap(NULL, S0_ST_WORKER_NEED, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
            err = (m == MAP_FAILED) ? errno : 0;
            if (err == 0) for (size_t i = 0; i < S0_ST_WORKER_NEED; i += 4096u) m[i] = 1;
            if (write(ready[1], &err, sizeof(err)) != (ssize_t)sizeof(err)) _exit(1);
            close(ready[1]);
            while (read(go[0], &c, 1) < 0 && errno == EINTR) {}
            _exit(0);
        }
    }
    close(go[0]); close(ready[1]);
    ssize_t got;
    while ((got = read(ready[0], &err, sizeof(err))) != 0) { /* ends when every probe has answered or died */
        if (got < 0 && errno == EINTR) continue;
        if (got != (ssize_t)sizeof(err)) { fprintf(stderr, S0_ST_WORKER "probe answer is broken\n"); rc = S0_ST_FAIL; break; }
        if (err != 0 && rc == S0_ST_PASS) rc = s0_st_no_resource("mmap", err);
    }
    close(go[1]); close(ready[0]);
    for (int i = 0; i < n; i++) {
        pid_t wp; while ((wp = waitpid(pids[i], &st, 0)) < 0 && errno == EINTR) {}
        if (wp == pids[i] && WIFEXITED(st) && WEXITSTATUS(st) == 0) continue;
        if (rc != S0_ST_PASS) continue;
        /* The kernel's answer to a page it can not back is SIGKILL. The probe runs no VM code. */
        if (wp == pids[i] && WIFSIGNALED(st) && WTERMSIG(st) == SIGKILL) rc = s0_st_no_resource("write to mmap memory (killed)", ENOMEM);
        else { fprintf(stderr, S0_ST_WORKER "probe process failed (status %d)\n", st); rc = S0_ST_FAIL; }
    }
    return rc;
}

/* Checks the list of (process id, how many items that process had taken, value) that the four-worker program
   returned: item i has the value i + 1, and each worker computed its items 1, 2, ... itself. A value that the
   main process computed has the process id 0, which belongs to no worker. */
static bool s0_st_check_results(Val res, const S0PmapReport *rep) {
    uint32_t seen[S0_ST_WORKERS] = { 0 }; int64_t i = 0;
    for (; is_pair(res); res = as_pair(res)->cdr) {
        ObjVec *r = (ObjVec *)as_obj(as_pair(res)->car);
        int64_t pid = unbox_fix(r->elems[0]), nth = unbox_fix(r->elems[1]), val = unbox_fix(r->elems[2]);
        int w = 0; i++;
        while (w < S0_ST_WORKERS && rep->stat[w].pid != pid) w++;
        if (w == S0_ST_WORKERS || pid == 0 || nth != (int64_t)++seen[w] || val != i + 1) {
            fprintf(stderr, S0_ST_WORKER "item %" PRId64 " is not the work of a worker: process %" PRId64 ", its item %" PRId64 ", value %" PRId64 "\n", i, pid, nth, val);
            return false;
        }
    }
    bool ok = is_nil(res) && i == S0_ST_ITEMS;
    for (int w = 0; w < S0_ST_WORKERS; w++) ok = ok && seen[w] > 0 && seen[w] == rep->stat[w].items;
    if (!ok) fprintf(stderr, S0_ST_WORKER "%" PRId64 " results; by worker %u %u %u %u, want %d and some from each\n", i, seen[0], seen[1], seen[2], seen[3], S0_ST_ITEMS);
    return ok;
}

/* Four real pmap workers make 48 vectors of 7.2 MB per item, each live only until the next one is made. */
static int s0_st_worker_heap_run(void) {
    static const char src[] =
        "(def st-churn (i k v) (if (fx= k 0) (vec-ref v i) (st-churn i (fx- k 1) (vec-make 900000 (fx+ i k)))))\n"
        "(pmap (lambda (i) (vec st-pid st-nth (st-churn i 48 nil))) '(1 2 3 4 5 6 7 8))";
    int rc = s0_st_probe_resources();
    if (rc != S0_ST_PASS) return rc;
    S0PmapReport rep; memset(&rep, 0, sizeof(rep));
    VM vm;
    vm_init(&vm, false);
    vm.pmap_jobs = S0_ST_WORKERS;
    rep.sym_pid = intern_sym(&vm, "st-pid"); rep.sym_nth = intern_sym(&vm, "st-nth");
    vm.globals[rep.sym_pid] = vm.globals[rep.sym_nth] = make_fix(0);
    vm.pmap_report = &rep;
    Val res = vm_run_source(&vm, src, sizeof(src) - 1u, NULL);
    /* A pmap that lost a worker still returns the right values, computed serially, so only the report and the
       process ids show it. */
    int finished = 0;
    for (int w = 0; w < rep.workers; w++) {
        const S0WorkerStat *ws = &rep.stat[w];
        finished += ws->finished;
        if (ws->peak_bytes > S0_ST_PEAK_MAX || (ws->items > 0 && ws->peak_bytes < S0_ST_LIMIT) || ws->nursery != S0_ST_MIB) {
            fprintf(stderr, S0_ST_WORKER "worker %d held %" PRIu64 " bytes after %u items, want %zu to %zu; its nursery is %" PRIu64 "\n",
                    w, ws->peak_bytes, ws->items, S0_ST_LIMIT, S0_ST_PEAK_MAX, ws->nursery);
            rc = S0_ST_FAIL;
        }
    }
    if (rep.workers != S0_ST_WORKERS || finished != S0_ST_WORKERS) {
        fprintf(stderr, S0_ST_WORKER "pmap reports %d workers, %d finished, want %d (0 workers: it fell back to serial)\n", rep.workers, finished, S0_ST_WORKERS);
        rc = S0_ST_FAIL;
    } else if (!s0_st_check_results(res, &rep)) rc = S0_ST_FAIL;
    vm_destroy(&vm);
    return rc;
}

/* Body of the process the test runs in. fork() has cleared the caller's timers; its session, signal mask and
   ignored signals are left behind here. */
static int s0_st_isolated_child(void) {
    static const int sigs[] = { SIGHUP, SIGINT, SIGQUIT, SIGTERM, SIGPIPE, SIGCHLD, SIGUSR1, SIGUSR2, SIGVTALRM, SIGPROF };
    if (setsid() < 0) { fprintf(stderr, S0_ST_WORKER "setsid: %s\n", strerror(errno)); return S0_ST_FAIL; }
    for (size_t i = 0; i < sizeof(sigs) / sizeof(sigs[0]); i++) signal(sigs[i], SIG_DFL);
    struct sigaction sa; memset(&sa, 0, sizeof(sa));
    sa.sa_handler = s0_st_time_limit; sigemptyset(&sa.sa_mask);
    if (sigaction(SIGALRM, &sa, NULL) != 0) { fprintf(stderr, S0_ST_WORKER "sigaction: %s\n", strerror(errno)); return S0_ST_FAIL; }
    sigprocmask(SIG_SETMASK, &sa.sa_mask, NULL);
    alarm(S0_ST_SECONDS);
    return s0_st_worker_heap_run();
}

/* Runs the four-worker test in its own process and returns its verdict. */
static int s0_selftest_worker_heap(void) {
    fflush(stdout); fflush(stderr);
    /* With SIGCHLD ignored the kernel would drop the child's exit status. */
    struct sigaction dfl, old_chld; memset(&dfl, 0, sizeof(dfl)); dfl.sa_handler = SIG_DFL; sigemptyset(&dfl.sa_mask);
    if (sigaction(SIGCHLD, &dfl, &old_chld) != 0) { fprintf(stderr, S0_ST_WORKER "sigaction: %s\n", strerror(errno)); return S0_ST_FAIL; }
    pid_t pid = fork();
    if (pid == 0) _exit(s0_st_isolated_child());
    int rc, st = 0;
    if (pid < 0) rc = s0_st_no_resource("fork", errno);
    else {
        /* Look before reaping: while the leader is a zombie its process group number can not be reused, so
           this kill reaches only workers that have outlived it. */
        siginfo_t si; memset(&si, 0, sizeof(si));
        while (waitid(P_PID, (id_t)pid, &si, WEXITED | WNOWAIT) < 0 && errno == EINTR) {}
        kill(-pid, SIGKILL);
        pid_t wp; while ((wp = waitpid(pid, &st, 0)) < 0 && errno == EINTR) {}
        if (wp == pid && WIFEXITED(st)) rc = WEXITSTATUS(st);
        else { fprintf(stderr, S0_ST_WORKER "test process ended abnormally (status %d)\n", st); rc = S0_ST_FAIL; }
    }
    sigaction(SIGCHLD, &old_chld, NULL);
    return rc;
}

/* Self-test helper: a lambda (or def) with 65536 parameters (including fixed + &rest) must fail to
   compile with "Too many parameters" instead of wrapping the 16-bit arity to 0. */
static bool s0_selftest_wide_params_rejected(bool as_def, bool with_rest) {
    const int nfix = with_rest ? 65535 : 65536;
    size_t cap = (size_t)nfix * 8u + 160u;
    char *src = xmalloc(cap);
    size_t o = (size_t)snprintf(src, cap, as_def ? "(def wide-f (" : "((lambda (");
    for (int i = 0; i < nfix; i++) o += (size_t)snprintf(src + o, cap - o, "p%d ", i);
    if (with_rest) o += (size_t)snprintf(src + o, cap - o, "&rest r");
    snprintf(src + o, cap - o, as_def ? ") 42)" : ") 42))");
    VM avm;
    vm_init(&avm, false);
    bool ok = s0_selftest_source_raises(&avm, src) && strstr(avm.err_msg, "Too many parameters") != NULL;
    vm_destroy(&avm);
    free(src);
    return ok;
}

/* Self-test helper (cold-bootstrap smoke): load the live compiler aggregate (build/xa_compiler_all.aln, relative to the
   repo root `make test` runs from) and compile a tiny defmacro program through the default Stage-1 entry. This walks the
   macro-expander sandbox path every cold Stage-1 build takes (xa-jit-sandbox-stats with #(xa-macro-scratch) caps) in
   about a second. Returns "ok" or "FAIL", or "SKIP" (printed on its own line) without the aggregate or under
   --gc-stress. */
static const char *s0_selftest_cold_compile_smoke(bool gc_stress) {
    static const char src_path[] = "build/xa_compiler_all.aln";
    static const char prog[] =
        "(xa-compile-air-m4b-elf-packed '((defmacro s0-smoke-twice (x) (list '+ x x)) (def main () (s0-smoke-twice 21))))";
    if (gc_stress) {
        printf("[SKIP] stage0_vm cold-compile smoke: not run under --gc-stress\n");
        return "SKIP";
    }
    if (access(src_path, R_OK) != 0) {
        printf("[SKIP] stage0_vm cold-compile smoke: %s not found (run 'make assemble' first and run --self-test from the repo root)\n", src_path);
        return "SKIP";
    }
    VM svm;
    vm_init(&svm, false);
    TrapFrame stf;
    char *volatile src = NULL;
    uint8_t *volatile elf = NULL;
    volatile size_t elf_len = 0;
    vm_trap_push(&svm, &stf);
    if (setjmp(stf.env) == 0) {
        size_t slen = 0;
        src = read_whole_file(&svm, src_path, &slen);
        vm_run_source(&svm, src, slen, NULL);
        Val packed = vm_run_source(&svm, prog, sizeof(prog) - 1u, NULL);
        root_push(&svm, packed);
        size_t elen = 0;
        elf = unpack_elf_packed(&svm, packed, &elen);
        elf_len = elen;
    }
    vm_trap_pop(&svm, &stf);
    bool ok = elf != NULL && elf_len > 64u && memcmp(elf, "\x7f" "ELF", 4) == 0;
    if (!ok) {
        fprintf(stderr, "[stage0_vm --self-test] cold-compile smoke FAILED: %s\n",
                elf ? "compiled output is not an ELF image" : svm.err_msg);
    }
    free(elf);
    free(src);
    vm_destroy(&svm);
    return ok ? "ok" : "FAIL";
}

static int run_self_test(bool gc_stress) {
    static const char *test_prog =
        "(def assert-eq (label got exp)\n"
        "  (if (equal got exp) t (error \"FAIL:\" label \"got=\" (format-sexp got) \"exp=\" (format-sexp exp))))\n"
        "\n"
        ";; 1. BigInt, 64-bit, floored div/mod, Granlund-Montgomery >120-bit\n"
        "(assert-eq \"div-neg\" (/ -1 4) -1)\n"
        "(assert-eq \"mod-neg\" (mod -1 4) 3)\n"
        "(assert-eq \"div-neg2\" (/ 1 -4) -1)\n"
        "(assert-eq \"mod-neg2\" (mod 1 -4) -3)\n"
        "(assert-eq \"mod-i64min\" (mod -9223372036854775808 4294967296) 0)\n"
        "(assert-eq \"mod-neg1-u32\" (mod -1 4294967296) 4294967295)\n"
        "(def pow2 (n acc) (if (<= n 0) acc (pow2 (- n 1) (* acc 2))))\n"
        "(let* ((p122 (pow2 122 1))\n"
        "       (q (/ p122 1000003))\n"
        "       (r (mod p122 1000003)))\n"
        "  (assert-eq \"gm-122\" (+ (* q 1000003) r) p122)\n"
        "  (assert-eq \"big-str\" (str (pow2 64 1)) \"18446744073709551616\")\n"
        "  (assert-eq \"big-parse\" (int \"-18446744073709551616\") (- (pow2 64 1))))\n"
        "\n"
        ";; 2. 61-bit fx* wrapping\n"
        "(assert-eq \"fx-wrap-hi\" (fx+ 1152921504606846975 1) -1152921504606846976)\n"
        "(assert-eq \"fx-wrap-lo\" (fx- -1152921504606846976 1) 1152921504606846975)\n"
        "(assert-eq \"fx-big-in\" (xa-try (lambda () (fxand -9223372036854775808 255))) #(err \"Expected integer\"))\n"
        "(assert-eq \"fxshl-61\" (fxshl 1 61) 0)\n"
        "(assert-eq \"fxshr-neg\" (fxshr -8 2) -2)\n"
        "(assert-eq \"fx-div\" (fx/ -5 2) -3)\n"
        "(assert-eq \"fx-mod\" (fxmod -5 2) 1)\n"
        "\n"
        ";; 3. TCO, closures, let/let*/cond/case/->>\n"
        "(def sum-tco (n acc) (if (<= n 0) acc (sum-tco (- n 1) (+ acc n))))\n"
        "(assert-eq \"tco-200k\" (sum-tco 200000 0) 20000100000)\n"
        "(def make-adder (x) (lambda (y) (lambda (z) (+ x y z))))\n"
        "(assert-eq \"nested-clo\" (funcall (funcall (make-adder 10) 20) 30) 60)\n"
        "(assert-eq \"let*-shadow\" (let* ((x 1) (x (+ x 2)) ((y i64) (* x 3))) (+ x y)) 12)\n"
        "(assert-eq \"cond-val\" (cond ((+ 2 3)) (else 99)) 5)\n"
        "(assert-eq \"cond-shadow\" (let ((else nil)) (cond (else 1) (otherwise 2))) 2)\n"
        "(def case-dense (k) (case k (0 'z) ((1 2) 'a) (3 'b) (4 'c) (else 'other)))\n"
        "(assert-eq \"case-jt\" (list (case-dense 0) (case-dense 2) (case-dense 4) (case-dense 9) (case-dense 'x)) '(z a c other other))\n"
        "(assert-eq \"thread-last\" (->> 5 (+ 1) (* 2) (list 'r)) '(r 12))\n"
        "(assert-eq \"let-dup-err\" (at (xa-try (lambda () (let ((x 1) (x 2)) x))) 0) 'err)\n"
        "\n"
        ";; 4. MV, catch-return, future/force, pmap/pmap-vec/pfold, xa-try\n"
        "(def mv-fn () (values 10 20 30))\n"
        "(assert-eq \"mv-let\" (bind (a b c d) (mv-fn) (list a b c d)) '(10 20 30 nil))\n"
        "(assert-eq \"mv-unwrap\" (+ (mv-fn) 5) 15)\n"
        "(assert-eq \"catch-ret\" (catch-return (progn (if t (return-val 42) 0) 99)) 42)\n"
        "(let ((f (future (+ 20 22))))\n"
        "  (assert-eq \"futurep\" (futurep f) t)\n"
        "  (assert-eq \"force1\" (force f) 42)\n"
        "  (assert-eq \"force2\" (force f) 42))\n"
        "(let ((ef (future (error \"boom\"))))\n"
        "  (assert-eq \"ferr1\" (at (xa-try (lambda () (force ef))) 0) 'err)\n"
        "  (assert-eq \"ferr2\" (at (xa-try (lambda () (force ef))) 1) \"boom\"))\n"
        "(assert-eq \"pmap\" (pmap (lambda (x) (* x x)) '(1 2 3 4)) '(1 4 9 16))\n"
        "(assert-eq \"pmap-vec\" (pmap-vec (lambda (x) (+ x 1)) #(10 20 30)) #(11 21 31))\n"
        "(assert-eq \"pfold\" (pfold (lambda (x) (* x 2)) + 0 (i64-vec-from-list '(1 2 3 4))) 20)\n"
        "(assert-eq \"apply-tco\" (apply + 1 2 '(3 4 5)) 15)\n"
        "\n"
        ";; 5. Persistent HAMT maps, vectors, strings\n"
        "(def build-map (i n m) (if (>= i n) m (build-map (+ i 1) n (put m (cat \"k\" (str i)) (* i i)))))\n"
        "(let* ((m1 (build-map 0 500 (map)))\n"
        "       (m2 (del m1 \"k42\"))\n"
        "       (m3 (put m2 \"k42\" 1764)))\n"
        "  (assert-eq \"map-len\" (list (len m1) (len m2) (len m3)) '(500 499 500))\n"
        "  (assert-eq \"map-has\" (list (has m1 \"k42\") (has m2 \"k42\")) '(t nil))\n"
        "  (assert-eq \"map-get\" (get m1 \"k123\") 15129)\n"
        "  (assert-eq \"map-eq\" (equal m1 m3) t)\n"
        "  (assert-eq \"map-keys\" (len (map-keys m1)) 500)\n"
        "  (assert-eq \"map-fold-empty\" (map-fold (lambda (a k v) (+ a 1)) 7 (map)) 7)\n"
        "  (assert-eq \"map-fold-500\" (map-fold (lambda (a k v) (+ a v)) 0 m1) 41541750)\n"
        "  (assert-eq \"map-fold-ret\" (catch-return (map-fold (lambda (a k v) (if (= v 1764) (return-val v) a)) 0 m1)) 1764)\n"
        "  (assert-eq \"map-fold-err\" (at (xa-try (lambda () (map-fold 1 0 m1))) 0) 'err))\n"
        "(assert-eq \"str-ops\" (list (sub \"abcdef\" 1 4) (sub \"abcdef\" -2 10) (string-find \"banana\" \"na\" 3) (string-eq-at \"hello\" 1 \"ell\") (string-join '(\"a\" \"b\" \"c\") \"-\")) '(\"bcd\" \"ef\" 4 t \"a-b-c\"))\n"
        "(assert-eq \"vec-ops\" (let ((v (put #(1 2 3) -1 9))) (list (at v 0) (at v -1) (len v))) '(1 9 3))\n"
        "(assert-eq \"vec-make\" (list (vec-make 3 (list 1)) (vec-len (vec-make 0 'a)) (f64-vec-len (f64-vec-make 2 7))) (list (vec '(1) '(1) '(1)) 0 2))\n"
        "(assert-eq \"vec-make-err\" (list (at (xa-try (lambda () (vec-make -1 0))) 0) (at (xa-try (lambda () (vec-make 33554433 0))) 0) (at (xa-try (lambda () (f64-vec-make 2 \"x\"))) 0)) '(err err err))\n"
        ";; 6. Top-level builtin shadowing fallback (clears builtins_pristine)\n"
        "(def call-car-tail (p) (car p))\n"
        "(def call-car-nontail (p) (+ (car p) 1))\n"
        "(assert-eq \"car-orig\" (list (call-car-tail '(10 20)) (call-car-nontail '(10 20))) '(10 11))\n"
        "(def car (x) 777)\n"
        "(assert-eq \"car-redef\" (list (call-car-tail '(10 20)) (call-car-nontail '(10 20))) '(777 778))\n"
        "\n"
        ";; 7. Adversarial review regressions (overflow, cond global shadow, nested traps, cross-C catch-return, f64/apply leaks)\n"
        "(assert-eq \"i64v-ovf1\" (at (xa-try (lambda () (i64-vec-make 2305843009213693948 0))) 0) 'err)\n"
        "(assert-eq \"i64v-ovf2\" (at (xa-try (lambda () (i64-vec-make 2305843009213693952 0))) 0) 'err)\n"
        "(def nest-force (n) (if (<= n 0) 0 (force (future (nest-force (- n 1))))))\n"
        "(assert-eq \"nest-force-24\" (at (xa-try (lambda () (progn (nest-force 24) (error \"boom24\")))) 1) \"boom24\")\n"
        "(assert-eq \"ret-pmap\" (catch-return (pmap (lambda (x) (return-val (+ x 90))) '(9))) 99)\n"
        "(assert-eq \"ret-pmap-vec\" (catch-return (pmap-vec (lambda (x) (return-val (+ x 1))) #(41))) 42)\n"
        "(assert-eq \"ret-pfold\" (catch-return (pfold (lambda (x) (return-val x)) + 0 '(77))) 77)\n"
        "(assert-eq \"ret-xatry\" (catch-return (xa-try (lambda () (return-val 42)))) 42)\n"
        "(assert-eq \"ret-force\" (catch-return (force (future (return-val 43)))) 43)\n"
        "(assert-eq \"xatry-catch-pmap\" (xa-try (lambda () (catch-return (pmap (lambda (x) (return-val 55)) '(1))))) #(ok 55))\n"
        "(assert-eq \"xatry-catch-force\" (xa-try (lambda () (catch-return (force (future (return-val 56)))))) #(ok 56))\n"
        "(assert-eq \"xatry-uncaught-ret\" (at (xa-try (lambda () (return-val 42))) 0) 'err)\n"
        "(assert-eq \"f64-err-ref\" (at (xa-try (lambda () (f64-vec-ref #(1 2) 99))) 0) 'err)\n"
        "(assert-eq \"f64-err-add\" (at (xa-try (lambda () (f64-vec-add #(1) 'bad))) 0) 'err)\n"
        "(assert-eq \"f64-err-elem\" (at (xa-try (lambda () (f64-vec-add #(1) #(\"bad\")))) 0) 'err)\n"
        "(assert-eq \"apply-err-leak\" (at (xa-try (lambda () (pfold (lambda (x) (list x)) apply (lambda (x) (error \"ap\")) '((1))))) 0) 'err)\n"
        "(def else () 1)\n"
        "(assert-eq \"cond-gshadow-nontail\" (list 99 (functionp (cond (else))) (cond (otherwise))) '(99 t t))\n"
        "(def cond-gshadow-tail () (cond (else)))\n"
        "(assert-eq \"cond-gshadow-tail\" (functionp (cond-gshadow-tail)) t)\n"
        "\n"
        ";; 7b. Scalar f64 builtins & float literals\n"
        "(assert-eq \"f64-lit-vals\" (list 1.5 -0.0 1e5 +2.5e-3) (list (f64 \"1.5\") (f64 \"-0.0\") (f64 \"100000\") (f64 \"0.0025\")))\n"
        "(assert-eq \"f64-lit-ovf\" (list (f64->str 1e500) (f64->str -1e500)) '(\"inf\" \"-inf\"))\n"
        "(assert-eq \"f64-nonlit-syms\" (list (symbolp '1.) (symbolp '.5) (symbolp '1e) (symbolp 'e5) (symbolp '1.2.3) (symbolp '0x1f) (symbolp 'a.b) (symbolp '1/2) (symbolp 'inf) (symbolp 'nan)) '(t t t t t t t t t t))\n"
        "(assert-eq \"f64-preds\" (list (f64p 1.5) (f64p (f64 42)) (f64p 42) (numberp 1.5) (f64p \"1.5\")) '(t t nil nil nil))\n"
        "(assert-eq \"f64-ctor\" (list (f64->str (f64 42)) (f64->str (f64 (pow2 70 1))) (f64->str (f64 \".5\")) (f64->str (f64 \"1.\")) (f64->str (f64 \"inf\")) (f64->str (f64 \"-inf\")) (f64->str (f64 \"nan\")) (f64->str (f64 \" -3.25 \\n\"))) '(\"42.0\" \"1.1805916207174113e+21\" \"0.5\" \"1.0\" \"inf\" \"-inf\" \"nan\" \"-3.25\"))\n"
        "(assert-eq \"f64-str-rt\" (list (f64->str -0.0) (f64->str 0.0) (f64->str 0.1) (f64->str 0.0001) (f64->str 1e-5) (f64->str 1e15) (f64->str (f64+ 0.1 0.2))) '(\"-0.0\" \"0.0\" \"0.1\" \"0.0001\" \"1.0e-5\" \"1.0e+15\" \"0.30000000000000004\"))\n"
        "(assert-eq \"f64-pow2-ryu\" (list (f64->str (f64/ 1.0 (f64 (pow2 24 1)))) (f64->str (f64 (pow2 89 1)))) '(\"5.960464477539063e-8\" \"6.189700196426902e+26\"))\n"
        "(assert-eq \"f64-to-int\" (list (f64->int 3.75) (f64->int -3.75) (f64->int -0.5) (f64->int (f64 \"-9223372036854775808\"))) '(3 -3 0 -9223372036854775808))\n"
        "(assert-eq \"f64-arith\" (list (f64->str (f64+ 1.5 2.25)) (f64->str (f64- 10 3.5)) (f64->str (f64* 2.5 4)) (f64->str (f64/ 9 4)) (f64->str (f64sqrt 2.25)) (f64->str (f64sqrt -0.0)) (f64->str (f64sqrt -1.0))) '(\"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" \"-0.0\" \"nan\"))\n"
        "(assert-eq \"f64-div0\" (list (f64->str (f64/ 1.0 0.0)) (f64->str (f64/ -1.0 0.0)) (f64->str (f64/ 0.0 0.0))) '(\"inf\" \"-inf\" \"nan\"))\n"
        "(assert-eq \"f64-cmp\" (list (f64< 1.5 2.0) (f64< 2.0 1.5) (f64> 2.0 1.5) (f64> 1.5 2.0) (f64= -0.0 0.0) (f64= 1.5 1.5) (f64= (f64 \"nan\") (f64 \"nan\")) (f64< (f64 \"nan\") 1.0) (f64> (f64 \"nan\") 1.0)) '(t nil t nil t t nil nil nil))\n"
        "(assert-eq \"f64-eq-map\" (let ((m (put (map) -0.0 'zero))) (list (equal -0.0 0.0) (equal (f64 \"nan\") (f64 \"nan\")) (get m 0.0))) '(t nil zero))\n"
        "(assert-eq \"f64-errs\" (list (at (xa-try (lambda () (f64 \"\"))) 0) (at (xa-try (lambda () (f64 \"abc\"))) 0) (at (xa-try (lambda () (f64 \"1.2.3\"))) 0) (at (xa-try (lambda () (f64 \"1e\"))) 0) (at (xa-try (lambda () (f64->int (f64 \"nan\")))) 0) (at (xa-try (lambda () (f64->int (f64 \"inf\")))) 0) (at (xa-try (lambda () (f64->int (f64 \"9223372036854775808\")))) 0)) '(err err err err err err err))\n"
        "(assert-eq \"f64-sb\" (xa-jit-sandbox '((def f (x) (list (f64+ x 1.5) (f64->str (f64sqrt x))))) \"f\" '(2.25) \"none\" 67108864 100000) #(ok (3.75 \"1.5\")))\n"
        "'self-test-ok\n";

    VM vm;
    vm_init(&vm, gc_stress);
    Val res = vm_run_source(&vm, test_prog, strlen(test_prog), NULL);
    Val sv = format_sexp_val(&vm, res);
    bool ok = is_sym(res) && strcmp(vm.syms[sym_id(res)].name, "self-test-ok") == 0;
    size_t gcs1 = vm.gc_count;
    char res1[64];
    snprintf(res1, sizeof(res1), "%s", ((ObjStr *)as_obj(sv))->data);
    vm_destroy(&vm);

    static const char *macro_prog =
        "(def assert-eq (name got want)\n"
        "  (if (equal got want) t\n"
        "    (error \"FAIL \" name \": got=\" (format-sexp got) \" want=\" (format-sexp want))))\n"
        "\n"
        ";; 8. Quasiquote / unquote / unquote-splicing (lists, dotted, vectors, nested, errors)\n"
        "(let ((x 10) (ys '(20 30)))\n"
        "  (assert-eq \"qq-basic\" `(a ,x ,@ys b) '(a 10 20 30 b))\n"
        "  (assert-eq \"qq-dot\" `(a ,@ys . ,x) '(a 20 30 . 10))\n"
        "  (assert-eq \"qq-vec\" `#(1 ,x ,@ys 9) #(1 10 20 30 9))\n"
        "  (assert-eq \"qq-veclit\" `(__xa_vec_lit 1 ,x ,@ys) #(1 10 20 30))\n"
        "  (assert-eq \"qq-nested\" ``(a ,b ,,x ,@ys) '(quasiquote (a (unquote b) (unquote 10) (unquote-splicing ys))))\n"
        "  (assert-eq \"qq-nested-vec\" ``#(1 ,,x) '(quasiquote #(1 (unquote 10))))\n"
        "  (assert-eq \"qq-const\" `(1 2 (3 4)) '(1 2 (3 4)))\n"
        "  (assert-eq \"qq-bare-unq\" (at (xa-try (lambda () (unquote x))) 0) 'err)\n"
        "  (assert-eq \"qq-bare-spl\" (at (xa-try (lambda () (unquote-splicing ys))) 0) 'err)\n"
        "  (assert-eq \"qq-top-spl\" (at (xa-try (lambda () `(,@ys))) 0) 'ok)\n"
        "  (assert-eq \"qq-nlist-spl\" (at (xa-try (lambda () `,@ys)) 0) 'err)\n"
        "  (assert-eq \"qq-bad-spl\" (at (xa-try (lambda () `(1 ,@42))) 0) 'err))\n"
        "\n"
        ";; 9. Pure defmacro, var# auto-gensym hygiene (incl. BigInt __mg_), lexical shadowing, progn splice\n"
        "(def __mg_1000000000000000_t () 1)\n"
        "(def __mg_9999999999999999999999999_t () 2)\n"
        "(defmacro my-when (c &rest body)\n"
        "  `(if ,c (progn ,@body) nil))\n"
        "(defmacro my-swap-sum (a b)\n"
        "  `(let ((t# ,a) (u# ,b)) (+ t# u#)))\n"
        "(defmacro shadow-sym-cat-str (sym cat str)\n"
        "  `(let ((v# (+ ,sym ,cat))) (+ v# ,str)))\n"
        "(defmacro dot-rest (a . bs)\n"
        "  `(list ,a ,@bs))\n"
        "(defmacro mk-pair-defs (n1 n2 v)\n"
        "  `(progn (def ,n1 () ,v) (def ,n2 () (+ ,v 1))))\n"
        "(defmacro vec-gs (x)\n"
        "  `(let ((k# ,x)) (vec 'k# k#)))\n"
        "(defmacro vec-gs-lit ()\n"
        "  `#(k#))\n"
        "(defmacro double-when (c e)\n"
        "  `(my-when ,c (my-when t ,e)))\n"
        "(mk-pair-defs gen-a gen-b 41)\n"
        "(assert-eq \"mac-progn\" (list (gen-a) (gen-b)) '(41 42))\n"
        "(assert-eq \"mac-when\" (list (my-when t 1 2 3) (my-when nil 9)) '(3 nil))\n"
        "(assert-eq \"mac-hygiene\" (let ((t# 100) (__mg_1_t 200)) (my-swap-sum t# __mg_1_t)) 300)\n"
        "(assert-eq \"mac-shadow-b\" (shadow-sym-cat-str 10 20 30) 60)\n"
        "(assert-eq \"mac-dot-rest\" (dot-rest 1 2 3 4) '(1 2 3 4))\n"
        "(assert-eq \"mac-nested\" (double-when t 88) 88)\n"
        "(assert-eq \"mac-vec-gs\" (at (vec-gs 7) 1) 7)\n"
        "(assert-eq \"mac-bigint-mid\" (> (len (str (at (vec-gs 7) 0))) 30) t)\n"
        "(assert-eq \"mac-vec-lit-gs\" (> (len (str (at (vec-gs-lit) 0))) 30) t)\n"
        "(assert-eq \"mac-lex-let\" (let ((my-when (lambda (a b) (+ a b)))) (my-when 3 4)) 7)\n"
        "(assert-eq \"mac-lex-let*\" (let* ((a (my-when t 5)) (my-when (lambda (x) (* x 2)))) (my-when a)) 10)\n"
        "(assert-eq \"mac-lex-lam\" ((lambda (my-when) (my-when 9)) (lambda (x) (+ x 1))) 10)\n"
        "(assert-eq \"mac-lex-bind\" (bind (my-when) (values (lambda (x) (+ x 2))) (my-when 8)) 10)\n"
        "(def use-mac-in-def (my-when) (my-when 11))\n"
        "(assert-eq \"mac-lex-def\" (use-mac-in-def (lambda (x) (+ x 3))) 14)\n"
        "(assert-eq \"mac-case\" (case (my-when t 2) (1 10) (2 (my-when t 22)) (else 0)) 22)\n"
        "(assert-eq \"mac-thread\" (->> (my-when t 5) (+ (my-when t 3))) 8)\n"
        "\n"
        ";; 10. xa-jit-sandbox (ok/err, data cloning, caps none, defmacro/nesting/closure rejects)\n"
        "(let* ((sb-ok (xa-jit-sandbox\n"
        "                '((def helper (x m) (list `(tag ,x ,@'(1 2)) (get m 'k) (vec x 99)))\n"
        "                  (def entry (x m) (helper (+ x 1) (put m 'k 777))))\n"
        "                \"entry\" (list 100000000000000000000000 (put (make-map) 'k 1))\n"
        "                \"none\" 67108864 1000000000))\n"
        "       (sb-imp (xa-jit-sandbox '((def f () (read-file \"Makefile\"))) \"f\" '() \"none\" 67108864 1000000000))\n"
        "       (sb-dm1 (xa-jit-sandbox '((defmacro m () 1) (def f () 1)) \"f\" '() \"none\" 67108864 1000000000))\n"
        "       (sb-dm2 (xa-jit-sandbox '((progn (defmacro m () 1)) (def f () 1)) \"f\" '() \"none\" 67108864 1000000000))\n"
        "       (sb-nst (xa-try (lambda () (xa-jit-sandbox '((def f () 1)) \"f\" '() \"none\" 67108864 1000000000))))\n"
        "       (sb-clo (xa-jit-sandbox '((def f () (lambda (x) x))) \"f\" '() \"none\" 67108864 1000000000))\n"
        "       (sb-err (xa-jit-sandbox '((def f () (error \"sb-boom\"))) \"f\" '() \"none\" 67108864 1000000000)))\n"
        "  (assert-eq \"sb-ok-tag\" (at sb-ok 0) 'ok)\n"
        "  (assert-eq \"sb-ok-val\" (at sb-ok 1) '((tag 100000000000000000000001 1 2) 777 #(100000000000000000000001 99)))\n"
        "  (assert-eq \"sb-imp-err\" (at sb-imp 0) 'err)\n"
        "  (assert-eq \"sb-dm1-err\" (at sb-dm1 0) 'err)\n"
        "  (assert-eq \"sb-dm2-err\" (at sb-dm2 0) 'err)\n"
        "  (assert-eq \"sb-nst-err\" (at sb-nst 0) 'err)\n"
        "  (assert-eq \"sb-clo-err\" (at sb-clo 0) 'err)\n"
        "  (assert-eq \"sb-err-msg\" sb-err #(err \"sb-boom\")))\n"
        "\n"
        ";; 11. C11 red-team audit regressions (H1-H5, M1-M3, L1)\n"
        ";; H1: vector & __xa_vec_lit quasiquote containing special symbols\n"
        "(let ((x 42))\n"
        "  (assert-eq \"h1-vqq\" `#(quasiquote ,x) #(quasiquote 42))\n"
        "  (assert-eq \"h1-vnest\" ``#(quasiquote ,,x) '(quasiquote #(quasiquote (unquote 42))))\n"
        "  (assert-eq \"h1-vunq\" `#(unquote ,x) #(unquote 42))\n"
        "  (assert-eq \"h1-vunq2\" `#(a unquote ,x) #(a unquote 42))\n"
        "  (assert-eq \"h1-vspl\" `#(unquote-splicing ,x) #(unquote-splicing 42))\n"
        "  (assert-eq \"h1-vvl\" `#(__xa_vec_lit 1 ,x) #(__xa_vec_lit 1 42))\n"
        "  (assert-eq \"h1-vl-unq\" `(__xa_vec_lit unquote ,x) #(unquote 42))\n"
        "  (assert-eq \"h1-vl-qq\" `(__xa_vec_lit quasiquote ,x) #(quasiquote 42))\n"
        "  (assert-eq \"h1-vl-vl\" `(__xa_vec_lit __xa_vec_lit ,x) #(__xa_vec_lit 42)))\n"
        "(defmacro h1-mac-v () `#(unquote a#))\n"
        "(defmacro h1-mac-vl () `(__xa_vec_lit quasiquote a#))\n"
        "(assert-eq \"h1-mac-v\" (list (at (h1-mac-v) 0) (> (len (str (at (h1-mac-v) 1))) 30)) '(unquote t))\n"
        "(assert-eq \"h1-mac-vl\" (list (at (h1-mac-vl) 0) (> (len (str (at (h1-mac-vl) 1))) 30)) '(quasiquote t))\n"
        ";; H2: s0_rw_gs quote/quasiquote parameter in CDR position\n"
        "(defmacro h2-q (quote) (list 'list quote `(let ((a# 1)) a#)))\n"
        "(defmacro h2-qq (quasiquote) (list 'list quasiquote ''a#))\n"
        "(assert-eq \"h2-q\" (let ((a# 77)) (h2-q a#)) '(77 1))\n"
        "(assert-eq \"h2-qq\" (h2-qq 99) '(99 a#))\n"
        ";; H3: hidden \\x01__xam_mid immune to param and let shadowing\n"
        "(defmacro h3-id (__xam_mid) `,__xam_mid)\n"
        "(defmacro h3-let () (let ((__xam_mid \"bad\")) `(let ((t# 7)) t#)))\n"
        "(assert-eq \"h3-id\" (h3-id 999) 999)\n"
        "(assert-eq \"h3-let\" (let ((t# 100)) (+ t# (h3-let))) 107)\n"
        ";; H4: def inside progn and expression position shadows params\n"
        "(defmacro h4-m (x) `(+ ,x 100))\n"
        "(progn (def h4-g (a h4-m) (h4-m a)) (assert-eq \"h4-progn\" (h4-g 5 (lambda (z) (* z 3))) 15))\n"
        "(assert-eq \"h4-expr\" (let () (def h4-f (h4-m) (h4-m 5)) (h4-f (lambda (z) (* z 2)))) 10)\n"
        ";; H5 & L1: default-deny sandbox caps, fuel limit, static defmacro reject (while allowing quoted defmacro)\n"
        "(let* ((sb-fsro-w (xa-jit-sandbox '((def f () (write-file \"/tmp/s0_should_not_exist\" \"x\"))) \"f\" '() \"fs-ro\" 67108864 100000))\n"
        "       (sb-empty (xa-jit-sandbox '((def f () (read-file \"Makefile\"))) \"f\" '() \"\" 67108864 100000))\n"
        "       (sb-bogus (xa-jit-sandbox '((def f () 1)) \"f\" '() \"bogus\" 67108864 100000))\n"
        "       (sb-mix (xa-jit-sandbox '((def f () 1)) \"f\" '() \"none,fs-ro\" 67108864 100000))\n"
        "       (sb-fuel0 (xa-try (lambda () (xa-jit-sandbox '((def f () 1)) \"f\" '() \"none\" 67108864 0))))\n"
        "       (sb-mem0 (xa-try (lambda () (xa-jit-sandbox '((def f () 1)) \"f\" '() \"none\" 0 100000))))\n"
        "       (sb-inf (xa-jit-sandbox '((def inf () (inf))) \"inf\" '() \"none\" 67108864 5000))\n"
        "       (sb-dead-dm (xa-jit-sandbox '((def f () (if nil (defmacro m () 1) 42))) \"f\" '() \"none\" 67108864 100000))\n"
        "       (sb-q-dm (xa-jit-sandbox '((def f () (list '(defmacro m () 1) `(defmacro m2 () ,2)))) \"f\" '() \"none\" 67108864 100000))\n"
        "       (sb-scratch (xa-jit-sandbox-stats '((def f (x) (+ x 1))) \"f\" '(41) (vec 'xa-macro-scratch) 67108864 100000))\n"
        "       (sb-scratch-imp (xa-jit-sandbox '((def f () (read-file \"Makefile\"))) \"f\" '() (vec 'xa-macro-scratch) 67108864 100000))\n"
        "       (sb-scratch-fuel (xa-jit-sandbox '((def inf () (inf))) \"inf\" '() (vec 'xa-macro-scratch) 67108864 5000)))\n"
        "  (assert-eq \"h5-fsro-w\" (at sb-fsro-w 0) 'err)\n"
        "  (assert-eq \"h5-empty\" (at sb-empty 0) 'err)\n"
        "  (assert-eq \"h5-bogus\" (at sb-bogus 0) 'err)\n"
        "  (assert-eq \"h5-mix\" (at sb-mix 0) 'err)\n"
        "  (assert-eq \"l1-fuel0\" (at sb-fuel0 0) 'err)\n"
        "  (assert-eq \"l1-mem0\" (at sb-mem0 0) 'err)\n"
        "  (assert-eq \"l1-inf\" sb-inf #(err \"Sandbox fuel limit exceeded\"))\n"
        "  (assert-eq \"l1-dead-dm\" (at sb-dead-dm 0) 'err)\n"
        "  (assert-eq \"l1-q-dm\" sb-q-dm #(ok ((defmacro m () 1) (defmacro m2 () 2))))\n"
        "  (assert-eq \"scratch-caps-ok\" sb-scratch #(ok 42))\n"
        "  (assert-eq \"scratch-caps-deny\" (at sb-scratch-imp 0) 'err)\n"
        "  (assert-eq \"scratch-caps-fuel\" sb-scratch-fuel #(err \"Sandbox fuel limit exceeded\")))\n"
        ";; M1: ->> with pair-head step expands macros\n"
        "(assert-eq \"m1-thread-pair\" (->> 5 ((lambda (a b) (+ a (my-when t b))) (my-when t 10))) 15)\n"
        ";; M2: nested progn splicing from macro at top level\n"
        "(defmacro m2-gen () '(progn (progn (defmacro m2-inner () 42) (def m2-fn () (m2-inner)))))\n"
        "(m2-gen)\n"
        "(assert-eq \"m2-nested-progn\" (m2-fn) 42)\n"
        ";; M3: deep AST nesting in sandbox returns clean err with zero leaks\n"
        "(def mk-deep-and (n acc) (if (<= n 0) acc (mk-deep-and (- n 1) (list 'and t acc))))\n"
        "(def mk-long-qq (n acc) (if (<= n 0) acc (mk-long-qq (- n 1) (cons n acc))))\n"
        "(let ((sb-deep (xa-jit-sandbox (list (list 'def 'f '() (mk-deep-and 1200 '1))) \"f\" '() \"none\" 67108864 100000))\n"
        "      (sb-longqq (xa-jit-sandbox (list (list 'def 'f '(x) (list 'quasiquote (mk-long-qq 500 (list (list 'unquote 'x)))))) \"f\" '(999) \"none\" 67108864 100000)))\n"
        "  (assert-eq \"m3-deep-err\" (at sb-deep 0) 'err)\n"
        "  (assert-eq \"m3-longqq-ok\" (at sb-longqq 0) 'ok)\n"
        "  (assert-eq \"m3-longqq-len\" (len (at sb-longqq 1)) 501)\n"
        "  (assert-eq \"m3-longqq-last\" (nth 500 (at sb-longqq 1)) 999))\n"
        ";; R2-H1: s0_has_defmacro_p exact AST scanning (no CDR false positives or quote-CDR bypass)\n"
        "(let* ((r2-ok1 (xa-jit-sandbox '((def f (x defmacro) (list x defmacro))) \"f\" '(1 2) \"none\" 67108864 100000))\n"
        "       (r2-ok2 (xa-jit-sandbox '((def f () (let ((defmacro 42)) defmacro))) \"f\" '() \"none\" 67108864 100000))\n"
        "       (r2-ok3 (xa-jit-sandbox '((def f (x) (case x (defmacro 1) (else 0)))) \"f\" '(defmacro) \"none\" 67108864 100000))\n"
        "       (r2-ok4 (xa-jit-sandbox '((def f () #((defmacro m () 1)))) \"f\" '() \"none\" 67108864 100000))\n"
        "       (r2-by1 (xa-jit-sandbox '((def quote () 1) quote (def f () (if nil (defmacro m () 1) 42))) \"f\" '() \"none\" 67108864 100000))\n"
        "       (r2-by2 (xa-jit-sandbox '((def f (quote) (list quote (if nil (defmacro m () 1) 42)))) \"f\" '(1) \"none\" 67108864 100000))\n"
        "       (r2-by3 (xa-jit-sandbox '((def f () `(__xa_vec_lit quasiquote ,(defmacro m () 1)))) \"f\" '() \"none\" 67108864 100000))\n"
        "       ;; R2-M1: higher-order pmap recursion enforces sandbox fuel & c_depth\n"
        "       (r2-pmap-fuel (xa-jit-sandbox '((def f (x) (pmap f '(1)))) \"f\" '(0) \"none\" 67108864 10))\n"
        "       (r2-pmap-dep  (xa-jit-sandbox '((def f (x) (pmap f '(1)))) \"f\" '(0) \"none\" 67108864 1000000)))\n"
        "  (assert-eq \"r2-h1-ok1\" r2-ok1 #(ok (1 2)))\n"
        "  (assert-eq \"r2-h1-ok2\" r2-ok2 #(ok 42))\n"
        "  (assert-eq \"r2-h1-ok3\" r2-ok3 #(ok 1))\n"
        "  (assert-eq \"r2-h1-ok4\" (at r2-ok4 0) 'ok)\n"
        "  (assert-eq \"r2-h1-by1\" (at r2-by1 0) 'err)\n"
        "  (assert-eq \"r2-h1-by2\" (at r2-by2 0) 'err)\n"
        "  (assert-eq \"r2-h1-by3\" (at r2-by3 0) 'err)\n"
        "  (assert-eq \"r2-m1-fuel\" r2-pmap-fuel #(err \"Sandbox fuel limit exceeded\"))\n"
        "  (assert-eq \"r2-m1-dep\" r2-pmap-dep #(err \"Call nesting depth limit exceeded\")))\n"
        ";; Neon M2: sandbox cumulative memory limit enforcement\n"
        "(let* ((sb-oom (xa-jit-sandbox '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000))\n"
        "       (sb-bigvec (xa-jit-sandbox '((def f () (i64-vec-make 67108864 0))) \"f\" '() \"none\" 4096 100000))\n"
        "       (sb-str-oom (xa-jit-sandbox '((def f (k s) (if (<= k 0) s (f (- k 1) (string-append s s))))) \"f\" '(15 \"abcd\") \"none\" 4096 100000))\n"
        "       (sb-small-ok (xa-jit-sandbox '((def f (x) (+ x 2))) \"f\" '(40) \"none\" 65536 100000)))\n"
        "  (assert-eq \"m2-sb-oom\" sb-oom #(err \"Sandbox memory limit exceeded\"))\n"
        "  (assert-eq \"m2-sb-bigvec\" sb-bigvec #(err \"Sandbox memory limit exceeded\"))\n"
        "  (assert-eq \"m2-sb-str-oom\" sb-str-oom #(err \"Sandbox memory limit exceeded\"))\n"
        "  (assert-eq \"m2-sb-small-ok\" sb-small-ok #(ok 42)))\n"
        ";; 12. Wave 1+2 typing syntax (type aliases, generic def headers, typed let/let*, macro+sandbox)\n"
        "(type Score i64)\n"
        "(type (Tbl v) (map str v))\n"
        "(type (FnPair a b) (fn ((pair a b)) (pair b a)))\n"
        "(defmacro w2-gen () '(progn (type GenScore i64) (def (w2-gen-id a) ((x a)) -> a x)))\n"
        "(w2-gen)\n"
        "(def (w2-id a) ((x a)) -> a x)\n"
        "(def- (w2-swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n"
        "(def w2-typed-let ((xs (vec i64))) -> i64\n"
        "  (let (((v (!vec i64)) xs)\n"
        "        ((f (fn (i64) i64)) (lambda (k) (+ k 1))))\n"
        "    (let* (((n i64) (vec-len v))\n"
        "           ((m (!map str i64)) (put (map) \"n\" (funcall f n))))\n"
        "      (get m \"n\"))))\n"
        "(assert-eq \"w2-id\" (w2-id 42) 42)\n"
        "(assert-eq \"w2-gen-id\" (w2-gen-id 99) 99)\n"
        "(assert-eq \"w2-swap\" (w2-swap (cons 1 \"hi\")) '(\"hi\" . 1))\n"
        "(assert-eq \"w2-let\" (w2-typed-let #(10 20 30)) 4)\n"
        "(assert-eq \"w2-sb\" (xa-jit-sandbox '((type S i64) (def (g a) ((x a)) -> a x) (def entry ((v (vec S))) -> S (g (vec-len v)))) \"entry\" '(#(1 2 3)) \"none\" 67108864 100000) #(ok 3))\n"
        "(assert-eq \"w2-sb-progn\" (xa-jit-sandbox '((progn (type S i64) (def entry () 42))) \"entry\" '() \"none\" 67108864 100000) #(ok 42))\n"
        "(assert-eq \"w2-sb-dm-tp\" (xa-jit-sandbox '((type (F defmacro) (fn (defmacro) defmacro)) (type (defmacro a) (vec a)) (def entry () 42)) \"entry\" '() \"none\" 67108864 100000) #(ok 42))\n"
        "(assert-eq \"w2-sb-dm-bypass\" (at (xa-jit-sandbox '((def type (x y) (+ x y)) (type (defmacro m () 1) 2) (def entry () 42)) \"entry\" '() \"none\" 67108864 100000) 0) 'err)\n"
        "(assert-eq \"w2-shadow-type\" (let ((type (lambda (x y) (+ x y)))) (type 10 20)) 30)\n"
        ";; 13. Wave T7 typing & effect features (typed lambda/bind, effect-poly def, ?/tuple/future/values)\n"
        "(type OptInt (? i64))\n"
        "(type PairIS (tuple i64 str))\n"
        "(type FutInt (future i64))\n"
        "(type MvIS (values i64 str))\n"
        "(def (poly-eff a !e) ((x a) (f (fn (a) a !e))) -> a !e (funcall f x))\n"
        "(def (poly-eff2 a !e) ((x a) (f (fn (a) a !e))) -> a (!io !e) (funcall f x))\n"
        "(def t7-types ((o (? i64)) (p (tuple i64 str)) (fut (future i64))) -> (values i64 str)\n"
        "  (values (+ (if (null o) 0 o) (+ (at p 0) (force fut))) (at p 1)))\n"
        "(assert-eq \"t7-lam1\" ((lambda ((x i64) y) -> i64 (+ x y)) 40 2) 42)\n"
        "(assert-eq \"t7-lam2\" ((lambda ((x i64)) x) 1) 1)\n"
        "(assert-eq \"t7-lam3\" ((lambda (x) -> i64 x) 1) 1)\n"
        "(assert-eq \"t7-lam4\" ((lambda ((x i64)) -> i64 x) 1) 1)\n"
        "(assert-eq \"t7-bind1\" (bind ((a i64) (b str)) (values 40 \"hi\") (+ a (len b))) 42)\n"
        "(assert-eq \"t7-bind2\" (mv-let ((a i64) b) (values 40 2) (+ a b)) 42)\n"
        "(assert-eq \"t7-poly-eff\" (poly-eff 41 (lambda ((n i64)) -> i64 (+ n 1))) 42)\n"
        "(assert-eq \"t7-poly-eff2\" (poly-eff2 40 (lambda ((n i64)) -> i64 (+ n 2))) 42)\n"
        "(assert-eq \"t7-types\" (bind ((n i64) (s str)) (t7-types 10 (vec 20 \"ok\") (future 12)) (list n s)) '(42 \"ok\"))\n"
        "(assert-eq \"t7-mac-lam\" ((lambda ((my-when (fn (i64) i64))) -> i64 (my-when 9)) (lambda (x) (+ x 1))) 10)\n"
        "(assert-eq \"t7-mac-bind\" (bind ((my-when (fn (i64) i64))) (values (lambda (x) (+ x 2))) (my-when 8)) 10)\n"
        "(assert-eq \"t7-sb-lam-dm\" (xa-jit-sandbox '((def (g a !e) ((x a) (f (fn (a) a !e))) -> a !e (funcall f x)) (def entry () (g 41 (lambda ((x i64)) -> (fn (defmacro) i64) (+ x 1))))) \"entry\" '() \"none\" 67108864 100000) #(ok 42))\n"
        "(assert-eq \"t7-sb-cap-dm\" (at (xa-jit-sandbox '((def (g a !e) ((x a)) -> a (!io (defmacro m () 1)) x) (def entry () (g 1))) \"entry\" '() \"none\" 67108864 100000) 0) 'err)\n"
        ";; 14. Wave T9A: typed &rest params and (pid M) / (or T1 T2 ...) type annotations\n"
        "(type T9Msg (or i64 str bool))\n"
        "(type T9Pid (pid T9Msg))\n"
        "(type (T9Inbox m) (pid (or m str)))\n"
        "(type (T9Either a b) (or a b))\n"
        "(def t9-r0 (&rest xs) xs)\n"
        "(def t9-r1 (a &rest xs) (cons a xs))\n"
        "(defun t9-r2 ((a i64) (b i64) &rest (xs (list i64))) -> (list i64) (cons (+ a b) xs))\n"
        "(def- t9-r3 ((a i64) &rest (xs (list i64))) -> (list i64) (cons a xs))\n"
        "(defun-local t9-r4 (&rest (xs (list (or i64 str)))) -> (list (or i64 str)) xs)\n"
        "(def (t9-rgen a) ((x a) &rest (xs (list a))) -> (list a) (cons x xs))\n"
        "(def t9-unbound-rest (&rest xs) &rest)\n"
        "(def t9-mac-r1 (a &rest my-when) (funcall (car my-when) a))\n"
        "(def t9-mac-r2 (a &rest (my-when (list (fn (i64) i64)))) (funcall (car my-when) a))\n"
        "(assert-eq \"t9-r0\" (t9-r0 1 2 3) '(1 2 3))\n"
        "(assert-eq \"t9-r1\" (t9-r1 1 2 3) '(1 2 3))\n"
        "(assert-eq \"t9-empty\" (t9-r1 1) '(1))\n"
        "(assert-eq \"t9-apply\" (apply t9-r1 1 '(2 3)) '(1 2 3))\n"
        "(def t9-rest-tco (n &rest xs) (if (= n 0) xs (apply t9-rest-tco (- n 1) xs)))\n"
        "(assert-eq \"t9-tco\" (t9-rest-tco 200 'x #(z)) '(x #(z)))\n"
        "(assert-eq \"t9-r2\" (t9-r2 10 20 30 40) '(30 30 40))\n"
        "(assert-eq \"t9-r3\" (t9-r3 7 8 9) '(7 8 9))\n"
        "(assert-eq \"t9-r4\" (t9-r4 1 \"a\") '(1 \"a\"))\n"
        "(assert-eq \"t9-rgen\" (t9-rgen 'k 'v1 'v2) '(k v1 v2))\n"
        "(assert-eq \"t9-lam-r0\" ((lambda (&rest xs) xs) 4 5) '(4 5))\n"
        "(assert-eq \"t9-lam-r1\" ((lambda ((a i64) &rest (xs (list i64))) -> (list i64) (cons a xs)) 1 2 3) '(1 2 3))\n"
        "(assert-eq \"t9-arity-min\" (xa-try (lambda () (t9-r1))) #(err \"Function t9-r1 expects at least 1 args, got 0\"))\n"
        "(assert-eq \"t9-lam-arity\" (xa-try (lambda () ((lambda (a &rest xs) (cons a xs))))) #(err \"Function <lambda> expects at least 1 args, got 0\"))\n"
        "(assert-eq \"t9-rest-unbound-def\" (xa-try (lambda () (t9-unbound-rest '(1)))) #(err \"Unbound symbol: &rest\"))\n"
        "(assert-eq \"t9-rest-unbound-lam\" (xa-try (lambda () ((lambda (&rest xs) &rest) '(1)))) #(err \"Unbound symbol: &rest\"))\n"
        "(def t9-mac-shadow (&rest my-when) (my-when 5))\n"
        "(assert-eq \"t9-macro-shadow\" (xa-try (lambda () (t9-mac-shadow 99))) #(err \"Not callable: (99)\"))\n"
        "(assert-eq \"t9-mac-r1\" (t9-mac-r1 5 (lambda (z) (* z 2))) 10)\n"
        "(assert-eq \"t9-mac-r2\" (t9-mac-r2 5 (lambda (z) (* z 3))) 15)\n"
        "(assert-eq \"t9-mac-lam-r\" ((lambda (a &rest (my-when (list (fn (i64) i64)))) (funcall (car my-when) a)) 5 (lambda (z) (* z 4))) 20)\n"
        "(def t9-pid-or ((p (pid i64)) (u (or i64 str bool) (not (null u))) &rest (xs (list (or i64 str))))\n"
        "  -> (or (pid (or i64 str)) i64) !actors (requires (> p 0))\n"
        "  (or nil (+ p (+ u (len xs)))))\n"
        "(def t9-or-body ((u (or i64 str))) -> (or i64 str)\n"
        "  (or nil 1)\n"
        "  (+ u 1))\n"
        "(def (t9-poly-pid m !e) ((p (pid m)) (u (or m str)) (f (fn ((pid m)) (or m str) !e))) -> (or m str) (!io !e)\n"
        "  (or nil (funcall f p)))\n"
        "(assert-eq \"t9-pid-or\" (t9-pid-or 10 30 1 \"x\") 42)\n"
        "(assert-eq \"t9-or-body\" (t9-or-body 41) 42)\n"
        "(assert-eq \"t9-poly-pid\" (t9-poly-pid 40 \"hi\" (lambda ((q (pid i64))) -> (or i64 str) (+ q 2))) 42)\n"
        "(assert-eq \"t9-lam-pid-or\" ((lambda ((p (pid i64)) (u (or i64 str)) &rest (xs (list (or i64 str)))) -> (pid (or i64 str)) (+ p (+ u (len xs)))) 10 30 1 2) 42)\n"
        "(assert-eq \"t9-bind-pid-or\" (bind ((p (pid i64)) (u (or i64 str bool))) (values 10 32) (+ p u)) 42)\n"
        "(assert-eq \"t9-mvlet-pid-or\" (mv-let ((p (pid (or i64 str))) (u (or i64 str))) (values 20 22) (+ p u)) 42)\n"
        "(assert-eq \"t9-let-pid-or\" (let (((p (pid i64)) 10) ((u (or i64 str bool)) 32)) (+ p u)) 42)\n"
        "(assert-eq \"t9-let*-pid-or\" (let* (((p (pid (or i64 str))) 10) ((u (or i64 str)) (+ p 32))) u) 42)\n"
        "(assert-eq \"t9-parlet-pid-or\" (par-let (((p (pid i64)) 20) ((u (or i64 str)) 22)) (+ p u)) 42)\n"
        "(assert-eq \"t9-sb-pid-or\" (xa-jit-sandbox\n"
        "  '((type M (or i64 defmacro))\n"
        "    (type P (pid (or i64 defmacro)))\n"
        "    (def entry ((p (pid defmacro)) (u (or i64 defmacro)) &rest (xs (list (or i64 defmacro)))) -> (or i64 defmacro)\n"
        "      (let (((a (pid defmacro)) p) ((b (or i64 defmacro)) u))\n"
        "        (bind ((c (pid defmacro)) (d (or i64 defmacro))) (values a b)\n"
        "          ((lambda ((x (pid defmacro)) (y (or i64 defmacro))) -> (or i64 defmacro) (+ x (+ y (len xs)))) c d)))))\n"
        "  \"entry\" '(10 30 1 2) \"none\" 67108864 100000) #(ok 42))\n"
        ";; 15. Wave T9C: (trait ...) declarations, (impl ...) lowering and constrained generic def headers\n"
        "(trait (T9COrd a) (t9c-cmp ((x a) (y a)) -> i64) (t9c-eq ((x a) (y a)) -> bool))\n"
        "(trait T9CShow (t9c-show ((x any)) -> str))\n"
        "(impl (T9COrd i64)\n"
        "  (def t9c-cmp ((x i64) (y i64)) -> i64 (cond ((< x y) -1) ((> x y) 1) (t 0)))\n"
        "  (def t9c-eq ((x i64) (y i64)) -> bool (equal x y)))\n"
        "(impl (T9COrd str) (defun t9c-cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n"
        "(impl (T9CShow i64) (def t9c-show ((x i64)) -> str (cat \"i\" (str x))))\n"
        "(impl (T9CShow vec) (def (t9c-gid b) ((x b)) -> b x))\n"
        "(def (t9c-max (a T9COrd) (b T9CShow) !e) ((x a) (y a) (tag b)) -> a (if (< (t9c-cmp x y) 0) y x))\n"
        "(def- (t9c-min (a T9COrd)) ((x a) (y a)) -> a (if (< (t9c-cmp x y) 0) x y))\n"
        "(defun (t9c-same (a T9COrd)) ((x a) (y a)) -> bool (t9c-eq x y))\n"
        "(defun-local (t9c-pick (a T9COrd) !e) ((x a) (y a) (f (fn (a) a !e))) -> a !e (funcall f (t9c-max x y 0)))\n"
        "(assert-eq \"t9c-lowered\" (list (__xat_impl_t9cord_i64_t9c_cmp 1 2) (__xat_impl_t9cshow_i64_t9c_show 9)\n"
        "                                (__xat_impl_t9cshow_vec_t9c_gid 'k)) '(-1 \"i9\" k))\n"
        "(assert-eq \"t9c-dispatch\" (list (t9c-cmp 5 3) (t9c-cmp \"ab\" \"z\") (t9c-eq 4 4) (t9c-show 9)) '(1 1 t \"i9\"))\n"
        "(assert-eq \"t9c-constrained\" (list (t9c-max 3 8 1) (t9c-min 3 8) (t9c-same 2 2)\n"
        "                                    (t9c-pick 1 2 (lambda (v) v))) '(8 3 t 2))\n"
        "(assert-eq \"t9c-no-impl\" (xa-try (lambda () (t9c-cmp 1.5 2.5)))\n"
        "  #(err \"No trait impl of t9c-cmp for this argument type\"))\n"
        ";; An impl never steals a name the program already owns: only its lowered __xat_impl_* function is added.\n"
        "(def t9c-owned (x) 1)\n"
        "(impl (T9COrd sym) (def t9c-owned ((s sym)) -> i64 2))\n"
        "(assert-eq \"t9c-keeps-owner\" (list (t9c-owned 'k) (__xat_impl_t9cord_sym_t9c_owned 'k)) '(1 2))\n"
        "(impl (T9COrd str) (def len ((s str)) -> i64 999))\n"
        "(assert-eq \"t9c-keeps-builtin\" (list (len \"abcd\") (__xat_impl_t9cord_str_len \"abcd\")) '(4 999))\n"
        ";; Macros expand inside impl method bodies, and a trait signature never runs a macro of the same name.\n"
        "(defmacro t9c-twice (x) (list '+ x x))\n"
        "(trait (T9CDup a) (t9c-twice ((x a)) -> a))\n"
        "(impl (T9CDup i64) (def t9c-dup ((x i64)) -> i64 (t9c-twice x)))\n"
        "(assert-eq \"t9c-macro-body\" (t9c-dup 21) 42)\n"
        "(assert-eq \"t9-rest-arity-before-fuel\" (xa-jit-sandbox\n"
        "  '((def entry () ((lambda (a &rest xs) a))))\n"
        "  \"entry\" '() \"none\" 67108864 1) #(err \"Function <lambda> expects at least 1 args, got 0\"))\n"
        "(assert-eq \"t9-rest-vmcall-arity-before-fuel\" (xa-jit-sandbox\n"
        "  '((def entry () (pmap (lambda (a b &rest xs) a) '(1))))\n"
        "  \"entry\" '() \"none\" 67108864 1) #(err \"Function <lambda> expects at least 2 args, got 1\"))\n"
        "'macro-self-test-ok\n";

    VM vm2;
    vm_init(&vm2, gc_stress);
    Val res2 = vm_run_source(&vm2, macro_prog, strlen(macro_prog), NULL);
    Val sv2 = format_sexp_val(&vm2, res2);
    bool ok2 = is_sym(res2) && strcmp(vm2.syms[sym_id(res2)].name, "macro-self-test-ok") == 0;
    size_t gcs2 = vm2.gc_count;
    char res2s[64];
    snprintf(res2s, sizeof(res2s), "%s", ((ObjStr *)as_obj(sv2))->data);
    vm_destroy(&vm2);

    /* Negative defmacro registration tests (H3/R2-L2), empty progn (M2), & progn loop cap (R2-L3) */
    bool ok3 = s0_selftest_generations() && s0_selftest_pmap_and_codec(gc_stress);
    if (!ok3) fprintf(stderr, "[stage0_vm --self-test] generational GC / pmap / codec block FAILED\n");
    bool limit_ok = s0_selftest_worker_limit();
    int heap_rc = s0_selftest_worker_heap();
    if (!limit_ok) heap_rc = S0_ST_FAIL;
    if (heap_rc != S0_ST_PASS && heap_rc != S0_ST_SKIP) {
        fprintf(stderr, "[stage0_vm --self-test] worker heap block FAILED\n");
        ok3 = false;
    }
    static const char *const bad_macros[] = {
        "(defmacro if (x) x)", "(defmacro match (x) x)", "(defmacro dup (x x) x)",
        "(defmacro badt (t) t)", "(defmacro duprest (x &rest x) x)", "(defmacro dupdot (x . x) x)",
        "(type OnlyOne)", "(type (EmptyTp) i64)", "(type (BadTp 123) i64)",
        "(type (DupTp a a) (pair a a))", "(type (ResTp t) i64)", "(type t i64)",
        "(def (empty-tp) (x) x)", "(def (bad-tp 42) (x) x)", "(def (dup-tp a a) ((x a)) x)",
        "(def (res-tp t) ((x i64)) x)", "(def (bad !io) ((x i64)) x)", "(def (bad !pure) ((x i64)) x)",
        "(def (bad !vec) ((x i64)) x)", "(def (bad !u8-vec) ((x i64)) x)", "(def (bad !) ((x i64)) x)",
        "(def (dup-eff a !e !e) ((x a)) x)", "(def bad-p1 ((x)) x)", "(def bad-p2 ((x . 123)) x)",
        "(def bad-p3 ((x i64 (> x 0) extra)) x)", "((lambda ((x)) x) 1)", "((lambda ((x . 123)) x) 1)",
        "((lambda ((x i64 (> x 0))) x) 1)", "((lambda ((x i64 (> x 0) extra)) x) 1)",
        "(lambda ((v !vec)) v)", "(lambda ((v (!vec i64))) v)", "(lambda ((x i64)) -> !vec x)",
        "(lambda ((x i64) x) x)", "(lambda (x) -> i64)", "(bind ((v !vec)) (vec 1) v)",
        "(bind ((v (!vec i64))) (vec 1) v)", "(bind ((a)) (values 1) a)",
        "(bind ((a i64 extra)) (values 1) a)", "(bind ((a i64) (a str)) (values 1 \"x\") a)",
        /* bc965f5 audit: improper and/or/if/case are clean compile errors (no as_pair type confusion) */
        "(and . 1)", "(or . 1)", "(and . \"hello\")", "(and 1 . 2)", "(if nil 1 . 2)",
        "(if nil 1 2 3 4)", "(case 1 (else 2) . 3)", "(case 1 (else 2) 999)", "(catch-return (return-val . 42))",
        "'#(a . '.)", "(case 1 (else 2) (1 (if)))", "(case 1 (1 'a) (2 'b) (else 'c) (3 (if)))",
        "(case 'x (else 2) (y (return-val 1 2)))", "(if nil (let ((x 1) (x 2) . 999) 1) 42)",
        "(if nil (let ((x 1) (x 2)) (and . 1)) 42)", "(if nil (let ((1 2) (y . 3)) 1) 42)",
        "(def mk (n d) (if (<= n 0) d (mk (- n 1) (cons d d)))) (defmacro mkdag () (list 'quasiquote (mk 30 1))) (mkdag)"
    };
    for (size_t bi = 0; bi < sizeof(bad_macros) / sizeof(bad_macros[0]); bi++) {
        VM bvm; vm_init(&bvm, gc_stress);
        if (!s0_selftest_source_raises(&bvm, bad_macros[bi])) ok3 = false;
        vm_destroy(&bvm);
    }
    /* Verify exact uniqueness error message for lambda/bind and bodyless lambda macro-ret safety */
    {
        static const S0RejCase l2_rej[] = {
            { "(lambda ((v !vec)) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda ((v (!vec i64))) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda ((v \"!vec\")) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda ((x i64)) -> !vec x)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda ((x i64)) -> \"!vec\" x)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(bind ((v !vec)) (vec 1) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(bind ((v (!vec i64))) (vec 1) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(bind ((v \"!vec\")) (vec 1) v)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(defmacro boom () (error \"MACRO-RAN-IN-RET-TYPE\")) (lambda (x) -> (boom))",
              "lambda requires body after -> return type" },
            { "(lambda (x) ->)", "lambda requires body after -> return type" },
            { "(def (bad-tp a/b) (x) x)", "Invalid type parameter a/b in def" },
            { "(def (bad-ep !a/b) (x) x)", "Invalid effect parameter !a/b in def" },
            { "(type (BadT a/b) a/b)", "Invalid type parameter a/b in type" },
            { "(xa-jit-sandbox '((def f () 1)) \"f\" '() 42 67108864 100000)",
              "xa-jit-sandbox expects string or vector capabilities" },
            { "(xa-jit-sandbox-stats '((def f () 1)) \"f\" '() 'none 67108864 100000)",
              "xa-jit-sandbox expects string or vector capabilities" },
            { "(xa-jit-sandbox '((def f () 1)) \"f\" '() nil 67108864 100000)",
              "xa-jit-sandbox expects string or vector capabilities" },
            { "(xa-jit-sandbox '((def f () 1)) \"f\" '() '(\"none\") 67108864 100000)",
              "xa-jit-sandbox expects string or vector capabilities" }
        };
        if (!s0_st_rej(gc_stress, "L2/caps", l2_rej, sizeof(l2_rej) / sizeof(l2_rej[0]), false)) ok3 = false;

        /* Wave T9A: &rest validation rejections and macro-unexpanded (pid ...) type checks */
        static const S0RejCase t9a_rej[] = {
            { "(def f (&rest) 1)", "Malformed &rest in def: missing rest parameter" },
            { "(defun f (x &rest) x)", "Malformed &rest in defun: missing rest parameter" },
            { "(def- f (&rest) 1)", "Malformed &rest in def-: missing rest parameter" },
            { "(defun-local f (&rest) 1)", "Malformed &rest in defun-local: missing rest parameter" },
            { "(lambda (&rest) 1)", "Malformed &rest in lambda: missing rest parameter" },
            { "(lambda (x &rest) x)", "Malformed &rest in lambda: missing rest parameter" },
            { "(def f (&rest . xs) xs)", "Malformed def params" },
            { "(lambda (&rest . xs) xs)", "Malformed lambda params" },
            { "(def f (&rest xs . y) xs)", "Malformed def params" },
            { "(lambda (&rest xs . y) xs)", "Malformed lambda params" },
            { "(def f (&rest (xs)) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(def f (&rest 123) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(def f (&rest nil) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(def f (&rest ((xs) (list i64))) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(def f (&rest (xs . i64)) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(def f (&rest (xs i64 p extra)) 1)", "def parameter must be symbol or (name Type [pred])" },
            { "(lambda (&rest (xs)) 1)", "Malformed lambda params" },
            { "(lambda (&rest 123) 1)", "Malformed lambda params" },
            { "(lambda (&rest nil) 1)", "Malformed lambda params" },
            { "(lambda (&rest (xs . i64)) 1)", "Malformed lambda params" },
            { "(lambda (&rest (xs (list i64) (pairp xs))) xs)", "Malformed lambda params" },
            { "(lambda (&rest (xs !vec)) xs)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda (&rest (xs (!vec i64))) xs)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(lambda (&rest (xs \"!vec\")) xs)", "Type error: uniqueness annotation ! is not supported in lambda/bind" },
            { "(def f (&rest xs y) xs)", "Parameters are not allowed after &rest in def" },
            { "(def- f (a &rest (xs (list i64)) b) xs)", "Parameters are not allowed after &rest in def-" },
            { "(lambda (&rest xs y) xs)", "Parameters are not allowed after &rest in lambda" },
            { "(def f (&rest &rest) 1)", "Duplicate &rest in def" },
            { "(def f (&rest xs &rest ys) xs)", "Duplicate &rest in def" },
            { "(def f (&rest xs y &rest zs) xs)", "Duplicate &rest in def" },
            { "(lambda (&rest &rest) 1)", "Duplicate &rest in lambda" },
            { "(lambda (&rest xs &rest ys) xs)", "Duplicate &rest in lambda" },
            { "(def f (x &rest x) x)", "Duplicate parameter x in def" },
            { "(def f (x x) x)", "Duplicate parameter x in def" },
            { "(def f (&rest (xs !vec)) xs)", "Type error: &rest parameter cannot be unique" },
            { "(def f (&rest (xs (list i64) (pairp xs))) xs)", "Invalid &rest parameter specification" },
            { "(defun-local f ((x i64) &rest (x (list i64))) x)", "Duplicate parameter x in defun-local" },
            { "(lambda (x &rest x) x)", "Duplicate parameter x in lambda" },
            { "(lambda ((x i64) &rest (x (list i64))) x)", "Duplicate parameter x in lambda" },
            { "(def f ((&rest i64)) 1)", "Invalid parameter name &rest in def" },
            { "(def f (&rest (&rest (list i64))) 1)", "Invalid parameter name &rest in def" },
            { "(lambda ((&rest i64)) 1)", "Invalid parameter name &rest" },
            { "(lambda (&rest (&rest (list i64))) 1)", "Invalid parameter name &rest" },
            { "(bind (&rest) (values 1) 1)", "Invalid parameter name &rest" },
            { "(bind ((&rest i64)) (values 1) 1)", "Invalid parameter name &rest" },
            { "(mv-let (&rest) (values 1) 1)", "Invalid parameter name &rest" },
            { "(let ((&rest 1)) 1)", "Invalid let binding" },
            { "(let (((&rest i64) 1)) 1)", "Invalid let binding" },
            { "(let* ((&rest 1)) 1)", "Invalid let* binding" },
            { "(let* (((&rest i64) 1)) 1)", "Invalid let* binding" },
            { "(par-let ((&rest 1)) 1)", "Invalid par-let binding" }
        };
        if (!s0_st_rej(gc_stress, "T9A", t9a_rej, sizeof(t9a_rej) / sizeof(t9a_rej[0]), false)) ok3 = false;
        static const char pid_mac_src[] =
            "(defmacro pid (x) '(error \"PID-MACRO-RAN\"))\n"
            "(type T9MP (pid i64))\n"
            "(def t9m-f ((p (pid i64)) &rest (xs (list (pid i64)))) -> (pid (or i64 str))\n"
            "  (let (((a (pid i64)) p))\n"
            "    (let* (((b (pid (or i64 str))) (+ a (len xs))))\n"
            "      (par-let (((c (pid i64)) b))\n"
            "        (bind ((d (pid i64))) (values c)\n"
            "          ((lambda ((e (pid i64))) -> (pid str) e) d))))))\n"
            "(t9m-f 40 1 2)\n";
        if (!s0_st_sexp(gc_stress, "T9A pid-macro", pid_mac_src, sizeof(pid_mac_src) - 1u, "42")) ok3 = false;
        /* Wave-T9B: effect-parameterized `type` headers and length-indexed vector types. */
        static const char t9b_src[] =
            "(defmacro vec (x) '(error \"VEC-MACRO-RAN\"))\n"
            "(defmacro f64-vec (x) '(error \"F64VEC-MACRO-RAN\"))\n"
            "(defmacro u8-vec (x) '(error \"U8VEC-MACRO-RAN\"))\n"
            "(type (T9BEff !e) (fn () i64 !e))\n"
            "(type T9BV4 (vec i64 4))\n"
            "(type T9BF16 (f64-vec 16))\n"
            "(def t9b-plain ((v (vec i64 4))) -> (vec i64 4) v)\n"
            "(def (t9b-eff !e) ((v (vec i64 4)) (f (fn () i64 !e))) -> (vec i64 4) !e v)\n"
            "(def t9b-typed ((a (f64-vec 16)) (b (i64-vec 15)) (c (f32-vec 8))\n"
            "                (d (i32-vec 4)) (e (u8-vec 16))) -> i64\n"
            "  (let (((x (vec i64 4)) #(1 2 3 4)))\n"
            "    (let* (((y (? (f64-vec 16))) a))\n"
            "      (par-let (((z (or (i64-vec 15) nil)) b))\n"
            "        (bind ((w (u8-vec 16))) (values e)\n"
            "          ((lambda ((q (f32-vec 8))) -> (? (i32-vec 4)) d) c))))))\n"
            "(def t9b-rest ((h (vec i64 4)) &rest (xs (list (f64-vec 16)))) -> (vec i64 4) h)\n"
            "(len (list (t9b-plain #(1 2 3 4)) (t9b-eff #(1 2 3 4) (lambda () 1))\n"
            "           (t9b-typed 1 2 3 4 5) (t9b-rest #(1 2 3 4) 7)))\n";
        if (!s0_st_sexp(gc_stress, "T9B", t9b_src, sizeof(t9b_src) - 1u, "4")) ok3 = false;
        static const S0RejCase t9b_rej[] = {
            { "(type (T9BBad !io) i64)", "Invalid effect parameter !io in type" },
            { "(type (T9BBad !f64-vec) i64)", "Invalid effect parameter !f64-vec in type" },
            { "(type (T9BBad !a/b) i64)", "Invalid effect parameter !a/b in type" },
            { "(type (T9BBad !e !e) i64)", "Duplicate type parameter !e in type" },
            { "(type (T9BBad a/b) i64)", "Invalid type parameter a/b in type" }
        };
        if (!s0_st_rej(gc_stress, "T9B", t9b_rej, sizeof(t9b_rej) / sizeof(t9b_rej[0]), false)) ok3 = false;
        /* Wave-T12: literal (singleton) symbol types `(quote <sym>)`. */
        static const char t12_src[] =
            "(type T12Method (or 'get 'post))\n"
            "(def t12-one ((m 'get)) -> 'ok 'ok)\n"
            "(def t12-many ((m T12Method) (n (? 'ok)) (l (list (or 'a 'b)))\n"
            "               (mm (map (or 'get 'post) str)) (f (fn ((or 'get 'post)) i64))) -> i64 1)\n"
            "(def (t12-eff !e) ((m 'get) (f (fn () i64 !e))) -> 'get !e m)\n"
            "(def t12-rest ((h 'get) &rest (xs (list 'post))) -> 'get h)\n"
            "(def t12-binders ((m 'get)) -> i64\n"
            "  (let (((x 'get) m))\n"
            "    (let* (((y (? 'ok)) nil))\n"
            "      (par-let (((z (or 'get nil)) x))\n"
            "        (bind ((w 'get)) (values z)\n"
            "          ((lambda ((q 'get)) -> (? 'ok) nil) w))))))\n"
            "(len (list (t12-one 'get) (t12-many 'get nil nil nil (lambda ((a 'get)) 1))\n"
            "           (t12-eff 'get (lambda () 1)) (t12-rest 'get 'post) (t12-binders 'get)))\n";
        if (!s0_st_sexp(gc_stress, "T12", t12_src, sizeof(t12_src) - 1u, "5")) ok3 = false;
        /* Wave-T9C: malformed trait/impl/constrained-generic rejections. */
        static const S0RejCase t9c_rej[] = {
            { "(trait)", "Malformed trait declaration" },
            { "(trait (T9CBad !io))", "Invalid effect parameter !io in trait" },
            { "(trait (T9CBad a a))", "Duplicate type parameter a in trait" },
            { "(trait T9CBad (m))", "Malformed trait method parameter list in m" },
            { "(trait T9CBad (1 ()))", "Malformed trait method name" },
            { "(impl)", "Malformed impl declaration" },
            { "(impl (T9COnly))", "Malformed impl header" },
            { "(impl (T9CT i64) (foo 1))", "Malformed impl header" },
            { "(impl (T9CT i64) (:foo 1))", "Malformed impl method" },
            { "(impl (T9CT i64) (def m))", "Malformed impl method" },
            { "(def (t9c-f (a)) ((x a)) x)", "requires at least one trait constraint" },
            { "(def (t9c-f (a !io)) ((x a)) x)", "Invalid trait constraint !io in def" },
            { "(def (t9c-f (a T9CO) (a T9CS)) ((x a)) x)", "Duplicate type parameter a in def" },
            { "(def (t9c-f (!e T9CO)) ((x i64)) x)", "Effect parameter !e in def cannot carry trait constraints" },
            { "(def (t9c-f (a/b T9CO)) ((x i64)) x)", "Invalid type parameter a/b in def" }
        };
        if (!s0_st_rej(gc_stress, "T9C", t9c_rej, sizeof(t9c_rej) / sizeof(t9c_rej[0]), false)) ok3 = false;
        /* Wave-T15: multi-parameter traits, `:where` tails and associated types. */
        static const char t15_src[] =
            "(trait (T15Ord a) (t15cmp ((x a) (y a)) -> i64))\n"
            "(impl (T15Ord i64) (def t15cmp ((x i64) (y i64)) -> i64 (- x y)))\n"
            "(trait (T15Conv a b) (t15conv ((x a)) -> b))\n"
            "(impl (T15Conv i64 str) (def t15conv ((x i64)) -> str \"s\"))\n"
            "(trait (T15Show a) (:type T15Elem) (t15shw ((v a)) -> str))\n"
            "(impl (a) (T15Conv (list a) str) (:type T15Unused a) (def t15conv ((x (list a))) -> str \"l\"))\n"
            "(trait (T15Speed a b) (m-fast ((x a) (y b)) -> i64) (m_fast ((x a) (y b)) -> i64))\n"
            "(impl (T15Speed i64 str) (def m-fast ((x i64) (y str)) -> i64 1) (def m_fast ((x i64) (y str)) -> i64 2))\n"
            "(impl (T15Speed str i64) (def m-fast ((x str) (y i64)) -> i64 3) (def m_fast ((x str) (y i64)) -> i64 4))\n"
            "(def (t15-g a b :where (T15Conv a b) (= (T15Elem a) i64)) ((x a)) -> a x)\n"
            "(list (__xat_impl_t15ord_i64_t15cmp 5 2)\n"
            "      (__xat_impl_7xt15conv__3xi64__3xstr__7xt15conv 1)\n"
            "      (__xat_impl_7xt15conv__4xlist__3xstr__7xt15conv (list 1))\n"
            "      (__xat_impl_8xt15speed__3xi64__3xstr__8xm_2dfast 1 \"a\")\n"
            "      (__xat_impl_8xt15speed__3xi64__3xstr__8xm_5ffast 1 \"a\")\n"
            "      (m-fast \"b\" 1) (m_fast 1 \"b\") (t15-g 9))\n";
        if (!s0_st_sexp(gc_stress, "T15", t15_src, sizeof(t15_src) - 1u, "(3 \"s\" \"l\" 1 2 3 2 9)")) ok3 = false;
        static const S0RejCase t15_rej[] = {
            { "(def (t15-f a :where) ((x a)) x)", "Type error: :where needs at least one constraint" },
            { "(def (t15-f a :foo) ((x a)) x)", "Type error: keyword :foo is not a type parameter" },
            { "(def (t15-f a :where 5) ((x a)) x)", "Malformed :where constraint" },
            { "(trait (T15W a :where (Show a)) (bm ((x a)) -> i64))", "is not a type parameter of a trait" },
            { "(trait (T15B a) (:type))", "Malformed associated type declaration" },
            { "(trait (T15B a) (:type 5))", "Malformed associated type declaration" },
            { "(impl (T15B i64) (:type E))", "Malformed associated type binding" },
            { "(impl (T15B i64) (:type E i64 str))", "Malformed associated type binding" },
            { "(trait (T15B a b) (m-x ((v a) (w b)) -> i64) (m_x ((v a) (w b)) -> i64))\n"
              "(impl (T15B i64 i64) (def m-x ((v i64) (w i64)) -> i64 1) (def m-x ((v i64) (w i64)) -> i64 2))\n"
              "(impl (T15B i64 i64) (def m_x ((v i64) (w i64)) -> i64 3))\n"
              "(trait (T15C a) (m-y ((v a)) -> i64) (m_y ((v a)) -> i64))\n"
              "(impl (T15C i64) (def m-y ((v i64)) -> i64 1) (def m_y ((v i64)) -> i64 2))",
              "is already owned by another impl method" },
            { "(trait (T15P a b) (t15pp ((x a) (y b)) -> i64))\n"
              "(impl (T15P i64 str) (def t15pp ((x i64) (y str)) -> i64 1))\n"
              "(impl (T15P int str) (def t15pp ((x int) (y str)) -> i64 2))\n"
              "(t15pp 1 \"a\")", "t15pp" }
        };
        if (!s0_st_rej(gc_stress, "T15", t15_rej, sizeof(t15_rej) / sizeof(t15_rej[0]), false)) ok3 = false;
        /* Wave-T18A: reserved names, `->>` bad heads, and Stage-0 rejection of reached T18 forms. */
        static const char t18a_ok_src[] =
            "(type T18Req (record (:method str) (:path str) (:timeout :opt i64)))\n"
            "(def t18-host ((r T18Req)) -> i64 (len (get r ':path)))\n"
            "(def record (x) (+ x 1))\n"
            "(defmacro t18-boom (x) '(error \"BOOM\"))\n"
            "(defmacro t18-emit-is () '(if-some (x 1) x 0))\n"
            "(list (t18-host (map ':method \"GET\" ':path \"/ab\"))\n"
            "      (record 41)\n"
            "      (if nil (if-some (x 1) x 0) 1)\n"
            "      (if nil (when-some (x 1) x) 2)\n"
            "      (if nil (if-match (record (:a x)) (map) x 0) 3)\n"
            "      (if nil (when-match (: n i64) 7 n) 4)\n"
            "      (if nil (match (map) ((record (:a x)) x)) 5)\n"
            "      (if nil (match 7 ((: n i64) n)) 6)\n"
            "      (if nil (recv-match ((record (:a x)) x) ((:after 1) 0)) 7)\n"
            "      (if nil (if-some (t18-boom 1) t18-boom) 8)\n"
            "      (car '(if-some (x 1) x))\n"
            "      (car '(record (:a x)))\n"
            "      (car '(: n i64))\n"
            "      (equal (xa-try (lambda () (t18-emit-is)))\n"
            "             #(err \"Stage-0: if-some is not supported (compiler modules may not use Wave-T18 forms)\"))\n"
            "      (equal (xa-try (lambda () (match 1 ('(record (:a x)) 1) ('(: n i64) 2) (#((record (:b y))) 3))))\n"
            "             #(err \"Unbound symbol: match\")))\n";
        if (!s0_st_sexp(gc_stress, "T18A", t18a_ok_src, sizeof(t18a_ok_src) - 1u,
                        "(3 42 1 2 3 4 5 6 7 8 if-some record : t t)")) ok3 = false;
        static const char t18a_nul_src[] = "(def |if-some\0x| (x) (+ x 1)) (->> 5 |if-some\0x|)\n";
        if (!s0_st_sexp(gc_stress, "T18A NUL", t18a_nul_src, sizeof(t18a_nul_src) - 1u, "6")) ok3 = false;
        static const char t18a_shadow_src[] =
            "(defmacro t18-m42 () 42)\n"
            "(def record (x) (lambda () x))\n"
            "(def : (a b) (lambda () (+ a b)))\n"
            "(def match (v cl) (list v cl))\n"
            "(def recv-match (cl) cl)\n"
            "(def call-gmatch () (match 7 ((record (t18-m42)))))\n"
            "(def call-grecv () (list (recv-match ((record (t18-m42)))) (recv-match ((: 40 2)))))\n"
            "(def call-lex ()\n"
            "  (let ((match (lambda (v cl) (list 'loc v cl)))\n"
            "        (recv-match (lambda (cl) (list 'rloc cl))))\n"
            "    (list (match 7 ((record (t18-m42))))\n"
            "          ((lambda () (match 8 ((: 40 2)))))\n"
            "          (recv-match ((record 9))))))\n"
            "(list (call-gmatch) (call-grecv) (call-lex))\n";
        if (!s0_st_sexp(gc_stress, "T18A shadow", t18a_shadow_src, sizeof(t18a_shadow_src) - 1u,
                        "((7 42) (42 42) ((loc 7 42) (loc 8 42) (rloc 9)))")) ok3 = false;
        static const S0RejCase t18a_rej[] = {
            { "(defmacro if-some (x) x)", "Cannot define macro with reserved name if-some" },
            { "(defmacro when-some (x) x)", "Cannot define macro with reserved name when-some" },
            { "(defmacro if-match (x) x)", "Cannot define macro with reserved name if-match" },
            { "(defmacro when-match (x) x)", "Cannot define macro with reserved name when-match" },
            { "(def if-some (x) x)", "Cannot define function with reserved name if-some" },
            { "(defun when-some (x) x)", "Cannot define function with reserved name when-some" },
            { "(def- if-match (x) x)", "Cannot define function with reserved name if-match" },
            { "(defun-local when-match (x) x)", "Cannot define function with reserved name when-match" },
            { "(def (if-some a) ((x a)) x)", "Cannot define function with reserved name if-some" },
            { "(->> 1 if-some)", "Invalid ->> step: if-some" },
            { "(->> 1 (when-some (x 2) x))", "Invalid ->> step: (when-some (x 2) x)" },
            { "(->> 1 if-match)", "Invalid ->> step: if-match" },
            { "(->> 1 (when-match _ 2))", "Invalid ->> step: (when-match _ 2)" },
            { "(if-some (x 1) x 0)",
              "Stage-0: if-some is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(if-some ((x 1) ((y i64) (+ x 2))) (list x y) 'none)",
              "Stage-0: if-some is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(when-some (x 1) x)",
              "Stage-0: when-some is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(if-match (record (:a x)) (map ':a 1) x -1)",
              "Stage-0: if-match is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(when-match (: n i64) 7 n)",
              "Stage-0: when-match is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(match (map ':a 1) ((record (:a x)) x))",
              "Stage-0: record pattern is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(match (cons (map ':a 1) nil) ((cons (record (:a x) &open) _) x))",
              "Stage-0: record pattern is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(match 7 (nil 0) ((: n i64) n))",
              "Stage-0: type pattern is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(match #(7 8) ((vec (: n i64) _) n))",
              "Stage-0: type pattern is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(recv-match ((:after 1) 0) ((record (:k v)) v))",
              "Stage-0: record pattern is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(recv-match ((:after 1) 0) ((or (: n i64) (: n str)) n))",
              "Stage-0: type pattern is not supported (compiler modules may not use Wave-T18 forms)" }
        };
        if (!s0_st_rej(gc_stress, "T18A", t18a_rej, sizeof(t18a_rej) / sizeof(t18a_rej[0]), true)) ok3 = false;
        /* Wave-T18 Pillar B: effect-parameterized traits, dyn annotations, and pack-dyn rejection. */
        static const char t18b_src[] =
            "(trait (T18Store s !e)\n"
            "  (t18get ((x s) (k str)) -> (? str) !e)\n"
            "  (t18put ((x s) (k str) (v str)) -> s (!e !fs))\n"
            "  (def t18has ((x s) (k str)) -> bool !e (not (null (t18get x k)))))\n"
            "(impl (T18Store i64)\n"
            "  (def t18get ((x i64) (k str)) -> (? str) (cat (number-to-string x) k))\n"
            "  (def t18put ((x i64) (k str) (v str)) -> i64 !fs x))\n"
            "(impl (T18Store str !fs)\n"
            "  (def t18get ((x str) (k str)) -> (? str) !fs (cat x k))\n"
            "  (def t18put ((x str) (k str) (v str)) -> str !fs v))\n"
            "(impl (T18Store (list str) (!io !fs))\n"
            "  (def t18get ((x (list str)) (k str)) -> (? str) (!io !fs) k)\n"
            "  (def t18put ((x (list str)) (k str) (v str)) -> (list str) (!io !fs) x))\n"
            "(impl (s !e :where (T18Store s !e)) (T18Store (pair s s) !e)\n"
            "  (def t18get ((x (pair s s)) (k str)) -> (? str) !e (t18get (car x) k))\n"
            "  (def t18put ((x (pair s s)) (k str) (v str)) -> (pair s s) (!e !fs) x))\n"
            "(def (t18-lookup a !e :where (T18Store a !e)) ((st a) (k str)) -> str !e (t18get st k))\n"
            "(def t18-dyn-annot ((xs (list (dyn (T18Store !fs))))) -> (? (dyn T18Store)) nil)\n"
            "(def t18-pack-wrap (x) (pack-dyn (T18Store !fs) x))\n"
            "(list (__xat_impl_t18store_str_t18get \"a\" \"b\") (t18get 7 \"k\") (t18get \"hi\" \"!\")\n"
            "      (t18-lookup 9 \"z\") (t18-dyn-annot nil) (at (xa-try (lambda () (t18-pack-wrap 1))) 1))\n";
        if (!s0_st_sexp(gc_stress, "T18B", t18b_src, sizeof(t18b_src) - 1u,
                        "(\"ab\" \"7k\" \"hi!\" \"9z\" nil \"Stage-0: pack-dyn is not supported (compiler modules may not use Wave-T18 forms)\")")) ok3 = false;
        static const S0RejCase t18b_rej[] = {
            { "(trait (T18Bad s) (m ((x s)) -> i64 !x))",
              "Trait error: undeclared effect variable !x in method m of trait t18bad" },
            { "(trait (T18Bad2 s !e) (m ((x s)) -> i64 (!e !y)))",
              "Trait error: undeclared effect variable !y in method m of trait t18bad2" },
            { "(trait (T18Bad3 s !e) (def dm ((x s)) -> i64 !z 1))",
              "Trait error: undeclared effect variable !z in method dm of trait t18bad3" },
            { "(defmacro pack-dyn (x) x)", "Cannot define macro with reserved name pack-dyn" },
            { "(->> 1 (pack-dyn (Source !fs)))", "Invalid ->> step" },
            { "(pack-dyn (Source !fs) 1)",
              "Stage-0: pack-dyn is not supported (compiler modules may not use Wave-T18 forms)" },
            { "(impl (T18Store !fs) (def t18get ((x i64) (k str)) -> (? str) k))", "Malformed impl header" },
            { "(impl (T18Store !fs str) (def t18get ((x str) (k str)) -> (? str) k))", "Malformed impl header" }
        };
        if (!s0_st_rej(gc_stress, "T18B", t18b_rej, sizeof(t18b_rej) / sizeof(t18b_rej[0]), false)) ok3 = false;
        /* Wave-T9C shadowing & Wave-T11 int/num/:super/default/parameterized-impl. */
        static const char t9c_shadow_src[] =
            "(defmacro trait (x) (list '+ x 1)) (def impl (x y) (* x y)) (list (trait 41) (impl 6 7))\n";
        if (!s0_st_sexp(gc_stress, "T9C shadow", t9c_shadow_src, sizeof(t9c_shadow_src) - 1u, "(42 42)")) ok3 = false;
        static const char t11_ok_src[] =
            "(trait (Eq a) (eqp ((x a) (y a)) -> bool))\n"
            "(trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> int) (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n"
            "(impl (Ord int) (def cmp ((x int) (y int)) -> int (fx- x y)))\n"
            "(impl (Ord num) (def cmp ((x num) (y num)) -> int 7))\n"
            "(impl ((a Ord)) (Ord (list a)) (def cmp ((x (list a)) (y (list a))) -> int 99))\n"
            "(list (cmp 5 2) (cmp 1.5 2.5) (cmp (list 1) (list 2)))\n";
        if (!s0_st_sexp(gc_stress, "T11", t11_ok_src, sizeof(t11_ok_src) - 1u, "(3 7 99)")) ok3 = false;
        static const S0RejCase t11_rej[] = {
            { "(trait T11Bad :super)", "Malformed trait supertrait specification" },
            { "(trait T11Bad :super 5 (m ()))", "Malformed trait supertrait specification" },
            { "(trait T11Bad :super (T11Sup !io) (m ()))", "Invalid effect parameter !io in trait supertrait" },
            { "(trait T11Bad (def))", "Malformed trait default method" },
            { "(trait T11Bad (def 1 ()))", "Malformed trait default method name" },
            { "(trait T11Bad (def m x))", "Malformed trait default method parameter list in m" },
            { "(trait T11Bad (def (m (a)) ()))", "requires at least one trait constraint" },
            { "(impl ((a T11O)))", "Malformed impl header" },
            { "(impl ((a)) (T11O i64) (def m ((x i64)) -> i64 1))", "requires at least one trait constraint" },
            { "(impl ((a T11O)) (T11O (list a)) (foo 1))", "Malformed impl method" }
        };
        if (!s0_st_rej(gc_stress, "T11", t11_rej, sizeof(t11_rej) / sizeof(t11_rej[0]), false)) ok3 = false;
    }
    if (!s0_st_sexp(gc_stress, "empty-progn", "(defmacro m-ep () '(progn)) 99 (m-ep)", 37, "nil")) ok3 = false;
    {
        VM lvm; vm_init(&lvm, false);
        if (!s0_selftest_source_raises(&lvm, "(defmacro m-lp () '(progn (m-lp))) (m-lp)")) ok3 = false;
        vm_destroy(&lvm);
    }

    /* Evaluation depth limit, |sym| reader / printer, literal sharing, fx errors, Stage-1==Stage-2 compare */
    {
        /* Under --gc-stress every safepoint collects and scans all live frames, so use a small limit there. */
        const int deep_n = gc_stress ? 1500 : 50000;
        const int spin_n = gc_stress ? 20000 : 3000000;
        const size_t lim4 = gc_stress ? 2000u : S0_MAX_EVAL_DEPTH;
        static const char prog4_fmt[] =
            "(def eq-ok (label got exp)\n"
            "  (if (equal got exp) t (error \"FAIL4:\" label \"got=\" (format-sexp got) \"exp=\" (format-sexp exp))))\n"
            "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1)))))\n"
            "(def spin (n) (if (= n 0) 'done (spin (- n 1))))\n"
            "(def inf (n) (+ 1 (inf n)))\n"
            "(def lit1 () \"shared\")\n"
            "(def lit2 () \"shared\")\n"
            "(def big1 () 1152921504606846976)\n"
            "(def big2 () 1152921504606846976)\n"
            "(eq-ok \"deep-ok\" (deep %d) %d)\n"
            "(eq-ok \"tail-const-space\" (spin %d) 'done)\n"
            "(eq-ok \"overflow\" (xa-try (lambda () (inf 1))) #(err \"Stack overflow\"))\n"
            "(eq-ok \"overflow-again\" (xa-try (lambda () (inf 1))) #(err \"Stack overflow\"))\n"
            "(eq-ok \"after-overflow\" (deep 1000) 1000)\n"
            "(eq-ok \"bar-space\" (format-sexp '|a b|) \"|a b|\")\n"
            "(eq-ok \"bar-case\" (format-sexp '|A|) \"a\")\n"
            "(eq-ok \"bar-semi\" (format-sexp '(|a;b| c)) \"(|a;b| c)\")\n"
            "(eq-ok \"bar-paren\" (format-sexp '(|a(b| c)) \"(|a(b| c)\")\n"
            "(eq-ok \"bar-esc\" (format-sexp '|a\\|b\\q\\n|) \"|a\\\\|bq\\n|\")\n"
            "(eq-ok \"bar-adjacent\" (format-sexp '(|a|b c)) \"(a b c)\")\n"
            "(eq-ok \"bar-mid\" (format-sexp '(a|b|c)) \"(|a\\\\|b\\\\|c|)\")\n"
            "(eq-ok \"bar-dot\" (format-sexp '(a |.| b)) \"(a |.| b)\")\n"
            "(eq-ok \"bar-dot-pair\" (format-sexp '(a . b)) \"(a . b)\")\n"
            "(eq-ok \"bar-nil\" (equal '|nil| nil) nil)\n"
            "(eq-ok \"bar-print\" (format-sexp (list '|nil| '|12| '|1.5| '|1e5| '|#x| '|| '|.| '+5 '1. '.5))\n"
            "       \"(|nil| |12| |1.5| |1e5| |#x| || |.| +5 1. .5)\")\n"
            "(eq-ok \"sym-print\" (format-sexp (sym \"a b\")) \"|a b|\")\n"
            "(eq-ok \"sym-str-raw\" (str (sym \"a b\")) \"a b\")\n"
            "(eq-ok \"lit-share-str\" (eq (lit1) (lit2)) t)\n"
            "(eq-ok \"lit-share-big\" (eq (big1) (big2)) t)\n"
            "(eq-ok \"fx-bigint\" (xa-try (lambda () (fx+ (big1) 0))) #(err \"Expected integer\"))\n"
            "(eq-ok \"fx-wrap\" (fx+ 1152921504606846975 1) -1152921504606846976)\n"
            "'ok4\n";
        char prog4[sizeof(prog4_fmt) + 32];
        snprintf(prog4, sizeof(prog4), prog4_fmt, deep_n, deep_n, spin_n);
        VM vm4;
        vm_init(&vm4, gc_stress);
        vm4.eval_limit = lim4;
        Val r4 = vm_run_source(&vm4, prog4, strlen(prog4), NULL);
        volatile bool ok4 = is_sym(r4) && strcmp(vm4.syms[sym_id(r4)].name, "ok4") == 0;
        vm_destroy(&vm4);
        /* unterminated |symbol| must be a clean reader error */
        {
            VM bvm; vm_init(&bvm, gc_stress);
            if (!s0_selftest_source_raises(&bvm, "'|abc")) ok4 = false;
            vm_destroy(&bvm);
        }
        /* Stage-1 vs Stage-2 comparison helper: equal files pass, a one-byte difference fails */
        {
            char pa[64], pb[64];
            snprintf(pa, sizeof(pa), "/tmp/.s0vm_cmp_a.%ld", (long)getpid());
            snprintf(pb, sizeof(pb), "/tmp/.s0vm_cmp_b.%ld", (long)getpid());
            static const uint8_t da[] = { 1, 2, 3, 4, 5 };
            static const uint8_t db[] = { 1, 2, 3, 4, 6 };
            size_t sz = 0;
            char hex[65];
            if (write_all_file(pa, da, sizeof(da), 0600) && write_all_file(pb, db, sizeof(db), 0600)) {
                if (!compare_and_hash_files(pa, pa, &sz, hex) || sz != sizeof(da)) ok4 = false;
                if (compare_and_hash_files(pa, pb, &sz, hex)) ok4 = false;
            } else {
                ok4 = false;
            }
            unlink(pa);
            unlink(pb);
        }
        if (!ok4) {
            fprintf(stderr, "[stage0_vm --self-test] depth/reader/literal/fx block FAILED\n");
            ok3 = false;
        }
    }

    /* bc965f5 audit regressions: Neon S0-1..S0-13 and Opus F1 (sizes shrink under --gc-stress, where every
       safepoint collects; the deep cases still exceed what the old C recursion survived) */
    {
        const int chain_n = gc_stress ? 3000 : 200000;
        const int veclit_pow = gc_stress ? 12 : 18;
        const int nest_n = gc_stress ? 600 : 20000;
        static const char prog5_fmt[] =
            "(def eq-ok (label got exp)\n"
            "  (if (equal got exp) t (error \"FAIL5:\" label \"got=\" (format-sexp got) \"exp=\" (format-sexp exp))))\n"
            ";; S0-1/S0-10: improper special forms are compile errors (sandbox reports them as #(err ...))\n"
            "(def sbe (prog) (xa-jit-sandbox (list (list 'def 'f '() prog)) \"f\" '() \"none\" 65536 1000))\n"
            "(eq-ok \"and-dot\" (sbe '(and . 1)) #(err \"Malformed and: improper argument list\"))\n"
            "(eq-ok \"or-dot\" (sbe '(or . 1)) #(err \"Malformed or: improper argument list\"))\n"
            "(eq-ok \"and-str\" (sbe '(and . \"hello\")) #(err \"Malformed and: improper argument list\"))\n"
            "(eq-ok \"or-tail\" (sbe '(or nil . 2)) #(err \"Malformed or: improper argument list\"))\n"
            "(eq-ok \"if-dot\" (sbe '(if nil 1 . 2)) #(err \"Malformed if: improper argument list\"))\n"
            "(eq-ok \"if-arity\" (sbe '(if nil 1 2 3 4)) #(err \"Malformed if\"))\n"
            "(eq-ok \"ret-dot\" (sbe '(catch-return (return-val . 42))) #(err \"Malformed return-val: improper argument list\"))\n"
            "(eq-ok \"ret-arity\" (sbe '(catch-return (return-val 1 2))) #(err \"return-val expects at most 1 arg\"))\n"
            "(eq-ok \"case-dot\" (sbe '(case 1 (else 2) . 3)) #(err \"Malformed case: improper argument list\"))\n"
            "(eq-ok \"case-post-else\" (sbe '(case 1 (else 2) 999)) #(err \"Malformed case clauses\"))\n"
            "(eq-ok \"case-dup-else\" (sbe '(case 1 (else 2) (t 3))) #(err \"Duplicate else clause in case\"))\n"
            "(eq-ok \"case-after-else\" (list (case 1 (else 2) (1 3)) (catch-return (return-val)) (and 1 2) (or nil 3)) '(2 nil 2 3))\n"
            ";; S0-7: a malformed later let binding raises before any RHS runs\n"
            "(eq-ok \"let-dup-first\" (xa-try (lambda () (catch-return (let ((x (return-val 99)) (x 2)) x)))) #(err \"Duplicate binding x in let\"))\n"
            "(eq-ok \"let-bad-first\" (xa-try (lambda () (catch-return (let ((x (return-val 88)) (123 2)) x)))) #(err \"Invalid let binding\"))\n"
            "(eq-ok \"par-let-dup\" (xa-try (lambda () (catch-return (par-let ((x (return-val 77)) (x 2)) x)))) #(err \"Duplicate binding x in par-let\"))\n"
            "(eq-ok \"let-ok\" (let ((x 1) (y 2)) (+ x y)) 3)\n"
            ";; S0-6/S0-11: dotted pairs follow the native reader exactly\n"
            "(eq-ok \"dot-quoted\" (list '(a . '.) '(a . ,.) '(a . .) '(a '. b) (equal '(a . '.) '(a quote |.|)))\n"
            "       (list (list 'a 'quote '|.|) (list 'a 'unquote '|.|) (cons 'a '|.|) (list 'a (list 'quote '|.|) 'b) t))\n"
            "(eq-ok \"dot-malformed\" (list '(. a) '(a .) '(a . b c) '(a . b . c) '#(a . b c) '(.))\n"
            "       (list (list '|.| 'a) (list 'a '|.|) (list 'a '|.| 'b 'c) (cons 'a (cons '|.| (cons 'b 'c))) (vec 'a '|.| 'b 'c) (list '|.|)))\n"
            ";; S0-12: symbol-to-string rejects non-symbols (nil stays \"nil\")\n"
            "(eq-ok \"sym2str\" (list (symbol-to-string nil) (symbol-to-string 'ab) (xa-try (lambda () (symbol-to-string 123))) (at (xa-try (lambda () (symbol-to-string \"s\"))) 0))\n"
            "       (list \"nil\" \"ab\" #(err \"symbol-to-string expects symbol\") 'err))\n"
            ";; S0-13: native IEEE NaN semantics: a NaN never equals anything, not even itself (maps keep NaN keys apart)\n"
            "(eq-ok \"nan-ieee\" (let* ((n (f64 \"nan\")) (m (put (map) n 1)))\n"
            "         (list (equal n n) (eq n n) (get m n) (has m n) (len (put m n 2)) (len (del m n)) (len (map-keys (put m n 2)))\n"
            "               (equal (list n) (list n)) (equal m m) (equal (vec n) (vec n)) (get (put (map) (list n) 5) (list n))\n"
            "               (equal (list 1.5) (list 1.5)) (equal (vec -0.0) (vec 0.0)) (get (put (map) 1.5 'x) 1.5)))\n"
            "       '(nil t nil nil 2 1 2 nil nil nil nil t t x))\n"
            ";; F1: bytes-* raise on BigInts outside [0, 2^64) (fixnums wrap); bytes-byte / sole-element joins share like native\n"
            "(def s5-try (f) (let ((r (xa-try f))) (if (eq (at r 0) 'ok) (list 'ok (len (at r 1)) (char-code-at (at r 1) 0)) (list 'err (at r 1)))))\n"
            "(eq-ok \"f1-range\" (list (s5-try (lambda () (bytes-byte 18446744073709551681))) (s5-try (lambda () (bytes-u64 -9223372036854775808)))\n"
            "                        (s5-try (lambda () (bytes-u32 -1152921504606846977))) (s5-try (lambda () (bytes-u64 18446744073709551615)))\n"
            "                        (s5-try (lambda () (bytes-byte -1))) (s5-try (lambda () (bytes-u32 1152921504606846976))) (s5-try (lambda () (bytes-byte \"a\"))))\n"
            "       '((err \"Index out of bounds\") (err \"Index out of bounds\") (err \"Index out of bounds\") (ok 8 255) (ok 1 255) (ok 4 0) (err \"Expected integer\")))\n"
            "(eq-ok \"f1-ident\" (let ((x (cat \"ab\" \"cd\"))) (list (eq (bytes-byte 65) (bytes-byte 65)) (eq (bytes-byte 321) (bytes-byte 65))\n"
            "         (eq x (bytes-concat (list x))) (eq x (string-join (list x) \"-\")) (eq (bytes-concat (list x \"\")) x) (string-join (list \"a\" \"b\") \"\")))\n"
            "       '(t t t t nil \"ab\"))\n"
            ";; S0-4: deep funcall/apply chains, builtin-only recursion, vec literals and nested map keys/values\n"
            "(eq-ok \"funcall-chain\" (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons funcall acc))))\n"
            "                                          (def f (k) (pfold (lambda (x) (mk k (list + 1 2))) apply funcall '(1))))\n"
            "                                        \"f\" '(%d) \"none\" 67108864 100000000) #(ok 3))\n"
            "(eq-ok \"funcall-chain-host\" (apply funcall (list funcall funcall + 1 2)) 3)\n"
            "(eq-ok \"builtin-recursion\" (xa-jit-sandbox '((def g (x) (list g apply pfold '(1))) (def f () (pfold g apply pfold '(1))))\n"
            "                                            \"f\" '() \"none\" 67108864 1000000) #(err \"Call nesting depth limit exceeded\"))\n"
            "(def dbl (n l) (if (= n 0) l (dbl (- n 1) (append l l))))\n"
            "(eq-ok \"veclit-long\" (let ((r (xa-jit-sandbox (list (list 'def 'f '() (list '__xa_vec_lit (dbl %d '(1))))) \"f\" '() \"none\" 67108864 1000)))\n"
            "                       (list (at r 0) (len (at (at r 1) 0)))) (list 'ok %d))\n"
            "(eq-ok \"veclit-nested\" `(__xa_vec_lit 1 (2 (__xa_vec_lit 3))) #(1 (2 #(3))))\n"
            "(def nest-key (n m) (if (<= n 0) m (nest-key (- n 1) (map-put (make-map) m 1))))\n"
            "(def nest-val (n m) (if (<= n 0) m (nest-val (- n 1) (map-put (make-map) 0 m))))\n"
            "(def nest2 (n a b) (if (<= n 0) (map-put (map-put (make-map) a 1) b 2)\n"
            "  (nest2 (- n 1) (map-put (map-put (make-map) a 1) b 2) (map-put (map-put (make-map) b 1) a 2))))\n"
            "(eq-ok \"equal-map-keys-deep\" (xa-try (lambda () (equal (nest-key %d (make-map)) (nest-key %d (make-map))))) #(err \"Maximum recursion depth exceeded\"))\n"
            "(eq-ok \"equal-map-keys-ok\" (equal (nest-key 100 (make-map)) (nest-key 100 (make-map))) t)\n"
            "(eq-ok \"hash-map-vals-deep\" (len (map-put (make-map) (nest-val %d (make-map)) 1)) 1)\n"
            "(eq-ok \"hash-map-vals-eq\" (get (put (map) (nest-val 50 (map)) 'hit) (nest-val 50 (map))) 'hit)\n"
            "(eq-ok \"map-keys-deep\" (xa-try (lambda () (map-keys (nest2 %d 0 1)))) #(err \"Maximum recursion depth exceeded\"))\n"
            "(eq-ok \"map-keys-ok\" (len (map-keys (nest2 3 0 1))) 2)\n"
            "(eq-ok \"after-depth-errors\" (equal (list (map-put (make-map) 'a 1)) (list (map-put (make-map) 'a 1))) t)\n"
            ";; S0-5: sandbox results keep sharing (no exponential clone); formatting a DAG is charged to mem_limit\n"
            "(def dag-prog () '((def dag (n x) (if (<= n 0) x (dag (- n 1) (cons x x))))))\n"
            "(eq-ok \"dag-result-shared\" (let ((r (xa-jit-sandbox (append (dag-prog) '((def f () (dag 26 1)))) \"f\" '() \"none\" 4096 100)))\n"
            "                             (list (at r 0) (eq (car (at r 1)) (cdr (at r 1))))) '(ok t))\n"
            "(eq-ok \"dag-format-charged\" (xa-jit-sandbox (append (dag-prog) '((def f () (format-sexp (dag 26 1))))) \"f\" '() \"none\" 4096 100)\n"
            "       #(err \"Sandbox memory limit exceeded\"))\n"
            "(eq-ok \"dag-error-charged\" (xa-jit-sandbox (append (dag-prog) '((def f () (error (dag 26 1))))) \"f\" '() \"none\" 4096 100)\n"
            "       #(err \"Sandbox memory limit exceeded\"))\n"
            "(eq-ok \"format-ok\" (xa-jit-sandbox '((def f () (format-sexp (list 1 \"a\" 'b)))) \"f\" '() \"none\" 65536 100) #(ok \"(1 \\\"a\\\" b)\"))\n"
            "(eq-ok \"dag-arg-shared\" (xa-jit-sandbox '((def f (p) (eq (car p) (cdr p)))) \"f\" (list (let ((x (list 1 2))) (cons x x))) \"none\" 65536 100) #(ok t))\n"
            ";; equal / hash / map-keys walks of a shared (DAG) value inside the sandbox consume fuel per node\n"
            "(def sb-walk (body) (at (xa-jit-sandbox (append (dag-prog) (list (list 'def 'f '() body))) \"f\" '() \"none\" 67108864 100000) 1))\n"
            "(eq-ok \"dag-walks-fuel\" (list (sb-walk '(equal (dag 60 1) (dag 60 1))) (sb-walk '(map-put (make-map) (dag 60 1) 1))\n"
            "                               (sb-walk '(map-keys (put (put (map) (dag 60 1) 1) (dag 60 2) 2))) (sb-walk '(member (dag 60 1) (list (dag 60 1)))))\n"
            "       '(\"Sandbox fuel limit exceeded\" \"Sandbox fuel limit exceeded\" \"Sandbox fuel limit exceeded\" \"Sandbox fuel limit exceeded\"))\n"
            "(eq-ok \"walks-small-ok\" (xa-jit-sandbox '((def f () (list (equal (list 1 (vec 2 \"x\")) (list 1 (vec 2 \"x\"))) (get (put (map) (list 1 2) 'v) (list 1 2)))))\n"
            "                                         \"f\" '() \"none\" 67108864 1000) #(ok (t v)))\n"
            ";; map-keys ordering of two same-prefix DAG keys (built by the host) is fuel-charged, not just hashing\n"
            "(def hdag (n x) (if (<= n 0) x (hdag (- n 1) (cons x x))))\n"
            "(eq-ok \"keycmp-fuel\" (xa-jit-sandbox '((def f (m) (len (map-keys m)))) \"f\" (list (put (put (map) (cons (hdag 14 1) 1) 'a) (cons (hdag 14 1) 2) 'b))\n"
            "                                      \"none\" 67108864 100) #(err \"Sandbox fuel limit exceeded\"))\n"
            ";; the NaN scan of an identical operand uses its visited set past 64 nodes (DAGs stay linear) and charges fuel\n"
            "(eq-ok \"nan-scan-large\" (let* ((b (dbl 8 '(1))) (bn (append b (list (f64 \"nan\")))) (d (hdag 40 1)) (dn (hdag 40 (f64 \"nan\"))))\n"
            "                          (list (equal b b) (equal bn bn) (equal d d) (equal dn dn) (equal (vec b) (vec b)) (equal (vec dn) (vec dn))))\n"
            "       '(t nil t nil t nil))\n"
            "(eq-ok \"nan-scan-fuel\" (xa-jit-sandbox '((def dbl (n l) (if (<= n 0) l (dbl (- n 1) (append l l))))\n"
            "                                         (def loop (n x) (if (<= n 0) 'done (progn (equal x x) (loop (- n 1) x))))\n"
            "                                         (def f () (loop 40 (dbl 12 '(1)))))\n"
            "                                       \"f\" '() \"none\" 67108864 1000) #(err \"Sandbox fuel limit exceeded\"))\n"
            ";; funcall / apply unwraps cost fuel (vm_run and vm_call), so data-built chains cannot spin for free\n"
            "(def chain-prog () '((def dbl (n l) (if (<= n 0) l (dbl (- n 1) (append l l))))))\n"
            "(eq-ok \"funcall-chain-fuel\" (list (at (xa-jit-sandbox (append (chain-prog) '((def f () (apply funcall (append (dbl 12 (list funcall)) (list + 1 2))))))\n"
            "                                                    \"f\" '() \"none\" 67108864 100) 1)\n"
            "                                 (at (xa-jit-sandbox (append (chain-prog) '((def f () (pfold (lambda (x) (append (dbl 12 (list funcall)) (list + 1 2))) apply funcall '(1)))))\n"
            "                                                    \"f\" '() \"none\" 67108864 100) 1))\n"
            "       '(\"Sandbox fuel limit exceeded\" \"Sandbox fuel limit exceeded\"))\n"
            ";; shared (DAG) sandbox code is bounded as a tree before any compile-time walker sees it\n"
            "(eq-ok \"forms-dag-capped\" (at (xa-jit-sandbox (list (list 'def 'f '() (list 'list (hdag 30 1)))) \"f\" '() \"none\" 4096 100) 1)\n"
            "       \"Sandbox memory limit exceeded\")\n"
            ";; error stops building its message at the 2047 bytes it keeps (later arguments are not even formatted)\n"
            "(def err-prog () (append (chain-prog) (dag-prog) '((def dblstr (n s) (if (<= n 0) s (dblstr (- n 1) (cat s s)))))))\n"
            "(eq-ok \"error-capped\" (let ((r1 (xa-jit-sandbox (append (err-prog) '((def f () (apply error (dbl 9 (list (dblstr 12 \"a\")))))))\n"
            "                                          \"f\" '() \"none\" 1048576 100))\n"
            "                              (r2 (xa-jit-sandbox (append (err-prog) '((def f () (error (dblstr 11 \"a\") (dag 26 1)))))\n"
            "                                          \"f\" '() \"none\" 1048576 100)))\n"
            "                          (list (at r1 0) (len (at r1 1)) (at r2 0) (len (at r2 1)))) '(err 2047 err 2047))\n"
            ";; clauses after the default arm are compiled (dead) but never match\n"
            "(eq-ok \"case-dead-clauses\" (list (case 3 (1 'a) (2 'b) (else 'c) (3 'd)) (case 'y (x 'a) (else 'd) (y 'e))\n"
            "                                 (let ((r (case 2 (1 'a) (2 'b) (3 'c) (else 'd) (4 'e)))) (list r r))) '(c d (b b)))\n"
            ";; native string identity: shared 1-byte strings, sole non-empty string-append argument, whole substring\n"
            "(eq-ok \"byte-str-ident\" (let ((s (cat \"A\" \"B\"))) (list (eq (bytes-byte 65) (string-ref \"ABC\" 0)) (eq (bytes-byte 65) (elt \"ABC\" 0))\n"
            "                          (eq (bytes-byte 65) (substring \"ABC\" 0 1)) (eq (string-append s) s) (eq (string-append \"\" s \"\") s)\n"
            "                          (eq (substring s 0 2) s) (substring s 0 1) (string-append \"x\" s)))\n"
            "       '(t t t t t t \"A\" \"xAB\"))\n"
            ";; S0-8: a bigint-literal shift count is masked only while fxshl/fxshr is still the builtin\n"
            "(def s5-shl (x) (fxshl x 18446744073709551617))\n"
            "(def s5-shl-nt (x) (+ 0 (fxshl x 18446744073709551617)))\n"
            "(def s5-shr (x) (fxshr x 18446744073709551617))\n"
            "(def s5-neg (x) (list (fxshl x -18446744073709551615) (fxshr (* x 1024) -18446744073709551615)))\n"
            "(eq-ok \"shift-lit-builtin\" (list (s5-shl 1) (s5-shl-nt 1) (s5-shr 1024) (s5-neg 1)) '(2 2 512 (2 512)))\n"
            "(def fxshl (a b) b)\n"
            "(eq-ok \"shift-lit-redef\" (list (s5-shl 1) (s5-shl-nt 1) (s5-shr 1024)) '(18446744073709551617 18446744073709551617 512))\n"
            ";; compiled after a builtin was redefined (builtins no longer pristine): fxshr still masks its literal\n"
            "(def s5-shr2 (x) (list (fxshr x 18446744073709551617) (fxshr x -18446744073709551615)))\n"
            "(eq-ok \"shift-lit-unpristine\" (s5-shr2 1024) '(512 512))\n"
            "'ok5\n";
        char prog5[sizeof(prog5_fmt) + 128];
        snprintf(prog5, sizeof(prog5), prog5_fmt, chain_n, veclit_pow, 1 << veclit_pow, nest_n, nest_n, nest_n, nest_n);
        VM vm5;
        vm_init(&vm5, gc_stress);
        Val r5 = vm_run_source(&vm5, prog5, strlen(prog5), NULL);
        volatile bool ok5 = is_sym(r5) && strcmp(vm5.syms[sym_id(r5)].name, "ok5") == 0;
        vm_destroy(&vm5);

        /* S0-9: symbols / strings with embedded NUL bytes (explicit source length) */
        {
            static const char nul_src[] =
                "(def |if\0x| (x) (+ x 1)) (def |a\0b| (x) x) (def |a\0c| (x) x)\n"
                "(equal (list (->> 5 |if\0x|) (equal (format-sexp |a\0b|) (format-sexp |a\0c|)) (len (format-sexp |a\0b|))\n"
                "             (at (xa-try (lambda () (string-to-number \"1\0002\"))) 1))\n"
                "       (list 6 nil 15 \"Invalid integer literal: 1\\\\02\"))\n";
            VM nvm;
            vm_init(&nvm, gc_stress);
            Val nr = vm_run_source(&nvm, nul_src, sizeof(nul_src) - 1u, NULL);
            if (!(is_sym(nr) && sym_id(nr) == nvm.sp_syms.t)) {
                fprintf(stderr, "[stage0_vm --self-test] S0-9 NUL symbol block FAILED\n");
                ok5 = false;
            }
            vm_destroy(&nvm);
        }
        /* S0-2: upvalue descriptors keep indices >= 65536 (no uint16_t wrap to 0) */
        {
            VM uvm;
            vm_init(&uvm, false);
            Proto *upr = new_proto(&uvm, "uv", 2u, 0);
            uint32_t u0 = proto_add_upval(&uvm, upr, 0, 0u);
            uint32_t u1 = proto_add_upval(&uvm, upr, 0, 65536u);
            uint32_t u2 = proto_add_upval(&uvm, upr, 0, 65536u);
            if (u0 == u1 || u1 != u2 || upr->upvals[u1].index != 65536u || upr->nupvals != 2u) {
                fprintf(stderr, "[stage0_vm --self-test] S0-2 upvalue index block FAILED\n");
                ok5 = false;
            }
            vm_destroy(&uvm);
        }
        /* S0-2 through comp_resolve_upval: a parent already holding 65536 upvalues captures one more enclosing
           local, so the child's descriptor must keep enclosing upvalue index 65536 */
        {
            VM uvm;
            vm_init(&uvm, false);
            Proto *gp = new_proto(&uvm, "g", 1u, 0);
            Proto *pp = new_proto(&uvm, "p", 1u, 0);
            Proto *cp = new_proto(&uvm, "c", 1u, 0);
            pp->upval_cap = 65537u;
            pp->upvals = xrealloc(pp->upvals, pp->upval_cap * sizeof(UpvalDesc));
            for (uint32_t i = 0; i < 65536u; i++) pp->upvals[i] = (UpvalDesc){ 0, i };
            pp->nupvals = 65536u;
            Compiler gcomp, pcomp, ccomp;
            comp_init(&gcomp, &uvm, NULL, gp);
            comp_init(&pcomp, &uvm, &gcomp, pp);
            comp_init(&ccomp, &uvm, &pcomp, cp);
            uint32_t tsym = intern_sym(&uvm, "s0-uv-target");
            comp_push_local(&gcomp, tsym, 0);
            int ui = comp_resolve_upval(&ccomp, tsym);
            bool uok = ui == 0 && cp->nupvals == 1u && cp->upvals[0].is_local == 0 && cp->upvals[0].index == 65536u &&
                       pp->nupvals == 65537u && pp->upvals[65536].is_local == 1 && pp->upvals[65536].index == 0u;
            comp_free(&ccomp);
            comp_free(&pcomp);
            comp_free(&gcomp);
            if (!uok) {
                fprintf(stderr, "[stage0_vm --self-test] S0-2 comp_resolve_upval block FAILED\n");
                ok5 = false;
            }
            vm_destroy(&uvm);
        }
        /* S0-3: 65536 parameters (fixed or fixed + &rest) are a clean compile error (no uint16_t arity wrap to 0) */
        if (!s0_selftest_wide_params_rejected(false, false) || !s0_selftest_wide_params_rejected(true, false) ||
            !s0_selftest_wide_params_rejected(false, true) || !s0_selftest_wide_params_rejected(true, true)) {
            fprintf(stderr, "[stage0_vm --self-test] S0-3 arity block FAILED\n");
            ok5 = false;
        }
        if (!ok5) {
            fprintf(stderr, "[stage0_vm --self-test] bc965f5 audit regression block FAILED\n");
            ok3 = false;
        }
    }

    const char *smoke = s0_selftest_cold_compile_smoke(gc_stress);
    bool smoke_ok = strcmp(smoke, "FAIL") != 0;
    printf("[stage0_vm --self-test] %s (core=%s GCs=%zu, macro=%s GCs=%zu, neg=%s, worker-heap=%s, cold-smoke=%s)\n",
           (ok && ok2 && ok3 && smoke_ok) ? "PASS" : "FAIL", res1, gcs1, res2s, gcs2, ok3 ? "ok" : "FAIL",
           heap_rc == S0_ST_PASS ? "ok" : heap_rc == S0_ST_SKIP ? "SKIP" : "FAIL", smoke);
    return (ok && ok2 && ok3 && smoke_ok) ? 0 : 1;
}

/* =========================================================================
 * 17. Main CLI Entry Point
 * ========================================================================= */

static int s0_parse_jobs_arg(const char *val) {
    if (!val || val[0] == '\0') return -2;
    if (strcmp(val, "auto") == 0) return 0;
    char *end = NULL;
    long v = strtol(val, &end, 10);
    if (!end || *end != '\0' || v < 1 || v > S0_MAX_JOBS) return -2;
    return (int)v;
}

static int s0_parse_cli_opt(int argc, char **argv, int *idx, bool allow_gc,
                            bool *gc_stress, bool *verify_stage1, bool *saw_v1,
                            const char **bootstrap_entry, bool *saw_entry, int *pmap_jobs) {
    const char *a = argv[*idx];
    if (allow_gc && strcmp(a, "--gc-stress") == 0) { *gc_stress = true; (*idx)++; return 1; }
    if (strcmp(a, "--verify-stage1") == 0) { *verify_stage1 = true; if (saw_v1) *saw_v1 = true; (*idx)++; return 1; }
    if (strcmp(a, "--jobs") == 0) {
        int j = (*idx + 1 < argc) ? s0_parse_jobs_arg(argv[*idx + 1]) : -2;
        if (j < -1) { fprintf(stderr, "Invalid value for --jobs (expected auto or 1..%d)\n", S0_MAX_JOBS); return -1; }
        *pmap_jobs = j; *idx += 2; return 1;
    }
    if (strncmp(a, "--jobs=", 7) == 0) {
        int j = s0_parse_jobs_arg(a + 7);
        if (j < -1) { fprintf(stderr, "Invalid value for --jobs (expected auto or 1..%d)\n", S0_MAX_JOBS); return -1; }
        *pmap_jobs = j; (*idx)++; return 1;
    }
    if (strcmp(a, "--bootstrap-entry") == 0) {
        if (*idx + 1 >= argc || argv[*idx + 1][0] == '\0' || argv[*idx + 1][0] == '-') {
            fprintf(stderr, "Missing value for --bootstrap-entry\n");
            return -1;
        }
        *bootstrap_entry = argv[*idx + 1]; if (saw_entry) *saw_entry = true;
        *idx += 2; return 1;
    }
    return 0;
}

int main(int argc, char **argv) {
    bool gc_stress = false, saw_bootstrap_entry = false, saw_verify_stage1 = false, verify_stage1 = false;
    int pmap_jobs = -1; /* -1 = runner default (serial unless ALIEN_STAGE0_JOBS), 0 = auto, >0 = explicit */
    const char *env_v1 = getenv("ALIEN_VERIFY_STAGE1");
    if (env_v1 && strcmp(env_v1, "1") == 0) verify_stage1 = true;
    const char *bootstrap_entry = getenv("ALIEN_BOOTSTRAP_ENTRY");
    if (bootstrap_entry && bootstrap_entry[0] == '\0') bootstrap_entry = NULL;
    int argi = 1;
    while (argi < argc) {
        int r = s0_parse_cli_opt(argc, argv, &argi, true, &gc_stress, &verify_stage1, &saw_verify_stage1,
                                 &bootstrap_entry, &saw_bootstrap_entry, &pmap_jobs);
        if (r < 0) return 2;
        if (r == 0) break;
    }
    if (argi < argc && strcmp(argv[argi], "--self-test") == 0) {
        if (saw_bootstrap_entry || saw_verify_stage1 || pmap_jobs >= 0 || argi + 1 < argc) {
            fprintf(stderr, "Usage: stage0_vm [--gc-stress] --self-test\n");
            return 2;
        }
        return run_self_test(gc_stress);
    }
    if (argi < argc && strcmp(argv[argi], "--bootstrap") == 0) {
        if (pmap_jobs < 0) pmap_jobs = -2; /* --bootstrap defaults to ALIEN_STAGE0_JOBS or auto */
        const char *src_arg = NULL, *out_arg = NULL;
        int j = argi + 1;
        while (j < argc) {
            int r = s0_parse_cli_opt(argc, argv, &j, false, &gc_stress, &verify_stage1, NULL,
                                     &bootstrap_entry, NULL, &pmap_jobs);
            if (r < 0) return 2;
            if (r > 0) continue;
            if (!src_arg) src_arg = argv[j++];
            else if (!out_arg) out_arg = argv[j++];
            else { src_arg = NULL; break; }
        }
        if (!src_arg || !out_arg) {
            fprintf(stderr, "Usage: stage0_vm [--gc-stress] [--verify-stage1] [--jobs N|auto] [--bootstrap-entry <fn>] --bootstrap <build/xa_compiler_all.aln> <out_bin>\n");
            return 2;
        }
        return do_bootstrap(src_arg, out_arg, gc_stress, bootstrap_entry, verify_stage1, pmap_jobs);
    }
    if (saw_bootstrap_entry || saw_verify_stage1) {
        fprintf(stderr, "--bootstrap-entry/--verify-stage1 is only valid with --bootstrap\n");
        return 2;
    }

    /* Standalone runner mode: stage0_vm [--gc-stress] [--jobs N|auto] <file.aln> [expr] [-- args...] */
    int sep = argc;
    for (int i = argi; i < argc; i++) if (strcmp(argv[i], "--") == 0) { sep = i; break; }
    int npos = sep - argi;
    if (npos < 1 || npos > 2) {
        fprintf(stderr,
                "Usage:\n"
                "  stage0_vm [--gc-stress] [--verify-stage1] [--jobs N|auto] [--bootstrap-entry <fn>] --bootstrap <build/xa_compiler_all.aln> <out_bin>\n"
                "  stage0_vm [--gc-stress] --self-test\n"
                "  stage0_vm [--gc-stress] [--jobs N|auto] <file.aln> [expr] [-- args...]\n");
        return 2;
    }

    VM vm;
    vm_init(&vm, gc_stress);
    vm.pmap_jobs = pmap_jobs;
    if (sep < argc) { vm.cli_argc = argc - sep - 1; vm.cli_argv = argv + sep + 1; }
    size_t flen = 0;
    char *src = read_whole_file(&vm, argv[argi], &flen);
    vm_run_source(&vm, src, flen, NULL);
    free(src);
    if (npos == 2) {
        Val res = vm_run_source(&vm, argv[argi + 1], strlen(argv[argi + 1]), NULL);
        ObjStr *s = (ObjStr *)as_obj(is_obj_kind(res, OBJ_STR) ? res : format_sexp_val(&vm, res));
        fwrite(s->data, 1, s->len, stdout);
        fputc('\n', stdout);
    }
    vm_destroy(&vm);
    return 0;
}
