// tests/web/games_v10_wasm_simd_test.mjs -- Strict fail-closed Wasm32 instruction decoder & execution test.
// 1. Compiles minimal isolated Wasm32 modules (each containing only its search kernel `find-hit-9` or
//    `find-hit-rej` plus a minimal vector-init C-ABI export wrapper `run_pos`/`run_rej`) with SIMD128 and
//    with `--wasm-no-simd`, verifying via a strict fail-closed Wasm instruction decoder, Wasm `name`
//    custom-section lookup, call-graph reachability, and dynamic mutation witnesses (`f64x2.lt->eq` and
//    `i64x2.bitmask->all_true`) that the exact `find-hit-9` body emits and executes both instructions
//    under SIMD128 (and 0 SIMD under `--wasm-no-simd`; 0 `f64x2`/bitmask in `find-hit-rej`).
// 2. Compiles & runs the full `tests/game/test_v10_compiler_soundness.aln` suite on Wasm32 (both SIMD128
//    and `--wasm-no-simd`) in Node V8 and Bun JSC.

import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const ALIEN_BIN = path.join(ROOT, 'build', 'alien');
const SRC_FILE = path.join(ROOT, 'tests', 'game', 'test_v10_compiler_soundness.aln');

// Exact WebAssembly 2.0 SIMD128 zero-immediate sub-opcode set (excludes every reserved hole such as 0x9a).
const VALID_ZERO_IMM_SIMD = new Set([
  14, 15, 16, 17, 18, 19, 20, // swizzle, splats
  ...Array.from({ length: 49 }, (_, i) => 35 + i), // 35..83 comparisons & v128 bitops
  ...Array.from({ length: 60 }, (_, i) => 94 + i), // 94..153 (0x5e..0x99, includes 140=0x8c i16x8.shr_s)
  155, 156, 157, 158, 159, // 0x9b..0x9f
  160, 161, 163, 164, 167, 168, 169, 170, 171, 172, 173, 174, // 0xa0..0xae
  177, 181, 182, 183, 184, 185, 186, 188, 189, 190, 191, // 0xb1..0xbf
  192, 193, 195, 196, 199, 200, 201, 202, 203, 204, 205, 206, // 0xc0..0xce
  209, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, // 0xd1..0xdf
  224, 225, 227, 228, 229, 230, 231, 232, 233, 234, 235, 236, 237, // 0xe0..0xed
  ...Array.from({ length: 17 }, (_, i) => 239 + i), // 239..255 (0xef..0xff)
]);

function readUleb(buf, pos) {
  let val = 0, shift = 0, count = 0;
  while (true) {
    if (pos >= buf.length) throw new Error('truncated ULEB128');
    const b = buf[pos++];
    count++;
    if (count > 5 || (count === 5 && (b & 0xf0) !== 0)) throw new Error('overlong ULEB128');
    val |= (b & 0x7f) << shift;
    if ((b & 0x80) === 0) return [val >>> 0, pos];
    shift += 7;
  }
}

function skipSleb(buf, pos, maxBits, nonNegOnly = false) {
  const maxBytes = Math.ceil(maxBits / 7);
  let count = 0;
  while (true) {
    if (pos >= buf.length) throw new Error('truncated SLEB128');
    const b = buf[pos++];
    count++;
    if (count > maxBytes) throw new Error(`overlong SLEB${maxBits}`);
    if ((b & 0x80) === 0) {
      if (nonNegOnly && (b & 0x40) !== 0) throw new Error(`negative SLEB${maxBits} not allowed`);
      if (count === maxBytes) {
        const remBits = maxBits - (maxBytes - 1) * 7;
        const signBit = 1 << (remBits - 1);
        const hiMask = (~((1 << remBits) - 1)) & 0x7f;
        const expected = (b & signBit) !== 0 ? hiMask : 0;
        if ((b & hiMask) !== expected) throw new Error(`invalid SLEB${maxBits} sign bits`);
      }
      return pos;
    }
  }
}

function skipFixed(buf, pos, n) {
  if (pos + n > buf.length) throw new Error(`truncated fixed immediate (need ${n} bytes at ${pos}/${buf.length})`);
  return pos + n;
}

// Decode Wasm memarg (supports multi-memory extended memarg when bit 6 of flags is set).
function skipMemarg(buf, pos) {
  let flags;
  [flags, pos] = readUleb(buf, pos);
  if ((flags & 0x40) !== 0) [, pos] = readUleb(buf, pos); // explicit memidx
  [, pos] = readUleb(buf, pos); // offset
  return pos;
}

// Parse Wasm header, Import (2), Export (7), Code (10), and Custom `name` (0, subsection 1) sections.
// Slices each section/subsection to its exact payload (`sec = buf.subarray(start, end)`) so no read can cross
// section boundaries, enforces `p === sec.length`, and records all indices per name to reject duplicate names.
function parseWasmModule(buf) {
  const hdr = [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00];
  if (buf.length < 8 || !hdr.every((b, i) => buf[i] === b)) throw new Error('invalid Wasm magic/version header');
  let pos = 8;
  let importedFuncs = 0;
  const bodies = [];
  const exports = new Map(); // exportName -> global funcidx
  const funcNames = new Map(); // name -> number[] (global funcidx list)
  let hasSimdTypeOrGlobal = false;
  while (pos < buf.length) {
    const secId = buf[pos++];
    const [secLen, start] = readUleb(buf, pos);
    const end = start + secLen;
    if (end > buf.length) throw new Error('truncated Wasm section');
    const sec = buf.subarray(start, end);
    if (secId === 1) {
      let [cnt, p] = readUleb(sec, 0);
      for (let i = 0; i < cnt; i++) {
        const tag = sec[p++];
        if (tag !== 0x60) throw new Error(`Unsupported type tag 0x${tag.toString(16)}`);
        let [np, p1] = readUleb(sec, p); p = p1;
        for (let j = 0; j < np; j++) { if (sec[p] === 0x7b) hasSimdTypeOrGlobal = true; p = skipValType(sec, p); }
        let [nr, p2] = readUleb(sec, p); p = p2;
        for (let j = 0; j < nr; j++) { if (sec[p] === 0x7b) hasSimdTypeOrGlobal = true; p = skipValType(sec, p); }
      }
      if (p !== sec.length) throw new Error('trailing bytes in type section');
    } else if (secId === 2) {
      let [cnt, p] = readUleb(sec, 0);
      for (let i = 0; i < cnt; i++) {
        let [ml, p1] = readUleb(sec, p); p = skipFixed(sec, p1, ml);
        let [nl, p2] = readUleb(sec, p); p = skipFixed(sec, p2, nl);
        if (p >= sec.length) throw new Error('truncated import desc');
        const kind = sec[p++];
        if (kind === 0) { importedFuncs++; [, p] = readUleb(sec, p); }
        else if (kind === 1) { p = skipFixed(sec, p, 1); const fl = sec[p++]; [, p] = readUleb(sec, p); if (fl & 1) [, p] = readUleb(sec, p); }
        else if (kind === 2) { const fl = sec[p++]; [, p] = readUleb(sec, p); if (fl & 1) [, p] = readUleb(sec, p); }
        else if (kind === 3) { if (sec[p] === 0x7b) hasSimdTypeOrGlobal = true; p = skipValType(sec, p); p = skipFixed(sec, p, 1); }
        else throw new Error(`Unsupported import kind ${kind}`);
      }
      if (p !== sec.length) throw new Error(`trailing bytes in import section (${p} !== ${sec.length})`);
    } else if (secId === 6) {
      let [cnt, p] = readUleb(sec, 0);
      for (let i = 0; i < cnt; i++) {
        if (sec[p] === 0x7b) hasSimdTypeOrGlobal = true;
        p = skipValType(sec, p);
        p = skipFixed(sec, p, 1); // mutability
        // Decode constant init expression up to terminating 0x0b.
        while (true) {
          if (p >= sec.length) throw new Error('truncated global init expr');
          const op = sec[p++];
          if (op === 0x0b) break;
          else if (op === 0x41) p = skipSleb(sec, p, 32);
          else if (op === 0x42) p = skipSleb(sec, p, 64);
          else if (op === 0x43) p = skipFixed(sec, p, 4);
          else if (op === 0x44) p = skipFixed(sec, p, 8);
          else if (op === 0x23 || op === 0xd2) [, p] = readUleb(sec, p);
          else if (op === 0xd0) p = skipFixed(sec, p, 1);
          else if (op === 0xfd) {
            hasSimdTypeOrGlobal = true;
            let [sub, p1] = readUleb(sec, p); p = p1;
            if (sub === 12) p = skipFixed(sec, p, 16);
            else throw new Error(`Unsupported 0xfd global init sub-opcode ${sub}`);
          } else throw new Error(`Unsupported global init opcode 0x${op.toString(16)}`);
        }
      }
      if (p !== sec.length) throw new Error('trailing bytes in global section');
    } else if (secId === 7) {
      let [cnt, p] = readUleb(sec, 0);
      for (let i = 0; i < cnt; i++) {
        let [nl, p1] = readUleb(sec, p);
        const ename = Buffer.from(sec.subarray(p1, skipFixed(sec, p1, nl))).toString('utf8');
        p = p1 + nl;
        if (p >= sec.length) throw new Error('truncated export desc');
        const kind = sec[p++];
        let idx; [idx, p] = readUleb(sec, p);
        if (kind === 0) exports.set(ename, idx);
      }
      if (p !== sec.length) throw new Error(`trailing bytes in export section (${p} !== ${sec.length})`);
    } else if (secId === 10) {
      let [cnt, p] = readUleb(sec, 0);
      for (let i = 0; i < cnt; i++) {
        let [blen, p1] = readUleb(sec, p);
        if (p1 + blen > sec.length) throw new Error('truncated function body');
        bodies.push(sec.subarray(p1, p1 + blen));
        p = p1 + blen;
      }
      if (p !== sec.length) throw new Error(`trailing bytes in code section (${p} !== ${sec.length})`);
    } else if (secId === 0) {
      let [nl, p] = readUleb(sec, 0);
      const secName = Buffer.from(sec.subarray(p, skipFixed(sec, p, nl))).toString('utf8');
      p += nl;
      if (secName === 'name') {
        while (p < sec.length) {
          const subId = sec[p++];
          let [subLen, subStart] = readUleb(sec, p);
          const subEnd = subStart + subLen;
          if (subEnd > sec.length) throw new Error('truncated name subsection');
          const sub = sec.subarray(subStart, subEnd);
          if (subId === 1) {
            let [ncnt, np] = readUleb(sub, 0);
            for (let i = 0; i < ncnt; i++) {
              let [fidx, np1] = readUleb(sub, np);
              let [fnl, np2] = readUleb(sub, np1);
              const fnName = Buffer.from(sub.subarray(np2, skipFixed(sub, np2, fnl))).toString('utf8');
              if (!funcNames.has(fnName)) funcNames.set(fnName, []);
              funcNames.get(fnName).push(fidx);
              np = np2 + fnl;
            }
            if (np !== sub.length) throw new Error('trailing bytes in function name subsection');
          }
          p = subEnd;
        }
      }
    }
    pos = end;
  }
  return { bodies, exports, funcNames, importedFuncs, hasSimdTypeOrGlobal };
}

function getNamedBodyInfo(wasmBytes, funcName) {
  const mod = parseWasmModule(wasmBytes);
  const idxs = mod.funcNames.get(funcName);
  assert.ok(idxs && idxs.length > 0, `Function "${funcName}" not found in Wasm name section`);
  assert.equal(idxs.length, 1, `Ambiguous duplicate Wasm name "${funcName}" (${idxs.length} mappings)`);
  const fidx = idxs[0];
  const li = fidx - mod.importedFuncs;
  assert.ok(li >= 0 && li < mod.bodies.length, `Function "${funcName}" local index ${li} out of range`);
  return { mod, fidx, body: mod.bodies[li] };
}

// Verify the runtime-executed export reaches the exact audited function index via decoded `call`/`return_call` edges.
function assertExportReaches(mod, exportName, targetFidx) {
  assert.ok(mod.exports.has(exportName), `Missing export "${exportName}"`);
  const start = mod.exports.get(exportName);
  const seen = new Set([start]);
  const q = [start];
  while (q.length > 0) {
    const cur = q.shift();
    if (cur === targetFidx) return;
    const li = cur - mod.importedFuncs;
    if (li < 0 || li >= mod.bodies.length) continue;
    for (const nxt of decodeFuncBodyFull(mod.bodies[li]).calls) {
      if (!seen.has(nxt)) { seen.add(nxt); q.push(nxt); }
    }
  }
  assert.fail(`Export "${exportName}" (func ${start}) does not reach audited function index ${targetFidx}`);
}

// Strict core/SIMD128 value-type check (rejects GC typed-reference prefixes 0x63/0x64 or unknown types).
function skipValType(buf, pos) {
  if (pos >= buf.length) throw new Error('truncated valtype');
  const vt = buf[pos];
  if (vt === 0x7f || vt === 0x7e || vt === 0x7d || vt === 0x7c || vt === 0x7b || vt === 0x70 || vt === 0x6f) {
    return pos + 1;
  }
  throw new Error(`Unsupported valtype 0x${vt.toString(16)} at offset ${pos}`);
}

// Strict fail-closed Wasm instruction decoder: bounds-checks every immediate and trailing `end` (0x0b),
// and throws on any unrecognized opcode or reserved 0xfc/0xfd sub-opcode.
// Returns `{ simdOps, simdOffsets, coreOps, xorOffsets, calls, callSites, globalGets, globalSets, hasV128Type }`.
function decodeFuncBodyFull(body) {
  let [ldecls, p] = readUleb(body, 0);
  let hasV128Type = false;
  for (let i = 0; i < ldecls; i++) {
    [, p] = readUleb(body, p);
    if (body[p] === 0x7b) hasV128Type = true;
    p = skipValType(body, p);
  }
  const simdOps = new Set();
  const simdOffsets = new Map(); // sub-opcode -> array of byte offsets of the sub-opcode byte in `body`
  const coreOps = new Set();
  const xorOffsets = []; // byte offsets of `i64.xor` (0x85) in `body`
  const calls = new Set();
  const callSites = []; // { off, fidx } for every `call` (0x10) and `return_call` (0x12)
  const globalGets = []; // { off, gidx } for every `global.get` (0x23)
  const globalSets = []; // { off, gidx } for every `global.set` (0x24)
  const end = body.length;
  const ctrl = ['fn'];
  while (p < end) {
    if (ctrl.length === 0) throw new Error(`trailing bytes after function end at offset ${p}`);
    const opPos = p;
    const op = body[p++];
    coreOps.add(op);
    if (op === 0x85) xorOffsets.push(opPos);
    if (op === 0x0b) {
      ctrl.pop();
    } else if (op === 0x05) {
      if (ctrl[ctrl.length - 1] !== 'if') throw new Error('else outside if');
      ctrl[ctrl.length - 1] = 'else';
    } else if (op === 0x19) {
      const top = ctrl[ctrl.length - 1];
      if (top !== 'try' && top !== 'catch') throw new Error('catch_all outside try/catch');
      ctrl[ctrl.length - 1] = 'catch_all';
    } else if (op === 0x07) {
      const top = ctrl[ctrl.length - 1];
      if (top !== 'try' && top !== 'catch') throw new Error('catch outside try');
      ctrl[ctrl.length - 1] = 'catch';
      [, p] = readUleb(body, p);
    } else if (op === 0x00 || op === 0x01 || op === 0x0f ||
        op === 0x1a || op === 0x1b || (op >= 0x45 && op <= 0xc4) || op === 0xd1) {
      // Zero-immediate core instructions.
    } else if (op === 0x02 || op === 0x03 || op === 0x04 || op === 0x06) {
      ctrl.push(op === 0x06 ? 'try' : op === 0x04 ? 'if' : 'blk');
      if (p >= end) throw new Error('truncated blocktype');
      const bt = body[p];
      if (bt === 0x7b) hasV128Type = true;
      if (bt === 0x40 || bt === 0x7f || bt === 0x7e || bt === 0x7d || bt === 0x7c || bt === 0x7b || bt === 0x70 || bt === 0x6f) p++;
      else p = skipSleb(body, p, 33, true); // non-negative s33 typeidx only (rejects 0x63/0x64 typed-ref prefixes)
    } else if (op === 0x18) {
      if (ctrl.pop() !== 'try') throw new Error('delegate outside try block');
      [, p] = readUleb(body, p);
    } else if (op === 0x10 || op === 0x12) {
      let cidx; [cidx, p] = readUleb(body, p);
      calls.add(cidx);
      callSites.push({ off: opPos, fidx: cidx });
    } else if (op === 0x08 || op === 0x09 || op === 0x0c || op === 0x0d ||
               op === 0x20 || op === 0x21 || op === 0x22 ||
               op === 0x23 || op === 0x24 || op === 0x25 || op === 0x26 || op === 0x3f || op === 0x40 || op === 0xd2) {
      let imm; [imm, p] = readUleb(body, p);
      if (op === 0x23) globalGets.push({ off: opPos, gidx: imm });
      else if (op === 0x24) globalSets.push({ off: opPos, gidx: imm });
    } else if (op === 0xd0) {
      const ht = body[p];
      if (ht === 0x70 || ht === 0x6f) p = skipFixed(body, p, 1);
      else p = skipSleb(body, p, 33);
    } else if (op === 0x11 || op === 0x13) {
      [, p] = readUleb(body, p);
      [, p] = readUleb(body, p);
    } else if (op >= 0x28 && op <= 0x3e) {
      p = skipMemarg(body, p);
    } else if (op === 0x0e) {
      let [n, p1] = readUleb(body, p); p = p1;
      for (let i = 0; i <= n; i++) [, p] = readUleb(body, p);
    } else if (op === 0x1c) {
      let [n, p1] = readUleb(body, p); p = p1;
      for (let i = 0; i < n; i++) { if (body[p] === 0x7b) hasV128Type = true; p = skipValType(body, p); }
    } else if (op === 0x41) {
      p = skipSleb(body, p, 32);
    } else if (op === 0x42) {
      p = skipSleb(body, p, 64);
    } else if (op === 0x43) {
      p = skipFixed(body, p, 4);
    } else if (op === 0x44) {
      p = skipFixed(body, p, 8);
    } else if (op === 0xfc) {
      let [sub, p1] = readUleb(body, p); p = p1;
      if (sub >= 0 && sub <= 7) { /* saturating trunc */ }
      else if (sub === 8 || sub === 10 || sub === 12 || sub === 14) { [, p] = readUleb(body, p); [, p] = readUleb(body, p); }
      else if (sub === 9 || sub === 11 || sub === 13 || sub === 15 || sub === 16 || sub === 17) { [, p] = readUleb(body, p); }
      else throw new Error(`Unsupported 0xfc sub-opcode ${sub}`);
    } else if (op === 0xfd) {
      const subPos = p;
      let [sub, p1] = readUleb(body, p); p = p1;
      if ((sub >= 0 && sub <= 11) || sub === 92 || sub === 93) {
        p = skipMemarg(body, p);
      } else if (sub === 12 || sub === 13) {
        p = skipFixed(body, p, 16);
      } else if (sub >= 21 && sub <= 34) {
        p = skipFixed(body, p, 1);
      } else if (sub >= 84 && sub <= 91) {
        p = skipMemarg(body, p); p = skipFixed(body, p, 1);
      } else if (!VALID_ZERO_IMM_SIMD.has(sub)) {
        throw new Error(`Unsupported 0xfd SIMD sub-opcode 0x${sub.toString(16)}`);
      }
      simdOps.add(sub);
      if (!simdOffsets.has(sub)) simdOffsets.set(sub, []);
      simdOffsets.get(sub).push(subPos);
    } else {
      throw new Error(`Unsupported Wasm opcode 0x${op.toString(16)} at offset ${p - 1}`);
    }
  }
  if (ctrl.length !== 0) throw new Error(`unbalanced control nesting at end of body (depth=${ctrl.length})`);
  return { simdOps, simdOffsets, coreOps, xorOffsets, calls, callSites, globalGets, globalSets, hasV128Type };
}

function getCalledFrameHelpers(mod, dec) {
  const hit = [];
  for (const [nm, idxs] of mod.funcNames.entries()) {
    if (!nm.startsWith('__wasm_pro') && !nm.startsWith('__wasm_epi')) continue;
    for (const idx of idxs) {
      if (dec.calls.has(idx)) hit.push(nm);
    }
  }
  return hit;
}

// Dynamically discover compacted shadow-frame global indices ($fp, $ssp, and optional $tsb)
// by inspecting __wasm_pro* and non-__wasm_epi1 __wasm_epi* helper bodies (__wasm_epi1 also writes $mvn).
function getFrameGlobalIndices(mod) {
  const globals = new Set();
  for (const [nm, idxs] of mod.funcNames.entries()) {
    if (!nm.startsWith('__wasm_pro') && !(nm.startsWith('__wasm_epi') && nm !== '__wasm_epi1')) continue;
    for (const fidx of idxs) {
      const li = fidx - mod.importedFuncs;
      if (li < 0 || li >= mod.bodies.length) continue;
      const dec = decodeFuncBodyFull(mod.bodies[li]);
      for (const gs of dec.globalSets) globals.add(gs.gidx);
      for (const gg of dec.globalGets) globals.add(gg.gidx);
    }
  }
  return globals;
}

// Inspect both outlined (__wasm_pro* / __wasm_epi* calls) and inline (global.get / global.set on discovered
// frame globals) shadow-frame activity along with exact instruction byte offsets inside `body`.
function getFrameActivity(mod, dec, frameGlobals) {
  const proIdxToName = new Map();
  const epiIdxToName = new Map();
  for (const [nm, idxs] of mod.funcNames.entries()) {
    if (nm.startsWith('__wasm_pro')) {
      for (const idx of idxs) proIdxToName.set(idx, nm);
    } else if (nm.startsWith('__wasm_epi')) {
      for (const idx of idxs) epiIdxToName.set(idx, nm);
    }
  }
  const proHelpers = [];
  const epiHelpers = [];
  const proCallOffsets = [];
  const epiCallOffsets = [];
  for (const cs of dec.callSites) {
    if (proIdxToName.has(cs.fidx)) {
      proHelpers.push(proIdxToName.get(cs.fidx));
      proCallOffsets.push(cs.off);
    } else if (epiIdxToName.has(cs.fidx)) {
      epiHelpers.push(epiIdxToName.get(cs.fidx));
      epiCallOffsets.push(cs.off);
    }
  }
  const frameGlobalGets = dec.globalGets.filter((g) => frameGlobals.has(g.gidx));
  const frameGlobalSets = dec.globalSets.filter((g) => frameGlobals.has(g.gidx));
  const proOffsets = [...proCallOffsets, ...frameGlobalSets.map((g) => g.off)];
  const minProOff = proOffsets.length > 0 ? Math.min(...proOffsets) : Infinity;
  return { proHelpers, epiHelpers, proCallOffsets, epiCallOffsets, frameGlobalGets, frameGlobalSets, proOffsets, minProOff };
}

function decodeFuncBody(body) { return decodeFuncBodyFull(body).simdOps; }

// Complete WebAssembly 2.0 SIMD128 `f64x2` + `i64x2.bitmask` opcode set:
// splat (0x14), extract/replace_lane (0x21/0x22), comparisons (0x47..0x4c), demote/promote (0x5e/0x5f),
// rounding (0x74/0x75/0x7a/0x94), i64x2.bitmask (0xc4), unary/binary (0xec..0xf7),
// trunc_sat_f64x2_zero (0xfc/0xfd), convert_low_i32x4_s/u (0xfe/0xff).
const F64X2_OR_MASK_OPS = new Set([
  0x14, 0x21, 0x22,
  0x47, 0x48, 0x49, 0x4a, 0x4b, 0x4c,
  0x5e, 0x5f,
  0x74, 0x75, 0x7a, 0x94,
  0xc4,
  0xec, 0xed, 0xef, 0xf0, 0xf1, 0xf2, 0xf3, 0xf4, 0xf5, 0xf6, 0xf7,
  0xfc, 0xfd, 0xfe, 0xff,
]);
function isF64x2OrMask(sub) { return F64X2_OR_MASK_OPS.has(sub); }

function countSimdBodies(wasmBytes, opA, opB) {
  const mod = parseWasmModule(wasmBytes);
  let both = 0, anySimd = mod.hasSimdTypeOrGlobal ? 1 : 0, anyF64x2OrMask = 0;
  for (const body of mod.bodies) {
    const dec = decodeFuncBodyFull(body);
    const ops = dec.simdOps;
    if (ops.size > 0 || dec.hasV128Type) anySimd++;
    if ([...ops].some(isF64x2OrMask)) anyF64x2OrMask++;
    if (ops.has(opA) && ops.has(opB)) both++;
  }
  return { both, anySimd, anyF64x2OrMask };
}

function selfTestDecoder() {
  // 1. Immediates containing [0xfd, 0x49] / [0xfd, 0xc4, 0x01] (ref.func, f64.const, multi-memory memarg) must NOT be misclassified.
  const synth = new Uint8Array([
    0x00,
    0xd2, 0xfd, 0x49, 0x1a,
    0x44, 0xfd, 0x49, 0xfd, 0xc4, 0x01, 0x00, 0x00, 0x00, 0x1a,
    0x41, 0x00, 0x28, 0x42, 0x00, 0xfd, 0x49, 0x1a,
    0x41, 0x00, 0x28, 0x42, 0x00, 0xfd, 0xc4, 0x01, 0x1a,
    0x3f, 0x80, 0x00, 0x1a,
    0x41, 0x00, 0x40, 0x80, 0x00, 0x1a,
    0x0b,
  ]);
  assert.equal(decodeFuncBody(synth).size, 0, 'Decoder must ignore target bytes inside immediates');
  // Verify decoder consumes full multi-byte ULEB128 on memory.size/memory.grow (`0xfd 0x00` would fail if truncated at 1 byte).
  const resumeTest = new Uint8Array([0x00, 0x3f, 0x80, 0x01, 0x1a, 0x41, 0x00, 0x40, 0xfd, 0x01, 0x1a, 0xfd, 0x49, 0x1a, 0x0b]);
  assert.ok(decodeFuncBody(resumeTest).has(0x49), 'Decoder must resume cleanly after multi-byte memory.size/memory.grow');
  assert.equal(decodeFuncBody(new Uint8Array([0x00, 0x3f, 0xfe, 0x01, 0x1a, 0x0b])).size, 0,
    'Decoder must consume multi-byte memory.size memidx without misreading 0xfe/0x01');
  // 2. Unhandled opcode, typed-ref valtype, reserved SIMD sub-opcode, overlong ULEB128/SLEB32, truncated v128.const, unbalanced nesting, and invalid delegate/else must fail closed.
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0xfe, 0x0b])), /Unsupported Wasm opcode/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x01, 0x01, 0x63, 0xfd, 0x49, 0x0b])), /Unsupported valtype/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x1c, 0x01, 0x64, 0xfd, 0x49, 0x0b])), /Unsupported valtype/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x02, 0x63, 0xfd, 0x49, 0x0b, 0x0b])), /negative SLEB33/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x02, 0x64, 0xfd, 0x49, 0x0b, 0x0b])), /negative SLEB33/);
  assert.ok(decodeFuncBody(new Uint8Array([0x00, 0xfd, 0x8c, 0x01, 0x0b])).has(0x8c),
    'Decoder must accept valid i16x8.shr_s (0xfd 0x8c 0x01)');
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0xfd, 0x9a, 0x01, 0x0b])), /Unsupported 0xfd SIMD sub-opcode/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0xfd, 0xc9, 0x80, 0x80, 0x80, 0x80, 0x00, 0x0b])), /overlong ULEB128/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x41, 0x80, 0x80, 0x80, 0x80, 0x80, 0x00, 0x0b])), /overlong SLEB32/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0xfd, 0x0c])), /truncated fixed immediate/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x02, 0x40, 0x0b])), /unbalanced control nesting/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x02, 0x40, 0x18, 0x00, 0x0b])), /delegate outside try/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x06, 0x40, 0x07, 0x00, 0x18, 0x00, 0x0b])), /delegate outside try/);
  assert.throws(() => decodeFuncBody(new Uint8Array([0x00, 0x05, 0x0b])), /else outside if/);
  // Invalid Wasm headers (short, wrong magic, wrong version), trailing payload in code section, custom-section name overread, and duplicate names must fail closed.
  assert.throws(() => parseWasmModule(new Uint8Array([0x00, 0x61])), /invalid Wasm magic\/version header/);
  assert.throws(() => parseWasmModule(new Uint8Array([0x00, 0x61, 0x73, 0x6e, 0x01, 0x00, 0x00, 0x00])), /invalid Wasm magic\/version header/);
  assert.throws(() => parseWasmModule(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x02, 0x00, 0x00, 0x00])), /invalid Wasm magic\/version header/);
  assert.throws(() => parseWasmModule(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x0a, 0x02, 0x00, 0xff])), /trailing bytes in code section/);
  assert.throws(() => parseWasmModule(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x00, 0x02, 0x05, 0x61, 0x0a, 0x01, 0x00])), /truncated fixed immediate/);
  // Duplicate function name "f" mapped to both func 0 and func 1 in name subsection 1 must be rejected.
  const dupNameWasm = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x0a, 0x07, 0x02, 0x02, 0x00, 0x0b, 0x02, 0x00, 0x0b, // 2 trivial bodies
    0x00, 0x0e, 0x04, 0x6e, 0x61, 0x6d, 0x65, // custom "name" (14 bytes)
    0x01, 0x07, 0x02, 0x00, 0x01, 0x66, 0x01, 0x01, 0x66, // subId=1, len=7, 2 entries: (0,"f"), (1,"f")
  ]);
  assert.throws(() => getNamedBodyInfo(dupNameWasm, 'f'), /Ambiguous duplicate Wasm name/);
  // v128 local or v128 global (even with zero SIMD body instructions) must be detected by countSimdBodies().anySimd.
  const v128LocalWasm = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x0a, 0x06, 0x01, 0x04, 0x01, 0x01, 0x7b, 0x0b]);
  assert.ok(countSimdBodies(v128LocalWasm, 0x49, 0xc4).anySimd > 0, 'v128 local must count as SIMD usage');
  const v128BlockWasm = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x0a, 0x09, 0x01, 0x07, 0x00, 0x02, 0x7b, 0x00, 0x0b, 0x1a, 0x0b]);
  assert.ok(countSimdBodies(v128BlockWasm, 0x49, 0xc4).anySimd > 0, 'v128 blocktype must count as SIMD usage');
  const v128GlobalWasm = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x06, 22, 0x01, 0x7b, 0x00, 0xfd, 0x0c, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0x0b,
  ]);
  assert.ok(countSimdBodies(v128GlobalWasm, 0x49, 0xc4).anySimd > 0, 'v128 global must count as SIMD usage');
  // 3. Every f64x2.* instruction (lane, demote/promote, rounding, trunc_sat, convert_low) is classified.
  for (const [sub, bytes] of [
    [0x21, [0x00, 0xfd, 0x21, 0x00, 0x0b]],
    [0x22, [0x00, 0xfd, 0x22, 0x00, 0x0b]],
    [0x5e, [0x00, 0xfd, 0x5e, 0x0b]],
    [0x5f, [0x00, 0xfd, 0x5f, 0x0b]],
    [0x74, [0x00, 0xfd, 0x74, 0x0b]],
    [0x75, [0x00, 0xfd, 0x75, 0x0b]],
    [0x7a, [0x00, 0xfd, 0x7a, 0x0b]],
    [0x94, [0x00, 0xfd, 0x94, 0x01, 0x0b]],
    [0xfc, [0x00, 0xfd, 0xfc, 0x01, 0x0b]],
    [0xfd, [0x00, 0xfd, 0xfd, 0x01, 0x0b]],
    [0xfe, [0x00, 0xfd, 0xfe, 0x01, 0x0b]],
    [0xff, [0x00, 0xfd, 0xff, 0x01, 0x0b]],
  ]) {
    const ops = decodeFuncBody(new Uint8Array(bytes));
    assert.ok(ops.has(sub) && [...ops].some(isF64x2OrMask), `Expected f64x2 op 0x${sub.toString(16)} to be classified`);
  }
  // 4. Synthetic module with 1 imported function + defined __wasm_pro/__wasm_epi1/caller_fn/inline_pro_fn:
  //    unit-tests import-offset index handling, getFrameGlobalIndices (__wasm_epi1 $mvn exclusion),
  //    getCalledFrameHelpers, callSites/globalGets/globalSets offsets, and getFrameActivity (outlined & inline).
  const encStr = (s) => { const b = [...Buffer.from(s, 'utf8')]; assert.ok(b.length < 128); return [b.length, ...b]; };
  const encSec = (id, payload) => { assert.ok(payload.length < 128); return [id, payload.length, ...payload]; };
  const encBody = (bytes) => { assert.ok(bytes.length < 128); return [bytes.length, ...bytes]; };
  const nameEntries = [
    [0, 'imp_fn'],
    [1, '__wasm_pro'],
    [2, '__wasm_epi1'],
    [3, 'caller_fn'],
    [4, 'inline_pro_fn'],
  ];
  const nameSubPayload = [nameEntries.length, ...nameEntries.flatMap(([idx, nm]) => [idx, ...encStr(nm)])];
  assert.ok(nameSubPayload.length < 128);
  const nameSecPayload = [...encStr('name'), 0x01, nameSubPayload.length, ...nameSubPayload];
  const synthFrameMod = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    ...encSec(1, [0x01, 0x60, 0x00, 0x00]), // 1 type: () -> ()
    ...encSec(2, [0x01, ...encStr('e'), ...encStr('i'), 0x00, 0x00]), // 1 imported func at fidx 0
    ...encSec(3, [0x04, 0x00, 0x00, 0x00, 0x00]), // 4 defined funcs at fidx 1..4
    ...encSec(10, [
      0x04,
      // fidx 1 (local 0) = __wasm_pro: reads/writes frame globals 2 and 3
      ...encBody([0x00, 0x23, 0x02, 0x24, 0x02, 0x23, 0x03, 0x24, 0x03, 0x0b]),
      // fidx 2 (local 1) = __wasm_epi1: writes non-frame global 4 ($mvn) plus frame global 2
      ...encBody([0x00, 0x41, 0x01, 0x24, 0x04, 0x23, 0x02, 0x24, 0x02, 0x0b]),
      // fidx 3 (local 2) = caller_fn: call __wasm_pro@1, f64x2.lt@3(sub@4), global.set 4@7, global.get 3@9, global.set 3@11, call imp_fn@13
      ...encBody([0x00, 0x10, 0x01, 0xfd, 0x49, 0x41, 0x01, 0x24, 0x04, 0x23, 0x03, 0x24, 0x03, 0x10, 0x00, 0x0b]),
      // fidx 4 (local 3) = inline_pro_fn: no helper calls, inline global.set 3@3 before f64x2.lt@5(sub@6)
      ...encBody([0x00, 0x23, 0x03, 0x24, 0x03, 0xfd, 0x49, 0x0b]),
    ]),
    ...encSec(0, nameSecPayload),
  ]);
  const sCaller = getNamedBodyInfo(synthFrameMod, 'caller_fn');
  assert.equal(sCaller.mod.importedFuncs, 1, 'Synthetic frame module must parse 1 imported function');
  assert.equal(sCaller.fidx, 3, 'caller_fn must resolve to global fidx 3 after 1 import');
  const sFrameGlobals = getFrameGlobalIndices(sCaller.mod);
  assert.deepEqual([...sFrameGlobals].sort((a, b) => a - b), [2, 3],
    'getFrameGlobalIndices must extract globals [2, 3] from __wasm_pro (index >= nImports) and exclude $mvn global 4 from __wasm_epi1');
  const sCallerDec = decodeFuncBodyFull(sCaller.body);
  assert.deepEqual(getCalledFrameHelpers(sCaller.mod, sCallerDec), ['__wasm_pro'],
    'getCalledFrameHelpers must identify __wasm_pro across import offset');
  assert.deepEqual(sCallerDec.callSites, [{ off: 1, fidx: 1 }, { off: 13, fidx: 0 }],
    'decodeFuncBodyFull must record exact callSite offsets and global func indices');
  assert.deepEqual(sCallerDec.globalGets, [{ off: 9, gidx: 3 }],
    'decodeFuncBodyFull must record exact global.get offsets and indices');
  assert.deepEqual(sCallerDec.globalSets, [{ off: 7, gidx: 4 }, { off: 11, gidx: 3 }],
    'decodeFuncBodyFull must record exact global.set offsets and indices');
  const sCallerFrame = getFrameActivity(sCaller.mod, sCallerDec, sFrameGlobals);
  assert.deepEqual(sCallerFrame.proCallOffsets, [1]);
  assert.deepEqual(sCallerFrame.frameGlobalGets, [{ off: 9, gidx: 3 }]);
  assert.deepEqual(sCallerFrame.frameGlobalSets, [{ off: 11, gidx: 3 }],
    'getFrameActivity must filter out non-frame global.set 4 ($mvn)');
  assert.equal(sCallerFrame.minProOff, 1);
  assert.ok(sCallerFrame.minProOff < sCallerDec.simdOffsets.get(0x49)[0] - 1,
    'caller_fn outlined prologue offset 1 must precede f64x2.lt opcode offset 3');
  const sInline = getNamedBodyInfo(synthFrameMod, 'inline_pro_fn');
  const sInlineDec = decodeFuncBodyFull(sInline.body);
  assert.deepEqual(getCalledFrameHelpers(sInline.mod, sInlineDec), [],
    'inline_pro_fn has 0 outlined helper calls');
  const sInlineFrame = getFrameActivity(sInline.mod, sInlineDec, sFrameGlobals);
  assert.deepEqual(sInlineFrame.frameGlobalSets, [{ off: 3, gidx: 3 }],
    'getFrameActivity must detect inline frame global.set even with 0 helper calls');
  assert.ok(sInlineFrame.minProOff < sInlineDec.simdOffsets.get(0x49)[0] - 1,
    'inline_pro_fn inline prologue offset 3 must precede f64x2.lt opcode offset 5');
}

function compileWasm(srcPath, outPath, extraArgs) {
  execFileSync(ALIEN_BIN, [
    '--target', 'wasm32', '--lib', '--caps', 'none', '--strict-types', '-O2',
    ...extraArgs,
    '--lib-dir', 'lib', '--file', srcPath, '--out-obj', outPath,
  ], { cwd: ROOT, stdio: 'pipe' });
  return new Uint8Array(fs.readFileSync(outPath));
}

function main() {
  selfTestDecoder();
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'alien-v10-wasm-'));
  try {
    // 1. Minimal isolated matched-pair modules (zero user setup helpers) differing ONLY in whether
    //    `b1` branches on the `l.fcmp` result (`c`) vs a runtime C-ABI boolean (`flag != 0`):
    const posSrc = path.join(tmp, 'only_find_hit.aln');
    fs.writeFileSync(posSrc, `
(def- find-hit-9 ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64) (flag i64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi))
           (c (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0)))
      (if c (if (fx= flag 0) j (fx+ j 100))
        (find-hit-9 xs ys (fx+ j 1) n xi yi flag)))
    n))
(def- run-pos ((flag i64)) -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-9 xs ys 0 9 0.0 0.0 flag)))
(export-c "run_pos" run-pos ((flag i32)) -> i32)
`);
    const rejSrc = path.join(tmp, 'only_rejected.aln');
    fs.writeFileSync(rejSrc, `
(def- find-hit-rej ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64) (flag i64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi))
           (c (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0)))
      (if (not (fx= flag 0)) (if c j (fx+ j 100))
        (find-hit-rej xs ys (fx+ j 1) n xi yi flag)))
    n))
(def- run-rej ((flag i64)) -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-rej xs ys 0 9 0.0 0.0 flag)))
(export-c "run_rej" run-rej ((flag i32)) -> i32)
`);
    const dirSrc = path.join(tmp, 'only_dir_ret.aln');
    fs.writeFileSync(dirSrc, `
(def- find-hit-dir ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi)))
      (if (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0) j
        (find-hit-dir xs ys (fx+ j 1) n xi yi)))
    n))
(def- run-dir () -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-dir xs ys 0 9 0.0 0.0)))
(export-c "run_dir" run-dir () -> i32)
`);
    const coldSrc = path.join(tmp, 'only_cold_dir.aln');
    fs.writeFileSync(coldSrc, `
(def- cold-alloc ((n i64)) -> i64
  (let ((v (f64-vec-make (if (fx> n 0) n 1) 0.0)))
    (f64-vec-len v)))
(def- find-hit-cold ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi)))
      (if (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0) j
        (find-hit-cold xs ys (fx+ j 1) n xi yi)))
    (fx+ (cold-alloc n) 1)))
(def- cold-loop ((xs &f64-vec) (ys &f64-vec) (i i64) (iters i64) (acc i64)) -> i64
  (if (fx< i iters)
    (let ((xi (if (fx= (fxand i 63) 0) 1000.0 0.0)))
      (cold-loop xs ys (fx+ i 1) iters (fx+ acc (fx+ 1 (find-hit-cold xs ys 0 9 xi 0.0)))))
    acc))
(def- run-cold () -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-cold xs ys 0 9 0.0 0.0)))
(def- run-cold-loop ((iters i64)) -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (cold-loop xs ys 0 iters 0)))
(export-c "run_cold" run-cold () -> i32)
(export-c "run_cold_loop" run-cold-loop ((iters i32)) -> i32)
`);
    const framedSrc = path.join(tmp, 'only_framed_dir.aln');
    fs.writeFileSync(framedSrc, `
(def- cold-alloc ((n i64)) -> i64
  (let ((v (f64-vec-make (if (fx> n 0) n 1) 0.0)))
    (f64-vec-len v)))
(def- find-hit-framed ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi)))
      (if (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0) j
        (find-hit-framed xs ys (fx+ j 1) n xi yi)))
    (fx+ (cold-alloc n) (f64->int (f64-vec-ref xs 0)))))
(def- framed-loop ((xs &f64-vec) (ys &f64-vec) (i i64) (iters i64) (acc i64)) -> i64
  (if (fx< i iters)
    (let ((xi (if (fx= (fxand i 63) 0) 1000.0 0.0)))
      (framed-loop xs ys (fx+ i 1) iters (fx+ acc (fx+ 1 (find-hit-framed xs ys 0 9 xi 0.0)))))
    acc))
(def- run-framed () -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-framed xs ys 0 9 0.0 0.0)))
(def- run-framed-loop ((iters i64)) -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (framed-loop xs ys 0 iters 0)))
(export-c "run_framed" run-framed () -> i32)
(export-c "run_framed_loop" run-framed-loop ((iters i32)) -> i32)
`);
    const recSrc = path.join(tmp, 'only_rec_dir.aln');
    fs.writeFileSync(recSrc, `
(def- cold-rec ((n i64)) -> i64
  (if (fx<= n 0) 0 (fx+ 1 (cold-rec (fx- n 1)))))
(def- find-hit-rec ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64) (xi f64) (yi f64)) -> i64
  (if (fx< j n)
    (let* ((dx (f64- (f64-vec-ref xs j) xi)) (dy (f64- (f64-vec-ref ys j) yi)))
      (if (f64< (f64+ (f64* dx dx) (f64* dy dy)) 784.0) j
        (find-hit-rec xs ys (fx+ j 1) n xi yi)))
    (fx+ (cold-rec n) 1)))
(def- run-rec () -> i64
  (let ((xs (f64-vec-set (f64-vec-make 9 100.0) 3 0.0))
        (ys (f64-vec-set (f64-vec-make 9 100.0) 3 0.0)))
    (find-hit-rec xs ys 0 9 0.0 0.0)))
(export-c "run_rec" run-rec () -> i32)
`);
    const posSimdPath = path.join(tmp, 'pos_simd.wasm');
    const posScalarPath = path.join(tmp, 'pos_scalar.wasm');
    const rejSimdPath = path.join(tmp, 'rej_simd.wasm');
    const dirSimdPath = path.join(tmp, 'dir_simd.wasm');
    const coldSimdPath = path.join(tmp, 'cold_simd.wasm');
    const framedSimdPath = path.join(tmp, 'framed_simd.wasm');
    const recSimdPath = path.join(tmp, 'rec_simd.wasm');
    const posSimd = compileWasm(posSrc, posSimdPath, []);
    const posScalar = compileWasm(posSrc, posScalarPath, ['--wasm-no-simd']);
    const rejSimd = compileWasm(rejSrc, rejSimdPath, []);
    const dirSimd = compileWasm(dirSrc, dirSimdPath, []);
    const coldSimd = compileWasm(coldSrc, coldSimdPath, []);
    const framedSimd = compileWasm(framedSrc, framedSimdPath, []);
    const recSimd = compileWasm(recSrc, recSimdPath, []);

    // 0x49 (73) = f64x2.lt; 0xc4 (196) = i64x2.bitmask.
    // Exact function-body identity + call-graph reachability from exported entry points + whole-module invariants:
    const hit9Simd = getNamedBodyInfo(posSimd, 'find-hit-9');
    const hit9Scalar = getNamedBodyInfo(posScalar, 'find-hit-9');
    const rejInfo = getNamedBodyInfo(rejSimd, 'find-hit-rej');
    assertExportReaches(hit9Simd.mod, 'run_pos', hit9Simd.fidx);
    assertExportReaches(hit9Scalar.mod, 'run_pos', hit9Scalar.fidx);
    assertExportReaches(rejInfo.mod, 'run_rej', rejInfo.fidx);

    const hit9SimdDec = decodeFuncBodyFull(hit9Simd.body);
    const hit9SimdOps = hit9SimdDec.simdOps;
    const hit9ScalarOps = decodeFuncBody(hit9Scalar.body);
    const rejSimdOps = decodeFuncBody(rejInfo.body);

    assert.ok(hit9SimdOps.has(0x49) && hit9SimdOps.has(0xc4),
      'Exact `find-hit-9` body reached by `run_pos` must emit both f64x2.lt (0x49) and i64x2.bitmask (0xc4)');
    assert.equal(hit9ScalarOps.size, 0,
      'Exact `find-hit-9` body reached by `run_pos` under --wasm-no-simd must emit zero SIMD instructions');
    assert.equal(rejSimdOps.size, 0,
      'Exact `find-hit-rej` body reached by `run_rej` (runtime non-fcmp branch) must emit zero SIMD instructions');
    assert.equal(countSimdBodies(posScalar, 0x49, 0xc4).anySimd, 0,
      'Whole --wasm-no-simd module must emit zero SIMD instructions in every body');
    assert.equal(countSimdBodies(rejSimd, 0x49, 0xc4).anyF64x2OrMask, 0,
      'Whole rejected-shape module must emit zero f64x2 or i64x2.bitmask instructions');

    // Dynamic execution witnesses (both Node V8 and Bun JSC):
    // 1. Mutate the unique `f64x2.lt` (0x49) in `find-hit-9` to `f64x2.eq` (0x47): no element has d2 == 784.0,
    //    so executing the SIMD pre-loop skips [0..7] to tail index 8 (miss), flipping run_pos(0)/(1) to 9.
    // 2. Mutate the unique `i64x2.bitmask` (0xc4 0x01) in `find-hit-9` to `i64x2.all_true` (0xc3 0x01, same
    //    2-byte width & v128->i32 type): on pair [2,3] lane 0 is false and lane 1 is true, so all_true returns 0,
    //    skipping index 3 and flipping run_pos(0)/(1) to 9, proving the exact bitmask instruction executed!
    const ltOffsets = hit9SimdDec.simdOffsets.get(0x49);
    const maskOffsets = hit9SimdDec.simdOffsets.get(0xc4);
    assert.equal(ltOffsets && ltOffsets.length, 1, 'find-hit-9 must contain exactly 1 f64x2.lt instruction');
    assert.equal(maskOffsets && maskOffsets.length, 1, 'find-hit-9 must contain exactly 1 i64x2.bitmask instruction');
    const bodyBase = hit9Simd.body.byteOffset - posSimd.byteOffset;

    const mutLtSimd = new Uint8Array(posSimd);
    assert.equal(mutLtSimd[bodyBase + ltOffsets[0]], 0x49, 'Offset must point to f64x2.lt (0x49)');
    mutLtSimd[bodyBase + ltOffsets[0]] = 0x47; // f64x2.eq
    const mutLtPath = path.join(tmp, 'pos_mut_lt.wasm');
    fs.writeFileSync(mutLtPath, mutLtSimd);

    const mutMaskSimd = new Uint8Array(posSimd);
    assert.equal(mutMaskSimd[bodyBase + maskOffsets[0]], 0xc4, 'Offset must point to i64x2.bitmask (0xc4 0x01)');
    assert.equal(mutMaskSimd[bodyBase + maskOffsets[0] + 1], 0x01, 'i64x2.bitmask high ULEB byte must be 0x01');
    mutMaskSimd[bodyBase + maskOffsets[0]] = 0xc3; // i64x2.all_true (0xc3 0x01)
    const mutMaskPath = path.join(tmp, 'pos_mut_mask.wasm');
    fs.writeFileSync(mutMaskPath, mutMaskSimd);

    for (const [label, bytes] of [['mut_lt', mutLtSimd], ['mut_mask', mutMaskSimd]]) {
      const mutInst = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
      mutInst.exports.alien_lib_init();
      assert.equal(Number(mutInst.exports.run_pos(0)), 9, `Dynamic witness ${label}: run_pos(0) must flip 3 -> 9`);
      assert.equal(Number(mutInst.exports.run_pos(1)), 9, `Dynamic witness ${label}: run_pos(1) must flip 103 -> 9`);
    }

    // Direct-return (dir-ret) witness: in `find-hit-dir`, mutating f64x2.lt (0x49) -> f64x2.gt (0x4a)
    // triggers lane 0 (d2=20000 > 784) and returns 0 directly via Wasm `return` (unlike non-dir-ret which falls back to scalar -> 3).
    const dirInfo = getNamedBodyInfo(dirSimd, 'find-hit-dir');
    assertExportReaches(dirInfo.mod, 'run_dir', dirInfo.fidx);
    const dirDec = decodeFuncBodyFull(dirInfo.body);
    const dirLtOff = dirDec.simdOffsets.get(0x49);
    assert.equal(dirLtOff && dirLtOff.length, 1, 'find-hit-dir must contain exactly 1 f64x2.lt');
    const dirInst = new WebAssembly.Instance(new WebAssembly.Module(dirSimd), {});
    dirInst.exports.alien_lib_init();
    assert.equal(Number(dirInst.exports.run_dir()), 3, 'dir_simd run_dir() must return 3');
    const dirMut = new Uint8Array(dirSimd);
    const dirBase = dirInfo.body.byteOffset - dirSimd.byteOffset;
    assert.equal(dirMut[dirBase + dirLtOff[0]], 0x49);
    dirMut[dirBase + dirLtOff[0]] = 0x4a; // f64x2.gt
    const dirMutPath = path.join(tmp, 'dir_mut_gt.wasm');
    fs.writeFileSync(dirMutPath, dirMut);
    const dirMutInst = new WebAssembly.Instance(new WebAssembly.Module(dirMut), {});
    dirMutInst.exports.alien_lib_init();
    assert.equal(Number(dirMutInst.exports.run_dir()), 0, 'Dynamic dir-ret witness: mutating f64x2.lt->gt must return 0 directly');

    // Unframed `no-nat-pure` dir-ret witness: `find-hit-cold` has K=S=R=0 (neither xs nor ys is live across
    // `cold-alloc`), and `xa-be-wasm-rt-safe-set` proves `cold-alloc` -> `rt_f64_vec_make` is strictly acyclic
    // bounded-depth, so `find-hit-cold` is genuinely unframed (0 outlined frame helpers AND 0 inline accesses
    // to dynamically discovered $fp/$ssp globals) and safely uses raw Wasm `return` (`f64x2.lt->eq` flips 3 -> 10;
    // `f64x2.lt->gt` returns 0 directly; 100,000 in-module calls inside a single export activation show 0 leak).
    const LOOP_ITERS = 100000;
    const LOOP_MISSES = Math.ceil(LOOP_ITERS / 64); // i = 0, 64, 128, ... => 1563
    const LOOP_HITS = LOOP_ITERS - LOOP_MISSES; // 98437
    const COLD_LOOP_WANT = LOOP_HITS * (1 + 3) + LOOP_MISSES * (1 + 10); // 410941
    const COLD_LOOP_GT_WANT = LOOP_ITERS * (1 + 0); // 100000 (distinct from export-c error sentinel 0)
    const FRAMED_LOOP_WANT = LOOP_HITS * (1 + 3) + LOOP_MISSES * (1 + 109); // 565678

    const coldInfo = getNamedBodyInfo(coldSimd, 'find-hit-cold');
    const runColdInfo = getNamedBodyInfo(coldSimd, 'run-cold');
    const coldLoopInfo = getNamedBodyInfo(coldSimd, 'cold-loop');
    assertExportReaches(coldInfo.mod, 'run_cold', coldInfo.fidx);
    assertExportReaches(coldInfo.mod, 'run_cold_loop', coldLoopInfo.fidx);
    assertExportReaches(coldInfo.mod, 'run_cold_loop', coldInfo.fidx);
    const coldFrameGlobals = getFrameGlobalIndices(coldInfo.mod);
    assert.ok(coldFrameGlobals.size >= 2,
      `Non-vacuity control: coldSimd must discover >= 2 frame globals ($fp/$ssp), got ${coldFrameGlobals.size}`);
    const runColdFrame = getFrameActivity(coldInfo.mod, decodeFuncBodyFull(runColdInfo.body), coldFrameGlobals);
    assert.ok(runColdFrame.proHelpers.length > 0 && runColdFrame.epiHelpers.length > 0,
      'Non-vacuity control: run-cold must call __wasm_pro* and __wasm_epi* helpers');
    const coldLoopDec = decodeFuncBodyFull(coldLoopInfo.body);
    assert.ok(coldLoopDec.calls.has(coldInfo.fidx),
      'cold-loop must call find-hit-cold directly (must not inline it away)');
    const coldDec = decodeFuncBodyFull(coldInfo.body);
    const coldFrame = getFrameActivity(coldInfo.mod, coldDec, coldFrameGlobals);
    assert.deepEqual(getCalledFrameHelpers(coldInfo.mod, coldDec), [],
      'find-hit-cold (no-nat-pure, K=0) must emit 0 shadow-frame prologue/epilogue calls');
    assert.deepEqual(coldFrame.frameGlobalGets, [],
      'find-hit-cold must emit 0 inline global.get accesses on discovered frame globals ($fp/$ssp)');
    assert.deepEqual(coldFrame.frameGlobalSets, [],
      'find-hit-cold must emit 0 inline global.set accesses on discovered frame globals ($fp/$ssp)');
    const coldLtOff = coldDec.simdOffsets.get(0x49);
    assert.equal(coldLtOff && coldLtOff.length, 1, 'find-hit-cold must emit 1 f64x2.lt pre-loop');
    const coldBase = coldInfo.body.byteOffset - coldSimd.byteOffset;
    const coldMutEq = new Uint8Array(coldSimd); coldMutEq[coldBase + coldLtOff[0]] = 0x47;
    const coldMutGt = new Uint8Array(coldSimd); coldMutGt[coldBase + coldLtOff[0]] = 0x4a;
    const coldMutEqPath = path.join(tmp, 'cold_mut_eq.wasm');
    const coldMutGtPath = path.join(tmp, 'cold_mut_gt.wasm');
    fs.writeFileSync(coldMutEqPath, coldMutEq);
    fs.writeFileSync(coldMutGtPath, coldMutGt);
    for (const [label, bytes, want, loopWant] of [
      ['cold_orig', coldSimd, 3, COLD_LOOP_WANT],
      ['cold_eq', coldMutEq, 10, null],
      ['cold_gt_dir_ret', coldMutGt, 0, COLD_LOOP_GT_WANT],
    ]) {
      const ci = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
      ci.exports.alien_lib_init();
      assert.equal(Number(ci.exports.run_cold()), want, `${label}: expected ${want}`);
      if (loopWant !== null) {
        assert.equal(Number(ci.exports.run_cold_loop(LOOP_ITERS)), loopWant,
          `${label} in-module ${LOOP_ITERS}-iter loop: expected exact sum ${loopWant} with 0 shadow-stack overflow`);
      }
    }

    // Entry-framed soundness witness (`framed`, K=1 GC root `xs` live across `cold-alloc`): `find-hit-framed`
    // reads `xs[0]` after `(cold-alloc n)` so its shadow-frame prologue executes strictly BEFORE `f64x2.lt`
    // (`minProOff < ltOff - 1`), meaning a live shadow frame is active at the SIMD hit. Emitting raw Wasm
    // `return` there would skip `__wasm_epi` and leak shadow-stack frames on every hit. It STILL executes the
    // SIMD pre-loop (`f64x2.lt->eq` flips 3 -> 109), MUST fall back to scalar (`f64x2.lt->gt` -> 3, not 0),
    // and survives 100,000 in-module calls inside a single export activation with exact sum and 0 overflow.
    const framedInfo = getNamedBodyInfo(framedSimd, 'find-hit-framed');
    const runFramedInfo = getNamedBodyInfo(framedSimd, 'run-framed');
    const framedLoopInfo = getNamedBodyInfo(framedSimd, 'framed-loop');
    assertExportReaches(framedInfo.mod, 'run_framed', framedInfo.fidx);
    assertExportReaches(framedInfo.mod, 'run_framed_loop', framedLoopInfo.fidx);
    assertExportReaches(framedInfo.mod, 'run_framed_loop', framedInfo.fidx);
    const framedFrameGlobals = getFrameGlobalIndices(framedInfo.mod);
    assert.ok(framedFrameGlobals.size >= 2,
      `Non-vacuity control: framedSimd must discover >= 2 frame globals ($fp/$ssp), got ${framedFrameGlobals.size}`);
    const runFramedFrame = getFrameActivity(framedInfo.mod, decodeFuncBodyFull(runFramedInfo.body), framedFrameGlobals);
    assert.ok(runFramedFrame.proHelpers.length > 0,
      'Non-vacuity control: run-framed must call __wasm_pro*');
    const framedLoopDec = decodeFuncBodyFull(framedLoopInfo.body);
    assert.ok(framedLoopDec.calls.has(framedInfo.fidx),
      'framed-loop must call find-hit-framed directly (must not inline it away)');
    const framedDec = decodeFuncBodyFull(framedInfo.body);
    const framedFrame = getFrameActivity(framedInfo.mod, framedDec, framedFrameGlobals);
    const framedLtOff = framedDec.simdOffsets.get(0x49);
    assert.equal(framedLtOff && framedLtOff.length, 1, 'find-hit-framed must still emit 1 f64x2.lt pre-loop');
    assert.ok(framedFrame.proOffsets.length > 0 && framedFrame.minProOff < framedLtOff[0] - 1,
      `find-hit-framed (K=1) must push its shadow frame strictly BEFORE f64x2.lt (minProOff=${framedFrame.minProOff}, ltOpOff=${framedLtOff[0] - 1})`);
    assert.ok(framedFrame.epiCallOffsets.some((off) => off > framedLtOff[0]) ||
              framedFrame.frameGlobalSets.some((gs) => gs.off > framedLtOff[0]),
      'find-hit-framed must emit a frame epilogue after f64x2.lt');
    const framedBase = framedInfo.body.byteOffset - framedSimd.byteOffset;
    const framedMutEq = new Uint8Array(framedSimd); framedMutEq[framedBase + framedLtOff[0]] = 0x47;
    const framedMutGt = new Uint8Array(framedSimd); framedMutGt[framedBase + framedLtOff[0]] = 0x4a;
    const framedMutEqPath = path.join(tmp, 'framed_mut_eq.wasm');
    const framedMutGtPath = path.join(tmp, 'framed_mut_gt.wasm');
    fs.writeFileSync(framedMutEqPath, framedMutEq);
    fs.writeFileSync(framedMutGtPath, framedMutGt);
    for (const [label, bytes, want, loopWant] of [
      ['framed_orig', framedSimd, 3, FRAMED_LOOP_WANT],
      ['framed_eq', framedMutEq, 109, null],
      ['framed_gt_no_dir_ret', framedMutGt, 3, FRAMED_LOOP_WANT],
    ]) {
      const fi = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
      fi.exports.alien_lib_init();
      assert.equal(Number(fi.exports.run_framed()), want, `${label}: expected ${want}`);
      if (loopWant !== null) {
        assert.equal(Number(fi.exports.run_framed_loop(LOOP_ITERS)), loopWant,
          `${label} in-module ${LOOP_ITERS}-iter loop: expected exact sum ${loopWant} with 0 shadow-stack overflow`);
      }
    }

    // Current conservative-policy pin (NOT a soundness invariant): `find-hit-rec` calls recursive `cold-rec`
    // only on the cold miss exit, so `sw-pro` shrink-wraps `__wasm_pro_nat` + inline `$ssp` restore AFTER the
    // SIMD pre-loop (`minProOff > ltOff`). Its hot SIMD path is frameless, so dir-ret there would be sound;
    // dir-ret is suppressed today by the conservative `(not (get fx "framed"))` and `(fx= (or (get fx "nat") 0) 0)`
    // conjuncts in `src/xa_be_wasm_r5_leaf.aln` (`find-hit-rec` is an ssp-only frame, so `framed` is set because
    // `nat > 0`). Relaxing both for shrink-wrapped prologues that do not dominate the SIMD hit block is legal
    // and should update `rec_gt_policy_pin` from 3 to 0.
    const recInfo = getNamedBodyInfo(recSimd, 'find-hit-rec');
    const runRecInfo = getNamedBodyInfo(recSimd, 'run-rec');
    assertExportReaches(recInfo.mod, 'run_rec', recInfo.fidx);
    const recFrameGlobals = getFrameGlobalIndices(recInfo.mod);
    assert.ok(recFrameGlobals.size >= 2,
      `Non-vacuity control: recSimd must discover >= 2 frame globals ($fp/$ssp), got ${recFrameGlobals.size}`);
    const runRecFrame = getFrameActivity(recInfo.mod, decodeFuncBodyFull(runRecInfo.body), recFrameGlobals);
    assert.ok(runRecFrame.proHelpers.length > 0,
      'Non-vacuity control: run-rec must call __wasm_pro*');
    const recDec = decodeFuncBodyFull(recInfo.body);
    const recFrame = getFrameActivity(recInfo.mod, recDec, recFrameGlobals);
    const recLtOff = recDec.simdOffsets.get(0x49);
    assert.equal(recLtOff && recLtOff.length, 1, 'find-hit-rec must still emit 1 f64x2.lt pre-loop');
    assert.ok(recFrame.proCallOffsets.length > 0 && recFrame.minProOff > recLtOff[0],
      `find-hit-rec policy pin must confirm shrink-wrapped prologue strictly AFTER f64x2.lt (minProOff=${recFrame.minProOff}, ltOff=${recLtOff[0]})`);
    assert.ok(recFrame.frameGlobalGets.every((g) => g.off > recLtOff[0]),
      'find-hit-rec policy pin must have zero frame-global reads before f64x2.lt');
    assert.ok(recFrame.frameGlobalSets.some((gs) => gs.off > recFrame.minProOff),
      'find-hit-rec policy pin must observe inline $ssp epilogue global.set after shrink-wrapped prologue');
    const recBase = recInfo.body.byteOffset - recSimd.byteOffset;
    const recMutEq = new Uint8Array(recSimd); recMutEq[recBase + recLtOff[0]] = 0x47;
    const recMutGt = new Uint8Array(recSimd); recMutGt[recBase + recLtOff[0]] = 0x4a;
    const recMutEqPath = path.join(tmp, 'rec_mut_eq.wasm');
    const recMutGtPath = path.join(tmp, 'rec_mut_gt.wasm');
    fs.writeFileSync(recMutEqPath, recMutEq);
    fs.writeFileSync(recMutGtPath, recMutGt);
    for (const [label, bytes, want] of [['rec_orig', recSimd, 3], ['rec_eq', recMutEq, 10], ['rec_gt_policy_pin', recMutGt, 3]]) {
      const ri = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
      ri.exports.alien_lib_init();
      assert.equal(Number(ri.exports.run_rec()), want, `${label}: expected ${want}`);
    }

    // Runtime verification of matched-pair isolated modules in Node V8 (both flag=0 and flag=1):
    for (const [label, bytes, expName, cases] of [
      ['pos_simd', posSimd, 'run_pos', [[0, 3], [1, 103]]],
      ['pos_scalar', posScalar, 'run_pos', [[0, 3], [1, 103]]],
      ['rej_simd', rejSimd, 'run_rej', [[0, 9], [1, 100]]],
    ]) {
      const mod = new WebAssembly.Module(bytes);
      assert.equal(WebAssembly.Module.imports(mod).length, 0, `${label} must have 0 imports`);
      const inst = new WebAssembly.Instance(mod, {});
      inst.exports.alien_lib_init();
      for (const [arg, want] of cases) {
        assert.equal(Number(inst.exports[expName](arg)), want, `${label} ${expName}(${arg}) must return ${want}`);
      }
    }

    const ptw2Src = path.join(tmp, 'only_ptw2.aln');
    fs.writeFileSync(ptw2Src, `
(def- ro-peek ((xs &f64-vec) (ys &f64-vec) (j i64) (n i64)) -> i64
  (if (fx< j n)
    (if (f64< (f64+ (f64-vec-ref xs j) (f64-vec-ref ys j)) 0.0) j (ro-peek xs ys (fx+ j 1) n))
    n))
(def- bump2-inner ((xs !f64-vec) (ys !f64-vec) (i i64) (n i64) (t i64) (ticks i64)) -> f64
  (let ((h (ro-peek xs ys i n)))
    (if (fx>= h n) (bump2-outer xs ys (fx+ i 1) n t ticks)
      (bump2-inner (f64-vec-set xs h (f64+ (f64-vec-ref xs h) 1.0))
                   (f64-vec-set ys h (f64+ (f64-vec-ref ys h) 2.0))
                   (fx+ h 1) n t ticks))))
(def- bump2-outer ((xs !f64-vec) (ys !f64-vec) (i i64) (n i64) (t i64) (ticks i64)) -> f64
  (if (fx< i n)
    (bump2-inner (f64-vec-set xs i (f64+ (f64-vec-ref xs i) 1.0))
                 (f64-vec-set ys i (f64+ (f64-vec-ref ys i) 2.0))
                 (fx+ i 1) n t ticks)
    (if (fx< (fx+ t 1) ticks) (bump2-outer xs ys 0 n (fx+ t 1) ticks)
      (f64+ (f64-vec-ref xs 0) (f64-vec-ref ys 0)))))
(def- run-ptw2 ((n i64) (ticks i64)) -> i64
  (f64->int (bump2-outer (f64-vec-make n -5.0) (f64-vec-make n -5.0) 0 n 0 ticks)))
(export-c "run_ptw2" run-ptw2 ((n i32) (ticks i32)) -> i32)
`);
    const ptw2SimdPath = path.join(tmp, 'ptw2_simd.wasm');
    const ptw2Simd = compileWasm(ptw2Src, ptw2SimdPath, []);
    // Verify 2-param PTW twin `bump2-outer__pwf` is emitted, reached by `bump2-outer`, and dynamically
    // prove BOTH branches of the UNTOUCHED `bump2-outer` pointer-aliasing guard (`l.xor ptw_vb_1 ptw_vb`):
    // 1. Patch `bump2-outer__pwf` body to `unreachable` -> distinct vectors `(v1, v2)` trap (entering the twin).
    // 2. Leave `bump2-outer` 100% UNTOUCHED and patch ONLY the caller `run-ptw2` to pass `(v2, v2)` (same vector
    //    pointer for both writable params!) -> untouched `bump2-outer` wrapper MUST reject the aliased pair,
    //    bypass `bump2-outer__pwf` (no trap!), and execute the safe fallback!
    const ptw2Caller = getNamedBodyInfo(ptw2Simd, 'run-ptw2');
    const ptw2Wrap = getNamedBodyInfo(ptw2Simd, 'bump2-outer');
    const ptw2Twin = getNamedBodyInfo(ptw2Simd, 'bump2-outer__pwf');
    assertExportReaches(ptw2Wrap.mod, 'run_ptw2', ptw2Twin.fidx);
    const ptw2WrapDec = decodeFuncBodyFull(ptw2Wrap.body);
    assert.equal(ptw2WrapDec.xorOffsets.length, 1, '2-param PTW wrapper `bump2-outer` must emit 1 i64.xor (0x85) alias guard');
    const ptw2Inst = new WebAssembly.Instance(new WebAssembly.Module(ptw2Simd), {});
    ptw2Inst.exports.alien_lib_init();
    assert.equal(Number(ptw2Inst.exports.run_ptw2(8, 2)), -4, 'ptw2_simd run_ptw2(8, 2) must return -4');

    // Replace `bump2-outer__pwf` body (after local decls) with `unreachable; nop...; end`.
    let [twinLdecls, twinP] = readUleb(ptw2Twin.body, 0);
    for (let i = 0; i < twinLdecls; i++) { [, twinP] = readUleb(ptw2Twin.body, twinP); twinP = skipValType(ptw2Twin.body, twinP); }
    const ptw2TrapTwin = new Uint8Array(ptw2Simd);
    const twinAbs = (ptw2Twin.body.byteOffset - ptw2Simd.byteOffset) + twinP;
    const twinEndAbs = (ptw2Twin.body.byteOffset - ptw2Simd.byteOffset) + ptw2Twin.body.length;
    ptw2TrapTwin[twinAbs] = 0x00; // unreachable inside bump2-outer__pwf
    for (let k = twinAbs + 1; k < twinEndAbs - 1; k++) ptw2TrapTwin[k] = 0x01; // nop
    ptw2TrapTwin[twinEndAbs - 1] = 0x0b; // end
    const trapInst = new WebAssembly.Instance(new WebAssembly.Module(ptw2TrapTwin), {});
    trapInst.exports.alien_lib_init();
    assert.throws(() => trapInst.exports.run_ptw2(8, 2), WebAssembly.RuntimeError,
      'Distinct pointers must enter bump2-outer__pwf (hitting patched unreachable)');

    // Decode `run-ptw2`'s instruction list to locate the exact `call bump2-outer` and its 6 preceding args:
    // `[arg0: shadow-load v1 (local.get; i64.load)], [arg1: local.get v2], [0], [n], [0], [ticks], call bump2-outer`.
    // Replace arg0's `local.get; i64.load` span with `local.get v2; nop...` so `run-ptw2` passes `(v2, v2)`
    // directly into the 100% UNTOUCHED `bump2-outer` wrapper!
    const callerBody = ptw2Caller.body;
    const callerInsts = [];
    {
      let [cl, cp] = readUleb(callerBody, 0);
      for (let i = 0; i < cl; i++) { [, cp] = readUleb(callerBody, cp); cp = skipValType(callerBody, cp); }
      while (cp < callerBody.length) {
        const start = cp;
        const op = callerBody[cp++];
        let arg = null;
        if (op === 0x02 || op === 0x03 || op === 0x04 || op === 0x06) {
          const bt = callerBody[cp];
          if (bt === 0x40 || bt === 0x7f || bt === 0x7e || bt === 0x7d || bt === 0x7c || bt === 0x7b || bt === 0x70 || bt === 0x6f) cp++;
          else cp = skipSleb(callerBody, cp, 33, true);
        } else if (op === 0x10 || op === 0x12 || op === 0x20 || op === 0x21 || op === 0x22 || op === 0x23 || op === 0x24 || op === 0x0c || op === 0x0d) {
          [arg, cp] = readUleb(callerBody, cp);
        } else if (op >= 0x28 && op <= 0x3e) {
          cp = skipMemarg(callerBody, cp);
        } else if (op === 0x41) cp = skipSleb(callerBody, cp, 32);
        else if (op === 0x42) cp = skipSleb(callerBody, cp, 64);
        else if (op === 0x43) cp += 4;
        else if (op === 0x44) cp += 8;
        callerInsts.push({ op, arg, start, end: cp });
      }
    }
    const callIdx = callerInsts.findIndex((ins) => ins.op === 0x10 && ins.arg === ptw2Wrap.fidx);
    assert.ok(callIdx >= 7, 'Expected call to bump2-outer with 6 args in run-ptw2');
    const arg1Ins = callerInsts[callIdx - 5]; // local.get v2
    const arg0Load = callerInsts[callIdx - 6]; // i64.load v1
    const arg0Base = callerInsts[callIdx - 7]; // local.get frame_ptr
    assert.equal(arg1Ins.op, 0x20, 'Expected arg1 to be local.get v2');
    assert.equal(arg0Load.op, 0x29, 'Expected arg0 to be i64.load v1');
    assert.equal(arg0Base.op, 0x20, 'Expected arg0 base to be local.get');
    const arg1Bytes = callerBody.subarray(arg1Ins.start, arg1Ins.end);
    const arg0Span = arg0Load.end - arg0Base.start;
    assert.ok(arg0Span >= arg1Bytes.length, 'arg0 span must fit arg1 local.get bytes');
    const ptw2AliasCaller = new Uint8Array(ptw2TrapTwin);
    const callerAbs = (callerBody.byteOffset - ptw2Simd.byteOffset) + arg0Base.start;
    for (let k = 0; k < arg1Bytes.length; k++) ptw2AliasCaller[callerAbs + k] = arg1Bytes[k];
    for (let k = arg1Bytes.length; k < arg0Span; k++) ptw2AliasCaller[callerAbs + k] = 0x01; // nop
    const fbInst = new WebAssembly.Instance(new WebAssembly.Module(ptw2AliasCaller), {});
    fbInst.exports.alien_lib_init();
    const aliasedRes = Number(fbInst.exports.run_ptw2(8, 2));
    // With xs === ys aliased in fallback, tick 0 updates v[0]: -5 -> -4 -> -2 and tick 1: -2 -> -1 -> +1 => 1 + 1 = 2.
    assert.equal(aliasedRes, 2,
      'Alias guard witness: passing (v2, v2) at call site into untouched bump2-outer must bypass bump2-outer__pwf (no trap) and return exact fallback value 2');

    // 2. Full `test_v10_compiler_soundness.aln` Wasm32 runtime parity on SIMD128 & --wasm-no-simd (Node V8 + Bun JSC).
    const fullSrc = path.join(tmp, 'test_v10_full.aln');
    fs.writeFileSync(fullSrc, fs.readFileSync(SRC_FILE, 'utf8') + '\n(export-c "v10_soundness_run" run-all () -> i32)\n');
    const fullSimdPath = path.join(tmp, 'v10_simd.wasm');
    const fullScalarPath = path.join(tmp, 'v10_nosimd.wasm');
    const fullSimdBytes = compileWasm(fullSrc, fullSimdPath, []);
    const fullScalarBytes = compileWasm(fullSrc, fullScalarPath, ['--wasm-no-simd']);
    assert.equal(countSimdBodies(fullScalarBytes, 0x49, 0xc4).anySimd, 0,
      'Full --wasm-no-simd module must emit zero SIMD instructions or v128 types in every body');
    // Verify the full suite's own `find-hit-9` emits & executes SIMD (mutating f64x2.lt->eq flips v10_soundness_run 1 -> 0).
    const fullHit9 = getNamedBodyInfo(fullSimdBytes, 'find-hit-9');
    assertExportReaches(fullHit9.mod, 'v10_soundness_run', fullHit9.fidx);
    const fullHit9Dec = decodeFuncBodyFull(fullHit9.body);
    const fullLtOff = fullHit9Dec.simdOffsets.get(0x49);
    assert.equal(fullLtOff && fullLtOff.length, 1, 'Full suite find-hit-9 must emit 1 f64x2.lt');
    assert.equal(fullHit9Dec.simdOffsets.get(0xc4) && fullHit9Dec.simdOffsets.get(0xc4).length, 1, 'Full suite find-hit-9 must emit 1 i64x2.bitmask');
    const fullMut = new Uint8Array(fullSimdBytes);
    fullMut[(fullHit9.body.byteOffset - fullSimdBytes.byteOffset) + fullLtOff[0]] = 0x47;
    const fullMutInst = new WebAssembly.Instance(new WebAssembly.Module(fullMut), {});
    fullMutInst.exports.alien_lib_init();
    assert.equal(Number(fullMutInst.exports.v10_soundness_run()), 0,
      'Full suite dynamic witness: mutating find-hit-9 f64x2.lt->eq must flip v10_soundness_run from 1 to 0');
    for (const [label, bytes] of [['full_simd', fullSimdBytes], ['full_scalar', fullScalarBytes]]) {
      const mod = new WebAssembly.Module(bytes);
      assert.equal(WebAssembly.Module.imports(mod).length, 0, `${label} must have 0 imports`);
      const inst = new WebAssembly.Instance(mod, {});
      inst.exports.alien_lib_init();
      assert.equal(Number(inst.exports.v10_soundness_run()), 1, `${label} v10_soundness_run() must return 1`);
    }

    let bunNote = 'bun=SKIP';
    const homeBun = process.env.HOME ? path.join(process.env.HOME, 'bin', 'bun') : null;
    const bunBin = process.env.BUN_BIN
      || (homeBun && fs.existsSync(homeBun) ? homeBun : (fs.existsSync('/usr/local/bin/bun') ? '/usr/local/bin/bun' : 'bun'));
    try {
      const bunChildScript = `
        import fs from 'node:fs';
        if (typeof Bun !== 'object' || typeof Bun.version !== 'string') process.exit(3);
        for (const [p, fn, cases] of [
          [${JSON.stringify(posSimdPath)}, 'run_pos', [[[0], 3], [[1], 103]]],
          [${JSON.stringify(mutLtPath)}, 'run_pos', [[[0], 9], [[1], 9]]],
          [${JSON.stringify(mutMaskPath)}, 'run_pos', [[[0], 9], [[1], 9]]],
          [${JSON.stringify(dirSimdPath)}, 'run_dir', [[[], 3]]],
          [${JSON.stringify(dirMutPath)}, 'run_dir', [[[], 0]]],
          [${JSON.stringify(coldSimdPath)}, 'run_cold', [[[], 3]]],
          [${JSON.stringify(coldSimdPath)}, 'run_cold_loop', [[[${LOOP_ITERS}], ${COLD_LOOP_WANT}]]],
          [${JSON.stringify(coldMutEqPath)}, 'run_cold', [[[], 10]]],
          [${JSON.stringify(coldMutGtPath)}, 'run_cold', [[[], 0]]],
          [${JSON.stringify(coldMutGtPath)}, 'run_cold_loop', [[[${LOOP_ITERS}], ${COLD_LOOP_GT_WANT}]]],
          [${JSON.stringify(framedSimdPath)}, 'run_framed', [[[], 3]]],
          [${JSON.stringify(framedSimdPath)}, 'run_framed_loop', [[[${LOOP_ITERS}], ${FRAMED_LOOP_WANT}]]],
          [${JSON.stringify(framedMutEqPath)}, 'run_framed', [[[], 109]]],
          [${JSON.stringify(framedMutGtPath)}, 'run_framed', [[[], 3]]],
          [${JSON.stringify(framedMutGtPath)}, 'run_framed_loop', [[[${LOOP_ITERS}], ${FRAMED_LOOP_WANT}]]],
          [${JSON.stringify(recSimdPath)}, 'run_rec', [[[], 3]]],
          [${JSON.stringify(recMutEqPath)}, 'run_rec', [[[], 10]]],
          [${JSON.stringify(recMutGtPath)}, 'run_rec', [[[], 3]]],
          [${JSON.stringify(ptw2SimdPath)}, 'run_ptw2', [[[8, 2], -4]]],
          [${JSON.stringify(posScalarPath)}, 'run_pos', [[[0], 3], [[1], 103]]],
          [${JSON.stringify(rejSimdPath)}, 'run_rej', [[[0], 9], [[1], 100]]],
          [${JSON.stringify(fullSimdPath)}, 'v10_soundness_run', [[[], 1]]],
          [${JSON.stringify(fullScalarPath)}, 'v10_soundness_run', [[[], 1]]],
        ]) {
          const inst = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(p)), {});
          inst.exports.alien_lib_init();
          for (const [args, want] of cases) {
            if (Number(inst.exports[fn](...args)) !== want) process.exit(2);
          }
        }
        console.log('BUN_OK:' + Bun.version);
      `;
      // Negative check: running the Bun probe script under Node MUST fail (exit 3), preventing BUN_BIN=node impersonation.
      assert.throws(() => execFileSync(process.execPath, ['-e', bunChildScript], { stdio: 'pipe' }),
        (err) => Boolean(err && err.status === 3),
        'Bun probe script must exit 3 on Node runtime');
      const out = execFileSync(bunBin, ['-e', bunChildScript], { encoding: 'utf8', stdio: 'pipe' }).trim();
      assert.ok(out.startsWith('BUN_OK:'), `Bun JSC checks must report BUN_OK:<ver>, got ${out}`);
      bunNote = 'bun=PASS';
    } catch (e) {
      if (e && e.code === 'ENOENT' && !process.env.BUN_BIN) {
        console.log('[SKIP] games_v10_wasm_simd bun runtime: bun not installed on host');
        bunNote = 'bun=SKIP';
      } else {
        throw e;
      }
    }

    console.log(`[PASS] games_v10_wasm_simd: fail-closed decoder + Wasm name section verified exact \`find-hit-9\` body emits f64x2.lt+i64x2.bitmask (0 SIMD in --wasm-no-simd & exact \`find-hit-rej\`), Node=PASS, ${bunNote}`);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}

main();
