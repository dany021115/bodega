import Foundation

/// How Bodega talks to this app: a socket only the user can reach, one JSON
/// line asked, JSON lines back, the last with `done` or `error`.
final class Server: @unchecked Sendable {
    typealias Reply = @Sendable ([String: Any]) -> Void
    let path: String
    private let fd: Int32

    init(_ path: String, _ handle: @escaping @Sendable ([String: Any], @escaping Reply) async throws -> [String: Any]) throws {
        self.path = path
        unlink(path)
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0, var address = unixAddress(path) else { throw Failure("no socket at \(path)") }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0, chmod(path, 0o600) == 0, listen(fd, 8) == 0 else { throw Failure(String(cString: strerror(errno))) }
        Thread.detachNewThread { [fd] in
            while true {
                let client = accept(fd, nil, nil)
                if client < 0 { if errno == EINTR { continue } else { return } }
                Thread.detachNewThread { Self.serve(client, handle) }
            }
        }
    }

    private static func serve(_ client: Int32, _ handle: @escaping @Sendable ([String: Any], @escaping Reply) async throws -> [String: Any]) {
        guard let file = fdopen(client, "r+") else { close(client); return }
        var line: UnsafeMutablePointer<CChar>?
        var capacity = 0
        guard getline(&line, &capacity, file) > 0, let line,
              let request = try? JSONSerialization.jsonObject(with: Data(bytes: line, count: strlen(line))) as? [String: Any] else {
            fclose(file)
            return
        }
        free(line)
        let output = NSLock()
        let reply: Reply = { answer in
            guard var data = try? JSONSerialization.data(withJSONObject: answer) else { return }
            data.append(10)
            output.withLock { _ = data.withUnsafeBytes { write(client, $0.baseAddress, $0.count) } }
        }
        Task {
            do { reply(try await handle(request, reply).merging(["done": true]) { $1 }) } catch {
                reply(["error": error.localizedDescription, "problem": (error as? InstallFailure)?.problem.rawValue ?? "other"])
            }
            fclose(file)
        }
    }

    /// Asks the app that already runs; its last line.
    static func ask(_ path: String, _ request: [String: Any]) -> [String: Any]? {
        guard let fd = connectUnix(path), let file = fdopen(fd, "r+"), var data = try? JSONSerialization.data(withJSONObject: request) else { return nil }
        defer { fclose(file) }
        data.append(10)
        _ = data.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        var line: UnsafeMutablePointer<CChar>?
        var capacity = 0
        var last: [String: Any]?
        while getline(&line, &capacity, file) > 0, let line {
            last = try? JSONSerialization.jsonObject(with: Data(bytes: line, count: strlen(line))) as? [String: Any]
        }
        free(line)
        return last
    }
}
