import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import 'game_domain.dart';

enum BleStatus {
  preparing,
  permissionDenied,
  disabled,
  scanning,
  targetFound,
  targetLost,
  error,
}

class RadarController extends ChangeNotifier {
  RadarController({FlutterReactiveBle? ble})
    : _ble = ble ?? FlutterReactiveBle();
  final FlutterReactiveBle _ble;
  final RssiFilter _filter = RssiFilter();
  StreamSubscription<DiscoveredDevice>? _scan;
  Timer? _lostTimer;
  BleStatus status = BleStatus.preparing;
  RadarReading? reading;
  String? error;
  int? _target;

  Future<void> start(int checkpointId) async {
    _target = checkpointId;
    error = null;
    status = BleStatus.preparing;
    notifyListeners();
    final permissions = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final bluetoothGranted =
        permissions[Permission.bluetoothScan]?.isGranted ?? false;
    if (!bluetoothGranted) {
      status = BleStatus.permissionDenied;
      notifyListeners();
      return;
    }
    await _scan?.cancel();
    _filter.reset();
    reading = null;
    status = BleStatus.scanning;
    notifyListeners();
    _scan = _ble
        .scanForDevices(withServices: const [], scanMode: ScanMode.lowLatency)
        .listen(
          _onDevice,
          onError: (_) {
            status = BleStatus.error;
            error = 'Não foi possível iniciar a busca Bluetooth.';
            notifyListeners();
          },
        );
  }

  void _onDevice(DiscoveredDevice device) {
    if (!_isTarget(device)) return;
    final filtered = _filter.update(device.rssi);
    reading = RadarReading(
      rawRssi: device.rssi,
      filteredRssi: filtered,
      proximity: proximityFor(filtered),
    );
    status = BleStatus.targetFound;
    notifyListeners();
    _lostTimer?.cancel();
    _lostTimer = Timer(const Duration(seconds: 4), () {
      status = BleStatus.targetLost;
      notifyListeners();
    });
  }

  bool _isTarget(DiscoveredDevice device) {
    final target = _target;
    if (target == null) return false;
    final data = device.manufacturerData;
    // Contrato da ESP: 'T', 'R', versão, checkpoint uint16 little-endian, estado.
    if (data.length >= 6 && data[0] == 0x54 && data[1] == 0x52) {
      final checkpointId = data[3] | (data[4] << 8);
      return checkpointId == target;
    }
    // Contrato inicial: ESP anuncia "checkpoint-<id>" no nome ou id.
    // Quando houver service data definitivo, substitua esta regra pelo decoder do anúncio.
    final source = '${device.name} ${device.id}'.toLowerCase();
    return source.contains('treasure-cp-$target') ||
        source.contains('checkpoint-$target') ||
        source.contains('pista-$target');
  }

  Future<void> retry() async {
    if (_target != null) await start(_target!);
  }

  Future<void> stop() async {
    _lostTimer?.cancel();
    await _scan?.cancel();
    _scan = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
