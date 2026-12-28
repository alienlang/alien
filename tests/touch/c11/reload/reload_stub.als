;;; tests/touch/c11/reload/reload_stub.als -- Lets a test link am_reload_auth_s.als for its HMAC leaves without the runtime.

;; Refuse every reload.
(def am_reload_s_plain ((app (ptr u8 mut)) (ambc (ptr u8)) (n i64) (vp (ptr u8)) (vp_len i64) (patch (ptr u8 mut))
                        (measure (ptr u8 mut))) -> i64
  (return -1))
