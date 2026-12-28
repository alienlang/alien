;;; ext/touch/ios/host/host_dev.als -- Hot reload, gesture tape and the error label. In debug builds only.
;;;
;;; - It is an object of its own, uikit_host_dev.o, to which only the shell of a debug build refers. So a release or AOT-only app has no name,
;;;   text or code of this file, whether it links an archive with it or not. Hence the selectors and texts here are not in the shared table.
;;; - It has its own copy of the few leaves of the host that it uses: join_host.aln names them. The table and the states are the host's.
;;; - A reload commits new code. Until it is done, the hold mark on the controller keeps the opt-in Kit from running effects. The Kit hears of the
;;;   new code first, through notifyCodeEpochCommitted, and then gets them. So the Kit has no part that depends on the kind of build.
;;; - Bytecode loading, which release builds keep, is in host_control.als.

;; The shell's list after its first word. optional-word 1 is 0 without them, and then no method of this file is added.
(struct-layout DevFunctions
  (load_bytecode i64) (reload_diff (c-fn ((h i64) (p i64) (n i64) (viewport i64) (vn i64)) -> i32))
  (reload_live (c-fn ((h i64) (p i64) (n i64) (flags u32) (report i64)) -> i32))
  (apply_delta (c-fn ((base i64) (bn i64) (delta i64) (dn i64) (out i64) (cap i64) (out_n i64)) -> i32))
  (tape_start (c-fn ((h i64)) -> i32)) (tape_stop (c-fn ((h i64)) -> i32)) (tape_count (c-fn ((h i64)) -> u32))
  (tape_replay (c-fn ((h i64) (p i64) (n i64) (flags u32) (report (ptr i32 mut) :borrowed)) -> i32)))
(def- to-dev-functions ((p c-ptr)) -> (ptr DevFunctions) (return (ptr-cast p (ptr DevFunctions))))
(def- dev-functions ((h (ptr Host))) -> (ptr DevFunctions) (return (call-leaf to-dev-functions (field-get Host optional h))))
(def- dev-bytes ((h (ptr Host)) (data i64)) -> i64 (return (call-leaf send data (field-get Host bytes h))))
(def- dev-length ((h (ptr Host)) (data i64)) -> i64 (return (call-leaf send data (field-get Host length h))))

(const-cstr dev-failed-format "reload failed (rc=%d)")
(const-cstr dev-replay-format "gesture replay trapped at turn %d (rc=%d)")
(const-cstr dev-label-format "  AlienTouch: %@")
(const-cstr dev-no-text "compile error")
;; Constant i as a new string.
(def- dev-text ((i i64)) -> i64
  (return (cond ((= i 0) (c_string 0 dev-failed-format 134217984))
                ((= i 1) (c_string 0 dev-replay-format 134217984))
                ((= i 2) (c_string 0 dev-label-format 134217984))
                (t (c_string 0 dev-no-text 134217984)))))

(const-cstr dev-show-name "showDevErrorHud:")
(const-cstr dev-clear-name "clearDevErrorHud")
(const-cstr dev-live-name "hotReloadLiveWithBytecodeData:flags:")
(const-cstr dev-hold-name "alienTouchHold")
(const-cstr dev-epoch-name "notifyCodeEpochCommitted")
;; Selector i of this file.
(def- dev-sel ((i i64)) -> i64
  (return (cond ((= i 0) (c_sel dev-show-name))
                ((= i 1) (c_sel dev-clear-name))
                ((= i 3) (c_sel dev-hold-name))
                ((= i 4) (c_sel dev-epoch-name))
                (t (c_sel dev-live-name)))))

;; ---- Reload ----

;; Shows a new string through the message, and releases it.
(def- dev-show ((self i64) (text i64)) -> i64 (call-leaf send-1 self (call-leaf dev-sel 0) text) (c_release text) (return 0))
;; Marks a controller while a reload runs, or takes the mark away.
(def- dev-hold ((self i64) (on i64)) -> i64 (c_mark self (call-leaf dev-sel 3) on 0) (return 0))
;; Tells a controller that has a use for it, which is the opt-in Kit's, that new code is there.
(def- dev-committed ((s (ptr Host)) (self i64)) -> i64
  (let ((sel i64 (call-leaf dev-sel 4)))
    (if (= (bit-and (call-leaf send-1 self (field-get Host responds_to_selector s) sel) 255) 0) (return 0))
    (return (call-leaf send self sel))))
;; Shows or clears the error of a reload, and passes its status on. A call on the wrong thread changes nothing on the screen.
(def- dev-tail ((s (ptr Host mut)) (rc i64)) -> i64
  (let ((self i64 (field-get Host controller s)) (format i64 0))
    (cond
      ((= rc 0) (progn (call-leaf send self (call-leaf dev-sel 1)) (call-leaf dev-committed s self) (call-leaf effect-flush s)))
      ((!= rc -20)
        (progn
          (set! format (call-leaf dev-text 0))
          (call-leaf dev-show self (c_format_number 0 0 format rc))
          (c_release format))))
    (return rc)))
;; A reload inside one transaction without implicit animations, so that a patch lands as a single frame. live 0 reloads by difference.
(def- dev-reload ((self i64) (data i64) (live i64) (flags i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return -1))
    (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf dev-reload-held s self data live flags)))
      (call-leaf let-go c)
      (return rc))))
(def- dev-reload-held ((s (ptr Host mut)) (self i64) (data i64) (live i64) (flags i64)) -> i64
  (let ((e i64 (field-get Host engine s)) (n i64 (call-leaf dev-length s data)) (transaction i64 (field-get Host class_catransaction s)) (rc i64 0))
    (if (or (= e 0) (= n 0)) (return -1))
    (call-leaf dev-hold self 1)
    (call-leaf send transaction (field-get Host begin s))
    (call-leaf send-1 transaction (field-get Host set_disable_actions s) 1)
    (set! rc (if (= live 0) (call-fn-ptr (field-get DevFunctions reload_diff (call-leaf dev-functions s)) e (call-leaf dev-bytes s data) n 0 0)
               (call-fn-ptr (field-get DevFunctions reload_live (call-leaf dev-functions s)) e (call-leaf dev-bytes s data) n flags 0)))
    (call-leaf send transaction (field-get Host commit s))
    (call-leaf dev-hold self 0)
    (return (call-leaf dev-tail s rc))))
(def- on-diff ((self i64) (cmd i64) (data i64)) -> i64 (return (call-leaf dev-reload self data 0 0)))
(def- on-live ((self i64) (cmd i64) (data i64) (flags i64)) -> i64 (return (call-leaf dev-reload self data 1 (bit-and flags 4294967295))))

;; Applies a delta to its base and reloads the result, which *out gets. Room is the base, twice the delta and 4 KiB, at most
;; AM_BC_MAX_BYTES.
(def- on-delta ((self i64) (cmd i64) (delta i64) (base i64) (flags i64) (out i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return -1))
    (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf dev-delta s self delta base flags out)))
      (call-leaf let-go c)
      (return rc))))
(def- dev-delta ((s (ptr Host mut)) (self i64) (delta i64) (base i64) (flags i64) (out i64)) -> i64
  (let ((rc i64 0) (size i64 0))
    (let ((cap i64 (l_delta_cap (call-leaf dev-length s base) (call-leaf dev-length s delta) 4194304)))
      (if (or (= (field-get Host engine s) 0) (< cap 0)) (return -1))
      (let ((patched i64 (call-leaf send-1 (field-get Host class_nsmutable_data s) (field-get Host data_with_length s) cap)))
        (if (= patched 0) (return -7))
        ;; The seventh argument can't be a stack buffer, so the state lends a word.
        (set! rc (call-fn-ptr (field-get DevFunctions apply_delta (call-leaf dev-functions s)) (call-leaf dev-bytes s base) (call-leaf dev-length s base)
                   (call-leaf dev-bytes s delta) (call-leaf dev-length s delta) (call-leaf send patched (field-get Host mutable_bytes s)) cap
                   (call-leaf args-at s 0)))
        (set! size (call-leaf load-word (call-leaf args-at s 0)))
        (if (!= rc 0) (return rc))
        (call-leaf send-1 patched (field-get Host set_length s) size)
        (set! rc (sar (shl (call-leaf send-2 self (call-leaf dev-sel 2) patched (bit-and flags 4294967295)) 32) 32))
        (if (and (= rc 0) (!= out 0))
          (ptr-put-i64! (call-leaf to-words out) 0 (c_autorelease (call-leaf send patched (field-get Host copy s)))))
        (return rc)))))

;; ---- The error label ----

(def- dev-semibold ((h (ptr Host)) (i i64)) -> f64 (return (bits->f64 (field-at Host weights h i))))
;; The label, made once: white on red, three lines of a small fixed-width font. 0 if UIKit gives none.
(def- dev-label ((s (ptr Host mut))) -> i64
  (if (!= (field-get Host error_label s) 0) (return (field-get Host error_label s)))
  (let* ((label i64 (call-leaf send (field-get Host class_uilabel s) (field-get Host new s))) (layer i64 (call-leaf send label (field-get Host layer s)))
         (colors i64 (field-get Host class_uicolor s)))
    (call-leaf send-1 label (field-get Host set_number_of_lines s) 3)
    (call-leaf send-1 label (field-get Host set_font s)
      (call-leaf send-f2 (field-get Host class_uifont s) (field-get Host monospaced_system_font_of_size_weight s) 11.0 (call-leaf dev-semibold s 3)))
    (call-leaf send-1 label (field-get Host set_text_color s) (call-leaf send colors (field-get Host white_color s)))
    (call-leaf send-1 label (field-get Host set_background_color s)
      (call-leaf send-f4 colors (field-get Host color_with_red_green_blue_alpha s) 0.65 0.1 0.12 0.94))
    (call-leaf send-f layer (field-get Host set_corner_radius s) 10.0)
    (call-leaf send-1 layer (field-get Host set_masks_to_bounds s) 1)
    (call-leaf send-1 label (field-get Host set_text_alignment s) 0)
    (field-put! Host error_label s label)
    (return label)))
(def- on-show-error ((self i64) (cmd i64) (text i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((hold i64 (call-leaf host-hold s)) (label i64 (c_retain (call-leaf dev-label s))))
      (if (!= label 0) (call-leaf dev-draw-error s self label text))
      (c_release label)
      (return (call-leaf let-go hold)))))
;; Failed label creation is not a request to add nil to the view hierarchy.
(def- dev-draw-error ((s (ptr Host mut)) (self i64) (label i64) (text i64)) -> i64
  (let* ((view i64 (c_retain (call-leaf send self (field-get Host view s)))) (format i64 (call-leaf dev-text 2))
         (what i64 (if (= text 0) (call-leaf dev-text 3) (c_retain text))) (line i64 (c_format_text 0 0 format what)))
    (if (!= (call-leaf send label (field-get Host superview s)) view) (call-leaf send-1 view (field-get Host add_subview s) label))
    (call-leaf send-1 label (field-get Host set_text s) line)
    (c_release line) (c_release what) (c_release format)
    (alloca-fixed r (array f64 4)
      (call-leaf safe-insets s view r)
      (let ((top f64 (f64+ (ptr-load-f64 r 0) 8.0)))
        (call-leaf bounds s view r)
        (call-leaf send-f4 label (field-get Host set_frame s) 12.0 top (f64-max 120.0 (f64- (ptr-load-f64 r 2) 24.0)) 46.0)))
    (call-leaf send-1 view (field-get Host bring_subview_to_front s) label)
    (c_release view)
    (return 0)))
(def- on-clear-error ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((hold i64 (call-leaf host-hold s)))
      (call-leaf send (field-get Host error_label s) (field-get Host remove_from_superview s))
      (c_store (ptr-field Host error_label s) 0)
      (return (call-leaf let-go hold)))))

;; ---- Gesture tape ----

(def- on-tape-start ((self i64) (cmd i64)) -> i64
  (return (call-fn-ptr (field-get DevFunctions tape_start (call-leaf dev-functions (call-leaf table))) (call-leaf engine-of self))))
(def- on-tape-stop ((self i64) (cmd i64)) -> i64
  (return (call-fn-ptr (field-get DevFunctions tape_stop (call-leaf dev-functions (call-leaf table))) (call-leaf engine-of self))))
(def- on-tape-count ((self i64) (cmd i64)) -> i64
  (return (call-fn-ptr (field-get DevFunctions tape_count (call-leaf dev-functions (call-leaf table))) (call-leaf engine-of self))))
;; Plays the tape against new code. If a turn fails the last good screen stays, and the label names the turn: word 1 of the report,
;; which is AmTapeReplayReport, 24 bytes.
(def- on-replay ((self i64) (cmd i64) (data i64) (flags i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return -1))
    (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf dev-replay s self data flags)))
      (call-leaf let-go c)
      (return rc))))
(def- dev-replay ((s (ptr Host mut)) (self i64) (data i64) (flags i64)) -> i64
  (if (or (= (field-get Host engine s) 0) (= (call-leaf dev-length s data) 0)) (return -1))
  (alloca-fixed report (array i32 6)
    (ptr-put-i32! report 1 -1)
    (call-leaf dev-hold self 1)
    (let* ((rc i64 (call-fn-ptr (field-get DevFunctions tape_replay (call-leaf dev-functions s)) (field-get Host engine s) (call-leaf dev-bytes s data)
                     (call-leaf dev-length s data) (bit-and flags 4294967295) report))
           (turn i64 (ptr-load-i32 report 1)))
      (call-leaf dev-hold self 0)
      (call-leaf dev-tail s rc)
      (if (and (!= rc 0) (>= turn 0))
        (let ((format i64 (call-leaf dev-text 1)))
          (call-leaf dev-show self (c_format_numbers 0 0 format turn rc))
          (c_release format)))
      (return rc))))

;; ---- Methods ----

(const-cstr dev-methods "hotReloadDiffWithBytecodeData: i@:@ hotReloadLiveWithBytecodeData:flags: i@:@I hotReloadDeltaAmdp:baseAmbc:flags:outAmbc: i@:@@I^@ showDevErrorHud: v@:@ clearDevErrorHud v@: startGestureTape i@: stopGestureTape v@: gestureTapeCount I@: hotReloadReplayTapeWithBytecodeData:flags: i@:@I ")
(struct-layout DevCalls
  (diff (c-fn ((self i64) (cmd i64) (data i64)) -> i64))
  (live (c-fn ((self i64) (cmd i64) (data i64) (flags i64)) -> i64))
  (delta (c-fn ((self i64) (cmd i64) (delta i64) (base i64) (flags i64) (out i64)) -> i64))
  (show_error (c-fn ((self i64) (cmd i64) (text i64)) -> i64))
  (clear_error (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_start (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_stop (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_count (c-fn ((self i64) (cmd i64)) -> i64))
  (replay (c-fn ((self i64) (cmd i64) (data i64) (flags i64)) -> i64)))
(def- to-dev-calls ((p c-ptr)) -> (ptr DevCalls mut) (return (ptr-cast p (ptr DevCalls mut))))
;; The one thing that the shell of a debug build names here. Adds the methods to the class of the host whose table is m0. variable is the
;; offset of _alien. 0, or -1.
(def am_uikit_host_dev ((m0 i64) (variable i64)) -> i64
  (let ((m (ptr Host mut) (call-leaf to-host m0))) (call-leaf publish m0 variable) (return (call-leaf dev-methods-add m))))
(def- dev-methods-add ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof DevCalls))))
    (if (= p 0) (return -1))
    (field-put! Host dev_calls m p)
    (let ((t0 (ptr DevCalls mut) (call-leaf to-dev-calls p)))
      (field-put! DevCalls diff t0 (leaf-addr on-diff)) (field-put! DevCalls live t0 (leaf-addr on-live)) (field-put! DevCalls delta t0 (leaf-addr on-delta))
      (field-put! DevCalls show_error t0 (leaf-addr on-show-error)) (field-put! DevCalls clear_error t0 (leaf-addr on-clear-error))
      (field-put! DevCalls tape_start t0 (leaf-addr on-tape-start)) (field-put! DevCalls tape_stop t0 (leaf-addr on-tape-stop))
      (field-put! DevCalls tape_count t0 (leaf-addr on-tape-count)) (field-put! DevCalls replay t0 (leaf-addr on-replay)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) dev-methods 9))))
