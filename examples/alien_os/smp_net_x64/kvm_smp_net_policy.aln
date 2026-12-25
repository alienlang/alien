;;; x86-64 host storage and admission policy. The shim's ksn_get_ptrs returns
;;; borrowed views of these hidden, process-lifetime symbols. check_uapi_pins.aln
;;; checks the Linux/pthread ABI at build time; no guest controls these extents.
;; vm: ncpu 0, unblock mask 4, vCPU fds 8, kvm_run 24, run size 56, RAM 64, threads 72, barrier 104, why 136.
;; opt: vCPU pins 0, device CPU 16, wire CPU 20, poll mode 24, timeout 28. com1: mutex 0, script 40, state 64,
;; line 192, stdin 705. vnet: device 0, TX snapshot 400. kimg: size 0, entry 8, span count 16, LoadSpans 24.
(static-buf vm 392 :align 64 :export)
(static-buf opt 32 :align 16 :export)
(static-buf com1 1024 :align 64 :export)
(static-buf vnet 1968 :align 64 :export)
(static-buf kimg 3608 :align 64 :export)

;; A staged record is not counted until both its bounds and page permissions pass.
(struct-layout LoadSpan
  (lo u64) (hi u64) (file_hi u64) (pg_lo u64) (pg_hi u64) (off u64) (flags u32))

;; Different W/X bits must never share a page, even for byte-disjoint loads.
(def- page_conflict ((spans (slice u8)) (n i64) (first i64) (limit i64) (flags i64)) -> i64
  (let ((j i64 0))
    (while (< j n)
      (let ((p i64 (* j (sizeof LoadSpan))))
        (if (u> p (* 63 (sizeof LoadSpan))) (return 1))
        (if (and (u< first (field-get LoadSpan pg_hi spans p))
                 (u< (field-get LoadSpan pg_lo spans p) limit)
                 (!= (bit-and (bit-xor flags (field-get LoadSpan flags spans p)) 3) 0))
          (return 1)))
      (set! j (+ j 1)))
    (return 0)))

;; Admit nonempty PT_LOADs only below the domain pool. Check the distinct
;; virtio-net DMA exclusion first to preserve the loader's diagnostics.
(def- record_load ((img (slice u8)) (ph i64) (spans (slice u8 mut)) (n i64)) -> i64
  (let* ((flags i64 (load-u32 img (+ ph 4)))
         (a i64 (load-u64 img (+ ph 24)))
         (filesz i64 (load-u64 img (+ ph 32)))
         (memsz i64 (load-u64 img (+ ph 40))))
    (if (= memsz 0) (return 0))
    (if (= (bit-and flags 4) 0) (return -2))
    (if (or (u>= a 0x4000000) (u> memsz (- 0x4000000 a))) (return -3))
    (let* ((end i64 (+ a memsz))
           (first i64 (bit-and a -4096))
           (limit i64 (bit-and (+ end 4095) -4096))
           (p i64 (* n (sizeof LoadSpan))))
      (if (u> p (* 63 (sizeof LoadSpan))) (return -1))
      (if (and (u< a (+ 0x1800000 0x43000)) (u> end 0x1800000)) (return -4))
      (if (u> end 0x1000000) (return -5))
      (if (!= (call-leaf page_conflict spans n first limit flags) 0) (return -6))
      (field-put! LoadSpan lo spans p a)
      (field-put! LoadSpan hi spans p end)
      (field-put! LoadSpan file_hi spans p (+ a filesz))
      (field-put! LoadSpan pg_lo spans p first)
      (field-put! LoadSpan pg_hi spans p limit)
      (field-put! LoadSpan off spans p (load-u64 img (+ ph 8)))
      (field-put! LoadSpan flags spans p flags)
      (return 1))))

;; The caller performs the complementary PT_LOAD, disjointness and executable
;; PVH-entry checks before opening KVM. On error publish no usable span count.
(def- validate_loads ((img (slice u8)) (entry i64) (image (slice u8 mut))) -> i64
  (if (or (slice-null? image) (< (len image) (+ 24 (* 64 (sizeof LoadSpan))))) (return -1))
  (put-u32! image 16 0)
  (if (or (slice-null? img) (< (len img) 64)) (return -1))
  (let* ((ph i64 (load-u64 img 32)) (count i64 (load-u16 img 56)) (n i64 0))
    (if (or (= count 0) (> count 64) (u< ph 64) (u> ph (len img))
            (u> (* count 56) (- (len img) ph))) (return -1))
    (slice-sub spans image 24 (* 64 (sizeof LoadSpan)))
    (while (> count 0)
      (let ((off i64 (load-u64 img (+ ph 8))) (filesz i64 (load-u64 img (+ ph 32))))
        (if (or (u> off (len img)) (u> filesz (- (len img) off))) (return -1)))
      (if (= (load-u32 img ph) 1)
        (let ((added i64 (call-leaf record_load img ph spans n)))
          (if (< added 0) (return added))
          (set! n (+ n added))))
      (set! ph (+ ph 56))
      (set! count (- count 1)))
    (put-u64! image 0 (len img))
    (put-u64! image 8 entry)
    (put-u32! image 16 n)
    (return 0)))

;; Always target the same storage as ksn_get_ptrs, never a caller-supplied address.
(def ksn_elf_validate_loads ((img (slice u8)) (entry i64)) -> i64
  (return (call-leaf validate_loads img entry kimg)))

;; KVM_EXIT_IO snapshot: width and count are bounded before multiplication.
;; Return 1 for shutdown, 2 for UART or a negative reason. No other port is live.
(def ksn_io_policy ((dir i64) (width i64) (port i64) (count i64) (off i64) (extent i64)) -> i64
  (if (or (u> dir 1) (and (!= width 1) (!= width 2) (!= width 4))
          (= count 0) (u> count 0xffffffff)) (return -1))
  (let ((total i64 (* width count)))
    (if (or (< extent 2352) (u< off 2352) (u> off extent) (u> total (- extent off))) (return -2)))
  (if (= port 0x604)
    (return (if (and (= dir 1) (= width 2) (= count 1)) 1 -3)))
  (if (and (u>= port 0x3f8) (u<= port 0x3ff))
    (return (if (= width 1) 2 -4)))
  (return -5))

;; Snapshot the anonymous kvm_run.io record once for both policy and dispatch.
(def ksn_io_exit ((run (slice u8)) (snapshot (slice u8 mut))) -> i64
  (if (or (< (len run) 2352) (< (len snapshot) 16)) (return -2))
  (put-u64! snapshot 0 (mmio-load-u64 run 32))
  (put-u64! snapshot 8 (mmio-load-u64 run 40))
  (return (call-leaf ksn_io_policy (at snapshot 0) (at snapshot 1) (load-u16 snapshot 2)
                     (load-u32 snapshot 4) (load-u64 snapshot 8) (len run))))

;; Build-time witness, linked as main() of a probe: kvm_smp_net_{kvm,vmm}.aln read kimg spans at these literals.
(def ksn_layout_check () -> i64
  (return (if (and (= (sizeof LoadSpan) 56) (= (offsetof LoadSpan lo) 0) (= (offsetof LoadSpan hi) 8)
                   (= (offsetof LoadSpan file_hi) 16) (= (offsetof LoadSpan off) 40) (= (offsetof LoadSpan flags) 48)
                   (= (len kimg) (+ 24 (* 64 (sizeof LoadSpan)))))
            0 1)))
