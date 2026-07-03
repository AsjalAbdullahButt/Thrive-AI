// Verifies the bundled WESAD replay asset parses into model-ready feature
// windows whose keys match the contract the app submits.
import 'package:flutter_test/flutter_test.dart';
import 'package:thrive_ai/features/vitals/data/wesad_replay_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('replay asset loads windows with the 8 contract features + all classes', () async {
    final windows = await WesadReplaySource.instance.load();

    expect(windows, isNotEmpty);
    for (final w in windows) {
      expect(
        w.features.keys.toSet(),
        WesadReplaySource.featureOrder.toSet(),
        reason: 'each window must carry exactly the 8 contract features',
      );
      expect(w.features.values.every((v) => v.isFinite), isTrue);
    }

    // The curated set covers baseline (0), stress (1) and amusement (2).
    final labels = windows.map((w) => w.label).toSet();
    expect(labels, containsAll(<int>[0, 1, 2]));
  });
}
