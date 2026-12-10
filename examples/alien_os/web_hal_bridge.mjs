// examples/alien_os/web_hal_bridge.mjs -- HW-HAL T3-Wasm Host Bridge (Section 8)
//
// Binds the AlienOS T3-Wasm broker cores to browser/host primitives:
//   - monoUs() / coarseMonoUs(): performance.now() -> checked 52-bit integer microseconds
//   - wallMs(coarse): Date.now() HOST-TRUSTED wall time (quantized to 10 ms when coarse)
//   - sampleHostEntropy(n): draws HOST-CSPRNG bytes via crypto.getRandomValues and feeds
//     opts.onEntropySample({ srcKind: 7, sampleSeq, bytes }) into the os_rng broker
//   - getRandomBytes(n): routes strictly through opts.releaseGate(n) (os_rng + Root 17);
//     fails closed when no broker release gate is bound
//   - Worker heartbeat watchdog: registerWorker / heartbeat / pollWatchdog -> worker.terminate(),
//     rejecting late heartbeats received after the existing deadline
//   - Page-lifecycle power hooks: beforeunload / pagehide
// Every integer crossing the bridge passes assertSafeHalInt ([0, 2^52 - 1]).

export const HAL_MAX_SAFE_INT = 4503599627370495; // 2^52 - 1
export const HAL_RNG_MAX_BYTES = 65536;
export const HAL_COARSE_QUANTUM_US = 1000;
export const HAL_COARSE_WALL_QUANTUM_MS = 10;
export const HAL_RNG_SRC_HOST_CSPRNG = 7;

/**
 * Enforce the AlienOS HW-HAL 52-bit non-negative safe-integer contract.
 * Rejects non-numbers, NaN, non-integers, negative values and values > 2^52 - 1.
 */
export function assertSafeHalInt(v, label = "value") {
  if (typeof v !== "number" || Number.isNaN(v) || !Number.isInteger(v)) {
    throw new RangeError(`HAL safe-int violation for ${label}: not an integer`);
  }
  if (v < 0 || v > HAL_MAX_SAFE_INT) {
    throw new RangeError(`HAL safe-int violation for ${label}: out of [0, ${HAL_MAX_SAFE_INT}]`);
  }
  return v;
}

/**
 * Create a T3-Wasm host bridge instance with injectable host primitives and broker hooks.
 */
export function createWebHalBridge(opts = {}) {
  const perfNow = typeof opts.perfNow === "function"
    ? opts.perfNow
    : () => globalThis.performance.now();
  const dateNow = typeof opts.dateNow === "function"
    ? opts.dateNow
    : () => Date.now();
  const getRandomValues = typeof opts.getRandomValues === "function"
    ? opts.getRandomValues
    : (buf) => globalThis.crypto.getRandomValues(buf);
  const onEntropySample = typeof opts.onEntropySample === "function"
    ? opts.onEntropySample
    : null;
  const releaseGate = typeof opts.releaseGate === "function"
    ? opts.releaseGate
    : null;
  const eventTarget = opts.eventTarget !== undefined
    ? opts.eventTarget
    : (typeof globalThis.addEventListener === "function" ? globalThis : null);

  let lastMonoUs = 0;
  let hostSampleSeq = 0;
  const workers = new Map();
  const lifecycleListeners = [];

  /**
   * Read monotonic time in integer microseconds [0, 2^52 - 1], clamped non-decreasing.
   */
  function monoUs() {
    const raw = perfNow();
    if (typeof raw !== "number" || !Number.isFinite(raw) || raw < 0) {
      throw new RangeError("HAL monoUs: invalid performance.now() reading");
    }
    const us = assertSafeHalInt(Math.floor(raw * 1000), "monoUs");
    if (us > lastMonoUs) {
      lastMonoUs = us;
    }
    return lastMonoUs;
  }

  /**
   * Read coarse monotonic time quantized down to 1 ms (1000 us) steps.
   */
  function coarseMonoUs() {
    const us = monoUs();
    return assertSafeHalInt(us - (us % HAL_COARSE_QUANTUM_US), "coarseMonoUs");
  }

  /**
   * Read HOST-TRUSTED wall time in integer milliseconds (quantized down to 10 ms steps when coarse).
   */
  function wallMs(coarse = false) {
    const raw = dateNow();
    if (typeof raw !== "number" || !Number.isFinite(raw) || raw < 0) {
      throw new RangeError("HAL wallMs: invalid Date.now() reading");
    }
    const ms = coarse
      ? Math.floor(raw / HAL_COARSE_WALL_QUANTUM_MS) * HAL_COARSE_WALL_QUANTUM_MS
      : Math.trunc(raw);
    return assertSafeHalInt(ms, "wallMs");
  }

  /**
   * Draw one HOST-CSPRNG entropy sample (1..65536 B) from crypto.getRandomValues and deliver it
   * to the bound os_rng broker via onEntropySample (with monotonic one-use sampleSeq).
   */
  function sampleHostEntropy(n = 32) {
    assertSafeHalInt(n, "sampleHostEntropy.n");
    if (n < 1 || n > HAL_RNG_MAX_BYTES) {
      throw new RangeError(`HAL sampleHostEntropy: n must be in [1, ${HAL_RNG_MAX_BYTES}]`);
    }
    const bytes = new Uint8Array(n);
    getRandomValues(bytes);
    hostSampleSeq = assertSafeHalInt(hostSampleSeq + 1, "hostSampleSeq");
    const sample = { srcKind: HAL_RNG_SRC_HOST_CSPRNG, sampleSeq: hostSampleSeq, bytes };
    if (onEntropySample) {
      onEntropySample(sample);
    }
    return sample;
  }

  /**
   * Request n bytes (1..65536) through the bound os_rng broker releaseGate (Root 17).
   * Fails closed if no broker releaseGate is bound or if the gate refuses release.
   */
  function getRandomBytes(n) {
    assertSafeHalInt(n, "getRandomBytes.n");
    if (n < 1 || n > HAL_RNG_MAX_BYTES) {
      throw new RangeError(`HAL getRandomBytes: n must be in [1, ${HAL_RNG_MAX_BYTES}]`);
    }
    if (!releaseGate) {
      throw new Error("HAL getRandomBytes: os_rng broker releaseGate not bound (fail-closed)");
    }
    const out = releaseGate(n);
    if (!(out instanceof Uint8Array) || out.length !== n) {
      throw new Error("HAL getRandomBytes: os_rng broker releaseGate refused release");
    }
    return out;
  }

  /**
   * Register a Web Worker under the heartbeat watchdog with explicit deadline.
   */
  function registerWorker(id, worker, periodMs, graceMs = 0, nowMs = undefined) {
    assertSafeHalInt(id, "worker.id");
    assertSafeHalInt(periodMs, "worker.periodMs");
    assertSafeHalInt(graceMs, "worker.graceMs");
    if (periodMs < 1 || periodMs > 86400000 || graceMs > 86400000) {
      throw new RangeError("HAL registerWorker: periodMs/graceMs out of range");
    }
    if (!worker || typeof worker.terminate !== "function") {
      throw new TypeError("HAL registerWorker: worker.terminate() required");
    }
    const existing = workers.get(id);
    if (existing && !existing.terminated) {
      throw new Error(`HAL registerWorker: active worker already registered for id ${id}`);
    }
    const startMs = nowMs === undefined
      ? assertSafeHalInt(Math.floor(monoUs() / 1000), "worker.startMs")
      : assertSafeHalInt(nowMs, "worker.startMs");
    const deadlineMs = assertSafeHalInt(startMs + periodMs + graceMs, "worker.deadlineMs");
    workers.set(id, {
      id,
      worker,
      periodMs,
      graceMs,
      lastHbMs: startMs,
      deadlineMs,
      terminated: false,
    });
    return true;
  }

  /**
   * Record a valid heartbeat for worker id at monotonic millisecond nowMs.
   * Rejects late heartbeats received after the existing deadline (never revives an expired worker).
   */
  function heartbeat(id, nowMs = undefined) {
    assertSafeHalInt(id, "heartbeat.id");
    const rec = workers.get(id);
    if (!rec || rec.terminated) {
      return false;
    }
    const tMs = nowMs === undefined
      ? assertSafeHalInt(Math.floor(monoUs() / 1000), "heartbeat.nowMs")
      : assertSafeHalInt(nowMs, "heartbeat.nowMs");
    if (tMs < rec.lastHbMs) {
      throw new RangeError("HAL heartbeat: timestamp went backwards");
    }
    if (tMs > rec.deadlineMs) {
      return false;
    }
    rec.lastHbMs = tMs;
    rec.deadlineMs = assertSafeHalInt(tMs + rec.periodMs + rec.graceMs, "heartbeat.deadlineMs");
    return true;
  }

  /**
   * Poll all registered workers at nowMs; invoke worker.terminate() on any missed deadline.
   * Records whose lastHbMs exceeds nowMs (e.g. mixed explicit clocks) are skipped in isolation
   * so one anomalous record never aborts termination of other expired workers.
   */
  function pollWatchdog(nowMs = undefined) {
    const tMs = nowMs === undefined
      ? assertSafeHalInt(Math.floor(monoUs() / 1000), "pollWatchdog.nowMs")
      : assertSafeHalInt(nowMs, "pollWatchdog.nowMs");
    const terminatedIds = [];
    for (const rec of workers.values()) {
      if (rec.terminated) {
        continue;
      }
      if (tMs < rec.lastHbMs) {
        continue;
      }
      if (tMs > rec.deadlineMs) {
        rec.terminated = true;
        try {
          rec.worker.terminate();
        } catch (_) {}
        terminatedIds.push(rec.id);
      }
    }
    return terminatedIds;
  }

  /**
   * Attach browser page-lifecycle power hooks (beforeunload, pagehide).
   */
  function attachPowerHooks(onTransition) {
    if (typeof onTransition !== "function") {
      throw new TypeError("HAL attachPowerHooks: callback required");
    }
    const handler = (ev) => {
      const evType = ev && typeof ev.type === "string" ? ev.type : "unknown";
      onTransition({
        kind: "page-lifecycle",
        event: evType,
        monoUs: monoUs(),
      });
    };
    lifecycleListeners.push(handler);
    if (eventTarget && typeof eventTarget.addEventListener === "function") {
      eventTarget.addEventListener("beforeunload", handler);
      eventTarget.addEventListener("pagehide", handler);
    }
    return () => {
      const idx = lifecycleListeners.indexOf(handler);
      if (idx >= 0) {
        lifecycleListeners.splice(idx, 1);
      }
      if (eventTarget && typeof eventTarget.removeEventListener === "function") {
        eventTarget.removeEventListener("beforeunload", handler);
        eventTarget.removeEventListener("pagehide", handler);
      }
    };
  }

  /**
   * Dispatch a lifecycle event to attached power hooks (for host/test integration).
   */
  function triggerLifecycle(eventType) {
    if (eventType !== "beforeunload" && eventType !== "pagehide") {
      throw new RangeError("HAL triggerLifecycle: expected beforeunload or pagehide");
    }
    for (const fn of lifecycleListeners.slice()) {
      fn({ type: eventType });
    }
  }

  return {
    monoUs,
    coarseMonoUs,
    wallMs,
    sampleHostEntropy,
    getRandomBytes,
    registerWorker,
    heartbeat,
    pollWatchdog,
    attachPowerHooks,
    triggerLifecycle,
  };
}

/**
 * Bind an instantiated Alien Wasm32 os_rng broker module's exports to WebHalBridge hooks.
 * Expects Wasm exports: memory, alien_wasm_alloc, alien_wasm_free, hal_rng_ingest, hal_rng_release.
 */
export function createWasmRngHooks(wasmExports, getNowMs = () => Math.floor(globalThis.performance.now())) {
  if (!wasmExports || !wasmExports.memory || typeof wasmExports.alien_wasm_alloc !== "function"
      || typeof wasmExports.alien_wasm_free !== "function"
      || typeof wasmExports.hal_rng_ingest !== "function"
      || typeof wasmExports.hal_rng_release !== "function"
      || typeof getNowMs !== "function") {
    throw new TypeError("HAL createWasmRngHooks: missing required Wasm os_rng exports or getNowMs");
  }
  function onEntropySample(sample) {
    if (!sample || !(sample.bytes instanceof Uint8Array)) {
      throw new TypeError("HAL Wasm os_rng ingest: sample.bytes Uint8Array required");
    }
    const n = assertSafeHalInt(sample.bytes.length, "wasm.ingest.len");
    if (n < 1 || n > HAL_RNG_MAX_BYTES) {
      throw new RangeError(`HAL Wasm os_rng ingest: n must be in [1, ${HAL_RNG_MAX_BYTES}]`);
    }
    const seq = assertSafeHalInt(sample.sampleSeq, "wasm.ingest.seq");
    const ptr = wasmExports.alien_wasm_alloc(n);
    if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0) {
      throw new Error("HAL Wasm os_rng ingest: alien_wasm_alloc failed");
    }
    if (ptr + n > wasmExports.memory.buffer.byteLength) {
      wasmExports.alien_wasm_free(ptr, n);
      throw new RangeError("HAL Wasm os_rng ingest: allocated span exceeds Wasm memory");
    }
    try {
      new Uint8Array(wasmExports.memory.buffer, ptr, n).set(sample.bytes);
      const rc = Number(wasmExports.hal_rng_ingest(BigInt(seq), ptr, BigInt(n)));
      if (!Number.isSafeInteger(rc) || rc < 0) {
        throw new Error(`HAL Wasm os_rng ingest failed: rc=${rc}`);
      }
      return rc;
    } finally {
      if (ptr + n <= wasmExports.memory.buffer.byteLength) {
        new Uint8Array(wasmExports.memory.buffer, ptr, n).fill(0);
      }
      wasmExports.alien_wasm_free(ptr, n);
    }
  }
  function releaseGate(n) {
    assertSafeHalInt(n, "wasm.release.n");
    if (n < 1 || n > HAL_RNG_MAX_BYTES) {
      throw new RangeError(`HAL Wasm os_rng release: n must be in [1, ${HAL_RNG_MAX_BYTES}]`);
    }
    const nowMs = assertSafeHalInt(Math.floor(getNowMs()), "wasm.release.nowMs");
    const ptr = wasmExports.alien_wasm_alloc(n);
    if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0) {
      throw new Error("HAL Wasm os_rng release: alien_wasm_alloc failed");
    }
    if (ptr + n > wasmExports.memory.buffer.byteLength) {
      wasmExports.alien_wasm_free(ptr, n);
      throw new RangeError("HAL Wasm os_rng release: allocated span exceeds Wasm memory");
    }
    try {
      const rc = Number(wasmExports.hal_rng_release(BigInt(n), BigInt(nowMs), ptr, BigInt(n)));
      if (!Number.isSafeInteger(rc) || rc !== n) {
        return null;
      }
      return new Uint8Array(wasmExports.memory.buffer, ptr, n).slice();
    } finally {
      if (ptr + n <= wasmExports.memory.buffer.byteLength) {
        new Uint8Array(wasmExports.memory.buffer, ptr, n).fill(0);
      }
      wasmExports.alien_wasm_free(ptr, n);
    }
  }
  return { onEntropySample, releaseGate };
}
