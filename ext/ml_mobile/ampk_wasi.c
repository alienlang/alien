/* AMPK shipped WASI preview1 glue (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.6, 7.9 and 7.11).
 * Freestanding: declares raw wasi_snapshot_preview1 imports directly (zero external wasi-libc),
 * drives the two-stage ampk_wasm_open_* protocol via fd_filestat_get + fd_pread, and implements
 * the validated raw RGB8 image-ingress reader (16-byte header + bounded fd_pread payload read).
 * Cold (-Os). */
#include "ampk_rt_internal.h"

#if defined(__wasm__) && defined(AMPK_WASI)

typedef struct {
    uint32_t buf;
    uint32_t buf_len;
} wasi_iovec;

__attribute__((import_module("wasi_snapshot_preview1"), import_name("fd_filestat_get")))
extern uint32_t wasi_fd_filestat_get(int32_t fd, uint8_t *stat_buf);

__attribute__((import_module("wasi_snapshot_preview1"), import_name("fd_pread")))
extern uint32_t wasi_fd_pread(int32_t fd, const wasi_iovec *iovs, uint32_t iovs_len,
                              uint64_t offset, uint32_t *nread);

/* Query regular-file byte length from WASI preview1 filestat (filetype at 16, size at 32). */
static int wasi_stat_size(int32_t fd, uint64_t *out_size) {
    uint8_t st[64];
    AMPK_MEMSET(st, 0, sizeof(st));
    if (wasi_fd_filestat_get(fd, st) != 0u) return 0;
    /* WASI filetype at byte 16: 4 == regular_file. */
    if (st[16] != 4u) return 0;
    *out_size = ampk_le64(st + 32u);
    return 1;
}

/* Read exact length `n` from fd at absolute `offset` via bounded fd_pread loop. */
static int wasi_pread_exact(int32_t fd, uint64_t offset, uint8_t *dst, uint32_t n) {
    uint32_t done = 0u;
    while (done < n) {
        wasi_iovec iov = {(uint32_t)(uintptr_t)(dst + done), n - done};
        uint32_t got = 0u;
        if (wasi_fd_pread(fd, &iov, 1u, offset + (uint64_t)done, &got) != 0u ||
            got == 0u || got > n - done) {
            return 0;
        }
        done += got;
    }
    return 1;
}

/* Open a package on a WASI file descriptor using two-stage ampk_wasm_open_* + provisional/final filestat. */
int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (out) *out = NULL;
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    if (fd < 0 || !out) return ampk_set_err(e, AMPK_ERR_ARG, "invalid WASI fd or output");
    uint64_t fsize = 0u;
    if (!wasi_stat_size(fd, &fsize) || fsize < AMPK_PREFIX_BYTES) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid WASI package file");
    }
    uint8_t *stage = ampk_wasm_stage();
    if (!wasi_pread_exact(fd, 0u, stage, AMPK_PREFIX_BYTES)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "short WASI prefix read");
    }
    static ampk_wasm_reads reads;
    uint32_t gen = 0u;
    int rc = ampk_wasm_open_begin(stage, AMPK_PREFIX_BYTES, fsize, o, &reads, &gen, e);
    if (rc != AMPK_OK) return rc;

    /* Fulfill all structural requests first, then remaining requests (Section 7.9). */
    for (int pass = 0; pass < 2; pass++) {
        for (uint32_t i = 0u; i < reads.count; i++) {
            int is_struct = (reads.reqs[i].stage == AMPK_WASM_STAGE_STRUCT);
            if ((pass == 0 && !is_struct) || (pass == 1 && is_struct)) continue;
            uint64_t pos = 0u;
            while (pos < reads.reqs[i].length) {
                uint64_t rem = reads.reqs[i].length - pos;
                uint32_t chunk = (rem > AMPK_WASM_STAGE_BYTES) ? AMPK_WASM_STAGE_BYTES : (uint32_t)rem;
                if (!wasi_pread_exact(fd, reads.reqs[i].offset + pos, stage, chunk)) {
                    ampk_wasm_open_abort(gen);
                    return ampk_set_err(e, AMPK_ERR_FORMAT, "short WASI fd_pread");
                }
                rc = ampk_wasm_open_write(gen, reads.reqs[i].id, (uint32_t)pos, chunk, e);
                if (rc != AMPK_OK) {
                    ampk_wasm_open_abort(gen);
                    return rc;
                }
                pos += chunk;
            }
        }
    }
    uint64_t final_size = 0u;
    if (!wasi_stat_size(fd, &final_size)) {
        ampk_wasm_open_abort(gen);
        return ampk_set_err(e, AMPK_ERR_FORMAT, "final WASI filestat failed");
    }
    return ampk_wasm_open_finish(gen, final_size, out, e);
}

/* Section 7.6 validated WASI raw RGB8 image-ingress reader:
 * 16-byte header at offset 0: 8-byte magic "AMPKRGB8", LE u32 width, LE u32 height.
 * Verifies model identity, magic, 1 <= w, h <= max_input, checked 64-bit 3*w*h == file_size - 16 <= cap
 * BEFORE touching any byte of the ingress buffer, reads payload from offset 16 in a strictly bounded
 * fd_pread loop, and invalidates + zeroes partial payload bytes on early EOF or I/O error. */
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e) {
    if (fd < 0 || !m || !out_w || !out_h) return ampk_set_err(e, AMPK_ERR_ARG, "invalid WASI image args");
    *out_w = 0;
    *out_h = 0;
    if (!ampk_wasm_is_open_model(m)) {
        return ampk_set_err(e, AMPK_ERR_ARG, "model is not the open WebAssembly model");
    }
    m->wasm_ingress_valid = 0u;
    uint32_t cap = 0u;
    uint8_t *ing = ampk_wasm_image_ingress(&cap);
    if (!ing || cap == 0u || m->wasm_ingress_ptr != ing) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model has no WebAssembly image ingress buffer");
    }
    uint64_t fsize = 0u;
    if (!wasi_stat_size(fd, &fsize) || fsize < 16u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid RGB8 image file");
    }
    uint8_t hdr[16];
    if (!wasi_pread_exact(fd, 0u, hdr, 16u)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "short RGB8 header read");
    }
    static const uint8_t k_magic[8] = {'A', 'M', 'P', 'K', 'R', 'G', 'B', '8'};
    for (int i = 0; i < 8; i++) {
        if (hdr[i] != k_magic[i]) return ampk_set_err(e, AMPK_ERR_FORMAT, "bad RGB8 magic");
    }
    uint32_t w = ampk_le32(hdr + 8u);
    uint32_t h = ampk_le32(hdr + 12u);
    uint32_t max_in = (m->wasm_max_input > 0u) ? m->wasm_max_input : 2048u;
    if (w < 1u || h < 1u || w > max_in || h > max_in) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "RGB8 dimensions out of max_input bounds");
    }
    uint64_t payload = 3ull * (uint64_t)w * (uint64_t)h;
    if (payload != fsize - 16u || payload > (uint64_t)cap) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "RGB8 payload size mismatch or exceeds ingress capacity");
    }
    if (!wasi_pread_exact(fd, 16u, ing, (uint32_t)payload)) {
        AMPK_MEMSET(ing, 0, (size_t)payload);
        return ampk_set_err(e, AMPK_ERR_FORMAT, "truncated RGB8 payload read");
    }
    m->wasm_ingress_valid = 1u;
    *out_w = (int32_t)w;
    *out_h = (int32_t)h;
    return AMPK_OK;
}

#else
/* Non-WASI targets compile this unit to nothing. */
typedef int ampk_wasi_absent;
#endif
