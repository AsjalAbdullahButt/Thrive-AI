import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import 'estimate_repository.dart';
import 'wesad_replay_source.dart';

/// Drives the honest "Simulated sensor stream (WESAD replay)" demo: starts a
/// session, then submits one WESAD feature window to the model every [interval]
/// so the dashboard, vitals and chat context reflect real model output.
///
/// A [ChangeNotifier] (no extra state library), so screens just listen.
class WesadStreamController extends ChangeNotifier {
  WesadStreamController({
    EstimateRepository? estimate,
    WesadReplaySource? source,
  }) : _estimate = estimate ?? EstimateRepository.instance,
       _source = source ?? WesadReplaySource.instance;

  final EstimateRepository _estimate;
  final WesadReplaySource _source;

  Timer? _timer;
  List<WesadWindow> _windows = const [];
  int _index = 0;

  String? sessionId;
  int sampled = 0;
  EstimateResult? latest;
  String? error;
  bool streaming = false;
  bool _disposed = false;

  Future<void> start({
    Duration interval = const Duration(seconds: 3),
  }) async {
    if (streaming) return;
    streaming = true;
    error = null;
    sampled = 0;
    latest = null;
    _index = 0;
    _safeNotify();
    try {
      final session = await _estimate.startSession();
      sessionId = session.sessionId;
      _windows = await _source.load();
      await _tick(); // emit one immediately
      _timer = Timer.periodic(interval, (_) => _tick());
    } catch (e) {
      error = e is ApiException ? e.message : 'Could not start the stream.';
      streaming = false;
      _safeNotify();
    }
  }

  Future<void> _tick() async {
    if (_windows.isEmpty || sessionId == null) return;
    final window = _windows[_index % _windows.length];
    _index++;
    try {
      latest = await _estimate.submitReading(sessionId!, window.features);
      sampled++;
      _safeNotify();
    } catch (e) {
      error = e is ApiException ? e.message : 'The stream hit an error.';
      await stop();
    }
  }

  /// Stop streaming and close the session. Returns the session summary if known.
  Future<SessionDetail?> stop() async {
    _timer?.cancel();
    _timer = null;
    final wasStreaming = streaming;
    streaming = false;
    _safeNotify();
    if (sessionId != null && wasStreaming) {
      try {
        return await _estimate.endSession(sessionId!);
      } catch (_) {
        // Ending is best-effort; the readings are already persisted.
      }
    }
    return null;
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
