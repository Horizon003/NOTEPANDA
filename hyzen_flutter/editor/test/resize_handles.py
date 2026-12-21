"""Exercise every slide grip with a rotated shape and a pointer, then undo."""
from interactions import *
from math import cos,sin,radians

with sync_playwright() as pw:
    browser=browser_for(pw)
    p=start(browser,"slides",reduce=True)
    p.set_viewport_size({"width":768,"height":1024})
    click(p,"Create with Code")
    click(p,"Advanced")
    p.locator('.code-import textarea').fill(json.dumps({
        'format':'notepanda','version':'1.0','type':'presentation','aspectRatio':'16:9',
        'title':'Geometry','slides':[{'title':'Position','elements':[
          dict(type='rect',x=380,y=200,width=520,height=320,fill='#B05326')]}]}))
    click(p,'Preview')
    click(p,'Make Slides')
    until(p,'host.saved?.data')
    p.locator('.scene .object.shape').first.click()
    tool(p,'Rotate')
    input_value(p,20)
    apply(p)
    def obj():
        return snap(p)['slides'][0]['objects'][0]
    original=obj()
    assert original['angle']==20
    angle=radians(20)
    p.wait_for_timeout(200)
    p.screenshot(path=str(OUTPUT/'handles.png'))
    for side in ('nw','n','ne','w','e','sw','s','se'):
        x=('e' in side)-('w' in side)
        y=('s' in side)-('n' in side)
        def anchor(o):
            return (o['x']+o['w']/2-(x*o['w']*cos(angle)-y*o['h']*sin(angle))/2,
                    o['y']+o['h']/2-(y*o['h']*cos(angle)+x*o['w']*sin(angle))/2)
        drag(p,p.locator('.handle.'+side),14*(x*cos(angle)-y*sin(angle)),14*(y*cos(angle)+x*sin(angle)))
        changed=obj()
        assert (changed['w']>original['w']+.1)==bool(x),side
        assert (changed['h']>original['h']+.1)==bool(y),side
        assert all(abs(a-b)<.01 for a,b in zip(anchor(original),anchor(changed))),side
        click(p,'Undo')
        assert obj()==original
        print('PASS',side)
    small = snap(p)
    small["slides"][0]["objects"][0].update(x=620, y=330, w=18, h=14, angle=35)
    p.close()
    p=start(browser, "slides", size=(320, 740), data=json.dumps(small), reduce=True)
    p.locator(".scene .object.shape").first.click()
    for action in ["move", "remove", "se"]:
        target = p.locator(".handle." + action)
        box = target.bounding_box()
        assert box and min(box["width"], box["height"]) >= 47.9
    drag(p, p.locator(".handle.se"), 12, 20)
    assert obj()["w"] > 18 and obj()["h"] > 14
    click(p, "Undo")
    assert obj() == small["slides"][0]["objects"][0]
    print("PASS small rotated object and touch targets")
    assert not p.errors,p.errors
    browser.close()
