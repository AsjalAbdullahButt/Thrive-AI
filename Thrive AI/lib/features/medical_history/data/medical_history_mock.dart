import '../models/medical_event.dart';

/// Static medical history for the demo user.
abstract final class MedicalHistoryMock {
  static final List<MedicalEvent> all = [
    MedicalEvent(
      id: 'm1',
      emoji: '🧠',
      title: 'Anxiety Assessment',
      category: MedicalCategory.mental,
      date: 'Jun 10, 2026',
      dateTime: DateTime(2026, 6, 10),
      provider: 'Dr. Emily Ross',
      summary: 'GAD-7 screening — mild anxiety, follow-up in 4 weeks.',
      details:
          'Completed a GAD-7 questionnaire scoring 8 (mild anxiety). Discussed '
          'breathing techniques and sleep hygiene. A follow-up was scheduled in '
          'four weeks to reassess symptoms.',
      tags: ['Mild', 'GAD-7: 8', 'Follow-up'],
    ),
    MedicalEvent(
      id: 'm2',
      emoji: '😴',
      title: 'Sleep Disorder Review',
      category: MedicalCategory.physical,
      date: 'Apr 22, 2026',
      dateTime: DateTime(2026, 4, 22),
      provider: 'Dr. Mark Levin',
      summary: 'Reviewed disrupted sleep patterns from wearable data.',
      details:
          'Wearable data showed fragmented sleep and reduced deep-sleep '
          'duration. Recommended a consistent wind-down routine and limiting '
          'screen time before bed. No medication prescribed.',
      tags: ['Monitoring', 'Wearable data'],
    ),
    MedicalEvent(
      id: 'm3',
      emoji: '💊',
      title: 'Sertraline 50mg',
      category: MedicalCategory.medication,
      date: 'Mar 15, 2026',
      dateTime: DateTime(2026, 3, 15),
      provider: 'Dr. Emily Ross',
      summary: 'Prescribed once daily for anxiety management.',
      details:
          'Started Sertraline 50mg once daily to support anxiety management. '
          'Advised to take in the morning with food and report any side '
          'effects. Review scheduled at 6 weeks.',
      tags: ['Active', '50mg', 'Once daily'],
    ),
    MedicalEvent(
      id: 'm4',
      emoji: '🩺',
      title: 'Annual Physical',
      category: MedicalCategory.physical,
      date: 'Nov 8, 2025',
      dateTime: DateTime(2025, 11, 8),
      provider: 'Dr. Mark Levin',
      summary: 'Routine check-up — all results within normal range.',
      details:
          'Comprehensive annual physical. Blood pressure, bloodwork and BMI all '
          'within healthy ranges. No concerns raised. Next physical recommended '
          'in twelve months.',
      tags: ['Routine', 'Normal'],
    ),
  ];

  static List<MedicalEvent> filtered({
    MedicalCategory? category,
    required MedicalRange range,
    required DateTime now,
  }) {
    return [
      for (final event in all)
        if ((category == null || event.category == category) &&
            event.inRange(range, now))
          event,
    ];
  }
}
