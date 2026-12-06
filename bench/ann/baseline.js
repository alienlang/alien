// bench/ann/baseline.js -- Node V8 ANN benchmark baseline (HNSW, PQ-16 ADC, Exact 1c/8c).
"use strict";
const fs = require("fs");
const path = require("path");
const { Worker, isMainThread, parentPort, workerData } = require("worker_threads");

function mix32(h, x) {
  return Math.imul((h ^ (x >>> 0)) >>> 0, 16777619) >>> 0;
}

function readU32(buf, off) {
  return buf.readUInt32LE(off);
}

function readF32s(buf, off, n) {
  const ab = buf.buffer.slice(buf.byteOffset + off, buf.byteOffset + off + n * 4);
  return new Float32Array(ab);
}

function readF64s(buf, off, n) {
  const ab = buf.buffer.slice(buf.byteOffset + off, buf.byteOffset + off + n * 8);
  return new Float64Array(ab);
}

function dotF32(a, ao, b, bo, dim) {
  let s0 = 0.0, s1 = 0.0, s2 = 0.0, s3 = 0.0;
  let j = 0;
  for (; j + 3 < dim; j += 4) {
    s0 += a[ao + j] * b[bo + j];
    s1 += a[ao + j + 1] * b[bo + j + 1];
    s2 += a[ao + j + 2] * b[bo + j + 2];
    s3 += a[ao + j + 3] * b[bo + j + 3];
  }
  let s = (s0 + s1) + (s2 + s3);
  for (; j < dim; j++) s += a[ao + j] * b[bo + j];
  return s;
}

function l2ExactF64(a, ao, b, bo, dim) {
  let s = 0.0;
  for (let j = 0; j < dim; j++) {
    const d = a[ao + j] - b[bo + j];
    s += d * d;
  }
  return s;
}

function better(ka, ia, kb, ib) {
  return ka < kb || (ka === kb && ia < ib);
}

function maxPush(hk, hi, len, cap, k, id) {
  if (len < cap) {
    let i = len++;
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (better(hk[p], hi[p], k, id)) {
        hk[i] = hk[p]; hi[i] = hi[p]; i = p;
      } else break;
    }
    hk[i] = k; hi[i] = id;
    return len;
  }
  if (better(k, id, hk[0], hi[0])) {
    let i = 0;
    for (;;) {
      const l = (i << 1) + 1;
      if (l >= cap) break;
      const c = (l + 1 < cap && better(hk[l], hi[l], hk[l + 1], hi[l + 1])) ? l + 1 : l;
      if (better(k, id, hk[c], hi[c])) {
        hk[i] = hk[c]; hi[i] = hi[c]; i = c;
      } else break;
    }
    hk[i] = k; hi[i] = id;
  }
  return len;
}

function minPush(hk, hi, len, cap, k, id) {
  if (len >= cap) return len;
  let i = len++;
  while (i > 0) {
    const p = (i - 1) >> 1;
    if (better(k, id, hk[p], hi[p])) {
      hk[i] = hk[p]; hi[i] = hi[p]; i = p;
    } else break;
  }
  hk[i] = k; hi[i] = id;
  return len;
}

function minPop(hk, hi, len) {
  const topK = hk[0], topI = hi[0];
  const n = len - 1;
  if (n > 0) {
    const k = hk[n], id = hi[n];
    let i = 0;
    for (;;) {
      const l = (i << 1) + 1;
      if (l >= n) break;
      const c = (l + 1 < n && better(hk[l + 1], hi[l + 1], hk[l], hi[l])) ? l + 1 : l;
      if (better(hk[c], hi[c], k, id)) {
        hk[i] = hk[c]; hi[i] = hi[c]; i = c;
      } else break;
    }
    hk[i] = k; hi[i] = id;
  }
  return [topK, topI, n];
}

function sortPairs(hk, hi, n) {
  for (let i = 1; i < n; i++) {
    const k = hk[i], id = hi[i];
    let j = i - 1;
    while (j >= 0 && better(k, id, hk[j], hi[j])) {
      hk[j + 1] = hk[j]; hi[j + 1] = hi[j]; j--;
    }
    hk[j + 1] = k; hi[j + 1] = id;
  }
}

function runHnsw(dir) {
  const braw = fs.readFileSync(path.join(dir, "base10k.bin"));
  const qraw = fs.readFileSync(path.join(dir, "q1k.bin"));
  const traw = fs.readFileSync(path.join(dir, "truth1k.bin"));
  const n = readU32(braw, 0), dim = readU32(braw, 4);
  const nq = readU32(qraw, 0), k = readU32(traw, 4);
  const vecs = readF32s(braw, 8, n * dim);
  const qs = readF32s(qraw, 8, nq * dim);
  const truth = new Int32Array(traw.buffer.slice(traw.byteOffset + 8, traw.byteOffset + 8 + nq * k * 4));

  const M = 16, M0 = 32, efC = 128, efS = 64, b0 = M0 + 1, bu = M + 1;
  const t0 = process.hrtime.bigint();
  const norms = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    let s = 0.0;
    const o = i * dim;
    for (let j = 0; j < dim; j++) s += vecs[o + j] * vecs[o + j];
    norms[i] = s;
  }
  let st = 42n;
  const MASK = (1n << 60n) - 1n;
  function rngUnit() {
    st = (st + 704602925438635313n) & MASK;
    let z = ((st ^ (st >> 30n)) * 692096980949156205n) & MASK;
    z = ((z ^ (z >> 27n)) * 965449036638838211n) & MASK;
    z = (z ^ (z >> 31n)) & MASK;
    return (Number(z & 4503599627370495n) + 1.0) / 4503599627370496.0;
  }
  const ml = 1.0 / Math.log(M);
  const levels = new Int32Array(n);
  const upOff = new Int32Array(n);
  let upTot = 0;
  for (let i = 0; i < n; i++) {
    const lv = Math.min(64, Math.floor(-Math.log(rngUnit()) * ml));
    levels[i] = lv;
    if (lv > 0) { upOff[i] = upTot; upTot += lv; } else upOff[i] = -1;
  }
  const graph = new Int32Array(n * b0 + upTot * bu);
  const vis = new Int32Array(n);
  let gen = 0;
  const ck = new Float64Array(efC * 4), ci = new Int32Array(efC * 4);
  const rk = new Float64Array(efC), ri = new Int32Array(efC);
  const pk = new Float64Array(M0 + 2), pi = new Int32Array(M0 + 2);
  const sel = new Int32Array(M0 + 1);

  function blkOff(u, layer) {
    return layer === 0 ? u * b0 : n * b0 + (upOff[u] + layer - 1) * bu;
  }
  function distQ(q, qo, qn2, id) {
    const dot = dotF32(q, qo, vecs, id * dim, dim);
    const d = qn2 + norms[id] - 2.0 * dot;
    return d < 0.0 ? 0.0 : d;
  }
  function searchLayer(q, qo, qn2, ep, ef, layer) {
    gen++;
    let clen = 0, rlen = 0;
    const ccap = ef * 4;
    vis[ep] = gen;
    const d0 = distQ(q, qo, qn2, ep);
    clen = minPush(ck, ci, clen, ccap, d0, ep);
    rlen = maxPush(rk, ri, rlen, ef, d0, ep);
    while (clen > 0) {
      const [curK, curI, ncl] = minPop(ck, ci, clen);
      clen = ncl;
      if (rlen >= ef && curK > rk[0]) break;
      const bo = blkOff(curI, layer);
      const cnt = graph[bo];
      for (let i = 0; i < cnt; i++) {
        const nb = graph[bo + 1 + i];
        if (vis[nb] === gen) continue;
        vis[nb] = gen;
        const d = distQ(q, qo, qn2, nb);
        if (rlen < ef || d < rk[0]) {
          clen = minPush(ck, ci, clen, ccap, d, nb);
          rlen = maxPush(rk, ri, rlen, ef, d, nb);
        }
      }
    }
    sortPairs(rk, ri, rlen);
    return rlen;
  }
  function selectHeur(hk, hi, ncand, maxM) {
    let nsel = 0;
    for (let i = 0; i < ncand && nsel < maxM; i++) {
      const e = hi[i], dq = hk[i], eo = e * dim, ne = norms[e];
      let ok = true;
      for (let j = 0; j < nsel; j++) {
        if (distQ(vecs, eo, ne, sel[j]) < dq) { ok = false; break; }
      }
      if (ok) sel[nsel++] = e;
    }
    return nsel;
  }

  let ep = 0, maxl = levels[0];
  for (let u = 1; u < n; u++) {
    const uo = u * dim, nu = norms[u];
    let cur = ep, cd = distQ(vecs, uo, nu, cur);
    const ul = levels[u];
    for (let l = maxl; l > ul; l--) {
      for (;;) {
        let moved = false;
        const bo = blkOff(cur, l), cnt = graph[bo];
        for (let i = 0; i < cnt; i++) {
          const nb = graph[bo + 1 + i];
          const d = distQ(vecs, uo, nu, nb);
          if (d < cd) { cd = d; cur = nb; moved = true; }
        }
        if (!moved) break;
      }
    }
    const top = Math.min(ul, maxl);
    for (let l = top; l >= 0; l--) {
      const nr = searchLayer(vecs, uo, nu, cur, efC, l);
      if (nr > 0) cur = ri[0];
      const nsel = selectHeur(rk, ri, nr, M);
      const ubo = blkOff(u, l);
      graph[ubo] = nsel;
      for (let j = 0; j < nsel; j++) graph[ubo + 1 + j] = sel[j];
      const mm = l === 0 ? M0 : M;
      for (let j = 0; j < nsel; j++) {
        const e = graph[ubo + 1 + j];
        const ebo = blkOff(e, l), ce = graph[ebo];
        if (ce < mm) {
          graph[ebo + 1 + ce] = u;
          graph[ebo] = ce + 1;
        } else {
          const eo = e * dim, ne = norms[e];
          pk[0] = distQ(vecs, eo, ne, u); pi[0] = u;
          for (let t = 0; t < ce; t++) {
            const nb = graph[ebo + 1 + t];
            pk[1 + t] = distQ(vecs, eo, ne, nb); pi[1 + t] = nb;
          }
          sortPairs(pk, pi, ce + 1);
          const ke = selectHeur(pk, pi, ce + 1, mm);
          graph[ebo] = ke;
          for (let t = 0; t < ke; t++) graph[ebo + 1 + t] = sel[t];
        }
      }
    }
    if (ul > maxl) { maxl = ul; ep = u; }
  }
  const t1 = process.hrtime.bigint();

  let hitsOk = 0, chk = 2166136261 >>> 0;
  for (let qi = 0; qi < nq; qi++) {
    const qo = qi * dim;
    let qn2 = 0.0;
    for (let j = 0; j < dim; j++) qn2 += qs[qo + j] * qs[qo + j];
    let cur = ep, cd = distQ(qs, qo, qn2, cur);
    for (let l = maxl; l >= 1; l--) {
      for (;;) {
        let moved = false;
        const bo = blkOff(cur, l), cnt = graph[bo];
        for (let i = 0; i < cnt; i++) {
          const nb = graph[bo + 1 + i];
          const d = distQ(qs, qo, qn2, nb);
          if (d < cd) { cd = d; cur = nb; moved = true; }
        }
        if (!moved) break;
      }
    }
    const nr = searchLayer(qs, qo, qn2, cur, efS, 0);
    const topk = Math.min(nr, k);
    const to = qi * k;
    for (let j = 0; j < topk; j++) {
      const id = ri[j];
      chk = mix32(chk, id);
      for (let t = 0; t < k; t++) {
        if (truth[to + t] === id) { hitsOk++; break; }
      }
    }
  }
  const t2 = process.hrtime.bigint();
  const rec = hitsOk / (nq * k);
  if (rec < 0.96) throw new Error(`Node HNSW recall below 0.96: ${rec.toFixed(4)}`);
  console.log(`hnsw ${t1 - t0} ${t2 - t1} ${rec.toFixed(4)} ${chk}`);
}

function runPq(dir) {
  const craw = fs.readFileSync(path.join(dir, "pq50k_cents.bin"));
  const kraw = fs.readFileSync(path.join(dir, "pq50k_codes.bin"));
  const qraw = fs.readFileSync(path.join(dir, "pq50k_q200.bin"));
  const m = readU32(craw, 0), ksub = readU32(craw, 4), dsub = readU32(craw, 8);
  const n = readU32(kraw, 0);
  const nq = readU32(qraw, 0), dim = readU32(qraw, 4);
  const cents = readF64s(craw, 12, m * ksub * dsub);
  const codes = new Uint8Array(kraw.buffer, kraw.byteOffset + 8, n * m);
  const qs = readF32s(qraw, 8, nq * dim);

  const lut = new Float64Array(m * 256);
  const hk = new Float64Array(10), hi = new Int32Array(10);
  let chk = 2166136261 >>> 0;
  const t0 = process.hrtime.bigint();
  for (let qi = 0; qi < nq; qi++) {
    const qo = qi * dim;
    for (let s = 0; s < m; s++) {
      const qso = qo + s * dsub;
      const lbase = s * 256;
      const cbase = s * ksub * dsub;
      for (let c = 0; c < ksub; c++) {
        const co = cbase + c * dsub;
        let acc = 0.0;
        for (let t = 0; t < dsub; t++) {
          const df = qs[qso + t] - cents[co + t];
          acc += df * df;
        }
        lut[lbase + c] = acc;
      }
    }
    let rlen = 0;
    for (let i = 0, o = 0; i < n; i++, o += 16) {
      const s0 = lut[codes[o]] + lut[1024 + codes[o + 4]] + lut[2048 + codes[o + 8]] + lut[3072 + codes[o + 12]];
      const s1 = lut[256 + codes[o + 1]] + lut[1280 + codes[o + 5]] + lut[2304 + codes[o + 9]] + lut[3328 + codes[o + 13]];
      const s2 = lut[512 + codes[o + 2]] + lut[1536 + codes[o + 6]] + lut[2560 + codes[o + 10]] + lut[3584 + codes[o + 14]];
      const s3 = lut[768 + codes[o + 3]] + lut[1792 + codes[o + 7]] + lut[2816 + codes[o + 11]] + lut[3840 + codes[o + 15]];
      const d = (s0 + s1) + (s2 + s3);
      if (rlen < 10 || d < hk[0]) rlen = maxPush(hk, hi, rlen, 10, d, i);
    }
    sortPairs(hk, hi, rlen);
    for (let j = 0; j < rlen; j++) chk = mix32(chk, hi[j]);
  }
  const t1 = process.hrtime.bigint();
  console.log(`pq ${t1 - t0} ${chk}`);
}

function exactSlice(base, norms, qs, n, dim, k, qlo, qhi) {
  const out = new Int32Array((qhi - qlo) * k);
  const hk = new Float64Array(k), hi = new Int32Array(k);
  for (let qi = qlo; qi < qhi; qi++) {
    const qo = qi * dim;
    let rlen = 0;
    for (let i = 0; i < n; i++) {
      const dot = dotF32(qs, qo, base, i * dim, dim);
      const key = norms[i] - 2.0 * dot;
      if (rlen < k || key < hk[0]) rlen = maxPush(hk, hi, rlen, k, key, i);
    }
    for (let j = 0; j < rlen; j++) hk[j] = l2ExactF64(qs, qo, base, hi[j] * dim, dim);
    sortPairs(hk, hi, rlen);
    const dst = (qi - qlo) * k;
    for (let j = 0; j < rlen; j++) out[dst + j] = hi[j];
  }
  return out;
}

async function runExact(dir, threads, label) {
  const braw = fs.readFileSync(path.join(dir, "base10k.bin"));
  const qraw = fs.readFileSync(path.join(dir, "pq50k_q200.bin"));
  const n = readU32(braw, 0), dim = readU32(braw, 4), nq = readU32(qraw, 0);
  const base = readF32s(braw, 8, n * dim);
  const qs = readF32s(qraw, 8, nq * dim);
  const k = 10;

  if (threads <= 1) {
    const t0 = process.hrtime.bigint();
    const norms = new Float64Array(n);
    for (let i = 0; i < n; i++) {
      let s = 0.0; const o = i * dim;
      for (let j = 0; j < dim; j++) s += base[o + j] * base[o + j];
      norms[i] = s;
    }
    const ids = exactSlice(base, norms, qs, n, dim, k, 0, nq);
    const t1 = process.hrtime.bigint();
    let chk = 2166136261 >>> 0;
    for (let i = 0; i < ids.length; i++) chk = mix32(chk, ids[i]);
    console.log(`${label} ${t1 - t0} ${chk}`);
    return;
  }
  const sabBase = new SharedArrayBuffer(base.byteLength);
  new Float32Array(sabBase).set(base);
  const sabQs = new SharedArrayBuffer(qs.byteLength);
  new Float32Array(sabQs).set(qs);
  const sabNorms = new SharedArrayBuffer(n * 8);
  const sabOut = new SharedArrayBuffer(nq * k * 4);
  const t0 = process.hrtime.bigint();
  const norms = new Float64Array(sabNorms);
  for (let i = 0; i < n; i++) {
    let s = 0.0; const o = i * dim;
    for (let j = 0; j < dim; j++) s += base[o + j] * base[o + j];
    norms[i] = s;
  }
  const nt = Math.min(8, threads);
  const workers = [];
  for (let t = 0; t < nt; t++) {
    const qlo = Math.floor((t * nq) / nt), qhi = Math.floor(((t + 1) * nq) / nt);
    workers.push(new Promise((resolve, reject) => {
      const w = new Worker(__filename, {
        workerData: { sabBase, sabNorms, sabQs, sabOut, n, dim, k, qlo, qhi },
      });
      w.on("message", resolve);
      w.on("error", reject);
    }));
  }
  await Promise.all(workers);
  const t1 = process.hrtime.bigint();
  const ids = new Int32Array(sabOut);
  let chk = 2166136261 >>> 0;
  for (let i = 0; i < ids.length; i++) chk = mix32(chk, ids[i]);
  console.log(`${label} ${t1 - t0} ${chk}`);
}

if (!isMainThread) {
  const { sabBase, sabNorms, sabQs, sabOut, n, dim, k, qlo, qhi } = workerData;
  const out = exactSlice(new Float32Array(sabBase), new Float64Array(sabNorms), new Float32Array(sabQs), n, dim, k, qlo, qhi);
  new Int32Array(sabOut, qlo * k * 4, (qhi - qlo) * k).set(out);
  parentPort.postMessage(1);
} else {
  const cmd = process.argv[2], dir = process.argv[3];
  if (!cmd || !dir) process.exit(2);
  if (cmd === "hnsw") runHnsw(dir);
  else if (cmd === "pq") runPq(dir);
  else if (cmd === "exact1c") runExact(dir, 1, "exact1c");
  else if (cmd === "exact8c") runExact(dir, 8, "exact8c");
  else process.exit(2);
}
