/* Host Linux comparison arms for the multi-domain KVM benchmark: real separate processes with full MMU
 * isolation on the same pinned cores. Every arm runs in a freshly exec'd measurement process (so no
 * earlier thread pollutes its mm CPU mask) and reports host-TSC cycles back through a pipe.
 * IPC: pipe2, AF_UNIX stream, eventfd, futex on shared memory, io_uring (raw syscalls; [SKIP] when the
 * kernel refuses it) and a shared-memory spin ring, same core and cross core. Paging: mmap + first-touch
 * #PF + munmap, MADV_DONTNEED + touch. TLB shootdown: mprotect with a peer thread spinning on another core
 * vs. without. Fault isolation: fork / posix_spawn of a child that segfaults + waitpid (core dumps
 * disabled with PR_SET_DUMPABLE). Block I/O: pwrite + pread of 512 B (tmpfs page cache, O_DIRECT) and an
 * io_uring linked write + read. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/futex.h>
#include <linux/io_uring.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#include "kvm_md_host.h"

extern char **environ;

enum { M_PIPE, M_UNIX, M_EVENTFD, M_FUTEX, M_URING, M_SPIN };

const LinuxArm linux_arms[] = {
    {"cr3_pcid_ipc", "pipe2_1core", 4, 4},       {"cr3_pcid_ipc", "unix_1core", 4, 4},
    {"cr3_pcid_ipc", "eventfd_1core", 4, 4},     {"cr3_pcid_ipc", "futex_1core", 4, 4},
    {"cr3_pcid_ipc", "io_uring_1core", 2, 4},    {"smp_ipc", "pipe2_2core", 4, 4},
    {"smp_ipc", "unix_2core", 4, 4},             {"smp_ipc", "eventfd_2core", 4, 4},
    {"smp_ipc", "futex_2core", 4, 4},            {"smp_ipc", "io_uring_2core", 2, 4},
    {"smp_ipc_poll", "shm_spin_2core", 0, 2},    {"pf_demand_page", "mmap_touch_munmap", 2, 4},
    {"pf_demand_page", "madvise_dontneed_touch", 1, 4}, {"smp_tlb_shootdown", "mprotect_ro_xcore", 1, 10},
    {"smp_tlb_shootdown", "mprotect_ro_local", 1, 10}, {"fault_respawn", "fork_segv_waitpid", 3, 400},
    {"fault_respawn", "spawn_segv_waitpid", 2, 1000}, {"virtio_mmio_io", "pwrite_pread_tmpfs", 2, 10},
    {"virtio_mmio_io", "pwrite_pread_odirect", 2, 50}, {"virtio_mmio_io", "io_uring_rw_tmpfs", 1, 10},
};
const int linux_arm_count = (int)(sizeof linux_arms / sizeof linux_arms[0]);

uint64_t linux_expect(int arm, int64_t n) {
    uint64_t s = 0;
    for (int64_t i = 0; i < n; ++i)
        s += arm <= 10   ? 3 * (uint64_t)i + 1
             : arm <= 12 ? (uint64_t)i
             : arm <= 14 ? 2
             : arm <= 16 ? 1
                         : (uint64_t)i * UINT64_C(0x9E3779B97F4A7C15);
    return s;
}

/* Untimed warm-up iterations run by every arm before its timed loop. */
static int64_t warm_n(int64_t n) {
    int64_t w = n / 10;
    return w < 1 ? 1 : w > 10000 ? 10000 : w;
}

void linux_segv_child(void) {
    if (prctl(PR_SET_DUMPABLE, 0) < 0) _exit(2);
    static volatile uintptr_t bad = 8; /* an unmapped address the optimizer cannot see */
    *(volatile int *)bad = 1;
    _exit(3);
}

static pid_t wait_child(pid_t pid, int *status) {
    pid_t got;
    do got = waitpid(pid, status, 0);
    while (got < 0 && errno == EINTR);
    return got;
}

/* ---- raw io_uring (no liburing) ---- */
typedef struct {
    int fd;
    uint8_t *ring_ptr;
    size_t ring_len, sqes_len;
    unsigned *sq_head, *sq_tail, *sq_mask, *sq_array, *cq_head, *cq_tail, *cq_mask;
    struct io_uring_sqe *sqes;
    struct io_uring_cqe *cqes;
} Uring;

static void uring_close(Uring *u) {
    if (u->ring_ptr && u->ring_ptr != MAP_FAILED) munmap(u->ring_ptr, u->ring_len);
    if (u->sqes && u->sqes != MAP_FAILED) munmap(u->sqes, u->sqes_len);
    if (u->fd >= 0) close(u->fd);
    memset(u, 0, sizeof *u);
    u->fd = -1;
}

static int uring_init(Uring *u, const char **why) {
    memset(u, 0, sizeof *u);
    u->fd = -1;
    struct io_uring_params p;
    memset(&p, 0, sizeof p);
    u->fd = (int)syscall(__NR_io_uring_setup, 8, &p);
    if (u->fd < 0) {
        *why = errno == ENOSYS ? "io_uring not built into this kernel" : "io_uring_setup refused (sysctl or seccomp)";
        return -1;
    }
    size_t sql = p.sq_off.array + p.sq_entries * sizeof(unsigned), cql = p.cq_off.cqes + p.cq_entries * sizeof(struct io_uring_cqe);
    if (!(p.features & IORING_FEAT_SINGLE_MMAP)) {
        *why = "io_uring lacks IORING_FEAT_SINGLE_MMAP";
        uring_close(u);
        return -1;
    }
    size_t rl = sql > cql ? sql : cql;
    u->ring_len = rl;
    u->sqes_len = p.sq_entries * sizeof(struct io_uring_sqe);
    u->ring_ptr = mmap(NULL, rl, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE, u->fd, IORING_OFF_SQ_RING);
    u->sqes = mmap(NULL, u->sqes_len, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE, u->fd, IORING_OFF_SQES);
    if (u->ring_ptr == MAP_FAILED || u->sqes == MAP_FAILED) {
        *why = "io_uring mmap failed";
        uring_close(u);
        return -1;
    }
    uint8_t *r = u->ring_ptr;
    u->sq_head = (unsigned *)(r + p.sq_off.head), u->sq_tail = (unsigned *)(r + p.sq_off.tail);
    u->sq_mask = (unsigned *)(r + p.sq_off.ring_mask), u->sq_array = (unsigned *)(r + p.sq_off.array);
    u->cq_head = (unsigned *)(r + p.cq_off.head), u->cq_tail = (unsigned *)(r + p.cq_off.tail);
    u->cq_mask = (unsigned *)(r + p.cq_off.ring_mask), u->cqes = (struct io_uring_cqe *)(r + p.cq_off.cqes);
    return 0;
}

static void uring_prep(Uring *u, int op, int fd, void *buf, unsigned len, uint64_t off, int link) {
    unsigned t = *u->sq_tail, i = t & *u->sq_mask;
    struct io_uring_sqe *s = &u->sqes[i];
    memset(s, 0, sizeof *s);
    s->opcode = (uint8_t)op;
    s->fd = fd;
    s->addr = (uint64_t)(uintptr_t)buf;
    s->len = len;
    s->off = off;
    s->flags = link ? IOSQE_IO_LINK : 0;
    u->sq_array[i] = i;
    __atomic_store_n(u->sq_tail, t + 1, __ATOMIC_RELEASE);
}

/* Submits everything queued and waits for `want` completions; aborts on any short or failed result. */
static void uring_go(Uring *u, unsigned submit, unsigned want, const int *expect) {
    for (unsigned got = 0; got < want;) {
        long r = syscall(__NR_io_uring_enter, u->fd, submit, want - got, IORING_ENTER_GETEVENTS, NULL, 0);
        if (r < 0) {
            if (errno == EINTR) continue;
            abort();
        }
        submit = (unsigned long)r < (unsigned long)submit ? submit - (unsigned)r : 0;
        unsigned h = *u->cq_head;
        while (h != __atomic_load_n(u->cq_tail, __ATOMIC_ACQUIRE) && got < want) {
            if (u->cqes[h & *u->cq_mask].res != expect[got]) abort();
            ++h, ++got;
        }
        __atomic_store_n(u->cq_head, h, __ATOMIC_RELEASE);
    }
}

/* ---- IPC ping-pong between two processes (same core or cross core) ---- */
typedef struct {
    _Alignas(64) _Atomic uint32_t req;
    _Alignas(64) _Atomic uint32_t rep;
    _Alignas(64) uint64_t q, a;
} Shm;

static long fx(_Atomic uint32_t *w, int op, uint32_t v) { return syscall(SYS_futex, (uint32_t *)w, op, v, NULL, NULL, 0); }

static void xfer(int fd, void *buf, size_t n, int wr) {
    for (size_t d = 0; d < n;) {
        ssize_t r = wr ? write(fd, (char *)buf + d, n - d) : read(fd, (char *)buf + d, n - d);
        if (r <= 0) {
            if (r < 0 && errno == EINTR) continue;
            abort();
        }
        d += (size_t)r;
    }
}

typedef struct { int a[2], b[2], efd[2]; Shm *shm; } Chan;

static void chan_init(Chan *c) {
    c->a[0] = c->a[1] = c->b[0] = c->b[1] = c->efd[0] = c->efd[1] = -1;
    c->shm = NULL;
}

static void chan_close(Chan *c) {
    for (int i = 0; i < 2; ++i) {
        if (c->a[i] >= 0) close(c->a[i]), c->a[i] = -1;
        if (c->b[i] >= 0) close(c->b[i]), c->b[i] = -1;
        if (c->efd[i] >= 0) close(c->efd[i]), c->efd[i] = -1;
    }
    if (c->shm && c->shm != MAP_FAILED) munmap(c->shm, sizeof(Shm)), c->shm = NULL;
}

/* One request/response on the peer side of mechanism `m` (payload in *v); returns 0 at the end. */
static void peer_loop(int m, Chan *c, int64_t n, const char **why) {
    uint64_t v = 0;
    if (m == M_URING) {
        Uring u;
        if (uring_init(&u, why)) _exit(4);
        int e8[2] = {8, 8};
        uring_prep(&u, IORING_OP_READ, c->a[0], &v, 8, 0, 0);
        uring_go(&u, 1, 1, e8);
        for (int64_t i = 0; i < n; ++i) {
            uint64_t r = 3 * v + 1;
            uring_prep(&u, IORING_OP_WRITE, c->b[1], &r, 8, 0, 1);
            if (i + 1 < n) uring_prep(&u, IORING_OP_READ, c->a[0], &v, 8, 0, 0);
            uring_go(&u, i + 1 < n ? 2 : 1, i + 1 < n ? 2 : 1, e8);
        }
        uring_close(&u);
        return;
    }
    for (int64_t i = 0; i < n; ++i) {
        switch (m) {
        case M_PIPE: xfer(c->a[0], &v, 8, 0), v = 3 * v + 1, xfer(c->b[1], &v, 8, 1); break;
        case M_UNIX: xfer(c->a[1], &v, 8, 0), v = 3 * v + 1, xfer(c->a[1], &v, 8, 1); break;
        case M_EVENTFD:
            xfer(c->efd[0], &v, 8, 0), v = 3 * (v - 1) + 2, xfer(c->efd[1], &v, 8, 1);
            break;
        default: {
            uint32_t want = (uint32_t)i + 1;
            while (atomic_load_explicit(&c->shm->req, memory_order_acquire) != want)
                if (m == M_FUTEX) fx(&c->shm->req, FUTEX_WAIT, want - 1);
            c->shm->a = 3 * c->shm->q + 1;
            atomic_store_explicit(&c->shm->rep, want, memory_order_release);
            if (m == M_FUTEX) fx(&c->shm->rep, FUTEX_WAKE, 1);
        }
        }
    }
}

/* n request/response round trips with payloads 0..n-1; shared-memory protocols continue the global
 * sequence after seq0 completed rounds. Returns the sum of the replies 3i+1. */
static uint64_t client_loop(int m, Chan *c, int64_t n, Uring *u, int64_t seq0) {
    uint64_t sum = 0, v = 0;
    int e8[2] = {8, 8};
    for (int64_t i = 0; i < n; ++i) {
        switch (m) {
        case M_PIPE: v = (uint64_t)i, xfer(c->a[1], &v, 8, 1), xfer(c->b[0], &v, 8, 0); break;
        case M_UNIX: v = (uint64_t)i, xfer(c->a[0], &v, 8, 1), xfer(c->a[0], &v, 8, 0); break;
        case M_EVENTFD: v = (uint64_t)i + 1, xfer(c->efd[0], &v, 8, 1), xfer(c->efd[1], &v, 8, 0), v -= 1; break;
        case M_URING: {
            uint64_t q = (uint64_t)i;
            uring_prep(u, IORING_OP_WRITE, c->a[1], &q, 8, 0, 1);
            uring_prep(u, IORING_OP_READ, c->b[0], &v, 8, 0, 0);
            uring_go(u, 2, 2, e8);
            break;
        }
        default: {
            uint32_t sq = (uint32_t)(seq0 + i + 1);
            c->shm->q = (uint64_t)i;
            atomic_store_explicit(&c->shm->req, sq, memory_order_release);
            if (m == M_FUTEX) fx(&c->shm->req, FUTEX_WAKE, 1);
            while (atomic_load_explicit(&c->shm->rep, memory_order_acquire) != sq)
                if (m == M_FUTEX) fx(&c->shm->rep, FUTEX_WAIT, sq - 1);
            v = c->shm->a;
        }
        }
        sum += v;
    }
    return sum;
}

/* Eventfd needs one counter per direction: efd[0] carries requests, efd[1] replies. */
static int ipc(int m, int64_t n, int cpu_peer, Result *r, const char **why) {
    Chan c;
    chan_init(&c);
    if (m == M_PIPE || m == M_URING) {
        if (pipe2(c.a, O_CLOEXEC) || pipe2(c.b, O_CLOEXEC)) die("pipe2");
    } else if (m == M_UNIX) {
        if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, c.a)) die("socketpair");
    } else if (m == M_EVENTFD) {
        if ((c.efd[0] = eventfd(0, EFD_CLOEXEC)) < 0 || (c.efd[1] = eventfd(0, EFD_CLOEXEC)) < 0)
            die("eventfd");
    } else {
        c.shm = mmap(NULL, sizeof(Shm), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
        if (c.shm == MAP_FAILED) die("mmap shm");
    }
    Uring u;
    memset(&u, 0, sizeof u);
    u.fd = -1;
    if (m == M_URING && uring_init(&u, why)) {
        chan_close(&c);
        return -1;
    }
    int64_t warm = warm_n(n);
    pid_t parent = getpid();
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) die("fork");
    if (pid == 0) {
        if (prctl(PR_SET_PDEATHSIG, SIGKILL) < 0 || getppid() != parent) _exit(1);
        if (m == M_PIPE || m == M_URING) {
            close(c.a[1]), c.a[1] = -1;
            close(c.b[0]), c.b[0] = -1;
        } else if (m == M_UNIX) {
            close(c.a[0]), c.a[0] = -1;
        }
        if (m == M_URING) uring_close(&u);
        pin_self(cpu_peer);
        const char *w2 = NULL;
        peer_loop(m, &c, warm + n, &w2);
        chan_close(&c);
        _exit(0);
    }
    if (m == M_PIPE || m == M_URING) {
        close(c.a[0]), c.a[0] = -1;
        close(c.b[1]), c.b[1] = -1;
    } else if (m == M_UNIX) {
        close(c.a[1]), c.a[1] = -1;
    }
    client_loop(m, &c, warm, &u, 0); /* untimed: the peer is scheduled, caches and TLBs are warm */
    int64_t t0 = now_ns();
    uint64_t c0 = rdtsc_begin();
    uint64_t sum = client_loop(m, &c, n, &u, warm);
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    if (m == M_URING) uring_close(&u);
    chan_close(&c);
    int st;
    if (wait_child(pid, &st) != pid || !WIFEXITED(st) || WEXITSTATUS(st)) {
        *why = "peer process failed";
        return -1;
    }
    *r = (Result){c1 - c0, sum, (uint64_t)(t1 - t0)};
    return 0;
}

/* ---- paging, shootdown, fault isolation, block I/O ---- */
static int pf_arm(int madv, int64_t n, Result *r) {
    uint64_t sum = 0;
    char *p = madv ? mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0) : NULL;
    if (p == MAP_FAILED) die("mmap");
    int64_t warm = warm_n(n), t0 = 0;
    uint64_t c0 = 0;
    for (int64_t i = -warm; i < n; ++i) {
        if (i == 0) t0 = now_ns(), c0 = rdtsc_begin(), sum = 0;
        volatile uint64_t *q = (volatile uint64_t *)(madv ? p : mmap(NULL, 4096, PROT_READ | PROT_WRITE,
                                                                     MAP_PRIVATE | MAP_ANONYMOUS, -1, 0));
        if (q == MAP_FAILED) abort();
        q[0] = (uint64_t)i;
        sum += q[1] + q[0];
        if (madv ? madvise((void *)q, 4096, MADV_DONTNEED) : munmap((void *)q, 4096)) abort();
    }
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    if (madv) munmap(p, 4096);
    *r = (Result){c1 - c0, sum, (uint64_t)(t1 - t0)};
    return 0;
}

static struct { volatile uint64_t *page; _Atomic int stop, ready; int cpu; } spin;

static void *spinner(void *arg) {
    (void)arg;
    pin_self(spin.cpu);
    uint64_t s = spin.page[0]; /* the translation is in this CPU's TLB before the timer starts */
    atomic_store(&spin.ready, 1);
    while (!atomic_load_explicit(&spin.stop, memory_order_relaxed)) s += spin.page[0];
    return (void *)(uintptr_t)s;
}

/* Times only the RW -> RO mprotect of a page another thread of the process keeps reading on `cpu_peer`
 * (the downgrade must shoot down the peer's TLB entry); the RO -> RW restore runs untimed. Without a peer
 * it is the local-only baseline. */
static int mprotect_arm(int xcore, int64_t n, int cpu_peer, Result *r) {
    uint64_t *p = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_POPULATE, -1, 0);
    if (p == MAP_FAILED) die("mmap");
    p[0] = 1;
    pthread_t th;
    spin.page = p, spin.cpu = cpu_peer;
    atomic_store(&spin.stop, 0), atomic_store(&spin.ready, 0);
    if (xcore) {
        if (pthread_create(&th, NULL, spinner, NULL)) die("pthread_create");
        while (!atomic_load(&spin.ready)) {}
    }
    uint64_t sum = 0, cyc = 0;
    int64_t warm = warm_n(n), ns = 0;
    for (int64_t i = -warm; i < n; ++i) {
        int64_t t0 = now_ns();
        uint64_t c0 = rdtsc_begin();
        if (mprotect(p, 4096, PROT_READ)) abort();
        uint64_t c1 = rdtsc_end();
        int64_t t1 = now_ns();
        if (mprotect(p, 4096, PROT_READ | PROT_WRITE)) abort();
        if (i >= 0) cyc += c1 - c0, ns += t1 - t0, sum += 2;
    }
    if (xcore) {
        atomic_store(&spin.stop, 1);
        if (pthread_join(th, NULL)) die("pthread_join");
    }
    munmap(p, 4096);
    *r = (Result){cyc, sum, (uint64_t)ns};
    return 0;
}

static int respawn_arm(int spawn, int64_t n, Result *r) {
    char self[64];
    snprintf(self, sizeof self, "/proc/%d/exe", (int)getpid());
    char *argv[] = {self, "--segv-child", NULL};
    uint64_t sum = 0, c0 = 0;
    int64_t t0 = 0;
    fflush(stdout);
    for (int64_t i = -2; i < n; ++i) {
        if (i == 0) t0 = now_ns(), c0 = rdtsc_begin(), sum = 0;
        pid_t pid;
        if (spawn) {
            if (posix_spawn(&pid, self, NULL, NULL, argv, environ)) abort();
        } else {
            pid = fork();
            if (pid < 0) abort();
            if (pid == 0) linux_segv_child();
        }
        int st;
        if (wait_child(pid, &st) != pid || !WIFSIGNALED(st) || WTERMSIG(st) != SIGSEGV) abort();
        sum += 1;
    }
    uint64_t c1 = rdtsc_end();
    *r = (Result){c1 - c0, sum, (uint64_t)(now_ns() - t0)};
    return 0;
}

static ssize_t pxfer(int fd, void *buf, size_t n, off_t off, int wr) {
    size_t done = 0;
    while (done < n) {
        ssize_t k = wr ? pwrite(fd, (char *)buf + done, n - done, off + (off_t)done)
                       : pread(fd, (char *)buf + done, n - done, off + (off_t)done);
        if (k < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (k == 0) return (ssize_t)done;
        done += (size_t)k;
    }
    return (ssize_t)done;
}

/* 512-byte write then read-back of sector i mod 64 with the same tag as the virtio arms. */
static int blk_arm(int mode, int64_t n, Result *r, const char **why) {
    const char *dir = mode == 1 ? "/var/tmp" : "/dev/shm";
    char path[128];
    snprintf(path, sizeof path, "%s/kvm_md_blk_XXXXXX", dir);
    int fd = mkostemp(path, O_CLOEXEC | (mode == 1 ? O_DIRECT : 0));
    if (fd < 0) {
        *why = mode == 1 ? "O_DIRECT open refused on /var/tmp" : "cannot create a file in /dev/shm";
        return -1;
    }
    unlink(path);
    if (ftruncate(fd, 64 * 4096)) die("ftruncate");
    uint8_t *wb = aligned_alloc(4096, 4096), *rb = aligned_alloc(4096, 4096);
    if (!wb || !rb) die("aligned_alloc");
    memset(wb, 0, 4096);
    memset(rb, 0, 4096);
    for (int i = 0; i < 512; ++i) wb[i] = (uint8_t)(i * 7 + 3);
    Uring u;
    memset(&u, 0, sizeof u);
    u.fd = -1;
    if (mode == 2 && uring_init(&u, why)) {
        free(wb), free(rb), close(fd);
        return -1;
    }
    size_t bs = 512;
    if (mode == 1) {
        ssize_t probe = pxfer(fd, wb, 512, 0, 1);
        if (probe != 512) {
            /* A short transfer does not set errno; only retry an actual EINVAL. */
            if (probe >= 0 || errno != EINVAL || pxfer(fd, wb, 4096, 0, 1) != 4096) {
                *why = "O_DIRECT write failed";
                free(wb), free(rb), close(fd);
                return -1;
            }
            bs = 4096; /* the device's logical block is 4 KiB */
        }
    }
    uint64_t sum = 0, c0 = 0;
    int64_t t0 = 0, warm = warm_n(n);
    for (int64_t i = -warm; i < n; ++i) {
        if (i == 0) t0 = now_ns(), c0 = rdtsc_begin(), sum = 0;
        uint64_t tag = (uint64_t)i * UINT64_C(0x9E3779B97F4A7C15);
        memcpy(wb, &tag, 8);
        off_t off = (off_t)((i & 63) * (int64_t)bs);
        if (mode == 2) {
            int e[2] = {512, 512};
            uring_prep(&u, IORING_OP_WRITE, fd, wb, 512, (uint64_t)off, 1);
            uring_prep(&u, IORING_OP_READ, fd, rb, 512, (uint64_t)off, 0);
            uring_go(&u, 2, 2, e);
        } else if (pxfer(fd, wb, bs, off, 1) != (ssize_t)bs || pxfer(fd, rb, bs, off, 0) != (ssize_t)bs) {
            abort();
        }
        uint64_t got;
        memcpy(&got, rb, 8);
        if (got != tag) abort();
        sum += got;
    }
    uint64_t c1 = rdtsc_end();
    int64_t t1 = now_ns();
    if (mode == 2) uring_close(&u);
    free(wb), free(rb), close(fd);
    *r = (Result){c1 - c0, sum, (uint64_t)(t1 - t0)};
    if (bs != 512) *why = "4096";
    return 0;
}

static int run_in_process(int arm, int64_t n, int cpu0, int cpu1, Result *r, const char **why) {
    switch (arm) {
    case 0: case 1: case 2: case 3: case 4: return ipc(arm, n, cpu0, r, why);
    case 5: case 6: case 7: case 8: case 9: return ipc(arm - 5, n, cpu1, r, why);
    case 10: return ipc(M_SPIN, n, cpu1, r, why);
    case 11: return pf_arm(0, n, r);
    case 12: return pf_arm(1, n, r);
    case 13: return mprotect_arm(1, n, cpu1, r);
    case 14: return mprotect_arm(0, n, cpu1, r);
    case 15: return respawn_arm(0, n, r);
    case 16: return respawn_arm(1, n, r);
    case 17: return blk_arm(0, n, r, why);
    case 18: return blk_arm(1, n, r, why);
    default: return blk_arm(2, n, r, why);
    }
}

typedef struct { int rc; Result r; char why[96]; } ArmOut;

static int parse_i64(const char *s, int64_t lo, int64_t hi, int64_t *out) {
    char *end;
    errno = 0;
    long long v = strtoll(s, &end, 10);
    if (errno || end == s || *end || v < lo || v > hi) return -1;
    *out = (int64_t)v;
    return 0;
}

/* Entry of the lean measurement process: `kvm_md_bench --linux-arm ARM N CPU0 CPU1` writes one ArmOut
 * record to stdout. A fresh exec (not a fork of the VMM) keeps the 64 MiB guest mapping out of its mm. */
int linux_arm_main(int argc, char **argv) {
    if (argc != 6) return 2;
    int64_t arm, n, cpu0, cpu1;
    if (parse_i64(argv[2], 0, linux_arm_count - 1, &arm) || parse_i64(argv[3], 1, 50000000, &n) ||
        parse_i64(argv[4], 0, CPU_SETSIZE - 1, &cpu0) || parse_i64(argv[5], 0, CPU_SETSIZE - 1, &cpu1))
        return 2;
    pin_self((int)cpu0);
    ArmOut out;
    memset(&out, 0, sizeof out);
    const char *w = NULL;
    out.rc = run_in_process((int)arm, n, (int)cpu0, (int)cpu1, &out.r, &w);
    if (w) snprintf(out.why, sizeof out.why, "%s", w);
    size_t sent = 0;
    while (sent < sizeof out) {
        ssize_t k = write(1, (const char *)&out + sent, sizeof out - sent);
        if (k < 0) {
            if (errno == EINTR) continue;
            return 5;
        }
        if (k == 0) return 5;
        sent += (size_t)k;
    }
    return 0;
}

int linux_run(int arm, int64_t n, int cpu0, int cpu1, Result *r, const char **why) {
    int fds[2];
    if (pipe2(fds, O_CLOEXEC)) die("pipe2");
    char self[64], sa[16], sn[24], s0[16], s1[16];
    snprintf(self, sizeof self, "/proc/%d/exe", (int)getpid());
    snprintf(sa, sizeof sa, "%d", arm), snprintf(sn, sizeof sn, "%lld", (long long)n);
    snprintf(s0, sizeof s0, "%d", cpu0), snprintf(s1, sizeof s1, "%d", cpu1);
    char *argv[] = {self, "--linux-arm", sa, sn, s0, s1, NULL};
    posix_spawn_file_actions_t fa;
    if (posix_spawn_file_actions_init(&fa) || posix_spawn_file_actions_adddup2(&fa, fds[1], 1))
        die("posix_spawn_file_actions");
    fflush(stdout);
    pid_t pid;
    if (posix_spawn(&pid, self, &fa, NULL, argv, environ)) die("posix_spawn");
    posix_spawn_file_actions_destroy(&fa);
    close(fds[1]);
    ArmOut in;
    ssize_t got = 0;
    while (got < (ssize_t)sizeof in) {
        ssize_t k = read(fds[0], (char *)&in + got, sizeof in - (size_t)got);
        if (k < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (k == 0) break;
        got += k;
    }
    close(fds[0]);
    int st;
    if (wait_child(pid, &st) != pid || got != (ssize_t)sizeof in || !WIFEXITED(st) || WEXITSTATUS(st)) {
        fprintf(stderr, "kvm_md_bench: linux arm %s failed\n", linux_arms[arm].name);
        exit(1);
    }
    static char whybuf[96];
    memcpy(whybuf, in.why, sizeof whybuf);
    whybuf[sizeof whybuf - 1] = '\0';
    *why = whybuf;
    *r = in.r;
    return in.rc;
}
