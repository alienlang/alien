# Windows Runtime Benchmark

Alien programs pass a large correctness suite on real Windows. Nobody knew whether they were fast there, and a runtime can be entirely correct while one path quietly costs fifty times what it costs on Linux. This suite looks for those paths.

## At a Glance

- One program, [`win64_runtime_bench.aln`](win64_runtime_bench.aln), covers 26 operations and builds unchanged for Linux and Windows, with actors and with the stock runtime.
- Every measurement calibrates toward about 60 ms a repetition and reports the median and spread of 7, so a slow path cannot turn the run itself into an afternoon.
- [`windows-bench.yml`](../../.github/workflows/windows-bench.yml) runs it on hosted Linux and hosted Windows at `-O2`, then ranks Windows time over Linux time.
- No number can fail the workflow. A run that crashes, exits with an error or loses a measurement can, because that deserves a different response.

## Running It

Dispatch the workflow by hand, or push a `win-bench-*` branch. It deliberately does not run on pull requests or on a schedule, since hosted machines are shared and their numbers move around too much for a gate.

The comparison lists the largest gaps first, with the spread beside each ratio. Read `cpu_integer` before anything else. The two hosted machines are not twins, and part of any gap may simply be the processor, which is exactly what that first measurement is there to reveal. Skips, errors and measurements that only one side has follow at the end. A repeated measurement, a malformed time, a line with a missing or repeated field or an unknown status, or a measurement that a side never mentions means the files are not two whole runs, and the comparison fails after printing what it could. It knows all 78 measurements of the workflow by name (26 each for actors on one worker, actors on four, and stock), so two files that lost or renamed the same one fail as well. It refuses a file with more than 256 result lines outright. `compare_win64_bench -- --self-check` runs its own examples. One run points at the runtime paths worth reading; it does not settle anything.

Locally, the program takes a work directory, `acr` or `stock` to match its build, the worker count (`1` to `256`, or `0` for `stock`), and its own path. It refuses anything else:

```bash
build/alien --acr -O2 --lib-dir lib --lib-dir bench/win64/caps_full \
  --file bench/win64/win64_runtime_bench.aln --bin /tmp/win64_runtime_bench
ALIEN_ACR_WORKERS=4 /tmp/win64_runtime_bench -- /tmp/bench-work acr 4 /tmp/win64_runtime_bench \
  | grep '^WIN64_BENCH'
```

The program replaces its own files from an earlier run. It stops with status 1 when a symbolic link, or anything else that is not a plain file, stands where one of them belongs, because writing through a link would change something outside the work directory.

The pipe matters more than it looks. Printing is one of the measurements, and a redirected file would measure the file system instead. Wine is useful for proving that a Windows build runs, and its numbers still say nothing about Windows speed, so nobody should quote them.

## What the Measurements Separate

- **The machine and the heap:** integer work, clock reads, transient allocation, and retained allocation that collection has to walk.
- **Actors:** spawn and exit, message round trips, and one-way throughput, for small values and for 8 KiB payloads. Throughput counts only once the sink has drained, because queueing quickly is not the same as delivering quickly.
- **Timers and fairness:** an empty poll, a one-millisecond wait, waves of 128 timers, and ping latency beside 32 busy actors. That last one can look dreadful while every throughput line looks fine.
- **Files:** open and close, whole-file read and write, descriptor read and write, `fd-pread`, stat, and listing 256 entries. High-level and descriptor calls get separate lines, since Linux and Windows disagree about which of them belong on a dirty pool.
- **Other processes and the network:** loopback TCP connection setup and round trips, printing short lines to a pipe, and starting a child where the runtime allows it.

## Who Measures, and What Failure Leaves Behind

With actors, each measurement gets a fresh actor. Native main has its own mailbox lane and never gets preempted, so measuring from main would flatter exactly the paths this suite exists to compare. Stock Windows cannot spawn, so the stock runtime measures from native main on both systems, and its ratio never mixes the cost of an actor into the cost of Windows. Every line names its `driver`, and the comparison refuses to pair two different ones.

A failed measurement prints an error line and the suite moves on, but only once its sockets and files are closed and its helper actors are provably gone. A socket that will not close counts as a failure too, on either end of the connection, and so does a clock that steps back. Late messages go to an actor that no longer exists. A helper that survives even a kill signal, or a file or socket that will not close, ends the run with status 1, since 32 forgotten busy actors, for example, would distort every number after them.

## Calls a Runtime Does Not Have

A missing call prints a skip line with its reason, and the comparison repeats it at the end. A call that exists but answers wrongly, such as a read that comes back one byte short, is an error and never a skip. The run also stops with status 1 at the start when `sys-exec` exists but cannot start a child, for example because too few descriptors are left. `fd-pread` and `sys-exec` need one extra step, because the Windows actor compiler rejects a program that merely mentions either name. They live in a small `bench_caps` module with two twins, [`caps_full`](caps_full/bench_caps.aln) and [`caps_win_acr`](caps_win_acr/bench_caps.aln), and only the build's `--lib-dir` changes. Once the Windows actor runtime grows both calls, somebody should delete the twin.

The stock runtime skips every measurement that needs a second actor, TCP included, on Linux as well as on Windows. What remains is the processor, clock and heap, the empty poll and the one-millisecond wait (`timer_poll_0ms` and `timer_1ms`, which need no other actor), files (positional reads and directory listing included), and printing. Stock Linux also measures process start, which stock Windows skips. Those lines are worth having anyway, since they separate the platform layer from the actor runtime sitting on top of it.
