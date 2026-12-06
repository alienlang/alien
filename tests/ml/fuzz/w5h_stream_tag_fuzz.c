/* tests/ml/fuzz/w5h_stream_tag_fuzz.c -- libFuzzer harness for the C1 cross-stream cu_pool reuse-tag table that the
 * Cycle 5 merge hooked into Wave 3's rt_cuda_pool_put / rt_cuda_alloc_dev (rt_cuda_streams.h: rt_streams_tag_put,
 * rt_streams_tag_find, rt_streams_tag_erase, including the full-table rebuild from the blocks still in cu_pool).
 *
 * Input = 3-byte ops over a 16-bit universe of 256-byte-aligned block addresses:
 *   op % 4 == 0: tag_put(p, mask)          (a block entering cu_pool with the fence slots that may still use it)
 *   op % 4 == 1: find + erase(p)          (rt_streams_on_alloc handing the block out again)
 *   op % 4 == 2: add p to cu_pool          (pool membership decides what a rebuild keeps)
 *   op % 4 == 3: remove p from cu_pool     (cuMemFree by a trim: its tag goes stale)
 * Oracle: an independent model (dense arrays). A put of a new key into a table holding >= RT_POOL_TAG_SLOTS / 2 tags
 * first drops every tag whose block is not pooled. After every op the table must hold exactly the model's tags
 * (n_tags and per-key masks), every key must be reachable from its home slot, and the table never fills.
 *
 * Build (repo root):
 *   clang -std=c11 -O1 -g -fsanitize=fuzzer,address,undefined \
 *     -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread tests/ml/fuzz/w5h_stream_tag_fuzz.c -o /tmp/w5h_tag -lm -ldl
 * Run: /tmp/w5h_tag -max_len=65536 -max_total_time=600 <corpus>
 */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

#define W5H_KEYS 65536

#ifdef RT_POOL_TAG_SLOTS
static RtState *g_st;
static RtCudaStreamsState *g_ss;
static uint32_t g_model[W5H_KEYS]; /* mask per key, 0 = no tag */
static bool g_tagged[W5H_KEYS];
static bool g_pooled[W5H_KEYS];
static int g_model_n;

static void die(const char *what, unsigned key) {
    fprintf(stderr, "W5H_STREAM_TAG_FUZZ FAILURE: %s (key %u)\n", what, key);
    abort();
}

static CUdeviceptr key_ptr(unsigned k) { return (CUdeviceptr)0x7f0000000000ULL + ((CUdeviceptr)k + 1u) * 256u; }

static void pool_add(unsigned k) {
    if (g_pooled[k] || g_st->cu_pool_len >= RT_MAX_POOL) return;
    g_st->cu_pool[g_st->cu_pool_len++] = (CudaPoolEntry){ .dev_ptr = key_ptr(k), .alloc_bytes = 256 };
    g_pooled[k] = true;
}

static void pool_del(unsigned k) {
    if (!g_pooled[k]) return;
    for (int i = 0; i < g_st->cu_pool_len; ++i) {
        if (g_st->cu_pool[i].dev_ptr == key_ptr(k)) {
            g_st->cu_pool[i] = g_st->cu_pool[--g_st->cu_pool_len];
            break;
        }
    }
    g_pooled[k] = false;
}

static void model_put(unsigned k, uint32_t mask) {
    if (!mask) return;
    if (g_tagged[k]) { g_model[k] |= mask; return; }
    if (g_model_n >= RT_POOL_TAG_SLOTS / 2) {
        for (unsigned j = 0; j < W5H_KEYS; ++j) {
            if (g_tagged[j] && !g_pooled[j]) { g_tagged[j] = false; g_model[j] = 0; g_model_n--; }
        }
    }
    g_tagged[k] = true;
    g_model[k] = mask;
    g_model_n++;
}

static void check_all(void) {
    if (g_ss->n_tags != g_model_n) die("n_tags differs from the model", (unsigned)g_ss->n_tags);
    int live = 0;
    for (unsigned i = 0; i < RT_POOL_TAG_SLOTS; ++i) live += g_ss->tags[i].p != 0;
    if (live != g_model_n) die("occupied slots differ from n_tags", (unsigned)live);
    if (live >= RT_POOL_TAG_SLOTS) die("tag table full", (unsigned)live);
    for (unsigned k = 0; k < W5H_KEYS; ++k) {
        int at = rt_streams_tag_find(g_ss, key_ptr(k));
        if ((at >= 0) != g_tagged[k]) die("find disagrees with the model", k);
        if (at >= 0 && g_ss->tags[at].mask != g_model[k]) die("mask differs from the model", k);
    }
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (!g_st) {
        g_st = (RtState *)calloc(1, sizeof(RtState));
        g_ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!g_st || !g_ss) abort();
    }
    memset(g_ss->tags, 0, sizeof(g_ss->tags));
    g_ss->n_tags = 0;
    g_st->cu_pool_len = 0;
    memset(g_model, 0, sizeof(g_model));
    memset(g_tagged, 0, sizeof(g_tagged));
    memset(g_pooled, 0, sizeof(g_pooled));
    g_model_n = 0;
    size_t nops = size / 3;
    for (size_t i = 0; i < nops; ++i) {
        uint8_t op = data[3 * i];
        unsigned k = ((unsigned)data[3 * i + 1] << 8 | data[3 * i + 2]) % W5H_KEYS;
        /* Dense key runs (op high bits) reach the 4096-tag rebuild with few input bytes. */
        unsigned run = 1u + ((op >> 2) & 0x3fu) * 3u;
        for (unsigned r = 0; r < run; ++r) {
            unsigned kk = (k + r * 97u) % W5H_KEYS;
            uint32_t mask = (1u << ((kk + op) % RT_STREAM_FENCES)) | (op & 0x80u ? 1u : 0u);
            switch (op & 3u) {
            case 0:
                rt_streams_tag_put(g_st, g_ss, key_ptr(kk), mask);
                model_put(kk, mask);
                break;
            case 1: {
                int at = rt_streams_tag_find(g_ss, key_ptr(kk));
                if (at >= 0) rt_streams_tag_erase(g_ss, (unsigned)at);
                if (g_tagged[kk]) { g_tagged[kk] = false; g_model[kk] = 0; g_model_n--; }
                break;
            }
            case 2: pool_add(kk); break;
            default: pool_del(kk); break;
            }
        }
        if ((i & 255u) == 255u) check_all();
    }
    check_all();
    return 0;
}
#else /* !RT_POOL_TAG_SLOTS: exercise live rt_cuda_streams.h park/drain bookkeeping on origin/main */
static RtState *g_st;
static RtCudaStreamsState *g_ss;
static CUdeviceptr g_freed[4096];
static size_t g_nfreed;

static CUresult fake_mem_free(CUdeviceptr p) {
    if (g_nfreed < sizeof(g_freed) / sizeof(*g_freed)) g_freed[g_nfreed++] = p;
    return CUDA_SUCCESS;
}

static CUdeviceptr key_ptr(unsigned k) { return (CUdeviceptr)0x7f0000000000ULL + ((CUdeviceptr)k + 1u) * 256u; }

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (!g_st) {
        g_st = (RtState *)calloc(1, sizeof(RtState));
        g_ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!g_st || !g_ss) abort();
        g_st->streams_state = g_ss;
        g_st->cu.cuMemFree_v2 = fake_mem_free;
    }
    g_nfreed = 0;
    size_t parked = 0;
    size_t nops = size / 3;
    if (nops > 2048) nops = 2048;
    for (size_t i = 0; i < nops; ++i) {
        uint8_t op = data[3 * i];
        unsigned k = ((unsigned)data[3 * i + 1] << 8 | data[3 * i + 2]) % W5H_KEYS;
        if ((op & 3u) != 3u) {
            if (!rt_streams_park(g_ss, key_ptr(k))) abort();
            parked++;
            if (!rt_streams_has_parked(g_st)) abort();
        } else {
            size_t before = g_nfreed;
            rt_streams_free_parked(g_st);
            if (g_nfreed - before != parked && g_nfreed < sizeof(g_freed) / sizeof(*g_freed)) abort();
            parked = 0;
            if (rt_streams_has_parked(g_st)) abort();
        }
    }
    rt_streams_free_parked(g_st);
    if (rt_streams_has_parked(g_st)) abort();
    return 0;
}
#endif /* RT_POOL_TAG_SLOTS */
