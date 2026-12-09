/* Apple platform glue for AMPK (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.1, 7.3 step 4,
 * 7.4, 7.11 and 11.3). Built at -Os without ARC (-fno-objc-arc) and linked into every Apple profile.
 * Detects an iOS binary running on an Apple Silicon Mac via NSProcessInfo.isiOSAppOnMac, exposes
 * process phys_footprint / interval-peak counters, and exposes Apple task paging/compressor deltas. */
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
 * never mistake a point sample for a peak. Uses 100% public SDK APIs (TASK_VM_INFO + RUSAGE_INFO_V4). */
int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid) {
    uint64_t cur = 0u, peak = 0u;
    int cur_ok = 0, peak_ok = 0;
#if defined(__APPLE__)
    task_vm_info_data_t vm;
    mach_msg_type_number_t cnt = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &cnt) == KERN_SUCCESS) {
#if defined(TASK_VM_INFO_REV1_COUNT)
        if (cnt >= TASK_VM_INFO_REV1_COUNT) { cur = (uint64_t)vm.phys_footprint; cur_ok = 1; }
#else
        cur = (uint64_t)vm.phys_footprint; cur_ok = 1;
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
        uint64_t lp = (uint64_t)ri.ri_lifetime_max_phys_footprint;
        if (lp > peak) peak = lp;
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

/* Snapshot Apple task paging & compressor counters (Section 11.3): pageins, faults, decompressions,
 * and compressed bytes. Returns 1 on success, 0 off Apple or on kernel query failure. */
int ampk_apple_paging_counters(uint64_t *pageins, uint64_t *faults, uint64_t *decomp, uint64_t *comp_bytes) {
    uint64_t pi = 0u, fl = 0u, dc = 0u, cb = 0u;
    int ok = 0;
#if defined(__APPLE__)
    task_events_info_data_t ev;
    mach_msg_type_number_t ecnt = TASK_EVENTS_INFO_COUNT;
    task_vm_info_data_t vm;
    mach_msg_type_number_t vcnt = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_EVENTS_INFO, (task_info_t)&ev, &ecnt) == KERN_SUCCESS &&
        task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &vcnt) == KERN_SUCCESS) {
        pi = (uint64_t)ev.pageins;
        fl = (uint64_t)ev.faults;
#if defined(TASK_VM_INFO_REV1_COUNT)
        if (vcnt >= TASK_VM_INFO_REV1_COUNT) {
            dc = (uint64_t)vm.decompressions;
            cb = (uint64_t)vm.compressed;
            ok = 1;
        }
#endif
    }
#endif
    if (pageins) *pageins = pi;
    if (faults) *faults = fl;
    if (decomp) *decomp = dc;
    if (comp_bytes) *comp_bytes = cb;
    return ok;
}
