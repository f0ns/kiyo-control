import KiyoKit
import SwiftUI

struct CameraTab: View {
    @ObservedObject var model: CameraModel

    /// Synapse's shutter steps, as 1/x seconds.
    static let shutterDivisors = [2000, 1600, 1280, 1000, 800, 640, 500, 400, 320, 250, 200, 160, 120, 100,
                                  90, 75, 60, 50, 48, 40, 33, 30, 25, 24, 20, 17, 16, 15, 13, 12, 11, 10]

    var body: some View {
        SettingsSection(title: "Zoom", onReset: { model.resetToDefault([K.zoom, K.pan, K.tilt]) }) {
            ControlSlider(model: model, control: K.zoom, format: { model.supportsRazer ? "\(Format.zoom($0)) · \(Format.fov($0))" : Format.zoom($0) })
            ControlSlider(model: model, control: K.pan, format: Format.degrees, minLabel: "LEFT", maxLabel: "RIGHT")
            ControlSlider(model: model, control: K.tilt, format: Format.degrees, minLabel: "DOWN", maxLabel: "UP")
            zoomPresets
        }
        if model.supportsRazer {
            SettingsSection(title: "Field of View") {
                OptionButtons(title: nil,
                              options: FieldOfView.Preset.allCases.map { ($0, "\($0.name) \(Format.fov($0.zoom))") },
                              selection: FieldOfView.Preset(zoom: model.value(K.zoom))) { model.set(K.zoom, $0.zoom) }
                Text("Sets the zoom; the camera has no separate field-of-view setting.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        SettingsSection(title: "Auto Focus", toggle: autoBinding(K.autoFocus, on: 1, off: 0)) {
            ControlSlider(model: model, control: K.focus, label: "Manual focus",
                          minLabel: "NEAR", maxLabel: "FAR", disabled: model.isAuto(K.autoFocus))
            RazerOptions(model: model, title: "Mode", options: [(false, "Standard"), (true, "Face")], keyPath: \.faceFocus)
            RazerOptions(model: model, title: "Tracking", options: [(false, "Passive"), (true, "Responsive")],
                         keyPath: \.responsiveTracking)
            RazerOptions(model: model, title: "Lighting", options: [(false, "Standard"), (true, "Stylized")],
                         keyPath: \.stylizedLighting)
            if model.supportsRazer, model.razer.faceFocus == nil {
                Text("The camera sets Mode and Lighting together: choosing one sets the other to Standard.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        SettingsSection(title: "Auto Exposure", toggle: autoBinding(K.autoExposure, on: 8, off: 1),
                        onReset: { model.resetToDefault(model.supportsRazer ? [K.autoExposure] : [K.exposureTime, K.gain, K.autoExposure]) }) {
            if !model.supportsRazer {
                if !model.isAuto(K.autoExposure) {
                    ControlSlider(model: model, control: K.exposureTime, label: "Shutter speed",
                                  format: Format.shutter, minLabel: "FAST", maxLabel: "SLOW")
                    ControlSlider(model: model, control: K.gain)
                }
            } else if model.isAuto(K.autoExposure) {
                RazerOptions(model: model, title: "Metering",
                             options: [(.average, "Average"), (.center, "Center"), (.face, "Face")], keyPath: \.metering)
                compensation
            } else {
                RazerOptions(model: model, title: "ISO", options: RazerCommand.isoSteps.map { ($0, "\($0)") }, keyPath: \.iso)
                shutter
            }
        }
    }

    private var zoomPresets: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Presets")
            HStack(spacing: 8) {
                ForEach(0..<ZoomPreset.slots, id: \.self) { slot in
                    let preset = model.zoomPresets[slot]
                    let active = preset.map { $0 == ZoomPreset(zoom: model.value(K.zoom), pan: model.value(K.pan),
                                                               tilt: model.value(K.tilt)) } ?? false
                    Button { model.applyZoomPreset(slot) } label: {
                        Text("\(slot + 1)")
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .foregroundStyle(preset == nil ? .tertiary : .primary)
                            .overlay(RoundedRectangle(cornerRadius: 3)
                                .stroke(active ? Color.accentGreen : .border, lineWidth: active ? 2 : 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(preset.map { Format.zoom($0.zoom) } ?? "Empty: right-click to store the current view")
                    .contextMenu {
                        Button("Store Current View in \(slot + 1)") { model.storeZoomPreset(slot) }
                    }
                }
            }
            Text("Right-click a number to store the current view. Also in the menu bar menu.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var compensation: some View {
        let tenths = model.razer.exposureCompensation ?? 0
        let low = model.razer.metering == .face ? -10 : -30
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Compensation")
                Text(String(format: "%+.1f EV", Double(tenths) / 10)).foregroundStyle(.secondary).monospacedDigit()
            }
            SnapSlider(value: Binding(get: { tenths }, set: { v in model.setRazer { $0.exposureCompensation = v } }),
                       range: low...30)
        }
    }

    private var shutter: some View {
        let divs = Self.shutterDivisors
        let current = model.razer.shutterMicroseconds.map { us in
            divs.indices.min { abs(1_000_000 / divs[$0] - us) < abs(1_000_000 / divs[$1] - us) } ?? 16
        } ?? divs.firstIndex(of: 60)!
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Shutter speed")
                Text(model.razer.shutterMicroseconds == nil ? "–" : "1/\(divs[current])S")
                    .foregroundStyle(.secondary).monospacedDigit()
            }
            SnapSlider(value: Binding(get: { current },
                                      set: { i in model.setRazer { $0.shutterMicroseconds = 1_000_000 / divs[i] } }),
                       range: 0...(divs.count - 1))
            HStack { Text("FAST"); Spacer(); Text("SLOW") }.font(.caption).foregroundStyle(.secondary)
        }
    }

    private func autoBinding(_ c: UVCControl, on: Int, off: Int) -> Binding<Bool> {
        Binding(get: { model.isAuto(c) }, set: { model.set(c, $0 ? on : off) })
    }
}

struct ProcessingTab: View {
    @ObservedObject var model: CameraModel
    /// Slider position while dragging; sent on release, because every change restarts the video.
    @State private var draggedLevel: Int?

    var body: some View {
        if model.supportsRazer {
            SettingsSection(title: "Noise Reduction") {
                RazerOptions(model: model, title: "3D (between frames)", options: [(false, "Off"), (true, "On")],
                             keyPath: \.noiseReduction3D)
                RazerOptions(model: model, title: "2D (within a frame)", options: [(false, "Off"), (true, "On")],
                             keyPath: \.noiseReduction2D)
                Text("Moving grain in the picture? Turn on 3D.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        if model.supportsRazer {
            SettingsSection(title: "HDR") {
                RazerOptions(model: model, title: nil, options: [(.off, "Off"), (.dark, "Dark room"), (.bright, "Bright room")],
                             keyPath: \.hdr)
                Text("Limits 1080p at 60 fps to 30 fps.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        SettingsSection(title: model.supportsRazer ? "Backlight Compensation" : "HDR") {
            OptionButtons(title: nil, options: [(0, "Off"), (1, "On")], selection: model.value(K.backlight)) {
                model.set(K.backlight, $0)
            }
            Text("Brightens shadows without blowing out highlights, using the camera's backlight compensation.")
                .font(.caption).foregroundStyle(.secondary)
        }
        if model.supportsRazer {
            SettingsSection(title: "Lens Distortion Compensation") {
                RazerOptions(model: model, title: nil, options: [(false, "Off (82°)"), (true, "On (72°)")],
                             keyPath: \.lensCorrection)
                Text("Straightens lines at the edges.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            SettingsSection(title: "MJPEG Quality") {
                OptionButtons(title: nil, options: [(.performance, "Performance"), (.quality, "Quality"), (.manual, "Manual")],
                              selection: model.razer.mjpeg) { (mode: RazerCommand.MJPEG) in
                    model.setRazer {
                        $0.mjpeg = mode
                        if mode == .manual, $0.mjpegLevel == nil { $0.mjpegLevel = 50 }
                    }
                }
                if model.razer.mjpeg == .manual { mjpegLevel }
                Text("Higher quality is sharper but uses more USB bandwidth.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("HDR, lens distortion and MJPEG quality briefly restart the preview. Close other apps that use the camera before changing them.")
                .font(.caption).foregroundStyle(.secondary)
                .padding(.vertical, 12)
        }
    }

    private var mjpegLevel: some View {
        let level = draggedLevel ?? model.razer.mjpegLevel ?? 50
        return HStack {
            SnapSlider(value: Binding(get: { level }, set: { draggedLevel = $0 }), range: RazerCommand.mjpegLevels, step: 5) { editing in
                guard !editing, let dragged = draggedLevel else { return }
                model.setRazer { $0.mjpegLevel = dragged }
                draggedLevel = nil
            }
            Text("\(level)").foregroundStyle(.secondary).monospacedDigit()
        }
    }
}
