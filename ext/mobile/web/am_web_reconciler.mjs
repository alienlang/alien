import { AM, AmInvalid, isKindId, utf8Len, cssTransform } from "./am_web_codec.mjs";
import { EMPTY_LEDGER, ledgerRetain } from "./am_web_gestures.mjs";
import { fontCss, renderPlan } from "./am_web_measure.mjs";

const NATIVE = 12, LAZY = 9, SCROLL = 8, TEXT = 4, FIELD = 6;
const bad = (m) => { throw new AmInvalid(String(m)); };
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export const AM_WEB_MAX_SENTINEL_PX = 4194304;

export class AbortBreaker {
  constructor(now) { this.now = now; this.hits = []; }
  hit() { const t = this.now(); this.hits = this.hits.filter((h) => t - h < 10000).concat(t); return this.hits.length >= 3; }
}

export const emptyShadow = () => ({ nodes: new Map(), root: 0, stack: [] });
const cloneShadow = (sh) => ({ ...sh, stack: sh.stack.slice(),
  nodes: new Map([...sh.nodes].map(([k, n]) => [k, { ...n, children: n.children.slice(), p: { ...n.p }, s: { ...n.s }, b: { ...n.b } }])) });
export function prepare(patch, committed, ledger = EMPTY_LEDGER) {
  const sh = patch.reset ? emptyShadow() : cloneShadow(committed), N = sh.nodes, touched = new Set(), created = new Set();
  const structural = new Set(), scrolls = [], get = (id) => N.get(id) || bad(id);
  const role = (id) => id === sh.root || sh.stack.some((e) => e.root === id);
  for (const o of patch.ops) {
    const n = o.id ? N.get(o.id) : null;
    if (o.op > 7 && !n) bad(o.op);
    switch (o.op) {
      case 1: if (n) bad(1);
        N.set(o.id, { id: o.id, kind: o.kind, parent: 0, children: [], p: {}, s: {}, b: {}, f: null, lw: null });
        created.add(o.id); break;
      case 2: if (o.id && (get(o.id).parent || role(o.id))) bad(2);
        sh.root = o.id; structural.add(0); continue;
      case 3: for (const e of o.entries) if (get(e.root).parent || e.root === sh.root) bad(3);
        sh.stack = o.entries; structural.add(0); continue;
      case 4: case 6: case 7: {
        const p = get(o.parent), c = get(o.child), i = p.children.indexOf(o.child);
        if (o.op === 7) {
          if (c.parent || role(o.child)) bad(7);
          for (let a = p, d = 0; a; a = N.get(a.parent), d++) if (a.id === o.child || d > 256) bad(7);
        } else {
          if (c.parent !== o.parent || i < 0) bad(o.op);
          p.children.splice(i, 1); c.parent = 0;
        }
        if (o.op !== 4) {
          if (o.index > p.children.length) bad(o.op);
          p.children.splice(o.index, 0, o.child); c.parent = o.parent;
        }
        structural.add(o.parent); continue;
      }
      case 5: if (!n || n.children.length || n.parent || role(o.id)) bad(5);
        N.delete(o.id); touched.delete(o.id); continue;
      case 8: n.p[o.prop] = o.val; break;
      case 9: if (o.prop >= 108 && (n.kind !== NATIVE || (o.prop === 108 ? !isKindId(o.str) || (n.s[108] ?? o.str) !== o.str
        : utf8Len(o.str) > 8192 || o.str.includes("\0")))) bad(9);
        n.s[o.prop] = o.str; break;
      case 10: if (o.prop === 108 || (n.kind === FIELD && (o.prop === 100 || o.prop === 13))) bad(10);
        delete n[o.prop >= 100 ? "s" : "p"][o.prop]; break;
      case 11: if (o.ev === 18 && n.kind !== NATIVE) bad(11);
        if (o.handler) n.b[o.ev] = o.handler; else delete n.b[o.ev]; break;
      case 12: n.f = [o.x, o.y, o.w, o.h]; break;
      case 13: if (n.kind !== LAZY || (n.lw && n.lw.list !== o.list) || [...N.values()].some((m) => m !== n && m.lw?.list === o.list)) bad(13);
        n.lw = o; break;
      case 14: case 15: if (o.op === 15 ? !patch.reset || n.kind !== SCROLL : n.kind !== SCROLL && n.kind !== LAZY) bad(o.op);
        scrolls.push(o);
    }
    touched.add(o.id);
  }
  const seen = new Set(), walk = (id, d, lazy) => {
    const m = N.get(id);
    if (!m || seen.has(id) || d > 256 || (m.kind === NATIVE && (m.children.length || lazy))) bad(0);
    seen.add(id);
    m.children.forEach((c) => walk(c, d + 1, lazy || m.kind === LAZY));
  };
  [sh.root, ...sh.stack.map((e) => e.root)].forEach((r) => r && walk(r, 1));
  for (const m of N.values()) if (m.kind === NATIVE && !m.s[108]) bad(108);
  const nextLedger = patch.reset ? EMPTY_LEDGER : ledgerRetain(ledger, (id, k) => !!N.get(id)?.b[k]);
  return { patch, sh, touched, created, structural, scrolls, nextLedger };
}

export const sentinelPx = (q4) => Math.min(q4 / 16, AM_WEB_MAX_SENTINEL_PX);
export const fwdScroll = (log, maxLog, maxPhys) =>
  (maxPhys <= 0 || maxLog <= 0 || log <= 0 ? 0 : log >= maxLog ? maxPhys : clamp((log / maxLog) * maxPhys, 0, maxPhys));
export const invScroll = (phys, maxLog, maxPhys, eps) =>
  (maxPhys <= 0 || maxLog <= 0 || phys <= 0 ? 0 : phys >= maxPhys - eps ? maxLog : clamp(Math.round((phys / maxPhys) * maxLog), 0, maxLog));
export function sheetGeometry(vp, detent) {
  const large = Math.max(0, vp.hQ4 - vp.safeTopQ4 - AM.AM_SHEET_TOP_MARGIN_Q4) / 16;
  return { large, height: detent ? Math.round(large / 2) : large };
}

export class ModalHistory {
  constructor(h, id, count, navPop) { Object.assign(this, { h, id, count, navPop, seq: 0, active: 0, cleanup: false }); }
  st(amModal, amBase, markerSeq) { return { amModal, amBase, hostId: this.id, markerSeq }; }
  mark(fn) { this.active = ++this.seq; this.h[fn](this.st(true, false, this.active), ""); }
  push() {
    const s = this.h.state;
    if (!(s?.amBase && s.hostId === this.id)) this.h.replaceState({ ...s, ...this.st(false, true, 0) }, "");
    this.mark("pushState");
  }
  back() { this.cleanup = true; this.h.back(); }
  resume() {
    const s = this.h.state;
    this.cleanup = false;
    if (this.count()) s?.amModal === true ? this.mark("replaceState") : this.push();
    else { this.active = 0; if (s?.amModal === true) this.h.replaceState({ ...s, ...this.st(false, true, 0) }, ""); }
  }
  changed(prev, next) {
    if (this.cleanup) return;
    if (!prev && next && !this.active) this.push();
    else if (prev && !next && this.active) { this.active = 0; this.back(); }
  }
  pop(ev) {
    const s = ev.state, n = this.count(), stale = s?.amModal === true;
    if (this.cleanup) {
      this.cleanup = false;
      if (stale) n ? this.mark("replaceState") : this.back();
      else if (n) this.push(); else this.active = 0;
    } else if (!n) { if (stale) this.back(); }
    else if (this.active && !(stale && s.hostId === this.id && s.markerSeq === this.active)) {
      this.active = 0;
      this.navPop(() => this.settle());
    }
  }
  settle() { if (!this.cleanup && !this.active && this.count()) this.h.state?.amModal === true ? this.mark("replaceState") : this.push(); }
}

export function springEasing(curve) {
  const z = curve === 2 ? 0.86 : 0.62, w = 2 * Math.PI, wd = w * Math.sqrt(1 - z * z), pts = [];
  for (let i = 0; i < 15; i++) {
    const t = i / 15;
    pts.push(+(1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + (z * w / wd) * Math.sin(wd * t))).toFixed(4));
  }
  return `linear(${pts.join(", ")}, 1)`;
}
const EASE = "cubic-bezier(0.42, 0, 0.58, 1)";
const color = (v) => `rgba(${v >>> 24}, ${(v >>> 16) & 255}, ${(v >>> 8) & 255}, ${(v & 255) / 255})`;
const visual = (p) => ({ transform: cssTransform(p[24] | 0, p[25] | 0, p[26] | 0, p[23] ?? 256), opacity: String((p[8] ?? 255) / 255),
  backgroundColor: p[1] ? color(p[1]) : "", color: color(p[2] ?? 255) });
const TX = ["", "fade", "slide", "sheet", "alert"];
const txOf = (e, sh) => { const m = sh.nodes.get(e.root)?.p[21]; return TX[m > 0 && m < 3 ? m : m === 0 ? 0 : e.pres > 1 ? e.pres + 1 : 0] || ""; };
const lKey = (e) => `${e.screen}:${e.root}:${e.pres}`;

const TAGS = { 5: "button", 6: "input", 7: "img", 10: "input" };
export class Reconciler {
  constructor(o) {
    Object.assign(this, o, { els: new Map(), committed: emptyShadow(), vp: { wQ4: 0, hQ4: 0, safeTopQ4: 0 }, layers: [], gen: 0 });
    this.assetUrl ||= (id) => "./assets/" + id;
    if (this.win?.getComputedStyle?.(o.mount)?.position === "static") o.mount.style.position = "relative";
    (this.main = this.div(o.mount, { position: "absolute", inset: "0" })).className = "am-m";
  }
  div(parent, style) { const d = this.doc.createElement("div"); Object.assign(d.style, style); parent.appendChild(d); return d; }
  red() { return !!this.win?.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches; }
  publish({ patch, sh, touched, created, structural, scrolls }) {
    const prev = this.committed, count = prev.stack.length, old = patch.reset ? emptyShadow() : prev;
    if (!patch.reset && structural.has(0) && count > sh.stack.length) this.ghostPop(sh);
    if (patch.reset) this.teardown();
    for (const [id, r] of this.els) if (!sh.nodes.has(id)) this.drop(id, r);
    for (const id of created) this.create(sh.nodes.get(id));
    for (const p of structural) if (sh.nodes.has(p)) { const r = this.els.get(p); r.box.replaceChildren(...sh.nodes.get(p).children.map((c) => this.els.get(c).el)); }
    for (const id of touched) if (sh.nodes.has(id)) this.apply(sh.nodes.get(id), old.nodes.get(id), created.has(id));
    for (const o of scrolls) { const r = this.els.get(o.id); if (o.op === 15 || o.jump > r.list.jump) { r.list.jump = o.jump; this.setScroll(r, o.target); } }
    if (structural.has(0) || patch.reset) this.present(sh, patch.reset);
    else this.layers.forEach((l, i) => this.sizeL(l, sh.stack[i], sh));
    this.committed = sh;
    this.cb.modalChanged(count, sh.stack.length);
  }
  ghostPop(sh) {
    const top = this.layers[this.layers.length - 1], tx = top?.dataset?.amTx;
    if (!top || !tx || !top.cloneNode || this.red() || sh.stack.some((e) => lKey(e) === top.amK)) return;
    const g = top.cloneNode(true), rm = (x) => { x.removeAttribute?.("role"); x.removeAttribute?.("data-am-id"); for (const c of x.children || []) rm(c); };
    rm(g); g.inert = true; g.style.zIndex = "1090"; g.className = "am-l am-out";
    this.mount.appendChild(g);
    const done = () => g.remove();
    g.addEventListener?.("animationend", done, { once: true });
    setTimeout(done, 380);
  }
  create(n) {
    const el = this.doc.createElement(TAGS[n.kind] || "div"), r = { el, box: el };
    Object.assign(el.style, { position: "absolute", boxSizing: "border-box", margin: "0", padding: "0" });
    if (n.kind === 10) el.type = "checkbox";
    if (n.kind === 5) el.type = "button";
    if (n.kind === 7) { el.draggable = false; el.alt = ""; }
    if (n.kind === SCROLL || n.kind === LAZY) {
      Object.assign(el.style, { overflowY: "auto", overscrollBehaviorY: "contain" });
      r.box = this.div(el, { position: "relative", width: "100%" });
      if (n.kind === LAZY) {
        el.setAttribute("role", "list");
        (r.track = r.box).style.overflow = "hidden";
        r.box = r.win = this.div(r.track, { position: "absolute", left: "0", top: "0", width: "100%" });
      }
      r.list = { gen: 0, seq: 0, jump: 0, exp: null, log: 0, t: 0 };
      el.addEventListener("scroll", () => this.onScroll(n.id, r));
      for (const t of ["pointerdown", "touchstart", "wheel", "keydown"]) el.addEventListener(t, () => { r.list.exp = null; });
    }
    el.dataset.amId = n.id;
    this.els.set(n.id, r);
  }
  apply(n, prev, fresh) {
    const r = this.els.get(n.id), p = n.p, str = n.s, k = n.kind, text = str[100] ?? "", v = visual(p);
    const el = this.mount.amHook?.(n, r) || r.el;
    Object.assign(el.style, n.f ? { left: n.f[0] / 16 + "px", top: n.f[1] / 16 + "px", width: n.f[2] / 16 + "px", height: n.f[3] / 16 + "px" } : {}, {
      backgroundColor: v.backgroundColor, opacity: v.opacity, color: color(p[2] ?? 255), font: fontCss(p[3] ?? 224, p[4] ?? 400),
      borderRadius: (p[5] | 0) / 16 + "px", border: p[6] ? `${p[6] / 16}px solid ${color(p[7] | 0)}` : "", zIndex: String(p[9] | 0),
      textAlign: ["left", "center", "right"][p[15] | 0], transformOrigin: "50% 50%",
      transform: p[23] === undefined && !p[24] && !p[25] && !p[26] ? "" : v.transform });
    if (k !== SCROLL && k !== LAZY && k !== TEXT) el.style.overflow = p[12] ? "hidden" : "visible";
    if (TAGS[k]) el.disabled = p[11] === 0;
    if (k === 10) el.checked = p[10] === 1;
    for (const [a, i] of [["aria-label", 103], ["role", 104], ["data-testid", 105]])
      if (k !== LAZY || i !== 104) str[i] === undefined ? el.removeAttribute(a) : el.setAttribute(a, str[i]);
    if (k === TEXT && n.f) renderPlan(el, this.measurer.planFor(n.id, text, p[3] ?? 224, p[4] ?? 400, p[14] | 0, n.f[2]));
    if (k === 5) el.textContent = text;
    if (k === FIELD) {
      if (this.doc.activeElement !== el || (p[13] | 0) & 1) el.value = text;
      el.placeholder = str[101] ?? "";
    }
    if (k === 7 && /^[\w.-]+(\/[\w.-]+)*$/.test(str[102] || "") && !str[102].includes("..")) el.src = this.assetUrl(str[102]);
    if (k === 7) el.style.objectFit = ["contain", "cover", "fill"][p[18] | 0] || "contain";
    if (k === SCROLL) r.box.style.height = (p[17] | 0) / 16 + "px";
    if (k === LAZY && n.lw) this.listWindow(n.lw, r, fresh);
    if (k === NATIVE) this.native(n, prev, fresh, r);
    if (this.gestures && (Object.keys(n.b).length || el.amG)) this.gestures.sync(el, n.id, n.b);
    if (!fresh && prev) this.animate(r, p, visual(prev.p), v, prev.parent !== n.parent);
  }
  animate(r, p, a, b, moved) {
    const dur = p[27] | 0, curve = p[28] | 0, el = r.el, tC = a.transform !== b.transform;
    if (dur && !moved && (!el.animate || (!tC && a.opacity === b.opacity && a.backgroundColor === b.backgroundColor && a.color === b.color))) return;
    const run = (x) => x?.playState === "running", cs = (run(r.anim) || run(r.anim2)) && this.win.getComputedStyle?.(el);
    const [t, o, bg, fg] = ["transform", "opacity", "backgroundColor", "color"].map((k) => (cs && cs[k]) || a[k]);
    r.anim?.cancel(); r.anim2?.cancel(); r.anim = r.anim2 = null;
    if (!dur || moved) return;
    const red = this.red();
    if (tC && !red) r.anim = el.animate([{ transform: t }, { transform: b.transform }], { duration: dur, easing: curve > 1 ? springEasing(curve) : curve ? EASE : "linear" });
    r.anim2 = el.animate([{ opacity: o, backgroundColor: bg, color: fg }, { opacity: b.opacity, backgroundColor: b.backgroundColor, color: b.color }],
      { duration: red ? Math.min(150, dur) : dur, easing: curve ? EASE : "linear" });
  }
  native(n, prev, fresh, r) {
    const cfg = n.s[109] ?? "", w = n.f ? n.f[2] / 16 : 0, h = n.f ? n.f[3] / 16 : 0;
    if (fresh || !r.nat) {
      const nat = (r.nat = { mount: ++this.gen, bind: ++this.gen, scope: new AbortController() }), f = this.registry?.view(n.s[108]), m = nat.mount;
      if (f) try {
        nat.inst = f.create(n.s[108], { signal: nat.scope.signal, emitEvent: (c, a1, a2, s, ev) => this.cb.native(n.id, nat, m, c, a1, a2, s, ev) });
        r.el.appendChild(nat.inst.el);
        nat.inst.updateConfig(cfg);
        nat.inst.setFrame(w, h);
      } catch { this.kill(r, false); }
      return;
    }
    const nat = r.nat, cfgC = (prev?.s[109] ?? "") !== cfg;
    if ((prev?.b[18] | 0) !== (n.b[18] | 0)) nat.bind = ++this.gen;
    try {
      if (nat.inst && cfgC) nat.inst.updateConfig(cfg);
      if (nat.inst && (cfgC || String(prev?.f) !== String(n.f))) nat.inst.setFrame(w, h);
    } catch { this.kill(r, true); }
  }
  kill(r, destroy) {
    const nat = r.nat, i = nat.inst;
    nat.mount = nat.bind = -1;
    nat.inst = null;
    nat.scope.abort();
    if (destroy) try { i?.destroy(); } catch { /* contained */ }
    r.el.replaceChildren();
  }
  drop(id, r) {
    if (r.nat?.inst) this.kill(r, true);
    else if (r.nat) { r.nat.mount = r.nat.bind = -1; r.nat.scope.abort(); }
    r.el.remove();
    this.measurer?.unpin(id);
    this.els.delete(id);
  }
  teardown() {
    for (const [id, r] of [...this.els]) this.drop(id, r);
    for (const l of [...(this.mount.children || [])]) if (l !== this.main) l.remove();
    this.layers = [];
    this.main.replaceChildren();
    this.main.className = "am-m";
    this.committed = emptyShadow();
  }
  sizeL(l, e, sh) {
    const n = sh.nodes.get(e.root), s = e.pres === AM.AM_PRES_SHEET, kb = this.vp.kb | 0;
    l.style.bottom = kb ? kb + "px" : "0";
    if (s) l.style.height = sheetGeometry(this.vp, n.p[29] | 0).height + "px";
    if (l.firstChild) l.firstChild.style.height = s && n?.f ? (n.f[1] + n.f[3]) / 16 + "px" : "100%";
  }
  present(sh, reset) {
    const m = this.els.get(sh.root)?.el, prev = new Map(this.layers.map((l) => [l.amK, l])), red = this.red();
    if (m ? this.main.firstChild !== m : this.main.firstChild) this.main.replaceChildren(...(m ? [m] : []));
    const next = sh.stack.map((e, i) => {
      const k = lKey(e), tx = txOf(e, sh);
      let l = prev.get(k);
      if (l) { prev.delete(k); l.style.zIndex = String(1000 + i); l.setAttribute("aria-label", e.title); }
      else {
        l = this.div(this.mount, { position: "absolute", left: "0", right: "0", zIndex: String(1000 + i),
          overflowY: "auto", overscrollBehaviorY: "contain", ...(e.pres === AM.AM_PRES_SHEET ? {} : { top: "0" }) });
        l.amK = k; l.setAttribute("role", "dialog"); l.setAttribute("aria-label", e.title);
        l.addEventListener("keydown", (ev) => ev.key === "Escape" && this.cb.navPop(() => {}));
        this.div(l, { position: "relative", width: "100%" }).appendChild(this.els.get(e.root).el);
        const anim = !reset && tx && !red;
        l.className = anim ? "am-l am-in" : "am-l";
        if (anim) l.addEventListener?.("animationend", () => { if (l.className === "am-l am-in") l.className = "am-l"; }, { once: true });
      }
      if (tx) l.dataset.amTx = tx; else delete l.dataset.amTx;
      this.sizeL(l, e, sh);
      return l;
    });
    for (const l of prev.values()) l.remove();
    const topTx = next[next.length - 1]?.dataset?.amTx || "";
    this.main.className = next.length && topTx ? "am-m am-u-" + topTx : "am-m";
    next.forEach((l, i) => { if (l.className !== "am-l am-in") l.className = i < next.length - 1 && topTx ? "am-l am-u-" + topTx : "am-l"; });
    this.layers = next;
  }
  metrics(r) {
    const c = r.lw?.contentH || 0, el = r.el;
    return { scaled: c / 16 > AM_WEB_MAX_SENTINEL_PX, maxPhys: Math.max(0, el.scrollHeight - el.clientHeight),
      maxLog: Math.max(0, c - el.clientHeight * 16), eps: Math.max(1, 1 / (this.win.devicePixelRatio || 1)) };
  }
  toLog(r, phys) { const m = this.metrics(r); return m.scaled ? invScroll(phys, m.maxLog, m.maxPhys, m.eps) : Math.round(phys * 16); }
  setScroll(r, log) {
    const m = this.metrics(r);
    r.el.scrollTop = m.scaled ? fwdScroll(log, m.maxLog, m.maxPhys) : clamp(log, 0, r.lw ? m.maxLog : Infinity) / 16;
    r.list.exp = { gen: r.list.gen, top: r.el.scrollTop, until: this.cb.now() + 100 };
    this.place(r);
  }
  place(r) {
    if (r.lw) { const top = r.el.scrollTop; r.win.style.transform = `translate3d(0, ${top - (this.toLog(r, top) - r.lw.origin) / 16}px, 0)`; }
  }
  listWindow(lw, r, fresh) {
    if (r.list.gen !== lw.scrollGen) r.list.seq = 0;
    r.lw = lw;
    r.list.gen = lw.scrollGen;
    r.track.style.height = sentinelPx(lw.contentH) + "px";
    if (fresh) { r.list.jump = lw.jump; this.setScroll(r, lw.restore); } else this.place(r);
  }
  onScroll(id, r) {
    const L = r.list, top = r.el.scrollTop, t = this.cb.now(), e = L.exp;
    this.place(r);
    L.exp = null;
    if (e && Math.abs(top - e.top) <= 1 && t <= e.until && L.gen === e.gen) return;
    const log = this.toLog(r, top), vel = L.t ? Math.round(((log - L.log) * 1000) / Math.max(1, t - L.t)) : 0;
    Object.assign(L, { log, t, seq: L.seq + 1 });
    this.cb.emitContinuous({ kind: 6, target: id, handler: this.cb.bound(id, 6), arg0: log, arg1: r.el.clientHeight * 16,
      arg2: vel | 0, arg3: this.cb.epoch(), arg4: r.lw ? L.gen : 0, aux: L.seq });
  }
}
