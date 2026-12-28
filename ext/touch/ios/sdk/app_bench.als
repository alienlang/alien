;;; Native scroll measurement and simulator report. No hosted code is needed to time or report a turn.

(const-cstr bounds-sel "bounds")
(const-cstr to-window "convertRect:toView:")
(const-cstr alpha-sel "alpha")
(const-cstr clips-sel "clipsToBounds")
(const-cstr hidden-sel "isHidden")
(const-cstr parent-sel "superview")
(const-cstr size-sel "contentSize")
(const-cstr offset-sel "setContentOffset:animated:")
(const-cstr no-turns "AlienTouch smoke: no committed scroll turns in the first window")
(const-cstr report-file "Documents/sim-smoke.json")
(const-cstr report-path "stringByAppendingPathComponent:")
(const-cstr report-write "writeToFile:atomically:encoding:error:")
(const-cstr description "description")
(const-cstr report-error "AlienTouch smoke report: %@")
(const-cstr report-format "{\"bench\":\"synchronous-uikit-host-turn-microbench\",\"warmup\":%lld,\"runs\":%lld,\"turns_per_run\":%lld,\"first_window_ready\":true,\"accepted_scroll_turns\":%lld,\"p50_batch_ms\":%lld.%06lld,\"p95_batch_ms\":%lld.%06lld,\"p99_batch_ms\":%lld.%06lld}")

;; Sizes of the measurement: warmup turns, timed batches, and turns in each batch.
(def- warmup () -> i64 (return 32))
(def- runs () -> i64 (return 30))
(def- turns-per-run () -> i64 (return 100))

;; Return the four bounds coordinates converted to the window, in the host geometry scratch.
(def- window-rect ((h (ptr Host mut)) (v i64) (window i64)) -> i64
  (let ((b i64 (call-leaf app-getter h v (c_sel bounds-sel))) (inv i64 (call-leaf app-getter h v (c_sel to-window))))
    (if (or (= b 0) (= inv 0)) (return 0))
    (let ((r (ptr f64 mut) (call-leaf fetch h b v)) (i i64 0))
      (while (< i 4)
        (field-at-put! Host call_args h i (f64->bits (ptr-load-f64 r i)))
        (set! i (+ i 1))))
    (field-at-put! Host call_args h 4 window)
    (call-leaf set-arg h inv 0 (call-leaf args-at h 0))
    (call-leaf set-arg h inv 1 (call-leaf args-at h 4))
    (call-leaf fetch h inv v)
    (return 1)))

;; Copy the four doubles returned by the invocation to a result or clip rect.
(def- rect-copy ((h (ptr Host)) (mem i64)) -> i64
  (let ((r (ptr f64) (ptr-field Host six h)) (to (ptr f64 mut) (call-leaf app-doubles mem)))
    (ptr-put-f64! to 0 (ptr-load-f64 r 0)) (ptr-put-f64! to 1 (ptr-load-f64 r 1))
    (ptr-put-f64! to 2 (ptr-load-f64 r 2)) (ptr-put-f64! to 3 (ptr-load-f64 r 3)))
  (return 0))

;; Interpret the one owned buffer as doubles. Rect and alpha at 0..4, ancestor rect at 5..8.
(def- app-doubles ((p c-ptr)) -> (ptr f64 mut)
  (return (ptr-cast p (ptr f64 mut))))

;; Fold ancestor clip rectangles, hidden flags and alpha up to and including the window.
(def- visible-walk ((h (ptr Host mut)) (v i64) (window i64) (mem i64)) -> i64
  (let ((st (ptr f64 mut) (call-leaf app-doubles mem)) (anc i64 (+ mem 40)))
    (if (= (call-leaf window-rect h v window) 0) (return 0))
    (call-leaf rect-copy h mem)
    (ptr-put-f64! st 4 1.0)
    (while (!= v 0)
      (let ((clip i64 (if (or (!= (call-leaf yes (call-leaf send v (c_sel clips-sel))) 0) (= v window)) 1 0))
            (inv i64 (call-leaf app-getter h v (c_sel alpha-sel))))
        (if (= inv 0) (return 0))
        (if (= clip 1)
          (progn
            (if (= (call-leaf window-rect h v window) 0) (return 0))
            (call-leaf rect-copy h anc)))
        (let* ((r (ptr f64 mut) (call-leaf fetch h inv v))
               (flags i64 (+ (call-leaf yes (call-leaf send v (c_sel hidden-sel))) (+ (if (= clip 1) 2 0) (if (= v window) 4 0))))
               (step i64 (app-visible-step mem anc (ptr-load-f64 r 0) flags)))
          (if (!= step 0) (return (if (> step 0) 1 0)))))
      (set! v (call-leaf send v (c_sel parent-sel))))
    (return 0)))

;; Allocation failure is not evidence of a visible view.
(def- visible-in ((h (ptr Host mut)) (v i64) (window i64)) -> i64
  (if (or (= v 0) (= window 0)) (return 0))
  (let ((mem i64 (c_calloc 1 72)))
    (if (= mem 0) (return 0))
    (let ((ok i64 (call-leaf visible-walk h v window mem)))
      (c_free mem)
      (return ok))))

;; Look up the scroll view's invocations once per measurement, and again if the probe replaces it.
(def- scroller ((h (ptr Host mut)) (v i64)) -> i64
  (let ((sz i64 (call-leaf app-getter h v (c_sel size-sel))) (b i64 (call-leaf app-getter h v (c_sel bounds-sel))))
    (field-put! Host get_content_size h sz)
    (field-put! Host get_bounds h b)
    (return (if (or (= sz 0) (= b 0)) 0 1))))

;; Read both sizes on every turn: a list can rebase after setting the offset.
(def- overflow ((h (ptr Host mut)) (v i64)) -> f64
  (let* ((s (ptr f64 mut) (call-leaf fetch h (field-get Host get_content_size h) v)) (height f64 (ptr-load-f64 s 1))
         (b (ptr f64 mut) (call-leaf fetch h (field-get Host get_bounds h) v)))
    (return (f64- height (ptr-load-f64 b 3)))))

;; Set the offset synchronously at i/n of the available scroll range.
(def- scroll-turn ((h (ptr Host mut)) (v i64) (i i64) (n i64)) -> i64
  (if (or (= v 0) (<= n 0)) (return 0))
  (let ((extra f64 (call-leaf overflow h v)))
    (return (call-leaf send-f2 v (c_sel offset-sel) 0.0
              (f64/ (f64* (if (= (f64-gt extra 0.0) 1) extra 0.0) (i64->f64 i)) (i64->f64 n))))))

;; A batch always starts at the beginning, even if the previous batch reached the end.
(def- scroll-turns ((h (ptr Host mut)) (v i64) (n i64)) -> i64
  (let ((i i64 0) (width i64 (call-leaf turns-per-run)))
    (while (< i n)
      (call-leaf scroll-turn h v (+ (mod i width) 1) width)
      (set! i (+ i 1))))
  (return n))

;; Measure and sort the timed batches only when their view is still attached to the same window and epoch.
(def- measure-into ((h (ptr Host mut)) (window i64) (host i64) (v i64) (p i64) (smoke i64)) -> i64
  (call-leaf scroll-turns h v (call-leaf warmup))
  (let ((epoch i64 (bit-and (e_view_epoch host) 4294967295)) (start i64 (bit-and (e_frame_seq host) 4294967295))
        (a (ptr f64 mut) (call-leaf app-doubles p)) (i i64 0))
    (while (< i (call-leaf runs))
      (let ((t0 f64 (app-now)))
        (call-leaf scroll-turns h v (call-leaf turns-per-run))
        (ptr-put-f64! a i (f64* (f64- (app-now) t0) 1000.0)))
      (set! i (+ i 1)))
    (let ((end i64 (bit-and (e_frame_seq host) 4294967295)))
      (if (or (!= (bit-and (e_view_epoch host) 4294967295) epoch) (<= end start)
              (!= (call-leaf send v (c_sel window-key)) window) (= (call-leaf visible-in h v window) 0))
        (return (call-leaf no-committed-turns)))
      (if (!= (app-sort a (call-leaf runs)) 0) (return 0))
      (return (call-leaf report a (- end start) smoke)))))

;; Identical diagnostic for an invalidated measurement or an unavailable replacement.
(def- no-committed-turns () -> i64 (return (call-leaf log-line (c_string 0 no-turns 134217984))))

;; The hosted projection may replace the scroll view. Never keep measuring an old one.
(def- measure ((h (ptr Host mut)) (controller i64) (window i64) (host i64) (v i64)) -> i64
  (let ((smoke i64 (call-leaf has-arg (c_string 0 smoke-arg 134217984))))
    (if (!= smoke 0)
      (let ((checked i64 (call-leaf sdk-smoke-check)))
        (if (< checked 0) (return 0))
        (if (> checked 0)
          (progn
            (set! v (call-leaf send controller (c_sel primary-scroll)))
            (if (= (call-leaf scroller h v) 0) (return (call-leaf no-committed-turns)))))))
    (let ((p i64 (c_calloc (call-leaf runs) 8)))
      (if (= p 0) (return (call-leaf no-committed-turns)))
      ;; A turn can make the host replace its views, so the measurement owns the one it scrolls.
      (c_retain v)
      (call-leaf measure-into h window host v p smoke)
      (c_release v)
      (c_free p)
      (return 0))))

;; Fixed-point formatting matches the previous six-decimal report without depending on locale.
(def- millis ((x f64)) -> i64 (return (f64->i64 (f64+ (f64* x 1000000.0) 0.5))))
(def- report ((a (ptr f64)) (count i64) (smoke i64)) -> i64
  (local-buf b 384)
  (let ((p50 i64 (call-leaf millis (ptr-load-f64 a 14))) (p95 i64 (call-leaf millis (ptr-load-f64 a 28)))
        (p99 i64 (call-leaf millis (ptr-load-f64 a 29))))
    (let ((n i64 (app-format b report-format (call-leaf warmup) (call-leaf runs) (call-leaf turns-per-run) count
                  (/ p50 1000000) (mod p50 1000000) (/ p95 1000000) (mod p95 1000000) (/ p99 1000000) (mod p99 1000000))))
      (if (or (<= n 0) (>= n (len b))) (return 0)))
    (app-puts b)
    (app-flush 0)
    (let ((json i64 (c_string 0 b 134217984)))
      (if (= json 0) (return 0))
      (if (!= smoke 0) (progn (call-leaf write-report json) (return 0)))
      (return (call-leaf log-line json)))))

;; Log the report, then write it atomically. NSError is borrowed, and never used as a format. Without memory for it the file is still
;; written.
(def- write-report ((json i64)) -> i64
  (call-leaf log-line (c_retain json))
  (let* ((name i64 (c_string 0 report-file 134217984)) (home i64 (app-home))
         (path i64 (if (or (= name 0) (= home 0)) 0 (call-leaf send-1 home (c_sel report-path) name))))
    (c_release name)
    (if (!= path 0)
      (let* ((error-slot i64 (c_calloc 1 8))
             (ok i64 (call-leaf yes (msg json (c_sel report-write) path 1 4 error-slot 0.0 0.0 0.0 0.0)))
             (err i64 (call-leaf load-word error-slot)))
        (c_free error-slot)
        (if (= ok 0)
          (let ((f i64 (c_string 0 report-error 134217984)) (d i64 (call-leaf send err (c_sel description))))
            (if (!= f 0) (c_log f d))
            (c_release f))))))
  (c_release json)
  (return 0))
