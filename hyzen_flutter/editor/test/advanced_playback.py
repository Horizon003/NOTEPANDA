from interactions import *
with sync_playwright() as pw:
    browser=browser_for(pw)
    p=start(browser,'slides',size=(360,800))
    p.set_default_timeout(6000)
    begin(p,'Blank Presentation')
    tab(p,'Insert')
    tool(p,'Shape')
    choose(p,'Rounded rectangle')
    tool(p,'Animate')
    choose(p,'Pop')
    p.get_by_label('Start',exact=True).select_option('tap')
    p.get_by_label('Exit',exact=True).select_option('wipe')
    p.get_by_label('Duration (ms)').fill('800')
    p.screenshot(path=str(OUTPUT/'animation.png'))
    apply(p)
    item=p.locator('.play-content .object').first
    p.wait_for_selector('.playback[open]')
    assert item.evaluate("e=>e.style.visibility==='hidden'")
    click(p,'Next')
    assert item.evaluate('e=>e.getAnimations().some(a=>a.effect.getTiming().duration===800)')
    click(p,'Close slideshow')
    tab(p, 'Slides')
    tool(p, 'Animation order')
    p.locator('dialog input[type=number]').fill('3')
    apply(p)
    assert snap(p)['slides'][0]['objects'][0]['order'] == 3
    click(p, 'Undo')
    assert not snap(p)['slides'][0]['objects'][0].get('order')
    click(p, 'Redo')
    model=snap(p)
    o=model['slides'][0]['objects'][0]
    assert (o['entrance'],o['exit'],o['trigger'])==('pop','wipe','tap')
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "tap-timing.pptx")
    with ZipFile(OUTPUT / "tap-timing.pptx") as deck:
        slide = etree.fromstring(deck.read("ppt/slides/slide1.xml"))
        assert slide.xpath('//*[local-name()="cTn" and @nodeType="clickEffect"]')
        assert len(slide.xpath('//*[local-name()="cTn" and @dur="800"]')) == 2
    assert not p.errors,p.errors
    p.close()
    p=start(browser,'slides',size=(360,800),data=json.dumps(model),reduce=True)
    click(p,'Canvas options'); click(p,'Play slideshow')
    click(p,'Next')
    assert p.locator('.play-content .object').first.evaluate("e=>!e.getAnimations().length&&e.style.visibility!=='hidden'")
    click(p,'Close slideshow')
    assert not p.errors,p.errors
    print('PASS tap, duration, animation restore and reduced motion')
    browser.close()
