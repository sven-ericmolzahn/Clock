import SwiftUI

/// Settings box for choosing a clock format by options ("show weekday",
/// "12-hour") instead of assembling ICU tokens. Choices are labelled with live
/// examples. The token builder stays available under "Custom format…".
struct FormatOptionsBox<Extra: View>: View {
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @Binding var formatString: String
    /// When set, seconds are controlled outside the pattern (the menu bar's own
    /// "show seconds" setting); otherwise they become part of the pattern.
    var externalSeconds: Binding<Bool>?
    var showsCalendarWeek = true
    let currentDate: Date
    /// More rows below the format.
    @ViewBuilder var extra: Extra

    @State private var options = FormatOptions.default
    @State private var isCustom = false
    @State private var showsCustomEditor = false

    private var locale: Locale { FormatOptions.appLocale }
    private var calendarWeekLabel: String { String(localized: "CW") }
    private var off: String { String(localized: "Off") }

    var body: some View {
        SettingsBox(title: title, footer: footer) {
            Text(preview)
                .font(.callout.weight(.medium).monospacedDigit())
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Theme.band, in: RoundedRectangle(cornerRadius: 6))
                .accessibilityLabel("Preview")
                .accessibilityValue(preview)
        } content: {
            if isCustom {
                Label("A custom format is active. Choosing an option below replaces it.", systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: SettingsMetrics.rowHeight, alignment: .leading)
            }

            // Nothing is selected while a custom format is active.
            SettingsRow("Date") {
                PanelSegments(
                    options: [(.off, off), (.numeric, example(template: "dM")), (.month, example(template: "dMMM"))],
                    selection: choice(\.date)
                )
            }
            SettingsRow("Weekday") {
                PanelSegments(
                    // Format context ("So.") as it appears next to a date or time.
                    options: [(.off, off), (.short, example(pattern: "EEE")), (.full, example(pattern: "EEEE"))],
                    selection: choice(\.weekday)
                )
            }
            if showsCalendarWeek {
                SettingsToggle("Calendar week", isOn: optionBinding(\.calendarWeek))
            }
            SettingsRow("Time") {
                PanelSegments(
                    options: [(.off, off), (.hours24, example(template: "Hm")), (.hours12, example(template: "hma"))],
                    selection: choice(\.time)
                )
            }
            SettingsToggle("Seconds", isOn: secondsBinding)
                .disabled(options.time == .off && externalSeconds == nil)

            extra

            customFormat
        }
        .onAppear {
            syncFromFormat()
            showsCustomEditor = isCustom
        }
        .onChange(of: formatString) { _, _ in syncFromFormat() }
    }

    private var customFormat: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { showsCustomEditor.toggle() }
            } label: {
                HStack {
                    Text("Custom format…")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(showsCustomEditor ? 90 : 0))
                }
                .frame(minHeight: SettingsMetrics.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showsCustomEditor ? Text("Expanded") : Text("Collapsed"))

            if showsCustomEditor {
                FormatBuilderView(formatString: $formatString, currentDate: currentDate)
                    .padding(.bottom, 12)
            }
        }
    }

    // MARK: - Bindings

    /// Writing any option regenerates the pattern (replacing a custom format).
    private func optionBinding<Value>(_ keyPath: WritableKeyPath<FormatOptions, Value>) -> Binding<Value> {
        Binding(
            get: { options[keyPath: keyPath] },
            set: { newValue in
                options[keyPath: keyPath] = newValue
                apply()
            }
        )
    }

    private func choice<Value>(_ keyPath: WritableKeyPath<FormatOptions, Value>) -> Binding<Value?> {
        Binding(
            get: { isCustom ? nil : options[keyPath: keyPath] },
            set: { newValue in
                guard let newValue else { return }
                options[keyPath: keyPath] = newValue
                apply()
            }
        )
    }

    private var secondsBinding: Binding<Bool> {
        externalSeconds ?? optionBinding(\.seconds)
    }

    private func apply() {
        var generated = options
        if externalSeconds != nil { generated.seconds = false }
        formatString = generated.pattern(locale: locale, calendarWeekLabel: calendarWeekLabel)
        isCustom = false
    }

    private func syncFromFormat() {
        if let match = FormatOptions.matching(
            formatString,
            locale: locale,
            calendarWeekLabel: calendarWeekLabel,
            includingSeconds: externalSeconds == nil
        ) {
            options = match
            isCustom = false
        } else {
            isCustom = true
        }
    }

    // MARK: - Display

    private var preview: String {
        let formatter = DateFormatter()
        formatter.locale = locale
        let pattern = externalSeconds?.wrappedValue == true ? formatString.insertingSeconds(true) : formatString
        formatter.dateFormat = pattern
        return formatter.string(from: currentDate)
    }

    /// The current date rendered with a localized template, used as a segment label.
    private func example(template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: currentDate)
    }

    private func example(pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = pattern
        return formatter.string(from: currentDate)
    }
}
