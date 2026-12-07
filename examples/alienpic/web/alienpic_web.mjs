import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
const M = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const E = (d, t, c, x) => { const e = d.createElement(t); if (c) e.className = c; if (x !== undefined) e.textContent = x; return e; };
export function createOfflineStore(st, k = "alienpic:offline:v1") {
 let s = { v: 1, c: 0, r: 0, q: [] };
 try { const p = JSON.parse(st?.getItem?.(k) || ""); if (p?.v === 1 && Array.isArray(p.q) && p.c >= 0) s = { v: 1, c: p.c | 0, r: p.r ? 1 : 0, q: p.q.filter((x) => x?.id) }; } catch {}
 const sv = () => { try { st?.setItem?.(k, JSON.stringify(s)); } catch {} };
 return {
  state: () => ({ cursor: s.c, resync: !!s.r, outbox: s.q.slice() }),
  enqueue: (id, ev) => (!id || s.q.some((x) => x.id === id) ? false : (s.q.push({ id, ev }), sv(), true)),
  ack(id, sq) { s.q = s.q.filter((x) => x.id !== id); sq === s.c + 1 && !s.r ? (s.c = sq) : sq > s.c + 1 && (s.r = 1); sv(); return !s.r; },
  replay(fn) { for (const x of s.q.slice()) fn(x) && this.ack(x.id, s.c + 1); return s.q.length; },
 };
}
export function createWorldCardFactory(d = document) {
 return { create(_k, c) {
  const [r, tp, tt, pl, hT, hS] = "wc wc-top  wc-pills wc-title wc-sub".split(" ").map((x) => E(d, "div", x ? "ap-" + x : ""));
  const sb = E(d, "button", "ap-wc-btn", "Save");
  sb.type = "button"; tt.append(hT, hS); tp.append(tt, sb);
  const vs = "Gravity Atmo Likes".split(" ").map((l) => { const p = E(d, "div", "ap-wc-pill"), v = E(d, "span", "ap-wc-v"); p.append(E(d, "span", "ap-wc-k", l), v); pl.append(p); return v; });
  r.append(tp, pl);
  let pid = 0, sv = 0;
  sb.addEventListener("click", (e) => c.emitEvent(1, pid, 0, `{"bookmarked":"${sv ? 0 : 1}"}`, e), { signal: c.signal });
  return {
   el: r,
   updateConfig(g) {
    const m = scanFlatJson(g); if (!m) return;
    pid = +m.get("post_id") | 0; sv = m.get("bookmarked") === "1";
    hT.textContent = m.get("world") || "Alien World"; hS.textContent = (m.get("author") || "@explorer") + " \u00b7 Web Native Bridge";
    "gravity atmosphere likes".split(" ").forEach((k, i) => { vs[i].textContent = m.get(k) || (i > 1 ? "0" : "--"); });
    sb.textContent = sv ? "Saved" : "Save"; sb.className = sv ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
   },
   setFrame(w, h) { r.style.width = w + "px"; r.style.height = h + "px"; },
   destroy() { r.replaceChildren(); },
  };
 } };
}
const SAFE = /^[\w-]{1,64}$/;
export function createAlienPicHost({ wasm, mount, win = window, doc = document, navigator: nav = win.navigator, history = win.history, assetBase = "./assets/", measurer, raf, timers, now } = {}) {
 if (mount) mount.amHook = (n, r) => {
  if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
  if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
  let el = r.el;
  if (el.tagName === "IMG") { const sp = E(doc, "span"); sp.style.position = "absolute"; sp.dataset.amId = n.id; el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp); el.remove?.(); el = r.el = r.box = sp; }
  el.dataset.amIcon = n.s[102].slice(5); return el;
 };
 const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc });
 reg.registerView("alienpic.world_card", createWorldCardFactory(doc));
 const pt = new Set(), clr = timers?.clearTimeout || clearTimeout;
 const host = new AlienWebHost({
  wasm, mount, win, doc, navigator: nav, history, measurer, raf, timers, now, profile: 2, policy: 37, tier: 2, registry: reg,
  assetUrl: (id) => (SAFE.test(id) ? assetBase + id + ".jpg" : ""),
  effects: {
   1(p, c) { const t = (timers?.setTimeout || setTimeout)(() => { pt.delete(t); host.state === "READY" && host.enqueue({ kind: 8, arg1: c.id, arg3: c.codeEpoch }); }, Math.max(0, Math.min(60000, +p | 0))); pt.add(t); },
   3() { try { nav?.vibrate?.(12); } catch {} },
  },
 });
 const od = host.destroy.bind(host); host.destroy = () => { pt.forEach((t) => clr(t)); pt.clear(); od(); };
 return host;
}
const FB = (u) => fetch(u).then((r) => { if (!r.ok) throw new Error(r.status); return r.arrayBuffer(); });
export function installDeviceShell({ doc: d = document, win: w = window, mount: m, onSwitch } = {}) {
 if (!m || !d.body || d.getElementById("ap-stage")) return null;
 const [st, bar, dev, sb, scr, hm] = "s bar dev sb scr hm".split(" ").map((c) => E(d, "div", "ap-" + c));
 st.id = "ap-stage"; sb.append(E(d, "span", "", "9:41"), E(d, "span", "ap-cut"), E(d, "span", "", "5G")); hm.appendChild(E(d, "span", "ap-ind"));
 (m.parentNode || d.body).appendChild(st); scr.appendChild(m); dev.append(sb, scr, hm); st.append(bar, dev);
 const bs = [], setMode = (x) => {
  const k = x === "android" || x === "full" ? x : "ios";
  st.className = "ap-s ap-" + k.slice(0, 2); st.dataset.amPlatform = k; m.dataset.amPlatform = k === "full" ? "ios" : k;
  bs.forEach((b) => { const on = b.dataset.os === k; b.className = on ? "ap-sw ap-sw-on" : "ap-sw"; b.setAttribute("aria-pressed", String(on)); });
  onSwitch?.(k);
 };
 for (const [k, l] of [["ios", "iOS 26"], ["android", "Android 15"], ["full", "Full"]]) {
  const b = E(d, "button", "ap-sw", l); b.type = "button"; b.dataset.os = k; b.addEventListener("click", () => setMode(k)); bar.appendChild(b); bs.push(b);
 }
 setMode(/[?&]os=(ios|android|full)(?:&|$)/.exec(w.location?.search || "")?.[1] || ((w.innerWidth || 900) < 520 ? "full" : "ios"));
 return { stage: st, dev, setMode };
}
export async function instantiateAlienPicAot(cb, ab) {
 let ae, app = {};
 for (const k of "init update view render_row meta".split(" ")) app[k] = (...a) => ae[k](...a);
 const { exports: ex } = (await WebAssembly.instantiate(cb, { app })).instance, g = (m, v) => new WebAssembly.Global({ value: "i32", mutable: m }, v);
 ae = (await WebAssembly.instantiate(ab, { env: { ...ex, rodata_base: g(0, ex.am_wasm_rodata_base()), aot_sp: g(1, ex.am_wasm_argstack_base()) } })).instance.exports;
 return { ...ex, am_wasm_buf_cap: (k) => (k ? ex.am_wasm_buf_cap(k) : 1), am_wasm_load_bytecode: () => ex.am_wasm_register_aot() };
}
export async function bootAlienPic() {
 const d = document, w = window, cw = M("alienpic-core-wasm"), aw = M("alienpic-app-wasm");
 if (!cw || !aw) return null;
 const [b0, b1] = await Promise.all([FB(cw), FB(aw)]), wasm = await instantiateAlienPicAot(b0, b1);
 const m = d.getElementById("app"), ac = new AbortController(), o = { signal: ac.signal }, on = (t, f, x = w) => x?.addEventListener(t, f, o);
 let h = null; const vp = () => h?.viewport(), off = createOfflineStore(w.localStorage);
 installDeviceShell({ doc: d, win: w, mount: m, onSwitch: vp });
 h = createAlienPicHost({ wasm, mount: m, assetBase: M("alienpic-assets") }); h.offline = off;
 on("resize", vp); on("resize", vp, w.visualViewport); on("scroll", vp, w.visualViewport);
 on("popstate", (e) => h.modal?.pop(e)); on("pageshow", (e) => e.persisted && h.modal?.resume()); on("online", () => off.replay(() => true));
 const ro = w.ResizeObserver && m ? new w.ResizeObserver(vp) : null; ro?.observe(m);
 const od = h.destroy.bind(h); h.destroy = () => { ro?.disconnect(); ac.abort(); od(); };
 h.start(new Uint8Array(0));
 if (d.getElementById("aw-dev-cfg")) /[?&]dev=1(&|$)/.test(location.search) && (await import("./am_web_dev_client.mjs")).connectDevClient({ host: h, win: w });
 else if (navigator.serviceWorker) {
  const sw = navigator.serviceWorker, reg = await sw.register("./sw.js", { scope: "./" });
  sw.ready.then((r) => r.active?.postMessage({ type: "ALIEN_PIN_GEN", gen: M("alien-gen") }));
  const bn = () => { if (!reg.waiting || d.getElementById("aw-update")) return; const b = E(d, "button", "ap-update", "Update"); b.id = "aw-update"; b.onclick = () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); }; d.body.appendChild(b); };
  bn(); reg.onupdatefound = () => reg.installing?.addEventListener("statechange", bn);
 }
 return h;
}
typeof document !== "undefined" && M("alienpic-core-wasm") && bootAlienPic().catch(console.error);
