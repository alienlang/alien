//! Independent Rust baseline for deterministic classical ML workloads.
use std::cmp::Ordering;
use std::hint::black_box;
use std::io::{self, BufWriter, Write};
use std::time::Instant;

fn rng(s: u64) -> u64 { s * 48271 % 2147483647 }
fn matrix(rows: usize, dim: usize, mut s: u64, planted: bool) -> Vec<f64> {
    let mut x = vec![0.0; rows * dim];
    for i in 0..rows {
        for j in 0..dim {
            s = rng(s);
            let k = i % 16;
            let center = ((37 * (k + 1) * (j + 3)) ^ (11 * (k + 3) * (k + 7))) % 19;
            x[i * dim + j] = if planted {
                2.0 * (center as f64 - 9.0) + ((s & 1023) as f64 - 512.0) / 512.0
            } else { ((s & 65535) as f64 - 32768.0) / 32768.0 };
        }
    }
    x
}
fn ds(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(x,y)| { let q=x-y; q*q }).sum()
}
fn emit(out: &mut impl Write, x: f64) { write!(out, " {:.17e}", x).unwrap(); }
fn times(out: &mut impl Write, first: u128, second: u128) { write!(out," {first}.0 {second}.0").unwrap(); }

fn kmeans(out: &mut impl Write, verify: bool) {
    const N: usize = 50000; const D: usize = 32; const K: usize = 16;
    let x=matrix(N,D,57621,true);
    let begin=Instant::now();
    let mut c=[[0.0;D];K]; let mut near=vec![f64::INFINITY;N]; let mut ids=vec![0;N];
    let mut s=rng(43); let mut row=s as usize%N; let mut loss=0.0;
    for k in 0..K {
        c[k].copy_from_slice(&x[row*D..][..D]);
        if k+1==K { break }
        let mut total=0.0;
        for (i,v) in x.chunks_exact(D).enumerate() {
            near[i]=near[i].min(ds(v,&c[k]));
            total+=near[i];
        }
        s=rng(s);
        let mut u=total*(s as f64/2147483647.0);
        row=(k+1)%N;
        if total>0.0 {
            for (i,&d) in near.iter().enumerate() {
                if d>0.0 { row=i; if u<d { break } u-=d; }
            }
        }
    }
    for iter in 0..=20 {
        let mut sep=[[0.0;K];K]; let mut sums=[[0.0;D];K]; let mut count=[0;K];
        for i in 0..K { for j in 0..K { sep[i][j]=ds(&c[i],&c[j]); }}
        loss=0.0;
        for (i,v) in x.chunks_exact(D).enumerate() {
            let mut k=ids[i]; let mut best=ds(v,&c[k]);
            for j in 0..K {
                if j!=k && 4.00000000001*best>=sep[k][j] {
                    let d=ds(v,&c[j]);
                    if d<best || (d==best && j<k) {k=j;best=d;}
                }
            }
            ids[i]=k; loss+=best;
            if iter<20 { count[k]+=1; for (s,&z) in sums[k].iter_mut().zip(v) { *s+=z; } }
        }
        if iter<20 { for k in 0..K { if count[k]>0 {
            for j in 0..D { c[k][j]=sums[k][j]/count[k] as f64; }
        }}}
    }
    black_box((&ids,&c,loss));
    let elapsed=begin.elapsed().as_nanos();
    if verify {
        for i in ids { emit(out,i as f64); }
        for row in c { for v in row { emit(out,v); }}
        emit(out,loss);
    } else { times(out,elapsed,0); }
}

const KD_D: usize=8;
const KD_K: usize=10;
#[derive(Clone, Copy)]
struct Hit { id: usize, dist: f64 }
fn kd_build(x: &[f64], order: &mut [usize], axis: usize) {
    if order.len()<=1 { return }
    let m=order.len()/2;
    let (left,_,right)=order.select_nth_unstable_by(m,|&a,&b| {
        x[a*KD_D+axis].partial_cmp(&x[b*KD_D+axis]).unwrap_or(Ordering::Equal).then(a.cmp(&b))
    });
    let next=(axis+1)%KD_D;
    kd_build(x,left,next); kd_build(x,right,next);
}
fn query(x: &[f64], ids: &[usize], q: &[f64], axis: usize, h: &mut [Hit;KD_K]) {
    if ids.is_empty() { return }
    let m=ids.len()/2; let id=ids[m]; let p=&x[id*KD_D..][..KD_D];
    let z=ds(p,q); let gap=q[axis]-p[axis]; let next=(axis+1)%KD_D;
    let mut i=KD_K;
    while i>0 && (z<h[i-1].dist || (z==h[i-1].dist && id<h[i-1].id)) {
        if i<KD_K {h[i]=h[i-1];} i-=1;
    }
    if i<KD_K {h[i]=Hit{id,dist:z};}
    let (a,b)=if gap<0.0 {(&ids[..m],&ids[m+1..])} else {(&ids[m+1..],&ids[..m])};
    query(x,a,q,next,h);
    if gap*gap<=h[KD_K-1].dist { query(x,b,q,next,h); }
}
fn kd(out: &mut impl Write, verify: bool) {
    let x=matrix(50000,KD_D,57621,false); let q=matrix(2000,KD_D,8675309,false);
    let begin=Instant::now(); let mut ids:Vec<usize>=(0..50000).collect(); kd_build(&x,&mut ids,0);
    let mid=Instant::now(); let mut hits=vec![[Hit{id:0,dist:f64::INFINITY};KD_K];2000];
    for (p,h) in q.chunks_exact(KD_D).zip(&mut hits) { query(&x,&ids,p,0,h); }
    black_box(&hits);
    let end=Instant::now();
    if verify { for h in hits { for v in h { emit(out,v.id as f64); } for v in h { emit(out,v.dist); }}}
    else { times(out,(mid-begin).as_nanos(),(end-mid).as_nanos()); }
}

const B_N: usize=20000; const B_D: usize=16; const B_T: usize=50;
#[derive(Clone, Copy)]
struct Node { f: usize, l: usize, r: usize, v: f64 }
struct Tree { nodes: Vec<Node>, rate: f64 }
#[derive(Clone, Copy)]
struct Bucket { g: f64, n: usize }
fn bins(x: &[f64]) -> ([[f64;255];B_D],Vec<u8>) {
    let mut cut=[[0.0;255];B_D]; let mut b=vec![0;B_N*B_D];
    for j in 0..B_D {
        let mut col:Vec<_>=x.chunks_exact(B_D).map(|p| p[j]).collect();
        col.sort_unstable_by(f64::total_cmp);
        for k in 1..256 { cut[j][k-1]=col[(k*B_N-1)/256]; }
        for (i,p) in x.chunks_exact(B_D).enumerate() {
            b[i*B_D+j]=cut[j].partition_point(|&v| p[j]>v) as u8;
        }
    }
    (cut,b)
}
fn score(g: f64, h: usize) -> f64 { g * (g / (h as f64 + 1.0)) }
fn grow(t: &mut Tree, cut: &[[f64;255];B_D], bins: &[u8], g: &[f64], ids: &[usize], depth: usize) -> usize {
    let i=t.nodes.len(); let n=ids.len(); let total:f64=ids.iter().map(|&r|g[r]).sum();
    t.nodes.push(Node{f:B_D,l:0,r:0,v:-total/(n as f64+1.0)});
    if depth==0 || n<16 { return i }
    let base=score(total,n)+1e-7; let mut best=0.0; let mut f=B_D; let mut bin=0; let mut left=0;
    let mut hist=[[Bucket{g:0.0,n:0};256];B_D];
    for &r in ids {
        for (j,&b) in bins[r*B_D..][..B_D].iter().enumerate() {
            let h=&mut hist[j][b as usize]; h.g+=g[r]; h.n+=1;
        }
    }
    for (j,hs) in hist.iter().enumerate() {
        let mut c=0; let mut sum=0.0;
        for (k,b) in hs[..255].iter().enumerate() {
            c+=b.n; sum+=b.g;
            if c>=8 && n-c>=8 {
                let gain=(score(sum,c)+score(total-sum,n-c))-base;
                if gain>best { best=gain; f=j; bin=k; left=c; }
            }
        }
    }
    if f<B_D {
        let mut part=vec![0; n]; let mut l=0; let mut r=left;
        for &id in ids {
            if bins[id*B_D+f] as usize<=bin {part[l]=id; l+=1;} else {part[r]=id; r+=1;}
        }
        let l=grow(t,cut,bins,g,&part[..left],depth-1);
        let r=grow(t,cut,bins,g,&part[left..],depth-1);
        t.nodes[i]=Node{f,l,r,v:cut[f][bin]};
    }
    i
}
fn infer(t: &Tree, x: &[f64]) -> f64 {
    let mut n=t.nodes[0];
    while n.f<B_D {n=t.nodes[if x[n.f]>n.v {n.r} else {n.l}];}
    n.v
}
fn gbdt(out: &mut impl Write, verify: bool) {
    let x=matrix(B_N,B_D,57621,false);
    let y:Vec<_>=x.chunks_exact(B_D).map(|p| ((p[0]*p[0]+p[0]*p[1])+p[1]*p[1])+if p[2]>0.0 {0.5} else {0.0}).collect();
    let begin=Instant::now(); let mut mu=y[0];
    for (i,&v) in y.iter().enumerate().skip(1) {mu+=(v-mu)/(i+1) as f64;}
    let (cut,b)=bins(&x); let ids:Vec<usize>=(0..B_N).collect(); let mut p=vec![mu;B_N];
    let mut g=vec![0.0;B_N]; let mut d=vec![0.0;B_N]; let mut ls=[0.0;B_T+1];
    ls[0]=ds(&p,&y)/B_N as f64;
    let mut trees=Vec::with_capacity(B_T);
    for k in 0..B_T {
        let mut t=Tree {nodes:Vec::with_capacity(127),rate:0.0};
        for i in 0..B_N {g[i]=p[i]-y[i];}
        grow(&mut t,&cut,&b,&g,&ids,6);
        for (z,r) in d.iter_mut().zip(x.chunks_exact(B_D)) {*z=infer(&t,r);}
        let mut rate=0.2;
        for _ in 0..24 {
            let loss=p.iter().zip(&d).zip(&y).map(|((&p,&d),&y)| {let z=(p+rate*d)-y; z*z}).sum::<f64>()/B_N as f64;
            if loss<ls[k] { t.rate=rate; ls[k+1]=loss; break }
            rate*=0.5;
        }
        assert!(t.rate>0.0);
        for i in 0..B_N {p[i]+=t.rate*d[i];}
        trees.push(t);
    }
    let mid=Instant::now();
    for (p,x) in p.iter_mut().zip(x.chunks_exact(B_D)) {
        *p=trees.iter().fold(mu,|f,t| f+t.rate*infer(t,x));
    }
    black_box(&p);
    let end=Instant::now();
    if verify {for x in ls.into_iter().chain(p) {emit(out,x);}}
    else {times(out,(mid-begin).as_nanos(),(end-mid).as_nanos());}
}

const L_D: usize=100; const L_M: usize=12;
#[derive(Clone, Copy)]
struct Step { x:[f64;L_D], g:[f64;L_D], f:f64, a:f64, d:f64 }
#[derive(Clone, Copy)]
struct Pair { s:[f64;L_D], y:[f64;L_D], sy:f64 }
fn eval(x: [f64;L_D], a: f64) -> Step {
    let mut g=[0.0;L_D]; let mut f=0.0; let mut last=0.0;
    for i in 0..L_D-1 {
        let r=x[i+1]-x[i]*x[i]; let u=x[i]-1.0;
        f+=u*u+100.0*(r*r); g[i]=last+(2.0*u-(400.0*x[i])*r); last=200.0*r;
    }
    g[L_D-1]=last;
    Step{x,g,f,a,d:0.0}
}
fn dot(a:&[f64;L_D], b:&[f64;L_D]) -> f64 {
    let mut s=[0.0;4];
    for (a,b) in a.chunks_exact(4).zip(b.chunks_exact(4)) { for j in 0..4 {s[j]+=a[j]*b[j];}}
    (s[0]+s[1])+(s[2]+s[3])
}
fn trial(z: &Step,d: &[f64;L_D],a: f64) -> Step {
    let x=std::array::from_fn(|i| z.x[i]+a*d[i]);
    let mut t=eval(x,a); t.d=dot(&t.g,d); t
}
fn armijo(s:&Step,z:&Step) -> bool { s.f.is_finite() && s.d.is_finite() && s.f<=z.f+0.0001*(s.a*z.d) }
fn zoom(z:&Step,d:&[f64;L_D], mut lo:Step,mut hi:Step) -> Option<Step> {
    for _ in 0..64 {
        let a=lo.a+0.5*(hi.a-lo.a);
        if a==lo.a || a==hi.a { break }
        let s=trial(z,d,a);
        if !armijo(&s,z) || s.f>=lo.f {hi=s;} else {
            if s.d.abs()<=-0.9*z.d {return Some(s)}
            if (s.d<0.0)==(hi.a<lo.a) {hi=lo;}
            lo=s;
        }
    }
    None
}
fn search(mut z:Step,d:&[f64;L_D]) -> Option<Step> {
    z.a=0.0;z.d=dot(&z.g,d);
    if !z.d.is_finite() || z.d>=0.0 { return None }
    let mut p=z; let mut a=1.0;
    for i in 0..48 {
        let s=trial(&z,d,a);
        if !armijo(&s,&z) || (i>0 && s.f>=p.f) {return zoom(&z,d,p,s)}
        if s.d.abs()<=-0.9*z.d {return Some(s)}
        if s.d>=0.0 {return zoom(&z,d,s,p)}
        p=s; a*=2.0;
    }
    None
}
fn solve(x:[f64;L_D]) -> Step {
    let mut p=[Pair{s:[0.0;L_D],y:[0.0;L_D],sy:0.0};L_M]; let mut head=0; let mut m=0;
    let mut s=eval(x,0.0); let mut it=0;
    while it<5000 {
        let mut q=s.g.map(|v|-v);
        if q.iter().all(|v|v.abs()<=1e-7) {return s}
        let mut alpha=[0.0;L_M];
        for (k,a) in alpha[..m].iter_mut().enumerate() {
            let p=&p[(head+L_M-1-k)%L_M]; *a=dot(&p.s,&q)/p.sy;
            for (v,&y) in q.iter_mut().zip(&p.y) {*v-=*a*y;}
        }
        if m>0 {
            let p=&p[(head+L_M-1)%L_M]; let scale=p.sy/dot(&p.y,&p.y);
            for v in &mut q {*v*=scale;}
        }
        for (k,a) in alpha[..m].iter().enumerate().rev() {
            let p=&p[(head+L_M-1-k)%L_M]; let b=*a-dot(&p.y,&q)/p.sy;
            for (v,&s) in q.iter_mut().zip(&p.s) {*v+=b*s;}
        }
        match search(s,&q) {
            None => { assert_ne!(m,0,"strong-Wolfe search failed"); m=0; }
            Some(t) => {
                let u=std::array::from_fn(|i|t.x[i]-s.x[i]); let v=std::array::from_fn(|i|t.g[i]-s.g[i]);
                let sy=dot(&u,&v);
                if sy>0.0 && dot(&v,&v)>0.0 {p[head]=Pair{s:u,y:v,sy};head=(head+1)%L_M;m=(m+1).min(L_M);}
                s=t; it+=1;
            }
        }
    }
    panic!("L-BFGS did not converge");
}
fn lbfgs(out:&mut impl Write,verify:bool) {
    let xs:Vec<[f64;L_D]>=(0..500).map(|i| {
        let x=matrix(1,L_D,5001+977*i,false);
        std::array::from_fn(|i|0.75+0.0625*x[i])
    }).collect();
    let begin=Instant::now(); let z:Vec<_>=xs.into_iter().map(solve).collect(); black_box(&z);
    let elapsed=begin.elapsed().as_nanos();
    if verify {for s in z {emit(out,s.f);for x in s.x {emit(out,x);}}}
    else {times(out,elapsed,0);}
}
fn main() {
    let argv:Vec<_>=std::env::args().collect(); assert_eq!(argv.len(),3);
    let mut out=BufWriter::new(io::stdout().lock()); let verify=argv[2]=="verify";
    write!(out,"(").unwrap();
    match argv[1].as_str() {"kmeans"=>kmeans(&mut out,verify),"kd"=>kd(&mut out,verify),
        "gbdt"=>gbdt(&mut out,verify),"lbfgs"=>lbfgs(&mut out,verify),_=>panic!("unknown workload")}
    writeln!(out,")").unwrap();
}
