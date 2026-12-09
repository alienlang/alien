#ifndef ALIEN_ML_RT_DW_STREAM_WIRE_H
#define ALIEN_ML_RT_DW_STREAM_WIRE_H

/* Sources and wire decoding for rt_dw_stream.c. */
_Static_assert(sizeof(rt_dw_shard_hdr_t) == RT_DW_HEADER_BYTES &&
               offsetof(rt_dw_shard_hdr_t, offsets) == 64, "ALDW v1 layout");

static uint64_t dw_le(const uint8_t *p, unsigned width) {
    if (width == 4) return rt_device_le32(p);
    return rt_device_le32(p) | ((uint64_t)rt_device_le32(p + 4) << 32);
}

static uint64_t dw_native(const uint8_t *p, unsigned width) {
    if (width == 4) { uint32_t x; memcpy(&x, p, 4); return x; }
    uint64_t x;
    memcpy(&x, p, 8);
    return x;
}

static void dw_store(uint8_t *p, unsigned width, uint64_t x) {
    if (width == 4) { uint32_t v = (uint32_t)x; memcpy(p, &v, 4); }
    else memcpy(p, &x, 8);
}

static bool dw_little_endian(void) {
    const uint32_t one = 1;
    return *(const unsigned char *)&one == 1;
}

static int dw_frame_size(const uint8_t *p, size_t cap, size_t *n) {
    if (dw_le(p, 4) != RT_DW_MAGIC || dw_le(p + 4, 4) != RT_DW_VERSION ||
        dw_le(p + 8, 4) != RT_DW_HEADER_BYTES) return RT_DW_FORMAT;
    uint64_t bytes = dw_le(p + 56, 8);
    if (bytes < RT_DW_HEADER_BYTES) return RT_DW_FORMAT;
    if (bytes > cap) return RT_DW_LIMIT;
    *n = (size_t)bytes;
    return RT_DW_OK;
}

typedef struct {
    int fd, kind;
    off_t pos, end;
    const uint8_t *memory;
    size_t at, len;
} DwSource;
enum { DW_FILE, DW_FD, DW_SOCKET, DW_MEM };

/* Poll a cancellation descriptor alongside the stream, including while
 * waiting for the last bytes of a partial frame. */
static int dw_read_exact(DwSource *s, int stop, uint8_t *p, size_t len, bool boundary) {
    size_t done = 0;
    while (done < len) {
        struct pollfd fds[] = {{stop, POLLIN, 0}, {s->fd, POLLIN, 0}};
        int r = poll(fds, s->kind == DW_FILE ? 1 : 2, s->kind == DW_FILE ? 0 : -1);
        if (r < 0 && errno == EINTR) continue;
        if (r < 0) return RT_DW_IO;
        if (fds[0].revents) return RT_DW_STOPPED;
        if (fds[1].revents & POLLNVAL) return RT_DW_IO;
        if (s->kind != DW_FILE && !fds[1].revents) continue;
        size_t want = len - done;
        if (want > (size_t)SSIZE_MAX) want = (size_t)SSIZE_MAX;
        ssize_t n;
        if (s->kind == DW_FILE) {
            off_t left = s->end - s->pos;
            if (!left) return boundary && !done ? RT_DW_EOF : RT_DW_FORMAT;
            if ((uintmax_t)left < want) want = (size_t)left;
            n = pread(s->fd, p + done, want, s->pos);
            if (n == 0) return RT_DW_FORMAT; /* File was shortened. */
        } else if (s->kind == DW_SOCKET) n = recv(s->fd, p + done, want, MSG_DONTWAIT);
        else n = read(s->fd, p + done, want);
        if (n < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
        if (n < 0) return RT_DW_IO;
        if (!n) return boundary && !done ? RT_DW_EOF : RT_DW_FORMAT;
        if (s->kind == DW_FILE) s->pos += n;
        done += (size_t)n;
    }
    return RT_DW_OK;
}

static int dw_read_batch(void *ctx, uint8_t *scratch, size_t cap, int stop,
                         const uint8_t **frame, size_t *len) {
    DwSource *s = ctx;
    if (s->kind == DW_MEM) {
        if (s->at == s->len) return RT_DW_EOF;
        size_t remaining = s->len - s->at;
        if (remaining < RT_DW_HEADER_BYTES) return RT_DW_FORMAT;
        const uint8_t *p = s->memory + s->at;
        int rc = dw_frame_size(p, cap, len);
        if (rc != RT_DW_OK) return rc;
        if (*len > remaining) return RT_DW_FORMAT;
        *frame = p;
        s->at += *len;
        return RT_DW_OK;
    }
    if (cap < RT_DW_HEADER_BYTES) return RT_DW_LIMIT;
    int rc = dw_read_exact(s, stop, scratch, RT_DW_HEADER_BYTES, true);
    if (rc != RT_DW_OK) return rc;
    rc = dw_frame_size(scratch, cap, len);
    if (rc != RT_DW_OK) return rc;
    rc = dw_read_exact(s, stop, scratch + RT_DW_HEADER_BYTES, *len - RT_DW_HEADER_BYTES, false);
    if (rc == RT_DW_OK) *frame = scratch;
    return rc;
}

static int dw_rewind(void *ctx) {
    DwSource *s = ctx;
    s->pos = 0;
    s->at = 0;
    return RT_DW_OK;
}

static void dw_source_close(void *ctx) {
    DwSource *s = ctx;
    if (s->fd >= 0) close(s->fd);
    free(s);
}

static rt_dw_source_t dw_source_open(DwSource spec) {
    DwSource *s = malloc(sizeof(*s));
    if (!s) {
        if (spec.fd >= 0) close(spec.fd);
        errno = ENOMEM;
        return (rt_dw_source_t){0};
    }
    *s = spec;
    return (rt_dw_source_t){dw_read_batch, (spec.kind == DW_FILE || spec.kind == DW_MEM) ? dw_rewind : NULL,
                            dw_source_close, s};
}

rt_dw_source_t rt_dw_source_file_open(const char *path) {
    if (!path) { errno = EINVAL; return (rt_dw_source_t){0}; }
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return (rt_dw_source_t){0};
    struct stat info;
    int rc = fstat(fd, &info);
    if (rc || !S_ISREG(info.st_mode) || info.st_size < 0) {
        int err = rc ? errno : EINVAL;
        close(fd);
        errno = err;
        return (rt_dw_source_t){0};
    }
    return dw_source_open((DwSource){.fd = fd, .kind = DW_FILE, .end = info.st_size});
}

rt_dw_source_t rt_dw_source_fd_open(int fd) {
    int copy = fcntl(fd, F_DUPFD_CLOEXEC, 0);
    if (copy < 0) return (rt_dw_source_t){0};
    int type;
    socklen_t size = sizeof(type);
    bool sock = getsockopt(copy, SOL_SOCKET, SO_TYPE, &type, &size) == 0;
    if (sock && type != SOCK_STREAM) {
        close(copy);
        errno = EINVAL;
        return (rt_dw_source_t){0};
    }
    if (!sock) {
        int fl = fcntl(copy, F_GETFL, 0);
        if (fl < 0 || ((fl & O_NONBLOCK) == 0 && fcntl(copy, F_SETFL, fl | O_NONBLOCK) < 0)) {
            int err = errno;
            close(copy);
            errno = err;
            return (rt_dw_source_t){0};
        }
    }
    return dw_source_open((DwSource){.fd = copy, .kind = sock ? DW_SOCKET : DW_FD});
}

rt_dw_source_t rt_dw_source_mem_open(const void *buf, size_t len) {
    if ((!buf && len) || len > (size_t)PTRDIFF_MAX) { errno = EINVAL; return (rt_dw_source_t){0}; }
    return dw_source_open((DwSource){.fd = -1, .kind = DW_MEM, .memory = buf, .len = len});
}

static bool dw_decode_bits(uint8_t *dst, size_t count, unsigned width, const uint8_t *p, size_t n) {
    if (!n || !p[0] || p[0] > 32 || count > (SIZE_MAX - 7) / p[0]) return false;
    unsigned bits = *p++;
    size_t used = count * bits;
    if (--n != (used + 7) / 8 || ((used % 8) && (p[n - 1] >> (used % 8)))) return false;
    uint64_t acc = 0, mask = (UINT64_C(1) << bits) - 1;
    unsigned have = 0;
    for (size_t i = 0; i < count; ++i) {
        while (have < bits) { acc |= (uint64_t)*p++ << have; have += 8; }
        dw_store(dst + i * width, width, acc & mask);
        acc >>= bits;
        have -= bits;
    }
    return true;
}

static bool dw_decode_column(uint8_t *dst, size_t count, unsigned width, unsigned tag,
                             bool is_float, const uint8_t *p, size_t n) {
    if (tag == RT_DW_RAW) {
        if (count > SIZE_MAX / width || n != count * width) return false;
        if (dw_little_endian()) memcpy(dst, p, n);
        else for (size_t i = 0; i < count; ++i) dw_store(dst + i * width, width, dw_le(p + i * width, width));
        return true;
    }
    if (tag == RT_DW_BITPACK) return !is_float && dw_decode_bits(dst, count, width, p, n);
    if (tag != RT_DW_RLE || n < 4 || (n - 4) % (4 + width)) return false;
    size_t runs = (n - 4) / (4 + width);
    if (dw_le(p, 4) != runs || runs > count) return false;
    p += 4;
    for (size_t i = 0; i < runs; ++i, p += 4 + width) {
        uint64_t run64 = dw_le(p, 4);
        if (!run64 || run64 > (uint64_t)count) return false;
        size_t run = (size_t)run64;
        uint64_t v = dw_le(p + 4, width);
        for (size_t j = 0; j < run; ++j, dst += width) dw_store(dst, width, v);
        count -= run;
    }
    return count == 0;
}

#endif
