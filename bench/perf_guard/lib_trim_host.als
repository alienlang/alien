;;; bench/perf_guard/lib_trim_host.als -- Host of the rss_lib_trim perf-guard scenario, in Typed Alien-S (Linux).
;;; Linked with bench/perf_guard/lib_trim_mod.aln (-O2 --lib --strict-types --strict-c-abi --lib-dir lib --out-obj).
;;;
;;;   lib_trim_host [lib_trim]
;;;
;;; Two worker threads and then the main thread each run the 48 MiB transient export and trim. Prints the peak, the
;;; residual RSS and the private dirty memory that the kernel reports for this process:
;;; "RESULT rss_lib_trim peak_hwm_kb=<n> post_exit_rss_kb=<n> private_dirty_kb=<n> check=<n> verify=OK|FAIL".
;;; Exit codes: 0 verified, 1 a failed step, checksum or reading, 2 usage.
;;;
;;; The driver keeps no Alien runtime of its own and reads /proc through a static buffer, so the numbers are the library's.

(extern-leaf transient_48m "pg_transient_48m" () -> i64)
(extern-leaf lib_init "pgh_lib_init" () -> i32)
(extern-leaf lib_thread_trim "pgh_thread_trim" () -> i64)
(extern-leaf lib_thread_detach "pgh_thread_detach" () -> i32)
(extern-leaf lib_shutdown "pgh_lib_shutdown" () -> i32)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i32)
(extern-leaf c_read "read" ((fd i64) (buf (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> void)
(extern-leaf c_thread_create "pthread_create" ((thread i64) (attr i64) (body i64) (arg i64)) -> i32)
(extern-leaf c_thread_join "pthread_join" ((thread i64) (result i64)) -> i32)

;; The part of a /proc file read last. A file can be much longer: a process in 1000 groups has a Groups line of several
;; KiB in front of the Vm lines.
(static-buf chunk 4096)
;; A NUL-terminated copy of the file's path, since open needs an address and byte literals carry no NUL.
(static-buf path 32)
(const-ptr-table PATH_ADDR ((static-addr path)))
;; Opens the /proc file called name and returns its descriptor, or a negative number.
(def- open_proc ((name (slice u8))) -> i64
  (let ((n i64 0))
    (while (< n (len name)) (put! path n (at name n)) (set! n (+ n 1)))
    (put! path n 0))
  (return (call-leaf c_open (table-ref PATH_ADDR 0) 0)))

;; The text that starts the wanted line. want keeps a copy of key here and returns its length, because the address of a
;; byte literal may not stay in a register that field_kb would have to save across its reads.
(static-buf wanted 16)
(def- want ((key (slice u8))) -> i64
  (let ((n i64 0))
    (while (< n (len key)) (put! wanted n (at key n)) (set! n (+ n 1)))
    (return n)))

;; The decimal number after the first line of file fd that starts with the first keep bytes of wanted, or -1 without one.
;; Reads the file in as many parts as it takes, so the text or the number may continue from one part into the next, and
;; closes it.
(def- field_kb ((fd i64) (keep i64)) -> i64
  ;; hit counts the wanted bytes matched on the current line, and is -1 once the line can't match.
  (let ((got i64 1) (hit i64 0) (value i64 -1) (done i64 0))
    (if (< fd 0) (return -1))
    (while (and (= done 0) (> got 0))
      (set! got (call-leaf c_read fd chunk))
      (let ((i i64 0))
        (while (and (= done 0) (< i got) (< i 4096))
          (let ((c i64 (at chunk i)))
            (cond
              ((< hit keep)
               (cond ((= c 10) (set! hit 0))
                     ((and (>= hit 0) (= c (at wanted hit))) (set! hit (+ hit 1)))
                     (else (set! hit -1))))
              ((and (>= c 48) (<= c 57)) (set! value (+ (* (if (< value 0) 0 value) 10) (- c 48))))
              ((or (>= value 0) (and (!= c 32) (!= c 9))) (set! done 1))))
          (set! i (+ i 1)))))
    (call-leaf c_close fd)
    (return (if (< got 0) -1 value))))
(def- status_kb ((keep i64)) -> i64 (return (call-leaf field_kb (call-leaf open_proc (bytes "/proc/self/status")) keep)))
(def- rollup_kb ((keep i64)) -> i64 (return (call-leaf field_kb (call-leaf open_proc (bytes "/proc/self/smaps_rollup")) keep)))

;; Peak RSS, private dirty memory and current RSS in KiB, or -1. The rollup walks the page tables, so its Rss is exact
;; where VmRSS may lag; kernels before 4.14 lack the file.
(def- peak_kb () -> i64 (return (call-leaf status_kb (call-leaf want (bytes "VmHWM:")))))
(def- dirty_kb () -> i64 (return (call-leaf rollup_kb (call-leaf want (bytes "Private_Dirty:")))))
(def- rss_kb () -> i64
  (let ((kb i64 (call-leaf rollup_kb (call-leaf want (bytes "Rss:")))))
    (return (if (>= kb 0) kb (call-leaf status_kb (call-leaf want (bytes "VmRSS:")))))))

;; Ends the RESULT line, whose first pos bytes hold the measurements, prints it and returns the exit code.
(def- finish ((pos i64) (check i64) (ok i64)) -> i64
  (let* ((c i64 (call-leaf put_field pos (bytes " check=") check))
         (n i64 (if (= ok 1) (call-leaf put_text c (bytes " verify=OK\n")) (call-leaf put_text c (bytes " verify=FAIL\n")))))
    (return (if (and (= (call-leaf emit 1 n) 0) (= ok 1)) 0 1))))

;; Record of the running worker: its pthread_t, its checksum, and 1 once every step on the thread succeeded. The main thread
;; reads what the worker wrote only after joining it.
(static-buf rec 24)
(const-ptr-table REC_ADDR ((static-addr rec)))

;; Body of one worker: run the transient, trim and detach, and record the outcome.
(def- worker ((arg i64)) -> i64
  (let* ((chk i64 (call-leaf transient_48m)) (tr i64 (call-leaf lib_thread_trim)) (dt i64 (call-leaf lib_thread_detach)))
    (put-u64! rec 8 chk)
    (put-u64! rec 16 (if (and (> chk 0) (>= tr 0) (= dt 0)) 1 0))
    (return 0)))
(const-ptr-table WORKER_BODY ((leaf-addr worker)))

;; Runs one worker to completion and returns its checksum, or -1 when the thread or any step on it failed.
(def- run_worker () -> i64
  (if (!= (call-leaf c_thread_create (table-ref REC_ADDR 0) 0 (table-ref WORKER_BODY 0) 0) 0) (return -1))
  (if (!= (call-leaf c_thread_join (load-u64 rec 0) 0) 0) (return -1))
  (return (if (= (load-u64 rec 16) 1) (load-u64 rec 8) -1)))

;; Typed view of a block of words, for the block that lib_rss_host.als shares with its child.
(def- as_rec ((a i64)) -> (values (ptr i64 mut) i64) (return (values a 0)))

;; The scenario. The workers run one after the other, because overlapping ones would make VmHWM depend on scheduling, and
;; still exercise the shared slab pool and the exit trim across two threads and the main one.
(def- run_lib_trim () -> i64
  (if (!= (call-leaf lib_init) 0) (return 1))
  (let* ((a i64 (call-leaf run_worker)) (b i64 (call-leaf run_worker))
         (own i64 (call-leaf transient_48m)) (tr i64 (call-leaf lib_thread_trim))
         (hwm i64 (call-leaf peak_kb)) (rss i64 (call-leaf rss_kb)) (dirty i64 (call-leaf dirty_kb))
         (dt i64 (call-leaf lib_thread_detach)) (sd i64 (call-leaf lib_shutdown))
         (sums i64 (if (and (= a 178823129) (= b 178823129) (= own 178823129)) 1 0))
         (ok i64 (if (and (= sums 1) (>= tr 0) (= dt 0) (= sd 0) (> hwm 0) (> rss 0) (>= dirty 0)) 1 0))
         (p i64 (call-leaf put_field 0 (bytes "RESULT rss_lib_trim peak_hwm_kb=") hwm))
         (q i64 (call-leaf put_field p (bytes " post_exit_rss_kb=") rss))
         (s i64 (call-leaf put_field q (bytes " private_dirty_kb=") dirty)))
    (return (call-leaf finish s (if (= sums 1) (+ a (+ b own)) own) ok))))

;; 1 when argv[1] is word.
(def- mode_is ((argv (ptr i64)) (word (slice u8))) -> i64
  (let-mv ((s (ptr u8)) (z i64)) (call-leaf as_text (ptr-load-i64 argv 1))
    (let ((i i64 0))
      (while (< i (len word))
        (if (!= (ptr-load-u8 s i) (at word i)) (return 0))
        (set! i (+ i 1)))
      (return (if (= (ptr-load-u8 s i) 0) 1 0)))))
;; Typed view of a string address.
(def- as_text ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; Prints the usage with the first 200 bytes of the program's name, and returns its exit code.
(def- usage ((argv (ptr i64))) -> i64
  (let-mv ((name (ptr u8)) (z i64)) (call-leaf as_text (ptr-load-i64 argv 0))
    (let ((n i64 (call-leaf put_text 0 (bytes "usage: "))) (i i64 0))
      (while (and (< i 200) (!= (ptr-load-u8 name i) 0))
        (put! line (+ n i) (ptr-load-u8 name i))
        (set! i (+ i 1)))
      (call-leaf emit 2 (call-leaf put_text (+ n i) (bytes " <jpeg_12mp|lib_trim>\n")))
      (return 2))))

;; The driver.
(def lib_trim_main ((argc i32) (argv (ptr i64))) -> i64
  (if (< argc 2) (return (call-leaf run_lib_trim)))
  (if (= (call-leaf mode_is argv (bytes "lib_trim")) 1) (return (call-leaf run_lib_trim)))
  (return (call-leaf usage argv)))
