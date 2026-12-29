import Foundation

/// A resolution and frame rate the camera can stream. Each app that opens the camera picks its own,
/// so this only sets Kiyo Control's preview (Synapse's resolution setting works the same way).
public struct VideoMode: Hashable, Sendable {
    public let width: Int
    public let height: Int
    public let fps: Int

    public init(width: Int, height: Int, fps: Int) {
        self.width = width
        self.height = height
        self.fps = fps
    }

    /// A format as the camera reports it. Frame rates are inexact (30 fps comes as 30.00003).
    public struct Format: Sendable {
        public let width: Int
        public let height: Int
        public let frameRates: [Double]

        public init(width: Int, height: Int, frameRates: [Double]) {
            self.width = width
            self.height = height
            self.frameRates = frameRates
        }
    }

    public var sizeLabel: String { height >= 2160 ? "4K" : "\(height)p" }
    public var label: String { "\(sizeLabel) \(fps)FPS" }

    /// Slower rates only clutter the menu: nobody wants a choppy preview.
    static let minimumFPS = 24

    /// Each size and rate once, largest size first, then fastest. Leaves out rates below `minimumFPS`,
    /// unless a size has nothing faster; then its fastest one stays.
    public static func options(_ formats: [Format]) -> [VideoMode] {
        let modes = Set(formats.flatMap { f in
            f.frameRates.map { VideoMode(width: f.width, height: f.height, fps: Int($0.rounded())) }
        })
        let fastest = Dictionary(grouping: modes) { [$0.width, $0.height] }.mapValues { $0.map(\.fps).max() ?? 0 }
        return modes.filter { $0.fps >= min(minimumFPS, fastest[[$0.width, $0.height]] ?? 0) }.sorted { ($0.width * $0.height, $0.fps) > ($1.width * $1.height, $1.fps) }
    }

    /// The options per size, in the same order, for a menu with a section per resolution.
    public static func grouped(_ options: [VideoMode]) -> [[VideoMode]] {
        options.reduce(into: []) { groups, mode in
            if let last = groups.last?.last, last.width == mode.width, last.height == mode.height {
                groups[groups.count - 1].append(mode)
            } else {
                groups.append([mode])
            }
        }
    }

    /// The saved choice if the camera still offers it, else the largest size at 30 fps, like Synapse.
    public static func preferred(_ options: [VideoMode], saved: VideoMode?) -> VideoMode? {
        if let saved, options.contains(saved) { return saved }
        return options.first { $0.fps == 30 } ?? options.first
    }

    /// For UserDefaults: "1920x1080@30".
    public var stored: String { "\(width)x\(height)@\(fps)" }

    public init?(_ stored: String) {
        let parts = stored.split(whereSeparator: { $0 == "x" || $0 == "@" }).compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(width: parts[0], height: parts[1], fps: parts[2])
    }
}
