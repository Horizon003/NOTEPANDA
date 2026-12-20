// Compute candidates once on pointer down. Only compare neighbours along the
// row or column being arranged, so unrelated objects don't pull a drag.
export function gaps(items,span){
 const sorted=[...items].sort((a,b)=>a[0]-b[0])
 const candidates=[]
 for(let i=1;i<sorted.length;i++){
   const [left,lw]=sorted[i-1],[right,rw]=sorted[i]
   const gap=right-left-lw
   if(gap<0)continue
   if(gap>=span)candidates.push(left+lw+(gap-span)/2)
   candidates.push(left-gap-span,right+rw+gap)
 }
 return candidates
}
export function spacingTargets(neighbours, group, horizontal) {
  const [axis, span, cross, crossSpan] = horizontal
    ? ['x', 'w', 'y', 'h']
    : ['y', 'h', 'x', 'w']
  const aligned = neighbours.filter(item =>
    item[cross] < group[cross] + group[crossSpan] &&
    group[cross] < item[cross] + item[crossSpan])
  return gaps(aligned.map(item => [item[axis], item[span]]), group[span])
}
export function nearest(value,targets,tolerance){
 let best=null
 for(const n of targets){
   const delta=Math.abs(n-value)
   if(delta<tolerance){tolerance=delta;best=n}
 }
 return best
}
export function snapSize(start,size,sign,targets,sizes,mode,tolerance,step){
 if(!sign||mode==='free')return [size.live,null]
 const fixed=sign>0?start:start+size.original
 const edge=fixed+sign*size.live
 const match=mode==='grid'?Math.round(edge/step)*step:nearest(edge,targets,tolerance)
 if(match!==null&&(match-fixed)*sign>=8)return [(match-fixed)*sign,match]
 if(mode==='grid')return [size.live,null]
 const same=nearest(size.live,sizes,tolerance)
 return same!==null?[same,fixed+sign*same]:[size.live,null]
}
