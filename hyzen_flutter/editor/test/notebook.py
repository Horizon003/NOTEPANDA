"""Verify both packaged canvases without changing exported document colours."""
from runtime import browser_for, create, shot, start, sync_playwright

with sync_playwright() as pw:
    browser = browser_for(pw)
    for kind, template in [('word', 'Professional CV'), ('slides', 'Startup Pitch Deck')]:
        for dark in [False, True]:
            page = start(browser, kind, dark=dark)
            create(page, template, filename='Study notes')
            style = page.locator('.top').first.evaluate("""node => {
                const s = getComputedStyle(node)
                return [s.backgroundColor, s.color, s.backgroundSize, node.scrollWidth <= node.clientWidth]
            }""")
            print(kind, dark, style, flush=True)
            shot(page, kind + ('-dark' if dark else '-light'))
            assert style == ['rgb(255, 218, 83)', 'rgb(32, 32, 30)', '16px 16px, 16px 16px', True]
            page.close()
    browser.close()
