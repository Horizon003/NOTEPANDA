"""Exercise Android-style touch sequences in a local mobile Chromium context."""

from interactions import *
from math import hypot


class Touch:
    def __init__(self, p):
        self.cdp = p.context.new_cdp_session(p)
        self.p = p

    def send(self, phase, *points):
        self.cdp.send(
            "Input.dispatchTouchEvent",
            dict(
                type="touch" + phase,
                touchPoints=[
                    dict(x=x, y=y, id=i + 1, radiusX=2, radiusY=2) for i, (x, y) in enumerate(points)
                ],
            ),
        )

    def slide(self, start, delta, hold=False, cancel=False):
        x, y = start
        self.send("Start", start)
        if hold:
            self.p.wait_for_selector(".slide-thumb.lifted")
        for i in range(1, 6):
            self.send("Move", (x + delta[0] * i / 5, y + delta[1] * i / 5))
        self.send("Cancel" if cancel else "End")
        self.p.wait_for_timeout(390)

    def pinch(self, center):
        x, y = center
        self.send("Start", (x - 35, y), (x + 35, y))
        for d in range(40, 91, 10):
            self.send("Move", (x - d, y), (x + d, y))
        self.send("End")
        self.p.wait_for_timeout(250)


def center(node):
    b = node.bounding_box()
    assert b
    return b["x"] + b["width"] / 2, b["y"] + b["height"] / 2


def slide_drag(p):
    begin(p, "Startup Pitch Deck")
    t = Touch(p)
    ids = lambda: [s["id"] for s in snap(p)["slides"]]
    start = ids()
    assert not p.locator(".slide-strip").is_visible()
    assert not p.locator(".view-bar").is_visible()
    shot(p,"slides-collapsed")
    t.slide((248,145),(-130,0))
    assert p.locator('.slide-thumb[aria-current=true]').get_attribute('data-index')=='1'
    click(p,"Slide thumbnails")
    shot(p,"slides-expanded")
    click(p,"Slide 1")
    click(p,"Slide thumbnails")
    assert not p.locator(".slide-strip").is_visible()
    click(p,"Slide thumbnails")
    thumbs = p.locator(".slide-thumb")
    tab(p, "Slides")
    a = center(thumbs.nth(0))
    c = center(thumbs.nth(2))
    t.slide(a, (c[0] - a[0], 0), hold=True)
    assert ids()[:3] == [start[1], start[2], start[0]], ids()
    assert thumbs.nth(2).get_attribute("aria-current") == "true"
    click(p, "Undo")
    assert ids() == start
    click(p, "Redo")
    assert ids()[2] == start[0]
    prior = ids()
    t.slide(center(thumbs.nth(1)), (86, 0), hold=True, cancel=True)
    assert ids() == prior
    t.slide(center(thumbs.nth(2)), (-130, 0))
    assert p.locator(".slide-strip").evaluate("e=>e.scrollLeft") > 55
    assert ids() == prior
    shot(p, "slide-strip")
    p.set_viewport_size(dict(width=660, height=320))
    if p.locator('.editor-dock button[aria-label="Slides"]').get_attribute('aria-expanded') != 'true':
        tab(p, "Slides")
    tool(p, "Thumbnails")
    assert p.locator(".slide-strip").is_visible()
    assert p.locator(".slide-dots").is_visible()
    shot(p, "compact-slides")


def object_motion(p):
    slides = p.evaluate("pandaConfig.kind==='slides'")
    begin(p, "Blank Presentation" if slides else "Blank Document")
    t = Touch(p)
    tab(p, "Insert")
    tool(p, "Shape")
    choose(p, "Rectangle")
    p.wait_for_selector(".handle.move")

    def obj():
        model = snap(p)
        return (model["slides"][0] if slides else model)["objects"][0]

    original = obj()
    t.slide(center(p.locator(".scene .object.shape")), (25, 14))
    assert obj()["x"] > original["x"]
    click(p,"Undo")
    assert obj() == original
    slider=p.locator(".size-control input")
    slider.evaluate("""el=>{
        el.value=Number(el.value)*.75
        el.dispatchEvent(new Event("input"))
        el.dispatchEvent(new Event("change"))
    }""")
    assert abs(obj()["w"] - original["w"]*.75)<1
    click(p,"Undo")
    assert obj() == original
    initial = obj()
    move = p.locator(".handle.move")
    for b in [move, p.locator(".handle.remove"), p.locator(".handle.se")]:
        box = b.bounding_box()
        assert box["height"] >= 47.9 and box["width"] >= 47.9, box
    t.slide(center(move), (-24, -19), cancel=True)
    assert obj() == initial
    t.slide(center(move), (24, 20))
    moved = obj()
    assert moved["x"] > initial["x"] and moved["y"] > initial["y"], (moved, initial)
    tab(p, "Move")
    t.slide(center(p.locator(".scene .object.shape")), (-27, -18))
    assert obj()["x"] < moved["x"]
    assert p.locator(".typing").count() == 0
    right = p.locator('.context-tools button[aria-label="Right"]')
    right.scroll_into_view_if_needed()
    before_hold = obj()
    t.send("Start", center(right))
    p.wait_for_timeout(830)
    t.send("End")
    assert obj()["x"] >= before_hold["x"] + 3
    after_hold = obj()
    p.wait_for_timeout(200)
    assert obj() == after_hold
    click(p, "Undo")
    assert obj() == before_hold
    tab(p, "Move")
    before = obj()
    zoom = float(p.locator(".zoom-label").inner_text().replace("%", ""))
    p.evaluate("""() => {
      window.trace=[]
      for(const evt of ['touchstart','touchmove','touchcancel','touchend','pointerdown','pointercancel']){
        window.addEventListener(evt,e=>trace.push([e.type,e.touches?.length,e.target.className,
          document.querySelector('.zoom-label').innerText,e.defaultPrevented]),{passive:true})
      }
    }""")
    t.pinch(center(p.locator(".viewport")))
    changed = float(p.locator(".zoom-label").inner_text().replace("%", ""))
    assert changed > zoom * 1.9, (zoom, changed, p.evaluate("trace"))
    assert obj() == before
    for b in [move, p.locator(".handle.remove"), p.locator(".handle.se")]:
        box = b.bounding_box()
        assert box["height"] >= 47.9 and box["width"] >= 47.9, box
    shot(p, "zoom-" + ("slides" if slides else "word"))
    # A swipe over blank canvas is a pan, even while the Move category is active.
    v = p.locator(".viewport")
    x, y = center(v)
    pan = v.evaluate("v=>v.scrollLeft")
    start = (x + 113, y + v.bounding_box()["height"] * 0.405)
    assert p.evaluate(
        'point=>!document.elementFromPoint(...point).closest(".object,.handle")', list(start)
    )
    t.slide(start, (-65, -15))
    assert v.evaluate("v=>v.scrollLeft") > pan + 20, (pan, v.evaluate("v=>v.scrollLeft"))
    if slides: click(p,"Canvas options")
    click(p, "Fit to screen")
    assert obj() == before
    t.slide(center(p.locator(".handle.se")), (18, 15))
    assert obj()["w"] > before["w"]
    click(p, "Undo")
    assert obj() == before
    click(p, "Redo")
    assert obj()["w"] > before["w"]
    p.locator(".handle.remove").tap()
    model = snap(p)
    assert not (model["slides"][0] if slides else model)["objects"]
    click(p, "Undo")
    assert obj()["w"] > before["w"]


def scrub_zoom(p, template):
    create(p, template)
    if p.locator(".slide-dots").count(): click(p,"Canvas options")
    label = p.locator(".zoom-label")
    before = label.inner_text()
    x, y = center(label)
    touch = Touch(p)
    touch.send("Start", (x, y))
    touch.send("Move", (x + 52, y))
    until(p, "text => document.querySelector('.zoom-label').innerText !== text", before)
    during = label.inner_text()
    touch.send("End")
    p.wait_for_timeout(350)
    assert label.inner_text() == during
    label.tap()
    until(p, "document.querySelector('.zoom-label').innerText === '100%'", timeout=2500)


if __name__ == "__main__":
    tests = {
        "word-zoom": ("word", lambda p: scrub_zoom(p, "Academic Report")),
        "slides-zoom": ("slides", lambda p: scrub_zoom(p, "Startup Pitch Deck")),
        "reorder": ("slides", slide_drag),
        "word": ("word", object_motion),
        "slides": ("slides", object_motion),
    }
    failed = []
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for name in sys.argv[1:] or tests:
            kind, fn = tests[name]
            print("START", name, flush=True)
            p = start(browser, kind)
            try:
                fn(p)
                assert not p.errors, p.errors
                print("PASS", name, flush=True)
            except Exception:
                failed.append(name)
                traceback.print_exc()
                show(p)
                shot(p, "failure-touch-" + name)
            finally:
                p.close()
        browser.close()
    assert not failed, failed
