;;; What am_reload_auth_s.als calls when a request is good: a reload that notes its arguments in the patch envelope, which
;;; is 64 bytes of the driver here, and returns AM_STATUS_PATCH_PENDING.

;; Count the calls at 0, then store the app, the AMBC and its size, the viewport events and theirs, and the other envelope.
(def am_reload_s_plain ((app i64) (ambc i64) (n i64) (vp i64) (vp_len i64) (patch (ptr i64 mut)) (measure i64)) -> i64
  (ptr-put-i64! patch 0 (+ (ptr-load-i64 patch 0) 1))
  (ptr-put-i64! patch 1 app)
  (ptr-put-i64! patch 2 ambc)
  (ptr-put-i64! patch 3 n)
  (ptr-put-i64! patch 4 vp)
  (ptr-put-i64! patch 5 vp_len)
  (ptr-put-i64! patch 6 measure)
  (return 2))
