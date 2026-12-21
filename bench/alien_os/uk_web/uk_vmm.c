/* bench/alien_os/uk_web/uk_vmm.c -- Thin /dev/kvm + vhost-net VMM for the pure Typed Alien-S web unikernel.
 *
 * Host boundary shim only: the guest image is 100% Typed Alien-S (uk_guest_*.aln, x86-64-none flat binary).
 * The VMM puts every vCPU straight into 64-bit long mode with KVM_SET_SREGS (identity paging, W^X 4 KiB pages
 * for the first 2 MiB, NX 2 MiB pages above), models one virtio-mmio v2 network device per vCPU in userspace
 * (control plane only), and hands each device's split virtqueues to the in-kernel vhost-net data path backed by
 * one queue of a multi-queue TAP device.  QueueNotify writes are KVM ioeventfds that wake vhost directly, so the
 * steady-state data path never returns to this process.  Guest HLT (the "halt" wake mode) exits here and blocks
 * on the vhost call eventfds of that vCPU's device.
 *
 * Usage: uk_vmm --kernel BIN --entry-off N --cpus N --tap NAME --ip A.B.C.D --mode poll|halt
 *               [--port N] [--busyloop-us N] [--pin C0,...] [--vhost-pin C0,...] [--mac-last N] [--calibrate 0|1]
 *               [--idle-ms N] [--offload 0|1] [--spin-us N] [--steer rr|hash]
 * One VMM per TAP: it sets the TAP's steering program, offloads and link state for the whole device, so it first
 * binds the abstract Unix socket "uk_vmm.if<ifindex>" (keyed by interface index, so alternative names cannot
 * bypass it; scoped to the network namespace, released when the process exits) and refuses to start while another
 * uk_vmm holds it. An orderly stop detaches the vhost backends and closes the TAP queues before exiting.
 * --pin pins vCPU k to C_k; --vhost-pin pins device k's vhost worker to C_k (the worker inherits the affinity of
 * the thread that issues VHOST_SET_OWNER, so device k's prepare thread pins itself to C_k before that call). --calibrate 1 asks
 * the guest to time 64 in-kernel (ioeventfd) and 64 userspace MMIO exits before it reports ready. --idle-ms sets
 * the guest's TCP idle period (default 60000; tests shorten it). --offload 1 (default) offers VIRTIO_NET_F_CSUM,
 * GUEST_CSUM and HOST_TSO4 (the TAP then delivers partially checksummed frames to a guest that took GUEST_CSUM and
 * accepts checksum-offloaded and TSO frames from it); --offload 0 offers only VERSION_1 + MAC. --spin-us sets the
 * halt-mode guest's adaptive idle spin budget before HLT (default 0). QueueNotify ioeventfds are VM-wide KVM
 * objects: the per-vCPU device ownership check covers trapped register accesses, not notifications.
 *
 * Boot: the vhost-net instances, TAP queues, eventfds, ioeventfds and the steering program do not depend on the
 * guest, so a helper thread opens and configures them while the vCPUs are created and the guest builds its KV
 * store; DRIVER_OK then only validates and installs the rings and the negotiated TAP offloads. With several vCPUs
 * the TAP link is held down from right after the first queue attaches (which proves the name is a multi-queue TAP;
 * that queue is then drained) until every queue is attached and the steering program installed (the first
 * DRIVER_OK brings it up; an exit before that restores it), so no frame is queued to the wrong vCPU while queues
 * are still attaching. The shared KV
 * region asks for one transparent huge page so the guest's first touch costs one nested fault, not 40.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/bpf.h>
#include <linux/if_tun.h>
#include <linux/kvm.h>
#include <linux/vhost.h>
#include <net/if.h>
#include <poll.h>
#include <pthread.h>
#include <semaphore.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <stddef.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

/* Guest physical layout (must match uk_guest_layout.aln). */
#define PT_GPA 0x1000ULL
#define STACK_TOP 0x90000ULL
#define STACK_SZ 0x10000ULL
#define CODE_GPA 0x100000ULL
#define CODE_MAX 0x100000ULL
#define SHARED_GPA 0x200000ULL
#define SHARED_LEN 0x200000ULL
#define Q_GPA 0x400000ULL
#define Q_LEN 0x800000ULL
#define MMIO_GPA 0xd0000000ULL
#define MMIO_STRIDE 0x1000ULL
#define MAX_CPUS 8
#define VQ_MAX 256
/* Boot parameter block at offset 0 of each per-vCPU region. */
#define BP_MAGIC 0x4245574b55ULL /* "UKWEB" */
#define BP_STATS 256
#define BP_NSTATS 32
#define BP_STATS2 1408
#define BP_NSTATS2 8
#define BP_SPIN 1328  /* idle spin budget before HLT, TSC cycles (halt mode) */
#define BP_TBOOT 1344 /* guest TSC stamps: entry, KV built, device live, ready */
/* virtio-net feature bits offered to the guest. */
#define F_CSUM (1ULL << 0)
#define F_GUEST_CSUM (1ULL << 1)
#define F_MAC (1ULL << 5)
#define F_HOST_TSO4 (1ULL << 11)
#define F_VERSION_1 (1ULL << 32)
/* Guest-to-VMM event port (32-bit OUT): (code << 8) | vcpu. */
#define EV_PORT 0xea
#define DBG_PORT 0xe9
#define EV_READY 1
#define EV_FATAL 2

#define PTE_P 1ULL
#define PTE_W 2ULL
#define PTE_PWT 8ULL
#define PTE_PCD 16ULL
#define PTE_PS 128ULL
#define PTE_NX (1ULL << 63)

struct vq {
  uint32_t num, ready;
  uint64_t desc, drv, dev;
};

struct vdev {
  uint32_t status, dfsel, gfsel, qsel, configured;
  uint64_t gfeat;
  struct vq q[2];
  int vhost, tap, kick[2], call[2], prepared; /* prepared: joined, under g.tap_lock */
  pthread_t prep;        /* prepares this device's host side while the guest boots */
  pthread_mutex_t lock;  /* serializes this device's register accesses */
};

struct vcpu {
  int fd, idx;
  struct kvm_run *run;
  pthread_t th;
  uint64_t exits_mmio, exits_hlt, exits_io, exits_other, wakes;
  double ready_us, created_us;
  int tsc_khz; /* KVM_GET_TSC_KHZ */
};

static struct {
  int kvm, vm, ncpu, mode, port, pin[MAX_CPUS], npin, vpin[MAX_CPUS], nvpin, busyloop_us, mac_last, calibrate, idle_ms;
  int offload, spin_us, steer_rr, tap_off; /* tap_off: TAP offload flags once the first device is live, else -1 */
  atomic_int link_held;                    /* the TAP link is down by this VMM's choice */
  int link_sock;                           /* AF_INET control socket for the TAP link flags */
  pthread_mutex_t tap_lock;
  uint32_t ip_le;
  uint8_t *mem;
  uint64_t mem_size, entry_off, code_len;
  long run_size;
  const char *kernel, *tap;
  struct vdev dev[MAX_CPUS];
  struct vcpu cpu[MAX_CPUS];
  struct timespec t0;
  double t_kvm_us, t_vhost_us[MAX_CPUS];
  atomic_int stop;
  sem_t created;
  int steering;
} g;

/* Every fatal exit goes through exit_once: the first thread runs exit(code) (and its atexit handler); any other
 * thread that fails meanwhile parks, since a second concurrent exit() is undefined. */
static atomic_int dying;

__attribute__((noreturn)) static void exit_once(int code) {
  if (atomic_exchange(&dying, 1))
    for (;;) pause();
  exit(code);
}

__attribute__((noreturn)) static void die(const char *what) {
  fprintf(stderr, "uk_vmm: %s: %s\n", what, strerror(errno));
  exit_once(1);
}

__attribute__((noreturn)) static void fail(const char *msg) {
  fprintf(stderr, "uk_vmm: %s\n", msg);
  exit_once(1);
}

static double now_us(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)(t.tv_sec - g.t0.tv_sec) * 1e6 + (double)(t.tv_nsec - g.t0.tv_nsec) / 1e3;
}

__attribute__((noreturn)) static void usage(void) {
  fprintf(stderr, "Usage: uk_vmm --kernel BIN --entry-off N --cpus N --tap NAME --ip A.B.C.D --mode poll|halt "
                  "[--port N] [--busyloop-us N] [--pin C0,...] [--vhost-pin C0,...] [--mac-last N] [--calibrate 0|1] "
                  "[--idle-ms N] [--offload 0|1] [--spin-us N] [--steer rr|hash]\n");
  exit(2);
}

/* Strict decimal in [lo, hi]; anything else is a usage error. */
static long parse_num(const char *s, long lo, long hi) {
  char *end = NULL;
  if (!s || !*s || *s == '-' || *s == '+') usage();
  errno = 0;
  long v = strtol(s, &end, 10);
  if (errno || *end || v < lo || v > hi) usage();
  return v;
}

static uint32_t parse_ip(const char *s) {
  unsigned a, b, c, d;
  char tail;
  if (sscanf(s, "%u.%u.%u.%u%c", &a, &b, &c, &d, &tail) != 4 || a > 255 || b > 255 || c > 255 || d > 255) usage();
  return a | (b << 8) | (c << 16) | (d << 24); /* network byte order read as a little-endian u32 */
}

static int parse_pins(const char *s, int *out) {
  char buf[256];
  int n = 0;
  if (strlen(s) >= sizeof(buf)) usage();
  strcpy(buf, s);
  char *save = NULL;
  for (char *t = strtok_r(buf, ",", &save); t; t = strtok_r(NULL, ",", &save)) {
    if (n >= MAX_CPUS) usage();
    out[n++] = (int)parse_num(t, 0, CPU_SETSIZE - 1);
  }
  return n;
}

static void parse_args(int argc, char **argv) {
  int have_entry = 0;
  g.mode = -1;
  g.port = 80;
  g.ncpu = 0;
  g.offload = 1;
  g.steer_rr = 1;
  g.tap_off = -1;
  pthread_mutex_init(&g.tap_lock, NULL);
  for (int i = 1; i < argc; i += 2) {
    const char *k = argv[i], *v = i + 1 < argc ? argv[i + 1] : NULL;
    if (!v) usage();
    if (!strcmp(k, "--kernel") && !g.kernel) g.kernel = v;
    else if (!strcmp(k, "--entry-off") && !have_entry) { g.entry_off = (uint64_t)parse_num(v, 0, CODE_MAX - 1); have_entry = 1; }
    else if (!strcmp(k, "--cpus") && !g.ncpu) g.ncpu = (int)parse_num(v, 1, MAX_CPUS);
    else if (!strcmp(k, "--tap") && !g.tap) { if (strlen(v) >= IFNAMSIZ) usage(); g.tap = v; }
    else if (!strcmp(k, "--ip") && !g.ip_le) g.ip_le = parse_ip(v);
    else if (!strcmp(k, "--mode") && g.mode < 0) {
      if (!strcmp(v, "poll")) g.mode = 0;
      else if (!strcmp(v, "halt")) g.mode = 1;
      else usage();
    } else if (!strcmp(k, "--port")) g.port = (int)parse_num(v, 1, 65535);
    else if (!strcmp(k, "--busyloop-us")) g.busyloop_us = (int)parse_num(v, 0, 1000000);
    else if (!strcmp(k, "--pin") && !g.npin) g.npin = parse_pins(v, g.pin);
    else if (!strcmp(k, "--vhost-pin") && !g.nvpin) g.nvpin = parse_pins(v, g.vpin);
    else if (!strcmp(k, "--calibrate")) g.calibrate = (int)parse_num(v, 0, 1);
    else if (!strcmp(k, "--idle-ms")) g.idle_ms = (int)parse_num(v, 1000, 3600000); /* >= 5x the 200 ms min RTO */
    else if (!strcmp(k, "--mac-last")) g.mac_last = (int)parse_num(v, 0, 255);
    else if (!strcmp(k, "--offload")) g.offload = (int)parse_num(v, 0, 1);
    else if (!strcmp(k, "--spin-us")) g.spin_us = (int)parse_num(v, 0, 1000);
    else if (!strcmp(k, "--steer")) {
      if (!strcmp(v, "rr")) g.steer_rr = 1;
      else if (!strcmp(v, "hash")) g.steer_rr = 0;
      else usage();
    }
    else usage();
  }
  if (!g.kernel || !have_entry || !g.ncpu || !g.tap || !g.ip_le || g.mode < 0) usage();
  if ((g.npin && g.npin != g.ncpu) || (g.nvpin && g.nvpin != g.ncpu)) usage();
}

/* Validate-then-copy the flat guest image into the RX code window. */
static void load_kernel(void) {
  int fd = open(g.kernel, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) die("open kernel");
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > CODE_MAX)
    fail("kernel must be a regular file of 1..1048576 bytes");
  if (g.entry_off >= (uint64_t)st.st_size) fail("entry offset outside the kernel image");
  uint64_t off = 0;
  while (off < (uint64_t)st.st_size) {
    ssize_t n = read(fd, g.mem + CODE_GPA + off, (size_t)st.st_size - off);
    if (n <= 0) die("read kernel");
    off += (uint64_t)n;
  }
  g.code_len = off;
  close(fd);
}

/* Identity page tables: 4 KiB pages for the first 2 MiB (page 0 absent, code RX, the rest RW+NX), RW+NX 2 MiB
 * pages for the remaining RAM, and one uncached RW+NX 2 MiB page over the virtio-mmio window. */
static void build_page_tables(void) {
  uint64_t *pml4 = (uint64_t *)(g.mem + PT_GPA), *pdpt = (uint64_t *)(g.mem + PT_GPA + 0x1000);
  uint64_t *pd0 = (uint64_t *)(g.mem + PT_GPA + 0x2000), *pt0 = (uint64_t *)(g.mem + PT_GPA + 0x3000);
  uint64_t *pd3 = (uint64_t *)(g.mem + PT_GPA + 0x4000);
  memset(pml4, 0, 0x5000);
  pml4[0] = (PT_GPA + 0x1000) | PTE_P | PTE_W;
  pdpt[0] = (PT_GPA + 0x2000) | PTE_P | PTE_W;
  pdpt[3] = (PT_GPA + 0x4000) | PTE_P | PTE_W;
  pd0[0] = (PT_GPA + 0x3000) | PTE_P | PTE_W;
  uint64_t code_end = (CODE_GPA + g.code_len + 0xfff) & ~0xfffULL;
  for (uint64_t j = 1; j < 512; j++) {
    uint64_t pa = j << 12;
    int code = pa >= CODE_GPA && pa < code_end;
    pt0[j] = pa | PTE_P | (code ? 0 : (PTE_W | PTE_NX));
  }
  for (uint64_t i = 1; i < g.mem_size >> 21; i++) pd0[i] = (i << 21) | PTE_P | PTE_W | PTE_PS | PTE_NX;
  pd3[(MMIO_GPA - 0xc0000000ULL) >> 21] = MMIO_GPA | PTE_P | PTE_W | PTE_PS | PTE_NX | PTE_PCD | PTE_PWT;
}

static void set_seg(struct kvm_segment *s, uint16_t sel, uint8_t type, int code) {
  memset(s, 0, sizeof(*s));
  s->base = 0;
  s->limit = 0xffffffff;
  s->selector = sel;
  s->type = type;
  s->present = 1;
  s->s = 1;
  s->g = 1;
  s->l = code ? 1 : 0;
  s->db = code ? 0 : 1;
}

static void setup_cpuid(int fd) {
  static struct kvm_cpuid2 *c; /* supported CPUID, fetched once */
  if (!c) {
    int n = 256;
    c = calloc(1, sizeof(*c) + (size_t)n * sizeof(struct kvm_cpuid_entry2));
    if (!c) fail("oom");
    c->nent = (uint32_t)n;
    if (ioctl(g.kvm, KVM_GET_SUPPORTED_CPUID, c) < 0) die("KVM_GET_SUPPORTED_CPUID");
  }
  if (fd >= 0 && ioctl(fd, KVM_SET_CPUID2, c) < 0) die("KVM_SET_CPUID2");
}

/* Long mode straight from reset: CR0.PE|PG|WP, CR4.PAE, EFER.LME|LMA|NXE; the guest never loads a segment. */
static void setup_vcpu(struct vcpu *v) {
  struct kvm_sregs sr;
  if (ioctl(v->fd, KVM_GET_SREGS, &sr) < 0) die("KVM_GET_SREGS");
  set_seg(&sr.cs, 0x8, 11, 1);
  set_seg(&sr.ds, 0x10, 3, 0);
  sr.es = sr.fs = sr.gs = sr.ss = sr.ds;
  sr.gdt.base = 0;
  sr.gdt.limit = 0;
  sr.idt.base = 0;
  sr.idt.limit = 0; /* any exception triple-faults: reported as a fatal guest trap */
  sr.cr3 = PT_GPA;
  sr.cr4 = 1u << 5;
  sr.cr0 = (1u << 0) | (1u << 1) | (1u << 4) | (1u << 5) | (1u << 16) | (1u << 31);
  sr.efer = (1u << 8) | (1u << 10) | (1u << 11);
  if (ioctl(v->fd, KVM_SET_SREGS, &sr) < 0) die("KVM_SET_SREGS");
  struct kvm_regs r;
  memset(&r, 0, sizeof(r));
  r.rflags = 2;
  r.rip = CODE_GPA + g.entry_off;
  r.rsp = STACK_TOP - (uint64_t)v->idx * STACK_SZ - 8;
  r.rdi = Q_GPA + (uint64_t)v->idx * Q_LEN;
  r.rsi = Q_LEN;
  r.rdx = SHARED_GPA;
  r.rcx = SHARED_LEN;
  r.r8 = MMIO_GPA + (uint64_t)v->idx * MMIO_STRIDE;
  r.r9 = MMIO_STRIDE;
  if (ioctl(v->fd, KVM_SET_REGS, &r) < 0) die("KVM_SET_REGS");
}

static void write_boot_params(int k, int tsc_khz) {
  uint64_t *bp = (uint64_t *)(g.mem + Q_GPA + (uint64_t)k * Q_LEN);
  uint64_t seed = 0;
  if (getrandom(&seed, sizeof(seed), 0) != (ssize_t)sizeof(seed)) die("getrandom");
  bp[0] = BP_MAGIC;
  bp[1] = (uint64_t)k;
  bp[2] = (uint64_t)g.mode;
  bp[3] = (uint64_t)tsc_khz;
  bp[4] = g.ip_le;
  bp[5] = seed;
  bp[6] = Q_GPA + (uint64_t)k * Q_LEN;
  bp[7] = (uint64_t)g.ncpu;
  bp[8] = (uint64_t)g.port;
  bp[71] = (uint64_t)g.calibrate; /* offset 568: calibration request; guest writes results at 576/584 */
  bp[75] = (uint64_t)g.idle_ms;   /* offset 600: TCP idle period in ms (0 = guest default) */
  bp[BP_SPIN / 8] = g.mode == 1 ? (uint64_t)g.spin_us * (uint64_t)tsc_khz / 1000 : 0;
}

/* Sets (up = 1) or clears the TAP's IFF_UP flag through the control socket g.link_sock (opened before the link is
 * first touched); returns 0 or -1. While the link is down the host stack sends nothing to the TAP (a connect
 * fails at once instead of queueing a SYN on whichever queue is attached). */
static int tap_link_try(int up) {
  struct ifreq ifr;
  memset(&ifr, 0, sizeof(ifr));
  strncpy(ifr.ifr_name, g.tap, IFNAMSIZ - 1);
  if (ioctl(g.link_sock, SIOCGIFFLAGS, &ifr) < 0) return -1;
  short want = up ? (short)(ifr.ifr_flags | IFF_UP) : (short)(ifr.ifr_flags & ~IFF_UP);
  if (want == ifr.ifr_flags) return 0;
  ifr.ifr_flags = want;
  return ioctl(g.link_sock, SIOCSIFFLAGS, &ifr) < 0 ? -1 : 0;
}

static void tap_link(int up) {
  if (tap_link_try(up) < 0) die("SIOCSIFFLAGS (TAP link)");
}

/* atexit: a VMM that stops before its first DRIVER_OK brings the TAP link back up (best effort, never fatal). */
static void restore_link(void) {
  if (atomic_load(&g.link_held)) (void)tap_link_try(1);
}

/* Exclusive use of the TAP among uk_vmm processes: bind the abstract Unix socket "uk_vmm.if<ifindex>" (the index
 * is resolved from --tap, alternative names included; kept open for the process lifetime; abstract names live in
 * the network namespace and vanish with the process). */
static void claim_tap(void) {
  unsigned idx = if_nametoindex(g.tap);
  if (idx == 0) die("if_nametoindex (--tap)");
  int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (fd < 0) die("socket (TAP claim)");
  struct sockaddr_un a;
  memset(&a, 0, sizeof(a));
  a.sun_family = AF_UNIX;
  int n = snprintf(a.sun_path + 1, sizeof(a.sun_path) - 1, "uk_vmm.if%u", idx);
  if (n < 0 || (size_t)n >= sizeof(a.sun_path) - 1) fail("TAP name too long");
  if (bind(fd, (struct sockaddr *)&a, (socklen_t)(offsetof(struct sockaddr_un, sun_path) + 1 + (size_t)n)) < 0) {
    if (errno == EADDRINUSE) fail("another uk_vmm is using this TAP");
    die("bind (TAP claim)");
  }
}

/* Discards every frame already queued on TAP queue fd (non-blocking reads until EAGAIN). */
static void drain_queue(int fd) {
  int fl = fcntl(fd, F_GETFL);
  if (fl < 0 || fcntl(fd, F_SETFL, fl | O_NONBLOCK) < 0) die("fcntl (TAP queue)");
  static char buf[65536 + 64];
  while (read(fd, buf, sizeof(buf)) >= 0) {
  }
  if (errno != EAGAIN && errno != EWOULDBLOCK) die("read (draining TAP queue)");
  if (fcntl(fd, F_SETFL, fl) < 0) die("fcntl (TAP queue)");
}

static int open_tap_queue(void) {
  int fd = open("/dev/net/tun", O_RDWR | O_CLOEXEC);
  if (fd < 0) die("open /dev/net/tun");
  struct ifreq ifr;
  memset(&ifr, 0, sizeof(ifr));
  ifr.ifr_flags = IFF_TAP | IFF_NO_PI | IFF_VNET_HDR | IFF_MULTI_QUEUE;
  strncpy(ifr.ifr_name, g.tap, IFNAMSIZ - 1);
  if (ioctl(fd, TUNSETIFF, &ifr) < 0) die("TUNSETIFF");
  int hdr = 12;
  if (ioctl(fd, TUNSETVNETHDRSZ, &hdr) < 0) die("TUNSETVNETHDRSZ");
  if (ioctl(fd, TUNSETOFFLOAD, 0) < 0) die("TUNSETOFFLOAD"); /* until the guest's features are known */
  return fd;
}

/* A virtqueue of device k must lie entirely inside vCPU k's own region with the split-ring alignments. */
static int vq_valid(int k, const struct vq *q) {
  uint64_t n = q->num, lo = Q_GPA + (uint64_t)k * Q_LEN, hi = lo + Q_LEN;
  if (n == 0 || n > VQ_MAX || (n & (n - 1))) return 0;
  if ((q->desc & 15) || (q->drv & 1) || (q->dev & 3)) return 0;
  uint64_t spans[3][2] = {{q->desc, 16 * n}, {q->drv, 6 + 2 * n}, {q->dev, 6 + 8 * n}};
  for (int i = 0; i < 3; i++)
    if (spans[i][0] < lo || spans[i][0] > hi || spans[i][1] > hi - spans[i][0]) return 0;
  for (int i = 0; i < 3; i++)
    for (int j = i + 1; j < 3; j++)
      if (spans[i][0] < spans[j][0] + spans[j][1] && spans[j][0] < spans[i][0] + spans[i][1]) return 0;
  return 1;
}

/* The two queues of one device must not overlap each other either. */
static int vqs_disjoint(const struct vq *a, const struct vq *b) {
  uint64_t sa[3][2] = {{a->desc, 16ULL * a->num}, {a->drv, 6 + 2ULL * a->num}, {a->dev, 6 + 8ULL * a->num}};
  uint64_t sb[3][2] = {{b->desc, 16ULL * b->num}, {b->drv, 6 + 2ULL * b->num}, {b->dev, 6 + 8ULL * b->num}};
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 3; j++)
      if (sa[i][0] < sb[j][0] + sb[j][1] && sb[j][0] < sa[i][0] + sa[i][1]) return 0;
  return 1;
}

static struct bpf_insn insn(uint8_t code, uint8_t dst, uint8_t src, int16_t off, int32_t imm) {
  struct bpf_insn i = {.code = code, .dst_reg = dst, .src_reg = src, .off = off, .imm = imm};
  return i;
}

static int bpf_map(uint32_t type, uint32_t key, uint32_t val, uint32_t max, uint32_t flags) {
  union bpf_attr a;
  memset(&a, 0, sizeof(a));
  a.map_type = type;
  a.key_size = key;
  a.value_size = val;
  a.max_entries = max;
  a.map_flags = flags;
  int fd = (int)syscall(SYS_bpf, BPF_MAP_CREATE, &a, sizeof(a));
  if (fd < 0) die("BPF_MAP_CREATE (TAP steering map)");
  return fd;
}

/* RSS for the multi-queue TAP: a socket-filter eBPF steering program keeps every host-to-guest IPv4 flow
 * (keyed by source address and port; the destination is always the guest's one port) on one queue, so a
 * connection always lands on the same vCPU even after the host rehashes the flow (for example on a TCP
 * retransmission timeout). Non-IPv4 frames such as ARP go to queue 0.
 *   --steer rr (default): a 65,536-slot array indexed by a Fibonacci hash of the flow key (the top 16 bits of
 *     key * 2^64 / golden ratio, which spreads consecutive client ports evenly). The first frame of a flow whose
 *     slot is empty takes the next queue round-robin (atomic fetch-add on a counter) and claims the slot with an
 *     atomic compare-and-swap of (key << 8 | queue + 1); a frame that loses the swap uses the winner's value. A
 *     slot is never cleared, so a flow whose slot holds another key uses the stateless hash below on every
 *     frame. Array lookups and atomics cannot fail transiently, so every frame of a flow takes the same branch
 *     and queue. This balances connections across vCPUs (approximately: a frame that loses a claim race has still
 *     consumed a round-robin turn, and a flow whose slot is taken uses the hash).
 *   --steer hash: queue = hash(saddr, sport) % ncpu, stateless (Wave 1). */
static void set_steering(int tapfd) {
  int slots = -1, ctr = -1;
  if (g.steer_rr) {
    slots = bpf_map(BPF_MAP_TYPE_ARRAY, 4, 8, 65536, 0);
    ctr = bpf_map(BPF_MAP_TYPE_ARRAY, 4, 8, 1, 0);
  }
  const int32_t n = g.ncpu;
  struct bpf_insn rr[] = {
      /* 0 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 6, 1, 0, 0),          /* r6 = skb */
      /* 1 */ insn(BPF_LD | BPF_ABS | BPF_H, 0, 0, 0, 12),            /* r0 = ethertype */
      /* 2 */ insn(BPF_JMP | BPF_JNE | BPF_K, 0, 0, 63, 0x0800),      /* not IPv4: -> 66 (queue 0) */
      /* 3 */ insn(BPF_LD | BPF_ABS | BPF_B, 0, 0, 0, 14),            /* r0 = version/IHL */
      /* 4 */ insn(BPF_ALU64 | BPF_AND | BPF_K, 0, 0, 0, 15),
      /* 5 */ insn(BPF_ALU64 | BPF_LSH | BPF_K, 0, 0, 0, 2),
      /* 6 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 7, 0, 0, 0),          /* r7 = IHL bytes */
      /* 7 */ insn(BPF_LD | BPF_ABS | BPF_W, 0, 0, 0, 26),            /* r0 = saddr */
      /* 8 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 8, 0, 0, 0),
      /* 9 */ insn(BPF_LD | BPF_IND | BPF_H, 0, 7, 0, 14),            /* r0 = TCP source port */
      /* 10 */ insn(BPF_ALU64 | BPF_LSH | BPF_K, 8, 0, 0, 16),
      /* 11 */ insn(BPF_ALU64 | BPF_OR | BPF_X, 8, 0, 0, 0),          /* r8 = flow key (48 bits) */
      /* 12 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 9, 8, 0, 0),
      /* 13 */ insn(BPF_LD | BPF_DW | BPF_IMM, 1, 0, 0, (int32_t)0x7f4a7c15), /* r1 = 2^64 / golden ratio */
      /* 14 */ insn(0, 0, 0, 0, (int32_t)0x9e3779b9),
      /* 15 */ insn(BPF_ALU64 | BPF_MUL | BPF_X, 9, 1, 0, 0),
      /* 16 */ insn(BPF_ALU64 | BPF_RSH | BPF_K, 9, 0, 0, 48),         /* r9 = slot index (Fibonacci hash) */
      /* 17 */ insn(BPF_STX | BPF_MEM | BPF_W, 10, 9, -4, 0),
      /* 18 */ insn(BPF_LD | BPF_DW | BPF_IMM, 1, BPF_PSEUDO_MAP_FD, 0, slots),
      /* 19 */ insn(0, 0, 0, 0, 0),
      /* 20 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 2, 10, 0, 0),
      /* 21 */ insn(BPF_ALU64 | BPF_ADD | BPF_K, 2, 0, 0, -4),
      /* 22 */ insn(BPF_JMP | BPF_CALL, 0, 0, 0, BPF_FUNC_map_lookup_elem),
      /* 23 */ insn(BPF_JMP | BPF_JEQ | BPF_K, 0, 0, 36, 0),          /* (cannot happen) -> 60 hash */
      /* 24 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 9, 0, 0, 0),         /* r9 = slot */
      /* 25 */ insn(BPF_LDX | BPF_MEM | BPF_DW, 1, 9, 0, 0),          /* r1 = slot value */
      /* 26 */ insn(BPF_JMP | BPF_JEQ | BPF_K, 1, 0, 7, 0),           /* empty: -> 34 */
      /* 27 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 2, 1, 0, 0),
      /* 28 */ insn(BPF_ALU64 | BPF_RSH | BPF_K, 2, 0, 0, 8),
      /* 29 */ insn(BPF_JMP | BPF_JNE | BPF_X, 2, 8, 30, 0),          /* another flow's slot: -> 60 hash */
      /* 30 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 0, 1, 0, 0),
      /* 31 */ insn(BPF_ALU64 | BPF_AND | BPF_K, 0, 0, 0, 0xff),
      /* 32 */ insn(BPF_ALU64 | BPF_SUB | BPF_K, 0, 0, 0, 1),         /* this flow's queue */
      /* 33 */ insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
      /* 34 */ insn(BPF_LD | BPF_DW | BPF_IMM, 1, BPF_PSEUDO_MAP_FD, 0, ctr),
      /* 35 */ insn(0, 0, 0, 0, 0),
      /* 36 */ insn(BPF_ST | BPF_MEM | BPF_W, 10, 0, -8, 0),          /* counter index 0 */
      /* 37 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 2, 10, 0, 0),
      /* 38 */ insn(BPF_ALU64 | BPF_ADD | BPF_K, 2, 0, 0, -8),
      /* 39 */ insn(BPF_JMP | BPF_CALL, 0, 0, 0, BPF_FUNC_map_lookup_elem),
      /* 40 */ insn(BPF_JMP | BPF_JEQ | BPF_K, 0, 0, 19, 0),          /* (cannot happen) -> 60 hash */
      /* 41 */ insn(BPF_ALU64 | BPF_MOV | BPF_K, 1, 0, 0, 1),
      /* 42 */ insn(BPF_STX | BPF_ATOMIC | BPF_DW, 0, 1, 0, BPF_ADD | BPF_FETCH), /* r1 = counter++ */
      /* 43 */ insn(BPF_ALU64 | BPF_MOD | BPF_K, 1, 0, 0, n),
      /* 44 */ insn(BPF_ALU64 | BPF_ADD | BPF_K, 1, 0, 0, 1),         /* r1 = queue + 1 */
      /* 45 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 2, 8, 0, 0),
      /* 46 */ insn(BPF_ALU64 | BPF_LSH | BPF_K, 2, 0, 0, 8),
      /* 47 */ insn(BPF_ALU64 | BPF_OR | BPF_X, 2, 1, 0, 0),          /* r2 = key << 8 | queue + 1 */
      /* 48 */ insn(BPF_ALU64 | BPF_MOV | BPF_K, 0, 0, 0, 0),         /* expect an empty slot */
      /* 49 */ insn(BPF_STX | BPF_ATOMIC | BPF_DW, 9, 2, 0, BPF_CMPXCHG), /* r0 = old slot value */
      /* 50 */ insn(BPF_JMP | BPF_JNE | BPF_K, 0, 0, 3, 0),           /* lost the race: -> 54 */
      /* 51 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 0, 1, 0, 0),
      /* 52 */ insn(BPF_ALU64 | BPF_SUB | BPF_K, 0, 0, 0, 1),         /* claimed: this queue */
      /* 53 */ insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
      /* 54 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 2, 0, 0, 0),
      /* 55 */ insn(BPF_ALU64 | BPF_RSH | BPF_K, 2, 0, 0, 8),
      /* 56 */ insn(BPF_JMP | BPF_JNE | BPF_X, 2, 8, 3, 0),           /* the winner is another flow: -> 60 */
      /* 57 */ insn(BPF_ALU64 | BPF_AND | BPF_K, 0, 0, 0, 0xff),
      /* 58 */ insn(BPF_ALU64 | BPF_SUB | BPF_K, 0, 0, 0, 1),         /* the winner's queue for this flow */
      /* 59 */ insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
      /* 60 */ insn(BPF_ALU64 | BPF_MOV | BPF_X, 0, 8, 0, 0),         /* hash(saddr, sport) % n */
      /* 61 */ insn(BPF_ALU64 | BPF_MUL | BPF_K, 0, 0, 0, (int32_t)0x9e3779b1),
      /* 62 */ insn(BPF_ALU64 | BPF_RSH | BPF_K, 0, 0, 0, 16),
      /* 63 */ insn(BPF_ALU64 | BPF_AND | BPF_K, 0, 0, 0, 0xffff),
      /* 64 */ insn(BPF_ALU64 | BPF_MOD | BPF_K, 0, 0, 0, n),
      /* 65 */ insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
      /* 66 */ insn(BPF_ALU64 | BPF_MOV | BPF_K, 0, 0, 0, 0),
      /* 67 */ insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
  };
  struct bpf_insn hash[] = {
      insn(BPF_ALU64 | BPF_MOV | BPF_X, 6, 1, 0, 0),         /* r6 = skb */
      insn(BPF_LD | BPF_ABS | BPF_H, 0, 0, 0, 12),           /* r0 = ethertype */
      insn(BPF_JMP | BPF_JNE | BPF_K, 0, 0, 14, 0x0800),     /* not IPv4: queue 0 */
      insn(BPF_LD | BPF_ABS | BPF_B, 0, 0, 0, 14),           /* r0 = version/IHL */
      insn(BPF_ALU64 | BPF_AND | BPF_K, 0, 0, 0, 15),
      insn(BPF_ALU64 | BPF_LSH | BPF_K, 0, 0, 0, 2),
      insn(BPF_ALU64 | BPF_MOV | BPF_X, 7, 0, 0, 0),         /* r7 = IHL bytes */
      insn(BPF_LD | BPF_ABS | BPF_W, 0, 0, 0, 26),           /* r0 = saddr */
      insn(BPF_ALU64 | BPF_MOV | BPF_X, 8, 0, 0, 0),
      insn(BPF_LD | BPF_IND | BPF_H, 0, 7, 0, 14),           /* r0 = TCP source port */
      insn(BPF_ALU64 | BPF_XOR | BPF_X, 8, 0, 0, 0),
      insn(BPF_ALU64 | BPF_MUL | BPF_K, 8, 0, 0, (int32_t)0x9e3779b1),
      insn(BPF_ALU64 | BPF_RSH | BPF_K, 8, 0, 0, 16),
      insn(BPF_ALU64 | BPF_AND | BPF_K, 8, 0, 0, 0xffff),
      insn(BPF_ALU64 | BPF_MOV | BPF_X, 0, 8, 0, 0),
      insn(BPF_ALU64 | BPF_MOD | BPF_K, 0, 0, 0, n),
      insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
      insn(BPF_ALU64 | BPF_MOV | BPF_K, 0, 0, 0, 0),
      insn(BPF_JMP | BPF_EXIT, 0, 0, 0, 0),
  };
  union bpf_attr a;
  memset(&a, 0, sizeof(a));
  a.prog_type = BPF_PROG_TYPE_SOCKET_FILTER;
  a.insns = (uint64_t)(uintptr_t)(g.steer_rr ? rr : hash);
  a.insn_cnt = g.steer_rr ? sizeof(rr) / sizeof(rr[0]) : sizeof(hash) / sizeof(hash[0]);
  a.license = (uint64_t)(uintptr_t) "GPL";
  static char log[16384];
  a.log_buf = (uint64_t)(uintptr_t)log;
  a.log_size = sizeof(log);
  a.log_level = 1;
  int fd = (int)syscall(SYS_bpf, BPF_PROG_LOAD, &a, sizeof(a));
  if (fd < 0) {
    fprintf(stderr, "uk_vmm: BPF verifier log:\n%s\n", log);
    die("BPF_PROG_LOAD (TAP steering program; multi-vCPU needs unprivileged socket-filter BPF)");
  }
  if (ioctl(tapfd, TUNSETSTEERINGEBPF, &fd) < 0) die("TUNSETSTEERINGEBPF");
  close(fd); /* the TAP holds its own reference (and the program holds the maps) */
  if (slots >= 0) close(slots);
  if (ctr >= 0) close(ctr);
  g.steering = 1;
}

/* Features offered to every device: VERSION_1 + MAC, plus the checksum and TSO offloads unless --offload 0. */
static uint64_t dev_features(void) {
  return F_VERSION_1 | F_MAC | (g.offload ? (F_CSUM | F_GUEST_CSUM | F_HOST_TSO4) : 0);
}

/* A driver's feature set is acceptable when it is offered, keeps VERSION_1 + MAC, and asks for TSO only together
 * with CSUM (virtio 1.x 5.1.3.1). */
static int features_ok(uint64_t f) {
  uint64_t must = F_VERSION_1 | F_MAC;
  return (f & ~dev_features()) == 0 && (f & must) == must && (!(f & F_HOST_TSO4) || (f & F_CSUM));
}

/* Guest-independent part of device k: a vhost-net instance (worker pinned via the owner's affinity) whose memory
 * table covers only vCPU k's region, one TAP queue (offloads off until DRIVER_OK), the call/kick eventfds, the
 * QueueNotify ioeventfds and the busyloop window. Runs on device k's prepare thread. */
static void vhost_prepare(int k) {
  struct vdev *d = &g.dev[k];
  uint64_t want = F_VERSION_1;
  d->vhost = open("/dev/vhost-net", O_RDWR | O_CLOEXEC);
  if (d->vhost < 0) die("open /dev/vhost-net");
  if (g.nvpin) {
    cpu_set_t want_cs;
    CPU_ZERO(&want_cs);
    CPU_SET(g.vpin[k], &want_cs);
    if (pthread_setaffinity_np(pthread_self(), sizeof(want_cs), &want_cs)) fail("pthread_setaffinity_np vhost");
  }
  if (ioctl(d->vhost, VHOST_SET_OWNER) < 0) die("VHOST_SET_OWNER");
  uint64_t f = 0;
  if (ioctl(d->vhost, VHOST_GET_FEATURES, &f) < 0) die("VHOST_GET_FEATURES");
  if (!(f & want)) fail("vhost-net lacks VIRTIO_F_VERSION_1");
  if (ioctl(d->vhost, VHOST_SET_FEATURES, &want) < 0) die("VHOST_SET_FEATURES");
  struct vhost_memory *m = calloc(1, sizeof(*m) + sizeof(struct vhost_memory_region));
  if (!m) fail("oom");
  /* Device DMA reaches only this vCPU's region (rings and buffers), never code, page tables or the KV store. */
  m->nregions = 1;
  m->regions[0].guest_phys_addr = Q_GPA + (uint64_t)k * Q_LEN;
  m->regions[0].memory_size = Q_LEN;
  m->regions[0].userspace_addr = (uint64_t)(uintptr_t)(g.mem + Q_GPA + (uint64_t)k * Q_LEN);
  if (ioctl(d->vhost, VHOST_SET_MEM_TABLE, m) < 0) die("VHOST_SET_MEM_TABLE");
  free(m);
  if (d->tap < 0) d->tap = open_tap_queue(); /* device 0's queue is opened by main */
  if (k == 0) {
    /* One steering program per TAP device, attached via any queue. The TAP outlives this VMM, so a 1-vCPU VMM
     * detaches whatever program an earlier multi-vCPU run left behind. */
    if (g.ncpu > 1) set_steering(d->tap);
    else {
      int none = -1;
      if (ioctl(d->tap, TUNSETSTEERINGEBPF, &none) < 0) die("TUNSETSTEERINGEBPF detach");
    }
  }
  for (unsigned i = 0; i < 2; i++) {
    d->kick[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    d->call[i] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (d->kick[i] < 0 || d->call[i] < 0) die("eventfd");
    struct kvm_ioeventfd io = {.datamatch = i, .addr = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50, .len = 4,
                               .fd = d->kick[i], .flags = KVM_IOEVENTFD_FLAG_DATAMATCH};
    if (ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD");
    struct vhost_vring_file kick = {i, d->kick[i]}, call = {i, d->call[i]};
    if (ioctl(d->vhost, VHOST_SET_VRING_KICK, &kick) < 0) die("VHOST_SET_VRING_KICK");
    if (ioctl(d->vhost, VHOST_SET_VRING_CALL, &call) < 0) die("VHOST_SET_VRING_CALL");
    if (g.busyloop_us) {
      struct vhost_vring_state bl = {i, (unsigned)g.busyloop_us};
      if (ioctl(d->vhost, VHOST_SET_VRING_BUSYLOOP_TIMEOUT, &bl) < 0) die("VHOST_SET_VRING_BUSYLOOP_TIMEOUT");
    }
  }
  if (g.calibrate) {
    /* Calibration-only ioeventfd: QueueNotify value 127 is absorbed in the kernel (an exit, no vhost work). */
    int cal = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    struct kvm_ioeventfd io = {.datamatch = 127, .addr = MMIO_GPA + (uint64_t)k * MMIO_STRIDE + 0x50, .len = 4,
                               .fd = cal, .flags = KVM_IOEVENTFD_FLAG_DATAMATCH};
    if (cal < 0 || ioctl(g.vm, KVM_IOEVENTFD, &io) < 0) die("KVM_IOEVENTFD calibration");
    close(cal); /* KVM keeps its own reference */
  }
}

static void *prepare_main(void *arg) {
  vhost_prepare((int)(intptr_t)arg);
  return NULL;
}

/* DRIVER_OK: validate device k's queues and features, then hand both virtqueues to its prepared vhost-net
 * instance and enable the negotiated TAP offloads (called with the device's lock held). */
static int vhost_start(int k) {
  struct vdev *d = &g.dev[k];
  /* Validate everything the guest controls before touching the host side. */
  if (!vq_valid(k, &d->q[0]) || !vq_valid(k, &d->q[1]) || !vqs_disjoint(&d->q[0], &d->q[1]) || !d->q[0].ready ||
      !d->q[1].ready)
    return -1;
  if (!features_ok(d->gfeat) || !(d->status & 8)) return -1;
  /* TUN_F_CSUM lets the TAP hand the guest partially checksummed frames (NEEDS_CSUM); only with GUEST_CSUM. The
   * setting belongs to the whole TAP, which every device shares, so all devices must agree on GUEST_CSUM, and
   * every prepare thread must be done first (each TAP queue open resets the TAP's offloads to none). With every
   * queue attached and the steering program in place, the first device brings the TAP link up. */
  unsigned off = (d->gfeat & F_GUEST_CSUM) ? TUN_F_CSUM : 0;
  pthread_mutex_lock(&g.tap_lock);
  for (int j = 0; j < g.ncpu; j++)
    if (!g.dev[j].prepared) {
      if (pthread_join(g.dev[j].prep, NULL)) fail("pthread_join prepare");
      g.dev[j].prepared = 1;
    }
  int agree = g.tap_off < 0 || g.tap_off == (int)off;
  if (agree && g.tap_off < 0) {
    if (ioctl(d->tap, TUNSETOFFLOAD, off) < 0) die("TUNSETOFFLOAD");
    g.tap_off = (int)off;
    tap_link(1);
    atomic_store(&g.link_held, 0);
  }
  pthread_mutex_unlock(&g.tap_lock);
  if (!agree) return -1;
  for (unsigned i = 0; i < 2; i++) {
    struct vq *q = &d->q[i];
    struct vhost_vring_state num = {i, q->num}, base = {i, 0};
    struct vhost_vring_addr a = {.index = i,
                                 .desc_user_addr = (uint64_t)(uintptr_t)(g.mem + q->desc),
                                 .used_user_addr = (uint64_t)(uintptr_t)(g.mem + q->dev),
                                 .avail_user_addr = (uint64_t)(uintptr_t)(g.mem + q->drv)};
    struct vhost_vring_file be = {i, d->tap};
    if (ioctl(d->vhost, VHOST_SET_VRING_NUM, &num) < 0) die("VHOST_SET_VRING_NUM");
    if (ioctl(d->vhost, VHOST_SET_VRING_BASE, &base) < 0) die("VHOST_SET_VRING_BASE");
    if (ioctl(d->vhost, VHOST_SET_VRING_ADDR, &a) < 0) die("VHOST_SET_VRING_ADDR");
    if (ioctl(d->vhost, VHOST_NET_SET_BACKEND, &be) < 0) die("VHOST_NET_SET_BACKEND");
  }
  __atomic_store_n(&d->configured, 1, __ATOMIC_RELEASE);
  g.t_vhost_us[k] = now_us();
  return 0;
}

static uint32_t mmio_read(int k, uint64_t off) {
  struct vdev *d = &g.dev[k];
  struct vq *q = d->qsel < 2 ? &d->q[d->qsel] : NULL;
  uint64_t dfeat = dev_features();
  switch (off) {
  case 0x000: return 0x74726976;
  case 0x004: return 2;
  case 0x008: return 1;
  case 0x00c: return 0x414c4e;
  case 0x010: return d->dfsel == 0 ? (uint32_t)dfeat : d->dfsel == 1 ? (uint32_t)(dfeat >> 32) : 0;
  case 0x034: return q ? VQ_MAX : 0;
  case 0x044: return q ? q->ready : 0;
  case 0x060: return 0;
  case 0x070: return d->status;
  case 0x0fc: return 0;
  case 0x100: return 0x00ff5452u; /* MAC 52:54:ff:00:01:<last> (locally administered) */
  case 0x104: return 1u | ((uint32_t)g.mac_last << 8) | (1u << 16); /* one shared MAC for every queue device; status LINK_UP */
  default: return 0;
  }
}

static void mmio_write(int k, uint64_t off, uint32_t v) {
  struct vdev *d = &g.dev[k];
  struct vq *q = d->qsel < 2 ? &d->q[d->qsel] : NULL;
  int live = d->configured;
  switch (off) {
  case 0x014: d->dfsel = v; return;
  case 0x020:
    if (!live && !(d->status & 8) && d->gfsel < 2) d->gfeat = (d->gfeat & ~(0xffffffffULL << (32 * d->gfsel))) | ((uint64_t)v << (32 * d->gfsel));
    return;
  case 0x024: d->gfsel = v; return;
  case 0x030: d->qsel = v; return;
  case 0x038: if (q && !live && !q->ready) q->num = v; return;
  case 0x044: if (q && !live) q->ready = v & 1; return;
  case 0x050: return; /* before DRIVER_OK, or a value no ioeventfd matches (exit calibration) */
  case 0x064: return;
  case 0x070:
    if (v == 0) {
      if (live) fail("guest reset a live device (unsupported)");
      memset(d->q, 0, sizeof(d->q));
      d->status = 0;
      d->gfeat = 0;
      return;
    }
    /* DEVICE_NEEDS_RESET (0x40) is device-owned and sticks until reset; only FAILED (0x80) may still be added. */
    if (d->status & 0x40) { d->status |= v & 0x80u; return; }
    if ((d->status & ~v) != 0 || (v & 0x40)) { d->status |= 0x40; return; } /* bits only grow */
    /* FEATURES_OK needs ACKNOWLEDGE|DRIVER from an earlier write and an acceptable subset of the offer. */
    if ((v & 8) && !(d->status & 8) && ((d->status & 3) != 3 || !features_ok(d->gfeat))) v &= ~8u;
    if ((v & 4) && !live) {
      int prior_ok = (d->status & 8) != 0; /* FEATURES_OK accepted by an earlier write */
      if (!prior_ok) { d->status |= 0x40; return; } /* DRIVER_OK before FEATURES_OK: DEVICE_NEEDS_RESET */
      d->status = v & ~4u;
      if (vhost_start(k) < 0) { d->status |= 0x40; return; }
    }
    d->status = v;
    return;
  case 0x080: if (q && !live && !q->ready) q->desc = (q->desc & ~0xffffffffULL) | v; return;
  case 0x084: if (q && !live && !q->ready) q->desc = (q->desc & 0xffffffffULL) | ((uint64_t)v << 32); return;
  case 0x090: if (q && !live && !q->ready) q->drv = (q->drv & ~0xffffffffULL) | v; return;
  case 0x094: if (q && !live && !q->ready) q->drv = (q->drv & 0xffffffffULL) | ((uint64_t)v << 32); return;
  case 0x0a0: if (q && !live && !q->ready) q->dev = (q->dev & ~0xffffffffULL) | v; return;
  case 0x0a4: if (q && !live && !q->ready) q->dev = (q->dev & 0xffffffffULL) | ((uint64_t)v << 32); return;
  default: return;
  }
}

static void handle_mmio(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint64_t a = r->mmio.phys_addr;
  if (a < MMIO_GPA || a >= MMIO_GPA + (uint64_t)g.ncpu * MMIO_STRIDE || r->mmio.len != 4 || (a & 3)) {
    fprintf(stderr, "uk_vmm: vcpu %d: bad MMIO access gpa=0x%llx len=%u\n", v->idx, (unsigned long long)a, r->mmio.len);
    exit_once(1);
  }
  int k = (int)((a - MMIO_GPA) / MMIO_STRIDE);
  uint64_t off = (a - MMIO_GPA) % MMIO_STRIDE;
  if (k != v->idx) {
    fprintf(stderr, "uk_vmm: vcpu %d: access to device %d's registers\n", v->idx, k);
    exit_once(1);
  }
  pthread_mutex_lock(&g.dev[k].lock);
  if (r->mmio.is_write) {
    uint32_t val;
    memcpy(&val, r->mmio.data, 4);
    mmio_write(k, off, val);
  } else {
    uint32_t val = mmio_read(k, off);
    memcpy(r->mmio.data, &val, 4);
  }
  pthread_mutex_unlock(&g.dev[k].lock);
}

static void handle_io(struct vcpu *v) {
  struct kvm_run *r = v->run;
  uint8_t *p = (uint8_t *)r + r->io.data_offset;
  if (r->io.direction == KVM_EXIT_IO_OUT && r->io.port == DBG_PORT && r->io.size == 1 && r->io.count == 1) {
    fputc(p[0], stderr);
    return;
  }
  if (r->io.direction == KVM_EXIT_IO_OUT && r->io.port == EV_PORT && r->io.size == 4 && r->io.count == 1) {
    uint32_t ev;
    memcpy(&ev, p, 4);
    if ((ev >> 8) == EV_READY) {
      v->ready_us = now_us();
      /* Guest-side phases from its own TSC stamps (entry, KV built or awaited, device live, ready). */
      /* Guest-written stamps are only reported when they are in order; the TSC rate is the host's. */
      const uint64_t *ts = (const uint64_t *)(g.mem + Q_GPA + (uint64_t)v->idx * Q_LEN + BP_TBOOT);
      uint64_t t0 = ts[0], t1 = ts[1], t2 = ts[2], t3 = ts[3];
      int ok = t0 != 0 && t0 <= t1 && t1 <= t2 && t2 <= t3;
      double khz = (double)v->tsc_khz;
      printf("UK_READY vcpu=%d boot_us=%.1f kvm_vm_us=%.1f vcpu_created_us=%.1f vhost_ready_us=%.1f guest_kv_us=%.1f "
             "guest_vnet_us=%.1f guest_net_us=%.1f\n",
             v->idx, v->ready_us, g.t_kvm_us, v->created_us, g.t_vhost_us[v->idx], ok ? (double)(t1 - t0) * 1e3 / khz : -1.0,
             ok ? (double)(t2 - t1) * 1e3 / khz : -1.0, ok ? (double)(t3 - t2) * 1e3 / khz : -1.0);
      fflush(stdout);
      return;
    }
    fprintf(stderr, "uk_vmm: vcpu %d: guest fatal event 0x%x\n", v->idx, ev);
    exit_once(3);
  }
  fprintf(stderr, "uk_vmm: vcpu %d: disallowed port I/O port=0x%x dir=%u size=%u\n", v->idx, r->io.port,
          r->io.direction, r->io.size);
  exit_once(1);
}

__attribute__((noreturn)) static void dump_and_die(struct vcpu *v, const char *why) {
  struct kvm_regs r;
  if (ioctl(v->fd, KVM_GET_REGS, &r) == 0)
    fprintf(stderr, "uk_vmm: vcpu %d: %s rip=0x%llx rsp=0x%llx rax=0x%llx (guest trap: rip-0x%llx in image)\n", v->idx,
            why, (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)r.rax,
            (unsigned long long)(r.rip - CODE_GPA));
  else
    fprintf(stderr, "uk_vmm: vcpu %d: %s\n", v->idx, why);
  exit_once(4);
}

/* Halt-mode wait: block on this vCPU's vhost call eventfds (or a 2 ms timer tick for guest TCP timers). */
static void halt_wait(struct vcpu *v) {
  struct vdev *d = &g.dev[v->idx];
  if (!__atomic_load_n(&d->configured, __ATOMIC_ACQUIRE)) return;
  struct pollfd p[2] = {{d->call[0], POLLIN, 0}, {d->call[1], POLLIN, 0}};
  int n = poll(p, 2, 2);
  if (n > 0) {
    uint64_t x;
    for (int i = 0; i < 2; i++)
      if (p[i].revents & POLLIN) (void)!read(d->call[i], &x, sizeof(x));
    v->wakes++;
  }
}

static void on_sigusr1(int s) { (void)s; }

static void *vcpu_main(void *arg) {
  struct vcpu *v = arg;
  if (g.npin) {
    cpu_set_t cs;
    CPU_ZERO(&cs);
    CPU_SET(g.pin[v->idx], &cs);
    if (pthread_setaffinity_np(pthread_self(), sizeof(cs), &cs)) fail("pthread_setaffinity_np");
  }
  v->fd = ioctl(g.vm, KVM_CREATE_VCPU, v->idx);
  if (v->fd < 0) die("KVM_CREATE_VCPU");
  v->run = mmap(NULL, (size_t)g.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, v->fd, 0);
  if (v->run == MAP_FAILED) die("mmap kvm_run");
  setup_cpuid(v->fd);
  setup_vcpu(v);
  int khz = ioctl(v->fd, KVM_GET_TSC_KHZ, 0);
  if (khz <= 0) die("KVM_GET_TSC_KHZ");
  v->tsc_khz = khz;
  write_boot_params(v->idx, khz);
  v->created_us = now_us();
  if (sem_post(&g.created)) die("sem_post");
  sigset_t un;
  sigemptyset(&un);
  sigaddset(&un, SIGUSR1);
  pthread_sigmask(SIG_UNBLOCK, &un, NULL);
  while (!atomic_load(&g.stop)) {
    if (ioctl(v->fd, KVM_RUN, 0) < 0) {
      if (errno == EINTR) continue;
      die("KVM_RUN");
    }
    switch (v->run->exit_reason) {
    case KVM_EXIT_MMIO: v->exits_mmio++; handle_mmio(v); break;
    case KVM_EXIT_HLT: v->exits_hlt++; halt_wait(v); break;
    case KVM_EXIT_IO: v->exits_io++; handle_io(v); break;
    case KVM_EXIT_INTR: v->exits_other++; break;
    case KVM_EXIT_SHUTDOWN: dump_and_die(v, "triple fault (guest trap or bounds check)");
    case KVM_EXIT_FAIL_ENTRY: dump_and_die(v, "entry failure");
    case KVM_EXIT_INTERNAL_ERROR: dump_and_die(v, "KVM internal error");
    default: v->exits_other++; fprintf(stderr, "uk_vmm: exit reason %u\n", v->run->exit_reason); dump_and_die(v, "unexpected exit");
    }
  }
  return NULL;
}

/* Asks for a transparent huge page behind the 2 MiB-aligned guest range at p: the guest's first touch then
 * maps the whole range with one fault when the host can provide a huge page (whether that fault may reclaim or
 * compact follows the host's THP defrag policy, recorded by the benchmark runner); otherwise it falls back to
 * small pages. */
static void huge_hint(uint8_t *p) { (void)madvise(p, 0x200000, MADV_HUGEPAGE); }

/* Resident guest RAM (pages touched by the guest or the VMM), via mincore. */
static uint64_t resident_kib(void) {
  size_t pages = g.mem_size / 4096;
  unsigned char *vec = malloc(pages);
  if (!vec) return 0;
  if (mincore(g.mem, g.mem_size, vec)) {
    free(vec);
    return 0;
  }
  uint64_t n = 0;
  for (size_t i = 0; i < pages; i++) n += vec[i] & 1;
  free(vec);
  return n * 4;
}

/* First `key` line of a /proc file, in KiB (0 when absent). */
static long proc_kib(const char *path, const char *key) {
  FILE *f = fopen(path, "r");
  char line[256];
  long kb = 0;
  size_t n = strlen(key);
  while (f && fgets(line, sizeof(line), f))
    if (!strncmp(line, key, n)) {
      kb = strtol(line + n, NULL, 10);
      break;
    }
  if (f) fclose(f);
  return kb;
}

static void print_stats(void) {
  static const char *names[BP_NSTATS] = {"rx", "tx", "arp", "http", "conn_open", "conn_close", "rst_tx", "rst_rx",
                                        "drop_csum", "drop_ip", "drop_tcp", "drop_eth", "http_bad", "retx", "halts",
                                        "kicks", "tx_full", "cyc_busy", "polls", "dup_ack", "ooo", "http_404",
                                        "conn_full", "kick_skip", "cyc_http", "cyc_total", "batches", "drop_arp",
                                        "rx_bytes", "tx_bytes", "fin_rx", "timer_scans"};
  static const char *names2[BP_NSTATS2] = {"tso_segs", "tx_csum_off", "rx_csum_off", "gso_drop", "spin_hit",
                                          "spin_miss", "big_full", "tso_bytes"};
  for (int k = 0; k < g.ncpu; k++) {
    uint64_t *st = (uint64_t *)(g.mem + Q_GPA + (uint64_t)k * Q_LEN + BP_STATS);
    struct vcpu *v = &g.cpu[k];
    printf("UK_STATS vcpu=%d exits_mmio=%llu exits_hlt=%llu exits_io=%llu exits_other=%llu wakes=%llu", k,
           (unsigned long long)v->exits_mmio, (unsigned long long)v->exits_hlt, (unsigned long long)v->exits_io,
           (unsigned long long)v->exits_other, (unsigned long long)v->wakes);
    for (int i = 0; i < BP_NSTATS; i++) printf(" %s=%llu", names[i], (unsigned long long)st[i]);
    uint64_t *st2 = (uint64_t *)(g.mem + Q_GPA + (uint64_t)k * Q_LEN + BP_STATS2);
    for (int i = 0; i < BP_NSTATS2; i++) printf(" %s=%llu", names2[i], (unsigned long long)st2[i]);
    printf("\n");
  }
  for (int k = 0; k < g.ncpu && g.calibrate; k++) {
    uint64_t *bp = (uint64_t *)(g.mem + Q_GPA + (uint64_t)k * Q_LEN);
    printf("UK_CAL vcpu=%d kexit_cyc=%llu uexit_cyc=%llu tsc_khz=%llu\n", k, (unsigned long long)bp[72],
           (unsigned long long)bp[73], (unsigned long long)bp[3]);
  }
  printf("UK_MEM guest_ram_kib=%llu guest_resident_kib=%llu vmm_hwm_kib=%ld anon_huge_kib=%ld code_bytes=%llu\n",
         (unsigned long long)(g.mem_size / 1024), (unsigned long long)resident_kib(),
         proc_kib("/proc/self/status", "VmHWM:"), proc_kib("/proc/self/smaps_rollup", "AnonHugePages:"),
         (unsigned long long)g.code_len);
  fflush(stdout);
}

/* Host reference point for the exit costs: mean ns of a trivial Linux syscall (getppid) on this CPU. */
static void host_syscall_ns(void) {
  struct timespec a, b;
  const int n = 200000;
  clock_gettime(CLOCK_MONOTONIC, &a);
  for (int i = 0; i < n; i++) (void)syscall(SYS_getppid);
  clock_gettime(CLOCK_MONOTONIC, &b);
  printf("UK_HOST syscall_ns=%.1f\n", ((double)(b.tv_sec - a.tv_sec) * 1e9 + (double)(b.tv_nsec - a.tv_nsec)) / n);
}

int main(int argc, char **argv) {
  clock_gettime(CLOCK_MONOTONIC, &g.t0);
  parse_args(argc, argv);
  if (g.calibrate) host_syscall_ns();
  sigset_t block;
  sigemptyset(&block);
  sigaddset(&block, SIGTERM);
  sigaddset(&block, SIGINT);
  sigaddset(&block, SIGUSR1);
  pthread_sigmask(SIG_BLOCK, &block, NULL);
  struct sigaction sa;
  memset(&sa, 0, sizeof(sa));
  sa.sa_handler = on_sigusr1;
  sigaction(SIGUSR1, &sa, NULL);

  g.mem_size = Q_GPA + (uint64_t)g.ncpu * Q_LEN;
  g.mem_size = (g.mem_size + 0x1fffff) & ~0x1fffffULL;
  /* 2 MiB-aligned guest RAM so guest-physical 2 MiB frames coincide with host huge-page frames. */
  uint8_t *raw = mmap(NULL, g.mem_size + 0x200000, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE,
                      -1, 0);
  if (raw == MAP_FAILED) die("mmap guest RAM");
  g.mem = (uint8_t *)(((uintptr_t)raw + 0x1fffff) & ~(uintptr_t)0x1fffff);
  madvise(g.mem, g.mem_size, MADV_NOHUGEPAGE);
  /* The shared KV region (built by vCPU 0 at boot, 40 pages) may use one huge page: on this nested host every
   * 4 KiB first touch by the guest is a ~40 us nested page fault. It costs up to 2 MiB of RSS once, so the
   * per-vCPU regions stay on small pages. The process may have inherited PR_SET_THP_DISABLE; failures only cost
   * boot time, so they are ignored. */
  (void)prctl(PR_SET_THP_DISABLE, 0, 0, 0, 0);
  huge_hint(g.mem + SHARED_GPA);
  load_kernel();
  build_page_tables();

  g.kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
  if (g.kvm < 0) { perror("uk_vmm: open /dev/kvm"); return 77; }
  if (ioctl(g.kvm, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) fail("KVM API version mismatch");
  g.vm = ioctl(g.kvm, KVM_CREATE_VM, 0);
  if (g.vm < 0) die("KVM_CREATE_VM");
  struct kvm_userspace_memory_region mr = {.slot = 0, .guest_phys_addr = 0, .memory_size = g.mem_size,
                                           .userspace_addr = (uint64_t)(uintptr_t)g.mem};
  if (ioctl(g.vm, KVM_SET_USER_MEMORY_REGION, &mr) < 0) die("KVM_SET_USER_MEMORY_REGION");
  g.t_kvm_us = now_us();
  for (int k = 0; k < g.ncpu; k++) g.dev[k].vhost = g.dev[k].tap = -1;
  /* Device 0's queue attaches first, which proves the name is a multi-queue TAP before its link is touched. With
   * several queues the link is then held down until every queue is attached and steered (first DRIVER_OK; exit
   * paths restore it), and whatever reached queue 0 before the link went down is discarded, so no frame can wait
   * on a queue that steering would not pick. */
  claim_tap();
  g.dev[0].tap = open_tap_queue();
  g.link_sock = socket(AF_INET, SOCK_DGRAM | SOCK_CLOEXEC, 0);
  if (g.link_sock < 0) die("socket (TAP link)");
  if (g.ncpu > 1) {
    struct ifreq ifr;
    memset(&ifr, 0, sizeof(ifr));
    strncpy(ifr.ifr_name, g.tap, IFNAMSIZ - 1);
    if (ioctl(g.link_sock, SIOCGIFFLAGS, &ifr) < 0) die("SIOCGIFFLAGS");
    if (atexit(restore_link)) fail("atexit");
    if (ifr.ifr_flags & IFF_UP) { /* only a link this VMM takes down is restored on a failed start */
      atomic_store(&g.link_held, 1);
      tap_link(0);
    }
    drain_queue(g.dev[0].tap);
  }
  for (int k = 0; k < g.ncpu; k++) {
    pthread_mutex_init(&g.dev[k].lock, NULL);
    if (pthread_create(&g.dev[k].prep, NULL, prepare_main, (void *)(intptr_t)k)) fail("pthread_create prepare");
  }
  g.run_size = ioctl(g.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
  if (g.run_size <= 0) die("KVM_GET_VCPU_MMAP_SIZE");
  /* Each vCPU is created on its own (pinned) thread, in parallel: KVM_CREATE_VCPU costs over a millisecond here,
   * and vCPU 0 can start building the KV store while the others are still being created. */
  if (sem_init(&g.created, 0, 0)) die("sem_init");
  setup_cpuid(-1);
  for (int k = 0; k < g.ncpu; k++) {
    g.cpu[k].idx = k;
    if (pthread_create(&g.cpu[k].th, NULL, vcpu_main, &g.cpu[k])) fail("pthread_create");
  }
  for (int k = 0; k < g.ncpu; k++)
    while (sem_wait(&g.created)) if (errno != EINTR) die("sem_wait");
  sigset_t wait;
  sigemptyset(&wait);
  sigaddset(&wait, SIGTERM);
  sigaddset(&wait, SIGINT);
  int sig = 0;
  sigwait(&wait, &sig);
  atomic_store(&g.stop, 1);
  for (int k = 0; k < g.ncpu; k++) {
    g.cpu[k].run->immediate_exit = 1;
    pthread_kill(g.cpu[k].th, SIGUSR1);
  }
  for (int k = 0; k < g.ncpu; k++) pthread_join(g.cpu[k].th, NULL);
  /* A stop before some device reached DRIVER_OK leaves its prepare thread unjoined. */
  pthread_mutex_lock(&g.tap_lock);
  for (int k = 0; k < g.ncpu; k++)
    if (!g.dev[k].prepared) {
      pthread_join(g.dev[k].prep, NULL);
      g.dev[k].prepared = 1;
    }
  pthread_mutex_unlock(&g.tap_lock);
  print_stats();
  /* Orderly stop: detach every vhost backend and close the TAP queues while this process still holds the TAP
   * claim, so a successor never sees this VMM's queues attached. */
  for (int k = 0; k < g.ncpu; k++) {
    struct vdev *d = &g.dev[k];
    if (d->vhost >= 0 && d->configured)
      for (unsigned i = 0; i < 2; i++) {
        struct vhost_vring_file be = {i, -1};
        (void)ioctl(d->vhost, VHOST_NET_SET_BACKEND, &be);
      }
    if (d->vhost >= 0) close(d->vhost);
    if (d->tap >= 0) close(d->tap);
  }
  return 0;
}
