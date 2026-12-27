# Alien `audio_rt` Web AudioWorklet Runtime (`ext/audio_rt/web/`)

Zero-dependency ES modules implementing the Web AudioWorklet host glue and capture-generation controller specified in [docs/designs/audio/alien-audio-dsp-design.md](../../../docs/designs/audio/alien-audio-dsp-design.md) (sections 5.6, 8.3, and 8.5).

## Modules

- **`adsp_ring.mjs`**:
  - Canonical layout/header/ring/mailbox bounds validation (`validateManifestLayoutBounds`) shared by both sides of the AudioWorklet handshake;
  - §5.5 event-batch validator (`classifyEventUnit`, `validateEventBatch`, `snapshotEvents`) shared across main thread and worklet processor;
  - `SharedRingProducer` for COOP/COEP `SharedArrayBuffer` mode (`Atomics.load` / `Atomics.store` on the slab header; `position()` returns `-1` when stopped or slab invalid);
  - `UnsharedGrantProducer` for non-isolated `ArrayBuffer` MessagePort mode (demand-driven single-grant protocol with relative offsets in `[0, 2^30)` and bounded whole-unit overflow drops).
- **`adsp_processor.mjs`**:
  - `createAdspProcessorClass(...)` and `registerAdspProcessor(...)` implementing `AudioWorkletProcessor`;
  - Resolves ordered bus roles (`audio`, `capture`, host-generated `validity`) directly from `manifest.buses`, verifies all 22 wasm32 exports and every scalar/indexed getter (`io_in_offset`, `io_out_offset`, `table_stage_offset`, `bank_stage_offset`) against the manifest *before* calling `init(sampleRate)` or setup writes, validates exact `setupParams`/`setupTables`/`setupBanks` lengths/bounds before writing linear memory, and fails closed on any mismatch;
  - Preallocates all typed-array views once so steady-state `process(inputs, outputs, parameters)` has zero source-level allocations, closures, or view creations on fixed-quantum `shared` and idle `unshared` paths (view resizing on quantum-size changes and live unshared MessagePort answers are excluded from zero-collection claims);
  - Evaluates §8.5 capture-generation markers in `[2^23, 2^24)` across every frame of each quantum and populates the host-generated capture-validity channel.
- **`adsp_main.mjs`**:
  - `detectVariant`, `sha256Hex` (pre-compile SHA-256 verification over a private byte copy via WebCrypto `crypto.subtle.digest`), `buildWorkletNodeOptions`, and `createAdspWorklet` (per-bus mixing `GainNode`s wired only after `ready`, output-only `numberOfInputs: 0`, `DataCloneError`-gated bytes fallback, single-flight 4-step retirement with bounded ack timeout and 2-point diagnostic probes);
  - `CaptureController` implementing §8.5 chain vs. attachment separation, strict per-connection generation numbers in `[2^23, 2^24)`, chain-local `ConstantSourceNode.start(0)`-before-connect / disconnect-before-stop ordering, node-scoped retirement, and live node replacement preserving track attachments.

## Browser Usage Prerequisites

1. Register the worklet module once on the target `AudioContext` before calling `createAdspWorklet`:
   ```js
   await audioCtx.audioWorklet.addModule("/path/to/ext/audio_rt/web/adsp_processor.mjs");
   ```
2. For microphone capture (§8.3), request the track with browser processing disabled and log `track.getSettings()`:
   ```js
   const stream = await navigator.mediaDevices.getUserMedia({
     audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false },
   });
   const [micTrack] = stream.getAudioTracks();
   console.info("effective capture settings:", micTrack.getSettings());
   handle.captureController.attach(micTrack);
   ```

## Why the Host Glue Stays JavaScript

Kernel DSP runs as WebAssembly emitted from `lib/audio_rt/`, including parameter smoothing, metering, ring consumption, and every kernel state transition. Hot-swap rack compensation delay and crossfade remain in JavaScript alongside the AudioWorklet host glue, because `adsp_processor.mjs` applies per-sample compensation delay through per-slot rings when rack latency requires it, builds a raised-cosine fade table, and mixes the outgoing and incoming slot outputs during a swap. A 2026-12-26 audit of all 1,547 lines found no part that a separate Typed Alien-S helper could take over without costing more than it saves.

- **The pure-looking logic operates on JavaScript values.** Event grammar, layout bounds, and bus resolution validate caller objects, and their contract covers getters that flip between reads, `Proxy` read counts, `WeakMap`-branded frozen banks, `BigInt` and non-finite fields, and exact error strings. Encoding those objects for a helper memory repeats every field check in JavaScript, so the marshalling roughly replaces the validation instead of removing it.
- **The real-time path still crosses memory boundaries.** In shared mode, slot cursors already share a `WebAssembly.Memory`, since `_bindCursors` imports a slot's shared memory directly and its atomic cursor access needs no extra copy. Browser I/O channel samples still cross the JavaScript-to-WebAssembly boundary via TypedArray `.set()` copies, and each slot's I/O views live in that slot's own `WebAssembly.Memory`. Because a two-slot hot-swap crossfade combines outputs from two distinct slot memories (plus the browser channel arrays), compensation delay and crossfade span two separate slot memories regardless of whether a helper is linked into one slot or kept standalone. The checked slice ABI also passes lengths as `i64`, which JavaScript can only supply as `BigInt`, and avoiding that means raw pointers without bounds metadata.
- **A helper module would break the content security policy fallback.** A worklet that cannot compile WebAssembly still accepts a pre-compiled kernel today, and the test suite pins that behavior along with a count of one helper compile attempt. Requiring another compilation inside the worklet would turn that supported case into a startup failure.
- **The asset set is pinned.** The Studio build copies exactly these three modules, while its publisher and the browser test pin them in the required-asset sets they validate, so a linked helper would either change every consumer's asset list or ship as generated bytes embedded in the JavaScript it was meant to shrink. Typed Alien-S for `wasm32-none` emits a relocatable object that still needs a linker before a browser can load it.

Moving this logic into Alien remains worthwhile when one of three things lands first: kernel exports from `lib/audio_rt/` that validate and mirror events inside the slab the processor already holds, a JavaScript backend for pure Alien, or a build step that compiles a helper on the main thread and transfers the module through `processorOptions` while updating every consumer's assets. Until then, the honest floor is the current three modules.

## Verification

- `tests/audio_rt/web_worklet_test.aln` (wired into `make test-audio-rt`) compiles live audited `.wasm` bundles with explicit manifest `buses` and drives `ext/audio_rt/web/*.mjs` through the thin host shim `tests/audio_rt/web_worklet_shim.mjs` on Node (V8) and Bun (JSC). The shim drives the live host objects (including linear-memory comparison and object-identity checks that cannot cross JSON) and returns raw results for the Alien drivers to validate:
  - Full functional, startup fail-closed, setup bounds, SharedRingProducer-vs-Wasm differential conformance, unshared single-grant, retirement, and §8.5 capture-generation controller test matrix, down to the raw event logs behind each ordering check;
  - Separate-process `node --trace-gc --max-semi-space-size=1` gate verifying a positive warmup GC control, **zero observed GC collections** across 1,000,000 quanta (128,000,000 frames) for both `shared` and zero-event `unshared` variants, and a negative control proving intentional in-window allocation fails the gate. The Alien driver also checks the processor counters the shim reports, and self-tests that check against bad counter rows.
- `tests/audio_rt/web_worklet_browser.aln` adds the live `[BROWSER]` runs, which the same test also runs, with `web_worklet_browser_shim.mjs` serving the loopback pages and driving Playwright or headless Chrome over CDP -- Chromium by default, with Firefox and WebKit selectable through Playwright. It certifies the OfflineAudioContext worklet under both COOP/COEP and standard headers, plus the real Studio page, and prints `[SKIP]` when the host has no browser to drive, instead of claiming a browser pass.
