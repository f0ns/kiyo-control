import KiyoKit
import SwiftUI

/// Save / Revert, a Synapse-style summary of the active settings, and the preview switch.
struct BottomBar: View {
    @ObservedObject var model: CameraModel
    @ObservedObject var preview: PreviewController
    @State private var showCameras = false

    var body: some View {
        HStack(spacing: 16) {
            Button("SAVE") { model.save() }
                .buttonStyle(GreenButtonStyle())
                .disabled(!model.isDirty)
                .keyboardShortcut("s")
                .help(model.supportsRazer
                    ? "Saves this profile. Razer settings are also stored in the camera, so they stick without the app."
                    : "Saves this profile. Kiyo Control re-applies it when the camera is plugged in.")
            Button("Revert") { model.revert() }
                .disabled(!model.isDirty)
                .help("Go back to the last saved settings of this profile")
            if model.connected {
                Text(summary.uppercased()).monospacedDigit().foregroundStyle(Color(white: 0.85))
            } else {
                Button { showCameras.toggle() } label: {
                    HStack(spacing: 4) {
                        Text(model.disconnectedTitle.uppercased())
                        Image(systemName: "chevron.up")
                    }
                    .foregroundStyle(Color(white: 0.85))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show the cameras plugged into this Mac")
                .popover(isPresented: $showCameras, arrowEdge: .top) {
                    CameraListView(model: model).padding(16).frame(width: 340)
                }
            }
            Spacer()
            Link(destination: Links.donate) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                    Text("Donate")
                }
            }
            .foregroundStyle(Color(white: 0.7))
            .help("Kiyo Control is free. If it helps you, consider a donation.")
            if let link = model.link, !usbNotices.isEmpty {
                USBNoticeBadge(linkName: link.name, notices: usbNotices)
            }
            Menu {
                if !usbNotices.isEmpty {
                    ForEach(usbNotices) { notice in
                        Text("\(notice.title): \(notice.message)")
                    }
                    Divider()
                }
                ForEach(VideoMode.grouped(preview.modes), id: \.self) { modes in
                    Section(modes[0].sizeLabel) {
                        ForEach(modes, id: \.self) { mode in
                            Toggle("\(mode.fps) fps", isOn: Binding(get: { preview.mode == mode }, set: { if $0 { preview.select(mode) } }))
                        }
                    }
                }
            } label: {
                Text(preview.formatLabel.uppercased()).monospacedDigit()
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(preview.modes.isEmpty)
            .help("Resolution and frame rate of this preview. Zoom, Teams, OBS and other apps choose their own when they turn the camera on.")
            Toggle("PREVIEW", isOn: $preview.enabled).toggleStyle(.switch).tint(.accentGreen)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.surface)
    }

    /// All notices for the current USB connection, shown together in one hover tooltip.
    private var usbNotices: [USBLink.Notice] {
        model.link?.notices(supports4K: model.supports4K) ?? []
    }

    private var summary: String {
        var parts = [Format.zoom(model.value(K.zoom)), model.supportsRazer ? "FOV \(Format.fov(model.value(K.zoom)))" : ""]
        if model.isAuto(K.autoExposure) {
            parts.append("AE")
        } else if model.supportsRazer {
            if let iso = model.razer.iso { parts.append("ISO \(iso)") }
            if let us = model.razer.shutterMicroseconds { parts.append("SS 1/\(1_000_000 / us)S") }
        } else {
            parts.append("SS \(Format.shutter(model.value(K.exposureTime)))")
            parts.append("GAIN \(model.value(K.gain))")
        }
        parts.append(model.isAuto(K.autoWhiteBalance) ? "AWB" : Format.kelvin(model.value(K.whiteBalance)))
        return parts.filter { !$0.isEmpty }.joined(separator: "   ")
    }
}

/// Interactive USB link warning pill that reveals all USB notices immediately on hover or click.
private struct USBNoticeBadge: View {
    let linkName: String
    let notices: [USBLink.Notice]

    @State private var showPopover = false
    @State private var badgeHovered = false
    @State private var popoverHovered = false
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        Button {
            dismissTask?.cancel()
            showPopover.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                Text(linkName)
            }
            .foregroundStyle(Color(white: 0.85))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.yellow.opacity(isActive ? 0.2 : 0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.yellow.opacity(isActive ? 0.55 : 0.3), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .help(combinedHelp)
        .onHover { hovering in
            badgeHovered = hovering
            updateHoverState()
        }
        .onDisappear {
            dismissTask?.cancel()
            dismissTask = nil
        }
        .popover(isPresented: $showPopover, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(notices.enumerated()), id: \.element.id) { index, notice in
                    if index > 0 { Divider() }
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(notice.title).font(.headline)
                            Text(notice.message)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(12)
            .frame(width: 300, alignment: .leading)
            .onHover { hovering in
                popoverHovered = hovering
                updateHoverState()
            }
        }
    }

    private var isActive: Bool { badgeHovered || popoverHovered || showPopover }

    private var combinedHelp: String {
        notices.map { "\($0.title): \($0.message)" }.joined(separator: "\n")
    }

    private func updateHoverState() {
        dismissTask?.cancel()
        if badgeHovered || popoverHovered {
            showPopover = true
        } else {
            dismissTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled, !badgeHovered, !popoverHovered else { return }
                showPopover = false
            }
        }
    }
}
