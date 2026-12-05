# Initial task for Claude Code

Copy the text below into Claude Code while its working directory is the root of `Jesse's Pad`.

---

Build the first working version of Jesse's Pad in this directory.

Before editing anything, read `README.md`, `CLAUDE.md`, `PRODUCT_SPEC.md`, and `ACCEPTANCE.md` completely. They are binding. Do not use features from earlier conversations or from your own product brainstorming unless they are explicitly present in those files.

The repository may be empty. If it is, create the smallest native macOS Swift/SwiftUI project that satisfies the specification. Use an AppKit `NSTextView` bridge for the writing editor and person-note editor because Chinese Pinyin IME behavior, undo, selection, long-text performance, and cursor stability are acceptance requirements.

You own both the UI implementation and the technical architecture, but both must remain deliberately minimal:

- one main window
- a hideable Chapters pane
- a dominant center editor
- a hideable People pane with one expandable free-form note at a time
- local UTF-8 Markdown content
- small JSON indexes/state where needed
- no speculative layers or features

The app surface must be true black and monochrome. Derive all styling only from black, white, and white opacity. Use text, empty space, and straight lines. Do not add colors, standard colored selection, visible traffic-light controls, gradients, shadows, glass, cards, pills, filled buttons, decorative icons, or illustrations.

All visible product wording must be short, conversational English. The primary writing language is Simplified Chinese, so treat macOS Pinyin IME composition and Chinese typography as first-class behavior. Provide the exact writing-font, size, line-space, and page-width choices defined in the specification. Do not bundle proprietary Claude or Anthropic fonts.

Implement vertically in small working slices: file model and safety, editor bridge and Chinese-input-safe state flow, main window, Chapters, People, Text settings, restoration, tests, then visual and runtime QA. Build and test after each slice.

Before finishing:

1. run the complete test suite
2. launch the real app
3. capture and inspect all screenshots required by `ACCEPTANCE.md`
4. verify that the app content is monochrome
5. perform the Chinese IME checks that your environment can genuinely perform
6. clearly label any real-device or manual checks you could not perform
7. remove placeholder UI, sample marketing copy, and unused architecture

Finish with a concise report containing exactly these headings:

```text
Verified
Manual checks still needed
Known limitations
Files and commands
```

Do not claim completion based on compilation alone.

