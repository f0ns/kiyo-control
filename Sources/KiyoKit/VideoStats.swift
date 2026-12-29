import Foundation

/// Measures what a still photo can't show, over about a second of video: grain that moves and flicker.
/// Works on blocks of brightness samples (0...255), so someone moving in the picture hardly counts.
public struct VideoStats {
    public static let blocks = 24 * 14, samplesPerBlock = 64

    private var previous: [UInt8] = []
    private var grainPerFrame: [Double] = []
    private var brightness: [Double] = []
    private var bright = 0, dark = 0, total = 0

    public init() {}

    /// One frame: `blocks` x `samplesPerBlock` brightness samples, block after block.
    public mutating func add(_ frame: [UInt8]) {
        guard frame.count == Self.blocks * Self.samplesPerBlock else { return }
        let n = Self.samplesPerBlock
        if !previous.isEmpty {
            let changes = (0..<Self.blocks).map { b in
                (b * n..<(b + 1) * n).reduce(0) { $0 + abs(Int(frame[$1]) - Int(previous[$1])) }
            }.sorted()
            // The calmest part of the picture that isn't clipped to a flat black or white.
            let textured = changes.filter { $0 > 0 }
            grainPerFrame.append(textured.isEmpty ? 0 : Double(textured[textured.count / 4]) / Double(n))
        }
        previous = frame
        brightness.append(Double(frame.reduce(0) { $0 + Int($1) }) / Double(frame.count))
        bright += frame.count { $0 >= 250 }
        dark += frame.count { $0 <= 5 }
        total += frame.count
    }

    public var frames: Int { brightness.count }
    public var averageBrightness: Double { brightness.isEmpty ? 0 : brightness.reduce(0, +) / Double(brightness.count) }
    /// Average change per pixel between frames in the calm parts. Around 0.5 is clean, above 1.5 is visible.
    public var grain: Double { grainPerFrame.isEmpty ? 0 : grainPerFrame.sorted()[grainPerFrame.count / 2] }
    /// How much the overall brightness jumps from frame to frame, in percent.
    public var flicker: Double {
        guard brightness.count > 1, averageBrightness > 0 else { return 0 }
        let jumps = zip(brightness, brightness.dropFirst()).map { abs($0 - $1) }
        return jumps.reduce(0, +) / Double(jumps.count) / averageBrightness * 100
    }

    public var summary: String {
        func percent(_ n: Int) -> Double { total == 0 ? 0 : Double(n) / Double(total) * 100 }
        return String(format: """
        Measured over %d frames of video: average brightness %.0f of 255, blown-out highlights %.1f%%, crushed shadows %.1f%%, \
        moving grain %.2f (0.5 is clean, above 1.5 is visible), brightness flicker %.2f%% per frame (above 1%% is visible).
        """, frames, averageBrightness, percent(bright), percent(dark), grain, flicker)
    }
}
