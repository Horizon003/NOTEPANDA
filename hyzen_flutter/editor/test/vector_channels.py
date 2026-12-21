"""Color replacement must be simultaneous and retain editable Office shapes."""
from interactions import *

with sync_playwright() as pw:
    browser = browser_for(pw)
    p = start(browser, "slides", size=(360, 750), reduce=True)
    p.set_default_timeout(6000)
    click(p, "Create with Code")
    click(p, "Advanced")
    svg = ('<svg viewBox="0 0 400 200">'
           '<rect x="0" y="0" width="200" height="200" fill="#115522" stroke="#881133" stroke-width="5"/>'
           '<circle cx="300" cy="100" r="90" fill="#881133"/></svg>')
    item = dict(type="svg", x=350, y=230, width=400, height=200, svg=svg)
    project = dict(format="notepanda", version="1.0", type="presentation", title="Vector",
                   aspectRatio="16:9", slides=[dict(title="Shapes", elements=[item])])
    p.locator(".code-import textarea").fill(json.dumps(project))
    click(p, "Preview")
    click(p, "Make Slides")
    until(p, "host.saved?.data")
    p.locator(".scene .object.shape").first.click()
    before = snap(p)
    tool(p, "Group colors")
    colors = p.locator('dialog input[type="color"]')
    assert colors.count() == 2
    colors.first.fill("#881133")
    colors.last.fill("#115522")
    p.set_viewport_size(dict(width=360, height=335))
    p.wait_for_timeout(200)
    p.screenshot(path=str(OUTPUT / "vector-colors.png"))
    apply(p)
    p.set_viewport_size(dict(width=360, height=750))
    after = snap(p)
    rect, circle = after["slides"][0]["objects"]
    assert rect["fill"] == "#881133" and rect["stroke"] == circle["fill"] == "#115522"
    assert rect["strokeWidth"] == 5
    click(p, "Undo")
    assert snap(p) == before
    click(p, "Redo")
    assert snap(p) == after
    export_file(p, "Editable PowerPoint (.pptx)", OUTPUT / "vector.pptx")
    group = Presentation(OUTPUT / "vector.pptx").slides[0].shapes[0]
    assert len(group.shapes) == 2
    assert str(group.shapes[0].line.color.rgb) == "115522"
    assert not p.errors, p.errors
    print("PASS SVG color swap, compact sheet, undo/redo and native PPTX stroke")
    browser.close()
