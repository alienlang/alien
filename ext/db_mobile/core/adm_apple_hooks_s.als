;;; Allocation-free policy for the Darwin hooks, also compiled on Linux for byte-level tests.

;; Exact bplist00 serialization of the string "com.apple.backupd", including its offset table and trailer.
(const-table adm_apple_backup_plist (array u8 61)
  (;; Header, extended-length ASCII string, and the offset-table entry.
   98 112 108 105 115 116 48 48
   95 16 17 99 111 109 46 97 112 112 108 101 46 98 97 99 107 117 112 100
   8
   ;; Trailer: offset and reference widths, object count, root index and offset-table position.
   0 0 0 0 0 0 1 1
   0 0 0 0 0 0 0 1
   0 0 0 0 0 0 0 0
   0 0 0 0 0 0 0 28))

;; Reuse the store's boot-id alphabet, trimming, capacity check and overlap-safe copy.
(extern-leaf adm_sp_s_boot_take ((out (slice u8 mut)) (raw (slice u8))) -> i64)

;; Validate the C string before either path hook performs I/O.
(def adm_apple_s_path_status ((path (ptr u8))) -> i64
  (return (if (or (ptr-null? path) (= (ptr-load-u8 path 0) 0)) -1 0)))

;; Write the complete xattr payload and return its size, or ADM_ERR_BAD_ARG without a write.
(def adm_apple_s_backup_plist ((out (slice u8 mut))) -> i64
  (if (or (slice-null? out) (< (len out) 61)) (return -1))
  (let ((i i64 0))
    (while (< i 61)
      (put! out i (table-ref adm_apple_backup_plist i))
      (set! i (+ i 1))))
  (return 61))

;; Bound the NUL search by sysctl's returned size, then apply the shared boot-id rules.
(def adm_apple_s_boot_id ((out (slice u8 mut)) (raw (slice u8))) -> i64
  (if (or (slice-null? raw) (<= (len raw) 0) (> (len raw) 129)) (return 0))
  (let ((n i64 0))
    (while (and (< n (len raw)) (!= (at raw n) 0))
      (set! n (+ n 1)))
    (let ((boot (slice u8) (slice-sub raw 0 n)))
      (return (if (> (call-leaf adm_sp_s_boot_take out boot) 0) 1 0)))))

;; An unavailable or unlimited jetsam reading uses the all-bits-set sentinel.
(def adm_apple_s_memory ((avail u64)) -> u64
  (return (if (= avail 0) -1 avail)))
