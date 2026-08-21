# Thyron Flutter client

This directory is the single visible UI for Windows, macOS, Linux, Android, and iOS.

## Architecture

```text
Flutter UI
├── Windows / macOS / Linux -> localhost HTTP -> thyron-daemon
├── Android -> MethodChannel -> ThyronVpnService -> Rust JNI
└── iOS -> MethodChannel -> NETunnelProviderManager -> PacketTunnelProvider -> Rust C ABI
```

Flutter never handles TUN packets. Packet forwarding remains in the privileged daemon or native VPN extension so UI lifecycle and Dart garbage collection cannot interrupt networking.

## Bootstrap platform runners

Flutter is not installed in this repository's current development environment, so generated runner files are intentionally not vendored by hand. On a machine with Flutter 3.24 or later, run once from this directory:

```bash
flutter create --org com.thyron --platforms=android,ios,linux,macos,windows .
flutter pub get
```

After generation:

- Merge `platform/android/MainActivity.kt` into `android/app/src/main/kotlin/com/thyron/thyron/MainActivity.kt`.
- Copy `deploy/android/ThyronVpnService.kt` and `deploy/android/RustBridge.kt` into the Android host and register the service in its manifest.
- Merge `platform/ios/AppDelegate.swift` into `ios/Runner/AppDelegate.swift`.
- Add `deploy/ios/PacketTunnelProvider.swift` as a separate Network Extension target.

Run the shared UI with `flutter run -d <device>`.
