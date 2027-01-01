"""Exercise the bundled theme selector and the real canvas insertion commands."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    for width,dark in [(320,False),(390,True)]:
        p = start(browser,'slides',size=(width,790),dark=dark,reduce=True)
        click(p,'Create with Code')
        assert p.locator('.theme-sample[aria-pressed=true] strong').inner_text() == 'Ocean'
        click(p,'Choose NotePanda')
        shot(p,f'prompt-{width}')
        assert p.locator('.theme-sample[aria-pressed=true] strong').inner_text() == 'NotePanda'
        click(p,'Choose Botanical')
        p.locator('.prompt-options summary').click()
        p.get_by_label('Topic',exact=True).fill('Clinical pharmacy')
        assert p.get_by_label('Theme',exact=True).input_value()=='Botanical'
        p.get_by_label('Theme',exact=True).select_option('Midnight')
        assert p.locator('.theme-sample[aria-pressed=true] strong').inner_text() == 'Midnight'
        shot(p,f'custom-{width}')
        click(p,'Copy Prompt')
        until(p,'host.clipboard.includes("Clinical pharmacy") && host.clipboard.includes("Midnight")')
        p.close()
        p=start(browser,'slides',size=(width,790),dark=dark,reduce=True)
        begin(p,'NotePanda Notebook')
        shot(p,f'canvas-{width}')
        before=len(snap(p)['slides'][0]['objects'])
        tab(p,'Elements')
        assert p.locator('.np-elements .catalog .np-glyph').count()==8
        shot(p,f'elements-{width}')
        field=p.get_by_label('Search elements',exact=True)
        field.fill('nothing matched')
        assert p.locator('.element-empty').is_visible()
        field.fill('arrow')
        assert p.locator('.catalog button:visible').count()==1
        choose(p,'Arrow')
        assert len(snap(p)['slides'][0]['objects'])==before+1
        assert not p.errors,p.errors
        p.close()
        print('PASS theme, prompt, elements, insert',width)
    p=start(browser,"word",size=(320,700),reduce=True)
    begin(p)
    tab(p,"Insert")
    assert p.locator(".editor-dock .np-glyph").count() >= 3
    assert p.locator(".context-tools .np-glyph").count() >= 5
    shot(p,"word-insert")
    p.close()
    browser.close()
