"""Build the offline HTML review and print it to a linked PDF."""

import argparse
import os
from base64 import b64encode
from html import escape
from pathlib import Path

from playwright.sync_api import sync_playwright

from screens import SCREENS

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
APP = REPO / "hyzen_flutter"
QA = APP / "qa" / "workspace"
OLD = REPO / "docs/design-review/note-panda-refresh"


def data(path):
    kind = "image/png" if path.suffix == ".png" else "font/ttf"
    return f"data:{kind};base64," + b64encode(path.read_bytes()).decode("ascii")


def render():
    content = (HERE / "review.html").read_text()
    fonts = []
    for weight in (400, 500, 600):
        font = data(APP / f"assets/fonts/Outfit-{weight}.ttf")
        fonts.append(
            "@font-face{font-family:Outfit;font-weight:"
            + str(weight)
            + ";src:url('"
            + font
            + "') format('truetype')}"
        )
    # Keep the typeface license with the embedded fonts.
    fonts.append("/*\n" + (APP / "assets/fonts/Outfit-OFL.txt").read_text() + "\n*/")
    brand = data(APP / "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png")
    pages = []
    sources = set()
    for number, (section, title, copy, note, source, pairs) in enumerate(SCREENS, 1):
        tone = {
            "Word": "blue",
            "PowerPoint": "lavender",
            "Scanning": "mint",
            "Workspace": "lavender",
        }.get(section, "paper")
        if number == 1 or title in [
            "Room to focus",
            "Save an editable copy",
            "Build a sequence",
            "Rotate or expand",
        ]:
            tone = "ink"
        figures = []
        for key, caption in pairs:
            path = (
                OLD / key.removeprefix("before/") if key.startswith("before/") else QA / key
            ).with_suffix(".png")
            sources.add(path)
            label = escape(title + " · " + caption)
            figures.append(
                f"<figure><figcaption>{escape(caption)}</figcaption>"
                f'<button class="open" aria-label="Enlarge {label}"><img alt="{label}" src="{data(path)}"></button></figure>'
            )
        tag = "h1" if number == 1 else "h2"
        wide = " wide" if title == "Rotate or expand" else ""
        pages.append(f"""
          <article class="sheet{wide}" data-tone="{tone}" aria-labelledby="heading-{number}">
            <header class="mast">
              <div class="brand"><img alt="" src="{brand}"> Note Panda</div>
              <div class="counter"><b>Mobile design review</b><span>{number:02d} / {len(SCREENS):02d}</span></div>
            </header>
            <div class="stage">
              <div class="text">
                <div class="label">{escape(section)}</div>
                <{tag} id="heading-{number}">{escape(title)}</{tag}>
                <p class="lead">{escape(copy)}</p>
                <p class="note">{escape(note)}</p>
              </div>
              <div class="frames">{"".join(figures)}</div>
            </div>
            <footer class="foot"><span>{escape(source)}</span><b>14 December 2026</b></footer>
          </article>
        """)
    expected = set(OLD.glob("*.png")) | set(QA.glob("*.png")) | set((QA / "editor").glob("*.png"))
    assert expected == sources, expected.symmetric_difference(sources)
    print(len(pages), "pages with", len(sources), "distinct captures")
    return content.replace("/* FONTS */", "\n".join(fonts)).replace("<!-- PAGES -->", "\n".join(pages))


def build(out):
    out.mkdir(parents=True, exist_ok=True)
    html = out / "Note-Panda-Review.html"
    html.write_text(render(), encoding="utf-8")
    errors = []
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=os.getenv("CHROMIUM", "/usr/bin/chromium"))
        page = browser.new_page(viewport={"width": 1280, "height": 900}, offline=True)
        page.on("pageerror", lambda err: errors.append(str(err)))
        page.on("console", lambda msg: errors.append(msg.text) if msg.type == "error" else None)
        page.set_content(html.read_text(encoding="utf-8"), wait_until="load")
        page.evaluate("document.fonts.ready")
        page.evaluate("Promise.all([...document.querySelectorAll('main img')].map(img=>img.decode()))")
        for width in (280, 390, 768, 1024, 1280):
            page.set_viewport_size({"width": width, "height": 900})
            for idx in range(len(SCREENS)):
                page.evaluate("go", idx)
                assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1"), (width, idx)
        page.evaluate("go", 0)
        page.locator("#next").click()
        assert page.locator("#progress").inner_text() == f"2 / {len(SCREENS)}"
        page.keyboard.press("ArrowLeft")
        page.locator("article:visible .open").first.click()
        page.wait_for_selector("dialog[open]")
        page.keyboard.press("Escape")
        page.wait_for_selector("dialog", state="hidden")
        page.emulate_media(media="print")
        page.evaluate("document.fonts.ready")
        spill = page.evaluate("""() => [...document.querySelectorAll('article')].flatMap((sheet,i)=>{
          const r=sheet.getBoundingClientRect()
          const boxes=[...sheet.querySelectorAll('.stage,figure,figure img,.note,.lead,h1,h2,.foot')]
          return boxes.filter(e=>{
            const box=e.getBoundingClientRect()
            return box.width<1||box.bottom>r.bottom-15||box.right>r.right-16||box.left<r.left+15
          }).map(e=>[i+1,e.className||e.tagName])
        })""")
        assert not spill, spill
        assert not errors, errors
        page.pdf(
            path=out / "Note-Panda-Review.pdf",
            print_background=True,
            prefer_css_page_size=True,
            tagged=True,
            outline=True,
        )
        browser.close()
    import fitz

    with fitz.open(out / "Note-Panda-Review.pdf") as pdf:
        assert len(pdf) == len(SCREENS)
        for i, page in enumerate(pdf):
            text = "".join(page.get_text().split()).casefold()
            assert "".join(SCREENS[i][1].split()).casefold() in text, (i, text[:65])
            assert len(page.get_image_info()) >= 1 + len(SCREENS[i][-1]), i
    print("Offline controls, responsive layouts, PDF pages and images passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    build(parser.parse_args().out.resolve())
