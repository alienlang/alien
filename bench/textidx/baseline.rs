// Same contiguous SA-IS, Kasai, sampled FM, and native-word Myers workloads as the Alien arm.
use std::{env, fs, time::Instant};

const N: usize = 500_000;
const Q: usize = 20_000;
const M: usize = 20;
const FIX: usize = N + Q * M + 48 + 128;
const RANK: usize = 128;
const SAMPLE: usize = 16;

fn cursors(cnt: &[i32], ends: bool) -> Vec<i32> {
    let mut sum = 0;
    cnt.iter().map(|&c| { let old = sum; sum += c; if ends { sum } else { old } }).collect()
}
fn lms(s: &[u8], i: usize) -> bool { i > 0 && s[i] != 0 && s[i-1] == 0 }

fn induce(x: &[i32], s: &[u8], cnt: &[i32], positions: &[i32], order: &[i32]) -> Vec<i32> {
    let mut sa = vec![-1; x.len()];
    let mut ends = cursors(cnt, true);
    for &i in order.iter().rev() {
        let p = positions[i as usize];
        let c = x[p as usize] as usize;
        ends[c] -= 1;
        sa[ends[c] as usize] = p;
    }
    let mut heads = cursors(cnt, false);
    for i in 0..sa.len() {
        let p = sa[i] - 1;
        if p >= 0 && s[p as usize] == 0 {
            let c = x[p as usize] as usize;
            sa[heads[c] as usize] = p;
            heads[c] += 1;
        }
    }
    let mut ends = cursors(cnt, true);
    for i in (0..sa.len()).rev() {
        let p = sa[i] - 1;
        if p >= 0 && s[p as usize] != 0 {
            let c = x[p as usize] as usize;
            ends[c] -= 1;
            sa[ends[c] as usize] = p;
        }
    }
    sa
}

fn same_lms(x: &[i32], s: &[u8], mut a: usize, mut b: usize) -> bool {
    let mut first = true;
    while a < x.len() && b < x.len() && x[a] == x[b] && s[a] == s[b] {
        if !first && (lms(s,a) || lms(s,b)) { return lms(s,a) && lms(s,b); }
        first = false;
        a += 1; b += 1;
    }
    false
}

fn sais(x: &[i32], k: usize) -> Vec<i32> {
    let n = x.len();
    if n == 1 { return vec![0]; }
    let mut s = vec![0; n]; s[n-1] = 1;
    for i in (0..n-1).rev() { s[i] = (x[i] < x[i+1] || (x[i] == x[i+1] && s[i+1] != 0)) as u8; }
    let m = (1..n).filter(|&i| lms(&s,i)).count();
    let mut positions = Vec::with_capacity(m);
    for i in 1..n { if lms(&s,i) { positions.push(i as i32); } }
    let mut order: Vec<i32> = (0..m as i32).collect();
    let mut cnt = vec![0; k];
    for &c in x { cnt[c as usize] += 1; }
    let sa = induce(x,&s,&cnt,&positions,&order);
    let (mut name, mut prev) = (-1,-1);
    let mut names = vec![0; n];
    for &p in &sa {
        if lms(&s,p as usize) {
            if prev < 0 || !same_lms(x,&s,prev as usize,p as usize) { name += 1; }
            names[p as usize] = name; prev = p;
        }
    }
    let reduced: Vec<i32> = positions.iter().map(|&p| names[p as usize]).collect();
    if name as usize + 1 == m {
        for (i,&c) in reduced.iter().enumerate() { order[c as usize] = i as i32; }
    } else { order = sais(&reduced,name as usize+1); }
    induce(x,&s,&cnt,&positions,&order)
}

fn suffix(x: &[u8]) -> Vec<i32> {
    let mut mapped: Vec<i32> = x.iter().map(|&x| i32::from(x)+1).collect();
    mapped.push(0);
    sais(&mapped,257)
}

fn kasai(x: &[u8], sa: &[i32]) -> Vec<i32> {
    let n = x.len();
    let mut r = vec![-1; n];
    for (i,&p) in sa.iter().enumerate() { let p=p as usize; assert_eq!(r[p],-1); r[p]=i as i32; }
    for pair in sa.windows(2) {
        let (a,b)=(pair[0] as usize,pair[1] as usize);
        assert!(x[a]<x[b] || (x[a]==x[b] && (a+1==n || b+1<n && r[a+1]<r[b+1])));
    }
    let mut lcp = vec![0; n];
    let mut k = 0;
    for i in 0..n {
        let row=r[i] as usize;
        if row == 0 { k=0; continue; }
        let j=sa[row-1] as usize;
        while i+k<n && j+k<n && x[i+k]==x[j+k] { k+=1; }
        lcp[row]=k as i32;
        k=k.saturating_sub(1);
    }
    lcp
}

fn mix(h: u32, v: i32) -> u32 { h.wrapping_mul(65599).wrapping_add(v as u32) }
fn digest(h: u32, v: &[i32]) -> u32 { mix(v.iter().fold(h, |a,&b| mix(a,b)), v.len() as i32) }
fn work_sais(x: &[u8]) -> u32 {
    let sa=suffix(x);
    digest(digest(0,&sa[1..]),&kasai(x,&sa[1..]))
}

struct Index {
    bwt: Vec<u8>, primary: usize, width: usize, start: [usize;257], lane: [i32;256],
    cp: Vec<i32>, before: Vec<i32>, bits: Vec<u32>, pos: Vec<i32>,
}
impl Index {
    fn build(x: &[u8], sa: &[i32]) -> Self {
        let n=sa.len();
        let mut f=Self { bwt:vec![0;n], primary:0, width:0, start:[0;257], lane:[-1;256],
            cp:Vec::new(), before:vec![0;(n+31)/32], bits:vec![0;(n+31)/32], pos:Vec::with_capacity(1+x.len()/SAMPLE) };
        let mut hist=[0;257]; hist[0]=1;
        for (i,&p) in sa.iter().enumerate() {
            if p==0 { f.primary=i; }
            else { let b=x[p as usize-1]; f.bwt[i]=b; hist[b as usize+1]+=1; }
        }
        for c in 1..=256 {
            f.start[c]=f.start[c-1]+hist[c-1];
            if hist[c]!=0 { f.lane[c-1]=f.width as i32; f.width+=1; }
        }
        f.cp=vec![0;(n/RANK+1)*f.width];
        let mut running=[0;256];
        for (i,&p) in sa.iter().enumerate() {
            if i!=f.primary { running[f.lane[f.bwt[i] as usize] as usize]+=1; }
            if (i+1)%RANK==0 {
                let d=(i+1)/RANK*f.width;
                f.cp[d..d+f.width].copy_from_slice(&running[..f.width]);
            }
            if i%32==0 { f.before[i/32]=f.pos.len() as i32; }
            if p as usize%SAMPLE==0 { f.bits[i/32]|=1<<(i%32); f.pos.push(p); }
        }
        f
    }
    fn occ(&self, c: usize, end: usize) -> usize {
        let block=end/RANK; let base=block*RANK;
        let r=self.cp[block*self.width+self.lane[c] as usize] as usize;
        r+self.bwt[base..end].iter().map(|&x| (x as usize==c) as usize).sum::<usize>()
            -(c==0 && self.primary>=base && self.primary<end) as usize
    }
    fn interval(&self, q: &[u8]) -> (usize,usize) {
        let (mut lo,mut hi)=(0,self.bwt.len());
        for &b in q.iter().rev() {
            if lo==hi { break; }
            let c=b as usize;
            if self.lane[c]<0 { return (0,0); }
            lo=self.start[c+1]+self.occ(c,lo); hi=self.start[c+1]+self.occ(c,hi);
        }
        (lo,hi)
    }
    fn restore(&self, mut row: usize) -> i32 {
        let mut steps=0;
        loop {
            let block=row/32; let bit=1u32<<(row%32); let w=self.bits[block];
            if w&bit!=0 { return self.pos[self.before[block] as usize+(w&(bit-1)).count_ones() as usize]+steps; }
            let c=self.bwt[row] as usize;
            row=self.start[c+1]+self.occ(c,row); steps+=1;
        }
    }
}

fn sift(v: &mut [i32], mut root: usize) {
    while 2*root+1<v.len() {
        let mut j=2*root+1;
        if j+1<v.len() && v[j+1]>v[j] { j+=1; }
        if v[root]>=v[j] { break; }
        v.swap(root,j); root=j;
    }
}
fn sort_positions(v: &mut [i32]) {
    for i in (0..v.len()/2).rev() { sift(v,i); }
    for i in (1..v.len()).rev() { v.swap(0,i); sift(&mut v[..i],0); }
}
fn work_fm(blob: &[u8]) -> u32 {
    let x=&blob[..N];
    let f=Index::build(x,&suffix(x));
    let mut h=0;
    for q in blob[N..N+Q*M].chunks_exact(M) {
        let (lo,hi)=f.interval(q);
        h=mix(h,(hi-lo) as i32);
        let (lo,hi)=f.interval(q);
        let mut out:Vec<i32>=(lo..hi).map(|i| f.restore(i)).collect();
        sort_positions(&mut out); h=digest(h,&out);
    }
    h
}

fn work_myers(x: &[u8], pattern: &[u8]) -> u32 {
    let m=pattern.len(); let words=(m+63)/64; let top=1u64<<((m-1)%64);
    let mut peq=vec![0;256*words];
    for (i,&c) in pattern.iter().enumerate() { peq[c as usize*words+i/64] |= 1u64<<(i%64); }
    let mut vp=[u64::MAX;2]; let mut vn=[0u64;2];
    let mut score=m as i32;
    let mut scores=vec![score;x.len()+1];
    for (i,&b) in x.iter().enumerate() {
        let mut carry=0u64;
        for w in 0..words {
            let e=peq[b as usize*words+w]; let v=e|vn[w];
            let (partial,c1)=(e&vp[w]).overflowing_add(vp[w]);
            let (sum,c2)=partial.overflowing_add(carry&1);
            let d0=(sum^vp[w])|e; let hp=vn[w]|!(d0|vp[w]); let hn=d0&vp[w];
            let ph=(hp<<1)|((carry>>1)&1); let mh=(hn<<1)|(carry>>2);
            carry=u64::from(c1|c2)|((hp>>62)&2)|((hn>>61)&4);
            vp[w]=mh|!(v|ph); vn[w]=ph&v;
            if w+1==words { score+=(hp&top!=0) as i32-(hn&top!=0) as i32; }
        }
        scores[i+1]=score;
    }
    let (mut best,mut count)=(m as i32,0);
    for &s in &scores { best=best.min(s); count+=(s<=4) as usize; }
    let (mut ends,mut dist)=(Vec::with_capacity(count),Vec::with_capacity(count));
    for (i,&s) in scores.iter().enumerate() { if s<=4 { ends.push(i as i32); dist.push(s); } }
    digest(digest(mix(0,best),&ends),&dist)
}

fn main() {
    let args:Vec<String>=env::args().collect();
    assert_eq!(args.len(),3);
    let x=fs::read(&args[2]).expect("fixture");
    assert_eq!(x.len(),FIX);
    let start=Instant::now();
    let hash=match args[1].as_str() {
        "sais"=>work_sais(&x[..N]), "fm"=>work_fm(&x),
        "myers48"=>work_myers(&x[..N],&x[N+Q*M..N+Q*M+48]),
        "myers128"=>work_myers(&x[..N],&x[N+Q*M+48..]),
        _=>panic!("unknown workload"),
    };
    println!("CHECK {} {}",hash,start.elapsed().as_nanos());
}
