# AlienOS Web Glue Audit (2026-12-26)

## At a Glance

- **0% page growth and no slower path:** among the candidates inventoried here, none that was prototyped or screened
  against the bridge floor clears both bars through the current bridges.
- **4.9x to 9.8x slower:** a Wasm hex encoder lost to the JavaScript original at every size reported below.
- **About 17x slower:** even a stateless resampler lower bound lost before it carried the real phase and pending samples.
- **Only 8.8% of the bytes look separable as pure logic:** the rest mostly owns browser objects, lifetimes and effects.

The useful split is already in place. Alien owns the desktop layouts, view models, URL and Wasm admission checks,
presentation and input decisions, consent rules, package layout checks, PNG helpers and browser store framing.
JavaScript turns those decisions into DOM nodes, workers, storage transactions, media tracks and network requests.

Moving the small pieces left over would mostly add a JSON call around work that JavaScript finishes in less time
than the call itself takes. This report records that boundary so the next migration pass does not have to measure
the same candidates again.

## Scope and Method

- **Audited commit:** `266f6ff51e524a499c6eb75821a8f9f4a29a3116`. Every total and line range below comes from that commit,
  not from a working tree.
- **Files:** all 28 tracked `.mjs` files under [`examples/alien_os/`](../../examples/alien_os/).
  - The set covers the desktop, the standalone OS demo, the top-level persistence, HAL and network bridges, the boot-package lab and the wireless lab.
  - It totals 3,729 physical lines and 426,323 bytes.
- **Counting:** the audit counted identifiable ranges of separable pure or mostly pure logic.
  - The count is a generous upper bound, because a range can stay in even when a line in it calls `ui()` or makes a `Blob`.
  - [Counted Ranges](#counted-ranges) lists every file and inclusive line range, with the lines and bytes for each file.
    Extracting those ranges from `git show 266f6ff51e524a499c6eb75821a8f9f4a29a3116:<path>` and counting bytes with
    their line endings reproduces each subtotal.
  - Physical lines are a rough measure here because several desktop files pack long expressions onto one line.
  - Bytes are the steadier comparison, so this report gives both.
- **Timing:** Node v22.23.4 medians from seven warmed rounds, on one x86_64 AMD EPYC 9D64 88-Core Processor.
  - The desktop measurements used the production `alien_desktop_ui.wasm` build and the real `ui()` bridge.
  - That bridge stringifies JSON, allocates and scrubs Wasm buffers, calls `ui_call`, then decodes and parses the reply.
  - A reply over the first 16 KiB buffer makes the bridge run the operation again with the requested capacity.
  - Two larger candidates got temporary Wasm prototypes. The small ones were timed in JavaScript and screened against the
    measured bridge floor, while secret-bearing and isolated-context code was excluded by its boundary instead.
- **Size:** raw bytes and deterministic `gzip -9n` bytes for the unchanged UI module and for temporary prototypes.
  - The unchanged module came from `ALIEN_DESKTOP_DIST=dist/alien-os-desktop ./build/alien-run --lib-dir lib examples/alien_os/desktop/build_desktop.aln`.
  - It measures 240,365 raw bytes with `wc -c dist/alien-os-desktop/alien_desktop_ui.wasm`, and 98,232 bytes with
    `gzip -9n -c dist/alien-os-desktop/alien_desktop_ui.wasm | wc -c` under gzip 1.13. The `-n` flag keeps the original
    name and timestamp out of the header, so the filename cannot move the result.
  - The prototypes used the UI module flags from that builder: `./build/alien --target wasm32-web --lib -O1 --wasm-compact --wasm-strip --wasm-no-eh --wasm-max-pages 2048 --lib-dir examples/alien_os/desktop --lib-dir examples/alien_os/desktop/apps --lib-dir lib`, with `--file` naming the temporary entry and `--out-obj` naming its Wasm output.
  - Both temporary prototypes (a Wasm hex encoder and a Wasm linear 44.1 to 48 kHz resampler wired through the same `ui_call` JSON bridge) and the 7-round Node timing driver were throwaway scratch harnesses removed after measurement rather than checked into the repository. Their size deltas (+38/+5 bytes for hex and +490/+209 bytes for the resampler) and timing medians are therefore recorded as scratch-prototype measurements from this audit session.

## Inventory

- **Separable pure or mostly pure logic:** 390 lines, or 10.5% of the lines.
  - Those ranges take 37,578 bytes, or 8.8% of the bytes.
- **Near an always-bound desktop UI module:** 124 lines and 15,899 bytes.
  - Audio meter math, the 44.1 to 48 kHz resampler, decoder-pool state, view geometry, hex codecs and input state sit here.
  - Persistence option, compare-and-swap and wire-field checks also sit here, along with sync verdicts, bounded stream
    buffering, PNG export and package splitting, and small gesture, template and effect-dispatch helpers.
- **Inside isolated worker or worklet contexts:** 160 lines and 8,528 bytes.
  - This group holds worklet credits, PCM conversion, chime parameters and synthesis, worker CID and replay tracking,
    a PNG header check, and the ADSP message and quantum handling that coalesces meter snapshots.
  - Some contexts eventually hold a purpose-built Wasm module, but none holds the desktop UI bridge.
- **In standalone or optionally bound bridges:** 98 lines and 11,848 bytes.
  - V2 fetch checks, HAL clock and watchdog rules, demo region and text handling and boot-package report shaping make up most of it.
  - The network, HAL and demo helpers also work in Node without first binding a compatible Wasm module. The boot-package
    lab is different: `loadBpkLab` compiles, instantiates and initializes its Wasm module before it exposes any report
    method, so that report shaping sits beside an already-bound purpose-built module, just not the desktop UI module.
- **Secret-bearing vault codecs:** 8 lines and 1,303 bytes.
  - These are not conversion candidates because passwords, recovery material and backup bytes must not enter the UI module.
- **Everything else:** 3,339 lines and 388,745 bytes.
  - Most of it is browser API glue or orchestration around live JavaScript objects.
  - The remainder includes imports, comments, constants, error shaping and thin adapters around Alien decisions.

### Counted Ranges

Paths below are relative to `examples/alien_os/`, ranges include both endpoints, and each file bullet ends with its
total lines and bytes. The four groups add up as 124 + 160 + 98 + 8 = 390 lines and
15,899 + 8,528 + 11,848 + 1,303 = 37,578 bytes.

- **Near an always-bound desktop UI module (124 lines, 15,899 bytes):**
  - `desktop/web/desktop_audio_monitor_ui.mjs` L5-L19: 15 lines, 1,955 bytes.
  - `desktop/web/desktop_core.mjs` L5-L13, L45, L95-L96, L104, L233-L234: 15 lines, 1,761 bytes.
  - `desktop/web/desktop_fs_bridge.mjs` L7-L8: 2 lines, 256 bytes.
  - `desktop/web/desktop_fs_lab_ui.mjs` L7: 1 line, 195 bytes.
  - `desktop/web/desktop_fs_sync_bridge.mjs` L12-L16: 5 lines, 908 bytes.
  - `desktop/web/desktop_media_bridge.mjs` L69-L81, L213-L222: 23 lines, 2,428 bytes.
  - `desktop/web/desktop_store_bridge.mjs` L13-L22: 10 lines, 1,378 bytes.
  - `desktop/web/desktop_v2_store_ui.mjs` L10-L14: 5 lines, 417 bytes.
  - `desktop/web/desktop_wm_input.mjs` L15-L17, L48-L71: 27 lines, 3,246 bytes.
  - `web_fs_persist.mjs` L9-L14, L18-L25, L171-L172, L174-L178: 21 lines, 3,355 bytes.
- **Inside isolated worker or worklet contexts (160 lines, 8,528 bytes):**
  - `desktop/web/desktop_adsp_processor.mjs` L2-L4, L35-L62: 31 lines, 3,157 bytes.
  - `desktop/web/desktop_worker.mjs` L6-L7, L9-L16, L65-L66: 12 lines, 1,060 bytes.
  - `desktop/web/desktop_worklet.mjs` L10-L79, L107-L123, L138-L147, L151-L170: 117 lines, 4,311 bytes.
- **In standalone or optionally bound bridges (98 lines, 11,848 bytes):**
  - `bpk_lab/web/bpk_lab.mjs` L14-L33: 20 lines, 3,033 bytes.
  - `web/os_demo.mjs` L12-L18, L94-L96: 10 lines, 886 bytes.
  - `web_hal_bridge.mjs` L4-L35: 32 lines, 4,094 bytes.
  - `web_net_bridge.mjs` L11-L17, L20-L25, L150-L172: 36 lines, 3,835 bytes.
- **Secret-bearing vault codecs (8 lines, 1,303 bytes):**
  - `desktop/web/desktop_vault_runtime.mjs` L7-L14: 8 lines, 1,303 bytes.

### What JavaScript Must Own

The browser gives JavaScript the DOM, canvas, events, fetch streams, Web Locks, OPFS, IndexedDB, Web Crypto,
timers, workers, audio worklets, media tracks and downloads. Those APIs return live objects and promises, and
the code has to preserve their identity, ordering, cancellation and failure behavior.

Several checks also have to stay outside the module they check. For example, the demo validates Wasm regions
before it trusts an allocator result, while vault code scrubs linear memory after secret-bearing calls. Asking
the checked module to approve itself would weaken the boundary.

Import order closes another apparent route. The desktop page imports its JavaScript modules before it binds
`alien_desktop_ui.wasm`, so exported scenario, preset and band tables cannot come from `ui()` at import time.
Making those exports lazy would change their public shape and would not remove the wrappers that callers need.

## Measurements

### Bridge Floor

An empty `ui('crc32c')` call took **4.9 us**. That is close to the floor for any new desktop UI operation,
before the operation receives a useful argument or returns a useful object.

- **Audio meter model:** 1.25 us in JavaScript, so the bridge alone costs about 3.9x the whole function.
- **View qualification:** 0.015 us in JavaScript.
- **Decoder-pool cycle:** 0.006 us in JavaScript.
- **V2 restricted-header check:** 0.459 us for four headers in JavaScript.
- **Visible-text cleanup:** 0.833 us for about 200 characters in JavaScript.
- **Worklet credit cycle:** 0.007 us in JavaScript, with no UI module in that worklet.

The exact ratios for the sub-microsecond rows are not important. Each function is far below the cost of
crossing the boundary, and several run on pointer, frame, audio or storage paths where extra allocation is
particularly unwelcome.

### Hex Encoding

A temporary `hex` operation reused the existing Alien encoder. It matched `bytesToHex` on deterministic
pseudo-random inputs at 0, 28, 32, 512, 1,024, 4,096, 16,384, 65,536, 131,072 and 2,097,152 bytes.

- **32 bytes:** 8.8 us through Wasm against 0.9 us in JavaScript, or 9.8x slower.
- **4,096 bytes:** 494.7 us through Wasm against 101.3 us in JavaScript, or 4.9x slower.
- **65,536 bytes:** 16.46 ms through Wasm against 2.38 ms in JavaScript, or 6.9x slower.
- **131,072 bytes:** 32.44 ms through Wasm against 4.47 ms in JavaScript, or 7.3x slower.
- **UI module:** 240,403 raw bytes and 98,237 `gzip -9n` bytes with the operation, against 240,365 and 98,232 without it.

The wrapper would also have to stay in JavaScript. More importantly, the same helper encodes host nonces and a
vault backup body, so routing every caller through the stateless UI module would break the secret boundary.
A public-data-only variant would still be several times slower.

### Audio Resampling

The full JavaScript resampler took **25.8 us** for a 960-sample block. A temporary Alien version took
**430.2 us** through `ui()`, and decoding its hex result in JavaScript brought the total to 515.3 us.

That prototype was deliberately favorable to Wasm. It started at phase zero for every block and omitted the
previous sample, pending output and counters, so an exact version would have to move still more state across
a stateless JSON boundary. The prototype added 490 raw bytes and 209 `gzip -9n` bytes to the UI module before any
of that state handling.

## Candidate Decisions

- **Desktop audio, geometry, decoder and input state:** keep in JavaScript because each operation is smaller than the bridge floor or runs beside live DOM measurements.
- **Persistence and package checks:** keep beside OPFS, IndexedDB, streams and typed arrays, where the code must read caller fields once and preserve exact JavaScript error types.
- **Worklet and worker logic:** keep self-contained because digest pins, real-time quanta and transferable buffers define those contexts.
  - Their import rules aren't uniform, so zero imports isn't the reason by itself. Some modules must have none, but
    `desktop_worker` requires an `env.memory` Wasm import and links the port functions beside it, while
    `desktop_vault_worker` carries a JavaScript module import from the vault runtime even though its vault Wasm must have none.
- **Network and HAL checks:** keep in their bridges because the checks guard browser normalization and the modules do not require a bound UI instance.
- **Standalone labs:** keep loaders and report shaping beside fetch, timing, DOM controls and trap recovery.
- **Vault codecs and secret state:** keep outside the UI module without exception.

That conclusion covers only the candidates inventoried above, through the bridges that exist at the audited commit.
Hex encoding and resampling got prototypes, the smaller desktop functions were screened against the bridge floor, and
the remaining groups were ruled out by their context or secret boundary rather than timed as conversions. It doesn't
say that a batched typed interface, a purpose-built worklet module or new Alien-native code couldn't clear both bars.

No code changed as a result of this audit. A throwaway scratch check using a frozen 256-entry JavaScript hex
lookup table ran faster on large public buffers (about 3.5x in our 64 KiB scratch run, varying with buffer size
and loop shape), but it would add JavaScript bytes rather than convert them, so this change does not include it.

## When to Revisit

A typed binary batching interface could change the calculation, especially if it lets one call cover a frame,
an audio block or a storage transaction without JSON and hex. Faster Alien string and byte loops could also
matter. Until one of those exists, the better migration target is any new layout, parser or policy decision
that can start in Alien and cross the boundary once, beside work that already does.
