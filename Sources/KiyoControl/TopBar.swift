import KiyoKit
import SwiftUI

/// Profile picker, profile/backup/firmware menu, tab switcher and Reset All Settings.
struct TopBar: View {
    @ObservedObject var model: CameraModel
    @ObservedObject var assistant: AssistantControl
    @Binding var tab: Tab
    @State private var showAssistant = false
    @State private var confirmReset = false
    @State private var newProfileName = ""
    @State private var askingName = false
    @State private var pendingProfile: String?

    var body: some View {
        let c = model.controller
        HStack(spacing: 12) {
            Picker("Profile", selection: Binding(get: { c.activeProfile }, set: { name in
                if model.isDirty { pendingProfile = name } else { model.switchProfile(name) }
            })) {
                ForEach(c.profileNames, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .frame(width: 220)

            Menu {
                Button("New Profile…") { newProfileName = ""; askingName = true }
                Button("Delete Profile", role: .destructive) { model.deleteActiveProfile() }
                    .disabled(c.profileNames.count < 2)
                Divider()
                Menu("Restore Backup") {
                    ForEach(c.backups) { b in
                        Button("\(b.profile.savedAt.formatted(date: .abbreviated, time: .standard)) · \(b.profile.name)") {
                            model.restore(b)
                        }
                    }
                }
                .disabled(c.backups.isEmpty || !c.connected)
                Button("Show Backups in Finder") { model.revealBackups() }
                CameraPicker(model: model)
                Divider()
                Button("Connect AI Assistant…") { showAssistant = true }
                if let updater = c.device.firmwareUpdater {
                    Divider()
                    Text("Firmware \(c.firmware ?? model.link?.firmware ?? "unknown")")
                    Link("Firmware Updates (Windows)…", destination: updater)
                }
            } label: { Image(systemName: "ellipsis") }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .sheet(isPresented: $showAssistant) { AssistantSheet(assistant: assistant) }

            Spacer()
            PillTabs(options: Tab.allCases.map { ($0, $0.rawValue) }, selection: $tab)
            Spacer()

            Button { confirmReset = true } label: {
                Text("Reset All Settings").underline()
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color(white: 0.85))
            .disabled(!c.connected)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.surface)
        .confirmationDialog("Reset all settings to the camera's factory defaults?", isPresented: $confirmReset) {
            Button("Reset All Settings", role: .destructive) { model.resetAll() }
        } message: {
            Text("A backup of the current settings is saved first, so you can restore it.")
        }
        .confirmationDialog("Discard unsaved changes?",
                            isPresented: Binding(get: { pendingProfile != nil }, set: { if !$0 { pendingProfile = nil } })) {
            Button("Discard and Switch", role: .destructive) {
                if let p = pendingProfile { model.switchProfile(p) }
            }
        }
        .alert("New Profile", isPresented: $askingName) {
            TextField("Name", text: $newProfileName)
            Button("Create") { model.createProfile(newProfileName) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Saves the current settings as a new profile.")
        }
    }
}
