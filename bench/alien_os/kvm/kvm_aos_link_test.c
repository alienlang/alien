/* Links the emitted aos.S export wrapper (.incbin of the verified aos.elf) and checks that every exported K1
 * routine resolves at exactly its aos.elf.map offset, that the leaves and handlers behave through their exported
 * C symbols, and that a checked out-of-bounds store still reaches rt_prim_oob (exit 99).
 * Build (in the directory holding aos.S and aos.elf): gcc -std=gnu11 -O2 -no-pie kvm_aos_link_test.c aos.S
 * Usage: kvm_aos_link_test aos.elf.map */
#ifdef NDEBUG
#error "kvm_aos_link_test.c must not be built with NDEBUG"
#endif
#define _GNU_SOURCE
#include <asm/prctl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#define K1_ROUTINES(X)                                                                                            \
    X(os_alu_check) X(pte_encode) X(pte_phys) X(pte_check) X(phys_alloc_frame) X(phys_free_frame) X(obj_get_epoch) \
    X(obj_init) X(obj_revoke_all) X(cap_mint) X(cap_check) X(cap_derive) X(cap_revoke_slot) X(ipc_ring_push)       \
    X(ipc_ring_pop) X(os_ipra_mix) X(os_slot_reject_check) X(os_slot_bounds_check) X(os_kernel_e2e) X(sys_null)     \
    X(sys_cap_check) X(sys_frame_alloc) X(sys_frame_free) X(sys_pte_map) X(sys_ipc_send) X(sys_ipc_recv)            \
    X(sys_cap_mint) X(sys_cap_revoke)
#define K1_DECL(name) extern const char name[];
K1_ROUTINES(K1_DECL)
#define K1_ENTRY(name) {#name, name},
static const struct { const char *name; const char *addr; } routines[] = {K1_ROUTINES(K1_ENTRY)};
#define NROUTINES (sizeof routines / sizeof routines[0])

typedef int64_t (*handler_fn)(int64_t, int64_t, uint8_t *, int64_t, const uint8_t *, int64_t);
typedef int64_t (*mix_fn)(int64_t, int64_t);
typedef int64_t (*alloc_fn)(uint8_t *, int64_t);
typedef int64_t (*free_fn)(uint8_t *, int64_t, int64_t);
typedef int64_t (*mint_fn)(uint8_t *, int64_t, const uint8_t *, int64_t, uint64_t, uint64_t);
typedef int64_t (*check_fn)(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint64_t);
typedef int64_t (*push_fn)(uint8_t *, int64_t, int64_t, uint64_t, uint64_t, uint64_t);
typedef int64_t (*pop_fn)(uint8_t *, int64_t);

static void fail(const char *what) {
    fprintf(stderr, "kvm_aos_link_test FAIL: %s\n", what);
    exit(1);
}

/* Every exported symbol must sit at its map offset relative to the first routine, in map order, exactly once. */
static void check_map(const char *path) {
    FILE *f = fopen(path, "r");
    if (!f) fail("cannot open aos.elf.map");
    char name[128];
    uint64_t off, base = 0;
    size_t n = 0;
    while (fscanf(f, "%127s %" SCNu64, name, &off) == 2) {
        if (n >= NROUTINES || strcmp(name, routines[n].name)) fail("map order or name differs from the exports");
        if (n == 0) base = off;
        if ((uint64_t)(routines[n].addr - routines[0].addr) != off - base) fail("exported symbol off its map offset");
        ++n;
    }
    if (!feof(f) || n != NROUTINES) fail("map does not list exactly the 28 exported routines");
    fclose(f);
}

static void check_calls(void) {
    if (((mix_fn)(uintptr_t)os_ipra_mix)(8192, 12288) != 114701) fail("os_ipra_mix");
    if (((handler_fn)(uintptr_t)sys_null)(0, 0, NULL, 0, NULL, 0) != 0) fail("sys_null");
    uint64_t bm[2] = {UINT64_MAX, 31};
    alloc_fn alloc = (alloc_fn)(uintptr_t)phys_alloc_frame;
    free_fn release = (free_fn)(uintptr_t)phys_free_frame;
    if (alloc((uint8_t *)bm, 7) != -1 || alloc((uint8_t *)bm, sizeof bm) != 69 || bm[1] != 63 ||
        release((uint8_t *)bm, sizeof bm, 69) != 0 || bm[1] != 31 || release((uint8_t *)bm, sizeof bm, 128) != -1)
        fail("phys_alloc_frame / phys_free_frame");
    if (((handler_fn)(uintptr_t)sys_frame_alloc)(0, 0, (uint8_t *)bm, sizeof bm, NULL, 0) != 69) fail("sys_frame_alloc");
    uint8_t objs[16] = {1}, caps[128] = {0};
    if (((mint_fn)(uintptr_t)cap_mint)(caps, sizeof caps, objs, sizeof objs, 0, 3) != 0 ||
        ((check_fn)(uintptr_t)cap_check)(caps, sizeof caps, objs, sizeof objs, 0, 3) != 1 ||
        ((check_fn)(uintptr_t)cap_check)(caps, sizeof caps, objs, sizeof objs, 0, 4) != 0)
        fail("cap_mint / cap_check");
    uint8_t ring[64] = {0};
    ring[8] = 3; /* mask */
    if (((push_fn)(uintptr_t)ipc_ring_push)(ring, sizeof ring, 501, 1, 2, 64) != 0 ||
        ((pop_fn)(uintptr_t)ipc_ring_pop)(ring, sizeof ring) != 501 ||
        ((pop_fn)(uintptr_t)ipc_ring_pop)(ring, sizeof ring) != -1)
        fail("ipc_ring_push / ipc_ring_pop");
}

/* sys_pte_map writes slot (a0 & 255) * 8 of an 8-byte slice: the checked store must trap in rt_prim_oob. */
static void check_trap(void) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) fail("fork");
    if (pid == 0) {
        uint8_t pt[8] = {0};
        ((handler_fn)(uintptr_t)sys_pte_map)(5, 5, pt, sizeof pt, NULL, 0);
        _exit(0);
    }
    int status;
    if (waitpid(pid, &status, 0) != pid || !WIFEXITED(status) || WEXITSTATUS(status) != 99)
        fail("out-of-bounds store did not reach rt_prim_oob (exit 99)");
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "Usage: %s aos.elf.map\n", argv[0]);
        return 2;
    }
    /* Alien's x86-64 runtime convention reserves GS for thread state; give direct calls a scratch block. */
    static _Alignas(64) unsigned char gs_area[512];
    if (syscall(SYS_arch_prctl, ARCH_SET_GS, gs_area)) fail("arch_prctl");
    check_map(argv[1]);
    check_calls();
    check_trap();
    printf("K1-AOS-LINK PASS exports=%zu/28 map=ok leaf_calls=ok rt_prim_oob=99\n", NROUTINES);
    return 0;
}
