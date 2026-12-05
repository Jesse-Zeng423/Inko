# Inko

A quiet, local-first writing app for macOS. Inko keeps chapters in plain Markdown and lets you write in Chinese, English, or both. It requires no account or network connection.

## Download

Download the macOS archive from the [releases page](../../releases). Unzip it and open `Inko.app`. This beta build is for Apple silicon Macs running macOS 14 or later. The archive is ad hoc signed and has not been notarized.

## Writing and files

- Chapters save automatically as UTF-8 Markdown. The app has English and Simplified Chinese interfaces, two typefaces, eight themes, and precise type controls.
- The Inko sidebar group contains the Character Tree and Ploto chapter notes. Lightweight Mode hides the group without removing its contents.
- **File → Export Markdown** exports a chapter or the whole manuscript in chapter order. The export contains titles and prose. Character notes and planning data stay with the book.
- **File → Open Manuscript Library** opens the library folder. Its default location is `~/Documents/Jesse's Pad Library`, including for users upgrading from builds named Jesse’s Pad. Back up the entire folder to preserve books, chapter order, characters and Ploto notes.

## Build from source

On macOS, install the Xcode command line tools, then run:

```sh
swift test
bash Scripts/build-app.sh release
```

The app is written to `build/Inko.app`. It uses only the macOS SDK and Swift standard library. Adobe Source Han Sans CN and Source Han Serif CN are distributed under the [SIL Open Font License](Sources/JessesPad/Fonts/OFL.txt).
