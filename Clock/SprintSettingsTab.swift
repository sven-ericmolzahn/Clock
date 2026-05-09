import SwiftUI

struct SprintSettingsTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        Form {
            Section {
                Toggle("Enable sprint planning", isOn: $appState.sprintEnabled)
            } footer: {
                Text("Adds a Sprint tab to the menu bar popover that shows team availability across the sprint window.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Default cadence") {
                DatePicker(
                    "Starts on",
                    selection: $appState.sprintCadenceStart,
                    displayedComponents: .date
                )
                .disabled(!appState.sprintEnabled)

                Picker("Length", selection: $appState.sprintCadenceLengthWeeks) {
                    Text("1 week").tag(1)
                    Text("2 weeks").tag(2)
                    Text("3 weeks").tag(3)
                    Text("4 weeks").tag(4)
                }
                .disabled(!appState.sprintEnabled)

                Toggle("Auto-roll to next sprint when one ends", isOn: $appState.sprintAutoRoll)
                    .disabled(!appState.sprintEnabled)
            }

            Section("Custom sprints") {
                if appState.customSprints.isEmpty {
                    Text("Custom sprints override the default cadence on overlapping dates — useful for irregular windows like a Christmas sprint.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach($appState.customSprints) { $sprint in
                        let targetID = sprint.id
                        CustomSprintRow(sprint: $sprint) {
                            withAnimation(.snappy) {
                                appState.customSprints.removeAll { $0.id == targetID }
                            }
                        }
                    }
                }

                Button {
                    addCustomSprint()
                } label: {
                    Label("Add custom sprint", systemImage: "plus")
                }
                .disabled(!appState.sprintEnabled)
            }
        }
        .formStyle(.grouped)
    }

    private func addCustomSprint() {
        let calendar = Sprint.mondayCalendar
        let start = calendar.startOfDay(for: Date())
        let end = calendar.date(byAdding: .day, value: 13, to: start) ?? start
        let new = Sprint(name: nil, startDate: start, endDate: end, isCustom: true)
        withAnimation(.snappy) {
            appState.customSprints.append(new)
            appState.customSprints.sort { $0.startDate < $1.startDate }
        }
    }
}

private struct CustomSprintRow: View {
    @Binding var sprint: Sprint
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("Name (optional)", text: Binding(
                    get: { sprint.name ?? "" },
                    set: { sprint.name = $0.isEmpty ? nil : $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.body.weight(.medium))

                Spacer()

                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .background(.fill.tertiary, in: Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 12) {
                DatePicker(
                    "Start",
                    selection: $sprint.startDate,
                    displayedComponents: .date
                )
                .labelsHidden()

                Text("→")
                    .foregroundStyle(.secondary)

                DatePicker(
                    "End",
                    selection: $sprint.endDate,
                    in: sprint.startDate...,
                    displayedComponents: .date
                )
                .labelsHidden()
            }
            .font(.caption)
        }
        .padding(.vertical, 4)
    }
}
