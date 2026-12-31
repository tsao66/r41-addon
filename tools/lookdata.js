// 做 LookData.lua 的產生器：本機（node tools/make_lookdata.mjs）和 Cloudflare 上打包都用這一份，兩邊的 sha 要一樣。
// chars 照 slug 排：[{c,g,at,seen,n,items:[[欄,id,名稱,附魔]],spec:[[名稱,點數]],st:{hp,ar,hit,cr,heal,res}|null,prof,stAt}]，items = all60-data/items.json：[id,名稱,品質,裝等|null]
const LSL=['HEAD','NECK','SHOULDER','BACK','CHEST','WRIST','HANDS','WAIST','LEGS','FEET','FINGER_1','FINGER_2','TRINKET_1','TRINKET_2','MAIN_HAND','OFF_HAND','RANGED'],LNO=[1,2,3,15,5,9,10,6,7,8,11,12,13,14,16,17,18];
const LPF={171:'鍊金術',164:'鍛造',333:'附魔',202:'工程學',182:'草藥學',165:'製皮',186:'採礦',393:'剝皮',197:'裁縫',185:'烹飪',129:'急救',356:'釣魚'};
const twDate=ms=>ms?new Date(ms+288e5).toISOString().slice(0,10):'';
function lookData(chars,items,scope){
 const cl=s=>String(s).replace(/[|;~\\"\r\n]/g,' ').trim(),q=s=>'"'+s+'"',num=v=>v==null?'':String(Math.round(v*10)/10);
 const ix=new Map(items.map((x,i)=>[x[0]+x[1],i+1])),E=[],G=[],idx=(A,v)=>{let i=A.indexOf(v);if(i<0)i=A.push(v)-1;return i+1};
 let newest=0;const P=[];
 for(const c of chars){newest=Math.max(newest,c.at);
  const g=[];for(const [s,id,n,e] of c.items.slice().sort((a,b)=>LSL.indexOf(a[0])-LSL.indexOf(b[0]))){const k=LSL.indexOf(s);if(k<0)continue;if(!ix.has(id+n))throw Error('item '+id+n);g.push([LNO[k],ix.get(id+n),e?idx(E,cl(e.replace(/,/g,'，'))):0])}
  g.sort((a,b)=>a[0]-b[0]);
  const s=c.st,full=s&&s.ar!=null,sp=c.spec.filter(x=>x[1]).slice().sort((x,y)=>y[1]-x[1]).map(x=>cl(x[0])+x[1]).join('/');
  const st=full?[s.ar,...s.hit,...s.cr,s.heal,...s.res].map(num).join(','):'';
  const sec=p=>[185,129,356].includes(p[0])?1:0,pf=(c.prof||[]).filter(p=>p[2]!=null).slice().sort((a,b)=>sec(a)-sec(b)||b[2]-a[2]).map(p=>(LPF[p[0]]||cl(p[1]))+' '+p[2]).join('~');
  P.push('['+q(cl(c.n))+']='+q([c.c,idx(G,c.g?cl(c.g):''),c.at,c.seen,c.pin?1:0,sp,s&&s.hp||'',st,pf,g.map(x=>x[0]+'.'+x[1]+(x[2]?'.'+x[2]:'')).join(',')].join(';')+(c.stAt?';'+c.stAt:''))+',')}
 return ['-- 自動產生，請不要手改。資料來自暴雪官方角色資料，讀取滿 30 天插件就不顯示。','local ADDON_NAME, ns = ...','ns = ns or {}','local D = {}','ns.LookData = D','D.scope = '+q(scope),'D.newest = '+newest,
  'D.guilds = {'+G.map(q).join(',')+'}','D.items = '+q(items.map(x=>[x[0],x[3]??'',x[2],cl(x[1])].join(';')).join('~')),'D.enchs = '+q(E.join('~')),'D.people = {',...P,'}',''].join('\n');
}
// D1 的 chars 列（照 slug 排）＋自己公會的 home 列 → lookData 的 chars
function fromD1(rows,home,pin){
 const H=new Map(home.map(j=>[j.k,j])),out=[],I=d=>d.items.map(i=>[i.s,i.id,i.n,i.e.filter(e=>e[0]==='PERMANENT'&&e[1]).map(e=>e[1].replace(/^(附魔：)+/,'').trim()).join('、')||null]);
 for(const x of rows){const d=JSON.parse(x.data);if(d.lvl!==60||d.f!=='ALLIANCE'||d.pvp!=='PvP')continue;
  if(d.n===pin.n){out.push({...pin,c:d.c,g:d.g});continue}
  const j=H.get(x.slug),h=j&&j.data?JSON.parse(j.data):null;
  out.push({n:d.n,c:d.c,g:d.g||null,at:Math.floor(x.upd/6e4)*60,seen:twDate(d.seen),items:I(d),spec:(d.spec||[]).filter(s=>s[2]!==false).map(s=>[s[0],s[1]]),...(h?{st:h.st||null,prof:h.prof,stAt:Math.floor(j.upd/1000)}:{})})}
 return out;
}
