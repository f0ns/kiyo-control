import Foundation

/// What a tool returns to the assistant: text, and for `take_photo` a JPEG.
public struct ToolResult: Codable, Equatable, Sendable {
    public var text: String
    public var jpeg: Data?
    public var isError: Bool

    public init(_ text: String, jpeg: Data? = nil, isError: Bool = false) {
        self.text = text
        self.jpeg = jpeg
        self.isError = isError
    }

    public static func error(_ text: String) -> ToolResult { ToolResult(text, isError: true) }
}

/// The camera as tools for an AI assistant, on top of the controller the app's window uses, so changes show up
/// there right away. Use on the main queue.
public final class CameraTools {
    public typealias Photographer = (_ done: @escaping (Result<(jpeg: Data, stats: VideoStats), Error>) -> Void) -> Void

    private let controller: CameraController
    private let photo: Photographer

    public init(controller: CameraController, photo: @escaping Photographer) {
        self.controller = controller
        self.photo = photo
    }

    public func run(_ tool: String, _ arguments: [String: Any], done: @escaping (ToolResult) -> Void) {
        guard controller.connected else { return done(.error("No Kiyo is connected.")) }
        do {
            switch tool {
            case "get_settings": done(ToolResult(describe()))
            case "change_settings":
                guard let settings = arguments["settings"] as? [String: Any], !settings.isEmpty else {
                    throw Problem("Pass the settings to change, e.g. {\"settings\": {\"hdr\": \"dark\"}}.")
                }
                try change(settings)
                try checkError()
                done(ToolResult("Changed \(settings.keys.sorted().joined(separator: ", ")). Live on the camera, not saved yet.\n" + describe(only: Set(settings.keys))))
            case "take_photo":
                photo { result in
                    switch result {
                    case .success(let shot): done(ToolResult("What the camera sees now. " + shot.stats.summary, jpeg: shot.jpeg))
                    case .failure(let error): done(.error("Could not take a photo: \(error.localizedDescription)"))
                    }
                }
            case "save_profile":
                try save(arguments["name"] as? String)
                try checkError()
                done(ToolResult("Saved as profile \"\(controller.activeProfile)\"."))
            case "switch_profile":
                guard let name = arguments["name"] as? String, controller.profileNames.contains(name) else {
                    throw Problem("No such profile. Profiles: \(controller.profileNames.joined(separator: ", ")).")
                }
                controller.switchProfile(name)
                try checkError()
                done(ToolResult(describe()))
            case "revert":
                controller.revert()
                try checkError()
                done(ToolResult("Back to the saved settings of profile \"\(controller.activeProfile)\"."))
            default: throw Problem("Unknown tool \(tool).")
            }
        } catch let problem as Problem {
            done(.error(problem.message))
        } catch {
            done(.error("\(error)"))
        }
    }

    private struct Problem: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    /// The controller reports problems for the window; pass them on, and clear them so they aren't reported twice.
    private func checkError() throws {
        guard let error = controller.lastError else { return }
        controller.lastError = nil
        throw Problem(error)
    }

    private func save(_ name: String?) throws {
        let name = name?.trimmingCharacters(in: .whitespaces) ?? ""
        if name.isEmpty || name == controller.activeProfile { return controller.save() }
        controller.createProfile(name)
        guard controller.activeProfile == name else {
            throw Problem("A profile with that name already exists. Pick another name, or leave it out to save to the active profile.")
        }
    }

    // MARK: Settings

    /// One setting as the assistant sees it: plain names and units instead of raw camera values.
    private struct Setting {
        let name: String
        let allowed: String
        let value: Any?
        /// Name of the auto toggle that must be off.
        var gate: String?
        /// Checks a new value and returns how to apply it.
        let parse: (Any) -> Change?
    }

    private enum Change {
        case control(UVCControl, Int)
        case razer((inout RazerSettings) -> Void)
    }

    private func change(_ requested: [String: Any]) throws {
        let settings = self.settings
        // Check everything first, so a mistake never leaves half of the changes applied.
        for name in requested.keys.sorted() where !settings.contains(where: { $0.name == name }) {
            throw Problem("Unknown setting \(name). Known: \(settings.map(\.name).joined(separator: ", ")).")
        }
        var controls: [(UVCControl, Int)] = [], razer: [(inout RazerSettings) -> Void] = []
        for s in settings {  // in safe order: auto toggles come before what they gate
            guard let value = requested[s.name] else { continue }
            guard let change = s.parse(value) else { throw Problem("\(s.name) must be \(s.allowed).") }
            if let gate = s.gate {
                let auto = requested[gate].flatMap(Self.bool) ?? (settings.first { $0.name == gate }?.value as? Bool)
                if auto == true { throw Problem("\(s.name) only works with \(gate) off. Set \(gate) to false as well.") }
            }
            switch change {
            case .control(let c, let v): controls.append((c, v))
            case .razer(let f): razer.append(f)
            }
        }
        for (c, v) in controls { controller.set(c, v) }
        // All at once, so the video restarts at most once.
        if !razer.isEmpty { controller.setRazer { s in razer.forEach { $0(&s) } } }
    }

    private func describe(only: Set<String>? = nil) -> String {
        controller.refresh()
        var out: [String: Any] = [:]
        for s in settings where only?.contains(s.name) ?? true {
            var entry: [String: Any] = ["value": s.value ?? "unknown", "allowed": s.allowed]
            if let gate = s.gate { entry["needs"] = "\(gate) off" }
            out[s.name] = entry
        }
        var result: [String: Any] = ["settings": out, "unsavedChanges": controller.isDirty]
        if only == nil {
            result["camera"] = controller.device.name
            result["activeProfile"] = controller.activeProfile
            result["profiles"] = controller.profileNames
        }
        let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private var settings: [Setting] {
        controller.device.controls.compactMap(setting) + (controller.supportsRazer ? razerSettings : [])
    }

    private func setting(_ c: UVCControl) -> Setting? {
        guard let r = controller.ranges[c.id] else { return nil }
        let raw = controller.value(c), gate = c.manualOnlyWhenOff
        switch c.id {
        case KiyoProUltra.autoExposure.id:
            return Setting(name: c.id, allowed: "true or false", value: controller.isAuto(c)) {
                Self.bool($0).map { .control(c, $0 ? 8 : 1) }
            }
        case KiyoProUltra.antiFlicker.id:
            let names = ["off", "50Hz", "60Hz"]
            return Setting(name: c.id, allowed: "off, 50Hz (Europe) or 60Hz (North America)", value: names.indices.contains(raw) ? names[raw] : nil) {
                ($0 as? String).flatMap(names.firstIndex).map { .control(c, $0) }
            }
        case KiyoProUltra.pan.id, KiyoProUltra.tilt.id:  // the camera counts in arc seconds
            return Setting(name: c.id, allowed: "\(r.min / 3600) to \(r.max / 3600) degrees", value: raw / 3600) {
                Self.int($0, r.min / 3600...r.max / 3600).map { .control(c, $0 * 3600) }
            }
        default: break
        }
        if case .toggle = c.kind {
            return Setting(name: c.id, allowed: "true or false", value: raw != 0) { Self.bool($0).map { .control(c, $0 ? 1 : 0) } }
        }
        if c.id == KiyoProUltra.backlight.id, r.min == 0, r.max == 1 {
            return Setting(name: c.id, allowed: "true or false", value: raw != 0) { Self.bool($0).map { .control(c, $0 ? 1 : 0) } }
        }
        let unit = c.id == KiyoProUltra.zoom.id ? " (100 = 1x)" : c.id == KiyoProUltra.whiteBalance.id ? " kelvin" : ""
        return Setting(name: c.id, allowed: "\(r.min) to \(r.max)\(unit), default \(r.defaultValue)", value: raw, gate: gate) {
            Self.int($0, r.min...max(r.min, r.max)).map { .control(c, $0) }
        }
    }

    private var razerSettings: [Setting] {
        let now = controller.razer
        func toggle(_ name: String, _ key: WritableKeyPath<RazerSettings, Bool?>) -> Setting {
            Setting(name: name, allowed: "true or false", value: now[keyPath: key]) { v in
                Self.bool(v).map { on in .razer { $0[keyPath: key] = on } }
            }
        }
        func choice<T>(_ name: String, _ key: WritableKeyPath<RazerSettings, T?>, _ options: [(String, T)], current: String?) -> Setting {
            Setting(name: name, allowed: options.map(\.0).joined(separator: ", "), value: current) { v in
                options.first { $0.0 == v as? String }.map { option in .razer { $0[keyPath: key] = option.1 } }
            }
        }
        let manual = KiyoProUltra.autoExposure.id
        return [
            toggle("mirror", \.mirror),
            toggle("noiseReduction3D", \.noiseReduction3D),
            toggle("noiseReduction2D", \.noiseReduction2D),
            toggle("faceFocus", \.faceFocus),
            toggle("stylizedLighting", \.stylizedLighting),
            toggle("responsiveTracking", \.responsiveTracking),
            toggle("lensCorrection", \.lensCorrection),
            choice("metering", \.metering, RazerCommand.Metering.allCases.map { ("\($0)", $0) }, current: now.metering.map { "\($0)" }),
            choice("hdr", \.hdr, RazerCommand.HDR.allCases.map { ($0.rawValue, $0) }, current: now.hdr?.rawValue),
            choice("mjpegQuality", \.mjpeg, RazerCommand.MJPEG.allCases.map { ($0.rawValue, $0) }, current: now.mjpeg?.rawValue),
            Setting(name: "mjpegLevel", allowed: "10 to 90; also sets mjpegQuality to manual", value: now.mjpegLevel) { v in
                Self.int(v, RazerCommand.mjpegLevels).map { level in .razer { $0.mjpeg = .manual; $0.mjpegLevel = level } }
            },
            Setting(name: "exposureCompensation", allowed: "-3.0 to 3.0 EV", value: now.exposureCompensation.map { Double($0) / 10 }) { v in
                Self.number(v).flatMap { (-3.0...3.0).contains($0) ? $0 : nil }.map { ev in
                    .razer { $0.exposureCompensation = Int((ev * 10).rounded()) }
                }
            },
            Setting(name: "iso", allowed: RazerCommand.isoSteps.map(String.init).joined(separator: ", "), value: now.iso, gate: manual) { v in
                Self.int(v, 100...6400).flatMap { RazerCommand.isoSteps.contains($0) ? $0 : nil }.map { iso in .razer { $0.iso = iso } }
            },
            Setting(name: "shutter", allowed: "10 to 2000, as 1/x second (60 = 1/60 s)",
                    value: now.shutterMicroseconds.map { Int((1_000_000 / Double($0)).rounded()) }, gate: manual) { v in
                Self.int(v, 10...2000).map { x in .razer { $0.shutterMicroseconds = 1_000_000 / x } }
            },
        ]
    }

    // MARK: JSON values. JSONSerialization gives NSNumber for both numbers and booleans; keep them apart.

    private static func isBool(_ v: Any) -> Bool { CFGetTypeID(v as CFTypeRef) == CFBooleanGetTypeID() }
    private static func bool(_ v: Any) -> Bool? { isBool(v) ? v as? Bool : nil }
    private static func number(_ v: Any) -> Double? { isBool(v) ? nil : (v as? NSNumber)?.doubleValue }
    private static func int(_ v: Any, _ range: ClosedRange<Int>) -> Int? {
        number(v).flatMap { Int(exactly: $0) }.flatMap { range.contains($0) ? $0 : nil }
    }
}
