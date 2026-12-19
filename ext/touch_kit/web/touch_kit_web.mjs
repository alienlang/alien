// Opt-in Web companion adapter for AlienTouch Kit (touch_kit).
import { G, M, OA, FZ, utf8Len, utf8Decode, decodeAmef, parseNativePayload } from "../../touch/web/am_web_codec.mjs";
import { scanFlatJson, dispatchNative, isHttpsUrl } from "../../touch/web/am_web_native.mjs";
import { ModalHistory } from "../../touch/web/am_web_reconciler.mjs";

const SVG_NS = "http://www.w3.org/2000/svg";
const noop = () => {};
const on = (el, ev, fn, o) => el.addEventListener(ev, fn, o);
const setAttrs = (el, o) => { for (const k in o) el.setAttribute(k, o[k]); };
const res = (status, detail = "") => ({ status, detail });
const toStr = (p) => (typeof p === "string" ? p : utf8Decode(p) || "");
const parseObj = (s) => {
  try {
    const v = JSON.parse(s || "{}");
    return v && typeof v === "object" && !Array.isArray(v) ? v : null;
  } catch { return null; }
};

export const TK_CAP_SLIDER = 1;
export const TK_CAP_PICKER = 2;
export const TK_CHROME_ROLES = FZ(new Set(
  "root nav tabbar tab_active card chip chip_active action_btn fab glass_pill heart_burst"
    .split(" ").map((s) => "chrome:" + s)
));

const ICONS = {};
const RAW_ICONS =
  "albums:M4 4h16v16H4zM12 4v16|bookmark:M6 4h12v16l-6-4-6 4z|camera:M4 8h16v12H4z|" +
  "expand:M4 20L20 4h-6m6 0v6|feed:M4 6h16v12H4z|heart:M12 20L4 12l4-6 4 4 4-4 4 6z|" +
  "moon:F:M16 4a8 8 0 100 16 6 6 0 010-16|pin:M12 20L6 10h12z|refresh:M18 8a7 7 0 102 6|" +
  "share:M12 4v12M8 8l4-4 4 4|sparkles:F:M12 4l2 6 6 2-6 2-2 6-2-6-6-2 6-2z|" +
  "studio:M4 6h16M4 12h16M4 18h16|sun:M12 6l6 6-6 6-6-6z|verified:F:M12 4l8 4v4l-8 8-8-8V8z|" +
  "worlds:M12 4a8 8 0 100 16 8 8 0 000-16|add:M12 4v16M4 12h16|bell:M6 16h12l-2-8H8z|" +
  "comment:M4 6h16v10H10l-6 4z|home:M4 12l8-8 8 8v8H4z|more:F:M6 12h2M12 12h2M18 12h2|" +
  "search:M10 4a6 6 0 100 12 6 6 0 000-12m5 11l5 5|send:M20 4L4 10l6 4 4 6z";
for (const e of RAW_ICONS.split("|")) {
  const i = e.indexOf(":");
  ICONS[e.slice(0, i)] = e.slice(i + 1);
}
for (const k of ["albums", "bookmark", "heart", "home", "worlds"]) ICONS[k + ".fill"] = "F:" + ICONS[k];
export const TK_ICONS = FZ(ICONS);

export class OriginModalHistory extends ModalHistory {
  constructor(hist, id, countFn, topFn, popFn) {
    super(hist, id, countFn, (done) => popFn(this._origin, done));
    this._topFn = topFn;
    this._origin = 0;
  }
  pop(ev) {
    this._origin = this._topFn();
    super.pop(ev);
  }
}

// Binary min-heap keyed by (due, seq) for O(log n) FIFO timer dispatch.
function makeTimerHeap() {
  const a = [], lt = (x, y) => (x.due !== y.due ? x.due < y.due : x.seq < y.seq);
  return {
    get length() { return a.length; }, peek: () => a[0], drain: () => a.splice(0),
    push(v) {
      for (let i = a.push(v) - 1; i > 0;) {
        const p = (i - 1) >> 1; if (!lt(a[i], a[p])) break;
        [a[p], a[i]] = [a[i], a[p]]; i = p;
      }
    },
    pop() {
      const top = a[0], last = a.pop();
      if (a.length) {
        a[0] = last;
        for (let i = 0, n = a.length;;) {
          let l = (i << 1) + 1, r = l + 1, s = i;
          if (l < n && lt(a[l], a[s])) s = l; if (r < n && lt(a[r], a[s])) s = r;
          if (s === i) break; [a[i], a[s]] = [a[s], a[i]]; i = s;
        }
      }
      return top;
    }
  };
}

export function isSafeImageHttpsUrl(url, hosts, URLCtor = typeof G.URL === "function" ? G.URL : null) {
  if (!url || !isHttpsUrl(url) || /[?#]/.test(url) || /%(?:[0189a-f][0-9a-f]|2[ef]|5c|7f)/i.test(url)) return false;
  const rest = url.slice(8), sl = rest.indexOf("/");
  const h = sl < 0 ? rest : rest.slice(0, sl), p = sl < 0 ? "" : rest.slice(sl);
  if (/(?:^|\.)xn--/i.test(h) || p.includes("..") || /(?:^|\/)\.(?:\/|$)/.test(p) || (hosts && !hosts.has(h))) return false;
  if (typeof URLCtor === "function") {
    let u;
    try { u = new URLCtor(url); } catch { return false; }
    if (u.protocol !== "https:" || u.hostname !== h || u.port || u.username || u.password || u.search || u.hash || u.pathname !== (p || "/")) return false;
  }
  return true;
}

export function installTouchKitWebAdapter(host, opts = {}) {
  const win = opts.win || host.win || G;
  const doc = opts.doc || host.doc || win.document;
  const nav = opts.navigator || host.nav || win.navigator;
  const fetchFn = opts.fetch || win.fetch?.bind(win);
  const urlApi = opts.URL || win.URL || G.URL;
  const URLCtor = typeof urlApi === "function" ? urlApi : (typeof G.URL === "function" ? G.URL : null);
  const timers = opts.timers || win;
  const nowFn = opts.now || host.now || Date.now;
  const cryptoApi = opts.crypto || win.crypto || G.crypto;
  const scrollFactory = typeof opts.scrollFactory === "function" ? opts.scrollFactory : null;

  let instId = 1, disposed = false, polGen = 1, tSeq = 0, lastEp = 0, probedEp = 0;
  let headHandle = 0, headDue = Infinity, navDirty = false, hadNav = false, pubOps = null;
  let mask = TK_CAP_SLIDER | TK_CAP_PICKER;
  let svcs = new Set(opts.allowedServices || []);
  let hosts = new Set((opts.allowedImageHosts || []).map((x) => x.toLowerCase()));

  const vault = new Map(), blobs = new Map(), heap = makeTimerHeap();
  const ac = new AbortController(), { signal } = ac;
  const mode2 = new Map(), navNodes = new Map(), listNodes = new Map(), dirtyLists = new Set(), imgQueue = [];
  const reg = host.registry, rec = host.rec;

  const mk = (t) => doc.createElement(t), mkSvg = (t) => doc.createElementNS(SVG_NS, t);
  const revoke = (el) => { if (el?.tkBlob) { try { urlApi.revokeObjectURL(el.tkBlob); } catch {} el.tkBlob = null; } };
  const bumpImg = (el, uri = "") => { if (!el) return 0; const g = (el.tkSG = (el.tkSG | 0) + 1); el.tkOnErr = null; revoke(el); el.tkUri = uri; el.tkPol = polGen; return g; };
  const cancelHead = () => { if (headHandle) { timers.clearTimeout(headHandle); headHandle = 0; headDue = Infinity; } };
  const clearTimers = () => { cancelHead(); for (const e of heap.drain()) e.cancelled = true; };
  const schedHead = () => {
    if (disposed) { cancelHead(); return; }
    while (heap.length && (heap.peek().cancelled || heap.peek().ci !== instId)) heap.pop();
    const head = heap.peek();
    if (!head) { cancelHead(); return; }
    if (headHandle && head.due >= headDue) return;
    cancelHead(); const firedDue = head.due, ci = instId; headDue = firedDue;
    headHandle = timers.setTimeout(() => {
      headHandle = 0; headDue = Infinity;
      if (disposed || ci !== instId) return;
      const now = M.max(nowFn(), firedDue);
      while (heap.length) {
        const top = heap.peek();
        if (top.cancelled || top.ci !== instId) { heap.pop(); continue; }
        if (top.due > now) break;
        heap.pop(); top.cancelled = true;
        if (!disposed && top.ci === instId && host.ready() && top.ce === codeEp()) host.enqueue({ kind: 8, arg1: top.id, arg3: top.ce });
      }
      schedHead();
    }, M.max(0, firedDue - nowFn()));
  };
  const purgeQueue = () => {
    if (!Array.isArray(host.queue)) return;
    let w = 0;
    for (const r of host.queue) if (!r || (r.kind !== 8 && r.kind !== 9)) host.queue[w++] = r;
    host.queue.length = w;
  };
  const flushImgs = () => { for (const fn of imgQueue.splice(0)) fn(); };
  const swapEl = (r, el) => { if (r.el !== el) { r.el.parentNode?.replaceChild(el, r.el); r.el = el; } return el; };
  const getImagePlaceholder = (s) => (s?.[107]?.startsWith("icon:") ? s[107] : s?.[102]?.startsWith("icon:") ? s[102] : "icon:sparkles");

  function renderIcon(node, r, asset, aria) {
    const prevEl = r.el, svg = swapEl(r, r.tkSvg || (r.tkImg = r.el, r.tkSvg = mkSvg("svg")));
    if (prevEl && prevEl !== svg && prevEl.style && svg.style) {
      for (const k of "position left top width height color opacity zIndex transform".split(" ")) {
        if (prevEl.style[k] !== undefined) svg.style[k] = prevEl.style[k];
      }
    }
    svg.dataset.amId = node.id; bumpImg(r.tkImg);
    const name = asset.slice(5), sp = Object.hasOwn(TK_ICONS, name) ? TK_ICONS[name] : null, ch = mkSvg(sp ? "path" : "rect");
    svg.replaceChildren(); setAttrs(svg, { viewBox: "0 0 24 24", class: "tk-icon" }); svg.dataset.tkIcon = name;
    if (sp) {
      delete svg.dataset.tkIconFallback; delete r.tkFallbackAria;
      setAttrs(svg, { "aria-hidden": aria ? "false" : "true" });
      if (aria) svg.setAttribute("aria-label", aria); else svg.removeAttribute("aria-label");
      setAttrs(ch, sp[1] === ":" ? { d: sp.slice(2), fill: "currentColor", stroke: "none" } : { d: sp });
    } else {
      const label = aria || name || "icon";
      svg.dataset.tkIconFallback = "1"; r.tkFallbackAria = label;
      setAttrs(svg, { role: "img", "aria-label": label }); svg.removeAttribute("aria-hidden");
      setAttrs(ch, { x: 4, y: 4, width: 16, height: 16, rx: 2 });
    }
    svg.appendChild(ch); return svg;
  }

  function classifyUri(uri) {
    if (!uri) return null;
    const bm = /^bundle:\/\/([a-z0-9_]{1,64})$/.exec(uri);
    if (bm) return { type: "bundle", id: bm[1] };
    if (!fetchFn || !isSafeImageHttpsUrl(uri, hosts, URLCtor)) return null;
    const rest = uri.slice(8), sl = rest.indexOf("/");
    return { type: "https", host: sl < 0 ? rest : rest.slice(0, sl), url: uri };
  }

  function deferImg(fn) {
    let done = false;
    const run = () => { if (!done && fn()) done = true; };
    imgQueue.push(run);
    queueMicrotask(run);
  }

  function loadImg(node, r, img, spec, uri) {
    const gen = bumpImg(img, uri), pol = polGen, ci = instId, isH = spec.type === "https", key = `${pol}:${spec.url}`;
    const live = () => !disposed && !r.tkDropped && ci === instId && pol === polGen && gen === img.tkSG && (!isH || hosts.has(spec.host));
    const fail = () => {
      if (!live() || !img.isConnected) return false;
      revoke(img);
      const cs = rec?.committed?.nodes?.get(node.id)?.s || r.tkS || node.s || {};
      renderIcon(node, r, getImagePlaceholder(cs), cs[103] || "");
      return true;
    };
    img.tkOnErr = () => { if (isH) blobs.delete(key); fail(); };
    if (!img.tkErrBound) { img.tkErrBound = 1; on(img, "error", () => img.tkOnErr?.(), { signal }); }
    if (!isH) {
      img.src = opts.bundleResolver ? opts.bundleResolver(spec.id) : (opts.bundleBaseUrl || "./assets/") + spec.id + ".png";
      return;
    }
    const put = (b) => {
      if (!b || !live() || !img.isConnected) return false;
      revoke(img); img.src = img.tkBlob = urlApi.createObjectURL(b); return true;
    };
    const hit = blobs.get(key);
    if (hit) { if (!put(hit)) deferImg(() => put(hit)); return; }
    Promise.resolve(fetchFn(spec.url, { redirect: "error", credentials: "omit", referrerPolicy: "no-referrer" }))
      .then((resp) => (resp?.ok ? resp.blob() : null)).catch(() => null)
      .then((b) => {
        if (!live()) return;
        if (b) { if (blobs.size > 64) blobs.clear(); blobs.set(key, b); if (!put(b)) deferImg(() => put(b)); }
        else if (!fail()) deferImg(fail);
      });
  }

  const trackNode = (node, r, el) => {
    if (node.s?.[104] === "chrome:nav") {
      const hQ4 = node.f ? node.f[3] : 960, cur = navNodes.get(node.id);
      if (!cur || cur.el !== el || cur.hQ4 !== hQ4) { navNodes.set(node.id, { el, hQ4 }); navDirty = true; }
    } else if (navNodes.delete(node.id)) navDirty = true;
    if (node.kind === 9) { listNodes.set(node.id, r); dirtyLists.add(node.id); }
    else listNodes.delete(node.id);
  };

  const prevHook = host.mount.amHook;
  host.mount.amHook = (node, r) => {
    let el = prevHook ? prevHook(node, r) || r.el : r.el;
    const s = node.s || {}, p = node.p || {}, asset = s[102] || "", uri = s[106] || "", ph = s[107] || "";
    r.tkS = s;
    if (node.kind === 7) {
      const spec = classifyUri(uri), imgEl = r.tkImg || r.el;
      if (spec) {
        if (r.tkImg) el = swapEl(r, r.tkImg);
        delete r.tkFallbackAria;
        if (el.tkUri !== uri || el.tkPol !== polGen) loadImg(node, r, el, spec, uri);
      } else {
        if (imgEl && (imgEl.tkUri !== uri || imgEl.tkPol !== polGen || !uri)) bumpImg(imgEl, uri);
        const ico = uri ? getImagePlaceholder(s) : asset.startsWith("icon:") ? asset : ph.startsWith("icon:") ? ph : "";
        if (ico) el = renderIcon(node, r, ico, s[103]);
        else { if (r.tkImg) el = swapEl(r, r.tkImg); delete r.tkFallbackAria; el.removeAttribute("src"); }
      }
    }
    const rl = s[104];
    if (TK_CHROME_ROLES.has(rl)) {
      el.dataset.amChrome = rl.slice(7);
      if (rl === "chrome:root") {
        const bg = p[1] | 0;
        const lum = (bg >>> 24) * 3 + ((bg >>> 16) & 255) * 6 + ((bg >>> 8) & 255);
        host.mount.dataset.amSurface = el.dataset.amSurface = lum < 714 ? "dark" : "light";
      }
      if (el.getAttribute("role")?.startsWith("chrome:")) el.removeAttribute("role");
    } else if (el.dataset.amChrome) delete el.dataset.amChrome;
    trackNode(node, r, el);
    return el;
  };

  const activeNav = () => navNodes.values().next().value || null;

  function syncMode2() {
    if (!rec) return;
    const nav = activeNav();
    if (navDirty) { for (const c of mode2.values()) c.setHeaderEl?.(nav?.el || null, nav?.hQ4); navDirty = false; }
    if (nav && !hadNav) for (const id of listNodes.keys()) dirtyLists.add(id);
    hadNav = Boolean(nav);
    for (const id of dirtyLists) {
      const r = listNodes.get(id), n = rec.committed.nodes.get(id); if (!r || !n) continue;
      const cur = mode2.get(r.el);
      if (cur) { if (nav) cur.setHeaderEl?.(nav.el, nav.hQ4); if (n.lw) cur.syncCommittedList?.(n.lw, r.el.clientHeight); }
      else if (nav && scrollFactory && opts.autoMode2 !== false) {
        const ch = n.lw?.contentH || 0;
        const ctrl = scrollFactory({
          el: r.el, headerEl: nav.el, host, win, listNodeId: id, listId: n.lw?.list ?? 1,
          expandedHQ4: nav.hQ4, collapsedHQ4: 0, maxFeedScrollQ4: M.max(0, ch - (r.el.clientHeight || 0) * 16), contentHeightPx: ch / 16
        });
        if (n.lw && Number.isFinite(n.lw.restore)) ctrl.setCommittedScroll?.(n.lw.restore);
        mode2.set(r.el, ctrl);
      }
    }
    dirtyLists.clear();
  }

  let savedRec = null;
  if (rec) {
    const { apply: oA, present: oP, drop: oD, setScroll: oS, listWindow: oL, publish: oPu } = rec;
    savedRec = { apply: oA, present: oP, drop: oD, setScroll: oS, listWindow: oL, publish: oPu };
    OA(rec, {
      apply(n, pv, fr, fq) {
        oA.call(rec, n, pv, fr, fq);
        const r = rec.els.get(n.id); if (!r) return;
        trackNode(n, r, r.el);
        if (TK_CHROME_ROLES.has(n.s?.[104])) r.el.removeAttribute("role");
        if (r.tkFallbackAria && r.el?.dataset?.tkIconFallback === "1") setAttrs(r.el, { role: "img", "aria-label": r.tkFallbackAria });
      },
      present(sh, rst) {
        oP.call(rec, sh, rst);
        rec.layers.forEach((l, i) => { if (sh.stack[i]) l.dataset.amScreenId = String(sh.stack[i].screen); });
        flushImgs();
      },
      drop(id, r) {
        if (navNodes.delete(id)) navDirty = true;
        listNodes.delete(id); dirtyLists.delete(id);
        if (r) { r.tkDropped = true; bumpImg(r.tkImg || r.el); const c = mode2.get(r.el); if (c) { c.dispose?.(); mode2.delete(r.el); } }
        oD.call(rec, id, r);
      },
      setScroll(r, logQ4, force) {
        const b = r.el.scrollTop; oS.call(rec, r, logQ4, force);
        if (pubOps) pubOps.push({ r, l: logQ4, b, a: r.el.scrollTop }); else mode2.get(r.el)?.setCommittedScroll(logQ4);
      },
      listWindow(lw, r, fr) { oL.call(rec, lw, r, fr); mode2.get(r?.el)?.syncCommittedList(lw, r?.el?.clientHeight || 0); },
      publish(pr) {
        const prev = pr.patch.reset ? new Map() : rec.committed.nodes; let focusRan = false;
        for (const id of pr.td) { const n = pr.sh.nodes.get(id); if (n?.kind === 6 && (prev.get(id)?.p[32] | 0) !== (n.p[32] | 0) && (n.p[32] | 0) === 1) focusRan = true; }
        pubOps = [];
        try { oPu.call(rec, pr); } finally {
          const ops = pubOps; pubOps = null; flushImgs(); syncMode2();
          for (const x of ops) mode2.get(x.r.el)?.onCommittedJump(x.l, false, { isolatedNoOp: ops.length === 1 && x.a === x.b && x.r.el.scrollTop === x.b, focusRan, afterTop: x.r.el.scrollTop });
        }
      }
    });
  }

  const codeEp = () => (typeof host.call === "function" ? host.call("committed_code_epoch") >>> 0 : 1);
  const origComp = host.complete, boundComp = origComp?.bind(host);
  if (boundComp) host.complete = (i, e, st, dt, ci = instId) => !disposed && ci === instId && boundComp(i, e, st, dt);

  const flat = (body, keys) => {
    const m = scanFlatJson(body);
    if (!m || m.size > keys.length) return null;
    for (const k of m.keys()) if (!keys.includes(k)) return null;
    return m;
  };

  if (reg?.registerEffect) {
    reg.registerEffect("touch_kit.secure_store", (body) => {
      if (disposed) return -25;
      const m = flat(body, ["op", "key", "val"]), op = m?.get("op"), k = m?.get("key"), v = m?.get("val");
      if (!m || !/^[A-Za-z0-9._-]{1,64}$/.test(k || "")) return -26;
      if (op === "set") {
        const vl = v === undefined ? 0 : utf8Len(v);
        if (v === undefined || vl < 1 || vl > 2048) return -26;
        vault.set(k, v);
        let h = "tkv_";
        for (const b of cryptoApi.getRandomValues(new Uint8Array(16))) h += (b + 256).toString(16).slice(1);
        return res(0, h);
      }
      if (v !== undefined || (op !== "exists" && op !== "delete")) return -26;
      return op === "exists" ? res(0, vault.has(k) ? "1" : "0") : (vault.delete(k), 0);
    });
    reg.registerEffect("touch_kit.notify", (body) => {
      if (disposed) return -25;
      const m = flat(body, ["title", "body", "delay_s"]), t = m?.get("title"), x = m?.get("body"), ds = m?.get("delay_s") ?? "0";
      if (!m || !t || utf8Len(t) > 96 || /[\0-\x1f\x7f]/.test(t) || !x || utf8Len(x) > 256 || /[\0-\b\v\f\x0e-\x1f\x7f]/.test(x) || !/^(0|[1-9]\d{0,4})$/.test(ds) || +ds > 86400) return -26;
      opts.onNotify?.({ title: t, body: x, delayS: +ds }); return 0;
    });
  }

  async function gNat(pl, pm, ci) {
    if (disposed || ci !== instId) return null;
    const f = parseNativePayload(pl); if (f.status) return res(f.status);
    if (!svcs.has(f.service)) return res(-25);
    if (opts.beforeNativeExec) await opts.beforeNativeExec(f.service);
    if (disposed || ci !== instId) return null;
    return svcs.has(f.service) && reg ? dispatchNative(reg, pl, pm, nav) : res(-25);
  }

  const savedEff1 = host.effects?.[1], savedEff3 = host.effects?.[3];
  if (host.effects) {
    host.effects[1] = (pl, { id, codeEpoch: ce }) => {
      if (disposed) return;
      const s = toStr(pl).trim(), ms = /^\d{1,8}$/.test(s) ? M.min(86400000, +s) : 0;
      heap.push({ seq: ++tSeq, id, ce, ci: instId, due: nowFn() + ms, cancelled: false }); schedHead();
    };
    host.effects[3] = (pl) => { if (!disposed) try { nav?.vibrate?.({ light: 10, medium: 20, heavy: 35, selection: 5 }[toStr(pl).trim()] || 15); } catch {} };
  }

  const origDisp = host.dispatch;
  if (origDisp) {
    host.dispatch = (pm) => {
      if (disposed) return;
      const ci = instId;
      for (const e of host.fifo.splice(0)) {
        const a = e.decoded || decodeAmef(e.bytes);
        for (const f of a.effects) {
          if (disposed || !host.ready()) break;
          let z = false;
          const dn = (st, dt = "") => { if (!z) { z = true; host.complete(f.id, a.codeEpoch, st, dt, ci); } };
          Promise.resolve(f.kind === 6 ? gNat(f.payload, pm, ci).then((r) => r && dn(r.status, r.detail)) : host.effects[f.kind]?.(f.payload, { id: f.id, codeEpoch: a.codeEpoch, complete: dn, host })).catch(() => dn(-26));
        }
      }
    };
  }

  if (reg?.registerView) {
    reg.registerView("touch_kit.caps", {
      create(_k, { signal: vs, emitEvent: em }) {
        const el = mk("div"), ci = instId; let alive = true; el.dataset.tkCaps = "1";
        return {
          el, setFrame: noop, destroy() { alive = false; },
          updateConfig() {
            queueMicrotask(() => {
              const ep = codeEp();
              if (!disposed && alive && !vs.aborted && ci === instId && ep > probedEp) { probedEp = lastEp = ep; em(mask, ep, 0, ""); }
            });
          }
        };
      }
    });

    for (const [kd, bit, isS] of [
      ["touch_kit.slider", TK_CAP_SLIDER, true],
      ["touch_kit.picker", TK_CAP_PICKER, false]
    ]) {
      reg.registerView(kd, {
        create(kind, { signal: vs, emitEvent: em }) {
          let alive = true, cb = 0, bi = 0, cfgGen = 0, act = false, fb = false, curOpts = [];
          const schedFb = (bid) => {
            const ci = instId, g = cfgGen;
            queueMicrotask(() => {
              if (!disposed && alive && !vs.aborted && fb && ci === instId && bid === cb && g === cfgGen) em(-1, bit, 0, "");
            });
          };
          const wrap = (el, updateConfig) => ({ el, updateConfig, setFrame: noop, destroy() { alive = false; } });
          try {
            if (opts.failViewKinds?.has(kind)) throw new Error("fail");
            const el = mk(isS ? "input" : "select");
            el.setAttribute("class", isS ? "tk-slider" : "tk-picker");
            if (isS) el.type = "range";
            const canEmit = (b, i) => !disposed && alive && !vs.aborted && !fb && b === cb && i === bi;
            const go = isS
              ? (v, b, i, ev) => { if (canEmit(b, i)) em(1, +v >>> 0, +v | 0, String(v), ev); }
              : (ix, v, b, i, ev) => { if (canEmit(b, i)) em(2, ix >>> 0, 0, String(v), ev); };
            on(el, isS ? "pointerdown" : "focus", () => { act = true; }, { signal: vs });
            const endEvs = isS ? ["pointerup", "pointercancel", "blur"] : ["blur"];
            for (const t of endEvs) on(el, t, () => { act = false; }, { signal: vs });
            on(el, isS ? "input" : "change", (ev) => {
              if (!isS) act = false;
              if (isS) go(el.value, cb, bi, ev);
              else { const ix = el.selectedIndex; go(ix, curOpts[ix] ?? el.children?.[ix]?.textContent ?? el.value, cb, bi, ev); }
            }, { signal: vs });
            el.tkEmitForTest = go;
            return wrap(el, (cfg) => {
              const c = parseObj(cfg);
              if (!c) return;
              cfgGen++;
              const b = +c.bind_id || 0;
              if (b !== cb) { cb = b; bi++; }
              el.disabled = c.disabled === true;
              if (isS) {
                for (const p of ["min", "max", "step"]) if (c[p] !== undefined) el[p] = String(c[p]);
                if (!act && c.val !== undefined) el.value = String(c.val);
              } else {
                const raw = c.options;
                if (!Array.isArray(raw) || !raw.length || !raw.every((x) => typeof x === "string")) {
                  fb = true; curOpts = []; el.dataset.tkFallback = String(bit); el.replaceChildren(); schedFb(b); return;
                }
                fb = false; delete el.dataset.tkFallback;
                const list = raw.slice(0, 32); curOpts = list; el.replaceChildren();
                for (let idx = 0; idx < list.length; idx++) {
                  const op = mk("option"); op.value = String(idx); op.textContent = list[idx]; el.appendChild(op);
                }
                if (!act) el.selectedIndex = M.max(0, M.min(list.length - 1, Number.isInteger(c.selected) ? c.selected : 0));
              }
            });
          } catch {
            mask &= ~bit; fb = true; const el = mk("div"); el.dataset.tkFallback = String(bit);
            return wrap(el, (cfg) => { const c = parseObj(cfg); if (!c) return; cfgGen++; cb = +c.bind_id || 0; schedFb(cb); });
          }
        }
      });
    }
  }

  const origDrain = host.drain, boundDrain = origDrain?.bind(host);
  if (boundDrain) {
    host.drain = (c) => {
      if (!disposed && !c && host.ready() && !host.busy) {
        const ep = codeEp();
        if (!lastEp && host.hasTree) lastEp = ep;
        else if (lastEp && ep > lastEp) {
          lastEp = probedEp = ep;
          for (const [id, n] of rec.committed.nodes) {
            if (n.kind === 12 && n.s[108] === "touch_kit.caps" && n.b[18]) {
              const nat = rec.els.get(id)?.nat;
              if (nat) {
                const hd = host.queue.splice(0);
                host.guard(() => host.turn([{
                  kind: 18, target: id, handler: n.b[18], arg0: mask, arg1: ep, arg2: 0,
                  arg3: host.epoch(), str: "", nat, snap: [nat.mount, nat.bind]
                }], null));
                host.queue.push(...hd);
              }
              break;
            }
          }
        }
      }
      return boundDrain(c);
    };
  }

  const topSc = () => rec?.committed.stack.at(-1)?.screen ?? 0;
  const readOrigin = (el) => {
    const id = Number(el?.dataset?.amScreenId || el?.closest?.("[data-am-screen-id]")?.dataset?.amScreenId);
    return Number.isInteger(id) && id > 0 ? id : 0;
  };
  const reqPop = (orig, dn) => {
    const run = () => {
      if (disposed || !host.ready() || !(orig > 0)) { dn?.(false); return; }
      if (host.busy) { queueMicrotask(run); return; }
      host.coal?.flush();
      host.drain?.();
      const st = rec.committed.stack, tp = st.at(-1);
      if (tp && tp.screen === orig) {
        host.guard(() => host.turn([{ kind: 7, arg1: st.length - 1, arg3: host.epoch() }], null));
        dn?.(true);
      } else {
        dn?.(false);
      }
    };
    run();
  };
  const popEv = (e, orig) => { e.stopImmediatePropagation?.(); e.stopPropagation(); reqPop(orig, null); };

  on(host.mount, "keydown", (e) => {
    if (e.key === "Escape" && rec.committed.stack.length) {
      e.preventDefault();
      popEv(e, readOrigin(e.target) || readOrigin(rec.layers.at(-1)));
    }
  }, { capture: true, signal });
  on(host.mount, "click", (e) => {
    const t = e.target;
    if (t && (t.dataset?.amScrim === "1" || rec.layers.includes(t))) popEv(e, readOrigin(t));
  }, { capture: true, signal });

  const origModal = host.modal, hist = opts.history || origModal?.h;
  if (hist) {
    const om = new OriginModalHistory(hist, origModal?.id || "tk", () => rec.committed.stack.length, topSc, reqPop);
    if (origModal) OA(om, { q: origModal.q, active: origModal.active, cleanup: origModal.cleanup });
    host.modal = om;
  }

  const clearVault = () => vault.clear();
  for (const ev of ["beforeunload", "pagehide"]) win.addEventListener?.(ev, clearVault, { signal });

  return {
    getInstanceId: () => instId, getNativeMask: () => mask, isDisposed: () => disposed,
    invalidateInstance() { instId++; clearTimers(); purgeQueue(); lastEp = probedEp = 0; },
    setAllowedServices(l) { if (!disposed) svcs = new Set(l || []); },
    setAllowedImageHosts(l) { if (!disposed) { polGen++; blobs.clear(); hosts = new Set((l || []).map((x) => x.toLowerCase())); } },
    dispatchGatedNative: (pl, pm) => disposed ? Promise.resolve(res(-25)) : gNat(pl, pm, instId).then((r) => r || res(-25)),
    requestOriginPop: reqPop,
    registerMode2(el, ctrl) {
      const prev = mode2.get(el); if (prev && prev !== ctrl) prev.dispose?.();
      mode2.set(el, ctrl); const nav = activeNav(); if (nav) ctrl?.setHeaderEl?.(nav.el, nav.hQ4);
      return ctrl;
    },
    getMode2: (el) => mode2.get(el) || null,
    vault: { has: (k) => vault.has(k), size: () => vault.size, clear: clearVault },
    dispose() {
      if (disposed) return;
      disposed = true; instId++; polGen++; ac.abort(); clearTimers(); purgeQueue();
      for (const c of mode2.values()) c.dispose?.();
      for (const m of [svcs, hosts, vault, blobs, mode2, navNodes, listNodes, dirtyLists]) m.clear();
      imgQueue.length = 0; navDirty = hadNav = false; host.mount.amHook = prevHook;
      if (origComp) host.complete = origComp; if (origDisp) host.dispatch = origDisp; if (origDrain) host.drain = origDrain;
      if (host.effects) {
        if (savedEff1 === undefined) delete host.effects[1]; else host.effects[1] = savedEff1;
        if (savedEff3 === undefined) delete host.effects[3]; else host.effects[3] = savedEff3;
      }
      if (hist) host.modal = origModal;
      if (rec && savedRec) OA(rec, savedRec);
    }
  };
}
