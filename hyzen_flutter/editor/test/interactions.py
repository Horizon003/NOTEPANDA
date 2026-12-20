"""Exercise the production editor bundles with a local, in-memory platform adapter."""

from runtime import *
from output_smoke import export_file
import sys, traceback, fitz
from docx import Document
from pypdf import PdfReader
from pptx import Presentation
from lxml import etree
from zipfile import ZipFile
import time


def snap(p):
    # Native dialog close is delivered on the next task. Wait for both the
    # close handler and the acknowledged save before inspecting persisted data.
    p.evaluate("() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => r())))")
    p.evaluate("window.pandaPause()")
    return json.loads(p.evaluate("host.saved?.data || pandaConfig.data"))


def action(p, selector):
    p.locator(selector).first.click()


def tab(p, name):
    action(p, '.editor-dock .category[aria-label="' + name + '"]')


def tool(p, name):
    action(p, '.context-tools button[aria-label="' + name + '"]')


def choose(p, name):
    action(p, 'dialog button[aria-label="' + name + '"]')


def apply(p):
    action(p, "dialog button.primary")
    p.wait_for_selector("dialog", state="hidden")


def input_value(p, value, index=0):
    p.locator("dialog input,dialog textarea").nth(index).fill(str(value))


def image_fixture(p):
    data = (ROOT.parent / "test" / "fixtures" / "scan-page.png").read_bytes()
    p.evaluate("b64=>host.image='data:image/png;base64,'+b64", base64.b64encode(data).decode())


def text_values(d):
    if isinstance(d, dict):
        if d.get("type") == "text" and isinstance(d.get("text"), str):
            return d["text"]
        return " ".join(
            text_values(v) for k, v in d.items() if k in ("doc", "content", "objects", "slides")
        )
    if isinstance(d, list):
        return " ".join(text_values(v) for v in d)
    return ""


def drag(p, node, dx, dy):
    box = node.bounding_box()
    x, y = box["x"] + box["width"] / 2, box["y"] + box["height"] / 2
    p.mouse.move(x, y)
    p.mouse.down()
    p.mouse.move(x + dx, y + dy, steps=5)
    p.mouse.up()


def body(p):
    return p.locator("#app .word-flow .tiptap")


def type_text(p, value):
    p.keyboard.insert_text(value)
    p.wait_for_timeout(70)


def check(p, text):
    assert text in text_values(snap(p)), (text, text_values(snap(p))[:400])


def begin(p, title="Blank Document"):
    create(p, title)
    if title == "Blank Document":
        body(p).locator("p").first.click()
        body(p).focus()


def text_case(p):
    begin(p)
    type_text(p, "Local research")
    check(p, "Local research")
    p.keyboard.press("Control+a")
    tab(p, "Format")
    tool(p, "Bold")
    doc = snap(p)["doc"]
    assert "bold" in str(doc), doc
    tool(p, "Italic")
    tool(p, "Underline")
    tool(p, "Font")
    choose(p, "Georgia")
    tool(p, "Font size")
    input_value(p, 16)
    apply(p)
    tool(p, "Highlight")
    choose(p, "#f7ebaa")
    doc = snap(p)["doc"]
    for mark in ("Georgia", "italic", "underline", "highlight", "21.33px"):
        assert mark in str(doc), (mark, doc)
    click(p, "Undo")
    assert "highlight" not in str(snap(p)["doc"])
    click(p, "Redo")
    assert "highlight" in str(snap(p)["doc"])
    tool(p, "Case")
    choose(p, "UPPERCASE")
    check(p, "LOCAL RESEARCH")
    tool(p, "Styles")
    choose(p, "Heading 1")
    assert snap(p)["doc"]["content"][0]["type"] == "heading"
    body(p).focus()
    p.keyboard.press("Control+End")
    p.keyboard.press("Enter")
    type_text(p, "Notes from three sites")
    check(p, "Notes from three sites")
    tab(p, "Paragraph")
    tool(p, "Align center")
    assert "center" in str(snap(p)["doc"])
    tool(p, "Spacing")
    input_value(p, "1.5")
    apply(p)
    assert "spacing" in str(snap(p)["doc"])
    tab(p, "Text")
    tool(p, "Find & replace")
    input_value(p, "three")
    input_value(p, "four", 1)
    p.locator("dialog select").select_option("all")
    apply(p)
    check(p, "Notes from four sites")
    tool(p, "Select all")
    tool(p, "Copy")
    until(p, "host.clipboard.includes('four sites')")
    tool(p, "Cut")
    until(p, "document.querySelector('#app .word-flow .tiptap').innerText.trim().length<2")
    tool(p, "Paste")
    until(p, "document.querySelector('#app .word-flow .tiptap').innerText.includes('four sites')")
    action(p, ".editor-title")
    input_value(p, "A complete report")
    apply(p)
    until(p, "host.saved.title==='A complete report'")
    shot(p, "word-typing")
    assert not p.errors, p.errors


def table_case(p):
    begin(p)
    type_text(p, "Visit summary")
    p.keyboard.press("Enter")
    tab(p, "Insert")
    tool(p, "Table")
    apply(p)
    p.wait_for_selector(".word-flow table")
    body(p).locator("th").first.click()
    type_text(p, "Site")
    body(p).locator("td").first.click()
    type_text(p, "North")
    if not p.locator('.tool[aria-label="Add row"]').is_visible():
        tab(p, "Table")
    tool(p, "Add row")
    assert body(p).locator("tr").count() == 4
    tool(p, "Add column")
    assert body(p).locator("th").count() == 4
    body(p).locator("td").first.click()
    tool(p, "Cell style")
    p.locator("dialog input").first.fill("#eae4ff")
    apply(p)
    assert "#eae4ff" in str(snap(p)["doc"])
    tool(p, "Cell size")
    input_value(p, "120")
    input_value(p, "58", 1)
    apply(p)
    assert "120" in str(snap(p)["doc"])
    tool(p, "Select row")
    assert body(p).locator(".selectedCell").count() >= 4
    tool(p, "Merge cells")
    assert body(p).locator('[colspan="4"]').count()
    click(p, "Undo")
    assert not body(p).locator('[colspan="4"]').count()
    click(p, "Redo")
    assert body(p).locator('[colspan="4"]').count()
    shot(p, "word-table")
    export_file(p, "Editable Word (.docx)", OUTPUT / "table.docx")
    doc = Document(OUTPUT / "table.docx")
    assert len(doc.tables[0].rows) == 4
    assert "North" in " ".join(x.text for row in doc.tables[0].rows for x in row.cells)


def page_case(p):
    begin(p)
    type_text(p, "First editable page")
    tab(p, "Insert")
    tool(p, "Page break")
    type_text(p, "Second editable page")
    until(p, "document.querySelector('#app .position').innerText.endsWith('/ 2')")
    shot(p, "page-break")
    assert snap(p)["doc"]["content"][0]["content"][0]["text"] == "First editable page"
    tab(p, "Layout")
    tool(p, "Header & footer")
    input_value(p, "Note Panda")
    input_value(p, "Practice log", 1)
    p.locator("dialog select").select_option("yes")
    apply(p)
    tool(p, "Page setup")
    p.locator("dialog select").first.select_option("Letter")
    p.locator("dialog select").last.select_option("landscape")
    margins = {"Top": 16.5, "Right": 19, "Bottom": 18.5, "Left": 27.2}
    for side, mm in margins.items():
        p.get_by_label(side + " margin (mm)", exact=True).fill(str(mm))
    apply(p)
    for side, mm in margins.items():
        assert abs(snap(p)["page"]["margins"][side.lower()] - mm * 96 / 25.4) < 0.01
    click(p, "Undo")
    assert "margins" not in snap(p)["page"]
    click(p, "Redo")
    assert snap(p)["page"]["landscape"]
    p.wait_for_timeout(700)
    show(p)
    assert p.locator("#app .rm-page-break").count() == 2
    export_file(p, "Editable Word (.docx)", OUTPUT / "pagination.docx")
    export_file(p, "PDF (Recommended)", OUTPUT / "pagination.pdf")
    with fitz.open(OUTPUT / "pagination.pdf") as pdf:
        assert len(pdf) == 2, len(pdf)
        print([page.get_text()[:160] for page in pdf], flush=True)
        assert "First editable page" in pdf[0].get_text() and "Second editable page" in pdf[1].get_text()
        assert all("Note Panda" in page.get_text() for page in pdf)
        assert pdf[0].rect.width > pdf[0].rect.height
        for n, page in enumerate(pdf):
            words = page.get_text("words")
            first = next(w for w in words if w[4] == ["First", "Second"][n])
            assert abs(first[0] - margins["Left"] * 72 / 25.4) < 1
            assert abs(first[1] - margins["Top"] * 72 / 25.4) < 2
            number = next(w for w in words if w[4] == str(n + 1))
            assert abs(page.rect.width - number[2] - margins["Right"] * 72 / 25.4) < 2
    doc = Document(OUTPUT / "pagination.docx")
    for side, mm in margins.items():
        actual = getattr(doc.sections[0], side.lower() + "_margin").mm
        assert abs(mm - actual) < 0.02, (side, mm, actual)
    assert doc.sections[0].page_width > doc.sections[0].page_height
    assert doc.sections[0].header.paragraphs[0].text == "Note Panda"
    assert "Practice log" in doc.sections[0].footer.paragraphs[0].text


def auto_case(p):
    begin(p)
    p.evaluate(
        "host.clipboard=Array.from({length:130},(_,i)=>'Paragraph '+(i+1)+' with a line of continuous text.').join('\\n')"
    )
    tab(p, "Text")
    tool(p, "Paste")
    until(p, "document.querySelector('#app .word-flow .tiptap').innerText.includes('Paragraph 130')")
    p.wait_for_timeout(1300)
    count = p.locator("#app .rm-page-break").count()
    assert count >= 3, count
    gaps = p.evaluate("""() => {
        const root=document.querySelector('#app .word-root')
        const rect=root.getBoundingClientRect(), scale=rect.width/root.offsetWidth
        return [...root.querySelectorAll('.rm-pagination-gap')].filter(g=>g.offsetHeight)
          .map(g=>(g.getBoundingClientRect().y-rect.y)/scale)
    }""")
    print("A4 page edges", gaps, flush=True)
    for i, edge in enumerate(gaps):
        assert abs(edge - (1123 + i * 1149)) < 1, (i, edge)
    check(p, "Paragraph 130")
    click(p, "Zoom in")
    click(p, "Zoom in")
    p.wait_for_timeout(450)
    assert p.locator("#app .rm-page-break").count() == count
    click(p, "Fit to screen")
    export_file(p, "PDF (Recommended)", OUTPUT / "flow.pdf")
    with fitz.open(OUTPUT / "flow.pdf") as pdf:
        assert len(pdf) == count
        for page in pdf:
            # Empty top and bottom margins must not contain the app background.
            for y in [2, page.rect.height - 4]:
                margin = page.get_pixmap(clip=fitz.Rect(6, y, 70, y + 2))
                assert min(margin.samples) > 249, (page.number, y, min(margin.samples))
        text = " ".join(page.get_text() for page in pdf)
        for i in range(1, 131):
            assert ("Paragraph " + str(i) + " with") in text, i
        print("Automatic flow", count, [page.get_text().splitlines()[-1] for page in pdf], flush=True)


def slide_edit_case(p):
    begin(p, "Blank Presentation")
    tab(p, "Insert")
    tool(p, "Text box")
    p.wait_for_selector(".scene .object.typing .tiptap")
    until(p, "document.activeElement.closest('.typing')!==null")
    p.keyboard.press("Control+a")
    type_text(p, "My slide title")
    check(p, "My slide title")
    tab(p, "Format")
    p.keyboard.press("Control+a")
    tool(p, "Bold")
    assert "bold" in str(snap(p)["slides"][0]["objects"][0]["doc"])
    tab(p, "Move")
    obj = snap(p)["slides"][0]["objects"][0]
    move = p.locator(".handle.move")
    drag(p, move, 24, 18)
    moved = snap(p)["slides"][0]["objects"][0]
    assert moved["x"] > obj["x"] + 10, (moved["x"], obj["x"])
    assert not p.locator(".scene .typing").count()
    assert abs(moved["x"] - obj["x"] - 24 / (352 / 1280)) < 15
    resize = p.locator(".handle.se")
    drag(p, resize, -18, 25)
    resized = snap(p)["slides"][0]["objects"][0]
    assert resized["w"] < moved["w"] and resized["h"] > moved["h"], resized
    click(p, "Undo")
    assert snap(p)["slides"][0]["objects"][0]["w"] == moved["w"]
    click(p, "Redo")
    assert snap(p)["slides"][0]["objects"][0]["w"] == resized["w"]
    title = p.locator(".scene .object.text").bounding_box()
    for action in ("remove", "move"):
        control = p.locator(".handle." + action).bounding_box()
        cx = control["x"] + control["width"] / 2
        cy = control["y"] + control["height"] / 2
        assert (
            cy + 15.5 <= title["y"] + 1
            or cx + 15.5 <= title["x"] + 1
            or cx - 15.5 >= title["x"] + title["width"] - 1
        ), (title, control)
    shot(p, "slides-selected")
    click(p, "Delete selection")
    assert snap(p)["slides"][0]["objects"] == []
    click(p, "Undo")
    check(p, "My slide title")
    click(p, "Redo")
    assert snap(p)["slides"][0]["objects"] == []
    click(p, "Undo")
    tab(p, "Insert")
    tool(p, "Shape")
    choose(p, "Rounded rectangle")
    tool(p, "Fill")
    choose(p, "#147276")
    apply(p)
    tab(p, "Arrange")
    tool(p, "To back")
    obj = snap(p)["slides"][0]["objects"]
    assert obj[0]["fill"] == "#147276"
    assert obj[1]["type"] == "text"
    tool(p, "Select more")
    p.locator(".scene .object.text").click()
    tool(p, "Group")
    grouped = snap(p)["slides"][0]["objects"]
    assert grouped[0]["group"] == grouped[1]["group"]
    drag(p, p.locator(".handle.move"), -14, -13)
    after = snap(p)["slides"][0]["objects"]
    assert abs((after[0]["x"] - after[1]["x"]) - (grouped[0]["x"] - grouped[1]["x"])) < 0.001
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "grouped.pptx")
    deck = Presentation(OUTPUT / "grouped.pptx")
    assert len(deck.slides[0].shapes[0].shapes) == 2
    export_file(p, "PDF (Recommended)", OUTPUT / "grouped.pdf")
    with fitz.open(OUTPUT / "grouped.pdf") as pdf:
        assert "My slide title" in pdf[0].get_text()
    click(p, "Delete selection")
    assert snap(p)["slides"][0]["objects"] == []
    click(p, "Undo")
    assert len(snap(p)["slides"][0]["objects"]) == 2


def slide_management_case(p):
    begin(p, "Modern Minimal")
    initial = snap(p)
    assert len(initial["slides"]) == 10
    tab(p, "Slides")
    tool(p, "Duplicate")
    after = snap(p)
    assert len(after["slides"]) == 11 and after["slides"][0]["id"] != after["slides"][1]["id"]
    tool(p, "Notes")
    p.locator("dialog textarea").fill("Ask the class about daylight.")
    apply(p)
    tool(p, "Reorder")
    input_value(p, "3")
    apply(p)
    assert snap(p)["slides"][2]["notes"] == "Ask the class about daylight."
    tool(p, "Transition")
    choose(p, "Push")
    click(p, "Canvas options"); click(p, "Play slideshow")
    p.wait_for_selector(".playback")
    click(p, "Next")
    assert p.locator(".play-controls span").inner_text() == "4 / 11"
    click(p, "Previous")
    click(p, "Close slideshow")
    tab(p, "Slides")
    tool(p, "Delete slide")
    choose(p, "Delete slide")
    assert len(snap(p)["slides"]) == 10
    click(p, "Undo")
    assert len(snap(p)["slides"]) == 11
    if not p.locator('.tool[aria-label="Add slide"]').is_visible():
        tab(p, "Slides")
    tool(p, "Add slide")
    choose(p, "Two columns")
    assert snap(p)["slides"][3]["layout"] == "Two columns"
    tool(p, "Layout")
    choose(p, "Closing")
    choose(p, "Replace layout")
    assert snap(p)["slides"][3]["layout"] == "Closing"
    tab(p, "Design")
    tool(p, "Aspect ratio")
    choose(p, "Standard 4∶3")
    ratio = snap(p)["ratio"]
    assert ratio == "4:3", ratio
    tool(p, "Theme")
    choose(p, "Technology Presentation")
    assert snap(p)["theme"] == 8
    image_fixture(p)
    tool(p, "Background image")
    until(p, "JSON.parse(host.saved.data).slides[3].image")
    shot(p, "slide-design")
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "changed.pptx")
    deck = Presentation(OUTPUT / "changed.pptx")
    assert round(deck.slide_width / deck.slide_height, 3) == 1.333
    assert "daylight" in deck.slides[2].notes_slide.notes_text_frame.text
    with ZipFile(OUTPUT / "changed.pptx") as z:
        assert b"p:push" in z.read("ppt/slides/slide3.xml")
    original = snap(p)
    q = start(p.context.browser, "slides", data=json.dumps(original), dark=True)
    try:
        click(q,"Slide thumbnails")
        q.wait_for_selector(".slide-thumb")
        assert q.locator(".slide-thumb").count() == 12
        assert "The quiet library" in q.locator(".scene").inner_text()
        assert not q.errors, q.errors
    finally:
        q.close()


def word_objects_case(p):
    begin(p, "Professional Report")
    image_fixture(p)
    tab(p, "Insert")
    tool(p, "Image")
    p.wait_for_selector(".handle.move")
    assert len(snap(p)["objects"]) == 2
    tool(p, "Crop")
    assert p.locator(".crop-grip").count() == 8
    grip = p.locator('[data-edge="w"]')
    for _ in range(21):
        grip.press("ArrowRight")
    shot(p, "crop-image")
    apply(p)
    assert abs(snap(p)["objects"][-1]["crop"][0] - 0.21) < 0.001
    tool(p, "Rotate")
    input_value(p, 15)
    apply(p)
    assert snap(p)["objects"][-1]["angle"] == 15
    tool(p, "Opacity")
    input_value(p, 85)
    apply(p)
    assert snap(p)["objects"][-1]["opacity"] == 0.85
    tab(p, "Move")
    drag(p, p.locator(".handle.move"), -14, -17)
    shot(p, "word-move")
    tab(p, "Image")
    tool(p, "Wrap text")
    choose(p, "Left, wrap text on the right")
    p.wait_for_selector("#app img.flow-image")
    assert len(snap(p)["objects"]) == 1
    assert "flowImage" in str(snap(p)["doc"])
    click(p, "Undo")
    assert len(snap(p)["objects"]) == 2
    assert "flowImage" not in str(snap(p)["doc"])
    tab(p, "Insert")
    tool(p, "Text box")
    until(p, "document.activeElement.closest('.typing')!==null")
    p.keyboard.press("Control+a")
    type_text(p, "Figure label")
    check(p, "Figure label")
    tab(p, "Insert")
    tool(p, "Shape")
    choose(p, "Ellipse")
    tool(p, "Border")
    input_value(p, 4, 1)
    apply(p)
    export_file(p, "Editable Word (.docx)", OUTPUT / "word-objects.docx")
    export_file(p, "PDF (Recommended)", OUTPUT / "word-objects.pdf")
    with ZipFile(OUTPUT / "word-objects.docx") as z:
        x = z.read("word/document.xml")
        etree.fromstring(x)
        assert b"Figure label" in x and b"ellipse" in x and b"wp:anchor" in x
        assert len([n for n in z.namelist() if n.startswith("word/media/") and not n.endswith("/")]) == 2
    with fitz.open(OUTPUT / "word-objects.pdf") as pdf:
        assert "Figure label" in pdf[0].get_text()


def slide_media_case(p):
    begin(p, "Blank Presentation")
    image_fixture(p)
    tab(p, "Insert")
    tool(p, "Image")
    p.wait_for_selector(".handle.move")
    tool(p, "Adjust")
    p.get_by_label("Filter", exact=True).select_option("Warm")
    p.get_by_label("Blur", exact=True).fill("9")
    p.get_by_label("Sharpness", exact=True).fill("30")
    assert p.get_by_label("Filter", exact=True).input_value() == "Custom"
    p.locator("input[aria-label=Brightness]").fill("25")
    choose(p, "Flip horizontal")
    apply(p)
    changed=snap(p)["slides"][0]["objects"][-1]
    assert changed["adjustments"]["Brightness"]==25 and changed["asset"]!=changed["originalAsset"]
    click(p, "Undo")
    assert snap(p)["slides"][0]["objects"][-1]["asset"]==changed["originalAsset"]
    tool(p, "Replace")
    until(p, 'host.calls.filter(x=>x==="image").length===2 && document.querySelector("#busy").hidden')
    tool(p, "Crop")
    selected = snap(p)["slides"][0]["objects"][-1]
    before_crop = selected["crop"]
    assert p.locator(".canvas-crop").is_visible()
    p.locator(".crop-ratios").select_option("4:3")
    apply(p)
    after_crop = snap(p)["slides"][0]["objects"][-1]["crop"]
    assert before_crop != after_crop
    click(p, "Undo")
    assert snap(p)["slides"][0]["objects"][-1]["crop"] == before_crop
    click(p, "Redo")
    assert snap(p)["slides"][0]["objects"][-1]["crop"] == after_crop
    image = p.locator(".scene .object.image")
    image.dblclick()
    p.wait_for_selector(".canvas-crop")
    choose(p, "Reset")
    choose(p, "Cancel")
    reopened = snap(p)["slides"][0]["objects"][-1]
    assert reopened["crop"] == after_crop and reopened["asset"] == selected["asset"]
    tab(p, "Insert")
    tool(p, "Table")
    p.locator("dialog .grid-editor input").first.fill("Weeks")
    apply(p)
    tab(p, "Insert")
    tool(p, "Chart")
    p.locator("dialog .grid-editor input").nth(1).fill("62")
    apply(p)
    assert [o["type"] for o in snap(p)["slides"][0]["objects"]] == ["image", "table", "chart"]
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "media.pptx")
    deck = Presentation(OUTPUT / "media.pptx")
    assert deck.slides[0].shapes[1].table.cell(0, 0).text == "Weeks"
    assert deck.slides[0].shapes[2].chart.series[0].values[0] == 62
    tool(p, "Animate")
    p.locator("dialog select").first.select_option("rise")
    p.locator("dialog select").last.select_option("fade")
    apply(p)
    p.wait_for_selector(".playback")
    click(p, "Close slideshow")
    assert snap(p)["slides"][0]["objects"][2]["exit"] == "fade"
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "effects.pptx")
    with ZipFile(OUTPUT / "effects.pptx") as z:
        slide = etree.fromstring(z.read("ppt/slides/slide1.xml"))
        chart = slide.find(".//{*}graphicFrame/{*}graphic/{*}graphicData/{*}chart")
        assert chart is not None
        chart_id = (
            chart.xpath('ancestor::*[local-name()="graphicFrame"]')[0].find(".//{*}cNvPr").get("id")
        )
        timing = slide.find("{*}timing")
        ids = [n.get("id") for n in timing.findall(".//{*}cTn")]
        assert len(ids) == len(set(ids)) and ids
        assert {n.get("spid") for n in timing.findall(".//{*}spTgt")} == {chart_id}
        assert [n.get("transition") for n in timing.findall(".//{*}animEffect")] == ["in", "out"]
        assert any(n.text == "ppt_y" for n in timing.findall(".//{*}attrName"))


def recovery_case(p):
    begin(p)
    type_text(p, "First save")
    until(p, "host.saved.data.includes('First save')")
    p.evaluate("host.error='save'")
    type_text(p, " is protected")
    until(p, "document.querySelector('.save-state').innerText.includes('Retry save')")
    assert "protected" not in p.evaluate("host.saved.data")
    p.evaluate("host.error=null")
    action(p, ".editor-title")
    until(p, "document.querySelector('.save-state').innerText==='Saved'")
    check(p, "First save is protected")
    type_text(p, " after pause")
    p.evaluate("window.pandaPause()")
    check(p, "First save is protected after pause")
    q = start(p.context.browser, data=json.dumps(snap(p)), dark=True)
    try:
        assert "protected after pause" in body(q).inner_text()
        shot(q, "word-dark")
    finally:
        q.close()


def exit_case(p):
    begin(p)
    # Holding Android Back, or double-tapping the editor back button, must
    # close exactly one route. Delay the native reply while the save is live.
    p.evaluate("""() => {
        const receive = window.pandaReceive
        window.pandaReceive = msg => setTimeout(() => receive(msg), 95)
    }""")
    type_text(p, "Last edit before closing")
    p.evaluate("() => { window.pandaBack(); window.pandaBack(); window.pandaBack() }")
    choose(p, "Save and close")
    until(p, "host.calls.includes('exit')")
    p.wait_for_timeout(550)
    calls = p.evaluate("host.calls")
    assert calls.count("exit") == 1, calls
    assert calls[-1] == "exit", calls
    assert "Last edit before closing" in p.evaluate("host.saved.data")
    q = start(p.context.browser, data=p.evaluate("host.saved.data"))
    try:
        assert "Last edit before closing" in body(q).inner_text()
    finally:
        q.close()


def cancel_exit_case(p):
    begin(p)
    type_text(p, "Draft number one")
    p.evaluate("""() => {
        const receive = window.pandaReceive
        window.pandaReceive = msg => setTimeout(() => receive(msg), 300)
        window.firstExit = window.pandaBack()
    }""")
    type_text(p, " changed")
    until(p, "host.saved.data.includes('Draft number one changed')")
    p.evaluate("window.firstExit")
    assert "exit" not in p.evaluate("host.calls")
    p.evaluate("host.error='save'")
    type_text(p, " again")
    p.evaluate("() => { window.failedExit = window.pandaBack() }")
    choose(p, "Keep editing")
    p.evaluate("window.failedExit")
    assert "exit" not in p.evaluate("host.calls")
    p.evaluate("host.error=null")
    p.evaluate("() => {window.pandaBack()}")
    choose(p, "Save and close")
    until(p, "host.calls.includes('exit')")
    assert p.evaluate("host.calls.filter(t=>t==='exit').length") == 1
    assert "Draft number one changed again" in p.evaluate("host.saved.data")


def multilingual_case(p):
    begin(p)
    paragraphs = [
        "Pharmacy notes • résumés",
        "مریض کی تعلیم",
        "Ελληνικά και φάρμακα",
        "健康教育",
        "हिन्दी दवा",
        "A → B ≠ C   37 °C",
        "Office 🐼",
        "Course 2 • دوائی کی مقدار 250 mg",
        "سلام دنیا",
        "שלום עולם",
    ]
    for i, paragraph in enumerate(paragraphs):
        if i:
            p.keyboard.press("Enter")
        type_text(p, paragraph)
    data = snap(p)
    for paragraph in paragraphs:
        assert paragraph in text_values(data), (paragraph, text_values(data))
    shot(p, "multilingual-word")
    export_file(p, "Editable Word (.docx)", OUTPUT / "languages.docx")
    doc = Document(OUTPUT / "languages.docx")
    strings = [p.text for p in doc.paragraphs]
    assert strings == paragraphs, strings
    assert doc.paragraphs[1]._p.xpath('./w:pPr/w:bidi')
    assert not doc.paragraphs[0]._p.xpath('./w:pPr/w:bidi')
    export_file(p, "PDF (Recommended)", OUTPUT / "languages.pdf")
    extracted = PdfReader(OUTPUT / "languages.pdf", strict=True).pages[0].extract_text()
    with fitz.open(OUTPUT / "languages.pdf") as pdf:
        assert len(pdf) == 1 and not pdf.is_repaired
        txt = pdf[0].get_text()
        print("Extracted text", repr(txt))
        for paragraph in paragraphs:
            expected = " ".join(paragraph.split())
            assert expected in txt and expected in extracted and pdf[0].search_for(expected), expected
