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

int handle_gpu_mmio(GpuState *gpu, InteractiveState *is, uint8_t *ram, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms, uint64_t t0_ns) {
    if (is_write) {
        if (off == DHW_GPU_REG_FB_GPA) {
            uint64_t gpa = (uint64_t)(*val);
            if (gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            gpu->fb_gpa = gpa;
            return 0;
        }
        if (off == DHW_GPU_REG_LAST_EV_SEQ) {
            if (*val > 0x7FFFFFFFu) return -1;
            gpu->staged_ev_seq = *val;
            return 0;
        }
        if (off == DHW_GPU_REG_FLUSH_SAK_GEN) {
            gpu->flush_sak_gen = *val;
            if (is && is->enabled && is->sak_hook == DHW_SAK_HOOK_BEFORE_FLUSH) {
                is->sak_hook = DHW_SAK_HOOK_NONE;
                interactive_trigger_sak(is);
            }
            return 0;
        }
        if (off == DHW_GPU_REG_LOCK_GEN) {
            gpu->lock_gen = *val;
            return 0;
        }
        if (off == DHW_GPU_REG_FLUSH_TAG) {
            uint32_t fgen = gpu->flush_sak_gen;
            uint32_t lgen = gpu->lock_gen;
            uint32_t sseq = gpu->staged_ev_seq;
            /* Consume one-shot flush/lock gen & staged_ev_seq on EVERY flush attempt (accepted or dropped). */
            gpu->flush_sak_gen = 0xFFFFFFFFu;
            gpu->lock_gen = 0xFFFFFFFFu;
            gpu->staged_ev_seq = 0u;

            if (gpu->fb_gpa == 0 || gpu->fb_gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            if (is && is->enabled) {
                uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                if (*val != DHW_TAG_LOCKED_C) {
                    /* Unconditionally reject ALL ordinary non-lock flushes while lock_pending != 0 (Sol H1). */
                    if (is->lock_pending || fgen != cur_gen) {
                        ++gpu->dropped_flushes;
                        return 0;
                    }
                } else {
                    if (lgen != cur_gen) {
                        ++gpu->dropped_flushes;
                        return 0;
                    }
                    /* Fail closed if lock watchdog already expired before committing lock capture (Sol M4). */
                    if (is->lock_pending && now_ns() >= is->lock_deadline_ns) {
                        (void)interactive_check_watchdog(is);
                        return -1;
                    }
                }
            }
            const uint8_t *rgba = ram + gpu->fb_gpa;
            capture_rgba_to_rgb(rgba, gpu->scanout_rgb);
            gpu->last_strip_fnv = vmm_fnv52(rgba, (size_t)DHW_STRIP_BYTES);
            gpu->last_full_fnv = vmm_fnv52(rgba, (size_t)DHW_FB_BYTES);
            gpu->have_scanout = 1;
            gpu->last_tag = *val;
            /* NEVER attach ordinary staged_ev_seq to a DHW_TAG_LOCKED_C lock frame (Sol M5). */
            if (*val != DHW_TAG_LOCKED_C && sseq != 0u) {
                gpu->last_ev_seq = sseq;
            }
            ++gpu->flushes;
            if (is && is->enabled) {
                uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                gpu->scanout_sak_gen = cur_gen;
                if (*val == DHW_TAG_LOCKED_C && lgen == cur_gen) {
                    is->lock_completed_gen = cur_gen;
                    is->lock_pending = 0;
                }
            }
            if (!gpu->quiet_stdout) {
                printf("VMM_SCANOUT_DIGEST flush=%u tag=%u vmm_sdig=%" PRIu64 " vmm_fdig=%" PRIu64 "\n",
                       gpu->flushes, *val, gpu->last_strip_fnv, gpu->last_full_fnv);
                fflush(stdout);
            }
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
    case DHW_GPU_REG_LAST_EV_SEQ: *val = gpu->last_ev_seq; return 0;
    case DHW_GPU_REG_TIMER_TICK:
        if (is && is->enabled && is->timer_redraw_pending) {
            is->timer_redraw_pending = 0;
            *val = 1u;
        } else {
            *val = 0u;
        }
        return 0;
    default:                      *val = 0u; return 0;
    }
}

int handle_inp_mmio(const VmmOpts *o, InteractiveState *is, int *ev_idx, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms) {
    if (is && is->enabled) {
        if (is_write) {
            if (off == DHW_INP_REG_CLAIM) {
                if (is->fifo_len > 0u) {
                    is->claimed_ev = is->fifo[is->fifo_head];
                    is->fifo_head = (is->fifo_head + 1u) % DHW_INP_FIFO_CAP;
                    --is->fifo_len;
                    is->claimed_valid = 1;
                    if (is->claimed_ev.time_ms > *vmm_clock_ms) {
                        *vmm_clock_ms = is->claimed_ev.time_ms;
                    }
                    if (is->sak_hook == DHW_SAK_HOOK_AFTER_CLAIM) {
                        is->sak_hook = DHW_SAK_HOOK_NONE;
                        interactive_trigger_sak(is);
                    }
                } else {
                    is->claimed_valid = 0;
                    memset(&is->claimed_ev, 0, sizeof is->claimed_ev);
                }
                return 0;
            }
            if (off == DHW_INP_REG_ROUTE_COMMIT) {
                if (is->sak_hook == DHW_SAK_HOOK_BEFORE_ROUTE_COMMIT) {
                    is->sak_hook = DHW_SAK_HOOK_NONE;
                    interactive_trigger_sak(is);
                }
                uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                /* Unconditionally reject ROUTE_COMMIT while lock_pending != 0 (Sol H1). */
                if (!is->lock_pending && *val == cur_gen) {
                    ++is->route_commit_ok;
                } else {
                    ++is->route_commit_drop;
                }
                return 0;
            }
            if (off == DHW_INP_REG_POP) return 0; /* Deprecated in interactive atomic-claim mode */
            return -1;
        }
        switch (off) {
        case DHW_INP_REG_MAGIC:      *val = DHW_VIRTIO_MAGIC; return 0;
        case DHW_INP_REG_VERSION:    *val = 2u; return 0;
        case DHW_INP_REG_DEVICE_ID:  *val = DHW_VIRTIO_DEV_INPUT; return 0;
        case DHW_INP_REG_STATUS:
            *val = (is->fifo_len > 0u ? DHW_INP_ST_READY : 0u) |
                   (is->claimed_valid ? DHW_INP_ST_CLAIMED : 0u);
            return 0;
        case DHW_INP_REG_SAK_LATCH:
            *val = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
            return 0;
        case DHW_INP_REG_EV_TYPE:    *val = is->claimed_valid ? is->claimed_ev.type : 0u; return 0;
        case DHW_INP_REG_EV_CODE:    *val = is->claimed_valid ? is->claimed_ev.code : 0u; return 0;
        case DHW_INP_REG_EV_VAL:     *val = is->claimed_valid ? is->claimed_ev.val : 0u; return 0;
        case DHW_INP_REG_EV_TIME_MS: *val = is->claimed_valid ? is->claimed_ev.time_ms : 0u; return 0;
        case DHW_INP_REG_EV_SEQ:     *val = is->claimed_valid ? is->claimed_ev.ev_seq : 0u; return 0;
        case DHW_INP_REG_EV_SAK_GEN:
            *val = is->claimed_valid ? is->claimed_ev.ev_sak_gen : 0u;
            if (is->claimed_valid && is->sak_hook == DHW_SAK_HOOK_AFTER_FIELDS) {
                is->sak_hook = DHW_SAK_HOOK_NONE;
                interactive_trigger_sak(is);
            }
            return 0;
        default: *val = 0u; return 0;
        }
    }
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
