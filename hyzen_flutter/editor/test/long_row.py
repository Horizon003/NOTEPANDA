"""Check that a single long cell stays editable across exported slides."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    p = start(browser, "slides", reduce=True)
    click(p, "Create with Code")
    text = "Clinical observation and follow up. " * 115 + "END"
    rows = [["ID", "Observation"], ["A", text], ["B", "Final row"]]
    table = dict(type="table", rows=rows, widths=[1, 3], x=60, y=100,
                 width=1160, height=480, fontSize=24)
    data = dict(format="notepanda", version="1.0", type="presentation", title="Long row",
                aspectRatio="16:9", slides=[dict(title="Observations", elements=[table])])
    p.locator(".code-import textarea").fill(json.dumps(data))
    click(p, "Make Slides")
    until(p, "host.saved?.data")
    draft = snap(p)
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "long-row.pptx")
    export_file(p, "PDF (Recommended)", OUTPUT / "long-row.pdf")
    deck = Presentation(OUTPUT / "long-row.pptx")
    pdf = PdfReader(OUTPUT / "long-row.pdf")
    assert len(deck.slides) == len(pdf.pages) > 1
    values = []
    for slide in deck.slides:
        native = slide.shapes[0].table
        assert [cell.text for cell in native.rows[0].cells] == rows[0]
        values.extend([cell.text for cell in row.cells] for row in list(native.rows)[1:])
    assert values[-1] == rows[-1]
    assert "".join(row[1] for row in values[:-1]) == text
    assert snap(p) == draft
    assert not p.errors, p.errors
    print("PASS editable long row, repeated headers, PDF page count, preserved draft")
    browser.close()
