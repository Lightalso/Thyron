import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

abstract interface class ThyronGateway {
  factory ThyronGateway() => Platform.isAndroid || Platform.isIOS ? MobileGateway() : DesktopGateway();

  bool get canConfigure;
  Future<ThyronStatus> status();
  Future<List<DiagnosticCheck>> diagnostics();
  Future<void> start(ThyronConfig config);
  Future<void> stop();
}

class DesktopGateway implements ThyronGateway {
  DesktopGateway({String? daemonUrl}) : _daemonUrl = daemonUrl ?? const String.fromEnvironment(
          'THYRON_DAEMON',
          defaultValue: 'http://127.0.0.1:9823',
        );

  final String _daemonUrl;

  @override
  bool get canConfigure => false;

  @override
  Future<ThyronStatus> status() async {
    try {
      final response = await http.get(Uri.parse('$_daemonUrl/status')).timeout(const Duration(seconds: 3));
      if (response.statusCode != HttpStatus.ok) {
        return ThyronStatus(state: TunnelState.error, message: 'Daemon returned ${response.statusCode}');
      }
      return ThyronStatus.fromDaemon(jsonDecode(response.body) as Map<String, Object?>);
    } on Object catch (_) {
      return const ThyronStatus(
        state: TunnelState.stopped,
        message: 'The local Thyron daemon is not running.',
      );
    }
  }

  @override
  Future<List<DiagnosticCheck>> diagnostics() async {
    final response = await http.get(Uri.parse('$_daemonUrl/diagnostics')).timeout(const Duration(seconds: 5));
    if (response.statusCode != HttpStatus.ok) throw StateError('Diagnostics unavailable');
    final data = jsonDecode(response.body) as Map<String, Object?>;
    return ['daemon', 'control', 'stun', 'relay', 'tun'].map((name) {
      final check = data[name] as Map<String, Object?>? ?? const {};
      return DiagnosticCheck(
        name: name,
        status: check['status'] as String? ?? 'error',
        detail: check['detail'] as String? ?? 'No details',
        latencyMs: (check['latency_ms'] as num?)?.toInt(),
      );
    }).toList(growable: false);
  }

  @override
  Future<void> start(ThyronConfig config) async {
    throw UnsupportedError('The desktop daemon is managed by the operating system service.');
  }

  @override
  Future<void> stop() async {
    final response = await http.post(Uri.parse('$_daemonUrl/shutdown')).timeout(const Duration(seconds: 3));
    if (response.statusCode < 200 || response.statusCode >= 300) throw StateError('Unable to stop daemon');
  }
}

class MobileGateway implements ThyronGateway {
  static const _channel = MethodChannel('com.thyron/vpn');

  @override
  bool get canConfigure => true;

  @override
  Future<ThyronStatus> status() async {
    final result = await _channel.invokeMapMethod<Object?, Object?>('status') ?? const {};
    return ThyronStatus.fromPlatform(result);
  }

  @override
  Future<List<DiagnosticCheck>> diagnostics() async {
    final status = await this.status();
    return [
      DiagnosticCheck(
        name: 'vpn',
        status: status.isRunning ? 'ok' : 'warn',
        detail: status.message ?? 'Native VPN service: ${status.state.name}',
      ),
    ];
  }

  @override
  Future<void> start(ThyronConfig config) => _channel.invokeMethod<void>('start', config.toJson());

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
