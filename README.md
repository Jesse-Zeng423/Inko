# Inko

A quiet, local-first writing app for macOS. Inko keeps chapters in plain Markdown and lets you write in Chinese, English, or both. It requires no account or network connection.

## Download

Download the macOS archive from the [releases page](../../releases). Unzip it and open `Inko.app`. Inko 1.0 is for Apple silicon Macs running macOS 14 or later. The archive is ad hoc signed and has not been notarized.

## Writing and files

- Chapters save automatically as UTF-8 Markdown. The app has English and Simplified Chinese interfaces, six font pairings, twelve themes, and precise type controls.
- Choose Novel or Screenplay per book. Writing Aids collects people, relationships and clickable mentions in either mode. Lightweight Mode hides these tools without deleting notes. Drag chapters or scenes above or below the insertion line to reorder. Compare snapshots in Settings → Storage.
- **File → Export Markdown** exports a chapter or the whole manuscript in chapter order. The export contains titles and prose. Character notes and planning data stay with the book.
- **File → Open Manuscript Library** opens the library folder. Its default location is `~/Documents/Jesse's Pad Library`, including for users upgrading from builds named Jesse’s Pad. Back up the entire folder to preserve books, chapter order, characters and legacy planning notes.

## Build from source

On macOS, install the Xcode command line tools, then run:

```sh
swift test
bash Scripts/build-app.sh release
```

The app is written to `build/Inko.app`. It uses only the macOS SDK and Swift standard library. The bundled typefaces are distributed with their [SIL Open Font Licenses](Sources/JessesPad/Fonts).

For an isolated review build with two sample books, run `INKO_REVIEW=1 bash Scripts/build-app.sh release` and open `build/InkoStudio.app`. Lora, Crimson Pro, Instrument Sans and Work Sans are registered within Inko. Their SIL Open Font License files are in [Fonts](Sources/JessesPad/Fonts).
