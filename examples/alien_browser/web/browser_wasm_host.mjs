// examples/alien_browser/web/browser_wasm_host.mjs
// Zero-import Wasm32 bridge (AlienWasm), module validators, shell-logic calls, and 64 MiB imgdec sandbox callers.

const TE = new TextEncoder(), TD = new TextDecoder(), SLOTS = ["frame", "json", "pcm", "imgScratch"];
class Ptr { constructor(v) { this.v = v; } }
const toWasmArg = (x) => (x instanceof Ptr ? x.v : typeof x === "bigint" ? x : BigInt(Math.trunc(Number(x) || 0)));

// encodeInto stops at a whole scalar, within the cap.
export function boundedUtf8(value, cap) {
  const s = String(value || ""), buf = new Uint8Array(Math.min(cap, s.length * 3));
  return buf.subarray(0, TE.encodeInto(s, buf).written);
}
export function requireMedia(w, fn) {
  if (typeof w?.e?.[fn] !== "function") throw new Error(`ERR_NOSYS: ${fn} requires alien_browser_${fn.startsWith("browser_shell_") ? "shell" : "media"}.wasm`);
  return w;
}

export class AlienWasm {
  constructor(exports) {
    this.e = exports; this.resetGen = 0; this.trapped = false; this.onFatal = this.img = null;
    for (const k of SLOTS) this[k] = { ptr: 0, cap: 0 };
  }
  memoryBytes() { return this.e.memory.buffer.byteLength; }
  _free(ptr, cap) { if (ptr) { try { this.e.alien_wasm_free(ptr, cap); } catch {} } }
  _alloc(cap, throwErr) {
    let ptr = 0;
    try { ptr = this.e.alien_wasm_alloc(cap); } catch (err) { this.recover(String(err)); if (throwErr) throw new Error("alien_wasm_alloc failed"); return 0; }
    if (!ptr) { this.recover("out of memory"); if (throwErr) throw new Error("alien_wasm_alloc failed"); }
    return ptr;
  }
  ensure(slot, need) {
    if (slot.cap >= need && slot.ptr) return slot;
    this._free(slot.ptr, slot.cap);
    slot.ptr = slot.cap = 0;
    const cap = Math.max(need, 65536), ptr = this._alloc(cap, false);
    if (ptr) { slot.ptr = ptr; slot.cap = cap; }
    return slot;
  }
  put(bytes) {
    const n = bytes.length, alloc = Math.max(1, n), ptr = this._alloc(alloc, true);
    if (n) new Uint8Array(this.e.memory.buffer, ptr, n).set(bytes);
    return [ptr, n, alloc];
  }
  free(a) { if (a) this._free(a[0], a[2]); }
  lastError() {
    const raw = Number(this.e.alien_last_error?.() || 0), base = raw >>> 0, buf = this.e.memory.buffer;
    if (!Number.isFinite(raw) || !raw || base >= buf.byteLength) return "";
    const u = new Uint8Array(buf, base, Math.min(4096, buf.byteLength - base));
    const end = u.indexOf(0);
    return TD.decode(end < 0 ? u : u.subarray(0, end));
  }
  call(fnName, args, slot, minCap, retryOnResize, maxResize = 67108864, checkZeroErr = true) {
    const fn = this.e[fnName];
    if (!fn) throw new Error(`missing export ${fnName}`);
    const big = args.map(toWasmArg);
    // Stateful exports may reserve a larger slot but must not be replayed.
    let n, need = minCap;
    for (let pass = 0; pass < 2; pass++) {
      this.ensure(slot, need);
      if (!slot.ptr || slot.cap < need) return { n: -1, error: "out of memory" };
      if (pass && !retryOnResize) return { n, need };
      try { n = Number(fn(...big, slot.ptr, BigInt(slot.cap))); }
      catch (err) { this.recover(String(err)); return { n: -1, error: String(err) }; }
      if (pass || !(n <= -2)) break;
      need = -n - 1;
      if (maxResize <= 0 || need > maxResize) return { n: -1, error: "output too large" };
    }
    if (checkZeroErr && n === 0) { const msg = this.lastError(); if (msg) { this.recover(msg); return { n: -1, error: msg }; } }
    return { n };
  }
  recover(msg) {
    console.warn("[alien_browser.wasm]", msg);
    this.img = null; this.trapped = true;
    try { this.e.alien_wasm_reset?.(); } catch {}
    for (const k of SLOTS) { this._free(this[k]?.ptr, this[k]?.cap); this[k] = { ptr: 0, cap: 0 }; }
    if (this.onFatal && /out of memory/i.test(String(msg))) this.onFatal(msg);
  }
  _view(slot, n) {
    const base = slot.ptr >>> 0, buf = this.e.memory.buffer;
    return n >= 0 && n <= slot.cap && base + n <= buf.byteLength ? new Uint8Array(buf, base, n) : null;
  }
  callRawBytes(fnName, args, slot, needCap, maxResizeCap = 0) {
    if (!this.e[fnName]) return null;
    const r = this.call(fnName, args, slot, Math.max(1024, needCap), maxResizeCap > 0, maxResizeCap, false), v = this._view(slot, r.n);
    return v ? v.slice() : null;
  }
  callText(fnName, args, minCap = 65536, maxResizeCap = 4194304) {
    const raw = this.callRawBytes(fnName, args, this.json, minCap, maxResizeCap);
    return raw ? TD.decode(raw) : null;
  }
  callJson(fnName, args, retry = true, keepWire = false) {
    const r = this.call(fnName, args, this.json, 262144, retry), v = this._view(this.json, r.n);
    if (!v) return null;
    try {
      const wire = TD.decode(v), value = JSON.parse(wire);
      return keepWire ? { value, wire } : value;
    } catch { return null; }
  }
  withStrings(strs, fn) {
    const allocs = [];
    try {
      for (const s of strs) allocs.push(this.put(typeof s === "string" ? TE.encode(s) : s));
      return fn(...allocs.map((a) => [new Ptr(a[0]), BigInt(a[1])]));
    } finally { for (let i = allocs.length - 1; i >= 0; i--) this.free(allocs[i]); }
  }
  callStrJson(fn, strs, extra = [], retry = true, keepWire = false) { return this.withStrings(strs, (...p) => this.callJson(fn, [...p.flat(), ...extra], retry, keepWire)); }
  callStrText(fn, strs, extra = [], min = 65536, max = 4194304) { return this.withStrings(strs, (...p) => this.callText(fn, [...p.flat(), ...extra], min, max)); }
  callStrRaw(fn, strs, extra = [], slot = this.json, min = 4096, max = 0) { return this.withStrings(strs, (...p) => this.callRawBytes(fn, [...p.flat(), ...extra], slot, min, max)); }
  callStrRc(fn, strs, extra = []) {
    return this.withStrings(strs, (...p) => {
      try { return Number(this.e[fn](...[...p.flat(), ...extra].map(toWasmArg))); } catch (err) { this.trapped = true; throw err; }
    });
  }
  frameView(len) { return new Uint8ClampedArray(this.e.memory.buffer, this.frame.ptr, len); }
  frameImage(w, h) {
    const c = this.img, buf = this.e.memory.buffer;
    if (c && c.buf === buf && c.ptr === this.frame.ptr && c.w === w && c.h === h) return c.data;
    return (this.img = { buf, ptr: this.frame.ptr, w, h, data: new ImageData(new Uint8ClampedArray(buf, this.frame.ptr, w * h * 4), w, h) }).data;
  }
}

// Cold shell logic (alien_browser_shell.wasm). It holds no state, so any trap or excess growth replaces the instance before the next call.
export const RECYCLE_BYTES = 201326592;
let shell = null, shellMod = null;
export const bindShellWasm = (w) => Boolean(shell = w);
export async function bootShellWasm(buf, requireProtocol = false) {
  const cand = await tryCompileAndValidateWebWasm(buf, REQUIRED_SHELL_EXPORTS);
  if (!cand) return false;
  const w = new AlienWasm(cand.inst.exports);
  if (requireProtocol) {
    try {
      const ok = Boolean(
        w.callStrJson("browser_shell_call_json", ["chrome", "{\"op\":\"reload\",\"loading\":false,\"hasDoc\":false}"]) === "none" &&
        w.callStrJson("browser_shell_call_json", ["step", "{\"state\":{},\"ev\":{\"type\":\"noop\"}}"])?.state
      );
      if (!ok) return false;
    } catch { return false; }
  }
  shellMod = cand.mod; bindShellWasm(w);
  return true;
}
function liveShell() {
  if (shellMod && (shell.trapped || shell.memoryBytes() >= RECYCLE_BYTES)) {
    const bind = (inst) => bindShellWasm(new AlienWasm(inst.exports));
    // Engines that refuse synchronous instantiation keep the reset instance until its replacement is ready.
    try { bind(new WebAssembly.Instance(shellMod, {})); } catch { WebAssembly.instantiate(shellMod, {}).then(bind, () => {}); }
  }
  return shell;
}
export const wire = (x) => JSON.stringify(x, (_, v) => (typeof v === "string" && v.toWellFormed ? v.toWellFormed() : v));
export const viaShell = (w, fn) => (typeof w?.e?.[fn] === "function" ? w : requireMedia(liveShell(), fn));
export const sh = (op, x = {}) => viaShell(null, "browser_shell_call_json").callStrJson("browser_shell_call_json", [op, wire(x)]);
export const shText = (op, x = {}) => viaShell(null, "browser_shell_call_json").callStrText("browser_shell_call_json", [op, wire(x)]);

export const REQUIRED_SHELL_EXPORTS = [
  "alien_wasm_alloc", "alien_wasm_free", "browser_shell_call_json", "browser_shell_wasm_ceiling", "browser_media_url_bar_json", "browser_media_stream_prep",
  "browser_media_library_apply_json", "browser_media_devtools_report_json", "browser_media_form_rekey_json",
];
export const REQUIRED_WEB_EXPORTS = ["alien_wasm_alloc", "alien_wasm_free", "browser_render_web_rgba", "browser_web_status_json", "browser_web_put_image_rgba"];
export const REQUIRED_WEB_V18_EXPORTS = [...REQUIRED_WEB_EXPORTS, "browser_web_prepare_commit_frame", "browser_web_finalize_commit_frame", "browser_web_abort_frame"];
export const REQUIRED_MEDIA_EXPORTS = [
  "alien_wasm_alloc", "alien_wasm_free", "browser_media_load_pdf_json",
  "browser_media_decode_audio_json", "browser_media_decode_audio_pcm",
  "browser_media_decode_image_rgba", "browser_media_decode_data_uri_rgba",
];
export const REQUIRED_JS_EXPORTS = ["alien_wasm_alloc", "alien_wasm_free", "browser_js_version", "browser_js_exec_page_json", "browser_js_eval_repl_json"];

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
  if (!w?.e?.browser_web_put_image_rgba || !width || !height || rgbaBytes?.length !== width * height * 4) return -1;
  return w.withStrings([url, rgbaBytes], (u, r) => Number(w.e.browser_web_put_image_rgba(u[0].v, u[1], BigInt(width), BigInt(height), r[0].v, r[1])));
}

export const isInlineMediaDataUri = (item) =>
  Boolean(item && (item.kind === "data" || (typeof item.payload === "string" && /^data:/i.test(item.payload)) || (typeof item.key === "string" && /^idata:/i.test(item.key))));

function decodeImageViaWasm(w, prefix, maxDim, bytes, isDataUri) {
  const fnName = `${prefix}${isDataUri ? "decode_data_uri_rgba" : "decode_image_rgba"}`;
  if (!w?.e?.[fnName]) return null;
  w.imgScratch ||= { ptr: 0, cap: 0 };
  const raw = w.callStrRaw(fnName, [bytes], isDataUri ? [] : [BigInt(maxDim)], w.imgScratch, 262144, 16777280);
  if (!raw || raw.length < 12) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, 8), iw = dv.getUint32(0, true), ih = dv.getUint32(4, true), need = iw * ih * 4;
  return iw >= 1 && ih >= 1 && iw <= maxDim && ih <= maxDim && iw * ih <= 4194304 && raw.length === 8 + need ? { w: iw, h: ih, rgba: raw.subarray(8, 8 + need) } : null;
}

export const decodeImageViaImgdecWasm = (iw, bytes, isDataUri) => decodeImageViaWasm(iw, "browser_imgdec_", 2048, bytes, isDataUri);
export const decodeImageViaMediaWasm = (mw, bytes, isDataUri) => decodeImageViaWasm(mw, "browser_media_", 4096, bytes, isDataUri);
export function extractInlineMediaViaImgdecWasm(iw, htmlStr, maxItems = 24) {
  if (!iw?.e?.browser_imgdec_inline_media_json || typeof htmlStr !== "string" || !htmlStr) return [];
  const res = iw.callStrJson("browser_imgdec_inline_media_json", [htmlStr], [BigInt(maxItems)]);
  return Array.isArray(res) ? res.slice(0, maxItems) : [];
}
