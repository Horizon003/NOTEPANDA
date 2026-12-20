"""Generate real Office/PDF files using the distributable editor controls."""

from runtime import *


def export_file(p, label, file):
    n = p.evaluate("host.files.length")
    click(p, "Export")
    radios = p.locator('dialog input[type=radio]')
    slides = p.evaluate("pandaConfig.kind==='slides'")
    assert radios.count() == (5 if slides else 2)
    assert radios.first.is_checked() and radios.first.input_value() == "pdf"
    assert p.locator("dialog").get_by_text("PDF is recommended", exact=False).is_visible()
    if file.suffix != ".pdf":
        p.get_by_role("radio", name=label, exact=True).check()
    field = p.locator("dialog .field input")
    field.fill("   ")
    assert p.locator("dialog button.primary").is_disabled()
    field.fill(file.name)
    assert p.evaluate("host.files.length") == n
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
    assert content["name"] == file.stem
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
            export_file(p, "Editable Word (.docx)", OUTPUT / (filename + ".docx"))
        else:
            export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / (filename + ".pptx"))
        export_file(p, "PDF (Recommended)", OUTPUT / (filename + ".pdf"))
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
