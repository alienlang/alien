#ifndef ALIEN_ML_RT_BULK_IO_H
#define ALIEN_ML_RT_BULK_IO_H

/* The V1 control line commits a frame in the SHM request tail or the session's sealed bulk arena.
 * Legacy one-shot blob verbs remain available. All lanes are SPSC: serialize payload publication,
 * the RPC and response consumption. Snapshot descriptors before interpreting any shared bytes.
 *
 * ML B1 wire format (little endian): u32 magic "MLB1", u32 count, then count 32-byte descriptors
 * (u32 dtype, u32 reserved=0, u64 numel, u32 byte_offset, u32 byte_len, u64 handle). Payloads are
 * in descriptor order, aligned to 8 bytes, with no trailing bytes. Handle is zero on new upload,
 * the destination on upload-into and the source on download. All alignment gaps on download are zero.
 */
#define RT_BULK_INPUT "bulk-in.bin"
#define RT_BULK_OUTPUT "bulk-out.bin"
#define RT_BULK_ARENA_IN "bulk-arena-in.bin"
#define RT_BULK_ARENA_OUT "bulk-arena-out.bin"
#define RT_BULK_INLINE (256u * 1024u)
#define RT_BULK_TICKET 8u
#define RT_BULK_MAGIC UINT32_C(0x31424c4d)
#define RT_BULK_COUNT 256u
#define RT_BULK_DESC 32u
#define RT_BULK_CAP (64u * 1024u * 1024u)
#define RT_PIN_MIN (64u * 1024u)
#define RT_PIN_PORTABLE 1u /* CU_MEMHOSTALLOC_PORTABLE */

/* CUDA's optional cuMemcpyBatchAsync_v2 ABI, kept local to avoid an SDK dependency. */
typedef struct {
    int order;
    struct { int type, id; } src, dst;
    unsigned int flags;
} RtBulkCopyAttrs;
_Static_assert(sizeof(RtBulkCopyAttrs) == 24, "CUDA batch copy attribute layout");

typedef struct {
    void *ptr;
    size_t cap;
    CUresult (*alloc)(void **, size_t, unsigned int);
    CUresult (*release)(void *);
    CUresult (*copy_batch)(CUdeviceptr *, CUdeviceptr *, size_t *, size_t,
                           RtBulkCopyAttrs *, size_t *, size_t, CUstream);
    CUresult (*reg)(void *, size_t, unsigned int);
    CUresult (*unreg)(void *);
    CUmodule scatter_mod;
    CUfunction scatter_fn;
    CUdeviceptr scatter_dev;
    uint8_t *scatter_host;
    bool scatter_probed, probed;
} RtBulkStage;

typedef struct {
    uint8_t *base;
    int fd;
    size_t registered;
    uint64_t last_ticket;
} RtBulkArena;

/* Keep hot upload pages separate from CPU cache lines invalidated by device writes. */
static RtBulkArena rt_bulk_arena_in = {.fd = -1}, rt_bulk_arena_out = {.fd = -1};
static uint64_t rt_bulk_ring_ticket;
#define RT_BULK_ARENA_SIZE (RT_BULK_CAP + 65536u) /* room for a ticket and page alignment */
#define RT_BULK_TABLE (8u + RT_BULK_COUNT * RT_BULK_DESC)

/* The RPC daemon serves one RtState on one thread. Never used by the multi-session FFI library. */
static RtBulkStage rt_bulk_stage;

typedef struct {
    RtSlot *slot;
    uint64_t handle;
    int64_t numel;
    size_t off, bytes;
    RtDtype dt;
} RtBulkEntry;

typedef struct {
    RtBulkEntry entries[RT_BULK_COUNT];
    size_t count, size;
} RtBulkBatch;

/* A failed join leaves the mapped pages registered until CUDA/process teardown. */
static void rt_bulk_arena_close(RtBulkArena *a, bool drained) {
    if (a->base && (!a->registered || (drained && rt_bulk_stage.unreg(a->base) == CUDA_SUCCESS))) {
        (void)munmap(a->base, RT_BULK_ARENA_SIZE);
    }
    if (a->fd >= 0) close(a->fd);
    *a = (RtBulkArena){.fd = -1};
}

/* Release after draining the active stream and while the CUDA driver/context are still live. */
static void rt_bulk_cleanup(RtState *st) {
    if (st->is_inproc) return;
    /* On a terminal sync fault, leave the pin for CUDA/process teardown rather than
     * release storage that the driver may still reference. No session can reuse it. */
    RtBulkStage *p = &rt_bulk_stage;
    bool drained = !st->is_cuda || rt_cuda_sync(st) == CUDA_SUCCESS;
    if (drained) {
        if (p->ptr) (void)p->release(p->ptr);
        if (p->scatter_host) (void)p->release(p->scatter_host);
        if (p->scatter_dev) (void)st->cu.cuMemFree_v2(p->scatter_dev);
        if (p->scatter_mod) (void)st->cu.cuModuleUnload(p->scatter_mod);
    }
    rt_bulk_arena_close(&rt_bulk_arena_in, drained);
    rt_bulk_arena_close(&rt_bulk_arena_out, drained);
    rt_bulk_ring_ticket = 0;
    *p = (RtBulkStage){0};
    if (st->dir_fd >= 0) {
        (void)unlinkat(st->dir_fd, RT_BULK_INPUT, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_ARENA_IN, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_ARENA_OUT, 0);
    }
}

/* Discover optional Driver entry points once; the runtime has no SDK dependency. */
static void rt_bulk_cuda_probe(RtState *st) {
    RtBulkStage *p = &rt_bulk_stage;
    if (p->probed) return;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &p->alloc);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &p->release);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemcpyBatchAsync_v2", &p->copy_batch);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostRegister_v2", &p->reg);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostUnregister", &p->unreg);
    p->probed = true;
}

/* Grow private staging only for checked frames (or a checked single-tensor file). */
static uint8_t *rt_bulk_pin(RtState *st, size_t want, bool upload) {
    if (st->is_inproc || st->poisoned || !st->is_cuda || st->cu.is_capturing || want > RT_BULK_CAP ||
        (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2)) return NULL;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->alloc || !p->release) return NULL;
    if (want <= p->cap) return p->ptr;
    size_t cap = p->cap ? p->cap : RT_PIN_MIN;
    while (cap < want) cap *= 2;
    /* Only the copy helpers below submit DMA using ptr. All join before returning,
     * including on enqueue errors. A failed join poisons st, preventing growth/reuse. */
    if (p->ptr && p->release(p->ptr) != CUDA_SUCCESS) return NULL;
    p->ptr = NULL;
    p->cap = 0;
    void *next = NULL;
    if (p->alloc(&next, cap, RT_PIN_PORTABLE) != CUDA_SUCCESS || !next) return NULL;
    p->ptr = next;
    p->cap = cap;
    return p->ptr;
}

/* A sealed memfd acts like tmpfs but cannot be resized through the peer's descriptor. No pages
 * are committed by the size negotiation. Publish the daemon's live fd under the private session dir. */
static bool rt_bulk_arena_open(RtState *st, bool upload) {
#if defined(__linux__) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    const char *name = upload ? RT_BULK_ARENA_IN : RT_BULK_ARENA_OUT;
    if (a->base) return true;
    int fd = memfd_create("alien-ml-bulk", MFD_CLOEXEC | MFD_ALLOW_SEALING);
    if (fd < 0) return false;
    void *base = MAP_FAILED;
    char target[64];
    snprintf(target, sizeof(target), "/proc/%ld/fd/%d", (long)getpid(), fd);
    if (fchmod(fd, 0600) == 0 && ftruncate(fd, RT_BULK_ARENA_SIZE) == 0 &&
        fcntl(fd, F_ADD_SEALS, F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL) == 0) {
        base = mmap(NULL, RT_BULK_ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        if (base != MAP_FAILED && symlinkat(target, st->dir_fd, name) == 0) {
            a->fd = fd;
            a->base = base;
            return true;
        }
    }
    if (base != MAP_FAILED) (void)munmap(base, RT_BULK_ARENA_SIZE);
    close(fd);
#else
    (void)st;
    (void)upload;
#endif
    return false;
}

/* Register only after validating the frame or output handles, once per lane at steady state. */
static bool rt_bulk_arena_pin(RtState *st, size_t want, bool upload) {
    if (!st->is_cuda || (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2)) return false;
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    want += RT_BULK_TICKET;
    if (want <= a->registered) return true;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->reg || !p->unreg) return false;
    size_t cap = 16u * 1024u * 1024u;
    while (cap < want && cap < RT_BULK_CAP) cap *= 2u;
    if (cap < want) cap = RT_BULK_ARENA_SIZE;
    if (a->registered && p->unreg(a->base) != CUDA_SUCCESS) return false;
    a->registered = 0;
    if (p->reg(a->base, cap, RT_PIN_PORTABLE) != CUDA_SUCCESS) return false;
    a->registered = cap;
    return true;
}

/* Read the second half while the first half is being transferred. Join both before either
 * half is overwritten, including if the second read or enqueue fails. */
static bool rt_bulk_upload_pair(RtState *st, CUdeviceptr dst, size_t size, int fd, uint8_t *buf, bool *cuda_err) {
    const size_t half = RT_IO_CHUNK_BYTES / 2u;
    size_t a = size < half ? size : half;
    size_t b = size - a;
    if (!rt_read_fd_exact(fd, buf, a)) return false;
    CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(dst, buf, a, st->cu.stream);
    bool read_ok = true;
    if (rc == CUDA_SUCCESS && b) {
        read_ok = rt_read_fd_exact(fd, buf + half, b);
        if (read_ok) rc = st->cu.cuMemcpyHtoDAsync_v2(dst + a, buf + half, b, st->cu.stream);
    }
    bool synced = rt_cuda_sync(st) == CUDA_SUCCESS;
    *cuda_err = !synced || rc != CUDA_SUCCESS;
    return !*cuda_err && read_ok;
}

/* Record an event after the first DMA so the first file write can overlap the second DMA. */
static bool rt_bulk_download_pair(RtState *st, CUdeviceptr src, size_t size, int fd, uint8_t *buf, CUevent first) {
    const size_t half = RT_IO_CHUNK_BYTES / 2u;
    size_t a = size < half ? size : half;
    size_t b = size - a;
    CUresult rc = st->cu.cuMemcpyDtoHAsync_v2(buf, src, a, st->cu.stream);
    if (b) {
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(first, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuMemcpyDtoHAsync_v2(buf + half, src + a, b, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventSynchronize(first);
        bool wrote = rc == CUDA_SUCCESS && rt_write_file_all(fd, buf, a);
        return rt_cuda_sync(st) == CUDA_SUCCESS && wrote && rt_write_file_all(fd, buf + half, b);
    }
    return rt_cuda_sync(st) == CUDA_SUCCESS && rc == CUDA_SUCCESS && rt_write_file_all(fd, buf, a);
}

/* Reads directly into reusable pinned storage for large uploads, with no pageable bounce copy. */
static bool rt_cuda_upload_from_fd(RtState *st, CUdeviceptr dst, size_t size, int fd, bool *cuda_err) {
    size_t chunk = size <= RT_BULK_CAP ? size : RT_IO_CHUNK_BYTES;
    uint8_t *pinned = chunk >= RT_PIN_MIN ? rt_bulk_pin(st, chunk, true) : NULL;
    if (!pinned && chunk > RT_IO_CHUNK_BYTES) chunk = RT_IO_CHUNK_BYTES;
    uint8_t *tmp = pinned ? pinned : malloc(chunk);
    if (!tmp) return false;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = size - off < chunk ? size - off : chunk;
        if (pinned && size > RT_BULK_CAP) {
            if (!rt_bulk_upload_pair(st, dst + off, n, fd, tmp, cuda_err)) { ok = false; break; }
            off += n;
            continue;
        }
        if (!rt_read_fd_exact(fd, tmp, n)) { ok = false; break; }
        CUresult rc = pinned ? st->cu.cuMemcpyHtoDAsync_v2(dst + off, tmp, n, st->cu.stream)
                             : rt_cuda_upload_bytes_cap_safe(st, dst + off, tmp, n);
        bool synced = !pinned || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!synced || rc != CUDA_SUCCESS) { *cuda_err = true; ok = false; break; }
        off += n;
    }
    if (!pinned) free(tmp);
    return ok;
}

/* Enqueues DMA on the selected stream, so no pre-sync is needed on the pinned path. */
static bool rt_cuda_download_to_fd(RtState *st, CUdeviceptr src, size_t size, int fd) {
    size_t chunk = size <= RT_BULK_CAP ? size : RT_IO_CHUNK_BYTES;
    uint8_t *pinned = chunk >= RT_PIN_MIN ? rt_bulk_pin(st, chunk, false) : NULL;
    if (!pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return false;
    if (!size) return true;
    if (!pinned && chunk > RT_IO_CHUNK_BYTES) chunk = RT_IO_CHUNK_BYTES;
    uint8_t *tmp = pinned ? pinned : malloc(chunk);
    if (!tmp) return false;
    CUevent first = NULL;
    if (pinned && size > RT_BULK_CAP && st->cu.cuEventCreate(&first, 2u) != CUDA_SUCCESS) first = NULL;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = size - off < chunk ? size - off : chunk;
        if (first) {
            if (!rt_bulk_download_pair(st, src + off, n, fd, tmp, first)) { ok = false; break; }
            off += n;
            continue;
        }
        CUresult rc = pinned ? st->cu.cuMemcpyDtoHAsync_v2(tmp, src + off, n, st->cu.stream)
                             : st->cu.cuMemcpyDtoH_v2(tmp, src + off, n);
        bool synced = !pinned || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!synced || rc != CUDA_SUCCESS || !rt_write_file_all(fd, tmp, n)) { ok = false; break; }
        off += n;
    }
    if (first) (void)st->cu.cuEventDestroy_v2(first);
    if (!pinned) free(tmp);
    return ok;
}

/* Validate in a bounded domain before doing any offset arithmetic or touching a slot. */
static bool rt_bulk_extent(size_t *end, size_t bytes, size_t *off, size_t limit) {
    if (*end > limit) return false;
    size_t pad = (0u - *end) & 7u;
    if (pad > limit - *end) return false;
    size_t start = *end + pad;
    if (bytes > limit - start) return false;
    *off = start;
    *end = start + bytes;
    return true;
}

/* Use explicit endian loads/stores even when a descriptor is not naturally aligned. */
static uint64_t rt_bulk_get64(const uint8_t *p) {
    return rt_device_le32(p) | ((uint64_t)rt_device_le32(p + 4) << 32);
}

static void rt_bulk_put32(uint8_t *p, uint32_t v) {
    for (unsigned i = 0; i < 4; ++i) p[i] = (uint8_t)(v >> (8u * i));
}

static void rt_bulk_put64(uint8_t *p, uint64_t v) {
    rt_bulk_put32(p, (uint32_t)v);
    rt_bulk_put32(p + 4, (uint32_t)(v >> 32));
}

/* Validate the entire private snapshot before allocating or mutating anything. */
static const char *rt_bulk_parse(RtState *st, const uint8_t *buf, size_t size, bool into, RtBulkBatch *b) {
    if (size < 8u || rt_device_le32(buf) != RT_BULK_MAGIC) return "ERR_PARSE invalid bulk header";
    b->count = rt_device_le32(buf + 4);
    if (!b->count || b->count > RT_BULK_COUNT) return "ERR_PARSE invalid bulk count";
    size_t end = 8u + b->count * RT_BULK_DESC;
    if (end > size) return "ERR_PARSE truncated bulk descriptors";
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        const uint8_t *d = buf + 8u + i * RT_BULK_DESC;
        uint32_t dt = rt_device_le32(d);
        uint64_t n = rt_bulk_get64(d + 8);
        if (dt > DT_U8 || rt_device_le32(d + 4) != 0) return "ERR_INVALID_ARG invalid bulk dtype/reserved";
        e->dt = (RtDtype)dt;
        size_t elem = rt_dtype_size(e->dt);
        if (n > RT_BULK_CAP / elem) return "ERR_INVALID_ARG bulk numel overflow";
        e->numel = (int64_t)n;
        e->bytes = (size_t)n * elem;
        e->handle = rt_bulk_get64(d + 24);
        if (e->bytes != rt_device_le32(d + 20) ||
            !rt_bulk_extent(&end, e->bytes, &e->off, size) || e->off != rt_device_le32(d + 16)) {
            return "ERR_INVALID_ARG invalid bulk byte offset/length";
        }
        if (!into) {
            if (e->handle != 0) return "ERR_INVALID_ARG new upload has a target handle";
            continue;
        }
        e->slot = rt_lookup_handle(st, e->handle);
        if (!e->slot) return "ERR_STALE_HANDLE stale bulk upload target";
        if (e->slot->dtype != e->dt || e->slot->numel != e->numel || e->slot->nbytes != e->bytes ||
            e->slot->is_mmap || e->slot->is_kv_pool) return "ERR_INVALID_ARG invalid bulk upload target";
        for (size_t j = 0; j < i; ++j) {
            if (b->entries[j].slot == e->slot) return "ERR_INVALID_ARG duplicate bulk upload target";
        }
    }
    return end == size ? NULL : "ERR_INVALID_ARG trailing bulk bytes";
}

/* Return errors via the common V1 response path (including CUDA capture abort and poisoning). */
static void rt_bulk_error(int fd, uint64_t id, const char *reason) {
    const char *space = strchr(reason, ' ');
    char code[48];
    if (!space || (size_t)(space - reason) >= sizeof(code)) {
        send_err(fd, id, 0, "ERR_INTERNAL", "invalid bulk error");
        return;
    }
    size_t n = (size_t)(space - reason);
    memcpy(code, reason, n);
    code[n] = '\0';
    send_err(fd, id, 0, code, space + 1);
}

/* The scatter table is private: an untrusted peer can rewrite payload bytes, never GPU
 * pointers or extents. One CTA copies each tensor, including a 0..3 byte tail. */
static const char RT_BULK_SCATTER_PTX[] =
    ".version 6.0\n.target sm_50\n.address_size 64\n"
    ".visible .entry alien_bulk_scatter(.param .u64 staging, .param .u64 table) {\n"
    " .reg .pred %p; .reg .u32 %r<10>; .reg .u64 %a<8>;\n"
    " ld.param.u64 %a0, [staging]; ld.param.u64 %a1, [table];\n"
    " mov.u32 %r0, %ctaid.x; mul.wide.u32 %a2, %r0, 16; add.u64 %a1, %a1, %a2;\n"
    " ld.global.u64 %a3, [%a1]; ld.global.u32 %r1, [%a1+8]; ld.global.u32 %r2, [%a1+12];\n"
    " cvt.u64.u32 %a2, %r1; add.u64 %a0, %a0, %a2;\n"
    " mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x; and.b32 %r5, %r2, -4;\n"
    " shl.b32 %r6, %r3, 2; shl.b32 %r7, %r4, 2;\n"
    "words: setp.ge.u32 %p, %r6, %r5; @%p bra tail;\n"
    " cvt.u64.u32 %a4, %r6; add.u64 %a5, %a0, %a4; add.u64 %a6, %a3, %a4;\n"
    " ld.global.b32 %r8, [%a5]; st.global.b32 [%a6], %r8;\n"
    " add.u32 %r6, %r6, %r7; bra words;\n"
    "tail: add.u32 %r9, %r5, %r3; setp.ge.u32 %p, %r9, %r2; @%p bra done;\n"
    " cvt.u64.u32 %a4, %r9; add.u64 %a5, %a0, %a4; add.u64 %a6, %a3, %a4;\n"
    " ld.global.u8 %r8, [%a5]; st.global.u8 [%a6], %r8;\n"
    "done: ret;\n}\n";

#define RT_BULK_SCATTER_CAP (RT_BULK_INLINE + 16u * RT_BULK_COUNT + 7u)

/* The optional fast path only pays JIT and scratch allocation once. */
static bool rt_bulk_scatter_prepare(RtState *st) {
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (p->scatter_probed) return p->scatter_fn != NULL;
    p->scatter_probed = true;
    if (!p->alloc || !p->release || !st->cu.cuMemcpyHtoDAsync_v2) return false;
    CUfunction fn = NULL;
    void *host = NULL;
    if (st->cu.cuModuleLoadDataEx(&p->scatter_mod, RT_BULK_SCATTER_PTX, 0, NULL, NULL) != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fn, p->scatter_mod, "alien_bulk_scatter") != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&p->scatter_dev, RT_BULK_SCATTER_CAP) != CUDA_SUCCESS ||
        p->alloc(&host, RT_BULK_SCATTER_CAP, RT_PIN_PORTABLE) != CUDA_SUCCESS) return false;
    p->scatter_host = host;
    p->scatter_fn = fn;
    return true;
}

/* Transfer the contiguous payload and the private address table in one DMA. The shared frame
 * header is excluded, and padding before the table is cleared rather than reading past the frame. */
static CUresult rt_bulk_scatter(RtState *st, const RtBulkBatch *b, const uint8_t *buf) {
    RtBulkStage *p = &rt_bulk_stage;
    size_t payload = 8u + b->count * RT_BULK_DESC;
    size_t bytes = b->size - payload;
    size_t table = (bytes + 7u) & ~(size_t)7u;
    memcpy(p->scatter_host, buf + payload, bytes);
    memset(p->scatter_host + bytes, 0, table - bytes);
    unsigned int n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        uint8_t *d = p->scatter_host + table + 16u * n++;
        rt_bulk_put64(d, e->slot->dev_ptr);
        rt_bulk_put32(d + 8, (uint32_t)(e->off - payload));
        rt_bulk_put32(d + 12, (uint32_t)e->bytes);
    }
    if (!n) return CUDA_SUCCESS;
    CUdeviceptr tbl = p->scatter_dev + table;
    void *args[] = {&p->scatter_dev, &tbl};
    CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(p->scatter_dev, p->scatter_host, table + 16u * n, st->cu.stream);
    if (rc == CUDA_SUCCESS) {
        rc = st->cu.cuLaunchKernel(p->scatter_fn, n, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, args, NULL);
        if (rc == CUDA_SUCCESS) st->cuda_launches++;
    }
    CUresult sync = rt_cuda_sync(st);
    return sync == CUDA_SUCCESS ? rc : sync;
}

/* Only immediate invalid-value / unsupported errors can be retried after a clean join. */
static bool rt_bulk_cuda_rejected(CUresult rc) {
    return rc == 1 || rc == 801; /* CUDA_ERROR_INVALID_VALUE / CUDA_ERROR_NOT_SUPPORTED */
}

/* Newer drivers can submit all independent transfers as one batch. Empty entries need no DMA. */
static CUresult rt_bulk_cuda_batch(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload) {
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        CUdeviceptr host = (CUdeviceptr)(uintptr_t)(buf + e->off);
        srcs[n] = upload ? host : e->slot->dev_ptr;
        dsts[n] = upload ? e->slot->dev_ptr : host;
        sizes[n++] = e->bytes;
    }
    if (!n) return CUDA_SUCCESS;
    RtBulkCopyAttrs attr = {.order = 1}; /* CU_MEMCPY_SRC_ACCESS_ORDER_STREAM */
    size_t first = 0;
    CUresult r = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, st->cu.stream);
    CUresult synced = rt_cuda_sync(st);
    return synced == CUDA_SUCCESS ? r : synced;
}

/* Pageable HtoD can return after the driver stages the bytes, before device DMA finishes.
 * Join the legacy stream before handing tensors back to a different, non-blocking stream. */
static bool rt_bulk_join_pageable_upload(RtState *st) {
    if (st->cu.cuStreamSynchronize(NULL) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    st->cuda_syncs++;
    return true;
}

/* A pinned batch enqueues every copy and joins once, even after a failed enqueue. If an in-place
 * CUDA copy fails after writes may have started, poison the session instead of exposing a partial update. */
static const char *rt_bulk_copy(RtState *st, RtBulkBatch *b, uint8_t *buf, bool upload, bool pinned, bool into) {
    bool device_only = st->is_cuda;
    for (size_t i = 0; device_only && i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        device_only = !e->bytes || (e->slot->is_cuda && e->slot->dev_ptr);
    }
    if (device_only && upload && b->count > 1 && b->size <= RT_BULK_INLINE && rt_bulk_scatter_prepare(st)) {
        CUresult r = rt_bulk_scatter(st, b, buf);
        if (r == CUDA_SUCCESS) return NULL;
        if (st->poisoned || !rt_bulk_cuda_rejected(r)) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED bulk scatter failed";
        }
        rt_bulk_stage.scatter_fn = NULL;
    }
    if (device_only && pinned && b->count > 1 && st->cu.stream && rt_bulk_stage.copy_batch) {
        CUresult r = rt_bulk_cuda_batch(st, b, buf, upload);
        if (r == CUDA_SUCCESS) return NULL;
        if (st->poisoned || !rt_bulk_cuda_rejected(r)) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED bulk batch copy failed";
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    if (st->is_cuda && !pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return "ERR_SESSION_POISONED bulk pre-copy sync failed";
    CUresult rc = CUDA_SUCCESS;
    bool queued = false;
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        RtSlot *s = e->slot;
        uint8_t *p = buf + e->off;
        if (!e->bytes) continue;
        if (s->is_cuda) {
            if (upload) {
                rc = pinned ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, p, e->bytes, st->cu.stream)
                            : st->cu.cuMemcpyHtoD_v2(s->dev_ptr, p, e->bytes);
            } else {
                rc = pinned ? st->cu.cuMemcpyDtoHAsync_v2(p, s->dev_ptr, e->bytes, st->cu.stream)
                            : st->cu.cuMemcpyDtoH_v2(p, s->dev_ptr, e->bytes);
            }
            if (rc != CUDA_SUCCESS) break;
            queued = true;
        } else if (upload) {
            memcpy(s->host_ptr, p, e->bytes);
        } else if (s->is_mmap) {
            if (!rt_memcpy_sigbus_guarded(p, s->host_ptr, e->bytes)) return "ERR_IO bulk mmap read failed";
        } else {
            memcpy(p, s->host_ptr, e->bytes);
        }
    }
    if ((queued || rc != CUDA_SUCCESS) && ((pinned && rt_cuda_sync(st) != CUDA_SUCCESS) ||
                    (!pinned && upload && !rt_bulk_join_pageable_upload(st)))) {
        return "ERR_SESSION_POISONED bulk DMA sync failed";
    }
    if (rc == CUDA_SUCCESS) return NULL;
    if ((into && queued) || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk copy failed" : "ERR_CUDA bulk copy rejected";
}

typedef enum {RT_BULK_BLOB, RT_BULK_RING, RT_BULK_SHARED} RtBulkLane;

/* Claim the legacy blob and check file type and exact length before reading any bytes. */
static int rt_bulk_claim(RtState *st, size_t size) {
    int fd = openat(st->dir_fd, RT_BULK_INPUT, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return -1;
    (void)unlinkat(st->dir_fd, RT_BULK_INPUT, 0);
    struct stat sb;
    if (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size == (off_t)size) return fd;
    close(fd);
    return -1;
}

/* Locate private or shared input, and snapshot every byte that will be interpreted as metadata.
 * Read at most the descriptor table before allocating or pinning staging for legacy requests. */
static const char *rt_bulk_input(RtState *st, RtBulkLane lane, uint64_t ticket, bool into,
                                 RtBulkBatch *b, uint8_t **buf, bool *pinned) {
    uint8_t head[RT_BULK_TABLE];
    size_t nhead;
    int input = -1;
    if (lane == RT_BULK_BLOB) {
        input = rt_bulk_claim(st, b->size);
        if (input < 0) return "ERR_IO missing, truncated or invalid bulk upload blob";
        if (!rt_read_fd_exact(input, head, 8u)) {
            close(input);
            return "ERR_IO truncated bulk upload metadata";
        }
    } else {
        uint8_t *base = rt_bulk_arena_in.base;
        uint64_t *last = &rt_bulk_arena_in.last_ticket;
        if (lane == RT_BULK_RING) {
            if (!st->shm_active || b->size > RT_BULK_INLINE || b->size + RT_BULK_TICKET + 128u > st->shm_req_cap)
                return "ERR_INVALID_ARG bulk frame does not fit in the SHM request tail";
            base = (uint8_t *)st->shm_base + st->shm_req_off + st->shm_req_cap - b->size - RT_BULK_TICKET;
            last = &rt_bulk_ring_ticket;
        }
        if (!base) return "ERR_INVALID_ARG bulk arena is not reserved";
        if (ticket <= *last || rt_bulk_get64(base) != ticket) return "ERR_INVALID_ARG stale bulk upload ticket";
        *last = ticket;
        *buf = base + RT_BULK_TICKET;
        memcpy(head, *buf, 8u);
    }
    uint32_t count = rt_device_le32(head + 4);
    nhead = count <= RT_BULK_COUNT ? 8u + count * RT_BULK_DESC : 8u;
    if (nhead <= b->size && count <= RT_BULK_COUNT && rt_device_le32(head) == RT_BULK_MAGIC) {
        if (input < 0) memcpy(head + 8u, *buf + 8u, nhead - 8u);
        else if (!rt_read_fd_exact(input, head + 8u, nhead - 8u)) {
            close(input);
            return "ERR_IO truncated bulk upload metadata";
        }
    }
    const char *err = rt_bulk_parse(st, head, b->size, into, b);
    if (lane == RT_BULK_BLOB) {
        if (!err) {
            uint8_t *pin = rt_bulk_pin(st, b->size, true);
            *pinned = pin != NULL;
            *buf = pin ? pin : malloc(b->size);
            if (!*buf) err = "ERR_OOM bulk host buffer allocation failed";
            else {
                memcpy(*buf, head, nhead);
                if (!rt_read_fd_exact(input, *buf + nhead, b->size - nhead)) err = "ERR_IO truncated bulk upload";
            }
        }
        close(input);
    } else if (!err && lane == RT_BULK_SHARED) {
        *pinned = rt_bulk_arena_pin(st, b->size, true);
    }
    return err;
}

/* A CPU pack caches its source values, not just its pointer. Invalidate affected snapshots
 * without freeing caller-owned pack handles (including when the pack itself is overwritten). */
static void rt_bulk_invalidate(RtState *st, const RtBulkBatch *b) {
    ht_dense_invalidate(st);
    if (st->is_cuda || !atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) return;
    pthread_mutex_lock(&rt_wpack_mu);
    for (size_t i = 0; i < RT_WPACK_CAP; ++i) {
        RtWPackEnt *w = &rt_wpack_tab[i];
        if (w->state != 1 || w->st != st) continue;
        for (size_t j = 0; j < b->count; ++j) {
            const RtBulkEntry *e = &b->entries[j];
            if (w->src_h == e->handle || w->pack_h == e->handle || (w->aux_ptr && w->aux_ptr == e->slot->host_ptr)) {
                w->state = 2;
                atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
                break;
            }
        }
    }
    if (!atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
    pthread_mutex_unlock(&rt_wpack_mu);
}

/* Opt-in stage timing for the benchmark, kept off the hot path unless explicitly enabled. */
typedef struct {
    uint64_t prepare, slots, copy, publish, calls, pinned;
} RtBulkTiming;
static RtBulkTiming rt_bulk_timing[2];
static bool rt_bulk_profile;

static uint64_t rt_bulk_now(void) {
    struct timespec ts;
    if (!rt_bulk_profile || clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* Prepare all new slots before copying and unwind only slots this request actually allocated. */
static void rt_bulk_upload(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool into, RtBulkLane lane) {
    uint64_t size = 0, ticket = 0;
    if (ntoks != (lane == RT_BULK_BLOB ? 1 : 2) || !rt_parse_u64(toks[0], &size) ||
        size < 8u || size > RT_BULK_CAP || (ntoks == 2 && !rt_parse_u64(toks[1], &ticket))) {
        rt_bulk_error(fd, id, "ERR_PARSE invalid bulk upload size or ticket");
        return;
    }
    RtBulkBatch b = {.size = (size_t)size};
    uint8_t *buf = NULL;
    bool pinned = false;
    uint64_t start = rt_bulk_now();
    const char *err = rt_bulk_input(st, lane, ticket, into, &b, &buf, &pinned);
    uint64_t parsed = rt_bulk_now();
    size_t allocated = 0;
    if (!err && !into) {
        for (; allocated < b.count; ++allocated) {
            RtBulkEntry *e = &b.entries[allocated];
            char detail[128];
            int idx = rt_alloc_slot_ex(st, e->dt, e->numel, false, &e->handle, detail, sizeof(detail));
            if (idx < 0) { err = "ERR_OOM bulk tensor allocation failed"; break; }
            e->slot = &st->slots[idx];
        }
    }
    uint64_t slots = rt_bulk_now();
    if (!err) {
        if (into) rt_bulk_invalidate(st, &b);
        err = rt_bulk_copy(st, &b, buf, true, pinned, into);
    }
    uint64_t copied = rt_bulk_now();
    if (lane == RT_BULK_BLOB && !pinned) free(buf);
    if (err) {
        while (allocated) rt_free_slot_idx(st, rt_handle_slot(b.entries[--allocated].handle));
        rt_bulk_error(fd, id, err);
        return;
    }
    char reply[RT_BULK_COUNT * 21u + 65u];
    size_t len = (size_t)snprintf(reply, sizeof(reply), "OK %" PRIu64, id);
    for (size_t i = 0; i < b.count; ++i) {
        reply[len++] = ' ';
        len += rt_fmt_u64(reply + len, b.entries[i].handle);
    }
    reply[len++] = '\n';
    if (!send_all(fd, reply, len)) {
        while (allocated) rt_free_slot_idx(st, rt_handle_slot(b.entries[--allocated].handle));
    }
    if (rt_bulk_profile) {
        RtBulkTiming *t = &rt_bulk_timing[0];
        t->calls++;
        t->pinned += pinned;
        t->prepare += parsed - start;
        t->slots += slots - parsed;
        t->copy += copied - slots;
        t->publish += rt_bulk_now() - copied;
    }
}

/* Assemble the reply descriptor table from live slots before staging any output bytes. */
static const char *rt_bulk_describe(RtState *st, char **toks, int ntoks, RtBulkBatch *b) {
    if (ntoks <= 0 || (unsigned)ntoks > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    b->count = (size_t)ntoks;
    b->size = 8u + b->count * RT_BULK_DESC;
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        if (!rt_parse_u64(toks[i], &e->handle)) return "ERR_PARSE invalid bulk handle";
        RtSlot *s = e->slot = rt_lookup_handle(st, e->handle);
        if (!s) return "ERR_STALE_HANDLE stale bulk download handle";
        e->dt = s->dtype;
        e->numel = s->numel;
        e->bytes = s->nbytes;
        if (!rt_bulk_extent(&b->size, e->bytes, &e->off, RT_BULK_CAP)) return "ERR_TOO_LARGE bulk download exceeds cap";
    }
    return NULL;
}

/* Emit portable LE metadata and clear only padding, not bytes that DMA overwrites. */
static void rt_bulk_metadata(const RtBulkBatch *b, uint8_t *buf) {
    rt_bulk_put32(buf, RT_BULK_MAGIC);
    rt_bulk_put32(buf + 4, (uint32_t)b->count);
    size_t end = 8u + b->count * RT_BULK_DESC;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        uint8_t *d = buf + 8u + i * RT_BULK_DESC;
        rt_bulk_put32(d, (uint32_t)e->dt);
        rt_bulk_put32(d + 4, 0);
        rt_bulk_put64(d + 8, (uint64_t)e->numel);
        rt_bulk_put32(d + 16, (uint32_t)e->off);
        rt_bulk_put32(d + 20, (uint32_t)e->bytes);
        rt_bulk_put64(d + 24, e->handle);
        memset(buf + end, 0, e->off - end);
        end = e->off + e->bytes;
    }
}

/* Never publish a partially written output. The single response file is bounded and reaped on shutdown. */
static bool rt_bulk_write_blob(RtState *st, const uint8_t *buf, size_t size) {
    (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
    int fd = openat(st->dir_fd, RT_BULK_OUTPUT, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return false;
    bool ok = rt_write_file_all(fd, buf, size);
    if (close(fd) != 0) ok = false;
    if (!ok) (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
    return ok;
}

/* DMA into the arena, or publish a legacy blob only after all output copies have completed. */
static void rt_bulk_download(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool shared) {
    uint64_t start = rt_bulk_now();
    RtBulkBatch b;
    const char *err = rt_bulk_describe(st, toks, ntoks, &b);
    if (err) {
        rt_bulk_error(fd, id, err);
        return;
    }
    if (shared && !rt_bulk_arena_out.base) {
        rt_bulk_error(fd, id, "ERR_INVALID_ARG bulk arena is not reserved");
        return;
    }
    uint8_t *pin = shared ? NULL : rt_bulk_pin(st, b.size, false);
    bool pinned = shared ? rt_bulk_arena_pin(st, b.size, false) : pin != NULL;
    uint8_t *buf = shared ? rt_bulk_arena_out.base + RT_BULK_TICKET : (pin ? pin : malloc(b.size));
    if (!buf) {
        rt_bulk_error(fd, id, "ERR_OOM bulk host buffer allocation failed");
        return;
    }
    rt_bulk_metadata(&b, buf);
    uint64_t parsed = rt_bulk_now();
    err = rt_bulk_copy(st, &b, buf, false, pinned, false);
    uint64_t copied = rt_bulk_now();
    if (!err && !shared && !rt_bulk_write_blob(st, buf, b.size)) err = "ERR_IO writing bulk download blob failed";
    if (!shared && !pin) free(buf);
    if (err) rt_bulk_error(fd, id, err);
    else send_ok_u64(fd, id, b.size);
    if (rt_bulk_profile && !err) {
        RtBulkTiming *t = &rt_bulk_timing[1];
        t->calls++;
        t->pinned += pinned;
        t->prepare += parsed - start;
        t->copy += copied - parsed;
        t->publish += rt_bulk_now() - copied;
    }
}

/* Reset, enable or retrieve cumulative stage nanoseconds (up then down) for a warmed workload. */
static void rt_bulk_profile_rpc(int fd, uint64_t id, char **toks, int ntoks) {
    if (ntoks == 1 && strcmp(toks[0], "reset") == 0) {
        memset(rt_bulk_timing, 0, sizeof(rt_bulk_timing));
        rt_bulk_profile = true;
        send_ok(fd, id, NULL);
    } else if (ntoks == 0) {
        rt_bulk_profile = false;
        char reply[512];
        size_t off = 0;
        for (unsigned i = 0; i < 2u; ++i) {
            const RtBulkTiming *t = &rt_bulk_timing[i];
            off += (size_t)snprintf(reply + off, sizeof(reply) - off,
                "%s%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64,
                i ? " / " : "", t->calls, t->pinned, t->prepare, t->slots, t->copy, t->publish);
        }
        send_ok(fd, id, reply);
    } else rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_PROFILE [reset]");
}

/* Slow-path verb dispatch: don't add parsing or allocation to unrelated V1 requests. */
static bool rt_bulk_dispatch(RtState *st, int fd, uint64_t id, const char *verb, char *rest) {
    bool download = strcmp(verb, "DOWNLOAD_MULTI") == 0;
    bool dl_shared = strcmp(verb, "DOWNLOAD_MULTI_ARENA") == 0;
    bool reserve = strcmp(verb, "UPLOAD_MULTI_RESERVE") == 0;
    bool profile = strcmp(verb, "UPLOAD_MULTI_PROFILE") == 0;
    bool into = strcmp(verb, "UPLOAD_MULTI_INTO") == 0;
    RtBulkLane lane = RT_BULK_BLOB;
    if (strcmp(verb, "UPLOAD_MULTI_RING") == 0 || strcmp(verb, "UPLOAD_MULTI_INTO_RING") == 0) {
        into = strcmp(verb, "UPLOAD_MULTI_INTO_RING") == 0;
        lane = RT_BULK_RING;
    } else if (strcmp(verb, "UPLOAD_MULTI_ARENA") == 0 || strcmp(verb, "UPLOAD_MULTI_INTO_ARENA") == 0) {
        into = strcmp(verb, "UPLOAD_MULTI_INTO_ARENA") == 0;
        lane = RT_BULK_SHARED;
    } else if (!download && !dl_shared && !reserve && !profile && !into && strcmp(verb, "UPLOAD_MULTI") != 0) return false;
    if (st->is_inproc || st->is_metal) {
        send_err(fd, id, 0, "ERR_UNSUPPORTED", "bulk RPC requires a CPU or CUDA daemon");
    } else if (st->cu.is_capturing) {
        send_err(fd, id, 0, "ERR_CAPTURE", "bulk I/O is not allowed during CUDA Graph capture");
    } else {
        char *toks[RT_BULK_COUNT];
        int ntoks = split_ws(rest, toks, RT_BULK_COUNT);
        if (profile) rt_bulk_profile_rpc(fd, id, toks, ntoks);
        else if (reserve) {
            if (ntoks != 1 || (strcmp(toks[0], "in") != 0 && strcmp(toks[0], "out") != 0))
                rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_RESERVE in|out");
            else if (!rt_bulk_arena_open(st, strcmp(toks[0], "in") == 0))
                rt_bulk_error(fd, id, "ERR_UNSUPPORTED bulk arena unavailable");
            else send_ok(fd, id, NULL);
        } else if (download || dl_shared) rt_bulk_download(st, fd, id, toks, ntoks, dl_shared);
        else rt_bulk_upload(st, fd, id, toks, ntoks, into, lane);
    }
    return true;
}

#endif /* ALIEN_ML_RT_BULK_IO_H */
