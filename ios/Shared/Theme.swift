import SwiftUI

/// The colors of the design, which is dark only.
enum Theme {
    static let background = Color(rgb: 0x0E1013)
    static let card = Color(rgb: 0x181B20)
    static let raised = Color(rgb: 0x22262C)
    static let button = Color(rgb: 0x30353D)
    static let line = Color(rgb: 0x262B32)
    static let text = Color(rgb: 0xF3F4F6)
    static let secondary = Color(rgb: 0xA3A9B3)
    static let orange = Color(rgb: 0xE86F1D)
    /// Text and symbols on orange.
    static let onOrange = Color(rgb: 0x1C0D03)
    /// Orange that is light enough for text on a dark background.
    static let accent = Color(rgb: 0xFF9A52)
    static let destructive = Color(rgb: 0xFF8A80)

    static let customers = [
        0x00A38D, 0x6F8FF5, 0xB07CE8, 0xE0709A, 0xD9A521, 0x6BAA3C, 0x3BA7D9, 0xD96A5A,
    ].map { Color(rgb: $0) }
    static let notBillable = Color(rgb: 0x8A919C)
}

extension Color {
    init(rgb: UInt32) {
        self.init(
            red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255)
    }
}
