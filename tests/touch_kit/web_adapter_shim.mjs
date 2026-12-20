// tests/touch_kit/web_adapter_shim.mjs -- Thin Node CSP-strict DOM/Window/RAF/Timer/History host shim for tests/touch_kit/test_web_adapter.aln.
import { installTouchKitWebAdapter, isSafeImageHttpsUrl, TK_ICONS, TK_CHROME_ROLES, TK_CAP_SLIDER, TK_CAP_PICKER } from "../../ext/touch_kit/web/touch_kit_web.mjs";
import { createMode2ScrollController, tkCollapseStepJs } from "../../ext/touch_kit/web/touch_kit_scroll.mjs";
import { AlienWebNativeRegistry, installStandardServices } from "../../ext/touch/web/am_web_native.mjs";
import { ModalHistory, Reconciler, AM_WEB_MAX_SENTINEL_PX } from "../../ext/touch/web/am_web_reconciler.mjs";
import { Coalescer, ActivationPermit } from "../../ext/touch/web/am_web_gestures.mjs";

const flushMt = async (n = 4) => { for (let i = 0; i < n; i++) await Promise.resolve(); };

function makeMockDom({ dpr = 1, quantizeScroll = null } = {}) {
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

function makeManualRaf() {
  let nid = 1; const q = new Map();
  return {
    raf: (fn) => { const id = nid++; q.set(id, fn); return id; }, cancelRaf: (id) => q.delete(id),
    flushFrame() { const b = [...q.entries()]; q.clear(); for (const [, fn] of b) fn(); return b.length; },
  };
}
function makeManualTimers() {
  let nid = 1; const m = new Map();
  return {
    setTimeout(fn, ms) { const id = nid++; m.set(id, { fn, ms }); return id; }, clearTimeout(id) { m.delete(id); },
    fireId(id) { const e = m.get(id); if (e) { m.delete(id); e.fn(); } }, ids: () => [...m.keys()], size: () => m.size,
  };
}
function makeMockHistory() {
  const stack = [{ amBase: false }]; let idx = 0;
  return {
    get state() { return stack[idx]; },
    pushState(s) { stack.splice(idx + 1); stack.push(s); idx = stack.length - 1; },
    replaceState(s) { stack[idx] = s; }, back() { if (idx > 0) idx--; },
    simulateBrowserBack(modal) { if (idx > 0) idx--; modal.pop({ state: stack[idx] }); },
  };
}
function makeMockHost({ doc, win, nav, history, rafCtrl } = {}) {
  const mount = doc.createElement("div"); mount._isMountRoot = true;
  const registry = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc });
  let codeEpoch = 1, viewEpoch = 1, readyFlag = true;
  const turns = [], completions = [], enqueued = [];
  const host = {
    doc, win, nav, mount, registry, hasTree: true, busy: false, queue: [], cancelQ: [], fifo: [], effects: {},
    turns, completions, enqueued, now: () => 1000, ready: () => readyFlag, setReady: (v) => { readyFlag = v; },
    epoch: () => viewEpoch, setViewEpoch: (v) => { viewEpoch = v; }, setCodeEpoch: (v) => { codeEpoch = v; },
    call: (n) => n === "committed_code_epoch" ? codeEpoch : 0,
    bound(id, k) { return this.rec.committed.nodes.get(id)?.b?.[k] | 0; }, guard: (fn) => fn(),
    modalChanged(p, n) { this.modal?.changed(p, n); }, emitContinuous(r) { if (this.ready()) this.coal.push(r); },
    enqueue(r) { this.queue.push(r); enqueued.push(r); },
    turn(recs) { turns.push(recs.map((r) => ({ ...r }))); this.onTurn?.(recs); return 0; },
    drain(c) {
      while (this.ready() && !this.busy && (this.cancelQ.length || (!c && this.queue.length))) {
        const b = this.cancelQ.length ? this.cancelQ.splice(0) : this.queue.splice(0, 1);
        this.guard(() => this.turn(b, null)); for (const r of b) r.done?.();
      }
    },
    complete(id, ep, st, d) { if (!this.ready() || ep !== codeEpoch) return; completions.push({ id, ep, st, d }); this.enqueue({ kind: 9, arg1: id, arg2: st, arg3: ep, str: String(d) }); },
    dispatch() {},
    native(id, nat, m, code, a1, a2, s) {
      if (nat.mount !== m || !this.ready()) return false; const h = this.bound(id, 18); if (!h) return false;
      this.enqueue({ kind: 18, target: id, handler: h, arg0: code, arg1: a1 >>> 0, arg2: a2 | 0, arg3: viewEpoch, str: String(s ?? ""), nat, snap: [nat.mount, nat.bind] }); return true;
    },
    navPop(done) { this.enqueue({ kind: 7, arg1: Math.max(0, this.rec.committed.stack.length - 1), arg3: viewEpoch, done }); },
  };
  host.coal = new Coalescer((recs) => host.turn(recs), rafCtrl?.raf);
  host.rec = new Reconciler({ doc, mount, measurer: { planFor: () => ({ lines: [] }), unpin() {} }, gestures: null, registry, win, cb: host });
  if (history) host.modal = new ModalHistory(history, "h1", () => host.rec.committed.stack.length, (d) => host.navPop(d));
  return host;
}

const out = { capSlider: TK_CAP_SLIDER, capPicker: TK_CAP_PICKER };

// Suite 1
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, bundleBaseUrl: "/b/" });
  const parent = doc.createElement("div"), img = doc.createElement("img"); parent.appendChild(img); host.mount.appendChild(parent);
  const r = { el: img, box: img }, iconKeys = Object.keys(TK_ICONS);
  let iconsOk = true;
  for (const nm of iconKeys) {
    const el = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:" + nm } }, r);
    if (el.namespaceURI !== "http://www.w3.org/2000/svg" || el.localName !== "svg" || el.dataset.tkIcon !== nm || el.dataset.tkIconFallback !== undefined || el.firstChild.localName !== "path" || !(el.firstChild.getAttribute("d").length > 4)) iconsOk = false;
  }
  const unk = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:no_such_glyph" } }, r);
  const unkOk = unk.localName === "svg" && unk.dataset.tkIconFallback === "1" && unk.getAttribute("role") === "img" && unk.getAttribute("aria-label") === "no_such_glyph" && unk.firstChild.localName === "rect";
  const backImg = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 106: "bundle://hero_01" } }, r);
  const backOk = backImg.localName === "img" && backImg.src === "/b/hero_01.png" && parent.children[0] === backImg;
  const reI = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:worlds.fill" } }, r);
  const roles = [...TK_CHROME_ROLES]; let rolesOk = true;
  for (const role of roles) {
    const ne = doc.createElement("div"); ne.setAttribute("role", role); host.rec.els.set(99, { el: ne, box: ne });
    host.rec.apply({ id: 99, kind: 1, p: { 1: role === "chrome:root" ? 0x101012ff : 0xffffffff }, s: { 104: role }, b: {}, f: [0, 0, 160, 160] }, null, true, []);
    if (ne.dataset.amChrome !== role.slice(7) || ne.getAttribute("role") !== null) rolesOk = false;
  }
  const surfDark = host.mount.dataset.amSurface;
  host.mount.amHook({ id: 99, kind: 1, p: { 1: 0xf2f2f7ff }, s: { 104: "chrome:root" } }, { el: doc.createElement("div") });
  out.s1 = { iconKeys, iconsOk, unkOk, backOk, reOk: reI.localName === "svg" && reI.firstChild.getAttribute("fill") === "currentColor", roles, rolesOk, surfDark, surfLight: host.mount.dataset.amSurface };
  ad.dispose();
}

// Suite 2
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} });
  const fetchCalls = [], pending = new Map(), revoked = []; let bc = 0;
  const mockURL = { createObjectURL: (b) => `blob:tk/${++bc}:${b.tag}`, revokeObjectURL: (u) => revoked.push(u) };
  const mockFetch = (url, init) => { fetchCalls.push({ url, init }); return new Promise((resolve, reject) => pending.set(url, { resolve, reject })); };
  const ad = installTouchKitWebAdapter(host, { doc, win, fetch: mockFetch, URL: mockURL, bundleBaseUrl: "/res/" });
  const img = doc.createElement("img"); host.mount.appendChild(img); const r = { el: img, box: img };
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png" } }, r);
  const f0 = fetchCalls.length, src0 = img.src === undefined ? null : img.src;
  ad.setAllowedImageHosts(["cdn.example.com"]);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png?tok=1" } }, r);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/../secret.png" } }, r);
  const f1 = fetchCalls.length;
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/redir.png" } }, r);
  const fRedir = fetchCalls.length, redirInit = fetchCalls[0].init, redirInitKeys = Object.keys(fetchCalls[0].init).sort();
  pending.get("https://cdn.example.com/redir.png").reject(new TypeError("redirect error")); await flushMt();
  const srcRedir = img.src === undefined ? null : img.src;
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png" } }, r);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/b.png" } }, r);
  pending.get("https://cdn.example.com/b.png").resolve({ ok: true, blob: async () => ({ tag: "B" }) }); await flushMt();
  const srcB1 = img.src;
  pending.get("https://cdn.example.com/a.png").resolve({ ok: true, blob: async () => ({ tag: "A" }) }); await flushMt();
  const srcB2 = img.src;
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/c.png" } }, r);
  const revHasB = revoked.includes("blob:tk/1:B");
  ad.setAllowedImageHosts([]);
  pending.get("https://cdn.example.com/c.png").resolve({ ok: true, blob: async () => ({ tag: "C" }) }); await flushMt();
  const srcC = img.src, bcC = bc;
  ad.setAllowedImageHosts(["cdn.example.com"]);
  const img2 = doc.createElement("img"); host.mount.appendChild(img2);
  host.mount.amHook({ id: 2, kind: 7, p: {}, s: { 106: "https://cdn.example.com/d.png" } }, { el: img2 });
  img2.remove(); const discConn = img2.isConnected;
  pending.get("https://cdn.example.com/d.png").resolve({ ok: true, blob: async () => ({ tag: "D" }) }); await flushMt();
  out.s2 = { f0, src0, f1, fRedir, redirInit, redirInitKeys, srcRedir, srcB1, srcB2, revHasB, srcC, bcC, discConn, srcD: img2.src === undefined ? null : img2.src };
  ad.dispose();
}

// Suite 3 & 3b
{
  const { doc, win } = makeMockDom(), vib = [], notif = []; let revQ = false;
  const host = makeMockHost({ doc, win, nav: { vibrate: (p) => vib.push(p), userActivation: { isActive: true } } });
  const ad = installTouchKitWebAdapter(host, { doc, win, nav: host.nav, onNotify: (n) => notif.push(n), beforeNativeExec: async (s) => { if (revQ && s === "touch_kit.secure_store") ad.setAllowedServices([]); } });
  const rDen = await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":"secret123"}', null);
  const sz0 = ad.vault.size();
  ad.setAllowedServices(["touch_kit.secure_store", "touch_kit.notify"]);
  const rSet = await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":"secret123"}', null);
  const rEx1 = await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok"}', null);
  const badJs = [
    (await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","\\u006fp":"exists","key":"tok"}', null)).status,
    (await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":{"a":1}}', null)).status,
    (await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok","extra":"x"}', null)).status,
  ];
  const rDel = await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"delete","key":"tok"}', null);
  const rEx0 = await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok"}', null);
  revQ = true;
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 7, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"after_rev","val":"nope"}' }] } });
  host.dispatch(null); await flushMt();
  const hasAfterRev = ad.vault.has("after_rev"), compLen = host.completions.length, compSt = host.completions[0]?.st ?? 0; revQ = false;
  ad.setAllowedServices(["touch_kit.notify", "touch_kit.secure_store"]);
  const rNotOk = (await ad.dispatchGatedNative('touch_kit.notify\n{"title":"Hi","body":"World","delay_s":"30"}', null)).status;
  const rNotBad = (await ad.dispatchGatedNative('touch_kit.notify\n{"title":"Hi","body":"World","delay_s":"99999"}', null)).status;
  await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k2","val":"v2"}', null);
  const szPreHide = ad.vault.size(); win.dispatchWindow("pagehide"); const szPostHide = ad.vault.size();
  host.effects[3]("heavy");
  const hNoV = makeMockHost({ doc, win, nav: {} }), ad2 = installTouchKitWebAdapter(hNoV, { doc, win, nav: {} });
  hNoV.effects[3]("light"); ad2.dispose(); ad.dispose();
  out.s3 = { denSt: rDen.status, sz0, setSt: rSet.status, setDet: rSet.detail, ex1: [rEx1.status, rEx1.detail], badJs, delSt: rDel.status, ex0: [rEx0.status, rEx0.detail], hasAfterRev, compLen, compSt, rNotOk, notif, rNotBad, szPreHide, szPostHide, vib };
}
{
  const { doc, win } = makeMockDom(), shared = [], copied = [], opened = [], oc = doc.createElement;
  doc.createElement = (t) => { const el = oc(t); if (t === "a") el.click = () => opened.push(el.href); return el; };
  const nav = { userActivation: { isActive: true }, share: async (o) => shared.push(o), clipboard: { writeText: async (t) => copied.push(t) } };
  const host = makeMockHost({ doc, win, nav }), ad = installTouchKitWebAdapter(host, { doc, win, nav });
  const cDen = (await ad.dispatchGatedNative('native.clipboard\n{"text":"hi"}', new ActivationPermit())).status;
  ad.setAllowedServices(["native.share", "native.clipboard", "native.open_url"]);
  const rcs = [
    (await ad.dispatchGatedNative('native.clipboard\n{"text":"hi"}', null)).status,
    (await ad.dispatchGatedNative('native.clipboard\n{"text":"hi"}', new ActivationPermit())).status,
    (await ad.dispatchGatedNative('native.share\n{"title":"T","text":"Body","url":"https://example.com/p"}', new ActivationPermit())).status,
    (await ad.dispatchGatedNative('native.open_url\n{"url":"https://example.com/docs"}', new ActivationPermit())).status,
    (await ad.dispatchGatedNative('native.open_url\n{"url":"javascript:alert(1)"}', new ActivationPermit())).status,
    (await ad.dispatchGatedNative('native.clipboard\n{"action":"write","text":"hi"}', new ActivationPermit())).status,
  ];
  const capsEvs = [], ac = new AbortController();
  const ci = host.registry.view("touch_kit.caps").create("touch_kit.caps", { signal: ac.signal, emitEvent: (c, a1, a2, s) => capsEvs.push([c, a1, a2, s]) });
  ci.updateConfig("{}"); const syncLen = capsEvs.length; await flushMt(); ci.destroy(); ad.dispose();
  out.s3b = { cDen, rcs, copied, sharedLen: shared.length, opened, syncLen, capsEvs };
}

// Suite 4 & 5
{
  const { doc, win } = makeMockDom(), timers = makeManualTimers(), host = makeMockHost({ doc, win, nav: {} }); let rel;
  const ad = installTouchKitWebAdapter(host, { doc, win, timers, allowedServices: ["touch_kit.secure_store"], beforeNativeExec: () => new Promise((r) => { rel = r; }) });
  host.effects[1]("100", { id: 1, codeEpoch: 1 });
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 1, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"old","val":"v"}' }] } });
  host.dispatch(null); const tids = timers.ids();
  const i1 = ad.getInstanceId(); ad.invalidateInstance(); const i2 = ad.getInstanceId();
  host.setCodeEpoch(1); host.queue.length = 0; host.completions.length = 0;
  rel(); timers.fireId(tids[0]); await flushMt();
  out.s4 = { tidLen: tids.length, iDiff: i2 - i1, compLen: host.completions.length, qLen: host.queue.length, hasOld: ad.vault.has("old") };
  ad.dispose();
}
{
  const { doc, win } = makeMockDom(), timers = makeManualTimers(), host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, timers });
  host.effects[1]("100", { id: 1, codeEpoch: 1 }); host.effects[1]("100", { id: 2, codeEpoch: 1 }); host.effects[1]("100", { id: 3, codeEpoch: 1 });
  const tSz1 = timers.size(); timers.fireId(timers.ids()[0]);
  const fifo = host.queue.map((e) => [e.kind, e.arg1, e.arg3]), tSz0 = timers.size(); host.queue.length = 0;
  host.rec.committed.nodes.set(50, { id: 50, kind: 12, s: { 108: "touch_kit.caps" }, b: { 18: 900 }, p: {} });
  host.rec.els.set(50, { el: doc.createElement("div"), nat: { mount: 1, bind: 2, inst: {} } }); host.drain();
  let appEp = 1, activeT = 1, recRuns = 0; const ord = [];
  host.onTurn = (recs) => { for (const r of recs) { ord.push(r.kind); if (r.kind === 18 && r.target === 50 && r.arg1 > appEp) { appEp = r.arg1; recRuns++; activeT = 1; } else if (r.kind === 2 && appEp === 1) activeT++; } };
  host.enqueue({ kind: 19, arg0: 1, arg3: 1 }); host.drain(); const fgRuns = recRuns; ord.length = 0;
  host.enqueue({ kind: 2, target: 77, handler: 7, arg3: 1 }); host.setCodeEpoch(2); host.drain();
  out.s5 = { tSz1, fifo, tSz0, fgRuns, ord, recRuns, activeT }; ad.dispose();
}

// Suite 6 & 7
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, failViewKinds: new Set(["touch_kit.picker"]) });
  const slEm = [], sl = host.registry.view("touch_kit.slider").create("touch_kit.slider", { signal: new AbortController().signal, emitEvent: (...a) => slEm.push(a) });
  sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 25 })); const v0 = sl.el.value;
  sl.el.dispatchEvent({ type: "pointerdown" }); sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 80 })); const vDrag = sl.el.value;
  sl.el.dispatchEvent({ type: "pointerup" }); sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 80 })); const vUp = sl.el.value;
  sl.updateConfig(JSON.stringify({ bind_id: 42, min: 0, max: 100, val: 80 }));
  sl.el.tkEmitForTest(55, 41, 1, null); const staleLen = slEm.length;
  sl.el.tkEmitForTest(55, 42, 2, null); const accLen = slEm.length, accVal = slEm[0]?.[1] ?? -1;
  const pkDel = []; let pubB = 0;
  const pk = host.registry.view("touch_kit.picker").create("touch_kit.picker", { signal: new AbortController().signal, emitEvent: (c, a1, a2, s) => { if (pubB) pkDel.push([pubB, c, a1, a2, s]); } });
  const fbAttr = pk.el.dataset.tkFallback || "", mask1 = ad.getNativeMask();
  pk.updateConfig(JSON.stringify({ bind_id: 41 })); const syncPk = pkDel.length; pubB = 41; await flushMt();
  const del1 = [...pkDel]; pkDel.length = 0;
  pk.updateConfig(JSON.stringify({ bind_id: 41 })); pk.updateConfig(JSON.stringify({ bind_id: 42 })); pubB = 42; await flushMt();
  out.s6 = { v0, vDrag, vUp, staleLen, accLen, accVal, fbAttr, mask1, syncPk, del1, del2: pkDel }; pk.destroy(); ad.dispose();
}
{
  const { doc, win } = makeMockDom(), hist = makeMockHistory(), host = makeMockHost({ doc, win, nav: {}, history: hist });
  const ad = installTouchKitWebAdapter(host, { doc, win, history: hist });
  const layerA = doc.createElement("div"); layerA.dataset.amScreenId = "10";
  const btn = doc.createElement("button"); layerA.appendChild(btn); host.mount.appendChild(layerA);
  host.rec.layers = [layerA]; host.rec.committed.stack = [{ screen: 10, root: 1, pres: 2, title: "A" }]; host.modal.changed(0, 1);
  const pops = [];
  host.onTurn = (recs) => {
    for (const r of recs) {
      if (r.kind === 2 && r.replaceWith) { host.rec.committed.stack = [{ screen: r.replaceWith, root: 2, pres: 3, title: "B" }]; layerA.dataset.amScreenId = String(r.replaceWith); }
      else if (r.kind === 7) { pops.push([r.arg1, host.rec.committed.stack.at(-1)?.screen ?? -1]); host.rec.committed.stack = host.rec.committed.stack.slice(0, r.arg1); host.modal.changed(1, host.rec.committed.stack.length); }
    }
  };
  host.enqueue({ kind: 2, replaceWith: 11 }); btn.dispatchEvent({ type: "keydown", key: "Escape" }); const a = [pops.length, host.rec.committed.stack[0].screen];
  host.enqueue({ kind: 2, replaceWith: 12 }); layerA.dispatchEvent({ type: "click" }); const b = [pops.length, host.rec.committed.stack[0].screen];
  host.enqueue({ kind: 2, replaceWith: 13 }); hist.simulateBrowserBack(host.modal); const c = [pops.length, host.rec.committed.stack[0].screen, Boolean(hist.state.amModal)];
  hist.simulateBrowserBack(host.modal);
  out.s7 = { a, b, c, pops, finLen: host.rec.committed.stack.length }; ad.dispose();
}

// Suite 8 & 9
{
  const MIN_MOB = -(1n << 58n), MAX_LAZY = 1n << 40n;
  const rM = tkCollapseStepJs({ expandedHQ4: 1600n, collapsedHQ4: 640n, headerOffsetQ4: 320n, feedScrollQ4: 1000n, maxFeedScrollQ4: MAX_LAZY, geomGen: 1, jumpGen: 1 }, MIN_MOB);
  const rD = tkCollapseStepJs({ expandedHQ4: 960, collapsedHQ4: 0, headerOffsetQ4: 0, feedScrollQ4: 0, maxFeedScrollQ4: 16000, geomGen: 1, jumpGen: 1 }, 1200);
  out.s8 = {
    bigOk: rM.consumer === 2 && rM.headerDeltaQ4 === 0n && rM.feedDeltaQ4 === -1000n && (rM.headerDeltaQ4 + rM.feedDeltaQ4 + rM.deferredRemainderQ4 + rM.discardedQ4 === MIN_MOB),
    num: [rD.consumer, rD.headerDeltaQ4, rD.feedDeltaQ4, rD.deferredRemainderQ4, rD.discardedQ4],
  };
}
{
  const { doc, win } = makeMockDom(), raf = makeManualRaf(), el = doc.createElement("div"), hEl = doc.createElement("div");
  const ctrl = createMode2ScrollController({ el, headerEl: hEl, win, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000, contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: true });
  ctrl.ingest(80); raf.flushFrame();
  const d1 = [ctrl.getState().headerOffsetQ4, hEl.style.getPropertyValue("--tk-header-offset"), el.scrollTop, ctrl.getState().pendingDeltaQ4];
  raf.flushFrame(); const d2 = el.scrollTop; ctrl.setCommittedScroll(320);
  ctrl.onCommittedJump(32, false, { isolatedNoOp: true, afterTop: 2 }); el.scrollTop = 2; ctrl.ingest(-2); raf.flushFrame();
  const u1 = [el.scrollTop, ctrl.getState().headerOffsetQ4]; ctrl.ingest(-1); raf.flushFrame(); const u2 = ctrl.getState().headerOffsetQ4;
  ctrl.onCommittedJump(32, false, { isolatedNoOp: true, afterTop: 2 }); ctrl.setGeometry({ expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000 });
  ctrl.ingest(16); raf.flushFrame(); el.scrollTop = 2; ctrl.onCommittedJump(32, false, { isolatedNoOp: true, afterTop: 2 });
  ctrl.ingest(-3); raf.flushFrame(); const c1 = [el.scrollTop, ctrl.getState().pendingDeltaQ4];
  el.dispatchEvent({ type: "scroll" }); const c2 = ctrl.getState().pendingDeltaQ4; raf.flushFrame(); const c3 = ctrl.getState().headerOffsetQ4;
  ctrl.onCommittedJump(0, true, { isolatedNoOp: true, afterTop: 0 }); el.scrollTop = 0; ctrl.ingest(70); raf.flushFrame();
  const j1 = ctrl.getState().pendingDeltaQ4; ctrl.onCommittedJump(8000, false, { isolatedNoOp: true, afterTop: 500 });
  el.scrollTop = 500; ctrl.ingest(5); raf.flushFrame(); const j2 = el.scrollTop; ctrl.dispose();
  out.s9 = { d1, d2, u1, u2, c1, c2, c3, j1, j2 };
}

// Suite 10 & 11
{
  const { doc, win } = makeMockDom({ dpr: 1 }), raf = makeManualRaf(), host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf });
  const el = doc.createElement("div"), hEl = doc.createElement("div");
  const ctrl = createMode2ScrollController({ el, headerEl: hEl, host, win, listNodeId: 10, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000, contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: true });
  el.scrollTop = 100; ctrl.setCommittedScroll(1600); el.scrollTop = 101; host.coal.q.push({ kind: 6, target: 10, arg0: 1616 });
  el.dispatchEvent({ type: "scroll" }); el.dispatchEvent({ type: "scrollend" }); raf.flushFrame(); const a1 = el.scrollTop;
  host.coal.q.length = 0; ctrl.setCommittedScroll(1616); raf.flushFrame(); const a2 = [el.scrollTop, ctrl.getState().needsVerify];
  el.scrollTop = 101; ctrl.setCommittedScroll(1616); el.dispatchEvent({ type: "scrollend" }); ctrl.ingest(10);
  ctrl.onCommittedJump(1616, false, { isolatedNoOp: false, afterTop: 101 }); ctrl.setGeometry({ expandedHQ4: 0, collapsedHQ4: 0, maxFeedScrollQ4: 16000 });
  el.scrollTop = 101; ctrl.setCommittedScroll(1616); el.dispatchEvent({ type: "scrollend" }); ctrl.ingest(10); raf.flushFrame();
  const b1 = el.scrollTop; el.dispatchEvent({ type: "scroll" }); ctrl.setCommittedScroll(1776); el.dispatchEvent({ type: "scrollend" }); raf.flushFrame();
  const b2 = [el.scrollTop, ctrl.getState().needsVerify];
  el.scrollTop = 130; el.dispatchEvent({ type: "scroll" }); el.dispatchEvent({ type: "scrollend" }); raf.flushFrame();
  const c = [el.scrollTop, ctrl.getState().needsVerify];
  const el2 = doc.createElement("div");
  const ctrl2 = createMode2ScrollController({ el: el2, headerEl: hEl, host, win, listNodeId: 11, expandedHQ4: 0, collapsedHQ4: 0, maxFeedScrollQ4: 16000, contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
  el2.scrollTop = 100; ctrl2.setCommittedScroll(1600); el2.scrollTop = 100.5; const wb = el2.scrollTopWrites;
  el2.dispatchEvent({ type: "scroll" }); raf.flushFrame(); const d = [el2.scrollTopWrites === wb, ctrl2.getState().needsVerify];
  el2.scrollTop = 101; el2.dispatchEvent({ type: "scroll" }); raf.flushFrame(); const e = [el2.scrollTop, ctrl2.getState().needsVerify];
  el2.scrollTop = 1000; ctrl2.onCommittedJump(990 * 16, false, { isolatedNoOp: false, afterTop: 1000 }); el2.scrollTop = 1000;
  ctrl2.ingest(50); raf.flushFrame(); raf.flushFrame(); const f = [el2.scrollTop, ctrl2.getState().needsVerify];
  ctrl.dispose(); ctrl2.dispose();
  out.s10 = { a1, a2, b1, b2, c, d, e, f };
}
{
  const raf = makeManualRaf();
  const { doc: dA, win: wA } = makeMockDom({ dpr: 1 }), eA = dA.createElement("div");
  const cA = createMode2ScrollController({ el: eA, win: wA, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
  eA.scrollTop = 100; cA.setCommittedScroll(1600); eA.scrollTop = 101; eA.dispatchEvent({ type: "scroll" }); eA.scrollTop = 101.5;
  const w0 = eA.scrollTopWrites; raf.flushFrame(); const sA = [eA.scrollTop, eA.scrollTopWrites === w0, cA.getState().needsVerify]; cA.dispose();

  const { doc: dB, win: wB } = makeMockDom({ dpr: 1 }), eB = dB.createElement("div");
  const cB = createMode2ScrollController({ el: eB, win: wB, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
  eB.scrollTop = 100; cB.setCommittedScroll(1600); eB.scrollTop = 101; eB.dispatchEvent({ type: "scroll" }); eB.scrollTop = 102; eB.scrollTop = 101;
  raf.flushFrame(); const sB = [eB.scrollTop, cB.getState().needsVerify]; cB.dispose();

  const { doc: dC, win: wC } = makeMockDom({ dpr: 1.5, quantizeScroll: (v) => Math.round(v * 1.5) / 1.5 }), eC = dC.createElement("div");
  const cC = createMode2ScrollController({ el: eC, win: wC, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
  cC.setCommittedScroll(Math.round(100.0625 * 16)); eC.scrollTop = 120; eC.dispatchEvent({ type: "scroll" });
  const wbC = eC.scrollTopWrites; raf.flushFrame(); const w1C = eC.scrollTopWrites - wbC, nv1C = cC.getState().needsVerify;
  eC.dispatchEvent({ type: "scroll" }); raf.flushFrame(); const sC = [w1C, nv1C, eC.scrollTopWrites - wbC]; cC.dispose();

  const { doc: dD, win: wD } = makeMockDom({ dpr: 1, quantizeScroll: (v) => Math.fround(v) }), hD = makeMockHost({ doc: dD, win: wD, nav: {} });
  const adD = installTouchKitWebAdapter(hD, { doc: dD, win: wD });
  const lEl = dD.createElement("div"); lEl.scrollTop = 2097152;
  const iEl = dD.createElement("input"); iEl.onFocusHook = () => { lEl.scrollTop = 100; };
  hD.rec.els.set(1, { el: lEl, box: lEl, list: { gen: 1, seq: 0, jump: 0, exp: null, touch: 0, act: 0 } });
  hD.rec.els.set(2, { el: iEl, box: iEl });
  hD.rec.committed.nodes.set(1, { id: 1, kind: 8, parent: 0, children: [], p: {}, s: {}, b: {}, f: [0, 0, 3200, 6400] });
  hD.rec.committed.nodes.set(2, { id: 2, kind: 6, parent: 0, children: [], p: { 32: 0 }, s: {}, b: {}, f: [0, 0, 3200, 640] });
  const cD = adD.registerMode2(lEl, createMode2ScrollController({ el: lEl, host: hD, win: wD, listNodeId: 1, expandedHQ4: 0, maxFeedScrollQ4: 2097153 * 16, contentHeightPx: 3000000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false }));
  const mkSh = (p32) => ({ root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 8, parent: 0, children: [], p: {}, s: {}, b: {}, f: [0, 0, 3200, 6400] }], [2, { id: 2, kind: 6, parent: 0, children: [], p: { 32: p32 }, s: {}, b: {}, f: [0, 0, 3200, 640] }]]) });
  hD.rec.publish({ patch: { reset: false }, sh: mkSh(0), td: new Set(), cr: new Set(), st: new Set(), sc: [{ op: 14, id: 1, target: 2097152.0625 * 16, jump: 1 }] });
  const sD = [lEl.scrollTop, cD.getState().needsVerify];
  lEl.scrollTop = 100;
  hD.rec.publish({ patch: { reset: false }, sh: mkSh(1), td: new Set([2]), cr: new Set(), st: new Set(), sc: [{ op: 14, id: 1, target: 104 * 16, jump: 2 }] });
  const sE = [iEl.focused, lEl.scrollTop, cD.getState().needsVerify]; adD.dispose();

  const { doc: dF, win: wF } = makeMockDom(), eF = dF.createElement("div"), hF = dF.createElement("div");
  const cF = createMode2ScrollController({ el: eF, headerEl: hF, win: wF, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 100000000, contentHeightPx: AM_WEB_MAX_SENTINEL_PX + 100, raf: raf.raf, cancelRaf: raf.cancelRaf });
  const evW = { type: "wheel", deltaY: 40 }; eF.dispatchEvent(evW); eF.scrollTop = 30; eF.dispatchEvent({ type: "scroll" });
  const sF = [cF.getState().scaled, evW.defaultPrevented, cF.getState().headerOffsetQ4, hF.style.getPropertyValue("--tk-header-offset")]; cF.dispose();
  out.s11 = { sA, sB, sC, sD, sE, sF };
}

// Suites 12, 13, 14
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }); let bc = 0, fc = 0;
  const ad = installTouchKitWebAdapter(host, { doc, win, fetch: async () => { fc++; return { ok: true, blob: async () => ({ tag: "CACHED" }) }; }, URL: { createObjectURL: (b) => `blob:cache/${++bc}:${b.tag}`, revokeObjectURL: () => {} }, allowedImageHosts: ["cdn.example.com"] });
  const img1 = doc.createElement("img"); host.mount.appendChild(img1);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/cached.png" } }, { el: img1 }); await flushMt();
  const fc1 = fc, src1 = img1.src;
  host.rec.publish({ patch: { reset: true }, sh: { root: 2, stack: [], nodes: new Map([[2, { id: 2, kind: 7, parent: 0, children: [], p: {}, s: { 106: "https://cdn.example.com/cached.png" }, b: {}, f: [0, 0, 1600, 1600] }]]) }, td: new Set([2]), cr: new Set([2]), st: new Set([0]), sc: [] });
  await flushMt(); const img2 = host.rec.els.get(2).el;
  out.s12 = { fc1, src1, conn2: img2.isConnected, fc2: fc, src2: img2.src }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), svg = doc.createElementNS("http://www.w3.org/2000/svg", "svg");
  let threwType = false; try { svg.className = "tk-icon"; } catch (e) { threwType = e instanceof TypeError; }
  const host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win });
  const img = doc.createElement("img"); host.mount.appendChild(img); const re = { el: img, box: img }; host.rec.els.set(77, re);
  host.rec.apply({ id: 77, kind: 7, p: {}, s: { 102: "icon:unknown_glyph" }, b: {}, f: [0, 0, 320, 320] }, null, true, []);
  out.s13 = { threwType, tag: re.el.localName, cls: re.el.getAttribute("class"), fb: re.el.dataset.tkIconFallback, role: re.el.getAttribute("role"), aria: re.el.getAttribute("aria-label") }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), fcs = [], host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, fetch: (u) => { fcs.push(u); return Promise.reject(new Error("404")); }, bundleBaseUrl: "/assets/", allowedImageHosts: ["cdn.example.com"] });
  const img = doc.createElement("img"); host.mount.appendChild(img); const el = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:sparkles", 106: "bundle://card_0" } }, { el: img, box: img });
  for (const b of ["https://cdn.example.com/%2e%2e/secret.png", "https://cdn.example.com/%2E%2E/secret.png", "https://cdn.example.com/%2e/a.png", "https://cdn.example.com/./a.png", "https://cdn.example.com/."]) host.mount.amHook({ id: 11, kind: 7, p: {}, s: { 106: b } }, { el: doc.createElement("img") });
  const fcBad = fcs.length;
  const img2 = doc.createElement("img"); host.mount.appendChild(img2); const r2 = { el: img2, box: img2 };
  host.mount.amHook({ id: 12, kind: 7, p: {}, s: { 102: "icon:sparkles", 106: "https://cdn.example.com/missing.png" } }, r2);
  await flushMt();
  out.s14 = { tag1: el.localName, src1: el.src, fcBad, fcTot: fcs.length, tag2: r2.el.localName, icon2: r2.el.dataset.tkIcon }; ad.dispose();
}

// Suites 15, 16, 17
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win, allowedServices: ["touch_kit.secure_store"] });
  const emSt = (await ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k1","val":""}', null)).status, vSz = ad.vault.size();
  const em = [], pk = host.registry.view("touch_kit.picker").create("touch_kit.picker", { signal: new AbortController().signal, emitEvent: (...a) => em.push(a) });
  pk.updateConfig(JSON.stringify({ bind_id: 41, seq: 1, selected: 1, options: ["Alpha", "Beta", "Gamma"] }));
  const initPk = [pk.el.children.length, pk.el.children[0].textContent, pk.el.children[1].value, pk.el.selectedIndex, pk.el.value];
  pk.el.selectedIndex = 2; pk.el.dispatchEvent({ type: "change" }); const chgEv = em[0] ? [em.length, em[0][0], em[0][1], em[0][3]] : [];
  em.length = 0; pk.updateConfig(JSON.stringify({ bind_id: 42, seq: 2, selected: 0 })); await flushMt();
  out.s15 = { emSt, vSz, initPk, chgEv, badEv: em[0] ? [em.length, em[0][0], em[0][1]] : [], maskHasPk: (ad.getNativeMask() & TK_CAP_PICKER) === TK_CAP_PICKER };
  pk.destroy(); ad.dispose();
}
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }); let rel1, rel2, calls = 0;
  const ad = installTouchKitWebAdapter(host, { doc, win, allowedServices: ["touch_kit.secure_store"], beforeNativeExec: () => new Promise((r) => { if (++calls === 1) rel1 = r; else rel2 = r; }) });
  host.queue.push({ kind: 1, arg0: 16 }, { kind: 8, arg1: 99, arg3: 1 }, { kind: 9, arg1: 100, arg2: 0, arg3: 1, str: "old" });
  ad.invalidateInstance(); const qKinds = host.queue.map((x) => x.kind);
  const bare = doc.createElement("div"); bare.dataset.amScrim = "1"; host.mount.appendChild(bare); host.rec.layers = [bare];
  host.rec.committed.stack = [{ screen: 55, root: 1, pres: 2, title: "Bare" }];
  const pt = []; host.onTurn = (recs) => { for (const r of recs) if (r.kind === 7) pt.push(r); };
  bare.dispatchEvent({ type: "click" }); bare.dispatchEvent({ type: "keydown", key: "Escape" });
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 1, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"k1","val":"secret"}' }] } });
  host.dispatch(null); const dp = ad.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k2","val":"secret2"}', null);
  ad.dispose(); const disp = ad.isDisposed(); rel1(); rel2(); const dr = await dp; await flushMt();
  out.s16 = { qKinds, ptLen: pt.length, disp, vSz: ad.vault.size(), compLen: host.completions.length, drSt: dr.status };
}
{
  const { doc, win } = makeMockDom(), timers = makeManualTimers(), host = makeMockHost({ doc, win, nav: {} }); let fNow = 1000; host.now = () => fNow;
  const ad = installTouchKitWebAdapter(host, { doc, win, timers, now: () => fNow });
  const exp = []; let maxH = 0;
  for (let i = 1; i <= 256; i++) { const ms = (64 - Math.floor((i - 1) / 4)) * 10; host.effects[1](String(ms), { id: i, codeEpoch: 1 }); maxH = Math.max(maxH, timers.size()); exp.push({ id: i, due: fNow + ms, seq: i }); }
  exp.sort((a, b) => a.due !== b.due ? a.due - b.due : a.seq - b.seq);
  const szPre = timers.size(); let wakes = 0, alwaysOne = true;
  while (timers.size() > 0) { if (timers.size() !== 1) alwaysOne = false; timers.fireId(timers.ids()[0]); wakes++; }
  const ordOk = host.queue.length === 256 && host.queue.every((e, i) => e.arg1 === exp[i].id), szPost = timers.size();
  host.effects[1]("500", { id: 300, codeEpoch: 1 }); host.effects[1]("100", { id: 301, codeEpoch: 1 }); const szInv1 = timers.size();
  ad.invalidateInstance(); const szInv0 = timers.size();
  host.effects[1]("250", { id: 302, codeEpoch: 1 }); const szDis1 = timers.size(); ad.dispose(); const szDis0 = timers.size();
  out.s17 = { maxH, szPre, alwaysOne, wakes, ordOk, szPost, szInv1, szInv0, szDis1, szDis0 };
}

// Suites 18, 19, 20, 21
{
  const { doc, win } = makeMockDom({ dpr: 1 }), raf = makeManualRaf(); win.requestAnimationFrame = raf.raf; win.cancelAnimationFrame = raf.cancelRaf;
  const host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf }), ad = installTouchKitWebAdapter(host, { doc, win, scrollFactory: createMode2ScrollController });
  const sh = { root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }], [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 960] }], [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 960, 6240, 11840], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]]) };
  host.rec.publish({ patch: { reset: true }, sh, td: new Set([1, 2, 3]), cr: new Set([1, 2, 3]), st: new Set([0, 1]), sc: [] });
  const lr = host.rec.els.get(3), ctrl = ad.getMode2(lr.el);
  host.onTurn = (recs) => { for (const r of recs) if (r.kind === 6 && r.target === 3) host.rec.listWindow({ list: 1, scrollGen: 1, jump: 0, restore: r.arg0, contentH: 32000, origin: 0 }, lr, false); };
  lr.el.scrollTop = 101; lr.el.dispatchEvent({ type: "scroll" }); raf.flushFrame(); raf.flushFrame();
  out.s18 = { hasCtrl: Boolean(ctrl), top: lr.el.scrollTop, nv: ctrl.getState().needsVerify, cf: ctrl.getState().committedFeedQ4 }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), pending = new Map(); let bid = 0;
  const host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, fetch: (u) => new Promise((res, rej) => pending.set(u, { resolve: res, reject: rej })), URL: { createObjectURL: (b) => `blob:${b.tag}:${++bid}`, revokeObjectURL: () => {} }, allowedImageHosts: ["cdn.example.com"] });
  const mk = () => { const e = doc.createElement("img"); host.mount.appendChild(e); return { el: e, box: e, orig: e }; };
  const r1 = mk(), r2 = mk(), r3 = mk(), r4 = mk();
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/miss.png", 107: "icon:camera" } }, r1);
  pending.get("https://cdn.example.com/miss.png").resolve({ ok: false }); await flushMt();
  host.mount.amHook({ id: 2, kind: 7, p: {}, s: { 106: "https://cdn.example.com/miss2.png" } }, r2);
  pending.get("https://cdn.example.com/miss2.png").reject(new Error("net")); await flushMt();
  host.mount.amHook({ id: 3, kind: 7, p: {}, s: { 106: "https://cdn.example.com/slow.png" } }, r3);
  host.mount.amHook({ id: 3, kind: 7, p: {}, s: {} }, r3);
  pending.get("https://cdn.example.com/slow.png").resolve({ ok: true, blob: async () => ({ tag: "stale" }) }); await flushMt();
  host.mount.amHook({ id: 4, kind: 7, p: {}, s: { 106: "https://cdn.example.com/slow2.png", 107: "icon:pin" } }, r4);
  host.mount.amHook({ id: 4, kind: 7, p: {}, s: { 106: "https://evil.example.org/x.png", 107: "icon:pin" } }, r4);
  const dPre = [r4.el.localName, r4.el.dataset.tkIcon];
  pending.get("https://cdn.example.com/slow2.png").resolve({ ok: true, blob: async () => ({ tag: "stale2" }) }); await flushMt();
  out.s19 = { a: [r1.el.localName, r1.el.dataset.tkIcon], b: [r2.el.localName, r2.el.dataset.tkIcon], c: [r3.orig.src === undefined ? null : r3.orig.src, bid], dPre, dPost: [r4.orig.src === undefined ? null : r4.orig.src, r4.el.localName, r4.el.dataset.tkIcon] }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win });
  const pf = host.registry.view("touch_kit.picker"), eA = [], eB = [], sig = new AbortController().signal;
  const pA = pf.create("touch_kit.picker", { signal: sig, emitEvent: (...a) => eA.push(a) }), pB = pf.create("touch_kit.picker", { signal: sig, emitEvent: (...a) => eB.push(a) });
  pA.updateConfig(JSON.stringify({ bind_id: 10, selected: 1, options: ["Same", "Same", "Other"] }));
  const vals = pA.el.children.map((o) => o.value), sel1 = [pA.el.selectedIndex, pA.el.value];
  pA.el.dispatchEvent({ type: "change" }); const chALen = eA.length, chA = eA[0]?.slice(0, 4) || [];
  eA.length = 0; pA.updateConfig(JSON.stringify({ bind_id: 11, selected: 0, options: [] })); await flushMt();
  const badA = [pA.el.dataset.tkFallback || "", eA[0]?.slice(0, 4) || [], ad.getNativeMask()];
  pB.updateConfig(JSON.stringify({ bind_id: 20, selected: 2, options: ["Same", "Same", "Other"] }));
  const selB = pB.el.selectedIndex; pB.el.dispatchEvent({ type: "change" }); const chBLen = eB.length, chB = eB[0]?.slice(0, 4) || [];
  pA.updateConfig(JSON.stringify({ bind_id: 12, selected: 0, options: ["Recovered"] }));
  out.s20 = { vals, sel1, chALen, chA, badA, selB, chBLen, chB, recOk: pA.el.dataset.tkFallback === undefined && pA.el.selectedIndex === 0 };
  pA.destroy(); pB.destroy(); ad.dispose();
}
{
  const { doc, win } = makeMockDom({ dpr: 1 }), raf = makeManualRaf(); win.requestAnimationFrame = raf.raf; win.cancelAnimationFrame = raf.cancelRaf;
  const host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf }), ad = installTouchKitWebAdapter(host, { doc, win });
  const sh1 = { root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 1, parent: 0, children: [3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }], [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 0, 6240, 12800], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]]) };
  host.rec.publish({ patch: { reset: true }, sh: sh1, td: new Set([1, 3]), cr: new Set([1, 3]), st: new Set([0, 1]), sc: [] });
  const lEl = host.rec.els.get(3).el; let dispC = 0;
  const rc = createMode2ScrollController({ el: lEl, headerEl: host.mount, host, win, listNodeId: 3, listId: 1, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000, contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf });
  const od = rc.dispose.bind(rc); rc.dispose = () => { dispC++; od(); }; ad.registerMode2(lEl, rc);
  const sh2 = { root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }], [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 1152] }], [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 1152, 6240, 11648], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]]) };
  host.rec.publish({ patch: { reset: false }, sh: sh2, td: new Set([2]), cr: new Set([2]), st: new Set([1]), sc: [] });
  const navEl = host.rec.els.get(2).el; rc.ingest(15); raf.flushFrame();
  const navOff = navEl.style.getPropertyValue("--tk-header-offset"), mntOff = host.mount.style.getPropertyValue("--tk-header-offset");
  const sh3 = { root: 1, stack: [], nodes: new Map([...sh2.nodes, [4, { id: 4, kind: 4, parent: 1, children: [], p: {}, s: { 100: "tick" }, b: {}, f: [0, 0, 640, 320] }]]) };
  let iters = 0; for (const mp of [host.rec.committed.nodes, sh3.nodes]) { const oi = mp[Symbol.iterator].bind(mp); mp[Symbol.iterator] = function () { iters++; return oi(); }; }
  host.rec.publish({ patch: { reset: false }, sh: sh3, td: new Set([4]), cr: new Set([4]), st: new Set([1]), sc: [] });
  const shG = { root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 1, parent: 0, children: [2], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }], [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 1152] }]]) };
  host.rec.publish({ patch: { reset: true }, sh: shG, td: new Set([1, 2]), cr: new Set([1, 2]), st: new Set([0, 1]), sc: [] });
  out.s21 = { navOff, mntOff, iters, dispC, afterDropNull: ad.getMode2(lEl) === null }; ad.dispose();
}

// Suites 22, 23, 24, 25
{
  const allowed = new Set(["cdn.example.com", "xn--a.example", "xn--bcher-kva.example", "sub.xn--bcher-kva.example"]);
  const badUris = [
    "https://cdn.example.com/a%00b.png", "https://cdn.example.com/a%1fb.png", "https://cdn.example.com/a%1Fb.png",
    "https://cdn.example.com/a%7fb.png", "https://cdn.example.com/a%7Fb.png", "https://cdn.example.com/a%80b.png",
    "https://cdn.example.com/a%c3%a9.png", "https://cdn.example.com/%2f.png", "https://cdn.example.com/%2F.png",
    "https://cdn.example.com/a%2eb.png", "https://cdn.example.com/a%2Eb.png", "https://cdn.example.com/%5cfoo.png",
    "https://cdn.example.com/%5Cfoo.png", "https://cdn.example.com/a..b.png", "https://cdn.example.com/../x.png",
    "https://xn--a.example/a%20b.png", "https://xn--bcher-kva.example/a%20b.png", "https://sub.xn--bcher-kva.example/a%20b.png",
  ];
  const badRes = badUris.map((u) => isSafeImageHttpsUrl(u, allowed) || isSafeImageHttpsUrl(u, null, null));
  const { doc, win } = makeMockDom(); let fc = 0;
  const host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win, fetch: () => { fc++; return Promise.resolve({ ok: true }); }, allowedImageHosts: ["cdn.example.com", "xn--a.example", "xn--bcher-kva.example"] });
  let svgAll = true;
  for (const b of ["https://cdn.example.com/a%00b.png", "https://cdn.example.com/a%1fb.png", "https://cdn.example.com/a%7fb.png", "https://cdn.example.com/%2f.png", "https://cdn.example.com/a%2eb.png", "https://cdn.example.com/%5c.png", "https://xn--a.example/a%20b.png", "https://xn--bcher-kva.example/a%20b.png"]) {
    const r = { el: doc.createElement("img") }; host.mount.amHook({ id: 5, kind: 7, p: {}, s: { 106: b, 107: "icon:sparkles" } }, r);
    if (r.el.localName !== "svg") svgAll = false;
  }
  out.s22 = { ok1: isSafeImageHttpsUrl("https://cdn.example.com/photos/hero_01.png", allowed), ok2: isSafeImageHttpsUrl("https://cdn.example.com/a%20b.png", allowed), anyBad: badRes.some(Boolean), svgAll, fc }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win });
  const sh = { root: 1, stack: [], nodes: new Map([[1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }], [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 960] }], [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 960, 6240, 11840], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]]) };
  host.rec.publish({ patch: { reset: true }, sh, td: new Set([1, 2, 3]), cr: new Set([1, 2, 3]), st: new Set([0, 1]), sc: [] });
  out.s23 = { mode2Null: ad.getMode2(host.rec.els.get(3).el) === null }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), pending = new Map(), revoked = []; let bid = 0;
  const host = makeMockHost({ doc, win, nav: {} });
  const ad = installTouchKitWebAdapter(host, { doc, win, fetch: (u) => new Promise((res, rej) => pending.set(u, { resolve: res, reject: rej })), URL: { createObjectURL: (b) => `blob:img/${++bid}:${b.tag}`, revokeObjectURL: (u) => revoked.push(u) }, allowedImageHosts: ["cdn.example.com"] });
  const mk = () => { const e = doc.createElement("img"); host.mount.appendChild(e); return { el: e, box: e, orig: e }; };
  const rA = mk(), rB = mk(), rC = mk();
  host.mount.amHook({ id: 101, kind: 7, p: {}, s: { 106: "https://evil.example.org/x.png", 107: "icon:pin", 102: "icon:camera", 103: "Pin photo" } }, rA);
  host.mount.amHook({ id: 102, kind: 7, p: {}, s: { 106: "https://cdn.example.com/corrupt.png", 107: "icon:pin", 102: "icon:camera", 103: "Broken shot" } }, rB);
  pending.get("https://cdn.example.com/corrupt.png").resolve({ ok: true, blob: async () => ({ tag: "corrupt" }) }); await flushMt();
  const bPre = [rB.el === rB.orig, rB.orig.src]; rB.orig.dispatchEvent({ type: "error" });
  host.mount.amHook({ id: 103, kind: 7, p: {}, s: { 106: "https://cdn.example.com/pending.png", 107: "icon:camera", 103: "Old label" } }, rC);
  host.mount.amHook({ id: 103, kind: 7, p: {}, s: { 106: "https://cdn.example.com/pending.png", 107: "icon:pin", 103: "New label" } }, rC);
  pending.get("https://cdn.example.com/pending.png").reject(new Error("net fail")); await flushMt();
  out.s24 = { a: [rA.el.localName, rA.el.dataset.tkIcon, rA.el.getAttribute("aria-label")], bPre, bPost: [revoked.includes("blob:img/1:corrupt"), rB.el.localName, rB.el.dataset.tkIcon, rB.el.getAttribute("aria-label")], c: [rC.el.localName, rC.el.dataset.tkIcon, rC.el.getAttribute("aria-label")] }; ad.dispose();
}
{
  const { doc, win } = makeMockDom(), host = makeMockHost({ doc, win, nav: {} }), ad = installTouchKitWebAdapter(host, { doc, win });
  const em = [], pk = host.registry.view("touch_kit.picker").create("touch_kit.picker", { signal: new AbortController().signal, emitEvent: (...a) => em.push(a) });
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] })); const fb1 = pk.el.dataset.tkFallback || "";
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: ["Works"] }));
  const aState = [pk.el.dataset.tkFallback === undefined, pk.el.children.length, pk.el.children[0].textContent]; await flushMt(); const aLen = em.length;
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] })); pk.updateConfig(JSON.stringify({ bind_id: 42, selected: 0, options: ["Temp"] }));
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: ["Reused"] })); await flushMt(); const b1 = [em.length, pk.el.dataset.tkFallback === undefined];
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] })); pk.updateConfig(JSON.stringify({ bind_id: 42, selected: 0, options: ["Temp"] }));
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] })); await flushMt();
  out.s25 = { fb1, aState, aLen, b1, b2Len: em.length, b2Ev: em[0]?.slice(0, 4) || [] }; pk.destroy(); ad.dispose();
}

process.stdout.write(JSON.stringify(out) + "\n");
