"""Reproducible product review screenshots from the compiled offline editor."""

from interactions import (
    action,
    browser_for,
    click,
    create,
    drag,
    OUTPUT,
    start,
    sync_playwright,
    tab,
    tool,
    until,
)

REVIEW = OUTPUT / "review"
REVIEW.mkdir(exist_ok=True)


def capture(p, name):
    p.evaluate("document.fonts.ready")
    p.wait_for_timeout(560)
    assert not p.errors, p.errors
    assert p.evaluate("document.documentElement.scrollWidth<=innerWidth+1")
    p.screenshot(path=str(REVIEW / (name + ".png")))
    print("Captured", name)


def word(browser, dark):
    p = start(browser, dark=dark)
    suffix = "-dark" if dark else "-light"
    try:
        capture(p, "word-gallery" + suffix)
        if not dark:
            click(p, "Professional CV")
            p.wait_for_selector(".hero-preview .paper")
            capture(p, "word-preview")
            click(p, "Back")
        create(p, "Academic Report", "Community pharmacy access")
        capture(p, "word-canvas" + suffix)
        tab(p, "Format")
        capture(p, "word-format" + suffix)
        if dark:
            click(p, "Export")
            capture(p, "word-export")
            return
        tool(p, "Styles")
        capture(p, "word-styles")
        p.keyboard.press("Escape")
        p.wait_for_selector("dialog", state="hidden")
        p.close()
        p = start(browser)
        create(p, "Professional Report", "Service review")
        action(p, ".scene .object.image")
        p.wait_for_selector(".handle.move")
        capture(p, "word-image")
        tab(p, "Move")
        capture(p, "word-move")
        tab(p, "Image")
        tool(p, "Crop")
        p.locator("dialog input[type=range]").first.fill("14")
        capture(p, "word-crop")
    finally:
        p.close()


def slides(browser, dark):
    p = start(browser, "slides", dark=dark)
    suffix = "-dark" if dark else "-light"
    try:
        capture(p, "slides-gallery" + suffix)
        if not dark:
            click(p, "Startup Pitch Deck")
            for _ in range(2):
                click(p, "Next slide")
            capture(p, "slides-preview")
            click(p, "Back")
        create(p, "Startup Pitch Deck", "Study Desk")
        tab(p, "Slides")
        capture(p, "slides-canvas" + suffix)
        if dark:
            tool(p, "Layout")
            capture(p, "slides-layout")
            return
        action(p, ".scene .object.image")
        p.wait_for_selector(".handle.move")
        capture(p, "slides-image")
        tab(p, "Move")
        capture(p, "slides-move")
        drag(p, p.locator(".handle.move"), -14, 13)
        click(p, "Undo")
        until(p, "host.saved && document.querySelector('#busy').hidden")
        click(p, "Export")
        capture(p, "slides-export")
    finally:
        p.close()


if __name__ == "__main__":
    import sys

    with sync_playwright() as pw:
        browser = browser_for(pw)
        for kind, run in [("word", word), ("slides", slides)]:
            if len(sys.argv) > 1 and kind not in sys.argv:
                continue
            for dark in (False, True):
                run(browser, dark)
        browser.close()
