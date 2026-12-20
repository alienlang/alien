// examples/alien_os/web_hal_bridge.mjs -- HW-HAL T3-Wasm Host Bridge (Section 8)
// Binds AlienOS T3-Wasm broker cores to browser/host clock, CSPRNG, worker watchdog, and lifecycle hooks.

export const HAL_MAX_SAFE_INT = 4503599627370495, HAL_RNG_MAX_BYTES = 65536;
export const HAL_COARSE_QUANTUM_US = 1000, HAL_COARSE_WALL_QUANTUM_MS = 10, HAL_RNG_SRC_HOST_CSPRNG = 7;

export function assertSafeHalInt(v, label = "value") {
  if (typeof v !== "number" || Number.isNaN(v) || !Number.isInteger(v)) throw new RangeError(`HAL safe-int violation for ${label}: not an integer`);
  if (v < 0 || v > HAL_MAX_SAFE_INT) throw new RangeError(`HAL safe-int violation for ${label}: out of [0, ${HAL_MAX_SAFE_INT}]`);
  return v;
}
const assertRngLen = (n, label, ctx) => { assertSafeHalInt(n, label); if (n < 1 || n > HAL_RNG_MAX_BYTES) throw new RangeError(`HAL ${ctx}: n must be in [1, ${HAL_RNG_MAX_BYTES}]`); return n; };
const assertFiniteReading = (raw, msg) => { if (typeof raw !== "number" || !Number.isFinite(raw) || raw < 0) throw new RangeError(msg); return raw; };

export function createWebHalBridge(opts = {}) {
  const perfNow = typeof opts.perfNow === "function" ? opts.perfNow : () => globalThis.performance.now();
  const dateNow = typeof opts.dateNow === "function" ? opts.dateNow : () => Date.now();
  const getRandomValues = typeof opts.getRandomValues === "function" ? opts.getRandomValues : (buf) => globalThis.crypto.getRandomValues(buf);
  const onEntropySample = typeof opts.onEntropySample === "function" ? opts.onEntropySample : null;
  const releaseGate = typeof opts.releaseGate === "function" ? opts.releaseGate : null;
  const eventTarget = opts.eventTarget !== undefined ? opts.eventTarget : (typeof globalThis.addEventListener === "function" ? globalThis : null);
  let lastMonoUs = 0, hostSampleSeq = 0; const workers = new Map(), lifecycleListeners = [];
  const resolveNowMs = (nowMs, label) => assertSafeHalInt(nowMs === undefined ? Math.floor(monoUs() / 1000) : nowMs, label);

  function monoUs() { const us = assertSafeHalInt(Math.floor(assertFiniteReading(perfNow(), "HAL monoUs: invalid performance.now() reading") * 1000), "monoUs"); if (us > lastMonoUs) lastMonoUs = us; return lastMonoUs; }
  const coarseMonoUs = () => { const us = monoUs(); return assertSafeHalInt(us - (us % HAL_COARSE_QUANTUM_US), "coarseMonoUs"); };
  const wallMs = (coarse = false) => { const raw = assertFiniteReading(dateNow(), "HAL wallMs: invalid Date.now() reading"); return assertSafeHalInt(coarse ? Math.floor(raw / HAL_COARSE_WALL_QUANTUM_MS) * HAL_COARSE_WALL_QUANTUM_MS : Math.trunc(raw), "wallMs"); };
  function sampleHostEntropy(n = 32) {
    assertRngLen(n, "sampleHostEntropy.n", "sampleHostEntropy"); const bytes = new Uint8Array(n); getRandomValues(bytes);
    const sample = { srcKind: HAL_RNG_SRC_HOST_CSPRNG, sampleSeq: (hostSampleSeq = assertSafeHalInt(hostSampleSeq + 1, "hostSampleSeq")), bytes };
    onEntropySample?.(sample); return sample;
  }
  function getRandomBytes(n) {
    assertRngLen(n, "getRandomBytes.n", "getRandomBytes"); if (!releaseGate) throw new Error("HAL getRandomBytes: os_rng broker releaseGate not bound (fail-closed)");
    const out = releaseGate(n); if (!(out instanceof Uint8Array) || out.length !== n) throw new Error("HAL getRandomBytes: os_rng broker releaseGate refused release"); return out;
  }
  function registerWorker(id, worker, periodMs, graceMs = 0, nowMs = undefined) {
    assertSafeHalInt(id, "worker.id"); assertSafeHalInt(periodMs, "worker.periodMs"); assertSafeHalInt(graceMs, "worker.graceMs");
    if (periodMs < 1 || periodMs > 86400000 || graceMs > 86400000) throw new RangeError("HAL registerWorker: periodMs/graceMs out of range");
    if (!worker || typeof worker.terminate !== "function") throw new TypeError("HAL registerWorker: worker.terminate() required");
    const existing = workers.get(id); if (existing && !existing.terminated) throw new Error(`HAL registerWorker: active worker already registered for id ${id}`);
    const startMs = resolveNowMs(nowMs, "worker.startMs"), deadlineMs = assertSafeHalInt(startMs + periodMs + graceMs, "worker.deadlineMs");
    workers.set(id, { id, worker, periodMs, graceMs, lastHbMs: startMs, deadlineMs, terminated: false }); return true;
  }
  function heartbeat(id, nowMs = undefined) {
    assertSafeHalInt(id, "heartbeat.id"); const rec = workers.get(id); if (!rec || rec.terminated) return false;
    const tMs = resolveNowMs(nowMs, "heartbeat.nowMs"); if (tMs < rec.lastHbMs) throw new RangeError("HAL heartbeat: timestamp went backwards");
    if (tMs > rec.deadlineMs) return false; rec.lastHbMs = tMs; rec.deadlineMs = assertSafeHalInt(tMs + rec.periodMs + rec.graceMs, "heartbeat.deadlineMs"); return true;
  }
  function pollWatchdog(nowMs = undefined) {
    const tMs = resolveNowMs(nowMs, "pollWatchdog.nowMs"), terminatedIds = [];
    for (const rec of workers.values()) { if (rec.terminated || tMs < rec.lastHbMs || tMs <= rec.deadlineMs) continue; rec.terminated = true; try { rec.worker.terminate(); } catch (_) {} terminatedIds.push(rec.id); }
    return terminatedIds;
  }
  function attachPowerHooks(onTransition) {
    if (typeof onTransition !== "function") throw new TypeError("HAL attachPowerHooks: callback required");
    const handler = (ev) => onTransition({ kind: "page-lifecycle", event: ev && typeof ev.type === "string" ? ev.type : "unknown", monoUs: monoUs() }), evs = ["beforeunload", "pagehide"];
    lifecycleListeners.push(handler); if (typeof eventTarget?.addEventListener === "function") for (const e of evs) eventTarget.addEventListener(e, handler);
    return () => { const idx = lifecycleListeners.indexOf(handler); if (idx >= 0) lifecycleListeners.splice(idx, 1); if (typeof eventTarget?.removeEventListener === "function") for (const e of evs) eventTarget.removeEventListener(e, handler); };
  }
  function triggerLifecycle(eventType) {
    if (eventType !== "beforeunload" && eventType !== "pagehide") throw new RangeError("HAL triggerLifecycle: expected beforeunload or pagehide");
    for (const fn of lifecycleListeners.slice()) fn({ type: eventType });
  }
  return { monoUs, coarseMonoUs, wallMs, sampleHostEntropy, getRandomBytes, registerWorker, heartbeat, pollWatchdog, attachPowerHooks, triggerLifecycle };
}

function withWasmBuf(ex, n, ctx, fn) {
  const ptr = ex.alien_wasm_alloc(n); if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0) throw new Error(`HAL Wasm os_rng ${ctx}: alien_wasm_alloc failed`);
  if (ptr + n > ex.memory.buffer.byteLength) { ex.alien_wasm_free(ptr, n); throw new RangeError(`HAL Wasm os_rng ${ctx}: allocated span exceeds Wasm memory`); }
  try { return fn(ptr); } finally { if (ptr + n <= ex.memory.buffer.byteLength) new Uint8Array(ex.memory.buffer, ptr, n).fill(0); ex.alien_wasm_free(ptr, n); }
}
export function createWasmRngHooks(ex, getNowMs = () => Math.floor(globalThis.performance.now())) {
  if (!ex || !ex.memory || typeof getNowMs !== "function" || !["alien_wasm_alloc", "alien_wasm_free", "hal_rng_ingest", "hal_rng_release"].every((k) => typeof ex[k] === "function")) {
    throw new TypeError("HAL createWasmRngHooks: missing required Wasm os_rng exports or getNowMs");
  }
  return {
    onEntropySample(sample) {
      if (!sample || !(sample.bytes instanceof Uint8Array)) throw new TypeError("HAL Wasm os_rng ingest: sample.bytes Uint8Array required");
      const n = assertRngLen(sample.bytes.length, "wasm.ingest.len", "Wasm os_rng ingest"), seq = assertSafeHalInt(sample.sampleSeq, "wasm.ingest.seq");
      return withWasmBuf(ex, n, "ingest", (ptr) => { new Uint8Array(ex.memory.buffer, ptr, n).set(sample.bytes); const rc = Number(ex.hal_rng_ingest(BigInt(seq), ptr, BigInt(n))); if (!Number.isSafeInteger(rc) || rc < 0) throw new Error(`HAL Wasm os_rng ingest failed: rc=${rc}`); return rc; });
    },
    releaseGate(n) {
      assertRngLen(n, "wasm.release.n", "Wasm os_rng release"); const nowMs = assertSafeHalInt(Math.floor(getNowMs()), "wasm.release.nowMs");
      return withWasmBuf(ex, n, "release", (ptr) => { const rc = Number(ex.hal_rng_release(BigInt(n), BigInt(nowMs), ptr, BigInt(n))); return Number.isSafeInteger(rc) && rc === n ? new Uint8Array(ex.memory.buffer, ptr, n).slice() : null; });
    },
  };
}
