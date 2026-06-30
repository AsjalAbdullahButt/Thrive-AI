import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Outcome of preparing the speech engine (permission + init).
enum SpeechReadyState { ready, denied, permanentlyDenied, unavailable }

/// On-device speech-to-text wrapper. Handles mic permission, init, live partial
/// transcription and clean teardown. Feeds plain text back to the caller, which
/// pushes it through the same /chat pipeline as typed messages.
class SpeechService {
  SpeechService._();
  static final SpeechService instance = SpeechService._();

  final SpeechToText _stt = SpeechToText();
  bool _initialized = false;

  void Function(String text, bool isFinal)? _onResult;
  void Function()? _onDone;
  void Function(String message)? _onError;

  bool get isListening => _stt.isListening;

  /// Request mic permission and initialize the engine once.
  Future<SpeechReadyState> prepare() async {
    final status = await Permission.microphone.request();
    if (status.isPermanentlyDenied || status.isRestricted) {
      return SpeechReadyState.permanentlyDenied;
    }
    if (!status.isGranted) return SpeechReadyState.denied;

    if (!_initialized) {
      _initialized = await _stt.initialize(
        onError: (e) => _onError?.call(_friendlyError(e.errorMsg)),
        onStatus: (s) {
          // 'notListening' / 'done' mean the session ended.
          if (s == 'notListening' || s == 'done') _onDone?.call();
        },
      );
    }
    return _initialized ? SpeechReadyState.ready : SpeechReadyState.unavailable;
  }

  /// Start a listening session. [onResult] fires with live partial text and a
  /// final flag; [onDone] when the session ends; [onError] on failure.
  Future<void> start({
    required void Function(String text, bool isFinal) onResult,
    required void Function() onDone,
    required void Function(String message) onError,
  }) async {
    _onResult = onResult;
    _onDone = onDone;
    _onError = onError;
    await _stt.listen(
      onResult: (r) => _onResult?.call(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  Future<void> stop() async {
    if (_stt.isListening) await _stt.stop();
  }

  Future<void> cancel() async {
    if (_stt.isListening) await _stt.cancel();
  }

  /// Deep-link to the app settings so the user can re-enable the mic.
  Future<void> openSettings() => openAppSettings();

  String _friendlyError(String code) {
    switch (code) {
      case 'error_no_match':
      case 'error_speech_timeout':
        return "I didn't catch that. Tap the mic and try again.";
      case 'error_network':
      case 'error_network_timeout':
        return 'Voice input needs a connection right now. Please try again.';
      case 'error_busy':
        return 'The microphone is busy. Please try again in a moment.';
      default:
        return "Couldn't capture audio. Tap the mic to try again.";
    }
  }
}
