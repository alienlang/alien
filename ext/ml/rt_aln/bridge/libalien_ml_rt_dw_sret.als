;;; Typed Alien-S aggregate returns and registry root for the DW stream bridge.
;;; Hosted exports reject by-value C aggregate returns, so the three rt_dw_source_*_open entry
;;; points live here: a 32-byte vtable rides the hidden sret slot, in rdi on SysV AMD64 and in
;;; x8 on AAPCS64, while the hosted fill helpers keep every open decision and set errno last.
;;; The compiler reserves the rt_ prefix, so the leaves carry alien_ml_dw_* link names and the
;;; shared-library link aliases them to the public spellings.
(static-i64 dw-root 0 :atomic)

;; Loads the registry address the hosted bridge published, or zero before initialization.
(def ml_dw_root_load () -> i64
  (return (static-atomic-load-acq dw-root)))

;; Publishes the first registry for a pid without exposing a writable static address.
(def ml_dw_root_cas ((old i64) (new i64)) -> i64
  (return (static-atomic-cas! dw-root old new)))

(extern-c file_fill ((out (slice u8 mut)) (path i64)) -> i32 "ml_dw_source_file_fill")
(extern-c fd_fill ((out (slice u8 mut)) (fd i32)) -> i32 "ml_dw_source_fd_fill")
(extern-c mem_fill ((out (slice u8 mut)) (buf i64) (len u64)) -> i32 "ml_dw_source_mem_fill")

;; rt_dw_source_file_open, returning an all-zero vtable on failure.
(def dw_file_open ((path i64))
  -> (c-struct RtDwSource (read_batch u64) (rewind u64) (close u64) (ctx u64))
  (attrs (link-name "alien_ml_dw_source_file_open"))
  (local-buf out 32)
  (file_fill out path)
  (return (load-u64 out 0) (load-u64 out 8) (load-u64 out 16) (load-u64 out 24)))

;; rt_dw_source_fd_open, which owns a duplicate of the descriptor.
(def dw_fd_open ((fd i32))
  -> (c-struct RtDwSource (read_batch u64) (rewind u64) (close u64) (ctx u64))
  (attrs (link-name "alien_ml_dw_source_fd_open"))
  (local-buf out 32)
  (fd_fill out fd)
  (return (load-u64 out 0) (load-u64 out 8) (load-u64 out 16) (load-u64 out 24)))

;; rt_dw_source_mem_open, which borrows the caller's immutable bytes.
(def dw_mem_open ((buf i64) (len u64))
  -> (c-struct RtDwSource (read_batch u64) (rewind u64) (close u64) (ctx u64))
  (attrs (link-name "alien_ml_dw_source_mem_open"))
  (local-buf out 32)
  (mem_fill out buf len)
  (return (load-u64 out 0) (load-u64 out 8) (load-u64 out 16) (load-u64 out 24)))
