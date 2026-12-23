import AppKit
import SwiftUI

/// Panel colours, taken from the app icon. Each has one meaning everywhere:
/// indigo = selected, today, working; amber = someone is off; navy = night.
enum Theme {
    static let accent = dynamic(light: 0x4353CF, dark: 0x8E9CFF)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x12143A)
    /// The selected sprint, and hours or days that are available but not in focus.
    static let band = dynamic(light: 0xD9DEFF, dark: 0x3C4588)
    static let bandQuiet = dynamic(light: 0xEBEEFF, dark: 0x2B2F55)
    static let bandNeutral = dynamic(light: 0xE4E5EF, dark: 0x34364A)
    static let off = dynamic(light: 0xF0A01E, dark: 0xFFC24B)
    static let onOff = dynamic(light: 0x3D2500, dark: 0x3D2500)
    static let offText = dynamic(light: 0x7D4A00, dark: 0xFFDB94)
    static let night = dynamic(light: 0x1B2060, dark: 0x12143A)
    static let onNight = dynamic(light: 0xE4E7FF, dark: 0xC9CEFF)

    static let panelWidth: CGFloat = 452
    static let contentWidth: CGFloat = 420
    static let nameWidth: CGFloat = 108
    static let trackWidth: CGFloat = 304

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension View {
    /// The rounded box below each view.
    func panelBox() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Small filled button used throughout the panel.
struct PanelButtonStyle: ButtonStyle {
    var isProminent = false
    var isSmall = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isSmall ? .caption.weight(.medium) : .callout.weight(.medium))
            .foregroundStyle(isProminent ? Theme.onAccent : .primary)
            .padding(.horizontal, isSmall ? 7 : 10)
            .padding(.vertical, isSmall ? 2 : 4)
            .background(
                isProminent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.fill.tertiary),
                in: RoundedRectangle(cornerRadius: isSmall ? 5 : 7)
            )
            .opacity(isEnabled ? 1 : 0.6)
            .brightness(configuration.isPressed ? -0.08 : (isHovering ? 0.05 : 0))
            .contentShape(Rectangle())
            .onHover { isHovering = $0 }
    }
}

/// Borderless symbol button with a comfortable hit area.
struct PanelIconButtonStyle: ButtonStyle {
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.secondary)
            .frame(width: 26, height: 26)
            .background(isHovering ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .onHover { isHovering = $0 }
    }
}

/// Segmented control in the panel's colours.
struct PanelSegments<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value
    var fillsWidth = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 1) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(isSelected ? Theme.onAccent : .primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, fillsWidth ? 5 : 3)
                        .frame(maxWidth: fillsWidth ? .infinity : nil)
                        .background(isSelected ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .opacity(isEnabled ? 1 : 0.6)
    }
}

/// Dates in the language of the app, in the order that language uses.
enum DateText {
    private static var formatters: [String: DateFormatter] = [:]

    static func string(_ date: Date, template: String) -> String {
        let formatter = formatters[template] ?? {
            let formatter = DateFormatter()
            formatter.locale = FormatOptions.appLocale
            formatter.setLocalizedDateFormatFromTemplate(template)
            formatters[template] = formatter
            return formatter
        }()
        return formatter.string(from: date)
    }
}
