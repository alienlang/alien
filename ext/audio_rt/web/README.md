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

## Verification

- `tests/audio_rt/web_worklet_test.aln` (wired into `make test-audio-rt`) compiles live audited `.wasm` bundles with explicit manifest `buses` and drives `ext/audio_rt/web/*.mjs` through `tests/audio_rt/web_worklet_harness.mjs` on Node (V8) and Bun (JSC):
  - Full functional, startup fail-closed, setup bounds, SharedRingProducer-vs-Wasm differential conformance, unshared single-grant, retirement, and §8.5 capture-generation controller test matrix;
  - Separate-process `node --trace-gc --max-semi-space-size=1` gate verifying a positive warmup GC control, **zero observed GC collections** across 1,000,000 quanta (128,000,000 frames) for both `shared` and zero-event `unshared` variants, and a negative control proving intentional in-window allocation fails the gate.
- Live `[BROWSER]` AudioWorklet runs (Chromium, Firefox, Safari) are not yet implemented in this slice and remain uncertified until a real browser runner is wired.
