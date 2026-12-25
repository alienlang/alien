// examples/alien_os/desktop/web/desktop_worker.mjs -- Self-contained Blob-URL TC1 Wasm Worker (zero ES imports).
// The host admits the module through the Pure Alien Section 10.1 import schema (desktop_ui_wasmscan.aln) before posting it; here the
// CID binds those exact bytes and the engine links only env.{port_exec,port_read,port_wait,memory} at the admitted memory limits.

const HEX64 = /^[0-9a-f]{64}$/, TE = new TextEncoder();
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
        const lim = { initial: m.memMin ?? 16, maximum: m.memMax ?? m.maxPages ?? 512 }, wm = new WebAssembly.Memory(lim), mod = await WebAssembly.compile(bytes);
        const imps = WebAssembly.Module.imports(mod);
        if (imps.some((x) => x.module !== 'env') || !imps.some((x) => x.name === 'memory' && x.kind === 'memory')) return bootErr('ERR_RIGHTS', 'forbidden import module or missing env.memory');
        const wi = await WebAssembly.instantiate(mod, { env: { memory: wm, port_exec: (o, a) => BigInt(o) * 10n + BigInt(a), port_read: (s) => BigInt(s) + 1n, port_wait: (ms) => BigInt(ms) } });
        wi.exports.alien_lib_init?.(); mem = wm; inst = wi; principal = { dom: m.dom, gen: m.gen, ep: m.ep }; self.postMessage({ type: 'boot_ok', cid, memMin: lim.initial, memMax: lim.maximum });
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
      let p = 0;
      try {
        if (!buf || buf.byteLength < 33 || buf.byteLength > 4194304) throw new Error('invalid png buffer size');
        const dv = new DataView(buf), pw = dv.getUint32(16, false), ph = dv.getUint32(20, false);
        p = (inst.exports.alien_wasm_alloc(u8.length) >>> 0); if (!p || p + u8.length > mem.buffer.byteLength) throw new Error('wasm alloc failed');
        new Uint8Array(mem.buffer, p, u8.length).set(u8);
        const rgba = callN('worker_png_rgba', 0, p, BigInt(u8.length)) >>> 0, stepOut = callN('worker_step', 0, BigInt(pw), BigInt(ph));
        if (!rgba) return self.postMessage({ type: 'png_err', reqId: m.reqId || 0, code: 'ERR_CORRUPT', detail: 'invalid PNG header or IHDR in dom=17' });
        const thumbBuf = new Uint32Array([pw, ph, rgba, stepOut >>> 0]).buffer;
        self.postMessage({ type: 'png_ok', reqId: m.reqId || 0, w: pw, h: ph, rgba, stepOut, thumbBuf, principal }, [thumbBuf]);
      } catch (e) { self.postMessage({ type: 'png_err', reqId: m.reqId || 0, code: 'ERR_CORRUPT', detail: String(e?.message || e) }); }
      finally { if (p && u8?.byteLength > 0 && p + u8.length <= mem.buffer.byteLength) { new Uint8Array(mem.buffer, p, u8.length).fill(0); inst.exports.alien_wasm_free?.(p, u8.length); } if (u8?.byteLength > 0) u8.fill(0); }
    } else if (m.type === 'decode_tile') {
      const id = Number.isSafeInteger(m.tileId) ? m.tileId : 1;
      try { const stepOut = callN('worker_step', 0, BigInt(Number.isSafeInteger(m.w) ? m.w : 96), BigInt(Number.isSafeInteger(m.h) ? m.h : 64)), sw = callN('worker_tile_swatch', 0, BigInt(id), BigInt(stepOut));
        self.postMessage({ type: 'tile_ok', reqId: m.reqId || 0, tileId: id, stepOut, swatch: { r: (sw >>> 16) & 0xff, g: (sw >>> 8) & 0xff, b: sw & 0xff },
          principal }); } catch (e) { self.postMessage({ type: 'tile_err', reqId: m.reqId || 0, tileId: id, code: 'ERR_TRAP', detail: String(e?.message || e), principal }); }
    }
  });
}
