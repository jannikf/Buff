import SwiftUI

/// Visual tokens in one place, so a later redesign only has to touch this file and the views.
enum Theme {
    static let panelSize = CGSize(width: 580, height: 380)
    static let contentPadding: CGFloat = 16
    static let resultFont = Font.system(size: 14)
    static let originalFont = Font.system(size: 12)
    static let hintFont = Font.system(size: 11)

    static let insertedBackground = Color.green.opacity(0.22)
    static let removedForeground = Color.red.opacity(0.85)
}
