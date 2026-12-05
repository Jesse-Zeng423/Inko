# Jesse's Pad — Acceptance checklist

Claude Code must complete and report these checks. A build is not complete merely because it compiles.

## 1. Build and tests

- [ ] The macOS app builds from a clean checkout using a documented command.
- [ ] Automated tests cover loading, atomic saving, chapter creation, person-note creation, rename, deletion, and restoration of last-opened state.
- [ ] No test requires network access.
- [ ] No unrelated warnings are introduced.

## 2. Frozen scope

- [ ] The app contains books, chapters, chapter editing, Character tree, Ploto, local autosave, and Settings.
- [ ] No AI, account, network, sync, analytics, statistics, dashboard, template, tag, attachment, or publishing feature is present.
- [ ] Person notes are free-form and have no required profile fields.

## 3. Visual audit

Capture screenshots of:

1. editor only
2. editor with Chapters visible
3. Character tree with a selected person, plus Ploto with a saved chapter note
4. Text settings
5. a narrow but usable window

For the app content area in every screenshot:

- [ ] The default Ink background is true black. Each alternate palette carries through the editor and panels.
- [ ] Palette text, selection, and insertion point are readable against their backgrounds.
- [ ] Standard colored traffic-light controls are hidden from the app surface.
- [ ] There are no gradients, shadows, glass effects, filled buttons, pills, cards, badges, decorative icons, or illustrations.
- [ ] Pane boundaries are straight, thin lines.
- [ ] The editor visually dominates every writing view.
- [ ] No text is clipped, overlapped, or too close to a window edge.
- [ ] Resizing the window does not create overflow or layout jumps.

Where possible, add a simple screenshot check that samples the default Ink app content and fails when a pixel has unequal red, green, and blue channels beyond a small antialiasing tolerance.

## 4. Click and content audit

- [ ] Launch with existing content requires zero clicks before typing.
- [ ] Creating a chapter takes one click when Chapters is visible.
- [ ] Showing or hiding Chapters takes one click or `Command-1`.
- [ ] Showing or hiding Writing aids takes one click or `Command-2`.
- [ ] Opening a person's note takes one click after Character tree is visible.
- [ ] Autosave takes zero clicks and never steals editor focus.
- [ ] No screen shows a dashboard, tutorial, tip, activity feed, permanent status bar, or unnecessary metadata.
- [ ] Each visible action uses short wording in the selected interface language.

## 5. Typography audit

- [ ] UI uses the macOS system sans with PingFang SC fallback.
- [ ] Typography offers Source Han Sans and Source Han Serif, each with a mixed-script preview.
- [ ] Both bundled Source Han fonts resolve and cover mixed Chinese and English.
- [ ] Settings offer size, line spacing, theme, and interface language choices.
- [ ] The live preview contains both Chinese and English.
- [ ] Chinese glyphs and punctuation have no clipping or visibly incorrect fallback.
- [ ] No proprietary Claude or Anthropic font is bundled.

- [ ] Lightweight mode hides the Inko section and related menu actions without changing saved writing aids.
- [ ] A pending chapter edit survives opening and closing Writing aids.

## 6. Chinese input manual test

Perform the following in the built app with the macOS Pinyin input method:

- [ ] Type `我希望在这里安静地写作。`
- [ ] During composition, confirm marked text remains visible and the caret does not jump.
- [ ] Convert a multi-candidate phrase and choose a non-first candidate.
- [ ] Type mixed text: `林默 opened the door，然后停了下来。`
- [ ] Type punctuation: `“你来了？”她问。`
- [ ] Type a rare character, emoji, and a multiline paragraph.
- [ ] Undo once after a completed Chinese composition and confirm the composition is undone sensibly.
- [ ] Save, quit, reopen, and confirm content, cursor position, and selected font settings remain correct.
- [ ] Leave the app idle through several autosaves while composing and confirm composition is not committed, lost, duplicated, or moved.
- [ ] Paste at least 200,000 Chinese characters and confirm typing, scrolling, saving, and reopening remain usable.

If automated UI control cannot operate the installed Chinese input method reliably, mark these as manual runtime checks and state that limitation plainly. Do not claim they passed based only on unit tests.

## 7. Data safety audit

- [ ] Chapter bodies are readable UTF-8 Markdown files on disk.
- [ ] Person notes are readable UTF-8 Markdown files on disk.
- [ ] A failed save leaves the editor content visible and reports a short actionable error.
- [ ] Writes are atomic.
- [ ] Ordinary saving does not rewrite unrelated chapter or person files.
- [ ] Force-quitting after a completed autosave does not lose that saved text.
- [ ] External newer content is not silently overwritten.

## 8. Final report

Report separately:

```text
Verified
Manual checks still needed
Known limitations
Files and commands
```

Do not describe unperformed manual checks as verified.

