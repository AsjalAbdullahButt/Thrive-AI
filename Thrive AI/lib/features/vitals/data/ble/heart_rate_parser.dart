/// One parsed Heart Rate Measurement notification (0x2A37).
class HeartRateSample {
  const HeartRateSample({required this.bpm, required this.rrIntervalsMs});

  /// Instantaneous heart rate in beats per minute.
  final int bpm;

  /// RR intervals (milliseconds, oldest first) reported in this notification.
  /// Empty when the peripheral doesn't send beat-to-beat timing (flag bit 4
  /// unset) — most chest straps (e.g. Polar H10) send these; many wrist
  /// optical sensors don't.
  final List<double> rrIntervalsMs;
}

/// Parses the standard Bluetooth SIG "Heart Rate Measurement" characteristic
/// payload (service 0x180D, characteristic 0x2A37). Returns null for a
/// malformed/empty payload rather than throwing — a single bad notification
/// should never crash the stream.
///
/// Layout (little-endian): Flags (1 byte) -> HR value (uint8 or uint16,
/// selected by flags bit 0) -> Energy Expended (uint16, present per flags bit
/// 3) -> zero or more RR-Interval values (uint16 each, resolution 1/1024 s,
/// present per flags bit 4).
HeartRateSample? parseHeartRateMeasurement(List<int> data) {
  if (data.isEmpty) return null;

  final flags = data[0];
  final hrIsUint16 = (flags & 0x01) != 0;
  final energyExpendedPresent = (flags & 0x08) != 0;
  final rrIntervalsPresent = (flags & 0x10) != 0;

  var offset = 1;
  int bpm;
  if (hrIsUint16) {
    if (data.length < offset + 2) return null;
    bpm = data[offset] | (data[offset + 1] << 8);
    offset += 2;
  } else {
    if (data.length < offset + 1) return null;
    bpm = data[offset];
    offset += 1;
  }

  if (energyExpendedPresent) offset += 2;

  final rrIntervalsMs = <double>[];
  if (rrIntervalsPresent) {
    while (offset + 1 < data.length) {
      final raw = data[offset] | (data[offset + 1] << 8);
      rrIntervalsMs.add(raw * 1000.0 / 1024.0);
      offset += 2;
    }
  }

  return HeartRateSample(bpm: bpm, rrIntervalsMs: rrIntervalsMs);
}
