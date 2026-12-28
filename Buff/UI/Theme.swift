import AppKit
import SwiftUI

/// Visual tokens for the panel design (Claude Design, Dec 2026). Light and dark variants side by side.
enum Theme {
    // MARK: Panel geometry

    static let panelSize = CGSize(width: 600, height: 380)
    static let panelSizeLong = CGSize(width: 600, height: 520)
    static let panelSizeCompact = CGSize(width: 440, height: 168)
    static let panelSizeError = CGSize(width: 440, height: 236)
    static let panelSizeMessage = CGSize(width: 400, height: 224)
    /// Below this width the header collapses scope labels to icons and drops the "Tone" label.
    static let compactHeaderWidth: CGFloat = 520

    static let panelRadius: CGFloat = 20
    static let controlRadius: CGFloat = 12
    static let segmentRadius: CGFloat = 9
    static let keycapRadius: CGFloat = 5
    static let buttonRadius: CGFloat = 8
    static let contentPadding: CGFloat = 18

    // MARK: Type

    static let resultFont = Font.system(size: 15)
    static let resultLineSpacing: CGFloat = 5
    static let controlFont = Font.system(size: 13, weight: .medium)
    static let controlFontSelected = Font.system(size: 13, weight: .semibold)
    static let captionFont = Font.system(size: 11.5)
    static let footerFont = Font.system(size: 12)
    static let keycapFont = Font.system(size: 11, weight: .semibold)
    static let sectionLabelFont = Font.system(size: 10.5, weight: .bold)

    // MARK: Colour

    static let accent = dynamic(light: 0x5B4FE0, dark: 0xA39BFF)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x1B1A24)
    static let panelBackground = dynamic(light: 0xF6F6F8, dark: 0x2A2A2E)
    static let panelBorder = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.10, darkAlpha: 0.12)
    static let divider = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.08, darkAlpha: 0.08)
    static let controlTrack = dynamic(light: 0xE8E8ED, dark: 0x36363B)
    static let selectedSegment = dynamic(light: 0xFFFFFF, dark: 0x48484F)
    static let keycap = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.11)
    static let disabledFill = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.05, darkAlpha: 0.06)

    static let insertedBackground = dynamic(light: 0x34C759, dark: 0x34C759, lightAlpha: 0.18, darkAlpha: 0.22)
    static let insertedForeground = dynamic(light: 0x1B6B33, dark: 0x8FE3A8)
    static let removedForeground = dynamic(light: 0xC0392B, dark: 0xFF8A80)
    static let afterLabel = dynamic(light: 0x1F9D4A, dark: 0x8FE3A8)
    static let warning = dynamic(light: 0xB76E00, dark: 0xFFB340)

    private static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: isDark ? darkAlpha : lightAlpha)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
