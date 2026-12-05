# Binding instructions for Claude Code

You are implementing Jesse's Pad, a private native macOS writing app. Treat this file and `PRODUCT_SPEC.md` as requirements, not inspiration.

## 1. Working method

1. Read `README.md`, this file, `PRODUCT_SPEC.md`, and `ACCEPTANCE.md` completely.
2. Inspect the repository before creating or changing files.
3. If the repository contains no application, create the smallest native macOS project that satisfies the specification.
4. Keep technical architecture small and legible. Prefer a few clear types over layers, frameworks, protocols, services, or abstractions that are not currently needed.
5. Build and test after each meaningful slice.
6. Run all checks in `ACCEPTANCE.md` before reporting completion.
7. Do not expand product scope. If an attractive feature is not specified, leave it out.

Do not wait for approval on ordinary implementation choices that remain inside this specification. Ask only if a missing choice would materially alter the product or require destructive action.

## 2. Technical direction

- Platform: macOS only.
- Implementation: native Swift and SwiftUI.
- Editor: use AppKit `NSTextView`, wrapped for SwiftUI, so Chinese IME marked text, selection, undo, keyboard behavior, and long-document editing are dependable.
- Minimum deployment target: macOS 14 unless an existing project has a newer explicit target.
- One application target and one test target are enough.
- No Electron, web view, embedded browser, JavaScript UI, or cross-platform layer.
- No network access, account system, analytics, telemetry, advertisements, cloud service, or AI integration.
- Store writing locally. Chapter and person-note content must remain readable UTF-8 Markdown. A small JSON file may store order, IDs, names, and the last-opened location.
- Use atomic file replacement and debounced autosave. Never silently discard or overwrite newer content.
- Do not add a database unless a later requirement makes one necessary.

Suggested small boundaries, not mandatory layers:

- app/window state
- book and file model
- local file store
- editor bridge
- a small set of SwiftUI views
- preferences

Avoid generic repositories, dependency-injection containers, coordinators, routers, plugin systems, theme engines, and speculative extension points.

## 3. Absolute visual rules

Ink is the monochrome default. Provide a small set of appearance palettes defined in the existing color tokens. Each palette coordinates the whole window, including selection and insertion point. Preserve contrast for reading and distinguish the current choice with a line.

The UI is built from text, empty space, and straight lines.

Forbidden:

- gradients
- shadows
- blur or glass effects
- textures and background images
- decorative illustrations
- cards or floating panels
- filled buttons
- pill controls
- badges
- chips
- ornamental icons
- large corner radii
- rounded rectangles used as decoration
- animation whose purpose is decoration

Hide the standard red, yellow, and green traffic-light window controls so they do not violate the quiet app surface. Preserve normal window moving, resizing, minimizing through macOS commands, and full-screen behavior.

Use 1-pixel straight rules for pane boundaries. A 2-pixel line is allowed only for keyboard focus or the currently active structural boundary. Hover and selection should be shown through opacity, line weight, underline, or the active palette’s selection colors.

Transitions, where needed, must be a simple opacity change of 120–160 ms. No spring or bounce animation.

## 4. Minimal UI and interaction rules

- The app has one main window.
- On launch, reopen the last book and chapter, put the editor in view, and restore the cursor position. Do not show a dashboard or welcome page when usable writing content exists.
- The center editor is always the primary surface.
- The chapter pane is on the left and can be hidden.
- The sidebar groups Character tree and Ploto under Inko and keeps Settings at the bottom.
- Do not add a permanent bottom bar.
- Do not show word count, sync state, save state, tips, breadcrumbs, metadata, or secondary actions unless the user explicitly asks for them later.
- Autosave requires zero clicks.
- Creating a chapter requires no more than one click from the visible chapter pane.
- Opening or closing Writing aids requires one click or one keyboard shortcut.
- Opening a person's note requires one click in Character tree.
- The editor must not lose focus after autosave.
- Do not use confirmation dialogs for reversible, non-destructive actions.
- Deletion must use one short confirmation sentence and name the item being deleted.
- Prefer visible text actions and keyboard shortcuts over nested menus.
- Do not place an action inside a menu if there is enough room for its short text label at the point of use.

Required shortcuts:

```text
Command-N         New chapter
Command-1         Show or hide Chapters
Command-2         Show or hide Writing aids
Command-Shift-N   New book
Command-,         Open Settings
Command-S         Save now, while autosave remains enabled
```

## 5. Visible language rules

Provide English and Simplified Chinese for app-owned interface text. Language selection only changes UI labels and prompts. Keep the wording short and conversational.

Use these exact labels where the action exists:

```text
Books
Chapters
People
New book
New chapter
New person
Name this book
Name this chapter
Name this person
Notes
Text
Font
Size
Line spacing
Theme
Show chapters
Hide chapters
Show people
Hide people
Rename
Delete
Cancel
Keep
Try again
Choose a folder
Nothing here yet.
```

Do not expose terms such as repository, workspace, entity, metadata, schema, node, record, sync engine, parser, database, model, or configuration in the UI.

Error messages must say what happened and what the user can do, in one or two short sentences. Examples:

```text
This could not be saved. Your text is still open. Try again.
This book could not be opened. Choose it again.
Delete “Mira”? This cannot be undone.
```

Do not use exclamation marks, marketing language, coaching language, or congratulatory messages.

## 6. Chinese writing is a first-class requirement

Support mixed Chinese and English writing in either interface language.

The editor must:

- correctly support macOS Pinyin IME marked-text composition
- keep marked text visible and under the control of the input method until composition is committed
- never move the caret or replace text during composition
- avoid rebuilding or replacing the `NSTextView` attributed string while marked text is active
- preserve Chinese full-width punctuation exactly as entered
- preserve emoji, CJK Extension characters, combining marks, and mixed Chinese/English text
- use UTF-8 without modifying Unicode normalization or line endings during ordinary edits
- group an IME composition into a sensible undo action
- support normal macOS selection, copy, paste, undo, redo, find, and spelling behavior
- wrap Chinese text naturally without inserting spaces
- render Chinese punctuation without clipping at the right edge
- preserve cursor position through autosave and ordinary view updates
- remain responsive with at least 200,000 Chinese characters in one chapter

Autosave must not run in a way that interferes with active IME composition. Saving a stable snapshot in the background is allowed; mutating the editor from a save callback is not.

## 7. Typography requirements

The intended feeling is warm literary typography similar in spirit to Claude and Effie, not a literal brand copy.

Do not bundle, download, or imitate proprietary Claude or Anthropic fonts. Use system fonts and properly licensed open fonts only.

Fixed UI typography:

```text
English UI       SF Pro Text / system sans
Chinese fallback PingFang SC
UI weight        Regular or Medium only
UI size          12–14 pt
```

Offer Source Han Sans CN Regular by default and Source Han Serif CN Regular as the alternate. Both are unmodified, bundled under SIL OFL 1.1, and include harmonized Latin glyphs. Use the SDK font for controls. Align typography settings on a two-column grid and show a mixed Chinese–English specimen.

Provide text controls for exact font sizes from 10 to 48 pt and reset to the 14 pt default. Expose Settings in the sidebar and font size shortcuts under View. Keep the insertion point one point wide and independent of line spacing. Follow AGENTS.md for the project’s size and dependency policy.

Provide line-space choices `Tight`, `Calm`, and `Open`, initially mapping to approximately 1.45, 1.70, and 1.95 line-height. Default to `Calm`.

Keep a single adaptive writing column. Use the editor’s same paragraph attributes for the read-only preview.

Do not expose font file names, fallback chains, numeric leading, or typography jargon in the UI.

## 8. Product scope

Version one contains only:

1. Local books.
2. Chapters inside each book.
3. A plain-text Markdown editor for each chapter.
4. People inside each book.
5. One expandable free-form Markdown note for each person, suitable for descriptions and any other details the writer chooses.
6. Rename and delete for books, chapters, and people.
7. Automatic local saving and restoration of the last open book, chapter, cursor, and pane visibility.
8. The typography choices specified above.
9. The Character tree and Ploto tools specified in PRODUCT_SPEC.md. Lightweight mode hides their entrance and commands without deleting data.

The person note is intentionally free-form. Keep it free of required fields. Store links and groups separately from the note.

Anything not listed above is out of scope. In particular, do not add AI, suggestions, generated text, templates, tags, boards, streaks, statistics, dashboards, collaboration, sync, accounts, attachments, images, comments, version history, or publishing tools.

## 9. Data shape

Keep on-disk content understandable without the app. A compact structure such as the following is acceptable:

```text
Jesse's Pad Library/
  library.json
  books/
    <book-id>/
      book.json
      chapters/
        <chapter-id>.md
      people/
        <person-id>.md
```

Names and ordering may live in JSON. Actual chapter and person-note text lives in Markdown. IDs must be stable and file-safe. Writes must be atomic.

The app may store the chosen library folder and last-opened state in `UserDefaults`; use a security-scoped bookmark if persistent sandbox access requires it.

## 10. Definition of restraint

When choosing between two valid implementations:

- choose the one with fewer visible elements
- choose the one with fewer clicks
- choose the one with fewer architectural layers
- choose the one that leaves the writer's text unchanged
- choose the one that behaves like a normal Mac app
- remove before adding

