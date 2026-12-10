/* Host unit tests for vmm_vnet.h virtio-mmio v2 protocol, ring placement, and descriptor validation. */
#define _GNU_SOURCE
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#include "vmm_vnet.h"

#define RAM_SZ 0x40000ull
#define QNUM 8u
#define RX_DESC 0x1000ull
#define RX_AVAIL 0x1400ull
#define RX_USED 0x1800ull
#define TX_DESC 0x2000ull
#define TX_AVAIL 0x2400ull
#define TX_USED 0x2800ull
#define RX_BUF 0x4000ull
#define TX_BUF 0x8000ull

static int g_fail;

#define CHECK(cond, msg)                                                   \
    do {                                                                   \
        if (!(cond)) {                                                     \
            fprintf(stderr, "VNET-UNIT FAIL: %s (line %d)\n", msg, __LINE__); \
            ++g_fail;                                                      \
        }                                                                  \
    } while (0)

static int wr(Vnet *v, uint64_t off, uint32_t val) {
    uint8_t d[4];
    memcpy(d, &val, 4);
    return vnet_mmio(v, off, 1, d, 4);
}
static uint32_t rd(Vnet *v, uint64_t off) {
    uint8_t d[4] = {0};
    vnet_mmio(v, off, 0, d, 4);
    uint32_t val;
    memcpy(&val, d, 4);
    return val;
}
static void put_desc(uint8_t *ram, uint64_t base, uint32_t idx, uint64_t addr, uint32_t len, uint16_t flags,
                     uint16_t next) {
    uint8_t *d = ram + base + 16ull * idx;
    memcpy(d, &addr, 8);
    memcpy(d + 8, &len, 4);
    memcpy(d + 12, &flags, 2);
    memcpy(d + 14, &next, 2);
}
static void post_avail(uint8_t *ram, uint64_t avail, uint16_t slot, uint16_t head, uint16_t idx) {
    memcpy(ram + avail + 4 + 2ull * (slot % QNUM), &head, 2);
    __atomic_store_n((uint16_t *)(ram + avail + 2), idx, __ATOMIC_RELEASE);
}
/* Negotiates features and readies both queues with rings at `base` + the shared ring offsets (no DRIVER_OK). */
static void bring_up_queues(Vnet *v, uint64_t base) {
    CHECK(wr(v, VM_STATUS, VNET_S_ACK) == 0, "status ACK");
    CHECK(wr(v, VM_STATUS, VNET_S_ACK | VNET_S_DRIVER) == 0, "status DRIVER");
    CHECK(wr(v, VM_DRV_FEAT_SEL, 0) == 0 && wr(v, VM_DRV_FEAT, 32) == 0, "feat lo");
    CHECK(wr(v, VM_DRV_FEAT_SEL, 1) == 0 && wr(v, VM_DRV_FEAT, 9) == 0, "feat hi");
    CHECK(wr(v, VM_STATUS, VNET_S_FEAT_READY) == 0, "status FEATURES_OK");
    CHECK(rd(v, VM_STATUS) == VNET_S_FEAT_READY, "FEATURES_OK accepted");
    CHECK(wr(v, VM_QUEUE_SEL, 0) == 0 && wr(v, VM_QUEUE_NUM, QNUM) == 0, "q0 num");
    CHECK(wr(v, VM_QUEUE_DESC, base + RX_DESC) == 0 && wr(v, VM_QUEUE_DRIVER, base + RX_AVAIL) == 0 &&
              wr(v, VM_QUEUE_DEVICE, base + RX_USED) == 0 && wr(v, VM_QUEUE_READY, 1) == 0,
          "q0 ready");
    CHECK(wr(v, VM_QUEUE_SEL, 1) == 0 && wr(v, VM_QUEUE_NUM, QNUM) == 0, "q1 num");
    CHECK(wr(v, VM_QUEUE_DESC, base + TX_DESC) == 0 && wr(v, VM_QUEUE_DRIVER, base + TX_AVAIL) == 0 &&
              wr(v, VM_QUEUE_DEVICE, base + TX_USED) == 0 && wr(v, VM_QUEUE_READY, 1) == 0,
          "q1 ready");
}
static void setup_live_at(Vnet *v, uint8_t *ram, uint32_t base, int fd) {
    memset(ram, 0, RAM_SZ);
    vnet_init_dev(v, ram, base, RAM_SZ, fd, 0);
    bring_up_queues(v, base);
    CHECK(wr(v, VM_STATUS, VNET_S_LIVE) == 0, "status DRIVER_OK");
}
static void setup_live(Vnet *v, uint8_t *ram, int fd) { setup_live_at(v, ram, 0, fd); }

static void test_status_and_queues(uint8_t *ram, int fd) {
    Vnet v;
    memset(ram, 0, RAM_SZ);
    vnet_init_dev(&v, ram, 0, RAM_SZ, fd, 0);
    /* Status protocol rejections. */
    CHECK(wr(&v, VM_STATUS, VNET_S_DRIVER) < 0, "DRIVER without ACK rejected");
    CHECK(wr(&v, VM_STATUS, VNET_S_DRIVER_OK) < 0, "DRIVER_OK without FEATURES_OK rejected");
    CHECK(wr(&v, VM_STATUS, 0x100u) < 0, "reserved status bit rejected");
    CHECK(wr(&v, VM_STATUS, VNET_S_ACK) == 0, "ACK ok");
    CHECK(wr(&v, VM_STATUS, VNET_S_ACK | VNET_S_DRIVER) == 0, "ACK|DRIVER ok");
    CHECK(wr(&v, VM_STATUS, VNET_S_ACK) < 0, "clearing status bit rejected");
    /* FEATURES_OK without VERSION_1 must clear bit 3. */
    CHECK(wr(&v, VM_STATUS, VNET_S_FEAT_READY) == 0, "FEATURES_OK without VERSION_1 writes");
    CHECK((rd(&v, VM_STATUS) & VNET_S_FEATURES_OK) == 0, "FEATURES_OK cleared without VERSION_1");
    /* Queue ready before FEATURES_OK must fail. */
    CHECK(wr(&v, VM_QUEUE_SEL, 0) == 0 && wr(&v, VM_QUEUE_NUM, QNUM) == 0, "q0 num before feat");
    CHECK(wr(&v, VM_QUEUE_DESC, RX_DESC) == 0 && wr(&v, VM_QUEUE_DRIVER, RX_AVAIL) == 0 &&
              wr(&v, VM_QUEUE_DEVICE, RX_USED) == 0 && wr(&v, VM_QUEUE_READY, 1) < 0,
          "q0 ready before FEATURES_OK rejected");
    /* Negotiate VERSION_1 and test ring overlap / invalid QueueReady values / register locking / cursor reset. */
    CHECK(wr(&v, VM_DRV_FEAT_SEL, 1) == 0 && wr(&v, VM_DRV_FEAT, 3) == 0, "stage proposed features");
    CHECK(wr(&v, VM_STATUS, VNET_S_FEAT_READY) == 0 && rd(&v, VM_STATUS) == (VNET_S_ACK | VNET_S_DRIVER),
          "unoffered features clear FEATURES_OK");
    CHECK(wr(&v, VM_STATUS, 0) == 0 && wr(&v, VM_STATUS, VNET_S_ACK | VNET_S_DRIVER) == 0,
          "reset after feature refusal");
    CHECK(wr(&v, VM_DRV_FEAT_SEL, 1) == 0 && wr(&v, VM_DRV_FEAT, 1) == 0, "set VERSION_1");
    CHECK(wr(&v, VM_STATUS, VNET_S_LIVE) < 0, "FEATURES_OK and DRIVER_OK cannot be combined");
    CHECK(wr(&v, VM_STATUS, VNET_S_FEAT_READY) == 0 && rd(&v, VM_STATUS) == VNET_S_FEAT_READY, "FEATURES_OK ok");
    CHECK(wr(&v, VM_STATUS, VNET_S_LIVE) < 0, "DRIVER_OK before queues rejected");
    CHECK(wr(&v, VM_QUEUE_NUM, QNUM) == 0 && wr(&v, VM_QUEUE_DESC, RX_DESC) == 0 &&
              wr(&v, VM_QUEUE_DEVICE, RX_USED) == 0, "q0 addresses after reset");
    CHECK(wr(&v, VM_DRV_FEAT_SEL, 0) == 0 && wr(&v, VM_DRV_FEAT, 32) < 0, "VM_DRV_FEAT rejected after FEATURES_OK");
    CHECK(wr(&v, VM_QUEUE_READY, 2) < 0 && wr(&v, VM_QUEUE_READY, 3) < 0, "invalid QueueReady values rejected");
    /* Overlapping desc/avail on q0 rejected. */
    CHECK(wr(&v, VM_QUEUE_DRIVER, RX_DESC + 16) == 0 && wr(&v, VM_QUEUE_READY, 1) < 0, "overlapping q0 rings rejected");
    CHECK(wr(&v, VM_QUEUE_DRIVER, RX_AVAIL) == 0 && wr(&v, VM_QUEUE_READY, 1) == 0, "disjoint q0 ready");
    /* Queue register mutations and redundant READY=1 while ready == 1 must be rejected. */
    CHECK(wr(&v, VM_QUEUE_NUM, QNUM) < 0, "VM_QUEUE_NUM rejected while ready");
    CHECK(wr(&v, VM_QUEUE_DESC, RX_DESC) < 0, "VM_QUEUE_DESC rejected while ready");
    CHECK(wr(&v, VM_QUEUE_DRIVER, RX_AVAIL) < 0, "VM_QUEUE_DRIVER rejected while ready");
    CHECK(wr(&v, VM_QUEUE_DEVICE, RX_USED) < 0, "VM_QUEUE_DEVICE rejected while ready");
    CHECK(wr(&v, VM_QUEUE_READY, 1) < 0, "redundant QueueReady=1 rejected while already ready");
    /* Queue 1 overlapping queue 0 rings rejected. */
    CHECK(wr(&v, VM_QUEUE_SEL, 1) == 0 && wr(&v, VM_QUEUE_NUM, QNUM) == 0, "q1 sel");
    CHECK(wr(&v, VM_QUEUE_DESC, RX_USED) == 0 && wr(&v, VM_QUEUE_DRIVER, TX_AVAIL) == 0 &&
              wr(&v, VM_QUEUE_DEVICE, TX_USED) == 0 && wr(&v, VM_QUEUE_READY, 1) < 0,
          "q1 overlapping q0 rejected");
    CHECK(wr(&v, VM_QUEUE_DESC, TX_DESC) == 0 && wr(&v, VM_QUEUE_READY, 1) == 0, "disjoint q1 ready");
    /* Toggling QueueReady 1 -> 0 -> 1 resets last_avail and used_idx. */
    v.q[1].last_avail = 5;
    v.q[1].used_idx = 5;
    CHECK(wr(&v, VM_QUEUE_READY, 0) == 0 && v.q[1].last_avail == 0 && v.q[1].used_idx == 0, "QueueReady=0 resets cursors");
    v.q[1].last_avail = 3;
    v.q[1].used_idx = 3;
    CHECK(wr(&v, VM_QUEUE_READY, 1) == 0 && v.q[1].last_avail == 0 && v.q[1].used_idx == 0, "QueueReady=1 resets cursors");
    CHECK(wr(&v, VM_QUEUE_NOTIFY, 2) < 0, "invalid QueueNotify queue rejected");
    pthread_mutex_destroy(&v.lock);
}

static void test_tx_backpressure(uint8_t *ram) {
    int bp[2];
    CHECK(socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, bp) == 0, "backpressure socketpair");
    int small = 4096;
    setsockopt(bp[0], SOL_SOCKET, SO_SNDBUF, &small, sizeof small);
    setsockopt(bp[1], SOL_SOCKET, SO_RCVBUF, &small, sizeof small);
    uint8_t filler[1400];
    memset(filler, 0x33, sizeof filler);
    int filled = 0;
    while (filled < 4096) {
        ssize_t r = send(bp[0], filler, sizeof filler, MSG_DONTWAIT);
        if (r < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) break;
        if (r <= 0) break;
        ++filled;
    }
    CHECK(filled > 0, "socketpair filled to trigger EAGAIN");
    Vnet v;
    setup_live(&v, ram, bp[0]);
    memset(ram + TX_BUF, 0, VIRTIO_NET_HDR_SIZE);
    memset(ram + TX_BUF + VIRTIO_NET_HDR_SIZE, 0xcd, 60);
    put_desc(ram, TX_DESC, 0, TX_BUF, VIRTIO_NET_HDR_SIZE + 60, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    /* Backpressure must leave device healthy (!broken), flag tx_pending, and keep last_avail untouched. */
    CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && !atomic_load(&v.broken), "TX backpressure does not break device");
    CHECK(atomic_load(&v.tx_pending) == 1, "TX backpressure sets tx_pending");
    CHECK(v.tx_frames == 0 && v.q[1].last_avail == 0, "TX backpressure keeps descriptor queued");
    /* Drain peer socket and simulate rx_thread POLLOUT retry (no second QueueNotify). */
    uint8_t sink[1600];
    for (int i = 0; i < filled; ++i) CHECK(recv(bp[1], sink, sizeof sink, MSG_DONTWAIT) == (ssize_t)sizeof filler, "drain filler");
    CHECK(vnet_tx_drain(&v) == 1 && !atomic_load(&v.broken), "POLLOUT TX retry after drain succeeds");
    CHECK(atomic_load(&v.tx_pending) == 0, "POLLOUT TX retry clears tx_pending");
    CHECK(v.tx_frames == 1 && v.q[1].last_avail == 1, "TX retry advances counters");
    CHECK(recv(bp[1], sink, sizeof sink, MSG_DONTWAIT) == 60 && sink[0] == 0xcd && sink[59] == 0xcd,
          "TX retry delivered intact frame");
    /* Verify QueueReady=0 on q1 clears tx_pending. */
    atomic_store(&v.tx_pending, 1);
    CHECK(wr(&v, VM_QUEUE_SEL, 1) == 0 && wr(&v, VM_QUEUE_READY, 0) == 0 && atomic_load(&v.tx_pending) == 0,
          "QueueReady=0 on q1 clears tx_pending");
    pthread_mutex_destroy(&v.lock);
    close(bp[0]);
    close(bp[1]);
}

static void test_tx_descriptors(uint8_t *ram, int dev_fd, int peer_fd) {
    Vnet v;
    /* Valid 2-descriptor chained TX: 12-byte hdr + 60-byte frame. */
    setup_live(&v, ram, dev_fd);
    memset(ram + TX_BUF, 0, VIRTIO_NET_HDR_SIZE);
    memset(ram + TX_BUF + 64, 0xab, 60);
    put_desc(ram, TX_DESC, 0, TX_BUF, VIRTIO_NET_HDR_SIZE, VNET_DESC_NEXT, 1);
    put_desc(ram, TX_DESC, 1, TX_BUF + 64, 60, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && !atomic_load(&v.broken) && v.tx_frames == 1, "valid chained TX succeeds");
    uint8_t got[128];
    CHECK(recv(peer_fd, got, sizeof got, MSG_DONTWAIT) == 60 && got[0] == 0xab && got[59] == 0xab, "chained TX bytes match");
    pthread_mutex_destroy(&v.lock);

    /* Zero-length TX descriptor rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, 0, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "zero-len TX descriptor rejected");
    pthread_mutex_destroy(&v.lock);

    /* Oversized TX descriptor (> 1526) rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, VIRTIO_NET_HDR_SIZE + VNET_FRAME_MAX + 1, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "oversized TX descriptor rejected");
    pthread_mutex_destroy(&v.lock);

    /* Oversized chained TX (> 1526 total) rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, 1000, VNET_DESC_NEXT, 1);
    put_desc(ram, TX_DESC, 1, TX_BUF + 1000, 600, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "oversized chained TX rejected");
    pthread_mutex_destroy(&v.lock);

    /* Cyclic TX descriptor chain (self-loop and 2-node cycle) rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, 16, VNET_DESC_NEXT, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "self-loop TX chain rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, 16, VNET_DESC_NEXT, 1);
    put_desc(ram, TX_DESC, 1, TX_BUF + 16, 16, VNET_DESC_NEXT, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "2-node cyclic TX chain rejected");
    pthread_mutex_destroy(&v.lock);

    /* Invalid TX flags (WRITE, INDIRECT, reserved) rejected. */
    static const uint16_t bad_flags[] = {VNET_DESC_WRITE, 4u, 0x80u};
    for (size_t i = 0; i < sizeof bad_flags / sizeof bad_flags[0]; ++i) {
        setup_live(&v, ram, dev_fd);
        put_desc(ram, TX_DESC, 0, TX_BUF, 64, bad_flags[i], 0);
        post_avail(ram, TX_AVAIL, 0, 0, 1);
        wr(&v, VM_QUEUE_NOTIFY, 1);
        CHECK(atomic_load(&v.broken), "invalid TX descriptor flags rejected");
        pthread_mutex_destroy(&v.lock);
    }

    /* TX descriptor GPA out of RAM and overlapping rings rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, RAM_SZ - 16, 64, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "OOB TX GPA rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_DESC, 64, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "TX overlapping ring rejected");
    pthread_mutex_destroy(&v.lock);

    /* TX runt frame (< 26 bytes), non-zero virtio_net_hdr flags, and runaway avail idx rejected. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, TX_DESC, 0, TX_BUF, 25, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "runt TX frame rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    ram[TX_BUF] = 1; /* VIRTIO_NET_HDR_F_NEEDS_CSUM unnegotiated */
    put_desc(ram, TX_DESC, 0, TX_BUF, 64, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "unnegotiated virtio_net_hdr flags rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    post_avail(ram, TX_AVAIL, 0, 0, QNUM + 1);
    wr(&v, VM_QUEUE_NOTIFY, 1);
    CHECK(atomic_load(&v.broken), "runaway TX avail index rejected");
    pthread_mutex_destroy(&v.lock);
}

static void test_rx_descriptors(uint8_t *ram, int dev_fd) {
    Vnet v;
    uint8_t frame[60];
    memset(frame, 0x55, sizeof frame);

    /* Valid RX delivery. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RX_BUF, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 1 && !atomic_load(&v.broken), "valid RX succeeds");
    pthread_mutex_destroy(&v.lock);

    /* Empty (n == 0) and oversize (> VNET_FRAME_MAX) RX frames drop explicitly (-1) without breaking or wedging. */
    uint8_t big[VNET_FRAME_MAX + 8];
    memset(big, 0x77, sizeof big);
    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RX_BUF, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, 0) == -1 && !atomic_load(&v.broken) &&
              __atomic_load_n(&v.rx_drops, __ATOMIC_RELAXED) == 1 && v.q[0].last_avail == 0,
          "empty RX frame drops cleanly (-1)");
    CHECK(vnet_rx_deliver(&v, big, VNET_FRAME_MAX + 1) == -1 && !atomic_load(&v.broken) &&
              __atomic_load_n(&v.rx_drops, __ATOMIC_RELAXED) == 2 && v.q[0].last_avail == 0,
          "oversize RX frame drops cleanly (-1)");
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 1 && !atomic_load(&v.broken) && v.rx_frames == 1,
          "valid RX succeeds after dropped invalid frames");
    pthread_mutex_destroy(&v.lock);

    /* RX bad flags: missing WRITE, chained NEXT|WRITE, INDIRECT|WRITE, reserved bit. */
    static const uint16_t bad_rx_flags[] = {0u, VNET_DESC_WRITE | VNET_DESC_NEXT, VNET_DESC_WRITE | 4u, 0x82u};
    for (size_t i = 0; i < sizeof bad_rx_flags / sizeof bad_rx_flags[0]; ++i) {
        setup_live(&v, ram, dev_fd);
        put_desc(ram, RX_DESC, 0, RX_BUF, 2048, bad_rx_flags[i], 0);
        post_avail(ram, RX_AVAIL, 0, 0, 1);
        CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "bad RX flags rejected");
        pthread_mutex_destroy(&v.lock);
    }

    /* RX buffer too small, zero-len, OOB GPA, overlapping rings, bad head idx, runaway avail idx. */
    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RX_BUF, VIRTIO_NET_HDR_SIZE + sizeof frame - 1, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "undersized RX buffer rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RX_BUF, 0, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "zero-len RX buffer rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RAM_SZ - 16, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "OOB RX buffer rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    put_desc(ram, RX_DESC, 0, RX_USED, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "RX overlapping ring rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    post_avail(ram, RX_AVAIL, 0, QNUM, 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "RX bad head index rejected");
    pthread_mutex_destroy(&v.lock);

    setup_live(&v, ram, dev_fd);
    post_avail(ram, RX_AVAIL, 0, 0, QNUM + 1);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken), "RX runaway avail index rejected");
    pthread_mutex_destroy(&v.lock);
}

/* Check the dedicated aperture in physical coordinates and the modulo-16-bit cursor handoff. */
static void test_aperture_and_wrap(uint8_t *ram, int dev_fd) {
    Vnet v;
    setup_live_at(&v, ram, G_NET, dev_fd);
    CHECK(vnet_gpa(&v, G_NET, RAM_SZ) == ram, "full DMA aperture");
    CHECK(vnet_gpa(&v, G_NET + RAM_SZ - 1, 1) == ram + RAM_SZ - 1, "last DMA byte");
    CHECK(!vnet_gpa(&v, G_NET - 1, 1) && !vnet_gpa(&v, G_NET + RAM_SZ, 1) &&
              !vnet_gpa(&v, UINT64_MAX, 1) && !vnet_gpa(&v, G_NET + 1, UINT64_MAX),
          "reject DMA spans outside aperture");
    v.q[0].last_avail = v.q[0].used_idx = UINT16_MAX;
    __atomic_store_n((uint16_t *)(ram + RX_USED + 2), UINT16_MAX, __ATOMIC_RELEASE);
    uint8_t frame[60] = {0x55};
    put_desc(ram, RX_DESC, 0, G_NET + RX_BUF, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, UINT16_MAX, 0, 0);
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 1 && v.q[0].last_avail == 0 && v.q[0].used_idx == 0 &&
              __atomic_load_n((uint16_t *)(ram + RX_USED + 2), __ATOMIC_ACQUIRE) == 0 &&
              !memcmp(ram + RX_BUF + VIRTIO_NET_HDR_SIZE, frame, sizeof frame),
          "RX completion crosses 16-bit wrap once");
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0, "RX wrap does not replay the descriptor");
    pthread_mutex_destroy(&v.lock);
}

/* The production aperture (vnet_init_net_region) excludes the guest's control page below NET_DMA_OFF: rings, TX
 * sources and RX buffers there are refused, the device enters DEVICE_NEEDS_RESET, and the page is never written. */
static void test_control_page_exclusion(int dev_fd, int peer_fd) {
    _Static_assert(RX_DESC == NET_RXD && RX_AVAIL == NET_RXA && RX_USED == NET_RXU && TX_DESC == NET_TXD &&
                       TX_AVAIL == NET_TXA && TX_USED == NET_TXU && RX_BUF >= NET_DMA_OFF && TX_BUF >= NET_DMA_OFF,
                   "unit-test rings use the guest's net-region layout");
    uint8_t *net = aligned_alloc(4096, NET_LEN), *snap = malloc(NET_DMA_OFF);
    if (!net || !snap) {
        CHECK(0, "net region allocation");
        return;
    }
    static const uint64_t ctl[3] = {H_BASE, NET_CAPS, NET_OBJS};
    for (int k = 0; k < 4; ++k) {
        Vnet v;
        memset(net, 0, NET_LEN);
        for (unsigned i = 0; i < NET_DMA_OFF; ++i) net[i] = (uint8_t)(i * 13 + 7);
        memcpy(snap, net, NET_DMA_OFF);
        vnet_init_net_region(&v, net, G_NET, dev_fd, 0);
        CHECK(vnet_gpa(&v, G_NET + NET_DMA_OFF, NET_LEN - NET_DMA_OFF) == net + NET_DMA_OFF,
              "aperture starts at the first ring");
        CHECK(!vnet_gpa(&v, G_NET, 1) && !vnet_gpa(&v, G_NET + NET_CAPS, 32) &&
                  !vnet_gpa(&v, G_NET + NET_DMA_OFF - 1, 2),
              "control page outside the DMA aperture");
        if (k == 3) {
            /* A queue placed in the control page never becomes ready. */
            CHECK(wr(&v, VM_STATUS, VNET_S_ACK) == 0 && wr(&v, VM_STATUS, VNET_S_ACK | VNET_S_DRIVER) == 0 &&
                      wr(&v, VM_DRV_FEAT_SEL, 1) == 0 && wr(&v, VM_DRV_FEAT, 1) == 0 &&
                      wr(&v, VM_STATUS, VNET_S_FEAT_READY) == 0,
                  "features for control-page ring probe");
            CHECK(wr(&v, VM_QUEUE_SEL, 0) == 0 && wr(&v, VM_QUEUE_NUM, QNUM) == 0 &&
                      wr(&v, VM_QUEUE_DESC, G_NET + ctl[0]) == 0 && wr(&v, VM_QUEUE_DRIVER, G_NET + RX_AVAIL) == 0 &&
                      wr(&v, VM_QUEUE_DEVICE, G_NET + RX_USED) == 0 &&
                      wr(&v, VM_QUEUE_READY, 1) < 0,
                  "descriptor ring in the control page rejected");
        } else {
            bring_up_queues(&v, G_NET);
            CHECK(wr(&v, VM_STATUS, VNET_S_LIVE) == 0, "DRIVER_OK on the production aperture");
            if (k == 0) {
                /* A valid frame from NET_TXB still flows. */
                memset(net + NET_TXB, 0, VIRTIO_NET_HDR_SIZE);
                memset(net + NET_TXB + VIRTIO_NET_HDR_SIZE, 0x5a, 60);
                put_desc(net, TX_DESC, 0, G_NET + NET_TXB, VIRTIO_NET_HDR_SIZE + 60, 0, 0);
                post_avail(net, TX_AVAIL, 0, 0, 1);
                uint8_t got[128];
                CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && v.tx_frames == 1 && !atomic_load(&v.broken) &&
                          recv(peer_fd, got, sizeof got, MSG_DONTWAIT) == 60 && got[0] == 0x5a,
                      "TX from NET_TXB on the production aperture");
            } else if (k == 1) {
                put_desc(net, TX_DESC, 0, G_NET + ctl[1], 64, 0, 0);
                post_avail(net, TX_AVAIL, 0, 0, 1);
                wr(&v, VM_QUEUE_NOTIFY, 1);
                CHECK(atomic_load(&v.broken) && v.tx_frames == 0, "TX source in the control page rejected");
            } else {
                uint8_t frame[60];
                memset(frame, 0x66, sizeof frame);
                put_desc(net, RX_DESC, 0, G_NET + ctl[2], 2048, VNET_DESC_WRITE, 0);
                post_avail(net, RX_AVAIL, 0, 0, 1);
                CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && atomic_load(&v.broken) && v.rx_frames == 0,
                      "RX buffer in the control page rejected");
            }
            if (k > 0) {
                CHECK((rd(&v, VM_STATUS) & VNET_S_NEEDS_RESET) != 0, "failure sets DEVICE_NEEDS_RESET");
                CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && vnet_tx_drain(&v) == 0 && v.tx_frames == 0,
                      "broken device stays stopped");
            }
        }
        CHECK(memcmp(snap, net, NET_DMA_OFF) == 0, "control page never written by the device");
        pthread_mutex_destroy(&v.lock);
    }
    free(net);
    free(snap);
}

/* No frame moves before DRIVER_OK, and a host mapping that is not page-congruent with the aperture is refused. */
static void test_driver_ok_gate(uint8_t *ram, int dev_fd, int peer_fd) {
    Vnet v;
    uint8_t frame[60], got[128];
    memset(frame, 0x44, sizeof frame);
    memset(ram, 0, RAM_SZ);
    vnet_init_dev(&v, ram, 0, RAM_SZ, dev_fd, 0);
    bring_up_queues(&v, 0);
    memset(ram + TX_BUF + VIRTIO_NET_HDR_SIZE, 0x3c, 60);
    put_desc(ram, TX_DESC, 0, TX_BUF, VIRTIO_NET_HDR_SIZE + 60, 0, 0);
    post_avail(ram, TX_AVAIL, 0, 0, 1);
    put_desc(ram, RX_DESC, 0, RX_BUF, 2048, VNET_DESC_WRITE, 0);
    post_avail(ram, RX_AVAIL, 0, 0, 1);
    CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && v.tx_frames == 0 && !atomic_load(&v.broken) &&
              recv(peer_fd, got, sizeof got, MSG_DONTWAIT) < 0,
          "QueueNotify before DRIVER_OK transmits nothing");
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 0 && v.rx_frames == 0 && ram[RX_BUF + VIRTIO_NET_HDR_SIZE] == 0,
          "RX before DRIVER_OK delivers nothing");
    CHECK(wr(&v, VM_STATUS, VNET_S_LIVE) == 0, "DRIVER_OK after queues");
    CHECK(wr(&v, VM_QUEUE_NOTIFY, 1) == 0 && v.tx_frames == 1 && recv(peer_fd, got, sizeof got, MSG_DONTWAIT) == 60,
          "QueueNotify after DRIVER_OK transmits the queued chain");
    CHECK(vnet_rx_deliver(&v, frame, sizeof frame) == 1 && v.rx_frames == 1, "RX after DRIVER_OK delivers");
    pthread_mutex_destroy(&v.lock);
    vnet_init_dev(&v, ram + 8, 0, RAM_SZ - 8, dev_fd, 0);
    CHECK(atomic_load(&v.broken), "non-congruent host mapping rejected");
    pthread_mutex_destroy(&v.lock);
}

int main(void) {
    uint8_t *ram = aligned_alloc(4096, RAM_SZ);
    int sv[2];
    if (!ram || socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) return 2;
    test_status_and_queues(ram, sv[0]);
    test_tx_backpressure(ram);
    test_tx_descriptors(ram, sv[0], sv[1]);
    test_rx_descriptors(ram, sv[0]);
    test_aperture_and_wrap(ram, sv[0]);
    test_control_page_exclusion(sv[0], sv[1]);
    test_driver_ok_gate(ram, sv[0], sv[1]);
    close(sv[0]);
    close(sv[1]);
    free(ram);
    if (g_fail) {
        fprintf(stderr, "VNET-UNIT: %d failures\n", g_fail);
        return 1;
    }
    printf("VNET-UNIT PASS\n");
    return 0;
}
