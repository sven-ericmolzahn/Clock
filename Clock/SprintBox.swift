import SwiftUI

/// The box below month and sprint: capacity of the selected sprint, and
/// everything there is to set up about sprints, right where you see the effect.
struct SprintBox: View {
    @Environment(AppState.self) private var appState
    @Bindable var panel: PanelModel
    let mode: PanelMode

    @State private var draftName = ""
    @FocusState private var isNamingDraft: Bool

    var body: some View {
        if let draft = panel.draft {
            creator(draft).panelBox()
        } else if !appState.sprintEnabled {
            withoutSprints
        } else if panel.isEditingSprint {
            editor(appState.sprint(at: panel.selectedDay)).panelBox()
        } else if appState.teams.isEmpty {
            withoutTeams
        } else {
            summary(appState.sprint(at: panel.selectedDay)).panelBox()
        }
    }

    // MARK: - Capacity

    private func summary(_ sprint: Sprint) -> some View {
        let capacity = appState.capacity(of: sprint)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(capacity.available)")
                    .font(.title2.weight(.semibold).monospacedDigit())
                Text("of \(capacity.total) person-days")
                Spacer(minLength: 8)
                if sprint.isCustom {
                    Button("Remove") { appState.removeCustomSprint(sprint.id) }
                        .buttonStyle(PanelButtonStyle())
                        .help("Go back to the regular sprints")
                }
                Button("Adjust") { panel.isEditingSprint = true }
                    .buttonStyle(PanelButtonStyle())
            }
            if mode == .month {
                Text([sprint.name ?? String(localized: "Sprint"), sprint.dateRangeText].joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                daysOff(capacity)
            } else if let name = sprint.name {
                Text(name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func daysOff(_ capacity: SprintCapacity) -> some View {
        if appState.worldClocks.contains(where: { appState.dayOffReason(for: $0, on: panel.selectedDay) != nil }) {
            DaysOffList(day: panel.selectedDay)
        } else if capacity.absences.isEmpty {
            Text("No days off, everyone is there.")
                .foregroundStyle(.secondary)
        } else {
            FlowLayout(spacing: 8) {
                Text("Days off:")
                    .foregroundStyle(.secondary)
                ForEach(capacity.absences) { absence in
                    Button {
                        panel.reveal(absence.day)
                    } label: {
                        Text(DateText.string(absence.day, template: "EEEdMMM"))
                            .underline()
                    }
                    .buttonStyle(.plain)
                    .help(absence.clocks.map(\.label).formatted(.list(type: .and).locale(FormatOptions.appLocale)))
                }
            }
        }
    }

    /// Nothing to count yet. The sprint view explains this in its empty space.
    @ViewBuilder
    private var withoutTeams: some View {
        if appState.worldClocks.isEmpty {
            if mode == .month {
                Text("Add a world clock in Settings.")
                    .foregroundStyle(.secondary)
                    .panelBox()
            }
        } else {
            HStack {
                Text("No teams yet")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Adjust") { panel.isEditingSprint = true }
                    .buttonStyle(PanelButtonStyle())
            }
            .panelBox()
        }
    }

    // MARK: - Set up

    private func editor(_ sprint: Sprint) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                PanelSegments(
                    options: [(false, String(localized: "All sprints")), (true, String(localized: "Only this one"))],
                    selection: Binding(get: { sprint.isCustom }, set: { setCustom($0, sprint) })
                )
                Spacer()
                Button("Done") { panel.isEditingSprint = false }
                    .buttonStyle(PanelButtonStyle(isProminent: true))
                    .keyboardShortcut(.defaultAction)
            }
            if sprint.isCustom {
                TextField("Name (optional)", text: Binding(
                    get: { sprint.name ?? "" },
                    set: { name in appState.updateCustomSprint(sprint.id) { $0.name = name.isEmpty ? nil : name } }
                ))
                .textFieldStyle(.roundedBorder)
                HStack(spacing: 6) {
                    Text("From")
                    datePicker("From", sprint.startDate) { date in change(sprint) { $0.startDate = date } }
                    Text("to")
                    datePicker("to", sprint.endDate) { date in change(sprint) { $0.endDate = date } }
                }
            } else {
                HStack(spacing: 6) {
                    PanelSegments(
                        options: (1...4).map { ($0, "\($0)") },
                        selection: Binding(
                            get: { appState.sprintCadenceLengthWeeks },
                            set: { appState.setSprintLength(weeks: $0, keepingStartAt: panel.selectedDay) }
                        )
                    )
                    Text(appState.sprintCadenceLengthWeeks == 1 ? "week from" : "weeks from")
                    datePicker("Starts on", appState.regularSprint(at: panel.selectedDay).startDate) { date in
                        appState.sprintCadenceStart = Calendar.current.startOfDay(for: date)
                        panel.reveal(date)
                    }
                }
            }
            HStack {
                Text(mode == .month ? "Set the team sizes in the tiles below." : "Set the team sizes at the start of each row.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Hide sprints") {
                    panel.isEditingSprint = false
                    appState.sprintHintDismissed = true
                    appState.sprintEnabled = false
                }
                .buttonStyle(.plain)
                .underline()
                .foregroundStyle(.secondary)
                .help("You can turn this back on in Settings.")
            }
            .font(.caption)
        }
    }

    /// A field with arrows: a calendar pop-up would close the menu bar panel.
    private func datePicker(_ label: LocalizedStringKey, _ date: Date, set: @escaping (Date) -> Void) -> some View {
        DatePicker(label, selection: Binding(get: { date }, set: set), displayedComponents: .date)
            .datePickerStyle(.stepperField)
            .labelsHidden()
            .fixedSize()
    }

    private func setCustom(_ isCustom: Bool, _ sprint: Sprint) {
        guard isCustom != sprint.isCustom else { return }
        if isCustom {
            let days = sprint.workdays()
            appState.addCustomSprint(from: days.first ?? sprint.startDate, to: days.last ?? sprint.endDate)
        } else {
            appState.removeCustomSprint(sprint.id)
        }
    }

    private func change(_ sprint: Sprint, _ change: @escaping (inout Sprint) -> Void) {
        appState.updateCustomSprint(sprint.id, change)
        // Keep showing this sprint, even if the selected day is no longer part of it.
        if let updated = appState.customSprints.first(where: { $0.id == sprint.id }), !updated.contains(panel.selectedDay) {
            panel.reveal(updated.startDate)
        }
    }

    // MARK: - New custom sprint

    private func creator(_ draft: ClosedRange<Date>) -> some View {
        let replaced = appState.customSprints(overlapping: draft.lowerBound, draft.upperBound)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Custom sprint").bold()
                Text(Sprint.dateRangeText(start: draft.lowerBound, end: draft.upperBound))
                    .foregroundStyle(.secondary)
            }
            TextField("Name (optional)", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .focused($isNamingDraft)
                .onSubmit { create(draft) }
            HStack {
                if !replaced.isEmpty {
                    Text("Replaces \(replaced.map { $0.name ?? $0.dateRangeText }.formatted(.list(type: .and).locale(FormatOptions.appLocale)))")
                        .font(.caption)
                        .foregroundStyle(Theme.offText)
                        .lineLimit(2)
                }
                Spacer()
                Button("Cancel") { panel.draft = nil }
                    .buttonStyle(PanelButtonStyle())
                Button("Create") { create(draft) }
                    .buttonStyle(PanelButtonStyle(isProminent: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .task(id: draft) {
            draftName = ""
            // The field can only take the focus once it is on screen.
            await Task.yield()
            isNamingDraft = true
        }
    }

    private func create(_ draft: ClosedRange<Date>) {
        guard panel.draft != nil else { return }
        let sprint = appState.addCustomSprint(name: draftName, from: draft.lowerBound, to: draft.upperBound)
        panel.select(sprint.startDate)
    }

    // MARK: - Sprints turned off

    @ViewBuilder
    private var withoutSprints: some View {
        if appState.worldClocks.contains(where: { appState.dayOffReason(for: $0, on: panel.selectedDay) != nil }) {
            VStack(alignment: .leading, spacing: 4) { DaysOffList(day: panel.selectedDay) }
                .panelBox()
        } else if !appState.sprintHintDismissed, !appState.worldClocks.isEmpty {
            HStack(spacing: 8) {
                Text("Plan sprints with your team?")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button("Show sprints") { appState.sprintEnabled = true }
                    .buttonStyle(PanelButtonStyle())
                Button {
                    appState.sprintHintDismissed = true
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(PanelIconButtonStyle())
                .help("Don't show again")
                .accessibilityLabel("Don't show again")
            }
            .panelBox()
        }
    }
}
