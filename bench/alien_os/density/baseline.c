/* Build the coordinator and the libc-free Linux density worker side by side:
 * gcc -std=gnu11 -O3 -pthread baseline.c -o baseline-c
 * Add -static to the coordinator build if the system has a static libc.
 * gcc -std=gnu11 -O3 -DK4_DENSITY_WORKER -ffreestanding -fno-stack-protector \
 *     -nostdlib -static -no-pie baseline.c -o baseline-linux-worker
 */
#define _GNU_SOURCE
#include <stdint.h>

enum { DENSITY_WORKERS = 1000, DENSITY_WORKER_FD = 3 };

static uint64_t density_reply(uint64_t token, unsigned id, unsigned generation) {
    return token << 32 | (uint64_t)generation << 16 | id;
}

#ifdef K4_DENSITY_WORKER
#include <asm/unistd.h>
#include <errno.h>
#include <signal.h>
#include <sys/prctl.h>
#include <sys/socket.h>

// No libc bootstrap, relocations, or TLS: the process starts on the kernel stack.
#if defined(__x86_64__)
__asm__(".text\n.global _start\n.type _start,@function\n_start:\n"
        "mov %rsp,%rdi\nand $-16,%rsp\ncall density_worker_start\nud2\n"
        ".size _start, .-_start");

static long syscall6(long number, long a, long b, long c, long d, long e, long f) {
    register long r10 __asm__("r10") = d;
    register long r8 __asm__("r8") = e;
    register long r9 __asm__("r9") = f;
    __asm__ volatile("syscall" : "+a"(number)
                     : "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
                     : "rcx", "r11", "cc", "memory");
    return number;
}
#elif defined(__aarch64__)
__asm__(".text\n.global _start\n.type _start,%function\n_start:\n"
        "mov x0,sp\nbl density_worker_start\nbrk #0\n"
        ".size _start, .-_start");

static long syscall6(long number, long a, long b, long c, long d, long e, long f) {
    register long x8 __asm__("x8") = number;
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    register long x3 __asm__("x3") = d;
    register long x4 __asm__("x4") = e;
    register long x5 __asm__("x5") = f;
    __asm__ volatile("svc #0" : "+r"(x0)
                     : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5)
                     : "cc", "memory");
    return x0;
}
#else
#error "K4 freestanding Linux worker requires x86-64 or AArch64"
#endif

static _Noreturn void worker_exit(int status) {
    (void)syscall6(__NR_exit_group, status, 0, 0, 0, 0, 0);
    __builtin_trap();
}

static unsigned worker_uint(const char *text, unsigned max) {
    unsigned value = 0;
    if (!*text) worker_exit(2);
    for (; *text; ++text) {
        unsigned digit = (unsigned)(*text - '0');
        if (digit > 9 || value > max / 10 || (value == max / 10 && digit > max % 10))
            worker_exit(2);
        value = 10 * value + digit;
    }
    return value;
}

static void worker_send(uint64_t word) {
    long n;
    do n = syscall6(__NR_sendto, DENSITY_WORKER_FD, (long)(uintptr_t)&word,
                    sizeof(word), MSG_NOSIGNAL, 0, 0);
    while (n == -EINTR);
    if (n != sizeof(word)) worker_exit(1);
}

__attribute__((used, noinline)) _Noreturn void density_worker_start(const uintptr_t *stack) {
    if (stack[0] != 4) worker_exit(2);
    unsigned id = worker_uint((const char *)stack[2], DENSITY_WORKERS - 1);
    unsigned generation = worker_uint((const char *)stack[3], 1);
    unsigned parent = worker_uint((const char *)stack[4], INT32_MAX);
    if (syscall6(__NR_prctl, PR_SET_PDEATHSIG, SIGKILL, 0, 0, 0, 0) < 0 ||
        syscall6(__NR_getppid, 0, 0, 0, 0, 0, 0) != parent)
        worker_exit(1);
    worker_send(density_reply(0, id, generation));
    for (;;) {
        uint64_t token;
        long n = syscall6(__NR_recvfrom, DENSITY_WORKER_FD, (long)(uintptr_t)&token,
                          sizeof(token), MSG_TRUNC, 0, 0);
        if (n == -EINTR) continue;
        if (n == 0) worker_exit(0);
        if (n != sizeof(token) || token == 0 || token > UINT32_MAX) worker_exit(1);
        worker_send(density_reply(token, id, generation));
    }
}

#else  // benchmark coordinator
#include <errno.h>
#include <inttypes.h>
#include <limits.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern char **environ;
enum { N = DENSITY_WORKERS, FAULTS = 100, RPCS = 50000, RING_SIZE = 64, MASK = (1 << 20) - 1 };
static pid_t children[N];
static bool in_child;
static char worker_path[PATH_MAX];

static _Noreturn void fail(const char *why) {
    fprintf(stderr, "baseline-c: %s\n", why);
    if (in_child) _exit(1);
    exit(1);
}

static void check(int error, const char *what) {
    if (!error) return;
    fprintf(stderr, "baseline-c: %s: %s\n", what, strerror(error));
    if (in_child) _exit(1);
    exit(1);
}

static void syscheck(bool ok, const char *what) {
    if (ok) return;
    int error = errno;
    if (error == 0) fail(what);
    check(error, what);
}

static uint64_t ns(void) {
    struct timespec t;
    syscheck(clock_gettime(CLOCK_MONOTONIC, &t) == 0, "clock_gettime");
    return (uint64_t)t.tv_sec * 1000000000 + (uint64_t)t.tv_nsec;
}

static pid_t wait_child(pid_t pid, int *status) {
    pid_t got;
    do got = waitpid(pid, status, 0); while (got < 0 && errno == EINTR);
    return got;
}

static void cleanup(void) {
    for (unsigned i = 0; i < N; ++i)
        if (children[i] > 0) (void)kill(children[i], SIGKILL);
    for (unsigned i = 0; i < N; ++i)
        if (children[i] > 0) {
            (void)wait_child(children[i], NULL);
            children[i] = 0;
        }
}

static void reap(unsigned id, bool killed) {
    pid_t pid = children[id];
    if (pid <= 0) fail("missing child to reap");
    int status;
    pid_t got = wait_child(pid, &status);
    int error = errno;
    if (got == pid || error == ECHILD) children[id] = 0;
    if (got != pid) check(error, "waitpid");
    if (killed ? !(WIFSIGNALED(status) && WTERMSIG(status) == SIGKILL)
               : !(WIFEXITED(status) && WEXITSTATUS(status) == 0))
        fail("unexpected child exit status");
}

static void child_guard(pid_t parent) {
    in_child = true;
    syscheck(prctl(PR_SET_PDEATHSIG, SIGKILL, 0L, 0L, 0L) == 0, "PR_SET_PDEATHSIG");
    if (getppid() != parent) _exit(1);  // Parent may have died before prctl.
}

static void socket_pair(int fds[2]) {
    syscheck(socketpair(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0, fds) == 0, "socketpair");
}

static void bound_socket(int fd) {
    struct timeval timeout = {.tv_sec = 10};
    syscheck(setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout)) == 0, "SO_RCVTIMEO");
    syscheck(setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout)) == 0, "SO_SNDTIMEO");
}

static void send_word(int fd, uint64_t word) {
    ssize_t n;
    do n = send(fd, &word, sizeof(word), MSG_NOSIGNAL); while (n < 0 && errno == EINTR);
    syscheck(n >= 0, "send");
    if (n != sizeof(word)) fail("short packet write");
}

static bool recv_word(int fd, uint64_t *word) {
    ssize_t n;
    do n = recv(fd, word, sizeof(*word), MSG_TRUNC); while (n < 0 && errno == EINTR);
    syscheck(n >= 0, "recv");
    if (n == 0) return false;
    if (n != sizeof(*word)) fail("incorrect packet length");
    return true;
}

static uint64_t receive(int fd) {
    uint64_t word;
    if (!recv_word(fd, &word)) fail("unexpected endpoint EOF");
    return word;
}

struct footprint { uint64_t pss, rss; };

// Resident userspace mappings only: excludes kernel task and socket memory.
static struct footprint footprint(pid_t pid) {
    char path[64], line[256], unit[8];
    snprintf(path, sizeof(path), "/proc/%ld/smaps_rollup", (long)pid);
    FILE *fp = fopen(path, "re");
    syscheck(fp != NULL, path);
    struct footprint result = {0};
    bool pss = false, rss = false;
    while (fgets(line, sizeof(line), fp)) {
        if (sscanf(line, "Pss: %" SCNu64 " %7s", &result.pss, unit) == 2)
            pss = strcmp(unit, "kB") == 0;
        if (sscanf(line, "Rss: %" SCNu64 " %7s", &result.rss, unit) == 2)
            rss = strcmp(unit, "kB") == 0;
        if (pss && rss) break;
    }
    if (ferror(fp)) fail("read smaps_rollup failed");
    syscheck(fclose(fp) == 0, path);
    if (!pss || !rss || !result.pss || result.pss > result.rss)
        fail("invalid or missing Rss/Pss in smaps_rollup");
    return result;
}

static void print_density(uint64_t launch, uint64_t ping, struct footprint total,
                          struct footprint coordinator) {
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0\n",
           launch, ping, total.pss, total.rss, coordinator.pss, coordinator.rss);
}

// Rendezvous: only one producer can be active per link (one RPC in flight).
struct mailbox {
    pthread_mutex_t mutex;
    pthread_cond_t changed;
    bool full;
    uint64_t word;
};

static void box_init(struct mailbox *box) {
    check(pthread_mutex_init(&box->mutex, NULL), "pthread_mutex_init");
    check(pthread_cond_init(&box->changed, NULL), "pthread_cond_init");
    box->full = false;
}

static void box_destroy(struct mailbox *box) {
    check(pthread_cond_destroy(&box->changed), "pthread_cond_destroy");
    check(pthread_mutex_destroy(&box->mutex), "pthread_mutex_destroy");
}

static void box_send(struct mailbox *box, uint64_t word) {
    check(pthread_mutex_lock(&box->mutex), "pthread_mutex_lock");
    while (box->full)
        check(pthread_cond_wait(&box->changed, &box->mutex), "pthread_cond_wait");
    box->word = word;
    box->full = true;
    check(pthread_cond_signal(&box->changed), "pthread_cond_signal");
    while (box->full)
        check(pthread_cond_wait(&box->changed, &box->mutex), "pthread_cond_wait");
    check(pthread_mutex_unlock(&box->mutex), "pthread_mutex_unlock");
}

static uint64_t box_receive(struct mailbox *box) {
    check(pthread_mutex_lock(&box->mutex), "pthread_mutex_lock");
    while (!box->full)
        check(pthread_cond_wait(&box->changed, &box->mutex), "pthread_cond_wait");
    uint64_t word = box->word;
    box->full = false;
    check(pthread_cond_signal(&box->changed), "pthread_cond_signal");
    check(pthread_mutex_unlock(&box->mutex), "pthread_mutex_unlock");
    return word;
}

static const uint64_t stop = UINT64_MAX;

// Readiness uses token zero; work replies include both endpoint ID and generation.
static uint64_t reply(uint64_t token, unsigned id, unsigned generation) {
    if (token > UINT32_MAX || id >= N || generation > 1) fail("invalid density message");
    return density_reply(token, id, generation);
}

static void expect_reply(uint64_t got, uint64_t token, unsigned id, unsigned generation) {
    if (got != reply(token, id, generation)) fail("wrong readiness ID or density reply");
}

static void locate_worker(void) {
    const char basename[] = "baseline-linux-worker";
    ssize_t n = readlink("/proc/self/exe", worker_path, sizeof(worker_path) - 1);
    syscheck(n >= 0, "readlink /proc/self/exe");
    if ((size_t)n == sizeof(worker_path) - 1) fail("coordinator executable path too long");
    worker_path[n] = '\0';
    char *slash = strrchr(worker_path, '/');
    if (!slash || (size_t)(slash + 1 - worker_path) + sizeof(basename) > sizeof(worker_path))
        fail("cannot locate sibling baseline-linux-worker");
    memcpy(slash + 1, basename, sizeof(basename));
}

static int spawn_worker(unsigned id, unsigned generation) {
    int fds[2];
    socket_pair(fds);
    char id_text[16], generation_text[16], parent_text[16];
    snprintf(id_text, sizeof(id_text), "%u", id);
    snprintf(generation_text, sizeof(generation_text), "%u", generation);
    snprintf(parent_text, sizeof(parent_text), "%ld", (long)getpid());
    char *argv[] = {worker_path, id_text, generation_text, parent_text, NULL};
    posix_spawn_file_actions_t actions;
    check(posix_spawn_file_actions_init(&actions), "spawn actions init");
    // dup2 to itself also clears CLOEXEC in a spawn action; close all unrelated FDs.
    check(posix_spawn_file_actions_adddup2(&actions, fds[1], DENSITY_WORKER_FD), "spawn dup2");
    // If standard FDs were closed on entry, socketpair may have reused them.
    for (unsigned i = 0; i < 2; ++i)
        if (fds[i] < DENSITY_WORKER_FD)
            check(posix_spawn_file_actions_addclose(&actions, fds[i]), "spawn close socket");
    check(posix_spawn_file_actions_addclosefrom_np(&actions, DENSITY_WORKER_FD + 1), "spawn closefrom");
    pid_t pid = 0;
    check(posix_spawn(&pid, worker_path, &actions, NULL, argv, environ), "posix_spawn");
    children[id] = pid;
    check(posix_spawn_file_actions_destroy(&actions), "spawn actions destroy");
    close(fds[1]);
    bound_socket(fds[0]);
    return fds[0];
}

static void process_sweep(const int fds[N], uint64_t token) {
    for (unsigned id = 0; id < N; ++id) send_word(fds[id], token);
    for (unsigned id = 0; id < N; ++id) expect_reply(receive(fds[id]), token, id, 0);
}

struct storm_result { uint64_t elapsed; unsigned recovered, healthy; };

static struct storm_result fault_storm(int fds[N]) {
    enum { HEALTHY_PER_REPLACEMENT = (N - FAULTS) / FAULTS };
    _Static_assert(N - FAULTS == FAULTS * HEALTHY_PER_REPLACEMENT,
                   "storm batches must cover all healthy workers exactly once");
    uint64_t start = ns();
    // Deliver every SIGKILL before any endpoint is revoked, reaped, or replaced.
    for (unsigned id = 0; id < FAULTS; ++id)
        syscheck(kill(children[id], SIGKILL) == 0, "fault injection SIGKILL");
    unsigned healthy = 0, recovered = 0;
    for (unsigned id = 0; id < FAULTS; ++id) {
        unsigned first = FAULTS + id * HEALTHY_PER_REPLACEMENT;
        unsigned end = first + HEALTHY_PER_REPLACEMENT;
        // Send this batch before replacing its corresponding victim; drain it
        // while the replacement's separate health request is in flight.
        for (unsigned peer = first; peer < end; ++peer) send_word(fds[peer], 3);
        syscheck(close(fds[id]) == 0, "close stale worker endpoint");
        reap(id, true);
        fds[id] = spawn_worker(id, 1);
        expect_reply(receive(fds[id]), 0, id, 1);
        send_word(fds[id], 4);
        for (unsigned peer = first; peer < end; ++peer) {
            expect_reply(receive(fds[peer]), 3, peer, 0);
            ++healthy;
        }
        expect_reply(receive(fds[id]), 4, id, 1);
        ++recovered;
    }
    return (struct storm_result){ns() - start, recovered, healthy};
}

static void process_density(bool storm) {
    struct rlimit files;
    syscheck(getrlimit(RLIMIT_NOFILE, &files) == 0, "getrlimit RLIMIT_NOFILE");
    // Three standard streams, N-1 existing endpoints, and one new pair.
    if (files.rlim_cur < N + 4) fail("RLIMIT_NOFILE must be at least 1004");
    locate_worker();
    uint64_t start = ns();
    int *fds = calloc(N, sizeof(*fds));
    syscheck(fds != NULL, "allocate worker descriptors");
    for (unsigned id = 0; id < N; ++id) fds[id] = spawn_worker(id, 0);
    for (unsigned id = 0; id < N; ++id) expect_reply(receive(fds[id]), 0, id, 0);
    uint64_t launch = ns() - start;
    struct footprint coordinator = {0}, total = {0};
    if (!storm) {
        coordinator = total = footprint(getpid());
        for (unsigned id = 0; id < N; ++id) {
            struct footprint worker = footprint(children[id]);
            total.pss += worker.pss;
            total.rss += worker.rss;
        }
    }
    process_sweep(fds, 1);
    struct storm_result recovery = {0};
    uint64_t ping = 0;
    if (storm) {
        recovery = fault_storm(fds);
    } else {
        start = ns();
        process_sweep(fds, 2);
        ping = ns() - start;
    }
    for (unsigned id = 0; id < N; ++id) close(fds[id]);
    for (unsigned id = 0; id < N; ++id) reap(id, false);
    free(fds);
    if (storm)
        printf("%" PRIu64 " %u %u\n", recovery.elapsed, recovery.recovered, recovery.healthy);
    else
        print_density(launch, ping, total, coordinator);
}

struct thread_worker {
    pthread_t thread;
    unsigned id;
    struct mailbox inbox, outbox;
};

static void *thread_worker(void *arg) {
    struct thread_worker *worker = arg;
    box_send(&worker->outbox, reply(0, worker->id, 0));
    for (;;) {
        uint64_t token = box_receive(&worker->inbox);
        if (token == stop) return NULL;
        box_send(&worker->outbox, reply(token, worker->id, 0));
    }
}

static void thread_sweep(struct thread_worker workers[N], uint64_t token) {
    for (unsigned id = 0; id < N; ++id) box_send(&workers[id].inbox, token);
    for (unsigned id = 0; id < N; ++id)
        expect_reply(box_receive(&workers[id].outbox), token, id, 0);
}

static void thread_density(void) {
    uint64_t start = ns();
    struct thread_worker *workers = calloc(N, sizeof(*workers));
    syscheck(workers != NULL, "allocate thread workers");
    pthread_attr_t attr;
    check(pthread_attr_init(&attr), "pthread_attr_init");
    // Use a fixed 64 KiB reservation rather than libc's much larger default.
    // The footprint reports resident pages only, not this reservation.
    check(pthread_attr_setstacksize(&attr, 64 * 1024), "pthread_attr_setstacksize");
    for (unsigned id = 0; id < N; ++id) {
        workers[id].id = id;
        box_init(&workers[id].inbox);
        box_init(&workers[id].outbox);
        check(pthread_create(&workers[id].thread, &attr, thread_worker, &workers[id]), "pthread_create");
    }
    check(pthread_attr_destroy(&attr), "pthread_attr_destroy");
    for (unsigned id = 0; id < N; ++id) expect_reply(box_receive(&workers[id].outbox), 0, id, 0);
    uint64_t launch = ns() - start;
    struct footprint self = footprint(getpid());
    thread_sweep(workers, 1);
    start = ns();
    thread_sweep(workers, 2);
    uint64_t ping = ns() - start;
    for (unsigned id = 0; id < N; ++id) box_send(&workers[id].inbox, stop);
    for (unsigned id = 0; id < N; ++id) {
        check(pthread_join(workers[id].thread, NULL), "pthread_join");
        box_destroy(&workers[id].inbox);
        box_destroy(&workers[id].outbox);
    }
    free(workers);
    print_density(launch, ping, self, self);
}

// The client is the coordinator. The other three stages run in child processes
// or pthreads. Links carry slot indices, not the payload; only one slot is live.
_Static_assert(ATOMIC_INT_LOCK_FREE == 2, "RPC phase must work in shared memory");
enum link { CLIENT_IN, COMPUTE_IN, KV_IN, CLIENT_OUT, LINKS };
enum phase { REQUEST = 1, ROUTED, COMPUTED, DONE };
struct rpc_slot {
    atomic_uint phase;
    uint32_t i, cap, x;
    int64_t response;
};
struct rpc_pipe {
    struct rpc_slot *ring;
    bool processes;
    int fd[LINKS][2];
    struct mailbox box[LINKS];
};

static void rpc_send(struct rpc_pipe *pipe, enum link link, uint64_t index) {
    if (pipe->processes) send_word(pipe->fd[link][0], index);
    else box_send(&pipe->box[link], index);
}

static uint64_t rpc_receive(struct rpc_pipe *pipe, enum link link) {
    return pipe->processes ? receive(pipe->fd[link][1]) : box_receive(&pipe->box[link]);
}

static struct rpc_slot *get_slot(struct rpc_pipe *pipe, uint64_t index, unsigned phase) {
    if (index >= RING_SIZE) fail("invalid RPC ring index");
    struct rpc_slot *slot = &pipe->ring[index];
    if (atomic_load_explicit(&slot->phase, memory_order_acquire) != phase)
        fail("invalid RPC ring phase");
    return slot;
}

static void publish(struct rpc_pipe *pipe, struct rpc_slot *slot, unsigned phase,
                    enum link link, uint64_t index) {
    atomic_store_explicit(&slot->phase, phase, memory_order_release);
    rpc_send(pipe, link, index);
}

static void run_stage(struct rpc_pipe *pipe, enum link stage) {
    uint32_t kv[256] = {0};
    for (;;) {
        uint64_t index = rpc_receive(pipe, stage);
        if (index == stop) {
            if (stage != KV_IN) rpc_send(pipe, stage + 1, stop);
            return;
        }
        if (stage == CLIENT_IN) {
            struct rpc_slot *slot = get_slot(pipe, index, REQUEST);
            if (slot->cap == 17) {
                publish(pipe, slot, ROUTED, COMPUTE_IN, index);
            } else {
                slot->response = -1;
                publish(pipe, slot, DONE, CLIENT_OUT, index);
            }
        } else if (stage == COMPUTE_IN) {
            struct rpc_slot *slot = get_slot(pipe, index, ROUTED);
            uint32_t x = slot->i;
            for (unsigned round = 0; round < 8; ++round) x = (33 * x + 17) & MASK;
            slot->x = x;
            publish(pipe, slot, COMPUTED, KV_IN, index);
        } else {
            struct rpc_slot *slot = get_slot(pipe, index, COMPUTED);
            unsigned key = (slot->i - 1) & 255;
            uint32_t previous = kv[key];
            kv[key] = slot->x;
            slot->response = slot->x + ((int64_t)previous << 20);
            publish(pipe, slot, DONE, CLIENT_OUT, index);
        }
    }
}

struct stage_args { struct rpc_pipe *pipe; enum link stage; };

static void *thread_stage(void *arg) {
    struct stage_args *a = arg;
    run_stage(a->pipe, a->stage);
    return NULL;
}

static void keep_links(struct rpc_pipe *pipe, enum link input, enum link output, bool also_reply) {
    for (enum link link = 0; link < LINKS; ++link) {
        if (link != input) close(pipe->fd[link][1]);
        if (link != output && !(also_reply && link == CLIENT_OUT)) close(pipe->fd[link][0]);
    }
}

// A fork does not honor CLOEXEC. Keep standard streams and exactly the stage's
// protocol links; close inherited launcher FDs even if they were not CLOEXEC.
static void keep_rpc_stage_links(struct rpc_pipe *pipe, enum link stage) {
    int keep[] = {pipe->fd[stage][1], pipe->fd[stage + 1][0], pipe->fd[CLIENT_OUT][0]};
    unsigned count = stage == CLIENT_IN ? 3 : 2;
    for (unsigned i = 1; i < count; ++i) {
        int fd = keep[i];
        unsigned j = i;
        while (j > 0 && keep[j - 1] > fd) {
            keep[j] = keep[j - 1];
            --j;
        }
        keep[j] = fd;
    }
    keep_links(pipe, stage, stage + 1, stage == CLIENT_IN);
    unsigned next = 3;
    for (unsigned i = 0; i < count; ++i) {
        unsigned fd = (unsigned)keep[i];
        if (fd < next) continue;
        if (fd > next) syscheck(close_range(next, fd - 1, 0) == 0, "close_range RPC stage");
        next = fd + 1;
    }
    syscheck(close_range(next, UINT_MAX, 0) == 0, "close_range RPC stage");
}

static void start_rpc_processes(struct rpc_pipe *pipe) {
    for (enum link link = 0; link < LINKS; ++link) socket_pair(pipe->fd[link]);
    pid_t parent = getpid();
    for (enum link stage = CLIENT_IN; stage <= KV_IN; ++stage) {
        pid_t pid = fork();
        syscheck(pid >= 0, "fork RPC stage");
        if (pid == 0) {
            child_guard(parent);
            keep_rpc_stage_links(pipe, stage);
            run_stage(pipe, stage);
            _exit(0);
        }
        children[stage] = pid;
    }
    keep_links(pipe, CLIENT_OUT, CLIENT_IN, false);
    bound_socket(pipe->fd[CLIENT_IN][0]);
    bound_socket(pipe->fd[CLIENT_OUT][1]);
}

static void rpc_prepare(struct rpc_pipe *pipe, unsigned index, unsigned i, unsigned cap) {
    struct rpc_slot *slot = &pipe->ring[index];
    slot->i = i;
    slot->cap = cap;
    atomic_store_explicit(&slot->phase, REQUEST, memory_order_release);
}

static int64_t rpc_response(struct rpc_pipe *pipe, uint64_t got, unsigned expected) {
    if (got != expected) fail("RPC replied with a different slot index");
    return get_slot(pipe, got, DONE)->response;
}

static uint64_t reference_x(unsigned i) {
    // Closed form of the recurrence, independent of the eight-round worker.
    const uint64_t power = 33ULL * 33 * 33 * 33 * 33 * 33 * 33 * 33;
    return (power * i + 17 * ((power - 1) / 32)) & MASK;
}

static int compare_ns(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

struct rpc_result { uint64_t elapsed, p50, p99, sum; };

static struct rpc_result measure_rpc(struct rpc_pipe *pipe) {
    uint64_t *latencies = malloc(RPCS * sizeof(*latencies));
    int64_t *responses = malloc(RPCS * sizeof(*responses));
    syscheck(latencies != NULL && responses != NULL, "allocate RPC samples");
    // Reject at key zero so an erroneous write also fails the first timed read.
    rpc_prepare(pipe, 0, 1, 18);
    rpc_send(pipe, CLIENT_IN, 0);
    if (rpc_response(pipe, rpc_receive(pipe, CLIENT_OUT), 0) != -1)
        fail("RPC cap 18 was not rejected");

    uint64_t end = 0, start = ns();
    for (unsigned i = 1; i <= RPCS; ++i) {
        unsigned index = i % RING_SIZE;
        rpc_prepare(pipe, index, i, 17);
        uint64_t sent = ns();
        rpc_send(pipe, CLIENT_IN, index);
        int64_t response = rpc_response(pipe, rpc_receive(pipe, CLIENT_OUT), index);
        end = ns();
        latencies[i - 1] = end - sent;
        responses[i - 1] = response;
    }
    uint64_t elapsed = end - start, sum = 0;
    for (unsigned i = 1; i <= RPCS; ++i) {
        int64_t response = responses[i - 1];
        uint64_t previous = i > 256 ? reference_x(i - 256) : 0;
        uint64_t expected = reference_x(i) + (previous << 20);
        if (response < 0 || (uint64_t)response != expected) fail("RPC response mismatch");
        sum += (uint64_t)response;
    }
    free(responses);
    qsort(latencies, RPCS, sizeof(*latencies), compare_ns);
    struct rpc_result result = {elapsed, latencies[(50 * RPCS + 99) / 100 - 1],
                                 latencies[(99 * RPCS + 99) / 100 - 1], sum};
    free(latencies);
    return result;
}

static struct rpc_slot *rpc_ring(bool processes) {
    size_t size = RING_SIZE * sizeof(struct rpc_slot);
    int fd = -1;
    int flags = MAP_PRIVATE | MAP_ANONYMOUS;
    if (processes) {
        fd = memfd_create("k4-rpc-ring", MFD_CLOEXEC);
        syscheck(fd >= 0, "memfd_create");
        syscheck(ftruncate(fd, (off_t)size) == 0, "ftruncate RPC ring");
        flags = MAP_SHARED;
    }
    struct rpc_slot *ring = mmap(NULL, size, PROT_READ | PROT_WRITE, flags, fd, 0);
    syscheck(ring != MAP_FAILED, "mmap RPC ring");
    if (fd >= 0) close(fd);
    for (unsigned i = 0; i < RING_SIZE; ++i) atomic_init(&ring[i].phase, 0);
    return ring;
}

static void rpc_pipeline(bool processes) {
    struct rpc_pipe pipe = {.ring = rpc_ring(processes), .processes = processes};
    pthread_t threads[3];
    struct stage_args args[3];
    if (processes) {
        start_rpc_processes(&pipe);
    } else {
        for (enum link link = 0; link < LINKS; ++link) box_init(&pipe.box[link]);
        for (enum link stage = CLIENT_IN; stage <= KV_IN; ++stage) {
            args[stage] = (struct stage_args){&pipe, stage};
            check(pthread_create(&threads[stage], NULL, thread_stage, &args[stage]), "pthread_create RPC");
        }
    }
    struct rpc_result result = measure_rpc(&pipe);
    rpc_send(&pipe, CLIENT_IN, stop);
    if (processes) {
        close(pipe.fd[CLIENT_IN][0]);
        close(pipe.fd[CLIENT_OUT][1]);
        for (unsigned stage = CLIENT_IN; stage <= KV_IN; ++stage) reap(stage, false);
    } else {
        for (unsigned stage = CLIENT_IN; stage <= KV_IN; ++stage)
            check(pthread_join(threads[stage], NULL), "pthread_join RPC");
        for (enum link link = 0; link < LINKS; ++link) box_destroy(&pipe.box[link]);
    }
    syscheck(munmap(pipe.ring, RING_SIZE * sizeof(*pipe.ring)) == 0, "munmap RPC ring");
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 "\n",
           result.elapsed, result.p50, result.p99, result.sum);
}

int main(int argc, char **argv) {
    if (argc != 3 || (strcmp(argv[1], "linux") && strcmp(argv[1], "pthread"))) goto usage;
    bool processes = strcmp(argv[1], "linux") == 0;
    if (atexit(cleanup) != 0) fail("atexit");
    syscheck(signal(SIGCHLD, SIG_DFL) != SIG_ERR, "reset SIGCHLD");
    if (strcmp(argv[2], "density_1000") == 0) {
        if (processes) process_density(false);
        else thread_density();
    } else if (strcmp(argv[2], "rpc_pipeline") == 0) {
        rpc_pipeline(processes);
    } else if (processes && strcmp(argv[2], "fault_storm_100") == 0) {
        process_density(true);
    } else {
        goto usage;
    }
    return 0;
usage:
    fprintf(stderr, "usage: %s linux|pthread density_1000|rpc_pipeline|fault_storm_100 (linux only)\n", argv[0]);
    return 2;
}
#endif
