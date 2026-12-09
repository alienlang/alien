/**
 * Comprehensive live Node.js Wasm32 + OPFS fault-injection conformance & trap-drain test suite
 * for AlienDB Mobile Web ESM SDK (Storage Design §11, Design §§2, 5.4, 5.5, 5.6, 13.1).
 *
 * Usage: node tests/db_mobile/web_sdk_test.mjs <wasm-dir>
 */

import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { MessageChannel } from 'node:worker_threads';

import {
  ADML_HEADER_BYTES,
  ADMN_SLOT_BYTES,
  ADMP_MAX_DEPTH,
  ADMP_MIN_BYTES,
  ADMP_VALUE_CHARGE,
  ADMP_WASM_TOTAL_CAP,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_CLASS_POWER,
  DUR_CLASS_TERM,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  DUR_MODE_NORMAL,
  I61_MAX,
  I61_MIN,
  OP,
  STORE_HANDLE_CACHE_CAP,
  STORE_QUAR_CAP,
  U60_MAX,
  admdDecode,
  admdEncode,
  admfDecode,
  admfEncode,
  admkDecode,
  admkEncode,
  admqDecode,
  admqEncode,
  admqWasmBudget,
  admrDecode,
  admrEncode,
  admtDecode,
  admtEncode,
  assertI61,
  assertU60,
  crc32c,
  encodeDbName,
  isAdmnStructurallyValid,
  isEngineFileName,
  isPostCreateEngineFile,
  isValidDbName,
  isValidEncodedName,
  parseAdmnSlotHeader,
} from '../../ext/db_mobile/web/admp_codec.mjs';
import { WasmBridge } from '../../ext/db_mobile/web/wasm_bridge.mjs';
import {
  ED_STATE,
  OPFS_ROOT_DIR,
  OpfsAdapter,
  QuarantineRegistry,
  classifyEditionValues,
  resolveDestroyGate,
} from '../../ext/db_mobile/web/opfs_adapter.mjs';
import {
  AlienDBWorkerHost,
  BOOTSTRAP_ALLOWANCE,
  DESTROY_ALLOWANCE,
} from '../../ext/db_mobile/web/worker.mjs';
import { AlienDBMobile, checkPlatformSupport } from '../../ext/db_mobile/web/index.mjs';

const wasmDir = process.argv[2];
if (!wasmDir) {
  console.error('Usage: node tests/db_mobile/web_sdk_test.mjs <wasm-dir>');
  process.exit(2);
}

const coreWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_core.wasm')));
const searchWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_search.wasm')));
const fullWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_full.wasm')));

const coreWasmMod = new WebAssembly.Module(coreWasmBytes);
const searchWasmMod = new WebAssembly.Module(searchWasmBytes);
const fullWasmMod = new WebAssembly.Module(fullWasmBytes);

// ---------------------------------------------------------------------------
// Deterministic Fault-Injecting OPFS & Web Locks Harness
// ---------------------------------------------------------------------------

function domErr(name, msg) {
  const e = new Error(msg);
  e.name = name;
  return e;
}

class MockWebLocks {
  constructor() {
    this._held = new Set();
  }

  isHeld(name) {
    return this._held.has(name);
  }

  request(name, options, callback) {
    const opts = typeof options === 'function' ? {} : options || {};
    const cb = typeof options === 'function' ? options : callback;
    if (this._held.has(name)) {
      if (opts.ifAvailable) {
        return Promise.resolve().then(() => cb(null));
      }
      return Promise.reject(domErr('AbortError', `lock ${name} busy`));
    }
    this._held.add(name);
    return Promise.resolve()
      .then(() => cb({ name, mode: opts.mode || 'exclusive' }))
      .finally(() => {
        this._held.delete(name);
      });
  }
}

class MockFileNode {
  constructor(name) {
    this.kind = 'file';
    this.name = name;
    this.pending = new Uint8Array(0);
    this.durable = new Uint8Array(0);
    this.openHandle = false;
  }
}

class MockDirNode {
  constructor(name) {
    this.kind = 'directory';
    this.name = name;
    this.children = new Map();
    this.version = 0;
  }
}

class MockOpfs {
  constructor() {
    this.root = new MockDirNode('');
    this.locks = new MockWebLocks();
    this.estimateValue = { quota: 512 * 1024 * 1024, usage: 1024 * 1024 };
    this.estimateReject = false;
    this.estimateCalls = 0;
    this.flushCount = 0;
    this.writeCount = 0;
    this.openHandleCount = 0;
    this.peakOpenHandleCount = 0;

    // Fault-injection maps keyed by relative path (e.g. "alien-db-mobile-v1/mydb/ed-.../.destroying")
    // or bare filename (e.g. ".destroying")
    this.failRead = new Map();
    this.failList = new Map();
    this.failWrite = new Map();
    this.failFlush = new Map();
    this.shortWrite = new Set();
    this.failSyncLocked = new Set();
    this.failRemove = new Map();
  }

  _matchFault(map, fullPath, baseName) {
    if (map.has(fullPath)) return map.get(fullPath);
    if (map.has(baseName)) return map.get(baseName);
    return null;
  }

  _hasFault(set, fullPath, baseName) {
    return set.has(fullPath) || set.has(baseName);
  }

  /** Simulate sudden tab/Worker crash: drop all unflushed bytes across every file and close open handles. */
  simulateCrashDropUnflushed() {
    const walk = (dir) => {
      for (const child of dir.children.values()) {
        if (child.kind === 'directory') {
          walk(child);
        } else {
          child.pending = child.durable.slice();
          child.openHandle = false;
        }
      }
    };
    walk(this.root);
    this.openHandleCount = 0;
  }

  getNode(relPath) {
    const parts = relPath.split('/').filter(Boolean);
    let cur = this.root;
    for (const p of parts) {
      if (cur.kind !== 'directory' || !cur.children.has(p)) return null;
      cur = cur.children.get(p);
    }
    return cur;
  }

  putRawFile(relPath, bytes, { durable = true } = {}) {
    const parts = relPath.split('/').filter(Boolean);
    let cur = this.root;
    for (let i = 0; i < parts.length - 1; i++) {
      const p = parts[i];
      if (!cur.children.has(p)) {
        cur.children.set(p, new MockDirNode(p));
        cur.version++;
      }
      cur = cur.children.get(p);
    }
    const fname = parts[parts.length - 1];
    const node = new MockFileNode(fname);
    node.pending = bytes.slice();
    node.durable = durable ? bytes.slice() : new Uint8Array(0);
    cur.children.set(fname, node);
    cur.version++;
    return node;
  }

  makeDirHandle(dirNode, dirPath) {
    const fsObj = this;
    return {
      kind: 'directory',
      name: dirNode.name,
      async getDirectoryHandle(name, opts = {}) {
        const full = dirPath ? `${dirPath}/${name}` : name;
        const f = fsObj._matchFault(fsObj.failRead, full, name);
        if (f) throw f;
        if (dirNode.children.has(name)) {
          const child = dirNode.children.get(name);
          if (child.kind !== 'directory') {
            throw domErr('TypeMismatchError', `${name} is not a directory`);
          }
          return fsObj.makeDirHandle(child, full);
        }
        if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
        const created = new MockDirNode(name);
        dirNode.children.set(name, created);
        dirNode.version++;
        return fsObj.makeDirHandle(created, full);
      },
      async getFileHandle(name, opts = {}) {
        const full = dirPath ? `${dirPath}/${name}` : name;
        const f = fsObj._matchFault(fsObj.failRead, full, name);
        if (f) throw f;
        if (dirNode.children.has(name)) {
          const child = dirNode.children.get(name);
          if (child.kind !== 'file') {
            throw domErr('TypeMismatchError', `${name} is not a file`);
          }
          return fsObj.makeFileHandle(child, full);
        }
        if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
        const created = new MockFileNode(name);
        dirNode.children.set(name, created);
        dirNode.version++;
        return fsObj.makeFileHandle(created, full);
      },
      async removeEntry(name, opts = {}) {
        const full = dirPath ? `${dirPath}/${name}` : name;
        const f = fsObj._matchFault(fsObj.failRemove, full, name);
        if (f) throw f;
        if (!dirNode.children.has(name)) {
          throw domErr('NotFoundError', `${name} not found`);
        }
        const child = dirNode.children.get(name);
        if (child.kind === 'directory' && child.children.size > 0 && !opts.recursive) {
          throw domErr('InvalidModificationError', `directory ${name} not empty`);
        }
        dirNode.children.delete(name);
        dirNode.version++;
      },
      async *entries() {
        const f = fsObj._matchFault(fsObj.failList, dirPath, dirNode.name);
        if (f) throw f;
        const startVer = dirNode.version;
        const snap = Array.from(dirNode.children.entries());
        for (const [k, v] of snap) {
          if (dirNode.version !== startVer) {
            throw new Error(`OPFS directory ${dirPath} mutated during active iteration!`);
          }
          const full = dirPath ? `${dirPath}/${k}` : k;
          yield [
            k,
            v.kind === 'directory' ? fsObj.makeDirHandle(v, full) : fsObj.makeFileHandle(v, full),
          ];
        }
      },
    };
  }

  makeFileHandle(fileNode, fullPath) {
    const fsObj = this;
    return {
      kind: 'file',
      name: fileNode.name,
      async createSyncAccessHandle() {
        if (fileNode.openHandle || fsObj._hasFault(fsObj.failSyncLocked, fullPath, fileNode.name)) {
          throw domErr('NoModificationAllowedError', `sync handle locked for ${fullPath}`);
        }
        const rf = fsObj._matchFault(fsObj.failRead, fullPath, fileNode.name);
        if (rf) throw rf;
        fileNode.openHandle = true;
        fsObj.openHandleCount++;
        if (fsObj.openHandleCount > fsObj.peakOpenHandleCount) {
          fsObj.peakOpenHandleCount = fsObj.openHandleCount;
        }
        let closed = false;
        return {
          getSize() {
            if (closed) throw domErr('InvalidStateError', 'handle closed');
            return fileNode.pending.byteLength;
          },
          read(buf, opts = {}) {
            if (closed) throw domErr('InvalidStateError', 'handle closed');
            const rf2 = fsObj._matchFault(fsObj.failRead, fullPath, fileNode.name);
            if (rf2) throw rf2;
            const at = opts.at ?? 0;
            const avail = Math.max(0, fileNode.pending.byteLength - at);
            const n = Math.min(buf.byteLength, avail);
            buf.set(fileNode.pending.subarray(at, at + n), 0);
            return n;
          },
          write(buf, opts = {}) {
            if (closed) throw domErr('InvalidStateError', 'handle closed');
            fsObj.writeCount++;
            const wf = fsObj._matchFault(fsObj.failWrite, fullPath, fileNode.name);
            if (wf) throw wf;
            const at = opts.at ?? 0;
            const src = buf instanceof Uint8Array ? buf : new Uint8Array(buf.buffer, buf.byteOffset, buf.byteLength);
            const n = fsObj._hasFault(fsObj.shortWrite, fullPath, fileNode.name)
              ? Math.max(0, src.byteLength - 1)
              : src.byteLength;
            const end = at + n;
            if (end > fileNode.pending.byteLength) {
              const next = new Uint8Array(end);
              next.set(fileNode.pending, 0);
              fileNode.pending = next;
            }
            fileNode.pending.set(src.subarray(0, n), at);
            return n;
          },
          truncate(sz) {
            if (closed) throw domErr('InvalidStateError', 'handle closed');
            const next = new Uint8Array(sz);
            next.set(fileNode.pending.subarray(0, Math.min(sz, fileNode.pending.byteLength)), 0);
            fileNode.pending = next;
          },
          flush() {
            if (closed) throw domErr('InvalidStateError', 'handle closed');
            fsObj.flushCount++;
            const ff = fsObj._matchFault(fsObj.failFlush, fullPath, fileNode.name);
            if (ff) throw ff;
            fileNode.durable = fileNode.pending.slice();
          },
          close() {
            if (closed) return;
            closed = true;
            fileNode.openHandle = false;
            fsObj.openHandleCount = Math.max(0, fsObj.openHandleCount - 1);
          },
        };
      },
    };
  }

  get storageProvider() {
    const fsObj = this;
    return {
      async getDirectory() {
        return fsObj.makeDirHandle(fsObj.root, '');
      },
      async estimate() {
        fsObj.estimateCalls++;
        if (fsObj.estimateReject) throw new Error('estimate rejected');
        return fsObj.estimateValue;
      },
    };
  }
}

/** Deterministic PRNG for repeatable edition IDs & salts in tests. */
function makeDetRng(seed = 1) {
  let s = seed >>> 0;
  return (n) => {
    const out = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
      out[i] = (s >>> 24) & 0xff;
    }
    return out;
  };
}

/** Build a syntactically valid 64 KiB ADMN manifest slot with custom header fields for unit/conformance tests. */
function makeSyntheticAdmnSlot({ generation = 1n, mode = DUR_MODE_NORMAL, cls = DUR_CLASS_TERM, heapBudget = 16777216n } = {}) {
  const b = new Uint8Array(ADMN_SLOT_BYTES);
  b[0] = 65; b[1] = 68; b[2] = 77; b[3] = 78; // "ADMN"
  const dv = new DataView(b.buffer);
  dv.setUint32(4, 1, true);
  dv.setBigUint64(8, generation, true);
  b[16] = mode;
  b[17] = cls;
  dv.setBigUint64(20, heapBudget, true);
  dv.setUint32(ADMN_SLOT_BYTES - 4, crc32c(b, 0, ADMN_SLOT_BYTES - 4), true);
  return b;
}

const NOTES_SCHEMA = [
  {
    id: 1n,
    name: 'notes',
    version: 1n,
    pkColumn: 'id',
    syncGranularity: 'local',
    columns: [
      { id: 1n, name: 'id', type: 'i64', nullable: false },
      { id: 2n, name: 'title', type: 'str', nullable: false, maxBytes: 256n },
      { id: 3n, name: 'score', type: 'i64', nullable: true },
    ],
  },
];

// ---------------------------------------------------------------------------
// Test Runner
// ---------------------------------------------------------------------------

let passed = 0;
async function test(name, fn) {
  await fn();
  passed++;
  console.log(`  [PASS] ${name}`);
}

// ===========================================================================
// 1. ADMQ / ADMR Codec, BigInt i61 Wraparound Guard, Adapter Records & ADMN
// ===========================================================================

await test('ADMQ/ADMR codec round-trips all types & enforces fail-closed limits', () => {
  // Known Castagnoli CRC32C check vector for "123456789" === 0xe3069283
  const vec9 = new TextEncoder().encode('123456789');
  assert.equal(crc32c(vec9), 0xe3069283);

  const sampleBody = [
    null,
    false,
    true,
    0n,
    I61_MIN,
    I61_MAX,
    3.141592653589793,
    -0.5,
    'hello UTF-8 🚀',
    new Uint8Array([0, 1, 2, 255]),
    [1n, [2n, [3n]]],
  ];
  const enc = admqEncode(OP.WRITE, sampleBody);
  const dec = admqDecode(enc);
  assert.equal(dec.code, OP.WRITE);
  assert.deepEqual(dec.body, sampleBody);

  // Response round-trip
  const resp = admrEncode(0, [42n, 'ok']);
  const decR = admrDecode(resp);
  assert.equal(decR.code, 0);
  assert.deepEqual(decR.body, [42n, 'ok']);

  // BigInt 61-bit range & wraparound rejection (Design §5.4: 2^64 + 7 MUST NEVER wrap to 7!)
  assert.throws(() => assertI61((1n << 64n) + 7n), /61-bit/);
  assert.throws(() => assertI61(-(1n << 62n)), /61-bit/);
  assert.throws(() => assertI61(I61_MAX + 1n), /61-bit/);
  assert.throws(() => assertI61(I61_MIN - 1n), /61-bit/);
  assert.throws(() => assertI61(7), /bigint/);
  assert.throws(() => admqEncode(OP.GET, [1n, (1n << 64n) + 7n]), /61-bit/);
  assert.throws(() => admqEncode(OP.GET, [1n, -(1n << 62n)]), /61-bit/);
  assert.throws(() => assertU60(-1n), /60-bit/);
  assert.throws(() => assertU60(U60_MAX + 1n), /60-bit/);

  // Non-finite f64 rejected
  assert.throws(() => admqEncode(OP.STATS, NaN), /non-finite/);
  assert.throws(() => admqEncode(OP.STATS, Infinity), /non-finite/);

  // Depth > 8 rejected
  let deep = 1n;
  for (let i = 0; i < ADMP_MAX_DEPTH; i++) deep = [deep];
  assert.throws(() => admqEncode(OP.STATS, deep), /deeper than 8/);

  // Corrupted CRC rejected
  const badCrc = enc.slice();
  badCrc[badCrc.length - 1] ^= 0x01;
  assert.throws(() => admqDecode(badCrc), /CRC32C/);

  // Trailing byte rejected (even with recomputed length + CRC)
  const extra = new Uint8Array(enc.length + 1);
  extra.set(enc.subarray(0, enc.length - 4), 0);
  extra[enc.length - 4] = 0x00; // trailing null byte
  const dv = new DataView(extra.buffer);
  dv.setUint32(8, extra.length, true);
  dv.setUint32(extra.length - 4, crc32c(extra, 0, extra.length - 4), true);
  assert.throws(() => admqDecode(extra), /trailing bytes/);

  // Bad UTF-8 rejected on decode
  const badUtf8Msg = admqEncode(OP.STATS, new Uint8Array([0xff, 0xfe]));
  badUtf8Msg[16] = 5; // switch tag from bytes (6) to string (5)
  new DataView(badUtf8Msg.buffer).setUint32(
    badUtf8Msg.length - 4,
    crc32c(badUtf8Msg, 0, badUtf8Msg.length - 4),
    true,
  );
  assert.throws(() => admqDecode(badUtf8Msg), /UTF-8/);

  // admqWasmBudget matches 12 MiB cap
  assert.equal(admqWasmBudget(100, ADMP_WASM_TOTAL_CAP), ADMP_WASM_TOTAL_CAP - 100);
  assert.equal(admqWasmBudget(ADMP_WASM_TOTAL_CAP, ADMP_WASM_TOTAL_CAP), 0);
  assert.equal(admqWasmBudget(ADMP_WASM_TOTAL_CAP + 1, ADMP_WASM_TOTAL_CAP), 0);
});

await test('ADMK/ADMT/ADMD/ADMF/ADMN binary parity & +-name encoding', () => {
  // +-encoding preserves case distinction & rejects > 120 B
  assert.equal(encodeDbName('MyDB_1-a'), '+my+d+b_1-a');
  assert.equal(encodeDbName('mydb_1-a'), 'mydb_1-a');
  assert.notEqual(encodeDbName('MyDB'), encodeDbName('mydb'));
  assert.equal(isValidEncodedName('+my+d+b_1-a'), true);
  assert.equal(isValidEncodedName('+A'), false);
  assert.equal(isValidDbName('a'.repeat(120)), true);
  assert.equal(isValidDbName('a'.repeat(121)), false);
  assert.throws(() => encodeDbName('a'.repeat(121)), /invalid database name/);
  assert.throws(() => encodeDbName('bad/name'), /invalid database name/);

  const edId = '0123456789abcdef';
  const encName = encodeDbName('NotesDB');
  const cre = { mode: DUR_MODE_FULL, cls: DUR_CLASS_TERM, heapBudget: 16777216n, edId, encName };
  const kBytes = admkEncode(cre);
  assert.equal(kBytes.length, 42 + encName.length);
  assert.deepEqual(admkDecode(kBytes, edId, encName), cre);
  assert.equal(admkDecode(kBytes, 'fedcba9876543210', encName), null); // edition mismatch rejected

  const tBytes = admtEncode(cre);
  assert.deepEqual(admtDecode(tBytes, edId, encName), cre);
  assert.equal(admkDecode(tBytes, edId, encName), null); // magic mismatch

  const dRec = { mode: DUR_MODE_NORMAL, cls: DUR_CLASS_TERM, edId, encName };
  const dBytes = admdEncode(dRec);
  assert.equal(dBytes.length, 34 + encName.length);
  assert.deepEqual(admdDecode(dBytes, edId, encName), dRec);

  const fRec = { bootKnown: false, bootId: '', edId, encName };
  const fBytes = admfEncode(fRec);
  assert.equal(fBytes.length, 36 + encName.length);
  assert.deepEqual(admfDecode(fBytes, edId, encName), fRec);

  const fBoot = { bootKnown: true, bootId: 'boot-42', edId, encName };
  assert.deepEqual(admfDecode(admfEncode(fBoot), edId, encName), fBoot);

  // Verify real profile_core.wasm OP-CREATE produces an ADMN slot accepted by parseAdmnSlotHeader!
  const b = new WasmBridge(coreWasmMod, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  try {
    const res = b.exec(
      OP.CREATE,
      [
        [
          [
            1n,
            'notes',
            1n,
            'id',
            0n,
            0n,
            [
              [1n, 'id', 0n, false, false, 0n, false, 0n, 0n],
              [2n, 'title', 3n, false, true, 256n, false, 0n, 0n],
            ],
          ],
        ],
        1n,
        BigInt(DUR_MODE_NORMAL),
        BigInt(DUR_CLASS_TERM),
        16777216n,
        1048576n,
        99n,
        new Uint8Array(8).fill(7),
        1n,
      ],
      { throwOnError: true },
    );
    const manifest0 = res.body[2];
    assert.equal(manifest0.byteLength, ADMN_SLOT_BYTES);
    assert.equal(isAdmnStructurallyValid(manifest0), true);
    const hdr = parseAdmnSlotHeader(manifest0);
    assert.equal(hdr.generation, 1n);
    assert.equal(hdr.mode, DUR_MODE_NORMAL);
    assert.equal(hdr.cls, DUR_CLASS_TERM);
    assert.equal(hdr.heapBudget, 16777216n);
  } finally {
    b.dispose();
  }

  // Engine filenames & post-create classifier
  assert.equal(isEngineFileName('manifest.0'), true);
  assert.equal(isEngineFileName('log-1.adml'), true);
  assert.equal(isEngineFileName('seg-1-0.adms'), true);
  assert.equal(isEngineFileName('.created'), false);
  assert.equal(isPostCreateEngineFile('log-1.adml'), false);
  assert.equal(isPostCreateEngineFile('log-2.adml'), true);
  assert.equal(isPostCreateEngineFile('seg-1-0.adms'), true);
});

// ===========================================================================
// 2. All 6 Edition States, Evidence of Use, & Destruction Gate
// ===========================================================================

await test('All 6 edition states & evidence-of-use priority order (Storage Design §3.2)', () => {
  const ed = '0123456789abcdef';
  const nm = 'appdb';
  const rec = { mode: DUR_MODE_NORMAL, cls: DUR_CLASS_TERM, heapBudget: 8388608n, edId: ed, encName: nm };
  const absent = { kind: 'absent' };
  const unr = { kind: 'unreadable' };
  const base = {
    destRv: absent,
    creRv: absent,
    stbRv: absent,
    slot0Rv: absent,
    slot1Rv: absent,
    log1Stat: { kind: 'size', size: ADML_HEADER_BYTES },
    filesLv: { kind: 'ok', files: ['manifest.0', 'manifest.1', 'genesis.adms', 'log-1.adml'] },
  };

  // 1. destroying takes precedence even over unreadable everything else!
  const rDest = classifyEditionValues(ed, nm, {
    ...base,
    destRv: { kind: 'ok', bytes: admdEncode({ mode: DUR_MODE_FULL, cls: DUR_CLASS_TERM, edId: ed, encName: nm }) },
    creRv: unr,
    slot0Rv: unr,
    filesLv: unr,
  });
  assert.equal(rDest.state, ED_STATE.DESTROYING);

  // 2. unreadable-metadata when .destroying not valid and any record/slot/stat/list unreadable
  assert.equal(classifyEditionValues(ed, nm, { ...base, creRv: unr }).state, ED_STATE.UNREADABLE_META);
  assert.equal(classifyEditionValues(ed, nm, { ...base, slot1Rv: unr }).state, ED_STATE.UNREADABLE_META);
  assert.equal(classifyEditionValues(ed, nm, { ...base, log1Stat: unr }).state, ED_STATE.UNREADABLE_META);
  assert.equal(classifyEditionValues(ed, nm, { ...base, filesLv: unr }).state, ED_STATE.UNREADABLE_META);

  // 3. stable
  assert.equal(
    classifyEditionValues(ed, nm, {
      ...base,
      creRv: { kind: 'ok', bytes: admkEncode(rec) },
      stbRv: { kind: 'ok', bytes: admtEncode(rec) },
    }).state,
    ED_STATE.STABLE,
  );

  // 4. unstable (valid .created, absent or torn .stable, no evidence of use)
  assert.equal(
    classifyEditionValues(ed, nm, {
      ...base,
      creRv: { kind: 'ok', bytes: admkEncode(rec) },
      stbRv: { kind: 'ok', bytes: new Uint8Array([1, 2, 3]) },
    }).state,
    ED_STATE.UNSTABLE,
  );

  // 5. corrupt: evidence of use via slot1 valid, slot0 gen>=2, log-1 > 36B, or extra engine file
  const s0g2 = makeSyntheticAdmnSlot({ generation: 2n });
  const s1g1 = makeSyntheticAdmnSlot({ generation: 1n });
  assert.equal(classifyEditionValues(ed, nm, { ...base, slot1Rv: { kind: 'ok', bytes: s1g1 } }).state, ED_STATE.CORRUPT);
  assert.equal(classifyEditionValues(ed, nm, { ...base, slot0Rv: { kind: 'ok', bytes: s0g2 } }).state, ED_STATE.CORRUPT);
  assert.equal(
    classifyEditionValues(ed, nm, { ...base, log1Stat: { kind: 'size', size: ADML_HEADER_BYTES + 1 } }).state,
    ED_STATE.CORRUPT,
  );
  assert.equal(
    classifyEditionValues(ed, nm, { ...base, filesLv: { kind: 'ok', files: ['log-2.adml'] } }).state,
    ED_STATE.CORRUPT,
  );
  // Mismatched .created vs .stable -> corrupt
  const rec2 = { ...rec, heapBudget: 4194304n };
  assert.equal(
    classifyEditionValues(ed, nm, {
      ...base,
      creRv: { kind: 'ok', bytes: admkEncode(rec) },
      stbRv: { kind: 'ok', bytes: admtEncode(rec2) },
    }).state,
    ED_STATE.CORRUPT,
  );

  // 6. garbage
  assert.equal(classifyEditionValues(ed, nm, base).state, ED_STATE.GARBAGE);

  // Destruction gate: S9 no-valid-slot fallback & unreadable .destroying
  const gUnr = resolveDestroyGate(ed, nm, DUR_CLASS_TERM, DUR_CLASS_TERM, { ...base, destRv: unr });
  assert.equal(gUnr.ok, false);
  const gPowerSlot = resolveDestroyGate(ed, nm, DUR_CLASS_TERM, DUR_CLASS_TERM, {
    ...base,
    slot0Rv: { kind: 'ok', bytes: makeSyntheticAdmnSlot({ mode: DUR_MODE_FULL, cls: DUR_CLASS_POWER }) },
  });
  assert.equal(gPowerSlot.ok, true);
  assert.equal(gPowerSlot.cls, DUR_CLASS_POWER);
  // No valid slots -> S9 fallback to adapter class (termination-safe)
  const gNoSlots = resolveDestroyGate(ed, nm, DUR_CLASS_TERM, DUR_CLASS_TERM, {
    ...base,
    slot0Rv: { kind: 'ok', bytes: new Uint8Array(10) },
    slot1Rv: absent,
  });
  assert.equal(gNoSlots.ok, true);
  assert.equal(gNoSlots.cls, DUR_CLASS_TERM);
});

// ===========================================================================
// 3. OPFS Fault Injection: Crash Steps, QuotaExceededError, Locks, Quarantine,
//    64-Entry Overflow Latch, 16-LRU / 448 Early-Flush Table, `none` 0-Flush, 1s Estimate
// ===========================================================================

await test('OPFS crash-at-every-step creation/open/destroy & QuotaExceededError on .destroying', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(101),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 512 * 1024,
    respBufBytes: 512 * 1024,
  });

  // 1. Crash during creation before .created -> leaves garbage; open removes garbage and returns not-found!
  opfs.failWrite.set('.created', domErr('AbortError', 'crash before .created'));
  await assert.rejects(() => host.create({ name: 'CrashCre', tables: NOTES_SCHEMA }), (e) => e.code === 'persist-failed');
  opfs.failWrite.clear();
  await assert.rejects(() => host.open({ name: 'CrashCre' }), (e) => e.code === 'not-found');
  // Garbage directory was cleaned by open!
  const nameDirNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('CrashCre')}`);
  assert.equal(nameDirNode.children.size, 0);

  // 2. Crash after .created with torn .stable -> unstable edition; writable open stabilizes it cleanly!
  opfs.failFlush.set('.stable', domErr('AbortError', 'crash flushing .stable'));
  await assert.rejects(() => host.create({ name: 'UnstableDb', tables: NOTES_SCHEMA }), (e) => e.code === 'persist-failed');
  opfs.failFlush.clear();
  // Corrupt .stable to simulate torn write
  const uNameNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('UnstableDb')}`);
  const [uEdDir] = Array.from(uNameNode.children.keys());
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${encodeDbName('UnstableDb')}/${uEdDir}/.stable`, new Uint8Array([9, 9, 9]));
  // Retry create gets `exists`
  await assert.rejects(() => host.create({ name: 'UnstableDb', tables: NOTES_SCHEMA }), (e) => e.code === 'exists');
  // Writable open runs creation barrier, replaces torn .stable, and succeeds!
  const uOpen = await host.open({ name: 'UnstableDb' });
  assert.equal(uOpen.readOnly, false);
  await host.close(uOpen.dbId);

  // 3. Stable edition creation-barrier failure falls back to read-only (`durability-degraded`) when !requireWritable
  opfs.failFlush.set('.created', domErr('IOError', 'barrier flush failed'));
  const roFallback = await host.open({ name: 'UnstableDb', requireWritable: false });
  assert.equal(roFallback.readOnly, true);
  assert.equal(roFallback.durabilityDegraded, true);
  await host.close(roFallback.dbId);
  opfs.failFlush.clear();

  // Subsequent open stays quarantined (read-only) because `.write-failed` was written on barrier flush failure!
  await assert.rejects(
    () => host.open({ name: 'UnstableDb', requireWritable: true }),
    (e) => e.code === 'durability-unavailable',
  );
  const roQuar = await host.open({ name: 'UnstableDb', requireWritable: false });
  assert.equal(roQuar.readOnly, true);
  assert.equal(roQuar.durabilityDegraded, true);
  await host.close(roQuar.dbId);

  // 4. Web `QuotaExceededError` on `.destroying` flush: cleans up freshly created `.destroying` and recovers cleanly on retry!
  opfs.failFlush.set('.destroying', domErr('QuotaExceededError', 'quota exceeded on .destroying'));
  await assert.rejects(() => host.destroy('UnstableDb'), (e) => e.code === 'persist-failed');
  // Freshly created `.destroying` was best-effort removed!
  const uEdNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('UnstableDb')}/${uEdDir}`);
  assert.equal(uEdNode.children.has('.destroying'), false);
  // Once space is freed, retry destroy succeeds cleanly even though `.write-failed` was present!
  opfs.failFlush.clear();
  await host.destroy('UnstableDb');
  assert.equal(uNameNode.children.size, 0);

  // 5. Unreadable `.destroying` fails closed with `persist-failed` and 0 flushes / 0 probes!
  await host.create({ name: 'UnrDest', tables: NOTES_SCHEMA, durabilityMode: 'none' });
  const unNameNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('UnrDest')}`);
  const [unEdDir] = Array.from(unNameNode.children.keys());
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${encodeDbName('UnrDest')}/${unEdDir}/.destroying`, new Uint8Array([1, 2]));
  opfs.failRead.set('.destroying', domErr('NotReadableError', 'unreadable .destroying'));
  const flushesBefore = opfs.flushCount;
  const probesBefore = host.classProbeCount;
  await assert.rejects(() => host.destroy('UnrDest'), (e) => e.code === 'persist-failed');
  assert.equal(opfs.flushCount, flushesBefore);
  assert.equal(host.classProbeCount, probesBefore);
  opfs.failRead.clear();
  await host.destroy('UnrDest');

  // 6. Weaker adapter cannot destroy `power-safe` edition (`durability-unavailable`), UNLESS both slots are invalid (S9 fallback)!
  const encP = encodeDbName('PowerDb');
  const edP = 'aabbccddeeff0011';
  const pSlot0 = makeSyntheticAdmnSlot({ generation: 1n, mode: DUR_MODE_FULL, cls: DUR_CLASS_POWER });
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${encP}/ed-${edP}/manifest.0`, pSlot0);
  opfs.putRawFile(
    `${OPFS_ROOT_DIR}/${encP}/ed-${edP}/.created`,
    admkEncode({ mode: DUR_MODE_FULL, cls: DUR_CLASS_POWER, heapBudget: 16777216n, edId: edP, encName: encP }),
  );
  opfs.putRawFile(
    `${OPFS_ROOT_DIR}/${encP}/ed-${edP}/.stable`,
    admtEncode({ mode: DUR_MODE_FULL, cls: DUR_CLASS_POWER, heapBudget: 16777216n, edId: edP, encName: encP }),
  );
  await assert.rejects(() => host.destroy('PowerDb'), (e) => e.code === 'durability-unavailable');
  // Corrupt slot 0 -> S9 no-valid-slot fallback allows termination-safe adapter to destroy it!
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${encP}/ed-${edP}/manifest.0`, new Uint8Array(10));
  await host.destroy('PowerDb');
  assert.equal(opfs.getNode(`${OPFS_ROOT_DIR}/${encP}`).children.size, 0);
});

await test('Web Lock exclusion, NoModificationAllowedError -> locked, 64-entry quarantine latch', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(202),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 512 * 1024,
    respBufBytes: 512 * 1024,
  });

  await host.create({ name: 'LockDb', tables: NOTES_SCHEMA });
  const db1 = await host.open({ name: 'LockDb' });
  // Second open gets `locked`!
  await assert.rejects(() => host.open({ name: 'LockDb' }), (e) => e.code === 'locked');
  // Destroy while open gets `locked`!
  await assert.rejects(() => host.destroy('LockDb'), (e) => e.code === 'locked');
  await host.close(db1.dbId);

  // External tab holds Web Lock -> `locked`
  let releaseExternal;
  const extLockDone = opfs.locks.request(`${OPFS_ROOT_DIR}/${encodeDbName('LockDb')}`, { mode: 'exclusive' }, () => {
    return new Promise((r) => { releaseExternal = r; });
  });
  await Promise.resolve();
  await assert.rejects(() => host.open({ name: 'LockDb' }), (e) => e.code === 'locked');
  releaseExternal();
  await extLockDone;

  // `NoModificationAllowedError` from createSyncAccessHandle maps to `locked`!
  opfs.failSyncLocked.add('manifest.0');
  await assert.rejects(() => host.open({ name: 'LockDb' }), (e) => e.code === 'locked');
  opfs.failSyncLocked.clear();

  // 64-entry data-quarantine registry overflow latch
  const reg = new QuarantineRegistry(STORE_QUAR_CAP);
  for (let i = 0; i < STORE_QUAR_CAP; i++) {
    reg.mark(`db/${i}`);
    assert.equal(reg.latched, false);
  }
  assert.equal(reg.count, 64);
  assert.equal(reg.has('db/unseen'), false);
  reg.mark('db/65th');
  assert.equal(reg.latched, true);
  assert.equal(reg.count, 64); // does NOT evict existing entries
  assert.equal(reg.has('db/unseen'), true); // fail-closed latch quarantines every edition!
  assert.equal(reg.has('db/0'), true);
});

await test('16-LRU handle cache, 448-segment early-flush table (<= 20 handles), & `none` 0 flushes/0 probes', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(303),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 512 * 1024,
    respBufBytes: 512 * 1024,
  });

  // `none` mode: 0 flushes and 0 durability-class probes across create, open, write, close, destroy!
  const fl0 = opfs.flushCount;
  const pr0 = host.classProbeCount;
  await host.create({ name: 'NoneDb', tables: NOTES_SCHEMA, durabilityMode: 'none' });
  const ndb = await host.open({ name: 'NoneDb' });
  await host.write(ndb.dbId, [{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'fast', 10n] } }]);
  await host.close(ndb.dbId);
  await host.destroy('NoneDb');
  assert.equal(opfs.flushCount, fl0, 'none mode must perform 0 flushes');
  assert.equal(host.classProbeCount, pr0, 'none mode must perform 0 class probes');

  // 16-LRU + 448-segment early flush test on a `normal` database
  await host.create({ name: 'SegDb', tables: NOTES_SCHEMA, durabilityMode: 'normal' });
  const sdb = await host.open({ name: 'SegDb' });
  const internal = host.getDbInternalForTest(sdb.dbId);
  const sess = internal.session;

  // Write 464 segments (> 448 + 16) while verifying total open handles NEVER exceeds 20!
  opfs.peakOpenHandleCount = opfs.openHandleCount;
  for (let i = 0; i < 464; i++) {
    await sess.writeFile(`seg-1-${i}.adms`, new Uint8Array([i & 0xff, 1, 2, 3]));
    assert.ok(sess.openHandleCount <= 20, `openHandleCount ${sess.openHandleCount} exceeded 20`);
    assert.ok(sess.cachedHandleCount <= STORE_HANDLE_CACHE_CAP);
  }
  assert.ok(opfs.peakOpenHandleCount <= 20, `peak OPFS handles ${opfs.peakOpenHandleCount} exceeded 20`);
  assert.equal(sess.earlyFlushCount, 448, 'early-flush table must cap at 448 entries');

  // Explicit flush on an already-early-flushed segment retires its entry with 0 extra flush syscalls!
  const flBeforeHit = opfs.flushCount;
  const didFlush = await sess.flushFile('seg-1-100.adms');
  assert.equal(didFlush, false);
  assert.equal(opfs.flushCount, flBeforeHit);
  assert.equal(sess.earlyFlushCount, 447);

  // Failed early flush on LRU eviction immediately poisons handle & quarantines edition!
  await sess.writeFile('seg-2-0.adms', new Uint8Array([7, 7]));
  opfs.failFlush.set('seg-2-0.adms', domErr('IOError', 'early flush device error'));
  let caughtEvictErr = null;
  for (let i = 1; i <= 20; i++) {
    try {
      await sess.writeFile(`seg-2-${i}.adms`, new Uint8Array([8, 8]));
    } catch (err) {
      caughtEvictErr = err;
      break;
    }
  }
  opfs.failFlush.clear();
  assert.ok(caughtEvictErr instanceof AlienDBError && caughtEvictErr.code === 'persist-failed');
  assert.equal(sess.poisoned, true);
  assert.equal(host.adapter.quarantineRegistry.has(sess.quarantineKey), true);
  await host.close(sdb.dbId);
});

await test('1-second navigator.storage.estimate() cache, BigInt clamping, & invalidation', async () => {
  const opfs = new MockOpfs();
  let fakeNow = 10000;
  const adapter = new OpfsAdapter({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    nowMs: () => fakeNow,
  });

  opfs.estimateValue = { quota: 1000, usage: 200 };
  assert.equal(await adapter.sampleFreeSpace(), 800n);
  assert.equal(opfs.estimateCalls, 1);

  // Within 1 second: uses cached sample minus bytes written!
  adapter.recordBytesWritten(150);
  fakeNow += 500;
  assert.equal(await adapter.sampleFreeSpace(), 650n);
  assert.equal(opfs.estimateCalls, 1);

  // After 1 second: re-samples!
  fakeNow += 600;
  opfs.estimateValue = { quota: 2000, usage: 500 };
  assert.equal(await adapter.sampleFreeSpace(), 1500n);
  assert.equal(opfs.estimateCalls, 2);

  // Invalidation forces fresh sample even within 1 second
  adapter.invalidateSpaceSample();
  assert.equal(await adapter.sampleFreeSpace(), 1500n);
  assert.equal(opfs.estimateCalls, 3);

  // Clamping above U60_MAX and rejection / missing fields -> 0n
  opfs.estimateValue = { quota: (1n << 70n), usage: 0n };
  assert.equal(await adapter.sampleFreeSpace(true), U60_MAX);

  opfs.estimateValue = { quota: NaN, usage: 0 };
  assert.equal(await adapter.sampleFreeSpace(true), 0n);

  opfs.estimateReject = true;
  assert.equal(await adapter.sampleFreeSpace(true), 0n);
});

// ===========================================================================
// 4. Live Wasm32 End-to-End Across ALL THREE Profiles (core, search, full)
// ===========================================================================

await test('Live Wasm32 E2E: profile_core (create -> write -> query -> subscribe -> close -> reopen -> destroy)', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(404),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  // Also test MessageChannel Worker transport via main-thread AlienDBMobile class!
  const { port1, port2 } = new MessageChannel();
  const detach = host.attachPort(port1);
  const mockEnv = {
    isSecureContext: true,
    WebAssembly,
    Worker: function MockWorker() {},
    navigator: {
      storage: { ...opfs.storageProvider, persist: async () => true },
      locks: opfs.locks,
    },
  };

  try {
    const cr = await AlienDBMobile.create({
      name: 'CoreApp',
      tables: NOTES_SCHEMA,
      durabilityMode: 'full',
      profile: 'core',
      port: port2,
      env: mockEnv,
    });
    assert.equal(cr.created, true);
    assert.equal(cr.persisted, true);

    const db = await AlienDBMobile.open({
      name: 'CoreApp',
      profile: 'core',
      port: port2,
      env: mockEnv,
    });
    assert.equal(db.readOnly, false);
    assert.equal(db.persisted, true);

    const id1 = await db.newId();
    const id2 = await db.newId();
    assert.equal(typeof id1, 'bigint');
    assert.ok(id1 >= 1n && id1 <= U60_MAX);
    assert.notEqual(id1, id2);

    // Subscribe via AsyncIterable!
    const subEvents = [];
    const subIter = db.subscribe({
      targetTableIds: [1n],
      query: { tableId: 1n },
    })[Symbol.asyncIterator]();

    const ev0 = await subIter.next();
    assert.equal(ev0.done, false);
    assert.equal(ev0.value.type, 'initial');
    assert.equal(ev0.value.result.rows.length, 0);
    subEvents.push(ev0.value);

    // Write batch: insert + update
    const w1 = await db.write([
      { kind: 'insert', tableId: 1n, row: { pk: id1, values: [id1, 'AlienDB Mobile', 95n] } },
      { kind: 'insert', tableId: 1n, row: { pk: id2, values: [id2, 'OPFS Storage', 88n] } },
      { kind: 'update', tableId: 1n, pk: id1, patches: [[2n, 99n]] },
    ]);
    assert.equal(w1.lsn, 1n);
    assert.equal(w1.publishedLsn, 1n);
    assert.equal(w1.durableFrontier, 1n);

    // Subscription receives live update!
    const ev1 = await subIter.next();
    assert.equal(ev1.done, false);
    assert.equal(ev1.value.type, 'update');
    assert.equal(ev1.value.result.rows.length, 2);

    // Point get & query
    const r1 = await db.get(1n, id1);
    assert.deepEqual(r1, { pk: id1, values: [id1, 'AlienDB Mobile', 99n] });

    const qRes = await db.query({
      tableId: 1n,
      predicate: [5n, 2n, 90n], // col 2 > 90
    });
    assert.equal(qRes.rows.length, 1);
    assert.equal(qRes.rows[0].pk, id1);

    // Cancel subscription and close
    await subIter.return();
    await db.close();

    // Reopen in fresh Wasm instance and verify durable persistence!
    const db2 = await AlienDBMobile.open({
      name: 'CoreApp',
      profile: 'core',
      port: port2,
      env: mockEnv,
    });
    const r1After = await db2.get(1n, id1);
    assert.deepEqual(r1After, { pk: id1, values: [id1, 'AlienDB Mobile', 99n] });
    const r2After = await db2.get(1n, id2);
    assert.deepEqual(r2After, { pk: id2, values: [id2, 'OPFS Storage', 88n] });

    const st = await db2.stats();
    assert.equal(st.publishedLsn, 1n);
    await db2.close();

    // Destroy & verify not-found afterwards
    await AlienDBMobile.destroy('CoreApp', { port: port2, env: mockEnv });
    await assert.rejects(
      () => AlienDBMobile.open({ name: 'CoreApp', profile: 'core', port: port2, env: mockEnv }),
      (e) => e.code === 'not-found',
    );
  } finally {
    detach();
    port1.close();
    port2.close();
  }
});

await test('Live Wasm32 E2E: profile_search (BM25 instant search) & profile_full (HNSW vectorSearch + RRF)', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(505),
    wasmModules: { search: searchWasmMod, full: fullWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  // 1. Search profile
  await AlienDBMobile.create({
    name: 'SearchApp',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    profile: 'search',
    host,
  });
  const sdb = await AlienDBMobile.open({ name: 'SearchApp', profile: 'search', host });
  // Register BM25 SearchDef on table 1, field col 1 weight 2.0 (maintain action 10)
  await sdb.maintain([10n, 1n, 1n, [[1n, 2.0]], false, 0n, false]);
  await sdb.write([
    { kind: 'insert', tableId: 1n, row: { pk: 10n, values: [10n, 'quantum physics handbook', 50n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 20n, values: [20n, 'quick brown fox recipe', 60n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 30n, values: [30n, 'quantum computing primer', 70n] } },
  ]);
  const sRes = await sdb.search({ tableId: 1n, query: 'quant', k: 5n, allPrefix: true });
  assert.equal(sRes.hits.length, 2);
  const hitPks = new Set(sRes.hits.map((h) => h.pk));
  assert.equal(hitPks.has(10n), true);
  assert.equal(hitPks.has(30n), true);
  await sdb.close();
  await AlienDBMobile.destroy('SearchApp', { host });

  // 2. Full profile (BM25 + local HNSW vector sidecar + hybrid RRF!)
  await AlienDBMobile.create({
    name: 'FullApp',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    profile: 'full',
    host,
  });
  const fdb = await AlienDBMobile.open({ name: 'FullApp', profile: 'full', host });
  await fdb.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]);
  // Register Cosine vector sidecar sid=100, metric=2 (Cosine), dim=4, maxBytes=1048576, tid=1
  await fdb.maintain([20n, 100n, 2n, 4n, 1048576n, 1n]);
  await fdb.write([
    { kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'local vector search engine', 10n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'remote cloud storage guide', 20n] } },
  ]);
  // Bind vectors to live rows (maintain action 21)
  await fdb.maintain([21n, 100n, 1n, [1.0, 0.0, 0.0, 0.0], 1n, 0n]);
  await fdb.maintain([21n, 100n, 2n, [0.0, 1.0, 0.0, 0.0], 2n, 0n]);

  const vHits = await fdb.vectorSearch({
    structId: 100n,
    vector: [0.98, 0.02, 0.0, 0.0],
    k: 2n,
    efSearch: 16n,
    exact: true,
  });
  assert.equal(vHits.length, 2);
  assert.equal(vHits[0].pk, 1n);

  // Hybrid RRF fusing BM25 + vector hits
  const bm25 = await fdb.search({ tableId: 1n, query: 'vector', k: 5n, allPrefix: true });
  const fused = await fdb.vectorSearch({
    structId: 100n,
    vector: [0.98, 0.02, 0.0, 0.0],
    k: 2n,
    exact: true,
    bm25Pks: bm25.hits.map((h) => h.pk),
    rrfK: 60.0,
  });
  assert.equal(fused[0].pk, 1n);

  await fdb.close();
  await AlienDBMobile.destroy('FullApp', { host });
});

// ===========================================================================
// 5. Platform Floor Check, Multi-Instance Admission (4 Slots & Near-Budget),
//    Real Wasm Trap Drain + Isolation Between Instance A & Instance B
// ===========================================================================

await test('Platform feature floor check rejects missing secure-context / OPFS / Web Locks / tail calls', async () => {
  const fullEnv = {
    isSecureContext: true,
    WebAssembly,
    Worker: function MockWorker() {},
    navigator: { storage: { getDirectory: async () => ({}) }, locks: { request: async () => {} } },
  };
  const ok = checkPlatformSupport(fullEnv);
  assert.equal(ok.supported, true);
  assert.equal(ok.details.wasmTailCalls, true);

  const noLocks = checkPlatformSupport({ ...fullEnv, navigator: { storage: fullEnv.navigator.storage } });
  assert.equal(noLocks.supported, false);
  assert.ok(noLocks.missing.includes('web-locks'));

  const insecure = checkPlatformSupport({ ...fullEnv, isSecureContext: false });
  assert.equal(insecure.supported, false);
  assert.ok(insecure.missing.includes('secure-context'));

  await assert.rejects(
    () => AlienDBMobile.open({ name: 'X', env: noLocks.details ? { ...fullEnv, navigator: {} } : {} }),
    (e) => e.code === 'unsupported-platform',
  );
});

await test('Dual near-budget instances & 5th slot rejected with capacity-exceeded (Storage Design §8)', async () => {
  const opfs = new MockOpfs();
  const reqBufBytes = 256 * 1024;
  const respBufBytes = 256 * 1024;
  const runtimeOverhead = 2 * 1024 * 1024 + reqBufBytes + respBufBytes;
  const dbHeap = 2 * 1024 * 1024;
  const perOpen = runtimeOverhead + BOOTSTRAP_ALLOWANCE + dbHeap;

  // Budget fits EXACTLY 2 near-budget instances (not 3)!
  const hostBudget = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(606),
    wasmModules: { core: coreWasmMod },
    reqBufBytes,
    respBufBytes,
    maxSlots: 4,
    workerMemoryBudget: perOpen * 2 + 128 * 1024,
  });

  await hostBudget.create({ name: 'B1', tables: NOTES_SCHEMA, heapBudget: BigInt(dbHeap) });
  await hostBudget.create({ name: 'B2', tables: NOTES_SCHEMA, heapBudget: BigInt(dbHeap) });
  await hostBudget.create({ name: 'B3', tables: NOTES_SCHEMA, heapBudget: BigInt(dbHeap) });

  const o1 = await hostBudget.open({ name: 'B1' });
  const o2 = await hostBudget.open({ name: 'B2' });
  // 3rd instance exceeds Worker memory budget -> capacity-exceeded (and releases Stage 1/2 reservation cleanly!)
  await assert.rejects(() => hostBudget.open({ name: 'B3' }), (e) => e.code === 'capacity-exceeded');
  assert.equal(hostBudget.admission.usedSlots, 2);
  await hostBudget.close(o1.dbId);
  await hostBudget.close(o2.dbId);
  assert.equal(hostBudget.admission.usedSlots, 0);

  // Slot cap = 4: 5th open rejected with capacity-exceeded!
  const hostSlots = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(607),
    wasmModules: { core: coreWasmMod },
    reqBufBytes,
    respBufBytes,
    maxSlots: 4,
    workerMemoryBudget: 128 * 1024 * 1024,
  });
  for (let i = 1; i <= 5; i++) {
    await hostSlots.create({ name: `S${i}`, tables: NOTES_SCHEMA, heapBudget: BigInt(dbHeap) });
  }
  const opened = [];
  for (let i = 1; i <= 4; i++) {
    opened.push(await hostSlots.open({ name: `S${i}` }));
  }
  assert.equal(hostSlots.admission.usedSlots, 4);
  await assert.rejects(() => hostSlots.open({ name: 'S5' }), (e) => e.code === 'capacity-exceeded');
  await assert.rejects(() => hostSlots.destroy('S5'), (e) => e.code === 'capacity-exceeded');
  for (const o of opened) await hostSlots.close(o.dbId);
  assert.equal(hostSlots.admission.usedSlots, 0);
});

/** Build a tiny genuine 29-byte Wasm module whose export `trap()` executes real `unreachable` (0x00). */
const REAL_WASM_TRAP_INSTANCE = new WebAssembly.Instance(
  new WebAssembly.Module(
    new Uint8Array([
      0x00, 0x61, 0x73, 0x6d, // magic
      0x01, 0x00, 0x00, 0x00, // version
      0x01, 0x04, 0x01, 0x60, 0x00, 0x00, // type () -> ()
      0x03, 0x02, 0x01, 0x00, // func 0
      0x07, 0x08, 0x01, 0x04, 0x74, 0x72, 0x61, 0x70, 0x00, 0x00, // export "trap"
      0x0a, 0x05, 0x01, 0x03, 0x00, 0x00, 0x0b, // code: unreachable; end
    ]),
  ),
);

await test('Real Wasm trap in Instance A: Section 9 trap drain, durability-lost, locked until drain, Instance B unaffected', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(707),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 512 * 1024,
    respBufBytes: 512 * 1024,
  });

  await host.create({ name: 'TrapA', tables: NOTES_SCHEMA, durabilityMode: 'normal' });
  await host.create({ name: 'HealthyB', tables: NOTES_SCHEMA, durabilityMode: 'full' });

  const dbA = await AlienDBMobile.open({ name: 'TrapA', host });
  const dbB = await AlienDBMobile.open({ name: 'HealthyB', host });

  // Write to A in `normal` mode WITHOUT flushing so ledger has appendedLsn (1n) > flushedLsn (0n)!
  await dbA.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'unflushed-frame', 42n] } }]);
  await dbB.write([{ kind: 'insert', tableId: 1n, row: { pk: 9n, values: [9n, 'healthy-b', 100n] } }]);

  // Attach live subscriber to A so we observe `durability-lost` BEFORE stream closes!
  const eventsA = [];
  const subIterA = dbA.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
  eventsA.push((await subIterA.next()).value);
  assert.equal(eventsA[0].type, 'initial');

  // Register a stalling in-flight storage op on A so we can prove reopen gets `locked` while draining!
  let settleInFlight;
  const inFlightP = new Promise((r) => { settleInFlight = r; });
  host.trackStorageOp(dbA.dbId, inFlightP);

  // Inject a flush failure ONLY on Instance A's active log during drain so drain MUST emit `durability-lost`!
  const intA = host.getDbInternalForTest(dbA.dbId);
  const capturedIncA = intA.incarnation;
  const trapALogPath = `${OPFS_ROOT_DIR}/${encodeDbName('TrapA')}/ed-${intA.session.edId}/${intA.activeLogName}`;
  opfs.failFlush.set(trapALogPath, domErr('IOError', 'drain flush failed'));

  // Replace adm_exec on A's live WasmBridge to execute a real `WebAssembly.RuntimeError: unreachable`!
  const realAdmExec = intA.bridge._exports.adm_exec;
  let trapArmed = true;
  intA.bridge._exports = {
    ...intA.bridge._exports,
    adm_exec(...args) {
      if (trapArmed) {
        trapArmed = false;
        REAL_WASM_TRAP_INSTANCE.exports.trap();
      }
      return realAdmExec(...args);
    },
  };

  // Queue TWO calls on A: first triggers real Wasm trap, second is pending behind it -> BOTH must get `unknown-outcome`!
  const pCall1 = dbA.get(1n, 1n);
  const pCall2 = dbA.stats();

  await assert.rejects(() => pCall1, (e) => e.code === 'unknown-outcome');
  await assert.rejects(() => pCall2, (e) => e.code === 'unknown-outcome');

  // While in-flight storage op is still pending, drain holds Web Lock & memory reservation!
  // Reopen of TrapA MUST get `locked` until drain completes!
  await assert.rejects(() => AlienDBMobile.open({ name: 'TrapA', host }), (e) => e.code === 'locked');
  assert.equal(host.admission.usedSlots, 2); // A's slot still held during drain!

  // Late storage report for retired incarnation A is dropped cleanly!
  const droppedBefore = host.droppedLateReports;
  assert.equal(host.deliverStorageReport(dbA.dbId, capturedIncA, OP.FLUSHED, [1n]), null);
  assert.equal(host.droppedLateReports, droppedBefore + 1);

  // Meanwhile Instance B stays 100% healthy and serves reads/writes!
  await dbB.write([{ kind: 'insert', tableId: 1n, row: { pk: 10n, values: [10n, 'still-alive', 200n] } }]);
  assert.deepEqual(await dbB.get(1n, 10n), { pk: 10n, values: [10n, 'still-alive', 200n] });

  // Now settle A's in-flight storage op and await drain completion!
  settleInFlight();
  await host.awaitDrain(dbA.dbId);
  opfs.failFlush.clear();

  // Verify subscriber received `durability-lost` BEFORE stream ended (`closed` reason `trapped`)!
  const evDurLost = await subIterA.next();
  assert.equal(evDurLost.done, false);
  assert.equal(evDurLost.value.type, 'durability-lost');
  assert.equal(evDurLost.value.fromLsn, 1n);
  assert.equal(evDurLost.value.toLsn, 1n);

  const evClosed = await subIterA.next();
  assert.equal(evClosed.done, false);
  assert.equal(evClosed.value.type, 'closed');
  assert.equal(evClosed.value.reason, 'trapped');
  assert.equal((await subIterA.next()).done, true);

  // Slot & Web Lock are now released (only B remains open)!
  assert.equal(host.admission.usedSlots, 1);

  // Instance A can now be reopened (opens read-only due to failed drain flush quarantine `.write-failed`)!
  const dbAReopen = await AlienDBMobile.open({ name: 'TrapA', host });
  assert.equal(dbAReopen.readOnly, true);
  assert.equal(dbAReopen.durabilityDegraded, true);
  await dbAReopen.close();

  // Also verify trap drain in `normal` mode when flush SUCCEEDS: 0 durability-lost events & frame survives crash/reopen!
  await host.create({ name: 'TrapFlushOk', tables: NOTES_SCHEMA, durabilityMode: 'normal' });
  const dbOk = await AlienDBMobile.open({ name: 'TrapFlushOk', host });
  await dbOk.write([{ kind: 'insert', tableId: 1n, row: { pk: 77n, values: [77n, 'drained-durable', 777n] } }]);
  const subIterOk = dbOk.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
  assert.equal((await subIterOk.next()).value.type, 'initial');
  const intOk = host.getDbInternalForTest(dbOk.dbId);
  intOk.bridge._exports = {
    ...intOk.bridge._exports,
    adm_exec() {
      REAL_WASM_TRAP_INSTANCE.exports.trap();
    },
  };
  await assert.rejects(() => dbOk.stats(), (e) => e.code === 'unknown-outcome');
  await host.awaitDrain(dbOk.dbId);
  const evOkEnd = await subIterOk.next();
  assert.equal(evOkEnd.value.type, 'closed');
  assert.equal(evOkEnd.value.reason, 'trapped');
  assert.equal((await subIterOk.next()).done, true);
  // Simulate sudden browser crash dropping all unflushed bytes; drained frame MUST survive!
  opfs.simulateCrashDropUnflushed();
  const dbOkReopen = await AlienDBMobile.open({ name: 'TrapFlushOk', host });
  assert.equal(dbOkReopen.readOnly, false);
  assert.deepEqual(await dbOkReopen.get(1n, 77n), { pk: 77n, values: [77n, 'drained-durable', 777n] });
  await dbOkReopen.close();

  // Also verify trap drain in `none` mode performs ZERO flushes!
  await host.create({ name: 'TrapNone', tables: NOTES_SCHEMA, durabilityMode: 'none' });
  const dbN = await AlienDBMobile.open({ name: 'TrapNone', host });
  await dbN.write([{ kind: 'insert', tableId: 1n, row: { pk: 5n, values: [5n, 'none-row', 1n] } }]);
  const intN = host.getDbInternalForTest(dbN.dbId);
  intN.bridge._exports = {
    ...intN.bridge._exports,
    adm_exec() {
      REAL_WASM_TRAP_INSTANCE.exports.trap();
    },
  };
  const flushesBeforeNoneTrap = opfs.flushCount;
  await assert.rejects(() => dbN.stats(), (e) => e.code === 'unknown-outcome');
  await host.awaitDrain(dbN.dbId);
  assert.equal(opfs.flushCount, flushesBeforeNoneTrap, 'trap drain in none mode must perform 0 flushes');

  await dbB.close();
  assert.equal(host.admission.usedSlots, 0);
});

// ===========================================================================
// 6. Fixed Exchange Buffers Across Alternating Small & Large Exchanges
// ===========================================================================

await test('Fixed 16 MiB + 4 MiB exchange buffers never leak or fragment linear memory across heap growth', () => {
  const bridge = new WasmBridge(coreWasmMod); // default full 16 MiB req + 4 MiB resp!
  try {
    assert.equal(bridge.allocCount, 2, 'must allocate exactly 2 exchange buffers once at init');
    const origReqPtr = bridge.reqPtr;
    const origRespPtr = bridge.respPtr;

    // Create DB in-memory with a 1 MiB string column limit
    const bigSchema = [
      [
        1n,
        'blobs',
        1n,
        'id',
        0n,
        0n,
        [
          [1n, 'id', 0n, false, false, 0n, false, 0n, 0n],
          [2n, 'payload', 4n, false, true, 524288n, false, 0n, 0n],
        ],
      ],
    ];
    bridge.exec(
      OP.CREATE,
      [bigSchema, 1n, BigInt(DUR_MODE_NONE), BigInt(DUR_CLASS_NONE), 16777216n, 1048576n, 1n, new Uint8Array(8).fill(3), 1n],
      { throwOnError: true },
    );

    const memAfterCreate = bridge.memoryByteLength;
    const largeBlob = new Uint8Array(256 * 1024).fill(0xab);
    const smallBlob = new Uint8Array(32).fill(0xcd);

    // Alternate small and large exchanges (growing managed heap)
    for (let i = 1; i <= 12; i++) {
      const pk = BigInt(i);
      const blob = i % 2 === 0 ? largeBlob : smallBlob;
      const wRes = bridge.exec(OP.WRITE, [[[1n, 1n, [pk, [pk, blob]]]], 67108864n], { throwOnError: true });
      bridge.exec(OP.PERSISTED, [wRes.body[0]], { throwOnError: true });
      const gRes = bridge.exec(OP.GET, [1n, pk], { throwOnError: true });
      assert.equal(gRes.body[0], true);
      assert.equal(gRes.body[1][1][1].byteLength, blob.byteLength);
    }

    // Exchange buffers were NEVER reallocated and linear memory stays bounded well below 256 MiB!
    assert.equal(bridge.allocCount, 2);
    assert.equal(bridge.reqPtr, origReqPtr);
    assert.equal(bridge.respPtr, origRespPtr);
    assert.ok(
      bridge.memoryByteLength <= memAfterCreate + 64 * 1024 * 1024,
      `unexpected linear memory growth: ${memAfterCreate} -> ${bridge.memoryByteLength}`,
    );

    // Request exceeding the 12 MiB persistent wasm32 cap is rejected BEFORE copying into Wasm!
    const oversizedReq = new Uint8Array(ADMP_WASM_TOTAL_CAP);
    assert.throws(() => bridge.execRaw(oversizedReq), (e) => e.code === 'capacity-exceeded');
  } finally {
    bridge.dispose();
  }
});

console.log(`[PASS] web_sdk_test.mjs: all ${passed} test suites passed`);
