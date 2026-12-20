#!/usr/bin/env node
/**
 * Minimal raw-Wasm32 + JS-bridge interop test harness for ext/media_mobile/web/.
 * Runs identically on Node and Bun. Pure contract & synthetic Wasm generation live in
 * tests/media/sdk_contract_test.aln (auto-invoked when SYNTH_WASM_DIR is omitted).
 * Usage: node ext/media_mobile/web/test_web_sdk.mjs <WASM_DIST_DIR> [SYNTH_WASM_DIR]
 */
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  AMM_OK, AMM_ERR_INVALID_ARG, AMM_ERR_UNSUPPORTED_FORMAT, AMM_ERR_LIMIT_EXCEEDED,
  AMM_ERR_CORRUPT_INPUT, AMM_ERR_OOM, AMM_ERR_ENCODE_FAILED, AMM_ERR_PROFILE_DISABLED,
  AMM_ERR_TRAPPED, AMM_ERR_SHUTDOWN, AMM_PIX_GRAY8, AMM_PIX_RGB8, AMM_PIX_RGBA8,
  AMM_FMT_PNG, AMM_FMT_WEBP_LL, AMM_FMT_WEBP_VP8, AMM_FMT_JPEG, AMM_FMT_GIF,
  AMM_FMT_BMP, AMM_FMT_WEBP_ANIM, AlienMediaError, AlienMediaWasm, encodeWireLimits,
} from './index.mjs';

const INDEPENDENT_DECODE_EXPORTS = [
  'memory', 'alien_wasm_alloc', 'alien_wasm_free', 'alien_wasm_reset', 'alien_abi_version',
  'alien_last_error', 'alien_wasm_gc_stress', 'alien_wasm_gc_stress_count', 'alien_out_ptr',
  'alien_out_len', 'alien_out_reset', 'alien_exit_code', 'alien_lib_init',
  'alien_lib_thread_detach', 'alien_lib_thread_trim', 'alien_lib_shutdown', 'alien_gc_stats',
  'amm_profile_level', 'amm_wasm_exif_orient', 'amm_wasm_decode',
  'amm_wasm_last_error_len', 'amm_wasm_last_error_copy',
];
const INDEPENDENT_FULL_EXPORTS = [
  ...INDEPENDENT_DECODE_EXPORTS, 'amm_wasm_encode', 'amm_wasm_camera_grade',
  'amm_wasm_probe', 'amm_wasm_decode_region', 'amm_wasm_extract_meta', 'amm_wasm_decode_thumbnail',
];

const distDir = process.argv[2] || 'ext/media_mobile/web/dist';
const synthArg = process.argv[3] || '';
const decodeBytes = new Uint8Array(fs.readFileSync(path.join(distDir, 'alien_media_decode.wasm')));
const fullBytes = new Uint8Array(fs.readFileSync(path.join(distDir, 'alien_media_full.wasm')));

const isAmmErr = (code) => (err) => err instanceof AlienMediaError && err.code === code;
const allByte = (buf, ptr, len, v) => new Uint8Array(buf, ptr, len).every((b) => b === v);

function injectJpegApp1(jpegBytes, headerBytes, payloadBytes) {
  const segLen = 2 + headerBytes.length + payloadBytes.length;
  const out = new Uint8Array(4 + segLen + (jpegBytes.length - 2));
  out.set([0xff, 0xd8, 0xff, 0xe1, (segLen >> 8) & 0xff, segLen & 0xff], 0);
  out.set(headerBytes, 6);
  out.set(payloadBytes, 6 + headerBytes.length);
  out.set(jpegBytes.subarray(2), 6 + headerBytes.length + payloadBytes.length);
  return out;
}

function injectJpegExif(jpegBytes, ori) {
  const tiff = new Uint8Array([
    0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0,
    0x12, 0x01, 3, 0, 1, 0, 0, 0, ori, 0, 0, 0, 0, 0, 0, 0,
  ]);
  return injectJpegApp1(jpegBytes, [0x45, 0x78, 0x69, 0x66, 0, 0], tiff);
}

function testModuleSurface(bytes, expectedList, expectedProfile) {
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0);
  const exps = WebAssembly.Module.exports(mod);
  for (const ex of exps) assert.equal(ex.kind, ex.name === 'memory' ? 'memory' : 'function');
  assert.deepEqual(exps.map((e) => e.name).sort(), [...expectedList].sort());
  const inst = new WebAssembly.Instance(mod, {});
  assert.equal(Number(inst.exports.alien_lib_init()), 0);
  assert.equal(Number(inst.exports.amm_profile_level()), expectedProfile);
  assert.equal(typeof inst.exports.alien_gc_stats, 'function');
  assert.equal(inst.exports.alien_gc_stats.length, 1);
  const stPtr = Number(inst.exports.alien_wasm_alloc(128)) >>> 0;
  assert.equal(inst.exports.alien_gc_stats(stPtr), 0);
  assert.notEqual(inst.exports.alien_gc_stats(0), 0);
  return inst;
}

function assertTrapsAndPoisons(profile, patchFn, callFn, extraOpts = {}) {
  const sdk = new AlienMediaWasm(profile === 1 ? fullBytes : decodeBytes, { expectedProfile: profile, ...extraOpts });
  sdk._exports = patchFn(sdk._exports);
  assert.throws(() => callFn(sdk), isAmmErr(AMM_ERR_TRAPPED));
  assert.equal(sdk.trapped, true);
  assert.equal(sdk.disposed, true);
  assert.throws(() => sdk.decode(pngFixture), isAmmErr(AMM_ERR_TRAPPED));
}

// 1. Module surface (0 imports, exact 22/28 exports, alien_gc_stats) + fixtures
testModuleSurface(decodeBytes, INDEPENDENT_DECODE_EXPORTS, 0);
const rawFull = testModuleSurface(fullBytes, INDEPENDENT_FULL_EXPORTS, 1);
const fullSdk = new AlienMediaWasm(fullBytes, { expectedProfile: 1 });
const W = 8;
const H = 4;
const rgbPixels = new Uint8Array(W * H * 3);
const rgbaPixels = new Uint8Array(W * H * 4);
for (let y = 0; y < H; y++) {
  for (let x = 0; x < W; x++) {
    const k = y * W + x;
    rgbPixels[k * 3] = rgbaPixels[k * 4] = (x * 31) & 0xff;
    rgbPixels[k * 3 + 1] = rgbaPixels[k * 4 + 1] = (y * 63) & 0xff;
    rgbPixels[k * 3 + 2] = rgbaPixels[k * 4 + 2] = ((x + y) * 19) & 0xff;
    rgbaPixels[k * 4 + 3] = 255;
  }
}
const pngFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG, 75);
const webpLlFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75);
const webpVp8Fixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75);
const jpegFixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 85);
const jpegOri6 = injectJpegExif(jpegFixture, 6);
assert.ok(pngFixture.length > 20 && pngFixture[0] === 0x89 && pngFixture[1] === 0x50);
assert.ok(webpLlFixture.length > 20 && webpVp8Fixture.length > 20);
assert.ok(jpegFixture.length > 20 && jpegFixture[0] === 0xff && jpegFixture[1] === 0xd8);

// 2. Raw-Wasm ABI tests (bypassing JS bridge)
{
  const e = rawFull.exports;
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const limPtr = Number(e.alien_wasm_alloc(56)) >>> 0;
  const metaPtr = Number(e.alien_wasm_alloc(32)) >>> 0;
  const errPtr = Number(e.alien_wasm_alloc(512)) >>> 0;
  const INT64_MAX = 9223372036854775807n;
  const writeLim = (lim) => new Uint8Array(e.memory.buffer, limPtr, 56).set(encodeWireLimits(lim));
  const fillMeta = (v, n = 24) => new Uint8Array(e.memory.buffer, metaPtr, n).fill(v);

  // 2a-2b. INT64_MAX & overlapping span perform ZERO writes
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  writeLim({});
  fillMeta(0xaa);
  assert.equal(e.amm_wasm_decode(inPtr, INT64_MAX, limPtr, outPtr, 65536n, metaPtr), -1n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0xaa));
  new Uint8Array(e.memory.buffer, inPtr, 32).fill(0xa5);
  assert.equal(e.amm_wasm_decode(inPtr, 32n, limPtr, outPtr, 65536n, inPtr), -1n);
  assert.ok(allByte(e.memory.buffer, inPtr, 32, 0xa5));

  // 2c-2d. 56 B wire-limits scalar boundaries + max_input_bytes
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  {
    const lb = encodeWireLimits({});
    const dv = new DataView(lb.buffer);
    dv.setBigUint64(16, (1n << 60n) - 1n, true);
    dv.setBigUint64(24, (1n << 60n) - 1n, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(lb);
    assert.equal(e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr), 1n);
  }
  for (const mutate of [
    (dv) => dv.setBigUint64(16, 1n << 60n, true),
    (dv) => dv.setBigUint64(0, 4294967296n, true),
    (dv) => dv.setBigUint64(24, (1n << 63n) | 1024n, true),
    (dv) => dv.setUint32(48, 3, true),
    (dv) => dv.setBigUint64(32, 0n, true),
  ]) {
    const lb = encodeWireLimits({});
    mutate(new DataView(lb.buffer));
    new Uint8Array(e.memory.buffer, limPtr, 56).set(lb);
    fillMeta(0xff);
    assert.equal(e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr), -1n);
    assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0));
  }
  writeLim({ maxInputBytes: 8 });
  fillMeta(0xff);
  assert.equal(e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr), -3n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0));

  // 2e-2f. 24 B meta_ptr decode layout, out_cap limit, unsupported (-2 + zeroed meta), corrupt (-4), last_error
  writeLim({ autoOrient: true });
  new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
  assert.equal(e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 65536n, metaPtr), 1n);
  const dvDec = new DataView(e.memory.buffer, metaPtr, 24);
  assert.deepEqual(
    [dvDec.getUint32(0, true), dvDec.getUint32(4, true), dvDec.getUint32(8, true),
      dvDec.getUint32(12, true), dvDec.getUint32(16, true), dvDec.getUint32(20, true)],
    [H, W, 3, AMM_PIX_RGB8, 6 | (1 << 8), W * H * 3],
  );
  fillMeta(0xee);
  assert.equal(e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 16n, metaPtr), -3n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0));

  fillMeta(0xff);
  new Uint8Array(e.memory.buffer, inPtr, 8).set([1, 2, 3, 4, 5, 6, 7, 8]);
  assert.equal(e.amm_wasm_decode(inPtr, 8n, limPtr, outPtr, 65536n, metaPtr), -2n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0));
  const elen = Number(e.amm_wasm_last_error_len());
  assert.ok(elen > 0 && Number(e.amm_wasm_last_error_copy(errPtr, 512n)) === elen);
  assert.equal(e.amm_wasm_last_error_copy(0, 16n), -1n);
  new Uint8Array(e.memory.buffer, inPtr, 12).set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0]);
  assert.equal(e.amm_wasm_decode(inPtr, 12n, limPtr, outPtr, 65536n, metaPtr), -4n);

  // 2g. Raw encode guards & 24 B meta_ptr layout
  writeLim({});
  new Uint8Array(e.memory.buffer, inPtr, rgbaPixels.length).set(rgbaPixels);
  for (const [len, ew, eh, pf, df, want] of [
    [BigInt(rgbPixels.length), 65536n, 65536n, BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_PNG), -1n],
    [BigInt(rgbaPixels.length), BigInt(W), BigInt(H), BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_JPEG), -1n],
    [BigInt(rgbaPixels.length), BigInt(W), BigInt(H), BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_WEBP_VP8), -1n],
    [BigInt(rgbaPixels.length), BigInt(W), BigInt(H), BigInt(AMM_PIX_RGBA8), 99n, -2n],
    [BigInt(rgbPixels.length), 4294967296n, BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), -1n],
  ]) {
    fillMeta(0xcc);
    assert.equal(e.amm_wasm_encode(inPtr, len, ew, eh, pf, df, 75n, limPtr, outPtr, 65536n, metaPtr), want);
    assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0));
  }
  fillMeta(0xbb);
  assert.equal(e.amm_wasm_encode(inPtr, INT64_MAX, BigInt(W), BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n, limPtr, outPtr, 65536n, metaPtr), -1n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0xbb));
  new Uint8Array(e.memory.buffer, outPtr, 24).fill(0x5a);
  assert.equal(e.amm_wasm_encode(inPtr, BigInt(rgbPixels.length), BigInt(W), BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n, limPtr, outPtr, 65536n, outPtr), -1n);
  assert.ok(allByte(e.memory.buffer, outPtr, 24, 0x5a));
  new Uint8Array(e.memory.buffer, inPtr, rgbPixels.length).set(rgbPixels);
  assert.equal(e.amm_wasm_encode(inPtr, BigInt(rgbPixels.length), BigInt(W), BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_WEBP_VP8), 75n, limPtr, outPtr, 65536n, metaPtr), 1n);
  const dvEnc = new DataView(e.memory.buffer, metaPtr, 24);
  assert.deepEqual(
    [dvEnc.getUint32(0, true), dvEnc.getUint32(4, true), dvEnc.getUint32(8, true), dvEnc.getUint32(12, true), dvEnc.getUint32(16, true)],
    [W, H, 3, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8],
  );
  assert.ok(dvEnc.getUint32(20, true) > 20);

  // 2h. Raw EXIF orient, exact NV21 length, live-memory OOB trap sentinels (full + decode)
  new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
  assert.equal(e.amm_wasm_exif_orient(inPtr, BigInt(jpegOri6.length)), 6n);
  assert.equal(e.amm_wasm_exif_orient(0, 16n), -1n);
  new Uint8Array(e.memory.buffer, inPtr, 7).fill(128);
  assert.equal(e.amm_wasm_camera_grade(inPtr, 6n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n), 1n);
  assert.equal(e.amm_wasm_camera_grade(inPtr, 7n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n), -1n);

  const oob = e.memory.buffer.byteLength - 1;
  fillMeta(0x99);
  assert.equal(e.amm_wasm_exif_orient(oob, 2n), 0n);
  assert.equal(e.amm_wasm_decode(oob, 2n, limPtr, outPtr, 65536n, metaPtr), 0n);
  assert.ok(allByte(e.memory.buffer, metaPtr, 24, 0x99));
  assert.equal(e.amm_wasm_encode(oob, 2n, BigInt(W), BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n, limPtr, outPtr, 65536n, metaPtr), 0n);
  assert.equal(e.amm_wasm_camera_grade(oob, 6n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n), 0n);
  assert.equal(e.amm_wasm_probe(oob, 2n, metaPtr), 0n);
  assert.equal(e.amm_wasm_decode_region(oob, 2n, 0n, 0n, 1n, 1n, outPtr, 64n, metaPtr), 0n);
  assert.equal(e.amm_wasm_extract_meta(oob, 2n, outPtr, 64n, metaPtr), 0n);
  assert.equal(e.amm_wasm_decode_thumbnail(oob, 2n, 8n, 8n, 1n, outPtr, 64n, metaPtr), 0n);
  assert.equal(e.amm_wasm_last_error_copy(outPtr, 0n), 0n);
  assert.equal(e.amm_wasm_last_error_copy(oob, 2n), BigInt(-AMM_ERR_TRAPPED));

  // Decode-profile live OOB sentinels + both-profile >64 MiB input cap (-3 without trap)
  for (const bytes of [decodeBytes, fullBytes]) {
    const we = new WebAssembly.Instance(new WebAssembly.Module(bytes), {}).exports;
    assert.equal(Number(we.alien_lib_init()), 0);
    const pLim = Number(we.alien_wasm_alloc(56)) >>> 0;
    const pMeta = Number(we.alien_wasm_alloc(24)) >>> 0;
    const pOut = Number(we.alien_wasm_alloc(2048)) >>> 0;
    const pIn = Number(we.alien_wasm_alloc(4096)) >>> 0;
    new Uint8Array(we.memory.buffer, pLim, 56).set(encodeWireLimits({ maxInputBytes: 134217728 }));
    if (bytes === decodeBytes) {
      const dOob = we.memory.buffer.byteLength - 1;
      assert.equal(we.amm_wasm_last_error_copy(pOut, 64n), 0n);
      assert.equal(we.amm_wasm_last_error_copy(pOut, 0n), 0n);
      assert.equal(we.amm_wasm_exif_orient(dOob, 2n), 0n);
      new Uint8Array(we.memory.buffer, pMeta, 24).fill(0x77);
      assert.equal(we.amm_wasm_decode(dOob, 2n, pLim, pOut, 1024n, pMeta), 0n);
      assert.ok(allByte(we.memory.buffer, pMeta, 24, 0x77));
      assert.equal(we.amm_wasm_last_error_copy(dOob, 2n), BigInt(-AMM_ERR_TRAPPED));
    }
    const overLen = 67108865;
    const needPages = Math.ceil((pIn + overLen + 4096 - we.memory.buffer.byteLength) / 65536);
    if (needPages > 0) we.memory.grow(needPages);
    new Uint8Array(we.memory.buffer, pIn, jpegOri6.length).set(jpegOri6);
    assert.equal(we.amm_wasm_exif_orient(pIn, BigInt(overLen)), -3n);
    assert.equal(we.amm_wasm_exif_orient(pIn, BigInt(jpegOri6.length)), 6n);
    assert.equal(we.amm_wasm_decode(pIn, BigInt(overLen), pLim, pOut, 2048n, pMeta), -3n);
    new Uint8Array(we.memory.buffer, pIn, pngFixture.length).set(pngFixture);
    assert.equal(we.amm_wasm_decode(pIn, BigInt(pngFixture.length), pLim, pOut, 2048n, pMeta), 1n);
  }
}

// 3. JS Bridge tests (decode-only vs full, EXIF, memory.grow, 1024x1024 soak, re-entrancy, precedence, trap poisoning)
{
  const decSdk = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  assert.equal(decSdk.profileLevel, 0);
  for (const fn of [
    () => decSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG),
    () => decSdk.cameraGrade(new Uint8Array(64), 4, 4, 4, 4, 4, 4, 0, 1),
    () => decSdk.probe(pngFixture),
    () => decSdk.decodeRegion(pngFixture, 0, 0, 2, 2),
    () => decSdk.extractMeta(jpegOri6),
    () => decSdk.decodeThumbnail(jpegOri6, 8, 8),
  ]) assert.throws(fn, isAmmErr(AMM_ERR_PROFILE_DISABLED));

  assert.equal(decSdk.exifOrientation(jpegOri6), 6);
  const dAuto = decSdk.decode(jpegOri6, { autoOrient: true });
  assert.deepEqual([dAuto.width, dAuto.height, dAuto.orientation, dAuto.orientationApplied], [H, W, 6, true]);
  const dRaw = decSdk.decode(jpegOri6, { autoOrient: false });
  assert.deepEqual([dRaw.width, dRaw.height, dRaw.orientation, dRaw.orientationApplied], [W, H, 6, false]);
  assert.deepEqual(decSdk.decode(pngFixture).pixels, rgbaPixels);
  assert.deepEqual(decSdk.decode(webpLlFixture).pixels, rgbaPixels);
  const decVp8 = decSdk.decode(webpVp8Fixture);
  assert.deepEqual([decVp8.width, decVp8.height, decVp8.pixels.length], [W, H, W * H * 4]);

  // Re-entrant limits getter regression: getter invokes decode(jpegOri6) before pngFixture is staged
  {
    const reentrantLim = {
      get maxWidth() {
        const inner = decSdk.decode(jpegOri6, { autoOrient: true });
        assert.equal(inner.width, H);
        return 2048;
      },
    };
    const outer = decSdk.decode(pngFixture, reentrantLim);
    assert.deepEqual([outer.width, outer.height], [W, H]);
    assert.deepEqual(outer.pixels, rgbaPixels);
  }

  const memBefore = decSdk.memoryByteLength;
  decSdk._exports.memory.grow(4);
  assert.ok(decSdk.memoryByteLength > memBefore);
  assert.deepEqual(decSdk.decode(pngFixture).pixels, rgbaPixels);
  for (let i = 0; i < 20; i++) {
    assert.equal(decSdk.decode(i % 2 === 0 ? pngFixture : webpLlFixture).pixels[0], rgbaPixels[0]);
  }
  decSdk.dispose();
  assert.equal(decSdk.disposed, true);
  assert.throws(() => decSdk.decode(pngFixture), isAmmErr(AMM_ERR_SHUTDOWN));

  // Re-entrant limits getter disposing instance must fail closed with AMM_ERR_SHUTDOWN
  {
    const dispSdk = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
    assert.throws(
      () => dispSdk.decode(pngFixture, { get maxWidth() { dispSdk.dispose(); return 2048; } }),
      isAmmErr(AMM_ERR_SHUTDOWN),
    );
  }

  // Validation precedence regressions (oversized data + bad rx/options -> LIMIT_EXCEEDED; empty nv21 + huge dst -> INVALID_ARG)
  {
    const smallSdk = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 16, outCap: 16 });
    const overBuf = new Uint8Array(32);
    assert.throws(
      () => smallSdk.decodeRegion(overBuf, -1, 0, 1, 1),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_LIMIT_EXCEEDED && err.message.includes('input exceeds exchange buffer'),
    );
    assert.throws(
      () => smallSdk.decodeThumbnail(overBuf, 8, 8, null),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_LIMIT_EXCEEDED && err.message.includes('input exceeds exchange buffer'),
    );
    assert.throws(
      () => smallSdk.cameraGrade(new Uint8Array(0), 16, 16, 16, 16, 4096, 4096, 0, 1),
      isAmmErr(AMM_ERR_INVALID_ARG),
    );
    smallSdk.dispose();
  }

  // Full NV21, JS scalar validation, in-call 1024x1024 memory.grow + 20-call JPEG soak, exact WebP-LL cap
  assert.equal(fullSdk.cameraGrade(new Uint8Array(16 * 16 * 1.5).fill(128), 16, 16, 16, 16, 8, 8, 1, 42).length, 256);
  for (const fn of [
    () => new AlienMediaWasm(decodeBytes, null),
    () => new AlienMediaWasm(decodeBytes, { expectedProfile: 0, inCap: 4_294_967_297 }),
    () => new AlienMediaWasm(decodeBytes, { expectedProfile: 0, outCap: 0 }),
    () => encodeWireLimits({ maxOutputBytes: 4_294_967_297 }),
    () => encodeWireLimits({ maxWidth: -1 }),
    () => fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 2 ** 64),
    () => fullSdk.encode(rgbPixels, -1, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 75),
    () => fullSdk.decodeThumbnail(jpegOri6, 8, 8, null),
    () => fullSdk.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: 'false' }),
  ]) assert.throws(fn, isAmmErr(AMM_ERR_INVALID_ARG));

  const bigRgb = new Uint8Array(1024 * 1024 * 3);
  for (let i = 0; i < bigRgb.length; i++) bigRgb[i] = (i * 13 + 7) & 0xff;
  const bigPng = fullSdk.encode(bigRgb, 1024, 1024, AMM_PIX_RGB8, AMM_FMT_PNG, 75);
  const growSdk = new AlienMediaWasm(decodeBytes, {
    expectedProfile: 0, inCap: Math.max(bigPng.length + 1024, 262144), outCap: 1024 * 1024 * 4,
  });
  const snap1 = growSdk.decode(pngFixture);
  const snap1Copy = new Uint8Array(snap1.pixels);
  const memBeforeInCall = growSdk.memoryByteLength;
  const snap2 = growSdk.decode(bigPng);
  assert.ok(growSdk.memoryByteLength > memBeforeInCall);
  assert.deepEqual([snap2.width, snap2.height], [1024, 1024]);
  assert.deepEqual(snap2.pixels, bigRgb);
  assert.deepEqual(snap1.pixels, snap1Copy);
  growSdk.dispose();

  const bigJpeg = fullSdk.encode(bigRgb, 1024, 1024, AMM_PIX_RGB8, AMM_FMT_JPEG, 75);
  for (let i = 0; i < 20; i++) {
    const dec = fullSdk.decode(bigJpeg);
    assert.deepEqual([dec.width, dec.height, dec.pixels.length], [1024, 1024, 1024 * 1024 * 3]);
  }

  const px1 = new Uint8Array([10, 20, 30, 255]);
  assert.ok(fullSdk.encode(px1, 1, 1, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75, { maxOutputBytes: 80 }).length <= 80);
  assert.throws(
    () => fullSdk.encode(px1, 1, 1, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75, { maxOutputBytes: 20 }),
    isAmmErr(AMM_ERR_LIMIT_EXCEEDED),
  );

  // Trap-sentinel, exception, last_error, and invalid status poisoning checks
  const badBytes = new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8]);
  for (const [prof, patch, call] of [
    [0, (ex) => ({ ...ex, amm_wasm_exif_orient: () => 0n }), (s) => s.exifOrientation(jpegOri6)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => { throw new WebAssembly.RuntimeError('unreachable'); } }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => { throw new RangeError('stack'); } }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_last_error_copy: () => 0n }), (s) => s.decode(badBytes)],
    [0, (ex) => ({ ...ex, amm_wasm_last_error_copy: () => { throw new WebAssembly.RuntimeError('oob'); } }), (s) => s.decode(badBytes)],
    [0, (ex) => ({ ...ex, amm_wasm_exif_orient: () => 9n }), (s) => s.exifOrientation(jpegOri6)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => 2n }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => -99n }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => -8n }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_decode: () => -9n }), (s) => s.decode(pngFixture)],
    [0, (ex) => ({ ...ex, amm_wasm_exif_orient: () => -8n }), (s) => s.exifOrientation(jpegOri6)],
    [1, (ex) => ({ ...ex, amm_wasm_encode: () => 2n }), (s) => s.encode(px1, 1, 1, AMM_PIX_RGBA8, AMM_FMT_PNG, 75)],
    [1, (ex) => ({ ...ex, amm_wasm_camera_grade: () => 2n }), (s) => s.cameraGrade(new Uint8Array(6), 2, 2, 2, 2, 2, 2, 0, 1)],
  ]) assertTrapsAndPoisons(prof, patch, call);

  const nonPoison = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  nonPoison._exports = { ...nonPoison._exports, amm_wasm_decode: () => -3n };
  assert.throws(() => nonPoison.decode(pngFixture), isAmmErr(AMM_ERR_LIMIT_EXCEEDED));
  assert.equal(nonPoison.trapped, false);
  nonPoison.dispose();
}

// 4. Wave 12 & 13 bridge + raw size-discovery, block-reuse, alloc-trap, 258-APP15 & synthetic manifest checks
{
  const pPng = fullSdk.probe(pngFixture);
  assert.deepEqual([pPng.format, pPng.width, pPng.height, pPng.channels, pPng.bitDepth, pPng.interlaced, pPng.progressive, pPng.orientation], [AMM_FMT_PNG, W, H, 4, 8, false, false, 1]);
  const pJpg = fullSdk.probe(jpegOri6);
  assert.deepEqual([pJpg.format, pJpg.width, pJpg.height, pJpg.channels, pJpg.bitDepth, pJpg.progressive, pJpg.orientation], [AMM_FMT_JPEG, W, H, 3, 8, false, 6]);
  assert.equal(fullSdk.probe(webpLlFixture).format, AMM_FMT_WEBP_LL);
  assert.equal(fullSdk.probe(webpVp8Fixture).format, AMM_FMT_WEBP_VP8);

  const roiPng = fullSdk.decodeRegion(pngFixture, 2, 1, 5, 3);
  assert.deepEqual([roiPng.width, roiPng.height, roiPng.channels, roiPng.orientation, roiPng.orientationApplied], [5, 3, 4, 1, false]);
  for (let y = 0; y < 3; y++) {
    for (let x = 0; x < 5; x++) {
      assert.deepEqual(
        roiPng.pixels.subarray((y * 5 + x) * 4, (y * 5 + x + 1) * 4),
        rgbaPixels.subarray(((y + 1) * W + (x + 2)) * 4, ((y + 1) * W + (x + 3)) * 4),
      );
    }
  }

  const mJpg = fullSdk.extractMeta(jpegOri6);
  assert.equal(mJpg.icc, null);
  assert.equal(mJpg.xmp, null);
  assert.equal(mJpg.xmpText, null);
  assert.ok(mJpg.exif instanceof Uint8Array && mJpg.exif.length >= 26);
  assert.deepEqual([mJpg.exif[0], mJpg.exif[1], mJpg.exif[2]], [0x49, 0x49, 0x2a]);
  assert.deepEqual([mJpg.hasIcc, mJpg.hasExif, mJpg.hasXmp, mJpg.totalBytes], [false, true, false, mJpg.exif.length]);
  const xmpXml = '<x:xmpmeta xmlns:x="adobe:ns:meta/">AlienMediaW14</x:xmpmeta>';
  const jpegXmp = injectJpegApp1(jpegOri6, new TextEncoder().encode('http://ns.adobe.com/xap/1.0/\0'), new TextEncoder().encode(xmpXml));
  const mXmp = fullSdk.extractMeta(jpegXmp);
  assert.equal(mXmp.xmpText, xmpXml);
  assert.equal(mXmp.totalBytes, mXmp.exif.length + mXmp.xmp.length);
  const mPng = fullSdk.extractMeta(pngFixture);
  assert.deepEqual([mPng.icc, mPng.exif, mPng.xmp, mPng.xmpText, mPng.totalBytes], [null, null, null, null, 0]);

  // 258-APP15 + EXIF-6 Wasm orientation-parity test (>256 pre-SOS segments caps EXIF -> ori=1)
  {
    const jpeg258 = new Uint8Array(2 + 258 * 4 + (jpegOri6.length - 2));
    jpeg258.set(jpegOri6.subarray(0, 2), 0);
    for (let i = 0; i < 258; i++) jpeg258.set([0xff, 0xef, 0x00, 0x02], 2 + i * 4);
    jpeg258.set(jpegOri6.subarray(2), 2 + 258 * 4);
    const th258 = fullSdk.decodeThumbnail(jpeg258, 8, 8, { autoOrient: true });
    assert.deepEqual([th258.orientation, th258.orientationApplied], [1, false]);
  }

  // Automatic size-discovery retry, free-block reuse, and thumbnail bounds/autoOrient parity
  const tinyOut = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 65536, outCap: 16 });
  assert.deepEqual(tinyOut.decodeRegion(pngFixture, 2, 1, 5, 3).pixels, roiPng.pixels);
  assert.deepEqual(tinyOut.extractMeta(jpegOri6).exif, mJpg.exif);
  const thAuto = tinyOut.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: true });
  assert.ok(thAuto.width >= 1 && thAuto.width <= 8 && thAuto.height >= 1 && thAuto.height <= 8);
  assert.equal(thAuto.pixels.byteLength, thAuto.width * thAuto.height * thAuto.channels);
  const thRaw = tinyOut.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: false });
  assert.deepEqual([thAuto.width, thAuto.height, thAuto.orientation, thAuto.orientationApplied], [thRaw.height, thRaw.width, 6, true]);
  assert.equal(thRaw.orientationApplied, false);

  const allocs = [];
  const origEx = tinyOut._exports;
  tinyOut._exports = {
    ...origEx,
    alien_wasm_alloc: (n) => {
      const p = origEx.alien_wasm_alloc(n);
      allocs.push(Number(p) >>> 0);
      return p;
    },
  };
  for (let i = 0; i < 3; i++) assert.equal(tinyOut.decodeRegion(jpegOri6, 0, 0, 8, 4).pixels.byteLength, 96);
  assert.equal(allocs.length, 3);
  assert.equal(allocs[0], allocs[1]);
  assert.equal(allocs[1], allocs[2]);
  tinyOut._exports = origEx;
  tinyOut.dispose();
  fullSdk.dispose();

  for (const op of ['decodeRegion', 'extractMeta']) {
    assertTrapsAndPoisons(
      1,
      (ex) => ({ ...ex, alien_wasm_alloc: () => { throw new WebAssembly.RuntimeError('alloc trap'); } }),
      (s) => (op === 'decodeRegion' ? s.decodeRegion(jpegOri6, 0, 0, 8, 4) : s.extractMeta(jpegOri6)),
      { inCap: 65536, outCap: 16 },
    );
  }

  // Raw Wave 12/13 overlap, exact-fit, size-discovery (0 writes to outPtr + full metadata fields), and 64 MiB + 1 limit
  const e = new WebAssembly.Instance(new WebAssembly.Module(fullBytes), {}).exports;
  assert.equal(Number(e.alien_lib_init()), 0);
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const meta8Ptr = Number(e.alien_wasm_alloc(32)) >>> 0;
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  assert.equal(e.amm_wasm_probe(inPtr, BigInt(pngFixture.length), inPtr), -1n);
  assert.equal(e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 64n, outPtr), -1n);
  assert.equal(e.amm_wasm_extract_meta(inPtr, BigInt(pngFixture.length), outPtr, 64n, outPtr), -1n);

  new Uint8Array(e.memory.buffer, outPtr, 32).fill(0xaa);
  assert.equal(e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 15n, meta8Ptr), -3n);
  {
    const dv = new DataView(e.memory.buffer, meta8Ptr, 32);
    assert.deepEqual([dv.getUint32(0, true), dv.getUint32(4, true), dv.getUint32(24, true)], [2, 2, 16]);
  }
  assert.ok(allByte(e.memory.buffer, outPtr, 32, 0xaa));
  assert.equal(e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 16n, meta8Ptr), 1n);

  new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
  new Uint8Array(e.memory.buffer, outPtr, 64).fill(0xbb);
  const exifNeed = mJpg.exif.length;
  assert.equal(e.amm_wasm_extract_meta(inPtr, BigInt(jpegOri6.length), outPtr, BigInt(exifNeed - 1), meta8Ptr), -3n);
  {
    const dv = new DataView(e.memory.buffer, meta8Ptr, 16);
    assert.deepEqual([dv.getUint32(0, true), dv.getUint32(4, true), dv.getUint32(8, true), dv.getUint32(12, true)], [0, exifNeed, 0, exifNeed]);
  }
  assert.ok(allByte(e.memory.buffer, outPtr, 64, 0xbb));
  assert.equal(e.amm_wasm_extract_meta(inPtr, BigInt(jpegOri6.length), outPtr, BigInt(exifNeed), meta8Ptr), 1n);

  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xaa);
  assert.equal(e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, meta8Ptr, 32n, meta8Ptr), -1n);
  assert.ok(allByte(e.memory.buffer, meta8Ptr, 32, 0xaa));
  assert.equal(e.amm_wasm_decode_thumbnail(inPtr, 268435457n, 8n, 8n, 1n, outPtr, 65536n, meta8Ptr), -1n);
  assert.ok(allByte(e.memory.buffer, meta8Ptr, 32, 0xaa));
  for (const [mw, fl] of [[8n, 2n], [0n, 1n]]) {
    new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xcc);
    assert.equal(e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), mw, 8n, fl, outPtr, 65536n, meta8Ptr), -1n);
    assert.ok(allByte(e.memory.buffer, meta8Ptr, 32, 0));
  }
  assert.equal(e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, outPtr, 4n, meta8Ptr), -3n);
  const reqBytes = new DataView(e.memory.buffer, meta8Ptr, 32).getUint32(24, true);
  assert.ok(reqBytes > 4);
  assert.equal(e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, outPtr, BigInt(reqBytes), meta8Ptr), 1n);
  const bigPtr = Number(e.alien_wasm_alloc(67108865)) >>> 0;
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xee);
  assert.equal(e.amm_wasm_decode_thumbnail(bigPtr, 67108865n, 8n, 8n, 1n, outPtr, 65536n, meta8Ptr), -3n);
  assert.ok(allByte(e.memory.buffer, meta8Ptr, 32, 0));

  // Synthetic manifest tests (generated in Pure Alien; auto-emits into tmp when SYNTH_WASM_DIR is omitted, failing closed)
  let tmpSynth = '';
  const synthDir = synthArg || (tmpSynth = fs.mkdtempSync(path.join(os.tmpdir(), 'amm-synth-')));
  try {
    if (tmpSynth) {
      const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..');
      execFileSync(
        path.join(repoRoot, 'build/alien-run'),
        ['--lib-dir', 'lib', 'tests/media/sdk_contract_test.aln', '--emit-synth', tmpSynth],
        { cwd: repoRoot, stdio: 'inherit' },
      );
    }
    const readSynth = (nm) => new Uint8Array(fs.readFileSync(path.join(synthDir, nm)));
    const mW12 = new AlienMediaWasm(readSynth('w12_legacy.wasm'), { expectedProfile: 1, inCap: 16, outCap: 16 });
    assert.equal(mW12.profileLevel, 1);
    assert.throws(() => mW12.decodeThumbnail(jpegOri6, 8, 8), isAmmErr(AMM_ERR_PROFILE_DISABLED));
    mW12.dispose();
    assert.throws(() => new AlienMediaWasm(readSynth('pre_gc_26.wasm'), { expectedProfile: 1 }), isAmmErr(AMM_ERR_INVALID_ARG));
    assert.throws(() => new AlienMediaWasm(readSynth('bad_kind.wasm'), { expectedProfile: 1 }), isAmmErr(AMM_ERR_INVALID_ARG));
    assert.throws(() => new AlienMediaWasm(readSynth('many_2000.wasm')), isAmmErr(AMM_ERR_INVALID_ARG));
  } finally {
    if (tmpSynth) fs.rmSync(tmpSynth, { recursive: true, force: true });
  }
}

assert.deepEqual([AMM_FMT_PNG, AMM_FMT_WEBP_LL, AMM_FMT_WEBP_VP8, AMM_FMT_JPEG, AMM_FMT_GIF, AMM_FMT_BMP, AMM_FMT_WEBP_ANIM], [1, 2, 3, 4, 5, 6, 7]);
assert.deepEqual([AMM_OK, AMM_ERR_INVALID_ARG, AMM_ERR_UNSUPPORTED_FORMAT, AMM_ERR_LIMIT_EXCEEDED, AMM_ERR_CORRUPT_INPUT, AMM_ERR_OOM, AMM_ERR_ENCODE_FAILED, AMM_ERR_PROFILE_DISABLED, AMM_ERR_TRAPPED, AMM_ERR_SHUTDOWN], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
if (process.platform !== 'darwin') {
  console.log('[SKIP] Mobile Safari iOS Simulator: macOS/Xcode simulator tools unavailable');
}
console.log('AMM_WEB_SDK_ALL_OK');
