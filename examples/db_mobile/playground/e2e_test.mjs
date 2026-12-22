#!/usr/bin/env node
/**
 * Node.js live E2E & adversarial regression suite for the JS-only paths of the AlienDB Mobile Web Playground.
 * The static bundle is verified by publish_pages.aln, the pure core (formatters, view patches, corpus, BFPRT, step
 * machines, action scripts) by tests/db_mobile/playground_core_suite.aln, and the integrity / bridge / C-ABI / OPFS /
 * live-panel / reopen / coalescing scenarios by the Pure-Alien step program in playground_pages_test.aln. This suite
 * keeps what needs JS-level instrumentation: faulty-core step shapes and aliasing spans, and the fake-DOM UI run
 * (including failing actions) over core exports that prove no seal plaintext reaches any call entry and that
 * search boundary traffic stays O(query + k).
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
const coreMeta = manifest.modules.playground_core;

const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const { AlienDBError } = await import(pathToFileURL(path.join(bundleDir, 'index.mjs')).href);
const {
  buildTree, ensurePlaygroundCoreLoaded, hasPlaygroundCore,
  initPlaygroundCore, playgroundView, runPlan,
} = appMod;
const isCode = (code) => (e) => e instanceof AlienDBError && e.code === code;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 1. Faulty cores: mixed / unknown-op / malformed step shapes fail closed, and overlapping temp / scratch spans stay
// untouched while the faulty core is dropped
{
  const RealInstance = WebAssembly.Instance, seen = { renders: 0, frees: 0, bad: -1, alias: () => {} };
  WebAssembly.Instance = class extends RealInstance {
    get exports() {
      const e = (seen.e = super.exports);
      return { ...e, alien_wasm_alloc: (n) => seen.alias(n) ?? e.alien_wasm_alloc(n),
        alien_wasm_free: (p, n) => (p === seen.bad ? seen.frees++ : e.alien_wasm_free(p, n)),
        pg_view_json: (...a) => (seen.renders++, e.pg_view_json(...a)),
        pg_step_json: (...a) => (seen.step ? seen.step(...a) : e.pg_step_json(...a)) };
    }
  };
  const overlap = (err) => isCode('protocol-error')(err) && /overlap/.test(err.message);
  const span = () => new Uint8Array(seen.e.memory.buffer, seen.bad, 16);
  const alloc = (n) => Number(seen.e.alien_wasm_alloc(n)) >>> 0;
  try {
    initPlaygroundCore(coreWasmBytes);
    for (const out of ['{"s":{},"op":{"o":"now"},"done":{}}', '{"s":{},"op":{"o":"nope"}}', '{"done":1}', '[]']) {
      const put = (o, cap) => new TextEncoder().encodeInto(out, new Uint8Array(seen.e.memory.buffer, o, cap));
      seen.step = (_i, _n, o, cap) => put(o, cap).written;
      await assert.rejects(runPlan('scan', {}, { now: () => 0 }, {}), isCode('protocol-error'), out);
    }
    seen.step = null;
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
  await assert.rejects(runPlan('tamper', {}, { topen: async () => { throw null; } }, {}), (e) => e === null);
}

// 2. Fake-DOM UI smoke: index.html mount slots only, fail-closed buildTree refusals, auto-boot on import, core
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
  // Core exports scan linear memory for the `probe` canary at every call entry (before any wipe), proving plaintext
  // never crosses into the core, and count pg_step_json input bytes for the boundary-traffic bound.
  const cores = [], io = { probe: null, hits: 0, stepBytes: 0 };
  WebAssembly.Instance = class extends RealInstance {
    get exports() {
      const e = super.exports, scan = () => io.probe && Buffer.from(e.memory.buffer).includes(io.probe) && io.hits++;
      if (typeof e.pg_view_json !== 'function') return e;
      cores.push(e);
      return Object.fromEntries(Object.entries(e).map(([k, f]) => [k, typeof f !== 'function' ? f
        : (...a) => (scan(), k === 'pg_step_json' && (io.stepBytes += a[1]), f(...a))]));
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
    [$('seal-secret-input').value, io.probe] = [canary, Buffer.from(canary)];
    await $('seal-form').fire('submit');
    await $('btn-tamper-test').fire('click');
    assert.equal($('p4-readback').textContent, `${canary} (rev 2)`);
    assert.equal(Buffer.from(cores[1].memory.buffer).indexOf(canary), -1, 'decrypted readback must never enter core');
    assert.equal(io.hits, 0, 'no core call may ever see the seal secret or readback at entry');
    const bigQ = 'wasm '.repeat(1600).trim(), bytes0 = io.stepBytes, wide = await uiCtrl.searchBm25(bigQ, 32n);
    assert.ok(wide.hits.length >= 16 && io.stepBytes - bytes0 < bigQ.length + 16384, 'O(query + k) boundary bytes');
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
    // Failing actions: the original error reaches #error-banner and only this action's busy buttons are restored.
    const failing = (msg) => async () => { throw new AlienDBError('quota-exceeded', msg); };
    const btn = (id) => [$(id).disabled, $(id).textContent];
    uiCtrl.syncReplicas = failing('injected sync failure');
    await $('btn-sync-replicas').fire('click');
    delete uiCtrl.syncReplicas;
    assert.deepEqual([$('error-banner').textContent, ...btn('btn-sync-replicas')],
      ['injected sync failure', false, 'Sync Replicas (ADMC v1)'], 'controller rejection restores the sync button');
    let listed = 0;
    const realList = uiCtrl.listReplicaNotes;
    uiCtrl.listReplicaNotes = async (w) => {
      if (++listed > 2) throw new Error('injected refresh failure');
      return realList.call(uiCtrl, w);
    };
    await $('btn-sync-replicas').fire('click');
    delete uiCtrl.listReplicaNotes;
    assert.deepEqual([$('error-banner').textContent, ...btn('btn-sync-replicas')],
      ['injected refresh failure', false, 'Sync Replicas (ADMC v1)'], 'refresh rejection restores the sync button');
    $('btn-sync-replicas').disabled = true;
    uiCtrl.addReplicaNote = failing('injected add failure');
    $('rep-a-title').value = 'Doomed note';
    await $('form-rep-a').fire('submit');
    delete uiCtrl.addReplicaNote;
    assert.deepEqual([$('error-banner').textContent, $('btn-rep-a-submit').disabled, $('btn-sync-replicas').disabled],
      ['injected add failure', false, true], 'a failed add never restores a button it did not mark busy');
    $('btn-sync-replicas').disabled = false;
    // Tamper diagnostic text (strict rejection and transport failure) never reaches any core call, pg_view_json
    // included.
    const diag = 'TAMPER_DIAG_CANARY_3MV8', realTamper = uiCtrl.testSealTamper;
    const rejectedDiag = async () => ({ rejected: true, code: 'auth-failed', message: diag });
    [io.probe, uiCtrl.testSealTamper] = [Buffer.from(diag), rejectedDiag];
    await $('btn-tamper-test').fire('click');
    uiCtrl.testSealTamper = failing(diag);
    await $('btn-tamper-test').fire('click');
    [uiCtrl.testSealTamper, io.probe] = [realTamper, null];
    assert.deepEqual([io.hits, $('p4-tamper-status').textContent], [0, 'FAIL: quota-exceeded'], 'no core diagnostics');
  } finally {
    await uiCtrl?.dispose();
    Object.assign(globalThis, prev);
    WebAssembly.Instance = RealInstance;
  }
}

const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
console.log(
  `[PASS] AlienDB Mobile Playground E2E (${rtName}): ` +
    `full=${fullWasmBytes.byteLength}B, core=${coreWasmBytes.byteLength}B, ` +
    `seal=${sealWasmBytes.byteLength}B (lazy), faulty-core step / span refusals, core-scripted fake-DOM UI, ` +
    'failing-action cleanup, zero seal plaintext at core entry, O(query + k) search traffic',
);
