/* examples/alien_os/desktop_hw/desktop_hw_vmm_virtio.c -- VirtIO-GPU, VirtIO-Input & FloorPort MMIO handlers */
#include "desktop_hw_vmm_internal.h"

#include <fcntl.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int write_ppm_p6(const char *path, const uint8_t *rgb) {
    char hdr[64];
    int hlen = snprintf(hdr, sizeof hdr, "P6\n%u %u\n255\n", DHW_SCREEN_W, DHW_SCREEN_H);
    if (hlen <= 0 || (size_t)hlen >= sizeof hdr) return -1;
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    size_t pay = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    int rc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
    if (rc == 0) rc = write_all_fd(fd, rgb, pay);
    close(fd);
    return rc;
}

static void capture_rgba_to_rgb(const uint8_t *rgba, uint8_t *rgb) {
    const size_t npix = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    for (size_t i = 0; i < npix; ++i) {
        rgb[i * 3u] = rgba[i * 4u];
        rgb[i * 3u + 1u] = rgba[i * 4u + 1u];
        rgb[i * 3u + 2u] = rgba[i * 4u + 2u];
    }
}

static uint64_t vmm_fnv52(const uint8_t *px, size_t n) {
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < n; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

int handle_gpu_mmio(GpuState *gpu, uint8_t *ram, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms, uint64_t t0_ns) {
    if (is_write) {
        if (off == DHW_GPU_REG_FB_GPA) {
            uint64_t gpa = (uint64_t)(*val);
            if (gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            gpu->fb_gpa = gpa;
            return 0;
        }
        if (off == DHW_GPU_REG_FLUSH_TAG) {
            if (gpu->fb_gpa == 0 || gpu->fb_gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            const uint8_t *rgba = ram + gpu->fb_gpa;
            capture_rgba_to_rgb(rgba, gpu->scanout_rgb);
            gpu->last_strip_fnv = vmm_fnv52(rgba, (size_t)DHW_STRIP_BYTES);
            gpu->last_full_fnv = vmm_fnv52(rgba, (size_t)DHW_FB_BYTES);
            gpu->have_scanout = 1;
            gpu->last_tag = *val;
            ++gpu->flushes;
            printf("VMM_SCANOUT_DIGEST flush=%u tag=%u vmm_sdig=%" PRIu64 " vmm_fdig=%" PRIu64 "\n",
                   gpu->flushes, *val, gpu->last_strip_fnv, gpu->last_full_fnv);
            fflush(stdout);
            if (*vmm_clock_ms < 10u) *vmm_clock_ms = 10u;
            if (*val == DHW_TAG_LOCKED_C && gpu->lock_rgb) {
                memcpy(gpu->lock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_lock = 1;
            } else if (*val == DHW_TAG_UNLOCKED_D && gpu->unlock_rgb) {
                memcpy(gpu->unlock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_unlock = 1;
            }
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_GPU_REG_MAGIC:       *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_GPU_REG_VERSION:     *val = 2u; return 0;
    case DHW_GPU_REG_DEVICE_ID:   *val = DHW_VIRTIO_DEV_GPU; return 0;
    case DHW_GPU_REG_SCREEN_W:    *val = DHW_SCREEN_W; return 0;
    case DHW_GPU_REG_SCREEN_H:    *val = DHW_SCREEN_H; return 0;
    case DHW_GPU_REG_FB_GPA:      *val = (uint32_t)gpu->fb_gpa; return 0;
    case DHW_GPU_REG_FLUSH_COUNT: *val = gpu->flushes; return 0;
    case DHW_GPU_REG_CLOCK_MS:    *val = *vmm_clock_ms; return 0;
    case DHW_GPU_REG_WALL_MS:     *val = (uint32_t)((now_ns() - t0_ns) / 1000000ull); return 0;
    default:                      *val = 0u; return 0;
    }
}

int handle_inp_mmio(const VmmOpts *o, int *ev_idx, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms) {
    if (is_write) {
        if (off == DHW_INP_REG_POP) {
            if (*ev_idx < o->ev_count) {
                if (o->events[*ev_idx].time_ms > *vmm_clock_ms) {
                    *vmm_clock_ms = o->events[*ev_idx].time_ms;
                }
                ++(*ev_idx);
            }
            return 0;
        }
        return -1;
    }
    int ready = (*ev_idx < o->ev_count);
    switch (off) {
    case DHW_INP_REG_MAGIC:      *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_INP_REG_VERSION:    *val = 2u; return 0;
    case DHW_INP_REG_DEVICE_ID:  *val = DHW_VIRTIO_DEV_INPUT; return 0;
    case DHW_INP_REG_STATUS:     *val = ready ? DHW_INP_ST_READY : DHW_INP_ST_EOF; return 0;
    case DHW_INP_REG_EV_TYPE:    *val = ready ? o->events[*ev_idx].type : 0u; return 0;
    case DHW_INP_REG_EV_CODE:    *val = ready ? o->events[*ev_idx].code : 0u; return 0;
    case DHW_INP_REG_EV_VAL:     *val = ready ? o->events[*ev_idx].val : 0u; return 0;
    case DHW_INP_REG_EV_TIME_MS: *val = ready ? o->events[*ev_idx].time_ms : 0u; return 0;
    default:                     *val = 0u; return 0;
    }
}

int handle_ks_mmio(KsState *ks, uint64_t off, int is_write, uint32_t *val) {
    if (is_write) {
        if (off == DHW_KS_REG_SEAL_WCTR) {
            if (*val <= ks->cur_wctr) {
                ks->last_status = DHW_KS_ERR_ROLLBACK;
                ++ks->rollback_cnt;
                return 0;
            }
            if (save_floor_file(ks->floor_path, *val) != 0) return -1;
            ks->cur_wctr = *val;
            ks->last_status = DHW_KS_OK;
            return 0;
        }
        if (off == DHW_KS_REG_LOCK_ACK) {
            ks->lock_ack_gen = *val;
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_KS_REG_MAGIC:        *val = DHW_KS_MAGIC; return 0;
    case DHW_KS_REG_WCTR_CUR:     *val = ks->cur_wctr; return 0;
    case DHW_KS_REG_STATUS:       *val = ks->last_status; return 0;
    case DHW_KS_REG_LOCK_ACK:     *val = ks->lock_ack_gen; return 0;
    case DHW_KS_REG_ROLLBACK_CNT: *val = ks->rollback_cnt; return 0;
    default:                      *val = 0u; return 0;
    }
}
