// Turns smooth gradients into flat bands, like the separate inks of a printed poster.
const hex=c=>{c=c.trim();if(c==='#fff'||c==='white')return[255,255,255];if(c==='#000'||c==='black')return[0,0,0];if(c.length===4)c='#'+[...c.slice(1)].map(x=>x+x).join('');return[1,3,5].map(i=>parseInt(c.slice(i,i+2),16))};
const num=(s,d)=>s==null?d:/%$/.test(s)?parseFloat(s)/100:parseFloat(s);
module.exports=(svg,bands=6)=>svg.replace(/<(linear|radial)Gradient([^>]*)>([\s\S]*?)<\/\1Gradient>/g,(all,kind,attrs,body)=>{
 const stops=[...body.matchAll(/<stop([^>]*)\/?>/g)].map(m=>{const g=n=>(m[1].match(new RegExp('(?:^|\\s)'+n+'="([^"]*)"'))||[])[1];return{o:num(g('offset'),0),c:hex(g('stop-color')||'#000'),a:num(g('stop-opacity'),1)}});
 if(stops.length<2)return all;
 const at=t=>{if(t<=stops[0].o)return stops[0];for(let i=1;i<stops.length;i++)if(t<=stops[i].o){const p=stops[i-1],q=stops[i],k=(t-p.o)/((q.o-p.o)||1);return{c:p.c.map((v,j)=>v+(q.c[j]-v)*k),a:p.a+(q.a-p.a)*k}}return stops.at(-1)};
 const spread=Math.max(...[0,1,2].map(j=>Math.max(...stops.map(s=>s.c[j]))-Math.min(...stops.map(s=>s.c[j]))))+255*(Math.max(...stops.map(s=>s.a))-Math.min(...stops.map(s=>s.a)));
 const n=kind==='radial'?4:spread<60?2:spread<140?4:bands;let out='';
 for(let i=0;i<n;i++){const s=at((i+.5)/n),c='#'+s.c.map(v=>Math.round(v).toString(16).padStart(2,'0')).join('');for(const o of[i/n,(i+1)/n])out+=`<stop offset="${o.toFixed(4)}" stop-color="${c}" stop-opacity="${(+s.a).toFixed(3)}"/>`}
 return `<${kind}Gradient${attrs}>${out}</${kind}Gradient>`});
