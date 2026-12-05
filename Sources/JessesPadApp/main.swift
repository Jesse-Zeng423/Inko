import AppKit
import JessesPad

let app = NSApplication.shared
let delegate = PadDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
