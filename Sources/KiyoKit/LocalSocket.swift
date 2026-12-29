import Foundation

/// One request, one reply over a Unix socket that only the current user can open. `kiyoctl mcp` uses it to
/// reach the running app. Messages end when the sender closes its side.
public enum LocalSocket {
    public static var defaultPath: String {
        URL.applicationSupportDirectory.appending(path: "KiyoControl/control.sock").path(percentEncoded: false)
    }

    public struct Failure: Error { public let message: String }

    static let maxRequest = 1 << 20, maxReply = 32 << 20

    /// Sends a request and waits for the reply. Throws if nobody is listening.
    public static func send(_ request: Data, to path: String = defaultPath, timeout: Int = 40) throws -> Data {
        let fd = try open(path) { connect($0, $1, $2) }
        defer { close(fd) }
        setTimeout(fd, seconds: timeout)
        guard writeAll(fd, request) else { throw Failure(message: "could not send") }
        shutdown(fd, SHUT_WR)
        guard let reply = readAll(fd, limit: maxReply), !reply.isEmpty else { throw Failure(message: "no reply") }
        return reply
    }

    static func open(_ path: String, _ attach: (Int32, UnsafePointer<sockaddr>, socklen_t) -> Int32) throws -> Int32 {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { throw Failure(message: "socket path too long") }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw Failure(message: "no socket") }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { attach(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard result == 0 else {
            close(fd)
            throw Failure(message: String(cString: strerror(errno)))
        }
        return fd
    }

    static func setTimeout(_ fd: Int32, seconds: Int) {
        var t = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &t, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &t, socklen_t(MemoryLayout<timeval>.size))
    }

    static func writeAll(_ fd: Int32, _ data: Data) -> Bool {
        data.withUnsafeBytes { raw in
            var sent = 0
            while sent < raw.count {
                let n = write(fd, raw.baseAddress! + sent, raw.count - sent)
                if n <= 0 { return false }
                sent += n
            }
            return true
        }
    }

    /// Everything until the other side is done, or nil on an error, timeout or too much data.
    static func readAll(_ fd: Int32, limit: Int) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
            let n = read(fd, &buffer, buffer.count)
            if n == 0 { return data }
            guard n > 0, data.count + n <= limit else { return nil }
            data.append(contentsOf: buffer[0..<n])
        }
    }
}

/// The app's side of `LocalSocket`. Stops listening when released.
public final class LocalSocketServer {
    /// Called on the main queue. Call `reply` once, from any queue.
    public typealias Handler = (_ request: Data, _ reply: @escaping (Data) -> Void) -> Void

    private let path: String
    private let source: DispatchSourceRead

    public init(path: String = LocalSocket.defaultPath, handler: @escaping Handler) throws {
        self.path = path
        unlink(path)  // left behind by a crash
        let fd = try LocalSocket.open(path) { bind($0, $1, $2) }
        guard chmod(path, 0o600) == 0, listen(fd, 8) == 0 else {
            close(fd)
            throw LocalSocket.Failure(message: String(cString: strerror(errno)))
        }
        let work = DispatchQueue(label: "control.socket", attributes: .concurrent)
        source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: work)
        source.setEventHandler {
            let client = accept(fd, nil, nil)
            guard client >= 0 else { return }
            var uid = uid_t(), gid = gid_t()
            guard getpeereid(client, &uid, &gid) == 0, uid == getuid() else { close(client); return }
            var on: Int32 = 1
            setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
            LocalSocket.setTimeout(client, seconds: 5)
            work.async {
                guard let request = LocalSocket.readAll(client, limit: LocalSocket.maxRequest) else { close(client); return }
                DispatchQueue.main.async {
                    handler(request) { reply in
                        work.async {
                            _ = LocalSocket.writeAll(client, reply)
                            close(client)
                        }
                    }
                }
            }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
    }

    deinit {
        source.cancel()
        unlink(path)
    }
}
