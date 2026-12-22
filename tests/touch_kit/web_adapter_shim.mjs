// Node/Wasm32/Playwright host bridge shared by test_web_adapter.aln and test_ui_regression.aln.
// stdin carries a JSON-encoded S-expression program ([prelude, [name, form]...]) authored in .aln; this file only evaluates
// it against the real ext/touch{,_kit}/web modules, a CSP-strict mock DOM, the AOT Wasm32 core, and optional WebKit.
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import * as tkWeb from "../../ext/touch_kit/web/touch_kit_web.mjs";
import * as tkScroll from "../../ext/touch_kit/web/touch_kit_scroll.mjs";
import * as amNative from "../../ext/touch/web/am_web_native.mjs";
import * as amRec from "../../ext/touch/web/am_web_reconciler.mjs";
import * as amGest from "../../ext/touch/web/am_web_gestures.mjs";
import { decodeAmbp, encodeEvBatch } from "../../ext/touch/web/am_web_codec.mjs";
import { TextMeasurer } from "../../ext/touch/web/am_web_measure.mjs";

const flushMt = async (n = 4) => { for (let i = 0; i < n; i++) await Promise.resolve(); };

function mockDom({ dpr = 1, quantizeScroll = null } = {}) {
  class MockEl {
    constructor(tag, ns = null) {
      this.tagName = tag.toUpperCase(); this.localName = tag; this.namespaceURI = ns;
      this.attrs = new Map(); this.dataset = {};
      this.style = { _props: new Map(), setProperty(k, v) { this._props.set(k, String(v)); }, removeProperty(k) { this._props.delete(k); }, getPropertyValue(k) { return this._props.get(k) || ""; } };
      this.children = []; this.parentNode = null; this._isMountRoot = false; this._listeners = [];
      this._scrollTop = 0; this.scrollTopWrites = 0; this._value = ""; this.selectedIndex = 0; this.disabled = false;
      if (tag.toLowerCase() === "select") {
        Object.defineProperty(this, "value", { get() { return this.children[this.selectedIndex]?.value ?? ""; }, set(v) { const idx = this.children.findIndex((c) => c.value === String(v)); this.selectedIndex = idx >= 0 ? idx : -1; }, configurable: true });
      } else {
        Object.defineProperty(this, "value", { get() { return this._value; }, set(v) { this._value = String(v); }, configurable: true });
      }
      if (ns === "http://www.w3.org/2000/svg") Object.defineProperty(this, "className", { get() { return { baseVal: this.attrs.get("class") || "" }; }, configurable: true });
      else this.className = "";
      this.clientHeight = 400; this.scrollHeight = 4000; this.focused = false;
    }
    get isConnected() { for (let c = this; c; c = c.parentNode) if (c._isMountRoot) return true; return false; }
    set innerHTML(_v) { throw new Error("CSP violation: innerHTML forbidden!"); }
    get firstChild() { return this.children[0] || null; }
    get scrollTop() { return this._scrollTop; }
    set scrollTop(v) { this.scrollTopWrites++; const nv = Number(v); this._scrollTop = quantizeScroll ? quantizeScroll(nv) : nv; }
    setAttribute(k, v) {
      const s = String(v); this.attrs.set(k, s); if (k === "src") this.src = s;
      if (k.startsWith("data-")) this.dataset[k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase())] = s;
    }
    getAttribute(k) { return this.attrs.has(k) ? this.attrs.get(k) : null; }
    removeAttribute(k) { this.attrs.delete(k); if (k === "src") delete this.src; }
    appendChild(c) { c.parentNode = this; this.children.push(c); return c; }
    removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); c.parentNode = null; return c; }
    replaceChild(n, o) { const i = this.children.indexOf(o); if (i >= 0) { this.children[i] = n; n.parentNode = this; o.parentNode = null; } return o; }
    replaceChildren(...ks) { for (const c of this.children) c.parentNode = null; this.children = []; for (const k of ks) this.appendChild(k); }
    remove() { this.parentNode?.removeChild(this); }
    focus() { this.focused = true; this.onFocusHook?.(); }
    blur() { this.focused = false; }
    closest(sel) { if (sel === "[data-am-screen-id]") for (let c = this; c; c = c.parentNode) if (c.dataset?.amScreenId) return c; return null; }
    addEventListener(type, fn, opts = {}) {
      const e = { type, fn, capture: typeof opts === "boolean" ? opts : !!opts.capture }; this._listeners.push(e);
      opts?.signal?.addEventListener?.("abort", () => { const i = this._listeners.indexOf(e); if (i >= 0) this._listeners.splice(i, 1); });
    }
    dispatchEvent(ev) {
      ev.target = ev.target || this; ev.defaultPrevented = false; ev.preventDefault = () => { ev.defaultPrevented = true; };
      let stop = false, stopImm = false; ev.stopPropagation = () => { stop = true; }; ev.stopImmediatePropagation = () => { stop = true; stopImm = true; };
      const p = []; for (let c = this; c; c = c.parentNode) p.unshift(c);
      for (const n of p) { for (const l of [...n._listeners]) if (l.type === ev.type && l.capture) { l.fn(ev); if (stopImm) return; } if (stop) return; }
      for (const n of [...p].reverse()) { for (const l of [...n._listeners]) if (l.type === ev.type && !l.capture) { l.fn(ev); if (stopImm) return; } if (stop) return; }
    }
  }
  const winLs = [], doc = { createElement: (t) => new MockEl(t), createElementNS: (ns, t) => new MockEl(t, ns), activeElement: null };
  const win = {
    document: doc, devicePixelRatio: dpr,
    addEventListener(t, fn, o) { const e = { t, fn }; winLs.push(e); o?.signal?.addEventListener?.("abort", () => { const i = winLs.indexOf(e); if (i >= 0) winLs.splice(i, 1); }); },
    dispatchWindow(t, ev = {}) { for (const l of [...winLs]) if (l.t === t) l.fn(ev); },
    matchMedia: () => ({ matches: false }), getComputedStyle: () => ({ position: "relative" }),
  };
  return { doc, win };
}

// Instantiate the AOT showcase (alien_touch_core.wasm + showcase.aot.wasm) and expose one AMMQ/AMBP step per call.
async function showcase(dir) {
  let appEx; const app = {};
  for (const k of ["init", "update", "view", "render_row", "meta"]) app[k] = (...a) => appEx[k](...a);
  const { exports: core } = (await WebAssembly.instantiate(fs.readFileSync(path.join(dir, "alien_touch_core.wasm")), { app })).instance;
  const mkG = (m, v) => new WebAssembly.Global({ value: "i32", mutable: m }, v);
  appEx = (await WebAssembly.instantiate(fs.readFileSync(path.join(dir, "showcase.aot.wasm")), { env: { ...core, rodata_base: mkG(false, core.am_wasm_rodata_base()), aot_sp: mkG(true, core.am_wasm_argstack_base()) } })).instance.exports;
  const initRc = core.am_wasm_init(2, 37, 2), outPtr = core.am_wasm_out_ptr() >>> 0, regRc = core.am_wasm_register_aot();
  const measurer = new TextMeasurer({ segmenter: null, ctx: { font: "14px sans-serif", measureText(s) { const m = /(\d+(?:\.\d+)?)px/.exec(this.font); return { width: String(s).length * (m ? parseFloat(m[1]) : 14) * 0.56 }; } } });
  let committed = { nodes: new Map(), root: 0, stack: [] }, ledger = amGest.EMPTY_LEDGER, epoch = 0, frame = 0;
  const out = () => { const v = new DataView(core.memory.buffer, outPtr, 32); return { flags: v.getUint32(4, true), token: v.getBigUint64(8, true), ptr: v.getUint32(16, true), len: v.getUint32(20, true) }; };
  const wBuf = (k, bs) => { const ptr = core.am_wasm_buf_ptr(k) >>> 0, cap = core.am_wasm_buf_cap(k) >>> 0; if (bs.length > cap) throw new Error(`buffer ${k} overflow: ${bs.length} > ${cap}`); new Uint8Array(core.memory.buffer).set(bs, ptr); };
  const step = (evs) => {
    const raw = encodeEvBatch(0, epoch, frame, evs.map((e) => ({ ts: 0, arg0: 0, arg1: 0, arg2: 0, arg3: 0, arg4: 0, aux: 0, str: "", ...e })));
    wBuf(1, raw); let rc = core.am_wasm_step(raw.length);
    while (rc === 1) { const o = out(); if (o.flags !== 2) throw new Error(`expected AMMQ flag 2, got ${o.flags}`); const ammr = measurer.measureAmmq(new Uint8Array(core.memory.buffer).slice(o.ptr, o.ptr + o.len), 1); wBuf(2, ammr); rc = core.am_wasm_provide_measures(o.token, ammr.length); }
    const o = out(), ambp = new Uint8Array(core.memory.buffer).slice(o.ptr, o.ptr + o.len), cmRc = core.am_wasm_commit(o.token);
    if (core.am_wasm_read_effects() === 0 && out().len > 0) core.am_wasm_ack_effects();
    const prep = amRec.prepare(decodeAmbp(ambp, 2), committed, ledger);
    committed = prep.sh; ledger = prep.nextLedger; epoch = prep.patch.viewEpoch; frame = prep.patch.frameSeq;
    return { rc, flags: o.flags, cmRc };
  };
  return { initRc, regRc, step, committed: () => committed, epoch: () => epoch };
}

// Serve the bundle to Playwright WebKit (hasTouch, 390x844) and return raw DOM overflow + hit-test facts (or installed:false).
async function webkitProbe(dir) {
  let pw; try { pw = await import("playwright"); } catch (e) {
    if (e?.code === "ERR_MODULE_NOT_FOUND" && e.message.startsWith("Cannot find package 'playwright'")) return { installed: false };
    throw e;
  }
  const mime = { ".html": "text/html", ".mjs": "text/javascript", ".js": "text/javascript", ".css": "text/css", ".wasm": "application/wasm", ".png": "image/png" };
  const srv = http.createServer((req, res) => {
    const rel = (req.url || "/").split("?")[0] === "/" ? "/index.html" : req.url.split("?")[0], fp = path.join(dir, path.normalize(rel));
    if (!fp.startsWith(dir) || !fs.existsSync(fp)) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { "Content-Type": mime[path.extname(fp)] || "application/octet-stream" }); fs.createReadStream(fp).pipe(res);
  });
  await new Promise((resolve, reject) => { srv.once("error", reject); srv.listen(0, "127.0.0.1", resolve); });
  let browser;
  try {
    browser = await pw.webkit.launch();
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true }), page = await ctx.newPage();
    await page.goto(`http://127.0.0.1:${srv.address().port}/`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => Boolean(window.__touchKitShowcase?.host?.ready?.()));
    const dom = await page.evaluate(() => ({
      sw: document.documentElement.scrollWidth, cw: document.documentElement.clientWidth, ih: window.innerHeight,
      els: [...document.querySelectorAll("[role='button'],button,input")].map((e) => {
        const r = e.getBoundingClientRect(), hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
        return [r.width, r.height, r.top, r.bottom, Boolean(hit) && (e.contains(hit) || hit.contains(e))];
      }),
    }));
    await ctx.close();
    return { installed: true, ...dom };
  } finally {
    try { await browser?.close(); } finally { srv.close(); srv.closeAllConnections(); }
  }
}

// Minimal S-expression evaluator: forms are JSON arrays, strings are variable refs, ["q", s] is a string literal.
const B = { ...tkWeb, ...tkScroll, ...amNative, ...amRec, ...amGest, mockDom, showcase, webkitProbe };
const K = { true: true, false: false, null: null, undefined: undefined };
const rng = (a, n, s = 1) => { const r = []; for (let i = a; i < n; i += s) r.push(i); return r; };
const OPS = {
  "+": (...a) => a.reduce((x, y) => x + y), "-": (a, ...r) => (r.length ? r.reduce((x, y) => x - y, a) : -a),
  "*": (a, b) => a * b, "/": (a, b) => a / b, bor: (a, b) => a | b, ">>>": (a, b) => a >>> b,
  "===": (a, b) => a === b, "!==": (a, b) => a !== b, "<": (a, b) => a < b, ">": (a, b) => a > b, "??": (a, b) => a ?? b,
  not: (a) => !a, bool: Boolean, str: String, big: BigInt, json: (v) => JSON.stringify(v), arr: (...a) => a,
  new: (C, ...a) => new C(...a), apply: (f, ...a) => f(...a), at: (o, k) => o[k], "at?": (o, k) => o?.[k],
  "put@": (o, k, v) => (o[k] = v), range: (a, b) => rng(a, b), flush: () => flushMt(),
};
class Scope { constructor(p) { this.p = p; this.v = new Map(); } }
const look = (sc, k) => {
  for (let s = sc; s; s = s.p) if (s.v.has(k)) return s.v.get(k);
  if (Object.hasOwn(B, k)) return B[k]; if (k in globalThis) return globalThis[k]; throw new Error(`tk_bridge: unbound ${k}`);
};
const assign = (sc, k, v) => { for (let s = sc; s; s = s.p) if (s.v.has(k)) { s.v.set(k, v); return v; } throw new Error(`tk_bridge: set! unbound ${k}`); };
const idx = (op, n) => (op === "get" || op === "get?" ? [1] : op === "put" ? [1, 3] : op === "call" || op === "call?" ? [1, ...rng(3, n)] : op === "obj" ? rng(2, n, 2) : rng(1, n));
const fin = (f, v, sc) => {
  switch (f[0]) {
    case "get": return f.slice(2).reduce((o, k) => o[k], v[0]);
    case "get?": return f.slice(2).reduce((o, k) => o?.[k], v[0]);
    case "put": return (v[0][f[2]] = v[1]);
    case "call": return v[0][f[2]](...v.slice(1));
    case "call?": return v[0]?.[f[2]]?.(...v.slice(1));
    case "obj": { const o = {}; for (let i = 1; i < f.length; i += 2) o[f[i]] = v[(i - 1) / 2]; return o; }
    default: return Object.hasOwn(OPS, f[0]) ? OPS[f[0]](...v) : look(sc, f[0])(...v);
  }
};
const body = (f, from, sc) => { let r; for (let i = from; i < f.length; i++) r = ev(f[i], sc); return r; };
const mkFn = (ps, f, sc) => function (...a) {
  const s = new Scope(sc); s.v.set("this", this);
  for (let i = 0; i < ps.length; i++) { if (ps[i] === "&") { s.v.set(ps[i + 1], a.slice(i)); break; } s.v.set(ps[i], a[i]); }
  return body(f, 2, s);
};
function ev(f, sc) {
  if (typeof f === "string") return Object.hasOwn(K, f) ? K[f] : look(sc, f);
  if (!Array.isArray(f)) return f;
  switch (f[0]) {
    case "q": return f[1];
    case "do": return body(f, 1, sc);
    case "def": { const v = ev(f[2], sc); sc.v.set(f[1], v); return v; }
    case "set": return assign(sc, f[1], ev(f[2], sc));
    case "if": return ev(f[1], sc) ? ev(f[2], sc) : ev(f[3], sc);
    case "and": { let r = true; for (let i = 1; i < f.length && (r = ev(f[i], sc)); i++); return r; }
    case "or": { let r = false; for (let i = 1; i < f.length && !(r = ev(f[i], sc)); i++); return r; }
    case "fn": return mkFn(f[1], f, sc);
    case "for": { for (const x of ev(f[2], sc)) { const s = new Scope(sc); s.v.set(f[1], x); body(f, 3, s); } return undefined; }
    case "while": { while (ev(f[1], sc)) body(f, 2, new Scope(sc)); return undefined; }
    case "promise": return new Promise((res, rej) => { const s = new Scope(sc); s.v.set(f[1][0], res); if (f[1][1]) s.v.set(f[1][1], rej); body(f, 2, s); });
    case "catchName": try { ev(f[1], sc); return ""; } catch (e) { return e?.name ?? String(e); }
    case "pick": return Object.fromEntries(f.slice(1).map((k) => [k, look(sc, k)]));
    case "await": throw new Error("tk_bridge: await is only allowed in statement/argument position of top-level forms");
    default: return fin(f, idx(f[0], f.length).map((i) => ev(f[i], sc)), sc);
  }
}
const AW = new WeakMap();
const hasAw = (f) => {
  if (!Array.isArray(f) || f[0] === "q") return false;
  if (!AW.has(f)) AW.set(f, f[0] === "await" || f.some(hasAw));
  return AW.get(f);
};
// Generator evaluator for forms containing await: each (await e) yields exactly one promise to run(), so
// synchronous stretches never yield and await tick counts match the equivalent hand-written async JS.
function* gev(f, sc) {
  if (!hasAw(f)) return ev(f, sc);
  switch (f[0]) {
    case "await": return yield ev(f[1], sc);
    case "do": { let r; for (let i = 1; i < f.length; i++) r = yield* gev(f[i], sc); return r; }
    case "def": { const v = yield* gev(f[2], sc); sc.v.set(f[1], v); return v; }
    case "set": return assign(sc, f[1], yield* gev(f[2], sc));
    case "q": case "if": case "and": case "or": case "fn": case "for": case "while": case "promise": case "catchName": case "pick":
      throw new Error(`tk_bridge: await inside ${f[0]} is unsupported`);
    default: { const v = []; for (const i of idx(f[0], f.length)) v.push(yield* gev(f[i], sc)); return fin(f, v, sc); }
  }
}
async function run(f, sc) {
  const g = gev(f, sc); let r = g.next();
  while (!r.done) { let v, ok = true; try { v = await r.value; } catch (e) { ok = false; v = e; } r = ok ? g.next(v) : g.throw(v); }
  return r.value;
}

const [prelude, ...suites] = JSON.parse(fs.readFileSync(0, "utf8")), root = new Scope(null), out = {};
await run(prelude, root);
for (const [name, form] of suites) out[name] = await run(form, new Scope(root));
process.stdout.write(JSON.stringify(out, (_k, v) => (typeof v === "bigint" ? `${v}n` : v === undefined ? { $undef: true } : v)) + "\n");
