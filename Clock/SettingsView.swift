import SwiftUI

/// The settings window, laid out like the menu bar panel: sections to switch
/// between at the top, boxes below.
struct SettingsView: View {
    enum Section: Hashable { case general, menuBar, worldClocks }

    @State private var section: Section

    init(section: Section = .general) {
        _section = State(initialValue: section)
    }

    var body: some View {
        VStack(spacing: 16) {
            PanelSegments(
                options: [
                    (.general, String(localized: "General")),
                    (.menuBar, String(localized: "Menu Bar")),
                    (.worldClocks, String(localized: "World Clocks")),
                ],
                selection: $section,
                fillsWidth: true
            )

            switch section {
            case .general: FittingScrollView { GeneralSettings() }
            case .menuBar: FittingScrollView { MenuBarSettings() }
            case .worldClocks: WorldClocksSettings()
            }
        }
        .padding(SettingsMetrics.padding)
        .frame(width: SettingsMetrics.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(StaysOnScreen())
        .onAppear { NSApp.activate() }
    }
}
