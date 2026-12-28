# Executable Cache for `alien --file --run`

Status: implemented on Linux.

## 1. At a Glance

- **Goal:** a second run of an unchanged program starts at once. A cached result must be the one a build without the cache gives,
  byte for byte, and the cache must never fail a build that works without it.
- **Entry (`run_<key>.rc2`):** the finished executable of one program.
- **Hit cost:** one `stat(1)` process, the sources, and the entry. The compiler itself is not read.

## 2. Key

- **Sources:** the SHA-256 of the exact bundled source, which is the entry and all imported modules in order. The search order of
  `--lib-dir` counts through the sources it selects. File times and paths of sources do not count.
- **Options:** every option that can change the program. An option that is neither hashed nor on the short list of options that only
  reach the driver or the running program turns the cache off for that run.
- **Tools, by default:** the canonical path of the compiler and of `alien`, each with its device, inode, size, mode, and mtime and
  ctime in nanoseconds. No ordinary call sets ctime back, so a file with an equal stamp was not changed. Hashing both files instead
  took longer than compiling a small program.
- **Tools, with `ALIEN_CACHE_PORTABLE=1`:** the SHA-256 of both files, so a copied toolchain with a copied cache hits. Each digest is
  kept in a file named after the stamp, so a warm run does not hash either. A tool that cannot be hashed keeps its stamp. The
  macro and module caches follow the same variable.
- **GC sizes:** `--gc-size` and `--gc-max-heap` are patched into a finished ELF file. The cache keeps the file before the patch, and a
  hit applies the same patch to its private copy. Normal and small-heap runs share one entry.

## 3. When It Stays Out of the Way

- `--verify-ir` asks for checks, not only for a program, so it always builds.
- **Compiler test suites use the cache like any other caller.** A suite that runs `alien --file --run` to test the compiler may start a
  stored executable. That is safe because the compiler is part of the key: a rebuilt compiler, even with equal bytes, has a new stamp,
  and with `ALIEN_CACHE_PORTABLE=1` other bytes have another digest. An entry therefore always comes from the compiler under test. A
  suite that must see the compiler work, for example to time it or to check for nondeterminism, passes `--no-cache`. CI saves no run
  cache, so none passes from one commit to the next.
- A build that fails, prints a diagnostic, or whose tools changed while it ran is not kept.
- A write past `RLIMIT_FSIZE` kills a process with `SIGXFSZ`. The cache reads the limit first and skips an entry that would pass it.
  A stored executable that would not fit is a miss, so the build reports the limit as it does without the cache.
- A write that fails, for example on a full disk, removes its temporary file. The program still runs.
- A hit whose executable cannot be copied out or patched is dropped, and an ordinary build that keeps nothing follows.
- A source larger than `RLIMIT_FSIZE` cannot be copied for the compiler, so it is built without the cache.
- The compiler must read the bytes that were hashed, so a standalone source is copied first. When that copy fails, the source itself
  is compiled and nothing is kept.

## 4. Storage and Trust

- The directory has mode `0700` and belongs to the user. Symlinks, relative settings and parents that others can write to turn the
  cache off. There is no fallback to a shared directory. A refused directory that the user named gets a warning; the defaults are only logged,
  because nobody asked for them.
- Entries have mode `0600` and start with a SHA-256 over the key and the content. A damaged entry, or one copied from another key, is
  a miss and gets replaced.
- Writers use a private temporary file and an atomic rename, and take no lock. Processes that race on one key build the same bytes, and
  the last rename wins.
- Every write checks the limits (`ALIEN_RUN_CACHE_MAX_MB`, 4096 entries). Past one, it removes the oldest entries down to three
  quarters, but never the new one. A lock on the directory admits one such process at a time, and the kernel releases it when the
  process dies. The others go on without waiting, so a burst of writers can pass a limit until the next write. The same pass removes temporary files that are ten minutes old: their writers were killed.
- The checksum finds damage. It does not protect against the user's own account: whoever can write to the directory can already replace
  the compiler. A cache shipped with a build artifact needs the same trust as the compiler next to it.

## 5. Limits

- Linux only. Other hosts compile as before.
- A process that bypasses file permissions, such as root, cannot prove that the directory is private and gets no cache.
- A compiler that is a script is refused, because what it runs is not in its own identity. A native launcher that starts another compiler
  is not recognized; use `--no-cache` with one.
- Every new program still pays for its whole build. Reusing the macro expansions of shared modules is separate work.

## 6. Tests

[`run_cache_test.aln`](../../../tests/multi_target/toolchain/run_cache_test.aln) compares runs without a cache, cold and warm across
optimization levels and checks. It also covers edits, search order, moved and rewritten tools, damaged entries, opt-outs, warnings,
sixteen processes on one cold key, forty programs in a cache that holds only a few, abandoned temporary files, `ulimit -f`, a full disk,
hits that cannot be copied out, and staging directories below a setgid `TMPDIR` or under a narrow umask.
