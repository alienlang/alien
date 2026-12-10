/* Linux comparison baseline: cc -O3 -pthread baseline.c -o baseline-c */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/futex.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum { WORKERS = 4, WINDOW = 64 };
#define STOP UINT32_MAX
#define FUTEX_STOP ((uint32_t)INT32_MAX)

struct result { uint64_t ns, checksum; };
struct endpoint { int rx, tx; };
struct wire {
    struct endpoint client, worker;
    int fds[4], count;
    bool event;
};
enum transport { PIPE, SOCKET, EVENT };

static void fail(const char *message)
{
    fprintf(stderr, "%s\n", message);
    exit(1);
}

static void sysfail(const char *operation)
{
    perror(operation);
    exit(1);
}

static uint64_t now(void)
{
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) < 0)
        sysfail("clock_gettime");
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static void send_word(int fd, uint64_t word, bool event)
{
    word += event; /* eventfd cannot deliver zero; one word is in flight. */
    const unsigned char *buf = (const unsigned char *)&word;
    size_t left = sizeof word;
    while (left) {
        ssize_t n = write(fd, buf, left);
        if (n < 0 && errno == EINTR)
            continue;
        if (n < 0)
            sysfail("write");
        if (!n)
            fail("short write");
        buf += n;
        left -= (size_t)n;
    }
}

static uint64_t recv_word(int fd, bool event)
{
    uint64_t word;
    unsigned char *buf = (unsigned char *)&word;
    size_t left = sizeof word;
    while (left) {
        ssize_t n = read(fd, buf, left);
        if (n < 0 && errno == EINTR)
            continue;
        if (n < 0)
            sysfail("read");
        if (!n)
            fail("unexpected EOF");
        buf += n;
        left -= (size_t)n;
    }
    return word - event;
}

static struct wire open_wire(enum transport transport)
{
    struct wire w = {0};
    switch (transport) {
    case PIPE:
        if (pipe2(w.fds, O_CLOEXEC) < 0 || pipe2(w.fds + 2, O_CLOEXEC) < 0)
            sysfail("pipe2");
        w.client = (struct endpoint){w.fds[2], w.fds[1]};
        w.worker = (struct endpoint){w.fds[0], w.fds[3]};
        w.count = 4;
        break;
    case SOCKET:
        if (socketpair(AF_UNIX, SOCK_STREAM, 0, w.fds) < 0)
            sysfail("socketpair");
        w.client = (struct endpoint){w.fds[0], w.fds[0]};
        w.worker = (struct endpoint){w.fds[1], w.fds[1]};
        w.count = 2;
        break;
    case EVENT:
        w.fds[0] = eventfd(0, 0);
        w.fds[1] = eventfd(0, 0);
        if (w.fds[0] < 0 || w.fds[1] < 0)
            sysfail("eventfd");
        w.client = (struct endpoint){w.fds[1], w.fds[0]};
        w.worker = (struct endpoint){w.fds[0], w.fds[1]};
        w.count = 2;
        w.event = true;
        break;
    }
    return w;
}

struct worker { struct wire wire; bool increment; pthread_t thread; };

static void *worker_loop(void *arg)
{
    struct worker *worker = arg;
    struct endpoint end = worker->wire.worker;
    bool event = worker->wire.event;
    for (;;) {
        uint64_t token = recv_word(end.rx, event);
        if (token == STOP)
            return NULL;
        send_word(end.tx, token + worker->increment, event);
    }
}

static void start_thread(pthread_t *thread, void *(*fn)(void *), void *arg)
{
    int err = pthread_create(thread, NULL, fn, arg);
    if (err) {
        errno = err;
        sysfail("pthread_create");
    }
}

static void join_thread(pthread_t thread)
{
    int err = pthread_join(thread, NULL);
    if (err) {
        errno = err;
        sysfail("pthread_join");
    }
}

static void start_worker(struct worker *worker, enum transport transport, bool increment)
{
    worker->wire = open_wire(transport);
    worker->increment = increment;
    start_thread(&worker->thread, worker_loop, worker);
    send_word(worker->wire.client.tx, 0, worker->wire.event);
    if (recv_word(worker->wire.client.rx, worker->wire.event) != (uint64_t)increment)
        fail("worker readiness mismatch");
}

static void stop_worker(struct worker *worker)
{
    send_word(worker->wire.client.tx, STOP, worker->wire.event);
    join_thread(worker->thread);
    for (int i = 0; i < worker->wire.count; ++i)
        close(worker->wire.fds[i]);
}

static struct result ping(enum transport transport, uint32_t n)
{
    struct worker worker;
    start_worker(&worker, transport, true);
    struct endpoint end = worker.wire.client;
    bool event = worker.wire.event;
    uint64_t token = 0, start = now();
    for (uint32_t i = 0; i < n; ++i) {
        send_word(end.tx, token, event);
        token = recv_word(end.rx, event);
    }
    uint64_t elapsed = now() - start;
    stop_worker(&worker);
    return (struct result){elapsed, token};
}

/* The low bit selects the receiver (odd: worker); the other bits hold the token. */
static uint32_t futex_recv(_Atomic uint32_t *mailbox, uint32_t turn)
{
    for (;;) {
        uint32_t word = atomic_load_explicit(mailbox, memory_order_acquire);
        if ((word & 1) == turn)
            return word >> 1;
        if (syscall(SYS_futex, mailbox, FUTEX_WAIT_PRIVATE, word, NULL, NULL, 0) < 0 &&
            errno != EAGAIN && errno != EINTR)
            sysfail("futex wait");
    }
}

static void futex_send(_Atomic uint32_t *mailbox, uint32_t token, uint32_t turn)
{
    atomic_store_explicit(mailbox, (token << 1) | turn, memory_order_release);
    if (syscall(SYS_futex, mailbox, FUTEX_WAKE_PRIVATE, 1, NULL, NULL, 0) < 0)
        sysfail("futex wake");
}

static void *futex_worker(void *arg)
{
    _Atomic uint32_t *mailbox = arg;
    for (;;) {
        uint32_t token = futex_recv(mailbox, 1);
        if (token == FUTEX_STOP)
            return NULL;
        futex_send(mailbox, token + 1, 0);
    }
}

static struct result futex_ping(uint32_t n)
{
    /* Reserve the sentinel across both turns of the 31-bit token field. */
    if (n >= FUTEX_STOP)
        fail("futex N must be below 2147483647 (reserved stop token)");
    _Atomic uint32_t mailbox = 0;
    pthread_t worker;
    start_thread(&worker, futex_worker, &mailbox);
    futex_send(&mailbox, 0, 1);
    if (futex_recv(&mailbox, 0) != 1)
        fail("futex readiness mismatch");
    uint32_t token = 0;
    uint64_t start = now();
    for (uint32_t i = 0; i < n; ++i) {
        futex_send(&mailbox, token, 1);
        token = futex_recv(&mailbox, 0);
    }
    uint64_t elapsed = now() - start;
    futex_send(&mailbox, FUTEX_STOP, 1);
    join_thread(worker);
    return (struct result){elapsed, token};
}

/* C uses dedicated request and reply pipes per worker. A window fits in each
 * pipe before draining; the collector reads the replies in request order. */
static uint64_t fanout_wave(struct worker workers[WORKERS], uint32_t first, uint32_t count)
{
    uint64_t sum = 0;
    for (uint32_t i = 0; i < count; ++i)
        send_word(workers[i % WORKERS].wire.client.tx, first + i, false);
    for (uint32_t i = 0; i < count; ++i)
        sum += recv_word(workers[i % WORKERS].wire.client.rx, false);
    return sum;
}

static struct result fanout(uint32_t n)
{
    struct worker workers[WORKERS];
    for (int i = 0; i < WORKERS; ++i)
        start_worker(&workers[i], PIPE, false);
    if (fanout_wave(workers, 1, WORKERS * WINDOW) != (WORKERS * WINDOW) * (WORKERS * WINDOW + 1) / 2)
        fail("fanout warm-up mismatch");
    uint64_t sum = 0, start = now();
    for (uint32_t sent = 0; sent < n;) {
        uint32_t count = n - sent;
        if (count > WORKERS * WINDOW)
            count = WORKERS * WINDOW;
        sum += fanout_wave(workers, sent + 1, count);
        sent += count;
    }
    uint64_t elapsed = now() - start;
    for (int i = 0; i < WORKERS; ++i)
        stop_worker(&workers[i]);
    return (struct result){elapsed, sum};
}

struct child { pid_t pid; struct endpoint end; };

static struct child start_child(void)
{
    struct wire wire = open_wire(PIPE);
    pid_t pid = fork();
    if (pid < 0)
        sysfail("fork");
    if (pid == 0) {
        close(wire.client.tx);
        close(wire.client.rx);
        send_word(wire.worker.tx, 1, false);
        _exit(recv_word(wire.worker.rx, false) == 0 ? 0 : 1);
    }
    close(wire.worker.tx);
    close(wire.worker.rx);
    if (recv_word(wire.client.rx, false) != 1)
        fail("child readiness mismatch");
    return (struct child){pid, wire.client};
}

static void finish_child(struct child child, bool crash)
{
    send_word(child.end.tx, crash, false);
    close(child.end.tx);
    close(child.end.rx);
    int status;
    pid_t pid;
    do {
        pid = waitpid(child.pid, &status, 0);
    } while (pid < 0 && errno == EINTR);
    if (pid < 0)
        sysfail("waitpid");
    if (pid != child.pid || !WIFEXITED(status) || WEXITSTATUS(status) != (int)crash)
        fail("unexpected child status");
}

static struct result recover(uint32_t n)
{
    struct child child = start_child();
    finish_child(child, true);
    child = start_child();
    uint64_t completed = 0, start = now();
    for (uint32_t i = 0; i < n; ++i) {
        finish_child(child, true);
        child = start_child();
        /* Both waitpid and the new child's ready word succeeded. */
        ++completed;
    }
    uint64_t elapsed = now() - start;
    finish_child(child, false);
    return (struct result){elapsed, completed};
}

static struct result page(uint32_t n)
{
    long size = sysconf(_SC_PAGESIZE);
    if (size <= 0)
        fail("cannot determine page size");
    uint64_t checksum = 0, start = now();
    for (uint32_t i = 0; i < n; ++i) {
        void *addr = mmap(NULL, (size_t)size, PROT_READ | PROT_WRITE,
                          MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (addr == MAP_FAILED)
            sysfail("mmap");
        *(volatile unsigned char *)addr = 1;
        if (munmap(addr, (size_t)size) < 0)
            sysfail("munmap");
        ++checksum;
    }
    return (struct result){now() - start, checksum};
}

static struct result getpid_syscall(uint32_t n)
{
    uint64_t checksum = 0, start = now();
    for (uint32_t i = 0; i < n; ++i) {
        if (syscall(SYS_getpid) <= 0)
            sysfail("getpid syscall");
        ++checksum;
    }
    return (struct result){now() - start, checksum};
}

int main(int argc, char **argv)
{
    if (argc != 3 || !argv[2][0] || argv[2][strspn(argv[2], "0123456789")])
        fail("usage: baseline-c MODE N (0 <= N <= 2147483647)");
    errno = 0;
    unsigned long count = strtoul(argv[2], NULL, 10);
    if (errno || count > INT32_MAX)
        fail("N out of range");
    uint32_t n = (uint32_t)count;
    struct result result;
    if (!strcmp(argv[1], "pipe")) result = ping(PIPE, n);
    else if (!strcmp(argv[1], "socket")) result = ping(SOCKET, n);
    else if (!strcmp(argv[1], "eventfd")) result = ping(EVENT, n);
    else if (!strcmp(argv[1], "futex")) result = futex_ping(n);
    else if (!strcmp(argv[1], "fanout")) result = fanout(n);
    else if (!strcmp(argv[1], "recover")) result = recover(n);
    else if (!strcmp(argv[1], "page")) result = page(n);
    else if (!strcmp(argv[1], "syscall")) result = getpid_syscall(n);
    else fail("unknown mode: expected pipe, socket, eventfd, futex, fanout, recover, page or syscall");
    uint64_t expected = !strcmp(argv[1], "fanout") ? (uint64_t)n * (n + 1) / 2 : n;
    if (result.checksum != expected)
        fail("checksum mismatch");
    printf("%" PRIu64 " %" PRIu64 "\n", result.ns, result.checksum);
    return 0;
}
