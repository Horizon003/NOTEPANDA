export const effectNames=['none','fade','rise','pan','zoom','slide','wipe','pop']
export const defaults={direction:'up',duration:380,delay:0,easing:'ease-out',trigger:'auto',order:0}
export function motion(node,o,exit=false,offset=0){
 const name=exit?o.exit:o.entrance
 if(!effectNames.includes(name)||name==='none'||o.hidden)return
 const transform=node.style.transform||'translate(0px)'
 const final={opacity:o.opacity??1,transform}
 const start={opacity:0,transform}
 const axis=['up','down'].includes(o.direction||'up')?'Y':'X'
 const sign=['down','right'].includes(o.direction)?-1:1
 const delta=sign*(exit?-1:1)
 if(name==='rise')start.transform='translateY(56px) '+transform
 if(name==='pan'||name==='slide')start.transform='translate'+axis+'('+delta*(name==='pan'?70:220)+'px) '+transform
 if(name==='zoom'||name==='pop')start.transform='scale('+(name==='zoom'?.68:.25)+') '+transform
 if(name==='wipe'){
   start.clipPath='inset('+({left:'0 0 0 100%',right:'0 100% 0 0',down:'0 0 100% 0',up:'100% 0 0 0'}[o.direction]||'100% 0 0 0')+')'
   final.clipPath='inset(0 0 0 0)'
 }
 const frames=[start,final]
 if(name==='pop')frames.splice(1,0,{...final,offset:.7,transform:'scale(1.09) '+transform})
 return node.animate(exit?frames.reverse().map((f,i)=>i===1&&f.offset?{...f,offset:.3}:f):frames,{
   duration:Math.min(5000,Math.max(80,Number(o.duration)||(exit?260:380))),
   delay:offset+Math.max(0,Math.min(5000,Number(o.delay)||0)),
   easing:['ease','linear','ease-out','ease-in','ease-in-out'].includes(o.easing)?o.easing:'ease-out',
   fill:exit?'forwards':'backwards'
 })
}
