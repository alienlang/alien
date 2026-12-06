// bench/crypto_proto/baseline.mjs -- Node.js built-in node:crypto (OpenSSL) baseline
// for Argon2id (64 MiB p=1/p=4), Noise_XX_25519_ChaChaPoly_SHA256, and age v1 X25519.
import crypto from "node:crypto";
import { performance } from "node:perf_hooks";

const X25519_PKCS8 = Buffer.from("302e020100300506032b656e04220420", "hex");
const X25519_SPKI = Buffer.from("302a300506032b656e032100", "hex");

function x25519PrivKey(b) {
  return crypto.createPrivateKey({ key: Buffer.concat([X25519_PKCS8, b]), format: "der", type: "pkcs8" });
}
function x25519PubKey(b) {
  return crypto.createPublicKey({ key: Buffer.concat([X25519_SPKI, b]), format: "der", type: "spki" });
}
function x25519Base(privBuf) {
  const der = crypto.createPublicKey(x25519PrivKey(privBuf)).export({ format: "der", type: "spki" });
  return der.subarray(der.length - 32);
}
function x25519DH(privKey, pubBuf) {
  return crypto.diffieHellman({ privateKey: privKey, publicKey: x25519PubKey(pubBuf) });
}
function aeadSeal(key, nonce, ad, pt) {
  const c = crypto.createCipheriv("chacha20-poly1305", key, nonce, { authTagLength: 16 });
  if (ad.length) c.setAAD(ad);
  const ct = Buffer.concat([c.update(pt), c.final()]);
  return Buffer.concat([ct, c.getAuthTag()]);
}
function aeadOpen(key, nonce, ad, ctTag) {
  const ct = ctTag.subarray(0, ctTag.length - 16);
  const tag = ctTag.subarray(ctTag.length - 16);
  const d = crypto.createDecipheriv("chacha20-poly1305", key, nonce, { authTagLength: 16 });
  d.setAuthTag(tag);
  if (ad.length) d.setAAD(ad);
  return Buffer.concat([d.update(ct), d.final()]);
}
function sha256(d) { return crypto.createHash("sha256").update(d).digest(); }
function hmac256(k, d) { return crypto.createHmac("sha256", k).update(d).digest(); }
function noiseNonce(n) { const b = Buffer.alloc(12); b.writeBigUInt64LE(n, 4); return b; }
function noiseHKDF2(ck, ikm) {
  const tk = hmac256(ck, ikm);
  const o1 = hmac256(tk, Buffer.from([1]));
  const o2 = hmac256(tk, Buffer.concat([o1, Buffer.from([2])]));
  return [o1, o2];
}
function noiseXX(isPr, isPu, rsPr, rsPu, ieBuf, reBuf) {
  const proto = Buffer.from("Noise_XX_25519_ChaChaPoly_SHA256");
  const mk = () => {
    let h = proto, ck = proto, k = null, n = 0n;
    const mixHash = (d) => { h = sha256(Buffer.concat([h, d])); };
    const mixKey = (ikm) => { [ck, k] = noiseHKDF2(ck, ikm); n = 0n; };
    const encHash = (pt) => { const ct = k ? aeadSeal(k, noiseNonce(n++), h, pt) : pt; mixHash(ct); return ct; };
    const decHash = (ct) => { const pt = k ? aeadOpen(k, noiseNonce(n++), h, ct) : ct; mixHash(ct); return pt; };
    mixHash(Buffer.from("bench"));
    return { mixHash, mixKey, encHash, decHash, ck: () => ck, h: () => h };
  };
  const I = mk(), R = mk();
  const ieK = x25519PrivKey(ieBuf), iePu = x25519Base(ieBuf);
  I.mixHash(iePu); const m0p = I.encHash(Buffer.alloc(0));
  R.mixHash(iePu); R.decHash(m0p);
  const reK = x25519PrivKey(reBuf), rePu = x25519Base(reBuf);
  R.mixHash(rePu); R.mixKey(x25519DH(reK, iePu));
  const s1 = R.encHash(rsPu); R.mixKey(x25519DH(rsPr, iePu)); const p1 = R.encHash(Buffer.alloc(0));
  I.mixHash(rePu); I.mixKey(x25519DH(ieK, rePu));
  const rrs = I.decHash(s1); I.mixKey(x25519DH(ieK, rrs)); I.decHash(p1);
  const s2 = I.encHash(isPu); I.mixKey(x25519DH(isPr, rePu)); const p2 = I.encHash(Buffer.alloc(0));
  const ris = R.decHash(s2); R.mixKey(x25519DH(reK, ris)); R.decHash(p2);
  const [iK] = noiseHKDF2(I.ck(), Buffer.alloc(0));
  const [rK] = noiseHKDF2(R.ck(), Buffer.alloc(0));
  return { iSend: { k: iK, n: 0n }, rRecv: { k: rK, n: 0n }, h: R.h() };
}

const b64np = (b) => b.toString("base64").replace(/=+$/, "");
function ageEncrypt(recPub, pt, fk, ephBuf, pnonce) {
  const ephK = x25519PrivKey(ephBuf), ephPub = x25519Base(ephBuf);
  const sh = x25519DH(ephK, recPub);
  const wk = Buffer.from(crypto.hkdfSync("sha256", sh, Buffer.concat([ephPub, recPub]), Buffer.from("age-encryption.org/v1/X25519"), 32));
  const wrapped = aeadSeal(wk, Buffer.alloc(12), Buffer.alloc(0), fk);
  const noMac = `age-encryption.org/v1\n-> X25519 ${b64np(ephPub)}\n${b64np(wrapped)}\n---`;
  const mk = Buffer.from(crypto.hkdfSync("sha256", fk, Buffer.alloc(0), Buffer.from("header"), 32));
  const mac = hmac256(mk, Buffer.from(noMac));
  const hdr = Buffer.from(`${noMac} ${b64np(mac)}\n`);
  const pk = Buffer.from(crypto.hkdfSync("sha256", fk, pnonce, Buffer.from("payload"), 32));
  const parts = [hdr, pnonce];
  let off = 0, ctr = 0n;
  while (true) {
    const end = Math.min(off + 65536, pt.length);
    const fin = end === pt.length;
    const nn = Buffer.alloc(12); nn.writeBigUInt64BE(ctr, 3); nn[11] = fin ? 1 : 0;
    parts.push(aeadSeal(pk, nn, Buffer.alloc(0), pt.subarray(off, end)));
    if (fin) break;
    off = end; ctr++;
  }
  return Buffer.concat(parts);
}
function ageDecrypt(idK, idPub, ct) {
  const head = ct.subarray(0, 256).toString("latin1").split("\n");
  const ephPub = Buffer.from(head[1].slice(10), "base64");
  const wrapped = Buffer.from(head[2], "base64");
  const mac = Buffer.from(head[3].slice(4), "base64");
  const sh = x25519DH(idK, ephPub);
  const wk = Buffer.from(crypto.hkdfSync("sha256", sh, Buffer.concat([ephPub, idPub]), Buffer.from("age-encryption.org/v1/X25519"), 32));
  const fk = aeadOpen(wk, Buffer.alloc(12), Buffer.alloc(0), wrapped);
  const noMacLen = head[0].length + 1 + head[1].length + 1 + head[2].length + 1 + 3;
  const mk = Buffer.from(crypto.hkdfSync("sha256", fk, Buffer.alloc(0), Buffer.from("header"), 32));
  const emac = hmac256(mk, ct.subarray(0, noMacLen));
  if (!crypto.timingSafeEqual(mac, emac)) throw new Error("mac failed");
  let pos = head[0].length + 1 + head[1].length + 1 + head[2].length + 1 + head[3].length + 1;
  const pk = Buffer.from(crypto.hkdfSync("sha256", fk, ct.subarray(pos, pos + 16), Buffer.from("payload"), 32));
  pos += 16;
  const parts = [];
  let ctr = 0n;
  while (pos < ct.length) {
    const rem = ct.length - pos;
    const fin = rem <= 65552;
    const take = fin ? rem : 65552;
    const nn = Buffer.alloc(12); nn.writeBigUInt64BE(ctr, 3); nn[11] = fin ? 1 : 0;
    parts.push(aeadOpen(pk, nn, Buffer.alloc(0), ct.subarray(pos, pos + take)));
    pos += take; ctr++;
  }
  return Buffer.concat(parts);
}

function key32(seed) {
  const b = Buffer.alloc(32);
  for (let i = 0; i < 32; i++) b[i] = (i * 37 + seed) & 255;
  return b;
}
function makePayload10m() {
  const b = Buffer.allocUnsafe(10485760);
  for (let i = 0; i < b.length; i++) b[i] = (i * 131 + 17) & 255;
  return b;
}

const act = process.argv[2] || "verify";
const pwd = Buffer.from("correct horse battery staple");
const salt = Buffer.from("0123456789abcdef");

if (act === "verify") {
  const a1 = crypto.argon2Sync("argon2id", { message: pwd, nonce: salt, memory: 65536, passes: 1, parallelism: 1, tagLength: 32 });
  const a4 = crypto.argon2Sync("argon2id", { message: pwd, nonce: salt, memory: 65536, passes: 1, parallelism: 4, tagLength: 32 });
  const isB = key32(1), rsB = key32(2), ieB = key32(3), reB = key32(4);
  const isK = x25519PrivKey(isB), rsK = x25519PrivKey(rsB);
  const isPu = x25519Base(isB), rsPu = x25519Base(rsB);
  let res;
  for (let i = 0; i < 10; i++) res = noiseXX(isK, isPu, rsK, rsPu, ieB, reB);
  const pt10 = makePayload10m(), chunk = pt10.subarray(0, 65512);
  let lct, lpt;
  for (let i = 0; i < 160; i++) {
    lct = aeadSeal(res.iSend.k, noiseNonce(res.iSend.n++), Buffer.alloc(0), chunk);
    lpt = aeadOpen(res.rRecv.k, noiseNonce(res.rRecv.n++), Buffer.alloc(0), lct);
  }
  const nth = sha256(Buffer.concat([lct, lpt]));
  const ap = key32(10), ae = key32(11), afk = key32(12).subarray(0, 16), an = key32(13).subarray(0, 16);
  const apK = x25519PrivKey(ap), apu = x25519Base(ap);
  const actB = ageEncrypt(apu, pt10, afk, ae, an);
  const aptB = ageDecrypt(apK, apu, actB);
  console.log(`argon2_p1=${a1.toString("hex")}`);
  console.log(`argon2_p4=${a4.toString("hex")}`);
  console.log(`noise_hs=${res.h.toString("hex")}`);
  console.log(`noise_tr=${nth.toString("hex")}`);
  console.log(`age_enc=${sha256(actB).toString("hex")}`);
  console.log(`age_dec=${sha256(aptB).toString("hex")}`);
} else if (act === "argon2_p1" || act === "argon2_p4") {
  const p = act === "argon2_p4" ? 4 : 1;
  const t0 = performance.now();
  crypto.argon2Sync("argon2id", { message: pwd, nonce: salt, memory: 65536, passes: 1, parallelism: p, tagLength: 32 });
  console.log((performance.now() - t0).toFixed(3));
} else if (act === "noise_hs") {
  const isB = key32(1), rsB = key32(2), ieB = key32(3), reB = key32(4);
  const isK = x25519PrivKey(isB), rsK = x25519PrivKey(rsB);
  const isPu = x25519Base(isB), rsPu = x25519Base(rsB);
  const t0 = performance.now();
  for (let i = 0; i < 1000; i++) noiseXX(isK, isPu, rsK, rsPu, ieB, reB);
  console.log((performance.now() - t0).toFixed(3));
} else if (act === "noise_tr") {
  const isB = key32(1), rsB = key32(2), ieB = key32(3), reB = key32(4);
  const res = noiseXX(x25519PrivKey(isB), x25519Base(isB), x25519PrivKey(rsB), x25519Base(rsB), ieB, reB);
  const chunk = makePayload10m().subarray(0, 65512);
  const t0 = performance.now();
  for (let i = 0; i < 160; i++) {
    const ct = aeadSeal(res.iSend.k, noiseNonce(res.iSend.n++), Buffer.alloc(0), chunk);
    aeadOpen(res.rRecv.k, noiseNonce(res.rRecv.n++), Buffer.alloc(0), ct);
  }
  console.log((performance.now() - t0).toFixed(3));
} else if (act === "age_enc" || act === "age_dec") {
  const ap = key32(10), ae = key32(11), afk = key32(12).subarray(0, 16), an = key32(13).subarray(0, 16);
  const apK = x25519PrivKey(ap), apu = x25519Base(ap);
  const pt10 = makePayload10m();
  if (act === "age_enc") {
    const t0 = performance.now();
    ageEncrypt(apu, pt10, afk, ae, an);
    console.log((performance.now() - t0).toFixed(3));
  } else {
    const ct = ageEncrypt(apu, pt10, afk, ae, an);
    const t0 = performance.now();
    ageDecrypt(apK, apu, ct);
    console.log((performance.now() - t0).toFixed(3));
  }
}
