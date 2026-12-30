;;; tests/multi_target/hosts_par/lifecycle_mem.als -- the words and bytes behind a C pointer, for the hosts
;;; of tests/multi_target/par_actor_lifecycle_test.aln. These live in a module of their own because a host
;;; that turned an address from calloc into a typed pointer itself, after handing that address to the C
;;; library, is a host the IR verifier refuses. Callers own the memory and keep the offsets inside it.

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_write "write" ((fd i32) (p c-ptr) (n u64)) -> i64)
(extern-leaf c_dlopen "dlopen" ((path c-ptr) (flags i32)) -> c-ptr)
(extern-leaf c_dlsym "dlsym" ((h c-ptr) (name c-ptr)) -> c-ptr)
(extern-leaf c_getenv "getenv" ((name c-ptr)) -> c-ptr)
(extern-leaf c_opendir "opendir" ((path c-ptr)) -> c-ptr)

;; The address a as mutable 64-bit words. Callers keep their offsets inside the memory they own.
(def- words ((a c-ptr)) -> (ptr i64 mut) (return (ptr-cast a (ptr i64 mut))))

;; The address a as mutable bytes.
(def- chars ((a c-ptr)) -> (ptr u8 mut) (return (ptr-cast a (ptr u8 mut))))

;; The address a as mutable 32-bit halves.
(def- halves ((a c-ptr)) -> (ptr u32 mut) (return (ptr-cast a (ptr u32 mut))))

;; Length of the C string a. Used to size a command before any byte is written.
(def- cstrlen ((a c-ptr)) -> i64
  (let ((n i64 0))
    (while (!= (call-leaf pal_byte a n) 0) (set! n (+ n 1)))
    (return n)))

;; Length of the decimal text of v, including the minus sign.
(def- decimal_len ((v i64)) -> i64
  (let ((u i64 (if (< v 0) (neg v) v)) (d i64 1) (n i64 0))
    (if (< v 0) (set! n 1))
    (while (u>= (udiv u d) 10) (set! d (* d 10)))
    (while (> d 0) (set! n (+ n 1)) (set! d (udiv d 10)))
    (return n)))

;; The 64-bit word off bytes behind a.
(def pal_word ((a c-ptr) (off i64)) -> i64
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (return (ptr-load-i64 p 0))))
;; Stores v as the 64-bit word off bytes behind a.
(def pal_word_set ((a c-ptr) (off i64) (v i64)) -> void
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (ptr-put-i64! p 0 v))
  (return))

;; The byte off bytes behind a.
(def pal_byte ((a c-ptr) (off i64)) -> i64
  (let ((p (ptr u8 mut) (call-leaf chars a))) (return (ptr-load-u8 p off))))
;; Stores v as the byte off bytes behind a.
(def pal_byte_set ((a c-ptr) (off i64) (v i64)) -> void
  (let ((p (ptr u8 mut) (call-leaf chars a))) (ptr-put-u8! p off v))
  (return))

;; The 32-bit half at a, which is how a wait status arrives.
(def pal_half ((a c-ptr)) -> i64
  (let ((p (ptr u32 mut) (call-leaf halves a))) (return (ptr-load-u32 p 0))))

;; ---- Text ----
;;
;; Text lives here too, for the same reason. A host would hand a bytes literal to a helper that stores
;; through a pointer it got from calloc, and neither architecture's verifier will follow that across a
;; module boundary in the direction the host needs. So codes cross the boundary and the words stay here.

;; Appends to the text ending at to, and returns its new end.
(def- put_char ((to c-ptr) (c i64)) -> c-ptr
  (call-leaf pal_byte_set to 0 c)
  (return (+ to 1)))
;; Appends the bytes of s to the text ending at to, and returns its new end.
(def- put_text ((to c-ptr) (s (slice u8))) -> c-ptr
  (let ((end c-ptr to) (i i64 0))
    (while (< i (len s)) (set! end (call-leaf put_char end (at s i))) (set! i (+ i 1)))
    (return end)))
;; Appends the C string s, up to its terminator, to the text ending at to, and returns its new end.
(def- put_cstr ((to c-ptr) (s c-ptr)) -> c-ptr
  (let ((end c-ptr to) (i i64 0))
    (while (!= (call-leaf pal_byte s i) 0)
      (set! end (call-leaf put_char end (call-leaf pal_byte s i)))
      (set! i (+ i 1)))
    (return end)))
;; Appends the decimal text of v to the text ending at to, and returns its new end.
(def- put_decimal ((to c-ptr) (v i64)) -> c-ptr
  (let ((end c-ptr to) (u i64 (if (< v 0) (neg v) v)) (d i64 1))
    (if (< v 0) (set! end (call-leaf put_char end 45)))
    (while (u>= (udiv u d) 10) (set! d (* d 10)))
    (while (> d 0) (set! end (call-leaf put_char end (+ 48 (urem (udiv u d) 10)))) (set! d (udiv d 10)))
    (return end)))

;; A NUL-terminated copy of s, or 0.
(def- cstr ((s (slice u8))) -> c-ptr
  (let ((buf c-ptr (call-leaf c_calloc 1 (+ (len s) 1))))
    (if (= buf 0) (return 0))
    (call-leaf put_text buf s)
    (return buf)))

;; True when the C string a is exactly s. The scan returns at the first mismatch or NUL byte in either
;; string, so it never reads past a's terminator: a byte of a is read only once every earlier byte of a
;; proved nonzero, which also keeps the closing check on a character or on the terminator itself.
(def- text_is ((a c-ptr) (s (slice u8))) -> i64
  (let ((i i64 0))
    (if (= a 0) (return 0))
    (while (< i (len s))
      (let ((c i64 (call-leaf pal_byte a i)) (d i64 (at s i)))
        (if (or (= c 0) (= d 0) (!= c d)) (return 0)))
      (set! i (+ i 1)))
    (return (if (= (call-leaf pal_byte a (len s)) 0) 1 0))))

;; The mode a names: 1 listenrace, 2 stoplisten, 3 stopflood, 4 stoppool, 5 detach, 6 exit, 7 trim,
;; 8 spawnfail, 9 downoom, and 0 for anything else.
(def pal_mode_code ((a c-ptr)) -> i64
  (cond
    ((!= (call-leaf text_is a (bytes "listenrace")) 0) (return 1))
    ((!= (call-leaf text_is a (bytes "stoplisten")) 0) (return 2))
    ((!= (call-leaf text_is a (bytes "stopflood")) 0) (return 3))
    ((!= (call-leaf text_is a (bytes "stoppool")) 0) (return 4))
    ((!= (call-leaf text_is a (bytes "detach")) 0) (return 5))
    ((!= (call-leaf text_is a (bytes "exit")) 0) (return 6))
    ((!= (call-leaf text_is a (bytes "trim")) 0) (return 7))
    ((!= (call-leaf text_is a (bytes "spawnfail")) 0) (return 8))
    ((!= (call-leaf text_is a (bytes "downoom")) 0) (return 9)))
  (return 0))

;; One line of diagnostics on stdout, for a mode saying what it saw before it failed. The code picks the
;; label: 1 spawnfail, 2 downoom, 3 listenrace, 4 shutdown, 5 stoppool.
(def pal_say ((code i64) (a i64) (b i64) (c i64)) -> void
  (let ((need i64 0) (buf c-ptr 0) (end c-ptr 0))
    ;; The labels and the three decimals have a fixed bound well under 256, but the length is still
    ;; checked before any byte is written, so nothing is written behind the buffer.
    (set! need (cond
                ((= code 1) (len (bytes "spawnfail spawned/got/want")))
                ((= code 2) (len (bytes "downoom downs/want")))
                ((= code 3) (len (bytes "listenrace bad/held/polls")))
                ((= code 4) (len (bytes "shutdown rc/ms")))
                (t (len (bytes "stoppool failed/of/last-status")))))
    (set! need (+ need 3))
    (set! need (+ need (call-leaf decimal_len a)))
    (set! need (+ need (call-leaf decimal_len b)))
    (set! need (+ need (call-leaf decimal_len c)))
    (set! need (+ need 1))
    (if (>= need 256) (return))
    (set! buf (call-leaf c_calloc 1 256))
    (if (!= buf 0)
      (progn
        (set! end (cond
                    ((= code 1) (call-leaf put_text buf (bytes "spawnfail spawned/got/want")))
                    ((= code 2) (call-leaf put_text buf (bytes "downoom downs/want")))
                    ((= code 3) (call-leaf put_text buf (bytes "listenrace bad/held/polls")))
                    ((= code 4) (call-leaf put_text buf (bytes "shutdown rc/ms")))
                    (t (call-leaf put_text buf (bytes "stoppool failed/of/last-status")))))
        (set! end (call-leaf put_decimal (call-leaf put_char end 32) a))
        (set! end (call-leaf put_decimal (call-leaf put_char end 32) b))
        (set! end (call-leaf put_char (call-leaf put_decimal (call-leaf put_char end 32) c) 10))
        (call-leaf c_write 1 buf (- end buf))))
    (return)))

;; The command that runs the suite's TCP client once: '<cli>' --call main --args '(<port> 2 <n> <sz> <k>)',
;; with & at the end when the caller wants it left running. The exact length, the path first among
;; them, is computed before any byte is written; a path that is too long ends the mode with an error
;; by returning 0, with nothing written behind the buffer.
(def pal_client_cmd ((cli c-ptr) (port i64) (n i64) (sz i64) (k i64) (bg i64)) -> c-ptr
  (let ((need i64 0) (buf c-ptr 0) (end c-ptr 0))
    (if (= cli 0) (return 0))
    (set! need (+ 1 (call-leaf cstrlen cli)))
    (set! need (+ need (len (bytes "' --call main --args '("))))
    (set! need (+ need (call-leaf decimal_len port)))
    (set! need (+ need 3))
    (set! need (+ need (call-leaf decimal_len n)))
    (set! need (+ need 1))
    (set! need (+ need (call-leaf decimal_len sz)))
    (set! need (+ need 1))
    (set! need (+ need (call-leaf decimal_len k)))
    (set! need (+ need (len (bytes ")' >/dev/null"))))
    (if (!= bg 0) (set! need (+ need 2)))
    (if (>= need 600) (return 0))
    (set! buf (call-leaf c_calloc 1 600))
    (if (= buf 0) (return 0))
    (set! end (call-leaf put_char buf 39))
    (set! end (call-leaf put_cstr end cli))
    (set! end (call-leaf put_text end (bytes "' --call main --args '(")))
    (set! end (call-leaf put_decimal end port))
    (set! end (call-leaf put_text end (bytes " 2 ")))
    (set! end (call-leaf put_decimal end n))
    (set! end (call-leaf put_decimal (call-leaf put_char end 32) sz))
    (set! end (call-leaf put_decimal (call-leaf put_char end 32) k))
    (set! end (call-leaf put_text end (bytes ")' >/dev/null")))
    (if (!= bg 0) (call-leaf put_text end (bytes " &")))
    (return buf)))

;; The address of a word of the library that the suite made visible, or 0: 0 rt_cli_argc, 1 rt_cli_argv,
;; 2 rt_remote_pend. The library is linked in and exported with -rdynamic, so dlopen of the program
;; itself (RTLD_LAZY) finds it by name.
(def pal_lib_word ((code i64)) -> c-ptr
  (let ((h c-ptr (call-leaf c_dlopen 0 1)) (name c-ptr 0))
    (if (= h 0) (return 0))
    (set! name (cond
                 ((= code 0) (call-leaf cstr (bytes "rt_cli_argc")))
                 ((= code 1) (call-leaf cstr (bytes "rt_cli_argv")))
                 (t (call-leaf cstr (bytes "rt_remote_pend")))))
    (if (= name 0) (return 0))
    (return (call-leaf c_dlsym h name))))

;; True when VERBOSE is set, which asks a shutdown to say how long it took either way.
(def pal_verbose () -> i64
  (let ((name c-ptr (call-leaf cstr (bytes "VERBOSE"))))
    (if (= name 0) (return 0))
    (return (if (= (call-leaf c_getenv name) 0) 0 1))))

;; The directory of this process's threads, or 0.
(def pal_opendir_task () -> c-ptr
  (let ((path c-ptr (call-leaf cstr (bytes "/proc/self/task"))))
    (if (= path 0) (return 0))
    (return (call-leaf c_opendir path))))
