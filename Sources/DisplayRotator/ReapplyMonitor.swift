import AppKit
import CoreGraphics

/// 화면 구성 변경과 잠자기 해제를 감지하고, 이벤트가 잠잠해지면(디바운스) onSettled를 부른다.
final class ReapplyMonitor {
    private static let reconfigurationCallback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        guard let userInfo, !flags.contains(.beginConfigurationFlag) else { return }
        let monitor = Unmanaged<ReapplyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
        DispatchQueue.main.async { monitor.scheduleSettle() }
    }

    private let debounce: TimeInterval
    private let onSettled: () -> Void
    private var settleTimer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var isStarted = false

    init(debounce: TimeInterval = 2.0, onSettled: @escaping () -> Void) {
        self.debounce = debounce
        self.onSettled = onSettled
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        CGDisplayRegisterReconfigurationCallback(Self.reconfigurationCallback, Unmanaged.passUnretained(self).toOpaque())
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.scheduleSettle()
        }
    }

    deinit {
        guard isStarted else { return }
        CGDisplayRemoveReconfigurationCallback(Self.reconfigurationCallback, Unmanaged.passUnretained(self).toOpaque())
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    private func scheduleSettle() {
        settleTimer?.invalidate()
        let timer = Timer(timeInterval: debounce, repeats: false) { [weak self] _ in
            self?.onSettled()
        }
        RunLoop.main.add(timer, forMode: .common)
        settleTimer = timer
    }
}
