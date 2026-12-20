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
  STATUS,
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
  admqOpValid,
  admqWasmBudget,
  admrDecode,
  admrEncode,
  admrStatusValid,
  admtDecode,
  admtEncode,
  assertI61,
  assertU60,
  crc32c,
  crc32cUpdate,
  encodeDbName,
  errorCodeFromStatus,
  findManifestSegMeta,
  hasWebCodec,
  initWebCodec,
  isAdmnStructurallyValid,
  isDurabilityValid,
  isEngineFileName,
  isLogFileName,
  isPostCreateEngineFile,
  isSegFileName,
  isValidBootId,
  isValidDbName,
  isValidEditionDir,
  isValidEditionId,
  isValidEncodedName,
  mvHeapCharge,
  parseAdmnSlotHeader,
  verifyAdrsFullStructSh,
  verifySealedInnerV1,
  webCodecMemoryBytes,
  writeU32LE,
  writeU64LE,
} from '../../ext/db_mobile/web/admp_codec.mjs';
import { WasmBridge, WasmSealBridge, profileLevelFromName } from '../../ext/db_mobile/web/wasm_bridge.mjs';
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
import {
  AlienDBMobile,
  checkPlatformSupport,
  disposeSharedWorker,
} from '../../ext/db_mobile/web/index.mjs';

const wasmDir = process.argv[2];
if (!wasmDir) {
  console.error('Usage: node tests/db_mobile/web_sdk_test.mjs <wasm-dir>');
  process.exit(2);
}

const disableCodec = process.argv.includes('--no-codec') || process.env.DBM_DISABLE_WEB_CODEC === '1';
const webCodecBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'web_codec.wasm')));
const webCodecMod = new WebAssembly.Module(webCodecBytes);
assert.equal(WebAssembly.Module.imports(webCodecMod).length, 0, 'web_codec.wasm must have 0 host imports');
if (disableCodec) {
  assert.equal(initWebCodec(null), false, 'initWebCodec(null) disables Wasm host codec');
  assert.equal(hasWebCodec(), false, 'hasWebCodec must be false in fallback mode');
} else {
  assert.equal(initWebCodec(webCodecMod), true, 'initWebCodec must succeed');
  assert.equal(hasWebCodec(), true, 'hasWebCodec must be true after initWebCodec');
}

const coreWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_core.wasm')));
const searchWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_search.wasm')));
const fullWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, 'profile_full.wasm')));
const sealWasmPath = path.join(wasmDir, 'profile_seal.wasm');
const sealWasmBytes = fs.existsSync(sealWasmPath) ? new Uint8Array(fs.readFileSync(sealWasmPath)) : null;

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
    this.stallRemove = new Map();
    this.stallSyncOpen = new Map();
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
        const stall = fsObj._matchFault(fsObj.stallRemove, full, name);
        if (stall) await stall();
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
        const stall = fsObj._matchFault(fsObj.stallSyncOpen, fullPath, fileNode.name);
        if (stall) await stall();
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

  // 2a. Creation `.stable` flush failure MUST quarantine edition in registry & `.write-failed` (§6.4)!
  opfs.failFlush.set('.stable', domErr('AbortError', 'crash flushing .stable'));
  await assert.rejects(() => host.create({ name: 'QuarCreDb', tables: NOTES_SCHEMA }), (e) => e.code === 'persist-failed');
  opfs.failFlush.clear();
  const qNameNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('QuarCreDb')}`);
  const [qEdDir] = Array.from(qNameNode.children.keys());
  const qEdId = qEdDir.slice(3);
  assert.equal(host.adapter.quarantineRegistry.has(`${encodeDbName('QuarCreDb')}/${qEdId}`), true);
  assert.equal(qNameNode.children.get(qEdDir).children.has('.write-failed'), true);
  // Writable open MUST be rejected with durability-unavailable; non-requireWritable opens read-only (durability-degraded)!
  await assert.rejects(
    () => host.open({ name: 'QuarCreDb', requireWritable: true }),
    (e) => e.code === 'durability-unavailable',
  );
  const qRo = await host.open({ name: 'QuarCreDb', requireWritable: false });
  assert.equal(qRo.readOnly, true);
  assert.equal(qRo.durabilityDegraded, true);
  await host.close(qRo.dbId);
  await host.destroy('QuarCreDb');

  // 2b. Creation `.created` flush failure also quarantines edition!
  opfs.failFlush.set('.created', domErr('IOError', 'crash flushing .created'));
  await assert.rejects(() => host.create({ name: 'QuarCreDb2', tables: NOTES_SCHEMA }), (e) => e.code === 'persist-failed');
  opfs.failFlush.clear();
  const q2NameNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('QuarCreDb2')}`);
  const [q2EdDir] = Array.from(q2NameNode.children.keys());
  assert.equal(host.adapter.quarantineRegistry.has(`${encodeDbName('QuarCreDb2')}/${q2EdDir.slice(3)}`), true);
  await host.destroy('QuarCreDb2');

  // 2c. Crash during creation on `.stable` write (NOT flush) -> unstable edition without quarantine; writable open stabilizes it!
  opfs.failWrite.set('.stable', domErr('AbortError', 'crash writing .stable'));
  await assert.rejects(() => host.create({ name: 'UnstableDb', tables: NOTES_SCHEMA }), (e) => e.code === 'persist-failed');
  opfs.failWrite.clear();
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

await test('Platform feature floor check rejects missing secure-context / OPFS sync handles / Web Locks / tail calls', async () => {
  const fullEnv = {
    isSecureContext: true,
    WebAssembly,
    FileSystemSyncAccessHandle: function MockSyncHandle() {},
    Worker: function MockWorker() {},
    navigator: { storage: { getDirectory: async () => ({}) }, locks: { request: async () => {} } },
  };
  const ok = checkPlatformSupport(fullEnv);
  assert.equal(ok.supported, true);
  assert.equal(ok.details.wasmTailCalls, true);

  // Mere Worker existence WITHOUT FileSystemSyncAccessHandle / createSyncAccessHandle MUST fail closed!
  const noSyncHandle = checkPlatformSupport({
    isSecureContext: true,
    WebAssembly,
    Worker: function MockWorker() {},
    navigator: { storage: { getDirectory: async () => ({}) }, locks: { request: async () => {} } },
  });
  assert.equal(noSyncHandle.supported, false);
  assert.ok(noSyncHandle.missing.includes('opfs-sync-access-handle'));

  // Missing isSecureContext (undefined) MUST NOT default to secure; explicit allowInsecureTestHost opts in!
  const undefSecure = checkPlatformSupport({ ...fullEnv, isSecureContext: undefined });
  assert.equal(undefSecure.supported, false);
  assert.ok(undefSecure.missing.includes('secure-context'));
  const optInTestHost = checkPlatformSupport({ ...fullEnv, isSecureContext: undefined }, { allowInsecureTestHost: true });
  assert.equal(optInTestHost.supported, true);

  const noLocks = checkPlatformSupport({ ...fullEnv, navigator: { storage: fullEnv.navigator.storage } });
  assert.equal(noLocks.supported, false);
  assert.ok(noLocks.missing.includes('web-locks'));

  const insecure = checkPlatformSupport({ ...fullEnv, isSecureContext: false });
  assert.equal(insecure.supported, false);
  assert.ok(insecure.missing.includes('secure-context'));

  await assert.rejects(
    () => AlienDBMobile.open({ name: 'X', env: { ...fullEnv, navigator: {} } }),
    (e) => e.code === 'unsupported-platform',
  );

  // Worker-side startup probe rejects missing createSyncAccessHandle with unsupported-platform BEFORE touching storage!
  const opfsNoSync = new MockOpfs();
  const hostNoSync = new AlienDBWorkerHost({
    storage: opfsNoSync.storageProvider,
    locks: opfsNoSync.locks,
    wasmModules: { core: coreWasmMod },
    workerEnv: {},
    enforceSyncHandleProbe: true,
  });
  await assert.rejects(
    () => hostNoSync.create({ name: 'NoSyncDb', tables: NOTES_SCHEMA }),
    (e) => e.code === 'unsupported-platform',
  );
  assert.equal(opfsNoSync.root.children.size, 0, 'must fail before touching storage');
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

// ===========================================================================
// 7. Adversarial Review Regression Suite (Opus + Sol Findings)
// ===========================================================================

await test('Exact errorCodeFromStatus table matches engine.aln (101..114) & step_codec.aln (901..912)', () => {
  const expectedEngine = [
    [101, 'bad-argument'],
    [102, 'schema-error'],
    [103, 'not-found'],
    [104, 'read-only'],
    [105, 'handle-poisoned'],
    [106, 'invalid-state'],
    [107, 'maintenance-required'],
    [108, 'persist-backlog'],
    [109, 'maintenance-required'],
    [110, 'storage-full'],
    [111, 'capacity-exceeded'],
    [112, 'database-corrupt'],
    [113, 'limit-exceeded'],
    [114, 'internal-error'],
  ];
  for (const [status, code] of expectedEngine) {
    assert.equal(errorCodeFromStatus(status), code, `engine status ${status}`);
  }

  const expectedStep = [
    [STATUS.BAD_REQUEST, 'bad-argument'],
    [STATUS.NOT_OPEN, 'invalid-state'],
    [STATUS.ALREADY_OPEN, 'invalid-state'],
    [STATUS.UNSUPPORTED_PROFILE, 'unsupported-profile'],
    [STATUS.DURABILITY_UNAVAILABLE, 'durability-unavailable'],
    [STATUS.SCHEMA_TOO_NEW, 'schema-too-new'],
    [STATUS.SCHEMA_OLDER, 'schema-older'],
    [STATUS.INDEX_UNAVAILABLE, 'index-unavailable'],
    [STATUS.HANDLE_POISONED, 'handle-poisoned'],
    [STATUS.UNKNOWN_OP, 'bad-argument'],
    [STATUS.DUPLICATE_KEY, 'duplicate-key'],
    [STATUS.NOT_FOUND, 'not-found'],
    [STATUS.BUSY, 'busy'],
  ];
  for (const [status, code] of expectedStep) {
    assert.equal(errorCodeFromStatus(status), code, `step status ${status}`);
  }
});

await test('WasmBridge: rlen===0n traps; bad rlen or readRc!==rlen poisons & discards instance', () => {
  // 1. rlen === 0n -> trap (unknown-outcome + details.trapped)
  const bZero = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  bZero._exports = { ...bZero._exports, adm_exec: () => 0n };
  assert.throws(
    () => bZero.exec(OP.STATS, null),
    (e) => e instanceof AlienDBError && e.code === 'unknown-outcome' && e.details?.trapped === true,
  );
  assert.equal(bZero.trapped, true);
  assert.equal(bZero.disposed, true);

  // 2. Out-of-range rlen (< 21) -> protocol-error AND poisons/discards instance
  const bShort = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  bShort._exports = { ...bShort._exports, adm_exec: () => 5n };
  assert.throws(() => bShort.exec(OP.STATS, null), (e) => e.code === 'protocol-error');
  assert.equal(bShort.poisoned, true);
  assert.equal(bShort.disposed, true);
  assert.throws(() => bShort.exec(OP.STATS, null), (e) => e.code === 'handle-poisoned');

  // 3. readRc !== rlen -> protocol-error AND poisons/discards instance
  const bMismatch = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  const realExec = bMismatch._exports.adm_exec;
  bMismatch._exports = {
    ...bMismatch._exports,
    adm_exec: (...args) => realExec(...args),
    adm_read_response: () => 22n, // disagrees with actual rlen
  };
  assert.throws(() => bMismatch.exec(OP.STATS, null), (e) => e.code === 'protocol-error');
  assert.equal(bMismatch.poisoned, true);
  assert.equal(bMismatch.disposed, true);
});

await test('Profile mismatch rejected with unsupported-profile before any storage mutation', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(801),
    wasmModules: { core: coreWasmMod, full: coreWasmMod }, // intentionally misregistered core under 'full'!
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  // create with mismatched profile -> unsupported-profile and zero storage touched!
  await assert.rejects(
    () => host.create({ name: 'ProfMis', tables: NOTES_SCHEMA, profile: 'full', wasmBytes: coreWasmBytes }),
    (e) => e.code === 'unsupported-profile',
  );
  assert.equal(opfs.root.children.size, 0);

  // Unknown profile name -> unsupported-profile
  await assert.rejects(
    () => host.create({ name: 'ProfBad', tables: NOTES_SCHEMA, profile: 'ultra' }),
    (e) => e.code === 'unsupported-profile',
  );

  // Create valid core DB, then attempt to open with profile: 'full' (misregistered core module) -> unsupported-profile!
  await host.create({ name: 'CoreOnly', tables: NOTES_SCHEMA, profile: 'core' });
  await assert.rejects(
    () => host.open({ name: 'CoreOnly', profile: 'full' }),
    (e) => e.code === 'unsupported-profile',
  );
  assert.equal(host.admission.usedSlots, 0);
});

await test('Plain append QuotaExceededError poisons handle only (does NOT quarantine) & emits 0 unhandled rejections', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(802),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  let unhandledCount = 0;
  const onUnhandled = () => { unhandledCount++; };
  process.on('unhandledRejection', onUnhandled);
  try {
    await host.create({ name: 'QuotaPlain', tables: NOTES_SCHEMA, durabilityMode: 'full' });
    const db = await AlienDBMobile.open({ name: 'QuotaPlain', host });
    const intDb = host.getDbInternalForTest(db.dbId);
    const activeLog = intDb.activeLogName;

    // Fail plain write (appendLog) with QuotaExceededError (NOT a flush failure!)
    opfs.failWrite.set(activeLog, domErr('QuotaExceededError', 'disk full on append'));
    await assert.rejects(
      () => db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'too-big', 1n] } }]),
      (e) => e.code === 'persist-failed',
    );
    opfs.failWrite.clear();

    // Handle is poisoned, but edition is NOT quarantined and has NO .write-failed!
    assert.equal(intDb.session.poisoned, true);
    assert.equal(host.adapter.quarantineRegistry.has(intDb.session.quarantineKey), false);
    const edNode = opfs.getNode(`${OPFS_ROOT_DIR}/${encodeDbName('QuotaPlain')}/ed-${intDb.session.edId}`);
    assert.equal(edNode.children.has('.write-failed'), false);

    await db.close();

    // Once space is freed, reopening writable succeeds!
    const db2 = await AlienDBMobile.open({ name: 'QuotaPlain', requireWritable: true, host });
    assert.equal(db2.readOnly, false);
    await db2.write([{ kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'after-free', 2n] } }]);
    await db2.close();

    // Flush microtasks to verify zero unhandled rejections from trackStorageOp!
    await new Promise((r) => setImmediate(r));
    assert.equal(unhandledCount, 0, 'trackStorageOp must never cause an unhandledRejection');
  } finally {
    process.off('unhandledRejection', onUnhandled);
  }
});

await test('Already-poisoned session does NOT re-flush during trap drain and emits durability-lost', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(803),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  await host.create({ name: 'PoisonDrain', tables: NOTES_SCHEMA, durabilityMode: 'normal' });
  const db = await AlienDBMobile.open({ name: 'PoisonDrain', host });
  const subIter = db.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
  assert.equal((await subIter.next()).value.type, 'initial');

  // Write lsn 1 without flushing (normal mode)
  await db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'unflushed', 1n] } }]);
  assert.equal((await subIter.next()).value.type, 'update');

  // Inject flush failure on explicit flush() -> poisons session!
  const intDb = host.getDbInternalForTest(db.dbId);
  opfs.failFlush.set(intDb.activeLogName, domErr('IOError', 'first flush failed'));
  await assert.rejects(() => db.flush(), (e) => e.code === 'persist-failed');
  // Clear fault so a naive re-flush during drain WOULD falsely succeed!
  opfs.failFlush.clear();
  assert.equal(intDb.session.poisoned, true);

  // Now trigger a Wasm trap!
  const flushesBeforeTrap = opfs.flushCount;
  intDb.bridge._exports = {
    ...intDb.bridge._exports,
    adm_exec() {
      REAL_WASM_TRAP_INSTANCE.exports.trap();
    },
  };
  await assert.rejects(() => db.stats(), (e) => e.code === 'unknown-outcome');
  await host.awaitDrain(db.dbId);

  // Drain MUST NOT have called flush() again, and MUST have emitted durability-lost for [1n..1n]!
  assert.equal(opfs.flushCount, flushesBeforeTrap, 'must not re-flush already-poisoned handle during drain');
  const evDur = await subIter.next();
  assert.equal(evDur.value.type, 'durability-lost');
  assert.equal(evDur.value.fromLsn, 1n);
  assert.equal(evDur.value.toLsn, 1n);
  const evEnd = await subIter.next();
  assert.equal(evEnd.value.type, 'closed');
  assert.equal(evEnd.value.reason, 'trapped');
});

await test('Wasm trap inside _notifyDirtySubscriptions and close() is NEVER swallowed and runs trap drain', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(804),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  // 1. Trap during OP.SUBSCRIPTION_RESULT inside write()
  await host.create({ name: 'SubTrap', tables: NOTES_SCHEMA, durabilityMode: 'full' });
  const db1 = await AlienDBMobile.open({ name: 'SubTrap', host });
  const sub1 = db1.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
  assert.equal((await sub1.next()).value.type, 'initial');

  const int1 = host.getDbInternalForTest(db1.dbId);
  const origExec1 = int1.bridge.exec.bind(int1.bridge);
  int1.bridge.exec = (op, body, opts) => {
    if (op === OP.SUBSCRIPTION_RESULT) {
      throw int1.bridge._onTrap(new WebAssembly.RuntimeError('unreachable in sub'), 'adm_exec');
    }
    return origExec1(op, body, opts);
  };

  await assert.rejects(
    () => db1.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'triggers-sub-trap', 1n] } }]),
    (e) => e.code === 'unknown-outcome',
  );
  await host.awaitDrain(db1.dbId);
  const ev1End = await sub1.next();
  assert.equal(ev1End.value.type, 'closed');
  assert.equal(ev1End.value.reason, 'trapped');
  assert.equal(host.admission.usedSlots, 0, 'trap drain must release slot after subscription trap');

  // 2. Trap during OP.MAINTAIN inside close()
  await host.create({ name: 'CloseTrap', tables: NOTES_SCHEMA, durabilityMode: 'full' });
  const db2 = await AlienDBMobile.open({ name: 'CloseTrap', host });
  const sub2 = db2.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
  assert.equal((await sub2.next()).value.type, 'initial');

  const int2 = host.getDbInternalForTest(db2.dbId);
  const origExec2 = int2.bridge.exec.bind(int2.bridge);
  int2.bridge.exec = (op, body, opts) => {
    if (op === OP.MAINTAIN) {
      throw int2.bridge._onTrap(new WebAssembly.RuntimeError('unreachable in close'), 'adm_exec');
    }
    return origExec2(op, body, opts);
  };

  await db2.close();
  const ev2End = await sub2.next();
  assert.equal(ev2End.value.type, 'closed');
  assert.equal(ev2End.value.reason, 'trapped');
  assert.equal(host.admission.usedSlots, 0, 'trap drain must release slot after close trap');
});

await test('none mode samples estimate() (never fabricates 64 MiB), bounded 512B record read, & stray subdir -> database-corrupt', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(805),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  // none mode MUST call estimate() during create, open, and write (0 flushes, 0 class probes)
  const estBefore = opfs.estimateCalls;
  await host.create({ name: 'NoneEst', tables: NOTES_SCHEMA, durabilityMode: 'none' });
  assert.ok(opfs.estimateCalls > estBefore, 'create in none mode must sample estimate()');
  const estBeforeOpen = opfs.estimateCalls;
  const db = await AlienDBMobile.open({ name: 'NoneEst', host });
  assert.ok(opfs.estimateCalls > estBeforeOpen, 'open in none mode must sample estimate()');
  host.adapter.invalidateSpaceSample();
  const estBeforeWrite = opfs.estimateCalls;
  await db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'none-est', 1n] } }]);
  assert.ok(opfs.estimateCalls > estBeforeWrite, 'write in none mode must sample estimate()');
  assert.equal(opfs.flushCount, 0);
  assert.equal(host.classProbeCount, 0);
  await db.close();

  // Bounded 512B adapter record read: a huge stray .stable file (> 512B) does not cause invalid decoding
  const enc = encodeDbName('NoneEst');
  const nameNode = opfs.getNode(`${OPFS_ROOT_DIR}/${enc}`);
  const [edDir] = Array.from(nameNode.children.keys());
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${enc}/${edDir}/.write-failed`, new Uint8Array(4096).fill(0x55));
  const roHugeWf = await host.open({ name: 'NoneEst', requireWritable: false });
  assert.equal(roHugeWf.readOnly, true, 'oversized .write-failed still quarantines without giant read');
  await host.close(roHugeWf.dbId);

  // Stray subdirectory inside edition directory during destroy -> database-corrupt!
  const edNode = nameNode.children.get(edDir);
  edNode.children.set('stray-subdir', new MockDirNode('stray-subdir'));
  await assert.rejects(() => host.destroy('NoneEst'), (e) => e.code === 'database-corrupt');
});

await test('Real stalled OPFS removeEntry/sync-handle during trap drain holds Web Lock & slot until settled', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(806),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 256 * 1024,
    respBufBytes: 256 * 1024,
  });

  await host.create({ name: 'StallOpfs', tables: NOTES_SCHEMA, durabilityMode: 'normal' });
  const db = await AlienDBMobile.open({ name: 'StallOpfs', host });
  const intDb = host.getDbInternalForTest(db.dbId);

  // Stall a real OPFS removeEntry call tracked on the session
  let releaseRemove;
  opfs.stallRemove.set('obsolete-temp.adms', () => new Promise((r) => { releaseRemove = r; }));
  opfs.putRawFile(`${OPFS_ROOT_DIR}/${encodeDbName('StallOpfs')}/ed-${intDb.session.edId}/obsolete-temp.adms`, new Uint8Array([1]));
  const removeOp = host.trackStorageOp(db.dbId, intDb.session.deleteFile('obsolete-temp.adms'));

  // Trigger a real Wasm trap while removeEntry is genuinely stalled!
  intDb.bridge._exports = {
    ...intDb.bridge._exports,
    adm_exec() {
      REAL_WASM_TRAP_INSTANCE.exports.trap();
    },
  };
  await assert.rejects(() => db.stats(), (e) => e.code === 'unknown-outcome');

  // Web Lock & slot MUST remain held while the real OPFS removeEntry is still stalled!
  await assert.rejects(() => AlienDBMobile.open({ name: 'StallOpfs', host }), (e) => e.code === 'locked');
  assert.equal(host.admission.usedSlots, 1);

  // Release the stalled OPFS removeEntry -> drain finishes, lock & slot are released!
  releaseRemove();
  await removeOp;
  await host.awaitDrain(db.dbId);
  assert.equal(host.admission.usedSlots, 0);
  const reopened = await AlienDBMobile.open({ name: 'StallOpfs', host });
  await reopened.close();
});

await test('Shared module-level Worker enforces 4-slot limit across create/open/destroy & terminates transient Workers', async () => {
  disposeSharedWorker();
  const opfs = new MockOpfs();
  let spawnedWorkers = 0;
  let terminatedWorkers = 0;

  class MockDedicatedWorker {
    constructor(_url, _opts) {
      spawnedWorkers++;
      this._terminated = false;
      this._host = new AlienDBWorkerHost({
        storage: opfs.storageProvider,
        locks: opfs.locks,
        randomBytes: makeDetRng(807 + spawnedWorkers),
        wasmModules: { core: coreWasmMod },
        reqBufBytes: 256 * 1024,
        respBufBytes: 256 * 1024,
        maxSlots: 4,
      });
      const { port1, port2 } = new MessageChannel();
      this._port1 = port1;
      this._port2 = port2;
      this._detach = this._host.attachPort(port1);
    }
    postMessage(msg) {
      this._port2.postMessage(msg);
    }
    addEventListener(type, fn) {
      this._port2.addEventListener(type, fn);
    }
    start() {
      this._port2.start();
    }
    terminate() {
      if (this._terminated) return;
      this._terminated = true;
      terminatedWorkers++;
      this._detach();
      this._port1.close();
      this._port2.close();
    }
  }

  const env = {
    isSecureContext: true,
    WebAssembly,
    FileSystemSyncAccessHandle: function MockSyncHandle() {},
    Worker: MockDedicatedWorker,
    navigator: {
      storage: { ...opfs.storageProvider, persist: async () => true },
      locks: opfs.locks,
    },
  };

  try {
    // Create 5 DBs through default shared Worker -> ONLY 1 Worker spawned!
    for (let i = 1; i <= 5; i++) {
      await AlienDBMobile.create({
        name: `Sh${i}`,
        tables: NOTES_SCHEMA,
        heapBudget: 2n * 1024n * 1024n,
        env,
      });
    }
    assert.equal(spawnedWorkers, 1, 'default create() calls must reuse ONE shared Worker');

    // Open 4 DBs -> still 1 Worker; 5th open hits shared Worker 4-slot capacity-exceeded!
    const dbs = [];
    for (let i = 1; i <= 4; i++) {
      dbs.push(await AlienDBMobile.open({ name: `Sh${i}`, env }));
    }
    assert.equal(spawnedWorkers, 1);
    assert.equal(typeof dbs[0].dbId, 'string');
    await assert.rejects(() => AlienDBMobile.open({ name: 'Sh5', env }), (e) => e.code === 'capacity-exceeded');

    for (const d of dbs) await d.close();
    await AlienDBMobile.destroy('Sh5', { env });
    assert.equal(spawnedWorkers, 1, 'open/close/destroy must all share the single default Worker');

    // Explicit dedicatedWorker: true spawns a transient Worker and terminates it on completion!
    await AlienDBMobile.create({
      name: 'TransDb',
      tables: NOTES_SCHEMA,
      heapBudget: 2n * 1024n * 1024n,
      dedicatedWorker: true,
      env,
    });
    assert.equal(spawnedWorkers, 2);
    assert.equal(terminatedWorkers, 1, 'transient create Worker must be terminated after create()');

    const tdb = await AlienDBMobile.open({ name: 'TransDb', dedicatedWorker: true, env });
    assert.equal(spawnedWorkers, 3);
    assert.equal(terminatedWorkers, 1);
    await tdb.close();
    assert.equal(terminatedWorkers, 2, 'transient open Worker must be terminated after close()');

    await AlienDBMobile.destroy('TransDb', { dedicatedWorker: true, env });
    assert.equal(spawnedWorkers, 4);
    assert.equal(terminatedWorkers, 3, 'transient destroy Worker must be terminated after destroy()');
  } finally {
    disposeSharedWorker();
    assert.equal(terminatedWorkers, 4, 'disposeSharedWorker() must terminate the shared Worker');
  }
});

// ===========================================================================
// 5. Live Wasm32 E2E: maintainCheckpoint() & Two-Replica CRDT Sync Parity
// ===========================================================================

await test('Live Wasm32 E2E: maintainCheckpoint() + close + reopen + obsolete cleanup', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(901),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  await AlienDBMobile.create({
    name: 'CkptApp',
    tables: NOTES_SCHEMA,
    durabilityMode: 'normal',
    profile: 'core',
    host,
  });

  const db = await AlienDBMobile.open({ name: 'CkptApp', profile: 'core', host });
  await db.write([
    { kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'alpha-before-ckpt', 10n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'beta-before-ckpt', 20n] } },
  ]);

  // First checkpoint writes seg-1-0.adms and publishes manifest gen+1.
  const ck1 = await db.maintainCheckpoint();
  assert.equal(ck1.checkpointId, 1n);
  assert.ok(ck1.segmentName.startsWith('seg-1-'), `expected seg-1-*, got ${ck1.segmentName}`);
  assert.equal(ck1.registerSegmentName, null);

  // Write another row and run a second checkpoint -> first row segment becomes obsolete and is deleted!
  await db.write([
    { kind: 'insert', tableId: 1n, row: { pk: 3n, values: [3n, 'gamma-after-ck1', 30n] } },
  ]);
  const ck2 = await db.maintainCheckpoint();
  assert.equal(ck2.checkpointId, 2n);
  assert.ok(ck2.obsoleteFiles.includes(ck1.segmentName), 'second checkpoint must retire first row segment');

  // Verify the retired segment file was physically removed from OPFS edition directory.
  const dbInt = host.getDbInternalForTest(db.dbId);
  const edFiles = [];
  for await (const [fname] of dbInt.session.edDir.entries()) {
    edFiles.push(fname);
  }
  assert.equal(edFiles.includes(ck1.segmentName), false, 'obsolete segment must be deleted from OPFS');
  assert.equal(edFiles.includes(ck2.segmentName), true, 'active checkpoint segment must exist in OPFS');

  await db.close();

  // Reopen in fresh Wasm instance and verify all 3 rows survived!
  const db2 = await AlienDBMobile.open({ name: 'CkptApp', profile: 'core', host });
  assert.deepEqual(await db2.get(1n, 1n), { pk: 1n, values: [1n, 'alpha-before-ckpt', 10n] });
  assert.deepEqual(await db2.get(1n, 2n), { pk: 2n, values: [2n, 'beta-before-ckpt', 20n] });
  assert.deepEqual(await db2.get(1n, 3n), { pk: 3n, values: [3n, 'gamma-after-ck1', 30n] });
  const st = await db2.stats();
  assert.ok(st.cutLsn >= 2n, `expected cutLsn >= 2 after checkpoint reopen, got ${st.cutLsn}`);
  await db2.close();
  await AlienDBMobile.destroy('CkptApp', { host });
});

await test('Live Wasm32 E2E: two-replica CRDT syncCreateGroup/syncJoin/syncPass/syncStep convergence', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(902),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  const SYNC_SCHEMA = [
    {
      id: 1n,
      name: 'tasks',
      version: 1n,
      pkColumn: 'id',
      syncGranularity: 'cell',
      columns: [
        { id: 1n, name: 'id', type: 'i64', nullable: false },
        { id: 2n, name: 'title', type: 'str', nullable: false, maxBytes: 256n },
        { id: 3n, name: 'score', type: 'i64', nullable: false },
      ],
    },
  ];

  await AlienDBMobile.create({
    name: 'SyncRepA',
    tables: SYNC_SCHEMA,
    durabilityMode: 'full',
    replicaId: 101n,
    profile: 'core',
    host,
  });
  await AlienDBMobile.create({
    name: 'SyncRepB',
    tables: SYNC_SCHEMA,
    durabilityMode: 'full',
    replicaId: 202n,
    profile: 'core',
    host,
  });

  const dbA = await AlienDBMobile.open({ name: 'SyncRepA', profile: 'core', host });
  const dbB = await AlienDBMobile.open({ name: 'SyncRepB', profile: 'core', host });

  const gA = await dbA.syncCreateGroup(888n);
  assert.equal(gA.groupId, 888n);
  assert.equal(gA.flushBeforePublish, true);

  const gB = await dbB.syncJoin(888n);
  assert.equal(gB.groupId, 888n);
  assert.equal(gB.flushBeforePublish, true);

  await dbA.write(
    [{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'web-from-A', 10n] } }],
    { physicalTimeMs: 1000n },
  );
  await dbB.write(
    [{ kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'web-from-B', 20n] } }],
    { physicalTimeMs: 1001n },
  );

  // Run full sync pass from A -> B until kind === 2n (Done).
  let stepA = await dbA.syncPass('repB', 1n, 16n);
  assert.equal(stepA.kind, 1n);
  assert.ok(stepA.wire instanceof Uint8Array && stepA.wire.length > 0);

  for (let rt = 0; rt < 16 && stepA.kind === 1n && stepA.wire; rt++) {
    const respB = await dbB.syncStep({
      role: 0n,
      peerId: 'repA',
      wire: stepA.wire,
      physicalTimeMs: BigInt(2000 + rt),
      maxRespRows: 256n,
    });
    assert.equal(respB.role, 0n);
    assert.ok(respB.responseWire instanceof Uint8Array && respB.responseWire.length > 0);

    stepA = await dbA.syncStep({
      role: 1n,
      peerId: 'repB',
      wire: respB.responseWire,
      physicalTimeMs: BigInt(2100 + rt),
      maxRespRows: 256n,
    });
    assert.equal(stepA.role, 1n);
  }
  assert.equal(stepA.kind, 2n, 'Web two-replica CRDT sync pass must converge to Done (kind=2n)');

  // Checkpoint both synced replicas (writes ADMS + ADRG register segments!), close, reopen, verify!
  const ckA = await dbA.maintainCheckpoint();
  const ckB = await dbB.maintainCheckpoint();
  assert.ok(ckA.registerSegmentName && ckA.registerSegmentName.startsWith('seg-1-2'), 'A checkpoint must write ADRG');
  assert.ok(ckB.registerSegmentName && ckB.registerSegmentName.startsWith('seg-1-2'), 'B checkpoint must write ADRG');

  await dbA.close();
  await dbB.close();

  const dbA2 = await AlienDBMobile.open({ name: 'SyncRepA', profile: 'core', host });
  const dbB2 = await AlienDBMobile.open({ name: 'SyncRepB', profile: 'core', host });
  for (const rep of [dbA2, dbB2]) {
    assert.deepEqual(await rep.get(1n, 1n), { pk: 1n, values: [1n, 'web-from-A', 10n] });
    assert.deepEqual(await rep.get(1n, 2n), { pk: 2n, values: [2n, 'web-from-B', 20n] });
  }

  // Test syncAbort on a started pass.
  const p2 = await dbA2.syncPass('repB', 2n, 8n);
  assert.equal(p2.kind, 1n);
  const ab = await dbA2.syncAbort('repB');
  assert.equal(ab.remainingPasses, 0n);

  await dbA2.close();
  await dbB2.close();
  await AlienDBMobile.destroy('SyncRepA', { host });
  await AlienDBMobile.destroy('SyncRepB', { host });
});

await test('Adversarial regression: Web protected-file delete refusal, raw maintain guard, manifest-fail keeps segment, close flush-fail rejects', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(951),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  await AlienDBMobile.create({ name: 'AdvWebDb', profile: 'core', durabilityMode: 'normal', tables: NOTES_SCHEMA, host });
  const db = await AlienDBMobile.open({ name: 'AdvWebDb', profile: 'core', host });

  // 1. Raw maintain([1n, ...]) and maintain([2n, ...]) must be rejected!
  await assert.rejects(
    () => db.maintain([1n, 1n, 1000n]),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
    'raw maintain action 1 must reject with bad-arg',
  );
  await assert.rejects(
    () => db.maintain([2n, 2n, new Uint8Array(8)]),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
    'raw maintain action 2 must reject with bad-arg',
  );

  // 2. OpfsSession.deleteFile must refuse manifest.0, manifest.1, genesis.adms, .lock, and activeLogName!
  const dbRec = host.getDbInternalForTest(db.dbId);
  assert.ok(dbRec && dbRec.session, 'worker dbRec must exist');
  for (const prot of ['manifest.0', 'manifest.1', 'genesis.adms', '.lock', '.stable', '.destroying', dbRec.activeLogName]) {
    await assert.rejects(
      () => dbRec.session.deleteFile(prot),
      (err) => err instanceof AlienDBError && err.code === 'bad-arg',
      `deleteFile must refuse protected file ${prot}`,
    );
  }

  // 3. Manifest write failure during maintainCheckpoint MUST NOT delete the newly written segment!
  await db.write(
    [{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'keep-seg', 10n] } }],
    { explicitFlush: true },
  );
  const origWriteManifest = dbRec.session.writeManifestSlot.bind(dbRec.session);
  dbRec.session.writeManifestSlot = async () => {
    throw new AlienDBError('persist-failed', 'injected ambiguous manifest failure');
  };
  await assert.rejects(
    () => db.maintainCheckpoint(),
    (err) => err instanceof AlienDBError && err.code === 'persist-failed',
    'maintainCheckpoint must reject on manifest failure',
  );
  dbRec.session.writeManifestSlot = origWriteManifest;
  const filesAfterManifestFail = await dbRec.session.listEngineFiles();
  assert.ok(
    filesAfterManifestFail.some((f) => /^seg-[0-9]+-[0-9]+\.adms$/.test(f)),
    `newly written checkpoint segment must NOT be deleted on ambiguous manifest failure (files=${filesAfterManifestFail.join(',')})`,
  );
  await db.close();
  await AlienDBMobile.destroy('AdvWebDb', { host });

  // 4. Close-time flush failure in normal mode must emit durability-lost AND reject close() with durability-lost!
  await AlienDBMobile.create({ name: 'AdvCloseFailDb', profile: 'core', durabilityMode: 'normal', tables: NOTES_SCHEMA, host });
  const db2 = await AlienDBMobile.open({ name: 'AdvCloseFailDb', profile: 'core', host });
  const sub = db2.subscribe({ targetTableIds: [1n], query: { tableId: 1n } });
  const receivedEvents = [];
  const subPump = (async () => {
    for await (const ev of sub) {
      receivedEvents.push(ev);
    }
  })();

  await db2.write([{ kind: 'insert', tableId: 1n, row: { pk: 7n, values: [7n, 'unflushed-normal', 77n] } }]);
  const db2Rec = host.getDbInternalForTest(db2.dbId);
  const origFlushFile = db2Rec.session.flushFile.bind(db2Rec.session);
  db2Rec.session.flushFile = async () => {
    throw new AlienDBError('persist-failed', 'injected close flush failure');
  };
  await assert.rejects(
    () => db2.close(),
    (err) => err instanceof AlienDBError && err.code === 'durability-lost',
    'close() must reject with durability-lost on close-time flush failure',
  );
  db2Rec.session.flushFile = origFlushFile;
  await subPump;
  assert.ok(
    receivedEvents.some((ev) => ev.type === 'durability-lost'),
    'close-time flush failure must emit durability-lost to live observers',
  );
  await AlienDBMobile.destroy('AdvCloseFailDb', { host });
});

await test('Live Wasm32 E2E: full profile search + vector queries survive maintainCheckpoint -> close -> reopen', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(952),
    wasmModules: { full: fullWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  await AlienDBMobile.create({ name: 'FullCkptReopenDb', profile: 'full', durabilityMode: 'full', tables: NOTES_SCHEMA, host });
  const db = await AlienDBMobile.open({ name: 'FullCkptReopenDb', profile: 'full', host });

  await db.write([
    { kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'quantum vector engine', 10n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'solar wind turbine', 20n] } },
  ]);
  await db.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]);
  await db.maintain([20n, 100n, 2n, 4n, 1048576n, 1n]);
  await db.maintain([21n, 100n, 1n, [1.0, 0.0, 0.0, 0.0], 1n, 0n]);
  await db.maintain([21n, 100n, 2n, [0.0, 1.0, 0.0, 0.0], 2n, 0n]);

  // Flush & encode search (act 11 + 13) and encode vector (act 25), then maintainCheckpoint -> close -> reopen!
  await db.maintain([11n, 1n]);
  const [sGen, sNextSegId, sPairs] = await db.maintain([13n, 1n]);
  const [admvBytes] = await db.maintain([25n, 100n]);
  assert.ok(Array.isArray(sPairs) && sPairs.length === 1, 'encoded search segment pairs');
  assert.ok(admvBytes instanceof Uint8Array && admvBytes.length > 0, 'encoded ADMV vector bytes');

  const ck = await db.maintainCheckpoint();
  assert.ok(ck.segmentName && ck.segmentName.startsWith('seg-1-'), `full checkpoint wrote ADMS segment, got ${ck.segmentName}`);
  await db.close();

  const db2 = await AlienDBMobile.open({ name: 'FullCkptReopenDb', profile: 'full', host });
  assert.deepEqual(await db2.get(1n, 1n), { pk: 1n, values: [1n, 'quantum vector engine', 10n] });

  // Restore search & vector sidecars and execute LIVE search + vectorSearch!
  await db2.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]);
  await db2.maintain([14n, 1n, sGen, sNextSegId, sPairs]);
  await db2.maintain([26n, 100n, 1048576n, admvBytes, 1n]);

  const sRes = await db2.search({ tableId: 1n, query: 'quant', k: 5n, allPrefix: true });
  assert.equal(sRes.hits.length, 1);
  assert.equal(sRes.hits[0].pk, 1n);

  const vHits = await db2.vectorSearch({
    structId: 100n,
    vector: [0.95, 0.05, 0.0, 0.0],
    k: 2n,
    efSearch: 16n,
    exact: true,
  });
  assert.equal(vHits.length, 2);
  assert.equal(vHits[0].pk, 1n);

  await db2.close();
  await AlienDBMobile.destroy('FullCkptReopenDb', { host });
});

await test('Close fences concurrent admissions & errorCodeFromStatus(207) == database-corrupt', async () => {
  assert.equal(errorCodeFromStatus(207), 'database-corrupt', 'QryBadPayload (207) maps to database-corrupt');
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(953),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });
  await AlienDBMobile.create({
    name: 'CloseFenceDb',
    profile: 'core',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    host,
  });
  const db = await AlienDBMobile.open({ name: 'CloseFenceDb', profile: 'core', host });

  // Pause an in-flight write's appendLog so close() queues behind it while a post-close write arrives!
  const dbEntry = host._openDbs.get(db._dbId);
  const origAppend = dbEntry.session.appendLog.bind(dbEntry.session);
  let releaseAppend;
  let appendStarted;
  const appendGate = new Promise((r) => { releaseAppend = r; });
  const appendEntered = new Promise((r) => { appendStarted = r; });
  let interceptFirst = true;
  dbEntry.session.appendLog = async (name, bytes) => {
    if (interceptFirst) {
      interceptFirst = false;
      appendStarted();
      await appendGate;
    }
    return await origAppend(name, bytes);
  };

  const preWrite = db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'pre-close', 10n] } }]);
  await appendEntered;

  // Start two concurrent closes AND a post-close write while preWrite is suspended inside appendLog!
  const closing1 = db.close();
  const closing2 = db.close();
  const postWrite = db.write([{ kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'post-close', 20n] } }]);

  // Post-close write MUST reject immediately while closing, never entering storage!
  await assert.rejects(postWrite, (err) => err instanceof AlienDBError && err.code === 'handle-poisoned');

  // Release preWrite -> preWrite succeeds cleanly, then both close() promises resolve!
  releaseAppend();
  const [preRes, c1Res, c2Res] = await Promise.allSettled([preWrite, closing1, closing2]);
  assert.equal(preRes.status, 'fulfilled', 'pre-close in-flight write completes before close teardown');
  assert.equal(c1Res.status, 'fulfilled', 'first close resolves cleanly');
  assert.equal(c2Res.status, 'fulfilled', 'concurrent shared close resolves cleanly');

  // Reopen and confirm row 1 survived while rejected row 2 never existed!
  const db2 = await AlienDBMobile.open({ name: 'CloseFenceDb', profile: 'core', host });
  assert.deepEqual(await db2.get(1n, 1n), { pk: 1n, values: [1n, 'pre-close', 10n] });
  assert.equal(await db2.get(1n, 2n), null);
  await db2.close();
  await AlienDBMobile.destroy('CloseFenceDb', { host });
});

await test('ADME v1 Seal E2E: lazy-load, create/write/flush/checkpoint/reopen, wrong-key, crash-recovery & sync', async () => {
  assert.ok(sealWasmBytes instanceof Uint8Array && sealWasmBytes.byteLength > 0, 'profile_seal.wasm must be built');
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(997),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  // Verify profile_seal.wasm is NOT loaded when seal option is absent.
  assert.equal(host._compiledModules.has('seal'), false, 'seal wasm must not be preloaded');

  const mkKey = (seed) => {
    const b = new Uint8Array(32);
    for (let i = 0; i < 32; i++) b[i] = (seed + i) & 0xff;
    return b;
  };
  const dbId = mkKey(17);
  const dekAtRest = mkKey(65);
  const dekSync = mkKey(129);
  const wrongKey = mkKey(201);
  const sealCfg = { dbId, dekAtRest, groupId: 42n, dekSync };

  // 1. Sealed create -> write -> flush -> checkpoint -> close -> reopen -> verify exact row parity.
  await AlienDBMobile.create({
    name: 'SealedWebDb',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    profile: 'core',
    seal: sealCfg,
    sealWasmBytes,
    host,
  });
  assert.equal(host._compiledModules.has('seal'), true, 'seal wasm lazy-loaded on sealed create');

  const db = await AlienDBMobile.open({
    name: 'SealedWebDb',
    profile: 'core',
    requireWritable: true,
    seal: sealCfg,
    host,
  });

  await db.write([
    { kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'sealed-alpha', 100n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'sealed-beta', 200n] } },
  ], { flush: true });
  await db.maintainCheckpoint();
  await db.write([
    { kind: 'insert', tableId: 1n, row: { pk: 3n, values: [3n, 'post-ckpt-gamma', 300n] } },
  ], { flush: true });

  // 2. Sealed ADMC sync envelope round-trip + tamper & direction separation rejection.
  const mkDummyAdmc = (kind, gid) => {
    const buf = new Uint8Array(68);
    buf.set([0x41, 0x44, 0x4d, 0x43, 1, kind, 0, 0], 0); // "ADMC", v=1, kind
    const dv = new DataView(buf.buffer);
    dv.setBigUint64(8, gid, true);
    for (let i = 0; i < 32; i++) buf[16 + i] = 0x30 + (i % 10);
    dv.setBigUint64(48, 1n, true);
    dv.setBigUint64(56, 1n, true);
    dv.setUint32(64, crc32c(buf.subarray(0, 64)), true);
    return buf;
  };
  const reqAdmc = mkDummyAdmc(1, 42n);
  const respAdmc = mkDummyAdmc(2, 42n);
  const sealedReq = await db.syncSeal(1, reqAdmc);
  const sealedResp = await db.syncSeal(2, respAdmc);
  assert.deepEqual(await db.syncOpen(1, sealedReq), reqAdmc, 'sealed ADMC SyncReq round-trip');
  assert.deepEqual(await db.syncOpen(2, sealedResp), respAdmc, 'sealed ADMC SyncResp round-trip');
  // Direction separation: opening Req as Resp must fail closed!
  await assert.rejects(
    db.syncOpen(2, sealedReq),
    (err) => err instanceof AlienDBError && (err.code === 'auth-failed' || err.code === 'database-corrupt'),
  );
  // Tampered ciphertext must fail closed!
  const tamperedReq = sealedReq.slice();
  tamperedReq[tamperedReq.byteLength - 1] ^= 0xff;
  await assert.rejects(
    db.syncOpen(1, tamperedReq),
    (err) => err instanceof AlienDBError && err.code === 'auth-failed',
  );

  await db.close();

  // 3. Snapshot all MockOpfs bytes BEFORE rejected opens to prove byte-for-byte zero mutation!
  const snapshotOpfs = (node, prefix = '') => {
    const out = [];
    for (const [k, child] of node.children.entries()) {
      const p = prefix ? `${prefix}/${k}` : k;
      if (child.kind === 'directory') {
        out.push(...snapshotOpfs(child, p));
      } else {
        out.push(`${p}:p${child.pending.byteLength}:${crc32c(child.pending)}:d${child.durable.byteLength}:${crc32c(child.durable)}`);
      }
    }
    return out.sort();
  };
  const snapBefore = snapshotOpfs(opfs.root);

  // Unsealed open of sealed DB MUST fail closed with 'unsupported-profile' (zero mutation!).
  await assert.rejects(
    AlienDBMobile.open({ name: 'SealedWebDb', profile: 'core', host }),
    (err) => err instanceof AlienDBError && err.code === 'unsupported-profile',
  );

  // 4. Wrong-key open MUST fail closed with 'auth-failed' (zero manifest mutation!).
  await assert.rejects(
    AlienDBMobile.open({
      name: 'SealedWebDb',
      profile: 'core',
      seal: { dbId, dekAtRest: wrongKey },
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'auth-failed',
  );

  // All-zero key MUST fail closed with 'wrong-key'.
  await assert.rejects(
    AlienDBMobile.open({
      name: 'SealedWebDb',
      profile: 'core',
      seal: { dbId, dekAtRest: new Uint8Array(32) },
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'wrong-key',
  );

  // Out-of-range minGeneration (-1n and 2n**64n) MUST fail closed with 'bad-argument'.
  await assert.rejects(
    AlienDBMobile.open({
      name: 'SealedWebDb',
      profile: 'core',
      seal: { ...sealCfg, minGeneration: -1n },
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'bad-argument',
  );
  await assert.rejects(
    AlienDBMobile.open({
      name: 'SealedWebDb',
      profile: 'core',
      seal: { ...sealCfg, minGeneration: 1n << 64n },
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'bad-argument',
  );

  // Verify byte-for-byte storage directory parity after all rejected opens!
  const snapAfter = snapshotOpfs(opfs.root);
  assert.deepEqual(snapAfter, snapBefore, 'rejected opens must not mutate a single byte of storage');

  // 5. Reopen with correct key and verify exact row parity + authenticated manifestGeneration!
  const db2 = await AlienDBMobile.open({
    name: 'SealedWebDb',
    profile: 'core',
    requireWritable: true,
    seal: sealCfg,
    host,
  });
  assert.ok(db2.manifestGeneration >= 3n, `expected manifestGeneration >= 3n, got ${db2.manifestGeneration}`);
  assert.deepEqual(await db2.get(1n, 1n), { pk: 1n, values: [1n, 'sealed-alpha', 100n] });
  assert.deepEqual(await db2.get(1n, 2n), { pk: 2n, values: [2n, 'sealed-beta', 200n] });
  assert.deepEqual(await db2.get(1n, 3n), { pk: 3n, values: [3n, 'post-ckpt-gamma', 300n] });

  // 6. Sealed crash-recovery test: write row 4, append torn/corrupted tail bytes to active log, reopen -> row 4 survives!
  await db2.write([
    { kind: 'insert', tableId: 1n, row: { pk: 4n, values: [4n, 'before-crash', 400n] } },
  ], { flush: true });
  const db2Rec = host._openDbs.get(db2._dbId);
  const activeLog = db2Rec.activeLogName;
  await db2Rec.session.appendLog(activeLog, new Uint8Array([0xde, 0xad, 0xbe, 0xef, 0x01, 0x02]));
  const genBeforeReopen = db2.manifestGeneration;
  await db2.close();

  // minGeneration rollback floor above current generation MUST fail closed with 'auth-failed'!
  await assert.rejects(
    AlienDBMobile.open({
      name: 'SealedWebDb',
      profile: 'core',
      seal: { ...sealCfg, minGeneration: genBeforeReopen + 10n },
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'auth-failed',
  );

  const db3 = await AlienDBMobile.open({
    name: 'SealedWebDb',
    profile: 'core',
    requireWritable: true,
    seal: { ...sealCfg, minGeneration: genBeforeReopen },
    host,
  });
  assert.deepEqual(await db3.get(1n, 1n), { pk: 1n, values: [1n, 'sealed-alpha', 100n] });
  assert.deepEqual(await db3.get(1n, 3n), { pk: 3n, values: [3n, 'post-ckpt-gamma', 300n] });
  assert.deepEqual(await db3.get(1n, 4n), { pk: 4n, values: [4n, 'before-crash', 400n] });
  await db3.close();
  await AlienDBMobile.destroy('SealedWebDb', { host });

  // 7. openSealed against an unsealed plaintext DB MUST fail closed!
  await AlienDBMobile.create({
    name: 'PlainWebDb',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    profile: 'core',
    host,
  });
  await assert.rejects(
    AlienDBMobile.open({ name: 'PlainWebDb', profile: 'core', seal: sealCfg, host }),
    (err) => err instanceof AlienDBError && (err.code === 'database-corrupt' || err.code === 'unsupported-profile' || err.code === 'auth-failed'),
  );
  await AlienDBMobile.destroy('PlainWebDb', { host });
});

await test('ADME v1 Seal E2E: two-replica bidirectional sealed sync & plaintext downgrade rejection', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(998),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  const SYNC_SCHEMA = [
    {
      id: 1n,
      name: 'tasks',
      version: 1n,
      pkColumn: 'id',
      syncGranularity: 'cell',
      columns: [
        { id: 1n, name: 'id', type: 'i64', nullable: false },
        { id: 2n, name: 'title', type: 'str', nullable: false, maxBytes: 256n },
        { id: 3n, name: 'score', type: 'i64', nullable: false },
      ],
    },
  ];
  const mkKey = (seed) => {
    const b = new Uint8Array(32);
    for (let i = 0; i < 32; i++) b[i] = (seed + i * 3) & 0xff;
    return b;
  };
  const sharedSyncKey = mkKey(77);
  const sealA = { dbId: mkKey(11), dekAtRest: mkKey(22), groupId: 777n, dekSync: sharedSyncKey };
  const sealB = { dbId: mkKey(33), dekAtRest: mkKey(44), groupId: 777n, dekSync: sharedSyncKey };

  await AlienDBMobile.create({
    name: 'SealedSyncA',
    tables: SYNC_SCHEMA,
    durabilityMode: 'full',
    replicaId: 101n,
    profile: 'core',
    seal: sealA,
    sealWasmBytes,
    host,
  });
  await AlienDBMobile.create({
    name: 'SealedSyncB',
    tables: SYNC_SCHEMA,
    durabilityMode: 'full',
    replicaId: 202n,
    profile: 'core',
    seal: sealB,
    host,
  });

  const dbA = await AlienDBMobile.open({ name: 'SealedSyncA', profile: 'core', seal: sealA, host });
  const dbB = await AlienDBMobile.open({ name: 'SealedSyncB', profile: 'core', seal: sealB, host });

  await dbA.syncCreateGroup(777n);
  await dbB.syncJoin(777n);
  await dbA.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'sealed-A', 10n] } }], { physicalTimeMs: 1000n });
  await dbB.write([{ kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'sealed-B', 20n] } }], { physicalTimeMs: 1001n });

  let stepA = await dbA.syncPass('repB', 1n, 16n);
  assert.equal(stepA.kind, 1n);
  assert.ok(stepA.wire instanceof Uint8Array && stepA.wire.length > 4);
  // Outgoing wire from sealed syncPass MUST be ADME ciphertext ("ADME"), never plaintext ("ADMC")!
  assert.equal(new TextDecoder().decode(stepA.wire.subarray(0, 4)), 'ADME', 'sealed syncPass must emit ADME envelope');

  // Plaintext downgrade via sealed: false MUST fail closed with 'unsupported-profile'!
  await assert.rejects(
    dbB.syncStep({ role: 0n, peerId: 'repA', wire: stepA.wire, sealed: false }),
    (err) => err instanceof AlienDBError && err.code === 'unsupported-profile',
  );

  // Bidirectional convergence with automatic direction inference from role!
  for (let rt = 0; rt < 16 && stepA.kind === 1n && stepA.wire; rt++) {
    const respB = await dbB.syncStep({
      role: 0n,
      peerId: 'repA',
      wire: stepA.wire,
      physicalTimeMs: BigInt(2000 + rt),
      maxRespRows: 256n,
    });
    assert.equal(respB.role, 0n);
    assert.ok(respB.responseWire instanceof Uint8Array && respB.responseWire.length > 4);
    assert.equal(new TextDecoder().decode(respB.responseWire.subarray(0, 4)), 'ADME');

    stepA = await dbA.syncStep({
      role: 1n,
      peerId: 'repB',
      wire: respB.responseWire,
      physicalTimeMs: BigInt(2100 + rt),
      maxRespRows: 256n,
    });
    assert.equal(stepA.role, 1n);
  }
  assert.equal(stepA.kind, 2n, 'sealed two-replica CRDT sync must converge to Done (kind=2n)');
  assert.deepEqual(await dbA.get(1n, 2n), { pk: 2n, values: [2n, 'sealed-B', 20n] });
  assert.deepEqual(await dbB.get(1n, 1n), { pk: 1n, values: [1n, 'sealed-A', 10n] });

  const ckA = await dbA.maintainCheckpoint();
  assert.ok(ckA.manifestGeneration >= 3n);
  await dbA.close();
  await dbB.close();
  await AlienDBMobile.destroy('SealedSyncA', { host });
  await AlienDBMobile.destroy('SealedSyncB', { host });
});

await test('ADME v1 Seal E2E: trap-drain seal teardown & large (> 4 MiB) sealed log reopen', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(999),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 8 * 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });
  const BIG_SCHEMA = [
    {
      id: 1n,
      name: 'blobs',
      version: 1n,
      pkColumn: 'id',
      columns: [
        { id: 1n, name: 'id', type: 'i64', nullable: false },
        { id: 2n, name: 'payload', type: 'bytes', nullable: false, maxBytes: 262144n },
      ],
    },
  ];
  const mkKey = (seed) => {
    const b = new Uint8Array(32);
    for (let i = 0; i < 32; i++) b[i] = (seed + i * 5) & 0xff;
    return b;
  };
  const sealCfg = { dbId: mkKey(51), dekAtRest: mkKey(61) };

  await AlienDBMobile.create({
    name: 'SealedBigDb',
    tables: BIG_SCHEMA,
    durabilityMode: 'normal',
    heapBudget: 32n * 1024n * 1024n,
    profile: 'core',
    seal: sealCfg,
    sealWasmBytes,
    host,
  });

  // 1. Write > 4 MiB of sealed log frames (45 rows x 100 KiB = ~4.5 MiB) -> close -> reopen -> verify!
  const db = await AlienDBMobile.open({
    name: 'SealedBigDb',
    profile: 'core',
    requireWritable: true,
    seal: sealCfg,
    host,
  });
  const chunk = new Uint8Array(100 * 1024);
  for (let i = 0; i < chunk.byteLength; i++) chunk[i] = (i * 13 + 7) & 0xff;
  for (let r = 1; r <= 45; r++) {
    chunk[0] = r & 0xff;
    await db.write([{ kind: 'insert', tableId: 1n, row: { pk: BigInt(r), values: [BigInt(r), chunk] } }]);
  }
  await db.flush();
  const dbRecBeforeClose = host.getDbInternalForTest(db._dbId);
  assert.ok(dbRecBeforeClose.activeLogOffset > 4n * 1024n * 1024n, `expected > 4 MiB sealed log, got ${dbRecBeforeClose.activeLogOffset}`);
  await db.close();

  const db2 = await AlienDBMobile.open({
    name: 'SealedBigDb',
    profile: 'core',
    requireWritable: true,
    seal: sealCfg,
    host,
  });
  const r1 = await db2.get(1n, 1n);
  const r45 = await db2.get(1n, 45n);
  assert.equal(r1.values[1].byteLength, 100 * 1024);
  assert.equal(r1.values[1][0], 1);
  assert.equal(r45.values[1].byteLength, 100 * 1024);
  assert.equal(r45.values[1][0], 45);

  // 2. Trap-drain seal teardown: trigger a WasmSealBridge trap and confirm full seal cleanup!
  const rec = host.getDbInternalForTest(db2._dbId);
  const savedSaltRef = rec.activeLogSalt;
  assert.ok(savedSaltRef.some((b) => b !== 0), 'activeLogSalt must be non-zero before trap');
  // Inject a trap into sealBridge.sealLogFrame via a shallow copy of its exports object.
  rec.sealBridge._exports = {
    ...rec.sealBridge._exports,
    adm_seal_log_frame_seal: () => {
      throw new WebAssembly.RuntimeError('synthetic seal trap');
    },
  };
  await assert.rejects(
    db2.write([{ kind: 'insert', tableId: 1n, row: { pk: 46n, values: [46n, new Uint8Array([1, 2, 3])] } }]),
    (err) => err instanceof AlienDBError && err.code === 'handle-poisoned' && Boolean(err.details?.trapped),
  );
  await host.awaitDrain(db2._dbId);
  assert.equal(rec.sealBridge, null, 'trap drain must dispose sealBridge');
  assert.equal(rec.sealKr, 0n, 'trap drain must clear sealKr');
  assert.equal(rec.sealLogs.length, 0, 'trap drain must clear sealLogs');
  assert.equal(savedSaltRef.every((b) => b === 0), true, 'trap drain must zero activeLogSalt');
  assert.equal(host.openDbCount, 0, 'trap drain must release DB slot');

  await AlienDBMobile.destroy('SealedBigDb', { host });
});

await test('R2 Web SDK: AbortSignal cancellation, queue saturation, stale token & multi-chunk writeFileChunk', async () => {
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(977),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });
  await AlienDBMobile.create({
    name: 'R2WebCancelDb',
    durabilityMode: 'full',
    tables: NOTES_SCHEMA,
    profile: 'core',
    host,
  });
  const db = await AlienDBMobile.open({
    name: 'R2WebCancelDb',
    profile: 'core',
    requireWritable: true,
    host,
  });

  // 1. Already-aborted AbortSignal rejects locally BEFORE posting RPC or entering queue (zero attempt-ID consumption).
  const preAborted = new AbortController();
  preAborted.abort();
  const dbRec = host.getDbInternalForTest(db._dbId);
  const ckptIdBefore = dbRec.nextCkptId ?? 1n;
  await assert.rejects(
    db.maintainCheckpoint({ signal: preAborted.signal }),
    (err) => err instanceof AlienDBError && err.code === 'aborted',
  );
  assert.equal(dbRec.nextCkptId ?? 1n, ckptIdBefore, 'already-aborted signal must not consume checkpoint attempt ID');

  // 2. Queue-saturation cancellation: enqueue a write + 5 queued checkpoints, abort all 5 before queue drains.
  await db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'r2-web-row', 10n] } }]);
  const blocker = db.write([{ kind: 'insert', tableId: 1n, row: { pk: 2n, values: [2n, 'r2-web-row-2', 20n] } }]);
  const ctrls = [];
  const ckPromises = [];
  for (let i = 0; i < 5; i++) {
    const ac = new AbortController();
    ctrls.push(ac);
    ckPromises.push(db.maintainCheckpoint({ signal: ac.signal }));
  }
  for (const ac of ctrls) ac.abort();
  await blocker;
  for (const p of ckPromises) {
    await assert.rejects(p, (err) => err instanceof AlienDBError && err.code === 'aborted');
  }

  // 3. Stale/unmatched cancelToken is ignored and does not cancel a subsequent healthy checkpoint!
  assert.equal(host.cancelCheckpoint(db._dbId, 999999), false, 'unmatched cancelToken must return false');
  const ckOk = await db.maintainCheckpoint();
  assert.ok(ckOk && ckOk.checkpointId >= 1n, 'subsequent healthy checkpoint succeeds after cancellations');

  // 4. Offset-aware multi-chunk writeFileChunk + _readFileChunk verification on OPFS session!
  const c1 = new Uint8Array(4096);
  const c2 = new Uint8Array(2048);
  c1.fill(0x41);
  c2.fill(0x42);
  const edDir = dbRec.session.edDir;
  await dbRec.session.writeFileChunk('seg-77-0.adms', 0, c1);
  const sz2 = await dbRec.session.writeFileChunk('seg-77-0.adms', 4096, c2);
  assert.equal(sz2, 6144, 'writeFileChunk must accumulate size without truncating on off > 0');
  await db.close();
  const rd1 = await host.adapter._readFileChunk(edDir, 'seg-77-0.adms', 0, 4096);
  const rd2 = await host.adapter._readFileChunk(edDir, 'seg-77-0.adms', 4096, 4096);
  assert.equal(rd1.kind, 'ok');
  assert.equal(rd1.bytes.length, 4096);
  assert.equal(rd1.bytes[0], 0x41);
  assert.equal(rd2.kind, 'ok');
  assert.equal(rd2.bytes.length, 2048);
  assert.equal(rd2.bytes[0], 0x42);
  assert.equal(rd2.done, true);

  await AlienDBMobile.destroy('R2WebCancelDb', { host });
});

await test('R2 Web SDK: admp_codec opcode gate (9,10,71,72) & E2E open({ searchDefs }) via OP-OPEN-DEFS', async () => {
  // 1. Verify encode + decode accept R2 opcodes 9, 10, 71, 72 and reject out-of-range 11, 73.
  for (const op of [OP.LOAD_CHUNK, OP.OPEN_DEFS, OP.CHECKPOINT_READ_CHUNK, OP.CHECKPOINT_ATTACH_EXT]) {
    const enc = admqEncode(op, [1n]);
    const dec = admqDecode(enc);
    assert.equal(dec.code, op);
    assert.deepEqual(dec.body, [1n]);
  }
  assert.throws(
    () => admqEncode(11, null),
    (err) => err instanceof AlienDBError && err.code === 'protocol-error',
  );
  assert.throws(
    () => admqEncode(73, null),
    (err) => err instanceof AlienDBError && err.code === 'protocol-error',
  );

  // 2. Verify golden 90-byte OP-OPEN-DEFS body matching Swift/Kotlin/Alien encoders byte-for-byte.
  const openDefsMsg = admqEncode(OP.OPEN_DEFS, [
    [1n, 2n, [[1n, 2.5], [3n, 1.0]], true, 4n, true],
  ]);
  const openDefsBody = openDefsMsg.slice(16, openDefsMsg.byteLength - 4);
  const expectedGolden = new Uint8Array([
    7, 1, 0, 0, 0,
    7, 6, 0, 0, 0,
    3, 1, 0, 0, 0, 0, 0, 0, 0,
    3, 2, 0, 0, 0, 0, 0, 0, 0,
    7, 2, 0, 0, 0,
    7, 2, 0, 0, 0,
    3, 1, 0, 0, 0, 0, 0, 0, 0,
    4, 0, 0, 0, 0, 0, 0, 4, 64,
    7, 2, 0, 0, 0,
    3, 3, 0, 0, 0, 0, 0, 0, 0,
    4, 0, 0, 0, 0, 0, 0, 240, 63,
    2,
    3, 4, 0, 0, 0, 0, 0, 0, 0,
    2,
  ]);
  assert.equal(openDefsBody.byteLength, 90);
  assert.deepEqual(openDefsBody, expectedGolden);

  // 3. Real E2E Web SDK open({ searchDefs }) through admp_codec.mjs + searchWasmMod!
  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(988),
    wasmModules: { search: searchWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });
  await AlienDBMobile.create({
    name: 'OpenDefsWebDb',
    tables: NOTES_SCHEMA,
    durabilityMode: 'full',
    profile: 'search',
    host,
  });
  const db1 = await AlienDBMobile.open({
    name: 'OpenDefsWebDb',
    profile: 'search',
    requireWritable: true,
    host,
  });
  // Register SearchDef on empty table -> checkpoint (persists STRUCT-KIND-SEARCH with cut_rows=0).
  await db1.maintain([10n, 1n, 1n, [[1n, 2.0]], false, 0n, false]);
  await db1.maintainCheckpoint();
  // Write post-cut rows into ADML log so OP-OPEN-DEFS replay populates SearchIndex automatically.
  await db1.write([
    { kind: 'insert', tableId: 1n, row: { pk: 10n, values: [10n, 'quantum physics handbook', 50n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 20n, values: [20n, 'quick brown fox recipe', 60n] } },
    { kind: 'insert', tableId: 1n, row: { pk: 30n, values: [30n, 'quantum computing primer', 70n] } },
  ]);
  await db1.flush();
  await db1.close();

  // Mismatched defVersion in searchDefs MUST fail closed during open!
  await assert.rejects(
    AlienDBMobile.open({
      name: 'OpenDefsWebDb',
      profile: 'search',
      requireWritable: true,
      searchDefs: [
        {
          tableId: 1n,
          defVersion: 2n,
          fields: [[1n, 2.0]],
          hasRank: false,
          rankCol: 0n,
          rankDesc: false,
        },
      ],
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'index-unavailable' && err.status === STATUS.INDEX_UNAVAILABLE,
  );

  // Reopen WITHOUT searchDefs -> index stays unregistered (908 index-unavailable).
  const dbNoDefs = await AlienDBMobile.open({
    name: 'OpenDefsWebDb',
    profile: 'search',
    requireWritable: true,
    host,
  });
  await assert.rejects(
    dbNoDefs.search({ tableId: 1n, query: 'quant', k: 5n, allPrefix: true }),
    (err) => err instanceof AlienDBError && err.code === 'index-unavailable' && err.status === STATUS.INDEX_UNAVAILABLE,
  );
  await dbNoDefs.close();

  // Reopen WITH matching searchDefs -> OP-OPEN-DEFS recovers SearchIndex + replays post-cut ADML rows!
  const db2 = await AlienDBMobile.open({
    name: 'OpenDefsWebDb',
    profile: 'search',
    requireWritable: true,
    searchDefs: [
      {
        tableId: 1n,
        defVersion: 1n,
        fields: [[1n, 2.0]],
        hasRank: false,
        rankCol: 0n,
        rankDesc: false,
      },
    ],
    host,
  });
  const sRes = await db2.search({ tableId: 1n, query: 'quant', k: 5n, allPrefix: true });
  assert.equal(sRes.hits.length, 2);
  const hitPks = new Set(sRes.hits.map((h) => h.pk));
  assert.equal(hitPks.has(10n), true);
  assert.equal(hitPks.has(30n), true);
  await db2.close();
  await AlienDBMobile.destroy('OpenDefsWebDb', { host });
});

await test('R2 Phase 2 Part 2 Web SDK: status map, act-30 immutable snapshot, setSegFormat, sealed guards, & OPFS readback', async () => {
  // 1. Explicit status mappings: 913 -> busy, 110 -> storage-full, 1 -> capacity-exceeded, 914 -> database-corrupt.
  assert.equal(errorCodeFromStatus(STATUS.BUSY), 'busy');
  assert.equal(errorCodeFromStatus(110), 'storage-full');
  assert.equal(errorCodeFromStatus(1), 'capacity-exceeded');
  assert.equal(errorCodeFromStatus(STATUS.CORRUPT), 'database-corrupt');
  assert.equal(STATUS.CORRUPT, 914);

  const opfs = new MockOpfs();
  const host = new AlienDBWorkerHost({
    storage: opfs.storageProvider,
    locks: opfs.locks,
    randomBytes: makeDetRng(1203),
    wasmModules: { core: coreWasmMod },
    reqBufBytes: 1024 * 1024,
    respBufBytes: 1024 * 1024,
  });

  await AlienDBMobile.create({
    name: 'R2P2WebV2Db',
    durabilityMode: 'full',
    tables: NOTES_SCHEMA,
    profile: 'core',
    host,
  });
  const db = await AlienDBMobile.open({
    name: 'R2P2WebV2Db',
    profile: 'core',
    requireWritable: true,
    host,
  });

  // 2. Raw maintain([30, ...]) & maintain([30n, ...]) blocked unconditionally with 'bad-arg'!
  await assert.rejects(
    db.maintain([30, 2, 1n << 50n]),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
  );
  await assert.rejects(
    db.maintain([30n, 2n, 1n << 50n]),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
  );

  // 3. Queued-array mutation regression: mutate caller args array to [30n, 2n, 2^50] while queued ->
  //    immutable snapshot taken BEFORE validation & enqueue ensures action 30 NEVER reaches engine!
  const blocker = db.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'row-1', 10n] } }]);
  const mutableArgs = [6n]; // benign live-begin-close action; mutate to action 30 while queued
  const pMaint = db.maintain(mutableArgs);
  mutableArgs[0] = 30n;
  mutableArgs.push(2n, 1n << 50n);
  await blocker;
  await pMaint;
  // Reopen fresh handle to verify segFormat was NOT changed and then use dedicated setSegFormat(2)!
  await db.close();

  const db2 = await AlienDBMobile.open({
    name: 'R2P2WebV2Db',
    profile: 'core',
    requireWritable: true,
    host,
  });
  const sfRes = await db2.setSegFormat(2);
  assert.equal(sfRes.segFormat, 2, 'dedicated queued setSegFormat(2) succeeds');
  const pad = 'x'.repeat(200);
  const batch = [];
  for (let i = 2; i <= 350; i++) {
    batch.push({ kind: 'insert', tableId: 1n, row: { pk: BigInt(i), values: [BigInt(i), pad, BigInt(i * 3)] } });
  }
  await db2.write(batch);

  // 4. Unsealed OPFS 64 KiB readback fault-injection (payload flip, trailer flip, trailing EOF byte) ->
  //    rejects with 'database-corrupt' and ZERO manifest generation bump!
  const genBefore = (await db2.stats()).manifestGen;
  for (const mode of ['payload', 'trailer', 'eof']) {
    host._ckptPostFlushHook = async (session, segName) => {
      const ent = await session._acquireHandle(segName, false);
      const sz = ent.handle.getSize();
      if (mode === 'payload') {
        const b = new Uint8Array(1);
        ent.handle.read(b, { at: 120 });
        b[0] ^= 1;
        ent.handle.write(b, { at: 120 });
      } else if (mode === 'trailer') {
        const b = new Uint8Array(1);
        ent.handle.read(b, { at: sz - 1 });
        b[0] ^= 1;
        ent.handle.write(b, { at: sz - 1 });
      } else {
        ent.handle.write(new Uint8Array([0x5a]), { at: sz });
      }
      ent.handle.flush();
    };
    await assert.rejects(
      db2.maintainCheckpoint(),
      (err) => err instanceof AlienDBError && err.code === 'database-corrupt',
      `OPFS readback must reject ${mode} tamper`,
    );
    host._ckptPostFlushHook = null;
    assert.equal((await db2.stats()).manifestGen, genBefore, `failed ${mode} readback must not bump manifestGen`);
  }

  // Healthy ADMS v2 checkpoint + Sol #2: writable lazy reopen -> 3 heap checkpoints -> GET, RANGE, WRITE, 4th ckpt!
  await db2.maintainCheckpoint();
  assert.equal((await db2.stats()).manifestGen, genBefore + 1n);
  await db2.close();

  const dbLazyW = await AlienDBMobile.open({
    name: 'R2P2WebV2Db',
    profile: 'core',
    requireWritable: true,
    openVerify: 'lazy-block',
    segFormat: 2,
    host,
  });
  for (let ci = 0; ci < 3; ci++) {
    await dbLazyW.maintainCheckpoint();
  }
  const got1 = await dbLazyW.get(1n, 1n);
  const got150 = await dbLazyW.get(1n, 150n);
  assert.equal(got1?.pk, 1n);
  assert.equal(got150?.pk, 150n);
  await dbLazyW.write([{ kind: 'insert', tableId: 1n, row: { pk: 901n, values: [901n, 'post-3-ckpt', 9n] } }]);
  await dbLazyW.maintainCheckpoint();
  await dbLazyW.close();

  // Sol #7 / Opus M6: CRC-consistent malformed ADRS directory MUST be rejected by Web OPFS readback!
  const dbBadDir = await AlienDBMobile.open({
    name: 'R2P2WebV2Db',
    profile: 'core',
    requireWritable: true,
    segFormat: 2,
    host,
  });
  const genBadDir = (await dbBadDir.stats()).manifestGen;
  host._ckptPostFlushHook = async (session, segName) => {
    const ent = await session._acquireHandle(segName, false);
    const sz = ent.handle.getSize();
    const buf = new Uint8Array(sz);
    ent.handle.read(buf, { at: 0 });
    const dv = new DataView(buf.buffer);
    const ver = dv.getUint32(4, true);
    const payLen = Number(dv.getBigUint64(64, true));
    if (ver === 2 && payLen >= 48) {
      const dirOff = dv.getUint32(80 + 12, true);
      dv.setUint32(80 + dirOff + 8, 999999, true); // corrupt nrows while recomputing valid CRCs!
      const b0Len = Math.min(65536, payLen);
      const nb = (payLen + 65535) >>> 16;
      const ftOff = 80 + payLen;
      const ftLen = 20 + nb * 4;
      dv.setUint32(ftOff + 16, crc32c(buf, 80, b0Len), true);
      const metaBuf = new Uint8Array(80 + ftLen - 4);
      metaBuf.set(buf.subarray(0, 80), 0);
      metaBuf.set(buf.subarray(ftOff, ftOff + ftLen - 4), 80);
      dv.setUint32(ftOff + ftLen - 4, crc32c(metaBuf, 0, metaBuf.byteLength), true);
      ent.handle.write(buf, { at: 0 });
      ent.handle.flush();
    }
  };
  await assert.rejects(
    dbBadDir.maintainCheckpoint(),
    (err) => err instanceof AlienDBError && err.code === 'database-corrupt',
    'CRC-consistent malformed ADRS directory must be rejected by OPFS readback',
  );
  host._ckptPostFlushHook = null;
  assert.equal((await dbBadDir.stats()).manifestGen, genBadDir, 'bad ADRS dir must not bump manifestGen');
  await dbBadDir.close();

  // Sol #11: Web open-end persistence failure read-only retry MUST preserve openVerify: 'lazy-block'
  // (corrupt untouched block 1 + fail open-end writeManifestSlot -> falls back to RO open & reads block 0 cleanly!).
  {
    const edDir = host.adapter._findEditionDir?.('R2P2WebV2Db');
    if (edDir) {
      let latestSeg = null;
      for (const [fn] of edDir.files) {
        if (fn.startsWith('seg-') && fn.endsWith('-0.adms') && (!latestSeg || fn > latestSeg)) {
          latestSeg = fn;
        }
      }
      if (latestSeg) {
        const f = edDir.files.get(latestSeg);
        if (f && f.data && f.data.byteLength > 80 + 70000) {
          f.data[80 + 70000] ^= 1;
          const origWriteMan = host.adapter.writeManifestSlot?.bind(host.adapter);
          let tripped = false;
          // Inject failure on open-end writeManifestSlot via session prototype if present.
          const origOpen = host.adapter.openEdition?.bind(host.adapter);
          if (origOpen) {
            host.adapter.openEdition = async (...args) => {
              const ctx = await origOpen(...args);
              const origCreateSess = ctx.createSession.bind(ctx);
              ctx.createSession = (...sargs) => {
                const sess = origCreateSess(...sargs);
                const origWm = sess.writeManifestSlot.bind(sess);
                sess.writeManifestSlot = async (...wargs) => {
                  if (!tripped) {
                    tripped = true;
                    throw new AlienDBError('io', 'injected open-end manifest write failure');
                  }
                  return await origWm(...wargs);
                };
                return sess;
              };
              return ctx;
            };
            try {
              const dbFallback = await AlienDBMobile.open({
                name: 'R2P2WebV2Db',
                profile: 'core',
                requireWritable: false,
                openVerify: 'lazy-block',
                host,
              });
              assert.equal(dbFallback.readOnly, true, 'Sol #11 open-end failure falls back to readOnly');
              const r1 = await dbFallback.get(1n, 1n);
              assert.equal(r1?.pk, 1n, 'Sol #11 RO retry preserved lazy-block and reads untouched block 0');
              await dbFallback.close();
            } finally {
              host.adapter.openEdition = origOpen;
            }
          }
          if (origWriteMan) host.adapter.writeManifestSlot = origWriteMan;
        }
      }
    }
  }

  // Sol #5: ADRG register segment post-flush tamper MUST fail checkpoint & leave manifest unchanged on Web!
  const SYNC_SCHEMA = [
    {
      id: 1n,
      name: 'sync_notes',
      version: 1n,
      pkColumn: 'id',
      syncGranularity: 'cell',
      columns: [
        { id: 1n, name: 'id', type: 'i64', nullable: false },
        { id: 2n, name: 'body', type: 'str', nullable: false, maxBytes: 256n },
      ],
    },
  ];
  await AlienDBMobile.create({
    name: 'R2P2WebAdrgDb',
    durabilityMode: 'full',
    tables: SYNC_SCHEMA,
    profile: 'core',
    host,
  });
  const dbRg = await AlienDBMobile.open({
    name: 'R2P2WebAdrgDb',
    profile: 'core',
    requireWritable: true,
    host,
  });
  await dbRg.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'sync-v1'] } }]);
  const rgGen0 = (await dbRg.stats()).manifestGen;
  host._ckptPostFlushHook = async (session, segName) => {
    if (!segName.endsWith('-2.adms')) return;
    const ent = await session._acquireHandle(segName, false);
    const b = new Uint8Array(1);
    ent.handle.read(b, { at: 85 });
    b[0] ^= 1;
    ent.handle.write(b, { at: 85 });
    ent.handle.flush();
  };
  await assert.rejects(
    dbRg.maintainCheckpoint(),
    (err) => err instanceof AlienDBError && err.code === 'database-corrupt',
    'tampered ADRG segment must fail Web checkpoint before manifest write',
  );
  host._ckptPostFlushHook = null;
  assert.equal((await dbRg.stats()).manifestGen, rgGen0, 'tampered ADRG must not bump manifestGen');
  await dbRg.maintainCheckpoint();
  assert.equal((await dbRg.stats()).manifestGen, rgGen0 + 1n);
  await dbRg.close();
  await AlienDBMobile.destroy('R2P2WebAdrgDb', { host });

  await AlienDBMobile.destroy('R2P2WebV2Db', { host });

  // 5. Sealed Web open with segFormat: 2 fails with 'bad-arg' BEFORE forwarding options;
  //    sealed setSegFormat(2) & raw maintain([30n, 2n, ...]) fail with 'bad-arg';
  //    tampered ADME v1 checkpoint readback fails closed with zero manifest bump!
  const sealCfg = {
    dbId: new Uint8Array(32).fill(0x31),
    dekAtRest: new Uint8Array(32).fill(0x52),
  };
  await AlienDBMobile.create({
    name: 'R2P2WebSealDb',
    durabilityMode: 'full',
    tables: NOTES_SCHEMA,
    profile: 'core',
    seal: sealCfg,
    sealWasmBytes,
    host,
  });
  await assert.rejects(
    AlienDBMobile.open({
      name: 'R2P2WebSealDb',
      profile: 'core',
      requireWritable: true,
      seal: sealCfg,
      sealWasmBytes,
      segFormat: 2,
      host,
    }),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
  );
  const sdb = await AlienDBMobile.open({
    name: 'R2P2WebSealDb',
    profile: 'core',
    requireWritable: true,
    seal: sealCfg,
    sealWasmBytes,
    host,
  });
  await assert.rejects(
    sdb.setSegFormat(2),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
  );
  await assert.rejects(
    sdb.maintain([30n, 2n, 1n << 50n]),
    (err) => err instanceof AlienDBError && err.code === 'bad-arg',
  );
  await sdb.write([{ kind: 'insert', tableId: 1n, row: { pk: 1n, values: [1n, 'sealed-row', 42n] } }]);
  const sGen0 = (await sdb.stats()).manifestGen;
  host._ckptPostFlushHook = async (session, segName) => {
    const ent = await session._acquireHandle(segName, false);
    const b = new Uint8Array(1);
    ent.handle.read(b, { at: 90 });
    b[0] ^= 1;
    ent.handle.write(b, { at: 90 });
    ent.handle.flush();
  };
  await assert.rejects(
    sdb.maintainCheckpoint(),
    (err) => err instanceof AlienDBError,
  );
  host._ckptPostFlushHook = null;
  assert.equal((await sdb.stats()).manifestGen, sGen0, 'tampered sealed checkpoint must not bump manifestGen');
  await sdb.maintainCheckpoint();
  assert.equal((await sdb.stats()).manifestGen, sGen0 + 1n, 'healthy sealed checkpoint passes authenticated readback');
  await sdb.close();
  await AlienDBMobile.destroy('R2P2WebSealDb', { host });

  // 6. Mandatory open-time log-limit fence checkpoint (needFence === true -> calls maintainCheckpoint, not nonexistent checkpoint!).
  await AlienDBMobile.create({
    name: 'R2P2WebFenceDb',
    durabilityMode: 'full',
    tables: NOTES_SCHEMA,
    profile: 'core',
    host,
  });
  let lastGen = 1n;
  for (let i = 1; i <= 12; i++) {
    const fdb = await AlienDBMobile.open({
      name: 'R2P2WebFenceDb',
      profile: 'core',
      requireWritable: true,
      host,
    });
    await fdb.write([{ kind: 'insert', tableId: 1n, row: { pk: BigInt(i), values: [BigInt(i), `fence-${i}`, BigInt(i)] } }]);
    lastGen = (await fdb.stats()).manifestGen;
    await fdb.close();
  }
  // 13th open sees 12 kept logs holding frames above cut=0 -> needFence=true -> auto maintainCheckpoint!
  const fencedDb = await AlienDBMobile.open({
    name: 'R2P2WebFenceDb',
    profile: 'core',
    requireWritable: true,
    host,
  });
  const fencedStats = await fencedDb.stats();
  assert.equal(fencedStats.manifestGen, lastGen + 2n, 'mandatory open-time fence advances manifestGen by open-end + checkpoint');
  assert.equal((await fencedDb.poll()).rebuildFencePending, false, 'mandatory open-time fence clears pending fence');
  await fencedDb.write([{ kind: 'insert', tableId: 1n, row: { pk: 13n, values: [13n, 'post-fence', 13n] } }]);
  const got13 = await fencedDb.get(1n, 13n);
  assert.equal(got13.values[1], 'post-fence');
  await fencedDb.close();
  await AlienDBMobile.destroy('R2P2WebFenceDb', { host });

  // 7. Leading UTF-8 BOM (U+FEFF) round-trip fidelity in admp_codec.mjs (ignoreBOM: true)
  //    + WasmSealBridge pre-allocation bounds throw AlienDBError('bad-argument'), not ReferenceError.
  const bomFrame = admrEncode(0, ['\uFEFFabc', '\uFEFF']);
  const bomDec = admrDecode(bomFrame);
  assert.equal(bomDec.body[0], '\uFEFFabc', 'admp_codec preserves leading U+FEFF BOM');
  assert.equal(bomDec.body[1], '\uFEFF', 'admp_codec preserves standalone U+FEFF BOM');
  {
    const fakeBridge = Object.create(WasmSealBridge.prototype);
    fakeBridge._checkLive = () => {};
    let err1 = null;
    try { fakeBridge.sealSync(1n, 1n, new Uint8Array(10), new Uint8Array(1)); } catch (e) { err1 = e; }
    assert.equal(err1?.code, 'bad-argument', 'sealSync bad salt throws AlienDBError(bad-argument)');
    let err2 = null;
    try { fakeBridge.openSync(1n, 1n, new Uint8Array(3670017)); } catch (e) { err2 = e; }
    assert.equal(err2?.code, 'bad-argument', 'openSync oversized envelope throws AlienDBError(bad-argument)');
  }
});

await test('Wave 1B Pure-.aln web_codec.wasm host-codec parity, bounds & security hardening', async () => {
  assert.equal(hasWebCodec(), !disableCodec, 'codec mode matches flag');
  // 1. Export validation rejects wrong Wasm module (profile_core.wasm) cleanly without clobbering _wc.
  assert.throws(() => initWebCodec(coreWasmMod), (e) => e instanceof AlienDBError && e.code === 'unsupported-platform');
  assert.equal(hasWebCodec(), !disableCodec, 'rejected wrong module must not alter active codec state');

  // 2. Bounded codec linear memory (<= 1 MiB) and chunked CRC32C parity.
  const full = new TextEncoder().encode('123456789');
  const s1 = crc32cUpdate(0, full, 0, 4);
  const s2 = crc32cUpdate(s1, full, 4, 5);
  assert.equal(s2, 0xe3069283, 'seeded chunked CRC32C matches RFC 3720');
  const big = new Uint8Array(300000);
  for (let i = 0; i < big.length; i++) big[i] = (i * 31) & 0xff;
  const cWhole = crc32c(big);
  const cHalf = crc32cUpdate(crc32cUpdate(0, big, 0, 140000), big, 140000, 160000);
  assert.equal(cWhole, cHalf, 'multi-chunk >256 KiB CRC32C matches');
  // Large (>256 KiB) ADMQ encode/decode must NOT grow codec linear memory at all.
  const memBeforeLarge = webCodecMemoryBytes();
  const largePayload = new Uint8Array(350000).fill(0x5a);
  const largeFrame = admqEncode(OP.WRITE, [largePayload]);
  assert.equal(admqDecode(largeFrame).body[0].byteLength, 350000);
  if (!disableCodec) {
    assert.equal(webCodecMemoryBytes(), memBeforeLarge, 'large >256 KiB payloads must cause 0 bytes of codec linear-memory growth');
    assert.ok(webCodecMemoryBytes() <= 2 * 1024 * 1024, `web_codec.wasm linear memory must stay bounded <= 2 MiB, got ${webCodecMemoryBytes()}`);
  }

  // 3. Strict integer range/type guards before bit-truncation / Wasm FFI.
  assert.equal(admqOpValid(2 ** 32 + 1), false);
  assert.equal(admqOpValid(1.5), false);
  assert.equal(admqOpValid('1'), false);
  assert.equal(admrStatusValid(2 ** 32), false);
  assert.equal(admrStatusValid(-1), false);
  assert.equal(isDurabilityValid(256, 0), false);
  assert.equal(isDurabilityValid(1, 257), false);
  assert.equal(isDurabilityValid(1, 1.5), false);
  assert.equal(errorCodeFromStatus(2 ** 32 + 901), 'protocol-error');
  assert.equal(errorCodeFromStatus(NaN), 'protocol-error');
  assert.throws(() => admkEncode({ mode: 257, cls: 1, heapBudget: 1n, edId: '0123456789abcdef', encName: 'a' }),
    (e) => e instanceof AlienDBError && e.code === 'bad-argument');
  assert.equal(isLogFileName('log-1.adml'), true);
  assert.equal(isLogFileName('log-0.adml'), false);
  assert.equal(isLogFileName('log-01.adml'), false);
  assert.equal(isSegFileName('seg-1-0.adms'), true);
  assert.equal(isSegFileName('seg-0-0.adms'), false);
  assert.equal(isSegFileName('seg-111111111111111111-11111111111.adms'), false, 'over-32-char seg name rejected');
  assert.equal(isValidEditionId('0123456789abcdef'), true);
  assert.equal(isValidEditionId('0123456789ABCDEF'), false);
  assert.equal(isValidEditionDir('ed-0123456789abcdef'), true);
  assert.equal(isValidEditionDir('ed-0123456789abcde'), false);
  assert.equal(isValidBootId('boot-1:2_3.a'), true);
  assert.equal(isValidBootId('unknown'), false);
  assert.equal(isValidBootId('..'), false);
  assert.equal(findManifestSegMeta(new Uint8Array(ADMN_SLOT_BYTES), 'x'.repeat(33)), null);

  // 4. mvHeapCharge exact cap & invalid inputs.
  assert.equal(mvHeapCharge([1n, 'abc', new Uint8Array(8)]), 64 + 32 + 3 * 64 + 8 + 16);
  assert.equal(mvHeapCharge(null, -1), ADMP_VALUE_CHARGE);
  assert.equal(mvHeapCharge(NaN, 1024), 1025);
  assert.equal(mvHeapCharge({}, 1024), 1025);
  assert.equal(mvHeapCharge([[[[[[[[[1n]]]]]]]]], 1024), 1025);

  // 5. Fallback non-mutating admtDecode on Node Buffer + malformed UTF-8 returns null (never throws).
  const stableRec = admtEncode({ mode: 1, cls: 1, heapBudget: 65536n, edId: '0123456789abcdef', encName: 'alpha' });
  const nodeBuf = Buffer.from(stableRec);
  const origMagic = nodeBuf.readUInt32LE(0);
  const decStable = admtDecode(nodeBuf, '0123456789abcdef', 'alpha');
  assert.equal(decStable?.heapBudget, 65536n);
  assert.equal(nodeBuf.readUInt32LE(0), origMagic, 'admtDecode must never mutate caller Buffer');
  const badUtf8 = new Uint8Array(stableRec);
  badUtf8[22] = 0xff;
  writeU32LE(badUtf8, badUtf8.byteLength - 4, crc32c(badUtf8, 0, badUtf8.byteLength - 4));
  assert.equal(admtDecode(badUtf8, '0123456789abcdef', 'alpha'), null, 'malformed UTF-8 in ADMT returns null');

  // 6. Real ADMS v1 + ADRS v2 inner structural verification (reaches Wasm & matches fallback 100%).
  // Build minimal valid 1-table 1-row ADMS v1 + ADRS v2 segment (payLen = 24 + 14 + 24 + 8 + 8 + 2 = 80B, total = 164B).
  const buildAdmsRowsV1 = (corruptFn = null) => {
    const slen = 14, dirOff = 24 + slen, rowsOff = dirOff + 24;
    const pkOff = rowsOff, offsOff = pkOff + 8, dataStart = offsOff + 8, endOff = dataStart + 2, payLen = endOff;
    const pt = new Uint8Array(84 + payLen);
    writeU32LE(pt, 0, 0x534d4441); writeU32LE(pt, 4, 1); pt[8] = 2; writeU64LE(pt, 64, BigInt(payLen));
    const p = 80;
    writeU32LE(pt, p + 0, 0x53524441); writeU32LE(pt, p + 4, 2); writeU32LE(pt, p + 8, 1);
    writeU32LE(pt, p + 12, dirOff); writeU32LE(pt, p + 16, rowsOff); writeU32LE(pt, p + 20, slen);
    writeU32LE(pt, p + 24, 0x43534441); writeU32LE(pt, p + 28, 1);
    writeU64LE(pt, p + dirOff + 0, 1n); writeU32LE(pt, p + dirOff + 8, 1);
    writeU32LE(pt, p + dirOff + 12, pkOff); writeU32LE(pt, p + dirOff + 16, offsOff); writeU32LE(pt, p + dirOff + 20, endOff);
    writeU64LE(pt, p + pkOff, 42n);
    writeU32LE(pt, p + offsOff, dataStart); writeU32LE(pt, p + offsOff + 4, endOff);
    if (corruptFn) corruptFn(pt, p, { dirOff, pkOff, offsOff, dataStart, endOff });
    const crc = crc32c(pt, 0, pt.byteLength - 4);
    writeU32LE(pt, pt.byteLength - 4, crc);
    return { pt, crc, payLen };
  };
  const goodSeg = buildAdmsRowsV1();
  assert.equal(verifySealedInnerV1(goodSeg.pt, goodSeg.pt.byteLength, goodSeg.crc, 2), true, 'valid ADMS v1 + ADRS v2 passes');
  const badSc = buildAdmsRowsV1((pt, p) => writeU32LE(pt, p + 24, 0xdeadbeef));
  assert.equal(verifySealedInnerV1(badSc.pt, badSc.pt.byteLength, badSc.crc, 2), false, 'bad ADSC magic rejected in both Wasm & fallback');
  const badOff = buildAdmsRowsV1((pt, p, m) => writeU32LE(pt, p + m.offsOff + 4, m.endOff - 1));
  assert.equal(verifySealedInnerV1(badOff.pt, badOff.pt.byteLength, badOff.crc, 2), false, 'bad row end offset rejected in both Wasm & fallback');
  const fakeSh = { read: (dst, { at }) => { dst.set(goodSeg.pt.subarray(at, at + dst.byteLength)); return dst.byteLength; } };
  assert.equal(verifyAdrsFullStructSh(fakeSh, goodSeg.payLen, new Uint8Array(65536)), true, 'verifyAdrsFullStructSh passes in both modes');

  // 7. Prototype pollution rejection & async Promise rejection on invalid SDK args.
  assert.throws(() => profileLevelFromName('toString'), (e) => e instanceof AlienDBError && e.code === 'unsupported-profile');
  const opfs2 = new MockOpfs();
  const host2 = new AlienDBWorkerHost({ storage: opfs2.storageProvider, locks: opfs2.locks, wasmModules: { core: coreWasmMod } });
  const initRes = await host2.initCodec({ codecWasmBytes: disableCodec ? undefined : webCodecMod });
  assert.equal(typeof initRes.active, 'boolean');
  await AlienDBMobile.create({ name: 'AsyncArgDb', tables: NOTES_SCHEMA, profile: 'core', host: host2 });
  const dbAsync = await AlienDBMobile.open({ name: 'AsyncArgDb', profile: 'core', requireWritable: true, host: host2 });
  const pBadGet = dbAsync.get('not-bigint', 1n);
  assert.equal(typeof pBadGet.then, 'function', 'db.get invalid arg returns rejected Promise');
  await assert.rejects(pBadGet, (e) => e instanceof AlienDBError && e.code === 'bad-argument');
  await dbAsync.close();
  await AlienDBMobile.destroy('AsyncArgDb', { host: host2 });
});

console.log(`[PASS] web_sdk_test.mjs (${disableCodec ? 'fallback' : 'wasm-codec'}): all ${passed} test suites passed`);
