import AppKit
import CoreGraphics
import MonitorPanelBridge
import RotatorCore

enum RotationError: Error {
    case unavailable
    case noBuiltInDisplay
    case timedOut(last: Angle?)

    var message: String {
        switch self {
        case .unavailable:
            return "Built-in display rotation (a private macOS API) isn't available on this version of macOS."
        case .noBuiltInDisplay:
            return "The built-in display wasn't found. Make sure the lid is open."
        case .timedOut(let last):
            return "Rotation didn't finish within 10 seconds. Current angle: \(last?.label ?? "unknown")."
        }
    }
}

/// 내장 화면 찾기, 각도 읽기, 회전 요청과 완료 확인.
final class DisplayService {
    private static let pollInterval: TimeInterval = 0.1
    private static let timeout: TimeInterval = 10

    var isRotationAvailable: Bool { MPBridgeIsAvailable() }

    func builtInDisplayID() -> CGDirectDisplayID? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return nil }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    func currentBuiltInAngle() -> Angle? {
        builtInDisplayID().flatMap { Angle(degrees: CGDisplayRotation($0)) }
    }

    /// 회전을 요청하고, 메인 런루프 Timer로 완료를 확인한다(메인 스레드를 막지 않음).
    func rotateBuiltIn(to target: Angle, completion: @escaping (Result<Angle, RotationError>) -> Void) {
        guard isRotationAvailable else { return completion(.failure(.unavailable)) }
        guard let id = builtInDisplayID() else { return completion(.failure(.noBuiltInDisplay)) }
        guard MPBridgeRequestRotation(id, Int32(target.rawValue)) else {
            return completion(.failure(.unavailable))
        }

        let deadline = Date().addingTimeInterval(Self.timeout)
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { timer in
            let current = Angle(degrees: CGDisplayRotation(id))
            if current == target {
                timer.invalidate()
                completion(.success(target))
            } else if Date() >= deadline {
                timer.invalidate()
                completion(.failure(.timedOut(last: current)))
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
}
