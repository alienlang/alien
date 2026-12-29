;;; tests/ml/pure_drivers/vk_ext_loader.als
;;; A Vulkan loader that claims more instance extensions than the caller has room for. It has only the three functions that the
;;; runtime asks for before it creates an instance, and vkCreateInstance fails, so nothing is ever created.
;;; tests/ml/m13_vulkan_ml_test.aln builds it as a shared library.

;; vkEnumerateInstanceVersion: Vulkan 1.1.
(def- instance_version ((version i64)) -> i32
  (call-leaf st32 version 0 (bit-or (shl 1 22) (shl 1 12)))
  (return 0))

;; vkEnumerateInstanceExtensionProperties: 5,000 extensions and VK_INCOMPLETE, whatever the capacity in *n was.
(def- instance_extensions ((layer i64) (n i64) (props i64)) -> i32
  (call-leaf st32 n 0 5000)
  (return 5))

;; vkCreateInstance: VK_ERROR_EXTENSION_NOT_PRESENT.
(def- create_instance ((info i64) (allocator i64) (instance i64)) -> i32 (return -7))

(static-data functions (array u64 3) ((leaf-addr instance_version) (leaf-addr instance_extensions) (leaf-addr create_instance)) :ro)

;; 1 when the C string at p is s.
(def- is ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (!= (call-leaf ld8 p i) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return (if (= (call-leaf ld8 p i) 0) 1 0))))

;; vkGetInstanceProcAddr, the only symbol a loader has to export: the address of the function called name, or 0. The suite gives it
;; its C name, because Alien symbols have no capitals.
(def vk_get_proc ((instance i64) (name i64)) -> i64
  (if (= (call-leaf is name (bytes "vkEnumerateInstanceVersion")) 1) (return (table-ref functions 0)))
  (if (= (call-leaf is name (bytes "vkEnumerateInstanceExtensionProperties")) 1) (return (table-ref functions 1)))
  (if (= (call-leaf is name (bytes "vkCreateInstance")) 1) (return (table-ref functions 2)))
  (return 0))
