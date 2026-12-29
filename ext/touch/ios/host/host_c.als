;;; ext/touch/ios/host/host_c.als -- Every C function that the UIKit host calls. Declare a new one here and nowhere else.
;;;
;;; - One C symbol has one signature in the whole host, because join_host.aln makes one source of all files.
;;; - A u32 or i32 argument outside its range traps. Mask a value that came from UIKit first.
;;; - A C bool result is an i32 whose upper bits are undefined: test (bit-and x 255). A bool argument must be 0 or 1.
;;; - The compiler rejects a call with two typed pointers of unknown origin if one is writable. Such a function takes i64 for the
;;;   pointers into our records. Opaque handles, such as an AmIosHost, are i64 too.

;; ---- Objective-C ----

;; Registers of all common methods. A method ignores those that it does not take. Other shapes: SendGetF and the like in host_rt.als.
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
(extern-c c_ivar ((c i64) (name (ptr u8))) -> i64 "class_getInstanceVariable")
(extern-c c_ivar_offset ((v i64)) -> i64 "ivar_getOffset")
(extern-c c_protocol ((name (ptr u8))) -> i64 "objc_getProtocol")
(extern-c c_alloc_protocol ((name (ptr u8))) -> i64 "objc_allocateProtocol")
(extern-c c_register_protocol ((p i64)) -> void "objc_registerProtocol")
(extern-c c_adopt ((c i64) (p i64)) -> i32 "class_addProtocol")
;; The lock of @synchronized: any object names one, and a thread that has it can take it again.
(extern-c c_sync_enter ((o i64)) -> i32 "objc_sync_enter")
(extern-c c_sync_exit ((o i64)) -> i32 "objc_sync_exit")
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

;; ---- Blocks and queues ----

(struct-layout Block (isa i64) (flags i64) (invoke i64) (descriptor i64) (context i64))
(extern-c c_block_copy ((b (ptr void))) -> i64 "_Block_copy")
(extern-c c_block_retain ((b i64)) -> i64 "objc_retainBlock")
(extern-c c_block_release ((b i64)) -> void "_Block_release")
(extern-c c_async_f ((queue i64) (context i64) (work (c-fn ((c i64)) -> i64))) -> void "dispatch_async_f")
(extern-c c_after_f ((when i64) (queue i64) (context i64) (work (c-fn ((c i64)) -> i64))) -> void "dispatch_after_f")
(extern-c c_time ((when i64) (delta i64)) -> i64 "dispatch_time")
(extern-c c_queue ((label (ptr u8)) (attr i64)) -> i64 "dispatch_queue_create")
(extern-c c_queue_attr ((attr i64) (qos u32) (priority i32)) -> i64 "dispatch_queue_attr_make_with_qos_class")

;; ---- The shell's @try wrappers, the only way to call a block that an app wrote ----

;; Create answers an autoreleased view, 0 if the block made none or threw. The others answer 1, or 0 if it threw.
(extern-c c_try_create ((b i64) (kind i64) (config i64) (parent i64) (emit i64)) -> i64 "am_host_try_create")
(extern-c c_try_update ((b i64) (view i64) (config i64)) -> i32 "am_host_try_update")
(extern-c c_try_destroy ((b i64) (view i64)) -> i32 "am_host_try_destroy")
(extern-c c_try_effect ((b i64) (id u32) (service i64) (body i64) (done i64)) -> i32 "am_host_try_effect")
;; Do not let an app's accessibility setter unwind through an Alien frame.
(extern-c c_label_setter () -> (c-fn ((view i64) (label i64)) -> i64) "am_host_label_setter")

;; ---- C library, Core Foundation and Core Graphics ----

(extern-c c_calloc ((n i64) (size i64)) -> i64 "calloc")
(extern-c c_realloc ((p i64) (size i64)) -> i64 "realloc")
(extern-c c_free ((p i64)) -> void "free")
(extern-c c_memcpy ((to i64) (from i64) (n i64)) -> i64 "memcpy")
(extern-c c_memmove ((to i64) (from i64) (n i64)) -> i64 "memmove")
(extern-c c_cos ((x f64)) -> f64 "cos")
(extern-c c_sin ((x f64)) -> f64 "sin")
;; A string at +1, 0 for bad UTF-8 or no memory. encoding is 134217984, UTF-8. external 1 drops a byte order mark.
(extern-c c_string ((alloc i64) (name (ptr u8)) (encoding u32)) -> i64 "CFStringCreateWithCString")
(extern-c c_string_bytes ((alloc i64) (s (slice u8)) (encoding u32) (external i32)) -> i64 "CFStringCreateWithBytes")
;; Each list of arguments of a variadic function is a declaration of its own.
(extern-c c_log ((format i64) (text i64)) -> void "NSLog" :variadic 1)
(extern-c c_log_number ((format i64) (text i64) (x i32)) -> void "NSLog" :variadic 1)
(extern-c c_image_width ((image i64)) -> i64 "CGImageGetWidth")
(extern-c c_image_height ((image i64)) -> i64 "CGImageGetHeight")
(extern-c c_reduce_motion () -> i32 "UIAccessibilityIsReduceMotionEnabled")
(extern-c c_main_thread () -> i32 "pthread_main_np")

;; ---- The touch engine ----

;; am_ios_reconciler.h, am_anim.h and lib/touch/am_core_leaf_s.aln document these calls. h is main-thread only.
;; anim_spring and anim_hero take a config of five doubles by address, as arm64 passes that struct: stiffness, damping, mass,
;; settle distance, settle speed. A handle is slot | generation << 16.
(extern-c e_app ((h i64)) -> i64 "am_ios_host_app")
(extern-c e_code_epoch ((a i64)) -> u32 "am_app_committed_code_epoch")
(extern-c e_view_epoch ((h i64)) -> u32 "am_ios_host_view_epoch")
(extern-c e_frame_seq ((h i64)) -> u32 "am_ios_host_frame_seq")
(extern-c e_create ((profile u32) (mask u32) (ops i64) (ctx i64) (cfg i64)) -> i64 "am_ios_host_create_with_config_profile")
(extern-c e_destroy ((h i64)) -> void "am_ios_host_destroy")
(extern-c e_register_aot ((h i64) (vtable i64)) -> i32 "am_ios_host_register_aot")
(extern-c e_bulk_update ((h i64)) -> i32 "am_ios_host_is_bulk_update")
(extern-c e_full_reset ((h i64)) -> i32 "am_ios_host_is_full_reset")
(extern-c e_send_viewport ((h i64) (w i32) (ht i32) (top i32) (bottom i32) (scale i32)) -> i32 "am_ios_host_send_viewport")
(extern-c e_send_viewport_reset ((h i64) (w i32) (ht i32) (top i32) (bottom i32) (scale i32)) -> i32
  "am_ios_host_send_viewport_reset")
(extern-c e_send_viewport_insets ((h i64) (w i32) (ht i32) (top i32) (bottom i32) (left i32) (right i32) (keyboard i32)
  (scale i32) (reset i32) (ms u32)) -> i32 "am_ios_host_send_viewport_insets")
(extern-c e_invalidate_measure ((h i64)) -> i32 "am_ios_host_invalidate_measure_env")
(extern-c e_send_scroll ((h i64) (id u32) (handler u32) (epoch u32) (incarnation i64) (gen u32) (jump u32) (sample u32) (y
  i64) (view_h i32) (velocity i32) (ms u32)) -> i32 "am_ios_host_send_scroll_provenance")
(extern-c e_scroll_state ((h i64) (id u32) (incarnation (ptr i64 mut)) (gen (ptr u32 mut)) (jump (ptr u32 mut)) (pending_y i64)
  (pending i64)) -> i32 "am_ios_host_get_scroll_state")
(extern-c e_send_text ((h i64) (id u32) (handler u32) (epoch u32) (rev u32) (text i64) (n u32) (ms u32)) -> i32
  "am_ios_host_send_text_change")
(extern-c e_send_toggle ((h i64) (id u32) (handler u32) (epoch u32) (on i32) (ms u32)) -> i32 "am_ios_host_send_toggle")
(extern-c e_send_dismiss ((h i64) (epoch u32) (depth u32) (ms u32)) -> i32 "am_ios_host_send_dismiss_modal")
(extern-c e_send_native ((h i64) (id u32) (handler u32) (epoch u32) (code i32) (a u32) (b i32) (text i64) (n u32) (ms u32))
  -> i32 "am_ios_host_send_native_event")
(extern-c e_send_result ((h i64) (effect u32) (status i32) (code_epoch u32) (detail i64) (n u32) (ms u32)) -> i32
  "am_ios_host_send_effect_result")
(extern-c e_send_gesture ((h i64) (event u32) (id u32) (handler u32) (epoch u32) (args (ptr u32)) (ms u32)) -> i32
  "am_ios_host_send_gesture")
(extern-c e_enqueue_link ((h i64) (route (slice u8))) -> i32 "am_ios_host_enqueue_deep_link")
(extern-c e_drain_link ((h i64) (ms u32)) -> i32 "am_ios_host_drain_deep_link")
(extern-c e_valid_image_uri ((uri (slice u8))) -> i32 "am_ios_valid_image_uri")
(extern-c e_valid_link_route ((route (slice u8))) -> i32 "am_ios_valid_deep_link_route")
(extern-c e_step_raw ((h i64) (event (ptr u8)) (n i64)) -> i32 "am_ios_host_step_raw")
(extern-c e_read_effects ((h i64) (out (ptr i64 mut)) (n (ptr u32 mut))) -> i32 "am_ios_host_read_effects")
(extern-c e_ack_effects ((h i64)) -> i32 "am_ios_host_ack_effects")
(extern-c e_apply_ambs ((h i64) (chunk i64) (n i64) (need_reset i64)) -> i32 "am_ios_host_apply_ambs_chunk")
(extern-c e_varlist_init ((h i64) (count u32) (height i32)) -> i32 "am_ios_host_varlist_init")
(extern-c e_varlist_set_height ((h i64) (index u32) (height i32) (anchor u32) (scroll i64) (view_h i64) (delta i64)
  (new_scroll i64)) -> i32 "am_ios_host_varlist_set_height_anchored")
(extern-c e_varlist_window ((h i64) (scroll i64) (view_h i64) (overscan u32) (out i64)) -> i32 "am_ios_host_varlist_window")
(extern-c e_sticky_header ((sections i64) (count i64) (scroll i64) (out i64)) -> i32 "am_ios_host_sticky_header")
(extern-c e_pull_step ((state i64) (event u32) (drag i64)) -> i64 "am_prim_pull_step")
(extern-c e_sheet_step ((state i64) (event u32) (y i64) (velocity i64) (view_h i64) (keyboard i64) (peek i64) (top i64)
  (dismiss i32)) -> i64 "am_prim_sheet_step")
(extern-c e_swipe_step ((state i64) (event u32) (travel i64) (row_w i64) (action_w i64)) -> i64 "am_prim_swipe_step")
;; Physics, from am_anim_abi.als. Each record comes with its size in bytes. A handle is slot | generation << 16.
(extern-c e_anim_init ((engine i64) (engine_n i64)) -> i64 "am_anim_s_init")
(extern-c e_anim_count ((engine i64) (engine_n i64)) -> i64 "am_anim_s_active_count")
(extern-c e_anim_cancel ((engine i64) (engine_n i64) (handle i64)) -> i64 "am_anim_s_cancel")
(extern-c e_anim_retarget ((engine i64) (engine_n i64) (handle i64) (target f64)) -> i64 "am_anim_s_spring_retarget")
(extern-c e_anim_tick ((engine i64) (engine_n i64) (us i64) (out (ptr AnimOut mut)) (out_n i64)) -> i64 "am_anim_s_tick")
(extern-c e_anim_spring ((engine i64) (engine_n i64) (id i64) (prop i64) (format i64) (pos f64) (vel f64) (target f64)
  (config (ptr f64)) (config_n i64)) -> i64 "am_anim_s_spring_start")
(extern-c e_anim_hero ((engine i64) (engine_n i64) (id i64) (from (ptr f32)) (from_n i64) (to (ptr f32)) (to_n i64) (progress f64)
  (vel f64) (target f64) (config i64) (config_n i64)) -> i64 "am_anim_s_hero_start")
(extern-c e_anim_hero_rect ((engine i64) (engine_n i64) (handle i64) (out (ptr f32 mut)) (out_n i64)) -> i64 "am_anim_s_hero_get_rect")
(extern-c e_anim_hero_eval ((from i64) (from_n i64) (to i64) (to_n i64) (progress f64) (out (ptr f32 mut)) (out_n i64)) -> i64
  "am_anim_s_hero_eval")

;; ---- The Typed Alien-S leaves that decide what the host does ----

;; am_uikit_leaf_s.aln and am_uikit_node_index.als document the arguments and are the source of the emitted C declarations.
;; i64 because of the pointer rule above: rec, hs, st and xf of anim_out, hs and st of anim_slot, w of list_state and list_window,
;; and the buffers of nsv_parse, which has more than six arguments.
(extern-c l_modal_tag ((ids (ptr u32)) (count i64)) -> i64 "am_ios_s_modal_tag")
(extern-c l_amev_write ((dst (slice u8 mut)) (str_b i64) (str_len i64) (hdr (ptr i64)) (rec (ptr i64))) -> i64
  "am_ios_s_amev_write")
(extern-c l_nsv_parse ((id_base i64) (id_len i64) (s_base i64) (s_len i64) (title_base i64) (title_len i64) (text_base i64)
  (text_len i64) (url_base i64) (url_len i64) (scratch_base i64) (scratch_len i64) (result i64)) -> i64 "am_nsv_parse")
(extern-c l_q4 ((x f64)) -> i64 "am_uikit_s_q4")
(extern-c l_weight_idx ((w i64)) -> i64 "am_uikit_s_weight_idx")
(extern-c l_rgba_dark ((rgba i64)) -> i64 "am_uikit_s_rgba_dark")
(extern-c l_utf8_clamp ((s_base (slice u8)) (max_bytes i64)) -> i64 "am_uikit_s_utf8_clamp")
(extern-c l_anim_dt_us ((ts f64) (last (ptr f64 mut))) -> i64 "am_uikit_s_anim_dt_us")
(extern-c l_anim_plan ((dur_ms i64) (curve i64) (flags i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_anim_plan")
(extern-c l_kb_inset ((view_w f64) (view_h f64) (kb_y f64) (kb_w f64) (kb_h f64)) -> f64 "am_uikit_s_kb_inset")
(extern-c l_scroll_offset ((y i64) (base i64) (parked i64) (content_h f64) (bounds_h f64)) -> f64 "am_uikit_s_scroll_offset")
(extern-c l_pres_plan ((es (ptr u32)) (depth i64) (old_ids (ptr u32)) (old_n i64) (flags i64) (route (ptr u8 mut))) -> i64
  "am_uikit_s_pres_plan")
(extern-c l_dismiss ((ids (ptr u32)) (count i64) (tag i64)) -> i64 "am_uikit_s_dismiss")
(extern-c l_chrome_bits ((r_base (slice u8))) -> i64 "am_uikit_s_chrome_bits")
(extern-c l_amef_next ((b_base (slice u8)) (cur (ptr i64 mut))) -> i64 "am_uikit_s_amef_next")
(extern-c l_measure_pack ((w f64) (h f64) (line_h f64) (max_lines i64) (max_w i64)) -> i64 "am_uikit_s_measure_pack")
(extern-c l_photo_key ((k_base (slice u8))) -> i64 "am_uikit_s_photo_key")
(extern-c l_ui_enum ((sel i64) (x i64)) -> i64 "am_uikit_s_ui_enum")
(extern-c l_text_rev ((text_rev i64) (local_rev i64) (len i64)) -> i64 "am_uikit_s_text_rev")
(extern-c l_a11y_role ((s_base (slice u8))) -> i64 "am_uikit_s_a11y_role")
(extern-c l_element ((kind i64) (mask i64) (children i64) (nested i64) (semantic i64) (bindings i64)) -> i64 "am_uikit_s_element")
(extern-c l_host_label ((hosted i64) (labelled i64) (renamed i64)) -> i64 "am_uikit_s_host_label")
(extern-c l_a11y_project ((base i64) (role_row i64) (bindings i64) (mask i64) (ui (ptr i64)) (disabled i64)) -> i64
  "am_uikit_s_a11y_project")
(extern-c l_a11y_caption ((children i64) (nested i64) (bindings i64)) -> i64 "am_uikit_s_a11y_caption")
(extern-c l_deep_route ((r_base (slice u8)) (h_base (slice u8))) -> i64 "am_uikit_s_deep_route")
(extern-c l_pres_layout ((kind i64) (io (ptr f64 mut))) -> i64 "am_uikit_s_pres_layout")
(extern-c l_chrome_frame_v2 ((id i64) (io (ptr f64 mut))) -> i64 "am_uikit_s_chrome_frame_v2")
(extern-c l_hero_geom ((hr (ptr f32)) (out (ptr f64 mut))) -> i64 "am_uikit_s_hero_geom")
(extern-c l_frame_geom ((io (ptr f64 mut))) -> i64 "am_uikit_s_frame_geom")
(extern-c l_xform ((tx i64) (ty i64) (rot i64) (sc i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_xform")
(extern-c l_img_cost ((w f64) (h f64) (scale f64)) -> i64 "am_uikit_s_img_cost")
(extern-c l_q4_vec ((in0 (ptr f64)) (out (ptr u32 mut)) (n i64)) -> i64 "am_uikit_s_q4_vec")
(extern-c l_scroll_sample ((st (ptr i64 mut)) (ep i64) (y i64) (ch i64) (vh i64)) -> i64 "am_uikit_s_scroll_sample")
(extern-c l_rgba_unit ((rgba i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_rgba_unit")
(extern-c l_chrome_style ((id i64) (dark i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_chrome_style")
(extern-c l_anim_out ((rec i64) (hs i64) (st i64) (xf i64) (dv (ptr f64 mut))) -> i64 "am_uikit_s_anim_out")
(extern-c l_kind_bits_v2 ((k i64)) -> i64 "am_uikit_s_kind_bits_v2")
(extern-c l_view_slot ((k i64) (icon i64) (mode i64)) -> i64 "am_uikit_s_view_slot")
(extern-c l_img_gate ((d_base (slice u8)) (mode i64) (a i64) (b i64)) -> i64 "am_uikit_s_img_gate")
(extern-c l_prop_state ((st (ptr u32 mut)) (op i64) (p i64) (x i64)) -> i64 "am_uikit_s_prop_state")
(extern-c l_anim_slot ((hs i64) (st i64) (h (ptr u32)) (op i64)) -> i64 "am_uikit_s_anim_slot")
(extern-c l_feedback ((phase i64) (ps (ptr u32 mut)) (k i64) (cb i64) (f i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_feedback")
(extern-c l_bind ((ev i64) (k i64) (hd i64) (ps (ptr u32)) (has i64) (out (ptr f64 mut))) -> i64 "am_uikit_s_bind")
(extern-c l_bound_fire ((slot i64) (state i64) (gv (ptr f64 mut)) (q (ptr u32 mut)) (handlers (ptr u32))) -> i64
  "am_uikit_s_bound_fire")
(extern-c l_list_state ((st (ptr i64 mut)) (op i64) (w i64) (a i64) (b i64) (c i64)) -> i64 "am_uikit_s_list_state")
(extern-c l_list_window ((st (ptr i64 mut)) (w i64) (scale_q4 i64) (io (ptr f64 mut))) -> i64 "am_uikit_s_list_window")
(extern-c l_z_place ((zp (ptr i64 mut)) (at0 i64) (i i64) (z i64) (cnt i64)) -> i64 "am_uikit_s_z_place")
(extern-c l_text_state ((ts (ptr u32 mut)) (op i64) (a i64)) -> i64 "am_uikit_s_text_state")
(extern-c l_photo_next ((pk i64) (off i64) (out_base (slice u8 mut))) -> i64 "am_uikit_s_photo_next")
(extern-c l_sf_symbol ((name_base (slice u8)) (burst i64) (out_base (slice u8 mut))) -> i64 "am_uikit_s_sf_symbol")
(extern-c l_nav_anim ((flags i64) (tx i64) (width f64) (o (ptr f64 mut))) -> i64 "am_uikit_s_nav_anim")
(extern-c l_img_src ((s_base (slice u8)) (flags i64) (fit i64)) -> i64 "am_uikit_s_img_src")
(extern-c l_prop_write ((p i64) (x i64) (kind i64) (cb i64) (fl i64)) -> i64 "am_uikit_s_prop_write")
(extern-c l_focus ((desired i64) (direct i64) (window i64) (first i64)) -> i64 "am_uikit_s_focus")
(extern-c l_node_index ((e_base i64) (e_len i64) (cap i64) (stride i64) (a i64) (op i64)) -> i64 "am_uikit_s_node_index")
(extern-c l_map_cap ((count i64) (cap i64)) -> i64 "am_uikit_s_map_cap")
(extern-c l_tint_step ((cls i64) (nf i64) (restore i64)) -> i64 "am_uikit_s_tint_step")
(extern-c l_delta_cap ((base i64) (delta i64) (mx i64)) -> i64 "am_uikit_s_delta_cap")

;; UIKit throws if it can't present, and so can an app's lifecycle methods. next 0 takes down what presenter presents. 1, or 0 if it threw.
(extern-c c_try_present ((presenter i64) (next i64) (animated i32) (completion i64)) -> i32 "am_host_try_present")

;; ---- Formatted strings at +1, for host_dev.als. Each list of arguments of a variadic function is a declaration of its own. ----

(extern-c c_format_number ((alloc i64) (options i64) (format i64) (x i32)) -> i64 "CFStringCreateWithFormat" :variadic 3)
(extern-c c_format_numbers ((alloc i64) (options i64) (format i64) (x i32) (y i32)) -> i64 "CFStringCreateWithFormat" :variadic 3)
(extern-c c_format_text ((alloc i64) (options i64) (format i64) (text i64)) -> i64 "CFStringCreateWithFormat" :variadic 3)
