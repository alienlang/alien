/* tests/ml/fuzz/w5h_stream_tag_fuzz.c -- Thin C11 ABI + libFuzzer entry for w5h_stream_tag_fuzz.aln. */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

extern int aln_w5h_fuzz_one(const uint8_t *data, size_t size);

static RtState *g_st;
static RtCudaStreamsState *g_ss;
static CUdeviceptr g_freed[4096];
static size_t g_nfreed;

static CUresult fake_mem_free(CUdeviceptr p) {
    if (g_nfreed < sizeof(g_freed) / sizeof(*g_freed)) g_freed[g_nfreed++] = p;
    return CUDA_SUCCESS;
}

int w5h_has_tag_slots(void) {
#ifdef RT_POOL_TAG_SLOTS
    return RT_POOL_TAG_SLOTS;
#else
    return 0;
#endif
}

int w5h_stream_fences(void) {
#ifdef RT_STREAM_FENCES
    return RT_STREAM_FENCES;
#else
    return 32;
#endif
}

void w5h_reset_state(void) {
    if (!g_st) {
        g_st = (RtState *)calloc(1, sizeof(RtState));
        g_ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!g_st || !g_ss) abort();
        g_st->streams_state = g_ss;
        g_st->cu.cuMemFree_v2 = fake_mem_free;
    }
    g_nfreed = 0;
#ifdef RT_POOL_TAG_SLOTS
    memset(g_ss->tags, 0, sizeof(g_ss->tags));
    g_ss->n_tags = 0;
    g_st->cu_pool_len = 0;
#endif
}

int w5h_park(uint64_t p) { return rt_streams_park(g_ss, (CUdeviceptr)p) ? 1 : 0; }
int w5h_has_parked(void) { return rt_streams_has_parked(g_st) ? 1 : 0; }
void w5h_free_parked(void) { rt_streams_free_parked(g_st); }
size_t w5h_nfreed(void) { return g_nfreed; }

#ifdef RT_POOL_TAG_SLOTS
void w5h_pool_add(uint64_t p) {
    if (g_st->cu_pool_len < RT_MAX_POOL) g_st->cu_pool[g_st->cu_pool_len++] = (CudaPoolEntry){.dev_ptr = (CUdeviceptr)p, .alloc_bytes = 256};
}
void w5h_pool_del(uint64_t p) {
    for (int i = 0; i < g_st->cu_pool_len; ++i)
        if (g_st->cu_pool[i].dev_ptr == (CUdeviceptr)p) { g_st->cu_pool[i] = g_st->cu_pool[--g_st->cu_pool_len]; break; }
}
void w5h_tag_put(uint64_t p, uint32_t mask) { rt_streams_tag_put(g_st, g_ss, (CUdeviceptr)p, mask); }
int w5h_tag_find(uint64_t p) { return rt_streams_tag_find(g_ss, (CUdeviceptr)p); }
void w5h_tag_erase(unsigned at) { rt_streams_tag_erase(g_ss, at); }
int w5h_ntags(void) { return g_ss->n_tags; }
uint32_t w5h_slot_mask(unsigned at) { return g_ss->tags[at].mask; }
int w5h_slot_used(unsigned at) { return g_ss->tags[at].p != 0 ? 1 : 0; }
#else
void w5h_pool_add(uint64_t p) { (void)p; }
void w5h_pool_del(uint64_t p) { (void)p; }
void w5h_tag_put(uint64_t p, uint32_t m) { (void)p; (void)m; }
int w5h_tag_find(uint64_t p) { (void)p; return -1; }
void w5h_tag_erase(unsigned at) { (void)at; }
int w5h_ntags(void) { return 0; }
uint32_t w5h_slot_mask(unsigned at) { (void)at; return 0; }
int w5h_slot_used(unsigned at) { (void)at; return 0; }
#endif

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) { if (aln_w5h_fuzz_one(data, size) != 0) abort(); return 0; }
