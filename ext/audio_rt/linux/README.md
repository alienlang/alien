# `ext/audio_rt/linux/` - Linux Periodic Harness and RT-Safety Interposer

Development and CI host support for `audio_rt` on Linux (see `docs/designs/audio/alien-audio-dsp-design.md` sections 6.7 and 8.4):

- `adsp_rt_interpose.h` / `adsp_rt_interpose_s.als` / `adsp_rt_interpose.c`: `LD_PRELOAD` shared library (`libadsp_rt_interpose.so`) that intercepts allocation (`malloc`, `calloc`, `realloc`, `reallocarray`, `free`, `posix_memalign`, `aligned_alloc`, `memalign`, `valloc`, `mmap`, `mmap64`, `munmap`, `mremap`), lock/wait (`pthread_mutex_lock`, `pthread_mutex_trylock`, `pthread_mutex_timedlock`, `pthread_rwlock_*`, `pthread_spin_lock`, `pthread_cond_wait`, `pthread_cond_timedwait`, `sem_wait`, `sem_timedwait`, `pthread_join`), sleep/blocking (`nanosleep`, `clock_nanosleep`, `usleep`, `sleep`, `sched_yield`, `poll`, `select`, `epoll_wait`, `pause`), and I/O plus glibc `_FORTIFY_SOURCE` aliases (`open`, `open64`, `openat`, `__open_2`, `__open64_2`, `close`, `read`, `__read_chk`, `pread`, `write`, `pwrite`, `writev`, `fopen`, `fopen64`, `fclose`, `fread`, `fwrite`, `printf`, `fprintf`, `vprintf`, `vfprintf`, `dprintf`, `puts`, `fputs`, `putchar`, `fputc`, `putc`, `_IO_putc`, `fflush`, `__printf_chk`, `__fprintf_chk`, `__vprintf_chk`, `__vfprintf_chk`), aborting immediately when called while the thread-local callback depth (`adsp_rt_enter_callback` / `adsp_rt_leave_callback`) is positive. Direct raw syscalls or libc-internal hidden PLT entries are outside `LD_PRELOAD` visibility; static object audits (section 6.5) cover syscall-freedom on kernel objects.
- [`adsp_linux_periodic.aln`](adsp_linux_periodic.aln): periodic audio callback harness in hosted Alien. It drives any `struct adsp_kernel_vtable` on a dedicated OS thread with `SCHED_FIFO` where permitted (otherwise reporting the actual fallback policy with a warning), absolute `clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME)` wakeups derived from cumulative frames without per-period truncation drift, section 4.2 prefault + warm-up + double-init lifecycle, optional concurrent `ring_push_n` producer thread, and `CLOCK_MONOTONIC` / `CLOCK_THREAD_CPUTIME_ID` / `RUSAGE_THREAD` fault telemetry. Each callback runs between the interposer's hooks, or RealtimeSanitizer's when a `-fsanitize=realtime` build has no interposer.
- [`adsp_linux_abi.aln`](adsp_linux_abi.aln): the C and leaf layouts and the libc constants the harness uses. `tests/audio_rt/linux_rt_test.aln` checks them against the real headers.

Import the harness with `--lib-dir ext/audio_rt/linux` and `--caps ffi,io,actors,try`, and link
`adsp_linux_periodic_leaf_s.o`. `docs/audio-dsp.md` shows how to build both. The harness and the leaf share
the leaf's named layouts. Its threads are Alien actors, so they own garbage-collected heaps, but between the
two fault counts around the timed periods the harness makes no allocator call on the audio thread and takes
no bytes from its Alien heap. The test counts wrapped allocator calls and Alien heap bytes, not a direct
`mmap`. A thread that the system refuses gives status -11 or -12, and a semaphore gives -18. If waiting for
a thread fails, the run raises an error and frees nothing, because that thread may still use the kernel and
the events. A `pthread_cancel` of the calling thread takes effect only after both threads have ended. Use the
harness for development and CI, not as a stream host.

The interposer uses `../native/adsp_interpose_s.aln` for the bootstrap arena, init gate, callback depth,
bounds checks and violation text. It uses `adsp_rt_interpose_leaf_s.aln` for allocator precedence,
fortified abort or forward decisions, and fallback routes. `adsp_rt_interpose_s.als` is the interposer
itself: the symbol lookup, the bootstrap storage, the callback hooks, and the intercepted functions that can't be
cancellation points. Typed Alien-S emits no unwind tables, so a thread that `pthread_cancel` stops inside a leaf would
skip its C++ destructors and cleanup handlers. `adsp_rt_interpose.c` therefore defines every function that POSIX
requires or allows to be a cancellation point. Each one asks a hidden leaf, which checks the callback depth, for the
function to call and then calls it from C. The C file also keeps what the dialect can't express: initial-exec
thread-local storage, the load-time constructor, variadic definitions, symbols with a leading underscore and the
target's system call numbers. Every build links all three objects with the C file and needs its unwind tables. See the
command at the top of `adsp_rt_interpose.c`.

Linux numbers from this harness are development indicators only and are never published as headlines.
