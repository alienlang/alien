import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
const M = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const E = (d, t, c, x) => { const e = d.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; if (t === "button") e.type = t; return e; };
export function createOfflineStore(st, k = "alienpic:offline:v1") {
let s = { v: 1, c: 0, r: 0, q: [] };
const ok = (n) => Number.isSafeInteger(n) && n >= 0;
try { const p = JSON.parse(st?.getItem?.(k) || ""); if (p?.v === 1 && Array.isArray(p.q)) s = { v: 1, c: ok(p.c) ? p.c : 0, r: ok(p.c) && !p.r ? 0 : 1, q: p.q.filter((x) => x?.id) }; } catch {}
const sv = () => { try { st?.setItem?.(k, JSON.stringify(s)); } catch {} };
return {
state: () => ({ cursor: s.c, resync: !!s.r, outbox: s.q.slice() }),
enqueue: (id, ev) => !id || s.q.some((x) => x.id === id) ? false : (s.q.push({ id, ev }), sv(), true),
ack(id, sq) { if (s.r || !ok(sq)) return false; if (sq > s.c + 1) { s.r = 1; sv(); return false; } s.q = s.q.filter((x) => x.id !== id); if (sq === s.c + 1) s.c = sq; sv(); return true; },
resynced(c) { if (!ok(c) || c < s.c) return false; s.c = c; s.r = 0; sv(); return true; },
replay(fn) { for (const x of s.q.slice()) if (!s.r && fn(x)) this.ack(x.id, s.c + 1); return s.q.length; },
};
}
export function createWorldCardFactory(d = document) {
return { create(_k, c) {
const [r, tp, tt, pl, hT, hS] = "wc wc-top  wc-pills wc-title wc-sub".split(" ").map((x) => E(d, "div", x && "ap-" + x));
const sb = E(d, "button", "ap-wc-btn", "Save");
tt.append(hT, hS); tp.append(tt, sb);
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
sb.textContent = sv ? "Saved" : "Save"; sb.className = "ap-wc-btn" + (sv ? " ap-wc-saved" : "");
},
setFrame(w, h) { r.style.width = w + "px"; r.style.height = h + "px"; },
destroy() { r.replaceChildren(); },
};
} };
}
export function createAlienPicHost(o = {}) {
const { mount, win = window, doc = document, navigator: nav = win.navigator, history = win.history, assetBase = "./assets/", timers } = o;
mount.amHook = (n, r) => {
if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
let el = r.el; if (el.tagName === "IMG") {
const sp = E(doc, "span"); sp.style.position = "absolute"; sp.dataset.amId = n.id; el.parentNode?.insertBefore(sp, el); el.remove(); el = r.el = r.box = sp; }
el.dataset.amIcon = n.s[102].slice(5); return el;
};
const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc }); reg.registerView("alienpic.world_card", createWorldCardFactory(doc));
const pt = new Set(), tm = timers || win;
const host = new AlienWebHost({
...o, win, doc, navigator: nav, history, profile: 2, policy: 37, tier: 2, registry: reg,
assetUrl: (id) => /^[\w-]{1,64}$/.test(id) ? assetBase + id + ".jpg" : "",
effects: {
1(p, c) {
const t = tm.setTimeout(() => { pt.delete(t); host.state === "READY" && host.enqueue({ kind: 8, arg1: c.id, arg3: c.codeEpoch }); }, Math.min(6e4, +p | 0)); pt.add(t); },
3() { try { nav?.vibrate?.(12); } catch {} },
},
});
const od = host.destroy.bind(host); host.destroy = () => { pt.forEach((t) => tm.clearTimeout(t)); pt.clear(); od(); };
return host;
}
export function installDeviceShell({ doc: d = document, win: w = window, mount: m, onSwitch } = {}) {
if (!m || d.getElementById("ap-stage")) return null;
const [st, bar, dev, sb, scr, hm] = "s bar dev sb scr hm".split(" ").map((c) => E(d, "div", "ap-" + c));
st.id = "ap-stage"; sb.append(E(d, "span", "", "9:41"), E(d, "span", "ap-cut"), E(d, "span", "", "5G")); hm.append(E(d, "span", "ap-ind"));
dev.append(sb, scr, hm); st.append(bar, dev);
let os = new URLSearchParams(w.location?.search).get("os"); // the choice of the user, else the size decides
const setMode = (x) => {
const y = (os = x || os) || ((w.innerWidth || 900) < 520 ? "full" : "ios"), k = y === "android" || y === "full" ? y : "ios";
st.className = "ap-s ap-" + k.slice(0, 2); st.dataset.amPlatform = k; m.dataset.amPlatform = k === "full" ? "ios" : k;
for (const b of bar.children) { const on = b.dataset.os === k; b.className = "ap-sw" + (on ? " ap-sw-on" : ""); b.setAttribute("aria-pressed", "" + on); }
onSwitch?.(k);
};
for (const [k, l] of [["ios", "iOS 26"], ["android", "Android 15"], ["full", "Full"]]) {
const b = E(d, "button", "ap-sw", l); b.dataset.os = k; b.addEventListener("click", () => setMode(k)); bar.append(b);
}
setMode();
(m.parentNode || d.body).append(st); scr.append(m); // last: so the first mode starts no transition
return { stage: st, bar, setMode };
}
export async function instantiateAlienPicAot(cb, ab) {
let ae, app = {};
for (const k of "init update view render_row meta".split(" ")) app[k] = (...a) => ae[k](...a);
const { exports: ex } = (await WebAssembly.instantiate(cb, { app })).instance, g = (m, v) => new WebAssembly.Global({ value: "i32", mutable: m }, v);
ae = (await WebAssembly.instantiate(ab, { env: { ...ex, rodata_base: g(0, ex.am_wasm_rodata_base()), aot_sp: g(1, ex.am_wasm_argstack_base()) } })).instance.exports;
return { ...ex, am_wasm_buf_cap: (k) => k ? ex.am_wasm_buf_cap(k) : 1, am_wasm_load_bytecode: () => ex.am_wasm_register_aot() };
}
export async function bootAlienPic() {
const d = document, w = window, m = d.getElementById("app"), ac = new AbortController(),
on = (t, f, x = w) => x.addEventListener(t, f, { signal: ac.signal }), off = createOfflineStore(w.localStorage),
bs = Promise.all([...d.querySelectorAll("[as=fetch]")].map((l) => fetch(l.href).then((r) => { if (!r.ok) throw r.status; return r.arrayBuffer(); })));
let h; const vp = () => h?.viewport(), sh = installDeviceShell({ mount: m, onSwitch: vp });
sh.bar.inert = true; on("resize", () => h ? vp() : sh.setMode());
const wasm = await instantiateAlienPicAot(...await bs);
h = createAlienPicHost({ wasm, mount: m, assetBase: M("alienpic-assets") }); h.offline = off;
for (const t of ["resize", "scroll"]) on(t, vp, w.visualViewport);
on("popstate", (e) => h.modal.pop(e)); on("pageshow", (e) => e.persisted && h.modal.resume()); on("online", () => off.replay(() => 1));
const sz = () => m.clientWidth + "x" + m.clientHeight; let z = sz(); // the observer reports it too
const ro = new ResizeObserver(() => { if (z !== (z = sz())) vp(); }); ro.observe(m);
const od = h.destroy.bind(h); h.destroy = () => { ro.disconnect(); ac.abort(); od(); };
h.start(new Uint8Array()); sh.bar.inert = false;
import("./db.mjs").then((x) => x.attachAlienPicDb({ host: h }), console.error);
if (d.getElementById("aw-dev-cfg")) /[?&]dev=1(&|$)/.test(location.search) && (await import("./am_web_dev_client.mjs")).connectDevClient({ host: h, win: w });
else if (navigator.serviceWorker) {
const sw = navigator.serviceWorker, r = await sw.register("./sw.js");
sw.ready.then((x) => x.active.postMessage({ type: "ALIEN_PIN_GEN", gen: M("alien-gen") }));
const bn = () => {
if (!r.waiting || d.getElementById("aw-update")) return; const b = E(d, "button", "ap-update", "Update"); b.id = "aw-update";
b.onclick = () => { sw.oncontrollerchange = () => location.reload(); r.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); }; d.body.append(b);
}; bn(); r.onupdatefound = () => on("statechange", bn, r.installing);
}
return h;
}
globalThis.document?.querySelector("[as=fetch]") && bootAlienPic().catch((e) => {
console.error(e); const p = document.getElementById("ap-w");
if (p) { p.setAttribute("role", "alert"); p.firstChild.textContent = "This app stopped."; }
});
