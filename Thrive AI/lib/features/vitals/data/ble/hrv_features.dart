import 'dart:math' as math;

/// Time- and frequency-domain HRV features computed from real RR-interval
/// samples, matching the semantics of the four HRV features the WESAD-trained
/// model expects: rmssd, sdnn, pnn50, hf_power.
class HrvFeatures {
  const HrvFeatures({
    required this.rmssd,
    required this.sdnn,
    required this.pnn50,
    required this.hfPower,
  });

  final double rmssd;
  final double sdnn;
  final double pnn50;
  final double hfPower;
}

/// Computes HRV features from a window of RR intervals (milliseconds,
/// chronological order). Returns null when there isn't enough beat-to-beat
/// data to compute a meaningful estimate (need >= 3 intervals, i.e. >= 2
/// successive differences) — callers should fall back to a labelled
/// placeholder in that case rather than report a near-meaningless number.
HrvFeatures? computeHrvFeatures(List<double> rrMs) {
  if (rrMs.length < 3) return null;

  final diffs = <double>[
    for (var i = 1; i < rrMs.length; i++) rrMs[i] - rrMs[i - 1],
  ];

  final rmssd = math.sqrt(
    diffs.map((d) => d * d).reduce((a, b) => a + b) / diffs.length,
  );

  final mean = rrMs.reduce((a, b) => a + b) / rrMs.length;
  final variance =
      rrMs.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
      rrMs.length;
  final sdnn = math.sqrt(variance);

  final nn50 = diffs.where((d) => d.abs() > 50).length;
  final pnn50 = 100.0 * nn50 / diffs.length;

  return HrvFeatures(
    rmssd: rmssd,
    sdnn: sdnn,
    pnn50: pnn50,
    hfPower: _hfBandPower(rrMs),
  );
}

/// A simplified HF-band (0.15-0.4 Hz) spectral power estimate: the RR series
/// is resampled onto an evenly-spaced time grid at 4 Hz via linear
/// interpolation (the standard first step for HRV spectral analysis), then a
/// direct discrete Fourier transform is evaluated only at the HF-band
/// frequency bins — cheap for the short (tens-of-seconds) windows used here,
/// so no FFT dependency is needed. This is a real, if simplified, periodogram
/// (a single window, not Welch-averaged) — not a fabricated number.
double _hfBandPower(List<double> rrMs) {
  const fs = 4.0; // Hz, standard HRV resampling rate
  const fLow = 0.15;
  const fHigh = 0.4;

  final times = <double>[0];
  for (final rr in rrMs) {
    times.add(times.last + rr / 1000.0);
  }
  final values = [rrMs.first, ...rrMs]; // values[i] measured at times[i]
  final totalDuration = times.last;
  if (totalDuration < 4) return 0; // window too short to resolve the HF band

  final n = (totalDuration * fs).floor();
  if (n < 4) return 0;

  final mean = rrMs.reduce((a, b) => a + b) / rrMs.length;
  final resampled = List<double>.filled(n, 0);
  var seg = 0;
  for (var i = 0; i < n; i++) {
    final t = i / fs;
    while (seg < times.length - 2 && times[seg + 1] < t) {
      seg++;
    }
    final t0 = times[seg], t1 = times[seg + 1];
    final v0 = values[seg], v1 = values[seg + 1];
    final frac = t1 > t0 ? (t - t0) / (t1 - t0) : 0.0;
    resampled[i] = (v0 + frac * (v1 - v0)) - mean;
  }

  final freqResolution = fs / n;
  var power = 0.0;
  for (var k = 0; k < n; k++) {
    final freq = k * freqResolution;
    if (freq < fLow || freq > fHigh) continue;
    var re = 0.0, im = 0.0;
    for (var t = 0; t < n; t++) {
      final angle = -2 * math.pi * k * t / n;
      re += resampled[t] * math.cos(angle);
      im += resampled[t] * math.sin(angle);
    }
    power += (re * re + im * im) / (n * n);
  }
  return power;
}
