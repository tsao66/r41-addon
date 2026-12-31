// node deploy_gen.mjs <r41-addon dir> <commit> <r41-site dir> <commit> <base deploy> <base file count> <new zip> <live zip that has the same LookData> <dry|go> > call.js → Cloudflare 連接器 execute。
// LookData.lua 從網站上現有的 zip 拿（玩家資料不經過 GitHub；要換新資料時用 git 裡 7e99ca3 那版，從 D1 產生），sha 要和本機一樣才會打包、部署。
import fs from 'fs';import path from 'path';import crypto from 'crypto';
const [,,A,ac,S,sc,base,count,zip,old,mode]=process.argv,H=path.dirname(new URL(import.meta.url).pathname);
const sha=f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const F=[...['Core.lua','Gear.lua','Look.lua','LookUI.lua','R41.toc','UI.lua'].map(f=>['R41/'+f,A+'/R41/'+f,`r41-addon/${ac}/R41/${f}`]),['安裝說明.txt',A+'/安裝說明.txt',`r41-addon/${ac}/${encodeURIComponent('安裝說明.txt')}`],
 ...['addon.html','_worker.js','_routes.json'].map(f=>['@'+f,S+'/public/'+f,`r41-site/${sc}/public/${f}`])].map(([n,l,u])=>[n,u,sha(l)]);
console.log(`async () => {
const F=${JSON.stringify(F)},LSHA="${sha(H+'/../R41/LookData.lua')}",go=${mode==='go'},base="${base}",zip="/${zip}";
const P=\`/accounts/\${accountId}/pages/projects/roosevelt41\`,enc=new TextEncoder(),dec=new TextDecoder(),hex=b=>[...new Uint8Array(b)].map(x=>x.toString(16).padStart(2,'0')).join(''),hx=async b=>hex(await crypto.subtle.digest('SHA-256',b));
const b64=u=>{let s='';for(let k=0;k<u.length;k+=0x6000)s+=btoa(String.fromCharCode(...u.subarray(k,k+0x6000)));return s},un=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0));
const latest=async()=>(await cloudflare.request({method:"GET",path:P+"/deployments",query:{per_page:1,env:"production"}})).result[0].id;if(await latest()!==base)throw new Error('newer deploy');
const files={...(await cloudflare.request({method:"GET",path:P+"/deployments/"+base})).result.files};if(Object.keys(files).length!==${count}||files["/gold.html"])throw new Error('manifest '+Object.keys(files).length);
const page='<!doctype html><body><script>const F='+JSON.stringify(F.map(f=>f[1]))+';(async()=>{const o=await Promise.all(F.map(async u=>{const r=await fetch("https://raw.githubusercontent.com/tsao66/"+u);if(!r.ok)return "HTTP"+r.status;const b=new Uint8Array(await r.arrayBuffer());let s="";for(let k=0;k<b.length;k+=24576)s+=btoa(String.fromCharCode(...b.subarray(k,k+24576)));return s}));document.body.innerHTML="<i id=done>"+o.join("#")+"</i>"})()<\\/script>';
const t=(await cloudflare.request({method:"POST",path:\`/accounts/\${accountId}/browser-rendering/content\`,body:{html:page,waitForSelector:{selector:"#done",timeout:30000}}})).result;
const m=t.match(/<i id="?done"?>([^<]*)<\\/i>/);if(!m)throw new Error('render '+t.slice(0,300));
const parts=m[1].split('#'),T={};for(let i=0;i<F.length;i++){const b=un(parts[i]);if(await hx(b)!==F[i][2])throw new Error('sha '+F[i][0]);T[F[i][0]]=b}
const js='(async()=>{let o="";try{const r=await fetch("/${old}");const b=new Uint8Array(await r.arrayBuffer()),v=new DataView(b.buffer),d=new TextDecoder();for(let i=b.length-46;i>=0;i--)if(v.getUint32(i,true)===0x02014b50&&d.decode(b.subarray(i+46,i+46+v.getUint16(i+28,true)))==="R41/LookData.lua"){const n=v.getUint32(i+20,true),h=v.getUint32(i+42,true),a=h+30+v.getUint16(h+26,true)+v.getUint16(h+28,true);for(let k=a;k<a+n;k+=24576)o+=btoa(String.fromCharCode(...b.subarray(k,Math.min(a+n,k+24576))));break}o=o||"none "+r.status+" "+b.length}catch(e){o="err "+e}document.body.innerHTML="<i id=do"+"ne>"+o+"</i>"})()';
await new Promise(r=>setTimeout(r,12000));const lt=(await cloudflare.request({method:"POST",path:\`/accounts/\${accountId}/browser-rendering/content\`,body:{url:"https://r41.site/addon",addScriptTag:[{content:js}],waitForSelector:{selector:"#done",timeout:30000}}})).result.match(/<i id="?done"?>([^<]*)<\\/i>/);
if(!lt||/^(none|err)/.test(lt[1]))throw new Error('lookdata '+(lt?lt[1]:'no page'));
const L=new Uint8Array(await new Response(new Blob([un(lt[1])]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).arrayBuffer());if(await hx(L)!==LSHA)throw new Error('lookdata sha '+L.length);
T['R41/LookData.lua']=L;
// zip（deflate）
const TB=Array.from({length:256},(_,n)=>{for(let k=0;k<8;k++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0}),crc=b=>{let c=~0;for(const x of b)c=TB[(c^x)&255]^(c>>>8);return ~c>>>0};
const out=[],cd=[];let off=0;const names=Object.keys(T).filter(n=>n[0]!=='@').sort();
for(const n of names){const d=T[n],z=new Uint8Array(await new Response(new Blob([d]).stream().pipeThrough(new CompressionStream('deflate-raw'))).arrayBuffer()),nb=enc.encode(n),c=crc(d);
 const h=new DataView(new ArrayBuffer(26));[[0,20],[2,0x800],[4,8],[6,(16<<11)|(30<<5)],[8,(46<<9)|(12<<5)|31]].forEach(([o,v])=>h.setUint16(o,v,true));h.setUint32(10,c,true);h.setUint32(14,z.length,true);h.setUint32(18,d.length,true);h.setUint16(22,nb.length,true);
 const hb=new Uint8Array(h.buffer),e=new DataView(new ArrayBuffer(14));e.setUint32(10,off,true);
 out.push(new Uint8Array([80,75,3,4]),hb,nb,z);cd.push(new Uint8Array([80,75,1,2,20,0]),hb,new Uint8Array(e.buffer),nb);off+=30+nb.length+z.length}
const cat=a=>{const r=new Uint8Array(a.reduce((s,x)=>s+x.length,0));let i=0;for(const x of a){r.set(x,i);i+=x.length}return r},C=cat(cd),E=new DataView(new ArrayBuffer(22));E.setUint32(0,0x06054b50,true);E.setUint16(8,names.length,true);E.setUint16(10,names.length,true);E.setUint32(12,C.length,true);E.setUint32(16,off,true);
const Z=cat([...out,C,new Uint8Array(E.buffer)]),zs=await hx(Z);
const chk={look:L.length,zip:[Z.length,zs],names};if(!go)return {chk,cdHead:[...C.slice(0,56)].map(x=>x.toString(16)).join(' ')};
delete files['/${old}'];const up=[['/addon.html',T['@addon.html'],'text/html'],[zip,Z,'application/zip']],body=[];for(const [n,b,ct] of up){const key=(await hx(b)).slice(0,32);files[n]=key;body.push({key,value:b64(b),metadata:{contentType:ct},base64:true})}
const headers={Authorization:"Bearer "+(await cloudflare.request({method:"GET",path:P+"/upload-token"})).result.jwt},hashes=body.map(x=>x.key);
await cloudflare.request({method:"POST",path:"/pages/assets/upload",headers,body});await cloudflare.request({method:"POST",path:"/pages/assets/upsert-hashes",headers,body:{hashes}});
const miss=(await cloudflare.request({method:"POST",path:"/pages/assets/check-missing",headers,body:{hashes:Object.values(files)}})).result;if(miss.length)throw new Error('missing '+miss.length);
if(await latest()!==base)throw new Error('newer deploy');
const f=new FormData();f.append("manifest",JSON.stringify(files));f.append("branch","main");f.append("commit_message","公會插件 0.7.2 BETA：尋求組隊和密語也標裝等");
f.append("_worker.js",new Blob([T['@_worker.js']],{type:"application/javascript"}),"_worker.js");f.append("_routes.json",new Blob([T['@_routes.json']],{type:"application/json"}),"_routes.json");
const D=(await cloudflare.request({method:"POST",path:P+"/deployments",body:f})).result;return {chk,id:D.id,env:D.environment,fn:D.uses_functions,stage:D.latest_stage,n:Object.keys(files).length};
}`);
