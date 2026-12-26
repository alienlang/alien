;;; x86-64 Linux host side of the VirtIO-Net device: Vnet lock, wire socket and one leaf per device event.
;;; build_smp_net.aln compiles it in one module with the leaves of vmm_vnet_leaves.aln, which make every
;;; admission decision, and with the storage of kvm_smp_net_policy.als.
;;; A Vnet is 1968 bytes: futex word 0, own address 8, device 40..400, private TX snapshot 400..1968. The
;;; lock is held from the first device access through TX send or RX completion.

;; Three-state futex mutex: 0 free, 1 held, 2 held with possible waiters. Waiters re-check the word they sleep on.
;; The holder usually finishes within a microsecond (one send or copy), so spin briefly before sleeping.
(def- vnet_lock ((v (slice u8 mut))) -> i64
  (let ((spins i64 0))
    (while (< spins 2000)
      (if (and (= (atomic-load-acq-u32 v 0) 0) (= (atomic-cas-u32! v 0 0 1) 0)) (return 0))
      (set! spins (+ spins 1))))
  (while (!= (atomic-xchg-u32! v 0 2) 0)
    (let ((woken i64 (linux-syscall 202 (load-u64 v 8) 128 2 0))) (set! woken 0)))
  (return 0))

;; Wake one waiter only when the word says one may sleep.
(def- vnet_unlock ((v (slice u8 mut))) -> i64
  (if (= (atomic-xchg-u32! v 0 0) 2) (return (linux-syscall 202 (load-u64 v 8) 129 1)))
  (return 0))

;; Send n snapshot bytes past the 12-byte virtio header: 1 sent, 0 socket full (EAGAIN, ENOBUFS), -1 error.
(def- vnet_send ((v (slice u8 mut)) (n i64)) -> i64
  (while (= 1 1)
    (let ((r i64 (linux-syscall 44 (load-u32 v 64) (+ (load-u64 v 8) 412) n 64 0 0)))
      (if (= r n) (return 1))
      (if (or (= r -11) (= r -105)) (return 0))
      (if (!= r -4) (return -1))))
  (return -1))

;; Drain one snapshot of avail.idx (left = 65535) frame by frame; returns the number of frames sent.
(def- vnet_drain ((v (slice u8 mut)) (dma (slice u8 mut))) -> i64
  (put-u16! v 1928 65535)
  (let ((sent i64 0))
    (while (= 1 1)
      (let ((n i64 (call-leaf vnet_aln_tx_next v dma)))
        (if (<= n 0) (return sent))
        (let ((rc i64 (call-leaf vnet_send v (- n 12))))
          (if (!= (call-leaf vnet_aln_tx_done v dma (load-u16 v 1926) rc) 1) (return sent))))
      (set! sent (+ sent 1)))
    (return sent)))

;; Create the device over [base, base+size) mapped at dma. `self` is the address of v.
(def ksn_vnet_init ((v (slice u8 mut)) (self i64) (dma i64) (base i64) (size i64) (fd_poll i64)) -> i64
  (if (or (< (len v) 1968) (= self 0) (!= (bit-and self 7) 0)) (return -1))
  (put-u32! v 0 0)
  (put-u64! v 8 self)
  (return (call-leaf vnet_aln_init_dev v dma base size fd_poll)))

;; Expose the 0x43000-byte net region from its first ring; the control page below 0x1000 stays guest-private.
(def ksn_vnet_init_net ((v (slice u8 mut)) (self i64) (net i64) (gpa i64) (fd_poll i64)) -> i64
  (return (call-leaf ksn_vnet_init v self (+ net 0x1000) (+ gpa 0x1000) (- 0x43000 0x1000) fd_poll)))

;; Serve one KVM_EXIT_MMIO: aligned 4-byte accesses inside the 512-byte window only, else -1. A TX
;; notification drains the ring before the lock drops.
(def ksn_vnet_mmio ((v (slice u8 mut)) (dma (slice u8 mut)) (run (slice u8 mut))) -> i64
  (if (or (< (len v) 1968) (< (len run) 56)) (return -1))
  (let ((off i64 (- (load-u64 run 32) 0xd0000000)) (rc i64 0))
    (if (or (!= (load-u32 run 48) 4) (!= (bit-and off 3) 0) (u>= off 512)) (return -1))
    (call-leaf vnet_lock v)
    (if (= (at run 52) 0)
      (put-u32! run 40 (bit-and (call-leaf vnet_aln_reg_op v 2 off 0) 0xffffffff))
      (progn
        (set! rc (call-leaf vnet_aln_write v dma off (load-u32 run 40)))
        (if (= rc 1) (progn (call-leaf vnet_drain v dma) (set! rc 0)))))
    (call-leaf vnet_unlock v)
    (return rc)))

;; Retry queued TX frames once the wire socket is writable; returns the number sent.
(def ksn_vnet_tx ((v (slice u8 mut)) (dma (slice u8 mut))) -> i64
  (if (< (len v) 1968) (return 0))
  (call-leaf vnet_lock v)
  (let ((sent i64 (call-leaf vnet_drain v dma)))
    (call-leaf vnet_unlock v)
    (return sent)))

;; Deliver one wire frame: 1 delivered, 0 no buffer or stopped device, -1 dropped frame.
(def ksn_vnet_rx ((v (slice u8 mut)) (dma (slice u8 mut)) (frame (slice u8))) -> i64
  (if (< (len v) 1968) (return 0))
  (call-leaf vnet_lock v)
  (let ((rc i64 (call-leaf vnet_aln_rx v dma frame)))
    (call-leaf vnet_unlock v)
    (return rc)))

;; One poll-mode transaction: deliver the held frame (empty = none), then drain TX. Returns 1 when any work
;; was done, plus 2 when the held frame was delivered or dropped.
(def ksn_vnet_poll ((v (slice u8 mut)) (dma (slice u8 mut)) (frame (slice u8))) -> i64
  (if (< (len v) 1968) (return 0))
  (call-leaf vnet_lock v)
  (let* ((rx i64 (if (= (len frame) 0) 0 (call-leaf vnet_aln_rx v dma frame)))
         (sent i64 (call-leaf vnet_drain v dma)))
    (call-leaf vnet_unlock v)
    (return (bit-or (if (or (> rx 0) (> sent 0)) 1 0) (if (= rx 0) 0 2)))))
