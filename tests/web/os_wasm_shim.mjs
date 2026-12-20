// tests/web/os_wasm_shim.mjs -- Thin Node Wasm32 + os_demo.mjs + optional Playwright shim for os_wasm_e2e_test.aln.
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

const distDir = process.argv[2];
const raw = fs.readFileSync(path.join(distDir, 'alien_os.wasm'));
const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { fatal: true });
const mod = await WebAssembly.compile(raw);
const exp = (await WebAssembly.instantiate(mod, {})).exports;
const initRc = exp.alien_lib_init();

function callWasm(fn, bytes, initCap = 65536) {
  const { memory: mem, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  let inPtr = 0, inLen = bytes ? bytes.length : 0, cap = initCap, resized = false;
  if (bytes) { inPtr = alloc(Math.max(1, inLen)); if (inLen) new Uint8Array(mem.buffer, inPtr, inLen).set(bytes); }
  let outPtr = alloc(cap);
  try {
    let rc = Number(bytes ? fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)) : fn(outPtr, BigInt(cap)));
    if (rc <= -2) {
      resized = true; free(outPtr, cap); cap = -rc - 1; outPtr = alloc(cap);
      rc = Number(bytes ? fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)) : fn(outPtr, BigInt(cap)));
      if (rc !== cap) throw new Error(`resize length mismatch: got ${rc}, expected ${cap}`);
    }
    if (!(rc > 0 && rc <= cap)) throw new Error(`unexpected wasm rc=${rc}`);
    return { text: TD.decode(new Uint8Array(mem.buffer, outPtr, rc).slice()), resized };
  } finally { free(outPtr, cap); if (inPtr) free(inPtr, Math.max(1, inLen)); }
}

let demo = null, sess = null;
async function ensureDemo() {
  if (demo) return;
  demo = await import(pathToFileURL(path.join(distDir, 'os_demo.mjs')).href);
  globalThis.window = { __ALIEN_OS_WASM_B64__: raw.toString('base64') };
  sess = demo.createOsSession(await demo.loadAlienOsWasm());
}
const mkFakeDoc = () => ({
  createElement(tag) {
    const n = { tag, kids: [], className: '', append(...ks) { this.kids.push(...ks); } };
    for (const p of ['innerHTML', 'outerHTML']) Object.defineProperty(n, p, { set() { throw new Error(`${p} forbidden`); }, get() { throw new Error(`${p} forbidden`); } });
    return n;
  },
  createTextNode: (text) => ({ text }),
});
const walkTexts = (nodes) => {
  const out = [], walk = (n) => { if (typeof n?.text === 'string') out.push(n.text); else if (Array.isArray(n?.kids)) n.kids.forEach(walk); };
  nodes.forEach(walk); return out;
};

async function runBrowser(repoRoot) {
  const req = createRequire(import.meta.url);
  let pw = null;
  for (const c of [process.env.PLAYWRIGHT_CORE_PATH, path.join(repoRoot, 'node_modules/playwright-core'), path.join(repoRoot, 'node_modules/playwright')].filter(Boolean)) {
    if (fs.existsSync(c)) { try { pw = req(c); break; } catch (_) {} }
  }
  if (!pw) return { status: 'skip', reason: 'playwright-core / Chromium not installed' };
  const MIME = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.mjs': 'application/javascript; charset=utf-8', '.wasm': 'application/wasm' };
  const rootDir = path.resolve(distDir);
  const srv = http.createServer((rq, rs) => {
    const rel = ((rq.url || '/').split('?')[0] === '/' ? 'index.html' : (rq.url || '/').split('?')[0].replace(/^\/+/, ''));
    const full = path.resolve(rootDir, rel), rb = path.relative(rootDir, full);
    if (!rb || rb.startsWith('..') || path.isAbsolute(rb) || !fs.existsSync(full) || !fs.statSync(full).isFile()) { rs.writeHead(404); rs.end('not found'); return; }
    rs.writeHead(200, { 'Content-Type': MIME[path.extname(full)] || 'application/octet-stream' }); fs.createReadStream(full).pipe(rs);
  });
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  const baseUrl = `http://127.0.0.1:${srv.address().port}`;
  let br = null;
  try {
    try { br = await pw.chromium.launch({ headless: true, args: ['--no-sandbox', '--disable-gpu'] }); }
    catch (e) { if (String(e?.message || e).includes("Executable doesn't exist")) return { status: 'skip', reason: 'Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH' }; throw e; }
    for (const [label, vp, dpr] of [['desktop-1280x800@1x', { width: 1280, height: 800 }, 1], ['mobile-375x667@2x', { width: 375, height: 667 }, 2], ['mobile-390x844@2x', { width: 390, height: 844 }, 2]]) {
      const ctx = await br.newContext({ viewport: vp, deviceScaleFactor: dpr }), page = await ctx.newPage(), errs = [];
      page.on('pageerror', (e) => errs.push(String(e))); page.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); });
      await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
      await page.waitForFunction(() => document.getElementById('stats-bar')?.textContent?.includes('tick=1'), { timeout: 15000 });
      for (const [btn, sel, want, termWs] of [
        ['Capstone V2: Boot + Consent + LAN Export', '#inspector-body', ['AOSRCPT1'], null],
        ['Capstone V2.1: vTPM S0..S6 + KeystoreCap + AOSKBLK1 CoW', '#inspector-body', ['S6', 'CLOSED', 'ks1 (R3)', 'AOSKBLK1 gen=2'], null],
        ['Capstone V2.1: NEG-11 Rollback + NEG-12 Unseal/Mint Attacks', '#inspector-body', ['AOS_EAOSK_STALE', 'AOS_EKEY_SEALED', 'AOS_EPERM'], null],
        ['V2.1 vTPM CRB + AOSKBLK1 Attack Lab', '#inspector-body', ['3/3 blocked', 'TPM_RC_POLICY_FAIL'], ['3/3 attacks blocked', 'hw_frozen=1', 'ERR_TPM_FAULT']],
        ['AOSW1: Whole-OS Audit (20 Roots)', '#term-output', ['AOSW1 AUDIT PASS (6/6 live checks'], null],
        ['AOSW1: Negative Probes (ERR_WOS_*)', '#inspector-body', ['ERR_WOS_CONTAIN'], null],
      ]) {
        await page.locator('.scenarios button', { hasText: btn }).click();
        await page.waitForFunction(([s, ws, tws]) => {
          const ok1 = ws.every((w) => (document.querySelector(s)?.textContent || '').includes(w));
          const ok2 = !tws || tws.every((w) => (document.getElementById('term-output')?.textContent || '').includes(w));
          return ok1 && ok2;
        }, [sel, want, termWs], { timeout: 10000 });
      }
      const dp = await ctx.newPage(); dp.on('pageerror', (e) => errs.push(String(e))); dp.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); });
      await dp.goto(`${baseUrl}/index.html?demo=aosw-audit`, { waitUntil: 'networkidle' });
      await dp.waitForFunction(() => (document.getElementById('inspector-body')?.textContent || '').includes('6/6 PASS (20 roots)') && (document.getElementById('term-output')?.textContent || '').includes('AOSW1 AUDIT PASS (6/6 live checks'), { timeout: 15000 });
      await dp.goto(`${baseUrl}/index.html?demo=vtpm-lab`, { waitUntil: 'networkidle' });
      await dp.waitForFunction(() => { const t = document.getElementById('term-output')?.textContent || ''; return (document.getElementById('inspector-body')?.textContent || '').includes('3/3 blocked') && t.includes('3/3 attacks blocked') && t.includes('TPM_RC_POLICY_FAIL') && t.includes('hw_frozen=1') && t.includes('ERR_TPM_FAULT'); }, { timeout: 15000 });
      await dp.close();
      if (vp.width <= 420) {
        const m = await page.evaluate(() => ({ ov: document.documentElement.scrollWidth - window.innerWidth, fs: parseFloat(getComputedStyle(document.getElementById('cmd-input')).fontSize), sh: document.getElementById('cmd-send')?.getBoundingClientRect().height || 0, sc: document.querySelector('.scenarios button')?.getBoundingClientRect().height || 0, lb: document.querySelector('.vtpm-lab-btn')?.getBoundingClientRect().height || 0, bf: parseFloat(getComputedStyle(document.querySelector('.badge')).fontSize), sf: parseFloat(getComputedStyle(document.getElementById('stats-bar')).fontSize), inf: parseFloat(getComputedStyle(document.getElementById('inspector-body')).fontSize) }));
        if (m.ov > 1 || m.fs < 16 || m.bf < 12 || m.sf < 12 || m.inf < 12 || m.sh < 44 || m.sc < 44 || m.lb < 44) throw new Error(`${label} mobile metrics failed: ${JSON.stringify(m)}`);
      }
      if (errs.length) throw new Error(`${label}: console/CSP errors: ${errs.join('; ')}`);
      await ctx.close();
    }
    return { status: 'pass' };
  } finally { if (br) await br.close(); await new Promise((r) => srv.close(r)); }
}

const out = [];
let st = null;
const saved = {};
for (const c of JSON.parse(fs.readFileSync(0, 'utf8'))) {
  if (c.op === 'inspect') out.push({ imps: WebAssembly.Module.imports(mod).length, names: WebAssembly.Module.customSections(mod, 'name').length, mem: exp.memory.buffer.byteLength, exps: Object.keys(exp).filter((k) => typeof exp[k] === 'function'), initRc, gz9: zlib.gzipSync(raw, { level: 9 }).length });
  else if (c.op === 'boot') { const r = callWasm(exp.os_boot_json, null, c.cap || 65536); const j = JSON.parse(r.text); if (c.keep) st = j.state; out.push({ text: r.text, resized: r.resized, ok: j.ok }); }
  else if (c.op === 'step') { const r = callWasm(exp.os_step_json, TE.encode(JSON.stringify({ state: st, cmd: c.cmd })), c.cap || 65536); const j = JSON.parse(r.text); if (j.ok) st = j.state; out.push({ ok: j.ok, out: j.output, resized: r.resized, st: c.retSt ? st : null }); }
  else if (c.op === 'save') { saved[c.name] = structuredClone(st); out.push({ ok: true }); }
  else if (c.op === 'restore') { st = structuredClone(saved[c.name]); out.push({ ok: true }); }
  else if (c.op === 'get_state') out.push({ st: c.name ? saved[c.name] : st });
  else if (c.op === 'demo_presets') { await ensureDemo(); out.push({ res: c.qs.map((q) => demo.resolveDemoPreset(q)) }); }
  else if (c.op === 'demo_step') { await ensureDemo(); const r = await demo.stepOsState(sess, c.st, c.cmd); out.push({ ok: r.ok, output: r.output, sameRef: r.state === c.st, state: r.state }); }
  else if (c.op === 'demo_audit') { await ensureDemo(); out.push({ status: demo.evaluateAoswAudit(c.st).status }); }
  else if (c.op === 'demo_inspect') { await ensureDemo(); const fd = mkFakeDoc(), ts = []; for (const tab of c.tabs) ts.push(...walkTexts(demo.inspectorNodes(fd, c.st, tab))); out.push({ texts: ts }); }
  else if (c.op === 'browser_e2e') out.push(await runBrowser(c.root));
}
process.stdout.write(JSON.stringify(out));
