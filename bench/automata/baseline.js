'use strict';
// Independent Node/V8 reference arm for the fixed-width automata fixtures.
const fs = require('node:fs');
const path = require('node:path');
const { hrtime } = process;
const HALF = 1 << 20, WIDTH = 8, ALPHABET = 16;
const mix = (h, v) => (Math.imul(h, 65599) + v) >>> 0;

function cursors(freq, end) {
  let sum = 0;
  const cur = new Int32Array(freq.length);
  for (let i = 0; i < freq.length; ++i) {
    cur[i] = end ? sum + freq[i] : sum;
    sum += freq[i];
  }
  return cur;
}

function induce(s, ty, lms, freq) {
  const sa = new Int32Array(s.length).fill(-1);
  let tail = cursors(freq, true);
  for (let i = lms.length - 1; i >= 0; --i) {
    const p = lms[i];
    sa[--tail[s[p]]] = p;
  }
  const head = cursors(freq, false);
  for (let i = 0; i < sa.length; ++i) {
    const p = sa[i] - 1;
    if (p >= 0 && !ty[p]) sa[head[s[p]]++] = p;
  }
  tail = cursors(freq, true);
  for (let i = sa.length - 1; i >= 0; --i) {
    const p = sa[i] - 1;
    if (p >= 0 && ty[p]) sa[--tail[s[p]]] = p;
  }
  return sa;
}

function sameLms(s, ty, a, b) {
  for (let i = 0; ; ++i) {
    if (s[a + i] !== s[b + i] || ty[a + i] !== ty[b + i]) return false;
    if (i && ty[a + i] === 2) return true;
  }
}

function sais(s, alphabet) {
  const n = s.length;
  if (n === 1) return new Int32Array(1);
  const ty = new Uint8Array(n), freq = new Int32Array(alphabet);
  ty[n - 1] = 1;
  for (let i = n - 2; i >= 0; --i) {
    if (s[i] < s[i + 1] || (s[i] === s[i + 1] && ty[i + 1])) ty[i] = 1;
    else if (ty[i + 1]) ty[i + 1] = 2;
  }
  const tmp = new Int32Array(n >>> 1);
  let m = 0;
  for (let i = 0; i < n; ++i) {
    ++freq[s[i]];
    if (ty[i] === 2) tmp[m++] = i;
  }
  const lms = tmp.subarray(0, m), initial = induce(s, ty, lms, freq);
  const names = new Int32Array((n + 1) >>> 1);
  let prev = -1, classes = 0;
  for (let i = 0; i < n; ++i) {
    const p = initial[i];
    if (ty[p] !== 2) continue;
    if (prev < 0 || !sameLms(s, ty, prev, p)) ++classes;
    names[p >>> 1] = classes - 1;
    prev = p;
  }
  const reduced = new Int32Array(m), seed = new Int32Array(m);
  for (let i = 0; i < m; ++i) reduced[i] = names[lms[i] >>> 1];
  if (m === classes) {
    for (let i = 0; i < m; ++i) seed[reduced[i]] = lms[i];
  } else {
    const order = sais(reduced, classes);
    for (let i = 0; i < m; ++i) seed[i] = lms[order[i]];
  }
  return induce(s, ty, seed, freq);
}

function suffixes(s) {
  const seq = new Int32Array(s.length + 1);
  for (let i = 0; i < s.length; ++i) seq[i] = s[i] + 1;
  return sais(seq, 257);
}

function kasai(s, sa) {
  const n = s.length, inv = new Int32Array(n + 1), lcp = new Int32Array(n + 1);
  for (let i = 0; i <= n; ++i) inv[sa[i]] = i;
  for (let i = 0, h = 0; i < n; ++i) {
    const r = inv[i], j = sa[r - 1];
    while (i + h < n && j + h < n && s[i + h] === s[j + h]) ++h;
    lcp[r] = h;
    if (h) --h;
  }
  return lcp;
}

function runSa(s) {
  const t = hrtime.bigint(), order = suffixes(s), lcp = kasai(s, order);
  const dt = hrtime.bigint() - t;
  let h = 0;
  for (let i = 0; i < order.length; ++i) h = mix(mix(h, order[i]), lcp[i]);
  return [h, dt];
}

function buildRank(s) {
  const order = suffixes(s), counts = new Uint32Array(ALPHABET);
  const rank = new Uint32Array(((s.length >>> 5) + 1) * ALPHABET * 2);
  for (let p = 0; p < order.length; ++p) {
    const block = (p >>> 5) * ALPHABET * 2, bit = p & 31;
    if (bit === 0) for (let c = 0; c < ALPHABET; ++c) rank[block + 2 * c] = counts[c];
    if (order[p]) {
      const c = s[order[p] - 1] - 97;
      rank[block + 2 * c + 1] |= 1 << bit;
      ++counts[c];
    }
  }
  return [rank, cursors(counts, false)];
}

function occ(rank, p, c) {
  const off = ((p >>> 5) * ALPHABET + c) * 2;
  let x = rank[off + 1] & ((1 << (p & 31)) - 1);
  x -= (x >>> 1) & 0x55555555;
  x = (x & 0x33333333) + ((x >>> 2) & 0x33333333);
  x = (x + (x >>> 4)) & 0x0f0f0f0f;
  return rank[off] + (Math.imul(x, 0x01010101) >>> 24);
}

function runFm(s, q) {
  const [rank, base] = buildRank(s);
  let h = 0;
  const t = hrtime.bigint();
  for (let i = 0; i < q.length; i += WIDTH) {
    let lo = 0, hi = s.length + 1;
    for (let j = WIDTH - 1; j >= 0 && lo < hi; --j) {
      const c = q[i + j] - 97;
      lo = base[c] + 1 + occ(rank, lo, c);
      hi = base[c] + 1 + occ(rank, hi, c);
    }
    h = mix(h, hi - lo);
  }
  return [h, hrtime.bigint() - t];
}

function acBuild(patterns) {
  const max = patterns.length + 1, dfa = new Int32Array(max * ALPHABET);
  const ids = [], fail = new Int32Array(max), q = new Int32Array(max);
  let nodes = 1;
  for (let i = 0; i < patterns.length; i += WIDTH) {
    let u = 0;
    for (let j = 0; j < WIDTH; ++j) {
      const p = u * ALPHABET + patterns[i + j] - 97;
      if (!dfa[p]) dfa[p] = nodes++;
      u = dfa[p];
    }
    (ids[u] ??= []).push(i / WIDTH);
  }
  for (let i = 0, end = 0; i <= end; ++i) {
    const u = q[i], f = fail[u];
    for (let c = 0; c < ALPHABET; ++c) {
      const cell = u * ALPHABET + c, v = dfa[cell], fallback = dfa[f * ALPHABET + c];
      if (v) {
        fail[v] = u ? fallback : 0;
        q[++end] = v;
      } else dfa[cell] = fallback;
    }
  }
  return [dfa, ids];
}

function runAc(s, keys) {
  const [dfa, ids] = acBuild(keys), hits = [];
  let u = 0;
  const t = hrtime.bigint();
  for (let i = 0; i < s.length; ++i) {
    u = dfa[u * ALPHABET + s[i] - 97];
    const out = ids[u];
    if (out) for (const id of out) hits.push(i + 1 - WIDTH, i + 1, id);
  }
  const dt = hrtime.bigint() - t;
  let h = 0;
  for (const x of hits) h = mix(h, x);
  return [h, dt];
}

function buildTrie(keys) {
  const max = keys.length + 1;
  const jump = new Int32Array(max), id = new Int32Array(max);
  const labels = new Uint8Array(max), depth = new Uint8Array(max);
  let count = 0;
  function add(lo, hi, d) {
    const u = count++;
    depth[u] = d;
    if (d) labels[u] = keys[lo * WIDTH + d - 1];
    id[u] = lo;
    if (d < WIDTH) {
      for (let i = lo; i < hi;) {
        let j = i + 1;
        while (j < hi && keys[i * WIDTH + d] === keys[j * WIDTH + d]) ++j;
        add(i, j, d + 1);
        i = j;
      }
    }
    jump[u] = count;
  }
  add(0, keys.length / WIDTH, 0);
  return { jump, id, labels, depth, count };
}

function fuzzy(tr, q, off, h, eq, pos, neg, score) {
  eq.fill(0);
  for (let i = 0; i < WIDTH; ++i) eq[q[i + off]] |= 1 << i;
  for (let u = 1; u < tr.count;) {
    const d = tr.depth[u], e = eq[tr.labels[u]], p = pos[d - 1], m = neg[d - 1];
    const xv = e | m, xh = (((e & p) + p) ^ p) | e;
    let ph = m | ~(xh | p);
    const mh = p & xh;
    const dist = score[d - 1] + ((ph >>> 7) & 1) - ((mh >>> 7) & 1);
    if (dist > 2 + WIDTH - d) { u = tr.jump[u]; continue; }
    if (d === WIDTH) h = mix(mix(h, tr.id[u]), dist);
    else {
      ph = (ph << 1) | 1;
      pos[d] = ((mh << 1) | ~(xv | ph)) & 255;
      neg[d] = ph & xv & 255;
      score[d] = dist;
    }
    ++u;
  }
  return mix(h, 0xffffffff);
}

function runFst(keys, q) {
  const tr = buildTrie(keys), eq = new Uint8Array(256), pos = new Uint8Array(WIDTH + 1);
  const neg = new Uint8Array(WIDTH + 1), score = new Uint8Array(WIDTH + 1);
  pos[0] = 255;
  score[0] = WIDTH;
  const t = hrtime.bigint();
  let h = 0;
  for (let i = 0; i < q.length; i += WIDTH) h = fuzzy(tr, q, i, h, eq, pos, neg, score);
  return [h, hrtime.bigint() - t];
}

const [work, dir] = process.argv.slice(2);
const read = (name) => fs.readFileSync(path.join(dir, name));
let result;
switch (work) {
  case 'sa': result = runSa(read('text.bin').subarray(0, HALF)); break;
  case 'fm': result = runFm(read('text.bin').subarray(0, HALF), read('exact.bin')); break;
  case 'ac': result = runAc(read('text.bin'), read('patterns.bin')); break;
  case 'fst': result = runFst(read('words.bin'), read('fuzzy.bin')); break;
  default: throw new Error('unknown workload');
}
console.log(`${result[0]} ${result[1]}`);
