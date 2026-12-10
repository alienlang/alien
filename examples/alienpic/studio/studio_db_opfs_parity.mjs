// examples/alienpic/studio/studio_db_opfs_parity.mjs -- Opt-in AlienPic Studio v10
// Cross-language Native C11 vs Web OPFS SDK CRC32C & ADMF wire-byte parity plus
// JS ADMQ/ADMR codec round-trip, integer-bound, and 1-bit tamper verification.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const codecPath = process.argv[2];
const nativeOutPath = process.argv[3];
assert.ok(codecPath, "usage: node studio_db_opfs_parity.mjs <admp_codec.mjs> [native_out.txt]");

const codec = await import(pathToFileURL(path.resolve(codecPath)).href);
const te = new TextEncoder();
const hex8 = (u) => (u >>> 0).toString(16).padStart(8, "0");
const toHex = (u8) => Array.from(u8, (b) => b.toString(16).padStart(2, "0")).join("");

// 1. Castagnoli CRC32C fixed expected vectors (+ cross-language check when native_out.txt is provided).
const rfcWeb = hex8(codec.crc32c(te.encode("123456789")));
assert.equal(rfcWeb, "e3069283", "Web OPFS SDK RFC 3720 CRC32C");
const apWeb = hex8(codec.crc32c(te.encode("alienpic:mars:photo_1:olympus_mons")));
assert.equal(apWeb, "cb3e393e", "Web OPFS SDK AlienPic photo caption CRC32C");

// 2. ADMQ / ADMR v1 binary wire round-trip + 1-bit CRC tamper rejection on BOTH ADMQ and ADMR.
const reqPayload = ["alienpic_photos", "feed_search", 10n, ["mars", "olympus"], te.encode("crc")];
const rawReq = codec.admqEncode(codec.OP.INSPECT, reqPayload);
const decReq = codec.admqDecode(rawReq);
assert.equal(decReq.code, codec.OP.INSPECT, "ADMQ op round-trip");
assert.deepEqual(decReq.body, reqPayload, "ADMQ payload round-trip");

const reqBad = new Uint8Array(rawReq);
reqBad[reqBad.length - 1] ^= 0x01;
assert.throws(() => codec.admqDecode(reqBad), "ADMQ 1-bit CRC tamper must fail closed");

const respPayload = [true, 42n, 1n, "olympus_mons"];
const rawResp = codec.admrEncode(codec.STATUS.OK, respPayload);
const decResp = codec.admrDecode(rawResp);
assert.equal(decResp.code, codec.STATUS.OK, "ADMR status round-trip");
assert.deepEqual(decResp.body, respPayload, "ADMR payload round-trip");

const respBad = new Uint8Array(rawResp);
respBad[respBad.length - 1] ^= 0x01;
assert.throws(() => codec.admrDecode(respBad), "ADMR 1-bit CRC tamper must fail closed");

// 3. Strict BigInt I61/U60 bounds (both edges + wire-path enforcement) & DB name guards.
assert.equal(codec.isI61(codec.I61_MIN), true);
assert.equal(codec.isI61(codec.I61_MIN - 1n), false);
assert.equal(codec.isI61(codec.I61_MAX), true);
assert.equal(codec.isI61(codec.I61_MAX + 1n), false);
assert.equal(codec.isU60(0n), true);
assert.equal(codec.isU60(codec.U60_MAX), true);
assert.equal(codec.isU60(-1n), false);
assert.equal(codec.isU60(codec.U60_MAX + 1n), false);
assert.throws(() => codec.admqEncode(codec.OP.INSPECT, [codec.I61_MAX + 1n]), "wire path must reject > I61_MAX");
assert.throws(() => codec.admqEncode(codec.OP.INSPECT, [codec.I61_MIN - 1n]), "wire path must reject < I61_MIN");
assert.equal(codec.isValidDbName("alienpic_photos"), true);
assert.equal(codec.isValidDbName("alienpic.photos"), false);
assert.equal(codec.isValidDbName("../escape"), false);
assert.equal(codec.isValidDbName("a".repeat(121)), false);
const encName = codec.encodeDbName("alienpic_photos-v10");
assert.equal(codec.isValidEncodedName(encName), true);

// 4. Canonical ADMF (.write-failed) wire-byte parity + round-trip + 1-bit tamper rejection.
const ed = "0123456789abcdef";
const admfBytes = codec.admfEncode({ bootKnown: true, bootId: "boot-studio-v10", edId: ed, encName });
const admfDec = codec.admfDecode(admfBytes, ed, encName);
assert.ok(admfDec && admfDec.bootKnown === true && admfDec.bootId === "boot-studio-v10", "ADMF round-trip");
const admfBad = new Uint8Array(admfBytes);
admfBad[admfBad.length - 1] ^= 0x01;
assert.equal(codec.admfDecode(admfBad, ed, encName), null, "ADMF 1-bit CRC tamper must fail closed");

let mode = "JS-codec-only";
if (nativeOutPath !== undefined) {
  assert.ok(nativeOutPath.length > 0, "native_out.txt path must be non-empty when supplied");
  /* Fail closed if caller requested cross-language parity with a missing native fixture. */
  const nativeTxt = fs.readFileSync(nativeOutPath, "utf8");
  const mRfc = nativeTxt.match(/CRC32C_RFC=([0-9a-f]{8})/);
  const mAp = nativeTxt.match(/CRC32C_AP=([0-9a-f]{8})/);
  const mAdmf = nativeTxt.match(/ADMF_HEX=([0-9a-f]+)/);
  assert.ok(mRfc && mAp && mAdmf, `missing native CRC32C/ADMF fixtures in ${nativeOutPath}`);
  assert.equal(rfcWeb, mRfc[1], "Native C11 == Web OPFS SDK RFC 3720 CRC32C");
  assert.equal(apWeb, mAp[1], "Native C11 == Web OPFS SDK AlienPic caption CRC32C");
  assert.equal(toHex(admfBytes), mAdmf[1], "Native C11 == Web OPFS SDK exact ADMF wire bytes");
  mode = "Native-C11==Web-OPFS (CRC32C + exact ADMF wire bytes)";
}

console.log(`[PASS] studio db_mobile v10 (${mode} + JS ADMQ/ADMR/ADMF round-trip, I61 wire bounds, U60 range guards & tamper): CRC32C=${apWeb}`);
