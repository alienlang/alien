# Alien on Windows x64

Alien can build 64-bit Windows console programs. The supported route still starts on Linux, even though native Windows tools now exist in the repository.

You compile on Linux, or in a Linux environment such as WSL 2. The compiler writes a Windows object file. A Windows linker then turns that object into an `.exe`.

This guide says what works today. A test compiles every example and a probe program for each group of runtime features, under both runtimes, so the guide and the compiler cannot drift apart quietly. That test is [`win64_guide_test.aln`](../tests/multi_target/platforms/win64_guide_test.aln).

[Docs Index](README.md), [Install](install.md), [Multi-Target Guide](multi-target.md), [ACR Reference](acr.md), [CLI & Tooling](cli-and-tooling.md)

## The Short Version

- **Native Windows tools have run under Wine.** Bare `make windows-host` cross-builds COFF `.obj` files. Pass `WINDOWS_HOST_FLAGS='--linker ... --lib-path ...'` to also link `alien.exe`, `alien-run.exe`, `alien-fmt.exe` and `alien-compiler.exe`. The Windows installer refuses to run because no package is published. See [Install Alien](install.md) and [Native Tools](#native-tools).
- **The compiler never writes an `.exe` by itself.** `--out-obj` writes a COFF `.obj`, and `link.exe` or `lld-link` does the rest.
- **Choose the runtime by what the program does.**
  - The default runtime is called **stock**. It supports native actors in executables and is the only choice for a C library.
  - Stock executables give each spawned actor a Windows thread. Stock parallel forms run on the calling thread.
  - `--acr` selects the **ACR** green-actor runtime. Use it for links, supervisors, the `acr_net` socket APIs and parallel forms that use multiple workers.
- **Subprocesses need `--acr` too.** `sys-exec` and `proc-spawn` start Windows programs there, while stock still raises an error. Reading the environment needs no subprocess in either runtime, because `sys-getenv` asks Windows directly and `sh/getenv` uses it.
- **Files, console I/O, clocks, random bytes, hashes and pure computation work in both.** Stock has the wider file-descriptor surface, while ACR rejects much of it while compiling.

## Before You Start

- Install Alien on Linux, or build it from source. The commands below use `build/alien` from a repository checkout, and they work the same way with an installed `alien`.
- To link on Windows, install Visual Studio with the C++ tools and use an **x64 Native Tools** prompt. That prompt puts `link.exe` and the Windows SDK libraries on the path. `lld-link` comes with LLVM, or with the Visual Studio C++ Clang tools.
- To link and run without Windows, install LLVM, the MinGW-w64 x86-64 import libraries and Wine instead.
- Only x64 console programs exist. There's no 32-bit target, no ARM64 Windows target and no GUI subsystem support.
- The project does not claim a minimum Windows version. Its own checks run on hosted Windows machines, as [How Windows Is Tested](#how-windows-is-tested) explains.

## A Stock Program

Save this as `hello.aln`. The program prints one line and exits with status 0.

<!-- guide-test: file hello.aln -->
```aln
(def xa-cli-main () -> i64 !io
  (print "Hello, Windows!")
  0)
```

Compile it on Linux. The compiler needs no Windows tools for this step, and `--target win64` is short for `x86-64-pc-windows-msvc`.

<!-- guide-test: compile-hello -->
```sh
build/alien --target win64 --file hello.aln --out-obj hello.obj
```

Copy `hello.obj` to Windows and link it there. With Microsoft's linker, the program carries no C runtime at all, so you name the entry point yourself.

<!-- guide-test: link-hello-msvc -->
```bat
link.exe /nologo /subsystem:console /entry:main /nodefaultlib ^
  /out:hello.exe hello.obj kernel32.lib ws2_32.lib bcrypt.lib
.\hello.exe
```

With `lld-link`, link the static C runtime instead. It provides the entry point, so you must not add `/entry:main` or `/nodefaultlib` here.

<!-- guide-test: link-hello-lld -->
```bat
lld-link.exe /nologo /subsystem:console /out:hello.exe hello.obj ^
  kernel32.lib ws2_32.lib bcrypt.lib libcmt.lib
.\hello.exe
```

Both print `Hello, Windows!`. Continuous integration runs both recipes on real Windows, and the guide test checks these lines against the workflow that runs them.

- Always link all three system libraries. The Alien runtime imports from `kernel32`, `ws2_32` and `bcrypt` even when your program only prints.
- Do not add `/cetcompat` to a stock program. The CET shadow-stack compatibility guarantee applies to ACR executables.
- `--bin` and `--out-elf` don't apply to Windows. The compiler says so and names `--out-obj` as the alternative.
- `--link-exe` compiles and links in one step when `lld-link` or `link.exe` is on the path and the linker can find the SDK libraries plus `libcmt.lib`. On a Linux machine without those libraries, `--out-obj` is the reliable route.

### Link and Run It Without Windows

`lld-link` also runs on Linux, and the MinGW-w64 import libraries stand in for the SDK ones. Wine then runs the result.

Set `WIN64_LIBS` if your distribution keeps those libraries somewhere else.

<!-- guide-test: wine-hello -->
```sh
WIN64_LIBS=${WIN64_LIBS:-/usr/x86_64-w64-mingw32/lib}
lld-link /nologo /subsystem:console /entry:main /nodefaultlib \
  /out:hello.exe hello.obj \
  "$WIN64_LIBS/libkernel32.a" "$WIN64_LIBS/libws2_32.a" \
  "$WIN64_LIBS/libbcrypt.a"
wine hello.exe
```

Wine is a reimplementation of Windows, not Windows itself. It's good for a quick check, but a program that matters should also run on a real Windows machine.

## An Actor Program

Save this as `actors.aln`. The program spawns one actor, sends it a message and prints the reply. The build below uses `--acr` to run it on the green-actor scheduler. A stock executable can compile the same source using the stock link commands above.

<!-- guide-test: file actors.aln -->
```aln
(def echo ((parent pid)) !actors
  (send parent (recv)))

(def xa-cli-main () -> i64 (!io !actors)
  (let* ((worker (spawn echo (list (self))))
         (_ (send worker "ping")))
    (print (recv))
    0))
```

Compile it on Linux with `--acr`. Add `--lib-dir lib` when the program imports a library, as the socket examples in the test do.

<!-- guide-test: compile-actors -->
```sh
build/alien --acr --target win64 \
  --file actors.aln --out-obj actors.obj
```

ACR programs use `synchronization.lib`, an 8 MiB main stack and `/cetcompat`, which marks the image as safe for hardware shadow stacks.

<!-- guide-test: link-actors-msvc -->
```bat
link.exe /nologo /subsystem:console /entry:main /nodefaultlib ^
  /cetcompat /stack:8388608 /out:actors.exe actors.obj ^
  kernel32.lib ws2_32.lib bcrypt.lib synchronization.lib
.\actors.exe
```

<!-- guide-test: link-actors-lld -->
```bat
lld-link.exe /nologo /subsystem:console /cetcompat ^
  /stack:8388608 /out:actors.exe actors.obj kernel32.lib ^
  ws2_32.lib bcrypt.lib synchronization.lib libcmt.lib
.\actors.exe
```

Both print `ping`. The same program cross-links on Linux and runs under Wine.

<!-- guide-test: wine-actors -->
```sh
WIN64_LIBS=${WIN64_LIBS:-/usr/x86_64-w64-mingw32/lib}
lld-link /nologo /subsystem:console /entry:main /nodefaultlib \
  /cetcompat /stack:8388608 /out:actors.exe actors.obj \
  "$WIN64_LIBS/libkernel32.a" "$WIN64_LIBS/libws2_32.a" \
  "$WIN64_LIBS/libbcrypt.a" "$WIN64_LIBS/libsynchronization.a"
wine actors.exe
```

- Green actors run on Windows fibers, and worker threads wait with `WaitOnAddress`. The [ACR Reference](acr.md#6-native-windows-x64-x86-64-pc-windows-msvc) covers the runtime's internals.
- Set `ALIEN_ACR_WORKERS` in the environment of the running program to choose how many worker threads it starts. The `--acr-workers` flag doesn't apply to a Windows object, and the compiler rejects it.

## Compiler Flags

- **Stock** accepts `-O0`, `-O1`, `-O2` and `-Os`. It also accepts `-g`, `--caps`, `--check-contracts`, `--otel` and `--verify-ir`.
- **ACR** accepts `--file`, `--out-obj`, `--link-exe`, `--gc-size`, `--strict-types`, `--fp-contract`, `--caps all`, `--opt-notes`, `-O1` and `-O2`. Almost everything else fails closed.
  - `-O0` and `-Os` give `--acr on x86-64-pc-windows-msvc supports -O1 and -O2 only`.
  - `-g`, `--check-contracts` and a `--caps` list other than `all` give one shared error naming all three.
  - `--lib`, `--hidden`, `--freestanding`, `--otel` and the other object shapes give `--acr on x86-64-pc-windows-msvc supports --file, --out-obj, --link-exe, --gc-size, --strict-types, --fp-contract and -O2`.
- **Debug information is DWARF, not PDB.** A stock `-g` object carries eight `.debug_*` sections, so LLVM tools can read it and the Visual Studio debugger cannot use it as native symbols. `-g` with `--link-exe` is an error that points at `lld-link /debug:dwarf`. See [Debug Info](debug-info.md).
- **Typed Alien-S.** `--alien-s --target win64 --out-obj` compiles freestanding Typed Alien-S leaves to AMD64 COFF. The compiler refuses hosted programs with `--alien-s`. See [Typed Alien-S Windows x64 Objects](alien-s.md#windows-x64-objects).
- **Unsupported object flags.** The Windows target rejects `--hidden`, with or without `--alien-s`, and `--function-sections`.

## What Works

The lists below come from probe programs. The test compiles them for stock and ACR and runs the successful builds under Wine when the tools are available. Calls that ACR rejects are compiled individually.

### Works in Both Runtimes

- **Pure computation.** Lists, maps, vectors, exact integers, strings, `f64` arithmetic and packed vectors behave as they do on Linux. The garbage collector and `xa-try` error handling work too.
- **Console I/O.** `print` writes to standard output and `print-err` to standard error. `read-line` strips LF or CRLF, returns `""` for an empty line and returns a final unterminated line as it is.
- **Arguments, clocks and randomness.** `sys-argv`, `sys-time-ns`, `sys-wall-seconds` and `sys-random-bytes` all work. Randomness comes from `BCryptGenRandom`.
- **Whole-file operations.** `read-file`, `write-file`, `append-file`, `sys-stat`, `sys-lstat`, `sys-mkdir`, `sys-rename`, `sys-rename-noreplace`, `sys-unlink` and `sys-getcwd` work. Directory listing works too, through both `sys-readdir` and `sys-readdir-result`.
- **A small file-descriptor surface.** `fd-open` with exclusive creation, `fd-close`, `fd-fsync`, `fd-fdatasync`, `sys-fd-read-bytes` and `sys-fd-write-bytes` work in both.
- **Positional descriptor I/O.** `fd-pread`, `fd-pwrite` and `fd-size` work in both runtimes. Positional calls preserve the sequential cursor. `fd-pread` raises `File I/O error` on failure and returns an empty string at EOF or for a zero-length read with valid arguments. Win64 ACR requires a descriptor from `fd-open` for `fd-size` and nonempty positional transfers, so those calls refuse inherited descriptors 0 through 2.
- **Actors and timers.** `spawn`, `self`, `send`, `recv`, `recv-timeout`, `recv-match` and `monitor` work in executables. A crashing actor sends a `down` message to its monitors. Stock Windows DLLs reject `spawn`, including during library initialization. A stock executable that can start actors passes its entry point's status to `ExitProcess`, even if actors are still waiting. It must flush any C streams before exit because `ExitProcess` bypasses CRT stream flushing, `atexit` handlers and C++ static destructors. A stock executable without actor startup returns from `main` so a linked CRT can perform its normal cleanup.
- **Parallel forms return correct results.** `par-let`, `future` and `force`, `pmap`, `pmap-vec` and `pfold` keep their order in both. Stock runs these forms on the calling thread. Sending a future to a stock Windows actor raises `Unserializable message value`. Force the future before sending its result.
- **Hashes and ciphers.** SHA-256, HMAC-SHA256, HKDF, SHA-1, SHA-384, SHA-512, BLAKE2b, Keccak, CRC32 and CRC32C give the same answers as on Linux. ChaCha20-Poly1305 and AES-GCM seal and open correctly. See the [cryptography audit scope](designs/crypto/crypto-audit-scope.md), because none of this is externally audited or FIPS validated.
- **Pure libraries.** A library that only computes, such as `json`, works unchanged. Libraries break when they reach an operating system call that Windows doesn't have yet.

### Needs `--acr`

- **Positional ring writes.** Use `uring-open`, `uring-ring-pwrite-sync` and `uring-close` to batch writes on dirty-I/O workers. The writes preserve the sequential cursor. A nonzero sync argument flushes the file before the batch returns. Call these builtins directly in Win64 ACR code.
- **Actors.** `spawn`, `self`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`, links and supervisors work. A crashing actor produces a `down` message instead of taking the process with it.
- **Actor links and supervisors.** Use ACR for links and trapped exit signals.
- **Sockets and HTTP.** The `acr_net` TCP and UDP calls work over IPv4 and IPv6 loopback, including listeners on port 0, peer addresses and datagrams. Networking uses Winsock2 directly. An `acr-http-serve` server also answers a request.
- **AlienWeb and `sendfile`.** An AlienWeb server builds and runs, static assets included. `acr-net-sendfile` sends a file, or a range of one, over a TCP connection.
  - Windows has no safe way for listeners to share an address and port. AlienWeb gives all its acceptors one listener instead. An `acr-http-start` server with `:reuseport t` and more than one acceptor still fails to start.
  - `sendfile` reads at most 256 KiB at a time on a file worker and sends each piece as an ordinary write, so it saves memory but not the copy.
  - Asset roots may be drive paths such as `C:/srv/assets`, written with forward slashes. The [AlienWeb guide](web.md) lists the asset names that are refused.
- **Real parallelism.** The green-actor scheduler runs parallel work across worker threads.
- **Subprocesses.** `sys-exec` returns the exit status, standard output and standard error of a Windows program. `proc-spawn`, `proc-write`, `proc-read-line` and `proc-wait` hold a conversation with one. The `sh/exec-cmd` wrapper works too.
  - `sh/exec-timed`, `sh/exec-timed-rss` and `sh/run-parallel` also work when a call sets no environment, directory or time limit. A child gets the directory and environment of its parent. `sh/exec-timed-rss` runs the program but ignores a CPU pin and the path of a timer, and reports no memory figure (`nil`), because `taskset` and GNU time are POSIX tools.
  - `sh/exec-env` with variables, `sh/exec-in-dir`, `sh/exec-timeout`, `sh/exec-ulimit-v` and jobs of `sh/run-parallel` with an environment, a directory or a time limit need POSIX tools. They return status `127` with a message and start nothing.
  - `sh` looks for POSIX tools such as `env` only in the Windows system directory, which has none. It never starts a file such as `\usr\bin\env.exe` of the current drive in their place, so these calls do the same on every drive, drive `Z:` of Wine included. For the same reason `sh/which`, `sh/sys-which`, `sh/mktemp-dir` and `sh/mktemp-file` return `nil`. `sh/getenv` needs none of those tools, because it asks Windows directly.
  - A bare name such as `cmd.exe` resolves only in the Windows system directory, never through `PATH`. Give any other program a path.
  - `sys-exec` returns status `127` and a `cannot execute` message on standard error when Windows reports a missing file or path (errors 2 and 3), denied access (5), a file that isn't a valid program (193), a program for another processor (216), an invalid directory (267) or a program that needs elevation (740).
  - `sys-exec` raises for any other launch failure. A program file that is still open for writing (error 32) gives `File I/O error`.
  - `proc-spawn` never reports `127`. It raises `File I/O error` for all of these.
  - Batch files are refused like an invalid program. Run `cmd.exe /c` yourself when you need one, or a shell built-in such as `echo`.
  - The [ACR Reference](acr.md#bounded-dirty-io-pool--dedicated-epoll-reactor) has the quoting, inheritance and shutdown rules.
- **Read-only descriptor mappings.** `fd-mmap-ro` accepts 4 KiB-aligned offsets. Check the logical view with `fd-mmap-len`, copy from it with `fd-mmap-read-u8` and release it with `fd-munmap`. Closing the descriptor leaves the view live. Win64 ACR requires a descriptor from `fd-open` to create a view, so inherited descriptors 0 through 2 are refused.
- **Reading links.** `sys-readlink` returns the target of a symbolic link or a junction, and `nil` for anything else.
- **Pinned read-only opens.** `fd-open` accepts two read-only `NOFOLLOW` flag sets: `DIRECTORY` with `NOFOLLOW` (576) pins a directory, and `REGONLY` with `NONBLOCK` and `NOFOLLOW` (448) pins a regular file. The runtime opens the last component without following it and inspects the handle, so a reparse point (a symbolic link or junction) in the last component returns `-40`, a regular file asked for as a directory returns `-20`, and a directory asked for as a regular file returns `-21`. `NONBLOCK` is effectively ignored. Only the final component is checked; intermediate links remain outside the guarantee.
- **Appending through a link to a stream.** The path policy still refuses device and namespace names themselves, but a link among local names can lead to a named pipe, a mailslot, NUL or a console. In ACR only a write-only append keeps one of those: `fd-open` with access 1 and the append bit, with or without creation or truncation, and `append-file`. Truncation does nothing to a stream, as it doesn't to a FIFO on Linux, and an exclusive create still acts on a link in the last component of the path itself.
  - Everything else keeps the refusal it always had. A plain read or write, a read-write open, a read-only or read-write append, `read-file` and `write-file` all answer `-22` for a stream, or raise `File I/O error` where that's what they do with a failure. No ACR descriptor can therefore block a dirty worker in a pipe read, and no whole-file read has to guess at a length a pipe doesn't have. A write to a pipe whose reader has stalled can still wait, and it holds its dirty worker while it does. The limit of 56 doesn't help there, because it covers only `read-line` and `sys-exec`: 64 actors writing to 64 different stalled pipes, or making 64 `append-file` calls to different pipes, can hold every slow dirty worker. Other slow file and process work then queues behind them -- up to the lane's 1,024 requests, after which the pool refuses more -- until a reader drains a pipe or breaks it. Killing an actor doesn't free its worker either, since nothing can cancel a `WriteFile` that's already running. Actors, timers, sockets and the fast metadata lane carry on, but a program that appends to pipes it doesn't control should bound how many it writes to at once, and keep that number well below 64 if it needs file I/O to keep moving.
  - A stream descriptor has no offset. `fd-pwrite`, a positional ring write and `fd-fallocate-keep-size` answer `-29`, `fd-pread` raises, `fd-mmap-ro` and `fd-fsync` answer `-22`, and `fd-size` answers 0. Disk files take the other path: an append with truncation now works, the runtime reserves the descriptor before it opens anything, so a full table truncates nothing and takes no pipe, it reopens the file it holds for kernel appends before it cuts anything, and `fd-pwrite` on an append descriptor appends at the end of the file, whatever offset it's handed, as it does on Linux. An exclusive append asks for append access in the create itself, and every exclusive create asks for deletion there too, so a failure after the create deletes the file through the handle it already holds. No second open is involved, which matters here: another program can't block the cleanup by opening the new file without sharing deletion, because Windows refuses that program instead while the creator holds deletion access. Cleanup still isn't absolute, since a file system that refuses the deletion call itself can leave the empty file behind. Holding deletion access has a price, too. Permissions that let you make a file but not delete it now refuse an exclusive create, and other programs can open the file while the descriptor lives only if they share deletion. None of that cleanup covers an append that creates a file without the exclusive flag, whether through `fd-open` flags 37 or 53 or through `append-file`. When Windows denies the reopen for append access on a file that open just made, the empty file can stay.
  - A second opener that asks for only `FILE_READ_ATTRIBUTES` still succeeds even when the creating handle uses share mode 0.
  - On systems where only the legacy `FileDispositionInformation` class works, a reader that shares deletion keeps the name visible until it closes, so an immediate exclusive retry fails until that reader releases its handle.
  - Permissions that grant appending without writing still open a disk file, unless a link in the last component of the path leads to it. A server-only pipe denies an ordinary write in exactly the same way, and asking that path for append access would take its only instance, so the runtime only reopens a handle it has proved is a plain disk file. When the link is the last component, that leaves a refused pipe for its next client and answers `-13` for the linked log. The protection doesn't reach further up the path, though. Through an intermediate folder link to `\\.\pipe\`, the last name is the pipe itself, so a refused append can still use up the pipe's only instance. That exposure isn't new, since the disk check this work replaced had it too.

### Stock Only

- **C libraries and foreign calls.** `--lib`, `export-c` and `extern-c` belong to stock, as [Libraries and C](#libraries-and-c) explains.
- **Memory-mapped files.** `mmap-file` reads the file. ACR rejects it while compiling.
- **The wider descriptor surface.** `fd-fstat`, `fd-fstatat`, `fd-ftruncate`, `fd-write-append`, `fd-renameat2`, `fd-unlinkat` including directory removal, `fd-openat` from the current directory, `fd-fsync-dir`, `fd-flock`, and `sys-eaccess-x` work in stock. ACR rejects them while compiling.
- **Other `fd-open` flag sets.** Stock accepts `NONBLOCK`, `NOFOLLOW`, `REGONLY` and `DIRECTORY` in any combination, so you can open a directory for reading. Win64 ACR accepts only the two read-only pinned combinations listed under Needs `--acr`; every other extended flag set still returns `-38`. Even stock refuses `NONBLOCK` for a named pipe with `-38`, because its reads and writes would still wait.

## What Doesn't Work, and What You See

The two runtimes fail in different ways, and you should know that before you debug anything.

ACR checks the program while compiling. An unsupported call stops the build with a message that names the runtime routine behind it.

<!-- guide-test: file metadata.aln -->
```aln
(def xa-cli-main () -> i64 (!io !fs !fs-ro)
  (let ((fd (fd-open "notes.txt" 0 0)))
    (print (fd-fstat fd))
    (fd-close fd)
    0))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
pub fn xa_cli_main() -> i64 (!io !fs !fs-ro) {
  let_par { fd = fd_open("notes.txt", 0, 0) } {
    print(fd_fstat(fd));
    fd_close(fd);
    0
  }
}
```

</details>

<!-- guide-test: unsupported-acr -->
```sh
build/alien --acr --target win64 --file metadata.aln \
  --out-obj metadata.obj
```

That command fails, on purpose.

<!-- guide-test: output unsupported-acr -->
```text
LispError: acr-coff: unsupported Windows user target: rt_b_fd_fstat
```

Stock compiles the same program, and `fd-fstat` works there. Under ACR, `sys-stat` gives you the size, time and mode from a path instead.

Stock is quieter, which makes it more dangerous. A stock program usually compiles, and the missing piece shows up while the program runs, as `-38`, as `nil`, or as an error.

- **Stock can't start a subprocess.** `sys-exec` and `proc-spawn` compile and then raise `File I/O error` at run time. Use `--acr` for a program that runs others. An ordinary `sh/run-parallel` job doesn't raise, because stock does start its worker threads: the worker catches that same error and returns it as the job's result, with status 1, and no child runs.
- **The environment reads directly, with no child process.** `sys-getenv` calls `GetEnvironmentVariableW`, and `sh/getenv`, `sh/getenv-or` and `sh/getenv-many` all go through it in both runtimes.
  - Windows folds case, accents included. UTF-8 names and values stay exact whatever the ANSI code page is, and so do an empty value, `=C:`, a name with spaces and a value far longer than any stack buffer.
  - A name that isn't set is `nil`. A name that can't occur, such as an empty one, `"="` on its own, or one holding a NUL or a stray `=`, is `nil` too, while a value that isn't valid UTF-16, or one longer than 1,048,575 UTF-16 code units, raises instead of passing for an unset variable.
  - `sh/getenv` still refuses a name starting with `-`, because the BSD `printenv` fallback would take it for an option. `sys-getenv` itself reads it.
  - On a non-Windows target that supports `!exec`, `sys-getenv` answers `-38` for any name that could occur, and `lib/sh` keeps reading `env -0` with exact POSIX spelling. Targets without `!exec` (Wasm32 and Wasm32-WASI, Android, iOS) reject the call while compiling, as they do the other `!exec` builtins.
- **Some descriptor calls aren't there in either runtime.** Reading a directory through a descriptor, `fd-mkdirat`, `fd-fallocate` and `sys-rename-exchange` don't work. Stock returns `-38`, and ACR rejects them while compiling.
  - In stock, an append to a named pipe or a mailslot works like a plain write. A pipe that only its server writes refuses the append with `-13`, but the attempt can still use up a pipe instance. Until the server disconnects it and waits for a client again, the next open fails with `-5`. Open such a pipe for reading only.
  - In stock, an append to a disk file needs a file system that tells which file a handle belongs to. A file index of zero, or of all ones, on either handle counts as not telling, even when both handles give the same one. Without a usable index `fd-open` returns an error, `-5` for example, because the runtime can't check that it reopened the same file. A read-only open that truncates, a no-follow open of a deduplicated or cloud-backed file and `fd-fsync` on a read-only descriptor reopen the file too and fail there in the same way. A plain write still works.
- **Deleting a file mapped by the same process depends on the system, so check the answer.** The runtime asks NTFS for a POSIX delete through `FileDispositionInfoEx`. On current NTFS, as on Linux, that frees the name at once while `fd-mmap-ro` maps the file: a new file of that name is independent, and the map keeps the old contents until you unmap it. Wine refuses the same call instead, so there `sys-unlink` returns `nil`, `fd-unlinkat` returns `-13`, and the file keeps its name and contents until you call `fd-munmap` first. The parity program accepts only those two whole answers on Windows, and Linux still has to free the name. Thread races around a map and an unlink are pinned under Wine, where the unlink either frees the name or changes nothing. When another process maps the file and closes its descriptor, this process's counter does not see that map: under Wine an unlink returns success, the path stays reserved until the other process's map ends, and then the file disappears (real Windows behavior for another process's map is untested). While the program has any file open for reading, each unlink takes an extra system call or two.
- **ACR supports `fd-fallocate-keep-size` on writable disk files.** It reserves space from the start of the file
  through the requested end without moving EOF. A small request near the end of a large sparse file can
  fail with `-ENOSPC`. Existing sparse holes remain unallocated. Windows releases unused space beyond EOF
  when the last handle closes. A reservation already covered by the allocation takes no byte-range lock. For
  standard descriptors 0, 1, and 2, ACR reopens the file while holding a gate shared with ACR standard
  disk writes. If reopening fails, the reservation returns the mapped error. To grow the allocation,
  ACR locks the tail from EOF through the byte before `2^62`, leaving the `fd-flock` byte available.
  The lock allows reads and writes wholly below EOF. Writers outside the gate, including writers in
  other processes, can still get Windows error 33 (`ERROR_LOCK_VIOLATION`) when a write or append
  overlaps the tail during reservation. Reads that reach the locked tail can encounter the same error.
  ACR rechecks EOF under the lock and returns `-EAGAIN` if contention or a shrinking EOF exhausts its retries. Windows
  byte-range locks do not block `SetEndOfFile` or memory-mapped writes from other processes.
- **Stock can't tell where a link leads.** `sys-lstat` reports a symbolic link or junction as a link in both runtimes, but `sys-readlink` returns `nil` for it in stock. ACR reads the target.
- **`fs_safe` confines drive paths on Windows, and refuses the rest.** Either separator separates there, a drive root such as `C:/` bounds how far `..` can climb, and the answer always comes back with `/` and an uppercase drive letter.
  - `resolve-canonical` follows `..\secret.txt` out of the workspace and refuses it, in both runtimes. A candidate on another drive is a refusal too, since that drive's root isn't a prefix of anything in the workspace.
  - Spellings the library can't confine exactly are errors rather than guesses. That covers a share, device or verbatim path (`\\server\share`, `\\?\C:\x`), a drive-relative path such as `C:work`, an alternate data stream (`a.txt:stream`), a reserved device name in any component (`CON`, `nul.txt`, `COM1`, `CLOCK$`), a component Windows would quietly rewrite because it ends in a dot or a space, bytes that aren't valid UTF-8, and a component past 255 UTF-16 code units. The rules apply to the workspace, the candidate, a link target and a directory entry alike, and `windows-path-problem` states them as a pure function.
  - In stock, `realpath-m` still fails closed at a link with `cannot readlink`, because it can see the link but not its target. A junction out of a workspace therefore proves nothing the library will approve, and a walk over one yields no outside file.
  - ACR reads the target. An absolute target such as `C:\data` restarts resolution at its own drive, while a rooted one restarts at the drive of the directory holding the link, so confinement sees where the link really leads.
  - Containment compares canonical spellings as written. A candidate that spells the workspace with different letter case, or with a short 8.3 name, gets a refusal rather than a match. An existing component has to appear in its parent's actual listing, which is what catches the short name, and any answer other than found or not found (a folder that can't be listed, a component that can't be stat'ed) refuses the path at once. A link whose target climbs with `..` after a named component is a refusal as well, because Windows collapses such a target lexically while a physical walk would follow the junction first.
  - **An unlistable parent refuses the parts of a path that exist.** That's the price of catching short names from pure `lib/` code, because the library has no runtime primitive that asks Windows about one entry at a time the way `FindFirstFileW` with a name pattern would, so every existing component needs a parent it can list, up to the drive root. A folder your account can search but not list is common enough under traverse-only permissions, and Windows itself would open the file below it, but `fs_safe` refuses that file instead of guessing what the folder holds. A name that isn't there at all stays missing below the same folder: Windows has already answered "not found" twice under a folder that's still a real directory, and there's no listing to check a name against when nothing exists under it, so `realpath-m` keeps it as a missing trailing component. The drive root is checked first and has to be a real directory either way, since a disconnected mapped drive reports "not found" for the root and for everything below it. One call lists a folder at most once, so a walk over a tree full of junctions doesn't pay for the same listing again and again, and a single link to a share or a device is skipped rather than failing that walk. A folder you've made case-sensitive keeps its `A` and its `a` apart, too: the listing that shows both keeps the names in that one folder exact, while an ordinary folder below either side still shares one listing across spellings.
  - None of this changes Linux. The library asks which host it's on first, and a working directory that went away doesn't change the answer, because a host it can't name refuses everything rather than picking the friendlier rules. A POSIX file really named `..\notes`, `a:b` or `CON` stays an ordinary in-workspace file there. The one POSIX shape it won't name is a root holding an entry really called `.\` while the working directory is unreachable, because the probe's short control finds that entry instead of coming back missing; the host stays unnamed and every path refuses, rather than the library guessing at a host it hasn't identified.
- **Name resolution stays local.** `acr-dns-resolve` handles IPv4 and IPv6 literals plus `localhost`. Any other hostname returns `nil`, because the Windows build never reads `/etc/hosts` or talks to a name server.
- **Signal handling is missing.** `acr-signal-arm` and `acr-signal-wait` don't build under ACR, which stops with `unsupported Windows user target` and the name of the missing routine, such as `rt_acr_signal_arm`. Stock returns `nil` for both.
- **Distributed actors don't work.** ACR rejects `node-listen` while compiling. `make-pid` compiles there, but a pid on another node is always unreachable, so `send` to it raises an error. Stock reads `ALIEN_NODE_COOKIE` from Windows now, and then fails with `Thread spawn/pool error` because it can't start the accept thread.
- **Linux and POSIX machinery.** Unix domain sockets and POSIX shared-memory rings are unavailable. Win64 ACR supports positional ring writes through its dirty-I/O pool. The remaining Linux `io_uring` calls are unavailable on Windows.
- **Distributed actors.** Stock `node-listen` raises `Thread spawn/pool error` pending support for shutting down the accept thread. ACR rejects `node-listen` while compiling. `make-pid` compiles in ACR, but a pid on another node is always unreachable, so `send` to it raises an error.
- **Linux and POSIX machinery is absent.** Unix domain sockets, shared-memory rings and raw `io_uring` don't exist here. ACR rejects them while compiling, while stock returns `nil` or an unavailable handle.
- **There's no JIT and no sandbox.** A program that needs `!jit` fails with `capability not supported on target: jit` under both runtimes.

Nothing in this section comes with a date. Treat it as the current state and check the probe test if you need to know whether it changed.

## Libraries and C

Stock can build a C library. Save this as `fib.aln`.

<!-- guide-test: file fib.aln -->
```aln
(def fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

(def entry ((n i64)) -> i64 (fib n 0 1))

(export-c "alien_fib" entry ((n i64)) -> i64)
```

Compile the object and its header together.

<!-- guide-test: compile-lib -->
```sh
build/alien --target win64 --lib --file fib.aln \
  --out-obj fib.obj --emit-header fib.h
```

Link `fib.obj` into a C or C++ host with the same three system libraries. The host calls `alien_lib_init()` first, detaches each calling thread with `alien_lib_thread_detach()`, and calls `alien_lib_shutdown()` last. Continuous integration builds exactly that shape with `cl.exe` and runs it.

- The header declares your exports plus six lifecycle functions. The POSIX `ext-bytes` host-mapping exports aren't part of a Windows library.
- `extern-c` works in stock, so a program can call `GetCurrentProcessId` or any other Win32 function you declare. Raw-pointer `ffi-*` forms also compile in stock.
- ACR refuses all of it. `extern-c` gives `acr-coff: unsupported instrumentation or foreign interface`, and `--lib` isn't an accepted flag.
- A DLL exports the library surface by itself. The object names its lifecycle functions and every `export-c` function for the linker, so `/dll /noentry` is enough, with no `/export:` flags and no `.def` file. Runtime internals stay hidden.
- `--link-shared` writes such a DLL in one step when a Windows linker and the import libraries are available. It keeps only the DLL, so load that one with `LoadLibrary` and `GetProcAddress`. To link a host against an import library, link the `--out-obj` object yourself and keep the `.lib` that the linker writes beside the DLL.
- When you unload a DLL, join every thread that called into it first. Then shut the library down and unload it.

The [Multi-Target Guide](multi-target.md) owns the full C ABI, including argument limits, error sentinels and callbacks.

## How Windows Differs From Linux

- **Paths belong to Windows.** Alien sends UTF-8 strings to the wide Win32 entry points as UTF-16, so a path doesn't depend on the console code page, and long paths get the prefix Windows needs. Both separators work in the paths you pass, while `sys-getcwd` and the first entry of `sys-argv` come back with backslashes and a drive letter. A component that Windows would quietly change, such as one ending in a dot or a space, is refused instead. The [API reference](api-reference.md) has the full path rules, including what a concurrent change can redirect.
- **Archives refuse device names on every system.** Windows opens a file called `NUL`, `aux.txt` or `COM1` as a device. `compress.archive`, `zip_checked` and `tar_checked` therefore refuse such a name when they pack and when they unpack, also on Linux. They refuse `COM` or `LPT` before bytes that aren't valid UTF-8 too, since other character sets store a superscript 1, 2 or 3 that way. The rule covers character sets that keep ASCII letters and store superscripts as invalid UTF-8. It does not cover EBCDIC (in code page 037, the bytes `C3 D6 D5` read as `CON`), Johab (its superscripts `DD 98`, `DD 99` and `DD 9A` are valid UTF-8 for U+0758, U+0759 and U+075A), UTF-7 or modified UTF-7 (both write the superscripts in ASCII). A caller that decodes names must check the final decoded path.
- **Text stays bytes.** `write-file` writes exactly what you gave it and `print` ends a line with LF, with no CRLF translation anywhere. `read-line` is the one exception, and it strips a trailing CRLF for you.
- **Arguments keep their shape.** The runtime parses the Windows command line itself, so arguments with spaces, quotes, a trailing backslash, an empty argument and non-ASCII text all arrive intact. Continuous integration checks that on real Windows.
- **Permission bits are a summary.** Windows doesn't store POSIX modes, so `sys-stat` reports `0100644` for an ordinary file and `0100444` for a read-only one. Don't build a security check that accepts a file on that number. The AlienKey command-line tool needs private files, so every command but `gen` [is refused on Windows](os/os-vault.md#store-file-permissions-toolsalienkeyaln).
- **Error numbers are translated.** Descriptor calls return negative POSIX-style numbers, so a missing file is `-2` and an unsupported call is `-38`. The original Win32 error doesn't reach your program.
- **Errors are often blunt.** Several missing stock features raise `File I/O error` with no detail. When you see that on Windows and not on Linux, suspect this guide's missing list before you suspect your code.
- **Deep recursion ends cleanly.** A program that recurses too far raises a catchable `Stack overflow` instead of crashing the process, in both runtimes.
- **Hashes run in software.** The Windows runtime leaves out the System V SHA-NI and SSE4.2 leaves, so SHA-256, SHA-1 and CRC32C take portable paths. Results match Linux, but don't carry a Linux hash benchmark over to Windows.
- **There's no POSIX shell to lean on.** ACR programs can start Windows programs, but much of `lib/sh.aln` runs `/bin/sh`, `env`, `rm` or `chmod`, and those don't exist on Windows. Scripts that depend on them need real changes, not a flag.

## Native Tools

On Linux, bare `make windows-host` cross-builds COFF `.obj` files. Pass `WINDOWS_HOST_FLAGS='--linker ... --lib-path ...'` to also link `alien.exe`, `alien-run.exe`, `alien-fmt.exe` and `alien-compiler.exe`. The tools have run only under Wine, and no package is published.

- The driver accepts a closed set of options. It compiles one file to an object, links a console program through `link.exe` or `lld-link.exe`, runs scripts and formats them.
- Libraries, other targets, `-O0`, `-Os`, debug information and `--caps` aren't in that set. Some macros aren't either, because Windows has no in-process sandbox for the compiler to evaluate them in.
- Cross-compile anything you intend to ship. The [native host build](multi-target.md#native-windows-x64-host-build) owns the build commands, the linking contract and the exact limits.

## How Windows Is Tested

Real Windows decides what ships, and the two runtimes don't get the same amount of it. You should know that difference before you rely on either one.

- **Stock runs on code changes.** The `windows-x64-stock` job in [`multi-target.yml`](../.github/workflows/multi-target.yml) runs for every push to `main`, for `v*` tags and for pull requests. Pull requests that change only the changelog, reports or agent guides go through `docs-fast`. The stock job links programs at `-O1`, `-O2` and `-Os` with both linkers, runs them on Windows 2025, links a `--lib` object into a C host, builds DLLs with both linkers and counts their exports, and checks that the disabled installer still refuses to run.
- **ACR runs on demand.** [`windows-acr.yml`](../.github/workflows/windows-acr.yml) runs on manual `workflow_dispatch` or on pushes to `win-acr-live-*` branches. Ordinary pushes to `main` leave this job idle. It cross-builds actor and subprocess programs on Linux, including fault and detector variants, then links and runs them on hosted Windows with both linkers at `-O1` and `-O2`. The same job runs a stock file test there, because Wine doesn't enforce the Windows path limit.
- **The live suite checks multicore parity.** Both stock and ACR test executables link with `/stack:8388608` to reserve 8 MiB for the main thread's stack. Stock pool and GC cases run on the calling thread, where the default 1 MiB reserve can overflow during inline future tests, including the failed-future-runs-once case. The job checks the stock stack reserve in the PE header and checks that both builds import `kernel32.dll`. ACR uses `WaitOnAddress` and `ConvertThreadToFiberEx`, and the stock import table must omit them. The ACR cases check pool, GC and actor results over multiple scheduler widths. The runner counts threads whose start addresses are inside the child executable, which excludes OS and Wine background threads.
- **Strict CET requires active shadow stacks.** When strict shadow stacks are inactive, the runner prints a specific skip line for `fiber-abi/strict-cet`. The CI job checks the log against the runner's case count. Every counted case must pass except for that one exact skip. Coverage notes and reported child skips stay outside the case count.
- **The native tools get no Windows check on a merge.** Their regular suites run on Linux, and drive the tools under Wine when Wine is present. [`windows-host.yml`](../.github/workflows/windows-host.yml) can link and exercise them on a hosted Windows machine, but only from a manual dispatch or a `win-host-live-*` branch.
- **Objects get checked on Linux too.** The multi-target suites validate COFF structure, unwind records and DWARF sections with LLVM tools, and they run some linked programs under Wine when Wine and the MinGW import libraries are installed. Those Wine checks print a skip line in continuous integration, because that image doesn't install Wine.
- **This guide has its own test.** [`win64_guide_test.aln`](../tests/multi_target/platforms/win64_guide_test.aln) extracts the commands above, runs the Linux and Wine ones, checks the Windows link lines against the two workflows, checks that DLLs export their surface, and compiles the feature probes for both runtimes. It runs with the other multi-target suites, where the Wine steps skip visibly.

Wine deserves one more warning. Its fibers, sockets and scheduling aren't the real thing, and the project has seen Wine-only timeouts and CPU-share failures in programs that pass on Windows. A Wine failure is a reason to test on Windows. It isn't proof by itself.

## Reporting a Problem

Open an issue at [github.com/alienlang/alien/issues](https://github.com/alienlang/alien/issues). A Windows report is much easier to act on when it answers these questions.

- **Which runtime, and which link recipe?** Stock or `--acr`, `link.exe` or `lld-link`, and the exact compiler and linker commands. Optimization level matters too.
- **What did the program look like?** The smallest `.aln` file that still shows the problem.
- **What happened, word for word?** The full error, the exit status and any output. For a compile failure, the first `unsupported Windows user target` line is the useful part.
- **Real Windows or Wine?** The Windows version, or the Wine version, plus whether the same program works on Linux.
- **Which Alien?** The release, or the commit of the checkout you built from.

If a feature in the missing list blocks you, say which program needs it. That carries more weight than a request for the feature in the abstract.
