;;; Outside package consumer: eager symbol relocations keep both public Release entries live.
(extern-data load "am_ios_host_load_bytecode")
(extern-data invoke "am_vm_invoke")

;; Write complete addresses into the caller's poisoned slots; checked stores reject a short buffer.
(def ios_pkg_refs ((out (slice u8 mut))) -> i64
  (put-u64! out 0 (extern-addr load))
  (put-u64! out 8 (extern-addr invoke))
  (return 0))
