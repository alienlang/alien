// Node baseline: typed contiguous arrays with SWAR rank and 30-bit Myers words.
'use strict';
const fs = require('node:fs');
const N = 500000, Q = 20000, M = 20, RANK = 128, SAMPLE = 16, OFF = N + Q * M;

function cursors(counts, ends) {
  let sum = 0;
  const out = new Int32Array(counts.length);
  for (let i = 0; i < counts.length; i++) {
    out[i] = ends ? sum + counts[i] : sum;
    sum += counts[i];
  }
  return out;
}
const lms = (s, p) => p > 0 && s[p] !== 0 && s[p - 1] === 0;

function induce(x, s, counts, positions, order) {
  const sa = new Int32Array(x.length).fill(-1);
  let tail = cursors(counts, true);
  for (let i = order.length - 1; i >= 0; i--) {
    const p = positions[order[i]];
    sa[--tail[x[p]]] = p;
  }
  const head = cursors(counts, false);
  for (let i = 0; i < sa.length; i++) {
    const p = sa[i] - 1;
    if (p >= 0 && s[p] === 0) sa[head[x[p]]++] = p;
  }
  tail = cursors(counts, true);
  for (let i = sa.length - 1; i >= 0; i--) {
    const p = sa[i] - 1;
    if (p >= 0 && s[p] !== 0) sa[--tail[x[p]]] = p;
  }
  return sa;
}

function sameLms(x, s, a, b) {
  for (let j = 0; a+j < x.length && b+j < x.length && x[a+j] === x[b+j] && s[a+j] === s[b+j]; j++) {
    if (j !== 0 && (lms(s, a+j) || lms(s, b+j))) return lms(s, a+j) && lms(s, b+j);
  }
  return false;
}

function sais(x, k) {
  const n = x.length;
  if (n === 1) return new Int32Array(1);
  const s = new Uint8Array(n);
  s[n-1] = 1;
  for (let i = n-2; i >= 0; i--) s[i] = x[i]<x[i+1] || (x[i]===x[i+1] && s[i+1]!==0);
  let m = 0;
  for (let i=1; i<n; i++) if (lms(s,i)) m++;
  const at = new Int32Array(m);
  let order = new Int32Array(m);
  for (let i=1,j=0; i<n; i++) if (lms(s,i)) { at[j]=i; order[j]=j; j++; }
  const counts = new Int32Array(k);
  for (let i=0; i<n; i++) counts[x[i]]++;
  const sa = induce(x,s,counts,at,order), names = new Int32Array(n);
  let name=-1, prev=-1;
  for (let i=0; i<n; i++) {
    const p=sa[i];
    if (lms(s,p)) {
      if (prev<0 || !sameLms(x,s,prev,p)) name++;
      names[p]=name; prev=p;
    }
  }
  const reduced = new Int32Array(m);
  for (let i=0; i<m; i++) reduced[i]=names[at[i]];
  if (name+1===m) { for (let i=0; i<m; i++) order[reduced[i]]=i; }
  else order=sais(reduced,name+1);
  return induce(x,s,counts,at,order);
}

function suffix(x) {
  const mapped = new Int32Array(x.length+1);
  for (let i=0; i<x.length; i++) mapped[i]=x[i]+1;
  return sais(mapped,257);
}
function kasai(x, sa) {
  const n=x.length, r=new Int32Array(n).fill(-1), lcp=new Int32Array(n);
  for (let i=0; i<n; i++) {
    const p=sa[i];
    if (p<0 || p>=n || r[p]!==-1) throw new Error('SA permutation');
    r[p]=i;
  }
  for (let i=1; i<n; i++) {
    const a=sa[i-1], b=sa[i];
    if (!(x[a]<x[b] || (x[a]===x[b] && (a+1===n || (b+1<n && r[a+1]<r[b+1]))))) throw new Error('SA order');
  }
  for (let i=0,k=0; i<n; i++) {
    const row=r[i];
    if (row===0) { k=0; continue; }
    const j=sa[row-1];
    while (i+k<n && j+k<n && x[i+k]===x[j+k]) k++;
    lcp[row]=k;
    if (k>0) k--;
  }
  return lcp;
}
const mix = (h,v) => (Math.imul(h,65599)+v)>>>0;
function digest(h,v) {
  for (let i=0; i<v.length; i++) h=mix(h,v[i]);
  return mix(h,v.length);
}
function workSais(x) {
  const sa=suffix(x).subarray(1);
  return digest(digest(0,sa),kasai(x,sa));
}

function pop32(x) {
  x -= (x>>>1)&0x55555555;
  x = (x&0x33333333)+((x>>>2)&0x33333333);
  x = (x+(x>>>4))&0x0f0f0f0f;
  x += x>>>8;
  return (x+(x>>>16))&63;
}
class Index {
  constructor(x,sa) {
    const n=sa.length, hist=new Int32Array(257);
    this.bwt=new Uint8Array(n); this.primary=0;
    // Checkpoints are word aligned; the view aliases the BWT without copying it.
    this.bwtWords=new Uint32Array(this.bwt.buffer,0,n>>>2);
    this.width=0; this.start=new Int32Array(257); this.lane=new Int32Array(256).fill(-1);
    hist[0]=1;
    for (let i=0; i<n; i++) {
      const p=sa[i];
      if (p===0) this.primary=i;
      else { const b=x[p-1]; this.bwt[i]=b; hist[b+1]++; }
    }
    for (let c=1; c<=256; c++) {
      this.start[c]=this.start[c-1]+hist[c-1];
      if (hist[c]!==0) this.lane[c-1]=this.width++;
    }
    this.cp=new Int32Array(((n>>>7)+1)*this.width);
    this.bits=new Uint32Array((n+31)>>>5);
    this.before=new Int32Array(this.bits.length);
    this.pos=new Int32Array(1+Math.floor(x.length/SAMPLE));
    const running=new Int32Array(this.width);
    for (let i=0,j=0; i<n; i++) {
      if (i!==this.primary) running[this.lane[this.bwt[i]]]++;
      if ((i+1)%RANK===0) this.cp.set(running,((i+1)>>>7)*this.width);
      if ((i&31)===0) this.before[i>>>5]=j;
      if (sa[i]%SAMPLE===0) { this.bits[i>>>5] |= 1<<(i&31); this.pos[j++]=sa[i]; }
    }
  }
  occ(c,end) {
    const block=end>>>7, base=block<<7, bwt=this.bwt, words=this.bwtWords;
    const broadcast=Math.imul(c,0x01010101);
    let i=base, acc=0;
    for (; i+4<=end; i+=4) {
      const d=words[i>>>2]^broadcast;
      // High bits of the four lanes mark zero XOR bytes. No byte accumulator reaches 32.
      const zero=~(d|((d&0x7f7f7f7f)+0x7f7f7f7f))&0x80808080;
      acc+=zero>>>7;
    }
    let n=this.cp[block*this.width+this.lane[c]]+(Math.imul(acc,0x01010101)>>>24);
    for (; i<end; i++) n+=bwt[i]===c;
    return n-(c===0 && this.primary>=base && this.primary<end);
  }
  interval(q) {
    let lo=0, hi=this.bwt.length;
    for (let i=q.length-1; i>=0 && lo<hi; i--) {
      const c=q[i];
      if (this.lane[c]<0) return [0,0];
      lo=this.start[c+1]+this.occ(c,lo); hi=this.start[c+1]+this.occ(c,hi);
    }
    return [lo,hi];
  }
  restore(row) {
    for (let steps=0;; steps++) {
      const block=row>>>5, bit=1<<(row&31), w=this.bits[block];
      if (w&bit) return this.pos[this.before[block]+pop32(w&(bit-1))]+steps;
      const c=this.bwt[row]; row=this.start[c+1]+this.occ(c,row);
    }
  }
}
function sift(v,root,n) {
  for (let j=2*root+1; j<n; j=2*root+1) {
    if (j+1<n && v[j+1]>v[j]) j++;
    if (v[root]>=v[j]) break;
    const t=v[j]; v[j]=v[root]; v[root]=t; root=j;
  }
}
function sortPositions(v) {
  for (let i=(v.length>>>1)-1; i>=0; i--) sift(v,i,v.length);
  for (let i=v.length-1; i>0; i--) { const t=v[0]; v[0]=v[i]; v[i]=t; sift(v,0,i); }
}
function workFM(blob,x) {
  const f=new Index(x,suffix(x)); let h=0;
  for (let i=0; i<Q; i++) {
    const q=blob.subarray(N+i*M,N+(i+1)*M);
    let [lo,hi]=f.interval(q); h=mix(h,hi-lo);
    [lo,hi]=f.interval(q);
    const out=new Int32Array(hi-lo);
    for (let j=lo; j<hi; j++) out[j-lo]=f.restore(j);
    sortPositions(out); h=digest(h,out);
  }
  return h;
}
function workMyers(x,p) {
  const W=30, mask=0x3fffffff, words=Math.ceil(p.length/W), top=1<<((p.length-1)%W);
  const peq=new Int32Array(256*words);
  for (let i=0; i<p.length; i++) peq[p[i]*words+Math.floor(i/W)] |= 1<<(i%W);
  const vp=new Int32Array(words).fill(mask), vn=new Int32Array(words);
  const scores=new Int32Array(x.length+1); let score=p.length; scores[0]=score;
  for (let i=0; i<x.length; i++) {
    let carry=0; const base=x[i]*words;
    for (let w=0; w<words; w++) {
      // Two 30-bit operands and the addition carry fit in a signed 32-bit integer.
      const e=peq[base+w], v=e|vn[w], sum=(e&vp[w])+vp[w]+(carry&1);
      const d0=((sum&mask)^vp[w])|e, hp=vn[w]|(mask^(d0|vp[w])), hn=d0&vp[w];
      const ph=((hp<<1)&mask)|((carry>>>1)&1), mh=((hn<<1)&mask)|(carry>>>2);
      carry=(sum>>>W)|((hp>>>(W-1))<<1)|((hn>>>(W-1))<<2);
      vp[w]=mh|(mask^(v|ph)); vn[w]=ph&v;
      if (w+1===words) score+=Number((hp&top)!==0)-Number((hn&top)!==0);
    }
    scores[i+1]=score;
  }
  let best=p.length, count=0;
  for (let i=0; i<scores.length; i++) { if (scores[i]<best) best=scores[i]; if (scores[i]<=4) count++; }
  const ends=new Int32Array(count), dist=new Int32Array(count);
  for (let i=0,j=0; i<scores.length; i++) if (scores[i]<=4) { ends[j]=i; dist[j++]=scores[i]; }
  return digest(digest(mix(0,best),ends),dist);
}

const [, , work, path]=process.argv;
const blob=fs.readFileSync(path);
if (blob.length!==OFF+48+128) throw new Error('bad fixture');
const x=blob.subarray(0,N);
const jobs={sais:()=>workSais(x), fm:()=>workFM(blob,x), myers48:()=>workMyers(x,blob.subarray(OFF,OFF+48)), myers128:()=>workMyers(x,blob.subarray(OFF+48))};
const job=jobs[work];
const warm=job();
const t=process.hrtime.bigint(), result=job(), elapsed=process.hrtime.bigint()-t;
if (warm!==result) throw new Error('warm/timed checksum mismatch');
console.log(`CHECK ${result} ${elapsed}`);
