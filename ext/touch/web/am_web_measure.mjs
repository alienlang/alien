import {AM,G,M,OA,decodeAmmq,encodeAmmr} from "./am_web_codec.mjs";
const fonts='-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif';
export const fontCss=(q,w)=>`${w} ${q/16}px ${fonts}`,lineHQ4=(q)=>M.ceil(q*1.25);
const fits=(p,w)=>p&&w>0&&w>=p.wQ4&&w>=p.lo&&!(p.maxWQ4>0&&w>p.maxWQ4);
export class TextMeasurer{
constructor({ctx,segmenter}={}){
OA(this,{ctx,seg:segmenter,recent:new Map(),pinned:new Map()});}
wq4(s){return M.ceil(this.ctx.measureText(s).width*16);}
graphemes(s){if(this.seg===void 0)this.seg=G.Intl?.Segmenter?new Intl.Segmenter(void 0,{granularity:"grapheme"}):null;return this.seg?Array.from(this.seg.segment(s),(x)=>x.segment):Array.from(s);}
wrap(text,q,w,maxW,maxL=0){
this.ctx.font=fontCss(q,w);const no=maxW<=0||maxW>=AM.AM_Q4_COORD_MAX,ls=[];
let lo=0;const le=(s,x=this.wq4(s))=>x<=maxW&&(maxL>0&&ls.length>=maxL||(lo=M.max(lo,x)),1);
for(const p of text.split("\n")){
if(no||le(p)){ls.push(p);continue;}
let ln="",d;for(const tok of p.split(/(?=\s)|(?<=\s)(?=\S)/)){
const r=tok.trim();if(d&&!r||le(ln+tok)){ln+=tok;d||=r;continue;}
if(d){ls.push(ln.trimEnd());ln="";}
const t=ln+(r?tok:"");d=r;if(!t)continue;
if(le(t)){ln=t;continue;}
for(const g of this.graphemes(t)){if(ln&&!le(ln+g)){ls.push(ln);ln="";}ln+=g;}
}
ls.push(ln.trimEnd());
}
if(maxL>0&&ls.length>maxL)ls.length=maxL;
const lh=lineHQ4(q),wQ4=ls.reduce((m,l)=>M.max(m,this.wq4(l)),0);
return{lines:ls,wQ4,hQ4:ls.length*lh,lineH:lh,lo,maxWQ4:maxW,ckey:`${q}|${w}|${maxL}|${text}`};
}
measureAmmq(ammq,envGen){
const q=decodeAmmq(ammq);if(this.recent.size>4096)this.recent.clear();
return encodeAmmr(q.round,q.token,envGen,q.reqs.map((r)=>{const p=this.wrap(r.text,r.sizeQ4,r.weight,r.maxWQ4,r.maxLines);this.recent.set(p.ckey,p);return{id:r.id,w:p.wQ4,h:p.hQ4};}));
}
planFor(id,text,q,w,maxL,fw){
const k=`${q}|${w}|${maxL}|${text}`;let p=this.pinned.get(id);
p?.ckey===k&&fits(p,fw)||fits(p=this.recent.get(k),fw)||(p=this.wrap(text,q,w,fw,maxL));return this.pinned.set(id,p),p;
}
unpin(id){this.pinned.delete(id);}clear(){this.recent.clear();this.pinned.clear();}
}
export function renderPlan(el,plan){el.textContent=plan.lines.map((l)=>l||"\u200B").join("\n");OA(el.style,{whiteSpace:"pre",overflow:"hidden",lineHeight:plan.lineH/16+"px"});}
export function watchMeasureEnv(cb,{win=G,doc=G.document}={}){
let mq,on=1;const fn=()=>on&&cb("fonts"),dpr=()=>{if(on){arm();cb("dpr");}},arm=()=>{mq=win.matchMedia?.(`(resolution: ${win.devicePixelRatio||1}dppx)`);mq?.addEventListener("change",dpr,{once:!0});};
arm();doc?.fonts?.ready?.then(fn);doc?.fonts?.addEventListener?.("loadingdone",fn);
return()=>{on=0;mq?.removeEventListener?.("change",dpr);doc?.fonts?.removeEventListener?.("loadingdone",fn);};
}
