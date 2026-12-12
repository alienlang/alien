#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
/* The requested one-file build embeds the implementation. The Makefile
 * instead links this same test to the exported shared-library ABI. */
#ifndef RT_DW_TEST_LINKED
#include "rt_dw_stream.c"
#endif
#include "rt_dw_stream.h"
#include "rt_device_abi.h"

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <float.h>
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "FAIL line %d: %s\n", __LINE__, #x); exit(1); } } while (0)
enum { B = 3, D = 5, T = 3, S = 2, M = 3, L = 2, FRAMES = 8, CAP = 1024 };
static const uint64_t tab[] = {17, 1, 1000000033};
static const float mean[] = {0, 0.75f, -19, -0.5f, 0x1p-126f};
static const float inv[] = {1, 0.125f, 1, -2, 0.5f};
static const uint64_t seed = UINT64_C(0xfedcba9876543210);
static const float features[B * D] = {
    NAN, INFINITY, -INFINITY, -0.0f, 0x1p-149f, -10, 0.49999997f, 0.5f, 1, 1000001,
    1000000, 0.00000001f, 137.5f, 2, 0x1.01p-126f
};
static const uint64_t sparse0[] = {0, UINT64_MAX, 12345, UINT64_C(0x8000000000000000), 7};
static const uint64_t sparse1[] = {0, 1, 7, 6, 4, 3};
static const uint32_t off0[] = {0, 0, 2, 2, 2, 2, 2, 2, 4, 5};
static const uint32_t off1[] = {0, 1, 2, 3, 3, 3, 3, 4, 4, 6};
static const uint32_t lengths[] = {0, 1, 6, 3, 4, 2};
static const int64_t events[] = {-1, 17, 18, 19, 20, 21, 22, 30, 31, 32, 41, 42, 43, 44, 50, 51};
/* Independent expectations: binary32 log1p and normalization, unsigned
 * seed/fmix reductions per table, and explicit chronological tails. */
static const uint16_t dense_gold[2][B * D] = {
    {0, 0xbdc0, 0x4120, 0xbf80, 0x8040, 0, 0xbd30, 0x4120, 0xc019, 0x40dd, 0x4120, 0xbdc0, 0x4120, 0xc04d, 0},
    {0, 0xbdc0, 0x4120, 0xc019, 0x3eb1, 0, 0x3caa, 0x4120, 0xc04d, 0x40dd, 0x4120, 0xbbe9, 0x4120, 0xc071, 0x3eb1}
};
static const uint64_t hash_gold[2][6] = {
    {3, 2, 381898363, 602107588, 905537241}, {3, 2, 7, 403305769, 504550216, 134459416}
};
static const int64_t event_gold[2][B * S * M] = {
    {0, 0, 0, -1, 0, 0, 20, 21, 22, 30, 31, 32, 42, 43, 44, 50, 51, 0},
    {0, 0, 0, 0, 0, 0, 21, 22, 23, 31, 32, 33, 43, 44, 45, 51, 52, 0}
};

static float feature(unsigned i, unsigned variant) { return variant ? features[i] + 1 : features[i]; }

static void put_le(uint8_t *p, uint64_t x, unsigned width) {
    for (unsigned i = 0; i < width; ++i) p[i] = (uint8_t)(x >> (8 * i));
}

static uint32_t get_le32(const uint8_t *p) {
    return rt_device_le32(p);
}

static uint32_t fbits(float x) {
    uint32_t y;
    memcpy(&y, &x, 4);
    return y;
}

static void frame_hdr(uint8_t *p, const rt_dw_stream_config_t *c, unsigned flags, size_t nnz, size_t ev) {
    const uint32_t f[] = {RT_DW_MAGIC, 1, RT_DW_HEADER_BYTES, flags, c->batch_size, c->d_dense,
                          c->n_tables, c->n_uhm_seqs, c->uhm_max_len, c->n_task_labels};
    for (size_t i = 0; i < sizeof(f) / sizeof(*f); ++i) put_le(p + i * 4, f[i], 4);
    put_le(p + 40, nnz, 8);
    put_le(p + 48, ev, 8);
}

static void mark(uint8_t *p, unsigned col, size_t n) { put_le(p + 64 + col * 8, n, 8); }

static rt_dw_stream_config_t config(unsigned backend, unsigned repeat, int32_t dtype) {
    return (rt_dw_stream_config_t){.batch_size = B, .d_dense = D, .n_tables = T, .n_uhm_seqs = S,
                                   .uhm_max_len = M, .n_task_labels = L, .backend = backend, .repeat = repeat,
                                   .sparse_offset_dtype = dtype, .max_sparse_ids = 6, .max_uhm_ids = 16,
                                   .max_frame_bytes = CAP, .table_rows = tab, .hash_seed = seed,
                                   .mean = mean, .inv_std = inv};
}

/* Generate independent LE frames without the decoder or native struct layout. */
static size_t make_frame(uint8_t *p, const rt_dw_stream_config_t *c, unsigned variant) {
    unsigned flags = RT_DW_CODEC(RT_DW_WEIGHTS, RT_DW_RLE);
    if (variant) flags |= RT_DW_CODEC(RT_DW_SPARSE_IDS, RT_DW_BITPACK);
    unsigned w = c->sparse_offset_dtype == RT_FFI_I32 ? 4 : 8;
    if (w == 4) flags |= RT_DW_OFFSET_I32;
    frame_hdr(p, c, flags, 5 + variant, 16);
    size_t n = RT_DW_HEADER_BYTES;
    mark(p, RT_DW_DENSE, n);
    for (unsigned i = 0; i < B * D; ++i, n += 4) put_le(p + n, fbits(feature(i, variant)), 4);
    mark(p, RT_DW_SPARSE_OFFSETS, n);
    for (unsigned i = 0; i <= T * B; ++i, n += w) put_le(p + n, (variant ? off1 : off0)[i], w);
    mark(p, RT_DW_SPARSE_IDS, n);
    if (variant) {
        uint32_t packed = 0;
        p[n++] = 3;
        for (unsigned i = 0; i < 6; ++i) packed |= (uint32_t)sparse1[i] << (3 * i);
        put_le(p + n, packed, 3); n += 3;
    } else for (unsigned i = 0; i < 5; ++i, n += 8) put_le(p + n, sparse0[i], 8);
    mark(p, RT_DW_UHM_LENGTHS, n);
    for (unsigned i = 0; i < B * S; ++i, n += 4) put_le(p + n, lengths[i], 4);
    mark(p, RT_DW_UHM_IDS, n);
    for (unsigned i = 0; i < 16; ++i, n += 8) put_le(p + n, (uint64_t)(events[i] + variant), 8);
    mark(p, RT_DW_LABELS, n);
    for (unsigned i = 0; i < B * L; ++i, n += 4) put_le(p + n, fbits((float)i - variant), 4);
    mark(p, RT_DW_WEIGHTS, n);
    put_le(p + n, 2, 4);
    for (unsigned i = 0; i < 2; ++i) {
        put_le(p + n + 4 + i * 8, i ? (B - 1) * L : L, 4);
        put_le(p + n + 8 + i * 8, fbits(0.5f + variant), 4);
    }
    n += 20;
    put_le(p + 56, n, 8);
    CHECK(n <= CAP);
    return n;
}

static double now(void) {
    struct timespec ts;
    CHECK(clock_gettime(CLOCK_MONOTONIC, &ts) == 0);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static int next(rt_dw_stream_t *st, uint64_t stream, rt_dw_gpu_slab_t *out) {
    double end = now() + 10;
    for (;;) {
        int rc = rt_dw_stream_acquire_gpu_batch(st, stream, out);
        if (rc != RT_DW_AGAIN) return rc;
        CHECK(now() < end);
        sched_yield();
    }
}

static rt_dw_stream_t *open_stream(rt_dw_source_t src, rt_dw_stream_config_t c) {
    rt_dw_stream_t *st;
    CHECK(src.read_batch && rt_dw_stream_create(&st, src, &c) == RT_DW_OK);
    CHECK(rt_dw_stream_start(st) == RT_DW_OK);
    return st;
}

typedef struct {
    uint16_t dense[B * D];
    uint8_t offs[(T * B + 1) * 8];
    uint64_t hash[6];
    int64_t uhm[B * S * M];
    float labels[B * L], weights[B * L];
} Snapshot;

typedef CUresult (*Download)(void *, CUdeviceptr, size_t, CUstream);

static void snapshot(Snapshot *dst, const rt_dw_gpu_slab_t *v, unsigned variant, int32_t dtype,
                     Download download, CUstream stream) {
    void *target[] = {dst->dense, dst->offs, dst->hash, dst->uhm, dst->labels, dst->weights};
    const uint64_t ptr[] = {v->d_dense_bf16, v->d_sparse_offsets, v->d_sparse_ids, v->d_uhm_ids,
                            v->d_labels, v->d_weights};
    const int32_t types[] = {RT_FFI_BF16, dtype, RT_FFI_I64, RT_FFI_I64, RT_FFI_F32, RT_FFI_F32};
    const size_t counts[] = {B * D, T * B + 1, 5 + variant, B * S * M, B * L, B * L};
    const size_t widths[] = {2, dtype == RT_FFI_I32 ? 4 : 8, 8, 8, 4, 4};
    CHECK(v->bytes && !(v->base % 256) && !(v->bytes % 256));
    CHECK(v->backend == (download ? RT_DW_CUDA : RT_DW_CPU));
    for (unsigned i = 0; i < RT_DW_ARGS; ++i) {
        size_t bytes = counts[i] * widths[i];
        CHECK(v->offsets[i] <= v->bytes && bytes <= v->bytes - v->offsets[i] && !(v->offsets[i] % 256));
        CHECK(!i || v->offsets[i] >= v->offsets[i - 1] + counts[i - 1] * widths[i - 1]);
        CHECK(ptr[i] == v->base + v->offsets[i] && ptr[i] == v->args[i].dev_ptr);
        CHECK(v->args[i].numel == (int64_t)counts[i] && v->args[i].dtype == types[i] && !v->args[i].flags);
        if (download) CHECK(download(target[i], ptr[i], bytes, stream) == CUDA_SUCCESS);
        else memcpy(target[i], (const void *)(uintptr_t)ptr[i], bytes);
    }
}

static void compare(const Snapshot *v, unsigned variant, int32_t dtype) {
    const uint32_t *offs = variant ? off1 : off0;
    unsigned width = dtype == RT_FFI_I32 ? 4 : 8;
    for (unsigned i = 0; i <= T * B; ++i) {
        uint64_t n;
        if (width == 4) { uint32_t word; memcpy(&word, v->offs + i * 4, 4); n = word; }
        else memcpy(&n, v->offs + i * 8, 8);
        CHECK(n == offs[i]);
    }
    for (unsigned i = 0; i < B * D; ++i) {
        CHECK(v->dense[i] == dense_gold[variant][i]);
        CHECK(v->dense[i] == rt_dw_dense_ref(feature(i, variant), mean[i % D], inv[i % D]));
    }
    for (unsigned t = 0; t < T; ++t)
        for (unsigned i = offs[t * B]; i < offs[(t + 1) * B]; ++i) {
            CHECK(v->hash[i] == hash_gold[variant][i]);
            CHECK(v->hash[i] == rt_dw_hash_ref((variant ? sparse1 : sparse0)[i], seed, tab[t]));
        }
    CHECK(memcmp(v->uhm, event_gold[variant], sizeof(v->uhm)) == 0);
    size_t start = 0;
    for (unsigned row = 0; row < B * S; ++row) {
        int64_t x[6], want[M];
        for (unsigned i = 0; i < lengths[row]; ++i) x[i] = events[start + i] + variant;
        rt_dw_uhm_ref(want, M, x, lengths[row]);
        CHECK(memcmp(want, v->uhm + row * M, sizeof(want)) == 0);
        start += lengths[row];
    }
    for (unsigned i = 0; i < B * L; ++i) {
        CHECK(v->labels[i] == (float)i - variant);
        CHECK(v->weights[i] == 0.5f + variant);
    }
}

static void refs(void) {
    CHECK(rt_dw_dense_ref(NAN, 1, 2) == 0xc000);
    CHECK(rt_dw_dense_ref(-1, 0, 1) == 0);
    CHECK(rt_dw_dense_ref(1000001, 0, 1) == 0x4120);
    CHECK(rt_dw_dense_ref(1000000, 0, -1) == 0xc120);
    CHECK(rt_dw_dense_ref(0, -0x1.01p0f, 1) == 0x3f80); /* ties to even */
    CHECK(rt_dw_dense_ref(0, -0x1.03p0f, 1) == 0x3f82);
    CHECK(rt_dw_dense_ref(1, 0, 1) == 0x3f31);
    CHECK(rt_dw_hash_ref(1, 0, 100) == 4 && rt_dw_hash_ref(UINT64_MAX, 0, 100) == 89);
    CHECK(rt_dw_hash_ref(1, 0, 0) == 0 && rt_dw_hash_ref(UINT64_MAX, seed, 0) == 0); /* no SIGFPE */
    int64_t out[4];
    rt_dw_uhm_ref(out, 4, events, 6);
    CHECK(out[0] == 18 && out[3] == 21);
    rt_dw_uhm_ref(out, 4, NULL, 0);
    CHECK(!out[0] && !out[3]);
#ifndef RT_DW_TEST_LINKED
    /* Zero-length RAW decode must not invoke memcpy(NULL, NULL, 0) UB; NULL non-empty or width==0 rejected. */
    uint8_t raw4[4] = {1, 2, 3, 4};
    uint8_t raw_out[4] = {0};
    CHECK(dw_decode_column(NULL, 0, 4, RT_DW_RAW, false, NULL, 0));
    CHECK(!dw_decode_column(NULL, 1, 4, RT_DW_RAW, false, raw4, 4));
    CHECK(!dw_decode_column(raw_out, 1, 4, RT_DW_RAW, false, NULL, 4));
    CHECK(!dw_decode_column(raw_out, 1, 0, RT_DW_RAW, false, raw4, 0));
#endif
}

typedef struct { int fd; const uint8_t *p; size_t bytes; } Writer;

static void write_all(int fd, const uint8_t *p, size_t len, size_t fragment) {
    while (len) {
        ssize_t n = write(fd, p, len < fragment ? len : fragment);
        if (n < 0 && errno == EINTR) continue;
        CHECK(n > 0);
        p += n; len -= (size_t)n;
    }
}

static void *pipe_writer(void *arg) {
    Writer *w = arg;
    write_all(w->fd, w->p, w->bytes, 7);
    CHECK(close(w->fd) == 0);
    return NULL;
}

static void check_cpu(rt_dw_source_t src, rt_dw_stream_config_t c, bool repeat) {
    rt_dw_stream_t *st = open_stream(src, c);
    rt_dw_gpu_slab_t v[2];
    uint64_t base[2] = {0};
    for (unsigned i = 0; i < FRAMES; i += 2) {
        for (unsigned k = 0; k < 2; ++k) {
            CHECK(next(st, 0, &v[k]) == RT_DW_OK && v[k].sequence == i + k);
            if (i) CHECK(v[k].base == base[k]);
            else base[k] = v[k].base;
        }
        CHECK(base[0] != base[1]);
        CHECK(rt_dw_stream_destroy(st) == RT_DW_BUSY);
        if (repeat || i + 2 < FRAMES) CHECK(rt_dw_stream_acquire_gpu_batch(st, 0, &v[0]) == RT_DW_AGAIN);
        rt_dw_gpu_slab_t stale = v[0];
        stale.sequence += RT_DW_SLAB_SLOTS;
        CHECK(rt_dw_stream_release_gpu_batch(st, &stale) == RT_DW_INVALID);
        for (unsigned k = 2; k--;) {
            Snapshot got;
            snapshot(&got, &v[k], k, c.sparse_offset_dtype, NULL, NULL);
            compare(&got, k, c.sparse_offset_dtype);
            CHECK(rt_dw_stream_release_gpu_batch(st, &v[k]) == RT_DW_OK);
            CHECK(rt_dw_stream_release_gpu_batch(st, &v[k]) == RT_DW_INVALID);
        }
    }
    if (!repeat) CHECK(next(st, 0, &v[0]) == RT_DW_EOF);
    CHECK(rt_dw_stream_destroy(st) == RT_DW_OK);
}

static void check_sources(void) {
    rt_dw_stream_config_t c = config(RT_DW_CPU, 0, RT_FFI_I64);
    uint8_t data[FRAMES * CAP];
    size_t n = 0;
    for (unsigned i = 0; i < FRAMES; ++i) n += make_frame(data + n, &c, i % 2);
    char path[] = "/tmp/alien-dw-stream-XXXXXX";
    int fd = mkstemp(path);
    CHECK(fd >= 0);
    write_all(fd, data, n, n);
    CHECK(close(fd) == 0);
    rt_dw_source_t src = rt_dw_source_file_open(path);
    CHECK(unlink(path) == 0);
    check_cpu(src, c, false);
    int pipefd[2];
    CHECK(pipe(pipefd) == 0);
    src = rt_dw_source_fd_open(pipefd[0]);
    CHECK(close(pipefd[0]) == 0);
    Writer w = {pipefd[1], data, n};
    pthread_t thread;
    CHECK(pthread_create(&thread, NULL, pipe_writer, &w) == 0);
    check_cpu(src, c, false);
    CHECK(pthread_join(thread, NULL) == 0);

    c = config(RT_DW_CPU, 1, RT_FFI_I32);
    n = make_frame(data, &c, 0);
    n += make_frame(data + n, &c, 1);
    check_cpu(rt_dw_source_mem_open(data, n), c, true);
    c.repeat = 0;
    int sockets[2];
    CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sockets) == 0);
    src = rt_dw_source_fd_open(sockets[0]);
    CHECK(close(sockets[0]) == 0);
    rt_dw_stream_t *st = open_stream(src, c);
    rt_dw_gpu_slab_t v;
    CHECK(rt_dw_stream_acquire_gpu_batch(st, 0, &v) == RT_DW_AGAIN);
    memset(data + n, 0, 3);
    write_all(sockets[1], data, n + 3, 11); /* Complete frames, then a partial header. */
    for (unsigned i = 0; i < 2; ++i) {
        CHECK(next(st, 0, &v) == RT_DW_OK);
        CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_OK);
    }
    CHECK(rt_dw_stream_destroy(st) == RT_DW_OK); /* Writer still open. */
    CHECK(close(sockets[1]) == 0);

    /* Pipe stop_fd wake: caller's O_NONBLOCK flag is NOT mutated, and partial header with writer
     * kept open must still wake cleanly on destroy without deadlock. */
    int p2[2];
    CHECK(pipe(p2) == 0);
    int pflags_before = fcntl(p2[0], F_GETFL, 0);
    CHECK(pflags_before >= 0 && (pflags_before & O_NONBLOCK) == 0);
    src = rt_dw_source_fd_open(p2[0]);
    CHECK(src.read_batch != NULL);
    int pflags_after = fcntl(p2[0], F_GETFL, 0);
    CHECK(pflags_after >= 0 && (pflags_after & O_NONBLOCK) == 0);
    CHECK(close(p2[0]) == 0);
    st = open_stream(src, c);
    CHECK(rt_dw_stream_acquire_gpu_batch(st, 0, &v) == RT_DW_AGAIN);
    uint8_t partial[3] = {0x41, 0x4c, 0x44};
    write_all(p2[1], partial, sizeof(partial), sizeof(partial));
    CHECK(rt_dw_stream_destroy(st) == RT_DW_OK);
    CHECK(close(p2[1]) == 0);
}

static void expect_end(const uint8_t *p, size_t n, rt_dw_stream_config_t c, int expected, bool prefix) {
    rt_dw_stream_t *st = open_stream(rt_dw_source_mem_open(p, n), c);
    rt_dw_gpu_slab_t v;
    if (prefix) {
        CHECK(next(st, 0, &v) == RT_DW_OK);
        CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_OK);
    }
    for (unsigned i = 0; i < 2; ++i) CHECK(next(st, 0, &v) == expected);
    CHECK(rt_dw_stream_destroy(st) == RT_DW_OK);
}

static void check_invalid(void) {
    rt_dw_stream_config_t c = config(RT_DW_CPU, 0, RT_FFI_I64);
    uint8_t data[2 * CAP];
    size_t n = make_frame(data, &c, 0), m = make_frame(data + n, &c, 1);
    expect_end(data, n + m - 1, c, RT_DW_FORMAT, true);
    expect_end(data, 1, c, RT_DW_FORMAT, false);
    expect_end(NULL, 0, c, RT_DW_EOF, false);
    c.repeat = 1;
    expect_end(NULL, 0, c, RT_DW_EOF, false);
    c.repeat = 0;
    c.max_frame_bytes = n - 1;
    expect_end(data, n, c, RT_DW_LIMIT, false);
    c.max_frame_bytes = CAP;
    for (unsigned k = 0; k < 13; ++k) {
        n = make_frame(data, &c, 1);
        size_t offsets = get_le32(data + 64 + 8 * RT_DW_SPARSE_OFFSETS);
        size_t ids = get_le32(data + 64 + 8 * RT_DW_SPARSE_IDS);
        size_t lens = get_le32(data + 64 + 8 * RT_DW_UHM_LENGTHS);
        size_t weights = get_le32(data + 64 + 8 * RT_DW_WEIGHTS);
        switch (k) {
        case 0: put_le(data + 12, UINT32_C(1) << 31, 4); break;
        case 1: put_le(data + offsets, 1, 8); break;
        case 2: data[ids + 3] |= 0x80; break;
        case 3: put_le(data + lens, 17, 4); break;
        case 4: put_le(data + weights + 4, B * L + 1, 4); break;
        case 5: put_le(data + 64 + 8 * RT_DW_UHM_LENGTHS, UINT64_MAX, 8); break;
        case 6: put_le(data + 16, UINT32_MAX, 4); break;
        case 7: put_le(data, 0, 4); break;
        case 8: put_le(data + 4, 2, 4); break;
        case 9: put_le(data + 40, c.max_sparse_ids + 1, 8); break;
        case 10: put_le(data + offsets + 16, 0, 8); break;
        case 11: put_le(data + weights + 4, 0, 4); break;
        case 12: put_le(data + 12, RT_DW_CODEC(RT_DW_DENSE, RT_DW_BITPACK), 4); break;
        }
        expect_end(data, n, c, k == 9 ? RT_DW_LIMIT : RT_DW_FORMAT, false);
    }
    rt_dw_source_t src = rt_dw_source_mem_open(data, n);
    rt_dw_stream_t *st = NULL;
    c.max_sparse_ids = UINT64_C(0x10000000a);
    c.sparse_offset_dtype = RT_FFI_I32;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    /* Large 64-bit counts and multiplication overflows must fail with RT_DW_LIMIT before narrowing. */
    c.sparse_offset_dtype = RT_FFI_I64;
    c.max_sparse_ids = UINT64_MAX;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    c.max_sparse_ids = 6;
    c.max_uhm_ids = UINT64_MAX;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    c.max_uhm_ids = 16;
    c.batch_size = UINT32_MAX;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    c.batch_size = 65536;
    c.n_uhm_seqs = 65536;
    c.uhm_max_len = UINT32_MAX;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    /* Layout overflow near PTRDIFF_MAX must fail cleanly without unsigned underflow. */
    c = config(RT_DW_CPU, 0, RT_FFI_I64);
    c.batch_size = UINT32_MAX;
    c.d_dense = UINT32_MAX;
    CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_LIMIT && !st);
    src.close(src.ctx);
    /* Zero-optional-dimension config with minimal 124-byte frame (1 leading sparse offset). */
    rt_dw_stream_config_t zc = {.batch_size = 2, .backend = RT_DW_CPU, .sparse_offset_dtype = RT_FFI_I32,
                                .max_frame_bytes = RT_DW_HEADER_BYTES + 4};
    uint8_t zframe[RT_DW_HEADER_BYTES + 4] = {0};
    frame_hdr(zframe, &zc, RT_DW_OFFSET_I32, 0, 0);
    put_le(zframe + 56, sizeof(zframe), 8);
    mark(zframe, RT_DW_DENSE, RT_DW_HEADER_BYTES);
    mark(zframe, RT_DW_SPARSE_OFFSETS, RT_DW_HEADER_BYTES);
    for (unsigned col = RT_DW_SPARSE_IDS; col < RT_DW_COLUMNS; ++col) mark(zframe, col, sizeof(zframe));
    rt_dw_stream_t *zst = open_stream(rt_dw_source_mem_open(zframe, sizeof(zframe)), zc);
    rt_dw_gpu_slab_t zv;
    CHECK(next(zst, 0, &zv) == RT_DW_OK && zv.sequence == 0 && zv.args[RT_DW_ARG_SPARSE_OFFSETS].numel == 1);
    CHECK(rt_dw_stream_release_gpu_batch(zst, &zv) == RT_DW_OK);
    CHECK(next(zst, 0, &zv) == RT_DW_EOF);
    CHECK(rt_dw_stream_destroy(zst) == RT_DW_OK);
}

typedef struct {
    uint8_t data[CAP];
    size_t len;
    unsigned reads, rewinds, closes;
    bool borrow;
    int terminal;
} Custom;

static int custom_read(void *arg, uint8_t *scratch, size_t cap, int stop, const uint8_t **frame, size_t *len) {
    Custom *c = arg;
    CHECK(stop >= 0 && c->len <= cap);
    if (c->reads++) {
        memset(c->data, 0, c->len); /* The preceding borrowed frame has expired. */
        return c->terminal;
    }
    if (!c->borrow) memcpy(scratch, c->data, c->len);
    *frame = c->borrow ? c->data : scratch;
    *len = c->len;
    return RT_DW_OK;
}

static int custom_rewind(void *arg) {
    ++((Custom *)arg)->rewinds;
    return RT_DW_IO;
}

static void custom_close(void *arg) { ++((Custom *)arg)->closes; }

static void check_custom(void) {
    for (unsigned k = 0; k < 3; ++k) {
        Custom fixture = {.borrow = k == 0, .terminal = k == 0 ? RT_DW_EOF : k == 1 ? RT_DW_IO : RT_DW_AGAIN};
        rt_dw_stream_config_t c = config(RT_DW_CPU, k == 0, RT_FFI_I32);
        uint64_t rows[T];
        memcpy(rows, tab, sizeof(rows));
        c.table_rows = rows;
        fixture.len = make_frame(fixture.data, &c, 0);
        rt_dw_source_t src = {custom_read, custom_rewind, custom_close, &fixture};
        rt_dw_stream_t *st = NULL;
        CHECK(rt_dw_stream_create(&st, src, &c) == RT_DW_OK);
        memset(rows, 0, sizeof(rows));
        rt_dw_gpu_slab_t v;
        CHECK(rt_dw_stream_acquire_gpu_batch(st, 0, &v) == RT_DW_INVALID);
        CHECK(rt_dw_stream_start(st) == RT_DW_OK);
        CHECK(rt_dw_stream_start(st) == RT_DW_INVALID);
        CHECK(next(st, 0, &v) == RT_DW_OK);
        Snapshot snap;
        snapshot(&snap, &v, 0, c.sparse_offset_dtype, NULL, NULL);
        compare(&snap, 0, c.sparse_offset_dtype);
        CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_OK);
        CHECK(next(st, 0, &v) == RT_DW_IO);
        CHECK(next(st, 0, &v) == RT_DW_IO);
        CHECK(rt_dw_stream_destroy(st) == RT_DW_OK);
        CHECK(fixture.closes == 1 && fixture.reads == 2 && fixture.rewinds == (k == 0));
    }
}

#define TEST_CUDA(X) \
    X(cuInit, (unsigned)) X(cuDeviceGetCount, (int *)) X(cuDeviceGet, (CUdevice *, int)) \
    X(cuDeviceGetAttribute, (int *, int, CUdevice)) X(cuDevicePrimaryCtxRetain, (CUcontext *, CUdevice)) \
    X(cuDevicePrimaryCtxRelease_v2, (CUdevice)) X(cuCtxSetCurrent, (CUcontext)) \
    X(cuStreamCreate, (CUstream *, unsigned)) X(cuStreamSynchronize, (CUstream)) \
    X(cuStreamDestroy_v2, (CUstream)) X(cuMemHostAlloc, (void **, size_t, unsigned)) \
    X(cuMemFreeHost, (void *)) X(cuMemcpyDtoHAsync_v2, (void *, CUdeviceptr, size_t, CUstream))

static void bench_gpu(CUstream stream) {
    enum { ROWS = 4096, COLS = 32, TABLES = 4, EVENTS = 12, BATCHES = 128 };
    float mu[COLS] = {0}, inv_std[COLS];
    for (unsigned i = 0; i < COLS; ++i) inv_std[i] = 1;
    const uint64_t buckets[TABLES] = {257, 8191, 131071, 1048573};
    const size_t counts[] = {ROWS * COLS, ROWS * TABLES + 1, ROWS * TABLES * 2,
                             ROWS, ROWS * EVENTS, ROWS, ROWS};
    const unsigned widths[] = {4, 4, 8, 4, 8, 4, 4};
    size_t n = RT_DW_HEADER_BYTES;
    for (unsigned i = 0; i < RT_DW_COLUMNS; ++i) n += counts[i] * widths[i];
    rt_dw_stream_config_t c = {.batch_size = ROWS, .d_dense = COLS, .n_tables = TABLES, .n_uhm_seqs = 1,
                               .uhm_max_len = 8, .n_task_labels = 1, .backend = RT_DW_CUDA, .repeat = 1,
                               .sparse_offset_dtype = RT_FFI_I32, .max_sparse_ids = counts[RT_DW_SPARSE_IDS],
                               .max_uhm_ids = counts[RT_DW_UHM_IDS], .max_frame_bytes = n,
                               .table_rows = buckets, .mean = mu, .inv_std = inv_std};
    uint8_t *data = malloc(n);
    CHECK(data);
    frame_hdr(data, &c, RT_DW_OFFSET_I32, (size_t)c.max_sparse_ids, (size_t)c.max_uhm_ids);
    put_le(data + 56, n, 8);
    size_t off = RT_DW_HEADER_BYTES;
    for (unsigned col = 0; col < RT_DW_COLUMNS; ++col) {
        mark(data, col, off);
        for (size_t i = 0; i < counts[col]; ++i, off += widths[col]) {
            uint64_t v = i;
            if (col == RT_DW_DENSE) v = fbits((float)(i % 512));
            if (col == RT_DW_SPARSE_OFFSETS) v = i * 2;
            if (col == RT_DW_UHM_LENGTHS) v = EVENTS;
            if (col == RT_DW_LABELS || col == RT_DW_WEIGHTS) v = fbits(1.0f);
            put_le(data + off, v, widths[col]);
        }
    }
    double start = now();
    rt_dw_stream_t *st = open_stream(rt_dw_source_mem_open(data, n), c);
    double setup = now() - start;
    start = now();
    for (unsigned i = 0; i < BATCHES; ++i) {
        rt_dw_gpu_slab_t v;
        CHECK(next(st, (uintptr_t)stream, &v) == RT_DW_OK);
        CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_OK);
    }
    CHECK(rt_dw_stream_destroy(st) == RT_DW_OK);
    double sec = now() - start;
    printf("[GPU] %.1f batches/s, %.1f MiB/s input (%u rows x %u columns, %.3f s setup)\n",
           BATCHES / sec, n * BATCHES / (sec * 1048576.0), ROWS, COLS, setup);
    free(data);
}

static bool skip_cuda(void *driver, const char *reason) {
    printf("[SKIP] live CUDA: %s\n", reason);
    if (driver) dlclose(driver);
    return false;
}

static bool check_gpu(void) {
    void *driver = dlopen("libcuda.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!driver) return skip_cuda(NULL, "libcuda.so.1 not found");
#define LOAD(symbol, args) CUresult (*symbol) args; do { \
        void *p = dlsym(driver, #symbol); \
        if (!p) return skip_cuda(driver, #symbol " not found"); \
        memcpy(&symbol, &p, sizeof(p)); \
    } while (0);
    TEST_CUDA(LOAD)
#undef LOAD
    int count = 0;
    CUdevice device = -1;
    if (cuInit(0) == CUDA_SUCCESS && cuDeviceGetCount(&count) == CUDA_SUCCESS)
        for (int i = 0; i < count; ++i) {
            int major;
            CUdevice d;
            CHECK(cuDeviceGet(&d, i) == CUDA_SUCCESS);
            CHECK(cuDeviceGetAttribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, d) == CUDA_SUCCESS);
            if (major >= 8) { device = d; break; }
        }
    if (device < 0) return skip_cuda(driver, "no sm_80+ device available");
    CUcontext ctx;
    CHECK(cuDevicePrimaryCtxRetain(&ctx, device) == CUDA_SUCCESS && cuCtxSetCurrent(ctx) == CUDA_SUCCESS);
    CUstream work[2];
    for (unsigned k = 0; k < 2; ++k) CHECK(cuStreamCreate(&work[k], 1) == CUDA_SUCCESS);
    Snapshot *snap;
    void *p;
    CHECK(cuMemHostAlloc(&p, FRAMES * sizeof(*snap), 0) == CUDA_SUCCESS);
    snap = p;
    for (unsigned k = 0; k < 2; ++k) {
        rt_dw_stream_config_t c = config(RT_DW_CUDA, 1, k ? RT_FFI_I64 : RT_FFI_I32);
        uint8_t data[2 * CAP];
        size_t n = make_frame(data, &c, 0);
        n += make_frame(data + n, &c, 1);
        rt_dw_stream_t *st = open_stream(rt_dw_source_mem_open(data, n), c);
        for (unsigned i = 0; i < FRAMES; ++i) {
            rt_dw_gpu_slab_t v;
            CUstream stream = work[(i / 2) % 2]; /* The same slab changes compute streams on reuse. */
            CHECK(next(st, (uintptr_t)stream, &v) == RT_DW_OK && v.sequence == i);
            snapshot(&snap[i], &v, i % 2, c.sparse_offset_dtype, cuMemcpyDtoHAsync_v2, stream);
            CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_OK);
        }
        CHECK(rt_dw_stream_destroy(st) == RT_DW_OK); /* Also drains the final consumer work. */
        for (unsigned i = 0; i < FRAMES; ++i) compare(&snap[i], i % 2, c.sparse_offset_dtype);
    }
    CHECK(cuMemFreeHost(snap) == CUDA_SUCCESS);
    puts("[PASS] live CUDA: exact dense/hash/UHM parity, two compute streams");
    bench_gpu(work[0]);
    for (unsigned k = 0; k < 2; ++k) {
        CHECK(cuStreamSynchronize(work[k]) == CUDA_SUCCESS);
        CHECK(cuStreamDestroy_v2(work[k]) == CUDA_SUCCESS);
    }
    CHECK(cuCtxSetCurrent(NULL) == CUDA_SUCCESS && cuDevicePrimaryCtxRelease_v2(device) == CUDA_SUCCESS);
    dlclose(driver);
    return true;
}

#ifndef RT_DW_TEST_LINKED
static unsigned mock_memfree_slabs_calls = 0;
static unsigned mock_memfree_stage_calls = 0;
static unsigned mock_memfree_host_calls = 0;
static unsigned mock_stream_destroy_calls = 0;
static unsigned mock_module_unload_calls = 0;
static unsigned mock_event_destroy_calls = 0;
static bool mock_ctx_dead = false;
static CUcontext mock_ctx_val = (CUcontext)(uintptr_t)0x1234;
static const CUdeviceptr mock_slabs_ptr = (CUdeviceptr)0x100000;
static const CUdeviceptr mock_stage_ptr = (CUdeviceptr)0x200000;

static CUresult mock_cuCtxGetCurrent(CUcontext *out) {
    if (mock_ctx_dead) return 1;
    *out = mock_ctx_val;
    return CUDA_SUCCESS;
}
static CUresult mock_cuEventRecord_fail(CUevent ev, CUstream s) { (void)ev; (void)s; return 1; }
static CUresult mock_cuStreamSynchronize_ok(CUstream s) { (void)s; return CUDA_SUCCESS; }
static CUresult mock_cuMemFree_track(CUdeviceptr p) {
    if (p == mock_slabs_ptr) ++mock_memfree_slabs_calls;
    else if (p == mock_stage_ptr) ++mock_memfree_stage_calls;
    return CUDA_SUCCESS;
}
static CUresult mock_cuMemFreeHost_track(void *p) {
    ++mock_memfree_host_calls;
    free(p);
    return CUDA_SUCCESS;
}
static CUresult mock_cuStreamDestroy_track(CUstream s) { (void)s; ++mock_stream_destroy_calls; return CUDA_SUCCESS; }
static CUresult mock_cuModuleUnload_track(CUmodule m) { (void)m; ++mock_module_unload_calls; return CUDA_SUCCESS; }
static CUresult mock_cuEventDestroy_track(CUevent e) { (void)e; ++mock_event_destroy_calls; return CUDA_SUCCESS; }

static void check_faulted_cuda_release_destroy(void) {
    for (unsigned dead_ctx = 0; dead_ctx < 2; ++dead_ctx) {
        rt_dw_stream_config_t c = config(RT_DW_CPU, 0, RT_FFI_I32);
        uint8_t data[CAP];
        size_t n = make_frame(data, &c, 0);
        rt_dw_stream_t *st = open_stream(rt_dw_source_mem_open(data, n), c);
        rt_dw_gpu_slab_t v;
        CHECK(next(st, 0, &v) == RT_DW_OK);
        /* Inject a failing CUDA event record while a batch is leased. */
        mock_memfree_slabs_calls = 0;
        mock_memfree_stage_calls = 0;
        mock_memfree_host_calls = 0;
        mock_stream_destroy_calls = 0;
        mock_module_unload_calls = 0;
        mock_event_destroy_calls = 0;
        mock_ctx_dead = dead_ctx != 0;
        void *saved_host_ring = NULL;
        pthread_mutex_lock(&st->mutex);
        saved_host_ring = st->host_ring;
        st->cu.lib = dlopen(NULL, RTLD_NOW | RTLD_LOCAL);
        CHECK(st->cu.lib != NULL);
        st->cu.ctx = mock_ctx_val;
        st->cu.slabs = mock_slabs_ptr;
        st->cu.stage = mock_stage_ptr;
        st->cu.copy = (CUstream)(uintptr_t)0x3000;
        st->cu.module = (CUmodule)(uintptr_t)0x4000;
        st->cu.input_done = (CUevent)(uintptr_t)0x5000;
        st->output[0].ready = (CUevent)(uintptr_t)0x5001;
        st->output[1].ready = (CUevent)(uintptr_t)0x5002;
        st->cu.cuCtxGetCurrent = mock_cuCtxGetCurrent;
        st->cu.cuEventRecord = mock_cuEventRecord_fail;
        st->cu.cuStreamSynchronize = mock_cuStreamSynchronize_ok;
        st->cu.cuMemFree = mock_cuMemFree_track;
        st->cu.cuMemFreeHost = mock_cuMemFreeHost_track;
        st->cu.cuStreamDestroy = mock_cuStreamDestroy_track;
        st->cu.cuModuleUnload = mock_cuModuleUnload_track;
        st->cu.cuEventDestroy = mock_cuEventDestroy_track;
        pthread_mutex_unlock(&st->mutex);
        CHECK(rt_dw_stream_release_gpu_batch(st, &v) == RT_DW_CUDA_ERROR);
        /* Wait for uploader to finish and verify final_status was NOT overwritten with RT_DW_STOPPED. */
        pthread_mutex_lock(&st->mutex);
        while (!st->finished) pthread_cond_wait(&st->change, &st->mutex);
        int observed_final = st->final_status;
        pthread_mutex_unlock(&st->mutex);
        CHECK(observed_final == RT_DW_CUDA_ERROR);
        CHECK(rt_dw_stream_acquire_gpu_batch(st, 0, &v) == RT_DW_CUDA_ERROR);
        /* Destroy must NOT deadlock in RT_DW_BUSY and must quarantine OUT_FAULTED slabs. */
        CHECK(rt_dw_stream_destroy(st) == RT_DW_CUDA_ERROR);
        CHECK(mock_memfree_slabs_calls == 0);
        if (!dead_ctx) {
            CHECK(mock_memfree_host_calls == 1);
            CHECK(mock_memfree_stage_calls == 1);
            CHECK(mock_stream_destroy_calls == 1);
            CHECK(mock_module_unload_calls == 1);
            CHECK(mock_event_destroy_calls == 2); /* input_done + non-faulted output[1].ready */
        } else {
            CHECK(mock_memfree_host_calls == 0);
            CHECK(mock_memfree_stage_calls == 0);
            CHECK(mock_stream_destroy_calls == 0);
            CHECK(mock_module_unload_calls == 0);
            CHECK(mock_event_destroy_calls == 0);
            free(saved_host_ring);
        }
    }
    puts("[PASS] faulted CUDA release/destroy: preserves final_status, drains safe resources, quarantines OUT_FAULTED slabs");
}
#endif

int main(void) {
    refs();
    check_sources();
    check_custom();
    check_invalid();
#ifndef RT_DW_TEST_LINKED
    check_faulted_cuda_release_destroy();
#endif
    puts("[PASS] CPU: file, pipe, socket, memory/custom sources, ring wrap, parity and malformed frames");
    const char *required = getenv("RT_DW_REQUIRE_CUDA");
    if (!check_gpu() && required && strcmp(required, "1") == 0) {
        fputs("[FAIL] live CUDA is required\n", stderr);
        return 1;
    }
    return 0;
}
