;;; The iOS simulator never reports itself as an iOS app running on a Mac.
(def ampk_apple_is_ios_on_mac () -> i32 (return 0))
