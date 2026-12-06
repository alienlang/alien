import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const dir = process.argv[2];
const action = process.argv[3];

function parseBundle(txt) {
  const certs = [];
  const re = /-----BEGIN CERTIFICATE-----[\s\S]*?-----END CERTIFICATE-----/g;
  let m;
  while ((m = re.exec(txt)) !== null) {
    certs.push(new crypto.X509Certificate(m[0]));
  }
  return certs;
}

function loadCert(p) {
  return new crypto.X509Certificate(fs.readFileSync(p));
}

function benchChain(leaf, inter, root, nowMs, reps) {
  let ok = 0;
  for (let i = 0; i < reps; i++) {
    if (!leaf.checkHost('api.example.com')) throw new Error('host check failed');
    if (nowMs < Date.parse(leaf.validFrom) || nowMs > Date.parse(leaf.validTo)) throw new Error('leaf expired');
    if (nowMs < Date.parse(inter.validFrom) || nowMs > Date.parse(inter.validTo)) throw new Error('inter expired');
    if (nowMs < Date.parse(root.validFrom) || nowMs > Date.parse(root.validTo)) throw new Error('root expired');
    if (!inter.ca || !root.ca) throw new Error('not ca');
    if (!leaf.verify(inter.publicKey)) throw new Error('leaf sig failed');
    if (!inter.verify(root.publicKey)) throw new Error('inter sig failed');
    ok++;
  }
  return ok;
}

const bundleTxt = fs.readFileSync(path.join(dir, 'ca-bundle.crt'), 'utf8');
const nowUnix = Number(fs.readFileSync(path.join(dir, 'now.txt'), 'utf8').trim());
const nowMs = nowUnix * 1000;

const edR = loadCert(path.join(dir, 'ed_root.pem'));
const edI = loadCert(path.join(dir, 'ed_inter.pem'));
const edL = loadCert(path.join(dir, 'ed_leaf.pem'));
const ecR = loadCert(path.join(dir, 'ec_root.pem'));
const ecI = loadCert(path.join(dir, 'ec_inter.pem'));
const ecL = loadCert(path.join(dir, 'ec_leaf.pem'));
const rsR = loadCert(path.join(dir, 'rsa_root.pem'));
const rsI = loadCert(path.join(dir, 'rsa_inter.pem'));
const rsL = loadCert(path.join(dir, 'rsa_leaf.pem'));

if (action === 'verify') {
  const cs = parseBundle(bundleTxt);
  let out = '';
  for (const c of cs) {
    const fp = c.fingerprint256.replace(/:/g, '').toLowerCase();
    const nb = Math.floor(Date.parse(c.validFrom) / 1000);
    const na = Math.floor(Date.parse(c.validTo) / 1000);
    out += `${fp} ${nb} ${na} ${c.ca ? 1 : 0}\n`;
  }
  const cEd = benchChain(edL, edI, edR, nowMs, 10);
  const cEc = benchChain(ecL, ecI, ecR, nowMs, 10);
  const cRs = benchChain(rsL, rsI, rsR, nowMs, 10);
  out += `ed=${cEd} ec=${cEc} rsa=${cRs}\n`;
  fs.writeFileSync(path.join(dir, 'node.verify'), out);
  process.exit(0);
}

const t0 = process.hrtime.bigint();
for (let i = 0; i < 20; i++) {
  parseBundle(bundleTxt);
}
const t1 = process.hrtime.bigint();
const cEd = benchChain(edL, edI, edR, nowMs, 1000);
const t2 = process.hrtime.bigint();
const cEc = benchChain(ecL, ecI, ecR, nowMs, 1000);
const t3 = process.hrtime.bigint();
const cRs = benchChain(rsL, rsI, rsR, nowMs, 1000);
const t4 = process.hrtime.bigint();
if (cEd !== 1000 || cEc !== 1000 || cRs !== 1000) process.exit(1);

const msB = Number(t1 - t0) / 20e6;
const msEd = Number(t2 - t1) / 1e6;
const msEc = Number(t3 - t2) / 1e6;
const msRs = Number(t4 - t3) / 1e6;
console.log(`${msB.toFixed(6)} ${msEd.toFixed(6)} ${msEc.toFixed(6)} ${msRs.toFixed(6)}`);
