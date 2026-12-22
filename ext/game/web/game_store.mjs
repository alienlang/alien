// ext/game/web/game_store.mjs -- Thin persistent high-score store (OPFS + WebLocks -> localStorage -> memory).
const TAIL_CALL_WASM = new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,6,1,4,0,18,0,11]);

export async function probeStorageBackend(env = globalThis) {
  const probe = { opfs: false, webLocks: false, wasmTailCalls: false, localStorage: false, selected: 'memory', reason: 'no-persistent-web-storage' };
  try { probe.wasmTailCalls = !!(env.WebAssembly?.validate?.(TAIL_CALL_WASM)); } catch (_) {}
  try { probe.webLocks = typeof env.navigator?.locks?.request === 'function'; } catch (_) {}
  try {
    if (typeof env.navigator?.storage?.getDirectory === 'function') {
      const root = await env.navigator.storage.getDirectory();
      probe.opfs = typeof root?.getFileHandle === 'function';
    }
  } catch (_) {}
  try {
    if (env.localStorage) { env.localStorage.setItem('__alien_games_probe__', '1'); env.localStorage.removeItem('__alien_games_probe__'); probe.localStorage = true; }
  } catch (_) {}
  if (probe.opfs && probe.webLocks && probe.wasmTailCalls) { probe.selected = 'opfs'; probe.reason = 'opfs+weblocks+tailcalls'; }
  else if (probe.localStorage) { probe.selected = 'localStorage'; probe.reason = probe.opfs ? 'opfs-missing-weblocks-or-tailcalls' : 'localStorage-fallback'; }
  return probe;
}

export class AlienGameStore {
  constructor(namespace = 'alien_games_v1', env = globalThis) {
    this.ns = namespace; this.env = env; this.backend = 'memory'; this.probe = null; this.mem = new Map(); this.opfsDir = null;
  }
  async init() { return this.open(); }
  async open() {
    this.probe = await probeStorageBackend(this.env);
    this.backend = this.probe.selected;
    if (this.backend === 'opfs') {
      try { this.opfsDir = await (await this.env.navigator.storage.getDirectory()).getDirectoryHandle(this.ns, { create: true }); }
      catch (_) { this.opfsDir = null; this.backend = this.probe.localStorage ? 'localStorage' : 'memory'; }
    }
    return this.backend;
  }
  _safeKey(key) { const k = String(key).replace(/[^a-zA-Z0-9._-]/g, '_'); return (!k || k === '.' || k === '..') ? '_' : k; }
  _key(k) { return `${this.ns}:${k}`; }

  async getJson(key, fallback = null) {
    const sk = this._safeKey(key);
    if (this.backend === 'memory' && this.mem.has(sk)) return this.mem.get(sk);
    if (this.backend === 'opfs' && this.opfsDir) {
      try {
        const p = JSON.parse(await (await (await this.opfsDir.getFileHandle(`${sk}.json`)).getFile()).text());
        if (p !== null && p !== undefined) return p;
      } catch (_) {}
      if (this.mem.has(sk)) return this.mem.get(sk);
    }
    if (this.backend === 'localStorage' || this.probe?.localStorage) {
      try { const raw = this.env.localStorage.getItem(this._key(sk)); if (raw !== null) { const p = JSON.parse(raw); if (p !== null && p !== undefined) return p; } } catch (_) {}
    }
    return this.mem.has(sk) ? this.mem.get(sk) : fallback;
  }

  async setJson(key, value) {
    const sk = this._safeKey(key);
    let text;
    try { text = JSON.stringify(value); } catch (_) { return { ok: false, backend: this.backend, error: 'unserializable' }; }
    if (typeof text !== 'string') return { ok: false, backend: this.backend, error: 'unserializable' };
    this.mem.set(sk, value);
    if (this.backend === 'opfs' && this.opfsDir) {
      let w = null;
      try {
        w = await (await this.opfsDir.getFileHandle(`${sk}.json`, { create: true })).createWritable();
        await w.write(text); await w.close();
        return { ok: true, backend: 'opfs' };
      } catch (_) {
        if (w?.abort) { try { await w.abort(); } catch (_) {} }
        this.opfsDir = null; this.backend = this.probe?.localStorage ? 'localStorage' : 'memory';
      }
    }
    if (this.backend === 'localStorage') {
      try { this.env.localStorage.setItem(this._key(sk), text); return { ok: true, backend: 'localStorage' }; }
      catch (_) { this.backend = 'memory'; }
    }
    return { ok: true, backend: 'memory' };
  }

  async recordHighScore(gameId, score, meta = {}) {
    const rp = await this.getJson(`hi_${gameId}`, null);
    const prev = (rp && typeof rp === 'object' && !Array.isArray(rp)) ? rp : { bestScore: 0, runs: 0, updatedAt: 0 };
    const s = Math.max(0, Math.floor(Number.isFinite(score) ? score : 0));
    const pb = Math.max(0, Number.isFinite(prev.bestScore) ? Math.floor(prev.bestScore) : 0);
    const pr = Math.max(0, Number.isFinite(prev.runs) ? Math.floor(prev.runs) : 0);
    const next = { bestScore: Math.max(pb, s), runs: pr + 1, lastScore: s, meta, updatedAt: Date.now() };
    await this.setJson(`hi_${gameId}`, next);
    return next;
  }
}
