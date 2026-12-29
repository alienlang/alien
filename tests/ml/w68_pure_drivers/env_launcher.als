;;; Runs a program in a changed environment, for callers that can only name a program to start. The file <argv[0]>.env names the
;;; program in its first line and sets one environment variable in each further line, as NAME=VALUE, where VALUE is not empty. The
;;; program gets the arguments of the launcher. The exit status is 127 when it cannot start.
;;; This is Typed Alien-S because the Alien runtime changes the actions of SIGPIPE and SIGXFSZ, which the program would inherit.

;; A slice passes its address and then its length, which the C functions with a slice here ignore.
(extern-leaf c_malloc "malloc" ((n u64)) -> c-ptr)
(extern-leaf c_strcpy "strcpy" ((to c-ptr) (text c-ptr)) -> void)
(extern-leaf c_strcat "strcat" ((to c-ptr) (text (slice u8))) -> void)
(extern-leaf c_strdup "strdup" ((text c-ptr)) -> c-ptr)
(extern-leaf c_strtok "strtok" ((text c-ptr) (separators (slice u8))) -> c-ptr)
(extern-leaf c_fopen "fopen" ((path c-ptr) (mode (slice u8))) -> c-ptr)
(extern-leaf c_fgets "fgets" ((line c-ptr) (size i32) (file c-ptr)) -> c-ptr)
(extern-leaf c_fclose "fclose" ((file c-ptr)) -> void)
(extern-leaf c_setenv "setenv" ((name c-ptr) (value c-ptr) (overwrite i32)) -> i32)
(extern-leaf c_execv "execv" ((path c-ptr) (argv c-ptr)) -> void)

(const-cstr suffix ".env")
(const-cstr read-mode "r")
(const-cstr equals "=")
(const-cstr line-end "\n")

(def launch ((argc i32) (argv (ptr u64 mut))) -> i32
  (let ((line i64 (call-leaf c_malloc 65536)) (file i64 0) (program i64 0) (name i64 0) (value i64 0))
    (if (= line 0) (return 127))
    (call-leaf c_strcpy line (ptr-load-u64 argv 0))
    (call-leaf c_strcat line suffix)
    (set! file (call-leaf c_fopen line read-mode))
    (if (= file 0) (return 127))
    (if (= (call-leaf c_fgets line 65536 file) 0) (return 127))
    (set! name (call-leaf c_strtok line line-end))
    (if (= name 0) (return 127))
    (set! program (call-leaf c_strdup name))
    (while (!= (call-leaf c_fgets line 65536 file) 0)
      (set! name (call-leaf c_strtok line equals))
      (set! value (call-leaf c_strtok 0 line-end))
      (if (or (= name 0) (= value 0)) (return 127))
      (if (!= (call-leaf c_setenv name value 1) 0) (return 127)))
    (call-leaf c_fclose file)
    (ptr-put-u64! argv 0 program)
    (call-leaf c_execv program (ptr-addr argv))
    (return 127)))
