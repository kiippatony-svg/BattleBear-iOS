import SwiftUI
import Combine
import PhotosUI
import AVFoundation
import UserNotifications
import Vision

struct UserState: Codable {
    var mode = BattleMode.analyzer
    var sessionID: String?
    var savedRatios: [String] = ["", "", ""]
    var popupSkin: String?
    var ownedPopupSkins: [String]?
    var resultSeconds: Int?
    var bear = "analyzer"
    var bearSize = "Normal"
    var opacity = 0.9
    var music = false
    var assignments: [String: String] = [:]
    var plannerNotes: [String: String] = [:]
    var leaders = ""
    var leaderIndex = 0
    var buffMinutes = 10
    var buffEnds: Date?
    var heroSlots: [String] = ["", "", ""]
    var joiners: [String] = []
}

@MainActor final class AppStore: ObservableObject {
    @Published var records: [BattleRecord] = []
    @Published var state = UserState()
    @Published var status = "READY"
    @Published var error: String?
    @Published var importing = false
    @Published var liveActive = false
    @Published var openReportTimestamp: String?
    let storage: SharedStore?
    var heroes: [Hero] = []
    private var musicPlayer: AVAudioPlayer?
    private(set) var intelligence: NativeIntelligenceService?
    @Published var intelligenceError: String?
    private var archiveSnapshot: [BattleRecord]?

    init() {
        do { storage = try SharedStore() } catch { storage = nil; self.error = error.localizedDescription }
        do {
            if let storage { state = try storage.load(UserState.self, named: "user-state.json") ?? UserState() }
            if let url = Bundle.main.url(forResource: "heroes", withExtension: "json") { heroes = try JSONDecoder().decode([Hero].self, from: Data(contentsOf: url)) }
        } catch { self.error = error.localizedDescription }
        if let storage {
            do { intelligence = try NativeIntelligenceService(directory: storage.directory) }
            catch { intelligenceError = error.localizedDescription }
        }
        refresh()
    }
    var battles: [BattleRecord] { records.filter(\.validated) }
    var sharedAvailable: Bool { storage?.shared == true }
    func refresh() {
        guard let storage else { return }
        do {
            records = try storage.records()
            syncIntelligence()
            if let capture = try storage.load(CaptureStatus.self, named: "capture-status.json") {
                liveActive = Date().timeIntervalSince(capture.updated) < 10 && (capture.isActive ?? !capture.message.contains("stopped"))
                if !importing { status = liveActive || capture.message.hasPrefix("ERROR") ? capture.message : "READY" }
            } else { liveActive = false }
            advanceExpiredBuff()
        } catch { self.error = error.localizedDescription }
    }
    private func syncIntelligence() {
        guard let intelligence, archiveSnapshot != records else { return }
        let snapshot = records
        archiveSnapshot = snapshot
        Task {
            do { try await intelligence.archive(snapshot); intelligenceError = nil }
            catch { intelligenceError = error.localizedDescription; if archiveSnapshot == snapshot { archiveSnapshot = nil } }
        }
    }
    func intelligenceDiagnostics(report: BattleRecord? = nil) async -> String {
        guard let intelligence else { return intelligenceError ?? "Bear Intelligence archive unavailable." }
        let snapshot = records
        do {
            if let report { return try await intelligence.diagnostics(for: report, history: snapshot) }
            return try await intelligence.diagnostics(snapshot)
        } catch { return "Bear Intelligence unavailable: " + error.localizedDescription }
    }
    func persist() {
        do {
            try storage?.write(state, named: "user-state.json")
            if !liveActive { try storage?.write(CaptureSettings(mode: state.mode, sessionID: state.sessionID, resultSeconds: state.resultSeconds), named: "capture-settings.json") }
        } catch { self.error = error.localizedDescription }
    }
    func setMode(_ mode: BattleMode) {
        guard !liveActive, !importing else { return }
        state.mode = mode
        if mode == .svs && state.sessionID == nil { state.sessionID = UUID().uuidString }
        if mode != .svs { state.sessionID = nil }
        persist()
    }
    func newSession() { guard !liveActive else { return }; state.mode = .svs; state.sessionID = UUID().uuidString; persist() }
    func importReports(_ items: [PhotosPickerItem], role: BattleRole) async {
        guard !importing, !liveActive, let storage else { return }
        importing = true; defer { importing = false; refresh() }
        let worker = ImageImportWorker(storage: storage, mode: state.mode, sessionID: state.sessionID, role: role)
        do {
            for (index, item) in items.enumerated() {
                status = "SCANNING • image \(index+1)/\(items.count)"
                guard let data = try await item.loadTransferable(type: Data.self) else { throw ImportError.unreadableImage }
                status = try await worker.consume(data)
            }
            records = try storage.records()
            if let timestamp = await worker.timestamp() { openReportTimestamp = timestamp }
        } catch { self.error = error.localizedDescription; status = "ERROR • please retry the report" }
    }
    func requestNotifications() async {
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        catch { self.error = error.localizedDescription }
    }
    func playMusic(active: Bool) {
        if !active || !state.music || importing { musicPlayer?.pause(); return }
        do {
            if musicPlayer == nil, let url = Bundle.main.url(forResource: "frost_pulse", withExtension: "m4a") {
                try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
                musicPlayer = try AVAudioPlayer(contentsOf: url); musicPlayer?.numberOfLoops = -1; musicPlayer?.volume = 0.35
            }
            musicPlayer?.play()
        } catch { self.error = error.localizedDescription }
    }
    var leaders: [String] { state.leaders.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
    var currentLeader: String? { leaders.indices.contains(state.leaderIndex) ? leaders[state.leaderIndex] : nil }
    var nextLeader: String? { leaders.indices.contains(state.leaderIndex+1) ? leaders[state.leaderIndex+1] : nil }
    func startBuff() {
        guard currentLeader != nil, (1...1440).contains(state.buffMinutes) else { error = "Enter leaders and a duration from 1 to 1440 minutes."; return }
        state.buffEnds = Date().addingTimeInterval(Double(state.buffMinutes)*60); persist()
        let content = UNMutableNotificationContent(); content.title = "Battle Bear • SVS"
        content.body = "Pet buffs ended. Next rally lead: \(nextLeader ?? "Rotation complete")"; content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "pet-buff", content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: Double(state.buffMinutes)*60, repeats: false)))
    }
    func advanceBuff() {
        guard state.buffEnds != nil else { return }
        state.leaderIndex += 1; state.buffEnds = nil; persist()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["pet-buff"])
    }
    func resetBuff() {
        state.buffEnds = nil; state.leaderIndex = 0; persist()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["pet-buff"])
    }
    func advanceExpiredBuff() { if let ends = state.buffEnds, ends <= Date() { advanceBuff() } }
}

enum ImportError: LocalizedError { case unreadableImage; var errorDescription: String? { "The screenshot could not be read. Select the original image and try again." } }

// Mutable scanner and lifecycle state is confined to the serial queue.
final class ImageImportWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label: "battlebear.import", qos: .userInitiated)
    private let scanner = ReportScanner()
    func timestamp() async -> String? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in continuation.resume(returning: scanner.draft?.timestamp) }
        }
    }
    init(storage: SharedStore, mode: BattleMode, sessionID: String?, role: BattleRole) {
        scanner.mode = mode; scanner.sessionID = sessionID; scanner.roleOverride = role == .unknown ? nil : role
        scanner.restore = { try? storage.report(timestamp: $0) }
        scanner.onSave = { try storage.save($0) }
    }
    private var lifecycle = CaptureLifecycle()
    func consume(_ data: Data) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                guard let id = lifecycle.begin() else { continuation.resume(throwing: ImportError.unreadableImage); return }
                let request = VNRecognizeTextRequest()
                queue.asyncAfter(deadline: .now()+20) { [self] in
                    guard lifecycle.timeout(id) else { return }
                    lifecycle.stop(); request.cancel(); scanner.reset()
                    continuation.resume(throwing: NSError(domain: "BattleBear.OCR", code: 3, userInfo: [NSLocalizedDescriptionKey: "Screenshot OCR timed out. Select the report again from the top."]))
                }
                DispatchQueue.global(qos: .userInitiated).async { [self] in
                    let result: Result<OCRFrame, Error> = autoreleasepool {
                        Result {
                            guard let image = UIImage(data: data) else { throw ImportError.unreadableImage }
                            let ratio = min(1, 1600/max(image.size.width,image.size.height))
                            let size = CGSize(width: image.size.width*ratio, height: image.size.height*ratio)
                            let format = UIGraphicsImageRendererFormat(); format.scale = 1
                            let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
                            guard let cg = upright.cgImage else { throw ImportError.unreadableImage }
                            return try VisionReader.read(cg, request: request)
                        }
                    }
                    queue.async { [self] in
                        guard lifecycle.complete(id) else { return }
                        do { try scanner.consume(result.get()); continuation.resume(returning: scanner.status) }
                        catch { continuation.resume(throwing: error) }
                    }
                }
            }
        }
    }
}
