"""Check narrow phones, including persisted font changes with a collapsed caret."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    for kind in ['word', 'slides']:
        p = start(browser, kind, size=(320,700), reduce=True)
        p.set_default_timeout(15000)
        if kind == 'slides':
            begin(p, 'Blank Presentation')
            tab(p, 'Text')
            choose(p, 'Add a heading')
            p.wait_for_selector('.scene .object.typing .tiptap')
        else:
            begin(p)
        type_text(p, 'Reading')
        if kind == 'word':
            tab(p, 'Format')
        tool(p, 'Font')
        choose(p, 'Dancing Script')
        if p.locator('dialog button.primary').count():
            apply(p)
        assert 'Dancing Script' in str(snap(p)), kind
        until(p, "document.activeElement?.classList.contains('tiptap')")
        p.keyboard.press('End')
        p.keyboard.type(' list')
        check(p, 'Reading list')
        assert p.evaluate('document.documentElement.scrollWidth <= innerWidth')
        shot(p, kind+'-narrow')
        p.close()
        print('PASS', kind)
    p = start(browser, 'slides', size=(320,700), reduce=True)
    begin(p, 'NotePanda Notebook')
    shot(p, 'notebook')
    assert len(snap(p)['slides']) == 10
    browser.close()
