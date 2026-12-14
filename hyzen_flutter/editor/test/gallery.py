"""Validate each real gallery preview without substituting screenshots for templates."""

from runtime import *
import sys

DIAGNOSTICS = r"""() => {
 const paper=document.querySelector('.hero-preview .paper')
 const rect=paper.getBoundingClientRect(), scale=rect.width/paper.offsetWidth, issues=[]
 const inner=n=>n.getBoundingClientRect()
 function normalized(r){
   return {x:(r.x-rect.x)/scale,y:(r.y-rect.y)/scale,w:r.width/scale,h:r.height/scale}
 }
 function intersect(a,b){
    return Math.min(a.right,b.right)-Math.max(a.left,b.left)>scale&&Math.min(a.bottom,b.bottom)-Math.max(a.top,b.top)>scale
 }
 const rich=paper.querySelector(':scope>.rich')
 const elements=[...paper.querySelectorAll('.object')]
 const images=elements.filter(e=>e.classList.contains('image'))
 for(const img of paper.querySelectorAll('img'))if(!img.naturalWidth)issues.push('Unreadable image')
 const allText=[]
 const tree=document.createTreeWalker(paper,NodeFilter.SHOW_TEXT)
 for(let node;node=tree.nextNode();){
   if(!node.textContent.trim())continue
   const r=new Range()
   r.selectNodeContents(node)
   const text=node.textContent.trim().slice(0,25)
   const o=node.parentElement.closest('.object')
   for(const b of r.getClientRects()){
     if(!b.width||!b.height)continue
     if(b.left<rect.left-1||b.right>rect.right+1||b.top<rect.top-1||b.bottom>rect.bottom+1)
       issues.push(text+' outside page')
     if(o?.matches('.object.text')){
       const box=inner(o)
       if (b.bottom>box.bottom+scale*5||b.right>box.right+scale*5)
         issues.push(text+' exceeds text box by '+Math.round(Math.max(b.bottom-box.bottom,b.right-box.right)/scale))
     }
     if(allText.some(p=>p.obj!==o&&intersect(p.box,b)))issues.push(text+' overlaps text')
     if(images.some(i=>intersect(inner(i),b)))issues.push(text+' overlaps an image')
     allText.push({box:b,obj:o})
   }
 }
 if(rich){
   const bottom=inner(paper.querySelector('.preview-footer')).top
   if(inner(rich).bottom>bottom)issues.push('Overflows footer')
 }
 return {bottom:rich?Math.round(normalized(inner(rich)).y+normalized(inner(rich)).h):null,issues:[...new Set(issues)],words:paper.innerText.split(/\s+/).length,objects:elements.length,
  tables:paper.querySelectorAll('table').length,images:images.length}
}"""


def inspect(p):
    p.evaluate("""async()=>{await document.fonts.ready; await Promise.all([...document.querySelectorAll('.hero-preview img')].map(i=>i.decode()))
    await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve()))) }""")
    return p.evaluate(DIAGNOSTICS)


def check(browser, kind):
    p = start(browser, kind, (1030, 830 if kind == "word" else 768))
    try:
        until(p, "[...document.querySelectorAll('.tile .thumbnail')].every(n=>n.firstChild)")
        labels = p.locator(".gallery-grid button").evaluate_all("nodes=>nodes.map(n=>n.ariaLabel)")
        assert len(labels) == (12 if kind == "word" else 11), labels
        shot(p, "templates-" + kind)
        p.set_viewport_size(dict(width=390, height=844))
        shot(p, kind + "-gallery")
        results = {}
        for i, name in enumerate(labels, 1):
            click(p, name)
            p.wait_for_selector(".hero-preview .paper")
            states = []
            for j in range(1 if kind == "word" else 10):
                if j:
                    click(p, "Next slide")
                entry = inspect(p)
                states.append(entry)
                if entry["issues"]:
                    print("LAYOUT", name, j + 1, entry["issues"], flush=True)
                    shot(p, "preview-issue-" + kind + str(i) + "-" + str(j))
                if j == 0 and i in [1, 3, 10]:
                    shot(p, kind + "-template-" + str(i))
                assert entry["words"] > 1, entry
            print(
                kind,
                name,
                "layouts",
                len(states),
                "text words",
                sum(st["words"] for st in states),
                flush=True,
            )
            results[name] = states
            click(p, "Back")
        assert not p.errors, p.errors
        (OUTPUT / ("gallery-" + kind + ".json")).write_text(json.dumps(results, indent=2))
        return sum(1 for batch in results.values() for state in batch if state["issues"])
    finally:
        p.close()


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = browser_for(pw)
        count = sum(check(browser, k) for k in (sys.argv[1:] or ["word", "slides"]))
        browser.close()
    assert count == 0, str(count) + " layouts need attention"
    print("PASS gallery")
