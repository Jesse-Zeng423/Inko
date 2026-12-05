# Keep Inko lightweight

Use Swift, AppKit, and SwiftUI from the macOS SDK. The package has no external dependencies. Add a dependency, bundled asset, or runtime process only when a requested feature needs it and the existing code and SDK cannot reasonably provide it.

Keep one app, the existing Swift targets, and local Markdown storage. Prefer small changes to current types. Keep compiler caches, packaged apps, and local writing data outside version control. Review source size, built app size, and dependencies when a change could materially increase them. Run `swift test` for code changes.
