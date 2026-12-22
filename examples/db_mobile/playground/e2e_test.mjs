#!/usr/bin/env node
/**
 * Automated Node.js live E2E & adversarial regression suite for the AlienDB Mobile Interactive Web Playground.
 * The static bundle (manifest schema, exact 13-file inventory, SHA-256 digests, 0-import Wasm32, CSP, HTML/CSS,
 * offline-URL hygiene) is verified by publish_pages.aln, and the pure core (formatters, view patches, corpus, BFPRT)
 * by tests/db_mobile/playground_core_suite.aln; this suite covers the JS bridge in V8: fail-closed integrity, the
 * playground_core.wasm C-ABI, fail-closed buildTree, a fake-DOM UI smoke run, and all 5 live interactive panels +
 * concurrency regressions.
 *
 * Usage: node examples/db_mobile/playground/e2e_test.mjs [BUNDLE_DIR]
 */

import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';

const bundleDir = path.resolve(process.argv[2] || 'build/db-mobile-pages');
assert.ok(fs.existsSync(bundleDir) && fs.lstatSync(bundleDir).isDirectory(), `missing bundle directory: ${bundleDir}`);
const readBundle = (f) => new Uint8Array(fs.readFileSync(path.join(bundleDir, f)));
const manifest = JSON.parse(fs.readFileSync(path.join(bundleDir, 'playground_manifest.json'), 'utf8'));
const fullWasmBytes = readBundle('profile_full.wasm');
const sealWasmBytes = readBundle('profile_seal.wasm');
const coreWasmBytes = readBundle('playground_core.wasm'), codecWasmBytes = readBundle('web_codec.wasm');
const coreMeta = manifest.modules.playground_core, zeroSha = '0'.repeat(64);

const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const { AlienDBError } = await import(pathToFileURL(path.join(bundleDir, 'index.mjs')).href);
const {
  PlaygroundController, buildTree, catalogOps, createInMemoryOpfsProvider, createSearchCoordinator, embedText32,
  ensurePlaygroundCoreLoaded, formatHexPreview, hasPlaygroundCore, initPlaygroundCore, makeSampleAdmcFrame,
  playgroundView, reviveBig, validateManifest, verifyWasmIntegrity,
} = appMod;
const isCode = (code) => (e) => e instanceof AlienDBError && e.code === code;
const rejectsCode = (fn, code, msg) => assert.rejects(fn, isCode(code), msg);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 1. JS integrity: verifyWasmIntegrity accepts all 3 modules; truncated or mismatched bytes fail closed
const MODULES = [['profile_full', fullWasmBytes], ['profile_seal', sealWasmBytes], ['playground_core', coreWasmBytes]];
for (const [key, bytes] of MODULES) {
  const meta = manifest.modules[key], label = `${key}.wasm`;
  assert.equal((await verifyWasmIntegrity(bytes, meta, label)).sha256, meta.sha256, `${key} sha256 mismatch`);
  await rejectsCode(() => verifyWasmIntegrity(bytes.subarray(0, 100), meta, label), 'integrity-error', `${key} cut`);
  await rejectsCode(() => verifyWasmIntegrity(bytes, { ...meta, sha256: zeroSha }, label), 'integrity-error', key);
}
await rejectsCode(() => verifyWasmIntegrity(coreWasmBytes, null, 'core'), 'integrity-error', 'missing meta fails');

// H: zero pre-verify instantiation on fresh load + TOCTOU-immune owned snapshot + already-loaded mismatch
initPlaygroundCore(null);
const badCoreMeta = { ...coreMeta, sha256: zeroSha };
const loadBadCore = (extra = {}) => ensurePlaygroundCoreLoaded({ expectedMeta: badCoreMeta, ...extra });
await rejectsCode(() => loadBadCore({ bytes: coreWasmBytes }), 'integrity-error', 'bytes mismatch');
assert.equal(hasPlaygroundCore(), false, 'mismatched loads must leave hasPlaygroundCore() === false');
{
  const mut = coreWasmBytes.slice(), verP = verifyWasmIntegrity(mut, coreMeta, 'playground_core.wasm');
  mut[0] ^= 0xff;
  assert.equal((await verP).owned[0], coreWasmBytes[0], 'verifyWasmIntegrity must snapshot caller bytes first');
}
await ensurePlaygroundCoreLoaded({ bytes: coreWasmBytes, expectedMeta: coreMeta });
assert.equal(hasPlaygroundCore(), true, 'playground_core.wasm must be instantiated and active');
await rejectsCode(() => loadBadCore(), 'integrity-error', 'already-loaded core must still fail closed');
assert.ok(validateManifest(manifest) !== null, 'valid manifest must pass Wasm validateManifest');
assert.equal(validateManifest({ schema: 'wrong' }), null, 'invalid schema must fail Wasm validateManifest');

// 2. JS bridge over the pure Wasm32 exports (formatters, view patches, corpus, BFPRT, and PK lanes are covered
// natively by tests/db_mobile/playground_core_suite.aln): BigInt revival, temp spans, u64 split, and hex bounds
const ops = catalogOps(0, 260);
assert.deepEqual([ops.length, ops[249].row.pk, ops[250].row.pk, ops[259].row.values[0], typeof ops[3].row.values[4]],
  [260, 250n, 251n, 260n, 'bigint'], 'catalog ops must carry BigInt pk/popularity across the 250-doc chunk boundary');
for (const [at, n] of [[2 ** 32, 1], [0.5, 1], [-1, 1], [0, -1], [0x7fffffff, 1]]) {
  assert.throws(() => catalogOps(at, n), isCode('bad-argument'), `catalog range ${at}+${n} must fail closed`);
}
assert.deepEqual(JSON.parse('{"a":"42n","b":{"$bi":"42"},"c":{"$bi":"42","x":1}}', reviveBig),
  { a: '42n', b: 42n, c: { $bi: '42', x: 1 } }, 'only exact {"$bi"} objects revive as BigInt');
const l2 = (v) => v.reduce((a, x) => a + x * x, 0);
assert.ok(Math.abs(l2(embedText32('offline encrypted sync')) - 1.0) < 1e-4, 'embedText32 must be unit L2-normalized');
{
  const ref = new Float64Array(32);
  const fnv3 = (...cs) => cs.reduce((h, c) => Math.imul(h ^ c, 16777619) >>> 0, 2166136261 >>> 0);
  for (const [c0, c1, c2, cnt] of [[32, 97, 97, 1], [97, 97, 97, 139998], [97, 97, 32, 1]]) {
    const h = fnv3(c0, c1, c2);
    ref[16 + (h & 15)] += ((h & 16) === 0 ? -0.45 : 0.45) * cnt;
  }
  const inv = 1.0 / Math.sqrt(l2(ref)), expected = Array.from(ref, (x) => Math.round(x * inv * 1e6) / 1e6);
  assert.deepEqual(embedText32('a'.repeat(140000)), expected, '140 KiB unbroken token via a temporary span');
  assert.deepEqual(embedText32(' '.repeat(131070) + 'encrypt'), embedText32('encrypt'), 'scratch-cap boundary parity');
}
const highGroupId = (1n << 63n) + 7n, sampleFrame = makeSampleAdmcFrame(highGroupId, 1);
assert.equal(sampleFrame.byteLength, 68);
assert.equal(new TextDecoder().decode(sampleFrame.subarray(0, 4)), 'ADMC');
const frameView = new DataView(sampleFrame.buffer, sampleFrame.byteOffset, 68);
assert.equal(frameView.getBigUint64(8, true), highGroupId, 'full u64 groupId preserved');
assert.ok(formatHexPreview(sampleFrame, 16).includes('41 44 4d 43'));
assert.ok(formatHexPreview(new Uint8Array(100000), 32).includes('(+99968 more authenticated bytes)'), '>64 KiB slice');
assert.throws(() => playgroundView('nope', {}), isCode('bad-argument'));

// Direct Wasm C-ABI: ABI v3, NaN/bounds medians, i64 PK lane ABI, invalid UTF-8, and zero sealed-plaintext copies
{
  const e = new WebAssembly.Instance(new WebAssembly.Module(coreWasmBytes), {}).exports;
  assert.deepEqual([e.alien_lib_init(), e.pg_version()], [0, 3], 'init ok + ABI v3');
  const p = Number(e.alien_wasm_alloc(33792)) >>> 0, outP = Number(e.alien_wasm_alloc(1024)) >>> 0;
  const put = (bytes) => new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
  try {
    assert.ok(Number.isNaN(e.pg_median_f64(p, 0)) && Number.isNaN(e.pg_median_f64(p, 4097)), 'count bounds -> NaN');
    put(new Uint8Array(Float64Array.of(1.0, NaN, 2.0).buffer));
    assert.ok(Number.isNaN(e.pg_median_f64(p, 3)), 'any NaN element must yield NaN');
    assert.equal(e.pg_recover_pk_lane_a((1n << 60n) - 3n), (1n << 60n) - 2n, 'i64 ABI: max odd PK -> 2^60-2');
    assert.equal(e.pg_recover_pk_lane_a(1n << 62n), -1n, 'non-fixnum PK must fail closed (-1)');
    for (const badUtf8 of [[0xff], [0xc0, 0x80], [0xed, 0xa0, 0x80]]) {
      put(badUtf8);
      assert.equal(e.pg_validate_text_input(0, p, badUtf8.length, outP, 512), -1, 'invalid UTF-8 must return -1');
    }
    const canary = new TextEncoder().encode('CANARY_SECRET_ZERO_HEAP_COPY_9F3A7C1D_XY');
    put(canary);
    assert.equal(e.pg_validate_text_input(3, p, canary.byteLength, outP, 512), canary.byteLength);
    new Uint8Array(e.memory.buffer, p, canary.byteLength).fill(0);
    new Uint8Array(e.memory.buffer, outP, canary.byteLength).fill(0);
    assert.equal(Buffer.from(e.memory.buffer).indexOf(Buffer.from(canary)), -1, 'zero sealed plaintext left in memory');
  } finally {
    e.alien_wasm_free(outP, 1024);
    e.alien_wasm_free(p, 33792);
  }
}
{
  const RealInstance = WebAssembly.Instance, seen = { renders: 0, frees: 0, bad: -1, alias: () => {} };
  WebAssembly.Instance = class extends RealInstance {
    get exports() {
      const e = (seen.e = super.exports);
      return { ...e, alien_wasm_alloc: (n) => seen.alias(n) ?? e.alien_wasm_alloc(n),
        alien_wasm_free: (p, n) => (p === seen.bad ? seen.frees++ : e.alien_wasm_free(p, n)),
        pg_view_json: (...a) => (seen.renders++, e.pg_view_json(...a)) };
    }
  };
  const overlap = (err) => isCode('protocol-error')(err) && /overlap/.test(err.message);
  const span = () => new Uint8Array(seen.e.memory.buffer, seen.bad, 16);
  const alloc = (n) => Number(seen.e.alien_wasm_alloc(n)) >>> 0;
  try {
    // Temp in + out aliasing each other, then a temp out aliasing the unused tail of the scratch input span.
    for (const tail of [false, true]) {
      seen.alias = (n) => (n === 131072 ? (seen.inPtr = alloc(n)) : undefined);
      initPlaygroundCore(coreWasmBytes);
      seen.bad = tail ? seen.inPtr + 65536 : alloc(1 << 24);
      seen.alias = (n) => (n > 262144 ? seen.bad : undefined);
      span().fill(0xa5);
      assert.throws(() => playgroundView('tel', { pad: 'x'.repeat(tail ? 30000 : 300000) }), overlap, `tail=${tail}`);
      assert.deepEqual([seen.renders, seen.frees, hasPlaygroundCore(), span().every((b) => b === 0xa5)],
        [0, 0, false, true], `aliased spans untouched, faulty core dropped (tail=${tail})`);
    }
    seen.alias = (n) => (n === 131072 ? (seen.inPtr = alloc(n)) : undefined);
    initPlaygroundCore(coreWasmBytes);
    [seen.bad, seen.alias] = [seen.inPtr + 64, (n) => (n > 1e6 ? 0 : n > 131072 ? seen.bad : undefined)];
    span().fill(0xa5);
    assert.throws(() => playgroundView('tel', { pad: 'x'.repeat(140000) }), overlap, 'temp input aliasing scratch');
    assert.deepEqual([seen.frees, hasPlaygroundCore(), span().every((b) => b === 0xa5)], [0, false, true]);
    seen.alias = () => (seen.scratch ??= alloc(1 << 20));
    assert.throws(() => initPlaygroundCore(coreWasmBytes), overlap, 'overlapping scratch spans at init');
  } finally { WebAssembly.Instance = RealInstance; }
  await ensurePlaygroundCoreLoaded({ bytes: coreWasmBytes, expectedMeta: coreMeta });
}

// M3: geometric-growth in-memory OPFS provider append + truncate parity
{
  const root = await createInMemoryOpfsProvider().storage.getDirectory();
  const sh = await (await root.getFileHandle('geom.bin', { create: true })).createSyncAccessHandle();
  try {
    for (let i = 0; i < 200; i++) sh.write(new Uint8Array(64).fill(0x5a), { at: i * 64 });
    assert.equal(sh.getSize(), 12800);
    sh.truncate(100);
    assert.equal(sh.getSize(), 100);
    sh.truncate(200);
    const out = new Uint8Array(200);
    assert.equal(sh.read(out, { at: 0 }), 200);
    assert.deepEqual([out[99], out[100]], [0x5a, 0]);
  } finally { sh.close(); }
}


// 4. Fake-DOM UI smoke: index.html mount slots only, fail-closed buildTree refusals, auto-boot on import, core
// action ids (chips, typing, modes, sync, note edit, seal + tamper), SVG footprint bars, decrypted readback never
// entering playground_core.wasm, and 1,300-note replica lists in bounded view chunks
{
  class El {
    constructor(tag, ns = '') {
      Object.assign(this, { tag, ns, kids: [], attrs: {}, on: {}, className: '', text: '', value: '' });
      Object.assign(this, { hidden: false, disabled: false, checked: false });
    }
    get textContent() { return this.text + this.kids.map((k) => k.textContent).join(''); }
    set textContent(v) { [this.text, this.kids] = [String(v), []]; }
    setAttribute(k, v) {
      this.attrs[k] = v;
      if (k === 'class') this.className = v;
      if (['disabled', 'checked', 'hidden'].includes(k)) this[k] = true;
      if (k === 'value') this.value = v;
    }
    append(...k) { this.kids.push(...k); }
    addEventListener(t, fn) { (this.on[t] ??= []).push(fn); }
    async fire(t) { for (const fn of this.on[t] || []) await fn({ type: t, target: this, preventDefault() {} }); }
    *all() { yield this; for (const k of this.kids) if (k instanceof El) yield* k.all(); }
  }
  const shell = new El('div');
  const slot = (id) => Object.assign(new El('div'), { attrs: { id } });
  const slots = () => ['pg-top', 'error-banner', 'pg-main'].map(slot);
  shell.kids = slots();
  const $ = (id) => [...shell.all()].find((n) => n.attrs.id === id);
  const prev = { document: globalThis.document, fetch: globalThis.fetch }, RealInstance = WebAssembly.Instance;
  const cores = [];
  WebAssembly.Instance = class extends RealInstance {
    constructor(m, i) {
      super(m, i);
      if (typeof this.exports.pg_view_json === 'function') cores.push(this.exports);
    }
  };
  let failTag = 'main';
  globalThis.document = {
    createElement: (t) => {
      if (t === failTag) throw new Error('injected layout failure');
      return new El(t);
    },
    createElementNS: (ns, t) => new El(t, ns), createTextNode: (t) => ({ textContent: t }), getElementById: $,
  };
  const refused = [{ g: 'script' }, { g: 'svg' }, { g: 'div', at: { onclick: 'x' } }, { g: 'div', at: { style: 'x' } },
    { g: 'input', at: { type: 'file' } }, { g: 'span', at: { id: ' javascript:x' } }, { g: 'div', at: { srcdoc: 'x' } },
    { g: 'span', at: { 'aria-label': 'data:x' } }, { g: 'span', at: { id: 'java\tscript:x' } }, { g: 'p', ns: 'math' },
    { g: 'div', ns: '' }, { g: '#t', t: 'x', ns: 'svg2' },
    { g: 'svg', ns: 'svg', k: [{ g: 'foreignObject' }] }, { g: 'rect', ns: 'svg', at: { href: '#' } },
    { g: 'button', a: 'sync', on: 'mouseover' }];
  for (const spec of refused) {
    assert.throws(() => buildTree(spec, null), isCode('protocol-error'), `must refuse ${JSON.stringify(spec)}`);
  }
  const bar = buildTree({ g: 'svg', ns: 'svg', c: 'bar-svg', k: [{ g: 'rect', c: 'bar-fill', at: { width: '9' } }] });
  assert.deepEqual([bar.ns.endsWith('/svg'), bar.kids[0].ns, bar.kids[0].className], [true, bar.ns, 'bar-fill'],
    'SVG nodes must be created in (and inherit) the SVG namespace');
  globalThis.fetch = async (u) => {
    const raw = readBundle(path.basename(String(u).startsWith('file:') ? fileURLToPath(u) : String(u)));
    const json = async () => JSON.parse(new TextDecoder().decode(raw));
    return { ok: true, status: 200, json, arrayBuffer: async () => raw.buffer };
  };
  let uiCtrl = null;
  try {
    const appUrl = pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href;
    let unhandled = 0;
    const onUnhandled = () => { unhandled++; };
    process.on('unhandledRejection', onUnhandled);
    assert.equal(await (await import(`${appUrl}?autoboot=layout-fail`)).autoBoot, null, 'layout failure resolves null');
    await sleep(20);
    process.off('unhandledRejection', onUnhandled);
    assert.deepEqual([unhandled, $('pg-main').textContent, $('error-banner').hidden], [0, '', false]);
    assert.match($('error-banner').textContent, /^Boot failed: injected layout failure/);
    failTag = null;
    shell.kids = slots();
    uiCtrl = await (await import(`${appUrl}?autoboot=1`)).autoBoot;
    assert.ok(uiCtrl && $('search-input') && cores.length === 2, `auto-boot failed: ${$('error-banner').textContent}`);
    assert.match($('boot-status').textContent, /^Ready \(/, `UI boot failed: ${$('error-banner').textContent}`);
    assert.deepEqual([$('t-doc-count').textContent, $('rep-a-count').textContent], ['1,000', '2 notes']);
    assert.ok($('p1-results').kids.length >= 1 && $('footprint-bars').kids.length === 6, 'results + bars rendered');
    assert.equal($('btn-run-bench').disabled, false, 'boot must enable controls');
    assert.ok($('footprint-bars').kids.every((r) => r.kids[1].tag === 'svg' && r.kids[1].ns), 'SVG footprint bars');
    await $('chip-wasm').fire('click');
    assert.deepEqual([$('p1-query-echo').textContent, $('search-input').value, $('chip-wasm').className,
      $('chip-al').className], ['"wasm"', 'wasm', 'chip active', 'chip'], 'chip click sets query + active chip');
    $('search-input').value = ' sync ';
    await $('search-input').fire('input');
    assert.deepEqual([$('p1-query-echo').textContent, $('chip-sync').className], ['"sync"', 'chip active']);
    await $('btn-sync-replicas').fire('click');
    assert.equal($('p3-state').textContent, 'Converged');
    await [...$('rep-a-list').all()].find((n) => n.tag === 'button').fire('click');
    assert.match([...$('rep-a-list').all()].find((n) => n.className === 'note-body').textContent, /\[edited on A @ /);
    $('seal-toggle').checked = true;
    await $('seal-toggle').fire('change');
    assert.deepEqual([$('p4-tamper-status').textContent, $('seal-controls').hidden], ['Ready to verify', false]);
    await $('btn-tamper-test').fire('click');
    assert.equal($('p4-tamper-status').textContent, 'PASS: Rejected (auth-failed)');
    const canary = 'READBACK_CANARY_7Q2X_NEVER_IN_CORE_9KZ4';
    $('seal-secret-input').value = canary;
    await $('seal-form').fire('submit');
    assert.equal($('p4-readback').textContent, `${canary} (rev 2)`);
    assert.equal(Buffer.from(cores[1].memory.buffer).indexOf(canary), -1, 'decrypted readback must never enter core');
    await $('mode-vector').fire('click');
    assert.deepEqual([$('p2-mode-label').textContent, $('mode-vector').className, $('mode-hybrid').className],
      ['Vector ANN (HNSW)', 'btn mode-btn active', 'btn mode-btn']);
    const calls = [], realSearch = uiCtrl.searchVectorOrHybrid;
    uiCtrl.searchVectorOrHybrid = async (...a) => {
      calls.push(a.slice(0, 2));
      return sleep(30).then(() => realSearch.apply(uiCtrl, a));
    };
    await Promise.all([$('hchip-1').fire('click'), $('mode-bm25').fire('click')]);
    delete uiCtrl.searchVectorOrHybrid;
    const q = 'offline encrypted sync';
    assert.deepEqual([calls, $('hybrid-input').value], [[[q, 'vector'], [q, 'bm25']], q],
      'presets keep the mode; a racing mode click must use the preset query');
    await $('btn-run-bench').fire('click');
    assert.ok($('m-rrf').textContent !== '--' && $('btn-run-bench').textContent === 'Run Live Bench', 'bench ran');
    await $('btn-reset-playground').fire('click');
    assert.deepEqual([$('p3-state').textContent, $('seal-toggle').checked], ['Diverged (Reset)', false]);
    const big = (w) => Array.from({ length: 1300 }, (_, i) => ({
      pk: BigInt(i * 2 + 1000), title: `${w}${i}`.padEnd(256, 't'), body: 'b'.repeat(512), author: `Replica ${w}`,
    }));
    const lists = { A: big('A'), B: big('B') };
    uiCtrl.listReplicaNotes = async (w) => lists[w];
    await $('btn-sync-replicas').fire('click');
    delete uiCtrl.listReplicaNotes;
    assert.deepEqual([$('rep-a-count').textContent, $('rep-b-count').textContent], ['1300 notes', '1300 notes']);
    assert.deepEqual([$('rep-a-list').kids.length, $('rep-b-list').kids.length], [1300, 1300], '>2 MiB of notes');
    assert.equal($('error-banner').hidden, true, `UI error: ${$('error-banner').textContent}`);
  } finally {
    await uiCtrl?.dispose();
    Object.assign(globalThis, prev);
    WebAssembly.Instance = RealInstance;
  }
}

// 5. Core 5-panel E2E + concurrency, pagination, UTF-8, tamper, and race regressions
let sealLoaderCalls = 0, sealLoadDelayMs = 0;
const loadSealWasm = async () => {
  sealLoaderCalls++;
  if (sealLoadDelayMs > 0) await sleep(sealLoadDelayMs);
  return sealWasmBytes;
};
const baseOpts = { manifest, coreWasmBytes, fullWasmBytes, codecWasmBytes, preferOpfsWorker: false };
const makeCtrl = (extra = {}) => new PlaygroundController({ ...baseOpts, ...extra });
const ctrl = makeCtrl({ loadSealWasm });
const small = { initialDocs: 40, initialVecDocs: 16 };

try {
  // 5a. Boot + 1,000 docs + 256 HNSW vectors (seal stays 0 B)
  const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
  assert.deepEqual([boot.docCount, boot.vecCount], [1000, 256], 'initial corpus 1,000 docs + 256 HNSW vectors');
  assert.deepEqual([sealLoaderCalls, ctrl.sealLoadedBytes], [0, 0], 'profile_seal.wasm must NOT load during boot');

  // 5b. Panel 1: Instant BM25 prefix search on all 5 sample chips
  for (const chip of ['al', 'wasm', 'sync', 'encrypt', 'vector']) {
    const res = await ctrl.searchBm25(chip, 6n);
    assert.ok(res.hits.length >= 1 && res.latencyMs >= 0, `BM25 prefix search for "${chip}" must return hits`);
  }

  // 5c. Out-of-order keystroke & hybrid mode search race regression
  {
    const delaysP1 = new Map([['al', 60], ['alzzzq', 20], ['', 5]]);
    const coord = createSearchCoordinator({
      async searchBm25(q, k, isStale) {
        await sleep(delaysP1.get(q) ?? 0);
        return isStale && isStale() ? null : await ctrl.searchBm25(q, k, isStale);
      },
      async searchVectorOrHybrid(q, mode, k, isStale) {
        await sleep(mode === 'hybrid' ? 60 : 10);
        return isStale && isStale() ? null : await ctrl.searchVectorOrHybrid(q, mode, k, isStale);
      },
    });
    const [r1, r2, r3] = await Promise.all(['al', 'alzzzq', ''].map((q) => coord.runBm25(q, 6n)));
    assert.deepEqual([r1.stale, r2.stale, r3.stale, r3.result.query], [true, true, false, '']);
    const q = 'offline encrypted sync';
    const [h1, h2] = await Promise.all([coord.runHybrid(q, 'hybrid', 5n), coord.runHybrid(q, 'vector', 5n)]);
    assert.deepEqual([h1.stale, h2.stale, h2.mode, h2.result.hits.length], [true, false, 'vector', 5]);
  }

  // 5d. Panel 2: Live BM25, Vector ANN, and Hybrid RRF search
  for (const [mode, min] of [['bm25', 1], ['vector', 5], ['hybrid', 5]]) {
    const { hits } = await ctrl.searchVectorOrHybrid('offline encrypted sync', mode, 5n);
    assert.ok(hits.length >= min && hits.length <= 5, `${mode} must return ${min}..5 hits`);
  }

  // 5e. Panel 3: CJK UTF-8, Unicode whitespace, and >128 KiB byte-limit rejections without PK burn
  const pkBefore = [ctrl.nextNotePkA, ctrl.nextNotePkB];
  const rejectsInput = (w, t, b, needle) => assert.rejects(() => ctrl.addReplicaNote(w, t, b),
    (e) => isCode('invalid-input')(e) && e.message.includes(needle), `${w}: ${needle}`);
  await rejectsInput('A', '\u6f22'.repeat(100), 'valid body', 'UTF-8 bytes');
  await rejectsInput('A', '\u00A0\uFEFF\u3000', 'valid body', 'empty');
  await rejectsInput('A', 'a'.repeat(140000), 'valid body', '140000 B');
  await rejectsInput('B', 'valid title', '\u6f22'.repeat(180), 'UTF-8 bytes');
  assert.deepEqual([ctrl.nextNotePkA, ctrl.nextNotePkB], pkBefore, 'rejected writes must NOT burn PKs');

  // 5f. Panel 3: Concurrent syncReplicas() single-flight coalescing
  await ctrl.addReplicaNote('A', 'Mobile Offline Draft', 'Written on Replica A while offline');
  await ctrl.addReplicaNote('B', 'Desktop Review Note', 'Written on Replica B while offline');
  await ctrl.editReplicaNote('A', 1n, 'Updated checklist body on Replica A');
  const [syncRes1, syncRes2] = await Promise.all([ctrl.syncReplicas(), ctrl.syncReplicas()]);
  assert.deepEqual([syncRes1.converged, syncRes2.converged, syncRes1.notesA.length], [true, true, 5]);
  assert.deepEqual(syncRes1.notesA, syncRes1.notesB);

  // 5g. Panel 3: >64 notes cursor pagination + disjoint parity-lane PK non-collision + pause/resume
  const pksA = [], pksB = [];
  for (let i = 0; i < 70; i++) {
    pksA.push((await ctrl.addReplicaNote('A', `Bulk A #${i}`, `Payload A ${i}`)).pk);
    pksB.push((await ctrl.addReplicaNote('B', `Bulk B #${i}`, `Payload B ${i}`)).pk);
  }
  assert.ok(pksA.every((pk) => pk % 2n === 0n) && pksB.every((pk) => pk % 2n === 1n), 'A even / B odd PK lanes');
  assert.equal(new Set([...pksA, ...pksB]).size, 140, 'zero PK collisions across 140 notes');
  let bulkSync = await ctrl.syncReplicas({ maxRounds: 1, roundBudget: 1n });
  assert.deepEqual([bulkSync.paused, bulkSync.status], [true, 'paused']);
  const pausedPassId = bulkSync.passId;
  bulkSync = await ctrl.syncReplicas({ maxRounds: 128, roundBudget: 16n });
  assert.deepEqual([bulkSync.passId, bulkSync.converged, bulkSync.notesA.length], [pausedPassId, true, 145]);
  assert.deepEqual(bulkSync.notesA, bulkSync.notesB);

  // 5h. Panel 4: Rapid ON/OFF/ON seal toggle race + ephemeral random keys + strict auth-failed
  sealLoadDelayMs = 40;
  const [tOn1, tOff1, tOn2] = await Promise.all([
    ctrl.toggleSeal(true, 'Race payload 1'), ctrl.toggleSeal(false), ctrl.toggleSeal(true, 'Race payload final'),
  ]);
  sealLoadDelayMs = 0;
  assert.deepEqual([tOn1.enabled, tOff1.enabled, tOn2.enabled, ctrl.sealEnabled], [true, false, true, true]);
  assert.equal(sealLoaderCalls, 1, 'concurrent seal toggles must share ONE profile_seal.wasm loader promise');
  assert.equal(tOn2.readback, 'Race payload final');
  assert.equal(new TextDecoder().decode(tOn2.sealedEnv.subarray(0, 4)), 'ADME');
  const keyRef1 = ctrl._sealCfg.dekAtRest, keyCopy1 = keyRef1.slice();
  assert.ok(keyCopy1.some((b) => b !== 0));
  const tamperOk = await ctrl.testSealTamper();
  assert.deepEqual([tamperOk.rejected, tamperOk.code], [true, 'auth-failed']);
  ctrl.sealedDb.syncOpen = async () => { throw new AlienDBError('handle-poisoned', 'simulated transport failure'); };
  await rejectsCode(() => ctrl.testSealTamper(), 'handle-poisoned');
  delete ctrl.sealedDb.syncOpen;
  await ctrl.toggleSeal(false);
  assert.deepEqual([ctrl.sealEnabled, ctrl.sealedDb, ctrl._sealCfg], [false, null, null]);
  assert.ok(keyRef1.every((b) => b === 0), 'ephemeral key buffer must be zeroed on OFF');
  await ctrl.toggleSeal(true, '\uFEFFRe-enabled demo payload');
  assert.notDeepEqual(ctrl._sealCfg.dekAtRest, keyCopy1, 'each activation must generate fresh random 32-byte keys');
  const bomCheck = await ctrl.writeSealedRecord('\uFEFFLeading BOM preserved');
  assert.equal(bomCheck.readback, '\uFEFFLeading BOM preserved', 'leading U+FEFF must not be stripped by TextDecoder');
  const [rOn, rOff] = await Promise.all([ctrl.toggleSeal(true, 'transient'), ctrl.toggleSeal(false)]);
  assert.deepEqual([rOn.enabled, rOff.enabled, ctrl.sealEnabled, ctrl.sealedDb], [true, false, false, null]);

  // 5i. Scale catalog to 10,000 docs & verify instant search
  assert.equal((await ctrl.scaleCorpusTo(10000)).docCount, 10000);
  assert.equal((await ctrl.searchBm25('wasm', 6n)).hits.length, 6);

  // 5j. Panel 5: Matched-query full end-to-end Hybrid RRF micro-benchmark + H1 bounds guard
  await rejectsCode(() => ctrl.runMicroBenchmark(0), 'bad-argument');
  await rejectsCode(() => ctrl.runMicroBenchmark(5000), 'bad-argument');
  const bench = await ctrl.runMicroBenchmark(5, 'offline encrypted sync');
  assert.equal(bench.query, 'offline encrypted sync');
  assert.ok(bench.bm25Ms >= 0 && bench.vecMs >= 0 && bench.rrfMs >= 0);

  // 6. Worker error, messageerror, hang, and quota fallback regressions
  const reply = (w, data) => setTimeout(() => w._emit('message', { data }), 1);
  const makeMockWorkerEnv = (behavior) => ({
    isSecureContext: true, WebAssembly: globalThis.WebAssembly, FileSystemSyncAccessHandle: true,
    navigator: {
      storage: { getDirectory: async () => ({}), persist: async () => false }, locks: { request: async () => {} },
    },
    Worker: class {
      constructor() { this._ls = new Map(); }
      addEventListener(type, fn) { this._ls.set(type, [...(this._ls.get(type) || []), fn]); }
      _emit(type, ev) { for (const fn of this._ls.get(type) || []) fn(ev); }
      terminate() {}
      postMessage(msg) {
        if (behavior === 'error' || behavior === 'messageerror') {
          setTimeout(() => this._emit(behavior, { type: behavior, message: 'worker load failed' }), 5);
        } else if (behavior === 'fail-after-catalog') {
          if (msg.cmd === 'checkCapabilities') reply(this, { id: msg.id, ok: true, result: { ok: true } });
          else if (msg.cmd === 'setPersisted') reply(this, { id: msg.id, ok: true, result: { persisted: false } });
          else reply(this, { id: msg.id, ok: false, error: { code: 'quota-exceeded', message: 'simulated quota' } });
        }
      }
    },
  });
  for (const [mode, reason] of [['error', 'handle-poisoned'], ['messageerror', 'handle-poisoned'], ['hang', 'timeout'],
    ['fail-after-catalog', 'quota-exceeded']]) {
    const workerEnv = makeMockWorkerEnv(mode);
    const fb = makeCtrl({ preferOpfsWorker: true, opfsTimeoutMs: 120, workerEnv, workerUrl: 'mock://worker.mjs' });
    try {
      const b = await fb.boot(small);
      const got = [b.isOpfs, b.storageMode, b.fallbackReason, b.docCount];
      assert.deepEqual(got, [false, 'In-Memory Fallback', reason, 40], `fallback for worker mode ${mode}`);
      assert.ok((await fb.searchBm25('wasm', 4n)).hits.length >= 1);
    } finally { await fb.dispose(); }
  }

  // 7. Non-destructive OPFS reopen + PK counter recovery + Reset Data
  {
    const inMemoryProvider = createInMemoryOpfsProvider(), c1 = makeCtrl({ inMemoryProvider });
    await c1.boot(small);
    assert.equal((await c1.addReplicaNote('A', 'Persisted Across Reload', 'Survives page refresh')).pk, 100n);
    await c1.dispose();
    const c2 = makeCtrl({ inMemoryProvider });
    try {
      assert.equal((await c2.boot(small)).docCount, 40);
      assert.ok((await c2.listReplicaNotes('A')).some((n) => n.pk === 100n && n.title === 'Persisted Across Reload'));
      assert.ok(c2.nextNotePkA > 100n && c2.nextNotePkA % 2n === 0n, 'A lane recovered past 100 (even)');
      assert.ok(c2.nextNotePkB > 100n && c2.nextNotePkB % 2n === 1n, 'B lane recovered past 100 (odd)');
      assert.notEqual((await c2.addReplicaNote('A', 'After Reload Note', 'No PK collision')).pk, 100n);
      assert.equal((await c2.resetPlayground(small)).docCount, 40);
      assert.equal((await c2.listReplicaNotes('A')).length, 2);
    } finally { await c2.dispose(); }
  }

  // 8. Concurrent scaleCorpusTo coalescing, scale-vs-reset race, and uncached integrity failure
  {
    const c3 = makeCtrl();
    try {
      await c3.boot(small);
      const [sc1, sc2] = await Promise.all([c3.scaleCorpusTo(600), c3.scaleCorpusTo(600)]);
      assert.deepEqual([sc1.docCount, sc2.docCount], [600, 600]);
      const [scRace, rstRace] = await Promise.all([c3.scaleCorpusTo(1600), c3.resetPlayground(small)]);
      assert.deepEqual([rstRace.docCount, c3.docCount, scRace.cancelled], [40, 40, true]);
      assert.ok((await c3.searchBm25('wasm', 4n)).hits.length >= 1);
    } finally { await c3.dispose(); }
    const badManifest = structuredClone(manifest);
    badManifest.modules.profile_full.sha256 = badManifest.modules.playground_core.sha256 = zeroSha;
    const prevFetch = globalThis.fetch;
    globalThis.fetch = async (url) => {
      const src = String(url).includes('playground_core') ? coreWasmBytes : fullWasmBytes;
      return { ok: true, status: 200, arrayBuffer: async () => src.slice().buffer };
    };
    try {
      const cBad = new PlaygroundController({
        manifest: badManifest, coreWasmUrl: 'mock://core', fullWasmUrl: 'mock://full', preferOpfsWorker: false,
      });
      await rejectsCode(() => cBad._ensureCoreWasm(), 'integrity-error');
      await rejectsCode(() => cBad._ensureFullWasmBytes(), 'integrity-error');
      assert.equal(cBad._fullWasmBytes, null, 'failed SHA-256 verification must never cache tampered Wasm bytes');
      const badCodec = { ...manifest, codec: { ...manifest.codec, sha256: zeroSha } };
      for (const extra of [{ codecWasmBytes: null }, {}]) {
        await rejectsCode(() => makeCtrl({ manifest: badCodec, ...extra })._ensureCodecWasm(), 'integrity-error');
      }
    } finally { globalThis.fetch = prevFetch; }
  }

  const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
  console.log(
    `[PASS] AlienDB Mobile Playground E2E (${rtName}): ` +
      `full=${fullWasmBytes.byteLength}B, core=${coreWasmBytes.byteLength}B, ` +
      `seal=${sealWasmBytes.byteLength}B (lazy), ` +
      `1k->10k docs, >140 paginated notes, Wasm view model + fake-DOM UI, races/UTF-8/fallback/reopen/auth-failed, ` +
      `BM25=${bench.bm25Ms.toFixed(2)}ms, HNSW=${bench.vecMs.toFixed(2)}ms, RRF=${bench.rrfMs.toFixed(2)}ms`,
  );
} finally {
  await ctrl.dispose();
}
