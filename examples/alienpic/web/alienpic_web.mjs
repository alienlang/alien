// examples/alienpic/web/alienpic_web.mjs -- AlienPic Web & GitHub Pages PWA entrypoint.
// Zero inline JS/CSS, zero innerHTML, Profile B <meta> CSP compatible, registers the
// "alienpic.world_card" DOM native view and wires AM_EFF_TIMER / AM_EFF_HAPTIC.
import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";

const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";

function mkEl(doc, tag, cls, text) {
  const el = doc.createElement(tag);
  if (cls) el.className = cls;
  if (text !== undefined) el.textContent = text;
  return el;
}

/** Native DOM view factory for AM_VIEW_NATIVE kind = "alienpic.world_card". */
export function createWorldCardFactory(doc = document) {
  return {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-wc");
      const top = mkEl(doc, "div", "ap-wc-top");
      const titles = mkEl(doc, "div", "ap-wc-titles");
      const hTitle = mkEl(doc, "div", "ap-wc-title");
      const hSub = mkEl(doc, "div", "ap-wc-sub");
      titles.append(hTitle, hSub);
      const saveBtn = mkEl(doc, "button", "ap-wc-btn", "Save");
      saveBtn.type = "button";
      top.append(titles, saveBtn);
      const pills = mkEl(doc, "div", "ap-wc-pills");
      const mkPill = (lbl) => {
        const p = mkEl(doc, "div", "ap-wc-pill");
        const k = mkEl(doc, "span", "ap-wc-k", lbl);
        const v = mkEl(doc, "span", "ap-wc-v");
        p.append(k, v);
        pills.append(p);
        return v;
      };
      const vGrav = mkPill("Gravity");
      const vAtmo = mkPill("Atmo");
      const vLikes = mkPill("Likes");
      root.append(top, pills);
      let postId = 0, saved = false;
      saveBtn.addEventListener("click", (ev) => {
        ctx.emitEvent(1, postId, 0, JSON.stringify({ bookmarked: saved ? "0" : "1" }), ev);
      }, { signal: ctx.signal });
      return {
        el: root,
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          if (!m) return;
          postId = (parseInt(m.get("post_id") || "0", 10) | 0);
          saved = m.get("bookmarked") === "1";
          hTitle.textContent = m.get("world") || "Alien World";
          hSub.textContent = (m.get("author") || "@explorer") + " \u00b7 Web Native Bridge";
          vGrav.textContent = m.get("gravity") || "--";
          vAtmo.textContent = m.get("atmosphere") || "--";
          vLikes.textContent = m.get("likes") || "0";
          saveBtn.textContent = saved ? "Saved" : "Save";
          saveBtn.className = saved ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
        },
        setFrame(w, h) {
          root.style.width = w + "px";
          root.style.height = h + "px";
        },
        destroy() {
          root.replaceChildren();
        },
      };
    },
  };
}

const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const ALIENPIC_POLICY_MASK = 1 | 4 | 32; // AM_CAP_TIMER | AM_CAP_HAPTIC | AM_CAP_NATIVE

/** Construct and configure AlienPic's AlienWebHost (shared by browser boot and tests). */
export function createAlienPicHost({ wasm, mount, win = window, doc = document, navigator: nav = win.navigator,
  history = win.history, assetBase = "./assets/", measurer, raf, timers, now } = {}) {
  const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc });
  reg.registerView("alienpic.world_card", createWorldCardFactory(doc));
  const pendingTimers = new Set();
  const clearT = timers?.clearTimeout || clearTimeout;
  const host = new AlienWebHost({
    wasm, mount, win, doc, navigator: nav, history, measurer, raf, timers, now,
    profile: 2, policy: ALIENPIC_POLICY_MASK, tier: 2, registry: reg,
    assetUrl: (id) => (SAFE_ASSET_RE.test(id) ? assetBase + id + ".jpg" : ""),
    effects: {
      1(payload, ctx) {
        const ms = Math.max(0, Math.min(60000, parseInt(payload, 10) || 0));
        const t = (timers?.setTimeout || setTimeout)(() => {
          pendingTimers.delete(t);
          if (host.state === "READY") host.enqueue({ kind: 8, arg1: ctx.id, arg3: ctx.codeEpoch });
        }, ms);
        pendingTimers.add(t);
      },
      3() { try { nav?.vibrate?.(12); } catch { /* ignore */ } },
    },
  });
  const origDestroy = host.destroy.bind(host);
  host.destroy = () => {
    for (const t of pendingTimers) clearT(t);
    pendingTimers.clear();
    origDestroy();
  };
  return host;
}

async function fetchBytes(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${url}`);
  return r.arrayBuffer();
}

export async function bootAlienPic() {
  const doc = document, win = window;
  const wasmUrl = meta("alienpic-wasm"), ambcUrl = meta("alienpic-ambc"), assets = meta("alienpic-assets");
  if (!wasmUrl || !ambcUrl) return null;
  const [mod, bc] = await Promise.all([
    fetchBytes(wasmUrl).then((b) => WebAssembly.instantiate(b, {})),
    fetchBytes(ambcUrl),
  ]);
  const host = createAlienPicHost({ wasm: mod.instance, mount: doc.getElementById("app"), assetBase: assets });
  win.addEventListener("resize", () => host.viewport());
  win.addEventListener("popstate", (e) => host.modal?.pop(e));
  win.addEventListener("pageshow", (e) => e.persisted && host.modal?.resume());
  host.start(new Uint8Array(bc));
  if (doc.getElementById("aw-dev-cfg")) {
    if (/[?&]dev=1(&|$)/.test(location.search)) (await import("./am_web_dev_client.mjs")).connectDevClient({ host, win });
  } else if (navigator.serviceWorker) {
    const reg = await navigator.serviceWorker.register("./sw.js", { scope: "./" }), sw = navigator.serviceWorker;
    sw.ready.then((r) => r.active?.postMessage({ type: "ALIEN_PIN_GEN", gen: meta("alien-gen") }));
    const banner = () => {
      if (!reg.waiting || doc.getElementById("aw-update")) return;
      const b = mkEl(doc, "button", "ap-update", "Update available \u2014 Reload");
      b.id = "aw-update";
      b.onclick = () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); };
      doc.body.appendChild(b);
    };
    banner();
    reg.onupdatefound = () => reg.installing?.addEventListener("statechange", banner);
  }
  return host;
}

if (typeof document !== "undefined" && meta("alienpic-wasm")) {
  bootAlienPic().catch((e) => console.error("alienpic boot", e));
}
