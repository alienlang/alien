// Packed CSR and deterministic source batching for the V8 reference arm.
'use strict';
const fs = require('node:fs');
const {Worker, isMainThread, parentPort, workerData} = require('node:worker_threads');
const {performance} = require('node:perf_hooks');
const INIT = 2166136261;
const mix = (h, x) => Math.imul(h ^ x, 16777619) >>> 0;
const qmix = (h, x, scale) => mix(h, Math.trunc(x * scale + (x < 0 ? -0.5 : 0.5)));
const deg = (g, u) => g.off[u+1] - g.off[u];
const weight = (g, p) => g.w === null ? 1 : g.w[p];
function strength(g, u) {
  if (g.w === null) return deg(g, u);
  let x=0; for (let p=g.off[u];p<g.off[u+1];p++) x+=g.w[p]; return x;
}
function load(path, both) {
  const data = fs.readFileSync(path), n = data.readUInt32LE(0), m = data.readUInt32LE(4);
  if (data.length !== 8+8*m) throw new Error('fixture size mismatch');
  const off = new Int32Array(n+1);
  for (let i=8;i<data.length;i+=8) {
    off[data.readUInt32LE(i)+1]++; if (both) off[data.readUInt32LE(i+4)+1]++;
  }
  for (let u=0;u<n;u++) off[u+1]+=off[u];
  const pos=off.slice(), adj=new Int32Array(off[n]);
  for (let i=8;i<data.length;i+=8) {
    const u=data.readUInt32LE(i),v=data.readUInt32LE(i+4);
    adj[pos[u]++]=v; if (both) adj[pos[v]++]=u;
  }
  return {n,off,adj,w:null};
}
function mass(a, b=null, g=null) {
  let s=0,e=0;
  for (let i=0;i<a.length;i++) {
    if (g!==null && deg(g,i)!==0) continue;
    const x=(b===null ? a[i] : Math.abs(a[i]-b[i]))-e, y=s+x;
    e=(y-s)-x; s=y;
  }
  return s;
}
function rankStep(g,a,b,norm) {
  b.fill((1/g.n)*((1-0.85)+0.85*mass(a,null,g)));
  for (let u=0;u<g.n;u++) {
    const d=deg(g,u);if (d===0) continue;
    const x=0.85*a[u]/d;
    for (let p=g.off[u];p<g.off[u+1];p++) b[g.adj[p]]+=x;
  }
  if (norm) {const s=mass(b);for (let i=0;i<b.length;i++) b[i]/=s;}
}
function rank(g) {
  let a=new Float64Array(g.n).fill(1/g.n),b=new Float64Array(g.n);
  const raw=new Float64Array(g.n);
  for (let i=0;i<1000;i++) {
    rankStep(g,a,b,true);
    if (mass(a,b)<1e-10) {
      rankStep(g,a,raw,false);
      if (mass(a,raw)<1e-10 && Math.abs(mass(a)-1)<1e-13)
        return a.reduce((h,x)=>qmix(h,x,1e11),INIT);
    }
    [a,b]=[b,a];
  }
  throw new Error('PageRank did not converge');
}
function source(g,s) {
  const q=new Int32Array(g.n),d=new Float64Array(g.n).fill(1e200),sig=new Float64Array(g.n),dep=new Float64Array(g.n);
  let tail=1;q[0]=s;d[s]=0;sig[s]=1;
  for (let i=0;i<tail;i++) {
    const u=q[i],dist=d[u]+1;
    for (let p=g.off[u];p<g.off[u+1];p++) {
      const v=g.adj[p];
      if (dist<d[v]) {d[v]=dist;sig[v]=sig[u];q[tail++]=v;}
      else if (dist===d[v]) sig[v]+=sig[u];
    }
  }
  for (let i=tail-1;i>0;i--) {
    const u=q[i],dist=d[u]+1;let x=0;
    for (let p=g.off[u];p<g.off[u+1];p++) {
      const v=g.adj[p]; if (dist===d[v]) x+=(sig[u]/sig[v])*(1+dep[v]);
    }
    dep[u]=x;
  }
  return dep;
}
const fold = (out,row) => {for (let i=0;i<out.length;i++) out[i]+=row[i];};
function dispatch(w,s) {
  return new Promise((resolve,reject)=>{
    const fail=(e)=>{w.off('message',reply);reject(e);};
    const reply=(row)=>{w.off('error',fail);resolve(row);};
    w.once('error',fail);w.once('message',reply);w.postMessage(s);
  });
}
async function brandes(g,pool) {
  const out=new Float64Array(g.n);
  if (!pool) {for (let s=0;s<g.n;s++) fold(out,source(g,s));}
  else {
    const k=pool.length;
    for (let s=0;s<g.n;s+=k) {
      const ds=await Promise.all(pool.slice(0,g.n-s).map((w,i)=>dispatch(w,s+i)));
      for (const row of ds) fold(out,row);
    }
  }
  return out.reduce((h,x)=>qmix(h,0.5*x,1e5),INIT);
}
function triangle(g) {
  const d=new Int32Array(g.n+1),a=new Int32Array(g.adj.length/2);let j=0;
  for (let u=0;u<g.n;u++) {
    const du=deg(g,u);
    for (let p=g.off[u];p<g.off[u+1];p++) {
      const v=g.adj[p],dv=deg(g,v); if (du<dv || (du===dv && u<v)) a[j++]=v;
    }
    d[u+1]=j;
  }
  const cnt=new Int32Array(g.n),seen=new Int32Array(g.n).fill(-1);
  for (let u=0;u<g.n;u++) {
    for (let p=d[u];p<d[u+1];p++) seen[a[p]]=u;
    for (let p=d[u];p<d[u+1];p++) {
      const v=a[p];for (let q=d[v];q<d[v+1];q++) {const w=a[q];if (seen[w]===u) {cnt[u]++;cnt[v]++;cnt[w]++;}}
    }
  }
  return cnt.reduce(mix,mix(INIT,cnt.reduce((x,y)=>x+y,0)/3));
}
function cores(g,h) {
  const bin=new Int32Array(g.n+1),d=new Int32Array(g.n),pos=new Int32Array(g.n),vert=new Int32Array(g.n);
  for (let u=0;u<g.n;u++) bin[d[u]=deg(g,u)]++;
  let x=0;for (let j=0;j<g.n;j++) {const n=x+bin[j];bin[j]=x;x=n;}
  for (let u=0;u<g.n;u++) {const i=bin[d[u]]++;pos[u]=i;vert[i]=u;}
  bin.copyWithin(1,0,g.n);bin[0]=0;
  for (let i=0;i<g.n;i++) {
    const u=vert[i],du=d[u];
    for (let p=g.off[u];p<g.off[u+1];p++) {
      const v=g.adj[p],dv=d[v];if (dv<=du) continue;
      const j=bin[dv]++,iv=pos[v],w=vert[j];
      if (iv!==j) {vert[j]=v;vert[iv]=w;pos[v]=j;pos[w]=iv;}
      d[v]--;
    }
  }
  return d.reduce(mix,h);
}
function modularity(g,part) {
  const vol=new Float64Array(g.n);let total=0,inner=0,model=0;
  for (let u=0;u<g.n;u++) total+=strength(g,u);
  if (total===0) return 0;
  for (let u=0;u<g.n;u++) {
    const c=part[u];vol[c]+=strength(g,u)/total;
    for (let p=g.off[u];p<g.off[u+1];p++) if (part[g.adj[p]]===c) inner+=weight(g,p);
  }
  for (const x of vol) model+=x*x;
  return inner/total-model;
}
function moves(g,part) {
  const d=Float64Array.from(part,u=>strength(g,u)),vol=new Float64Array(g.n),tmp=new Float64Array(g.n);
  const total=d.reduce((x,y)=>x+y,0);for (let u=0;u<g.n;u++) vol[u]=d[u]/total;
  for (let t=0;t<100;t++) {
    let changed=false;
    for (let u=0;u<g.n;u++) {
      const own=part[u],du=d[u]/total,removed=vol[own]-du;
      for (let p=g.off[u];p<g.off[u+1];p++) {const v=g.adj[p];if (v!==u) tmp[part[v]]+=weight(g,p);}
      let best=own,score=tmp[own]/total-du*removed;tmp[own]=0;
      for (let p=g.off[u];p<g.off[u+1];p++) {
        const v=g.adj[p],c=part[v];if (v===u || c===own || tmp[c]===0) continue;
        const s=tmp[c]/total-du*vol[c];tmp[c]=0;
        if (s>score+1e-15) {best=c;score=s;}
      }
      if (best!==own) {vol[own]=removed;vol[best]+=du;part[u]=best;changed=true;}
    }
    if (!changed) break;
  }
}
function quotient(g,part,k) {
  const off=new Int32Array(k+1),adj=new Int32Array(g.adj.length),w=new Float64Array(g.adj.length);
  const head=new Int32Array(k).fill(-1),next=new Int32Array(g.n),idx=new Int32Array(k).fill(-1);
  for (let u=g.n-1;u>=0;u--) {const c=part[u];next[u]=head[c];head[c]=u;}
  let q=0;
  for (let c=0;c<k;c++) {
    const start=q;
    for (let u=head[c];u>=0;u=next[u]) for (let p=g.off[u];p<g.off[u+1];p++) {
      const v=part[g.adj[p]],i=idx[v],x=weight(g,p);
      if (i>=start) w[i]+=x;
      else {idx[v]=q;adj[q]=v;w[q++]=x;}
    }
    off[c+1]=q;
  }
  return {n:k,off,adj:adj.subarray(0,q),w:w.subarray(0,q)};
}
function ids(n) {return Int32Array.from({length:n},(_,u)=>u);}
function communities(root) {
  const h=cores(root,triangle(root));let g=root,labels=ids(root.n),k=root.n,score=modularity(root,labels);
  for (let level=0;level<32 && g.adj.length>0;level++) {
    const p=ids(g.n),seen=new Int32Array(g.n).fill(-1);let count=0;
    moves(g,p);
    for (let u=0;u<g.n;u++) {const c=p[u];if (seen[c]<0) seen[c]=count++;p[u]=seen[c];}
    const next=labels.map(x=>p[x]),q=modularity(root,next);
    if (q<score) break;
    labels=next;k=count;score=q;
    if (k>=g.n || k<=1 || level===31) break;
    g=quotient(g,p,k);
  }
  return qmix(mix(labels.reduce(mix,h),k),score,1e11);
}
async function main() {
  const [w,path]=process.argv.slice(2),g=load(path,w!=='rank');
  const pool=w==='brandes8'?Array.from({length:8},()=>new Worker(__filename,{workerData:g})):null;
  const runs={rank:()=>rank(g),brandes1:()=>brandes(g,null),brandes8:()=>brandes(g,pool),communities:()=>communities(g)};
  try {
    const run=runs[w],h=await run(),t=[];
    for (let i=0;i<3;i++) {
      const start=performance.now();const x=await run();t.push(performance.now()-start);
      if (x!==h) throw new Error('unstable checksum');
    }
    console.log(`CHECK ${h} ${t.map(x=>x.toFixed(6)).join(' ')}`);
  } finally {if (pool) await Promise.all(pool.map(w=>w.terminate()));}
}
if (isMainThread) main().catch(e=>{console.error(e);process.exitCode=1;});
else parentPort.on('message',s=>{const a=source(workerData,s);parentPort.postMessage(a,[a.buffer]);});
