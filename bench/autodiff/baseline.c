// Specialized C reference: reverse chain, mixed dual numbers, and analytic-Jacobian LM.
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double point(int i, int k) { return ((17*i+3*k)%31-15)/32.; }
static int64_t quant(double x, int i) { return (int64_t)round(1e5*x)*(1+i%17); }

static int64_t gradient(void) {
    double x[1000], r[999], c[999], g[1000];
    int64_t sum=0;
    for(int k=0;k<500;k++) {
        for(int i=0;i<1000;i++) { x[i]=point(i,k); g[i]=0.; }
        for(int i=0;i<999;i++) { r[i]=x[i+1]-x[i]*x[i]; c[i]=cos(x[i]); }
        for(int i=998;i>=0;i--) {
            double d=200.*r[i];
            g[i+1]+=d; g[i]+=(-2.*x[i])*d-2.*(1.-x[i])+c[i];
        }
        for(int i=0;i<1000;i++) sum+=quant(g[i],i);
    }
    return sum;
}

typedef struct { double v,a,b,m; } Dual;
static Dual seed(double v,double a,double b) { return (Dual){v,a,b,0}; }
static Dual add(Dual x,Dual y) { return (Dual){x.v+y.v,x.a+y.a,x.b+y.b,x.m+y.m}; }
static Dual sub(Dual x,Dual y) { return add(x,(Dual){-y.v,-y.a,-y.b,-y.m}); }
static Dual mul(Dual x,Dual y) {
    return (Dual){x.v*y.v,x.a*y.v+x.v*y.a,x.b*y.v+x.v*y.b,x.m*y.v+x.v*y.m+x.a*y.b+x.b*y.a};
}
static Dual sine(Dual x) { double s=sin(x.v),c=cos(x.v); return (Dual){s,c*x.a,c*x.b,c*x.m-s*x.a*x.b}; }

static int64_t hessian(void) {
    int64_t sum=0;
    for(int a=0;a<50;a++) for(int b=a;b<50;b++) {
        Dual acc=seed(0,0,0);
        for(int i=0;i<49;i++) {
            Dual x=seed(point(i,7),i==a,i==b), y=seed(point(i+1,7),i+1==a,i+1==b);
            Dual r=sub(y,mul(x,x)), q=sub(seed(1,0,0),x);
            acc=add(acc,add(add(mul(seed(100,0,0),mul(r,r)),mul(q,q)),sine(x)));
        }
        sum+=quant(acc.m,50*a+b);
        if(a!=b) sum+=quant(acc.m,50*b+a);
    }
    return sum;
}

static double sample(const double p[4],double t,int gaussian,double j[4]) {
    double u=t-p[1], e=exp(gaussian ? -1.3*(u*u) : -p[1]*t);
    j[0]=e; j[1]=p[0]*e*(gaussian ? 2.6*u : -t); j[2]=1.; j[3]=t;
    return p[0]*e+(p[2]+p[3]*t);
}

static double model(const double p[4],int g,const double y[200],double grad[4],double gram[4][4],int linear) {
    memset(grad,0,4*sizeof(double)); memset(gram,0,16*sizeof(double));
    double cost=0.;
    for(int i=0;i<200;i++) {
        double j[4], r=sample(p,i/199.,g,j)-y[i];
        cost+=(.5*r)*r;
        if(linear) for(int a=0;a<4;a++) {
            grad[a]+=j[a]*r;
            for(int b=0;b<4;b++) gram[a][b]+=j[a]*j[b];
        }
    }
    return cost;
}

static int solve(double a[4][4],double g[4],double lambda,double d[4]) {
    double l[4][4]={{0}};
    for(int i=0;i<4;i++) for(int j=0;j<=i;j++) {
        double s=a[i][j];
        if(i==j) s+=lambda*a[i][i];
        for(int k=0;k<j;k++) s-=l[i][k]*l[j][k];
        if(i==j) { if(!(s>0.)) return 0; l[i][j]=sqrt(s); }
        else l[i][j]=s/l[j][j];
    }
    for(int i=0;i<4;i++) {
        double s=-g[i];
        for(int j=0;j<i;j++) s-=l[i][j]*d[j];
        d[i]=s/l[i][i];
    }
    for(int i=3;i>=0;i--) {
        double s=d[i];
        for(int j=i+1;j<4;j++) s-=l[j][i]*d[j];
        d[i]=s/l[i][i];
    }
    return 1;
}

static int64_t fit(void) {
    int64_t sum=0;
    for(int k=0;k<100;k++) {
        double truth[]={2.+.002*k,.7+.001*k,.2+.001*k,-.1+.0005*k};
        double x[]={1.8,.6,.35,-.06}, y[200], j[4], lambda=1e-3,nu=2.,cost=0.;
        int g=k%2;
        for(int i=0;i<200;i++) y[i]=sample(truth,i/199.,g,j);
        for(int iter=0;iter<200;iter++) {
            double grad[4],a[4][4];
            cost=model(x,g,y,grad,a,1);
            double gn=0.;
            for(int i=0;i<4;i++) gn=fmax(gn,fabs(grad[i]));
            if(gn<=1e-12) break;
            for(int retry=0;retry<30;retry++) {
                double d[4],trial[4],unused[4],unused_a[4][4];
                if(solve(a,grad,lambda,d)) {
                    for(int i=0;i<4;i++) { trial[i]=x[i]+d[i]; d[i]=trial[i]-x[i]; }
                    double pred=0.;
                    for(int i=0;i<4;i++) {
                        pred-=grad[i]*d[i];
                        for(int b=0;b<4;b++) pred-=.5*d[i]*a[i][b]*d[b];
                    }
                    double actual=cost-model(trial,g,y,unused,unused_a,0);
                    if(pred>0. && actual>0.) {
                        double v=2.*fmin(1.,actual/pred)-1.;
                        lambda=fmax(1e-30,lambda*fmax(1./3.,1.-v*v*v));
                        nu=2.; memcpy(x,trial,sizeof x); break;
                    }
                }
                lambda*=nu; nu*=2.;
                if(lambda>1e30) break;
            }
            if(lambda>1e30) break;
        }
        if(!(cost<1e-15)) { fputs("fit failed\n",stderr); exit(2); }
        for(int i=0;i<4;i++) sum+=quant(x[i],i);
    }
    return sum;
}

static int64_t now(void) {
    struct timespec ts;
    if(clock_gettime(CLOCK_MONOTONIC,&ts)) abort();
    return 1000000000LL*ts.tv_sec+ts.tv_nsec;
}

int main(int argc,char **argv) {
    if(argc!=2) return 2;
    int64_t start=now(), sum;
    if(!strcmp(argv[1],"gradient")) sum=gradient();
    else if(!strcmp(argv[1],"hessian")) sum=hessian();
    else if(!strcmp(argv[1],"fit")) sum=fit();
    else return 2;
    printf("%s %lld %lld\n",argv[1],(long long)(now()-start),(long long)sum);
    return 0;
}
