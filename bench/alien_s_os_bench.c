/* GCC -O3 reference and shared timing shim for alien_s_os_bench.aln.
 * Preserve the same leaf call boundaries, and use memcpy for unaligned accesses. */
#define _GNU_SOURCE
#include <asm/prctl.h>
#include <elf.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define LEAF __attribute__((noipa))
#define ADDR_MASK UINT64_C(4503599627366400)

typedef struct { uint64_t epoch; uint32_t owner; uint16_t kind, state; } ObjEntry;
typedef struct {
    uint64_t obj, epoch;
    uint32_t rights, slot_epoch;
    uint16_t kind, flags;
} CapSlot;
typedef struct { uint32_t head, tail, mask, dropped; } IpcRingHdr;
typedef struct { uint64_t frame; uint32_t src, dst, slot, len; } IpcDesc;
_Static_assert(sizeof(ObjEntry) == 16 && sizeof(CapSlot) == 32, "cap layout");
_Static_assert(sizeof(IpcRingHdr) == 16 && sizeof(IpcDesc) == 24, "ring layout");

static size_t checked(int64_t len, uint64_t off, size_t span) {
    if (len < (int64_t)span || off > (uint64_t)len - span) abort();
    return off;
}

static uint64_t get64(const unsigned char *p, size_t off) {
    uint64_t v;
    memcpy(&v, p + off, sizeof v);
    return v;
}

static uint32_t get32(const unsigned char *p, size_t off) {
    uint32_t v;
    memcpy(&v, p + off, sizeof v);
    return v;
}

static uint16_t get16(const unsigned char *p, size_t off) {
    uint16_t v;
    memcpy(&v, p + off, sizeof v);
    return v;
}

static void put64(unsigned char *p, size_t off, uint64_t v) {
    memcpy(p + off, &v, sizeof v);
}

static void put32(unsigned char *p, size_t off, uint64_t v) {
    if (v > UINT32_MAX) abort();
    uint32_t narrow = v;
    memcpy(p + off, &narrow, sizeof narrow);
}

static LEAF int64_t phys_alloc_frame(unsigned char *bm, int64_t len) {
    if (len < 8) return -1;
    for (int64_t off = 0; off <= len - 8; off += 8) {
        uint64_t w = get64(bm, off);
        if (w != UINT64_MAX) {
            unsigned bit = __builtin_ctzll(~w);
            put64(bm, off, w | (UINT64_C(1) << bit));
            return (uint64_t)off * 8 + bit;
        }
    }
    return -1;
}

static LEAF int64_t phys_free_frame(unsigned char *bm, int64_t len, int64_t frame) {
    if (frame < 0) return -1;
    int64_t off = (frame >> 6) * 8;
    if (len < 8 || off > len - 8) return -1;
    put64(bm, off, get64(bm, off) & ~(UINT64_C(1) << (frame & 63)));
    return 0;
}

static LEAF uint64_t pte_encode(uint64_t phys, uint64_t flags, uint64_t nx) {
    return (phys & ADDR_MASK) | (flags & 4095) | ((uint64_t)(nx != 0) << 63);
}

static LEAF uint64_t pte_phys(uint64_t pte) { return pte & ADDR_MASK; }

static LEAF uint64_t pte_check(uint64_t pte, uint64_t exec) {
    return (pte & 3) == 3 && !(exec && (pte >> 63));
}

static LEAF int64_t obj_get_epoch(const unsigned char *objs, int64_t len, int64_t id) {
    int64_t off = (uint64_t)id * sizeof(ObjEntry);
    if (id < 0 || len < (int64_t)sizeof(ObjEntry) || off > len - (int64_t)sizeof(ObjEntry)) return -1;
    return get64(objs, checked(len, off, 8));
}

static LEAF int64_t cap_mint(unsigned char *caps, int64_t len, const unsigned char *objs,
                            int64_t olen, uint64_t both, uint64_t rights) {
    int64_t slot = (uint32_t)both;
    uint64_t obj = both >> 32;
    int64_t off = slot * (int64_t)sizeof(CapSlot);
    int64_t ep = obj_get_epoch(objs, olen, obj);
    if (ep < 0 || len < (int64_t)sizeof(CapSlot) || off > len - (int64_t)sizeof(CapSlot)) return -1;
    put64(caps, off, obj);
    put64(caps, off + offsetof(CapSlot, epoch), ep);
    put32(caps, off + offsetof(CapSlot, rights), rights);
    put32(caps, off + offsetof(CapSlot, slot_epoch), 1);
    put32(caps, off + offsetof(CapSlot, kind), 65537);
    return 0;
}

static LEAF uint64_t cap_check(const unsigned char *caps, int64_t len, const unsigned char *objs,
                               int64_t olen, int64_t slot, uint64_t req) {
    int64_t off = (uint64_t)slot * sizeof(CapSlot);
    if (slot < 0 || len < (int64_t)sizeof(CapSlot) || off > len - (int64_t)sizeof(CapSlot)) return 0;
    size_t base = checked(len, off, offsetof(CapSlot, flags) + sizeof(uint16_t));
    if (!get16(caps, base + offsetof(CapSlot, flags))) return 0;
    uint64_t id = get64(caps, base + offsetof(CapSlot, obj));
    uint64_t epoch = get64(caps, base + offsetof(CapSlot, epoch));
    uint64_t cur = obj_get_epoch(objs, olen, id);
    return epoch == cur && (get32(caps, base + offsetof(CapSlot, rights)) & req) == req;
}

static LEAF int64_t cap_revoke_slot(unsigned char *caps, int64_t len, int64_t slot) {
    int64_t off = (uint64_t)slot * sizeof(CapSlot);
    if (slot < 0 || len < (int64_t)sizeof(CapSlot) || off > len - (int64_t)sizeof(CapSlot)) return -1;
    uint32_t epoch;
    uint16_t flags = 0;
    size_t base = checked(len, off, offsetof(CapSlot, flags) + sizeof flags);
    memcpy(&epoch, caps + base + offsetof(CapSlot, slot_epoch), sizeof epoch);
    memcpy(caps + base + offsetof(CapSlot, flags), &flags, sizeof flags);
    if (epoch < UINT32_MAX) put32(caps, base + offsetof(CapSlot, slot_epoch), epoch + 1);
    return 0;
}

static LEAF int64_t ipc_ring_push(unsigned char *ring, int64_t len, int64_t frame,
                                 uint64_t src, uint64_t dst, uint64_t bytes) {
    if (len < (int64_t)sizeof(IpcRingHdr)) return -1;
    uint32_t head = get32(ring, offsetof(IpcRingHdr, head));
    uint32_t tail = get32(ring, offsetof(IpcRingHdr, tail));
    uint32_t mask = get32(ring, offsetof(IpcRingHdr, mask));
    if ((int64_t)tail - head >= (int64_t)mask + 1) return -2;
    int64_t off = sizeof(IpcRingHdr) + (uint64_t)(tail & mask) * sizeof(IpcDesc);
    if (len < (int64_t)sizeof(IpcDesc) || off > len - (int64_t)sizeof(IpcDesc)) return -3;
    put64(ring, off, frame);
    put32(ring, off + offsetof(IpcDesc, src), src);
    put32(ring, off + offsetof(IpcDesc, dst), dst);
    put32(ring, off + offsetof(IpcDesc, slot), 0);
    put32(ring, off + offsetof(IpcDesc, len), bytes);
    put32(ring, offsetof(IpcRingHdr, tail), (uint64_t)tail + 1);
    return 0;
}

static LEAF int64_t ipc_ring_pop(unsigned char *ring, int64_t len) {
    if (len < (int64_t)sizeof(IpcRingHdr)) return -1;
    uint32_t head = get32(ring, offsetof(IpcRingHdr, head));
    uint32_t tail = get32(ring, offsetof(IpcRingHdr, tail));
    if (head == tail) return -1;
    uint32_t mask = get32(ring, offsetof(IpcRingHdr, mask));
    int64_t off = sizeof(IpcRingHdr) + (uint64_t)(head & mask) * sizeof(IpcDesc);
    if (len < (int64_t)sizeof(IpcDesc) || off > len - (int64_t)sizeof(IpcDesc)) return -3;
    uint64_t frame = get64(ring, off);
    put32(ring, offsetof(IpcRingHdr, head), (uint64_t)head + 1);
    return frame;
}

static LEAF uint64_t bench_bitmap(int64_t n, unsigned char *bm, int64_t len) {
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        int64_t f = phys_alloc_frame(bm, len);
        sum += f + phys_free_frame(bm, len, f);
    }
    return sum;
}

static LEAF uint64_t bench_pte(int64_t n, unsigned char *pt, int64_t len) {
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        uint64_t pte = pte_encode((uint64_t)i << 12, 3, i & 2);
        put64(pt, checked(len, (i & 255) * 8, 8), pte);
        uint64_t walked = get64(pt, checked(len, ((i - 1) & 255) * 8, 8));
        uint64_t phys = pte_phys(walked);
        sum += (phys >> 12) + pte_check(walked, i & 1);
    }
    return sum;
}

static LEAF uint64_t bench_caps(int64_t n, unsigned char *caps, int64_t len,
                                const unsigned char *objs, int64_t olen) {
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        uint64_t slot = i & 7;
        int64_t mint = cap_mint(caps, len, objs, olen, (slot << 32) | slot, 39);
        uint64_t check = cap_check(caps, len, objs, olen, slot, 3);
        sum += mint + check + cap_revoke_slot(caps, len, slot);
    }
    return sum;
}

static LEAF uint64_t bench_ipc(int64_t n, unsigned char *ring, int64_t len) {
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; ++i) {
        for (int j = 0; j < 4; ++j) sum += ipc_ring_push(ring, len, i + j, 1, 2, 4096);
        for (int j = 0; j < 4; ++j) sum += ipc_ring_pop(ring, len);
    }
    return sum;
}

typedef uint64_t (*kernel_fn)(int64_t, int64_t, unsigned char *, int64_t, const unsigned char *, int64_t);

static uint64_t reference(int64_t kernel, int64_t n, unsigned char *a, int64_t alen,
                          const unsigned char *b, int64_t blen) {
    switch (kernel) {
    case 0: return bench_bitmap(n, a, alen);
    case 1: return bench_pte(n, a, alen);
    case 2: return bench_caps(n, a, alen, b, blen);
    case 3: return bench_ipc(n, a, alen);
    default: abort();
    }
}

/* The benchmark emitter's text is relocatable, even though its container is a static ELF.
 * Only load trusted output from that emitter, not arbitrary executable files. */
static kernel_fn map_alien(const char *path) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) || st.st_size < (off_t)sizeof(Elf64_Ehdr)) abort();
    Elf64_Ehdr eh;
    if (pread(fd, &eh, sizeof eh, 0) != (ssize_t)sizeof eh || memcmp(eh.e_ident, ELFMAG, SELFMAG) ||
        eh.e_ident[EI_CLASS] != ELFCLASS64 || eh.e_ident[EI_DATA] != ELFDATA2LSB ||
        eh.e_machine != EM_X86_64 || eh.e_phoff != sizeof eh || eh.e_phentsize != sizeof(Elf64_Phdr) ||
        eh.e_phnum != 2) abort();
    Elf64_Phdr ph;
    if (pread(fd, &ph, sizeof ph, eh.e_phoff) != (ssize_t)sizeof ph || ph.p_type != PT_LOAD ||
        ph.p_flags != (PF_R | PF_X) || ph.p_offset != 0 || ph.p_filesz > (uint64_t)st.st_size ||
        eh.e_entry < ph.p_vaddr || eh.e_entry - ph.p_vaddr >= ph.p_filesz) abort();
    unsigned char *base = mmap(NULL, ph.p_filesz, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0);
    close(fd);
    if (base == MAP_FAILED) abort();
    return (kernel_fn)(base + (eh.e_entry - ph.p_vaddr));
}

static int64_t now_ns(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &t)) abort();
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

static int64_t parse(const char *s, int64_t lo, int64_t hi) {
    char *end;
    long long n = strtoll(s, &end, 10);
    if (end == s || *end || n < lo || n > hi) abort();
    return n;
}

static int64_t init(int which, unsigned char *a, unsigned char *b) {
    memset(a, 0, 2048);
    memset(b, 0, 128);
    switch (which) {
    case 0: put64(a, 0, UINT64_MAX); put64(a, 8, 31); return 16;
    case 1: return 2048;
    case 2:
        for (int i = 0; i < 8; ++i) put64(b, i * sizeof(ObjEntry), i + 1);
        return 8 * sizeof(CapSlot);
    case 3: put32(a, offsetof(IpcRingHdr, mask), 7); return sizeof(IpcRingHdr) + 8 * sizeof(IpcDesc);
    default: abort();
    }
}

int main(int argc, char **argv) {
    if (argc != 4) return 2;
    int which = parse(argv[1], 0, 3);
    int64_t n = parse(argv[2], 1, 50000000);
    kernel_fn run = strcmp(argv[3], "c") ? map_alien(argv[3]) : reference;
    /* Alien's x86-64 runtime uses GS, independently of libc's FS-based TLS. */
    _Alignas(64) unsigned char tc[512] = {0}, a[2048], b[128];
    if (syscall(SYS_arch_prctl, ARCH_SET_GS, tc)) abort();
    int64_t len = init(which, a, b);
    /* Identical untimed warm-up, then reset all bytes before timing. */
    run(which, 1024, a, len, b, sizeof b);
    init(which, a, b);
    int64_t start = now_ns();
    uint64_t sum = run(which, n, a, len, b, sizeof b);
    int64_t elapsed = now_ns() - start;
    /* Check the return value and final memory state, outside the timed region. */
    for (int64_t i = 0; i < len; ++i) sum = (sum ^ a[i]) * UINT64_C(1099511628211);
    printf("%" PRId64 " %016" PRIx64 "\n", elapsed, sum);
    return 0;
}
