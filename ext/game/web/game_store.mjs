// ext/game/web/game_store.mjs -- Opt-in lazy persistent high-score & replay store
// aligned with Alien db_mobile Web feature probing (OPFS + WebLocks -> localStorage -> in-memory fallback).
// Zero external dependencies; fail-safe on missing APIs, private browsing, or QuotaExceededError.

export async function probeStorageBackend(env = globalThis) {
  const probe = {
    opfs: false,
    webLocks: false,
    wasmTailCalls: false,
    localStorage: false,
    selected: 'memory',
    reason: 'default-memory',
  };

  // Minimal 1-function Wasm tail-call (return_call 0x12) feature probe required by db_mobile OPFS worker
  try {
    if (env.WebAssembly && typeof env.WebAssembly.validate === 'function') {
      const tcBytes = new Uint8Array([
        0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
        0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
        0x03, 0x02, 0x01, 0x00,
        0x0a, 0x06, 0x01, 0x04, 0x00, 0x12, 0x00, 0x0b,
      ]);
      probe.wasmTailCalls = env.WebAssembly.validate(tcBytes);
    }
  } catch (_) {
    probe.wasmTailCalls = false;
  }

  try {
    probe.webLocks = !!(env.navigator && env.navigator.locks && typeof env.navigator.locks.request === 'function');
  } catch (_) {
    probe.webLocks = false;
  }

  try {
    if (env.navigator && env.navigator.storage && typeof env.navigator.storage.getDirectory === 'function') {
      const root = await env.navigator.storage.getDirectory();
      probe.opfs = !!(root && typeof root.getFileHandle === 'function');
    }
  } catch (_) {
    probe.opfs = false;
  }

  try {
    if (env.localStorage) {
      const k = '__alien_games_probe__';
      env.localStorage.setItem(k, '1');
      env.localStorage.removeItem(k);
      probe.localStorage = true;
    }
  } catch (_) {
    probe.localStorage = false;
  }

  if (probe.opfs && probe.webLocks && probe.wasmTailCalls) {
    probe.selected = 'opfs';
    probe.reason = 'opfs+weblocks+tailcalls';
  } else if (probe.localStorage) {
    probe.selected = 'localStorage';
    probe.reason = probe.opfs ? 'opfs-missing-weblocks-or-tailcalls' : 'localStorage-fallback';
  } else {
    probe.selected = 'memory';
    probe.reason = 'no-persistent-web-storage';
  }
  return probe;
}

export class AlienGameStore {
  constructor(namespace = 'alien_games_v1', env = globalThis) {
    this.ns = namespace;
    this.env = env;
    this.backend = 'memory';
    this.probe = null;
    this.mem = new Map();
    this.opfsDir = null;
  }

  async open() {
    this.probe = await probeStorageBackend(this.env);
    this.backend = this.probe.selected;
    if (this.backend === 'opfs') {
      try {
        const root = await this.env.navigator.storage.getDirectory();
        this.opfsDir = await root.getDirectoryHandle(this.ns, { create: true });
      } catch (_) {
        // Fallback gracefully if OPFS open fails (e.g. quota / incognito)
        this.opfsDir = null;
        this.backend = this.probe.localStorage ? 'localStorage' : 'memory';
      }
    }
    return this.backend;
  }

  _key(k) { return `${this.ns}:${k}`; }

  async getJson(key, fallback = null) {
    const safeKey = String(key).replace(/[^a-zA-Z0-9._-]/g, '_');
    if (this.backend === 'opfs' && this.opfsDir) {
      try {
        const fh = await this.opfsDir.getFileHandle(`${safeKey}.json`);
        const file = await fh.getFile();
        const parsed = JSON.parse(await file.text());
        if (parsed !== null && parsed !== undefined) return parsed;
      } catch (_) {
        // Fall through to localStorage (in case a prior OPFS write failed and fell back)
      }
    }
    if (this.backend === 'localStorage' || (this.probe && this.probe.localStorage)) {
      try {
        const raw = this.env.localStorage.getItem(this._key(safeKey));
        if (raw !== null) {
          const parsed = JSON.parse(raw);
          if (parsed !== null && parsed !== undefined) return parsed;
        }
      } catch (_) {}
    }
    return this.mem.has(safeKey) ? this.mem.get(safeKey) : fallback;
  }

  async setJson(key, value) {
    const safeKey = String(key).replace(/[^a-zA-Z0-9._-]/g, '_');
    const text = JSON.stringify(value);
    this.mem.set(safeKey, value);
    if (this.backend === 'opfs' && this.opfsDir) {
      try {
        const fh = await this.opfsDir.getFileHandle(`${safeKey}.json`, { create: true });
        const w = await fh.createWritable();
        await w.write(text);
        await w.close();
        return { ok: true, backend: 'opfs' };
      } catch (_) {
        // Quota or write failure -> demote cleanly to localStorage or memory
        this.backend = this.probe && this.probe.localStorage ? 'localStorage' : 'memory';
      }
    }
    if (this.backend === 'localStorage') {
      try {
        this.env.localStorage.setItem(this._key(safeKey), text);
        return { ok: true, backend: 'localStorage' };
      } catch (_) {
        this.backend = 'memory';
      }
    }
    return { ok: true, backend: 'memory' };
  }

  async recordHighScore(gameId, score, meta = {}) {
    const rawPrev = await this.getJson(`hi_${gameId}`, null);
    const prev = (rawPrev && typeof rawPrev === 'object') ? rawPrev : { bestScore: 0, runs: 0, updatedAt: 0 };
    const s = Math.max(0, Math.floor(Number.isFinite(score) ? score : 0));
    const next = {
      bestScore: Math.max(Number.isFinite(prev.bestScore) ? prev.bestScore : 0, s),
      runs: (Number.isFinite(prev.runs) ? prev.runs : 0) + 1,
      lastScore: s,
      meta,
      updatedAt: Date.now(),
    };
    await this.setJson(`hi_${gameId}`, next);
    return next;
  }
}
