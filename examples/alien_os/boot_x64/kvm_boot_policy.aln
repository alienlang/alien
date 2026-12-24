;; Shared by both VMMs. KVM_EXIT_IO_IN=0, OUT=1. Only THR accepts batches or
;; negotiated wide writes, never while DLAB selects the divisor latch.
(def boot_port_allowed ((port i64) (dir i64) (size i64) (count i64) (packed_tx i64) (dlab i64)) -> i64
  (if (or (= count 0) (u> dir 1)) (return 0))
  (if (= port 0x604) (return (if (and (= count 1) (= dir 1) (= size 2)) 1 0)))
  (if (or (u< port 0x3f8) (u> port 0x3ff)) (return 0))
  (if (= dir 0) (return (if (and (= count 1) (= size 1)) 1 0)))
  (let ((reg i64 (- port 0x3f8)))
    (if (!= count 1) (return (if (and (u<= count 16) (= reg 0) (= dlab 0) (= size 1)) 1 0)))
    (if (= size 1) (return (if (and (!= reg 5) (!= reg 6)) 1 0)))
    (return (if (and (= reg 0) (= dlab 0) (!= packed_tx 0) (or (= size 2) (= size 4))) 1 0))))

;; Pin field widths before multiplying. Validate the full half-open span before
;; either caller forms a payload pointer; 2352 is sizeof(struct kvm_run).
(def boot_payload_ok ((size i64) (count i64) (off u64) (map_size u64)) -> i64
  (if (or (u> size 255) (u> count 0xffffffff)) (return 0))
  (let ((bytes i64 (* count size)))
    (return (if (and (u>= off 2352) (u<= off map_size) (u<= bytes (- map_size off))) 1 0))))

;; Decode one stopped vCPU's KVM_EXIT_IO exactly once. Only publish the event
;; after both the port and the entire data span pass. The host supplies the
;; mapping base separately for pointer arithmetic, not a guest address.
(def boot_io_event ((run (slice u8)) (base u64) (packed_tx i64) (lcr i64) (evt (slice u8 mut)) (seen i64)) -> i64
  (if (or (slice-null? run) (< (len run) 2352) (slice-null? evt) (< (len evt) 48)) (return -2))
  (let ((dir i64 (at run 32)) (size i64 (at run 33)) (port i64 (load-u16 run 34))
        (count i64 (load-u32 run 36)) (off u64 (load-u64 run 40)))
    (if (= (call-leaf boot_port_allowed port dir size count packed_tx (bit-and lcr 128)) 0) (return -1))
    (if (= (call-leaf boot_payload_ok size count off (len run)) 0) (return -2))
    (put-u64! evt 0 port)
    (put-u64! evt 8 dir)
    (put-u64! evt 16 size)
    (put-u64! evt 24 count)
    (put-u64! evt 32 (+ base off))
    (put-u64! evt 40 seen)
    (return 0)))

;; Hot reset slot lies strictly between the two supervisor witness pages.
(def boot_hybrid_span_valid ((start u64) (end u64)) -> i64
  (return (if (and (u> start 0x7000) (u<= end 0x7fe000) (u< start end)
                   (= (bit-and (bit-or start end) 4095) 0)) 1 0)))

;; Read/write the unaligned little-endian words at the warm benchmark boundary.
(def boot_rd16 ((data (slice u8))) -> i64 (return (load-u16 data 0)))
(def boot_rd64 ((data (slice u8))) -> u64 (return (load-u64 data 0)))
(def boot_wr64 ((data (slice u8 mut)) (word u64)) -> i64
  (put-u64! data 0 word)
  (return 0))
