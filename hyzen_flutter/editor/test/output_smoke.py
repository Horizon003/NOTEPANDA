"""Generate real Office/PDF files using the distributable editor controls."""

from runtime import *


def export_file(p, label, file):
    n = p.evaluate("host.files.length")
    click(p, "Export")
    if file.suffix in (".docx", ".pptx"):
        click(p, "More formats")
    click(p, label)
    if file.suffix in (".doc", ".ppt"):
        click(p, "Continue with text only" if file.suffix == ".doc" else "Export presentation")
    p.locator("dialog input").fill(file.stem)
    p.locator("dialog button.primary").click()
    until(
        p,
        "n=>host.files.length>n||(!document.querySelector('#notice').hidden&&document.querySelector('#notice').classList.contains('error'))",
        arg=n,
        timeout=100000,
    )
    if p.evaluate("host.files.length") <= n:
        raise AssertionError(p.locator("#notice").text_content())
    p.wait_for_selector("text=Saved to Workspace")
    content = p.evaluate("host.files.at(-1)")
    assert content["extension"] == file.suffix[1:], content["extension"]
    file.write_bytes(base64.b64decode(content["data"]))
    click(p, "Done")
    print(file, file.stat().st_size, content["pages"], flush=True)


def main(kind, name, filename):
    p = start(browser, kind)
    try:
        create(p, name)
        p.wait_for_timeout(1500)
        show(p)
        if kind == "word":
            export_file(p, "Word document (.docx)", OUTPUT / (filename + ".docx"))
        else:
            export_file(p, "PowerPoint presentation (.pptx)", OUTPUT / (filename + ".pptx"))
        export_file(p, "PDF (.pdf)", OUTPUT / (filename + ".pdf"))
        until(p, "host.previews.length>0", timeout=8000)
        (OUTPUT / (filename + "-preview.png")).write_bytes(
            base64.b64decode(p.evaluate("host.previews.at(-1)"))
        )
        print("Calls", p.evaluate("host.calls"), flush=True)
        assert not p.errors, p.errors
    except Exception as e:
        shot(p, filename + "-failure")
        show(p)
        raise
    finally:
        p.close()


if __name__ == "__main__":
    import sys

    with sync_playwright() as pw:
        browser = browser_for(pw)
        if "word" in sys.argv or len(sys.argv) < 2:
            main("word", "Academic Report", "report")
            main("word", "Project Proposal", "proposal")
        if "slides" in sys.argv or len(sys.argv) < 2:
            main("slides", "Startup Pitch Deck", "startup")
        browser.close()
