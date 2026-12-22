#!/usr/bin/env node
/**
 * Automated Node.js live E2E & adversarial regression suite for the AlienDB Mobile Interactive Web Playground.
 * Static bundle, exact 12-file inventory, CSP, HTML/CSS, and offline-URL hygiene are enforced by publish_pages.aln;
 * this suite verifies all 3 zero-import Wasm32 modules (profile_full, profile_seal, playground_core) in V8,
 * SHA-256 integrity, playground_core.wasm pure exports and view model, a fake-DOM UI smoke run, and all 5 live
 * interactive panels + concurrency regressions.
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
assert.equal(manifest.schema, 'alien.db_mobile.playground.v1', 'unexpected manifest schema');
assert.equal(Object.keys(manifest.modules).length, 3, 'manifest.modules must have exact 3 entries');
assert.equal(Object.keys(manifest.assets).length, 8, 'manifest.assets must have exact 8 entries');
const fullWasmBytes = readBundle('profile_full.wasm');
const sealWasmBytes = readBundle('profile_seal.wasm');
const coreWasmBytes = readBundle('playground_core.wasm');
const coreMeta = manifest.modules.playground_core, zeroSha = '0'.repeat(64);

const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const { AlienDBError } = await import(pathToFileURL(path.join(bundleDir, 'index.mjs')).href);
const {
  CATALOG_SCHEMA, NOTES_SYNC_SCHEMA, SEALED_SCHEMA, VEC_DIM, PlaygroundController, createInMemoryOpfsProvider,
  createSearchCoordinator, embedText32, ensurePlaygroundCoreLoaded, formatBytes, formatHexPreview, formatLatency,
  generateCatalogDocs, hasPlaygroundCore, initPlaygroundCore, makeSampleAdmcFrame,
  playgroundView, renderScorecardBars, utf8ByteLength, validateManifest, verifyWasmIntegrity,
} = appMod;
const isCode = (code) => (e) => e instanceof AlienDBError && e.code === code;
const rejectsCode = (fn, code, msg) => assert.rejects(fn, isCode(code), msg);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 1. Integrity: exact SHA-256/length + 0 host imports for all 3 modules; truncated or mismatched bytes fail closed
const MODULES = [['profile_full', fullWasmBytes], ['profile_seal', sealWasmBytes], ['playground_core', coreWasmBytes]];
for (const [key, bytes] of MODULES) {
  const meta = manifest.modules[key], label = `${key}.wasm`;
  assert.equal(meta?.file, label, `manifest missing/mismatched module ${key}`);
  assert.equal((await verifyWasmIntegrity(bytes, meta, label)).sha256, meta.sha256, `${key} sha256 mismatch`);
  assert.equal(WebAssembly.Module.imports(new WebAssembly.Module(bytes)).length, 0, `${key} must have 0 host imports`);
  await rejectsCode(() => verifyWasmIntegrity(bytes.subarray(0, 100), meta, label), 'integrity-error', `${key} cut`);
  await rejectsCode(() => verifyWasmIntegrity(bytes, { ...meta, sha256: zeroSha }, label), 'integrity-error', key);
}
await rejectsCode(() => verifyWasmIntegrity(coreWasmBytes, null, 'core'), 'integrity-error', 'missing meta fails');

// H: zero pre-verify instantiation on fresh load + TOCTOU-immune owned snapshot + already-loaded mismatch
initPlaygroundCore(null);
assert.equal(hasPlaygroundCore(), false, 'core must start unloaded');
const badCoreMeta = { ...coreMeta, sha256: zeroSha };
const loadBadCore = (extra = {}) => ensurePlaygroundCoreLoaded({ expectedMeta: badCoreMeta, ...extra });
await rejectsCode(() => loadBadCore(), 'integrity-error', 'sibling mismatch must reject before instantiation');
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
const missingCoreManifest = structuredClone(manifest);
delete missingCoreManifest.modules.playground_core;
assert.equal(validateManifest(missingCoreManifest), null, 'manifest missing playground_core must fail validation');

// 2. Pure Wasm32 exports: schemas, UTF-8, catalog, embeddings (incl. exact >128 KiB streaming parity), ADMC, formatters
assert.equal(VEC_DIM, 32);
const schemaNames = [CATALOG_SCHEMA, NOTES_SYNC_SCHEMA, SEALED_SCHEMA].map((t) => t[0].name);
assert.deepEqual(schemaNames, ['catalog', 'notes', 'secrets']);
assert.equal(utf8ByteLength('\u6f22'.repeat(100)), 300);
assert.equal(utf8ByteLength('a'.repeat(140000)), 140000, 'utf8ByteLength must handle >128 KiB strings');
const sampleDocs = generateCatalogDocs(30);
assert.equal(sampleDocs.length, 30);
assert.equal(sampleDocs[0].title, 'AlienDB Mobile OPFS Storage Engine');
assert.equal(sampleDocs[24].pk, 25n);
const l2 = (v) => v.reduce((a, x) => a + x * x, 0);
for (const text of ['offline encrypted sync', 'offline encrypted sync '.repeat(7000)]) {
  const emb = embedText32(text);
  assert.equal(emb.length, 32);
  assert.ok(Math.abs(l2(emb) - 1.0) < 1e-4, `embedText32 must be unit L2-normalized (${text.length} chars)`);
}
{
  const ref = new Float64Array(32);
  const fnv3 = (...cs) => cs.reduce((h, c) => Math.imul(h ^ c, 16777619) >>> 0, 2166136261 >>> 0);
  for (const [c0, c1, c2, cnt] of [[32, 97, 97, 1], [97, 97, 97, 139998], [97, 97, 32, 1]]) {
    const h = fnv3(c0, c1, c2);
    ref[16 + (h & 15)] += ((h & 16) === 0 ? -0.45 : 0.45) * cnt;
  }
  const inv = 1.0 / Math.sqrt(l2(ref)), expected = Array.from(ref, (x) => Math.round(x * inv * 1e6) / 1e6);
  assert.deepEqual(embedText32('a'.repeat(140000)), expected, '140 KiB unbroken token must match streaming state');
  assert.deepEqual(embedText32(' '.repeat(131070) + 'encrypt'), embedText32('encrypt'), 'chunk-boundary parity');
}
const highGroupId = (1n << 63n) + 7n, sampleFrame = makeSampleAdmcFrame(highGroupId, 1);
assert.equal(sampleFrame.byteLength, 68);
assert.equal(new TextDecoder().decode(sampleFrame.subarray(0, 4)), 'ADMC');
const frameView = new DataView(sampleFrame.buffer, sampleFrame.byteOffset, 68);
assert.equal(frameView.getBigUint64(8, true), highGroupId, 'full u64 groupId preserved');
for (const [v, want] of [[1536, '1.5 KiB'], [1e15, '953674316.41 MiB']]) assert.equal(formatBytes(v), want);
for (const [v, want] of [[0.456, '456 us'], [2.675, '2.67 ms'], [1e12, '1000000000000.0 ms'], [NaN, '--']]) {
  assert.equal(formatLatency(v), want);
}
assert.ok(formatHexPreview(sampleFrame, 16).includes('41 44 4d 43'));
assert.ok(formatHexPreview(new Uint8Array(100000), 32).includes('(+99968 more authenticated bytes)'), '>64 KiB slice');

// Direct Wasm C-ABI: ABI v2, BFPRT O(N) median, PK lane overflow, UTF-8, zero heap copy, raw view JSON edge cases
{
  const e = new WebAssembly.Instance(new WebAssembly.Module(coreWasmBytes), {}).exports;
  assert.deepEqual([e.alien_lib_init(), e.pg_version()], [0, 2], 'init ok + ABI v2 (pg_view_json era)');
  const p = Number(e.alien_wasm_alloc(33792)) >>> 0, outP = Number(e.alien_wasm_alloc(1024)) >>> 0;
  const rawView = (kind, json) => {
    const b = new TextEncoder().encode(json);
    new Uint8Array(e.memory.buffer, p, b.length).set(b);
    const n = e.pg_view_json(kind, p, b.length, outP, 1024);
    return new TextDecoder().decode(new Uint8Array(e.memory.buffer, outP, n));
  };
  assert.equal(JSON.parse(rawView(9, '{"done":-1152921504606846976,"total":-1234}')).t['t-doc-count'],
    '-1,152,921,504,606,846,976 / -1,234', 'group3 must handle the minimum i61 fixnum without overflow');
  assert.equal(rawView(1, '{"on":false,"tamper":"X"}').split('"p4-tamper-status"').length, 2, 'no duplicate keys');
  const median = (xs) => {
    new Float64Array(e.memory.buffer, p, xs.length).set(xs);
    return e.pg_median_f64(p, xs.length);
  };
  try {
    assert.ok(Number.isNaN(e.pg_median_f64(p, 0)) && Number.isNaN(e.pg_median_f64(p, 4097)), 'count bounds -> NaN');
    assert.equal(median([9.0, 1.0, 5.0, 3.0]), 5.0, 'even count upper-median');
    assert.equal(median([7.0, 7.0, 7.0, 7.0, 7.0]), 7.0, 'all-equal BFPRT');
    assert.ok(Number.isNaN(median([1.0, NaN, 2.0])), 'any NaN element must yield NaN');
    const killer = new Float64Array(4096);
    for (let i = 0; i < 2048; i++) [killer[i], killer[2048 + i]] = [i * 2, i * 2 + 1];
    for (let i = 1; i < 2048; i += 2) [killer[i], killer[2048 + i]] = [killer[2048 + i], killer[i]];
    assert.equal(median(killer), 2048.0, 'BFPRT must solve 4,096-elem anti-median-of-3 killer sequence exactly');
    assert.equal(e.pg_recover_pk_lane_a((1n << 60n) - 3n), (1n << 60n) - 2n, 'max safe odd PK recovers to 2^60-2');
    assert.equal(e.pg_recover_pk_lane_a((1n << 60n) - 2n), -1n, 'overflowing i61 PK lane must fail closed (-1)');
    assert.equal(e.pg_recover_pk_lane_a(1n << 62n), -1n, 'non-fixnum PK must fail closed (-1)');
    for (const badUtf8 of [[0xff], [0xc0, 0x80], [0xed, 0xa0, 0x80]]) {
      new Uint8Array(e.memory.buffer, p, badUtf8.length).set(badUtf8);
      assert.equal(e.pg_utf8_byte_len(p, badUtf8.length), -1, 'invalid UTF-8 bytes must return -1');
    }
    const canary = new TextEncoder().encode('CANARY_SECRET_ZERO_HEAP_COPY_9F3A7C1D_XY');
    new Uint8Array(e.memory.buffer, p, canary.byteLength).set(canary);
    assert.equal(e.pg_validate_text_input(3, p, canary.byteLength, canary.byteLength, outP, 512), canary.byteLength);
    new Uint8Array(e.memory.buffer, p, canary.byteLength).fill(0);
    new Uint8Array(e.memory.buffer, outP, canary.byteLength).fill(0);
    assert.equal(Buffer.from(e.memory.buffer).indexOf(Buffer.from(canary)), -1, 'zero sealed plaintext left in memory');
  } finally {
    e.alien_wasm_free(outP, 1024);
    e.alien_wasm_free(p, 33792);
  }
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

// 3. Wasm view model: layout contract, result nodes (toFixed(3) parity), busy labels, boot/seal/tamper patches
{
  const layout = playgroundView('layout', {}), ids = new Set(), texts = [];
  const walk = (n) => {
    if (n.at?.id) ids.add(n.at.id);
    if (typeof n.t === 'string') texts.push(n.t);
    if (['btn-seal-write', 'btn-tamper-test'].includes(n.at?.id)) assert.equal(n.at.disabled, '', 'start disabled');
    (n.k || []).forEach(walk);
  };
  [...layout.n['pg-top'], ...layout.n['pg-main']].forEach(walk);
  for (const id of ['boot-status', 'search-input', 'p1-results', 'p2-results', 'rep-a-list', 'form-rep-b', 'seal-form',
    'p4-hex-preview', 'footprint-bars', 'm-seal', 'offline-toggle', 'btn-run-bench']) {
    assert.ok(ids.has(id), `layout must render #${id}`);
  }
  assert.ok(texts.includes('Top-k: '), 'Panel 1 must label result count as Top-k');
  const hit = { pk: 7n, score: 1.0005, title: 'T', category: 'C', summary: 'S', popularity: 9n };
  const p1 = playgroundView('p1', { query: 'al', totalReturned: 1, latencyMs: 0.5, hits: [hit] });
  assert.deepEqual([p1.t['p1-query-echo'], p1.t['p1-latency']], ['"al"', '500 us']);
  assert.equal(p1.n['p1-results'][0].k[0].k[1].t, `BM25 ${(1.0005).toFixed(3)}`, 'score must match JS toFixed(3)');
  assert.equal(p1.n['p1-results'][0].k[1].t, '[C] #7 -- S');
  for (const x of [0.0005, 2.0625, 1.2345, 123.4565, -0.0001, 0.1 + 0.2]) {
    const r = playgroundView('p2', { mode: 'vector', latencyMs: 1, hits: [{ ...hit, score: x }] });
    assert.equal(r.n['p2-results'][0].k[0].k[1].t, `HNSW ${x.toFixed(3)}`, `toFixed(3) parity for ${x}`);
  }
  const empty = playgroundView('p1', { query: '', totalReturned: 0, latencyMs: 0, hits: [] });
  assert.deepEqual([empty.t['p1-query-echo'], empty.n['p1-results'][0].c], ['(empty)', 'result-empty']);
  const busyOn = playgroundView('busy', { id: 'btn-sync-replicas', on: true });
  assert.deepEqual(busyOn.t, { 'btn-sync-replicas': 'Syncing...' });
  const off = playgroundView('busy', { id: 'btn-sync-replicas', on: false, paused: true });
  assert.deepEqual([off.t['btn-sync-replicas'], off.d['btn-sync-replicas']], ['Resume Sync (ADMC v1)', false]);
  assert.deepEqual(playgroundView('busy', { id: 'btn-scale-10k', on: false, keep: true }), {}, 'keep skips restore');
  const boot = playgroundView('boot', {
    storageMode: 'In-Memory Fallback', isOpfs: false, fallbackReason: 'timeout', docCount: 12345, vecCount: 9,
  });
  assert.deepEqual([boot.t['storage-badge'], boot.t['t-doc-count']], ['In-Memory Fallback (timeout)', '12,345']);
  assert.deepEqual([boot.d['btn-scale-10k'], boot.d['search-input']], [true, false], 'full corpus: scale stays off');
  assert.equal(boot.c['storage-badge'], 'pill pill-warn');
  const seal = playgroundView('seal', { on: false, loaded: 2048, gz: 0, m: manifest });
  assert.deepEqual([seal.t['p4-module-badge'], seal.h['seal-controls']], ['Paused (2.0 KiB cached)', true]);
  assert.equal(seal.n['footprint-bars'].length, 6, 'seal patch must re-render all 6 footprint bars');
  const tamper = (r) => playgroundView('tamper', r).t['p4-tamper-status'];
  assert.equal(tamper({ rejected: true, code: 'auth-failed' }), 'PASS: Rejected (auth-failed)');
  assert.equal(tamper({ rejected: false, code: 'unexpected-accept', message: '' }), 'FAIL: unexpected-accept');
  assert.throws(() => playgroundView('nope', {}), isCode('bad-argument'));
  const fakeDoc = {
    createElement: (tag) => ({
      tag, className: '', textContent: '', children: [], append(...k) { this.children.push(...k); },
    }),
  };
  const prevDoc = globalThis.document;
  globalThis.document = fakeDoc;
  try {
    const container = fakeDoc.createElement('div');
    renderScorecardBars(container, null, false);
    const rendered = JSON.stringify(container);
    assert.ok(rendered.includes('unavailable'), 'missing manifest must render unavailable');
    for (const n of ['500942', '336384', '235220', '322851', '434980', '90000']) {
      assert.ok(!rendered.includes(n), `missing manifest must never render fabricated constant ${n}`);
    }
  } finally { globalThis.document = prevDoc; }
}

// 4. Fake-DOM UI smoke: index.html mount slots only, auto-boot on import, chips, sync, note edit, seal + tamper,
// decrypted readback never entering playground_core.wasm, and 1,300-note replica lists in bounded view chunks
{
  class El {
    constructor(tag) {
      Object.assign(this, { tag, kids: [], attrs: {}, dataset: {}, on: {}, className: '', text: '', value: '' });
      Object.assign(this, { hidden: false, disabled: false, checked: false });
      const cls = (c, f) => [...this.className.split(' ').filter((x) => x && x !== c), ...(f ? [c] : [])].join(' ');
      this.classList = { toggle: (c, f) => { this.className = cls(c, f); } };
    }
    get textContent() { return this.text + this.kids.map((k) => k.textContent).join(''); }
    set textContent(v) { [this.text, this.kids] = [String(v), []]; }
    setAttribute(k, v) {
      this.attrs[k] = v;
      if (k.startsWith('data-')) this.dataset[k.slice(5)] = v;
      if (['disabled', 'checked', 'hidden'].includes(k)) this[k] = true;
      if (k === 'value') this.value = v;
    }
    append(...k) { this.kids.push(...k); }
    addEventListener(t, fn) { (this.on[t] ??= []).push(fn); }
    async fire(t) { for (const fn of this.on[t] || []) await fn({ target: this, preventDefault() {} }); }
    *all() { yield this; for (const k of this.kids) if (k instanceof El) yield* k.all(); }
  }
  const shell = new El('div');
  const slot = (id) => Object.assign(new El('div'), { attrs: { id } });
  const slots = () => ['pg-top', 'error-banner', 'pg-main'].map(slot);
  shell.kids = slots();
  const $ = (id) => [...shell.all()].find((n) => n.attrs.id === id);
  const sel = (s) => [...shell.all()].filter((n) => s.split(',').some((q) => {
    const [, cls, data] = q.trim().match(/^\.([\w-]+)\[data-(\w+)\]$/);
    return n.className.split(' ').includes(cls) && data in n.dataset;
  }));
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
    createTextNode: (t) => ({ textContent: t }), getElementById: $, querySelectorAll: sel,
  };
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
    assert.ok(uiCtrl && $('search-input') && cores.length === 2, 'importing beside the shell slots must auto-boot');
    assert.match($('boot-status').textContent, /^Ready \(/, `UI boot failed: ${$('error-banner').textContent}`);
    assert.deepEqual([$('t-doc-count').textContent, $('rep-a-count').textContent], ['1,000', '2 notes']);
    assert.equal($('storage-badge').textContent, 'In-Memory Fallback (opfs-unavailable)');
    assert.ok($('p1-results').kids.length >= 1 && $('footprint-bars').kids.length === 6, 'results + bars rendered');
    assert.equal($('btn-run-bench').disabled, false, 'boot must enable controls');
    await sel('.chip[data-query]').find((c) => c.dataset.query === 'wasm').fire('click');
    assert.equal($('p1-query-echo').textContent, '"wasm"');
    await $('btn-sync-replicas').fire('click');
    assert.equal($('p3-state').textContent, 'Converged');
    assert.equal($('btn-sync-replicas').textContent, 'Sync Replicas (ADMC v1)');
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
    await sel('.mode-btn[data-mode]').find((b) => b.dataset.mode === 'vector').fire('click');
    assert.equal($('p2-mode-label').textContent, 'Vector ANN (HNSW)');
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
const baseOpts = { manifest, coreWasmBytes, fullWasmBytes, preferOpfsWorker: false };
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
  const q2 = 'offline encrypted sync';
  assert.ok((await ctrl.searchVectorOrHybrid(q2, 'bm25', 5n)).hits.length >= 1, 'BM25 mode must return hits');
  assert.equal((await ctrl.searchVectorOrHybrid(q2, 'vector', 5n)).hits.length, 5, 'Vector ANN must return top-5');
  assert.equal((await ctrl.searchVectorOrHybrid(q2, 'hybrid', 5n)).hits.length, 5, 'Hybrid RRF must return top-5');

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
  const origSyncOpen = ctrl.sealedDb.syncOpen.bind(ctrl.sealedDb);
  ctrl.sealedDb.syncOpen = async () => { throw new AlienDBError('handle-poisoned', 'simulated transport failure'); };
  await rejectsCode(() => ctrl.testSealTamper(), 'handle-poisoned');
  ctrl.sealedDb.syncOpen = origSyncOpen;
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
    } finally { globalThis.fetch = prevFetch; }
  }

  const chromes = ['/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome'];
  const hasChrome = chromes.some((p) => fs.existsSync(p));
  if (!hasChrome) console.log('[SKIP] Headless Chromium browser E2E: chromium/google-chrome not found');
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
