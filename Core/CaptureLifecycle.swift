import Foundation

/// Access only on the capture coordinator's serial queue. Old completions never release a new job.
struct CaptureLifecycle {
    private(set) var active: UUID?
    private(set) var retryUsed = false
    private(set) var stopped = false
    mutating func begin() -> UUID? {
        guard !stopped, active == nil else { return nil }
        let id = UUID(); active = id; return id
    }
    mutating func complete(_ id: UUID) -> Bool {
        guard !stopped, active == id else { return false }
        active = nil; return true
    }
    mutating func timeout(_ id: UUID) -> Bool {
        guard !stopped, active == id else { return false }
        active = nil
        if retryUsed { stopped = true } else { retryUsed = true }
        return true
    }
    mutating func stop() { active = nil; stopped = true }
}

struct ResultPresentation {
    private(set) var reportTime: String?
    private(set) var message: String?
    private(set) var expires = Date.distantPast
    mutating func show(time: String, message: String, seconds: Int, now: Date = Date()) {
        reportTime = time; self.message = message
        expires = now.addingTimeInterval(Double([3,6,10].contains(seconds) ? seconds : 6))
    }
    func display(scannerMessage: String, reportTime: String?, now: Date = Date()) -> String {
        if now < expires, reportTime == nil || reportTime == self.reportTime { return message ?? scannerMessage }
        return scannerMessage
    }
}
