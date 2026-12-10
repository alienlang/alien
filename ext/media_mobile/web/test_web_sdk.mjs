#!/usr/bin/env node
/**
 * Comprehensive raw-Wasm + JS bridge test suite for ext/media_mobile/web/ (Wave 11).
 * Runs identically on Node (v24.19.0) and Bun (1.3.11).
 * Usage: node ext/media_mobile/web/test_web_sdk.mjs <WASM_DIST_DIR>
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {
  AMM_OK,
  AMM_ERR_INVALID_ARG,
  AMM_ERR_UNSUPPORTED_FORMAT,
  AMM_ERR_LIMIT_EXCEEDED,
  AMM_ERR_CORRUPT_INPUT,
  AMM_ERR_OOM,
  AMM_ERR_ENCODE_FAILED,
  AMM_ERR_PROFILE_DISABLED,
  AMM_ERR_TRAPPED,
  AMM_ERR_SHUTDOWN,
  AMM_PIX_GRAY8,
  AMM_PIX_RGB8,
  AMM_PIX_RGBA8,
  AMM_FMT_PNG,
  AMM_FMT_WEBP_LL,
  AMM_FMT_WEBP_VP8,
  AMM_FMT_JPEG,
  DECODE_EXPORTS,
  FULL_EXPORTS,
  AlienMediaError,
  AlienMediaWasm,
  defaultWasmLimits,
  encodeWireLimits,
} from './index.mjs';

const distDir = process.argv[2] || 'ext/media_mobile/web/dist';
const decodeWasmPath = path.join(distDir, 'alien_media_decode.wasm');
const fullWasmPath = path.join(distDir, 'alien_media_full.wasm');

const decodeBytes = new Uint8Array(fs.readFileSync(decodeWasmPath));
const fullBytes = new Uint8Array(fs.readFileSync(fullWasmPath));

// Build a minimal valid TIFF IFD0 orientation payload (II, 42, ifd0=8, count=1, tag=0x0112, SHORT, 1, ori).
function makeExifTiff(ori) {
  const b = new Uint8Array(26);
  const dv = new DataView(b.buffer);
  b[0] = 0x49; b[1] = 0x49; // II
  dv.setUint16(2, 42, true);
  dv.setUint32(4, 8, true);
  dv.setUint16(8, 1, true);
  dv.setUint16(10, 0x0112, true);
  dv.setUint16(12, 3, true); // SHORT
  dv.setUint32(14, 1, true);
  dv.setUint16(18, ori, true);
  dv.setUint32(22, 0, true);
  return b;
}

// Injects an APP1 Exif\0\0 segment immediately after JPEG SOI (FF D8).
function injectJpegExif(jpegBytes, ori) {
  assert.equal(jpegBytes[0], 0xff);
  assert.equal(jpegBytes[1], 0xd8);
  const tiff = makeExifTiff(ori);
  const segLen = 2 + 6 + tiff.length;
  const out = new Uint8Array(2 + 2 + segLen + (jpegBytes.length - 2));
  out[0] = 0xff; out[1] = 0xd8;
  out[2] = 0xff; out[3] = 0xe1;
  out[4] = (segLen >> 8) & 0xff;
  out[5] = segLen & 0xff;
  out.set([0x45, 0x78, 0x69, 0x66, 0x00, 0x00], 6);
  out.set(tiff, 12);
  out.set(jpegBytes.subarray(2), 12 + tiff.length);
  return out;
}

// Helper to verify exact export allowlist & 0 imports.
function testModuleSurface(bytes, expectedList, expectedProfile) {
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, 'must have 0 Wasm imports');
  const got = WebAssembly.Module.exports(mod).map((e) => e.name).sort();
  const want = [...expectedList].sort();
  assert.deepEqual(got, want, `export allowlist mismatch for profile ${expectedProfile}`);
  const inst = new WebAssembly.Instance(mod, {});
  assert.equal(Number(inst.exports.alien_lib_init()), 0);
  assert.equal(Number(inst.exports.amm_profile_level()), expectedProfile);
  return inst;
}

// =========================================================================
// 1. Verify 0 imports & exact 20 / 22 export allowlists
// =========================================================================
testModuleSurface(decodeBytes, DECODE_EXPORTS, 0);
const rawFull = testModuleSurface(fullBytes, FULL_EXPORTS, 1);

// Produce valid test fixtures (PNG, JPEG, JPEG+EXIF ori=6, WebP-LL, WebP-VP8) using full bridge.
const fullSdk = new AlienMediaWasm(fullBytes, { expectedProfile: 1 });
const W = 8;
const H = 4;
const rgbPixels = new Uint8Array(W * H * 3);
for (let y = 0; y < H; y++) {
  for (let x = 0; x < W; x++) {
    const i = (y * W + x) * 3;
    rgbPixels[i] = (x * 31) & 0xff;
    rgbPixels[i + 1] = (y * 63) & 0xff;
    rgbPixels[i + 2] = ((x + y) * 19) & 0xff;
  }
}
const rgbaPixels = new Uint8Array(W * H * 4);
for (let i = 0; i < W * H; i++) {
  rgbaPixels[i * 4 + 0] = rgbPixels[i * 3 + 0];
  rgbaPixels[i * 4 + 1] = rgbPixels[i * 3 + 1];
  rgbaPixels[i * 4 + 2] = rgbPixels[i * 3 + 2];
  rgbaPixels[i * 4 + 3] = 255;
}

const pngFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG, 75);
const webpLlFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75);
const webpVp8Fixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75);
const jpegFixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 85);
const jpegOri6 = injectJpegExif(jpegFixture, 6);

assert.ok(pngFixture.length > 20 && pngFixture[0] === 0x89 && pngFixture[1] === 0x50);
assert.ok(webpLlFixture.length > 20);
assert.ok(webpVp8Fixture.length > 20);
assert.ok(jpegFixture.length > 20 && jpegFixture[0] === 0xff && jpegFixture[1] === 0xd8);

// =========================================================================
// 2. Raw-Wasm caller tests (bypassing JS bridge!)
// =========================================================================
{
  const e = rawFull.exports;
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const limPtr = Number(e.alien_wasm_alloc(56)) >>> 0;
  const metaPtr = Number(e.alien_wasm_alloc(24)) >>> 0;
  const errPtr = Number(e.alien_wasm_alloc(512)) >>> 0;

  const writeLim = (lim) => {
    new Uint8Array(e.memory.buffer, limPtr, 56).set(encodeWireLimits(lim));
  };
  const fillMeta = (byteVal) => {
    new Uint8Array(e.memory.buffer, metaPtr, 24).fill(byteVal);
  };
  const metaAllZero = () => {
    const m = new Uint8Array(e.memory.buffer, metaPtr, 24);
    return m.every((b) => b === 0);
  };

  // 2a. INT64_MAX length rejection -> -AMM_ERR_INVALID_ARG (-1), ZERO writes to metaPtr.
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  writeLim({});
  fillMeta(0xaa);
  const INT64_MAX = 9223372036854775807n;
  assert.equal(
    e.amm_wasm_decode(inPtr, INT64_MAX, limPtr, outPtr, 65536n, metaPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.ok(
    new Uint8Array(e.memory.buffer, metaPtr, 24).every((b) => b === 0xaa),
    'INT64_MAX invalid span must perform ZERO writes to meta_ptr',
  );

  // 2b. Overlapping span rejection: meta_ptr == in_ptr -> -1 AND ZERO writes (sentinel preserved)!
  new Uint8Array(e.memory.buffer, inPtr, 32).fill(0xa5);
  assert.equal(
    e.amm_wasm_decode(inPtr, 32n, limPtr, outPtr, 65536n, inPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.ok(
    new Uint8Array(e.memory.buffer, inPtr, 32).every((b) => b === 0xa5),
    'overlapping meta_ptr == in_ptr must perform ZERO writes',
  );

  // 2c. Scalar boundary checks on limits_ptr (56 B):
  //     2^60 - 1 accepted; 2^60 rejected; > UINT32_MAX rejected; bit-63 rejected; reserved bits rejected; max_frames=0 rejected.
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  const U60_MAX = (1n << 60n) - 1n;
  const U60_OVER = 1n << 60n;
  const BIT63 = 1n << 63n;

  // 2^60 - 1 accepted for max_pixels / max_bytes
  {
    const limBuf = encodeWireLimits({});
    const dv = new DataView(limBuf.buffer);
    dv.setBigUint64(16, U60_MAX, true);
    dv.setBigUint64(24, U60_MAX, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      1n,
      '2^60 - 1 max_pixels/max_bytes must be accepted',
    );
  }

  // 2^60 rejected -> -1 and meta_ptr zeroed
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(16, U60_OVER, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero(), 'invalid limits must zero meta_ptr after span check');
  }

  // > UINT32_MAX rejected for 32-bit field (max_width)
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(0, 4294967296n, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // Bit-63 rejected
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(24, BIT63 | 1024n, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // Reserved bits 1..31 in word [48] rejected
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setUint32(48, 0x00000003, true); // bit 1 set
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // max_frames == 0 rejected
  {
    const limBuf = encodeWireLimits({ maxFrames: 0 });
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // 2d. 56 B limits_ptr max_input_bytes enforcement directly inside Wasm -> -3 & meta_ptr zeroed.
  {
    writeLim({ maxInputBytes: 8 });
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
    );
    assert.ok(metaAllZero());
  }

  // 2e. 24 B meta_ptr decode success layout (6x u32 LE) + out_cap limit error.
  {
    writeLim({ autoOrient: true });
    new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 65536n, metaPtr),
      1n,
    );
    const dv = new DataView(e.memory.buffer, metaPtr, 24);
    assert.equal(dv.getUint32(0, true), H, 'orientation 6 swaps width=H');
    assert.equal(dv.getUint32(4, true), W, 'orientation 6 swaps height=W');
    assert.equal(dv.getUint32(8, true), 3);
    assert.equal(dv.getUint32(12, true), AMM_PIX_RGB8);
    assert.equal(dv.getUint32(16, true), 6 | (1 << 8));
    assert.equal(dv.getUint32(20, true), W * H * 3);

    // out_cap too small -> -3 & meta_ptr zeroed
    fillMeta(0xee);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 16n, metaPtr),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
    );
    assert.ok(metaAllZero());
  }

  // 2f. Unsupported format (-2) and corrupt input (-4) + last_error_len/copy.
  {
    writeLim({});
    new Uint8Array(e.memory.buffer, inPtr, 8).set([1, 2, 3, 4, 5, 6, 7, 8]);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, 8n, limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_UNSUPPORTED_FORMAT),
    );
    assert.ok(metaAllZero());
    const elen = Number(e.amm_wasm_last_error_len());
    assert.ok(elen > 0);
    const copied = Number(e.amm_wasm_last_error_copy(errPtr, 512n));
    assert.equal(copied, elen);
    assert.equal(e.amm_wasm_last_error_copy(0, 16n), -1n);

    // Corrupt PNG header -> -4
    new Uint8Array(e.memory.buffer, inPtr, 12).set([
      0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x00,
    ]);
    assert.equal(
      e.amm_wasm_decode(inPtr, 12n, limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_CORRUPT_INPUT),
    );
  }

  // 2g. Raw encode: oversized pixel product, RGBA8 rejected for JPEG/VP8, 24 B meta_ptr success layout.
  {
    writeLim({});
    new Uint8Array(e.memory.buffer, inPtr, rgbPixels.length).set(rgbPixels);
    // Oversized product: 65536 * 65536 * 4 overflows 256 MiB -> -1 & meta zeroed
    fillMeta(0xdd);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), 65536n, 65536n,
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_PNG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());

    // RGBA8 rejected for JPEG & VP8 -> -1
    new Uint8Array(e.memory.buffer, inPtr, rgbaPixels.length).set(rgbaPixels);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_JPEG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_WEBP_VP8), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );

    // Unsupported dst_fmt=99 -> -2
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), 99n, 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_UNSUPPORTED_FORMAT),
    );

    // Success 24 B meta_ptr layout
    new Uint8Array(e.memory.buffer, inPtr, rgbPixels.length).set(rgbPixels);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_WEBP_VP8), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      1n,
    );
    const dv = new DataView(e.memory.buffer, metaPtr, 24);
    assert.equal(dv.getUint32(0, true), W);
    assert.equal(dv.getUint32(4, true), H);
    assert.equal(dv.getUint32(8, true), 3);
    assert.equal(dv.getUint32(12, true), AMM_PIX_RGB8);
    assert.equal(dv.getUint32(16, true), AMM_FMT_WEBP_VP8);
    assert.ok(dv.getUint32(20, true) > 20);
  }

  // 2h. Raw EXIF orient + real 0 trap sentinel on live-memory OOB pointer!
  {
    new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
    assert.equal(e.amm_wasm_exif_orient(inPtr, BigInt(jpegOri6.length)), 6n);
    assert.equal(e.amm_wasm_exif_orient(0, 16n), BigInt(-AMM_ERR_INVALID_ARG));
    // OOB live pointer (> memory.size * 65536, <= UINT32_MAX) triggers real export-c 0 trap sentinel!
    assert.equal(
      e.amm_wasm_exif_orient(0x7fffffff, 16n),
      0n,
      'live-memory OOB pointer must return 0 trap sentinel',
    );
  }
}

// =========================================================================
// 3. JS Bridge (AlienMediaWasm) tests: Decode-only vs Full, EXIF, NV21,
//    memory.grow view reacquisition, 20-call soak, trap-sentinel discard!
// =========================================================================
{
  const decSdk = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  assert.equal(decSdk.profileLevel, 0);

  // Decode-only rejects encode & cameraGrade with AMM_ERR_PROFILE_DISABLED (7).
  assert.throws(
    () => decSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  assert.throws(
    () => decSdk.cameraGrade(new Uint8Array(64), 4, 4, 4, 4, 4, 4, 0, 1),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );

  // EXIF orientation 6 & autoOrient true vs false
  assert.equal(decSdk.exifOrientation(jpegOri6), 6);
  const dAuto = decSdk.decode(jpegOri6, { autoOrient: true });
  assert.equal(dAuto.width, H);
  assert.equal(dAuto.height, W);
  assert.equal(dAuto.orientation, 6);
  assert.equal(dAuto.orientationApplied, true);

  const dRaw = decSdk.decode(jpegOri6, { autoOrient: false });
  assert.equal(dRaw.width, W);
  assert.equal(dRaw.height, H);
  assert.equal(dRaw.orientation, 6);
  assert.equal(dRaw.orientationApplied, false);

  // Round-trip lossless PNG & WebP-LL pixel equality
  const decPng = decSdk.decode(pngFixture);
  assert.equal(decPng.width, W);
  assert.equal(decPng.height, H);
  assert.deepEqual(decPng.pixels, rgbaPixels);

  const decWebpLl = decSdk.decode(webpLlFixture);
  assert.equal(decWebpLl.width, W);
  assert.equal(decWebpLl.height, H);
  assert.deepEqual(decWebpLl.pixels, rgbaPixels);

  // Decode VP8 lossy WebP
  const decVp8 = decSdk.decode(webpVp8Fixture);
  assert.equal(decVp8.width, W);
  assert.equal(decVp8.height, H);
  assert.equal(decVp8.pixels.length, W * H * 4);

  // Memory grow view reacquisition: force memory.grow on live instance and decode again!
  const memBefore = decSdk.memoryByteLength;
  decSdk._exports.memory.grow(4);
  assert.ok(decSdk.memoryByteLength > memBefore);
  const decAfterGrow = decSdk.decode(pngFixture);
  assert.deepEqual(decAfterGrow.pixels, rgbaPixels);

  // 20-call same-instance soak test
  for (let i = 0; i < 20; i++) {
    const r = decSdk.decode(i % 2 === 0 ? pngFixture : webpLlFixture);
    assert.equal(r.width, W);
    assert.equal(r.height, H);
    assert.equal(r.pixels[0], rgbaPixels[0]);
  }

  // Dispose -> subsequent calls throw AMM_ERR_SHUTDOWN (9)
  decSdk.dispose();
  assert.equal(decSdk.disposed, true);
  assert.throws(
    () => decSdk.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_SHUTDOWN,
  );
}

// 3b. Full profile NV21 camera grading + 20-call encode/decode soak + 0 trap sentinel discard
{
  const nvW = 16;
  const nvH = 16;
  const nv21 = new Uint8Array(nvW * nvH + (nvW * nvH) / 2);
  nv21.fill(128);
  const graded = fullSdk.cameraGrade(nv21, nvW, nvH, nvW, nvW, 8, 8, 1, 42);
  assert.equal(graded.length, 8 * 8 * 4);

  // 20-call near-cap encode+decode soak on same full instance
  const sw = 128;
  const sh = 128;
  const bigRgb = new Uint8Array(sw * sh * 3);
  for (let i = 0; i < bigRgb.length; i++) bigRgb[i] = (i * 7) & 0xff;
  for (let i = 0; i < 20; i++) {
    const fmt = i % 3 === 0 ? AMM_FMT_JPEG : (i % 3 === 1 ? AMM_FMT_PNG : AMM_FMT_WEBP_LL);
    const enc = fullSdk.encode(bigRgb, sw, sh, AMM_PIX_RGB8, fmt, 75);
    const dec = fullSdk.decode(enc);
    assert.equal(dec.width, sw);
    assert.equal(dec.height, sh);
  }

  // Test 0 trap sentinel poisoning & instance discard via wrapped export returning 0n
  const trapSdk1 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  const origExif = trapSdk1._exports.amm_wasm_exif_orient;
  trapSdk1._exports = { ...trapSdk1._exports, amm_wasm_exif_orient: () => 0n };
  assert.throws(
    () => trapSdk1.exifOrientation(jpegOri6),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk1.trapped, true);
  assert.equal(trapSdk1.disposed, true);
  assert.throws(
    () => trapSdk1.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.ok(typeof origExif === 'function');

  // Test WebAssembly.RuntimeError poisoning & instance discard
  const trapSdk2 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  trapSdk2._exports = {
    ...trapSdk2._exports,
    amm_wasm_decode: () => {
      throw new WebAssembly.RuntimeError('unreachable');
    },
  };
  assert.throws(
    () => trapSdk2.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk2.trapped, true);
  assert.equal(trapSdk2.disposed, true);

  fullSdk.dispose();
}

// Verify frozen error-code constants 0..9
assert.deepEqual(
  [
    AMM_OK,
    AMM_ERR_INVALID_ARG,
    AMM_ERR_UNSUPPORTED_FORMAT,
    AMM_ERR_LIMIT_EXCEEDED,
    AMM_ERR_CORRUPT_INPUT,
    AMM_ERR_OOM,
    AMM_ERR_ENCODE_FAILED,
    AMM_ERR_PROFILE_DISABLED,
    AMM_ERR_TRAPPED,
    AMM_ERR_SHUTDOWN,
  ],
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
);

console.log('AMM_WEB_SDK_ALL_OK');
