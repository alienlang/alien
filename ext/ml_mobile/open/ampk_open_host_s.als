;;; Calls of the native open (Sections 4.4, 7.3 and 7.4). ampk_open_s.als decides every step of a budget, open or close,
;;; and ampk_open_proc_s.als those of a Linux headroom probe. This module turns each operation that those steps name
;;; into calls of libc, the runtime and the caller's callbacks. ampk_open_api_s.als holds the public functions, the
;;; ledger and the hooks.
;;;
;;; Alien-S can take the address of a C function but not call it. A loop in ampk_pool.c makes the calls: until
;;; ampk_open_step returns 0, it calls the function in fn with the words a to j and passes the result back.

;; The lock, optional services and constants of the operating system, in ampk_open_linux_s.als and its Apple siblings.
(extern-leaf ampk_open_os ((i i64)) -> i64)
(extern-leaf ampk_open_file_size ((st (slice u8))) -> i64)
(extern-leaf ampk_open_run ((a i64) (b i64) (c i64) (d i64) (kind i64) (first i64)) -> i64)

(extern-data ledger "ampk_open_ledger")
(extern-data hooks "ampk_open_hooks")
(extern-data mutex "ampk_open_mutex")
(extern-data defaults "ampk_open_defaults")
(extern-data c-open "open")
(extern-data c-fcntl "fcntl")
(extern-data c-close "close")
(extern-data c-fstat "fstat")
(extern-data c-read "read")
(extern-data c-pread "pread")
(extern-data c-mmap "mmap")
(extern-data c-munmap "munmap")
(extern-data c-memset "memset")
(extern-data open-next "ampk_open_next")
(extern-data open-probe "ampk_open_probe")
(extern-data open-admit "ampk_open_admit")
(extern-data ledger-set "ampk_open_ledger_set")
(extern-data cpu-detect "ampk_cpu_detect")
(extern-data find-tier "ampk_find_tier")
(extern-data select-tier "ampk_select_tier")
(extern-data tier-supported "ampk_tier_supported")
(extern-data validate-prefix "ampk_validate_prefix")
(extern-data compute-layout "ampk_compute_layout")
(extern-data view-tail "ampk_view_tail")
(extern-data validate-tensors "ampk_validate_tensors")
(extern-data validate-plan "ampk_validate_plan_full")
(extern-data validate-tokenizer "ampk_validate_tokenizer")
(extern-data build-vocab-idx "ampk_tok_build_vocab_idx")
(extern-data whisper-meta "ampk_whisper_parse_meta")
(extern-data init-roles "ampk_init_roles")
(extern-data pool-bytes "ampk_pool_struct_bytes")
(extern-data pool-init "ampk_pool_init")
(extern-data pool-run "ampk_pool_run")
(extern-data pool-run-dyn "ampk_pool_run_dyn")
(extern-data pool-record-sp "ampk_pool_record_sp")
(extern-data pool-destroy "ampk_pool_destroy")
(extern-data metal-eligible "ampk_metal_prefix_eligible")
(extern-data metal-stats "ampk_metal_fill_stats")
(extern-data metal-init "ampk_metal_init")
(extern-data metal-exec "ampk_metal_exec_step")
(extern-data metal-argmax "ampk_metal_sample_argmax")
(extern-data metal-close "ampk_metal_close")

;; Messages 1 to 45 are those of ampk_open_s.als, 46 is for an operation it should not name, 47 to 55 are the results of
;; ampk_view_tail, and 56 and 57 those of the other section validators. Each is one line.
(const-cstr messages "invalid arguments to ampk_budget
invalid arguments to ampk_open
invalid fd or output pointer
invalid path or output pointer
unknown backend option
unknown metal_profile_policy
available-memory check cannot be disabled on physical iOS
disable_avail_check requires a non-zero memory_ceiling
AMPK_WEIGHTS_MAP requires a file path or descriptor
failed to duplicate fd
unable to open package path
descriptor is not a regular file
path is not a regular file
requested CPU tier not supported on this CPU
invalid package size
invalid package file size
short prefix read
prefix validation failed
invalid host stack or region sizing
Metal backend not eligible for this model or device
insufficient memory
model budget exceeds host memory ceiling
insufficient host available memory
insufficient cgroup memory headroom
admission ledger full
unable to query host available memory
failed to map static slab
missing WEIGHTS section
short read of META tail
non-zero structural gap
non-zero gap before WEIGHTS
non-zero trailing gap
non-zero end gap
short optional section read
short trailing optional section
short TENSORS read
short WEIGHTS read
short PLAN read
short MEMPLAN read
short TOKENIZER read
file size changed before WEIGHTS mmap
mmap of WEIGHTS failed
trailing bytes past file size
file size changed during open
worker pool init failed
unknown open operation
META variable tail truncated
META variable tail count exceeds section
unknown META tail key
Whisper META tail key in a non-Whisper package
duplicate META tail key
META tail entry out of bounds
invalid UTF-8 in META tail
invalid token-id array in META tail
META tail token id >= vocab
TENSORS validation failed
PLAN/MEMPLAN validation failed")

;; Callers keep the address of a message, which Alien-S has only for mutable statics: say copies each one here.
(static-buf text 2048)
(static-data addrs (array u64 1) ((static-addr text)) :ro)

;; The record of one entry, 23584 bytes on the stack of the C loop. A struct stat or vm_statistics64 follows at 160, the
;; run record of ampk_open_s.als at 320 and the probe record of ampk_open_proc_s.als at 2896.
;;   fn is the function to call with a to j, or 0 to resume the steps with save, the result of their operation. A new
;;   entry has its kind there, and a finished one its result.
;;   then is the case of begin, act or settle that reads the result, or 255 when finished.
;;   probing is 2576, the distance between the two step records, while the steps of a probe run.
;;   word and count are results that C writes through a pointer.
(struct-layout Host
  (fn u64) (then u64) (a u64) (b u64) (c u64) (d u64) (e u64) (f u64) (g u64) (h u64) (i u64) (j u64)
  (save u64) (opts u64) (err u64) (on_mac u64) (probing u64) (word u64) (count u64))

;; The head of both step records, then the inputs of a run.
(struct-layout Request (pc u64) (a u64) (b u64) (c u64) (d u64) (got u64) (slab u64) (slab_len u64))
(struct-layout Input
  (kind u64) (src u64) (out u64) (ios u64) (stack_min u64) (pool_size u64))

;; Read or write the word at an address from C.
(def- peek ((addr i64)) -> i64
  (let ((s (slice u8) (slice-from-addr addr 8))) (return (load-u64 s 0))))
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- poke ((addr i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf as-words addr)
    (if (ptr-null? p) (return 0))
    (ptr-put-u64! p 0 v))
  (return 0))

;; Store a code and message i through e, unless it is absent, and return the code.
(def- say ((e i64) (code i64) (i i64)) -> i64
  (let ((at i64 0))
    (while (and (> i 1) (>= at 0) (< at (len messages)))
      (if (= (at messages at) 10) (set! i (- i 1)))
      (set! at (+ at 1)))
    (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf as-words e)
      (if (ptr-null? p) (return code))
      (ptr-put-u64! p 0 code)
      (ptr-put-u64! p 1 (+ (table-ref addrs 0) at)))
    (while (and (>= at 0) (< at (len messages)) (< at (len text)))
      (let ((ch i64 (at messages at)))
        (put! text at (if (= ch 10) 0 ch))
        (if (<= ch 10) (return code)))
      (set! at (+ at 1))))
  (return code))

;; Take (0) or release (1) the lock, then continue at case then.
(def- lock ((s (slice u8 mut)) (release i64) (then i64)) -> i64
  (if (< (len s) 320) (return 0))
  (field-put! Host then s 0 then)
  (field-put! Host a s 0 (extern-addr mutex))
  (field-put! Host fn s 0 (call-leaf ampk_open_os release))
  (return 0))

;; A budget or open starts at case 0 with a source, options, an output and an ampk_err, and cases 1 to 3 collect its
;; other inputs. Case 4 closes model a. Case 7 takes the lock, under which a and b become a test hook or receive the
;; ledger totals.
(def- begin ((s (slice u8 mut)) (then i64) (kind i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let ((rc i64 (field-get Host save s 0)) (a i64 (field-get Host a s 0)) (b i64 (field-get Host b s 0)) (fn i64 0))
    (field-put! Host save s 0 0)
    (cond
      ((= then 0)
       (field-put! Host opts s 0 (if (= b 0) (extern-addr defaults) b))
       (field-put! Host err s 0 (field-get Host d s 0))
       (field-put! Input kind s 384 kind)
       (field-put! Input src s 384 a)
       (field-put! Input out s 384 (field-get Host c s 0)))
      ((= then 1)
       (field-put! Host on_mac s 0 rc)
       (field-put! Input ios s 384 (if (= rc 0) 1 0)))
      ((= then 2) (field-put! Input stack_min s 384 rc))
      ((= then 3)
       (field-put! Input pool_size s 384 rc)
       (return 0))
      ((= then 4)
       (field-put! Request pc s 320 42)
       (field-put! Request slab s 320 a)
       (field-put! Request slab_len s 320 3792)
       (return 0))
      ((= then 7)
       (field-put! Host opts s 0 kind)
       (field-put! Host err s 0 a)
       (return (call-leaf lock s 0 8)))
      ((= then 8)
       (set! kind (field-get Host opts s 0))
       (set! a (field-get Host err s 0))
       (if (= kind 58)
         (progn
           (call-leaf poke a (call-leaf peek (extern-addr ledger)))
           (call-leaf poke b (call-leaf peek (+ (extern-addr ledger) 8))))
         (progn
           (set! kind (+ (extern-addr hooks) (if (= kind 56) 0 16)))
           (call-leaf poke kind a)
           (call-leaf poke (+ kind 8) b)))
       (return (call-leaf lock s 1 9)))
      (else
       (field-put! Host then s 0 255)
       (return 0)))
    ;; Only a physical iOS device names case 1, and Apple systems skip 2: they keep the smallest thread stack below the
    ;; 64 KiB that every worker has.
    (while (= fn 0)
      (set! then (+ then 1))
      (set! fn (cond ((= then 1) (call-leaf ampk_open_os 7)) ((= then 2) (call-leaf ampk_open_os 2))
                     (else (extern-addr pool-bytes)))))
    (field-put! Host fn s 0 fn)
    (field-put! Host then s 0 then)
    (field-put! Host a s 0 (if (= then 2) 75 2))
    (return 0)))

;; The size of the model's section of a kind, from the index and section table of its ampk_prefix_info.
(def- section_size ((m i64) (kind i64)) -> i64
  (let ((v (slice u8) (slice-from-addr m 664)))
    (return (load-u64 v (+ 136 (shl (bit-and (load-u32 v (+ 632 (shl (bit-and kind 7) 2))) 15) 5))))))

;; The runtime's section validators in order: TENSORS (28), PLAN (29), TOKENIZER (30) with its vocabulary index (31),
;; Whisper META (32), then the roles (33) and Regions 2 to 4, which are cleared to fault them in.
(def- check_sections ((s (slice u8 mut)) (then i64) (rc i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let* ((m i64 (field-get Request slab s 320)) (r1 i64 (field-get Request a s 320)) (e i64 (field-get Host err s 0)))
    (if (!= rc 0) (return 0))
    (let ((v (slice u8) (slice-from-addr m 3792)))
      (let ((meta i64 (load-u64 v 2112)) (tensors i64 (field-get Host a s 0)) (size i64 (field-get Host b s 0)))
        (if (or (= then 31) (and (= then 29) (>= (load-u32 v 656) 16)))
          (set! then (if (= (bit-and (call-leaf peek meta) 4294967295) 2) 31 32)))
        (field-put! Host then s 0 (+ then 1))
        (cond
          ((= then 27)
           (field-put! Host a s 0 (load-u64 v 2120))
           (field-put! Host b s 0 (call-leaf section_size m 2))
           (field-put! Host c s 0 (+ m 104))
           (field-put! Host d s 0 (+ (slice-addr s) (offsetof Host word)))
           (field-put! Host fn s 0 (extern-addr validate-tensors)))
          ;; The words of 27 are also the second half of these.
          ((= then 28)
           (field-put! Host a s 0 (load-u64 v 2128))
           (field-put! Host b s 0 (call-leaf section_size m 4))
           (field-put! Host c s 0 (load-u64 v 2136))
           (field-put! Host d s 0 (call-leaf section_size m 5))
           (field-put! Host e s 0 tensors) (field-put! Host f s 0 size)
           (field-put! Host g s 0 (+ m 104)) (field-put! Host h s 0 (+ r1 (load-u64 v 832)))
           (field-put! Host i s 0 (load-u64 v 840))
           (field-put! Host j s 0 (+ (slice-addr s) (offsetof Host word)))
           (field-put! Host fn s 0 (extern-addr validate-plan)))
          ((= then 29)
           (field-put! Host a s 0 (+ m 104)) (field-put! Host b s 0 (+ r1 (load-u64 v 928)))
           (field-put! Host c s 0 (call-leaf section_size m 6))
           (field-put! Host d s 0 (+ r1 (load-u64 v 848)))
           (field-put! Host e s 0 (load-u64 v 856)) (field-put! Host f s 0 (+ r1 (load-u64 v 864)))
           (field-put! Host g s 0 (load-u64 v 872)) (field-put! Host h s 0 (+ m 976))
           (field-put! Host i s 0 e)
           (field-put! Host fn s 0 (extern-addr validate-tokenizer)))
          ;; Set has_tok, below max_stack_used, which no worker has raised yet.
          ((= then 30)
           (call-leaf poke (+ m 24) 1)
           (field-put! Host a s 0 (+ m 976)) (field-put! Host b s 0 (+ r1 (load-u64 v 880)))
           (field-put! Host c s 0 (load-u64 v 888))
           (field-put! Host fn s 0 (extern-addr build-vocab-idx)))
          ((= then 31)
           (let ((end i64 (field-get Request b s 320)))
             (field-put! Host a s 0 m) (field-put! Host b s 0 (+ meta 512))
             (field-put! Host c s 0 (if (u> end 1152) (- end 1152) 0)) (field-put! Host d s 0 e)
             (field-put! Host fn s 0 (extern-addr whisper-meta))))
          ((= then 32)
           (field-put! Host a s 0 m) (field-put! Host b s 0 e)
           (field-put! Host fn s 0 (extern-addr init-roles)))
          (else
           (field-put! Host then s 0 19)
           (field-put! Host a s 0 (field-get Request c s 320)) (field-put! Host b s 0 0)
           (field-put! Host c s 0 (field-get Request d s 320))
           (field-put! Host fn s 0 (extern-addr c-memset)))))))
  (return 0))

;; Host available memory (cg 0) or cgroup v2 headroom (cg 1) to the address in b: the test hook, else the probe of
;; ampk_open_proc_s.als on Linux, whose steps 0 and 1 start them, else the Mach statistics or, on a physical iOS device,
;; the process allowance.
(def- ask_headroom ((s (slice u8 mut)) (cg i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let ((hook i64 (extern-addr hooks)) (fn i64 0) (then i64 34))
    (if (!= cg 0) (set! hook (+ hook 16)))
    (set! fn (call-leaf peek hook))
    (field-put! Host a s 0 (call-leaf peek (+ hook 8)))
    (field-put! Host b s 0 (+ (slice-addr s) (offsetof Host word)))
    (if (= fn 0)
      (progn
        (set! then 37)
        (set! fn (call-leaf ampk_open_os 9))
        (cond
          ((= fn 0)
           (field-put! Request pc s 2896 cg)
           (field-put! Host probing s 0 2576))
          ((!= cg 0) (return 0))
          ((!= (field-get Input ios s 384) 0)
           (set! then 36)
           (set! fn (call-leaf ampk_open_os 8))))))
    (field-put! Host fn s 0 fn)
    (field-put! Host then s 0 then)
    (return 0)))

;; Start operation op, which ampk_open_s.als lists. Its words a to d are also those of the call unless its case sets
;; others. Case 18 reads the int that most calls return. Those that return nothing use 19 with the 0 in save.
(def- act ((s (slice u8 mut)) (op i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let* ((rec i64 (+ 320 (bit-and (field-get Host probing s 0) 4095)))
         (word i64 (+ (slice-addr s) (offsetof Host word)))
         (a i64 (field-get Request a s rec)) (b i64 (field-get Request b s rec)) (c i64 (field-get Request c s rec))
         (d i64 (field-get Request d s rec)) (m i64 (field-get Request slab s 320)))
    (field-put! Host word s 0 0)
    (field-put! Host save s 0 0)
    (field-put! Host then s 0 18)
    (field-put! Host a s 0 a) (field-put! Host b s 0 b)
    (field-put! Host c s 0 c) (field-put! Host d s 0 d)
    (cond
      ;; A finished probe is the result of its operation. A finished run is the result of the entry.
      ((= op 0)
       (field-put! Host save s 0 a)
       (if (!= rec 320)
         (progn
           (field-put! Host probing s 0 0)
           (if (!= a 0) (call-leaf poke (field-get Request b s 320) b))
           (return 0)))
       (if (u>= a 256)
         (field-put! Host save s 0 (call-leaf say (field-get Host err s 0) (bit-and a 255) (shr a 8))))
       (field-put! Host then s 0 255))
      ;; A FIFO would block an open without O_NONBLOCK, which case 20 clears. fcntl is variadic, so Apple arm64 takes
      ;; its argument from the first stack word, i, and every other target from c.
      ((= op 1)
       (field-put! Host c s 0 0)
       (field-put! Host i s 0 0)
       (if (!= a 0)
         (progn
           (field-put! Host then s 0 20)
           (field-put! Host b s 0 (call-leaf ampk_open_os 3))
           (field-put! Host fn s 0 (extern-addr c-open)))
         (progn
           (field-put! Host a s 0 b) (field-put! Host b s 0 (call-leaf ampk_open_os 4))
           (field-put! Host fn s 0 (extern-addr c-fcntl)))))
      ((= op 2) (field-put! Host fn s 0 (extern-addr c-close)))
      ;; ampk_open_file_size tells the two Linux layouts apart by whether the last word is written.
      ((= op 3)
       (put-u64! s 296 -1)
       (field-put! Host then s 0 21)
       (field-put! Host b s 0 (+ (slice-addr s) 160))
       (field-put! Host fn s 0 (extern-addr c-fstat)))
      ((= op 4)
       (field-put! Host then s 0 17)
       (field-put! Host a s 0 c) (field-put! Host b s 0 a)
       (field-put! Host c s 0 b)
       (field-put! Host fn s 0 (if (< d 0) (extern-addr c-read) (extern-addr c-pread))))
      ;; read_at takes the context, offset, buffer, size and result, and read_seq all but the offset.
      ((= op 5)
       (field-put! Host then s 0 23)
       (field-put! Host b s 0 d)
       (field-put! Host c s 0 a) (field-put! Host d s 0 b)
       (field-put! Host e s 0 word)
       (field-put! Host a s 0 (call-leaf peek (+ c 24)))
       (let ((fn i64 (call-leaf peek c)))
         (if (= fn 0)
           (progn
             (field-put! Host b s 0 a)
             (field-put! Host c s 0 b) (field-put! Host d s 0 word)
             (set! fn (call-leaf peek (+ c 8)))))
         (field-put! Host fn s 0 fn)))
      ((= op 6)
       (field-put! Host a s 0 (call-leaf peek (+ a 24)))
       (field-put! Host fn s 0 (call-leaf peek (+ a 16))))
      ;; PROT_READ is 1, PROT_WRITE 2 and MAP_PRIVATE 2 everywhere.
      ((= op 7)
       (field-put! Host then s 0 22)
       (field-put! Host a s 0 0) (field-put! Host b s 0 a)
       (field-put! Host e s 0 b) (field-put! Host f s 0 c)
       (field-put! Host c s 0 (if (< b 0) 3 1))
       (field-put! Host d s 0 (if (< b 0) (call-leaf ampk_open_os 5) 2))
       (field-put! Host fn s 0 (extern-addr c-mmap)))
      ((= op 8) (field-put! Host fn s 0 (extern-addr c-munmap)))
      ((= op 9)
       (field-put! Host then s 0 24)
       (field-put! Host fn s 0 (extern-addr cpu-detect)))
      ((= op 10)
       (field-put! Host c s 0 0) (field-put! Host d s 0 c)
       (field-put! Host e s 0 word)
       (field-put! Host fn s 0 (extern-addr validate-prefix)))
      ((= op 11)
       (field-put! Host b s 0 (field-get Host opts s 0))
       (field-put! Host c s 0 b) (field-put! Host d s 0 c)
       (field-put! Host e s 0 d) (field-put! Host f s 0 (+ d 296))
       (field-put! Host g s 0 (field-get Host err s 0))
       (field-put! Host fn s 0 (extern-addr compute-layout)))
      ((= op 12)
       (field-put! Host then s 0 23)
       (field-put! Host c s 0 (field-get Host on_mac s 0)) (field-put! Host d s 0 c)
       (field-put! Host e s 0 (field-get Host opts s 0)) (field-put! Host f s 0 (+ c 176))
       (field-put! Host g s 0 (+ c 88)) (field-put! Host h s 0 word)
       (field-put! Host fn s 0 (extern-addr metal-eligible)))
      ((= op 13)
       (let ((meta i64 (call-leaf peek (+ m 2112))))
         (field-put! Host then s 0 26)
         (field-put! Host a s 0 (+ meta 512)) (field-put! Host b s 0 a)
         (field-put! Host c s 0 (bit-and (call-leaf peek (+ meta 64)) 4294967295))
         (field-put! Host d s 0 (bit-and (call-leaf peek meta) 4294967295)))
       (field-put! Host fn s 0 (extern-addr view-tail)))
      ((= op 14) (call-leaf check_sections s 27 0))
      ((= op 15)
       (call-leaf poke (+ m 2416) (extern-addr pool-run))
       (call-leaf poke (+ m 2424) (extern-addr pool-run-dyn))
       (call-leaf poke (+ m 2432) (extern-addr pool-record-sp))
       (field-put! Host b s 0 (shr (call-leaf peek (+ m 8)) 32))
       (field-put! Host c s 0 b)
       (field-put! Host d s 0 (shr (call-leaf peek (+ (field-get Host opts s 0) 32)) 32))
       (field-put! Host e s 0 (+ m 28))
       (field-put! Host fn s 0 (extern-addr pool-init)))
      ((= op 16) (call-leaf lock s (if (= a 0) 1 0) 19))
      ((= op 17) (call-leaf ask_headroom s a))
      ((= op 18)
       (field-put! Host a s 0 (extern-addr ledger)) (field-put! Host b s 0 1552)
       (field-put! Host c s 0 a) (field-put! Host d s 0 88)
       (field-put! Host e s 0 (field-get Host opts s 0)) (field-put! Host f s 0 64)
       (field-put! Host g s 0 b) (field-put! Host h s 0 c)
       (field-put! Host i s 0 d)
       (field-put! Host fn s 0 (extern-addr open-admit)))
      ((= op 19) (call-leaf lock s 0 40))
      ((= op 20)
       (field-put! Host then s 0 19)
       (field-put! Host a s 0 (+ m 3672)) (field-put! Host b s 0 0)
       (field-put! Host c s 0 b) (field-put! Host d s 0 0)
       (field-put! Host e s 0 0) (field-put! Host f s 0 a)
       (field-put! Host fn s 0 (extern-addr metal-stats)))
      ((= op 21)
       (field-put! Host then s 0 42)
       (field-put! Host a s 0 m) (field-put! Host b s 0 a)
       (field-put! Host c s 0 word) (field-put! Host d s 0 (if (= b 0) 0 (field-get Host err s 0)))
       (field-put! Host fn s 0 (extern-addr metal-init)))
      ((= op 22)
       (field-put! Host then s 0 43)
       (field-put! Host a s 0 m)
       (field-put! Host fn s 0 (extern-addr metal-close)))
      (else
       (field-put! Host save s 0 (call-leaf say (field-get Host err s 0) 8 46))
       (field-put! Host then s 0 255))))
  (return 0))

;; Finish an operation with the result rc of its last call, or make its next one. save starts as the C int in rc.
(def- settle ((s (slice u8 mut)) (then i64) (rc i64) (saved i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let* ((n i64 (field-get Host save s 0)) (m i64 (field-get Request slab s 320)) (word i64 (field-get Host word s 0))
         (at i64 (slice-addr s)) (out i64 (field-get Request b s 320)))
    (cond
      ;; 17 passes on a byte count, 18 the int already in save and 19 the saved result.
      ((= then 17) (field-put! Host save s 0 rc))
      ((= then 19) (field-put! Host save s 0 saved))
      ((= then 20)
       (if (< n 0) (return 0))
       (field-put! Host then s 0 19)
       (field-put! Host a s 0 n) (field-put! Host b s 0 4)
       (field-put! Host fn s 0 (extern-addr c-fcntl)))
      ((= then 21)
       (slice-sub file s 160 160)
       (if (= n 0) (field-put! Host save s 0 (call-leaf ampk_open_file_size file))))
      ((= then 22) (field-put! Host save s 0 (if (= rc -1) 0 rc)))
      ((= then 23) (field-put! Request got s 320 word))
      ;; The CPU features fit one word, as argument and as result.
      ((= then 24)
       (field-put! Host then s 0 25)
       (field-put! Host count s 0 rc)
       (let ((name i64 (call-leaf peek (+ (field-get Host opts s 0) 48))))
         (field-put! Host a s 0 (if (= name 0) rc name))
         (field-put! Host fn s 0 (if (= name 0) (extern-addr select-tier) (extern-addr find-tier)))))
      ((= then 25)
       (field-put! Host save s 0 rc)
       (if (= rc 0) (return 0))
       (field-put! Host then s 0 41)
       (field-put! Host a s 0 rc) (field-put! Host b s 0 (field-get Host count s 0))
       (field-put! Host fn s 0 (extern-addr tier-supported)))
      ;; The messages of the META tail, TENSORS and PLAN validators. The later ones store their own.
      ((and (!= n 0) (>= then 26) (< then 30))
       (field-put! Host save s 0
         (call-leaf say (field-get Host err s 0) 2 (if (= then 26) (+ n 46) (+ then 28)))))
      ((and (> then 26) (< then 34)) (call-leaf check_sections s then (if (= then 31) 0 n)))
      ((= then 34)
       (set! word (bit-and word 4294967295))
       (field-put! Host save s 0 word)
       (if (!= word 0) (call-leaf poke out rc)))
      ((= then 36)
       (field-put! Host save s 0 1)
       (call-leaf poke out rc))
      ;; host_statistics64 with HOST_VM_INFO64 fills 38 words: free_count is the first and inactive_count the third.
      ((= then 37)
       (field-put! Host then s 0 38)
       (field-put! Host a s 0 rc)
       (field-put! Host fn s 0 (call-leaf ampk_open_os 10)))
      ((= then 38)
       (field-put! Host then s 0 39)
       (field-put! Host a s 0 saved) (field-put! Host b s 0 4)
       (field-put! Host c s 0 (+ at 160)) (field-put! Host d s 0 (+ at (offsetof Host count)))
       (field-put! Host count s 0 38)
       (field-put! Host fn s 0 (call-leaf ampk_open_os 11)))
      ((= then 39)
       (field-put! Host save s 0 (if (= n 0) 1 0))
       (if (= n 0) (call-leaf poke out (* word (+ (load-u32 s 160) (load-u32 s 168))))))
      ;; Under the lock, set slot a to out and c bytes. A slot without bytes is free.
      ((= then 40)
       (field-put! Host then s 0 44)
       (field-put! Host a s 0 (extern-addr ledger)) (field-put! Host b s 0 1552)
       (field-put! Host c s 0 (field-get Request a s 320)) (field-put! Host d s 0 out)
       (field-put! Host e s 0 (field-get Request c s 320))
       (field-put! Host f s 0 (if (= out 0) 0 1))
       (field-put! Host fn s 0 (extern-addr ledger-set)))
      ((= then 41) (field-put! Host save s 0 (if (= n 0) 0 saved)))
      ((= then 42)
       (field-put! Request got s 320 (if (= (bit-and word 4294967295) 0) 0 1))
       (if (= n 0)
         (progn
           (call-leaf poke (+ m 3776) (extern-addr metal-exec))
           (call-leaf poke (+ m 3784) (extern-addr metal-argmax)))))
      ((= then 43)
       (let ((pool i64 (call-leaf peek (+ m 2408))))
         (field-put! Host then s 0 19)
         (field-put! Host save s 0 0)
         (field-put! Host a s 0 pool)
         (if (!= pool 0) (field-put! Host fn s 0 (extern-addr pool-destroy)))))
      ((= then 44) (call-leaf lock s 1 19))))
  (return 0))

;; Name the next call, given the result of the last one and errno. Returns 0 when fn holds the result of the entry.
(def ampk_open_step ((s (slice u8 mut)) (rc i64) (errno i64)) -> i64
  (if (< (len s) 23584) (return 0))
  (let ((then i64 (field-get Host then s 0)) (kind i64 (field-get Host fn s 0)) (saved i64 (field-get Host save s 0))
        (at i64 (slice-addr s)))
    ;; Repeat a read that a signal interrupted (EINTR).
    (if (and (= then 17) (= rc -1) (= errno 4)) (return 1))
    (field-put! Host fn s 0 0)
    (field-put! Host save s 0 (sar (shl rc 32) 32))
    (cond ((< then 16) (call-leaf begin s then kind)) ((= then 16) (call-leaf act s rc))
          (else (call-leaf settle s then rc saved)))
    (if (= (field-get Host then s 0) 255)
      (progn
        (field-put! Host fn s 0 (field-get Host save s 0))
        (return 0)))
    (if (!= (field-get Host fn s 0) 0) (return 1))
    (field-put! Host then s 0 16)
    (field-put! Host g s 0 (field-get Host save s 0))
    (if (= (field-get Host probing s 0) 0)
      (progn
        (field-put! Host a s 0 (+ at 320))
        (field-put! Host b s 0 2576)
        (field-put! Host c s 0 (field-get Host opts s 0))
        (field-put! Host d s 0 64)
        (field-put! Host e s 0 (field-get Request slab s 320))
        (field-put! Host f s 0 (field-get Request slab_len s 320))
        (field-put! Host fn s 0 (extern-addr open-next)))
      (progn
        (field-put! Host a s 0 (+ at 2896))
        (field-put! Host b s 0 20688)
        (field-put! Host c s 0 (+ at 11280))
        (field-put! Host d s 0 8192)
        (field-put! Host e s 0 (+ at 19472))
        (field-put! Host f s 0 4112)
        (field-put! Host fn s 0 (extern-addr open-probe))))
    (return 1)))

;; ampk_open_path for callers that also declare that one with a string. It is here because this module is hidden.
(def ampk_open_path_raw ((path i64) (opts i64) (out i64) (err i64)) -> i64
  (return (call-leaf ampk_open_run path opts out err 3 0)))
