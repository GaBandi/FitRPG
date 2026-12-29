import CoreMotion
import Flutter
import UIKit

public class StepHistoryPlugin: NSObject, FlutterPlugin, StepHistoryApi {
  private let live: LiveSteps

  init(events: StepHistoryEvents) {
    live = LiveSteps {
      Task { @MainActor in try? await events.onStepsChanged() }
    }
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let messenger = registrar.messenger()
    StepHistoryApiSetup.setUp(
      binaryMessenger: messenger,
      api: StepHistoryPlugin(events: StepHistoryEvents(binaryMessenger: messenger)))
  }

  func access() throws -> StepAccess {
    guard CMPedometer.isStepCountingAvailable() else { return .unavailable }
    switch CMPedometer.authorizationStatus() {
    case .notDetermined: return .notDetermined
    case .authorized: return .granted
    case .denied, .restricted: return .denied
    @unknown default: return .denied
    }
  }

  func steps(boundaries: [Int64]) async throws -> [Int64] {
    let dates = boundaries.map { Date(timeIntervalSince1970: Double($0) / 1000) }
    // Jeder Abgleich bekommt ein eigenes Objekt. Bleibt eine Antwort aus, weil
    // iOS die App mitten in der Abfrage anhält, stört das den nächsten nicht.
    let pedometer = CMPedometer()
    var result: [Int64] = []
    for (start, end) in zip(dates, dates.dropFirst()) {
      result.append(try await Self.query(pedometer, from: start, to: end))
    }
    // Der Verlauf kann der laufenden Stunde hinterherhinken, die Live-Zählung nicht.
    if let current = dates.dropLast().last, let last = result.last {
      result[result.count - 1] = max(last, live.steps(since: current))
    }
    return result
  }

  func openSettings() throws {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(url)
    }
  }

  private static func query(_ pedometer: CMPedometer, from start: Date, to end: Date)
    async throws -> Int64
  {
    try await withCheckedThrowingContinuation { continuation in
      pedometer.queryPedometerData(from: start, to: end) { data, error in
        if let data = data, error == nil {
          continuation.resume(returning: data.numberOfSteps.int64Value)
        } else {
          continuation.resume(throwing: Self.describe(error))
        }
      }
    }
  }

  private static func describe(_ error: Error?) -> PigeonError {
    let code = (error as NSError?)?.code
    let denied =
      code == Int(CMErrorMotionActivityNotAuthorized.rawValue)
      || code == Int(CMErrorNotAuthorized.rawValue)
    return PigeonError(
      code: denied ? "denied" : "query-failed",
      message: error?.localizedDescription ?? "Core Motion lieferte keine Daten.",
      details: nil)
  }
}

/// Zählt die Schritte ab einem Zeitpunkt live mit, solange die App läuft.
private final class LiveSteps {
  private let pedometer = CMPedometer()
  private let lock = NSLock()
  private let onChange: () -> Void
  private var start: Date?
  private var count: Int64 = 0

  init(onChange: @escaping () -> Void) {
    self.onChange = onChange
  }

  /// Bisher live gezählte Schritte ab [newStart]. Ein neuer Zeitpunkt, also der
  /// Beginn der nächsten Stunde, startet die Zählung neu.
  func steps(since newStart: Date) -> Int64 {
    lock.lock()
    defer { lock.unlock() }
    if start == newStart { return count }
    start = newStart
    count = 0
    pedometer.stopUpdates()
    pedometer.startUpdates(from: newStart) { [weak self] data, error in
      guard let data = data, error == nil else { return }
      self?.receive(data.numberOfSteps.int64Value, since: newStart)
    }
    return 0
  }

  private func receive(_ steps: Int64, since origin: Date) {
    lock.lock()
    // Eine verspätete Meldung der vorigen Stunde darf nicht mitzählen.
    let changed = start == origin && steps > count
    if changed { count = steps }
    lock.unlock()
    if changed { onChange() }
  }
}
