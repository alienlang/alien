;;; Shared pre-KVM ELF64 policy for kvm_boot and warm_kvm_bench. The warm loader
;;; has already checked the ELF header, Xen note, segment types, flags and sizes.
;;; Codes 1..12 index the messages in kvm_boot_elf.aln, 13 rejects invalid inputs, negatives need formatting.

;; Match the little-endian Elf64_Phdr records read by bw_elf_prep_hdr.
(struct-layout BootPhdr
  (kind u32) (flags u32) (offset u64) (vaddr u64) (paddr u64)
  (filesz u64) (memsz u64) (align u64))

;; One bit per header replaces the span array. Visit only earlier nonempty loads,
;; lowest bit first, to preserve the first failing diagnostic in file order.
(def- boot_elf_overlap ((phdrs (slice u8)) (seen i64) (addr i64) (end i64)
                        (pg_start i64) (pg_end i64) (flags i64)) -> i64
  (let ((mask i64 seen))
    (while (!= mask 0)
      (let* ((j i64 (* (ctz mask) (sizeof BootPhdr)))
             (prev_addr i64 (field-get BootPhdr paddr phdrs j))
             (prev_end i64 (+ prev_addr (field-get BootPhdr memsz phdrs j)))
             (prev_pg_start i64 (bit-and prev_addr -4096))
             (prev_pg_end i64 (bit-and (+ prev_end 4095) -4096))
             (prev_flags i64 (field-get BootPhdr flags phdrs j)))
        (if (and (u< addr prev_end) (u< prev_addr end)) (return 11))
        (if (and (u< pg_start prev_pg_end) (u< prev_pg_start pg_end)
                 (!= (bit-and (bit-xor flags prev_flags) 3) 0))
          (return 12)))
      (set! mask (bit-and mask (- mask 1))))
    (return 0)))

;; Return the count and last page interval of file-backed writable loads only
;; on success. On -2 return the offending address and memory size for stderr.
(def boot_elf_validate ((phdrs (slice u8)) (phnum i64) (file_size i64) (ram_size i64)
                        (entry i64) (elf_entry i64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? phdrs) (slice-null? out) (< (len out) 24)
          (= phnum 0) (u> phnum 64) (< (len phdrs) (* phnum (sizeof BootPhdr))))
    (return 13))
  (if (!= entry elf_entry) (return 1))
  (if (u>= entry ram_size) (return -1))
  (let ((i i64 0) (seen i64 0) (covered i64 0) (rw_count i64 0) (rw_start i64 0) (rw_end i64 0))
    (while (< i phnum)
      (let* ((off i64 (* i (sizeof BootPhdr)))
             (offset i64 (field-get BootPhdr offset phdrs off))
             (filesz i64 (field-get BootPhdr filesz phdrs off)))
        ;; Even non-load records must fit in the file. Subtract only after checking the base.
        (if (or (u> offset file_size) (u> filesz (- file_size offset))) (return 2))
        (if (= (field-get BootPhdr kind phdrs off) 1)
          (let ((flags i64 (field-get BootPhdr flags phdrs off))
                (addr i64 (field-get BootPhdr paddr phdrs off))
                (align i64 (field-get BootPhdr align phdrs off))
                (memsz i64 (field-get BootPhdr memsz phdrs off)))
            (if (= (bit-and flags 3) 3) (return 3))
            (if (= (bit-and flags 4) 0) (return 4))
            (if (!= addr (field-get BootPhdr vaddr phdrs off)) (return 5))
            (if (or (= align 0) (!= (bit-and align (- align 1)) 0)) (return 6))
            (if (u< align 4096) (return 7))
            (if (!= (bit-and (bit-xor offset addr) (- align 1)) 0) (return 8))
            (if (u> filesz memsz) (return 13))
            (if (!= memsz 0)
              (progn
                (if (or (u< addr 4096) (u>= addr ram_size) (u> memsz (- ram_size addr)))
                  (progn (put-u64! out 8 addr) (put-u64! out 16 memsz) (return -2)))
                (let* ((end i64 (+ addr memsz))
                       (pg_start i64 (bit-and addr -4096))
                       (pg_end i64 (bit-and (+ end 4095) -4096)))
                  ;; PVH [0x6000,0x7000) and low and high witness pages are reserved.
                  (if (and (u< addr 28672) (u< 24576 end)) (return 9))
                  (if (or (and (u< addr 32768) (u< 28672 end))
                          (and (u< addr 8388608) (u< 8380416 end)))
                    (return 10))
                  (let ((rc i64 (call-leaf boot_elf_overlap phdrs seen addr end pg_start pg_end flags)))
                    (if (!= rc 0) (return rc)))
                  (set! seen (bit-or seen (shl 1 i)))
                  (if (and (!= (bit-and flags 2) 0) (u> filesz 0))
                    (progn (set! rw_count (+ rw_count 1)) (set! rw_start pg_start) (set! rw_end pg_end)))
                  (if (and (!= (bit-and flags 1) 0) (u>= entry addr) (u< entry (+ addr filesz)))
                    (set! covered 1))))))))
      (set! i (+ i 1)))
    (if (= covered 0) (return -3))
    (put-u64! out 0 rw_count)
    (put-u64! out 8 rw_start)
    (put-u64! out 16 rw_end)
    (return 0)))
