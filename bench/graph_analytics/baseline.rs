//! Packed CSR reference for the graph analytics comparison.
use std::{env, fs, sync::{Barrier, Mutex, atomic::{AtomicUsize, Ordering}}, thread, time::Instant};

struct Graph { off: Vec<i32>, adj: Vec<i32>, w: Vec<f64> }
impl Graph {
    fn n(&self) -> usize { self.off.len()-1 }
    fn row(&self, u: usize) -> std::ops::Range<usize> { self.off[u] as usize..self.off[u+1] as usize }
    fn deg(&self, u: usize) -> usize { (self.off[u+1]-self.off[u]) as usize }
    fn to(&self, p: usize) -> usize { self.adj[p] as usize }
    fn weight(&self, p: usize) -> f64 { if self.w.is_empty() {1.} else { self.w[p] } }
    fn strength(&self, u: usize) -> f64 {
        if self.w.is_empty() { self.deg(u) as f64 } else { self.w[self.row(u)].iter().sum() }
    }
}
fn read_graph(bytes: &[u8], both: bool) -> Graph {
    let xs: Vec<usize> = bytes.chunks_exact(4).map(|a| u32::from_le_bytes(a.try_into().unwrap()) as usize).collect();
    let (n, m) = (xs[0], xs[1]);
    assert_eq!(bytes.len(), 8+8*m);
    let mut off=vec![0;n+1];
    for e in xs[2..].chunks_exact(2) { off[e[0]+1]+=1; if both {off[e[1]+1]+=1;} }
    for u in 0..n {off[u+1]+=off[u];}
    let mut adj=vec![0;off[n] as usize]; let mut pos=off.clone();
    for e in xs[2..].chunks_exact(2) {
        adj[pos[e[0]] as usize]=e[1] as i32;pos[e[0]]+=1;
        if both {adj[pos[e[1]] as usize]=e[0] as i32;pos[e[1]]+=1;}
    }
    Graph{off,adj,w:vec![]}
}
const INIT: u32 = 2166136261;
fn mix(h: u32, x: i64) -> u32 {(h ^ x as u32).wrapping_mul(16777619)}
fn qmix(h: u32,x: f64,scale: f64) -> u32 {mix(h,(x*scale+if x<0. {-0.5} else {0.5}) as i64)}
fn ksum(values: impl Iterator<Item=f64>) -> f64 {
    let (mut sum,mut carry)=(0.,0.);
    for v in values {let y=v-carry;let s=sum+y;carry=(s-sum)-y;sum=s;}
    sum
}
fn rank_step(g: &Graph,a: &[f64],b: &mut [f64],normalize: bool) {
    let dangling=ksum((0..g.n()).filter(|&u| g.deg(u)==0).map(|u|a[u]));
    b.fill((1./g.n() as f64)*((1.-0.85)+0.85*dangling));
    for u in 0..g.n() {
        let d=g.deg(u); if d==0 {continue;}
        let x=(0.85*a[u])/(d as f64);
        for p in g.row(u) {b[g.to(p)]+=x;}
    }
    if normalize {let s=ksum(b.iter().copied());for x in b {*x/=s;}}
}
fn l1(a: &[f64], b: &[f64]) -> f64 {ksum(a.iter().zip(b).map(|(x,y)|(x-y).abs()))}
fn rank(g: &Graph) -> u32 {
    let (mut a,mut b,mut scratch)=(vec![1./g.n() as f64;g.n()],vec![0.;g.n()],vec![0.;g.n()]);
    for _ in 0..1000 {
        rank_step(g,&a,&mut b,true);
        if l1(&a,&b)<1e-10 {
            rank_step(g,&a,&mut scratch,false);
            if l1(&a,&scratch)<1e-10 && (ksum(a.iter().copied())-1.).abs()<1e-13 {
                return a.iter().fold(INIT,|h,&x|qmix(h,x,1e11));
            }
        }
        std::mem::swap(&mut a,&mut b);
    }
    panic!("PageRank did not converge")
}
fn source(g: &Graph,s: usize) -> Vec<f64> {
    let n=g.n();let(mut d,mut sig,mut dep)=(vec![1e200;n],vec![0.;n],vec![0.;n]);
    let mut q=Vec::with_capacity(n);q.push(s);d[s]=0.;sig[s]=1.;
    let mut i=0;
    while i<q.len() {
        let u=q[i];let dist=d[u]+1.;i+=1;
        for p in g.row(u) {
            let v=g.to(p);
            if dist<d[v] {d[v]=dist;sig[v]=sig[u];q.push(v);}
            else if dist==d[v] {sig[v]+=sig[u];}
        }
    }
    for &u in q[1..].iter().rev() {
        let mut x=0.;let dist=d[u]+1.;
        for p in g.row(u) {
            let v=g.to(p);if dist==d[v] {x+=(sig[u]/sig[v])*(1.+dep[v]);}
        }
        dep[u]=x;
    }
    dep
}
fn accumulate(out: &mut [f64], row: &[f64]) {
    for (a, &x) in out.iter_mut().zip(row) { *a += x; }
}

// Two barriers per source tile. Rows cannot be read while a worker is writing them.
struct Pool {
    start: AtomicUsize,
    begin: Barrier,
    done: Barrier,
    rows: Vec<Mutex<Vec<f64>>>,
}
fn with_pool(g: &Graph, k: usize, measure: impl FnOnce(&Pool)) {
    let pool = Pool {
        start: AtomicUsize::new(0), begin: Barrier::new(k + 1), done: Barrier::new(k + 1),
        rows: (0..k).map(|_| Mutex::new(Vec::new())).collect(),
    };
    thread::scope(|scope| {
        for j in 0..k {
            let p = &pool;
            scope.spawn(move || loop {
                p.begin.wait();
                let start = p.start.load(Ordering::SeqCst);
                if start == g.n() { break; }
                if start + j < g.n() { *p.rows[j].lock().unwrap() = source(g, start + j); }
                p.done.wait();
            });
        }
        let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| measure(&pool)));
        pool.start.store(g.n(), Ordering::SeqCst);
        pool.begin.wait();
        if let Err(error) = result { std::panic::resume_unwind(error); }
    });
}
fn brandes(g: &Graph, pool: Option<&Pool>) -> u32 {
    let n = g.n();
    let mut out = vec![0.; n];
    if let Some(p) = pool {
        let k = p.rows.len();
        for s in (0..n).step_by(k) {
            p.start.store(s, Ordering::SeqCst);
            p.begin.wait();
            p.done.wait();
            for row in &p.rows[..k.min(n - s)] { accumulate(&mut out, &row.lock().unwrap()); }
        }
    } else {
        for s in 0..n { accumulate(&mut out, &source(g, s)); }
    }
    out.iter().fold(INIT, |h, &x| qmix(h, 0.5*x, 1e5))
}
fn triangles(g: &Graph) -> u32 {
    let n=g.n();let mut d=vec![0;n+1];let mut a=Vec::with_capacity(g.adj.len()/2);
    for u in 0..n {
        for p in g.row(u) {let v=g.to(p);if (g.deg(u),u)<(g.deg(v),v) {a.push(v);}}
        d[u+1]=a.len();
    }
    let mut seen=vec![usize::MAX;n];let mut cnt=vec![0i64;n];
    for u in 0..n {
        for &v in &a[d[u]..d[u+1]] {seen[v]=u;}
        for &v in &a[d[u]..d[u+1]] {
            for &w in &a[d[v]..d[v+1]] {if seen[w]==u {cnt[u]+=1;cnt[v]+=1;cnt[w]+=1;}}
        }
    }
    let h=mix(INIT,cnt.iter().sum::<i64>()/3);
    cnt.into_iter().fold(h,mix)
}
fn cores(g: &Graph,h: u32) -> u32 {
    let n=g.n();let(mut bin,mut pos,mut vert)=(vec![0;n+1],vec![0;n],vec![0;n]);
    let mut d: Vec<_>=(0..n).map(|u|g.deg(u)).collect();
    for &du in &d {bin[du]+=1;}
    let mut sum=0;for b in &mut bin[..n] {let next=sum+*b;*b=sum;sum=next;}
    for u in 0..n {let i=bin[d[u]];bin[d[u]]+=1;pos[u]=i;vert[i]=u;}
    bin.copy_within(0..n,1);bin[0]=0;
    for i in 0..n {
        let u=vert[i];let du=d[u];
        for p in g.row(u) {
            let v=g.to(p);let dv=d[v];if dv<=du {continue;}
            let j=bin[dv];let w=vert[j];let iv=pos[v];
            if iv!=j {vert.swap(j,iv);pos.swap(w,v);}
            bin[dv]+=1;d[v]-=1;
        }
    }
    d.into_iter().fold(h,|x,y|mix(x,y as i64))
}
fn modularity(g: &Graph,labels: &[usize]) -> f64 {
    let n=g.n();let total=(0..n).map(|u|g.strength(u)).sum::<f64>();
    if total==0. {return 0.;}
    let mut vol=vec![0.;n];let mut internal=0.;
    for u in 0..n {
        vol[labels[u]]+=g.strength(u)/total;
        for p in g.row(u) {if labels[u]==labels[g.to(p)] {internal+=g.weight(p);}}
    }
    internal/total-vol.into_iter().map(|x|x*x).sum::<f64>()
}
fn moves(g: &Graph, labels: &mut [usize]) {
    let d: Vec<_>=(0..g.n()).map(|u|g.strength(u)).collect();let total=d.iter().sum::<f64>();
    let mut vol: Vec<_>=d.iter().map(|&x|x/total).collect();let mut tmp=vec![0.;g.n()];
    for _ in 0..100 {
        let mut changed=false;
        for u in 0..g.n() {
            let own=labels[u];let du=d[u]/total;let removed=vol[own]-du;
            for p in g.row(u) {let v=g.to(p);if v!=u {tmp[labels[v]]+=g.weight(p);}}
            let mut best=own;let mut score=tmp[own]/total-du*removed;tmp[own]=0.;
            for p in g.row(u) {
                let v=g.to(p);let c=labels[v];if v==u || c==own || tmp[c]==0. {continue;}
                let x=tmp[c]/total-du*vol[c];tmp[c]=0.;if x>score+1e-15 {best=c;score=x;}
            }
            if best!=own {vol[own]=removed;vol[best]+=du;labels[u]=best;changed=true;}
        }
        if !changed {break;}
    }
}
fn quotient(g: &Graph,labels: &[usize],k: usize) -> Graph {
    let mut members=vec![vec![];k];for (u,&c) in labels.iter().enumerate() {members[c].push(u);}
    let mut q=Graph{off:vec![0;k+1],adj:Vec::with_capacity(g.adj.len()),w:Vec::with_capacity(g.adj.len())};
    let mut idx=vec![usize::MAX;k];
    for (c,part) in members.iter().enumerate() {
        let start=q.adj.len();
        for &u in part {for p in g.row(u) {
            let v=labels[g.to(p)];let i=idx[v];let w=g.weight(p);
            if i!=usize::MAX && i>=start {q.w[i]+=w;}
            else {idx[v]=q.adj.len();q.adj.push(v as i32);q.w.push(w);}
        }}
        q.off[c+1]=q.adj.len() as i32;
    }
    q
}
fn communities(root: &Graph) -> u32 {
    let h=cores(root,triangles(root));let mut coarse=None;
    let mut labels: Vec<_>=(0..root.n()).collect();let mut score=modularity(root,&labels);let mut k=root.n();
    for level in 0..32 {
        let g=coarse.as_ref().unwrap_or(root);if g.adj.is_empty() {break;}
        let mut p: Vec<_>=(0..g.n()).collect();let mut seen=vec![usize::MAX;g.n()];let mut count=0;
        moves(g,&mut p);
        for c in &mut p {if seen[*c]==usize::MAX {seen[*c]=count;count+=1;}*c=seen[*c];}
        let next: Vec<_>=labels.iter().map(|&x|p[x]).collect();let q=modularity(root,&next);
        if q<score {break;}
        labels=next;score=q;k=count;if k>=g.n() || k<=1 || level==31 {break;}
        coarse=Some(quotient(g,&p,k));
    }
    let h=labels.into_iter().fold(h,|x,y|mix(x,y as i64));
    qmix(mix(h,k as i64),score,1e11)
}
fn measure(run: impl Fn() -> u32) {
    let h=run();let mut t=[0.;3];
    for x in &mut t {let start=Instant::now();let k=run();*x=start.elapsed().as_secs_f64()*1000.;assert_eq!(h,k);}
    println!("CHECK {h} {:.6} {:.6} {:.6}",t[0],t[1],t[2]);
}
fn main() {
    let arg: Vec<_>=env::args().collect();assert_eq!(arg.len(),3);
    let g=read_graph(&fs::read(&arg[2]).unwrap(),arg[1]!="rank");
    match arg[1].as_str() {
        "rank" => measure(||rank(&g)),
        "brandes1" => measure(||brandes(&g,None)),
        "brandes8" => with_pool(&g,8,|pool|measure(||brandes(&g,Some(pool)))),
        "communities" => measure(||communities(&g)),
        _ => panic!("unknown workload"),
    }
}
