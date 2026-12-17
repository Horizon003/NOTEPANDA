"""Exercise both legacy encoders through the distributed editor."""
from interactions import *

with sync_playwright() as pw:
    browser=browser_for(pw)
    for kind in ('word','slides'):
        p=start(browser,kind,reduce=True)
        if kind=='word':
            begin(p)
            type_text(p,'NotePanda sample')
            export_file(p,'Word document (.doc)',OUTPUT/'note.doc')
        else:
            begin(p,'Startup Pitch Deck')
            export_file(p,'PowerPoint presentation (.ppt)',OUTPUT/'pitch.ppt')
        assert not p.errors,p.errors
        p.close()
    browser.close()
