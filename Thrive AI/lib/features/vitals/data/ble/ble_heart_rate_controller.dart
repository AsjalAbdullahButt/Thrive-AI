import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/network/api_exception.dart';
import '../estimate_repository.dart';
import 'baseline_placeholder.dart';
import 'heart_rate_parser.dart';
import 'hrv_features.dart';

/// The standard Bluetooth SIG Heart Rate Service / Measurement UUIDs.
final Guid heartRateServiceUuid = Guid('180D');
final Guid heartRateMeasurementUuid = Guid('2A37');

/// Connection lifecycle surfaced to the UI — a real state machine instead of
/// a boolean "connected" toggle.
enum BleConnectionPhase {
  idle,
  unsupported,
  permissionDenied,
  scanning,
  connecting,
  connected, // subscribed and actively receiving HR notifications
  noData, // connected, but no notification arrived within the grace period
  noHeartRateService, // connected, but discoverServices() found no 180D service
  noDevicesFound, // scan completed with zero nearby advertisers
  disconnected,
}

/// Drives a REAL wearable connection: scans for, connects to, and streams
/// heart-rate (and, where the peripheral supports it, RR-interval/HRV) data
/// from a standard BLE Heart Rate Service (0x180D) peripheral — generic BLE
/// heart-rate straps and Wear OS devices.
///
/// This does NOT work with a real Apple Watch: Apple does not expose heart
/// rate over BLE to third-party apps — HealthKit is the only path, which is a
/// separate, non-BLE integration this controller does not implement.
///
/// Feature windows are submitted to the same /physiological/estimate
/// pipeline the WESAD replay demo uses (see `WesadStreamController`). Two
/// caveats, surfaced to the UI rather than hidden:
///  - Standard BLE HR peripherals cannot supply EDA — there is no BLE GATT
///    service for it — so `mean_scl`/`scr_peak_count`/`mean_scr_amplitude`
///    always fall back to [BaselinePlaceholder] ([usingEdaPlaceholder]).
///  - Some peripherals don't send RR-intervals, so the HRV features
///    (rmssd/sdnn/pnn50/hf_power) fall back to the same placeholder for that
///    window ([usingHrvPlaceholder]).
class BleHeartRateController extends ChangeNotifier {
  BleHeartRateController({EstimateRepository? estimate})
    : _estimate = estimate ?? EstimateRepository.instance;

  final EstimateRepository _estimate;

  static const _scanTimeout = Duration(seconds: 10);
  static const _connectTimeout = Duration(seconds: 15);
  static const _noDataGrace = Duration(seconds: 8);
  static const _windowDuration = Duration(seconds: 30);

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _valueSub;
  Timer? _noDataTimer;
  Timer? _windowTimer;
  BluetoothDevice? _device;

  String? sessionId;
  String? deviceName;
  int sampled = 0;
  EstimateResult? latest;
  String? error;
  bool usingHrvPlaceholder = false;
  // Always true: no standard BLE service exposes EDA/GSR, so it can never be
  // real on this path (see class doc).
  final bool usingEdaPlaceholder = true;
  BleConnectionPhase phase = BleConnectionPhase.idle;
  bool _disposed = false;

  final List<int> _bpmWindow = [];
  final List<double> _rrWindow = [];

  bool get streaming =>
      phase == BleConnectionPhase.connected || phase == BleConnectionPhase.noData;

  /// Scan for, connect to, and start streaming from the first nearby Heart
  /// Rate Service peripheral. Never throws — failures land in [error] and
  /// [phase] instead (this feeds a UI, not an API).
  Future<void> connect() async {
    if (streaming ||
        phase == BleConnectionPhase.scanning ||
        phase == BleConnectionPhase.connecting) {
      return;
    }
    error = null;
    _setPhase(BleConnectionPhase.scanning);

    if (!await FlutterBluePlus.isSupported) {
      error = 'This device does not support Bluetooth Low Energy.';
      _setPhase(BleConnectionPhase.unsupported);
      return;
    }

    if (!await _requestPermissions()) {
      error = 'Bluetooth permission is required to connect a device.';
      _setPhase(BleConnectionPhase.permissionDenied);
      return;
    }

    try {
      final session = await _estimate.startSession();
      sessionId = session.sessionId;
    } catch (e) {
      error = e is ApiException ? e.message : 'Could not start the stream.';
      _setPhase(BleConnectionPhase.disconnected);
      return;
    }

    final found = await _scanForHeartRateDevice();
    if (_disposed) return;
    if (found == null) {
      return;
    }

    await _connectAndSubscribe(found);
  }

  Future<BluetoothDevice?> _scanForHeartRateDevice() async {
    BluetoothDevice? found;
    final completer = Completer<void>();
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      if (results.isNotEmpty && found == null) {
        found = results.first.device;
        if (!completer.isCompleted) completer.complete();
      }
    });

    try {
      await FlutterBluePlus.startScan(
        withServices: [heartRateServiceUuid],
        timeout: _scanTimeout,
      );
      await Future.any([completer.future, Future.delayed(_scanTimeout)]);
    } catch (_) {
      // Scan failures (adapter off, transport error, ...) just mean "not found".
    } finally {
      await FlutterBluePlus.stopScan();
      await _scanSub?.cancel();
      _scanSub = null;
    }
    if (found == null) {
      error = 'No Bluetooth devices found nearby. Make sure Bluetooth '
          '(and, on older Android, Location) is turned on.';
      _setPhase(BleConnectionPhase.noDevicesFound);
    }
    return found;
  }

  Future<void> _connectAndSubscribe(BluetoothDevice device) async {
    _device = device;
    deviceName = device.platformName.isNotEmpty ? device.platformName : device.advName;
    _setPhase(BleConnectionPhase.connecting);
    try {
      await device.connect(license: License.nonprofit, timeout: _connectTimeout);
      _connSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected && streaming) {
          _handleUnexpectedDisconnect();
        }
      });

      final services = await device.discoverServices();
      final hrService = services.firstWhere(
        (s) => s.uuid == heartRateServiceUuid,
        orElse: () => throw StateError('Heart Rate service not found'),
      );
      final hrChar = hrService.characteristics.firstWhere(
        (c) => c.uuid == heartRateMeasurementUuid,
        orElse: () => throw StateError('Heart Rate Measurement characteristic not found'),
      );

      await hrChar.setNotifyValue(true);
      _valueSub = hrChar.onValueReceived.listen(_onHeartRateData);

      _setPhase(BleConnectionPhase.noData);
      _armNoDataTimer();
      _windowTimer = Timer.periodic(_windowDuration, (_) => _submitWindow());
    } on StateError {
      error = 'This device doesn’t broadcast standard Bluetooth heart-rate '
          'data — it may only work with its own app. Try a dedicated BLE '
          'heart-rate strap instead.';
      await _teardownDevice();
      _setPhase(BleConnectionPhase.noHeartRateService);
    } catch (e) {
      error = 'Could not connect to the device. Please try again.';
      await _teardownDevice();
      _setPhase(BleConnectionPhase.disconnected);
    }
  }

  void _onHeartRateData(List<int> data) {
    final sample = parseHeartRateMeasurement(data);
    if (sample == null) return;
    _armNoDataTimer();
    _bpmWindow.add(sample.bpm);
    _rrWindow.addAll(sample.rrIntervalsMs);
    if (phase != BleConnectionPhase.connected) {
      _setPhase(BleConnectionPhase.connected);
    }
  }

  void _armNoDataTimer() {
    _noDataTimer?.cancel();
    _noDataTimer = Timer(_noDataGrace, () {
      if (streaming) _setPhase(BleConnectionPhase.noData);
    });
  }

  Future<void> _submitWindow() async {
    if (_bpmWindow.isEmpty || sessionId == null) return;
    final bpmSnapshot = List<int>.from(_bpmWindow);
    final rrSnapshot = List<double>.from(_rrWindow);
    _bpmWindow.clear();
    _rrWindow.clear();

    final meanHr = bpmSnapshot.reduce((a, b) => a + b) / bpmSnapshot.length;
    final hrv = computeHrvFeatures(rrSnapshot);
    usingHrvPlaceholder = hrv == null;
    final baseline = await BaselinePlaceholder.load();

    final features = <String, double>{
      'mean_hr': meanHr,
      'rmssd': hrv?.rmssd ?? baseline['rmssd'] ?? 0,
      'sdnn': hrv?.sdnn ?? baseline['sdnn'] ?? 0,
      'pnn50': hrv?.pnn50 ?? baseline['pnn50'] ?? 0,
      'hf_power': hrv?.hfPower ?? baseline['hf_power'] ?? 0,
      'mean_scl': baseline['mean_scl'] ?? 0,
      'scr_peak_count': baseline['scr_peak_count'] ?? 0,
      'mean_scr_amplitude': baseline['mean_scr_amplitude'] ?? 0,
    };

    try {
      latest = await _estimate.submitReading(sessionId!, features);
      sampled++;
      _safeNotify();
    } catch (e) {
      error = e is ApiException ? e.message : 'The stream hit an error.';
      await stop();
    }
  }

  Future<bool> _requestPermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    return statuses.values.every((s) => s.isGranted || s.isLimited);
  }

  void _handleUnexpectedDisconnect() {
    error = 'The device disconnected.';
    unawaited(stop());
  }

  Future<void> _teardownDevice() async {
    _noDataTimer?.cancel();
    _noDataTimer = null;
    _windowTimer?.cancel();
    _windowTimer = null;
    await _valueSub?.cancel();
    _valueSub = null;
    await _connSub?.cancel();
    _connSub = null;
    final device = _device;
    _device = null;
    if (device != null) {
      try {
        await device.disconnect();
      } catch (_) {
        // Best-effort; the peripheral may already be gone.
      }
    }
  }

  /// Stop streaming, disconnect, and end the backend session. Returns the
  /// session summary if known (mirrors `WesadStreamController.stop`).
  Future<SessionDetail?> stop() async {
    final wasStreaming = streaming;
    await _teardownDevice();
    _bpmWindow.clear();
    _rrWindow.clear();
    _setPhase(BleConnectionPhase.disconnected);
    if (sessionId != null && wasStreaming) {
      try {
        return await _estimate.endSession(sessionId!);
      } catch (_) {
        // Ending is best-effort; the readings are already persisted.
      }
    }
    return null;
  }

  /// Deep-link to the app settings so the user can grant Bluetooth permission.
  Future<void> openSettings() => openAppSettings();

  void _setPhase(BleConnectionPhase next) {
    phase = next;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_scanSub?.cancel());
    unawaited(_teardownDevice());
    super.dispose();
  }
}
