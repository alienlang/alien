;;; Signal context of the Test #11 per-PC probe for the freestanding AArch64 hosts: a SIGALRM handler that records which
;;; instructions of up to four fast ranges were interrupted, how deep the stack was, and any store below the stack pointer.
;;; qemu-aarch64 -one-insn-per-tb delivers a pending signal at any instruction boundary. An Alien function may not run in a
;;; signal handler, so these leaves use only static words. cs_a64.S with -DA64_HOST_RT enters cabi_sig_hit from the kernel's signal
;;; frame; a64_sig_util.aln installs the handler, reads the results and drives the hosts' loops.

(static-buf range-lo 32)
(static-buf range-hi 32)
(static-buf depth 32)
(static-buf hit 1024)           ; one byte per instruction, 256 per range
(static-i64 ranges 0)
(static-i64 signals 0)
(static-i64 below-hits 0)
(static-i64 below-pc 0)
(static-i64 decode 0)
(static-i64 stk-lo 0)
(static-i64 stk-hi 0)

;; Sign extension of the low `bits` bits of v.
(def- sext ((v i64) (bits i64)) -> i64
  (return (sar (shl v (- 64 bits)) (- 64 bits))))

;; Bits lo.. of w, `n` of them.
(def- bits ((w i64) (lo i64) (n i64)) -> i64
  (return (bit-and (shr w lo) (- (shl 1 n) 1))))

;; Register r of the interrupted context, where 31 is sp. As an index register, 31 reads as zero.
(def- index-reg ((regs (ptr u64)) (r i64)) -> i64
  (return (if (= r 31) 0 (ptr-load-u64 regs r))))

;; 1 when [ea, ..) starts on the stack but below the sp that the instruction leaves behind.
(def- below ((ea i64) (sp i64) (lo i64) (hi i64)) -> i64
  (return (if (and (u>= ea lo) (u< ea hi) (u< ea sp)) 1 0)))

;; STP and STNP. A pre-decrement push that misaligns sp also counts.
(def- store-pair ((w i64) (base i64) (sp i64) (lo i64) (hi i64)) -> i64
  (let ((opc i64 (shr w 30)) (mode i64 (call-leaf bits w 23 2)) (on-sp i64 (call-leaf bits w 5 5)))
    (let ((off i64 (shl (call-leaf sext (shr w 15) 7) (if (= (call-leaf bits w 26 1) 1) (+ 2 opc) (+ 2 (shr opc 1))))))
      (let ((nsp i64 (if (and (= on-sp 31) (= (bit-and mode 1) 1)) (+ sp off) sp)))
        (if (and (= on-sp 31) (= mode 3) (= (call-leaf bits w 21 1) 1) (!= (bit-and nsp 15) 0)) (return 1))
        (return (call-leaf below (if (= mode 1) base (+ base off)) nsp lo hi))))))

;; 1 for the forms of the load/store register group that store: STR and STUR of a general or FP register, and every LSE
;; atomic except LDAPR (o3 = 1, opc = 100).
(def- stores ((w i64)) -> i64
  (let ((sz i64 (shr w 30)) (v i64 (call-leaf bits w 26 1)) (opc i64 (call-leaf bits w 22 2)))
    (if (and (= v 0) (= (call-leaf bits w 24 1) 0) (= (call-leaf bits w 21 1) 1) (= (call-leaf bits w 10 2) 0))
      (return (if (= (call-leaf bits w 12 4) 12) 0 1)))
    (return (if (or (= opc 0) (and (= v 1) (= opc 2) (= sz 0))) 1 0))))

;; Offset of a register-offset access: the index register, extended by option and shifted by the access size.
(def- reg-offset ((w i64) (regs (ptr u64)) (scale i64)) -> i64
  (let ((x i64 (call-leaf index-reg regs (call-leaf bits w 16 5))) (opt i64 (call-leaf bits w 13 3)))
    (if (= opt 2) (set! x (bit-and x 0xffffffff)))
    (if (= opt 6) (set! x (call-leaf sext x 32)))
    (return (shl x (if (= (call-leaf bits w 12 1) 1) scale 0)))))

;; Load/store register: unsigned imm12, simm9 (unscaled, pre or post index), register offset, and LSE atomics (offset 0).
(def- store-reg ((w i64) (regs (ptr u64)) (base i64) (sp i64) (lo i64) (hi i64)) -> i64
  (if (= (call-leaf stores w) 0) (return 0))
  (let ((scale i64 (if (and (= (call-leaf bits w 26 1) 1) (= (call-leaf bits w 22 2) 2)) 4 (shr w 30)))
        (m i64 (call-leaf bits w 10 2)) (off i64 (call-leaf sext (shr w 12) 9)) (on-sp i64 (call-leaf bits w 5 5)))
    (if (= (call-leaf bits w 24 1) 1)
      (return (call-leaf below (+ base (shl (call-leaf bits w 10 12) scale)) sp lo hi)))
    (if (= (call-leaf bits w 21 1) 1)
      (return (call-leaf below (+ base (if (= m 2) (call-leaf reg-offset w regs scale) 0)) sp lo hi)))
    (let ((nsp i64 (if (and (= on-sp 31) (= (bit-and m 1) 1)) (+ sp off) sp)))
      (if (and (= on-sp 31) (= m 3) (< off 0) (!= (bit-and nsp 15) 0)) (return 1))
      (return (call-leaf below (if (= m 1) base (+ base off)) nsp lo hi)))))

;; 1 when the AArch64 instruction w stores to [lo, hi) strictly below the effective (post-writeback) sp, or misaligns sp on
;; a pre-decrement push. regs holds x0..x30. The exclusive, release and CAS family stores at the base address: its forms with
;; L = 0 are STXR, STLXR, STLR, STXP and STLXP; L = 1 stores only for CAS (bit 21 with bit 23, or with bit 31 clear for the
;; CASP pairs), while LDXR, LDAXR, LDAR, LDXP and LDAXP are loads.
(def cabi_sig_store_below_sp ((w i64) (regs (ptr u64)) (sp i64) (lo i64) (hi i64)) -> i64
  (let ((rn i64 (call-leaf bits w 5 5)))
    (let ((base i64 (if (= rn 31) sp (ptr-load-u64 regs rn))) (l i64 (call-leaf bits w 22 1)))
      (cond
        ((and (= (bit-and w 0x3a000000) 0x28000000) (= l 0)) (return (call-leaf store-pair w base sp lo hi)))
        ((= (bit-and w 0x3a000000) 0x38000000) (return (call-leaf store-reg w regs base sp lo hi)))
        ((= (bit-and w 0x3f000000) 0x08000000)
         (if (and (= l 1) (or (= (call-leaf bits w 21 1) 0) (and (= (call-leaf bits w 23 1) 0) (= (call-leaf bits w 31 1) 1))))
           (return 0))
         (return (call-leaf below base sp lo hi))))
      (return 0))))

;; SIGALRM handler body: sp0 is the probe's saved entry sp or 0, w the interrupted instruction, regs the kernel's x0..x30,
;; sp and pc.
(def cabi_sig_hit ((sp0 i64) (w i64) (regs (ptr u64))) -> i64
  (let ((k i64 0) (sp i64 (ptr-load-u64 regs 31)) (pc i64 (ptr-load-u64 regs 32)))
    (static-set! signals (+ (static-get signals) 1))
    (while (and (< k 4) (< k (static-get ranges)))
      (if (and (u>= pc (load-u64 range-lo (shl k 3))) (u< pc (load-u64 range-hi (shl k 3))))
        (progn
          (put! hit (+ (shl k 8) (bit-and (shr (- pc (load-u64 range-lo (shl k 3))) 2) 255)) 1)
          (if (and (!= sp0 0) (u>= sp0 sp) (u> (- sp0 sp) (load-u64 depth (shl k 3)))) (put-u64! depth (shl k 3) (- sp0 sp)))
          (if (= (static-get decode) 1)
            (if (= (call-leaf cabi_sig_store_below_sp w regs sp (static-get stk-lo) (static-get stk-hi)) 1)
              (progn (static-set! below-hits (+ (static-get below-hits) 1))
                     (if (= (static-get below-pc) 0) (static-set! below-pc pc)))))))
      (set! k (+ k 1)))
    (return 0)))

;; Register the fast range [lo, hi) of at most 256 instructions: its index, or -1.
(def cabi_sig_add ((lo i64) (hi i64)) -> i64
  (let ((k i64 (static-get ranges)))
    (if (or (< k 0) (>= k 4) (u<= hi lo) (u> (- hi lo) 1024)) (return -1))
    (put-u64! range-lo (shl k 3) lo)
    (put-u64! range-hi (shl k 3) hi)
    (static-set! ranges (+ k 1))
    (return k)))

;; Turn the below-sp decoder on or off for stores to the stack [lo, hi).
(def cabi_sig_decode ((on i64) (lo i64) (hi i64)) -> i64
  (static-set! stk-lo lo)
  (static-set! stk-hi hi)
  (static-set! decode on)
  (return 0))

;; 1 once instruction i of range k was interrupted.
(def cabi_sig_seen ((k i64) (i i64)) -> i64
  (return (at hit (+ (shl k 8) i))))
(def cabi_sig_depth ((k i64)) -> i64 (return (load-u64 depth (shl k 3))))
(def cabi_sig_count () -> i64 (return (static-get signals)))
(def cabi_sig_below_hits () -> i64 (return (static-get below-hits)))
(def cabi_sig_below_pc () -> i64 (return (static-get below-pc)))

;; rt_sigaction(SIGALRM, act) and setitimer(ITIMER_REAL, itv).
(def cabi_sig_action ((act c-ptr)) -> i64 (return (linux-syscall 134 14 act 0 8)))
(def cabi_sig_timer ((itv c-ptr)) -> i64 (return (linux-syscall 103 0 itv 0)))
