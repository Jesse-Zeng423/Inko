import AppKit
import Foundation

// Fails when a pixel in a screenshot carries a hue. Antialiasing is allowed a
// small tolerance; anything wider than that is colour and should not be there.
let tolerance = 6
var arguments = Array(CommandLine.arguments.dropFirst())
var failed = false

for path in arguments {
    guard let image = NSImage(contentsOfFile: path),
          let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff) else {
        print("could not read \(path)")
        failed = true
        continue
    }
    var worst = 0
    var worstAt = (0, 0)
    var coloured = 0
    for y in 0..<rep.pixelsHigh {
        for x in 0..<rep.pixelsWide {
            guard let colour = rep.colorAt(x: x, y: y) else { continue }
            let r = Int((colour.redComponent * 255).rounded())
            let g = Int((colour.greenComponent * 255).rounded())
            let b = Int((colour.blueComponent * 255).rounded())
            let spread = max(r, g, b) - min(r, g, b)
            if spread > worst { worst = spread; worstAt = (x, y) }
            if spread > tolerance { coloured += 1 }
        }
    }
    let name = (path as NSString).lastPathComponent
    if coloured > 0 {
        print("COLOUR \(name): \(coloured) pixels, widest spread \(worst) at \(worstAt.0),\(worstAt.1)")
        failed = true
    } else {
        print("grey   \(name): \(rep.pixelsWide)x\(rep.pixelsHigh), widest spread \(worst)")
    }
}

exit(failed ? 1 : 0)
