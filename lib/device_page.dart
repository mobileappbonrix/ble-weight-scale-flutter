import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

import 'ble_uuids.dart';
import 'device_prefs.dart';
import 'text_weight.dart';
import 'weight_measurement.dart';

class _CharReading {
  final Characteristic char;
  final bool isStandardWeight;
  bool isLive = false;
  List<int>? bytes;
  WeightMeasurement? weight;
  TextWeightReading? textWeight;
  String? decodedText;
  StreamSubscription<List<int>>? sub;

  _CharReading(this.char, this.isStandardWeight);

  // Only data that actually streamed in via notify/indicate can be a live weight reading.
  // A one-off read() of some unrelated static characteristic (device info, battery, etc.)
  // must never be mistaken for a weight value just because its bytes happen to parse.
  void applyLiveBytes(List<int> value) {
    isLive = true;
    bytes = value;
    weight = isStandardWeight ? WeightMeasurement.tryParse(value) : null;
    decodedText = weight == null ? tryDecodeText(value) : null;
    textWeight = (weight == null && decodedText != null) ? TextWeightReading.tryParse(decodedText!) : null;
  }

  void applyStaticBytes(List<int> value) {
    bytes = value;
    decodedText = tryDecodeText(value);
    weight = null;
    textWeight = null;
  }

  String get propertiesLabel {
    final parts = <String>[];
    if (char.isReadable) parts.add('R');
    if (char.isWritableWithResponse || char.isWritableWithoutResponse) parts.add('W');
    if (char.isNotifiable) parts.add('N');
    if (char.isIndicatable) parts.add('I');
    return parts.join('');
  }
}

String _keyFor(Characteristic char) => '${char.service.id}/${char.id}';

class DevicePage extends StatefulWidget {
  final String deviceId;
  final String deviceName;
  final bool isReconnect;

  const DevicePage({
    super.key,
    required this.deviceId,
    required this.deviceName,
    this.isReconnect = false,
  });

  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  final _ble = FlutterReactiveBle();

  DeviceConnectionState _connectionState = DeviceConnectionState.disconnecting;
  StreamSubscription<ConnectionStateUpdate>? _connectionSub;
  Timer? _reconnectTimer;
  bool _manualDisconnect = false;

  final Map<String, _CharReading> _readings = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _connectionSub?.cancel();
    for (final reading in _readings.values) {
      reading.sub?.cancel();
    }
    super.dispose();
  }

  void _connect() {
    setState(() => _error = null);
    _connectionSub = _ble
        .connectToDevice(id: widget.deviceId, connectionTimeout: const Duration(seconds: 10))
        .listen(_onConnectionUpdate, onError: (e) => setState(() => _error = 'Connect failed: $e'));
  }

  void _onConnectionUpdate(ConnectionStateUpdate update) {
    setState(() => _connectionState = update.connectionState);

    if (update.connectionState == DeviceConnectionState.connected) {
      DevicePrefs.save(widget.deviceId, widget.deviceName);
      _discoverAndSubscribe();
    }

    if (update.connectionState == DeviceConnectionState.disconnected) {
      for (final reading in _readings.values) {
        reading.sub?.cancel();
      }
      setState(() => _readings.clear());

      if (!_manualDisconnect) {
        _reconnectTimer?.cancel();
        _reconnectTimer = Timer(const Duration(seconds: 3), () {
          if (mounted && !_manualDisconnect) _connect();
        });
      }
    }
  }

  Future<void> _disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    await _connectionSub?.cancel();
    setState(() => _connectionState = DeviceConnectionState.disconnected);
  }

  Future<void> _reconnectManually() async {
    _manualDisconnect = false;
    _connect();
  }

  Future<void> _discoverAndSubscribe() async {
    try {
      await _ble.discoverAllServices(widget.deviceId);
      final services = await _ble.getDiscoveredServices(widget.deviceId);

      for (final service in services) {
        for (final char in service.characteristics) {
          final isStandardWeight =
              service.id == weightScaleServiceUuid && char.id == weightMeasurementCharUuid;
          final reading = _CharReading(char, isStandardWeight);
          _readings[_keyFor(char)] = reading;

          if (char.isNotifiable || char.isIndicatable) {
            _subscribeTo(reading);
          } else if (char.isReadable) {
            _readOnce(reading);
          }
        }
      }
      setState(() {});
    } catch (e) {
      setState(() => _error = 'Service discovery failed: $e');
    }
  }

  void _subscribeTo(_CharReading reading) {
    reading.sub?.cancel();
    reading.sub = reading.char.subscribe().listen((bytes) {
      setState(() => reading.applyLiveBytes(bytes));
    }, onError: (e) => setState(() => _error = 'Notify failed on ${reading.char.id}: $e'));
  }

  Future<void> _readOnce(_CharReading reading) async {
    try {
      final bytes = await reading.char.read();
      setState(() => reading.applyStaticBytes(bytes));
    } catch (_) {
      // not all characteristics can actually be read despite advertising the property
    }
  }

  String _hex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

  String _stateLabel(DeviceConnectionState state) {
    switch (state) {
      case DeviceConnectionState.connecting:
        return 'Connecting...';
      case DeviceConnectionState.connected:
        return 'Connected';
      case DeviceConnectionState.disconnecting:
        return 'Disconnecting...';
      case DeviceConnectionState.disconnected:
        return 'Disconnected';
    }
  }

  _CharReading? get _bestReading {
    final values = _readings.values;
    for (final r in values) {
      if (r.isStandardWeight && r.weight != null) return r;
    }
    for (final r in values) {
      if (r.weight != null) return r;
    }
    for (final r in values) {
      if (r.textWeight != null) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = _connectionState == DeviceConnectionState.connected;
    final isBusy = _connectionState == DeviceConnectionState.connecting ||
        _connectionState == DeviceConnectionState.disconnecting;
    final best = _bestReading;

    return Scaffold(
      appBar: AppBar(title: Text(widget.deviceName)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                  color: isConnected ? Colors.blue : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  widget.isReconnect && _connectionState == DeviceConnectionState.connecting
                      ? 'Reconnecting to last device...'
                      : _stateLabel(_connectionState),
                ),
                if (!_manualDisconnect && _connectionState == DeviceConnectionState.disconnected) ...[
                  const SizedBox(width: 8),
                  const Text('(will retry automatically)', style: TextStyle(color: Colors.grey)),
                ],
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            if (best != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        best.weight != null ? 'Weight' : 'Weight (text protocol)',
                        style: const TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        best.weight != null
                            ? '${best.weight!.weight.toStringAsFixed(2)} ${best.weight!.unit}'
                            : '${best.textWeight!.rawNumber} ${best.textWeight!.unit ?? ''}',
                        style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              )
            else if (isConnected)
              const Text('Waiting for weight data... see characteristics below'),
            const SizedBox(height: 16),
            if (isConnected) ...[
              const Text('All characteristics', style: TextStyle(fontWeight: FontWeight.bold)),
              Expanded(
                child: ListView(
                  children: _readings.values.map((reading) {
                    return Card(
                      child: ListTile(
                        title: Text(
                          '${reading.char.service.id} / ${reading.char.id}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        subtitle: Text(
                          reading.bytes == null
                              ? '[${reading.propertiesLabel}] no data yet'
                              : '[${reading.propertiesLabel}]${reading.isLive ? ' live' : ' static'} hex: ${_hex(reading.bytes!)}'
                              '${reading.decodedText != null ? '\ntext: ${reading.decodedText}' : ''}',
                        ),
                        isThreeLine: reading.decodedText != null,
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            if (reading.char.isReadable)
                              IconButton(
                                icon: const Icon(Icons.download),
                                tooltip: 'Read',
                                onPressed: () => _readOnce(reading),
                              ),
                            if (reading.char.isNotifiable || reading.char.isIndicatable)
                              IconButton(
                                icon: const Icon(Icons.notifications),
                                tooltip: 'Re-subscribe',
                                onPressed: () => _subscribeTo(reading),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: isBusy ? null : (isConnected ? _disconnect : _reconnectManually),
              icon: Icon(isConnected ? Icons.link_off : Icons.link),
              label: Text(isConnected ? 'Disconnect' : 'Connect'),
            ),
          ],
        ),
      ),
    );
  }
}
