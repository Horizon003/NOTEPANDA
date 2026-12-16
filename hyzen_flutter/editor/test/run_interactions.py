from interactions import *

cases = {
    "text": text_case,
    "multilingual": multilingual_case,
    "table": table_case,
    "page": page_case,
    "auto": auto_case,
}
cases.update(
    {
        "slide-edit": slide_edit_case,
        "slide-management": slide_management_case,
        "word-objects": word_objects_case,
        "slide-media": slide_media_case,
        "recovery": recovery_case,
        "exit": exit_case,
        "cancel-exit": cancel_exit_case,
    }
)
failed = []
with sync_playwright() as pw:
    browser = browser_for(pw)
    for name in sys.argv[1:] or cases:
        p = start(browser, "slides" if name.startswith("slide") else "word", reduce=True)
        try:
            print("START", name, flush=True)
            cases[name](p)
            assert not p.errors, p.errors
            print("PASS", name, flush=True)
        except Exception as ex:
            failed.append(name)
            traceback.print_exc()
            try:
                show(p)
                shot(p, "failure-" + name)
            except Exception:
                pass
        finally:
            p.close()
    browser.close()
if failed:
    raise AssertionError(failed)
