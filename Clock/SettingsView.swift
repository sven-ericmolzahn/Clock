import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gear") }
            WorldClocksSettingsTab()
                .tabItem { Label("World Clocks", systemImage: "globe") }
            SprintSettingsTab()
                .tabItem { Label("Sprint", systemImage: "calendar.badge.clock") }
        }
        .frame(width: 550, height: 680)
        .onAppear { NSApp.activate() }
    }
}
