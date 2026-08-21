import 'dart:async';

import 'package:flutter/material.dart';

import 'gateway.dart';
import 'models.dart';

const _ink = Color(0xFF14221F);
const _paper = Color(0xFFF2F0E8);
const _mint = Color(0xFF49D69B);
const _amber = Color(0xFFF3B44D);

class ThyronApp extends StatelessWidget {
  const ThyronApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Thyron',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: _mint, brightness: Brightness.light),
          scaffoldBackgroundColor: _paper,
          fontFamily: 'sans-serif',
          useMaterial3: true,
        ),
        home: const ThyronShell(),
      );
}

class ThyronShell extends StatefulWidget {
  const ThyronShell({super.key});

  @override
  State<ThyronShell> createState() => _ThyronShellState();
}

class _ThyronShellState extends State<ThyronShell> {
  final _gateway = ThyronGateway();
  final _controlController = TextEditingController(text: 'http://127.0.0.1:3000');
  final _relayController = TextEditingController(text: '127.0.0.1:33478');
  final _hostnameController = TextEditingController(text: 'thyron-device');
  ThyronStatus _status = const ThyronStatus(state: TunnelState.stopped);
  List<DiagnosticCheck> _checks = const [];
  Timer? _poller;
  int _page = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 5), (_) => _refresh(silent: true));
  }

  @override
  void dispose() {
    _poller?.cancel();
    _controlController.dispose();
    _relayController.dispose();
    _hostnameController.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _busy = true);
    final status = await _gateway.status();
    if (!mounted) return;
    setState(() {
      _status = status;
      _busy = false;
    });
  }

  Future<void> _toggleConnection() async {
    setState(() => _busy = true);
    try {
      if (_status.isRunning) {
        await _gateway.stop();
      } else if (_gateway.canConfigure) {
        await _gateway.start(ThyronConfig(
          controlUrl: _controlController.text.trim(),
          relayServer: _relayController.text.trim(),
          hostname: _hostnameController.text.trim(),
        ));
      } else {
        throw StateError('Start the Thyron daemon using your operating system service.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await _refresh(silent: true);
    } on Object catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadDiagnostics() async {
    setState(() => _busy = true);
    try {
      final checks = await _gateway.diagnostics();
      if (mounted) setState(() => _checks = checks);
    } on Object catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 820;
        final pages = [
          _Overview(status: _status, busy: _busy, onToggle: _toggleConnection, onRefresh: () => _refresh()),
          _Peers(status: _status),
          _Diagnostics(checks: _checks, busy: _busy, onRun: _loadDiagnostics),
          _Settings(
            editable: _gateway.canConfigure,
            controlController: _controlController,
            relayController: _relayController,
            hostnameController: _hostnameController,
          ),
        ];
        return Scaffold(
          body: SafeArea(
            child: Row(children: [
              if (wide) _Rail(selected: _page, onSelect: (value) => setState(() => _page = value)),
              Expanded(
                child: Column(children: [
                  _Header(status: _status),
                  Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: pages[_page])),
                ]),
              ),
            ]),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _page,
                  onDestinationSelected: (value) => setState(() => _page = value),
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Overview'),
                    NavigationDestination(icon: Icon(Icons.hub_outlined), label: 'Peers'),
                    NavigationDestination(icon: Icon(Icons.monitor_heart_outlined), label: 'Health'),
                    NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Settings'),
                  ],
                ),
        );
      });
}

class _Header extends StatelessWidget {
  const _Header({required this.status});
  final ThyronStatus status;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.route_rounded, color: _mint),
          ),
          const SizedBox(width: 13),
          const Text('THYRON', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2.5)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: status.isRunning ? _mint.withAlpha(35) : Colors.black.withAlpha(12), borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: status.isRunning ? _mint : Colors.grey, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(status.state.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      );
}

class _Rail extends StatelessWidget {
  const _Rail({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        width: 94,
        margin: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(28)),
        child: NavigationRail(
          backgroundColor: Colors.transparent,
          indicatorColor: _mint,
          selectedIconTheme: const IconThemeData(color: _ink),
          unselectedIconTheme: const IconThemeData(color: Colors.white60),
          labelType: NavigationRailLabelType.none,
          selectedIndex: selected,
          onDestinationSelected: onSelect,
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.grid_view_rounded), label: Text('Overview')),
            NavigationRailDestination(icon: Icon(Icons.hub_outlined), label: Text('Peers')),
            NavigationRailDestination(icon: Icon(Icons.monitor_heart_outlined), label: Text('Health')),
            NavigationRailDestination(icon: Icon(Icons.tune_rounded), label: Text('Settings')),
          ],
        ),
      );
}

class _Overview extends StatelessWidget {
  const _Overview({required this.status, required this.busy, required this.onToggle, required this.onRefresh});
  final ThyronStatus status;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        key: const ValueKey('overview'),
        padding: const EdgeInsets.all(28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Private network,\nwithout the friction.', style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, height: .98, color: _ink)),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(28)),
            child: Wrap(runSpacing: 22, spacing: 38, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(
                width: 170,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(status.isRunning ? 'ONLINE' : 'OFFLINE', style: const TextStyle(color: _mint, fontWeight: FontWeight.w800, letterSpacing: 2)),
                  const SizedBox(height: 8),
                  Text(status.virtualIp.isEmpty ? 'No virtual IP' : status.virtualIp, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ]),
              ),
              _Metric(value: '${status.peers.length}', label: 'peers'),
              _Metric(value: '${status.directPeers}', label: 'direct'),
              _Metric(value: '${status.relayPeers}', label: 'relay'),
              FilledButton.icon(
                onPressed: busy ? null : onToggle,
                style: FilledButton.styleFrom(backgroundColor: status.isRunning ? _amber : _mint, foregroundColor: _ink, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18)),
                icon: busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(status.isRunning ? Icons.power_settings_new : Icons.bolt),
                label: Text(status.isRunning ? 'Disconnect' : 'Connect'),
              ),
            ]),
          ),
          if (status.message != null) Padding(padding: const EdgeInsets.only(top: 18), child: Text(status.message!, style: const TextStyle(color: Colors.black54))),
          const SizedBox(height: 26),
          OutlinedButton.icon(onPressed: busy ? null : onRefresh, icon: const Icon(Icons.refresh), label: const Text('Refresh status')),
        ]),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 78,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
          Text(label, style: const TextStyle(color: Colors.white54)),
        ]),
      );
}

class _Peers extends StatelessWidget {
  const _Peers({required this.status});
  final ThyronStatus status;

  @override
  Widget build(BuildContext context) => ListView(
        key: const ValueKey('peers'),
        padding: const EdgeInsets.all(28),
        children: [
          Text('Network peers', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('${status.peers.length} devices visible from this node', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 22),
          if (status.peers.isEmpty) const _Empty(message: 'No peers are connected yet.'),
          for (final peer in status.peers)
            Card(
              elevation: 0,
              color: Colors.white.withAlpha(180),
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: peer.path == 'direct' ? _mint : _amber, child: const Icon(Icons.devices, color: _ink)),
                title: Text(peer.hostname, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(peer.virtualIp),
                trailing: Text(peer.path.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
              ),
            ),
        ],
      );
}

class _Diagnostics extends StatelessWidget {
  const _Diagnostics({required this.checks, required this.busy, required this.onRun});
  final List<DiagnosticCheck> checks;
  final bool busy;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) => ListView(
        key: const ValueKey('diagnostics'),
        padding: const EdgeInsets.all(28),
        children: [
          Row(children: [
            Expanded(child: Text('System health', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900))),
            FilledButton.icon(onPressed: busy ? null : onRun, icon: const Icon(Icons.play_arrow), label: const Text('Run checks')),
          ]),
          const SizedBox(height: 22),
          if (checks.isEmpty) const _Empty(message: 'Run diagnostics to inspect the tunnel stack.'),
          for (final check in checks)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 5),
              leading: Icon(check.status == 'ok' ? Icons.check_circle : check.status == 'warn' ? Icons.warning_rounded : Icons.error, color: check.status == 'ok' ? Colors.green : _amber),
              title: Text(check.name.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
              subtitle: Text(check.detail),
              trailing: check.latencyMs == null ? null : Text('${check.latencyMs} ms'),
            ),
        ],
      );
}

class _Settings extends StatelessWidget {
  const _Settings({required this.editable, required this.controlController, required this.relayController, required this.hostnameController});
  final bool editable;
  final TextEditingController controlController;
  final TextEditingController relayController;
  final TextEditingController hostnameController;

  @override
  Widget build(BuildContext context) => ListView(
        key: const ValueKey('settings'),
        padding: const EdgeInsets.all(28),
        children: [
          Text('Connection settings', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(editable ? 'Used when starting the native VPN service.' : 'Desktop settings are owned by the installed Thyron daemon service.', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 24),
          _Field(label: 'Control plane URL', controller: controlController, enabled: editable),
          _Field(label: 'Relay server', controller: relayController, enabled: editable),
          _Field(label: 'Device name', controller: hostnameController, enabled: editable),
        ],
      );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.controller, required this.enabled});
  final String label;
  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(controller: controller, enabled: enabled, decoration: InputDecoration(labelText: label, filled: true, fillColor: Colors.white70, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(30),
        decoration: BoxDecoration(border: Border.all(color: Colors.black12), borderRadius: BorderRadius.circular(20)),
        child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
      );
}
