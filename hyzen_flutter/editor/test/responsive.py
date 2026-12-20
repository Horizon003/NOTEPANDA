"""Check layout bounds after live resizes, large text and reduced motion."""

from interactions import *

SIZES = [
    (248, 600),
    (280, 558),
    (320, 720),
    (360, 740),
    (390, 844),
    (430, 932),
    (768, 1024),
    (1024, 768),
    (844, 390),
    (640, 320),
    (568, 300),
    (360, 330),
    (320, 248),
]


def inspect(p, canvas=True):
    return p.evaluate(
        """canvas=>{
      const rect=n=>n.getBoundingClientRect(), visible=n=>n.offsetWidth>0&&n.offsetHeight>0
      const issues=[]
      const viewport=document.querySelector('.viewport')
      const head=document.querySelector('.top'),footer=document.querySelector('.footer')
      for(const n of document.querySelectorAll('.top,.top>button,.editor-dock,.view-bar,.footer,.context,.preview-actions,.blank-button,.gallery-grid,.gallery-grid button')){
        if(!visible(n))continue
        const r=rect(n)
        if(r.right>innerWidth+1||r.left < -1)issues.push([n.className,'horizontal',r.x,r.width])
        if(!n.closest('.gallery')&&(r.bottom>innerHeight+.5||r.top<-.5))issues.push([n.className,'vertical',r.y,r.height])
      }
      for(const n of document.querySelectorAll('.top>button,.category,.tool,.hide-tools,.view-bar button,.slide-thumb,.blank-button')){
        if(!visible(n))continue
        const r=rect(n)
        if(r.width<47.8||r.height<47.8)issues.push([n.className,n.ariaLabel,'touch',r.width,r.height])
      }
      if(canvas){
        const move=document.querySelector('.move-tab')
        const scroller=move.closest('.context-tools')||move.closest('.categories')
        if(!scroller||getComputedStyle(scroller).overflowX!=='auto'||!move.closest('.categories'))
          issues.push(['Move outside scrolling controls'])
        else{
          const previous=scroller.scrollLeft
          scroller.scrollLeft+=rect(move).right-rect(scroller).right
          if(rect(move).right>rect(scroller).right+1||rect(move).left<rect(scroller).left-1)issues.push(['Move unreachable'])
          scroller.scrollLeft=previous
        }
        const v=rect(viewport)
        if(v.height<62||v.width<144)issues.push(['viewport',v.width,v.height])
        if(v.top<rect(head).bottom-1||v.bottom>rect(footer).top+1)issues.push(['canvas occluded'])
        for(const sel of ['.move-tab','.top .export','.top .editor-title',document.querySelector('.slide-dots')?'.slide-dots':'.view-bar','.editor-dock','.viewport']){
          if(!visible(document.querySelector(sel)))issues.push([sel,'unavailable'])
        }
      }
      const doc=document.documentElement
      if(doc.scrollWidth>innerWidth+1||doc.scrollHeight>innerHeight+1)issues.push(['outer scroll',doc.scrollWidth,doc.scrollHeight])
      return issues
    }""",
        canvas,
    )


def resize(p, size):
    p.set_viewport_size({"width": size[0], "height": size[1]})
    p.evaluate("() => new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r())))")


def run(browser, kind, scale, dark):
    p = start(browser, kind, size=(320, 720), dark=dark, scale=scale, reduce=True)
    issues = []
    try:
        for size in (SIZES[0], SIZES[2], SIZES[6], SIZES[8]):
            resize(p, size)
            result = inspect(p, False)
            if result:
                issues.append(("gallery", size, result))
        resize(p, (390, 844))
        create(
            p,
            "Academic Report" if kind == "word" else "Corporate Business",
            "Community research findings and recommendations for the coming year",
        )
        tab(p, "Format" if kind == "word" else "Slides")
        for size in SIZES:
            resize(p, size)
            result = inspect(p)
            if result:
                issues.append(("editor", size, result))
                if len(issues) < 3:
                    shot(p, "failure-layout-" + kind + str(scale) + "-" + str(size[0]))
            if size in [(280, 558), (844, 390), (768, 1024)] and scale == 2:
                shot(p, "accessible-" + kind + "-" + str(size[0]))
        assert p.evaluate("document.documentElement.classList.contains('reduce')")
        # The system can change while a file is open. Do not re-create
        # the editor, lose a selection, or touch the saved model.
        saved = p.evaluate("host.saved.data")
        p.evaluate("() => {window.originalCanvas=document.querySelector('.viewport')}")
        p.evaluate(
            "prefs=>pandaAppearance(prefs)", {"dark": not dark, "scale": 3 - scale, "reduce": False}
        )
        resize(p, (320, 520))
        assert p.evaluate("originalCanvas===document.querySelector('.viewport')")
        assert p.evaluate("host.saved.data") == saved
        assert p.evaluate("document.documentElement.classList.contains('dark')") != dark
        assert not p.evaluate("document.documentElement.classList.contains('reduce')")
        assert p.evaluate("document.documentElement.style.getPropertyValue('--scale')") == str(3 - scale)
        assert not inspect(p)
        p.emulate_media(reduced_motion="reduce")
        until(p, "document.documentElement.classList.contains('reduce')")
        assert not p.errors, p.errors
    finally:
        p.close()
    print(kind, scale, dark, "Issues", issues, flush=True)
    return issues


if __name__ == "__main__":
    issues = []
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for kind in ["word", "slides"]:
            for scale in [1, 2]:
                issues.extend(run(browser, kind, scale, scale == 2))
        browser.close()
    assert not issues
    print("PASS", len(SIZES) * 4, "live editor layouts and 16 gallery layouts")
