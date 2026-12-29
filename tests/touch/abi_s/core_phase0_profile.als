;;; Private C ABI for the Phase 0 name table. abi_objs projects the canonical Touch protocol predicates.

(def- am_profile_valid ((profile u32)) -> i32
  (return (if (u< profile 3) 1 0)))

(def- am_profile_view_count ((profile u32)) -> u32
  (if (u>= profile 3) (return 0))
  (return (table-ref phase0-view-count profile)))

(def- am_profile_view_admitted ((profile u32) (kind u32)) -> i32
  (return (if (u< kind (call-leaf am_profile_view_count profile)) 1 0)))

(def- am_profile_prop_i32_admitted ((profile u32) (id u32)) -> i32
  (let ((prop u32 (bit-and id 65535)))
    (if (or (u>= profile 3) (u>= prop 64)) (return 0))
    (return (bit-and (shr (table-ref phase0-prop-i32 profile) prop) 1))))

(def- am_profile_prop_str_admitted ((profile u32) (id u32)) -> i32
  (let ((prop u32 (- (bit-and id 65535) 100)))
    (if (or (u>= profile 3) (u>= prop 64)) (return 0))
    (return (bit-and (shr (table-ref phase0-prop-str profile) prop) 1))))

(def- am_profile_event_admitted ((profile u32) (event u32)) -> i32
  (if (or (u>= profile 3) (u>= event 32)) (return 0))
  (return (bit-and (shr (table-ref phase0-events profile) event) 1)))

(def- am_profile_event_bindable ((profile u32) (kind u32) (event u32)) -> i32
  (if (or (u>= profile 3) (u>= kind 13) (u>= event 32)) (return 0))
  (return (bit-and (shr (table-ref phase0-bindable (+ (* profile 13) kind)) event) 1)))

(def- am_profile_effect_admitted ((profile u32) (effect u32)) -> i32
  (if (or (u>= profile 3) (u>= effect 32)) (return 0))
  (return (bit-and (shr (table-ref phase0-effects profile) effect) 1)))

(def- am_profile_cap_mask ((profile u32)) -> u32
  (if (u>= profile 3) (return 0))
  (return (table-ref phase0-caps profile)))

(def- am_prop_i32_default ((id u32)) -> i32
  (let ((prop u32 (bit-and id 65535)))
    (if (u>= prop 33) (return 0))
    (return (table-ref phase0-defaults prop))))
