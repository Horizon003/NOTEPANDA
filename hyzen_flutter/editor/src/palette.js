import {loadWriter} from './bridge.js'

const valid=c=>/^#[0-9a-f]{6}$/i.test(c)
const rgb=c=>[1,3,5].map(i=>parseInt(c.slice(i,i+2),16))
const hex=channels=>'#'+channels.map(v=>Math.round(v).toString(16).padStart(2,'0')).join('')
function hsv(color){
 const [r,g,b]=rgb(color).map(v=>v/255)
 const v=Math.max(r,g,b),d=v-Math.min(r,g,b)
 const h=!d?0:v===r?(g-b)/d:v===g?2+(b-r)/d:4+(r-g)/d
 return [(h*60+360)%360,v?d/v:0,v]
}
function fromHSV(h,s,v){
 return hex([5,3,1].map(n=>{
  const k=(n+h/60)%6
  return 255*v*(1-s*Math.max(0,Math.min(k,4-k,1)))
 }))
}
export function palette(body,done,initial,session,el,button,swatches,preview){
 body.closest('dialog').classList.add('inspector')
 const recent=session.recentColors??=[]
 const saved=session.model.savedColors||[]
 const used=new Set()
 function collect(node){
   if(!node||typeof node!=='object')return
   for(const [key,val] of Object.entries(node)){
     if(key==='assets'||key==='savedColors'||key==='text')continue
     if(typeof val==='object')collect(val)
     else if(valid(val))used.add(val.toLowerCase())
   }
 }
 collect(session.model)
 const filter=el('input','studio-search',body)
 filter.type='search'
 filter.placeholder='Search blue, green or #ff5757'
 filter.setAttribute('aria-label','Search colors')
 const names=['red','orange','yellow','lime','green','teal','cyan','blue','blue','purple','pink','red']
 filter.oninput=()=>{
   const query=filter.value.trim().toLowerCase()
   for(const b of body.querySelectorAll('.swatch')){
     const [h,s,v]=hsv(b.title)
     const name=v<.12?'black':s<.1?(v>.95?'white':'gray grey'):names[Math.floor(h/30)]
     b.hidden=!(b.title+' '+name).includes(query)
   }
 }
 el('strong','palette-label',body,'Colors in this design')
 let current=valid(initial)?initial.toLowerCase():'#242431'
 const bookmarks=new Set(saved)
 function apply(color){
   if(JSON.stringify([...bookmarks])!==JSON.stringify(saved))
     session.edit(()=>session.model.savedColors=[...bookmarks])
   session.recentColors=[color,...recent.filter(c=>c!==color)].slice(0,12)
   done(color)
 }
 const strip=el('div','palette-strip',body)
 const save=button('Save swatch',()=>{
   if(bookmarks.has(current))bookmarks.delete(current)
   else if(bookmarks.size<32)bookmarks.add(current)
   refresh()
 },'insert')
 function refresh(){
   strip.replaceChildren()
   const colors=[...new Set([...bookmarks,...recent,...used])]
   strip.hidden=!colors.length
   for(const c of colors){
     const b=button(c,()=>apply(c),'','swatch')
     b.style.setProperty('--swatch',c)
     strip.append(b)
   }
   mark()
 }
 function mark(){
   for(const swatch of body.querySelectorAll('.swatch'))swatch.setAttribute('aria-pressed',String(swatch.title.toLowerCase()===current))
   save.setAttribute('aria-pressed',String(bookmarks.has(current)))
   save.disabled=!bookmarks.has(current)&&bookmarks.size>=32
   save.title=bookmarks.has(current)?'Remove swatch':'Save swatch'
   save.setAttribute('aria-label',save.title)
 }
 el('strong','palette-label',body,'Solid colors')
 const defaults=swatches(current,apply)
 body.append(defaults)
 const details=el('details','advanced-color',body)
 el('summary','',details,'Custom color')
 body.insertBefore(details,filter)
 const quick=button('Mix color',()=>{details.open=true;details.scrollIntoView({block:'start'})},'insert','mix')
 defaults.prepend(quick)
 const form=el('form','form',details)
 const plane=el('div','color-plane',form)
 plane.setAttribute('aria-hidden','true')
 const pointer=el('span','',plane)
 function pick(event){
   const rect=plane.getBoundingClientRect()
   sliders[1].value=100*(event.clientX-rect.left)/rect.width
   sliders[2].value=100*(1-(event.clientY-rect.top)/rect.height)
   sliders[1].oninput()
 }
 plane.onpointerdown=e=>{plane.setPointerCapture(e.pointerId);pick(e)}
 plane.onpointermove=e=>{if(plane.hasPointerCapture(e.pointerId))pick(e)}
 const header=el('div','color-row',form)
 const sample=el('div','color-sample',header)
 const code=el('input','',header)
 code.setAttribute('aria-label','HEX')
 code.pattern='#[a-fA-F0-9]{6}'
 code.required=true
 header.append(save)
 const row=el('div','color-row',form)
 const numbers=['Red','Green','Blue'].map(name=>{
   const label=el('label','field',row,name),input=el('input','',label)
   input.type='number';input.min=0;input.max=255;input.required=true
   input.oninput=()=>{if(numbers.every(n=>n.validity.valid))set(hex(numbers.map(n=>n.valueAsNumber)))}
   return input
 })
 const sliders=['Hue','Saturation','Brightness'].map((name,i)=>{
   const label=el('label','field',form,name),input=el('input','',label)
   input.type='range';input.max=i?100:360
   input.oninput=()=>set(fromHSV(+sliders[0].value,sliders[1].value/100,sliders[2].value/100),true)
   return input
 })
 const hue=sliders[0]
 hue.className='spectrum'
 plane.after(hue.parentNode)
 function set(color,keepHSV=false){
   current=color.toLowerCase()
   sample.style.background=current
   code.value=current
   rgb(current).forEach((v,i)=>numbers[i].value=v)
   if(!keepHSV)hsv(current).forEach((v,i)=>sliders[i].value=Math.round(v*(i?100:1)))
   mark()
   plane.style.backgroundColor='hsl('+hue.value+' 100% 50%)'
   pointer.style.left=sliders[1].value+'%'
   pointer.style.top=(100-sliders[2].value)+'%'
   preview?.(current)
 }
 code.oninput=()=>{if(valid(code.value))set(code.value)}
 if(!session.word){
   const pick=button('Sample slide',async()=>{
     pick.disabled=true
     try{
       const writer=await loadWriter('pdf')
       const {canvas}=await writer.proof(session,session.slideIndex,Math.min(1,960/session.size[0]))
       if(!body.isConnected){canvas.width=1;return}
       canvas.className='sample-slide'
       canvas.setAttribute('aria-label','Tap a slide color')
       canvas.onclick=e=>{
         const b=canvas.getBoundingClientRect()
         const x=Math.floor((e.clientX-b.left)*canvas.width/b.width)
         const y=Math.floor((e.clientY-b.top)*canvas.height/b.height)
         set(hex([...canvas.getContext('2d').getImageData(x,y,1,1).data].slice(0,3)))
       }
       pick.replaceWith(canvas)
       canvas.scrollIntoView({block:'nearest'})
     }finally{pick.disabled=false}
   },'palette','choice',true)
   form.append(pick)
 }
 el('button','primary',form,'Apply').type='submit'
 form.onsubmit=e=>{e.preventDefault();apply(current)}
 refresh()
 set(current)
}
