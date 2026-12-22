// examples/alien_os/desktop/web/desktop_worker.mjs -- Self-contained Blob-URL TC1 Wasm Worker (zero ES imports).
// Enforces Section 10.1 Worker import schema (env.{port_exec,port_read,port_wait,memory}, flags=0x01, no Section 5 memory).

const ALLOWED_FN = new Set(['port_exec', 'port_read', 'port_wait']), HEX64 = /^[0-9a-f]{64}$/, UTF8 = new TextDecoder('utf-8', { fatal: true }), TE = new TextEncoder(), MAX_PAGES = 4096;
const crc32 = (b) => { let c = 0xffffffff; for (let i = 0; i < b.length; i++) { c ^= b[i]; for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1); } return (c ^ 0xffffffff) >>> 0; };
const pngChunk = (t, d) => { const o = new Uint8Array(12 + d.length), dv = new DataView(o.buffer); dv.setUint32(0, d.length, false); for (let i = 0; i < 4; i++) o[4 + i] = t.charCodeAt(i); o.set(d, 8);
  dv.setUint32(8 + d.length, crc32(o.subarray(4, 8 + d.length)), false); return o; };
export function encodeSyntheticSnapshotPng(w = 16, h = 12, seed = 1) {
  const rl = 1 + w * 3, raw = new Uint8Array(rl * h); let a = 1, b = 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const o = y * rl + 1 + x * 3; raw[o] = (48 + ((x * 13 + seed * 29) & 0x7f)) & 0xff; raw[o + 1] = (92 + ((y * 15 + seed * 17) & 0x7f)) & 0xff;
    raw[o + 2] = (140 + (((x + y) * 7 + seed * 23) & 0x5f)) & 0xff; }
  for (let i = 0; i < raw.length; i++) { a = (a + raw[i]) % 65521; b = (b + a) % 65521; }
  const z = new Uint8Array(11 + raw.length), ihdr = new Uint8Array(13); z.set([0x78, 0x01, 0x01, raw.length & 0xff, (raw.length >>> 8) & 0xff, (~raw.length) & 0xff, ((~raw.length) >>> 8) & 0xff], 0); z.set(raw, 7);
  new DataView(z.buffer).setUint32(7 + raw.length, ((b << 16) | a) >>> 0, false); new DataView(ihdr.buffer).setUint32(0, w, false); new DataView(ihdr.buffer).setUint32(4, h, false); ihdr[8] = 8; ihdr[9] = 2;
  const parts = [new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]), pngChunk('IHDR', ihdr), pngChunk('IDAT', z), pngChunk('IEND', new Uint8Array(0))], png = new Uint8Array(parts.reduce((s, p) => s + p.length, 0)); let off = 0;
  for (const p of parts) { png.set(p, off); off += p.length; } return png;
}

const readLeb = (b, p, e) => { let v = 0, s = 0;
  while (p < e && s <= 28) { const x = b[p++]; if (s === 28 && (x & 0xf0)) throw new Error('ERR_CORRUPT: LEB128 u32 overflow'); v |= (x & 0x7f) << s; if (!(x & 0x80)) return [v >>> 0, p];
    s += 7; } throw new Error('ERR_CORRUPT: truncated LEB128'); };
const readStr = (b, p, e) => { const [n, q] = readLeb(b, p, e); if (q + n > e) throw new Error('ERR_CORRUPT: truncated wasm string'); return [UTF8.decode(b.subarray(q, q + n)), q + n]; };

export function validateWorkerWasmSchema(raw, opts = {}) {
  const fail = (code, detail) => ({ ok: false, code, detail });
  if (!(raw instanceof Uint8Array) && !(raw instanceof ArrayBuffer)) return fail('ERR_CORRUPT', 'wasm module must be Uint8Array or ArrayBuffer');
  const b = raw instanceof Uint8Array ? raw : new Uint8Array(raw), store = opts.requireStoreAbi === true, ceil = store ? 64 : MAX_PAGES, maxP = opts.maxPages ?? ceil, reqAll = store ? false : (opts.requireAllPorts !== false);
  if (!Number.isInteger(maxP) || maxP < 1 || maxP > ceil) return fail('ERR_RIGHTS', `invalid maxPages ceiling ${maxP}`);
  if (b.length < 8 || [0, 0x61, 0x73, 0x6d, 1, 0, 0, 0].some((x, i) => b[i] !== x)) return fail('ERR_CORRUPT', 'invalid wasm 1.0 header');
  let pos = 8, memImps = 0, memMin = 0, memMax = 0, impFns = 0; const fnImps = new Set(), seen = new Set(), tTags = [], fnTypes = [], expFns = new Map();
  try {
    while (pos < b.length) {
      const id = b[pos++]; if (id > 13) return fail('ERR_CORRUPT', `invalid section ${id}`); if (id !== 0) { if (seen.has(id)) return fail('ERR_CORRUPT', `dup section ${id}`); seen.add(id); }
      const [sz, bs] = readLeb(b, pos, b.length), be = bs + sz; if (be > b.length) return fail('ERR_CORRUPT', 'truncated section');
      if (id === 5) return fail('ERR_RIGHTS', 'Section 5 memory forbidden'); if (id === 8 && store) return fail('ERR_WASM_ABI', 'Start section forbidden');
      if (id === 1) { let [cnt, p] = readLeb(b, bs, be);
        for (let i = 0; i < cnt; i++) { if (p >= be || b[p++] !== 0x60) return fail('ERR_CORRUPT', 'bad functype'); const [pc, p2] = readLeb(b, p, be); if (p2 + pc > be) return fail('ERR_CORRUPT', 'truncated params');
          const ps = b.subarray(p2, p2 + pc), [rc, p3] = readLeb(b, p2 + pc, be); if (p3 + rc > be) return fail('ERR_CORRUPT', 'truncated results'); const rs = b.subarray(p3, p3 + rc); p = p3 + rc;
          tTags.push(pc === 0 && rc === 1 && rs[0] === 0x7f ? 1 : (pc === 2 && ps[0] === 0x7e && ps[1] === 0x7e && rc === 1 && rs[0] === 0x7e ? 2 : 0)); } }
      else if (id === 3) { let [cnt, p] = readLeb(b, bs, be), ti; for (let i = 0; i < cnt; i++) { [ti, p] = readLeb(b, p, be); fnTypes.push(ti); } }
      else if (id === 7) { let [cnt, p] = readLeb(b, bs, be);
        for (let i = 0; i < cnt; i++) { const [nm, p2] = readStr(b, p, be); if (p2 >= be) return fail('ERR_CORRUPT', 'truncated export'); const [ei, p3] = readLeb(b, p2 + 1, be); if (b[p2] === 0) expFns.set(nm, ei); p = p3; } }
      else if (id === 2) {
        let [cnt, p] = readLeb(b, bs, be);
        for (let i = 0; i < cnt; i++) {
          const [mod, p2] = readStr(b, p, be), [fld, p3i] = readStr(b, p2, be); let p3 = p3i; if (p3 >= be) return fail('ERR_CORRUPT', 'truncated import'); const k = b[p3++];
          if (mod !== 'env') return fail('ERR_RIGHTS', `forbidden import ${mod}.${fld}`);
          if (k === 0) { if (!ALLOWED_FN.has(fld)) return fail('ERR_RIGHTS', `forbidden fn env.${fld}`); if (fnImps.has(fld)) return fail('ERR_CORRUPT', `dup fn env.${fld}`); [, p] = readLeb(b, p3, be); fnImps.add(fld); impFns++; }
          else if (k === 2) { if (fld !== 'memory' || p3 >= be || b[p3++] !== 1) return fail('ERR_RIGHTS', `forbidden mem env.${fld}`); [memMin, p3] = readLeb(b, p3, be); [memMax, p] = readLeb(b, p3, be); memImps++; }
          else return fail('ERR_RIGHTS', `forbidden import kind ${k}`);
        }
        if (p !== be) return fail('ERR_CORRUPT', 'trailing bytes in import section');
      }
      pos = be;
    }
  } catch (e) { return fail('ERR_CORRUPT', String(e?.message || e)); }
  if (memImps !== 1 || memMin < 1 || memMax < memMin || memMax > maxP) return fail('ERR_RIGHTS', `invalid env.memory (${memImps}, [${memMin},${memMax}] > ${maxP})`);
  if (reqAll) for (const fn of ALLOWED_FN) if (!fnImps.has(fn)) return fail('ERR_RIGHTS', `missing env.${fn}`);
  if (store) { const okE = (nm, tag) => { const fi = expFns.get(nm); return fi !== undefined && fi >= impFns && tTags[fnTypes[fi - impFns]] === tag; };
    if (!okE('alien_lib_init', 1) || !okE('worker_step', 2)) return fail('ERR_WASM_ABI', 'missing alien_lib_init / worker_step'); }
  return { ok: true, memMin, memMax, fnImports: [...fnImps].sort() };
}

export function workerRpc(w, msg, tx, matchFn, ms = 4000) {
  return new Promise((res) => {
    let done = false; const fin = (r) => { if (done) return; done = true; clearTimeout(t); w.removeEventListener('message', onM); w.removeEventListener('error', onE); w.removeEventListener('messageerror', onE); res(r); };
    const onM = (e) => { if (e.data && matchFn(e.data)) fin(e.data); }, onE = (e) => fin({ type: 'worker_error', code: 'ERR_TRAP', detail: String(e?.message || 'worker error') }),
      t = setTimeout(() => fin({ type: 'worker_timeout', code: 'ERR_TIMEOUT', detail: `timeout ${ms}ms` }), ms);
    w.addEventListener('message', onM); w.addEventListener('error', onE); w.addEventListener('messageerror', onE);
    try { tx?.length ? w.postMessage(msg, tx) : w.postMessage(msg); } catch (e) { fin({ type: 'worker_error', code: 'ERR_TRAP', detail: String(e?.message || e) }); }
  });
}

export const verifyExpectedCid = (exp, act) => typeof exp === 'string' && HEX64.test(exp) && exp === act;
const sha256Hex = async (b) => { let s = ''; for (const x of new Uint8Array(await crypto.subtle.digest('SHA-256', b))) s += x.toString(16).padStart(2, '0'); return s; };

export class MoveReplayWindow {
  constructor(maxWindow = 256) { this.maxWindow = maxWindow; this.hwmMoveId = 0; this.window = new Set(); }
  tryAccept(id) {
    if (!Number.isSafeInteger(id) || id <= 0 || id <= this.hwmMoveId || this.window.has(id)) return false; this.window.add(id);
    if (this.window.size > this.maxWindow) { let mn = Infinity; for (const x of this.window) if (x < mn) mn = x; this.window.delete(mn); if (mn > this.hwmMoveId) this.hwmMoveId = mn;
      for (const x of this.window) if (x <= this.hwmMoveId) this.window.delete(x); } return true;
  }
}

if (typeof self !== 'undefined' && typeof self.postMessage === 'function' && typeof window === 'undefined') {
  let inst = null, mem = null, principal = null, bootStarted = false;
  const moves = new MoveReplayWindow(256), callN = (nm, fb, ...a) => (typeof inst?.exports?.[nm] === 'function' ? Number(inst.exports[nm](...a)) : fb), bootErr = (code, detail) => self.postMessage({ type: 'boot_err', code, detail });
  self.addEventListener('message', async (ev) => {
    const m = ev.data; if (!m || typeof m !== 'object') return;
    if (m.type === 'boot') {
      if (bootStarted || inst) return bootErr('ERR_STATE', 'Worker boot already started or completed'); bootStarted = true;
      try {
        if (typeof SharedArrayBuffer !== 'undefined' && (m.wasmBytes instanceof SharedArrayBuffer || (ArrayBuffer.isView(m.wasmBytes) && m.wasmBytes.buffer instanceof SharedArrayBuffer))) return bootErr('ERR_CORRUPT',
          'SharedArrayBuffer forbidden');
        if (!(m.wasmBytes instanceof ArrayBuffer) && !(m.wasmBytes instanceof Uint8Array)) return bootErr('ERR_CORRUPT', 'wasmBytes must be ArrayBuffer or Uint8Array');
        const bytes = (m.wasmBytes instanceof Uint8Array ? m.wasmBytes : new Uint8Array(m.wasmBytes)).slice(), cid = await sha256Hex(bytes);
        if (!verifyExpectedCid(m.expectedCid, cid)) return bootErr('ERR_CORRUPT', 'missing or mismatched CID');
        const st = m.storeApp === true, chk = validateWorkerWasmSchema(bytes, { maxPages: m.maxPages ?? (st ? 64 : 512), requireAllPorts: !st, requireStoreAbi: st }); if (!chk.ok) return bootErr(chk.code, chk.detail);
        const wm = new WebAssembly.Memory({ initial: chk.memMin, maximum: chk.memMax }),
          wi = (await WebAssembly.instantiate(bytes, { env: { memory: wm, port_exec: (o, a) => BigInt(o) * 10n + BigInt(a), port_read: (s) => BigInt(s) + 1n, port_wait: (ms) => BigInt(ms) } })).instance;
        wi.exports.alien_lib_init?.(); mem = wm; inst = wi; principal = { dom: m.dom, gen: m.gen, ep: m.ep }; self.postMessage({ type: 'boot_ok', cid, memMin: chk.memMin, memMax: chk.memMax });
      } catch (e) { inst = mem = principal = null; bootErr('ERR_STATE', String(e?.message || e)); }
      return;
    }
    if (m.type === 'deliver_buffer') {
      let buf = m.buffer instanceof ArrayBuffer ? m.buffer : null; const mid = Number.isSafeInteger(m.return_move_id) && m.return_move_id > 0 ? m.return_move_id : 0;
      const scrub = () => { if (buf?.byteLength > 0) new Uint8Array(buf).fill(0); try { buf?.transfer?.(0); } catch (_) {} buf = null; }, drop = () => { scrub();
        self.postMessage({ type: 'move_ack', kind: 'scrub_and_drop', return_move_id: mid, bytes: 0, principal }); };
      if (!mid || !moves.tryAccept(mid) || !buf || !mem || !inst || m.scrub === true || !buf.byteLength || typeof inst.exports.alien_wasm_alloc !== 'function') return drop();
      const src = new Uint8Array(buf), len = src.byteLength; let ptr = 0;
      try { let raw; try { raw = inst.exports.alien_wasm_alloc(BigInt(len)); } catch (e) { if (e instanceof TypeError) raw = inst.exports.alien_wasm_alloc(len); else throw e; } const pb = typeof raw === 'bigint' ? raw : BigInt(raw);
        if (pb <= 0n || pb + BigInt(len) > BigInt(mem.buffer.byteLength) || pb > BigInt(Number.MAX_SAFE_INTEGER)) return drop(); ptr = Number(pb); new Uint8Array(mem.buffer, ptr, len).set(src); } catch (_) { return drop(); }
      scrub(); return self.postMessage({ type: 'move_ack', kind: 'copy_and_drop', return_move_id: mid, bytes: len, dest_ptr: ptr, principal });
    }
    if (!inst) return;
    if (m.type === 'step') { try { self.postMessage({ type: 'step_ok', reqId: m.reqId || 0, result: callN('worker_step', 0, BigInt(Number.isSafeInteger(m.w) ? m.w : 390), BigInt(Number.isSafeInteger(m.h) ? m.h : 844)),
      principal }); } catch (e) { self.postMessage({ type: 'step_err', reqId: m.reqId || 0, code: 'ERR_TRAP', detail: String(e?.message || e), principal }); } }
    else if (m.type === 'render_frame') {
      const w = Number.isSafeInteger(m.w) ? m.w : 400, h = Number.isSafeInteger(m.h) ? m.h : 256, seq = Number.isSafeInteger(m.seq) ? m.seq : 1;
      try {
        const stepOut = callN('worker_step', 0, BigInt(w), BigInt(h)), cols = callN('worker_layout_cols', 2, BigInt(w), 8n, 140n);
        const frameBuf = TE.encode(JSON.stringify({ v: 1, ack: 1, seq, w, h, cols, stepOut })).buffer;
        self.postMessage({ type: 'frame_ok', reqId: m.reqId || 0, stepOut, cols, frameBuf, subBuf: null, principal }, [frameBuf]);
      } catch (e) {
        self.postMessage({ type: 'frame_err', reqId: m.reqId || 0, code: 'ERR_TRAP', detail: String(e?.message || e), principal });
      }
    } else if (m.type === 'decode_png_thumb') {
      const buf = m.pngBuf instanceof ArrayBuffer ? m.pngBuf : null, u8 = buf ? new Uint8Array(buf) : null;
      try {
        if (!buf || buf.byteLength < 33 || buf.byteLength > 4194304) throw new Error('invalid png buffer size');
        const dv = new DataView(buf), hi = dv.getUint32(0, false), lo = dv.getUint32(4, false), pw = dv.getUint32(16, false), ph = dv.getUint32(20, false), okH = hi === 0x89504e47 && lo === 0x0d0a1a0a && dv.getUint32(8,
          false) === 13 && dv.getUint32(12, false) === 0x49484452 && pw >= 1 && pw <= 2048 && ph >= 1 && ph <= 2048;
        const okPx = okH ? callN('worker_check_png', pw * ph, BigInt(hi), BigInt(lo), BigInt(pw), BigInt(ph)) : 0, stepOut = callN('worker_step', 0, BigInt(pw), BigInt(ph)); let acc = 0;
        for (let i = 0; i < u8.length; i++) acc = (acc * 31 + u8[i]) >>> 0;
        if (!okH || okPx <= 0) return self.postMessage({ type: 'png_err', reqId: m.reqId || 0, code: 'ERR_CORRUPT', detail: 'invalid PNG header or IHDR in dom=17' });
        const rgba = (((64 + (acc & 0x7f)) << 24) | ((110 + ((acc >>> 8) & 0x6f)) << 16) | ((140 + ((acc >>> 16) & 0x5f)) << 8) | 0xff) >>> 0, thumbBuf = new Uint32Array([pw, ph, rgba, stepOut >>> 0]).buffer;
        self.postMessage({ type: 'png_ok', reqId: m.reqId || 0, w: pw, h: ph, rgba, stepOut, thumbBuf, principal }, [thumbBuf]);
      } catch (e) { self.postMessage({ type: 'png_err', reqId: m.reqId || 0, code: 'ERR_CORRUPT', detail: String(e?.message || e) }); } finally { if (u8?.byteLength > 0) u8.fill(0); }
    } else if (m.type === 'decode_tile') {
      const id = Number.isSafeInteger(m.tileId) ? m.tileId : 1;
      try { const stepOut = callN('worker_step', 0, BigInt(Number.isSafeInteger(m.w) ? m.w : 96), BigInt(Number.isSafeInteger(m.h) ? m.h : 64)), h = (Math.imul(id * 2654435761, 1) ^ stepOut) >>> 0;
        self.postMessage({ type: 'tile_ok', reqId: m.reqId || 0, tileId: id, stepOut, swatch: { r: 40 + (h & 0x7f), g: 55 + ((h >>> 8) & 0x7f), b: 70 + ((h >>> 16) & 0x7f) },
          principal }); } catch (e) { self.postMessage({ type: 'tile_err', reqId: m.reqId || 0, tileId: id, code: 'ERR_TRAP', detail: String(e?.message || e), principal }); }
    }
  });
}
