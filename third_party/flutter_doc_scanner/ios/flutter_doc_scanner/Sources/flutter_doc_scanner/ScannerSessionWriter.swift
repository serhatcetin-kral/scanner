import Foundation
import Darwin

/// Session files are recovery evidence, not deletion authority.
final class ScannerSessionWriter {
    struct Manifest: Codable {
        let version: Int
        let producer: String
        let sessionId: String
        let files: [String]
    }

    enum SessionError: Error {
        case invalidManifest, invalidData, systemCall(Int32)
    }

    let directory: URL
    let sessionId: String
    private var planned: Set<String> = []

    init(base: URL, id: UUID = UUID()) throws {
        let root = base.appendingPathComponent("scanner_sessions/v1", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        sessionId = id.uuidString.lowercased()
        directory = root.appendingPathComponent(sessionId, isDirectory: true)
        // mkdir is exclusive: an existing session must never be reused.
        guard mkdir(directory.path, 0o700) == 0 else { throw SessionError.systemCall(errno) }
        try publishManifest(files: [], initial: true)
    }

    static func validate(_ manifest: Manifest, sessionId: String) throws {
        guard manifest.version == 1,
              manifest.producer == "flutter_doc_scanner.ios",
              manifest.sessionId == sessionId,
              UUID(uuidString: sessionId)?.uuidString.lowercased() == sessionId,
              Set(manifest.files).count == manifest.files.count,
              manifest.files.allSatisfy({ name in
                  let parts = name.split(separator: ".", omittingEmptySubsequences: false)
                  return parts.count == 2 && UUID(uuidString: String(parts[0]))?.uuidString.lowercased() == String(parts[0]) &&
                      (parts[1] == "png" || parts[1] == "jpg")
              }) else { throw SessionError.invalidManifest }
    }

    func prepare(_ names: [String]) throws {
        guard planned.isEmpty else { throw SessionError.invalidManifest }
        try publishManifest(files: names, initial: false)
        planned = Set(names)
    }

    func write(_ data: Data, name: String) throws -> String {
        guard planned.contains(name), !data.isEmpty else { throw SessionError.invalidData }
        let temporary = directory.appendingPathComponent("pending-\(UUID().uuidString.lowercased()).tmp")
        try writeExclusive(data, to: temporary)
        let target = directory.appendingPathComponent(name)
        // Darwin's exclusive rename publishes atomically without replacing a file.
        guard renamex_np(temporary.path, target.path, UInt32(RENAME_EXCL)) == 0 else {
            throw SessionError.systemCall(errno)
        }
        return target.path
    }

    private func publishManifest(files: [String], initial: Bool) throws {
        let manifest = Manifest(version: 1, producer: "flutter_doc_scanner.ios", sessionId: sessionId, files: files)
        try Self.validate(manifest, sessionId: sessionId)
        let data = try JSONEncoder().encode(manifest)
        let temp = directory.appendingPathComponent("manifest-\(UUID().uuidString.lowercased()).tmp")
        try writeExclusive(data, to: temp)
        let target = directory.appendingPathComponent("manifest.json")
        let status = initial ? renamex_np(temp.path, target.path, UInt32(RENAME_EXCL)) : rename(temp.path, target.path)
        guard status == 0 else { throw SessionError.systemCall(errno) }
    }

    private func writeExclusive(_ data: Data, to url: URL) throws {
        let fd = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw SessionError.systemCall(errno) }
        defer { close(fd) }
        try data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(fd, buffer.baseAddress!.advanced(by: offset), buffer.count - offset)
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { throw SessionError.systemCall(errno) }
                offset += written
            }
        }
        guard fsync(fd) == 0 else { throw SessionError.systemCall(errno) }
    }
}
