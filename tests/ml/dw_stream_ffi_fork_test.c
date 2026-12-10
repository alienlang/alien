#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
/* Run after dw_stream_ffi_test.aln has generated its nonempty shard. */
#include "rt_ffi_api.h"
#include <stdio.h>

#ifdef __linux__
#include <dirent.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "ALDW line %d: %s\n", __LINE__, #x); exit(1); } } while (0)

/* File and cancellation descriptors must not accumulate across sessions. */
static int countfds(void) {
    DIR *d = opendir("/proc/self/fd");
    CHECK(d);
    int n = 0;
    while (readdir(d)) ++n;
    CHECK(closedir(d) == 0);
    return n;
}

int main(int argc, char **argv) {
    CHECK(argc == 2);
    RtFfiState *a = alien_ml_ffi_gpu_create("cpu", -1, 1);
    RtFfiState *b = alien_ml_ffi_gpu_create("cpu", -1, 1);
    CHECK(a && b);
    const int before = countfds();
    uint64_t row = 17, sa = 777, sb = 999;
    double norm[] = {-1.25, 1.0};
    RtFfiDwConfig c = {1, 1, 1, 1, 2, 1, 1, 1, RT_FFI_I32, 2, 3, 256, 0};
    CHECK(alien_ml_ffi_dw_open(a, argv[1], &c, &row, 0, norm, 2, &sa) == RT_FFI_E_INVAL && sa == 777);
    CHECK(alien_ml_ffi_dw_open(a, argv[1], &c, &row, 1, norm, 2, &sa) == RT_FFI_OK);
    CHECK(alien_ml_ffi_dw_open(b, argv[1], &c, &row, 1, norm, 2, &sb) == RT_FFI_OK && sa != sb);
    CHECK(alien_ml_ffi_dw_close(b, sa) == RT_FFI_E_STALE);
    uint64_t target[RT_FFI_DW_TARGETS] = {0};
    RtFfiDwBatch out = {111, 222};
    CHECK(alien_ml_ffi_dw_next_batch(a, sa, target, 5, &out) == RT_FFI_E_INVAL &&
          out.sequence == 111 && out.sparse_ids == 222);
    CHECK(countfds() == before + 6);
    pid_t child = fork();
    CHECK(child >= 0);
    if (child == 0) {
        CHECK(countfds() <= before + 2); /* busy cancellation writers may survive until exec */
        CHECK(alien_ml_ffi_dw_close(a, sa) == RT_FFI_E_CLOSED);
        CHECK(alien_ml_ffi_dw_close(b, sb) == RT_FFI_E_CLOSED);
        _exit(0);
    }
    int status = -1;
    CHECK(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
    CHECK(countfds() == before + 6);
    const char cmd[] = "V1 1 SHUTDOWN";
    char response[64];
    uint64_t size = 0;
    CHECK(alien_ml_ffi_rpc(a, cmd, sizeof(cmd) - 1, response, sizeof(response), &size) == RT_FFI_SHUTDOWN);
    CHECK(alien_ml_ffi_dw_close(a, sa) == RT_FFI_OK);
    CHECK(countfds() == before + 3);
    CHECK(alien_ml_ffi_destroy(b) == RT_FFI_OK);
    CHECK(alien_ml_ffi_dw_close(b, sb) == RT_FFI_E_CLOSED);
    CHECK(alien_ml_ffi_destroy(a) == RT_FFI_OK);
    CHECK(countfds() <= before);
    puts("ALDW C validation and fork PASS");
    return 0;
}
#else
int main(void) {
    puts("[SKIP] ALDW fork descriptor checks: requires Linux /proc/self/fd");
    return 0;
}
#endif
