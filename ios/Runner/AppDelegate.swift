import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController
    let channel = FlutterMethodChannel(
      name: "com.diary.app/device_profiler",
      binaryMessenger: controller.binaryMessenger
    )

    channel.setMethodCallHandler { [weak self] (call, result) in
      if call.method == "getSpecs" {
        result(self?.getDeviceSpecs())
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func getDeviceSpecs() -> [String: Any] {
    let totalRamMb = Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024))

    var freeStorageMb = 0
    if let fileURL = URL(string: NSHomeDirectory()) {
      if let values = try? fileURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
         let capacity = values.volumeAvailableCapacityForImportantUsage {
        freeStorageMb = Int(capacity / (1024 * 1024))
      }
    }

    #if arch(arm64)
    let cpuArch = "arm64"
    let isArm64 = true
    #else
    let cpuArch = "x86_64"
    let isArm64 = false
    #endif

    return [
      "totalRamMb": totalRamMb,
      "freeStorageMb": freeStorageMb,
      "cpuArch": cpuArch,
      "isArm64": isArm64
    ]
  }
}
