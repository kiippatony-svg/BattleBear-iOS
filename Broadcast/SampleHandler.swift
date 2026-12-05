import ReplayKit
import CoreImage
import ImageIO
import Vision
import UserNotifications

final class SampleHandler: RPBroadcastSampleHandler {
    private let queue = DispatchQueue(label: "battlebear.broadcast.coordinator", qos: .utility)
    private let workers = DispatchQueue(label: "battlebear.broadcast.vision", qos: .utility, attributes: .concurrent)
    // At most two retained jobs: one retired timeout + its one permitted replacement.
    private let slots = DispatchSemaphore(value: 2)
    private let scanner = ReportScanner()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var lifecycle = CaptureLifecycle()
    private var currentRequest: VNRecognizeTextRequest?
    private var store: SharedStore?
    private var lastScan = Date.distantPast
    private var announced = Set<String>()
    private var paused = false
    private var epoch = 0
    private var presentation = ResultPresentation()
    private var resultSeconds = 6
    private var heartbeat: DispatchSourceTimer?
    private let analysisWorker = DispatchQueue(label:"battlebear.broadcast.analysis",qos:.utility)
    private var analysisBusy = false
    private var pendingAnalysis: (NativeReportRequest, Int)?

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        queue.async { [self] in
            do {
                let shared = try SharedStore(requireGroup: true); store = shared
                let settings = try shared.load(CaptureSettings.self, named: "capture-settings.json") ?? CaptureSettings()
                scanner.mode = settings.mode; scanner.sessionID = settings.sessionID
                resultSeconds = settings.resultSeconds ?? 6
                scanner.restore = { timestamp in try? shared.report(timestamp: timestamp) }
                announced = Set(try shared.records().filter(NativeAnalysis.eligible).map(\.key))
                scanner.onSave = { [weak self] report in
                    try shared.save(report)
                    if NativeAnalysis.eligible(report) { try self?.announce(report) }
                }
                setStatus("READY • open a WOS report from the top")
                let timer = DispatchSource.makeTimerSource(queue: queue)
                timer.schedule(deadline: .now()+3, repeating: 3)
                timer.setEventHandler { [weak self] in
                    guard let self, !self.lifecycle.stopped else { return }
                    self.setStatus(self.paused ? "PAUSED" : self.presentation.display(scannerMessage: self.scanner.status, reportTime: self.scanner.draft?.timestamp))
                }
                heartbeat = timer; timer.resume()
            } catch { stop(error) }
        }
    }
    // Frames from before pause/resume cannot enter a new scan.
    override func broadcastPaused() { queue.async { [self] in paused = true; epoch += 1; pendingAnalysis = nil; presentation = ResultPresentation(); scanner.reset(); setStatus("PAUSED") } }
    override func broadcastResumed() { queue.async { [self] in paused = false; epoch += 1; scanner.reset(); setStatus("READY") } }
    override func broadcastFinished() { queue.async { [self] in cleanup(); setStatus("READY • live capture stopped", active: false) } }
    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, slots.wait(timeout: .now()) == .success else { return }
        queue.async { [self] in
            guard !paused, store != nil, Date().timeIntervalSince(lastScan) >= 0.8,
                  let buffer = CMSampleBufferGetImageBuffer(sampleBuffer), let id = lifecycle.begin() else { slots.signal(); return }
            lastScan = Date()
            let frameEpoch = epoch
            let request = VNRecognizeTextRequest(); currentRequest = request
            let rawOrientation = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber)?.uint32Value
            queue.asyncAfter(deadline: .now()+20) { [weak self] in
                guard let self, self.lifecycle.timeout(id) else { return }
                request.cancel(); self.currentRequest = nil
                if self.lifecycle.stopped {
                    self.stop(NSError(domain: "BattleBear.OCR", code: 2, userInfo: [NSLocalizedDescriptionKey: "OCR timed out twice. Stop and restart Live Analysis, then reopen the report from the top."]))
                } else { self.setStatus("RECOVERING • OCR timed out; retrying once") }
            }
            workers.async { [self] in
                let result: Result<OCRFrame, Error> = autoreleasepool {
                    Result {
                        var ci = CIImage(cvPixelBuffer: buffer)
                        if let rawOrientation, let orientation = CGImagePropertyOrientation(rawValue: rawOrientation) { ci = ci.oriented(orientation) }
                        let scale = min(1, 1600 / max(ci.extent.width, ci.extent.height))
                        ci = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                        guard let image = context.createCGImage(ci, from: ci.extent) else {
                            throw NSError(domain: "BattleBear.OCR", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not convert the captured frame."])
                        }
                        return try VisionReader.read(image, request: request)
                    }
                }
                queue.async { [self] in
                    defer { slots.signal() }
                    guard lifecycle.complete(id) else { return }
                    currentRequest = nil
                    guard !paused, frameEpoch == epoch else { return }
                    do {
                        try scanner.consume(result.get())
                        setStatus(presentation.display(scannerMessage: scanner.status, reportTime: scanner.draft?.timestamp))
                    } catch { stop(error) }
                }
            }
        }
    }
    private func cleanup() {
        lifecycle.stop(); currentRequest?.cancel(); currentRequest = nil
        heartbeat?.cancel(); heartbeat = nil; pendingAnalysis = nil; scanner.reset()
    }
    private func stop(_ error: Error) {
        cleanup()
        try? store?.write(CaptureStatus(message: "ERROR • \(error.localizedDescription)", isActive: false), named: "capture-status.json")
        finishBroadcastWithError(error)
    }
    private func setStatus(_ message: String, active: Bool = true) {
        do { try store?.write(CaptureStatus(message: message, isActive: active), named: "capture-status.json") }
        catch { stop(error) }
    }
    private func announce(_ report: BattleRecord) throws {
        guard !announced.contains(report.key), let store else { return }
        // Keep at most one waiting analysis; all reports are already stored on disk.
        pendingAnalysis = (NativeReportRequest(anchor:report,history:try store.records()),epoch)
        startNextAnalysis()
    }
    private func startNextAnalysis() {
        guard !analysisBusy, !paused, !lifecycle.stopped, let (request, capturedEpoch)=pendingAnalysis else { return }
        pendingAnalysis=nil
        analysisBusy=true
        announced.insert(request.anchor.key)
        analysisWorker.async { [weak self] in
            let result=NativeAnalysis.recommend(for:request.anchor,history:request.history)
            guard let self else { return }
            self.queue.async { [weak self] in
                guard let self else { return }
                self.analysisBusy=false
                if !self.paused && !self.lifecycle.stopped && capturedEpoch==self.epoch {
                    self.deliver(result,report:request.anchor)
                }
                self.startNextAnalysis()
            }
        }
    }
    private func deliver(_ result:Recommendation, report:BattleRecord) {
        let body = "\(result.headline) \(result.formation?.text ?? result.source) • \(result.confidence)"
        if scanner.draft?.timestamp == report.timestamp {
            presentation.show(time:report.timestamp,message:"RESULT • \(body)",seconds:resultSeconds)
            setStatus(presentation.display(scannerMessage:scanner.status,reportTime:scanner.draft?.timestamp))
        }
        let content = UNMutableNotificationContent()
        content.title = "Battle Bear • \(report.role.rawValue) • \(report.outcome.rawValue)"
        content.body = "\(body). Open Battle Bear for evidence."
        content.userInfo = ["reportTimestamp": report.timestamp]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: report.key, content: content, trigger: nil))
    }
}
