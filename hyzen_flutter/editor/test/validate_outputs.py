"""Independent file reader checks. Run after output_smoke.py.
Uses python-docx, python-pptx, openpyxl, lxml, PyMuPDF and optionally LibreOffice.
"""

from io import BytesIO
import json
from os import environ
from pathlib import Path
import subprocess
import tempfile
from zipfile import ZipFile
from docx import Document
from pptx import Presentation
from openpyxl import load_workbook
import fitz
from lxml import etree

ROOT = Path(environ.get("PANDA_OUTPUT", "/tmp/panda-editor-results")).resolve()


def check_archive(path):
    with ZipFile(path) as archive:
        assert not archive.testzip(), path
        assert len(archive.namelist()) == len(set(archive.namelist()))
        for name in archive.namelist():
            if name.endswith((".xml", ".rels")):
                xml = etree.fromstring(archive.read(name))
                if name == "ppt/presentation.xml":
                    tags = [etree.QName(node).localname for node in xml]
                    if "notesMasterIdLst" in tags:
                        assert tags.index("notesMasterIdLst") < tags.index("sldIdLst"), tags
                if name.startswith("ppt/charts/chart"):
                    for chart in xml.findall(".//{*}barChart"):
                        refs = chart.findall("{*}axId")
                        assert len(refs) == 2, refs
                        actual = {
                            n.get("val")
                            for n in chart.getparent().xpath(
                                './*[local-name()="catAx" or local-name()="valAx"]/*[local-name()="axId"]'
                            )
                        }
                        assert {n.get("val") for n in refs} == actual
            if name.endswith(".xlsx"):
                wb = load_workbook(BytesIO(archive.read(name)), read_only=True, data_only=True)
                assert "Normal" in wb.named_styles
                assert wb.worksheets and wb.active["A2"].value is not None
                wb.close()


def check_word(name, expected):
    file = ROOT / (name + ".docx")
    check_archive(file)
    doc = Document(file)
    text = "\n".join(p.text for p in doc.paragraphs)
    assert expected in text, text[:100]
    assert doc.tables and len(doc.tables[0].rows) > 1
    assert any(p.style.name.startswith(("Title", "Heading")) for p in doc.paragraphs)
    assert all(row.cells[0].text for row in doc.tables[0].rows)
    return {"paragraphs": len(doc.paragraphs), "tables": len(doc.tables)}


def check_slides(name, expected):
    file = ROOT / (name + ".pptx")
    check_archive(file)
    deck = Presentation(file)
    assert len(deck.slides) == 10
    texts = [s.text for slide in deck.slides for s in slide.shapes if s.has_text_frame and s.text]
    charts = [s.chart for slide in deck.slides for s in slide.shapes if s.has_chart]
    images = [s for slide in deck.slides for s in slide.shapes if s.shape_type == 13]
    assert all(len(slide.shapes) > 0 for slide in deck.slides)
    assert expected in " ".join(texts), texts[:5]
    assert len(texts) > 20 and len(charts) >= 1 and images
    assert len(charts[0].series[0].values) > 2
    return {
        "slides": len(deck.slides),
        "text_objects": len(texts),
        "editable_charts": len(charts),
        "images": len(images),
    }


def check_pdf(file, expected, pages):
    with fitz.open(file) as doc:
        assert not doc.is_repaired, file
        assert doc.page_count == pages, (file, doc.page_count)
        assert expected.lower() in " ".join(doc[0].get_text().split()).lower(), doc[0].get_text()[:130]
        for p in doc:
            text = p.get_text()
            assert text.strip(), (file, p.number)
            assert not any(
                s in text
                for s in ("Delete selection", "Resize from", "Zoom in", "Saving…", "Saved to Workspace")
            )
            assert abs(p.rect.width / p.rect.height - (16 / 9 if pages > 1 else 794 / 1123)) < 0.01
            pix = p.get_pixmap(matrix=fitz.Matrix(0.4, 0.4), colorspace=fitz.csGRAY)
            assert max(pix.samples) - min(pix.samples) > 50, (file, p.number)
        return {"pages": len(doc), "first_page_text": doc[0].get_text()[:55].strip()}


def convert(files):
    folder = ROOT / "libreoffice"
    folder.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        subprocess.run(
            [
                "soffice",
                "-env:UserInstallation=" + Path(temp).as_uri(),
                "--headless",
                "--convert-to",
                "pdf",
                "--outdir",
                str(folder),
                *map(str, files),
            ],
            check=True,
            timeout=360,
        )


if __name__ == "__main__":
    import sys

    records = {}
    samples = [
        ("report", "Community pharmacy access", 1),
        ("proposal", "Peer study circles", 1),
        ("startup", "A desk for every learner", 10),
    ]
    files = [ROOT / (name + (".docx" if pages == 1 else ".pptx")) for name, _, pages in samples]
    if "--convert" in sys.argv:
        convert(files)
    for name, expected, pages in samples:
        details = check_word(name, expected) if pages == 1 else check_slides(name, expected)
        data = {"office": details, "pdf": check_pdf(ROOT / (name + ".pdf"), expected, pages)}
        if "--convert" in sys.argv or "--converted" in sys.argv:
            data["libreoffice"] = check_pdf(ROOT / "libreoffice" / (name + ".pdf"), expected, pages)
        records[name] = data
    print(json.dumps(records, indent=2))
    (ROOT / "validation.json").write_text(json.dumps(records, indent=2) + "\n")
