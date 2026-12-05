import Foundation

enum StoreError: LocalizedError {
    case appGroupUnavailable
    var errorDescription: String? { "Shared storage is unavailable. Enable the same App Group for Battle Bear and its broadcast extension in Signing & Capabilities." }
}

struct CaptureSettings: Codable {
    var mode = BattleMode.analyzer
    var sessionID: String?
    var roleOverride: BattleRole?
    var resultSeconds: Int?
}
struct CaptureStatus: Codable { var message: String; var updated = Date(); var isActive: Bool? }

final class SharedStore {
    static var appGroup: String { Bundle.main.object(forInfoDictionaryKey: "BattleBearAppGroup") as? String ?? "group.com.battlebear.ios.shared" }
    let directory: URL
    let shared: Bool
    init(requireGroup: Bool = false, directory: URL? = nil) throws {
        if let directory { self.directory = directory; shared = false }
        else {
            #if os(iOS)
            let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup)
            #else
            let group: URL? = nil
            #endif
            if let group {
                self.directory = group.appendingPathComponent("BattleBear", isDirectory: true); shared = true
            } else {
                guard !requireGroup else { throw StoreError.appGroupUnavailable }
                self.directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("BattleBear", isDirectory: true)
                shared = false
            }
        }
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: self.directory.appendingPathComponent("reports"), withIntermediateDirectories: true)
    }
    func filename(_ timestamp: String) -> String { timestamp.utf8.map { String(format: "%02x", $0) }.joined() + ".json" }
    func save(_ record: BattleRecord) throws {
        guard !record.timestamp.isEmpty else { return }
        let url = directory.appendingPathComponent("reports/" + filename(record.timestamp))
        if let old = try load(BattleRecord.self, at: url), old.validated && !record.validated { return }
        var next = record
        if let old = try load(BattleRecord.self, at: url) { next.id = old.id; next.mode = old.mode; next.sessionID = old.sessionID; next.capturedAt = old.capturedAt; next.captureRoute = old.captureRoute ?? next.captureRoute; next.battleType = old.battleType ?? next.battleType }
        try write(next, at: url)
    }
    func report(timestamp: String) throws -> BattleRecord? { try load(BattleRecord.self, at: directory.appendingPathComponent("reports/" + filename(timestamp))) }
    func records() throws -> [BattleRecord] {
        let files = try FileManager.default.contentsOfDirectory(at: directory.appendingPathComponent("reports"), includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
        return try files.compactMap { try load(BattleRecord.self, at: $0) }.sorted { $0.timestamp > $1.timestamp }
    }
    func load<T: Decodable>(_ type: T.Type, named name: String) throws -> T? { try load(type, at: directory.appendingPathComponent(name)) }
    func write<T: Encodable>(_ value: T, named name: String) throws { try write(value, at: directory.appendingPathComponent(name)) }
    private func load<T: Decodable>(_ type: T.Type, at url: URL) throws -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }
    private func write<T: Encodable>(_ value: T, at url: URL) throws { try JSONEncoder().encode(value).write(to: url, options: [.atomic]) }
}
