import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const mkEl = (d, t, c, tx) => { const e = d.createElement(t); if (c) e.className = c; if (tx !== undefined) e.textContent = tx; return e; };
export function createWorldCardFactory(doc = document) {
 return { create(_k, ctx) {
  const root = mkEl(doc, "div", "ap-wc"), top = mkEl(doc, "div", "ap-wc-top"), tt = mkEl(doc, "div"), pl = mkEl(doc, "div", "ap-wc-pills");
  const hT = mkEl(doc, "div", "ap-wc-title"), hS = mkEl(doc, "div", "ap-wc-sub"), sb = mkEl(doc, "button", "ap-wc-btn", "Save");
  sb.type = "button"; tt.append(hT, hS); top.append(tt, sb);
  const [vG, vA, vL] = ["Gravity", "Atmo", "Likes"].map((l) => { const p = mkEl(doc, "div", "ap-wc-pill"), v = mkEl(doc, "span", "ap-wc-v"); p.append(mkEl(doc, "span", "ap-wc-k", l), v); pl.append(p); return v; });
  root.append(top, pl);
  let pid = 0, sv = false;
  sb.addEventListener("click", (ev) => ctx.emitEvent(1, pid, 0, JSON.stringify({ bookmarked: sv ? "0" : "1" }), ev), { signal: ctx.signal });
  return {
   el: root,
   updateConfig(cfg) {
    const m = scanFlatJson(cfg); if (!m) return;
    pid = parseInt(m.get("post_id") || "0", 10) | 0; sv = m.get("bookmarked") === "1";
    hT.textContent = m.get("world") || "Alien World"; hS.textContent = (m.get("author") || "@explorer") + " \u00b7 Web Native Bridge";
    vG.textContent = m.get("gravity") || "--"; vA.textContent = m.get("atmosphere") || "--"; vL.textContent = m.get("likes") || "0";
    sb.textContent = sv ? "Saved" : "Save"; sb.className = sv ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
   },
   setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
   destroy() { root.replaceChildren(); },
  };
 } };
}
const SAFE = /^[A-Za-z0-9_-]{1,64}$/;
export function createAlienPicHost({ wasm, mount, win = window, doc = document, navigator: nav = win.navigator, history = win.history, assetBase = "./assets/", measurer, raf, timers, now } = {}) {
 if (mount) mount.amHook = (n, r) => {
  if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
  if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
  let el = r.el;
  if (el.tagName === "IMG") {
   const sp = mkEl(doc, "span"); sp.style.position = "absolute"; sp.dataset.amId = n.id;
   el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp);
   el.remove?.(); el = r.el = r.box = sp;
  }
  el.dataset.amIcon = n.s[102].slice(5); return el;
 };
 const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc });
 reg.registerView("alienpic.world_card", createWorldCardFactory(doc));
 const pt = new Set(), clr = timers?.clearTimeout || clearTimeout;
 const host = new AlienWebHost({
  wasm, mount, win, doc, navigator: nav, history, measurer, raf, timers, now, profile: 2, policy: 37, tier: 2, registry: reg,
  assetUrl: (id) => (SAFE.test(id) ? assetBase + id + ".jpg" : ""),
  effects: {
   1(p, c) { const t = (timers?.setTimeout || setTimeout)(() => { pt.delete(t); if (host.state === "READY") host.enqueue({ kind: 8, arg1: c.id, arg3: c.codeEpoch }); }, Math.max(0, Math.min(60000, parseInt(p, 10) || 0))); pt.add(t); },
   3() { try { nav?.vibrate?.(12); } catch {} },
  },
 });
 const od = host.destroy.bind(host); host.destroy = () => { for (const t of pt) clr(t); pt.clear(); od(); };
 return host;
}
const fetchBytes = (u) => fetch(u).then((r) => { if (!r.ok) throw new Error(r.status); return r.arrayBuffer(); });
export function installDeviceShell({ doc = document, win = window, mount, onSwitch } = {}) {
 if (!mount || !doc.body || doc.getElementById("ap-stage")) return null;
 const d = (c, tx) => mkEl(doc, "div", c, tx), sp = (c, tx) => mkEl(doc, "span", c, tx);
 const st = d("ap-s"), bar = d("ap-bar"), dev = d("ap-dev"), sb = d("ap-sb"), scr = d("ap-scr"), hm = d("ap-hm");
 st.id = "ap-stage"; sb.append(sp("", "9:41"), sp("ap-cut"), sp("", "5G")); hm.appendChild(sp("ap-ind"));
 (mount.parentNode || doc.body).appendChild(st); scr.appendChild(mount); dev.append(sb, scr, hm); st.append(bar, dev);
 const bs = [], setMode = (mode) => {
  const m = mode === "android" || mode === "full" ? mode : "ios";
  st.className = "ap-s ap-" + m.slice(0, 2); st.dataset.amPlatform = m; mount.dataset.amPlatform = m === "full" ? "ios" : m;
  for (const b of bs) { const on = b.dataset.os === m; b.className = on ? "ap-sw ap-sw-on" : "ap-sw"; b.setAttribute("aria-pressed", String(on)); }
  onSwitch?.(m);
 };
 for (const [k, l] of [["ios", "iOS 26"], ["android", "Android 15"], ["full", "Full"]]) {
  const b = mkEl(doc, "button", "ap-sw", l); b.type = "button"; b.dataset.os = k; b.addEventListener("click", () => setMode(k)); bar.appendChild(b); bs.push(b);
 }
 setMode(/[?&]os=(ios|android|full)(?:&|$)/.exec(win.location?.search || "")?.[1] || ((win.innerWidth || 900) < 520 ? "full" : "ios"));
 return { stage: st, dev, setMode };
}
export async function instantiateAlienPicAot(cb, ab) {
 let ae, app = {};
 for (const k of ["init", "update", "view", "render_row", "meta"]) app[k] = (...a) => ae[k](...a);
 const { exports: ex } = (await WebAssembly.instantiate(cb, { app })).instance, g = (m, v) => new WebAssembly.Global({ value: "i32", mutable: m }, v);
 ae = (await WebAssembly.instantiate(ab, { env: { ...ex, rodata_base: g(0, ex.am_wasm_rodata_base()), aot_sp: g(1, ex.am_wasm_argstack_base()) } })).instance.exports;
 return { ...ex, am_wasm_buf_cap: (k) => (k ? ex.am_wasm_buf_cap(k) : 1), am_wasm_load_bytecode: () => ex.am_wasm_register_aot() };
}
export async function bootAlienPic() {
 const doc = document, win = window, cw = meta("alienpic-core-wasm"), aw = meta("alienpic-app-wasm");
 if (!cw || !aw) return null;
 const [b0, b1] = await Promise.all([fetchBytes(cw), fetchBytes(aw)]), wasm = await instantiateAlienPicAot(b0, b1);
 const mount = doc.getElementById("app"), ac = new AbortController(), opt = { signal: ac.signal }, on = (t, f, x = win) => x?.addEventListener(t, f, opt);
 let host = null; const vp = () => host?.viewport();
 installDeviceShell({ doc, win, mount, onSwitch: vp });
 host = createAlienPicHost({ wasm, mount, assetBase: meta("alienpic-assets") });
 on("resize", vp); on("resize", vp, win.visualViewport); on("scroll", vp, win.visualViewport);
 on("popstate", (e) => host.modal?.pop(e)); on("pageshow", (e) => e.persisted && host.modal?.resume());
 const ro = win.ResizeObserver && mount ? new win.ResizeObserver(vp) : null; ro?.observe(mount);
 const od = host.destroy.bind(host); host.destroy = () => { ro?.disconnect(); ac.abort(); od(); };
 host.start(new Uint8Array(0));
 if (doc.getElementById("aw-dev-cfg")) {
  if (/[?&]dev=1(&|$)/.test(location.search)) (await import("./am_web_dev_client.mjs")).connectDevClient({ host, win });
 } else if (navigator.serviceWorker) {
  const sw = navigator.serviceWorker, reg = await sw.register("./sw.js", { scope: "./" });
  sw.ready.then((r) => r.active?.postMessage({ type: "ALIEN_PIN_GEN", gen: meta("alien-gen") }));
  const bn = () => {
   if (!reg.waiting || doc.getElementById("aw-update")) return;
   const b = mkEl(doc, "button", "ap-update", "Update available - Reload"); b.id = "aw-update";
   b.onclick = () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); };
   doc.body.appendChild(b);
  };
  bn(); reg.onupdatefound = () => reg.installing?.addEventListener("statechange", bn);
 }
 return host;
}
if (typeof document !== "undefined" && meta("alienpic-core-wasm")) bootAlienPic().catch((e) => console.error(e));
