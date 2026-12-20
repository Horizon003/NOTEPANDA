"""Exercise touch inspectors against the locally bundled presentation editor."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    p = start(browser, 'slides', size=(390,844), reduce=True)
    p.set_default_timeout(5500)
    begin(p, 'Blank Presentation')
    def shot(name):
        p.screenshot(path=str(OUTPUT/(name+'.png')))
        assert not p.errors, p.errors
    def obj():
        return snap(p)['slides'][0]['objects'][-1]
    def finish():
        action(p,'.finish')
    def fill(label, value):
        p.get_by_label(label, exact=True).fill(str(value))
    shot('blank')
    tab(p, 'Templates')
    fill('Search presentation templates','Academic')
    choose(p, 'Academic Presentation')
    shot('templates')
    choose(p, 'Apply all 10 pages')
    assert len(snap(p)['slides']) == 10
    click(p,'Undo')
    assert len(snap(p)['slides']) == 1
    print('PASS templates and undo')
    tab(p,'Text')
    choose(p,'Add a heading')
    p.wait_for_timeout(250)
    p.keyboard.type('Note Panda')
    shot('typing')
    assert obj()['doc']['content'][0]['content'][0]['text']=='Note Panda',obj()
    tool(p,'Font')
    choose(p,'Dancing Script')
    shot('fonts')
    apply(p)
    assert obj()['family']=='Dancing Script'
    tool(p,'Font size')
    fill('Points',79)
    apply(p)
    assert obj()['fontSize']==105.33,obj()
    tool(p,'Format')
    choose(p,'Underline')
    choose(p,'Diamond')
    choose(p,'left')
    shot('format')
    apply(p)
    assert obj()['align']=='left'
    assert '◆' in str(obj()['doc']) and 'underline' in str(obj()['doc'])
    tool(p,'Color')
    choose(p,'Mix color')
    p.locator('.color-plane').click(position={'x':90,'y':45})
    fill('HEX','#FF5757')
    shot('palette')
    apply(p)
    assert obj()['color']=='#ff5757'
    tool(p,'Position')
    choose(p,'Advanced')
    fill('Width (px)',640)
    fill('X (px)',30)
    fill('Rotation (°)',12)
    shot('position')
    apply(p)
    assert obj()['w']==640 and obj()['angle']==12 and obj()['x']==30
    tool(p,'Position')
    choose(p,'Align')
    choose(p,'Center')
    assert obj()['x']==320
    shot('text')
    print('PASS selected heading, font, color, format, advanced geometry, alignment')
    finish()
    tab(p,'Elements')
    choose(p,'Shape')
    choose(p,'Rounded rectangle')
    tool(p,'Corners')
    fill('Sides',7)
    fill('Corner rounding',48)
    shot('corners')
    apply(p)
    assert obj()['style']=='polygon' and obj()['sides']==7
    before=snap(p)
    tool(p,'Corners')
    fill('Sides',12)
    choose(p,'Close')
    assert snap(p)==before
    tool(p,'Shape')
    shot('shapes')
    choose(p,'Triangle')
    assert obj()['sides']==3
    click(p,'Undo')
    assert snap(p)==before
    export_file(p,'Editable PowerPoint (.pptx)',OUTPUT/'studio.pptx')
    with ZipFile(OUTPUT/'studio.pptx') as z:
        slide=etree.fromstring(z.read('ppt/slides/slide1.xml'))
        assert not slide.xpath('//*[local-name()="p"]/*[local-name()="pPr"][preceding-sibling::*]')
        assert len(slide.xpath('//*[local-name()="quadBezTo"]'))==7
    print('PASS shape replacement, rounded polygon, cancel and editable export')
    browser.close()
