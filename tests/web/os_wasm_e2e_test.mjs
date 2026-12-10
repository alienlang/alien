#!/usr/bin/env node
// tests/web/os_wasm_e2e_test.mjs -- End-to-end verification suite for the AlienOS /os/ Wasm32 demo.
// Runs BOTH:
//   1. Headless Node v24 E2E over compiled $ALIEN_OS_DIST (default dist/alien-os-demo):
//      - Wasm 1.0 invariants: 0 imports, stripped name section, <= 16 initial pages, all required exports,
//        raw (<= 400 KiB) & gzip-9 (<= 160 KiB) byte-size ratchets.
//      - Resize-idempotent snapshot transitions across boot, crash nic, Capstone V2 (boot, consent, export,
//        replay, SSRF, zone, secret-class-2 provenance), and Capstone V2.1 (vTPM S0..S6, KeystoreCap
//        OBJ_KEYSTORE=14 mint, 4-step AOSKBLK1 AES-256-GCM-SIV CoW, NEG-11 rollback & NEG-12 unseal/mint).
//      - Hostile V2 & V2.1 snapshot mutation rejection (ERR_STATE:, caller snapshot untouched).
//      - Standalone HTML CSP SHA-256 hash integrity, zero HTML sinks, zero external URLs, DOM-only rendering.
//   2. Real-browser Headless Chromium interactive E2E gate (when playwright-core + Chromium are installed;
//      fails closed under --require-browser, prints [SKIP] honestly when absent):
//      - Serves $ALIEN_OS_DIST over 127.0.0.1 and drives desktop (1280x800@1x) AND mobile (390x844@2x)
//        interactive clicks across Capstone V2 + V2.1 buttons, asserting live DOM updates & 0 console/CSP errors.

import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, '../..');
const DIST_DIR = process.env.ALIEN_OS_DIST || path.join(REPO_ROOT, 'dist', 'alien-os-demo');
const REQUIRE_BROWSER = process.argv.includes('--require-browser');

const MAX_WASM_RAW_BYTES = 409600; // 400 KiB post-#685 diet ratchet
const MAX_WASM_GZ9_BYTES = 163840; // 160 KiB gzip-9 ratchet

const TE = new TextEncoder();
const TD = new TextDecoder('utf-8', { fatal: true });

function callWasm(exp, fn, bytes, initCap = 65536) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  let inPtr = 0;
  let inLen = 0;
  if (bytes !== null) {
    inLen = bytes.length;
    inPtr = alloc(Math.max(1, inLen));
    if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(bytes);
  }
  let cap = initCap;
  let outPtr = alloc(cap);
  let resized = false;
  try {
    let rc = Number(bytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    if (rc <= -2) {
      resized = true;
      free(outPtr, cap);
      cap = -rc - 1;
      outPtr = alloc(cap);
      rc = Number(bytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)));
      assert.equal(rc, cap, `resize length mismatch: got ${rc}, expected ${cap}`);
    }
    assert.ok(rc > 0 && rc <= cap, `unexpected wasm rc=${rc}`);
    return { text: TD.decode(new Uint8Array(memory.buffer, outPtr, rc).slice()), resized };
  } finally {
    free(outPtr, cap);
    if (inPtr) free(inPtr, Math.max(1, inLen));
  }
}

async function testNodeWasmAndCspGate() {
  const wasmPath = path.join(DIST_DIR, 'alien_os.wasm');
  const indexPath = path.join(DIST_DIR, 'index.html');
  const cssPath = path.join(DIST_DIR, 'os_demo.css');
  const mjsPath = path.join(DIST_DIR, 'os_demo.mjs');
  const standalonePath = path.join(DIST_DIR, 'alien_os_standalone.html');

  for (const p of [wasmPath, indexPath, cssPath, mjsPath, standalonePath]) {
    assert.ok(fs.existsSync(p), `missing dist artifact: ${p}`);
  }

  // 1. Wasm binary invariants + byte-size ratchets
  const raw = fs.readFileSync(wasmPath);
  const gz9 = zlib.gzipSync(raw, { level: 9 });
  assert.ok(raw.length <= MAX_WASM_RAW_BYTES, `alien_os.wasm raw ${raw.length} B > ${MAX_WASM_RAW_BYTES} B ratchet`);
  assert.ok(gz9.length <= MAX_WASM_GZ9_BYTES, `alien_os.wasm gz9 ${gz9.length} B > ${MAX_WASM_GZ9_BYTES} B ratchet`);

  const mod = await WebAssembly.compile(raw);
  assert.deepEqual(WebAssembly.Module.imports(mod), [], 'alien_os.wasm must have 0 imports');
  assert.equal(WebAssembly.Module.customSections(mod, 'name').length, 0, 'name section must be stripped');

  const inst = await WebAssembly.instantiate(mod, {});
  const exp = inst.exports;
  assert.ok(exp.memory instanceof WebAssembly.Memory, 'memory export missing');
  assert.ok(exp.memory.buffer.byteLength <= 16 * 65536, 'initial linear memory must stay <= 16 pages (1 MiB)');
  for (const fn of ['alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free', 'alien_wasm_reset', 'os_boot_json', 'os_step_json']) {
    assert.equal(typeof exp[fn], 'function', `missing required export ${fn}`);
  }
  assert.equal(exp.alien_lib_init(), 0);

  // 2. Resize-idempotent boot & mutating transition
  const bSmall = callWasm(exp, exp.os_boot_json, null, 16);
  const bFull = callWasm(exp, exp.os_boot_json, null, 65536);
  assert.equal(bSmall.resized, true);
  assert.equal(bSmall.text, bFull.text, 'os_boot_json must be resize-idempotent');
  const boot = JSON.parse(bFull.text);
  assert.equal(boot.ok, true);

  let st = boot.state;
  const step = (cmd, cap = 65536) => {
    const r = callWasm(exp, exp.os_step_json, TE.encode(JSON.stringify({ state: st, cmd })), cap);
    const j = JSON.parse(r.text);
    assert.equal(j.ok, true, `command '${cmd}' failed: ${j.output}`);
    st = j.state;
    return { out: j.output, resized: r.resized };
  };

  const cr = step('crash nic', 16);
  assert.equal(cr.resized, true);
  assert.equal(st.domains.nic.restarts, 1, 'crash nic resize retry must execute exactly once');
  step('reset');

  // 3. Capstone V2 transitions
  const cb = step('capstone-boot').out;
  assert.ok(cb.includes('AOSU1/AOSC') && cb.includes('FloorPort 1->2'), cb);
  assert.ok(step('cap consent sunset 100').out.includes('ERR_PERM'));
  assert.ok(step('cap consent sunset 450').out.includes('minted one-shot Cap32 h1'));
  assert.ok(step('cap export h1 169.254.169.254 alien-pic').out.includes('ERR_SSRF'));
  assert.ok(step('cap export h1 10.42.0.1 alien-ai').out.includes('ERR_ZONE'));
  const ex = step('cap export h1 10.42.0.1 alien-pic').out;
  assert.ok(ex.includes('AOSN1 EXPORT OK') && ex.includes('AOSRCPT1') && ex.includes('CoW #1'), ex);
  assert.ok(step('cap export h1 10.42.0.1 alien-pic').out.includes('ERR_STALE'));
  assert.ok(step('cap consent secret 450').out.includes('minted one-shot Cap32 h2'));
  assert.ok(step('cap export h2 10.42.0.1 alien-pic').out.includes('ERR_PROVENANCE'));
  assert.equal(st.capstone.dom_hwm, 2);
  assert.equal(st.capstone.handles.h2.state, 'live');

  // 4. Capstone V2.1 vTPM 2.0 / KeystoreCap / AOSKBLK1 CoW / NEG-11 / NEG-12
  assert.ok(step('cap ks-mint').out.includes('ERR_STATE'), 'ks-mint before vtpm-boot must fail');
  const vb = step('cap vtpm-boot').out;
  assert.ok(vb.includes('S0..S6') && vb.includes('TPM_H_MARKER') && vb.includes('TPM_H_SEED') && vb.includes('PCR 12/13'), vb);
  assert.equal(st.capstone.v21.vtpm_stage, 'S6');
  assert.equal(st.capstone.v21.pcr12_closed, 1);

  assert.ok(step('cap ks-mint alien-pic').out.includes('AOS_EPERM'), 'wrong-domain mint must deny AOS_EPERM');
  const km = step('cap ks-mint').out;
  assert.ok(km.includes('KEYSTORECAP MINT OK') && km.includes('OBJ_KEYSTORE=14') && km.includes('REGION3'), km);
  assert.equal(st.capstone.v21.ks_cap, 'ks1');

  const ks = step('cap ks-seal export.log').out;
  assert.ok(ks.includes('AOSKBLK1 SEAL OK') && ks.includes('RESERVE') && ks.includes('AES-256-GCM-SIV'), ks);
  assert.equal(st.capstone.v21.cow_phase, 'SEALED');
  assert.ok(step('cap ks-seal export.log').out.includes('AOS_EAOSK_STALE'));
  // L5/N5: Minting while SEALED denies without swapping ks_cap; mismatched commit payload denies cleanly.
  assert.ok(step('cap ks-mint').out.includes('AOS_EAOSK_STALE'), 'ks-mint while SEALED must fail');
  assert.equal(st.capstone.v21.ks_cap, 'ks1', 'ks_cap must not swap while SEALED');
  assert.ok(step('cap ks-commit wrong.log').out.includes('does not match sealed payload'), 'mismatched commit payload must deny');
  assert.equal(st.capstone.v21.cow_phase, 'SEALED', 'mismatched commit payload must preserve SEALED phase');

  const kc1 = step('cap ks-commit export.log').out;
  assert.ok(kc1.includes('AOSKBLK1 COMMIT OK') && kc1.includes('STAGE_ROOT') && kc1.includes('TPM_H_FRESH'), kc1);
  assert.equal(st.capstone.v21.cow_phase, 'IDLE');
  assert.equal(st.capstone.v21.fresh_gen, 2);
  assert.equal(st.capstone.v21.sealed_blocks.length, 1);

  // L6: V2.1 mutating transition under cap=16 forces resize retry and proves exact-once execution.
  const kc2 = step('cap ks-commit export.log', 16);
  assert.equal(kc2.resized, true, 'cap ks-commit with cap=16 must exercise resize retry');
  assert.ok(kc2.out.includes('4-step RESERVE->SEAL->STAGE_ROOT->COMMIT') && st.capstone.v21.fresh_gen === 3, kc2.out);

  // M1/N1: Monotonic TPM NV anchors across cap vtpm-boot, cap boot, AND OS reset (Reboot OS).
  const monoSeq = [
    'cap vtpm-boot', 'cap boot', 'reset', 'cap vtpm-boot', 'cap status', 'cap boot',
    'cap neg-rollback 1', 'cap neg-rollback 3', 'cap neg-rollback 99', 'cap neg-rollback 1000001',
    'cap neg-unseal init', 'cap neg-unseal alien-pic',
  ];
  let minGen = st.capstone.v21.fresh_gen;
  const monoOuts = {};
  for (const mcmd of monoSeq) {
    monoOuts[mcmd] = step(mcmd).out;
    assert.ok(st.capstone.v21.fresh_gen >= minGen, `fresh_gen decreased after '${mcmd}'`);
    minGen = st.capstone.v21.fresh_gen;
  }
  assert.ok(monoOuts['cap vtpm-boot'].includes('AOS_EAOSK_STALE'), 're-running vtpm-boot must deny rollback');
  assert.ok(monoOuts['reset'].includes('TPM NV preserved: stage=S6'), 'reset must preserve S6 TPM NV');
  assert.ok(monoOuts['cap status'].includes('pre-boot') && monoOuts['cap status'].includes('fresh_gen=3'), 'post-reset cap status shows pre-boot with persisted NV');
  assert.ok(monoOuts['cap boot'].includes('TPM NV preserved'), 'cap boot must preserve S6 TPM NV anchors');
  assert.equal(st.capstone.booted, 1);
  assert.equal(st.capstone.v21.fresh_gen, 3);
  assert.equal(st.capstone.v21.write_ctr, 5);
  assert.equal(st.capstone.v21.sealed_blocks.length, 2);
  // L4/N4: Live predicate evaluation for neg-rollback [gen] (incl. out-of-range) and neg-unseal [caller].
  assert.ok(monoOuts['cap neg-rollback 1'].includes('AOS_EAOSK_STALE') && monoOuts['cap neg-rollback 1'].includes('rollback to gen=1 <'));
  assert.ok(monoOuts['cap neg-rollback 3'].includes('single-block replay at gen=3 =='));
  assert.ok(monoOuts['cap neg-rollback 99'].includes('unanchored future gen=99 >'));
  assert.ok(monoOuts['cap neg-rollback 1000001'].includes('out of range (0..1000000)'));
  assert.ok(monoOuts['cap neg-unseal init'].includes('AOS_EKEY_SEALED') && !monoOuts['cap neg-unseal init'].includes('AOS_EPERM'));
  assert.ok(monoOuts['cap neg-unseal alien-pic'].includes('AOS_EKEY_SEALED') && monoOuts['cap neg-unseal alien-pic'].includes('AOS_EPERM'));

  const statusOut = step('cap status').out;
  assert.ok(statusOut.includes('stage=S6') && statusOut.includes('pcr12=CLOSED') && statusOut.includes('ks_cap=ks1') && statusOut.includes('AOSKBLK1 gen=3'), statusOut);

  // 5. Browser-session reset preserves TPM NV & hostile V2/V2.1 snapshot mutations fail closed with ERR_STATE:
  const demo = await import(pathToFileURL(mjsPath).href);
  globalThis.window = { __ALIEN_OS_WASM_B64__: raw.toString('base64') };
  const loaded = await demo.loadAlienOsWasm();
  const sess = demo.createOsSession(loaded);

  const rstSess = await demo.stepOsState(sess, st, 'reset');
  assert.equal(rstSess.ok, true, 'stepOsState reset must succeed');
  assert.equal(rstSess.state.capstone.booted, null, 'browser reset enters pre-boot V2 state');
  assert.equal(rstSess.state.capstone.v21.fresh_gen, 3, 'browser Reboot OS must preserve TPM NV fresh_gen');
  assert.equal(rstSess.state.capstone.v21.write_ctr, 5, 'browser Reboot OS must preserve TPM NV write_ctr');
  assert.equal(rstSess.state.capstone.v21.sealed_blocks.length, 2, 'browser Reboot OS must preserve sealed_blocks');

  const clone = (x) => JSON.parse(JSON.stringify(x));
  const hostile = [];
  const mutCap = (label, fn) => { const h = clone(st); fn(h.capstone); hostile.push([label, h]); };
  mutCap('S6 with pcr12_closed=0', (c) => { c.v21.pcr12_closed = 0; });
  mutCap('S0 with forged ks_cap', (c) => { c.v21.vtpm_stage = 'S0'; c.v21.pcr12_closed = 0; c.v21.fresh_gen = 0; c.v21.write_ctr = 0; c.v21.sealed_blocks = []; });
  mutCap('rewound write_ctr', (c) => { c.v21.write_ctr = 2; });
  mutCap('IDLE write_ctr inflated (+500)', (c) => { c.v21.write_ctr = c.v21.fresh_gen + 500; });
  mutCap('fresh_gen=5 with empty sealed_blocks', (c) => { c.v21.fresh_gen = 5; c.v21.write_ctr = 7; c.v21.sealed_blocks = []; });
  mutCap('forged high counters + 20 forged blocks', (c) => {
    c.v21.fresh_gen = 1000; c.v21.write_ctr = 10000; c.v21.ks_next = 100; c.v21.ks_cap = 'ks99'; c.v21.cow_phase = 'SEALED'; c.v21.cow_payload = 'p';
    c.v21.sealed_blocks = Array.from({ length: 20 }, () => 'AOSKBLK1 gen=1 wctr=0 forged root=sha256:00000000.. (pwned)');
  });
  mutCap('forged root hex-tag in sealed_blocks', (c) => {
    c.v21.sealed_blocks[0] = 'AOSKBLK1 gen=2 wctr=3 4096B AES-256-GCM-SIV root=sha256:00000000.. (pwned)';
  });
  mutCap('mismatched ks_cap vs ks_next', (c) => { c.v21.ks_cap = 'ks7'; });
  mutCap('fabricated sealed_blocks > fresh_gen-1', (c) => { c.v21.fresh_gen = 1; c.v21.write_ctr = 3; });
  mutCap('invalid cow_phase', (c) => { c.v21.cow_phase = 'COMMITTED'; });
  mutCap('non-empty cow_payload in IDLE', (c) => { c.v21.cow_payload = 'stale.log'; });
  mutCap('extra v21 key', (c) => { c.v21.rogue = 1; });
  mutCap('control byte in sealed_blocks', (c) => {
    c.v21.sealed_blocks[0] = c.v21.sealed_blocks[0].replace('(export.log)', '(export\u001blog)');
  });
  mutCap('forged v21 with booted=null', (c) => {
    c.booted = null; c.next_h = 1; c.handles = {}; c.dom_hwm = 1; c.cow_count = 0; c.exports = []; c.v21.pcr12_closed = 0;
  });
  mutCap('consumed cls=2 with dom_hwm=1', (c) => {
    c.dom_hwm = 1;
    c.next_h = 2;
    c.handles = { h1: { id: 'h1', file: 'secret.ppm', cls: 2, owner: 'alien-pic', gen: 1, epoch: 3, state: 'consumed' } };
  });
  mutCap('extra capstone key', (c) => { c.extra = 1; });

  for (const [label, h] of hostile) {
    const r = await demo.stepOsState(sess, h, 'cap status');
    assert.equal(r.ok, false, `hostile mutation '${label}' should fail`);
    assert.equal(r.state, h, `hostile mutation '${label}' must not replace caller state`);
    assert.match(r.output, /^ERR_STATE:/, `hostile mutation '${label}' must return ERR_STATE:`);
  }

  // 6. Standalone HTML CSP hash pins & DOM-only rendering check
  const mjsSrc = fs.readFileSync(mjsPath, 'utf8');
  for (const sink of ['innerHTML', 'outerHTML', 'insertAdjacentHTML', 'document.write', 'DOMParser', 'eval(', 'new Function']) {
    assert.ok(!mjsSrc.includes(sink), `os_demo.mjs must not use ${sink}`);
  }
  const sa = fs.readFileSync(standalonePath, 'utf8');
  assert.ok(!sa.includes('\r'), 'standalone HTML must not contain CR');
  const cspM = /<meta http-equiv="Content-Security-Policy" content="([^"]+)"/.exec(sa);
  assert.ok(cspM, 'standalone CSP meta missing');
  const dirs = Object.fromEntries(cspM[1].split(';').map((d) => d.trim().split(/\s+/)).map(([k, ...v]) => [k, v]));
  assert.deepEqual(dirs['require-trusted-types-for'], ["'script'"]);
  assert.deepEqual(dirs['connect-src'], ["'none'"]);
  const blocks = [...sa.matchAll(/<(script|style)([^>]*)>([\s\S]*?)<\/\1>/g)];
  assert.equal(blocks.length, 3, 'standalone HTML must contain exactly 2 inline scripts + 1 inline style');
  for (const blk of blocks) {
    const pin = `'sha256-${crypto.createHash('sha256').update(blk[3], 'utf8').digest('base64')}'`;
    assert.ok(dirs[`${blk[1]}-src`].includes(pin), `standalone CSP missing pin for ${blk[1]}`);
  }

  // Render all 5 tabs through a fake DOM that throws on innerHTML/outerHTML
  const fakeDoc = {
    createElement(tag) {
      const node = { tag, kids: [], className: '', append(...ks) { this.kids.push(...ks); } };
      for (const p of ['innerHTML', 'outerHTML']) {
        Object.defineProperty(node, p, { set() { throw new Error(`${p} forbidden`); }, get() { throw new Error(`${p} forbidden`); } });
      }
      return node;
    },
    createTextNode(text) { return { text }; },
  };
  const capTexts = [];
  const walk = (n) => { if (typeof n?.text === 'string') capTexts.push(n.text); else if (Array.isArray(n?.kids)) n.kids.forEach(walk); };
  for (const tab of ['domains', 'capstone', 'caps', 'frames', 'audit']) {
    demo.inspectorNodes(fakeDoc, st, tab).forEach(walk);
  }
  assert.ok(capTexts.includes('S6') && capTexts.includes('CLOSED') && capTexts.includes('ks1 (R3)'), 'V2.1 inspector nodes missing');
  assert.ok(capTexts.some((t) => t.includes('AOSKBLK1 gen=3')), 'AOSKBLK1 sealed block node missing');

  console.log(
    `[PASS] Part 1 (Node v24): alien_os.wasm=${raw.length} B raw / ${gz9.length} B gz9 (<= ${MAX_WASM_RAW_BYTES}/${MAX_WASM_GZ9_BYTES}), ` +
    `0 imports, resize-idempotent, Capstone V2 + V2.1 vTPM/KeystoreCap/AOSKBLK1/NEG-11/NEG-12, ` +
    `${hostile.length} hostile snapshots rejected, standalone CSP hash pins & text-only DOM verified`,
  );
}

async function findPlaywright() {
  const candidates = [
    process.env.PLAYWRIGHT_CORE_PATH,
    path.join(REPO_ROOT, 'node_modules', 'playwright-core'),
    path.join(REPO_ROOT, 'node_modules', 'playwright'),
  ].filter(Boolean);
  const req = createRequire(import.meta.url);
  for (const c of candidates) {
    if (fs.existsSync(c)) {
      try { return req(c); } catch (_) {}
    }
  }
  return null;
}

async function runBrowserJourney(browser, baseUrl, label, viewport, deviceScaleFactor) {
  const ctx = await browser.newContext({ viewport, deviceScaleFactor });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

  await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
  await page.waitForFunction(() => document.getElementById('stats-bar')?.textContent?.includes('tick=1'), { timeout: 15000 });

  // 1. Click Capstone V2 scenario button -> verify live terminal + inspector DOM
  await page.locator('.scenarios button', { hasText: 'Capstone V2: Boot + Consent + LAN Export' }).click();
  await page.waitForFunction(() => document.getElementById('inspector-body')?.textContent?.includes('AOSRCPT1'), { timeout: 10000 });

  // 2. Click Capstone V2.1 vTPM + KeystoreCap + AOSKBLK1 CoW button
  await page.locator('.scenarios button', { hasText: 'Capstone V2.1: vTPM S0..S6 + KeystoreCap + AOSKBLK1 CoW' }).click();
  await page.waitForFunction(() => {
    const txt = document.getElementById('inspector-body')?.textContent || '';
    return txt.includes('S6') && txt.includes('CLOSED') && txt.includes('ks1 (R3)') && txt.includes('AOSKBLK1 gen=2');
  }, { timeout: 10000 });

  // 3. Click Capstone V2.1 NEG-11 + NEG-12 attack button
  await page.locator('.scenarios button', { hasText: 'Capstone V2.1: NEG-11 Rollback + NEG-12 Unseal/Mint Attacks' }).click();
  await page.waitForFunction(() => {
    const txt = document.getElementById('inspector-body')?.textContent || '';
    return txt.includes('AOS_EAOSK_STALE') && txt.includes('AOS_EKEY_SEALED') && txt.includes('AOS_EPERM');
  }, { timeout: 10000 });

  // 4. Mobile viewport overflow check
  if (viewport.width <= 420) {
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
    assert.ok(overflow <= 1, `${label}: horizontal document overflow ${overflow}px`);
  }

  assert.deepEqual(errors, [], `${label}: unexpected console/page/CSP errors: ${errors.join('; ')}`);
  await ctx.close();
}

async function testRealBrowserGate() {
  const pw = await findPlaywright();
  if (!pw) {
    const msg = 'playwright-core / Chromium not installed';
    if (REQUIRE_BROWSER) throw new Error(`REAL-BROWSER GATE required but ${msg}`);
    console.log(`[SKIP] Part 2 (Real-Browser Chromium E2E): ${msg}`);
    return;
  }

  const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.mjs': 'application/javascript; charset=utf-8',
    '.wasm': 'application/wasm',
  };
  const rootDir = path.resolve(DIST_DIR);
  const server = http.createServer((req, res) => {
    const urlPath = (req.url || '/').split('?')[0];
    const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
    const full = path.resolve(rootDir, rel);
    const relBack = path.relative(rootDir, full);
    if (!relBack || relBack.startsWith('..') || path.isAbsolute(relBack) || !fs.existsSync(full) || !fs.statSync(full).isFile()) {
      res.writeHead(404);
      res.end('not found');
      return;
    }
    res.writeHead(200, { 'Content-Type': MIME[path.extname(full)] || 'application/octet-stream' });
    fs.createReadStream(full).pipe(res);
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  let browser;
  try {
    try {
      browser = await pw.chromium.launch({ headless: true, args: ['--no-sandbox', '--disable-gpu'] });
    } catch (e) {
      if (String(e?.message || e).includes("Executable doesn't exist")) {
        const msg = 'Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH';
        if (REQUIRE_BROWSER) throw new Error(`REAL-BROWSER GATE required but ${msg}`);
        console.log(`[SKIP] Part 2 (Real-Browser Chromium E2E): ${msg}`);
        return;
      }
      throw e;
    }

    await runBrowserJourney(browser, baseUrl, 'desktop-1280x800@1x', { width: 1280, height: 800 }, 1);
    await runBrowserJourney(browser, baseUrl, 'mobile-390x844@2x', { width: 390, height: 844 }, 2);
    console.log('[PASS] Part 2 (Real-Browser Chromium E2E): desktop 1280x800@1x + mobile 390x844@2x Capstone V2 + V2.1 clicks, 0 CSP/console errors');
  } finally {
    if (browser) await browser.close();
    await new Promise((resolve) => server.close(resolve));
  }
}

await testNodeWasmAndCspGate();
await testRealBrowserGate();
