import { isKindId, parseNativePayload, utf8Len } from "./am_web_codec.mjs";
const ERR_FAIL = -26, ERR_POLICY = -25, ERR_UNAVAIL = -31, ERR_CANCEL = -30;
const STR = String.raw`"(?:[^"\\\x00-\x1f]|\\["\\/bfnrt]|\\u[0-9a-fA-F]{4})*"`;
const W = "[ \t\n\r]*", PAIR = STR + W + ":" + W + STR, LONE = /[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/;
const FLAT = new RegExp(`^${W}\\{${W}(?:${PAIR}(?:${W},${W}${PAIR})*)?${W}\\}${W}$`), TOK = new RegExp(`${W}(${STR})${W}:${W}(${STR})${W}[,}]`, "y");
export function scanFlatJson(s) {
 if (!FLAT.test(s)) return null;
 const m = new Map();
 TOK.lastIndex = s.indexOf("{") + 1;
 for (let t; (t = TOK.exec(s));) {
  const [k, v] = [JSON.parse(t[1]), JSON.parse(t[2])];
  if (m.has(k) || LONE.test(k) || LONE.test(v)) return null;
  m.set(k, v);
 }
 return JSON.parse(s) && m;
}
const PATH_RE = /^(?:[A-Za-z0-9\-._~!$&'()*+,;=/:@?#]|%[0-9A-Fa-f]{2})*$/;
const LABEL_RE = /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;
export function isHttpsUrl(u) {
 if (typeof u !== "string" || utf8Len(u) > 2048 || /[\x00-\x20\x7f\\]/.test(u) || !u.startsWith("https://")) return false;
 const r = u.slice(8), i = r.search(/[/?#]/), h = i < 0 ? r : r.slice(0, i), t = i < 0 ? "" : r.slice(i);
 if (/[@:[\]]/.test(h) || h.length > 253) return false;
 const ls = h.split(".");
 return ls.length > 1 && ls.every((l) => LABEL_RE.test(l)) && /^[a-z]/.test(ls.at(-1)) && PATH_RE.test(t);
}
const SC = { "native.share": { title: [0, 120], text: [0, 1024], url: "url" }, "native.clipboard": { text: [1, 7800] }, "native.open_url": { url: "url" } };
export function validateServiceBody(svc, body) {
 const own = Object.hasOwn, sc = own(SC, svc) && SC[svc], m = sc && scanFlatJson(body);
 if (!m || m.size > 3) return null;
 const o = {};
 for (const [k, v] of m) {
  const r = own(sc, k) && sc[k];
  if (!r || (r === "url" ? !isHttpsUrl(v) : utf8Len(v) < r[0] || utf8Len(v) > r[1])) return null;
  o[k] = v;
 }
 if ((svc === "native.share" && o.text === undefined && o.url === undefined) || (svc === "native.open_url" && o.url === undefined) || (svc === "native.clipboard" && o.text === undefined)) return null;
 return o;
}
export class AlienWebNativeRegistry {
 #v = new Map(); #e = new Map();
 registerView(k, f) { if (!isKindId(k) || typeof f?.create !== "function") throw new TypeError("registerView"); this.#v.set(k, f); }
 registerEffect(id, handler, { activationSensitive = false } = {}) {
  if (!isKindId(id) || typeof handler !== "function") throw new TypeError("registerEffect");
  this.#e.set(id, Object.freeze({ handler, activationSensitive: activationSensitive === true }));
 }
 view(k) { return this.#v.get(k) || null; }
 effect(id) { return this.#e.get(id) || null; }
}
const norm = (r) => (typeof r === "number" ? { status: r, detail: "" } : { status: r?.status | 0, detail: String(r?.detail ?? "") });
export async function dispatchNative(reg, payload, permit, nav = globalThis.navigator) {
 const f = parseNativePayload(payload);
 if (f.status) return { status: f.status, detail: "" };
 const s = reg.effect(f.service);
 if (!s) return { status: ERR_POLICY, detail: "" };
 if (s.activationSensitive && !(permit?.tryConsume() === true && nav?.userActivation?.isActive !== false)) return { status: ERR_UNAVAIL, detail: "" };
 try { return norm(await s.handler(f.body, { service: f.service })); } catch { return { status: ERR_FAIL, detail: "" }; }
}
const mapErr = (e, table) => table[e?.name] ?? ERR_FAIL;
export function installStandardServices(reg, { navigator: nav = globalThis.navigator, document: doc = globalThis.document } = {}) {
 const a = (id, fn) => reg.registerEffect(id, (b) => { const o = validateServiceBody(id, b); return o ? fn(o) : ERR_FAIL; }, { activationSensitive: true });
 a("native.share", async (o) => {
  if (typeof nav?.share !== "function") return ERR_UNAVAIL;
  try { await nav.share(o); return 0; } catch (e) { return mapErr(e, { AbortError: ERR_CANCEL, NotAllowedError: ERR_UNAVAIL, InvalidStateError: ERR_FAIL }); }
 });
 a("native.clipboard", async (o) => {
  if (typeof nav?.clipboard?.writeText !== "function") return ERR_UNAVAIL;
  try { await nav.clipboard.writeText(o.text); return 0; } catch (e) { return mapErr(e, { NotAllowedError: ERR_POLICY }); }
 });
 a("native.open_url", (o) => { Object.assign(doc.createElement("a"), { href: o.url, target: "_blank", rel: "noopener noreferrer" }).click(); return 0; });
 return reg;
}
