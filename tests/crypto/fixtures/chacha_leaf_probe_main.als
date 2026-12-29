;;; Process side of the ChaCha20-Poly1305 leaf probe: start-up, CPU features, system calls and leaf calls.
;;; chacha_leaf_probe.aln decides what to do next and leaves its request in the workspace. It is a module of its own, as a
;;; verifier bound on calls that pass static storage rules out joining the two. build_chacha_probe.aln links both with
;;; the thunks.

;; Next request, given the workspace and its size and the addresses of the mapped ELF file, of the code and of the program's
;; arguments. Addresses are numbers here, and pointers there.
(extern-leaf probe_step ((ws i64) (size i64) (elf i64) (code i64) (a1 i64) (a2 i64)) -> i64)
;; Calls the runtime leaf fn(ctx). On AArch64 x28 is tc during the call, as in a compiled program.
(extern-leaf probe_call ((fn i64) (ctx i64) (tc i64)) -> i64)
;; EBX and ECX of CPUID as the halves of one word, and XCR0. Both are 0 on AArch64.
(extern-leaf probe_cpuid ((leaf i64) (subleaf i64)) -> i64)
(extern-leaf probe_xcr0 () -> i64)
;; Addresses of probe_ws and probe_tc as numbers, for system calls and leaves.
(extern-leaf probe_ws_at () -> i64)
(extern-leaf probe_tc_at () -> i64)

(static-buf probe_ws 131072 :align 64 :export)
(static-buf probe_tc 512 :align 64 :export)

(def- long_at ((addr i64)) -> i64
  (let ((word (slice u8) (slice-from-addr addr 8))) (return (load-u64 word 0))))
;; Argument i of the process, or 0. The stack starts with their number.
(def- argument ((sp i64) (i i64)) -> i64
  (return (if (> (call-leaf long_at sp) i) (call-leaf long_at (+ sp (+ 8 (* i 8)))) 0)))

;; Workspace words 1 to 4: ECX of CPUID leaf 1, EBX of leaf 7, the low half of XCR0 if the system enabled it, and 1 on
;; AArch64.
(def- cpu_info ((arm i64)) -> void
  (if (!= arm 0) (progn (put-u64! probe_ws 32 1) (return)))
  (let ((ecx i64 (bit-and (call-leaf probe_cpuid 1 0) 0xffffffff)))
    (put-u64! probe_ws 8 ecx)
    (put-u64! probe_ws 16 (shr (call-leaf probe_cpuid 7 0) 32))
    (if (!= (bit-and ecx 0x8000000) 0) (put-u64! probe_ws 24 (bit-and (call-leaf probe_xcr0) 0xffffffff)))))

;; Workspace word i, which is below 16.
(def- word ((i i64)) -> i64 (return (load-u64 probe_ws (* (bit-and i 15) 8))))

;; Program entry with the initial stack pointer and the ELF machine number. Serves requests until the probe has exited.
;; Request 1 is the system call in words 2 to 8, whose result is the address of the file or the code if word 9 is 1 or 2.
;; Request 2 calls the leaf in word 2 with the context in word 3. Results go to word 1.
(def probe_main ((sp i64) (machine i64)) -> void
  (let ((a1 i64 (call-leaf argument sp 1)) (a2 i64 (call-leaf argument sp 2)) (elf i64 0) (code i64 0) (op i64 0) (r i64 0))
    (put-u64! probe_ws 0 (call-leaf probe_ws_at))
    (call-leaf cpu_info (if (= machine 183) 1 0))
    (while (>= op 0)
      (set! op (call-leaf probe_step (call-leaf probe_ws_at) 131072 elf code a1 a2))
      (cond
        ((= op 1)
         (set! r (linux-syscall (call-leaf word 2) (call-leaf word 3) (call-leaf word 4) (call-leaf word 5) (call-leaf word 6)
                                (call-leaf word 7) (call-leaf word 8)))
         (put-u64! probe_ws 8 r)
         (if (not (and (< r 0) (> r -4096)))
           (cond ((= (call-leaf word 9) 1) (set! elf r))
                 ((!= (call-leaf word 9) 0) (set! code r)))))
        ((= op 2)
         (put-u64! probe_ws 8 (call-leaf probe_call (call-leaf word 2) (call-leaf word 3) (call-leaf probe_tc_at))))
        (t (return))))))
