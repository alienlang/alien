/* AMPK WASI preview1 adapter (Sections 7.6, 7.9, 7.11). Cold (-Oz). It presents a descriptor as an ampk_reader. */
#include "ampk_rt_internal.h"
#if defined(__wasm__) && defined(AMPK_WASI)
#define WASI(n) __attribute__((import_module("wasi_snapshot_preview1"), import_name(n))) extern
WASI("fd_filestat_get") uint32_t wasi_fd_filestat_get(int32_t fd, uint8_t *record);
WASI("fd_pread") uint32_t wasi_fd_pread(int32_t fd, const size_t *iov, uint32_t count, uint64_t off, size_t *got);
static int wasi_size(void *fd, uint64_t *out) {
    uint8_t record[64] = {0};
    return ampk_wasm_s_stat(wasi_fd_filestat_get(*(int32_t *)fd, record), record, sizeof(record), out);
}
static int wasi_read(void *fd, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return (int)wasi_fd_pread(*(int32_t *)fd, (size_t[2]){(size_t)dst, n}, 1u, off, got);
}
int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return ampk_wasm_run(&(ampk_wasm_io){.kind = 2, .buf = (size_t)ampk_wasm_stage()},
        fd < 0 ? NULL : &(ampk_reader){wasi_read, NULL, wasi_size, &fd}, o, out, e, ampk_wasm_s_step);
}
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e) {
    _Alignas(4) uint8_t header[16];
    ampk_wasm_io io = {.buf = (size_t)header, .model = (size_t)m, .out_w = (size_t)out_w,
                       .out_h = (size_t)out_h};
    return ampk_wasm_run(&io, fd < 0 ? NULL : &(ampk_reader){wasi_read, NULL, wasi_size, &fd}, NULL, NULL, e, ampk_wasm_s_image_step);
}
#endif
