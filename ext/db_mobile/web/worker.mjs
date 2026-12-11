/**
 * Dedicated Worker shell for AlienDB Mobile (Storage Design §§8, 9; Design §5.6).
 *
 * Manages:
 * - Per-Worker slot & memory admission (default 4 open slots, Stage 1 + Stage 2 reservations
 *   held through failed-open cleanup and trap drain).
 * - One WebAssembly.Instance per open database with handle incarnation fencing.
 * - Shell-owned per-log append/flush LSN ledger & complete Section 9 trap drain
 *   (unknown-outcome for pending calls, await in-flight storage ops, flush appended frames or
 *   emit durability-lost in full/normal mode, 0 flushes in none mode, end streams, close handles,
 *   drop instance, release Web Lock, release memory reservation).
 * - Can run both inside a browser Dedicated Worker (`self.onmessage`) and directly in Node/tests.
 */

import {
  ADMP_WASM_TOTAL_CAP,
  ADMQ_MAX_BYTES,
  ADMR_MAX_BYTES,
  ADMS_MAX_FILE_BYTES,
  ADMS_MIN_BYTES,
  ADMS_V2_MAX_FILE_BYTES,
  ADMS_V2_MIN_BYTES,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_CLASS_TERM,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  DUR_MODE_NORMAL,
  OP,
  PROFILE_CORE,
  PROFILE_FULL,
  PROFILE_LOCAL,
  PROFILE_SEARCH,
  assertI61,
  assertU60,
  crc32c,
  crc32cUpdate,
  durModeFromName,
  errorCodeFromStatus,
} from './admp_codec.mjs';
import { OpfsAdapter } from './opfs_adapter.mjs';
import { WasmBridge, WasmSealBridge, profileLevelFromName } from './wasm_bridge.mjs';

function isSealedManifestSlotBytes(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength !== 65536) return false;
  if (bytes[0] !== 0x41 || bytes[1] !== 0x44 || bytes[2] !== 0x4d || bytes[3] !== 0x4e) return false;
  const ver = (bytes[4] | (bytes[5] << 8) | (bytes[6] << 16) | (bytes[7] << 24)) >>> 0;
  if (ver !== 1) return false;
  const flags = bytes[18] | (bytes[19] << 8);
  // Sealed ADME v1 manifests set bit 0 AND non-zero suite bits 1..3 (0x0003); unsealed ADMS v2 uses 0x0001.
  return (flags & 1) !== 0 && (flags & 0x000e) !== 0;
}

function u16LELocal(b, off) {
  return (b[off] | (b[off + 1] << 8)) >>> 0;
}

function u32LELocal(b, off) {
  return (b[off] | (b[off + 1] << 8) | (b[off + 2] << 16) | (b[off + 3] << 24)) >>> 0;
}

function u64LELocal(b, off) {
  return BigInt(u32LELocal(b, off)) | (BigInt(u32LELocal(b, off + 4)) << 32n);
}

/** Deep-clone an Mv argument tree synchronously so caller mutations while queued can never smuggle blocked ops. */
function cloneMvSnapshot(v, depth = 0) {
  if (depth > 16) {
    throw new AlienDBError('bad-arg', 'maintain arguments exceed maximum nesting depth');
  }
  if (v === null || v === undefined || typeof v === 'boolean' || typeof v === 'bigint' ||
      typeof v === 'number' || typeof v === 'string') {
    return v;
  }
  if (v instanceof Uint8Array) {
    return new Uint8Array(v);
  }
  if (Array.isArray(v)) {
    const out = new Array(v.length);
    for (let i = 0; i < v.length; i++) {
      out[i] = cloneMvSnapshot(v[i], depth + 1);
    }
    return Object.freeze(out);
  }
  throw new AlienDBError('bad-arg', 'unsupported value type in maintain arguments');
}

/** Parse expected SegEntry length & CRC32C for segName from a 64 KiB ADMN manifest slot. */
function findManifestSegMeta(slot, segName) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== 65536) return null;
  if (slot[0] !== 0x41 || slot[1] !== 0x44 || slot[2] !== 0x4d || slot[3] !== 0x4e) return null;
  const ns = u16LELocal(slot, 88);
  const ng = u16LELocal(slot, 90);
  const enc = new TextEncoder().encode(segName);
  let off = 96 + ns * 12;
  for (let i = 0; i < ng; i++) {
    if (off + 72 > 65532) return null;
    const nlen = u16LELocal(slot, off + 4);
    if (nlen === enc.length && nlen <= 32) {
      let eq = true;
      for (let j = 0; j < nlen; j++) {
        if (slot[off + 6 + j] !== enc[j]) { eq = false; break; }
      }
      if (eq) {
        return {
          length: Number(u64LELocal(slot, off + 40)),
          crc32c: u32LELocal(slot, off + 48),
        };
      }
    }
    off += 72;
  }
  return null;
}

const I61_MIN_BIG = -(1n << 60n);

/** Decode canonical signed 61-bit LE integer from 8 bytes; returns null on non-canonical top 4 bits. */
function decodeCanonicalI61LE(buf, off) {
  const lo = u32LELocal(buf, off);
  const hi = u32LELocal(buf, off + 4);
  const top4 = (hi & 0xf0000000) >>> 0;
  if (top4 === 0) return (BigInt(hi) << 32n) | BigInt(lo);
  if (top4 === 0xf0000000) {
    const low60 = (BigInt(hi & 0x0fffffff) << 32n) | BigInt(lo);
    return I61_MIN_BIG + low60;
  }
  return null;
}

/** Full ADRS v2 structural validator over an in-memory payload Uint8Array (header, ADSC, directory, PKs, offsets). */
function verifyAdrsFullStructMem(pay, payLen) {
  if (!(pay instanceof Uint8Array) || payLen < 24 || pay.byteLength < payLen) return false;
  if (pay[0] !== 0x41 || pay[1] !== 0x44 || pay[2] !== 0x52 || pay[3] !== 0x53) return false;
  if (u32LELocal(pay, 4) !== 2) return false;
  const nt = u32LELocal(pay, 8);
  const dirOff = u32LELocal(pay, 12);
  const rowsOff = u32LELocal(pay, 16);
  const slen = u32LELocal(pay, 20);
  if (nt > 256 || slen < 14) return false;
  const expDir = 24 + slen;
  const expRows = expDir + nt * 24;
  if (dirOff !== expDir || rowsOff !== expRows || expRows > payLen) return false;
  if (pay[24] !== 0x41 || pay[25] !== 0x44 || pay[26] !== 0x53 || pay[27] !== 0x43 ||
      u32LELocal(pay, 28) !== 1) {
    return false;
  }
  let prevEnd = expRows;
  let prevTid = 0n;
  for (let i = 0; i < nt; i++) {
    const deOff = dirOff + i * 24;
    const tid = decodeCanonicalI61LE(pay, deOff);
    if (tid === null || tid <= prevTid || tid > 2147483647n) return false;
    const nrows = u32LELocal(pay, deOff + 8);
    const pkOff = u32LELocal(pay, deOff + 12);
    const offsOff = u32LELocal(pay, deOff + 16);
    const endOff = u32LELocal(pay, deOff + 20);
    if (nrows > 1000000 || pkOff !== prevEnd) return false;
    const expOffs = pkOff + nrows * 8;
    const dataStart = expOffs + (nrows + 1) * 4;
    if (offsOff !== expOffs || dataStart > endOff || endOff > payLen || endOff - dataStart < nrows * 2) return false;
    let prevPk = null;
    for (let j = 0; j < nrows; j++) {
      const pk = decodeCanonicalI61LE(pay, pkOff + j * 8);
      if (pk === null || (prevPk !== null && pk <= prevPk)) return false;
      prevPk = pk;
    }
    let prevO = u32LELocal(pay, offsOff);
    if (prevO !== dataStart) return false;
    for (let j = 1; j <= nrows; j++) {
      const oi = u32LELocal(pay, offsOff + j * 4);
      if (oi < prevO || oi > endOff) return false;
      prevO = oi;
    }
    if (prevO !== endOff) return false;
    prevTid = tid;
    prevEnd = endOff;
  }
  return prevEnd === payLen;
}

/** Bounded full ADRS v2 structural validator over a SyncAccessHandle (payload starts at file offset 80). */
function verifyAdrsFullStructSh(sh, payLen, chunkBuf) {
  if (payLen < 24) return false;
  const readExact = (off, len) => {
    const b = new Uint8Array(len);
    return sh.read(b, { at: off }) === len ? b : null;
  };
  const hdr = readExact(80, 24);
  if (!hdr || hdr[0] !== 0x41 || hdr[1] !== 0x44 || hdr[2] !== 0x52 || hdr[3] !== 0x53) return false;
  if (u32LELocal(hdr, 4) !== 2) return false;
  const nt = u32LELocal(hdr, 8);
  const dirOff = u32LELocal(hdr, 12);
  const rowsOff = u32LELocal(hdr, 16);
  const slen = u32LELocal(hdr, 20);
  if (nt > 256 || slen < 14) return false;
  const expDir = 24 + slen;
  const expRows = expDir + nt * 24;
  if (dirOff !== expDir || rowsOff !== expRows || expRows > payLen) return false;
  const scHdr = readExact(80 + 24, 8);
  if (!scHdr || scHdr[0] !== 0x41 || scHdr[1] !== 0x44 || scHdr[2] !== 0x53 || scHdr[3] !== 0x43 ||
      u32LELocal(scHdr, 4) !== 1) {
    return false;
  }
  let prevEnd = expRows;
  let prevTid = 0n;
  for (let i = 0; i < nt; i++) {
    const de = readExact(80 + dirOff + i * 24, 24);
    if (!de) return false;
    const tid = decodeCanonicalI61LE(de, 0);
    if (tid === null || tid <= prevTid || tid > 2147483647n) return false;
    const nrows = u32LELocal(de, 8);
    const pkOff = u32LELocal(de, 12);
    const offsOff = u32LELocal(de, 16);
    const endOff = u32LELocal(de, 20);
    if (nrows > 1000000 || pkOff !== prevEnd) return false;
    const expOffs = pkOff + nrows * 8;
    const dataStart = expOffs + (nrows + 1) * 4;
    if (offsOff !== expOffs || dataStart > endOff || endOff > payLen || endOff - dataStart < nrows * 2) return false;
    let prevPk = null;
    let remPks = nrows;
    let curPkOff = 80 + pkOff;
    while (remPks > 0) {
      const batch = Math.min(8192, remPks);
      const view = chunkBuf.subarray(0, batch * 8);
      if (sh.read(view, { at: curPkOff }) !== batch * 8) return false;
      for (let j = 0; j < batch; j++) {
        const pk = decodeCanonicalI61LE(view, j * 8);
        if (pk === null || (prevPk !== null && pk <= prevPk)) return false;
        prevPk = pk;
      }
      curPkOff += batch * 8;
      remPks -= batch;
    }
    let prevO = dataStart;
    let remOffs = nrows + 1;
    let curOOff = 80 + offsOff;
    let firstO = true;
    while (remOffs > 0) {
      const batch = Math.min(16384, remOffs);
      const view = chunkBuf.subarray(0, batch * 4);
      if (sh.read(view, { at: curOOff }) !== batch * 4) return false;
      for (let j = 0; j < batch; j++) {
        const oi = u32LELocal(view, j * 4);
        if (firstO) {
          if (oi !== dataStart) return false;
          firstO = false;
        } else if (oi < prevO || oi > endOff) {
          return false;
        }
        prevO = oi;
      }
      curOOff += batch * 4;
      remOffs -= batch;
    }
    if (prevO !== endOff) return false;
    prevTid = tid;
    prevEnd = endOff;
  }
  return prevEnd === payLen;
}

/** Verify inner ADMS v1 plaintext (exact length, kind, version=1, 3-way trailer, full ADRS structure for ROWS). */
function verifySealedInnerV1(pt, expLen, expCrc, expKind = 2) {
  if (!(pt instanceof Uint8Array) || pt.byteLength < ADMS_MIN_BYTES ||
      pt.byteLength > ADMS_MAX_FILE_BYTES || pt.byteLength !== expLen) {
    return false;
  }
  if (pt[0] !== 0x41 || pt[1] !== 0x44 || pt[2] !== 0x4d || pt[3] !== 0x53) return false;
  if (u32LELocal(pt, 4) !== 1 || pt[8] !== expKind || pt[9] !== 0 || pt[10] !== 0 || pt[11] !== 0) return false;
  const payLen = Number(u64LELocal(pt, 64));
  if (84 + payLen !== expLen) return false;
  const computed = crc32c(pt, 0, pt.byteLength - 4);
  const stored = u32LELocal(pt, pt.byteLength - 4);
  if (computed !== stored || computed !== (expCrc >>> 0)) return false;
  if (expKind === 2 && !verifyAdrsFullStructMem(pt.subarray(80, 80 + payLen), payLen)) return false;
  return true;
}

/** Parse and validate openVerify option ('full' | 'lazy-block' | 0 | 1 | 2) -> integer code (0, 1, 2). */
function parseOpenVerifyOpt(v) {
  if (v === undefined || v === null || v === 0) return 0;
  if (v === 'full' || v === 1) return 1;
  if (v === 'lazy-block' || v === 2) return 2;
  throw new AlienDBError('bad-arg', `invalid openVerify option: ${String(v)}`);
}

/** Parse and validate segFormat option (1 | 2 | 0 | undefined) -> integer code (0, 1, 2). */
function parseSegFormatOpt(v) {
  if (v === undefined || v === null || v === 0) return 0;
  if (v === 1 || v === 1n) return 1;
  if (v === 2 || v === 2n) return 2;
  throw new AlienDBError('bad-arg', `invalid segFormat option: ${String(v)}`);
}

function sealSegKindFromName(fname) {
  if (fname === 'genesis.adms') return 1;
  if (fname.startsWith('seg-')) return 2;
  if (fname.startsWith('reg-')) return 3;
  if (fname.startsWith('idx-')) return 4;
  if (fname.startsWith('fts-')) return 5;
  if (fname.startsWith('vec-')) return 6;
  return 0;
}

function sealSegKindFromAdms(bytes, fallback = 0) {
  if (
    bytes instanceof Uint8Array &&
    bytes.byteLength >= 9 &&
    bytes[0] === 0x41 &&
    bytes[1] === 0x44 &&
    bytes[2] === 0x4d &&
    bytes[3] === 0x53 &&
    bytes[8] >= 1 &&
    bytes[8] <= 6
  ) {
    return bytes[8];
  }
  return fallback;
}

function u32LE(buf, off) {
  return (buf[off] | (buf[off + 1] << 8) | (buf[off + 2] << 16) | (buf[off + 3] << 24)) >>> 0;
}

function u64LE(buf, off) {
  return BigInt(u32LE(buf, off)) | (BigInt(u32LE(buf, off + 4)) << 32n);
}

function parseLogSeqStr(fname) {
  const m = /^log-([1-9][0-9]*)\.adml$/.exec(fname);
  return m ? BigInt(m[1]) : 0n;
}

/** Verify OPFS FileSystemFileHandle.createSyncAccessHandle availability inside the Worker (§2). */
export function checkWorkerSyncHandleSupport(env = globalThis) {
  return Boolean(
    env?.FileSystemSyncAccessHandle !== undefined ||
      typeof env?.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function',
  );
}

export const DEFAULT_MAX_SLOTS = 4;
export const DEFAULT_WORKER_MEMORY_BUDGET = 256 * 1024 * 1024;
export const DEFAULT_DB_HEAP_BUDGET = 16 * 1024 * 1024;
export const DEFAULT_GC_HEADROOM = 1 * 1024 * 1024;
export const STATIC_QUARANTINE_OVERHEAD = 8 * 1024;
export const BOOTSTRAP_ALLOWANCE = 256 * 1024;
export const DESTROY_ALLOWANCE = 256 * 1024;
export const BASE_WASM_RUNTIME_OVERHEAD = 2 * 1024 * 1024;

function defaultRandomBytes(n) {
  const b = new Uint8Array(n);
  globalThis.crypto.getRandomValues(b);
  return b;
}

function randomU60(randomBytes) {
  const b = randomBytes(8);
  const lo = (b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24)) >>> 0;
  const hi = ((b[4] | (b[5] << 8) | (b[6] << 16) | (b[7] << 24)) & 0x0fffffff) >>> 0;
  const v = (BigInt(hi) << 32n) | BigInt(lo);
  return v === 0n ? 1n : v;
}

function colTypeTag(t) {
  if (t === 'i64') return 0n;
  if (t === 'f64') return 1n;
  if (t === 'bool') return 2n;
  if (t === 'str') return 3n;
  if (t === 'bytes') return 4n;
  throw new AlienDBError('bad-argument', `unknown column type: ${t}`);
}

function syncGranTag(g) {
  if (g === undefined || g === 'local') return 0n;
  if (g === 'cell') return 1n;
  if (g === 'row') return 2n;
  throw new AlienDBError('bad-argument', `unknown sync granularity: ${g}`);
}

function encodeTableSchema(t) {
  const cols = t.columns.map((c) => {
    const hasMaxBytes = c.maxBytes !== undefined && c.maxBytes !== null;
    const hasRange = c.min !== undefined || c.max !== undefined;
    return [
      assertI61(c.id, 'column.id'),
      c.name,
      colTypeTag(c.type),
      Boolean(c.nullable),
      hasMaxBytes,
      hasMaxBytes ? assertI61(c.maxBytes, 'column.maxBytes') : 0n,
      hasRange,
      hasRange ? assertI61(c.min ?? 0n, 'column.min') : 0n,
      hasRange ? assertI61(c.max ?? 0n, 'column.max') : 0n,
    ];
  });
  return [
    assertI61(t.id, 'table.id'),
    t.name,
    assertI61(t.version, 'table.version'),
    t.pkColumn,
    syncGranTag(t.syncGranularity),
    assertI61(t.extraLocalStructs ?? 0n, 'table.extraLocalStructs'),
    cols,
  ];
}

function encodeStructSpec(s) {
  return [
    assertI61(s.id, 'struct.id'),
    assertI61(s.defVersion, 'struct.defVersion'),
    assertI61(s.kind, 'struct.kind'),
    s.available !== false,
  ];
}

function validateScalarValue(v) {
  if (typeof v === 'bigint') return assertI61(v, 'row value');
  return v;
}

function encodeWriteOp(op) {
  if (!op || typeof op !== 'object') {
    throw new AlienDBError('bad-argument', 'write op must be an object');
  }
  const tid = assertI61(op.tableId, 'writeOp.tableId');
  if (op.kind === 'insert' || op.kind === 'upsert') {
    const pk = assertI61(op.row.pk, 'row.pk');
    const vals = op.row.values.map(validateScalarValue);
    return [op.kind === 'insert' ? 1n : 2n, tid, [pk, vals]];
  }
  if (op.kind === 'update') {
    const pk = assertI61(op.pk, 'update.pk');
    const patches = op.patches.map(([ci, val]) => [assertI61(ci, 'patch.col'), validateScalarValue(val)]);
    return [3n, tid, pk, patches];
  }
  if (op.kind === 'delete') {
    return [4n, tid, assertI61(op.pk, 'delete.pk')];
  }
  throw new AlienDBError('bad-argument', `unknown write op kind: ${op.kind}`);
}

function encodeAccessPath(acc) {
  if (!acc || acc.kind === 'scan') return [2n];
  if (acc.kind === 'pk') return [0n, assertI61(acc.pk, 'access.pk')];
  if (acc.kind === 'pk-range') return [1n, assertI61(acc.lo, 'access.lo'), assertI61(acc.hi, 'access.hi')];
  throw new AlienDBError('bad-argument', `unknown access path kind: ${acc.kind}`);
}

function encodePageSpec(page) {
  if (!page) return null;
  if (page.kind === 'all') return [0n, assertI61(page.limit, 'page.limit')];
  if (page.kind === 'pk-cursor') {
    return [1n, Boolean(page.hasAfter), assertI61(page.afterPk, 'page.afterPk'), assertI61(page.limit, 'page.limit')];
  }
  if (page.kind === 'offset') {
    return [
      2n,
      assertI61(page.handleId, 'page.handleId'),
      assertI61(page.lsn, 'page.lsn'),
      assertI61(page.offset, 'page.offset'),
      assertI61(page.limit, 'page.limit'),
    ];
  }
  throw new AlienDBError('bad-argument', `unknown page spec kind: ${page.kind}`);
}

function encodeQuerySpec(spec) {
  const tid = assertI61(spec.tableId, 'query.tableId');
  const access = encodeAccessPath(spec.access);
  const pred = spec.predicate ?? null;
  const sorts = spec.sorts
    ? spec.sorts.map((s) => [assertI61(s.col, 'sort.col'), Boolean(s.desc), Boolean(s.nullsLast)])
    : null;
  const page = encodePageSpec(spec.page);
  const proj = spec.projection ? spec.projection.map((c) => assertI61(c, 'projection.col')) : null;
  const budget = spec.budget
    ? [
        assertI61(spec.budget.maxWork, 'budget.maxWork'),
        assertI61(spec.budget.maxHeap, 'budget.maxHeap'),
        assertI61(spec.budget.maxRows, 'budget.maxRows'),
      ]
    : null;
  const aggMode = assertI61(spec.aggMode ?? 0n, 'query.aggMode');
  const out = [tid, access, pred, sorts, page, proj, budget, aggMode];
  if (aggMode === 1n) {
    out.push(spec.aggOps ?? []);
  } else if (aggMode === 2n) {
    out.push(spec.aggOps ?? []);
    out.push(assertI61(spec.groupCol, 'query.groupCol'));
  }
  return out;
}

function decodeRows(mvRows) {
  if (!Array.isArray(mvRows)) return [];
  return mvRows.map((r) => ({ pk: r[0], values: r[1] }));
}

function decodeQueryBody(body) {
  if (!Array.isArray(body)) {
    throw new AlienDBError('protocol-error', 'invalid query response body');
  }
  if (body.length === 7) {
    return {
      handleId: body[0],
      lsn: body[1],
      rows: decodeRows(body[2]),
      hasMore: body[3],
      nextPk: body[4],
      workCharged: body[5],
      heapCharged: body[6],
      rawBody: body,
    };
  }
  return {
    handleId: body[0],
    lsn: body[1],
    rows: [],
    hasMore: false,
    nextPk: 0n,
    workCharged: body[3] ?? 0n,
    heapCharged: body[4] ?? 0n,
    rawBody: body,
  };
}

function parseLogSeq(logName) {
  const m = /^log-([1-9][0-9]*)\.adml$/.exec(logName);
  return m ? BigInt(m[1]) : null;
}

/** Per-Worker slot & memory admission controller (Storage Design §8). */
export class WorkerAdmission {
  constructor({
    maxSlots = DEFAULT_MAX_SLOTS,
    workerMemoryBudget = DEFAULT_WORKER_MEMORY_BUDGET,
    staticOverhead = STATIC_QUARANTINE_OVERHEAD,
  } = {}) {
    this._maxSlots = maxSlots;
    this._totalBudget = workerMemoryBudget;
    this._staticOverhead = staticOverhead;
    this._usedSlots = 0;
    this._reservedBytes = staticOverhead;
  }

  get maxSlots() {
    return this._maxSlots;
  }

  get usedSlots() {
    return this._usedSlots;
  }

  get reservedBytes() {
    return this._reservedBytes;
  }

  get remainingBytes() {
    return Math.max(0, this._totalBudget - this._reservedBytes);
  }

  /** Reserve 1 slot + initialBytes atomically; throws capacity-exceeded on overflow. */
  reserve(initialBytes) {
    if (this._usedSlots >= this._maxSlots) {
      throw new AlienDBError(
        'capacity-exceeded',
        `worker open/lifecycle slot limit reached (${this._maxSlots})`,
      );
    }
    if (initialBytes < 0 || this._reservedBytes + initialBytes > this._totalBudget) {
      throw new AlienDBError(
        'capacity-exceeded',
        `worker memory budget exceeded (need ${initialBytes}, remaining ${this.remainingBytes})`,
      );
    }
    this._usedSlots += 1;
    this._reservedBytes += initialBytes;
    let curBytes = initialBytes;
    let released = false;
    const self = this;

    return {
      get bytes() {
        return curBytes;
      },
      get released() {
        return released;
      },
      addBytes(extra) {
        if (released) throw new AlienDBError('handle-poisoned', 'reservation already released');
        if (extra < 0 || self._reservedBytes + extra > self._totalBudget) {
          throw new AlienDBError(
            'capacity-exceeded',
            `stage 2 worker memory budget exceeded (need +${extra}, remaining ${self.remainingBytes})`,
          );
        }
        self._reservedBytes += extra;
        curBytes += extra;
      },
      release() {
        if (released) return;
        released = true;
        self._usedSlots = Math.max(0, self._usedSlots - 1);
        self._reservedBytes = Math.max(self._staticOverhead, self._reservedBytes - curBytes);
        curBytes = 0;
      },
    };
  }
}

export class AlienDBWorkerHost {
  /**
   * @param {{
   *   adapter?: OpfsAdapter,
   *   storage?: any,
   *   locks?: any,
   *   randomBytes?: (n: number) => Uint8Array,
   *   nowMs?: () => number,
   *   durabilityClass?: number,
   *   maxSlots?: number,
   *   workerMemoryBudget?: number,
   *   reqBufBytes?: number,
   *   respBufBytes?: number,
   *   wasmModules?: Record<string, WebAssembly.Module | Uint8Array>,
   *   bridgeFactory?: (wasmMod: WebAssembly.Module, opts: any) => WasmBridge,
   *   persisted?: boolean,
   * }} [options]
   */
  constructor(options = {}) {
    this._randomBytes = options.randomBytes ?? defaultRandomBytes;
    this.adapter =
      options.adapter ??
      new OpfsAdapter({
        storage: options.storage,
        locks: options.locks,
        randomBytes: this._randomBytes,
        nowMs: options.nowMs,
        durabilityClass: options.durabilityClass,
      });
    this.admission = new WorkerAdmission({
      maxSlots: options.maxSlots ?? DEFAULT_MAX_SLOTS,
      workerMemoryBudget: options.workerMemoryBudget ?? DEFAULT_WORKER_MEMORY_BUDGET,
    });
    this._reqBufBytes = options.reqBufBytes ?? ADMQ_MAX_BYTES;
    this._respBufBytes = options.respBufBytes ?? ADMR_MAX_BYTES;
    this._runtimeOverhead = BASE_WASM_RUNTIME_OVERHEAD + this._reqBufBytes + this._respBufBytes;
    this._bridgeFactory =
      options.bridgeFactory ?? ((mod, opts) => new WasmBridge(mod, opts));

    /** @type {Map<string, WebAssembly.Module>} */
    this._compiledModules = new Map();
    if (options.wasmModules) {
      for (const [key, src] of Object.entries(options.wasmModules)) {
        this._compiledModules.set(
          key,
          src instanceof WebAssembly.Module ? src : new WebAssembly.Module(src),
        );
      }
    }

    this._persisted = Boolean(options.persisted);
    this._hasCustomStorage = Boolean(options.storage || options.adapter);
    this._workerEnv = options.workerEnv ?? globalThis;
    this._enforceSyncHandleProbe = options.enforceSyncHandleProbe ?? !this._hasCustomStorage;
    this._nextDbHandle = 1;
    this._nextIncarnation = 1n;
    /** @type {Map<string, any>} */
    this._openDbs = new Map();
    this._droppedLateReports = 0;
    this._classProbeCount = 0;
  }

  /** Probe Worker OPFS sync-handle capability before touching storage (Design §2). */
  checkCapabilities() {
    if (this._enforceSyncHandleProbe && !checkWorkerSyncHandleSupport(this._workerEnv)) {
      throw new AlienDBError(
        'unsupported-platform',
        'OPFS FileSystemFileHandle.createSyncAccessHandle is unavailable in this Worker',
      );
    }
    return { opfsSyncHandle: true };
  }

  _createBridgeForProfile(mod, expectedProfileLevel) {
    const bridge = this._bridgeFactory(mod, {
      reqBufBytes: this._reqBufBytes,
      respBufBytes: this._respBufBytes,
      expectedProfileLevel,
    });
    if (bridge.profileLevel !== expectedProfileLevel) {
      bridge.dispose();
      throw new AlienDBError(
        'unsupported-profile',
        `wasm module profile level ${bridge.profileLevel} does not match requested profile level ${expectedProfileLevel}`,
      );
    }
    return bridge;
  }

  async _resolveSealBridge(sealWasmBytes, sealWasmUrl) {
    if (sealWasmBytes) {
      const mod =
        sealWasmBytes instanceof WebAssembly.Module
          ? sealWasmBytes
          : new WebAssembly.Module(sealWasmBytes);
      /* Validate required exports by constructing bridge BEFORE caching module (Sol #24). */
      const bridge = new WasmSealBridge(mod);
      this._compiledModules.set('seal', mod);
      return bridge;
    }
    if (sealWasmUrl) {
      const key = `seal:${String(sealWasmUrl)}`;
      const cached = this._compiledModules.get(key);
      if (cached) {
        return new WasmSealBridge(cached);
      }
      const resp = await fetch(String(sealWasmUrl));
      if (!resp.ok) {
        throw new AlienDBError('unsupported-profile', `failed to fetch profile_seal.wasm (${resp.status})`);
      }
      const mod = new WebAssembly.Module(await resp.arrayBuffer());
      /* Validate required exports by constructing bridge BEFORE caching module (Sol #24). */
      const bridge = new WasmSealBridge(mod);
      this._compiledModules.set(key, mod);
      return bridge;
    }
    const cached = this._compiledModules.get('seal');
    if (cached) {
      return new WasmSealBridge(cached);
    }
    throw new AlienDBError('unsupported-profile', 'seal profile wasm module not provided');
  }

  /* Production CSPRNG isolation: cryptographic salts ALWAYS come from crypto.getRandomValues,
   * never from injectable options.randomBytes (Opus L5 / Sol #5). */
  _randomNonZeroSalt24() {
    if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
      throw new AlienDBError('unsupported-platform', 'crypto.getRandomValues is required for sealed databases');
    }
    for (let i = 0; i < 8; i++) {
      const s = new Uint8Array(24);
      globalThis.crypto.getRandomValues(s);
      let acc = 0;
      for (let j = 0; j < 24; j++) acc |= s[j];
      if (acc !== 0) return s;
    }
    throw new AlienDBError('internal-error', 'failed to generate non-zero 24-byte salt');
  }

  _teardownSeal(db) {
    if (!db) return;
    if (db.activeLogSalt instanceof Uint8Array) db.activeLogSalt.fill(0);
    if (Array.isArray(db.sealLogs)) {
      for (const e of db.sealLogs) {
        if (e?.salt instanceof Uint8Array) e.salt.fill(0);
      }
      db.sealLogs = [];
    }
    if (db.sealBridge) {
      if (db.sealKr >= 1n) db.sealBridge.closeKeyring(db.sealKr);
      db.sealKr = 0n;
      db.sealBridge.dispose();
      db.sealBridge = null;
    }
    db.sealed = false;
  }

  _sealFrameBytes(db, frameBytes, expectedLsn = null) {
    if (frameBytes.byteLength < 24) {
      throw new AlienDBError('protocol-error', 'unsealed ADML frame too short');
    }
    const plen = u32LE(frameBytes, 0);
    const opcode = u32LE(frameBytes, 4);
    const flsn = u64LE(frameBytes, 8);
    if (plen + 24 !== frameBytes.byteLength) {
      throw new AlienDBError('protocol-error', 'unsealed ADML frame length mismatch');
    }
    if (expectedLsn !== null && flsn !== BigInt(expectedLsn)) {
      throw new AlienDBError('protocol-error', `unsealed ADML frame LSN ${flsn} != staged LSN ${expectedLsn}`);
    }
    const payload = frameBytes.subarray(20, 20 + plen);
    return db.sealBridge.sealLogFrame(
      db.sealKr,
      db.activeLogSeq,
      db.activeLogSalt,
      db.activeLogOffset,
      flsn,
      opcode,
      payload,
    );
  }

  _recordSealLog(sealLogs, seq, salt, firstLsn, replayEndLsn) {
    const idx = sealLogs.findIndex((e) => e.seq === seq);
    if (idx >= 0) {
      sealLogs[idx] = { seq, salt: salt.slice(), firstLsn, replayEndLsn };
    } else {
      sealLogs.push({ seq, salt: salt.slice(), firstLsn, replayEndLsn });
      if (sealLogs.length > 16) sealLogs.shift();
    }
  }

  get persisted() {
    return this._persisted;
  }

  setPersisted(val) {
    this._persisted = Boolean(val);
  }

  get droppedLateReports() {
    return this._droppedLateReports;
  }

  get classProbeCount() {
    return this._classProbeCount;
  }

  get openDbCount() {
    return this._openDbs.size;
  }

  /** Register a precompiled WebAssembly.Module or raw .wasm bytes for a profile ('core'|'search'|'full'). */
  registerWasmModule(profile, source) {
    const mod = source instanceof WebAssembly.Module ? source : new WebAssembly.Module(source);
    this._compiledModules.set(profile, mod);
  }

  async _resolveWasmModule(profile = 'core', wasmBytes = undefined, wasmUrl = undefined) {
    if (wasmBytes) {
      return wasmBytes instanceof WebAssembly.Module
        ? wasmBytes
        : new WebAssembly.Module(wasmBytes);
    }
    if (this._compiledModules.has(profile)) {
      return this._compiledModules.get(profile);
    }
    const effectiveUrl =
      wasmUrl ??
      (typeof fetch === 'function'
        ? new URL(`./dist/profile_${profile}.wasm`, import.meta.url).href
        : undefined);
    if (effectiveUrl) {
      const key = String(effectiveUrl);
      if (this._compiledModules.has(key)) return this._compiledModules.get(key);
      let resp;
      try {
        resp = await fetch(effectiveUrl);
      } catch (err) {
        throw new AlienDBError(
          'unsupported-platform',
          `failed to fetch wasm module for profile ${profile} from ${key}: ${err instanceof Error ? err.message : String(err)}`,
        );
      }
      if (!resp.ok) {
        throw new AlienDBError(
          'unsupported-platform',
          `failed to fetch wasm module for profile ${profile} (${resp.status})`,
        );
      }
      const buf = new Uint8Array(await resp.arrayBuffer());
      const mod = new WebAssembly.Module(buf);
      this._compiledModules.set(key, mod);
      return mod;
    }
    throw new AlienDBError('unsupported-platform', `no wasm module registered for profile ${profile}`);
  }

  _probeDurabilityClass(durMode) {
    // Storage Design §4 / §11: `none` databases NEVER probe durability class!
    if (durMode === DUR_MODE_NONE) return DUR_CLASS_NONE;
    this._classProbeCount++;
    return this.adapter.durabilityClass;
  }

  // -------------------------------------------------------------------------
  // Lifecycle: create / open / destroy
  // -------------------------------------------------------------------------

  async create(options) {
    this.checkCapabilities();
    const {
      name,
      tables,
      schemaVersion = 1n,
      durabilityMode = 'normal',
      heapBudget = BigInt(DEFAULT_DB_HEAP_BUDGET),
      gcHeadroom = BigInt(DEFAULT_GC_HEADROOM),
      replicaId = randomU60(this._randomBytes),
      structs = undefined,
      profile = 'core',
      wasmBytes = undefined,
      wasmUrl = undefined,
    } = options;

    assertU60(heapBudget, 'heapBudget');
    assertU60(gcHeadroom, 'gcHeadroom');
    assertI61(schemaVersion, 'schemaVersion');
    assertU60(replicaId, 'replicaId');
    const expectedProfileLevel = profileLevelFromName(profile);

    const mode = durModeFromName(durabilityMode);
    const cls = this._probeDurabilityClass(mode);

    // Storage Design §8: reserve slot + runtimeOverhead + bootstrapAllowance + heapBudget BEFORE first async step.
    const totalCharge = this._runtimeOverhead + BOOTSTRAP_ALLOWANCE + Number(heapBudget);
    const rsv = this.admission.reserve(totalCharge);
    let bridge = null;
    try {
      // Storage Design §5.1 & §7.4: always sample estimate() for every mode (including `none`).
      await this.adapter.sampleFreeSpace(true);

      const mod = await this._resolveWasmModule(profile, wasmBytes, wasmUrl);
      bridge = this._createBridgeForProfile(mod, expectedProfileLevel);

      const salt1 = this._randomBytes(8);
      const hid = this._nextIncarnation++;
      const encodedTables = tables.map(encodeTableSchema);
      const reqBody = [
        encodedTables,
        schemaVersion,
        BigInt(mode),
        BigInt(cls),
        heapBudget,
        gcHeadroom,
        replicaId,
        salt1,
        hid,
      ];
      if (structs && structs.length > 0) {
        reqBody.push(structs.map(encodeStructSpec));
      }

      // Step 1: Engine validates schema & generates initial files BEFORE touching storage!
      const res = bridge.exec(OP.CREATE, reqBody, { throwOnError: true });
      let [genesisBytes, log1HeaderBytes, manifest0Bytes] = res.body;

      if (options.seal) {
        let sealBridge = null;
        let kr = 0n;
        let genSalt = null;
        let log1Salt = null;
        let manSalt = null;
        try {
          sealBridge = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl);
          kr = sealBridge.openKeyring(options.seal);
          genSalt = this._randomNonZeroSalt24();
          log1Salt = this._randomNonZeroSalt24();
          manSalt = this._randomNonZeroSalt24();
          const firstLsn = log1HeaderBytes.byteLength >= 36 ? u64LE(log1HeaderBytes, 24) : 1n;
          const gkind = sealSegKindFromAdms(genesisBytes, 1);
          genesisBytes = sealBridge.sealSegment(kr, gkind, 'genesis.adms', genSalt, genesisBytes, 65536);
          log1HeaderBytes = sealBridge.sealLogHeader(kr, 1n, firstLsn, log1Salt);
          manifest0Bytes = sealBridge.sealManifest(kr, manifest0Bytes, manSalt, [
            { seq: 1n, salt: log1Salt },
          ]);
        } finally {
          if (genSalt) genSalt.fill(0);
          if (log1Salt) log1Salt.fill(0);
          if (manSalt) manSalt.fill(0);
          if (sealBridge) {
            if (kr >= 1n) sealBridge.closeKeyring(kr);
            sealBridge.dispose();
          }
        }
      }

      // Steps 2..6: OPFS creation protocol S4.
      const { edId } = await this.adapter.createEdition(
        name,
        { genesisBytes, log1HeaderBytes, manifest0Bytes },
        { mode, cls, heapBudget },
      );

      return { created: true, editionId: edId, manifestGeneration: 1n, persisted: this._persisted };
    } finally {
      if (bridge) bridge.dispose();
      rsv.release();
    }
  }

  async destroy(name) {
    this.checkCapabilities();
    // Storage Design §8: destruction uses no engine handle; charges slot + destroyAllowance.
    const rsv = this.admission.reserve(DESTROY_ALLOWANCE);
    try {
      await this.adapter.destroyDatabase(name);
    } finally {
      rsv.release();
    }
  }

  /** Run the full engine open sequence (open-select..open-end) on a fresh WasmBridge. */
  async _runEngineOpenPhases(bridge, openCtx, opts) {
    const s0 = opts.selSlot0 ?? openCtx.slot0Bytes;
    const s1 = opts.selSlot1 ?? openCtx.slot1Bytes;
    const selRes = bridge.exec(OP.OPEN_SELECT, [s0, s1], {
      throwOnError: true,
    });
    const [hdr] = selRes.body;
    const [, , durModeBg, durClassBg, heapBudget] = hdr;

    // Storage Design §5.2 step 3: manifest params MUST match `.created` (and `.stable`).
    if (
      Number(durModeBg) !== openCtx.rec.mode ||
      Number(durClassBg) !== openCtx.rec.cls ||
      heapBudget !== openCtx.rec.heapBudget
    ) {
      throw new AlienDBError(
        'database-corrupt',
        'manifest slot creation parameters disagree with .created/.stable records',
      );
    }

    return await this._continueOpenFromSelected(bridge, openCtx, selRes.body, opts);
  }

  async open(options) {
    this.checkCapabilities();
    const {
      name,
      expectedSchemaVersion = 1n,
      requireWritable = false,
      gcHeadroom = BigInt(DEFAULT_GC_HEADROOM),
      profile = 'core',
      wasmBytes = undefined,
      wasmUrl = undefined,
      openVerify = undefined,
      segFormat = undefined,
    } = options;

    assertI61(expectedSchemaVersion, 'expectedSchemaVersion');
    assertU60(gcHeadroom, 'gcHeadroom');
    const openVerifyCode = parseOpenVerifyOpt(openVerify);
    const segFormatCode = parseSegFormatOpt(segFormat);
    // Reject segFormat: 2 or lazy-block on sealed open STRICTLY BEFORE forwarding options to OP-OPEN-BEGIN (spec §3.3).
    if (options.seal && (segFormatCode === 2 || openVerifyCode === 2)) {
      throw new AlienDBError('bad-arg', 'ADMS v2 / lazy-block open is disallowed on sealed databases');
    }
    const expectedProfileLevel = profileLevelFromName(profile);

    // Stage 1 reservation BEFORE first async step (Storage Design §8).
    const rsv = this.admission.reserve(this._runtimeOverhead + BOOTSTRAP_ALLOWANCE);
    let openCtx = null;
    let bridge = null;
    let session = null;
    let committed = false;
    let sealBridge = null;
    let sealKr = 0n;
    let sealState = null;

    try {
      openCtx = await this.adapter.openPrepare(name);
      const durMode = openCtx.rec.mode;
      const durClass = openCtx.rec.cls;
      const adapterClass = this._probeDurabilityClass(durMode);

      const clsOk = durMode === DUR_MODE_NONE || adapterClass >= durClass;
      const adapterWritable = !openCtx.quarantined && clsOk;

      // Storage Design §5.2 step 4: unstable edition that cannot write fails with durability-unavailable!
      if (openCtx.isUnstable && !adapterWritable) {
        throw new AlienDBError(
          'durability-unavailable',
          'unstable edition cannot be opened read-only or under quarantine',
        );
      }

      const anySlotSealed =
        isSealedManifestSlotBytes(openCtx.slot0Bytes) || isSealedManifestSlotBytes(openCtx.slot1Bytes);
      let selSlot0 = openCtx.slot0Bytes;
      let selSlot1 = openCtx.slot1Bytes;
      if (!options.seal) {
        if (anySlotSealed) {
          throw new AlienDBError(
            'unsupported-profile',
            'cannot open sealed ADME v1 database without seal key',
          );
        }
      } else {
        sealBridge = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl);
        sealKr = sealBridge.openKeyring(options.seal);
        const minGen = options.seal.minGeneration ?? 0n;
        const picked = sealBridge.selectAndOpenManifest(sealKr, minGen, openCtx.slot0Bytes, openCtx.slot1Bytes);
        sealState = {
          bridge: sealBridge,
          kr: sealKr,
          cutLsn: picked.cutLsn,
          durableFrontier: picked.durableFrontier,
          logs: picked.logs,
          activeLogSeq: 0n,
          activeLogSalt: new Uint8Array(24),
          activeLogOffset: 100n,
        };
        selSlot0 = picked.selectedSlot === 0 ? picked.unsealedSlot : new Uint8Array(0);
        selSlot1 = picked.selectedSlot === 1 ? picked.unsealedSlot : new Uint8Array(0);
      }

      const mod = await this._resolveWasmModule(profile, wasmBytes, wasmUrl);
      bridge = this._createBridgeForProfile(mod, expectedProfileLevel);

      // Run open-select first to verify manifest against `.created` and perform Stage 2 admission BEFORE load!
      const selRes = bridge.exec(OP.OPEN_SELECT, [selSlot0, selSlot1], {
        throwOnError: true,
      });
      const [hdr] = selRes.body;
      const [, , selModeBg, selClsBg, heapBudget] = hdr;
      if (
        Number(selModeBg) !== durMode ||
        Number(selClsBg) !== durClass ||
        heapBudget !== openCtx.rec.heapBudget
      ) {
        throw new AlienDBError('database-corrupt', 'manifest slot disagrees with .created/.stable');
      }

      // Stage 2 memory admission atomically before load runs (Storage Design §8).
      rsv.addBytes(Number(heapBudget));

      // Storage Design §5.1 & §7.4: always sample estimate() for every mode (including `none`).
      const freeBytes = await this.adapter.sampleFreeSpace(true);
      let incarnation = this._nextIncarnation++;

      // Continue open-begin -> inspect -> load -> open-end on `bridge`.
      // For an unstable edition, pass requireWritable=true so budget/reserve refusal returns exact engine error (e.g. capacity-exceeded).
      const openOut = await this._continueOpenFromSelected(bridge, openCtx, selRes.body, {
        expectedSchemaVersion,
        requireWritable: Boolean(requireWritable || openCtx.isUnstable),
        adapterWritable,
        adapterClass: durMode === DUR_MODE_NONE ? DUR_CLASS_NONE : adapterClass,
        freeBytes,
        gcHeadroom,
        incarnation,
        sealState,
        searchDefs: options?.searchDefs ?? null,
        openVerifyCode,
        segFormatCode,
      });

      let [
        writable,
        degraded,
        targetSlotBg,
        manifestBytes,
        newLogName,
        newLogHeader,
        newlyObsolete,
        needFence,
      ] = openOut.endBody;

      let finalReadOnly = !writable;
      let finalDegraded = Boolean(degraded);
      let activeLogName = `log-${openOut.activeLogSeq}.adml`;
      let finalLsn = openOut.finalLsn;
      let finalManifestGen = openOut.selGen;

      if (!writable) {
        // Storage Design §5.2 step 5: non-mutating open of an unstable edition fails without writing.
        // Adapter writability was already checked in step 4; engine refusal here is budget/capacity.
        if (openCtx.isUnstable) {
          throw new AlienDBError('capacity-exceeded', 'engine refused writable open for unstable edition');
        }
        session = openCtx.createSession(durMode, durClass, heapBudget);
      } else {
        // Storage Design §5.2 step 6: creation barrier + `.stable` stabilization BEFORE first mutation!
        let barrierFallbackRo = false;
        try {
          await this.adapter.runCreationBarrierAndStabilize(openCtx);
        } catch (err) {
          if (openCtx.isUnstable || requireWritable) {
            throw err;
          }
          // Stable edition creation-barrier failure falls back to read-only (`durability-degraded`)!
          barrierFallbackRo = true;
        }

        if (barrierFallbackRo) {
          bridge.dispose();
          bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
          const roIncarnation = this._nextIncarnation++;
          const roOut = await this._runEngineOpenPhases(bridge, openCtx, {
            expectedSchemaVersion,
            requireWritable: false,
            adapterWritable: false,
            adapterClass: durMode === DUR_MODE_NONE ? DUR_CLASS_NONE : adapterClass,
            freeBytes,
            gcHeadroom,
            incarnation: roIncarnation,
            selSlot0,
            selSlot1,
            sealState,
            searchDefs: options?.searchDefs ?? null,
            openVerifyCode,
            segFormatCode,
          });
          incarnation = roIncarnation;
          finalReadOnly = true;
          finalDegraded = true;
          finalLsn = roOut.finalLsn;
          finalManifestGen = roOut.selGen;
          activeLogName = `log-${roOut.activeLogSeq}.adml`;
          session = openCtx.createSession(durMode, durClass, heapBudget);
        } else {
          // Publish open-end log header & target manifest slot.
          session = openCtx.createSession(durMode, durClass, heapBudget);
          const doFlush = durMode !== DUR_MODE_NONE;
          const targetSlot = Number(targetSlotBg);
          const newGen = openOut.selGen + 1n;

          let pendingSeq = 0n;
          let pendingFirstLsn = 0n;
          let pendingLogSalt = null;
          try {
            let logHdrToWrite = newLogHeader;
            let manToWrite = manifestBytes;
            if (sealState) {
              const newSeq = parseLogSeqStr(newLogName);
              const newFirstLsn = newLogHeader.byteLength >= 36 ? u64LE(newLogHeader, 24) : 1n;
              const newLogSalt = this._randomNonZeroSalt24();
              let newManSalt = null;
              try {
                newManSalt = this._randomNonZeroSalt24();
                logHdrToWrite = sealState.bridge.sealLogHeader(sealState.kr, newSeq, newFirstLsn, newLogSalt);
                const nextLogs = sealState.logs.map((e) => ({ ...e, salt: e.salt.slice() }));
                this._recordSealLog(nextLogs, newSeq, newLogSalt, newFirstLsn, 0n);
                try {
                  manToWrite = sealState.bridge.sealManifest(sealState.kr, manifestBytes, newManSalt, nextLogs);
                } finally {
                  for (const e of nextLogs) e.salt.fill(0);
                }
                pendingSeq = newSeq;
                pendingFirstLsn = newFirstLsn;
                pendingLogSalt = newLogSalt.slice();
              } finally {
                newLogSalt.fill(0);
                if (newManSalt) newManSalt.fill(0);
              }
            }
            await session.writeFile(newLogName, logHdrToWrite, { pin: true, truncate: true });
            if (doFlush) await session.flushFile(newLogName);
            await session.writeManifestSlot(targetSlot, manToWrite, doFlush);
            if (sealState && pendingLogSalt) {
              this._recordSealLog(sealState.logs, pendingSeq, pendingLogSalt, pendingFirstLsn, 0n);
              sealState.activeLogSeq = pendingSeq;
              sealState.activeLogSalt = pendingLogSalt.slice();
              sealState.activeLogOffset = 100n;
              pendingLogSalt.fill(0);
              pendingLogSalt = null;
            }
            finalManifestGen = newGen;
          } catch (err) {
            if (pendingLogSalt) {
              pendingLogSalt.fill(0);
              pendingLogSalt = null;
            }
            // Storage Design §5.2 step 6 / parent §6.8: open-end flush failure falls back to RO when !requireWritable.
            if (requireWritable) {
              throw err;
            }
            session.closeHandles();
            bridge.dispose();
            bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
            const roIncarnation = this._nextIncarnation++;
            const roOut = await this._runEngineOpenPhases(bridge, openCtx, {
              expectedSchemaVersion,
              requireWritable: false,
              adapterWritable: false,
              adapterClass: durMode === DUR_MODE_NONE ? DUR_CLASS_NONE : adapterClass,
              freeBytes,
              gcHeadroom,
              incarnation: roIncarnation,
              selSlot0,
              selSlot1,
              sealState,
              searchDefs: options?.searchDefs ?? null,
              openVerifyCode,
              segFormatCode,
            });
            incarnation = roIncarnation;
            finalReadOnly = true;
            finalDegraded = true;
            finalLsn = roOut.finalLsn;
            finalManifestGen = roOut.selGen;
            activeLogName = `log-${roOut.activeLogSeq}.adml`;
            session = openCtx.createSession(durMode, durClass, heapBudget);
            barrierFallbackRo = true;
          }

          if (!barrierFallbackRo) {
            bridge.exec(OP.MANIFEST_PUBLISHED, [newGen], { throwOnError: true });
            await session.pinFile('manifest.0', false);
            await session.pinFile('manifest.1', false);
            await session.setActiveLog(newLogName, false);
            activeLogName = newLogName;

            if (Array.isArray(newlyObsolete)) {
              await this._deleteObsoleteFiles(session, activeLogName, newlyObsolete);
            }
          }
        }
      }

      const dbId = `db-${this._nextDbHandle++}`;
      const dbRec = {
        dbId,
        incarnation,
        name,
        profile,
        durMode,
        durClass,
        heapBudget,
        readOnly: finalReadOnly,
        durabilityDegraded: finalDegraded,
        manifestGeneration: finalManifestGen,
        persisted: this._persisted,
        bridge,
        session,
        reservation: rsv,
        activeLogName,
        nextCkptId: (openOut.maxCkptId ?? 0n) + 1n,
        hasMoreObsolete: Boolean(openOut.hasMoreObsolete),
        logLedger: new Map([[activeLogName, { appendedLsn: finalLsn, flushedLsn: finalLsn }]]),
        inFlightStorageOps: new Set(),
        pendingQueue: [],
        running: false,
        subscriptions: new Map(),
        trapped: false,
        draining: false,
        drainPromise: null,
        closing: false,
        closePromise: null,
        closed: false,
        sealed: Boolean(sealState),
        sealBridge: sealState ? sealState.bridge : null,
        sealKr: sealState ? sealState.kr : 0n,
        sealLogs: sealState ? sealState.logs : [],
        activeLogSeq: sealState ? sealState.activeLogSeq : parseLogSeqStr(activeLogName),
        activeLogSalt: sealState ? sealState.activeLogSalt : new Uint8Array(0),
        activeLogOffset: sealState ? sealState.activeLogOffset : 0n,
      };
      session.onLogFlushed = (flushedLogName) => {
        const led = dbRec.logLedger.get(flushedLogName);
        if (led && led.appendedLsn > led.flushedLsn) {
          led.flushedLsn = led.appendedLsn;
        }
      };

      this._openDbs.set(dbId, dbRec);
      if (!finalReadOnly && Boolean(needFence)) {
        try {
          await this.maintainCheckpoint(dbId);
          finalManifestGen = dbRec.manifestGeneration;
        } catch (fenceErr) {
          this._openDbs.delete(dbId);
          throw fenceErr;
        }
      }
      committed = true;

      return {
        dbId,
        name,
        profile,
        readOnly: finalReadOnly,
        durabilityDegraded: finalDegraded,
        manifestGeneration: finalManifestGen,
        persisted: this._persisted,
      };
    } finally {
      if (!committed) {
        if (sealState) {
          sealState.activeLogSalt.fill(0);
          for (const e of sealState.logs) e.salt.fill(0);
        }
        if (sealBridge) {
          if (sealKr >= 1n) sealBridge.closeKeyring(sealKr);
          sealBridge.dispose();
        }
        if (session) await session.close();
        else if (openCtx) await openCtx.release();
        if (bridge) bridge.dispose();
        rsv.release();
      }
    }
  }

  async _continueOpenFromSelected(
    bridge,
    openCtx,
    selBody,
    {
      expectedSchemaVersion,
      requireWritable,
      adapterWritable,
      adapterClass,
      freeBytes,
      gcHeadroom,
      incarnation,
      sealState = null,
      searchDefs = null,
      openVerifyCode = 0,
      segFormatCode = 0,
    },
  ) {
    const [hdr, _schemaFp, activeLogSeq, _structs, segs, logs] = selBody;
    const [, selGen, durModeBg, durClassBg, heapBudget] = hdr;

    const sendV2Opts = openVerifyCode !== 0 || segFormatCode !== 0;
    const openBeginArgs = [
      expectedSchemaVersion,
      Boolean(requireWritable),
      Boolean(adapterWritable),
      BigInt(adapterClass),
      freeBytes,
      gcHeadroom,
      incarnation,
    ];
    if (sendV2Opts) {
      openBeginArgs.push(BigInt(openVerifyCode), BigInt(segFormatCode));
    }
    const begRes = bridge.exec(OP.OPEN_BEGIN, openBeginArgs, { throwOnError: true });

    const allEntries = [];
    for await (const [fname] of openCtx.ed.edDir.entries()) {
      allEntries.push(fname);
    }
    const engineFiles = allEntries.filter(
      (f) =>
        f === 'manifest.0' ||
        f === 'manifest.1' ||
        f === 'genesis.adms' ||
        /^log-[1-9][0-9]*\.adml$/.test(f) ||
        /^seg-[1-9][0-9]*-[0-9]+\.adms$/.test(f),
    );

    let inspRes = bridge.exec(OP.INSPECT, [engineFiles, [], 64n], { throwOnError: true });
    let [maxLogSeq, maxCkptId, _obsolete, _reqFiles, suspects, hasMoreObsolete] = inspRes.body;

    while (Array.isArray(suspects) && suspects.length > 0) {
      const samples = [];
      for (const sname of suspects) {
        const seq = parseLogSeq(sname);
        if (seq === null) {
          throw new AlienDBError('database-corrupt', `invalid suspect log filename ${sname}`);
        }
        const rv = await this.adapter._readFileVal(openCtx.ed.edDir, sname);
        if (rv.kind !== 'ok') {
          throw new AlienDBError('persist-failed', `cannot read suspect log ${sname}`);
        }
        let rawSuspect = rv.bytes;
        if (sealState && rawSuspect.byteLength >= 100 && sealState.bridge.isSealedMagic(rawSuspect)) {
          try {
            rawSuspect = sealState.bridge.checkHigherUnlistedLog(sealState.kr, seq, rawSuspect);
          } catch {
            // Keep raw bytes so engine rejects corrupt/mismatched suspect if needed
          }
        }
        samples.push([seq, rawSuspect]);
      }
      inspRes = bridge.exec(OP.INSPECT, [null, samples, 64n], { throwOnError: true });
      [maxLogSeq, maxCkptId, _obsolete, _reqFiles, suspects, hasMoreObsolete] = inspRes.body;
    }

    // Pre-replay OP-OPEN-DEFS when searchDefs are supplied (Design §6.2 & §6.3).
    if (Array.isArray(searchDefs) && searchDefs.length > 0) {
      const defList = searchDefs.map((sd) => {
        if (Array.isArray(sd)) {
          const fields = Array.isArray(sd[2])
            ? sd[2].map((f) => (Array.isArray(f) ? [BigInt(f[0]), Number(f[1])] : [BigInt(f.colIdx), Number(f.weight)]))
            : [];
          return [BigInt(sd[0]), BigInt(sd[1]), fields, Boolean(sd[3]), BigInt(sd[4]), Boolean(sd[5])];
        }
        const fields = (sd.fields || []).map((f) =>
          Array.isArray(f) ? [BigInt(f[0]), Number(f[1])] : [BigInt(f.colIdx), Number(f.weight)],
        );
        return [
          BigInt(sd.tableId ?? sd.tid),
          BigInt(sd.defVersion ?? sd.def_version ?? 1),
          fields,
          Boolean(sd.hasRank ?? sd.rankHasCol ?? false),
          BigInt(sd.rankCol ?? sd.rankColIdx ?? 0),
          Boolean(sd.rankDesc ?? false),
        ];
      });
      bridge.exec(OP.OPEN_DEFS, defList, { throwOnError: true });
    }

    const WEB_CHUNK_BYTES = 1048576;
    const WEB_MAX_SEALED_SEG_BYTES = 67371192;
    for (const seg of segs) {
      const segName = seg[1];
      const expLen = Number(seg[2] ?? 0n);
      if (!sealState && expLen > WEB_CHUNK_BYTES) {
        // Bounded <= 1 MiB OPFS chunk reads reusing one sync access handle (Design §5.2; Opus L22; Sol #16).
        const reader = await this.adapter._openChunkReader(openCtx.ed.edDir, segName);
        if (reader.kind !== 'ok') {
          throw new AlienDBError(
            reader.kind === 'absent' ? 'database-corrupt' : 'persist-failed',
            `chunked open failed for ${segName}`,
          );
        }
        try {
          if (reader.totalSize !== expLen) {
            throw new AlienDBError(
              'database-corrupt',
              `segment ${segName} size ${reader.totalSize} != manifest length ${expLen}`,
            );
          }
          let off = 0;
          while (off < expLen) {
            const chBytes = reader.readAt(off, WEB_CHUNK_BYTES);
            if (!chBytes || chBytes.length === 0) {
              throw new AlienDBError('persist-failed', `chunked read failed for ${segName}`);
            }
            bridge.exec(OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(expLen), chBytes, false], { throwOnError: true });
            off += chBytes.length;
          }
        } finally {
          reader.close();
        }
        continue;
      }
      // Check exact authoritative manifest length BEFORE allocating buffer in OPFS (Sol #16).
      const readOpts = sealState
        ? { maxBytes: WEB_MAX_SEALED_SEG_BYTES }
        : (expLen > 0 ? { exactBytes: expLen } : { maxBytes: WEB_CHUNK_BYTES });
      const rv = await this.adapter._readFileVal(openCtx.ed.edDir, segName, readOpts);
      if (rv.kind !== 'ok') {
        throw new AlienDBError(
          rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed',
          `failed loading segment ${segName}`,
        );
      }
      if (!sealState && expLen > 0 && rv.actualSize !== expLen) {
        throw new AlienDBError(
          'database-corrupt',
          `segment ${segName} size ${rv.actualSize} != manifest length ${expLen}`,
        );
      }
      if (sealState && rv.actualSize > WEB_MAX_SEALED_SEG_BYTES) {
        throw new AlienDBError(
          'database-corrupt',
          `sealed segment ${segName} exceeds max size (${rv.actualSize})`,
        );
      }
      let segBytes = rv.bytes;
      if (sealState) {
        segBytes = sealState.bridge.openSegment(
          sealState.kr,
          sealSegKindFromName(segName),
          segName,
          segBytes,
        );
        // Sealed ingress guard (spec §3.6): reject authenticated-but-unsupported inner ADMS v2 fail-closed.
        if (segBytes.byteLength < ADMS_MIN_BYTES || segBytes.byteLength > ADMS_MAX_FILE_BYTES ||
            segBytes[0] !== 0x41 || segBytes[1] !== 0x44 || segBytes[2] !== 0x4d || segBytes[3] !== 0x53 ||
            u32LELocal(segBytes, 4) !== 1) {
          throw new AlienDBError('database-corrupt', `sealed segment ${segName} carries unsupported inner ADMS version`);
        }
        if (segBytes.length > WEB_CHUNK_BYTES) {
          let off = 0;
          const tot = segBytes.length;
          while (off < tot) {
            const end = Math.min(off + WEB_CHUNK_BYTES, tot);
            bridge.exec(OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(tot), segBytes.subarray(off, end), false], {
              throwOnError: true,
            });
            off = end;
          }
          continue;
        }
      }
      bridge.exec(OP.LOAD, [0n, segName, segBytes, false], { throwOnError: true });
    }
    for (let li = 0; li < logs.length; li++) {
      const lg = logs[li];
      const logName = lg[1];
      const rv = await this.adapter._readFileVal(openCtx.ed.edDir, logName);
      if (rv.kind !== 'ok') {
        throw new AlienDBError(
          rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed',
          `failed loading log ${logName}`,
        );
      }
      let logBytes = rv.bytes;
      if (sealState) {
        const lseq = parseLogSeqStr(logName);
        const sidx = sealState.logs.findIndex((e) => e.seq === lseq);
        if (sidx < 0) {
          throw new AlienDBError('database-corrupt', `missing sealed log metadata for ${logName}`);
        }
        const entry = sealState.logs[sidx];
        let reqLsn = sealState.durableFrontier;
        let endLsn = -1n;
        let endRec = false;
        if (sidx + 1 < sealState.logs.length) {
          const nextFirst = sealState.logs[sidx + 1].firstLsn;
          const wantEnd = nextFirst > 0n ? nextFirst - 1n : 0n;
          reqLsn = wantEnd;
          endLsn = wantEnd;
          endRec = entry.replayEndLsn === wantEnd && entry.replayEndLsn > 0n;
        } else if (entry.replayEndLsn > 0n) {
          endLsn = entry.replayEndLsn;
          endRec = true;
        }
        logBytes = sealState.bridge.unsealLog(
          sealState.kr,
          lseq,
          entry.salt,
          entry.firstLsn,
          sealState.cutLsn,
          reqLsn,
          endLsn,
          endRec,
          1000000,
          logBytes,
        );
      }
      bridge.exec(OP.LOAD, [1n, logName, logBytes, false], { throwOnError: true });
    }
    const loadFin = bridge.exec(OP.LOAD, [0n, '', new Uint8Array(0), true], { throwOnError: true });
    const [finalLsn] = loadFin.body;

    const newLogSeq = maxLogSeq + 1n;
    const newLogSalt = this._randomBytes(8);
    const endRes = bridge.exec(OP.OPEN_END, [newLogSeq, newLogSalt], { throwOnError: true });

    return {
      durMode: Number(durModeBg),
      durClass: Number(durClassBg),
      heapBudget,
      selGen,
      activeLogSeq,
      maxCkptId,
      finalLsn,
      beginBody: begRes.body,
      endBody: endRes.body,
      hasMoreObsolete: Boolean(hasMoreObsolete),
    };
  }

  _isTrapError(db, err) {
    return (
      (err instanceof AlienDBError && Boolean(err.details?.trapped)) ||
      Boolean(db?.bridge?.trapped) ||
      Boolean(db?.sealBridge?.trapped)
    );
  }

  _isProtectedFile(fname, activeLogName) {
    return (
      typeof fname !== 'string' ||
      fname.length === 0 ||
      fname === 'manifest.0' ||
      fname === 'manifest.1' ||
      fname === 'genesis.adms' ||
      fname === '.lock' ||
      fname === '.stable' ||
      fname === '.destroying' ||
      fname.startsWith('.') ||
      (activeLogName && fname === activeLogName)
    );
  }

  async _deleteObsoleteFiles(session, activeLogName, files) {
    let deletedBytes = 0n;
    if (!Array.isArray(files)) return deletedBytes;
    for (const obs of files) {
      if (this._isProtectedFile(obs, activeLogName)) {
        continue;
      }
      let fsz = 0n;
      try {
        const rv = await this.adapter._readFileVal(session.edDir, obs);
        if (rv.kind === 'ok') fsz = BigInt(rv.bytes.length);
      } catch {
        // Best-effort size probe.
      }
      try {
        await session.deleteFile(obs);
        deletedBytes += fsz;
      } catch {
        // Best-effort obsolete deletion.
      }
    }
    return deletedBytes;
  }

  _emitDurabilityLost(db, logName, fromLsn, toLsn) {
    const ledger = db.logLedger.get(logName);
    const prevReported = ledger?.lostReportedLsn ?? 0n;
    const effFrom = prevReported >= fromLsn ? prevReported + 1n : fromLsn;
    if (effFrom > toLsn) return;
    if (ledger) ledger.lostReportedLsn = toLsn;
    const ev = { type: 'durability-lost', logName, fromLsn: effFrom, toLsn };
    for (const sub of db.subscriptions.values()) {
      try { sub.emit(ev); } catch { /* ignore */ }
    }
  }

  // -------------------------------------------------------------------------
  // Per-DB Serial Queue, Incarnation Fencing & Section 9 Trap Drain
  // -------------------------------------------------------------------------

  _getDb(dbId) {
    const db = this._openDbs.get(dbId);
    if (!db) {
      throw new AlienDBError('handle-poisoned', `database handle ${dbId} is closed or invalid`);
    }
    return db;
  }

  /** Track an async storage operation so Section 9 trap drain can await it before flushing. */
  trackStorageOp(dbId, promise) {
    const db = this._openDbs.get(dbId);
    if (!db) return promise;
    db.inFlightStorageOps.add(promise);
    promise.then(
      () => {
        db.inFlightStorageOps.delete(promise);
      },
      () => {
        db.inFlightStorageOps.delete(promise);
      },
    );
    return promise;
  }

  /**
   * Deliver a storage completion report guarded by handle incarnation fencing (Design §5.6).
   * Late reports for retired/trapped/closed incarnations are silently dropped.
   */
  deliverStorageReport(dbId, capturedIncarnation, op, body) {
    const db = this._openDbs.get(dbId);
    if (!db || db.incarnation !== capturedIncarnation || db.trapped || db.closed || !db.bridge) {
      this._droppedLateReports++;
      return null;
    }
    return this._execEngine(db, op, body);
  }

  /** Enqueue one serialized operation on dbId. */
  _enqueue(dbId, taskFn, { allowClosing = false, cancelToken = null } = {}) {
    const db = this._getDb(dbId);
    if (db.trapped || db.draining || db.closed || (!allowClosing && db.closing)) {
      return Promise.reject(new AlienDBError('handle-poisoned', 'database handle is closing, poisoned, or closed'));
    }
    return new Promise((resolve, reject) => {
      db.pendingQueue.push({ taskFn, resolve, reject, cancelToken, cancelled: false });
      if (!db.running) {
        this._pumpQueue(db);
      }
    });
  }

  /** Out-of-band AbortSignal cancellation bypassing _enqueue (Design §6.2). */
  cancelCheckpoint(dbId, cancelToken) {
    if (cancelToken === null || cancelToken === undefined) return false;
    const db = this._openDbs.get(dbId);
    if (!db) return false;
    if (db.activeCancelToken === cancelToken) {
      db.activeCancelObserved = true;
      return true;
    }
    for (let i = 0; i < db.pendingQueue.length; i++) {
      if (db.pendingQueue[i].cancelToken === cancelToken) {
        db.pendingQueue[i].cancelled = true;
        return true;
      }
    }
    return false;
  }

  async _pumpQueue(db) {
    db.running = true;
    while (db.pendingQueue.length > 0 && !db.trapped && !db.closed) {
      const item = db.pendingQueue.shift();
      if (item.cancelled) {
        item.reject(new AlienDBError('aborted', 'queued checkpoint cancelled before starting'));
        continue;
      }
      db.activeCancelToken = item.cancelToken ?? null;
      db.activeCancelObserved = false;
      try {
        const res = await item.taskFn(db);
        item.resolve(res);
      } catch (err) {
        if (err instanceof AlienDBError && err.details?.trapped) {
          // Immediately fail this call and ALL queued calls with unknown-outcome, then start Section 9 drain!
          item.reject(err);
          this._startTrapDrain(db);
          break;
        }
        item.reject(err);
      } finally {
        db.activeCancelToken = null;
        db.activeCancelObserved = false;
      }
    }
    db.running = false;
  }

  /** Execute one ADMQ call on db.bridge; throws with details.trapped=true on Wasm trap. */
  _execEngine(db, op, body) {
    if (db.trapped || db.closed || !db.bridge) {
      throw new AlienDBError('handle-poisoned', 'database handle is poisoned or closed');
    }
    const res = db.bridge.exec(op, body, { throwOnError: false });
    if (res.status !== 0) {
      const code = errorCodeFromStatus(res.status);
      // Storage Design §7.4: invalidate cached space sample on refused allocation!
      if (code === 'storage-full' || code === 'maintenance-required') {
        this.adapter.invalidateSpaceSample();
      }
      const msg = typeof res.body === 'string' ? res.body : `engine error status ${res.status}`;
      throw new AlienDBError(code, msg, res.status);
    }
    return res.body;
  }

  /**
   * Storage Design §9 Trap Drain:
   * 1. Complete pending calls with `unknown-outcome`, stop dispatching new storage work.
   * 2. Await all in-flight storage ops to settle (still holding lock & memory reservation!).
   * 3. In `full`/`normal` mode, flush every log where appendedLsn > flushedLsn, or emit
   *    `durability-lost` for [flushedLsn+1, appendedLsn] to still-open observers. In `none` mode, 0 flushes.
   * 4. End all observation streams.
   * 5. Close all OPFS handles and drop the WasmBridge / WebAssembly.Instance.
   * 6. Release Web Lock, then release memory reservation & slot.
   */
  _startTrapDrain(db) {
    if (db.drainPromise) return db.drainPromise;
    db.trapped = true;
    db.draining = true;

    // Complete every queued pending call with `unknown-outcome`.
    while (db.pendingQueue.length > 0) {
      const pending = db.pendingQueue.shift();
      pending.reject(
        new AlienDBError('unknown-outcome', 'database engine trapped; operation outcome unknown'),
      );
    }

    db.drainPromise = (async () => {
      try {
        // Step 1: await already-dispatched storage ops to settle.
        if (db.inFlightStorageOps.size > 0) {
          await Promise.allSettled(Array.from(db.inFlightStorageOps));
        }

        // Step 2: flush appended frames or emit durability-lost (0 flushes in none mode).
        if (db.durMode !== DUR_MODE_NONE) {
          for (const [logName, ledger] of db.logLedger.entries()) {
            if (ledger.appendedLsn > ledger.flushedLsn) {
              try {
                await db.session.flushFile(logName, { allowDuringDrain: true });
                ledger.flushedLsn = ledger.appendedLsn;
              } catch {
                this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn);
              }
            }
          }
        }

        // Step 3: end observation streams.
        for (const sub of db.subscriptions.values()) {
          try { sub.end('trapped'); } catch { /* ignore */ }
        }
        db.subscriptions.clear();
      } finally {
        // Step 4: close handles, wipe seal state, and drop Wasm instances.
        db.closed = true;
        this._teardownSeal(db);
        if (db.session) db.session.closeHandles();
        if (db.bridge) {
          db.bridge.dispose();
          db.bridge = null;
        }
        // Step 5: release lock, then release memory reservation & slot.
        if (db.session) await db.session.close();
        this._openDbs.delete(db.dbId);
        db.reservation.release();
      }
    })();

    return db.drainPromise;
  }

  /** Wait for an in-progress trap drain to finish (useful in tests & graceful shutdown). */
  async awaitDrain(dbId) {
    const db = this._openDbs.get(dbId);
    if (db && db.drainPromise) {
      await db.drainPromise;
    }
  }

  /** Internal helper for tests/diagnostics: inspect live open DB internals safely. */
  getDbInternalForTest(dbId) {
    return this._openDbs.get(dbId) ?? null;
  }

  // -------------------------------------------------------------------------
  // Data, Query, Search, Vector, Live Subscription & Maintenance Operations
  // -------------------------------------------------------------------------

  async newId(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const body = this._execEngine(db, OP.NEW_ID, [this._randomBytes(8)]);
      return body[0];
    });
  }

  async write(dbId, ops, options = {}) {
    const encodedOps = ops.map(encodeWriteOp);
    const ptMs = options.physicalTimeMs !== undefined ? assertU60(options.physicalTimeMs, 'physicalTimeMs') : 0n;
    const explicitFlush = options.flush;

    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      // Storage Design §5.1 & §7.4: always sample estimate() for every mode (including `none`).
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const reqBody = ptMs > 0n ? [encodedOps, freeBytes, ptMs] : [encodedOps, freeBytes];

      const [lsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.WRITE, reqBody);
      const logName = db.activeLogName;

      // Append frame to active log in LSN order and update shell-owned LSN ledger!
      try {
        const bytesToAppend = db.sealed ? this._sealFrameBytes(db, frameBytes, lsn) : frameBytes;
        await this.trackStorageOp(dbId, db.session.appendLog(logName, bytesToAppend));
        if (db.sealed) {
          db.activeLogOffset += BigInt(bytesToAppend.byteLength);
        }
        const ledger = db.logLedger.get(logName) ?? { appendedLsn: 0n, flushedLsn: 0n };
        if (lsn > ledger.appendedLsn) ledger.appendedLsn = lsn;
        db.logLedger.set(logName, ledger);
      } catch (err) {
        this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
        const ledger = db.logLedger.get(logName);
        if (db.durMode !== DUR_MODE_NONE && ledger && ledger.flushedLsn < ledger.appendedLsn) {
          this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn);
        }
        throw err;
      }

      let pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.PERSISTED, [lsn]);
      if (!pubBody) {
        throw new AlienDBError('unknown-outcome', 'handle retired before write publication');
      }

      const shouldFlush =
        db.durMode !== DUR_MODE_NONE &&
        (db.durMode === DUR_MODE_FULL || Boolean(flushBeforePublish) || explicitFlush === true);

      if (shouldFlush) {
        const ledger = db.logLedger.get(logName);
        const prevFlushed = ledger ? ledger.flushedLsn : 0n;
        try {
          await this.trackStorageOp(dbId, db.session.flushFile(logName));
        } catch (err) {
          this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
          if (ledger && prevFlushed < ledger.appendedLsn) {
            this._emitDurabilityLost(db, logName, prevFlushed + 1n, ledger.appendedLsn);
          }
          throw err;
        }
        pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [lsn]);
        if (!pubBody) {
          throw new AlienDBError('unknown-outcome', 'handle retired before flush publication');
        }
        if (ledger && lsn > ledger.flushedLsn) ledger.flushedLsn = lsn;
      }

      const [publishedLsn, durableFrontier, dirtyIds] = pubBody;
      await this._notifyDirtySubscriptions(db, dirtyIds);

      return {
        lsn,
        publishedLsn,
        durableFrontier,
        dirtySubscriptionIds: dirtyIds,
      };
    });
  }

  /** Explicitly flush the active log of an open database (no-op in `none` mode). */
  async flush(dbId) {
    return await this._enqueue(dbId, async (db) => {
      if (db.durMode === DUR_MODE_NONE) return { flushedLsn: 0n };
      const capIncarnation = db.incarnation;
      const logName = db.activeLogName;
      const ledger = db.logLedger.get(logName);
      if (!ledger || ledger.appendedLsn <= ledger.flushedLsn) {
        return { flushedLsn: ledger ? ledger.flushedLsn : 0n };
      }
      const prevFlushed = ledger.flushedLsn;
      const targetLsn = ledger.appendedLsn;
      try {
        await this.trackStorageOp(dbId, db.session.flushFile(logName));
      } catch (err) {
        this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
        if (prevFlushed < targetLsn) {
          this._emitDurabilityLost(db, logName, prevFlushed + 1n, targetLsn);
        }
        throw err;
      }
      const pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [targetLsn]);
      if (pubBody) {
        if (targetLsn > ledger.flushedLsn) ledger.flushedLsn = targetLsn;
        await this._notifyDirtySubscriptions(db, pubBody[2]);
      }
      return { flushedLsn: ledger.flushedLsn };
    });
  }

  async get(dbId, tableId, pk) {
    const tid = assertI61(tableId, 'tableId');
    const pk61 = assertI61(pk, 'pk');
    return await this._enqueue(dbId, async (db) => {
      const [found, rowMv] = this._execEngine(db, OP.GET, [tid, pk61]);
      if (!found || rowMv === null) return null;
      return { pk: rowMv[0], values: rowMv[1] };
    });
  }

  async query(dbId, spec) {
    const qmv = encodeQuerySpec(spec);
    return await this._enqueue(dbId, async (db) => {
      const body = this._execEngine(db, OP.QUERY, qmv);
      return decodeQueryBody(body);
    });
  }

  async search(dbId, req) {
    const tid = assertI61(req.tableId, 'search.tableId');
    const k = assertI61(req.k, 'search.k');
    const q = req.query;
    const allPrefix = Boolean(req.allPrefix);
    const unrankedOnly = Boolean(req.unrankedOnly);
    return await this._enqueue(dbId, async (db) => {
      const [handleId, lsn, hitsOrPks, cacheHit, indexGen] = this._execEngine(db, OP.SEARCH, [
        tid,
        q,
        k,
        allPrefix,
        unrankedOnly,
      ]);
      if (unrankedOnly) {
        return { handleId, lsn, hits: [], pks: hitsOrPks, cacheHit, indexGen };
      }
      const hits = hitsOrPks.map((h) => ({ pk: h[0], score: h[1] }));
      return { handleId, lsn, hits, cacheHit, indexGen };
    });
  }

  async vectorSearch(dbId, req) {
    const sid = assertI61(req.structId, 'vectorSearch.structId');
    const k = assertI61(req.k, 'vectorSearch.k');
    const ef = assertI61(req.efSearch ?? 64n, 'vectorSearch.efSearch');
    const exact = Boolean(req.exact);
    const allowedPks = req.allowedPks ? req.allowedPks.map((p) => assertI61(p, 'allowedPk')) : null;
    const bm25Pks = req.bm25Pks ? req.bm25Pks.map((p) => assertI61(p, 'bm25Pk')) : null;
    const rrfK = req.rrfK ?? 60.0;
    return await this._enqueue(dbId, async (db) => {
      const [hitsMv] = this._execEngine(db, OP.VECTOR_SEARCH, [
        sid,
        req.vector,
        k,
        ef,
        exact,
        allowedPks,
        bm25Pks,
        rrfK,
      ]);
      return hitsMv.map((h) => ({ pk: h[0], score: h[1] }));
    });
  }

  async maintain(dbId, args) {
    // Synchronously snapshot & freeze args BEFORE checking blocked actions {1, 2, 30} and BEFORE enqueueing,
    // so mutating the caller's array while queued can never smuggle action 1, 2, or 30 past the guard (spec §3.3).
    const snapshot = cloneMvSnapshot(args);
    if (Array.isArray(snapshot) && snapshot.length > 0) {
      const act = snapshot[0];
      if (act === 1n || act === 2n || act === 30n || act === 1 || act === 2 || act === 30) {
        throw new AlienDBError(
          'bad-arg',
          'raw checkpoint/rotate/set-seg-format maintain actions are disallowed; use dedicated SDK methods',
        );
      }
    }
    return await this._enqueue(dbId, async (db) => {
      return this._execEngine(db, OP.MAINTAIN, snapshot);
    });
  }

  /** Dedicated queued runtime seg-format policy setter (OP-MAINTAIN action 30 [30, fmt, free_bytes]). */
  async setSegFormat(dbId, fmt) {
    const numFmt = fmt === 1 || fmt === 1n ? 1 : (fmt === 2 || fmt === 2n ? 2 : 0);
    if (numFmt !== 1 && numFmt !== 2) {
      throw new AlienDBError('bad-arg', `invalid segFormat: ${String(fmt)}`);
    }
    return await this._enqueue(dbId, async (db) => {
      if (db.sealed && numFmt === 2) {
        throw new AlienDBError('bad-arg', 'ADMS v2 is disallowed on sealed databases');
      }
      const freeBytes = await this.adapter.sampleFreeSpace(true);
      this._execEngine(db, OP.MAINTAIN, [30n, BigInt(numFmt), freeBytes]);
      return { segFormat: numFmt };
    });
  }

  /** Bounded 64 KiB chunked OPFS readback validator for unsealed ADMS v1/v2 ROWS and v1 REGISTERS (spec §3.2). */
  async _verifyUnsealedCkptReadback(session, segName, expLen, expCrc, expKind = 2, expFmt = 1) {
    const ent = await session._acquireHandle(segName, false);
    const sh = ent.handle;
    const totalSize = sh.getSize();
    if (totalSize !== expLen || expLen < ADMS_MIN_BYTES || expLen > ADMS_V2_MAX_FILE_BYTES) {
      throw new AlienDBError('database-corrupt', `checkpoint readback size mismatch for ${segName}`);
    }
    const readExact = (off, len) => {
      const buf = new Uint8Array(len);
      const n = sh.read(buf, { at: off });
      if (n !== len) {
        throw new AlienDBError('database-corrupt', `checkpoint readback short read at ${off} for ${segName}`);
      }
      return buf;
    };
    const hdr = readExact(0, 80);
    if (hdr[0] !== 0x41 || hdr[1] !== 0x44 || hdr[2] !== 0x4d || hdr[3] !== 0x53 ||
        hdr[8] !== expKind || hdr[9] !== 0 || hdr[10] !== 0 || hdr[11] !== 0) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad ADMS header for ${segName}`);
    }
    const ver = u32LELocal(hdr, 4);
    const payLen = Number(u64LELocal(hdr, 64));
    if (ver !== expFmt || !Number.isSafeInteger(payLen) || payLen < 0 || payLen > 67108864) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad version/payload length for ${segName}`);
    }
    if (expKind === 2 && payLen < 24) {
      throw new AlienDBError('database-corrupt', `checkpoint readback empty/truncated ADRS payload for ${segName}`);
    }
    const chunkBuf = new Uint8Array(65536);
    if (ver === 1) {
      if (expLen !== 84 + payLen || expLen > ADMS_MAX_FILE_BYTES) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v1 length mismatch for ${segName}`);
      }
      let running = crc32cUpdate(0, hdr, 0, 80);
      let off = 0;
      while (off < payLen) {
        const want = Math.min(65536, payLen - off);
        const view = chunkBuf.subarray(0, want);
        const got = sh.read(view, { at: 80 + off });
        if (got !== want) {
          throw new AlienDBError('database-corrupt', `checkpoint readback short chunk for ${segName}`);
        }
        running = crc32cUpdate(running, view, 0, want);
        off += want;
      }
      const tr = readExact(80 + payLen, 4);
      const stored = u32LELocal(tr, 0);
      if (running !== stored || running !== (expCrc >>> 0)) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v1 3-way CRC mismatch for ${segName}`);
      }
    } else if (ver === 2 && expKind === 2) {
      const nb = payLen === 0 ? 0 : ((payLen + 65535) >>> 16);
      const wantLen = ADMS_V2_MIN_BYTES + payLen + 4 * nb;
      const ftLen = 20 + 4 * nb;
      if (expLen !== wantLen || expLen > ADMS_V2_MAX_FILE_BYTES) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v2 length mismatch for ${segName}`);
      }
      const footer = readExact(80 + payLen, ftLen);
      if (footer[0] !== 0x41 || footer[1] !== 0x44 || footer[2] !== 0x4d || footer[3] !== 0x42 ||
          u32LELocal(footer, 4) !== 65536 || u32LELocal(footer, 8) !== nb || u32LELocal(footer, 12) !== 0) {
        throw new AlienDBError('database-corrupt', `checkpoint readback bad ADMB footer for ${segName}`);
      }
      const metaCrc = crc32cUpdate(crc32cUpdate(0, hdr, 0, 80), footer, 0, ftLen - 4);
      const stored = u32LELocal(footer, ftLen - 4);
      if (metaCrc !== stored || metaCrc !== (expCrc >>> 0)) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v2 3-way meta CRC mismatch for ${segName}`);
      }
      for (let b = 0; b < nb; b++) {
        const boff = b * 65536;
        const blen = Math.min(65536, payLen - boff);
        const view = chunkBuf.subarray(0, blen);
        const got = sh.read(view, { at: 80 + boff });
        if (got !== blen) {
          throw new AlienDBError('database-corrupt', `checkpoint readback short block ${b} for ${segName}`);
        }
        const gotB = crc32c(view, 0, blen);
        const wantB = u32LELocal(footer, 16 + b * 4);
        if (gotB !== wantB) {
          throw new AlienDBError('database-corrupt', `checkpoint readback block ${b} CRC mismatch for ${segName}`);
        }
      }
    } else {
      throw new AlienDBError('database-corrupt', `checkpoint readback unknown ADMS version ${ver}`);
    }
    if (expKind === 2 && !verifyAdrsFullStructSh(sh, payLen, chunkBuf)) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad ADRS directory/PK/offset structure for ${segName}`);
    }
    // Strict EOF check (0 trailing bytes past expLen).
    const tailProbe = new Uint8Array(1);
    if (sh.read(tailProbe, { at: expLen }) !== 0) {
      throw new AlienDBError('database-corrupt', `checkpoint readback trailing bytes past EOF for ${segName}`);
    }
  }

  async _pumpStagedFrame(db, dbId, capIncarnation, stageLsn, frameBytes, flushBeforePublish, explicitFlush = false) {
    const logName = db.activeLogName;
    try {
      const bytesToAppend = db.sealed ? this._sealFrameBytes(db, frameBytes, stageLsn) : frameBytes;
      await this.trackStorageOp(dbId, db.session.appendLog(logName, bytesToAppend));
      if (db.sealed) {
        db.activeLogOffset += BigInt(bytesToAppend.byteLength);
      }
      const ledger = db.logLedger.get(logName) ?? { appendedLsn: 0n, flushedLsn: 0n };
      if (stageLsn > ledger.appendedLsn) ledger.appendedLsn = stageLsn;
      db.logLedger.set(logName, ledger);
    } catch (err) {
      this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
      const ledger = db.logLedger.get(logName);
      if (db.durMode !== DUR_MODE_NONE && ledger && ledger.flushedLsn < ledger.appendedLsn) {
        this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn);
      }
      throw err;
    }

    let pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.PERSISTED, [stageLsn]);
    if (!pubBody) {
      throw new AlienDBError('unknown-outcome', 'handle retired before publication');
    }

    const shouldFlush =
      db.durMode !== DUR_MODE_NONE &&
      (db.durMode === DUR_MODE_FULL || Boolean(flushBeforePublish) || explicitFlush === true);

    if (shouldFlush) {
      const ledger = db.logLedger.get(logName);
      const prevFlushed = ledger ? ledger.flushedLsn : 0n;
      try {
        await this.trackStorageOp(dbId, db.session.flushFile(logName));
      } catch (err) {
        this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
        if (ledger && prevFlushed < ledger.appendedLsn) {
          this._emitDurabilityLost(db, logName, prevFlushed + 1n, ledger.appendedLsn);
        }
        throw err;
      }
      pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [stageLsn]);
      if (!pubBody) {
        throw new AlienDBError('unknown-outcome', 'handle retired before flush publication');
      }
      if (ledger && stageLsn > ledger.flushedLsn) ledger.flushedLsn = stageLsn;
    }

    await this._notifyDirtySubscriptions(db, pubBody[2]);
    return pubBody;
  }

  /** Abandon a pre-manifest checkpoint (actions 3 + 4); never called after manifest write. */
  async _abandonCheckpoint(db, dbId, capIncarnation, segName, regSegName) {
    try {
      this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [3n]);
    } catch (abErr) {
      if (this._isTrapError(db, abErr)) throw abErr;
    }
    const filesToDrop = [];
    if (segName) filesToDrop.push(segName);
    if (regSegName) filesToDrop.push(regSegName);
    const reclaimed = await this._deleteObsoleteFiles(db.session, db.activeLogName, filesToDrop);
    try {
      this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [4n, reclaimed]);
    } catch (doneErr) {
      if (this._isTrapError(db, doneErr)) throw doneErr;
    }
  }

  /** Execute complete durable checkpoint protocol (OP-MAINTAIN -> OPFS segments -> OP-WRITTEN -> manifest -> cleanup). */
  async maintainCheckpoint(dbId, { cancelToken = null } = {}) {
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      const doFlush = db.durMode !== DUR_MODE_NONE;
      const WEB_CHUNK_BYTES = 1048576;

      if (db.activeCancelObserved) {
        throw new AlienDBError('aborted', 'checkpoint cancelled before start');
      }

      // Flush pending appended log frames first so published == durable (required for uniform quiescent guard).
      if (doFlush) {
        const logName = db.activeLogName;
        const ledger = db.logLedger.get(logName);
        if (ledger && ledger.appendedLsn > ledger.flushedLsn) {
          const prevFlushed = ledger.flushedLsn;
          const targetLsn = ledger.appendedLsn;
          try {
            await this.trackStorageOp(dbId, db.session.flushFile(logName));
          } catch (err) {
            this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
            if (prevFlushed < targetLsn) {
              this._emitDurabilityLost(db, logName, prevFlushed + 1n, targetLsn);
            }
            throw err;
          }
          const flBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [targetLsn]);
          if (flBody) {
            if (targetLsn > ledger.flushedLsn) ledger.flushedLsn = targetLsn;
            await this._notifyDirtySubscriptions(db, flBody[2]);
          }
        }
      }

      if (db.activeCancelObserved) {
        throw new AlienDBError('aborted', 'checkpoint cancelled before engine start');
      }

      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const ckptId = db.nextCkptId ?? 1n;
      const [segName, segBytes, targetSlotBg, manifestGen, manifestBytes, regSegName, regSegBytes] =
        this._execEngine(db, OP.MAINTAIN, [1n, ckptId, freeBytes]);
      // Advance attempt ID immediately upon engine acceptance (Design §6.2).
      db.nextCkptId = ckptId + 1n;

      const hasRegSeg = typeof regSegName === 'string' && regSegName.length > 0;
      const expSegMeta = findManifestSegMeta(manifestBytes, segName);
      const expRegMeta = hasRegSeg ? findManifestSegMeta(manifestBytes, regSegName) : null;
      const pendingFeatFlags = (manifestBytes[18] | (manifestBytes[19] << 8));
      const pendingRowFmt = (pendingFeatFlags & 1) !== 0 ? 2 : 1;
      if (!expSegMeta || (hasRegSeg && !expRegMeta)) {
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw new AlienDBError('protocol-error', `manifest missing SegEntry metadata for ${segName}`);
      }
      let segToWrite = segBytes;
      let regToWrite = regSegBytes;
      let manToWrite = manifestBytes;
      try {
        const readStreamedToBuf = async (name, label) => {
          let off = 0;
          let expTot = -1;
          let buf = null;
          let done = false;
          while (!done) {
            await new Promise((r) => setTimeout(r, 0));
            if (db.activeCancelObserved) {
              throw new AlienDBError('aborted', `checkpoint cancelled during ${label} streaming`);
            }
            const [chBytes, totLenBg, chDone] = this._execEngine(
              db,
              OP.CHECKPOINT_READ_CHUNK,
              [name, BigInt(off), BigInt(WEB_CHUNK_BYTES)],
            );
            const totLen = Number(totLenBg);
            if (!Number.isSafeInteger(totLen) || totLen <= 0 || totLen > ADMS_MAX_FILE_BYTES) {
              throw new AlienDBError('protocol-error', `invalid streamed ${label} total length ${totLen}`);
            }
            if (expTot < 0) {
              expTot = totLen;
              buf = new Uint8Array(expTot);
            } else if (totLen !== expTot) {
              throw new AlienDBError('protocol-error', `streamed ${label} total length changed`);
            }
            done = Boolean(chDone);
            if (chBytes.length === 0 && !done) {
              throw new AlienDBError('protocol-error', `zero-length non-final chunk for ${name}`);
            }
            if (chBytes.length > 0) {
              if (off + chBytes.length > expTot) {
                throw new AlienDBError('protocol-error', `streamed ${label} exceeded total length`);
              }
              buf.set(chBytes, off);
              off += chBytes.length;
            }
          }
          if (expTot <= 0 || off !== expTot) {
            throw new AlienDBError('protocol-error', `truncated streamed ${label} (${off} !== ${expTot})`);
          }
          return buf;
        };

        const streamToFile = async (name, label) => {
          let off = 0;
          let expTot = -1;
          let done = false;
          while (!done) {
            await new Promise((r) => setTimeout(r, 0));
            if (db.activeCancelObserved) {
              throw new AlienDBError('aborted', `checkpoint cancelled during ${label} streaming`);
            }
            const [chBytes, totLenBg, chDone] = this._execEngine(
              db,
              OP.CHECKPOINT_READ_CHUNK,
              [name, BigInt(off), BigInt(WEB_CHUNK_BYTES)],
            );
            const totLen = Number(totLenBg);
            if (!Number.isSafeInteger(totLen) || totLen <= 0 || totLen > ADMS_V2_MAX_FILE_BYTES) {
              throw new AlienDBError('protocol-error', `invalid streamed ${label} total length ${totLen}`);
            }
            if (expTot < 0) expTot = totLen;
            else if (totLen !== expTot) {
              throw new AlienDBError('protocol-error', `streamed ${label} total length changed`);
            }
            done = Boolean(chDone);
            if (chBytes.length === 0 && !done) {
              throw new AlienDBError('protocol-error', `zero-length non-final chunk for ${name}`);
            }
            if (chBytes.length > 0) {
              if (off + chBytes.length > expTot) {
                throw new AlienDBError('protocol-error', `streamed ${label} exceeded total length`);
              }
              await this.trackStorageOp(dbId, db.session.writeFileChunk(name, off, chBytes));
              off += chBytes.length;
            }
          }
          if (expTot <= 0 || off !== expTot) {
            throw new AlienDBError('protocol-error', `truncated streamed ${label} (${off} !== ${expTot})`);
          }
        };

        if (db.sealed) {
          // Stream plaintext > 3 MiB before sealing (Opus C2; Sol #10).
          const plainSeg = segBytes.length > 0 ? segBytes : await readStreamedToBuf(segName, 'segment');
          if (!verifySealedInnerV1(plainSeg, expSegMeta.length, expSegMeta.crc32c, 2)) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 mismatch for ${segName}`);
          }
          const plainReg = hasRegSeg
            ? (regSegBytes.length > 0 ? regSegBytes : await readStreamedToBuf(regSegName, 'register'))
            : null;
          if (hasRegSeg && !verifySealedInnerV1(plainReg, expRegMeta.length, expRegMeta.crc32c, 3)) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADRG v1 mismatch for ${regSegName}`);
          }
          let sSalt = null;
          let rSalt = null;
          let mSalt = null;
          const sealedKind = sealSegKindFromAdms(plainSeg, sealSegKindFromName(segName));
          const sealedRegKind = hasRegSeg ? sealSegKindFromAdms(plainReg, sealSegKindFromName(regSegName)) : 3;
          try {
            sSalt = this._randomNonZeroSalt24();
            segToWrite = db.sealBridge.sealSegment(
              db.sealKr,
              sealedKind,
              segName,
              sSalt,
              plainSeg,
              65536,
            );
            if (hasRegSeg) {
              rSalt = this._randomNonZeroSalt24();
              regToWrite = db.sealBridge.sealSegment(
                db.sealKr,
                sealedRegKind,
                regSegName,
                rSalt,
                plainReg,
                65536,
              );
            }
            mSalt = this._randomNonZeroSalt24();
            manToWrite = db.sealBridge.sealManifest(db.sealKr, manifestBytes, mSalt, db.sealLogs);
          } finally {
            if (sSalt) sSalt.fill(0);
            if (rSalt) rSalt.fill(0);
            if (mSalt) mSalt.fill(0);
          }
          await this.trackStorageOp(dbId, db.session.writeFile(segName, segToWrite, { truncate: true }));
          if (doFlush) {
            await this.trackStorageOp(dbId, db.session.flushFile(segName));
          }
          if (typeof this._ckptPostFlushHook === 'function') {
            await this._ckptPostFlushHook(db.session, segName, true);
          }
          // Mandatory pre-publication authenticated ADME v1 readback (spec §3.2/§3.6).
          const ctBack = await db.session.readFile(segName);
          if (ctBack.byteLength !== segToWrite.byteLength) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint readback size mismatch for ${segName}`);
          }
          const ptBack = db.sealBridge.openSegment(db.sealKr, sealedKind, segName, ctBack);
          if (!verifySealedInnerV1(ptBack, expSegMeta.length, expSegMeta.crc32c, 2)) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 readback mismatch for ${segName}`);
          }
          if (hasRegSeg) {
            await this.trackStorageOp(dbId, db.session.writeFile(regSegName, regToWrite, { truncate: true }));
            if (doFlush) {
              await this.trackStorageOp(dbId, db.session.flushFile(regSegName));
            }
            if (typeof this._ckptPostFlushHook === 'function') {
              await this._ckptPostFlushHook(db.session, regSegName, true);
            }
            // Mandatory pre-publication authenticated ADME v1 readback for ADRG register segment (Sol #5).
            const regCtBack = await db.session.readFile(regSegName);
            if (regCtBack.byteLength !== regToWrite.byteLength) {
              throw new AlienDBError('database-corrupt', `sealed ADRG readback size mismatch for ${regSegName}`);
            }
            const regPtBack = db.sealBridge.openSegment(db.sealKr, sealedRegKind, regSegName, regCtBack);
            if (!verifySealedInnerV1(regPtBack, expRegMeta.length, expRegMeta.crc32c, 3)) {
              throw new AlienDBError('database-corrupt', `sealed ADRG inner v1 readback mismatch for ${regSegName}`);
            }
          }
        } else {
          if (segBytes.length > 0) {
            await this.trackStorageOp(dbId, db.session.writeFile(segName, segToWrite, { truncate: true }));
          } else {
            await streamToFile(segName, 'segment');
          }
          if (doFlush) {
            await this.trackStorageOp(dbId, db.session.flushFile(segName));
          }
          if (typeof this._ckptPostFlushHook === 'function') {
            await this._ckptPostFlushHook(db.session, segName, false);
          }
          // Mandatory bounded 64 KiB chunked OPFS readback verification strictly BEFORE OP-WRITTEN & manifest write!
          await this._verifyUnsealedCkptReadback(
            db.session, segName, expSegMeta.length, expSegMeta.crc32c, 2, pendingRowFmt,
          );
          if (hasRegSeg) {
            if (regSegBytes.length > 0) {
              await this.trackStorageOp(dbId, db.session.writeFile(regSegName, regToWrite, { truncate: true }));
            } else {
              await streamToFile(regSegName, 'register');
            }
            if (doFlush) {
              await this.trackStorageOp(dbId, db.session.flushFile(regSegName));
            }
            if (typeof this._ckptPostFlushHook === 'function') {
              await this._ckptPostFlushHook(db.session, regSegName, false);
            }
            // Mandatory unsealed ADRG pre-publication readback (3-way CRC + strict EOF; Sol #5).
            await this._verifyUnsealedCkptReadback(
              db.session, regSegName, expRegMeta.length, expRegMeta.crc32c, 3, 1,
            );
          }
        }
        // Final best-effort cancellation check strictly BEFORE the first manifest slot write starts!
        await new Promise((r) => setTimeout(r, 0));
        if (db.activeCancelObserved) {
          throw new AlienDBError('aborted', 'checkpoint cancelled before manifest write');
        }
      } catch (err) {
        if (this._isTrapError(db, err)) throw err;
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw err;
      }

      let writtenBody;
      try {
        writtenBody = this.deliverStorageReport(dbId, capIncarnation, OP.WRITTEN, null);
      } catch (err) {
        if (this._isTrapError(db, err)) throw err;
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw err;
      }
      if (!writtenBody) {
        throw new AlienDBError('unknown-outcome', 'handle retired before OP-WRITTEN');
      }

      // Publish manifest slot. NEVER delete segments on failure: manifest outcome is ambiguous!
      try {
        await this.trackStorageOp(
          dbId,
          db.session.writeManifestSlot(Number(targetSlotBg), manToWrite, doFlush),
        );
      } catch (err) {
        try {
          this.deliverStorageReport(dbId, capIncarnation, OP.MANIFEST_FAILED, [manifestGen]);
        } catch (mfErr) {
          if (this._isTrapError(db, mfErr)) throw mfErr;
        }
        throw err;
      }

      const pubRes = this.deliverStorageReport(dbId, capIncarnation, OP.MANIFEST_PUBLISHED, [manifestGen]);
      if (!pubRes) {
        throw new AlienDBError('unknown-outcome', 'handle retired before OP-MANIFEST-PUBLISHED');
      }

      const obsoleteFiles = Array.isArray(pubRes[0]) ? pubRes[0] : [];
      const deletedBytes = await this._deleteObsoleteFiles(db.session, db.activeLogName, obsoleteFiles);
      if (obsoleteFiles.length > 0 || db.hasMoreObsolete) {
        try {
          this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [5n, deletedBytes, Boolean(db.hasMoreObsolete)]);
        } catch (obsErr) {
          if (this._isTrapError(db, obsErr)) throw obsErr;
        }
      }

      db.manifestGeneration = manifestGen;
      return {
        checkpointId: ckptId,
        manifestGen,
        manifestGeneration: manifestGen,
        segmentName: segName,
        registerSegmentName: hasRegSeg ? regSegName : null,
        obsoleteFiles,
      };
    }, { cancelToken });
  }

  async syncCreateGroup(dbId, groupId) {
    const gid61 = assertI61(groupId, 'groupId');
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const [gid, lsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.SYNC_CREATE_GROUP, [
        gid61,
        freeBytes,
      ]);
      if (lsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, capIncarnation, lsn, frameBytes, flushBeforePublish);
      }
      return { groupId: gid, lsn, flushBeforePublish: Boolean(flushBeforePublish) };
    });
  }

  async syncJoin(dbId, groupId) {
    const gid61 = assertI61(groupId, 'groupId');
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const [gid, lsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.SYNC_JOIN, [
        gid61,
        freeBytes,
      ]);
      if (lsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, capIncarnation, lsn, frameBytes, flushBeforePublish);
      }
      return { groupId: gid, lsn, flushBeforePublish: Boolean(flushBeforePublish) };
    });
  }

  async syncPass(dbId, peerId, passId, budgetRoundTrips = 16n) {
    const pid = assertI61(passId, 'passId');
    const bud = assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      if (db.sealed && (!db.sealBridge || db.sealKr < 1n)) {
        throw new AlienDBError('unsupported-profile', 'sealed sync requires active seal keyring');
      }
      const [kind, wire, clockSkew, stageLsn, frameBytes, flushBeforePublish] = this._execEngine(
        db,
        OP.SYNC_PASS,
        [peerId, pid, bud],
      );
      if (stageLsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, capIncarnation, stageLsn, frameBytes, flushBeforePublish);
      }
      let outWire = wire ?? null;
      if (db.sealed && outWire && outWire.byteLength > 0) {
        const salt = this._randomNonZeroSalt24();
        try {
          outWire = db.sealBridge.sealSync(db.sealKr, 1, salt, outWire);
        } finally {
          salt.fill(0);
        }
      }
      return {
        kind,
        wire: outWire,
        clockSkew: Boolean(clockSkew),
        stageLsn,
      };
    });
  }

  async syncStep(dbId, req) {
    const role = assertI61(req.role, 'syncStep.role');
    if (role !== 0n && role !== 1n) {
      throw new AlienDBError('bad-argument', `syncStep.role must be 0 or 1 (got ${role})`);
    }
    const ptMs = assertU60(req.physicalTimeMs ?? 0n, 'syncStep.physicalTimeMs');
    const maxRespRows = assertI61(req.maxRespRows ?? 256n, 'syncStep.maxRespRows');
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation;
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      let inWire = req.wire;
      let outDir = null;
      if (db.sealed) {
        if (req.sealed === false) {
          throw new AlienDBError('unsupported-profile', 'plaintext sync is forbidden on sealed databases');
        }
        if (!db.sealBridge || db.sealKr < 1n) {
          throw new AlienDBError('unsupported-profile', 'sealed sync requires active seal keyring');
        }
        const inDir = req.inDirection ?? (role === 0n ? 1 : 2);
        outDir = req.outDirection ?? (role === 0n ? 2 : 1);
        if ((inDir !== 1 && inDir !== 2) || (outDir !== 1 && outDir !== 2)) {
          throw new AlienDBError('unsupported-profile', 'invalid ADME v1 sync direction');
        }
        inWire = db.sealBridge.openSync(db.sealKr, inDir, req.wire);
      } else if (req.sealed === true) {
        throw new AlienDBError('unsupported-profile', 'sealed sync requested on unsealed database');
      }
      const [elem0, elem1, clockSkew, stageLsn, frameBytes, flushBeforePublish] = this._execEngine(
        db,
        OP.SYNC_STEP,
        [role, req.peerId, inWire, ptMs, maxRespRows, freeBytes],
      );
      if (stageLsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, capIncarnation, stageLsn, frameBytes, flushBeforePublish);
      }
      if (role === 0n) {
        let respWire = elem0 ?? null;
        if (db.sealed && respWire && respWire.byteLength > 0) {
          const salt = this._randomNonZeroSalt24();
          try {
            respWire = db.sealBridge.sealSync(db.sealKr, outDir, salt, respWire);
          } finally {
            salt.fill(0);
          }
        }
        return {
          role: 0n,
          responseWire: respWire,
          changed: Boolean(elem1),
          clockSkew: Boolean(clockSkew),
          stageLsn,
        };
      }
      let nextWire = elem1 ?? null;
      if (db.sealed && nextWire && nextWire.byteLength > 0) {
        const salt = this._randomNonZeroSalt24();
        try {
          nextWire = db.sealBridge.sealSync(db.sealKr, outDir, salt, nextWire);
        } finally {
          salt.fill(0);
        }
      }
      return {
        role: 1n,
        kind: elem0,
        wire: nextWire,
        clockSkew: Boolean(clockSkew),
        stageLsn,
      };
    });
  }

  async syncAbort(dbId, peerId) {
    return await this._enqueue(dbId, async (db) => {
      const [remainingPasses] = this._execEngine(db, OP.SYNC_ABORT, [peerId]);
      return { remainingPasses };
    });
  }

  async syncSeal(dbId, direction, rawAdmc) {
    return await this._enqueue(dbId, async (db) => {
      if (!db.sealed || !db.sealBridge || db.sealKr < 1n) {
        throw new AlienDBError('unsupported-profile', 'database is not opened with ADME v1 seal');
      }
      const salt = this._randomNonZeroSalt24();
      try {
        return db.sealBridge.sealSync(db.sealKr, direction, salt, rawAdmc);
      } finally {
        salt.fill(0);
      }
    });
  }

  async syncOpen(dbId, expectedDir, sealedEnv) {
    return await this._enqueue(dbId, async (db) => {
      if (!db.sealed || !db.sealBridge || db.sealKr < 1n) {
        throw new AlienDBError('unsupported-profile', 'database is not opened with ADME v1 seal');
      }
      return db.sealBridge.openSync(db.sealKr, expectedDir, sealedEnv);
    });
  }

  async stats(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const body = this._execEngine(db, OP.STATS, null);
      if (body.length === 2 && Array.isArray(body[0]) && Array.isArray(body[1])) {
        const [s1, s2] = body;
        return {
          phase: s1[0],
          profile: s1[1],
          durMode: s1[2],
          durClass: s1[3],
          readOnly: s1[4],
          poisoned: s1[5],
          publishedLsn: s1[6],
          durableFrontier: s1[7],
          cutLsn: s2[0],
          nextLsn: s2[1],
          manifestGen: s2[2],
          activeLogSeq: s2[3],
          liveBytes: s2[4],
          dirtySubscriptions: s2[5],
        };
      }
      return {
        phase: body[0],
        profile: body[1],
        durMode: body[2],
        durClass: body[3],
        readOnly: body[4],
        poisoned: body[5],
        publishedLsn: 0n,
        durableFrontier: 0n,
        cutLsn: 0n,
        nextLsn: 0n,
        manifestGen: 0n,
        activeLogSeq: 0n,
        liveBytes: 0n,
        dirtySubscriptions: 0n,
      };
    });
  }

  async poll(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const [dirtyIds, poisoned, readOnly, rebuildFencePending] = this._execEngine(db, OP.POLL, null);
      return { dirtyIds, poisoned, readOnly, rebuildFencePending };
    });
  }

  async subscribe(dbId, spec, observer) {
    const tids = spec.targetTableIds.map((t) => assertI61(t, 'targetTableId'));
    const sids = (spec.targetStructIds ?? []).map((s) => assertI61(s, 'targetStructId'));
    const qmv = encodeQuerySpec(spec.query);
    return await this._enqueue(dbId, async (db) => {
      const [subId, lsn, initMv] = this._execEngine(db, OP.SUBSCRIBE, [tids, sids, qmv]);
      const result = decodeQueryBody(initMv);
      db.subscriptions.set(subId, observer);
      observer.emit({ type: 'initial', subscriptionId: subId, lsn, result });
      return { subscriptionId: subId, lsn, result };
    });
  }

  async unsubscribe(dbId, subId) {
    const sid = assertI61(subId, 'subId');
    const db = this._openDbs.get(dbId);
    if (!db || db.closed || db.trapped) return;
    const obs = db.subscriptions.get(sid);
    db.subscriptions.delete(sid);
    if (obs) {
      try { obs.end('unsubscribed'); } catch { /* ignore */ }
    }
    try {
      await this._enqueue(dbId, async (d) => {
        this._execEngine(d, OP.UNSUBSCRIBE, [sid]);
      });
    } catch {
      // Ignore if DB closed/trapped concurrently.
    }
  }

  async _notifyDirtySubscriptions(db, dirtyIds) {
    if (!Array.isArray(dirtyIds) || dirtyIds.length === 0) return;
    for (const subId of dirtyIds) {
      const obs = db.subscriptions.get(subId);
      if (!obs) continue;
      try {
        const [changed, lsn, resMv] = this._execEngine(db, OP.SUBSCRIPTION_RESULT, [subId]);
        if (changed) {
          obs.emit({ type: 'update', subscriptionId: subId, lsn, result: decodeQueryBody(resMv) });
        }
      } catch (err) {
        if ((err instanceof AlienDBError && err.details?.trapped) || db.bridge?.trapped) {
          throw err;
        }
        // Ignore individual non-trap subscription evaluation failure during broadcast.
      }
    }
  }

  async close(dbId) {
    const db = this._openDbs.get(dbId);
    if (!db) return;
    if (db.drainPromise) {
      await db.drainPromise;
      return;
    }
    if (db.closePromise) {
      return await db.closePromise;
    }
    if (db.closed) return;

    // Synchronously fence all subsequent admissions before enqueueing close teardown.
    db.closing = true;
    db.closePromise = (async () => {
      let closeDurabilityLostErr = null;
      let toreDown = false;
      const finishTeardown = async (d) => {
        if (toreDown) return;
        toreDown = true;
        if (d.inFlightStorageOps.size > 0) {
          await Promise.allSettled(Array.from(d.inFlightStorageOps));
        }
        d.closed = true;
        for (const sub of d.subscriptions.values()) {
          try { sub.end('closed'); } catch { /* ignore */ }
        }
        d.subscriptions.clear();
        this._teardownSeal(d);
        if (d.bridge) {
          d.bridge.dispose();
          d.bridge = null;
        }
        if (d.session) {
          await d.session.close();
        }
        this._openDbs.delete(dbId);
        d.reservation.release();
      };

      try {
        await this._enqueue(dbId, async (d) => {
          // Await any already-dispatched storage ops before flushing & tearing down.
          if (d.inFlightStorageOps.size > 0) {
            await Promise.allSettled(Array.from(d.inFlightStorageOps));
          }
          // Flush any unflushed frames in normal/full mode on clean close.
          if (d.durMode !== DUR_MODE_NONE && !d.readOnly && !d.session.poisoned) {
            for (const [logName, ledger] of d.logLedger.entries()) {
              if (ledger.appendedLsn > ledger.flushedLsn) {
                const fromLsn = ledger.flushedLsn + 1n;
                const toLsn = ledger.appendedLsn;
                try {
                  await d.session.flushFile(logName);
                  ledger.flushedLsn = ledger.appendedLsn;
                } catch (err) {
                  // On close flush failure, emit durability-lost to observers AND reject close().
                  this._emitDurabilityLost(d, logName, fromLsn, toLsn);
                  if (!closeDurabilityLostErr) {
                    closeDurabilityLostErr = new AlienDBError(
                      'durability-lost',
                      `close flush failed for ${logName} (LSNs ${fromLsn}..${toLsn}): ${err?.message || err}`,
                      { details: { logName, fromLsn, toLsn } },
                    );
                  }
                }
              }
            }
          }
          try {
            this._execEngine(d, OP.MAINTAIN, [6n]);
            this._execEngine(d, OP.MAINTAIN, [7n]);
          } catch (err) {
            if (this._isTrapError(d, err)) {
              throw err;
            }
            // Ignore non-trap close-live failures on already-poisoned handles.
          }
          await finishTeardown(d);
        }, { allowClosing: true });
      } catch {
        // Proceed with trap drain or teardown if queued close task was aborted by trap.
      }

      if (db.drainPromise) {
        await db.drainPromise;
        return;
      }
      if (db.bridge?.trapped) {
        await this._startTrapDrain(db);
        return;
      }
      if (!toreDown && !db.closed) {
        await finishTeardown(db);
      }
      if (closeDurabilityLostErr) {
        throw closeDurabilityLostErr;
      }
    })();

    return await db.closePromise;
  }

  // -------------------------------------------------------------------------
  // Worker MessagePort / DedicatedWorkerGlobalScope RPC Dispatcher
  // -------------------------------------------------------------------------

  attachPort(port) {
    const portId = (this._nextPortId = (this._nextPortId ?? 0) + 1);
    const scopeTok = (tok) => (tok === null || tok === undefined ? null : `${portId}:${tok}`);
    const onMessage = async (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'cancel-checkpoint') {
        this.cancelCheckpoint(msg.dbId, scopeTok(msg.cancelToken));
        return;
      }
      const { id, cmd, args } = msg;
      try {
        let result;
        if (cmd === 'checkCapabilities') {
          result = this.checkCapabilities();
        } else if (cmd === 'setPersisted') {
          this.setPersisted(Boolean(args?.persisted));
          result = { persisted: this._persisted };
        } else if (cmd === 'create') {
          result = await this.create(args);
        } else if (cmd === 'open') {
          result = await this.open(args);
        } else if (cmd === 'destroy') {
          await this.destroy(args.name);
          result = true;
        } else if (cmd === 'newId') {
          result = await this.newId(args.dbId);
        } else if (cmd === 'write') {
          result = await this.write(args.dbId, args.ops, args.options);
        } else if (cmd === 'flush') {
          result = await this.flush(args.dbId);
        } else if (cmd === 'get') {
          result = await this.get(args.dbId, args.tableId, args.pk);
        } else if (cmd === 'query') {
          result = await this.query(args.dbId, args.spec);
        } else if (cmd === 'search') {
          result = await this.search(args.dbId, args.req);
        } else if (cmd === 'vectorSearch') {
          result = await this.vectorSearch(args.dbId, args.req);
        } else if (cmd === 'maintain') {
          result = await this.maintain(args.dbId, args.args);
        } else if (cmd === 'setSegFormat') {
          result = await this.setSegFormat(args.dbId, args.segFormat);
        } else if (cmd === 'maintainCheckpoint') {
          result = await this.maintainCheckpoint(args.dbId, { cancelToken: scopeTok(args.cancelToken) });
        } else if (cmd === 'syncCreateGroup') {
          result = await this.syncCreateGroup(args.dbId, args.groupId);
        } else if (cmd === 'syncJoin') {
          result = await this.syncJoin(args.dbId, args.groupId);
        } else if (cmd === 'syncPass') {
          result = await this.syncPass(args.dbId, args.peerId, args.passId, args.budgetRoundTrips);
        } else if (cmd === 'syncStep') {
          result = await this.syncStep(args.dbId, args.req);
        } else if (cmd === 'syncAbort') {
          result = await this.syncAbort(args.dbId, args.peerId);
        } else if (cmd === 'syncSeal') {
          result = await this.syncSeal(args.dbId, args.direction, args.rawAdmc);
        } else if (cmd === 'syncOpen') {
          result = await this.syncOpen(args.dbId, args.expectedDir, args.sealedEnv);
        } else if (cmd === 'stats') {
          result = await this.stats(args.dbId);
        } else if (cmd === 'poll') {
          result = await this.poll(args.dbId);
        } else if (cmd === 'subscribe') {
          const streamId = args.streamId;
          result = await this.subscribe(args.dbId, args.spec, {
            emit: (event) => port.postMessage({ type: 'stream-event', streamId, event }),
            end: (reason) => port.postMessage({ type: 'stream-end', streamId, reason }),
          });
        } else if (cmd === 'unsubscribe') {
          await this.unsubscribe(args.dbId, args.subId);
          result = true;
        } else if (cmd === 'close') {
          await this.close(args.dbId);
          result = true;
        } else {
          throw new AlienDBError('bad-argument', `unknown worker command: ${cmd}`);
        }
        port.postMessage({ id, ok: true, result });
      } catch (err) {
        port.postMessage({
          id,
          ok: false,
          error: {
            code: err instanceof AlienDBError ? err.code : 'protocol-error',
            message: err instanceof Error ? err.message : String(err),
            status: err instanceof AlienDBError ? err.status : 0,
          },
        });
      }
    };
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage);
      if (typeof port.start === 'function') port.start();
    } else {
      port.onmessage = onMessage;
    }
    return () => {
      if (typeof port.removeEventListener === 'function') {
        port.removeEventListener('message', onMessage);
      } else {
        port.onmessage = null;
      }
    };
  }
}

// Auto-bind when loaded directly as a browser Dedicated Worker script.
if (
  typeof self !== 'undefined' &&
  typeof self.postMessage === 'function' &&
  typeof globalThis.document === 'undefined' &&
  typeof process === 'undefined'
) {
  const defaultHost = new AlienDBWorkerHost();
  defaultHost.attachPort(self);
}
