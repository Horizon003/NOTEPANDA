"""Exercise the local OOXML writers and read the results in LibreOffice."""

from pathlib import Path
import shutil
import subprocess
import tempfile

from docx import Document
from pptx import Presentation
from pptx.enum.shapes import MSO_SHAPE_TYPE

from interactions import (
    OUTPUT, begin, browser_for, click, export_file, snap, start,
    sync_playwright, tab, tool, type_text,
)


def check_slider(p, kind):
    if kind == "slides":
        tab(p, "Insert")
        tool(p, "Text box")
    type_text(p, "Live typography")
    p.keyboard.press("Control+a")
    tab(p, "Format")
    before = snap(p)
    slider = p.locator('input[aria-label="Text size in points"]')
    slider.evaluate("""s => {
        for (const value of [15, 20, 24]) {
            s.value = value
            s.dispatchEvent(new Event('input'))
        }
        s.dispatchEvent(new Event('change'))
    }""")
    changed = snap(p)
    assert slider.input_value() == '24'
    assert '32px' in str(changed)
    click(p, "Undo")
    assert snap(p) == before
    click(p, "Redo")
    assert snap(p) == changed


def verify_office():
    binary = shutil.which("soffice")
    if not binary:
        print("LibreOffice not installed. Skipping independent file checks.")
        return
    with tempfile.TemporaryDirectory() as root:
        folder = Path(root)
        for stem, ext in [("note", "docx"), ("pitch", "pptx")]:
            subprocess.run(
                [binary, "-env:UserInstallation=" + (folder / "profile").as_uri(),
                 "--headless", "--convert-to", "pdf", "--outdir", root,
                 str(OUTPUT / (stem + "." + ext))],
                check=True, timeout=60,
            )
            assert (folder / (stem + ".pdf")).is_file()
        assert Document(OUTPUT / "note.docx").paragraphs[0].text == "Live typography"
        deck = Presentation(OUTPUT / "pitch.pptx")
        assert len(deck.slides) == 10
        assert abs(deck.slide_width / deck.slide_height - 16 / 9) < 0.001
        pictures = [
            shape for slide in deck.slides for shape in slide.shapes
            if shape.shape_type == MSO_SHAPE_TYPE.PICTURE
        ]
        assert len(pictures) == 3 and all(p.image.blob for p in pictures)
        boxes = [s for s in deck.slides[0].shapes if getattr(s, "text", "")]
        assert len(boxes) == 3 and "A desk" in boxes[1].text
        assert boxes[0].top < boxes[1].top < boxes[2].top
        print("PASS Word text, slide geometry, editable text boxes and pictures")


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for kind in ("word", "slides"):
            p = start(browser, kind, reduce=True)
            begin(p, "Blank Document" if kind == "word" else "Blank Presentation")
            check_slider(p, kind)
            if kind == "word":
                export_file(p, "Editable Word (.docx)", OUTPUT / "note.docx")
            assert not p.errors, p.errors
            p.close()
        p = start(browser, "slides", reduce=True)
        begin(p, "Startup Pitch Deck")
        export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "pitch.pptx")
        assert not p.errors, p.errors
        p.close()
        browser.close()
    verify_office()
