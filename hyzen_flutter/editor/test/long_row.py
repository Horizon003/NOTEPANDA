"""Check that a single long cell stays editable across exported slides."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    p = start(browser, "slides", reduce=True)
    click(p, "Create with Code")
    click(p, "Advanced")
    text = "Clinical observation and follow up. " * 115 + "END"
    rows = [["ID", "Observation"], ["A", text], ["B", "Final row"]]
    table = dict(type="table", rows=rows, widths=[1, 3], x=60, y=100,
                 width=1160, height=480, fontSize=24)
    data = dict(format="notepanda", version="1.0", type="presentation", title="Long row",
                aspectRatio="16:9", slides=[dict(title="Observations", elements=[table])])
    p.locator(".code-import textarea").fill(json.dumps(data))
    click(p, "Preview")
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
    p.close()

    # The first data cell spans two rows and two columns. It cannot fit on
    # one slide. The last column carries independent values in both rows.
    p = start(browser, "slides", reduce=True)
    click(p, "Create with Code")
    click(p, "Advanced")
    table.update(rows=[["Notes", "", "ID"], [text, "", "A"], ["", "", "B"]],
                 widths=[2, 2, 1], merges=[[0, 0, 1, 2], [1, 0, 2, 2]])
    p.locator(".code-import textarea").fill(json.dumps(data))
    click(p, "Preview")
    click(p, "Make Slides")
    until(p, "host.saved?.data")
    draft = snap(p)
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "merged-long.pptx")
    export_file(p, "PDF (Recommended)", OUTPUT / "merged-long.pdf")
    deck = Presentation(OUTPUT / "merged-long.pptx")
    assert len(deck.slides) == len(PdfReader(OUTPUT / "merged-long.pdf").pages) > 1
    rows = []
    for slide in deck.slides:
        table = slide.shapes[0].table
        assert table.cell(0, 0).span_width == 2
        assert table.cell(1, 0).span_width == 2
        rows.extend(list(table.rows)[1:])
    assert "".join(row.cells[0].text for row in rows) == text
    assert "".join(row.cells[2].text for row in rows) == "AB"
    assert snap(p) == draft
    assert not p.errors, p.errors
    print("PASS oversized 2x2 merge, native headings, source text and neighbours")
    p.close()
    p = start(browser, "slides", reduce=True)
    click(p, "Create with Code")
    click(p, "Advanced")
    data["slides"][0]["elements"][0].update(
        rows=[[text, "", "ID"], ["After heading", "", "C"]],
        merges=[[0, 0, 1, 2]])
    p.locator(".code-import textarea").fill(json.dumps(data))
    click(p, "Preview")
    click(p, "Make Slides")
    until(p, "host.saved?.data")
    draft = snap(p)
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "heading.pptx")
    export_file(p, "PDF (Recommended)", OUTPUT / "heading.pdf")
    deck = Presentation(OUTPUT / "heading.pptx")
    assert len(deck.slides) == len(PdfReader(OUTPUT / "heading.pdf").pages) > 2
    tables = [slide.shapes[0].table for slide in deck.slides]
    assert all(t.cell(0, 0).span_width == 2 for t in tables)
    assert "".join(t.cell(0, 0).text for t in tables) == text
    assert "".join(t.cell(0, 2).text for t in tables) == "ID"
    assert tables[-1].cell(1, 0).text == "After heading"
    assert tables[-1].cell(1, 2).text == "C"
    assert snap(p) == draft and not p.errors
    print("PASS oversized merged heading, subsequent data and unchanged draft")
    browser.close()
