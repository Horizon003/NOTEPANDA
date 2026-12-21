"""Exercise nested grouping, history, visibility and independent copies."""
from interactions import *

with sync_playwright() as pw:
    browser=browser_for(pw)
    p=start(browser,"slides",size=(390,844),reduce=True)
    p.set_default_timeout(3500)
    click(p,'Create with Code')
    click(p,'Advanced')
    data=dict(format='notepanda',version='1.0',type='presentation',title='Layer study',
              aspectRatio='16:9',slides=[dict(title='Geometry',elements=[
                  dict(type='rect',x=80+i*295,y=220,width=220,height=220,fill=color)
                  for i,color in enumerate(['#914911','#226656','#975344','#182735'])])])
    p.locator('.code-import textarea').fill(json.dumps(data))
    click(p,'Preview')
    click(p,'Make Slides')
    until(p,'host.saved?.data')
    def objects():
        return snap(p)['slides'][0]['objects']
    def multi(indices):
        if not p.locator('.context-tools button[aria-label="Layers"]').is_visible(): tab(p,"Arrange")
        tool(p,'Layers')
        choose(p,'Select')
        for i in indices:
            p.locator('.layer-select').nth(i).click()
        click(p,'Done ('+str(len(indices))+')')
        tool(p,'Group')
    multi([2,3])
    pair=objects()
    assert pair[0]['group']==pair[1]['group']
    tool(p,'Select more')
    p.locator('.scene .object.shape').nth(2).click()
    tool(p,'Group')
    grouped=objects()
    assert grouped[0]['childrenOf']==[pair[0]['group']]
    assert grouped[0]['group']==grouped[2]['group']
    drag(p, p.locator('.handle.rotate'), 38, 0)
    rotated = objects()
    assert rotated[0]['angle'] and len({o['angle'] for o in rotated[:3]}) == 1
    assert rotated[3] == grouped[3]
    drag(p, p.locator('.handle.se'), 25, 15)
    resized = objects()
    assert all(resized[i]['w'] > rotated[i]['w'] for i in range(3))
    assert resized[0]['childrenOf'] == grouped[0]['childrenOf']
    if not p.locator('.context-tools button[aria-label="Ungroup"]').is_visible():
        tab(p, "Arrange")
    tool(p, 'Ungroup')
    ungrouped = objects()
    for old, new in zip(resized, ungrouped):
        assert all(old[key] == new[key] for key in ('x', 'y', 'w', 'h', 'angle'))
    for expected in (resized, rotated, grouped):
        click(p, 'Undo')
        assert objects() == expected
    if not p.locator('.context-tools button[aria-label="Duplicate"]').is_visible():
        tab(p, "Arrange")
    tool(p,'Duplicate')
    copies=objects()
    assert copies[-3]['childrenOf']!=grouped[0]['childrenOf']
    assert len({o['id'] for o in copies})==7
    click(p,'Undo')
    assert objects()==grouped
    if not p.locator('.context-tools button[aria-label="Layers"]').is_visible(): tab(p,"Arrange")
    tool(p,'Ungroup')
    assert objects()==pair
    click(p,'Undo')
    assert objects()==grouped
    if not p.locator('.context-tools button[aria-label="Layers"]').is_visible(): tab(p,"Arrange")
    tool(p,'Layers')
    assert p.locator('.layer-group').count()==2
    p.locator('[aria-label="Hide layer"]').first.click()
    p.locator('.layer-row [aria-label="Lock layer"]').last.click()
    p.screenshot(path=str(OUTPUT/'nested-layers.png'))
    choose(p,'Close')
    state=snap(p)
    assert state['slides'][0]['objects'][3]['hidden']
    assert state['slides'][0]['objects'][0]['locked']
    assert not p.errors,p.errors
    p.close()
    p=start(browser,'slides',size=(320,740),dark=True,reduce=True,data=json.dumps(state))
    assert snap(p)==state
    assert p.locator('.scene .object:visible').count()==3
    export_file(p,"Editable PowerPoint (.pptx)",OUTPUT/'nested.pptx')
    deck=Presentation(OUTPUT/'nested.pptx')
    roots=deck.slides[0].shapes
    assert len(roots)==1 and len(roots[0].shapes)==2 and len(roots[0].shapes[0].shapes)==2
    if not p.locator('.context-tools button[aria-label="Layers"]').is_visible(): tab(p,"Arrange")
    tool(p,'Layers')
    assert p.locator('dialog').evaluate('(d)=>d.scrollWidth<=d.clientWidth')
    p.screenshot(path=str(OUTPUT/'layers-dark.png'))
    p.locator('.layer-row [aria-label="Unlock layer"]').last.click()
    p.locator('.layer-row [aria-label="Show layer"]').first.click()
    choose(p,'Close')
    assert p.locator('.scene .object:visible').count()==4
    source = objects()
    p.locator('.scene .object.shape').last.click()
    p.keyboard.press('Control+c')
    tab(p, 'Slides')
    tool(p, 'Duplicate')
    before = snap(p)['slides'][1]['objects']
    p.keyboard.press('Control+v')
    pasted = snap(p)['slides']
    assert pasted[0]['objects'] == source
    assert pasted[1]['objects'][:-1] == before
    assert pasted[1]['objects'][-1]['id'] not in {o['id'] for o in source + before}
    p.keyboard.press('Control+z')
    assert snap(p)['slides'][1]['objects'] == before
    assert not p.errors,p.errors
    print('PASS nested grouping, duplicate, undo, hide, lock, reopen, PPTX and restore')
    browser.close()
