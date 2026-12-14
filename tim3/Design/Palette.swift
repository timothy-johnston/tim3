import AppKit
import SwiftUI

enum Palette {
    static let canvas = dynamic(light: 0xFAFBFC, dark: 0x1E2229)
    static let sidebar = dynamic(light: 0xF1F3F6, dark: 0x191C22)
    static let divider = dynamic(light: 0xE1E4E9, dark: 0x2C313A)
    static let textPrimary = dynamic(light: 0x1F2328, dark: 0xD6DBE2)
    static let textSecondary = dynamic(light: 0x5A6370, dark: 0x8E97A5)
    static let textTertiary = dynamic(light: 0x8B939E, dark: 0x606977)
    static let rowSelected = dynamic(light: 0xE2E6EC, dark: 0x2C3340)
    static let newReply = dynamic(light: 0x2F9E6E, dark: 0x5CC59A)
    static let rowHover = Color(nsColor: NSColor(name: nil) { appearance in
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.05) : NSColor.black.withAlphaComponent(0.04)
    })

    static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            color(isDark(appearance) ? dark : light)
        })
    }

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

enum Metrics {
    static let rowHeight: CGFloat = 24
    static let headerHeight: CGFloat = 26
    static let groupGap: CGFloat = 10
    static let sideInset: CGFloat = 8
    static let titleIndent: CGFloat = 22
    static let cornerRadius: CGFloat = 5
}
