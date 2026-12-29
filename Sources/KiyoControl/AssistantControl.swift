@preconcurrency import AVFoundation
import CoreImage
import KiyoKit
import SwiftUI

/// Lets an AI assistant (any MCP client) read and change the settings and take photos, through `kiyoctl mcp`. Off until the user turns it on.
@MainActor
final class AssistantControl: ObservableObject {
    @Published var allowed: Bool {
        didSet {
            UserDefaults.standard.set(allowed, forKey: Self.key)
            update()
        }
    }
    @Published private(set) var problem: String?

    private static let key = "allowAssistant"
    private let model: CameraModel
    private var server: LocalSocketServer?

    init(model: CameraModel) {
        self.model = model
        allowed = UserDefaults.standard.bool(forKey: Self.key)
        update()
    }

    private func update() {
        server = nil
        problem = nil
        guard allowed else { return }
        let tools = CameraTools(controller: model.controller) { done in
            MainActor.assumeIsolated { PhotoGrabber.take(at: self.model.controller.cameraLocation, done: done) }
        }
        do {
            server = try LocalSocketServer { [weak self] data, reply in
                MainActor.assumeIsolated {
                    func finish(_ result: ToolResult) { reply((try? JSONEncoder().encode(result)) ?? Data()) }
                    guard let self, let request = ToolRequest.decode(data) else { return finish(.error("Bad request")) }
                    self.model.perform { _ in tools.run(request.tool, request.arguments, done: finish) }
                }
            }
        } catch {
            problem = "Could not start: \((error as? LocalSocket.Failure)?.message ?? "\(error)")"
        }
    }

    static var helper: String { Bundle.main.bundleURL.appending(path: "Contents/MacOS/kiyoctl").path(percentEncoded: false) }
    static var codeCommand: String { "claude mcp add --scope user kiyo -- \"\(helper)\" mcp" }
    static var config: String {
        """
        {
          "mcpServers": {
            "kiyo": { "command": "\(helper)", "args": ["mcp"] }
          }
        }
        """
    }
}

/// Takes one photo, and measures a second of video, with its own capture session, so it also works with the window closed or the preview off.
final class PhotoGrabber: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    typealias Shot = (jpeg: Data, stats: VideoStats)
    struct Failure: LocalizedError { let errorDescription: String? }

    private static let queue = DispatchQueue(label: "photo")
    private let session = AVCaptureSession()
    private var done: ((Result<Shot, Error>) -> Void)?
    private var firstFrame: Date?
    private var stats = VideoStats()

    @MainActor
    static func take(at location: UInt32?, done: @escaping (Result<Shot, Error>) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            queue.async {
                guard granted else { return done(.failure(Failure(errorDescription: "Kiyo Control has no camera access. Allow it in System Settings › Privacy & Security › Camera."))) }
                guard let device = kiyoCaptureDevice(at: location) else { return done(.failure(Failure(errorDescription: "Kiyo not found"))) }
                PhotoGrabber().start(device, done)
            }
        }
    }

    private func start(_ device: AVCaptureDevice, _ done: @escaping (Result<Shot, Error>) -> Void) {
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            return done(.failure(Failure(errorDescription: "Could not open the camera")))
        }
        self.done = done
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: Self.queue)
        session.addOutput(output)

        // Starting a session resets the camera's mode, also for the preview. Put it back.
        let mode = (device.activeFormat, device.activeVideoMinFrameDuration, device.activeVideoMaxFrameDuration)
        session.startRunning()
        if (try? device.lockForConfiguration()) != nil {
            device.activeFormat = mode.0
            if mode.1 > device.activeVideoMaxFrameDuration {
                device.activeVideoMaxFrameDuration = mode.2
                device.activeVideoMinFrameDuration = mode.1
            } else {
                device.activeVideoMinFrameDuration = mode.1
                device.activeVideoMaxFrameDuration = mode.2
            }
            device.unlockForConfiguration()
        }
        // Keeps self alive until then, too.
        Self.queue.asyncAfter(deadline: .now() + 15) {
            self.finish(.failure(Failure(errorDescription: "The camera sent no picture. Another app may be blocking it.")))
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard done != nil, let buffer = CMSampleBufferGetImageBuffer(sample) else { return }
        if firstFrame == nil { firstFrame = Date() }
        let running = Date().timeIntervalSince(firstFrame!)
        // Auto exposure needs a moment to settle after the stream starts or a setting changes.
        guard running >= 2 else { return }
        measure(buffer)
        guard stats.frames >= 24, running >= 3 else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        let scale = min(1, 1280 / image.extent.width)
        let small = image.applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: scale])
        let jpeg = CIContext().jpegRepresentation(of: small, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
        finish(jpeg.map { .success(($0, stats)) } ?? .failure(Failure(errorDescription: "Could not encode the picture")))
    }

    /// Samples 8x8 pixels, at full resolution, in each block of a 24x14 grid. Green stands in for brightness.
    private func measure(_ buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self) else { return }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer), row = CVPixelBufferGetBytesPerRow(buffer)
        var samples: [UInt8] = []
        samples.reserveCapacity(VideoStats.blocks * VideoStats.samplesPerBlock)
        for by in 0..<14 {
            for bx in 0..<24 {
                let x0 = width * bx / 24, y0 = height * by / 14
                for y in y0..<y0 + 8 { for x in x0..<x0 + 8 { samples.append(base[y * row + x * 4 + 1]) } }
            }
        }
        stats.add(samples)
    }

    private func finish(_ result: Result<Shot, Error>) {
        guard let done else { return }
        self.done = nil
        session.stopRunning()
        done(result)
    }
}

/// How to connect an assistant, from the ⋯ menu.
struct AssistantSheet: View {
    @ObservedObject var assistant: AssistantControl
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Talk to your camera").font(.title3.bold())
            Text("Ask your AI assistant things like “Give me the best settings for recording a video”. It can look through the camera, change settings and, when you agree, save them.")
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Allow AI assistants to control the camera", isOn: $assistant.allowed).toggleStyle(.switch).tint(.accentGreen)
            if let problem = assistant.problem { Text(problem).foregroundStyle(.yellow) }
            Text("While this is on, programs you run on this Mac can take photos with the camera through Kiyo Control. Photos an assistant takes are sent to the company behind it.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Text("Connect once").bold()
            row("Claude Code", "Paste the command in Terminal.", AssistantControl.codeCommand)
            row("Claude Desktop", "Settings › Developer › Edit Config, then restart Claude.", AssistantControl.config)
            row("Other apps", "Any assistant that can run a local MCP server, such as Cursor.", AssistantControl.config)
            HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction) }
        }
        .padding(24)
        .frame(width: 460)
    }

    private func row(_ title: String, _ help: String, _ text: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(help).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            CopyButton(text: text)
        }
    }
}

struct CopyButton: View {
    let text: String
    @State private var copied = false

    var body: some View {
        Button(copied ? "Copied" : "Copy") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
        }
    }
}
