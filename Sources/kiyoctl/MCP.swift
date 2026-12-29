import Foundation
import KiyoKit

/// Runs the MCP server on stdin/stdout, passing tool calls on to the Kiyo Control app.
func runMCP() -> Never {
    // Inside KiyoControl.app this executable sits next to the app's, so both have the same version.
    let app = Bundle.main.bundleURL
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    let server = MCPServer(version: version) { tool, arguments in
        do {
            let request = try ToolRequest.encode(tool, arguments)
            let reply: Data
            do { reply = try LocalSocket.send(request) } catch {
                guard openApp(app) else { return .error(notReachable) }
                reply = try LocalSocket.send(request)
            }
            return try JSONDecoder().decode(ToolResult.self, from: reply)
        } catch {
            return .error(notReachable)
        }
    }
    while let line = readLine() {
        guard !line.isEmpty, let reply = server.handle(Data(line.utf8)) else { continue }
        FileHandle.standardOutput.write(reply + Data("\n".utf8))
    }
    exit(0)
}

private let notReachable = """
Kiyo Control can't be reached. Ask the user to open Kiyo Control and turn on "Allow AI Assistants to Control the Camera" \
in its menu bar menu.
"""

/// Starts the app in the background if it isn't running, and waits until it answers.
private func openApp(_ app: URL) -> Bool {
    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = app.pathExtension == "app" ? ["-g", app.path] : ["-g", "-b", "io.github.kiyocontrol"]
    open.standardOutput = FileHandle.nullDevice  // stdout belongs to the protocol
    open.standardError = FileHandle.nullDevice
    guard (try? open.run()) != nil else { return false }
    open.waitUntilExit()
    guard open.terminationStatus == 0, let probe = try? ToolRequest.encode("get_settings", [:]) else { return false }
    for _ in 0..<16 {
        if (try? LocalSocket.send(probe)) != nil { return true }
        Thread.sleep(forTimeInterval: 0.5)
    }
    return false
}
