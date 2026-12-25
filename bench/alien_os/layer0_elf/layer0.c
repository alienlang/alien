/* No-IPA C control for the Layer-0 benchmark on little-endian 64-bit Linux.
 * Build with GCC (or aarch64-linux-gnu-gcc):
 *   gcc -O3 -ffreestanding -fno-stack-protector -fno-pie -nostdlib -static -no-pie layer0.c -o layer0-c
 * Clang fallback: replace -no-pie with --target=aarch64-linux-gnu -fuse-ld=lld
 * and -Wl,--no-dynamic-linker.
 * Run: layer0-c {ring|cap|frame|page|syscall} N; stdout: elapsed_ns checksum.
 * The page and syscall modes are separate Linux context rows, not Layer-0 equivalents.
 */
#include <stddef.h>
#include <stdint.h>

/* Keep the same call boundaries as call-leaf. Clang has no noipa attribute. */
#ifdef __clang__
#define LEAF __attribute__((noinline))
#else
#define LEAF __attribute__((noipa))
#endif

typedef uint8_t byte;

/* The layouts match the Typed Alien-S structs in tests/alien_s_os_selftest.aln. */
typedef struct { uint32_t head, tail, mask, dropped; } RingHdr;
typedef struct { uint64_t frame; uint32_t src, dst, cap, len; } Desc;
typedef struct { uint64_t epoch; uint32_t owner; uint16_t kind, state; } Obj;
typedef struct {
    uint64_t object, epoch;
    uint32_t rights, slot_epoch;
    uint16_t kind, flags;
} Cap;
_Static_assert(sizeof(RingHdr) == 16 && sizeof(Desc) == 24, "ring layout");
_Static_assert(sizeof(Obj) == 16 && sizeof(Cap) == 32, "capability layout");
enum { BUFFER_SIZE = sizeof(RingHdr) + 4 * sizeof(Desc) };

/* Copy individual fields to preserve slice alignment and aliasing semantics. */
#define FIELD(T, member) offsetof(T, member)
#define LOAD(W, T) \
    static inline T load##W(const byte *p) { T x; __builtin_memcpy(&x, p, sizeof x); return x; }
#define STORE(W, T, MAX) \
    static inline void store##W(byte *p, uint64_t x) { \
        if (x > (MAX)) __builtin_trap(); \
        T v = (T)x; __builtin_memcpy(p, &v, sizeof v); \
    }
LOAD(16, uint16_t)
LOAD(32, uint32_t)
LOAD(64, uint64_t)
STORE(16, uint16_t, UINT16_MAX)
STORE(32, uint32_t, UINT32_MAX)
static inline void store64(byte *p, uint64_t x) { __builtin_memcpy(p, &x, sizeof x); }

static inline int fits(size_t n, uint64_t off, size_t width) {
    return n >= width && off <= n - width;
}

_Static_assert(sizeof(Obj) == 16 && sizeof(Cap) == 32,
               "shift bounds assume 16-byte Obj and 32-byte Cap entries");

/* Read the authoritative object epoch, returning -1 for an invalid index. */
LEAF int64_t obj_get_epoch(const byte *objs, size_t n, uint64_t id) {
    if (id >= (n >> 4)) return -1;
    uint64_t off = id * sizeof(Obj);
    return (int64_t)load64(objs + off + FIELD(Obj, epoch));
}

/* Mint the same packed slot/object handle and fields as the Alien-S leaf.
 * Reject a missing slot before reading the object; the slot limit need not survive the call.
 */
LEAF int64_t cap_mint(byte *caps, size_t nc, const byte *objs, size_t no,
                      uint64_t slot_obj, uint64_t rights) {
    uint64_t id = slot_obj >> 32;
    uint32_t slot = (uint32_t)slot_obj;
    if (slot >= (nc >> 5)) return -1;
    byte *p = caps + (uint64_t)slot * sizeof(Cap);
    int64_t epoch = obj_get_epoch(objs, no, id);
    if (epoch <= 0) return -1;
    store64(p + FIELD(Cap, object), id);
    store64(p + FIELD(Cap, epoch), (uint64_t)epoch);
    store32(p + FIELD(Cap, rights), rights);
    store32(p + FIELD(Cap, slot_epoch), 1);
    store16(p + FIELD(Cap, kind), 1);
    store16(p + FIELD(Cap, flags), 1);
    return 0;
}

/* Reject dead slots and non-positive epochs before the authoritative lookup.
 * Check rights first so only the slot epoch needs to survive that call.
 */
LEAF int64_t cap_check(const byte *caps, size_t nc, const byte *objs, size_t no,
                       int64_t slot, uint64_t need) {
    if ((uint64_t)slot >= (nc >> 5)) return 0;
    const byte *p = caps + (uint64_t)slot * sizeof(Cap);
    if (!load16(p + FIELD(Cap, flags))) return 0;
    uint64_t epoch = load64(p + FIELD(Cap, epoch));
    if (epoch == 0 || epoch > (uint64_t)INT64_MAX ||
        (load32(p + FIELD(Cap, rights)) & need) != need) return 0;
    uint64_t id = load64(p + FIELD(Cap, object));
    return epoch == (uint64_t)obj_get_epoch(objs, no, id);
}

/* Clear the live bit and saturating-increment the epoch of the specified slot. */
LEAF int64_t cap_revoke_slot(byte *caps, size_t nc, int64_t slot) {
    if ((uint64_t)slot >= (nc >> 5)) return -1;
    byte *p = caps + (uint64_t)slot * sizeof(Cap);
    uint32_t epoch = load32(p + FIELD(Cap, slot_epoch));
    store16(p + FIELD(Cap, flags), 0);
    if (epoch != UINT32_MAX) store32(p + FIELD(Cap, slot_epoch), epoch + 1);
    return 0;
}

/* Use the same wrapping 32-bit cursor distance and full-ring sentinel as Alien-S. */
LEAF int64_t ipc_ring_push(byte *ring, size_t n, uint64_t frame, uint64_t src,
                           uint64_t dst, uint64_t len) {
    if (n < sizeof(RingHdr)) return -1;
    uint32_t head = load32(ring + FIELD(RingHdr, head));
    uint32_t tail = load32(ring + FIELD(RingHdr, tail));
    uint32_t mask = load32(ring + FIELD(RingHdr, mask));
    if ((uint32_t)(tail - head) > mask) return -2;
    uint64_t off = sizeof(RingHdr) + (uint64_t)(tail & mask) * sizeof(Desc);
    if (!fits(n, off, sizeof(Desc))) return -3;
    byte *p = ring + off;
    store64(p + FIELD(Desc, frame), frame);
    store32(p + FIELD(Desc, src), src);
    store32(p + FIELD(Desc, dst), dst);
    store32(p + FIELD(Desc, cap), 0);
    store32(p + FIELD(Desc, len), len);
    store32(ring + FIELD(RingHdr, tail), (uint32_t)(tail + 1));
    return 0;
}

/* Reject empty or corrupt cursor distances without touching descriptor fields. */
LEAF int64_t ipc_ring_pop(byte *ring, size_t n) {
    if (n < sizeof(RingHdr)) return -1;
    uint32_t head = load32(ring + FIELD(RingHdr, head));
    uint32_t tail = load32(ring + FIELD(RingHdr, tail));
    uint32_t mask = load32(ring + FIELD(RingHdr, mask));
    uint32_t used = tail - head;
    if (used == 0 || (uint64_t)used > (uint64_t)mask + 1) return -1;
    uint64_t off = sizeof(RingHdr) + (uint64_t)(head & mask) * sizeof(Desc);
    if (!fits(n, off, sizeof(Desc))) return -3;
    uint64_t frame = load64(ring + off + FIELD(Desc, frame));
    store32(ring + FIELD(RingHdr, head), (uint32_t)(head + 1));
    return (int64_t)frame;
}

/* Allocate the first zero bit across full bitmap words, or return -1. */
LEAF int64_t phys_alloc_frame(byte *bm, size_t n) {
    for (size_t off = 0; fits(n, off, 8); off += 8) {
        uint64_t w = load64(bm + off);
        if (w != UINT64_MAX) {
            unsigned bit = __builtin_ctzll(~w);
            store64(bm + off, w | (UINT64_C(1) << bit));
            return (int64_t)(off * 8 + bit);
        }
    }
    return -1;
}

/* Clear the returned frame in the bitmap, validating its range first. */
LEAF int64_t phys_free_frame(byte *bm, size_t n, int64_t fid) {
    if (fid < 0) return -1;
    uint64_t off = ((uint64_t)fid >> 6) * 8;
    if (!fits(n, off, 8)) return -1;
    store64(bm + off, load64(bm + off) & ~(UINT64_C(1) << (fid & 63)));
    return 0;
}

/* Four primitive operations per dependent, two-ring round-trip. */
LEAF int64_t run_ring(byte *a, size_t na, byte *b, size_t nb, int64_t n) {
    int64_t token = 0;
    while (token < n) {
        if (ipc_ring_push(a, na, (uint64_t)token, 1, 2, 4096) != 0) return -1;
        int64_t got = ipc_ring_pop(a, na);
        if (got != token) return -1;
        if (ipc_ring_push(b, nb, (uint64_t)got + 1, 2, 1, 4096) != 0) return -1;
        token = ipc_ring_pop(b, nb);
        if (token != got + 1) return -1;
    }
    return token;
}

/* Reuse slot 0 for exactly one mint/check/revoke per authorization. */
LEAF int64_t run_cap(byte *caps, size_t nc, const byte *objs, size_t no, int64_t n) {
    int64_t sum = 0;
    while (sum < n) {
        if (cap_mint(caps, nc, objs, no, UINT64_C(1) << 32, 39) != 0) return -1;
        int64_t allowed = cap_check(caps, nc, objs, no, 0, 3);
        if (allowed != 1 || cap_revoke_slot(caps, nc, 0) != 0) return -1;
        sum += allowed;
    }
    return sum;
}

/* Reuse frame 1 for exactly one allocate/free per frame counted. */
LEAF int64_t run_frame(byte *bm, size_t len, int64_t n) {
    int64_t sum = 0;
    while (sum < n) {
        int64_t fid = phys_alloc_frame(bm, len);
        if (fid != 1 || phys_free_frame(bm, len, fid) != 0) return -1;
        sum += fid;
    }
    return sum;
}

/* Use raw Linux syscalls to match Alien's timer and avoid a sysroot. */
#if defined(__x86_64__) && defined(__linux__)
enum { SYS_WRITE = 1, SYS_MMAP = 9, SYS_UNMAP = 11, SYS_GETPID = 39, SYS_EXIT = 60, SYS_CLOCK = 228 };
static inline long sys6(long number, long a, long b, long c, long d, long e, long f) {
    long ret;
    register long r10 __asm__("r10") = d;
    register long r8 __asm__("r8") = e;
    register long r9 __asm__("r9") = f;
    __asm__ volatile("syscall" : "=a"(ret)
                     : "a"(number), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8), "r"(r9)
                     : "rcx", "r11", "cc", "memory");
    return ret;
}
__asm__(".text\n.globl _start\n.type _start,@function\n_start:\n"
        "mov %rsp,%rdi\ncall layer0_entry\n");
#elif defined(__aarch64__) && defined(__linux__)
enum { SYS_WRITE = 64, SYS_EXIT = 93, SYS_CLOCK = 113, SYS_GETPID = 172, SYS_UNMAP = 215, SYS_MMAP = 222 };
static inline long sys6(long number, long a, long b, long c, long d, long e, long f) {
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    register long x3 __asm__("x3") = d;
    register long x4 __asm__("x4") = e;
    register long x5 __asm__("x5") = f;
    register long x8 __asm__("x8") = number;
    __asm__ volatile("svc 0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5), "r"(x8)
                     : "cc", "memory");
    return x0;
}
__asm__(".text\n.globl _start\n.type _start,%function\n_start:\n"
        "mov x0,sp\nbl layer0_entry\n");
#else
#error "Layer-0 C control supports only x86-64 and AArch64 Linux"
#endif

static inline long sys3(long number, long a, long b, long c) {
    return sys6(number, a, b, c, 0, 0, 0);
}

/* Match baseline.c: map one system page, touch one byte, then unmap it. */
LEAF int64_t run_page(int64_t n, long size) {
    enum { PROT_RW = 3, MAP_PRIVATE_ANONYMOUS = 0x22 };
    for (int64_t i = 0; i < n; ++i) {
        long addr = sys6(SYS_MMAP, 0, size, PROT_RW, MAP_PRIVATE_ANONYMOUS, -1, 0);
        if (addr < 0) return -1;
        *(volatile byte *)(uintptr_t)addr = 1;
        if (sys3(SYS_UNMAP, addr, size, 0) != 0) return -1;
    }
    return n;
}

/* Issue an actual getpid syscall each iteration, rather than a libc lookup. */
LEAF int64_t run_syscall(int64_t n) {
    for (int64_t i = 0; i < n; ++i)
        if (sys3(SYS_GETPID, 0, 0, 0) <= 0) return -1;
    return n;
}

/* Keep dispatch outside the hot loops and use the same buffer extents as Alien-S. */
LEAF int64_t run(byte *a, byte *b, int mode, int64_t n, long size) {
    if (mode == 0) return run_ring(a, BUFFER_SIZE, b, BUFFER_SIZE, n);
    if (mode == 1) return run_cap(a, BUFFER_SIZE, b, BUFFER_SIZE, n);
    if (mode == 2) return run_frame(a, BUFFER_SIZE, n);
    if (mode == 3) return run_page(n, size);
    return run_syscall(n);
}

/* Read AT_PAGESZ from the Linux auxiliary vector after the envp terminator. */
static long page_size(const uintptr_t *env) {
    enum { AT_PAGESZ = 6 };
    while (*env) ++env;
    for (const uintptr_t *aux = env + 1; aux[0]; aux += 2)
        if (aux[0] == AT_PAGESZ) return (long)aux[1];
    return -1;
}

typedef struct { int64_t sec, ns; } Timestamp;
static _Alignas(8) byte buf_a[BUFFER_SIZE], buf_b[BUFFER_SIZE];

static int same(const char *s, const char *literal) {
    while (*s == *literal) {
        if (!*s) return 1;
        ++s;
        ++literal;
    }
    return 0;
}

/* Match the primitive count limit in Alien-S; Linux context modes use a smaller limit. */
static int64_t count(const char *s, int mode) {
    if (!*s) return -1;
    int64_t value = 0;
    for (size_t i = 0; s[i]; ++i) {
        unsigned d = (unsigned)(s[i] - '0');
        if ((mode < 3 && i == 10) || d > 9) return -1;
        value = value * 10 + d;
        if (value > (mode < 3 ? UINT32_MAX : INT32_MAX)) return -1;
    }
    return value;
}

static char *decimal(char *end, uint64_t x) {
    do {
        *--end = (char)('0' + x % 10);
        x /= 10;
    } while (x);
    return end;
}

/* Initialize only the selected workload, then time it with CLOCK_MONOTONIC. */
static int sample(const char *name, const char *iterations, const uintptr_t *env) {
    int mode = same(name, "ring") ? 0 : same(name, "cap") ? 1 : same(name, "frame") ? 2 :
               same(name, "page") ? 3 : same(name, "syscall") ? 4 : -1;
    if (mode < 0) return 2;
    int64_t n = count(iterations, mode);
    if (n < 0) return 2;
    long size = mode == 3 ? page_size(env) : 0;
    if (mode == 3 && size <= 0) return 1;
    if (mode == 0) {
        store32(buf_a + FIELD(RingHdr, mask), 3);
        store32(buf_b + FIELD(RingHdr, mask), 3);
    } else if (mode == 1) {
        byte *obj = buf_b + sizeof(Obj);
        store64(obj + FIELD(Obj, epoch), 1);
        store32(obj + FIELD(Obj, owner), 10);
        store16(obj + FIELD(Obj, kind), 2);
        store16(obj + FIELD(Obj, state), 1);
    } else if (mode == 2) {
        store64(buf_a, 1);
    }
    Timestamp begin, end;
    if (sys3(SYS_CLOCK, 1, (long)&begin, 0) != 0) return 1;
    int64_t checksum = run(buf_a, buf_b, mode, n, size);
    if (sys3(SYS_CLOCK, 1, (long)&end, 0) != 0 || checksum != n) return 1;
    int64_t elapsed = (end.sec - begin.sec) * INT64_C(1000000000) + (end.ns - begin.ns);
    if (elapsed < 0) return 1;
    char line[48], *limit = line + sizeof line;
    limit[-1] = '\n';
    char *p = decimal(limit - 1, (uint64_t)checksum);
    *--p = ' ';
    p = decimal(p, (uint64_t)elapsed);
    return sys3(SYS_WRITE, 1, (long)p, limit - p) != limit - p;
}

/* Enter from the Linux initial stack; no libc startup or initialization is needed. */
__attribute__((used)) _Noreturn void layer0_entry(const uintptr_t *stack) {
    int status = stack[0] == 3 ? sample((const char *)stack[2], (const char *)stack[3], stack + 5) : 2;
    (void)sys3(SYS_EXIT, status, 0, 0);
    __builtin_unreachable();
}
