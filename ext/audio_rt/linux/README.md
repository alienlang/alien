# `ext/audio_rt/linux/` - Linux Periodic Harness and RT-Safety Interposer

Development and CI host support for `audio_rt` on Linux (see `docs/designs/audio/alien-audio-dsp-design.md` sections 6.7 and 8.4):

- `adsp_rt_interpose.h` / `adsp_rt_interpose.c`: `LD_PRELOAD` shared library (`libadsp_rt_interpose.so`) that intercepts allocation (`malloc`, `calloc`, `realloc`, `reallocarray`, `free`, `posix_memalign`, `aligned_alloc`, `memalign`, `valloc`, `mmap`, `mmap64`, `munmap`, `mremap`), lock/wait (`pthread_mutex_lock`, `pthread_mutex_trylock`, `pthread_mutex_timedlock`, `pthread_rwlock_*`, `pthread_spin_lock`, `pthread_cond_wait`, `pthread_cond_timedwait`, `sem_wait`, `sem_timedwait`, `pthread_join`), sleep/blocking (`nanosleep`, `clock_nanosleep`, `usleep`, `sleep`, `sched_yield`, `poll`, `select`, `epoll_wait`, `pause`), and I/O plus glibc `_FORTIFY_SOURCE` aliases (`open`, `open64`, `openat`, `__open_2`, `__open64_2`, `close`, `read`, `__read_chk`, `pread`, `write`, `pwrite`, `writev`, `fopen`, `fopen64`, `fclose`, `fread`, `fwrite`, `printf`, `fprintf`, `vprintf`, `vfprintf`, `dprintf`, `puts`, `fputs`, `putchar`, `fputc`, `putc`, `_IO_putc`, `fflush`, `__printf_chk`, `__fprintf_chk`, `__vprintf_chk`, `__vfprintf_chk`), aborting immediately when called while the thread-local callback depth (`adsp_rt_enter_callback` / `adsp_rt_leave_callback`) is positive. Direct raw syscalls or libc-internal hidden PLT entries are outside `LD_PRELOAD` visibility; static object audits (section 6.5) cover syscall-freedom on kernel objects.
- `adsp_linux_periodic.h` / `adsp_linux_periodic.c`: periodic audio callback harness running on a dedicated `pthread` with `SCHED_FIFO` where permitted (otherwise reporting the actual fallback policy with a warning), absolute `clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME)` wakeups derived from cumulative frames without per-period truncation drift, section 4.2 prefault + warm-up + double-init lifecycle, optional concurrent `ring_push_n` producer thread, and `CLOCK_MONOTONIC` / `CLOCK_THREAD_CPUTIME_ID` / `RUSAGE_THREAD` fault telemetry.

Both files call Typed Alien-S leaves, and `docs/audio-dsp.md` shows how a build generates the headers that
declare them. The periodic harness needs `adsp_shim_leaf_s.h`, generated with the shim leaf object it links.
The interposer needs `adsp_interpose_s.h` only when the build sets `ADSP_INTERPOSE_USE_S=1`; the exact command
is at the top of `adsp_rt_interpose.c`, and a build without the define uses the inline standalone fallback in
that file, below its `_FORTIFY_SOURCE` undef.

Linux numbers from this harness are development indicators only and are never published as headlines.
