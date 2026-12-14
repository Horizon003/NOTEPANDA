"""Package validated editor exports into a portable, human-named sample kit."""

from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from io import BytesIO
import json
import os
import sys

from docx import Document
from pptx import Presentation
import fitz


def pack(root, target):
    templates = json.loads((root / "template-exports.json").read_text())
    if len(templates) != 23:
        raise ValueError("Expected all 12 Word and 11 presentation designs.")
    hashes = []
    with ZipFile(target, "w", ZIP_DEFLATED) as archive:
        for spec in templates:
            if spec.get("libreoffice_pages") != spec["pdf_pages"]:
                raise ValueError("Run template_exports.py --convert before packaging.")
            bucket = "Word" if spec["kind"] == "word" else "PowerPoint"
            office = root / "templates" / spec["file"]
            for source in (office, office.with_suffix(".pdf")):
                path = bucket + "/" + spec["template"] + source.suffix
                data = source.read_bytes()
                if source.suffix == ".pdf":
                    path = "PDF/" + path
                hashes.append(sha256(data).hexdigest() + "  " + path)
                archive.writestr(path, data)
        archive.writestr("SHA256SUMS.txt", "\n".join(hashes) + "\n")
        archive.writestr(
            "Read me.txt",
            "Note Panda  /  Editable sample documents\n\n"
            "Word contains 12 editable DOCX examples. PowerPoint contains 11 decks with "
            "10 layouts each. PDF contains a matching visual reference for every file. "
            "The app also offers a blank document and a blank presentation.\n\n"
            "All names, reports, dates and figures are sample content. Replace them before use. "
            "Font availability may change line wrapping and page breaks in Office applications. "
            "Keep your Workspace project to preserve every supported edit.\n",
        )
    # Re-read the actual archive, independently of the original paths.
    with ZipFile(target) as archive:
        assert archive.testzip() is None
        assert len(archive.namelist()) == len(set(archive.namelist())) == 48
        for line in archive.read("SHA256SUMS.txt").decode().splitlines():
            digest, path = line.split("  ", 1)
            data = archive.read(path)
            assert sha256(data).hexdigest() == digest
            if path.endswith(".docx"):
                assert Document(BytesIO(data)).paragraphs
            elif path.endswith(".pptx"):
                assert len(Presentation(BytesIO(data)).slides) == 10
            else:
                with fitz.open(stream=data, filetype="pdf") as pdf:
                    assert not pdf.is_repaired and len(pdf) == (1 if "/Word/" in path else 10)
    print("Verified", len(templates), "editable samples with matching PDF documents in", target)


if __name__ == "__main__":
    root = Path(os.environ.get("PANDA_OUTPUT", "/tmp/panda-editor-results")).resolve()
    pack(root, Path(sys.argv[1]) if len(sys.argv) > 1 else root / "Note-Panda-Templates.zip")
