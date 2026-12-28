;;; tests/ml/cpu/w23_pure_drivers/path_guard.als -- Cases of ext/ml/rt_path_guard.h and ext/ml/rt_safetensors.h:
;;;
;;;   driver pg   SANDBOX           path-guard cases, one [PASS] or [FAIL] line each
;;;   driver pgmt SANDBOX           8 threads commit into one session, then race its first safetensors request
;;;   driver st   SESSDIR PATH...   one "PATH OK ..." or "PATH ERR CODE ..." line per file
;;;
;;; The drv_* functions are the runtime's own static ones: m14_w34_safety_safetensors_test.aln compiles the runtime, makes them
;;; global and changes their rt_ prefix, which Typed Alien-S reserves. The sizeof_*, state_*, ref_*, dtype_*, file_* and stat_*
;;; leaves are the runtime's struct layout, which w52_pure_drivers/runtime_facts.aln reads from its debug info. The test also turns
;;; libc_errno_location into __errno_location, a name that Typed Alien-S reserves. The C part is
;;; built plainly, with ASan and UBSan, or with TSan. This driver is never instrumented: each path, name and result block that
;;; it hands over is an exact-size block from the sanitizer's own malloc, so an overrun by the C part is still seen.

(extern-leaf c_errno "libc_errno_location" () -> i64)
(extern-leaf c_dlsym "dlsym" ((lib i64) (name i64)) -> i64)
(extern-leaf pg_resolve "drv_pg_resolve" ((s i64) (p i64) (wr i64) (ref i64) (code i64) (msg i64)) -> i64)
(extern-leaf pg_resolve_n "drv_pg_resolve_n" ((s i64) (p i64) (n i64) (wr i64) (ref i64) (code i64) (msg i64)) -> i64)
(extern-leaf pg_release "drv_pg_release" ((ref i64)) -> i64)
(extern-leaf pg_open_read "drv_pg_open_read" ((ref i64)) -> i64)
(extern-leaf pg_create_tmp "drv_pg_create_tmp" ((ref i64) (tag i64) (tmp i64) (n i64)) -> i64)
(extern-leaf pg_commit_tmp "drv_pg_commit_tmp" ((ref i64) (tmp i64) (msg i64)) -> i64)
(extern-leaf pg_cleanup "drv_pg_cleanup_session" ((s i64)) -> i64)
(extern-leaf st_state "drv_st_state" ((s i64)) -> i64)
(extern-leaf st_side_get "drv_st_side_get" ((s i64)) -> i64)
(extern-leaf st_teardown "drv_safetensors_teardown" ((s i64)) -> i64)
(extern-leaf st_open "drv_st_open_single_into" ((s i64) (path i64) (f i64) (code i64) (err i64) (n i64)) -> i64)
(extern-leaf st_close "drv_st_close_file" ((f i64)) -> i64)
(extern-leaf c_fstat "fstat" ((fd i64) (b i64)) -> i64)
(extern-leaf c_fstatat "fstatat" ((fd i64) (path i64) (b i64) (flags i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_mkdir "mkdir" ((path i64) (mode i64)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64) (mode i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_unlink "unlink" ((path i64)) -> i64)
(extern-leaf c_symlink "symlink" ((target i64) (path i64)) -> i64)
(extern-leaf c_realpath "realpath" ((path i64) (out i64)) -> i64)
(extern-leaf c_getuid "getuid" () -> i64)
(extern-leaf c_setenv "setenv" ((name i64) (v i64) (over i64)) -> i64)
(extern-leaf c_unsetenv "unsetenv" ((name i64)) -> i64)
(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (fn i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (ret i64)) -> i64)

;; Open flags and errors of x86-64 Linux, the only host that runs this driver.
(def- o_directory () -> i64 (return 0x90000)) ; O_RDONLY | O_DIRECTORY | O_CLOEXEC
(def- o_truncate () -> i64 (return 577)) ; O_WRONLY | O_CREAT | O_TRUNC
(def- at_symlink_nofollow () -> i64 (return 256))
(def- enoent () -> i64 (return 2))
(def- eloop () -> i64 (return 40))
(def- last_error () -> i64 (return (call-leaf ldi (call-leaf c_errno))))
;; A C function's bool result, whose upper bits are undefined.
(def- bool8 ((v i64)) -> i64 (return (bit-and v 255)))
;; Resolves the n bytes at p, or the C string at p when n is negative. The result is 1 or 0.
(def- resolve ((s i64) (p i64) (n i64) (wr i64) (ref i64) (code i64) (msg i64)) -> i64
  (if (< n 0) (return (call-leaf bool8 (call-leaf pg_resolve s p wr ref code msg))))
  (return (call-leaf bool8 (call-leaf pg_resolve_n s p n wr ref code msg))))
(def- commit_tmp ((ref i64) (tmp i64) (msg i64)) -> i64 (return (call-leaf bool8 (call-leaf pg_commit_tmp ref tmp msg))))
;; Device, inode, mode and size of `path` in directory fd, or of fd itself when path is 0, as four words at `out`. The result is
;; 0 or a negated errno. The block for struct stat isn't owned, because threads may not use that table.
(def- stat_at ((fd i64) (path i64) (nofollow i64) (out i64)) -> i64
  (let ((b i64 (call-leaf c_malloc (call-leaf sizeof_stat))) (rc i64 0))
    (if (= path 0) (set! rc (call-leaf sx (call-leaf c_fstat fd b)))
      (set! rc (call-leaf sx (call-leaf c_fstatat fd path b (if (= nofollow 1) (call-leaf at_symlink_nofollow) 0)))))
    (if (!= rc 0) (set! rc (- 0 (call-leaf last_error)))
      (progn
        (call-leaf st out (call-leaf ld (call-leaf stat_st_dev b)))
        (call-leaf st (+ out 8) (call-leaf ld (call-leaf stat_st_ino b)))
        (call-leaf st (+ out 16) (call-leaf ldw (call-leaf stat_st_mode b)))
        (call-leaf st (+ out 24) (call-leaf ld (call-leaf stat_st_size b)))))
    (call-leaf c_free b)
    (return rc)))
(def- dir_fd ((s i64)) -> i64 (return (call-leaf ldi (call-leaf state_dir_fd s))))
(def- ref_fd ((ref i64)) -> i64 (return (call-leaf ldi (call-leaf ref_dirfd ref))))
;; PATH_MAX and NAME_MAX.
(def- path_max () -> i64 (return 4096))
(def- name_max () -> i64 (return 255))

(static-i64 sandbox 0)
(static-i64 sess 0)
(static-i64 state 0)

;; ---- Output, written at once ----

(def- say ((s (slice u8))) -> i64
  (let ((b i64 (call-leaf c_malloc (+ (len s) 1))))
    (call-leaf emit 1 b (call-leaf app b s))
    (return (call-leaf c_free b))))
(def- sayz ((s i64)) -> i64 (return (call-leaf emit 1 s (+ s (call-leaf c_strlen s)))))
(def- sayu ((v i64)) -> i64
  (let ((b i64 (call-leaf c_malloc 24)))
    (call-leaf emit 1 b (call-leaf appu b v))
    (return (call-leaf c_free b))))
;; Starts the line of a case.
(def- begin ((ok i64) (name (slice u8))) -> i64
  (if (= ok 0) (static-set! fails (+ (static-get fails) 1)))
  (if (= ok 0) (call-leaf say (bytes "[FAIL] ")) (call-leaf say (bytes "[PASS] ")))
  (return (call-leaf say name)))
;; A whole case line. An empty detail is left out.
(def- report ((ok i64) (name (slice u8)) (detail (slice u8))) -> i64
  (call-leaf begin ok name)
  (if (> (len detail) 0) (progn (call-leaf say (bytes ": ")) (call-leaf say detail)))
  (return (call-leaf say (bytes "\n"))))
(def- summary ((what (slice u8))) -> i64
  (call-leaf say (bytes "[SUMMARY] path guard"))
  (call-leaf say what)
  (call-leaf say (bytes " failures="))
  (call-leaf sayu (static-get fails))
  (call-leaf say (bytes "\n"))
  (return (if (= (static-get fails) 0) 0 1)))

;; ---- Sandbox ----

(def- must ((ok i64)) -> i64 (if (= ok 0) (call-leaf c_abort)) (return ok))
;; base/rel as a C string in a block of its exact size.
(def- join_path ((base i64) (rel (slice u8))) -> i64
  (let* ((p i64 (call-leaf raw (+ (+ (call-leaf c_strlen base) (len rel)) 2))) (e i64 (call-leaf appz p base)))
    (call-leaf stb e 47)
    (call-leaf stb (call-leaf app (+ e 1) rel) 0)
    (return p)))
(def- in_sandbox ((rel (slice u8))) -> i64 (return (call-leaf join_path (static-get sandbox) rel)))
(def- mk_dir ((path i64)) -> i64
  (if (= (call-leaf sx (call-leaf c_mkdir path 448)) 0) (return 0))
  ;; Something that is there already may stay.
  (return (call-leaf must (if (= (call-leaf stat_at -1 path 1 (call-leaf raw 32)) 0) 1 0))))
(def- mk_file ((rel (slice u8))) -> i64
  (let ((fd i64 (call-leaf sx (call-leaf c_open (call-leaf in_sandbox rel) (call-leaf o_truncate) 384))) (x i64 (call-leaf raw 1)))
    (call-leaf must (if (>= fd 0) 1 0))
    (call-leaf stb x 120)
    (call-leaf c_write fd x 1)
    (return (call-leaf c_close fd))))
(def- mk_link ((rel (slice u8)) (target (slice u8))) -> i64
  (let ((p i64 (call-leaf in_sandbox rel)))
    (call-leaf c_unlink p)
    (return (call-leaf must (if (= (call-leaf sx (call-leaf c_symlink (call-leaf cstr target) p)) 0) 1 0)))))
;; Copies a C string into a field of PATH_MAX bytes.
(def- set_path ((to i64) (s i64)) -> i64
  (let ((n i64 (+ (call-leaf c_strlen s) 1)))
    (call-leaf must (if (<= n (call-leaf path_max)) 1 0))
    (return (call-leaf c_memcpy to s n))))
;; A runtime state with session directory `dir`.
(def- new_state ((dir i64)) -> i64
  (let ((s i64 (call-leaf zeroed (call-leaf sizeof_state))) (fd i64 (call-leaf sx (call-leaf c_open dir (call-leaf o_directory) 0))))
    (call-leaf must (if (>= fd 0) 1 0))
    (call-leaf sti (call-leaf state_dir_fd s) fd)
    (call-leaf set_path (call-leaf state_session_dir s) dir)
    (call-leaf set_path (call-leaf state_cache_dir s) (call-leaf in_sandbox (bytes "mycache")))
    (return s)))
(def- resolved ((path i64)) -> i64
  (let ((p i64 (call-leaf raw (call-leaf path_max))))
    (call-leaf must (call-leaf c_realpath path p))
    (return p)))
;; "alien-ml-UID-99999-zz" and `rest`, the session directory of another process.
(def- foreign ((rest (slice u8))) -> i64
  (let* ((p i64 (call-leaf raw 96)) (e i64 (call-leaf app p (bytes "alien-ml-"))))
    (set! e (call-leaf appu e (bit-and (call-leaf c_getuid) 0xffffffff)))
    (set! e (call-leaf app (call-leaf app e (bytes "-99999-zz")) rest))
    (call-leaf stb e 0)
    (return p)))
;; sandbox/s for a C string s.
(def- in_sandbox_z ((s i64)) -> i64
  (let* ((p i64 (call-leaf raw (+ (+ (call-leaf c_strlen (static-get sandbox)) (call-leaf c_strlen s)) 2)))
         (e i64 (call-leaf appz p (static-get sandbox))))
    (call-leaf stb e 47)
    (call-leaf stb (call-leaf appz (+ e 1) s) 0)
    (return p)))
(def- setup ((sb i64)) -> i64
  (static-set! sandbox (call-leaf resolved sb))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "sess")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "sess/sub")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "sess/sub/deep")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "mycache")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "alien-ml-cache-7")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "jail")))
  (call-leaf mk_dir (call-leaf in_sandbox (bytes "jail/a")))
  (call-leaf mk_dir (call-leaf in_sandbox_z (call-leaf foreign (bytes ""))))
  (call-leaf mk_file (bytes "sess/file"))
  (call-leaf mk_file (bytes "sess/rt.sock"))
  (call-leaf mk_file (bytes "sess/b_1.bin"))
  (call-leaf mk_link (bytes "sess/link") (bytes "/etc"))
  (call-leaf mk_link (bytes "sess/uplink") (bytes ".."))
  (call-leaf mk_link (bytes "sess/flink") (bytes "/etc/passwd"))
  (call-leaf mk_file (bytes "jail/a/f"))
  (static-set! sess (call-leaf in_sandbox (bytes "sess")))
  (static-set! state (call-leaf new_state (static-get sess)))
  (return 0))
;; Closes the session directory and forgets the state. The caller has cleaned up the session.
(def- finish () -> i64
  (call-leaf c_close (call-leaf dir_fd (static-get state)))
  (return (call-leaf drop 0)))

;; ---- Path-guard cases ----

;; Whether descriptor fd is the directory rel of the sandbox.
(def- same_dir ((fd i64) (rel (slice u8))) -> i64
  (let ((a i64 (call-leaf raw 32)) (b i64 (call-leaf raw 32)))
    (if (or (!= (call-leaf stat_at fd 0 0 a) 0) (!= (call-leaf stat_at -1 (call-leaf in_sandbox rel) 0 b) 0)) (return 0))
    (return (if (and (= (call-leaf ld a) (call-leaf ld b)) (= (call-leaf ld (+ a 8)) (call-leaf ld (+ b 8)))) 1 0))))
(def- z_is ((s i64) (lit (slice u8))) -> i64
  (return (if (= (call-leaf sx (call-leaf c_strcmp s (call-leaf cstr lit))) 0) 1 0)))

;; Resolves the n bytes at p. The verdict must be a rejection with `code`, or a success when code is empty, whose directory is
;; `parent` of the sandbox unless that is empty. `shown` is the C string to print.
(def- pg_at ((name (slice u8)) (p i64) (n i64) (shown i64) (wr i64) (code (slice u8)) (parent (slice u8))) -> i64
  (let* ((ref i64 (call-leaf raw (call-leaf sizeof_ref))) (cp i64 (call-leaf q1 0)) (mp i64 (call-leaf q1 0))
         (ok i64 (call-leaf resolve (static-get state) p n wr ref cp mp)) (good i64 (if (= ok (if (= (len code) 0) 1 0)) 1 0)))
    (if (and (= good 1) (= ok 0)) (set! good (call-leaf z_is (call-leaf ld cp) code)))
    (if (and (= good 1) (= ok 1) (> (len parent) 0)) (set! good (call-leaf same_dir (call-leaf ref_fd ref) parent)))
    (if (= ok 1) (call-leaf pg_release ref))
    (call-leaf begin good name)
    (call-leaf say (bytes ": "))
    (call-leaf sayz shown)
    (if (= ok 1) (call-leaf say (bytes " -> ok\n"))
      (progn (call-leaf say (bytes " -> rejected ")) (call-leaf sayz (call-leaf ld cp)) (call-leaf say (bytes "\n"))))
    (return good)))
;; A literal path in a block of its exact size, without a final 0.
(def- pg_case ((name (slice u8)) (path (slice u8)) (wr i64) (code (slice u8)) (parent (slice u8))) -> i64
  (let ((p i64 (call-leaf raw (len path))))
    (call-leaf c_copy_in p path)
    (return (call-leaf pg_at name p (len path) (call-leaf cstr path) wr code parent))))
;; A path below the sandbox, as an absolute one.
(def- pg_abs ((name (slice u8)) (rel (slice u8)) (wr i64) (code (slice u8)) (parent (slice u8))) -> i64
  (let ((p i64 (call-leaf in_sandbox rel)))
    (return (call-leaf pg_at name p (call-leaf c_strlen p) p wr code parent))))

(def- pg_lexical () -> i64
  (let ((nul i64 (call-leaf raw 22)))
    (call-leaf pg_case (bytes "valid relative leaf") (bytes "file") 0 (bytes "") (bytes "sess"))
    (call-leaf pg_case (bytes "valid relative subdir") (bytes "sub/deep/x.bin") 0 (bytes "") (bytes "sess/sub/deep"))
    (call-leaf pg_case (bytes "redundant slashes and dots") (bytes "sub//./deep/x") 0 (bytes "") (bytes "sess/sub/deep"))
    (call-leaf pg_case (bytes "dotdot escape") (bytes "../escape") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "nested dotdot escape") (bytes "sub/../../x") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "dotdot leaf") (bytes "sub/..") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "dot leaf") (bytes "sub/.") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "trailing slash") (bytes "sub/") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "empty path") (bytes "") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    ;; "file", a 0 byte, then more of the path.
    (call-leaf c_copy_in nul (bytes "file_/../../etc/passwd"))
    (call-leaf stb (+ nul 4) 0)
    (call-leaf pg_at (bytes "embedded NUL") nul 22 nul 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_at (bytes "NUL-free bounded prefix") nul 4 nul 0 (bytes "") (bytes "sess"))
    (call-leaf pg_abs (bytes "absolute dotdot") (bytes "sess/sub/../../x") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (return (call-leaf pg_abs (bytes "absolute under /tmp root") (bytes "jail/a/f") 0 (bytes "") (bytes "jail/a")))))

(def- pg_jail () -> i64
  (let ((tmpdir i64 (call-leaf cstr (bytes "TMPDIR"))) (roots i64 (call-leaf cstr (bytes "ALIEN_ML_PATH_ROOTS"))))
    (call-leaf pg_case (bytes "outside every root") (bytes "/etc/passwd") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "filesystem root") (bytes "/") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "root prefix is not a component") (bytes "/tmpfoo/x") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "lexical climb out of /tmp") (bytes "/tmp/../etc/passwd") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf c_setenv tmpdir (call-leaf cstr (bytes "/")) 1)
    (call-leaf pg_case (bytes "TMPDIR=/ grants nothing") (bytes "/etc/passwd") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf c_setenv tmpdir (call-leaf cstr (bytes "//.")) 1)
    (call-leaf pg_case (bytes "TMPDIR=//. grants nothing") (bytes "/etc/hosts") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf c_unsetenv tmpdir)
    (call-leaf c_setenv roots (call-leaf cstr (bytes "etc:relative/dir")) 1)
    (call-leaf pg_case (bytes "relative ALIEN_ML_PATH_ROOTS ignored") (bytes "/etc/passwd") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf c_setenv roots (call-leaf cstr (bytes "/nonexistent-m14:/etc")) 1)
    (call-leaf pg_case (bytes "explicit root grants its subtree") (bytes "/etc/hosts") 0 (bytes "") (bytes ""))
    (call-leaf pg_case (bytes "explicit root is component-bounded") (bytes "/etcx/hosts") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "explicit root still refuses dotdot") (bytes "/etc/../usr/x") 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (return (call-leaf c_unsetenv roots))))

;; Resolves a C string. The result is the path reference, or 0.
(def- resolve_z ((path (slice u8)) (wr i64) (msg i64)) -> i64
  (let ((ref i64 (call-leaf raw (call-leaf sizeof_ref))))
    (return (if (= (call-leaf resolve (static-get state) (call-leaf cstr path) -1 wr ref (call-leaf q1 0) msg) 1) ref 0))))

(def- pg_symlinks () -> i64
  (let ((ref i64 0) (fd i64 0))
    (call-leaf pg_case (bytes "symlinked dir escape") (bytes "link/passwd") 0 (bytes "ERR_IO") (bytes ""))
    (call-leaf pg_case (bytes "symlinked parent escape") (bytes "uplink/sess/file") 0 (bytes "ERR_IO") (bytes ""))
    (call-leaf pg_abs (bytes "absolute symlink escape") (bytes "sess/link/passwd") 0 (bytes "ERR_IO") (bytes ""))
    (set! ref (call-leaf resolve_z (bytes "flink") 0 (call-leaf q1 0)))
    (if (!= ref 0) (set! fd (call-leaf sx (call-leaf pg_open_read ref))))
    (if (< fd 0) (set! fd (- 0 (call-leaf last_error))))
    (call-leaf report (if (and (!= ref 0) (= fd (- 0 (call-leaf eloop)))) 1 0) (bytes "symlinked leaf is not followed")
      (bytes "flink -> open refused (ELOOP)"))
    (if (> fd 0) (call-leaf c_close fd))
    (if (!= ref 0) (call-leaf pg_release ref))
    (return 0)))

(def- pg_writes () -> i64
  (let ((p i64 0) (cache i64 (call-leaf state_cache_dir (static-get state))) (saved i64 (call-leaf raw (call-leaf path_max))))
    (call-leaf pg_case (bytes "write reserved rt.sock") (bytes "rt.sock") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved rpc.shm") (bytes "rpc.shm") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved bulk-in.bin") (bytes "bulk-in.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved bulk-out.bin") (bytes "bulk-out.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved bulk-arena-in.bin") (bytes "bulk-arena-in.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved bulk-arena-out.bin") (bytes "bulk-arena-out.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write reserved bulk-ulbuf-1.bin") (bytes "bulk-ulbuf-1.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_abs (bytes "write abs reserved rpc.shm") (bytes "sess/rpc.shm") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write non-session rpc.shm allowed") (bytes "sub/rpc.shm") 1 (bytes "") (bytes "sess/sub"))
    (call-leaf pg_case (bytes "write reserved upload blob") (bytes "b_1.bin") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write dot-file") (bytes ".lock") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_abs (bytes "write into kernel cache") (bytes "mycache/k.so") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_abs (bytes "write into foreign cache") (bytes "alien-ml-cache-7/k.so") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (set! p (call-leaf in_sandbox_z (call-leaf foreign (bytes "/x"))))
    (call-leaf pg_at (bytes "read inside foreign session") p (call-leaf c_strlen p) p 0 (bytes "ERR_INVALID_ARG") (bytes ""))
    (call-leaf pg_case (bytes "write valid subdir leaf") (bytes "sub/out.bin") 1 (bytes "") (bytes "sess/sub"))
    ;; A cache directory configured through a symlink is still recognized, by the inode of its target.
    (call-leaf mk_link (bytes "cachelink") (bytes "mycache"))
    (call-leaf c_memcpy saved cache (call-leaf path_max))
    (call-leaf set_path cache (call-leaf in_sandbox (bytes "cachelink")))
    (call-leaf pg_abs (bytes "write into symlink-configured kernel cache") (bytes "mycache/k2.so") 1 (bytes "ERR_INVALID_ARG") (bytes ""))
    (return (call-leaf c_memcpy cache saved (call-leaf path_max)))))

;; Creates the temporary file of a reference with n bytes from p, and closes it. The result is 1 if all of them were written.
(def- stage ((ref i64) (tag i64) (tmp i64) (p i64) (n i64)) -> i64
  (let ((fd i64 (call-leaf sx (call-leaf pg_create_tmp ref tag tmp (+ (call-leaf name_max) 1))))
        (ok i64 0))
    (if (< fd 0) (return 0))
    (set! ok
      (cond
        ((= n 0) 1)
        ((= (call-leaf c_write fd p n) n) 1)
        (t 0)))
    (call-leaf c_close fd)
    (return ok)))
;; The type and permission bits of a name in the reference's directory, or -1. The size goes to `size`.
(def- mode_of ((ref i64) (name i64) (size i64)) -> i64
  (let ((o i64 (call-leaf raw 32)))
    (if (!= (call-leaf stat_at (call-leaf ref_fd ref) name 1 o) 0) (return -1))
    (call-leaf st size (call-leaf ld (+ o 24)))
    (return (call-leaf ld (+ o 16)))))

(def- pg_commit () -> i64
  (let ((msg i64 (call-leaf q1 0)) (tmp i64 (call-leaf raw (+ (call-leaf name_max) 1))) (size i64 (call-leaf q1 0)) (ok i64 0) (staged i64 0)
        (ref i64 (call-leaf resolve_z (bytes "sub/out.bin") 1 (call-leaf q1 0))))
    (if (!= ref 0) (set! ok (call-leaf stage ref 1 tmp (call-leaf cstr (bytes "data")) 4)))
    (if (= ok 1) (set! ok (call-leaf commit_tmp ref tmp msg)))
    ;; 0100600 is a regular file with mode 0600.
    (if (= ok 1) (set! ok (if (= (call-leaf mode_of ref (call-leaf cstr (bytes "out.bin")) size) 33152) 1 0)))
    (call-leaf report (if (and (= ok 1) (= (call-leaf ld size) 4)) 1 0) (bytes "atomic commit creates a 0600 regular file")
      (bytes "sub/out.bin"))
    (if (!= ref 0) (call-leaf pg_release ref))
    (set! ref (call-leaf resolve_z (bytes "flink") 1 msg))
    (set! ok 0)
    (if (!= ref 0)
      (progn
        (set! staged (call-leaf stage ref 2 tmp 0 0))
        (if (= staged 1) (set! ok (if (= (call-leaf commit_tmp ref tmp msg) 0) 1 0)))
        ;; 0120000 is a symlink. The temporary file must be gone.
        (if (!= (bit-and (call-leaf mode_of ref (call-leaf cstr (bytes "flink")) size) 61440) 40960) (set! ok 0))
        (if (!= (call-leaf mode_of ref tmp size) -1) (set! ok 0))
        (call-leaf pg_release ref)))
    (return (call-leaf report ok (bytes "commit refuses to replace a symlink") (bytes "flink kept, temp removed")))))

(def- run_pg ((sb i64)) -> i64
  (call-leaf setup sb)
  (call-leaf c_unsetenv (call-leaf cstr (bytes "TMPDIR")))
  (call-leaf c_unsetenv (call-leaf cstr (bytes "ALIEN_ML_PATH_ROOTS")))
  (call-leaf c_unsetenv (call-leaf cstr (bytes "ALIEN_ML_ALLOW_UNSAFE_PATHS")))
  (call-leaf pg_lexical)
  (call-leaf pg_jail)
  (call-leaf pg_symlinks)
  (call-leaf pg_writes)
  (call-leaf pg_commit)
  (call-leaf pg_cleanup (static-get state))
  (call-leaf finish)
  (return (call-leaf summary (bytes ""))))

;; ---- Threads ----

;; One thread's first safetensors request: fetches or creates the session's loader state and stores it at `out`.
(def- loader_thread ((out i64)) -> i64
  (return (call-leaf st out (call-leaf st_state (static-get state)))))
;; Writes and commits the session file "tK_I.st", which holds its own name. The result is 1 if it was committed. Threads don't
;; use the table of owned blocks.
(def- commit_one ((k i64) (i i64)) -> i64
  (let* ((leaf i64 (call-leaf c_malloc 32)) (tmp i64 (call-leaf c_malloc (+ (call-leaf name_max) 1))) (e i64 (call-leaf app leaf (bytes "t")))
         (ref i64 (call-leaf c_malloc (call-leaf sizeof_ref))) (msg i64 (call-leaf c_calloc 2 8)) (ok i64 0))
    (set! e (call-leaf appu e k))
    (set! e (call-leaf appu (call-leaf app e (bytes "_")) i))
    (set! e (call-leaf app e (bytes ".st")))
    (call-leaf stb e 0)
    (if (= (call-leaf resolve (static-get state) leaf -1 1 ref (+ msg 8) msg) 1)
      (progn
        (if (= (call-leaf stage ref (+ (* k 1000) i) tmp leaf (- e leaf)) 1) (set! ok (call-leaf commit_tmp ref tmp msg)))
        (call-leaf pg_release ref)))
    (call-leaf c_free leaf)
    (call-leaf c_free tmp)
    (call-leaf c_free ref)
    (call-leaf c_free msg)
    (return ok)))
;; Thread k commits 8 files. Its result is the number that worked.
(def- commit_thread ((k i64)) -> i64
  (let ((i i64 0) (good i64 0))
    (while (< i 8) (set! good (+ good (call-leaf commit_one k i))) (set! i (+ i 1)))
    (return good)))
(static-data Bodies (array u64 2) ((leaf-addr commit_thread) (leaf-addr loader_thread)) :ro)

;; Runs 8 threads. Thread k gets base + k * step. The result is the sum of theirs.
(def- threads ((body i64) (base i64) (step i64)) -> i64
  (let ((th i64 (call-leaf raw 64)) (r i64 (call-leaf q1 0)) (k i64 0) (sum i64 0))
    (while (< k 8)
      (call-leaf must (if (= (call-leaf sx (call-leaf t_create (+ th (* k 8)) 0 (table-ref Bodies body) (+ base (* k step)))) 0) 1 0))
      (set! k (+ k 1)))
    (set! k 0)
    (while (< k 8)
      (call-leaf t_join (call-leaf ld (+ th (* k 8))) r)
      (set! sum (+ sum (call-leaf ld r)))
      (set! k (+ k 1)))
    (return sum)))

(def- loader_race () -> i64
  (let ((got i64 (call-leaf zeroed 64)) (k i64 1) (same i64 0))
    (call-leaf threads 1 got 8)
    (set! same (if (!= (call-leaf ld got) 0) 1 0))
    (while (< k 8)
      (if (!= (call-leaf ld (+ got (* k 8))) (call-leaf ld got)) (set! same 0))
      (set! k (+ k 1)))
    (call-leaf report same (bytes "concurrent first requests share one safetensors state") (bytes ""))
    (call-leaf st_teardown (static-get state))
    (return (call-leaf report (if (= (call-leaf st_side_get (static-get state)) 0) 1 0) (bytes "teardown detaches the safetensors state")
              (bytes "")))))

(def- run_pgmt ((sb i64)) -> i64
  (let ((n i64 0) (ref i64 0) (msg i64 (call-leaf q1 0)) (tmp i64 (call-leaf raw (+ (call-leaf name_max) 1))) (refused i64 0) (rc i64 0))
    (call-leaf setup sb)
    (set! n (call-leaf threads 0 0 1))
    (call-leaf begin (if (= n 64) 1 0) (bytes "concurrent session commits"))
    (call-leaf say (bytes ": "))
    (call-leaf sayu n)
    (call-leaf say (bytes " of 64 commits\n"))
    (set! ref (call-leaf resolve_z (bytes "overflow.st") 1 msg))
    (if (!= ref 0)
      (progn
        (if (= (call-leaf stage ref 99999 tmp 0 0) 1) (set! refused (if (= (call-leaf commit_tmp ref tmp msg) 0) 1 0)))
        (call-leaf pg_release ref)))
    (call-leaf begin refused (bytes "65th session file is refused"))
    (call-leaf say (bytes ": "))
    (if (= refused 1) (call-leaf sayz (call-leaf ld msg)) (call-leaf say (bytes "accepted")))
    (call-leaf say (bytes "\n"))
    (call-leaf pg_cleanup (static-get state))
    (call-leaf loader_race)
    (set! rc (call-leaf stat_at (call-leaf dir_fd (static-get state)) (call-leaf cstr (bytes "t0_0.st")) 0 (call-leaf raw 32)))
    (call-leaf report (if (= rc (- 0 (call-leaf enoent))) 1 0) (bytes "teardown removes session files") (bytes "t0_0.st gone"))
    (call-leaf finish)
    (return (call-leaf summary (bytes " threads")))))

;; ---- Safetensors files ----

;; The tensor record of rt_safetensors.h, which pins its layout.
(struct-layout Tensor
  (name u64) (name_len u32) (shard u32) (dtype u8) (rank u8) (pad0 u8) (pad1 u8) (pad2 u32) (d0 u64) (d1 u64) (d2 u64) (d3 u64)
  (d4 u64) (d5 u64) (d6 u64) (d7 u64) (numel u64) (begin u64) (end u64))
;; Name of dtype number i, from the loader's own table.
(def- dtype_text ((i i64)) -> i64
  (let ((table i64 (call-leaf c_dlsym 0 (call-leaf cstr (bytes "drv_st_dtypes")))))
    (return (call-leaf ld (call-leaf dtype_name (+ table (* i (call-leaf sizeof_dtype))))))))
;; Prints a tensor as " name:DTYPE:d0xd1:begin:end", with "s" for the shape of a scalar.
(def- say_tensor ((p i64)) -> i64
  (let ((name i64 (call-leaf ld p)) (rank i64 (call-leaf ldb (+ p (offsetof Tensor rank)))) (d i64 0))
    (call-leaf say (bytes " "))
    (call-leaf emit 1 name (+ name (call-leaf ldw (+ p (offsetof Tensor name_len)))))
    (call-leaf say (bytes ":"))
    (call-leaf sayz (call-leaf dtype_text (call-leaf ldb (+ p (offsetof Tensor dtype)))))
    (call-leaf say (bytes ":"))
    (if (= rank 0) (call-leaf say (bytes "s")))
    (while (< d rank)
      (if (> d 0) (call-leaf say (bytes "x")))
      (call-leaf sayu (call-leaf ld (+ (+ p (offsetof Tensor d0)) (* d 8))))
      (set! d (+ d 1)))
    (call-leaf say (bytes ":"))
    (call-leaf sayu (call-leaf ld (+ p (offsetof Tensor begin))))
    (call-leaf say (bytes ":"))
    (return (call-leaf sayu (call-leaf ld (+ p (offsetof Tensor end)))))))

;; Opens one file and prints its line.
(def- st_file ((s i64) (path i64)) -> i64
  (let ((from i64 (call-leaf mark)) (f i64 (call-leaf zeroed (call-leaf sizeof_file))) (code i64 (call-leaf zeroed 64))
        (err i64 (call-leaf zeroed 512)) (n i64 0) (k i64 0))
    (call-leaf sayz path)
    (if (= (call-leaf bool8 (call-leaf st_open s path f code err 512)) 0)
      (progn
        (call-leaf say (bytes " ERR "))
        (call-leaf sayz code)
        (call-leaf say (bytes " "))
        (call-leaf sayz err))
      (progn
        (set! n (call-leaf ldw (call-leaf file_n f)))
        (call-leaf say (bytes " OK n="))
        (call-leaf sayu n)
        (call-leaf say (bytes " data="))
        (call-leaf sayu (call-leaf ld (call-leaf file_data_len f)))
        (call-leaf say (bytes " hdr="))
        (call-leaf sayu (call-leaf ld (call-leaf file_header_len f)))
        (while (< k n)
          (call-leaf say_tensor (+ (call-leaf ld (call-leaf file_tensors f)) (* k (sizeof Tensor))))
          (set! k (+ k 1)))
        (call-leaf st_close f)))
    (call-leaf say (bytes "\n"))
    (return (call-leaf drop from))))
(def- run_st ((dir i64) (n i64) (paths i64)) -> i64
  (let ((i i64 0))
    (static-set! sandbox (call-leaf resolved dir))
    (static-set! state (call-leaf new_state (static-get sandbox)))
    (while (< i n)
      (call-leaf st_file (static-get state) (call-leaf ld (+ paths (* 8 i))))
      (set! i (+ i 1)))
    (call-leaf finish)
    (return 0)))

(def path_guard_main ((argc0 i64) (argv i64)) -> i64
  (let ((argc i64 (call-leaf sx argc0)) (mode i64 0) (dir i64 0))
    (if (< argc 3) (return 2))
    (set! mode (call-leaf ld (+ argv 8)))
    (set! dir (call-leaf ld (+ argv 16)))
    (if (= (call-leaf z_is mode (bytes "pg")) 1) (return (call-leaf run_pg dir)))
    (if (= (call-leaf z_is mode (bytes "pgmt")) 1) (return (call-leaf run_pgmt dir)))
    (if (= (call-leaf z_is mode (bytes "st")) 1) (return (call-leaf run_st dir (- argc 3) (+ argv 24))))
    (return 2)))
