"""Independent render and animation checks for editing and round-trip samples.

Run after run_interactions.py, output_smoke.py and reopen.py. The Office
documents are created by the editor. LibreOffice is only used as a reader.
"""

import json
from pathlib import Path
import subprocess
import tempfile
from zipfile import ZipFile
from lxml import etree
import fitz
from pptx import Presentation

from validate_outputs import check_archive, ROOT

# DOCX and PPTX may share a basename. Isolate the output folders so neither
# can pass because the other reader happened to write that PDF first.
CASES = {
    "word-objects.docx": (1, "Figure label"),
    "pagination.docx": (2, "Note Panda"),
    "table.docx": (1, "Visit summary"),
    "styled.docx": (1, "Practical revision"),
    "reopened-styled.docx": (1, "Updated Practical revision"),
    "reopened-outline.docx": (1, "Updated Visit checklist"),
    "languages.docx": (1, "Pharmacy notes"),
    "reopened-languages.docx": (1, "Revised Pharmacy notes"),
    "reopened-independent.docx": (2, "Revised Independent field notes"),
    "reopened-report.docx": (1, "Revised"),
    "changed.pptx": (12, "STUDY SPACES"),
    "grouped.pptx": (1, "My slide title"),
    "media.pptx": (1, "Weeks"),
    "effects.pptx": (1, "Weeks"),
    "reopened-effects.pptx": (1, "Revised"),
    "reopened-independent.pptx": (2, "Independent slide Revised"),
    "reopened-startup.pptx": (10, "Revised"),
}


def convert(names, target, kind, profile):
    target.mkdir(exist_ok=True, parents=True)
    for name in names:
        (target / Path(name).with_suffix("." + kind)).unlink(missing_ok=True)
    subprocess.run(
        [
            "soffice",
            "-env:UserInstallation=" + profile.as_uri(),
            "--headless",
            "--convert-to",
            kind,
            "--outdir",
            str(target),
            *(str(ROOT / name) for name in names),
        ],
        check=True,
        timeout=300,
    )


def check_effects(target):
    with ZipFile(target) as archive:
        tree = etree.fromstring(archive.read("content.xml"))
    attrs = [
        {etree.QName(k).localname: v for k, v in node.attrib.items()}
        for node in tree.iter()
        if node.prefix == "anim"
    ]
    effects = [a["preset-id"] for a in attrs if a.get("preset-id")]
    assert effects == ["ooo-entrance-ascend", "ooo-exit-fade-out"], effects
    assert len({a["targetElement"] for a in attrs if a.get("targetElement")}) == 1
    assert any(a.get("attributeName") == "y" and a.get("values", "").startswith("y+") for a in attrs)
    assert any(a.get("mode") == "out" and a.get("type") == "fade" for a in attrs)
    return effects


def main():
    report = {}
    with tempfile.TemporaryDirectory() as temp:
        profile = Path(temp).resolve()
        for extension in ("docx", "pptx"):
            names = [name for name in CASES if name.endswith("." + extension)]
            output = ROOT / "libreoffice" / extension
            convert(names, output, "pdf", profile)
            for name in names:
                check_archive(ROOT / name)
                pages, expected = CASES[name]
                if extension == "pptx":
                    assert len(Presentation(ROOT / name).slides) == pages
                with fitz.open(output / Path(name).with_suffix(".pdf")) as doc:
                    assert not doc.is_repaired and len(doc) == pages, (name, len(doc))
                    text = " ".join(" ".join(page.get_text() for page in doc).split())
                    assert expected in text, (name, text[:150])
                    for page in doc:
                        pix = page.get_pixmap(colorspace=fitz.csGRAY, matrix=fitz.Matrix(0.25, 0.25))
                        assert max(pix.samples) - min(pix.samples) > 50, (name, page.number)
                    report[name] = {"pages": len(doc), "found": expected}
        names = ["effects.pptx", "reopened-effects.pptx"]
        convert(names, output, "odp", profile)
        for name in names:
            report[name]["animations"] = check_effects(output / Path(name).with_suffix(".odp"))
    (ROOT / "advanced-exports.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS", len(report), "additional Office renderings, including two animation readbacks")


if __name__ == "__main__":
    main()
