import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Preloaded players by file name, e.g. "place_1.wav".
  private var sounds: [String: AVAudioPlayer] = [:]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Storage channel (docs/ARCHITECTURE.md §7): returns the app's private folder,
    // excluded from iCloud and computer backups.
    let storage = FlutterMethodChannel(
      name: "plainsimplegames/storage",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    storage.setMethodCallHandler { call, result in
      switch call.method {
      case "directory":
        do {
          result(try AppDelegate.storageDirectory().path)
        } catch {
          result(FlutterError(code: "storage", message: error.localizedDescription, details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // Sound channel (docs/look.md §11): every clip in assets/sounds/ is loaded now, and "play"
    // starts one. A clip that isn't loaded is skipped: a sound is never worth an error in the game.
    sounds = AppDelegate.loadSounds()
    let sound = FlutterMethodChannel(
      name: "plainsimplegames/sound",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    sound.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "play":
        if let name = call.arguments as? String, let player = self?.sounds[name] {
          player.currentTime = 0
          player.play()
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Ambient: the sounds mix with the player's music and stay quiet when the ring/silent switch
  /// is on silent.
  private static func loadSounds() -> [String: AVAudioPlayer] {
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient)
    } catch {
      NSLog("plainsimplegames: audio session not set: %@", error.localizedDescription)
    }
    let folder = Bundle.main.bundleURL.appendingPathComponent(
      FlutterDartProject.lookupKey(forAsset: "assets/sounds"))
    var players: [String: AVAudioPlayer] = [:]
    let files: [String]
    do {
      files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    } catch {
      NSLog("plainsimplegames: sounds not loaded: %@", error.localizedDescription)
      return players
    }
    for name in files {
      do {
        let player = try AVAudioPlayer(contentsOf: folder.appendingPathComponent(name))
        player.prepareToPlay()
        players[name] = player
      } catch {
        NSLog("plainsimplegames: sound %@ not loaded: %@", name, error.localizedDescription)
      }
    }
    return players
  }

  /// Application Support, created if missing and marked as excluded from backup.
  private static func storageDirectory() throws -> URL {
    var url = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
    return url
  }
}
