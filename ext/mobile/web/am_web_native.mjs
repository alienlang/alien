// Native registry, flat JSON scanner, https_url validator and standard services (§2.2.E, §5.3).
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
  if (typeof u !== "string" || utf8Len(u) > 2048 || /[\x00-\x20\x7f\\]/.test(u)) return false;
  if (!u.startsWith("https://")) return false;
  const rest = u.slice(8), cut = rest.search(/[/?#]/);
  const host = cut < 0 ? rest : rest.slice(0, cut), tail = cut < 0 ? "" : rest.slice(cut);
  if (/[@:[\]]/.test(host) || host.length > 253) return false;
  const labels = host.split(".");
  if (labels.length < 2 || !labels.every((l) => LABEL_RE.test(l))) return false;
  if (!/^[a-z]/.test(labels[labels.length - 1])) return false;
  return PATH_RE.test(tail);
}

const SCHEMAS = {
  "native.share": { title: [0, 120], text: [0, 1024], url: "url" },
  "native.clipboard": { text: [1, 7800] },
  "native.open_url": { url: "url" },
};
export function validateServiceBody(service, body) {
  const own = Object.hasOwn, sc = own(SCHEMAS, service) && SCHEMAS[service], m = sc && scanFlatJson(body);
  if (!m || m.size > 3) return null;
  const o = {};
  for (const [k, v] of m) {
    const rule = own(sc, k) && sc[k];
    if (!rule) return null;
    if (rule === "url" ? !isHttpsUrl(v) : utf8Len(v) < rule[0] || utf8Len(v) > rule[1]) return null;
    o[k] = v;
  }
  if (service === "native.share" && o.text === undefined && o.url === undefined) return null;
  for (const k in sc) if (sc[k] === "url" && service !== "native.share" && o[k] === undefined) return null;
  if (service === "native.clipboard" && o.text === undefined) return null;
  return o;
}
export class AlienWebNativeRegistry {
  #views = new Map();
  #effects = new Map();
  registerView(kind, factory) {
    if (!isKindId(kind) || typeof factory?.create !== "function") throw new TypeError("registerView");
    this.#views.set(kind, factory);
  }
  registerEffect(serviceId, handler, { activationSensitive = false } = {}) {
    if (!isKindId(serviceId) || typeof handler !== "function") throw new TypeError("registerEffect");
    this.#effects.set(serviceId, Object.freeze({ handler, activationSensitive: activationSensitive === true }));
  }
  view(kind) { return this.#views.get(kind) || null; }
  effect(id) { return this.#effects.get(id) || null; }
}

const norm = (r) => (typeof r === "number" ? { status: r, detail: "" } : { status: r?.status | 0, detail: String(r?.detail ?? "") });
export async function dispatchNative(registry, payload, permit, nav = globalThis.navigator) {
  const f = parseNativePayload(payload);
  if (f.status) return { status: f.status, detail: "" };
  const svc = registry.effect(f.service);
  if (!svc) return { status: ERR_POLICY, detail: "" };
  if (svc.activationSensitive && !(permit?.tryConsume() === true && nav?.userActivation?.isActive !== false)) {
    return { status: ERR_UNAVAIL, detail: "" };
  }
  try { return norm(await svc.handler(f.body, { service: f.service })); } catch { return { status: ERR_FAIL, detail: "" }; }
}

const mapErr = (e, table) => table[e?.name] ?? ERR_FAIL;
export function installStandardServices(reg, { navigator: nav = globalThis.navigator, document: doc = globalThis.document } = {}) {
  reg.registerEffect("native.share", async (body) => {
    const o = validateServiceBody("native.share", body);
    if (!o) return ERR_FAIL;
    if (typeof nav?.share !== "function") return ERR_UNAVAIL;
    try { await nav.share(o); return 0; } catch (e) {
      return mapErr(e, { AbortError: ERR_CANCEL, NotAllowedError: ERR_UNAVAIL, InvalidStateError: ERR_FAIL });
    }
  }, { activationSensitive: true });
  reg.registerEffect("native.clipboard", async (body) => {
    const o = validateServiceBody("native.clipboard", body);
    if (!o) return ERR_FAIL;
    if (typeof nav?.clipboard?.writeText !== "function") return ERR_UNAVAIL;
    try { await nav.clipboard.writeText(o.text); return 0; } catch (e) {
      return mapErr(e, { NotAllowedError: ERR_POLICY });
    }
  }, { activationSensitive: true });
  reg.registerEffect("native.open_url", (body) => {
    const o = validateServiceBody("native.open_url", body);
    if (!o) return ERR_FAIL;
    const a = doc.createElement("a");
    a.href = o.url;
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    a.click();
    return 0;
  }, { activationSensitive: true });
  return reg;
}
