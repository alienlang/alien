// tests/web/alienpic_playground_e2e_shim.mjs -- Thin Node/Bun V8/JSC Wasm+DOM host shim for tests/web/alienpic_playground_e2e_test.aln.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [, , DIST, REPO_ROOT] = process.argv;
const TE = new TextEncoder();
const TD = new TextDecoder();
const flush = (ms = 25) => new Promise((r) => setTimeout(r, ms));
const tryCall = (fn) => { try { return { ok: true, v: fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), name: e?.name || "" }; } };
const tryAsync = async (fn) => { try { return { ok: true, v: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), name: e?.name || "" }; } };

class FakeEl {
  constructor(tag, doc) {
    this.tagName = tag.toUpperCase(); this.doc = doc;
    this.style = { setProperty(k, v) { this[k] = v; }, removeProperty(k) { delete this[k]; } };
    this.dataset = {}; this.attrs = new Map(); this.children = []; this.parentNode = null;
    this.listeners = new Map(); this._text = ""; this.className = ""; this.id = "";
    this.scrollTop = 0; this.clientWidth = 390; this.clientHeight = 844; this.value = ""; this.src = "";
  }
  get textContent() { return this._text || this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this._text = String(v); }
  setAttribute(k, v) { this.attrs.set(k, String(v)); }
  getAttribute(k) { return this.attrs.get(k) ?? null; }
  removeAttribute(k) { this.attrs.delete(k); }
  appendChild(c) {
    if (c.isFrag) { for (const x of [...c.children]) this.appendChild(x); c.children = []; return c; }
    if (c.parentNode) c.parentNode.removeChild(c);
    c.parentNode = this; this.children.push(c); return c;
  }
  append(...xs) { for (const x of xs) this.appendChild(typeof x === "string" ? this.doc.createTextNode(x) : x); }
  removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) { this.children.splice(i, 1); c.parentNode = null; } return c; }
  remove() { this.parentNode?.removeChild(this); }
  replaceChildren(...xs) { for (const c of this.children) c.parentNode = null; this.children = []; this.append(...xs); }
  addEventListener(type, fn, opts) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
    opts?.signal?.addEventListener?.("abort", () => this.listeners.get(type)?.delete(fn));
  }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(ev) {
    ev.target ??= this; ev.currentTarget = this; ev.preventDefault ??= () => {}; ev.stopPropagation ??= () => {};
    for (const fn of [...(this.listeners.get(ev.type) || [])]) fn(ev);
    return true;
  }
  getBoundingClientRect() { return { left: 0, top: 0, width: this.clientWidth, height: this.clientHeight, right: this.clientWidth, bottom: this.clientHeight }; }
  getContext() { return { font: "", measureText: (s) => ({ width: String(s).length * 7.5 }) }; }
  querySelectorAll() { return []; }
  focus() { this.doc.activeElement = this; }
}

function makeFakeEnv() {
  const doc = {
    body: null, documentElement: null, activeElement: null,
    createElement: (tag) => new FakeEl(tag, doc), createElementNS: (_ns, tag) => new FakeEl(tag, doc),
    createTextNode: (t) => { const n = new FakeEl("#text", doc); n._text = String(t); return n; },
    createDocumentFragment: () => { const f = new FakeEl("#frag", doc); f.isFrag = true; return f; },
    addEventListener() {}, removeEventListener() {}, querySelector: () => null,
  };
  doc.documentElement = new FakeEl("html", doc); doc.body = new FakeEl("body", doc);
  const win = {
    document: doc, innerWidth: 390, innerHeight: 844, devicePixelRatio: 2,
    visualViewport: { width: 390, height: 844, addEventListener() {}, removeEventListener() {} },
    navigator: { userActivation: { isActive: true }, vibrate() {} },
    history: { state: null, pushState(s) { this.state = s; }, replaceState(s) { this.state = s; }, back() {} },
    addEventListener() {}, removeEventListener() {}, setTimeout, clearTimeout,
  };
  return { doc, win };
}
function findEls(root, pred, out = []) {
  if (pred(root)) out.push(root);
  for (const c of root.children || []) findEls(c, pred, out);
  return out;
}

const imp = (f) => import(pathToFileURL(path.join(DIST, f)).href);
const { createPlaygroundEngine, validateAgentToolCall } = await imp("playground_engine.mjs");
const { buildPresets, highlightInto, WAREHOUSE_PRESETS } = await imp("playground_editor.mjs");
const { createLiveAlienPicHost, buildMultipartBody, packFeedItemEvent, renderFunnelChartSvg, renderMlCurveSvg } = await imp("playground_app.mjs");
const { hotReload } = await imp("am_web_dev_client.mjs");
const { TextMeasurer } = await imp("alien_touch_web.mjs");
const { createPackManager, bytesToBase64 } = await imp("playground_packs.mjs");
const { createWarehouseClient } = await imp("playground_wh_client.mjs");
const { createAlienOsHost, OS_R, OS_W, OS_G } = await imp("playground_os_host.mjs");
const { createAlienOsUi, formatRightsMask } = await imp("playground_os_ui.mjs");
const { assertWasmRegion, assertDisjointRegions, readWasmCString, createStatelessWasmCaller, createTrustedWorkerUrl, assignTrustedSsrSrcdoc } = await imp("playground_wasm_rt.mjs");
const { encodeShareHash, decodeShareHash, SHARE_MAX_DECODED_BYTES } = await imp("playground_share.mjs");
const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };

const vmBytes = fs.readFileSync(path.join(DIST, "alien_touch_vm_dev.wasm"));
const compBytes = fs.readFileSync(path.join(DIST, "alien_touch_compiler.wasm"));
const backBytes = fs.readFileSync(path.join(DIST, "alienpic_backend.wasm"));
const osWasmBytes = fs.readFileSync(path.join(DIST, "alien_os.wasm"));
const initAmbc = fs.readFileSync(path.join(DIST, "alienpic_live.ambc"));
const uiSrc = fs.readFileSync(path.join(DIST, "alienpic_live.aln"), "utf8");
const backendSrc = fs.readFileSync(path.join(DIST, "backend_default.aln"), "utf8");
const modelDefaultSrc = fs.readFileSync(path.join(DIST, "model_default.aln"), "utf8");
const manifest = JSON.parse(fs.readFileSync(path.join(DIST, "packs/manifest.json"), "utf8"));
const packBytes = {};
for (const [k, ent] of Object.entries(manifest.packs)) {
  packBytes[k] = new Uint8Array(fs.readFileSync(path.join(DIST, "packs", ent.file)));
}
const uB64 = bytesToBase64(packBytes.users_dim_200);
const a500B64 = bytesToBase64(packBytes.account_events_500);
const e1500B64 = bytesToBase64(packBytes.engagement_events_1500);
const a10kB64 = bytesToBase64(packBytes.account_events_10k);
const e40kB64 = bytesToBase64(packBytes.engagement_events_40k);
const recB64 = bytesToBase64(packBytes.recsys_pretrained);
const llmB64 = bytesToBase64(packBytes.alienpic_agent_llm_q8);

async function makeWasmJsonCaller(wasmPath) {
  const mod = await WebAssembly.compile(fs.readFileSync(wasmPath));
  let exp = new WebAssembly.Instance(mod, {}).exports;
  const RECYCLE = 24 * 1024 * 1024;
  return (fnName, inBytes, cap = 524288) => {
    if (exp.memory.buffer.byteLength >= RECYCLE || (inBytes.length >= 262144 && exp.memory.buffer.byteLength >= 8 * 1024 * 1024)) {
      exp = new WebAssembly.Instance(mod, {}).exports;
    }
    const ip = exp.alien_wasm_alloc(Math.max(1, inBytes.length));
    new Uint8Array(exp.memory.buffer, ip, inBytes.length).set(inBytes);
    let op = exp.alien_wasm_alloc(cap);
    try {
      let rc = Number(exp[fnName](ip, BigInt(inBytes.length), op, BigInt(cap)));
      if (rc <= -2) {
        exp.alien_wasm_free(op, cap); cap = -rc - 1; op = exp.alien_wasm_alloc(cap);
        rc = Number(exp[fnName](ip, BigInt(inBytes.length), op, BigInt(cap)));
      }
      if (rc <= 0) throw new Error(`${fnName} failed with rc=${rc}`);
      return JSON.parse(TD.decode(new Uint8Array(exp.memory.buffer, op, rc)));
    } finally {
      exp.alien_wasm_free(ip, Math.max(1, inBytes.length)); exp.alien_wasm_free(op, cap);
      if (exp.memory.buffer.byteLength >= RECYCLE) exp = new WebAssembly.Instance(mod, {}).exports;
    }
  };
}

const persisted = new Map();
const sharedStore = {
  async get(k) { return persisted.has(k) ? persisted.get(k) : null; },
  async set(k, v) { persisted.set(k, v); },
  async del(k) { persisted.delete(k); },
  async clear() { persisted.clear(); },
};
const { doc, win } = makeFakeEnv();
const mount = doc.createElement("div");
doc.body.appendChild(mount);
const engine = await createPlaygroundEngine({ compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: sharedStore, onNetwork() {} });
await engine.init(backendSrc);
const whCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_warehouse.wasm"));
const mlCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_ml.wasm"));
const llmCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_llm.wasm"));
let lastFunnel = [];

async function runCoreAndRedTeam(c) {
  const { instance: vmInst } = await WebAssembly.instantiate(vmBytes, {});
  const host = createLiveAlienPicHost({
    vmInstance: vmInst, mount, engine, assetBase: "./assets/", win, doc,
    measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: String(s).length * 7.5 }) }, segmenter: fakeSeg }),
    raf: (fn) => setTimeout(fn, 0),
  });
  const startRc = host.start(new Uint8Array(initAmbc));
  await flush(60);
  const initLiveCnt = findEls(mount, (e) => e.textContent.includes("AlienPic Live")).length;
  const likeBtns = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like "));
  const firstLikeBefore = parseInt(likeBtns[0]?.textContent.replace("Like ", "") || "0", 10);
  const walBeforeClick = engine.getStorageStats().walBytes;
  likeBtns[0]?.dispatchEvent({ type: "click", isTrusted: true });
  await flush(80);
  const likeBtnsAfter = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like "));
  const firstLikeAfter = parseInt(likeBtnsAfter[0]?.textContent.replace("Like ", "") || "0", 10);
  const walAfterClick = engine.getStorageStats().walBytes;

  const presets = buildPresets(uiSrc, backendSrc);
  const c0 = engine.compileUi(uiSrc);
  const c1 = engine.compileUi(presets.cyberpunk.ui);
  const hrRc = hotReload(host, c1.ambc);
  await flush(30);
  const neonCnt = findEls(mount, (e) => e.textContent.includes("NEON::ALIENPIC")).length;
  const likeBtnsAfterHr = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like ")).length;
  const cBad = engine.compileUi(c.badUiSrc);
  const vmStateAfterBad = host.state;
  const cNewSchema = engine.compileUi(uiSrc.replace("(ts str))", "(toast str))").replaceAll("State-ts", "State-toast"));

  const chkSuper = engine.setBackendSrc(presets.superlikes.backend);
  await host.pushFeedToVm(); await flush(30);
  const topFeed = JSON.parse((await engine.request({ method: "GET", path: "/api/feed" })).body);
  const targetId = topFeed.posts[0].id, likesBefore = topFeed.posts[0].likes;
  const likeResp = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like` });
  const chkAuth = engine.setBackendSrc(presets.auth_route.backend);
  const rej = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like`, useAuth: false });
  const okAuth = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like`, useAuth: true });
  const lb = await engine.request({ method: "GET", path: "/api/leaderboard" });
  const chkBad = engine.checkBackend(c.dupRouteSrc);

  const binaryJpeg = new Uint8Array(c.jpegBytes);
  const mp = buildMultipartBody({ world: "Titan", caption: c.xssCaption, photoBytes: binaryJpeg });
  const up = await engine.request({ method: "POST", path: "/api/posts", contentType: mp.contentType, bodyBytes: mp.bodyBytes });
  const newPostId = JSON.parse(up.body).id;
  const storedUrl = engine.getMediaUrl(`u_${newPostId}`) || "";
  const decodedHex = storedUrl.includes(",") ? Buffer.from(storedUrl.split(",")[1], "base64").toString("hex") : "";
  const ssr = await engine.request({ method: "GET", path: `/p/${newPostId}` });

  const reqAql = async (eng, aql) => {
    const r = await eng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql }) });
    return { status: r.status, body: JSON.parse(r.body) };
  };
  const showT = await reqAql(engine, "(tables)");
  const rawSql = await reqAql(engine, c.rawSql);
  const ins = await reqAql(engine, presets.aql_boost.aql);
  const upd = await reqAql(engine, c.updAql);

  const engine2 = await createPlaygroundEngine({ compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: sharedStore });
  await engine2.init(backendSrc);
  const selReload = await reqAql(engine2, c.selAql);
  const grpRes = await reqAql(engine2, c.grpAql);
  const rendRes = await reqAql(engine2, c.rendAql);
  const ddlRes = await reqAql(engine2, c.ddlAql);
  const wideRes = await reqAql(engine2, c.wideAndAql);

  const recChk = engine2.setBackendSrc(c.deepRecSrc);
  const recResp = await engine2.request({ method: "GET", path: "/api/deep-rec" });
  const tailChk = engine2.setBackendSrc(c.tailRecSrc);
  const tailResp = await engine2.request({ method: "GET", path: "/api/tail-rec" });
  const deepChk = engine2.setBackendSrc(c.deepNestedSrc);
  const deepLetResp = await engine2.request({ method: "GET", path: "/api/deep-let" });
  const deepCondResp = await engine2.request({ method: "GET", path: "/api/deep-cond" });
  const mulOvfResp = await engine2.request({ method: "GET", path: "/api/mul-ovf" });
  const negOvfResp = await engine2.request({ method: "GET", path: "/api/neg-ovf" });
  engine2.setBackendSrc(presets.auth_route.backend);
  const delRes = await reqAql(engine2, c.delAql);

  const { instance: beInst } = await WebAssembly.instantiate(backBytes, {});
  const be = beInst.exports;
  const bundleNow = persisted.get("db_bundle");
  const cin = TE.encode(JSON.stringify({ manifest_b64: bundleNow.manifest_b64, ckpt_b64: bundleNow.ckpt_b64, wal_b64: bundleNow.wal_b64 }));
  const cinPtr = be.alien_wasm_alloc(cin.length);
  new Uint8Array(be.memory.buffer, cinPtr, cin.length).set(cin);
  const coutPtr = be.alien_wasm_alloc(65536);
  const crc = Number(be.backend_compact(cinPtr, BigInt(cin.length), coutPtr, 65536n));
  const compacted = crc > 0 ? JSON.parse(TD.decode(new Uint8Array(be.memory.buffer, coutPtr, crc))) : { ok: false };
  const compactedWalLen = compacted.ok ? Buffer.from(compacted.wal_b64, "base64").length : -1;
  if (compacted.ok) persisted.set("db_bundle", { manifest_b64: compacted.manifest_b64, ckpt_b64: compacted.ckpt_b64, wal_b64: compacted.wal_b64 });
  const engine3 = await createPlaygroundEngine({ compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: sharedStore });
  await engine3.init(backendSrc);
  const postCheck = JSON.parse((await engine3.request({ method: "GET", path: `/api/posts/${newPostId}` })).body);
  engine3.close();
  const rt = await runRedTeam(c, engine2, reqAql);
  host.destroy(); engine2.close();
  return {
    startRc, initLiveCnt, likeCount: likeBtns.length, firstLikeBefore, firstLikeAfter, walBeforeClick, walAfterClick,
    cyberUi: presets.cyberpunk.ui, c0Ok: c0.ok, c0Hash: c0.schemaHash, c1Ok: c1.ok, c1Hash: c1.schemaHash, c1Ms: c1.ms,
    hrRc, neonCnt, likeBtnsAfterHr, cBadOk: cBad.ok, cBadErr: cBad.error || "", vmStateAfterBad,
    cNewOk: cNewSchema.ok, cNewHash: cNewSchema.schemaHash, cNewErr: cNewSchema.error || "",
    chkSuper, topCap0: topFeed.posts[0].caption, topLikes0: topFeed.posts[0].likes, topLikes1: topFeed.posts[1].likes,
    likesBefore, likeStatus: likeResp.status, likeBodyLikes: JSON.parse(likeResp.body).likes,
    chkAuthOk: chkAuth.ok, rejStatus: rej.status, okAuthStatus: okAuth.status, lbStatus: lb.status, lbMode: JSON.parse(lb.body).mode, chkBadOk: chkBad.ok,
    upStatus: up.status, newPostId, storedUrlPfx: storedUrl.slice(0, 23), decodedHex, ssrStatus: ssr.status, ssrBody: ssr.body,
    showT, rawSql, ins, upd, selReload, grpRes, rendRes, ddlRes, wideRes,
    recChkOk: recChk.ok, recStatus: recResp.status, recBody: recResp.body,
    tailChkOk: tailChk.ok, tailStatus: tailResp.status, tailBody: tailResp.body,
    deepChkOk: deepChk.ok, deepLetStatus: deepLetResp.status, deepLetBody: deepLetResp.body,
    deepCondStatus: deepCondResp.status, deepCondBody: deepCondResp.body,
    mulOvfStatus: mulOvfResp.status, mulOvfBody: mulOvfResp.body, negOvfStatus: negOvfResp.status, negOvfBody: negOvfResp.body,
    delRes, hasBundle: Boolean(bundleNow?.manifest_b64 && bundleNow?.ckpt_b64), crc, compactedOk: compacted.ok, compactedWalLen,
    postCheckId: postCheck.post?.id ?? -1, ...rt,
  };
}

async function runRedTeam(c, engine2, reqAql) {
  const bigJpeg = new Uint8Array(780 * 1024);
  bigJpeg[0] = 0xff; bigJpeg[1] = 0xd8; bigJpeg[bigJpeg.length - 2] = 0xff; bigJpeg[bigJpeg.length - 1] = 0xd9;
  for (let i = 2; i < bigJpeg.length - 2; i += 4096) bigJpeg[i] = (i >> 8) & 0xff;
  const bigMp = buildMultipartBody({ world: "Europa", caption: "Large photo test", photoBytes: bigJpeg });
  const bigUp = await engine2.request({ method: "POST", path: "/api/posts", contentType: bigMp.contentType, bodyBytes: bigMp.bodyBytes });
  const bigId = JSON.parse(bigUp.body).id;
  const bigStoredLen = Buffer.from(engine2.getMediaUrl(`u_${bigId}`).split(",")[1], "base64").length;
  const pBefore = JSON.parse((await engine2.request({ method: "GET", path: `/api/posts/${bigId}` })).body).post.likes;
  const conc = await Promise.all([0, 1, 2, 3].map(() => engine2.request({ method: "POST", path: `/api/posts/${bigId}/like` })));
  const pAfter = JSON.parse((await engine2.request({ method: "GET", path: `/api/posts/${bigId}` })).body).post.likes;

  const strictAuthBe = backendSrc.replace("(config :require-auth nil)", "(config :require-auth t)") + '\n(route "POST" "/api/custom-write" (json-obj "user" (current-user)))\n';
  const strictChk = engine2.setBackendSrc(strictAuthBe);
  const dmlUnauth = (await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(delete posts :where (= id 1))"}', useAuth: false })).status;
  const customUnauth = (await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: false })).status;
  const authedCustom = await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: true });
  const negAqlStatuses = [];
  for (const q of c.negAqls) negAqlStatuses.push((await engine2.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: q }) })).status);
  const likePrefix = await reqAql(engine2, c.likePrefixAql);
  const likeNoMatch = await reqAql(engine2, c.likeNoMatchAql);

  const advChk = engine2.setBackendSrc(c.advBeSrc);
  const boomStatus = (await engine2.request({ method: "GET", path: "/api/boom" })).status;
  const eqRes = JSON.parse((await engine2.request({ method: "GET", path: "/api/eq" })).body);
  const orphanBm = (await engine2.request({ method: "POST", path: "/api/posts/99999/bookmark" })).status;
  const orphanCm = (await engine2.request({ method: "POST", path: "/api/posts/99999/comments", body: '{"body":"hi"}' })).status;
  const rlChk = engine2.setBackendSrc("(config :rate-limit-cap 1)");
  const rlStatus = (await engine2.request({ method: "GET", path: "/api/feed" })).status;
  const packed = packFeedItemEvent(c.packInput);

  const codeEl = doc.createElement("code");
  highlightInto(doc, codeEl, c.hlAln, "aln");
  const alnClasses = [...new Set(codeEl.children.map((x) => x.className).filter(Boolean))];
  highlightInto(doc, codeEl, c.hlAql, "aln");
  const aqlClasses = [...new Set(codeEl.children.map((x) => x.className).filter(Boolean))];
  return {
    bigUpStatus: bigUp.status, bigStoredLen, bigExpectedLen: bigJpeg.length, pBefore, pAfter, concStatuses: conc.map((r) => r.status),
    strictChkOk: strictChk.ok, dmlUnauth, customUnauth, authedCustomStatus: authedCustom.status, authedCustomUser: JSON.parse(authedCustom.body).user,
    negAqlStatuses, likePrefixRows: likePrefix.body.rows || [], likeNoMatchLen: (likeNoMatch.body.rows || []).length,
    advChkOk: advChk.ok, boomStatus, eqRes, orphanBm, orphanCm, rlChkOk: rlChk.ok, rlStatus, packed, alnClasses, aqlClasses,
  };
}

async function runWarehouse(c) {
  const sum50k = whCall("wh_summary_fast", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64 })));
  lastFunnel = sum50k.funnel || [];
  const presetResults = [];
  for (const [k, aql] of Object.entries(WAREHOUSE_PRESETS)) {
    const r2k = whCall("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql })));
    const r50k = whCall("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64, aql })));
    presetResults.push({ key: k, aql, ok2k: r2k.ok, rows2k: r2k.rows || [], rsql2k: r2k.rendered_sql || "", ok50k: r50k.ok, rows50kLen: (r50k.rows || []).length, rsql50kLen: (r50k.rendered_sql || "").length });
  }
  const qResults = c.queries.map((q) => {
    const aP = q.full ? a10kB64 : a500B64, eP = q.full ? e40kB64 : e1500B64;
    const r = whCall("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: aP, engagement_events_b64: eP, aql: q.aql })));
    return { ok: r.ok, cols: r.cols || [], rowsLen: (r.rows || []).length, row0: (r.rows || [])[0] ?? null, rsql: r.rendered_sql || "", err: r.error || "" };
  });
  const badDw = packBytes.users_dim_200.slice(); badDw[badDw.length - 1] ^= 0xff;
  const badDwOk = whCall("wh_validate_import", badDw).ok;

  let whSpawnCount = 0, hangFirst = true, injectStale = false, failNextReset = false;
  const whDelta = { state: { resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] } };
  const mockStore = {
    async read() { return structuredClone(whDelta.state); },
    async appendAtomic(table, row, expectedEpoch, maxRows = 1000, deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) throw new Error("WH_DEADLINE: append aborted");
      if ((whDelta.state.resetEpoch | 0) !== (expectedEpoch | 0)) return { committed: false, state: structuredClone(whDelta.state) };
      const nextId = (whDelta.state.nextEventId || 900000) + 1;
      const key = table === "account_events" ? "accountDeltas" : "engagementDeltas";
      whDelta.state.stateRev = (whDelta.state.stateRev | 0) + 1; whDelta.state.nextEventId = nextId;
      whDelta.state[key] = [...(whDelta.state[key] || []), { ...row, event_id: nextId, _epoch: whDelta.state.resetEpoch | 0 }].slice(-maxRows);
      return { committed: true, state: structuredClone(whDelta.state) };
    },
    async bumpEpochReset(deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) throw new Error("WH_DEADLINE: reset aborted");
      whDelta.state = { resetEpoch: whDelta.state.resetEpoch + 1, stateRev: (whDelta.state.stateRev | 0) + 1, nextEventId: whDelta.state.nextEventId || 900000, accountDeltas: [], engagementDeltas: [] };
      return structuredClone(whDelta.state);
    },
  };
  const whClient = createWarehouseClient({
    deltaStore: mockStore, attemptTimeoutMs: 120, totalDeadlineMs: 1500, maxRecoverySpawns: 2,
    createWorker: (gen) => {
      whSpawnCount++; let wCatalog = {}, wEpoch = 1, wRev = 0, dead = false;
      const w = { onmessage: null, onerror: null, terminate() { dead = true; }, postMessage(msg) {
        if (dead) return;
        setTimeout(() => {
          if (dead) return;
          if (msg.type === "INIT") { wEpoch = msg.resetEpoch; wRev = msg.catalogRev; w.onmessage?.({ data: { id: msg.id, type: "INIT", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: true, ms: 1 } }); }
          else if (msg.type === "LOAD_CATALOG") {
            if (failNextReset) { failNextReset = false; return; }
            const s = whCall("wh_summary_fast", TE.encode(JSON.stringify(msg.catalog)));
            if (s.ok) { wCatalog = msg.catalog; wEpoch = msg.resetEpoch; wRev = msg.catalogRev; }
            w.onmessage?.({ data: { id: msg.id, type: "LOAD_CATALOG", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: s.ok, data: s, error: s.error, ms: 1 } });
          } else if (msg.type === "SUMMARY_FAST") {
            const s = whCall("wh_summary_fast", TE.encode(JSON.stringify(wCatalog)));
            w.onmessage?.({ data: { id: msg.id, type: "SUMMARY_FAST", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: s.ok, data: s, ms: 1 } });
          } else if (msg.type === "ENCODE_DELTA") {
            const r = whCall("wh_encode_delta", TE.encode(JSON.stringify({ table: msg.table, rows: msg.rows })));
            w.onmessage?.({ data: { id: msg.id, type: "ENCODE_DELTA", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: r.ok, data: r, ms: 1 } });
          } else if (msg.type === "QUERY_AQL") {
            if (hangFirst) { hangFirst = false; return; }
            if (injectStale) { injectStale = false; w.onmessage?.({ data: { id: msg.id, type: "QUERY_AQL", workerGen: gen - 1, resetEpoch: wEpoch, catalogRev: wRev, ok: true, data: { ok: true, cols: ["poison"], rows: [["stale"]] }, ms: 1 } }); }
            const r = whCall("wh_query_aql", TE.encode(JSON.stringify({ ...wCatalog, aql: msg.aql })));
            w.onmessage?.({ data: { id: msg.id, type: "QUERY_AQL", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: r.ok, data: r, ms: 1 } });
          }
        }, 5);
      } };
      return w;
    },
  });
  await whClient.init({ usersBytes: packBytes.users_dim_200, accountBytes: packBytes.account_events_500, engagementBytes: packBytes.engagement_events_1500 });
  await whClient.appendDeltaEvent("engagement_events", c.deltaRow);
  const deltaCount1 = whClient.getState().deltaCount;
  const qRespawn = await whClient.queryAql("(query :from engagement_events :select ((as (count *) n)))");
  const spawnsAfterRespawn = whSpawnCount;
  injectStale = true;
  const qClean = await whClient.queryAql("(query :from users_dim :select ((as (count *) n)))");
  failNextReset = true;
  await whClient.resetDeltas();
  const resetState = whClient.getState();
  const qAfterReset = await whClient.queryAql("(query :from engagement_events :select ((as (count *) n)))");
  await mockStore.appendAtomic("account_events", c.siblingRow, resetState.resetEpoch);
  const qSibling = await whClient.queryAql("(query :from account_events :select ((as (count *) n)))");
  const lateReset = await tryAsync(() => mockStore.bumpEpochReset(Date.now() - 10));
  const epochAfterLate = whDelta.state.resetEpoch;
  let alwaysHangSpawns = 0;
  const whFail = createWarehouseClient({
    deltaStore: mockStore, attemptTimeoutMs: 40, totalDeadlineMs: 1000, maxRecoverySpawns: 2,
    createWorker: () => { alwaysHangSpawns++; return { onmessage: null, onerror: null, terminate() {}, postMessage() {} }; },
  });
  const failRes = await tryAsync(() => whFail.queryAql("(tables)"));
  whClient.close(); whFail.close();

  const fuzzBools = c.fuzzAqls.map((aql) => {
    const r = whCall("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql })));
    return (r && typeof r === "object" && typeof r.ok === "boolean") ? (r.ok ? 1 : 0) : -1;
  });
  const whPostFuzz = whCall("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql: "(query :from users_dim :select ((as (count *) n)))" })));

  const whCache = createStatelessWasmCaller({
    module: new WebAssembly.Module(fs.readFileSync(path.join(DIST, "alienpic_warehouse.wasm"))),
    maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "wh_cache_test",
  });
  const cacheAql = "(query :from engagement_events :group (creator_world user_world) :having (> cnt 10) :select ((as (count *) cnt) (as (sum engaged) eng)) :order ((desc cnt)) :limit 10)";
  const whHit1 = whCache.callJson("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql: cacheAql })));
  const whHit2 = whCache.callJson("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql: cacheAql })));
  const badEng = packBytes.engagement_events_1500.slice(); badEng[badEng.length - 1] ^= 1;
  const whBad = whCache.callJson("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: bytesToBase64(badEng), aql: "(tables)" })));
  const whStillOk = whCache.callJson("wh_query_aql", TE.encode(JSON.stringify({ users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql: "(tables)" })));

  return {
    sum50k, presetResults, qResults, badDwOk, deltaCount1, qRespawn, whSpawnCount: spawnsAfterRespawn, qClean, resetState, qAfterReset,
    qSibling, lateReset, epochAfterLate, failRes, alwaysHangSpawns, fuzzBools, whPostFuzz,
    whHit1Ok: whHit1.ok, whHit1Rows: whHit1.rows || [], whHit2Rows: whHit2.rows || [], whBadOk: whBad.ok, whStillOk: whStillOk.ok,
  };
}

async function runMlAndLlm(c) {
  const validRec = mlCall("ml_validate_pack", packBytes.recsys_pretrained).ok;
  const badAlnm = packBytes.recsys_pretrained.slice(); badAlnm[badAlnm.length - 1] ^= 0xff;
  const badAlnmOk = mlCall("ml_validate_pack", badAlnm).ok;
  const sealedBytes = new Uint8Array(fs.readFileSync(path.join(REPO_ROOT, "tests/web/alienpic_ml_sealed_test.alndw")));
  const sealedValOk = whCall("wh_validate_import", sealedBytes).ok;
  const sealedSplit = whCall("wh_extract_ml_split", TE.encode(JSON.stringify({ engagement_events_b64: bytesToBase64(sealedBytes), table_name: "sealed_engagement_test", max_train: 1000, max_val: 1000 })));
  const sealedEval = mlCall("ml_eval_split", TE.encode(JSON.stringify({ pack_b64: recB64, rows: [...(sealedSplit.train || []), ...(sealedSplit.val || [])] })));
  const mlSplit = whCall("wh_extract_ml_split", TE.encode(JSON.stringify({ engagement_events_b64: e1500B64, max_train: 200, max_val: 120 })));
  const mlSplit480 = whCall("wh_extract_ml_split", TE.encode(JSON.stringify({ engagement_events_b64: e1500B64, max_train: 480, max_val: 160 })), 524288);

  const cfgChecks = [modelDefaultSrc, ...c.mlCfgs].map((src) => mlCall("ml_check_config", TE.encode(src)));
  const badRow = [1e39, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1, 0, 0];
  const badEvalOk = mlCall("ml_eval_split", TE.encode(JSON.stringify({ pack_b64: recB64, rows: [badRow, mlSplit.val[0]] }))).ok;
  const badTrainOk = mlCall("ml_train_step", TE.encode(JSON.stringify({ pack_b64: recB64, batch: [badRow], lr: 0.035, optimizer: "adamw" }))).ok;
  const badScore1 = mlCall("ml_score_online", TE.encode(JSON.stringify({ pack_b64: recB64, mode: "engagement", posts: [123] }))).ok;
  const badScore2 = mlCall("ml_score_online", TE.encode(JSON.stringify({ pack_b64: recB64, mode: "engagement", posts: [null] }))).ok;

  const initBox = mlCall("ml_init_pack", TE.encode(JSON.stringify({ model_src: '(ml-model (:arch "mlp") (:hidden-dims (32 32)))', seed: 99 })));
  const rawB = Buffer.from(initBox.pack_b64, "base64");
  const pStart = 44 + rawB.readUInt32LE(20) + rawB.readUInt32LE(24), nF32 = Math.floor(rawB.readUInt32LE(32) / 4);
  let negOdd = 0, posOdd = 0, sumAll = 0, sqAll = 0;
  for (let i = 0; i < nF32; i++) {
    const v = rawB.readFloatLE(pStart + i * 4); sumAll += v; sqAll += v * v;
    if ((i & 1) === 1) { if (v < 0) negOdd++; else if (v > 0) posOdd++; }
  }
  const meanAll = sumAll / nF32, stdAll = Math.sqrt(sqAll / nF32 - meanAll * meanAll);

  const initLin = mlCall("ml_init_pack", TE2Str({ model_src: modelDefaultSrc.replace(':arch "dcnv2"', ':arch "linear"').replace("(:hidden-dims (12 6))", "(:hidden-dims ())"), world_priors_json: JSON.stringify(mlSplit.world_priors), seed: 7 }));
  const trStep = mlCall("ml_train_step", TE2Str({ pack_b64: initLin.pack_b64, batch: mlSplit.train.slice(0, 48), lr: 0.05, optimizer: "adamw" }));

  const gBatch = mlSplit.train.slice(0, 24);
  const gateB = c.gateBCases.map(([tag, src, opt, wTol]) => {
    const initR = mlCall("ml_init_pack", TE2Str({ model_src: src, seed: 42 }));
    const stepR = mlCall("ml_train_step", TE2Str({ pack_b64: initR.pack_b64, batch: gBatch, lr: 0.04, optimizer: opt }));
    return { tag, opt, wTol, initOk: initR.ok, stepOk: stepR.ok, pack_b64: initR.pack_b64, req: { batch: gBatch, lr: 0.04, optimizer: opt }, step: stepR };
  });
  const initM = mlCall("ml_init_pack", TE2Str({ model_src: '(ml-model (:arch "dcnv2") (:cross-layers 1) (:hidden-dims (12 6)))', seed: 77 }));
  const b0 = mlSplit.train.slice(0, 16), b1 = mlSplit.train.slice(16, 32), b2 = mlSplit.train.slice(32, 48);
  const s1 = mlCall("ml_train_step", TE2Str({ pack_b64: initM.pack_b64, batch: b0, lr: 0.035, optimizer: "adamw" }));
  const s2 = mlCall("ml_train_step", TE2Str({ pack_b64: s1.pack_b64, opt_state_b64: s1.opt_state_b64, batch: b1, lr: 0.035, optimizer: "adamw" }));
  const s3 = mlCall("ml_train_step", TE2Str({ pack_b64: s2.pack_b64, opt_state_b64: s2.opt_state_b64, batch: b2, lr: 0.035, optimizer: "adamw" }));

  const bigPriors = {}; for (let i = 0; i < 2000; i++) bigPriors[`w${String(2000 - i).padStart(4, "0")}`] = 0.5;
  const negMl = {
    badPriors1: mlCall("ml_init_pack", TE2Str({ model_src: '(ml-model (:arch "linear") (:hidden-dims ()))', world_priors_json: "{" })).ok,
    badPriors2: mlCall("ml_init_pack", TE2Str({ model_src: '(ml-model (:arch "linear") (:hidden-dims ()))', world_priors_json: 17 })).ok,
    nonBin: mlCall("ml_train_step", TE2Str({ pack_b64: recB64, batch: [[0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 2, 0, 0]], lr: 0.035, optimizer: "adamw" })).ok,
    badOptSt: mlCall("ml_train_step", TE2Str({ pack_b64: recB64, batch: mlSplit.train.slice(0, 4), lr: 0.035, optimizer: "adamw", opt_state_b64: 12345 })).ok,
    logitOvf: mlCall("ml_train_step", TE2Str({ pack_b64: recB64, batch: [[1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1, 1, 1]], lr: 0.035, optimizer: "adamw" })).ok,
    bigPriorsOk: mlCall("ml_init_pack", TE2Str({ model_src: '(ml-model (:arch "linear") (:hidden-dims ()))', world_priors_json: JSON.stringify(bigPriors) })).ok,
    negSgd: mlCall("ml_train_step", TE2Str({ pack_b64: recB64, batch: mlSplit.train.slice(0, 2), lr: 0.035, optimizer: "sgd", step: -1 })).ok,
    bigSgd: mlCall("ml_train_step", TE2Str({ pack_b64: recB64, batch: mlSplit.train.slice(0, 2), lr: 0.035, optimizer: "sgd", step: 1000000000 })).ok,
    oobFeat: mlCall("ml_eval_split", TE2Str({ pack_b64: recB64, rows: [[1e40, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1, 0, 0]] })).ok,
    badInDimOk: mlCall("ml_validate_pack", Buffer.from(c.badInDimB64, "base64")).ok,
    badMaskOk: mlCall("ml_validate_pack", Buffer.from(c.badMaskB64, "base64")).ok,
    goodMetaRewriteOk: mlCall("ml_validate_pack", Buffer.from(c.goodMetaRewriteB64, "base64")).ok,
  };
  const scLive = mlCall("ml_score_online", TE2Str({ pack_b64: recB64, explorer_world: c.parity.explorer_world, now_unix: c.parity.now_unix, mode: "engagement", posts: c.parity.posts }));
  const prefChk = engine.setBackendSrc(backendSrc.replace('(config :caption-prefix "")', '(config :caption-prefix "[PREFIX_12345] ")')).ok;
  const candsRes = await engine.getFeedCandidates({});

  const validLlm = llmCall("llm_validate_pack", packBytes.alienpic_agent_llm_q8).ok;
  const badLlm = packBytes.alienpic_agent_llm_q8.slice(); badLlm[badLlm.length - 1] ^= 0xff;
  const badLlmOk = llmCall("llm_validate_pack", badLlm).ok;
  const gateAEval = llmCall("llm_eval_logits", TE2Str({ pack_b64: llmB64, token_ids: c.gateATids }), 262144);
  const oodRes = c.oodPrompts.map((prompt) => {
    const gr = llmCall("llm_generate", TE2Str({ pack_b64: llmB64, prompt, max_new_tokens: 32, temperature: 0.0, json_grammar: false }));
    return { status: gr.status || "", text: gr.text || "" };
  });

  const vTrunc = validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "truncated" });
  const vDrop = validateAgentToolCall({ tool: "drop_all_tables" }, { status: "complete" });
  const vLike = validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "complete" });
  const tok = engine.createPendingConfirmToken({ action: vLike.action, normalizedArgs: vLike.normalizedArgs, llmGenId: 5 });
  const tokTamp = engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 99 }, llmGenId: 5 }).ok;
  const tokGen = engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 6 }).ok;
  const tokOk = engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 5 }).ok;
  const tokRep = engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 5 }).ok;
  const tok2 = engine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 7 });
  const execOk = await engine.executeConfirmedLike(tok2.nonce, { postId: 24, llmGenId: 7 });
  const tok3 = engine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 8 });
  const bdl = await sharedStore.get("db_bundle");
  await sharedStore.set("db_bundle", { ...bdl, tx_id: (bdl.tx_id | 0) + 1 });
  const execStale = await engine.executeConfirmedLike(tok3.nonce, { postId: 24, llmGenId: 8 });
  await sharedStore.set("db_bundle", bdl);

  const alnmFuzzOk = c.alnmFuzz.map((f) => {
    const base = f.isLlm ? packBytes.alienpic_agent_llm_q8 : packBytes.recsys_pretrained;
    let m;
    if (f.kind === 0) m = base.slice(0, f.p1 % Math.min(64, base.length));
    else if (f.kind === 1) { m = base.slice(); m[f.p1 % m.length] ^= f.p2; }
    else if (f.kind === 2) m = new Uint8Array(f.junk);
    else if (f.kind === 3) { m = base.slice(); m[0] = 0x58; }
    else { m = new Uint8Array(base.length + 13); m.set(base, 0); }
    return (f.isLlm ? llmCall("llm_validate_pack", m) : mlCall("ml_validate_pack", m)).ok;
  });
  const mlPostFuzz = mlCall("ml_validate_pack", packBytes.recsys_pretrained).ok;
  const llmPostFuzz = llmCall("llm_validate_pack", packBytes.alienpic_agent_llm_q8).ok;

  const llmCache = createStatelessWasmCaller({
    module: new WebAssembly.Module(fs.readFileSync(path.join(DIST, "alienpic_llm.wasm"))),
    maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "llm_cache_test",
  });
  const lg1 = llmCache.callJson("llm_generate", TE2Str({ pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true }), { initCap: 131072 });
  const lgB = llmCache.callJson("llm_generate", TE2Str({ pack_b64: llmB64, prompt: "U: rank by virality\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true }), { initCap: 131072 });
  const lg2 = llmCache.callJson("llm_generate", TE2Str({ pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true }), { initCap: 131072 });
  const badLlm2 = packBytes.alienpic_agent_llm_q8.slice(); badLlm2[badLlm2.length - 1] ^= 1;
  const lgBad = llmCache.callJson("llm_generate", TE2Str({ pack_b64: bytesToBase64(badLlm2), prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true }), { initCap: 131072 });
  const lgStill = llmCache.callJson("llm_generate", TE2Str({ pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true }), { initCap: 131072 });

  return {
    validRec, badAlnmOk, sealedValOk, sealedSplitOk: sealedSplit.ok, sealedEval,
    mlSplitOk: mlSplit.ok, mlTrainLen: mlSplit.train.length, mlValLen: mlSplit.val.length, mlTotal: mlSplit.total_rows,
    mlSplit480Ok: mlSplit480.ok, mlSplit480TrainLen: mlSplit480.train.length,
    cfgChecks, badEvalOk, badTrainOk, badScore1, badScore2, initBoxOk: initBox.ok, negOdd, posOdd, meanAll, stdAll,
    initLinOk: initLin.ok, trStepOk: trStep.ok, trEngLoss: trStep.eng_loss, gateB,
    multi: { initOk: initM.ok, pack_b64: initM.pack_b64, req: { batches: [b0, b1, b2], lr: 0.035, optimizer: "adamw" }, steps: [s1, s2, s3] },
    negMl, scLive, prefChk, candsOk: candsRes.ok, candsLen: (candsRes.posts || []).length, candsNow: candsRes.now_unix || 0,
    candsSample: (candsRes.posts || []).slice(0, 5).map((p) => ({ pop: p.author_pop, clen: p.caption_len, capLen: p.caption.length })),
    validLlm, badLlmOk, gateAEval, oodRes,
    vTruncOk: vTrunc.ok, vDropOk: vDrop.ok, vLikeOk: vLike.ok, vLikeKind: vLike.kind,
    tokTamp, tokGen, tokOk, tokRep, execOk: execOk.ok, execStatus: execOk.response?.status ?? -1, execStaleOk: execStale.ok,
    alnmFuzzOk, mlPostFuzz, llmPostFuzz,
    lg1Ok: lg1.ok, lg1Text: lg1.text, lgBOk: lgB.ok, lgBText: lgB.text, lg2Text: lg2.text, lgBadOk: lgBad.ok, lgStillText: lgStill.text,
  };
}
const TE2Str = (o) => TE.encode(JSON.stringify(o));

async function runDomFramedAndOs(c) {
  const chartBox = doc.createElement("div");
  renderFunnelChartSvg(doc, chartBox, c.funnel || lastFunnel);
  const funnelTag = chartBox.children[0]?.tagName || "";
  renderMlCurveSvg(doc, chartBox, [{ step: 1, loss: 0.61, auc: 0.68 }, { step: 2, loss: 0.54, auc: 0.73 }], 0.58);
  const mlCurveTag = chartBox.children[0]?.tagName || "";

  let framedWrites = 0;
  const spyStore = { async get() { return null; }, async set() { framedWrites++; }, async del() { framedWrites++; }, async clear() { framedWrites++; } };
  const fEng = await createPlaygroundEngine({ compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: spyStore, framedReadOnly: true });
  await fEng.init(backendSrc);
  const fGet = (await fEng.request({ method: "GET", path: "/api/feed" })).status;
  const fAqlRo = (await fEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(query :from posts :select (id) :limit 2)" }) })).status;
  const fLike = (await fEng.request({ method: "POST", path: "/api/posts/24/like" })).status;
  const fIns = (await fEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: '(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' }) })).status;
  const fInsCmt = (await fEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: ';; bypass comment\n(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' }) })).status;
  const fInsBytes = (await fEng.request({ method: "POST", path: "/api/aql", bodyBytes: TE2Str({ aql: '(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' }) })).status;
  const fSess = (await fEng.request({ method: "POST", path: "/api/auth/session", allowFramedSession: true })).status;
  const fSetBe = fEng.setBackendSrc(backendSrc).ok;
  const fReset = await tryAsync(() => fEng.resetDb());
  const fAgent = validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "complete", framedReadOnly: true }).ok;
  const fPacks = createPackManager({ framedReadOnly: true, fetchImpl: async () => new Response(JSON.stringify(manifest)) });
  const fPackLoad = await tryAsync(() => fPacks.loadPack("engagement_events_40k", { optional: true }));
  fEng.close();

  const osHost = await createAlienOsHost({
    osWasmBytes, framedReadOnly: false,
    initialFiles: { "/apps/alienpic/ui.aln": uiSrc, "/apps/alienpic/backend.aln": backendSrc, "/data/packs/manifest.json": JSON.stringify(manifest) },
  });
  const snap0 = osHost.getSnapshot();
  const rightsFmt = formatRightsMask(OS_R | OS_W | OS_G);
  const vfsTrav = osHost.vfsRead("shell", "/etc/../etc/motd").ok;
  const vfsEtcRo = osHost.vfsWrite("workbench", "/etc/motd", "hack").ok;
  const vfsPacksRo = osHost.vfsWrite("workbench", "/data/packs/manifest.json", "{}").ok;
  const uiStat = osHost.vfsStat("workbench", "/apps/alienpic/ui.aln");
  const casConflict = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; stale", { expectedRev: uiStat.stat.rev + 99 });
  const casOk = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", `${uiSrc}\n;; vfs-cas-ok\n`, { expectedRev: uiStat.stat.rev }).ok;
  const casRead = osHost.vfsRead("shell", "/apps/alienpic/ui.aln").content || "";

  const osEngine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: sharedStore,
    osGate: {
      checkDbRead: (l) => osHost.checkDbRead(l), checkDbWrite: (l) => osHost.checkDbWrite(l),
      authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec), authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
    },
  });
  await osEngine.init(backendSrc);
  const aiSec = osHost.runAiSecurityDemo();
  const likeTok = osEngine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 42, aiGen: osHost.getDomainGen("alienai") });
  const likeExec = await osEngine.executeConfirmedLike(likeTok.nonce, { postId: 24, llmGenId: 42, liveAiGen: osHost.getDomainGen("alienai"), liveLlmGenId: 42 });
  const likeReplay = await osEngine.executeConfirmedLike(likeTok.nonce, { postId: 24, llmGenId: 42, liveAiGen: osHost.getDomainGen("alienai"), liveLlmGenId: 42 });
  const draftTok = osEngine.createPendingConfirmToken({ action: "draft_caption", normalizedArgs: { world: "Europa", caption: "AlienOS one-shot composer!" }, llmGenId: 43, aiGen: osHost.getDomainGen("alienai"), uiGen: osHost.getDomainGen("alienpic-ui") });
  const draftExec = osEngine.executeConfirmedDraft(draftTok.nonce, { world: "Europa", caption: "AlienOS one-shot composer!", llmGenId: 43, liveAiGen: osHost.getDomainGen("alienai"), liveUiGen: osHost.getDomainGen("alienpic-ui") });

  const revDbOk = osHost.revokeObj("o_db").ok;
  const revLikeStatus = (await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status;
  const revReset = await tryAsync(() => osEngine.resetDb());
  const revSetBe = osEngine.setBackendSrc(backendSrc).ok;
  const revVfsOk = osHost.vfsRead("shell", "/etc/motd").ok;
  const revDwOk = osHost.checkDwRead("probe").ok;
  const crashRevOk = (await osHost.crashDomain("aliendb")).ok;
  const revAfterCrash = (await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status;
  const restoredOk = osHost.restoreDefaults().ok;
  const bootAfterRestore = osHost.getBootId();
  const likeAfterRestore = (await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status;

  const wbVfsSlot = osHost.findSlot("workbench", "o_vfs", OS_W);
  const revSlotOk = osHost.revokeSlot(wbVfsSlot).ok;
  const slotAfterRev = osHost.findSlot("workbench", "o_vfs", OS_W);
  const vfsAfterSlotRev = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; denied").ok;
  const slotRestoredOk = osHost.restoreDefaults().ok;
  const bootAfterSlotRestore = osHost.getBootId();
  const slotAfterRestore = osHost.findSlot("workbench", "o_vfs", OS_W);

  const cancelTok = osEngine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 50, aiGen: osHost.getDomainGen("alienai") });
  const cancelOk = osEngine.cancelConfirmToken(cancelTok.nonce);
  const cancelExecOk = (await osEngine.executeConfirmedLike(cancelTok.nonce, { postId: 24, llmGenId: 50, liveAiGen: osHost.getDomainGen("alienai"), liveLlmGenId: 50 })).ok;
  const roAqlChecks = c.roAqls.map((q) => osEngine.isReadOnlyAql(q));

  const framedOs = await createAlienOsHost({ osWasmBytes, framedReadOnly: true });
  const fOs = {
    ro1: framedOs.isFramedReadOnly(), vfs1: framedOs.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; blocked").ok,
    yield1: framedOs.execAs("shell", "yield", [1]).ok, crash1: (await framedOs.execShellCommand("crash aliendb")).ok,
    reboot1: (await framedOs.execShellCommand("reboot")).ok, restore1: (await framedOs.execShellCommand("restore-defaults")).ok,
    rbOk: framedOs.rebootOs().ok, ro2: framedOs.isFramedReadOnly(), vfs2: framedOs.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; still blocked").ok,
  };

  const fakeOsIds = new Map();
  const fakeOsDoc = {
    body: new FakeEl("body", doc),
    createElement: (t) => { const el = new FakeEl(t, doc); el.classList = { toggle() {}, add() {}, remove() {} }; return el; },
    createDocumentFragment: () => ({ isFrag: true, children: [], appendChild(x) { this.children.push(x); return x; } }),
    getElementById: (id) => {
      if (!fakeOsIds.has(id)) { const el = new FakeEl("div", doc); el.classList = { toggle() {}, add() {}, remove() {} }; fakeOsIds.set(id, el); }
      return fakeOsIds.get(id);
    },
    querySelectorAll: () => [],
  };
  const osUi = createAlienOsUi({ doc: fakeOsDoc, osHost });
  osUi.setWorkspaceMode("split"); osUi.refresh();
  const uiBadge = fakeOsIds.get("pg-os-tick-badge").textContent;
  const uiHealthLen = fakeOsIds.get("pg-os-health-strip").children.length;
  const extra = await runOsPerDomainAndIpc(osHost, osEngine);
  return {
    funnelTag, mlCurveTag, framedWrites, fGet, fAqlRo, fLike, fIns, fInsCmt, fInsBytes, fSess, fSetBe, fReset, fAgent, fPackLoad,
    snap0: { boot_id: snap0.boot_id, domCount: Object.keys(snap0.domains).length, dbState: snap0.domains.aliendb?.state, aiState: snap0.domains.alienai?.state, dbEpoch: snap0.objects.o_db?.epoch, hasUi: snap0.vfs_files.some((f) => f.path === "/apps/alienpic/ui.aln") },
    rightsFmt, vfsTrav, vfsEtcRo, vfsPacksRo, uiStatOk: uiStat.ok, casConflict, casOk, casReadHas: casRead.includes("vfs-cas-ok"),
    aiSec, likeExecOk: likeExec.ok, likeExecStatus: likeExec.response?.status ?? -1, likeReplayOk: likeReplay.ok, draftExecOk: draftExec.ok,
    revDbOk, revLikeStatus, revReset, revSetBe, revVfsOk, revDwOk, crashRevOk, revAfterCrash, restoredOk, bootAfterRestore, likeAfterRestore,
    wbVfsSlotLen: wbVfsSlot.length, revSlotOk, slotAfterRev, vfsAfterSlotRev, slotRestoredOk, bootAfterSlotRestore, slotAfterRestoreLen: slotAfterRestore.length,
    cancelOk, cancelExecOk, roAqlChecks, fOs, uiBadge, uiHealthLen, ...extra,
  };
}

async function runOsPerDomainAndIpc(osHost, osEngine) {
  const osGatedEng = await createPlaygroundEngine({
    compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: new Map(),
    osGate: {
      getBootId: () => osHost.getBootId(), checkDbRead: (l, d = "workbench") => osHost.checkDbRead(l, d),
      checkDbWrite: (l, d = "workbench") => osHost.checkDbWrite(l, d),
      authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec), authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
    },
  });
  await osGatedEng.init(backendSrc);
  const aiSlot = osHost.findSlot("alienai", "o_db", 1);
  const h1AiGet1 = (await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "alienai" })).status;
  const h1AiAql1 = (await osGatedEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(tables)" }), callerDomain: "alienai" })).status;
  const h1AiRevOk = osHost.revokeSlot(aiSlot).ok;
  const h1AiGet2 = (await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "alienai" })).status;
  const h1AiAql2 = (await osGatedEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(tables)" }), callerDomain: "alienai" })).status;
  const h1WbGet = (await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "workbench" })).status;
  const h1Typo = (await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "typo_domain" })).status;

  const osGatedWh = createWarehouseClient({
    deltaStore: { async read() { return { resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] }; } },
    osCheckOp: (op, meta = {}) => osHost.checkDwRead(op, meta && Object.prototype.hasOwnProperty.call(meta, "callerDomain") ? meta.callerDomain : "workbench"),
    createWorker: (gen) => {
      let dead = false, wEpoch = 1, wRev = 0;
      const w = { onmessage: null, onerror: null, terminate() { dead = true; }, postMessage(msg) {
        if (dead) return;
        setTimeout(() => {
          if (dead) return;
          if (msg.type === "INIT" || msg.type === "LOAD_CATALOG") { wEpoch = msg.resetEpoch; wRev = msg.catalogRev; }
          w.onmessage?.({ data: { id: msg.id, type: msg.type, workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: true, data: { ok: true, rows: [[1]] }, ms: 1 } });
        }, 2);
      } };
      return w;
    },
  });
  await osGatedWh.init({ usersBytes: packBytes.users_dim_200, accountBytes: packBytes.account_events_500, engagementBytes: packBytes.engagement_events_1500 });
  const aiDwSlot = osHost.findSlot("alienai", "o_dw", 1);
  const h1WhAi1 = (await osGatedWh.queryAql("(tables)", { callerDomain: "alienai" })).ok;
  const h1WhRevOk = osHost.revokeSlot(aiDwSlot).ok;
  const h1WhAi2 = await tryAsync(() => osGatedWh.queryAql("(tables)", { callerDomain: "alienai" }));
  const h1WhEmpty = await tryAsync(() => osGatedWh.queryAql("(tables)", { callerDomain: "" }));
  const h1WhNull = await tryAsync(() => osGatedWh.queryAql("(tables)", { callerDomain: null }));
  const h1WhBogus = await tryAsync(() => osGatedWh.queryAql("(tables)", { callerDomain: "bogus_dom" }));
  const h1WhProto = await tryAsync(() => osGatedWh.queryAql("(tables)", { callerDomain: "constructor" }));
  const h1WhWb = (await osGatedWh.queryAql("(tables)", { callerDomain: "workbench" })).ok;
  osGatedWh.close();

  const uiSlot = osHost.findSlot("alienpic-ui", "o_db", 2);
  const uiRevOk = osHost.revokeSlot(uiSlot).ok;
  const uiLikeDenied = (await osGatedEng.request({ method: "POST", path: "/api/posts/24/like", callerDomain: "alienpic-ui" })).status;
  const h1RestoreOk = osHost.restoreDefaults().ok;
  const preBootTok = osGatedEng.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 9, osBootId: osHost.getBootId() });
  const preDraftTok = osGatedEng.createPendingConfirmToken({ action: "draft_caption", normalizedArgs: { world: "Europa", caption: "hi" }, llmGenId: 9, osBootId: osHost.getBootId() });
  const h2RbOk = osHost.rebootOs().ok;
  const h2PostLike = (await osGatedEng.executeConfirmedLike(preBootTok.nonce, { postId: 24, llmGenId: 9 })).ok;
  const h2PostDraft = osGatedEng.executeConfirmedDraft(preDraftTok.nonce, { world: "Europa", caption: "hi", llmGenId: 9 }).ok;
  osGatedEng.close();

  const uam = osHost.runUseAfterMoveDemo();
  let abortTriggered = false;
  const abortRes = await tryAsync(() => osHost.transferLinearBuffer({
    src: "workbench", dst: "aliendw", label: "abort_test", byteLen: 128,
    onDetachPost: async () => { abortTriggered = true; throw new Error("simulated pre-detach throw"); },
    onRelease: async () => ({ ok: true }),
  }));
  const payloadBuf = new Uint8Array([65, 76, 78, 68, 87, 49, 0, 1]).buffer;
  let capturedSrcHandle = "", stagedBytes = 0, releasedOk = false;
  const xferRes = await osHost.transferLinearBuffer({
    src: "workbench", dst: "aliendw", label: "engagement_pack", byteLen: payloadBuf.byteLength,
    onDetachPost: async (_id, h) => { capturedSrcHandle = h; stagedBytes = structuredClone(payloadBuf, { transfer: [payloadBuf] }).byteLength; },
    onRelease: async () => { releasedOk = true; return { ok: true, stagedBytes }; },
  });
  const detachedLen = payloadBuf.byteLength;
  const postMoveRead = osHost.execAs("workbench", "frame_read", [capturedSrcHandle]);

  let discardCalled = false;
  const quarRes = await tryAsync(() => osHost.transferLinearBuffer({
    src: "workbench", dst: "alienml", label: "quarantine_test", byteLen: 64,
    onDetachPost: async () => { await osHost.crashDomain("alienml"); },
    onDiscard: async () => { discardCalled = true; }, onRelease: async () => ({ ok: true }),
  }));
  const osWhClient = createWarehouseClient({
    wasmUrl: "./alienpic_warehouse.wasm",
    osCheckOp: (op) => (["wh_load_packs", "wh_import", "wh_delta_write", "wh_reset"].includes(op) ? osHost.checkDwWrite(op) : osHost.checkDwRead(op)),
  });
  const wbDwSlot = osHost.findSlot("workbench", "o_dw", OS_R);
  const wbDwRevOk = osHost.revokeSlot(wbDwSlot).ok;
  const wbDwDenied = await tryAsync(() => osWhClient.queryAql("(tables)"));
  osWhClient.close();
  const osWhRestoreOk = osHost.restoreDefaults().ok;

  let observedMlNewGen = 0;
  const mlCrashBefore = osHost.getDomainGen("alienml");
  const mlCrashOk = (await osHost.crashDomain("alienml", async ({ phase, newGen }) => { if (phase === "recover") observedMlNewGen = newGen; })).ok;
  const protCrashes = [];
  for (const prot of ["kernel", "init", "vfs", "workbench", "shell"]) protCrashes.push(await osHost.crashDomain(prot));

  const dbGenBefore = osHost.getDomainGen("aliendb");
  const statsBeforeCrash = osEngine.getStorageStats();
  const dbCrash = await osHost.crashDomain("aliendb", async ({ phase }) => {
    if (phase === "recover") await osEngine.crashAndRespawnBackend({ onReloadBackendSrc: () => backendSrc });
  });
  const dbGenAfter = osHost.getDomainGen("aliendb");
  const statsAfterCrash = osEngine.getStorageStats();
  const feedAfterCrash = await osEngine.request({ method: "GET", path: "/api/feed" });
  const hasPost25 = JSON.parse(feedAfterCrash.body).posts.some((p) => p.id === 25);

  const staleAiTok = osEngine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 99, aiGen: osHost.getDomainGen("alienai") });
  const aiCrashOk = (await osHost.crashDomain("alienai")).ok;
  const aiGenAfter = osHost.getDomainGen("alienai");
  const staleAiExecOk = (await osEngine.executeConfirmedLike(staleAiTok.nonce, { postId: 24, llmGenId: 99, liveAiGen: aiGenAfter, liveLlmGenId: 99 })).ok;
  osEngine.close();

  return {
    h1: { aiSlot: Boolean(aiSlot), h1AiGet1, h1AiAql1, h1AiRevOk, h1AiGet2, h1AiAql2, h1WbGet, h1Typo, aiDwSlot: Boolean(aiDwSlot), h1WhAi1, h1WhRevOk, h1WhAi2, h1WhEmpty, h1WhNull, h1WhBogus, h1WhProto, h1WhWb, uiSlot: Boolean(uiSlot), uiRevOk, uiLikeDenied, h1RestoreOk },
    h2: { h2RbOk, h2PostLike, h2PostDraft },
    uam, abortTriggered, abortRes, xferOk: xferRes.ok, detachedLen, stagedBytes, releasedOk, postMoveRead,
    discardCalled, quarRes, wbDwRevOk, wbDwDenied, osWhRestoreOk, mlCrashBefore, mlCrashOk, observedMlNewGen, protCrashes,
    dbGenBefore, dbGenAfter, dbCrashOk: dbCrash.ok, txBefore: statsBeforeCrash.txId, txAfter: statsAfterCrash.txId,
    uploadsAfter: statsAfterCrash.uploadedPhotos, feedAfterCrashStatus: feedAfterCrash.status, hasPost25,
    aiCrashOk, aiGenAfter, staleAiExecOk,
  };
}

async function runHardeningAndFuzz(c) {
  const mem = new WebAssembly.Memory({ initial: 1 });
  const rOk = tryCall(() => assertWasmRegion(mem, 16, 65520, "exact-end"));
  const rNull = tryCall(() => assertWasmRegion(mem, 0, 1, "null"));
  const rNeg = tryCall(() => assertWasmRegion(mem, -16, 4, "neg"));
  const rOob = tryCall(() => assertWasmRegion(mem, 65530, 8, "oob"));
  const rHi = tryCall(() => assertWasmRegion(mem, 0x100000000, 1, "u32-hi"));
  const dAdj = tryCall(() => assertDisjointRegions(100, 100, 200, 100, "adjacent-ok"));
  const dOvl = tryCall(() => assertDisjointRegions(100, 101, 200, 100, "overlap"));
  new Uint8Array(mem.buffer, 32, 6).set([65, 76, 73, 69, 78, 0]);
  const cstr = [readWasmCString(mem, 32), readWasmCString(mem, 0), readWasmCString(mem, 999999)];

  let mode = "ok", freeCalls = 0, allocCalls = 0, instCount = 0;
  const caller = createStatelessWasmCaller({
    label: "adversarial", maxResizeBytes: 1024 * 1024,
    instantiate: () => {
      instCount++; const memory = new WebAssembly.Memory({ initial: 2 }); let bump = 1024;
      return { exports: {
        memory,
        alien_wasm_alloc(n) { allocCalls++; if (mode === "oob_in" && allocCalls === 1) return memory.buffer.byteLength + 64; if (mode === "overlap_out" && allocCalls === 2) return 1024; const p = bump; bump += Math.max(16, Number(n)); return p; },
        alien_wasm_free() { freeCalls++; },
        op(ip, il, op, cap) {
          if (mode === "trap") throw new WebAssembly.RuntimeError("unreachable");
          if (mode === "resize_bomb") return -50000000n;
          if (mode === "rc_oob") return BigInt(Number(cap) + 17);
          const txt = TE.encode('{"ok":true,"n":42}'); new Uint8Array(memory.buffer, op, txt.length).set(txt); return BigInt(txt.length);
        },
      } };
    },
  });
  const ok1 = caller.callJson("op", TE.encode("{}"), { initCap: 256 }).n;
  const baseInst = instCount;
  mode = "trap"; freeCalls = 0;
  const trapR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 256 }));
  const trapFree = freeCalls, trapInst = instCount - baseInst;
  mode = "ok"; const ok2 = caller.callJson("op", TE.encode("{}"), { initCap: 256 }).n;
  mode = "oob_in"; allocCalls = 0; const oobR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 256 })); const oobInst = instCount - baseInst;
  mode = "overlap_out"; allocCalls = 0; const ovlR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 256 })); const ovlInst = instCount - baseInst;
  mode = "resize_bomb"; const rszR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 256 })); const rszInst = instCount - baseInst;
  mode = "rc_oob"; const rcR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 256 })); const rcInst = instCount - baseInst;
  mode = "ok";
  const cap0R = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 0 }));
  const capBigR = tryCall(() => caller.callJson("op", TE.encode("{}"), { initCap: 2 * 1024 * 1024 }));

  let failNextInst = true;
  const oomCaller = createStatelessWasmCaller({
    label: "oom_recycle",
    instantiate: () => {
      if (!failNextInst) { failNextInst = true; throw new Error("transient OOM"); }
      failNextInst = false; const memory = new WebAssembly.Memory({ initial: 1 });
      return { exports: { memory, alien_wasm_alloc: () => 1024, alien_wasm_free() {}, op() { throw new WebAssembly.RuntimeError("unreachable"); } } };
    },
  });
  const oomR = tryCall(() => oomCaller.callJson("op", TE.encode("{}"), { initCap: 64 }));
  const oomMem = oomCaller.getStats().memoryBytes;

  const pWasm = new Uint8Array(Buffer.from(c.persistTrapWasmB64, "base64"));
  const tWasm = new Uint8Array(Buffer.from(c.transientTrapWasmB64, "base64"));
  const pValid = WebAssembly.validate(pWasm), tValid = WebAssembly.validate(tWasm);
  const pHost = await createAlienOsHost({ osWasmBytes: pWasm, framedReadOnly: true });
  const pFaulted = pHost.getWasmStats().kernelFaulted;
  const pCall = pHost.execAs("init", "probe_trap", []);
  const tHost = await createAlienOsHost({ osWasmBytes: tWasm, framedReadOnly: true });
  const tBootFault = tHost.getWasmStats().kernelFaulted, tBoot1 = tHost.getBootId();
  const tRec = tHost.execAs("init", "probe_oneshot_trap", ["x".repeat(240)]);
  const tBoot2 = tHost.getBootId(), tStats = tHost.getWasmStats(), tRo = tHost.isFramedReadOnly();
  const tAfter = tHost.execAs("init", "post_recovery_ping", ["x".repeat(240)]);

  const realTrap = {};
  const origInst = WebAssembly.Instance;
  let trapNextExec = false;
  WebAssembly.Instance = function Wrapped(mod, imports) {
    const real = new origInst(mod, imports); const wrap = { ...real.exports }; const oe = wrap.os_k_exec;
    wrap.os_k_exec = function (...a) { if (trapNextExec) { trapNextExec = false; throw new WebAssembly.RuntimeError("simulated transient os trap"); } return oe(...a); };
    return { exports: wrap };
  };
  try {
    const revH = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
    realTrap.f3Rev = revH.revokeObj("o_db").ok; trapNextExec = true; realTrap.f3 = revH.execAs("shell", "clock_ns", []);
    realTrap.f3Fault = revH.getWasmStats().kernelFaulted; realTrap.f3Db = revH.checkDbWrite("after_trap").ok; realTrap.f3Vfs = revH.vfsRead("shell", "/etc/motd").ok;

    const slotH = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
    const wbDbSlot = slotH.findSlot("workbench", "o_db", 2);
    realTrap.f5Slot = Boolean(wbDbSlot); realTrap.f5Rev = slotH.revokeSlot(wbDbSlot).ok; realTrap.f5Pre = slotH.checkDbWrite("before_slot_trap").ok;
    trapNextExec = true; realTrap.f5 = slotH.execAs("shell", "clock_ns", []); realTrap.f5Post = slotH.checkDbWrite("after_slot_trap").ok;
    realTrap.f5Rb = slotH.rebootOs().ok; realTrap.f5AfterRb = slotH.checkDbWrite("after_explicit_reboot").ok;

    const initDbG = slotH.findSlot("init", "o_db", 32);
    const dupDer = slotH.execAs("init", "cap_derive", [initDbG, "workbench", 35, 0, "", "/dev/db"]);
    realTrap.f6Der = dupDer.ok; realTrap.f6Rev = slotH.revokeSlot(dupDer.output).ok; trapNextExec = true;
    realTrap.f6 = slotH.execAs("shell", "clock_ns", []); realTrap.f6Db = slotH.checkDbWrite("surviving_default_after_dup_revoke").ok;

    realTrap.f6bCrash = (await slotH.crashDomain("alienai")).ok;
    const aiResp = slotH.findSlot("alienai", "o_db", 1);
    realTrap.f6bSlot = Boolean(aiResp); realTrap.f6bRev = slotH.revokeSlot(aiResp).ok; trapNextExec = true;
    realTrap.f6b = slotH.execAs("shell", "clock_ns", []); realTrap.f6bRead = slotH.checkDbRead("after_respawn_revoke_trap", "alienai").ok;

    let trapAfterRevoke = false, sawCapRevoke = false;
    const origInst2 = WebAssembly.Instance;
    WebAssembly.Instance = function Wrapped2(mod, imports) {
      const real = new origInst2(mod, imports); const wrap = { ...real.exports }; const oe2 = wrap.os_k_exec;
      wrap.os_k_exec = function (inp, inl) {
        const txt = TD.decode(new Uint8Array(wrap.memory.buffer, inp, Number(inl)));
        if (trapAfterRevoke && sawCapRevoke) { trapAfterRevoke = false; sawCapRevoke = false; throw new WebAssembly.RuntimeError("simulated trap during post-revoke snapshot"); }
        const rc = oe2(inp, inl); if (trapAfterRevoke && txt.includes('"cap_revoke"')) sawCapRevoke = true; return rc;
      };
      return { exports: wrap };
    };
    try {
      const midH = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
      const wbS = midH.findSlot("workbench", "o_db", 2);
      trapAfterRevoke = true; realTrap.f7 = midH.revokeSlot(wbS); realTrap.f7Boot = midH.getBootId(); realTrap.f7Db = midH.checkDbWrite("after_mid_revoke_trap").ok;
    } finally { WebAssembly.Instance = origInst2; }

    realTrap.f4Latch = revH.latchRo().ok; trapNextExec = true; realTrap.f4 = revH.execAs("shell", "clock_ns", []);
    realTrap.f4Ro = revH.isFramedReadOnly(); realTrap.f4Db = revH.checkDbRead("after_ro_trap").ok;
    realTrap.f4VfsW = revH.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; denied").ok; realTrap.f4VfsR = revH.vfsRead("shell", "/etc/motd").ok;
  } finally { WebAssembly.Instance = origInst; }
  const tail = await runTtDbFuzzAndShare(c);
  return {
    rOk, rNull, rNeg, rOob, rHi, dAdj, dOvl, cstr,
    ok1, trapR, trapFree, trapInst, ok2, oobR, oobInst, ovlR, ovlInst, rszR, rszInst, rcR, rcInst, cap0R, capBigR, oomR, oomMem,
    pValid, tValid, pFaulted, pCall, tBootFault, tBoot1, tRec, tBoot2, tStats, tRo, tAfter, realTrap, ...tail,
  };
}

async function runTtDbFuzzAndShare(c) {
  const createdPolicies = []; const origTT = globalThis.trustedTypes;
  globalThis.trustedTypes = { createPolicy(name, rules) { createdPolicies.push(name); return { createScriptURL: (u, b) => ({ __tt: name, url: rules.createScriptURL(u, b) }), createHTML: (h) => ({ __tt: name, html: rules.createHTML(h) }) }; } };
  let tt = {};
  try {
    const base = "https://alienlang.github.io/alien/playground/a.mjs";
    const sf = { getAttribute: (k) => (k === "sandbox" ? "" : null), srcdoc: null };
    assignTrustedSsrSrcdoc(sf, "<!doctype html><html><body>Safe</body></html>");
    tt = {
      okW: createTrustedWorkerUrl("./playground_wh_worker.mjs", "https://alienlang.github.io/alien/playground/playground_wh_client.mjs"),
      badOrigin: tryCall(() => createTrustedWorkerUrl("https://evil.example/playground_wh_worker.mjs", base)),
      badCred: tryCall(() => createTrustedWorkerUrl("https://user:pass@alienlang.github.io/alien/playground/playground_wh_worker.mjs", base)),
      badProto: tryCall(() => createTrustedWorkerUrl("ftp://alienlang.github.io/alien/playground/playground_wh_worker.mjs", "ftp://alienlang.github.io/alien/playground/a.mjs")),
      badDir: tryCall(() => createTrustedWorkerUrl("/other-repo/playground_wh_worker.mjs", base)),
      badQuery: tryCall(() => createTrustedWorkerUrl("./playground_wh_worker.mjs?x=1", base)),
      badName: tryCall(() => createTrustedWorkerUrl("./evil_worker.mjs", base)),
      safeDoc: sf.srcdoc,
      badHtml: tryCall(() => assignTrustedSsrSrcdoc(sf, "<script>alert(1)</script>")),
      badSand: tryCall(() => assignTrustedSsrSrcdoc({ getAttribute: (k) => (k === "sandbox" ? "allow-scripts" : null), srcdoc: null }, "<!doctype html><html><body>Bad</body></html>")),
      badTag: tryCall(() => assignTrustedSsrSrcdoc({ tagName: "DIV", getAttribute: (k) => (k === "sandbox" ? "" : null), srcdoc: null }, "<!doctype html><html><body>Bad</body></html>")),
      policies: createdPolicies,
    };
  } finally { if (origTT === undefined) delete globalThis.trustedTypes; else globalThis.trustedTypes = origTT; }

  const fuzzEng = await createPlaygroundEngine({ compilerWasmBytes: compBytes, backendWasmBytes: backBytes, initialAmbcBytes: initAmbc });
  let dbPreCount = -1, dbPostCount = -1, dbFuzzOkCount = 0;
  try {
    await fuzzEng.init(backendSrc.replace(/:rate-limit-cap\s+\d+/, ":rate-limit-cap 5000"));
    const runQ = async (aql) => JSON.parse((await fuzzEng.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql }) })).body);
    dbPreCount = (await runQ("(query :from posts :select ((as (count *) n)))")).rows[0][0];
    for (const q of c.dbFuzzAqls) {
      const r = await runQ(q);
      if (r && typeof r === "object" && typeof r.ok === "boolean") dbFuzzOkCount++;
    }
    dbPostCount = (await runQ("(query :from posts :select ((as (count *) n)))")).rows[0][0];
  } finally { fuzzEng.close(); }

  const sampleSnap = { tab: "wh", ws: "split", wh: "(query :from engagement_events :group-by (creator_world) :select (creator_world (as (count *) n)) :order-by ((n desc)))" };
  const encH = await encodeShareHash(sampleSnap);
  const decH = await decodeShareHash(encH);
  const unlH = await decodeShareHash("#unrelated=123");
  const shErrs = {
    tab: await tryAsync(() => encodeShareHash({ tab: "evil_tab" })),
    key: await tryAsync(() => encodeShareHash({ tab: "ui", unknownKey: "x" })),
    size: await tryAsync(() => encodeShareHash({ tab: "aql", aql: "x".repeat(5000) })),
    b64a: await tryAsync(() => decodeShareHash("#pg1=!!!invalid!!!")),
    b64b: await tryAsync(() => decodeShareHash("#pg1=a")),
  };
  const uiSnap = { tab: "ui", ws: "playground", ui: ";; custom ui share test\n" };
  const uiDec = await decodeShareHash(await encodeShareHash(uiSnap));
  const shipSnap = { tab: "ui", ws: "playground", ui: uiSrc };
  const shipHash = await encodeShareHash(shipSnap);
  const shipDec = await decodeShareHash(shipHash);
  let bombLen = -1, bombRes = null;
  if (typeof CompressionStream === "function") {
    const cs = new CompressionStream("deflate-raw"); const w = cs.writable.getWriter();
    const wp = w.write(TE2Str({ v: 1, tab: "ui", ui: "a".repeat(SHARE_MAX_DECODED_BYTES + 8192) })).then(() => w.close());
    const rd = cs.readable.getReader(); const ch = [];
    for (;;) { const { value, done } = await rd.read(); if (done) break; ch.push(value); }
    await wp;
    const zBuf = Buffer.concat(ch.map((x) => Buffer.from(x)));
    const bombHash = "#pg1z=" + zBuf.toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
    bombLen = bombHash.length; bombRes = await tryAsync(() => decodeShareHash(bombHash));
  }

  return {
    tt, dbPreCount, dbPostCount, dbFuzzOkCount,
    share: { encH, decH, unlH, shErrs, uiDec, shipHashLen: shipHash.length, shipHashPfx: shipHash.slice(0, 6), shipDecEq: shipDec?.ui === uiSrc && shipDec?.v === 1 && shipDec?.tab === "ui" && shipDec?.ws === "playground", bombLen, bombRes },
  };
}

const out = [];
try {
  for (const c of JSON.parse(fs.readFileSync(0, "utf8"))) {
    if (c.op === "core_redteam") out.push(await runCoreAndRedTeam(c));
    else if (c.op === "warehouse") out.push(await runWarehouse(c));
    else if (c.op === "ml_llm") out.push(await runMlAndLlm(c));
    else if (c.op === "dom_framed_os") out.push(await runDomFramedAndOs(c));
    else if (c.op === "hardening_fuzz") out.push(await runHardeningAndFuzz(c));
    else throw new Error(`unknown op: ${c.op}`);
  }
} finally { engine.close(); }
process.stdout.write(JSON.stringify(out));
