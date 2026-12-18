"""Pick a color from the unadorned slide, check cancel and one-step history."""
from interactions import *
with sync_playwright() as pw:
    browser=browser_for(pw)
    p=start(browser,'slides',size=(320,740),reduce=True)
    p.set_default_timeout(7000)
    begin(p,'Blank Presentation')
    tab(p,'Insert')
    tool(p,'Shape')
    choose(p,'Rounded rectangle')
    before=snap(p)
    def picker():
        tool(p,'Fill')
        p.locator('summary').click()
        return p.locator('input[aria-label=HEX]')
    code=picker()
    code.fill('#268B71')
    assert p.locator('.scene .object.shape').first.evaluate('e=>e.style.backgroundColor')=='rgb(38, 139, 113)'
    choose(p,'Close')
    assert snap(p)==before
    code=picker()
    choose(p,'Sample slide')
    p.locator('.sample-slide').click(position=dict(x=6,y=6))
    assert code.input_value().lower()==before['slides'][0]['bg'].lower()
    code.fill('#268B71')
    assert p.get_by_label('Green',exact=True).input_value()=='139'
    p.screenshot(path=str(OUTPUT/'custom-color.png'))
    apply(p)
    after=snap(p)
    assert after['slides'][0]['objects'][-1]['fill']=='#268b71'
    click(p,'Undo')
    assert snap(p)==before
    click(p,'Redo')
    assert snap(p)==after
    assert not p.errors,p.errors
    print('PASS live color, cancel, slide sample, HEX, RGB, Undo and Redo')
    browser.close()
