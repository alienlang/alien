;;; bench/touch/napi/am_napi_register.als -- The two symbols that Node looks up in the addon, the only ones it exports.

(extern-c attach ((env c-ptr) (exports c-ptr)) -> c-ptr "am_napi_attach")

;; The C addon relied on Node's default, which is 8.
(def node_api_module_get_api_version_v1 () -> i32 (return 8))

;; Fill the exports; returns 0 when an exception is pending.
(def napi_register_module_v1 ((env c-ptr) (exports c-ptr)) -> c-ptr
  (return (attach env exports)))
