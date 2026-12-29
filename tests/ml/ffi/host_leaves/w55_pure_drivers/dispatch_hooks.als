;;; What ext/ml/rt_metal_dispatch.h calls outside itself, for dispatch_driver.aln: a Vulkan backend that records its job, and the
;;; daemon functions that the tested verbs never reach.

(static-buf job 256)
(static-i64 job_size 0)
(static-i64 jobs 0)
(static-i64 status 0)
(static-i64 message 0)
(static-i64 stray 0)

;; Forgets the last job. Later ones have size bytes, return st and leave the error message at text.
(def hook_reset ((size i64) (st i64) (text i64)) -> i64
  (static-set! job_size size)
  (static-set! status st)
  (static-set! message text)
  (static-set! jobs 0)
  (slice-memset! job 0 0 256)
  (return 0))
;; Jobs since then, and calls of the functions below at any time.
(def hook_jobs () -> i64 (return (static-get jobs)))
(def hook_stray () -> i64 (return (static-get stray)))
;; Byte i of the last job.
(def hook_job_byte ((i i64)) -> i64 (return (if (u< i 256) (at job i) 0)))

;; Records the job at p, a RtVulkanJob.
(def hook_run_job ((ctx i64) (p i64)) -> i64
  (let ((s (slice u8) (slice-from-addr p (static-get job_size))))
    (let ((i i64 0))
      (while (and (< i (len s)) (< i 256))
        (put! job i (at s i))
        (set! i (+ i 1))))
    (static-set! jobs (+ (static-get jobs) 1))
    (return (static-get status))))
(def hook_last_error ((ctx i64)) -> i64 (return (static-get message)))

;; Counts a call that no tested verb may make.
(def- stray_call () -> i64 (static-set! stray (+ (static-get stray) 1)) (return 0))
(def hook_vulkan_info ((ctx i64) (info i64)) -> i64 (return (call-leaf stray_call)))
(def send_err ((fd i64) (req i64) (op i64) (code i64) (msg i64)) -> i64 (return (call-leaf stray_call)))
(def send_ok ((fd i64) (req i64) (payload i64)) -> i64 (return (call-leaf stray_call)))
(def send_ok_u64 ((fd i64) (req i64) (val i64)) -> i64 (return (call-leaf stray_call)))
(def resolve_ref ((st i64) (tok i64) (batch i64) (regs i64) (op i64) (out i64) (code i64) (msg i64) (cap i64)) -> i64
  (return (call-leaf stray_call)))
(def hook_alloc_slot ((st i64) (dt i64) (n i64) (out i64) (msg i64) (cap i64)) -> i64 (return (- (call-leaf stray_call) 1)))
(def hook_free_slot ((st i64) (slot i64)) -> i64 (return (call-leaf stray_call)))
