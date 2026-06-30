import 'package:flutter/services.dart' show rootBundle;

/// One WESAD-shaped feature window: the exact 8 features the model consumes,
/// plus the dataset's ground-truth label (used only for honest in-app labelling
/// of the simulated stream — never sent to the model).
class WesadWindow {
  const WesadWindow({required this.features, required this.label});

  final Map<String, double> features;
  final int label; // 0 = baseline, 1 = stress, 2 = amusement

  String get labelName => switch (label) {
    1 => 'stress',
    2 => 'amusement',
    _ => 'baseline',
  };
}

/// An asset-backed generator that streams realistic WESAD feature windows.
///
/// This is the demo's "wearable": a curated, clearly-labelled replay of real
/// WESAD windows (baseline + stress + amusement), bundled at
/// `assets/wesad_replay.csv`. Honesty is a defense asset — the UI labels this as
/// a "Simulated sensor stream (WESAD replay)", not a live sensor.
class WesadReplaySource {
  WesadReplaySource._();
  static final WesadReplaySource instance = WesadReplaySource._();

  /// The 8 features in the model's contract order (asserted against the live
  /// `/physiological/feature-contract` before submission — never hardcoded as
  /// the source of truth, only used to build each window map).
  static const List<String> featureOrder = [
    'mean_hr',
    'rmssd',
    'sdnn',
    'pnn50',
    'hf_power',
    'mean_scl',
    'scr_peak_count',
    'mean_scr_amplitude',
  ];

  List<WesadWindow>? _cache;

  Future<List<WesadWindow>> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/wesad_replay.csv');
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final header = lines.first.split(',');
    final labelIdx = header.indexOf('label');

    final windows = <WesadWindow>[];
    for (final line in lines.skip(1)) {
      final cells = line.split(',');
      final features = <String, double>{};
      for (final f in featureOrder) {
        final idx = header.indexOf(f);
        features[f] = idx >= 0 ? (double.tryParse(cells[idx]) ?? 0) : 0;
      }
      final label = labelIdx >= 0
          ? (int.tryParse(cells[labelIdx]) ?? 0)
          : 0;
      windows.add(WesadWindow(features: features, label: label));
    }
    _cache = windows;
    return windows;
  }
}
