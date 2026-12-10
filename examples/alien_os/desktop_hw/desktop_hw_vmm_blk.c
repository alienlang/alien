/* examples/alien_os/desktop_hw/desktop_hw_vmm_blk.c -- VirtIO-Blk MMIO device with dirfd-pinned atomic fsync */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

/* Reject empty paths and any ".." path traversal component before touching the host filesystem. */
static int blk_path_safe(const char *path) {
    if (!path || !path[0]) return 0;
    const char *p = path;
    while (*p) {
        if (p[0] == '.' && p[1] == '.' && (p[2] == '\0' || p[2] == '/')) {
            if (p == path || p[-1] == '/') return 0;
        }
        ++p;
    }
    return 1;
}

/* Split path into (dir, base), rejecting empty/"."/".." basenames or oversized components. */
static int blk_split_path(const char *path, char *dir_out, size_t dir_cap,
                          char *base_out, size_t base_cap) {
    if (!blk_path_safe(path)) return -1;
    const char *slash = strrchr(path, '/');
    const char *base = NULL;
    if (!slash) {
        if (dir_cap < 2u) return -1;
        dir_out[0] = '.';
        dir_out[1] = '\0';
        base = path;
    } else if (slash == path) {
        if (dir_cap < 2u) return -1;
        dir_out[0] = '/';
        dir_out[1] = '\0';
        base = path + 1;
    } else {
        size_t dlen = (size_t)(slash - path);
        if (dlen == 0u || dlen >= dir_cap) return -1;
        memcpy(dir_out, path, dlen);
        dir_out[dlen] = '\0';
        base = slash + 1;
    }
    size_t blen = strlen(base);
    if (blen == 0u || blen >= base_cap || blen > 200u) return -1;
    if ((blen == 1u && base[0] == '.') || (blen == 2u && base[0] == '.' && base[1] == '.')) return -1;
    if (strchr(base, '/') != NULL) return -1;
    memcpy(base_out, base, blen + 1u);
    return 0;
}

/* Atomically persist disk_buf strictly through the pinned no-symlink parent dirfd. */
static int blk_atomic_flush(const BlkState *blk, size_t disk_bytes) {
    static unsigned tmp_seq = 0;
    if (blk->dirfd < 0 || !blk->base_name[0]) return -1;
    char tmp_name[320];
    int pn = snprintf(tmp_name, sizeof tmp_name, "%s.tmp.%ld.%u",
                      blk->base_name, (long)getpid(), tmp_seq++);
    if (pn <= 0 || (size_t)pn >= sizeof tmp_name) return -1;
    int fd = openat(blk->dirfd, tmp_name,
                    O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int wrc = write_all_fd(fd, blk->disk_buf, disk_bytes);
    int frc = (wrc == 0) ? fsync(fd) : -1;
    int crc = close(fd);
    if (wrc != 0 || frc != 0 || crc != 0) {
        (void)unlinkat(blk->dirfd, tmp_name, 0);
        return -1;
    }
    if (renameat(blk->dirfd, tmp_name, blk->dirfd, blk->base_name) != 0) {
        (void)unlinkat(blk->dirfd, tmp_name, 0);
        return -1;
    }
    return fsync(blk->dirfd);
}

int blk_init(BlkState *blk, const char *image_path) {
    memset(blk, 0, sizeof *blk);
    blk->dirfd = -1;
    if (!image_path || !image_path[0]) {
        blk->capacity = 0u;
        return 0;
    }
    char dir_buf[PATH_MAX];
    char base_buf[sizeof blk->base_name];
    if (blk_split_path(image_path, dir_buf, sizeof dir_buf, base_buf, sizeof base_buf) != 0) {
        fprintf(stderr, "desktop_hw_vmm: unsafe --blk-image path (traversal/basename rejected): %s\n",
                image_path);
        return -1;
    }

    int dirfd = open(dir_buf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dirfd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open --blk-image parent dir %s: %s\n",
                dir_buf, strerror(errno));
        return -1;
    }

    size_t disk_bytes = (size_t)DHW_BLK_MAX_SECTORS * (size_t)DHW_BLK_SECTOR_SIZE;
    blk->disk_buf = (uint8_t *)calloc(1u, disk_bytes);
    if (!blk->disk_buf) {
        close(dirfd);
        return -1;
    }

    int fd = openat(dirfd, base_buf, O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd >= 0) {
        struct stat st;
        if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) {
            fprintf(stderr, "desktop_hw_vmm: --blk-image must be a regular file: %s\n", image_path);
            close(fd);
            close(dirfd);
            free(blk->disk_buf);
            blk->disk_buf = NULL;
            return -1;
        }
        if (st.st_size < 0 || (size_t)st.st_size > disk_bytes ||
            ((size_t)st.st_size % DHW_BLK_SECTOR_SIZE) != 0u) {
            fprintf(stderr, "desktop_hw_vmm: --blk-image invalid size %lld: %s\n",
                    (long long)st.st_size, image_path);
            close(fd);
            close(dirfd);
            free(blk->disk_buf);
            blk->disk_buf = NULL;
            return -1;
        }
        if (st.st_size > 0 && read_all_fd(fd, blk->disk_buf, (size_t)st.st_size) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed reading --blk-image %s\n", image_path);
            close(fd);
            close(dirfd);
            free(blk->disk_buf);
            blk->disk_buf = NULL;
            return -1;
        }
        close(fd);
    } else if (errno != ENOENT) {
        fprintf(stderr, "desktop_hw_vmm: cannot open --blk-image %s: %s\n",
                image_path, strerror(errno));
        close(dirfd);
        free(blk->disk_buf);
        blk->disk_buf = NULL;
        return -1;
    }

    blk->image_path = image_path;
    blk->dirfd = dirfd;
    memcpy(blk->base_name, base_buf, sizeof blk->base_name);
    blk->capacity = DHW_BLK_MAX_SECTORS;
    blk->last_status = DHW_BLK_ST_OK;
    return 0;
}

void blk_cleanup(BlkState *blk) {
    if (blk->dirfd >= 0) {
        close(blk->dirfd);
        blk->dirfd = -1;
    }
    if (blk->disk_buf) {
        free(blk->disk_buf);
        blk->disk_buf = NULL;
    }
    blk->capacity = 0u;
}

int handle_blk_mmio(BlkState *blk, uint8_t *ram, uint64_t off, int is_write, uint32_t *val) {
    if (is_write) {
        switch (off) {
        case DHW_BLK_REG_SECTOR:
            blk->cur_sector = *val;
            return 0;
        case DHW_BLK_REG_BUF_GPA:
            blk->buf_gpa = *val;
            return 0;
        case DHW_BLK_REG_CMD: {
            if (!blk->disk_buf || blk->capacity == 0u) {
                blk->last_status = DHW_BLK_ST_NO_DEV;
                return 0;
            }
            if (*val == DHW_BLK_CMD_FLUSH) {
                size_t disk_bytes = (size_t)blk->capacity * (size_t)DHW_BLK_SECTOR_SIZE;
                if (blk_atomic_flush(blk, disk_bytes) != 0) {
                    blk->last_status = DHW_BLK_ST_IO;
                    return 0;
                }
                blk->dirty = 0;
                ++blk->flush_cnt;
                blk->last_status = DHW_BLK_ST_OK;
                return 0;
            }
            if (*val != DHW_BLK_CMD_READ && *val != DHW_BLK_CMD_WRITE) {
                blk->last_status = DHW_BLK_ST_BAD_CMD;
                return 0;
            }
            uint64_t gpa = (uint64_t)blk->buf_gpa;
            if (blk->cur_sector >= blk->capacity ||
                gpa < DHW_KERNEL_GPA ||
                gpa + DHW_BLK_SECTOR_SIZE > DHW_RAM_SIZE) {
                blk->last_status = DHW_BLK_ST_BOUNDS;
                return 0;
            }
            size_t disk_off = (size_t)blk->cur_sector * (size_t)DHW_BLK_SECTOR_SIZE;
            if (*val == DHW_BLK_CMD_READ) {
                memcpy(ram + gpa, blk->disk_buf + disk_off, DHW_BLK_SECTOR_SIZE);
                ++blk->read_cnt;
            } else {
                memcpy(blk->disk_buf + disk_off, ram + gpa, DHW_BLK_SECTOR_SIZE);
                blk->dirty = 1;
                ++blk->write_cnt;
            }
            blk->last_status = DHW_BLK_ST_OK;
            return 0;
        }
        default:
            return -1;
        }
    }

    switch (off) {
    case DHW_BLK_REG_MAGIC:     *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_BLK_REG_VERSION:   *val = 2u; return 0;
    case DHW_BLK_REG_DEVICE_ID: *val = DHW_VIRTIO_DEV_BLK; return 0;
    case DHW_BLK_REG_CAPACITY:  *val = blk->capacity; return 0;
    case DHW_BLK_REG_SECTOR:    *val = blk->cur_sector; return 0;
    case DHW_BLK_REG_BUF_GPA:   *val = blk->buf_gpa; return 0;
    case DHW_BLK_REG_STATUS:    *val = blk->last_status; return 0;
    case DHW_BLK_REG_READ_CNT:  *val = blk->read_cnt; return 0;
    case DHW_BLK_REG_WRITE_CNT: *val = blk->write_cnt; return 0;
    case DHW_BLK_REG_FLUSH_CNT: *val = blk->flush_cnt; return 0;
    default:                    *val = 0u; return 0;
    }
}
