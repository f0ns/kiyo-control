import Foundation

/// The Model Context Protocol over stdio, as far as tools need it. `kiyoctl mcp` runs this and passes tool
/// calls on to the app. https://modelcontextprotocol.io
public struct MCPServer {
    public typealias Call = (_ tool: String, _ arguments: [String: Any]) -> ToolResult

    static let protocolVersions = ["2025-06-18", "2025-03-26", "2024-11-05"]
    private let version: String
    private let call: Call

    public init(version: String, call: @escaping Call) {
        self.version = version
        self.call = call
    }

    /// Handles one line of input. Returns the reply line, or nil for notifications.
    public func handle(_ line: Data) -> Data? {
        guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else {
            return reply(NSNull(), error: -32700, "Not a JSON-RPC message")
        }
        guard let id = message["id"], let method = message["method"] as? String else { return nil }
        let params = message["params"] as? [String: Any] ?? [:]
        switch method {
        case "initialize":
            let wanted = params["protocolVersion"] as? String ?? ""
            return reply(id, result: [
                "protocolVersion": Self.protocolVersions.contains(wanted) ? wanted : Self.protocolVersions[0],
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": ["name": "kiyo-control", "title": "Kiyo Control", "version": version],
                "instructions": Self.instructions,
            ])
        case "ping": return reply(id, result: [:])
        case "tools/list": return reply(id, result: ["tools": Self.tools])
        case "tools/call":
            guard let name = params["name"] as? String, Self.tools.contains(where: { $0["name"] as? String == name }) else {
                return reply(id, error: -32602, "Unknown tool")
            }
            let result = call(name, params["arguments"] as? [String: Any] ?? [:])
            var content: [[String: Any]] = [["type": "text", "text": result.text]]
            if let jpeg = result.jpeg {
                content.append(["type": "image", "data": jpeg.base64EncodedString(), "mimeType": "image/jpeg"])
            }
            return reply(id, result: ["content": content, "isError": result.isError])
        default: return reply(id, error: -32601, "Unknown method \(method)")
        }
    }

    private func reply(_ id: Any, result: [String: Any]) -> Data? { encode(["jsonrpc": "2.0", "id": id, "result": result]) }
    private func reply(_ id: Any, error code: Int, _ message: String) -> Data? {
        encode(["jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message] as [String: Any]])
    }
    private func encode(_ object: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    static let instructions = """
    Controls the user's Razer Kiyo webcam through the Kiyo Control app. When asked for good settings: read the \
    settings, take a photo, change what the picture needs, take another photo to compare, and repeat if needed. \
    Changes are live but not saved: tell the user what you changed and why, and save only when they agree; revert undoes them. \
    Tips: noiseReduction3D removes moving grain. antiFlicker must match the mains frequency. For video, a fixed shutter of \
    twice the frame rate and a fixed white balance keep the picture steady; auto is safer when the light changes. \
    HDR helps with bright windows but limits 1080p60 to 30 fps. hdr, lensCorrection and mjpegQuality are ignored while \
    another app is using the camera, so ask the user to close it first. Resolution and frame rate are chosen in the \
    recording app, not here.
    """

    static let tools: [[String: Any]] = [
        tool("get_settings", "Read settings", "All camera settings with their current value and allowed values, and the saved profiles.", readOnly: true),
        tool("change_settings", "Change settings", "Change one or more settings, live but not saved. Names and allowed values come from get_settings.",
             properties: ["settings": ["type": "object", "description": "Setting names with their new values, e.g. {\"hdr\": \"dark\", \"noiseReduction3D\": true}"]],
             required: ["settings"]),
        tool("take_photo", "Take a photo", "Take a photo with the camera, to judge the settings. Also measures a second of video for what a photo can't show: moving grain and flicker. Takes a few seconds.", readOnly: true),
        tool("save_profile", "Save profile", "Save the current settings, so they are applied whenever the camera is connected. Ask the user first.",
             properties: ["name": ["type": "string", "description": "Name for a new profile. Leave out to overwrite the active profile."]]),
        tool("switch_profile", "Switch profile", "Apply a saved profile. Unsaved changes are lost.",
             properties: ["name": ["type": "string"]], required: ["name"]),
        tool("revert", "Revert", "Undo unsaved changes: go back to the saved settings of the active profile."),
    ]

    private static func tool(_ name: String, _ title: String, _ description: String, readOnly: Bool = false,
                             properties: [String: Any] = [:], required: [String] = []) -> [String: Any] {
        ["name": name, "title": title, "description": description,
         "inputSchema": ["type": "object", "properties": properties, "required": required] as [String: Any],
         "annotations": ["readOnlyHint": readOnly, "openWorldHint": false]]
    }
}

/// A tool call on its way from `kiyoctl mcp` to the app.
public enum ToolRequest {
    public static func encode(_ tool: String, _ arguments: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["tool": tool, "arguments": arguments] as [String: Any])
    }

    public static func decode(_ data: Data) -> (tool: String, arguments: [String: Any])? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let tool = o["tool"] as? String else { return nil }
        return (tool, o["arguments"] as? [String: Any] ?? [:])
    }
}
