import SwiftUI

/// Nome e cores do app: o laranja com a paleta da Jonathan Films. As cores ficam
/// no código porque a compilação sem Xcode não processa o catálogo de assets.
enum Brand {
    static let name = "Orange Circle"
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    static let orange = Color(hex: 0xF07A3A)
    static let teal = Color(hex: 0x5FB3AE)
    static let top = Color(hex: 0x113538)
    static let middle = Color(hex: 0x0D262C)
    static let bottom = Color(hex: 0x0A1A22)
    static let petal = Color(hex: 0x1A464A)
    static let text = Color(hex: 0xF1F7F6)
    static let secondaryText = Color(hex: 0xA9C6C4)
    /// Texto sobre o laranja: branco não tem contraste suficiente.
    static let onOrange = bottom

    static let background = LinearGradient(colors: [top, middle, bottom], startPoint: .top, endPoint: .bottom)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Botão principal laranja.
struct BrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 14).padding(.vertical, 6)
            .foregroundStyle(Brand.onOrange)
            .background(RoundedRectangle(cornerRadius: 7).fill(Brand.orange.opacity(configuration.isPressed ? 0.75 : 1)))
    }
}

extension String {
    /// "CRIAR PDF" → "Criar PDF", para títulos de janela.
    var asTitle: String {
        let lower = lowercased()
        return (lower.prefix(1).uppercased() + lower.dropFirst())
            .replacingOccurrences(of: "pdf", with: "PDF", options: .caseInsensitive)
    }
}
