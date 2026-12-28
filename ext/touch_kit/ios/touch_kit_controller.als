;;; Controller properties, defaults and the sole committed-effects drain.
;;;
;;; - The four hot reload methods are the host's, in its developer object. The host marks the controller while new code arrives, so that no
;;;   effect of that turn runs before notifyCodeEpochCommitted, which it sends first. So the Kit is the same in every build.

(const-cstr tk-caps-step "stepCapsProbeForCommittedEpoch:handlerId:")
(const-cstr tk-epoch-commit "notifyCodeEpochCommitted")
(const-cstr tk-haptic-selection "UISelectionFeedbackGenerator")
(const-cstr tk-haptic-impact "UIImpactFeedbackGenerator")
(const-cstr tk-selection-changed "selectionChanged")
(const-cstr tk-style-init "initWithStyle:")
(const-cstr tk-prepare "prepare")
(const-cstr tk-impact "impactOccurred")

;; The public controller exists before defaults and can be used by a subclass's dealloc.
(def- tk-default-instance ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self)))
    (return (if (ptr-null? s) 1 (field-get TkState instance s)))))
(def- tk-mask ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self)))
    (return (if (ptr-null? s) 0 (field-get TkState mask s)))))
;; Clearing a property that was never set makes no state. A dealloc that cleans up does this on an unused controller.
(def- tk-state-for ((self i64) (v i64)) -> (ptr TkState mut)
  (return (if (= v 0) (call-leaf tk-state self) (call-leaf tk-state-ensure self))))
(def- tk-set-allowed ((self i64) (cmd i64) (o i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-for self o)) (keep i64 0))
    (if (ptr-null? s) (return 0))
    (set! keep (c_retain self))
    (call-leaf tk-copy-property (ptr-field TkState allowed s) o)
    (c_release keep)
    (return 0)))
(def- tk-set-fail ((self i64) (cmd i64) (o i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-for self o)) (keep i64 0))
    (if (ptr-null? s) (return 0))
    (set! keep (c_retain self))
    (call-leaf tk-copy-property (ptr-field TkState fail s) o)
    (c_release keep)
    (return 0)))
(def- tk-get-notify ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self))) (return (if (ptr-null? s) 0 (field-get TkState notify s)))))
(def- tk-set-notify ((self i64) (cmd i64) (b i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-for self b)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf tk-store-block (ptr-field TkState notify s) b))))
(def- tk-get-flush ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self))) (return (if (ptr-null? s) 0 (field-get TkState flush s)))))
(def- tk-set-flush ((self i64) (cmd i64) (b i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-for self b)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf tk-store-block (ptr-field TkState flush s) b))))
(def- tk-get-provider ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self))) (return (if (ptr-null? s) 0 (field-get TkState provider s)))))
(def- tk-set-provider ((self i64) (cmd i64) (b i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-for self b)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf tk-store-block (ptr-field TkState provider s) b))))
(def- tk-caps-register ((self i64) (cmd i64) (node i64) (handler i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-ensure self)))
    (if (ptr-null? s) (return -7))
    (field-put! TkState caps_node s (call-leaf tk-u32 node))
    (field-put! TkState caps_handler s (call-leaf tk-u32 handler))
    (return 0)))
(def- tk-code-committed ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf send-2 self (c_sel tk-caps-step) (field-get TkState caps_node s) (field-get TkState caps_handler s)))))

;; Reinstall denies all services and resets timers; user block properties and custom handlers persist.
(def- tk-defaults ((self i64) (cmd i64)) -> i64
  (let* ((keep i64 (c_retain self)) (rc i64 (call-leaf tk-defaults-held self))) (c_release keep) (return rc)))
(def- tk-defaults-held ((self i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-ensure self)))
    (if (ptr-null? s) (progn (call-leaf tk-degraded-log) (return -7)))
    (field-put! TkState mask s 3)
    (field-put! TkState installed s 1)
    (c_store (ptr-field TkState allowed s) 0)
    (call-leaf tk-timer-reset s)
    (if (!= (call-leaf tk-register-kind self (c_string 0 tk-caps-kind 134217984) 0) 0) (call-leaf tk-degraded-log))
    (if (!= (call-leaf tk-register-kind self (c_string 0 tk-slider-kind 134217984) 1) 0)
      (progn (field-put! TkState mask s (bit-and (field-get TkState mask s) 2)) (call-leaf tk-degraded-log)))
    (if (!= (call-leaf tk-register-kind self (c_string 0 tk-picker-kind 134217984) 2) 0)
      (progn (field-put! TkState mask s (bit-and (field-get TkState mask s) 1)) (call-leaf tk-degraded-log)))
    (return 0)))
(def- tk-invalidate ((self i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-ensure self)))
    (if (ptr-null? s) (return -7))
    (field-put! TkState instance s (+ (field-get TkState instance s) 1))
    (field-put! TkState last_epoch s 0)
    (return (call-leaf tk-timer-reset s))))
;; The state goes with its controller, which needs no dealloc of its own. A timer source is cancelled here.
(def- tk-storage-dealloc ((o i64) (cmd i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-data (c_indexed o))))
    (if (not (ptr-null? s))
      (progn
        (call-leaf tk-timer-stop s)
        (c_free (field-get TkState timer_queue s))
        (c_destroy_weak (ptr-field TkState caps_view s))
        (call-leaf tk-drop-block (field-get TkState notify s))
        (call-leaf tk-drop-block (field-get TkState provider s))
        (call-leaf tk-drop-block (field-get TkState flush s))
        (call-leaf tk-drop-block (field-get TkState caps_emit s))
        (c_release (field-get TkState allowed s))
        (c_release (field-get TkState fail s))
        (c_release (field-get TkState custom s)))))
  (return (call-leaf send-super o (c_class tk-storage-name) (c_sel context-end-name) 0)))

;; Unknown haptic text has always selected light impact, including an empty payload.
(def- tk-haptic ((p i64) (n i64)) -> i64
  (if (= (call-leaf tk-eq p n (bytes "selection")) 1)
    (let ((g i64 (call-leaf tk-new (c_class tk-haptic-selection))))
      (call-leaf send g (c_sel tk-selection-changed)) (c_release g) (return 0)))
  (let* ((style i64 (cond ((= (call-leaf tk-eq p n (bytes "heavy")) 1) 2)
                         ((= (call-leaf tk-eq p n (bytes "medium")) 1) 1) (t 0)))
         (g i64 (call-leaf send-1 (call-leaf send (c_class tk-haptic-impact) (c_sel tk-alloc)) (c_sel tk-style-init) style)))
    (call-leaf send g (c_sel tk-prepare)) (call-leaf send g (c_sel tk-impact)) (c_release g)
    (return 0)))

;; AMEF records can begin at any byte, so read little-endian words without imposing alignment.
(def- tk-read-le16 ((p i64)) -> i64
  (return (bit-or (call-leaf tk-byte p 0) (shl (call-leaf tk-byte p 1) 8))))
(def- tk-read-le32 ((p i64)) -> i64
  (return (bit-or (call-leaf tk-read-le16 p) (shl (call-leaf tk-read-le16 (+ p 2)) 16))))
;; The instance is read once: what a batch started stays bound to the runtime that sent it.
(def- tk-effects ((self i64) (p i64) (n i64)) -> i64
  (let ((ce i64 (call-leaf tk-read-le32 (+ p 8))) (left i64 (call-leaf tk-read-le32 (+ p 12)))
        (pos i64 16) (inst i64 (call-leaf tk-instance self)))
    (while (and (> left 0) (<= (+ pos 8) n))
      (let* ((header i64 (+ p pos)) (id i64 (call-leaf tk-read-le32 header)) (kind i64 (call-leaf tk-byte header 4))
             (len0 i64 (call-leaf tk-read-le16 (+ header 6))) (payload i64 (+ header 8)))
        (set! pos (+ pos 8))
        (if (> len0 (- n pos)) (break))
        (cond ((= kind 1)
               (let ((s (ptr TkState mut) (call-leaf tk-state self)))
                 (if (and (not (ptr-null? s)) (!= (field-get TkState installed s) 0))
                   (if (!= (call-leaf tk-timer-add self s id ce inst payload len0) 0) (call-leaf tk-degraded-log)))))
              ((= kind 3) (call-leaf tk-haptic payload len0))
              ((= kind 6) (call-leaf tk-native-effect self inst id ce payload len0)))
        (set! pos (+ pos len0)) (set! left (- left 1)))))
  (return 0))

;; Read, copy and ack before running a single effect. The copy is ours and is wiped. The engine's own buffer isn't: it keeps the
;; bytes of a request, vault text included, until a later turn overwrites them.
(def- tk-effect-snapshot ((self i64) (h i64)) -> i64
  (alloca-fixed src (array i64 1)
    (alloca-fixed len0 (array u32 1)
      (if (!= (call-leaf tk-i32 (e_read_effects h src len0)) 0) (return 0))
      (let ((p i64 (ptr-load-i64 src 0)) (n i64 (ptr-load-u32 len0 0)))
        (if (or (= p 0) (<= n 16)) (return 0))
        (let ((copy i64 (c_calloc 1 n)))
          (if (= copy 0) (return -7))
          (c_memcpy copy p n)
          (if (= (call-leaf tk-i32 (e_ack_effects h)) 0) (call-leaf tk-effects self copy n))
          (return (call-leaf tk-wipe-free copy n)))))))
(def- tk-dispatch-method ((self i64) (cmd i64)) -> i64
  (let ((keep i64 (c_retain self)) (rc i64 0) (h i64 0))
    (call-leaf send self (c_sel tk-sync-sel))
    (call-leaf tk-attach-active self)
    (set! h (call-leaf tk-host self))
    (if (and (!= h 0) (= (c_marked self (c_sel tk-hold-key)) 0)) (set! rc (call-leaf tk-effect-snapshot self h)))
    (c_release keep)
    (return rc)))
