"""Narrative and capture paths for the review. All screenshots are unmodified."""

CAPTURES = "Flutter widget captures   /   sample files"
BASELINE = "Earlier build  3f885af    •    New Flutter captures    /    sample data"
EDITOR = "Offline editor in Chromium   /   mobile viewport with a test storage bridge"


def compare(key, title, copy, note):
    before = "office" if key == "workspace" else key
    return (
        "Workspace" if key == "workspace" else "Navigation",
        title,
        copy,
        note,
        BASELINE,
        [
            (f"before/{before}", "Before"),
            (f"{key}-light", "Updated · light"),
            (f"{key}-dark", "Updated · dark"),
        ],
    )


def group(section, title, copy, note, *pairs):
    editor = section in ["Word", "PowerPoint"]
    prefix = "editor/" if editor else ""
    return (
        section,
        title,
        copy,
        note,
        EDITOR if editor else CAPTURES,
        [(prefix + name, caption) for name, caption in pairs],
    )


SCREENS = [
    compare(
        "workspace",
        "Your Workspace",
        "The file list starts higher on the page. A single curved control puts scanning, PDF tools and new documents within reach.",
        "The centre plus opens the scanner. The separate floating dock switches sections.",
    ),
    group(
        "Workspace",
        "Three ways to start",
        "Tools opens the document operations list. The plus takes you straight to scanning. Files starts a Word document or a presentation.",
        "The two side buttons follow the circle. Each has its own curved touch area.",
        ("tools-light", "Left · Tools"),
        ("scan-light", "Centre · Scan review"),
        ("files-light", "Right · Files"),
    ),
    group(
        "Workspace",
        "Find a file",
        "Search by name or filter the collection. Projects shows editable work, with a first-page preview and a page or slide count.",
        "Star a file to keep it within reach. Use its menu to rename, duplicate, share or remove it.",
        ("workspace-empty-light", "Empty workspace"),
        ("projects-light", "Editable projects"),
        ("projects-dark", "Projects · dark"),
    ),
    group(
        "Workspace",
        "Choose the source",
        "Choose an operation first. The Workspace picker only shows compatible files. A phone selection is copied into Workspace and verified before the tool opens.",
        "Saved originals stay available. Processing creates a separate result.",
        ("sources-light", "File source"),
        ("select-pdf-light", "Compatible files"),
        ("select-pdf-dark", "Picker · dark"),
    ),
    group(
        "Workspace",
        "Room to focus",
        "A panel expands from the button you pressed. The background softens and the close control stays at the top while the list scrolls.",
        "Reduced motion skips the expansion and background blur.",
        ("workspace-empty-dark", "Workspace · dark"),
        ("tools-dark", "Tools · dark"),
        ("files-dark", "Files · dark"),
    ),
    group(
        "Scanning",
        "Straighten the page",
        "Adjust the four corners before applying the perspective correction. The page preview makes it easier to spot a cut-off line or a tilted edge.",
        "The scanner views use a local page fixture. A camera and permission prompts still need device testing.",
        ("scan-dark", "Page review"),
        ("corners-light", "Manual corners"),
        ("corners-dark", "Corners · dark"),
    ),
    group(
        "Scanning",
        "Make the text legible",
        "Choose a colour treatment and tune brightness or contrast. Check the page before exporting a named PDF to Workspace.",
        "Retake, rotate, reorder or remove a page before saving.",
        ("filters-light", "Adjustments"),
        ("filters-dark", "Adjustments · dark"),
    ),
    group(
        "PDF tools",
        "Choose the right pages",
        "Select pages or type a range to split a PDF. For a merge, set the file order before generating the combined copy.",
        "The saved output is checked for a readable page count.",
        ("split-light", "Split pages"),
        ("merge-light", "Merge files"),
        ("organize-light", "Organize pages"),
    ),
    group(
        "PDF tools",
        "Review the order",
        "Page thumbnails give you a second check before saving. Drag to reorder or use the individual page controls.",
        "The same actions stay available in the dark theme.",
        ("split-dark", "Split · dark"),
        ("merge-dark", "Merge · dark"),
        ("organize-dark", "Organize · dark"),
    ),
    group(
        "PDF tools",
        "Set a crop",
        "Adjust the visible page bounds and check the result against the page content. The original source stays in Workspace.",
        "Cropping changes what is visible. It is unsuitable for removing sensitive information.",
        ("crop-light", "Crop pages"),
        ("crop-dark", "Crop · dark"),
    ),
    group(
        "PDF tools",
        "Mark up a page",
        "Highlight a passage, draw, add a note or place a shape. Select an existing mark to move or remove it, then undo if needed.",
        "Save the editable marks separately or export an annotated PDF copy.",
        ("annotate-light", "Highlighter"),
        ("annotate-dark", "Highlighter · dark"),
        ("sources-dark", "Source menu · dark"),
    ),
    group(
        "Word",
        "Choose a document",
        "Start with an empty page or choose one of twelve designs. Inspect the preview and name your project before editing.",
        "Each template contains editable document content. The preview comes from the same model.",
        ("word-gallery-light", "Document gallery"),
        ("word-preview", "Professional CV"),
        ("word-gallery-dark", "Gallery · dark"),
    ),
    group(
        "Word",
        "Write and format",
        "The document keeps flowing as you type. Headings and paragraphs have real styles, and tables stay editable.",
        "Use the bottom controls for formatting. Undo, redo, save status and export stay at the top.",
        ("word-canvas-light", "Academic report"),
        ("word-format-light", "Format"),
        ("word-styles", "Text styles"),
    ),
    group(
        "Word",
        "Place an image",
        "Select a picture to reveal its boundary and handles. Use Move to change the position without typing. A crop preview shows how much of the original will remain.",
        "The cross removes just the selected element. Undo brings it back.",
        ("word-image", "Image tools"),
        ("word-move", "Move mode"),
        ("word-crop", "Crop preview"),
    ),
    group(
        "Word",
        "Save an editable copy",
        "Keep the project in Workspace. Export an editable DOCX for further changes or a PDF for reading and sharing.",
        "Dark mode applies to the controls. The printed page keeps the colours you chose.",
        ("word-canvas-dark", "Report · dark"),
        ("word-format-dark", "Format · dark"),
        ("word-export", "Export options"),
    ),
    group(
        "PowerPoint",
        "Choose a slide layout",
        "Each of the eleven presentation designs has ten coordinated slides. Step through the layouts or start with a blank deck.",
        "Text boxes, images, tables and chart data remain editable in supported layouts.",
        ("slides-gallery-light", "Presentation gallery"),
        ("slides-preview", "Layout preview"),
        ("slides-gallery-dark", "Gallery · dark"),
    ),
    group(
        "PowerPoint",
        "Build a sequence",
        "Use the thumbnail strip to move between slides. Duplicate, reorder or change layouts and add speaker notes for playback.",
        "Fit and zoom change your view while the slide keeps its aspect ratio.",
        ("slides-canvas-light", "Study Desk"),
        ("slides-canvas-dark", "Slides · dark"),
        ("slides-layout", "Change layout"),
    ),
    group(
        "PowerPoint",
        "Move with precision",
        "Drag the move handle or switch to Move mode for small adjustments. The attached cross and resize handles belong to the selected image.",
        "The exported slide excludes all editing guides. Choose editable PPTX or a PDF copy.",
        ("slides-image", "Selected picture"),
        ("slides-move", "Move mode"),
        ("slides-export", "Export options"),
    ),
    compare(
        "search",
        "Browse categories",
        "A ring-bound notebook and an open book with a bookmark identify Notes and Special Books. Their size, stroke and colours follow the existing category set.",
        "MCQs and Past Papers keep their existing icons. The search field and category routes stay in place.",
    ),
    compare(
        "home",
        "Home",
        "The familiar study goal and shortcuts stay in place. Only the selected tab displays a name in the dock.",
        "The application reserves space at the end of the scroll view so the final controls remain reachable.",
    ),
    compare(
        "study",
        "Study",
        "The active capsule moves with the current destination. Long labels have compact alternatives when space is limited.",
        "These sample accounts have different libraries and activity. The comparison focuses on navigation.",
    ),
    compare(
        "shop",
        "Shop",
        "The original Shop destination still follows the app setting. Hiding it redistributes space and keeps the selected route intact.",
        "Keyboard focus stays on Downloads when Shop is removed from the row.",
    ),
    compare(
        "downloads",
        "Downloads",
        "The last tab keeps a full accessible name, even when the visual label needs to shorten. Dark mode uses the same layout and hit targets.",
        "The examples use sample download histories. Existing reading and download actions remain available.",
    ),
    group(
        "Adaptivity",
        "Small screens",
        "At 280 logical pixels with doubled text, file rows stack and the control labels move below their icons. The dock can keep only icons when labels do not fit.",
        "The full destination name remains available to assistive technology.",
        ("workspace-narrow", "280 px · 2× text"),
        ("workspace-light", "390 px · standard text"),
    ),
    group(
        "Adaptivity",
        "Rotate or expand",
        "On a wide screen, the search field sits next to the file count. The curved control and the dock keep their proportions.",
        "These are layout captures. Physical keyboard, camera, safe areas and TalkBack still need a real Android run.",
        ("workspace-tablet", "Tablet · portrait"),
        ("workspace-landscape", "Phone · landscape"),
    ),
]
