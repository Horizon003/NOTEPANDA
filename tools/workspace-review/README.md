# Rebuild the historical Workspace review

This review uses screenshots that were archived in revision `a40a74c`. To reproduce the original PDF, run the renderer in a separate checkout of that revision with Python, Playwright, Chromium and PyMuPDF installed.

```sh
git worktree add --detach ../notepanda-historical-review a40a74c
cd ../notepanda-historical-review
python tools/workspace-review/render.py ../notepanda-review-output
```

The [motion recording](../../docs/design-review/Note-Panda-Motion.mp4) accompanies this historical review.
