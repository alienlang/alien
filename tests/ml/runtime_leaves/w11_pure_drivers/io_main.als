;;; tests/ml/runtime_leaves/w11_pure_drivers/io_main.als -- Part 8 of the I/O step driver: golden traces and the entry point.
;;;
;;; Usage: <driver> <layout numbers> [quick] [record]
;;;   The first argument holds the numbers that c_layout.aln made for the fields of C, separated by spaces.
;;;   quick   runs the copy sweeps without a batch call and leaves out the files of 16 MiB and more, for Memcheck
;;;   record  prints the rows of `golden` and `fresh` for the runtime it is linked with instead of checking them

;; Golden traces recorded from the C implementation these programs replaced: the hash of a scenario's call sequence,
;; results and counters, then the driver calls of its clean run.
(const-table golden (array u64 64)
  (0xd3a684ebf09045a1 20 ; copy batch=0 shape=0: 20 calls
   0xd52e2f95b34c704d 20 ; copy batch=0 shape=1: 20 calls
   0x0e49d13a86356054 64 ; copy batch=0 shape=2: 64 calls
   0xdb3df75f8f0908d4 84 ; copy batch=0 shape=3: 84 calls
   0x0090d7f612a99b76 7 ; copy batch=0 shape=4: 7 calls
   0x63596d45ad0b0b37 5 ; copy batch=0 shape=5: 5 calls
   0x4a4c20abaef48a8e 7 ; copy batch=0 shape=6: 7 calls
   0xc6086890bd0106e2 10 ; copy batch=1 shape=0: 10 calls
   0x7ba55edceb7954a6 10 ; copy batch=1 shape=1: 10 calls
   0x315e0653926cab1c 31 ; copy batch=1 shape=2: 31 calls
   0xc780d9dfeb941ed8 21 ; copy batch=1 shape=3: 21 calls
   0xb6f1140e9d627e30 2 ; copy batch=1 shape=4: 2 calls
   0x8b96014625255d51 2 ; copy batch=1 shape=5: 2 calls
   0x1033b1981fe2644b 3 ; copy batch=1 shape=6: 3 calls
   0xff4434f5bf024b6f 10 ; copy batch=2 shape=0: 10 calls
   0x4e5394204dafe436 10 ; copy batch=2 shape=1: 10 calls
   0xfb5a428f64a2d407 34 ; copy batch=2 shape=2: 34 calls
   0x184853b7c434c79b 45 ; copy batch=2 shape=3: 45 calls
   0x91892ab7a325abaf 4 ; copy batch=2 shape=4: 4 calls
   0xb6acf3d5a0bba793 6 ; copy batch=2 shape=5: 6 calls
   0x1033b1981fe2644b 3 ; copy batch=2 shape=6: 3 calls
   0xa99d6c0d39b23793 14 ; pipe up: 14 calls
   0x5776b408cb7cb280 15 ; pipe down: 15 calls
   0x3ade705a9c332cde 6 ; staged parts: 6 calls
   0xbca47ce69175144b 9 ; fences: 9 calls
   0xe53b6ed09bb68050 12 ; fd small: 12 calls
   0x8dbf8e569149e65c 16 ; fd pair up: 16 calls
   0x828afb1e5afcc6d8 24 ; fd pair down: 24 calls
   0xed53f2269953fd4d 13 ; safetensors 0: 13 calls
   0x5f10c0e8980fb06e 4 ; safetensors 1: 4 calls
   0xd8b8a0d4e4b753bf 4 ; safetensors 2: 4 calls
   0x85dbd0e95cc307a8 6 ; safetensors 3: 6 calls
   ))

;; Digests without a C recording: what the leaves returned and wrote for random inputs, then the driver calls of each group
;; of checks behind the golden rows. Captured by running this driver with `record` against the unmodified runtime and
;; leaves at commit a67bebb1783e. The C harness that it replaced gave the same values for the same calls.
(const-table fresh (array u64 10)
  (0xeeaf47646dd7c3e3 ; 0 random leaf inputs
   0x31e6967ec7102483 ; 1 quantized loads and slices
   0x2833a43469c65813 ; 2 user streams
   0x14650fb0739d0383 ; 3 shrunken mapping: the initial hash, as a CPU session makes no driver call
   0x48f386a552708061 ; 4 short reads
   0x07cb8077f2c60052 ; 5 overlapped copies
   0xda3bc2f2d3599cc0 ; 6 staging ring and replies
   0x285dbfca782b2e7c ; 7 epochs and poisoning
   0x55ee6e76d974f38d ; 8 short read of a pair, which a quick run leaves out
   0x0a133fc671f8ae9b ; 9 full disk and small files, only in a quick run
   ))

;; Print the name of golden row i.
(def- say_name ((i i64)) -> i64
  (if (< i 21)
    (progn
      (call-leaf say 1 (bytes "copy batch="))
      (call-leaf say_num 1 (udiv i 7) 10 1)
      (call-leaf say 1 (bytes " shape="))
      (return (call-leaf say_num 1 (urem i 7) 10 1))))
  (if (= i 21) (return (call-leaf say 1 (bytes "pipe up"))))
  (if (= i 22) (return (call-leaf say 1 (bytes "pipe down"))))
  (if (= i 23) (return (call-leaf say 1 (bytes "staged parts"))))
  (if (= i 24) (return (call-leaf say 1 (bytes "fences"))))
  (if (= i 25) (return (call-leaf say 1 (bytes "fd small"))))
  (if (= i 26) (return (call-leaf say 1 (bytes "fd pair up"))))
  (if (= i 27) (return (call-leaf say 1 (bytes "fd pair down"))))
  (call-leaf say 1 (bytes "safetensors "))
  (return (call-leaf say_num 1 (- i 28) 10 1)))

;; Print the trace of a scenario and its n calls as golden row i.
(def- say_row ((i i64) (n i64)) -> i64
  (call-leaf say 1 (bytes "   0x"))
  (call-leaf say_num 1 (call-leaf get (offsetof Io hash)) 16 16)
  (call-leaf say 1 (bytes " "))
  (call-leaf say_num 1 n 10 1)
  (call-leaf say 1 (bytes " ; "))
  (call-leaf say_name i)
  (call-leaf say 1 (bytes ": "))
  (call-leaf say_num 1 n 10 1)
  (return (call-leaf say 1 (bytes " calls\n"))))

;; Whether the trace and its n calls are those of golden row i.
(def- golden_row ((i i64) (n i64)) -> i64
  (return (if (and (= (table-ref golden (* i 2)) (call-leaf get (offsetof Io hash))) (= (table-ref golden (+ (* i 2) 1)) n)) 1 0)))

;; Compare the trace of a scenario of n calls with the next golden row and start the next trace.
(def- row ((n i64)) -> i64
  (let ((i i64 (call-leaf bump (offsetof Io row))))
    (if (= (call-leaf get (offsetof Io record)) 1)
      (call-leaf say_row i n)
      (if (= (call-leaf golden_row i n) 0)
        (progn
          (call-leaf say 1 (bytes "STEPS_MISMATCH"))
          (call-leaf say_row i n)
          (call-leaf c_exit 1))))
    (return (call-leaf put (offsetof Io hash) 1469598103934665603))))

;; Row i of `fresh`.
(def- fresh_row ((i i64)) -> i64 (return (table-ref fresh i)))

;; Check row i of `fresh` and print the hex/index prefix on mismatch or recording; returns 1 when the label must follow.
(def- digest_head ((i i64) (got i64)) -> i64
  (if (= (call-leaf get (offsetof Io record)) 0)
    (progn
      (if (= got (call-leaf fresh_row i)) (return 0))
      (call-leaf say 1 (bytes "DIGEST_MISMATCH"))))
  (call-leaf say 1 (bytes "   0x"))
  (call-leaf say_num 1 got 16 16)
  (call-leaf say 1 (bytes " ; "))
  (call-leaf say_num 1 i 10 1)
  (call-leaf say 1 (bytes " "))
  (return 1))

;; Compare a value with row i of `fresh`.
(def- digest ((what (slice u8)) (i i64) (got i64)) -> i64
  (if (= (call-leaf digest_head i got) 0) (return 0))
  (call-leaf say 1 what)
  (call-leaf say 1 (bytes "\n"))
  (if (= (call-leaf get (offsetof Io record)) 0) (call-leaf c_exit 1))
  (return 0))

;; Compare the trace since the last row or checkpoint with row i of `fresh` and start the next trace.
(def- checkpoint ((what (slice u8)) (i i64)) -> i64
  (call-leaf digest what i (call-leaf get (offsetof Io hash)))
  (return (call-leaf put (offsetof Io hash) 1469598103934665603)))

;; Read the layout numbers. There must be exactly one for each field of C.
(def- read_layout ((s i64)) -> i64
  (let ((p i64 (call-leaf zalloc (sizeof C))) (i i64 0) (c i64 (call-leaf ldb s)) (v i64 0))
    (while (!= c 0)
      (set! v 0)
      (while (and (>= c 48) (<= c 57))
        (set! v (+ (* v 10) (- c 48)))
        (set! s (+ s 1))
        (set! c (call-leaf ldb s)))
      (if (or (>= i (sizeof C)) (and (!= c 32) (!= c 0))) (call-leaf fail (bytes "layout argument: too long or not a number")))
      (call-leaf sto (+ p i) v)
      (set! i (+ i 8))
      (if (= c 32)
        (progn
          (set! s (+ s 1))
          (set! c (call-leaf ldb s)))))
    (if (!= i (sizeof C)) (call-leaf fail (bytes "layout argument: too short")))
    (return p)))

;; Store a new zeroed table in a state word.
(def- table ((o i64) (n i64)) -> i64 (return (call-leaf put o (call-leaf zalloc n))))

;; Allocate the tables and find the driver functions and the runtime's own variables by name.
(def- setup ((layout i64)) -> i64
  (call-leaf put (offsetof Io lay) (call-leaf read_layout layout))
  (call-leaf table (offsetof Io queue) 196608)
  (call-leaf table (offsetof Io regions) 9600)
  (call-leaf table (offsetof Io marks) 512)
  (call-leaf table (offsetof Io recs) 1024)
  (call-leaf table (offsetof Io waits) 1024)
  (call-leaf table (offsetof Io quants) 288)
  (call-leaf table (offsetof Io packs) 40)
  (call-leaf table (offsetof Io mem) 2080)
  (call-leaf table (offsetof Io streams) (call-leaf csize (offsetof C RtCudaStreamsState)))
  (call-leaf put (offsetof Io stage) (call-leaf symbol (bytes "io_rt_bulk_stage")))
  (call-leaf put (offsetof Io pipe_na) (call-leaf symbol (bytes "io_RT_BULK_PIPE_NA")))
  (call-leaf put (offsetof Io h2da) (call-leaf symbol (bytes "io_d_h2da")))
  (call-leaf put (offsetof Io d2ha) (call-leaf symbol (bytes "io_d_d2ha")))
  (call-leaf put (offsetof Io h2d) (call-leaf symbol (bytes "io_d_h2d")))
  (call-leaf put (offsetof Io d2h) (call-leaf symbol (bytes "io_d_d2h")))
  (call-leaf put (offsetof Io new) (call-leaf symbol (bytes "io_d_new")))
  (call-leaf put (offsetof Io del) (call-leaf symbol (bytes "io_d_del")))
  (call-leaf put (offsetof Io rec) (call-leaf symbol (bytes "io_d_rec")))
  (call-leaf put (offsetof Io join) (call-leaf symbol (bytes "io_d_join")))
  (call-leaf put (offsetof Io wait) (call-leaf symbol (bytes "io_d_wait")))
  (call-leaf put (offsetof Io sync) (call-leaf symbol (bytes "io_d_sync")))
  (call-leaf put (offsetof Io query) (call-leaf symbol (bytes "io_d_query")))
  (call-leaf put (offsetof Io batch) (call-leaf symbol (bytes "io_d_batch")))
  (call-leaf put (offsetof Io launch) (call-leaf symbol (bytes "io_d_launch")))
  (call-leaf put (offsetof Io alloc) (call-leaf symbol (bytes "io_d_alloc")))
  (call-leaf put (offsetof Io free) (call-leaf symbol (bytes "io_d_free")))
  (call-leaf put (offsetof Io fill) (call-leaf symbol (bytes "io_d_fill")))
  (call-leaf put (offsetof Io pin) (call-leaf symbol (bytes "io_d_pin")))
  (call-leaf put (offsetof Io unpin) (call-leaf symbol (bytes "io_d_unpin")))
  (return (call-leaf put (offsetof Io hash) 1469598103934665603)))

;; Free the tables and the state.
(def- teardown () -> i64
  (let ((o i64 (offsetof Io lay)))
    (while (<= o (offsetof Io mem))
      (call-leaf c_free (call-leaf get o))
      (set! o (+ o 8)))
    (call-leaf c_free (call-leaf get (offsetof Io streams)))
    (call-leaf c_free (call-leaf io_root))
    (return 0)))

;; The copy sweeps: every shape in every direction, pinned and pageable, with no batch call, with one, and with one that
;; the driver doesn't support. Shape 5 is always pinned. The row counts the calls of the in-place uploads.
(def- copy_rows ((batches i64)) -> i64
  (let ((bm i64 0) (k i64 0) (mode i64 0) (n i64 0))
    (while (< bm batches)
      (set! k 0)
      (while (< k 7)
        (set! mode 0)
        (while (< mode 3)
          (call-leaf put (offsetof Io batch_mode) bm)
          (call-leaf put (offsetof Io query_rc) (- bm 1))
          (set! n (call-leaf sweep_copy k mode 1))
          (if (and (!= k 5) (= bm 0)) (set! n (+ n (call-leaf sweep_copy k mode 0))))
          (set! mode (+ mode 1)))
        (call-leaf row n)
        (set! k (+ k 1)))
      (set! bm (+ bm 1)))
    (return (call-leaf put (offsetof Io batch_mode) 0))))

;; Files of 0, 70,000 and 17 MiB + 3 bytes, paired transfers above 64 MiB, and SafeTensors uploads and saves.
(def- file_rows () -> i64
  (let ((n i64 0) (k i64 0))
    (set! n (+ n (call-leaf sweep_fd 0 1 1)))
    (set! n (+ n (call-leaf sweep_fd 0 0 1)))
    (set! n (+ n (call-leaf sweep_fd 70000 1 1)))
    (set! n (+ n (call-leaf sweep_fd 70000 0 1)))
    (set! n (+ n (call-leaf sweep_fd 17825795 1 0)))
    (set! n (+ n (call-leaf sweep_fd 17825795 0 0)))
    (call-leaf row n)
    (call-leaf row (call-leaf sweep_fd 75497476 1 1))
    (call-leaf row (call-leaf sweep_fd 67108868 0 1))
    (while (< k 4)
      (set! n (call-leaf sweep_st k 1))
      (set! n (+ n (call-leaf sweep_st k 0)))
      (call-leaf row n)
      (set! k (+ k 1)))
    (return 0)))

;; Files of 0 and 70,000 bytes for a quick run, whose Memcheck then also sees the pinned and the heap staging of a file.
(def- small_files () -> i64
  (let ((i i64 0))
    (while (< i 8)
      (call-leaf sweep_fd (if (< i 4) 0 70000) (bit-and i 1) (bit-and (shr i 1) 1))
      (set! i (+ i 1)))
    (return (call-leaf checkpoint (bytes "full disk and small files") 9))))

;; Entry point. Exits 0 after "IO_STEPS_OK <rows>" if every check passed.
(def io_main ((argc i64) (argv i64)) -> i64
  (let ((n i64 (call-leaf int argc)) (i i64 2) (quick i64 0))
    (call-leaf io_root_set (call-leaf c_calloc 1 (sizeof Io)))
    (if (< n 2) (call-leaf fail (bytes "usage: io_steps <layout numbers> [quick] [record]")))
    (call-leaf setup (call-leaf w argv 1))
    (while (< i n)
      (if (= (call-leaf is (call-leaf w argv i) (bytes "quick")) 1) (set! quick 1))
      (if (= (call-leaf is (call-leaf w argv i) (bytes "record")) 1) (call-leaf put (offsetof Io record) 1))
      (set! i (+ i 1)))
    (call-leaf copy_rows (if (= quick 1) 1 3))
    (if (= quick 1) (call-leaf put (offsetof Io row) 21))
    (call-leaf row (call-leaf sweep_pipe 1))
    (call-leaf row (call-leaf sweep_pipe 0))
    (call-leaf row (call-leaf sweep_part))
    (call-leaf row (call-leaf sweep_dma))
    (call-leaf full_disk)
    (if (= quick 1) (call-leaf small_files) (call-leaf file_rows))
    (call-leaf leaf_contracts)
    (call-leaf quant_checks)
    (call-leaf fence_checks quick)
    (if (= (call-leaf get (offsetof Io record)) 0)
      (progn
        (call-leaf say 1 (bytes "IO_STEPS_OK "))
        (call-leaf say_num 1 (call-leaf get (offsetof Io row)) 10 1)
        (call-leaf say 1 (bytes "\n"))))
    (call-leaf teardown)
    (return 0)))
