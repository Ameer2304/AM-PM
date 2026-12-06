import 'dart:async';

/// Simple in-memory countdown controller for Today step wait timers.
///
/// Runs one countdown at a time while the app is open, ticks every second,
/// invokes [onFinish] once when reaching zero, and stops cleanly on [cancel]
/// or [dispose].
class StepTimerController {
  final void Function()? _onChanged;
  final FutureOr<void> Function()? _onFinish;

  Timer? _timer;
  String? _activeKey;
  int _remainingSeconds = 0;

  StepTimerController({
    void Function()? onChanged,
    FutureOr<void> Function()? onFinish,
  })  : _onChanged = onChanged,
        _onFinish = onFinish;

  String? get activeKey => _activeKey;
  int get remainingSeconds => _remainingSeconds;
  bool get isRunning =>
      _timer != null && _activeKey != null && _remainingSeconds > 0;

  bool isRunningFor(String key) => isRunning && _activeKey == key;

  /// Formats [totalSeconds] as `mm:ss` (clamped at `00:00`).
  static String formatDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = (safe ~/ 60).toString().padLeft(2, '0');
    final seconds = (safe % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Starts a countdown for [key] lasting [minutes] whole minutes.
  /// Any currently running timer is cancelled without firing [onFinish].
  void start(String key, {required int minutes}) {
    if (minutes <= 0) return;
    _timer?.cancel();
    _activeKey = key;
    _remainingSeconds = minutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), _tick);
    _onChanged?.call();
  }

  void _tick(Timer timer) {
    if (_remainingSeconds <= 1) {
      timer.cancel();
      _timer = null;
      _activeKey = null;
      _remainingSeconds = 0;
      _onChanged?.call();
      _onFinish?.call();
      return;
    }
    _remainingSeconds -= 1;
    _onChanged?.call();
  }

  /// Stops the active countdown without triggering [onFinish].
  void cancel() {
    if (_timer == null && _activeKey == null && _remainingSeconds == 0) return;
    _timer?.cancel();
    _timer = null;
    _activeKey = null;
    _remainingSeconds = 0;
    _onChanged?.call();
  }

  /// Cancels any active timer without notifying listeners or triggering finish.
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _activeKey = null;
    _remainingSeconds = 0;
  }
}
