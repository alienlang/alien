// examples/alienpic/playground/web/playground_app.mjs
// Browser orchestrator for the Zero-Server AlienPic Full-Stack Wasm Playground + Live Code Editor.
import { AlienWebHost } from "./am_web_host.mjs";
import { hotReload } from "./am_web_dev_client.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
import { createPlaygroundEngine } from "./playground_engine.mjs";
import { buildPresets, createCodeEditor } from "./playground_editor.mjs";

const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const PLAYGROUND_POLICY_MASK = 1 | 2 | 4 | 8 | 16 | 32; // All AM_CAP_*
const TD = new TextDecoder();
const asText = (p) => (p instanceof Uint8Array ? TD.decode(p) : String(p ?? ""));

function mkEl(doc, tag, cls, text) {
  const el = doc.createElement(tag);
  if (cls) el.className = cls;
  if (text !== undefined) el.textContent = text;
  return el;
}

/** Truncate UTF-8 string safely on Unicode codepoint boundaries to <= maxBytes. */
function clampUtf8(s, maxBytes) {
  const te = new TextEncoder();
  let out = "";
  let bytes = 0;
  for (const ch of String(s ?? "")) {
    const n = te.encode(ch).length;
    if (bytes + n > maxBytes) break;
    out += ch;
    bytes += n;
  }
  return out;
}

/** Pack one AlienDB post safely into the 3-int + 1-str AM_EV_NATIVE_EVENT format expected by alienpic_live.aln. */
export function packFeedItemEvent(post) {
  const photo = clampUtf8(String(post.photo || "photo_0").replace(/[^A-Za-z0-9_-]/g, ""), 120) || "photo_0";
  const author = clampUtf8(String(post.author || "@nova").replace(/["\\\x00-\x1f]/g, ""), 120) || "@nova";
  const caption = clampUtf8(String(post.caption || "").replace(/\x00/g, ""), 3500);
  const te = new TextEncoder();
  const plen = te.encode(photo).length;
  const alen = te.encode(author).length;
  const w = Math.abs(post.world_idx | 0) % 6;
  const sv = post.saved ? 1 : 0;
  const cmts = Math.min(63, Math.max(0, post.comments | 0));
  const pid = Math.min(2097151, Math.max(0, Number(post.id) | 0));
  const a0 = 2000000 + plen * 1000 + alen;
  const a1 = pid * 1024 + cmts * 16 + sv * 8 + w;
  const a2 = Math.min(2147483647, Math.max(-2147483648, Number(post.likes) | 0));
  return { a0, a1, a2, str: photo + author + caption };
}

/** Build a small synthetic alien nebula JPEG data URL for 1-click upload testing in the browser. */
function generateNebulaJpeg(doc, worldName) {
  const c = doc.createElement("canvas");
  c.width = 480;
  c.height = 360;
  const ctx = c.getContext("2d");
  const palettes = {
    Europa: ["#0f172a", "#0284c7", "#7dd3fc"],
    Mars: ["#1c0f0a", "#c2410c", "#fdba74"],
    Kepler: ["#0f172a", "#4f46e5", "#c084fc"],
    Pandora: ["#052e16", "#0d9488", "#6ee7b7"],
    Titan: ["#1c1917", "#b45309", "#fde047"],
    Gliese: ["#1e1b4b", "#db2777", "#f9a8d4"],
  };
  const [c0, c1, c2] = palettes[worldName] || palettes.Europa;
  const g = ctx.createLinearGradient(0, 0, 480, 360);
  g.addColorStop(0, c0);
  g.addColorStop(0.55, c1);
  g.addColorStop(1, c2);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 480, 360);
  ctx.fillStyle = "rgba(255,255,255,0.85)";
  for (let i = 0; i < 45; i++) {
    const x = (i * 97 + worldName.length * 31) % 470 + 5;
    const y = (i * 53 + 19) % 210 + 5;
    ctx.beginPath();
    ctx.arc(x, y, (i % 3) + 1, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.fillStyle = "rgba(11,17,32,0.55)";
  ctx.beginPath();
  ctx.moveTo(0, 360);
  ctx.lineTo(0, 250);
  ctx.quadraticCurveTo(160, 190, 290, 260);
  ctx.quadraticCurveTo(400, 300, 480, 230);
  ctx.lineTo(480, 360);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = "#f8fafc";
  ctx.font = "bold 20px system-ui, sans-serif";
  ctx.fillText(`${worldName} Live Capture`, 22, 330);
  return c.toDataURL("image/jpeg", 0.82);
}

/** Generate a random RFC 2046 boundary token not colliding with payload bytes. */
function makeSafeBoundary(world, caption, photoBytes) {
  const randHex = () => {
    if (globalThis.crypto?.getRandomValues) {
      const b = new Uint8Array(12);
      globalThis.crypto.getRandomValues(b);
      return Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
    }
    return Math.random().toString(16).slice(2) + Date.now().toString(16);
  };
  const te = new TextEncoder();
  const hayText = `${world}\n${caption}`;
  for (let attempt = 0; attempt < 8; attempt++) {
    const bnd = `----AlienPic_${randHex()}`;
    if (hayText.includes(bnd)) continue;
    if (photoBytes && photoBytes.length > 0) {
      const needle = te.encode(bnd);
      let hit = false;
      for (let i = 0; i <= photoBytes.length - needle.length; i++) {
        let ok = true;
        for (let j = 0; j < needle.length; j++) if (photoBytes[i + j] !== needle[j]) { ok = false; break; }
        if (ok) { hit = true; break; }
      }
      if (hit) continue;
    }
    return bnd;
  }
  return `----AlienPic_${Date.now()}_${Math.random().toString(36).slice(2)}`;
}

/** Construct exact binary RFC 7578 multipart/form-data bytes for exp.web.upload/multipart-parse. */
export function buildMultipartBody({ world, caption, photoBytes = null }) {
  const boundary = makeSafeBoundary(world, caption, photoBytes);
  const te = new TextEncoder();
  const parts = [
    te.encode(`--${boundary}\r\nContent-Disposition: form-data; name="world"\r\n\r\n${world}\r\n`),
    te.encode(`--${boundary}\r\nContent-Disposition: form-data; name="caption"\r\n\r\n${caption}\r\n`),
  ];
  if (photoBytes && photoBytes.length > 0) {
    parts.push(te.encode(
      `--${boundary}\r\nContent-Disposition: form-data; name="photo"; filename="upload.jpg"\r\nContent-Type: image/jpeg\r\n\r\n`
    ));
    parts.push(photoBytes);
    parts.push(te.encode("\r\n"));
  }
  parts.push(te.encode(`--${boundary}--\r\n`));
  const total = parts.reduce((a, p) => a + p.length, 0);
  const out = new Uint8Array(total);
  let off = 0;
  for (const p of parts) { out.set(p, off); off += p.length; }
  return { contentType: `multipart/form-data; boundary=${boundary}`, bodyBytes: out };
}

/** Create the configured AlienWebHost wired to the in-browser AlienWeb + AlienDB Wasm engine. */
export function createLiveAlienPicHost({
  vmInstance,
  mount,
  engine,
  assetBase = "./assets/",
  onOpenSsr = null,
  onSyncBridgeReady = null,
  win = window,
  doc = document,
  measurer,
  raf,
  timers,
  now,
} = {}) {
  const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: win.navigator, document: doc });
  let syncEmit = null;

  // 1. Live AlienDB sync bridge view (top status bar + push channel into alienpic_live.aln)
  reg.registerView("alienpic.sync_bridge", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-sync");
      const left = mkEl(doc, "span", "", "");
      const dot = mkEl(doc, "span", "ap-sync-dot", "● ");
      const txt = mkEl(doc, "span", "", "AlienDB Wasm Ready");
      left.append(dot, txt);
      const right = mkEl(doc, "span", "", "WAL 0 B");
      root.append(left, right);
      syncEmit = (a0, a1, a2, s = "") => ctx.emitEvent(a0, a1, a2, s);
      onSyncBridgeReady?.(syncEmit);
      queueMicrotask(() => { pushFeedToVm().catch(() => {}); });
      return {
        el: root,
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          const st = engine.getStorageStats();
          if (m) txt.textContent = `AlienDB tx=#${m.get("tx") || "0"} · ${m.get("posts") || "0"} posts`;
          right.textContent = `WAL ${st.walBytes}B · 0 server`;
        },
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { syncEmit = null; root.replaceChildren(); },
      };
    },
  });

  // 2. Detail Sheet telemetry + bookmark + live AlienDB comments + SSR link
  reg.registerView("alienpic.world_card", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-wc");
      const top = mkEl(doc, "div", "ap-wc-top");
      const titles = mkEl(doc, "div");
      const hTitle = mkEl(doc, "div", "ap-wc-title");
      const hSub = mkEl(doc, "div", "ap-wc-sub");
      titles.append(hTitle, hSub);
      const acts = mkEl(doc, "div", "ap-wc-actions");
      const saveBtn = mkEl(doc, "button", "ap-wc-btn", "Save");
      saveBtn.type = "button";
      const ssrBtn = mkEl(doc, "button", "ap-wc-btn", "SSR /p/:id");
      ssrBtn.type = "button";
      acts.append(saveBtn, ssrBtn);
      top.append(titles, acts);
      const cmtsEl = mkEl(doc, "div", "ap-wc-cmts");
      const form = mkEl(doc, "div", "ap-wc-form");
      const input = mkEl(doc, "input", "ap-wc-input");
      input.type = "text";
      input.placeholder = "Add a comment to AlienDB...";
      const sendBtn = mkEl(doc, "button", "ap-wc-btn", "Post");
      sendBtn.type = "button";
      form.append(input, sendBtn);
      root.append(top, cmtsEl, form);

      let postId = 0;
      let saved = false;
      let loadedFor = -1;

      async function loadComments(pid) {
        const r = await engine.request({ method: "GET", path: `/api/posts/${pid}` });
        if (r.status !== 200) return;
        const data = JSON.parse(r.body);
        cmtsEl.replaceChildren();
        const list = data.comments || [];
        if (list.length === 0) {
          cmtsEl.append(mkEl(doc, "div", "ap-wc-cmt", "No comments yet. Write one below!"));
        } else {
          for (const c of list) {
            cmtsEl.append(mkEl(doc, "div", "ap-wc-cmt", `${c.author}: ${c.body}`));
          }
        }
      }

      saveBtn.addEventListener("click", (ev) => {
        ctx.emitEvent(1, postId, 0, JSON.stringify({ bookmarked: saved ? "0" : "1" }), ev);
      }, { signal: ctx.signal });

      ssrBtn.addEventListener("click", () => onOpenSsr?.(postId), { signal: ctx.signal });

      sendBtn.addEventListener("click", async () => {
        const text = input.value.trim();
        if (!text || !postId) return;
        input.value = "";
        const r = await engine.request({
          method: "POST",
          path: `/api/posts/${postId}/comments`,
          body: JSON.stringify({ body: text }),
        });
        if (r.status === 201) {
          await loadComments(postId);
          await pushFeedToVm();
        }
      }, { signal: ctx.signal });

      return {
        el: root,
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          if (!m) return;
          postId = parseInt(m.get("post_id") || "0", 10) | 0;
          saved = m.get("bookmarked") === "1";
          hTitle.textContent = `${m.get("world") || "World"} · Post #${postId}`;
          hSub.textContent = `${m.get("author") || "@nova"} · ${m.get("likes") || "0"} likes · AlienDB + AlienGraph`;
          saveBtn.textContent = saved ? "Saved ★" : "Save";
          saveBtn.className = saved ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
          if (postId > 0 && loadedFor !== postId) {
            loadedFor = postId;
            loadComments(postId).catch(() => {});
          }
        },
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { root.replaceChildren(); },
      };
    },
  });

  // 3. Real RFC 7578 multipart/form-data Photo Upload Composer
  reg.registerView("alienpic.upload_composer", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-up");
      const preview = mkEl(doc, "img", "ap-up-preview");
      preview.alt = "Upload preview";
      let currentDataUrl = generateNebulaJpeg(doc, "Europa");
      preview.src = currentDataUrl;

      const worldLbl = mkEl(doc, "label", "", "Alien World");
      const worldSel = mkEl(doc, "select");
      for (const w of ["Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]) {
        const opt = mkEl(doc, "option", "", w);
        opt.value = w;
        worldSel.append(opt);
      }
      worldLbl.append(worldSel);

      const capLbl = mkEl(doc, "label", "", "Caption (stored in AlienDB, auto-escaped in SafeHtml SSR)");
      const capIn = mkEl(doc, "input");
      capIn.type = "text";
      capIn.value = "Captured live via AlienWeb multipart upload!";
      capLbl.append(capIn);

      const fileLbl = mkEl(doc, "label", "", "Choose image file (optional, or generate nebula photo)");
      const fileIn = mkEl(doc, "input");
      fileIn.type = "file";
      fileIn.accept = "image/*";
      fileLbl.append(fileIn);

      const row = mkEl(doc, "div", "ap-up-row");
      const genBtn = mkEl(doc, "button", "pg-btn", "Generate Nebula Photo");
      genBtn.type = "button";
      const submitBtn = mkEl(doc, "button", "pg-btn pg-btn-primary", "Upload Multipart -> AlienDB");
      submitBtn.type = "button";
      row.append(genBtn, submitBtn);
      const msg = mkEl(doc, "div", "ap-up-msg", "Uses real exp.web.upload RFC 7578 multipart parser in Wasm.");
      root.append(preview, worldLbl, capLbl, fileLbl, row, msg);

      genBtn.addEventListener("click", () => {
        currentDataUrl = generateNebulaJpeg(doc, worldSel.value);
        preview.src = currentDataUrl;
        msg.textContent = `Generated ${worldSel.value} JPEG preview.`;
      }, { signal: ctx.signal });

      worldSel.addEventListener("change", () => {
        if (!fileIn.files?.length) {
          currentDataUrl = generateNebulaJpeg(doc, worldSel.value);
          preview.src = currentDataUrl;
        }
      }, { signal: ctx.signal });

      fileIn.addEventListener("change", () => {
        const f = fileIn.files?.[0];
        if (!f) return;
        const reader = new FileReader();
        reader.onload = () => {
          currentDataUrl = String(reader.result || "");
          preview.src = currentDataUrl;
          msg.textContent = `Selected ${f.name} (${f.size} B)`;
        };
        reader.readAsDataURL(f);
      }, { signal: ctx.signal });

      submitBtn.addEventListener("click", async () => {
        msg.textContent = "Uploading via RFC 7578 multipart -> AlienDB...";
        const b64 = currentDataUrl.includes(",") ? currentDataUrl.split(",")[1] : "";
        let photoBytes = null;
        if (b64) {
          const bin = atob(b64);
          photoBytes = new Uint8Array(bin.length);
          for (let i = 0; i < bin.length; i++) photoBytes[i] = bin.charCodeAt(i);
        }
        const mp = buildMultipartBody({
          world: worldSel.value,
          caption: capIn.value.trim() || "AlienPic live upload",
          photoBytes,
        });
        const r = await engine.request({
          method: "POST",
          path: "/api/posts",
          contentType: mp.contentType,
          bodyBytes: mp.bodyBytes,
        });
        if (r.status === 201) {
          const j = JSON.parse(r.body);
          msg.textContent = `Committed post #${j.id} at AlienDB tx=#${j.tx_id}!`;
          ctx.emitEvent(5000000, j.id, j.tx_id, `Uploaded #${j.id} (tx=#${j.tx_id})`);
        } else {
          msg.textContent = `Upload failed (${r.status}): ${r.body}`;
        }
      }, { signal: ctx.signal });

      return {
        el: root,
        updateConfig() {},
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { root.replaceChildren(); },
      };
    },
  });

  let lastFeedQuery = "";
  async function pushFeedToVm(query = lastFeedQuery) {
    lastFeedQuery = query;
    const r = await engine.request({ method: "GET", path: "/api/feed", query });
    if (r.status !== 200 || !syncEmit) return r;
    const data = JSON.parse(r.body);
    syncEmit(1000000, data.total | 0, data.tx_id | 0, "");
    for (const p of data.posts || []) {
      const ev = packFeedItemEvent(p);
      syncEmit(ev.a0, ev.a1, ev.a2, ev.str);
    }
    syncEmit(3000000, (data.posts || []).length, data.tx_id | 0, `Synced ${(data.posts || []).length} posts (tx=#${data.tx_id})`);
    return r;
  }

  const pendingTimers = new Set();
  const clearT = timers?.clearTimeout || clearTimeout;
  if (mount) {
    const ns = "http://www.w3.org/2000/svg";
    const icons = {
      feed: "M4 5h16v14H4zM4 15l4-4 3 3 4-4 5 5",
      worlds: "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM2 12h20",
      studio: "M4 6h16M4 12h16M4 18h16",
    };
    mount.amHook = (n, r) => {
      if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
      if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
      const nm = n.s[102].slice(5);
      let el = r.el;
      if (el.tagName === "IMG") {
        const sp = mkEl(doc, "span", "");
        Object.assign(sp.style, { position: "absolute", display: "flex" });
        sp.dataset.amId = n.id;
        el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp);
        el.remove?.();
        el = r.el = r.box = sp;
      }
      if (el.dataset.amIcon !== nm) {
        el.dataset.amIcon = nm;
        const d = icons[nm];
        if (d && doc?.createElementNS) {
          const sv = doc.createElementNS(ns, "svg");
          const pt = doc.createElementNS(ns, "path");
          sv.setAttribute("viewBox", "0 0 24 24");
          pt.setAttribute("d", d);
          pt.setAttribute("fill", "none");
          pt.setAttribute("stroke", "currentColor");
          pt.setAttribute("stroke-width", "2");
          sv.appendChild(pt);
          el.replaceChildren(sv);
        }
      }
      return el;
    };
  }
  const host = new AlienWebHost({
    wasm: vmInstance,
    mount,
    win,
    doc,
    navigator: win.navigator,
    history: win.history,
    measurer,
    raf,
    timers,
    now,
    profile: 2,
    policy: PLAYGROUND_POLICY_MASK,
    tier: 2,
    registry: reg,
    assetUrl: (id) => {
      const uploaded = engine.getMediaUrl(id);
      if (uploaded) return uploaded;
      return SAFE_ASSET_RE.test(id) ? assetBase + id + ".jpg" : "";
    },
    effects: {
      // AM_EFF_TIMER
      1(payload, ctx) {
        const ms = Math.max(0, Math.min(60000, parseInt(asText(payload), 10) || 0));
        const t = (timers?.setTimeout || setTimeout)(() => {
          pendingTimers.delete(t);
          if (host.state === "READY") host.enqueue({ kind: 8, arg1: ctx.id, arg3: ctx.codeEpoch });
        }, ms);
        pendingTimers.add(t);
      },
      // AM_EFF_HAPTIC
      3() { try { win.navigator?.vibrate?.(12); } catch { /* ignore */ } },
      // AM_EFF_HTTP -> real in-browser AlienWeb + AlienDB Wasm backend!
      async 4(payload, ctx) {
        try {
          const text = asText(payload);
          const sp = text.indexOf(" ");
          const method = sp > 0 ? text.slice(0, sp) : "GET";
          const rest = sp > 0 ? text.slice(sp + 1) : text;
          const qpos = rest.indexOf("?");
          const path = qpos >= 0 ? rest.slice(0, qpos) : rest;
          const query = qpos >= 0 ? rest.slice(qpos + 1) : "";
          if (method === "GET" && path === "/api/feed") {
            const r = await pushFeedToVm(query);
            ctx.complete(r.status === 200 ? 0 : -1, r.status === 200 ? `Feed tx=#${r.txId}` : `HTTP ${r.status}`);
            return;
          }
          const r = await engine.request({ method, path, query });
          if (r.status >= 200 && r.status < 300) {
            const body = JSON.parse(r.body);
            if (path.endsWith("/like") || path.endsWith("/bookmark")) {
              await pushFeedToVm(lastFeedQuery);
            }
            ctx.complete(0, `${path.split("/").pop()} ok (tx=#${body.tx_id ?? r.txId})`);
          } else {
            ctx.complete(-r.status, `HTTP ${r.status}`);
          }
        } catch (e) {
          ctx.complete(-1, String(e?.message || e).slice(0, 120));
        }
      },
    },
  });

  const origDestroy = host.destroy.bind(host);
  host.destroy = () => {
    for (const t of pendingTimers) clearT(t);
    pendingTimers.clear();
    origDestroy();
  };
  host.pushFeedToVm = pushFeedToVm;
  return host;
}

async function fetchBytes(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${url}`);
  return new Uint8Array(await r.arrayBuffer());
}

async function fetchText(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${url}`);
  return r.text();
}

export async function bootPlayground() {
  const doc = document;
  const win = window;
  const statusDot = doc.getElementById("pg-status-dot");
  const statusText = doc.getElementById("pg-status-text");
  const statusMetrics = doc.getElementById("pg-status-metrics");
  const errBanner = doc.getElementById("pg-error-banner");
  const netList = doc.getElementById("pg-net-list");
  const netDetail = doc.getElementById("pg-net-detail");
  const dbCards = doc.getElementById("pg-db-cards");
  const sqlOut = doc.getElementById("pg-sql-out");
  const ssrMeta = doc.getElementById("pg-ssr-meta");
  const ssrFrame = doc.getElementById("pg-ssr-frame");
  const ssrRaw = doc.getElementById("pg-ssr-raw");
  const mount = doc.getElementById("app");

  function setStatus(kind, msg, metrics = "") {
    statusDot.className = `pg-status-dot pg-dot-${kind}`;
    statusText.textContent = msg;
    if (metrics !== undefined) statusMetrics.textContent = metrics;
    if (kind === "err") {
      errBanner.textContent = msg;
      errBanner.classList.remove("pg-hidden");
    } else {
      errBanner.classList.add("pg-hidden");
    }
  }

  function renderDbCards(stats) {
    if (!stats) return;
    const st = engine.getStorageStats();
    const items = [
      ["MVCC tx_id", `#${stats.tx_id}`],
      ["Posts", stats.posts],
      ["Comments", stats.comments],
      ["Total Likes", stats.total_likes],
      ["AlienGraph Edges", stats.graph_bookmarks],
      ["ADBC Ckpt", `${st.ckptBytes} B`],
      ["ADBW WAL", `${st.walBytes} B`],
      ["like_step", `+${stats.like_step}`],
    ];
    dbCards.replaceChildren(...items.map(([k, v]) => {
      const c = mkEl(doc, "div", "pg-db-card");
      c.append(mkEl(doc, "span", "pg-db-card-k", k), mkEl(doc, "span", "pg-db-card-v", String(v)));
      return c;
    }));
  }

  function renderSqlResult(parsed) {
    sqlOut.replaceChildren();
    if (!parsed.ok) {
      sqlOut.append(mkEl(doc, "div", "", `SQL error: ${parsed.error}`));
      return;
    }
    const tbl = mkEl(doc, "table", "pg-sql-table");
    const thead = mkEl(doc, "thead");
    const hr = mkEl(doc, "tr");
    for (const c of parsed.cols || []) hr.append(mkEl(doc, "th", "", c));
    thead.append(hr);
    const tbody = mkEl(doc, "tbody");
    for (const row of parsed.rows || []) {
      const tr = mkEl(doc, "tr");
      for (const cell of row) tr.append(mkEl(doc, "td", "", String(cell)));
      tbody.append(tr);
    }
    tbl.append(thead, tbody);
    sqlOut.append(tbl);
  }

  const netLog = [];
  function recordNet(entry) {
    netLog.unshift(entry);
    if (netLog.length > 40) netLog.pop();
    const row = mkEl(doc, "div", "pg-net-row");
    const codeCls = entry.status < 300 ? "pg-code-2xx" : entry.status < 500 ? "pg-code-4xx" : "pg-code-5xx";
    row.append(
      mkEl(doc, "span", `pg-net-code ${codeCls}`, String(entry.status)),
      mkEl(doc, "span", "", entry.method),
      mkEl(doc, "span", "pg-net-path", entry.path),
      mkEl(doc, "span", "pg-net-ms", `${entry.ms.toFixed(1)}ms`),
    );
    row.addEventListener("click", () => {
      let pretty = entry.body;
      try { pretty = JSON.stringify(JSON.parse(entry.body), null, 2); } catch { /* raw html */ }
      netDetail.textContent = `${entry.method} ${entry.path}  [${entry.status}]  route=${entry.route}  tx=#${entry.txId}  (${entry.ms.toFixed(1)} ms)\n\n${pretty}`;
    });
    netList.prepend(row);
    while (netList.children.length > 40) netList.lastChild.remove();
    if (entry.stats) renderDbCards(entry.stats);
  }

  const [vmBytes, compBytes, backBytes, initAmbc, defaultUiSrc, defaultBackendSrc] = await Promise.all([
    fetchBytes(meta("ap-vm-wasm")),
    fetchBytes(meta("ap-compiler-wasm")),
    fetchBytes(meta("ap-backend-wasm")),
    fetchBytes(meta("ap-initial-ambc")),
    fetchText(meta("ap-ui-src")),
    fetchText(meta("ap-backend-src")),
  ]);

  const engine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes,
    backendWasmBytes: backBytes,
    onNetwork: recordNet,
    onCdc: () => host?.pushFeedToVm?.(),
  });
  await engine.init(defaultBackendSrc);

  const presets = buildPresets(defaultUiSrc, defaultBackendSrc);
  const files = { ui: presets.default.ui, backend: presets.default.backend, sql: presets.default.sql };
  let activeTab = "ui";
  let currentAmbc = initAmbc;
  let currentSchemaHash = engine.compileUi(files.ui).schemaHash || "";
  let host = null;
  let lastSsrPostId = 24;

  async function refreshSsr(pid = lastSsrPostId) {
    lastSsrPostId = pid;
    const r = await engine.request({ method: "GET", path: `/p/${pid}` });
    ssrMeta.textContent = `GET /p/${pid} -> HTTP ${r.status} (${r.ms.toFixed(1)} ms) via exp.web.html SafeHtml`;
    ssrRaw.textContent = r.body;
    ssrFrame.srcdoc = `<!doctype html><html><head><meta charset="utf-8"><title>AlienWeb SafeHtml SSR</title></head><body>${r.body}</body></html>`;
  }

  async function mountVm(ambcBytes) {
    if (host) host.destroy();
    mount.replaceChildren();
    const { instance } = await WebAssembly.instantiate(vmBytes, {});
    host = createLiveAlienPicHost({
      vmInstance: instance,
      mount,
      engine,
      assetBase: meta("ap-assets"),
      onOpenSsr: (pid) => {
        switchInsp("ssr");
        refreshSsr(pid);
      },
    });
    host.start(ambcBytes);
  }

  await mountVm(currentAmbc);
  win.addEventListener("resize", () => host?.viewport());
  await refreshSsr(24);

  let applyChain = Promise.resolve();
  let lastAppliedUiSrc = files.ui;

  async function applyUiSource(source) {
    setStatus("busy", "Compiling alienpic.aln in Wasm...");
    const res = engine.compileUi(source);
    if (!res.ok) {
      setStatus("err", `UI compile error: ${res.error}`, `${res.ms.toFixed(1)} ms`);
      return false;
    }
    currentAmbc = res.ambc;
    lastAppliedUiSrc = source;
    if (host && res.schemaHash && res.schemaHash === currentSchemaHash) {
      const rc = hotReload(host, res.ambc);
      if (rc >= 0) {
        setStatus("ok", "Hot-reloaded alienpic.aln (state preserved!)",
          `${res.ms.toFixed(1)} ms · ${res.ambc.length} B AMBC · schema ${res.schemaHash.slice(0, 8)}`);
        return true;
      }
    }
    currentSchemaHash = res.schemaHash;
    await mountVm(res.ambc);
    setStatus("ok", "Recompiled & remounted alienpic.aln (new State schema)",
      `${res.ms.toFixed(1)} ms · ${res.ambc.length} B AMBC · schema ${res.schemaHash.slice(0, 8)}`);
    return true;
  }

  function applyActiveTab(source) {
    const tab = activeTab;
    const next = applyChain.then(async () => {
      files[tab] = source;
      if (tab === "ui") {
        await applyUiSource(source);
      } else if (tab === "backend") {
        setStatus("busy", "Validating backend.aln via exp.web.router...");
        const chk = engine.setBackendSrc(source);
        if (!chk.ok) {
          setStatus("err", `backend.aln error: ${chk.error}`, `${chk.ms.toFixed(1)} ms`);
          return;
        }
        await host?.pushFeedToVm?.();
        await refreshSsr(lastSsrPostId);
        setStatus("ok", `Applied backend.aln live (${chk.routes} custom routes, like_step=+${chk.like_step})`,
          `${chk.ms.toFixed(1)} ms · sort=${chk.default_sort}`);
      } else if (tab === "sql") {
        setStatus("busy", "Running SQL on AlienDB Wasm...");
        const r = await engine.request({ method: "POST", path: "/api/sql", body: JSON.stringify({ sql: source.trim() }) });
        const parsed = JSON.parse(r.body);
        switchInsp("db");
        renderSqlResult(parsed);
        if (!parsed.ok) {
          setStatus("err", `SQL error: ${parsed.error}`, `${r.ms.toFixed(1)} ms`);
          return;
        }
        if (r.sseEvent) {
          await host?.pushFeedToVm?.();
        }
        setStatus("ok", `SQL OK (${parsed.affected} row(s), AlienDB tx=#${r.txId})`, `${r.ms.toFixed(1)} ms`);
      }
    });
    applyChain = next.catch(() => {});
    return next;
  }

  const autoChk = doc.getElementById("pg-auto-reload");
  const editor = createCodeEditor({
    doc,
    textarea: doc.getElementById("pg-textarea"),
    highlightEl: doc.getElementById("pg-highlight"),
    highlightCodeEl: doc.getElementById("pg-highlight-code"),
    gutterEl: doc.getElementById("pg-gutter"),
    onRun: (v) => applyActiveTab(v),
    onChange: (v) => {
      files[activeTab] = v;
      if (autoChk.checked && activeTab !== "sql") applyActiveTab(v);
    },
  });
  editor.setValue(files.ui, "aln");
  setStatus("ok", "Ready: edit alienpic.aln, backend.aln, or console.sql!",
    `${initAmbc.length} B AMBC · schema ${currentSchemaHash.slice(0, 8)}`);

  function switchTab(tab) {
    files[activeTab] = editor.getValue();
    activeTab = tab;
    for (const b of doc.querySelectorAll(".pg-editor-pane .pg-tab")) {
      const on = b.dataset.tab === tab;
      b.classList.toggle("pg-tab-active", on);
      b.setAttribute("aria-selected", on ? "true" : "false");
    }
    editor.setValue(files[tab], tab === "sql" ? "sql" : "aln");
  }

  function switchInsp(name) {
    for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) {
      b.classList.toggle("pg-tab-active", b.dataset.insp === name);
    }
    for (const id of ["net", "db", "ssr"]) {
      doc.getElementById(`pg-insp-${id}`).classList.toggle("pg-hidden", id !== name);
    }
  }

  for (const b of doc.querySelectorAll(".pg-editor-pane .pg-tab")) {
    b.addEventListener("click", () => switchTab(b.dataset.tab));
  }
  for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) {
    b.addEventListener("click", () => switchInsp(b.dataset.insp));
  }

  doc.getElementById("pg-run-btn").addEventListener("click", () => applyActiveTab(editor.getValue()));
  doc.getElementById("pg-revert-tab-btn").addEventListener("click", () => {
    files[activeTab] = presets.default[activeTab];
    editor.setValue(files[activeTab], activeTab === "sql" ? "sql" : "aln");
    applyActiveTab(files[activeTab]);
  });
  doc.getElementById("pg-reset-db-btn").addEventListener("click", async () => {
    const stats = await engine.resetDb();
    renderDbCards(stats);
    await host?.pushFeedToVm?.();
    await refreshSsr(24);
    setStatus("ok", "AlienDB reset to clean seed snapshot (IndexedDB cleared)");
  });
  function setPlatform(os) {
    const mode = os === "android" ? "android" : "ios";
    const shell = doc.getElementById("pg-phone-shell");
    const appEl = doc.getElementById("app");
    if (shell) shell.dataset.amPlatform = mode;
    if (appEl) appEl.dataset.amPlatform = mode;
    for (const b of doc.querySelectorAll(".pg-os-btn")) {
      const on = b.dataset.os === mode;
      b.classList.toggle("pg-os-active", on);
      b.setAttribute("aria-pressed", on ? "true" : "false");
    }
    host?.viewport();
  }
  for (const b of doc.querySelectorAll(".pg-os-btn")) {
    b.addEventListener("click", () => setPlatform(b.dataset.os));
  }
  doc.getElementById("pg-viewport-btn").addEventListener("click", (ev) => {
    const shell = doc.getElementById("pg-phone-shell");
    const full = shell.classList.toggle("pg-shell-full");
    ev.target.textContent = full ? "Phone Frame" : "Full Width";
    host?.viewport();
  });
  doc.getElementById("pg-ssr-refresh-btn").addEventListener("click", () => refreshSsr(lastSsrPostId));
  doc.getElementById("pg-test-route-btn").addEventListener("click", async () => {
    const raw = doc.getElementById("pg-test-path").value.trim() || "/api/stats";
    const qpos = raw.indexOf("?");
    const path = qpos >= 0 ? raw.slice(0, qpos) : raw;
    const query = qpos >= 0 ? raw.slice(qpos + 1) : "";
    const r = await engine.request({ method: "GET", path, query });
    switchInsp("net");
    let pretty = r.body;
    try { pretty = JSON.stringify(JSON.parse(r.body), null, 2); } catch { /* html */ }
    netDetail.textContent = `GET ${raw}  [${r.status}]  route=${r.route}  (${r.ms.toFixed(1)} ms)\n\n${pretty}`;
  });
  doc.getElementById("pg-preset").addEventListener("change", async (ev) => {
    const p = presets[ev.target.value];
    if (!p) return;
    files.ui = p.ui;
    files.backend = p.backend;
    files.sql = p.sql;
    engine.setBackendSrc(files.backend);
    if (files.ui !== lastAppliedUiSrc) {
      await applyChain.then(() => applyUiSource(files.ui));
    }
    switchTab(p.tab);
    await applyActiveTab(files[p.tab]);
    if (p.tab === "ui") {
      await host?.pushFeedToVm?.();
    } else if (p.testPath) {
      doc.getElementById("pg-test-path").value = p.testPath;
      doc.getElementById("pg-test-route-btn").click();
    }
  });

  win.__alienPicPlayground = { engine, getHost: () => host, applyActiveTab, switchTab, setPlatform };
}

if (typeof document !== "undefined" && meta("ap-vm-wasm")) {
  bootPlayground().catch((e) => console.error("playground boot failed", e));
}
