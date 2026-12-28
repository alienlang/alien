;;; Apple arm64 ABI declarations, Objective-C messaging and block ownership.

;; A prefix of TkRuntime, shared by its block, message and queue helpers.
(struct-layout Host
  (send i64) (send_f i64) (main_queue i64) (stack_block i64) (descriptor i64) (context_class i64)
  (class_nsthread i64) (is_main_thread i64) (six f64) (six_rest (array f64 5)))

(struct-layout Context (weak_controller i64) (words (array i64 7)) (owned (array i64 3)) (cancelled u64))

(extern-c msg ((o i64) (sel i64) (a i64) (b i64) (c i64) (d i64) (x f64) (y f64) (w f64) (h f64)) -> i64 "objc_msgSend")

(struct-layout Super (receiver i64) (class i64))

(extern-c c_super ((info (ptr Super)) (sel i64) (a i64)) -> i64 "objc_msgSendSuper")

(extern-c c_sel ((name (ptr u8))) -> i64 "sel_registerName")

(extern-c c_class ((name (ptr u8))) -> i64 "objc_getClass")

(extern-c c_class_of ((o i64)) -> i64 "object_getClass")

(extern-c c_superclass ((c i64)) -> i64 "class_getSuperclass")

(extern-c c_alloc_pair ((super i64) (name (ptr u8)) (extra i64)) -> i64 "objc_allocateClassPair")

(extern-c c_register_pair ((c i64)) -> void "objc_registerClassPair")

(extern-c c_add_method ((c i64) (sel i64) (imp i64) (types (ptr u8))) -> i32 "class_addMethod")

(extern-c c_protocol ((name (ptr u8))) -> i64 "objc_getProtocol")

(extern-c c_adopt ((c i64) (p i64)) -> i32 "class_addProtocol")

(extern-c c_instance ((c i64) (extra i64)) -> i64 "class_createInstance")

(extern-c c_indexed ((o i64)) -> i64 "object_getIndexedIvars")

(extern-c c_retain ((o i64)) -> i64 "objc_retain")

(extern-c c_release ((o i64)) -> void "objc_release")

(extern-c c_autorelease ((o i64)) -> i64 "objc_autorelease")

(extern-c c_store ((slot (ptr i64 mut)) (o i64)) -> void "objc_storeStrong")

(extern-c c_init_weak ((slot (ptr i64 mut)) (o i64)) -> i64 "objc_initWeak")

(extern-c c_store_weak ((slot (ptr i64 mut)) (o i64)) -> i64 "objc_storeWeak")

(extern-c c_load_weak ((slot (ptr i64 mut))) -> i64 "objc_loadWeakRetained")

(extern-c c_destroy_weak ((slot (ptr i64 mut))) -> void "objc_destroyWeak")

(extern-c c_mark ((o i64) (key i64) (v i64) (policy i64)) -> void "objc_setAssociatedObject")

(extern-c c_marked ((o i64) (key i64)) -> i64 "objc_getAssociatedObject")

(extern-c c_pool_push () -> i64 "objc_autoreleasePoolPush")

(extern-c c_pool_pop ((p i64)) -> void "objc_autoreleasePoolPop")

(struct-layout Block (isa i64) (flags i64) (invoke i64) (descriptor i64) (context i64))

(extern-c c_block_copy ((b (ptr void))) -> i64 "_Block_copy")

(extern-c c_block_retain ((b i64)) -> i64 "objc_retainBlock")

(extern-c c_block_release ((b i64)) -> void "_Block_release")

(extern-c c_async_f ((queue i64) (context i64) (work (c-fn ((c i64)) -> i64))) -> void "dispatch_async_f")

(extern-c c_after_f ((when i64) (queue i64) (context i64) (work (c-fn ((c i64)) -> i64))) -> void "dispatch_after_f")

(extern-c c_time ((when i64) (delta i64)) -> i64 "dispatch_time")

(extern-c c_calloc ((n i64) (size i64)) -> i64 "calloc")

(extern-c c_realloc ((p i64) (size i64)) -> i64 "realloc")

(extern-c c_free ((p i64)) -> void "free")

(extern-c c_memcpy ((to i64) (from i64) (n i64)) -> i64 "memcpy")

(extern-c c_string ((alloc i64) (name (ptr u8)) (encoding u32)) -> i64 "CFStringCreateWithCString")

(extern-c c_log ((format i64) (text i64)) -> void "NSLog" :variadic 1)

(extern-c e_app ((h i64)) -> i64 "am_ios_host_app")

(extern-c e_code_epoch ((a i64)) -> u32 "am_app_committed_code_epoch")

(extern-c e_view_epoch ((h i64)) -> u32 "am_ios_host_view_epoch")

(extern-c e_frame_seq ((h i64)) -> u32 "am_ios_host_frame_seq")

(extern-c e_send_dismiss ((h i64) (epoch u32) (depth u32) (ms u32)) -> i32 "am_ios_host_send_dismiss_modal")

(extern-c e_send_native ((h i64) (id u32) (handler u32) (epoch u32) (code i32) (a u32) (b i32) (text i64) (n u32) (ms u32))
  -> i32 "am_ios_host_send_native_event")

(extern-c e_send_result ((h i64) (effect u32) (status i32) (code_epoch u32) (detail i64) (n u32) (ms u32)) -> i32
  "am_ios_host_send_effect_result")

(extern-c e_drain_link ((h i64) (ms u32)) -> i32 "am_ios_host_drain_deep_link")

(extern-c e_step_raw ((h i64) (event (ptr u8)) (n i64)) -> i32 "am_ios_host_step_raw")

(extern-c e_read_effects ((h i64) (out (ptr i64 mut)) (n (ptr u32 mut))) -> i32 "am_ios_host_read_effects")

(extern-c e_ack_effects ((h i64)) -> i32 "am_ios_host_ack_effects")

(extern-c l_nsv_parse ((id_base i64) (id_len i64) (s_base i64) (s_len i64) (title_base i64) (title_len i64) (text_base i64)
  (text_len i64) (url_base i64) (url_len i64) (scratch_base i64) (scratch_len i64) (result i64)) -> i64 "am_nsv_parse")

(def- send ((o i64) (sel i64)) -> i64 (return (msg o sel 0 0 0 0 0.0 0.0 0.0 0.0)))

(def- send-1 ((o i64) (sel i64) (a i64)) -> i64 (return (msg o sel a 0 0 0 0.0 0.0 0.0 0.0)))

(def- send-2 ((o i64) (sel i64) (a i64) (b i64)) -> i64 (return (msg o sel a b 0 0 0.0 0.0 0.0 0.0)))

(def- send-3 ((o i64) (sel i64) (a i64) (b i64) (c i64)) -> i64 (return (msg o sel a b c 0 0.0 0.0 0.0 0.0)))

(def- send-f4 ((o i64) (sel i64) (x f64) (y f64) (w f64) (h f64)) -> i64 (return (msg o sel 0 0 0 0 x y w h)))

(struct-layout SendF32 (f (c-fn ((o i64) (sel i64) (x f32)) -> i64)))

(def- send-f32 ((h c-ptr) (o i64) (sel i64) (x f32)) -> i64
  (return (call-fn-ptr (field-get SendF32 f (ptr-cast h (ptr SendF32))) o sel x)))

(def- to-words ((p c-ptr)) -> (ptr i64 mut) (return (ptr-cast p (ptr i64 mut))))

(def- to-host ((p c-ptr)) -> (ptr Host mut) (return (ptr-cast p (ptr Host mut))))

(def- to-context ((p c-ptr)) -> (ptr Context mut) (return (ptr-cast p (ptr Context mut))))

(def- load-word ((p i64)) -> i64 (if (= p 0) (return 0)) (return (ptr-load-i64 (call-leaf to-words p) 0)))

(def- call-word ((calls i64) (offset i64)) -> i64 (if (= calls 0) (return 0)) (return (call-leaf load-word (+ calls offset))))

(def- add-methods ((c i64) (imps (ptr i64)) (names (slice u8)) (n i64)) -> i64
  (if (= c 0) (return -1))
  (local-buf name 128)
  (local-buf types 64)
  (let ((i i64 0) (at0 i64 0) (k i64 0) (second i64 0))
    (while (< at0 (len names))
      (let ((ch i64 (at names at0)))
        (if (or (= i n) (>= k (if (= second 0) 128 64))) (return (if (and (= i n) (= ch 0)) 0 -1)))
        (if (= ch 32) (set! ch 0))
        (if (= second 0) (put! name k ch) (put! types k ch))
        (set! k (+ k 1))
        (if (= ch 0)
          (progn
            (if (= second 1) (c_add_method c (c_sel name) (ptr-load-i64 imps i) types))
            (set! i (+ i second)) (set! second (- 1 second)) (set! k 0))))
      (set! at0 (+ at0 1)))
    (return -1)))

(def- send-super ((o i64) (c i64) (sel i64) (a i64)) -> i64
  (alloca-fixed info Super
    (field-put! Super receiver info o)
    (field-put! Super class info (c_superclass c))
    (return (c_super info sel a))))

(const-cstr log-text-format "%@")

(def- log-line ((line i64)) -> i64
  (let ((f i64 (c_string 0 log-text-format 134217984)))
    (if (and (!= f 0) (!= line 0)) (c_log f line))
    (c_release f) (c_release line)
    (return 0)))

(def- context-data ((c i64)) -> (ptr Context mut)
  (if (= c 0) (return (null-ptr (ptr Context mut))))
  (return (call-leaf to-context (c_indexed c))))

(def- context-hold ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (return (c_load_weak (ptr-field Context weak_controller d)))))

(def- word-at ((d (ptr Context)) (i i64)) -> i64 (return (field-at Context words d i)))

(def- word-put ((d (ptr Context mut)) (i i64) (v i64)) -> i64 (field-at-put! Context words d i v) (return v))

(def- owned-at ((d (ptr Context)) (i i64)) -> i64 (return (field-at Context owned d i)))

(def- owned-put ((d (ptr Context mut)) (i i64) (o i64)) -> i64
  (let ((old i64 (field-at Context owned d i)))
    (field-at-put! Context owned d i (c_retain o))
    (c_release old)
    (return o)))

(def- context-word ((c i64) (i i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf word-at d i))))

(def- context-put ((c i64) (i i64) (v i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf word-put d i v))))

(def- context-object ((c i64) (i i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf owned-at d i))))

(def- context-keep ((c i64) (i i64) (o i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (return (call-leaf owned-put d i o))))

(def- later ((h (ptr Host)) (c i64) (ms i64) (work (c-fn ((c i64)) -> i64))) -> i64
  (if (= c 0) (return -1))
  (if (> ms 0) (c_after_f (c_time 0 (* ms 1000000)) (field-get Host main_queue h) c work)
    (c_async_f (field-get Host main_queue h) c work))
  (return 0))

(def- on-main ((h (ptr Host))) -> i64
  (return (bit-and (call-leaf send (field-get Host class_nsthread h) (field-get Host is_main_thread h)) 255)))

(def- main-or-later ((h (ptr Host)) (c i64) (work (c-fn ((c i64)) -> i64))) -> i64
  (if (= c 0) (return -1))
  (if (!= (call-leaf on-main h) 0) (return (call-fn-ptr work c)))
  (return (call-leaf later h c 0 work)))

(struct-layout BlockHelpers (keep (c-fn ((to (ptr Block)) (from (ptr Block))) -> i64)) (drop (c-fn ((b (ptr Block))) -> i64)))

(def- on-block-keep ((to (ptr Block)) (from (ptr Block))) -> i64 (return (c_retain (field-get Block context from))))

(def- on-block-drop ((b (ptr Block))) -> i64 (c_release (field-get Block context b)) (return 0))

(def- to-block-helpers ((p c-ptr)) -> (ptr BlockHelpers mut) (return (ptr-cast p (ptr BlockHelpers mut))))

(def- to-block ((p c-ptr)) -> (ptr Block) (return (ptr-cast p (ptr Block))))

(def- block-descriptor-fill ((d i64)) -> i64
  (let ((w (ptr i64 mut) (call-leaf to-words d))) (ptr-put-i64! w 0 0) (ptr-put-i64! w 1 (sizeof Block)))
  (let ((h (ptr BlockHelpers mut) (call-leaf to-block-helpers (+ d 16))))
    (field-put! BlockHelpers keep h (leaf-addr on-block-keep))
    (field-put! BlockHelpers drop h (leaf-addr on-block-drop)))
  (return 0))

(def- block-new ((h (ptr Host)) (invoke i64) (c i64)) -> i64
  (if (or (= invoke 0) (= c 0)) (return 0))
  (alloca-fixed b Block
    (field-put! Block isa b (field-get Host stack_block h))
    (field-put! Block flags b 33554432)
    (field-put! Block invoke b invoke)
    (field-put! Block descriptor b (field-get Host descriptor h))
    (field-put! Block context b c)
    (return (c_block_copy b))))

(def- block-context ((b i64)) -> i64 (if (= b 0) (return 0)) (return (field-get Block context (call-leaf to-block b))))

(extern-c c_sync_enter ((o i64)) -> i32 "objc_sync_enter")

(extern-c c_sync_exit ((o i64)) -> i32 "objc_sync_exit")

(def- flag-get ((flag (ptr u64))) -> i64 (return (atomic-load-acq-u64 flag 0)))

(def- owed-end ((flag (ptr u64 mut))) -> i64 (return (if (= (atomic-cas-u64! flag 0 2 1) 2) 1 0)))

(struct-layout sharewords (weak_controller i64) (late (c-fn ((done i64)) -> i64)) (queue i64))

(def- to-share-words ((p c-ptr)) -> (ptr sharewords) (return (ptr-cast p (ptr sharewords))))

(def- share-late ((c i64) (done i64)) -> i64 (let ((w (ptr sharewords) (call-leaf to-share-words (c_indexed c)))) (c_async_f (field-get sharewords queue w) (c_block_retain done) (field-get sharewords late w)) (return 0)))

(const-cstr context-end-name "dealloc")

(const-cstr context-base-name "NSObject")

(def- on-context-dealloc ((self i64) (cmd i64)) -> i64 (let ((d (ptr context mut) (call-leaf context-data self))) (if (not (ptr-null? d)) (progn (if (= (call-leaf owed-end (ptr-field context cancelled d)) 1) (call-leaf share-late self (call-leaf owned-at d 0))) (c_destroy_weak (ptr-field context weak_controller d)) (call-leaf owned-put d 0 0) (call-leaf owned-put d 1 0) (call-leaf owned-put d 2 0)))) (alloca-fixed info super (field-put! super receiver info self) (field-put! super class info (c_class context-base-name)) (return (c_super info (c_sel context-end-name) 0))))

(const-cstr effect-empty "")

(struct-layout doneblock (isa i64) (flags i64) (invoke (c-fn ((b i64) (status i64) (detail i64)) -> i64)))

(def- to-done ((p c-ptr)) -> (ptr doneblock) (return (ptr-cast p (ptr doneblock))))

(def- effect-done ((done i64) (status i64) (text i64)) -> i64 (if (!= done 0) (call-fn-ptr (field-get doneblock invoke (call-leaf to-done done)) done status text)) (c_release text) (return 0))

(def- effect-reply ((h (ptr host)) (invoke i64) (done i64)) -> i64 (let ((c i64 (c_instance (field-get host context_class h) (sizeof context))) (kept i64 (c_block_retain done)) (b i64 0)) (if (= kept 0) (progn (c_release c) (return 0))) (call-leaf context-keep c 0 kept) (set! b (call-leaf block-new h invoke c)) (c_block_release kept) (c_release c) (return b)))

(const-cstr share-mark-name "alienTouchShare")

(def- share-waits ((window i64)) -> i64 (let* ((c i64 (call-leaf context-hold (c_marked window (c_sel share-mark-name)))) (d (ptr context mut) (call-leaf context-data c)) (waits i64 (if (ptr-null? d) 0 (if (= (call-leaf flag-get (ptr-field context cancelled d)) 2) 1 0)))) (c_release c) (return waits)))

(def- share-note ((h (ptr host)) (window i64) (c i64) (late i64)) -> i64 (let* ((mark i64 (if (= window 0) 0 (c_instance (field-get host context_class h) (sizeof context)))) (d (ptr context mut) (call-leaf context-data mark))) (if (or (ptr-null? d) (= c 0)) (progn (c_release mark) (return 0))) (c_init_weak (ptr-field context weak_controller d) c) (c_mark window (c_sel share-mark-name) mark 1) (c_release mark) (call-leaf context-put c 0 late) (call-leaf context-put c 1 (field-get host main_queue h)) (let ((s (ptr context mut) (call-leaf context-data c))) (call-leaf share-open (ptr-field context cancelled s))) (return 1)))

(def- share-open ((flag (ptr u64 mut))) -> i64 (atomic-store-rel-u64! flag 0 2) (return 0))

(def- share-close ((c i64)) -> i64 (let ((d (ptr context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf owed-end (ptr-field context cancelled d)))))

(def- on-share-late ((done i64)) -> i64 (call-leaf effect-done done -30 (c_string 0 effect-empty 134217984)) (c_block_release done) (return 0))

(def- on-effect-shared ((b i64) (activity i64) (completed i64) (items i64) (failure i64)) -> i64 (let ((c i64 (call-leaf block-context b))) (if (= (call-leaf share-close c) 0) (return 0)) (return (call-leaf effect-done (call-leaf context-object c 0) (if (= (bit-and completed 255) 0) -30 0) (c_string 0 effect-empty 134217984)))))
