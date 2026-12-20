"""Check that color values remain accessible without being painted over the swatches."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    for width, dark, scale in [(390, False, 1), (320, True, 2)]:
        p = start(browser, 'slides', size=(width, 844), dark=dark, scale=scale, reduce=True)
        p.set_default_timeout(6000)
        begin(p, 'Blank Presentation')
        tab(p, 'Text')
        choose(p, 'Add a heading')
        p.wait_for_timeout(250)
        p.keyboard.type('Study with NotePanda')
        tool(p, 'Color')
        panel = p.locator('dialog')
        assert panel.locator('.swatch:visible').count() >= 35
        assert panel.locator('.swatch:visible').evaluate_all("""buttons => buttons.every(b => {
            const style = getComputedStyle(b, ':before')
            return !b.textContent && b.ariaLabel === b.title && b.offsetWidth >= 48 &&
                   style.width === style.height && parseFloat(style.width) >= 32 &&
                   style.backgroundColor !== 'rgba(0, 0, 0, 0)'
        })""")
        choose(p, '#ff5757')
        p.screenshot(path=str(OUTPUT/f'quick-{width}.png'))
        choose(p, 'All colors')
        assert panel.locator('.sheet-body').evaluate('e => e.scrollWidth <= e.clientWidth')
        p.screenshot(path=str(OUTPUT/f'colors-{width}.png'))
        choose(p, 'Mix color')
        p.get_by_label('HEX', exact=True).fill('#3563db')
        p.screenshot(path=str(OUTPUT/f'mix-{width}.png'))
        choose(p, 'Back to colors')
        search = p.get_by_label('Search colors')
        search.fill('xxx')
        assert panel.get_by_text('No colors found').is_visible()
        search.fill('#3165da')
        choose(p, 'Use color')
        apply(p)
        assert snap(p)['slides'][0]['objects'][0]['color'] == '#3165da'
        click(p, 'Undo')
        assert snap(p)['slides'][0]['objects'][0]['color'] != '#3165da'
        assert not p.errors, p.errors
        print('PASS swatches, mixer, search, apply and undo', width, dark, scale)
        p.context.close()
    browser.close()
