"""Run against the shipped editor and the existing in-memory Flutter bridge."""
from interactions import *

fixtures = Path(__file__).parent / 'fixtures'
legacy = (fixtures / 'legacy-deck.json').read_text()
pharm = (fixtures / 'pharmd.json').read_text()


def paste(p, raw):
    p.evaluate('v => host.clipboard = v', raw)
    if p.get_by_role('button',name='Next',exact=True).is_visible():
        click(p,'Next')
    click(p, 'Paste')
    until(p, "v => document.querySelector('textarea').value === v", raw)
    until(p, "document.querySelector('.code-import [role=alert]').textContent || document.querySelector('.code-import .thumbnail')!==null")


def review(p):
    p.locator('.code-import .thumbnail').wait_for()
    assert not p.evaluate("host.calls.includes('save')")
    assert not p.errors, p.errors


with sync_playwright() as pw:
    b = browser_for(pw)
    p = start(b, 'slides', size=(320, 680), reduce=True)
    p.set_default_timeout(5500)
    click(p, 'Create with Code')
    shot(p, 'start')
    click(p, 'Copy Prompt')
    until(p,'host.clipboard.includes("Working example")')
    p.locator('.prompt-options summary').click()
    p.get_by_label('Topic', exact=True).fill('PharmD practice')

    click(p, 'Copy Prompt')
    until(p, 'host.clipboard.includes("PharmD practice")')
    prompt = p.evaluate('host.clipboard')
    assert 'PharmD practice' in prompt and 'approval' in prompt
    example = prompt.split('Working example:\n')[1]
    assert len(json.loads(example)['slides']) == 1
    (OUTPUT/'prompt.txt').write_text(prompt)
    paste(p, example)
    review(p)
    shot(p, 'example')
    p.locator('.save-pptx input').uncheck()
    click(p, 'Make Slides')
    until(p, 'host.saved?.data')
    assert len(snap(p)['slides']) == 1
    assert p.locator('.scene .object.shape').count() == 7
    assert not p.errors, p.errors
    print('PASS default and customised prompt, clipboard example, one editable slide')
    p.close()

    p = start(b, 'slides', size=(320, 680), reduce=True)
    p.set_default_timeout(6000)
    click(p, 'Create with Code')
    p.evaluate("host.saved={data:'previous draft'}")
    bad = json.loads(legacy)
    bad['slides'][0]['elements'][1]['svg'] = '<svg viewBox="0 0 100 100"><image href="https://example.org"/></svg>'
    for raw, reason in [
        (json.dumps(bad), 'Slide 1, element 2'),
        (example + example, 'one presentation'),
        (pharm.replace('"diagram"', '"animation"', 1), 'Slide 2'),
        (example.replace('"Collect history"', '42'), 'step 1'),
        (example[:-20], 'Invalid JSON'),
        (json.dumps(dict(title='', slides=[dict(notes=1),dict(text=42)])), 'Slide 2: text'),

    ]:
        paste(p, raw)
        msg = p.locator('.code-import [role=alert]').inner_text()
        assert reason in msg, (reason,msg)
        if reason == 'Slide 2: text':
            assert 'Slide 1: notes' in msg and 'Slide 1: Use a short' in msg and 'presentation a title' in msg
            assert raw in p.locator('.repair-prompt').text_content()
        click(p, 'Copy Fix Prompt')
        until(p, 'host.clipboard.startsWith("Repair")')
        assert raw in p.evaluate('host.clipboard') and msg in p.evaluate('host.clipboard')
        assert p.evaluate('host.saved.data') == 'previous draft'
        assert not p.errors, p.errors
    p.wait_for_timeout(2400)
    shot(p, 'error')
    print('PASS unsafe SVG, two decks, unknown field, malformed diagram, truncated input, repair, no save')
    for raw in [legacy.replace('"title"', '“title”'), 'Your slides here!\n'+legacy+' Done.',legacy, '```json\n'+legacy+'```', '  ``` JSON\n'+legacy+'```  ']:
        paste(p, raw)
        review(p)
        assert 'Preserve “quotes”' in p.locator('.thumbnail').inner_text()
        p.evaluate('pandaBack()')
        assert p.locator('textarea').input_value() == raw
    print('PASS bare and fenced legacy, punctuation, preview back')
    p.locator('textarea').fill("""Here is your deck:
    {slides:[{heading: “Test”, bullets:['One', 'Two',],},],}
    Done.""")
    review(p)
    assert 'Formatting fixed' in p.locator('.detected').inner_text()
    assert '• Two' in p.locator('.thumbnail').inner_text()
    assert '• One' in p.locator('.thumbnail').inner_text()
    p.evaluate('pandaBack()')
    print('PASS manual paste auto detection, bare keys, smart quotes, trailing commas, bullet arrays')
    long_text = 'Track the record. ' * 120 + 'Last item.'
    paste(p, json.dumps(dict(title='Long', slides=[dict(title='Text', text=long_text),
        dict(title='Table',table=[['ID','Source']]+[[str(i),'Patient'] for i in range(40)])])))
    review(p)
    p.locator('.save-pptx input').uncheck()
    click(p, 'Make Slides')
    until(p, "host.saved.data !== 'previous draft'")
    slides = snap(p)['slides']
    assert len(slides) > 3
    objects = [o for slide in slides for o in slide['objects']]
    assert ''.join(o['doc']['content'][0]['content'][0]['text'] for o in objects
                   if o['type']=='text' and o['fontSize']==30) == long_text
    assert [r[0] for o in objects if o['type']=='table' for r in o['rows'][1:]] == list(map(str,range(40)))
    print('PASS overflow without data loss',len(slides))
    p.close()

    p = start(b, 'slides', size=(320,680), reduce=True)
    p.set_default_timeout(7000)
    click(p,'Create with Code')
    p.locator('.prompt-options summary').click()
    p.get_by_label('Theme',exact=True).select_option('Botanical')
    paste(p, '```json\n'+pharm+'```')
    review(p)
    assert '1 / 15' in p.locator('.preview-nav').inner_text()
    click(p,'Next slide')
    shot(p,'diagram')
    p.locator('.read-slide summary').click()
    assert 'Collect history' in p.locator('.read-slide').inner_text()
    p.locator('.read-slide summary').click()
    click(p,'Make Slides')
    until(p,'host.saved?.data')
    until(p,"host.files.length===1",timeout=30000)
    assert p.evaluate('host.files[0].extension')=='pptx'
    click(p,'Done')
    assert snap(p)['slides'][0]['bg']=='#F4FAF6'
    p.locator('.scene .object.text').first.dblclick()
    p.wait_for_selector('.typing .tiptap')
    p.keyboard.press('Control+a')
    p.keyboard.type('Review workshop')
    p.locator('.scene .object.table').click()
    tool(p,'Edit table')
    p.locator('dialog .grid-editor input').nth(2).fill('Interview')
    apply(p)
    data=snap(p)
    assert 'Review workshop' in str(data) and 'Interview' in str(data)
    action(p,'.finish')
    p.evaluate('() => { pandaBack() }')
    choose(p,'Save and close')
    until(p,"host.calls.includes('exit')")
    saved=p.evaluate('host.saved.data')
    p.close()
    p=start(b,'slides',size=(320,680),reduce=True,data=saved)
    assert snap(p)==data
    shot(p,'reopen')
    print('PASS 15 slides, text and table edit, save, close and reopen')
    export_file(p,'Editable PowerPoint (.pptx)',OUTPUT/'PharmD.pptx')
    export_file(p,'PDF (Recommended)',OUTPUT/'PharmD.pdf')
    ppt=Presentation(OUTPUT/'PharmD.pptx')
    pdf=fitz.open(OUTPUT/'PharmD.pdf')
    assert len(ppt.slides)==len(pdf)==15
    assert any(o.has_table and o.table.cell(1,0).text=='Interview' for o in ppt.slides[0].shapes)
    assert any(o.has_text_frame and o.text=='Review workshop' for o in ppt.slides[0].shapes)
    assert sum(o.shape_type==1 for o in ppt.slides[1].shapes)>=4
    for i,page in enumerate(pdf):
        page.get_pixmap(matrix=fitz.Matrix(.55,.55)).save(OUTPUT/f'page-{i}.png')
        assert all(page.rect.contains(fitz.Rect(block[:4])) for block in page.get_text('blocks'))
    assert not p.errors,p.errors
    print('PASS native PPTX text, table, diagram, PDF pages and bounds')
    p.close()
    p = start(b, 'slides', size=(320, 680), dark=True, scale=2, reduce=True)
    click(p, 'Create with Code')
    shot(p, 'large')
    panel = p.locator('.code-import')
    assert panel.evaluate('e=>e.scrollWidth<=e.clientWidth')
    assert panel.locator('button:visible').evaluate_all('bs=>bs.every(b=>b.offsetHeight>=48)')
    p.locator('.prompt-options summary').click()
    p.get_by_label('Theme', exact=True).select_option('Midnight')
    paste(p, example)
    review(p)
    assert panel.evaluate('e=>e.scrollWidth<=e.clientWidth')
    click(p,'Edit response')
    assert p.locator('textarea').input_value() == example
    p.evaluate('pandaBack()')
    click(p,'Advanced')
    p.evaluate('pandaBack()')
    assert p.get_by_label('Topic',exact=True).is_visible()
    assert not p.errors,p.errors
    print('PASS 320px dark 200% preview, edit response, advanced back')
    b.close()
