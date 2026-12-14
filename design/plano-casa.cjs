// node design/plano-casa.cjs
const fs = require('node:fs')
const assert = require('node:assert/strict')
const {rooms, doors, stairs, stairsXZ, entries, shortcuts, acts} = require('../game/config/house_plan.json')
const room = id => rooms.find(r => r.id === id)
const inside = (r,x,z) => x >= r.x && x <= r.x+r.width && z >= r.z && z <= r.z+r.depth
const vertical = (r,x) => x === r.x || x === r.x+r.width
const edge = (r,x,z) => inside(r,x,z) && (vertical(r,x) || z === r.z || z === r.z+r.depth)
for (const a of rooms) for (const b of rooms) {
  if (a===b || a.floor!==b.floor) continue
  assert(a.x+a.width<=b.x || b.x+b.width<=a.x || a.z+a.depth<=b.z || b.z+b.depth<=a.z, a.id+' / '+b.id)
}
for (const {a,b,x,z} of doors) {
  assert(room(a).floor===room(b).floor && edge(room(a),x,z) && edge(room(b),x,z), a+' / '+b)
}
for (const {room:id,x,z,act} of entries) assert(edge(room(id),x,z) && room(id).act<=act,id)
for (const pair of stairs) for (const id of pair) assert(inside(room(id),...stairsXZ),id)
for (const s of shortcuts) for (const id of [s.via,s.to]) assert(inside(room(id),...s.xz),id)
for (let act=1;act<=acts.length;act++) {
  const open = new Set(['living'])
  const links = [...stairs,...doors.map(d=>[d.a,d.b])]
  for (const id of open) for (const pair of links) {
    if (pair.includes(id)) for (const p of pair) if (room(p).act<=act) open.add(p)
  }
  assert.equal(open.size,rooms.filter(r=>r.act<=act).length)
  console.log('Acto',act,open.size,'espacios conectados,',entries.filter(e=>e.act<=act).length,'accesos')
}
const colors = ['#f3d18d','#bcded1','#bdd7ea','#e5cbd9','#c9cade','#eab7a1']
const ink = '#213744', paper = '#fbf6eb'
let svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1460 965" font-family="Segoe UI,Arial,sans-serif" fill="'+ink+'">'
const box=(x,y,w,h,fill,stroke='none',sw=0,r=0)=>svg+='<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'" rx="'+r+'"/>'
const label=(x,y,s,size=16,weight=600,anchor='middle',fill=ink)=>svg+='<text x="'+x+'" y="'+y+'" text-anchor="'+anchor+'" font-size="'+size+'" font-weight="'+weight+'" fill="'+fill+'">'+s+'</text>'
const line=(x,y,u,v,sw=1,stroke=ink)=>svg+='<path d="M'+x+' '+y+' L'+u+' '+v+'" fill="none" stroke-width="'+sw+'" stroke="'+stroke+'"/>'
const group=(act,info)=>svg+='<g data-act="'+act+'"><title>'+info+'</title>'
const end=()=>svg+='</g>'
box(0,0,1460,965,paper)
box(0,0,1460,92,ink)
label(50,35,'ACÁ NO ENTRAN    /    DISEÑO DE NIVELES',15,700,'start','#f3d18d')
label(48,73,'La casa de los gemelos',33,700,'start',paper)
label(1405,40,'PLANO DE DEFENSA    /    01',17,700,'end',paper)
label(1405,66,'Calle arriba  ·  Patio abajo  ·  Medidas en metros',16,400,'end','#bed6da')
for (const [floor,left,top,scale,title] of [
  [0,68,186,23,'00    Planta baja    /    25 × 31'],
  [1,754,186,23,'01    Planta alta    /    19 × 16'],
  [-1,754,681,16,'−1    Sótano    /    19 × 10'],
  [2,1144,681,16,'02    Altillo    /    17 × 10']
]) {
  const layer=rooms.filter(r=>r.floor===floor)
  const X=x=>left+(x-Math.min(...layer.map(r=>r.x)))*scale
  const Z=z=>top+(z-Math.min(...layer.map(r=>r.z)))*scale
  label(left,top-48,title,21,700,'start')
  for (const r of layer) {
    const {x,z,width:w,depth:h,act,name,loot,id}=r
    const cx=X(x+w/2),cy=Z(z+h/2)
    group(act,[name,w+' × '+h+' m',loot,'Acto '+act].join(' · '))
    box(X(x),Z(z),w*scale,h*scale,colors[act-1],ink,4)
    if (id!=='pa') {
      const offset = id==='hall'?60:['ss','aa'].includes(id)?-42:0
      const font = Math.min(floor===0?19:16, (w*scale-8)/(name.length*.58))
      label(cx,cy+offset-7,name,font,700)
      label(cx,cy+offset+12,loot,Math.min(14,(w*scale-6)/(loot.length*.55)),400)
    }
    end()
  }
  for (const d of doors.filter(d=>room(d.a).floor===floor)) {
    const {a,b,x,z}=d
    const length=scale*(a==='living' && b==='comedor'?3.8:1.14)
    group(Math.max(room(a).act,room(b).act),room(a).name+' ↔ '+room(b).name)
    svg+='<g transform="translate('+X(x)+' '+Z(z)+') rotate('+(vertical(room(a),x)?90:0)+')">'
    box(-length/2,-2.5,length,5,paper)
    if (length<2*scale && b!=='patio') {
      line(-length/2,0,-length/2,length,1.3)
      svg+='<path d="M'+(-length/2)+' '+length+' a'+length+' '+length+' 0 0 0 '+length+' '+(-length)+'" fill="none" stroke="'+ink+'" stroke-dasharray="3 2"/>'
    }
    end()
    end()
  }
  const sx=X(stairsXZ[0]),sy=Z(stairsXZ[1])
  group(room(['ss','hall','pa','aa'][floor+1]).act,'Escalera común')
  box(sx-21,sy-24,42,48,paper,ink,1.5)
  for(let i=-3;i<=3;i++) line(sx-21,sy+i*6,sx+21,sy+i*6)
  line(sx,sy+20,sx,sy-19,3)
  line(sx,sy-19,sx-7,sy-10,3)
  line(sx,sy-19,sx+7,sy-10,3)
  end()
  if (floor===0 || floor===1) {
    group(4,'Conducto de ropa hacia el lavadero')
    box(X(-5.5)-12,Z(9.5)-10,24,20,ink,ink,1,4)
    label(X(-5.5),Z(9.5)+5,'↓',16,700,'middle',paper)
    end()
  }
  for (const e of entries.filter(e=>room(e.room).floor===floor)) {
    const {x,z,act,name}=e, cx=X(x), cy=Z(z)
    const side=vertical(room(e.room),x)
    group(act,name+' · '+room(e.room).name)
    box(cx-(side?5:16),cy-(side?16:5),side?10:32,side?32:10,'#b2392d',paper,2,3)
    if(side) {
      const dx=x===room(e.room).x?-16:16
      svg+='<g transform="translate('+(cx+dx)+' '+cy+') rotate(-90)">'
      label(0,4,name,14,700,'middle','#922d25')
      end()
    } else label(cx,cy+(z===-6?-13:23),name,14,700,'middle','#922d25')
    end()
  }
}
label(1160,142,'FRONTES POR ACTO',16,700,'start')
acts.forEach(([time,title],i)=>{
  group(i+1,title)
  box(1160,177+i*65,243,54,colors[i],'none',0,7)
  label(1175,199+i*65,(i+1)+'    /    '+time,14,700,'start')
  label(1175,220+i*65,title,17,600,'start')
  end()
})
line(754,595,1402,595,1,'#bfb8a7')
label(754,876,'ACCESOS',14,700,'start','#922d25')
label(846,876,'Las marcas rojas indican posibles ingresos desde el exterior.',16,400,'start')
label(754,905,'ATAJO',14,700,'start')
label(846,905,'Constantino baja del baño al lavadero por el conducto de ropa.',16,400,'start')
label(68,930,'ESCALA   PB',13,700,'start')
box(173,920,67.5,9,ink)
box(240.5,920,67.5,9,paper,ink,1)
label(324,930,'5 m',14,600,'start')
svg+='</svg>'
const html = `<!doctype html><html lang="es-AR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Acá no entran · Plano de defensa</title>
<style>body{margin:0;background:#e6e0d4;font:16px system-ui;color:#213744}main{max-width:1460px;margin:auto;background:#fbf6eb}nav{display:flex;gap:6px;flex-wrap:wrap;align-items:center;padding:14px 4%;background:white}button{font:inherit;border:1px solid #adc1be;border-radius:5px;padding:6px 11px;background:white;color:inherit;cursor:pointer}button[aria-pressed=true]{color:white;background:#213744}p{margin:4px 0;flex-basis:100%}svg{display:block;width:100%;min-width:930px}section{overflow:auto}g{transition:opacity .18s}@media print{nav{display:none}svg{min-width:0}}</style>
<main><nav aria-label="Defensa acumulada"><b>Ver hasta el acto　</b>${acts.map((a,i)=>'<button>'+(i+1)+'</button>').join('')}<p aria-live="polite"></p></nav><section>${svg}</section></main>
<script>
const acts=${JSON.stringify(acts)}
const buttons=document.querySelectorAll("button")
buttons.forEach((button,i)=>button.onclick=()=>{
  buttons.forEach(b=>b.setAttribute("aria-pressed",b===button))
  document.querySelectorAll("[data-act]").forEach(el=>el.style.opacity=el.dataset.act<=i+1?1:0.16)
  document.querySelector("p").textContent=acts[i].join("  ·  ")
})
buttons[5].click()
</script></html>`
fs.writeFileSync(__dirname+'/08-plano-casa.html',html+'\n')
