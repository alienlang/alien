;;; tests/db_mobile/posix_cases/wb_hooks.als -- What stands between adm_store_posix_s.als and libc in the POSIX adapter whitebox.
;;; The runner sends the adapter's own calls of close, pread, fstat, fstatat, fstatvfs, fdatasync, fsync, readdir and calloc here. Each
;;; hook fails, changes or records a call as the words below say, and otherwise forwards it. These are leaves because some calls
;;; come from small threads that an Alien runtime does not know. The suite reads and writes the words through wb_word.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir --allow-extern-leaf <the leaves below>. The runner then renames errno_cell to
;;; __errno_location, whose name a leaf cannot spell.

(extern-leaf c-close "close" ((fd i32)) -> i32)
(extern-leaf c-pread "pread" ((fd i32) (buf i64) (n i64) (off i64)) -> i64)
(extern-leaf c-fstat "fstat" ((fd i32) (st i64)) -> i32)
(extern-leaf c-fstatat "fstatat" ((fd i32) (nm i64) (st i64) (flags i32)) -> i32)
(extern-leaf c-fstatvfs "fstatvfs" ((fd i32) (v i64)) -> i32)
(extern-leaf c-fdatasync "fdatasync" ((fd i32)) -> i32)
(extern-leaf c-fsync "fsync" ((fd i32)) -> i32)
(extern-leaf c-readdir "readdir" ((dir i64)) -> i64)
(extern-leaf c-calloc "calloc" ((k u64) (n u64)) -> i64)
(extern-leaf c-fcntl "fcntl" ((fd i32) (cmd i32)) -> i32)
(extern-leaf c-errno "errno_cell" () -> i64)
(extern-leaf delete-contents "delete_edition_contents_except_depth" ((st i64) (fd i32) (keep i64) (staging i32)) -> i32)

;; Calls counted: fstat, and close of a descriptor that was not open.
(static-i64 n_stats 0)
(static-i64 bad_closes 0)
;; Position of the call to fail with EIO, counting from 1; 0 is none. A close that fails still closes.
(static-i64 fail_stat 0)
(static-i64 fail_read 0)
(static-i64 fail_close 0)
;; fstatvfs: when space_fail is not 0, the first space_fail calls fail and the next report seven free blocks of 512 bytes.
(static-i64 space_calls 0)
(static-i64 space_fail 0)
;; Edition whose identity is lost: 1 fails the first fstat of inode pick_ino, and 2 makes fstatat report another inode for it.
(static-i64 pick_ino 0)
(static-i64 pick_fault 0)
(static-i64 pick_stats 0)
;; Makes fstat and fstatat report a size of -2.
(static-i64 negative_size 0)
;; Order and targets of the syncs while track is on, see note.
(static-i64 track 0)
(static-i64 sync_count 0)
(static-i64 sync_kinds 0)
(static-i64 sync_mode -1)
(static-i64 sync_fd -1)
(static-i64 sync_closed 0)
(static-buf sync_file 144 :align 8)
(static-buf sync_dir 144 :align 8)
;; Makes readdir fail with EIO.
(static-i64 fail_readdir 0)
;; Position of the calloc that returns NULL, counting from 1; 0 is none.
(static-i64 fail_calloc 0)

;; Addresses of the words, in the order of hook-names in wb_kit.aln, and last that of the thread body below.
(static-data words (array u64 22)
  ((static-addr n_stats) (static-addr bad_closes) (static-addr fail_stat) (static-addr fail_read) (static-addr fail_close)
   (static-addr space_calls) (static-addr space_fail) (static-addr pick_ino) (static-addr pick_fault) (static-addr pick_stats)
   (static-addr negative_size) (static-addr track) (static-addr sync_count) (static-addr sync_kinds) (static-addr sync_mode)
   (static-addr sync_fd) (static-addr sync_closed) (static-addr sync_file) (static-addr sync_dir) (static-addr fail_readdir)
   (leaf-addr wb_delete_thread) (static-addr fail_calloc))
  :ro)

;; Address i of the table.
(def wb_word ((i i64)) -> i64 (return (table-ref words i)))

;; Typed views of an address handed over by C.
(def- longs ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- ints ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))

;; Loads the 64-bit word at p.
(def- load-word ((p i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf longs p) (return (ptr-load-u64 a z))))

;; Stores v in the 64-bit word at p.
(def- store-word ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf longs p) (ptr-put-u64! a z v) (return 0)))

;; errno, and a store to it.
(def- errno () -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf ints (call-leaf c-errno)) (return (ptr-load-u32 a z))))
(def- set-errno ((e i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf ints (call-leaf c-errno)) (ptr-put-u32! a z e) (return 0)))

;; The result of a call that fails with EIO.
(def- eio () -> i64 (call-leaf set-errno 5) (return -1))

;; close(2). The descriptor is always closed, whatever the result says.
(def wb_close ((fd i32)) -> i32
  (let ((r i64 (call-leaf c-close fd)))
    (if (and (!= r 0) (= (call-leaf errno) 9)) (static-set! bad_closes (+ (static-get bad_closes) 1)))
    (if (!= (static-get fail_close) 0)
      (progn
        (static-set! fail_close (- (static-get fail_close) 1))
        (if (= (static-get fail_close) 0) (return (call-leaf eio)))))
    (return r)))

;; pread(2).
(def wb_pread ((fd i32) (buf i64) (n i64) (off i64)) -> i64
  (if (!= (static-get fail_read) 0)
    (progn
      (static-set! fail_read (- (static-get fail_read) 1))
      (if (= (static-get fail_read) 0) (return (call-leaf eio)))))
  (return (call-leaf c-pread fd buf n off)))

;; fstat(2). On 64-bit Linux st_ino is at 8 and st_size at 48.
(def wb_fstat ((fd i32) (st i64)) -> i32
  (static-set! n_stats (+ (static-get n_stats) 1))
  (if (!= (static-get fail_stat) 0)
    (progn
      (static-set! fail_stat (- (static-get fail_stat) 1))
      (if (= (static-get fail_stat) 0) (return (call-leaf eio)))))
  (let ((r i64 (call-leaf c-fstat fd st)))
    (if (!= r 0) (return r))
    (if (!= (static-get negative_size) 0) (call-leaf store-word (+ st 48) -2))
    (if (and (!= (static-get pick_fault) 0) (= (call-leaf load-word (+ st 8)) (static-get pick_ino)))
      (progn
        (static-set! pick_stats (+ (static-get pick_stats) 1))
        (if (and (= (static-get pick_stats) 1) (= (static-get pick_fault) 1)) (return (call-leaf eio)))))
    (return r)))

;; fstatat(2).
(def wb_fstatat ((fd i32) (nm i64) (st i64) (flags i32)) -> i32
  (let ((r i64 (call-leaf c-fstatat fd nm st flags)))
    (if (!= r 0) (return r))
    (if (!= (static-get negative_size) 0) (call-leaf store-word (+ st 48) -2))
    (let ((ino i64 (call-leaf load-word (+ st 8))))
      (if (and (= (static-get pick_fault) 2) (= ino (static-get pick_ino))) (call-leaf store-word (+ st 8) (bit-xor ino 1))))
    (return r)))

;; fstatvfs(3). On 64-bit Linux f_frsize is at 8 and f_bavail at 32.
(def wb_fstatvfs ((fd i32) (v i64)) -> i32
  (if (= (static-get space_fail) 0) (return (call-leaf c-fstatvfs fd v)))
  (static-set! space_calls (+ (static-get space_calls) 1))
  (if (<= (static-get space_calls) (static-get space_fail)) (return (call-leaf eio)))
  (call-leaf store-word (+ v 8) 512)
  (call-leaf store-word (+ v 32) 7)
  (return 0))

;; Notes up to seven syncs as the bytes of sync_kinds, first call lowest: 1 for fdatasync, 2 for fsync. An fdatasync leaves the
;; identity of its file in sync_file with its access mode, an fsync that of its directory in sync_dir and whether the file's
;; descriptor is closed by then. errno survives.
(def- note ((fd i64) (kind i64)) -> i64
  (if (or (= (static-get track) 0) (>= (static-get sync_count) 7)) (return 0))
  (let ((saved i64 (call-leaf errno)))
    (static-set! sync_kinds (bit-or (static-get sync_kinds) (shl kind (* 8 (static-get sync_count)))))
    (static-set! sync_count (+ (static-get sync_count) 1))
    (if (= kind 1)
      (progn
        (static-set! sync_fd fd)
        (static-set! sync_mode (if (= (call-leaf c-fstat fd (table-ref words 17)) 0) (bit-and (call-leaf c-fcntl fd 3) 3) -2)))
      (progn
        (if (!= (call-leaf c-fstat fd (table-ref words 18)) 0) (call-leaf store-word (+ (table-ref words 18) 8) 0))
        (static-set! sync_closed
          (if (and (>= (static-get sync_fd) 0) (< (call-leaf c-fcntl (static-get sync_fd) 1) 0) (= (call-leaf errno) 9)) 1 0))))
    (call-leaf set-errno saved)
    (return 0)))

;; fdatasync(2) and fsync(2).
(def wb_fdatasync ((fd i32)) -> i32 (call-leaf note fd 1) (return (call-leaf c-fdatasync fd)))
(def wb_fsync ((fd i32)) -> i32 (call-leaf note fd 2) (return (call-leaf c-fsync fd)))

;; calloc(3).
(def wb_calloc ((k u64) (n u64)) -> i64
  (if (!= (static-get fail_calloc) 0)
    (progn
      (static-set! fail_calloc (- (static-get fail_calloc) 1))
      (if (= (static-get fail_calloc) 0) (return 0))))
  (return (call-leaf c-calloc k n)))

;; readdir(3). It also fails when errno is set before the call, and sets errno after a success, so the adapter must clear it.
(def wb_readdir ((dir i64)) -> i64
  (if (or (!= (static-get fail_readdir) 0) (!= (call-leaf errno) 0)) (progn (call-leaf set-errno 5) (return 0)))
  (let ((entry i64 (call-leaf c-readdir dir)))
    (if (!= entry 0) (call-leaf set-errno 5))
    (return entry)))

;; Thread body on a small stack: deletes everything in the edition that the two words at args name as store and descriptor. Returns
;; 0, or args if the delete failed.
(def wb_delete_thread ((args i64)) -> i64
  (return (if (= (call-leaf delete-contents (call-leaf load-word args) (call-leaf load-word (+ args 8)) 0 1) 0) 0 args)))
