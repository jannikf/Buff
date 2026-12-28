import AppKit
import SwiftUI

/// Shared colors and typography for the rewrite panel and settings.
enum Theme {
    // MARK: Panel geometry

    static let panelSize = CGSize(width: 640, height: 380)
    static let panelSizeLong = CGSize(width: 640, height: 520)
    static let panelSizeCompact = CGSize(width: 464, height: 188)
    static let panelSizeError = CGSize(width: 464, height: 276)
    static let panelSizeMessage = CGSize(width: 420, height: 244)
    /// Below this width the header collapses scope labels to icons and drops the "Tone" label.
    static let compactHeaderWidth: CGFloat = 590

    static let panelRadius: CGFloat = 20
    static let controlRadius: CGFloat = 12
    static let segmentRadius: CGFloat = 9
    static let keycapRadius: CGFloat = 5
    static let buttonRadius: CGFloat = 8
    static let contentPadding: CGFloat = 20

    // MARK: Type

    static let resultFont = Font.system(size: 16)
    static let resultLineSpacing: CGFloat = 5
    static let controlFont = Font.system(size: 13, weight: .medium)
    static let controlFontSelected = Font.system(size: 13, weight: .semibold)
    static let captionFont = Font.system(size: 11.5)
    static let footerFont = Font.system(size: 12)
    static let keycapFont = Font.system(size: 11, weight: .semibold)
    static let sectionLabelFont = Font.system(size: 10.5, weight: .bold)

    // MARK: Colour

    static let accent = dynamic(light: 0x234AE5, dark: 0x99B6FF)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x1B1A24)
    static let panelBackground = dynamic(light: 0xF2F5FC, dark: 0x1C202B)
    static let panelBorder = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.10, darkAlpha: 0.12)
    static let divider = dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.08, darkAlpha: 0.08)
    static let controlTrack = dynamic(light: 0xE5EAF6, dark: 0x292F40)
    static let selectedSegment = dynamic(light: 0xFFFFFF, dark: 0x252B38)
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

struct BuffMark: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
