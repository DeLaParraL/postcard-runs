import Foundation
import RunnerKit
import WatchConnectivity
import WidgetKit

/// Tells the widget and the Watch app about today.
@MainActor final class SnapshotPublisher: NSObject, SnapshotPublishing {
    private let link = WatchLink()
    private var last: TodaySnapshot?

    func publish(_ snapshot: TodaySnapshot) {
        guard snapshot != last else { return }
        last = snapshot
        SharedStorage.write(snapshot.forWidget)
        WidgetCenter.shared.reloadTimelines(ofKind: SharedStorage.widgetKind)
        link.send(snapshot)
    }
}

/// WatchConnectivity keeps only the newest message, which suits "what is today's plan?".
final class WatchLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: Data?

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ snapshot: TodaySnapshot) {
        guard WCSession.isSupported(), let data = try? JSONEncoder().encode(snapshot) else { return }
        lock.withLock { waiting = data }
        sendWaiting()
    }

    private func sendWaiting() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        guard let data = lock.withLock({ waiting }) else { return }
        try? session.updateApplicationContext(["today": data])
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { sendWaiting() }
    func sessionWatchStateDidChange(_ session: WCSession) { sendWaiting() }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
