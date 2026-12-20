// examples/alien_browser/web/browser_wasm_host.mjs
// Zero-import Wasm32 bridge (AlienWasm), 4-tier module validators, and 64 MiB imgdec sandbox callers.

const TE = new TextEncoder();
const TD = new TextDecoder();

class Ptr {
  constructor(v) { this.v = v; }
}

function toWasmArg(x) {
  if (x instanceof Ptr) return x.v;
  return typeof x === "bigint" ? x : BigInt(Math.trunc(Number(x) || 0));
}

export class AlienWasm {
  constructor(exports) {
    this.e = exports;
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
    this.pcm = { ptr: 0, cap: 0 };
    this.imgScratch = { ptr: 0, cap: 0 };
    this.resetGen = 0;
    this.onFatal = null;
    this.img = null;
  }

  memoryBytes() { return this.e.memory.buffer.byteLength; }

  ensure(slot, need) {
    if (slot.cap >= need && slot.ptr) return slot;
    if (slot.ptr) { try { this.e.alien_wasm_free(slot.ptr, slot.cap); } catch {} }
    slot.ptr = 0;
    slot.cap = 0;
    const cap = Math.max(need, 64 * 1024);
    let ptr = 0;
    try { ptr = this.e.alien_wasm_alloc(cap); }
    catch (err) { this.recover(String(err)); return slot; }
    if (!ptr) { this.recover("out of memory"); return slot; }
    slot.ptr = ptr;
    slot.cap = cap;
    return slot;
  }

  put(bytes) {
    const n = bytes.length, alloc = Math.max(1, n);
    let ptr = 0;
    try { ptr = this.e.alien_wasm_alloc(alloc); }
    catch (err) { this.recover(String(err)); throw new Error("alien_wasm_alloc failed"); }
    if (!ptr) { this.recover("out of memory"); throw new Error("alien_wasm_alloc failed"); }
    if (n) new Uint8Array(this.e.memory.buffer, ptr, n).set(bytes);
    return [ptr, n, alloc];
  }

  free(a) {
    if (a && a[0]) { try { this.e.alien_wasm_free(a[0], a[2]); } catch {} }
  }

  lastError() {
    const raw = Number(this.e.alien_last_error ? this.e.alien_last_error() : 0);
    if (!Number.isFinite(raw) || raw === 0) return "";
    const base = raw >>> 0, buf = this.e.memory.buffer;
    if (base >= buf.byteLength) return "";
    const u = new Uint8Array(buf, base, Math.min(4096, buf.byteLength - base));
    let n = 0;
    while (n < u.length && u[n]) n++;
    return TD.decode(u.subarray(0, n));
  }

  _invoke(fn, big, slot) {
    try { return { ok: true, n: Number(fn(...big, slot.ptr, BigInt(slot.cap))) }; }
    catch (err) { this.recover(String(err)); return { ok: false, error: String(err) }; }
  }

  call(fnName, args, slot, minCap, retryOnResize) {
    const fn = this.e[fnName];
    if (!fn) throw new Error(`missing export ${fnName}`);
    const big = args.map(toWasmArg);
    this.ensure(slot, minCap);
    if (!slot.ptr || slot.cap < minCap) return { n: -1, error: "out of memory" };
    let r = this._invoke(fn, big, slot);
    if (!r.ok) return { n: -1, error: r.error };
    let n = r.n;
    if (n <= -2) {
      const need = -n - 1;
      if (need > 64 * 1024 * 1024) return { n: -1, error: "output too large" };
      this.ensure(slot, need);
      if (!slot.ptr || slot.cap < need) return { n: -1, error: "out of memory" };
      if (!retryOnResize) return { n, need };
      r = this._invoke(fn, big, slot);
      if (!r.ok) return { n: -1, error: r.error };
      n = r.n;
    }
    if (n === 0) {
      const msg = this.lastError();
      if (msg) { this.recover(msg); return { n: -1, error: msg }; }
    }
    return { n };
  }

  recover(msg) {
    console.warn("[alien_browser.wasm]", msg);
    this.img = null;
    try { if (this.e.alien_wasm_reset) this.e.alien_wasm_reset(); } catch {}
    for (const s of [this.frame, this.json, this.pcm, this.imgScratch]) {
      try { if (s && s.ptr) this.e.alien_wasm_free(s.ptr, s.cap); } catch {}
    }
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
    this.pcm = { ptr: 0, cap: 0 };
    this.imgScratch = { ptr: 0, cap: 0 };
    if (this.onFatal && /out of memory/i.test(String(msg))) this.onFatal(msg);
  }

  callRawBytes(fnName, args, slot, needCap, maxResizeCap = 0) {
    const fn = this.e[fnName];
    if (!fn) return null;
    this.ensure(slot, Math.max(1024, needCap));
    if (!slot.ptr || slot.cap < needCap) return null;
    const big = args.map(toWasmArg);
    let r = this._invoke(fn, big, slot);
    if (!r.ok) return null;
    let n = r.n;
    if (n < -1 && maxResizeCap > 0) {
      const need = -1 - n;
      if (need > maxResizeCap) return null;
      this.ensure(slot, need);
      if (!slot.ptr || slot.cap < need) return null;
      r = this._invoke(fn, big, slot);
      if (!r.ok) return null;
      n = r.n;
    }
    if (n < 0 || n > slot.cap) return null;
    const base = slot.ptr >>> 0, buf = this.e.memory.buffer;
    return base + n <= buf.byteLength ? new Uint8Array(buf, base, n).slice() : null;
  }

  callText(fnName, args, minCap = 65536, maxResizeCap = 4 * 1024 * 1024) {
    const raw = this.callRawBytes(fnName, args, this.json, minCap, maxResizeCap);
    return raw ? TD.decode(raw) : null;
  }

  callJson(fnName, args, retry = true) {
    const r = this.call(fnName, args, this.json, 256 * 1024, retry);
    if (r.n < 0 || r.n > this.json.cap) return null;
    const base = this.json.ptr >>> 0, buf = this.e.memory.buffer;
    if (base + r.n > buf.byteLength) return null;
    try { return JSON.parse(TD.decode(new Uint8Array(buf, base, r.n))); }
    catch { return null; }
  }

  withStrings(strs, fn) {
    const allocs = [];
    try {
      for (const s of strs) allocs.push(this.put(typeof s === "string" ? TE.encode(s) : s));
      return fn(...allocs.map((a) => [new Ptr(a[0]), BigInt(a[1])]));
    } finally {
      for (let i = allocs.length - 1; i >= 0; i--) this.free(allocs[i]);
    }
  }

  frameView(len) { return new Uint8ClampedArray(this.e.memory.buffer, this.frame.ptr, len); }

  frameImage(w, h) {
    const c = this.img, buf = this.e.memory.buffer;
    if (c && c.buf === buf && c.ptr === this.frame.ptr && c.w === w && c.h === h) return c.data;
    const data = new ImageData(new Uint8ClampedArray(buf, this.frame.ptr, w * h * 4), w, h);
    this.img = { buf, ptr: this.frame.ptr, w, h, data };
    return data;
  }
}

export const REQUIRED_WEB_EXPORTS = [
  "alien_wasm_alloc", "alien_wasm_free", "browser_render_web_rgba", "browser_web_status_json", "browser_web_put_image_rgba",
];
export const REQUIRED_WEB_V18_EXPORTS = [
  ...REQUIRED_WEB_EXPORTS, "browser_web_prepare_commit_frame", "browser_web_finalize_commit_frame", "browser_web_abort_frame",
];
export const REQUIRED_MEDIA_EXPORTS = [
  "alien_wasm_alloc", "alien_wasm_free", "browser_media_load_pdf_json", "browser_media_decode_audio_json",
  "browser_media_decode_audio_pcm", "browser_media_decode_image_rgba", "browser_media_decode_data_uri_rgba",
];
export const REQUIRED_JS_EXPORTS = [
  "alien_wasm_alloc", "alien_wasm_free", "browser_js_version", "browser_js_exec_page_json", "browser_js_eval_repl_json",
];

export async function tryCompileAndValidateWebWasm(buf, requiredExports = REQUIRED_WEB_EXPORTS) {
  if (!buf) return null;
  try {
    const mod = await WebAssembly.compile(buf);
    if (WebAssembly.Module.imports(mod).length !== 0) return null;
    const expMap = new Map(WebAssembly.Module.exports(mod).map((e) => [e.name, e.kind]));
    if (expMap.get("memory") !== "memory" || !requiredExports.every((k) => expMap.get(k) === "function")) return null;
    return { mod, inst: await WebAssembly.instantiate(mod, {}) };
  } catch { return null; }
}

export const tryCompileAndValidateMediaWasm = (buf) => tryCompileAndValidateWebWasm(buf, REQUIRED_MEDIA_EXPORTS);
export const tryCompileAndValidateJsWasm = (buf) => tryCompileAndValidateWebWasm(buf, REQUIRED_JS_EXPORTS);

export function putImageRgbaOnWasm(w, url, width, height, rgbaBytes) {
  if (!w || !w.e.browser_web_put_image_rgba || !width || !height || !rgbaBytes || rgbaBytes.length !== width * height * 4) return -1;
  return w.withStrings([url, rgbaBytes], (u, r) =>
    Number(w.e.browser_web_put_image_rgba(u[0].v, u[1], BigInt(width), BigInt(height), r[0].v, r[1])));
}

export function isInlineMediaDataUri(item) {
  return Boolean(item && (item.kind === "data"
    || (typeof item.payload === "string" && /^data:/i.test(item.payload))
    || (typeof item.key === "string" && /^idata:/i.test(item.key))));
}

function decodeImageViaWasm(w, prefix, maxDim, bytes, isDataUri) {
  if (!w) return null;
  const fnName = `${prefix}${isDataUri ? "decode_data_uri_rgba" : "decode_image_rgba"}`;
  if (!w.e[fnName]) return null;
  if (!w.imgScratch) w.imgScratch = { ptr: 0, cap: 0 };
  const raw = w.withStrings([bytes], (b) =>
    w.callRawBytes(fnName, isDataUri ? [...b] : [...b, BigInt(maxDim)], w.imgScratch, 262144, 16 * 1024 * 1024 + 64));
  if (!raw || raw.length < 12) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, 8);
  const iw = dv.getUint32(0, true), ih = dv.getUint32(4, true), need = iw * ih * 4;
  if (iw < 1 || ih < 1 || iw > maxDim || ih > maxDim || iw * ih > 4194304 || raw.length !== 8 + need) return null;
  return { w: iw, h: ih, rgba: raw.subarray(8, 8 + need) };
}

export const decodeImageViaImgdecWasm = (iw, bytes, isDataUri) => decodeImageViaWasm(iw, "browser_imgdec_", 2048, bytes, isDataUri);
export const decodeImageViaMediaWasm = (mw, bytes, isDataUri) => decodeImageViaWasm(mw, "browser_media_", 4096, bytes, isDataUri);

export function extractInlineMediaViaImgdecWasm(iw, htmlStr, maxItems = 24) {
  if (!iw || !iw.e.browser_imgdec_inline_media_json || typeof htmlStr !== "string" || !htmlStr) return [];
  const res = iw.withStrings([htmlStr], (h) => iw.callJson("browser_imgdec_inline_media_json", [...h, BigInt(maxItems)]));
  return Array.isArray(res) ? res.slice(0, maxItems) : [];
}
