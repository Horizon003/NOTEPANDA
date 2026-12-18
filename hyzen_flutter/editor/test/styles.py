"""Generate and re-open styled documents with real editor actions and python-docx."""

from interactions import *
from docx.enum.style import WD_STYLE_TYPE
from docx.shared import Pt, RGBColor
from validate_outputs import check_archive
from subprocess import run


def independent():
    doc = Document()
    style = doc.styles.add_style("Reference note", WD_STYLE_TYPE.PARAGRAPH)
    style.base_style = doc.styles["Normal"]
    style.font.name = "Georgia"
    style.font.size = Pt(15)
    style.font.bold = True
    style.font.color.rgb = RGBColor(0x27, 0x54, 0x72)
    style.paragraph_format.space_after = Pt(6)
    doc.add_paragraph("Visit checklist", style=style)

    # Use native Word numbering relationships. Outer items refer to the
    # same list, with bullets one level down inside the first item.
    def item(text, depth, num):
        p = doc.add_paragraph(text)
        props = p._p.get_or_add_pPr()
        numbering = props.get_or_add_numPr()
        numbering.get_or_add_numId().val = num
        numbering.get_or_add_ilvl().val = depth

    numbering = doc.part.numbering_part.element
    start = numbering.add_num(7)
    start.add_lvlOverride(0).add_startOverride(4)
    nested = numbering.add_num(8)
    item("Before your visit", 0, start.numId)
    item("Bring a notebook", 1, nested.numId)
    item("List your questions", 1, nested.numId)
    item("At the clinic", 0, start.numId)
    doc.add_paragraph("Sign in at the desk")
    doc.save(OUTPUT / "outline.docx")


def make(p):
    create(p, "Blank Document", "Study skills")
    body(p).locator("p").first.click()
    type_text(p, "Practical revision")
    tab(p, "Format")
    tool(p, "Styles")
    choose(p, "New paragraph style")
    input_value(p, "Study prompt")
    p.locator("dialog select").select_option("Georgia")
    input_value(p, 18, 1)
    p.locator('dialog input[type="color"]').fill("#285b63")
    apply(p)
    model = snap(p)
    assert model["styles"][0]["name"] == "Study prompt" and model["doc"]["content"][0]["attrs"][
        "role"
    ].startswith("custom")
    body(p).focus()
    p.keyboard.press("Control+End")
    p.keyboard.press("Enter")
    tool(p, "Styles")
    choose(p, "Normal text")
    type_text(p, "Review the lecture")
    tab(p, "Paragraph")
    tool(p, "Numbers")
    p.keyboard.press("Enter")
    type_text(p, "Mark difficult terms")
    tool(p, "Indent")
    p.keyboard.press("Enter")
    type_text(p, "Write definitions")
    p.keyboard.press("Enter")
    tool(p, "Outdent")
    type_text(p, "Quiz yourself")
    check(p, "Quiz yourself")
    p.keyboard.press("Enter")
    p.keyboard.press("Enter")
    type_text(p, "Read more")
    p.keyboard.press("Shift+Home")
    tool(p, "Link")
    input_value(p, "https://example.org/study")
    apply(p)
    p.keyboard.press("End")
    p.keyboard.press("Enter")
    type_text(p, "CO")
    tab(p, "Format")
    tool(p, "Subscript")
    type_text(p, "2")
    tool(p, "Subscript")
    type_text(p, " and x")
    tool(p, "Superscript")
    type_text(p, "2")
    tool(p, "Superscript")
    type_text(p, "   ")
    tool(p, "Strikethrough")
    type_text(p, "Draft")
    check(p, "Draft")
    model = snap(p)
    print("STYLED", text_values(model), flush=True)
    print("BLOCKS", [b["type"] for b in model["doc"]["content"]])
    assert len(model["doc"]["content"][1]["content"][0]["content"][1]["content"]) == 2
    shot(p, "style-outline")
    export_file(p, "Editable Word (.docx)", OUTPUT / "styled.docx")
    export_file(p, "PDF (Recommended)", OUTPUT / "styled.pdf")
    with fitz.open(OUTPUT / "styled.pdf") as pdf:
        assert any(l.get("uri") == "https://example.org/study" for l in pdf[0].get_links())
        assert "Write definitions" in pdf[0].get_text()


def verify(file, title, style):
    check_archive(file)
    doc = Document(file)
    assert title in doc.paragraphs[0].text
    assert doc.paragraphs[0].style.name == style
    assert doc.styles[style].font.name == "Georgia"
    xml = doc._element
    levels = xml.xpath(".//w:pPr/w:numPr/w:ilvl/@w:val")
    assert levels == ["0", "1", "1", "0"], levels
    if style == "Study prompt":
        assert xml.xpath(".//w:hyperlink")
        assert xml.xpath(".//w:vertAlign/@w:val") == ["subscript", "superscript"]
        assert xml.xpath(".//w:strike")


def roundtrip(browser, name):
    model = json.loads((OUTPUT / (name + ".docx.snapshot.json")).read_text())
    source = name == "outline"
    prompt = "Reference note" if source else "Study prompt"
    title = "Visit checklist" if source else "Practical revision"
    assert model["styles"][0]["name"] == prompt, model["styles"]
    blocks = model["doc"]["content"]
    assert blocks[0]["attrs"]["role"] == model["styles"][0]["role"]
    assert blocks[1]["type"] == "orderedList" and len(blocks[1]["content"]) == 2, blocks[1]
    assert blocks[1]["attrs"]["start"] == (4 if source else 1)
    child = blocks[1]["content"][0]["content"][1]
    assert child["type"] == ("bulletList" if source else "orderedList") and len(child["content"]) == 2
    p = start(browser, "word", data=json.dumps(model), reduce=True)
    try:
        until(p, "host.previews.length>0")
        assert body(p).locator("ol > li > " + ("ul" if source else "ol") + " > li").count() == 2
        body(p).focus()
        p.keyboard.press("Control+Home")
        type_text(p, "Updated ")
        check(p, "Updated")
        tab(p, "Format")
        tool(p, "Styles")
        choose(p, prompt)
        shot(p, "style-reopened-" + name)
        dest = OUTPUT / ("reopened-" + name + ".docx")
        export_file(p, "Editable Word (.docx)", dest)
        verify(dest, "Updated " + title, prompt)
        assert not p.errors, p.errors
        print("PASS editing and re-exporting", name)
    finally:
        p.close()


if __name__ == "__main__":
    independent()
    with sync_playwright() as pw:
        browser = browser_for(pw)
        if "--cached" not in sys.argv:
            page = start(browser, "word", reduce=True)
            try:
                make(page)
                assert not page.errors, page.errors
            except Exception:
                show(page)
                shot(page, "failure-styles")
                raise
            finally:
                page.close()
        verify(OUTPUT / "styled.docx", "Practical revision", "Study prompt")
        run(
            [
                os.getenv("DART", "dart"),
                "--packages=.dart_tool/package_config.json",
                "editor/test/read_office.dart",
                str(OUTPUT / "styled.docx"),
                str(OUTPUT / "outline.docx"),
            ],
            cwd=ROOT.parent,
            check=True,
        )
        for name in ["outline", "styled"]:
            roundtrip(browser, name)
        browser.close()
