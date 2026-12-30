;;; tests/touch/c11/app_symbols.als -- Strong functions an app may own under the names of shared or retired engine helpers.
;;; Each answer is wrong for the engine, so a link that lets one replace the engine's helper fails its contract tests.

;; Accepts every byte string, valid UTF-8 or not.
(def am_utf8_valid ((s i64) (n i64)) -> i64 (return 1))

;; Leaves the digest state alone.

;; Finds no object. The engine resolves values in its hidden leaf, so this name is the app's alone.
(def am_val_obj ((ctx i64) (v i64) (tag i64)) -> i64 (return 0))

;; Admits every event.
(def am_profile_event_admitted ((profile i64) (ev i64)) -> i64 (return 1))

;; Binds every event.
(def am_profile_event_bindable ((profile i64) (view i64) (ev i64)) -> i64 (return 1))

;; Invents a property default.
(def am_prop_i32_default ((prop i64)) -> i64 (return 7))
