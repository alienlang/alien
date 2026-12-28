;;; ext/touch/ios/host/host_layout.als -- The records of the UIKit host as typed structs.
;;;
;;; - A native .als build has no imports: join_host.aln puts all files of the host into one source. Names are global in it.
;;; - An Objective-C object, class, selector or block is an i64 word. An address of our own memory is a typed pointer.
;;; - ptr-field takes no array field. Where C needs the address of an array, its first element is a field of its own and the
;;;   array after it, `..._rest`, holds the others.
;;; - field-get of an f64 field gives its bits. Read doubles with ptr-load-f64 through ptr-field.

(struct-layout HeroRect (x f32) (y f32) (w f32) (h f32) (radius f32) (alpha f32))
(struct-layout AnimOut (node_id u32) (prop u8) (format u8) (settled u8) (slot u8) (value i32))

;; The message table, filled once before main(), then the state of one controller. A state record starts with a copy of the table.
(struct-layout Host
  ;; objc_msgSend twice (the second word is for calls that return a double), the main queue, the class of stack blocks, the block
  ;; descriptor, the Cells that all controllers share, functions that only some builds have, and our two classes.
  (send i64) (send_f i64) (main_queue i64) (stack_block i64) (descriptor i64) (cells i64) (optional i64) (controller_class i64)
  (context_class i64)
  ;; UIKit variables: weights light to heavy, the ten traits that the a11y-project leaf reads, then objects. The slab is an address.
  (weights (array f64 6)) (trait_none i64) (traits_rest (array i64 9)) (curve_continuous i64) (font_name i64) (size_category_note i64)
  (keyboard_change_note i64) (keyboard_hide_note i64) (keyboard_end_key i64) (detent_medium i64) (common_modes i64) (slab_max i64)
  ;; One kept NSInvocation for each struct that UIKit returns often, in the process table only: host_geom.als takes it out for a read.
  (get_bounds i64) (get_center i64) (get_frame i64) (get_content_size i64) (get_content_offset i64) (get_safe_insets i64)
  (get_transform i64) (get_shadow_offset i64)
  ;; Each part's own table of implementations and callbacks. See `call-word` in host_rt.als.
  (access_calls i64) (native_calls i64) (visual_calls i64) (text_calls i64) (image_calls i64) (chrome_calls i64) (present_calls i64)
  (control_calls i64) (effects_calls i64) (input_calls i64) (dev_calls i64) (scroll_calls i64) (anim_calls i64) (block_calls i64)
  (scroll_api i64)
  (ops_calls i64)
  ;; Selectors, in the order of selector-names in host_table.als. A name is the selector in lower case, with an underscore before
  ;; each inner capital and for each inner colon.
  (alloc i64) (new i64) (init i64) (copy i64) (autorelease i64) (responds_to_selector i64)
  (perform_without_animation i64) (instance_method_signature_for_selector i64) (invocation_with_method_signature i64)
  (set_selector i64) (set_argument_at_index i64) (invoke_with_target i64) (get_return_value i64) (object_at_index i64)
  (array i64) (dictionary i64) (set_animations_enabled i64) (are_animations_enabled i64) (data_with_length i64)
  (url i64) (absolute_string i64) (bytes i64) (length i64) (contains_object i64) (invalidate i64) (on_tick i64)
  (presented_view_controller i64) (dismiss_sheet_instance_epoch_depth i64) (array_with_capacity i64)
  (default_center i64) (content_size_category_did_change i64) (add_observer_selector_name_object i64)
  (keyboard_will_change_frame i64) (keyboard_will_hide i64) (set_with_array i64) (dispatch_committed_effects i64)
  (is_equal_to_string i64) (general_pasteboard i64) (set_string i64) (urlwith_string i64) (shared_application i64)
  (open_url_options_completion_handler i64) (add_object i64) (init_with_activity_items_application_activities i64)
  (set_completion_with_items_handler i64) (popover_presentation_controller i64) (set_source_view i64) (bounds i64)
  (set_source_rect i64) (set_permitted_arrow_directions i64) (present_view_controller_animated_completion i64)
  (array_with_objects_count i64) (register_native_effect_service_handler i64) (data_with_bytes_length i64)
  (selection_changed i64) (init_with_style i64) (impact_occurred i64) (view_did_appear i64) (view_did_load i64)
  (system_background_color i64) (set_background_color i64) (override_user_interface_style i64) (mutable_bytes i64)
  (set_length i64) (set_number_of_lines i64) (monospaced_system_font_of_size_weight i64) (set_font i64)
  (white_color i64) (set_text_color i64) (color_with_red_green_blue_alpha i64) (layer i64) (set_corner_radius i64)
  (set_masks_to_bounds i64) (set_text_alignment i64) (superview i64) (add_subview i64) (string_with_format i64)
  (set_text i64) (safe_area_insets i64) (set_frame i64) (bring_subview_to_front i64) (remove_from_superview i64)
  (user_info i64) (view_if_loaded i64) (window i64) (cgrect_value i64) (convert_rect_from_view i64)
  (send_viewport_request_reset i64) (view_safe_area_insets_did_change i64) (trait_collection i64) (display_scale i64)
  (view_did_layout_subviews i64) (remove_all_objects i64) (class i64) (is_kind_of_class i64) (end_refreshing i64)
  (location_in_view i64) (translation_in_view i64) (velocity_in_view i64) (scale i64) (state i64) (is_on i64)
  (set_on_animated i64) (marked_text_range i64) (text i64) (content_offset i64) (count i64) (last_object i64)
  (top_presentation_sheet i64) (active_instance_id i64) (tag i64) (is_descendant_of_view i64)
  (display_link_with_target_selector i64) (set_preferred_frame_rate_range i64) (main_run_loop i64)
  (add_to_run_loop_for_mode i64) (timestamp i64) (begin i64) (set_disable_actions i64) (set_alpha i64)
  (set_transform i64) (set_bounds i64) (set_center i64) (commit i64) (remove_observer i64) (invalidate_and_cancel i64)
  (is_equal i64) (set_accessibility_label i64) (dealloc i64) (button_touch_down i64) (button_touch_up i64)
  (touch_fired i64) (control_changed i64) (top_presentation_overlay i64) (dismiss_presentation i64)
  (data_using_encoding i64) (set_delegate i64) (is_first_responder i64) (resign_first_responder i64)
  (accessibility_label i64) (instance_method_for_selector i64) (cancel i64) (presenting_view_controller i64)
  (dismiss_view_controller_animated_completion i64) (remove_last_object i64) (button_with_type i64) (label_color i64)
  (set_title_color_for_state i64) (tertiary_label_color i64) (add_target_action_for_control_events i64)
  (set_enabled i64) (set_content_mode i64) (set_content_inset_adjustment_behavior i64) (clips_to_bounds i64)
  (accessibility_traits i64) (is_enabled i64) (set_accessibility_traits i64) (set_accessibility_elements_hidden i64)
  (first_object i64) (accessibility_elements_hidden i64) (set_is_accessibility_element i64) (subviews i64)
  (set_gesture_recognizers i64) (set_image i64) (set_clips_to_bounds i64) (set_hidden i64)
  (is_user_interaction_enabled i64) (set_user_interaction_enabled i64) (is_opaque i64) (set_opaque i64)
  (background_color i64) (set_tint_color i64) (set_tag i64) (set_autoresizing_mask i64) (contents i64)
  (set_contents i64) (set_shadow_opacity i64) (set_zposition i64) (set_border_width i64) (corner_curve i64)
  (set_corner_curve i64) (border_color i64) (set_border_color i64) (shadow_radius i64) (set_shadow_radius i64)
  (shadow_offset i64) (set_shadow_offset i64) (shadow_color i64) (set_shadow_color i64) (set_shadow_path i64)
  (set_mask i64) (remove_all_animations i64) (set_accessibility_view_is_modal i64) (set_accessibility_identifier i64)
  (set_accessibility_value i64) (set_accessibility_hint i64) (set_needs_display i64) (insert_subview_at_index i64)
  (center i64) (content_size i64) (set_content_size i64) (corner_radius i64) (separator_color i64)
  (color_with_alpha_component i64) (cgcolor i64) (system_blue_color i64) (insert_object_at_index i64)
  (insert_subview_below_subview i64) (insert_subview_above_subview i64) (remove_object_identical_to i64)
  (animation_keys i64) (alpha i64) (index_of_object_identical_to i64) (set_secure_text_entry i64)
  (set_keyboard_type i64) (set_autocapitalization_type i64) (set_autocorrection_type i64) (set_return_key_type i64)
  (begin_refreshing i64) (black_color i64) (system_grouped_background_color i64) (set_override_user_interface_style i64)
  (set_needs_status_bar_appearance_update i64) (effect_with_style i64) (init_with_effect i64) (clear_color i64)
  (secondary_system_fill_color i64) (init_with_mass_stiffness_damping_initial_velocity i64)
  (init_with_animation_curve i64) (init_with_duration_timing_parameters i64) (add_animations i64) (add_completion i64)
  (start_animation i64) (remove_animation_for_key i64) (transform i64) (title_for_state i64) (set_title_for_state i64)
  (set_placeholder i64) (image i64) (substring_from_index i64) (content_mode i64) (has_prefix i64) (object_for_key i64)
  (image_named i64) (set_total_cost_limit i64) (size i64) (set_object_for_key_cost i64) (set_name i64)
  (set_quality_of_service i64) (set_max_concurrent_operation_count i64) (image_with_contents_of_file i64)
  (add_operation_with_block i64) (main_bundle i64) (path_for_resource_of_type i64) (image_by_preparing_for_display i64)
  (init_with_bytes_length_encoding i64) (configuration_with_point_size_weight i64)
  (system_image_named_with_configuration i64) (image_with_rendering_mode i64) (set_object_for_key i64)
  (set_with_capacity i64) (ephemeral_session_configuration i64) (set_httpcookie_accept_policy i64) (set_urlcache i64)
  (session_with_configuration_delegate_delegate_queue i64) (status_code i64) (image_with_data i64) (cgimage i64)
  (data_task_with_url_completion_handler i64) (resume i64) (unsigned_long_long_value i64)
  (bounding_rect_with_size_options_attributes_context i64) (line_height i64) (number_with_unsigned_long_long i64)
  (default_metrics i64) (scaled_value_for_value i64) (system_font_of_size_weight i64)
  (dictionary_with_objects_for_keys_count i64) (remove_target_action_for_control_events i64)
  (init_with_target_action i64) (set_number_of_taps_required i64) (set_minimum_press_duration i64)
  (set_allowable_movement i64) (set_direction i64) (require_gesture_recognizer_to_fail i64)
  (remove_gesture_recognizer i64) (add_gesture_recognizer i64) (snapshot_view_after_screen_updates i64) (frame i64)
  (animate_with_duration_delay_options_animations_completion i64) (init_with_duration_damping_ratio_animations i64)
  (set_modal_presentation_style i64) (set_modal_in_presentation i64) (set_scrolls_to_top i64)
  (sheet_presentation_controller i64) (maximum_detent_value i64) (custom_detent_with_identifier_resolver i64)
  (medium_detent i64) (set_detents i64) (set_selected_detent_identifier i64) (set_prefers_grabber_visible i64)
  (null i64) (init_with_frame i64) (layout_if_needed i64) (color_with_white_alpha i64)
  (secondary_system_background_color i64) (tint_color i64) (set_count_limit i64) (is_main_thread i64)
  (become_first_responder i64) (title_label i64) (font i64)
  (animate_with_duration_delay_using_spring_with_damping_initial_spring_velocity_options_animations_completion i64)
  (unsigned_int_value i64) (set_content_offset_animated i64) (stop_scrolling_and_zooming i64) (is_scroll_enabled i64)
  (set_scroll_enabled i64) (view i64) (set_refresh_control i64) (host i64)
  (init_with_policy_mask_slab_config i64) (init_with_profile_policy_mask_slab_config i64)
  ;; Classes, in the order of class-names. One that this iOS lacks is 0.
  (class_cadisplay_link i64) (class_catransaction i64) (class_nsarray i64) (class_nsbundle i64) (class_nscache i64)
  (class_nsdata i64) (class_nsdictionary i64) (class_nshttpurlresponse i64) (class_nsmutable_array i64)
  (class_nsmutable_data i64) (class_nsmutable_dictionary i64) (class_nsmutable_set i64)
  (class_nsnotification_center i64) (class_nsnull i64) (class_nsnumber i64) (class_nsoperation_queue i64)
  (class_nsrun_loop i64) (class_nsset i64) (class_nsstring i64) (class_nsthread i64) (class_nsurl i64)
  (class_nsurlsession i64) (class_nsurlsession_configuration i64) (class_uiactivity_view_controller i64)
  (class_uiapplication i64) (class_uiblur_effect i64) (class_uibutton i64) (class_uicolor i64) (class_uicontrol i64)
  (class_uicubic_timing_parameters i64) (class_uifont i64) (class_uifont_metrics i64) (class_uigesture_recognizer i64)
  (class_uiimage i64) (class_uiimage_symbol_configuration i64) (class_uiimage_view i64)
  (class_uiimpact_feedback_generator i64) (class_uilabel i64) (class_uilong_press_gesture_recognizer i64)
  (class_uipan_gesture_recognizer i64) (class_uipasteboard i64) (class_uipinch_gesture_recognizer i64)
  (class_uirefresh_control i64) (class_uiscroll_view i64) (class_uiselection_feedback_generator i64)
  (class_uisheet_presentation_controller_detent i64) (class_uispring_timing_parameters i64)
  (class_uiswipe_gesture_recognizer i64) (class_uiswitch i64) (class_uitap_gesture_recognizer i64)
  (class_uitext_field i64) (class_uiview i64) (class_uiview_property_animator i64) (class_uivisual_effect_view i64)
  (class_uiview_controller i64) (class_nsinvocation i64) (class_nsobject i64)

  ;; ---- From here on only in a state record ----

  ;; The controller, which owns this record and so is not retained, its AmIosHost, and the node registry.
  (controller i64) (engine i64) (entries i64) (entry_cap i64) (node_count i64)
  ;; Counters: node serials, mounts of hosted views, image requests, undelivered effect batches.
  (last_serial i64) (last_mount i64) (last_image i64) (effect_batches i64)
  ;; 1 while UIKit callbacks, animations or per-node theme animations are held back.
  (suppressed i64) (still i64) (theme_switching i64)
  ;; Display scale in Q4, docked keyboard height in points, AM_PROFILE_* of the app.
  (scale_q4 i64) (keyboard f64) (profile i64)
  ;; The node that wants focus once it can have it: a node address, cleared when the node goes. Scroll samples: epoch, sequence, y.
  (pending_focus i64) (scroll_epoch i64) (scroll_seq i64) (scroll_y i64)
  ;; Presentation stack, at most 8 deep: overlays (0 for a native sheet) and sheets, owned; screen ids and pushing epochs.
  (modal_count i64) (sheet_count i64) (modals (array i64 8)) (sheets (array i64 8)) (screen_id_0 u32) (screen_ids_rest (array u32 7))
  (screen_epochs (array u32 8))
  ;; Owned objects. host_state_free releases every word from root_view to display_link.
  (root_view i64) (factories i64) (effect_handlers i64) (image_hosts i64) (link_hosts i64) (image_session i64) (attr_cache i64)
  (size_cache i64) (error_label i64) (display_link i64)
  ;; Unused views by kind_bits_v2 pool 1 to 3 (label, image, box): counts, then 64 owned views each.
  (pool_counts (array i64 4)) (pool_views (array i64 192))
  ;; Physics: last timestamp, hero slots as bits, the handle that a settled slot had, handles and hero rects by slot, tick records.
  (anim_last f64) (hero_mask i64) (retired_handle u32) (anim_pad u32) (anim_handles (array u32 64))
  (hero_from HeroRect) (hero_from_rest (array HeroRect 63)) (hero_to HeroRect) (hero_to_rest (array HeroRect 63))
  (anim_outs AnimOut) (anim_outs_rest (array AnimOut 63)) (anim_engine_words (array i64 2)) (anim_next_gen u32) (anim_pad2 u32)
  (anim_engine_rest (array i64 897))
  ;; The node of each tick record as the tick began, by serial, 0 for none.
  (anim_serials (array i64 64))
  ;; Memory whose address goes to UIKit for the length of one call. Only host_geom.als and host_anim.als use it.
  (six f64) (six_rest (array f64 5)) (call_args (array f64 8)) (anim_unused (array u32 4))
  (tree_resetting i64) (tree_reset_serial i64) (root_serial i64)
  ;; 1 while UIKit still takes down native sheets: new ones wait for that.
  (sheets_leaving i64))

;; What all controllers share. Main thread only, except photo_cache, which is an NSCache.
(struct-layout Cells
  (color_keys (array u32 64)) (colors (array i64 64)) (unused_views i64) (photo_cache i64) (symbol_cache i64) (decode_queue i64)
  (prefetch_queue i64) (missing_photos i64) (last_prefetch i64))

;; One node. It belongs to the registry and to its parent's child list, with one reference each.
(struct-layout Node
  ;; owner is the Host, 0 once the registry was cleared: a node that a caller still holds then has no host. keeper is the controller.
  (id i64) (kind i64) (refs i64) (serial i64) (owner i64) (keeper i64)
  ;; The view, owned. The parent node, cleared when it goes. Child nodes: address, count, room.
  (view i64) (parent i64) (kids i64) (kid_count i64) (kid_cap i64) (z_count i64)
  ;; Accessibility: the view's own traits, weights of the element leaf, role row, bound events.
  (intrinsic i64) (nested i64) (weight i64) (role i64) (bindings i64)
  ;; Flags, 0 or 1.
  (framed i64) (mounted i64) (icon i64) (tinted i64) (moving i64) (host_base i64) (clips i64)
  ;; chrome_bits leaf result, the AM_PROP_* that set the image source, generations of mount, image and transform, pinch start.
  (chrome_bits i64) (source_prop i64) (mount_gen i64) (image_gen i64) (move_gen i64) (pinch_start f64)
  ;; Layout frame in points.
  (frame_x f64) (frame_y f64) (frame_w f64) (frame_h f64)
  ;; Owned objects. The last release! lets go of every word from hosted to the last recognizer (tap, double tap, pinch, pan, long
  ;; press, 4 swipes).
  (hosted i64) (pending_text i64) (refresh i64) (placeholder i64) (native_kind i64) (native_config i64) (committed_text i64)
  (chrome_role i64) (image_task i64) (blur i64) (fg_color i64) (label i64) (host_label i64) (applied_label i64) (source i64)
  (image_ticket i64) (recognizers (array i64 9))
  ;; A weak slot for the body scroll view of a presented root. Read it with node-body.
  (body_slot i64)
  ;; Text revisions, list state, properties (the mask of set ones, then AM_PROP_* 1 to 32), handlers by AM_EV_*.
  (text_local u32) (text_applied u32) (text_pending u32) (pad u32)
  (list_parked i64) (list_base i64) (list_content_h i64) (list_id i64) (list_incarnation i64) (list_gen i64) (list_jump i64)
  (list_window_jump i64) (list_committed i64)
  (props_mask u32) (props (array i32 32)) (handler_0 u32) (handlers_rest (array u32 18))
  ;; Part A lifecycle state. The context owns only a weak controller.
  (native_token i64) (tree_detaching i64) (frame_serial i64) (bind_serial (array i64 19)) (name_serial i64) (access_serial i64)
  ;; Parent in UIKit, as opposed to a logical child that has not reached addSubview: yet; low bit set within the UIKit call.
  (shown_parent i64))
(struct-layout Entry (key u32) (pad u32) (node i64))

;; The indexed storage of an AMUIKitContext, which work that outlives a call carries. See host_block.als.
(struct-layout Context (weak_controller i64) (words (array i64 7)) (owned (array i64 3)) (cancelled u64))
