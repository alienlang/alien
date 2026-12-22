// ext/game/web/game_mutator_worker.mjs -- Sandboxed zero-network AGMP v1 live mutator engine & Web Worker.
const TE = new TextEncoder();

export class AgmpLiveEngine {
  constructor() {
    this.livecMod = null; this.ex = null; this.srcPtr = 0; this.srcCap = 0;
    this.outPtr = 0; this.outCap = 0; this.compileSeq = 0; this.activeMutInst = null; this.activeMutWasmBytes = 0;
  }
  async _spawnLivec() {
    const { exports: ex } = await WebAssembly.instantiate(this.livecMod, {});
    this.ex = ex;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    this.srcCap = 16384; this.outCap = 65536;
    this.srcPtr = ex.alien_wasm_alloc(this.srcCap) >>> 0;
    this.outPtr = ex.alien_wasm_alloc(this.outCap) >>> 0;
    const ml = ex.memory?.buffer?.byteLength ?? 0;
    if (!this.srcPtr || !this.outPtr || this.srcPtr + this.srcCap > ml || this.outPtr + this.outCap > ml) {
      throw new Error('AgmpLiveEngine: livec slab allocation failed or out of bounds');
    }
  }
  async init(livecWasmBytes) {
    const mod = await WebAssembly.compile(livecWasmBytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('alien_games_livec.wasm must have zero imports');
    this.livecMod = mod; await this._spawnLivec();
    return this.ex.agmp_livec_version();
  }
  async compileSource(source) {
    if (!this.ex) throw new Error('AgmpLiveEngine not initialized');
    if (typeof source !== 'string') return { ok: false, code: -2, error: 'Source must be a string' };
    const mySeq = ++this.compileSeq, t0 = performance.now(), sb = TE.encode(source);
    if (!sb.byteLength || sb.byteLength > this.srcCap) return { ok: false, code: -2, error: 'Source empty or exceeds 16 KiB limit' };
    let n;
    try {
      new Uint8Array(this.ex.memory.buffer, this.srcPtr, sb.byteLength).set(sb);
      n = this.ex.agmp_livec_compile(this.srcPtr, sb.byteLength, this.outPtr, this.outCap);
    } catch (err) {
      await this._spawnLivec();
      return { ok: false, code: -1, error: `livec trapped & respawned: ${err.message || err}` };
    }
    if (n <= 0 || n > this.outCap) return { ok: false, code: n > 0 ? -4 : n, error: `AGMP compile/audit rejected (rc=${n})` };
    const wasmBytes = new Uint8Array(this.ex.memory.buffer, this.outPtr, n).slice(), compileMs = performance.now() - t0;
    let inst;
    try {
      const mod = await WebAssembly.compile(wasmBytes);
      if (WebAssembly.Module.imports(mod).length !== 0) return { ok: false, code: -2, error: 'Compiled mutator must have zero imports' };
      inst = await WebAssembly.instantiate(mod, {});
    } catch (err) { return { ok: false, code: -7, error: `Wasm compile/instantiate failed: ${err.message || err}` }; }
    const totalMs = performance.now() - t0;
    if (mySeq !== this.compileSeq) return { ok: false, code: -2, superseded: true, error: 'Superseded by newer compile' };
    this.activeMutInst = inst; this.activeMutWasmBytes = wasmBytes.byteLength;
    return { ok: true, wasmBytes, compileMs, totalMs };
  }
  runActive(tel64, prm64, gen) {
    if (!this.activeMutInst) return { ok: false, code: -3, agov: null };
    if (!tel64 || tel64.length < 64 || !prm64 || prm64.length < 64) return { ok: false, code: -2, agov: null };
    const t0 = performance.now(), ex = this.activeMutInst.exports;
    if (!ex?.memory || typeof ex.agmp_mutate !== 'function' || ex.memory.buffer.byteLength < 6144) return { ok: false, code: -7, agov: null };
    const dv = new DataView(ex.memory.buffer);
    for (let i = 0; i < 64; i++) {
      dv.setFloat64(i * 8, Number.isFinite(tel64[i]) ? tel64[i] : 0, true);
      dv.setFloat64(512 + i * 8, Number.isFinite(prm64[i]) ? prm64[i] : 0, true);
    }
    let n;
    try { n = ex.agmp_mutate(gen >>> 0); } catch (_) { return { ok: false, code: -1, agov: null, runMs: performance.now() - t0 }; }
    if (n < 528 || n > 2320 || 1024 + n > ex.memory.buffer.byteLength) return { ok: false, code: n <= 0 ? n : -7, agov: null, runMs: performance.now() - t0 };
    const agov = new Uint8Array(ex.memory.buffer, 1024, n).slice(), adv = new DataView(agov.buffer, agov.byteOffset, agov.byteLength);
    if (adv.getUint32(0, true) !== 0x564f4741 || adv.getUint16(4, true) !== 1) return { ok: false, code: -7, agov: null, runMs: performance.now() - t0 };
    return { ok: true, code: n, agov, runMs: performance.now() - t0 };
  }
  auditRawWasm(wasmBytes) {
    if (!this.ex) return -3;
    if (!(wasmBytes instanceof Uint8Array) || !wasmBytes.byteLength) return -2;
    if (wasmBytes.byteLength > this.outCap) return -4;
    try { new Uint8Array(this.ex.memory.buffer, this.outPtr, wasmBytes.byteLength).set(wasmBytes); return this.ex.agmp_livec_audit(this.outPtr, wasmBytes.byteLength); }
    catch (_) { return -1; }
  }
}

if (typeof self !== 'undefined' && typeof self.postMessage === 'function' && typeof window === 'undefined') {
  try {
    for (const k of ['fetch', 'XMLHttpRequest', 'WebSocket', 'EventSource', 'importScripts']) {
      if (k in self) Object.defineProperty(self, k, { value: undefined, writable: false, configurable: false });
    }
  } catch (_) {}
  const engine = new AgmpLiveEngine();
  self.onmessage = async ({ data: msg = {} }) => {
    try {
      if (msg.type === 'init') self.postMessage({ type: 'init_ok', id: msg.id, version: await engine.init(new Uint8Array(msg.livecBytes)) });
      else if (msg.type === 'compile') {
        const r = await engine.compileSource(msg.source || '');
        self.postMessage({ type: 'compile_res', id: msg.id, ok: r.ok, code: r.code ?? 0, error: r.error || null, wasmBytesLen: r.wasmBytes?.byteLength || 0, compileMs: r.compileMs ?? 0, totalMs: r.totalMs ?? 0 });
      } else if (msg.type === 'run') {
        const r = engine.runActive(msg.telemetry, msg.params, msg.gen >>> 0);
        if (r.ok && r.agov) self.postMessage({ type: 'run_res', id: msg.id, epoch: msg.epoch, ok: true, agov: r.agov.buffer, runMs: r.runMs }, [r.agov.buffer]);
        else self.postMessage({ type: 'run_res', id: msg.id, epoch: msg.epoch, ok: false, code: r.code, runMs: r.runMs ?? 0 });
      }
    } catch (err) { self.postMessage({ type: 'error', id: msg.id, error: String(err) }); }
  };
}
