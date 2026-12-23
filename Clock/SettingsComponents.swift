import AppKit
import SwiftUI

/// A titled box of settings rows in the style of the menu bar panel.
struct SettingsBox<Accessory: View, Content: View>: View {
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                accessory
            }
            .frame(minHeight: 24)
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        if row.id != rows.first?.id { Divider() }
                        row
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 12))

            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
            }
        }
    }
}

extension SettingsBox where Accessory == EmptyView {
    init(_ title: LocalizedStringKey, footer: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, footer: footer, accessory: { EmptyView() }, content: content)
    }
}

/// Label on the left, control on the right.
struct SettingsRow<Control: View>: View {
    let label: LocalizedStringKey
    @ViewBuilder var control: Control

    init(_ label: LocalizedStringKey, @ViewBuilder control: () -> Control) {
        self.label = label
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
            Spacer(minLength: 0)
            control
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
        }
        .frame(minHeight: SettingsMetrics.rowHeight)
    }
}

struct SettingsToggle: View {
    let label: LocalizedStringKey
    @Binding var isOn: Bool

    init(_ label: LocalizedStringKey, isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(label)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(Theme.accent)
        .frame(minHeight: SettingsMetrics.rowHeight)
    }
}

enum SettingsMetrics {
    static let width: CGFloat = 500
    static let padding: CGFloat = 20
    static let rowHeight: CGFloat = 36
}

/// As tall as its content, but scrolls instead of growing beyond `maxHeight`, or
/// beyond the screen if there is none.
struct FittingScrollView<Content: View>: View {
    var maxHeight: CGFloat?
    @ViewBuilder var content: Content
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: contentHeight.map { min($0, maxHeight ?? screenLimit) })
    }

    /// Leaves room for the title bar, the section picker and the edges of the screen.
    private var screenLimit: CGFloat {
        max(360, (NSScreen.main?.visibleFrame.height ?? 900) - 160)
    }
}

/// Moves the window up when it grows past the bottom of the screen. Windows keep
/// their top edge when the content gets taller, however low they are placed.
struct StaysOnScreen: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ObserverView() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class ObserverView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowDidResize), name: NSWindow.didResizeNotification, object: window
            )
        }

        @objc private func windowDidResize() {
            guard let window, let visible = window.screen?.visibleFrame, window.frame.minY < visible.minY else { return }
            let top = min(visible.minY + window.frame.height, visible.maxY)
            window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
        }
    }
}
