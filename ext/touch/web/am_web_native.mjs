import {G,OA,FZ,isKindId,parseNativePayload,utf8Len} from "./am_web_codec.mjs";
const STR=String.raw`"(?:[^"\\\x00-\x1f]|\\["\\/bfnrt]|\\u[0-9a-fA-F]{4})*"`,W="[ \t\n\r]*",PAIR=STR+W+":"+W+STR;
const LONE=/\0|[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/,FLAT=new RegExp(`^${W}\\{${W}(?:${PAIR}(?:${W},${W}${PAIR})*)?${W}\\}${W}$`),TOK=new RegExp(`${W}(${STR})${W}:${W}(${STR})${W}[,}]`,"y");
export function scanFlatJson(s){
if(!FLAT.test(s))return null;
const m=new Map();TOK.lastIndex=s.indexOf("{")+1;
for(let t;(t=TOK.exec(s));){const[k,v]=[JSON.parse(t[1]),JSON.parse(t[2])];if(m.has(k)||LONE.test(k)||LONE.test(v))return null;m.set(k,v);}
return JSON.parse(s)&&m;
}
const PATH_RE=/^(?:[A-Za-z0-9\-._~!$&'()*+,;=/:@?#]|%[0-9A-Fa-f]{2})*$/,LABEL_RE=/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;
export function isHttpsUrl(u){
if(typeof u!=="string"||utf8Len(u)>2048||/[\x00-\x20\x7f\\]/.test(u)||!u.startsWith("https://"))return !1;
const r=u.slice(8),i=r.search(/[/?#]/),h=i<0?r:r.slice(0,i),t=i<0?"":r.slice(i);
if(/[@:[\]]/.test(h)||h.length>253)return !1;
const ls=h.split(".");return ls.length>1&&ls.every((l)=>LABEL_RE.test(l))&&/^[a-z]/.test(ls.at(-1))&&PATH_RE.test(t);
}
const SC={"native.share":{title:[0,120],text:[0,1024],url:"url"},"native.clipboard":{text:[1,7800]},"native.open_url":{url:"url"}};
export function validateServiceBody(svc,body){
const own=Object.hasOwn,sc=own(SC,svc)&&SC[svc],m=sc&&scanFlatJson(body);if(!m||m.size>3)return null;
const o={};
for(const[k,v]of m){const r=own(sc,k)&&sc[k];if(!r||(r==="url"?!isHttpsUrl(v):utf8Len(v)<r[0]||utf8Len(v)>r[1]))return null;o[k]=v;}
return own(o,"text")||own(o,"url")?o:null;
}
export class AlienWebNativeRegistry{
#v=new Map();#e=new Map();
registerView(k,f){if(!isKindId(k)||typeof f?.create!=="function")throw new TypeError("registerView");this.#v.set(k,f);}
registerEffect(id,handler,{activationSensitive=!1}={}){if(!isKindId(id)||typeof handler!=="function")throw new TypeError("registerEffect");this.#e.set(id,FZ({handler,activationSensitive:activationSensitive===!0}));}
view(k){return this.#v.get(k)||null;}
effect(id){return this.#e.get(id)||null;}
}
const norm=(r)=>(typeof r==="number"?{status:r,detail:""}:{status:r?.status|0,detail:String(r?.detail??"")});
export async function dispatchNative(reg,payload,permit,nav=G.navigator){
const f=parseNativePayload(payload);if(f.status)return norm(f.status);
const s=reg.effect(f.service);if(!s)return norm(-25);
if(s.activationSensitive&&!(permit?.tryConsume()===!0&&nav?.userActivation?.isActive!==!1))return norm(-31);
try{return norm(await s.handler(f.body,{service:f.service}));}catch{return norm(-26);}
}
export function installStandardServices(reg,{navigator:nav=G.navigator,document:doc=G.document}={}){
const run=async(f,t)=>{try{await f();return 0;}catch(e){return Object.hasOwn(t,e?.name)?t[e.name]:-26;}},a=(id,fn)=>reg.registerEffect(id,(b)=>{const o=validateServiceBody(id,b);return o?fn(o):-26;},{activationSensitive:!0});
a("native.share",(o)=>typeof nav?.share!=="function"?-31:run(()=>nav.share(o),{AbortError:-30,NotAllowedError:-31}));
a("native.clipboard",(o)=>typeof nav?.clipboard?.writeText!=="function"?-31:run(()=>nav.clipboard.writeText(o.text),{NotAllowedError:-25}));
a("native.open_url",(o)=>{OA(doc.createElement("a"),{href:o.url,target:"_blank",rel:"noopener noreferrer"}).click();return 0;});
return reg;
}
