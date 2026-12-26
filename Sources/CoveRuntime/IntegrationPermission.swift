import Observation

/// Each instance belongs to one integration. Only a user action starts a request.
@MainActor @Observable
package final class IntegrationPermission {
    package enum Status { case undecided, requesting, granted, denied, revoked }
    package let owner: String
    package let purpose: String
    package private(set) var status: Status = .undecided
    private let stop: () -> Void
    private var revision = 0

    package init(owner: String, purpose: String, stop: @escaping () -> Void) {
        self.owner = owner
        self.purpose = purpose
        self.stop = stop
    }

    package func requestFromUser(_ request: () async -> Bool) async {
        guard status == .undecided else { return }
        status = .requesting
        let token = revision
        let granted = await request()
        guard token == revision else { return }
        reconcile(granted: granted)
    }

    package func reconcile(granted: Bool) {
        revision += 1
        if granted { status = .granted; return }
        let active = status == .granted || status == .revoked
        status = active ? .revoked : .denied
        stop()
    }
}
