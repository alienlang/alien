;;; Stable min-heap and one cancellable main-queue timer per installed controller.

(extern-c tk_clock () -> f64 "CACurrentMediaTime")
(extern-c tk_source ((type i64) (handle i64) (mask i64) (q i64)) -> i64 "dispatch_source_create")
(extern-c tk_source_timer ((s i64) (start i64) (interval i64) (leeway i64)) -> void "dispatch_source_set_timer")
(extern-c tk_source_cancel ((s i64)) -> void "dispatch_source_cancel")
(extern-c tk_resume ((s i64)) -> void "dispatch_resume")
(extern-c tk_set_ctx ((s i64) (c i64)) -> void "dispatch_set_context")
(extern-c tk_event_fn ((s i64) (f (c-fn ((c i64)) -> i64))) -> void "dispatch_source_set_event_handler_f")
(extern-c tk_cancel_fn ((s i64) (f (c-fn ((c i64)) -> i64))) -> void "dispatch_source_set_cancel_handler_f")

(struct-layout TkTimer (due f64) (seq i64) (id i64) (epoch i64) (inst i64))
(def- tk-timer-buffer ((p c-ptr)) -> (ptr TkTimer mut) (return (ptr-cast p (ptr TkTimer mut))))
(def- tk-timer-due ((q (ptr TkTimer)) (i i64)) -> f64 (return (ptr-load-f64 (ptr-field TkTimer due q i) 0)))

;; One line in the log for work that was dropped without memory.
(const-cstr tk-degraded "AlienTouch Kit could not allocate a native view or timer")
(def- tk-degraded-log () -> i64 (return (call-leaf log-line (c_string 0 tk-degraded 134217984))))

;; Heap indices are derived from a count that is checked before writes; equal due times use insertion order.
(def- tk-timer-less ((q (ptr TkTimer)) (i i64) (j i64)) -> i64
  (let ((a f64 (call-leaf tk-timer-due q i)) (b f64 (call-leaf tk-timer-due q j)))
    (return (if (or (= (f64-lt a b) 1) (and (= (f64-eq a b) 1) (u< (field-get TkTimer seq q i) (field-get TkTimer seq q j)))) 1 0))))
(def- tk-timer-swap ((q i64) (i i64) (j i64)) -> i64
  (let ((p (ptr i64 mut) (call-leaf to-words q)) (a i64 (* i 5)) (b i64 (* j 5)) (k i64 0))
    (while (< k 5)
      (let ((x i64 (ptr-load-i64 p (+ a k))))
        (ptr-put-i64! p (+ a k) (ptr-load-i64 p (+ b k)))
        (ptr-put-i64! p (+ b k) x))
      (set! k (+ k 1))))
  (return 0))
(def- tk-timer-push ((s (ptr TkState mut)) (id i64) (epoch i64) (inst i64) (due f64)) -> i64
  (let ((n i64 (field-get TkState timer_len s)) (cap i64 (field-get TkState timer_cap s)) (p i64 (field-get TkState timer_queue s)))
    (if (= n cap)
      (progn
        (set! cap (if (= cap 0) 8 (* cap 2)))
        (set! p (c_realloc p (* cap (sizeof TkTimer))))
        (if (= p 0) (return -7))
        (field-put! TkState timer_queue s p)
        (field-put! TkState timer_cap s cap)))
    (let ((q (ptr TkTimer mut) (call-leaf tk-timer-buffer p)) (seq i64 (+ (field-get TkState timer_seq s) 1)) (i i64 n))
      (ptr-put-f64! (ptr-field TkTimer due q n) 0 due)
      (field-put! TkTimer seq q n seq) (field-put! TkTimer id q n id) (field-put! TkTimer epoch q n epoch) (field-put! TkTimer inst q n inst)
      (field-put! TkState timer_seq s seq) (field-put! TkState timer_len s (+ n 1))
      (while (> i 0)
        (let ((parent i64 (shr (- i 1) 1)))
          (if (= (call-leaf tk-timer-less q i parent) 0) (break))
          (call-leaf tk-timer-swap p i parent)
          (set! i parent)))))
  (return 0))
;; Takes the head out. An empty queue stays as it is.
(def- tk-timer-pop ((s (ptr TkState mut))) -> i64
  (if (<= (field-get TkState timer_len s) 0) (return 0))
  (let ((n i64 (- (field-get TkState timer_len s) 1)) (p i64 (field-get TkState timer_queue s)) (i i64 0))
    (field-put! TkState timer_len s n)
    (call-leaf tk-timer-swap p 0 n)
    (let ((q (ptr TkTimer) (call-leaf tk-timer-buffer p)))
      (while (< (+ (* i 2) 1) n)
        (let ((left i64 (+ (* i 2) 1)) (right i64 (+ (* i 2) 2)) (next i64 0))
          (set! next (if (and (< right n) (= (call-leaf tk-timer-less q right left) 1)) right left))
          (if (= (call-leaf tk-timer-less q next i) 0) (break))
          (call-leaf tk-timer-swap p i next)
          (set! i next)))))
  (return 0))

;; Cancel handler owns the weak context until even an in-flight source has retired.
(def- tk-drop-context ((ctx i64)) -> i64 (c_release ctx) (return 0))
(def- tk-timer-stop ((s (ptr TkState mut))) -> i64
  (let ((ticket i64 (field-get TkState timer_ticket s)))
    (if (!= ticket 0)
      (progn (field-put! TkState timer_ticket s 0) (tk_source_cancel ticket) (c_release ticket))))
  (return 0))
;; A source with context ctx, which it takes over, for a caller that has asked the controller everything.
(def- tk-timer-start ((ctx i64)) -> i64
  (let* ((h (ptr Host) (call-leaf tk-host-table))
        (ticket i64 (if (= ctx 0) 0 (tk_source (field-get TkRuntime source_timer (call-leaf tk-runtime-table)) 0 0 (field-get Host main_queue h)))))
    (if (= ticket 0) (progn (c_release ctx) (return 0)))
    (call-leaf context-put ctx 0 ticket)
    (tk_set_ctx ticket ctx)
    (tk_event_fn ticket (field-get TkWork timer_fire (call-leaf tk-work)))
    (tk_cancel_fn ticket (field-get TkWork drop (call-leaf tk-work)))
    (return ticket)))
(def- tk-timer-reset ((s (ptr TkState mut))) -> i64
  (call-leaf tk-timer-stop s)
  (field-put! TkState timer_len s 0)
  (return 0))
;; Drops the timers of an earlier runtime instance and arms a source for the first one left, unless the armed one is no later.
;; activeInstanceId is a message, because an app may override it, and so is the question whether a weak reference is allowed. An override
;; can add timers or drop them all, so nothing that was read before a message is used after it. Without memory, all timers go, since none
;; could fire.
(def- tk-timer-reschedule ((self i64) (s (ptr TkState mut))) -> i64
  (let ((inst i64 (call-leaf tk-instance self)))
    (while (and (> (field-get TkState timer_len s) 0)
                (!= (field-get TkTimer inst (call-leaf tk-timer-buffer (field-get TkState timer_queue s))) inst)) (call-leaf tk-timer-pop s))
    (if (= (field-get TkState timer_len s) 0) (return (call-leaf tk-timer-stop s)))
    (let ((due f64 (call-leaf tk-timer-due (call-leaf tk-timer-buffer (field-get TkState timer_queue s)) 0)))
      (if (and (!= (field-get TkState timer_ticket s) 0) (= (f64-ge due (ptr-load-f64 (ptr-field TkState head_due s) 0)) 1)) (return 0)))
    (let ((ctx i64 (call-leaf tk-context-new self)))
      (call-leaf tk-timer-stop s)
      (if (= (field-get TkState timer_len s) 0) (progn (c_release ctx) (return 0)))
      (let* ((due f64 (call-leaf tk-timer-due (call-leaf tk-timer-buffer (field-get TkState timer_queue s)) 0))
             (ticket i64 (call-leaf tk-timer-start ctx)) (wait f64 (f64- due (tk_clock))))
        (if (= ticket 0) (progn (call-leaf tk-timer-reset s) (return -7)))
        (field-put! TkState timer_ticket s ticket)
        (ptr-put-f64! (ptr-field TkState head_due s) 0 due)
        (tk_source_timer ticket (c_time 0 (if (= (f64-gt wait 0.0) 1) (f64->i64 (f64* wait 1000000000.0)) 0)) -1 0)
        (tk_resume ticket)
        (return 0)))))
(def- tk-timer-add ((self i64) (s (ptr TkState mut)) (id i64) (epoch i64) (inst i64) (p i64) (n i64)) -> i64
  (let ((ms i64 (call-leaf tk-timer-ms p n)))
    (if (!= (call-leaf tk-timer-push s id epoch inst (f64+ (tk_clock) (f64/ (i64->f64 ms) 1000.0))) 0) (return -7)))
  (return (call-leaf tk-timer-reschedule self s)))

;; The existing AMEV ABI stores an eight-word timer record after its 20-byte header.
(def- tk-timer-send ((self i64) (host i64) (id i64) (epoch i64)) -> i64
  (local-buf ev 64)
  (put-u32! ev 0 1447382337) (put-u16! ev 4 1)
  (put-u32! ev 8 (call-leaf tk-view-epoch host))
  (put-u32! ev 12 (call-leaf tk-u32 (e_frame_seq host)))
  (put-u32! ev 16 1) (put! ev 20 8) (put-u32! ev 44 id) (put-u32! ev 52 epoch)
  (e_step_raw host ev 64)
  (return (call-leaf send self (c_sel tk-dispatch))))
;; Every timer due by now, in order, without those of an earlier instance. An override of alienHost or activeInstanceId, and each event,
;; may add timers or drop them all, so the queue is read behind both messages, and again after an event.
(def- tk-timer-drain ((self i64) (s (ptr TkState mut)) (now f64)) -> i64
  (while (> (field-get TkState timer_len s) 0)
    (let ((h i64 (call-leaf tk-host self)) (inst i64 (call-leaf tk-instance self)))
      (if (= (field-get TkState timer_len s) 0) (break))
      (let* ((q (ptr TkTimer) (call-leaf tk-timer-buffer (field-get TkState timer_queue s))) (id i64 (field-get TkTimer id q))
             (ep i64 (field-get TkTimer epoch q)) (live i64 (if (= (field-get TkTimer inst q) inst) 1 0)))
        (if (and (= live 1) (= (f64-gt (call-leaf tk-timer-due q 0) now) 1)) (break))
        (call-leaf tk-timer-pop s)
        (if (and (= live 1) (!= h 0) (= ep (call-leaf tk-epoch h))) (call-leaf tk-timer-send self h id ep)))))
  (return 0))
(def- tk-timer-fire ((ctx i64)) -> i64
  (let* ((self i64 (call-leaf context-hold ctx)) (s (ptr TkState mut) (call-leaf tk-state self)))
    (if (and (not (ptr-null? s)) (= (call-leaf context-word ctx 0) (field-get TkState timer_ticket s)))
      (let ((now f64 (tk_clock)) (due f64 (ptr-load-f64 (ptr-field TkState head_due s) 0)))
        (call-leaf tk-timer-stop s)
        (call-leaf tk-timer-drain self s (if (= (f64-gt due now) 1) due now))
        (if (!= (call-leaf tk-timer-reschedule self s) 0) (call-leaf tk-degraded-log))))
    (c_release self)
    (return 0)))
