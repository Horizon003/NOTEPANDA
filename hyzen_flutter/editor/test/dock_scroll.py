from interactions import *

with sync_playwright() as pw:
    browser=browser_for(pw)
    for w,scale in [(320,1),(390,1),(320,2)]:
        p=start(browser,'slides',size=(w,784),reduce=True,scale=scale,dark=scale==2)
        p.set_default_timeout(5500)
        begin(p,'Blank Presentation')
        def check(state):
            metrics=p.locator('.move-tab').evaluate("""move=>{
                const pane=move.closest('.context-tools')||move.closest('.categories')
                const left=()=>move.getBoundingClientRect().left
                pane.scrollLeft=0
                const x=left()
                pane.scrollLeft=pane.scrollWidth
                const delta=x-left()
                const inside=left()>=pane.getBoundingClientRect().left-1&&move.getBoundingClientRect().right<=pane.getBoundingClientRect().right+1
                return {inside,delta,scroll:pane.scrollLeft}
            }""")
            assert metrics['inside'] and metrics['delta']>40 and abs(metrics['scroll']-metrics['delta'])<1,metrics
            assert p.locator('.footer').bounding_box()['height'] < 110
            p.screenshot(path=str(OUTPUT/f'dock-{state}-{w}-{scale}.png'))
        p.screenshot(path=str(OUTPUT/f'dock-home-{w}-{scale}.png'))
        check('end')
        tab(p,'Text')
        choose(p,'Add a text box')
        p.wait_for_timeout(200)
        p.screenshot(path=str(OUTPUT/f'dock-text-{w}-{scale}.png'))
        check('selected')
        tab(p,'Move')
        old=snap(p)['slides'][0]['objects'][0]['x']
        tool(p,'Right')
        assert snap(p)['slides'][0]['objects'][0]['x']==old+1
        action(p,'.finish')
        assert p.locator('.category[data-key=templates]').evaluate('e=>e.getBoundingClientRect().left>=0')
        assert not p.errors,p.errors
        print('PASS scrolling Move, one row, nudge and reset',w,scale)
        p.close()
    browser.close()
