;;; Scripted steps for bench/alien_os/uk_web/uk_vmm_entry.aln, in place of uk_vmm_main.aln: main (role 18) asks for the
;;; CPUID words, the signal handlers and a thread (role 5), whose step fails; then main names a step that does not exist.
;;; Every step checks what it is given and ends the process with its own code on a difference.
(static-i64 signals 0 :atomic)
(static-i64 finished 0 :atomic)
(const-bytes VERDICT "UK-ENTRY PASS
")

(def- fail ((code i64)) -> i64 (return (linux-syscall 231 code)))

;; Window word `which` of role id, different for all of them. A window's address is never dereferenced.
(def vmm_x_win ((id i64) (which i64)) -> i64 (return (+ (* id 1000) which)))

(def uk_vmm_cpuid () -> i64 (return 0x8000200100000100))

(def vmm_x_on_signal ((sig i64)) -> i64
  (static-atomic-xadd! signals (shl 1 (bit-and sig 63)))
  (return 0))

;; Typed pointer to an address in the arenas.
(def- as_ptr ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; Checks the arena sizes, that io1..io3 follow io0 at io0_addr, and the two windows of role id.
(def- given ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut)) (io0_addr i64)
             (mem_len i64) (run_len i64) (id i64)) -> i64
  (if (or (!= (len io0) 454656) (!= (len io1) 450560) (!= (len io2) 16384) (!= (len io3) 4096)) (call-leaf fail 11))
  (put! io0 0 1) (put! io1 0 2) (put! io2 0 3) (put! io3 4095 4)
  (let-mv ((p (ptr u8)) (_z i64)) (call-leaf as_ptr io0_addr)
    (if (or (!= (ptr-load-u8 p 0) 1) (!= (ptr-load-u8 p 454656) 2) (!= (ptr-load-u8 p 905216) 3)
            (!= (ptr-load-u8 p 925695) 4))
      (call-leaf fail 12)))
  (if (or (!= mem_len (+ (* id 1000) 1)) (!= run_len (+ (* id 1000) 3))) (call-leaf fail 13))
  (return 0))

;; Step 1: main asks for the CPUID words and goes on with step 3, role 5 with step 20.
(def vmm_x_enter ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                  (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (!= r 0) (call-leaf fail 20))
  (if (= id 5) (return 20))
  (if (!= id 18) (call-leaf fail 21))
  (call-leaf given io0 io1 io2 io3 io0_addr (len mem) (len run) id)
  (return (bit-or (shl 1 8) 3)))

;; Step 2: the end of both roles, with the error that each one met.
(def vmm_x_exit ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                 (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (= id 5)
    (progn
      (if (!= r -281474976710733) (call-leaf fail 22))
      (static-atomic-store! finished 1)
      (return 0)))
  (if (or (!= id 18) (!= r -22)) (call-leaf fail 23))
  (slice-memcpy! io0 0 VERDICT 0 (len VERDICT))
  (if (!= (linux-syscall 1 1 io0_addr (len VERDICT)) (len VERDICT)) (call-leaf fail 24))
  (return 0))

;; Step 3: the CPUID words arrive unchanged, sign bit included. Asks for the signal handlers.
(def vmm_x_boot ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                 (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (!= r 0x8000200100000100) (call-leaf fail 30))
  (return (bit-or (shl 2 8) 4)))

;; Step 4: SIGINT, SIGUSR1 and SIGTERM reach the handler with their numbers. Asks for a thread of role 5.
(def vmm_x_spawn ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                  (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (!= r 0) (call-leaf fail 40))
  (let ((pid i64 (linux-syscall 39)) (tid i64 (linux-syscall 186)))
    (if (or (!= (linux-syscall 234 pid tid 2) 0) (!= (linux-syscall 234 pid tid 10) 0)
            (!= (linux-syscall 234 pid tid 15) 0))
      (call-leaf fail 41)))
  (if (!= (static-atomic-load signals) 0x8404) (call-leaf fail 42))
  (return (bit-or (shl 8 8) 5)))

;; Step 5: main waits for the end of role 5.
(def vmm_x_memory ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                   (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (!= r 0) (call-leaf fail 50))
  (while (= (static-atomic-load finished) 0)
    (let ((_y i64 (linux-syscall 24))) (set! _y 0)))
  (return 6))

;; Step 6: names the missing step 21.
(def vmm_x_meet () -> i64 (return 21))

;; Step 20: runs in the thread, with the windows of role 5, and fails with an error below -2^48.
(def vmm_x_prepare ((io0 (slice u8 mut)) (io1 (slice u8 mut)) (io2 (slice u8 mut)) (io3 (slice u8 mut))
                    (io0_addr i64) (mem (slice u8 mut)) (run (slice u8 mut)) (id i64) (r i64)) -> i64
  (if (or (!= id 5) (!= r 0) (= (linux-syscall 39) (linux-syscall 186))) (call-leaf fail 60))
  (call-leaf given io0 io1 io2 io3 io0_addr (len mem) (len run) id)
  (return -281474976710733))

;; Steps that nobody asks for.
(def vmm_x_ready () -> i64 (return (call-leaf fail 90)))
(def vmm_x_kick () -> i64 (return (call-leaf fail 90)))
(def vmm_x_finish () -> i64 (return (call-leaf fail 90)))
(def vmm_x_vcreate () -> i64 (return (call-leaf fail 90)))
(def vmm_x_vsetup () -> i64 (return (call-leaf fail 90)))
(def vmm_x_vrun () -> i64 (return (call-leaf fail 90)))
(def vmm_x_vhost () -> i64 (return (call-leaf fail 90)))
(def vmm_x_tap_open () -> i64 (return (call-leaf fail 90)))
(def vmm_x_tap_finish () -> i64 (return (call-leaf fail 90)))
(def vmm_x_image_open () -> i64 (return (call-leaf fail 90)))
(def vmm_x_image_load () -> i64 (return (call-leaf fail 90)))
(def vmm_x_image_whole () -> i64 (return (call-leaf fail 90)))
(def vmm_x_vwait () -> i64 (return (call-leaf fail 90)))
