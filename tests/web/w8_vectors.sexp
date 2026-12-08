;;; tests/web/w8_vectors.sexp -- Shared Wave 8 formal verification & runtime conformance vectors
;;; Single source of truth for:
;;;   1. Generated kernel-checked `vec_<n>` theorems + `#print axioms vec_<n>` in
;;;      `bench/verify/web/AlienWebWave8Safety.lean` (rendered by `bench/verify/rv_w8_vectors.aln`,
;;;      verified byte-for-byte on `make verify-wave8` and `gen-w8-vectors.aln --check`).
;;;   2. Pure runtime conformance suites across W8-M1..W8-M5.

(w8-vectors
  ;; W8-M1 LivePatchSafety (vec_1 .. vec_8)
  (vec 1 w1-attr-ok (() div 0 "class" "card") t)
  (vec 2 w1-attr-ok (() div 0 "onClick" "alert(1)") nil)
  (vec 3 w1-attr-ok (() div 0 "data-lv-click" "go") nil)
  (vec 4 w1-attr-ok (() a 1 "href" "/home") t)
  (vec 5 w1-attr-ok (() a 1 "href" "javascript:alert(1)") nil)
  (vec 6 w1-attr-ok (("data-lv-click") button 2 "data-lv-click" "save") t)
  (vec 7 w1-child-ok (table tr) nil)
  (vec 8 w1-child-ok (p figcaption) nil)

  ;; W8-M2 AuthReplaySafety (vec_9 .. vec_16)
  (vec 9 w2-a1 (t passkey 1 t nil) 2)
  (vec 10 w2-a1 (t passkey 1 t t) 1)
  (vec 11 w2-a1 (t password 0 nil nil) 1)
  (vec 12 w2-pair-ok (passkey 7 nil nil passkey 7 t nil) nil)
  (vec 13 w2-pair-ok (passkey 7 nil nil passkey 8 t nil) t)
  (vec 14 w2-pair-ok (passkey 7 t t passkey 8 t nil) nil)
  (vec 15 w2-pair-ok (passkey 7 t t totp 0 nil nil) t)
  (vec 16 w2-totp-accept (t 5 6 85) t)

  ;; W8-M3 AdminDisclosureSafety (vec_17 .. vec_24)
  (vec 17 w3-admin-status (0 "precond") 412)
  (vec 18 w3-admin-status (1 "missing") 403)
  (vec 19 w3-admin-status (2 "unique:email") 409)
  (vec 20 w3-admin-status (2 "expired pk=1") 403)
  (vec 21 w3-gate (1 1 t 2) t)
  (vec 22 w3-gate (1 1 nil 2) nil)
  (vec 23 w3-gate (1 1 t 0) nil)
  (vec 24 w3-gate (1 2 t 1) nil)

  ;; W8-M4 ClientRedirectSafety (vec_25 .. vec_32)
  (vec 25 w4-redirect (https 1 get 0 5 302 http 1 t) 402)
  (vec 26 w4-redirect (https 1 delete 0 5 302 https 2 t) 401)
  (vec 27 w4-redirect (https 1 post 0 5 307 https 2 t) 401)
  (vec 28 w4-redirect (https 1 get 0 5 302 https 2 t) 200)
  (vec 29 w4-redirect (https 1 get 5 5 302 https 1 t) 403)
  (vec 30 w4-redirect (https 1 get 0 5 302 https 2 nil) 400)
  (vec 31 w4-breaker-admit (1 50 10) nil)
  (vec 32 w4-breaker-admit (1 50 50) t)

  ;; W8-M5 BrotliStreamSafety (vec_33 .. vec_44)
  (vec 33 w5-limits-valid (1024 4096 22 1048576 8) t)
  (vec 34 w5-limits-valid (1024 4096 30 1048576 8) nil)
  (vec 35 w5-limits-valid (1024 4096 22 1048577 8) nil)
  (vec 36 w5-stream-decide (t t nil nil nil nil) t)
  (vec 37 w5-stream-decide (nil t nil nil nil nil) nil)
  (vec 38 w5-stream-decide (t t t nil nil nil) nil)
  (vec 39 w5-cpush-empty (nil) t)
  (vec 40 w5-cfinish-twice () t)
  (vec 41 w5-limits-valid (1024 67108864 22 1048576 0) t)
  (vec 42 w5-limits-valid (1024 67108865 22 1048576 8) nil)
  (vec 43 w5-limits-valid (1024 4096 22 1048576 64) t)
  (vec 44 w5-limits-valid (1024 4096 22 1048576 65) nil))
