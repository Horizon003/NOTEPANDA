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
    choose(p,'Gradient')
    p.get_by_label('End color',exact=True).fill('#ef705b')
    p.get_by_label('Color opacity').fill('63')
    assert p.locator('.scene .object.shape').first.evaluate('e=>e.style.opacity')=='0.63'
    p.wait_for_timeout(100)
    box=p.locator('.surface-area').bounding_box()
    assert box['y']+box['height'] <= p.locator('#sheet').bounding_box()['y']
    p.screenshot(path=str(OUTPUT/'gradient.png'))
    apply(p)
    obj=snap(p)['slides'][0]['objects'][0]
    assert obj['gradient']['end']=='#ef705b' and obj['opacity']==.63
    click(p,'Undo')
    assert snap(p)==before
    print('PASS gradient picker, live opacity, apply and undo')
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
    tool(p, 'Shape style')
    p.get_by_label('Shadow offset (px)').fill('8')
    p.get_by_label('Fill type').select_option('Gradient')
    p.get_by_label('End color').fill('#472890')
    p.get_by_label('Corner radius (% of short side)').fill('30')
    apply(p)
    assert snap(p)['slides'][0]['objects'][-1]['gradient']['end'] == '#472890'
    assert 'linear-gradient' in p.locator('.scene .object.shape').first.evaluate('e=>e.style.background')
    export_file(p, 'Editable PowerPoint (.pptx)', OUTPUT/'shape-style.pptx')
    with ZipFile(OUTPUT/'shape-style.pptx') as deck:
        slide = etree.fromstring(deck.read('ppt/slides/slide1.xml'))
        assert slide.xpath('//*[local-name()="outerShdw"]')
        assert slide.xpath('//*[local-name()="gradFill"]//*[local-name()="srgbClr" and translate(@val,"ABCDEF","abcdef")="472890"]')
        assert slide.xpath('//*[local-name()="gd" and @fmla="val 30000"]')
    assert not p.errors,p.errors
    print('PASS live color, cancel, slide sample, HEX, RGB, Undo and Redo')
    browser.close()
