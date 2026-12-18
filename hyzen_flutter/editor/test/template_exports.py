"""Export every gallery design from the production editor and inspect it with independent readers."""

from output_smoke import *
from validate_outputs import check_archive, convert
from pptx import Presentation
from docx import Document
from zipfile import ZipFile
import fitz
import sys
import traceback
import re


def inspect_pdf(path, expected):
    with fitz.open(path) as doc:
        assert not doc.is_repaired, path
        assert len(doc) == expected, (path, len(doc), expected)
        for page in doc:
            assert page.get_text().strip(), (path, page.number)
            for b in page.get_text("blocks"):
                assert (
                    b[0] >= -1
                    and b[1] >= -1
                    and b[2] <= page.rect.width + 1
                    and b[3] <= page.rect.height + 1
                ), (path, page.number, b)
            pix = page.get_pixmap(colorspace=fitz.csGRAY, matrix=fitz.Matrix(0.15, 0.15))
            assert max(pix.samples) - min(pix.samples) > 40, (path, page.number)
        return len(doc)


def process(browser, kind, title, idx, cache):
    word = kind == "word"
    pages = 1 if word else 10
    prefix = kind + "-" + str(idx).zfill(2)
    directory = OUTPUT / "templates"
    directory.mkdir(parents=True, exist_ok=True)
    office = directory / (prefix + (".docx" if word else ".pptx"))
    pdf = directory / (prefix + ".pdf")
    print("START", title, flush=True)
    if not (cache and office.exists() and pdf.exists()):
        p = start(browser, kind, reduce=True)
        try:
            create(p, title, title)
            p.wait_for_timeout(750)
            export_file(
                p, "Editable Word (.docx)" if word else "Editable PowerPoint (.pptx)", office
            )
            export_file(p, "PDF (Recommended)", pdf)
            assert not p.errors, p.errors
        except Exception:
            show(p)
            shot(p, "template-failed-" + prefix)
            raise
        finally:
            p.close()
    check_archive(office)
    record = {"template": title, "file": office.name, "kind": kind}
    if word:
        doc = Document(office)
        assert len(doc.paragraphs) >= 5
        assert any(x.style.name.startswith(("Title", "Heading")) for x in doc.paragraphs)
        record.update(paragraphs=len(doc.paragraphs), tables=len(doc.tables))
    else:
        slides = Presentation(office).slides
        assert len(slides) == pages
        shapes = [o for slide in slides for o in slide.shapes]
        charts = [o.chart for o in shapes if o.has_chart]
        assert charts and len(charts[0].series[0].values) == 4
        assert any(o.has_table for o in shapes)
        assert all(any(o.has_text_frame and o.text.strip() for o in slide.shapes) for slide in slides)
        assert all(s.has_notes_slide and s.notes_slide.notes_text_frame.text.strip() for s in slides)
        record.update(
            slides=pages,
            text_boxes=sum(bool(o.has_text_frame and o.text.strip()) for o in shapes),
            charts=len(charts),
            images=sum(o.shape_type == 13 for o in shapes),
        )
    record["pdf_pages"] = inspect_pdf(pdf, pages)
    print("PASS", title, flush=True)
    return record


if __name__ == "__main__":
    records = []
    failed = []
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for kind in ["word", "slides"]:
            if "--" + ("slides" if kind == "word" else "word") in sys.argv:
                continue
            p = start(browser, kind)
            titles = p.locator(".gallery-grid button").evaluate_all("nodes=>nodes.map(n=>n.ariaLabel)")
            p.close()
            assert len(titles) == (12 if kind == "word" else 11)
            for index, title in enumerate(titles, 1):
                try:
                    records.append(process(browser, kind, title, index, "--cached" in sys.argv))
                except Exception:
                    failed.append(title)
                    traceback.print_exc()
        browser.close()
    if "--convert" in sys.argv:
        convert([OUTPUT / "templates" / r["file"] for r in records])
        for r in records:
            path = OUTPUT / "libreoffice" / Path(r["file"]).with_suffix(".pdf")
            try:
                r["libreoffice_pages"] = inspect_pdf(path, r["pdf_pages"])
            except Exception:
                failed.append(r["template"])
                traceback.print_exc()
    (OUTPUT / "template-exports.json").write_text(json.dumps(records, indent=2) + "\n")
    if failed:
        raise AssertionError(failed)
    print("PASS", len(records), "template export pairs")
