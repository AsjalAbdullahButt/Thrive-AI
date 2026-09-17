import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../widgets/breathing_circle.dart';

/// A looping guided breathing session driven by a real [AnimationController].
class BreathingSessionScreen extends StatefulWidget {
  const BreathingSessionScreen({super.key});

  @override
  State<BreathingSessionScreen> createState() => _BreathingSessionScreenState();
}

class _BreathingSessionScreenState extends State<BreathingSessionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _ticker;
  int _elapsed = 0;
  String? _lastPhaseLabel;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _controller.addListener(_onPhaseTick);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
  }

  /// Fires a light haptic exactly once per breathing-phase change (Breathe
  /// In / Hold / Breathe Out), not on every animation frame.
  void _onPhaseTick() {
    final (_, label) = _phase(_controller.value);
    if (label == _lastPhaseLabel) return;
    _lastPhaseLabel = label;
    HapticFeedback.lightImpact();
  }

  @override
  void dispose() {
    _controller.removeListener(_onPhaseTick);
    _ticker?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Maps the cycle progress to a scale (0.7–1.0) and a phase label.
  (double, String) _phase(double t) {
    if (t < 1 / 3) {
      return (0.7 + (t / (1 / 3)) * 0.3, 'Breathe In');
    } else if (t < 0.5) {
      return (1.0, 'Hold');
    } else if (t < 5 / 6) {
      final p = (t - 0.5) / (1 / 3);
      return (1.0 - p * 0.3, 'Breathe Out');
    }
    return (0.7, 'Hold');
  }

  String get _timeLabel {
    final m = (_elapsed ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsed % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppGradients.navyHeader),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close breathing session',
                    icon: const Icon(LucideIcons.x, color: AppColors.white),
                  ),
                ),
                const Spacer(),
                Text(
                  'Box Breathing',
                  style: AppTypography.title.copyWith(color: AppColors.mint),
                ),
                const SizedBox(height: 8),
                Text(
                  _timeLabel,
                  style: AppTypography.body.copyWith(color: AppColors.lavender),
                ),
                const SizedBox(height: 24),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final (scale, label) = _phase(_controller.value);
                    return BreathingCircle(scale: scale, label: label);
                  },
                ),
                const SizedBox(height: 24),
                Text(
                  'Follow the circle and breathe gently.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body.copyWith(color: AppColors.lavender),
                ),
                const Spacer(),
                OutlineButton(
                  label: 'Done',
                  color: AppColors.mint,
                  trailingIcon: LucideIcons.check,
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
