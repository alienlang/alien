// Matched contiguous-array, single-thread benchmark reference for Alien textidx.
#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { N=500000, Q=20000, M=20, FIX=N+Q*M+48+128, RANK=128, SAMPLE=16 };

static void *alloc(size_t n, size_t bytes) {
    void *p = calloc(n ? n : 1, bytes);
    if (!p) abort();
    return p;
}

static int32_t *cursors(const int32_t *counts, int k, int ends) {
    int32_t *out = alloc(k, sizeof *out);
    int sum=0;
    for (int i=0; i<k; ++i) {
        out[i] = ends ? sum+counts[i] : sum;
        sum += counts[i];
    }
    return out;
}

static int lms(const uint8_t *s, int i) { return i>0 && s[i] && !s[i-1]; }

static int32_t *induce(const int32_t *x, int n, const uint8_t *s, const int32_t *cnt,
                       int k, const int32_t *at, const int32_t *order, int m) {
    int32_t *sa=alloc(n, sizeof *sa), *tails=cursors(cnt,k,1);
    for (int i=0; i<n; ++i) sa[i]=-1;
    for (int i=m-1; i>=0; --i) { int p=at[order[i]]; sa[--tails[x[p]]]=p; }
    free(tails);
    int32_t *heads=cursors(cnt,k,0);
    for (int i=0; i<n; ++i) { int p=sa[i]-1; if (p>=0 && !s[p]) sa[heads[x[p]]++]=p; }
    free(heads);
    tails=cursors(cnt,k,1);
    for (int i=n-1; i>=0; --i) { int p=sa[i]-1; if (p>=0 && s[p]) sa[--tails[x[p]]]=p; }
    free(tails);
    return sa;
}

static int same_lms(const int32_t *x, const uint8_t *s, int n, int a, int b) {
    for (int j=0; a+j<n && b+j<n && x[a+j]==x[b+j] && s[a+j]==s[b+j]; ++j) {
        if (j && (lms(s,a+j) || lms(s,b+j))) return lms(s,a+j) && lms(s,b+j);
    }
    return 0;
}

static int32_t *sais(const int32_t *x, int n, int k) {
    if (n==1) return alloc(1,sizeof(int32_t));
    uint8_t *s=alloc(n,1); s[n-1]=1;
    for (int i=n-2; i>=0; --i) s[i]=x[i]<x[i+1] || (x[i]==x[i+1] && s[i+1]);
    int m=0; for (int i=1; i<n; ++i) m+=lms(s,i);
    int32_t *at=alloc(m,sizeof *at), *order=alloc(m,sizeof *order), *cnt=alloc(k,sizeof *cnt);
    for (int i=1,j=0; i<n; ++i) if (lms(s,i)) { at[j]=i; order[j]=j; ++j; }
    for (int i=0; i<n; ++i) ++cnt[x[i]];
    int32_t *sa=induce(x,n,s,cnt,k,at,order,m), *names=alloc(n,sizeof *names);
    int name=-1, prev=-1;
    for (int i=0; i<n; ++i) {
        int p=sa[i];
        if (lms(s,p)) {
            if (prev<0 || !same_lms(x,s,n,prev,p)) ++name;
            names[p]=name; prev=p;
        }
    }
    int32_t *reduced=alloc(m,sizeof *reduced);
    for (int i=0; i<m; ++i) reduced[i]=names[at[i]];
    free(names); free(sa);
    if (name+1==m) for (int i=0; i<m; ++i) order[reduced[i]]=i;
    else { free(order); order=sais(reduced,m,name+1); }
    free(reduced);
    sa=induce(x,n,s,cnt,k,at,order,m);
    free(at); free(order); free(cnt); free(s);
    return sa;
}

static int32_t *suffix(const uint8_t *x) {
    int32_t *mapped=alloc(N+1,sizeof *mapped);
    for (int i=0; i<N; ++i) mapped[i]=x[i]+1;
    int32_t *sa=sais(mapped,N+1,257);
    free(mapped);
    return sa;
}

static int32_t *kasai(const uint8_t *x, const int32_t *sa) {
    int32_t *rank=alloc(N,sizeof *rank), *lcp=alloc(N,sizeof *lcp);
    for (int i=0; i<N; ++i) rank[i]=-1;
    for (int i=0; i<N; ++i) {
        int p=sa[i]; assert(p>=0 && p<N && rank[p]<0); rank[p]=i;
    }
    for (int i=1; i<N; ++i) {
        int a=sa[i-1], b=sa[i];
        assert(x[a]<x[b] || (x[a]==x[b] && (a+1==N || (b+1<N && rank[a+1]<rank[b+1]))));
    }
    for (int i=0,k=0; i<N; ++i) {
        if (!rank[i]) { k=0; continue; }
        int j=sa[rank[i]-1];
        while (i+k<N && j+k<N && x[i+k]==x[j+k]) ++k;
        lcp[rank[i]]=k;
        if (k) --k;
    }
    free(rank);
    return lcp;
}

static uint32_t mix(uint32_t h, uint32_t v) { return h*65599u+v; }
static uint32_t digest(uint32_t h, const int32_t *v, int n) {
    for (int i=0; i<n; ++i) h=mix(h,v[i]);
    return mix(h,n);
}
static uint32_t work_sais(const uint8_t *x) {
    int32_t *sa=suffix(x), *lcp=kasai(x,sa+1);
    uint32_t h=digest(digest(0,sa+1,N),lcp,N);
    free(sa); free(lcp);
    return h;
}

typedef struct {
    uint8_t *bwt; int primary, width, start[257], lane[256];
    int32_t *cp, *before, *pos;
    uint32_t *bits;
} Index;

static Index fm_build(const uint8_t *x, const int32_t *sa) {
    Index f={0}; int hist[257]={0};
    f.bwt=alloc(N+1,1);
    for (int i=0; i<=N; ++i) {
        int p=sa[i];
        if (p) { uint8_t b=x[p-1]; f.bwt[i]=b; ++hist[b+1]; }
        else f.primary=i;
    }
    hist[0]=1;
    for (int c=1; c<=256; ++c) {
        f.start[c]=f.start[c-1]+hist[c-1];
        f.lane[c-1]=hist[c] ? f.width++ : -1;
    }
    f.cp=alloc(((N+1)/RANK+1)*f.width,sizeof *f.cp);
    int32_t running[256]={0};
    int blocks=(N+32)/32;
    f.bits=alloc(blocks,sizeof *f.bits); f.before=alloc(blocks,sizeof *f.before);
    f.pos=alloc(1+N/SAMPLE,sizeof *f.pos);
    for (int i=0,j=0; i<=N; ++i) {
        if (i!=f.primary) ++running[f.lane[f.bwt[i]]];
        if ((i+1)%RANK==0) memcpy(f.cp+((i+1)/RANK)*f.width,running,f.width*sizeof *f.cp);
        if (i%32==0) f.before[i/32]=j;
        if (sa[i]%SAMPLE==0) { f.bits[i/32] |= UINT32_C(1)<<(i%32); f.pos[j++]=sa[i]; }
    }
    return f;
}

static int occ(const Index *f, int c, int end) {
    int block=end/RANK, base=block*RANK;
    int n=f->cp[block*f->width+f->lane[c]];
    for (int i=base; i<end; ++i) n+=f->bwt[i]==c;
    return n-(c==0 && f->primary>=base && f->primary<end);
}

static void interval(const Index *f, const uint8_t *q, int *lo, int *hi) {
    *lo=0; *hi=N+1;
    for (int i=M-1; i>=0 && *lo<*hi; --i) {
        int c=q[i]; if (f->lane[c]<0) { *lo=*hi=0; break; }
        *lo=f->start[c+1]+occ(f,c,*lo); *hi=f->start[c+1]+occ(f,c,*hi);
    }
}

static int restore(const Index *f, int row) {
    for (int steps=0;; ++steps) {
        uint32_t bit=UINT32_C(1)<<(row%32), w=f->bits[row/32];
        if (w&bit) return f->pos[f->before[row/32]+__builtin_popcount(w&(bit-1))]+steps;
        int c=f->bwt[row]; row=f->start[c+1]+occ(f,c,row);
    }
}

static void sift(int32_t *v, int root, int n) {
    for (int j=2*root+1; j<n; j=2*root+1) {
        if (j+1<n && v[j+1]>v[j]) ++j;
        if (v[root]>=v[j]) break;
        int t=v[root]; v[root]=v[j]; v[j]=t; root=j;
    }
}
static void sort_positions(int32_t *v,int n) {
    for (int i=n/2-1; i>=0; --i) sift(v,i,n);
    for (int i=n-1; i>0; --i) { int t=v[0]; v[0]=v[i]; v[i]=t; sift(v,0,i); }
}

static uint32_t work_fm(const uint8_t *x) {
    int32_t *sa=suffix(x); Index f=fm_build(x,sa); free(sa);
    uint32_t h=0;
    for (int j=0; j<Q; ++j) {
        const uint8_t *q=x+N+j*M;
        int lo,hi; interval(&f,q,&lo,&hi);
        h=mix(h,hi-lo);
        interval(&f,q,&lo,&hi);
        int32_t *v=alloc(hi-lo,sizeof *v);
        for (int i=lo; i<hi; ++i) v[i-lo]=restore(&f,i);
        sort_positions(v,hi-lo); h=digest(h,v,hi-lo); free(v);
    }
    free(f.bwt); free(f.cp); free(f.bits); free(f.before); free(f.pos);
    return h;
}

static uint32_t work_myers(const uint8_t *x, int m) {
    int words=(m+63)/64, score=m;
    uint64_t top=UINT64_C(1)<<((m-1)%64), vp[2]={UINT64_MAX,UINT64_MAX}, vn[2]={0};
    uint64_t *peq=alloc(256*words,sizeof *peq);
    const uint8_t *q=x+N+Q*M+(m==48 ? 0 : 48);
    for (int i=0; i<m; ++i) peq[q[i]*words+i/64] |= UINT64_C(1)<<(i%64);
    int32_t *scores=alloc(N+1,sizeof *scores); scores[0]=m;
    for (int i=0; i<N; ++i) {
        uint64_t carry=0;
        for (int w=0; w<words; ++w) {
            uint64_t e=peq[x[i]*words+w], v=e|vn[w];
            uint64_t partial=(e&vp[w])+vp[w], sum=partial+(carry&1);
            uint64_t add_out=(partial<vp[w])|(sum<partial);
            uint64_t d0=(sum^vp[w])|e, hp=vn[w]|~(d0|vp[w]), hn=d0&vp[w];
            uint64_t ph=(hp<<1)|((carry>>1)&1), mh=(hn<<1)|(carry>>2);
            carry=add_out|((hp>>62)&2)|((hn>>61)&4);
            vp[w]=mh|~(v|ph); vn[w]=ph&v;
            if (w+1==words) score+=(hp&top ? 1 : 0)-(hn&top ? 1 : 0);
        }
        scores[i+1]=score;
    }
    int best=m,count=0;
    for (int i=0; i<=N; ++i) { if (scores[i]<best) best=scores[i]; if (scores[i]<=4) ++count; }
    int32_t *ends=alloc(count,sizeof *ends), *dist=alloc(count,sizeof *dist);
    for (int i=0,j=0; i<=N; ++i) if (scores[i]<=4) { ends[j]=i; dist[j++]=scores[i]; }
    uint32_t h=digest(digest(mix(0,best),ends,count),dist,count);
    free(ends); free(dist); free(scores); free(peq);
    return h;
}

static uint64_t now(void) {
    struct timespec ts; if (clock_gettime(CLOCK_MONOTONIC,&ts)!=0) abort();
    return (uint64_t)ts.tv_sec*UINT64_C(1000000000)+(uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc!=3) return 2;
    uint8_t *x=alloc(FIX,1); FILE *f=fopen(argv[2],"rb");
    if (!f || fread(x,1,FIX,f)!=FIX || fgetc(f)!=EOF) abort();
    fclose(f);
    uint64_t t=now(); uint32_t h;
    if (!strcmp(argv[1],"sais")) h=work_sais(x);
    else if (!strcmp(argv[1],"fm")) h=work_fm(x);
    else if (!strcmp(argv[1],"myers48")) h=work_myers(x,48);
    else if (!strcmp(argv[1],"myers128")) h=work_myers(x,128);
    else abort();
    uint64_t dt=now()-t;
    printf("CHECK %u %llu\n",(unsigned)h,(unsigned long long)dt);
    free(x);
    return 0;
}
