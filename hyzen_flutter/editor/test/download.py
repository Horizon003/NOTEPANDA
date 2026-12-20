"""Exercise image and page-specific downloads through the editor bridge."""
from interactions import *
from PIL import Image

with sync_playwright() as pw:
    browser=browser_for(pw)
    p=start(browser,'slides',reduce=True)
    p.set_default_timeout(9000)
    begin(p,'Startup Pitch Deck')
    before=snap(p)
    for ext,label in [('png','PNG'),('webp','WebP'),('jpg','JPG'),('pdf','PDF (Recommended)'),('pptx','Editable PowerPoint (.pptx)')]:
        click(p,'Export')
        p.get_by_role('radio',name=label,exact=True).check()
        if ext in ('pdf','pptx'):
            p.get_by_label('Select pages').select_option('custom')
            p.get_by_label('Slide numbers').fill('11')
            action(p,'dialog button.primary')
            assert p.locator('#sheet').is_visible()
            p.get_by_label('Slide numbers').fill('2,4-5')
            if ext=='pdf':p.get_by_label('PDF preset').select_option('digital')
        else:
            p.get_by_label('Image size').select_option('1.5')
            if ext!='jpg':p.get_by_label('Background',exact=True).select_option('clear')
            if ext=='jpg':p.get_by_label('Image quality').select_option('0.78')
        p.locator('dialog button.primary').scroll_into_view_if_needed()
        if ext in ('jpg','pdf'):shot(p,'download-'+ext)
        action(p,'dialog button.primary')
        p.wait_for_selector('text=Saved to Workspace',timeout=45000)
        out=p.evaluate('host.files.at(-1)')
        assert out['extension']==ext
        path=OUTPUT/('test-export.'+ext)
        path.write_bytes(base64.b64decode(out['data']))
        if ext=='pdf':assert len(PdfReader(path).pages)==3
        elif ext=='pptx':assert len(Presentation(path).slides)==3
        else:
            im=Image.open(path)
            im.load()
            assert im.size==(1920,1080) and im.format==('JPEG' if ext=='jpg' else ext.upper())
            if ext!='jpg':assert im.convert('RGBA').getchannel('A').getextrema()==(0,255)
        click(p,'Done')
        assert before==snap(p) and not p.errors,p.errors
        print('PASS',ext,path.stat().st_size)
    browser.close()
