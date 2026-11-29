import SwiftUI

/// Form rows for choosing a clock format by options ("show weekday", "12-hour")
/// instead of assembling ICU tokens. Segments are labelled with live examples.
/// The token builder stays available under "Custom format…".
struct FormatOptionsView: View {
    @Binding var formatString: String
    /// When set, seconds are controlled outside the pattern (the menu bar's own
    /// "show seconds" setting); otherwise they become part of the pattern.
    var externalSeconds: Binding<Bool>?
    var showsCalendarWeek = true
    let currentDate: Date

    @State private var options = FormatOptions.default
    @State private var isCustom = false
    @State private var showsCustomEditor = false

    private var locale: Locale { FormatOptions.appLocale }
    private var calendarWeekLabel: String { String(localized: "CW") }

    var body: some View {
        Group {
            LabeledContent("Preview") {
                Text(preview)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 5))
            }

            if isCustom {
                Text("A custom format is active. Choosing an option below replaces it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Pickers show no selection while a custom format is active.
            Picker("Date", selection: pickerBinding(\.date)) {
                Text("Off").tag(FormatOptions.DateStyle?.some(.off))
                Text(example(template: "dM")).tag(FormatOptions.DateStyle?.some(.numeric))
                Text(example(template: "dMMM")).tag(FormatOptions.DateStyle?.some(.month))
            }

            Picker("Weekday", selection: pickerBinding(\.weekday)) {
                Text("Off").tag(FormatOptions.WeekdayStyle?.some(.off))
                // Format context ("So.") as it appears next to a date or time.
                Text(example(pattern: "EEE")).tag(FormatOptions.WeekdayStyle?.some(.short))
                Text(example(pattern: "EEEE")).tag(FormatOptions.WeekdayStyle?.some(.full))
            }

            if showsCalendarWeek {
                Toggle("Calendar week", isOn: optionBinding(\.calendarWeek))
            }

            Picker("Time", selection: pickerBinding(\.time)) {
                Text("Off").tag(FormatOptions.TimeStyle?.some(.off))
                Text(example(template: "Hm")).tag(FormatOptions.TimeStyle?.some(.hours24))
                Text(example(template: "hma")).tag(FormatOptions.TimeStyle?.some(.hours12))
            }

            Toggle("Seconds", isOn: secondsBinding)
                .disabled(options.time == .off && externalSeconds == nil)

            DisclosureGroup("Custom format…", isExpanded: $showsCustomEditor) {
                FormatBuilderView(formatString: $formatString, presets: [], currentDate: currentDate)
                    .padding(.top, 4)
            }
        }
        .pickerStyle(.segmented)
        .onAppear {
            syncFromFormat()
            showsCustomEditor = isCustom
        }
        .onChange(of: formatString) { _, _ in syncFromFormat() }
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

    private func pickerBinding<Value>(_ keyPath: WritableKeyPath<FormatOptions, Value>) -> Binding<Value?> {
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
