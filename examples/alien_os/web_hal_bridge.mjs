// examples/alien_os/web_hal_bridge.mjs -- HW-HAL T3-Wasm Host Bridge (Section 8)
// Binds AlienOS T3-Wasm broker cores to browser/host clock, CSPRNG, worker watchdog, and lifecycle hooks.
export const HAL_MAX_SAFE_INT = 4503599627370495, HAL_RNG_MAX_BYTES = 65536, HAL_COARSE_QUANTUM_US = 1000, HAL_COARSE_WALL_QUANTUM_MS = 10, HAL_RNG_SRC_HOST_CSPRNG = 7;
export function assertSafeHalInt(v, label = "value") {
  if (typeof v !== "number" || !Number.isInteger(v) || v < 0 || v > HAL_MAX_SAFE_INT) throw new RangeError(`HAL safe-int violation for ${label}`);
  return v;
}
const assertRngLen = (n, lbl, ctx) => { assertSafeHalInt(n, lbl); if (n < 1 || n > HAL_RNG_MAX_BYTES) throw new RangeError(`HAL ${ctx}: n out of [1, ${HAL_RNG_MAX_BYTES}]`); return n; };
const assertFinite = (v, msg) => { if (typeof v !== "number" || !Number.isFinite(v) || v < 0) throw new RangeError(msg); return v; };
export function createWebHalBridge(opts = {}) {
  const fnOr = (f, d) => (typeof f === "function" ? f : d), perfNow = fnOr(opts.perfNow, () => globalThis.performance.now()), dateNow = fnOr(opts.dateNow, () => Date.now());
  const getRng = fnOr(opts.getRandomValues, (b) => globalThis.crypto.getRandomValues(b)), onSample = fnOr(opts.onEntropySample, null), gate = fnOr(opts.releaseGate, null);
  const evTgt = opts.eventTarget !== undefined ? opts.eventTarget : (typeof globalThis.addEventListener === "function" ? globalThis : null);
  let lastUs = 0, seq = 0; const workers = new Map(), listeners = [], EV = ["beforeunload", "pagehide"];
  const monoUs = () => { const us = assertSafeHalInt(Math.floor(assertFinite(perfNow(), "HAL monoUs: invalid reading") * 1000), "monoUs"); return (lastUs = us > lastUs ? us : lastUs); };
  const coarseMonoUs = () => { const us = monoUs(); return assertSafeHalInt(us - (us % HAL_COARSE_QUANTUM_US), "coarseMonoUs"); };
  const wallMs = (coarse = false) => { const raw = assertFinite(dateNow(), "HAL wallMs: invalid reading");
    return assertSafeHalInt(coarse ? Math.floor(raw / HAL_COARSE_WALL_QUANTUM_MS) * HAL_COARSE_WALL_QUANTUM_MS : Math.trunc(raw), "wallMs"); };
  const resMs = (ms, lbl) => assertSafeHalInt(ms === undefined ? Math.floor(monoUs() / 1000) : ms, lbl);
  const sampleHostEntropy = (n = 32) => { assertRngLen(n, "sampleHostEntropy.n", "sampleHostEntropy"); const bytes = new Uint8Array(n); getRng(bytes);
    const s = { srcKind: HAL_RNG_SRC_HOST_CSPRNG, sampleSeq: (seq = assertSafeHalInt(seq + 1, "hostSampleSeq")), bytes }; onSample?.(s); return s; };
  const getRandomBytes = (n) => { assertRngLen(n, "getRandomBytes.n", "getRandomBytes"); if (!gate) throw new Error("HAL getRandomBytes: os_rng broker releaseGate not bound (fail-closed)"); const out = gate(n);
    if (!(out instanceof Uint8Array) || out.length !== n) throw new Error("HAL getRandomBytes: os_rng broker releaseGate refused release"); return out; };
  const registerWorker = (id, worker, periodMs, graceMs = 0, nowMs) => {
    assertSafeHalInt(id, "worker.id"); assertSafeHalInt(periodMs, "worker.periodMs"); assertSafeHalInt(graceMs, "worker.graceMs");
    if (periodMs < 1 || periodMs > 86400000 || graceMs > 86400000) throw new RangeError("HAL registerWorker: periodMs/graceMs out of range");
    if (!worker || typeof worker.terminate !== "function") throw new TypeError("HAL registerWorker: worker.terminate() required");
    if (workers.get(id) && !workers.get(id).terminated) throw new Error(`HAL registerWorker: active worker already registered for id ${id}`);
    const sMs = resMs(nowMs, "worker.startMs"); workers.set(id, { id, worker, periodMs, graceMs, lastHbMs: sMs, deadlineMs: assertSafeHalInt(sMs + periodMs + graceMs, "worker.deadlineMs"), terminated: false }); return true;
  };
  const heartbeat = (id, nowMs) => { assertSafeHalInt(id, "heartbeat.id"); const r = workers.get(id); if (!r || r.terminated) return false; const t = resMs(nowMs, "heartbeat.nowMs");
    if (t < r.lastHbMs) throw new RangeError("HAL heartbeat: timestamp went backwards"); if (t > r.deadlineMs) return false; r.lastHbMs = t; r.deadlineMs = assertSafeHalInt(t + r.periodMs + r.graceMs, "heartbeat.deadlineMs");
    return true; };
  const pollWatchdog = (nowMs) => { const t = resMs(nowMs, "pollWatchdog.nowMs"), dead = [];
    for (const r of workers.values()) { if (r.terminated || t < r.lastHbMs || t <= r.deadlineMs) continue; r.terminated = true; try { r.worker.terminate(); } catch (_) {} dead.push(r.id); } return dead; };
  const attachPowerHooks = (cb) => { if (typeof cb !== "function") throw new TypeError("HAL attachPowerHooks: callback required");
    const h = (ev) => cb({ kind: "page-lifecycle", event: typeof ev?.type === "string" ? ev.type : "unknown", monoUs: monoUs() }); listeners.push(h);
    if (typeof evTgt?.addEventListener === "function") for (const e of EV) evTgt.addEventListener(e, h);
    return () => { const i = listeners.indexOf(h); if (i >= 0) listeners.splice(i, 1); if (typeof evTgt?.removeEventListener === "function") for (const e of EV) evTgt.removeEventListener(e, h); }; };
  const triggerLifecycle = (ev) => { if (!EV.includes(ev)) throw new RangeError("HAL triggerLifecycle: expected beforeunload or pagehide"); for (const fn of listeners.slice()) fn({ type: ev }); };
  return { monoUs, coarseMonoUs, wallMs, sampleHostEntropy, getRandomBytes, registerWorker, heartbeat, pollWatchdog, attachPowerHooks, triggerLifecycle };
}
function withWasmBuf(ex, n, ctx, fn) {
  const ptr = ex.alien_wasm_alloc(n); if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0) throw new Error(`HAL Wasm os_rng ${ctx}: alien_wasm_alloc failed`);
  if (ptr + n > ex.memory.buffer.byteLength) { ex.alien_wasm_free(ptr, n); throw new RangeError(`HAL Wasm os_rng ${ctx}: allocated span exceeds Wasm memory`); }
  try { return fn(ptr); } finally { if (ptr + n <= ex.memory.buffer.byteLength) new Uint8Array(ex.memory.buffer, ptr, n).fill(0); ex.alien_wasm_free(ptr, n); }
}
export function createWasmRngHooks(ex, getNowMs = () => Math.floor(globalThis.performance.now())) {
  if (!ex?.memory || typeof getNowMs !== "function" || !["alien_wasm_alloc", "alien_wasm_free", "hal_rng_ingest",
    "hal_rng_release"].every((k) => typeof ex[k] === "function")) throw new TypeError("HAL createWasmRngHooks: missing required Wasm os_rng exports or getNowMs");
  return {
    onEntropySample(s) { if (!(s?.bytes instanceof Uint8Array)) throw new TypeError("HAL Wasm os_rng ingest: sample.bytes Uint8Array required");
      const n = assertRngLen(s.bytes.length, "wasm.ingest.len", "Wasm os_rng ingest"), seq = assertSafeHalInt(s.sampleSeq, "wasm.ingest.seq");
      return withWasmBuf(ex, n, "ingest", (p) => { new Uint8Array(ex.memory.buffer, p, n).set(s.bytes); const rc = Number(ex.hal_rng_ingest(BigInt(seq), p, BigInt(n)));
        if (!Number.isSafeInteger(rc) || rc < 0) throw new Error(`HAL Wasm os_rng ingest failed: rc=${rc}`); return rc; }); },
    releaseGate(n) { assertRngLen(n, "wasm.release.n", "Wasm os_rng release"); const ms = assertSafeHalInt(Math.floor(getNowMs()), "wasm.release.nowMs");
      return withWasmBuf(ex, n, "release", (p) => { const rc = Number(ex.hal_rng_release(BigInt(n), BigInt(ms), p, BigInt(n))); return Number.isSafeInteger(rc) && rc === n ? new Uint8Array(ex.memory.buffer, p, n).slice() : null; }); },
  };
}
