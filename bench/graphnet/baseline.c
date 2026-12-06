/* Independent libc-only C references for graph, CIDR and URI. */
#define _DEFAULT_SOURCE
#include <arpa/inet.h>
#include <assert.h>
#include <ctype.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define NIL UINT32_MAX

typedef struct { unsigned char *p; size_t n, cap; } Buffer;
static void fail(const char *s) { fputs(s, stderr); fputc('\n', stderr); exit(1); }
static void *mem(size_t n, size_t size) {
    void *p = calloc(n ? n : 1, size);
    if (!p) fail("allocation failed");
    return p;
}
static void append(Buffer *b, const void *p, size_t n) {
    if (!n) return;
    if (b->n + n > b->cap) {
        b->cap = (b->n + n) * 2 + 128;
        b->p = realloc(b->p, b->cap);
        if (!b->p) fail("allocation failed");
    }
    memcpy(b->p + b->n, p, n); b->n += n;
}
static uint32_t ld(const unsigned char *b) {
    return b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16 | (uint32_t)b[3] << 24;
}
static void u32(Buffer *b, uint32_t n) {
    const unsigned char x[] = {n, n >> 8, n >> 16, n >> 24}; append(b, x, 4);
}
#include "../exp_xlang/uri_c.h"

typedef struct { uint32_t u,v,w; } Edge;
typedef struct { uint32_t *off,*to,*cap,*ids,k; } CSR;
static CSR build(uint32_t n, const Edge *es, size_t m, bool dag, bool residual) {
    uint32_t *off=mem(n+1,sizeof *off);
    for (size_t i=0;i<m;i++) {
        Edge e=es[i]; if (!dag || e.u<e.v) off[e.u+1]++; if (residual) off[e.v+1]++;
    }
    for (uint32_t i=1;i<=n;i++) off[i]+=off[i-1];
    uint32_t k=off[n], *next=mem(n,sizeof *next);
    memcpy(next,off,n*sizeof *off);
    CSR g={off,mem(k,4),mem(k,4),residual?mem(k,4):NULL,k};
    for (size_t i=0;i<m;i++) {
        Edge e=es[i]; if (dag && e.u>=e.v) continue;
        uint32_t p=next[e.u]++;
        if (residual) {
            g.ids[p]=2*i; g.to[2*i]=e.v; g.cap[2*i]=e.w;
            g.ids[next[e.v]++]=2*i+1; g.to[2*i+1]=e.u;
        } else { g.to[p]=e.v; g.cap[p]=e.w; }
    }
    free(next); return g;
}
static void free_graph(CSR g) { free(g.off); free(g.to); free(g.cap); free(g.ids); }

typedef struct { uint64_t *a; size_t len; } Heap;
static void push(Heap *h, uint64_t x) {
    size_t i=h->len++;
    while (i) { size_t p=(i-1)/2; if (h->a[p]<=x) break; h->a[i]=h->a[p]; i=p; }
    h->a[i]=x;
}
static uint64_t pop(Heap *h) {
    uint64_t min=h->a[0], x=h->a[--h->len]; size_t i=0;
    while (2*i+1<h->len) {
        size_t j=2*i+1; if (j+1<h->len && h->a[j+1]<h->a[j]) j++;
        if (x<=h->a[j]) break;
        h->a[i]=h->a[j]; i=j;
    }
    h->a[i]=x; return min;
}
static void paths(Buffer *b, uint32_t n, CSR g, bool weighted) {
    uint32_t *d=mem(n,4), *p=mem(n,4);
    for (uint32_t u=0;u<n;u++) d[u]=p[u]=NIL;
    d[0]=0;
    if (weighted) {
        Heap h={mem((size_t)g.k+1,8),1};
        while (h.len) {
            uint64_t x=pop(&h); uint32_t u=x, dist=x>>32;
            if (d[u]!=dist) continue;
            for (uint32_t i=g.off[u];i<g.off[u+1];i++) {
                uint32_t v=g.to[i], z=dist+g.cap[i];
                if (z<d[v]) { d[v]=z; p[v]=u; push(&h,(uint64_t)z<<32|v); }
            }
        }
        free(h.a);
    } else {
        uint32_t *q=mem(n,4);
        for (uint32_t h=0,t=1;h<t;) {
            uint32_t u=q[h++];
            for (uint32_t i=g.off[u];i<g.off[u+1];i++) {
                uint32_t v=g.to[i]; if (d[v]==NIL) { d[v]=d[u]+1; p[v]=u; q[t++]=v; }
            }
        }
        free(q);
    }
    for (uint32_t u=0;u<n;u++) u32(b,d[u]);
    for (uint32_t u=0;u<n;u++) u32(b,p[u]);
    free(d); free(p);
}
static uint32_t min32(uint32_t a,uint32_t b) { return a<b?a:b; }
static void tarjan(Buffer *b,uint32_t n,CSR g) {
    uint32_t *seen=mem(n,4), *low=mem(n,4), *id=mem(n,4), *active=mem(n,4), *vertex=mem(n,4), *cursor=mem(n,4);
    for (uint32_t i=0;i<n;i++) seen[i]=id[i]=NIL;
    uint32_t a=0, clock=0, sp=0;
    for (uint32_t start=0;start<n;start++) {
        if (seen[start]!=NIL) continue;
        seen[start]=low[start]=clock++; active[a++]=start; vertex[sp]=start; cursor[sp++]=g.off[start];
        while (sp) {
            uint32_t u=vertex[sp-1], i=cursor[sp-1];
            if (i<g.off[u+1]) {
                uint32_t v=g.to[i]; cursor[sp-1]++;
                if (seen[v]==NIL) { seen[v]=low[v]=clock++; active[a++]=v; vertex[sp]=v; cursor[sp++]=g.off[v]; }
                else if (id[v]==NIL) low[u]=min32(low[u],seen[v]);
            } else {
                if (--sp) { uint32_t p=vertex[sp-1]; low[p]=min32(low[p],low[u]); }
                if (low[u]==seen[u]) {
                    uint32_t t=a-1,k=active[t]; while (active[t]!=u) k=min32(k,active[--t]);
                    while (a>t) id[active[--a]]=k;
                }
            }
        }
    }
    for (uint32_t u=0;u<n;u++) u32(b,id[u]);
    free(seen);free(low);free(id);free(active);free(vertex);free(cursor);
}
static void topo(Buffer *b,uint32_t n,CSR g) {
    Heap h={mem(n,8),0}; uint32_t *d=mem(n,4);
    for (uint32_t i=0;i<g.k;i++) d[g.to[i]]++;
    for (uint32_t u=0;u<n;u++) if (!d[u]) h.a[h.len++]=u;
    for (uint32_t j=0;j<n;j++) {
        if (!h.len) fail("cycle in DAG");
        uint32_t u=pop(&h); u32(b,u);
        for (uint32_t i=g.off[u];i<g.off[u+1];i++) if (!--d[g.to[i]]) push(&h,g.to[i]);
    }
    free(d);free(h.a);
}
static int weightcmp(const void *a,const void *b) {
    uint32_t x=((const Edge *)a)->w,y=((const Edge *)b)->w; return (x>y)-(x<y);
}
static uint32_t root(uint32_t *p,uint32_t v) { while (p[v]!=v) { p[v]=p[p[v]]; v=p[v]; } return v; }
static void mst(Buffer *b,uint32_t n,Edge *es,size_t m) {
    qsort(es,m,sizeof *es,weightcmp);
    uint32_t *p=mem(n,4), *size=mem(n,4), total=0,count=n;
    for (uint32_t i=0;i<n;i++) p[i]=i,size[i]=1;
    for (size_t i=0;i<m;i++) {
        uint32_t a=root(p,es[i].u),z=root(p,es[i].v);
        if (a==z) continue;
        if (size[a]<size[z]) { uint32_t t=a;a=z;z=t; }
        p[z]=a; size[a]+=size[z]; total+=es[i].w; if (--count==1) break;
    }
    u32(b,total);u32(b,count);free(p);free(size);
}
static uint32_t flow(uint32_t n,CSR g) {
    uint32_t *lev=mem(n,4), *q=mem(n,4), *cur=mem(n,4), *path=mem(n,4), total=0;
    for (;;) {
        for (uint32_t u=0;u<n;u++) lev[u]=NIL;
        q[0]=lev[0]=0;
        for (uint32_t h=0,t=1;h<t;) {
            uint32_t u=q[h++];
            for (uint32_t i=g.off[u];i<g.off[u+1];i++) {
                uint32_t e=g.ids[i], v=g.to[e];
                if (lev[v]==NIL && g.cap[e]) { lev[v]=lev[u]+1; q[t++]=v; }
            }
        }
        if (lev[n-1]==NIL) break;
        memcpy(cur,g.off,n*sizeof *cur);
        for (uint32_t d=0,u=0;;) {
            if (u==n-1) {
                uint32_t x=NIL;
                for (uint32_t i=0;i<d;i++) x=min32(x,g.cap[path[i]]);
                for (uint32_t i=0;i<d;i++) { uint32_t e=path[i]; g.cap[e]-=x;g.cap[e^1]+=x; }
                total+=x;d=u=0;
            } else if (cur[u]==g.off[u+1]) {
                lev[u]=NIL;if (!d) break;
                u=g.to[path[--d]^1];cur[u]++;
            } else {
                uint32_t e=g.ids[cur[u]],v=g.to[e];
                if (lev[v]==lev[u]+1 && g.cap[e]) { path[d++]=e;u=v; }
                else cur[u]++;
            }
        }
    }
    free(lev);free(q);free(cur);free(path);return total;
}
static Buffer graph(const char *w,Buffer raw) {
    uint32_t n=ld(raw.p);size_t m=(raw.n-4)/12;
    Edge *es=mem(m,sizeof *es);
    for (size_t i=0;i<m;i++) { const unsigned char *p=raw.p+4+12*i; es[i]=(Edge){ld(p),ld(p+4),ld(p+8)}; }
    Buffer b={0};
    if (!strcmp(w,"mst")) mst(&b,n,es,m);
    else {
        bool dag=!strcmp(w,"topo"), mf=!strcmp(w,"flow");CSR g=build(n,es,m,dag,mf);
        if (mf) u32(&b,flow(n,g)); else if (dag) topo(&b,n,g);
        else if (!strcmp(w,"scc")) tarjan(&b,n,g); else paths(&b,n,g,!strcmp(w,"dijkstra"));
        free_graph(g);
    }
    free(es);return b;
}

static unsigned hex(unsigned char c) { return c<='9'?c-'0':tolower(c)-'a'+10; }
static bool unreserved(unsigned char c) { return isalnum(c)||c=='-'||c=='.'||c=='_'||c=='~'; }
static void pct(Buffer *b,unsigned char c) { static const char h[]="0123456789ABCDEF"; const char s[]={'%',h[c>>4],h[c&15]}; append(b,s,3); }
static void normalize(Buffer *b,Span s) {
    for (size_t i=0;i<s.n;i++) {
        unsigned char c=s.p[i];
        if (c=='%') { c=16*hex(s.p[i+1])+hex(s.p[i+2]);i+=2; if (!unreserved(c)) { pct(b,c);continue; } }
        append(b,&c,1);
    }
}
static void form(Buffer *b,Span q) {
    for (size_t i=1;i<q.n;i++) {
        unsigned char c=q.p[i];
        if (c=='&'||c=='=') { append(b,&c,1);continue; }
        if (c=='+') c=' '; else if (c=='%') { c=16*hex(q.p[i+1])+hex(q.p[i+2]);i+=2; }
        if (c==' ') append(b,"+",1);
        else if (isalnum(c)||c=='-'||c=='.'||c=='*'||c=='_') append(b,&c,1);
        else pct(b,c);
    }
}
static Buffer uri_work(Buffer raw) {
    Buffer b={0}, normal={0}, path={0}, pairs={0}; Span lines={raw.p,raw.n};
    while (lines.n) {
        size_t e=uri_find(lines,'\n');Span line={lines.p,e};size_t split=uri_find(line,'\t');
        Uri u=uri_read((Span){line.p,split}); Span ref=uri_suffix(line,split+1);
        normal.n=path.n=0;
        Span auth=u.authority; if (auth.n>=4&&!memcmp(auth.p+auth.n-4,":443",4)) auth.n-=4;
        for (size_t i=0;i<u.scheme.n;i++) { unsigned char c=tolower(u.scheme.p[i]);append(&normal,&c,1); }
        for (size_t i=0;i<auth.n;i++) { unsigned char c=tolower(auth.p[i]);append(&normal,&c,1); }
        normalize(&path,u.path); uri_dots(&normal,(Span){path.p,path.n}); normalize(&normal,u.query);normalize(&normal,u.fragment);
        append(&b,normal.p,normal.n);append(&b,"\t",1);
        // Reuse the repo's reference resolver, and use the same parse/resolve inputs as the other arms.
        pairs.n=0; append(&pairs,normal.p,normal.n);append(&pairs,"\t",1);append(&pairs,ref.p,ref.n);append(&pairs,"\n",1);
        Buffer resolved=url_lines(pairs);append(&b,resolved.p,resolved.n-1);free(resolved.p);
        append(&b,"\t",1);form(&b,u.query);append(&b,"\n",1);lines=uri_suffix(lines,e+1);
    }
    free(path.p);free(normal.p);free(pairs.p);return b;
}

typedef struct { uint32_t w,a[4],k,id; } Net;
static Net parse_net(char *s,Net *addr) {
    char *slash=strchr(s,'/'); if (!slash) fail("missing network prefix"); *slash=0;
    Net v={0};unsigned char bytes[16]={0};
    v.w=strchr(s,':')?128:32; v.k=strtoul(slash+1,NULL,10);
    if (v.k>v.w || inet_pton(v.w==32?AF_INET:AF_INET6,s,bytes)!=1) fail("invalid address");
    for (unsigned i=0;i<v.w/32;i++) {uint32_t q;memcpy(&q,bytes+4*i,4);v.a[i]=ntohl(q);}
    if (addr) *addr=v;
    return v;
}
static Net masked(Net a,uint32_t k) {
    a.k=k;
    for (uint32_t i=0;i<4;i++) {
        if (k<=32*i) a.a[i]=0;
        else if (k<32*(i+1)) a.a[i]&=NIL<<(32*(i+1)-k);
    }
    return a;
}
static int cmp_addr(Net a,Net b) {
    if (a.w!=b.w) return a.w<b.w?-1:1;
    for (int i=0;i<4;i++) if (a.a[i]!=b.a[i]) return a.a[i]<b.a[i]?-1:1;
    return 0;
}
static int cmp_key(Net a,Net b) {int x=cmp_addr(a,b);return x?x:(a.k>b.k)-(a.k<b.k);}
static int cmp_net(const void *x,const void *y) {
    Net a=*(const Net *)x,b=*(const Net *)y;int c=cmp_key(a,b);return c?c:(a.id>b.id)-(a.id<b.id);
}
static bool covers(Net a,Net b) { return a.w==b.w && a.k<=b.k && cmp_addr(a,masked(b,a.k))==0; }
static uint32_t route(const Net *tab,size_t n,Net p) {
    size_t lo=0,hi=n;
    while (lo<hi) { size_t m=lo+(hi-lo)/2;if (cmp_key(tab[m],p)<=0) lo=m+1;else hi=m; }
    return lo&&cmp_key(tab[lo-1],p)==0?tab[lo-1].id:0;
}
static void addr_out(Buffer *b,Net p) {u32(b,p.w);for(int i=0;i<4;i++) u32(b,p.a[i]);}
static void net_out(Buffer *b,Net p) {addr_out(b,p);u32(b,p.k);}
static Buffer cidr_work(Buffer raw) {
    char *cursor=(char *)raw.p,*line; size_t n=0,k=0,cap=0;Net *nets=NULL;bool used[2][129]={{0}};
    while ((line=strsep(&cursor,"\n"))&&*line) {
        if (n==cap) {cap=cap*2+64; nets=realloc(nets,cap*sizeof *nets);if(!nets)fail("allocation failed");}
        Net a=parse_net(line,NULL);a.id=(uint32_t)n+1;nets[n++]=masked(a,a.k);used[a.w==128][a.k]=true;
    }
    qsort(nets,n,sizeof *nets,cmp_net);
    Net *merged=mem(n,sizeof *merged);
    for (size_t i=0;i<n;i++) {
        Net p=nets[i];bool keep=true;
        while (k) {
            Net q=merged[k-1];if (covers(q,p)) {keep=false;break;}
            if (!p.k||p.k!=q.k||cmp_addr(masked(q,q.k-1),masked(p,p.k-1))) break;
            k--;p=masked(p,p.k-1);
        }
        if (keep) merged[k++]=p;
    }
    uint32_t lengths[2][129],len[2]={0};
    for (int f=0;f<2;f++) for (int z=128;z>=0;z--) if (used[f][z]) lengths[f][len[f]++]=(uint32_t)z;
    char v4[]="10.32.0.0/16",v6[]="2001:db8::/40";Net probes[]={parse_net(v4,NULL),parse_net(v6,NULL)};
    Buffer b={0};u32(&b,k);for (size_t i=0;i<k;i++) net_out(&b,merged[i]);free(merged);
    while ((line=strsep(&cursor,"\n"))&&*line) {
        Net ip;Net p=parse_net(line,&ip);p=masked(p,p.k);
        unsigned f=ip.w==128;uint32_t hit=0;
        for (uint32_t i=0;i<len[f]&&!hit;i++) hit=route(nets,n,masked(ip,lengths[f][i]));
        addr_out(&b,ip);net_out(&b,p);u32(&b,hit);u32(&b,covers(p,probes[f])||covers(probes[f],p));
    }
    free(nets);return b;
}
int main(int argc,char **argv) {
    if (argc<3) fail("usage: baseline WORK FIXTURE [OUTPUT]");
    FILE *in=fopen(argv[2],"rb");if (!in||fseek(in,0,SEEK_END)) fail("cannot open input");
    long n=ftell(in);if (n<=0||fseek(in,0,SEEK_SET)) fail("empty fixture");
    Buffer raw={mem((size_t)n+1,1),(size_t)n,(size_t)n+1};
    if (fread(raw.p,1,raw.n,in)!=raw.n || fclose(in)) fail("cannot read input");
    Buffer b=!strcmp(argv[1],"uri")?uri_work(raw):!strcmp(argv[1],"cidr")?cidr_work(raw):graph(argv[1],raw);
    if (argc>3) { FILE *f=fopen(argv[3],"wb");if(!f||fwrite(b.p,1,b.n,f)!=b.n||fclose(f))fail("cannot write output"); }
    printf("%zu %u\n",b.n,b.p[b.n/2]);free(b.p);free(raw.p);
    return 0;
}
