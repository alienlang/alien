/* C declarations shared by the VMM's process boundary (kvm_md_bench.c) and the host Linux arms (kvm_md_linux.c). */
#ifndef KVM_MD_HOST_H
#define KVM_MD_HOST_H
#include <stdint.h>

typedef struct { uint64_t cycles, sum, wall_ns; } Result;

/* One host Linux comparison arm: workload it is compared against, name, operations per iteration. */
typedef struct {
    const char *workload, *name;
    int ops;
    int64_t div; /* iterations = base iterations / div */
} LinuxArm;

extern const LinuxArm linux_arms[];
extern const int linux_arm_count;

uint64_t rdtsc_begin(void);
uint64_t rdtsc_end(void);
int64_t now_ns(void);
void die(const char *what);
void pin_self(int cpu);

/* Runs one Linux arm for n iterations with the primary on cpu0 and any peer on cpu1. Returns 0 and
 * fills *r, or -1 with *why set when the mechanism is unavailable on this kernel ([SKIP]). */
int linux_run(int arm, int64_t n, int cpu0, int cpu1, Result *r, const char **why);
/* Closed-form checksum every Linux arm must reproduce (the same work as its AlienOS workload). */
uint64_t linux_expect(int arm, int64_t n);
/* posix_spawn re-entry point: `kvm_md_bench --segv-child` faults immediately. */
void linux_segv_child(void);
/* Lean measurement process entry (`--linux-arm ARM N CPU0 CPU1`). */
int linux_arm_main(int argc, char **argv);
#endif
