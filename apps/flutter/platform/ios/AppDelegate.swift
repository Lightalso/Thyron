import Flutter
import NetworkExtension
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let channelName = "com.thyron/vpn"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let controller = window?.rootViewController as! FlutterViewController
    FlutterMethodChannel(name: channelName, binaryMessenger: controller.binaryMessenger)
      .setMethodCallHandler(handle)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    loadManager { manager, error in
      guard let manager else {
        result(FlutterError(code: "vpn_unavailable", message: error?.localizedDescription, details: nil))
        return
      }
      switch call.method {
      case "start":
        let args = call.arguments as? [String: Any] ?? [:]
        let provider = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
        provider.providerBundleIdentifier = "com.thyron.thyron.PacketTunnel"
        provider.serverAddress = args["relayServer"] as? String ?? "Thyron"
        provider.providerConfiguration = [
          "control_url": args["controlUrl"] as? String ?? "",
          "relay_server": args["relayServer"] as? String ?? "",
          "hostname": args["hostname"] as? String ?? UIDevice.current.name,
        ]
        manager.protocolConfiguration = provider
        manager.localizedDescription = "Thyron"
        manager.isEnabled = true
        manager.saveToPreferences { saveError in
          if let saveError {
            result(FlutterError(code: "vpn_save_failed", message: saveError.localizedDescription, details: nil))
            return
          }
          do {
            try manager.connection.startVPNTunnel()
            result(nil)
          } catch {
            result(FlutterError(code: "vpn_start_failed", message: error.localizedDescription, details: nil))
          }
        }
      case "stop":
        manager.connection.stopVPNTunnel()
        result(nil)
      case "status":
        result(["state": self.stateName(manager.connection.status)])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func loadManager(completion: @escaping (NETunnelProviderManager?, Error?) -> Void) {
    NETunnelProviderManager.loadAllFromPreferences { managers, error in
      completion(managers?.first ?? NETunnelProviderManager(), error)
    }
  }

  private func stateName(_ status: NEVPNStatus) -> String {
    switch status {
    case .connected: return "connected"
    case .connecting: return "starting"
    case .reasserting: return "reconnecting"
    case .disconnecting: return "reconnecting"
    case .invalid, .disconnected: return "stopped"
    @unknown default: return "error"
    }
  }
}
