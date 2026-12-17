"""Runtime adapter for the offline HTML assets. No native code is mocked in production."""

from __future__ import annotations

import base64
import json
import os
import time
from pathlib import Path
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
ASSETS = Path(os.environ.get("PANDA_EDITOR", ROOT.parent / "assets" / "editor")).resolve()
OUTPUT = Path(os.environ.get("PANDA_OUTPUT", "/tmp/panda-editor-results"))
OUTPUT.mkdir(parents=True, exist_ok=True)

BRIDGE = r"""
window.host={calls:[],saved:null,files:[],image:null,previews:[],clipboard:'',error:null}
window.PandaBridge={postMessage(raw){
  if(raw.startsWith('P1:')){
    const header=/^P1:(\d+):(\d+):(\d+):/.exec(raw)
    const [,seq,start,total]=header
    if(+start===0){host.parts='';host.transfer=seq}
    if(host.transfer!==seq||host.parts.length!==+start)throw Error('Non-contiguous transfer')
    host.parts+=raw.slice(header[0].length)
    if(host.parts.length<+total)return
    if(host.parts.length!==+total)throw Error('Invalid transfer')
    raw=host.parts
    host.parts=''
  }
  const {type,id,...body}=JSON.parse(raw)
  host.calls.push(type)
  const result=host.error===type?null:((type)=>{
    switch(type){
      case 'ready':return pandaConfig
      case 'save':host.saved=body;return {title:body.title}
      case 'export':host.files.push(body);return body.name+'.'+body.extension
      case 'preview':host.previews.push(body.data);return true
      case 'image':return host.image
      case 'copy':host.clipboard=body.text;return true
      case 'paste':return host.clipboard
      case 'exit':case 'share':case 'device':return true
      default:throw Error('Unhandled request '+type)
    }
  })(type)
  const error=host.error===type?'Injected storage failure':null
  if(type==='image' && result && !error) {
    const [meta,bytes]=result.split(',')
    const mime=meta.split('/')[1].split(';')[0]
    for(let i=0;i<bytes.length;i+=256) pandaImage(id,mime,bytes.slice(i,i+256),i===0,i+256>=bytes.length)
    return
  }
  setTimeout(()=>pandaReceive({id,error,result}),5)
}}
"""


def until(p, expression, arg=None, timeout=30000):
    # Poll via the automation protocol. CSP deliberately disallows eval in
    # page scripts, including the harness's own requestAnimationFrame loops.
    limit = time.monotonic() + timeout / 1000
    while time.monotonic() < limit:
        if p.evaluate(expression, arg):
            return
        p.wait_for_timeout(80)
    raise AssertionError("Timed out waiting for " + expression)


def start(browser, kind="word", size=(390, 844), dark=False, reduce=False, scale=1, data=None):
    page = browser.new_page(
        viewport={"width": size[0], "height": size[1]},
        device_scale_factor=1,
        has_touch=True,
        is_mobile=True,
        offline=True,
    )
    page.set_default_timeout(30000)
    page.errors = []

    def issue(msg):
        page.errors.append(str(msg))
        print("RUNTIME", str(msg)[:300], flush=True)

    page.on("pageerror", issue)
    page.on("console", lambda msg: issue(msg.text) if msg.type == "error" else None)
    page.on(
        "request",
        lambda req: (
            issue("External resource " + req.url[:50])
            if req.url.startswith("http") and not req.url.startswith("http://127.0.0.1/")
            else None
        ),
    )
    config = dict(kind=kind, scale=scale, reduce=reduce, dark=dark, title="Test project", data=data)
    page.add_init_script("window.pandaConfig=" + json.dumps(config) + ";" + BRIDGE)

    def serve(route):
        path = ASSETS / route.request.url.split("/")[-1]
        if path.is_file() and path.suffix in {".js", ".html", ".css"}:
            route.fulfill(path=path)
        else:
            route.abort()

    page.route("http://127.0.0.1/**", serve)
    url = (
        (ASSETS / "index.html").as_uri()
        if os.getenv("PANDA_FILE_URI") == "1"
        else "http://127.0.0.1/index.html"
    )
    page.goto(url, wait_until="load")
    page.wait_for_selector(".gallery,.viewport")
    return page


def click(p, name):
    p.get_by_role("button", name=name, exact=True).first.click()


def shot(p, name):
    p.evaluate("document.fonts.ready")
    p.wait_for_timeout(320)
    p.screenshot(path=str(OUTPUT / (name + ".png")))


def create(p, name, filename="Patient education"):
    click(p, name)
    if not name.startswith("Blank"):
        click(p, "Use template")
    p.locator("dialog input").first.fill(filename)
    click(p, "Create")
    p.wait_for_selector(".viewport")
    until(p, "host.saved && document.querySelector('#busy').hidden")
    p.wait_for_timeout(380)


def show(p):
    print(
        p.evaluate("""() => ({text:document.querySelector('#app').innerText.substring(0,100),calls:host.calls.slice(-12),
     pages:document.querySelectorAll('#app .rm-page-break').length,
     size:[...document.querySelectorAll('.viewport,.surface-area,.tiptap,.rm-page-break,.rm-pagination-gap,.context')].slice(0,12).map(
        n=>[n.className,n.offsetWidth,n.offsetHeight,n.offsetTop,n.scrollHeight]),
     notice:document.getElementById('notice').innerText})"""),
        flush=True,
    )


def browser_for(pw):
    return pw.chromium.launch(
        executable_path=os.getenv("CHROMIUM", "/usr/bin/chromium"),
        args=["--no-sandbox", "--disable-dev-shm-usage"],
    )


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = browser_for(pw)
        for kind, name in [("word", "Professional CV"), ("slides", "Startup Pitch Deck")]:
            page = start(browser, kind)
            try:
                shot(page, kind + "-gallery")
                create(page, name)
                shot(page, kind + "-editor")
                click(page, "Format" if kind == "word" else "Slides")
                shot(page, kind + "-toolbar")
                show(page)
            except Exception as err:
                show(page)
                shot(page, kind + "-failure")
                raise
            page.close()
        browser.close()
