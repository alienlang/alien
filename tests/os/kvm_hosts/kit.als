;;; tests/os/kvm_hosts/kit.als -- Raw memory words and indirect calls for the scripted KVM hosts.
;;; The hosts import these leaves, so no host dereferences an address that C gave it in its own module.

;; An address as 64-bit words.
(def- words ((a c-ptr)) -> (ptr i64 mut) (return (ptr-cast a (ptr i64 mut))))
;; An address as 32-bit words.
(def- halves ((a c-ptr)) -> (ptr u32 mut) (return (ptr-cast a (ptr u32 mut))))
;; An address as 16-bit words.
(def- shorts ((a c-ptr)) -> (ptr u16 mut) (return (ptr-cast a (ptr u16 mut))))
;; An address as bytes.
(def- chars ((a c-ptr)) -> (ptr u8 mut) (return (ptr-cast a (ptr u8 mut))))

;; The 64-bit word off bytes behind a.
(def kvm_host_word ((a i64) (off i64)) -> i64
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (return (ptr-load-i64 p 0))))
;; Stores a 64-bit word off bytes behind a.
(def kvm_host_word_set ((a i64) (off i64) (v i64)) -> void
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (ptr-put-i64! p 0 v))
  (return))

;; The 32-bit word off bytes behind a, zero extended.
(def kvm_host_u32 ((a i64) (off i64)) -> i64
  (let ((p (ptr u32 mut) (call-leaf halves (+ a off)))) (return (ptr-load-u32 p 0))))
;; Stores a 32-bit word off bytes behind a.
(def kvm_host_u32_set ((a i64) (off i64) (v i64)) -> void
  (let ((p (ptr u32 mut) (call-leaf halves (+ a off)))) (ptr-put-u32! p 0 (bit-and v 0xffffffff)))
  (return))

;; Stores a 16-bit word off bytes behind a.
(def kvm_host_u16_set ((a i64) (off i64) (v i64)) -> void
  (let ((p (ptr u16 mut) (call-leaf shorts (+ a off)))) (ptr-put-u16! p 0 (bit-and v 0xffff)))
  (return))

;; The byte off bytes behind a.
(def kvm_host_byte ((a i64) (off i64)) -> i64
  (let ((p (ptr u8 mut) (call-leaf chars (+ a off)))) (return (ptr-load-u8 p 0))))
;; Stores a byte off bytes behind a.
(def kvm_host_byte_set ((a i64) (off i64) (v i64)) -> void
  (let ((p (ptr u8 mut) (call-leaf chars (+ a off)))) (ptr-put-u8! p 0 (bit-and v 255)))
  (return))

;; Calls a function of two words, such as the real dlsym behind a preload library.
(def kvm_host_call2 ((fn (c-fn ((a i64) (b i64)) -> i64)) (a i64) (b i64)) -> i64
  (return (call-fn-ptr fn a b)))
