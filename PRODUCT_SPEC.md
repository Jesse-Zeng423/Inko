# Inko — Product and UI specification

Status: frozen for the first implementation.

## 1. Purpose

Inko is a personal macOS app for writing Chinese novels. It is not a general notes app and not a complete novel-planning suite.

The app should disappear while the writer is typing.

## 2. Design character

Five words define the product:

```text
restrained
quiet
literary
direct
empty
```

The visual reference is the typographic warmth and calm of Claude and Effie, reduced to a restrained system of coordinated palettes. This is a feeling reference only. Do not reproduce either product's layout, branding, assets, or proprietary fonts.

## 3. Main window

The left sidebar holds the current book name, chapter list, Inko section, and Settings at the bottom. Inko groups Character tree and Ploto. The right side is dedicated to the current page.

### 3.1 Top line

Use one restrained top line only if necessary for pane toggles and the current book name. It must not resemble a conventional crowded toolbar.

Allowed visible items:

```text
Chapters        <current book name>        People
```

Use text, spacing, and one bottom rule. Do not add icon-only actions.

### 3.2 Chapter pane

The chapter pane contains:

```text
CHAPTERS
────────────────
Chapter 1
Chapter 2
Chapter 3

New chapter
```

Rules:

- The active chapter uses stronger text and a short left or bottom line.
- Inactive chapters use secondary text.
- `New chapter` is a text action, not a filled button.
- Rename and Delete are available from the smallest reasonable contextual menu or standard Mac menu commands.
- Dragging to reorder chapters is allowed if it can be implemented without adding visible controls.
- Do not display dates, excerpts, word counts, icons, badges, or progress.

### 3.3 Editor

The editor contains only:

- an optional editable chapter title
- a thin line beneath the title
- the chapter body

The writing column is horizontally centered when space allows. Use the selected page-width preference. Provide generous vertical space above the first line.

Markdown remains visibly plain text in version one. Do not add a preview pane or colorful syntax highlighting. Native bold and italic display may be considered only if it does not mutate source text, interfere with Chinese IME, add color, or complicate the editor architecture. Plain text is the safe default.

The body has no visible border.

### 3.4 Writing aids

The sidebar opens each tool directly for the current book. Character tree keeps each person’s name and free-form Markdown notes. A named relationship links two existing characters. A named group contains at least two existing characters. Members can be selected from the saved cast.

Ploto is a single list of chapter notes. A note can record plans or events for a current or future chapter and be flagged for review. Existing event text is folded into the associated chapter note.


## 4. Books

The app can contain more than one book, but switching books must remain secondary to writing.

- Reopen the last book on launch.
- `Command-Shift-N` creates a new book.
- The current book name in the top line may open a simple list of books.
- The list contains book names plus `New book`.
- Do not show cover art, summaries, cards, recent activity, progress, or statistics.
- Creating a book asks only for its name.

## 5. Empty states

Use no illustration and no tutorial.

For an empty new book:

```text
Nothing here yet.
New chapter
```

For an empty chapter:

```text
```

For no people:

```text
Nothing here yet.
New person
```

An empty writing surface shows only the insertion point.

## 6. Settings

Open Settings from the bottom of the sidebar. Group controls by Typography, Appearance, and Interface. Allow direct entry for size (10–48 pt) and line spacing (110–240%); retain the three spacing presets. Eight palettes share one canvas across the entire window and include selection and cursor colors. Use small swatches with names. The default is Ink. The writing column has a fixed maximum width and adapts to available space.

Show a full paragraph of mixed Chinese and English in a read-only preview using the editor’s real TextKit spacing. Offer compact EN / 中文 buttons, persist the chosen interface language, and leave writing and stored document names as entered.

Open Settings from the sidebar or ⌘,. Use ⌘=, ⌘−, and ⌘0 for size adjustments directly in the editor. The caret follows the laid-out baseline and stays one point wide.

Changes apply immediately and persist globally. Version one does not need per-book typography.

## 7. Focus and attention

- Opening the app returns directly to the last cursor position.
- Typing must never reveal controls or animations.
- Moving the pointer may reveal quiet secondary actions if required, but the layout must not shift.
- Writing aids and the chapter pane never open automatically while typing.
- No notification, encouragement, daily target, or modal interrupts writing.
- Errors appear only when an action failed or data is at risk.

## 8. Accessibility and normal Mac behavior

Minimal appearance does not remove accessibility.

- Every action must have an accessibility label.
- Full keyboard navigation must work.
- Respect reduced motion.
- Support VoiceOver names even when the visible control is only text.
- Preserve standard menu commands for undo, redo, cut, copy, paste, select all, find, save, minimize, zoom, and full screen.
- Window resizing must not cover text or make controls overlap.

## 9. Product exclusions

If a feature is not required in this file, do not include it in the first implementation.

Keep writing aids limited to the character tree and Ploto. In Settings, Lightweight mode hides the Inko section and its commands while preserving per-book data. The question-mark button explains both tools and what the switch does.


The File menu offers Markdown export for the current chapter or the whole ordered manuscript and a shortcut to open the local library. Export omits internal notes and leaves the source files in place.
