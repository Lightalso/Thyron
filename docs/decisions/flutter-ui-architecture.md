# Flutter 全平台 UI 架构

## 决策

Thyron 使用 Flutter 作为 Windows、macOS、Linux、Android 和 iOS 的唯一可见图形界面。Rust 继续负责网络、加密和隧道逻辑，系统原生代码只负责 Flutter 无法直接安全承载的 VPN 生命周期与权限。

```text
                         ┌──────────────────────┐
                         │ Shared Flutter UI    │
                         │ status/peers/settings│
                         └──────────┬───────────┘
              ┌─────────────────────┼─────────────────────┐
              │                     │                     │
     Windows/macOS/Linux         Android                iOS
              │                     │                     │
       localhost HTTP          MethodChannel         MethodChannel
              │                     │                     │
       thyron-daemon       Kotlin VpnService   NETunnelProviderManager
              │                     │                     │
          Rust TUN              Rust JNI         PacketTunnelProvider
                                                        │
                                                    Rust C ABI
```

## 边界

- Flutter 负责导航、状态呈现、连接控制、节点列表、诊断和配置表单。
- 桌面 Flutter 应用通过 daemon 的本地 HTTP API 获取状态和诊断信息。
- Android Flutter Activity 通过 `com.thyron/vpn` 平台通道申请 VPN 权限并控制前台 `VpnService`。
- iOS Flutter Runner 通过同名平台通道控制 `NETunnelProviderManager`；Packet Tunnel Extension 在独立进程运行。
- Rust daemon、Rust mobile engine、TUN 数据包循环、加密和中继协议不进入 Dart isolate。
- CLI 保留为服务器、脚本和恢复场景使用，不属于图形前端。

## 原因

Flutter 提供统一设计和共享业务状态，但 Dart UI 生命周期不适合持有特权 TUN 句柄或逐包转发。Android Activity 和 iOS 容器应用都可能在 VPN 继续运行时被系统挂起或销毁，因此原生服务和扩展必须独立于 Flutter 存活。

## 代码位置

- 共享 UI：`apps/flutter/lib/`
- Android Flutter 通道：`apps/flutter/platform/android/MainActivity.kt`
- Android VPN 服务：`deploy/android/ThyronVpnService.kt`
- iOS Flutter 通道：`apps/flutter/platform/ios/AppDelegate.swift`
- iOS Packet Tunnel：`deploy/ios/PacketTunnelProvider.swift`
- 移动 Rust 引擎：`apps/mobile/`
- 桌面 daemon API：`apps/daemon/`

Flutter 平台 runner 由 Flutter CLI 生成，生成步骤和合并点记录在 `apps/flutter/README.md`。
