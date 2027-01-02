import Darwin
import Foundation

func connectUnix(_ path: String) -> Int32? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0, var address = unixAddress(path) else { return nil }
    let done = withUnsafePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
    }
    if done == 0 { return fd }
    close(fd)
    return nil
}

func unixAddress(_ path: String) -> sockaddr_un? {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8) + [0]
    guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { return nil }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
    return address
}

/// avo-vmm's control socket, for Android's own screen (scanout 0): its frames
/// in shared memory, and touches and keys back (engine/hvf/vmm/src/control.rs
/// and frames.rs).
final class Engine: @unchecked Sendable {
    private let path: String
    private let commands: Int32
    private let events: Int32
    private let queue = DispatchQueue(label: "engine.commands")
    private let lock = NSLock()
    private var map: UnsafeMutableRawPointer?
    private var length = 0
    private(set) var width = 0, height = 0
    private var stride = 0
    private(set) var rgba = false
    private(set) var frames = 0
    /// The engine ended.
    var onEnd: (() -> Void)?

    init?(_ path: String) {
        guard let commands = connectUnix(path) else { return nil }
        guard let events = connectUnix(path) else { close(commands); return nil }
        self.path = path
        self.commands = commands
        self.events = events
        Thread.detachNewThread { [weak self] in self?.listen() }
    }

    func send(_ line: String) {
        queue.async { [commands] in
            let text = line + "\n"
            guard text.withCString({ write(commands, $0, strlen($0)) }) > 0 else { return }
            var answer = [UInt8](repeating: 0, count: 256)
            _ = read(commands, &answer, 256)
        }
    }

    private typealias ShmOpen = @convention(c) (UnsafePointer<CChar>, Int32, mode_t) -> Int32
    /// Variadic in C, so Swift does not import it.
    private static let shmOpen = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "shm_open"), to: ShmOpen.self)

    private func listen() {
        _ = "subscribe\n".withCString { write(events, $0, strlen($0)) }
        guard let file = fdopen(events, "r") else { return }
        var line: UnsafeMutablePointer<CChar>?
        var capacity = 0
        while getline(&line, &capacity, file) > 0, let line {
            let words = String(cString: line).split(whereSeparator: \.isWhitespace).map(String.init)
            guard words.count > 1, words[1] == "0" else { continue }
            if words[0] == "frames", let name = words.last, name.hasPrefix("shm:") { take(String(name.dropFirst(4))) }
            if words[0] == "frame" { lock.withLock { frames += 1 } }
        }
        free(line)
        fclose(file)
        queue.async { [commands] in close(commands) }
        onEnd?()
    }

    private func take(_ name: String) {
        let fd = Self.shmOpen(name, O_RDONLY, 0)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_size >= 4096,
              let new = mmap(nil, Int(info.st_size), PROT_READ, MAP_SHARED, fd, 0), new != MAP_FAILED else { return }
        let field = { (offset: Int) in Int(new.load(fromByteOffset: offset, as: UInt32.self)) }
        let size = Int(info.st_size)
        // "AVOF", and three buffers that fit in what is mapped.
        guard field(0) == 0x464f5641, field(20) >= field(12) * 4, field(36) >= field(20) * field(16), field(32) + 3 * field(36) <= size else {
            munmap(new, size)
            return
        }
        lock.withLock {
            if let map { munmap(map, length) }
            (map, length, width, height, stride, rgba) = (new, size, field(12), field(16), field(20), field(24) == 1)
        }
    }

    /// The newest frame, while `body` runs; nil before the first.
    func newest<T>(_ body: (_ pixels: UnsafeRawPointer, _ stride: Int) -> T) -> T? {
        lock.withLock {
            guard let map, map.load(fromByteOffset: 48, as: UInt64.self) > 0 else { return nil }
            let index = Int(map.load(fromByteOffset: 40, as: UInt32.self))
            guard index < 3 else { return nil }
            let offset = Int(map.load(fromByteOffset: 32, as: UInt32.self)) + index * Int(map.load(fromByteOffset: 36, as: UInt32.self))
            return body(UnsafeRawPointer(map) + offset, stride)
        }
    }
}
