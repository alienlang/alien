import assert from "node:assert/strict";
import fs from "node:fs";
import {
  installTouchKitWebAdapter,
  isSafeImageHttpsUrl,
  TK_ICONS,
  TK_CHROME_ROLES,
  TK_CAP_SLIDER,
  TK_CAP_PICKER
} from "../../ext/touch_kit/web/touch_kit_web.mjs";
import {
  createMode2ScrollController,
  tkCollapseStepJs
} from "../../ext/touch_kit/web/touch_kit_scroll.mjs";
import { AlienWebNativeRegistry, installStandardServices } from "../../ext/touch/web/am_web_native.mjs";
import { ModalHistory, Reconciler, AM_WEB_MAX_SENTINEL_PX } from "../../ext/touch/web/am_web_reconciler.mjs";
import { Coalescer, ActivationPermit } from "../../ext/touch/web/am_web_gestures.mjs";

const flushMicrotasks = async (n = 4) => { for (let i = 0; i < n; i++) await Promise.resolve(); };

// Minimal CSP-strict DOM + Window mock (throws if innerHTML is ever assigned!)
function makeMockDom({ dpr = 1, quantizeScroll = null } = {}) {
  class MockEl {
    constructor(tag, ns = null) {
      this.tagName = tag.toUpperCase();
      this.localName = tag;
      this.namespaceURI = ns;
      this.attrs = new Map();
      this.dataset = {};
      this.style = {
        _props: new Map(),
        setProperty(k, v) { this._props.set(k, String(v)); },
        removeProperty(k) { this._props.delete(k); },
        getPropertyValue(k) { return this._props.get(k) || ""; }
      };
      this.children = [];
      this.parentNode = null;
      this._isMountRoot = false;
      this._listeners = [];
      this._scrollTop = 0;
      this.scrollTopWrites = 0;
      this._value = "";
      this.selectedIndex = 0;
      this.disabled = false;
      if (tag.toLowerCase() === "select") {
        Object.defineProperty(this, "value", {
          get() { return this.children[this.selectedIndex]?.value ?? ""; },
          set(v) {
            const s = String(v);
            const idx = this.children.findIndex((c) => c.value === s);
            this.selectedIndex = idx >= 0 ? idx : -1;
          },
          configurable: true
        });
      } else {
        Object.defineProperty(this, "value", {
          get() { return this._value; },
          set(v) { this._value = String(v); },
          configurable: true
        });
      }
      if (ns === "http://www.w3.org/2000/svg") {
        Object.defineProperty(this, "className", {
          get() { return { baseVal: this.attrs.get("class") || "" }; },
          configurable: true
        });
      } else {
        this.className = "";
      }
      this.clientHeight = 400;
      this.scrollHeight = 4000;
      this.focused = false;
    }
    get isConnected() {
      for (let cur = this; cur; cur = cur.parentNode) if (cur._isMountRoot) return true;
      return false;
    }
    set innerHTML(_v) { throw new Error("CSP violation: innerHTML forbidden!"); }
    get firstChild() { return this.children[0] || null; }
    get scrollTop() { return this._scrollTop; }
    set scrollTop(v) {
      this.scrollTopWrites++;
      const nv = Number(v);
      this._scrollTop = quantizeScroll ? quantizeScroll(nv) : nv;
    }
    setAttribute(k, v) {
      const s = String(v);
      this.attrs.set(k, s);
      if (k === "src") this.src = s;
      if (k.startsWith("data-")) {
        const camel = k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
        this.dataset[camel] = s;
      }
    }
    getAttribute(k) { return this.attrs.has(k) ? this.attrs.get(k) : null; }
    removeAttribute(k) { this.attrs.delete(k); if (k === "src") delete this.src; }
    appendChild(c) { c.parentNode = this; this.children.push(c); return c; }
    removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); c.parentNode = null; return c; }
    replaceChild(n, o) { const i = this.children.indexOf(o); if (i >= 0) { this.children[i] = n; n.parentNode = this; o.parentNode = null; } return o; }
    replaceChildren(...kids) { for (const c of this.children) c.parentNode = null; this.children = []; for (const k of kids) this.appendChild(k); }
    remove() { this.parentNode?.removeChild(this); }
    focus() { this.focused = true; this.onFocusHook?.(); }
    blur() { this.focused = false; }
    closest(sel) {
      if (sel === "[data-am-screen-id]") {
        for (let cur = this; cur; cur = cur.parentNode) if (cur.dataset?.amScreenId) return cur;
      }
      return null;
    }
    addEventListener(type, fn, opts = {}) {
      const capture = typeof opts === "boolean" ? opts : !!opts.capture;
      const entry = { type, fn, capture };
      this._listeners.push(entry);
      opts?.signal?.addEventListener?.("abort", () => {
        const idx = this._listeners.indexOf(entry);
        if (idx >= 0) this._listeners.splice(idx, 1);
      });
    }
    dispatchEvent(ev) {
      ev.target = ev.target || this;
      ev.defaultPrevented = false;
      ev.preventDefault = () => { ev.defaultPrevented = true; };
      let stop = false, stopImm = false;
      ev.stopPropagation = () => { stop = true; };
      ev.stopImmediatePropagation = () => { stop = true; stopImm = true; };
      const path = [];
      for (let cur = this; cur; cur = cur.parentNode) path.unshift(cur);
      for (const node of path) {
        for (const l of [...node._listeners]) {
          if (l.type === ev.type && l.capture) { l.fn(ev); if (stopImm) return; }
        }
        if (stop) return;
      }
      for (const node of [...path].reverse()) {
        for (const l of [...node._listeners]) {
          if (l.type === ev.type && !l.capture) { l.fn(ev); if (stopImm) return; }
        }
        if (stop) return;
      }
    }
  }
  const winListeners = [];
  const doc = {
    createElement: (tag) => new MockEl(tag),
    createElementNS: (ns, tag) => new MockEl(tag, ns),
    activeElement: null
  };
  const win = {
    document: doc,
    devicePixelRatio: dpr,
    addEventListener(t, fn, o) {
      const e = { t, fn }; winListeners.push(e);
      o?.signal?.addEventListener?.("abort", () => { const i = winListeners.indexOf(e); if (i >= 0) winListeners.splice(i, 1); });
    },
    dispatchWindow(t, ev = {}) { for (const l of [...winListeners]) if (l.t === t) l.fn(ev); },
    matchMedia: () => ({ matches: false }),
    getComputedStyle: () => ({ position: "relative" })
  };
  return { MockEl, doc, win };
}

function makeManualRaf() {
  let nextId = 1;
  const q = new Map();
  return {
    raf: (fn) => { const id = nextId++; q.set(id, fn); return id; },
    cancelRaf: (id) => { q.delete(id); },
    size: () => q.size,
    flushOne() {
      const first = q.entries().next();
      if (first.done) return false;
      const [id, fn] = first.value;
      q.delete(id);
      fn();
      return true;
    },
    flushFrame() {
      const batch = [...q.entries()];
      q.clear();
      for (const [, fn] of batch) fn();
      return batch.length;
    }
  };
}

function makeManualTimers() {
  let nextId = 1;
  const map = new Map();
  return {
    setTimeout(fn, ms) { const id = nextId++; map.set(id, { fn, ms }); return id; },
    clearTimeout(id) { map.delete(id); },
    fireId(id) { const e = map.get(id); if (e) { map.delete(id); e.fn(); } },
    ids() { return [...map.keys()]; },
    size() { return map.size; }
  };
}

function makeMockHistory() {
  const stack = [{ amBase: false }];
  let idx = 0;
  return {
    stack,
    get idx() { return idx; },
    get state() { return stack[idx]; },
    pushState(s) { stack.splice(idx + 1); stack.push(s); idx = stack.length - 1; },
    replaceState(s) { stack[idx] = s; },
    back() { if (idx > 0) idx--; },
    simulateBrowserBack(modal) {
      if (idx > 0) idx--;
      modal.pop({ state: stack[idx] });
    }
  };
}

function makeMockHost({ doc, win, nav, history, rafCtrl } = {}) {
  const mount = doc.createElement("div");
  mount._isMountRoot = true;
  const registry = installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc });
  let codeEpoch = 1, viewEpoch = 1, readyFlag = true;
  const turns = [], completions = [], enqueued = [];
  const host = {
    doc, win, nav, mount, registry, hasTree: true, busy: false, queue: [], cancelQ: [], fifo: [], effects: {},
    turns, completions, enqueued,
    now: () => 1000,
    ready: () => readyFlag,
    setReady: (v) => { readyFlag = v; },
    epoch: () => viewEpoch,
    setViewEpoch: (v) => { viewEpoch = v; },
    setCodeEpoch: (v) => { codeEpoch = v; },
    call: (name) => name === "committed_code_epoch" ? codeEpoch : 0,
    bound(id, k) { return this.rec.committed.nodes.get(id)?.b?.[k] | 0; },
    guard: (fn) => fn(),
    modalChanged(prev, next) { this.modal?.changed(prev, next); },
    emitContinuous(r) { if (this.ready()) this.coal.push(r); },
    enqueue(r) { this.queue.push(r); enqueued.push(r); },
    turn(recs) {
      turns.push(recs.map((r) => ({ ...r })));
      if (this.onTurn) this.onTurn(recs);
      return 0;
    },
    drain(c) {
      while (this.ready() && !this.busy && (this.cancelQ.length || (!c && this.queue.length))) {
        const b = this.cancelQ.length ? this.cancelQ.splice(0) : this.queue.splice(0, 1);
        this.guard(() => this.turn(b, null));
        for (const r of b) r.done?.();
      }
    },
    complete(id, ep, st, d) {
      if (!this.ready() || ep !== codeEpoch) return;
      completions.push({ id, ep, st, d });
      this.enqueue({ kind: 9, arg1: id, arg2: st, arg3: ep, str: String(d) });
    },
    dispatch() {},
    native(id, nat, m, code, a1, a2, s, ev) {
      if (nat.mount !== m || !this.ready()) return false;
      const h = this.bound(id, 18);
      if (!h) return false;
      const rec = { kind: 18, target: id, handler: h, arg0: code, arg1: a1 >>> 0, arg2: a2 | 0, arg3: viewEpoch, str: String(s ?? ""), nat, snap: [nat.mount, nat.bind] };
      this.enqueue(rec);
      return true;
    },
    navPop(done) { this.enqueue({ kind: 7, arg1: Math.max(0, this.rec.committed.stack.length - 1), arg3: viewEpoch, done }); }
  };
  host.coal = new Coalescer((recs) => host.turn(recs), rafCtrl?.raf);
  host.rec = new Reconciler({ doc, mount, measurer: { planFor: () => ({ lines: [] }), unpin() {} }, gestures: null, registry, win, cb: host });
  if (history) host.modal = new ModalHistory(history, "h1", () => host.rec.committed.stack.length, (d) => host.navPop(d));
  return host;
}

let passed = 0;
async function test(name, fn) {
  await fn();
  passed++;
  console.log(`  [PASS] ${name}`);
}

console.log("Running AlienTouch Kit Wave 4 Web Adapter Test Suite...");

// 1. All 27 exact dotted icons + unknown fallback + mounted swaps + 11 chrome roles + chrome:root surface
await test("1. CSP-safe mount.amHook: all 27 icons, unknown fallback, mounted swaps, 11 chrome roles", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win, bundleBaseUrl: "/b/" });

  const EXPECTED_27 = [
    "albums", "bookmark", "camera", "expand", "feed", "heart", "heart.fill", "moon", "pin",
    "refresh", "share", "sparkles", "studio", "sun", "verified", "worlds",
    "add", "albums.fill", "bell", "bookmark.fill", "comment", "home", "home.fill", "more",
    "search", "send", "worlds.fill"
  ];
  assert.equal(Object.keys(TK_ICONS).length, 27);
  for (const name of EXPECTED_27) assert.ok(Object.hasOwn(TK_ICONS, name), `missing icon ${name}`);

  const parent = doc.createElement("div");
  const img = doc.createElement("img");
  parent.appendChild(img);
  host.mount.appendChild(parent);
  const r = { el: img, box: img };

  for (const name of EXPECTED_27) {
    const el = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:" + name } }, r);
    assert.equal(el.namespaceURI, "http://www.w3.org/2000/svg");
    assert.equal(el.localName, "svg");
    assert.equal(el.dataset.tkIcon, name);
    assert.equal(el.dataset.tkIconFallback, undefined);
    assert.equal(el.firstChild.localName, "path");
    assert.ok(el.firstChild.getAttribute("d").length > 4);
  }

  // Unknown icon -> accessible fallback square glyph
  const unk = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:no_such_glyph" } }, r);
  assert.equal(unk.localName, "svg");
  assert.equal(unk.dataset.tkIconFallback, "1");
  assert.equal(unk.getAttribute("role"), "img");
  assert.equal(unk.getAttribute("aria-label"), "no_such_glyph");
  assert.equal(unk.firstChild.localName, "rect");

  // Mounted swap back to regular <img> with bundle:// URI
  const backImg = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 106: "bundle://hero_01" } }, r);
  assert.equal(backImg.localName, "img");
  assert.equal(backImg.src, "/b/hero_01.png");
  assert.equal(parent.children[0], backImg);

  // Swap back to icon again on same retained record
  const reIcon = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:worlds.fill" } }, r);
  assert.equal(reIcon.localName, "svg");
  assert.equal(reIcon.firstChild.getAttribute("fill"), "currentColor");

  // All 11 chrome:* roles mapped to data-am-chrome & invalid ARIA role removed
  const EXPECTED_11 = [
    "chrome:root", "chrome:nav", "chrome:tabbar", "chrome:tab_active", "chrome:card",
    "chrome:chip", "chrome:chip_active", "chrome:action_btn", "chrome:fab", "chrome:glass_pill", "chrome:heart_burst"
  ];
  assert.equal(TK_CHROME_ROLES.size, 11);
  for (const role of EXPECTED_11) {
    const nodeEl = doc.createElement("div");
    nodeEl.setAttribute("role", role);
    const nr = { el: nodeEl, box: nodeEl };
    host.rec.els.set(99, nr);
    const bg = role === "chrome:root" ? 0x101012ff : 0xffffffff;
    host.rec.apply({ id: 99, kind: 1, p: { 1: bg }, s: { 104: role }, b: {}, f: [0, 0, 160, 160] }, null, true, []);
    assert.equal(nodeEl.dataset.amChrome, role.slice(7));
    assert.equal(nodeEl.getAttribute("role"), null, `invalid ARIA role must be stripped for ${role}`);
  }
  assert.equal(host.mount.dataset.amSurface, "dark");
  // Switch chrome:root to light
  host.mount.amHook({ id: 99, kind: 1, p: { 1: 0xf2f2f7ff }, s: { 104: "chrome:root" } }, { el: doc.createElement("div") });
  assert.equal(host.mount.dataset.amSurface, "light");
  adapter.dispose();
});

// 2. Redirect-safe, revocation-safe, retained-node-safe AM_PROP_IMAGE_URI loader
await test("2. Image URI loader: bundled default, allowlist, redirect-blocked, in-flight revocation, retained A->B out-of-order swap", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const fetchCalls = [];
  const pending = new Map();
  let blobCounter = 0;
  const revoked = [];
  const mockURL = {
    createObjectURL: (blob) => `blob:tk/${++blobCounter}:${blob.tag}`,
    revokeObjectURL: (u) => { revoked.push(u); }
  };
  const mockFetch = (url, init) => {
    fetchCalls.push({ url, init });
    return new Promise((resolve, reject) => { pending.set(url, { resolve, reject }); });
  };
  const adapter = installTouchKitWebAdapter(host, { doc, win, fetch: mockFetch, URL: mockURL, bundleBaseUrl: "/res/" });

  const img = doc.createElement("img");
  host.mount.appendChild(img);
  const r = { el: img, box: img };

  // Bundled-only default: https:// denied before allowlisting
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png" } }, r);
  assert.equal(fetchCalls.length, 0);
  assert.equal(img.src, undefined);

  // Query/fragment/dot-segment rejected even when host allowlisted
  adapter.setAllowedImageHosts(["cdn.example.com"]);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png?tok=1" } }, r);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/../secret.png" } }, r);
  assert.equal(fetchCalls.length, 0);

  // Redirect-blocked fetch rejects cleanly
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/redir.png" } }, r);
  assert.equal(fetchCalls.length, 1);
  assert.deepEqual(fetchCalls[0].init, { redirect: "error", credentials: "omit", referrerPolicy: "no-referrer" });
  pending.get("https://cdn.example.com/redir.png").reject(new TypeError("redirect error"));
  await flushMicrotasks();
  assert.equal(img.src, undefined);

  // Retained-node out-of-order A -> B swap: A starts, then B starts & resolves FIRST, then A resolves SECOND -> B wins!
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/a.png" } }, r);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/b.png" } }, r);
  pending.get("https://cdn.example.com/b.png").resolve({ ok: true, blob: async () => ({ tag: "B" }) });
  await flushMicrotasks();
  assert.equal(img.src, "blob:tk/1:B");
  pending.get("https://cdn.example.com/a.png").resolve({ ok: true, blob: async () => ({ tag: "A" }) });
  await flushMicrotasks();
  assert.equal(img.src, "blob:tk/1:B", "stale A must NOT overwrite newer B");

  // In-flight policy revocation: fetch starts while allowlisted, host revoked BEFORE resolve -> NOT cached, NOT installed
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/c.png" } }, r);
  assert.ok(revoked.includes("blob:tk/1:B"), "previous Blob URL must be revoked on swap");
  adapter.setAllowedImageHosts([]);
  pending.get("https://cdn.example.com/c.png").resolve({ ok: true, blob: async () => ({ tag: "C" }) });
  await flushMicrotasks();
  assert.equal(img.src, "blob:tk/1:B"); // src was not overwritten with C (and no blob/2 created)
  assert.equal(blobCounter, 1, "revoked in-flight response must not allocate Blob URL");

  // Disconnected node rejected before setting src
  adapter.setAllowedImageHosts(["cdn.example.com"]);
  const img2 = doc.createElement("img");
  host.mount.appendChild(img2);
  host.mount.amHook({ id: 2, kind: 7, p: {}, s: { 106: "https://cdn.example.com/d.png" } }, { el: img2 });
  img2.remove();
  assert.equal(img2.isConnected, false);
  pending.get("https://cdn.example.com/d.png").resolve({ ok: true, blob: async () => ({ tag: "D" }) });
  await flushMicrotasks();
  assert.equal(img2.src, undefined);
  adapter.dispose();
});

// 3. Ephemeral vault, -25 policy denial, flat-JSON validation, queued revocation, haptic
await test("3. Ephemeral vault, default-deny -25, flat-JSON validation, queued revocation, haptic", async () => {
  const { doc, win } = makeMockDom();
  const vibrated = [];
  const nav = { vibrate: (p) => vibrated.push(p), userActivation: { isActive: true } };
  const host = makeMockHost({ doc, win, nav });
  let revokeDuringQueue = false;
  const notified = [];
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, nav,
    onNotify: (n) => notified.push(n),
    beforeNativeExec: async (svc) => {
      if (revokeDuringQueue && svc === "touch_kit.secure_store") adapter.setAllowedServices([]);
    }
  });

  // Default-deny -> -25
  let res = await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":"secret123"}', null);
  assert.equal(res.status, -25);
  assert.equal(adapter.vault.size(), 0);

  // Allowlist secure_store & notify
  adapter.setAllowedServices(["touch_kit.secure_store", "touch_kit.notify"]);
  res = await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":"secret123"}', null);
  assert.equal(res.status, 0);
  assert.match(res.detail, /^tkv_[0-9a-f]{32}$/);
  assert.ok(!res.detail.includes("secret123"), "opaque handle must never leak plaintext");
  assert.ok(res.detail.length <= 64);

  res = await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok"}', null);
  assert.deepEqual(res, { status: 0, detail: "1" });

  // Strict flat-JSON rejection: duplicate decoded keys, nested object, unknown key
  assert.equal((await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","\\u006fp":"exists","key":"tok"}', null)).status, -26);
  assert.equal((await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"tok","val":{"a":1}}', null)).status, -26);
  assert.equal((await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok","extra":"x"}', null)).status, -26);

  // Delete + verify gone
  assert.equal((await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"delete","key":"tok"}', null)).status, 0);
  assert.deepEqual(await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"exists","key":"tok"}', null), { status: 0, detail: "0" });

  // Queued revocation -> zero side effects + single -25 completion!
  revokeDuringQueue = true;
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 7, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"after_rev","val":"nope"}' }] } });
  host.dispatch(null);
  await flushMicrotasks();
  assert.equal(adapter.vault.has("after_rev"), false, "queued revocation must execute zero side effects");
  assert.equal(host.completions.length, 1);
  assert.equal(host.completions[0].st, -25);
  revokeDuringQueue = false;

  // Notify validation & delivery
  adapter.setAllowedServices(["touch_kit.notify", "touch_kit.secure_store"]);
  assert.equal((await adapter.dispatchGatedNative('touch_kit.notify\n{"title":"Hi","body":"World","delay_s":"30"}', null)).status, 0);
  assert.deepEqual(notified, [{ title: "Hi", body: "World", delayS: 30 }]);
  assert.equal((await adapter.dispatchGatedNative('touch_kit.notify\n{"title":"Hi","body":"World","delay_s":"99999"}', null)).status, -26);

  // Page unload clears ephemeral vault
  await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k2","val":"v2"}', null);
  assert.equal(adapter.vault.size(), 1);
  win.dispatchWindow("pagehide");
  assert.equal(adapter.vault.size(), 0);

  // Haptic + safe no-op without vibrate
  host.effects[3]("heavy");
  assert.deepEqual(vibrated, [35]);
  const hostNoVib = makeMockHost({ doc, win, nav: {} });
  const ad2 = installTouchKitWebAdapter(hostNoVib, { doc, win, nav: {} });
  hostNoVib.effects[3]("light"); // must not throw
  ad2.dispose();
  adapter.dispose();
});

// 3b. Real user-activation native.share, native.clipboard, native.open_url + touch_kit.caps initial mount
await test("3b. Standard native services (share/clipboard/open_url) user-activation gating & touch_kit.caps initial mount", async () => {
  const { doc, win } = makeMockDom();
  const shared = [], copied = [], opened = [];
  const origCreate = doc.createElement;
  doc.createElement = (tag) => {
    const el = origCreate(tag);
    if (tag === "a") el.click = () => opened.push(el.href);
    return el;
  };
  const nav = {
    userActivation: { isActive: true },
    share: async (o) => shared.push(o),
    clipboard: { writeText: async (t) => copied.push(t) }
  };
  const host = makeMockHost({ doc, win, nav });
  const adapter = installTouchKitWebAdapter(host, { doc, win, nav });

  // Denied by default-deny allowlist even with valid ActivationPermit
  assert.equal((await adapter.dispatchGatedNative('native.clipboard\n{"text":"hi"}', new ActivationPermit())).status, -25);

  // Allowlist standard services: missing permit -> -31, valid permit -> 0
  adapter.setAllowedServices(["native.share", "native.clipboard", "native.open_url"]);
  assert.equal((await adapter.dispatchGatedNative('native.clipboard\n{"text":"hi"}', null)).status, -31);
  assert.equal((await adapter.dispatchGatedNative('native.clipboard\n{"text":"hi"}', new ActivationPermit())).status, 0);
  assert.deepEqual(copied, ["hi"]);
  assert.equal((await adapter.dispatchGatedNative('native.share\n{"title":"T","text":"Body","url":"https://example.com/p"}', new ActivationPermit())).status, 0);
  assert.equal(shared.length, 1);
  assert.equal((await adapter.dispatchGatedNative('native.open_url\n{"url":"https://example.com/docs"}', new ActivationPermit())).status, 0);
  assert.deepEqual(opened, ["https://example.com/docs"]);
  // Reject non-https URL and invalid key ("action") on native.clipboard
  assert.equal((await adapter.dispatchGatedNative('native.open_url\n{"url":"javascript:alert(1)"}', new ActivationPermit())).status, -26);
  assert.equal((await adapter.dispatchGatedNative('native.clipboard\n{"action":"write","text":"hi"}', new ActivationPermit())).status, -26);

  // touch_kit.caps initial mount emits (nativeMask, committedCodeEpoch) asynchronously after commit
  const capsEvents = [];
  const ac = new AbortController();
  const capsInst = host.registry.view("touch_kit.caps").create("touch_kit.caps", {
    signal: ac.signal,
    emitEvent: (c, a1, a2, s) => capsEvents.push({ c, a1, a2, s })
  });
  capsInst.updateConfig("{}");
  assert.equal(capsEvents.length, 0, "caps probe must defer emission until after commit");
  await flushMicrotasks();
  assert.deepEqual(capsEvents, [{ c: TK_CAP_SLIDER | TK_CAP_PICKER, a1: 1, a2: 0, s: "" }]);
  capsInst.destroy();
  adapter.dispose();
});

// 4. Cold-restart (epoch=1, id=1) callback drop
await test("4. Runtime-instance isolation: delayed timer & native callback dropped across cold restart (epoch=1, id=1)", async () => {
  const { doc, win } = makeMockDom();
  const timers = makeManualTimers();
  let releaseNative;
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, timers,
    allowedServices: ["touch_kit.secure_store"],
    beforeNativeExec: () => new Promise((r) => { releaseNative = r; })
  });

  // Instance 1 emits timer id=1 (epoch=1) and native effect id=1 (epoch=1)
  host.effects[1]("100", { id: 1, codeEpoch: 1 });
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 1, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"old","val":"v"}' }] } });
  host.dispatch(null);
  const oldTimerIds = timers.ids();
  assert.equal(oldTimerIds.length, 1);

  // Cold restart: invalidateInstance BEFORE new runtime boots at (epoch=1, id=1)!
  const inst1 = adapter.getInstanceId();
  adapter.invalidateInstance();
  assert.equal(adapter.getInstanceId(), inst1 + 1);
  host.setCodeEpoch(1);
  host.queue.length = 0;
  host.completions.length = 0;

  // Delayed callbacks from instance 1 arrive now
  releaseNative();
  timers.fireId(oldTimerIds[0]);
  await flushMicrotasks();

  assert.equal(host.completions.length, 0, "delayed native callback from prior instance must be dropped");
  assert.equal(host.queue.length, 0, "delayed timer from prior instance must be dropped");
  assert.equal(adapter.vault.has("old"), false, "delayed native side effect from prior instance must not execute");
  adapter.dispose();
});

// 5. FIFO AM_EV_TIMER (8) + probe-first reload recovery with queued tap + foreground non-interference
await test("5. FIFO equal-duration AM_EV_TIMER (8), probe-first reload recovery (timer count == 1), foreground non-interference", async () => {
  const { doc, win } = makeMockDom();
  const timers = makeManualTimers();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win, timers });

  // Schedule 3 equal-duration timers (100ms) -> single heap-head wakeup handle, fires strict FIFO 1, 2, 3!
  host.effects[1]("100", { id: 1, codeEpoch: 1 });
  host.effects[1]("100", { id: 2, codeEpoch: 1 });
  host.effects[1]("100", { id: 3, codeEpoch: 1 });
  assert.equal(timers.size(), 1, "single heap-head wakeup timer must share 1 handle for equal-duration timers");
  timers.fireId(timers.ids()[0]);
  assert.deepEqual(host.queue.map((e) => [e.kind, e.arg1, e.arg3]), [[8, 1, 1], [8, 2, 1], [8, 3, 1]]);
  assert.equal(timers.size(), 0);
  host.queue.length = 0;

  // Setup differential reload probe-first recovery test:
  // Mount touch_kit.caps node at id=50, handler=900, retained across reload (code_epoch 1 -> 2)
  const capsNat = { mount: 1, bind: 2, inst: {} };
  host.rec.committed.nodes.set(50, { id: 50, kind: 12, s: { 108: "touch_kit.caps" }, b: { 18: 900 }, p: {} });
  host.rec.els.set(50, { el: doc.createElement("div"), nat: capsNat });
  host.drain(); // records initial code_epoch = 1

  let appEpoch = 1, activeToastTimers = 1, recoveryRuns = 0;
  const order = [];
  host.onTurn = (recs) => {
    for (const r of recs) {
      order.push(r.kind);
      if (r.kind === 18 && r.target === 50 && r.arg1 > appEpoch) {
        appEpoch = r.arg1;
        recoveryRuns++;
        activeToastTimers = 1; // recover resets & re-arms 1 timer
      } else if (r.kind === 2) {
        // User tap arriving AFTER recovery sees activeToastTimers == 1 and does not double-arm!
        if (appEpoch === 1) activeToastTimers++;
      }
    }
  };

  // Ordinary FOREGROUND lifecycle (kind 19) does NOT bump code_epoch and never triggers reload recovery
  host.enqueue({ kind: 19, arg0: 1, arg3: 1 });
  host.drain();
  assert.equal(recoveryRuns, 0, "ordinary foreground must never trigger reload recovery");
  order.length = 0;

  // Differential hotReloadLive bumps code_epoch 1 -> 2 while a user tap is ALREADY queued!
  host.enqueue({ kind: 2, target: 77, handler: 7, arg3: 1 });
  host.setCodeEpoch(2);
  host.drain(); // synchronous post-commit drain() interception!
  assert.deepEqual(order, [18, 2], "touch_kit.caps probe MUST step BEFORE queued user tap!");
  assert.equal(recoveryRuns, 1);
  assert.equal(activeToastTimers, 1, "committed AM_EFF_TIMER count must remain == 1");
  adapter.dispose();
});

// 6. Native views: 41->42 rebind, echo suppression, post-publication live sentinel failure, delayed failure dropped
await test("6. Native views: slider/picker echo suppression, 41->42 rebind drop, post-publication live sentinel & delayed failure drop", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win, failViewKinds: new Set(["touch_kit.picker"]) });

  // Slider normal mount, echo suppression, 41->42 rebind
  const sliderFactory = host.registry.view("touch_kit.slider");
  const sliderEmitted = [];
  const ac1 = new AbortController();
  const sl = sliderFactory.create("touch_kit.slider", { signal: ac1.signal, emitEvent: (...a) => sliderEmitted.push(a) });
  sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 25 }));
  assert.equal(sl.el.value, "25");

  // Echo suppression while dragging
  sl.el.dispatchEvent({ type: "pointerdown" });
  sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 80 }));
  assert.equal(sl.el.value, "25", "echo must be suppressed during active drag");
  sl.el.dispatchEvent({ type: "pointerup" });
  sl.updateConfig(JSON.stringify({ bind_id: 41, min: 0, max: 100, val: 80 }));
  assert.equal(sl.el.value, "80");

  // Rebind 41 -> 42: stale callback for bind_id 41 dropped, bind_id 42 accepted
  sl.updateConfig(JSON.stringify({ bind_id: 42, min: 0, max: 100, val: 80 }));
  sl.el.tkEmitForTest(55, 41, 1, null);
  assert.equal(sliderEmitted.length, 0, "stale callback after 41->42 rebind must be dropped");
  sl.el.tkEmitForTest(55, 42, 2, null);
  assert.equal(sliderEmitted.length, 1);
  assert.equal(sliderEmitted[0][1], 55);

  // Picker fails inside create -> returns live fallback sentinel!
  // Simulate Reconciler.publish ordering: updateConfig runs BEFORE rec.committed publishes binding 41!
  const pickerFactory = host.registry.view("touch_kit.picker");
  const pickerDelivered = [];
  let publishedBinding = 0;
  const ac2 = new AbortController();
  const pk = pickerFactory.create("touch_kit.picker", {
    signal: ac2.signal,
    emitEvent: (c, a1, a2, s) => {
      if (publishedBinding) pickerDelivered.push({ h: publishedBinding, c, a1, a2, s });
    }
  });
  assert.equal(pk.el.dataset.tkFallback, String(TK_CAP_PICKER));
  assert.equal(adapter.getNativeMask(), TK_CAP_SLIDER);
  pk.updateConfig(JSON.stringify({ bind_id: 41 }));
  assert.equal(pickerDelivered.length, 0, "sentinel must NEVER emit synchronously before rec.committed");
  publishedBinding = 41; // Reconciler.publish commits shadow tree now
  await flushMicrotasks();
  assert.deepEqual(pickerDelivered, [{ h: 41, c: -1, a1: TK_CAP_PICKER, a2: 0, s: "" }]);

  // Delayed failure dropped if rebound 41 -> 42 before microtask executes
  pickerDelivered.length = 0;
  pk.updateConfig(JSON.stringify({ bind_id: 41 }));
  pk.updateConfig(JSON.stringify({ bind_id: 42 }));
  publishedBinding = 42;
  await flushMicrotasks();
  // Only the 42 failure delivers; the stale 41 failure was dropped!
  assert.equal(pickerDelivered.length, 1);
  assert.equal(pickerDelivered[0].h, 42);
  pk.destroy();
  adapter.dispose();
});

// 7. Serialized origin-checked native pop: Escape, scrim, OriginModalHistory popstate + second Back via settle()
await test("7. Origin-checked native pop: Escape, scrim, and popstate with queued replacement + second Back settle()", async () => {
  const { doc, win } = makeMockDom();
  const history = makeMockHistory();
  const host = makeMockHost({ doc, win, nav: {}, history });
  const adapter = installTouchKitWebAdapter(host, { doc, win, history });

  // Mount screen A (screen=10)
  const layerA = doc.createElement("div");
  layerA.dataset.amScreenId = "10";
  const innerBtn = doc.createElement("button");
  layerA.appendChild(innerBtn);
  host.mount.appendChild(layerA);
  host.rec.layers = [layerA];
  host.rec.committed.stack = [{ screen: 10, root: 1, pres: 2, title: "A" }];
  host.modal.changed(0, 1);

  const pops = [];
  host.onTurn = (recs) => {
    for (const r of recs) {
      if (r.kind === 2 && r.replaceWith) {
        // Queued replacement A(10) -> B(11)
        host.rec.committed.stack = [{ screen: r.replaceWith, root: 2, pres: 3, title: "B" }];
        layerA.dataset.amScreenId = String(r.replaceWith);
      } else if (r.kind === 7) {
        pops.push({ depth: r.arg1, topAtPop: host.rec.committed.stack.at(-1)?.screen });
        host.rec.committed.stack = host.rec.committed.stack.slice(0, r.arg1);
        host.modal.changed(1, host.rec.committed.stack.length);
      }
    }
  };

  // Case A: Escape while replacement A(10) -> B(11) is queued -> stale pop for 10 DROPPED, B(11) survives!
  host.enqueue({ kind: 2, replaceWith: 11 });
  innerBtn.dispatchEvent({ type: "keydown", key: "Escape" });
  assert.equal(pops.length, 0, "stale Escape pop for A(10) must be dropped after queued replacement to B(11)");
  assert.equal(host.rec.committed.stack[0].screen, 11);

  // Case B: Scrim click on B(11) with queued replacement B(11) -> C(12) -> stale pop DROPPED!
  host.enqueue({ kind: 2, replaceWith: 12 });
  layerA.dispatchEvent({ type: "click" });
  assert.equal(pops.length, 0, "stale scrim pop for B(11) must be dropped after queued replacement to C(12)");
  assert.equal(host.rec.committed.stack[0].screen, 12);

  // Case C: Browser Back (popstate) with queued replacement C(12) -> D(13):
  // First Back captures originScreenId=12, flushes replacement to D(13), drops stale pop AND calls settle()!
  host.enqueue({ kind: 2, replaceWith: 13 });
  history.simulateBrowserBack(host.modal);
  assert.equal(pops.length, 0, "stale popstate for C(12) must be dropped");
  assert.equal(host.rec.committed.stack[0].screen, 13);
  assert.equal(history.state.amModal, true, "settle() must restore Back history marker for surviving D(13)");

  // Pressing Back a SECOND time dismisses surviving D(13) cleanly without leaving page!
  history.simulateBrowserBack(host.modal);
  assert.equal(pops.length, 1);
  assert.equal(pops[0].topAtPop, 13);
  assert.equal(pops[0].depth, 0);
  assert.equal(host.rec.committed.stack.length, 0);
  adapter.dispose();
});

// 8. Pure tkCollapseStepJs parity (incl. AM_I_MOB_MIN & 2^40)
await test("8. Pure tkCollapseStepJs conservation, mutual exclusion, and BigInt AM_I_MOB_MIN / 2^40 bounds", async () => {
  const MIN_MOB = -(1n << 58n);
  const MAX_LAZY = 1n << 40n;
  const stBig = { expandedHQ4: 1600n, collapsedHQ4: 640n, headerOffsetQ4: 320n, feedScrollQ4: 1000n, maxFeedScrollQ4: MAX_LAZY, geomGen: 1, jumpGen: 1 };
  const rMin = tkCollapseStepJs(stBig, MIN_MOB);
  assert.equal(rMin.consumer, 2);
  assert.equal(rMin.headerDeltaQ4, 0n);
  assert.equal(rMin.feedDeltaQ4, -1000n);
  assert.equal(rMin.headerDeltaQ4 + rMin.feedDeltaQ4 + rMin.deferredRemainderQ4 + rMin.discardedQ4, MIN_MOB);

  const stNum = { expandedHQ4: 960, collapsedHQ4: 0, headerOffsetQ4: 0, feedScrollQ4: 0, maxFeedScrollQ4: 16000, geomGen: 1, jumpGen: 1 };
  const rDown = tkCollapseStepJs(stNum, 1200);
  assert.equal(rDown.consumer, 1);
  assert.equal(rDown.headerDeltaQ4, 960);
  assert.equal(rDown.feedDeltaQ4, 0);
  assert.equal(rDown.deferredRemainderQ4, 240);
  assert.equal(rDown.discardedQ4, 0);
});

// 9. Mode 2 downward, symmetric upward (-2 then -1), single -3 from 2 with DOM scroll cancel, remainder->jump->same-dir->flush
await test("9. Mode 2 scroll: downward, symmetric upward (-2/-1), single -3 from 2 DOM-scroll cancel, remainder->jump->same-dir->flush", async () => {
  const { doc, win } = makeMockDom();
  const raf = makeManualRaf();
  const el = doc.createElement("div");
  const headerEl = doc.createElement("div");
  const ctrl = createMode2ScrollController({
    el, headerEl, win, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000,
    contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: true
  });

  // Downward: header collapses 0 -> 960 (60px) on frame 1, remainder 20px scrolls feed on frame 2
  ctrl.ingest(80);
  raf.flushFrame();
  assert.equal(ctrl.getState().headerOffsetQ4, 960);
  assert.equal(headerEl.style.getPropertyValue("--tk-header-offset"), "-60px");
  assert.equal(el.scrollTop, 0, "single consumer per flush: feed must not move during header collapse");
  assert.equal(ctrl.getState().pendingDeltaQ4, 320);
  raf.flushFrame();
  assert.equal(el.scrollTop, 20);
  ctrl.setCommittedScroll(20 * 16);

  // Symmetric upward (-2 then -1) from feedScroll=2px:
  ctrl.onCommittedJump(2 * 16, false, { isolatedNoOp: true, afterTop: 2 });
  el.scrollTop = 2;
  ctrl.ingest(-2);
  raf.flushFrame();
  assert.equal(el.scrollTop, 0);
  assert.equal(ctrl.getState().headerOffsetQ4, 960, "upward feed scroll must never resurface header");
  ctrl.ingest(-1);
  raf.flushFrame();
  assert.equal(ctrl.getState().headerOffsetQ4, 944, "next upward input at scrollTop=0 resurfaces header by 1px");

  // Single -3px delta from 2px with DOM scroll arriving BEFORE next flush -> remainder cancelled conservatively!
  ctrl.onCommittedJump(2 * 16, false, { isolatedNoOp: true, afterTop: 2 });
  ctrl.setGeometry({ expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000 });
  ctrl.ingest(16); // collapse header back to 960
  raf.flushFrame();
  el.scrollTop = 2;
  ctrl.onCommittedJump(2 * 16, false, { isolatedNoOp: true, afterTop: 2 });
  ctrl.ingest(-3);
  raf.flushFrame(); // consumes -2px on feed, leaves -1px remainder armed for next rAF
  assert.equal(el.scrollTop, 0);
  assert.equal(ctrl.getState().pendingDeltaQ4, -16);
  el.dispatchEvent({ type: "scroll" }); // ambiguous DOM scroll arrives BEFORE next flush!
  assert.equal(ctrl.getState().pendingDeltaQ4, 0, "ambiguous DOM scroll must cancel queued remainder");
  raf.flushFrame();
  assert.equal(ctrl.getState().headerOffsetQ4, 960, "header must stay collapsed after remainder cancellation");

  // remainder -> committed jump -> same-dir input -> flush (zero stale remainder contamination!)
  ctrl.onCommittedJump(0, true, { isolatedNoOp: true, afterTop: 0 });
  el.scrollTop = 0;
  ctrl.ingest(70); // 60px header + 10px remainder (160 Q4)
  raf.flushFrame();
  assert.equal(ctrl.getState().pendingDeltaQ4, 160);
  ctrl.onCommittedJump(500 * 16, false, { isolatedNoOp: true, afterTop: 500 }); // bumps jumpGen!
  el.scrollTop = 500;
  ctrl.ingest(5); // same-direction (+5px) MUST discard stale 10px remainder BEFORE adding +5px!
  raf.flushFrame();
  assert.equal(el.scrollTop, 505, "must move by 5px only, NOT 15px!");
  ctrl.dispose();
});

// 10. Mode 2 post-settle verifier: scrollend before 100->101 flush, frameFlush before verifier, live() drop, scrollend-off 100->100.5 & 100->101, clamped wheel rearm
await test("10. Mode 2 verifier: scrollend before flush, frameFlush before verifier, live() drop, scrollend-off 100.5/101, clamped wheel rearm", async () => {
  const { doc, win } = makeMockDom({ dpr: 1 });
  const raf = makeManualRaf();
  const host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf });
  const el = doc.createElement("div");
  const headerEl = doc.createElement("div");
  const ctrl = createMode2ScrollController({
    el, headerEl, host, win, listNodeId: 10, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000,
    contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: true
  });

  // Case A: scrollend before valid 100->101 coalescer sample flushes -> zero snap-back!
  el.scrollTop = 100;
  ctrl.setCommittedScroll(100 * 16);
  el.scrollTop = 101;
  host.coal.q.push({ kind: 6, target: 10, arg0: 101 * 16 });
  el.dispatchEvent({ type: "scroll" });
  el.dispatchEvent({ type: "scrollend" });
  raf.flushFrame(); // coalescer still has sample -> verifier MUST defer, zero snap-back!
  assert.equal(el.scrollTop, 101, "verifier must NOT snap back before coalescer sample reaches terminal processing");
  host.coal.q.length = 0;
  ctrl.setCommittedScroll(101 * 16);
  raf.flushFrame();
  assert.equal(el.scrollTop, 101);
  assert.equal(ctrl.getState().needsVerify, false);

  // Case B: frameFlush before older verifier with DOM scroll after
  el.scrollTop = 101;
  ctrl.setCommittedScroll(101 * 16);
  el.dispatchEvent({ type: "scrollend" }); // arms verifier at gen N
  ctrl.ingest(10); // collapses header or scrolls feed; first make header collapsed so it scrolls feed
  ctrl.onCommittedJump(101 * 16, false, { isolatedNoOp: false, afterTop: 101 });
  ctrl.setGeometry({ expandedHQ4: 0, collapsedHQ4: 0, maxFeedScrollQ4: 16000 });
  el.scrollTop = 101;
  ctrl.setCommittedScroll(101 * 16);
  el.dispatchEvent({ type: "scrollend" });
  ctrl.ingest(10); // advances scrollWriteGen, schedules frameFlush
  raf.flushFrame(); // frameFlush writes 111 & sets waitingScroll=true; older verifier yields
  assert.equal(el.scrollTop, 111);
  el.dispatchEvent({ type: "scroll" }); // DOM scroll arrives after frameFlush
  ctrl.setCommittedScroll(111 * 16);
  el.dispatchEvent({ type: "scrollend" });
  raf.flushFrame();
  assert.equal(el.scrollTop, 111);
  assert.equal(ctrl.getState().needsVerify, false);

  // Case C: live()-dropped sample after rebind (DOM at 130, core stayed 111, coalescer empty -> restores 111)
  el.scrollTop = 130;
  el.dispatchEvent({ type: "scroll" });
  el.dispatchEvent({ type: "scrollend" });
  raf.flushFrame();
  assert.equal(el.scrollTop, 111, "live()-dropped sample must restore committed offset");
  assert.equal(ctrl.getState().needsVerify, false);

  // Case D & E: scrollend OFF -> 100->100.5 (sub-eps settled, no write) & 100->101 (repaired!)
  const el2 = doc.createElement("div");
  const ctrl2 = createMode2ScrollController({
    el: el2, headerEl, host, win, listNodeId: 11, expandedHQ4: 0, collapsedHQ4: 0, maxFeedScrollQ4: 16000,
    contentHeightPx: 2000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false
  });
  el2.scrollTop = 100;
  ctrl2.setCommittedScroll(100 * 16);
  el2.scrollTop = 100.5;
  const writesBefore = el2.scrollTopWrites;
  el2.dispatchEvent({ type: "scroll" });
  raf.flushFrame();
  assert.equal(el2.scrollTopWrites, writesBefore, "sub-eps 0.5px move must settle without writing scrollTop");
  assert.equal(ctrl2.getState().needsVerify, false);

  el2.scrollTop = 101;
  el2.dispatchEvent({ type: "scroll" });
  raf.flushFrame();
  assert.equal(el2.scrollTop, 100, "echo-window-suppressed 100->101px must repair to 100px with scrollend disabled");
  assert.equal(ctrl2.getState().needsVerify, false);

  // Case F: clamped zero-movement wheel input arriving while needsVerify=true -> rearms verification!
  el2.scrollTop = 1000; // at maxFeedScroll (16000/16 = 1000)
  ctrl2.onCommittedJump(990 * 16, false, { isolatedNoOp: false, afterTop: 1000 });
  el2.scrollTop = 1000;
  ctrl2.ingest(50); // clamped at bottom, zero DOM movement!
  raf.flushFrame(); // frameFlush produces zero scroll movement, MUST rearm verifier!
  raf.flushFrame(); // verifier runs and repairs 1000 -> 990!
  assert.equal(el2.scrollTop, 990, "clamped wheel must rearm verification cleanly");
  assert.equal(ctrl2.getState().needsVerify, false);

  ctrl.dispose();
  ctrl2.dispose();
});

// 11. Exact freshness (100->101->101.5), ABA (101->102->101 committed wins), DPR 1.5 (100.0625), float32 jump, jump+focus(), scaled fallback
await test("11. Mode 2 exact freshness, ABA committed wins, DPR 1.5, float32 publish checkpoint, jump+focus(), scaled fallback", async () => {
  const raf = makeManualRaf();

  // Case A: Passive 100->101->101.5 before verifier -> exact freshness defers without overwriting!
  {
    const { doc, win } = makeMockDom({ dpr: 1 });
    const el = doc.createElement("div");
    const ctrl = createMode2ScrollController({ el, win, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
    el.scrollTop = 100; ctrl.setCommittedScroll(100 * 16);
    el.scrollTop = 101; el.dispatchEvent({ type: "scroll" }); // arms with capTop = 101
    el.scrollTop = 101.5; // un-notified passive move before verifier!
    const w0 = el.scrollTopWrites;
    raf.flushFrame();
    assert.equal(el.scrollTop, 101.5, "exact freshness mismatch must defer without overwriting");
    assert.equal(el.scrollTopWrites, w0);
    assert.equal(ctrl.getState().needsVerify, true);
    ctrl.dispose();
  }

  // Case B: ABA 101->102->101 before verifier -> committed 100 wins deterministically!
  {
    const { doc, win } = makeMockDom({ dpr: 1 });
    const el = doc.createElement("div");
    const ctrl = createMode2ScrollController({ el, win, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
    el.scrollTop = 100; ctrl.setCommittedScroll(100 * 16);
    el.scrollTop = 101; el.dispatchEvent({ type: "scroll" });
    el.scrollTop = 102; el.scrollTop = 101; // ABA back to 101
    raf.flushFrame();
    assert.equal(el.scrollTop, 100, "ABA returning to observedTop must let committed 100px win deterministically");
    assert.equal(ctrl.getState().needsVerify, false);
    ctrl.dispose();
  }

  // Case C: DPR 1.5 with quantized readback (100.0625 -> quantized to 100.0 -> 1 write, zero livelock!)
  {
    const { doc, win } = makeMockDom({ dpr: 1.5, quantizeScroll: (v) => Math.round(v * 1.5) / 1.5 });
    const el = doc.createElement("div");
    const ctrl = createMode2ScrollController({ el, win, expandedHQ4: 0, maxFeedScrollQ4: 16000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false });
    ctrl.setCommittedScroll(Math.round(100.0625 * 16));
    el.scrollTop = 120;
    el.dispatchEvent({ type: "scroll" });
    const wBefore = el.scrollTopWrites;
    raf.flushFrame();
    assert.equal(el.scrollTopWrites, wBefore + 1, "must write once and converge on browser-quantized DPR 1.5 readback");
    assert.equal(ctrl.getState().needsVerify, false);
    // Simulated echo scroll at quantized value must NOT cause a retry loop!
    el.dispatchEvent({ type: "scroll" });
    raf.flushFrame();
    assert.equal(el.scrollTopWrites, wBefore + 1, "zero retry livelock on DPR 1.5");
    ctrl.dispose();
  }

  // Case D & E: Reconciler.publish float32 isolated no-op (2097152 -> 2097152.0625) AND same-patch jump + focus()!
  {
    const { doc, win } = makeMockDom({ dpr: 1, quantizeScroll: (v) => Math.fround(v) });
    const host = makeMockHost({ doc, win, nav: {} });
    const adapter = installTouchKitWebAdapter(host, { doc, win });

    // Create scroll list node (id=1) & text field node (id=2)
    const listEl = doc.createElement("div");
    listEl.scrollTop = 2097152;
    const inputEl = doc.createElement("input");
    inputEl.onFocusHook = () => { listEl.scrollTop = 100; }; // focus reveals scroll back to 100!
    host.rec.els.set(1, { el: listEl, box: listEl, list: { gen: 1, seq: 0, jump: 0, exp: null, touch: 0, act: 0 } });
    host.rec.els.set(2, { el: inputEl, box: inputEl });
    host.rec.committed.nodes.set(1, { id: 1, kind: 8, parent: 0, children: [], p: {}, s: {}, b: {}, f: [0, 0, 3200, 6400] });
    host.rec.committed.nodes.set(2, { id: 2, kind: 6, parent: 0, children: [], p: { 32: 0 }, s: {}, b: {}, f: [0, 0, 3200, 640] });

    const ctrl = adapter.registerMode2(listEl, createMode2ScrollController({
      el: listEl, host, win, listNodeId: 1, expandedHQ4: 0, maxFeedScrollQ4: 2097153 * 16,
      contentHeightPx: 3000000, raf: raf.raf, cancelRaf: raf.cancelRaf, supportsScrollEnd: false
    }));

    // Isolated float32 no-op jump: 2097152 -> 2097152.0625 (fround == 2097152), zero focus() -> settles synchronously!
    const sh1 = {
      root: 1, stack: [],
      nodes: new Map([
        [1, { id: 1, kind: 8, parent: 0, children: [], p: {}, s: {}, b: {}, f: [0, 0, 3200, 6400] }],
        [2, { id: 2, kind: 6, parent: 0, children: [], p: { 32: 0 }, s: {}, b: {}, f: [0, 0, 3200, 640] }]
      ])
    };
    host.rec.publish({ patch: { reset: false }, sh: sh1, td: new Set(), cr: new Set(), st: new Set(), sc: [{ op: 14, id: 1, target: 2097152.0625 * 16, jump: 1 }] });
    assert.equal(listEl.scrollTop, 2097152);
    assert.equal(ctrl.getState().needsVerify, false, "isolated float32 no-op jump must clear needsVerify synchronously");

    // Same-patch jump 100 -> 104 + focus() reveal back to 100 -> MUST retain needsVerify = true!
    listEl.scrollTop = 100;
    const sh2 = {
      root: 1, stack: [],
      nodes: new Map([
        [1, { id: 1, kind: 8, parent: 0, children: [], p: {}, s: {}, b: {}, f: [0, 0, 3200, 6400] }],
        [2, { id: 2, kind: 6, parent: 0, children: [], p: { 32: 1 }, s: {}, b: {}, f: [0, 0, 3200, 640] }]
      ])
    };
    host.rec.publish({ patch: { reset: false }, sh: sh2, td: new Set([2]), cr: new Set(), st: new Set(), sc: [{ op: 14, id: 1, target: 104 * 16, jump: 2 }] });
    assert.equal(inputEl.focused, true);
    assert.equal(listEl.scrollTop, 100, "focus() revealed scroll back to 100");
    assert.equal(ctrl.getState().needsVerify, true, "same-patch jump+focus() MUST retain needsVerify=true");
    adapter.dispose();
  }

  // Case F: Scaled list (> AM_WEB_MAX_SENTINEL_PX) falls back to Mode 1!
  {
    const { doc, win } = makeMockDom();
    const el = doc.createElement("div");
    const headerEl = doc.createElement("div");
    const ctrl = createMode2ScrollController({
      el, headerEl, win, expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 100000000,
      contentHeightPx: AM_WEB_MAX_SENTINEL_PX + 100, raf: raf.raf, cancelRaf: raf.cancelRaf
    });
    assert.equal(ctrl.getState().scaled, true);
    const ev = { type: "wheel", deltaY: 40 };
    el.dispatchEvent(ev);
    assert.equal(ev.defaultPrevented, false, "scaled list must NOT preventDefault (Mode 1 fallback)");
    el.scrollTop = 30;
    el.dispatchEvent({ type: "scroll" });
    assert.equal(ctrl.getState().headerOffsetQ4, 30 * 16, "Mode 1 collapse-from-scroll-y updates header offset");
    assert.equal(headerEl.style.getPropertyValue("--tk-header-offset"), "-30px");
    ctrl.dispose();
  }
});

// 12. Cached HTTPS image mount through rec.publish() (pre-present isConnected === false)
await test("12. Cached HTTPS image mount through rec.publish() succeeds after present() connects root", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  let blobCount = 0;
  let fetchCount = 0;
  const mockURL = {
    createObjectURL: (b) => `blob:cache/${++blobCount}:${b.tag}`,
    revokeObjectURL: () => {}
  };
  const mockFetch = async () => {
    fetchCount++;
    return { ok: true, blob: async () => ({ tag: "CACHED" }) };
  };
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, fetch: mockFetch, URL: mockURL,
    allowedImageHosts: ["cdn.example.com"]
  });

  // Prime cache via connected img1
  const img1 = doc.createElement("img");
  host.mount.appendChild(img1);
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/cached.png" } }, { el: img1 });
  await flushMicrotasks();
  assert.equal(fetchCount, 1);
  assert.equal(img1.src, "blob:cache/1:CACHED");

  // Publish a fresh root containing node 2 pointing to the cached URL:
  // during rec.apply(), node 2 has isConnected === false until rec.present() attaches it!
  const sh = {
    root: 2,
    stack: [],
    nodes: new Map([
      [2, { id: 2, kind: 7, parent: 0, children: [], p: {}, s: { 106: "https://cdn.example.com/cached.png" }, b: {}, f: [0, 0, 1600, 1600] }]
    ])
  };
  host.rec.publish({ patch: { reset: true }, sh, td: new Set([2]), cr: new Set([2]), st: new Set([0]), sc: [] });
  await flushMicrotasks();
  const img2 = host.rec.els.get(2).el;
  assert.equal(img2.isConnected, true);
  assert.equal(fetchCount, 1, "must hit blob cache without re-fetching");
  assert.equal(img2.src, "blob:cache/2:CACHED", "cached HTTPS image must mount after present() connects node");
  adapter.dispose();
});

// 13. Read-only SVGElement.className enforcement & unknown-icon fallback ARIA preserved after rec.apply()
await test("13. SVGElement read-only className enforced & unknown-icon fallback ARIA preserved after rec.apply()", async () => {
  const { doc, win } = makeMockDom();
  const svgTest = doc.createElementNS("http://www.w3.org/2000/svg", "svg");
  assert.throws(() => { svgTest.className = "tk-icon"; }, TypeError, "SVGElement.className must be getter-only in strict mode");

  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win });
  const imgEl = doc.createElement("img");
  host.mount.appendChild(imgEl);
  const recEntry = { el: imgEl, box: imgEl };
  host.rec.els.set(77, recEntry);
  host.rec.apply({ id: 77, kind: 7, p: {}, s: { 102: "icon:unknown_glyph" }, b: {}, f: [0, 0, 320, 320] }, null, true, []);
  assert.equal(recEntry.el.localName, "svg");
  assert.equal(recEntry.el.getAttribute("class"), "tk-icon");
  assert.equal(recEntry.el.dataset.tkIconFallback, "1");
  assert.equal(recEntry.el.getAttribute("role"), "img", "rec.apply post-hook must restore fallback role=img");
  assert.equal(recEntry.el.getAttribute("aria-label"), "unknown_glyph", "rec.apply post-hook must restore fallback aria-label");
  adapter.dispose();
});

// 14. Image URI priority (icon:* placeholder + bundle:// / https://) & encoded dot-segment (%2e%2e) rejection
await test("14. Image URI priority over icon:* placeholder, async failure fallback, and encoded %2e%2e rejection", async () => {
  const { doc, win } = makeMockDom();
  const fetchCalls = [];
  const mockFetch = (url) => {
    fetchCalls.push(url);
    return Promise.reject(new Error("404"));
  };
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, fetch: mockFetch, bundleBaseUrl: "/assets/",
    allowedImageHosts: ["cdn.example.com"]
  });

  // Showcase case: s[102]="icon:sparkles" placeholder AND s[106]="bundle://card_0" -> loads bundle://card_0!
  const img = doc.createElement("img");
  host.mount.appendChild(img);
  const r = { el: img, box: img };
  const el = host.mount.amHook({ id: 10, kind: 7, p: {}, s: { 102: "icon:sparkles", 106: "bundle://card_0" } }, r);
  assert.equal(el.localName, "img", "valid AM_PROP_IMAGE_URI must take priority over icon:* placeholder");
  assert.equal(el.src, "/assets/card_0.png");

  // Encoded dot segments & dot segments MUST be rejected BEFORE calling fetch
  for (const bad of [
    "https://cdn.example.com/%2e%2e/secret.png",
    "https://cdn.example.com/%2E%2E/secret.png",
    "https://cdn.example.com/%2e/a.png",
    "https://cdn.example.com/./a.png",
    "https://cdn.example.com/."
  ]) {
    host.mount.amHook({ id: 11, kind: 7, p: {}, s: { 106: bad } }, { el: doc.createElement("img") });
  }
  assert.equal(fetchCalls.length, 0, "encoded dot-segment URLs must never reach fetch");

  // Allowlisted HTTPS image with icon:* placeholder that fails fetch -> swaps to icon fallback
  const img2 = doc.createElement("img");
  host.mount.appendChild(img2);
  const r2 = { el: img2, box: img2 };
  host.mount.amHook({ id: 12, kind: 7, p: {}, s: { 102: "icon:sparkles", 106: "https://cdn.example.com/missing.png" } }, r2);
  assert.equal(fetchCalls.length, 1);
  await flushMicrotasks();
  assert.equal(r2.el.localName, "svg", "failed HTTPS load with icon:* placeholder must render icon fallback");
  assert.equal(r2.el.dataset.tkIcon, "sparkles");
  adapter.dispose();
});

// 15. Canonical forms.aln picker schema ("options"/"selected"), malformed fallback, & non-empty secure_store val
await test("15. Canonical forms.aln picker schema (options/selected), malformed fallback, and empty secure_store val rejection", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win, allowedServices: ["touch_kit.secure_store"] });

  // Empty val rejected with -26 on secure_store "set"
  const emptyRes = await adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k1","val":""}', null);
  assert.equal(emptyRes.status, -26, "secure_store set must require non-empty val (1..2048 B)");
  assert.equal(adapter.vault.size(), 0);

  // Real forms.aln picker config ("options" + "selected")
  const pickerFactory = host.registry.view("touch_kit.picker");
  const emitted = [];
  const ac = new AbortController();
  const pk = pickerFactory.create("touch_kit.picker", { signal: ac.signal, emitEvent: (...a) => emitted.push(a) });
  pk.updateConfig(JSON.stringify({ bind_id: 41, seq: 1, selected: 1, options: ["Alpha", "Beta", "Gamma"] }));
  assert.equal(pk.el.children.length, 3);
  assert.equal(pk.el.children[0].textContent, "Alpha");
  assert.equal(pk.el.children[1].value, "1");
  assert.equal(pk.el.selectedIndex, 1);
  assert.equal(pk.el.value, "1");

  // User picks index 2 ("Gamma") -> emits (2, 2, 0, "Gamma")
  pk.el.selectedIndex = 2;
  pk.el.dispatchEvent({ type: "change" });
  assert.equal(emitted.length, 1);
  assert.equal(emitted[0][0], 2);
  assert.equal(emitted[0][1], 2);
  assert.equal(emitted[0][3], "Gamma");

  // Missing/malformed options triggers per-instance fallback sentinel (-1, TK_CAP_PICKER) WITHOUT clearing global mask!
  emitted.length = 0;
  pk.updateConfig(JSON.stringify({ bind_id: 42, seq: 2, selected: 0 }));
  await flushMicrotasks();
  assert.equal(emitted.length, 1);
  assert.equal(emitted[0][0], -1);
  assert.equal(emitted[0][1], TK_CAP_PICKER);
  assert.equal(adapter.getNativeMask() & TK_CAP_PICKER, TK_CAP_PICKER, "bad config must NOT clear global mask");
  pk.destroy();
  adapter.dispose();
});

// 16. Terminal dispose() during paused beforeNativeExec, invalidateInstance() queue purge, fail-closed origin pop
await test("16. Terminal dispose() during paused vault write, invalidateInstance() queue purge, and fail-closed origin pop", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  let releaseWrite1, releaseWrite2;
  let calls = 0;
  const adapter = installTouchKitWebAdapter(host, {
    doc, win,
    allowedServices: ["touch_kit.secure_store"],
    beforeNativeExec: () => new Promise((r) => { if (++calls === 1) releaseWrite1 = r; else releaseWrite2 = r; })
  });

  // invalidateInstance() purges queued timer (8) and native-result (9) records on host.queue
  host.queue.push(
    { kind: 1, arg0: 16 },
    { kind: 8, arg1: 99, arg3: 1 },
    { kind: 9, arg1: 100, arg2: 0, arg3: 1, str: "old" }
  );
  adapter.invalidateInstance();
  assert.deepEqual(host.queue.map((x) => x.kind), [1], "invalidateInstance must purge queued timer/result records");

  // Origin-checked pop fails closed when layer has NO data-am-screen-id
  const bareLayer = doc.createElement("div");
  bareLayer.dataset.amScrim = "1";
  host.mount.appendChild(bareLayer);
  host.rec.layers = [bareLayer];
  host.rec.committed.stack = [{ screen: 55, root: 1, pres: 2, title: "Bare" }];
  const popTurns = [];
  host.onTurn = (recs) => { for (const r of recs) if (r.kind === 7) popTurns.push(r); };
  bareLayer.dispatchEvent({ type: "click" });
  bareLayer.dispatchEvent({ type: "keydown", key: "Escape" });
  assert.equal(popTurns.length, 0, "pop without data-am-screen-id must fail closed, never inventing currentTop");

  // Pause two vault writes at beforeNativeExec (one via host.dispatch, one via dispatchGatedNative), dispose, then release!
  host.fifo.push({ decoded: { codeEpoch: 1, effects: [{ id: 1, kind: 6, payload: 'touch_kit.secure_store\n{"op":"set","key":"k1","val":"secret"}' }] } });
  host.dispatch(null);
  const directPromise = adapter.dispatchGatedNative('touch_kit.secure_store\n{"op":"set","key":"k2","val":"secret2"}', null);
  adapter.dispose();
  assert.equal(adapter.isDisposed(), true);
  releaseWrite1();
  releaseWrite2();
  const directRes = await directPromise;
  await flushMicrotasks();
  assert.equal(adapter.vault.size(), 0, "disposed vault must NEVER be repopulated by in-flight writes");
  assert.equal(host.completions.length, 0, "disposed host.dispatch must emit zero completions");
  assert.equal(directRes.status, -25, "paused dispatchGatedNative after dispose must reject with -25");
});

// 17. O(log n) single heap-head timer wakeup across 256 timers (mixed reverse deadlines + equal-deadline FIFO)
await test("17. O(log n) single heap-head wakeup timer across 256 timers keeps handle count <= 1 and preserves exact (due, seq) order", async () => {
  const { doc, win } = makeMockDom();
  const timers = makeManualTimers();
  let fakeNow = 1000;
  const host = makeMockHost({ doc, win, nav: {} });
  host.now = () => fakeNow;
  const adapter = installTouchKitWebAdapter(host, { doc, win, timers, now: () => fakeNow });

  // Schedule 256 timers: 64 groups of 4 equal-duration timers in descending deadline order
  const expected = [];
  let maxHandles = 0;
  for (let i = 1; i <= 256; i++) {
    const ms = (64 - Math.floor((i - 1) / 4)) * 10; // 640ms down to 10ms
    host.effects[1](String(ms), { id: i, codeEpoch: 1 });
    maxHandles = Math.max(maxHandles, timers.size());
    expected.push({ id: i, due: fakeNow + ms, seq: i });
  }
  expected.sort((a, b) => (a.due !== b.due ? a.due - b.due : a.seq - b.seq));
  assert.equal(maxHandles, 1, "active wakeup timer handle count must stay <= 1 across all 256 timers");
  assert.equal(timers.size(), 1);

  // Fire each scheduled single head wakeup in turn across all 64 distinct deadlines
  let wakeups = 0;
  while (timers.size() > 0) {
    assert.equal(timers.size(), 1, "at most 1 wakeup handle may be active at any time");
    timers.fireId(timers.ids()[0]);
    wakeups++;
  }
  assert.equal(wakeups, 64, "exactly 64 wakeups for 64 distinct deadlines");
  assert.equal(host.queue.length, 256);
  assert.deepEqual(host.queue.map((e) => e.arg1), expected.map((e) => e.id));
  assert.equal(timers.size(), 0, "zero handles left after draining all 256 timers");

  // Scheduling timers then invalidateInstance() / dispose() cancels the single active handle immediately
  host.effects[1]("500", { id: 300, codeEpoch: 1 });
  host.effects[1]("100", { id: 301, codeEpoch: 1 });
  assert.equal(timers.size(), 1);
  adapter.invalidateInstance();
  assert.equal(timers.size(), 0, "invalidateInstance must clear active head timer handle");
  host.effects[1]("250", { id: 302, codeEpoch: 1 });
  assert.equal(timers.size(), 1);
  adapter.dispose();
  assert.equal(timers.size(), 0, "dispose must clear active head timer handle");
});

// 18. Auto-bound Mode 2 controller (when opt-in scrollFactory passed) + retained-list lw.restore commit sync
await test("18. Mode 2 auto-binds chrome:nav + lazy list with opt-in scrollFactory and syncs retained-list lw.restore", async () => {
  const { doc, win } = makeMockDom({ dpr: 1 });
  const raf = makeManualRaf();
  win.requestAnimationFrame = raf.raf;
  win.cancelAnimationFrame = raf.cancelRaf;
  const host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf });
  const adapter = installTouchKitWebAdapter(host, { doc, win, scrollFactory: createMode2ScrollController });

  // Publish root container (1) with chrome:nav header (2) and kind=9 lazy list (3)
  const lw0 = { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 };
  const sh = {
    root: 1,
    stack: [],
    nodes: new Map([
      [1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }],
      [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 960] }],
      [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 960, 6240, 11840], lw: lw0 }]
    ])
  };
  host.rec.publish({ patch: { reset: true }, sh, td: new Set([1, 2, 3]), cr: new Set([1, 2, 3]), st: new Set([0, 1]), sc: [] });

  const listRec = host.rec.els.get(3);
  const ctrl = adapter.getMode2(listRec.el);
  assert.ok(ctrl, "Mode 2 controller must auto-bind when scrollFactory + chrome:nav + lazy list mount");

  // Simulate real Reconciler.onScroll -> Coalescer -> retained-list listWindow (fresh=false) commit
  // WITHOUT ever calling ctrl.setCommittedScroll() manually!
  host.onTurn = (recs) => {
    for (const r of recs) {
      if (r.kind === 6 && r.target === 3) {
        host.rec.listWindow({ list: 1, scrollGen: 1, jump: 0, restore: r.arg0, contentH: 32000, origin: 0 }, listRec, false);
      }
    }
  };
  listRec.el.scrollTop = 101;
  listRec.el.dispatchEvent({ type: "scroll" });
  raf.flushFrame(); // flushes Coalescer -> onTurn -> retained-list listWindow(restore=101*16)
  raf.flushFrame(); // runs idle verifier
  assert.equal(listRec.el.scrollTop, 101, "retained-list lw.restore commit must sync Mode 2 and NEVER snap back to 0");
  assert.equal(ctrl.getState().needsVerify, false);
  assert.equal(ctrl.getState().committedFeedQ4, 101 * 16);
  adapter.dispose();
});

// 19. AUD-SOL-R1-2 (prop 107 fallback without prop 102) + AUD-SOL-R2-1 (removed/invalid prop 106 cancels in-flight blob:stale)
await test("19. Prop 107 failed HTTPS fallback without prop 102 & removed/invalid prop 106 canceling in-flight blob:stale", async () => {
  const { doc, win } = makeMockDom();
  const pending = new Map();
  let blobId = 0;
  const revoked = [];
  const mockURL = {
    createObjectURL: (b) => `blob:${b.tag}:${++blobId}`,
    revokeObjectURL: (u) => { revoked.push(u); }
  };
  const mockFetch = (url) => new Promise((resolve, reject) => { pending.set(url, { resolve, reject }); });
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, fetch: mockFetch, URL: mockURL,
    allowedImageHosts: ["cdn.example.com"]
  });

  // Case A: MIR-Mob builder output sets prop 106 + 107 WITHOUT prop 102 -> failed HTTPS renders prop 107 icon!
  const img1 = doc.createElement("img");
  host.mount.appendChild(img1);
  const r1 = { el: img1, box: img1 };
  host.mount.amHook({ id: 1, kind: 7, p: {}, s: { 106: "https://cdn.example.com/miss.png", 107: "icon:camera" } }, r1);
  pending.get("https://cdn.example.com/miss.png").resolve({ ok: false });
  await flushMicrotasks();
  assert.equal(r1.el.localName, "svg", "failed HTTPS load with prop 107 and no prop 102 must show fallback SVG");
  assert.equal(r1.el.dataset.tkIcon, "camera");

  // Case B: Failed HTTPS with NEITHER prop 107 nor prop 102 -> falls back to default icon:sparkles!
  const img2 = doc.createElement("img");
  host.mount.appendChild(img2);
  const r2 = { el: img2, box: img2 };
  host.mount.amHook({ id: 2, kind: 7, p: {}, s: { 106: "https://cdn.example.com/miss2.png" } }, r2);
  pending.get("https://cdn.example.com/miss2.png").reject(new Error("net"));
  await flushMicrotasks();
  assert.equal(r2.el.localName, "svg", "failed HTTPS load with neither 107 nor 102 must show default sparkles icon");
  assert.equal(r2.el.dataset.tkIcon, "sparkles");

  // Case C: In-flight HTTPS fetch when prop 106 is REMOVED -> tkSG incremented, late resolve CANNOT paint blob:stale!
  const img3 = doc.createElement("img");
  host.mount.appendChild(img3);
  const r3 = { el: img3, box: img3 };
  host.mount.amHook({ id: 3, kind: 7, p: {}, s: { 106: "https://cdn.example.com/slow.png" } }, r3);
  // Remove prop 106 completely before fetch resolves
  host.mount.amHook({ id: 3, kind: 7, p: {}, s: {} }, r3);
  pending.get("https://cdn.example.com/slow.png").resolve({ ok: true, blob: async () => ({ tag: "stale" }) });
  await flushMicrotasks();
  assert.equal(img3.src, undefined, "in-flight fetch MUST NOT repaint blob:stale after prop 106 is removed");
  assert.equal(blobId, 0, "canceled in-flight fetch must not even createObjectURL");

  // Case D: In-flight HTTPS fetch when prop 106 becomes INVALID -> late resolve CANNOT paint blob:stale, fallback icon stays!
  const img4 = doc.createElement("img");
  host.mount.appendChild(img4);
  const r4 = { el: img4, box: img4 };
  host.mount.amHook({ id: 4, kind: 7, p: {}, s: { 106: "https://cdn.example.com/slow2.png", 107: "icon:pin" } }, r4);
  host.mount.amHook({ id: 4, kind: 7, p: {}, s: { 106: "https://evil.example.org/x.png", 107: "icon:pin" } }, r4);
  assert.equal(r4.el.localName, "svg");
  assert.equal(r4.el.dataset.tkIcon, "pin");
  pending.get("https://cdn.example.com/slow2.png").resolve({ ok: true, blob: async () => ({ tag: "stale2" }) });
  await flushMicrotasks();
  assert.equal(img4.src, undefined, "in-flight fetch MUST NOT repaint after prop 106 becomes invalid");
  assert.equal(r4.el.localName, "svg");
  assert.equal(r4.el.dataset.tkIcon, "pin");
  adapter.dispose();
});

// 20. AUD-SOL-R2-2 (duplicate picker labels) + AUD-OPUS-R2-4 (per-instance bad-config fallback preserving global mask)
await test("20. Picker duplicate labels select exact index 1 & per-instance bad-config fallback preserves global mask", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win });

  const pickerFactory = host.registry.view("touch_kit.picker");
  const emittedA = [], emittedB = [];
  const ac = new AbortController();
  const pkA = pickerFactory.create("touch_kit.picker", { signal: ac.signal, emitEvent: (...a) => emittedA.push(a) });
  const pkB = pickerFactory.create("touch_kit.picker", { signal: ac.signal, emitEvent: (...a) => emittedB.push(a) });

  // Duplicate labels ["Same", "Same", "Other"] with selected: 1 MUST select index 1 (NOT index 0!)
  pkA.updateConfig(JSON.stringify({ bind_id: 10, selected: 1, options: ["Same", "Same", "Other"] }));
  assert.equal(pkA.el.children.length, 3);
  assert.deepEqual(pkA.el.children.map((o) => o.value), ["0", "1", "2"]);
  assert.equal(pkA.el.selectedIndex, 1, "selected: 1 on duplicate labels must stay index 1");
  assert.equal(pkA.el.value, "1");
  pkA.el.dispatchEvent({ type: "change" });
  assert.equal(emittedA.length, 1);
  assert.deepEqual(emittedA[0].slice(0, 4), [2, 1, 0, "Same"]);

  // Bad config on pkA degrades ONLY pkA locally; global mask stays intact and sibling pkB works!
  emittedA.length = 0;
  pkA.updateConfig(JSON.stringify({ bind_id: 11, selected: 0, options: [] }));
  await flushMicrotasks();
  assert.equal(pkA.el.dataset.tkFallback, String(TK_CAP_PICKER));
  assert.deepEqual(emittedA[0].slice(0, 4), [-1, TK_CAP_PICKER, 0, ""]);
  assert.equal(adapter.getNativeMask(), TK_CAP_SLIDER | TK_CAP_PICKER, "global mask must remain intact on bad config");

  pkB.updateConfig(JSON.stringify({ bind_id: 20, selected: 2, options: ["Same", "Same", "Other"] }));
  assert.equal(pkB.el.selectedIndex, 2);
  pkB.el.dispatchEvent({ type: "change" });
  assert.deepEqual(emittedB[0].slice(0, 4), [2, 2, 0, "Other"]);

  // pkA recovers cleanly on next valid config
  pkA.updateConfig(JSON.stringify({ bind_id: 12, selected: 0, options: ["Recovered"] }));
  assert.equal(pkA.el.dataset.tkFallback, undefined);
  assert.equal(pkA.el.selectedIndex, 0);

  pkA.destroy();
  pkB.destroy();
  adapter.dispose();
});

// 21. AUD-SOL-R2-3 + AUD-SOL-R1-19: Incremental Mode 2 tracking (zero full-tree scan), manual header rebind, manual drop disposal
await test("21. Incremental Mode 2 tracking (0 full-tree scans), manual controller live header rebinding & drop disposal", async () => {
  const { doc, win } = makeMockDom({ dpr: 1 });
  const raf = makeManualRaf();
  win.requestAnimationFrame = raf.raf;
  win.cancelAnimationFrame = raf.cancelRaf;
  const host = makeMockHost({ doc, win, nav: {}, rafCtrl: raf });
  const adapter = installTouchKitWebAdapter(host, { doc, win });

  // Publish initial Feed tree with list node 3 BEFORE chrome:nav (node 2) mounts!
  const sh1 = {
    root: 1,
    stack: [],
    nodes: new Map([
      [1, { id: 1, kind: 1, parent: 0, children: [3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }],
      [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 0, 6240, 12800], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]
    ])
  };
  host.rec.publish({ patch: { reset: true }, sh: sh1, td: new Set([1, 3]), cr: new Set([1, 3]), st: new Set([0, 1]), sc: [] });

  // Register manual controller pointing initially at host.mount (#app) BEFORE chrome:nav mounts!
  const listEl = host.rec.els.get(3).el;
  let disposedCount = 0;
  const rawCtrl = createMode2ScrollController({
    el: listEl, headerEl: host.mount, host, win, listNodeId: 3, listId: 1,
    expandedHQ4: 960, collapsedHQ4: 0, maxFeedScrollQ4: 16000, contentHeightPx: 2000,
    raf: raf.raf, cancelRaf: raf.cancelRaf
  });
  const origDispose = rawCtrl.dispose.bind(rawCtrl);
  rawCtrl.dispose = () => { disposedCount++; origDispose(); };
  adapter.registerMode2(listEl, rawCtrl);

  // Now mount chrome:nav header (node 2) -> adapter MUST rebind manual controller's headerEl to live chrome:nav!
  const sh2 = {
    root: 1,
    stack: [],
    nodes: new Map([
      [1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }],
      [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 1152] }],
      [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 1152, 6240, 11648], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]
    ])
  };
  host.rec.publish({ patch: { reset: false }, sh: sh2, td: new Set([2]), cr: new Set([2]), st: new Set([1]), sc: [] });
  const navEl = host.rec.els.get(2).el;

  // Send 15px Mode 2 scroll delta -> --tk-header-offset MUST land on chrome:nav, NEVER on host.mount (#app)!
  rawCtrl.ingest(15);
  raf.flushFrame();
  assert.equal(navEl.style.getPropertyValue("--tk-header-offset"), "-15px", "--tk-header-offset must land on live chrome:nav");
  assert.equal(host.mount.style.getPropertyValue("--tk-header-offset"), "", "#app must NEVER receive --tk-header-offset");

  // Verify ZERO full-tree scan of rec.committed.nodes on unrelated publish!
  const sh3 = {
    root: 1,
    stack: [],
    nodes: new Map([
      ...sh2.nodes,
      [4, { id: 4, kind: 4, parent: 1, children: [], p: {}, s: { 100: "tick" }, b: {}, f: [0, 0, 640, 320] }]
    ])
  };
  let committedIterCalls = 0;
  for (const mp of [host.rec.committed.nodes, sh3.nodes]) {
    const origIter = mp[Symbol.iterator].bind(mp);
    mp[Symbol.iterator] = function () { committedIterCalls++; return origIter(); };
  }
  host.rec.publish({ patch: { reset: false }, sh: sh3, td: new Set([4]), cr: new Set([4]), st: new Set([1]), sc: [] });
  assert.equal(committedIterCalls, 0, "publish must track Mode 2 incrementally with ZERO full-tree scan of rec.committed.nodes");

  // Switch Feed -> Gallery (drops list node 3) -> manually registered controller MUST be disposed & evicted!
  const shGallery = {
    root: 1,
    stack: [],
    nodes: new Map([
      [1, { id: 1, kind: 1, parent: 0, children: [2], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }],
      [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 1152] }]
    ])
  };
  host.rec.publish({ patch: { reset: true }, sh: shGallery, td: new Set([1, 2]), cr: new Set([1, 2]), st: new Set([0, 1]), sc: [] });
  assert.equal(disposedCount, 1, "manual Mode 2 controller must be disposed on rec.drop()");
  assert.equal(adapter.getMode2(listEl), null, "dropped manual controller must be removed from mode2 map");
  adapter.dispose();
});

// 22. AUD-SOL-R1-13: Image URI %00..%1f, %7f, %80..%ff, %2f/%2e/%5c and xn-- A-label host parity with kernel.aln and tk_media.aln
await test("22. Image URI parity rejects %00..%1f, %7f, %80..%ff, %2f/%2e/%5c, xn-- A-labels and admits %20", async () => {
  const allowed = new Set(["cdn.example.com", "xn--a.example", "xn--bcher-kva.example", "sub.xn--bcher-kva.example"]);
  assert.equal(isSafeImageHttpsUrl("https://cdn.example.com/photos/hero_01.png", allowed), true);
  assert.equal(isSafeImageHttpsUrl("https://cdn.example.com/a%20b.png", allowed), true, "%20 must remain valid");
  for (const bad of [
    "https://cdn.example.com/a%00b.png",
    "https://cdn.example.com/a%1fb.png",
    "https://cdn.example.com/a%1Fb.png",
    "https://cdn.example.com/a%7fb.png",
    "https://cdn.example.com/a%7Fb.png",
    "https://cdn.example.com/a%80b.png",
    "https://cdn.example.com/a%c3%a9.png",
    "https://cdn.example.com/%2f.png",
    "https://cdn.example.com/%2F.png",
    "https://cdn.example.com/a%2eb.png",
    "https://cdn.example.com/a%2Eb.png",
    "https://cdn.example.com/%5cfoo.png",
    "https://cdn.example.com/%5Cfoo.png",
    "https://cdn.example.com/a..b.png",
    "https://cdn.example.com/../x.png",
    "https://xn--a.example/a%20b.png",
    "https://xn--bcher-kva.example/a%20b.png",
    "https://sub.xn--bcher-kva.example/a%20b.png"
  ]) {
    assert.equal(isSafeImageHttpsUrl(bad, allowed), false, `must reject ${bad}`);
    assert.equal(isSafeImageHttpsUrl(bad, null, null), false, `must reject ${bad} without URLCtor`);
  }

  const { doc, win } = makeMockDom();
  let fetches = 0;
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, fetch: () => { fetches++; return Promise.resolve({ ok: true }); },
    allowedImageHosts: ["cdn.example.com", "xn--a.example", "xn--bcher-kva.example"]
  });
  for (const bad of [
    "https://cdn.example.com/a%00b.png",
    "https://cdn.example.com/a%1fb.png",
    "https://cdn.example.com/a%7fb.png",
    "https://cdn.example.com/%2f.png",
    "https://cdn.example.com/a%2eb.png",
    "https://cdn.example.com/%5c.png",
    "https://xn--a.example/a%20b.png",
    "https://xn--bcher-kva.example/a%20b.png"
  ]) {
    const r = { el: doc.createElement("img") };
    host.mount.amHook({ id: 5, kind: 7, p: {}, s: { 106: bad, 107: "icon:sparkles" } }, r);
    assert.equal(r.el.localName, "svg", `rejected URI ${bad} must render fallback icon`);
  }
  assert.equal(fetches, 0, "rejected encoded-control/separator/dot/xn-- URIs must never call fetch");
  adapter.dispose();
});

// 23. AUD-SOL-R1-17: touch_kit_scroll.mjs is truly opt-in (zero static import in touch_kit_web.mjs)
await test("23. touch_kit_scroll.mjs is truly opt-in with zero static import in touch_kit_web.mjs", async () => {
  const src = fs.readFileSync(new URL("../../ext/touch_kit/web/touch_kit_web.mjs", import.meta.url), "utf8");
  assert.equal(src.includes("touch_kit_scroll.mjs"), false, "touch_kit_web.mjs must NOT statically import touch_kit_scroll.mjs");

  // Without opts.scrollFactory, mounting chrome:nav + kind=9 lazy list does NOT auto-create a Mode 2 controller
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win });
  const sh = {
    root: 1,
    stack: [],
    nodes: new Map([
      [1, { id: 1, kind: 1, parent: 0, children: [2, 3], p: {}, s: { 104: "chrome:root" }, b: {}, f: [0, 0, 6240, 12800] }],
      [2, { id: 2, kind: 1, parent: 1, children: [], p: {}, s: { 104: "chrome:nav" }, b: {}, f: [0, 0, 6240, 960] }],
      [3, { id: 3, kind: 9, parent: 1, children: [], p: {}, s: {}, b: {}, f: [0, 960, 6240, 11840], lw: { list: 1, scrollGen: 1, jump: 0, restore: 0, contentH: 32000, origin: 0 } }]
    ])
  };
  host.rec.publish({ patch: { reset: true }, sh, td: new Set([1, 2, 3]), cr: new Set([1, 2, 3]), st: new Set([0, 1]), sc: [] });
  assert.equal(adapter.getMode2(host.rec.els.get(3).el), null, "without scrollFactory, Mode 2 must stay opt-in (null)");
  adapter.dispose();
});

// 24. AUD-SOL-R1-2: Unified image fallback (107 > 102 on invalid URI, corrupt 200 OK img error + blob revoke, live prop 107/103 update during pending fetch)
await test("24. Unified image fallback: 107 > 102 on invalid URI, corrupt 200 OK decode error + blob revoke, live prop 107 update during pending fetch", async () => {
  const { doc, win } = makeMockDom();
  const pending = new Map();
  let blobId = 0;
  const revoked = [];
  const mockURL = {
    createObjectURL: (b) => `blob:img/${++blobId}:${b.tag}`,
    revokeObjectURL: (u) => { revoked.push(u); }
  };
  const mockFetch = (url) => new Promise((resolve, reject) => { pending.set(url, { resolve, reject }); });
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, {
    doc, win, fetch: mockFetch, URL: mockURL,
    allowedImageHosts: ["cdn.example.com"]
  });

  // (a) Invalid/rejected HTTPS URI with 107="icon:pin" and 102="icon:camera" MUST render "pin" (107 > 102)!
  const imgA = doc.createElement("img");
  host.mount.appendChild(imgA);
  const rA = { el: imgA, box: imgA };
  host.mount.amHook({
    id: 101, kind: 7, p: {},
    s: { 106: "https://evil.example.org/x.png", 107: "icon:pin", 102: "icon:camera", 103: "Pin photo" }
  }, rA);
  assert.equal(rA.el.localName, "svg", "invalid HTTPS URI must render SVG placeholder");
  assert.equal(rA.el.dataset.tkIcon, "pin", "prop 107 must take priority over prop 102 on invalid HTTPS URI");
  assert.equal(rA.el.getAttribute("aria-label"), "Pin photo");

  // (b) 200 OK corrupt image bytes triggering <img> error event MUST revoke blob URL and render placeholder!
  const imgB = doc.createElement("img");
  host.mount.appendChild(imgB);
  const rB = { el: imgB, box: imgB };
  host.mount.amHook({
    id: 102, kind: 7, p: {},
    s: { 106: "https://cdn.example.com/corrupt.png", 107: "icon:pin", 102: "icon:camera", 103: "Broken shot" }
  }, rB);
  pending.get("https://cdn.example.com/corrupt.png").resolve({ ok: true, blob: async () => ({ tag: "corrupt" }) });
  await flushMicrotasks();
  assert.equal(rB.el, imgB);
  assert.equal(imgB.src, "blob:img/1:corrupt");
  // Browser image decode fails -> dispatches "error" event on <img>
  imgB.dispatchEvent({ type: "error" });
  assert.ok(revoked.includes("blob:img/1:corrupt"), "img error event must revoke active blob URL");
  assert.equal(rB.el.localName, "svg", "corrupt 200 OK image decode error must swap to placeholder SVG");
  assert.equal(rB.el.dataset.tkIcon, "pin");
  assert.equal(rB.el.getAttribute("aria-label"), "Broken shot");

  // (c) Updating prop 107 from icon:camera -> icon:pin (and label 103) while same HTTPS URI is pending, then failing fetch -> renders "pin" (not stale "camera")!
  const imgC = doc.createElement("img");
  host.mount.appendChild(imgC);
  const rC = { el: imgC, box: imgC };
  host.mount.amHook({
    id: 103, kind: 7, p: {},
    s: { 106: "https://cdn.example.com/pending.png", 107: "icon:camera", 103: "Old label" }
  }, rC);
  // Commit updated props (same URI, new placeholder 107="icon:pin" and label 103="New label") while fetch is still pending
  host.mount.amHook({
    id: 103, kind: 7, p: {},
    s: { 106: "https://cdn.example.com/pending.png", 107: "icon:pin", 103: "New label" }
  }, rC);
  pending.get("https://cdn.example.com/pending.png").reject(new Error("network fail"));
  await flushMicrotasks();
  assert.equal(rC.el.localName, "svg");
  assert.equal(rC.el.dataset.tkIcon, "pin", "async failure must read CURRENT prop 107 (pin), not stale camera");
  assert.equal(rC.el.getAttribute("aria-label"), "New label", "async failure must read CURRENT label 103");
  adapter.dispose();
});

// 25. AUD-SOL-R3-1: Repaired Web picker must NOT emit stale config failure (same-binding repair & binding-ID reuse)
await test("25. Repaired Web picker suppresses stale config failure on same-binding repair and binding-ID reuse", async () => {
  const { doc, win } = makeMockDom();
  const host = makeMockHost({ doc, win, nav: {} });
  const adapter = installTouchKitWebAdapter(host, { doc, win });
  const pickerFactory = host.registry.view("touch_kit.picker");
  const emitted = [];
  const ac = new AbortController();
  const pk = pickerFactory.create("touch_kit.picker", { signal: ac.signal, emitEvent: (...a) => emitted.push(a) });

  // (a) Same-binding repair: invalid options: [] followed immediately by valid options: ["Works"] with same bind_id=41 before microtasks drain
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] }));
  assert.equal(pk.el.dataset.tkFallback, String(TK_CAP_PICKER));
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: ["Works"] }));
  assert.equal(pk.el.dataset.tkFallback, undefined, "repaired picker must clear data-tk-fallback");
  assert.equal(pk.el.children.length, 1);
  assert.equal(pk.el.children[0].textContent, "Works");
  await flushMicrotasks();
  assert.equal(emitted.length, 0, "repaired picker with same bind_id must emit ZERO stale fallback events");

  // (b1) Binding-ID reuse repair: 41 (bad) -> 42 (good) -> 41 (good) before microtasks drain -> ZERO fallback events
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] }));
  pk.updateConfig(JSON.stringify({ bind_id: 42, selected: 0, options: ["Temp"] }));
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: ["Reused"] }));
  await flushMicrotasks();
  assert.equal(emitted.length, 0, "binding-ID reuse 41(bad)->42(good)->41(good) must emit ZERO stale fallback events");
  assert.equal(pk.el.dataset.tkFallback, undefined);

  // (b2) Binding-ID reuse re-fail: 41 (bad) -> 42 (good) -> 41 (bad) before microtasks drain -> EXACTLY ONE fallback event (not 2!)
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] }));
  pk.updateConfig(JSON.stringify({ bind_id: 42, selected: 0, options: ["Temp"] }));
  pk.updateConfig(JSON.stringify({ bind_id: 41, selected: 0, options: [] }));
  await flushMicrotasks();
  assert.equal(emitted.length, 1, "binding-ID reuse 41(bad)->42(good)->41(bad) must drop old failure and emit exactly 1 current fallback");
  assert.deepEqual(emitted[0].slice(0, 4), [-1, TK_CAP_PICKER, 0, ""]);

  pk.destroy();
  adapter.dispose();
});

console.log(`\nALL ${passed} WAVE 4 WEB ADAPTER TEST SUITES PASSED!`);
