/* Apple platform glue for AMPK (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.1, 7.3 step 4,
 * 7.4 and 7.11). Built at -Os without ARC (-fno-objc-arc) and linked into every Apple profile.
 * Detects an iOS binary running on an Apple Silicon Mac via the public NSProcessInfo.isiOSAppOnMac
 * property so admission uses macOS host statistics instead of os_proc_available_memory() == 0, and
 * exposes process phys_footprint / kernel peak counters for the Section 7.4 Apple charged-bound gate. */
#if defined(__APPLE__)
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#include <mach/mach.h>
#if defined(TARGET_OS_OSX) && TARGET_OS_OSX
#include <libproc.h>
#include <sys/resource.h>
#include <unistd.h>
#endif
#endif

#include <stdint.h>

/* Return 1 iff this process is an iOS binary running on an Apple Silicon Mac (iOS 14+), else 0. */
int ampk_apple_is_ios_on_mac(void) {
#if defined(__APPLE__) && defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && \
    !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    if (@available(iOS 14.0, *)) {
        @autoreleasepool {
            return [[NSProcessInfo processInfo] isiOSAppOnMac] ? 1 : 0;
        }
    }
#endif
    return 0;
}

/* Query current phys_footprint and kernel peak footprint with explicit validity flags so callers
 * never mistake a point sample or an absent kernel peak for a high-water measurement (Section 7.4).
 * Returns 1 if current phys_footprint was read cleanly, 0 otherwise. */
int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid) {
    uint64_t cur = 0u, peak = 0u;
    int cur_ok = 0, peak_ok = 0;
#if defined(__APPLE__)
    task_vm_info_data_t vm;
    mach_msg_type_number_t cnt = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &cnt) == KERN_SUCCESS) {
#if defined(TASK_VM_INFO_REV1_COUNT)
        if (cnt >= TASK_VM_INFO_REV1_COUNT) {
            cur = (uint64_t)vm.phys_footprint;
            cur_ok = 1;
        }
#else
        cur = (uint64_t)vm.phys_footprint;
        cur_ok = 1;
#endif
#if defined(TASK_VM_INFO_REV3_COUNT)
        if (cnt >= TASK_VM_INFO_REV3_COUNT && vm.ledger_phys_footprint_peak >= 0) {
            peak = (uint64_t)vm.ledger_phys_footprint_peak;
            peak_ok = 1;
        }
#endif
    }
#if defined(TARGET_OS_OSX) && TARGET_OS_OSX && defined(RUSAGE_INFO_V4)
    struct rusage_info_v4 ri;
    if (proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&ri) == 0) {
        cur = (uint64_t)ri.ri_phys_footprint;
        cur_ok = 1;
        uint64_t rp = (uint64_t)ri.ri_lifetime_max_phys_footprint;
        if (rp > peak) peak = rp;
        peak_ok = 1;
    }
#endif
    if (peak_ok && cur_ok && cur > peak) peak = cur;
#endif
    if (out_cur) *out_cur = cur;
    if (out_peak) *out_peak = peak_ok ? peak : 0u;
    if (out_peak_valid) *out_peak_valid = peak_ok;
    return cur_ok;
}
