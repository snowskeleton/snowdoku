import SwiftUI

/// Settings → Reminders: the switch, and when they come.
struct RemindersSettingsView: View {
    @Environment(\.openURL) private var openURL
    private let reminders = Reminders.shared

    var body: some View {
        GlassPage(spacing: 24) {
            GlassSection(footer: "An occasional nudge to play the daily.") {
                Toggle("Reminders", isOn: Binding {
                    reminders.isWanted && !reminders.isBlocked
                } set: { on in
                    Task {
                        await reminders.setWanted(on, from: "settings")
                        if on, reminders.isBlocked { openSystemSettings() }
                    }
                })
                .glassRow()
                if reminders.isOn {
                    DatePicker("Time", selection: time, displayedComponents: .hourAndMinute).glassRow()
                }
            }
            if reminders.isBlocked {
                GlassSection(footer: "Notifications are off for Snowdoku.") {
                    Button("Open System Settings", action: openSystemSettings).foregroundStyle(.tint)
                }
            }
            #if DEBUG
            if reminders.isOn {
                GlassSection(footer: "Leave the app to see it.") {
                    Button("Send in 5 seconds (debug)") { reminders.sendTest() }
                }
            }
            #endif
        }
        .navigationTitle("Reminders")
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminders.time / 60, minute: reminders.time % 60, second: 0, of: .now) ?? .now
        } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            reminders.time = (c.hour ?? 18) * 60 + (c.minute ?? 0)
        }
    }

    private func openSystemSettings() {
        if let url = Reminders.systemSettings { openURL(url) }
    }
}
