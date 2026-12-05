#!/usr/bin/env node
"use strict";

// Mini-Alien 4-workload benchmark implementation (Node.js stdlib only).
//
// CLI:
//   node mini_alien.js parse-audit <aln-file>
//   node mini_alien.js eval-symbolic <bench/workload_eval.aln>
//   node mini_alien.js parallel-batch <repo-root> <workers>
//   node mini_alien.js live-codegen <n-funcs> <iters-per-func>

const fs = require("node:fs");
const path = require("node:path");
const { Worker, isMainThread, parentPort, workerData } = require("node:worker_threads");

// ============================================================================
// 1. ASCII Tables & Hashing
// ============================================================================

const IS_WS = new Uint8Array(256);
const IS_DELIM = new Uint8Array(256);
for (const c of [32, 9, 10, 13, 11, 12]) { IS_WS[c] = 1; IS_DELIM[c] = 1; }
for (const c of [40, 41, 59, 34, 39]) IS_DELIM[c] = 1;

function fnv1aString(s) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function mix32(x) {
  x = Math.imul(x ^ (x >>> 16), 0x85ebca6b);
  x = Math.imul(x ^ (x >>> 13), 0xc2b2ae35);
  return (x ^ (x >>> 16)) >>> 0;
}

function popcnt32(x) {
  x = x - ((x >>> 1) & 0x55555555);
  x = (x & 0x33333333) + ((x >>> 2) & 0x33333333);
  return Math.imul((x + (x >>> 4)) & 0x0f0f0f0f, 0x01010101) >>> 24;
}

function die(msg) {
  process.stderr.write(`mini_alien: error: ${msg}\n`);
  process.exit(1);
}

// ============================================================================
// 2. Flat Typed-Array Symbol Interner
// ============================================================================

const SYM_T = 0, SYM_QUOTE = 1, SYM_DOT = 2, SYM_DEFUN = 3, SYM_DEFUN_LOCAL = 4;
const SYM_DEFVAR = 5, SYM_DEF = 6, SYM_DEF_LOCAL = 7;

const SYM_FLAG_BUILTIN = 1, SYM_FLAG_SPECIAL = 2, SYM_FLAG_DEFUN = 4;
const SYM_FLAG_GLOBAL = 8, SYM_FLAG_CONST = 16;

const SP_NONE = 0, SP_QUOTE = 1, SP_LET = 2, SP_LETSTAR = 3, SP_LAMBDA = 4;
const SP_MV_LET = 5, SP_CASE = 6, SP_COND = 7, SP_DEFUN = 8, SP_DEFUN_LOCAL = 9;
const SP_DEFVAR = 10, SP_OTHER = 11;

class SymTable {
  constructor(initCap = 4096) {
    let capPow2 = 1024;
    while (capPow2 < initCap) capPow2 <<= 1;
    const ecap = capPow2 >> 1;
    this.count = 0;
    this.entryCap = ecap;
    this.nameOff = new Int32Array(ecap);
    this.nameLen = new Int32Array(ecap);
    this.hash = new Uint32Array(ecap);
    this.flags = new Uint8Array(ecap);
    this.special = new Uint8Array(ecap);
    this.arity = new Int32Array(ecap);
    this.boundCount = new Int32Array(ecap);
    this.nameBuf = new Uint8Array(capPow2 * 8);
    this.namePos = 0;
    this.buckets = new Int32Array(capPow2);
    this.strCache = [];
    this.initCore();
  }

  initCore() {
    for (const s of ["t", "quote", ".", "defun", "defun-local", "defvar", "def", "def-"]) {
      this.internString(s);
    }
  }

  reset() {
    this.count = 0;
    this.namePos = 0;
    this.buckets.fill(0);
    this.strCache.length = 0;
    this.initCore();
  }

  growEntries() {
    const ncap = this.entryCap * 2;
    const grow = (Ctor, old) => { const a = new Ctor(ncap); a.set(old); return a; };
    this.nameOff = grow(Int32Array, this.nameOff);
    this.nameLen = grow(Int32Array, this.nameLen);
    this.hash = grow(Uint32Array, this.hash);
    this.flags = grow(Uint8Array, this.flags);
    this.special = grow(Uint8Array, this.special);
    this.arity = grow(Int32Array, this.arity);
    this.boundCount = grow(Int32Array, this.boundCount);
    this.entryCap = ncap;
  }

  growBuckets() {
    const ncap = this.buckets.length * 2;
    const nb = new Int32Array(ncap);
    const mask = ncap - 1;
    const hashes = this.hash;
    for (let i = 0; i < this.count; i++) {
      let idx = hashes[i] & mask;
      while (nb[idx] !== 0) idx = (idx + 1) & mask;
      nb[idx] = i + 1;
    }
    this.buckets = nb;
  }

  internLowerBytes(buf, start, len, h) {
    if ((this.count + 1) * 10 >= this.buckets.length * 7) this.growBuckets();
    const buckets = this.buckets;
    const mask = buckets.length - 1;
    const hashes = this.hash;
    const nameLen = this.nameLen;
    const nameOff = this.nameOff;
    const nameBuf = this.nameBuf;
    let idx = h & mask;
    while (true) {
      const slot = buckets[idx];
      if (slot === 0) break;
      const id = slot - 1;
      if (hashes[id] === h && nameLen[id] === len) {
        const off = nameOff[id];
        let k = 0;
        while (k < len && nameBuf[off + k] === buf[start + k]) k++;
        if (k === len) return id;
      }
      idx = (idx + 1) & mask;
    }

    const id = this.count;
    if (id >= this.entryCap) this.growEntries();
    if (this.namePos + len > this.nameBuf.length) {
      let ncap = this.nameBuf.length * 2;
      while (ncap < this.namePos + len) ncap *= 2;
      const nb = new Uint8Array(ncap);
      nb.set(this.nameBuf);
      this.nameBuf = nb;
    }
    const off = this.namePos;
    const nb = this.nameBuf;
    for (let k = 0; k < len; k++) nb[off + k] = buf[start + k];
    this.namePos = off + len;
    this.nameOff[id] = off;
    this.nameLen[id] = len;
    this.hash[id] = h;
    this.flags[id] = 0;
    this.special[id] = SP_NONE;
    this.arity[id] = -1;
    this.boundCount[id] = 0;
    this.count = id + 1;
    this.buckets[idx] = id + 1;
    return id;
  }

  internString(s) {
    const b = Buffer.from(s, "utf8");
    let h = 2166136261;
    for (let i = 0; i < b.length; i++) {
      h ^= b[i];
      h = Math.imul(h, 16777619);
    }
    return this.internLowerBytes(b, 0, b.length, h >>> 0);
  }

  name(id) {
    let s = this.strCache[id];
    if (s === undefined) {
      const off = this.nameOff[id];
      s = Buffer.from(this.nameBuf.buffer, this.nameBuf.byteOffset + off, this.nameLen[id]).toString("utf8");
      this.strCache[id] = s;
    }
    return s;
  }
}

// ============================================================================
// 3. Flat Int32 Typed-Array Arena AST & Single-Pass S-Expression Parser
// ============================================================================

const NODE_NIL = 0, NODE_INT = 1, NODE_NUM = 2, NODE_BIGINT = 3;
const NODE_STR = 4, NODE_SYM = 5, NODE_LIST = 6, NODE_DOTTED = 7, NODE_VEC = 8;

class Parser {
  constructor(syms) {
    this.syms = syms;
    this.nodeCap = 16384;
    this.nodeCount = 0;
    this.nodeKind = new Uint8Array(this.nodeCap);
    this.nodeCnt = new Int32Array(this.nodeCap);
    this.nodeVal = new Int32Array(this.nodeCap);
    this.childCap = 16384;
    this.childCount = 0;
    this.children = new Int32Array(this.childCap);
    this.strs = [];
    this.nums = [];
    this.frameCap = 256;
    this.frameTop = 0;
    this.frameKind = new Uint8Array(this.frameCap);
    this.frameOff = new Int32Array(this.frameCap);
    this.frameQuotes = new Int32Array(this.frameCap);
    this.itemCap = 4096;
    this.itemTop = 0;
    this.itemStack = new Int32Array(this.itemCap);
    this.strScratch = Buffer.allocUnsafe(256);
    this.lowerScratch = new Uint8Array(128);
    this.countStack = new Int32Array(4096);
  }

  reset(est) {
    this.nodeCount = 0;
    this.childCount = 0;
    this.strs.length = 0;
    this.nums.length = 0;
    this.frameTop = 0;
    this.itemTop = 0;
    if (est > this.nodeCap) {
      this.nodeCap = est;
      this.nodeKind = new Uint8Array(est);
      this.nodeCnt = new Int32Array(est);
      this.nodeVal = new Int32Array(est);
    }
    if (est > this.childCap) {
      this.childCap = est;
      this.children = new Int32Array(est);
    }
  }

  growNodes() {
    const ncap = this.nodeCap * 2;
    const nk = new Uint8Array(ncap); nk.set(this.nodeKind); this.nodeKind = nk;
    const nc = new Int32Array(ncap); nc.set(this.nodeCnt); this.nodeCnt = nc;
    const nv = new Int32Array(ncap); nv.set(this.nodeVal); this.nodeVal = nv;
    this.nodeCap = ncap;
  }

  ensureChildren(extra) {
    if (this.childCount + extra <= this.childCap) return;
    let ncap = this.childCap * 2;
    while (ncap < this.childCount + extra) ncap *= 2;
    const nc = new Int32Array(ncap);
    nc.set(this.children);
    this.children = nc;
    this.childCap = ncap;
  }

  growFrames() {
    const ncap = this.frameCap * 2;
    const fk = new Uint8Array(ncap); fk.set(this.frameKind); this.frameKind = fk;
    const fo = new Int32Array(ncap); fo.set(this.frameOff); this.frameOff = fo;
    const fq = new Int32Array(ncap); fq.set(this.frameQuotes); this.frameQuotes = fq;
    this.frameCap = ncap;
  }

  pushItem(id) {
    if (this.itemTop >= this.itemCap) {
      const ncap = this.itemCap * 2;
      const ni = new Int32Array(ncap);
      ni.set(this.itemStack);
      this.itemStack = ni;
      this.itemCap = ncap;
    }
    this.itemStack[this.itemTop++] = id;
  }

  addNode(kind, cnt, val) {
    const id = this.nodeCount;
    if (id >= this.nodeCap) this.growNodes();
    this.nodeKind[id] = kind;
    this.nodeCnt[id] = cnt;
    this.nodeVal[id] = val;
    this.nodeCount = id + 1;
    return id;
  }

  wrapQuotes(nodeID, quotes) {
    for (let q = 0; q < quotes; q++) {
      const qSym = this.addNode(NODE_SYM, 0, SYM_QUOTE);
      this.ensureChildren(2);
      const off = this.childCount;
      this.children[off] = qSym;
      this.children[off + 1] = nodeID;
      this.childCount = off + 2;
      nodeID = this.addNode(NODE_LIST, 2, off);
    }
    return nodeID;
  }

  closeFrame(kind, itemOff, itemEnd) {
    const n = itemEnd - itemOff;
    const items = this.itemStack;
    if (kind === 2) {
      this.ensureChildren(n);
      const off = this.childCount;
      const ch = this.children;
      for (let i = 0; i < n; i++) ch[off + i] = items[itemOff + i];
      this.childCount = off + n;
      return this.addNode(NODE_VEC, n, off);
    }
    if (n === 0) return this.addNode(NODE_NIL, 0, 0);
    if (n >= 3) {
      const penID = items[itemEnd - 2];
      if (this.nodeKind[penID] === NODE_SYM && this.nodeVal[penID] === SYM_DOT) {
        const tailID = items[itemEnd - 1];
        const prefLen = n - 2;
        const tailKind = this.nodeKind[tailID];
        if (tailKind === NODE_NIL) {
          this.ensureChildren(prefLen);
          const off = this.childCount;
          const ch = this.children;
          for (let i = 0; i < prefLen; i++) ch[off + i] = items[itemOff + i];
          this.childCount = off + prefLen;
          return this.addNode(NODE_LIST, prefLen, off);
        }
        if (tailKind === NODE_LIST || tailKind === NODE_DOTTED) {
          const tCnt = this.nodeCnt[tailID];
          const tOff = this.nodeVal[tailID];
          const extra = tailKind === NODE_DOTTED ? 1 : 0;
          this.ensureChildren(prefLen + tCnt + extra);
          const off = this.childCount;
          const ch = this.children;
          for (let i = 0; i < prefLen; i++) ch[off + i] = items[itemOff + i];
          for (let i = 0; i < tCnt + extra; i++) ch[off + prefLen + i] = ch[tOff + i];
          this.childCount = off + prefLen + tCnt + extra;
          return this.addNode(tailKind, prefLen + tCnt, off);
        }
        this.ensureChildren(prefLen + 1);
        const off = this.childCount;
        const ch = this.children;
        for (let i = 0; i < prefLen; i++) ch[off + i] = items[itemOff + i];
        ch[off + prefLen] = tailID;
        this.childCount = off + prefLen + 1;
        return this.addNode(NODE_DOTTED, prefLen, off);
      }
    }
    this.ensureChildren(n);
    const off = this.childCount;
    const ch = this.children;
    for (let i = 0; i < n; i++) ch[off + i] = items[itemOff + i];
    this.childCount = off + n;
    return this.addNode(NODE_LIST, n, off);
  }

  parseAtom(src, start, end) {
    const tlen = end - start;
    const b0 = src[start];

    if ((b0 >= 48 && b0 <= 57) || (b0 === 45 && tlen > 1 && src[start + 1] >= 48 && src[start + 1] <= 57)) {
      const neg = b0 === 45;
      const dstart = neg ? start + 1 : start;
      const dlen = end - dstart;
      let allDigits = true;
      if (dlen <= 9) {
        let mag = 0;
        for (let k = dstart; k < end; k++) {
          const c = src[k];
          if (c < 48 || c > 57) { allDigits = false; break; }
          mag = mag * 10 + (c - 48);
        }
        if (allDigits) return this.addNode(NODE_INT, 0, neg ? -mag : mag);
      } else {
        for (let k = dstart; k < end; k++) {
          const c = src[k];
          if (c < 48 || c > 57) { allDigits = false; break; }
        }
        if (allDigits) {
          const raw = src.toString("utf8", start, end);
          const bi = BigInt(raw);
          if (bi >= -2147483648n && bi <= 2147483647n) return this.addNode(NODE_INT, 0, Number(bi));
          if (bi >= -9007199254740991n && bi <= 9007199254740991n) {
            const idx = this.nums.length;
            this.nums.push(Number(bi));
            return this.addNode(NODE_NUM, 0, idx);
          }
          const idx = this.strs.length;
          this.strs.push(raw);
          return this.addNode(NODE_BIGINT, idx, 0);
        }
      }
    }

    let h = 2166136261;
    let hasUpper = false;
    for (let i = start; i < end; i++) {
      const c = src[i];
      if (c >= 65 && c <= 90) { hasUpper = true; break; }
      h ^= c;
      h = Math.imul(h, 16777619);
    }
    if (!hasUpper) {
      if (tlen === 3 && src[start] === 110 && src[start + 1] === 105 && src[start + 2] === 108) {
        return this.addNode(NODE_NIL, 0, 0);
      }
      return this.addNode(NODE_SYM, 0, this.syms.internLowerBytes(src, start, tlen, h >>> 0));
    }

    if (this.lowerScratch.length < tlen) {
      let ncap = this.lowerScratch.length * 2;
      while (ncap < tlen) ncap *= 2;
      this.lowerScratch = new Uint8Array(ncap);
    }
    const low = this.lowerScratch;
    h = 2166136261;
    for (let i = 0; i < tlen; i++) {
      let c = src[start + i];
      if (c >= 65 && c <= 90) c += 32;
      low[i] = c;
      h ^= c;
      h = Math.imul(h, 16777619);
    }
    if (tlen === 3 && low[0] === 110 && low[1] === 105 && low[2] === 108) {
      return this.addNode(NODE_NIL, 0, 0);
    }
    return this.addNode(NODE_SYM, 0, this.syms.internLowerBytes(low, 0, tlen, h >>> 0));
  }

  parseAll(src) {
    const est = ((src.length / 3) | 0) + 128;
    this.reset(est);
    this.frameKind[0] = 0;
    this.frameOff[0] = 0;
    this.frameQuotes[0] = 0;
    this.frameTop = 1;

    const n = src.length;
    let pos = 0;
    while (pos < n) {
      const b = src[pos];
      if (IS_WS[b]) { pos++; continue; }
      if (b === 59) {
        pos++;
        while (pos < n && src[pos] !== 10) pos++;
        continue;
      }
      if (b === 39) { this.frameQuotes[this.frameTop - 1]++; pos++; continue; }
      if (b === 40) {
        if (this.frameTop >= this.frameCap) this.growFrames();
        const ft = this.frameTop++;
        this.frameKind[ft] = 1;
        this.frameOff[ft] = this.itemTop;
        this.frameQuotes[ft] = 0;
        pos++;
        continue;
      }
      if (b === 35 && pos + 1 < n && src[pos + 1] === 40) {
        if (this.frameTop >= this.frameCap) this.growFrames();
        const ft = this.frameTop++;
        this.frameKind[ft] = 2;
        this.frameOff[ft] = this.itemTop;
        this.frameQuotes[ft] = 0;
        pos += 2;
        continue;
      }
      if (b === 41) {
        if (this.frameTop <= 1) die(`unexpected ')' at offset ${pos}`);
        const ft = --this.frameTop;
        if (this.frameQuotes[ft] !== 0) die(`dangling quote before ')' at offset ${pos}`);
        const fOff = this.frameOff[ft];
        let exprID = this.closeFrame(this.frameKind[ft], fOff, this.itemTop);
        this.itemTop = fOff;
        const pft = this.frameTop - 1;
        const pq = this.frameQuotes[pft];
        if (pq > 0) { exprID = this.wrapQuotes(exprID, pq); this.frameQuotes[pft] = 0; }
        this.pushItem(exprID);
        pos++;
        continue;
      }
      if (b === 34) {
        pos++;
        const start = pos;
        let hasEsc = false;
        while (pos < n) {
          const c = src[pos];
          if (c === 34) break;
          if (c === 92) { hasEsc = true; break; }
          pos++;
        }
        let sval;
        if (!hasEsc) {
          if (pos >= n) die("unterminated string literal");
          sval = src.toString("utf8", start, pos);
          pos++;
        } else {
          let slen = pos - start;
          if (this.strScratch.length < slen + 64) {
            this.strScratch = Buffer.allocUnsafe(Math.max(this.strScratch.length * 2, slen + 64));
          }
          src.copy(this.strScratch, 0, start, pos);
          let closed = false;
          while (pos < n) {
            const c = src[pos];
            if (c === 34) { pos++; closed = true; break; }
            if (slen + 4 >= this.strScratch.length) {
              const nb = Buffer.allocUnsafe(this.strScratch.length * 2);
              this.strScratch.copy(nb, 0, 0, slen);
              this.strScratch = nb;
            }
            if (c === 92 && pos + 1 < n) {
              const esc = src[pos + 1];
              pos += 2;
              this.strScratch[slen++] = esc === 110 ? 10 : esc === 116 ? 9 : esc === 114 ? 13 : esc;
            } else {
              this.strScratch[slen++] = c;
              pos++;
            }
          }
          if (!closed) die("unterminated string literal");
          sval = this.strScratch.toString("utf8", 0, slen);
        }
        const idx = this.strs.length;
        this.strs.push(sval);
        let exprID = this.addNode(NODE_STR, idx, 0);
        const pft = this.frameTop - 1;
        const pq = this.frameQuotes[pft];
        if (pq > 0) { exprID = this.wrapQuotes(exprID, pq); this.frameQuotes[pft] = 0; }
        this.pushItem(exprID);
        continue;
      }

      const start = pos;
      pos++;
      while (pos < n && !IS_DELIM[src[pos]]) pos++;
      let exprID = this.parseAtom(src, start, pos);
      const pft = this.frameTop - 1;
      const pq = this.frameQuotes[pft];
      if (pq > 0) { exprID = this.wrapQuotes(exprID, pq); this.frameQuotes[pft] = 0; }
      this.pushItem(exprID);
    }

    if (this.frameTop !== 1 || this.frameQuotes[0] !== 0) {
      die("unclosed list/vector or dangling quote");
    }
    return this.itemTop;
  }

  countNodes(root) {
    const nodeKind = this.nodeKind;
    if (nodeKind[root] < NODE_LIST) return 1;
    const nodeCnt = this.nodeCnt;
    const nodeVal = this.nodeVal;
    const children = this.children;
    let stack = this.countStack;
    let sp = 1;
    stack[0] = root;
    let total = 0;
    while (sp > 0) {
      const id = stack[--sp];
      total++;
      const k = nodeKind[id];
      if (k >= NODE_LIST) {
        const off = nodeVal[id];
        const end = off + nodeCnt[id] + (k === NODE_DOTTED ? 1 : 0);
        const need = sp + (end - off);
        if (need > stack.length) {
          let ncap = stack.length * 2;
          while (ncap < need) ncap *= 2;
          const ns = new Int32Array(ncap);
          ns.set(stack);
          stack = ns;
          this.countStack = ns;
        }
        for (let i = off; i < end; i++) {
          const cid = children[i];
          if (nodeKind[cid] < NODE_LIST) total++;
          else stack[sp++] = cid;
        }
      }
    }
    return total;
  }
}

// ============================================================================
// 4. Workload 1: parse-audit <aln-file>
// ============================================================================

const ALIEN_BUILTINS = (
  "cons car cdr cadr cddr caar cdar list null not pairp symbolp stringp " +
  "numberp functionp eq equal append reverse length nth elt assoc member " +
  "+ - * / mod < > <= >= = string-length string-ref substring " +
  "string-append string-downcase char-code symbol-to-string " +
  "string-to-symbol string-to-number number-to-string format-sexp " +
  "parse-lisp format-program print print-err read-file write-file cli-args " +
  "apply funcall error vec vec-ref vec-set vec-len vecp make-map map-get " +
  "map-put map-del map-has map-len map-keys mapp bytes-byte bytes-u32 " +
  "bytes-u64 bytes-concat bytes-patch-u32 bytes-write-file bytes-u32-at " +
  "bytes-u64-at char-code-at string-eq-at string-find string-join " +
  "xa-jit-call fx+ fx- fx* fx/ fxmod fx< fx> fx<= fx>= fx= fxand fxor " +
  "fxxor fxshl fxshr spawn self pidp send recv recv-timeout monitor " +
  "node-listen node-connect make-pid sys-argv sys-stat sys-mkdir " +
  "sys-rename sys-unlink sys-time-ns sys-readdir sys-exec " +
  "len at put str sym int cat sub byte get has del map"
).split(" ");

const ALIEN_SPECIALS = [
  ["quote", SP_QUOTE], ["let", SP_LET], ["let*", SP_LETSTAR], ["lambda", SP_LAMBDA],
  ["mv-let", SP_MV_LET], ["bind", SP_MV_LET], ["case", SP_CASE], ["cond", SP_COND],
  ["defun", SP_DEFUN], ["def", SP_DEFUN], ["defun-local", SP_DEFUN_LOCAL], ["def-", SP_DEFUN_LOCAL],
  ["defvar", SP_DEFVAR], ["if", SP_OTHER], ["and", SP_OTHER], ["or", SP_OTHER],
  ["progn", SP_OTHER], ["setq", SP_OTHER], ["while", SP_OTHER], ["catch-return", SP_OTHER],
  ["return-val", SP_OTHER], ["values", SP_OTHER], ["struct", SP_OTHER], ["export", SP_OTHER],
];

const OK_SYM_MASK = SYM_FLAG_DEFUN | SYM_FLAG_GLOBAL | SYM_FLAG_BUILTIN | SYM_FLAG_CONST;

function registerAuditSymbols(syms) {
  for (let i = 0; i < ALIEN_BUILTINS.length; i++) {
    syms.flags[syms.internString(ALIEN_BUILTINS[i])] |= SYM_FLAG_BUILTIN;
  }
  for (let i = 0; i < ALIEN_SPECIALS.length; i++) {
    const id = syms.internString(ALIEN_SPECIALS[i][0]);
    syms.flags[id] |= SYM_FLAG_SPECIAL;
    syms.special[id] = ALIEN_SPECIALS[i][1];
  }
  syms.flags[SYM_T] |= SYM_FLAG_CONST;
  syms.flags[syms.internString("nil")] |= SYM_FLAG_CONST;
}

class Auditor {
  constructor(parser, syms) {
    this.p = parser;
    this.syms = syms;
    this.issues = 0;
  }

  bindParamList(nodeID, delta) {
    const p = this.p;
    const k = p.nodeKind[nodeID];
    if (k !== NODE_LIST && k !== NODE_DOTTED) return;
    const off = p.nodeVal[nodeID];
    const end = off + p.nodeCnt[nodeID];
    const children = p.children, nodeKind = p.nodeKind, nodeVal = p.nodeVal;
    const bound = this.syms.boundCount;
    for (let i = off; i < end; i++) {
      const cid = children[i];
      if (nodeKind[cid] === NODE_SYM) bound[nodeVal[cid]] += delta;
    }
  }

  bindLetVars(bOff, bEnd, delta) {
    const p = this.p;
    const children = p.children, nodeKind = p.nodeKind, nodeVal = p.nodeVal;
    const bound = this.syms.boundCount;
    for (let i = bOff; i < bEnd; i++) {
      const pairID = children[i];
      const pk = nodeKind[pairID];
      const vsID = (pk === NODE_LIST || pk === NODE_DOTTED) ? children[nodeVal[pairID]] : pairID;
      if (nodeKind[vsID] === NODE_SYM) bound[nodeVal[vsID]] += delta;
    }
  }

  auditRange(off, end) {
    const p = this.p;
    const nodeKind = p.nodeKind, nodeVal = p.nodeVal, children = p.children;
    const bound = this.syms.boundCount, flags = this.syms.flags;
    for (let i = off; i < end; i++) {
      const id = children[i];
      const k = nodeKind[id];
      if (k === NODE_SYM) {
        const sid = nodeVal[id];
        if (bound[sid] === 0 && (flags[sid] & OK_SYM_MASK) === 0) this.issues++;
      } else if (k >= NODE_LIST) {
        this.auditExpr(id);
      }
    }
  }

  auditExpr(id) {
    const p = this.p;
    const nodeKind = p.nodeKind, nodeCnt = p.nodeCnt, nodeVal = p.nodeVal, children = p.children;
    const bound = this.syms.boundCount, flags = this.syms.flags;
    const k = nodeKind[id];
    if (k === NODE_SYM) {
      const sid = nodeVal[id];
      if (bound[sid] === 0 && (flags[sid] & OK_SYM_MASK) === 0) this.issues++;
      return;
    }
    if (k === NODE_VEC) {
      const off = nodeVal[id];
      this.auditRange(off, off + nodeCnt[id]);
      return;
    }
    if (k !== NODE_LIST && k !== NODE_DOTTED) return;

    const off = nodeVal[id];
    const cnt = nodeCnt[id];
    const hasTail = k === NODE_DOTTED;
    const headID = children[off];
    const argStart = off + 1;
    const argEnd = off + cnt;
    const argLen = cnt - 1;

    if (nodeKind[headID] !== NODE_SYM) {
      this.auditExpr(headID);
      this.auditRange(argStart, argEnd);
      if (hasTail) this.auditExpr(children[off + cnt]);
      return;
    }

    const hsid = nodeVal[headID];
    if ((flags[hsid] & SYM_FLAG_SPECIAL) !== 0) {
      const sp = this.syms.special[hsid];
      if (sp === SP_QUOTE) return;
      if (sp === SP_LET || sp === SP_LETSTAR) {
        if (argLen === 0) return;
        const bID = children[argStart];
        const bk = nodeKind[bID];
        if (bk === NODE_LIST || bk === NODE_DOTTED) {
          const bOff = nodeVal[bID];
          const bEnd = bOff + nodeCnt[bID];
          if (sp === SP_LET) {
            for (let i = bOff; i < bEnd; i++) {
              const pairID = children[i];
              const pk = nodeKind[pairID];
              if ((pk === NODE_LIST || pk === NODE_DOTTED) && nodeCnt[pairID] >= 2) {
                this.auditExpr(children[nodeVal[pairID] + 1]);
              }
            }
            this.bindLetVars(bOff, bEnd, 1);
          } else {
            for (let i = bOff; i < bEnd; i++) {
              const pairID = children[i];
              const pk = nodeKind[pairID];
              if (pk === NODE_LIST || pk === NODE_DOTTED) {
                const pOff = nodeVal[pairID];
                if (nodeCnt[pairID] >= 2) this.auditExpr(children[pOff + 1]);
                const vsID = children[pOff];
                if (nodeKind[vsID] === NODE_SYM) bound[nodeVal[vsID]]++;
              } else if (pk === NODE_SYM) {
                bound[nodeVal[pairID]]++;
              }
            }
          }
          this.auditRange(argStart + 1, argEnd);
          if (hasTail) this.auditExpr(children[off + cnt]);
          this.bindLetVars(bOff, bEnd, -1);
        } else {
          this.auditRange(argStart + 1, argEnd);
          if (hasTail) this.auditExpr(children[off + cnt]);
        }
        return;
      }
      if (sp === SP_LAMBDA) {
        if (argLen === 0) return;
        const pID = children[argStart];
        this.bindParamList(pID, 1);
        this.auditRange(argStart + 1, argEnd);
        if (hasTail) this.auditExpr(children[off + cnt]);
        this.bindParamList(pID, -1);
        return;
      }
      if (sp === SP_MV_LET) {
        if (argLen < 2) return;
        const varsID = children[argStart];
        this.auditExpr(children[argStart + 1]);
        this.bindParamList(varsID, 1);
        this.auditRange(argStart + 2, argEnd);
        if (hasTail) this.auditExpr(children[off + cnt]);
        this.bindParamList(varsID, -1);
        return;
      }
      if (sp === SP_CASE) {
        if (argLen === 0) return;
        this.auditExpr(children[argStart]);
        for (let i = argStart + 1; i < argEnd; i++) {
          const clID = children[i];
          const ck = nodeKind[clID];
          if (ck === NODE_LIST || ck === NODE_DOTTED) {
            const cOff = nodeVal[clID];
            const cCnt = nodeCnt[clID];
            if (cCnt > 1) this.auditRange(cOff + 1, cOff + cCnt);
            if (ck === NODE_DOTTED) this.auditExpr(children[cOff + cCnt]);
          }
        }
        return;
      }
      if (sp === SP_COND) {
        for (let i = argStart; i < argEnd; i++) {
          const clID = children[i];
          const ck = nodeKind[clID];
          if (ck === NODE_LIST || ck === NODE_DOTTED) {
            const cOff = nodeVal[clID];
            const cCnt = nodeCnt[clID];
            this.auditRange(cOff, cOff + cCnt);
            if (ck === NODE_DOTTED) this.auditExpr(children[cOff + cCnt]);
          } else {
            this.auditExpr(clID);
          }
        }
        return;
      }
      this.auditRange(argStart, argEnd);
      if (hasTail) this.auditExpr(children[off + cnt]);
      return;
    }

    if (bound[hsid] > 0) this.issues++;
    else if ((flags[hsid] & SYM_FLAG_DEFUN) !== 0) {
      if (argLen !== this.syms.arity[hsid]) this.issues++;
    } else if ((flags[hsid] & SYM_FLAG_BUILTIN) === 0) {
      this.issues++;
    }
    this.auditRange(argStart, argEnd);
    if (hasTail) this.auditExpr(children[off + cnt]);
  }
}

function cmdParseAudit(filePath) {
  const src = fs.readFileSync(filePath);
  const syms = new SymTable(32768);
  registerAuditSymbols(syms);
  const parser = new Parser(syms);
  const nForms = parser.parseAll(src);

  const items = parser.itemStack, nodeKind = parser.nodeKind;
  const nodeCnt = parser.nodeCnt, nodeVal = parser.nodeVal, children = parser.children;
  let defuns = 0;
  let nodes = 0;
  const defunList = [];

  for (let i = 0; i < nForms; i++) {
    const fID = items[i];
    nodes += parser.countNodes(fID);
    const fk = nodeKind[fID];
    if (fk !== NODE_LIST && fk !== NODE_DOTTED) continue;
    const off = nodeVal[fID];
    const cnt = nodeCnt[fID];
    const headID = children[off];
    if (nodeKind[headID] !== NODE_SYM) continue;
    const hSpec = syms.special[nodeVal[headID]];
    if ((hSpec === SP_DEFUN || hSpec === SP_DEFUN_LOCAL) && cnt >= 3) {
      const nameID = children[off + 1];
      if (nodeKind[nameID] === NODE_SYM) {
        defuns++;
        const nsid = nodeVal[nameID];
        const paramsID = children[off + 2];
        const pk = nodeKind[paramsID];
        syms.flags[nsid] |= SYM_FLAG_DEFUN;
        syms.arity[nsid] = (pk === NODE_LIST || pk === NODE_DOTTED) ? nodeCnt[paramsID] : 0;
        defunList.push(paramsID, off + 3, off + cnt, fk === NODE_DOTTED ? children[off + cnt] : -1);
      }
    } else if (hSpec === SP_DEFVAR && cnt >= 2) {
      const nameID = children[off + 1];
      if (nodeKind[nameID] === NODE_SYM) syms.flags[nodeVal[nameID]] |= SYM_FLAG_GLOBAL;
    }
  }

  const aud = new Auditor(parser, syms);
  for (let i = 0; i < defunList.length; i += 4) {
    const pID = defunList[i];
    aud.bindParamList(pID, 1);
    aud.auditRange(defunList[i + 1], defunList[i + 2]);
    if (defunList[i + 3] >= 0) aud.auditExpr(defunList[i + 3]);
    aud.bindParamList(pID, -1);
  }

  process.stdout.write(`AUDIT defuns=${defuns} forms=${nForms} nodes=${nodes} issues=${aud.issues}\n`);
}

// ============================================================================
// 5. Runtime Values & Persistent 32-Way HAMT (Genuinely Immutable Map)
// ============================================================================

class SymVal {
  constructor(id, name, hash) { this.id = id; this.name = name; this.hash = hash; }
}
class Cons {
  constructor(car, cdr) { this.car = car; this.cdr = cdr; }
}
class VecVal {
  constructor(items) { this.items = items; }
}
class EnvFrame {
  constructor(parent, slots) { this.parent = parent; this.slots = slots; }
}
class Closure {
  constructor(arity, body, env) { this.arity = arity; this.body = body; this.env = env; }
}
class UserFn {
  constructor(arity, body) { this.arity = arity; this.body = body; }
}
class BuiltinFn {
  constructor(fn) { this.fn = fn; }
}

function valEqual(a, b) {
  while (true) {
    if (a === b) return true;
    if (a === null || b === null || typeof a !== "object" || typeof b !== "object") return false;
    if (a instanceof Cons) {
      if (!(b instanceof Cons) || !valEqual(a.car, b.car)) return false;
      a = a.cdr;
      b = b.cdr;
      continue;
    }
    if (a instanceof VecVal && b instanceof VecVal) {
      const ia = a.items, ib = b.items;
      if (ia.length !== ib.length) return false;
      for (let i = 0; i < ia.length; i++) if (!valEqual(ia[i], ib[i])) return false;
      return true;
    }
    return false;
  }
}

function valHash(v) {
  if (v === null) return 0x9e3779b9;
  const tv = typeof v;
  if (tv === "string") return fnv1aString(v);
  if (tv === "number") return mix32((v | 0) ^ 0x11111111);
  if (tv === "bigint") return fnv1aString(v.toString());
  if (v instanceof SymVal) return (v.hash ^ 0x22222222) >>> 0;
  if (v instanceof Cons) {
    let h = 0x517cc1b7;
    let cur = v;
    while (cur instanceof Cons) { h = mix32(h ^ valHash(cur.car)); cur = cur.cdr; }
    if (cur !== null) h = mix32(h ^ valHash(cur));
    return h >>> 0;
  }
  if (v instanceof VecVal) {
    let h = 0x6a09e667;
    for (let i = 0; i < v.items.length; i++) h = mix32(h ^ valHash(v.items[i]));
    return h >>> 0;
  }
  return 0x243f6a88;
}

const HAMT_BRANCH = 0, HAMT_LEAF = 1, HAMT_COLLISION = 2;
const HAMT_MISSING = Symbol("missing");

class HamtLeaf {
  constructor(hash, key, val) { this.kind = HAMT_LEAF; this.hash = hash; this.key = key; this.val = val; }
}
class HamtBranch {
  constructor(bitmap, children) { this.kind = HAMT_BRANCH; this.bitmap = bitmap; this.children = children; }
}
class HamtCollision {
  constructor(hash, entries) { this.kind = HAMT_COLLISION; this.hash = hash; this.entries = entries; }
}

let hamtAdded = false;
let hamtRemoved = false;

function hamtMergeTwo(n1, h1, n2, h2, shift) {
  const c1 = (h1 >>> shift) & 31;
  const c2 = (h2 >>> shift) & 31;
  if (c1 === c2) return new HamtBranch(1 << c1, [hamtMergeTwo(n1, h1, n2, h2, shift + 5)]);
  return new HamtBranch((1 << c1) | (1 << c2), c1 < c2 ? [n1, n2] : [n2, n1]);
}

function hamtPut(node, h, key, val, shift) {
  if (node === null) { hamtAdded = true; return new HamtLeaf(h, key, val); }
  const k = node.kind;
  if (k === HAMT_LEAF) {
    if (node.hash === h) {
      if (valEqual(node.key, key)) { hamtAdded = false; return new HamtLeaf(h, key, val); }
      hamtAdded = true;
      return new HamtCollision(h, [[node.key, node.val], [key, val]]);
    }
    hamtAdded = true;
    return hamtMergeTwo(node, node.hash, new HamtLeaf(h, key, val), h, shift);
  }
  if (k === HAMT_COLLISION) {
    if (node.hash === h) {
      const ents = node.entries;
      for (let i = 0; i < ents.length; i++) {
        if (valEqual(ents[i][0], key)) {
          const cp = ents.slice();
          cp[i] = [key, val];
          hamtAdded = false;
          return new HamtCollision(h, cp);
        }
      }
      const cp = ents.slice();
      cp.push([key, val]);
      hamtAdded = true;
      return new HamtCollision(h, cp);
    }
    hamtAdded = true;
    return hamtMergeTwo(node, node.hash, new HamtLeaf(h, key, val), h, shift);
  }
  const bit = 1 << ((h >>> shift) & 31);
  const bm = node.bitmap;
  const idx = popcnt32(bm & (bit - 1));
  const oldKids = node.children;
  if ((bm & bit) !== 0) {
    const updated = hamtPut(oldKids[idx], h, key, val, shift + 5);
    const kids = oldKids.slice();
    kids[idx] = updated;
    return new HamtBranch(bm, kids);
  }
  hamtAdded = true;
  const nkids = oldKids.length;
  const kids = new Array(nkids + 1);
  for (let i = 0; i < idx; i++) kids[i] = oldKids[i];
  kids[idx] = new HamtLeaf(h, key, val);
  for (let i = idx; i < nkids; i++) kids[i + 1] = oldKids[i];
  return new HamtBranch(bm | bit, kids);
}

function hamtDel(node, h, key, shift) {
  if (node === null) { hamtRemoved = false; return null; }
  const k = node.kind;
  if (k === HAMT_LEAF) {
    if (node.hash === h && valEqual(node.key, key)) { hamtRemoved = true; return null; }
    hamtRemoved = false;
    return node;
  }
  if (k === HAMT_COLLISION) {
    if (node.hash !== h) { hamtRemoved = false; return node; }
    const ents = node.entries;
    for (let i = 0; i < ents.length; i++) {
      if (valEqual(ents[i][0], key)) {
        hamtRemoved = true;
        if (ents.length === 2) {
          const other = ents[1 - i];
          return new HamtLeaf(h, other[0], other[1]);
        }
        const cp = ents.slice();
        cp.splice(i, 1);
        return new HamtCollision(h, cp);
      }
    }
    hamtRemoved = false;
    return node;
  }
  const bit = 1 << ((h >>> shift) & 31);
  const bm = node.bitmap;
  if ((bm & bit) === 0) { hamtRemoved = false; return node; }
  const idx = popcnt32(bm & (bit - 1));
  const oldKids = node.children;
  const sub = hamtDel(oldKids[idx], h, key, shift + 5);
  if (!hamtRemoved) return node;
  if (sub === null) {
    if (oldKids.length === 1) return null;
    const kids = new Array(oldKids.length - 1);
    for (let i = 0; i < idx; i++) kids[i] = oldKids[i];
    for (let i = idx + 1; i < oldKids.length; i++) kids[i - 1] = oldKids[i];
    return new HamtBranch(bm & ~bit, kids);
  }
  const kids = oldKids.slice();
  kids[idx] = sub;
  return new HamtBranch(bm, kids);
}

function hamtLookup(node, h, key) {
  let shift = 0;
  while (node !== null) {
    const k = node.kind;
    if (k === HAMT_BRANCH) {
      const bit = 1 << ((h >>> shift) & 31);
      const bm = node.bitmap;
      if ((bm & bit) === 0) return HAMT_MISSING;
      node = node.children[popcnt32(bm & (bit - 1))];
      shift += 5;
    } else if (k === HAMT_LEAF) {
      return (node.hash === h && valEqual(node.key, key)) ? node.val : HAMT_MISSING;
    } else {
      if (node.hash !== h) return HAMT_MISSING;
      const ents = node.entries;
      for (let i = 0; i < ents.length; i++) if (valEqual(ents[i][0], key)) return ents[i][1];
      return HAMT_MISSING;
    }
  }
  return HAMT_MISSING;
}

function hamtCollectKeys(node, acc) {
  if (node === null) return acc;
  if (node.kind === HAMT_LEAF) return new Cons(node.key, acc);
  if (node.kind === HAMT_COLLISION) {
    for (let i = 0; i < node.entries.length; i++) acc = new Cons(node.entries[i][0], acc);
    return acc;
  }
  for (let i = 0; i < node.children.length; i++) acc = hamtCollectKeys(node.children[i], acc);
  return acc;
}

class PersistentMap {
  constructor(root, size) { this.root = root; this.size = size; }
  get(key) {
    if (this.root === null) return null;
    const v = hamtLookup(this.root, valHash(key), key);
    return v === HAMT_MISSING ? null : v;
  }
  has(key) { return this.root !== null && hamtLookup(this.root, valHash(key), key) !== HAMT_MISSING; }
  put(key, val) {
    hamtAdded = false;
    const nroot = hamtPut(this.root, valHash(key), key, val, 0);
    return new PersistentMap(nroot, this.size + (hamtAdded ? 1 : 0));
  }
  del(key) {
    hamtRemoved = false;
    const nroot = hamtDel(this.root, valHash(key), key, 0);
    return hamtRemoved ? new PersistentMap(nroot, this.size - 1) : this;
  }
  keysCons() { return hamtCollectKeys(this.root, null); }
}

const EMPTY_PMAP = new PersistentMap(null, 0);

// ============================================================================
// 6. Workload 2: Monomorphic Compiled-IR TCO Symbolic Evaluator (eval-symbolic)
// ============================================================================

function formatSexp(v) {
  if (v === null) return "nil";
  const tv = typeof v;
  if (tv === "number") return String(v);
  if (tv === "bigint") return v.toString();
  if (tv === "string") {
    let out = '"';
    for (let i = 0; i < v.length; i++) {
      const ch = v[i];
      out += ch === "\\" ? "\\\\" : ch === '"' ? '\\"' : ch === "\n" ? "\\n" : ch === "\t" ? "\\t" : ch === "\r" ? "\\r" : ch;
    }
    return out + '"';
  }
  if (v instanceof SymVal) return v.name;
  if (v instanceof Cons) {
    const parts = [];
    let cur = v;
    while (cur instanceof Cons) { parts.push(formatSexp(cur.car)); cur = cur.cdr; }
    return cur === null ? `(${parts.join(" ")})` : `(${parts.join(" ")} . ${formatSexp(cur)})`;
  }
  if (v instanceof VecVal) return `#(${v.items.map(formatSexp).join(" ")})`;
  return v instanceof PersistentMap ? "#<map>" : "#<closure>";
}

const IR_LIT = 0, IR_LOCAL0 = 1, IR_LOCAL = 2, IR_GLOBAL = 3, IR_IF = 4;
const IR_LET = 5, IR_LETSTAR = 6, IR_AND = 7, IR_OR = 8, IR_COND = 9;
const IR_PROGN = 10, IR_LAMBDA = 11, IR_USERCALL = 12, IR_FUNCALL = 13;
const IR_APPLY = 14, IR_BUILTIN = 15, IR_DYNCALL = 16;
const IR_ADD2 = 17, IR_ADD3 = 18, IR_SUB2 = 19, IR_MUL2 = 20, IR_MOD2 = 21;
const IR_GE2 = 22, IR_LE2 = 23, IR_LT2 = 24, IR_GT2 = 25, IR_NUMEQ2 = 26;
const IR_CONS = 27, IR_CAR = 28, IR_CDR = 29, IR_CADR = 30, IR_NULL = 31;
const IR_NUMP = 32, IR_SYMP = 33, IR_EQ = 34, IR_EQUAL = 35, IR_NTH = 36;
const IR_MAP_GET = 37, IR_MAP_PUT = 38, IR_MAP_LEN = 39;

// Single monomorphic IR node class for fast V8 hidden-class inline caching.
class IRNode {
  constructor(kind, val = null, a = null, b = null, c = null, args = null, slot = 0, depth = 0) {
    this.kind = kind;
    this.val = val;
    this.a = a;
    this.b = b;
    this.c = c;
    this.args = args;
    this.slot = slot;
    this.depth = depth;
  }
}

class CondClause {
  constructor(test, body) { this.test = test; this.body = body; }
}

class Evaluator {
  constructor(parser, syms) {
    this.p = parser;
    this.syms = syms;
    this.symVals = [];
    this.symTVal = this.getSymVal(SYM_T);
    this.fns = new Map();
    this.globals = new Map();
    this.builtins = this.makeBuiltins();

    const I = (s) => syms.internString(s);
    this.sIf = I("if"); this.sLet = I("let"); this.sLetStar = I("let*");
    this.sAnd = I("and"); this.sOr = I("or"); this.sCond = I("cond");
    this.sLambda = I("lambda"); this.sProgn = I("progn");
    this.sFuncall = I("funcall"); this.sApply = I("apply");
    this.sAdd = I("+"); this.sSub = I("-"); this.sMul = I("*"); this.sMod = I("mod");
    this.sGe = I(">="); this.sLe = I("<="); this.sLt = I("<"); this.sGt = I(">");
    this.sNumEq = I("="); this.sCons = I("cons"); this.sCar = I("car");
    this.sCdr = I("cdr"); this.sCadr = I("cadr"); this.sNull = I("null");
    this.sNot = I("not"); this.sNump = I("numberp"); this.sSymp = I("symbolp");
    this.sEq = I("eq"); this.sEqual = I("equal"); this.sNth = I("nth");
    this.sMapGet = I("map-get"); this.sMapPut = I("map-put"); this.sMapLen = I("map-len");
  }

  getSymVal(id) {
    let sv = this.symVals[id];
    if (sv === undefined) {
      sv = new SymVal(id, this.syms.name(id), this.syms.hash[id]);
      this.symVals[id] = sv;
    }
    return sv;
  }

  astToVal(id) {
    const p = this.p;
    const k = p.nodeKind[id];
    if (k === NODE_NIL) return null;
    if (k === NODE_INT) return p.nodeVal[id];
    if (k === NODE_NUM) return p.nums[p.nodeVal[id]];
    if (k === NODE_BIGINT) return BigInt(p.strs[p.nodeCnt[id]]);
    if (k === NODE_STR) return p.strs[p.nodeCnt[id]];
    if (k === NODE_SYM) return this.getSymVal(p.nodeVal[id]);
    if (k === NODE_LIST || k === NODE_DOTTED) {
      const off = p.nodeVal[id], cnt = p.nodeCnt[id];
      let acc = k === NODE_DOTTED ? this.astToVal(p.children[off + cnt]) : null;
      for (let i = off + cnt - 1; i >= off; i--) acc = new Cons(this.astToVal(p.children[i]), acc);
      return acc;
    }
    if (k === NODE_VEC) {
      const off = p.nodeVal[id], cnt = p.nodeCnt[id];
      const items = new Array(cnt);
      for (let i = 0; i < cnt; i++) items[i] = this.astToVal(p.children[off + i]);
      return new VecVal(items);
    }
    return null;
  }

  makeBuiltins() {
    const T = this.symTVal, syms = this.syms, self = this;
    const bAdd = (a) => { let s = 0; for (let i = 0; i < a.length; i++) s += a[i]; return s; };
    const bSub = (a) => {
      if (a.length === 1) return -a[0];
      let r = a[0];
      for (let i = 1; i < a.length; i++) r -= a[i];
      return r;
    };
    const bMul = (a) => { let p = 1; for (let i = 0; i < a.length; i++) p *= a[i]; return p; };
    const bDiv = (a) => { const q = Math.trunc(a[0] / a[1]); return q === 0 ? 0 : q; };
    const bMod = (a) => { const r = a[0] % a[1]; return r === 0 ? 0 : r; };
    const bLt = (a) => (a[0] < a[1] ? T : null);
    const bGt = (a) => (a[0] > a[1] ? T : null);
    const bLe = (a) => (a[0] <= a[1] ? T : null);
    const bGe = (a) => (a[0] >= a[1] ? T : null);
    const bNumEq = (a) => (a[0] === a[1] ? T : null);
    const bNull = (a) => (a[0] === null ? T : null);

    const raw = {
      "+": bAdd, "fx+": bAdd, "-": bSub, "fx-": bSub, "*": bMul, "fx*": bMul,
      "/": bDiv, "fx/": bDiv, "mod": bMod, "fxmod": bMod,
      "<": bLt, "fx<": bLt, ">": bGt, "fx>": bGt, "<=": bLe, "fx<=": bLe,
      ">=": bGe, "fx>=": bGe, "=": bNumEq, "fx=": bNumEq,
      "cons": (a) => new Cons(a[0], a[1]),
      "car": (a) => (a[0] === null ? null : a[0].car),
      "cdr": (a) => (a[0] === null ? null : a[0].cdr),
      "cadr": (a) => a[0].cdr.car, "cddr": (a) => a[0].cdr.cdr,
      "caar": (a) => a[0].car.car, "cdar": (a) => a[0].car.cdr,
      "list": (a) => {
        let acc = null;
        for (let i = a.length - 1; i >= 0; i--) acc = new Cons(a[i], acc);
        return acc;
      },
      "null": bNull, "not": bNull,
      "pairp": (a) => (a[0] instanceof Cons ? T : null),
      "symbolp": (a) => (a[0] instanceof SymVal ? T : null),
      "stringp": (a) => (typeof a[0] === "string" ? T : null),
      "numberp": (a) => ((typeof a[0] === "number" || typeof a[0] === "bigint") ? T : null),
      "functionp": (a) => ((a[0] instanceof Closure || a[0] instanceof UserFn || a[0] instanceof BuiltinFn) ? T : null),
      "vecp": (a) => (a[0] instanceof VecVal ? T : null),
      "mapp": (a) => (a[0] instanceof PersistentMap ? T : null),
      "eq": (a) => (a[0] === a[1] ? T : null),
      "equal": (a) => (valEqual(a[0], a[1]) ? T : null),
      "append": (a) => {
        if (a.length === 0) return null;
        let res = a[a.length - 1];
        for (let i = a.length - 2; i >= 0; i--) {
          const items = [];
          let cur = a[i];
          while (cur instanceof Cons) { items.push(cur.car); cur = cur.cdr; }
          for (let j = items.length - 1; j >= 0; j--) res = new Cons(items[j], res);
        }
        return res;
      },
      "reverse": (a) => {
        let acc = null, cur = a[0];
        while (cur instanceof Cons) { acc = new Cons(cur.car, acc); cur = cur.cdr; }
        return acc;
      },
      "length": (a) => {
        let n = 0, cur = a[0];
        while (cur instanceof Cons) { n++; cur = cur.cdr; }
        return n;
      },
      "nth": (a) => {
        let idx = a[0], cur = a[1];
        while (idx > 0 && cur instanceof Cons) { cur = cur.cdr; idx--; }
        return cur instanceof Cons ? cur.car : null;
      },
      "elt": (a) => {
        let cur = a[0], idx = a[1];
        while (idx > 0 && cur instanceof Cons) { cur = cur.cdr; idx--; }
        return cur instanceof Cons ? cur.car : null;
      },
      "assoc": (a) => {
        const key = a[0];
        let cur = a[1];
        while (cur instanceof Cons) {
          const pair = cur.car;
          if (pair instanceof Cons && valEqual(pair.car, key)) return pair;
          cur = cur.cdr;
        }
        return null;
      },
      "member": (a) => {
        const key = a[0];
        let cur = a[1];
        while (cur instanceof Cons) {
          if (valEqual(cur.car, key)) return cur;
          cur = cur.cdr;
        }
        return null;
      },
      "string-length": (a) => a[0].length,
      "string-ref": (a) => a[0][a[1]],
      "substring": (a) => a[0].slice(a[1], a[2]),
      "string-append": (a) => a.join(""),
      "string-downcase": (a) => a[0].toLowerCase(),
      "char-code": (a) => a[0].charCodeAt(0),
      "char-code-at": (a) => a[0].charCodeAt(a[1]),
      "symbol-to-string": (a) => a[0].name,
      "string-to-symbol": (a) => {
        const low = a[0].toLowerCase();
        return low === "nil" ? null : self.getSymVal(syms.internString(low));
      },
      "string-to-number": (a) => Number(a[0]),
      "number-to-string": (a) => String(a[0]),
      "format-sexp": (a) => formatSexp(a[0]),
      "make-map": () => EMPTY_PMAP,
      "map-get": (a) => a[0].get(a[1]),
      "map-put": (a) => a[0].put(a[1], a[2]),
      "map-del": (a) => a[0].del(a[1]),
      "map-has": (a) => (a[0].has(a[1]) ? T : null),
      "map-len": (a) => a[0].size,
      "map-keys": (a) => a[0].keysCons(),
      "vec": (a) => new VecVal(a.slice()),
      "vec-ref": (a) => a[0].items[a[1]],
      "vec-len": (a) => a[0].items.length,
      "print": (a) => { process.stdout.write((typeof a[0] === "string" ? a[0] : formatSexp(a[0])) + "\n"); return null; },
      "error": (a) => die(String(a[0])),
    };

    const m = new Map();
    for (const [k, fn] of Object.entries(raw)) m.set(syms.internString(k), new BuiltinFn(fn));
    return m;
  }

  compileBody(off, end, lex) {
    const cnt = end - off;
    if (cnt <= 0) return new IRNode(IR_LIT, null);
    if (cnt === 1) return this.compileExpr(this.p.children[off], lex);
    const exprs = new Array(cnt);
    for (let i = 0; i < cnt; i++) exprs[i] = this.compileExpr(this.p.children[off + i], lex);
    return new IRNode(IR_PROGN, null, null, null, null, exprs);
  }

  compileExpr(id, lex) {
    const p = this.p;
    const k = p.nodeKind[id];
    if (k === NODE_NIL) return new IRNode(IR_LIT, null);
    if (k === NODE_INT) return new IRNode(IR_LIT, p.nodeVal[id]);
    if (k === NODE_NUM) return new IRNode(IR_LIT, p.nums[p.nodeVal[id]]);
    if (k === NODE_BIGINT) return new IRNode(IR_LIT, BigInt(p.strs[p.nodeCnt[id]]));
    if (k === NODE_STR) return new IRNode(IR_LIT, p.strs[p.nodeCnt[id]]);
    if (k === NODE_VEC || k === NODE_DOTTED) return new IRNode(IR_LIT, this.astToVal(id));
    if (k === NODE_SYM) {
      const sid = p.nodeVal[id];
      if (sid === SYM_T) return new IRNode(IR_LIT, this.symTVal);
      for (let d = 0; d < lex.length; d++) {
        const frame = lex[lex.length - 1 - d];
        for (let slot = 0; slot < frame.length; slot++) {
          if (frame[slot] === sid) {
            return new IRNode(d === 0 ? IR_LOCAL0 : IR_LOCAL, null, null, null, null, null, slot, d);
          }
        }
      }
      const fn = this.fns.get(sid);
      if (fn !== undefined) return new IRNode(IR_LIT, fn);
      const bi = this.builtins.get(sid);
      if (bi !== undefined) return new IRNode(IR_LIT, bi);
      return new IRNode(IR_GLOBAL, null, null, null, null, null, sid, 0);
    }

    const off = p.nodeVal[id], cnt = p.nodeCnt[id];
    if (cnt === 0) return new IRNode(IR_LIT, null);
    const ch = p.children;
    const headID = ch[off];
    if (p.nodeKind[headID] !== NODE_SYM) {
      const args = new Array(cnt - 1);
      for (let i = 1; i < cnt; i++) args[i - 1] = this.compileExpr(ch[off + i], lex);
      return new IRNode(IR_FUNCALL, null, this.compileExpr(headID, lex), null, null, args);
    }

    const h = p.nodeVal[headID];
    if (h === SYM_QUOTE) return new IRNode(IR_LIT, cnt >= 2 ? this.astToVal(ch[off + 1]) : null);
    if (h === this.sIf) {
      const test = this.compileExpr(ch[off + 1], lex);
      const thenBr = this.compileExpr(ch[off + 2], lex);
      const elseBr = cnt >= 4 ? this.compileExpr(ch[off + 3], lex) : new IRNode(IR_LIT, null);
      return new IRNode(IR_IF, null, test, thenBr, elseBr);
    }
    if (h === this.sLet) {
      const bID = ch[off + 1];
      const vars = [], rhss = [];
      if (p.nodeKind[bID] === NODE_LIST) {
        const bOff = p.nodeVal[bID], bEnd = bOff + p.nodeCnt[bID];
        for (let i = bOff; i < bEnd; i++) {
          const pairID = ch[i];
          if (p.nodeKind[pairID] === NODE_LIST && p.nodeCnt[pairID] >= 2) {
            const pOff = p.nodeVal[pairID], vID = ch[pOff];
            if (p.nodeKind[vID] === NODE_SYM) {
              vars.push(p.nodeVal[vID]);
              rhss.push(this.compileExpr(ch[pOff + 1], lex));
            }
          }
        }
      }
      if (vars.length === 0) return this.compileBody(off + 2, off + cnt, lex);
      lex.push(vars);
      const body = this.compileBody(off + 2, off + cnt, lex);
      lex.pop();
      return new IRNode(IR_LET, null, body, null, null, rhss);
    }
    if (h === this.sLetStar) {
      const bID = ch[off + 1];
      const rhss = [];
      let pushed = 0;
      if (p.nodeKind[bID] === NODE_LIST) {
        const bOff = p.nodeVal[bID], bEnd = bOff + p.nodeCnt[bID];
        for (let i = bOff; i < bEnd; i++) {
          const pairID = ch[i];
          if (p.nodeKind[pairID] === NODE_LIST && p.nodeCnt[pairID] >= 2) {
            const pOff = p.nodeVal[pairID], vID = ch[pOff];
            if (p.nodeKind[vID] === NODE_SYM) {
              rhss.push(this.compileExpr(ch[pOff + 1], lex));
              lex.push([p.nodeVal[vID]]);
              pushed++;
            }
          }
        }
      }
      const body = this.compileBody(off + 2, off + cnt, lex);
      while (pushed-- > 0) lex.pop();
      return rhss.length === 0 ? body : new IRNode(IR_LETSTAR, null, body, null, null, rhss);
    }
    if (h === this.sAnd || h === this.sOr) {
      const args = new Array(cnt - 1);
      for (let i = 1; i < cnt; i++) args[i - 1] = this.compileExpr(ch[off + i], lex);
      return new IRNode(h === this.sAnd ? IR_AND : IR_OR, null, null, null, null, args);
    }
    if (h === this.sCond) {
      const clauses = [];
      for (let i = 1; i < cnt; i++) {
        const clID = ch[off + i];
        if (p.nodeKind[clID] === NODE_LIST && p.nodeCnt[clID] > 0) {
          const cOff = p.nodeVal[clID], cCnt = p.nodeCnt[clID];
          const test = this.compileExpr(ch[cOff], lex);
          const body = cCnt > 1 ? this.compileBody(cOff + 1, cOff + cCnt, lex) : null;
          clauses.push(new CondClause(test, body));
        }
      }
      return new IRNode(IR_COND, null, null, null, null, clauses);
    }
    if (h === this.sLambda) {
      const pID = ch[off + 1];
      const params = [];
      if (p.nodeKind[pID] === NODE_LIST) {
        const pOff = p.nodeVal[pID], pEnd = pOff + p.nodeCnt[pID];
        for (let i = pOff; i < pEnd; i++) {
          const elID = ch[i];
          if (p.nodeKind[elID] === NODE_SYM) params.push(p.nodeVal[elID]);
        }
      }
      lex.push(params);
      const body = this.compileBody(off + 2, off + cnt, lex);
      lex.pop();
      return new IRNode(IR_LAMBDA, null, body, null, null, null, params.length, 0);
    }
    if (h === this.sProgn) return this.compileBody(off + 1, off + cnt, lex);
    if (h === this.sFuncall) {
      const args = new Array(cnt - 2);
      for (let i = 2; i < cnt; i++) args[i - 2] = this.compileExpr(ch[off + i], lex);
      return new IRNode(IR_FUNCALL, null, this.compileExpr(ch[off + 1], lex), null, null, args);
    }
    if (h === this.sApply) {
      return new IRNode(IR_APPLY, null, this.compileExpr(ch[off + 1], lex), this.compileExpr(ch[off + 2], lex));
    }

    const args = new Array(cnt - 1);
    for (let i = 1; i < cnt; i++) args[i - 1] = this.compileExpr(ch[off + i], lex);

    const fn = this.fns.get(h);
    if (fn !== undefined) return new IRNode(IR_USERCALL, fn, null, null, null, args);

    const n = args.length;
    if (n === 2) {
      if (h === this.sAdd) return new IRNode(IR_ADD2, null, args[0], args[1]);
      if (h === this.sSub) return new IRNode(IR_SUB2, null, args[0], args[1]);
      if (h === this.sMul) return new IRNode(IR_MUL2, null, args[0], args[1]);
      if (h === this.sMod) return new IRNode(IR_MOD2, null, args[0], args[1]);
      if (h === this.sGe) return new IRNode(IR_GE2, null, args[0], args[1]);
      if (h === this.sLe) return new IRNode(IR_LE2, null, args[0], args[1]);
      if (h === this.sLt) return new IRNode(IR_LT2, null, args[0], args[1]);
      if (h === this.sGt) return new IRNode(IR_GT2, null, args[0], args[1]);
      if (h === this.sNumEq) return new IRNode(IR_NUMEQ2, null, args[0], args[1]);
      if (h === this.sCons) return new IRNode(IR_CONS, null, args[0], args[1]);
      if (h === this.sEq) return new IRNode(IR_EQ, null, args[0], args[1]);
      if (h === this.sEqual) return new IRNode(IR_EQUAL, null, args[0], args[1]);
      if (h === this.sNth) return new IRNode(IR_NTH, null, args[0], args[1]);
      if (h === this.sMapGet) return new IRNode(IR_MAP_GET, null, args[0], args[1]);
    } else if (n === 1) {
      if (h === this.sCar) return new IRNode(IR_CAR, null, args[0]);
      if (h === this.sCdr) return new IRNode(IR_CDR, null, args[0]);
      if (h === this.sCadr) return new IRNode(IR_CADR, null, args[0]);
      if (h === this.sNull || h === this.sNot) return new IRNode(IR_NULL, null, args[0]);
      if (h === this.sNump) return new IRNode(IR_NUMP, null, args[0]);
      if (h === this.sSymp) return new IRNode(IR_SYMP, null, args[0]);
      if (h === this.sMapLen) return new IRNode(IR_MAP_LEN, null, args[0]);
    } else if (n === 3) {
      if (h === this.sAdd) return new IRNode(IR_ADD3, null, args[0], args[1], args[2]);
      if (h === this.sMapPut) return new IRNode(IR_MAP_PUT, null, args[0], args[1], args[2]);
    }

    const bi = this.builtins.get(h);
    if (bi !== undefined) return new IRNode(IR_BUILTIN, bi.fn, null, null, null, args);
    return new IRNode(IR_DYNCALL, null, null, null, null, args, h, 0);
  }

  evalExpr(node, frame, parent) {
    const T = this.symTVal;
    while (true) {
      switch (node.kind) {
        case IR_LIT: return node.val;
        case IR_LOCAL0: return frame[node.slot];
        case IR_LOCAL: {
          let d = node.depth, cur = parent;
          while (d > 1) { cur = cur.parent; d--; }
          return cur.slots[node.slot];
        }
        case IR_USERCALL: {
          const ae = node.args, n = ae.length;
          let nf;
          if (n === 0) nf = null;
          else if (n === 1) nf = [this.evalExpr(ae[0], frame, parent)];
          else if (n === 2) nf = [this.evalExpr(ae[0], frame, parent), this.evalExpr(ae[1], frame, parent)];
          else if (n === 3) nf = [this.evalExpr(ae[0], frame, parent), this.evalExpr(ae[1], frame, parent), this.evalExpr(ae[2], frame, parent)];
          else { nf = new Array(n); for (let i = 0; i < n; i++) nf[i] = this.evalExpr(ae[i], frame, parent); }
          frame = nf; parent = null; node = node.val.body;
          continue;
        }
        case IR_IF:
          node = this.evalExpr(node.a, frame, parent) !== null ? node.b : node.c;
          continue;
        case IR_ADD2: return this.evalExpr(node.a, frame, parent) + this.evalExpr(node.b, frame, parent);
        case IR_ADD3: return this.evalExpr(node.a, frame, parent) + this.evalExpr(node.b, frame, parent) + this.evalExpr(node.c, frame, parent);
        case IR_SUB2: return this.evalExpr(node.a, frame, parent) - this.evalExpr(node.b, frame, parent);
        case IR_MUL2: return this.evalExpr(node.a, frame, parent) * this.evalExpr(node.b, frame, parent);
        case IR_MOD2: { const r = this.evalExpr(node.a, frame, parent) % this.evalExpr(node.b, frame, parent); return r === 0 ? 0 : r; }
        case IR_GE2: return this.evalExpr(node.a, frame, parent) >= this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_LE2: return this.evalExpr(node.a, frame, parent) <= this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_LT2: return this.evalExpr(node.a, frame, parent) < this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_GT2: return this.evalExpr(node.a, frame, parent) > this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_NUMEQ2: return this.evalExpr(node.a, frame, parent) === this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_CONS: return new Cons(this.evalExpr(node.a, frame, parent), this.evalExpr(node.b, frame, parent));
        case IR_CAR: { const x = this.evalExpr(node.a, frame, parent); return x === null ? null : x.car; }
        case IR_CDR: { const x = this.evalExpr(node.a, frame, parent); return x === null ? null : x.cdr; }
        case IR_CADR: return this.evalExpr(node.a, frame, parent).cdr.car;
        case IR_NULL: return this.evalExpr(node.a, frame, parent) === null ? T : null;
        case IR_NUMP: { const x = this.evalExpr(node.a, frame, parent); return (typeof x === "number" || typeof x === "bigint") ? T : null; }
        case IR_SYMP: return this.evalExpr(node.a, frame, parent) instanceof SymVal ? T : null;
        case IR_EQ: return this.evalExpr(node.a, frame, parent) === this.evalExpr(node.b, frame, parent) ? T : null;
        case IR_EQUAL: return valEqual(this.evalExpr(node.a, frame, parent), this.evalExpr(node.b, frame, parent)) ? T : null;
        case IR_NTH: {
          let idx = this.evalExpr(node.a, frame, parent), cur = this.evalExpr(node.b, frame, parent);
          while (idx > 0 && cur instanceof Cons) { cur = cur.cdr; idx--; }
          return cur instanceof Cons ? cur.car : null;
        }
        case IR_MAP_GET: return this.evalExpr(node.a, frame, parent).get(this.evalExpr(node.b, frame, parent));
        case IR_MAP_PUT: return this.evalExpr(node.a, frame, parent).put(this.evalExpr(node.b, frame, parent), this.evalExpr(node.c, frame, parent));
        case IR_MAP_LEN: return this.evalExpr(node.a, frame, parent).size;
        case IR_COND: {
          const cls = node.args;
          let matched = false;
          for (let i = 0; i < cls.length; i++) {
            const cl = cls[i];
            const v = this.evalExpr(cl.test, frame, parent);
            if (v !== null) {
              if (cl.body !== null) { node = cl.body; matched = true; break; }
              return v;
            }
          }
          if (matched) continue;
          return null;
        }
        case IR_FUNCALL: {
          const callee = this.evalExpr(node.a, frame, parent);
          const ae = node.args, n = ae.length;
          const vals = new Array(n);
          for (let i = 0; i < n; i++) vals[i] = this.evalExpr(ae[i], frame, parent);
          if (callee instanceof Closure) { frame = vals; parent = callee.env; node = callee.body; continue; }
          if (callee instanceof UserFn) { frame = vals; parent = null; node = callee.body; continue; }
          if (callee instanceof BuiltinFn) return callee.fn(vals);
          die("funcall: target is not callable");
        }
        case IR_APPLY: {
          const callee = this.evalExpr(node.a, frame, parent);
          let cur = this.evalExpr(node.b, frame, parent);
          const vals = [];
          while (cur instanceof Cons) { vals.push(cur.car); cur = cur.cdr; }
          if (callee instanceof Closure) { frame = vals; parent = callee.env; node = callee.body; continue; }
          if (callee instanceof UserFn) { frame = vals; parent = null; node = callee.body; continue; }
          if (callee instanceof BuiltinFn) return callee.fn(vals);
          die("apply: target is not callable");
        }
        case IR_BUILTIN: {
          const ae = node.args, n = ae.length;
          const vals = new Array(n);
          for (let i = 0; i < n; i++) vals[i] = this.evalExpr(ae[i], frame, parent);
          return node.val(vals);
        }
        case IR_LET: {
          const rhss = node.args, n = rhss.length;
          const nf = new Array(n);
          for (let i = 0; i < n; i++) nf[i] = this.evalExpr(rhss[i], frame, parent);
          parent = new EnvFrame(parent, frame); frame = nf; node = node.a;
          continue;
        }
        case IR_LETSTAR: {
          const rhss = node.args;
          for (let i = 0; i < rhss.length; i++) {
            const v = this.evalExpr(rhss[i], frame, parent);
            parent = new EnvFrame(parent, frame); frame = [v];
          }
          node = node.a;
          continue;
        }
        case IR_AND: {
          const sub = node.args;
          if (sub.length === 0) return T;
          for (let i = 0; i < sub.length - 1; i++) if (this.evalExpr(sub[i], frame, parent) === null) return null;
          node = sub[sub.length - 1];
          continue;
        }
        case IR_OR: {
          const sub = node.args;
          if (sub.length === 0) return null;
          for (let i = 0; i < sub.length - 1; i++) {
            const v = this.evalExpr(sub[i], frame, parent);
            if (v !== null) return v;
          }
          node = sub[sub.length - 1];
          continue;
        }
        case IR_LAMBDA:
          return new Closure(node.slot, node.a, new EnvFrame(parent, frame));
        case IR_PROGN: {
          const sub = node.args;
          for (let i = 0; i < sub.length - 1; i++) this.evalExpr(sub[i], frame, parent);
          node = sub[sub.length - 1];
          continue;
        }
        case IR_GLOBAL: {
          const sid = node.slot;
          if (this.globals.has(sid)) return this.globals.get(sid);
          const fn = this.fns.get(sid);
          if (fn !== undefined) return fn;
          const bi = this.builtins.get(sid);
          if (bi !== undefined) return bi;
          die(`unbound symbol: ${this.syms.name(sid)}`);
        }
        case IR_DYNCALL: {
          const ae = node.args;
          const vals = new Array(ae.length);
          for (let i = 0; i < ae.length; i++) vals[i] = this.evalExpr(ae[i], frame, parent);
          const fn = this.fns.get(node.slot);
          if (fn !== undefined) { frame = vals; parent = null; node = fn.body; continue; }
          const bi = this.builtins.get(node.slot);
          if (bi !== undefined) return bi.fn(vals);
          die(`unknown function: ${this.syms.name(node.slot)}`);
        }
        default:
          die(`unsupported IR kind: ${node.kind}`);
      }
    }
  }

  loadForms(nForms) {
    const p = this.p, items = p.itemStack, ch = p.children;
    const rawDefuns = [], otherForms = [];
    for (let i = 0; i < nForms; i++) {
      const fID = items[i];
      if (p.nodeKind[fID] === NODE_LIST && p.nodeCnt[fID] >= 3) {
        const off = p.nodeVal[fID], cnt = p.nodeCnt[fID];
        const headID = ch[off], nameID = ch[off + 1];
        if (p.nodeKind[headID] === NODE_SYM && p.nodeKind[nameID] === NODE_SYM) {
          const h = p.nodeVal[headID];
          if (h === SYM_DEFUN || h === SYM_DEFUN_LOCAL || h === SYM_DEF || h === SYM_DEF_LOCAL) {
            const nm = p.nodeVal[nameID], pID = ch[off + 2];
            const params = [];
            if (p.nodeKind[pID] === NODE_LIST) {
              const pOff = p.nodeVal[pID], pEnd = pOff + p.nodeCnt[pID];
              for (let j = pOff; j < pEnd; j++) {
                if (p.nodeKind[ch[j]] === NODE_SYM) params.push(p.nodeVal[ch[j]]);
              }
            }
            const ufn = new UserFn(params.length, null);
            this.fns.set(nm, ufn);
            rawDefuns.push({ ufn, params, bodyOff: off + 3, bodyEnd: off + cnt });
            continue;
          }
        }
      }
      otherForms.push(fID);
    }
    for (let i = 0; i < rawDefuns.length; i++) {
      const d = rawDefuns[i];
      d.ufn.body = this.compileBody(d.bodyOff, d.bodyEnd, [d.params]);
    }
    for (let i = 0; i < otherForms.length; i++) {
      const fID = otherForms[i];
      if (p.nodeKind[fID] === NODE_LIST && p.nodeCnt[fID] >= 2) {
        const off = p.nodeVal[fID], headID = ch[off];
        if (p.nodeKind[headID] === NODE_SYM && p.nodeVal[headID] === SYM_DEFVAR) {
          const nm = p.nodeVal[ch[off + 1]];
          const val = p.nodeCnt[fID] >= 3 ? this.evalExpr(this.compileExpr(ch[off + 2], []), null, null) : null;
          this.globals.set(nm, val);
          continue;
        }
      }
      this.evalExpr(this.compileExpr(fID, []), null, null);
    }
  }
}

function cmdEvalSymbolic(filePath) {
  const src = fs.readFileSync(filePath);
  const syms = new SymTable(1024);
  const parser = new Parser(syms);
  const nForms = parser.parseAll(src);
  const ev = new Evaluator(parser, syms);
  ev.loadForms(nForms);
  const mainFn = ev.fns.get(syms.internString("bench-main"));
  if (mainFn === undefined) die(`bench-main not defined in '${filePath}'`);
  process.stdout.write(`EVAL ${formatSexp(ev.evalExpr(mainFn.body, null, null))}\n`);
}

// ============================================================================
// 7. Workload 3: Parallel Multi-File Batch (parallel-batch <repo-root> <workers>)
// ============================================================================

const BATCH_FILES = [
  "src/xa_comp_mac.aln", "src/xa_comp_types.aln", "src/xa_comp_o2.aln",
  "src/xa_comp_traits.aln", "src/xa_comp_caps.aln",
  "tools/xa_self_test.aln", "src/xa_be_a64.aln",
  "src/xa_be_x64.aln", "src/xa_air_lower.aln", "tools/xa_eval_ext.aln",
  "tools/xa_xao_linker.aln", "src/xa_comp_mod.aln", "src/xa_air_rt_w1_data.aln",
  "src/xa_air.aln", "tools/xa_cli.aln", "src/xa_ir_asm.aln",
  "src/xa_stdlib_embed.aln", "src/xa_stdlib.aln",
];

function runParWorkerLoop(paths, totalJobs, counter) {
  const syms = new SymTable(8192);
  const parser = new Parser(syms);
  let defuns = 0, forms = 0, nodes = 0;
  while (true) {
    const job = Atomics.add(counter, 0, 1);
    if (job >= totalJobs) break;
    syms.reset();
    const nForms = parser.parseAll(fs.readFileSync(paths[(job / 4) | 0]));
    forms += nForms;
    const items = parser.itemStack, nodeKind = parser.nodeKind;
    const nodeCnt = parser.nodeCnt, nodeVal = parser.nodeVal, children = parser.children;
    for (let i = 0; i < nForms; i++) {
      const fID = items[i];
      nodes += parser.countNodes(fID);
      const fk = nodeKind[fID];
      if ((fk === NODE_LIST || fk === NODE_DOTTED) && nodeCnt[fID] >= 3) {
        const hID = children[nodeVal[fID]];
        if (nodeKind[hID] === NODE_SYM) {
          const h = nodeVal[hID];
          if (h === SYM_DEFUN || h === SYM_DEFUN_LOCAL || h === SYM_DEF || h === SYM_DEF_LOCAL) defuns++;
        }
      }
    }
  }
  return [defuns, forms, nodes];
}

async function cmdParallelBatch(repoRoot, workers) {
  const totalJobs = 72;
  const wCount = Math.max(1, Math.min(workers, totalJobs));
  const paths = BATCH_FILES.map((rel) => path.join(repoRoot, rel));
  const sab = new SharedArrayBuffer(4);
  const counter = new Int32Array(sab);

  if (wCount === 1) {
    const [d, f, n] = runParWorkerLoop(paths, totalJobs, counter);
    process.stdout.write(`PAR files=${totalJobs} defuns=${d} forms=${f} nodes=${n}\n`);
    return;
  }

  const spawnCount = wCount - 1;
  const workerPromises = new Array(spawnCount);
  for (let w = 0; w < spawnCount; w++) {
    workerPromises[w] = new Promise((resolve, reject) => {
      const worker = new Worker(__filename, { workerData: { paths, totalJobs, sab } });
      worker.on("message", resolve);
      worker.on("error", reject);
      worker.on("exit", (code) => { if (code !== 0) reject(new Error(`worker exited with code ${code}`)); });
    });
  }

  const mainRes = runParWorkerLoop(paths, totalJobs, counter);
  const workerResults = await Promise.all(workerPromises);
  let totalDefuns = mainRes[0], totalForms = mainRes[1], totalNodes = mainRes[2];
  for (let i = 0; i < workerResults.length; i++) {
    totalDefuns += workerResults[i][0];
    totalForms += workerResults[i][1];
    totalNodes += workerResults[i][2];
  }
  process.stdout.write(`PAR files=${totalJobs} defuns=${totalDefuns} forms=${totalForms} nodes=${totalNodes}\n`);
}

// ============================================================================
// 8. Workload 4: Runtime Live Codegen (live-codegen <n-funcs> <iters-per-func>)
// ============================================================================

function cmdLiveCodegen(nFuncs, itersPerFunc) {
  let checksum = 0;
  for (let k = 0; k < nFuncs; k++) {
    const initAcc = k + 7, m = k * 7 + 13, m2 = m + 2, c = k * 11 + 31, d = k + 3;
    const src =
      `let acc = ${initAcc};\n` +
      `for (let i = 0; i < n; i++) {\n` +
      `  if (acc % ${d} === 0) acc = (acc * ${m} + ${c} + i * 3) % 1048576;\n` +
      `  else acc = (acc * ${m2} + ${c} + i) % 1048576;\n` +
      `}\nreturn acc;\n`;
    const fn = new Function("n", src);
    checksum += fn(itersPerFunc);
  }
  process.stdout.write(`CODEGEN n=${nFuncs} checksum=${checksum}\n`);
}

// ============================================================================
// 9. CLI & Worker Entrypoint
// ============================================================================

function parseCliInt(s, label) {
  if (!/^-?[0-9]+$/.test(s)) die(`invalid integer for ${label}: '${s}'`);
  const v = Number(s);
  if (!Number.isSafeInteger(v)) die(`out-of-range integer for ${label}: '${s}'`);
  return v;
}

function usage() {
  process.stderr.write(
    "Usage:\n" +
      "  mini_alien.js parse-audit <aln-file>\n" +
      "  mini_alien.js eval-symbolic <bench/workload_eval.aln>\n" +
      "  mini_alien.js parallel-batch <repo-root> <workers>\n" +
      "  mini_alien.js live-codegen <n-funcs> <iters-per-func>\n"
  );
  process.exit(2);
}

if (!isMainThread) {
  const { paths, totalJobs, sab } = workerData;
  parentPort.postMessage(runParWorkerLoop(paths, totalJobs, new Int32Array(sab)));
} else {
  const argv = process.argv.slice(2);
  if (argv.length < 1) usage();
  const cmd = argv[0];
  if (cmd === "parse-audit" && argv.length === 2) {
    cmdParseAudit(argv[1]);
  } else if (cmd === "eval-symbolic" && argv.length === 2) {
    cmdEvalSymbolic(argv[1]);
  } else if (cmd === "parallel-batch" && argv.length === 3) {
    cmdParallelBatch(argv[1], parseCliInt(argv[2], "workers")).catch((err) => die(String(err)));
  } else if (cmd === "live-codegen" && argv.length === 3) {
    const nFuncs = parseCliInt(argv[1], "n-funcs");
    const iters = parseCliInt(argv[2], "iters-per-func");
    if (nFuncs < 0 || iters < 0) die("n-funcs and iters-per-func must be non-negative");
    cmdLiveCodegen(nFuncs, iters);
  } else {
    usage();
  }
}
