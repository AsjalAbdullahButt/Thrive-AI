// Verifies the standard Bluetooth Heart Rate Measurement (0x2A37) parser and
// the HRV feature math computed from real RR-interval data.
import 'package:flutter_test/flutter_test.dart';
import 'package:thrive_ai/features/vitals/data/ble/heart_rate_parser.dart';
import 'package:thrive_ai/features/vitals/data/ble/hrv_features.dart';

void main() {
  group('parseHeartRateMeasurement', () {
    test('uint8 HR, no flags set', () {
      final sample = parseHeartRateMeasurement([0x00, 72]);
      expect(sample, isNotNull);
      expect(sample!.bpm, 72);
      expect(sample.rrIntervalsMs, isEmpty);
    });

    test('uint16 HR (flag bit 0 set)', () {
      // 300 = 0x012C -> low byte 0x2C, high byte 0x01
      final sample = parseHeartRateMeasurement([0x01, 0x2C, 0x01]);
      expect(sample!.bpm, 300);
    });

    test('uint8 HR + energy expended (flag bit 3), RR bytes ignored without bit 4', () {
      final sample = parseHeartRateMeasurement([0x08, 80, 0x10, 0x00]);
      expect(sample!.bpm, 80);
      expect(sample.rrIntervalsMs, isEmpty);
    });

    test('uint8 HR + one RR interval (flag bit 4)', () {
      // RR raw = 1024 -> 1024 * 1000/1024 = 1000ms
      final sample = parseHeartRateMeasurement([0x10, 65, 0x00, 0x04]);
      expect(sample!.bpm, 65);
      expect(sample.rrIntervalsMs, hasLength(1));
      expect(sample.rrIntervalsMs.first, closeTo(1000.0, 0.001));
    });

    test('uint16 HR + energy + two RR intervals, all flags combined', () {
      final data = [
        0x01 | 0x08 | 0x10, // uint16 HR, energy present, RR present
        60, 0x00, // HR = 60
        0x05, 0x00, // energy expended (ignored)
        0x00, 0x04, // RR #1 = 1024 -> 1000ms
        0x00, 0x02, // RR #2 = 512 -> 500ms
      ];
      final sample = parseHeartRateMeasurement(data);
      expect(sample!.bpm, 60);
      expect(sample.rrIntervalsMs, [closeTo(1000.0, 0.001), closeTo(500.0, 0.001)]);
    });

    test('empty payload returns null', () {
      expect(parseHeartRateMeasurement([]), isNull);
    });

    test('truncated uint16 HR payload returns null', () {
      expect(parseHeartRateMeasurement([0x01, 72]), isNull);
    });
  });

  group('computeHrvFeatures', () {
    test('returns null with fewer than 3 RR intervals', () {
      expect(computeHrvFeatures([800.0, 810.0]), isNull);
    });

    test('constant RR series has zero rmssd/sdnn/pnn50', () {
      final features = computeHrvFeatures(List.filled(20, 800.0));
      expect(features, isNotNull);
      expect(features!.rmssd, closeTo(0, 1e-9));
      expect(features.sdnn, closeTo(0, 1e-9));
      expect(features.pnn50, closeTo(0, 1e-9));
      expect(features.hfPower, greaterThanOrEqualTo(0));
    });

    test('alternating RR series produces nonzero rmssd/sdnn and 100% pnn50', () {
      // Alternating +/-60ms around 800ms -> every successive diff is 120ms (> 50ms).
      final rr = List.generate(20, (i) => i.isEven ? 740.0 : 860.0);
      final features = computeHrvFeatures(rr);
      expect(features, isNotNull);
      expect(features!.rmssd, greaterThan(0));
      expect(features.sdnn, greaterThan(0));
      expect(features.pnn50, closeTo(100.0, 0.001));
    });
  });
}
