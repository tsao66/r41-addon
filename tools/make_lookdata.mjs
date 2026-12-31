// node make_lookdata.mjs <gear_60_…json> <home_pull.json> <all60-data/items.json> <out LookData.lua>
import fs from 'fs';import path from 'path';import crypto from 'crypto';
const H=path.dirname(new URL(import.meta.url).pathname),J=f=>JSON.parse(fs.readFileSync(f,'utf8'));
const {lookData}=new Function(fs.readFileSync(H+'/lookdata.js','utf8')+';return {lookData}')();
const [,,gear,home,items,out]=process.argv,pin=J(H+'/pin.json'),ho=new Map(J(home).jobs.filter(j=>j.data).map(j=>[j.k,j]));
const CN={戰士:1,聖騎士:2,獵人:3,盜賊:4,牧師:5,薩滿:7,法師:8,術士:9,德魯伊:11};
const cs=J(gear).characters.sort((a,b)=>Buffer.compare(Buffer.from(a.slug),Buffer.from(b.slug))).map(c=>{
 if(c.name===pin.n)return {...pin,c:CN[c.cls],g:c.guild};
 const j=ho.get(c.slug),h=j&&JSON.parse(j.data);
 return {n:c.name,c:CN[c.cls],g:c.guild,at:Date.parse(c.read_at.replace(' ','T')+':00+08:00')/1000,seen:c.last_login||'',items:Object.entries(c.items).map(([s,i])=>[s,i.id,i.name,i.enchant]),
  spec:c.talents?c.talents.split('/').map(x=>[x.replace(/\d+$/,''),+x.match(/\d+$/)[0]]):[],...(h?{st:h.st||null,prof:h.prof,stAt:Math.floor(j.upd/1000)}:{})}});
const t=lookData(cs,J(items),'台灣 PvP 聯盟 60 級，名單估計有八成左右');fs.writeFileSync(out,t);
console.log(cs.length,t.length,crypto.createHash('sha256').update(t).digest('hex'));
