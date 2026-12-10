// Specialized Rust reference: reverse chain, mixed dual numbers, and analytic-Jacobian LM.
use std::time::Instant;

fn point(i: usize, k: usize) -> f64 { (((17*i+3*k)%31) as f64-15.)/32. }
fn quant(x: f64, i: usize) -> i64 { (1e5*x).round() as i64 * (1+i%17) as i64 }
fn gradient() -> i64 {
    let mut sum=0;
    for k in 0..500 {
        let x: [f64;1000]=std::array::from_fn(|i|point(i,k));
        let r: [f64;999]=std::array::from_fn(|i|x[i+1]-x[i]*x[i]);
        let c: [f64;999]=std::array::from_fn(|i|x[i].cos());
        let mut g=[0.;1000];
        for i in (0..999).rev() {
            let d=200.*r[i];
            g[i+1]+=d; g[i]+=(-2.*x[i])*d-2.*(1.-x[i])+c[i];
        }
        for (i,&v) in g.iter().enumerate() { sum+=quant(v,i); }
    }
    sum
}

#[derive(Clone,Copy)]
struct Dual { v:f64, a:f64, b:f64, m:f64 }
impl Dual {
    fn seed(v:f64,a:bool,b:bool)->Self { Self{v,a:(a as u8) as f64,b:(b as u8) as f64,m:0.} }
    fn add(self,y:Self)->Self { Self{v:self.v+y.v,a:self.a+y.a,b:self.b+y.b,m:self.m+y.m} }
    fn sub(self,y:Self)->Self { self.add(Self{v:-y.v,a:-y.a,b:-y.b,m:-y.m}) }
    fn mul(self,y:Self)->Self { Self{v:self.v*y.v,a:self.a*y.v+self.v*y.a,b:self.b*y.v+self.v*y.b,
        m:self.m*y.v+self.v*y.m+self.a*y.b+self.b*y.a} }
    fn sin(self)->Self {
        let (s,c)=self.v.sin_cos(); Self{v:s,a:c*self.a,b:c*self.b,m:c*self.m-s*self.a*self.b}
    }
}
fn hessian() -> i64 {
    let mut sum=0;
    let one=Dual::seed(1.,false,false);
    let hundred=Dual::seed(100.,false,false);
    for a in 0..50 { for b in a..50 {
        let mut acc=Dual::seed(0.,false,false);
        for i in 0..49 {
            let x=Dual::seed(point(i,7),i==a,i==b);
            let y=Dual::seed(point(i+1,7),i+1==a,i+1==b);
            let r=y.sub(x.mul(x)); let q=one.sub(x);
            acc=acc.add(hundred.mul(r.mul(r)).add(q.mul(q)).add(x.sin()));
        }
        sum+=quant(acc.m,50*a+b);
        if a!=b { sum+=quant(acc.m,50*b+a); }
    }}
    sum
}

fn sample(p:[f64;4], t:f64, g:bool) -> (f64,[f64;4]) {
    let u=t-p[1]; let e=(if g {-1.3*(u*u)} else {-p[1]*t}).exp();
    (p[0]*e+(p[2]+p[3]*t),[e,p[0]*e*(if g {2.6*u} else {-t}),1.,t])
}
fn model(p:[f64;4],g:bool,y:&[f64;200],linear:bool) -> (f64,[f64;4],[[f64;4];4]) {
    let (mut cost,mut grad,mut a)=(0.,[0.;4],[[0.;4];4]);
    for (i,&yi) in y.iter().enumerate() {
        let (v,j)=sample(p,i as f64/199.,g); let r=v-yi; cost+=(0.5*r)*r;
        if linear { for k in 0..4 {
            grad[k]+=j[k]*r; for b in 0..4 { a[k][b]+=j[k]*j[b]; }
        }}
    }
    (cost,grad,a)
}
fn solve(a:[[f64;4];4],g:[f64;4],mu:f64) -> Option<[f64;4]> {
    let mut l=[[0.;4];4];
    for i in 0..4 { for j in 0..=i {
        let mut v=a[i][j]; if i==j { v+=mu*a[i][i]; }
        for k in 0..j { v-=l[i][k]*l[j][k]; }
        if i==j { if v<=0. || !v.is_finite() { return None; } l[i][j]=v.sqrt(); }
        else { l[i][j]=v/l[j][j]; }
    }}
    let mut d=[0.;4];
    for i in 0..4 {
        let mut v=-g[i]; for j in 0..i { v-=l[i][j]*d[j]; }
        d[i]=v/l[i][i];
    }
    for i in (0..4).rev() {
        let mut v=d[i]; for j in i+1..4 { v-=l[j][i]*d[j]; }
        d[i]=v/l[i][i];
    }
    Some(d)
}
fn fit() -> i64 {
    let mut sum=0;
    for k in 0..100 {
        let f=k as f64; let g=k%2!=0;
        let p=[2.+0.002*f,0.7+0.001*f,0.2+0.001*f,-0.1+0.0005*f];
        let y=std::array::from_fn(|i|sample(p,i as f64/199.,g).0);
        let (mut x,mut mu,mut nu,mut cost)=([1.8,0.6,0.35,-0.06],1e-3,2.,0.);
        for _ in 0..200 {
            let (c,grad,a)=model(x,g,&y,true); cost=c;
            if grad.iter().all(|v|v.abs()<=1e-12) { break; }
            for _ in 0..30 {
                if let Some(mut d)=solve(a,grad,mu) {
                    let trial=std::array::from_fn(|i|x[i]+d[i]);
                    for i in 0..4 { d[i]=trial[i]-x[i]; }
                    let mut pred=0.;
                    for i in 0..4 {
                        pred-=grad[i]*d[i];
                        for b in 0..4 { pred-=0.5*d[i]*a[i][b]*d[b]; }
                    }
                    let actual=cost-model(trial,g,&y,false).0;
                    if pred>0. && actual>0. {
                        let v=2.*(actual/pred).min(1.)-1.;
                        mu=(mu*(1.-v*v*v).max(1./3.)).max(1e-30); nu=2.; x=trial; break;
                    }
                }
                mu*=nu; nu*=2.; if mu>1e30 { break; }
            }
            if mu>1e30 { break; }
        }
        assert!(cost<1e-15,"fit failed");
        for (i,&v) in x.iter().enumerate() { sum+=quant(v,i); }
    }
    sum
}
fn main() {
    let name=std::env::args().nth(1).expect("workload");
    let t=Instant::now();
    let sum=match name.as_str() { "gradient"=>gradient(),"hessian"=>hessian(),"fit"=>fit(),_=>panic!("unknown workload") };
    println!("{} {} {}",name,t.elapsed().as_nanos(),sum);
}
