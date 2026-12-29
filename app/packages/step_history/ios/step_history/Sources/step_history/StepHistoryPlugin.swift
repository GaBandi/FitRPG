import CoreMotion
import Flutter
import UIKit

public class StepHistoryPlugin: NSObject, FlutterPlugin, StepHistoryApi {
  private let pedometer = CMPedometer()

  public static func register(with registrar: FlutterPluginRegistrar) {
    StepHistoryApiSetup.setUp(
      binaryMessenger: registrar.messenger(), api: StepHistoryPlugin())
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
    var result: [Int64] = []
    for (start, end) in zip(dates, dates.dropFirst()) {
      result.append(try await steps(from: start, to: end))
    }
    return result
  }

  func openSettings() throws {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(url)
    }
  }

  private func steps(from start: Date, to end: Date) async throws -> Int64 {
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
