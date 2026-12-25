/* Typed Alien-S cannot yet bind mmap addresses as slices or import libc posix_spawn.
 * main lends those windows back to the authorizing leaf. No VMM or timing policy here. */
#include <spawn.h>
#include "warm_kvm.h"
#include "warm_kvm_report.h"

extern uint8_t wk_io[11534336];
static uint8_t device[128], scratch[640];
#define BUF(a) (a), (int64_t)sizeof(a)
#define WINDOW(n) ((uint8_t *)(uintptr_t)warm_window(n)), warm_window((n) + 1)

/* Keep the rival's actual libc file actions and spawn, including setup inside the timed interval. */
static int64_t spawn_probe(void) {
    posix_spawn_file_actions_t actions;
    char **args = (char **)(uintptr_t)warm_window(8);
    char *empty[] = {NULL};
    int out = (int)warm_window(9);
    pid_t pid = -1;
    if (posix_spawn_file_actions_init(&actions))
        return warm_spawn_done(-1);
    if ((out != 1 && posix_spawn_file_actions_adddup2(&actions, out, 1)) ||
        posix_spawn(&pid, args[0], &actions, NULL, args, empty))
        pid = -1;
    int64_t rc = warm_spawn_done(pid);
    posix_spawn_file_actions_destroy(&actions);
    return rc;
}

/* Separate entry leaves keep the strict verifier's per-entry context graph bounded. */
static __typeof__(warm_step) *const steps[] = {
    warm_step, NULL, warm_drive, warm_capture, warm_reset, warm_record, warm_audit, warm_report, warm_open};

int main(int argc, char **argv) {
    for (int i = 0; i < argc; ++i)
        warm_arg(i, (const uint8_t *)argv[i]);
    int64_t rc = warm_start(argc, (intptr_t)wk_io, BUF(wk_io));
    while (rc >= 100) {
        if (rc == 101)
            rc = spawn_probe();
        else if (rc == 109)
            rc = warm_publish(BUF(wk_io)) ? warm_publish_failed() : 0;
        else if (rc < 100 + (int64_t)(sizeof(steps) / sizeof(*steps)))
            rc = steps[rc - 100](BUF(wk_io), BUF(device), BUF(scratch), WINDOW(0), WINDOW(2), WINDOW(4), WINDOW(6));
        else
            return 1;
    }
    return (int)rc;
}
