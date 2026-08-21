enum TunnelState { stopped, starting, pendingApproval, connected, reconnecting, error }

class Peer {
  const Peer({required this.id, required this.hostname, required this.virtualIp, required this.path});

  factory Peer.fromJson(Map<String, Object?> json) => Peer(
        id: json['device_id'] as String? ?? '',
        hostname: json['hostname'] as String? ?? 'Unknown device',
        virtualIp: json['virtual_ip'] as String? ?? '',
        path: json['path'] as String? ?? 'probing',
      );

  final String id;
  final String hostname;
  final String virtualIp;
  final String path;
}

class ThyronStatus {
  const ThyronStatus({
    required this.state,
    this.deviceId = '',
    this.hostname = '',
    this.virtualIp = '',
    this.uptimeSeconds = 0,
    this.peers = const [],
    this.message,
  });

  factory ThyronStatus.fromDaemon(Map<String, Object?> json) {
    final peers = (json['peers'] as List<Object?>? ?? const [])
        .whereType<Map<String, Object?>>()
        .map(Peer.fromJson)
        .toList(growable: false);
    return ThyronStatus(
      state: TunnelState.connected,
      deviceId: json['device_id'] as String? ?? '',
      hostname: json['hostname'] as String? ?? '',
      virtualIp: json['virtual_ip'] as String? ?? '',
      uptimeSeconds: (json['uptime_secs'] as num?)?.toInt() ?? 0,
      peers: peers,
    );
  }

  factory ThyronStatus.fromPlatform(Map<Object?, Object?> json) {
    final stateName = json['state'] as String? ?? 'stopped';
    return ThyronStatus(
      state: TunnelState.values.firstWhere(
        (state) => state.name == stateName,
        orElse: () => TunnelState.error,
      ),
      hostname: json['hostname'] as String? ?? '',
      virtualIp: json['virtualIp'] as String? ?? '',
      message: json['message'] as String?,
    );
  }

  final TunnelState state;
  final String deviceId;
  final String hostname;
  final String virtualIp;
  final int uptimeSeconds;
  final List<Peer> peers;
  final String? message;

  bool get isRunning => state != TunnelState.stopped && state != TunnelState.error;
  int get directPeers => peers.where((peer) => peer.path == 'direct').length;
  int get relayPeers => peers.where((peer) => peer.path == 'relay').length;
}

class DiagnosticCheck {
  const DiagnosticCheck({required this.name, required this.status, required this.detail, this.latencyMs});

  final String name;
  final String status;
  final String detail;
  final int? latencyMs;
}

class ThyronConfig {
  const ThyronConfig({required this.controlUrl, required this.relayServer, required this.hostname});

  final String controlUrl;
  final String relayServer;
  final String hostname;

  Map<String, Object?> toJson() => {
        'controlUrl': controlUrl,
        'relayServer': relayServer,
        'hostname': hostname,
      };
}
