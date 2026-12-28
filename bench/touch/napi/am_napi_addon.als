;;; bench/touch/napi/am_napi_addon.als -- The Node addon of the JS boundary benchmark (Arms 4 and 5), without a runtime.
;;;
;;; js_boundary_bench.js builds real JS VNode objects, serializes them and calls in here, and the shared C11 engine lays
;;; them out, reconciles them and encodes the patch. No bytecode runs. The patch hashes equal those of bench_engine.
;;;
;;; Every entry point checks its argument count, its handle and the type of each Buffer before it uses them. Tokens are
;;; BigInts, so none loses precision, and a turn whose reply can't be built is aborted, so no token is left pending. The
;;; texts of the errors are those of the C addon this replaces.
;;;
;;; A handle is an external around 14 words: the engine app, the iOS host, the mock UIKit that the host calls, the app's vtable
;;; and its schema. Host and mock are 0 until the first patch and after releaseHost. The mock is ext/touch/ios/ios_mock_lib.aln,
;;; the one the native arm runs too. napi_build.aln compares the records, constants and function types here with the C headers.
;;;
;;; Each error text goes straight to throw-error, because --verify-ir lets no constant reach C through another leaf.

;; Node-API. Every call returns a napi_status, and 0 is napi_ok.
(extern-c cb-info ((env c-ptr) (info c-ptr) (argc (ptr u8 mut)) (argv (ptr u8 mut)) (this c-ptr) (data c-ptr)) -> i32 "napi_get_cb_info")
(extern-c get-external ((env c-ptr) (value c-ptr) (out (ptr u8 mut))) -> i32 "napi_get_value_external")
(extern-c get-bigint ((env c-ptr) (value c-ptr) (out (ptr u8 mut)) (lossless (ptr u8 mut))) -> i32 "napi_get_value_bigint_uint64")
(extern-c make-number ((env c-ptr) (value i64) (out (ptr u8 mut))) -> i32 "napi_create_int64")
(extern-c throw-error ((env c-ptr) (code c-ptr) (msg (ptr u8))) -> i32 "napi_throw_error")
(extern-c buf-info ((env c-ptr) (value c-ptr) (data (ptr u8 mut)) (len (ptr u8 mut))) -> i32 "napi_get_buffer_info")
(extern-c is-buffer ((env c-ptr) (value c-ptr) (out (ptr u8 mut))) -> i32 "napi_is_buffer")
(extern-c typeof ((env c-ptr) (value c-ptr) (out (ptr u8 mut))) -> i32 "napi_typeof")
(extern-c get-property ((env c-ptr) (obj c-ptr) (name (ptr u8)) (out (ptr u8 mut))) -> i32 "napi_get_named_property")
(extern-c set-property ((env c-ptr) (obj c-ptr) (name (ptr u8)) (value c-ptr)) -> i32 "napi_set_named_property")
(extern-c get-u32 ((env c-ptr) (value c-ptr) (out (ptr u8 mut))) -> i32 "napi_get_value_uint32")
(extern-c get-bool ((env c-ptr) (value c-ptr) (out (ptr u8 mut))) -> i32 "napi_get_value_bool")
(extern-c make-u32 ((env c-ptr) (value u32) (out (ptr u8 mut))) -> i32 "napi_create_uint32")
(extern-c make-i32 ((env c-ptr) (value i32) (out (ptr u8 mut))) -> i32 "napi_create_int32")
(extern-c make-bigint ((env c-ptr) (value u64) (out (ptr u8 mut))) -> i32 "napi_create_bigint_uint64")
(extern-c make-object ((env c-ptr) (out (ptr u8 mut))) -> i32 "napi_create_object")
(extern-c make-buffer ((env c-ptr) (n u64) (in c-ptr) (copy (ptr u8 mut)) (out (ptr u8 mut))) -> i32 "napi_create_buffer_copy")
(extern-c get-undefined ((env c-ptr) (out (ptr u8 mut))) -> i32 "napi_get_undefined")
(extern-c call-js ((env c-ptr) (recv c-ptr) (fn c-ptr) (n u64) (argv (ptr u8)) (out (ptr u8 mut))) -> i32 "napi_call_function")
(extern-c make-external ((env c-ptr) (data c-ptr) (finalize (c-fn ((env c-ptr) (data c-ptr) (hint c-ptr)) -> void)) (hint c-ptr) (out (ptr u8 mut))) -> i32 "napi_create_external")
(extern-c make-name ((env c-ptr) (text (ptr u8)) (n u64) (out (ptr u8 mut))) -> i32 "napi_create_string_latin1")
(extern-c make-function ((env c-ptr) (name c-ptr) (n u64) (fn (c-fn ((env c-ptr) (info c-ptr)) -> c-ptr)) (data c-ptr) (out (ptr u8 mut))) -> i32 "napi_create_function")
(extern-c define-properties ((env c-ptr) (obj c-ptr) (n u64) (props (ptr u8))) -> i32 "napi_define_properties")

;; Thread-local storage from the libuv that Node carries. The value is an address, which key-get gives as a number: from a call
;; that returns a pointer, --verify-ir must expect the address of the key itself.
(extern-c key-create ((key (ptr u8 mut))) -> i32 "uv_key_create")
(extern-c key-get ((key (ptr u8 mut))) -> u64 "uv_key_get")
(extern-c key-set ((key (ptr u8 mut)) (value (ptr u8))) -> void "uv_key_set")

;; The engine, the mock host, and the addon's other modules. create-host gives its address as a number for the same reason.
(extern-c app-commit ((app c-ptr) (token u64)) -> i32 "am_app_commit")
(extern-c create-app ((policy u32)) -> c-ptr "am_app_create")
(extern-c destroy-app ((app c-ptr)) -> void "am_app_destroy")
(extern-c register-aot ((app c-ptr) (vt c-ptr)) -> i32 "am_app_register_aot")
(extern-c step ((app c-ptr) (data c-ptr) (len u64) (p (ptr u8 mut)) (m (ptr u8 mut))) -> i32 "am_app_step")
(extern-c provide ((app c-ptr) (token u64) (data c-ptr) (len u64) (p (ptr u8 mut)) (m (ptr u8 mut))) -> i32 "am_app_provide_measures")
(extern-c abort-turn ((app c-ptr) (token u64) (reason u32)) -> i32 "am_app_abort")
(extern-c app-stats ((app c-ptr) (out (ptr u8 mut))) -> void "am_app_get_stats")
(extern-c app-epoch ((app c-ptr)) -> u32 "am_app_committed_view_epoch")
(extern-c app-frame ((app c-ptr)) -> u32 "am_app_committed_frame_seq")
(extern-c mock-open () -> c-ptr "am_ios_mock_open")
(extern-c mock-ops ((ops (ptr u8 mut))) -> void "am_ios_mock_ops")
(extern-c mock-close ((mock c-ptr)) -> void "am_ios_mock_close")
(extern-c create-host ((mask u32) (ops (ptr u8)) (mock c-ptr)) -> u64 "am_ios_host_create")
(extern-c destroy-host ((host c-ptr)) -> void "am_ios_host_destroy")
(extern-c apply-patch ((host c-ptr) (patch (ptr u8)) (reset (ptr u8 mut))) -> i32 "am_ios_host_apply_patch")
(extern-c decode-tree ((work (ptr u8 mut)) (work-n i64) (err (ptr u8 mut)) (err-n i64) (ctx c-ptr) (data c-ptr) (len u64) (out (ptr u64 mut))) -> i64 "am_napi_decode")
(extern-c mk-pair ((ctx c-ptr) (car u64) (cdr u64) (err (ptr u8 mut))) -> u64 "am_rt_mk_pair")

;; Error texts from napi_leaf_s.als.
(extern-c argc-msg ((out (ptr u8 mut)) (cap i64) (fn (ptr u8)) (fn-len i64) (want i64) (got i64)) -> i64 "napi_argc_msg")
(extern-c buffer-msg ((out (ptr u8 mut)) (cap i64) (arg (ptr u8)) (n i64)) -> i64 "napi_buffer_msg")
(extern-c apply-msg ((out (ptr u8 mut)) (cap i64) (rc i64) (reset i64)) -> i64 "napi_apply_msg")

(extern-c alloc ((count u64) (size u64)) -> c-ptr "calloc")
(extern-c release ((p c-ptr)) -> void "free")
(extern-c yield () -> i32 "sched_yield")

(const-cstr cb-info-error "napi_get_cb_info(env, info, &argc, argv, NULL, NULL)")
(const-cstr null-handle "commit: null handle")
(const-cstr bigint-error "napi_get_value_bigint_uint64(env, argv[1], &tok, &lossless)")
(const-cstr lossy-token "commit: pendingToken BigInt not lossless")
(const-cstr make-number-error "napi_create_int64(env, (int64_t)rc, &out)")
(const-cstr policy-key "hostPolicy")
(const-cstr lazy-key "hasLazyList")
(const-cstr oom "OOM")
(const-cstr failed-create "am_app_create failed")
(const-cstr failed-aot "am_app_register_aot failed")
(const-cstr failed-external "napi_create_external failed")
(const-cstr failed-host "am_ios_host_create")
(const-cstr tls-failure "uv_key_create failed")
(const-cstr define-error "napi_define_properties(env, exports, sizeof(props) / sizeof(props[0]), props)")
(const-cstr patch-key "patch")
(const-cstr ammq-key "ammq")
(const-cstr status-key "status")
(const-cstr pending-key "pendingToken")
(const-cstr round-key "round")
(const-cstr gen-key "measureEnvGen")
(const-cstr create-env-error "napi_create_object(envelope)")
(const-cstr number-status-error "napi_create_int64(status)")
(const-cstr set-status-error "set envelope.status")
(const-cstr create-token-error "napi_create_bigint_uint64(pendingToken)")
(const-cstr create-measure-token-error "napi_create_bigint_uint64(measure pendingToken)")
(const-cstr set-token-error "set pendingToken")
(const-cstr patch-copy-error "napi_create_buffer_copy(patch)")
(const-cstr patch-set-error "set patch")
(const-cstr ammq-copy-error "napi_create_buffer_copy(ammq)")
(const-cstr ammq-set-error "set ammq")
(const-cstr create-round-error "create round")
(const-cstr set-round-error "set round")
(const-cstr create-gen-error "create measureEnvGen")
(const-cstr set-gen-error "set measureEnvGen")
(const-cstr buf-step-ev-error "napi_get_buffer_info(env, argv[1], &ev_data, &ev_len)")
(const-cstr buf-step-tree-error "napi_get_buffer_info(env, argv[2], &tr_data, &tr_len)")
(const-cstr buf-meas-error "napi_get_buffer_info(env, argv[2], &data, &len)")
(const-cstr buf-patch-error "napi_get_buffer_info(env, argv[1], &data, &len)")
(const-cstr meas-lossy "provideMeasuresJs: pendingToken BigInt not lossless")
(const-cstr patch-too-big "applyPatch: patch exceeds AM_PATCH_BUF_BYTES")
(const-cstr gen-error "napi_get_value_uint32(env, argv[2], &measure_env_gen)")
(const-cstr step_js_tree-nil "stepJsTree: null handle")
(const-cstr provide_measures_js-nil "provideMeasuresJs: null handle")
(const-cstr apply_patch-nil "applyPatch: null handle")
(const-cstr release_host-nil "releaseHost: null handle")
(const-cstr stats-obj-error "napi_create_object(env, &out)")
(const-cstr stats-state-key "stateBytesCopied")
(const-cstr stats-state-create "napi_create_uint32(env, (uint32_t)(stats.state_bytes_copied), &v)")
(const-cstr stats-state-set "napi_set_named_property(env, out, \"stateBytesCopied\", v)")
(const-cstr stats-tree-key "treeBytesCopied")
(const-cstr stats-tree-create "napi_create_uint32(env, (uint32_t)(stats.tree_bytes_copied), &v)")
(const-cstr stats-tree-set "napi_set_named_property(env, out, \"treeBytesCopied\", v)")
(const-cstr stats-peak-key "frameArenaPeak")
(const-cstr stats-peak-create "napi_create_uint32(env, (uint32_t)(stats.frame_arena_peak), &v)")
(const-cstr stats-peak-set "napi_set_named_property(env, out, \"frameArenaPeak\", v)")
(const-cstr stats-bytes-key "lastPatchBytes")
(const-cstr stats-bytes-create "napi_create_uint32(env, (uint32_t)(stats.last_patch_bytes), &v)")
(const-cstr stats-bytes-set "napi_set_named_property(env, out, \"lastPatchBytes\", v)")
(const-cstr stats-ops-key "lastPatchOps")
(const-cstr stats-ops-create "napi_create_uint32(env, (uint32_t)(stats.last_patch_ops), &v)")
(const-cstr stats-ops-set "napi_set_named_property(env, out, \"lastPatchOps\", v)")
(const-cstr stats-nil "stats: null handle")
(const-cstr committed_view_epoch-error "napi_create_uint32(env, am_app_committed_view_epoch(h->app), &v)")
(const-cstr committed_view_epoch-nil "committedViewEpoch: null handle")
(const-cstr committed_frame_seq-error "napi_create_uint32(env, am_app_committed_frame_seq(h->app), &v)")
(const-cstr committed_frame_seq-nil "committedFrameSeq: null handle")

;; Throw for a wrong argument count of commit. Out of line, as in the C addon.
(def- commit-argc ((env c-ptr) (argc u64)) -> void
  (local-buf msg 96)
  (argc-msg msg 96 (bytes "commit") 6 2 argc)
  (throw-error env 0 msg)
  (return))

;; commit(handle, token) -> the engine's status. The clock covers this call, so it reuses its output slots.
(def- fn_commit ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf scratch 8)
  (local-buf argv 16)
  (put-u64! scratch 0 2)
  (if (!= (cb-info env info scratch argv 0 0) 0)
    (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 scratch 0) 2) (progn (call-leaf commit-argc env (load-u64 scratch 0)) (return 0)))
  (let ((arg c-ptr (null-ptr c-ptr)))
    (set! arg (load-u64 argv 0))
    (if (!= (get-external env arg scratch) 0)
      (progn (throw-error env 0 null-handle) (return 0))))
  (let ((handle c-ptr (null-ptr c-ptr)) (arg c-ptr (null-ptr c-ptr)))
    (set! handle (load-u64 scratch 0))
    (set! arg (load-u64 argv 8))
    (if (ptr-null? handle) (progn (throw-error env 0 null-handle) (return 0)))
    (if (!= (get-bigint env arg scratch argv) 0)
      (progn (throw-error env 0 bigint-error) (return 0)))
    (if (= (at argv 0) 0) (progn (throw-error env 0 lossy-token) (return 0)))
    (let ((app c-ptr (null-ptr c-ptr)))
      (set! app (ptr-load-u64 (ptr-cast handle (ptr u64 mut)) 0))
      (if (!= (make-number env (app-commit app (load-u64 scratch 0)) scratch) 0)
        (progn (throw-error env 0 make-number-error) (return 0)))))
  (return (load-u64 scratch 0)))

;; One libuv key for the image, with a value for each Node thread. The first load makes it, and it stays, because on ELF targets
;; napi_build.aln links the image so that it is never unloaded. `key-state` is 0 without a key, 1 while a thread makes it and 2 with one.
(static-buf active-key 8 :align 8)
(static-u32 key-state 0 :atomic)

;; Make the key unless there is one; returns 0 when libuv has none left.
(def- make-key () -> i64
  (while (!= (static-atomic-load-acq key-state) 2)
    (if (= (static-atomic-cas! key-state 0 1) 0)
      (progn
        (if (!= (key-create active-key) 0)
          (progn (static-atomic-store-rel! key-state 0) (return 0)))
        (static-atomic-store-rel! key-state 2))
      (yield)))
  (return 1))

;; True when `value` is a Buffer. Node must not be asked for the address of anything else.
(def- buffer-p ((env c-ptr) (value c-ptr)) -> i64
  (local-buf flag 1)
  (if (= (is-buffer env value flag) 0) (return (at flag 0)))
  (return 0))

;; Close the host, then the mock UIKit it calls. The next applyPatch makes new ones.
(def- release-host ((h (ptr u64 mut))) -> i64
  (let ((host c-ptr (null-ptr c-ptr)) (mock c-ptr (null-ptr c-ptr)))
    (set! host (ptr-load-u64 h 1))
    (set! mock (ptr-load-u64 h 2))
    (if (not (ptr-null? host)) (destroy-host host))
    (if (not (ptr-null? mock)) (mock-close mock)))
  (ptr-put-u64! h 1 0)
  (ptr-put-u64! h 2 0)
  (return 0))

;; Free all that a handle owns. Zero words mark what a failed create didn't make.
(def- destroy-handle ((raw c-ptr)) -> void
  (if (ptr-null? raw) (return))
  (let ((h (ptr u64 mut) (ptr-cast raw (ptr u64 mut))) (app c-ptr (null-ptr c-ptr)))
    (call-leaf release-host h)
    (set! app (ptr-load-u64 h 0))
    (if (not (ptr-null? app)) (destroy-app app))
    (release raw))
  (return))

;; Node finalizes an external only after its last JS reference is gone.
(def- handle_finalize ((env c-ptr) (raw c-ptr) (hint c-ptr)) -> void
  (call-leaf destroy-handle raw)
  (return))

;; An external that did not supply a handle is not dereferenced.
(def- unwrap ((env c-ptr) (value c-ptr)) -> c-ptr
  (local-buf raw 8)
  (if (!= (get-external env value raw) 0) (return 0))
  (return (load-u64 raw 0)))

;; The AOT app's state is the encoded integer zero, unchanged by events.
(def- js_aot_init ((ctx c-ptr) (out (ptr u64 mut))) -> i32
  (ptr-put-u64! out 0 0)
  (return 0))

;; The update pair has the unchanged state and no effects (AM_NIL is 1).
(def- js_aot_update ((ctx c-ptr) (state u64) (event u64) (out (ptr u64 mut))) -> i32
  (local-buf err 4)
  (ptr-put-u64! out 0 (mk-pair ctx state 1 err))
  (return (load-i32 err 0)))

;; Decode one tree; returns 0 or -1.
(def- decode ((ctx c-ptr) (data c-ptr) (n u64) (out (ptr u64 mut))) -> i32
  (local-buf work 192)
  (local-buf err 4)
  (return (decode-tree work 192 err 4 ctx data n out)))

;; TLS contains a non-escaping borrow of the active synchronous step's arguments.
(def- js_aot_view ((ctx c-ptr) (state u64) (out (ptr u64 mut))) -> i32
  (let ((active c-ptr (null-ptr c-ptr)))
    (set! active (key-get active-key))
    (if (ptr-null? active) (return -1))
    (let ((a (ptr u64) (ptr-cast active (ptr u64))) (data c-ptr (null-ptr c-ptr)))
      (set! data (ptr-load-u64 a 2))
      (return (call-leaf decode ctx data (ptr-load-u64 a 3) out)))))

;; Call the active JS renderer, verify its Buffer, then decode its single row.
(def- js_aot_render_row ((ctx c-ptr) (state u64) (lid i64) (idx i64) (out (ptr u64 mut))) -> i32
  (let ((active c-ptr (null-ptr c-ptr)))
    (set! active (key-get active-key))
    (if (ptr-null? active) (return -1))
    (let ((a (ptr u64) (ptr-cast active (ptr u64)))
          (env c-ptr (null-ptr c-ptr)) (fun c-ptr (null-ptr c-ptr))
          (recv c-ptr (null-ptr c-ptr)) (res c-ptr (null-ptr c-ptr)) (data c-ptr (null-ptr c-ptr)))
      (set! fun (ptr-load-u64 a 1))
      (if (ptr-null? fun) (return -1))
      (set! env (ptr-load-u64 a 0))
      (local-buf arg 8)
      (local-buf argv 16)
      (if (!= (get-undefined env arg) 0) (return -1))
      (set! recv (load-u64 arg 0))
      (if (!= (make-i32 env (sar (shl lid 32) 32) arg) 0) (return -1))
      (put-u64! argv 0 (load-u64 arg 0))
      (if (!= (make-i32 env (sar (shl idx 32) 32) arg) 0) (return -1))
      (put-u64! argv 8 (load-u64 arg 0))
      (if (!= (call-js env recv fun 2 argv arg) 0) (return -1))
      (set! res (load-u64 arg 0))
      (if (or (!= (is-buffer env res argv) 0) (= (at argv 0) 0)) (return -1))
      (if (!= (buf-info env res arg argv) 0) (return -1))
      (set! data (load-u64 arg 0))
      (return (call-leaf decode ctx data (load-u64 argv 0) out)))))

;; The callbacks of the app, as the engine's AmAotVTable: ABI version 1, cap mask 0, and the first 8 bytes of the SHA-256 of the
;; schema, which is the I59 type and which the engine checks again.
(struct-layout Vtable
  (version u32) (caps u32) (hash u64) (schema c-ptr) (schema_len u32) (pad u32)
  (init (c-fn ((ctx c-ptr) (out (ptr u64 mut))) -> i32))
  (update (c-fn ((ctx c-ptr) (state u64) (event u64) (out (ptr u64 mut))) -> i32))
  (view (c-fn ((ctx c-ptr) (state u64) (out (ptr u64 mut))) -> i32))
  (row (c-fn ((ctx c-ptr) (state u64) (lid i64) (idx i64) (out (ptr u64 mut))) -> i32))
  (migrate u64))

;; Write the vtable into words 3 to 11 of the handle `raw` and its schema after that, and return the vtable's address. The engine
;; keeps the pointer as long as the app, and the handle outlives the app. Without a lazy list there is no row callback.
(def- fill-vtable ((raw c-ptr) (lazy i64)) -> c-ptr
  (let ((at c-ptr (null-ptr c-ptr)) (schema c-ptr (null-ptr c-ptr)))
    (set! at (+ (ptr-addr raw) 24))
    (set! schema (+ (ptr-addr raw) 96))
    (ptr-put-u64! (ptr-cast raw (ptr u64 mut)) 12 0x20000)
    (let ((v (ptr Vtable mut) (ptr-cast at (ptr Vtable mut))))
      (field-put! Vtable version v 1)
      (field-put! Vtable hash v 0x6d40efdf487ad265)
      (field-put! Vtable schema v schema)
      (field-put! Vtable schema_len v 3)
      (field-put! Vtable init v (leaf-addr js_aot_init))
      (field-put! Vtable update v (leaf-addr js_aot_update))
      (field-put! Vtable view v (leaf-addr js_aot_view))
      (if (!= lazy 0) (field-put! Vtable row v (leaf-addr js_aot_render_row))))
    (return at)))

;; createJsTreeApp({hostPolicy, hasLazyList}) -> handle. Options of another type count as absent.
(def- fn_create_js_tree_app ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 8)
  (put-u64! argc 0 1)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 1)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "createJsTreeApp") 15 1 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((obj c-ptr (null-ptr c-ptr)) (value c-ptr (null-ptr c-ptr)))
    (set! obj (load-u64 argv 0))
    (local-buf out 8)
    (local-buf kind 4)
    (local-buf policy 4)
    (local-buf lazy 1)
    (if (= (get-property env obj policy-key out) 0)
      (progn
        (set! value (load-u64 out 0))
        (if (and (= (typeof env value kind) 0) (= (load-u32 kind 0) 3)) (get-u32 env value policy))))
    (if (= (get-property env obj lazy-key out) 0)
      (progn
        (set! value (load-u64 out 0))
        (if (and (= (typeof env value kind) 0) (= (load-u32 kind 0) 2)) (get-bool env value lazy))))
    (let ((raw c-ptr (alloc 1 112)))
      (if (ptr-null? raw) (progn (throw-error env 0 oom) (return 0)))
      (let ((app c-ptr (create-app (load-u32 policy 0))) (vt c-ptr (call-leaf fill-vtable raw (at lazy 0))))
        (if (ptr-null? app)
          (progn (call-leaf destroy-handle raw) (throw-error env 0 failed-create) (return 0)))
        (ptr-put-u64! (ptr-cast raw (ptr u64 mut)) 0 (ptr-addr app))
        (if (!= (register-aot app vt) 0)
          (progn (call-leaf destroy-handle raw) (throw-error env 0 failed-aot) (return 0))))
      (if (!= (make-external env raw (leaf-addr handle_finalize) 0 out) 0)
        (progn (call-leaf destroy-handle raw) (throw-error env 0 failed-external) (return 0)))
      (return (load-u64 out 0)))))

;; A reply that can't be built must not leave its turn pending: discard the token of status `rc` before throwing to JS.
(def- drop-turn ((app c-ptr) (rc i64) (token u64)) -> void
  (if (or (= rc 1) (= rc 2)) (abort-turn app token 1))
  (return))

;; Build the reply of a turn with status `rc`, its properties in the order of the C addon and its token as an unsigned BigInt.
;; Status 2 has a patch and status 1 a batch of `round` to measure, both of `n` bytes at `data`.
(def- envelope ((env c-ptr) (app c-ptr) (rc i64) (token u64) (gen u64) (data c-ptr) (n u64) (round u64)) -> c-ptr
  (let ((obj c-ptr (null-ptr c-ptr)) (val c-ptr (null-ptr c-ptr)))
    (local-buf out 8)
    (if (!= (make-object env out) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 create-env-error) (return 0)))
    (set! obj (load-u64 out 0))
    (if (!= (make-number env rc out) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 number-status-error) (return 0)))
    (set! val (load-u64 out 0))
    (if (!= (set-property env obj status-key val) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 set-status-error) (return 0)))
    (if (and (!= rc 1) (!= rc 2)) (return obj))
    (if (!= (make-bigint env token out) 0)
      (if (= rc 1)
        (progn (call-leaf drop-turn app rc token) (throw-error env 0 create-measure-token-error) (return 0))
        (progn (call-leaf drop-turn app rc token) (throw-error env 0 create-token-error) (return 0))))
    (set! val (load-u64 out 0))
    (if (!= (set-property env obj pending-key val) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 set-token-error) (return 0)))
    (local-buf copy 8)
    (if (= rc 2)
      (progn
        (if (!= (make-buffer env n data copy out) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 patch-copy-error) (return 0)))
        (set! val (load-u64 out 0))
        (if (!= (set-property env obj patch-key val) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 patch-set-error) (return 0))))
      (progn
        (if (!= (make-u32 env round out) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 create-round-error) (return 0)))
        (set! val (load-u64 out 0))
        (if (!= (set-property env obj round-key val) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 set-round-error) (return 0)))))
    (if (!= (make-u32 env gen out) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 create-gen-error) (return 0)))
    (set! val (load-u64 out 0))
    (if (!= (set-property env obj gen-key val) 0) (progn (call-leaf drop-turn app rc token) (throw-error env 0 set-gen-error) (return 0)))
    (if (= rc 1)
      (progn
        (if (!= (make-buffer env n data copy out) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 ammq-copy-error) (return 0)))
        (set! val (load-u64 out 0))
        (if (!= (set-property env obj ammq-key val) 0)
          (progn (call-leaf drop-turn app rc token) (throw-error env 0 ammq-set-error) (return 0)))))
    (return obj)))

;; Lend `turn` to the callbacks of this thread, and take it back. Leaves of their own, so that run-turn never keeps the address of
;; the key in the frame whose address it lends, which --verify-ir refuses.
(def- lend ((turn (slice u8))) -> void
  (key-set active-key turn)
  (return))
(def- unlend () -> void
  (key-set active-key 0)
  (return))

;; Run the engine under a thread-local borrow only until the synchronous call returns.
;; Like the C addon, a turn that a row renderer starts clears the outer turn's activation, so its later rows fail.
(def- run-turn ((env c-ptr) (app c-ptr) (op i64) (token u64) (data c-ptr) (len u64)
                (tree c-ptr) (tree-len u64) (row c-ptr)) -> c-ptr
  (local-buf active 32)
  (local-buf kind 4)
  (put-u64! active 0 (ptr-addr env))
  (typeof env row kind)
  (if (= (load-u32 kind 0) 7) (put-u64! active 8 (ptr-addr row)))
  (put-u64! active 16 (ptr-addr tree))
  (put-u64! active 24 tree-len)
  (local-buf patch 72)
  (local-buf meas 32)
  (call-leaf lend active)
  (let ((rc i64 (if (= op 0) (step app data len patch meas) (provide app token data len patch meas)))
        (reply c-ptr (null-ptr c-ptr)))
    (call-leaf unlend)
    (cond
      ((= rc 2)
       (set! reply (load-u64 patch 16))
       (return (call-leaf envelope env app 2 (load-u64 patch 0) (load-u32 patch 12) reply (load-u32 patch 24) 0)))
      ((= rc 1)
       (set! reply (load-u64 meas 16))
       (return (call-leaf envelope env app 1 (load-u64 meas 0) (load-u32 meas 8) reply (load-u32 meas 24) (load-u16 meas 12)))))
    (return (call-leaf envelope env app rc 0 0 0 0 0))))

;; stepJsTree(handle, eventBuffer, treeBuffer, rowRenderer or null) -> envelope.
(def- fn_step_js_tree ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 32)
  (put-u64! argc 0 4)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 4)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "stepJsTree") 10 4 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 argv 0))
    (let ((raw c-ptr (null-ptr c-ptr)) (app c-ptr (null-ptr c-ptr)))
      (set! raw (call-leaf unwrap env value))
      (if (ptr-null? raw) (progn (throw-error env 0 step_js_tree-nil) (return 0)))
      (set! app (ptr-load-u64 (ptr-cast raw (ptr u64)) 0))
      (let ((e c-ptr (null-ptr c-ptr)) (tval c-ptr (null-ptr c-ptr)) (row c-ptr (null-ptr c-ptr)))
        (set! e (load-u64 argv 8))
        (set! tval (load-u64 argv 16))
        (set! row (load-u64 argv 24))
        (if (= (call-leaf buffer-p env e) 0)
          (progn
            (local-buf msg 96)
            (buffer-msg msg 96 (bytes "stepJsTree amev") 15)
            (throw-error env 0 msg)
            (return 0)))
        (if (= (call-leaf buffer-p env tval) 0)
          (progn
            (local-buf msg 96)
            (buffer-msg msg 96 (bytes "stepJsTree treeBuf") 18)
            (throw-error env 0 msg)
            (return 0)))
        (local-buf ep 8) (local-buf en 8) (local-buf tp 8) (local-buf tn 8)
        (if (!= (buf-info env e ep en) 0) (progn (throw-error env 0 buf-step-ev-error) (return 0)))
        (if (!= (buf-info env tval tp tn) 0) (progn (throw-error env 0 buf-step-tree-error) (return 0)))
        (set! e (load-u64 ep 0))
        (set! tval (load-u64 tp 0))
        (return (call-leaf run-turn env app 0 0 e (load-u64 en 0) tval (load-u64 tn 0) row))))))

;; provideMeasuresJs(handle, token, replyBuffer, rowRenderer or null) -> envelope.
(def- fn_provide_measures_js ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 32)
  (put-u64! argc 0 4)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 4)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "provideMeasuresJs") 17 4 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 argv 0))
    (let ((raw c-ptr (null-ptr c-ptr)) (app c-ptr (null-ptr c-ptr)))
      (set! raw (call-leaf unwrap env value))
      (if (ptr-null? raw) (progn (throw-error env 0 provide_measures_js-nil) (return 0)))
      (set! app (ptr-load-u64 (ptr-cast raw (ptr u64)) 0))
      (let ((v c-ptr (null-ptr c-ptr)) (row c-ptr (null-ptr c-ptr)))
        (set! v (load-u64 argv 8))
        (local-buf token 8) (local-buf lossless 1)
        (if (!= (get-bigint env v token lossless) 0) (progn (throw-error env 0 bigint-error) (return 0)))
        (if (= (at lossless 0) 0) (progn (throw-error env 0 meas-lossy) (return 0)))
        (set! v (load-u64 argv 16))
        (if (= (call-leaf buffer-p env v) 0)
          (progn
            (local-buf msg 96)
            (buffer-msg msg 96 (bytes "ammr") 4)
            (throw-error env 0 msg)
            (return 0)))
        (local-buf p 8) (local-buf n 8)
        (if (!= (buf-info env v p n) 0) (progn (throw-error env 0 buf-meas-error) (return 0)))
        (set! v (load-u64 p 0))
        (set! row (load-u64 argv 24))
        (return (call-leaf run-turn env app 1 (load-u64 token 0) v (load-u64 n 0) 0 0 row))))))

;; Make the mock UIKit and the iOS host over it, which copies the callback table. Returns 0 and keeps neither on failure.
(def- open-host ((h (ptr u64 mut))) -> c-ptr
  (local-buf ops 136)
  (mock-ops ops)
  (let ((mock c-ptr (mock-open)) (host c-ptr (null-ptr c-ptr)))
    (if (ptr-null? mock) (return 0))
    (ptr-put-u64! h 2 (ptr-addr mock))
    (set! host (create-host 0 ops mock))
    (ptr-put-u64! h 1 (ptr-addr host))
    (if (ptr-null? host) (progn (call-leaf release-host h) (return 0)))
    (return host)))

;; applyPatch(handle, patchBuffer, measureEnvGen) -> 0. The first call makes the iOS host and its mock UIKit, which keep the
;; shadow tree until releaseHost or the end of the handle. Any failure or requested reset throws.
(def- fn_apply_patch ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 24)
  (put-u64! argc 0 3)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 3)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "applyPatch") 10 3 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 argv 0))
    (let ((raw c-ptr (null-ptr c-ptr)))
      (set! raw (call-leaf unwrap env value))
      (if (ptr-null? raw) (progn (throw-error env 0 apply_patch-nil) (return 0)))
      (let ((v c-ptr (null-ptr c-ptr)))
        (set! v (load-u64 argv 8))
        (if (= (call-leaf buffer-p env v) 0)
          (progn
            (local-buf msg 96)
            (buffer-msg msg 96 (bytes "patch") 5)
            (throw-error env 0 msg)
            (return 0)))
        (local-buf p 8) (local-buf n 8) (local-buf gen 4)
        (if (!= (buf-info env v p n) 0) (progn (throw-error env 0 buf-patch-error) (return 0)))
        (if (u> (load-u64 n 0) 4194304) (progn (throw-error env 0 patch-too-big) (return 0)))
        (set! v (load-u64 argv 16))
        (if (!= (get-u32 env v gen) 0) (progn (throw-error env 0 gen-error) (return 0)))
        (let ((h (ptr u64 mut) (ptr-cast raw (ptr u64 mut))) (host c-ptr (null-ptr c-ptr)))
          (set! host (ptr-load-u64 h 1))
          (if (ptr-null? host)
            (progn
              (set! host (call-leaf open-host h))
              (if (ptr-null? host) (progn (throw-error env 0 failed-host) (return 0)))))
          (local-buf patch 72) (local-buf reset 1)
          (put-u64! patch 16 (load-u64 p 0))
          (put-u32! patch 24 (load-u64 n 0))
          (put-u32! patch 12 (load-u32 gen 0))
          (let ((rc i64 (apply-patch host patch reset)))
            (if (or (!= rc 0) (!= (at reset 0) 0))
              (progn
                (local-buf msg 96)
                (apply-msg msg 96 rc (at reset 0))
                (progn (throw-error env 0 msg) (return 0))))
            (if (!= (make-number env rc p) 0) (progn (throw-error env 0 make-number-error) (return 0)))
            (return (load-u64 p 0))))))))

;; releaseHost(handle). A run calls it when it ends, because a thread holds at most 62 mocks and V8 may not finalize the
;; handles of a synchronous benchmark before it returns.
(def- fn_release_host ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 8)
  (put-u64! argc 0 1)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 1)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "releaseHost") 11 1 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)) (raw c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 argv 0))
    (set! raw (call-leaf unwrap env value))
    (if (ptr-null? raw) (progn (throw-error env 0 release_host-nil) (return 0)))
    (call-leaf release-host (ptr-cast raw (ptr u64 mut))))
  (return 0))

;; stats(handle) -> the engine's counters for the last committed frame.
(def- fn_stats ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf argc 8)
  (local-buf argv 8)
  (put-u64! argc 0 1)
  (if (!= (cb-info env info argc argv 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 argc 0) 1)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "stats") 5 1 (load-u64 argc 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 argv 0))
    (let ((raw c-ptr (null-ptr c-ptr)) (app c-ptr (null-ptr c-ptr)))
      (set! raw (call-leaf unwrap env value))
      (if (ptr-null? raw) (progn (throw-error env 0 stats-nil) (return 0)))
      (set! app (ptr-load-u64 (ptr-cast raw (ptr u64)) 0))
      (local-buf stats 32)
      (local-buf out 8)
      (app-stats app stats)
      (if (!= (make-object env out) 0) (progn (throw-error env 0 stats-obj-error) (return 0)))
      (let ((obj c-ptr (null-ptr c-ptr)))
        (set! obj (load-u64 out 0))
        (if (!= (make-u32 env (load-u32 stats 0) out) 0) (progn (throw-error env 0 stats-state-create) (return 0)))
        (set! value (load-u64 out 0))
        (if (!= (set-property env obj stats-state-key value) 0) (progn (throw-error env 0 stats-state-set) (return 0)))
        (if (!= (make-u32 env (load-u32 stats 4) out) 0) (progn (throw-error env 0 stats-tree-create) (return 0)))
        (set! value (load-u64 out 0))
        (if (!= (set-property env obj stats-tree-key value) 0) (progn (throw-error env 0 stats-tree-set) (return 0)))
        (if (!= (make-u32 env (load-u32 stats 8) out) 0) (progn (throw-error env 0 stats-peak-create) (return 0)))
        (set! value (load-u64 out 0))
        (if (!= (set-property env obj stats-peak-key value) 0) (progn (throw-error env 0 stats-peak-set) (return 0)))
        (if (!= (make-u32 env (load-u32 stats 12) out) 0) (progn (throw-error env 0 stats-bytes-create) (return 0)))
        (set! value (load-u64 out 0))
        (if (!= (set-property env obj stats-bytes-key value) 0) (progn (throw-error env 0 stats-bytes-set) (return 0)))
        (if (!= (make-u32 env (load-u32 stats 16) out) 0) (progn (throw-error env 0 stats-ops-create) (return 0)))
        (set! value (load-u64 out 0))
        (if (!= (set-property env obj stats-ops-key value) 0) (progn (throw-error env 0 stats-ops-set) (return 0)))
        (return obj)))))

;; committedViewEpoch(handle) -> u32.
(def- fn_committed_view_epoch ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf count 8)
  (local-buf slot 8)
  (put-u64! count 0 1)
  (if (!= (cb-info env info count slot 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 count 0) 1)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "committedViewEpoch") 18 1 (load-u64 count 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)) (app c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 slot 0))
    (if (!= (get-external env value slot) 0) (progn (throw-error env 0 committed_view_epoch-nil) (return 0)))
    (set! value (load-u64 slot 0))
    (if (ptr-null? value) (progn (throw-error env 0 committed_view_epoch-nil) (return 0)))
    (set! app (ptr-load-u64 (ptr-cast value (ptr u64)) 0))
    (if (!= (make-u32 env (app-epoch app) slot) 0) (progn (throw-error env 0 committed_view_epoch-error) (return 0)))
    (return (load-u64 slot 0))))

;; committedFrameSeq(handle) -> u32.
(def- fn_committed_frame_seq ((env c-ptr) (info c-ptr)) -> c-ptr
  (local-buf count 8)
  (local-buf slot 8)
  (put-u64! count 0 1)
  (if (!= (cb-info env info count slot 0 0) 0) (progn (throw-error env 0 cb-info-error) (return 0)))
  (if (!= (load-u64 count 0) 1)
    (progn
      (local-buf msg 96)
      (argc-msg msg 96 (bytes "committedFrameSeq") 17 1 (load-u64 count 0))
      (throw-error env 0 msg)
      (return 0)))
  (let ((value c-ptr (null-ptr c-ptr)) (app c-ptr (null-ptr c-ptr)))
    (set! value (load-u64 slot 0))
    (if (!= (get-external env value slot) 0) (progn (throw-error env 0 committed_frame_seq-nil) (return 0)))
    (set! value (load-u64 slot 0))
    (if (ptr-null? value) (progn (throw-error env 0 committed_frame_seq-nil) (return 0)))
    (set! app (ptr-load-u64 (ptr-cast value (ptr u64)) 0))
    (if (!= (make-u32 env (app-frame app) slot) 0) (progn (throw-error env 0 committed_frame_seq-error) (return 0)))
    (return (load-u64 slot 0))))

;; Give `exports` one method. All attributes are 0, so JavaScript can't replace, list or delete it.
(def- publish ((env c-ptr) (exports c-ptr) (name u64) (fun u64)) -> i64
  (local-buf descriptor 64)
  (put-u64! descriptor 8 name)
  (put-u64! descriptor 40 fun)
  (return (if (= (define-properties env exports 1 descriptor) 0) 1 0)))

;; Fill the exports of one environment, which happens again in each worker and each time that JavaScript loads the file. Returns
;; `exports`, or 0 after a throw. The key comes first: a method that JavaScript can reach must have it.
(def am_napi_attach ((env c-ptr) (exports c-ptr)) -> c-ptr
  (local-buf name 8)
  (local-buf fun 8)
  (if (= (call-leaf make-key) 0) (progn (throw-error env 0 tls-failure) (return 0)))
  (if (or
        (!= (make-name env (bytes "createJsTreeApp") 15 name) 0) (!= (make-function env 0 0 (leaf-addr fn_create_js_tree_app) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "stepJsTree") 10 name) 0) (!= (make-function env 0 0 (leaf-addr fn_step_js_tree) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "provideMeasuresJs") 17 name) 0) (!= (make-function env 0 0 (leaf-addr fn_provide_measures_js) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "commit") 6 name) 0) (!= (make-function env 0 0 (leaf-addr fn_commit) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "applyPatch") 10 name) 0) (!= (make-function env 0 0 (leaf-addr fn_apply_patch) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "releaseHost") 11 name) 0) (!= (make-function env 0 0 (leaf-addr fn_release_host) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "stats") 5 name) 0) (!= (make-function env 0 0 (leaf-addr fn_stats) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "committedViewEpoch") 18 name) 0) (!= (make-function env 0 0 (leaf-addr fn_committed_view_epoch) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0)
        (!= (make-name env (bytes "committedFrameSeq") 17 name) 0) (!= (make-function env 0 0 (leaf-addr fn_committed_frame_seq) 0 fun) 0)
        (= (call-leaf publish env exports (load-u64 name 0) (load-u64 fun 0)) 0))
    (progn (throw-error env 0 define-error) (return 0)))
  (return exports))
