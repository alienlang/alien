#!/usr/bin/env node
// Cross-target Wasm32 + x86-64 + AArch64 + alien-eval parity and trap diagnostic runner
// for Native Unboxed 64-Bit Wrapping Arithmetic (u64 ALU).
//
// Usage: node bench/u64/wasm32_parity.mjs
// Exit code: 0 on full parity + native i64.rotl check + strict-unpriv IR verify + all 7 traps; 1 otherwise.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync, spawnSync } from 'node:child_process';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..');
const ALIEN = path.join(ROOT, 'build/alien');
const EVAL = path.join(ROOT, 'build/alien-eval');
const IRV = path.join(ROOT, 'build/alien-ir-verify');
const CORPUS = path.join(ROOT, 'bench/u64/u64_wasm_values.aln');

function fail(msg) {
  console.error(`[FAIL] ${msg}`);
  process.exit(1);
}

function runCmd(cmd, args, opts = {}) {
  return spawnSync(cmd, args, { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024, ...opts });
}

function runWasi(wasmPath, argv = ['prog', '--call', 'main']) {
  const bytes = fs.readFileSync(wasmPath);
  const mod = new WebAssembly.Module(bytes);
  let instance;
  const outChunks = [];
  const errChunks = [];
  const argBufs = argv.map((s) => Buffer.from(s + '\0', 'utf8'));
  const argBufLen = argBufs.reduce((a, b) => a + b.length, 0);
  const view = () => new Uint8Array(instance.exports.memory.buffer);
  const dv = () => new DataView(instance.exports.memory.buffer);
  const wasi = {
    fd_write(fd, iov, n, nw) {
      let total = 0;
      for (let i = 0; i < n; i++, iov += 8) {
        const ptr = dv().getUint32(iov, true);
        const len = dv().getUint32(iov + 4, true);
        const slice = Buffer.from(view().subarray(ptr, ptr + len));
        if (fd === 2) errChunks.push(slice);
        else outChunks.push(slice);
        total += len;
      }
      dv().setUint32(nw, total, true);
      return 0;
    },
    fd_read(_fd, _iov, _n, nr) {
      dv().setUint32(nr, 0, true);
      return 0;
    },
    clock_time_get(_id, _prec, out) {
      dv().setBigUint64(out, 1700000000000000000n, true);
      return 0;
    },
    proc_exit(code) {
      throw Object.assign(new Error('proc_exit'), { wasiCode: code });
    },
    args_sizes_get(argc, argvBuf) {
      dv().setUint32(argc, argBufs.length, true);
      dv().setUint32(argvBuf, argBufLen, true);
      return 0;
    },
    args_get(argvPtr, argvBufPtr) {
      let off = argvBufPtr;
      for (let i = 0; i < argBufs.length; i++) {
        dv().setUint32(argvPtr + i * 4, off, true);
        view().set(argBufs[i], off);
        off += argBufs[i].length;
      }
      return 0;
    },
    environ_sizes_get(c, s) {
      dv().setUint32(c, 0, true);
      dv().setUint32(s, 0, true);
      return 0;
    },
    environ_get() { return 0; },
  };
  instance = new WebAssembly.Instance(mod, { wasi_snapshot_preview1: wasi });
  let status = 0;
  try {
    instance.exports._start();
  } catch (err) {
    if (err && err.wasiCode !== undefined) status = err.wasiCode;
    else {
      status = 1;
      errChunks.push(Buffer.from(String(err) + '\n'));
    }
  }
  return {
    status,
    stdout: Buffer.concat(outChunks).toString('utf8'),
    stderr: Buffer.concat(errChunks).toString('utf8'),
    bytes,
  };
}

function compile(src, out, extraArgs) {
  const outFlag = extraArgs.includes('wasm32-wasi') ? '--out-obj' : '--bin';
  const res = runCmd(ALIEN, ['--file', src, outFlag, out, ...extraArgs]);
  if (res.status !== 0) {
    fail(`compile ${src} (${extraArgs.join(' ')}) failed:\n${res.stdout}\n${res.stderr}`);
  }
}

function countPattern(buf, pat) {
  let n = 0;
  for (let i = 0; i <= buf.length - pat.length; i++) {
    let ok = true;
    for (let j = 0; j < pat.length; j++) {
      if (buf[i + j] !== pat[j]) { ok = false; break; }
    }
    if (ok) n++;
  }
  return n;
}

function hasCmd(name) {
  return runCmd('/bin/sh', ['-c', `command -v "${name}" >/dev/null 2>&1`]).status === 0;
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'u64-wasm-parity-'));
try {
  // 1. Value corpus parity across x86-64 (-O1/-O2), AArch64 (-O2), alien-eval, and Wasm32 (-O1/-O2)
  const x64O1 = path.join(tmp, 'val_x64_o1');
  const x64O2 = path.join(tmp, 'val_x64_o2');
  const wasmSrc = path.join(tmp, 'val_wasm_entry.aln');
  const wasmO1 = path.join(tmp, 'val_o1.wasm');
  const wasmO2 = path.join(tmp, 'val_o2.wasm');

  fs.writeFileSync(
    wasmSrc,
    fs.readFileSync(CORPUS, 'utf8') + '\n(def xa-cli-main () !io (print (main)) 0)\n'
  );

  compile(CORPUS, x64O1, ['-O1']);
  compile(CORPUS, x64O2, ['-O2']);
  compile(wasmSrc, wasmO1, ['-O1', '--target', 'wasm32-wasi']);
  compile(wasmSrc, wasmO2, ['-O2', '--target', 'wasm32-wasi']);

  const rX64O1 = runCmd(x64O1, ['--call', 'main']);
  const rX64O2 = runCmd(x64O2, ['--call', 'main']);
  const rEval = runCmd(EVAL, ['--eval-file', CORPUS, '--call', 'main']);
  const rWasmO1 = runWasi(wasmO1);
  const rWasmO2 = runWasi(wasmO2);

  for (const [label, r] of [
    ['x86-64 -O1', rX64O1],
    ['x86-64 -O2', rX64O2],
    ['alien-eval', rEval],
    ['wasm32 -O1', rWasmO1],
    ['wasm32 -O2', rWasmO2],
  ]) {
    if (r.status !== 0) fail(`${label} exited ${r.status}: ${r.stderr}`);
  }

  const refOut = rX64O2.stdout.trim();
  for (const [label, r] of [
    ['x86-64 -O1', rX64O1],
    ['alien-eval', rEval],
    ['wasm32 -O1', rWasmO1],
    ['wasm32 -O2', rWasmO2],
  ]) {
    if (r.stdout.trim() !== refOut) {
      fail(`${label} output mismatch:\n  got:  ${r.stdout.trim()}\n  want: ${refOut}`);
    }
  }

  let a64Status = 'skipped (no qemu-aarch64)';
  if (hasCmd('qemu-aarch64')) {
    const a64O2 = path.join(tmp, 'val_a64_o2');
    compile(CORPUS, a64O2, ['-O2', '--target', 'aarch64-linux']);
    const rA64 = runCmd('qemu-aarch64', [a64O2, '--call', 'main']);
    if (rA64.status !== 0) fail(`aarch64 -O2 exited ${rA64.status}: ${rA64.stderr}`);
    if (rA64.stdout.trim() !== refOut) fail(`aarch64 -O2 output mismatch`);
    a64Status = 'PASS';
  }

  // 2. Native Wasm32 i64.const 31; i64.rotl (0x42 0x1f 0x89) emission check
  const rotlSites = countPattern(rWasmO2.bytes, [0x42, 0x1f, 0x89]);
  if (rotlSites < 1) {
    fail(`expected native i64.rotl (0x42 0x1f 0x89) in wasm32 -O2 binary, found ${rotlSites}`);
  }

  // 3. Standalone --strict-unpriv IR verification on pure Wasm-safe corpus (x86-64 & AArch64)
  for (const [label, args] of [
    ['ir-verify x86-64 --strict-unpriv', ['--strict-unpriv', '--file', CORPUS]],
    ['ir-verify aarch64 --strict-unpriv', ['--strict-unpriv', '--target', 'aarch64-linux', '--file', CORPUS]],
  ]) {
    const rv = runCmd(IRV, args);
    if (rv.status !== 0) fail(`${label} failed:\n${rv.stdout}\n${rv.stderr}`);
  }

  // 4. Seven exported trap fixtures: normalized diagnostic parity across x86-64 -O2, alien-eval, and Wasm32 (-O1/-O2)
  const traps = [
    {
      name: 'b2f_u64_to_i64',
      src: '(def main () (bits->f64 (u64->i64 9223372036854775808)))\n',
      diag: 'bits->f64 expects an integer from 0 to 18446744073709551615',
    },
    {
      name: 'b2f_bytes_i64',
      src: '(def main () (let ((w (bytes-i64-at (bytes-u64 9223372036854775809) 0))) (list (bits->f64 w) (u64+ w 0))))\n',
      diag: 'bits->f64 expects an integer from 0 to 18446744073709551615',
    },
    {
      name: 'b2f_ivec_ref',
      src: '(def main () (let ((w (i64-vec-ref (i64-vec-from-list (list -1 0)) 0))) (list (bits->f64 w) (u64+ w 0))))\n',
      diag: 'bits->f64 expects an integer from 0 to 18446744073709551615',
    },
    {
      name: 'iset_uncast_u64',
      src: '(def main () (i64-vec-set (i64-vec-from-list (list 0)) 0 (u64 9223372036854775808)))\n',
      diag: 'Expected integer',
    },
    {
      name: 'div0_wrapped',
      src: '(def main () (u64-div 5 (u64+ 18446744073709551615 1)))\n',
      diag: 'Division by zero',
    },
    {
      name: 'rem0_wrapped',
      src: '(def main () (u64-rem 5 (car (list 18446744073709551616))))\n',
      diag: 'Division by zero',
    },
    {
      name: 'non_int_arg',
      src: '(def main () (u64+ (car (list "x")) 1))\n',
      diag: 'Expected integer',
    },
  ];

  for (const t of traps) {
    const f = path.join(tmp, `trap_${t.name}.aln`);
    const fw = path.join(tmp, `trap_${t.name}_wasm.aln`);
    const bx = path.join(tmp, `trap_${t.name}_x64`);
    const bw1 = path.join(tmp, `trap_${t.name}_o1.wasm`);
    const bw2 = path.join(tmp, `trap_${t.name}_o2.wasm`);
    fs.writeFileSync(f, t.src);
    fs.writeFileSync(fw, t.src + '(def xa-cli-main () !io (print (main)) 0)\n');

    compile(f, bx, ['-O2']);
    compile(fw, bw1, ['-O1', '--target', 'wasm32-wasi']);
    compile(fw, bw2, ['-O2', '--target', 'wasm32-wasi']);

    const rx = runCmd(bx, ['--call', 'main']);
    const re = runCmd(EVAL, ['--eval-file', f, '--call', 'main']);
    const rw1 = runWasi(bw1);
    const rw2 = runWasi(bw2);

    for (const [mode, res] of [
      ['x86-64 -O2', rx],
      ['alien-eval', re],
      ['wasm32 -O1', rw1],
      ['wasm32 -O2', rw2],
    ]) {
      const combined = `${res.stdout}\n${res.stderr}`;
      if (res.status === 0) fail(`trap ${t.name} (${mode}) unexpectedly succeeded`);
      if (!combined.includes(t.diag)) {
        fail(`trap ${t.name} (${mode}) diagnostic mismatch:\n  want substr: ${t.diag}\n  got: ${combined.trim()}`);
      }
    }
  }

  console.log(
    `[PASS] u64 Wasm32 parity: values=EXACT (x86-64 -O1/-O2, AArch64=${a64Status}, alien-eval, wasm32 -O1/-O2), ` +
    `wasm32 i64.rotl(31) sites=${rotlSites}, strict-unpriv IRV=x86-64+AArch64 PASS, traps=${traps.length}/${traps.length} normalized diagnostics exact`
  );
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}
