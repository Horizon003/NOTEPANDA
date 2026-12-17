# Rebuild the visual review

From the repository root, run the command below with Python, Playwright, Chromium and PyMuPDF installed. The script reads committed screen captures and Outfit fonts, writes a standalone HTML file, checks the layout in Chromium and prints a PDF. Use an output directory outside the source tree.

```sh
python tools/workspace-review/render.py /tmp/note-panda-review
```

The [review PDF](../../docs/design-review/Note-Panda-Review.pdf) and [motion recording](../../docs/design-review/Note-Panda-Motion.mp4) are available directly in the repository.
