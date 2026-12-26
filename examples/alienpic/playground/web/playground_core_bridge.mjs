// examples/alienpic/playground/web/playground_core_bridge.mjs
// Thin browser/Node bridge to the Pure-Alien playground_core.wasm library.

import { base64ToBytes, bytesToBase64, compileWasmModule, createStatelessWasmCaller, plain } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
export const wellFormed = (s) => (typeof s.toWellFormed === "function" ? s.toWellFormed() : TD.decode(TE.encode(s)));

/** Exact JSON UTF-8 bytes of well-formed s. */
const jsonStrBytes = (s, n = (re) => s.length - s.replace(re, "").length) => 2 + TE.encode(s).length
  + n(/["\\\0-\x1f]/g) + 4 * n(/[\0-\x07\v\x0e-\x1f]/g);
const jsonW = (c, m) => (typeof c === "string" ? jsonStrBytes(c) : typeof c === "object" && c ? m.get(c)
  : typeof c === "boolean" || Number.isFinite(c) ? String(c).length : 4);

/** Copy raw own JSON RPC data in O(V + E), or throw; chk only validates. m: active 0, chk null, copy, bytes. */
export function rpcCopy(v, cap = 8 << 20, m = new Map(), chk, skip) {
  if (!m.size && jsonW(v, m) > cap) throw new RangeError("JSON RPC params exceed 8 MiB"); // a primitive root
  if (typeof v === "string") return chk ? v : wellFormed(v);
  if (typeof v === "function" || typeof v === "symbol") return undefined;
  if (typeof v === "bigint" || ArrayBuffer.isView(v) || m.get(v) === 0) throw new TypeError("Unsafe JSON RPC params");
  if (!v || typeof v !== "object") return v;
  if (m.get(v) || (chk && m.has(v))) return m.get(v); // shared DAG nodes copy once
  const tj = v.toJSON, at = (k) => (k === "toJSON" ? tj : v[k]); // toJSON is read once
  if (typeof tj === "function") throw new TypeError("Unsafe JSON RPC params");
  m.set(v, 0); // active: a repeat is a cycle
  const arr = Array.isArray(v), n = arr ? v.length : 0, out = Object.setPrototypeOf(arr ? [] : {}, null);
  if (chk) { // present own slots, uncapped
    for (const k of arr ? Object.getOwnPropertyNames(v) : Object.keys(v)) {
      if ((!arr || (k === String(k >>> 0) && k < n)) && Object.hasOwn(v, k)) rpcCopy(at(k), cap, m, chk);
    }
    return void m.set(v, null);
  }
  let w = 1 + 2 * n; // [a,b]: 1 + sum(w + 1); {"k":v}: 1 + sum(k + 2 + w)
  const set = (k, c) => {
    w += !arr && c === undefined ? 0 : (arr ? -1 : jsonStrBytes(k) + 2) + jsonW(c, m);
    out[k] = c;
  };
  for (let i = 0; i < n && w <= cap; i++) set(i, Object.hasOwn(v, i) ? rpcCopy(v[i], cap, m) : undefined);
  const keys = arr ? [] : Object.keys(v).filter((k) => k !== skip), nk = keys.map(wellFormed), held = new Map();
  for (let j = 0, last = new Map(nk.map((k, i) => [k, i])); j < keys.length && w <= cap; j++) {
    if (!Object.hasOwn(v, keys[j])) continue; // deleted: keep an earlier twin
    const x = at(keys[j]), keep = last.get(nk[j]) === j;
    set(nk[j], keep ? rpcCopy(x, cap, m) : void rpcCopy(x, cap, m, true)); // twin: check, hold
    if (keep) held.delete(nk[j]); else held.set(nk[j], x);
  }
  for (const [k, x] of held) if (w <= cap) set(k, rpcCopy(x, cap, m)); // later twin deleted
  if (w > cap || (cap < 2 && !skip)) throw new RangeError("JSON RPC params exceed 8 MiB"); // a 2 B {} / [] too
  m.set(v, out).set(out, Math.max(2, w));
  return out;
}

/** Fetch (or read under Node) a same-directory Pure-Alien Wasm32 module as a stateless caller. */
export async function loadWasm(name, label) {
  const url = new URL(`./${name}.wasm`, import.meta.url), resp = url.protocol === "file:" ? null : await fetch(url);
  if (resp && !resp.ok) throw new Error(`HTTP ${resp.status} fetching ${name}.wasm`);
  const bytes = resp ? new Uint8Array(await resp.arrayBuffer()) : (await import("node:fs")).readFileSync(url);
  return createStatelessWasmCaller({ module: await compileWasmModule(bytes), label });
}

const coreCaller = await loadWasm("playground_core", "pg_core");

export function pgCoreCall(op, params = {}, initCap = 65536) {
  const o = wellFormed(String(op)), p = params && typeof params === "object" ? params : {};
  const req = rpcCopy(p, (8 << 20) - 6 - jsonStrBytes(o), new Map(), false, "op"); // p.op is replaced
  req.op = o;
  return coreCaller.callJson("pg_core_call", TE.encode(JSON.stringify(req)), { initCap });
}

/** Pure-Alien step machine (op = app_script | os_script | ...): start {name, args, live}, resume {k, res, live}.
 *  Replies are a step {ok, step: [name, ...args], k} or a terminal {ok, done, result}; else {scriptFailed, error}. */
const isStep = (s) => s?.ok === true && Array.isArray(s.step) && s.step.length > 0 && typeof s.step[0] === "string"
  && plain(s.k) && s.done === undefined && s.result === undefined;
const isDone = (s) => s?.ok === true && s.done === true && s.step === undefined && s.k === undefined && plain(s.result);
function* scriptSteps(op, name, args, live, call) {
  let s = call(op, { name, args, live: live() });
  for (let n = 0; isStep(s) && n < 100000; n++) {
    s = call(op, { k: s.k, res: (yield s.step) ?? null, live: live() });
  }
  if (isDone(s)) return s.result;
  return { ok: false, scriptFailed: true, error: s?.error || `${op}: malformed or unfinished Pure-Alien flow` };
}
const hostStep = (op, steps, [fn, ...a]) => {
  if (!Object.hasOwn(steps, fn)) throw new Error(`${op}: unknown host step ${fn}`);
  return steps[fn](...a);
};

/** Drive a step-machine flow, then fin(result) in the SAME turn as the last host step (a gate check and its
 *  effect never straddle a microtask). Only thenable host results are awaited; returns fin's value or a Promise. */
export function pgRunScriptThen(op, name, args, steps, live = () => ({}), call = pgCoreCall, fin = (x) => x) {
  const g = scriptSteps(op, name, args, live, call);
  const run = (r) => {
    while (!r.done) {
      const v = hostStep(op, steps, r.value);
      if (v && typeof v.then === "function") return Promise.resolve(v).then((x) => run(g.next(x)));
      r = g.next(v);
    }
    return fin(r.value);
  };
  return run(g.next());
}
/** Promise-returning pgRunScriptThen (sync host steps + effects still share one turn). */
export async function pgRunScript(...a) { return pgRunScriptThen(...a); }

/** Synchronous pgRunScript (every host step is synchronous). */
export function pgRunScriptSync(op, name, args, steps, live = () => ({}), call = pgCoreCall) {
  const g = scriptSteps(op, name, args, live, call);
  for (let r = g.next(); ; r = g.next(hostStep(op, steps, r.value))) if (r.done) return r.value;
}

export function pgB64uEncode(bytes) {
  const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
  const r = coreCaller.callBytes("pg_b64u_encode", u8, { initCap: Math.max(64, Math.ceil((u8.length * 4) / 3) + 16) });
  if (!r.ok) throw new Error(r.error);
  return TD.decode(r.bytes);
}

export function pgB64uDecode(b64u, maxBytes) {
  const okMax = Number.isInteger(maxBytes) && maxBytes >= 0 && maxBytes <= 0x7fffffff;
  if (!okMax) throw new Error(`Invalid maxBytes for pgB64uDecode: ${maxBytes}`);
  const ascii = TE.encode(String(b64u ?? "")), inp = new Uint8Array(4 + ascii.length);
  new DataView(inp.buffer).setUint32(0, maxBytes, true);
  inp.set(ascii, 4);
  const initCap = Math.min(Math.max(64, maxBytes + 64), 65536);
  const r = coreCaller.callBytes("pg_b64u_decode", inp, { initCap });
  const payload = r.bytes.subarray(1), why = r.error || (r.bytes[0] ? TD.decode(payload) : "");
  if (!r.ok || r.bytes[0] !== 0) throw new Error(why || "Invalid base64url share payload");
  return payload.slice();
}

/** [a_len:u32_le] + a + b, the input of the Wasm exports that take two byte strings. */
export function frame2(a, b) {
  const inp = new Uint8Array(4 + a.length + b.length);
  new DataView(inp.buffer).setUint32(0, a.length, true);
  inp.set(a, 4);
  inp.set(b, 4 + a.length);
  return inp;
}
/** Verdict of a Pure-Alien admission check ("pg_check") on request req with the bytes, or canonical base64 text, beside it;
 *  null when it is refused or the core fails. */
export function pgCheck(req, beside = "") {
  try {
    const text = typeof beside === "string", bytes = text ? base64ToBytes(beside) : beside;
    if (text && bytesToBase64(bytes) !== beside) return null; // the native decoder alone is lenient
    const r = coreCaller.callJson("pg_check", frame2(TE.encode(JSON.stringify(rpcCopy(req))), bytes), { initCap: 65536 });
    return r?.ok === true ? r : null;
  } catch { return null; }
}

export function pgBuildMultipart(meta, photoBytes) {
  const inp = frame2(TE.encode(JSON.stringify(rpcCopy(meta))), photoBytes?.length > 0 ? photoBytes : []);
  const r = coreCaller.callBytes("pg_build_multipart", inp, { initCap: inp.length + 1024 });
  if (!r.ok || r.bytes.length < 4) throw new Error(r.error || "pg_build_multipart failed");
  const ctLen = new DataView(r.bytes.buffer, r.bytes.byteOffset, 4).getUint32(0, true);
  return { contentType: TD.decode(r.bytes.subarray(4, 4 + ctLen)), bodyBytes: r.bytes.slice(4 + ctLen) };
}

const VT_HTML = "div span pre button table thead tbody tr th td ul li details summary input label select option img";
const VT_SVG = "svg path rect line polyline circle text", VT_NS = "http://www.w3.org/2000/svg";
const VT_TAGS = new Map([["", new Set(VT_HTML.split(" "))], [VT_NS, new Set(VT_SVG.split(" "))]]);
const VT_ATTRS = new Map(Object.entries({
  input: "type accept placeholder value checked disabled readonly name", label: "for", select: "name disabled",
  option: "value selected", img: "alt width height", details: "open", th: "colspan rowspan", td: "colspan rowspan",
  svg: "viewBox width height", path: "d fill stroke stroke-width", rect: "x y width height rx fill",
  line: "x1 y1 x2 y2 stroke stroke-width stroke-dasharray", polyline: "points fill stroke stroke-width",
  circle: "cx cy r fill", text: "x y fill font-size font-family",
}).map(([t, a]) => [t, new Set(a.split(" "))]));
const VT_PAINT = /^(none|currentColor|#[0-9a-fA-F]{3,8}|rgba?\([0-9.,%\s]+\))$/;
const vtAttrOk = (tag, k, v) => /^(id|title|role|tabindex|aria-[a-z-]+|data-[a-z0-9-]+)$/.test(k)
  || (VT_ATTRS.get(tag)?.has(k) === true && (k !== "type" || /^(file|text|checkbox)$/.test(v))
    && ((k !== "fill" && k !== "stroke") || VT_PAINT.test(v)));

/** Build an allowlisted Pure-Alien view tree { tag, cls, text, attrs, ns, act, disabled, ref, kids } into DOM. */
export function buildTree(doc, n, onAct = null, refs = null) {
  if (!VT_TAGS.get(n.ns || "")?.has(n.tag)) throw new Error(`buildTree refused <${n.tag}> (ns=${n.ns || "html"})`);
  const attrs = Object.entries(n.attrs || {}).map(([k, v]) => [k, String(v)]);
  for (const [k, v] of attrs) if (!vtAttrOk(n.tag, k, v)) throw new Error(`buildTree refused <${n.tag} ${k}="${v}">`);
  const el = n.ns ? doc.createElementNS(n.ns, n.tag) : doc.createElement(n.tag);
  if (n.cls) el.setAttribute("class", String(n.cls));
  if (n.text !== undefined) el.textContent = String(n.text);
  for (const [k, v] of attrs) el.setAttribute(k, v);
  if (n.tag === "button") { el.type = "button"; el.disabled = !!n.disabled; }
  if (n.act) el.addEventListener("click", () => onAct?.(n, el));
  if (n.ref && refs) refs[n.ref] = el;
  for (const k of n.kids || []) el.appendChild(buildTree(doc, k, onAct, refs));
  return el;
}

const UI_OPS = { __proto__: null,
  text: (el, s) => { el.textContent = s; }, val: (el, v) => { el.value = v; }, off: (el, v) => { el.disabled = v; },
  data: (el, k, v) => { el.dataset[k] = v; }, cls: (el, c, on) => { el.classList.toggle(c, on); },
  kids: (el, ns) => el.replaceChildren(...ns), add: (el, ns) => el.append(...ns), pre: (el, ns) => el.prepend(...ns),
  pick: (el, key, val, cls, aria) => {
    const on = el.dataset[key] === val;
    el.classList.toggle(cls, on); if (aria) el.setAttribute(aria, String(on));
  },
};
/** Run Pure-Alien UI ops [kind, target, ...] on an element id, or on every match of a "." / "#" selector. */
export function applyUi(doc, ops, onAct = null) {
  for (const [kind, to, x, ...a] of ops) {
    const els = /^[.#]/.test(to) ? doc.querySelectorAll(to) : [doc.getElementById(to)];
    const v = Array.isArray(x) ? x.map((n) => buildTree(doc, n, onAct)) : x;
    for (const el of els) if (el) UI_OPS[kind](el, v, ...a);
  }
}
