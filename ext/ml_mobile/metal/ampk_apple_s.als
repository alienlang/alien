;;; Apple process counters from the stable prefixes of the XNU task_info records.
;;; The build appends the platform's libproc and iOS-on-Mac bindings.

(extern-data task-self "mach_task_self_")
(extern-c task-info ((task u32) (flavor i32) (info c-ptr) (count (ptr u32 mut))) -> i32 "task_info")

;; mach_task_self() reads the current task port; it does not acquire a new send right.
(def- self-port () -> u32
  (let ((port (slice u8) (slice-from-addr (extern-addr task-self) 4)))
    (return (load-u32 port 0))))

;; TASK_VM_INFO = 22. Its counts are 32-bit words, not bytes. Ask for rev3 (84 words),
;; which supplies the signed ledger peak at byte 168; rev1 (38 words) supplies current at 144.
(def ampk_apple_phys_footprint ((out_cur (ptr u64 mut)) (out_peak (ptr u64 mut)) (out_peak_valid (ptr i32 mut))) -> i32
  (local-buf info 336)
  (let ((count u32 84) (cur u64 0) (peak u64 0) (cur-ok i64 0) (peak-ok i64 0))
    (if (= (task-info (call-leaf self-port) 22 info (slot-addr count)) 0)
      (progn
        (if (>= count 38) (progn (set! cur (load-u64 info 144)) (set! cur-ok 1)))
        (if (>= count 84)
          (let ((p i64 (load-i64 info 168)))
            (if (>= p 0) (progn (set! peak p) (set! peak-ok 1)))))))
    (if (= (call-leaf rusage-v4 info) 0)
      (let ((lifetime u64 (load-u64 info 240)))
        (set! cur (load-u64 info 72))
        (set! cur-ok 1)
        (set! peak-ok 1)
        (if (u> lifetime peak) (set! peak lifetime))))
    (if (and (= peak-ok 1) (u> cur peak)) (set! peak cur))
    (if (not (ptr-null? out_cur)) (ptr-put-u64! out_cur 0 cur))
    (if (not (ptr-null? out_peak)) (ptr-put-u64! out_peak 0 peak))
    (if (not (ptr-null? out_peak_valid)) (ptr-put-i32! out_peak_valid 0 peak-ok))
    (return cur-ok)))

;; TASK_EVENTS_INFO = 2 (eight words). TASK_VM_INFO rev5 adds decompressions at byte 344.
;; A shorter VM reply can still supply events, just not a complete paging sample.
(def ampk_apple_paging_counters ((pageins (ptr u64 mut)) (faults (ptr u64 mut))
                                 (decomp (ptr u64 mut)) (comp_bytes (ptr u64 mut))) -> i32
  (local-buf events 32)
  (local-buf vm 348)
  (let ((ec u32 8) (vc u32 87) (pi i64 0) (fl i64 0) (dc i64 0) (cb u64 0) (ok i64 0))
    (if (and (= (task-info (call-leaf self-port) 2 events (slot-addr ec)) 0) (>= ec 2)
             (= (task-info (call-leaf self-port) 22 vm (slot-addr vc)) 0))
      (progn
        (set! pi (load-i32 events 4))
        (set! fl (load-i32 events 0))
        (if (>= vc 87)
          (progn (set! dc (load-i32 vm 344)) (set! cb (load-u64 vm 120)) (set! ok 1)))))
    (if (not (ptr-null? pageins)) (ptr-put-u64! pageins 0 pi))
    (if (not (ptr-null? faults)) (ptr-put-u64! faults 0 fl))
    (if (not (ptr-null? decomp)) (ptr-put-u64! decomp 0 dc))
    (if (not (ptr-null? comp_bytes)) (ptr-put-u64! comp_bytes 0 cb))
    (return ok)))
