;;; examples/alien_os/unified_a64/a64_os_virtio_leaves.als -- Freestanding MIR-verified Typed Alien-S
;;; leaves for CAPSTONE-A64-V1 VirtIO-MMIO v2 split virtqueue setup, descriptor submission & polling,
;;; AOSH1-A64 topology verification, and SYS_BLK_IO routing/admission.
;;; Compiles cleanly on both AArch64 and x86-64 under --strict-unpriv with zero FP/SIMD instructions.
;;; Layout constants match virtio_mmio_a64.c / unified_a64.h (guarded by _Static_assert):
;;;   sizeof(a64_virtio_slot_t)=48, sizeof(a64_kblk_ring_t)=24 (ready@0, handed_off@4, avail_idx@8,
;;;   last_used@10, kernel_dma_pa@16).

;; Initializes VirtIO-MMIO v2 split virtqueue 0 (FLUSH+VERSION_1, zero min(len(dma), 12 KiB) DMA, DRIVER_OK);
;; returns 0 on success, -3 features unsupported, -4 FEATURES_OK rejected, -5 queue_max < 8.
(def aos_a64_vio_v2_queue_init ((mmio (slice u8 mut)) (dma (slice u8 mut)) (ring (slice u8 mut))) -> i64
  (if (or (< (len mmio) 176) (< (len dma) 8192) (< (len ring) 24)) (return -1))
  (let ((dma_pa0 i64 (load-u64 ring 16)))
    (if (or (= dma_pa0 0) (!= (bit-and dma_pa0 15) 0) (u> (len dma) (- -1 dma_pa0))) (return -1)))
  ;; STATUS = ACK | DRIVER (3)
  (mmio-put-u32! mmio 112 3)
  (fence-seq)
  ;; Negotiate VIRTIO_BLK_F_FLUSH (word 0 bit 9 = 512) and VIRTIO_F_VERSION_1 (word 1 bit 0 = 1).
  (mmio-put-u32! mmio 20 0)
  (fence-seq)
  (let ((f0 i64 (mmio-load-u32 mmio 16)))
    (mmio-put-u32! mmio 20 1)
    (fence-seq)
    (let ((f1 i64 (mmio-load-u32 mmio 16)))
      (if (or (= (bit-and f0 512) 0) (= (bit-and f1 1) 0)) (return -3))))
  (mmio-put-u32! mmio 36 0)
  (fence-seq)
  (mmio-put-u32! mmio 32 512)
  (fence-seq)
  (mmio-put-u32! mmio 36 1)
  (fence-seq)
  (mmio-put-u32! mmio 32 1)
  (fence-seq)
  ;; STATUS = ACK | DRIVER | FEATURES_OK (11), verify FEATURES_OK readback.
  (mmio-put-u32! mmio 112 11)
  (fence-seq)
  (if (= (bit-and (mmio-load-u32 mmio 112) 8) 0) (return -4))
  (mmio-put-u32! mmio 48 0)
  (fence-seq)
  (if (< (mmio-load-u32 mmio 52) 8) (return -5))
  (let ((zlim i64 (if (< (len dma) 12288) (bit-and (len dma) -8) 12288))
        (i i64 0))
    (while (< i zlim)
      (put-u64! dma i 0)
      (set! i (+ i 8))))
  (let* ((dma_pa i64 (load-u64 ring 16))
         (avail_pa i64 (+ dma_pa 256))
         (used_pa i64 (+ dma_pa 512)))
    (mmio-put-u32! mmio 56 8)
    (fence-seq)
    (mmio-put-u32! mmio 128 (bit-and dma_pa 4294967295))
    (mmio-put-u32! mmio 132 (bit-and (shr dma_pa 32) 4294967295))
    (mmio-put-u32! mmio 144 (bit-and avail_pa 4294967295))
    (mmio-put-u32! mmio 148 (bit-and (shr avail_pa 32) 4294967295))
    (mmio-put-u32! mmio 160 (bit-and used_pa 4294967295))
    (mmio-put-u32! mmio 164 (bit-and (shr used_pa 32) 4294967295))
    (fence-seq)
    (mmio-put-u32! mmio 68 1)
    (fence-seq)
    ;; STATUS = ACK | DRIVER | FEATURES_OK | DRIVER_OK (15).
    (mmio-put-u32! mmio 112 15)
    (fence-seq))
  (put-u16! ring 8 0)
  (put-u16! ring 10 0)
  (put-u32! ring 0 1)
  (return 0))

;; Executes one VirtIO-Blk v2 request (IN/OUT/FLUSH) using trusted ring.kernel_dma_pa (never device
;; DMA memory for descriptor addresses), polling used->idx; returns 0 ok, -3 timeout/bad id, -4 err.
(def aos_a64_vio_v2_xfer ((mmio (slice u8 mut)) (dma (slice u8 mut)) (ring (slice u8 mut))) -> i64
  (if (or (< (len mmio) 176) (< (len dma) 8192) (< (len ring) 24)) (return -1))
  (let ((rtype i64 (load-u32 dma 768))
        (rlen i64 (load-u32 dma 772))
        (rsec i64 (load-u64 dma 776))
        (dma_pa i64 (load-u64 ring 16)))
    (if (or (and (!= rtype 0) (!= rtype 1) (!= rtype 4))
            (= dma_pa 0)
            (!= (bit-and dma_pa 15) 0)
            (u> (len dma) (- -1 dma_pa)))
      (return -1))
    (if (= rtype 4)
      (if (!= rlen 0) (return -1))
      (if (or (= rlen 0) (> rlen 8192) (!= (bit-and rlen 511) 0) (> (+ 4096 rlen) (len dma)))
        (return -1)))
    ;; Write VirtIO-Blk request header at dma[0x300..0x30f] and status sentinel 0xff at dma[0x340].
    (put-u32! dma 768 rtype)
    (put-u32! dma 772 0)
    (put-u64! dma 776 (if (= rtype 4) 0 rsec))
    (put! dma 832 255)
    ;; Descriptor 0: request header (16 B, NEXT -> 1).
    (put-u64! dma 0 (+ dma_pa 768))
    (put-u32! dma 8 16)
    (put-u16! dma 12 1)
    (put-u16! dma 14 1)
    (if (= rtype 4)
      (progn
        ;; FLUSH: descriptor 1 is 1-byte device-writable status.
        (put-u64! dma 16 (+ dma_pa 832))
        (put-u32! dma 24 1)
        (put-u16! dma 28 2)
        (put-u16! dma 30 0))
      (progn
        ;; IN/OUT: descriptor 1 is data page at dma+0x1000, descriptor 2 is 1-byte status.
        (put-u64! dma 16 (+ dma_pa 4096))
        (put-u32! dma 24 rlen)
        (put-u16! dma 28 (if (= rtype 0) 3 1))
        (put-u16! dma 30 2)
        (put-u64! dma 32 (+ dma_pa 832))
        (put-u32! dma 40 1)
        (put-u16! dma 44 2)
        (put-u16! dma 46 0)))
    (fence-seq)
    (let ((aidx i64 (load-u16 ring 8)))
      (put-u16! dma (+ 260 (* (bit-and aidx 7) 2)) 0)
      (set! aidx (bit-and (+ aidx 1) 65535))
      (put-u16! ring 8 aidx)
      (fence-seq)
      (put-u16! dma 258 aidx)
      (fence-seq)
      (mmio-put-u32! mmio 80 0)
      (fence-seq))
    (let ((last_u i64 (load-u16 ring 10))
          (spin i64 0))
      (while (< spin 2000000)
        (fence-seq)
        (let ((cur_u i64 (load-u16 dma 514)))
          (if (!= cur_u last_u)
            (progn
              ;; Order used.idx before the device's used entry, status and read data.
              (fence-acq)
              (let ((delta i64 (bit-and (- cur_u last_u) 65535))
                    (uid i64 (load-u32 dma (+ 516 (* (bit-and last_u 7) 8))))
                    (isr i64 (mmio-load-u32 mmio 96)))
                (put-u16! ring 10 cur_u)
                (if (!= isr 0)
                  (progn
                    (mmio-put-u32! mmio 100 isr)
                    (fence-seq)))
                (if (or (!= delta 1) (!= uid 0)) (return -3))
                (if (!= (at dma 832) 0) (return -4))
                (return 0)))))
        (set! spin (+ spin 1)))
      (return -3))))

;; Verifies bound VirtIO-MMIO slots in vio.vslots[4096..4240) match signed AOSH1-A64 topology
;; & pinned INTIDs (48/49/50). Returns 1 iff valid, 0 otherwise.
(def aos_a64_vio_check_topology ((vio (slice u8))) -> i64
  (if (< (len vio) 4376) (return 0))
  (if (or (!= (load-u64 vio 4096) 167772160)
          (!= (load-u32 vio 4104) 48)
          (!= (load-u64 vio 4144) 167772672)
          (!= (load-u32 vio 4152) 49)
          (!= (load-u64 vio 4192) 167773184)
          (!= (load-u32 vio 4200) 50))
    (return 0))
  (return 1))

;; Routes SYS_BLK_IO op (1..5 -> blk/40, 7..8 -> net/46) and validates caller_slot/dom_id/gen.
;; Returns packed (vslot_idx | (want_dom_id << 8)) on pass, or negative AOS_* errno.
(def aos_a64_vio_sys_route_op ((cslot i64) (cdom i64) (cgen i64) (op i64)) -> i64
  (let ((idx i64 -1)
        (wdom i64 0))
    (if (and (>= op 1) (<= op 5))
      (progn
        (set! idx 0)
        (set! wdom 40)))
    (if (or (= op 7) (= op 8))
      (progn
        (set! idx 1)
        (set! wdom 46)))
    (if (< idx 0) (return -22))
    (if (or (< cslot 0) (>= cslot 16) (= cgen 0) (!= cdom wdom)) (return -1))
    (return (bit-or idx (shl wdom 8)))))

;; Validates Region-3 4 KiB-aligned sector bounds and optional EL0 heap page VA on SYS_BLK_IO READ/WRITE.
;; Returns 0 (AOS_OK), -22 (AOS_EINVAL), -1 (AOS_EPERM), or -14 (AOS_EFAULT).
(def aos_a64_vio_sys_check_io_args ((op i64) (a1 i64) (a2 i64)) -> i64
  (if (and (!= op 2) (!= op 3)) (return 0))
  (if (!= (bit-and a1 7) 0) (return -22))
  (if (or (< a1 8208) (>= a1 16384)) (return -1))
  (if (!= a2 0)
    (progn
      (if (!= (bit-and a2 4095) 0) (return -22))
      (if (or (< a2 5242880) (>= a2 6287360)) (return -14))))
  (return 0))

;; Clears VirtIO slot bindings inside vio[4376]: mode=0 bindings only, mode=1 full host mock reset,
;; mode=2 bindings + handed_off reset (used by probe_init).
(def aos_a64_vio_clear_state ((vio (slice u8 mut)) (mode i64)) -> i64
  (if (< (len vio) 4376) (return -1))
  (let ((i i64 0))
    (while (< i 3)
      (let ((vb i64 (+ 4096 (* i 48))) (rb i64 (+ 4240 (* i 24))))
        (put-u64! vio vb 0)
        (put-u32! vio (+ vb 8) 0)
        (put-u32! vio rb 0)
        (if (= mode 2) (put-u32! vio (+ rb 4) 0))
        (if (= mode 1)
          (progn
            (put-u32! vio (+ vb 16) (if (= i 2) 4294967295 4294967294))
            (put-u32! vio (+ vb 20) 0)
            (put-u64! vio (+ vb 24) 0)
            (put-u32! vio (+ rb 4) 0)
            (put-u16! vio (+ rb 8) 0)
            (put-u16! vio (+ rb 10) 0))))
      (set! i (+ i 1))))
  (return 0))

;; Records one probed VirtIO-MMIO block candidate (dev=2) into vio.blk_cands[4312..4376); returns cnt+1.
(def aos_a64_vio_record_blk_cand ((vio (slice u8 mut)) (cnt i64) (base i64) (intid i64)) -> i64
  (if (or (< (len vio) 4376) (< cnt 0) (>= cnt 4) (u> intid 4294967295)) (return cnt))
  (let ((off i64 (+ 4312 (* cnt 16))))
    (put-u64! vio off base)
    (put-u32! vio (+ off 8) intid)
    (put-u32! vio (+ off 12) 0)
    (return (+ cnt 1))))

;; Checks/commits VirtIO block role binding inside vio[4376] (commit=0 validates & returns intid; commit=1 commits).
(def aos_a64_vio_bind_role_step ((vio (slice u8 mut)) (meta (slice u8))) -> i64
  (if (or (< (len vio) 4376) (< (len meta) 40)) (return -1))
  (let* ((cidx i64 (load-u64 meta 8))
         (ccnt i64 (load-u64 meta 16))
         (role i64 (load-u64 meta 24))
         (commit i64 (load-u64 meta 32)))
    (if (or (< cidx 0) (>= cidx ccnt) (>= cidx 4)) (return -1))
    (let ((coff i64 (+ 4312 (* cidx 16))))
      (if (!= (load-u32 vio (+ coff 12)) 0) (return -1))
      (if (or (< role 0) (>= role 3)) (return -3))
      (let ((voff i64 (+ 4096 (* role 48))))
        (if (!= (load-u64 vio voff) 0) (return -3))
        (if (= commit 0) (return (load-u32 vio (+ coff 8))))
        (put-u64! vio voff (load-u64 vio coff))
        (put-u32! vio (+ voff 8) (load-u32 vio (+ coff 8)))
        (put-u32! vio (+ coff 12) 1)
        (return 0)))))

;; Finishes 4 KiB SYS_BLK_IO bounce transfer: copies vio.sys_blk_bounce[0..4096) -> dst on rc==0, else zeroes dst.
(def aos_a64_vio_finish_bounce ((dst (slice u8 mut)) (vio (slice u8)) (rc i64)) -> i64
  (if (or (< (len dst) 4096) (< (len vio) 4096)) (return -5))
  (let ((i i64 0))
    (if (= rc 0)
      (progn
        (while (< i 4096)
          (put-u64! dst i (load-u64 vio i))
          (set! i (+ i 8)))
        (return 0))
      (progn
        (while (< i 4096)
          (put-u64! dst i 0)
          (set! i (+ i 8)))
        (return -5)))))

;; SYS_BLK_IO pre-I/O pin under lock: verifies caller/owner/PTE and increments move_inflight_cnt (op==2).
;; io[56] in=(cslot,wdom,cgen,oslot,ogen,op,va), out[0]=dst_pa. Returns 0 ok or negative errno.
(def aos_a64_vio_sys_pre ((dom (slice u8 mut)) (l3 (slice u8)) (io (slice u8 mut))) -> i64
  (if (or (< (len dom) 1304) (< (len l3) 4096) (< (len io) 56)) (return -116))
  (let* ((cslot i64 (load-u64 io 0))
         (wdom i64 (load-u64 io 8))
         (cgen i64 (load-u64 io 16))
         (oslot i64 (load-u64 io 24))
         (ogen i64 (load-u64 io 32))
         (op i64 (load-u64 io 40))
         (va i64 (load-u64 io 48))
         (used i64 (load-u32 dom 0))
         (st i64 (load-u32 dom 4)))
    (if (or (= used 0) (< st 1) (> st 3) (= cgen 0) (!= (load-u32 dom 8) wdom)
            (!= (load-u64 dom 48) cgen) (!= oslot cslot) (!= ogen cgen))
      (return -116))
    (if (or (and (!= op 2) (!= op 3)) (!= (bit-and va 4095) 0)) (return -22))
    (if (or (< va 5242880) (>= va 6287360)) (return -14))
    (let* ((pte i64 (load-u64 l3 (* (shr (- va 4194304) 12) 8)))
           (cls i64 (if (= pte 36028797018963968) -2 (if (= (bit-and pte 3) 3) 1 0)))
           (prc i64 (call-leaf aos_a64_check_el0_rw_pte pte cls 0)))
      (if (or (!= prc 0) (= op 3)) (return prc))
      (let ((inf i64 (load-u32 dom 24)))
        (if (= inf 4294967295) (return -16))
        (put-u32! dom 24 (+ inf 1))
        (put-u64! io 0 (bit-and pte 281474976706560))
        (return 0)))))

;; SYS_BLK_IO post-I/O unpin & recheck under lock: decrements move_inflight_cnt, validates owner + PTE==dst_pa.
;; io[64] = (cslot,wdom,cgen,oslot,ogen,va,dst_pa,aborted); returns 1 ok to finish bounce, 0 stale.
(def aos_a64_vio_sys_post ((dom (slice u8 mut)) (l3 (slice u8)) (io (slice u8))) -> i64
  (if (or (< (len dom) 1304) (< (len io) 64)) (return 0))
  (let ((inf i64 (load-u32 dom 24)))
    (if (> inf 0) (put-u32! dom 24 (- inf 1))))
  (if (or (!= (load-u64 io 56) 0) (< (len l3) 4096)) (return 0))
  (let* ((cslot i64 (load-u64 io 0))
         (wdom i64 (load-u64 io 8))
         (cgen i64 (load-u64 io 16))
         (oslot i64 (load-u64 io 24))
         (ogen i64 (load-u64 io 32))
         (va i64 (load-u64 io 40))
         (dpa i64 (load-u64 io 48))
         (used i64 (load-u32 dom 0))
         (st i64 (load-u32 dom 4)))
    (if (or (= used 0) (< st 1) (> st 3) (= cgen 0) (!= (load-u32 dom 8) wdom)
            (!= (load-u64 dom 48) cgen) (!= oslot cslot) (!= ogen cgen)
            (!= (bit-and va 4095) 0) (< va 5242880) (>= va 6287360))
      (return 0))
    (let* ((pte i64 (load-u64 l3 (* (shr (- va 4194304) 12) 8)))
           (cls i64 (if (= pte 36028797018963968) -2 (if (= (bit-and pte 3) 3) 1 0))))
      (return (if (= (call-leaf aos_a64_check_el0_rw_pte pte cls dpa) 0) 1 0)))))

;; Copies n bytes from src[0..n) to dst[0..n); returns 0.
(def aos_a64_memcopy ((dst (slice u8 mut)) (src (slice u8)) (n i64)) -> i64
  (if (or (< n 0) (> n (len dst)) (> n (len src))) (return -1))
  (let ((i i64 0))
    (while (< i n)
      (put! dst i (at src i))
      (set! i (+ i 1))))
  (return 0))

;; Prepares or finishes VirtIO-Blk v2 DMA transfer buffer (up to min(len(dma)-4096, 8192) B):
;; dir=0 writes meta+write payload into dma, dir=1 copies read payload out of dma+0x1000 into buf.
(def aos_a64_vio_v2_io_buf ((dma (slice u8 mut)) (buf (slice u8 mut)) (meta (slice u8))) -> i64
  (if (or (< (len dma) 8192) (< (len meta) 32)) (return -1))
  (let* ((dir i64 (load-u32 meta 0))
         (rtype i64 (load-u32 meta 4))
         (rlen i64 (load-u64 meta 8))
         (rsec i64 (load-u64 meta 16))
         (dpa i64 (load-u64 meta 24))
         (avail i64 (- (len dma) 4096))
         (cap i64 (if (< avail 8192) avail 8192)))
    (if (or (and (!= dir 0) (!= dir 1))
            (and (!= rtype 0) (!= rtype 1) (!= rtype 4)))
      (return -1))
    (if (= dir 0)
      (progn
        (if (= rtype 4)
          (if (!= rlen 0) (return -1))
          (if (or (<= rlen 0) (> rlen cap) (> rlen (len buf))) (return -1)))
        (put-u32! dma 768 rtype)
        (put-u32! dma 772 rlen)
        (put-u64! dma 776 rsec)
        (put-u64! dma 784 dpa)
        (if (= rtype 1)
          (let ((i i64 0))
            (while (< i rlen) (put! dma (+ 4096 i) (at buf i)) (set! i (+ i 1)))))
        (return 0))
      (progn
        (if (or (!= rtype 0) (<= rlen 0) (> rlen cap) (> rlen (len buf))) (return -1))
        (let ((i i64 0))
          (while (< i rlen) (put! buf i (at dma (+ 4096 i))) (set! i (+ i 1))))
        (return 0)))))

;; Atomically updates either low u32 (hi=0, owner_slot) or high u32 (hi=1, dma_quarantined) of the
;; aligned 64-bit word at vslots[off] via 64-bit CAS so concurrent updates to sibling fields never tear.
(def aos_a64_cas_u32_in_u64 ((buf (slice u8 mut)) (off i64) (hi i64) (val i64)) -> i64
  (let ((done i64 0) (v32 i64 (bit-and val 4294967295)))
    (while (= done 0)
      (let* ((old i64 (atomic-load-acq-u64 buf off))
             (des i64 (if (= hi 0)
                        (bit-or (bit-and old (shl 4294967295 32)) v32)
                        (bit-or (bit-and old 4294967295) (shl v32 32))))
             (prev i64 (atomic-cas-u64! buf off old des)))
        (if (= prev old) (set! done 1))))
    (return 0)))

;; Binds or unbinds an EL0 domain (owner_slot, owner_gen) to VirtIO slot 0 (blk) or 1 (net) inside vio[4376].
;; Returns SPI INTID (32..95) if GICv3 SPI rebind is required, else 0.
(def aos_a64_vio_owner_set ((vio (slice u8 mut)) (slot_idx i64) (owner_slot i64) (owner_gen i64)) -> i64
  (if (or (< (len vio) 4376) (and (!= slot_idx 0) (!= slot_idx 1))) (return 0))
  (let ((vb i64 (+ 4096 (* slot_idx 48))))
    (if (= owner_slot -2)
      (let ((_ i64 (call-leaf aos_a64_cas_u32_in_u64 vio (+ vb 16) 0 4294967294)))
        (atomic-store-rel-u64! vio (+ vb 24) 0)
        (let ((intid i64 (load-u32 vio (+ vb 8))))
          (return (if (and (>= intid 32) (< intid 96)) intid 0)))))
    (if (or (< owner_slot 0) (>= owner_slot 16) (= owner_gen 0)) (return 0))
    (atomic-store-rel-u64! vio (+ vb 24) owner_gen)
    (let ((_ i64 (call-leaf aos_a64_cas_u32_in_u64 vio (+ vb 16) 0 owner_slot))
          (intid i64 (load-u32 vio (+ vb 8))))
      (return (if (and (>= intid 32) (< intid 96)) intid 0)))))

;; GICv3 INTID owner table & gic_ready state helper: op=0 reset owners to -2 & ready=0,
;; op=1 set ready=1, op=2 write owners[arg&0xff]=(arg>>32) if ready, op=3 read ready.
(def aos_a64_gic_owner_op ((ks (slice u8 mut)) (owners (slice u8 mut)) (op i64) (arg i64)) -> i64
  (if (or (< (len ks) 208) (< (len owners) 384)) (return -1))
  (if (= op 0)
    (let ((i i64 0))
      (atomic-store-rel-u64! ks 120 0)
      (while (< i 96)
        (put-u32! owners (* i 4) 4294967294)
        (set! i (+ i 1)))
      (return 0)))
  (if (= op 1)
    (progn
      (atomic-store-rel-u64! ks 120 1)
      (return 0)))
  (if (= op 2)
    (let ((id i64 (bit-and arg 255))
          (own i64 (bit-and (shr arg 32) 4294967295)))
      (if (or (= (atomic-load-acq-u64 ks 120) 0) (< id 32) (>= id 96)) (return -1))
      (put-u32! owners (* id 4) own)
      (return 0)))
  (return (atomic-load-acq-u64 ks 120)))

;; Direct kernel block xfer admission reading ks[208], vio[4376], and full-width req[32]=(op,slot,type,len).
(def aos_a64_vio_blk_xfer_admit ((ks (slice u8)) (vio (slice u8)) (req (slice u8))) -> i64
  (if (or (< (len ks) 208) (< (len vio) 4376) (< (len req) 32)) (return -1))
  (let ((slot i64 (load-u64 req 8))
        (rtype i64 (load-u64 req 16))
        (rlen i64 (load-u64 req 24)))
    (if (and (!= slot 0) (!= slot 2)) (return -1))
    (if (and (!= rtype 0) (!= rtype 1) (!= rtype 4)) (return -1))
    (if (or (< rlen 0) (> rlen 8192)
            (and (= rtype 4) (!= rlen 0))
            (and (!= rtype 4) (or (= rlen 0) (!= (bit-and rlen 511) 0))))
      (return -1))
    (let ((vb i64 (+ 4096 (* slot 48)))
          (rb i64 (+ 4240 (* slot 24))))
      (if (or (= (atomic-load-acq-u64 ks 80) 0) (= (load-u64 vio vb) 0)
              (!= (bit-and (shr (atomic-load-acq-u64 vio (+ vb 16)) 32) 4294967295) 0))
        (return -116))
      (if (and (= slot 0) (!= (atomic-load-acq-u64 ks 72) 0)) (return -116))
      (if (and (= slot 0) (!= (load-u32 vio (+ rb 4)) 0)) (return -1))
      (return 0))))

;; Acquires vio_blk_lock(ks[24]), zeroes vio.sys_blk_bounce[0..4096), and checks live owner/quarantine.
;; req[32]=(op, idx, cslot, cgen); returns -1 if lock was NOT acquired (invalid args/lock err),
;; 1 if lock IS held and stale/quarantined (aborted), or 0 if lock IS held and ready for blk I/O.
(def aos_a64_vio_sys_bounce_enter ((ks (slice u8 mut)) (vio (slice u8 mut)) (req (slice u8))) -> i64
  (if (or (< (len ks) 208) (< (len vio) 4376) (< (len req) 32)) (return -1))
  (let ((lrc i64 (call-leaf aos_a64_lock ks 24)))
    (if (!= lrc 0) (return -1))
    (let ((i i64 0))
      (while (< i 4096)
        (put-u64! vio i 0)
        (set! i (+ i 8))))
    (let ((idx i64 (load-u64 req 8))
          (cslot i64 (load-u64 req 16))
          (cgen i64 (load-u64 req 24)))
      (if (or (< idx 0) (>= idx 3)) (return 1))
      (let* ((vb i64 (+ 4096 (* idx 48)))
             (oq i64 (atomic-load-acq-u64 vio (+ vb 16)))
             (os_u i64 (bit-and oq 4294967295))
             (os i64 (if (>= os_u 2147483648) (- os_u 4294967296) os_u))
             (dq i64 (bit-and (shr oq 32) 4294967295))
             (og i64 (atomic-load-acq-u64 vio (+ vb 24))))
        (return (if (or (!= dq 0) (!= os cslot) (!= og cgen)) 1 0))))))

;; Unified VirtIO-MMIO control dispatcher over ks[208] & vio[4376]:
;;   op=0 clear_bindings, op=1 probe_init, op=2 slot_quar(arg), op=3 s1_dma_quar, op=4 topo_valid,
;;   op=5 mark_quar(arg), op=6 handoff_pre, op=7 handoff_finish, op=8 bind_pre, op=9 bind_post,
;;   op=10 sys_bounce_exit (zeroes bounce + unlocks vio_blk_lock).
(def aos_a64_vio_ctl ((ks (slice u8 mut)) (vio (slice u8 mut)) (op i64) (arg i64)) -> i64
  (if (or (< (len ks) 208) (< (len vio) 4376)) (return -1))
  (if (= op 0)
    (progn
      (atomic-store-rel-u64! ks 80 0)
      (return (call-leaf aos_a64_vio_clear_state vio 0))))
  (if (= op 1)
    (progn
      (put-u64! ks 112 0)
      (atomic-store-rel-u64! ks 80 0)
      (return (call-leaf aos_a64_vio_clear_state vio 2))))
  (if (= op 2)
    (progn
      (if (or (< arg 0) (>= arg 3)) (return 1))
      (return (if (!= (bit-and (shr (atomic-load-acq-u64 vio (+ 4112 (* arg 48))) 32) 4294967295) 0) 1 0))))
  (if (= op 3) (return (if (!= (atomic-load-acq-u64 ks 72) 0) 1 0)))
  (if (= op 4) (return (if (!= (atomic-load-acq-u64 ks 80) 0) 1 0)))
  (if (= op 5)
    (progn
      (if (or (< arg 0) (>= arg 3)) (return 0))
      (put-u32! vio (+ 4240 (* arg 24)) 0)
      (let ((_ i64 (call-leaf aos_a64_cas_u32_in_u64 vio (+ 4112 (* arg 48)) 1 1)))
        (if (= arg 0) (atomic-store-rel-u64! ks 72 1))
        (return 0))))
  (if (= op 6)
    (let* ((topo i64 (atomic-load-acq-u64 ks 80))
           (s1q i64 (atomic-load-acq-u64 ks 72))
           (mbase i64 (load-u64 vio 4096))
           (dquar i64 (bit-and (shr (atomic-load-acq-u64 vio 4112) 32) 4294967295)))
      (return (if (or (= topo 0) (!= s1q 0) (= mbase 0) (!= dquar 0)) -1 0))))
  (if (= op 7)
    (progn
      (put-u32! vio 4240 0)
      (put-u32! vio 4244 1)
      (return 0)))
  (if (= op 8)
    (progn
      (atomic-store-rel-u64! ks 80 0)
      (if (!= (atomic-load-acq-u64 ks 72) 0)
        (let ((_c i64 (call-leaf aos_a64_vio_clear_state vio 0))) (return -5)))
      (if (< (load-u64 ks 112) 2)
        (let ((_c i64 (call-leaf aos_a64_vio_clear_state vio 0))) (return -1)))
      (return 0)))
  (if (= op 9)
    (progn
      (if (!= (call-leaf aos_a64_vio_check_topology vio) 1)
        (let ((_c i64 (call-leaf aos_a64_vio_clear_state vio 0))) (return -4)))
      (atomic-store-rel-u64! ks 80 1)
      (return 0)))
  (if (= op 10)
    (let ((i i64 0))
      (while (< i 4096) (put-u64! vio i 0) (set! i (+ i 8)))
      (let ((_u i64 (call-leaf aos_a64_unlock ks 24))) (return 0))))
  (return -1))

;; Records one probed VirtIO-MMIO slot (net=1 or blk=2) into vio[4376]; io[48]=(op,rc,base,intid,fnet,ccnt).
(def aos_a64_vio_probe_step ((vio (slice u8 mut)) (io (slice u8 mut))) -> i64
  (if (or (< (len vio) 4376) (< (len io) 48)) (return -1))
  (let ((rc i64 (load-u64 io 8))
        (base i64 (load-u64 io 16))
        (intid i64 (load-u64 io 24))
        (fnet i64 (load-u64 io 32))
        (ccnt i64 (load-u64 io 40)))
    (if (= rc -2) (return -2))
    (if (and (= rc 1) (= fnet 0))
      (progn
        (if (u> intid 4294967295) (return -1))
        (let* ((os_u i64 (bit-and (atomic-load-acq-u64 vio 4160) 4294967295))
               (os i64 (if (>= os_u 2147483648) (- os_u 4294967296) os_u)))
          (put-u64! vio 4144 base)
          (put-u32! vio 4152 intid)
          (put-u64! io 32 1)
          (put-u64! io 8 os)
          (return 1))))
    (if (= rc 2)
      (put-u64! io 40 (call-leaf aos_a64_vio_record_blk_cand vio ccnt base intid)))
    (return 0)))

;; Unified VirtIO-MMIO slice-payload dispatcher over ks[208], vio[4376], and io[48]:
;;   io[0]=1 probe_step, io[0]=2 bind_role_step, io[0]=3 owner_set, io[0]=4 blk_xfer_admit,
;;   io[0]=5 sys_bounce_enter_locked, io[0]=6 load_owner(idx=io[1] -> io[2..3]).
(def aos_a64_vio_ops ((ks (slice u8 mut)) (vio (slice u8 mut)) (io (slice u8 mut))) -> i64
  (if (or (< (len ks) 208) (< (len vio) 4376) (< (len io) 32)) (return -1))
  (let ((op i64 (load-u64 io 0)))
    (if (= op 1) (return (call-leaf aos_a64_vio_probe_step vio io)))
    (if (= op 2) (return (call-leaf aos_a64_vio_bind_role_step vio io)))
    (if (= op 3) (return (call-leaf aos_a64_vio_owner_set vio (load-u64 io 8) (load-u64 io 16) (load-u64 io 24))))
    (if (= op 4) (return (call-leaf aos_a64_vio_blk_xfer_admit ks vio io)))
    (if (= op 5) (return (call-leaf aos_a64_vio_sys_bounce_enter ks vio io)))
    (if (= op 6)
      (let ((idx i64 (load-u64 io 8)))
        (if (or (< idx 0) (>= idx 3)) (return -1))
        (let* ((vb i64 (+ 4096 (* idx 48)))
               (oq i64 (atomic-load-acq-u64 vio (+ vb 16)))
               (og i64 (atomic-load-acq-u64 vio (+ vb 24))))
          (put-u64! io 16 (bit-and oq 4294967295))
          (put-u64! io 24 og)
          (return 0))))
    (return -1)))

;; Unified SYS_BLK_IO pre-admit leaf: routes op, checks live owner/quarantine in vio[4376], and validates sector/length.
;; Transforms io[64] into (idx, wdom, mmio_base, owner_slot, dma_quar, need_xfer, arg_rc, 0); returns 0 or errno.
(def aos_a64_vio_sys_admit_pre ((doms (slice u8)) (vio (slice u8)) (io (slice u8 mut))) -> i64
  (if (or (< (len doms) 20864) (< (len vio) 4376) (< (len io) 64)) (return -22))
  (let* ((cslot i64 (load-u64 io 0))
         (cdom i64 (load-u64 io 8))
         (cgen i64 (load-u64 io 16))
         (op i64 (load-u64 io 24))
         (a1 i64 (load-u64 io 32))
         (a2 i64 (load-u64 io 40))
         (route i64 (call-leaf aos_a64_vio_sys_route_op cslot cdom cgen op)))
    (if (< route 0) (return route))
    (let* ((idx i64 (bit-and route 255))
           (wdom i64 (bit-and (shr route 8) 255))
           (db i64 (* cslot 1304))
           (vb i64 (+ 4096 (* idx 48)))
           (oq i64 (atomic-load-acq-u64 vio (+ vb 16)))
           (oslot_u i64 (bit-and oq 4294967295))
           (oslot i64 (if (>= oslot_u 2147483648) (- oslot_u 4294967296) oslot_u))
           (dquar i64 (bit-and (shr oq 32) 4294967295))
           (ogen i64 (atomic-load-acq-u64 vio (+ vb 24)))
           (used i64 (load-u32 doms db))
           (st i64 (load-u32 doms (+ db 4))))
      (if (or (= used 0) (< st 1) (> st 3) (= (load-u64 doms (+ db 88)) 0)
              (!= (load-u32 doms (+ db 8)) wdom)
              (!= (load-u64 doms (+ db 48)) cgen) (!= oslot cslot) (!= ogen cgen)
              (!= (bit-and (atomic-load-acq-u64 vio (+ vb 16)) 4294967295) oslot_u))
        (return -1))
      (let ((arc i64 (call-leaf aos_a64_vio_sys_check_io_args op a1 a2)))
        (put-u64! io 0 idx)
        (put-u64! io 8 wdom)
        (put-u64! io 16 (load-u64 vio vb))
        (put-u64! io 24 oslot)
        (put-u64! io 32 dquar)
        (put-u64! io 40 (if (and (or (= op 2) (= op 3)) (!= a2 0)) 1 0))
        (put-u64! io 48 arc)
        (return 0)))))
