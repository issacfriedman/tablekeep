import UIKit

@MainActor
final class BackgroundExecutionLease {
    private var identifier: UIBackgroundTaskIdentifier = .invalid

    private init(name: String) {
        guard UIApplication.shared.applicationState != .background || UIApplication.shared.backgroundTimeRemaining > 5 else { return }
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            Task { @MainActor in self?.end() }
        }
    }

    static func acquire(name: String) -> BackgroundExecutionLease {
        BackgroundExecutionLease(name: name)
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }

    deinit {
        if identifier != .invalid {
            UIApplication.shared.endBackgroundTask(identifier)
        }
    }
}
