import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let voice = AVSpeechSynthesizer()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    FlutterMethodChannel(
      name: "fitness_rpg/coach",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  /// Gegenstück zu `lib/features/training/audio/coach_audio.dart`.
  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "start":
      UIApplication.shared.isIdleTimerDisabled = true
      do {
        // Hörbar auch im Lautlos-Modus. Musik aus anderen Apps läuft leiser weiter.
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, options: [.mixWithOthers, .duckOthers])
        try session.setActive(true)
        result(nil)
      } catch {
        result(FlutterError(code: "audio", message: error.localizedDescription, details: nil))
      }
    case "say":
      voice.stopSpeaking(at: .immediate)
      let utterance = AVSpeechUtterance(string: call.arguments as? String ?? "")
      utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
      voice.speak(utterance)
      result(nil)
    case "stop":
      UIApplication.shared.isIdleTimerDisabled = false
      voice.stopSpeaking(at: .immediate)
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
