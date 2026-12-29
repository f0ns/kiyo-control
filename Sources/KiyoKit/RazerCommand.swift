/// Razer-specific settings of the Kiyo Pro Ultra. They are 8-byte commands written to selector 1 of
/// extension unit 6 (GUID 23e49ed0-1178-4f31-ae52-d2fb8a8d3b48). Byte layouts come from USB captures
/// of Synapse, documented in https://github.com/soyersoyer/cameractrls/issues/19.
///
/// Saving to the camera's memory (`saveToCamera`) is kept separate from the setting commands.
public enum RazerCommand {
    public static let unit: UInt8 = 6
    public static let commandSelector: UInt8 = 1
    public static let resultSelector: UInt8 = 2

    public enum Metering: Int, CaseIterable, Codable, Sendable {
        case average = 0, center = 1, face = 5
    }

    /// HDR, tuned for a dark or a bright room.
    public enum HDR: String, CaseIterable, Codable, Sendable { case off, dark, bright }

    /// How strongly the camera compresses MJPEG video: automatic (favouring speed or quality) or a fixed level.
    public enum MJPEG: String, CaseIterable, Codable, Sendable { case performance, quality, manual }

    public static let mjpegLevels = 10...90

    public static let isoSteps = [100, 200, 400, 800, 1600, 3200, 6400]

    public static func mirror(_ on: Bool) -> [UInt8] { cmd(0xC0, 0x0E, 0x03, on ? 1 : 0) }
    public static func noiseReduction3D(_ on: Bool) -> [UInt8] { cmd(0xC0, 0x0E, 0x01, on ? 1 : 0) }
    public static func noiseReduction2D(_ on: Bool) -> [UInt8] { cmd(0xC0, 0x0E, 0x02, on ? 1 : 0) }
    public static func metering(_ m: Metering) -> [UInt8] { cmd(0xC0, 0x0E, 0x04, UInt8(m.rawValue)) }

    /// Exposure compensation in tenths of a stop, -30...30 (-3.0 to +3.0 EV).
    public static func exposureCompensation(_ tenths: Int) -> [UInt8] {
        cmd(0xC0, 0x0E, 0x05, UInt8(min(max(tenths, -30), 30) + 30))
    }

    /// Manual ISO, one of `isoSteps`.
    public static func iso(_ value: Int) -> [UInt8] {
        let index = isoSteps.firstIndex(of: value) ?? 0
        return cmd(0xC0, 0x09, 0x01, UInt8(index + 1))
    }

    /// Manual shutter time in microseconds (500 = 1/2000 s ... 100000 = 1/10 s), big-endian in bytes 4-6.
    public static func shutter(microseconds: Int) -> [UInt8] {
        let v = min(max(microseconds, 500), 100_000)
        return [0xC0, 0x09, 0x05, 0x00, UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF), 0x00]
    }

    /// Autofocus mode (Standard/Face) and lighting (Standard/Stylized) are one command.
    public static func focus(face: Bool, stylized: Bool) -> [UInt8] {
        [0xC0, 0x0A, 0x01, face ? 1 : 0, 0, 0, 0, stylized ? 1 : 0]
    }

    public static func tracking(responsive: Bool) -> [UInt8] { cmd(0xFF, 0x06, responsive ? 0 : 1) }

    /// Lens distortion compensation. See `StreamSetting`.
    public static func lensCorrection(_ on: Bool) -> [UInt8] { cmd(0xFF, 0x01, on ? 1 : 0, 0x03) }

    /// HDR on/off, followed by the room when on. See `StreamSetting`.
    public static func hdr(_ mode: HDR) -> [[UInt8]] {
        mode == .off ? [cmd(0xFF, 0x02, 0)] : [cmd(0xFF, 0x02, 1), cmd(0xFF, 0x07, mode == .bright ? 1 : 0)]
    }

    /// See `StreamSetting`.
    public static func mjpeg(_ mode: MJPEG) -> [UInt8] {
        switch mode {
        case .performance: cmd(0xC0, 0x0E, 0x09, 1, 0, 0, 5)
        case .quality: cmd(0xC0, 0x0E, 0x09, 1, 0, 0, 7)
        case .manual: cmd(0xC0, 0x0E, 0x09, 0)
        }
    }

    /// Level for `MJPEG.manual`, 10 (small) to 90 (sharp).
    public static func mjpegLevel(_ level: Int) -> [UInt8] {
        cmd(0xC0, 0x0E, 0x0B, UInt8(min(max(level, mjpegLevels.lowerBound), mjpegLevels.upperBound)))
    }

    /// Settings the camera only picks up when a stream starts. Measured with HDR: it ignores the command when
    /// sent while it streams, even after a restart. So: stop the stream, send, start again.
    public enum StreamSetting: Hashable, Sendable { case lensCorrection, hdr, mjpeg }

    /// The stream setting a command belongs to, or nil if it takes effect immediately.
    public static func streamSetting(_ command: [UInt8]) -> StreamSetting? {
        func starts(_ prefix: UInt8...) -> Bool { command.starts(with: prefix) }
        if starts(0xFF, 0x01) { return .lensCorrection }
        if starts(0xFF, 0x02) || starts(0xFF, 0x07) { return .hdr }
        if starts(0xC0, 0x0E, 0x09) || starts(0xC0, 0x0E, 0x0B) { return .mjpeg }
        return nil
    }

    /// Asks for the firmware version. Changes nothing.
    public static let readFirmware = cmd(0xC0, 0x03, 0x01)

    /// Firmware version in Razer's own numbering, e.g. "1.0.6.1", from the reply to `readFirmware`.
    static func firmwareVersion(reply: [UInt8]) -> String? {
        guard reply.count == 8, reply[2...5].contains(where: { $0 != 0 }) else { return nil }
        return reply[2...5].map(String.init).joined(separator: ".")
    }

    private static func cmd(_ bytes: UInt8...) -> [UInt8] {
        bytes + [UInt8](repeating: 0, count: 8 - bytes.count)
    }
}

extension UVCCamera {
    /// Stores the camera's current settings in its memory, like Synapse's Save: the camera loads them
    /// at power-up, also on other computers. Sends exactly what Synapse sends.
    public func saveToCamera() throws {
        try send([0xC0, 0x09, 0x0A, 0, 0, 0, 0, 0])
        try send([0xC0, 0x03, 0xA8, 0, 0, 0, 0, 0])
    }

    /// Firmware version as Razer's updater shows it, or nil if the camera doesn't tell.
    public func razerFirmware() -> String? {
        guard device.razerCommands, let reply = try? send(RazerCommand.readFirmware) else { return nil }
        return RazerCommand.firmwareVersion(reply: reply)
    }

    /// Sends a Razer command and returns the camera's reply from the result register.
    @discardableResult
    public func send(_ command: [UInt8]) throws -> [UInt8] {
        try rawSet(unit: RazerCommand.unit, selector: RazerCommand.commandSelector, bytes: command)
        return (try? raw(.getCur, unit: RazerCommand.unit, selector: RazerCommand.resultSelector, length: 8)) ?? []
    }
}
