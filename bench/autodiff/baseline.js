// Specialized Node reference: reverse chain, mixed dual numbers, and analytic-Jacobian LM.
'use strict';
const point = (i,k) => ((17*i+3*k)%31-15)/32;
const quant = (x,i) => Math.trunc(1e5*x+(x<0 ? -.5 : .5))*(1+i%17);
function gradient() {
  const x=new Float64Array(1000), g=new Float64Array(1000);
  const r=new Float64Array(999), c=new Float64Array(999);
  let sum=0;
  for (let k=0;k<500;k++) {
    for (let i=0;i<1000;i++) x[i]=point(i,k);
    g.fill(0);
    for (let i=0;i<999;i++) { r[i]=x[i+1]-x[i]*x[i]; c[i]=Math.cos(x[i]); }
    for (let i=998;i>=0;i--) {
      const d=200*r[i]; g[i+1]+=d; g[i]+=(-2*x[i])*d-2*(1-x[i])+c[i];
    }
    for (let i=0;i<1000;i++) sum+=quant(g[i],i);
  }
  return sum;
}
const add = (x,y) => [x[0]+y[0],x[1]+y[1],x[2]+y[2],x[3]+y[3]];
const sub = (x,y) => [x[0]-y[0],x[1]-y[1],x[2]-y[2],x[3]-y[3]];
const mul = (x,y) => [x[0]*y[0],x[1]*y[0]+x[0]*y[1],x[2]*y[0]+x[0]*y[2],x[3]*y[0]+x[0]*y[3]+x[1]*y[2]+x[2]*y[1]];
function sine(x) {
  const s=Math.sin(x[0]),c=Math.cos(x[0]);
  return [s,c*x[1],c*x[2],c*x[3]-s*x[1]*x[2]];
}
function hessian() {
  let sum=0;
  const one=[1,0,0,0], hundred=[100,0,0,0];
  for (let a=0;a<50;a++) for (let b=a;b<50;b++) {
    let acc=[0,0,0,0];
    for (let i=0;i<49;i++) {
      const x=[point(i,7),+(i===a),+(i===b),0], y=[point(i+1,7),+(i+1===a),+(i+1===b),0];
      const r=sub(y,mul(x,x)), q=sub(one,x);
      acc=add(acc,add(add(mul(hundred,mul(r,r)),mul(q,q)),sine(x)));
    }
    sum+=quant(acc[3],50*a+b);
    if (a!==b) sum+=quant(acc[3],50*b+a);
  }
  return sum;
}
function sample(p,t,g) {
  const u=t-p[1], e=Math.exp(g ? -1.3*(u*u) : -p[1]*t);
  return [p[0]*e+(p[2]+p[3]*t),[e,p[0]*e*(g ? 2.6*u : -t),1,t]];
}
function model(p,g,y,linear) {
  const grad=new Float64Array(4), a=new Float64Array(16);
  let cost=0;
  for (let i=0;i<200;i++) {
    const [v,j]=sample(p,i/199,g), r=v-y[i]; cost+=(.5*r)*r;
    if (linear) for (let k=0;k<4;k++) {
      grad[k]+=j[k]*r;
      for (let b=0;b<4;b++) a[4*k+b]+=j[k]*j[b];
    }
  }
  return [cost,grad,a];
}
function solve(a,g,mu) {
  const l=new Float64Array(16), d=new Float64Array(4);
  for (let i=0;i<4;i++) for (let j=0;j<=i;j++) {
    let v=a[4*i+j]; if (i===j) v+=mu*v;
    for (let k=0;k<j;k++) v-=l[4*i+k]*l[4*j+k];
    if (i===j) { if (!(v>0)) return null; l[4*i+j]=Math.sqrt(v); }
    else l[4*i+j]=v/l[5*j];
  }
  for (let i=0;i<4;i++) {
    let v=-g[i]; for (let j=0;j<i;j++) v-=l[4*i+j]*d[j]; d[i]=v/l[5*i];
  }
  for (let i=3;i>=0;i--) {
    let v=d[i]; for (let j=i+1;j<4;j++) v-=l[4*j+i]*d[j]; d[i]=v/l[5*i];
  }
  return d;
}
function fit() {
  let sum=0;
  for (let k=0;k<100;k++) {
    const truth=[2+.002*k,.7+.001*k,.2+.001*k,-.1+.0005*k], g=k%2;
    const y=Float64Array.from({length:200},(_,i)=>sample(truth,i/199,g)[0]);
    let x=[1.8,.6,.35,-.06],mu=1e-3,nu=2,cost=0;
    for (let it=0;it<200;it++) {
      const [c,grad,a]=model(x,g,y,true); cost=c;
      if (grad.every(v=>Math.abs(v)<=1e-12)) break;
      for (let retry=0;retry<30;retry++) {
        const d=solve(a,grad,mu);
        if (d!==null) {
          const trial=x.map((v,i)=>v+d[i]);
          for (let i=0;i<4;i++) d[i]=trial[i]-x[i];
          let pred=0;
          for (let i=0;i<4;i++) {
            pred-=grad[i]*d[i];
            for (let b=0;b<4;b++) pred-=.5*d[i]*a[4*i+b]*d[b];
          }
          const actual=cost-model(trial,g,y,false)[0];
          if (pred>0 && actual>0) {
            const v=2*Math.min(1,actual/pred)-1;
            mu=Math.max(1e-30,mu*Math.max(1/3,1-v*v*v)); nu=2; x=trial; break;
          }
        }
        mu*=nu; nu*=2; if (mu>1e30) break;
      }
      if (mu>1e30) break;
    }
    if (!(cost<1e-15)) throw new Error('fit failed');
    for (let i=0;i<4;i++) sum+=quant(x[i],i);
  }
  return sum;
}
const name=process.argv[2];
const work={gradient,hessian,fit}[name];
if (typeof work!=='function') throw new Error('unknown workload');
const start=process.hrtime.bigint();
const sum=work();
console.log(`${name} ${process.hrtime.bigint()-start} ${sum}`);
