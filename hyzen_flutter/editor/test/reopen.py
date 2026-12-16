"""Independent OOXML fixtures, Dart importer and real browser edit/re-export tests."""

from interactions import *
from pptx.util import Inches
from docx.shared import RGBColor
from validate_outputs import check_archive
from subprocess import run
from os import environ


def fixtures():
    doc = Document()
    for side, value in zip(("left", "top", "right", "bottom"), (1.2, 0.9, 0.75, 1.1)):
        setattr(doc.sections[0], side + "_margin", Inches(value))
    doc.add_heading("Independent field notes", level=1)
    run_text = doc.add_paragraph().add_run("Once daily")
    run_text.bold = True
    run_text.font.color.rgb = RGBColor(0x36, 0x45, 0x90)
    tab = doc.add_table(2, 2)
    tab.cell(0, 0).text = "Visit"
    tab.cell(0, 1).text = "Follow-up"
    tab.cell(1, 0).merge(tab.cell(1, 1)).text = "Tuesday"
    doc.add_picture(str(ROOT.parent / "test/fixtures/scan-page.png"), width=Inches(1))
    doc.add_page_break()
    doc.add_paragraph("Second page")
    doc.sections[0].header.paragraphs[0].text = "Sample clinic"
    doc.save(OUTPUT / "independent.docx")

    deck = Presentation()
    slide = deck.slides.add_slide(deck.slide_layouts[6])
    box = slide.shapes.add_textbox(Inches(1), Inches(1), Inches(6), Inches(0.7))
    box.text_frame.text = "Independent slide"
    box.text_frame.paragraphs[0].runs[0].font.italic = True
    slide.notes_slide.notes_text_frame.text = "Speak for one minute"
    slide.shapes.add_picture(
        str(ROOT.parent / "test/fixtures/scan-page.png"), Inches(5), Inches(3), width=Inches(1)
    )
    slide = deck.slides.add_slide(deck.slide_layouts[1])
    slide.shapes.title.text = "Next point"
    slide.placeholders[1].text = "Review findings"
    slide.shapes.add_table(2, 2, Inches(2), Inches(5), Inches(4), Inches(1)).table.cell(
        1, 1
    ).text = "Editable"
    deck.save(OUTPUT / "independent.pptx")


def reopen(browser, source, modify):
    kind = "word" if source.endswith("docx") else "slides"
    snapshot = (OUTPUT / (source + ".snapshot.json")).read_text()
    model = json.loads(snapshot)
    print("REOPEN", source, flush=True)
    p = start(browser, kind, data=snapshot, reduce=True)
    try:
        p.wait_for_selector(".viewport", timeout=8000)
        until(p, "host.previews.length>0", timeout=20000)
        assert p.evaluate("host.saved") is None, "Merely opening a document must not overwrite it"
        assert not p.errors, p.errors
        if source.startswith("independent"):
            if kind == "word":
                assert model["page"]["header"] == "Sample clinic"
                assert "bold" in snapshot and "#364590" in snapshot
                assert model["doc"]["content"][0]["type"] == "heading"
                assert "flowImage" in snapshot
                assert len(model["assets"]) == 1
                assert "pageBreak" in snapshot
            else:
                assert model["ratio"] == "4:3"
                assert len(model["slides"]) == 2
                assert "Speak for one minute" in model["slides"][0]["notes"]
                assert "Independent slide" in snapshot and "Review findings" in snapshot
                # This slide only stores placeholders. Bounds are inherited
                # through the 4:3 layout and master, in 1280-unit coordinates.
                title, content = model["slides"][1]["objects"][:2]
                assert "Next point" in str(title) and "Review findings" in str(content)
                assert abs(title["x"] - 64) < 0.1 and abs(title["y"] - 38.44) < 0.1
                assert abs(content["x"] - 64) < 0.1 and abs(content["y"] - 224) < 0.1
                assert title["w"] == content["w"] == 1152
                assert title["y"] + title["h"] < content["y"]
                assert len(model["assets"]) == 1
        if not modify:
            return
        shot(p, "import-" + source.split(".")[0] + "-" + kind)
        marker = "Revised"
        dest = OUTPUT / ("reopened-" + source)
        if kind == "word":
            body(p).focus()
            p.keyboard.press("Control+Home")
            type_text(p, marker + " ")
            check(p, marker)
            export_file(p, "Word document (.docx)", dest)
            doc = Document(dest)
            assert marker in doc.paragraphs[0].text
            if source == "languages.docx":
                assert [item.text for item in doc.paragraphs][1:] == [
                    item.text for item in Document(OUTPUT / source).paragraphs
                ][1:]
            else:
                assert any(p.style.name.startswith(("Title", "Heading")) for p in doc.paragraphs)
                assert doc.tables
            if source.startswith("independent"):
                assert doc.tables[0].cell(1, 1).text == "Tuesday"
                assert len(doc.inline_shapes) == 1
                original = Document(OUTPUT / source).sections[0]
                for side in ("top", "right", "bottom", "left"):
                    attr = side + "_margin"
                    assert getattr(doc.sections[0], attr) == getattr(original, attr), side
        else:
            if source == "effects.pptx":
                objects = model["slides"][0]["objects"]
                chart = next(o for o in objects if o["type"] == "chart")
                assert chart["entrance"] == "rise" and chart["exit"] == "fade"
                tab(p, "Insert")
                tool(p, "Text box")
            else:
                first = p.locator(".scene .object.text").first
                first.click()
                first.click()
            p.wait_for_selector(".scene .object.typing .tiptap")
            until(p, "document.activeElement.closest('.typing')!==null")
            p.keyboard.press("Control+End")
            type_text(p, " " + marker)
            check(p, marker)
            export_file(p, "PowerPoint presentation (.pptx)", dest)
            deck = Presentation(dest)
            assert len(deck.slides) == len(model["slides"])
            assert marker in " ".join(s.text for s in deck.slides[0].shapes if s.has_text_frame)
            if source == "effects.pptx":
                with ZipFile(dest) as package:
                    slide = etree.fromstring(package.read("ppt/slides/slide1.xml"))
                    chart = slide.find(".//{*}graphicFrame/{*}graphic/{*}graphicData/{*}chart")
                    chart_id = (
                        chart.xpath('ancestor::*[local-name()="graphicFrame"]')[0]
                        .find(".//{*}cNvPr")
                        .get("id")
                    )
                    timing = slide.find("{*}timing")
                    assert {n.get("spid") for n in timing.findall(".//{*}spTgt")} == {chart_id}
                    assert [n.get("transition") for n in timing.findall(".//{*}animEffect")] == [
                        "in",
                        "out",
                    ]
            if source == "startup.pptx":
                assert any(s.has_chart for slide in deck.slides for s in slide.shapes)
            if source.startswith("independent"):
                assert "Speak for one minute" in deck.slides[0].notes_slide.notes_text_frame.text
        check_archive(dest)
        assert not p.errors, p.errors
        print("EDIT AND EXPORT PASS", source, flush=True)
    except Exception:
        show(p)
        shot(p, "failure-import-" + source)
        raise
    finally:
        p.close()


if __name__ == "__main__":
    fixtures()
    files = sys.argv[1:] or [
        "independent.docx",
        "independent.pptx",
        "report.docx",
        "startup.pptx",
        "proposal.docx",
        "word-objects.docx",
        "changed.pptx",
        "table.docx",
        "grouped.pptx",
        "pagination.docx",
        "media.pptx",
        "effects.pptx",
        "languages.docx",
    ]
    run(
        [
            environ.get("DART", "dart"),
            "--packages=.dart_tool/package_config.json",
            "editor/test/read_office.dart",
            *[str(OUTPUT / f) for f in files],
        ],
        cwd=ROOT.parent,
        check=True,
    )
    failures = []
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for name in files:
            try:
                reopen(
                    browser,
                    name,
                    name
                    in (
                        "independent.docx",
                        "independent.pptx",
                        "report.docx",
                        "startup.pptx",
                        "effects.pptx",
                        "languages.docx",
                    ),
                )
            except Exception:
                traceback.print_exc()
                failures.append(name)
        browser.close()
    if failures:
        raise AssertionError(failures)
    print("PASS", len(files), "Office imports")
