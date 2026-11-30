import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}
func expectError(_ block: () throws -> Void) {
    do { try block(); fatalError("Expected failure") } catch { }
}
let base = FileManager.default.temporaryDirectory.appendingPathComponent("scanner-writer-tests-\(UUID())")
try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: base) }
let id = UUID()
let writer = try ScannerSessionWriter(base: base, id: id)
let manifestPath = writer.directory.appendingPathComponent("manifest.json")
let initial = try JSONDecoder().decode(ScannerSessionWriter.Manifest.self, from: Data(contentsOf: manifestPath))
try ScannerSessionWriter.validate(initial, sessionId: writer.sessionId)
check(initial.files.isEmpty, "Initial manifest must exist before pages")
expectError { _ = try ScannerSessionWriter(base: base, id: id) }
let names = [UUID().uuidString.lowercased() + ".png", UUID().uuidString.lowercased() + ".png"]
try writer.prepare(names)
let planned = try JSONDecoder().decode(ScannerSessionWriter.Manifest.self, from: Data(contentsOf: manifestPath))
try ScannerSessionWriter.validate(planned, sessionId: writer.sessionId)
check(planned.files == names, "Manifest must record all planned output names")
let first = try writer.write(Data([1, 2, 3]), name: names[0])
let firstBytes = try Data(contentsOf: URL(fileURLWithPath: first))
check(firstBytes == Data([1, 2, 3]), "First page differs")
expectError { _ = try writer.write(Data([9]), name: names[0]) }
let afterCollision = try Data(contentsOf: URL(fileURLWithPath: first))
check(afterCollision == Data([1, 2, 3]), "Collision overwrote page")
expectError { _ = try writer.write(Data(), name: names[1]) }
check(!FileManager.default.fileExists(atPath: writer.directory.appendingPathComponent(names[1]).path), "Failed page published")
check(FileManager.default.fileExists(atPath: first), "Partial session lost")
let second = try writer.write(Data([4]), name: names[1])
check(FileManager.default.fileExists(atPath: second), "Second page missing")
let fast = try ScannerSessionWriter(base: base)
let jpg = UUID().uuidString.lowercased() + ".jpg"
try fast.prepare([jpg])
_ = try fast.write(Data([5]), name: jpg)
let invalid = ScannerSessionWriter.Manifest(version: 1, producer: "flutter_doc_scanner.ios", sessionId: fast.sessionId, files: ["../page.png"])
expectError { try ScannerSessionWriter.validate(invalid, sessionId: fast.sessionId) }
expectError { _ = try fast.write(Data([5]), name: "unexpected.jpg") }
print("Scanner session writer tests passed")
