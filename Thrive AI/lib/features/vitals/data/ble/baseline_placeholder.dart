import '../wesad_replay_source.dart';

/// Neutral feature defaults for a real-device reading, used only for the
/// features a real BLE heart-rate peripheral cannot supply.
///
/// Standard BLE heart-rate peripherals (the Heart Rate Service, 0x180D) never
/// expose EDA/GSR — there is no standardized BLE GATT service for it, so
/// `mean_scl`, `scr_peak_count` and `mean_scr_amplitude` can never be "real"
/// on this path. Some peripherals also don't send RR-intervals, so the HRV
/// features (`rmssd`, `sdnn`, `pnn50`, `hf_power`) may be unavailable too.
///
/// Rather than inventing arbitrary numbers, this averages the bundled WESAD
/// dataset's own baseline (non-stressed) windows — the same honest, labelled
/// dataset already used for the demo replay — so an unmeasured feature
/// defaults to "calm/typical" instead of a fabricated guess. The UI must
/// disclose which features came from this placeholder vs. the live device.
class BaselinePlaceholder {
  BaselinePlaceholder._();

  static Map<String, double>? _cache;

  static Future<Map<String, double>> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final windows = await WesadReplaySource.instance.load();
    final baseline = windows.where((w) => w.label == 0).toList();
    final source = baseline.isNotEmpty ? baseline : windows;
    final sums = <String, double>{};
    for (final w in source) {
      w.features.forEach((k, v) => sums[k] = (sums[k] ?? 0) + v);
    }
    final means = sums.map((k, v) => MapEntry(k, v / source.length));
    _cache = means;
    return means;
  }
}
