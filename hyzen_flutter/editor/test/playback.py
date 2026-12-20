"""Exercise full-screen slide playback, including interrupted effects."""

from touch import Touch
from interactions import *


def animated_session(browser):
    # Start with a real gallery template. Insert deterministic effect data
    # through the same project reader that restores a saved Workspace project.
    p = start(browser, "slides")
    try:
        create(p, "Startup Pitch Deck", "The study desk")
        model = snap(p)
        for s in model["slides"]:
            s["transition"] = "push"
            s["objects"][0].update(entrance="rise", exit="fade")
        return json.dumps(model)
    finally:
        p.close()


def exercise(browser, model, reduce):
    p = start(browser, "slides", size=(844, 390), data=model, reduce=reduce)
    try:
        p.evaluate("""() => {
           window.effects=[];
           const animate=Element.prototype.animate
           Element.prototype.animate=function(frames,timing){
              if(this.closest('.playback'))effects.push({frames,timing});
              return animate.call(this,frames,timing)
           }
        }""")
        click(p, "Canvas options"); click(p, "Play slideshow")
        p.wait_for_selector(".playback[open]")
        p.wait_for_timeout(660)
        counter = lambda: p.locator(".play-controls span").inner_text()
        assert counter() == "1 / 10"
        effects = p.evaluate("effects")
        assert not effects if reduce else any("translateY(56px)" in str(a["frames"]) for a in effects), (
            effects
        )
        shot(p, "present-" + ("reduced" if reduce else "motion"))
        touch = Touch(p)
        touch.slide((560, 150), (-160, 0))
        assert counter() == "2 / 10", counter()
        touch.slide((500, 160), (-160, 0), cancel=True)
        assert counter() == "2 / 10", "A cancelled gesture must not change slides"
        if not reduce:
            # Interrupt a real pending exit animation.
            p.evaluate("""() => {
              const press=label=>document.querySelector('dialog [aria-label="'+label+'"]').click()
              press('Next')
              press('Next')
              press('Previous')
            }""")
            p.wait_for_timeout(440)
            assert counter() == "1 / 10", counter()
            p.keyboard.press("ArrowRight")
            p.wait_for_timeout(410)
            assert counter() == "2 / 10"
        p.touchscreen.tap(422, 180)
        p.wait_for_selector(".play-controls.concealed")
        p.touchscreen.tap(422, 180)
        p.wait_for_selector(".play-controls:not(.concealed)")
        p.touchscreen.tap(165, 165)
        assert counter() == "1 / 10"
        p.mouse.click(680, 180)
        p.wait_for_timeout(390)
        assert counter() == "2 / 10"
        if not reduce:
            p.evaluate("""() => {
              document.querySelector('dialog [aria-label="Next"]').click()
              window.pandaBack()
              document.querySelector('button[aria-label="Play slideshow"]').click()
            }""")
            p.wait_for_timeout(700)
            assert counter() == "1 / 10", counter()
        p.keyboard.press("Escape")
        p.wait_for_selector(".playback", state="detached")
        assert p.evaluate("host.saved") is None
        assert not p.errors, p.errors
        print("PASS playback", "reduced motion" if reduce else "full motion")
    except Exception:
        shot(p, "failure-playback")
        raise
    finally:
        p.close()


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = browser_for(pw)
        data = animated_session(browser)
        for reduced in (False, True):
            exercise(browser, data, reduced)
        browser.close()
