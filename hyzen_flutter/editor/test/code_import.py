"""Check editable JSON imports, data preservation and export-only continuation."""
from interactions import *
from pptx import Presentation

with sync_playwright() as pw:
    browser = browser_for(pw)
    p = start(browser, "slides", reduce=True)
    click(p, "Create with Code")
    click(p, "Advanced")
    click(p, "Copy Prompt")
    until(p, 'host.clipboard?.includes("APPROVED")')
    field = p.locator('.code-import textarea')
    field.fill('{}')
    click(p, 'Preview')
    assert 'NotePanda' in p.locator('.code-import [role=alert]').first.text_content()
    rows = [['Reference', 'Observation']] + [[str(i), 'Record '+str(i)] for i in range(34)]
    rows[9][0]=''
    rows[19][1]=''
    rows[26][1]='Long observation with multiple wrapped lines of text. '*4
    data = dict(format='notepanda', version='1.0', type='presentation', title='Field journal',
                aspectRatio='16:9', theme=dict(font='Arial',background='#FAF7F2',primary='#244936'),
                slides=[dict(id='slide-1', title='Records', elements=[
                    dict(type='text', text='Field journal',x=60,y=50,width=900,height=90,fontSize=58,
                         fontWeight=700,color='#244936',align='left'),
                    dict(type='table',rows=rows,merges=[[8,0,2,1],[19,0,1,2]],widths=[1,3],x=60,y=160,width=1160,height=480,fontSize=24)])])
    # The importer rejects script, external references and occupied merged cells.
    for invalid in [
        dict(type="svg",x=0,y=0,width=30,height=30,svg='<svg viewBox="0 0 30 30"><script>alert(1)</script></svg>'),
        dict(type="svg",x=0,y=0,width=30,height=30,svg='<svg viewBox="0 0 30 30"><image href="https://example.org/a"/></svg>'),
        dict(type="table",x=0,y=0,width=100,height=100,rows=[['A','B']],merges=[[0,0,1,2]])]:
        field.fill(json.dumps(dict(data,slides=[dict(title='Unsafe',elements=[invalid])])))
        click(p,'Preview')
        assert p.locator('.code-import [role=alert]').first.text_content()
    field.fill(json.dumps(data))
    click(p, 'Preview')
    click(p, 'Make Slides')
    until(p, 'host.saved?.data')
    assert len(snap(p)['slides'][0]['objects'])==2
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT/'records.pptx')
    export_file(p, "PDF (Recommended)", OUTPUT/'records.pdf')
    deck = Presentation(OUTPUT/'records.pptx')
    pdf = PdfReader(OUTPUT/'records.pdf')
    assert len(deck.slides)==len(pdf.pages)>1
    actual = []
    origins=[]
    for slide in deck.slides:
        t = next(item.table for item in slide.shapes if item.has_table)
        assert abs(t.columns[1].width/t.columns[0].width-3)<.01
        for i,row in enumerate(t.rows):
            origins.extend((cell.span_height,cell.span_width) for cell in row.cells if cell.is_merge_origin)
            cells=[cell.text for cell in row.cells]
            if i: actual.append(cells)
            else: assert cells==rows[0]
    assert actual==rows[1:]
    assert origins==[(2,1),(1,2)],origins
    assert len(snap(p)['slides'])==1
    tab(p, "Arrange")
    tool(p, "Layers")
    assert p.locator('.layer-thumb').count()==2
    p.screenshot(path=str(OUTPUT/'layers.png'))
    grip=p.locator('.layer-grip').first.bounding_box()
    end=p.locator('.layer-grip').last.bounding_box()
    p.mouse.move(grip['x']+8,grip['y']+12)
    p.mouse.down()
    p.mouse.move(end['x']+8,end['y']+12,steps=8)
    p.mouse.up()
    choose(p,'Close')
    assert snap(p)['slides'][0]['objects'][0]['type']=='table'
    click(p,'Undo')
    assert snap(p)['slides'][0]['objects'][0]['type']=='text'
    assert not p.errors, p.errors
    print('PASS',len(actual),'editable rows',len(pdf.pages),'pages')
    browser.close()
