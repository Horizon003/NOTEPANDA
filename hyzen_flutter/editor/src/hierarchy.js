import {uid} from './model.js'

// Keep slide coordinates on leaves. Existing projects only have the outer key.
export function pathOf(o){
  return o.group?[o.group,...(o.childrenOf||[])]:[]
}
export function setPath(o,path){
  if(path.length)o.group=path[0]
  else delete o.group
  if(path.length>1)o.childrenOf=path.slice(1)
  else delete o.childrenOf
}
export function block(list,o,depth=0){
  const key=pathOf(o)[depth]
  return key?list.filter(p=>pathOf(p)[depth]===key):[o]
}
export function makeGroup(list,selected){
  const members=new Set(selected)
  if(selected.length<2||selected.some(o=>o.locked||o.hidden||pathOf(o).length>=16))throw Error('Choose visible, unlocked layers with fewer than 16 group levels.')
  if(selected.some(o=>block(list,o).some(child=>!members.has(child))))throw Error('Select the whole group before grouping again.')
  const key=uid()
  const ordered=list.filter(o=>members.has(o))
  const slot=list.indexOf(ordered.at(-1))-ordered.length+1
  for(const o of ordered)setPath(o,[key,...pathOf(o)])
  const rest=list.filter(o=>!members.has(o))
  rest.splice(slot,0,...ordered)
  list.splice(0,list.length,...rest)
}
export function ungroup(list,o){
  if(!o.group)return
  for(const item of block(list,o))setPath(item,pathOf(item).slice(1))
}
export function normalizeGroups(list){
  const counts=new Map()
  for(const o of list)for(const key of pathOf(o))counts.set(key,(counts.get(key)||0)+1)
  for(const o of list)setPath(o,pathOf(o).filter(key=>counts.get(key)>1))
}
export function reorderBlock(list,o,target){
  if(!target||o===target)return false
  const a=pathOf(o),b=pathOf(target)
  let depth=0
  while(depth<a.length&&a[depth]===b[depth])depth++
  const from=block(list,o,depth),to=block(list,target,depth)
  if([...from,...to].some(item=>item.locked))return false
  const front=list.indexOf(o)<list.indexOf(target)
  const rest=list.filter(item=>!from.includes(item))
  const slot=front?rest.indexOf(to.at(-1))+1:rest.indexOf(to[0])
  rest.splice(slot,0,...from)
  list.splice(0,list.length,...rest)
  return true
}

// Within the nearest common parent, reorder whole siblings, not individual
// leaves. The same ordering is passed to the slide renderer and PPTX writer.
export function arranged(list,items,operation){
 if(!items.length)return list
 const selected=new Set(items)
 const path=pathOf(items[0])
 let depth=0
 while(depth<path.length&&items.every(o=>pathOf(o)[depth]===path[depth])&&block(list,items[0],depth).some(o=>!selected.has(o)))depth++
 const siblings=depth?block(list,items[0],depth-1):list
 const groups=new Map()
 for(const o of siblings){
   const key=pathOf(o)[depth]||o
   if(!groups.has(key))groups.set(key,[])
   groups.get(key).push(o)
 }
 const order=[...groups.values()]
 const active=g=>selected.has(g[0])
 if(order.some(g=>g.some(o=>selected.has(o)!==active(g))))return list
 const up=['front','up'].includes(operation)
 if(operation==='front'||operation==='back')order.sort((a,b)=>(Number(active(a))-Number(active(b)))*(up?1:-1))
 else {
   const d=up?1:-1
   for(let i=up?order.length-2:1;up?i>=0:i<order.length;i-=d){
     if(active(order[i])&&!active(order[i+d]))[order[i],order[i+d]]=[order[i+d],order[i]]
   }
 }
 const flat=order.flat()
 let i=0
 const local=new Set(siblings)
 return list.map(o=>local.has(o)?flat[i++]:o)
}
