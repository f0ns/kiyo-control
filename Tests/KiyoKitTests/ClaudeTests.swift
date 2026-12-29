import Foundation
import Testing
@testable import KiyoKit

@Suite struct CameraToolsTests {
    let fake = FakeTransport()
    let store = ProfileStore(root: FileManager.default.temporaryDirectory.appending(path: "kiyo-mcp-\(UUID().uuidString)"))
    let controller: CameraController
    let tools: CameraTools

    init() {
        fake.stub(K.zoom, cur: 150, min: 100, max: 400, def: 110)
        fake.stub(K.pan, cur: 0, min: -36000, max: 36000)
        fake.stub(K.autoExposure, cur: 8, def: 8)
        fake.stub(K.autoFocus, cur: 1, def: 1)
        fake.stub(K.focus, cur: 142, min: 1, max: 450, def: 1)
        let fake = fake
        controller = CameraController(store: store) { UVCCamera(transport: fake) }
        controller.poll()
        tools = CameraTools(controller: controller) { $0(.success((Data([1, 2, 3]), VideoStats()))) }
    }

    func run(_ tool: String, _ json: String = "{}") throws -> ToolResult {
        let arguments = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        var result: ToolResult?
        tools.run(tool, arguments) { result = $0 }
        return try #require(result)
    }

    @Test func changesAreLiveButNotSaved() throws {
        let r = try run("change_settings", #"{"settings": {"zoom": 200, "pan": 5, "hdr": "bright", "noiseReduction3D": true}}"#)
        #expect(!r.isError)
        #expect(controller.values["zoom"] == 200)
        #expect(controller.values["pan"] == 18000)
        #expect(controller.razer.hdr == .bright)
        #expect(controller.isDirty)
        #expect(store.profile(named: "Default")?.values["zoom"] == 150)
        #expect(try !run("revert").isError)
        #expect(controller.values["zoom"] == 150)
    }

    @Test(arguments: [
        #"{"zoom": 200, "nope": 1}"#, #"{"zoom": 200, "hdr": "maximum"}"#, #"{"zoom": 200, "mirror": 1}"#,
        #"{"zoom": 200, "iso": 450, "autoExposure": false}"#, #"{"zoom": true}"#, #"{"zoom": 900}"#, #"{"zoom": 1e300}"#,
        #"{"zoom": 200, "focus": 100}"#, #"{"zoom": 200, "iso": 400}"#,
    ])
    func aMistakeChangesNothing(settings: String) throws {
        let writes = fake.writes.count
        #expect(try run("change_settings", "{\"settings\": \(settings)}").isError)
        #expect(fake.writes.count == writes)
    }

    @Test func turningAutoOffInTheSameCallAllowsManualValues() throws {
        #expect(try !run("change_settings", #"{"settings": {"iso": 400, "shutter": 50, "autoExposure": false, "autoFocus": false, "focus": 90}}"#).isError)
        #expect(controller.razer.shutterMicroseconds == 20_000)
        #expect(controller.values["focus"] == 90)
        #expect(fake.writes.contains(RazerCommand.iso(400)))
    }

    @Test func savesToTheActiveOrANewProfile() throws {
        _ = try run("change_settings", #"{"settings": {"zoom": 200}}"#)
        #expect(try !run("save_profile", #"{"name": "Video"}"#).isError)
        #expect(controller.activeProfile == "Video")
        #expect(store.profile(named: "Default")?.values["zoom"] == 150)
        #expect(try run("save_profile", #"{"name": "Default"}"#).isError)  // never overwrites another profile
        #expect(try !run("switch_profile", #"{"name": "Default"}"#).isError)
        #expect(try run("switch_profile", #"{"name": "Nope"}"#).isError)
    }

    @Test func photoAndSettings() throws {
        #expect(try run("take_photo").jpeg == Data([1, 2, 3]))
        let text = try run("get_settings").text
        #expect(text.contains("\"noiseReduction3D\"") && text.contains("\"unknown\""))
    }

    @Test func otherModelsHaveNoRazerSettings() throws {
        let fake = fake
        let c = CameraController(store: store) { UVCCamera(transport: fake, device: .kiyoX) }
        fake.stub(K.zoom, cur: 150, min: 100, max: 400)
        c.poll()
        var result: ToolResult?
        CameraTools(controller: c) { _ in }.run("change_settings", ["settings": ["hdr": "dark"]]) { result = $0 }
        #expect(result?.isError == true)
    }

    @Test func noCamera() {
        let c = CameraController(store: store) { nil }
        var result: ToolResult?
        CameraTools(controller: c) { _ in }.run("get_settings", [:]) { result = $0 }
        #expect(result?.isError == true)
    }
}

@Suite struct MCPServerTests {
    let server = MCPServer(version: "1") { tool, _ in ToolResult(tool, jpeg: tool == "take_photo" ? Data([255]) : nil) }

    func ask(_ json: String) throws -> [String: Any] {
        let reply = try #require(server.handle(Data(json.utf8)))
        #expect(!reply.contains(UInt8(ascii: "\n")))
        return try #require(JSONSerialization.jsonObject(with: reply) as? [String: Any])
    }

    @Test func handshake() throws {
        let r = try ask(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26"}}"#)
        #expect((r["result"] as? [String: Any])?["protocolVersion"] as? String == "2025-03-26")
        #expect(server.handle(Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)) == nil)
    }

    @Test func listsTools() throws {
        let r = try ask(#"{"jsonrpc":"2.0","id":"a","method":"tools/list"}"#)
        #expect(r["id"] as? String == "a")
        #expect(((r["result"] as? [String: Any])?["tools"] as? [Any])?.count == 6)
    }

    @Test func photoBecomesAnImage() throws {
        let r = try ask(#"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"take_photo"}}"#)
        let content = (r["result"] as? [String: Any])?["content"] as? [[String: Any]]
        #expect(content?.last?["data"] as? String == "/w==")
    }

    @Test func errors() throws {
        #expect(try ask("junk")["error"] != nil)
        #expect(try ask(#"{"id":3,"method":"nope"}"#)["error"] != nil)
        #expect(try ask(#"{"id":3,"method":"tools/call","params":{"name":"nope"}}"#)["error"] != nil)
    }
}

@Suite struct LocalSocketTests {
    @Test func roundTripAndPrivate() async throws {
        let path = "/tmp/kiyo-\(UUID().uuidString.prefix(8)).sock"
        var server: LocalSocketServer? = try LocalSocketServer(path: path) { request, reply in reply(request + Data("!".utf8)) }
        let mode = try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
        let big = Data(repeating: 65, count: 300_000)
        let reply = try await Task.detached { try LocalSocket.send(big, to: path) }.value
        #expect(reply.count == big.count + 1)
        withExtendedLifetime(server) {}
        server = nil
        #expect(throws: LocalSocket.Failure.self) { try LocalSocket.send(big, to: path) }
    }
}

@Suite struct VideoStatsTests {
    static let size = VideoStats.blocks * VideoStats.samplesPerBlock

    func stats(_ frame: (Int, Int) -> Int) -> VideoStats {
        var s = VideoStats()
        for f in 0..<20 { s.add((0..<Self.size).map { UInt8(frame(f, $0)) }) }
        return s
    }

    @Test func stillPictureIsClean() {
        let s = stats { _, i in 100 + i % 7 }
        #expect(s.grain == 0 && s.flicker == 0 && s.frames == 20)
    }

    @Test func grainIsNotFlicker() {
        let s = stats { f, i in 100 + ((f + i) % 2) * 4 }
        #expect(s.grain == 4)
        #expect(s.flicker < 0.1)
    }

    @Test func movementInPartOfThePictureIsNotGrain() {
        let s = stats { f, i in i < Self.size / 2 ? (f * 37 + i) % 200 : 100 + ((f + i) % 2) }
        #expect(s.grain == 1)
    }

    @Test func flicker() {
        #expect(stats { f, _ in f % 2 == 0 ? 100 : 110 }.flicker > 5)
    }
}
