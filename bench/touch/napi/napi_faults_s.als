;;; bench/touch/napi/napi_faults_s.als -- Stands between the Node addon and Node in napi_addon_test.aln.
;;;
;;; The test builds a copy of the addon whose Node, engine and allocator symbols carry the prefix fault_ and links this file.
;;; Every handle that the addon only passes on has bit 63 set, as tagged heaps do, and loses it again on the way out: napi_env,
;;; napi_callback_info, napi_value, AmApp, AmIosHost and the mock UIKit. A sign test on one of them, or a use of one, fails. The
;;; handles are numbers here, because this file never follows one.
;;;
;;; The environment variable NAPI_FAULT selects a fault: digits k fail the k-th counted call, m with digits k fails the k-th
;;; allocation, n makes every handle NULL, r makes each patch ask for a reset, whatever its result, and w puts registration off:
;;; the module is then a function that registers the addon, in which making the thread-local key takes a while. Unset, it restarts the count. NAPI_HIT tells that a fault happened,
;;; and NAPI_LIVE is the number of live apps, of live blocks, and of live hosts and mocks, in three letters from A on.
;;; NAPI_KEYS is the number of keys asked for, in one letter. A key that is used before any was made counts as 24.

(extern-c getenv ((name (ptr u8))) -> c-ptr "getenv")
(extern-c setenv ((name (ptr u8)) (value (ptr u8)) (over i32)) -> i32 "setenv")
(static-i64 calls 0 :atomic)
(static-i64 allocs 0 :atomic)
(static-i64 apps 0 :atomic)
(static-i64 blocks 0 :atomic)
(static-i64 hosts 0 :atomic)
(static-i64 keys 0 :atomic)
(static-i64 made 0 :atomic)
(const-cstr fault-name "NAPI_FAULT")
(const-cstr hit-name "NAPI_HIT")
(const-cstr live-name "NAPI_LIVE")
(const-cstr keys-name "NAPI_KEYS")
(const-cstr one "1")

;; The decimal number at `p`, up to its NUL.
(def- number ((p (ptr u8)) (i i64)) -> i64
  (let ((n i64 0))
    (while (!= (ptr-load-u8 p i) 0)
      (set! n (+ (* n 10) (- (ptr-load-u8 p i) 48)))
      (set! i (+ i 1)))
    (return n)))

;; Report that the selected fault happened.
(def- hit () -> i64
  (setenv hit-name one 1)
  (return 1))

;; Count one more call or allocation, and start both counts again. Each is a leaf, so that no caller keeps the address of a
;; counter in a frame whose own address goes to C, which --verify-ir refuses.
(def- next-call () -> i64 (return (+ (static-atomic-xadd! calls 1) 1)))
(def- next-alloc () -> i64 (return (+ (static-atomic-xadd! allocs 1) 1)))
(def- restart () -> i64
  (static-atomic-store! calls 0)
  (static-atomic-store! allocs 0)
  (return 0))

;; Count a call; 1 when it is the one to fail.
(def- failing () -> i64
  (let ((v c-ptr (getenv fault-name)))
    (if (ptr-null? v)
      (return (call-leaf restart)))
    (let ((p (ptr u8) (ptr-cast v (ptr u8))))
      (if (> (ptr-load-u8 p 0) 57) (return 0))
      (if (= (call-leaf next-call) (call-leaf number p 0)) (return (call-leaf hit)))
      (return 0))))

;; The same for allocations.
(def- failing-alloc () -> i64
  (let ((v c-ptr (getenv fault-name)))
    (if (ptr-null? v) (return 0))
    (let ((p (ptr u8) (ptr-cast v (ptr u8))))
      (if (!= (ptr-load-u8 p 0) 109) (return 0))
      (if (= (call-leaf next-alloc) (call-leaf number p 1)) (return (call-leaf hit)))
      (return 0))))

;; 1 when NAPI_FAULT starts with the letter `c`.
(def- selected ((c i64)) -> i64
  (let ((v c-ptr (getenv fault-name)))
    (if (ptr-null? v) (return 0))
    (return (if (= (ptr-load-u8 (ptr-cast v (ptr u8)) 0) c) 1 0))))

;; Publish the live counts.
(def- report-live () -> i64
  (local-buf text 4)
  (put! text 0 (bit-and (+ 65 (static-atomic-load apps)) 255))
  (put! text 1 (bit-and (+ 65 (static-atomic-load blocks)) 255))
  (put! text 2 (bit-and (+ 65 (static-atomic-load hosts)) 255))
  (setenv live-name text 1)
  (return 0))

;; Change one of the live counts by `n` and publish it.
(def- count-apps ((n i64)) -> i64
  (static-atomic-xadd! apps n)
  (return (call-leaf report-live)))
(def- count-blocks ((n i64)) -> i64
  (static-atomic-xadd! blocks n)
  (return (call-leaf report-live)))
(def- count-keys ((n i64)) -> i64 (return (static-atomic-xadd! keys n)))
(def- count-made () -> i64 (return (static-atomic-xadd! made 1)))
(def- none-made () -> i64 (return (if (= (static-atomic-load made) 0) 1 0)))
(def- keys-now () -> i64 (return (static-atomic-load keys)))
(def- report-keys () -> i64
  (local-buf text 2)
  (put! text 0 (bit-and (+ 65 (call-leaf keys-now)) 255))
  (setenv keys-name text 1)
  (return 0))
(def- count-hosts ((n i64)) -> i64
  (static-atomic-xadd! hosts n)
  (return (call-leaf report-live)))

;; Count the host or mock `h` that a call made, unless it is NULL, and tag it.
(def- new-host ((h u64)) -> u64
  (if (= h 0) (return 0))
  (call-leaf count-hosts 1)
  (return (call-leaf tag h)))

;; Set the tag. NULL stays NULL.
(def- tag ((v u64)) -> u64 (return (if (= v 0) 0 (bit-or v (shl 1 63)))))

;; Clear the tag.
(def- untag ((v u64)) -> u64 (return (shr (shl v 1) 1)))

;; Tag the napi_value in an output slot of a call that returned `rc`.
(def- tag-slot ((out (ptr u64 mut)) (rc i64)) -> i32
  (if (= rc 0) (ptr-put-u64! out 0 (call-leaf tag (ptr-load-u64 out 0))))
  (return rc))

;; Node-API. A failed call returns napi_generic_failure.
(extern-c real-typeof ((env u64) (v u64) (o (ptr u8 mut))) -> i32 "napi_typeof")
(def fault_napi_typeof ((env u64) (v u64) (o (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-typeof (call-leaf untag env) (call-leaf untag v) o)))

(extern-c real-get-u32 ((env u64) (v u64) (o (ptr u8 mut))) -> i32 "napi_get_value_uint32")
(def fault_napi_get_value_uint32 ((env u64) (v u64) (o (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-get-u32 (call-leaf untag env) (call-leaf untag v) o)))

(extern-c real-get-bool ((env u64) (v u64) (o (ptr u8 mut))) -> i32 "napi_get_value_bool")
(def fault_napi_get_value_bool ((env u64) (v u64) (o (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-get-bool (call-leaf untag env) (call-leaf untag v) o)))

(extern-c real-get-bigint ((env u64) (v u64) (o (ptr u8 mut)) (lossless (ptr u8 mut))) -> i32 "napi_get_value_bigint_uint64")
(def fault_napi_get_value_bigint_uint64 ((env u64) (v u64) (o (ptr u8 mut)) (lossless (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-get-bigint (call-leaf untag env) (call-leaf untag v) o lossless)))

(extern-c real-is-buffer ((env u64) (v u64) (o (ptr u8 mut))) -> i32 "napi_is_buffer")
(def fault_napi_is_buffer ((env u64) (v u64) (o (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-is-buffer (call-leaf untag env) (call-leaf untag v) o)))

(extern-c real-buf-info ((env u64) (v u64) (data (ptr u8 mut)) (n (ptr u8 mut))) -> i32 "napi_get_buffer_info")
(def fault_napi_get_buffer_info ((env u64) (v u64) (data (ptr u8 mut)) (n (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-buf-info (call-leaf untag env) (call-leaf untag v) data n)))

(extern-c real-make-i32 ((env u64) (n i32) (o (ptr u64 mut))) -> i32 "napi_create_int32")
(def fault_napi_create_int32 ((env u64) (n i32) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-make-i32 (call-leaf untag env) n o))))

(extern-c real-make-u32 ((env u64) (n u32) (o (ptr u64 mut))) -> i32 "napi_create_uint32")
(def fault_napi_create_uint32 ((env u64) (n u32) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-make-u32 (call-leaf untag env) n o))))

(extern-c real-make-i64 ((env u64) (n i64) (o (ptr u64 mut))) -> i32 "napi_create_int64")
(def fault_napi_create_int64 ((env u64) (n i64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-make-i64 (call-leaf untag env) n o))))

(extern-c real-make-bigint ((env u64) (n u64) (o (ptr u64 mut))) -> i32 "napi_create_bigint_uint64")
(def fault_napi_create_bigint_uint64 ((env u64) (n u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-make-bigint (call-leaf untag env) n o))))

(extern-c real-undefined ((env u64) (o (ptr u64 mut))) -> i32 "napi_get_undefined")
(def fault_napi_get_undefined ((env u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-undefined (call-leaf untag env) o))))

(extern-c real-object ((env u64) (o (ptr u64 mut))) -> i32 "napi_create_object")
(def fault_napi_create_object ((env u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-object (call-leaf untag env) o))))

(extern-c real-name ((env u64) (text (ptr u8)) (n u64) (o (ptr u64 mut))) -> i32 "napi_create_string_latin1")
(def fault_napi_create_string_latin1 ((env u64) (text (ptr u8)) (n u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-name (call-leaf untag env) text n o))))

(extern-c real-buffer ((env u64) (n u64) (from u64) (copy (ptr u8 mut)) (o (ptr u64 mut))) -> i32 "napi_create_buffer_copy")
(def fault_napi_create_buffer_copy ((env u64) (n u64) (from u64) (copy (ptr u8 mut)) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-buffer (call-leaf untag env) n from copy o))))

(extern-c real-get ((env u64) (obj u64) (name (ptr u8)) (o (ptr u64 mut))) -> i32 "napi_get_named_property")
(def fault_napi_get_named_property ((env u64) (obj u64) (name (ptr u8)) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-get (call-leaf untag env) (call-leaf untag obj) name o))))

(extern-c real-set ((env u64) (obj u64) (name (ptr u8)) (v u64)) -> i32 "napi_set_named_property")
(def fault_napi_set_named_property ((env u64) (obj u64) (name (ptr u8)) (v u64)) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-set (call-leaf untag env) (call-leaf untag obj) name (call-leaf untag v))))

(extern-c real-throw ((env u64) (code u64) (msg (ptr u8))) -> i32 "napi_throw_error")
(def fault_napi_throw_error ((env u64) (code u64) (msg (ptr u8))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (real-throw (call-leaf untag env) code msg)))

(extern-c real-external ((env u64) (p u64) (finalize (c-fn ((env c-ptr) (p c-ptr) (hint c-ptr)) -> void)) (hint u64) (o (ptr u64 mut))) -> i32 "napi_create_external")
(def fault_napi_create_external ((env u64) (p u64) (finalize (c-fn ((env c-ptr) (p c-ptr) (hint c-ptr)) -> void)) (hint u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (return (call-leaf tag-slot o (real-external (call-leaf untag env) p finalize hint o))))

;; A handle's external gives NULL when NAPI_FAULT is n.
(extern-c real-handle ((env u64) (v u64) (o (ptr u64 mut))) -> i32 "napi_get_value_external")
(def fault_napi_get_value_external ((env u64) (v u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (if (= (call-leaf selected 110) 1) (progn (ptr-put-u64! o 0 0) (call-leaf hit) (return 0)))
  (return (real-handle (call-leaf untag env) (call-leaf untag v) o)))

(extern-c real-info ((env u64) (info u64) (n (ptr u64 mut)) (argv (ptr u64 mut)) (this u64) (data (ptr u64 mut))) -> i32 "napi_get_cb_info")
(def fault_napi_get_cb_info ((env u64) (info u64) (n (ptr u64 mut)) (argv (ptr u64 mut)) (this u64) (data (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (let ((room i64 (ptr-load-u64 n 0)) (rc i64 (real-info (call-leaf untag env) (call-leaf untag info) n argv this data)) (i i64 0))
    (while (< i room)
      (ptr-put-u64! argv i (call-leaf tag (ptr-load-u64 argv i)))
      (set! i (+ i 1)))
    (return rc)))

(extern-c real-call ((env u64) (recv u64) (f u64) (n u64) (argv (ptr u8)) (o (ptr u64 mut))) -> i32 "napi_call_function")
(def fault_napi_call_function ((env u64) (recv u64) (f u64) (n u64) (argv (ptr u64)) (o (ptr u64 mut))) -> i32
  (if (or (= (call-leaf failing) 1) (!= n 2)) (return 9))
  (local-buf args 16)
  (put-u64! args 0 (call-leaf untag (ptr-load-u64 argv 0)))
  (put-u64! args 8 (call-leaf untag (ptr-load-u64 argv 1)))
  (return (call-leaf tag-slot o (real-call (call-leaf untag env) (call-leaf untag recv) (call-leaf untag f) n args o))))

(extern-c real-define ((env u64) (exports u64) (n u64) (props (ptr u8))) -> i32 "napi_define_properties")
(def fault_napi_define_properties ((env u64) (exports u64) (n u64) (from (ptr u64))) -> i32
  (if (or (= (call-leaf failing) 1) (!= n 1)) (return 9))
  (local-buf d 64)
  (put-u64! d 0 (ptr-load-u64 from 0))
  (put-u64! d 8 (call-leaf untag (ptr-load-u64 from 1)))
  (put-u64! d 16 (ptr-load-u64 from 2))
  (put-u64! d 24 (ptr-load-u64 from 3))
  (put-u64! d 32 (ptr-load-u64 from 4))
  (put-u64! d 40 (call-leaf untag (ptr-load-u64 from 5)))
  (put-u64! d 48 (ptr-load-u64 from 6))
  (put-u64! d 56 (ptr-load-u64 from 7))
  (return (real-define (call-leaf untag env) (call-leaf untag exports) n d)))

;; Node must see no tag, and the addon none without one, so each method runs behind this one, which finds it in the function's
;; data word.
(struct-layout Method (f (c-fn ((env u64) (info u64)) -> u64)))
(def- method ((env u64) (info u64)) -> u64
  (let ((slot u64 0) (m c-ptr (null-ptr c-ptr)))
    (real-info env info 0 0 0 (slot-addr slot))
    (set! m slot)
    (let ((r u64 (call-fn-ptr (field-get Method f (ptr-cast m (ptr Method))) (call-leaf tag env) (call-leaf tag info))))
      (return (call-leaf untag r)))))
(extern-c real-calloc ((n u64) (size u64)) -> c-ptr "calloc")
(extern-c real-malloc ((size u64)) -> c-ptr "malloc")
(extern-c real-free ((p c-ptr)) -> void "free")
(extern-c real-function ((env u64) (name u64) (n u64) (f (c-fn ((env u64) (info u64)) -> u64)) (data c-ptr) (o (ptr u64 mut))) -> i32 "napi_create_function")
(def fault_napi_create_function ((env u64) (name u64) (n u64) (f (c-fn ((env u64) (info u64)) -> u64)) (data u64) (o (ptr u64 mut))) -> i32
  (if (= (call-leaf failing) 1) (return 9))
  (let ((m c-ptr (real-calloc 1 8)))
    (field-put! Method f (ptr-cast m (ptr Method mut)) f)
    (return (call-leaf tag-slot o (real-function (call-leaf untag env) name n (leaf-addr method) m o)))))

(extern-c real-key ((key (ptr u8 mut))) -> i32 "uv_key_create")
(def fault_uv_key_create ((key (ptr u8 mut))) -> i32
  (if (= (call-leaf failing) 1) (return -12))
  (call-leaf count-keys 1)
  (if (= (call-leaf selected 119) 1) (sleep 100))
  (let ((rc i64 (real-key key)))
    (call-leaf count-made)
    (call-leaf report-keys)
    (return rc)))
(extern-c sleep ((ms u32)) -> void "uv_sleep")
(extern-c real-key-set ((key (ptr u8 mut)) (value u64)) -> void "uv_key_set")
(def fault_uv_key_set ((key (ptr u8 mut)) (value u64)) -> void
  (if (= (call-leaf none-made) 1) (call-leaf count-keys 24))
  (real-key-set key value)
  (return))

;; Registration. Node loads addons under a lock, so only a function called later can register one in several threads at once.
(extern-c real-attach ((env u64) (exports u64)) -> u64 "am_napi_attach")
(def- attach-later ((env u64) (info u64)) -> u64
  (let ((exports u64 0))
    (real-object env (slot-addr exports))
    (return (call-leaf untag (real-attach (call-leaf tag env) (call-leaf tag exports))))))
(def fault_am_napi_attach ((env u64) (exports u64)) -> u64
  (if (= (call-leaf selected 119) 0) (return (call-leaf untag (real-attach (call-leaf tag env) (call-leaf tag exports)))))
  (let ((later u64 0))
    (real-function env 0 0 (leaf-addr attach-later) 0 (slot-addr later))
    (return later)))

;; The allocator. The addon follows these addresses, so they have no tag.
(def fault_calloc ((n u64) (size u64)) -> c-ptr
  (if (= (call-leaf failing-alloc) 1) (return 0))
  (call-leaf count-blocks 1)
  (return (real-calloc n size)))

(def fault_malloc ((size u64)) -> c-ptr
  (if (= (call-leaf failing-alloc) 1) (return 0))
  (call-leaf count-blocks 1)
  (return (real-malloc size)))

(def fault_free ((p c-ptr)) -> void
  (if (ptr-null? p) (return))
  (call-leaf count-blocks -1)
  (real-free p)
  (return))

;; The engine, the iOS host and the mock UIKit.
(extern-c real-create ((policy u32)) -> u64 "am_app_create")
(def fault_am_app_create ((policy u32)) -> u64
  (if (= (call-leaf failing) 1) (return 0))
  (call-leaf count-apps 1)
  (return (call-leaf tag (real-create policy))))

(extern-c real-destroy ((app u64)) -> void "am_app_destroy")
(def fault_am_app_destroy ((app u64)) -> void
  (real-destroy (call-leaf untag app))
  (call-leaf count-apps -1)
  (return))

(extern-c real-register ((app u64) (vt u64)) -> i32 "am_app_register_aot")
(def fault_am_app_register_aot ((app u64) (vt u64)) -> i32
  (if (= (call-leaf failing) 1) (return -7))
  (return (real-register (call-leaf untag app) vt)))

(extern-c real-step ((app u64) (p u64) (n u64) (patch (ptr u8 mut)) (meas (ptr u8 mut))) -> i32 "am_app_step")
(def fault_am_app_step ((app u64) (p u64) (n u64) (patch (ptr u8 mut)) (meas (ptr u8 mut))) -> i32
  (return (real-step (call-leaf untag app) p n patch meas)))

(extern-c real-provide ((app u64) (token u64) (p u64) (n u64) (patch (ptr u8 mut)) (meas (ptr u8 mut))) -> i32 "am_app_provide_measures")
(def fault_am_app_provide_measures ((app u64) (token u64) (p u64) (n u64) (patch (ptr u8 mut)) (meas (ptr u8 mut))) -> i32
  (return (real-provide (call-leaf untag app) token p n patch meas)))

(extern-c real-abort ((app u64) (token u64) (why u32)) -> i32 "am_app_abort")
(def fault_am_app_abort ((app u64) (token u64) (why u32)) -> i32
  (return (real-abort (call-leaf untag app) token why)))

(extern-c real-commit ((app u64) (token u64)) -> i32 "am_app_commit")
(def fault_am_app_commit ((app u64) (token u64)) -> i32
  (return (real-commit (call-leaf untag app) token)))

(extern-c real-epoch ((app u64)) -> u32 "am_app_committed_view_epoch")
(def fault_am_app_committed_view_epoch ((app u64)) -> u32
  (return (real-epoch (call-leaf untag app))))

(extern-c real-frame ((app u64)) -> u32 "am_app_committed_frame_seq")
(def fault_am_app_committed_frame_seq ((app u64)) -> u32
  (return (real-frame (call-leaf untag app))))

(extern-c real-stats ((app u64) (o (ptr u8 mut))) -> void "am_app_get_stats")
(def fault_am_app_get_stats ((app u64) (o (ptr u8 mut))) -> void
  (real-stats (call-leaf untag app) o)
  (return))

(extern-c real-open () -> u64 "am_ios_mock_open")
(def fault_am_ios_mock_open () -> u64
  (if (= (call-leaf failing) 1) (return 0))
  (return (call-leaf new-host (real-open))))

(extern-c real-close ((mock u64)) -> void "am_ios_mock_close")
(def fault_am_ios_mock_close ((mock u64)) -> void
  (real-close (call-leaf untag mock))
  (call-leaf count-hosts -1)
  (return))

(extern-c real-host ((mask u32) (ops u64) (mock u64)) -> u64 "am_ios_host_create")
(def fault_am_ios_host_create ((mask u32) (ops u64) (mock u64)) -> u64
  (if (= (call-leaf failing) 1) (return 0))
  (return (call-leaf new-host (real-host mask ops (call-leaf untag mock)))))

(extern-c real-apply ((host u64) (patch u64) (reset (ptr u8 mut))) -> i32 "am_ios_host_apply_patch")
(def fault_am_ios_host_apply_patch ((host u64) (patch u64) (reset (ptr u8 mut))) -> i32
  (let ((rc i64 (real-apply (call-leaf untag host) patch reset)))
    (if (= (call-leaf selected 114) 1) (ptr-put-u8! reset 0 1))
    (return rc)))

(extern-c real-host-destroy ((host u64)) -> void "am_ios_host_destroy")
(def fault_am_ios_host_destroy ((host u64)) -> void
  (real-host-destroy (call-leaf untag host))
  (call-leaf count-hosts -1)
  (return))
