import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import 'device_page.dart';
import 'device_prefs.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _ble = FlutterReactiveBle();
  final Map<String, DiscoveredDevice> _devices = {};
  StreamSubscription<DiscoveredDevice>? _scanSub;
  StreamSubscription<BleStatus>? _statusSub;
  Timer? _rebuildThrottle;
  bool _dirty = false;
  BleStatus _status = BleStatus.unknown;
  bool _scanning = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _statusSub = _ble.statusStream.listen((status) {
      setState(() => _status = status);
    });
    _init();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _statusSub?.cancel();
    _rebuildThrottle?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final saved = await DevicePrefs.load();
    if (saved != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DevicePage(
              deviceId: saved.id,
              deviceName: saved.name,
              isReconnect: true,
            ),
          ),
        );
      });
    }

    _startScan();
  }

  void _startScan() {
    setState(() {
      _error = null;
      _devices.clear();
      _scanning = true;
    });
    _scanSub?.cancel();
    _scanSub = _ble.scanForDevices(withServices: const [], scanMode: ScanMode.lowLatency).listen(
      (device) {
        _devices[device.id] = device;
        _dirty = true;
      },
      onError: (e) => setState(() {
        _error = 'Scan failed: $e';
        _scanning = false;
      }),
    );
    _rebuildThrottle?.cancel();
    _rebuildThrottle = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_dirty && mounted) {
        _dirty = false;
        setState(() {});
      }
    });
  }

  void _stopScan() {
    _scanSub?.cancel();
    _rebuildThrottle?.cancel();
    setState(() => _scanning = false);
  }

  @override
  Widget build(BuildContext context) {
    final results = _devices.values.toList();
    final bluetoothReady = _status == BleStatus.ready;

    return Scaffold(
      appBar: AppBar(
        title: const Text('BLE Weight Scale'),
        actions: [
          IconButton(
            icon: Icon(_scanning ? Icons.stop : Icons.refresh),
            onPressed: _scanning ? _stopScan : _startScan,
          ),
        ],
      ),
      body: Column(
        children: [
          if (!bluetoothReady)
            Container(
              width: double.infinity,
              color: Colors.red.shade100,
              padding: const EdgeInsets.all(12),
              child: Text('Bluetooth status: ${_status.name}'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (_scanning) const LinearProgressIndicator(),
          Expanded(
            child: results.isEmpty
                ? const Center(child: Text('No devices found yet. Tap refresh to scan.'))
                : ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final device = results[index];
                      final name = device.name.isNotEmpty ? device.name : 'Unknown device';
                      return ListTile(
                        key: ValueKey(device.id),
                        leading: const Icon(Icons.bluetooth),
                        title: Text(name),
                        subtitle: Text(device.id),
                        trailing: Text('${device.rssi} dBm'),
                        onTap: () {
                          _stopScan();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DevicePage(deviceId: device.id, deviceName: name),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
