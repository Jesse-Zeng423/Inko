import AppKit
import SwiftUI

/// Interface type. System sans with PingFang SC picking up any Chinese.
enum UIType {
    static let heading = Font.system(size: 11, weight: .medium)
    static let control = Font.system(size: 13, weight: .regular)
    static let row = Font.system(size: 13, weight: .regular)
    static let rowStrong = Font.system(size: 13, weight: .medium)
    static let note = Font.system(size: 12, weight: .regular)

    static let headingTracking: CGFloat = 1.6
}
