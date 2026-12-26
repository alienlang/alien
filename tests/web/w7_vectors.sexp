;;; tests/web/w7_vectors.sexp -- Shared Wave 7 formal verification & runtime conformance vectors
;;; Single source of truth for:
;;;   1. Generated kernel-checked `vec_<n>` theorems in `bench/verify/web/AlienWebWave7Safety.lean`
;;;      (rendered by `bench/verify/rv_w7_vectors.aln`, verified byte-for-byte on `make verify-wave7`).
;;;   2. Runtime conformance suite `tests/web/w7_conformance_test.aln`.

(w7-vectors
  ;; =========================================================================
  ;; W7-M1: BreachCompressionSoundness (BREACH floor, Vary, AE, HEAD, decode)
  ;; =========================================================================
  (vec 1 w1-eligible
       (public 64 4096 t nil nil nil nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 2 w1-eligible
       (public 64 4096 nil t nil nil nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 3 w1-eligible
       (optin 64 4096 nil t nil nil nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 4 w1-eligible
       (public 64 4096 nil nil nil t nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 5 w1-eligible
       (public 64 4096 nil nil nil nil t nil nil nil get nil nil nil t 1024)
       nil)
  (vec 6 w1-eligible
       (public 64 4096 nil nil nil nil nil nil nil t get nil nil nil t 1024)
       t)
  (vec 7 w1-eligible
       (optin 64 4096 nil nil nil nil nil nil nil t get nil nil nil t 1024)
       nil)
  (vec 8 w1-eligible
       (optin 64 4096 nil nil nil nil nil t nil nil get nil nil nil t 1024)
       t)
  (vec 9 w1-eligible
       (public 64 4096 nil nil nil nil nil nil nil nil get nil t nil t 1024)
       nil)
  (vec 10 w1-eligible
       (public 64 4096 nil nil nil nil nil nil nil nil head-body nil nil nil t 1024)
       t)
  (vec 11 w1-eligible
       (public 64 4096 nil nil nil nil nil nil nil nil head-bodyless nil nil nil t 1024)
       nil)
  (vec 12 w1-prefix-match ("/public" "/public-admin") nil)
  (vec 13 w1-prefix-match ("/public" "/public/docs") t)
  (vec 14 w1-vary-merge (("Origin" "*") ("Accept-Encoding")) ("*"))
  (vec 15 w1-vary-merge (("Origin" "accept-encoding" "ORIGIN") ("Accept-Encoding")) ("Origin" "accept-encoding"))
  (vec 16 w1-ae-negotiate (((gzip 1000) (gzip 0)) none (gzip) nil) identity)
  (vec 17 w1-ae-negotiate (((identity 0)) none (gzip) nil) identity)
  (vec 18 w1-ae-negotiate (((gzip 1000) (br 1000) (zstd 1000)) none (gzip zstd br) nil) br)
  (vec 19 w1-head-select (never t head-bodyless t absent (tags ((nil "t1"))) nil nil weaken nil) (304 t nil))
  (vec 20 w1-head-select (never t head-bodyless nil absent star nil nil weaken nil) (200 nil nil))
  (vec 21 w1-head-select (never t get nil absent star nil nil weaken nil) (304 nil nil))
  (vec 22 w1-head-select (never nil head-bodyless t absent (tags ((nil "t1"))) nil nil weaken nil) (200 nil nil))
  (vec 23 w1-head-select (public nil head-bodyless t absent (tags ((nil "t1"))) nil nil variant-hash nil) (200 nil nil))
  (vec 24 w1-head-select (public nil get t absent star t nil weaken nil) (200 t t))
  (vec 25 w1-head-select (public nil get t (tags ((nil "other"))) absent t nil weaken nil) (412 nil nil))
  (vec 26 w1-req-decode ((("gzip") ("gzip")) 100 200) 415)
  (vec 27 w1-req-decode ((("bogus")) 0 0) 415)
  (vec 28 w1-req-decode ((("gzip")) 0 0) 400)
  (vec 29 w1-req-decode ((("gzip")) 1025 200) 413)
  (vec 30 w1-req-decode ((("identity" "IDENTITY")) 100 100) 0)
  (vec 31 w1-req-decode ((("gzip")) 100 500) 200)

  ;; =========================================================================
  ;; W7-M2: GcraRateLimitSoundness (GCRA, fixnum bounds, table, domination)
  ;; =========================================================================
  (vec 32 w2-gcra (1000 3 0 1000 1) 2000)
  (vec 33 w2-gcra (1000 3 3000 1000 2) -2)
  (vec 34 w2-gcra (1 1 0 1 2) -1)
  (vec 35 w2-idle-eq (100 3 0 500 2) t)
  (vec 36 w2-gcra (100 2 0 576460752303423487 1) 576460752303423587)
  (vec 37 w2-gcra (100 2 0 576460752303423488 1) -1)
  (vec 38 w2-reclaim-other-tenant (1000) (nil 1))
  (vec 39 w2-spray-live (1000) (some 1500))
  (vec 40 w2-shard-dom (100 50 80 120) t)
  (vec 41 w2-shard-caps (2 1 10) (1 1))
  (vec 42 w2-shard-caps (10 4 50) (1 1))
  (vec 43 w2-rate-key-distinct ("a" "bc" "p" "ab" "c" "p") t)
  (vec 44 w2-empty-peer (network-first nil "" t) key-anonymous)

  ;; =========================================================================
  ;; W7-M3: BoundedCacheEvictionSoundness (S3-FIFO, ghosts, key codec, cond)
  ;; =========================================================================
  (vec 45 w3-s3fifo-round1 () (2 1 0))
  (vec 46 w3-small-shard-ghost (0 32) 0)
  (vec 47 w3-small-shard-ghost (4 32) 1)
  (vec 48 w3-cache-put-get (65 1000 100 100) 2)
  (vec 49 w3-cache-put-get (32 0 100 100) 3)
  (vec 50 w3-cache-put-get (32 1000 -1 100) 4)
  (vec 51 w3-cache-put-get (32 1000 100 100) 0)
  (vec 52 w3-cache-put-get (32 1 100 2000000) 1)
  (vec 53 w3-cache-purge-get (nil) 1)
  (vec 54 w3-cache-purge-get (t) 0)
  (vec 55 w3-key-roundtrip ("" "" "") t)
  (vec 56 w3-key-roundtrip ("t:1" "ns:2" "k:3") t)
  (vec 57 w3-key-distinct ("a" "bc" "d" "ab" "c" "d") t)
  (vec 58 w3-key-decode-bad ("01:a0:0:") t)
  (vec 59 w3-key-decode-bad ("1:a1:b1:cx") t)
  (vec 60 w3-cond-eval (get absent (tags ((t "v1"))) (present (some (nil "v1")))) not-modified)
  (vec 61 w3-cond-eval (other absent (tags ((t "v1"))) (present (some (nil "v1")))) precondition-failed)
  (vec 62 w3-cond-eval (get (tags ((nil "v2"))) (tags ((nil "v1"))) (present (some (nil "v1")))) precondition-failed)
  (vec 63 w3-write-plan (seq-pk absent malformed absent) (reject 400))
  (vec 64 w3-write-plan (seq-pk absent absent absent) (reject 404))
  (vec 65 w3-write-plan ((caller-pk 2) (tags ((nil "t1"))) absent (row 7 (some (nil "t1")))) (write (row-tag "t1")))
  (vec 66 w3-write-err-status (precond-failed) 412)
  (vec 67 w3-write-err-status (conflict) 409)
  (vec 68 w3-write-err-status (not-found) 404)

  ;; =========================================================================
  ;; W7-M4: OpenApiSecretExclusionSoundness (secret filter, audit, auth, ops)
  ;; =========================================================================
  (vec 69 w4-secret-excluded
       ((("id" pub nil nil) ("email" priv t t) ("password_hash" secret t t)) "password_hash")
       t)
  (vec 70 w4-audit-extra
       ((("User" (("password_hash" secret nil nil)))) (("Leak" ("Password_Hash") ())))
       nil)
  (vec 71 w4-audit-extra
       ((("User" (("password_hash" secret nil nil)))) (("Safe" ("display_name") ())))
       t)
  (vec 72 w4-resp-ref-audit
       ((("User" (("id" pub nil nil) ("email" priv t t))))
        (("Wrapper" ("inner") ("Helper")) ("Helper" ("u") ("UserUpdate")))
        ("Wrapper"))
       nil)
  (vec 73 w4-schema-names-ok
       ((("Post" (("id" pub nil nil))) ("PostCreate" (("id" pub nil nil)))) ())
       nil)
  (vec 74 w4-schema-names-ok
       ((("User" (("id" pub nil nil)))) (("user" ("x") ())))
       nil)
  (vec 75 w4-patch-put-op-ids ("Posts_update") ("Posts_update_patch" "Posts_update_put"))
  (vec 76 w4-auth-view (t ("h1") "h1" h-get bearer) none)
  (vec 77 w4-auth-view (t ("h1") "h1" h-post session) none)
  (vec 78 w4-auth-view (t ("h1") "h1" h-get session) (some auth-public))
  (vec 79 w4-shape-media-ok (nil h-get 204 "application/json" (json-object "User")) nil)
  (vec 80 w4-shape-media-ok (nil h-head 200 "text/plain" text) nil)
  (vec 81 w4-shape-media-ok (nil h-get 204 "" shape-none) t)
  (vec 82 w4-shape-media-ok (t h-get 200 "Text/HTML; charset=utf-8" html) t)

  ;; =========================================================================
  ;; Appended W7-M3 coverage: maxEntries/maxBytes eviction bounds and ghosts
  ;; too big for the ghost reserve (see vecs 83-88).
  ;; =========================================================================
  ;; Two puts into an initially empty cache. 83 hits only the count cap,
  ;; 84 hits only the byte cap, and 85 hits neither.
  (vec 83 w3-cache-evict-bounds (1 32) (1 216))
  (vec 84 w3-cache-evict-bounds (4 2000) (1 2184) kernel)
  (vec 85 w3-cache-evict-bounds (4 32) (2 264))
  (vec 86 w3-ghost-too-big (4096 465) 0 kernel)
  (vec 87 w3-ghost-too-big (4096 464) 1 kernel)
  (vec 88 w3-ghost-too-big (8192 465) 1 kernel)

  ;; =========================================================================
  ;; Appended W7-M1 coverage: proxyAuth (Tier 1 floor) and ccNoStore (Tier 2)
  ;; eligibility, which the original w1-eligible vectors did not isolate.
  ;; =========================================================================
  (vec 89 w1-eligible
       (public 64 4096 nil nil t nil nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 90 w1-eligible
       (optin 64 4096 nil nil t nil nil nil nil nil get nil nil nil t 1024)
       nil)
  (vec 91 w1-eligible
       (public 64 4096 nil nil nil nil nil nil t nil get nil nil nil t 1024)
       nil)
  (vec 92 w1-eligible
       (optin 64 4096 nil nil nil nil nil nil t nil get nil nil nil t 1024)
       t)

  ;; Replacing, partially evicting with a busy result, and trimming ghosts.
  (vec 93 w3-cache-busy-trace () t)
  (vec 94 w3-cache-ghost-trim () t))
