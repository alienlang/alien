;;; Build-dependent iOS function table. Addresses are resolved by their public C names.
;;; The build helper selects the VM-only prefix for release and the null table for AOT-only.

(extern-c same ((a (ptr u8)) (b (ptr u8))) -> i32 "strcmp")
(extern-data load_bytecode "am_ios_host_load_bytecode")
(const-cstr load_name "am_ios_host_load_bytecode")

;; Bytecode loading exists in dev and release VM builds, but never in AOT-only builds.
(def- vm_fn ((name (ptr u8))) -> i64
  (if (= (same name load_name) 0) (return (extern-addr load_bytecode)))
  (return 0))

;;; Development-only rows begin here.
(extern-data hot_reload "am_ios_host_hot_reload")
(extern-data hot_reload_diff "am_ios_host_hot_reload_diff")
(extern-data hot_reload_auth "am_ios_host_hot_reload_authenticated")
(extern-data tape_start "am_ios_host_tape_start")
(extern-data tape_stop "am_ios_host_tape_stop")
(extern-data tape_count "am_ios_host_tape_count")
(extern-data tape_recording "am_ios_host_tape_recording")
(extern-data tape_replay "am_ios_host_tape_replay_reload")
(const-cstr reload_name "am_ios_host_hot_reload")
(const-cstr diff_name "am_ios_host_hot_reload_diff")
(const-cstr auth_name "am_ios_host_hot_reload_authenticated")
(const-cstr start_name "am_ios_host_tape_start")
(const-cstr stop_name "am_ios_host_tape_stop")
(const-cstr count_name "am_ios_host_tape_count")
(const-cstr recording_name "am_ios_host_tape_recording")
(const-cstr replay_name "am_ios_host_tape_replay_reload")

;; Unknown names remain null so am_t_fn can fall back to its core table.
(def am_t_ios_mode_fn ((name (ptr u8))) -> i64
  (if (= (same name reload_name) 0) (return (extern-addr hot_reload)))
  (if (= (same name diff_name) 0) (return (extern-addr hot_reload_diff)))
  (if (= (same name auth_name) 0) (return (extern-addr hot_reload_auth)))
  (if (= (same name start_name) 0) (return (extern-addr tape_start)))
  (if (= (same name stop_name) 0) (return (extern-addr tape_stop)))
  (if (= (same name count_name) 0) (return (extern-addr tape_count)))
  (if (= (same name recording_name) 0) (return (extern-addr tape_recording)))
  (if (= (same name replay_name) 0) (return (extern-addr tape_replay)))
  (return (call-leaf vm_fn name)))
